#!/usr/bin/env python3
"""Step 3 (Pass 3 VFX): Calibrated 1:1 metric (88.5m) multi-angle reference workspace,
Cycles GPU (GTX 1650) + AgX Punchy (exposure=0.0) + Glossy-Only Studio Reflection World
(dark midnight-navy camera backdrop + bright studio softbox reflection rays for chrome/gold/glass/black lacquer).
"""

import math
import os
import bpy
from mathutils import Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
REF_DIR = os.path.join(ROOT, "references")
BLEND_OUT = os.path.join(ROOT, "blender", "dekabase_master.blend")
os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)


def clear_scene():
    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        try:
            bpy.ops.object.mode_set(mode="OBJECT")
        except Exception:
            pass
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    for datablocks in (
        bpy.data.meshes,
        bpy.data.armatures,
        bpy.data.materials,
        bpy.data.cameras,
        bpy.data.lights,
        bpy.data.actions,
        bpy.data.curves,
        bpy.data.images,
        bpy.data.worlds,
    ):
        for db in list(datablocks):
            try:
                datablocks.remove(db, do_unlink=True)
            except Exception:
                pass

    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"
    scene.render.fps = 30

    scene.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "CUDA"
        prefs.get_devices()
        for dev in prefs.devices:
            dev.use = (dev.type == "CUDA")
        scene.cycles.device = "GPU"
    except Exception as e:
        print("GPU fallback:", e)
        scene.cycles.device = "CPU"

    scene.cycles.samples = 48
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.018
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 8

    scene.view_settings.view_transform = "AgX"
    for look_name in ("AgX - Punchy", "AgX - Medium High Contrast", "None"):
        try:
            scene.view_settings.look = look_name
            break
        except Exception:
            continue
    scene.view_settings.exposure = 0.0

    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                for space in area.spaces:
                    if space.type == "VIEW_3D":
                        space.clip_start = 0.2
                        space.clip_end = 4000.0
                        space.shading.type = "MATERIAL"


def get_or_create_collection(name: str, parent=None):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(col)
    return col


