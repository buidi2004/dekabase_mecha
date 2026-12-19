#!/usr/bin/env python3
"""Pass 2.5 — Film-Authentic 5-Floor Walkable Interior for DekaBase HQ Form 1 (68.0 m 1:1):
  Directly calibrated against real Tokusou Sentai Dekaranger / Power Rangers S.P.D. studio sets
  saved in `references/hq_interior/rangerarchive_base_sheet.jpg` & `film_interior_reference_sheet.jpg`:
  - True world-metric box-projected UVs + PBR Albedo & Normal maps (alloy panel seams, ribbed
    steel bulkheads, slotted metallic deck grating, concrete-steel hangar deck, backlit keyboards).
  - Signature S.P.D. corridors (`SPD Base.jpg` #13): chamfered octagonal arch portals, Toei S.P.D.
    Police Shield wall plaques, 2-tier ice-blue wall light alcoves, transverse steel ceiling ribs.
  - F1 (0.02m, H=10.5m): Grand Security Atrium + Diagonal Steel Space-Frame Truss Arches + Twin
    DekaMachine Launch Bay Blast Doors + Sculpted PatStriker #01 & PatGyra #02 parked on hydraulic
    lift platforms + 3 Ground Small Entry Doors (Front Double-Bay, Canyon Airlock, Rear Hub Gate).
  - F2 (12.0m, H=6.5m): Swan Shiratori's Lab (Bio-Scan Cylinder Pod, Mainframe Server Racks,
    Backlit Diagnostic Benches) + Caged Twin Anubicium Reactor Cores + 10m Observation Glass Window.
  - F3 (28.0m, H=8.0m): Film-Authentic Toei/S.P.D. DekaRoom Command Center (#1, #2, #11, #15, #22):
      * 3 Sculpted Curved-Wrap Angled Ribbed Console Bays w/ Backlit Cobalt Louver Columns & Neon
        'S.P.D.' Arch Headers + Raised Glowing-Recess Bay Steps + Backlit Keyboards & Multi-Monitors
      * Iconic Central Octagonal Holographic Briefing Table w/ 3D Floating Hologram City Projection
      * 5 Color-Coded Dekaranger Swivel Chairs & Stations + Overhead Octagonal Command Ceiling Ring
      * Twin Mezzanine Steel Catwalks + 5 Illuminated Octagonal Deployment Chute Ports (#8/#12/#22)!
  - F4 (40.0m, H=7.5m): Grand Sapphire Atrium Observation Deck (#20 SPD Base 6) w/ overhead S.P.D.
    banner, 4 chamfered glass piers, 4 tactical radar consoles & flanking S.P.D. lounge clusters.
  - F5 (48.02m, H=3.6m): 3.75m Grand Concourse w/ S.P.D. light alcoves & chamfered octagonal airlock
    portal docked flush to `dekabase_cockpit.glb` (smooth 20-deg cockpit dais ramp, zero snags!).
  - ZERO-BUG 3.10m Open-Atrium Switchback Staircase (25.46 deg, Exact Flush Wedge Colliders) &
    4.04m Oversized Panoramic Glass Turbolift (paired with 5 independent Godot safety floor gates).

Run headlessly:
    blender --background --python-exit-code 1 --python tools/build_dekabase_hq_interior.py
"""

import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

ROOT = "/home/buidi/Documents/dekabase_mecha"
sys.path.insert(0, os.path.join(ROOT, "tools"))
import blender_mecha_lib as lib
import hq_interior_film_props as film_props

TEX_INT_DIR = os.path.join(ROOT, "assets", "textures", "hq_interior")
BLEND_OUT = os.path.join(ROOT, "blender", "dekabase_hq_interior.blend")
GLB_OUT = os.path.join(ROOT, "assets", "models", "dekabase_hq_interior.glb")
MANIFEST_OUT = os.path.join(ROOT, "assets", "models", "dekabase_hq_interior_manifest.json")

FLOOR_ZS = {
    "B1": -11.20,
    "F1": 0.02,
    "F2": 12.00,
    "F3": 28.00,
    "F4": 40.00,
    "F5": 48.02,
}

# Spacious Pass 2 Vertical Cores (verified inside expanded 30.8m HQ shell with >= 1.3m margin!)
STAIR_X0, STAIR_X1 = -12.00, -5.00
STAIR_Y0, STAIR_Y1 = +4.20, +11.60
ELEV_X0, ELEV_X1 = +7.40, +11.80
ELEV_Y0, ELEV_Y1 = +7.20, +11.60
ELEV_CX = 0.5 * (ELEV_X0 + ELEV_X1)  # +9.60
ELEV_CY = 0.5 * (ELEV_Y0 + ELEV_Y1)  # +9.40


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.engine = "CYCLES"
    scene.view_settings.view_transform = "AgX"


def make_emissive_tex_mat(name, fname, emit_strength=1.45, roughness=0.22, metallic=0.05, alpha=1.0):
    p = os.path.join(TEX_INT_DIR, fname)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if os.path.exists(p):
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(p, check_existing=True)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if emit_strength > 0.0:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit_strength
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    mat.use_fake_user = True
    return mat


def get_gltf_material_output_group():
    """Return or create the standard Blender 4.x `glTF Material Output` node group for native glTF AO export."""
    grp = bpy.data.node_groups.get("glTF Material Output")
    if grp is None:
        grp = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        grp.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return grp


def make_textured_pbr(name, albedo_fname, normal_fname=None, orm_fname=None, metallic=0.22, roughness=0.34, normal_strength=0.90):
    """Build a genuine glTF 2.0 ORM PBR material (Albedo + Normal + R:AO / G:Roughness / B:Metallic)."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    p_alb = os.path.join(TEX_INT_DIR, albedo_fname)
    if os.path.exists(p_alb):
        t_alb = nt.nodes.new("ShaderNodeTexImage")
        t_alb.image = bpy.data.images.load(p_alb, check_existing=True)
        nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    if orm_fname:
        p_orm = os.path.join(TEX_INT_DIR, orm_fname)
        if os.path.exists(p_orm):
            t_orm = nt.nodes.new("ShaderNodeTexImage")
            img_o = bpy.data.images.load(p_orm, check_existing=True)
            img_o.colorspace_settings.name = "Non-Color"
            t_orm.image = img_o
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
            nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
            nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
            gltf_out = nt.nodes.new("ShaderNodeGroup")
            gltf_out.node_tree = get_gltf_material_output_group()
            nt.links.new(sep.outputs["Red"], gltf_out.inputs["Occlusion"])
    if normal_fname:
        p_nrm = os.path.join(TEX_INT_DIR, normal_fname)
        if os.path.exists(p_nrm):
            t_nrm = nt.nodes.new("ShaderNodeTexImage")
            img_n = bpy.data.images.load(p_nrm, check_existing=True)
            img_n.colorspace_settings.name = "Non-Color"
            t_nrm.image = img_n
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = normal_strength
            nt.links.new(t_nrm.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    mat.use_fake_user = True
    return mat


def make_simple_pbr(name, col, metallic=0.1, roughness=0.35, emit=None, emit_s=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*col, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emit is not None and emit_s > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_s
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    mat.use_fake_user = True
    return mat


def create_interior_materials():
    return {
        # --- PBR ARCHITECTURAL MATERIALS (Albedo + Normal + glTF ORM -> Cinema Reflections & Contact AO!) ---
        "wall_white":   make_textured_pbr("Mat_Int_WallPanel",     "tex_pbr_wall_panel.png",     "tex_pbr_wall_panel_nrm.png",     "tex_pbr_wall_panel_orm.png",     normal_strength=0.95),
        "wall_steel":   make_textured_pbr("Mat_Int_SteelBulkhead", "tex_pbr_steel_bulkhead.png", "tex_pbr_steel_bulkhead_nrm.png", "tex_pbr_steel_bulkhead_orm.png", normal_strength=1.10),
        "floor_light":  make_textured_pbr("Mat_Int_FloorGrid",     "tex_pbr_floor_grid.png",     "tex_pbr_floor_grid_nrm.png",     "tex_pbr_floor_grid_orm.png",     normal_strength=1.00),
        "floor_hangar": make_textured_pbr("Mat_Int_HangarDeck",    "tex_pbr_hangar_deck.png",    "tex_pbr_hangar_deck_nrm.png",    "tex_pbr_hangar_deck_orm.png",    normal_strength=0.90),

        # --- METALS, TRIM, GLASS & CALIBRATED FILM GLOW ACCENTS (Zero Blowout!) ---
        "wall_dark":    make_simple_pbr("Mat_Int_WallDark",    (0.08, 0.11, 0.16), metallic=0.48, roughness=0.34),
        "floor_dark":   make_simple_pbr("Mat_Int_FloorDark",   (0.11, 0.14, 0.20), metallic=0.38, roughness=0.24),
        "spd_cobalt":   make_simple_pbr("Mat_Int_SPDCobalt",   (0.05, 0.24, 0.66), metallic=0.38, roughness=0.22),
        "spd_navy":     make_simple_pbr("Mat_Int_SPDNavy",     (0.03, 0.07, 0.18), metallic=0.38, roughness=0.20),
        "chrome":       make_simple_pbr("Mat_Int_Chrome",      (0.82, 0.86, 0.92), metallic=0.92, roughness=0.14),
        "alloy_dark":   make_simple_pbr("Mat_Int_AlloyDark",   (0.24, 0.27, 0.32), metallic=0.88, roughness=0.22),
        "gold_trim":    make_simple_pbr("Mat_Int_GoldTrim",    (0.90, 0.70, 0.14), metallic=0.86, roughness=0.20),
        "tire_rubber":  make_simple_pbr("Mat_Int_TireRubber",  (0.04, 0.05, 0.07), metallic=0.04, roughness=0.78),
        "vehicle_white":make_simple_pbr("Mat_Int_VehWhite",    (0.92, 0.94, 0.97), metallic=0.28, roughness=0.14),
        "vehicle_red":  make_simple_pbr("Mat_Int_VehRed",      (0.84, 0.06, 0.06), metallic=0.36, roughness=0.14),
        "vehicle_blue": make_simple_pbr("Mat_Int_VehBlue",     (0.07, 0.32, 0.84), metallic=0.40, roughness=0.15),
        "safety_amber": make_simple_pbr("Mat_Int_Amber",       (0.96, 0.64, 0.06), metallic=0.14, roughness=0.26, emit=(1.0, 0.68, 0.10), emit_s=1.15),
        "led_cyan":     make_simple_pbr("Mat_Int_LEDCyan",     (0.20, 0.84, 1.00), metallic=0.05, roughness=0.12, emit=(0.22, 0.86, 1.00), emit_s=1.75),
        "led_cobalt":   make_simple_pbr("Mat_Int_LEDCobalt",   (0.12, 0.42, 1.00), metallic=0.05, roughness=0.14, emit=(0.16, 0.50, 1.00), emit_s=1.85),
        "led_ice":      make_simple_pbr("Mat_Int_LEDIce",      (0.72, 0.90, 1.00), metallic=0.00, roughness=0.14, emit=(0.74, 0.92, 1.00), emit_s=1.65),
        "led_white":    make_simple_pbr("Mat_Int_LEDWhite",    (0.94, 0.97, 1.00), metallic=0.00, roughness=0.15, emit=(0.95, 0.98, 1.00), emit_s=1.85),
        "led_green":    make_simple_pbr("Mat_Int_LEDGreen",    (0.14, 0.96, 0.50), metallic=0.05, roughness=0.15, emit=(0.16, 0.98, 0.52), emit_s=1.80),
        "led_red":      make_simple_pbr("Mat_Int_LEDRed",      (0.96, 0.14, 0.10), metallic=0.05, roughness=0.16, emit=(1.00, 0.16, 0.10), emit_s=2.00),
        "glass_clear":  make_simple_pbr("Mat_Int_GlassClear",  (0.45, 0.80, 0.96), metallic=0.10, roughness=0.05, alpha=0.22),
        "glass_tint":   make_simple_pbr("Mat_Int_GlassTint",   (0.08, 0.24, 0.46), metallic=0.22, roughness=0.06, alpha=0.44),
        "holo_cyan":    make_simple_pbr("Mat_Int_HoloCyan",    (0.16, 0.88, 1.00), metallic=0.00, roughness=0.10, emit=(0.20, 0.92, 1.00), emit_s=1.55, alpha=0.50),
        "col_proxy":    make_simple_pbr("Mat_Int_ColProxy",    (0.20, 0.80, 0.30), metallic=0.00, roughness=0.90),

        # --- 5 DEKARANGER SIGNATURE ACCENTS ---
        "r_red":        make_simple_pbr("Mat_Int_RangerRed",    (0.88, 0.10, 0.10), metallic=0.25, roughness=0.22, emit=(0.92, 0.12, 0.10), emit_s=0.65),
        "r_blue":       make_simple_pbr("Mat_Int_RangerBlue",   (0.10, 0.45, 0.96), metallic=0.25, roughness=0.22, emit=(0.14, 0.52, 1.00), emit_s=0.65),
        "r_green":      make_simple_pbr("Mat_Int_RangerGreen",  (0.10, 0.78, 0.34), metallic=0.25, roughness=0.22, emit=(0.12, 0.84, 0.38), emit_s=0.65),
        "r_yellow":     make_simple_pbr("Mat_Int_RangerYellow", (0.96, 0.78, 0.08), metallic=0.25, roughness=0.22, emit=(0.98, 0.80, 0.10), emit_s=0.65),
        "r_pink":       make_simple_pbr("Mat_Int_RangerPink",   (0.94, 0.34, 0.68), metallic=0.25, roughness=0.22, emit=(0.96, 0.38, 0.72), emit_s=0.65),

        # --- CRISP FILM DISPLAYS, CONSOLES, SHIELDS & WAYFINDING SIGNAGE ---
        "tex_emblem":     make_emissive_tex_mat("Mat_Int_TexEmblem",     "tex_int_spd_floor_emblem.png", emit_strength=0.20, roughness=0.24),
        "tex_entry":      make_emissive_tex_mat("Mat_Int_TexEntry",      "tex_int_door_sign_entry.png",  emit_strength=1.65),
        "tex_cutaway":    make_emissive_tex_mat("Mat_Int_TexCutaway",    "tex_int_cutaway_map.png",      emit_strength=1.40),
        "tex_radar":      make_emissive_tex_mat("Mat_Int_TexRadar",      "tex_int_tactical_screen.png",  emit_strength=1.55),
        "tex_dekaroom":   make_emissive_tex_mat("Mat_Int_TexDekaRoom",   "tex_int_dekaroom_wide.png",    emit_strength=1.55),
        "tex_way_both":   make_emissive_tex_mat("Mat_Int_TexWayBoth",    "tex_int_way_both.png",         emit_strength=1.65),
        "tex_way_stairs": make_emissive_tex_mat("Mat_Int_TexWayStairs",  "tex_int_way_stairs.png",       emit_strength=1.70),
        "tex_way_elev":   make_emissive_tex_mat("Mat_Int_TexWayElev",    "tex_int_way_elevator.png",     emit_strength=1.70),
        "tex_way_cockpit":make_emissive_tex_mat("Mat_Int_TexWayCockpit", "tex_int_way_cockpit.png",      emit_strength=1.75),
        "tex_hangar":     make_emissive_tex_mat("Mat_Int_TexHangar",     "tex_int_hangar_sign.png",      emit_strength=1.55),
        "tex_swan_lab":   make_emissive_tex_mat("Mat_Int_TexSwanLab",    "tex_int_swan_lab_sign.png",    emit_strength=1.55),
        "tex_elev_panel": make_emissive_tex_mat("Mat_Int_TexElevPanel",  "tex_int_elev_panel.png",       emit_strength=1.55),
        "tex_F1":         make_emissive_tex_mat("Mat_Int_TexF1",         "tex_int_floor_F1.png",         emit_strength=1.55),
        "tex_F2":         make_emissive_tex_mat("Mat_Int_TexF2",         "tex_int_floor_F2.png",         emit_strength=1.55),
        "tex_F3":         make_emissive_tex_mat("Mat_Int_TexF3",         "tex_int_floor_F3.png",         emit_strength=1.55),
        "tex_F4":         make_emissive_tex_mat("Mat_Int_TexF4",         "tex_int_floor_F4.png",         emit_strength=1.55),
        "tex_F5":         make_emissive_tex_mat("Mat_Int_TexF5",         "tex_int_floor_F5.png",         emit_strength=1.70),
        "tex_console":    make_emissive_tex_mat("Mat_Int_TexConsole",    "tex_pbr_console_keys.png",     emit_strength=1.15, roughness=0.26, metallic=0.25),
        "tex_spd_arch":   make_emissive_tex_mat("Mat_Int_TexSpdArch",    "tex_int_spd_arch_logo.png",    emit_strength=1.45),
        "tex_spd_shield": make_emissive_tex_mat("Mat_Int_TexSpdShield",  "tex_int_spd_shield_wall.png",  emit_strength=0.40, roughness=0.22, metallic=0.52),
        "tex_holo_table": make_emissive_tex_mat("Mat_Int_TexHoloTable",  "tex_int_holo_table.png",       emit_strength=1.15, roughness=0.08, metallic=0.05),
        "tex_blastdoor":  make_emissive_tex_mat("Mat_Int_TexBlastDoor",  "tex_int_hangar_blastdoor.png", emit_strength=0.15, roughness=0.42, metallic=0.45),
        # --- PASS 4 FILM-SET MURALS, DROP MONITORS, ARMORY LOCKERS, BIOSCAN & LOUNGE ---
        "foliage":        make_simple_pbr("Mat_Int_Foliage", (0.08, 0.34, 0.14), metallic=0.02, roughness=0.58),
        "tex_e012_wall":  make_emissive_tex_mat("Mat_Int_TexEp49Wall",   "tex_int_e012_wall_spd.png",    emit_strength=0.12, roughness=0.36, metallic=0.22),
        "tex_drop_mon":   make_emissive_tex_mat("Mat_Int_TexDropMon",    "tex_int_drop_monitor.png",     emit_strength=1.45),
        "tex_armory":     make_emissive_tex_mat("Mat_Int_TexArmory",     "tex_int_armory_locker.png",    emit_strength=1.25),
        "tex_floor_spd":  make_emissive_tex_mat("Mat_Int_TexFloorSpd",   "tex_int_floor_spd_stencil.png",emit_strength=0.18, roughness=0.22, metallic=0.48),
        "tex_bioscan":    make_emissive_tex_mat("Mat_Int_TexBioScan",    "tex_int_bioscan_holo.png",     emit_strength=1.55, roughness=0.10, alpha=0.62),
        "tex_arcade":     make_emissive_tex_mat("Mat_Int_TexArcade",     "tex_int_arcade_sim.png",       emit_strength=1.55),
        "tex_detention":  make_emissive_tex_mat("Mat_Int_TexDetention",  "tex_int_detention_sign.png",   emit_strength=1.65),
        "tex_bay_roster": make_emissive_tex_mat("Mat_Int_TexBayRoster",  "tex_int_bay_roster.png",       emit_strength=1.50),
        "tex_swat_armory":make_emissive_tex_mat("Mat_Int_TexSwatArmory", "tex_int_swat_armory.png",      emit_strength=1.25),
        "tex_murphy":     make_emissive_tex_mat("Mat_Int_TexMurphy",     "tex_int_murphy_kennel.png",    emit_strength=1.40),
        "tex_refresh_bar":make_emissive_tex_mat("Mat_Int_TexRefreshBar", "tex_int_refreshment_bar.png",  emit_strength=1.40),
        "tex_bridge_rdy": make_emissive_tex_mat("Mat_Int_TexBridgeRdy",  "tex_int_bridge_ready.png",     emit_strength=1.50),
        "vol_beam_cyan":  make_simple_pbr("Mat_Int_VolBeamCyan", (0.28, 0.86, 1.00), metallic=0.0, roughness=0.9, emit=(0.28, 0.86, 1.00), emit_s=0.85, alpha=0.075),
        "vol_beam_warm":  make_simple_pbr("Mat_Int_VolBeamWarm", (0.98, 0.90, 0.72), metallic=0.0, roughness=0.9, emit=(0.98, 0.90, 0.72), emit_s=0.75, alpha=0.065),
        # --- SUB-LEVEL B1 VAULTED DEKAMACHINE HANGAR (`lfel_003..008` 1:1!) ---
        "b1_gloss_deck":  make_simple_pbr("Mat_Int_B1GlossDeck", (0.20, 0.23, 0.27), metallic=0.38, roughness=0.05),
        "b1_tungsten":    make_simple_pbr("Mat_Int_B1Tungsten",  (1.00, 0.84, 0.48), metallic=0.00, roughness=0.15, emit=(1.00, 0.82, 0.42), emit_s=3.40),
        "tex_B1":         make_emissive_tex_mat("Mat_Int_TexB1",       "tex_int_floor_B1.png", emit_strength=1.40),
        "tex_b1_spd_mono":make_emissive_tex_mat("Mat_Int_TexB1SpdMono","tex_b1_spd_mono.png",  emit_strength=0.18, roughness=0.28, metallic=0.58),
        "tex_b1_1":       make_emissive_tex_mat("Mat_Int_TexB1_1",     "tex_b1_bay_1.png",     emit_strength=0.04, roughness=0.06, metallic=0.30),
        "tex_b1_2":       make_emissive_tex_mat("Mat_Int_TexB1_2",     "tex_b1_bay_2.png",     emit_strength=0.04, roughness=0.06, metallic=0.30),
        "tex_b1_3":       make_emissive_tex_mat("Mat_Int_TexB1_3",     "tex_b1_bay_3.png",     emit_strength=0.04, roughness=0.06, metallic=0.30),
        "tex_b1_4":       make_emissive_tex_mat("Mat_Int_TexB1_4",     "tex_b1_bay_4.png",     emit_strength=0.04, roughness=0.06, metallic=0.30),
        "tex_b1_5":       make_emissive_tex_mat("Mat_Int_TexB1_5",     "tex_b1_bay_5.png",     emit_strength=0.04, roughness=0.06, metallic=0.30),
    }


def apply_metric_box_uv(obj, tile_m=2.6):
    """Apply clean, zero-stretch world-metric cubic UV projection so every PBR wall panel,
    slotted steel floor tile, and bulkhead seam renders razor-sharp in Godot 4.8 Vulkan!
    """
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    inv = 1.0 / max(0.1, tile_m)
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv].uv = (co.x * inv, co.y * inv)
            elif ax >= ay and ax >= az:
                loop[uv].uv = (co.y * inv, co.z * inv)
            else:
                loop[uv].uv = (co.x * inv, co.z * inv)
    bm.to_mesh(me)
    bm.free()


def add_uv_box(name, size, loc, mat, col, rot_deg=(0.0, 0.0, 0.0), bevel_w=0.0, tile_m=2.6):
    obj = lib.add_box(name, size, loc, mat, col, rot_deg=rot_deg, bevel_w=bevel_w, bevel_seg=1)
    apply_metric_box_uv(obj, tile_m=tile_m)
    return obj


def add_batched_boxes(name, box_specs, mat, col, tile_m=2.6):
    """Fast pure-bmesh multi-box builder (0 bpy.ops overhead -> 100x faster for X-truss towers & pin-light strings!)."""
    if not box_specs:
        return None
    from mathutils import Euler, Matrix
    bm = bmesh.new()
    for sp in box_specs:
        sz, loc = sp[0], sp[1]
        rot_deg = sp[2] if len(sp) > 2 else (0.0, 0.0, 0.0)
        m_s = Matrix.Diagonal((sz[0], sz[1], sz[2], 1.0))
        m_r = Euler([math.radians(a) for a in rot_deg], "XYZ").to_matrix().to_4x4()
        m_t = Matrix.Translation(loc)
        bmesh.ops.create_cube(bm, size=1.0, matrix=m_t @ m_r @ m_s)
    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    obj.data.materials.append(mat)
    col.objects.link(obj)
    apply_metric_box_uv(obj, tile_m=tile_m)
    return obj


def add_col_box(name, size, loc, mat_col, col, rot_deg=(0.0, 0.0, 0.0)):
    obj = lib.add_box(name, size, loc, mat_col, col, rot_deg=rot_deg, bevel_w=0.0, bevel_seg=1)
    if not obj.data.uv_layers:
        obj.data.uv_layers.new(name="UVMap")
    return obj


def add_sign_quad(name, width, height, loc, normal_dir, mat, col, rot_deg=(0.0, 0.0, 0.0)):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    hw, hh = width * 0.5, height * 0.5
    if normal_dir == "-Y":
        pts = [(-hw, 0, -hh), (+hw, 0, -hh), (+hw, 0, +hh), (-hw, 0, +hh)]
    elif normal_dir == "+Y":
        pts = [(+hw, 0, -hh), (-hw, 0, -hh), (-hw, 0, +hh), (+hw, 0, +hh)]
    elif normal_dir == "-X":
        pts = [(0, +hw, -hh), (0, -hw, -hh), (0, -hw, +hh), (0, +hw, +hh)]
    elif normal_dir == "+X":
        pts = [(0, -hw, -hh), (0, +hw, -hh), (0, +hw, +hh), (0, -hw, +hh)]
    else:
        pts = [(-hw, -hh, 0), (+hw, -hh, 0), (+hw, +hh, 0), (-hw, +hh, 0)]
    vs = [bm.verts.new(p) for p in pts]
    f = bm.faces.new(vs)
    for loop, uvc in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv].uv = uvc
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    obj.location = Vector(loc)
    if any(abs(a) > 1e-4 for a in rot_deg):
        obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    lib.link_to_col(obj, col)
    return obj


def add_hanging_wayfinding_board(name, loc, width, height, mat_front, mat_back, mats, col, ceil_z):
    x, y, z = loc
    add_uv_box(f"{name}_Housing", (width + 0.14, 0.14, height + 0.14), (x, y, z), mats["wall_dark"], col)
    add_sign_quad(f"{name}_Front", width, height, (x, y - 0.08, z), "-Y", mat_front, col)
    add_sign_quad(f"{name}_Back",  width, height, (x, y + 0.08, z), "+Y", mat_back, col)
    rod_h = max(0.3, ceil_z - (z + height * 0.5 + 0.07))
    for sx in (-1.0, +1.0):
        add_uv_box(f"{name}_Rod_{sx:+.0f}", (0.06, 0.06, rod_h), (x + sx * (width * 0.38), y, z + height * 0.5 + 0.07 + rod_h * 0.5), mats["chrome"], col)


def add_octagonal_door_frame(name, cx, cy, z0, open_w, open_h, axis, mats, col, with_shield=True):
    """Authentic SPD Base.jpg (#13) chamfered octagonal S.P.D. bulkhead door frame + Shield plaque!"""
    hw = open_w * 0.5
    cham = 0.52
    if axis == "Y":
        # Opening faces along Y axis (frame spans X)
        for sx in (-1.0, +1.0):
            add_uv_box(f"{name}_Jamb_{sx:+.0f}", (0.28, 0.56, open_h + 0.35), (cx + sx * (hw + 0.14), cy, z0 + (open_h + 0.35) * 0.5), mats["wall_steel"], col)
            # Signature 45-degree chamfered top corner gussets!
            add_uv_box(f"{name}_Cham_{sx:+.0f}", (0.64, 0.52, 0.28), (cx + sx * (hw - 0.14), cy, z0 + open_h - 0.16), mats["chrome"], col, rot_deg=(0.0, sx * 45.0, 0.0))
        add_uv_box(f"{name}_Lint", (open_w + 0.56, 0.60, 0.36), (cx, cy, z0 + open_h + 0.18), mats["spd_cobalt"], col)
        if with_shield:
            add_sign_quad(f"{name}_ShieldF", 0.88, 0.88, (cx, cy - 0.33, z0 + open_h + 0.72), "-Y", mats["tex_spd_shield"], col)
            add_sign_quad(f"{name}_ShieldB", 0.88, 0.88, (cx, cy + 0.33, z0 + open_h + 0.72), "+Y", mats["tex_spd_shield"], col)
    else:
        # Opening faces along X axis (frame spans Y, e.g. F5 Cockpit Rolling Door!)
        for sy in (-1.0, +1.0):
            add_uv_box(f"{name}_Jamb_{sy:+.0f}", (0.44, 0.28, open_h + 0.35), (cx, cy + sy * (hw + 0.14), z0 + (open_h + 0.35) * 0.5), mats["wall_steel"], col)
            add_uv_box(f"{name}_Cham_{sy:+.0f}", (0.40, 0.52, 0.24), (cx, cy + sy * (hw - 0.12), z0 + open_h - 0.14), mats["chrome"], col, rot_deg=(-sy * 45.0, 0.0, 0.0))
        add_uv_box(f"{name}_Lint", (0.48, open_w + 0.56, 0.32), (cx, cy, z0 + open_h + 0.16), mats["spd_cobalt"], col)
        if with_shield:
            add_sign_quad(f"{name}_Shield", 0.84, 0.84, (cx - 0.26, cy, z0 + open_h + 0.78), "-X", mats["tex_spd_shield"], col)


def add_spd_corridor_ribs_and_lights(prefix, x_center, y_start, y_end, width, z0, ceil_h, mats, col, axis="Y", skip_upper_x_range=None):
    """Authentic SPD Base.jpg (#13) industrial corridor: stacked glowing ice-blue wall light alcoves
    + heavy structural transverse steel wall/ceiling rib frames every 2.4m!
    """
    hw = width * 0.5
    if axis == "Y":
        length = abs(y_end - y_start)
        ym_all = 0.5 * (y_start + y_end)
        for sx in (-1.0, +1.0):
            add_uv_box(f"{prefix}_Cove_{sx:+.0f}", (0.62, length + 0.2, 0.24), (x_center + sx * (hw - 0.26), ym_all, z0 + ceil_h - 0.28), mats["wall_steel"], col, rot_deg=(0.0, sx * 45.0, 0.0))
        n_bays = max(2, int(round(length / 2.4)))
        step = (y_end - y_start) / n_bays
        for i in range(n_bays + 1):
            yy = y_start + i * step
            add_uv_box(f"{prefix}_RibL_{i}", (0.24, 0.28, ceil_h), (x_center - hw + 0.12, yy, z0 + ceil_h * 0.5), mats["wall_steel"], col)
            add_uv_box(f"{prefix}_RibR_{i}", (0.24, 0.28, ceil_h), (x_center + hw - 0.12, yy, z0 + ceil_h * 0.5), mats["wall_steel"], col)
            add_uv_box(f"{prefix}_RibT_{i}", (width, 0.28, 0.24), (x_center, yy, z0 + ceil_h - 0.12), mats["wall_steel"], col)
            if i < n_bays:
                ym = yy + step * 0.5
                for sx in (-1.0, +1.0):
                    wx = x_center + sx * (hw - 0.08)
                    for tz in (1.48, 2.68):
                        if tz + 0.40 < ceil_h:
                            add_uv_box(f"{prefix}_Box_{i}_{sx:+.0f}_{tz:.1f}", (0.12, 1.46, 0.58), (wx, ym, z0 + tz), mats["wall_dark"], col)
                            add_uv_box(f"{prefix}_Led_{i}_{sx:+.0f}_{tz:.1f}", (0.14, 1.24, 0.36), (wx - sx * 0.02, ym, z0 + tz), mats["led_ice"], col)
    else:
        length = abs(y_end - y_start)
        xm_all = 0.5 * (y_start + y_end)
        for sy in (-1.0, +1.0):
            add_uv_box(f"{prefix}_Cove_{sy:+.0f}", (length + 0.2, 0.56, 0.22), (xm_all, x_center + sy * (hw - 0.22), z0 + ceil_h - 0.26), mats["wall_steel"], col, rot_deg=(-sy * 45.0, 0.0, 0.0))
        n_bays = max(2, int(round(length / 2.6)))
        step = (y_end - y_start) / n_bays
        for i in range(n_bays + 1):
            xx = y_start + i * step
            add_uv_box(f"{prefix}_RibT_{i}", (0.26, width, 0.22), (xx, x_center, z0 + ceil_h - 0.11), mats["wall_steel"], col)
            if i < n_bays:
                xm = xx + step * 0.5
                for tz in (1.36, 2.38):
                    if skip_upper_x_range is not None and tz > 1.9 and (skip_upper_x_range[0] <= xm <= skip_upper_x_range[1]):
                        continue
                    add_uv_box(f"{prefix}_Box_{i}_{tz:.1f}", (1.56, 0.10, 0.50), (xm, x_center - hw + 0.14, z0 + tz), mats["wall_dark"], col)
                    add_uv_box(f"{prefix}_Led_{i}_{tz:.1f}", (1.32, 0.12, 0.30), (xm, x_center - hw + 0.16, z0 + tz), mats["led_ice"], col)


def add_ergonomic_chair(name, loc, rot_z_deg, mat_accent, mats, col, col_col=None):
    """Sleek sculpted futuristic S.P.D. swivel command chair."""
    x, y, z = loc
    rad = math.radians(rot_z_deg)
    fx, fy = math.sin(rad), math.cos(rad)  # local +Y rotated by rot_z
    lib.add_cyl(f"{name}_Base", 0.30, 0.06, (x, y, z + 0.03), mats["chrome"], col, verts=12)
    lib.add_cyl(f"{name}_Stem", 0.06, 0.42, (x, y, z + 0.24), mats["wall_dark"], col, verts=10)
    add_uv_box(f"{name}_Seat", (0.54, 0.52, 0.10), (x, y, z + 0.48), mats["spd_navy"], col, rot_deg=(0, 0, rot_z_deg), bevel_w=0.02)
    add_uv_box(f"{name}_Back", (0.50, 0.10, 0.66), (x + fx * 0.22, y + fy * 0.22, z + 0.82), mats["wall_dark"], col, rot_deg=(0, 0, rot_z_deg), bevel_w=0.02)
    add_uv_box(f"{name}_Trim", (0.46, 0.12, 0.16), (x + fx * 0.22, y + fy * 0.22, z + 1.02), mat_accent, col, rot_deg=(0, 0, rot_z_deg))
    if col_col is not None:
        add_col_box(f"COL_{name}", (0.58, 0.58, 1.08), (x, y, z + 0.54), mats["col_proxy"], col_col, rot_deg=(0, 0, rot_z_deg))


def add_walkable_raised_deck(name, size_xy, height, center_xyz, yaw_deg, mat_col, col_fl, bevel_m=0.36):
    """Smooth ~21-deg beveled frustum deck collider so CharacterBody3D steps seamlessly onto raised podiums with 0 boot sinking!"""
    w, d = size_xy
    cx, cy, z0 = center_xyz
    hw_t, hd_t = max(0.2, w * 0.5), max(0.2, d * 0.5)
    hw_b, hd_b = hw_t + bevel_m, hd_t + bevel_m
    bm = bmesh.new()
    b0 = bm.verts.new((-hw_b, -hd_b, 0.0))
    b1 = bm.verts.new((+hw_b, -hd_b, 0.0))
    b2 = bm.verts.new((+hw_b, +hd_b, 0.0))
    b3 = bm.verts.new((-hw_b, +hd_b, 0.0))
    t0 = bm.verts.new((-hw_t, -hd_t, height))
    t1 = bm.verts.new((+hw_t, -hd_t, height))
    t2 = bm.verts.new((+hw_t, +hd_t, height))
    t3 = bm.verts.new((-hw_t, +hd_t, height))
    bm.faces.new((t0, t1, t2, t3))
    bm.faces.new((b3, b2, b1, b0))
    bm.faces.new((b0, b1, t1, t0))
    bm.faces.new((b1, b2, t2, t1))
    bm.faces.new((b2, b3, t3, t2))
    bm.faces.new((b3, b0, t0, t3))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name="UVMap")
    ob = bpy.data.objects.new(name, me)
    ob.location = Vector((cx, cy, z0))
    ob.rotation_euler = (0.0, 0.0, math.radians(yaw_deg))
    ob.data.materials.append(mat_col)
    lib.link_to_col(ob, col_fl)
    return ob


