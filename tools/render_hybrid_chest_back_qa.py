#!/usr/bin/env python3
"""Render 6-angle macro Cycles CUDA comparison of Hybrid 2K PBR + CAD Chest, Side K-Truss, Roof Deck & Backpack vs real photos."""

import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
OUT_DIR = os.path.join(ROOT, "renders", "neural_qa")
COMPARE_CHEST = os.path.join(OUT_DIR, "hybrid_chest_compare.png")
COMPARE_BACK  = os.path.join(OUT_DIR, "hybrid_back_compare.png")


def render_blender():
    import bpy, subprocess
    from mathutils import Vector

    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    free_mib = 0
    if os.environ.get("CUDA_VISIBLE_DEVICES", "0") != "":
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
        scene.cycles.samples = 16
        scene.cycles.max_bounces = 4
        scene.cycles.diffuse_bounces = 2
        scene.cycles.glossy_bounces = 2
        scene.cycles.transmission_bounces = 4
        if hasattr(scene.render, "compositor_device"):
            scene.render.compositor_device = "CPU"
        res = 512
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_use_gpu = False
    scene.render.resolution_x = res
    scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    cam = scene.camera
    cam.data.type = "PERSP"
    cam.data.lens = 75.0
    cam.data.clip_start = 0.5
    cam.data.clip_end = 1000.0

    views = [
        # CHEST VIEWS (pulled back so full crown -> 90° L-feet & waist latch fit uncropped!)
        ("cb_chest_front", Vector((0.0,  -84.0, 63.0)), Vector((0.0, -12.0, 63.0)), 72.0),
        ("cb_chest_34",    Vector((38.0, -68.0, 70.0)), Vector((0.0, -10.0, 63.0)), 72.0),
        # High 34° top-side view showing BOTH gloss-black roof deck (ALL 4 exposed circular louvered fan vents!) AND full expanded 88% Side `—<` K-truss + 45° chamfer glass + silver band!
        ("cb_roof_side",   Vector((62.0, -40.0, 108.0)), Vector((3.0,   0.0, 69.5)), 54.0),
        # BACKPACK & REAR VIEWS (full tall twin shark-fin towers + pedestals + solid blue wrap skylight + bumper vents + full lower back & twin-tread rear calves!)
        ("cb_back_upper",  Vector((0.0,   98.0, 75.0)), Vector((0.0,  16.0, 74.0)), 72.0),
        ("cb_back_34",     Vector((54.0,  78.0, 79.0)), Vector((0.0,  15.0, 74.0)), 72.0),
        ("cb_back_lower",  Vector((0.0,  138.0, 29.0)), Vector((0.0,  10.0, 28.0)), 60.0),
    ]
    arm_col = bpy.data.collections.get("Shoulders_Arms")
    for name, loc, tgt, lens_mm in views:
        cam.data.lens = lens_mm
        saved_hide = {}
        if name == "cb_roof_side" and arm_col is not None:
            for obj in arm_col.all_objects:
                saved_hide[obj.name] = obj.hide_render
                obj.hide_render = True
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_DIR, f"{name}.png")
        try:
            bpy.ops.render.render(write_still=True)
        except RuntimeError as e:
            if "CUDA" in str(e) or "memory" in str(e).lower():
                print("CUDA_OOM_FALLBACK_TO_CPU_OIDN:", e)
                scene.cycles.device = "CPU"
                scene.cycles.samples = 16
                scene.cycles.denoiser = "OPENIMAGEDENOISE"
                bpy.ops.render.render(write_still=True)
            else:
                raise
        finally:
            for oname, was_hidden in saved_hide.items():
                if oname in bpy.data.objects:
                    bpy.data.objects[oname].hide_render = was_hidden
        print(f"RENDERED: {scene.render.filepath}")


def stitch_compare():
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

    def make_sheet(grid, out_path):
        W, H, bar = 640, 640, 36
        sheet = Image.new("RGB", (W * 3, (H + bar) * 2), (18, 20, 26))
        draw = ImageDraw.Draw(sheet)
        for idx, (lbl, im) in enumerate(grid):
            if im.size != (W, H):
                im = im.resize((W, H), Image.Resampling.LANCZOS)
            r, c = divmod(idx, 3)
            x0, y0 = c * W, r * (H + bar)
            sheet.paste(im, (x0, y0 + bar))
            draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
            draw.text((x0 + 14, y0 + 10), lbl, fill=(240, 246, 255))
        sheet.save(out_path)
        print(f"SAVED: {out_path}")

    chest_grid = [
        ("REAL CHEST ORTHO (merc_b_11.jpg)",   crop_ref("references/extra_20/merc_b_11.jpg", (0.26, 0.12, 0.72, 0.58))),
        ("3D HYBRID CHEST FRONT (2K Foil+24)", Image.open(os.path.join(OUT_DIR, "cb_chest_front.png")).convert("RGB")),
        ("3D HYBRID CHEST 3/4 (Prism+Grille)", Image.open(os.path.join(OUT_DIR, "cb_chest_34.png")).convert("RGB")),
        ("REAL CHEST 3/4 (merc_c_01.jpg)",     crop_ref("references/extra_20/merc_c_01.jpg", (0.02, 0.25, 0.65, 0.96))),
        ("REAL SIDE K-TRUSS (merc_b_12.jpg)",  crop_ref("references/extra_20/merc_b_12.jpg", (0.28, 0.16, 0.54, 0.56))),
        ("3D ROOF DECK + SIDE K-TRUSS",        Image.open(os.path.join(OUT_DIR, "cb_roof_side.png")).convert("RGB")),
    ]
    make_sheet(chest_grid, COMPARE_CHEST)

    back_grid = [
        ("REAL BACKPACK (merc_b_07.jpg)",      crop_ref("references/extra_20/merc_b_07.jpg", (0.22, 0.36, 0.78, 0.95))),
        ("3D HYBRID BACKPACK REAR (2K Shield)",Image.open(os.path.join(OUT_DIR, "cb_back_upper.png")).convert("RGB")),
        ("3D BACKPACK 3/4 (26° Slope+Towers)", Image.open(os.path.join(OUT_DIR, "cb_back_34.png")).convert("RGB")),
        ("REAL BACK FULL (merc_b_13.jpg)",     crop_ref("references/extra_20/merc_b_13.jpg", (0.24, 0.05, 0.82, 0.95))),
        ("REAL SIDE BACKPACK (merc_c_04.jpg)", crop_ref("references/extra_20/merc_c_04.jpg", (0.02, 0.30, 0.35, 0.74))),
        ("3D LOWER BACK + WHITE CALVES",       Image.open(os.path.join(OUT_DIR, "cb_back_lower.png")).convert("RGB")),
    ]
    make_sheet(back_grid, COMPARE_BACK)


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch_compare()
    else:
        render_blender()