def link_to_col(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def setup_world_and_lighting(col_studio):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("DekaBase_FilmWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputWorld")
    out.location = (640, 0)
    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    mix_sh.location = (420, 0)
    lp = nt.nodes.new("ShaderNodeLightPath")
    lp.location = (120, 260)

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-680, 0)
    sep_xyz = nt.nodes.new("ShaderNodeSeparateXYZ")
    sep_xyz.location = (-460, 0)
    nt.links.new(tex_coord.outputs["Generated"], sep_xyz.inputs["Vector"])

    # 1) Camera Ray Background: Dramatic dark midnight-navy studio gradient
    bg_cam = nt.nodes.new("ShaderNodeBackground")
    bg_cam.location = (120, 60)
    ramp_cam = nt.nodes.new("ShaderNodeValToRGB")
    ramp_cam.location = (-200, 120)
    ramp_cam.color_ramp.elements[0].position = 0.0
    ramp_cam.color_ramp.elements[0].color = (0.012, 0.018, 0.034, 1.0)
    ramp_cam.color_ramp.elements[1].position = 0.55
    ramp_cam.color_ramp.elements[1].color = (0.032, 0.052, 0.095, 1.0)
    el_c2 = ramp_cam.color_ramp.elements.new(0.92)
    el_c2.color = (0.075, 0.115, 0.190, 1.0)
    bg_cam.inputs["Strength"].default_value = 0.85
    nt.links.new(sep_xyz.outputs["Z"], ramp_cam.inputs["Fac"])
    nt.links.new(ramp_cam.outputs["Color"], bg_cam.inputs["Color"])

    # 2) Reflection / Illumination World: Cool dark horizon (zero ortho front washout!) +
    #    elevated overhead architectural softbox bands so chrome, 24K gold, black lacquer, and sapphire glass gleam!
    bg_ref = nt.nodes.new("ShaderNodeBackground")
    bg_ref.location = (120, -140)
    ramp_ref = nt.nodes.new("ShaderNodeValToRGB")
    ramp_ref.location = (-200, -160)
    ramp_ref.color_ramp.elements[0].position = 0.0
    ramp_ref.color_ramp.elements[0].color = (0.08, 0.11, 0.18, 1.0)  # Deep cool floor bounce
    ramp_ref.color_ramp.elements[1].position = 0.58
    ramp_ref.color_ramp.elements[1].color = (0.14, 0.18, 0.26, 1.0)  # Dark cool horizon (zero ortho glare!)
    e_band1 = ramp_ref.color_ramp.elements.new(0.73)
    e_band1.color = (1.00, 0.95, 0.84, 1.0)  # Warm elevated studio strip for gold & chrome!
    e_band2 = ramp_ref.color_ramp.elements.new(0.82)
    e_band2.color = (0.28, 0.42, 0.68, 1.0)  # Sapphire sky band for blue glass!
    e_band3 = ramp_ref.color_ramp.elements.new(0.92)
    e_band3.color = (0.94, 0.97, 1.00, 1.0)  # Overhead studio zenith softbox!
    bg_ref.inputs["Strength"].default_value = 0.95
    nt.links.new(sep_xyz.outputs["Z"], ramp_ref.inputs["Fac"])
    nt.links.new(ramp_ref.outputs["Color"], bg_ref.inputs["Color"])

    nt.links.new(lp.outputs["Is Camera Ray"], mix_sh.inputs["Fac"])
    nt.links.new(bg_ref.outputs["Background"], mix_sh.inputs[1])
    nt.links.new(bg_cam.outputs["Background"], mix_sh.inputs[2])
    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])

    def add_area_light(name, loc, target, energy, size_x, size_y, color):
        ldata = bpy.data.lights.new(name, type="AREA")
        ldata.energy = energy
        ldata.shape = "RECTANGLE"
        ldata.size = size_x
        ldata.size_y = size_y
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = loc
        direction = Vector(target) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        link_to_col(lobj, col_studio)
        return lobj

    # 6-point Tokusatsu Hero Miniature Stage Rig (crisp white armor, gleaming gold, zero blown highlights!)
    add_area_light("Light_Key_Hero",     (70.0,  -102.0,  94.0), (0, 0, 46), 4.6e5, 52.0, 52.0, (1.00, 0.97, 0.92))
    add_area_light("Light_Fill_Cool",    (-84.0,  -78.0,  58.0), (0, 0, 44), 1.6e5, 68.0, 58.0, (0.76, 0.88, 1.00))
    add_area_light("Light_Front_Low",    (-36.0, -118.0,  22.0), (0, 0, 32), 0.9e5, 72.0, 34.0, (0.90, 0.94, 1.00))
    add_area_light("Light_Rim_BackL",    (-64.0,   84.0,  82.0), (0, 0, 50), 3.4e5, 44.0, 64.0, (0.70, 0.86, 1.00))
    add_area_light("Light_Rim_BackR",    (64.0,    84.0,  72.0), (0, 0, 48), 2.8e5, 42.0, 58.0, (1.00, 0.90, 0.80))
    add_area_light("Light_Top_Zenith",   (0.0,    -18.0, 148.0), (0, 0, 44), 1.4e5, 58.0, 58.0, (0.95, 0.98, 1.00))

    # Ground hangar deck cyclorama (hidden from GLB export)
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=145.0, depth=0.4, location=(0.0, 0.0, -0.2))
    floor = bpy.context.active_object
    floor.name = "Studio_Hangar_Floor"
    mat_f = bpy.data.materials.new("Mat_Studio_Floor")
    mat_f.use_nodes = True
    bsdf = mat_f.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.045, 0.055, 0.072, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.22
    bsdf.inputs["Roughness"].default_value = 0.28
    floor.data.materials.append(mat_f)
    link_to_col(floor, col_studio)


