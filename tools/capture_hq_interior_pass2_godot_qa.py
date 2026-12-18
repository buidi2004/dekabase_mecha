#!/usr/bin/env python3
"""
Pass 4 — Master 20-Angle Live Godot 4.8 Forward+ Vulkan Verification + 6-Row Film-vs-Godot Comparison:
  1) renders/hq_interior/godot_hq_interior_pass4_16angle.png      (4x4 complete 5-floor tour!)
  2) renders/hq_interior/godot_sandbox_pass4_4angle.png           (2x2 main_gameplay_sandbox.tscn!)
  3) renders/hq_interior/film_vs_godot_pass4_6row_comparison.png  (6 real TV show zones vs Godot 4.8!)
"""
import os
import subprocess
import sys
import time
from PIL import Image, ImageDraw, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
GODOT = "/home/buidi/Documents/duabo/tools/bin/godot"
OUT_DIR = os.path.join(ROOT, "renders", "hq_interior", "pass6_godot")
REF_DIR = os.path.join(ROOT, "references", "hq_interior")
DEEP_DIR = os.path.join(REF_DIR, "deep_film")
os.makedirs(OUT_DIR, exist_ok=True)


def run_shot(cmd, out_png, label):
    if os.path.exists(out_png):
        os.remove(out_png)
    res_out = ""
    for attempt in range(2):
        t0 = time.time()
        try:
            res = subprocess.run(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=35)
            res_out = res.stdout
        except subprocess.TimeoutExpired:
            print(f"  [TIMEOUT RETRY {attempt+1}] {label}")
            time.sleep(1.5)
            continue
        dt = time.time() - t0
        ok = os.path.exists(out_png) and os.path.getsize(out_png) > 10_000
        if ok:
            print(f"  [OK] {label} ({dt:.1f}s) -> {os.path.basename(out_png)}")
            time.sleep(1.0)
            return True
        print(f"  [RETRY {attempt+1}] {label} ({dt:.1f}s)")
        time.sleep(1.4)
    print(f"  [FAIL] {label}")
    print(res_out[-500:])
    return False


def get_fonts():
    try:
        return (
            ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 24),
            ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 16),
        )
    except Exception:
        d = ImageFont.load_default()
        return d, d


def stitch_grid(items, cols, rows, tile_w, tile_h, out_path, title):
    pad = 12
    hdr = 50
    W = cols * tile_w + (cols + 1) * pad
    H = hdr + rows * tile_h + (rows + 1) * pad
    canvas = Image.new("RGB", (W, H), (12, 16, 24))
    draw = ImageDraw.Draw(canvas)
    font_t, font_l = get_fonts()
    # Auto-fit banner font so title NEVER clips on right margin!
    t_sz = 26
    while t_sz > 14:
        try:
            ft = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", t_sz)
        except Exception:
            ft = font_t
            break
        if draw.textbbox((0, 0), title, font=ft)[2] <= W - 2 * pad:
            font_t = ft
            break
        t_sz -= 1
    draw.text((pad, 13), title, fill=(102, 232, 255), font=font_t)

    for idx, (label, path) in enumerate(items):
        r, c = divmod(idx, cols)
        x = pad + c * (tile_w + pad)
        y = hdr + pad + r * (tile_h + pad)
        if os.path.exists(path):
            im = Image.open(path).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
            canvas.paste(im, (x, y))
        else:
            draw.rectangle([x, y, x + tile_w, y + tile_h], fill=(50, 18, 22))
        draw.rectangle([x, y, x + tile_w, y + 28], fill=(8, 14, 24))
        draw.text((x + 8, y + 5), label, fill=(255, 226, 98), font=font_l)

    canvas.save(out_path)
    print(f"STITCHED: {out_path} ({W}x{H})")


