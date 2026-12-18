#!/usr/bin/env python3
"""Render an 8-Pose Articulation & TV-Combat Verification Sheet in Cycles CUDA for DekaBase Robo."""

import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
OUT_DIR = os.path.join(ROOT, "renders", "rig_anim_qa")
os.makedirs(OUT_DIR, exist_ok=True)


def render_poses():
    import bpy, subprocess
    from mathutils import Vector

    bpy.ops.wm.open_mainfile(filepath=BLEND)
    scene = bpy.context.scene
    arm = bpy.data.objects["Armature_DekaBase"]

    scene.render.engine = "CYCLES"
    free_mib = 0
    try:
        out = subprocess.check_output(["nvidia-smi", "--query-gpu=memory.free", "--format=csv,noheader,nounits"], text=True).strip()
        free_mib = int(out.splitlines()[0].strip())
    except Exception:
        free_mib = 0

    cp = bpy.context.preferences.addons["cycles"].preferences
    if free_mib >= 1200:
        cp.compute_device_type = "CUDA"
        cp.get_devices()
        for d in cp.devices:
            d.use = (d.type == "CUDA")
        scene.cycles.device = "GPU"
        scene.cycles.samples = 24
        res = 576
    else:
        cp.compute_device_type = "NONE"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 14
        res = 512

    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_use_gpu = False
    scene.render.resolution_x = res
    scene.render.resolution_y = res
    scene.render.film_transparent = False
    scene.render.image_settings.color_mode = "RGB"

    cam = scene.camera
    cam.data.type = "PERSP"
    cam.data.clip_start = 0.5
    cam.data.clip_end = 1000.0

    # Mute all NLA tracks and assign each action directly to evaluate exact keyframes cleanly
    if arm.animation_data:
        for trk in arm.animation_data.nla_tracks:
            trk.mute = True

    if "--physics" in sys.argv:
        pose_shots = [
            ("phys_01_crouch",       "AN_DekaBase_Crouch_Inspect",  28, Vector((104.0,-116.0, 46.0)), Vector((0.0,  0.0, 41.0)), 42.0),
            ("phys_02_lookup_lean",  "AN_DekaBase_LookUp_LeanBack", 28, Vector((106.0,-122.0, 62.0)), Vector((0.0,  0.0, 48.0)), 42.0),
            ("phys_03_hit_impact",   "AN_DekaBase_Hit_Stagger_Back", 6, Vector((106.0,-122.0, 56.0)), Vector((0.0,  4.0, 45.0)), 42.0),
            ("phys_04_hit_skid",     "AN_DekaBase_Hit_Stagger_Back",18, Vector((112.0,-116.0, 48.0)), Vector((0.0,  7.0, 42.0)), 42.0),
            ("phys_05_knockdown",    "AN_DekaBase_Knockdown_Back",  44, Vector((106.0,  88.0, 60.0)), Vector((0.0, 28.0, 14.0)), 40.0),
            ("phys_06_pushup_recov", "AN_DekaBase_Knockdown_Back",  72, Vector((124.0,-104.0, 46.0)), Vector((0.0, 14.0, 32.0)), 40.0),
        ]
    elif "--film" in sys.argv:
        pose_shots = [
            ("film_01_hammer_hoist",   "AN_DekaBase_Double_Hammer",   14, Vector(( 96.0,-148.0, 64.0)), Vector((0.0,  0.0, 52.0)), 40.0),
            ("film_02_hammer_slam",    "AN_DekaBase_Double_Hammer",   24, Vector((102.0,-124.0, 48.0)), Vector((0.0, -2.0, 42.0)), 42.0),
            ("film_03_hero_salute",    "AN_DekaBase_Hero_Salute",     26, Vector(( 86.0,-148.0, 58.0)), Vector((0.0,  0.0, 50.0)), 40.0),
            ("film_04_shoulder_cannon","AN_DekaBase_Shoulder_Cannon", 18, Vector(( 94.0,-138.0, 54.0)), Vector((0.0,  0.0, 46.0)), 40.0),
            ("film_05_landing_heavy",  "AN_DekaBase_Landing_Heavy",    6, Vector((104.0,-122.0, 46.0)), Vector((0.0,  0.0, 40.0)), 42.0),
            ("film_06_hit_side",       "AN_DekaBase_Hit_Stagger_Side",12, Vector((100.0,-128.0, 50.0)), Vector((-2.0, 0.0, 45.0)), 42.0),
        ]
    elif "--deep" in sys.argv:
        pose_shots = [
            ("deep_01_uppercut_sky",   "AN_DekaBase_Uppercut_Sky",       22, Vector(( 92.0,-148.0, 62.0)), Vector((0.0,  0.0, 52.0)), 40.0),
            ("deep_02_backhand_sweep", "AN_DekaBase_Backhand_Sweep",     22, Vector(( 96.0,-142.0, 54.0)), Vector((0.0,  0.0, 48.0)), 40.0),
            ("deep_03_full_burst",     "AN_DekaBase_Full_Burst_AllOut",  38, Vector(( 72.0,-142.0, 58.0)), Vector((0.0, -2.0, 50.0)), 40.0),
            ("deep_04_rollcall",       "AN_DekaBase_Emergency_RollCall", 28, Vector(( 84.0,-144.0, 56.0)), Vector((0.0,  0.0, 48.0)), 40.0),
            ("deep_05_power_roar",     "AN_DekaBase_Power_Roar",         30, Vector(( 90.0,-146.0, 62.0)), Vector((0.0,  0.0, 50.0)), 40.0),
            ("deep_06_heavy_stomp",    "AN_DekaBase_Heavy_Stomp_Quake",  16, Vector((106.0,-140.0, 52.0)), Vector((0.0,  0.0, 46.0)), 40.0),
        ]
    elif "--deep2" in sys.argv:
        pose_shots = [
            ("deep2_01_brake_skid",    "AN_DekaBase_Brake_Skid_Stop",    15, Vector((108.0,-124.0, 48.0)), Vector((0.0, -1.0, 44.0)), 42.0),
            ("deep2_02_sprint_charge", "AN_DekaBase_Sprint_Charge",       1, Vector((108.0,-128.0, 50.0)), Vector((0.0,  0.0, 46.0)), 42.0),
            ("deep2_03_knockdown_side","AN_DekaBase_Knockdown_Side",     42, Vector((-72.0,-124.0, 58.0)), Vector((-32.0, 6.0, 18.0)), 40.0),
            ("deep2_04_guard_impact",  "AN_DekaBase_Guard_Impact",       14, Vector(( 98.0,-132.0, 50.0)), Vector((0.0,  2.0, 44.0)), 42.0),
            ("deep2_05_breach_kick",   "AN_DekaBase_Low_Sweep_Kick",     26, Vector((112.0,-124.0, 50.0)), Vector((0.0, -4.0, 44.0)), 40.0),
            ("deep2_06_catch_rope",    "AN_DekaBase_Catch_Rope_Throw",   20, Vector(( 96.0,-138.0, 56.0)), Vector((-4.0,-4.0, 48.0)), 40.0),
        ]
    else:
        pose_shots = [
            # (filename, action_name, frame, cam_loc, cam_tgt, lens_mm)
            ("pose_01_look_left",    "AN_DekaBase_Look_Sweep",     18, Vector(( 22.0, -92.0, 74.0)), Vector((0.0,  0.0, 68.0)), 62.0),
            ("pose_02_look_right",   "AN_DekaBase_Look_Sweep",     42, Vector((-22.0, -92.0, 74.0)), Vector((0.0,  0.0, 68.0)), 62.0),
            ("pose_03_look_up",      "AN_DekaBase_Look_Sweep",     60, Vector(( 42.0, -78.0, 72.0)), Vector((0.0,  0.0, 72.0)), 62.0),
            ("pose_04_look_down",    "AN_DekaBase_Look_Sweep",     78, Vector(( 42.0, -78.0, 72.0)), Vector((0.0,  0.0, 72.0)), 62.0),
            ("pose_05_walk_stride",  "AN_DekaBase_Walk",            1, Vector(( 86.0,-118.0, 48.0)), Vector((0.0,  0.0, 44.0)), 52.0),
            ("pose_06_mega_punch",   "AN_DekaBase_MegaPunch",      17, Vector(( 68.0,-122.0, 56.0)), Vector((0.0, -4.0, 52.0)), 52.0),
            ("pose_07_finger_knee",  "AN_DekaBase_FingerMissile",  18, Vector(( 64.0,-124.0, 56.0)), Vector((0.0, -6.0, 50.0)), 52.0),
            ("pose_08_volcanic_open","AN_DekaBase_VolcanicBuster", 42, Vector(( 48.0,-118.0, 58.0)), Vector((0.0, -4.0, 56.0)), 52.0),
        ]

    for fn, act_name, frame, loc, tgt, lens_mm in pose_shots:
        act = bpy.data.actions[act_name]
        arm.animation_data.action = act
        scene.frame_set(frame)
        bpy.context.view_layer.update()
        cam.data.lens = lens_mm
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_DIR, f"{fn}.png")
        bpy.ops.render.render(write_still=True)
        print("RENDERED:", scene.render.filepath)

    print("RIG_POSE_QA_RENDER_OK")