def add_stair_wedge_collider(name, x0, x1, ya, yb, za, zb, mat_col, col):
    thk = 0.24
    z_floor_min = FLOOR_ZS["B1"] - 0.12
    za_b = max(z_floor_min, za - thk)
    zb_b = max(z_floor_min, zb - thk)
    bm = bmesh.new()
    if ya < yb:
        t0 = bm.verts.new((x0, ya, za))
        t1 = bm.verts.new((x1, ya, za))
        t2 = bm.verts.new((x1, yb, zb))
        t3 = bm.verts.new((x0, yb, zb))
        b0 = bm.verts.new((x0, ya, za_b))
        b1 = bm.verts.new((x1, ya, za_b))
        b2 = bm.verts.new((x1, yb, zb_b))
        b3 = bm.verts.new((x0, yb, zb_b))
    else:
        t0 = bm.verts.new((x0, yb, zb))
        t1 = bm.verts.new((x1, yb, zb))
        t2 = bm.verts.new((x1, ya, za))
        t3 = bm.verts.new((x0, ya, za))
        b0 = bm.verts.new((x0, yb, zb_b))
        b1 = bm.verts.new((x1, yb, zb_b))
        b2 = bm.verts.new((x1, ya, za_b))
        b3 = bm.verts.new((x0, ya, za_b))
    bm.faces.new((t0, t1, t2, t3))
    bm.faces.new((b3, b2, b1, b0))
    bm.faces.new((b0, b1, t1, t0))
    bm.faces.new((b1, b2, t2, t1))
    bm.faces.new((b2, b3, t3, t2))
    bm.faces.new((b3, b0, t0, t3))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name="UVMap")
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(mat_col)
    lib.link_to_col(ob, col)
    return ob


def add_stair_rail_prism_collider(name, rail_x, half_w, ya, yb, za, zb, h_rail, mat_col, col):
    """Vertical-ended sheared prism guardrail collider strictly inside Y in [min(ya,yb), max(ya,yb)] -> ZERO landing overhang!"""
    x0, x1 = rail_x - half_w, rail_x + half_w
    z_floor_min = FLOOR_ZS["B1"] - 0.12
    if ya < yb:
        y0, y1, z0, z1 = ya, yb, za, zb
    else:
        y0, y1, z0, z1 = yb, ya, zb, za
    z0_b = max(z_floor_min, z0 - 0.14)
    z1_b = max(z_floor_min, z1 - 0.14)
    z0_t = z0 + h_rail
    z1_t = z1 + h_rail
    bm = bmesh.new()
    b0 = bm.verts.new((x0, y0, z0_b))
    b1 = bm.verts.new((x1, y0, z0_b))
    b2 = bm.verts.new((x1, y1, z1_b))
    b3 = bm.verts.new((x0, y1, z1_b))
    t0 = bm.verts.new((x0, y0, z0_t))
    t1 = bm.verts.new((x1, y0, z0_t))
    t2 = bm.verts.new((x1, y1, z1_t))
    t3 = bm.verts.new((x0, y1, z1_t))
    bm.faces.new((t0, t1, t2, t3))
    bm.faces.new((b3, b2, b1, b0))
    bm.faces.new((b0, b1, t1, t0))
    bm.faces.new((b1, b2, t2, t1))
    bm.faces.new((b2, b3, t3, t2))
    bm.faces.new((b3, b0, t0, t3))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers.new(name="UVMap")
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(mat_col)
    lib.link_to_col(ob, col)
    return ob


def add_l_floor_slab(prefix, z_top, thickness, x0, x1, y_front, mat_vis, mat_col, col_vis, col_col):
    zc = z_top - thickness * 0.5
    w1, d1 = (x1 - x0), (STAIR_Y0 - y_front)
    add_uv_box(f"{prefix}_Main", (w1, d1, thickness), (0.5 * (x0 + x1), 0.5 * (y_front + STAIR_Y0), zc), mat_vis, col_vis, tile_m=2.0)
    add_col_box(f"COL_{prefix}_Main", (w1, d1, thickness), (0.5 * (x0 + x1), 0.5 * (y_front + STAIR_Y0), zc), mat_col, col_col)
    w2, d2 = (x1 - STAIR_X1), (ELEV_Y0 - STAIR_Y0)
    add_uv_box(f"{prefix}_ElevBay", (w2, d2, thickness), (0.5 * (STAIR_X1 + x1), 0.5 * (STAIR_Y0 + ELEV_Y0), zc), mat_vis, col_vis, tile_m=2.0)
    add_col_box(f"COL_{prefix}_ElevBay", (w2, d2, thickness), (0.5 * (STAIR_X1 + x1), 0.5 * (STAIR_Y0 + ELEV_Y0), zc), mat_col, col_col)
    # Seal West-of-Stairwell alcove (`x in [x0..STAIR_X0], y in [STAIR_Y0..ELEV_Y0]`) -> 0 floor void holes on F1/F2/F3/F4!
    if x0 < STAIR_X0 - 0.05:
        w3, d3 = (STAIR_X0 - x0), (ELEV_Y0 - STAIR_Y0)
        add_uv_box(f"{prefix}_WestBay", (w3, d3, thickness), (0.5 * (x0 + STAIR_X0), 0.5 * (STAIR_Y0 + ELEV_Y0), zc), mat_vis, col_vis, tile_m=2.0)
        add_col_box(f"COL_{prefix}_WestBay", (w3 + 0.08, d3 + 0.08, thickness), (0.5 * (x0 + STAIR_X0), 0.5 * (STAIR_Y0 + ELEV_Y0), zc), mat_col, col_col)


def add_l_ceiling_slab(prefix, z_bot, thickness, x0, x1, y_front, mat_vis, col_vis, mat_col=None, col_col=None):
    zc = z_bot + thickness * 0.5
    w1, d1 = (x1 - x0), (STAIR_Y0 - y_front)
    add_uv_box(f"{prefix}_CeilMain", (w1, d1, thickness), (0.5 * (x0 + x1), 0.5 * (y_front + STAIR_Y0), zc), mat_vis, col_vis)
    w2, d2 = (x1 - STAIR_X1), (ELEV_Y0 - STAIR_Y0)
    add_uv_box(f"{prefix}_CeilElevBay", (w2, d2, thickness), (0.5 * (STAIR_X1 + x1), 0.5 * (STAIR_Y0 + ELEV_Y0), zc), mat_vis, col_vis)
    if col_col is not None and mat_col is not None:
        add_col_box(f"COL_{prefix}_CeilMain", (w1, d1, thickness), (0.5 * (x0 + x1), 0.5 * (y_front + STAIR_Y0), zc), mat_col, col_col)
        add_col_box(f"COL_{prefix}_CeilElevBay", (w2, d2, thickness), (0.5 * (STAIR_X1 + x1), 0.5 * (STAIR_Y0 + ELEV_Y0), zc), mat_col, col_col)
    if x0 < STAIR_X0 - 0.05:
        w3, d3 = (STAIR_X0 - x0), (ELEV_Y0 - STAIR_Y0)
        add_uv_box(f"{prefix}_CeilWestBay", (w3, d3, thickness), (0.5 * (x0 + STAIR_X0), 0.5 * (STAIR_Y0 + ELEV_Y0), zc), mat_vis, col_vis)
        if col_col is not None and mat_col is not None:
            add_col_box(f"COL_{prefix}_CeilWestBay", (w3 + 0.08, d3 + 0.08, thickness), (0.5 * (x0 + STAIR_X0), 0.5 * (STAIR_Y0 + ELEV_Y0), zc), mat_col, col_col)


def add_scanner_pedestal(name, loc, mats, col, col_col=None):
    x, y, z = loc
    add_uv_box(f"{name}_Post", (0.30, 0.26, 1.18), (x, y, z + 0.59), mats["wall_dark"], col, bevel_w=0.015)
    add_uv_box(f"{name}_Cap",  (0.34, 0.30, 0.14), (x, y, z + 1.22), mats["spd_cobalt"], col, rot_deg=(-22.0, 0.0, 0.0), bevel_w=0.015)
    add_uv_box(f"{name}_Pad",  (0.20, 0.18, 0.03), (x, y - 0.04, z + 1.28), mats["led_green"], col, rot_deg=(-22.0, 0.0, 0.0))
    if col_col is not None:
        add_col_box(f"COL_{name}", (0.36, 0.34, 1.32), (x, y, z + 0.66), mats["col_proxy"], col_col)


def add_space_frame_truss(prefix, x0, x1, y, z_bot, z_top, mats, col):
    """Authentic Hangar Hall (#24 deka_corridor_04.jpg) heavy diagonal steel space-frame truss arch."""
    w = x1 - x0
    xc = 0.5 * (x0 + x1)
    add_uv_box(f"{prefix}_TopChord", (w, 0.24, 0.18), (xc, y, z_top), mats["wall_steel"], col)
    add_uv_box(f"{prefix}_BotChord", (w, 0.22, 0.16), (xc, y, z_bot), mats["wall_steel"], col)
    n_seg = 12
    dx = w / n_seg
    dz = z_top - z_bot
    diag_l = math.hypot(dx, dz)
    ang = math.degrees(math.atan2(dz, dx))
    for i in range(n_seg):
        sx = x0 + (i + 0.5) * dx
        sign = 1.0 if i % 2 == 0 else -1.0
        add_uv_box(f"{prefix}_Web_{i}", (diag_l, 0.12, 0.12), (sx, y, 0.5 * (z_bot + z_top)), mats["wall_dark"], col, rot_deg=(0.0, sign * ang, 0.0))


def add_parked_patstriker(cx, cy, z0, mats, col_vis, col_col_wl):
    """Hero-sculpted 1:1 DekaMachine #01 PatStriker (sleek 6-wheel crimson/pearl-white S.P.D. interceptor
    calibrated to `deka_hangar_01.jpg`, parked at a heroic -16 deg angle on a beveled hydraulic turntable!).
    """
    yaw = -16.0
    rad = math.radians(yaw)
    def tf(lx, ly, lz):
        return (cx + lx * math.cos(rad) - ly * math.sin(rad), cy + lx * math.sin(rad) + ly * math.cos(rad), z0 + lz)

    add_uv_box("Pat01_LiftDeck", (3.70, 7.60, 0.16), (cx, cy, z0 + 0.08), mats["wall_dark"], col_vis, rot_deg=(0, 0, yaw), bevel_w=0.04)
    add_uv_box("Pat01_LiftTrim", (3.80, 7.70, 0.04), (cx, cy, z0 + 0.17), mats["safety_amber"], col_vis, rot_deg=(0, 0, yaw))
    zb = 0.18
    for sx in (-1.0, +1.0):
        for wy in (-2.00, +0.25, +2.05):
            lib.add_cyl(f"Pat01_Tire_{sx:+.0f}_{wy:+.1f}", 0.50, 0.38, tf(sx * 1.08, wy, zb + 0.50), mats["tire_rubber"], col_vis, rot_deg=(0, 90, yaw), verts=18)
            lib.add_cyl(f"Pat01_Rim_{sx:+.0f}_{wy:+.1f}",  0.30, 0.42, tf(sx * 1.08, wy, zb + 0.50), mats["alloy_dark"],  col_vis, rot_deg=(0, 90, yaw), verts=14)
            lib.add_cyl(f"Pat01_Hub_{sx:+.0f}_{wy:+.1f}",  0.14, 0.44, tf(sx * 1.08, wy, zb + 0.50), mats["vehicle_red"], col_vis, rot_deg=(0, 90, yaw), verts=10)
        add_uv_box(f"Pat01_Fender_{sx:+.0f}", (0.34, 5.40, 0.48), tf(sx * 1.06, -0.05, zb + 0.86), mats["vehicle_red"], col_vis, rot_deg=(0, 0, yaw), bevel_w=0.06)
        add_uv_box(f"Pat01_Intake_{sx:+.0f}", (0.18, 1.85, 0.28), tf(sx * 1.16, -0.45, zb + 0.84), mats["wall_dark"], col_vis, rot_deg=(0, 0, yaw))

    add_uv_box("Pat01_LowerTub",  (1.96, 5.90, 0.44), tf(0.0, -0.05, zb + 0.58), mats["vehicle_red"], col_vis, rot_deg=(0, 0, yaw), bevel_w=0.06)
    add_uv_box("Pat01_UpperCowl", (1.76, 3.80, 0.46), tf(0.0, -0.80, zb + 1.02), mats["vehicle_white"], col_vis, rot_deg=(0, 0, yaw), bevel_w=0.08)
    add_uv_box("Pat01_WedgeNose", (1.64, 2.35, 0.30), tf(0.0, +1.85, zb + 0.82), mats["vehicle_white"], col_vis, rot_deg=(-12.5, 0.0, yaw), bevel_w=0.06)
    add_uv_box("Pat01_HoodGrille",(1.24, 0.72, 0.16), tf(0.0, +2.68, zb + 0.68), mats["wall_dark"], col_vis, rot_deg=(-14.0, 0.0, yaw))
    add_uv_box("Pat01_GoldCrest", (0.86, 0.68, 0.06), tf(0.0, +1.55, zb + 1.04), mats["gold_trim"], col_vis, rot_deg=(-12.5, 0.0, yaw))
    add_uv_box("Pat01_FrontSplit",(2.10, 0.44, 0.18), tf(0.0, +3.04, zb + 0.38), mats["wall_dark"], col_vis, rot_deg=(0, 0, yaw), bevel_w=0.03)
    add_uv_box("Pat01_Canopy",    (1.30, 2.25, 0.48), tf(0.0, -0.30, zb + 1.44), mats["glass_tint"], col_vis, rot_deg=(-6.0, 0.0, yaw), bevel_w=0.09)
    add_uv_box("Pat01_CanopyFrm", (1.36, 0.24, 0.50), tf(0.0, -1.25, zb + 1.46), mats["vehicle_white"], col_vis, rot_deg=(0, 0, yaw))
    add_uv_box("Pat01_SirenBase", (1.42, 0.28, 0.10), tf(0.0, -0.78, zb + 1.72), mats["chrome"], col_vis, rot_deg=(0, 0, yaw))
    add_uv_box("Pat01_SirenL",    (0.58, 0.24, 0.18), tf(-0.38, -0.78, zb + 1.84), mats["led_red"], col_vis, rot_deg=(0, 0, yaw))
    add_uv_box("Pat01_SirenR",    (0.58, 0.24, 0.18), tf(+0.38, -0.78, zb + 1.84), mats["led_cyan"], col_vis, rot_deg=(0, 0, yaw))
    add_uv_box("Pat01_RearWing",  (1.94, 0.48, 0.10), tf(0.0, -2.55, zb + 1.62), mats["vehicle_red"], col_vis, rot_deg=(8.0, 0.0, yaw))
    for sx in (-1.0, +1.0):
        add_uv_box(f"Pat01_HeadLt_{sx:+.0f}", (0.42, 0.14, 0.14), tf(sx * 0.72, +2.92, zb + 0.62), mats["led_cyan"], col_vis, rot_deg=(0, 0, yaw))
        add_uv_box(f"Pat01_Fin_{sx:+.0f}",    (0.12, 1.35, 0.62), tf(sx * 0.92, -2.30, zb + 1.44), mats["vehicle_red"], col_vis, rot_deg=(0, 0, yaw))
        add_uv_box(f"Pat01_Thr_{sx:+.0f}",    (0.36, 0.18, 0.34), tf(sx * 0.52, -2.96, zb + 0.78), mats["led_cyan"], col_vis, rot_deg=(0, 0, yaw))
    add_col_box("COL_Pat01_Vehicle", (3.50, 7.10, 2.30), (cx, cy, z0 + 1.15), mats["col_proxy"], col_col_wl, rot_deg=(0, 0, yaw))


def add_parked_patgyrer(cx, cy, z0, mats, col_vis, col_col_wl):
    """Hero-sculpted 1:1 DekaMachine #02 PatGyrer (sleek cobalt-blue & pearl-white twin-ducted gunship)."""
    yaw = +16.0
    rad = math.radians(yaw)
    def tf(lx, ly, lz):
        return (cx + lx * math.cos(rad) - ly * math.sin(rad), cy + lx * math.sin(rad) + ly * math.cos(rad), z0 + lz)

    add_uv_box("Pat02_LiftDeck", (3.70, 7.60, 0.16), (cx, cy, z0 + 0.08), mats["wall_dark"], col_vis, rot_deg=(0, 0, yaw), bevel_w=0.04)
    add_uv_box("Pat02_LiftTrim", (3.80, 7.70, 0.04), (cx, cy, z0 + 0.17), mats["safety_amber"], col_vis, rot_deg=(0, 0, yaw))
    zb = 0.18
    for sx in (-1.0, +1.0):
        add_uv_box(f"Pat02_Skid_{sx:+.0f}", (0.18, 4.60, 0.14), tf(sx * 0.96, 0.0, zb + 0.10), mats["chrome"], col_vis, rot_deg=(0, 0, yaw))
        for sy in (-1.3, +1.3):
            add_uv_box(f"Pat02_Strut_{sx:+.0f}_{sy:+.1f}", (0.10, 0.12, 0.62), tf(sx * 0.86, sy, zb + 0.42), mats["alloy_dark"], col_vis, rot_deg=(0, 0, yaw))
    add_uv_box("Pat02_Fuselage", (1.62, 5.40, 0.92), tf(0.0, 0.0, zb + 1.10), mats["vehicle_blue"], col_vis, rot_deg=(0, 0, yaw), bevel_w=0.08)
    add_uv_box("Pat02_Spine",    (0.98, 4.50, 0.30), tf(0.0, -0.15, zb + 1.66), mats["vehicle_white"], col_vis, rot_deg=(0, 0, yaw), bevel_w=0.05)
    add_uv_box("Pat02_Nose",     (1.30, 1.65, 0.56), tf(0.0, +2.70, zb + 0.96), mats["vehicle_blue"], col_vis, rot_deg=(-14.0, 0.0, yaw), bevel_w=0.06)
    add_uv_box("Pat02_Canopy",   (1.20, 2.00, 0.52), tf(0.0, +1.35, zb + 1.46), mats["glass_tint"], col_vis, rot_deg=(-8.0, 0.0, yaw), bevel_w=0.07)
    add_uv_box("Pat02_WingBar",  (3.25, 1.15, 0.22), tf(0.0, -0.35, zb + 1.38), mats["vehicle_white"], col_vis, rot_deg=(0, 0, yaw))
    for sx in (-1.0, +1.0):
        lib.add_cyl(f"Pat02_RotorRing_{sx:+.0f}", 0.68, 0.26, tf(sx * 1.44, -0.35, zb + 1.56), mats["alloy_dark"], col_vis, rot_deg=(0, 0, yaw), verts=18)
        lib.add_cyl(f"Pat02_RotorGlow_{sx:+.0f}", 0.50, 0.30, tf(sx * 1.44, -0.35, zb + 1.56), mats["led_cyan"], col_vis, rot_deg=(0, 0, yaw), verts=18)
        add_uv_box(f"Pat02_TailFin_{sx:+.0f}", (0.12, 1.25, 0.88), tf(sx * 0.76, -2.35, zb + 1.82), mats["vehicle_blue"], col_vis, rot_deg=(0, 0, yaw))
    add_uv_box("Pat02_Siren", (0.76, 0.26, 0.18), tf(0.0, +0.35, zb + 1.94), mats["led_red"], col_vis, rot_deg=(0, 0, yaw))
    add_col_box("COL_Pat02_Vehicle", (3.50, 7.10, 2.30), (cx, cy, z0 + 1.15), mats["col_proxy"], col_col_wl, rot_deg=(0, 0, yaw))


