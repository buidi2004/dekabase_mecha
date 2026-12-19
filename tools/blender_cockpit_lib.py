#!/usr/bin/env python3
"""Movie-grade Hard-Surface Interior Geometry & AgX-Calibrated PBR Shader Library
for the Tokusou Sentai Dekaranger - DekaBase Robo Cockpit (Blender 4.2 LTS).

Coordinate convention (1:1 human metric scale, aligned with dekabase_master.blend & glTF 2.0):
  - Origin (0, 0, 0): Center of main bridge deck floor (Z = 0.0m)
  - -Y: Forward (Hexagonal panoramic viewport & HUD)
  - +Y: Rear (Giant hexagonal POLICE Anubian dog-head crest wall)
  - -X: Viewer-Left when looking from front (-Y) toward rear (+Y) (Red Entry Door, #4 Yellow, #2 Blue)
  - +X: Viewer-Right when looking from front (-Y) toward rear (+Y) (#5 Pink, #3 Green, Right Status Wall)
  - +Z: Up (Z = 0.00 main deck -> Z = +0.14 rear step -> Z = 3.72 twin H skylight ceiling)
"""

import json
import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
TEX_DIR = os.path.join(ROOT, "assets", "textures", "cockpit")
OPT_TEX_DIR = os.path.join(TEX_DIR, "optimized")


def get_col(name: str, parent=None):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(col)
    return col


