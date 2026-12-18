#!/usr/bin/env python3
"""Part-by-part Cycles GPU Macro QA renderer for deep surgical sculpting against real photos.

Usage via blender_bridge.py:
    python3 tools/blender_bridge.py exec --code "import sys; sys.path.insert(0,'/home/buidi/Documents/dekabase_mecha/tools'); import blender_macro_qa as m; m.render_part('head')"
"""

import os
import bpy
from mathutils import Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "renders", "macro_qa")
os.makedirs(OUT_DIR, exist_ok=True)

PART_CAMERAS = {
    "head": [
        ("head_front", (0.0,  -28.0, 83.2), (0.0, -1.5, 83.2), 68.0),
        ("head_34",    (14.5, -24.5, 84.5), (0.0, -1.5, 83.0), 68.0),
        ("head_side",  (-28.0, -1.0, 83.2), (0.0, -1.0, 83.2), 68.0),
    ],
    "chest": [
        ("chest_front", (0.0,  -56.0, 63.5), (0.0, -8.0, 63.5), 55.0),
        ("chest_34",    (28.0, -48.0, 65.5), (0.0, -8.0, 63.0), 55.0),
        ("chest_side",  (-54.0, -4.0, 63.5), (0.0, -4.0, 63.5), 55.0),
    ],
    "arms": [
        ("arm_front",   (-24.0, -56.0, 59.0), (-23.0, -4.0, 59.0), 52.0),
        ("arm_side",    (-68.0,  -4.0, 59.0), (-22.0, -4.0, 59.0), 52.0),
        ("arm_34",      (-46.0, -42.0, 56.0), (-24.0, -5.0, 56.0), 52.0),
    ],
    "legs": [
        ("legs_front",  (0.0,   -76.0, 22.5), (0.0,  -2.0, 22.5), 50.0),
        ("legs_side",   (-74.0,   0.0, 20.5), (-14.0, 0.0, 20.5), 50.0),
        ("legs_back",   (0.0,    76.0, 22.5), (0.0,   2.0, 22.5), 50.0),
    ],
    "back": [
        ("back_rear",   (0.0,    66.0, 64.5), (0.0,   8.0, 64.5), 52.0),
        ("back_34",     (-38.0,  56.0, 67.0), (0.0,   8.0, 64.5), 52.0),
        ("back_side",   (-64.0,   8.0, 65.0), (0.0,   8.0, 65.0), 52.0),
    ],
}


def render_part(part_name: str, samples: int = 36, res: int = 640):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "GPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = res
    scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    col_studio = bpy.data.collections.get("04_Studio_Cameras_Lights") or scene.collection
    prev_cam = scene.camera

    cdata = bpy.data.cameras.get("Cam_Macro_Temp_Data") or bpy.data.cameras.new("Cam_Macro_Temp_Data")
    cdata.type = "PERSP"
    cdata.clip_start = 0.2
    cdata.clip_end = 4000.0
    cobj = bpy.data.objects.get("Cam_Macro_Temp") or bpy.data.objects.new("Cam_Macro_Temp", cdata)
    if cobj.name not in col_studio.objects:
        col_studio.objects.link(cobj)

    rendered = []
    for shot_name, loc, target, lens in PART_CAMERAS[part_name]:
        cdata.lens = lens
        cobj.location = loc
        cobj.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.camera = cobj
        out_p = os.path.join(OUT_DIR, f"{shot_name}.png")
        scene.render.filepath = out_p
        bpy.ops.render.render(write_still=True)
        rendered.append(out_p)
        print(f"MACRO_OK: {shot_name}.png")

    scene.camera = prev_cam
    return rendered
