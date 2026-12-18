#!/usr/bin/env python3
"""Render 6-panel Cycles CUDA macro comparison of 5-Tier Deep Sculpted 3D Relief DX Legs
directly side-by-side against BOTH user close-up DX photos (`dx_leg_side_relief_user.png` & `dx_leg_closeup_user.png`) and `merc_b_12.jpg`."""

import math
import os
import subprocess
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
OUT_DIR = os.path.join(ROOT, "renders", "neural_qa")
COMPARE_OUT = os.path.join(OUT_DIR, "hybrid_legs_compare.png")


def render_blender():
    import bpy
    from mathutils import Vector

    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    scene = bpy.context.scene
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
        scene.cycles.samples = 36
    else:
        cp.compute_device_type = "NONE"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 20
        scene.cycles.max_bounces = 4
        scene.cycles.diffuse_bounces = 2
        scene.cycles.glossy_bounces = 2

    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_use_gpu = False
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    cam = scene.camera
    cam.data.type = "PERSP"
    cam.data.lens = 60.0
    cam.data.clip_start = 0.5
    cam.data.clip_end = 1000.0

    # Dedicated soft upward fill lamp ONLY for underside soles
    sl_d = bpy.data.lights.new("Sole_BounceLight", "AREA")
    sl_d.energy = 120000.0
    sl_d.size = 70.0
    sl_o = bpy.data.objects.new("Sole_BounceLight", sl_d)
    sl_o.location = (0.0, 2.0, -32.0)
    sl_o.rotation_euler = (math.radians(180.0), 0.0, 0.0)
    scene.collection.objects.link(sl_o)
    sl_o.hide_render = True

    views = [
        # 1. EXACT OBLIQUE SIDE-RELIEF ANGLE matching user's new close-up photo (`dx_leg_side_relief_user.png` — full Z=0..50m incl. 5-rib silver cap!)
        ("leg_oblique_relief", Vector((-82.0, -48.0, 40.0)), Vector((-19.0,  3.0, 26.5))),
        # 2. Exact Matched Right-Leg High-3/4 matching user's 1st close-up (`dx_leg_closeup_user.png`) — full 5-rib cap + foot framed!
        ("leg_user_match_34",  Vector((-82.0, -72.0, 44.0)), Vector((-12.0, -1.0, 22.5))),
        # 3. Left Outer Shin Side Profile matching `merc_b_12.jpg` (full height floor -> 5-rib silver cap!)
        ("leg_outer_side",     Vector((114.0,   4.0, 24.5)), Vector(( 18.0,  4.0, 24.5))),
        # 4. Front Both Legs Macro (Pelvis + Thighs + 24-Emerald Knees + Hollow Bays + 5-Cell Ruby Toes!)
        ("leg_front_both",     Vector((  0.0, -108.0, 22.0)), Vector(( 0.0, -4.0, 20.5))),
        # 5. Pure White Sculpted Foot Sole Underside (`merc_b_09.jpg`)
        ("leg_soles_under",    Vector((  0.0,   2.0, -96.0)), Vector(( 0.0,  2.0,  0.0))),
    ]
    for name, loc, tgt in views:
        fl = bpy.data.objects.get("Studio_Hangar_Floor")
        if fl:
            fl.hide_render = (name == "leg_soles_under")
        sl_o.hide_render = (name != "leg_soles_under")
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_DIR, f"{name}.png")
        try:
            bpy.ops.render.render(write_still=True)
        except RuntimeError as e:
            if "CUDA" in str(e) or "memory" in str(e).lower():
                scene.cycles.device = "CPU"
                scene.cycles.samples = 20
                bpy.ops.render.render(write_still=True)
            else:
                raise
        print(f"RENDERED: {scene.render.filepath}")
    fl = bpy.data.objects.get("Studio_Hangar_Floor")
    if fl:
        fl.hide_render = False


def stitch_compare():
    from PIL import Image, ImageDraw

    def fit_ref(rel, box=None):
        im = Image.open(os.path.join(ROOT, rel)).convert("RGB")
        if box is not None:
            w, h = im.size
            im = im.crop((int(box[0]*w), int(box[1]*h), int(box[2]*w), int(box[3]*h)))
        out = Image.new("RGB", (640, 640), (242, 244, 248))
        im.thumbnail((640, 640), Image.Resampling.LANCZOS)
        out.paste(im, ((640 - im.width)//2, (640 - im.height)//2))
        return out

    grid = [
        ("USER SIDE RELIEF PHOTO (392b6e7a)",     fit_ref("references/part_refs/dx_leg_side_relief_user.png")),
        ("3D 5-TIER OBLIQUE RELIEF (V3 Pass 3)",  Image.open(os.path.join(OUT_DIR, "leg_oblique_relief.png")).convert("RGB")),
        ("USER GLB RELIEF REF (Raking Light)",    fit_ref("renders/neural_qa/user_glb_leg_relief_audit.png", (0.50, 0.00, 1.00, 0.50))),
        ("USER DX REF 3/4 (dx_leg_closeup)",      fit_ref("references/part_refs/dx_leg_closeup_user.png")),
        ("3D MATCHED RIGHT LEG 3/4 (5-Tier V3)",  Image.open(os.path.join(OUT_DIR, "leg_user_match_34.png")).convert("RGB")),
        ("3D LEFT OUTER SHIN + FRONT (Split)",    None),
    ]
    # Bottom-right: crisp side-by-side split of Left Outer Shin + Front Both Legs
    im_side = Image.open(os.path.join(OUT_DIR, "leg_outer_side.png")).convert("RGB").crop((90, 0, 550, 640)).resize((320, 640), Image.Resampling.LANCZOS)
    im_frnt = Image.open(os.path.join(OUT_DIR, "leg_front_both.png")).convert("RGB").crop((90, 0, 550, 640)).resize((320, 640), Image.Resampling.LANCZOS)
    split = Image.new("RGB", (640, 640), (18, 20, 26))
    split.paste(im_side, (0, 0))
    split.paste(im_frnt, (320, 0))
    grid[5] = ("3D LEFT SIDE | 3D FRONT BOTH LEGS", split)

    W, H, bar = 640, 640, 36
    sheet = Image.new("RGB", (W * 3, (H + bar) * 2), (18, 20, 26))
    draw = ImageDraw.Draw(sheet)
    for idx, (lbl, im) in enumerate(grid):
        r, c = divmod(idx, 3)
        x0, y0 = c * W, r * (H + bar)
        sheet.paste(im, (x0, y0 + bar))
        draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
        draw.text((x0 + 14, y0 + 10), lbl, fill=(240, 246, 255))
    sheet.save(COMPARE_OUT)
    print(f"SAVED_LEGS_COMPARE: {COMPARE_OUT}")


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch_compare()
    else:
        render_blender()
