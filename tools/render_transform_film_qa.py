#!/usr/bin/env python3
"""Render 6-Beat Cycles GPU Transformation Audit Sheet for `blender/dekabase_transform.blend`.

Verifies EVERY canonical Toei film transformation beat visually in Blender Cycles:
  1) HQ Start (AN_Film_HQ_To_Crawler f1 — 68m Pass 7 HQ)
  2) HQ -> Crawler Diagonal Strut Descent (AN_Film_HQ_To_Crawler f88 — `crwl_macro_10..12`)
  3) Crawler Complete + 4x4 Emerald Turrets (AN_Film_HQ_To_Crawler f180 — `crwl_012`)
  4) Crawler -> Robo Forearm + Red Siren Wheel +135° Swing (AN_Film_Crawler_To_Robo f30 — `uvfa_007..008`)
  5) Crawler -> Robo 90° Stand-Up + 180° Butterfly Chest (AN_Film_Crawler_To_Robo f108 — `uvfa_019`)
  6) Standing Robo + 180° Dog-Head + Crimson Ruby Visor (AN_Film_Crawler_To_Robo f210 — `uvfa_025..030`)

Run headlessly:
    ~/.local/bin/blender --background /home/buidi/Documents/dekabase_mecha/blender/dekabase_transform.blend --python /home/buidi/Documents/dekabase_mecha/tools/render_transform_film_qa.py
"""
import math
import os
import bpy
from mathutils import Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "renders", "transform_qa")
os.makedirs(OUT_DIR, exist_ok=True)


def setup_studio():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons.get("cycles")
    if prefs:
        prefs.preferences.compute_device_type = "CUDA"
        prefs.preferences.get_devices()
        for d in prefs.preferences.devices:
            d.use = True
        sc.cycles.device = "GPU"
    sc.cycles.samples = 28
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 960
    sc.render.resolution_y = 640
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = -0.05

    # Clean sky world
    w = sc.world or bpy.data.worlds.new("QA_World")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.34, 0.50, 0.72, 1.0)
    bg.inputs["Strength"].default_value = 0.85
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Clean studio tarmac ground at Z = -0.02m
    bpy.ops.mesh.primitive_plane_add(size=420.0, location=(0.0, 0.0, -0.02))
    gnd = bpy.context.active_object
    gnd.name = "_QA_Ground"
    gm = bpy.data.materials.new("_QA_GroundMat")
    gm.use_nodes = True
    bsdf = next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.16, 0.18, 0.21, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    gnd.data.materials.append(gm)

    # Clear existing lights & add crisp Tokusatsu 3-point outdoor sun + bounce
    for o in list(bpy.data.objects):
        if o.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o, do_unlink=True)

    def add_sun(name, rot_deg, energy, col=(1.0, 0.98, 0.94)):
        ld = bpy.data.lights.new(name, "SUN")
        ld.energy = energy
        ld.color = col
        ld.angle = math.radians(1.2)
        lo = bpy.data.objects.new(name, ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        sc.collection.objects.link(lo)

    add_sun("Key_Sun", (52.0, 0.0, 38.0), 3.6, (1.0, 0.97, 0.92))
    add_sun("Fill_Sun", (60.0, 0.0, -145.0), 1.8, (0.76, 0.88, 1.0))

    cd = bpy.data.cameras.new("QA_Cam")
    cd.clip_start = 0.5
    cd.clip_end = 1000.0
    co = bpy.data.objects.new("QA_Cam", cd)
    sc.collection.objects.link(co)
    sc.camera = co
    return co


def aim_cam(cam_obj, pos, target, lens=36.0):
    cam_obj.data.lens = lens
    cam_obj.location = Vector(pos)
    direction = Vector(target) - Vector(pos)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def main():
    arm = bpy.data.objects.get("Armature_DekaBase_Transform")
    assert arm is not None, "Missing Armature_DekaBase_Transform!"
    cam = setup_studio()

    shots = [
        # (filename, clip, frame, cam_pos, target, lens)
        ("01_hq_f1.png",             "AN_Film_HQ_To_Crawler",   1,   (-78.0, -90.0, 34.0), (0.0,   0.0, 34.0), 36.0),
        ("02_hq_descent_f88.png",    "AN_Film_HQ_To_Crawler",   88,  (-74.0, -86.0,  6.5), (0.0, -10.0, 22.0), 30.0),
        ("03_crawler_f180.png",      "AN_Film_HQ_To_Crawler",   180, (-86.0, -76.0, 26.0), (0.0,   0.0, 18.0), 36.0),
        ("04_forearm_swing_f30.png", "AN_Film_Crawler_To_Robo", 30,  ( 96.0,   6.0, 28.0), (4.0,   4.0, 24.0), 34.0),
        ("05_standup_mid_f108.png",  "AN_Film_Crawler_To_Robo", 108, ( 98.0,  86.0, 38.0), (0.0,   6.0, 42.0), 34.0),
        ("06_robo_final_f210.png",   "AN_Film_Crawler_To_Robo", 210, ( 62.0, 134.0, 44.0), (0.0,   2.0, 45.0), 34.0),
    ]

    for fn, clip, frame, cpos, ctgt, lens in shots:
        for t in arm.animation_data.nla_tracks:
            t.mute = (t.name != clip)
        bpy.context.scene.frame_set(frame)
        bpy.context.view_layer.update()
        aim_cam(cam, cpos, ctgt, lens)
        out_path = os.path.join(OUT_DIR, fn)
        bpy.context.scene.render.filepath = out_path
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED: {out_path}")


if __name__ == "__main__":
    main()