# =============================================================================
# 0. SUB-LEVEL B1 WALKABLE VAULTED 5-BAY DEKAMACHINE HANGAR (Z=-11.20m, H=10.6m!)
#    Film-accurate to Toei 2004 `lfel_003..008`: unified vaulted steel chamber,
#    glossy reflective epoxy deck, flat 1..5 floor deck stencils, open steel lattice
#    trusses, 5 retracting diagonal boarding gantries, S.P.D. rear crest, & exit tunnel!
# =============================================================================
def build_b1_vaulted_dekamachine_hangar(mats, col_vis, col_col_fl, col_col_wl, col_dyn):
    z0 = FLOOR_ZS["B1"]      # -11.20m
    z_ceil = -0.60           # 0.62m below F1 slab (H = 10.60m!)
    hall_h = z_ceil - z0
    x_min, x_max = -30.0, +30.0
    y_min, y_max = -24.0, +13.6

    # 1. Mirror-gloss dark steel/epoxy tiled deck floor (`lfel_006` 1:1!) + 3D recessed panel expansion grid & transfer rails!
    add_uv_box("B1_DeckFloor", (60.0, 38.0, 0.24), (0.0, -5.20, z0 - 0.12), mats["b1_gloss_deck"], col_vis, tile_m=4.0)
    # Thick 0.60m anti-tunneling floor collider spanning the full B1 vault!
    add_col_box("COL_B1_Floor", (60.8, 38.8, 0.60), (0.0, -5.20, z0 - 0.30), mats["col_proxy"], col_col_fl)
    # 3D beveled dark-charcoal deck expansion groove channels creating authentic steel square panel grid (`lfel_006`)
    groove_specs = [((58.8, 0.16, 0.016), (0.0, gy, z0 + 0.008)) for gy in (-21.0, -16.2, -11.4, -6.6, -1.8, +3.0, +7.8)]
    groove_specs += [((0.16, 36.8, 0.016), (gx_g, -5.2, z0 + 0.008)) for gx_g in (-26.0, -15.6, -5.2, +5.2, +15.6, +26.0)]
    add_batched_boxes("B1_DeckGrooves", groove_specs, mats["wall_dark"], col_vis)
    # Twin transverse recessed brushed-steel vehicle transfer rail channels across front launch apron (`lfel_006` under nose gear!)
    for ty_tr in (-13.0, -14.3):
        add_uv_box(f"B1_TransRailTrough_{int(ty_tr*10)}", (56.0, 0.42, 0.022), (0.0, ty_tr, z0 + 0.011), mats["wall_dark"], col_vis)
        add_uv_box(f"B1_TransRailSteel_{int(ty_tr*10)}",  (55.6, 0.14, 0.036), (0.0, ty_tr, z0 + 0.018), mats["chrome"],    col_vis)
    # Vaulted ceiling deck slab + solid ceiling collider cleanly cut around BOTH vertical shafts (Stairwell & Glass Elevator)!
    ceil_rects = [(-30.2, +30.2, -24.4, +14.0)]
    for hx0, hx1, hy0, hy1 in ((STAIR_X0, STAIR_X1, STAIR_Y0, STAIR_Y1), (ELEV_X0, ELEV_X1, ELEV_Y0, ELEV_Y1)):
        nxt = []
        for rx0, rx1, ry0, ry1 in ceil_rects:
            if hx1 <= rx0 or hx0 >= rx1 or hy1 <= ry0 or hy0 >= ry1:
                nxt.append((rx0, rx1, ry0, ry1))
                continue
            ix0, ix1 = max(rx0, hx0), min(rx1, hx1)
            iy0, iy1 = max(ry0, hy0), min(ry1, hy1)
            if ry0 < iy0 - 0.01: nxt.append((rx0, rx1, ry0, iy0))
            if iy1 < ry1 - 0.01: nxt.append((rx0, rx1, iy1, ry1))
            if rx0 < ix0 - 0.01: nxt.append((rx0, ix0, iy0, iy1))
            if ix1 < rx1 - 0.01: nxt.append((ix1, rx1, iy0, iy1))
        ceil_rects = nxt
    for ci, (rx0, rx1, ry0, ry1) in enumerate(ceil_rects):
        cw_s, cd_s = rx1 - rx0, ry1 - ry0
        if cw_s > 0.05 and cd_s > 0.05:
            add_uv_box(f"B1_CeilDeck_{ci}", (cw_s, cd_s, 0.30), (0.5 * (rx0 + rx1), 0.5 * (ry0 + ry1), z_ceil + 0.15), mats["wall_dark"], col_vis, tile_m=4.0)
            add_col_box(f"COL_B1_Ceil_{ci}", (cw_s, cd_s, 0.36), (0.5 * (rx0 + rx1), 0.5 * (ry0 + ry1), z_ceil + 0.18), mats["col_proxy"], col_col_wl)

    # Perimeter ribbed dark steel walls + colliders (leaving Front Launch Tunnel X in [-24..+24] open visually!)
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        wx = sx * 30.0
        add_uv_box(f"B1_WallSide_{tag}", (0.45, 38.0, hall_h), (wx, -5.20, z0 + hall_h * 0.5), mats["wall_steel"], col_vis, tile_m=3.2)
        add_uv_box(f"B1_WallSideDado_{tag}", (0.55, 37.6, 1.20), (wx - sx * 0.12, -5.20, z0 + 0.65), mats["spd_navy"], col_vis)
        add_uv_box(f"B1_WallSideAmber_{tag}", (0.55, 37.2, 0.18), (wx - sx * 0.18, -5.20, z0 + 1.35), mats["safety_amber"], col_vis)
        add_col_box(f"COL_B1_WallSide_{tag}", (0.60, 38.4, hall_h), (wx, -5.20, z0 + hall_h * 0.5), mats["col_proxy"], col_col_wl)
        # Front cheek pillars framing the 48m-wide launch speedway blast-door portal
        add_uv_box(f"B1_FrontCheek_{tag}", (6.2, 1.4, hall_h), (sx * 27.0, y_min, z0 + hall_h * 0.5), mats["wall_dark"], col_vis, bevel_w=0.08)
        # Double-rail C-channel steel blast-door guide tracks + vertical hydraulic door actuator cylinders!
        add_uv_box(f"B1_PortalTrackA_{tag}", (0.42, 0.48, hall_h - 0.6), (sx * 24.05, y_min - 0.28, z0 + (hall_h - 0.6) * 0.5), mats["chrome"], col_vis)
        add_uv_box(f"B1_PortalTrackB_{tag}", (0.42, 0.48, hall_h - 0.6), (sx * 24.05, y_min + 0.34, z0 + (hall_h - 0.6) * 0.5), mats["chrome"], col_vis)
        add_uv_box(f"B1_PortalChevron_{tag}", (0.48, 0.90, hall_h - 1.2), (sx * 24.55, y_min + 0.35, z0 + (hall_h - 1.2) * 0.5), mats["safety_amber"], col_vis)
        add_col_box(f"COL_B1_FrontCheek_{tag}", (6.4, 1.5, hall_h), (sx * 27.0, y_min, z0 + hall_h * 0.5), mats["col_proxy"], col_col_wl)
    # Heavy overhead blast-door header beam spanning X in [-24..+24] at Y = -24.0
    add_uv_box("B1_PortalHeader", (49.2, 1.65, 1.35), (0.0, y_min, z_ceil - 0.72), mats["wall_dark"], col_vis, bevel_w=0.06)
    add_uv_box("B1_PortalHeaderTrack", (48.4, 0.55, 0.24), (0.0, y_min + 0.10, z_ceil - 1.45), mats["chrome"], col_vis)
    add_col_box("COL_B1_PortalHeader", (49.2, 1.70, 1.50), (0.0, y_min, z_ceil - 0.75), mats["col_proxy"], col_col_wl)

    # Rear monumental ribbed S.P.D. bulkhead behind elevator shaft (`lfel_003`, `lfel_006` exact!)
    add_uv_box("B1_WallRear", (60.4, 0.55, hall_h), (0.0, y_max, z0 + hall_h * 0.5), mats["wall_steel"], col_vis, tile_m=3.5)
    add_col_box("COL_B1_WallRear", (60.6, 0.70, hall_h), (0.0, y_max, z0 + hall_h * 0.5), mats["col_proxy"], col_col_wl)
    # Recessed Dark-Silver Monochrome S.P.D. Emblem + Twin Glowing Crimson Status Lamps (`lfel_003.jpg` 1:1!)
    add_uv_box("B1_RearCrestFrame", (9.4, 0.42, 8.4), (0.0, y_max - 0.32, z0 + 4.8), mats["wall_dark"], col_vis, bevel_w=0.08)
    add_sign_quad("B1_RearSPDShield", 7.6, 7.6, (0.0, y_max - 0.56, z0 + 4.8), "-Y", mats["tex_b1_spd_mono"], col_vis)
    for lsx in (-5.3, +5.3):
        lib.add_cyl(f"B1_RearCrestLampBox_{int(lsx)}", 0.52, 0.28, (lsx, y_max - 0.42, z0 + 5.2), mats["wall_dark"], col_vis, rot_deg=(90.0, 0.0, 0.0), verts=16)
        lib.add_cyl(f"B1_RearCrestLampRed_{int(lsx)}", 0.36, 0.16, (lsx, y_max - 0.58, z0 + 5.2), mats["led_red"],   col_vis, rot_deg=(90.0, 0.0, 0.0), verts=16)
    add_sign_quad("B1_FloorBanner", 6.2, 1.5, (+9.60, ELEV_Y0 - 0.24, z0 + 4.35), "-Y", mats["tex_B1"], col_vis)
    # Continuous horizontal rear-wall warm tungsten runway pin-light rail (`lfel_003`!)
    add_uv_box("B1_RearTungstenRail", (56.0, 0.24, 0.26), (0.0, y_max - 0.45, z0 + 8.6), mats["wall_dark"], col_vis)
    tungsten_pin_specs = [((0.24, 0.18, 0.20), (float(rpi) * 1.92, y_max - 0.60, z0 + 8.6)) for rpi in range(-14, 15)]
    for rx in (-24.0, -14.5, +17.0, +25.0):
        add_uv_box(f"B1_RearRib_{int(rx)}", (1.10, 0.85, hall_h), (rx, y_max - 0.45, z0 + hall_h * 0.5), mats["wall_dark"], col_vis)
        add_uv_box(f"B1_RearLed_{int(rx)}", (0.20, 0.90, 5.2), (rx, y_max - 0.50, z0 + 4.2), mats["b1_tungsten"], col_vis)
        add_col_box(f"COL_B1_RearRib_{int(rx)}", (1.18, 0.92, hall_h), (rx, y_max - 0.45, z0 + hall_h * 0.5), mats["col_proxy"], col_col_wl)

    # 2. 2-AXIS COFFERED STEEL I-BEAM CEILING + DENSE WARM TUNGSTEN PIN-LIGHT STRINGS + RED BEACONS (`lfel_003`, `lfel_006`!)
    #    Cleanly split girders, flanges, and pin-lights around BOTH vertical shafts (Stairwell & Glass Elevator) so zero beams cut across stairs or cabin!
    def _split_span_x(x_lo, x_hi, holes):
        segs = [(x_lo, x_hi)]
        for h0, h1 in holes:
            nxt = []
            for a, b in segs:
                if h1 <= a or h0 >= b:
                    nxt.append((a, b))
                else:
                    if a < h0 - 0.05: nxt.append((a, h0))
                    if b > h1 + 0.05: nxt.append((h1, b))
            segs = nxt
        return segs

    shaft_y_holes = [
        (STAIR_X0 - 0.24, STAIR_X1 + 0.24, STAIR_Y0 - 0.65, STAIR_Y1 + 0.65),
        (ELEV_X0 - 0.24,  ELEV_X1 + 0.24,  ELEV_Y0 - 0.65,  ELEV_Y1 + 0.65),
    ]
    for ri, ry in enumerate((-21.0, -15.0, -9.0, -3.0, +3.0, +9.0, +12.6)):
        x_holes = [(h[0], h[1]) for h in shaft_y_holes if h[2] <= ry <= h[3]]
        for si, (xa, xb) in enumerate(_split_span_x(-29.8, +29.8, x_holes)):
            sw_b = xb - xa
            xc_b = 0.5 * (xa + xb)
            add_uv_box(f"B1_VaultBeam_{ri}_{si}", (sw_b, 0.95, 1.05), (xc_b, ry, z_ceil - 0.58), mats["wall_dark"], col_vis, bevel_w=0.06)
            add_uv_box(f"B1_VaultFlange_{ri}_{si}", (max(0.2, sw_b - 0.1), 1.18, 0.16), (xc_b, ry, z_ceil - 1.12), mats["alloy_dark"], col_vis)
        # Dense continuous warm-tungsten incandescent pin-light string (skipping any shaft opening!)
        for pi in range(-10, 11):
            px = float(pi) * 2.68
            if any(h0 <= px <= h1 for h0, h1 in x_holes):
                continue
            tungsten_pin_specs.append(((0.24, 0.24, 0.16), (px, ry, z_ceil - 1.24)))
        for tag, sx in (("W", -1.0), ("E", +1.0)):
            add_uv_box(f"B1_VaultHaunch_{ri}_{tag}", (4.4, 0.92, 0.92), (sx * 28.0, ry, z_ceil - 1.85), mats["wall_dark"], col_vis, rot_deg=(0.0, sx * 38.0, 0.0))
            add_uv_box(f"B1_VaultPillar_{ri}_{tag}", (0.90, 0.95, hall_h - 1.8), (sx * 29.4, ry, z0 + (hall_h - 1.8) * 0.5), mats["wall_dark"], col_vis)
            if ri % 2 == 0:
                lib.add_cyl(f"B1_VaultRedCan_{ri}_{tag}",  0.42, 0.52, (sx * 25.5, ry, z_ceil - 1.32), mats["wall_dark"], col_vis, verts=14, bevel_w=0.04)
                lib.add_cyl(f"B1_VaultRedBulb_{ri}_{tag}", 0.26, 0.16, (sx * 25.5, ry, z_ceil - 1.62), mats["led_red"],   col_vis, verts=12)
    add_batched_boxes("B1_TungstenPinStrings", tungsten_pin_specs, mats["b1_tungsten"], col_vis)

    # 3. 5 FULL-SCALE FILM-ACCURATE DEKAMACHINE BAYS — LINEUP #5(L) -> #1(R) (`lfel_003`, `lfel_006`, `lfel_007`, `crwl_028`!)
    #    Under rotate_y_180=true in Godot: Blender +20.8 -> Godot -20.8 (#01 PatStriker foreground-right!)
    bay_xs = (+20.8, +10.4, 0.0, -10.4, -20.8)
    veh_roof_h = (4.55, 5.82, 6.44, 6.72, 6.46)   # Exact roof clearance for each of the 5 Pass-6E vehicles (0 clipping!)
    veh_nose_y = (-13.6, -12.0, -14.8, -11.4, -10.8)
    blast_def_col_specs = []
    wheel_chock_col_specs = []
    for idx, bx in enumerate(bay_xs):
        bnum = idx + 1
        rh = veh_roof_h[idx]
        ny = veh_nose_y[idx]
        # Bay #03 (PatRailer 17.24m) sits at Y=+3.10; #01/#02/#04/#05 sit at Y=+1.85 leaving a spacious 2.35m walkway in front of B1 Stairwell!
        bd_y = +3.10 if bnum == 3 else +1.85
        # Heavy recessed wheel-guide steel cradle channels + beveled chrome track curbs + hydraulic front wheel chocks!
        for rx_off in (-2.55, +2.55):
            add_uv_box(f"B1_BayTrackBase_{bnum}_{int(rx_off*10)}", (0.58, 22.8, 0.04), (bx + rx_off, -9.2, z0 + 0.020), mats["wall_dark"], col_vis)
            add_uv_box(f"B1_BayTrack_{bnum}_{int(rx_off*10)}",     (0.28, 22.4, 0.08), (bx + rx_off, -9.2, z0 + 0.045), mats["chrome"],    col_vis)
            # Hydraulic front wheel-chock lock wedge + amber warning cap right ahead of front axle (`lfel_006`/`007`)
            add_uv_box(f"B1_WheelChock_{bnum}_{int(rx_off*10)}",   (0.76, 0.62, 0.34), (bx + rx_off, ny - 0.55, z0 + 0.17), mats["alloy_dark"],   col_vis, bevel_w=0.04)
            add_uv_box(f"B1_WheelChockCap_{bnum}_{int(rx_off*10)}",(0.78, 0.22, 0.14), (bx + rx_off, ny - 0.80, z0 + 0.32), mats["safety_amber"], col_vis)
            wheel_chock_col_specs.append(((0.82, 0.72, 0.42), (bx + rx_off, ny - 0.58, z0 + 0.21)))
        # 45-deg Angled Steel Exhaust Jet Blast Deflector Ramp behind each bay + solid physics collider!
        add_uv_box(f"B1_BlastDefBase_{bnum}", (5.2, 1.15, 0.28), (bx, bd_y, z0 + 0.14), mats["wall_dark"], col_vis, bevel_w=0.03)
        add_uv_box(f"B1_BlastDefPlate_{bnum}", (5.0, 0.24, 1.85), (bx, bd_y - 0.05, z0 + 0.86), mats["alloy_dark"], col_vis, rot_deg=(+40.0, 0.0, 0.0), bevel_w=0.04)
        add_uv_box(f"B1_BlastDefTrim_{bnum}",  (5.0, 0.18, 0.18), (bx, bd_y + 0.45, z0 + 1.54), mats["safety_amber"], col_vis, rot_deg=(+40.0, 0.0, 0.0))
        for bdi in (-1.7, 0.0, +1.7):
            add_uv_box(f"B1_BlastDefStrut_{bnum}_{int(bdi*10)}", (0.18, 0.95, 1.25), (bx + bdi, bd_y + 0.35, z0 + 0.66), mats["wall_dark"], col_vis)
        blast_def_col_specs.append(((5.2, 1.45, 1.60), (bx, bd_y + 0.10, z0 + 0.80)))
        # Twin recessed warm-amber circular floor uplight pucks along front launch apron seam (`lfel_006` bottom!)
        for pux in (-2.8, +2.8):
            lib.add_cyl(f"B1_FloorPuckRing_{bnum}_{int(pux)}", 0.34, 0.05, (bx + pux, -20.2, z0 + 0.025), mats["wall_dark"],   col_vis, verts=14)
            lib.add_cyl(f"B1_FloorPuckGlow_{bnum}_{int(pux)}", 0.22, 0.06, (bx + pux, -20.2, z0 + 0.035), mats["b1_tungsten"], col_vis, verts=12)
        # Clean matte-charcoal stenciled bay number ('1'..'5') painted flat inside framed deck panel (`lfel_006` 1:1!)
        add_uv_box(f"B1_BayNumBorder_{bnum}", (4.62, 4.62, 0.018), (bx, -17.4, z0 + 0.009), mats["wall_dark"], col_vis)
        add_sign_quad(f"B1_BayNum_{bnum}", 4.30, 4.30, (bx, -17.4, z0 + 0.028), "+Z", mats[f"tex_b1_{bnum}"], col_vis)
        # Conical hanging crimson warning spotlight + angled rear-wall caged tungsten floodlight (`lfel_003`, `lfel_007`!)
        lib.add_cyl(f"B1_BayRedCan_{bnum}",  0.44, 0.56, (bx, -13.8, z_ceil - 1.32), mats["wall_dark"], col_vis, verts=14, bevel_w=0.04)
        lib.add_cyl(f"B1_BayRedBulb_{bnum}", 0.28, 0.16, (bx, -13.8, z_ceil - 1.64), mats["led_red"],   col_vis, verts=12)
        add_uv_box(f"B1_RearFloodHood_{bnum}", (1.35, 0.72, 0.62), (bx, y_max - 0.75, z0 + 7.9), mats["wall_dark"],   col_vis, rot_deg=(+28.0, 0.0, 0.0), bevel_w=0.04)
        add_uv_box(f"B1_RearFloodLens_{bnum}", (1.12, 0.16, 0.44), (bx, y_max - 1.05, z0 + 7.7), mats["b1_tungsten"], col_vis, rot_deg=(+28.0, 0.0, 0.0))

        # Upper Octagonal Pilot Drop Hatch w/ Dual Horizontal Chrome Swing Grab-Bars in Ceiling (`lfel_002`!)
        hy_drop = -5.6 + (z_ceil - (z0 + rh + 0.25)) * 0.92
        lib.add_cyl(f"B1_DropHatchFrame_{bnum}", 1.32, 0.42, (bx, min(hy_drop, +2.6), z_ceil - 0.28), mats["alloy_dark"], col_vis, verts=8, bevel_w=0.04)
        lib.add_cyl(f"B1_DropHatchVoid_{bnum}",  1.02, 0.46, (bx, min(hy_drop, +2.6), z_ceil - 0.30), mats["wall_dark"],  col_vis, verts=8)
        lib.add_cyl(f"B1_DropSwingBar_{bnum}",   0.06, 2.05, (bx, min(hy_drop, +2.6), z_ceil - 0.55), mats["chrome"],     col_vis, rot_deg=(0.0, 90.0, 0.0), verts=10)

        # CENTERED DUAL-RAIL INCLINED PILOT BOARDING CHUTE + WHITE ARMORED COCKPIT ROOF DOCKING POD (`DYN_B1_Gantry_01..05`, `lfel_003` & `crwl_028` 1:1!)
        g_col = lib.get_col(f"DYN_B1_Gantry_0{bnum}", parent=col_dyn)
        z_dock = z0 + rh + 0.22
        chute_dz = max(1.6, (z_ceil - 0.65) - (z_dock + 0.35))
        chute_dy = chute_dz * 1.06  # ~43 deg steep authentic boarding chute inclination!
        chute_len = math.hypot(chute_dy, chute_dz)
        chute_ang = math.degrees(math.atan2(chute_dz, chute_dy))
        cy_mid = -5.8 + chute_dy * 0.50
        cz_mid = (z_dock + 0.35) + chute_dz * 0.50
        # Centered White/Light-Grey Armored Rectangular Cockpit Docking Collar perched cleanly atop vehicle roof (`lfel_003`)!
        add_uv_box(f"B1_GantryPodTop_{bnum}",   (2.35, 2.55, 0.56), (bx, -6.0, z_dock + 0.28), mats["vehicle_white"], g_col, bevel_w=0.06)
        add_uv_box(f"B1_GantryPodRim_{bnum}",   (2.48, 2.68, 0.16), (bx, -6.0, z_dock + 0.08), mats["chrome"],        g_col, bevel_w=0.02)
        add_uv_box(f"B1_GantryPodHatch_{bnum}", (1.42, 1.52, 0.60), (bx, -6.0, z_dock + 0.30), mats["wall_dark"],     g_col, bevel_w=0.03)
        add_uv_box(f"B1_GantryPodLight_{bnum}", (1.80, 0.22, 0.14), (bx, -7.28, z_dock + 0.38), mats["b1_tungsten"],  g_col)
        # Twin Articulated Chrome Roof Clamp Claws gripping either side of cockpit docking pod (`crwl_028`)!
        for csx in (-1.0, +1.0):
            add_uv_box(f"B1_GantryClaw_{bnum}_{int(csx)}", (0.22, 0.85, 0.56), (bx + csx * 1.18, -5.9, z_dock + 0.18), mats["chrome"], g_col, bevel_w=0.03)
        # Twin Parallel Chrome Inclined Guide Rails + Ribbed Steel Chute Spine climbing ~43 deg up-rearward!
        add_uv_box(f"B1_GantryDeck_{bnum}",   (1.24, chute_len, 0.14), (bx, cy_mid, cz_mid), mats["alloy_dark"], g_col, rot_deg=(+chute_ang, 0.0, 0.0), bevel_w=0.02)
        for rsx in (-0.64, +0.64):
            add_uv_box(f"B1_GantryRail_{bnum}_{int(rsx*10)}", (0.12, chute_len + 0.2, 0.44), (bx + rsx, cy_mid, cz_mid + 0.22), mats["chrome"], g_col, rot_deg=(+chute_ang, 0.0, 0.0), bevel_w=0.02)
        # Cross-rung lattice ribs & warm tungsten pin-lights along chute spine
        for k_step in range(3):
            frac = 0.22 + k_step * 0.28
            py_s = -5.8 + chute_dy * frac
            pz_s = (z_dock + 0.35) + chute_dz * frac
            add_uv_box(f"B1_GantryRung_{bnum}_{k_step}", (1.38, 0.18, 0.16), (bx, py_s, pz_s + 0.34), mats["wall_dark"],   g_col)
            add_uv_box(f"B1_GantryPin_{bnum}_{k_step}",  (0.22, 0.22, 0.14), (bx, py_s, pz_s - 0.12), mats["b1_tungsten"], g_col)

    # 3B. 12 MONUMENTAL OPEN BLACK/GUNMETAL STEEL X-TRUSS BAY GANTRY TOWERS (`lfel_007` 1:1 — pure-bmesh batched!)
    #     6 rear towers (Y=+1.95 -> leaves wide 1.80m unobstructed concourse past B1 Stairwell!) + 6 mid-flank towers (Y=-5.8) along divider aisles X = ±26.0, ±15.6, ±5.2!
    divider_xs = (-26.0, -15.6, -5.2, +5.2, +15.6, +26.0)
    truss_dark_specs, truss_alloy_specs, truss_amber_specs, truss_chrome_specs, truss_col_specs = [], [], [], [], []
    for di, dx in enumerate(divider_xs):
        if abs(dx) < 20.0:
            # Crisp 2-segment bay divider lane stopping cleanly outside both X-truss plinths (Y=-5.8 & Y=+1.95 -> zero truss-on-stripe!)
            truss_amber_specs.append(((0.20, 15.25, 0.024), (dx, -14.175, z0 + 0.012)))
            truss_amber_specs.append(((0.20,  6.30, 0.024), (dx,  -1.900, z0 + 0.012)))
        truss_dark_specs.append(((0.48, 36.4, 0.56), (dx, -5.2, z_ceil - 1.38)))
        for ti_row, (ty_tw, tw_w, tw_d) in enumerate(((+1.95, 0.78, 0.78), (-5.8, 0.68, 0.86))):
            tw_h = hall_h - 1.25
            for cx_s in (-0.5, +0.5):
                for cy_s in (-0.5, +0.5):
                    truss_dark_specs.append(((0.11, 0.11, tw_h), (dx + cx_s * tw_w, ty_tw + cy_s * tw_d, z0 + tw_h * 0.5)))
            tier_h = tw_h / 5.0
            diag_len = math.hypot(tw_d, tier_h) * 0.96
            diag_ang = math.degrees(math.atan2(tier_h, tw_d))
            for kt in range(5):
                tz_mid = z0 + (kt + 0.5) * tier_h
                tz_top = z0 + (kt + 1.0) * tier_h
                truss_alloy_specs.append(((tw_w + 0.08, 0.08, 0.09), (dx, ty_tw - tw_d * 0.5, tz_top)))
                truss_alloy_specs.append(((tw_w + 0.08, 0.08, 0.09), (dx, ty_tw + tw_d * 0.5, tz_top)))
                for fsx in (-0.5, +0.5):
                    truss_dark_specs.append(((0.07, diag_len, 0.08), (dx + fsx * tw_w, ty_tw, tz_mid), (+diag_ang, 0.0, 0.0)))
                    truss_dark_specs.append(((0.07, diag_len, 0.08), (dx + fsx * tw_w, ty_tw, tz_mid), (-diag_ang, 0.0, 0.0)))
            truss_alloy_specs.append(((tw_w + 0.30, tw_d + 0.30, 0.18), (dx, ty_tw, z0 + 0.09)))
            truss_amber_specs.append(((tw_w + 0.14, tw_d + 0.14, 0.24), (dx, ty_tw, z0 + 1.15)))
            truss_chrome_specs.append(((tw_w + 0.55, 1.35, 0.14), (dx, ty_tw - 0.25, z0 + 3.65)))
            truss_dark_specs.append(((0.14, 0.14, tw_h * 0.72), (dx, ty_tw + tw_d * 0.56, z0 + tw_h * 0.42)))
            if ti_row == 1:
                lib.add_cyl(f"B1_TrussBeaconBase_{di}", 0.22, 0.18, (dx, ty_tw, z0 + tw_h + 0.09), mats["alloy_dark"], col_vis, verts=12)
                lib.add_cyl(f"B1_TrussBeaconRed_{di}",  0.16, 0.26, (dx, ty_tw, z0 + tw_h + 0.28), mats["led_red"],    col_vis, verts=12)
            truss_col_specs.append(((tw_w + 0.14, tw_d + 0.14, tw_h), (dx, ty_tw, z0 + tw_h * 0.5)))
    add_batched_boxes("B1_XTrussTowers_Dark",   truss_dark_specs,   mats["wall_dark"],    col_vis)
    add_batched_boxes("B1_XTrussTowers_Alloy",  truss_alloy_specs,  mats["alloy_dark"],   col_vis)
    add_batched_boxes("B1_XTrussTowers_Amber",  truss_amber_specs,  mats["safety_amber"], col_vis)
    add_batched_boxes("B1_XTrussTowers_Chrome", truss_chrome_specs, mats["chrome"],       col_vis)
    add_batched_boxes("COL_B1_XTrussTowers",    truss_col_specs,    mats["col_proxy"],    col_col_wl)
    add_batched_boxes("COL_B1_BlastDeflectors", blast_def_col_specs, mats["col_proxy"],   col_col_wl)
    add_batched_boxes("COL_B1_WheelChocks",     wheel_chock_col_specs, mats["col_proxy"], col_col_wl)

    # 4. REAR CONCOURSE WALKWAY (Connecting Glass Turbolift + F1<->B1 Grand Staircase + Interactive Console!)
    add_uv_box("B1_WalkLane_Elev",  (0.32, 4.6, 0.022), (ELEV_CX, +4.9, z0 + 0.011), mats["led_cyan"], col_vis)
    add_uv_box("B1_WalkLane_Stair", (0.32, 1.6, 0.022), (0.5 * (STAIR_X0 + STAIR_X1), +3.4, z0 + 0.011), mats["safety_amber"], col_vis)
    add_uv_box("B1_WalkLane_Long",  (52.0, 0.32, 0.022), (0.0, +3.35, z0 + 0.011), mats["safety_amber"], col_vis)
    # Interactive B1 Hangar Scramble Console right beside Glass Turbolift exit (`[E]` launches 5 DekaMachines!)
    cx_c, cy_c = +4.2, +5.6
    add_uv_box("B1_Console_Base",  (2.40, 1.05, 1.04), (cx_c, cy_c, z0 + 0.52), mats["wall_steel"], col_vis, bevel_w=0.04)
    add_uv_box("B1_Console_Top",   (2.60, 1.20, 0.12), (cx_c, cy_c, z0 + 1.08), mats["spd_navy"], col_vis, bevel_w=0.02)
    add_uv_box("B1_Console_Led",   (2.20, 1.12, 0.08), (cx_c, cy_c, z0 + 0.16), mats["safety_amber"], col_vis)
    add_sign_quad("B1_Console_Keys", 1.80, 0.64, (cx_c, cy_c, z0 + 1.16), "+Z", mats["tex_console"], col_vis, rot_deg=(+12.0, 0.0, 0.0))
    add_uv_box("B1_Console_MonFrame", (2.10, 0.10, 0.92), (cx_c, cy_c - 0.42, z0 + 1.66), mats["wall_dark"], col_vis, rot_deg=(+14.0, 0.0, 0.0))
    add_sign_quad("B1_Console_MonScr", 1.94, 0.80, (cx_c, cy_c - 0.35, z0 + 1.67), "+Y", mats["tex_bay_roster"], col_vis)
    add_col_box("COL_B1_Console", (2.65, 1.30, 1.60), (cx_c, cy_c, z0 + 0.80), mats["col_proxy"], col_col_wl)

    # 5. ARTICULATED BI-PARTING CORRUGATED ARMORED TUNNEL BLAST DOORS (`DYN_B1_TunnelDoor_L/R`, `lfel_045`)!
    #    Guards the 48m launch speedway portal at Y = -23.95; slides cleanly apart ±23.6m during B1 launch!
    for dtag, dsx in (("L", -1.0), ("R", +1.0)):
        td_col = lib.get_col(f"DYN_B1_TunnelDoor_{dtag}", parent=col_dyn)
        dx_c = dsx * 12.0
        add_uv_box(f"B1_TDoorSlab_{dtag}", (23.85, 0.46, hall_h - 1.55), (dx_c, y_min + 0.05, z0 + (hall_h - 1.55) * 0.5), mats["wall_steel"], td_col, tile_m=3.0, bevel_w=0.04)
        # 7 Horizontal Interlocking Corrugated Steel Armor Slats + Vertical Stiffener Ribs
        for sli in range(7):
            slz = z0 + 0.85 + sli * 1.24
            add_uv_box(f"B1_TDoorSlat_{dtag}_{sli}", (23.4, 0.62, 0.54), (dx_c, y_min + 0.05, slz), mats["alloy_dark"], td_col, bevel_w=0.04)
        for vri in (-8.0, 0.0, +8.0):
            add_uv_box(f"B1_TDoorVRib_{dtag}_{int(vri)}", (0.55, 0.72, hall_h - 1.85), (dx_c + vri, y_min + 0.05, z0 + (hall_h - 1.85) * 0.5), mats["wall_dark"], td_col, bevel_w=0.03)
        # Yellow-black chevron leading seal bumper + top roller carriage wheels
        add_uv_box(f"B1_TDoorEdge_{dtag}", (0.52, 0.76, hall_h - 1.65), (dsx * 0.30, y_min + 0.05, z0 + (hall_h - 1.65) * 0.5), mats["safety_amber"], td_col, bevel_w=0.02)
        for wxi in (-9.0, +9.0):
            lib.add_cyl(f"B1_TDoorRoller_{dtag}_{int(wxi)}", 0.34, 0.36, (dx_c + wxi, y_min + 0.08, z_ceil - 1.48), mats["chrome"], td_col, rot_deg=(90.0, 0.0, 0.0), verts=14)

    # 6. CHAMFERED OCTAGONAL LAUNCH SPEEDWAY TUNNEL (`Y = -24.0..-42.0`, `lfel_008`, `lfel_045`, `lfel_053` 1:1!) + FULL WALKABLE PHYSICS!
    add_uv_box("B1_Tunnel_Floor", (48.0, 18.0, 0.24), (0.0, -33.0, z0 - 0.12), mats["b1_gloss_deck"], col_vis, tile_m=4.0)
    add_col_box("COL_B1_TunnelFloor", (48.6, 18.6, 0.60), (0.0, -33.0, z0 - 0.30), mats["col_proxy"], col_col_fl)
    add_uv_box("B1_Tunnel_Ceil",  (48.0, 18.0, 0.30), (0.0, -33.0, z_ceil - 0.35), mats["wall_dark"], col_vis)
    add_col_box("COL_B1_TunnelCeil", (48.6, 18.6, 0.36), (0.0, -33.0, z_ceil - 0.35), mats["col_proxy"], col_col_wl)
    add_uv_box("B1_Tunnel_EndPortal", (48.0, 0.50, hall_h), (0.0, -42.0, z0 + hall_h * 0.5), mats["wall_dark"], col_vis)
    add_col_box("COL_B1_TunnelEnd", (48.6, 0.70, hall_h), (0.0, -42.0, z0 + hall_h * 0.5), mats["col_proxy"], col_col_wl)
    # Recessed stepped dark speedway portal frame (NO flat giant cyan sticker box!)
    add_uv_box("B1_Tunnel_EndArch", (42.0, 0.65, 7.6), (0.0, -41.55, z0 + 4.1), mats["alloy_dark"], col_vis, bevel_w=0.10)
    add_uv_box("B1_Tunnel_EndDark", (39.0, 0.72, 6.6), (0.0, -41.48, z0 + 3.8), mats["wall_dark"],  col_vis)
    add_uv_box("B1_Tunnel_EndStripT", (38.0, 0.24, 0.26), (0.0, -41.15, z0 + 7.25), mats["led_white"], col_vis)
    # Note: Tunnel Blast Door physical barriers are mounted dynamically 1:1 onto INT_B1_TunnelDoor_L/R in hq_walkable_interior.gd!
    tun_white_specs, tun_ice_specs, tun_amber_specs = [], [], []
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"B1_Tunnel_Wall_{tag}", (0.45, 18.0, hall_h), (sx * 24.0, -33.0, z0 + hall_h * 0.5), mats["wall_steel"], col_vis, tile_m=3.2)
        add_col_box(f"COL_B1_TunnelWall_{tag}", (0.60, 18.6, hall_h), (sx * 24.0, -33.0, z0 + hall_h * 0.5), mats["col_proxy"], col_col_wl)
        add_uv_box(f"B1_Tunnel_Haunch_{tag}", (3.2, 18.0, 0.75), (sx * 22.8, -33.0, z_ceil - 1.55), mats["wall_dark"], col_vis, rot_deg=(0.0, sx * 42.0, 0.0))
        add_uv_box(f"B1_Tunnel_Curb_{tag}",   (1.2, 18.0, 0.85), (sx * 23.4, -33.0, z0 + 0.42), mats["wall_dark"], col_vis, rot_deg=(0.0, sx * -32.0, 0.0))
        add_col_box(f"COL_B1_TunnelCurb_{tag}", (1.35, 18.4, 0.92), (sx * 23.35, -33.0, z0 + 0.46), mats["col_proxy"], col_col_wl)
        for seg_y in (-27.0, -31.5, -36.0, -40.0):
            for fz in (z0 + 2.2, z0 + 4.8):
                tun_white_specs.append(((0.20, 3.1, 0.34), (sx * 23.68, seg_y, fz)))
            tun_ice_specs.append(((0.34, 0.85, 0.16), (sx * 22.75, seg_y, z0 + 0.22)))
    for ti, ty in enumerate((-26.0, -30.5, -35.0, -39.5)):
        add_uv_box(f"B1_Tunnel_Rib_{ti}", (47.6, 0.82, 0.95), (0.0, ty, z_ceil - 0.88), mats["wall_dark"], col_vis, bevel_w=0.05)
        for bx in bay_xs:
            tun_white_specs.append(((3.20, 0.46, 0.18), (bx, ty - 2.1, z_ceil - 0.58)))
            tun_amber_specs.append(((1.20, 0.45, 0.08), (bx, ty, z0 + 0.04)))
    add_batched_boxes("B1_Tunnel_WhiteLights", tun_white_specs, mats["led_white"],    col_vis)
    add_batched_boxes("B1_Tunnel_IcePods",     tun_ice_specs,   mats["led_ice"],      col_vis)
    add_batched_boxes("B1_Tunnel_AmberDots",   tun_amber_specs, mats["safety_amber"], col_vis)


