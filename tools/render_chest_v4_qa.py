#!/usr/bin/env python3
"""Stage 4 — Cycles Visual QA & Spatial Oracle Renderer for Chest v4 + Sculpted Volcanic Buster Cannon."""

import math
import os
import subprocess
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
PROXY = os.path.join(ROOT, "work", "proxy_user_chest_new.glb")
OUT_DIR = os.path.join(ROOT, "renders", "chest_v4_qa")
WORK_DIR = os.path.join(ROOT, "work")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(WORK_DIR, exist_ok=True)


def render_blender():
    import bpy
    from mathutils import Euler, Vector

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
        scene.cycles.samples = 32
    else:
        cp.compute_device_type = "NONE"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 16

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

    arm = bpy.data.objects["Armature_DekaBase"]

    def set_pose_action(act_name, frame):
        if arm.animation_data:
            for trk in arm.animation_data.nla_tracks:
                trk.mute = True
            arm.animation_data.action = bpy.data.actions.get(act_name)
        scene.frame_set(frame)
        bpy.context.view_layer.update()

    def render_view(name, loc, tgt, lens_mm, rx=640, ry=640):
        scene.render.resolution_x = rx
        scene.render.resolution_y = ry
        cam.data.lens = lens_mm
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_DIR, f"{name}.png")
        try:
            bpy.ops.render.render(write_still=True)
        except RuntimeError:
            scene.cycles.device = "CPU"
            scene.cycles.samples = 16
            bpy.ops.render.render(write_still=True)
        print("RENDERED:", scene.render.filepath)

    oracle_only = "--oracle-only" in sys.argv
    if not oracle_only:
        # 1. Closed-Chest Hero Views (Pose_Robo rest stance)
        set_pose_action("Pose_Robo", 1)
        render_view("v4_01_full_front",   Vector(( 0.0, -148.0, 44.5)), Vector((0.0, 0.0, 44.5)), 50.0, 640, 640)
        render_view("v4_02_side_90",      Vector((142.0,  -4.0, 46.0)), Vector((0.0, -4.0, 46.0)), 50.0, 640, 640)
        render_view("v4_03_chest_front",  Vector(( 0.0,  -88.0, 63.0)), Vector((0.0, -15.5, 63.0)), 68.0, 640, 640)
        render_view("v4_04_chest_34",     Vector((42.0,  -72.0, 68.0)), Vector((0.0, -14.5, 63.5)), 68.0, 640, 640)
        render_view("v4_05_upper_macro",  Vector(( 0.0,  -62.0, 72.2)), Vector((0.0, -16.5, 72.2)), 82.0, 768, 512)

        # 2. Open-Chest Volcanic Buster Views (`AN_DekaBase_VolcanicBuster` frame 38: ±102° doors + sculpted 8-vane cannon!)
        set_pose_action("AN_DekaBase_VolcanicBuster", 38)
        render_view("v4_06_volc_front",   Vector(( 0.0,  -92.0, 64.5)), Vector((0.0, -16.0, 64.5)), 60.0, 640, 640)
        render_view("v4_07_volc_34",      Vector((54.0,  -78.0, 71.0)), Vector((0.0, -16.5, 65.5)), 62.0, 640, 640)

    # 3. Transparent Ortho Chest Silhouette for Stage 4 `spatial_qa_oracle.py`!
    set_pose_action("Pose_Robo", 1)
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.samples = 16
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 38.0
    for cn in ["Head", "Back_Anubian", "Shoulders_Arms", "Pelvis_Thighs", "Legs_Knees_Feet", "Crawler_Treads_Cannons"]:
        c = bpy.data.collections.get(cn)
        if c:
            for o in c.objects:
                o.hide_render = True
    if not oracle_only:
        cam.location = Vector((0.0, -80.0, 63.0))
        cam.rotation_euler = (Vector((0.0, -14.0, 63.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(WORK_DIR, "ren_ortho_chest_v4.png")
        bpy.ops.render.render(write_still=True)

    # 4. Properly aligned User Proxy Front Chest Ortho (bakes matrix_world + +90° Z directly into bmesh -> immune to QUATERNION mode!)
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            o.hide_render = True
    bpy.ops.import_scene.gltf(filepath=PROXY)
    p_obj = [o for o in bpy.data.objects if o.type == "MESH" and not o.hide_render][0]
    bpy.context.view_layer.update()
    mw = p_obj.matrix_world.copy()
    p_obj.parent = None
    p_obj.rotation_mode = "XYZ"
    p_obj.location = (0.0, 0.0, 0.0)
    p_obj.rotation_euler = (0.0, 0.0, 0.0)
    p_obj.scale = (1.0, 1.0, 1.0)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(p_obj.data)
    # Bake world transform + exact +90° World Z rotation so Front (-X in 3_NEG_X) faces -Y toward Ortho camera!
    for v in bm.verts:
        w = mw @ v.co
        v.co = Vector((-w.y, w.x, w.z))
    zs = [v.co.z for v in bm.verts]
    z_base = min(zs) + 0.055 * (max(zs) - min(zs))
    sc = 89.66 / max(max(zs) - z_base, 1e-6)
    xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]
    cx = (min(xs) + max(xs)) * 0.5
    cy = (min(ys) + max(ys)) * 0.5
    for v in bm.verts:
        v.co.x = (v.co.x - cx) * sc
        v.co.y = (v.co.y - cy) * sc
        v.co.z = (v.co.z - z_base) * sc
    # Re-center chest facade X offset (proxy had slight -0.028 lateral shift -> ~2.5m) on the isolated chest band!
    chest_xs = [v.co.x for v in bm.verts if 48.0 <= v.co.z <= 76.0 and v.co.y < -15.0]
    if chest_xs:
        ch_cx = (min(chest_xs) + max(chest_xs)) * 0.5
        for v in bm.verts:
            v.co.x -= ch_cx
    # Isolate pure front chest volume (|X| <= 14.3m, Z in [45.0..79.5m], front half Y < +5.0m) for apple-to-apple Chest-vs-Chest Oracle!
    del_verts = [v for v in bm.verts if abs(v.co.x) > 14.3 or v.co.z < 45.0 or v.co.z > 79.5 or v.co.y > 5.0]
    if del_verts:
        bmesh.ops.delete(bm, geom=del_verts, context="VERTS")
    bm.to_mesh(p_obj.data)
    bm.free()
    p_obj.data.update()
    # Apply crisp studio clay material to proxy so Canny edges read cleanly
    mat_p = bpy.data.materials.new("ProxyOracleClay")
    mat_p.use_nodes = True
    bsdf_p = next((n for n in mat_p.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_p:
        bsdf_p.inputs["Base Color"].default_value = (0.72, 0.75, 0.80, 1.0)
        bsdf_p.inputs["Roughness"].default_value = 0.45
    p_obj.data.materials.clear()
    p_obj.data.materials.append(mat_p)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    p_obj.select_set(True)
    bpy.context.view_layer.objects.active = p_obj
    bpy.ops.export_scene.gltf(filepath=os.path.join(WORK_DIR, "proxy_user_chest_aligned.glb"), use_selection=True, export_format="GLB")
    cam.data.ortho_scale = 38.0
    cam.location = Vector((0.0, -90.0, 62.5))
    cam.rotation_euler = (Vector((0.0, 0.0, 62.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(WORK_DIR, "ref_proxy_chest_ortho.png")
    bpy.ops.render.render(write_still=True)
    print("CHEST_V4_ORACLE_ALIGNED_OK")


def stitch_sheets():
    from PIL import Image, ImageDraw, ImageFont

    def load_fit(path, tw, th, crop_box=None):
        im = Image.open(path).convert("RGB")
        if crop_box:
            w, h = im.size
            im = im.crop((int(crop_box[0] * w), int(crop_box[1] * h), int(crop_box[2] * w), int(crop_box[3] * h)))
        scale = min(tw / max(im.width, 1), th / max(im.height, 1))
        nw, nh = max(1, int(round(im.width * scale))), max(1, int(round(im.height * scale)))
        im = im.resize((nw, nh), Image.Resampling.LANCZOS)
        out = Image.new("RGB", (tw, th), (18, 22, 30))
        out.paste(im, ((tw - nw) // 2, (th - nh) // 2))
        return out

    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 15)
    except Exception:
        font = ImageFont.load_default()

    # Sheet 1: 2x3 Full Proportions + Side Protrusion + Chest v4 Detail vs User GLB & Bandai DX
    W, H, HDR = 640, 640, 34
    s1 = Image.new("RGB", (W * 3, (H + HDR) * 2), (12, 16, 24))
    d1 = ImageDraw.Draw(s1)
    grid1 = [
        ("1. USER NEW GLB FRONT (36.5% H Chest)",        load_fit(os.path.join(WORK_DIR, "forensic_new_glb/3_NEG_X.png"), W, H)),
        ("2. CHEST v4 FULL FRONT (36.0% H, H=32.3m!)",   load_fit(os.path.join(OUT_DIR, "v4_01_full_front.png"), W, H)),
        ("3. CHEST v4 SIDE 90° (Chest +2.4m AHEAD Knees!)", load_fit(os.path.join(OUT_DIR, "v4_02_side_90.png"), W, H)),
        ("4. REAL BANDAI DX CHEST (merc_b_11.jpg)",      load_fit(os.path.join(ROOT, "references/extra_20/merc_b_11.jpg"), W, H, (0.26, 0.12, 0.72, 0.58))),
        ("5. CHEST v4 FRONT CLOSE-UP (16 Gold Cups)",    load_fit(os.path.join(OUT_DIR, "v4_03_chest_front.png"), W, H)),
        ("6. CHEST v4 OBLIQUE 3/4 (Solid Prow Shroud)",  load_fit(os.path.join(OUT_DIR, "v4_04_chest_34.png"), W, H)),
    ]
    for idx, (lbl, im) in enumerate(grid1):
        r, c = divmod(idx, 3)
        x0, y0 = c * W, r * (H + HDR)
        d1.rectangle([x0, y0, x0 + W, y0 + HDR], fill=(16, 28, 48))
        d1.text((x0 + 12, y0 + 8), lbl, fill=(96, 236, 255), font=font)
        s1.paste(im, (x0, y0 + HDR))
    p1 = os.path.join(OUT_DIR, "qa_chest_v4_compare.png")
    s1.save(p1)
    print("SAVED:", p1)

    # Sheet 2: Open-Chest Sculpted Volcanic Cannon (Front + 3/4) + Upper Macro
    s2 = Image.new("RGB", (W * 3, H + HDR), (12, 16, 24))
    d2 = ImageDraw.Draw(s2)
    grid2 = [
        ("1. VOLCANIC OPEN FRONT (±108° Wings + 8-Vane Cannon)", load_fit(os.path.join(OUT_DIR, "v4_06_volc_front.png"), W, H)),
        ("2. VOLCANIC OPEN 3/4 (Zero Clipping Slab!)",           load_fit(os.path.join(OUT_DIR, "v4_07_volc_34.png"), W, H)),
        ("3. UPPER-CENTER MACRO (Canopy + Louvers + 16 Cups)",   load_fit(os.path.join(OUT_DIR, "v4_05_upper_macro.png"), W, H)),
    ]
    for idx, (lbl, im) in enumerate(grid2):
        x0 = idx * W
        d2.rectangle([x0, 0, x0 + W, HDR], fill=(16, 28, 48))
        d2.text((x0 + 12, 8), lbl, fill=(255, 224, 108), font=font)
        s2.paste(im, (x0, HDR))
    p2 = os.path.join(OUT_DIR, "qa_volcanic_open_v4.png")
    s2.save(p2)
    print("SAVED:", p2)


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch_sheets()
    else:
        render_blender()