def stitch_sheet():
    from PIL import Image, ImageDraw
    tiles = [
        ("1. HEAD LEFT + WAIST LEFT (+34°/+17°)", "pose_01_look_left.png"),
        ("2. HEAD RIGHT + WAIST RIGHT (-34°/-17°)", "pose_02_look_right.png"),
        ("3. LOOK UP (+16° HEAD / +8° NECK)", "pose_03_look_up.png"),
        ("4. LOOK DOWN (-12° HEAD / -6° WAIST)", "pose_04_look_down.png"),
        ("5. HEAVY TOKUSATSU WALK STRIDE", "pose_05_walk_stride.png"),
        ("6. ANUBICIUM MEGA PUNCH (WAIST TORQUE)", "pose_06_mega_punch.png"),
        ("7. 10-POD FINGER MISSILE STANCE", "pose_07_finger_knee.png"),
        ("8. VOLCANIC BUSTER (DOORS ±88° + TURBINE)", "pose_08_volcanic_open.png"),
    ]
    W, H, bar = 576, 576, 36
    sheet = Image.new("RGB", (W * 4, (H + bar) * 2), (16, 18, 24))
    draw = ImageDraw.Draw(sheet)
    for idx, (lbl, fn) in enumerate(tiles):
        im = Image.open(os.path.join(OUT_DIR, fn)).convert("RGB")
        if im.size != (W, H):
            im = im.resize((W, H), Image.Resampling.LANCZOS)
        r, c = divmod(idx, 4)
        x0, y0 = c * W, r * (H + bar)
        sheet.paste(im, (x0, y0 + bar))
        draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
        draw.text((x0 + 12, y0 + 10), lbl, fill=(255, 226, 120))
    out_p = os.path.join(OUT_DIR, "qa_rig_poses_sheet.png")
    sheet.save(out_p)
    print("SAVED:", out_p)


