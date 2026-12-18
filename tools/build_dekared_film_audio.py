#!/usr/bin/env python3
"""
DekaRed (#01 — Banban Akaza) Authentic Film Audio + Physical Foley Mastering Pipeline (Pass 2 Broadcast Polish).

Extracts 100% authentic Tokusou Sentai Dekaranger film SFX (SP License, 2004 broadcast laser +
D-Magnum 01 & 02 resonant fusion, Hybrid Magnum combine/crescendo-charge/cannon blast),
AI-isolated Banban Akaza Japanese voice callouts (Kim_Vocal_2.onnx with full unchopped syllable
handles & smooth exponential tail fades), and studio-clean physical foley (leather holster
draw/sheath, metallic pistol slide-rack/hammer clicks, gun-spin ratchet, 0ms-onset athletic
combat boot footsteps on asphalt & HQ steel, dual-boot landing impact, and sprint skid).

ZERO synthetic oscillators! Every clip is mastered to 44.1 kHz OGG Vorbis with true-peak
limiting (<= -1.0 dBTP), zero clipped samples, and acoustic QA reporting.

Run with:
  /home/buidi/Documents/dekabase_mecha/work/.audio_venv/bin/python tools/build_dekared_film_audio.py
"""
import json
import os
import subprocess
import sys
import tempfile
import time
import numpy as np
import soundfile as sf

ROOT = "/home/buidi/Documents/dekabase_mecha"
RAW_DIR = os.path.join(ROOT, "work", "film_audio_raw")
STEM_CACHE = os.path.join(ROOT, "work", "film_stems", "dekared_v2_cache")
OUT_ROOT = os.path.join(ROOT, "assets", "audio")
QA_REPORT = os.path.join(ROOT, "work", "dekared_audio_qa_report.json")

sys.path.insert(0, os.path.join(ROOT, "tools"))
import film_audio_separator as fas
import local_mdx_separate as mdx

os.makedirs(STEM_CACHE, exist_ok=True)
os.makedirs(os.path.join(OUT_ROOT, "sfx"), exist_ok=True)
os.makedirs(os.path.join(OUT_ROOT, "voice"), exist_ok=True)

_MDX_SESSIONS = {}


def get_mdx_session(model_name: str):
    if model_name not in _MDX_SESSIONS:
        import onnxruntime as ort
        mpath = os.path.join(mdx.MODEL_DIR, model_name)
        meta = mdx.load_model_meta(mpath)
        so = ort.SessionOptions()
        so.intra_op_num_threads = max(2, (os.cpu_count() or 4) - 1)
        sess = ort.InferenceSession(mpath, sess_options=so, providers=["CPUExecutionProvider"])
        _MDX_SESSIONS[model_name] = (mpath, sess, meta)
    return _MDX_SESSIONS[model_name]


