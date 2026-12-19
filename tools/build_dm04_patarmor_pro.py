#!/usr/bin/env python3
"""PRO 3D HERO VEHICLE PIPELINE — Vehicle #04 `DM04_PatArmor` (Delta Runner 4 — Deka Yellow)
Built DIRECTLY from the user-supplied canonical 3D sculpt (ZERO visible geometry alteration!):
  `references/vehicles/patarmor_canonical_20261218.glb`

Pipeline (100% canonical shape & silhouette preserved, rich dark-armored Toei PBR for Godot 4.8 Forward+ Vulkan):
  - Preserves 100% of the canonical hard-surface sculpt (1,475 welded verts / 2,848 faces!)
  - Uniformly scaled to Hangar Bay #04 (`S = 11.65`, `+90° Z` nose `-Y`, `+0.6528° X` wheel-leveling pitch,
    `Z0 == 0.0000m` -> `7.57W x 13.17L x 6.56H m`, cleanly inside `8.65W x 18.80L x 6.80H m` Bay #04!)
  - Extracts all 4 under-skirt canonical wheels (`Steer_FL/FR` -> `Wheel_FL/FR`, `Wheel_RL/RR`) dead-flat at
    `Z0 == 0.0000m`, preserving the visible lower tire arc 100% untouched while mirroring the hidden upper
    arc tucked inside the opaque armored fenders so wheels spin seamlessly 360° while driving!
  - Projects 5x 2K millimeter-calibrated `TSD-PatArmor.png` film livery plates (Z/Y-split Top-Body vs Top-Turret
    + Side-R + Side-L + Front 2K + Rear 2K) and bakes 2048x2048 Cycles PBR (`Albedo + Cavity AO`, `ORM`,
    `Bevel Normal`, `Emissive`) into 1 DrawCall!
"""

import math
import os
import subprocess
import sys
import time

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
sys.path.insert(0, os.path.join(ROOT, "tools"))

from pro_vehicle_cad_engine import (
    BAKED_TEX_DIR,
    _enable_cycles_gpu,
    ensure_object_mode,
)

SRC_GLB = os.path.join(ROOT, "references", "vehicles", "patarmor_canonical_20261218.glb")
PLATE_DIR = os.path.join(ROOT, "work", "patarmor_livery_plates")

# Exact uniform scale, orientation & leveling pitch measured directly from canonical GLB (`level_measure_dm04.py`):
SCALE_ARMOR = 11.65
YAW_DEG     = +90.0    # Maps raw -X (Front) -> Blender -Y (Front), matching DM01..DM05!
PITCH_DEG   = +0.6528  # Levels front/rear under-skirt wheels dead-flat to Z0 == 0.0000m!

# Exact projection plate bounds (must match `gen_patarmor_canon_livery.py`!)
X_MIN, X_MAX = -4.2, +4.2
Y_MIN, Y_MAX = -7.2, +7.2
Z_MIN, Z_MAX =  0.0, +7.0


def _get_wheel_pbr_mat():
    name = "Mat_DM04_Wheel_PBR"
    m = bpy.data.materials.get(name)
    if m is not None:
        bpy.data.materials.remove(m)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    im_alb = bpy.data.images.load(os.path.join(PLATE_DIR, "dm04_wheel_albedo.png"), check_existing=False)
    im_alb.colorspace_settings.name = "sRGB"
    im_alb.pack()
    t_alb = nt.nodes.new("ShaderNodeTexImage")
    t_alb.image = im_alb
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    im_orm = bpy.data.images.load(os.path.join(PLATE_DIR, "dm04_wheel_orm.png"), check_existing=False)
    im_orm.colorspace_settings.name = "Non-Color"
    im_orm.pack()
    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = im_orm
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    gltf_occ = nt.nodes.new("ShaderNodeGroup")
    occ_ng = bpy.data.node_groups.get("glTF Material Output")
    if occ_ng is None:
        occ_ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        occ_ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gltf_occ.node_tree = occ_ng
    nt.links.new(sep.outputs["Red"], gltf_occ.inputs["Occlusion"])
    return m


