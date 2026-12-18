#!/usr/bin/env python3
"""Render 4-angle macro Cycles CUDA comparison of Hybrid 2K PBR + Soft-Filleted Arms vs real Bandai photos."""

import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
OUT_DIR = os.path.join(ROOT, "renders", "neural_qa")
COMPARE_OUT = os.path.join(OUT_DIR, "hybrid_arms_compare.png")


def render_blender():
    import bpy, subprocess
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
        # 1. Full Left Arm Hero 3/4 from top shoulder dome to 5 fingertips matching merc_c_01.jpg!
        ("arm_34_full",   Vector((58.0, -72.0, 62.0)), Vector((21.5, -6.0, 60.0))),
        # 2. Left Shoulder Macro (Tall pure-white dome + Candy-Ruby prism + Wide Bold Italic 2K SPD + compact hinge!)
        ("arm_sh_macro",  Vector((35.0, -36.0, 77.5)), Vector((18.5, -1.0, 75.0))),
        # 3. FULL Left Outer Side Profile from shoulder dome peak to all 5 fingertips matching merc_d_02.jpg!
        ("arm_side",      Vector((114.0, -6.0, 60.0)), Vector((21.0, -6.0, 60.0))),
        # 4. Left Wrist Drum + 45° Raised Ruby Bar + 5-Finger Missiles (pulled back cleanly so full ruby bar + full thumb fit!) + Inner Palm Check
        ("arm_hand_34",   Vector((56.0, -48.0, 50.0)), Vector((24.5, -11.0, 48.0))),
        ("arm_palm_in",   Vector(( 4.0, -42.0, 44.0)), Vector((23.5, -13.5, 46.5))),
    ]
    for name, loc, tgt in views:
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_DIR, f"{name}.png")
        try:
            bpy.ops.render.render(write_still=True)
        except RuntimeError as e:
            if "CUDA" in str(e) or "memory" in str(e).lower():
                print("CUDA_OOM_FALLBACK_TO_CPU_OIDN:", e)
                scene.cycles.device = "CPU"
                scene.cycles.samples = 28
                scene.cycles.denoiser = "OPENIMAGEDENOISE"
                bpy.ops.render.render(write_still=True)
            else:
                raise
        print(f"RENDERED: {scene.render.filepath}")


def stitch_compare():
    from PIL import Image, ImageDraw

    def crop_ref(rel, box):
        im = Image.open(os.path.join(ROOT, rel)).convert("RGB")
        w, h = im.size
        c = im.crop((int(box[0]*w), int(box[1]*h), int(box[2]*w), int(box[3]*h)))
        # Proportionally fit (upscale or downscale) into 640x640 cleanly
        scale = min(640.0 / max(c.width, 1), 640.0 / max(c.height, 1))
        nw, nh = max(1, int(round(c.width * scale))), max(1, int(round(c.height * scale)))
        c = c.resize((nw, nh), Image.Resampling.LANCZOS)
        out = Image.new("RGB", (640, 640), (240, 242, 246))
        out.paste(c, ((640 - nw)//2, (640 - nh)//2))
        return out

    grid = [
        ("REAL ARM 3/4 (merc_c_01.jpg)",       crop_ref("references/extra_20/merc_c_01.jpg", (0.50, 0.18, 1.00, 1.00))),
        ("3D HYBRID ARM 3/4 (Full + 2K PBR)",  Image.open(os.path.join(OUT_DIR, "arm_34_full.png")).convert("RGB")),
        ("3D SHOULDER MACRO (White Dome+SPD)", Image.open(os.path.join(OUT_DIR, "arm_sh_macro.png")).convert("RGB")),
        ("REAL SIDE PROFILE (merc_d_02.jpg)",  crop_ref("references/extra_20/merc_d_02.jpg", (0.34, 0.10, 0.68, 0.76))),
        ("3D HYBRID FULL OUTER SIDE",          Image.open(os.path.join(OUT_DIR, "arm_side.png")).convert("RGB")),
        ("3D WRIST 45° RUBY BAR + 5 FINGERS",  Image.open(os.path.join(OUT_DIR, "arm_hand_34.png")).convert("RGB")),
        ("REAL PALM/BORES (omo_097.jpg)",      crop_ref("references/omo_097.jpg", (0.00, 0.12, 0.24, 0.34))),
        ("3D INNER PALM EMITTER + RIBS",       Image.open(os.path.join(OUT_DIR, "arm_palm_in.png")).convert("RGB")),
    ]
    W, H, bar = 640, 640, 36
    sheet = Image.new("RGB", (W * 4, (H + bar) * 2), (18, 20, 26))
    draw = ImageDraw.Draw(sheet)
    for idx, (lbl, im) in enumerate(grid):
        if im.size != (W, H):
            im = im.resize((W, H), Image.Resampling.LANCZOS)
        r, c = divmod(idx, 4)
        x0, y0 = c * W, r * (H + bar)
        sheet.paste(im, (x0, y0 + bar))
        draw.rectangle([x0, y0, x0 + W, y0 + bar], fill=(24, 28, 38))
        draw.text((x0 + 14, y0 + 10), lbl, fill=(240, 246, 255))
    sheet.save(COMPARE_OUT)
    print(f"SAVED_ARMS_COMPARE: {COMPARE_OUT}")


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch_compare()
    else:
        render_blender()