def _gentle_trim(a: np.ndarray, sr: int, thresh_db: float = -46.0, lead_ms: float = 12.0, trail_ms: float = 90.0) -> np.ndarray:
    """Envelope-safe trim that NEVER chops soft consonant attacks or syllable tails!"""
    if len(a) < 256:
        return a
    win = max(64, int(0.010 * sr))
    mono = np.mean(np.abs(a), axis=1)
    # Moving peak envelope
    n_blocks = max(1, len(mono) // win)
    blk_pk = np.array([float(np.max(mono[i * win:(i + 1) * win])) for i in range(n_blocks)])
    thresh = 10.0 ** (thresh_db / 20.0)
    idx = np.where(blk_pk >= thresh)[0]
    if idx.size == 0:
        return a
    s_i = max(0, int(idx[0]) * win - int(lead_ms * 0.001 * sr))
    e_i = min(len(a), (int(idx[-1]) + 1) * win + int(trail_ms * 0.001 * sr))
    return a[s_i:e_i].copy()


def _apply_smooth_fades(a: np.ndarray, sr: int, fi_ms: float, fo_ms: float) -> np.ndarray:
    """Quadratic/cosine smooth fade-in and exponential-like fade-out to true silence."""
    out = a.copy()
    fi = min(int(fi_ms * 0.001 * sr), len(out) // 3)
    fo = min(int(fo_ms * 0.001 * sr), len(out) // 2)
    if fi > 1:
        t = np.linspace(0.0, 1.0, fi, dtype=np.float32)[:, None]
        out[:fi] *= (0.5 - 0.5 * np.cos(np.pi * t))
    if fo > 1:
        t = np.linspace(0.0, 1.0, fo, dtype=np.float32)[:, None]
        out[-fo:] *= ((0.5 + 0.5 * np.cos(np.pi * t)) ** 1.35)
    return out


def extract_stem(src_key: str, start: float, end: float, mode: str, tag: str, pad_s: float = 1.5, tighten_onset: bool = False) -> str:
    raw_wav = os.path.join(RAW_DIR, f"{src_key}.wav")
    total_dur = fas.ffprobe_duration(raw_wav)
    s0 = max(0.0, start)
    e0 = min(total_dur, end)
    out_wav = os.path.join(STEM_CACHE, f"{tag}_{mode}.wav")
    if os.path.exists(out_wav) and os.path.getsize(out_wav) > 2000:
        return out_wav

    if mode == "raw":
        fas.cut_segment(raw_wav, out_wav, s0, e0, sr=44100, channels=2)
        if src_key.startswith("foley_") or tighten_onset:
            a, sr_f = sf.read(out_wav, dtype="float32", always_2d=True)
            if tighten_onset:
                a = _gentle_trim(a, sr_f, thresh_db=-38.0, lead_ms=3.0, trail_ms=40.0)
            pk = float(np.max(np.abs(a)))
            if 1e-5 < pk < 0.72:
                a = a * (0.78 / pk)
            sf.write(out_wav, a, sr_f, subtype="PCM_16")
        return out_wav

    p_start = max(0.0, s0 - pad_s)
    p_end = min(total_dur, e0 + pad_s)
    rel_s = s0 - p_start
    rel_e = e0 - p_start

    with tempfile.TemporaryDirectory() as td:
        padded = os.path.join(td, "padded.wav")
        fas.cut_segment(raw_wav, padded, p_start, p_end, sr=44100, channels=2)
        audio, sr = sf.read(padded, dtype="float32", always_2d=True)
        if audio.shape[1] == 1:
            audio = np.repeat(audio, 2, axis=1)
        mpath, sess, meta = get_mdx_session("Kim_Vocal_2.onnx")
        voc, no_voc = mdx.separate_mdx(audio[:, :2].T, mpath, overlap=0.40, sess=sess, meta=meta)
        if mode == "vocal_clean":
            # Keep mono-centered lead voice (cancels stereo-panned BGM & wide SFX bleed!)
            mid = 0.5 * (voc[0] + voc[1])
            chosen = np.stack([mid, mid], axis=0)
        elif mode == "vocal":
            chosen = voc
        else:
            chosen = no_voc
        sep_full = os.path.join(td, "sep.wav")
        sf.write(sep_full, chosen.T, sr, subtype="PCM_16")
        fas.cut_segment(sep_full, out_wav, rel_s, rel_e, sr=44100, channels=2)
    return out_wav


def stitch_vocals(parts_spec: list[tuple[str, float, float, str]], gap_s: float, tag: str) -> str:
    """Stitch authentic Banban Akaza Japanese phrases with tight pacing and zero dead-air or syllable chops."""
    out_wav = os.path.join(STEM_CACHE, f"{tag}_stitched.wav")
    if os.path.exists(out_wav) and os.path.getsize(out_wav) > 2000:
        return out_wav
    chunks = []
    sr_out = 44100
    for idx, (src_key, s, e, mode) in enumerate(parts_spec):
        w = extract_stem(src_key, s, e, mode, f"{tag}_p{idx}")
        a, sr_out = sf.read(w, dtype="float32", always_2d=True)
        # Gentle envelope trim so there is ZERO 750ms dead air between phrases while keeping full syllables!
        a = _gentle_trim(a, sr_out, thresh_db=-44.0, lead_ms=22.0, trail_ms=110.0)
        pk = float(np.max(np.abs(a)))
        if pk > 1e-4:
            a = a * (0.76 / pk)
        a = _apply_smooth_fades(a, sr_out, fi_ms=14.0, fo_ms=65.0 if idx < len(parts_spec) - 1 else 130.0)
        chunks.append(a)
        if idx < len(parts_spec) - 1 and gap_s > 0.0:
            chunks.append(np.zeros((int(gap_s * sr_out), a.shape[1]), dtype=np.float32))
    merged = np.clip(np.concatenate(chunks, axis=0), -0.98, 0.98)
    sf.write(out_wav, merged, sr_out, subtype="PCM_16")
    return out_wav


def composite_layers(layers: list[dict], tag: str, total_fo_ms: float = 80.0, max_dur_s: float = 0.0, crescendo: bool = False) -> str:
    """Precision time-aligned multi-layer broadcast film SFX + real studio physical foley mixer."""
    out_wav = os.path.join(STEM_CACHE, f"{tag}_comp.wav")
    sr = 44100
    rendered = []
    max_len = 0
    with tempfile.TemporaryDirectory() as td:
        for i, lay in enumerate(layers):
            w = extract_stem(
                lay["src"], lay["s"], lay["e"], lay.get("mode", "raw"),
                f"{tag}_l{i}", tighten_onset=lay.get("tight", False),
            )
            af = lay.get("af", "")
            if af:
                fw = os.path.join(td, f"filt_{i}.wav")
                subprocess.run([
                    "ffmpeg", "-y", "-v", "error", "-i", w,
                    "-af", af, "-ar", str(sr), "-ac", "2", "-c:a", "pcm_s16le", fw
                ], check=True)
                w = fw
            a, _ = sf.read(w, dtype="float32", always_2d=True)
            if a.shape[1] == 1:
                a = np.repeat(a, 2, axis=1)
            if lay.get("mono_focus", False):
                mid = 0.5 * (a[:, 0] + a[:, 1])
                side = 0.5 * (a[:, 0] - a[:, 1]) * 0.25
                a = np.stack([mid + side, mid - side], axis=1)
            npk = lay.get("norm_peak", 0.78)
            pk = float(np.max(np.abs(a)))
            if npk > 0.0 and pk > 1e-5:
                a = a * (npk / pk)
            a = _apply_smooth_fades(a, sr, fi_ms=lay.get("fi_ms", 4.0), fo_ms=lay.get("fo_ms", 45.0))
            gain = 10.0 ** (lay.get("gain_db", 0.0) / 20.0)
            a *= gain
            off = max(0, int(round(lay.get("delay_s", 0.0) * sr)))
            max_len = max(max_len, off + len(a))
            rendered.append((off, a))

    if max_dur_s > 0.0:
        max_len = min(max_len, int(round(max_dur_s * sr)))
    mix = np.zeros((max(1, max_len), 2), dtype=np.float32)
    for off, a in rendered:
        if off >= max_len:
            continue
        seg = a[:max_len - off]
        mix[off:off + len(seg)] += seg

    if crescendo and len(mix) > 100:
        # True rising finisher charge envelope (0.28 -> 1.00 crescendo) + crisp peak hold + smooth tail!
        n = len(mix)
        rise_n = int(n * 0.86)
        env = np.ones((n, 1), dtype=np.float32)
        env[:rise_n, 0] = np.linspace(0.26, 1.0, rise_n, dtype=np.float32) ** 1.25
        mix *= env

    mix = _apply_smooth_fades(mix, sr, fi_ms=8.0 if crescendo else 3.0, fo_ms=total_fo_ms)
    pk = float(np.max(np.abs(mix)))
    if pk > 0.92:
        mix *= (0.92 / pk)
    sf.write(out_wav, mix, sr, subtype="PCM_16")
    return out_wav


# ==============================================================================
# DEKARED (#01) PASS 2 BROADCAST-POLISHED FILM + PHYSICAL FOLEY MANIFEST (42 OGGs)
# ==============================================================================
MANIFEST = [
    # --- 1. SP LICENSE #01 & HENSHIN (100% PURE ZERO-BGM TV SHOW SFX!) ---
    {"out": "sfx/dr_henshin.ogg",       "src": "dr_sfx_henshin",    "s": 0.68,  "e": 4.24,  "mode": "raw", "kind": "sfx", "trim": False, "lufs": -11.5, "hp": 45, "fi": 4.0, "fo": 140.0},
    {"out": "sfx/dr_license_flip.ogg",  "src": "dr_20th_battle",    "s": 0.36,  "e": 0.74,  "mode": "raw", "kind": "sfx", "trim": True,  "lufs": -13.0, "hp": 120,"fi": 2.0, "fo": 24.0},
    {"out": "sfx/dr_magnum_poweron.ogg","src": "dr_dmagnum_hybrid", "s": 18.15, "e": 18.92, "mode": "raw", "kind": "sfx", "trim": False, "lufs": -13.0, "hp": 140,"fi": 3.0, "fo": 65.0},

    # --- 2. D-MAGNUM 01 (RIGHT PISTOL — 12kHz BROADCAST LASER + D-MAGNUM CHIRP + TRIGGER SNAP + SUB BODY!) ---
    # Tight 0.64s snappy pistol blast, full 100Hz..12kHz broadcast bandwidth, smooth 220ms fade to silence!
    {"out": "sfx/dr_magnum_01_01.ogg", "kind": "sfx", "trim": False, "lufs": -11.2, "hp": 48, "lp": 16000, "fi": 2.0, "fo": 160.0, "max_dur": 0.64, "comp_fo": 220.0, "layers": [
        {"src": "foley_revolver_cock",   "s": 0.58,  "e": 0.78,  "delay_s": 0.000, "gain_db": -5.5, "af": "highpass=f=300", "tight": True},
        {"src": "ep13_henshin_rollcall", "s": 27.08, "e": 27.46, "delay_s": 0.004, "gain_db": -1.0, "af": "highpass=f=120,equalizer=f=5500:t=q:w=1.2:g=3.0", "fo_ms": 110.0},
        {"src": "dr_dmagnum_hybrid",     "s": 20.98, "e": 21.62, "delay_s": 0.008, "gain_db": -2.0, "mono_focus": True, "fo_ms": 240.0},
        {"src": "ep16_dm_fight",         "s": 21.60, "e": 21.84, "delay_s": 0.004, "gain_db": -6.5, "af": "lowpass=f=340,equalizer=f=120:t=q:w=1.0:g=4.5", "fo_ms": 90.0},
    ]},
    {"out": "sfx/dr_magnum_01_02.ogg", "kind": "sfx", "trim": False, "lufs": -11.2, "hp": 48, "lp": 16000, "fi": 2.0, "fo": 160.0, "max_dur": 0.66, "comp_fo": 220.0, "layers": [
        {"src": "foley_revolver_cock",   "s": 1.30,  "e": 1.52,  "delay_s": 0.000, "gain_db": -5.5, "af": "highpass=f=300", "tight": True},
        {"src": "ep13_henshin_rollcall", "s": 27.08, "e": 27.46, "delay_s": 0.004, "gain_db": -1.0, "af": "asetrate=44100*1.04,aresample=44100,highpass=f=120", "fo_ms": 110.0},
        {"src": "dr_dmagnum_hybrid",     "s": 27.90, "e": 28.56, "delay_s": 0.008, "gain_db": -2.0, "mono_focus": True, "fo_ms": 240.0},
        {"src": "ep16_dm_fight",         "s": 23.40, "e": 23.66, "delay_s": 0.004, "gain_db": -6.5, "af": "lowpass=f=340,equalizer=f=125:t=q:w=1.0:g=4.5", "fo_ms": 90.0},
    ]},
    {"out": "sfx/dr_magnum_01_03.ogg", "kind": "sfx", "trim": False, "lufs": -11.2, "hp": 48, "lp": 16000, "fi": 2.0, "fo": 160.0, "max_dur": 0.64, "comp_fo": 220.0, "layers": [
        {"src": "foley_gun_slide_rack",  "s": 5.62,  "e": 5.80,  "delay_s": 0.000, "gain_db": -6.0, "af": "highpass=f=300", "tight": True},
        {"src": "ep16_dm_fight",         "s": 67.54, "e": 68.04, "delay_s": 0.004, "gain_db": -1.5, "af": "asetrate=44100*1.08,aresample=44100,highpass=f=140", "fo_ms": 120.0},
        {"src": "dr_dmagnum_hybrid",     "s": 30.32, "e": 30.96, "delay_s": 0.008, "gain_db": -2.0, "mono_focus": True, "fo_ms": 240.0},
        {"src": "ep16_dm_fight",         "s": 25.44, "e": 25.72, "delay_s": 0.004, "gain_db": -6.5, "af": "lowpass=f=340,equalizer=f=115:t=q:w=1.0:g=4.5", "fo_ms": 90.0},
    ]},

    # --- 3. D-MAGNUM 02 (LEFT PISTOL — DEEPER HEAVY SCATTER-BLAST + SLIDE-RACK SLAM + CHEST SUB-PUNCH!) ---
    # Distinct deeper timbre (-12% pitch + strong 95-240Hz punch + crisp metallic slide recoil!)
    {"out": "sfx/dr_magnum_02_01.ogg", "kind": "sfx", "trim": False, "lufs": -10.8, "hp": 40, "lp": 15500, "fi": 2.0, "fo": 180.0, "max_dur": 0.74, "comp_fo": 240.0, "layers": [
        {"src": "foley_gun_slide_rack",  "s": 2.92,  "e": 3.26,  "delay_s": 0.000, "gain_db": -5.0, "af": "highpass=f=180", "tight": True},
        {"src": "ep16_dm_fight",         "s": 67.54, "e": 68.08, "delay_s": 0.004, "gain_db": -0.5, "af": "asetrate=44100*0.86,aresample=44100,equalizer=f=140:t=q:w=1.1:g=4.0", "fo_ms": 140.0},
        {"src": "dr_dmagnum_hybrid",     "s": 23.00, "e": 23.70, "delay_s": 0.008, "gain_db": -2.5, "mono_focus": True, "af": "asetrate=44100*0.88,aresample=44100", "fo_ms": 240.0},
        {"src": "ep16_dm_fight",         "s": 36.52, "e": 36.96, "delay_s": 0.004, "gain_db": -3.5, "af": "lowpass=f=320,equalizer=f=90:t=q:w=1.0:g=5.0", "fo_ms": 140.0},
    ]},
    {"out": "sfx/dr_magnum_02_02.ogg", "kind": "sfx", "trim": False, "lufs": -10.8, "hp": 40, "lp": 15500, "fi": 2.0, "fo": 180.0, "max_dur": 0.74, "comp_fo": 240.0, "layers": [
        {"src": "foley_gun_slide_rack",  "s": 10.98, "e": 11.33, "delay_s": 0.000, "gain_db": -5.0, "af": "highpass=f=180", "tight": True},
        {"src": "ep13_henshin_rollcall", "s": 27.08, "e": 27.46, "delay_s": 0.004, "gain_db": -1.0, "af": "asetrate=44100*0.84,aresample=44100,equalizer=f=130:t=q:w=1.1:g=4.2", "fo_ms": 140.0},
        {"src": "dr_dmagnum_hybrid",     "s": 34.40, "e": 35.12, "delay_s": 0.008, "gain_db": -2.5, "mono_focus": True, "af": "asetrate=44100*0.87,aresample=44100", "fo_ms": 240.0},
        {"src": "ep16_dm_fight",         "s": 81.42, "e": 81.82, "delay_s": 0.004, "gain_db": -3.5, "af": "lowpass=f=320,equalizer=f=95:t=q:w=1.0:g=5.0", "fo_ms": 140.0},
    ]},

    # --- 4. GUN-KATA 360° RAPID VOLLEY + HYBRID MAGNUM COMBINE / CRESCENDO CHARGE / CANNON BLAST! ---
    {"out": "sfx/dr_magnum_rapid.ogg", "kind": "sfx", "trim": False, "lufs": -11.0, "hp": 50, "lp": 16000, "fi": 3.0, "fo": 220.0, "max_dur": 1.65, "comp_fo": 260.0, "layers": [
        {"src": "foley_revolver_cock",   "s": 0.85,  "e": 1.25,  "delay_s": 0.000, "gain_db": -5.0, "tight": True},
        {"src": "ep13_henshin_rollcall", "s": 27.08, "e": 27.46, "delay_s": 0.020, "gain_db": -1.5, "fo_ms": 90.0},
        {"src": "ep16_dm_fight",         "s": 67.54, "e": 68.04, "delay_s": 0.240, "gain_db": -1.5, "af": "asetrate=44100*0.90,aresample=44100", "fo_ms": 90.0},
        {"src": "ep13_henshin_rollcall", "s": 27.08, "e": 27.46, "delay_s": 0.460, "gain_db": -1.0, "af": "asetrate=44100*1.06,aresample=44100", "fo_ms": 90.0},
        {"src": "ep16_dm_fight",         "s": 67.54, "e": 68.04, "delay_s": 0.680, "gain_db": -1.0, "af": "asetrate=44100*0.86,aresample=44100", "fo_ms": 120.0},
        {"src": "dr_dmagnum_hybrid",     "s": 24.48, "e": 26.10, "delay_s": 0.000, "gain_db": -3.5, "mono_focus": True, "fo_ms": 280.0},
        {"src": "foley_gun_slide_rack",  "s": 10.98, "e": 11.34, "delay_s": 0.920, "gain_db": -5.5, "tight": True},
    ]},
    {"out": "sfx/dr_hybrid_combine.ogg", "kind": "sfx", "trim": False, "lufs": -11.0, "hp": 55, "fi": 2.0, "fo": 80.0, "comp_fo": 110.0, "layers": [
        {"src": "foley_gun_slide_rack","s": 12.55,"e": 12.98,"delay_s": 0.000, "gain_db": -2.0, "tight": True},
        {"src": "dr_dmagnum_hybrid",   "s": 59.25,"e": 60.15,"delay_s": 0.080, "gain_db": -1.5, "mono_focus": True},
        {"src": "dr_dmagnum_hybrid",   "s": 60.68,"e": 61.02,"delay_s": 0.340, "gain_db": -1.0, "mono_focus": True},
        {"src": "dr_dmagnum_hybrid",   "s": 62.16,"e": 62.45,"delay_s": 0.520, "gain_db":  0.5, "mono_focus": True},
        {"src": "foley_revolver_cock", "s": 1.30, "e": 1.54, "delay_s": 0.525, "gain_db": -3.5, "tight": True},
    ]},
    # Rising Plasma Charge Crescendo (smooth 160ms ramp-in, +9dB crescendo, bright 12kHz morph shimmer, clean tail!)
    {"out": "sfx/dr_hybrid_charge.ogg", "kind": "sfx", "trim": False, "lufs": -11.5, "hp": 60, "lp": 15500, "fi": 80.0, "fo": 180.0, "max_dur": 1.65, "comp_fo": 200.0, "crescendo": True, "layers": [
        {"src": "dr_dmagnum_hybrid", "s": 71.75, "e": 73.48, "delay_s": 0.000, "gain_db": -1.0, "mono_focus": True, "fi_ms": 120.0, "fo_ms": 220.0},
        {"src": "dr_sfx_henshin",    "s": 1.25,  "e": 2.95,  "delay_s": 0.000, "gain_db": -3.5, "af": "highpass=f=2200,equalizer=f=5200:t=q:w=1.2:g=3.0", "fi_ms": 150.0, "fo_ms": 220.0},
        {"src": "dr_sp_license",     "s": 7.86,  "e": 9.40,  "delay_s": 0.100, "gain_db": -6.0, "af": "lowpass=f=480", "fi_ms": 180.0, "fo_ms": 220.0},
    ]},
    # Massive Crimson-Gold Hybrid Magnum Cannon Blast + 12kHz plasma ignition crack + deep cinema sub-boom!
    {"out": "sfx/dr_hybrid_fire.ogg", "kind": "mecha", "trim": False, "lufs": -10.2, "hp": 30, "lp": 16500, "fi": 2.0, "fo": 140.0, "comp_fo": 180.0, "layers": [
        {"src": "dr_dmagnum_hybrid",   "s": 73.55,"e": 75.00,"delay_s": 0.000, "gain_db":  0.0, "mono_focus": True, "fo_ms": 220.0},
        {"src": "ep16_dm_fight",       "s": 124.70,"e": 125.60,"delay_s": 0.000,"gain_db": -3.0, "af": "highpass=f=2600,equalizer=f=6000:t=q:w=1.2:g=3.5", "fo_ms": 240.0},
        {"src": "dr_sp_license",       "s": 7.86, "e": 10.35,"delay_s": 0.000, "gain_db": -2.0, "af": "lowpass=f=320,equalizer=f=75:t=q:w=1.0:g=4.0", "fo_ms": 260.0},
        {"src": "foley_gun_slide_rack","s": 10.98,"e": 11.34,"delay_s": 0.010, "gain_db": -6.0, "tight": True},
    ]},

    # --- 5. PHYSICAL MECHANICAL WEAPON HANDLING & LEATHER HOLSTER FOLEY (STUDIO CLEAN!) ---
    {"out": "sfx/dr_holster_draw.ogg", "kind": "sfx", "trim": False, "lufs": -12.0, "hp": 80, "fi": 2.0, "fo": 60.0, "comp_fo": 80.0, "layers": [
        {"src": "foley_holster_draw",  "s": 0.00, "e": 0.52, "delay_s": 0.000, "gain_db":  0.0, "tight": True},
        {"src": "foley_gun_slide_rack","s": 10.98,"e": 11.35,"delay_s": 0.145, "gain_db": -2.0, "tight": True},
        {"src": "dr_dmagnum_hybrid",   "s": 18.18,"e": 18.88,"delay_s": 0.285, "gain_db": -4.0, "mono_focus": True},
    ]},
    {"out": "sfx/dr_holster_sheath.ogg", "kind": "sfx", "trim": False, "lufs": -13.0, "hp": 85, "fi": 2.0, "fo": 60.0, "comp_fo": 80.0, "layers": [
        {"src": "foley_revolver_cock", "s": 1.30, "e": 1.54, "delay_s": 0.000, "gain_db": -1.5, "tight": True},
        {"src": "foley_holster_draw",  "s": 0.04, "e": 0.48, "delay_s": 0.110, "gain_db": -2.5, "af": "lowpass=f=3600", "tight": True},
    ]},
    {"out": "sfx/dr_gun_spin.ogg", "kind": "sfx", "trim": False, "lufs": -12.5, "hp": 110, "fi": 2.0, "fo": 60.0, "comp_fo": 80.0, "layers": [
        {"src": "foley_revolver_cock", "s": 0.58, "e": 1.54, "delay_s": 0.000, "gain_db":  0.0, "tight": True},
        {"src": "foley_holster_draw",  "s": 0.02, "e": 0.34, "delay_s": 0.040, "gain_db": -9.0, "af": "highpass=f=450", "tight": True},
    ]},
    {"out": "sfx/dr_slide_click_01.ogg", "src": "foley_gun_slide_rack", "s": 2.90, "e": 3.30, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -13.5, "hp": 140, "fi": 2.0, "fo": 24.0},
    {"out": "sfx/dr_slide_click_02.ogg", "src": "foley_revolver_cock",  "s": 0.58, "e": 0.80, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -13.5, "hp": 160, "fi": 2.0, "fo": 20.0},
    {"out": "sfx/dr_slide_click_03.ogg", "src": "foley_gun_slide_rack", "s": 1.10, "e": 1.48, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -13.5, "hp": 140, "fi": 2.0, "fo": 24.0},

    # --- 6. DEKARED PHYSICAL ATHLETIC COMBAT BOOT FOOTSTEPS (<=3ms ONSET!), LANDING & SKID FOLEY! ---
    {"out": "sfx/dr_step_asphalt_01.ogg", "src": "foley_concrete_walk", "s": 0.18, "e": 0.36, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -16.2, "hp": 60, "lp": 6400, "fi": 2.0, "fo": 20.0},
    {"out": "sfx/dr_step_asphalt_02.ogg", "src": "foley_concrete_walk", "s": 0.70, "e": 0.88, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -16.2, "hp": 60, "lp": 6400, "fi": 2.0, "fo": 20.0},
    {"out": "sfx/dr_step_asphalt_03.ogg", "src": "foley_concrete_walk", "s": 3.35, "e": 3.53, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -16.2, "hp": 60, "lp": 6400, "fi": 2.0, "fo": 20.0},
    {"out": "sfx/dr_step_asphalt_04.ogg", "src": "foley_concrete_walk", "s": 4.92, "e": 5.12, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -16.2, "hp": 60, "lp": 6400, "fi": 2.0, "fo": 20.0},
    {"out": "sfx/dr_step_metal_01.ogg",   "src": "foley_boots_walk",    "s": 3.28, "e": 3.52, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -15.5, "hp": 75, "lp": 8500, "fi": 2.0, "fo": 22.0, "af": "equalizer=f=1850:t=q:w=1.8:g=3.5,equalizer=f=4800:t=q:w=1.6:g=4.0"},
    {"out": "sfx/dr_step_metal_02.ogg",   "src": "foley_boots_walk",    "s": 6.33, "e": 6.55, "mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -15.5, "hp": 75, "lp": 8500, "fi": 2.0, "fo": 22.0, "af": "equalizer=f=1950:t=q:w=1.8:g=3.5,equalizer=f=5000:t=q:w=1.6:g=4.0"},
    {"out": "sfx/dr_step_metal_03.ogg",   "src": "foley_boots_walk",    "s": 10.12,"e": 10.35,"mode": "raw", "tight": True, "kind": "sfx", "trim": False, "lufs": -15.5, "hp": 75, "lp": 8500, "fi": 2.0, "fo": 22.0, "af": "equalizer=f=1750:t=q:w=1.8:g=3.5,equalizer=f=4600:t=q:w=1.6:g=4.0"},
    {"out": "sfx/dr_land.ogg", "kind": "sfx", "trim": False, "lufs": -12.6, "hp": 42, "lp": 5200, "fi": 2.0, "fo": 35.0, "comp_fo": 45.0, "layers": [
        {"src": "foley_boots_walk",    "s": 7.80, "e": 8.02, "delay_s": 0.000, "gain_db":  0.0, "af": "equalizer=f=95:t=q:w=1.2:g=4.0", "tight": True},
        {"src": "foley_boots_walk",    "s": 18.40,"e": 18.68,"delay_s": 0.036, "gain_db": -2.5, "tight": True},
        {"src": "foley_holster_draw",  "s": 0.02, "e": 0.32, "delay_s": 0.025, "gain_db": -10.5,"af": "lowpass=f=2400", "tight": True},
    ]},
    {"out": "sfx/dr_boot_skid.ogg", "kind": "sfx", "trim": False, "lufs": -14.2, "hp": 80, "lp": 6400, "fi": 2.0, "fo": 30.0, "comp_fo": 40.0, "layers": [
        {"src": "foley_concrete_walk", "s": 4.92, "e": 5.12, "delay_s": 0.000, "gain_db": -1.0, "tight": True},
        {"src": "foley_holster_draw",  "s": 0.00, "e": 0.36, "delay_s": 0.015, "gain_db": -4.5, "af": "highpass=f=360", "tight": True},
    ]},

    # --- 7. AUTHENTIC JAPANESE BANBAN AKAZA VOICES (FULL UNCHOPPED SYLLABLES + MONO-CENTERED MDX ISOLATION!) ---
    # Stitched Banban SOLO: "Emergency! Dekaranger!" (tight 90ms pacing, zero 0.75s dead air, zero henshin burst bleed!)
    {"out": "voice/vo_dr_emergency.ogg", "kind": "voice", "trim": False, "lufs": -12.4, "hp": 115, "lp": 12000, "fi": 12.0, "fo": 140.0, "af": "equalizer=f=3600:t=q:w=1.2:g=2.2", "stitch": [
        ("dr_20th_battle",  1.02,  1.86, "vocal_clean"),  # Banban SOLO "Emergency!"
        ("dr_solo_henshin", 15.50, 17.28, "vocal_clean"), # Banban SOLO "Dekaranger!"
    ], "gap": 0.09},
    # Complete UNCHOPPED Banban SOLO Roll Call: "Hitotsu! Hidou na akuji wo nikumi! DekaReddo!"
    {"out": "voice/vo_dr_rollcall.ogg", "kind": "voice", "trim": False, "lufs": -12.2, "hp": 115, "lp": 12000, "fi": 14.0, "fo": 140.0, "af": "equalizer=f=3800:t=q:w=1.2:g=2.4", "stitch": [
        ("dr_henshin_rollcall", 26.12, 27.02, "vocal_clean"), # Complete intact "1! Hitotsu!" (full "Hi-"!)
        ("dr_solo_henshin",     44.45, 47.08, "vocal_clean"), # Full "Hidou na akuji wo nikumi!"
        ("dr_solo_henshin",     35.10, 36.26, "vocal_clean"), # Full "DekaReddo!" (clean tail!)
    ], "gap": 0.11},
    # Full unchopped "Jajjimento!" (cleanly excised stray pre-roll & post-roll fragments!)
    {"out": "voice/vo_dr_judgement.ogg",       "src": "dr_20th_battle",  "s": 116.03,"e": 116.80,"mode": "vocal_clean", "kind": "voice", "trim": False, "lufs": -12.4, "hp": 125, "lp": 12500, "fi": 12.0, "fo": 90.0, "af": "equalizer=f=3800:t=q:w=1.2:g=2.2"},
    # Full unchopped "Deriito kyoka!" (cleanly excised 0.00-0.23s pre-roll grunt!)
    {"out": "voice/vo_dr_delete_approved.ogg", "src": "dr_20th_battle",  "s": 133.81,"e": 135.10,"mode": "vocal_clean", "kind": "voice", "trim": False, "lufs": -12.4, "hp": 125, "lp": 12500, "fi": 15.0, "fo": 140.0},
    # Bright crisp "Saa, ikuze!" (high-shelf clarity restore so it matches 8kHz broadcast brightness!)
    {"out": "voice/vo_dr_magnum_draw.ogg",     "src": "dr_20th_battle",  "s": 19.65, "e": 21.65, "mode": "vocal_clean", "kind": "voice", "trim": False, "gentle": True, "lufs": -12.4, "hp": 120, "lp": 12500, "fi": 14.0, "fo": 150.0, "af": "highshelf=f=3200:g=5.5,equalizer=f=1200:t=q:w=1.0:g=-1.8"},
    # Full Banban "Ikki ni iku ze!!" (bright broadcast level + smooth fade!)
    {"out": "voice/vo_dr_hybrid_01.ogg",       "src": "dr_solo_henshin", "s": 8.32,  "e": 10.90, "mode": "vocal_clean", "kind": "voice", "trim": False, "gentle": True, "lufs": -11.5, "hp": 125, "lp": 12500, "fi": 14.0, "fo": 180.0, "af": "equalizer=f=3800:t=q:w=1.2:g=2.8"},
    # Iconic Banban finisher charge cry "Chototsu Moushin!" (intact opening, clean heroic delivery!)
    {"out": "voice/vo_dr_hybrid_02.ogg",       "src": "dr_20th_battle",  "s": 71.75, "e": 73.26, "mode": "vocal_clean", "kind": "voice", "trim": False, "lufs": -12.0, "hp": 120, "lp": 12500, "fi": 15.0, "fo": 130.0, "af": "equalizer=f=4000:t=q:w=1.2:g=2.8"},
    {"out": "voice/vo_dr_command_01.ogg",      "src": "dr_gavan_rollcall","s": 0.00, "e": 1.92,  "mode": "vocal_clean", "kind": "voice", "trim": False, "gentle": True, "lufs": -12.4, "hp": 115, "lp": 12500, "fi": 12.0, "fo": 160.0},
    {"out": "voice/vo_dr_command_02.ogg",      "src": "dr_20th_battle",  "s": 52.35, "e": 55.55, "mode": "vocal_clean", "kind": "voice", "trim": False, "gentle": True, "lufs": -12.4, "hp": 115, "lp": 12500, "fi": 12.0, "fo": 160.0},
    {"out": "voice/vo_dr_command_03.ogg",      "src": "dr_gavan_rollcall","s": 47.90, "e": 49.06, "mode": "raw",         "kind": "voice", "trim": False, "gentle": True, "lufs": -12.4, "hp": 115, "lp": 12500, "fi": 12.0, "fo": 140.0},
    # Spotless "Yosshaa!!" (trimmed 0.16..1.72s to remove pre-roll grunt & post-roll fragment, full broadcast peak!)
    {"out": "voice/vo_dr_victory_01.ogg",      "src": "dr_20th_battle",  "s": 78.64, "e": 80.20, "mode": "vocal_clean", "kind": "voice", "trim": False, "lufs": -11.8, "hp": 115, "lp": 12500, "fi": 14.0, "fo": 90.0},
    {"out": "voice/vo_dr_victory_02.ogg",      "src": "dr_gavan_rollcall","s": 203.65,"e": 205.05,"mode": "vocal_clean", "kind": "voice", "trim": False, "gentle": True, "lufs": -12.2, "hp": 115, "lp": 12500, "fi": 12.0, "fo": 160.0},
    {"out": "voice/vo_dr_effort_01.ogg",       "src": "dr_20th_battle",  "s": 38.55, "e": 39.65, "mode": "vocal_clean", "kind": "voice", "trim": False, "gentle": True, "lufs": -12.4, "hp": 120, "lp": 12000, "fi": 10.0, "fo": 130.0},
    {"out": "voice/vo_dr_effort_02.ogg",       "src": "dr_20th_battle",  "s": 87.68, "e": 89.10, "mode": "vocal_clean", "kind": "voice", "trim": False, "gentle": True, "lufs": -12.5, "hp": 120, "lp": 12000, "fi": 10.0, "fo": 140.0},
    {"out": "voice/vo_dr_effort_03.ogg",       "src": "dr_20th_battle",  "s": 40.08, "e": 41.45, "mode": "vocal_clean", "kind": "voice", "trim": False, "gentle": True, "lufs": -12.5, "hp": 120, "lp": 12000, "fi": 10.0, "fo": 140.0},
]


def main() -> None:
    t0 = time.time()
    report = []
    print(f"=== Building {len(MANIFEST)} Pass-2 Broadcast-Polished DekaRed (#01) OGG Clips ===", flush=True)
    for idx, item in enumerate(MANIFEST, 1):
        out_rel = item["out"]
        out_abs = os.path.join(OUT_ROOT, out_rel)
        tag = out_rel.replace("/", "_").replace(".ogg", "")
        if "stitch" in item:
            src_wav = stitch_vocals(item["stitch"], item.get("gap", 0.10), tag)
        elif "layers" in item:
            src_wav = composite_layers(
                item["layers"], tag,
                total_fo_ms=item.get("comp_fo", 80.0),
                max_dur_s=item.get("max_dur", 0.0),
                crescendo=item.get("crescendo", False),
            )
        else:
            src_wav = extract_stem(
                item["src"], item["s"], item["e"],
                item.get("mode", "raw"), tag,
                tighten_onset=item.get("tight", False),
            )
            if item.get("gentle", False):
                a, sr_g = sf.read(src_wav, dtype="float32", always_2d=True)
                a = _gentle_trim(a, sr_g, thresh_db=-44.0, lead_ms=22.0, trail_ms=140.0)
                a = _apply_smooth_fades(a, sr_g, fi_ms=item.get("fi", 12.0), fo_ms=item.get("fo", 140.0))
                gw = os.path.join(STEM_CACHE, f"{tag}_gentle.wav")
                sf.write(gw, a, sr_g, subtype="PCM_16")
                src_wav = gw

        metrics = fas.master_audio(
            src=src_wav,
            dst=out_abs,
            kind=item.get("kind", "sfx"),
            fade_in_ms=item.get("fi"),
            fade_out_ms=item.get("fo"),
            trim_silence=item.get("trim", False),
            silence_db=-46.0,
            target_lufs=item.get("lufs"),
            highpass_hz=item.get("hp"),
            lowpass_hz=item.get("lp"),
            denoise_nr=4.5 if item.get("kind") == "voice" else 0.0,
            extra_af=item.get("af", ""),
        )
        metrics["out"] = out_rel
        metrics["size_kb"] = round(os.path.getsize(out_abs) / 1024.0, 1)
        report.append(metrics)
        print(
            f"[{idx:02d}/{len(MANIFEST)}] {out_rel:34s} "
            f"dur={metrics['duration_s']:5.2f}s peak={metrics['peak_dbfs']:6.2f}dB "
            f"rms={metrics['rms_dbfs']:6.2f}dB clip={metrics['clipped_samples']} ({metrics['size_kb']} KB)",
            flush=True,
        )

    bad = [r for r in report if r["clipped_samples"] > 0 or r["duration_s"] < 0.08 or r["peak_dbfs"] < -24.0]
    with open(QA_REPORT, "w", encoding="utf-8") as f:
        json.dump({"count": len(report), "issues": bad, "clips": report}, f, indent=2)
    print(f"\nDONE in {time.time() - t0:.1f}s | Clips={len(report)} | Issues={len(bad)} | QA={QA_REPORT}")
    if bad:
        print("ISSUES:", json.dumps(bad, indent=2))
        sys.exit(1)


if __name__ == "__main__":
    main()
