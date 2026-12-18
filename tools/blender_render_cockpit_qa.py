#!/usr/bin/env python3
"""Pass 3 — Render 8 Overlay-Calibrated Cycles GPU (GTX 1650) QA views of the DekaBase Robo Cockpit
(Patrol Bright + True 99% Pitch-Black Lower-Half Battle Volcanic Buster ep16_49s Mode).

Run headlessly:
    blender --background blender/dekabase_cockpit.blend --python tools/blender_render_cockpit_qa.py
"""

import os
import bpy

ROOT = "/home/buidi/Documents/dekabase_mecha"
RENDER_DIR = os.path.join(ROOT, "renders", "cockpit")
os.makedirs(RENDER_DIR, exist_ok=True)


def setup_compositor_glare(scene):
    scene.use_nodes = True
    nt = scene.node_tree
    nt.nodes.clear()
    rl = nt.nodes.new("CompositorNodeRLayers")
    rl.location = (-220, 0)
    glare = nt.nodes.new("CompositorNodeGlare")
    glare.location = (120, 0)
    glare.glare_type = "FOG_GLOW"
    glare.quality = "HIGH"
    glare.threshold = 2.0
    glare.size = 6
    glare.mix = -0.80
    comp = nt.nodes.new("CompositorNodeComposite")
    comp.location = (440, 0)
    nt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    nt.links.new(glare.outputs["Image"], comp.inputs["Image"])


def set_lighting_mode(mode: str):
    """Switch cleanly between 'PATROL' (Ep.13 cool teal-slate) and 'BATTLE' (Ep.16 pitch-black)."""
    col_p = bpy.data.collections.get("08_Light_Patrol_Mode")
    col_b = bpy.data.collections.get("08_Light_Battle_Volcanic")

    is_battle = (mode == "BATTLE")
    if col_p:
        col_p.hide_viewport = is_battle
        col_p.hide_render = is_battle
    if col_b:
        col_b.hide_viewport = not is_battle
        col_b.hide_render = not is_battle

    def set_em(mat_name, strength, tint=None):
        mat = bpy.data.materials.get(mat_name)
        if mat and mat.use_nodes:
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            if bsdf and "Emission Strength" in bsdf.inputs:
                inp = bsdf.inputs["Emission Strength"]
                if inp.is_linked:
                    src = inp.links[0].from_node
                    if src.type == "MATH":
                        src.inputs[1].default_value = strength
                else:
                    inp.default_value = strength
            if tint is not None:
                for node in mat.node_tree.nodes:
                    if node.type == "MIX" and node.data_type == "RGBA" and node.blend_type == "MULTIPLY":
                        node.inputs["B"].default_value = (*tint, 1.0)

    scene = bpy.context.scene
    if is_battle:
        # TRUE PITCH-BLACK ep16_49s VOLCANIC BUSTER SILHOUETTE with authentic warm peach-apricot Volcanic circuit glow!
        # Supports BOTH Pass 4 optimized Mat_Opt_* materials AND legacy source materials!
        set_em("Mat_Opt_LED", 0.0)
        set_em("Mat_Opt_CircuitGlow", 4.5, tint=(1.0, 0.44, 0.22))
        set_em("Mat_Opt_Screens_Room", 1.15)
        set_em("Mat_Opt_Screens_Console", 0.06)
        set_em("Mat_LED_Ceiling_H", 0.0)
        set_em("Mat_LED_Ceiling_Strip", 0.0)
        set_em("Mat_LED_WaffleCorner", 0.0)
        set_em("Mat_LED_Crest_Halo", 0.0)
        set_em("Mat_Tex_Circuit_SPD", 4.5, tint=(1.0, 0.44, 0.22))
        set_em("Mat_Tex_Circuit_Rear", 4.5, tint=(1.0, 0.44, 0.22))
        set_em("Mat_Tex_OverheadMonA", 0.95)
        set_em("Mat_Tex_OverheadMonB", 0.95)
        set_em("Mat_Tex_RightStatus", 2.0)
        set_em("Mat_Tex_RearCyan", 0.0)
        set_em("Mat_Tex_RearAmber", 0.0)
        for btn in ("Mat_LED_ButtonRed", "Mat_LED_ButtonOrange", "Mat_LED_ButtonGreen", "Mat_LED_ButtonWhite"):
            set_em(btn, 0.0)
        for tn in ("Mat_Trim_1_Red", "Mat_Trim_2_Blue", "Mat_Trim_3_Green", "Mat_Trim_4_Yellow", "Mat_Trim_5_Pink"):
            set_em(tn, 0.0)
        for nn in ("Mat_Tex_Num1_Red", "Mat_Tex_Num2_Blue", "Mat_Tex_Num3_Green"):
            set_em(nn, 0.08)
        for nn in ("Mat_Tex_Num4_Yellow", "Mat_Tex_Num5_Pink"):
            set_em(nn, 0.02)
        scene.view_settings.exposure = -1.55
        try:
            scene.view_settings.look = "AgX - High Contrast"
        except Exception:
            pass
    else:
        # AUTHENTIC TOEI COOL TEAL-SLATE PATROL MODE (rkyv_wide_183s / uvfa_101s)!
        set_em("Mat_Opt_LED", 3.6)
        set_em("Mat_Opt_CircuitGlow", 4.6, tint=(1.0, 0.97, 0.94))
        set_em("Mat_Opt_Screens_Room", 2.3)
        set_em("Mat_Opt_Screens_Console", 2.2)
        set_em("Mat_LED_Ceiling_H", 3.2)
        set_em("Mat_LED_Ceiling_Strip", 3.6)
        set_em("Mat_LED_WaffleCorner", 3.4)
        set_em("Mat_LED_Crest_Halo", 1.8)
        set_em("Mat_Tex_Circuit_SPD", 4.6, tint=(1.0, 0.97, 0.94))
        set_em("Mat_Tex_Circuit_Rear", 4.6, tint=(1.0, 0.97, 0.94))
        set_em("Mat_Tex_OverheadMonA", 2.2)
        set_em("Mat_Tex_OverheadMonB", 2.2)
        set_em("Mat_Tex_RightStatus", 2.4)
        set_em("Mat_Tex_RearCyan", 0.55)
        set_em("Mat_Tex_RearAmber", 0.55)
        set_em("Mat_LED_ButtonRed", 2.8)
        set_em("Mat_LED_ButtonOrange", 1.9)
        set_em("Mat_LED_ButtonGreen", 3.2)
        set_em("Mat_LED_ButtonWhite", 1.4)
        for tn in ("Mat_Trim_1_Red", "Mat_Trim_2_Blue", "Mat_Trim_3_Green", "Mat_Trim_4_Yellow", "Mat_Trim_5_Pink"):
            set_em(tn, 0.04)
        for nn in ("Mat_Tex_Num1_Red", "Mat_Tex_Num2_Blue", "Mat_Tex_Num3_Green", "Mat_Tex_Num4_Yellow", "Mat_Tex_Num5_Pink"):
            set_em(nn, 2.2)
        scene.view_settings.exposure = -0.32
        try:
            scene.view_settings.look = "AgX - Medium High Contrast"
        except Exception:
            pass


