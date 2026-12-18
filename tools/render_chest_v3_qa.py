#!/usr/bin/env python3
"""Stage 4 — Dedicated Macro Cycles CUDA & Ortho Spatial Oracle QA Renderer for Chest v3."""

import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
OUT_DIR = os.path.join(ROOT, "renders", "chest_v3_qa")
WORK_DIR = os.path.join(ROOT, "work")
USER_REF = "/home/buidi/.gemini/antigravity/brain/82aeaa76-b952-4654-b972-12b3f7052811/.user_uploaded/media_1797536757091_114edb27.png"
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
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.render.image_settings.color_mode = "RGB"

    cam = scene.camera
    cam.data.clip_start = 0.5
    cam.data.clip_end = 1000.0
    cam.data.type = "PERSP"

    # 4 Macro Studio Views: exact user-macro crop (matching media_1797536757091_114edb27.png), full front, 3/4, raking!
    views = [
        ("ch_01_upper_macro",   Vector(( 0.0, -58.0, 71.8)), Vector((0.0, -13.5, 71.5)), 82.0, 768, 512),
        ("ch_02_full_front",    Vector(( 0.0, -84.0, 63.8)), Vector((0.0, -12.5, 63.8)), 72.0, res, res),
        ("ch_03_oblique_34",    Vector((36.0, -64.0, 71.5)), Vector((0.0, -11.5, 66.0)), 72.0, res, res),
        ("ch_04_raking_detail", Vector((24.0, -44.0, 79.5)), Vector((0.0, -13.5, 71.0)), 76.0, res, res),
    ]
    for name, loc, tgt, lens_mm, rx, ry in views:
        scene.render.resolution_x = rx
        scene.render.resolution_y = ry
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

    # Transparent-BG True Orthographic Chest Render for Stage 4 `spatial_qa_oracle.py`!
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.samples = 16
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    cam.data.type = "ORTHO"
    for cn in ["Head", "Back_Anubian", "Shoulders_Arms", "Pelvis_Thighs", "Legs_Knees_Feet", "Crawler_Treads_Cannons"]:
        c = bpy.data.collections.get(cn)
        if c:
            for o in c.objects:
                o.hide_render = True
    cam.data.ortho_scale = 30.0
    cam.location = Vector((0.0, -80.0, 64.2))
    cam.rotation_euler = (Vector((0.0, -12.0, 64.2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(WORK_DIR, "ren_ortho_chest_front.png")
    bpy.ops.render.render(write_still=True)
    print("CHEST_V3_QA_RENDER_OK")


def stitch_sheet():
    from PIL import Image, ImageDraw

    def load_fit(path, tw, th, crop_box=None):
        im = Image.open(path).convert("RGB")
        if crop_box:
            w, h = im.size
            im = im.crop((int(crop_box[0]*w), int(crop_box[1]*h), int(crop_box[2]*w), int(crop_box[3]*h)))
        scale = min(tw / max(im.width, 1), th / max(im.height, 1))
        nw, nh = max(1, int(round(im.width * scale))), max(1, int(round(im.height * scale)))
        im = im.resize((nw, nh), Image.Resampling.LANCZOS)
        out = Image.new("RGB", (tw, th), (22, 24, 30))
        out.paste(im, ((tw - nw)//2, (th - nh)//2))
        return out

    # 1) Direct 1:1 Upper-Center Macro Compare (exact side-by-side matching user's 2 uploaded images!)
    W, H, bar = 768, 512, 38
    s1 = Image.new("RGB", (W * 2, H + bar), (16, 18, 24))
    d1 = ImageDraw.Draw(s1)
    tiles_macro = [
        ("REAL BANDAI DX UPPER-CENTER CHEST (merc_b_11 hi-res)", load_fit(os.path.join(ROOT, "references/extra_20/merc_b_11.jpg"), W, H, (0.285, 0.140, 0.695, 0.415))),
        ("3D CHEST V3 UPPER-CENTER MACRO (16 Gold Cups + Pillars + Cyan)", load_fit(os.path.join(OUT_DIR, "ch_01_upper_macro.png"), W, H)),
    ]
    for i, (lbl, im) in enumerate(tiles_macro):
        s1.paste(im, (i * W, bar))
        d1.rectangle([i * W, 0, (i + 1) * W, bar], fill=(24, 28, 38))
        d1.text((i * W + 14, 11), lbl, fill=(255, 228, 120))
    p_macro = os.path.join(OUT_DIR, "qa_chest_upper_macro_compare.png")
    s1.save(p_macro)
    print("SAVED:", p_macro)

    # 2) Full 6-Tile Chest v3 Compare Sheet (Front Ortho, 3/4 Oblique, Raking Detail vs Real Photos)
    W2, H2, bar2 = 640, 640, 36
    s2 = Image.new("RGB", (W2 * 3, (H2 + bar2) * 2), (16, 18, 24))
    d2 = ImageDraw.Draw(s2)
    grid = [
        ("REAL CHEST ORTHO (merc_b_11.jpg)",   load_fit(os.path.join(ROOT, "references/extra_20/merc_b_11.jpg"), W2, H2, (0.26, 0.12, 0.72, 0.58))),
        ("3D CHEST V3 FULL FRONT",             load_fit(os.path.join(OUT_DIR, "ch_02_full_front.png"), W2, H2)),
        ("3D CHEST V3 UPPER-CENTER MACRO",     load_fit(os.path.join(OUT_DIR, "ch_01_upper_macro.png"), W2, H2)),
        ("REAL CHEST 3/4 (merc_c_01.jpg)",     load_fit(os.path.join(ROOT, "references/extra_20/merc_c_01.jpg"), W2, H2, (0.04, 0.25, 0.66, 0.94))),
        ("3D CHEST V3 OBLIQUE 3/4",            load_fit(os.path.join(OUT_DIR, "ch_03_oblique_34.png"), W2, H2)),
        ("3D CHEST V3 RAKING DETAIL",          load_fit(os.path.join(OUT_DIR, "ch_04_raking_detail.png"), W2, H2)),
    ]
    for idx, (lbl, im) in enumerate(grid):
        r, c = divmod(idx, 3)
        x0, y0 = c * W2, r * (H2 + bar2)
        s2.paste(im, (x0, y0 + bar2))
        d2.rectangle([x0, y0, x0 + W2, y0 + bar2], fill=(24, 28, 38))
        d2.text((x0 + 14, y0 + 10), lbl, fill=(240, 246, 255))
    p_full = os.path.join(OUT_DIR, "qa_chest_v3_compare.png")
    s2.save(p_full)
    # Also update canonical neural_qa sheet so existing links stay fresh
    s2.save(os.path.join(ROOT, "renders", "neural_qa", "hybrid_chest_compare.png"))
    print("SAVED:", p_full)


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch_sheet()
    else:
        render_blender()