def _build_triplanar_source_material():
    """Cycles 6-direction Object-Space Projection Material for canonical DM04_PatArmor:
    - Top-Body (V-hood '4', yellow sponsons, white roof) vs Top-Turret (Z > 4.25m & Y > -2.0m: ruby beacons, floodlight drums, center rail)
    - Side Left/Right (giant side '4', framed sponson 'S.P.D', yellow/white crease, silver brow + side glass, floodlight pivot caps)
    - Front 2K (black V-grille, 2x2 C-jaw headlamps, 3-pane SWAT slit windshield, silver forehead band, twin 6-louver floodlights, twin ruby beacons)
    - Rear 2K (dark armored rear bulkhead, taillights, twin dark gunmetal drum backplates)"""
    m = bpy.data.materials.new("_DM04_ProjSource")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep_p = nt.nodes.new("ShaderNodeSeparateXYZ")
    sep_n = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geom.outputs["Position"], sep_p.inputs["Vector"])
    nt.links.new(geom.outputs["Normal"], sep_n.inputs["Vector"])

    def map_range(sock, fmin, fmax):
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.clamp = True
        mr.inputs["From Min"].default_value = fmin
        mr.inputs["From Max"].default_value = fmax
        mr.inputs["To Min"].default_value = 0.0
        mr.inputs["To Max"].default_value = 1.0
        nt.links.new(sock, mr.inputs["Value"])
        return mr.outputs["Result"]

    u_x = map_range(sep_p.outputs["X"], X_MIN, X_MAX)
    u_y = map_range(sep_p.outputs["Y"], Y_MIN, Y_MAX)
    u_z = map_range(sep_p.outputs["Z"], Z_MIN, Z_MAX)

    def make_uv(su, sv):
        c = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(su, c.inputs["X"])
        nt.links.new(sv, c.inputs["Y"])
        return c.outputs["Vector"]

    uv_top  = make_uv(u_x, u_y)
    uv_side = make_uv(u_y, u_z)
    uv_fr   = make_uv(u_x, u_z)

    def load_tex(fname, uv_sock, cs="sRGB"):
        img = bpy.data.images.load(os.path.join(PLATE_DIR, fname), check_existing=False)
        img.colorspace_settings.name = cs
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        tn.extension = "EXTEND"
        nt.links.new(uv_sock, tn.inputs["Vector"])
        return tn.outputs["Color"]

    def math_op(op, a, b=None):
        mn = nt.nodes.new("ShaderNodeMath")
        mn.operation = op
        if isinstance(a, (int, float)):
            mn.inputs[0].default_value = a
        else:
            nt.links.new(a, mn.inputs[0])
        if b is not None:
            if isinstance(b, (int, float)):
                mn.inputs[1].default_value = b
            else:
                nt.links.new(b, mn.inputs[1])
        return mn.outputs["Value"]

    def mix_col(fac, col_a, col_b):
        mx = nt.nodes.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.clamp_factor = True
        nt.links.new(fac, mx.inputs["Factor"])
        nt.links.new(col_a, mx.inputs[6])
        nt.links.new(col_b, mx.inputs[7])
        return mx.outputs[2]

    # Top-Turret applies strictly on elevated roof beacons & rear floodlight turret (Z > 4.95 OR (Z > 3.55 AND Y > 2.15))
    is_hi_roof = math_op("GREATER_THAN", sep_p.outputs["Z"], 4.95)
    is_rear_tur = math_op("MULTIPLY", math_op("GREATER_THAN", sep_p.outputs["Z"], 3.55), math_op("GREATER_THAN", sep_p.outputs["Y"], 2.15))
    is_turret = math_op("MAXIMUM", is_hi_roof, is_rear_tur)

    tb_alb = load_tex("plate_top_body_albedo.png", uv_top, "sRGB")
    tb_prm = load_tex("plate_top_body_prm.png", uv_top, "Non-Color")
    tb_emi = load_tex("plate_top_body_emit.png", uv_top, "sRGB")

    tt_alb = load_tex("plate_top_turret_albedo.png", uv_top, "sRGB")
    tt_prm = load_tex("plate_top_turret_prm.png", uv_top, "Non-Color")
    tt_emi = load_tex("plate_top_turret_emit.png", uv_top, "sRGB")

    top_alb = mix_col(is_turret, tb_alb, tt_alb)
    top_prm = mix_col(is_turret, tb_prm, tt_prm)
    top_emi = mix_col(is_turret, tb_emi, tt_emi)

    sr_alb = load_tex("plate_side_r_albedo.png", uv_side, "sRGB")
    sl_alb = load_tex("plate_side_l_albedo.png", uv_side, "sRGB")
    sd_prm = load_tex("plate_side_prm.png", uv_side, "Non-Color")
    sd_emi = load_tex("plate_side_emit.png", uv_side, "sRGB")
    is_right = math_op("GREATER_THAN", sep_n.outputs["X"], 0.0)
    sd_alb = mix_col(is_right, sl_alb, sr_alb)

    fr_alb = load_tex("plate_front_albedo.png", uv_fr, "sRGB")
    fr_prm = load_tex("plate_front_prm.png", uv_fr, "Non-Color")
    fr_emi = load_tex("plate_front_emit.png", uv_fr, "sRGB")

    rr_alb = load_tex("plate_rear_albedo.png", uv_fr, "sRGB")
    rr_prm = load_tex("plate_rear_prm.png", uv_fr, "Non-Color")
    rr_emi = load_tex("plate_rear_emit.png", uv_fr, "sRGB")

    # Front zone: ANY front-facing surface (N.y < -0.22) EXCEPT flat upper V-hood AND rear sponson front bevel (`Y > -3.80, Z < 3.48`)!
    # Specifically: Front plate owns ONLY (1) steep front prow bumper & C-jaw headlamps (Z < 2.42 AND Y < -3.80),
    # (2) sloped SWAT windshield & silver brow (Z > 3.48, Y < -1.5), (3) twin ruby beacons (Z > 4.98),
    # AND (4) front faces of the twin 6-louver rear floodlight drums (Z > 3.70, Y > 1.80)!
    ny_neg = math_op("LESS_THAN", sep_n.outputs["Y"], -0.22)
    z_low  = math_op("MULTIPLY", math_op("LESS_THAN", sep_p.outputs["Z"], 2.42), math_op("LESS_THAN", sep_p.outputs["Y"], -3.80))
    z_cab  = math_op("GREATER_THAN", sep_p.outputs["Z"], 3.48)
    is_front_zone = math_op("MULTIPLY", ny_neg, math_op("MAXIMUM", z_low, z_cab))
    is_rear_zone  = math_op("MULTIPLY", math_op("GREATER_THAN", sep_n.outputs["Y"], 0.35), math_op("GREATER_THAN", sep_p.outputs["Y"], +4.20))

    abs_nx = math_op("ABSOLUTE", sep_n.outputs["X"])
    abs_ny = math_op("ABSOLUTE", sep_n.outputs["Y"])
    pos_nz = math_op("MAXIMUM", sep_n.outputs["Z"], 0.0)
    neg_nz = math_op("MAXIMUM", math_op("MULTIPLY", sep_n.outputs["Z"], -1.0), 0.0)

    w_top = math_op("POWER", math_op("MULTIPLY", pos_nz, 1.15), 10.0)
    w_sd  = math_op("POWER", abs_nx, 10.0)
    w_fr  = math_op("MULTIPLY", math_op("POWER", math_op("MULTIPLY", abs_ny, 1.85), 10.0), is_front_zone)
    w_rr  = math_op("MULTIPLY", math_op("POWER", math_op("MULTIPLY", abs_ny, 1.45), 10.0), is_rear_zone)
    w_sum = math_op("ADD", math_op("ADD", w_top, w_sd), math_op("ADD", math_op("ADD", w_fr, w_rr), 1e-6))

    def blend4(c_top, c_sd, c_fr, c_rr):
        w_ts = math_op("ADD", w_top, w_sd)
        f_sd = math_op("DIVIDE", w_sd, math_op("MAXIMUM", w_ts, 1e-6))
        c_ts = mix_col(f_sd, c_top, c_sd)
        w_frr = math_op("ADD", w_fr, w_rr)
        f_rr = math_op("DIVIDE", w_rr, math_op("MAXIMUM", w_frr, 1e-6))
        c_frr = mix_col(f_rr, c_fr, c_rr)
        f_frr = math_op("DIVIDE", w_frr, w_sum)
        return mix_col(f_frr, c_ts, c_frr)

    fin_alb = blend4(top_alb, sd_alb, fr_alb, rr_alb)
    fin_prm = blend4(top_prm, sd_prm, fr_prm, rr_prm)
    fin_emi = blend4(top_emi, sd_emi, fr_emi, rr_emi)

    # Dark armored matte carbon on flat chassis floor underbelly (N.z < -0.68 and Z < 1.35m)
    is_under = math_op("MULTIPLY", math_op("GREATER_THAN", neg_nz, 0.68), math_op("LESS_THAN", sep_p.outputs["Z"], 1.35))
    rgb_blk = nt.nodes.new("ShaderNodeRGB"); rgb_blk.outputs["Color"].default_value = (0.022, 0.025, 0.032, 1.0)
    rgb_prm_blk = nt.nodes.new("ShaderNodeRGB"); rgb_prm_blk.outputs["Color"].default_value = (0.64, 0.35, 0.0, 1.0)
    rgb_zero = nt.nodes.new("ShaderNodeRGB"); rgb_zero.outputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    fin_alb = mix_col(is_under, fin_alb, rgb_blk.outputs["Color"])
    fin_prm = mix_col(is_under, fin_prm, rgb_prm_blk.outputs["Color"])
    fin_emi = mix_col(is_under, fin_emi, rgb_zero.outputs["Color"])

    sep_prm = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(fin_prm, sep_prm.inputs["Color"])
    nt.links.new(fin_alb, bsdf.inputs["Base Color"])
    nt.links.new(sep_prm.outputs["Red"], bsdf.inputs["Roughness"])
    nt.links.new(sep_prm.outputs["Green"], bsdf.inputs["Metallic"])
    nt.links.new(fin_emi, bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.65
    return m


def _bake_hero_body_2k(body_obj, tex_res=2048, ao_samples=16, bevel_radius=0.020):
    t0 = time.time()
    ensure_object_mode()
    scene = bpy.context.scene
    prev_engine = scene.render.engine
    backend = _enable_cycles_gpu(scene)

    prev_world = scene.world
    bake_world = bpy.data.worlds.new("_BakeWorld_DM04")
    bake_world.use_nodes = True
    bake_world.node_tree.nodes["Background"].inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bake_world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
    scene.world = bake_world

    prev_hide = {}
    for o in bpy.data.objects:
        if o.type == "MESH":
            prev_hide[o] = (o.hide_render, o.hide_viewport)
            o.hide_render = (o != body_obj)
            o.hide_viewport = (o != body_obj)

    me = body_obj.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    bake_uv = me.uv_layers.new(name="BakeUV")
    me.uv_layers.active = bake_uv

    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62.0), island_margin=0.005, area_weight=0.0, correct_aspect=True, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    src_mat = body_obj.data.materials[0]
    nt = src_mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    out_n = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")

    scene.render.bake.use_selected_to_active = False
    scene.render.bake.margin = 10
    scene.render.bake.use_clear = True

    def bake_channel(tag, bake_type, colorspace, samples_n):
        img = bpy.data.images.new(f"_dm04_{tag}", width=tex_res, height=tex_res, alpha=False, float_buffer=(bake_type == "NORMAL"))
        img.colorspace_settings.name = colorspace
        for n in nt.nodes:
            n.select = False
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        tn.select = True
        nt.nodes.active = tn
        scene.cycles.samples = samples_n
        bpy.ops.object.bake(type=bake_type)
        nt.nodes.remove(tn)
        arr = np.empty(tex_res * tex_res * 4, dtype=np.float32)
        img.pixels.foreach_get(arr)
        out_arr = arr.reshape((tex_res, tex_res, 4)).copy()
        bpy.data.images.remove(img)
        return out_arr

    def bake_socket_via_emit(tag, sock, colorspace="Non-Color"):
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(sock, em.inputs["Color"])
        em.inputs["Strength"].default_value = 1.0
        prev_link = out_n.inputs["Surface"].links[0].from_socket
        nt.links.new(em.outputs["Emission"], out_n.inputs["Surface"])
        arr = bake_channel(tag, "EMIT", colorspace, samples_n=2)
        nt.links.new(prev_link, out_n.inputs["Surface"])
        nt.nodes.remove(em)
        return arr

    alb_sock = bsdf.inputs["Base Color"].links[0].from_socket
    col_np = np.clip(bake_socket_via_emit("col", alb_sock, "sRGB")[:, :, :3], 0.0, 1.0)
    rgh_sock = bsdf.inputs["Roughness"].links[0].from_socket
    met_sock = bsdf.inputs["Metallic"].links[0].from_socket
    rgh_np = np.clip(bake_socket_via_emit("rgh", rgh_sock, "Non-Color")[:, :, 0], 0.0, 1.0)
    met_np = np.clip(bake_socket_via_emit("met", met_sock, "Non-Color")[:, :, 0], 0.0, 1.0)
    emi_sock = bsdf.inputs["Emission Color"].links[0].from_socket
    emi_np = np.clip(bake_socket_via_emit("emi", emi_sock, "sRGB")[:, :, :3], 0.0, 1.0)

    # Rich heavy-armor contact AO (grounded dark crevice depth!)
    ao_n = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao_n.samples = ao_samples
    ao_n.inputs["Distance"].default_value = 0.78
    em_ao = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ao_n.outputs["AO"], em_ao.inputs["Color"])
    prev_surf = out_n.inputs["Surface"].links[0].from_socket
    nt.links.new(em_ao.outputs["Emission"], out_n.inputs["Surface"])
    ao_np = np.clip(bake_channel("ao", "EMIT", "Non-Color", samples_n=ao_samples)[:, :, 0], 0.0, 1.0)
    nt.links.new(prev_surf, out_n.inputs["Surface"])
    nt.nodes.remove(ao_n); nt.nodes.remove(em_ao)

    bev_n = nt.nodes.new("ShaderNodeBevel")
    bev_n.samples = 8
    bev_n.inputs["Radius"].default_value = bevel_radius
    nt.links.new(bev_n.outputs["Normal"], bsdf.inputs["Normal"])
    nrm_np = np.clip(bake_channel("nrm", "NORMAL", "Non-Color", samples_n=4)[:, :, :3], 0.0, 1.0)
    nt.nodes.remove(bev_n)

    # Grounded heavy-armor AO blend (42% strength -> deep realistic crevice shading, keeps glowing lamps pure bright!)
    ao_shaped = np.clip(np.power(ao_np, 0.88), 0.22, 1.0)
    emi_mask = np.clip(np.max(emi_np, axis=2) * 3.0, 0.0, 1.0)
    ao_blend = (0.58 + 0.42 * ao_shaped) * (1.0 - emi_mask) + emi_mask
    col_final = np.clip(col_np * ao_blend[:, :, None], 0.0, 1.0)

    os.makedirs(BAKED_TEX_DIR, exist_ok=True)
    p_alb = os.path.join(BAKED_TEX_DIR, "dm04_patarmor_albedo_2k.png")
    p_orm = os.path.join(BAKED_TEX_DIR, "dm04_patarmor_orm_2k.png")
    p_nrm = os.path.join(BAKED_TEX_DIR, "dm04_patarmor_normal_2k.png")
    p_emi = os.path.join(BAKED_TEX_DIR, "dm04_patarmor_emit_2k.png")

    def save_png(arr3, path, is_srgb=False):
        img = bpy.data.images.new(os.path.basename(path), width=tex_res, height=tex_res, alpha=False)
        img.colorspace_settings.name = "sRGB" if is_srgb else "Non-Color"
        rgba = np.ones((tex_res, tex_res, 4), dtype=np.float32)
        rgba[:, :, :3] = arr3
        img.pixels.foreach_set(rgba.ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        bpy.data.images.remove(img)

    orm_np = np.stack([ao_shaped, rgh_np, met_np], axis=2)
    save_png(col_final, p_alb, is_srgb=True)
    save_png(orm_np, p_orm, is_srgb=False)
    save_png(nrm_np, p_nrm, is_srgb=False)
    save_png(emi_np, p_emi, is_srgb=True)

    bm_mat = bpy.data.materials.get("Mat_DM_Baked_dm04_patarmor") or bpy.data.materials.new("Mat_DM_Baked_dm04_patarmor")
    bm_mat.use_nodes = True
    bnt = bm_mat.node_tree
    bnt.nodes.clear()
    b_out = bnt.nodes.new("ShaderNodeOutputMaterial")
    b_bsdf = bnt.nodes.new("ShaderNodeBsdfPrincipled")
    bnt.links.new(b_bsdf.outputs["BSDF"], b_out.inputs["Surface"])

    def add_packed_tex(path, cs):
        im = bpy.data.images.load(path, check_existing=False)
        im.colorspace_settings.name = cs
        im.pack()
        tn = bnt.nodes.new("ShaderNodeTexImage")
        tn.image = im
        return tn

    t_alb = add_packed_tex(p_alb, "sRGB")
    t_orm = add_packed_tex(p_orm, "Non-Color")
    t_nrm = add_packed_tex(p_nrm, "Non-Color")
    t_emi = add_packed_tex(p_emi, "sRGB")

    bnt.links.new(t_alb.outputs["Color"], b_bsdf.inputs["Base Color"])
    sep = bnt.nodes.new("ShaderNodeSeparateColor")
    bnt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    bnt.links.new(sep.outputs["Green"], b_bsdf.inputs["Roughness"])
    bnt.links.new(sep.outputs["Blue"], b_bsdf.inputs["Metallic"])

    gltf_occ = bnt.nodes.new("ShaderNodeGroup")
    occ_ng = bpy.data.node_groups.get("glTF Material Output")
    if occ_ng is None:
        occ_ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        occ_ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gltf_occ.node_tree = occ_ng
    bnt.links.new(sep.outputs["Red"], gltf_occ.inputs["Occlusion"])

    nrm_map = bnt.nodes.new("ShaderNodeNormalMap")
    nrm_map.inputs["Strength"].default_value = 0.88
    bnt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    bnt.links.new(nrm_map.outputs["Normal"], b_bsdf.inputs["Normal"])

    bnt.links.new(t_emi.outputs["Color"], b_bsdf.inputs["Emission Color"])
    b_bsdf.inputs["Emission Strength"].default_value = 1.25
    if "Coat Weight" in b_bsdf.inputs:
        b_bsdf.inputs["Coat Weight"].default_value = 0.78
        b_bsdf.inputs["Coat Roughness"].default_value = 0.05

    body_obj.data.materials.clear()
    body_obj.data.materials.append(bm_mat)
    bpy.data.materials.remove(src_mat)

    scene.world = prev_world
    bpy.data.worlds.remove(bake_world)
    scene.render.engine = prev_engine
    for o, (hr, hv) in prev_hide.items():
        if o.name in bpy.data.objects:
            o.hide_render = hr
            o.hide_viewport = hv

    print(f"  [BAKE-2K] dm04_patarmor baked via {backend} ({tex_res}px) in {time.time()-t0:.1f}s -> Albedo/ORM/Normal/Emit!")


def build_dm04_patarmor_pro(mats_unused, uvs, col, do_bake_2k=True):
    """Build Hero Vehicle #04 `DM04_PatArmor` directly from user's canonical 3D sculpt (0 visible geometry alteration!)
    with 4 rolling under-skirt wheels (`Steer_FL/FR` -> `Wheel_FL/FR`, `Wheel_RL/RR`), `Z0 == 0.0000m`, & 2K PBR!"""
    subprocess.run(["python3", os.path.join(ROOT, "tools", "gen_patarmor_canon_livery.py")], check=True)

    root = bpy.data.objects.new("DM04_PatArmor", None)
    col.objects.link(root)

    mat_wheel_pbr = _get_wheel_pbr_mat()

    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)
    imported = [o for o in bpy.data.objects if o not in before]
    src_meshes = [o for o in imported if o.type == "MESH"]
    assert src_meshes, f"No meshes found in {SRC_GLB}"

    bm = bmesh.new()
    M_base = Matrix.Scale(SCALE_ARMOR, 4) @ Matrix.Rotation(math.radians(YAW_DEG), 4, "Z")
    for sm in src_meshes:
        t = bmesh.new()
        t.from_mesh(sm.data)
        bmesh.ops.transform(t, matrix=M_base @ sm.matrix_world, verts=t.verts[:])
        me_t = bpy.data.meshes.new("_tmp_imp4")
        t.to_mesh(me_t); t.free()
        bm.from_mesh(me_t)
        bpy.data.meshes.remove(me_t)
    for o in imported:
        bpy.data.objects.remove(o, do_unlink=True)

    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.004)
    xs0 = [v.co.x for v in bm.verts]; ys0 = [v.co.y for v in bm.verts]
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=(-0.5 * (min(xs0) + max(xs0)), -0.5 * (min(ys0) + max(ys0)), 0.0))
    bmesh.ops.rotate(bm, cent=(0.0, 0.0, 0.0), matrix=Matrix.Rotation(math.radians(PITCH_DEG), 3, "X"), verts=bm.verts[:])
    min_z = min(v.co.z for v in bm.verts)
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=(0.0, 0.0, -min_z))
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    # Connected components -> cleanly separate 4 under-skirt wheel arcs vs Armored Body/Turret/Beacons!
    vis = set()
    vert_comp = {}
    comps = []
    for v in bm.verts:
        if v.index in vis:
            continue
        cid = len(comps)
        st = [v]
        cverts = []
        while st:
            cur = st.pop()
            if cur.index in vis:
                continue
            vis.add(cur.index)
            vert_comp[cur.index] = cid
            cverts.append(cur)
            for e in cur.link_edges:
                ov = e.other_vert(cur)
                if ov.index not in vis:
                    st.append(ov)
        xs = [c.co.x for c in cverts]; ys = [c.co.y for c in cverts]; zs = [c.co.z for c in cverts]
        comps.append({
            "id": cid, "verts": cverts, "n": len(cverts),
            "bbox": (min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)),
            "ctr": Vector((0.5 * (min(xs) + max(xs)), 0.5 * (min(ys) + max(ys)), 0.5 * (min(zs) + max(zs)))),
        })

    wheel_map = {}
    body_cids = set()
    for cp in comps:
        x0, x1, y0, y1, z0, z1 = cp["bbox"]
        ctr = cp["ctr"]
        is_wheel = (30 <= cp["n"] <= 90) and (abs(ctr.x) > 1.0) and (z0 < 0.25) and (z1 < 1.50)
        if is_wheel:
            lr = "R" if ctr.x > 0.0 else "L"
            fr = "F" if ctr.y < 0.0 else "R"
            wheel_map[f"Wheel_{fr}{lr}"] = cp
        else:
            body_cids.add(cp["id"])

    assert len(wheel_map) == 4, f"Expected 4 canonical wheel islands, got {list(wheel_map.keys())}"

    def extract_submesh(cids, obj_name):
        sub = bmesh.new()
        vmap = {}
        for f in bm.faces:
            if vert_comp[f.verts[0].index] in cids:
                nvs = []
                for v in f.verts:
                    nv = vmap.get(v.index)
                    if nv is None:
                        nv = sub.verts.new(v.co)
                        vmap[v.index] = nv
                    nvs.append(nv)
                try:
                    nf = sub.faces.new(nvs)
                    nf.smooth = True
                except ValueError:
                    pass
        bmesh.ops.recalc_face_normals(sub, faces=sub.faces[:])
        me = bpy.data.meshes.new(obj_name + "_Mesh")
        sub.to_mesh(me)
        sub.free()
        ob = bpy.data.objects.new(obj_name, me)
        col.objects.link(ob)
        return ob

    # 1. Canonical Armored Body + Floodlight Turret + Ruby Beacons (`DM04_PatArmor_Body`)
    body_obj = extract_submesh(body_cids, "DM04_PatArmor_Body")
    body_obj.parent = root

    bm_b = bmesh.new()
    bm_b.from_mesh(body_obj.data)
    bm_b.edges.ensure_lookup_table()
    sharp_e = [e for e in bm_b.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(36.0)]
    if sharp_e:
        bmesh.ops.split_edges(bm_b, edges=sharp_e)
    for f in bm_b.faces:
        f.smooth = True
    bm_b.to_mesh(body_obj.data)
    bm_b.free()

    proj_mat = _build_triplanar_source_material()
    body_obj.data.materials.append(proj_mat)

    if do_bake_2k:
        _bake_hero_body_2k(body_obj, tex_res=2048, ao_samples=16, bevel_radius=0.020)

    # 2. Extract 4 Under-Skirt Wheels at exact canonical (cx, cy), mirroring hidden upper arc tucked inside
    #    the opaque yellow armor skirt so wheels roll seamlessly 360° while keeping 100% canonical lower profile!
    for wname in ("Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"):
        cp = wheel_map[wname]
        w_obj = extract_submesh({cp["id"]}, wname)
        x0, x1, y0, y1, z0, z1 = cp["bbox"]
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y0 + y1)
        r_wheel = 0.5 * (y1 - y0)  # True tire radius from fore-aft tire span!
        cz_axle = z0 + r_wheel     # Axle center exactly r_wheel above tire bottom -> Z0 == 0.0000m!

        # Shift lower canonical arc to local axle coords + mirror hidden upper half across Z=0 for 360° rolling!
        bm_w = bmesh.new()
        bm_w.from_mesh(w_obj.data)
        for v in bm_w.verts:
            v.co = Vector((v.co.x - cx, v.co.y - cy, v.co.z - cz_axle))
        # Duplicate & mirror Z -> -Z ONLY for faces below Z=0 so upper tire completes seamlessly inside armor!
        orig_faces = list(bm_w.faces)
        mv_map = {}
        for f in orig_faces:
            nvs = []
            for v in f.verts:
                mv = mv_map.get(v.index)
                if mv is None:
                    mv = bm_w.verts.new(Vector((v.co.x, v.co.y, -v.co.z)))
                    mv_map[v.index] = mv
                nvs.append(mv)
            try:
                nf = bm_w.faces.new(list(reversed(nvs)))
                nf.smooth = True
            except ValueError:
                pass
        bmesh.ops.remove_doubles(bm_w, verts=bm_w.verts[:], dist=0.01)
        bmesh.ops.recalc_face_normals(bm_w, faces=bm_w.faces[:])
        bm_w.normal_update()

        uv_layer = bm_w.loops.layers.uv.verify()
        sx = 1.0 if cx > 0.0 else -1.0
        w_half_x = 0.5 * (x1 - x0)
        for f in bm_w.faces:
            fc = f.calc_center_median()
            is_outer = (sx * fc.x > 0.15 * w_half_x) and (sx * f.normal.x > 0.20)
            for lp in f.loops:
                if is_outer:
                    u = 0.5 + (lp.vert.co.y / max(0.01, r_wheel)) * 0.46
                    v = 0.5 + (lp.vert.co.z / max(0.01, r_wheel)) * 0.46
                    lp[uv_layer].uv = (max(0.02, min(0.98, u)), max(0.02, min(0.98, v)))
                else:
                    lp[uv_layer].uv = (0.03, 0.03)
            f.smooth = True

        sharp_we = [e for e in bm_w.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(42.0)]
        if sharp_we:
            bmesh.ops.split_edges(bm_w, edges=sharp_we)
        me_w = w_obj.data
        bm_w.to_mesh(me_w)
        bm_w.free()
        w_obj.data.materials.append(mat_wheel_pbr)

        local_min_z = min(v.co.z for v in me_w.vertices)
        target_pos = Vector((cx, cy, -local_min_z))

        is_steer = wname in ("Wheel_FL", "Wheel_FR")
        if is_steer:
            st = bpy.data.objects.new(wname.replace("Wheel_", "Steer_"), None)
            col.objects.link(st)
            st.parent = root
            st.location = target_pos
            w_obj.parent = st
            w_obj.location = Vector((0.0, 0.0, 0.0))
        else:
            w_obj.parent = root
            w_obj.location = target_pos

    bm.free()
    bpy.context.view_layer.update()
    return root


