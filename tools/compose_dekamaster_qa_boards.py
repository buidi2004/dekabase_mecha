#!/usr/bin/env python3
"""Compose Pass 11 DekaMaster Cycles GPU QA Contact Sheets + Stage 4 Spatial Oracle Reports."""

import os
from PIL import Image, ImageDraw, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
REND = os.path.join(ROOT, "renders", "dekamaster")
REF = os.path.join(ROOT, "references", "dekamaster")
FONT_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def make_grid(title, cells, cols, cell_w, cell_h, out_path):
    rows = (len(cells) + cols - 1) // cols
    pad = 16
    hdr_h = 44
    lbl_h = 28
    W = pad + cols * (cell_w + pad)
    H = hdr_h + pad + rows * (cell_h + lbl_h + pad)
    canvas = Image.new("RGB", (W, H), (22, 26, 34))
    draw = ImageDraw.Draw(canvas)
    try:
        f_title = ImageFont.truetype(FONT_PATH, 22)
        f_lbl = ImageFont.truetype(FONT_PATH, 15)
    except Exception:
        f_title = f_lbl = ImageFont.load_default()
    draw.rectangle([0, 0, W, hdr_h], fill=(14, 18, 25))
    draw.text((pad, 10), title, fill=(235, 242, 250), font=f_title)

    for idx, (label, path) in enumerate(cells):
        r, c = divmod(idx, cols)
        x0 = pad + c * (cell_w + pad)
        y0 = hdr_h + pad + r * (cell_h + lbl_h + pad)
        draw.rectangle([x0, y0, x0 + cell_w, y0 + lbl_h], fill=(32, 38, 48))
        draw.text((x0 + 8, y0 + 5), label, fill=(210, 224, 242), font=f_lbl)
        box_y = y0 + lbl_h
        draw.rectangle([x0, box_y, x0 + cell_w, box_y + cell_h], fill=(12, 14, 18))
        if os.path.exists(path):
            im = Image.open(path).convert("RGB")
            im.thumbnail((cell_w, cell_h), Image.Resampling.LANCZOS)
            ox = x0 + (cell_w - im.width) // 2
            oy = box_y + (cell_h - im.height) // 2
            canvas.paste(im, (ox, oy))
        else:
            draw.text((x0 + 16, box_y + 20), f"MISSING: {os.path.basename(path)}", fill=(240, 80, 80), font=f_lbl)
    canvas.save(out_path, optimize=True)
    print(f"SAVED_QA_BOARD -> {out_path} ({W}x{H})")


