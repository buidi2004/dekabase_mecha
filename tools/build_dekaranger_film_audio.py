#!/usr/bin/env python3
"""
Master Dekaranger Film Audio Extraction, AI Stem Separation & Mastering Pipeline.
Extracts 100% authentic movie/TV-show SFX, physical mecha sounds, Japanese voice
callouts, and seamless beat-matched OST BGM directly from Tokusou Sentai Dekaranger
film/episode audio — ZERO procedural/synthesized/stock audio!

Run with:
  /home/buidi/Documents/dekabase_mecha/work/.audio_venv/bin/python tools/build_dekaranger_film_audio.py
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
STEM_CACHE = os.path.join(ROOT, "work", "film_stems", "mdx_cache")
OUT_ROOT = os.path.join(ROOT, "assets", "audio")
QA_REPORT = os.path.join(ROOT, "work", "film_audio_qa_report.json")

sys.path.insert(0, os.path.join(ROOT, "tools"))
import film_audio_separator as fas
import local_mdx_separate as mdx

os.makedirs(STEM_CACHE, exist_ok=True)
os.makedirs(os.path.join(OUT_ROOT, "sfx"), exist_ok=True)
os.makedirs(os.path.join(OUT_ROOT, "voice"), exist_ok=True)
os.makedirs(os.path.join(OUT_ROOT, "bgm"), exist_ok=True)
os.makedirs(os.path.join(OUT_ROOT, "ambience"), exist_ok=True)

# Lazily loaded ONNX sessions so we load each model only once!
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


def extract_with_mdx(
    src_key: str,
    start: float,
    end: float,
    mode: str,
    cache_tag: str,
    pad_s: float = 1.5,
) -> str:
    """
    mode:
      - 'raw': direct slice from 44.1kHz film WAV (for already zero-BGM/zero-voice scenes!)
      - 'vocal': isolate crisp Japanese voice via Kim_Vocal_2.onnx (removes BGM & explosions!)
      - 'no_vocal': remove voices/singing via Kim_Vocal_2.onnx residual (keeps pure SFX!)
      - 'sfx_clean_bass': Kim_Vocal_2 residual + gentle 50% kuielab_b_bass subtraction for BGM-heavy mecha clips
    """
    raw_wav = os.path.join(RAW_DIR, f"{src_key}.wav")
    total_dur = fas.ffprobe_duration(raw_wav)
    p_start = max(0.0, start - pad_s)
    p_end = min(total_dur, end + pad_s)
    rel_start = start - p_start
    rel_end = end - p_start

    out_wav = os.path.join(STEM_CACHE, f"{cache_tag}_{mode}.wav")
    if os.path.exists(out_wav) and os.path.getsize(out_wav) > 4000:
        return out_wav

    if mode == "raw":
        fas.cut_segment(raw_wav, out_wav, start, end, sr=44100, channels=2)
        return out_wav

    with tempfile.TemporaryDirectory() as td:
        padded_wav = os.path.join(td, "padded.wav")
        fas.cut_segment(raw_wav, padded_wav, p_start, p_end, sr=44100, channels=2)
        audio, sr = sf.read(padded_wav, dtype="float32", always_2d=True)
        if audio.shape[1] == 1:
            audio = np.repeat(audio, 2, axis=1)
        audio_ch = audio[:, :2].T  # (2, N)

        mpath, sess, meta = get_mdx_session("Kim_Vocal_2.onnx")
        voc, no_voc = mdx.separate_mdx(audio_ch, mpath, overlap=0.35, sess=sess, meta=meta)

        if mode == "vocal":
            chosen = voc
        elif mode == "no_vocal":
            chosen = no_voc
        elif mode == "sfx_clean_bass":
            # Gently attenuate musical bass guitar bleed while preserving sub-impact punch
            bmpath, bsess, bmeta = get_mdx_session("kuielab_b_bass.onnx")
            bass, _ = mdx.separate_mdx(no_voc, bmpath, overlap=0.25, sess=bsess, meta=bmeta)
            chosen = np.clip(no_voc - 0.45 * bass, -1.0, 1.0)
        else:
            raise ValueError(f"Unknown mode: {mode}")

        full_out = os.path.join(td, "sep_full.wav")
        sf.write(full_out, chosen.T, sr, subtype="PCM_16")
        fas.cut_segment(full_out, out_wav, rel_start, rel_end, sr=44100, channels=2)

    return out_wav


def stitch_vocal_pair(src_key: str, segs: list[tuple[float, float]], gap_s: float, cache_tag: str) -> str:
    """Extract multiple voice phrases via Kim_Vocal_2.onnx and stitch cleanly with short pause."""
    out_wav = os.path.join(STEM_CACHE, f"{cache_tag}_stitched.wav")
    if os.path.exists(out_wav) and os.path.getsize(out_wav) > 4000:
        return out_wav
    parts = []
    sr_out = 44100
    for idx, (s, e) in enumerate(segs):
        w = extract_with_mdx(src_key, s, e, "vocal", f"{cache_tag}_p{idx}", pad_s=1.4)
        a, sr_out = sf.read(w, dtype="float32", always_2d=True)
        # Micro fade edges (12ms)
        fn = min(int(0.012 * sr_out), len(a) // 4)
        if fn > 1:
            ramp = np.linspace(0.0, 1.0, fn, dtype=np.float32)[:, None]
            a[:fn] *= ramp
            a[-fn:] *= ramp[::-1]
        parts.append(a)
        if idx < len(segs) - 1 and gap_s > 0.0:
            parts.append(np.zeros((int(gap_s * sr_out), a.shape[1]), dtype=np.float32))
    merged = np.concatenate(parts, axis=0)
    sf.write(out_wav, merged, sr_out, subtype="PCM_16")
    return out_wav


# ==============================================================================
# COMPLETE FILM-EXTRACTED AUDIO MANIFEST (52 100% AUTHENTIC DEKARANGER CLIPS)
# ==============================================================================
MANIFEST = [
    # --- 1. MASTER LICENSE, HENSHIN & JUDGEMENT TIME (100% ZERO-BGM CLEAN!) ---
    {"out": "sfx/henshin.ogg",         "src": "sfx_dm_henshin",     "s": 0.04, "e": 4.36, "mode": "raw", "kind": "sfx", "trim": True,  "lufs": -12.5},
    {"out": "sfx/judge_open.ogg",      "src": "sfx_judgement_both", "s": 0.02, "e": 0.78, "mode": "raw", "kind": "sfx", "trim": True,  "lufs": -13.0},
    {"out": "sfx/judge_start.ogg",     "src": "sfx_judgement_both", "s": 2.45, "e": 4.05, "mode": "raw", "kind": "sfx", "trim": True,  "lufs": -13.5},
    {"out": "sfx/judge_tick_o.ogg",    "src": "sfx_judgement_std",  "s": 5.10, "e": 5.20, "mode": "raw", "kind": "sfx", "trim": False, "lufs": -14.0, "fi": 2.0, "fo": 12.0},
    {"out": "sfx/judge_tick_x.ogg",    "src": "sfx_judgement_std",  "s": 5.00, "e": 5.10, "mode": "raw", "kind": "sfx", "trim": False, "lufs": -14.0, "fi": 2.0, "fo": 12.0},
    {"out": "sfx/judge_guilty.ogg",    "src": "sfx_judgement_std",  "s": 17.94,"e": 19.78,"mode": "raw", "kind": "sfx", "trim": True,  "lufs": -11.5},
    {"out": "sfx/judge_innocent.ogg",  "src": "sfx_judgement_both", "s": 19.22,"e": 21.00,"mode": "raw", "kind": "sfx", "trim": True,  "lufs": -12.0},
    {"out": "sfx/judge_contain.ogg",   "src": "hd_crawler_launch",  "s": 221.55,"e": 224.55,"mode": "no_vocal","kind": "sfx","trim": True,"lufs": -13.0, "hp": 140},

    # --- 2. DEKAMASTER ARMORED SUIT FOOTSTEPS, D-SWORD VEGA & COMBAT (100% ZERO-BGM!) ---
    {"out": "sfx/dm_step_01.ogg",          "src": "ep16_dm_fight", "s": 21.62, "e": 21.82, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -17.5, "hp": 65, "lp": 1100, "fi": 3.0, "fo": 18.0},
    {"out": "sfx/dm_step_02.ogg",          "src": "ep16_dm_fight", "s": 25.46, "e": 25.68, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -17.5, "hp": 65, "lp": 1050, "fi": 3.0, "fo": 18.0},
    {"out": "sfx/dm_step_03.ogg",          "src": "ep16_dm_fight", "s": 23.42, "e": 23.62, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -17.5, "hp": 65, "lp": 1150, "fi": 3.0, "fo": 18.0},
    {"out": "sfx/dm_land.ogg",             "src": "ep16_dm_fight", "s": 25.43, "e": 25.82, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -13.5, "hp": 50, "lp": 1400, "fi": 3.0, "fo": 25.0},
    {"out": "sfx/sword_draw.ogg",          "src": "ep16_dm_fight", "s": 71.75, "e": 74.30, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 110},
    {"out": "sfx/sword_sheath.ogg",        "src": "ep16_dm_fight", "s": 126.62,"e": 127.45,"mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.5, "hp": 220},
    {"out": "sfx/sword_slash_01.ogg",      "src": "ep16_dm_fight", "s": 74.78, "e": 75.52, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 90},
    {"out": "sfx/sword_slash_02.ogg",      "src": "ep16_dm_fight", "s": 75.88, "e": 76.65, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 90},
    {"out": "sfx/sword_slash_03.ogg",      "src": "ep16_dm_fight", "s": 83.82, "e": 84.52, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 90},
    {"out": "sfx/sword_slash_heavy_01.ogg","src": "ep16_dm_fight", "s": 78.72, "e": 79.48, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -11.0, "hp": 70},
    {"out": "sfx/sword_slash_heavy_02.ogg","src": "ep16_dm_fight", "s": 112.92,"e": 114.00,"mode": "no_vocal", "kind": "sfx", "trim": True, "lufs": -11.0, "hp": 80},
    {"out": "sfx/melee_strike_01.ogg",     "src": "ep16_dm_fight", "s": 21.58, "e": 21.96, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 60},
    {"out": "sfx/melee_strike_02.ogg",     "src": "ep16_dm_fight", "s": 23.38, "e": 24.10, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 60},
    {"out": "sfx/melee_strike_03.ogg",     "src": "ep16_dm_fight", "s": 25.43, "e": 25.86, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -11.5, "hp": 55},
    {"out": "sfx/hit_spark_01.ogg",        "src": "ep16_dm_fight", "s": 80.42, "e": 80.82, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 80},
    {"out": "sfx/hit_spark_02.ogg",        "src": "ep16_dm_fight", "s": 80.84, "e": 81.26, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 80},
    {"out": "sfx/hit_spark_03.ogg",        "src": "ep16_dm_fight", "s": 84.58, "e": 85.16, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.0, "hp": 80},
    {"out": "sfx/hit_heavy_01.ogg",        "src": "ep16_dm_fight", "s": 36.52, "e": 36.96, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -11.0, "hp": 50},
    {"out": "sfx/hit_heavy_02.ogg",        "src": "ep16_dm_fight", "s": 81.42, "e": 81.82, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -11.0, "hp": 50},
    {"out": "sfx/deflect_01.ogg",          "src": "ep16_dm_fight", "s": 76.78, "e": 77.26, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -11.5, "hp": 140},
    {"out": "sfx/deflect_02.ogg",          "src": "ep16_dm_fight", "s": 77.82, "e": 78.60, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -11.5, "hp": 140},
    {"out": "sfx/deflect_03.ogg",          "src": "ep16_dm_fight", "s": 85.32, "e": 86.35, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -11.5, "hp": 140},
    {"out": "sfx/phantom_dash_01.ogg",     "src": "ep16_dm_fight", "s": 35.62, "e": 35.98, "mode": "raw", "kind": "sfx", "trim": True, "lufs": -12.5, "hp": 80},
    {"out": "sfx/phantom_dash_02.ogg",     "src": "ep16_dm_fight", "s": 38.62, "e": 39.08, "mode": "raw", "kind": "sfx", "trim": False,"lufs": -12.0, "hp": 80, "fi": 3.0, "fo": 22.0},
    {"out": "sfx/vega_impulse.ogg",        "src": "ep16_dm_fight", "s": 110.20,"e": 112.90,"mode": "no_vocal", "kind": "sfx", "trim": True, "lufs": -11.0, "hp": 50},
    {"out": "sfx/vega_wave_rip.ogg",       "src": "ep16_dm_fight", "s": 120.22,"e": 121.05,"mode": "no_vocal", "kind": "sfx", "trim": True, "lufs": -10.5, "hp": 60},

    # --- 3. ALIENIZER LASERS & TOKUSATSU EXPLOSIONS (100% ZERO-BGM!) ---
    {"out": "sfx/laser_shot_01.ogg",      "src": "ep13_henshin_rollcall", "s": 27.08, "e": 27.46, "mode": "raw", "kind": "sfx",   "trim": True, "lufs": -13.0, "hp": 120},
    {"out": "sfx/laser_shot_02.ogg",      "src": "ep16_dm_fight",         "s": 67.54, "e": 68.06, "mode": "raw", "kind": "sfx",   "trim": True, "lufs": -13.0, "hp": 100},
    {"out": "sfx/explosion_01.ogg",       "src": "ep16_dm_fight",         "s": 124.70,"e": 126.55,"mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/explosion_02.ogg",       "src": "ep16_dm_fight",         "s": 127.55,"e": 129.85,"mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/explosion_03.ogg",       "src": "ep13_henshin_rollcall", "s": 30.38, "e": 33.80, "mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/explosion_giant_01.ogg", "src": "hd_crawler_launch",     "s": 236.20,"e": 239.20,"mode": "no_vocal", "kind": "mecha", "trim": True, "lufs": -10.5},
    {"out": "sfx/explosion_giant_02.ogg", "src": "ep44_dekabase_robo",    "s": 110.20,"e": 115.20,"mode": "sfx_clean_bass", "kind": "mecha", "trim": True, "lufs": -10.5},

    # --- 4. DEKABASE ROBOT PHYSICAL & MECHANICAL SOUNDS (100% FILM, ZERO/MINIMAL BGM!) ---
    {"out": "sfx/spd_siren.ogg",              "src": "ep49_dekabase_siren",  "s": 60.80, "e": 64.85, "mode": "raw", "kind": "sfx",   "trim": True, "lufs": -12.5, "hp": 180},
    {"out": "sfx/transform_base_crawler.ogg", "src": "ep49_dekabase_siren",  "s": 3.00,  "e": 9.60,  "mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/transform_crawler_robo.ogg", "src": "hd_robo_first_fight",  "s": 97.70, "e": 106.50,"mode": "sfx_clean_bass", "kind": "mecha", "trim": True, "lufs": -11.5},
    # Pure ZERO-BGM massive hydraulic structural clamp & lock-in!
    {"out": "sfx/transform_lock_clank.ogg",   "src": "ep49_dekabase_siren",  "s": 19.12, "e": 20.55, "mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.0},
    # Physical Giant 86m Robot Footsteps (4 distinct ZERO-MUSIC seismic steel stomps!)
    {"out": "sfx/mecha_step_01.ogg",          "src": "ep49_dekabase_siren",  "s": 4.80,  "e": 6.55,  "mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/mecha_step_02.ogg",          "src": "ep49_dekabase_siren",  "s": 118.18,"e": 119.38,"mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.5, "lp": 520},
    {"out": "sfx/mecha_step_03.ogg",          "src": "ep49_dekabase_siren",  "s": 135.85,"e": 137.10,"mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.5, "lp": 540},
    {"out": "sfx/mecha_step_04.ogg",          "src": "hd_crawler_launch",    "s": 258.50,"e": 260.05,"mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.5, "lp": 900},
    # Physical Mechanical Hydraulics, Servos, Steam Vent, Doors & Bridge Consoles (100% ZERO-BGM!)
    {"out": "sfx/mecha_hydraulic.ogg",        "src": "jp_dekabase_gattai",   "s": 59.55, "e": 61.82, "mode": "raw", "kind": "mecha", "trim": True, "lufs": -12.5},
    {"out": "sfx/mecha_turbine_shift.ogg",    "src": "ep49_dekabase_siren",  "s": 14.55, "e": 17.45, "mode": "raw", "kind": "mecha", "trim": True, "lufs": -12.5},
    {"out": "sfx/mecha_steam_vent.ogg",       "src": "ep49_dekabase_siren",  "s": 6.80,  "e": 8.90,  "mode": "raw", "kind": "mecha", "trim": True, "lufs": -13.0},
    {"out": "sfx/hq_door_servo.ogg",          "src": "ep49_dekabase_siren",  "s": 3.00,  "e": 4.75,  "mode": "raw", "kind": "sfx",   "trim": True, "lufs": -13.5},
    {"out": "sfx/hq_shutter_roll.ogg",        "src": "hd_robo_first_fight",  "s": 54.50, "e": 56.85, "mode": "raw", "kind": "sfx",   "trim": True, "lufs": -13.5, "hp": 60},
    {"out": "sfx/hq_airdrop_chute.ogg",       "src": "ep49_dekabase_siren",  "s": 3.02,  "e": 5.20,  "mode": "raw", "kind": "sfx",   "trim": True, "lufs": -12.0, "hp": 45},
    {"out": "sfx/hq_console_beep.ogg",        "src": "ep49_dekabase_siren",  "s": 109.20,"e": 111.30,"mode": "raw", "kind": "sfx",   "trim": True, "lufs": -14.0, "hp": 200},
    {"out": "sfx/hq_radar_ping.ogg",          "src": "hd_robo_first_fight",  "s": 94.50, "e": 95.75, "mode": "raw", "kind": "sfx",   "trim": True, "lufs": -14.0, "hp": 220},
    {"out": "sfx/hq_cockpit_chime.ogg",       "src": "hd_robo_first_fight",  "s": 65.50, "e": 68.40, "mode": "raw", "kind": "sfx",   "trim": True, "lufs": -14.0, "hp": 180},
    {"out": "sfx/boss_charge.ogg",            "src": "ep30_dekabase_missiles","s": 5.50, "e": 7.45,  "mode": "raw", "kind": "mecha", "trim": True, "lufs": -13.0, "hp": 60},
    # DekaBase Heavy Weapons & Energy Shield Physics (tight snappy LMB onset!)
    {"out": "sfx/mecha_cannon_01.ogg",        "src": "ep49_dekabase_siren",  "s": 19.65, "e": 21.45, "mode": "raw", "kind": "mecha", "trim": True, "lufs": -11.0},
    {"out": "sfx/mecha_cannon_02.ogg",        "src": "hd_crawler_launch",    "s": 80.75, "e": 83.10, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/mecha_punch.ogg",            "src": "hd_robo_first_fight",  "s": 213.40,"e": 215.48,"mode": "sfx_clean_bass", "kind": "mecha", "trim": True, "lufs": -10.5},
    {"out": "sfx/mecha_knee_laser.ogg",       "src": "ep16_dekabase_robo",   "s": 20.00, "e": 22.80, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/mecha_missile.ogg",          "src": "hd_robo_first_fight",  "s": 222.50,"e": 226.05,"mode": "sfx_clean_bass", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/mecha_shield.ogg",           "src": "ep49_dekabase_siren",  "s": 17.82, "e": 19.85, "mode": "raw", "kind": "mecha", "trim": True, "lufs": -12.0},
    {"out": "sfx/mecha_armor_hit.ogg",        "src": "ep49_dekabase_siren",  "s": 95.80, "e": 98.20, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/volcanic_buster_charge.ogg", "src": "ep16_dekabase_robo",   "s": 44.00, "e": 47.25, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True, "lufs": -11.5},
    {"out": "sfx/volcanic_buster_fire.ogg",   "src": "ep30_dekabase_missiles","s": 14.30,"e": 19.10, "mode": "no_vocal", "kind": "mecha", "trim": True, "lufs": -10.0},

    # --- 5. AUTHENTIC JAPANESE VOICE CALLOUTS (MDX Kim_Vocal_2 ISOLATED!) ---
    {"out": "voice/vo_emergency_henshin.ogg", "stitch": ("ep13_henshin_rollcall", [(120.70, 121.55), (122.78, 123.66)], 0.14), "kind": "voice", "lufs": -13.0},
    {"out": "voice/vo_rollcall.ogg",          "src": "ep13_henshin_rollcall", "s": 143.10,"e": 150.45,"mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_dsword_vega.ogg",       "src": "ep16_dm_fight",         "s": 68.08, "e": 69.38, "mode": "vocal", "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_judgement.ogg",         "src": "sfx_judgement_std",     "s": 0.03,  "e": 1.20,  "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_delete_approved.ogg",   "src": "ep16_dm_fight",         "s": 104.85,"e": 105.62,"mode": "vocal", "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_vega_slash.ogg",        "src": "dm_judgement_vega",     "s": 93.20, "e": 94.75, "mode": "vocal", "kind": "voice", "trim": True, "lufs": -12.5},
    {"out": "voice/vo_victory_complete.ogg",  "src": "dm_judgement_vega",     "s": 119.55,"e": 121.30,"mode": "vocal", "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_command_01.ogg",        "src": "ep13_henshin_rollcall", "s": 59.80, "e": 62.65, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_command_02.ogg",        "src": "ep13_henshin_rollcall", "s": 74.90, "e": 77.95, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_dekabase_launch.ogg",   "src": "jp_dekabase_gattai",    "s": 84.38, "e": 87.18, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -12.5},
    {"out": "voice/vo_knee_beam.ogg",         "src": "ep16_dekabase_robo",    "s": 18.28, "e": 20.02, "mode": "vocal", "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_finger_missile.ogg",    "src": "ep16_dekabase_robo",    "s": 31.68, "e": 33.10, "mode": "vocal", "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_volcanic_buster.ogg",   "src": "ep16_dekabase_robo",    "s": 47.18, "e": 50.02, "mode": "vocal", "kind": "voice", "trim": True, "lufs": -12.0},
    {"out": "voice/vo_gotchu.ogg",            "src": "ep16_dekabase_robo",    "s": 58.78, "e": 59.95, "mode": "vocal", "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_hq_evac_jp.ogg",        "src": "jp_dekabase_gattai",    "s": 62.10, "e": 69.95, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0, "hp": 110},
    {"out": "voice/vo_hq_evac_en.ogg",        "src": "jp_dekabase_gattai",    "s": 75.50, "e": 79.90, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0, "hp": 110},
    {"out": "voice/vo_dm_effort_01.ogg",      "src": "ep13_henshin_rollcall", "s": 165.38,"e": 166.05,"mode": "vocal", "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_dm_effort_02.ogg",      "src": "ep13_henshin_rollcall", "s": 53.02, "e": 53.82, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_hq_evac_jp.ogg",        "src": "jp_dekabase_gattai",    "s": 62.35, "e": 73.45, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0, "hp": 110},
    {"out": "voice/vo_hq_evac_en.ogg",        "src": "jp_dekabase_gattai",    "s": 75.50, "e": 79.90, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0, "hp": 110},
    {"out": "voice/vo_dm_effort_01.ogg",      "src": "ep13_henshin_rollcall", "s": 165.38,"e": 166.05,"mode": "vocal", "kind": "voice", "trim": True, "lufs": -13.0},
    {"out": "voice/vo_dm_effort_02.ogg",      "src": "ep13_henshin_rollcall", "s": 53.02, "e": 53.82, "mode": "raw",   "kind": "voice", "trim": True, "lufs": -13.0},

    # --- 5B. PASS 2 PHYSICAL FOOTSTEPS, HQ SHUTTER, AIRDROP, BOSS CHARGE, CONTAINMENT ---
    {"out": "sfx/hq_shutter_roll.ogg",        "src": "hd_robo_first_fight",   "s": 54.50, "e": 56.85, "mode": "raw",   "kind": "sfx",   "trim": True, "lufs": -13.5, "hp": 60},
    {"out": "sfx/hq_airdrop_chute.ogg",       "src": "ep49_dekabase_siren",   "s": 3.02,  "e": 5.20,  "mode": "raw",   "kind": "sfx",   "trim": True, "lufs": -12.0, "hp": 45},
    {"out": "sfx/hq_radar_ping.ogg",          "src": "hd_robo_first_fight",   "s": 94.50, "e": 95.75, "mode": "raw",   "kind": "sfx",   "trim": True, "lufs": -14.0, "hp": 220},
    {"out": "sfx/boss_charge.ogg",            "src": "ep30_dekabase_missiles","s": 5.50,  "e": 7.45,  "mode": "raw",   "kind": "mecha", "trim": True, "lufs": -13.0, "hp": 60},
    {"out": "sfx/judge_contain.ogg",          "src": "hd_crawler_launch",     "s": 221.55,"e": 224.55,"mode": "no_vocal","kind": "sfx", "trim": True, "lufs": -13.0, "hp": 140},
    {"out": "sfx/dm_step_01.ogg",             "src": "ep16_dm_fight",         "s": 21.62, "e": 21.82, "mode": "raw",   "kind": "sfx",   "trim": True, "lufs": -17.5, "hp": 65, "lp": 1100, "fi": 3.0, "fo": 18.0},
    {"out": "sfx/dm_step_02.ogg",             "src": "ep16_dm_fight",         "s": 25.46, "e": 25.68, "mode": "raw",   "kind": "sfx",   "trim": True, "lufs": -17.5, "hp": 65, "lp": 1050, "fi": 3.0, "fo": 18.0},
    {"out": "sfx/dm_step_03.ogg",             "src": "ep16_dm_fight",         "s": 23.42, "e": 23.62, "mode": "raw",   "kind": "sfx",   "trim": True, "lufs": -17.5, "hp": 65, "lp": 1150, "fi": 3.0, "fo": 18.0},
    {"out": "sfx/dm_land.ogg",                "src": "ep16_dm_fight",         "s": 25.43, "e": 25.82, "mode": "raw",   "kind": "sfx",   "trim": True, "lufs": -13.5, "hp": 50, "lp": 1400, "fi": 3.0, "fo": 25.0},

    # --- 6. PHYSICAL AMBIENCE & ENGINE LOOPS (SEAMLESS CROSSFADED!) ---
    {"out": "ambience/hq_reactor_loop.ogg",     "src": "ep49_dekabase_siren", "s": 7.00,  "e": 9.65,  "mode": "raw",      "kind": "mecha", "trim": False, "lufs": -22.0, "loop_xfade": 0.45},
    {"out": "ambience/crawler_treads_loop.ogg", "src": "hd_crawler_launch",   "s": 52.20, "e": 56.90, "mode": "no_vocal", "kind": "mecha", "trim": False, "lufs": -16.5, "loop_xfade": 0.65},

    # --- 7. AUTHENTIC DEKARANGER TV SHOW OST BGM LOOPS (BEAT-ALIGNED SEAMLESS!) ---
    {"out": "bgm/bgm_patrol_hq.ogg",   "src": "ost_dekamaster",    "s": 8.95,   "e": 38.04,  "mode": "raw", "kind": "bgm", "trim": False, "lufs": -18.5, "loop_xfade": 0.08},
    {"out": "bgm/bgm_foot_battle.ogg", "src": "ost_fierce_battle", "s": 0.56,   "e": 81.49,  "mode": "raw", "kind": "bgm", "trim": False, "lufs": -18.0, "loop_xfade": 0.08},
    {"out": "bgm/bgm_mecha_boss.ogg",  "src": "ost_mecha_battle",  "s": 104.05, "e": 152.91, "mode": "raw", "kind": "bgm", "trim": False, "lufs": -17.5, "loop_xfade": 0.08},

    # --- 8. PASS 8 FORENSIC 3-FORM TRANSFORMATION BROADCAST AUDIO (25 100% AUTHENTIC 2004 TOEI CLIPS!) ---
    # Beat 0 — Cockpit SWP34 Switches, SP/Master License Slot-In, PA Pre-Chime & Ignition Sub-Boom
    {"out": "sfx/tf_license_latch.ogg",       "src": "jp_dekabase_gattai",  "s": 306.75,"e": 307.68,"mode": "raw",            "kind": "sfx",   "trim": True,  "lufs": -11.5, "hp": 110, "tag3f": True},
    {"out": "sfx/tf_swp34_switches.ogg",      "src": "ep49_dekabase_siren", "s": 108.45,"e": 110.25,"mode": "raw",            "kind": "sfx",   "trim": True,  "lufs": -13.0, "hp": 1500, "tag3f": True},
    {"out": "sfx/tf_pa_chime.ogg",            "src": "ep44_dekabase_robo",  "s": 31.48, "e": 32.15, "mode": "no_vocal",       "kind": "sfx",   "trim": True,  "lufs": -12.5, "hp": 1200, "tag3f": True},
    {"out": "sfx/tf_ignition_boom.ogg",       "src": "jp_dekabase_gattai",  "s": 87.10, "e": 88.80, "mode": "raw",            "kind": "mecha", "trim": True,  "lufs": -10.5, "tag3f": True},

    # Form 1 (HQ 68m) -> Form 2 (Crawler 81.8m) Dedicated Film SFX & Japanese PA
    {"out": "sfx/tf_hq_klaxon_loop.ogg",      "src": "ep49_dekabase_siren", "s": 62.70, "e": 64.70, "mode": "raw",            "kind": "sfx",   "trim": False, "lufs": -13.5, "hp": 220, "loop_xfade": 0.12, "tag3f": True},
    {"out": "sfx/tf_hq_steam_vent.ogg",       "src": "ep49_dekabase_siren", "s": 6.80,  "e": 8.15,  "mode": "raw",            "kind": "mecha", "trim": True,  "lufs": -11.5, "hp": 120, "tag3f": True},
    {"out": "sfx/tf_hq_crane_descent.ogg",    "src": "hd_crawler_launch",   "s": 33.80, "e": 40.60, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True,  "lufs": -11.5, "tag3f": True},
    {"out": "sfx/tf_crawler_wing_slam.ogg",   "src": "hd_crawler_launch",   "s": 40.80, "e": 43.60, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True,  "lufs": -10.5, "tag3f": True},
    {"out": "sfx/tf_crawler_turret_lock.ogg", "src": "hd_crawler_launch",   "s": 44.80, "e": 47.20, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True,  "lufs": -11.5, "tag3f": True},
    {"out": "sfx/tf_crawler_engine_surge.ogg","src": "hd_crawler_launch",   "s": 50.60, "e": 53.50, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True,  "lufs": -11.0, "tag3f": True},
    {"out": "voice/vo_crawler_launch.ogg",    "src": "ep44_dekabase_robo",  "s": 20.00, "e": 22.80, "mode": "vocal",          "kind": "voice", "trim": True,  "lufs": -12.5, "hp": 110, "tag3f": True},
    {"out": "voice/vo_hq_crawler_pa.ogg",     "src": "jp_dekabase_gattai",  "s": 64.75, "e": 69.65, "mode": "vocal",          "kind": "voice", "trim": True,  "lufs": -12.5, "hp": 120, "tag3f": True},

    # Form 2 (Crawler 81.8m) -> Form 3 (DekaBase Robo 88.5m) Zero-BGM Broadcast PA, Mechanics & Fanfare
    {"out": "voice/vo_pa_standby_robot.ogg",  "src": "jp_dekabase_gattai",  "s": 88.80, "e": 91.60, "mode": "vocal",          "kind": "voice", "trim": True,  "lufs": -12.0, "hp": 110, "tag3f": True},
    {"out": "voice/vo_pa_arms_united.ogg",    "src": "jp_dekabase_gattai",  "s": 91.75, "e": 97.80, "mode": "raw",            "kind": "mecha", "trim": True,  "lufs": -11.0, "tag3f": True},
    {"out": "voice/vo_pa_all_set_up.ogg",     "src": "jp_dekabase_gattai",  "s": 104.10,"e": 107.40,"mode": "vocal",          "kind": "voice", "trim": True,  "lufs": -12.0, "hp": 110, "tag3f": True},
    {"out": "voice/vo_pa_stand_up.ogg",       "src": "ep44_dekabase_robo",  "s": 36.45, "e": 38.65, "mode": "vocal",          "kind": "voice", "trim": True,  "lufs": -12.0, "hp": 110, "tag3f": True},
    {"out": "voice/vo_pa_blast_off.ogg",      "src": "jp_dekabase_gattai",  "s": 131.90,"e": 135.40,"mode": "vocal",          "kind": "voice", "trim": True,  "lufs": -12.0, "hp": 110, "tag3f": True},
    {"out": "sfx/tf_robo_arm_swing.ogg",      "src": "jp_dekabase_gattai",  "s": 91.80, "e": 97.85, "mode": "no_vocal",       "kind": "mecha", "trim": True,  "lufs": -11.0, "tag3f": True},
    {"out": "sfx/tf_robo_blackout_drop.ogg",  "src": "ep49_dekabase_siren", "s": 8.10,  "e": 10.60, "mode": "raw",            "kind": "mecha", "trim": True,  "lufs": -11.5, "tag3f": True},
    {"out": "sfx/tf_robo_chest_triple_lock.ogg","src":"jp_dekabase_gattai", "s": 126.75,"e": 128.85,"mode": "raw",            "kind": "mecha", "trim": True,  "lufs": -10.5, "tag3f": True},
    {"out": "sfx/tf_robo_bridge_surge.ogg",   "src": "jp_dekabase_gattai",  "s": 128.80,"e": 131.00,"mode": "raw",            "kind": "mecha", "trim": True,  "lufs": -11.0, "tag3f": True},
    {"out": "sfx/tf_robo_head_spin_lock.ogg", "src": "jp_dekabase_gattai",  "s": 131.00,"e": 131.95,"mode": "raw",            "kind": "sfx",   "trim": True,  "lufs": -11.0, "tag3f": True},
    {"out": "sfx/tf_robo_visor_eye_glint.ogg","src": "ep49_dekabase_siren", "s": 57.95, "e": 58.88, "mode": "sfx_clean_bass", "kind": "mecha", "trim": True,  "lufs": -10.5, "tag3f": True},
    {"out": "sfx/tf_robo_fanfare_complete.ogg","src":"jp_dekabase_gattai",  "s": 136.80,"e": 143.10,"mode": "raw",            "kind": "bgm",   "trim": False, "lufs": -12.5, "fi": 15.0, "fo": 450.0, "tag3f": True},
    {"out": "sfx/tf_reverse_powerdown.ogg",   "src": "ep49_dekabase_siren", "s": 58.85, "e": 61.35, "mode": "raw",            "kind": "mecha", "trim": True,  "lufs": -12.0, "tag3f": True},
    {"out": "ambience/robo_gyro_loop.ogg",    "src": "ep49_dekabase_siren", "s": 14.40, "e": 17.50, "mode": "raw",            "kind": "mecha", "trim": False, "lufs": -18.5, "loop_xfade": 0.55, "tag3f": True},
]


def main():
    only_3f = "--only-3form" in sys.argv
    items = [it for it in MANIFEST if it.get("tag3f")] if only_3f else MANIFEST
    t_all = time.time()
    report = []
    total = len(items)
    for idx, item in enumerate(items, 1):
        out_rel = item["out"]
        out_abs = os.path.join(OUT_ROOT, out_rel)
        tag = out_rel.replace("/", "_").replace(".ogg", "")
        t0 = time.time()

        if "stitch" in item:
            src_key, segs, gap = item["stitch"]
            stem_wav = stitch_vocal_pair(src_key, segs, gap, tag)
            mode_used = "mdx_vocal_stitch"
        else:
            stem_wav = extract_with_mdx(
                item["src"], item["s"], item["e"], item["mode"], tag
            )
            mode_used = item["mode"]

        stats = fas.master_audio(
            stem_wav,
            out_abs,
            kind=item["kind"],
            trim_silence=item.get("trim", True),
            target_lufs=item.get("lufs"),
            highpass_hz=item.get("hp"),
            lowpass_hz=item.get("lp"),
            fade_in_ms=item.get("fi"),
            fade_out_ms=item.get("fo"),
            loop_crossfade_s=item.get("loop_xfade", 0.0),
        )
        stats["rel_path"] = out_rel
        stats["mode"] = mode_used
        stats["elapsed_s"] = round(time.time() - t0, 2)
        report.append(stats)
        print(
            f"[{idx:02d}/{total}] {out_rel:36s} | {mode_used:15s} | "
            f"dur={stats['duration_s']:5.2f}s | pk={stats['peak_dbfs']:6.2f}dB | "
            f"rms={stats['rms_dbfs']:6.2f}dB | clip={stats['clipped_samples']} | {stats['size_kb']:6.1f}KB"
        )

    total_kb = sum(r["size_kb"] for r in report)
    clips_any = sum(r["clipped_samples"] for r in report)
    summary = {
        "total_files": len(report),
        "total_size_mb": round(total_kb / 1024.0, 2),
        "total_clipped_samples": clips_any,
        "elapsed_s": round(time.time() - t_all, 1),
        "files": report,
    }
    with open(QA_REPORT, "w") as f:
        json.dump(summary, f, indent=2)
    print(f"\nDONE: {len(report)} film-authentic OGG assets -> {summary['total_size_mb']:.2f} MB total, clipped={clips_any}, time={summary['elapsed_s']}s")


if __name__ == "__main__":
    main()
