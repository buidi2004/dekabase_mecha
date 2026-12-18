"""Fast 6-panel Cycles GPU QA Contact Sheet for DekaMaster Pass 11.0 (Master License + Film Clips)."""
import os
import math
import json
import bpy
from mathutils import Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender/dekamaster.blend")
OUT_DIR = os.path.join(ROOT, "renders/dekamaster/pass11_qa")
SHEET_OUT = os.path.join(ROOT, "renders/dekamaster/qa_pass11_film_clips.png")


def setup_scene():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    prefs = bpy.context.preferences.addons['cycles'].preferences
    prefs.refresh_devices()
    use_gpu = False
    for btype in ('OPTIX', 'CUDA'):
        try:
            prefs.compute_device_type = btype
            prefs.refresh_devices()
            for d in prefs.devices:
                if d.type == btype:
                    d.use = True
                    use_gpu = True
            if use_gpu:
                break
        except Exception:
            pass
    scene.cycles.device = 'GPU' if use_gpu else 'CPU'
    scene.cycles.samples = 28
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 540
    scene.render.resolution_y = 540
    scene.render.image_settings.file_format = 'PNG'
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.exposure = 0.25

    # Studio backdrop & 3-point lighting
    if not scene.world:
        scene.world = bpy.data.worlds.new("QAWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.04, 0.055, 0.085, 1.0)
        bg.inputs[1].default_value = 0.65

    for name, loc, rot, energy, size, col in [
        ("QA_Key", (2.4, -3.2, 2.8), (math.radians(52), 0, math.radians(36)), 180.0, 2.2, (1.0, 0.98, 0.95)),
        ("QA_Fill", (-2.6, -2.0, 1.9), (math.radians(68), 0, math.radians(-50)), 75.0, 2.6, (0.72, 0.86, 1.0)),
        ("QA_Rim", (0.2, 3.0, 2.6), (math.radians(125), 0, 0), 160.0, 1.8, (0.65, 0.85, 1.0)),
    ]:
        ldata = bpy.data.lights.new(name, type='AREA')
        ldata.energy = energy
        ldata.size = size
        ldata.color = col
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = loc
        lobj.rotation_euler = rot
        scene.collection.objects.link(lobj)

    cam_data = bpy.data.cameras.new("QACam")
    cam_obj = bpy.data.objects.new("QACam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    return scene, cam_obj


def activate_clip(arm, clip_name, frame):
    ad = arm.animation_data
    ad.action = None
    for tr in ad.nla_tracks:
        tr.mute = True
    found = False
    for tr in ad.nla_tracks:
        if tr.name == clip_name or (tr.strips and tr.strips[0].action and tr.strips[0].action.name == clip_name):
            tr.mute = False
            found = True
            break
    if not found:
        act = bpy.data.actions.get(clip_name)
        if act:
            ad.action = act
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()


def aim_camera(cam, eye, target, lens=52.0):
    cam.location = Vector(eye)
    direction = Vector(target) - Vector(eye)
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    cam.data.lens = lens


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    scene, cam = setup_scene()
    arm = bpy.data.objects["ARM_DekaMaster"]

    shots = [
        ("01_2h_grip_closeup", "AN_DekaMaster_Sword_Draw", 48, "track_sword", None, 58.0, "1. 2H Sword Grip & Fingers Close-up"),
        ("02_emergency_henshin", "AN_DekaMaster_Emergency_Henshin", 36, (-0.55, -2.15, 1.42), (-0.04, -0.05, 1.22), 50.0, "2. Emergency Henshin (Master License)"),
        ("03_judgement_closeup", "AN_DekaMaster_Judgement_Time", 46, "track_license", None, 62.0, "3. Judgement Time! O/X License Screen"),
        ("04_vega_impulse", "AN_DekaMaster_Vega_Impulse", 40, (0.65, -2.55, 1.22), (0.04, -0.05, 0.96), 44.0, "4. Vega Impulse Cleave"),
        ("05_hyakunin_whirlwind", "AN_DekaMaster_HyakuNin_Whirlwind", 10, (-0.35, -3.10, 1.48), (-0.18, 0.0, 1.02), 40.0, "5. Hyaku-nin Giri 360 Whirlwind"),
        ("06_sword_guard_parry", "AN_DekaMaster_Sword_Guard_Parry", 16, (0.78, -2.65, 1.28), (0.0, -0.05, 1.06), 44.0, "6. Sword Guard & Laser Deflect"),
    ]

    tiles = []
    for fname, clip, fr, eye, tgt, lens, label in shots:
        activate_clip(arm, clip, fr)
        if eye == "track_sword":
            sw_p = (arm.matrix_world @ arm.pose.bones["weapon_sword"].matrix).to_translation()
            aim_camera(cam, sw_p + Vector((0.36, -0.78, 0.14)), sw_p + Vector((-0.02, 0.0, 0.08)), lens)
        elif eye == "track_license":
            lc_p = (arm.matrix_world @ arm.pose.bones["weapon_license"].matrix).to_translation()
            aim_camera(cam, lc_p + Vector((0.10, -0.58, 0.08)), lc_p + Vector((-0.04, 0.04, 0.05)), lens)
        else:
            aim_camera(cam, eye, tgt, lens)
        out_p = os.path.join(OUT_DIR, f"{fname}.png")
        scene.render.filepath = out_p
        bpy.ops.render.render(write_still=True)
        tiles.append((out_p, label))

    with open(os.path.join(OUT_DIR, "manifest.json"), "w") as f:
        json.dump(tiles, f)
    print(f"PASS11_QA_TILES_SAVED -> {OUT_DIR}")


if __name__ == "__main__":
    main()