def _render_standalone_qa(root_obj):
    qa_dir = os.path.join(ROOT, "work", "patarmor_canon_qa")
    os.makedirs(qa_dir, exist_ok=True)
    sc = bpy.context.scene
    _enable_cycles_gpu(sc)
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 640
    sc.render.resolution_y = 480
    sc.world = bpy.data.worlds.new("_QAWorld4")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.07, 0.10, 1.0)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.80

    ld = bpy.data.lights.new("SunKey", "SUN"); ld.energy = 3.5; ld.color = (1.0, 0.98, 0.94)
    lo = bpy.data.objects.new("SunKey", ld); lo.rotation_euler = (math.radians(44), math.radians(12), math.radians(-38))
    sc.collection.objects.link(lo)
    ld2 = bpy.data.lights.new("SunRim", "SUN"); ld2.energy = 1.6; ld2.color = (0.78, 0.88, 1.0)
    lo2 = bpy.data.objects.new("SunRim", ld2); lo2.rotation_euler = (math.radians(32), 0, math.radians(142))
    sc.collection.objects.link(lo2)

    cd = bpy.data.cameras.new("QACam"); cd.lens = 48
    co = bpy.data.objects.new("QACam", cd); sc.collection.objects.link(co); sc.camera = co

    ctr = Vector((0.0, 0.0, 3.0))
    shots = [
        ("qa_hero_3q_front", Vector((-10.8, -11.8, 6.2))),
        ("qa_hero_3q_rear",  Vector((+10.8, +11.8, 6.2))),
        ("qa_side_right",    Vector((+16.0,   0.0, 3.1))),
        ("qa_side_left",     Vector((-16.0,   0.0, 3.1))),
        ("qa_front_low",     Vector((  0.0, -15.0, 3.2))),
        ("qa_rear_low",      Vector((  0.0, +15.0, 3.6))),
    ]
    for nm, pos in shots:
        co.location = pos
        co.rotation_euler = (ctr - pos).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(qa_dir, f"{nm}.png")
        bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("DM04_PATARMOR_PRO")
    bpy.context.scene.collection.children.link(col)
    v4 = build_dm04_patarmor_pro(None, {}, col, do_bake_2k=True)

    pts = []
    tris = 0
    wzs = []
    stack = [v4]
    while stack:
        o = stack.pop()
        if o.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
            vp = [o.matrix_world @ v.co for v in o.data.vertices]
            pts.extend(vp)
            if o.name.startswith("Wheel_"):
                wzs.append((o.name, round(min(p.z for p in vp), 4)))
        stack.extend(o.children)
    w = max(p.x for p in pts) - min(p.x for p in pts)
    d = max(p.y for p in pts) - min(p.y for p in pts)
    z0, z1 = min(p.z for p in pts), max(p.z for p in pts)
    print(f"=== DM04_PATARMOR_CANONICAL_PRO AUDIT ===")
    print(f"  Dims: {w:.2f}W x {d:.2f}L x {z1-z0:.2f}H m (Z0={z0:+.4f}m) | Tris={tris}")
    print(f"  Wheels Z_min: {wzs}")

    out_glb = os.path.join(ROOT, "assets", "models", "vehicles", "dm04_patarmor.glb")
    os.makedirs(os.path.dirname(out_glb), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    stack = [v4]
    while stack:
        o = stack.pop(); o.select_set(True); stack.extend(o.children)
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="AUTO",
    )
    print(f"  EXPORTED -> {out_glb} ({os.path.getsize(out_glb)/1024.0:.1f} KB)")

    if "--qa" in sys.argv:
        _render_standalone_qa(v4)


if __name__ == "__main__":
    main()