def link_to_col(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def clear_scene_safe():
    """Safely clear all datablocks without reloading factory settings (keeps MCP bridge alive!)."""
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

    # Cycles GPU (CUDA on GTX 1650) + OpenImageDenoise + AgX cinema look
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

    scene.cycles.samples = 64
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.018
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6
    scene.cycles.transparent_max_bounces = 8

    scene.view_settings.view_transform = "AgX"
    for look_name in ("AgX - Medium High Contrast", "AgX - Punchy", "None"):
        try:
            scene.view_settings.look = look_name
            break
        except Exception:
            continue
    scene.view_settings.exposure = 0.0

    # Crisp twilight city-night exterior backdrop so transparent hexagonal windshield looks out into night sky
    world = bpy.data.worlds.new("Cockpit_ExteriorWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.008, 0.018, 0.042, 1.0)
    bg.inputs["Strength"].default_value = 0.28
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Configure viewport clip for 1:1 interior inspection
    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == "VIEW_3D":
                for space in area.spaces:
                    if space.type == "VIEW_3D":
                        space.clip_start = 0.05
                        space.clip_end = 500.0
                        space.shading.type = "MATERIAL"


def apply_hs(obj, bevel_w=0.010, seg=1, smooth=True):
    """Pass 4 Performance-Optimized Hard-Surface Shading:
    - Hero chamfers (bevel_w >= 5.5mm): crisp 1-segment Bevel + WeightedNormal (50-65% fewer tris, identical catch-light!).
    - Micro-parts (bevel_w < 5.5mm): ZERO bevel modifier; crisp native sharp_edge split normals (>36 deg) + smooth curved walls!
    """
    if obj.type != "MESH":
        return
    mesh = obj.data
    if smooth:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    if bevel_w >= 0.0055:
        mesh.update()
        bev = obj.modifiers.new(name="Bevel_HS", type="BEVEL")
        bev.width = bevel_w
        bev.segments = 1
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(32.0)
        bev.harden_normals = False
        bev.use_clamp_overlap = True
        wn = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
        wn.keep_sharp = True
        wn.weight = 65
    else:
        bm = bmesh.new()
        bm.from_mesh(mesh)
        thresh = math.radians(36.0)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh:
                e.smooth = False
            else:
                e.smooth = True
        for f in bm.faces:
            f.smooth = smooth
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()


# =============================================================================
# 1. FILM-CALIBRATED COCKPIT PBR & TEXTURED EMISSIVE MATERIALS
# =============================================================================

def _make_pbr(
    name: str,
    base_col,
    metallic=0.25,
    roughness=0.35,
    coat=0.0,
    coat_rough=0.14,
    emission_col=None,
    emission_strength=0.0,
    ao_dark=0.30,
    noise_scale=6.0,
    rough_var=0.05,
    bump_strength=0.018,
):
    existing = bpy.data.materials.get(name)
    if existing:
        bpy.data.materials.remove(existing, do_unlink=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (560, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (220, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    bsdf.inputs["Base Color"].default_value = (*base_col, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if emission_col is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission_col, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    if ao_dark > 0.001 or rough_var > 0.001 or bump_strength > 0.001:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        tc.location = (-720, 0)
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.location = (-480, -140)
        noise.inputs["Scale"].default_value = noise_scale
        noise.inputs["Detail"].default_value = 6.0
        noise.inputs["Roughness"].default_value = 0.60
        nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

        if ao_dark > 0.001:
            ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
            ao.location = (-480, 160)
            ao.samples = 8
            ao.inputs["Distance"].default_value = 0.35
            ao.inputs["Color"].default_value = (*base_col, 1.0)

            dark_c = tuple(c * (1.0 - ao_dark) for c in base_col) + (1.0,)
            mix_ao = nt.nodes.new("ShaderNodeMix")
            mix_ao.data_type = "RGBA"
            mix_ao.location = (-160, 180)
            mix_ao.inputs["A"].default_value = dark_c
            mix_ao.inputs["B"].default_value = (*base_col, 1.0)
            nt.links.new(ao.outputs["AO"], mix_ao.inputs["Factor"])
            nt.links.new(mix_ao.outputs["Result"], bsdf.inputs["Base Color"])

        if rough_var > 0.001:
            mr = nt.nodes.new("ShaderNodeMapRange")
            mr.location = (-160, -80)
            mr.inputs["From Min"].default_value = 0.25
            mr.inputs["From Max"].default_value = 0.75
            mr.inputs["To Min"].default_value = max(0.03, roughness - rough_var)
            mr.inputs["To Max"].default_value = min(0.95, roughness + rough_var)
            nt.links.new(noise.outputs["Fac"], mr.inputs["Value"])
            nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

        if bump_strength > 0.001:
            bump = nt.nodes.new("ShaderNodeBump")
            bump.location = (-40, -280)
            bump.inputs["Strength"].default_value = bump_strength
            bump.inputs["Distance"].default_value = 0.006
            nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
            nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def _make_tex_mat(
    name: str,
    tex_filename: str,
    metallic=0.10,
    roughness=0.22,
    coat=0.45,
    emission_strength=0.0,
    use_alpha=False,
    self_luma_mask=False,
    repeat_wrap=False,
    emission_tint=None,
):
    """Create a glTF-compatible PBR material driven by a 2K PNG texture in assets/textures/cockpit/."""
    existing = bpy.data.materials.get(name)
    if existing:
        bpy.data.materials.remove(existing, do_unlink=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (620, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (240, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_p = os.path.join(TEX_DIR, tex_filename)
    img = bpy.data.images.load(tex_p, check_existing=False)
    try:
        img.reload()
        img.pack()
    except Exception:
        pass

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.extension = "REPEAT" if repeat_wrap else "CLIP"
    tex.location = (-380, 80)

    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.08

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    if use_alpha:
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"

    if emission_strength > 0.0:
        em_col_sock = tex.outputs["Color"]
        if emission_tint is not None:
            mix_t = nt.nodes.new("ShaderNodeMix")
            mix_t.data_type = "RGBA"
            mix_t.blend_type = "MULTIPLY"
            mix_t.location = (-60, 40)
            mix_t.inputs["Factor"].default_value = 1.0
            mix_t.inputs["B"].default_value = (*emission_tint, 1.0)
            nt.links.new(tex.outputs["Color"], mix_t.inputs["A"])
            em_col_sock = mix_t.outputs["Result"]

        if self_luma_mask:
            ramp = nt.nodes.new("ShaderNodeValToRGB")
            ramp.location = (-100, -180)
            ramp.color_ramp.elements[0].position = 0.35
            ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
            ramp.color_ramp.elements[1].position = 0.62
            ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
            nt.links.new(tex.outputs["Color"], ramp.inputs["Fac"])

            mul = nt.nodes.new("ShaderNodeMath")
            mul.operation = "MULTIPLY"
            mul.location = (60, -220)
            mul.inputs[1].default_value = emission_strength
            nt.links.new(ramp.outputs["Color"], mul.inputs[0])

            nt.links.new(em_col_sock, bsdf.inputs["Emission Color"])
            nt.links.new(mul.outputs["Value"], bsdf.inputs["Emission Strength"])
        else:
            nt.links.new(em_col_sock, bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


def _make_viewport_glass(name="Mat_Cockpit_ViewportGlass"):
    """Ultra-clean optical cockpit windshield glass (subtle rim reflection, zero cloudy mirror clutter!)."""
    existing = bpy.data.materials.get(name)
    if existing:
        bpy.data.materials.remove(existing, do_unlink=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (560, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (220, 0)
    bsdf.inputs["Base Color"].default_value = (0.55, 0.78, 0.90, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.02
    bsdf.inputs["IOR"].default_value = 1.06
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.10
    bsdf.inputs["Alpha"].default_value = 0.06
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.12
        bsdf.inputs["Coat Roughness"].default_value = 0.02
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


def create_cockpit_materials():
    """Create the Pass-2 Toei Dekaranger DekaBase Robo cockpit PBR + Emissive material suite (AgX calibrated)."""
    mats = {
        # --- Architectural Steel & Painted Bulkheads (Authentic Toei deep cool teal-slate steel!) ---
        "wall_steel": _make_pbr(
            "Mat_Cockpit_WallSteel", (0.125, 0.185, 0.192),
            metallic=0.34, roughness=0.40, coat=0.10, coat_rough=0.25,
            ao_dark=0.38, noise_scale=5.0, rough_var=0.06, bump_strength=0.015,
        ),
        "wall_light": _make_pbr(
            "Mat_Cockpit_WallLight", (0.25, 0.31, 0.32),
            metallic=0.32, roughness=0.36, coat=0.14,
            ao_dark=0.30, noise_scale=6.0, rough_var=0.05, bump_strength=0.012,
        ),
        "wall_dark": _make_pbr(
            "Mat_Cockpit_WallDark", (0.042, 0.054, 0.060),
            metallic=0.58, roughness=0.38, coat=0.12,
            ao_dark=0.40, noise_scale=7.5, rough_var=0.06, bump_strength=0.018,
        ),
        "console_body": _make_pbr(
            "Mat_Cockpit_ConsoleBody", (0.058, 0.078, 0.086),
            metallic=0.42, roughness=0.35, coat=0.18, coat_rough=0.18,
            ao_dark=0.38, noise_scale=8.0, rough_var=0.05, bump_strength=0.015,
        ),
        "console_deck": _make_pbr(
            "Mat_Cockpit_ConsoleDeck", (0.28, 0.32, 0.34),
            metallic=0.32, roughness=0.44, coat=0.08,
            ao_dark=0.24, noise_scale=12.0, rough_var=0.04, bump_strength=0.010,
        ),
        "floor_deck": _make_pbr(
            "Mat_Cockpit_FloorDeck", (0.036, 0.046, 0.050),
            metallic=0.46, roughness=0.42, coat=0.12, coat_rough=0.26,
            ao_dark=0.44, noise_scale=4.5, rough_var=0.07, bump_strength=0.022,
        ),
        "plaque_white": _make_pbr(
            "Mat_Cockpit_PlaqueWhite", (0.42, 0.47, 0.50),
            metallic=0.24, roughness=0.32, coat=0.22, coat_rough=0.14,
            ao_dark=0.22, noise_scale=6.0, rough_var=0.03, bump_strength=0.008,
        ),
        "chrome": _make_pbr(
            "Mat_Cockpit_Chrome", (0.76, 0.80, 0.84),
            metallic=0.95, roughness=0.16, coat=0.18,
            ao_dark=0.16, noise_scale=14.0, rough_var=0.03, bump_strength=0.006,
        ),
        "black_matte": _make_pbr(
            "Mat_Cockpit_BlackMatte", (0.010, 0.012, 0.015),
            metallic=0.18, roughness=0.36, coat=0.16,
            ao_dark=0.32, noise_scale=9.0, rough_var=0.04, bump_strength=0.010,
        ),
        "leather_black": _make_pbr(
            "Mat_Cockpit_ChairLeather", (0.008, 0.010, 0.012),
            metallic=0.02, roughness=0.40, coat=0.10, coat_rough=0.30,
            ao_dark=0.38, noise_scale=28.0, rough_var=0.05, bump_strength=0.022,
        ),
        "door_red": _make_pbr(
            "Mat_Cockpit_DoorRed", (0.48, 0.012, 0.016),
            metallic=0.18, roughness=0.30, coat=0.35,
            ao_dark=0.14, noise_scale=8.0, rough_var=0.03, bump_strength=0.008,
        ),
        "greeble_copper": _make_pbr(
            "Mat_Cockpit_GreebleCopper", (0.44, 0.20, 0.10),
            metallic=0.86, roughness=0.30, ao_dark=0.36, noise_scale=12.0, bump_strength=0.014,
        ),
        # Physical opaque deep-crimson glossy plastic bat-handle toggles & caution triangle (ep49_110s!)
        "toggle_red": _make_pbr(
            "Mat_Toggle_GlossRed", (0.20, 0.003, 0.004),
            metallic=0.00, roughness=0.25, coat=0.14, coat_rough=0.18, ao_dark=0.16, bump_strength=0.0,
        ),
        "toggle_white": _make_pbr(
            "Mat_Toggle_GlossWhite", (0.76, 0.78, 0.80),
            metallic=0.02, roughness=0.18, coat=0.65, coat_rough=0.08, ao_dark=0.16, bump_strength=0.0,
        ),
        "yellow_caution": _make_pbr(
            "Mat_Yellow_Caution", (0.82, 0.60, 0.02),
            metallic=0.05, roughness=0.24, coat=0.40, ao_dark=0.15, bump_strength=0.0,
        ),
        "rubber_boot": _make_pbr(
            "Mat_Cockpit_RubberBoot", (0.016, 0.018, 0.022),
            metallic=0.0, roughness=0.78, coat=0.05, ao_dark=0.25, bump_strength=0.0,
        ),
        "ruby_ball": _make_pbr(
            "Mat_Cockpit_RubyBall", (0.72, 0.016, 0.026),
            metallic=0.02, roughness=0.06, coat=1.0, coat_rough=0.03,
            emission_col=(0.82, 0.02, 0.025), emission_strength=0.65, ao_dark=0.0, bump_strength=0.0,
        ),
        "amber_window": _make_pbr(
            "Mat_Cockpit_AmberWindow", (0.36, 0.11, 0.055),
            metallic=0.0, roughness=0.08, coat=0.90, coat_rough=0.04,
            emission_col=(0.45, 0.14, 0.06), emission_strength=0.25, ao_dark=0.0, bump_strength=0.0,
        ),
        "emerald_glass": _make_pbr(
            "Mat_Cockpit_EmeraldGlass", (0.015, 0.42, 0.07),
            metallic=0.0, roughness=0.05, coat=1.0, coat_rough=0.03,
            emission_col=(0.03, 0.78, 0.16), emission_strength=1.15, ao_dark=0.0, bump_strength=0.0,
        ),
        "tex_tn02_deck": _make_tex_mat(
            "Mat_Tex_TN02Deck", "../cockpit_form1/tex_f1_tn02_lever_deck.png",
            metallic=0.08, roughness=0.38, coat=0.12, emission_strength=0.0,
        ),

        # --- Ranger Color Accents (Authentic non-neon painted studio gloss enamel — matches rkyv_wide_183s!) ---
        "trim_red": _make_pbr(
            "Mat_Trim_1_Red", (0.62, 0.015, 0.020),
            metallic=0.22, roughness=0.20, coat=0.72,
            emission_col=(0.88, 0.03, 0.04), emission_strength=0.04, ao_dark=0.18, bump_strength=0.0,
        ),
        "trim_blue": _make_pbr(
            "Mat_Trim_2_Blue", (0.018, 0.16, 0.68),
            metallic=0.22, roughness=0.20, coat=0.72,
            emission_col=(0.04, 0.28, 0.92), emission_strength=0.04, ao_dark=0.18, bump_strength=0.0,
        ),
        "trim_green": _make_pbr(
            "Mat_Trim_3_Green", (0.018, 0.48, 0.11),
            metallic=0.22, roughness=0.20, coat=0.72,
            emission_col=(0.04, 0.72, 0.16), emission_strength=0.04, ao_dark=0.18, bump_strength=0.0,
        ),
        "trim_yellow": _make_pbr(
            "Mat_Trim_4_Yellow", (0.78, 0.52, 0.015),
            metallic=0.22, roughness=0.20, coat=0.72,
            emission_col=(0.95, 0.68, 0.04), emission_strength=0.04, ao_dark=0.18, bump_strength=0.0,
        ),
        "trim_pink": _make_pbr(
            "Mat_Trim_5_Pink", (0.64, 0.018, 0.20),
            metallic=0.22, roughness=0.20, coat=0.72,
            emission_col=(0.88, 0.04, 0.30), emission_strength=0.04, ao_dark=0.18, bump_strength=0.0,
        ),
        # Smooth light-sage lower trapezoidal armor panels behind commander alcove (rkyv_wide_135s & 183s!)
        "wall_sage": _make_pbr(
            "Mat_Cockpit_WallSage", (0.28, 0.34, 0.33),
            metallic=0.22, roughness=0.38, coat=0.14,
            ao_dark=0.28, noise_scale=5.5, rough_var=0.04, bump_strength=0.010,
        ),
        # Rear corner waffle-grid fluorescent diffuser panels (visible in BOTH Patrol & subtle Battle ep16_49s!)
        "led_waffle": _make_pbr(
            "Mat_LED_WaffleCorner", (0.90, 0.97, 0.99),
            metallic=0.0, roughness=0.20,
            emission_col=(0.84, 0.96, 1.0), emission_strength=3.4,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),

        # --- Emissive Architectural Lights & Tactile Buttons ---
        "led_ceiling_h": _make_pbr(
            "Mat_LED_Ceiling_H", (0.90, 0.96, 0.98),
            metallic=0.0, roughness=0.18,
            emission_col=(0.82, 0.96, 1.0), emission_strength=3.2,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),
        "led_ceiling_strip": _make_pbr(
            "Mat_LED_Ceiling_Strip", (0.90, 0.97, 1.0),
            metallic=0.0, roughness=0.18,
            emission_col=(0.82, 0.97, 1.0), emission_strength=3.6,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),
        "led_crest_halo": _make_pbr(
            "Mat_LED_Crest_Halo", (0.88, 0.96, 0.98),
            metallic=0.0, roughness=0.20,
            emission_col=(0.82, 0.96, 1.0), emission_strength=2.0,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),
        "led_button_red": _make_pbr(
            "Mat_LED_ButtonRed", (0.78, 0.012, 0.012),
            metallic=0.04, roughness=0.08, coat=1.0, coat_rough=0.03,
            emission_col=(1.0, 0.025, 0.012), emission_strength=2.8,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),
        "led_button_orange": _make_pbr(
            "Mat_LED_ButtonOrange", (0.84, 0.22, 0.008),
            metallic=0.04, roughness=0.08, coat=1.0, coat_rough=0.03,
            emission_col=(1.0, 0.28, 0.012), emission_strength=1.9,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),
        "led_button_green": _make_pbr(
            "Mat_LED_ButtonGreen", (0.03, 0.78, 0.18),
            metallic=0.04, roughness=0.12, coat=0.85,
            emission_col=(0.06, 1.0, 0.28), emission_strength=3.2,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),
        "led_button_white": _make_pbr(
            "Mat_LED_ButtonWhite", (0.82, 0.86, 0.88),
            metallic=0.0, roughness=0.18, coat=0.55,
            emission_col=(0.88, 0.94, 0.96), emission_strength=1.4,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),
        "led_amber_louver": _make_pbr(
            "Mat_LED_AmberLouver", (0.90, 0.36, 0.015),
            metallic=0.05, roughness=0.20,
            emission_col=(1.0, 0.40, 0.02), emission_strength=0.8,
            ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
        ),
        "glass_viewport": _make_viewport_glass(),

        # --- 2K Film-Accurate Textured Materials (Pass 4 satin anti-glare POLICE crest!) ---
        "tex_police_crest": _make_tex_mat(
            "Mat_Tex_PoliceCrest", "tex_spd_police_crest.png",
            metallic=0.10, roughness=0.46, coat=0.05, emission_strength=0.0, use_alpha=True,
        ),
        "tex_circuit_spd": _make_tex_mat(
            "Mat_Tex_Circuit_SPD", "tex_circuit_wall_spd.png",
            metallic=0.05, roughness=0.22, coat=0.15, emission_strength=4.6,
            use_alpha=True, repeat_wrap=False, emission_tint=(1.0, 0.97, 0.94),
        ),
        "tex_circuit_rear": _make_tex_mat(
            "Mat_Tex_Circuit_Rear", "tex_circuit_wall_rear.png",
            metallic=0.05, roughness=0.22, coat=0.15, emission_strength=4.6,
            use_alpha=True, repeat_wrap=True, emission_tint=(1.0, 0.97, 0.94),
        ),
        "tex_mon_a": _make_tex_mat(
            "Mat_Tex_OverheadMonA", "tex_overhead_mon_a.png",
            metallic=0.04, roughness=0.12, coat=0.80, emission_strength=2.2,
        ),
        "tex_mon_b": _make_tex_mat(
            "Mat_Tex_OverheadMonB", "tex_overhead_mon_b.png",
            metallic=0.04, roughness=0.12, coat=0.80, emission_strength=2.2,
        ),
        "tex_swp34_deck": _make_tex_mat(
            "Mat_Tex_SWP34Deck", "tex_swp34_console_panel.png",
            metallic=0.24, roughness=0.46, coat=0.08, emission_strength=0.0,
        ),
        "tex_num_1": _make_tex_mat(
            "Mat_Tex_Num1_Red", "tex_num_1_red.png",
            metallic=0.04, roughness=0.14, coat=0.75, emission_strength=2.2,
        ),
        "tex_num_2": _make_tex_mat(
            "Mat_Tex_Num2_Blue", "tex_num_2_blue.png",
            metallic=0.04, roughness=0.14, coat=0.75, emission_strength=2.2,
        ),
        "tex_num_3": _make_tex_mat(
            "Mat_Tex_Num3_Green", "tex_num_3_green.png",
            metallic=0.04, roughness=0.14, coat=0.75, emission_strength=2.4,
        ),
        "tex_num_4": _make_tex_mat(
            "Mat_Tex_Num4_Yellow", "tex_num_4_yellow.png",
            metallic=0.04, roughness=0.14, coat=0.75, emission_strength=2.0,
        ),
        "tex_num_5": _make_tex_mat(
            "Mat_Tex_Num5_Pink", "tex_num_5_pink.png",
            metallic=0.04, roughness=0.14, coat=0.75, emission_strength=2.4,
        ),
        "tex_pedestal_spd": _make_tex_mat(
            "Mat_Tex_PedestalSPD", "tex_pedestal_spd_stencil.png",
            metallic=0.38, roughness=0.32, coat=0.12, emission_strength=0.04, use_alpha=True,
        ),
        "tex_right_status": _make_tex_mat(
            "Mat_Tex_RightStatus", "tex_right_wall_status.png",
            metallic=0.04, roughness=0.14, coat=0.75, emission_strength=2.4,
        ),
        "tex_rear_cyan": _make_tex_mat(
            "Mat_Tex_RearCyan", "tex_rear_mon_cyan.png",
            metallic=0.04, roughness=0.16, coat=0.70, emission_strength=0.65,
        ),
        "tex_rear_amber": _make_tex_mat(
            "Mat_Tex_RearAmber", "tex_rear_mon_amber.png",
            metallic=0.04, roughness=0.16, coat=0.70, emission_strength=0.65,
        ),
        "tex_hud_reticle": _make_tex_mat(
            "Mat_Tex_FrontHUD", "tex_front_hud_reticle.png",
            metallic=0.0, roughness=0.10, coat=0.0, emission_strength=3.6, use_alpha=True,
        ),
    }
    return mats


# =============================================================================
# 2. SCULPTED INTERIOR HARD-SURFACE BMESH BUILDERS
# =============================================================================

def _assign_box_uvs(bm, scale=1.0):
    """Assign clean uniform-texel-density Cubic/Box Projection UVs directly in bmesh using canonical 'UVMap' name."""
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def _finalize_bmesh(name, bm, pos, mat, col, rot_deg=(0.0, 0.0, 0.0), bevel_w=0.010, seg=2, smooth=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _assign_box_uvs(bm, scale=1.0)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(pos)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    link_to_col(obj, col)
    apply_hs(obj, bevel_w=bevel_w, seg=seg, smooth=smooth)
    return obj


def add_box(name, size_xyz, pos, mat, col, rot_deg=(0.0, 0.0, 0.0), bevel_w=0.010, seg=1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size_xyz), verts=bm.verts)
    return _finalize_bmesh(name, bm, pos, mat, col, rot_deg=rot_deg, bevel_w=bevel_w, seg=seg)


def add_cyl(name, radius, depth, pos, mat, col, rot_deg=(0.0, 0.0, 0.0), verts=16, bevel_w=0.005, r_top=None, scale_xyz=(1.0, 1.0, 1.0), seg=1):
    # Smart radius-aware cylinder segment budget (always honors explicit hero verts >= 24!)
    r_eff = max(radius, r_top or 0.0)
    if verts >= 24:
        opt_verts = verts
    elif r_eff < 0.025:
        opt_verts = min(verts, 8)
    elif r_eff < 0.075:
        opt_verts = min(verts, 10)
    elif r_eff < 0.18:
        opt_verts = min(verts, 14)
    else:
        opt_verts = min(verts, 16)
    bm = bmesh.new()
    r2 = radius if r_top is None else r_top
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=opt_verts,
        radius1=radius,
        radius2=r2,
        depth=depth,
    )
    if scale_xyz != (1.0, 1.0, 1.0):
        bmesh.ops.scale(bm, vec=Vector(scale_xyz), verts=bm.verts)
    return _finalize_bmesh(name, bm, pos, mat, col, rot_deg=rot_deg, bevel_w=bevel_w, seg=seg)


def add_prism_extrude(name, pts_2d, depth, axis, pos, mat, col, rot_deg=(0.0, 0.0, 0.0), bevel_w=0.010, seg=2):
    """Extrude a closed 2D polygon symmetrically by `depth` along `axis` ('X', 'Y', or 'Z').
    - axis='X': pts_2d are (y, z) pairs; extruded along X in [-depth/2, +depth/2]
    - axis='Y': pts_2d are (x, z) pairs; extruded along Y in [-depth/2, +depth/2]
    - axis='Z': pts_2d are (x, y) pairs; extruded along Z in [-depth/2, +depth/2]
    """
    bm = bmesh.new()
    h = depth * 0.5
    front_v = []
    back_v = []
    for a, b in pts_2d:
        if axis == "X":
            front_v.append(bm.verts.new((-h, a, b)))
            back_v.append(bm.verts.new((+h, a, b)))
        elif axis == "Y":
            front_v.append(bm.verts.new((a, -h, b)))
            back_v.append(bm.verts.new((a, +h, b)))
        else:
            front_v.append(bm.verts.new((a, b, -h)))
            back_v.append(bm.verts.new((a, b, +h)))

    n = len(pts_2d)
    bm.faces.new(front_v)
    bm.faces.new(list(reversed(back_v)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([front_v[i], front_v[j], back_v[j], back_v[i]])

    return _finalize_bmesh(name, bm, pos, mat, col, rot_deg=rot_deg, bevel_w=bevel_w, seg=seg)


def add_uv_quad(name, width, height, pos, mat, col, rot_deg=(0.0, 0.0, 0.0), normal_dir="-Y", u_scale=1.0, flip_u=False):
    """Create a guaranteed-upright UV quad facing exact normal_dir ('-Y','+Y','+X','-X','+Z','-Z').
    Supports proportional world UV tiling (`u_scale`) and horizontal UV mirroring (`flip_u`).
    """
    hw, hh = width * 0.5, height * 0.5
    if normal_dir == "-Y":
        coords = [(-hw, 0.0, -hh), (+hw, 0.0, -hh), (+hw, 0.0, +hh), (-hw, 0.0, +hh)]
    elif normal_dir == "+Y":
        coords = [(+hw, 0.0, -hh), (-hw, 0.0, -hh), (-hw, 0.0, +hh), (+hw, 0.0, +hh)]
    elif normal_dir == "+X":
        coords = [(0.0, -hw, -hh), (0.0, +hw, -hh), (0.0, +hw, +hh), (0.0, -hw, +hh)]
    elif normal_dir == "-X":
        coords = [(0.0, +hw, -hh), (0.0, -hw, -hh), (0.0, -hw, +hh), (0.0, +hw, +hh)]
    elif normal_dir == "+Z":
        coords = [(+hw, +hh, 0.0), (-hw, +hh, 0.0), (-hw, -hh, 0.0), (+hw, -hh, 0.0)]
    else:  # "-Z"
        coords = [(-hw, +hh, 0.0), (+hw, +hh, 0.0), (+hw, -hh, 0.0), (-hw, -hh, 0.0)]

    u0, u1 = (u_scale, 0.0) if flip_u else (0.0, u_scale)
    uvs = [(u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0)]
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    vs = [bm.verts.new(c) for c in coords]
    face = bm.faces.new(vs)
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(pos)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    link_to_col(obj, col)
    return obj


def add_uv_quad_tiled(name, width, height, pos, mat, col, rot_deg=(0.0, 0.0, 0.0), normal_dir="-Y", u_scale=1.0):
    """Create an atlas-safe segmented UV strip where EVERY sub-quad UV stays strictly in [0, 1]
    (allows tiled wall circuits to share 1 single RGBA texture atlas with 0 wrapping artifacts!).
    """
    n_seg = max(1, int(math.ceil(u_scale - 1e-4)))
    if n_seg == 1:
        return add_uv_quad(name, width, height, pos, mat, col, rot_deg=rot_deg, normal_dir=normal_dir, u_scale=min(1.0, u_scale))

    hw, hh = width * 0.5, height * 0.5
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Build n_seg adjacent quads along local strip axis with shared vertical edge vertices (0 doubled verts!)
    u_rem = u_scale
    x_cur = -hw
    prev_bot = None
    prev_top = None
    for s in range(n_seg):
        du = min(1.0, u_rem)
        dx = width * (du / u_scale)
        x_next = x_cur + dx
        if normal_dir == "-Y":
            p0, p1, p2, p3 = (x_cur, 0.0, -hh), (x_next, 0.0, -hh), (x_next, 0.0, +hh), (x_cur, 0.0, +hh)
        else:
            p0, p1, p2, p3 = (x_cur, 0.0, -hh), (x_next, 0.0, -hh), (x_next, 0.0, +hh), (x_cur, 0.0, +hh)
        v0 = prev_bot if prev_bot is not None else bm.verts.new(p0)
        v3 = prev_top if prev_top is not None else bm.verts.new(p3)
        v1 = bm.verts.new(p1)
        v2 = bm.verts.new(p2)
        face = bm.faces.new([v0, v1, v2, v3])
        for loop, uv in zip(face.loops, [(0.0, 0.0), (du, 0.0), (du, 1.0), (0.0, 1.0)]):
            loop[uv_layer].uv = uv
        prev_bot, prev_top = v1, v2
        x_cur = x_next
        u_rem = max(0.0, u_rem - du)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(pos)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    link_to_col(obj, col)
    return obj


def add_3d_text(name, text_str, pos, mat, col, size=0.32, extrude=0.035, bevel_depth=0.006, rot_deg=(90.0, 0.0, 0.0), space_char=1.08, scale_x=1.0):
    """Create crisp ultra-lightweight (~550 tris vs 6,594 tris!) extruded, chamfered, vertex-welded & UV-mapped 3D metallic lettering."""
    curve = bpy.data.curves.new(name=name + "_Curve", type="FONT")
    curve.body = text_str
    curve.size = size
    curve.extrude = extrude
    curve.bevel_depth = bevel_depth
    curve.bevel_resolution = 0
    curve.resolution_u = 3
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.space_character = space_char

    font_p = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    if os.path.exists(font_p):
        try:
            curve.font = bpy.data.fonts.load(font_p, check_existing=True)
        except Exception:
            pass

    obj = bpy.data.objects.new(name, curve)
    obj.location = Vector(pos)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    link_to_col(obj, col)

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.active_object
    obj.select_set(False)

    # Weld doubled font curve verts + limited planar dissolve + triangulate ngons + sharp edges + Box UVs!
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    if scale_x != 1.0:
        bmesh.ops.scale(bm, vec=Vector((scale_x, 1.0, 1.0)), verts=bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0008)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(3.5), verts=bm.verts, edges=bm.edges)
    ngons = [f for f in bm.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm, faces=ngons)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    thresh = math.radians(35.0)
    for e in bm.edges:
        e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh)
    for f in bm.faces:
        f.smooth = True
    _assign_box_uvs(bm, scale=2.0)
    bm.to_mesh(obj.data)
    bm.free()

    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def add_perforated_vent_plate(prefix, pos, rot_deg, width, depth, mats, col):
    """Build lightweight ceiling ventilation plate with merged 5x5 dark hex perforation grid + center dish
    (cuts ~4,500 tris -> ~260 tris while looking 100% identical from every bridge camera!).
    """
    base = add_box(f"{prefix}_Plate", (width, depth, 0.022), pos, mats["wall_light"], col, rot_deg=rot_deg, bevel_w=0.0, seg=1)
    dish = add_cyl(f"{prefix}_Dish", min(width, depth) * 0.19, 0.016, (0.0, 0.0, -0.012), mats["wall_dark"], col, verts=12, bevel_w=0.0, seg=1)
    dish.parent = base
    ring = add_cyl(f"{prefix}_DishRing", min(width, depth) * 0.11, 0.018, (0.0, 0.0, -0.014), mats["chrome"], col, verts=10, bevel_w=0.0, seg=1)
    ring.parent = base
    # Single merged bmesh for all 24 dark perforation hex discs (96 tris total vs 2,160 tris!)
    bm = bmesh.new()
    r_hole = 0.022
    for ix in range(-2, 3):
        for iy in range(-2, 3):
            if ix == 0 and iy == 0:
                continue
            hx = ix * (width * 0.175)
            hy = iy * (depth * 0.175)
            vs = [
                bm.verts.new((hx + r_hole * math.cos(k * math.pi / 3.0), hy + r_hole * math.sin(k * math.pi / 3.0), -0.014))
                for k in range(6)
            ]
            # Facing -Z (downward into bridge)
            bm.faces.new(list(reversed(vs)))
    bmesh.ops.triangulate(bm, faces=bm.faces)
    _assign_box_uvs(bm, scale=2.0)
    h_mesh = bpy.data.meshes.new(f"{prefix}_Holes_Mesh")
    bm.to_mesh(h_mesh)
    bm.free()
    h_obj = bpy.data.objects.new(f"{prefix}_Holes", h_mesh)
    h_obj.data.materials.append(mats["black_matte"])
    link_to_col(h_obj, col)
    h_obj.parent = base
    return base


def add_waffle_diffuser(prefix, pos, rot_deg, width, depth, mats, col):
    """Build authentic 5x3 eggcrate/waffle-grid corner fluorescent diffuser fixture (rkyv_wide_183s & ep16_11s top corners!)."""
    frame = add_box(f"{prefix}_Frame", (width + 0.04, depth + 0.04, 0.026), pos, mats["wall_dark"], col, rot_deg=rot_deg, bevel_w=0.004, seg=1)
    glow = add_box(f"{prefix}_Glow", (width, depth, 0.014), (0.0, 0.0, -0.008), mats["led_waffle"], col, bevel_w=0.001, seg=1)
    glow.parent = frame
    for ix in range(1, 5):
        gx = -width * 0.5 + ix * (width / 5.0)
        bar = add_box(f"{prefix}_GX_{ix}", (0.014, depth, 0.020), (gx, 0.0, -0.012), mats["wall_dark"], col, bevel_w=0.001, seg=1)
        bar.parent = frame
    for iy in range(1, 3):
        gy = -depth * 0.5 + iy * (depth / 3.0)
        bar = add_box(f"{prefix}_GY_{iy}", (width, 0.014, 0.020), (0.0, gy, -0.012), mats["wall_dark"], col, bevel_w=0.001, seg=1)
        bar.parent = frame
    return frame


def _load_opt_image(filename: str, colorspace="sRGB"):
    path = os.path.join(OPT_TEX_DIR, filename)
    img = bpy.data.images.get(filename)
    if img is None:
        img = bpy.data.images.load(path, check_existing=True)
        img.name = filename
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    try:
        img.pack()
    except Exception:
        pass
    return img


def create_optimized_atlas_materials():
    """Create Museum-Grade glTF 2.0 / Godot 4.8 native PBR + Normal + ORM + Split LED/CRT Atlas materials!
    Replaces flat 64x64 color swatches with real 512px tiled Normal+ORM brushed steel, gunmetal,
    anti-slip floor deck, pebbled stitched leather, and machined chrome while splitting Ceiling vs Console LEDs
    and Overhead CRTs vs Starboard Status Board for authentic `VOLCANIC_DARK` (`ep16_49s.jpg`)!
    """
    import cockpit_hero_props_lib as hero
    opt_mats = {}

    def new_clean_mat(name):
        old = bpy.data.materials.get(name)
        if old:
            bpy.data.materials.remove(old, do_unlink=True)
        m = bpy.data.materials.new(name=name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        out.location = (560, 0)
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.location = (220, 0)
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        return m, nt, bsdf

    # 0. World-Scale Tiled Normal+ORM Hero PBR Materials (Zero flat plastic look!)
    opt_mats["Mat_Opt_WallSteel"] = hero.make_tiled_pbr_mat(
        "Mat_Opt_WallSteel", "pbr_wall_steel", tint_rgb=(0.175, 0.235, 0.235), uv_scale=0.85, normal_str=0.80, coat=0.08,
    )
    opt_mats["Mat_Opt_WallSage"] = hero.make_tiled_pbr_mat(
        "Mat_Opt_WallSage", "pbr_wall_steel", tint_rgb=(0.30, 0.37, 0.36), uv_scale=0.85, normal_str=0.72, coat=0.08,
    )
    opt_mats["Mat_Opt_AnodizedSilver"] = hero.make_tiled_pbr_mat(
        "Mat_Opt_AnodizedSilver", "pbr_wall_steel", tint_rgb=(0.48, 0.54, 0.56), uv_scale=1.10, normal_str=0.68, coat=0.14,
    )
    opt_mats["Mat_Opt_ConsoleGunmetal"] = hero.make_tiled_pbr_mat(
        "Mat_Opt_ConsoleGunmetal", "pbr_gunmetal", tint_rgb=(0.125, 0.155, 0.165), uv_scale=1.40, normal_str=0.85, coat=0.14,
    )
    opt_mats["Mat_Opt_FloorDeck"] = hero.make_tiled_pbr_mat(
        "Mat_Opt_FloorDeck", "pbr_floor_deck", tint_rgb=(0.075, 0.095, 0.100), uv_scale=1.25, normal_str=0.95, coat=0.12, coat_rough=0.28,
    )
    opt_mats["Mat_Opt_CaptainLeather"] = hero.make_tiled_pbr_mat(
        "Mat_Opt_CaptainLeather", "pbr_captain_leather", tint_rgb=(1.0, 1.0, 1.0), uv_scale=2.60, normal_str=1.05, coat=0.16, coat_rough=0.28,
    )
    opt_mats["Mat_Opt_MachinedChrome"] = hero.make_tiled_pbr_mat(
        "Mat_Opt_MachinedChrome", "pbr_machined_chrome", tint_rgb=(0.78, 0.82, 0.86), uv_scale=2.20, normal_str=0.65, coat=0.20, coat_rough=0.08,
    )

    # 1. Mat_Opt_PBR (Compact painted trims, toggles, ruby/amber accents in 1 native glTF ORM draw call!)
    m, nt, bsdf = new_clean_mat("Mat_Opt_PBR")
    img_alb = _load_opt_image("atlas_cockpit_pbr_albedo.png", "sRGB")
    img_orm = _load_opt_image("atlas_cockpit_pbr_orm.png", "Non-Color")
    t_alb = nt.nodes.new("ShaderNodeTexImage")
    t_alb.image = img_alb
    t_alb.extension = "EXTEND"
    t_alb.location = (-360, 180)
    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = img_orm
    t_orm.extension = "EXTEND"
    t_orm.location = (-360, -140)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (-40, -140)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.24
        bsdf.inputs["Coat Roughness"].default_value = 0.14
    opt_mats["Mat_Opt_PBR"] = m

    # 2A & 2B. Split LED Atlas: `Mat_Opt_LED_Ceiling` (H-skylights -> 0.0 in VOLCANIC_DARK!) vs `Mat_Opt_LED_Console` (stays lit!)
    img_led = _load_opt_image("atlas_cockpit_led.png", "sRGB")
    for led_name, l_str in (("Mat_Opt_LED_Ceiling", 1.95), ("Mat_Opt_LED_Console", 1.65)):
        m, nt, bsdf = new_clean_mat(led_name)
        t_led = nt.nodes.new("ShaderNodeTexImage")
        t_led.image = img_led
        t_led.extension = "EXTEND"
        t_led.location = (-260, 80)
        bsdf.inputs["Metallic"].default_value = 0.0
        bsdf.inputs["Roughness"].default_value = 0.12 if "Console" in led_name else 0.18
        if "Console" in led_name and "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = 0.85
            bsdf.inputs["Coat Roughness"].default_value = 0.05
        nt.links.new(t_led.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(t_led.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = l_str
        opt_mats[led_name] = m

    # 2C. Dedicated Deep Glossy Jewel / Acrylic Materials (ZERO marbled swatch noise, ZERO milky mint!)
    for gname, gcol, gem_col, gem_str, gr in (
        ("Mat_Opt_RubyAcrylic",  (0.36, 0.004, 0.008), (0.78, 0.008, 0.014), 0.38, 0.04),
        ("Mat_Opt_AmberGlass",   (0.18, 0.045, 0.015), (0.32, 0.090, 0.025), 0.08, 0.08),
        ("Mat_Opt_EmeraldGlass", (0.003, 0.22, 0.032), (0.008, 0.52, 0.070), 0.32, 0.04),
    ):
        m, nt, bsdf = new_clean_mat(gname)
        bsdf.inputs["Base Color"].default_value = (*gcol, 1.0)
        bsdf.inputs["Metallic"].default_value = 0.0
        bsdf.inputs["Roughness"].default_value = gr
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = 1.0
            bsdf.inputs["Coat Roughness"].default_value = 0.03
        bsdf.inputs["Emission Color"].default_value = (*gem_col, 1.0)
        bsdf.inputs["Emission Strength"].default_value = gem_str
        opt_mats[gname] = m

    # 3A, 3B, 3C. Dedicated Hero Normal+ORM Console Decks & Embossed POLICE Shield Crest!
    opt_mats["Mat_Opt_Deck_SWP34"] = hero.make_full_img_pbr_mat(
        "Mat_Opt_Deck_SWP34",
        os.path.join(TEX_DIR, "tex_swp34_console_panel.png"),
        orm_path=os.path.join(TEX_DIR, "tex_swp34_console_panel_orm.png"),
        normal_path=os.path.join(TEX_DIR, "tex_swp34_console_panel_normal.png"),
        coat=0.14, normal_str=0.90,
    )
    opt_mats["Mat_Opt_Deck_TN02"] = hero.make_full_img_pbr_mat(
        "Mat_Opt_Deck_TN02",
        os.path.join(ROOT, "assets", "textures", "cockpit_form1", "tex_f1_tn02_lever_deck.png"),
        orm_path=os.path.join(ROOT, "assets", "textures", "cockpit_form1", "tex_f1_tn02_lever_deck_orm.png"),
        normal_path=os.path.join(ROOT, "assets", "textures", "cockpit_form1", "tex_f1_tn02_lever_deck_normal.png"),
        coat=0.14, normal_str=0.85,
    )
    opt_mats["Mat_Opt_PoliceCrest"] = hero.make_full_img_pbr_mat(
        "Mat_Opt_PoliceCrest",
        os.path.join(TEX_DIR, "tex_spd_police_crest.png"),
        orm_path=os.path.join(TEX_DIR, "tex_spd_police_crest_orm.png"),
        normal_path=os.path.join(TEX_DIR, "tex_spd_police_crest_normal.png"),
        coat=0.0, coat_rough=0.60, use_alpha=True, normal_str=0.95,
    )

    # 4-6. Shared 2048x1024 Screen Atlas split cleanly into OverheadCRTs, Screens_Room (Right Status), and Screens_Console!
    img_scr = _load_opt_image("atlas_cockpit_screens.png", "sRGB")
    for s_name, e_str in (("Mat_Opt_OverheadCRTs", 1.10), ("Mat_Opt_Screens_Room", 1.55), ("Mat_Opt_Screens_Console", 1.25)):
        m, nt, bsdf = new_clean_mat(s_name)
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img_scr
        t.extension = "EXTEND"
        t.location = (-260, 80)
        bsdf.inputs["Metallic"].default_value = 0.04
        bsdf.inputs["Roughness"].default_value = 0.10 if s_name == "Mat_Opt_OverheadCRTs" else 0.14
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = 0.85 if s_name == "Mat_Opt_OverheadCRTs" else 0.55
            bsdf.inputs["Coat Roughness"].default_value = 0.05
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(t.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = e_str
        opt_mats[s_name] = m

    # 7. Mat_Opt_CircuitGlow (SPD + Rear '\___/' Circuit Frieze — Patrol white <-> VOLCANIC_DARK warm peach-apricot!)
    m, nt, bsdf = new_clean_mat("Mat_Opt_CircuitGlow")
    img_cir = _load_opt_image("atlas_cockpit_circuit.png", "sRGB")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img_cir
    t.extension = "EXTEND"
    t.location = (-360, 80)
    tint_mix = nt.nodes.new("ShaderNodeMix")
    tint_mix.name = "CircuitTint"
    tint_mix.data_type = "RGBA"
    tint_mix.blend_type = "MULTIPLY"
    tint_mix.inputs["Factor"].default_value = 1.0
    tint_mix.inputs["B"].default_value = (1.0, 0.97, 0.94, 1.0)
    tint_mix.location = (-60, 40)
    bsdf.inputs["Metallic"].default_value = 0.05
    bsdf.inputs["Roughness"].default_value = 0.22
    nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t.outputs["Color"], tint_mix.inputs["A"])
    nt.links.new(tint_mix.outputs["Result"], bsdf.inputs["Emission Color"])
    nt.links.new(t.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Emission Strength"].default_value = 1.15
    if hasattr(m, "blend_method"):
        m.blend_method = "BLEND"
    opt_mats["Mat_Opt_CircuitGlow"] = m

    # 8. Mat_Opt_SilverDecals (Pedestal SPD★ stencil — metallic alpha decal!)
    m, nt, bsdf = new_clean_mat("Mat_Opt_SilverDecals")
    img_dec = _load_opt_image("atlas_cockpit_decals.png", "sRGB")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img_dec
    t.extension = "EXTEND"
    t.location = (-260, 80)
    bsdf.inputs["Metallic"].default_value = 0.36
    bsdf.inputs["Roughness"].default_value = 0.30
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.16
    nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Emission Strength"].default_value = 0.0
    if hasattr(m, "blend_method"):
        m.blend_method = "BLEND"
    opt_mats["Mat_Opt_SilverDecals"] = m

    # 9. Mat_Opt_ViewportGlass & Mat_Opt_FrontHUD
    opt_mats["Mat_Opt_ViewportGlass"] = _make_viewport_glass("Mat_Opt_ViewportGlass")
    m, nt, bsdf = new_clean_mat("Mat_Opt_FrontHUD")
    img_hud = _load_opt_image("tex_front_hud_reticle_opt.png", "sRGB")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img_hud
    t.extension = "CLIP"
    t.location = (-260, 80)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.10
    nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t.outputs["Color"], bsdf.inputs["Emission Color"])
    nt.links.new(t.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Emission Strength"].default_value = 3.4
    if hasattr(m, "blend_method"):
        m.blend_method = "BLEND"
    opt_mats["Mat_Opt_FrontHUD"] = m

    return opt_mats


def _build_collision_proxies(mat=None):
    """Build clean convex box collision proxies in COL_Collision for Godot physics walking/camera clipping."""
    old = bpy.data.collections.get("COL_Collision")
    if old:
        for o in list(old.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(old)
    col = get_col("COL_Collision")
    boxes = [
        ("COL_Floor_Main", (7.40, 6.60, 0.10), (0.0,  0.0,  -0.03)),
        ("COL_Floor_Dais", (7.20, 2.95, 0.24), (0.0, +1.78, +0.12)),
        ("COL_Wall_Left",  (0.25, 6.60, 3.20), (-3.72, 0.0, +1.60)),
        ("COL_Wall_Right", (0.25, 6.60, 3.20), (+3.72, 0.0, +1.60)),
        ("COL_Wall_Rear",  (7.40, 0.25, 3.20), (0.0, +3.32, +1.60)),
        ("COL_Wall_Front", (7.40, 0.25, 3.20), (0.0, -3.32, +1.60)),
        ("COL_Ceiling",    (7.40, 6.60, 0.20), (0.0,  0.0,  +3.28)),
        ("COL_HelmDesk",   (2.15, 0.95, 1.12), (0.0, -1.26, +0.58)),
    ]
    for name, sz, pos in boxes:
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(sz), verts=bm.verts)
        _assign_box_uvs(bm, scale=0.25)
        mesh = bpy.data.meshes.new(name + "_Mesh")
        bm.to_mesh(mesh)
        bm.free()
        ob = bpy.data.objects.new(name, mesh)
        ob.location = Vector(pos)
        ob.display_type = "WIRE"
        if mat is not None:
            ob.data.materials.append(mat)
        link_to_col(ob, col)
    col.hide_viewport = True
    col.hide_render = True
    return col


def _purge_unused_reference_images():
    """Remove any unused reference JPEGs (e.g., rkyv_wide_183s.jpg, ep16_49s.jpg) so .blend has 0 dead VRAM."""
    for img in list(bpy.data.images):
        lname = img.name.lower()
        if any(k in lname for k in ("rkyv_", "uvfa_", "ep16_", "ep49_", "ep44_")) or img.users == 0:
            try:
                bpy.data.images.remove(img, do_unlink=True)
            except Exception:
                pass


def consolidate_atlased_glb(
    glb_path,
    export_groups: dict[str, list[str]],
    lod1_glb_path: str = None,
    activate_viewport_turbo: bool = True,
    pivot_map: dict[str, Vector] = None,
):
    """Pass 5 Museum-Grade Production Consolidator:
    - Evaluates & bakes source meshes into clean SM_Cockpit_* assemblies using tiled Normal+ORM PBR + split LED/CRT atlases!
    - Supports per-node pivot origins (`pivot_map`) for animated desk hardware (LaunchStick, SWP34 Buttons/Toggles, RedAlert)!
    - Exports WebP-compressed glTF 2.0 LOD0 + LOD1 + Collision Proxies!
    """
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)
    man_path = os.path.join(OPT_TEX_DIR, "atlas_manifest.json")
    with open(man_path, "r", encoding="utf-8") as f:
        manifest = json.load(f)

    opt_mats = create_optimized_atlas_materials()
    pivot_map = pivot_map or {}

    for cname in ("EXPORT_GLB", "COL_LOD1"):
        old_c = bpy.data.collections.get(cname)
        if old_c:
            for obj in list(old_c.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.collections.remove(old_c)

    col_exp = get_col("EXPORT_GLB")
    # Temporarily ensure source collections are enabled in depsgraph
    src_cols = [
        c for c in bpy.data.collections
        if c.name.startswith(("01_", "02_", "03_", "04_", "05_", "06_", "07_"))
    ]
    for c in src_cols:
        c.hide_viewport = False
        c.hide_render = False
    bpy.context.view_layer.update()

    depsgraph = bpy.context.evaluated_depsgraph_get()
    exported_objs = []

    for out_name, col_or_prefix_list in export_groups.items():
        src_meshes = []
        for obj in bpy.data.objects:
            if obj.type != "MESH":
                continue
            if any(c.name in ("EXPORT_GLB", "COL_LOD1", "COL_Collision") for c in obj.users_collection):
                continue
            in_group = False
            for rule in col_or_prefix_list:
                if rule.startswith("COL:"):
                    cname = rule[4:]
                    if any(c.name == cname for c in obj.users_collection):
                        in_group = True
                        break
                elif obj.name.startswith(rule):
                    in_group = True
                    break
            if in_group:
                src_meshes.append(obj)

        if not src_meshes:
            continue

        piv_w = pivot_map.get(out_name, Vector((0.0, 0.0, 0.0)))
        inv_piv = Matrix.Translation(-piv_w)
        temp_objs = []
        for idx, src in enumerate(src_meshes):
            eval_obj = src.evaluated_get(depsgraph)
            mesh_copy = bpy.data.meshes.new_from_object(eval_obj, preserve_all_data_layers=True, depsgraph=depsgraph)
            if len(mesh_copy.polygons) == 0:
                bpy.data.meshes.remove(mesh_copy)
                continue

            src_mat_names = [m.name if m else "" for m in (mesh_copy.materials if len(mesh_copy.materials) else src.data.materials)]

            # Bake world transform relative to node pivot + clean doubles + triangulate ngons + remap UVs & materials!
            bm = bmesh.new()
            bm.from_mesh(mesh_copy)
            bmesh.ops.transform(bm, matrix=inv_piv @ src.matrix_world, verts=bm.verts)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00010)
            if not bm.loops.layers.uv:
                _assign_box_uvs(bm, scale=1.0)
            ngons = [f for f in bm.faces if len(f.verts) > 4]
            if ngons:
                bmesh.ops.triangulate(bm, faces=ngons)

            uv_layer = bm.loops.layers.uv[0]
            while len(bm.loops.layers.uv) > 1:
                bm.loops.layers.uv.remove(bm.loops.layers.uv[-1])
            used_opt_list = []
            opt_idx_map = {}

            for face in bm.faces:
                old_idx = face.material_index
                old_name = src_mat_names[old_idx] if 0 <= old_idx < len(src_mat_names) else "Mat_Cockpit_WallSteel"
                entry = manifest.get(old_name, manifest["Mat_Cockpit_WallSteel"])
                opt_mname = entry["opt_mat"]
                if opt_mname not in opt_idx_map:
                    opt_idx_map[opt_mname] = len(used_opt_list)
                    used_opt_list.append(opt_mname)
                face.material_index = opt_idx_map[opt_mname]

                u0, v_bot, u1, v_top = entry["uv"]
                du = u1 - u0
                dv = v_top - v_bot
                mode = entry["mode"]
                if mode == "swatch":
                    us = [l[uv_layer].uv.x for l in face.loops]
                    vs = [l[uv_layer].uv.y for l in face.loops]
                    umin, umax = min(us), max(us)
                    vmin, vmax = min(vs), max(vs)
                    ur = max(umax - umin, 1e-5)
                    vr = max(vmax - vmin, 1e-5)
                    for l in face.loops:
                        nu = (l[uv_layer].uv.x - umin) / ur
                        nv = (l[uv_layer].uv.y - vmin) / vr
                        l[uv_layer].uv = (u0 + nu * du, v_bot + nv * dv)
                elif mode == "rect":
                    for l in face.loops:
                        lu = max(0.0, min(1.0, l[uv_layer].uv.x))
                        lv = max(0.0, min(1.0, l[uv_layer].uv.y))
                        l[uv_layer].uv = (u0 + lu * du, v_bot + lv * dv)
                elif mode == "tile":
                    # Preserve world-scale Box UVs cleanly for seamlessly tileable Normal+ORM PBR!
                    pass

            bm.to_mesh(mesh_copy)
            bm.free()
            # Canonicalize UV layer name on Mesh (writable!) so bpy.ops.object.join() ALWAYS merges into 1 UVMap!
            if len(mesh_copy.uv_layers) > 0:
                mesh_copy.uv_layers[0].name = "UVMap"
                while len(mesh_copy.uv_layers) > 1:
                    mesh_copy.uv_layers.remove(mesh_copy.uv_layers[-1])
                mesh_copy.uv_layers[0].active = True
                mesh_copy.uv_layers[0].active_render = True
            mesh_copy.materials.clear()
            for om in used_opt_list:
                mesh_copy.materials.append(opt_mats[om])
            mesh_copy.update()

            t_obj = bpy.data.objects.new(f"{out_name}_tmp_{idx}", mesh_copy)
            col_exp.objects.link(t_obj)
            temp_objs.append(t_obj)

        if not temp_objs:
            continue

        bpy.ops.object.select_all(action="DESELECT")
        for t in temp_objs:
            t.select_set(True)
        bpy.context.view_layer.objects.active = temp_objs[0]
        if len(temp_objs) > 1:
            bpy.ops.object.join()
        merged = bpy.context.view_layer.objects.active
        merged.name = out_name
        merged.data.name = out_name + "_Mesh"
        merged.location = piv_w
        merged.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
        merged.scale = Vector((1.0, 1.0, 1.0))
        assert len(merged.data.uv_layers) == 1 and merged.data.uv_layers[0].name == "UVMap", (
            f"UV layer mismatch on {out_name}: {[u.name for u in merged.data.uv_layers]}"
        )
        merged.data.uv_layers[0].active_render = True
        while len(merged.data.materials) > 0 and merged.data.materials[-1] is None:
            merged.data.materials.pop()
        exported_objs.append(merged)

    # Export LOD0 WebP GLB!
    bpy.ops.object.select_all(action="DESELECT")
    for obj in exported_objs:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="WEBP",
        export_image_quality=88,
    )
    bpy.ops.object.select_all(action="DESELECT")

    # Build clean LOD1 (~46% tris, preserving UV seams & material boundaries) + optional LOD1 GLB!
    col_lod1 = get_col("COL_LOD1")
    lod1_objs = []
    for obj in exported_objs:
        lod_mesh = obj.data.copy()
        lod_name = obj.name + "_LOD1"
        lod_mesh.name = lod_name + "_Mesh"
        lod_obj = bpy.data.objects.new(lod_name, lod_mesh)
        lod_obj.location = obj.location.copy()
        col_lod1.objects.link(lod_obj)
        if obj.name in ("SM_Cockpit_Static", "SM_Cockpit_CaptainChair", "SM_Cockpit_RearPedestals", "SM_Cockpit_WingConsoles"):
            dec = lod_obj.modifiers.new("Decimate_LOD1", "DECIMATE")
            dec.decimate_type = "COLLAPSE"
            dec.ratio = 0.46
            dec.use_collapse_triangulate = True
            dec.delimit = {"MATERIAL", "SEAM", "SHARP"}
            bpy.context.view_layer.objects.active = lod_obj
            lod_obj.select_set(True)
            bpy.ops.object.modifier_apply(modifier="Decimate_LOD1")
            lod_obj.select_set(False)
            lod_obj.data.validate(verbose=False)
        lod1_objs.append(lod_obj)

    if lod1_glb_path:
        bpy.ops.object.select_all(action="DESELECT")
        for o in lod1_objs:
            o.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=lod1_glb_path,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_materials="EXPORT",
            export_texcoords=True,
            export_normals=True,
            export_image_format="WEBP",
            export_image_quality=86,
        )
        bpy.ops.object.select_all(action="DESELECT")
    col_lod1.hide_viewport = True
    col_lod1.hide_render = True

    # Build simple collision proxies in COL_Collision
    _build_collision_proxies(mat=opt_mats["Mat_Opt_PBR"])

    # Viewport Turbo Mode: display ONLY the 4 ultra-fast atlased meshes in Blender viewport/render!
    if activate_viewport_turbo:
        col_exp.hide_viewport = False
        col_exp.hide_render = False
        for c in src_cols:
            c.hide_viewport = True
            c.hide_render = True
    else:
        col_exp.hide_viewport = True
        col_exp.hide_render = True

    # Purge dead reference JPEGs from .blend
    _purge_unused_reference_images()

    total_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in exported_objs)
    total_mats = sum(len(o.data.materials) for o in exported_objs)
    lod1_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in lod1_objs)
    print(f"EXPORTED_OPT_GLB_LOD0 -> {glb_path} ({os.path.getsize(glb_path) / 1024:.1f} KB, meshes={len(exported_objs)}, tris={total_tris}, draw_calls={total_mats})")
    if lod1_glb_path:
        print(f"EXPORTED_OPT_GLB_LOD1 -> {lod1_glb_path} ({os.path.getsize(lod1_glb_path) / 1024:.1f} KB, meshes={len(lod1_objs)}, tris={lod1_tris})")
    return exported_objs


def consolidate_and_export_glb(glb_path, export_groups: dict[str, list[str]], build_export_col: bool = True):
    """Build a game-ready consolidated EXPORT_GLB collection using native evaluated mesh copy + join
    (preserves 100% of material slots, UVs, WeightedNormals, zero ngons, zero doubled verts, zero unapplied transforms,
    cutting Godot draw calls 42x from 510 -> 12!) and export glTF 2.0 (.glb).
    """
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)
    old_exp = bpy.data.collections.get("EXPORT_GLB")
    if old_exp:
        for obj in list(old_exp.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(old_exp)

    col_exp = get_col("EXPORT_GLB")
    depsgraph = bpy.context.evaluated_depsgraph_get()
    exported_objs = []

    for out_name, col_or_prefix_list in export_groups.items():
        src_meshes = []
        for obj in bpy.data.objects:
            if obj.type != "MESH":
                continue
            if any(c.name == "EXPORT_GLB" for c in obj.users_collection):
                continue
            in_group = False
            for rule in col_or_prefix_list:
                if rule.startswith("COL:"):
                    cname = rule[4:]
                    if any(c.name == cname for c in obj.users_collection):
                        in_group = True
                        break
                elif obj.name.startswith(rule):
                    in_group = True
                    break
            if in_group:
                src_meshes.append(obj)

        if not src_meshes:
            continue

        temp_objs = []
        for idx, src in enumerate(src_meshes):
            eval_obj = src.evaluated_get(depsgraph)
            mesh_copy = bpy.data.meshes.new_from_object(eval_obj, preserve_all_data_layers=True, depsgraph=depsgraph)
            if len(mesh_copy.polygons) == 0:
                bpy.data.meshes.remove(mesh_copy)
                continue
            # Ensure every mesh copy carries its source materials explicitly
            if len(mesh_copy.materials) == 0 and len(src.data.materials) > 0:
                for m in src.data.materials:
                    if m is not None:
                        mesh_copy.materials.append(m)

            # Bake world transform directly into vertices + triangulate >4-gons + ensure UVs + clean doubles!
            bm = bmesh.new()
            bm.from_mesh(mesh_copy)
            bmesh.ops.transform(bm, matrix=src.matrix_world, verts=bm.verts)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00012)
            if not bm.loops.layers.uv:
                _assign_box_uvs(bm, scale=1.0)
            ngons = [f for f in bm.faces if len(f.verts) > 4]
            if ngons:
                bmesh.ops.triangulate(bm, faces=ngons)
            bm.to_mesh(mesh_copy)
            bm.free()
            mesh_copy.update()

            t_obj = bpy.data.objects.new(f"{out_name}_tmp_{idx}", mesh_copy)
            col_exp.objects.link(t_obj)
            temp_objs.append(t_obj)

        if not temp_objs:
            continue

        bpy.ops.object.select_all(action="DESELECT")
        for t in temp_objs:
            t.select_set(True)
        bpy.context.view_layer.objects.active = temp_objs[0]
        if len(temp_objs) > 1:
            bpy.ops.object.join()
        merged = bpy.context.view_layer.objects.active
        merged.name = out_name
        merged.data.name = out_name + "_Mesh"
        while len(merged.data.materials) > 0 and merged.data.materials[-1] is None:
            merged.data.materials.pop()
        exported_objs.append(merged)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in exported_objs:
        obj.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="AUTO",
    )
    bpy.ops.object.select_all(action="DESELECT")

    col_exp.hide_viewport = True
    col_exp.hide_render = True
    if not build_export_col:
        for obj in list(col_exp.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(col_exp)

    total_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in exported_objs)
    total_mats = sum(len(o.data.materials) for o in exported_objs)
    print(f"EXPORTED_CONSOLIDATED_GLB -> {glb_path} ({os.path.getsize(glb_path) / 1024:.1f} KB, meshes={len(exported_objs)}, tris={total_tris}, mat_slots={total_mats})")
    return exported_objs


def add_greeble_alcove(prefix, center_pos, width, height, depth, normal_dir, mats, col):
    """Build a film-accurate deep shadowed recessed industrial conduit bay (dark gunmetal framing,
    pipes, relays — authentic `rkyv_wide_135s` & `ep49_66s`, ZERO bright silver rack or garish blue box!).
    """
    cx, cy, cz = center_pos
    sign = -1.0 if normal_dir == "-Y" else 1.0
    # Deep matte-black recessed backing cavity
    add_box(f"{prefix}_Back", (width, 0.03, height), (cx, cy - sign * depth * 0.48, cz), mats["black_matte"], col, bevel_w=0.003)
    # Dark gunmetal recessed channel bezel strips
    ft = 0.036
    add_box(f"{prefix}_FrameT", (width + ft * 2, depth, ft), (cx, cy, cz + height * 0.5 + ft * 0.5), mats["wall_dark"], col, bevel_w=0.005)
    add_box(f"{prefix}_FrameB", (width + ft * 2, depth, ft), (cx, cy, cz - height * 0.5 - ft * 0.5), mats["wall_dark"], col, bevel_w=0.005)
    add_box(f"{prefix}_FrameL", (ft, depth - 0.002, height + 0.002), (cx - width * 0.5 - ft * 0.5, cy, cz), mats["wall_dark"], col, bevel_w=0.005)
    add_box(f"{prefix}_FrameR", (ft, depth - 0.002, height + 0.002), (cx + width * 0.5 + ft * 0.5, cy, cz), mats["wall_dark"], col, bevel_w=0.005)

    # Dark industrial horizontal conduit pipes & copper hydraulic line tucked deep inside shadow bay
    for k, rz in enumerate((-0.28, -0.05, 0.18, 0.34)):
        r = 0.015 if k % 2 == 0 else 0.010
        m = mats["console_body"] if k in (0, 3) else (mats["greeble_copper"] if k == 2 else mats["chrome"])
        add_cyl(
            f"{prefix}_PipeH{k}", r, width * 0.94,
            (cx, cy - sign * depth * 0.24, cz + rz * height),
            m, col, rot_deg=(0.0, 90.0, 0.0), verts=10, bevel_w=0.001,
        )
    # Dark shadowed junction relays & manifold ribs
    for k, rx in enumerate((-0.34, -0.10, 0.14, 0.36)):
        bw = 0.12 if k % 2 == 0 else 0.085
        bh = height * (0.48 if k % 2 == 0 else 0.36)
        add_box(
            f"{prefix}_Relay{k}", (bw, depth * 0.42, bh),
            (cx + rx * width, cy - sign * depth * 0.22, cz + (0.05 if k % 2 else -0.06) * height),
            mats["console_body"] if k % 2 == 0 else mats["wall_dark"], col, bevel_w=0.004,
        )
    add_cyl(
        f"{prefix}_Valve", 0.042, 0.026,
        (cx + 0.28 * width, cy - sign * depth * 0.14, cz + 0.10 * height),
        mats["console_body"], col, rot_deg=(90.0, 0.0, 0.0), verts=10, bevel_w=0.002,
    )