def main():
    viewer_cps = [
        ("1. Front Double-Bay Door + Octagonal Arch",      "ext_door"),
        ("2. Rear Hub Gate + Badges & Delta Cruiser Jeep", "rear_door"),
        ("3. Ribbed S.P.D. Corridor + 45-deg Coves",       "corridor"),
        ("4. F1 Grand Atrium + Bridge Crane & Palms",      "f1_lobby"),
        ("5. F1 Hangar: PatStriker + Patrol Cycle + Crane","f1_hangar"),
        ("6. F2 Swan Lab: Bio-Scan + Murphy K9 Kennel",     "f2_swanlab"),
        ("7. F2 Laser-Grid Detention Cells (Rear Wall)",   "f2_detention"),
        ("8. Open Glass Stairwell (288 Amber Nosings)",    "stairs"),
        ("9. Glass Turbolift 4x4m + Counterweight + LED",  "elevator"),
        ("10. F3 DekaRoom: 3 Arches + Lectern + VolCone",  "f3_dekaroom"),
        ("11. F3 Walkable Mezzanine + Chute Swing-Bars",   "f3_mezzanine"),
        ("12. F3 Toei Shield + Lockers & S.W.A.T. Armory", "f3_lockers"),
        ("13. F4 Sapphire Atrium + 45-deg S.P.D. Arch",    "f4_atrium"),
        ("14. F4 Rec Lounge: Arcades, Media Kiosk, Palms", "f4_lounge"),
        ("15. F5 Concourse + Octagonal Cockpit Portal",    "f5_cockpit"),
        ("16. F5 Docked Cockpit Captain Chair",            "seated"),
    ]
    print("=== CAPTURING VIEWER SCENE (16 PASS-4 MASTER FILM REALISM CHECKPOINTS) ===")
    viewer_items = []
    fails = 0
    for label, cp in viewer_cps:
        out_png = os.path.join(OUT_DIR, f"viewer_{cp}.png")
        cmd = [
            GODOT, "--path", ROOT,
            "--resolution", "1280x720",
            "res://scenes/dekabase_viewer.tscn",
            "--", f"--walk_cp={cp}", f"--chup={out_png}", "--khung=28",
        ]
        if not run_shot(cmd, out_png, f"viewer:{cp}"):
            fails += 1
        viewer_items.append((label, out_png))

    sandbox_cps = [
        ("1. Sandbox Hub -> Rear Hub Gate + Badges",       "hq_rear_gate"),
        ("2. Sandbox F1 Grand Atrium + Bridge Crane",      "hq_f1_lobby"),
        ("3. Sandbox F3 Elevator -> DekaRoom & Mezzanine", "hq_f3_elevator"),
        ("4. Sandbox F4 Sapphire Atrium + 75m Boss View",  "hq_f4_atrium"),
    ]
    print("\n=== CAPTURING MAIN GAMEPLAY SANDBOX SCENE (4 PASS-4 CHECKPOINTS) ===")
    sandbox_items = []
    for label, pr in sandbox_cps:
        out_png = os.path.join(OUT_DIR, f"sandbox_{pr}.png")
        cmd = [
            GODOT, "--path", ROOT,
            "--resolution", "1280x720",
            "res://scenes/main_gameplay_sandbox.tscn",
            "--", f"--preset={pr}", f"--shot={out_png}", "--frames=28",
        ]
        if not run_shot(cmd, out_png, f"sandbox:{pr}"):
            fails += 1
        sandbox_items.append((label, out_png))

    stitch_grid(
        viewer_items, 4, 4, 520, 292,
        os.path.join(ROOT, "renders", "hq_interior", "godot_hq_interior_pass6_16angle.png"),
        "DEKABASE HQ PASS 6 CINEMA + ULTRA-PERF — 16 LIVE GODOT 4.8 VULKAN VIEWS (6-ZONE CULL · DELTA CRUISER · LECTERN · VOL-BEAMS)",
    )
    stitch_grid(
        sandbox_items, 2, 2, 720, 405,
        os.path.join(ROOT, "renders", "hq_interior", "godot_sandbox_pass6_4angle.png"),
        "MAIN GAMEPLAY SANDBOX PASS 6 — LIVE GODOT 4.8 VULKAN (DELTA CRUISER · F1 ATRIUM · F3 ELEVATOR · F4 ATRIUM)",
    )

    # 6-Row Comprehensive Real TV Show Film Stills vs Live Godot 4.8 Forward+ Pass 5!
    comp_items = [
        ("FILM REF: Command Room Bays + Holo Table (#15)",  os.path.join(REF_DIR, "ra_15_Command_Room_4.jpg")),
        ("GODOT 4.8 PASS 6: F3 DekaRoom (3 Arches + Lectern)",os.path.join(OUT_DIR, "viewer_f3_dekaroom.png")),
        ("FILM REF: S.P.D. Hangar Patrol Cycles & Bay",     os.path.join(DEEP_DIR, "ra_15_Patrol_Cycles.jpg")),
        ("GODOT 4.8 PASS 6: F1 Hangar + Cycles + Crane",    os.path.join(OUT_DIR, "viewer_f1_hangar.png")),
        ("FILM REF: S.P.D. Octagonal Corridor + Lights",    os.path.join(REF_DIR, "ra_13_SPD_Base.jpg")),
        ("GODOT 4.8 PASS 6: Ribbed Corridor + 45-deg Coves",os.path.join(OUT_DIR, "viewer_corridor.png")),
        ("FILM REF: Rec Lounge Arcades, Media Kiosk, Palms",os.path.join(REF_DIR, "ra_20_SPD_Base_6.jpg")),
        ("GODOT 4.8 PASS 6: F4 Rec Lounge + Media Kiosk",   os.path.join(OUT_DIR, "viewer_f4_lounge.png")),
        ("FILM REF: Toei DekaRoom S.P.D. Shield Wall",      os.path.join(REF_DIR, "dekaroom_tv1_02.jpg")),
        ("GODOT 4.8 PASS 6: F3 Shield + Lockers + S.W.A.T.",os.path.join(OUT_DIR, "viewer_f3_lockers.png")),
        ("FILM REF: Deployment Chute Swing-Bars (#16)",     os.path.join(REF_DIR, "ra_08_SPD_Base_11.jpg")),
        ("GODOT 4.8 PASS 6: F3 Mezzanine + Chute Bars",     os.path.join(OUT_DIR, "viewer_f3_mezzanine.png")),
    ]
    # Auto-resolve any ra_* filename variations in DEEP_DIR/REF_DIR cleanly
    def find_ref(p, fallback_substr):
        if os.path.exists(p): return p
        for d in (DEEP_DIR, REF_DIR):
            if os.path.isdir(d):
                for fn in sorted(os.listdir(d)):
                    if fallback_substr.lower() in fn.lower() and fn.endswith(".jpg"):
                        return os.path.join(d, fn)
        return p
    comp_items[2] = (comp_items[2][0], find_ref(comp_items[2][1], "Patrol_Cycles.jpg"))
    comp_items[10] = (comp_items[10][0], find_ref(comp_items[10][1], "SPD_Base_11.jpg"))

    stitch_grid(
        comp_items, 2, 6, 620, 348,
        os.path.join(ROOT, "renders", "hq_interior", "film_vs_godot_pass6_6row_comparison.png"),
        "PASS 6 CINEMA + ULTRA-PERF AUDIT — REAL DEKARANGER / S.P.D. STILLS (LEFT) vs GODOT 4.8 PASS 6 (RIGHT)",
    )
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