def setup_reference_planes(col_refs):
    specs = [
        ("Ref_TV_Front", "ref_suit_front.png", (0.0, 46.0, 44.25), (math.radians(90), 0.0, 0.0), 88.5),
        ("Ref_TV_SideL", "ref_suit_side_l.png", (-52.0, 0.0, 44.25), (math.radians(90), 0.0, math.radians(90)), 88.5),
        ("Ref_TV_Back",  "ref_suit_back.png", (0.0, -48.0, 44.25), (math.radians(90), 0.0, math.radians(180)), 88.5),
        ("Ref_Board_HeadMacro", "omo_118.jpg", (76.0, 26.0, 48.0), (math.radians(90), 0.0, 0.0), 74.0),
        ("Ref_Board_TV_Close",  "tv_02_delta_base_crawler.jpg", (-82.0, 26.0, 44.25), (math.radians(90), 0.0, 0.0), 80.0),
    ]
    for name, fname, loc, rot, size in specs:
        p = os.path.join(REF_DIR, fname)
        if not os.path.exists(p):
            continue
        emp = bpy.data.objects.new(name, None)
        emp.empty_display_type = "IMAGE"
        emp.empty_display_size = size
        emp.location = loc
        emp.rotation_euler = rot
        emp.use_empty_image_alpha = True
        emp.color = (1.0, 1.0, 1.0, 0.55)
        emp.hide_render = True
        emp.data = bpy.data.images.load(p, check_existing=True)
        link_to_col(emp, col_refs)


def setup_cameras(col_studio):
    def add_cam(name, loc, target, lens=50.0, ortho_scale=None):
        cdata = bpy.data.cameras.new(name)
        cdata.clip_start = 0.2
        cdata.clip_end = 4000.0
        if ortho_scale is not None:
            cdata.type = "ORTHO"
            cdata.ortho_scale = ortho_scale
        else:
            cdata.type = "PERSP"
            cdata.lens = lens
        cobj = bpy.data.objects.new(name, cdata)
        cobj.location = loc
        direction = Vector(target) - Vector(loc)
        cobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        link_to_col(cobj, col_studio)
        return cobj

    c_hero = add_cam("Cam_Hero34",      (74.0, -124.0, 49.0), (0.0, 0.0, 44.5), lens=48.0)
    add_cam("Cam_LowAngleFilm",         (52.0, -110.0, 14.0), (0.0, 0.0, 48.0), lens=34.0)
    add_cam("Cam_Front",                (0.0,  -150.0, 44.5), (0.0, 0.0, 44.5), ortho_scale=102.0)
    add_cam("Cam_Back",                 (0.0,   150.0, 44.5), (0.0, 0.0, 44.5), ortho_scale=102.0)
    add_cam("Cam_Left",                 (-150.0,  0.0, 44.5), (0.0, 0.0, 44.5), ortho_scale=102.0)
    add_cam("Cam_Right",                (150.0,   0.0, 44.5), (0.0, 0.0, 44.5), ortho_scale=102.0)
    add_cam("Cam_HeadCloseup",          (11.0,  -36.0, 84.5), (0.0, -2.5, 82.8), lens=68.0)
    add_cam("Cam_ChestCloseup",         (22.0,  -56.0, 62.0), (0.0, -2.0, 60.0), lens=55.0)
    bpy.context.scene.camera = c_hero


def main():
    clear_scene()
    col_refs = get_or_create_collection("00_References")
    get_or_create_collection("01_Armature")
    col_robo = get_or_create_collection("02_DekaBase_Robo")
    for sub in ("Head", "Torso_Chest", "Back_Anubian", "Shoulders_Arms", "Pelvis_Thighs", "Legs_Knees_Feet", "Crawler_Treads_Cannons"):
        get_or_create_collection(sub, parent=col_robo)
    get_or_create_collection("03_Weapon_Markers")
    col_studio = get_or_create_collection("04_Studio_Cameras_Lights")

    setup_world_and_lighting(col_studio)
    setup_reference_planes(col_refs)
    setup_cameras(col_studio)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"WORKSPACE_READY: {BLEND_OUT} | objects={len(bpy.data.objects)}")


if __name__ == "__main__":
    main()