# =============================================================================
# 1. 3 GRAND SMALL ENTRY DOORS + F1 GRAND ATRIUM & TWIN DEKAMACHINE HANGARS (Z=0.02m, H=10.5m!)
# =============================================================================
def build_f1_grand_atrium_and_doors(mats, col_vis, col_col_fl, col_col_wl, col_dyn):
    z0 = FLOOR_ZS["F1"]
    ceil_h = 10.50

    # --- A) EXTERIOR PLAZA GUIDED WALKWAYS (FRONT, CANYON, & REAR HUB PLAZA!) ---
    add_uv_box("F1_ExtWalk_Front",      (3.80, 7.00, 0.018), (+7.63, -25.70, 0.009), mats["floor_dark"], col_vis)
    add_uv_box("F1_ExtWalk_FrontLedL",  (0.10, 6.80, 0.024), (+5.88, -25.65, 0.012), mats["led_cyan"], col_vis)
    add_uv_box("F1_ExtWalk_FrontLedR",  (0.10, 6.80, 0.024), (+9.38, -25.65, 0.012), mats["led_cyan"], col_vis)
    add_uv_box("F1_ExtWalk_Canyon",     (3.60, 17.6, 0.018), (0.00,  -19.80, 0.009), mats["floor_dark"], col_vis)
    add_uv_box("F1_ExtWalk_CanyonLedL", (0.10, 17.2, 0.024), (-1.65, -19.70, 0.012), mats["led_cyan"], col_vis)
    add_uv_box("F1_ExtWalk_CanyonLedR", (0.10, 17.2, 0.024), (+1.65, -19.70, 0.012), mats["led_cyan"], col_vis)
    add_uv_box("F1_ExtWalk_RearHub",    (4.00, 9.00, 0.018), (0.00,  +17.70, 0.009), mats["floor_dark"], col_vis)
    add_uv_box("F1_ExtWalk_RearLedL",   (0.10, 8.80, 0.024), (-1.85, +17.65, 0.012), mats["led_cyan"], col_vis)
    add_uv_box("F1_ExtWalk_RearLedR",   (0.10, 8.80, 0.024), (+1.85, +17.65, 0.012), mats["led_cyan"], col_vis)

    # Flush Z=0.000m exterior plaza aprons (0.000mm lip against city asphalt + 100% standalone solid ground!) + smooth 0.60m ramps to F1 (+0.02m)!
    add_col_box("COL_Plaza_Front",   (56.0, 26.0, 0.24), (0.0, -23.8, -0.12), mats["col_proxy"], col_col_fl)
    add_col_box("COL_Plaza_RearHub", (36.0, 16.0, 0.24), (0.0, +21.0, -0.12), mats["col_proxy"], col_col_fl)
    add_stair_wedge_collider("COL_F1_RampFront",  +5.30, +9.96, -22.85, -22.25, 0.0, z0, mats["col_proxy"], col_col_fl)
    add_stair_wedge_collider("COL_F1_RampCanyon", -2.55, +2.55, -11.45, -10.85, 0.0, z0, mats["col_proxy"], col_col_fl)
    add_stair_wedge_collider("COL_F1_RampRear",   -2.55, +2.55, +13.85, +13.25, 0.0, z0, mats["col_proxy"], col_col_fl)
    add_col_box("COL_Ext_PawFront_R",     (15.2, 0.60, 6.5), (-10.10, -22.20, 3.25), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Ext_PawFront_L_In",  (2.84, 0.60, 6.5), (+3.92,  -22.20, 3.25), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Ext_PawFront_L_Out", (7.70, 0.60, 6.5), (+13.77, -22.20, 3.25), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Ext_CanyonCheek_R",  (0.60, 11.4, 6.5), (-2.65,  -16.60, 3.25), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Ext_CanyonCheek_L",  (0.60, 11.4, 6.5), (+2.65,  -16.60, 3.25), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Ext_RearMono_R",     (15.2, 0.90, 6.5), (-10.10, +13.50, 3.25), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Ext_RearMono_L",     (15.2, 0.90, 6.5), (+10.10, +13.50, 3.25), mats["col_proxy"], col_col_wl)

    # --- B) DOOR 1: FRONT DOUBLE-BAY GRAND GLASS ENTRANCE + S.P.D. RIBBED CORRIDOR VESTIBULE ---
    add_uv_box("F1_FrontDoor_SignBack", (4.50, 0.12, 0.64), (+7.63, -23.62, 3.44), mats["wall_dark"], col_vis)
    add_sign_quad("F1_FrontDoor_SignExt", 4.36, 0.56, (+7.63, -23.70, 3.44), "-Y", mats["tex_entry"], col_vis)
    add_octagonal_door_frame("F1_FrontDoor_Oct", +7.63, -22.20, 0.0, 3.00, 2.90, "Y", mats, col_vis, with_shield=False)
    add_scanner_pedestal("F1_FrontDoor_Scanner", (+9.58, -22.88, 0.0), mats, col_vis, col_col=col_col_wl)
    for tag, sx in (("L", -1.0), ("R", +1.0)):
        add_uv_box(f"F1_FrontSideLight_{tag}", (0.76, 0.08, 3.00), (+7.63 + sx * 1.90, -22.20, 1.50), mats["glass_clear"], col_vis)
        add_col_box(f"COL_F1_FrontSideLight_{tag}", (0.80, 0.24, 3.20), (+7.63 + sx * 1.90, -22.20, 1.60), mats["col_proxy"], col_col_wl)
        cx = +7.63 + sx * 0.75
        d_col = lib.get_col(f"DYN_Door_FrontSmall_{tag}", parent=col_dyn)
        add_uv_box(f"DoorFront_Top_{tag}",   (1.48, 0.10, 0.16), (cx, -22.20, 2.86), mats["chrome"], d_col)
        add_uv_box(f"DoorFront_Bot_{tag}",   (1.48, 0.10, 0.28), (cx, -22.20, 0.14), mats["spd_cobalt"], d_col)
        add_uv_box(f"DoorFront_Out_{tag}",   (0.12, 0.10, 2.90), (cx + sx * 0.68, -22.20, 1.45), mats["chrome"], d_col)
        add_uv_box(f"DoorFront_In_{tag}",    (0.08, 0.10, 2.90), (cx - sx * 0.70, -22.20, 1.45), mats["wall_dark"], d_col)
        add_uv_box(f"DoorFront_Glass_{tag}", (1.28, 0.04, 2.50), (cx, -22.20, 1.52), mats["glass_clear"], d_col)
        add_uv_box(f"DoorFront_Led_{tag}",   (1.28, 0.06, 0.14), (cx, -22.20, 1.24), mats["led_cyan"], d_col)

    # Authentic SPD Base.jpg (#13) ribbed & light-alcove Front Reception Gallery (4.54m wide x 5.9m tall!)
    add_col_box("COL_F1_FrontDoorHeader", (4.68, 0.56, 3.05), (+7.63, -22.20, 4.425), mats["col_proxy"], col_col_wl)
    add_uv_box("F1_Vest_Floor", (4.60, 11.40, 0.02), (+7.63, -16.50, 0.01), mats["floor_light"], col_vis, tile_m=2.0)
    add_col_box("COL_F1_Vest_Floor", (4.80, 11.60, 0.24), (+7.63, -16.50, -0.10), mats["col_proxy"], col_col_fl)
    add_uv_box("F1_Vest_Ceil",  (4.64, 11.40, 0.20), (+7.63, -16.50, 5.90), mats["wall_dark"], col_vis)
    add_col_box("COL_F1_Vest_Ceil", (4.80, 11.60, 0.28), (+7.63, -16.50, 5.90), mats["col_proxy"], col_col_wl)
    add_uv_box("F1_Vest_Led",   (0.28, 11.00, 0.014), (+7.63, -16.50, z0 + 0.007), mats["led_cyan"], col_vis)
    add_uv_box("F1_Vest_Skylight", (1.40, 10.60, 0.06), (+7.63, -16.50, 5.76), mats["led_white"], col_vis)
    for sx_s, wx in ((-1, +5.34), (+1, +9.92)):
        add_uv_box(f"F1_Vest_Wall_{sx_s}", (0.16, 11.40, 5.90), (wx, -16.50, 2.95), mats["wall_white"], col_vis)
        add_uv_box(f"F1_Vest_Dado_{sx_s}", (0.20, 11.30, 0.56), (wx, -16.50, 0.42), mats["spd_cobalt"], col_vis)
        add_col_box(f"COL_F1_Vest_Wall_{sx_s}", (0.24, 11.40, 5.90), (wx, -16.50, 2.95), mats["col_proxy"], col_col_wl)
    add_spd_corridor_ribs_and_lights("F1_Vest", +7.63, -21.4, -11.4, 4.44, 0.0, 5.80, mats, col_vis, axis="Y")

    # --- C) DOOR 2: CENTRAL CANYON OCTAGONAL AIRLOCK ---
    add_octagonal_door_frame("F1_Canyon_Oct", 0.00, -11.05, 0.0, 3.00, 2.95, "Y", mats, col_vis, with_shield=True)
    add_sign_quad("F1_CanyonDoor_Sign", 3.10, 0.62, (0.00, -11.50, 3.26), "-Y", mats["tex_entry"], col_vis)
    add_scanner_pedestal("F1_CanyonDoor_Scanner", (+2.02, -11.58, 0.0), mats, col_vis, col_col=col_col_wl)
    for tag, sx in (("L", -1.0), ("R", +1.0)):
        cx = sx * 0.74
        d_col = lib.get_col(f"DYN_Door_Canyon_{tag}", parent=col_dyn)
        add_uv_box(f"DoorCanyon_Body_{tag}",  (1.46, 0.14, 2.92), (cx, -11.00, 1.46), mats["wall_steel"], d_col)
        add_uv_box(f"DoorCanyon_Band_{tag}",  (1.40, 0.17, 0.46), (cx, -11.00, 1.32), mats["spd_cobalt"], d_col)
        add_uv_box(f"DoorCanyon_Glass_{tag}", (0.88, 0.16, 0.96), (cx, -11.00, 2.18), mats["glass_clear"], d_col)
        add_uv_box(f"DoorCanyon_Edge_{tag}",  (0.07, 0.18, 2.90), (cx - sx * 0.69, -11.00, 1.46), mats["led_cyan"], d_col)
        add_col_box(f"COL_F1_CanyonDoorJamb_{tag}", (1.18, 0.64, 6.50), (sx * 2.06, -11.00, 3.25), mats["col_proxy"], col_col_wl)
    add_col_box("COL_F1_CanyonDoorHeader", (3.16, 0.56, 7.60), (0.0, -10.90, 6.72), mats["col_proxy"], col_col_wl)

    # --- D) DOOR 3: REAR HUB PLAZA OCTAGONAL PERSONNEL GATE + RIBBED CORRIDOR ---
    add_uv_box("F1_RearGate_SignBack", (4.50, 0.12, 0.64), (0.00, +14.84, 3.52), mats["wall_dark"], col_vis)
    add_sign_quad("F1_RearGate_SignExt", 4.36, 0.56, (0.00, +14.92, 3.52), "+Y", mats["tex_entry"], col_vis)
    add_octagonal_door_frame("F1_Rear_Oct", 0.00, +13.20, 0.0, 3.00, 2.95, "Y", mats, col_vis, with_shield=False)
    add_octagonal_door_frame("F1_RearInner_Oct", 0.00, +7.25, 0.0, 4.40, 4.35, "Y", mats, col_vis, with_shield=True)
    add_scanner_pedestal("F1_RearGate_Scanner", (-2.05, +13.95, 0.0), mats, col_vis, col_col=col_col_wl)
    for tag, sx in (("L", -1.0), ("R", +1.0)):
        cx = sx * 0.74
        d_col = lib.get_col(f"DYN_Door_RearHub_{tag}", parent=col_dyn)
        add_uv_box(f"DoorRear_Body_{tag}",  (1.46, 0.14, 2.92), (cx, +13.20, 1.46), mats["wall_steel"], d_col)
        add_uv_box(f"DoorRear_Band_{tag}",  (1.40, 0.17, 0.46), (cx, +13.20, 1.32), mats["spd_cobalt"], d_col)
        add_uv_box(f"DoorRear_Glass_{tag}", (0.88, 0.16, 0.96), (cx, +13.20, 2.18), mats["glass_clear"], d_col)
        add_uv_box(f"DoorRear_Edge_{tag}",  (0.07, 0.18, 2.90), (cx - sx * 0.69, +13.20, 1.46), mats["led_cyan"], d_col)
        add_col_box(f"COL_F1_RearDoorJamb_{tag}", (1.18, 0.88, 5.05), (sx * 2.06, +13.28, 2.525), mats["col_proxy"], col_col_wl)
    add_col_box("COL_F1_RearDoorHeader", (3.16, 0.72, 2.15), (0.0, +13.20, 3.995), mats["col_proxy"], col_col_wl)

    add_uv_box("F1_RearGal_Floor", (4.80, 6.00, 0.02), (0.0, +10.20, 0.01), mats["floor_light"], col_vis, tile_m=2.0)
    add_col_box("COL_F1_RearGal_Floor", (5.00, 6.20, 0.24), (0.0, +10.20, -0.10), mats["col_proxy"], col_col_fl)
    add_uv_box("F1_RearGal_Ceil",  (4.84, 6.00, 0.20), (0.0, +10.20, 4.90), mats["wall_dark"], col_vis)
    add_col_box("COL_F1_RearGal_Ceil", (5.00, 6.20, 0.28), (0.0, +10.20, 4.90), mats["col_proxy"], col_col_wl)
    add_uv_box("F1_RearGal_Led",   (0.28, 5.80, 0.014), (0.0, +10.20, z0 + 0.007), mats["led_cyan"], col_vis)
    add_uv_box("F1_RearGal_Skylight", (1.40, 5.40, 0.06), (0.0, +10.20, 4.76), mats["led_white"], col_vis)
    for tag, sx in (("L", -1.0), ("R", +1.0)):
        add_uv_box(f"F1_RearGal_Wall_{tag}", (0.20, 6.00, 4.90), (sx * 2.48, +10.20, 2.45), mats["wall_white"], col_vis)
        add_uv_box(f"F1_RearGal_Dado_{tag}", (0.24, 5.90, 0.52), (sx * 2.44, +10.20, 0.36), mats["spd_cobalt"], col_vis)
        add_col_box(f"COL_F1_RearGal_Wall_{tag}", (0.26, 6.00, 4.90), (sx * 2.48, +10.20, 2.45), mats["col_proxy"], col_col_wl)
    add_spd_corridor_ribs_and_lights("F1_RearGal", 0.0, +7.60, +12.80, 4.72, 0.0, 4.82, mats, col_vis, axis="Y")

    # --- E) F1 GRAND SECURITY ATRIUM & TWIN DEKAMACHINE HANGARS (29.6m x 18.0m, H=10.50m!) ---
    add_l_floor_slab("F1_Floor", z0, 0.24, -14.8, +14.8, -10.8, mats["floor_light"], mats["col_proxy"], col_vis, col_col_fl)
    add_l_ceiling_slab("F1_Ceil", ceil_h, 0.30, -14.8, +14.8, -10.8, mats["wall_dark"], col_vis, mats["col_proxy"], col_col_wl)

    add_sign_quad("F1_Floor_SPDEmblem", 7.00, 7.00, (0.0, -4.60, z0 + 0.010), "+Z", mats["tex_emblem"], col_vis)

    # Color-Coded Wayfinding Floor Lanes: AMBER -> STAIRS (-X) | CYAN -> ELEVATOR (+X)
    add_uv_box("F1_Lane_StairsX",    (9.20, 0.28, 0.014), (-4.40, +2.60, z0 + 0.007), mats["safety_amber"], col_vis)
    add_uv_box("F1_Lane_StairsY",    (0.28, 2.00, 0.014), (-8.80, +3.50, z0 + 0.007), mats["safety_amber"], col_vis)
    add_uv_box("F1_Lane_ElevX",      (10.0, 0.28, 0.014), (+4.80, +2.60, z0 + 0.007), mats["led_cyan"], col_vis)
    add_uv_box("F1_Lane_ElevY",      (0.28, 4.80, 0.014), (+9.60, +4.90, z0 + 0.007), mats["led_cyan"], col_vis)
    add_uv_box("F1_Lane_FromFront",  (0.28, 13.6, 0.014), (+7.63, -4.00, z0 + 0.007), mats["led_cyan"], col_vis)
    add_uv_box("F1_Lane_FromRear",   (0.28, 4.80, 0.014), (0.00,  +4.90, z0 + 0.007), mats["led_cyan"], col_vis)

    # Twin DekaMachine Hangar Bays (West = PatStriker #01 | East = PatGyrer #02) + Blast Doors + Space-Frame Trusses!
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F1_HangarPad_{tag}",    (4.60, 11.8, 0.016), (sx * 12.35, -4.60, z0 + 0.008), mats["floor_hangar"], col_vis, tile_m=3.0)
        add_uv_box(f"F1_HangarBorder_{tag}", (0.20, 11.8, 0.020), (sx * 10.05, -4.60, z0 + 0.010), mats["safety_amber"], col_vis)
        # Real 3D Interlocking Corrugated Steel Launch Blast Door + Double-Rail Side Tracks, Roller Hood & Hydraulic Rams!
        add_uv_box(f"F1_BlastFrame_{tag}", (0.48, 8.40, 6.50), (sx * 14.56, -4.60, 3.25), mats["wall_dark"], col_vis, bevel_w=0.05)
        add_uv_box(f"F1_BlastHood_{tag}",  (0.76, 8.50, 0.78), (sx * 14.34, -4.60, 6.32), mats["alloy_dark"], col_vis, bevel_w=0.05)
        for sy_tr in (-8.48, -0.72):
            add_uv_box(f"F1_BlastTrack_{tag}_{int(sy_tr*10)}", (0.56, 0.32, 6.10), (sx * 14.34, sy_tr, 3.05), mats["chrome"], col_vis)
            lib.add_cyl(f"F1_BlastHydrCyl_{tag}_{int(sy_tr*10)}", 0.14, 3.60, (sx * 14.12, sy_tr + (0.36 if sy_tr < -4.0 else -0.36), 4.10), mats["alloy_dark"], col_vis, verts=12)
            lib.add_cyl(f"F1_BlastHydrRod_{tag}_{int(sy_tr*10)}", 0.08, 2.20, (sx * 14.12, sy_tr + (0.36 if sy_tr < -4.0 else -0.36), 1.65), mats["chrome"],     col_vis, verts=10)
        # 10 Real 3D Interlocking Beveled Corrugated Horizontal Steel Slats + Center Vertical Seam + 3D Caution Floor Bumper
        add_uv_box(f"F1_BlastBacking_{tag}", (0.20, 7.60, 5.80), (sx * 14.44, -4.60, 2.95), mats["wall_steel"], col_vis)
        for sli in range(10):
            slz = 0.42 + sli * 0.56
            add_uv_box(f"F1_BlastSlat_{tag}_{sli}", (0.26, 7.45, 0.40), (sx * 14.30, -4.60, slz), mats["alloy_dark"] if sli % 2 == 0 else mats["wall_steel"], col_vis, bevel_w=0.03)
        add_uv_box(f"F1_BlastCenterRib_{tag}", (0.32, 0.24, 5.75), (sx * 14.24, -4.60, 2.95), mats["wall_dark"], col_vis)
        add_uv_box(f"F1_BlastFloorBump_{tag}", (0.56, 7.90, 0.24), (sx * 14.22, -4.60, 0.12), mats["safety_amber"], col_vis, bevel_w=0.03)
        add_col_box(f"COL_F1_BlastBump_{tag}", (0.64, 8.00, 0.34), (sx * 14.22, -4.60, 0.17), mats["col_proxy"], col_col_wl)
        add_sign_quad(f"F1_HangarSign_{tag}", 5.20, 1.04, (sx * 14.38, -4.60, 7.25), "-X" if sx > 0 else "+X", mats["tex_hangar"], col_vis)
        # Overhead Red/Amber Scramble Warning Beacons above Launch Blast Door
        for by in (-7.8, -1.4):
            add_uv_box(f"F1_Beacon_{tag}_{by:+.1f}", (0.30, 0.30, 0.42), (sx * 14.32, by, 6.45), mats["led_red"], col_vis)
        # Monumental Chamfered Hangar Steel Columns FLANKING the 7.6m Blast Door (NEVER slicing its center!)
        for hy in (-9.4, +0.2):
            add_uv_box(f"F1_RibCol_{tag}_{hy:+.0f}", (0.86, 0.86, ceil_h), (sx * 14.35, hy, ceil_h * 0.5), mats["wall_steel"], col_vis)
            add_uv_box(f"F1_RibBand_{tag}_{hy:+.0f}",(0.92, 0.92, 0.52),  (sx * 14.32, hy, 1.70), mats["safety_amber"], col_vis)
            add_uv_box(f"F1_RibLed_{tag}_{hy:+.0f}", (0.94, 0.14, 5.20),  (sx * 14.28, hy, 5.40), mats["led_cobalt"], col_vis)
            add_col_box(f"COL_F1_RibCol_{tag}_{hy:+.0f}", (0.94, 0.94, ceil_h), (sx * 14.35, hy, ceil_h * 0.5), mats["col_proxy"], col_col_wl)

    # F1 Security Hangar Bays kept clean (5 real 1:1 DekaMachines now live canonically in Sub-Level B1 Vault via Glass Turbolift [0]!)
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F1_ServicePodium_{tag}", (3.40, 6.20, 0.14), (sx * 12.35, -4.60, z0 + 0.07), mats["wall_dark"], col_vis, bevel_w=0.04)
        add_uv_box(f"F1_ServiceTrim_{tag}",   (3.52, 6.32, 0.04), (sx * 12.35, -4.60, z0 + 0.15), mats["safety_amber"], col_vis)
        add_walkable_raised_deck(f"COL_F1_ServicePodium_{tag}", (3.44, 6.24), 0.14, (sx * 12.35, -4.60, z0), 0.0, mats["col_proxy"], col_col_fl, bevel_m=0.34)
        add_uv_box(f"F1_ServiceKiosk_{tag}",  (0.65, 1.25, 1.35), (sx * 10.65, -4.60, z0 + 0.68), mats["wall_steel"], col_vis, bevel_w=0.03)
        add_sign_quad(f"F1_ServiceScr_{tag}", 1.05, 0.56, (sx * 10.28, -4.60, z0 + 1.12), "-X" if sx > 0 else "+X", mats["tex_bay_roster"], col_vis)
        add_col_box(f"COL_F1_ServiceKiosk_{tag}", (0.75, 1.35, 1.50), (sx * 10.65, -4.60, z0 + 0.75), mats["col_proxy"], col_col_wl)

    # Authentic Diagonal Steel Space-Frame Truss Arches soaring across 10.5m F1 ceiling (#24!)
    for hy in (-9.2, -5.2, -1.2, +2.8):
        add_space_frame_truss(f"F1_Truss_{hy:+.0f}", -14.4, +14.4, hy, ceil_h - 1.25, ceil_h - 0.18, mats, col_vis)

    # Perimeter Walls (Metric PBR Panel Plating!)
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F1_WallSide_{tag}",     (0.28, 18.2, ceil_h), (sx * 14.85, -1.80, ceil_h * 0.5), mats["wall_white"], col_vis)
        add_uv_box(f"F1_WallSideBand_{tag}", (0.34, 17.8, 0.85),   (sx * 14.78, -1.80, 1.55), mats["spd_cobalt"], col_vis)
        add_uv_box(f"F1_WallSideLed_{tag}",  (0.36, 17.6, 0.14),   (sx * 14.76, -1.80, 8.80), mats["led_cyan"], col_vis)
        add_col_box(f"COL_F1_WallSide_{tag}",(0.36, 18.4, ceil_h), (sx * 14.85, -1.80, ceil_h * 0.5), mats["col_proxy"], col_col_wl)
    for idx, (xa, xb) in enumerate(((-14.8, -1.52), (+1.52, +5.34), (+9.92, +14.8))):
        w = xb - xa
        add_uv_box(f"F1_WallFront_{idx}",     (w, 0.28, ceil_h), (0.5 * (xa + xb), -10.80, ceil_h * 0.5), mats["wall_white"], col_vis)
        add_uv_box(f"F1_WallFrontBand_{idx}", (w - 0.1, 0.34, 0.80), (0.5 * (xa + xb), -10.75, 1.55), mats["spd_cobalt"], col_vis)
        add_col_box(f"COL_F1_WallFront_{idx}",(w, 0.36, ceil_h), (0.5 * (xa + xb), -10.80, ceil_h * 0.5), mats["col_proxy"], col_col_wl)
    # Seal the upper recess directly above the Canyon airlock behind reception with bright S.P.D. panel + icy backlit transom!
    add_uv_box("F1_WallFront_OverCanyon", (3.24, 0.28, ceil_h - 3.05), (0.0, -10.80, 3.05 + (ceil_h - 3.05) * 0.5), mats["wall_white"], col_vis)
    add_uv_box("F1_Canyon_TransomBar",    (3.12, 0.10, 0.26), (0.0, -10.64, 3.68), mats["led_ice"], col_vis)
    add_uv_box("F1_Canyon_UpperAccent",   (2.60, 0.10, 0.20), (0.0, -10.64, 6.40), mats["led_cyan"], col_vis)
    for idx, (xa, xb) in enumerate(((-14.8, -12.00), (-5.00, -2.42), (+2.42, +8.28), (+10.92, +14.8))):
        w = xb - xa
        add_uv_box(f"F1_WallRear_{idx}",     (w, 0.28, ceil_h), (0.5 * (xa + xb), +7.20, ceil_h * 0.5), mats["wall_white"], col_vis)
        add_col_box(f"COL_F1_WallRear_{idx}",(w, 0.36, ceil_h), (0.5 * (xa + xb), +7.20, ceil_h * 0.5), mats["col_proxy"], col_col_wl)
    add_uv_box("F1_WallRear_OverHub", (4.90, 0.28, ceil_h - 4.90), (0.0, +7.20, 4.90 + (ceil_h - 4.90) * 0.5), mats["wall_white"], col_vis)
    add_col_box("COL_F1_WallRear_OverHub", (4.96, 0.36, ceil_h - 4.90), (0.0, +7.20, 4.90 + (ceil_h - 4.90) * 0.5), mats["col_proxy"], col_col_wl)

    # Upgraded Central S.P.D. Security Desk w/ Backlit Console Keyboards + 3 Angled Monitors + 2 Chairs!
    add_uv_box("F1_Desk_Base", (5.20, 1.32, 1.04), (0.0, -0.40, 0.52), mats["wall_steel"], col_vis, bevel_w=0.03)
    add_uv_box("F1_Desk_Top",  (5.48, 1.48, 0.12), (0.0, -0.40, 1.08), mats["spd_navy"], col_vis, bevel_w=0.02)
    add_uv_box("F1_Desk_Band", (5.26, 1.36, 0.26), (0.0, -0.40, 0.72), mats["spd_cobalt"], col_vis)
    add_uv_box("F1_Desk_Led",  (4.80, 1.38, 0.06), (0.0, -0.40, 0.14), mats["led_cyan"], col_vis)
    add_sign_quad("F1_Desk_KeysL", 1.80, 0.72, (-1.25, -0.35, 1.16), "+Z", mats["tex_console"], col_vis, rot_deg=(-12, 0, 0))
    add_sign_quad("F1_Desk_KeysR", 1.80, 0.72, (+1.25, -0.35, 1.16), "+Z", mats["tex_console"], col_vis, rot_deg=(-12, 0, 0))
    add_col_box("COL_F1_Desk", (5.55, 1.56, 1.25), (0.0, -0.40, 0.62), mats["col_proxy"], col_col_wl)
    for sx in (-1.65, 0.0, +1.65):
        add_uv_box(f"F1_DeskMonBox_{sx:+.1f}", (1.06, 0.08, 0.56), (sx, -0.78, 1.48), mats["wall_dark"], col_vis, rot_deg=(-16.0, 0.0, 0.0))
        add_sign_quad(f"F1_DeskMonScr_{sx:+.1f}", 0.98, 0.48, (sx, -0.83, 1.49), "-Y", mats["tex_radar"], col_vis)
    add_ergonomic_chair("F1_ChairL", (-1.15, +0.62, z0), 0.0, mats["r_blue"], mats, col_vis, col_col=col_col_wl)
    add_ergonomic_chair("F1_ChairR", (+1.15, +0.62, z0), 0.0, mats["r_blue"], mats, col_vis, col_col=col_col_wl)

    # Illuminated 68m Cutaway Directory + Floor Banner + Double-Sided Wayfinding Signs
    add_uv_box("F1_DirFrame", (4.60, 0.20, 3.80), (+5.35, +7.00, 2.55), mats["wall_dark"], col_vis)
    add_sign_quad("F1_DirMap", 4.30, 3.50, (+5.35, +6.88, 2.55), "-Y", mats["tex_cutaway"], col_vis)
    add_sign_quad("F1_FloorBanner", 4.60, 1.02, (0.0, +6.98, 5.95), "-Y", mats["tex_F1"], col_vis)
    add_sign_quad("F1_RearArchLogo", 4.40, 1.10, (0.0, +6.98, 8.20), "-Y", mats["tex_spd_arch"], col_vis)

    add_hanging_wayfinding_board("F1_Way_Center", (0.0, +2.60, 4.85), 6.20, 1.30, mats["tex_way_both"], mats["tex_way_both"], mats, col_vis, ceil_h)
    add_sign_quad("F1_Way_StairPortal", 4.40, 1.00, (-8.50, +4.08, 4.55), "-Y", mats["tex_way_stairs"], col_vis)
    add_sign_quad("F1_Way_B1StairSign", 3.20, 0.80, (-6.75, +5.75, 2.95), "-Y", mats["tex_B1"], col_vis)
    # Glowing amber floor strip & chevron pointing straight into the descending East F1->B1 flight (`X=-6.75, Y=+4.2..+5.75`)!
    add_uv_box("F1_Lane_B1Down", (0.36, 2.40, 0.018), (-6.75, +4.55, z0 + 0.010), mats["safety_amber"], col_vis)
    add_uv_box("F1_Lane_B1ChevL", (0.85, 0.18, 0.020), (-7.05, +5.45, z0 + 0.011), mats["safety_amber"], col_vis, rot_deg=(0.0, 0.0, +38.0))
    add_uv_box("F1_Lane_B1ChevR", (0.85, 0.18, 0.020), (-6.45, +5.45, z0 + 0.011), mats["safety_amber"], col_vis, rot_deg=(0.0, 0.0, -38.0))
    add_sign_quad("F1_Way_ElevPortal",  4.20, 0.96, (+9.60, +7.04, 4.30), "-Y", mats["tex_way_elev"], col_vis)

    for ly in (-7.2, -3.2, +0.8):
        for lx in (-8.5, 0.0, +8.5):
            add_uv_box(f"F1_Light_{lx:+.0f}_{ly:+.0f}", (4.20, 0.52, 0.08), (lx, ly, ceil_h - 0.06), mats["led_white"], col_vis)


