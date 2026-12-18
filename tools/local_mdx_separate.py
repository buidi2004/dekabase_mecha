#!/usr/bin/env python3
"""
Exact Local UVR MDX-Net ONNX Stem Separator (Zero PyTorch, Zero Cloud Quota!).
Uses official UVR STFT/ISTFT math (periodic Hann window, hop=1024, center reflection
padding, overlap-add chunking, exact per-model dim_f/dim_t/n_fft/compensate) via
onnxruntime + numpy + soundfile.

Run with:
  /home/buidi/Documents/dekabase_mecha/work/.audio_venv/bin/python tools/local_mdx_separate.py \
      --model Kim_Vocal_2.onnx input.wav --out-primary vocal.wav --out-secondary residual.wav
"""
import argparse
import hashlib
import json
import os
import time
import numpy as np
import onnxruntime as ort
import soundfile as sf

MODEL_DIR = "/home/buidi/Documents/dekabase_mecha/work/onnx_models"
META_PATH = os.path.join(MODEL_DIR, "model_data_new.json")


def load_model_meta(model_path: str) -> dict:
    meta = json.load(open(META_PATH, "r"))
    with open(model_path, "rb") as f:
        f.seek(-10000 * 1024, 2)
        h10 = hashlib.md5(f.read()).hexdigest()
    if h10 in meta:
        return meta[h10]
    with open(model_path, "rb") as f:
        hfull = hashlib.md5(f.read()).hexdigest()
    return meta[hfull]


def stft_complex(x: np.ndarray, n_fft: int, hop: int, dim_f: int) -> np.ndarray:
    """
    Exact match to PyTorch torch.stft(..., center=True, pad_mode='reflect', window=hann(n_fft, periodic=True)).
    x: (2, N) float32 -> returns (4, dim_f, T) float32 [L_re, L_im, R_re, R_im].
    """
    pad = n_fft // 2
    win = np.hanning(n_fft + 1)[:-1].astype(np.float32)  # periodic Hann window
    x_pad = np.pad(x, ((0, 0), (pad, pad)), mode="reflect")
    n_frames = 1 + (x_pad.shape[1] - n_fft) // hop
    # Strided framing per channel
    stride = x_pad.strides[1]
    out_specs = []
    for ch in range(2):
        frames = np.lib.stride_tricks.as_strided(
            x_pad[ch],
            shape=(n_frames, n_fft),
            strides=(hop * stride, stride),
        )
        spec = np.fft.rfft(frames * win[None, :], axis=1).T  # (n_fft//2+1, T)
        spec = spec[:dim_f, :]
        out_specs.append(spec.real.astype(np.float32))
        out_specs.append(spec.imag.astype(np.float32))
    return np.stack(out_specs, axis=0)


def istft_complex(spec4: np.ndarray, n_fft: int, hop: int, out_len: int) -> np.ndarray:
    """
    Inverse of stft_complex matching torch.istft(..., center=True, window=hann(n_fft, periodic=True)).
    spec4: (4, dim_f, T) -> returns (2, out_len) float32.
    """
    n_bins = n_fft // 2 + 1
    dim_f, n_frames = spec4.shape[1], spec4.shape[2]
    win = np.hanning(n_fft + 1)[:-1].astype(np.float32)
    win_sq = win * win
    pad = n_fft // 2
    full_len = n_fft + (n_frames - 1) * hop
    out = np.zeros((2, full_len), dtype=np.float32)
    norm = np.zeros(full_len, dtype=np.float32)

    for ch in range(2):
        full_spec = np.zeros((n_bins, n_frames), dtype=np.complex64)
        full_spec[:dim_f, :] = spec4[2 * ch] + 1j * spec4[2 * ch + 1]
        frames = np.fft.irfft(full_spec.T, n=n_fft, axis=1).astype(np.float32) * win[None, :]
        for i in range(n_frames):
            s = i * hop
            out[ch, s:s + n_fft] += frames[i]
            if ch == 0:
                norm[s:s + n_fft] += win_sq

    norm = np.maximum(norm, 1e-8)
    out /= norm[None, :]
    return out[:, pad:pad + out_len]