def stitch_physics_sheet():
    from PIL import Image, ImageDraw
    tiles = [
        ("1. CROUCH / STOOP DOWN (KHOM NGUOI XUONG, Z=0.00m)", "phys_01_crouch.png"),
        ("2. LOOK-UP LEAN-BACK (NGA SAU KHI NGUOC NHIN)", "phys_02_lookup_lean.png"),
        ("3. MONSTER BLAST IMPACT (BI QUAI VAT TAN CONG)", "phys_03_hit_impact.png"),
        ("4. HEAVY 12600t BACKWARD SKID (TRUOT LUI PHANH)", "phys_04_hit_skid.png"),
        ("5. KNOCKDOWN FLAT ON BACK (NGA NGUA CHAM DAT)", "phys_05_knockdown.png"),
        ("6. HEAVY PUSH-UP RECOVERY (CHONG TAY GUONG DAY)", "phys_06_pushup_recov.png"),
    ]
    W, H, bar = 576, 576, 36
    sheet = Image.new("RGB", (W * 3, (H + bar) * 2), (16, 18, 24))
    draw = ImageDraw.Draw(sheet)
    for idx, (lbl, fn) in enumerate(tiles):
        im = Image.open(os.path.join(OUT_DIR, fn)).convert("RGB")
        if im.size != (W, H):
            im = im.resize((W, H), Image.Resampling.LANCZOS)
        r, c = divmod(idx, 3)
        x0, y0 = c * W, r * (H + bar)
        sheet.paste(im, (x0, y0 + bar))
        draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
        draw.text((x0 + 12, y0 + 10), lbl, fill=(130, 238, 255))
    out_p = os.path.join(OUT_DIR, "qa_physics_tv_poses_sheet.png")
    sheet.save(out_p)
    print("SAVED:", out_p)


def stitch_film_sheet():
    from PIL import Image, ImageDraw
    tiles = [
        ("1. DOUBLE HAMMER HOIST (EP.15/49 TWIN SMASH)", "film_01_hammer_hoist.png"),
        ("2. DOUBLE HAMMER SLAM (12600t GROUND IMPACT)", "film_02_hammer_slam.png"),
        ("3. HERO S.P.D. VICTORY SALUTE (EP.14/44)", "film_03_hero_salute.png"),
        ("4. TWIN SHOULDER RUBY CANNON STANCE", "film_04_shoulder_cannon.png"),
        ("5. HEAVY 12600t HYDRAULIC LANDING SQUAT", "film_05_landing_heavy.png"),
        ("6. DIRECTIONAL FLANK HIT STAGGER (SIDE)", "film_06_hit_side.png"),
    ]
    W, H, bar = 576, 576, 36
    sheet = Image.new("RGB", (W * 3, (H + bar) * 2), (16, 18, 24))
    draw = ImageDraw.Draw(sheet)
    for idx, (lbl, fn) in enumerate(tiles):
        im = Image.open(os.path.join(OUT_DIR, fn)).convert("RGB")
        if im.size != (W, H):
            im = im.resize((W, H), Image.Resampling.LANCZOS)
        r, c = divmod(idx, 3)
        x0, y0 = c * W, r * (H + bar)
        sheet.paste(im, (x0, y0 + bar))
        draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
        draw.text((x0 + 12, y0 + 10), lbl, fill=(255, 224, 118))
    out_p = os.path.join(OUT_DIR, "qa_film_actions_sheet.png")
    sheet.save(out_p)
    print("SAVED:", out_p)