# =============================================================================
# 2. ZERO-BUG GRAND OPEN-ATRIUM SWITCHBACK STAIRCASE (B1 -11.2m <-> F1..F5 +48.0m, EXACT WEDGE COLLIDERS!)
# =============================================================================
def build_grand_open_stairwell(mats, col_stair, col_col_fl, col_col_ramp, col_col_wl):
    n_loops = 12
    n_sub_loops = 3  # 3 gentle 24.0-deg subterranean loops connecting F1 (+0.02m) seamlessly down to B1 Vault (-11.20m)!
    y_s0, y_s1 = STAIR_Y0, STAIR_Y0 + 1.60
    y_n0, y_n1 = STAIR_Y1 - 1.60, STAIR_Y1
    run_y = y_n0 - y_s1
    x_w0, x_w1 = -11.80, -8.70
    x_e0, x_e1 = -8.30,  -5.20
    x_cx = 0.5 * (STAIR_X0 + STAIR_X1)
    w_tot = STAIR_X1 - STAIR_X0
    d_tot = STAIR_Y1 - STAIR_Y0
    z_b1 = FLOOR_ZS["B1"]          # -11.20m
    z_top_shaft = FLOOR_ZS["F5"] + 3.60
    total_h = z_top_shaft - z_b1   # 62.82m (B1 .. F5 roof!)
    z_mid_shaft = 0.5 * (z_b1 + z_top_shaft)
    z_f5 = FLOOR_ZS["F5"]
    sub_h = abs(z_b1)              # 11.20m subterranean dark steel enclosure below Z=0!

    add_uv_box("Stair_CenterBeacon", (0.20, 0.20, total_h), (x_cx, 7.90, z_mid_shaft), mats["safety_amber"], col_stair)
    add_uv_box("Stair_CenterSpine",  (0.28, 0.28, total_h), (x_cx, 7.90, z_mid_shaft), mats["wall_dark"], col_stair)
    add_col_box("COL_Stair_CenterSpine", (0.36, 0.36, total_h), (x_cx, 7.90, z_mid_shaft), mats["col_proxy"], col_col_wl)

    # Above-ground F1..F5 white/glass stairwell casing (Z = 0 .. +51.62m)
    abv_h = z_top_shaft
    add_uv_box("Stair_Wall_West",  (0.22, d_tot + 0.2, abv_h), (STAIR_X0 - 0.11, 7.90, abv_h * 0.5), mats["wall_white"], col_stair)
    add_uv_box("Stair_Wall_North", (w_tot + 0.2, 0.22, abv_h), (x_cx, STAIR_Y1 + 0.11, abv_h * 0.5), mats["wall_white"], col_stair)
    add_uv_box("Stair_Roof_Cap",   (w_tot + 0.4, d_tot + 0.4, 0.26), (x_cx, 7.90, z_top_shaft + 0.13), mats["wall_dark"], col_stair)
    add_uv_box("Stair_Wall_EastGlass_Low", (0.10, d_tot, z_f5), (STAIR_X1 + 0.05, 7.90, z_f5 * 0.5), mats["glass_clear"], col_stair)
    add_uv_box("Stair_Wall_EastGlass_F5N", (0.10, 4.40, z_top_shaft - z_f5), (STAIR_X1 + 0.05, +9.40, 0.5 * (z_f5 + z_top_shaft)), mats["glass_clear"], col_stair)
    # Subterranean B1 dark industrial steel stairwell casing (Z = -11.20 .. 0.00m -> 0 outdoor blue glass bleed in B1!)
    add_uv_box("Stair_SubWall_West",  (0.24, d_tot + 0.2, sub_h), (STAIR_X0 - 0.12, 7.90, -sub_h * 0.5), mats["wall_dark"],  col_stair)
    add_uv_box("Stair_SubWall_North", (w_tot + 0.2, 0.24, sub_h), (x_cx, STAIR_Y1 + 0.12, -sub_h * 0.5), mats["wall_dark"],  col_stair)
    add_uv_box("Stair_SubWall_East",  (0.24, d_tot + 0.2, sub_h), (STAIR_X1 + 0.12, 7.90, -sub_h * 0.5), mats["wall_steel"], col_stair)
    for my in (4.30, 6.80, 9.20, 11.50):
        mh = z_top_shaft if my >= 7.0 else z_f5
        add_uv_box(f"Stair_EastPost_{my:.1f}", (0.18, 0.18, mh - z_b1), (STAIR_X1 + 0.05, my, 0.5 * (z_b1 + mh)), mats["chrome"], col_stair)

    add_col_box("COL_Stair_West",     (0.30, d_tot + 0.4, total_h), (STAIR_X0 - 0.15, 7.90, z_mid_shaft), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Stair_North",    (w_tot + 0.4, 0.30, total_h), (x_cx, STAIR_Y1 + 0.15, z_mid_shaft), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Stair_East_Low", (0.28, d_tot + 0.2, z_f5 - z_b1), (STAIR_X1 + 0.14, 7.90, 0.5 * (z_b1 + z_f5)), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Stair_East_F5N", (0.28, 4.50, z_top_shaft - z_f5), (STAIR_X1 + 0.14, +9.45, 0.5 * (z_f5 + z_top_shaft)), mats["col_proxy"], col_col_wl)

    # Open South Portals at ALL 6 levels: B1 (-11.20m) + F1..F5!
    active_levels = [("B1", -11.20), ("F1", 0.02), ("F2", 12.00), ("F3", 28.00), ("F4", 40.00), ("F5", 48.02)]
    portal_h = 3.45
    z_cur = z_b1
    for fkey, fz in active_levels:
        if fz > z_cur + 0.05:
            h_seg = fz - z_cur
            mat_seg = mats["wall_steel"] if z_cur < -0.5 else mats["glass_clear"]
            add_uv_box(f"Stair_SouthGlass_{fkey}", (w_tot, 0.14 if z_cur < -0.5 else 0.10, h_seg), (x_cx, STAIR_Y0 - 0.05, z_cur + h_seg * 0.5), mat_seg, col_stair)
            add_col_box(f"COL_Stair_South_{fkey}", (w_tot + 0.2, 0.24, h_seg), (x_cx, STAIR_Y0 - 0.06, z_cur + h_seg * 0.5), mats["col_proxy"], col_col_wl)
        add_uv_box(f"Stair_PortalBeam_{fkey}", (w_tot, 0.28, 0.42), (x_cx, STAIR_Y0 - 0.05, fz + portal_h + 0.21), mats["safety_amber"], col_stair)
        add_sign_quad(f"Stair_PortalSign_{fkey}", 3.80, 0.84, (x_cx, STAIR_Y0 - 0.21, fz + portal_h + 0.26), "-Y", mats[f"tex_{fkey}"], col_stair)
        z_cur = fz + portal_h
    if z_top_shaft > z_cur:
        h_top = z_top_shaft - z_cur
        add_uv_box("Stair_SouthTop", (w_tot, 0.18, h_top), (x_cx, STAIR_Y0 - 0.05, z_cur + h_top * 0.5), mats["wall_white"], col_stair)
        add_col_box("COL_Stair_SouthTop", (w_tot + 0.2, 0.24, h_top), (x_cx, STAIR_Y0 - 0.06, z_cur + h_top * 0.5), mats["col_proxy"], col_col_wl)

    # Build continuous switchback loop specs: 3 subterranean loops (B1 -11.20 -> F1 +0.02) + 12 above-ground loops (F1 +0.02 -> F5 +48.02)!
    loop_specs = []
    sub_step = (FLOOR_ZS["F1"] - z_b1) / float(n_sub_loops)  # 3.74m/loop -> 1.87m/flight (24.0 deg!)
    for sk in range(n_sub_loops):
        zb_s = z_b1 + sk * sub_step
        zt_s = FLOOR_ZS["F1"] if sk == (n_sub_loops - 1) else (z_b1 + (sk + 1) * sub_step)
        zm_s = 0.5 * (zb_s + zt_s)
        loop_specs.append((f"S{sk}", zb_s, zm_s, zt_s, True))
    for k in range(n_loops):
        z_bot = FLOOR_ZS["F1"] if k == 0 else k * 4.00
        z_mid = k * 4.00 + 2.00
        z_top = FLOOR_ZS["F5"] if k == (n_loops - 1) else (k * 4.00 + 4.00)
        loop_specs.append((str(k), z_bot, z_mid, z_top, False))

    sub_nosing_specs = []
    for ktag, z_bot, z_mid, z_top, is_sub in loop_specs:
        l_thk = 0.20
        mat_land = mats["floor_light"]
        add_uv_box(f"Stair_LandS_{ktag}", (w_tot, 1.60, l_thk), (x_cx, 0.5 * (y_s0 + y_s1), z_bot - l_thk * 0.5), mat_land, col_stair, tile_m=1.8)
        add_col_box(f"COL_Stair_LandS_{ktag}", (w_tot + 0.08, 1.64, l_thk), (x_cx, 0.5 * (y_s0 + y_s1), z_bot - l_thk * 0.5), mats["col_proxy"], col_col_fl)
        add_uv_box(f"Stair_LandLed_{ktag}", (5.40, 0.20, 0.05), (x_cx, 5.00, z_bot + 3.45), mats["led_white"], col_stair)
        add_uv_box(f"Stair_WallBandW_{ktag}", (0.08, d_tot - 0.2, 0.36), (STAIR_X0 + 0.04, 7.90, z_bot + 1.30), mats["safety_amber"], col_stair)
        add_uv_box(f"Stair_WallBandN_{ktag}", (w_tot - 0.2, 0.08, 0.36), (x_cx, STAIR_Y1 - 0.04, z_mid + 1.30), mats["spd_cobalt"], col_stair)

        add_uv_box(f"Stair_LandN_{ktag}", (w_tot, 1.60, 0.20), (x_cx, 0.5 * (y_n0 + y_n1), z_mid - 0.10), mat_land, col_stair, tile_m=1.8)
        add_col_box(f"COL_Stair_LandN_{ktag}", (w_tot + 0.08, 1.64, 0.20), (x_cx, 0.5 * (y_n0 + y_n1), z_mid - 0.10), mats["col_proxy"], col_col_fl)
        add_uv_box(f"Stair_LandNLed_{ktag}", (5.40, 0.20, 0.05), (x_cx, 10.80, z_mid + 3.45), mats["led_white"], col_stair)

        flights = [
            (f"L{ktag}_W", x_w0, x_w1, y_s1, y_n0, z_bot, z_mid, +1.0),
            (f"L{ktag}_E", x_e0, x_e1, y_n0, y_s1, z_mid, z_top, -1.0),
        ]
        n_steps = 12
        for ftag, fx0, fx1, ya, yb, za, zb, ydir in flights:
            fx_c = 0.5 * (fx0 + fx1)
            fw = fx1 - fx0
            dz = zb - za
            dy_step = (yb - ya) / n_steps
            dz_step = dz / n_steps

            bm_f = bmesh.new()
            for si in range(n_steps):
                sy0 = ya + si * dy_step
                sy1 = sy0 + dy_step
                sz_top = za + (si + 0.5) * dz_step
                sz_bot = max(z_b1, sz_top - 0.24)
                y_lo, y_hi = min(sy0, sy1), max(sy0, sy1)
                ret = bmesh.ops.create_cube(bm_f, size=1.0)
                for v in ret["verts"]:
                    v.co.x = fx_c + v.co.x * fw
                    v.co.y = 0.5 * (y_lo + y_hi) + v.co.y * (y_hi - y_lo + 0.01)
                    v.co.z = 0.5 * (sz_bot + sz_top) + v.co.z * (sz_top - sz_bot)
                if is_sub:
                    # Crisp bright amber step-nosing strip on every descending B1 step so stairs pop immediately from F1!
                    nose_y = y_lo + 0.05 if ydir > 0 else y_hi - 0.05
                    sub_nosing_specs.append(((fw - 0.14, 0.08, 0.025), (fx_c, nose_y, sz_top + 0.012)))
            bmesh.ops.recalc_face_normals(bm_f, faces=bm_f.faces)
            me_f = bpy.data.meshes.new(f"Stair_Steps_{ftag}")
            bm_f.to_mesh(me_f)
            bm_f.free()
            ob_f = bpy.data.objects.new(f"Stair_Steps_{ftag}", me_f)
            apply_metric_box_uv(ob_f, tile_m=1.6)
            ob_f.data.materials.append(mat_land)
            lib.link_to_col(ob_f, col_stair)

            add_stair_wedge_collider(f"COL_Stair_Wedge_{ftag}", fx0 - 0.02, fx1 + 0.02, ya, yb, za, zb, mats["col_proxy"], col_col_ramp)

            slope_len = math.hypot(run_y, dz)
            slope_deg = math.degrees(math.atan2(dz, run_y))
            rot_x = slope_deg if ydir > 0 else -slope_deg
            yc = 0.5 * (ya + yb)
            zc = 0.5 * (za + zb)
            rail_x = fx1 - 0.04 if ydir > 0 else fx0 + 0.04
            add_uv_box(f"Stair_Handrail_{ftag}",  (0.07, slope_len, 0.07), (rail_x, yc, zc + 1.02), mats["chrome"], col_stair, rot_deg=(rot_x, 0.0, 0.0))
            add_uv_box(f"Stair_GlassRail_{ftag}", (0.04, slope_len, 0.84), (rail_x, yc, zc + 0.56), mats["glass_clear"], col_stair, rot_deg=(rot_x, 0.0, 0.0))
            add_uv_box(f"Stair_EdgeLed_{ftag}",   (0.05, slope_len, 0.05), (rail_x, yc, zc + 0.06), mats["safety_amber"], col_stair, rot_deg=(rot_x, 0.0, 0.0))
            add_stair_rail_prism_collider(f"COL_Stair_Guard_{ftag}", rail_x, 0.08, ya, yb, za, zb, 1.95, mats["col_proxy"], col_col_wl)

    add_batched_boxes("Stair_SubNosing_Amber", sub_nosing_specs, mats["safety_amber"], col_stair)
    add_uv_box("Stair_LandS_TopF5", (w_tot, 1.60, 0.20), (x_cx, 0.5 * (y_s0 + y_s1), z_f5 - 0.10), mats["floor_light"], col_stair, tile_m=1.8)
    add_col_box("COL_Stair_LandS_TopF5", (w_tot + 0.08, 1.64, 0.20), (x_cx, 0.5 * (y_s0 + y_s1), z_f5 - 0.10), mats["col_proxy"], col_col_fl)
    add_uv_box("Stair_F5Top_WestShoe", (3.10, 0.10, 0.08), (-10.25, y_s1, z_f5 + 0.04), mats["chrome"], col_stair)
    add_uv_box("Stair_F5Top_WestRail", (3.04, 0.06, 0.96), (-10.25, y_s1, z_f5 + 0.56), mats["glass_clear"], col_stair)
    add_uv_box("Stair_F5Top_WestTop",  (3.10, 0.10, 0.08), (-10.25, y_s1, z_f5 + 1.08), mats["chrome"], col_stair)
    for px_w in (-11.80, -8.70):
        add_uv_box(f"Stair_F5Top_WestPost_{px_w:+.1f}", (0.12, 0.12, 1.12), (px_w, y_s1, z_f5 + 0.56), mats["chrome"], col_stair)
    # Full floor-to-ceiling 3.55m fall-guard sealing BOTH West Stair Railing AND F5 Concourse East Side Gap (Y in [5.80..7.26]) -> 0% 48m void fall!
    add_col_box("COL_Stair_F5Top_WestRail", (3.18, 0.22, 3.55), (-10.25, y_s1, z_f5 + 1.775), mats["col_proxy"], col_col_wl)
    add_uv_box("Stair_F5Concourse_SideShoe",  (0.10, 1.38, 0.08), (STAIR_X1 + 0.04, 6.49, z_f5 + 0.04), mats["chrome"], col_stair)
    add_uv_box("Stair_F5Concourse_SideGlass", (0.06, 1.32, 0.96), (STAIR_X1 + 0.04, 6.49, z_f5 + 0.56), mats["glass_clear"], col_stair)
    add_uv_box("Stair_F5Concourse_SideTop",   (0.10, 1.38, 0.08), (STAIR_X1 + 0.04, 6.49, z_f5 + 1.08), mats["chrome"], col_stair)
    for py_s in (5.80, 7.18):
        add_uv_box(f"Stair_F5Concourse_Post_{py_s:.2f}", (0.12, 0.12, 1.12), (STAIR_X1 + 0.04, py_s, z_f5 + 0.56), mats["chrome"], col_stair)
    add_col_box("COL_Stair_F5Concourse_Guard",(0.26, 1.56, 3.55), (STAIR_X1 + 0.04, 6.53, z_f5 + 1.775), mats["col_proxy"], col_col_wl)


# =============================================================================
# 3. OVERSIZED PANORAMIC GLASS TURBOLIFT (4.4m SHAFT, 4.04x4.04m CABIN, 2.6m WIDE DOORS!)
# =============================================================================
def build_oversized_glass_elevator(mats, col_shaft, col_col_wl, col_dyn):
    z_bot = FLOOR_ZS["B1"] - 0.60   # -11.80m (reaches cleanly below Sub-Level B1 floor!)
    z_top = 52.00
    total_h = z_top - z_bot         # 63.80m
    z_mid = 0.5 * (z_bot + z_top)   # +20.10m
    sw = ELEV_X1 - ELEV_X0
    sd = ELEV_Y1 - ELEV_Y0

    for sx in (-1.0, +1.0):
        for sy in (-1.0, +1.0):
            add_uv_box(f"Elev_Col_{sx:+.0f}_{sy:+.0f}", (0.24, 0.24, total_h), (ELEV_CX + sx * 2.10, ELEV_CY + sy * 2.10, z_mid), mats["chrome"], col_shaft)
    for sx in (-1.0, +1.0):
        add_uv_box(f"Elev_LedRail_{sx:+.0f}", (0.10, 0.12, total_h), (ELEV_CX + sx * 1.98, ELEV_Y1 - 0.16, z_mid), mats["led_cyan"], col_shaft)
    for zi in range(-12, 53, 4):
        z = max(z_bot + 0.20, float(zi))
        add_uv_box(f"Elev_RingBack_{zi}", (sw, 0.20, 0.28), (ELEV_CX, ELEV_Y1, z), mats["spd_cobalt"], col_shaft)
        add_uv_box(f"Elev_RingL_{zi}",    (0.20, sd, 0.28), (ELEV_X0, ELEV_CY, z), mats["spd_cobalt"], col_shaft)
        add_uv_box(f"Elev_RingR_{zi}",    (0.20, sd, 0.28), (ELEV_X1, ELEV_CY, z), mats["spd_cobalt"], col_shaft)

    # Dark subterranean bunker casing sealing elevator shaft below ground (`Z = -11.6 .. -0.3m`) -> 0 outdoor blue glass/sky illusion in B1!
    z_sub_h = 11.30
    z_sub_c = -11.60 + z_sub_h * 0.5
    add_uv_box("Elev_SubSeal_Back",  (sw + 0.12, 0.24, z_sub_h), (ELEV_CX, ELEV_Y1 + 0.06, z_sub_c), mats["wall_dark"],  col_shaft)
    add_uv_box("Elev_SubSeal_Left",  (0.24, sd + 0.12, z_sub_h), (ELEV_X0 - 0.06, ELEV_CY, z_sub_c), mats["wall_dark"],  col_shaft)
    add_uv_box("Elev_SubSeal_Right", (0.24, sd + 0.12, z_sub_h), (ELEV_X1 + 0.06, ELEV_CY, z_sub_c), mats["wall_dark"],  col_shaft)
    add_uv_box("Elev_SubSeal_Front", (sw + 0.12, 0.22, z_sub_h - 3.30), (ELEV_CX, ELEV_Y0 + 0.08, -11.20 + 3.30 + (z_sub_h - 3.30) * 0.5), mats["wall_steel"], col_shaft)
    # Above-ground panoramic glass shaft starts cleanly at Z = 0.0m (`F1..F5`)!
    z_abv_h = z_top - 0.0
    z_abv_c = 0.5 * z_top
    add_uv_box("Elev_ShaftGlass_Back",  (sw - 0.2, 0.06, z_abv_h), (ELEV_CX, ELEV_Y1 - 0.04, z_abv_c), mats["glass_clear"], col_shaft)
    add_uv_box("Elev_ShaftGlass_Left",  (0.06, sd - 0.2, z_abv_h), (ELEV_X0 + 0.04, ELEV_CY, z_abv_c), mats["glass_clear"], col_shaft)
    add_uv_box("Elev_ShaftGlass_Right", (0.06, sd - 0.2, z_abv_h), (ELEV_X1 - 0.04, ELEV_CY, z_abv_c), mats["glass_clear"], col_shaft)
    add_col_box("COL_Elev_ShaftBack",   (sw + 0.2, 0.26, total_h), (ELEV_CX, ELEV_Y1 + 0.10, z_mid), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Elev_ShaftLeft",   (0.26, sd + 0.2, total_h), (ELEV_X0 - 0.10, ELEV_CY, z_mid), mats["col_proxy"], col_col_wl)
    add_col_box("COL_Elev_ShaftRight",  (0.26, sd + 0.2, total_h), (ELEV_X1 + 0.10, ELEV_CY, z_mid), mats["col_proxy"], col_col_wl)
    # Bottom shaft pit floor slab directly under B1
    add_uv_box("Elev_PitFloor", (sw + 0.2, sd + 0.2, 0.40), (ELEV_CX, ELEV_CY, z_bot + 0.20), mats["wall_dark"], col_shaft)

    door_h = 2.82
    z_cur = z_bot
    for fkey, fz in FLOOR_ZS.items():
        if fz > z_cur + 0.05:
            h_seg = fz - z_cur
            add_uv_box(f"Elev_FrontGlass_{fkey}", (sw - 0.2, 0.08, h_seg), (ELEV_CX, ELEV_Y0 + 0.04, z_cur + h_seg * 0.5), mats["glass_clear"], col_shaft)
            add_col_box(f"COL_Elev_Front_{fkey}", (sw + 0.1, 0.24, h_seg), (ELEV_CX, ELEV_Y0, z_cur + h_seg * 0.5), mats["col_proxy"], col_col_wl)
        add_uv_box(f"Elev_PortalL_{fkey}",   (0.90, 0.30, door_h + 0.58), (ELEV_CX - 1.75, ELEV_Y0, fz + (door_h + 0.58) * 0.5), mats["wall_steel"], col_shaft)
        add_uv_box(f"Elev_PortalR_{fkey}",   (0.90, 0.30, door_h + 0.58), (ELEV_CX + 1.75, ELEV_Y0, fz + (door_h + 0.58) * 0.5), mats["wall_steel"], col_shaft)
        add_uv_box(f"Elev_PortalTop_{fkey}", (sw,   0.34, 0.58),          (ELEV_CX,        ELEV_Y0, fz + door_h + 0.29), mats["spd_cobalt"], col_shaft)
        # Sleek dark-navy LED display backplate so live 3D Label3D floor status reads razor-sharp (zero glow washout!)
        add_uv_box(f"Elev_IndLed_{fkey}",    (2.65, 0.14, 0.42),          (ELEV_CX,        ELEV_Y0 - 0.14, fz + door_h + 0.29), mats["wall_dark"], col_shaft)
        add_uv_box(f"Elev_CallBox_{fkey}", (0.30, 0.12, 0.56), (ELEV_CX + 1.72, ELEV_Y0 - 0.18, fz + 1.32), mats["wall_dark"], col_shaft)
        add_uv_box(f"Elev_CallBtn_{fkey}", (0.16, 0.14, 0.16), (ELEV_CX + 1.72, ELEV_Y0 - 0.20, fz + 1.36), mats["led_green"], col_shaft)
        add_col_box(f"COL_Elev_JambL_{fkey}", (0.92, 0.30, door_h + 0.6), (ELEV_CX - 1.76, ELEV_Y0, fz + (door_h + 0.6) * 0.5), mats["col_proxy"], col_col_wl)
        add_col_box(f"COL_Elev_JambR_{fkey}", (0.92, 0.30, door_h + 0.6), (ELEV_CX + 1.76, ELEV_Y0, fz + (door_h + 0.6) * 0.5), mats["col_proxy"], col_col_wl)

        for tag, sx in (("L", -1.0), ("R", +1.0)):
            d_col = lib.get_col(f"DYN_Elevator_FloorDoor_{fkey}_{tag}", parent=col_dyn)
            dx = ELEV_CX + sx * 0.65
            add_uv_box(f"ElevFDoor_Frame_{fkey}_{tag}", (1.29, 0.08, door_h),        (dx, ELEV_Y0 + 0.02, fz + door_h * 0.5), mats["chrome"], d_col)
            add_uv_box(f"ElevFDoor_Glass_{fkey}_{tag}", (1.06, 0.10, door_h - 0.38), (dx, ELEV_Y0 + 0.02, fz + door_h * 0.5), mats["glass_clear"], d_col)
            add_uv_box(f"ElevFDoor_Bar_{fkey}_{tag}",   (1.10, 0.11, 0.12),          (dx, ELEV_Y0 + 0.02, fz + 1.22), mats["spd_cobalt"], d_col)
        z_cur = fz + door_h
    if z_top > z_cur:
        h_top = z_top - z_cur
        add_uv_box("Elev_FrontGlass_Top", (sw - 0.2, 0.08, h_top), (ELEV_CX, ELEV_Y0 + 0.04, z_cur + h_top * 0.5), mats["glass_clear"], col_shaft)
        add_col_box("COL_Elev_Front_Top", (sw + 0.1, 0.24, h_top), (ELEV_CX, ELEV_Y0, z_cur + h_top * 0.5), mats["col_proxy"], col_col_wl)

    cab_col = lib.get_col("DYN_Elevator_Cabin", parent=col_dyn)
    cw, cd, ch = 4.04, 4.04, 3.28
    cx0, cy0, cz0 = ELEV_CX, ELEV_CY, FLOOR_ZS["F1"]
    add_uv_box("Cab_Floor",      (cw, cd, 0.02), (cx0, cy0, cz0 - 0.01), mats["floor_light"], cab_col, tile_m=1.6)
    add_uv_box("Cab_FloorTrimF", (cw - 0.24, 0.10, 0.016), (cx0, cy0 - cd * 0.5 + 0.10, cz0 + 0.008), mats["led_cyan"], cab_col)
    add_uv_box("Cab_FloorTrimB", (cw - 0.24, 0.10, 0.016), (cx0, cy0 + cd * 0.5 - 0.10, cz0 + 0.008), mats["led_cyan"], cab_col)
    add_uv_box("Cab_Ceiling",    (cw, cd, 0.24), (cx0, cy0, cz0 + ch + 0.12), mats["wall_dark"], cab_col)
    add_uv_box("Cab_CeilLed",    (2.80, 2.80, 0.06), (cx0, cy0, cz0 + ch - 0.03), mats["led_white"], cab_col)
    for sx in (-1.0, +1.0):
        for sy in (-1.0, +1.0):
            add_uv_box(f"Cab_Post_{sx:+.0f}_{sy:+.0f}", (0.16, 0.16, ch), (cx0 + sx * (cw * 0.5 - 0.08), cy0 + sy * (cd * 0.5 - 0.08), cz0 + ch * 0.5), mats["chrome"], cab_col)
    add_uv_box("Cab_BackKick",  (cw - 0.18, 0.10, 0.98), (cx0, cy0 + cd * 0.5 - 0.06, cz0 + 0.49), mats["wall_steel"], cab_col)
    add_uv_box("Cab_BackGlass", (cw - 0.28, 0.05, ch - 1.10), (cx0, cy0 + cd * 0.5 - 0.06, cz0 + 0.98 + (ch - 1.10) * 0.5), mats["glass_clear"], cab_col)
    add_uv_box("Cab_BackRail",  (cw - 0.44, 0.07, 0.07), (cx0, cy0 + cd * 0.5 - 0.18, cz0 + 1.02), mats["chrome"], cab_col)
    for tag, sx in (("L", -1.0), ("R", +1.0)):
        add_uv_box(f"Cab_SideKick_{tag}",  (0.10, cd - 0.18, 0.98), (cx0 + sx * (cw * 0.5 - 0.06), cy0, cz0 + 0.49), mats["wall_steel"], cab_col)
        add_uv_box(f"Cab_SideGlass_{tag}", (0.05, cd - 0.28, ch - 1.10), (cx0 + sx * (cw * 0.5 - 0.06), cy0, cz0 + 0.98 + (ch - 1.10) * 0.5), mats["glass_clear"], cab_col)
        add_uv_box(f"Cab_SideRail_{tag}",  (0.07, cd - 0.44, 0.07), (cx0 + sx * (cw * 0.5 - 0.18), cy0, cz0 + 1.02), mats["chrome"], cab_col)

    add_uv_box("Cab_DirFrame", (0.10, 0.92, 1.72), (cx0 + cw * 0.5 - 0.10, cy0 - 0.85, cz0 + 1.62), mats["wall_dark"], cab_col)
    add_sign_quad("Cab_DirBoard", 0.82, 1.62, (cx0 + cw * 0.5 - 0.17, cy0 - 0.85, cz0 + 1.62), "-X", mats["tex_elev_panel"], cab_col)

    for tag, sx in (("L", -1.0), ("R", +1.0)):
        cd_col = lib.get_col(f"DYN_Elevator_CabinDoor_{tag}", parent=col_dyn)
        add_uv_box(f"CabDoor_Frame_{tag}", (1.28, 0.06, 2.80), (cx0 + sx * 0.64, cy0 - cd * 0.5 + 0.05, cz0 + 1.40), mats["chrome"], cd_col)
        add_uv_box(f"CabDoor_Glass_{tag}", (1.06, 0.08, 2.38), (cx0 + sx * 0.64, cy0 - cd * 0.5 + 0.05, cz0 + 1.40), mats["glass_clear"], cd_col)


def build_dekaroom_ribbed_console_bay(prefix, center_xy, yaw_deg, bay_w, z3, h3, is_main, mats, col_vis, col_col_wl, col_col_fl):
    """Authentic Command Room 1/2/4/5 (#1, #11, #15, #17, #22):
    Sculpted chamfered steel arch alcove w/ flanking backlit cobalt louver columns, overhead neon
    'S.P.D.' header, glowing-recess floor platform, 2-tier backlit console desk & recessed monitors!
    """
    cx, cy = center_xy
    rad = math.radians(yaw_deg)
    # Local coords: +X right along bay, +Y forward into room, +Z up
    def tf(lx, ly, lz):
        wx = cx + lx * math.cos(rad) - ly * math.sin(rad)
        wy = cy + lx * math.sin(rad) + ly * math.cos(rad)
        return (wx, wy, z3 + lz)

    hw = bay_w * 0.5
    bay_h = 6.20
    # 1. Raised glowing-recess bay floor platform (exact Command Room #1 / #11!) + smooth 21-deg beveled walkable collider!
    add_uv_box(f"{prefix}_StepDeck", (bay_w + 0.4, 2.80, 0.14), tf(0.0, +0.95, 0.07), mats["floor_dark"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_walkable_raised_deck(f"COL_{prefix}_StepDeck", (bay_w + 0.4, 2.80), 0.14, tf(0.0, +0.95, 0.0), yaw_deg, mats["col_proxy"], col_col_fl, bevel_m=0.34)
    add_uv_box(f"{prefix}_StepGlow", (bay_w - 0.8, 0.16, 0.06), tf(0.0, +2.32, 0.05), mats["led_cyan"], col_vis, rot_deg=(0, 0, yaw_deg))

    # 2. Thick Sculpted Ribbed Arch Framing Columns + 45-deg Chamfered Arch Corners + Glowing Cobalt Vertical Columns!
    for sx in (-1.0, +1.0):
        # Outer heavy steel pier
        add_uv_box(f"{prefix}_Pier_{sx:+.0f}", (0.78, 1.30, bay_h), tf(sx * (hw + 0.36), +0.10, bay_h * 0.5), mats["wall_steel"], col_vis, rot_deg=(0, 0, yaw_deg))
        # Iconic glowing cobalt-blue backlit vertical louver panel beside each pier!
        add_uv_box(f"{prefix}_BlueGlow_{sx:+.0f}", (0.34, 0.12, 4.90), tf(sx * (hw - 0.16), +0.58, 2.75), mats["led_cobalt"], col_vis, rot_deg=(0, 0, yaw_deg))
        for ri in range(6):
            add_uv_box(f"{prefix}_Louv_{sx:+.0f}_{ri}", (0.40, 0.18, 0.10), tf(sx * (hw - 0.16), +0.62, 0.80 + ri * 0.78), mats["wall_steel"], col_vis, rot_deg=(0, 0, yaw_deg))
        # 45-degree chamfered arch gusset at upper bay corners
        add_uv_box(f"{prefix}_ArchCham_{sx:+.0f}", (1.35, 1.10, 0.44), tf(sx * (hw - 0.42), +0.15, bay_h - 0.65), mats["wall_steel"], col_vis, rot_deg=(0.0, sx * 42.0, yaw_deg))
        add_col_box(f"COL_{prefix}_Pier_{sx:+.0f}", (0.85, 1.40, bay_h), tf(sx * (hw + 0.36), +0.10, bay_h * 0.5), mats["col_proxy"], col_col_wl, rot_deg=(0, 0, yaw_deg))

    # 3. Massive Overhead Arch Header + Glowing Neon 'S.P.D.' Sign (#1, #11, #15!)
    add_uv_box(f"{prefix}_Header", (bay_w + 1.40, 1.32, 0.96), tf(0.0, +0.10, bay_h - 0.18), mats["wall_steel"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box(f"{prefix}_HeaderTrim", (bay_w + 0.80, 1.38, 0.14), tf(0.0, +0.10, bay_h - 0.66), mats["spd_cobalt"], col_vis, rot_deg=(0, 0, yaw_deg))
    logo_w = min(4.20, bay_w * 0.52)
    add_sign_quad(f"{prefix}_SpdLogo", logo_w, logo_w * 0.24, tf(0.0, +0.80, bay_h - 0.14), "+Y", mats["tex_spd_arch"], col_vis, rot_deg=(0, 0, yaw_deg))

    # 4. Recessed Dark Alcove Back Wall + Giant Panoramic Tactical Display(s)!
    add_uv_box(f"{prefix}_BackWall", (bay_w + 0.2, 0.24, bay_h), tf(0.0, -0.52, bay_h * 0.5), mats["wall_dark"], col_vis, rot_deg=(0, 0, yaw_deg))
    if is_main:
        # Center Main Bay: 8.2m x 3.0m Giant DekaRoom Tactical Command Wall (cleanly framed with zero pier clipping!)
        add_uv_box(f"{prefix}_MonFrame", (8.40, 0.22, 3.25), tf(0.0, -0.34, 3.55), mats["wall_steel"], col_vis, rot_deg=(0, 0, yaw_deg))
        add_sign_quad(f"{prefix}_MainScreen", 8.10, 2.95, tf(0.0, -0.20, 3.55), "+Y", mats["tex_dekaroom"], col_vis, rot_deg=(0, 0, yaw_deg))
    else:
        # Wing Bays: Triple recessed diagnostic screen cluster (like #11 Command Room 2!)
        add_uv_box(f"{prefix}_MonFrameC", (2.80, 0.20, 1.68), tf(0.0, -0.30, 3.25), mats["wall_steel"], col_vis, rot_deg=(0, 0, yaw_deg))
        add_sign_quad(f"{prefix}_ScrC", 2.62, 1.50, tf(0.0, -0.18, 3.25), "+Y", mats["tex_radar"], col_vis, rot_deg=(0, 0, yaw_deg))
        for sx in (-1.0, +1.0):
            add_uv_box(f"{prefix}_MonFrameS_{sx:+.0f}", (1.16, 0.18, 1.30), tf(sx * 2.15, -0.26, 3.20), mats["wall_steel"], col_vis, rot_deg=(0, 0, yaw_deg))
            add_sign_quad(f"{prefix}_ScrS_{sx:+.0f}", 1.04, 1.14, tf(sx * 2.15, -0.15, 3.20), "+Y", mats["tex_cutaway"] if sx < 0 else mats["tex_radar"], col_vis, rot_deg=(0, 0, yaw_deg))

    # 5. Sculpted 2-Tier Wrap-Around Command Console Desk + Backlit Keyboards (`SPD Base 7/8.jpg` #3/#14!)
    desk_w = bay_w - 0.90
    add_uv_box(f"{prefix}_DeskPed",  (desk_w, 1.05, 0.96), tf(0.0, +0.62, 0.62), mats["wall_steel"], col_vis, rot_deg=(0, 0, yaw_deg), bevel_w=0.04)
    add_uv_box(f"{prefix}_DeskTrim", (desk_w + 0.10, 1.12, 0.14), tf(0.0, +0.62, 1.10), mats["spd_cobalt"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box(f"{prefix}_WristPad", (desk_w + 0.14, 0.18, 0.12), tf(0.0, +1.18, 1.06), mats["wall_dark"], col_vis, rot_deg=(0, 0, yaw_deg), bevel_w=0.03)
    # Angled Backlit Illuminated Keyboard Deck Panels
    n_kb = 3 if is_main else 2
    kb_span = desk_w / n_kb
    for ki in range(n_kb):
        kx = -desk_w * 0.5 + (ki + 0.5) * kb_span
        add_sign_quad(f"{prefix}_Keys_{ki}", kb_span - 0.28, 0.86, tf(kx, +0.62, 1.20), "+Z", mats["tex_console"], col_vis, rot_deg=(+16.0, 0.0, yaw_deg))
    add_col_box(f"COL_{prefix}_Desk", (desk_w + 0.15, 1.28, 1.25), tf(0.0, +0.62, 0.72), mats["col_proxy"], col_col_wl, rot_deg=(0, 0, yaw_deg))


# =============================================================================
# 4. F2 SWAN'S LAB (12m), F3 FILM-ACCURATE DEKAROOM (28m), F4 GRAND ATRIUM (40m)
# =============================================================================
def build_mid_and_atrium_floors(mats, col_vis, col_col_fl, col_col_ramp, col_col_wl, col_dyn):
    # --- F2: SWAN SHIRATORI'S LAB, BIO-SCAN POD & CAGED ANUBICIUM REACTOR CORES (29.6m x 17.2m, H=6.50m!) ---
    z2, h2 = FLOOR_ZS["F2"], 6.50
    add_l_floor_slab("F2_Floor", z2, 0.24, -14.8, +14.8, -10.0, mats["floor_light"], mats["col_proxy"], col_vis, col_col_fl)
    add_l_ceiling_slab("F2_Ceil", z2 + h2, 0.26, -14.8, +14.8, -10.0, mats["wall_dark"], col_vis, mats["col_proxy"], col_col_wl)
    add_sign_quad("F2_FloorBanner", 4.60, 1.00, (0.0, +7.00, z2 + 5.60), "-Y", mats["tex_F2"], col_vis)
    add_hanging_wayfinding_board("F2_Way_Center", (0.0, +2.60, z2 + 4.50), 5.60, 1.16, mats["tex_way_both"], mats["tex_way_both"], mats, col_vis, z2 + h2)

    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F2_WallSide_{tag}", (0.28, 17.4, h2), (sx * 14.85, -1.40, z2 + h2 * 0.5), mats["wall_white"], col_vis)
        add_uv_box(f"F2_WallBand_{tag}", (0.34, 17.0, 0.65), (sx * 14.78, -1.40, z2 + 1.50), mats["spd_cobalt"], col_vis)
        add_col_box(f"COL_F2_WallSide_{tag}", (0.36, 17.6, h2), (sx * 14.85, -1.40, z2 + h2 * 0.5), mats["col_proxy"], col_col_wl)

    # Front wall w/ 10m central panoramic glass viewing window & ribbed framing!
    for idx, (xa, xb) in enumerate(((-14.8, -5.0), (+5.0, +14.8))):
        add_uv_box(f"F2_WallFront_{idx}", (xb - xa, 0.28, h2), (0.5 * (xa + xb), -10.05, z2 + h2 * 0.5), mats["wall_white"], col_vis)
    add_uv_box("F2_ObsSill",   (10.0, 0.34, 1.10), (0.0, -10.02, z2 + 0.55), mats["wall_steel"], col_vis)
    add_uv_box("F2_ObsHeader", (10.0, 0.34, 1.20), (0.0, -10.02, z2 + h2 - 0.60), mats["wall_steel"], col_vis)
    add_uv_box("F2_ObsGlass",  (9.80, 0.08, h2 - 2.30), (0.0, -10.02, z2 + 1.10 + (h2 - 2.30) * 0.5), mats["glass_clear"], col_vis)
    for mx in (-3.2, 0.0, +3.2):
        add_uv_box(f"F2_ObsMull_{mx:+.1f}", (0.16, 0.24, h2 - 2.20), (mx, -10.02, z2 + 1.10 + (h2 - 2.20) * 0.5), mats["chrome"], col_vis)
    add_sign_quad("F2_ObsArchLogo", 4.00, 0.96, (0.0, -9.82, z2 + h2 - 0.60), "+Y", mats["tex_spd_arch"], col_vis)
    add_col_box("COL_F2_WallFront", (30.2, 0.36, h2), (0.0, -10.05, z2 + h2 * 0.5), mats["col_proxy"], col_col_wl)

    for idx, (xa, xb) in enumerate(((-14.8, -12.00), (-5.00, +8.28), (+10.92, +14.8))):
        add_uv_box(f"F2_WallRear_{idx}", (xb - xa, 0.28, h2), (0.5 * (xa + xb), +7.20, z2 + h2 * 0.5), mats["wall_white"], col_vis)
        add_col_box(f"COL_F2_WallRear_{idx}", (xb - xa, 0.36, h2), (0.5 * (xa + xb), +7.20, z2 + h2 * 0.5), mats["col_proxy"], col_col_wl)

    # WEST WING: Swan Shiratori's Lab (Diagnostic Workbenches + Bio-Scan Cylinder Pod + 4 Mainframe Server Racks!)
    add_sign_quad("F2_SwanSign", 4.80, 1.00, (-14.56, -4.50, z2 + 4.70), "+X", mats["tex_swan_lab"], col_vis)
    for li, ly in enumerate((-7.4, -3.2)):
        add_uv_box(f"F2_LabBench_{li}", (4.40, 1.35, 0.98), (-10.4, ly, z2 + 0.49), mats["wall_white"], col_vis, bevel_w=0.03)
        add_uv_box(f"F2_LabTop_{li}",   (4.56, 1.48, 0.08), (-10.4, ly, z2 + 1.02), mats["spd_cobalt"], col_vis)
        add_sign_quad(f"F2_LabKeys_{li}", 1.90, 0.78, (-11.1, ly, z2 + 1.10), "+Z", mats["tex_console"], col_vis, rot_deg=(+10, 0, 0))
        add_sign_quad(f"F2_LabScr_{li}",  1.90, 0.96, (-9.4, ly - 0.36, z2 + 1.66), "-Y", mats["tex_radar"], col_vis)
        add_ergonomic_chair(f"F2_LabChair_{li}", (-11.0, ly + 1.15, z2), 0.0, mats["led_cyan"], mats, col_vis, col_col=col_col_wl)
        add_col_box(f"COL_F2_LabBench_{li}", (4.65, 1.56, 1.18), (-10.4, ly, z2 + 0.59), mats["col_proxy"], col_col_wl)

    # Iconic Bio-Scan / Android Diagnostic Cylinder Pod (Episode 15!) @ (-5.6, -5.4)
    px, py = -5.60, -5.40
    lib.add_cyl("F2_BioPod_Base",  1.35, 0.36, (px, py, z2 + 0.18), mats["wall_steel"], col_vis, verts=20)
    lib.add_cyl("F2_BioPod_GlowB", 1.12, 0.08, (px, py, z2 + 0.38), mats["led_cyan"], col_vis, verts=20)
    lib.add_cyl("F2_BioPod_Glass", 1.05, 2.80, (px, py, z2 + 1.80), mats["glass_clear"], col_vis, verts=20)
    lib.add_cyl("F2_BioPod_Cap",   1.42, 0.42, (px, py, z2 + 3.40), mats["wall_dark"], col_vis, verts=20)
    lib.add_cyl("F2_BioPod_Ring",  1.18, 0.12, (px, py, z2 + 3.16), mats["led_cyan"], col_vis, verts=20)
    add_col_box("COL_F2_BioPod", (2.60, 2.60, 3.60), (px, py, z2 + 1.80), mats["col_proxy"], col_col_wl)

    # 4 Mainframe Server Racks along far West wall (-14.15) + unified solid collider!
    for si, sy in enumerate((-8.4, -6.2, -4.0, -1.8)):
        add_uv_box(f"F2_Rack_{si}", (0.88, 1.45, 3.40), (-14.15, sy, z2 + 1.70), mats["wall_dark"], col_vis)
        for lj in range(4):
            c_mat = mats["led_cyan"] if (si + lj) % 2 == 0 else mats["led_green"]
            add_uv_box(f"F2_RackLed_{si}_{lj}", (0.92, 1.05, 0.08), (-14.13, sy, z2 + 0.85 + lj * 0.65), c_mat, col_vis)
    add_col_box("COL_F2_ServerRacks", (1.02, 8.20, 3.50), (-14.15, -5.10, z2 + 1.75), mats["col_proxy"], col_col_wl)

    # EAST WING: Twin Caged Anubicium Reactor Cores w/ 6-Strut Containment Cage + Power Conduits + Control Console!
    for ri, rx in enumerate((+7.0, +11.6)):
        ry = -5.8
        lib.add_cyl(f"F2_ReactorCore_{ri}", 1.05, h2 - 0.5, (rx, ry, z2 + h2 * 0.5), mats["led_cyan"], col_vis, verts=24)
        lib.add_cyl(f"F2_ReactorGlass_{ri}",1.34, h2 - 0.9, (rx, ry, z2 + h2 * 0.5), mats["glass_clear"], col_vis, verts=24)
        lib.add_cyl(f"F2_ReactorBase_{ri}", 1.82, 0.52, (rx, ry, z2 + 0.26), mats["wall_dark"], col_vis, verts=20)
        lib.add_cyl(f"F2_ReactorTop_{ri}",  1.82, 0.52, (rx, ry, z2 + h2 - 0.26), mats["wall_dark"], col_vis, verts=20)
        for rz in (1.4, 2.7, 4.0, 5.3):
            lib.add_cyl(f"F2_Ring_{ri}_{rz:.1f}", 1.56, 0.16, (rx, ry, z2 + rz), mats["gold_trim"] if rz in (2.7, 4.0) else mats["chrome"], col_vis, verts=20)
        for ci in range(6):
            ang = math.radians(ci * 60.0)
            add_uv_box(f"F2_Cage_{ri}_{ci}", (0.14, 0.14, h2 - 0.6), (rx + math.cos(ang) * 1.52, ry + math.sin(ang) * 1.52, z2 + h2 * 0.5), mats["chrome"], col_vis)
        add_col_box(f"COL_F2_Reactor_{ri}", (3.4, 3.4, h2), (rx, ry, z2 + h2 * 0.5), mats["col_proxy"], col_col_wl)
    # Reactor Power Control Desk in front of the Twin Cores ([E] Boost!)
    add_uv_box("F2_ReacDesk", (3.20, 0.95, 1.02), (+9.30, -2.55, z2 + 0.51), mats["wall_steel"], col_vis, bevel_w=0.03)
    add_sign_quad("F2_ReacKeys", 2.60, 0.72, (+9.30, -2.55, z2 + 1.06), "+Z", mats["tex_console"], col_vis, rot_deg=(+14, 0, 0))
    add_col_box("COL_F2_ReacDesk", (3.30, 1.08, 1.15), (+9.30, -2.55, z2 + 0.58), mats["col_proxy"], col_col_wl)

    add_uv_box("F2_Lane_Stairs", (8.8, 0.24, 0.014), (-4.2, +2.6, z2 + 0.007), mats["safety_amber"], col_vis)
    add_uv_box("F2_Lane_Elev",   (9.8, 0.24, 0.014), (+4.8, +2.6, z2 + 0.007), mats["led_cyan"], col_vis)
    for ly in (-7.4, -2.5, +2.5):
        for lx in (-8.5, 0.0, +8.5):
            add_uv_box(f"F2_Light_{lx:+.0f}_{ly:+.0f}", (4.0, 0.44, 0.07), (lx, ly, z2 + h2 - 0.05), mats["led_white"], col_vis)

    # --- F3: FILM-AUTHENTIC TOEI / S.P.D. DEKAROOM COMMAND CENTER (27.4m x 20.6m, H=8.00m!) ---
    # Directly reproduces Command Room 1/2/4/5 (#1, #11, #15, #17, #22) + Toei DekaRoom (#2)!
    z3, h3 = FLOOR_ZS["F3"], 8.00
    add_l_floor_slab("F3_Floor", z3, 0.24, -13.7, +13.7, -13.4, mats["floor_light"], mats["col_proxy"], col_vis, col_col_fl)
    add_l_ceiling_slab("F3_Ceil", z3 + h3, 0.26, -13.7, +13.7, -13.4, mats["wall_dark"], col_vis, mats["col_proxy"], col_col_wl)
    add_sign_quad("F3_FloorBanner", 4.60, 1.00, (0.0, +7.00, z3 + 6.45), "-Y", mats["tex_F3"], col_vis)
    add_hanging_wayfinding_board("F3_Way_Center", (0.0, +2.60, z3 + 5.10), 5.60, 1.16, mats["tex_way_both"], mats["tex_way_both"], mats, col_vis, z3 + h3)

    # Ribbed Steel Command Room Perimeter Walls + Mezzanine Catwalks + 5 Octagonal Deployment Chute Ports!
    chute_cols = [mats["r_red"], mats["r_blue"], mats["r_green"], mats["r_yellow"], mats["r_pink"]]
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F3_WallSide_{tag}", (0.28, 20.8, h3), (sx * 13.75, -3.10, z3 + h3 * 0.5), mats["wall_steel"], col_vis)
        add_uv_box(f"F3_WallBand_{tag}", (0.34, 20.4, 0.72), (sx * 13.68, -3.10, z3 + 1.55), mats["spd_cobalt"], col_vis)
        add_col_box(f"COL_F3_WallSide_{tag}", (0.36, 21.0, h3), (sx * 13.75, -3.10, z3 + h3 * 0.5), mats["col_proxy"], col_col_wl)
        # Heavy vertical architectural side ribs framing the DekaRoom hall (slim flush profile along Mezzanine stairs -> 0 stair poke!)
        for ry in (-11.0, -7.0, -3.0, +1.0, +5.0):
            rib_w = 0.20 if ry in (-3.0, +1.0) else 0.58
            rib_x = sx * (13.60 if ry in (-3.0, +1.0) else 13.40)
            add_uv_box(f"F3_SideRib_{tag}_{ry:+.0f}", (rib_w, 0.44, h3), (rib_x, ry, z3 + h3 * 0.5), mats["wall_steel"], col_vis)
            add_uv_box(f"F3_SideLed_{tag}_{ry:+.0f}", (rib_w + 0.04, 0.14, 3.40), (rib_x - sx * 0.02, ry, z3 + 2.00), mats["led_cobalt"], col_vis)
        # Authentic WALKABLE Upper Mezzanine Observation Balcony (Y in [-7.10..-4.10], Z = 32.15m) — stops 0.65m clean BEFORE BayW/BayE piers (ZERO overlap!)
        add_uv_box(f"F3_MezzDeck_{tag}",  (2.35, 3.00, 0.22), (sx * 12.40, -5.60, z3 + 4.15 - 0.11), mats["floor_light"], col_vis, tile_m=1.6)
        add_col_box(f"COL_F3_MezzDeck_{tag}", (2.40, 3.00, 0.22), (sx * 12.40, -5.60, z3 + 4.15 - 0.11), mats["col_proxy"], col_col_fl)
        add_uv_box(f"F3_MezzRail_{tag}",  (0.08, 3.00, 0.08), (sx * 11.26, -5.60, z3 + 5.26), mats["safety_amber"], col_vis)
        add_uv_box(f"F3_MezzGlass_{tag}", (0.04, 3.00, 0.92), (sx * 11.26, -5.60, z3 + 4.74), mats["glass_clear"], col_vis)
        add_col_box(f"COL_F3_MezzGuard_{tag}", (0.16, 3.00, 1.40), (sx * 11.24, -5.60, z3 + 4.85), mats["col_proxy"], col_col_wl)
        # Clean front end-cap glass & amber railing at Y = -7.10 so balcony terminates architecturally with zero clipping!
        add_uv_box(f"F3_MezzFrontRail_{tag}",  (2.35, 0.08, 0.08), (sx * 12.40, -7.08, z3 + 5.26), mats["safety_amber"], col_vis)
        add_uv_box(f"F3_MezzFrontGlass_{tag}", (2.30, 0.04, 0.92), (sx * 12.40, -7.08, z3 + 4.74), mats["glass_clear"], col_vis)
        add_col_box(f"COL_F3_MezzFront_{tag}", (2.40, 0.16, 1.40), (sx * 12.40, -7.10, z3 + 4.85), mats["col_proxy"], col_col_wl)
        # Walkable Industrial Steel Staircase connecting F3 Floor (Y=+3.20, Z=28.0) -> Mezzanine (Y=-4.10, Z=32.15, 29.6 deg)!
        ms_x0, ms_x1 = (sx * 13.50, sx * 11.60) if sx < 0 else (sx * 11.60, sx * 13.50)
        ms_xc = 0.5 * (ms_x0 + ms_x1)
        add_stair_wedge_collider(f"COL_F3_MezzStair_{tag}", ms_x0, ms_x1, +3.20, -4.10, z3, z3 + 4.15, mats["col_proxy"], col_col_ramp)
        n_ms = 18
        for mi in range(n_ms):
            my = +3.20 - (mi + 0.5) * (7.30 / n_ms)
            mz = z3 + (mi + 0.5) * (4.15 / n_ms)
            add_uv_box(f"F3_MStep_{tag}_{mi}", (1.84, 0.42, 0.16), (ms_xc, my, mz - 0.08), mats["floor_dark"], col_vis)
        ms_len = math.hypot(7.30, 4.15)
        ms_deg = math.degrees(math.atan2(4.15, 7.30))
        add_uv_box(f"F3_MRail_{tag}",  (0.07, ms_len, 0.07), (sx * 11.58, -0.45, z3 + 2.08 + 1.00), mats["safety_amber"], col_vis, rot_deg=(-ms_deg, 0, 0))
        add_uv_box(f"F3_MGlass_{tag}", (0.04, ms_len, 0.84), (sx * 11.58, -0.45, z3 + 2.08 + 0.52), mats["glass_clear"], col_vis, rot_deg=(-ms_deg, 0, 0))
        add_stair_rail_prism_collider(f"COL_F3_MRail_{tag}", sx * 11.54, 0.08, +3.20, -4.10, z3, z3 + 4.15, 1.85, mats["col_proxy"], col_col_wl)

    # 5 Iconic Reachable Octagonal Deployment Chute Ports (#8, #12, #22) right along Walkable Mezzanine Decks + Ground Bay!
    chute_specs = [
        ("01_Red",    -1.0, -6.30, z3 + 5.38, chute_cols[0]),
        ("02_Blue",   -1.0, -4.65, z3 + 5.38, chute_cols[1]),
        ("03_Green",  -1.0, +4.65, z3 + 1.48, chute_cols[2]),
        ("04_Yellow", +1.0, -6.30, z3 + 5.38, chute_cols[3]),
        ("05_Pink",   +1.0, -4.65, z3 + 5.38, chute_cols[4]),
    ]
    for ctag, sx, cy, cz, cmat in chute_specs:
        lib.add_cyl(f"F3_ChuteRing_{ctag}", 0.78, 0.24, (sx * 13.52, cy, cz), cmat, col_vis, rot_deg=(0, 90, 0), verts=8)
        lib.add_cyl(f"F3_ChuteHole_{ctag}", 0.56, 0.30, (sx * 13.50, cy, cz), mats["wall_dark"], col_vis, rot_deg=(0, 90, 0), verts=8)

    add_uv_box("F3_WallFront", (27.8, 0.28, h3), (0.0, -13.45, z3 + h3 * 0.5), mats["wall_steel"], col_vis)
    add_col_box("COL_F3_WallFront", (28.0, 0.36, h3), (0.0, -13.45, z3 + h3 * 0.5), mats["col_proxy"], col_col_wl)
    for idx, (xa, xb) in enumerate(((-13.7, -12.00), (-5.00, +8.28), (+10.92, +13.7))):
        add_uv_box(f"F3_WallRear_{idx}", (xb - xa, 0.28, h3), (0.5 * (xa + xb), +7.20, z3 + h3 * 0.5), mats["wall_steel"], col_vis)
        add_col_box(f"COL_F3_WallRear_{idx}", (xb - xa, 0.36, h3), (0.5 * (xa + xb), +7.20, z3 + h3 * 0.5), mats["col_proxy"], col_col_wl)

    # Prominent Toei S.P.D. Police Shield Wall Emblem (#2 dekaroom_tv1_02.jpg!) on central rear bulkhead
    add_uv_box("F3_ShieldMount", (2.60, 0.22, 2.60), (0.0, +7.04, z3 + 3.70), mats["wall_dark"], col_vis)
    add_sign_quad("F3_ToeiShield", 2.30, 2.30, (0.0, +6.90, z3 + 3.70), "-Y", mats["tex_spd_shield"], col_vis)

    # === 3 MONUMENTAL CURVED-WRAP RIBBED S.P.D. COMMAND BAYS (#1, #11, #15, #17, #22! — ZERO PIER OVERLAP!) ===
    build_dekaroom_ribbed_console_bay("F3_BayC", (0.0,  -12.55),   0.0,  8.80, z3, h3, True,  mats, col_vis, col_col_wl, col_col_fl)
    build_dekaroom_ribbed_console_bay("F3_BayW", (-9.18, -9.15), -34.0,  5.50, z3, h3, False, mats, col_vis, col_col_wl, col_col_fl)
    build_dekaroom_ribbed_console_bay("F3_BayE", (+9.18, -9.15), +34.0,  5.50, z3, h3, False, mats, col_vis, col_col_wl, col_col_fl)

    # 5 Color-Coded Dekaranger Swivel Chairs cleanly positioned along the 3 Curved Command Bays!
    chair_specs = [
        ("01_Red",    (-7.8, -7.8), -34.0, mats["r_red"]),
        ("02_Blue",   (-3.0, -10.55), 0.0, mats["r_blue"]),
        ("03_Green",  ( 0.0, -10.55), 0.0, mats["r_green"]),
        ("04_Yellow", (+3.0, -10.55), 0.0, mats["r_yellow"]),
        ("05_Pink",   (+7.8, -7.8), +34.0, mats["r_pink"]),
    ]
    for rtag, (rx, ry), rrot, rmat in chair_specs:
        add_ergonomic_chair(f"F3_Chair_{rtag}", (rx, ry, z3 + 0.14), rrot, rmat, mats, col_vis, col_col=col_col_wl)
        add_uv_box(f"F3_Badge_{rtag}", (0.90, 0.14, 0.14), (rx, ry - 0.90, z3 + 1.19), rmat, col_vis, rot_deg=(0, 0, rrot))

    # === ICONIC CENTRAL OCTAGONAL HOLOGRAPHIC BRIEFING TABLE (#15, #21, #22!) @ (0.0, -4.4) ===
    hx, hy = 0.0, -4.40
    # Dark glossy navy octagonal floor podium + TRUE HOLLOW 8-SEGMENT THIN CYAN LED PERIMETER RING (Zero Blowout!)
    lib.add_cyl("F3_HoloFloorBase", 3.55, 0.05, (hx, hy, z3 + 0.025), mats["spd_navy"], col_vis, verts=8)
    add_walkable_raised_deck("COL_F3_HoloFloorBase", (6.45, 6.45), 0.05, (hx, hy, z3), 22.5, mats["col_proxy"], col_col_fl, bevel_m=0.28)
    for ri in range(8):
        a0 = math.radians(ri * 45.0 + 22.5)
        add_uv_box(f"F3_HoloRimSeg_{ri}", (0.09, 2.74, 0.03), (hx + math.cos(a0) * 3.30, hy + math.sin(a0) * 3.30, z3 + 0.048), mats["led_cyan"], col_vis, rot_deg=(0, 0, ri * 45.0 + 22.5))
    # Sculpted 8-sided tapered brushed-steel pedestal + angled outer metallic console collar + glowing cyan glass map well!
    lib.add_cyl("F3_HoloBase",  1.38, 0.86, (hx, hy, z3 + 0.48), mats["wall_steel"], col_vis, verts=8)
    lib.add_cyl("F3_HoloBelt",  1.48, 0.16, (hx, hy, z3 + 0.56), mats["spd_cobalt"], col_vis, verts=8)
    lib.add_cyl("F3_HoloRim",   2.26, 0.18, (hx, hy, z3 + 0.98), mats["wall_steel"], col_vis, verts=8)
    lib.add_cyl("F3_HoloInner", 1.98, 0.20, (hx, hy, z3 + 1.00), mats["wall_dark"], col_vis, verts=8)
    for ki, (kx, ky, krot) in enumerate(((0.0, +2.02, 0.0), (0.0, -2.02, 180.0), (-2.02, 0.0, -90.0), (+2.02, 0.0, +90.0))):
        add_uv_box(f"F3_HoloPad_{ki}", (1.32, 0.34, 0.10), (hx + kx, hy + ky, z3 + 1.06), mats["chrome"], col_vis, rot_deg=(0, 0, krot))
    add_sign_quad("F3_HoloGlassTop", 3.45, 3.45, (hx, hy, z3 + 1.11), "+Z", mats["tex_holo_table"], col_vis)
    # Independent Rotating 3D Hologram City/DekaBase Projection (`DYN_DekaRoom_Holo` -> animated at 60fps in Godot!)
    holo_col = lib.get_col("DYN_DekaRoom_Holo", parent=col_dyn)
    lib.add_cyl("F3_HoloRing1", 1.24, 0.04, (hx, hy, z3 + 1.42), mats["holo_cyan"], holo_col, verts=24)
    lib.add_cyl("F3_HoloRing2", 0.78, 0.04, (hx, hy, z3 + 1.76), mats["holo_cyan"], holo_col, verts=20)
    add_uv_box("F3_HoloTowerC", (0.34, 0.34, 0.94), (hx, hy, z3 + 1.60), mats["holo_cyan"], holo_col)
    for ox, oy, oh in ((-0.54, -0.34, 0.56), (+0.56, -0.28, 0.66), (-0.44, +0.46, 0.48), (+0.48, +0.44, 0.54)):
        add_uv_box(f"F3_HoloBldg_{ox:+.1f}_{oy:+.1f}", (0.20, 0.20, oh), (hx + ox, hy + oy, z3 + 1.15 + oh * 0.5), mats["holo_cyan"], holo_col)
    add_uv_box("F3_HoloAlertPin", (0.16, 0.16, 0.16), (hx + 0.56, hy - 0.28, z3 + 1.98), mats["led_red"], holo_col, rot_deg=(45, 45, 0))
    add_col_box("COL_F3_HoloTable", (4.15, 4.15, 1.30), (hx, hy, z3 + 0.65), mats["col_proxy"], col_col_wl)

    # === MONUMENTAL OVERHEAD OCTAGONAL COMMAND CEILING RING (#22 SPD Base 14!) ===
    for oi in range(8):
        a0 = math.radians(oi * 45.0 + 22.5)
        ox = hx + math.cos(a0) * 5.60
        oy = hy + math.sin(a0) * 5.60
        rot_z = oi * 45.0 + 22.5
        add_uv_box(f"F3_CeilRing_{oi}", (0.65, 4.65, 0.62), (ox, oy, z3 + h3 - 0.45), mats["wall_steel"], col_vis, rot_deg=(0, 0, rot_z))
        add_uv_box(f"F3_CeilGlow_{oi}", (0.18, 4.10, 0.14), (hx + math.cos(a0) * 5.20, hy + math.sin(a0) * 5.20, z3 + h3 - 0.72), mats["led_cyan"], col_vis, rot_deg=(0, 0, rot_z))
        add_uv_box(f"F3_CeilRed_{oi}",  (0.72, 1.40, 0.18), (ox, oy, z3 + h3 - 0.78), mats["r_red"], col_vis, rot_deg=(0, 0, rot_z))

    add_uv_box("F3_Lane_Stairs", (8.8, 0.24, 0.014), (-4.2, +2.6, z3 + 0.007), mats["safety_amber"], col_vis)
    add_uv_box("F3_Lane_Elev",   (9.8, 0.24, 0.014), (+4.8, +2.6, z3 + 0.007), mats["led_cyan"], col_vis)
    for lx in (-7.5, 0.0, +7.5):
        add_uv_box(f"F3_LightRear_{lx:+.0f}", (3.8, 0.42, 0.07), (lx, +1.5, z3 + h3 - 0.06), mats["led_white"], col_vis)

    # --- F4: GRAND SLOPED SAPPHIRE ATRIUM OBSERVATION DECK (#20 SPD Base 6.jpg, 24.6m x 24.4m!) ---
    z4 = FLOOR_ZS["F4"]
    add_l_floor_slab("F4_Floor", z4, 0.24, -12.3, +12.3, -17.0, mats["floor_light"], mats["col_proxy"], col_vis, col_col_fl)
    add_l_ceiling_slab("F4_CeilRear", z4 + 6.40, 0.24, -12.3, +12.3, -4.5, mats["wall_dark"], col_vis, mats["col_proxy"], col_col_wl)
    add_sign_quad("F4_FloorBanner", 4.60, 1.00, (0.0, +7.00, z4 + 5.10), "-Y", mats["tex_F4"], col_vis)
    add_hanging_wayfinding_board("F4_Way_Center", (0.0, +2.60, z4 + 4.40), 5.60, 1.16, mats["tex_way_both"], mats["tex_way_both"], mats, col_vis, z4 + 6.40)

    # Panoramic Front Glass Balustrade + 4 Sculpted Chamfered Piers + Overhead Glowing 'S.P.D.' Banner (#20!)
    add_uv_box("F4_FrontRailGlass", (24.4, 0.06, 1.12), (0.0, -16.88, z4 + 0.56), mats["glass_clear"], col_vis)
    add_uv_box("F4_FrontRailTop",   (24.6, 0.14, 0.08), (0.0, -16.88, z4 + 1.16), mats["chrome"], col_vis)
    add_uv_box("F4_FrontRailLed",   (24.2, 0.10, 0.06), (0.0, -16.80, z4 + 0.05), mats["led_cyan"], col_vis)
    # Full-height 6.50m sapphire atrium window glass & canopy ceiling enclosure (eliminates jumping over 40m rail or camera roof clip!)
    add_col_box("COL_F4_FrontGuard",(24.8, 0.30, 6.50), (0.0, -16.95, z4 + 3.25), mats["col_proxy"], col_col_wl)
    add_col_box("COL_F4_AtriumCanopyTop", (25.0, 12.8, 0.24), (0.0, -10.75, z4 + 6.52), mats["col_proxy"], col_col_wl)
    add_uv_box("F4_TopSpdBeam", (11.2, 0.48, 0.96), (0.0, -13.60, z4 + 4.35), mats["wall_steel"], col_vis)
    add_sign_quad("F4_TopSpdLogo", 4.60, 1.04, (0.0, -13.32, z4 + 4.35), "+Y", mats["tex_spd_arch"], col_vis)
    for sx in (-1.0, +1.0):
        add_uv_box(f"F4_WinCham_{sx:+.0f}", (1.60, 0.46, 0.34), (sx * 4.55, -13.60, z4 + 3.65), mats["wall_steel"], col_vis, rot_deg=(0.0, sx * 42.0, 0.0))
    for px in (-10.8, -5.2, +5.2, +10.8):
        add_uv_box(f"F4_Pier_{px:+.1f}", (0.58, 0.58, 5.40), (px, -13.60, z4 + 2.70), mats["wall_steel"], col_vis)
        add_uv_box(f"F4_PierLed_{px:+.1f}", (0.14, 0.62, 4.80), (px, -13.58, z4 + 2.70), mats["led_cobalt"], col_vis)
        add_col_box(f"COL_F4_Pier_{px:+.1f}", (0.68, 0.68, 5.40), (px, -13.60, z4 + 2.70), mats["col_proxy"], col_col_wl)

    # 4 Full Tactical Radar Observation Consoles w/ Backlit Keyboards + Flanking S.P.D. Lounge Clusters (#20!)
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F4_SideGlass_{tag}", (0.08, 24.2, 1.16), (sx * 12.26, -4.90, z4 + 0.58), mats["glass_clear"], col_vis)
        add_uv_box(f"F4_SideRail_{tag}",  (0.14, 24.2, 0.08), (sx * 12.26, -4.90, z4 + 1.18), mats["chrome"], col_vis)
        add_col_box(f"COL_F4_SideGuard_{tag}", (0.30, 24.4, 6.50), (sx * 12.35, -4.90, z4 + 3.25), mats["col_proxy"], col_col_wl)
        add_uv_box(f"F4_DeckLed_{tag}", (0.18, 20.0, 0.015), (sx * 4.80, -6.20, z4 + 0.008), mats["led_cyan"], col_vis)
        for ci, ox in enumerate((3.40, 8.20)):
            add_uv_box(f"F4_ObsStand_{tag}_{ci}", (1.56, 0.64, 1.06), (sx * ox, -14.90, z4 + 0.53), mats["wall_steel"], col_vis, bevel_w=0.03)
            add_sign_quad(f"F4_ObsKeys_{tag}_{ci}", 1.38, 0.48, (sx * ox, -14.88, z4 + 1.09), "+Z", mats["tex_console"], col_vis, rot_deg=(+18, 0, 0))
            add_sign_quad(f"F4_ObsScr_{tag}_{ci}",  1.34, 0.58, (sx * ox, -14.60, z4 + 1.48), "+Y", mats["tex_radar"], col_vis)
            add_col_box(f"COL_F4_Obs_{tag}_{ci}", (1.66, 0.78, 1.30), (sx * ox, -14.90, z4 + 0.65), mats["col_proxy"], col_col_wl)
        # Sleek S.P.D. Briefing Lounge Cluster (`SPD Base 6.jpg` #20 — visible in F4 panorama while center 10m stays wide open!)
        lx, ly = sx * 7.60, -10.40
        lib.add_cyl(f"F4_LoungeTable_{tag}", 1.10, 0.08, (lx, ly, z4 + 0.68), mats["chrome"], col_vis, verts=16)
        lib.add_cyl(f"F4_LoungeStem_{tag}",  0.16, 0.66, (lx, ly, z4 + 0.33), mats["wall_dark"], col_vis, verts=12)
        add_uv_box(f"F4_Sofa_{tag}", (2.40, 0.85, 0.44), (lx, ly + 1.65, z4 + 0.22), mats["spd_cobalt"], col_vis, bevel_w=0.06)
        add_uv_box(f"F4_SofaBack_{tag}", (2.40, 0.24, 0.54), (lx, ly + 1.98, z4 + 0.60), mats["wall_white"], col_vis, bevel_w=0.04)
        lib.add_cyl(f"F4_RedPod_{tag}", 0.56, 0.48, (lx - sx * 1.55, ly + 0.70, z4 + 0.24), mats["r_red"], col_vis, verts=14)
        add_col_box(f"COL_F4_RedPod_{tag}", (1.16, 1.16, 0.56), (lx - sx * 1.55, ly + 0.70, z4 + 0.28), mats["col_proxy"], col_col_wl)
        add_ergonomic_chair(f"F4_LChair_{tag}", (lx - sx * 1.38, ly - 0.55, z4), -sx * 90.0, mats["r_blue"], mats, col_vis, col_col=col_col_wl)
        add_col_box(f"COL_F4_Lounge_{tag}", (2.60, 3.60, 1.00), (lx, ly + 0.55, z4 + 0.50), mats["col_proxy"], col_col_wl)

    for idx, (xa, xb) in enumerate(((-12.3, -12.00), (-5.00, +8.28), (+10.92, +12.3))):
        add_uv_box(f"F4_WallRear_{idx}", (xb - xa, 0.28, 6.40), (0.5 * (xa + xb), +7.20, z4 + 3.20), mats["wall_white"], col_vis)
        add_col_box(f"COL_F4_WallRear_{idx}", (xb - xa, 0.36, 6.40), (0.5 * (xa + xb), +7.20, z4 + 3.20), mats["col_proxy"], col_col_wl)
    add_uv_box("F4_Lane_Stairs", (8.8, 0.24, 0.014), (-4.2, +2.6, z4 + 0.007), mats["safety_amber"], col_vis)
    add_uv_box("F4_Lane_Elev",   (9.8, 0.24, 0.014), (+4.8, +2.6, z4 + 0.007), mats["led_cyan"], col_vis)
    for lx in (-6.0, 0.0, +6.0):
        add_uv_box(f"F4_Light_{lx:+.0f}", (3.4, 0.42, 0.07), (lx, +1.50, z4 + 6.32), mats["led_white"], col_vis)


# =============================================================================
# 5. F5 GRAND COMMAND CONCOURSE (3.75m WIDE) & COCKPIT VESTIBULE -> dekabase_cockpit.glb (Z=48.02m)
# =============================================================================
def build_f5_grand_concourse_and_cockpit(mats, col_vis, col_col_fl, col_col_wl):
    z5 = FLOOR_ZS["F5"]
    h5 = 3.55

    # 1) GRAND F5 REAR BRIDGE CONCOURSE (3.75m WIDE, S.P.D. Light Alcoves & Steel Ribs!)
    add_uv_box("F5_Concourse_Floor", (16.90, 3.75, 0.22), (+3.45, +5.325, z5 - 0.11), mats["floor_light"], col_vis, tile_m=2.0)
    add_col_box("COL_F5_Concourse_Floor", (17.10, 3.88, 0.22), (+3.45, +5.325, z5 - 0.11), mats["col_proxy"], col_col_fl)
    add_uv_box("F5_Concourse_Ceil",  (16.90, 3.75, 0.22), (+3.45, +5.325, z5 + h5 + 0.11), mats["wall_dark"], col_vis)
    add_col_box("COL_F5_Concourse_Ceil", (17.10, 3.88, 0.24), (+3.45, +5.325, z5 + h5 + 0.12), mats["col_proxy"], col_col_wl)
    add_uv_box("F5_StairApron_Floor", (7.00, 0.78, 0.22), (-8.50, +3.83, z5 - 0.11), mats["floor_light"], col_vis, tile_m=2.0)
    add_col_box("COL_F5_StairApron_Floor", (7.10, 0.90, 0.22), (-8.50, +3.83, z5 - 0.11), mats["col_proxy"], col_col_fl)
    add_uv_box("F5_StairApron_Ceil",  (7.00, 0.78, 0.22), (-8.50, +3.83, z5 + h5 + 0.11), mats["wall_dark"], col_vis)
    add_col_box("COL_F5_StairApron_Ceil", (7.10, 0.90, 0.24), (-8.50, +3.83, z5 + h5 + 0.12), mats["col_proxy"], col_col_wl)
    add_spd_corridor_ribs_and_lights("F5_Gal", +5.325, -4.6, +11.4, 3.60, z5, h5, mats, col_vis, axis="X", skip_upper_x_range=(-0.1, +6.5))

    # 2) SPACIOUS F5 COCKPIT AIRLOCK VESTIBULE (5.92m WIDE x 6.08m DEEP!)
    add_uv_box("F5_Vest_Floor", (5.92, 6.08, 0.22), (-6.64, +0.425, z5 - 0.11), mats["floor_light"], col_vis, tile_m=2.0)
    add_col_box("COL_F5_Vest_Floor", (6.08, 6.20, 0.22), (-6.64, +0.425, z5 - 0.11), mats["col_proxy"], col_col_fl)
    add_uv_box("F5_Vest_Ceil",  (5.92, 6.08, 0.22), (-6.64, +0.425, z5 + h5 + 0.11), mats["wall_dark"], col_vis)
    add_col_box("COL_F5_Vest_Ceil", (6.08, 6.20, 0.24), (-6.64, +0.425, z5 + h5 + 0.12), mats["col_proxy"], col_col_wl)

    add_uv_box("F5_Guide_ElevToStair", (16.40, 0.26, 0.015), (+1.40, +5.30, z5 + 0.008), mats["safety_amber"], col_vis)
    add_uv_box("F5_Guide_VestY",       (0.26,  5.20, 0.015), (-6.40, +2.80, z5 + 0.008), mats["safety_amber"], col_vis)
    add_uv_box("F5_Guide_ToDoor",      (2.75,  0.30, 0.015), (-5.05, +0.24, z5 + 0.008), mats["led_green"], col_vis)

    add_uv_box("F5_Wall_BehindCockpit", (15.62, 0.18, h5), (+4.09, +3.48, z5 + h5 * 0.5), mats["wall_white"], col_vis)
    add_uv_box("F5_Band_BehindCockpit", (15.40, 0.22, 0.52), (+4.09, +3.52, z5 + 1.35), mats["spd_cobalt"], col_vis)
    add_col_box("COL_F5_BehindCockpit", (15.70, 0.24, h5), (+4.09, +3.48, z5 + h5 * 0.5), mats["col_proxy"], col_col_wl)
    add_sign_quad("F5_Way_ToCockpit", 4.60, 1.00, (+3.20, +3.66, z5 + 2.45), "+Y", mats["tex_way_cockpit"], col_vis)
    # Place F5 Elevator directional sign beside the lift so it NEVER collides with the F5 live LED door readout!
    add_sign_quad("F5_Way_ElevSign",  3.60, 0.80, (+5.40, +7.04, z5 + 2.55), "-Y", mats["tex_way_elev"], col_vis)

    for idx, (xa, xb) in enumerate(((-5.00, +8.28), (+10.92, +11.90))):
        add_uv_box(f"F5_WallRear_{idx}", (xb - xa, 0.24, h5), (0.5 * (xa + xb), +7.22, z5 + h5 * 0.5), mats["wall_white"], col_vis)
        add_col_box(f"COL_F5_WallRear_{idx}", (xb - xa, 0.28, h5), (0.5 * (xa + xb), +7.22, z5 + h5 * 0.5), mats["col_proxy"], col_col_wl)
    add_uv_box("F5_WallEastEnd", (0.24, 3.80, h5), (+11.90, +5.32, z5 + h5 * 0.5), mats["wall_white"], col_vis)
    add_col_box("COL_F5_WallEastEnd", (0.30, 3.90, h5), (+11.90, +5.32, z5 + h5 * 0.5), mats["col_proxy"], col_col_wl)

    add_uv_box("F5_Vest_WallWest", (0.24, 6.20, h5), (-9.62, +0.45, z5 + h5 * 0.5), mats["wall_white"], col_vis)
    add_col_box("COL_F5_Vest_WallWest", (0.30, 6.30, h5), (-9.62, +0.45, z5 + h5 * 0.5), mats["col_proxy"], col_col_wl)
    add_uv_box("F5_Apron_WallWest", (0.24, 0.90, h5), (-12.00, +3.85, z5 + h5 * 0.5), mats["wall_white"], col_vis)
    add_col_box("COL_F5_Apron_West", (0.30, 1.00, h5), (-12.00, +3.85, z5 + h5 * 0.5), mats["col_proxy"], col_col_wl)
    add_uv_box("F5_Apron_WallSouth", (2.50, 0.24, h5), (-10.80, +3.45, z5 + h5 * 0.5), mats["wall_white"], col_vis)
    add_col_box("COL_F5_Apron_South", (2.60, 0.28, h5), (-10.80, +3.45, z5 + h5 * 0.5), mats["col_proxy"], col_col_wl)

    add_uv_box("F5_Vest_FrontSill",  (6.00, 0.24, 1.08), (-6.64, -2.60, z5 + 0.54), mats["wall_steel"], col_vis)
    add_uv_box("F5_Vest_FrontGlass", (5.80, 0.06, 2.42), (-6.64, -2.60, z5 + 2.28), mats["glass_clear"], col_vis)
    add_col_box("COL_F5_Vest_Front", (6.10, 0.30, h5),   (-6.64, -2.62, z5 + h5 * 0.5), mats["col_proxy"], col_col_wl)

    # Authentic Chamfered Octagonal Cockpit Airlock Portal + Shield + F5 Gold Sign!
    add_octagonal_door_frame("F5_Cockpit_Oct", -3.78, +0.24, z5, 1.54, 2.12, "X", mats, col_vis, with_shield=False)
    add_sign_quad("F5_CockpitDoor_Sign", 2.40, 0.54, (-4.06, +0.24, z5 + 2.74), "-X", mats["tex_F5"], col_vis)
    add_sign_quad("F5_Vest_Shield", 1.10, 1.10, (-9.46, +0.45, z5 + 2.10), "+X", mats["tex_spd_shield"], col_vis)
    add_scanner_pedestal("F5_Cockpit_Scanner", (-4.38, -0.96, z5), mats, col_vis, col_col=col_col_wl)
    add_uv_box("F5_Cockpit_ShutterDrum", (0.36, 1.76, 0.38), (-3.76, +0.24, z5 + 2.28), mats["wall_dark"], col_vis)
    add_col_box("COL_F5_CockpitHeader", (0.42, 1.90, 1.48), (-3.76, +0.24, z5 + 2.86), mats["col_proxy"], col_col_wl)
    for lx in (-2.5, +2.0, +6.5, +10.0):
        add_uv_box(f"F5_LightGal_{lx:+.0f}", (2.6, 0.32, 0.05), (lx, +5.30, z5 + h5 - 0.04), mats["led_white"], col_vis)
    add_uv_box("F5_LightVest", (0.36, 4.40, 0.05), (-6.60, +0.45, z5 + h5 - 0.04), mats["led_white"], col_vis)

    # 3) STANDALONE VIEWER LEGACY COLLISION PROXY FOR DOCKED `dekabase_cockpit.glb`
    #    Isolated into `08_COL_CockpitLegacy` so gameplay's UniversalWalkableBridge owns F5 Form 1A/2A/2B colliders with 0 phantom dais conflict!
    col_cockpit_leg = lib.get_col("08_COL_CockpitLegacy")
    add_col_box("COL_Cockpit_Floor", (7.36, 6.56, 0.22), (0.0, 0.0, z5 - 0.11), mats["col_proxy"], col_cockpit_leg)
    add_stair_wedge_collider("COL_Cockpit_DaisRamp", -3.55, +3.55, +0.62, +1.22, z5, z5 + 0.22, mats["col_proxy"], col_cockpit_leg)
    add_col_box("COL_Cockpit_DaisTop", (7.10, 2.02, 0.22), (0.0, +2.23, z5 + 0.11), mats["col_proxy"], col_cockpit_leg)
    add_col_box("COL_Cockpit_WallFront", (7.40, 0.26, 3.30), (0.0, -3.28, z5 + 1.65), mats["col_proxy"], col_cockpit_leg)
    add_col_box("COL_Cockpit_WallRear",  (7.40, 0.26, 3.30), (0.0, +3.28, z5 + 1.65), mats["col_proxy"], col_cockpit_leg)
    add_col_box("COL_Cockpit_WallRight", (0.26, 6.60, 3.30), (+3.68, 0.0, z5 + 1.65), mats["col_proxy"], col_cockpit_leg)
    add_col_box("COL_Cockpit_WallLeftF", (0.26, 2.72, 3.30), (-3.68, -1.90, z5 + 1.65), mats["col_proxy"], col_cockpit_leg)
    add_col_box("COL_Cockpit_WallLeftR", (0.26, 2.20, 3.30), (-3.68, +2.14, z5 + 1.65), mats["col_proxy"], col_cockpit_leg)
    add_col_box("COL_Cockpit_HelmDesk",  (2.15, 0.72, 1.05), (0.0, -1.26, z5 + 0.525), mats["col_proxy"], col_cockpit_leg)


# =============================================================================
# 6. CONSOLIDATION & CLEAN GLB EXPORT
# =============================================================================
def collect_meshes(col):
    out = [o for o in col.objects if o.type == "MESH"]
    for ch in col.children:
        out.extend(collect_meshes(ch))
    return out


def join_objects_to_mesh(objs, out_name, dst_col, deps, pivot=Vector((0.0, 0.0, 0.0)), parent=None):
    if not objs:
        return None
    dups = []
    for o in objs:
        eo = o.evaluated_get(deps)
        me = bpy.data.meshes.new_from_object(eo, preserve_all_data_layers=True, depsgraph=deps)
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        elif me.uv_layers[0].name != "UVMap":
            me.uv_layers[0].name = "UVMap"
        du = bpy.data.objects.new(f"tmp_{o.name}", me)
        du.matrix_world = o.matrix_world.copy()
        dst_col.objects.link(du)
        dups.append(du)
    for du in dups:
        du.data.transform(du.matrix_world)
        du.matrix_world = Matrix.Identity(4)
    bpy.ops.object.select_all(action="DESELECT")
    for du in dups:
        du.select_set(True)
    bpy.context.view_layer.objects.active = dups[0]
    if len(dups) > 1:
        bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = out_name
    if pivot.length > 1e-6:
        joined.data.transform(Matrix.Translation(-pivot))
        joined.location = pivot.copy()
    if parent is not None:
        joined.parent = parent
    return joined


def join_collection_to_mesh(src_col, out_name, dst_col, deps, pivot=Vector((0.0, 0.0, 0.0)), parent=None):
    return join_objects_to_mesh(collect_meshes(src_col), out_name, dst_col, deps, pivot=pivot, parent=parent)


def consolidate_exported_meshes_into_atlases(exported):
    """Pass 8 Zero-Visual-Loss UV Atlas Consolidation on temporary GLB export meshes:
    Remaps 32 separate signage/screen/plaque materials into 3 1:1 native-pixel atlases
    (Mat_Int_Atlas_Signs, Mat_Int_Atlas_Screens, Mat_Int_Atlas_Plaques), cutting interior
    draw calls by ~65% while preserving 100% native pixel sharpness & keeping .blend editable!
    """
    atlas_json = os.path.join(TEX_INT_DIR, "atlas_uv_rects.json")
    if not os.path.exists(atlas_json):
        print("ATLAS_WARN: atlas_uv_rects.json not found, skipping UV atlas consolidation.")
        return
    with open(atlas_json, "r") as f:
        meta = json.load(f)

    atlas_mats = {}
    for aname, aspec in meta["atlases"].items():
        atlas_mats[aname] = make_emissive_tex_mat(
            aname,
            aspec["file"],
            emit_strength=float(aspec["emit"]),
            roughness=float(aspec["roughness"]),
            metallic=float(aspec["metallic"]),
        )
    # Build lossless 32x32 PBR + Emit Palette materials (collapses 24 solid-color materials -> 2!)
    for pname, pspec in meta.get("palette_atlases", {}).items():
        pmat = make_textured_pbr(pname, pspec["albedo"], None, pspec["orm"], metallic=1.0, roughness=1.0)
        if pspec.get("emit_tex") and float(pspec.get("emit_strength", 0.0)) > 0.0:
            p_em = os.path.join(TEX_INT_DIR, pspec["emit_tex"])
            if os.path.exists(p_em):
                nt = pmat.node_tree
                bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
                t_em = nt.nodes.new("ShaderNodeTexImage")
                t_em.image = bpy.data.images.load(p_em, check_existing=True)
                nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])
                bsdf.inputs["Emission Strength"].default_value = float(pspec["emit_strength"])
        atlas_mats[pname] = pmat

    mat_map = meta["materials"]
    pal_map = meta.get("palettes", {})
    remapped_polys = 0
    slots_before = 0
    slots_after = 0

    for obj in exported:
        if obj.type != "MESH" or obj.name.startswith("INT_COL_"):
            continue
        me = obj.data
        slots_before += len(me.materials)
        uv_layer = me.uv_layers.active
        if uv_layer is None:
            uv_layer = me.uv_layers.new(name="UVMap")
        if len(me.materials) == 0:
            slots_after += len(me.materials)
            continue

        old_mats = list(me.materials)
        atlas_slot_idx = {}
        changed = False

        for poly in me.polygons:
            mi = poly.material_index
            if mi < 0 or mi >= len(old_mats) or old_mats[mi] is None:
                continue
            src_name = old_mats[mi].name
            pinfo = pal_map.get(src_name)
            if pinfo is not None:
                aname = pinfo["atlas"]
                if aname not in atlas_slot_idx:
                    atlas_slot_idx[aname] = len(me.materials)
                    me.materials.append(atlas_mats[aname])
                uc, vc = pinfo["uv_pt"]
                for li in poly.loop_indices:
                    uv_layer.data[li].uv = (uc, vc)
                poly.material_index = atlas_slot_idx[aname]
                remapped_polys += 1
                changed = True
                continue
            info = mat_map.get(src_name)
            if info is None:
                continue
            # Safety guard: only remap non-tiled [0..1] UV quads so box-tiled textures are never distorted
            us = [uv_layer.data[li].uv.x for li in poly.loop_indices]
            vs = [uv_layer.data[li].uv.y for li in poly.loop_indices]
            if min(us) < -0.005 or max(us) > 1.005 or min(vs) < -0.005 or max(vs) > 1.005:
                continue
            aname = info["atlas"]
            if aname not in atlas_slot_idx:
                atlas_slot_idx[aname] = len(me.materials)
                me.materials.append(atlas_mats[aname])
            u0, v0, u1, v1 = info["uv"]
            du = u1 - u0
            dv = v1 - v0
            for li in poly.loop_indices:
                uv = uv_layer.data[li].uv
                uv.x = u0 + max(0.0, min(1.0, uv.x)) * du
                uv.y = v0 + max(0.0, min(1.0, uv.y)) * dv
            poly.material_index = atlas_slot_idx[aname]
            remapped_polys += 1
            changed = True

        if changed:
            # IMPORTANT: Blender's me.materials.clear() resets every poly.material_index to 0!
            # Capture old indices FIRST, rebuild slots, THEN write remapped indices AFTER!
            old_poly_mats = [p.material_index for p in me.polygons]
            used_indices = sorted({m_i for m_i in old_poly_mats if 0 <= m_i < len(me.materials)})
            new_mats = [me.materials[i] for i in used_indices]
            idx_remap = {old_i: new_i for new_i, old_i in enumerate(used_indices)}
            me.materials.clear()
            for m in new_mats:
                me.materials.append(m)
            for p, old_i in zip(me.polygons, old_poly_mats):
                if old_i in idx_remap:
                    p.material_index = idx_remap[old_i]
        slots_after += len(me.materials)

    print(f"ATLAS_CONSOLIDATE_OK: remapped_polys={remapped_polys} | material_slots: {slots_before} -> {slots_after} (-{slots_before - slots_after} draw calls!)")


def export_interior_glb():
    deps = bpy.context.evaluated_depsgraph_get()
    exp_col = bpy.data.collections.new("EXPORT_GLB")
    bpy.context.scene.collection.children.link(exp_col)

    exported = []
    # PASS 6 + B1 VAULT SPATIAL 7-ZONE PARTITIONING (Strict per-floor visibility culling -> 0 outdoor cost for B1!)
    col_fl = bpy.data.collections.get("01_Floors_Lobbies")
    zone_buckets = {
        "INT_Zone_B1_Vault":  [],
        "INT_Zone_ExtDoors":  [],
        "INT_Zone_F1_Atrium": [],
        "INT_Zone_F2_LabCells": [],
        "INT_Zone_F3_DekaRoom": [],
        "INT_Zone_F4_Atrium": [],
        "INT_Zone_F5_Concourse": [],
    }
    ext_prefixes = ("F1_Ext", "F1_FrontDoor_", "F1_FrontSideLight", "F1_Canyon", "F1_RearGate_", "F1_Rear_Oct", "Ext_Cruiser")
    for o in collect_meshes(col_fl):
        nm = o.name
        if nm.startswith("B1_"):
            zone_buckets["INT_Zone_B1_Vault"].append(o)
        elif nm.startswith(ext_prefixes):
            zone_buckets["INT_Zone_ExtDoors"].append(o)
        elif nm.startswith(("F1_", "Pat01_", "Pat02_")):
            zone_buckets["INT_Zone_F1_Atrium"].append(o)
        elif nm.startswith("F2_"):
            zone_buckets["INT_Zone_F2_LabCells"].append(o)
        elif nm.startswith("F3_"):
            zone_buckets["INT_Zone_F3_DekaRoom"].append(o)
        elif nm.startswith("F4_"):
            zone_buckets["INT_Zone_F4_Atrium"].append(o)
        elif nm.startswith("F5_"):
            zone_buckets["INT_Zone_F5_Concourse"].append(o)
        else:
            # Fallback by evaluated world Z
            z_avg = sum((o.matrix_world @ Vector(c)).z for c in o.bound_box) / 8.0
            if z_avg < -0.2: zone_buckets["INT_Zone_B1_Vault"].append(o)
            elif z_avg < 11.2: zone_buckets["INT_Zone_F1_Atrium"].append(o)
            elif z_avg < 24.0: zone_buckets["INT_Zone_F2_LabCells"].append(o)
            elif z_avg < 38.0: zone_buckets["INT_Zone_F3_DekaRoom"].append(o)
            elif z_avg < 47.0: zone_buckets["INT_Zone_F4_Atrium"].append(o)
            else: zone_buckets["INT_Zone_F5_Concourse"].append(o)

    for zname, zobjs in zone_buckets.items():
        m = join_objects_to_mesh(zobjs, zname, exp_col, deps)
        if m:
            exported.append(m)

    for src_name, out_name in (
        ("02_Stairwell",       "INT_Static_Stairwell"),
        ("03_Elevator_Shaft",  "INT_Static_ElevatorShaft"),
        ("05_COL_Floors",       "INT_COL_WalkableFloors"),
        ("06_COL_StairRamps",   "INT_COL_StairRamps"),
        ("07_COL_WallsRails",   "INT_COL_WallsAndRails"),
        ("08_COL_CockpitLegacy","INT_COL_CockpitLegacy"),
    ):
        c = bpy.data.collections.get(src_name)
        m = join_collection_to_mesh(c, out_name, exp_col, deps)
        if m:
            exported.append(m)

    col_dyn = bpy.data.collections.get("04_Dynamic_Nodes")
    cab_piv = Vector((ELEV_CX, ELEV_CY, FLOOR_ZS["F1"]))
    cab_root = bpy.data.objects.new("INT_Elevator_Cabin", None)
    cab_root.location = cab_piv.copy()
    exp_col.objects.link(cab_root)
    exported.append(cab_root)

    for ch in col_dyn.children:
        if ch.name == "DYN_Elevator_Cabin":
            m = join_collection_to_mesh(ch, "INT_Elevator_CabinMesh", exp_col, deps, pivot=cab_piv, parent=cab_root)
            if m:
                m.location = Vector((0.0, 0.0, 0.0))
                exported.append(m)
        elif ch.name.startswith("DYN_Elevator_CabinDoor_"):
            tag = ch.name[-1]
            m = join_collection_to_mesh(ch, f"INT_Elevator_CabinDoor_{tag}", exp_col, deps, pivot=cab_piv, parent=cab_root)
            if m:
                m.location = Vector((0.0, 0.0, 0.0))
                exported.append(m)
        elif ch.name == "DYN_DekaRoom_Holo":
            holo_piv = Vector((0.0, -4.40, FLOOR_ZS["F3"] + 1.15))
            m = join_collection_to_mesh(ch, "INT_DekaRoom_Holo", exp_col, deps, pivot=holo_piv)
            if m:
                exported.append(m)
        else:
            out_n = "INT_" + ch.name[4:]
            objs = collect_meshes(ch)
            if not objs:
                continue
            xs = [v.co.x + o.location.x for o in objs for v in o.data.vertices]
            ys = [v.co.y + o.location.y for o in objs for v in o.data.vertices]
            zs = [v.co.z + o.location.z for o in objs for v in o.data.vertices]
            piv = Vector((0.5 * (min(xs) + max(xs)), 0.5 * (min(ys) + max(ys)), min(zs)))
            m = join_collection_to_mesh(ch, out_n, exp_col, deps, pivot=piv)
            if m:
                exported.append(m)

    consolidate_exported_meshes_into_atlases(exported)

    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass

    bpy.ops.object.select_all(action="DESELECT")
    for o in exported:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_animations=False,
    )

    total_tris = 0
    for o in exported:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            total_tris += len(o.data.loop_triangles)
    sz_mb = os.path.getsize(GLB_OUT) / (1024 * 1024)

    manifest = {
        "asset": "AR_DekaBase_HQ_Interior_Pass2_5_FilmAuthentic",
        "film_references": [
            "references/hq_interior/rangerarchive_base_sheet.jpg",
            "references/hq_interior/film_interior_reference_sheet.jpg",
        ],
        "floors_z_meters": FLOOR_ZS,
        "small_doors_blender": {
            "front_storefront": {"center": [+7.63, -22.20, 0.0], "width": 3.00, "height": 2.90},
            "canyon_airlock":   {"center": [ 0.00, -11.00, 0.0], "width": 3.00, "height": 2.95},
            "rear_hub_gate":    {"center": [ 0.00, +13.20, 0.0], "width": 3.00, "height": 2.95},
        },
        "stairwell_blender": {
            "box_x": [STAIR_X0, STAIR_X1], "box_y": [STAIR_Y0, STAIR_Y1],
            "flight_width_m": 3.10, "slope_deg": 25.46, "collider": "exact_flush_wedge_prism",
        },
        "elevator_blender": {
            "shaft_center_xy": [ELEV_CX, ELEV_CY], "door_y": ELEV_Y0,
            "cabin_size_m": [4.04, 4.04, 3.28], "door_width_m": 2.60, "floors_z": FLOOR_ZS,
        },
        "cockpit_dock_blender": {
            "origin_xyz": [0.0, 0.0, 48.00],
            "rolling_door_xyz": [-3.60, +0.24, 48.02],
            "captain_chair_xyz": [0.0, -0.22, 48.02],
        },
        "export": {"path": "assets/models/dekabase_hq_interior.glb", "nodes": [o.name for o in exported], "tris": total_tris, "size_mb": round(sz_mb, 2)},
    }
    with open(MANIFEST_OUT, "w") as f:
        json.dump(manifest, f, indent=2)

    bpy.data.collections.remove(exp_col)
    for o in list(bpy.data.objects):
        if o.users == 0:
            bpy.data.objects.remove(o)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)

    for cn in ("05_COL_Floors", "06_COL_StairRamps", "07_COL_WallsRails", "08_COL_CockpitLegacy"):
        c = bpy.data.collections.get(cn)
        if c:
            c.hide_viewport = True
            c.hide_render = True

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"HQ_INTERIOR_PASS25_OK: {GLB_OUT} | nodes={len(exported)} | tris={total_tris} | size={sz_mb:.2f} MB")


def main():
    reset_scene()
    mats = create_interior_materials()
    col_fl = lib.get_col("01_Floors_Lobbies")
    col_st = lib.get_col("02_Stairwell")
    col_el = lib.get_col("03_Elevator_Shaft")
    col_dyn = lib.get_col("04_Dynamic_Nodes")
    col_cfl = lib.get_col("05_COL_Floors")
    col_crmp = lib.get_col("06_COL_StairRamps")
    col_cwl = lib.get_col("07_COL_WallsRails")

    build_b1_vaulted_dekamachine_hangar(mats, col_fl, col_cfl, col_cwl, col_dyn)
    build_f1_grand_atrium_and_doors(mats, col_fl, col_cfl, col_cwl, col_dyn)
    build_grand_open_stairwell(mats, col_st, col_cfl, col_crmp, col_cwl)
    build_oversized_glass_elevator(mats, col_el, col_cwl, col_dyn)
    build_mid_and_atrium_floors(mats, col_fl, col_cfl, col_crmp, col_cwl, col_dyn)
    build_f5_grand_concourse_and_cockpit(mats, col_fl, col_cfl, col_cwl)

    # Pass 4 — Deep Film-Authentic Hero Props, Laser Cells, Bridge Crane, Patrol Cycles & Micro-Details!
    film_props.add_f1_film_details(mats, col_fl, col_cwl, add_uv_box, add_col_box, add_sign_quad)
    film_props.add_f2_film_details(mats, col_fl, col_cwl, add_uv_box, add_col_box, add_sign_quad)
    film_props.add_f3_film_details(mats, col_fl, col_cwl, add_uv_box, add_col_box, add_sign_quad)
    film_props.add_f4_film_details(mats, col_fl, col_cwl, add_uv_box, add_col_box, add_sign_quad)
    film_props.add_f5_film_details(mats, col_fl, col_cwl, add_uv_box, add_col_box, add_sign_quad)
    film_props.add_stair_and_elevator_micro_details(mats, col_st, col_el, col_dyn, add_uv_box)

    bpy.context.view_layer.update()
    export_interior_glb()


if __name__ == "__main__":
    main()