def main():
    make_grid(
        "DEKAMASTER PASS 12 — TURNAROUND, ATHLETIC 0.553m ARMS, SEAMLESS BOOTS & LOCOMOTION",
        [
            ("Front Contrapposto Stand", os.path.join(REND, "dm_01_front_stand.png")),
            ("3/4 Hero Stand & Bold Thruster Pods", os.path.join(REND, "dm_02_34_stand.png")),
            ("Back View (0-Bleed Back Armor)", os.path.join(REND, "dm_03_back_stand.png")),
            ("Walk Stride (Grounded Heel-Strike f17)", os.path.join(REND, "dm_05_walk_stride.png")),
            ("Explosive Sprint Run (0 Ankle Flaps)", os.path.join(REND, "dm_06_run_stride.png")),
            ("Hero Bust Close-Up (FRP Visor & 100)", os.path.join(REND, "dm_04_bust_closeup.png")),
        ],
        cols=3, cell_w=640, cell_h=720,
        out_path=os.path.join(REND, "qa_dekamaster_turnaround.png"),
    )

    make_grid(
        "DEKAMASTER PASS 12 — CORE 8 COMBAT & SWORDSMANSHIP POSES (0 WRIST/ANKLE BREAKS)",
        [
            ("1. Talk & Command", os.path.join(REND, "dm_act_01_talk.png")),
            ("2. 3/4 Hero Roll-Call (#100)", os.path.join(REND, "dm_act_02_rollcall.png")),
            ("3. Melee Power Hook (Rear Toe Pivot)", os.path.join(REND, "dm_act_03_melee_hook.png")),
            ("4. Balanced Horizontal Side-Kick", os.path.join(REND, "dm_act_04_melee_kick.png")),
            ("5. Deep Iaido Sword Draw (Wide Stance)", os.path.join(REND, "dm_act_05_sword_draw.png")),
            ("6. 3/4 Two-Hand 'D-Sword Vega!'", os.path.join(REND, "dm_act_06_sword_pose.png")),
            ("7. 90-deg Guard (Bent Martial Left Arm)", os.path.join(REND, "dm_act_07_sword_guard.png")),
            ("8. Deep-Lunge Vega Slash (Full Blade)", os.path.join(REND, "dm_act_08_vega_slash.png")),
        ],
        cols=4, cell_w=540, cell_h=620,
        out_path=os.path.join(REND, "qa_dekamaster_combat.png"),
    )

    make_grid(
        "DEKAMASTER PASS 12 — DEEP DEKARANGER FILM COMBAT (GROUNDED FANG, MAWASHI-GERI, SLERP)",
        [
            ("Ep.13 Trailing-Blade Sprint (dm_vs100_092s)", os.path.join(REND, "dm_deep_01_sword_sprint.png")),
            ("Ep.13 Battojutsu Iaido Blink Flash Slash", os.path.join(REND, "dm_deep_02_iaido_blink.png")),
            ("Ep.13 Hyaku-nin Giri 5-Hit Barrage", os.path.join(REND, "dm_deep_03_chain5_sweep.png")),
            ("Ep.13/37 Triple Directional Laser Deflect", os.path.join(REND, "dm_deep_04_laser_deflect.png")),
            ("Ep.14 Rising Vega Fang 2H Sky Launcher", os.path.join(REND, "dm_deep_05_rising_fang.png")),
            ("Ep.31/50 Twin Cross-X Execution Finisher", os.path.join(REND, "dm_deep_06_cross_x.png")),
            ("Ep.14/37 4-Hit CQC High Roundhouse Kick", os.path.join(REND, "dm_deep_07_cqc_roundhouse.png")),
            ("Ep.50 Single-Hand Piercing Thrust Lunge", os.path.join(REND, "dm_deep_08_thrust_lunge.png")),
        ],
        cols=4, cell_w=540, cell_h=620,
        out_path=os.path.join(REND, "qa_dekamaster_deep_combat.png"),
    )

    make_grid(
        "D-SWORD VEGA PASS 12 — 2H CROSS-COLLAR GRIP, 4-KNUCKLE PLATES & WELDED GUARD vs PHOTO",
        [
            ("3D Pass 12: 2H Grip & Welded Guard Close-Up", os.path.join(REND, "dm_act_09_sword_close.png")),
            ("3D Pass 12: Vertical Guard Side Macro (1.16m)", os.path.join(REND, "dm_act_10_sword_macro.png")),
            ("USER PROP PHOTO: Real D-Sword Vega Ortho", os.path.join(REF, "ref_dsword_vega_user.jpg")),
            ("FILM REF: dm_judge_016s (Anubis Head + Wing)", os.path.join(REF, "dm_judge_016s.jpg")),
            ("FILM REF: dm_vs100_075s (2H Cross-Collar Stance)", os.path.join(REF, "dm_vs100_075s.jpg")),
            ("3D Pass 12: 4-Plate Sculpted Fist Macro", os.path.join(REND, "dm_act_11_fist_macro.png")),
        ],
        cols=3, cell_w=680, cell_h=520,
        out_path=os.path.join(REND, "qa_dekamaster_sword_ref.png"),
    )

    make_grid(
        "DEKAMASTER PASS 12 — COMPACT NECK, SNUG PAULDRONS & HELMET FILM COMPARISON",
        [
            ("3D Pass 12: RefMatch Front (Compact Neck)", os.path.join(REND, "dm_07_refmatch_head.png")),
            ("FILM REF: dm_judge_054s (Hero Front Bust)", os.path.join(REF, "dm_judge_054s.jpg")),
            ("USER REF: Helmet Close-Up", os.path.join(REF, "ref_helmet_closeup_user.png")),
            ("3D Pass 12: Bust 3/4 (100 + Snug Thruster Pods)", os.path.join(REND, "dm_04_bust_closeup.png")),
        ],
        cols=2, cell_w=660, cell_h=560,
        out_path=os.path.join(REND, "qa_dekamaster_refmatch.png"),
    )

    make_grid(
        "DEKAMASTER PASS 12 — COCKPIT INTEGRATION (0-CLIP SEATING, CONSOLE & CANTILEVER DOCK)",
        [
            ("Ep44 Bust Chiaroscuro", os.path.join(REND, "dm_cockpit_01_ep44_bust.png")),
            ("Hero 3/4 Pilot Operate (Curved Fingers)", os.path.join(REND, "dm_cockpit_02_hero34.png")),
            ("SymFront Pilot Operate (0 Desk Clip)", os.path.join(REND, "dm_cockpit_03_symfront.png")),
            ("Side Fit Pilot Idle (0 Cushion/Floor/Arm Clip)", os.path.join(REND, "dm_cockpit_04_side_idle.png")),
            ("Dock Side Pilot Operate (0-Clip Cantilever)", os.path.join(REND, "dm_cockpit_05_dock_side.png")),
        ],
        cols=3, cell_w=660, cell_h=500,
        out_path=os.path.join(REND, "qa_dekamaster_cockpit.png"),
    )

    make_grid(
        "DEKAMASTER PASS 12 — ROBOT-PILOTING HANDS, FINGERS & 7/7 0-CLIP COCKPIT CLIPS",
        [
            ("1. Joystick Grip Macro (Pilot_Idle f1)", os.path.join(REND, "dm_hand_01_joystick_idle.png")),
            ("2. Curved Tactile Fingers Macro (Pilot_Operate f15)", os.path.join(REND, "dm_hand_02_console_op.png")),
            ("3. Red-Ball Stick Grasp (Transform_Launch f34)", os.path.join(REND, "dm_hand_03_red_stick.png")),
            ("4. Differential Twin-Stick Steer (Steer_Drive f13)", os.path.join(REND, "dm_hand_04_steer_drive.png")),
            ("5. Thumb Trigger Press Macro (Fire_Volcanic f24)", os.path.join(REND, "dm_hand_05_fire_volcanic.png")),
            ("6. G-Force Impact Brace (Brace_Impact f9)", os.path.join(REND, "dm_hand_06_brace_impact.png")),
        ],
        cols=3, cell_w=660, cell_h=500,
        out_path=os.path.join(REND, "qa_dekamaster_cockpit_hands.png"),
    )


if __name__ == "__main__":
    main()