def stitch_deep_sheet():
    from PIL import Image, ImageDraw
    tiles = [
        ("1. SKYWARD ANUBICIUM UPPERCUT (EP.14/24)",   "deep_01_uppercut_sky.png"),
        ("2. 12600t HORIZONTAL BACKHAND SWEEP",        "deep_02_backhand_sweep.png"),
        ("3. EP.50 ALL-OUT FULL BURST (ALL WEAPONS)",  "deep_03_full_burst.png"),
        ("4. EP.14 S.P.D. EMERGENCY ROLL-CALL",        "deep_04_rollcall.png"),
        ("5. EP.24/50 ANUBICIUM POWER OVERDRIVE ROAR", "deep_05_power_roar.png"),
        ("6. EP.15/44 12600t SEISMIC STOMP QUAKE",     "deep_06_heavy_stomp.png"),
    ]
    W, H, bar = 576, 576, 36
    sheet = Image.new("RGB", (W * 3, (H + bar) * 2), (16, 18, 24))
    draw = ImageDraw.Draw(sheet)
    for idx, (lbl, fn) in enumerate(tiles):
        im = Image.open(os.path.join(OUT_DIR, fn)).convert("RGB")
        if im.size != (W, H):
            im = im.resize((W, H), Image.Resampling.LANCZOS)
        r, c = divmod(idx, 3)
        x0, y0 = c * W, r * (H + bar)
        sheet.paste(im, (x0, y0 + bar))
        draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
        draw.text((x0 + 12, y0 + 10), lbl, fill=(116, 255, 198))
    out_p = os.path.join(OUT_DIR, "qa_deep_film_expansion_sheet.png")
    sheet.save(out_p)
    print("SAVED:", out_p)


def stitch_deep2_sheet():
    from PIL import Image, ImageDraw
    tiles = [
        ("1. 12600t EMERGENCY BRAKE SKID (HEEL DIG)",  "deep2_01_brake_skid.png"),
        ("2. EP.15/49 ARMORED SPRINT BULL-CHARGE",     "deep2_02_sprint_charge.png"),
        ("3. DIRECTIONAL FLANK KNOCKDOWN (SIDE CRASH)","deep2_03_knockdown_side.png"),
        ("4. BLOCKED BOSS-BEAM GUARD IMPACT RECOIL",   "deep2_04_guard_impact.png"),
        ("5. EP.24/49 12600t BREACHING FRONT KICK",    "deep2_05_breach_kick.png"),
        ("6. EP.14/24 S.P.D. CATCH-ROPE TETHER LAUNCH","deep2_06_catch_rope.png"),
    ]
    W, H, bar = 576, 576, 36
    sheet = Image.new("RGB", (W * 3, (H + bar) * 2), (16, 18, 24))
    draw = ImageDraw.Draw(sheet)
    for idx, (lbl, fn) in enumerate(tiles):
        im = Image.open(os.path.join(OUT_DIR, fn)).convert("RGB")
        if im.size != (W, H):
            im = im.resize((W, H), Image.Resampling.LANCZOS)
        r, c = divmod(idx, 3)
        x0, y0 = c * W, r * (H + bar)
        sheet.paste(im, (x0, y0 + bar))
        draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
        draw.text((x0 + 12, y0 + 10), lbl, fill=(255, 198, 126))
    out_p = os.path.join(OUT_DIR, "qa_deep_physics_v2_sheet.png")
    sheet.save(out_p)
    print("SAVED:", out_p)


if __name__ == "__main__":
    if "--stitch-physics" in sys.argv:
        stitch_physics_sheet()
    elif "--stitch-film" in sys.argv:
        stitch_film_sheet()
    elif "--stitch-deep2" in sys.argv:
        stitch_deep2_sheet()
    elif "--stitch-deep" in sys.argv:
        stitch_deep_sheet()
    elif "--stitch" in sys.argv:
        stitch_sheet()
    else:
        render_poses()