def enable_cuda_gpu(scene):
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


def render_all():
    scene = bpy.context.scene
    enable_cuda_gpu(scene)
    scene.cycles.samples = 40
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.022
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    setup_compositor_glare(scene)

    shots = [
        ("Cam_FilmMatch_Hero34",      "cockpit_01_hero34_patrol.png",        960, 720, "PATROL"),
        ("Cam_FilmMatch_SymFront",    "cockpit_02_symfront_patrol.png",      960, 720, "PATROL"),
        ("Cam_FilmMatch_BattleDark",  "cockpit_03_battle_volcanic.png",      960, 720, "BATTLE"),
        ("Cam_Godot_CommandView",     "cockpit_04_godot_command.png",        960, 640, "PATROL"),
        ("Cam_Godot_HelmPOV",         "cockpit_05_godot_helm_pov.png",       960, 640, "PATROL"),
        ("Cam_Closeup_SWP34_License", "cockpit_06_closeup_swp34.png",        960, 720, "PATROL"),
        ("Cam_Closeup_Pedestal_Wing", "cockpit_07_closeup_pedestal_wing.png",960, 720, "PATROL"),
        ("Cam_Overview_Diagonal",     "cockpit_08_overview_diagonal.png",    960, 640, "PATROL"),
    ]

    for cam_name, fname, w, h, lmode in shots:
        cam = bpy.data.objects.get(cam_name)
        if cam is None:
            print(f"MISSING_CAM: {cam_name}")
            continue
        set_lighting_mode(lmode)
        scene.camera = cam
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        out_p = os.path.join(RENDER_DIR, fname)
        scene.render.filepath = out_p
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED_P3: {fname} ({w}x{h} {lmode})")

    set_lighting_mode("PATROL")
    if "Cam_FilmMatch_Hero34" in bpy.data.objects:
        scene.camera = bpy.data.objects["Cam_FilmMatch_Hero34"]
    if bpy.context.screen:
        for area in bpy.context.screen.areas:
            if area.type == "VIEW_3D":
                for space in area.spaces:
                    if space.type == "VIEW_3D":
                        space.region_3d.view_perspective = "CAMERA"
    print("COCKPIT_QA_PASS3_COMPLETE")


if __name__ == "__main__":
    render_all()
