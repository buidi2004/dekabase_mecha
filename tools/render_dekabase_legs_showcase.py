#!/usr/bin/env python3
"""Render comprehensive Cycles GPU showcase + leg macro inspection sheets for Form 3 (DekaBase Robo)
2-Leg Overhaul anchored to Delta Base.zip & Dekaranger TV-Suit references.

Outputs:
  - renders/dekabase_legs_overhaul_showcase.png  (6-view full-body Form 3 showcase + Walk pose)
  - renders/neural_qa/legs_overhaul_macros.png   (6-view close-up leg macros: Front, Left, Right, Back, 3/4, Sole Underside)
  - renders/neural_qa/robo_legs_front_full.png   (Front orthographic/telephoto view for Stage 4 spatial_qa_oracle.py)
"""
import math
import os
import subprocess
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
OUT_DIR = os.path.join(ROOT, "renders", "neural_qa", "legs_overhaul")
SHOWCASE_OUT = os.path.join(ROOT, "renders", "dekabase_legs_overhaul_showcase.png")
MACROS_OUT = os.path.join(ROOT, "renders", "neural_qa", "legs_overhaul_macros.png")
FRONT_ORACLE_OUT = os.path.join(ROOT, "renders", "neural_qa", "robo_legs_front_full.png")


def render_blender():
    import bpy
    from mathutils import Vector

    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    scene = bpy.context.scene
    arm = bpy.data.objects["Armature_DekaBase"]

    scene.render.engine = "CYCLES"
    free_mib = 0
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=memory.free", "--format=csv,noheader,nounits"],
            text=True,
        ).strip()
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
        scene.cycles.samples = 32
    else:
        cp.compute_device_type = "NONE"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 18
        scene.cycles.max_bounces = 4

    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_use_gpu = False
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False

    # Mute all NLA tracks & zero rest pose cleanly
    if arm.animation_data:
        arm.animation_data.action = None
        for trk in arm.animation_data.nla_tracks:
            trk.mute = True
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()

    # Add symmetric balanced studio fill lights so Left & Right flanks are evaluated fairly!
    for l_name, l_loc, l_rot, l_energy, l_size in [
        ("QA_SymFill_L", ( 95.0, -55.0, 48.0), (62.0, 0.0,  58.0), 42000.0, 48.0),
        ("QA_SymFill_R", (-95.0, -55.0, 48.0), (62.0, 0.0, -58.0), 42000.0, 48.0),
        ("QA_BackFill",  (  0.0,  98.0, 46.0), (65.0, 0.0, 180.0), 48000.0, 56.0),
    ]:
        if l_name not in bpy.data.objects:
            ld = bpy.data.lights.new(l_name, "AREA")
            ld.energy = l_energy
            ld.size = l_size
            lo = bpy.data.objects.new(l_name, ld)
            lo.location = l_loc
            lo.rotation_euler = tuple(math.radians(a) for a in l_rot)
            scene.collection.objects.link(lo)

    sl_d = bpy.data.lights.new("QA_SoleBounce", "AREA")
    sl_d.energy = 110000.0
    sl_d.size = 68.0
    sl_o = bpy.data.objects.new("QA_SoleBounce", sl_d)
    sl_o.location = (0.0, 2.0, -32.0)
    sl_o.rotation_euler = (math.radians(180.0), 0.0, 0.0)
    scene.collection.objects.link(sl_o)
    sl_o.hide_render = True

    cam = scene.camera
    cam.data.type = "PERSP"
    cam.data.clip_start = 0.5
    cam.data.clip_end = 1500.0

    # 6 Full-Body Form 3 Showcase Views
    full_views = [
        ("full_01_front",      None,              1, Vector((  0.0, -185.0, 44.5)), Vector((0.0, 0.0, 44.5)), 58.0),
        ("full_02_left_side",  None,              1, Vector((185.0,    0.0, 44.5)), Vector((0.0, 0.0, 44.5)), 58.0),
        ("full_03_right_side", None,              1, Vector((-185.0,   0.0, 44.5)), Vector((0.0, 0.0, 44.5)), 58.0),
        ("full_04_back",       None,              1, Vector((  0.0,  185.0, 44.5)), Vector((0.0, 0.0, 44.5)), 58.0),
        ("full_05_hero_34",    None,              1, Vector((118.0, -148.0, 42.0)), Vector((0.0, 0.0, 44.0)), 52.0),
        ("full_06_walk_pose",  "AN_DekaBase_Walk",1, Vector((115.0, -142.0, 42.0)), Vector((0.0, 0.0, 42.0)), 52.0),
    ]

    # 6 Close-Up Leg Macro Views (Rest Pose)
    macro_views = [
        ("macro_01_front",     Vector((  0.0, -104.0, 22.5)), Vector((  0.0, -2.0, 22.0)), 58.0),
        ("macro_02_left_side", Vector((104.0,    2.0, 23.0)), Vector(( 16.0,  2.0, 22.5)), 58.0),
        ("macro_03_right_side",Vector((-104.0,   2.0, 23.0)), Vector((-16.0,  2.0, 22.5)), 58.0),
        ("macro_04_back",      Vector((  0.0,  106.0, 22.5)), Vector((  0.0,  6.0, 22.0)), 58.0),
        ("macro_05_hero_34",   Vector(( 74.0,  -82.0, 28.0)), Vector((  4.0, -2.0, 20.5)), 55.0),
        ("macro_06_soles",     Vector((  0.0,   -2.0, -94.0)), Vector((  0.0, -2.0,  0.0)), 60.0),
    ]

    fl = bpy.data.objects.get("Studio_Hangar_Floor")

    def do_render(filepath):
        scene.render.filepath = filepath
        try:
            bpy.ops.render.render(write_still=True)
        except RuntimeError as e:
            if "CUDA" in str(e) or "memory" in str(e).lower():
                scene.cycles.device = "CPU"
                scene.cycles.samples = 18
                bpy.ops.render.render(write_still=True)
            else:
                raise
        print(f"RENDERED: {filepath}")

    for name, act_name, frame, loc, tgt, lens in full_views:
        if act_name:
            arm.animation_data.action = bpy.data.actions[act_name]
            scene.frame_set(frame)
        else:
            arm.animation_data.action = None
            for pb in arm.pose.bones:
                pb.location = (0.0, 0.0, 0.0)
                pb.rotation_euler = (0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        if fl:
            fl.hide_render = False
        sl_o.hide_render = True
        cam.data.lens = lens
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        out_p = os.path.join(OUT_DIR, f"{name}.png")
        do_render(out_p)
        if name == "full_01_front":
            # Also save clean transparent-BG front silhouette for Stage 4 spatial_qa_oracle.py!
            if fl:
                fl.hide_render = True
            scene.render.film_transparent = True
            scene.render.image_settings.color_mode = "RGBA"
            do_render(FRONT_ORACLE_OUT)
            scene.render.film_transparent = False
            scene.render.image_settings.color_mode = "RGB"
            if fl:
                fl.hide_render = False

    # Reset rest pose for macros
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()

    for name, loc, tgt, lens in macro_views:
        is_sole = (name == "macro_06_soles")
        if fl:
            fl.hide_render = is_sole
        sl_o.hide_render = not is_sole
        cam.data.lens = lens
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        do_render(os.path.join(OUT_DIR, f"{name}.png"))

    if fl:
        fl.hide_render = False


def stitch():
    from PIL import Image, ImageDraw, ImageFont

    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 18)
    except Exception:
        font = ImageFont.load_default()

    def build_grid(items, out_path):
        W, H, bar = 640, 640, 38
        sheet = Image.new("RGB", (W * 3, (H + bar) * 2), (16, 20, 28))
        draw = ImageDraw.Draw(sheet)
        for idx, (lbl, fn) in enumerate(items):
            r, c = divmod(idx, 3)
            x0, y0 = c * W, r * (H + bar)
            im = Image.open(os.path.join(OUT_DIR, fn)).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
            sheet.paste(im, (x0, y0 + bar))
            draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(22, 28, 40))
            draw.text((x0 + 14, y0 + 9), lbl, fill=(242, 248, 255), font=font)
        sheet.save(out_path)
        print(f"STITCHED: {out_path}")

    build_grid([
        ("1. FULL FRONT (89.66m Form 3)",     "full_01_front.png"),
        ("2. FULL LEFT SIDE (+X Outer)",      "full_02_left_side.png"),
        ("3. FULL RIGHT SIDE (-X Symmetry)",  "full_03_right_side.png"),
        ("4. FULL BACK (Single Outer Tread)", "full_04_back.png"),
        ("5. FULL HERO 3/4 VIEW",             "full_05_hero_34.png"),
        ("6. ACTION WALK STRIDE (f1, 0 BVH)", "full_06_walk_pose.png"),
    ], SHOWCASE_OUT)

    build_grid([
        ("1. MACRO FRONT LEGS (Gold + 24 Emerald + 5-Cell Ruby)", "macro_01_front.png"),
        ("2. MACRO LEFT OUTER (+X Delta Base Wheel + S.P.D)",     "macro_02_left_side.png"),
        ("3. MACRO RIGHT OUTER (-X Exact Symmetry Check)",        "macro_03_right_side.png"),
        ("4. MACRO BACK CALVES (1 Tread + Inner Hinge Bay)",      "macro_04_back.png"),
        ("5. MACRO HERO 3/4 (Thighs + Knees + Toes Protrusion)",  "macro_05_hero_34.png"),
        ("6. MACRO FOOT SOLES UNDERSIDE (Pure White Z=0.000m)",   "macro_06_soles.png"),
    ], MACROS_OUT)


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch()
    else:
        render_blender()
