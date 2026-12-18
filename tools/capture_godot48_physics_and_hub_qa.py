#!/usr/bin/env python3
"""
Live Godot 4.8 Forward+ Vulkan QA Capture & Strict Runtime Error Audit:
  1) Viewer Physics Showcase (2x2, unobstructed right corridor):
     renders/final_godot_qa/godot_48_physics_showcase.png
  2) Live Hub Gameplay Sandbox Showcase (2x2 scenes/main_gameplay_sandbox.tscn):
     renders/final_godot_qa/godot_48_hub_gameplay_showcase.png
  3) Live Bridge Walk Smoke Test (v2_robo_bridge_walk & v2_crawler_bridge_walk):
     proves _lbl_bridge_body fix + zero GDScript/runtime errors!
"""
import os
import re
import subprocess
import sys
import time
from PIL import Image, ImageDraw, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
GODOT = "/home/buidi/Documents/duabo/tools/bin/godot"
OUT_DIR = os.path.join(ROOT, "renders", "final_godot_qa")
os.makedirs(OUT_DIR, exist_ok=True)


def run_godot_shot(cmd, out_png, label):
    if os.path.exists(out_png):
        os.remove(out_png)
    combined = ""
    dt = 0.0
    for attempt in range(2):
        t0 = time.time()
        try:
            res = subprocess.run(
                cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=45
            )
            combined = res.stdout
        except subprocess.TimeoutExpired:
            print(f"  [TIMEOUT RETRY {attempt+1}] {label}")
            time.sleep(1.2)
            continue
        dt = time.time() - t0
        ok = os.path.exists(out_png) and os.path.getsize(out_png) > 10_000
        if ok:
            break
        print(f"  [RETRY {attempt+1}] {label} ({dt:.1f}s)")
        time.sleep(1.2)

    err_lines = [
        ln.strip()
        for ln in combined.splitlines()
        if ("SCRIPT ERROR:" in ln or "Parse Error" in ln or re.match(r"^\s*ERROR:", ln))
        and "rid_allocate" not in ln
    ]
    fps_match = re.findall(r"FPS[:=]\s*([0-9.]+)", combined)
    ok = os.path.exists(out_png) and os.path.getsize(out_png) > 10_000
    status = "OK" if (ok and len(err_lines) == 0) else "FAIL"
    print(f"  [{status}] {label} ({dt:.1f}s, errs={len(err_lines)}) -> {os.path.basename(out_png)}")
    if err_lines:
        for e in err_lines[:8]:
            print(f"     !! {e}")
    if not ok:
        print(combined[-600:])
    return ok and len(err_lines) == 0, len(err_lines), fps_match


def get_fonts():
    try:
        return (
            ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22),
            ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 15),
        )
    except Exception:
        d = ImageFont.load_default()
        return d, d


def stitch_2x2(items, out_path, title, hdr_color=(110, 238, 255)):
    pad = 12
    hdr = 48
    bar = 30
    tw, th = 720, 405
    W = 2 * tw + 3 * pad
    H = hdr + 2 * (th + bar) + 3 * pad
    canvas = Image.new("RGB", (W, H), (12, 16, 24))
    draw = ImageDraw.Draw(canvas)
    font_t, font_l = get_fonts()
    draw.text((pad, 12), title, fill=hdr_color, font=font_t)

    for idx, (label, path) in enumerate(items):
        r, c = divmod(idx, 2)
        x = pad + c * (tw + pad)
        y = hdr + pad + r * (th + bar + pad)
        draw.rectangle([x, y, x + tw, y + bar], fill=(18, 24, 38))
        draw.text((x + 10, y + 6), label, fill=(255, 226, 98), font=font_l)
        if os.path.exists(path):
            im = Image.open(path).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
            canvas.paste(im, (x, y + bar))
        else:
            draw.rectangle([x, y + bar, x + tw, y + bar + th], fill=(55, 18, 22))

    canvas.save(out_path)
    print(f"STITCHED: {out_path} ({W}x{H})")


