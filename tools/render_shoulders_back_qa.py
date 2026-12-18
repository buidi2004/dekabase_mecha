#!/usr/bin/env python3
"""Stage 4 — Dedicated 8-Angle Cycles CUDA Macro QA + Transparent Ortho Oracle Renders for Shoulders & Back."""

import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
OUT_DIR = os.path.join(ROOT, "renders", "shoulders_back_qa")
WORK_DIR = os.path.join(ROOT, "work")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(WORK_DIR, exist_ok=True)


def render_blender():
    import bpy, subprocess
    from mathutils import Vector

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
        res = 640
    else:
        cp.compute_device_type = "NONE"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 18
        res = 512

    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_use_gpu = False
    scene.render.resolution_x = res
    scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    cam = scene.camera
    cam.data.clip_start = 0.5
    cam.data.clip_end = 1000.0

    # Add a subtle raking oblique rim light to reveal physical 3D relief steps on shoulders & back clearly
    rl_data = bpy.data.lights.new("QA_RakingRim", type="AREA")
    rl_data.energy = 260000.0
    rl_data.size = 18.0
    rl_obj = bpy.data.objects.new("QA_RakingRim", rl_data)
    bpy.context.scene.collection.objects.link(rl_obj)
    rl_obj.location = (55.0, 52.0, 108.0)
    rl_obj.rotation_euler = (Vector((0.0, 14.0, 72.0)) - rl_obj.location).to_track_quat("-Z", "Y").to_euler()

    # 8 Studio Macro Views (Perspective, matched lenses)
    persp_views = [
        ("sb_01_sh_front_34",   Vector((44.0, -44.0, 79.0)), Vector((18.5,  0.5, 74.5)), 72.0),
        ("sb_02_sh_front_both", Vector(( 0.0, -96.0, 75.5)), Vector(( 0.0,  0.0, 74.5)), 68.0),
        ("sb_03_side_90_upper", Vector((96.0,   5.0, 72.0)), Vector(( 6.0,  5.0, 71.5)), 64.0),
        ("sb_04_sh_rear_macro", Vector((28.0,  58.0, 74.0)), Vector((19.5,  4.0, 72.5)), 72.0),
        ("sb_05_top_rear_34",   Vector((46.0,  60.0, 114.0)), Vector(( 4.0, 10.0, 78.5)), 60.0),
        ("sb_06_back_full_rear",Vector(( 0.0, 118.0, 68.0)), Vector(( 0.0, 14.0, 67.0)), 62.0),
        ("sb_07_back_34_raking",Vector((58.0,  86.0, 76.0)), Vector(( 0.0, 16.0, 71.0)), 66.0),
        ("sb_08_shield_macro",  Vector(( 6.5,  54.0, 67.5)), Vector(( 0.0, 24.8, 67.2)), 80.0),
    ]

    scene.render.film_transparent = False
    scene.render.image_settings.color_mode = "RGB"
    cam.data.type = "PERSP"
    for name, loc, tgt, lens_mm in persp_views:
        cam.data.lens = lens_mm
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_DIR, f"{name}.png")
        try:
            bpy.ops.render.render(write_still=True)
        except RuntimeError as e:
            if "CUDA" in str(e) or "memory" in str(e).lower():
                scene.cycles.device = "CPU"
                scene.cycles.samples = 16
                bpy.ops.render.render(write_still=True)
            else:
                raise
        print(f"RENDERED: {scene.render.filepath}")

    # 3 Transparent-BG True Orthographic Renders for Stage 4 `spatial_qa_oracle.py`!
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.samples = 16
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    cam.data.type = "ORTHO"

    # Hide collections selectively for clean isolated Back & Side Upper Oracles
    all_robot_cols = ["Head", "Torso_Chest", "Back_Anubian", "Shoulders_Arms", "Pelvis_Thighs", "Legs_Knees_Feet", "Crawler_Treads_Cannons"]

    def set_visible(keep_cols):
        for cn in all_robot_cols:
            c = bpy.data.collections.get(cn)
            if not c:
                continue
            hide = cn not in keep_cols
            for o in c.objects:
                o.hide_render = hide

    # 1) Full Rear Ortho (matches matte_back.png!)
    set_visible(all_robot_cols)
    cam.data.ortho_scale = 98.0
    cam.location = Vector((0.0, 140.0, 44.8))
    cam.rotation_euler = (Vector((0.0, 0.0, 44.8)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(WORK_DIR, "ren_ortho_full_back.png")
    bpy.ops.render.render(write_still=True)

    # 2) Full Left Side Ortho (matches matte_side.png!)
    cam.data.ortho_scale = 98.0
    cam.location = Vector((140.0, 0.0, 44.8))
    cam.rotation_euler = (Vector((0.0, 0.0, 44.8)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(WORK_DIR, "ren_ortho_full_side.png")
    bpy.ops.render.render(write_still=True)

    # 3) Isolated Upper Back + Backpack Ortho (matches ref_back_ortho_b13.png!)
    set_visible(["Back_Anubian"])
    # Hide lower pelvis/lumbar below Z=60m so silhouette matches backpack-only crop (`towers -> bumper bottom`)
    for o in bpy.data.collections["Back_Anubian"].objects:
        if o.type == "MESH":
            zs = [(o.matrix_world @ Vector(b)).z for b in o.bound_box]
            if max(zs) < 60.6:
                o.hide_render = True
    cam.data.ortho_scale = 34.0
    cam.location = Vector((0.0, 120.0, 74.8))
    cam.rotation_euler = (Vector((0.0, 18.0, 74.8)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(WORK_DIR, "ren_ortho_backpack_only.png")
    bpy.ops.render.render(write_still=True)

    # 4) Isolated Backpack Side 90° Ortho (matches ref_back_side_b12.png!)
    cam.data.ortho_scale = 34.0
    cam.location = Vector((120.0, 18.5, 74.8))
    cam.rotation_euler = (Vector((0.0, 18.5, 74.8)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(WORK_DIR, "ren_ortho_backpack_side.png")
    bpy.ops.render.render(write_still=True)

    print("SHOULDERS_BACK_QA_RENDER_OK")


def stitch_sheets():
    from PIL import Image, ImageDraw

    def crop_ref(rel, box):
        im = Image.open(os.path.join(ROOT, rel)).convert("RGB")
        w, h = im.size
        c = im.crop((int(box[0]*w), int(box[1]*h), int(box[2]*w), int(box[3]*h)))
        scale = min(640.0 / max(c.width, 1), 640.0 / max(c.height, 1))
        nw, nh = max(1, int(round(c.width * scale))), max(1, int(round(c.height * scale)))
        c = c.resize((nw, nh), Image.Resampling.LANCZOS)
        out = Image.new("RGB", (640, 640), (240, 242, 246))
        out.paste(c, ((640 - nw)//2, (640 - nh)//2))
        return out

    def load_ren(name):
        im = Image.open(os.path.join(OUT_DIR, f"{name}.png")).convert("RGB")
        return im.resize((640, 640), Image.Resampling.LANCZOS)

    def make_sheet(grid, cols, out_path):
        W, H, bar = 640, 640, 36
        rows = (len(grid) + cols - 1) // cols
        sheet = Image.new("RGB", (W * cols, (H + bar) * rows), (18, 20, 26))
        draw = ImageDraw.Draw(sheet)
        for idx, (lbl, im) in enumerate(grid):
            r, c = divmod(idx, cols)
            x0, y0 = c * W, r * (H + bar)
            sheet.paste(im, (x0, y0 + bar))
            draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
            draw.text((x0 + 14, y0 + 10), lbl, fill=(240, 246, 255))
        sheet.save(out_path)
        print(f"SAVED_SHEET: {out_path}")

    # SHEET 1 — SHOULDERS 4x2 MACRO COMPARISON (Real DX vs 3D Overhaul)
    sh_grid = [
        ("REAL SH 3/4 (merc_c_01)",        crop_ref("references/extra_20/merc_c_01.jpg", (0.62, 0.20, 0.99, 0.61))),
        ("3D SH FRONT 3/4 (78% Ruby+SPD)", load_ren("sb_01_sh_front_34")),
        ("REAL SH FRONT (merc_d_01)",      crop_ref("references/extra_20/merc_d_01.jpg", (0.14, 0.10, 0.84, 0.42))),
        ("3D SH FRONT BOTH (Split Crown)", load_ren("sb_02_sh_front_both")),
        ("REAL SIDE 90 (merc_d_02)",       crop_ref("references/extra_20/merc_d_02.jpg", (0.16, 0.04, 0.76, 0.56))),
        ("3D SIDE 90 (Collar+41°+Vent)",   load_ren("sb_03_side_90_upper")),
        ("REAL REAR SH (merc_d_03)",       crop_ref("references/extra_20/merc_d_03.jpg", (0.62, 0.12, 0.86, 0.46))),
        ("3D REAR SH (Tread+7Grv+White)",  load_ren("sb_04_sh_rear_macro")),
    ]
    make_sheet(sh_grid, 4, os.path.join(OUT_DIR, "qa_shoulders_compare.png"))

    # SHEET 2 — BACK 4x2 MACRO COMPARISON (Real DX vs 3D Overhaul)
    bk_grid = [
        ("REAL BACK FULL (merc_d_03)",     crop_ref("references/extra_20/merc_d_03.jpg", (0.12, 0.04, 0.85, 0.64))),
        ("3D BACK FULL REAR (0 Thruster)", load_ren("sb_06_back_full_rear")),
        ("REAL BACK 3/4 (merc_c_04)",      crop_ref("references/extra_20/merc_c_04.jpg", (0.01, 0.27, 0.36, 0.76))),
        ("3D BACK 3/4 RAKING (10-Course)", load_ren("sb_07_back_34_raking")),
        ("REAL BACK MACRO (merc_b_07)",    crop_ref("references/extra_20/merc_b_07.jpg", (0.22, 0.24, 0.77, 0.95))),
        ("3D SHIELD + CLERESTORY MACRO",   load_ren("sb_08_shield_macro")),
        ("REAL TOP-REAR 3/4 (merc_c_06)",  crop_ref("references/extra_20/merc_c_06.jpg", (0.56, 0.50, 0.94, 0.82))),
        ("3D TOP-REAR 3/4 (Black SPD)",    load_ren("sb_05_top_rear_34")),
    ]
    make_sheet(bk_grid, 4, os.path.join(OUT_DIR, "qa_back_compare.png"))


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch_sheets()
    else:
        render_blender()