def separate_mdx(
    audio_stereo: np.ndarray,
    model_path: str,
    overlap: float = 0.5,
    sess: ort.InferenceSession = None,
    meta: dict = None,
) -> tuple[np.ndarray, np.ndarray]:
    """
    audio_stereo: (2, N) float32 at 44100 Hz.
    Returns (primary_stem, secondary_residual), both (2, N) float32.
    """
    if meta is None:
        meta = load_model_meta(model_path)
    if sess is None:
        so = ort.SessionOptions()
        so.intra_op_num_threads = max(2, (os.cpu_count() or 4) - 1)
        sess = ort.InferenceSession(model_path, sess_options=so, providers=["CPUExecutionProvider"])

    dim_f = int(meta["mdx_dim_f_set"])
    dim_t = 2 ** int(meta["mdx_dim_t_set"])
    n_fft = int(meta["mdx_n_fft_scale_set"])
    compensate = float(meta.get("compensate", 1.0))
    hop = 1024
    chunk_size = hop * (dim_t - 1)
    trim = n_fft // 2
    gen_size = chunk_size - 2 * trim
    step = max(hop, int(gen_size * (1.0 - overlap)))

    n_samples = audio_stereo.shape[1]
    pad_tail = (gen_size - (n_samples % gen_size)) % gen_size + gen_size
    padded = np.pad(audio_stereo, ((0, 0), (trim, trim + pad_tail)), mode="reflect")

    out_acc = np.zeros_like(padded, dtype=np.float32)
    win_acc = np.zeros(padded.shape[1], dtype=np.float32)
    fade_w = np.hanning(gen_size + 2)[1:-1].astype(np.float32)

    inp_name = sess.get_inputs()[0].name
    pos = 0
    total_valid = n_samples + gen_size
    while pos < total_valid and (pos + chunk_size) <= padded.shape[1]:
        seg = padded[:, pos:pos + chunk_size]
        spec = stft_complex(seg, n_fft, hop, dim_f)  # (4, dim_f, dim_t)
        # Ensure exact dim_t frames
        if spec.shape[2] < dim_t:
            spec = np.pad(spec, ((0, 0), (0, 0), (0, dim_t - spec.shape[2])))
        elif spec.shape[2] > dim_t:
            spec = spec[:, :, :dim_t]
        pred = sess.run(None, {inp_name: spec[None, ...]})[0][0]  # (4, dim_f, dim_t)
        wav_pred = istft_complex(pred, n_fft, hop, chunk_size)
        valid = wav_pred[:, trim:trim + gen_size]
        out_acc[:, pos + trim:pos + trim + gen_size] += valid * fade_w[None, :]
        win_acc[pos + trim:pos + trim + gen_size] += fade_w
        pos += step

    win_acc = np.maximum(win_acc, 1e-6)
    primary = (out_acc / win_acc[None, :])[:, trim:trim + n_samples] * compensate
    primary = np.clip(primary, -1.0, 1.0)
    secondary = np.clip(audio_stereo - primary, -1.0, 1.0)
    return primary, secondary


def run_file(input_wav: str, model_name: str, out_primary: str, out_secondary: str, overlap: float = 0.5):
    t0 = time.time()
    model_path = model_name if os.path.exists(model_name) else os.path.join(MODEL_DIR, model_name)
    audio, sr = sf.read(input_wav, dtype="float32", always_2d=True)
    if audio.shape[1] == 1:
        audio = np.repeat(audio, 2, axis=1)
    elif audio.shape[1] > 2:
        audio = audio[:, :2]
    audio_ch = audio.T  # (2, N)
    primary, secondary = separate_mdx(audio_ch, model_path, overlap=overlap)
    os.makedirs(os.path.dirname(os.path.abspath(out_primary)), exist_ok=True)
    os.makedirs(os.path.dirname(os.path.abspath(out_secondary)), exist_ok=True)
    sf.write(out_primary, primary.T, sr, subtype="PCM_16")
    sf.write(out_secondary, secondary.T, sr, subtype="PCM_16")
    dt = time.time() - t0
    print(f"[MDX OK {dt:.1f}s] {os.path.basename(model_path)} -> {os.path.basename(out_primary)} / {os.path.basename(out_secondary)}")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("input")
    p.add_argument("--model", default="Kim_Vocal_2.onnx")
    p.add_argument("--out-primary", required=True)
    p.add_argument("--out-secondary", required=True)
    p.add_argument("--overlap", type=float, default=0.5)
    args = p.parse_args()
    run_file(args.input, args.model, args.out_primary, args.out_secondary, args.overlap)


if __name__ == "__main__":
    main()