def main():
    total_errs = 0
    total_fails = 0

    print("=== SET A: VIEWER PHYSICS SHOWCASE (UNOBSTRUCTED CORRIDOR, 23-MESH LOD0 GLB) ===")
    viewer_shots = [
        (
            "1. CROUCH / STOOP DOWN (Z=0.00m DUAL-FOOT)",
            "gd_phys_01_crouch.png",
            ["--form=robo", "--anim=AN_DekaBase_Crouch_Inspect", "--anim_t=0.93", "--yaw=0.68", "--pitch=-0.06", "--dist=132", "--ty=36", "--khung=26"],
        ),
        (
            "2. LOOK-UP LEAN-BACK (PROUD SKYWARD GAZE, ZERO OCCLUSION)",
            "gd_phys_02_lookup_lean.png",
            ["--form=robo", "--anim=AN_DekaBase_LookUp_LeanBack", "--anim_t=0.93", "--yaw=0.72", "--pitch=-0.16", "--dist=142", "--ty=48", "--khung=26"],
        ),
        (
            "3. 12600t HIT STAGGER & BACKWARD SKID (BOTH FEET FLAT)",
            "gd_phys_03_hit_skid.png",
            ["--form=robo", "--anim=AN_DekaBase_Hit_Stagger_Back", "--anim_t=0.60", "--yaw=0.74", "--pitch=-0.06", "--dist=144", "--ty=40", "--tz=6", "--khung=26"],
        ),
        (
            "4. KNOCKDOWN FLAT ON BACK (SUPINE BACKPACK + LEGS Z=0m)",
            "gd_phys_04_knockdown.png",
            ["--form=robo", "--anim=AN_DekaBase_Knockdown_Back", "--anim_t=1.47", "--yaw=1.06", "--pitch=-0.16", "--dist=152", "--ty=16", "--tz=32", "--khung=26"],
        ),
    ]
    phys_items = []
    for label, fn, extra in viewer_shots:
        out_png = os.path.join(OUT_DIR, fn)
        cmd = [
            GODOT, "--path", ROOT, "--resolution", "1280x720",
            "res://scenes/dekabase_viewer.tscn", "--", f"--chup={out_png}", *extra
        ]
        ok, errs, _ = run_godot_shot(cmd, out_png, f"viewer:{fn}")
        total_errs += errs
        if not ok:
            total_fails += 1
        phys_items.append((label, out_png))

    stitch_2x2(
        phys_items,
        os.path.join(OUT_DIR, "godot_48_physics_showcase.png"),
        "DEKABASE ROBO (23-MESH LOD0) — GODOT 4.8 VULKAN 12,600t PHYSICS POSES",
        hdr_color=(110, 238, 255),
    )

    print("\n=== SET B: LIVE HUB GAMEPLAY SANDBOX (scenes/main_gameplay_sandbox.tscn) ===")
    hub_shots = [
        ("1. [U] TWIN SHOULDER RUBY-GOLD PLASMA CANNONS (LIVE HUB)", "hub_robo_shoulder_laser", 14),
        ("2. [H] EP.15/49 DOUBLE HAMMER ANUBICIUM SMASH (LIVE HUB)",   "hub_robo_double_hammer",  14),
        ("3. [Y] EP.14/44 S.P.D. HERO VICTORY SALUTE (LIVE HUB)",    "hub_robo_hero_salute",    14),
        ("4. [Shift+J] FLANK HIT STAGGER VS 75m BOSS (LIVE HUB)",    "hub_robo_boss_stagger",   11),
    ]
    hub_items = []
    for label, preset, frames in hub_shots:
        out_png = os.path.join(OUT_DIR, f"{preset}.png")
        cmd = [
            GODOT, "--path", ROOT, "--resolution", "1280x720",
            "res://scenes/main_gameplay_sandbox.tscn", "--",
            f"--preset={preset}", f"--shot={out_png}", f"--frames={frames}"
        ]
        ok, errs, _ = run_godot_shot(cmd, out_png, f"hub:{preset}")
        total_errs += errs
        if not ok:
            total_fails += 1
        hub_items.append((label, out_png))

    stitch_2x2(
        hub_items,
        os.path.join(OUT_DIR, "godot_48_hub_gameplay_showcase.png"),
        "DEKABASE ROBO LIVE HUB GAMEPLAY (main_gameplay_sandbox.tscn · GODOT 4.8 VULKAN)",
        hdr_color=(255, 224, 118),
    )

    print("\n=== SET C: DEEP FILM COMBAT EXPANSION SHOWCASE (35-ANIM OPTIMIZED GLB) ===")
    deep_shots = [
        ("1. [Shift+R] EP.50 ALL-OUT FULL BURST (ALL BEAMS)",     "hub_robo_full_burst",   14),
        ("2. [LMB #3] EP.14/24 ANUBICIUM SKY UPPERCUT",           "hub_robo_uppercut_sky", 14),
        ("3. [Shift+F] EP.15/44 12600t SEISMIC STOMP QUAKE",      "hub_robo_heavy_stomp",  14),
        ("4. [Shift+G] EP.24/50 ANUBICIUM POWER OVERDRIVE ROAR",  "hub_robo_power_roar",   14),
    ]
    deep_items = []
    for label, preset, frames in deep_shots:
        out_png = os.path.join(OUT_DIR, f"{preset}.png")
        cmd = [
            GODOT, "--path", ROOT, "--resolution", "1280x720",
            "res://scenes/main_gameplay_sandbox.tscn", "--",
            f"--preset={preset}", f"--shot={out_png}", f"--frames={frames}"
        ]
        ok, errs, _ = run_godot_shot(cmd, out_png, f"deep:{preset}")
        total_errs += errs
        if not ok:
            total_fails += 1
        deep_items.append((label, out_png))

    stitch_2x2(
        deep_items,
        os.path.join(OUT_DIR, "godot_48_deep_combat_showcase.png"),
        "DEKABASE ROBO — 35-ANIM DEEP FILM COMBAT EXPANSION (LIVE GODOT 4.8 VULKAN)",
        hdr_color=(116, 255, 198),
    )

    print("\n=== SET D: BRIDGE WALK SMOKE TEST (VERIFY _lbl_bridge_body FIX & 0 ERRORS) ===")
    for preset in ("v2_robo_bridge_walk", "v2_crawler_bridge_walk"):
        out_png = os.path.join(OUT_DIR, f"smoke_{preset}.png")
        cmd = [
            GODOT, "--path", ROOT, "--resolution", "1280x720",
            "res://scenes/main_gameplay_sandbox.tscn", "--",
            f"--preset={preset}", f"--shot={out_png}", "--frames=18"
        ]
        ok, errs, _ = run_godot_shot(cmd, out_png, f"smoke:{preset}")
        total_errs += errs
        if not ok:
            total_fails += 1

    print(f"\nGODOT_48_FULL_QA_SUMMARY: fails={total_fails} runtime_errors={total_errs}")
    if total_fails > 0 or total_errs > 0:
        sys.exit(1)


if __name__ == "__main__":
    main()
