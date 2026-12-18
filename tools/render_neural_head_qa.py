#!/usr/bin/env python3
"""Render 4-angle close-up Cycles CUDA comparison of the Hybrid Neural-3D DekaBase Head vs merc_b_15.jpg."""

import math
import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
OUT_DIR = os.path.join(ROOT, "renders", "neural_qa")
REF_IMG = os.path.join(ROOT, "references", "extra_20", "merc_b_15.jpg")
COMPARE_OUT = os.path.join(OUT_DIR, "hybrid_head_compare.png")


def render_blender():
    import bpy
    from mathutils import Vector

    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    scene = bpy.context.scene

    # Force CUDA on GTX 1650 (avoid OPTIX PTX compile stall!)
    scene.render.engine = "CYCLES"
    cp = bpy.context.preferences.addons["cycles"].preferences
    cp.compute_device_type = "CUDA"
    cp.get_devices()
    for d in cp.devices:
        d.use = (d.type == "CUDA")
    scene.cycles.device = "GPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    # Ensure studio lighting is clean and bright
    cam_obj = scene.camera
    if cam_obj is None:
        cam_data = bpy.data.cameras.new("Cam_HeadQA")
        cam_obj = bpy.data.objects.new("Cam_HeadQA", cam_data)
        scene.collection.objects.link(cam_obj)
        scene.camera = cam_obj
    cam_obj.data.type = "PERSP"
    cam_obj.data.lens = 85.0
    cam_obj.data.clip_start = 0.5
    cam_obj.data.clip_end = 1000.0

    # Measure actual Head collection bounding center
    head_col = bpy.data.collections.get("Head")
    pts = []
    for o in head_col.objects:
        if o.type == "MESH":
            for b in o.bound_box:
                pts.append(o.matrix_world @ Vector(b))
    min_x = min(p.x for p in pts)
    max_x = max(p.x for p in pts)
    min_y = min(p.y for p in pts)
    max_y = max(p.y for p in pts)
    min_z = min(p.z for p in pts)
    max_z = max(p.z for p in pts)
    target = Vector(((min_x + max_x) * 0.5, (min_y + max_y) * 0.5, (min_z + max_z) * 0.5 + 0.3))
    print(f"HEAD_WORLD_BBOX: X=[{min_x:.2f}..{max_x:.2f}] Y=[{min_y:.2f}..{max_y:.2f}] Z=[{min_z:.2f}..{max_z:.2f}]")

    views = [
        ("head_34",    Vector((15.5, -24.5, 84.8)), target),   # Matches merc_b_15.jpg 3/4 left-front angle!
        ("head_front", Vector((0.0,  -28.5, 83.8)), target),   # Straight front
        ("head_side",  Vector((29.0,   2.2, 83.8)), target),   # Pure left profile
        ("head_back",  Vector((14.0,  26.5, 92.5)), target),   # Elevated rear 3/4 clearing backpack tower!
    ]

    for name, loc, tgt in views:
        cam_obj.location = loc
        direction = tgt - loc
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_DIR, f"{name}.png")
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED: {scene.render.filepath}")


def stitch_compare():
    from PIL import Image, ImageDraw

    ref = Image.open(REF_IMG).convert("RGB")
    # Crop ref cleanly around the head (upper center of merc_b_15.jpg)
    rw, rh = ref.size
    ref_crop = ref.crop((int(rw * 0.08), int(rh * 0.0), int(rw * 0.92), int(rh * 0.84))).resize((640, 640), Image.Resampling.LANCZOS)

    imgs = [
        ("REAL PHOTO (merc_b_15.jpg)", ref_crop),
        ("3D HYBRID 3/4 (Hunyuan3D-2 + Optics)", Image.open(os.path.join(OUT_DIR, "head_34.png")).convert("RGB")),
        ("3D HYBRID FRONT", Image.open(os.path.join(OUT_DIR, "head_front.png")).convert("RGB")),
        ("3D HYBRID SIDE (Left Profile)", Image.open(os.path.join(OUT_DIR, "head_side.png")).convert("RGB")),
        ("3D HYBRID BACK", Image.open(os.path.join(OUT_DIR, "head_back.png")).convert("RGB")),
    ]

    # 2 rows x 3 cols: top=[Ref, 3/4, Front], bottom=[Ref_zoom, Side, Back]
    ref_zoom = ref.crop((int(rw * 0.18), int(rh * 0.04), int(rw * 0.82), int(rh * 0.68))).resize((640, 640), Image.Resampling.LANCZOS)
    grid = [
        imgs[0], imgs[1], imgs[2],
        ("REAL PHOTO (Face/Snout Zoom)", ref_zoom), imgs[3], imgs[4],
    ]
    W, H = 640, 640
    bar = 36
    sheet = Image.new("RGB", (W * 3, (H + bar) * 2), (18, 20, 26))
    draw = ImageDraw.Draw(sheet)
    for idx, (label, im) in enumerate(grid):
        r, c = divmod(idx, 3)
        x0 = c * W
        y0 = r * (H + bar)
        sheet.paste(im, (x0, y0 + bar))
        draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
        draw.text((x0 + 14, y0 + 10), label, fill=(240, 245, 255))
    sheet.save(COMPARE_OUT)
    print(f"SAVED_COMPARE: {COMPARE_OUT}")


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch_compare()
    else:
        render_blender()
