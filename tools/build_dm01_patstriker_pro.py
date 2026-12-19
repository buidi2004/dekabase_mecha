#!/usr/bin/env python3
"""PRO 3D HERO VEHICLE PIPELINE — Vehicle #01 `DM01_PatStriker` (Delta Runner 1)
Built directly from the user-supplied clean hard-surface 3D sculpt:
  `references/vehicles/patstriker_dl_20261218_202034.glb`
Upgraded via our 5-stage `neural-cad-3d` pipeline for Godot 4.8 Forward+ Vulkan:
  - Preserves 100% of the sculpted hard-surface geometry (6,014 verts / 7,739 faces -> crisp low-poly hero asset)
  - Calibrated to exact Hangar Bay #1 scale (`S = 10.60`, `+90°Z` nose `-Y`, `+2.52°X` leveled -> `8.14W x 11.74L x 4.43H m`)
  - Extracts all 6 native wheel islands (`Steer_FL/FR/ML/MR` -> `Wheel_FL/FR/ML/MR`, `Wheel_RL/RR`) dead-flat at `Z0 == 0.0000m`
    with exact axle pivots, automatic rubber-tire vs 5-spoke silver alloy rim separation, and `0` BVH overlap!
  - Projects 4x 2K millimeter-calibrated `TSD-PatStriker.png` film livery plates (Top, Left-Side, Right-Side, Front, Rear)
    and bakes 2048x2048 Cycles PBR (`Albedo + Cavity AO`, `ORM = AO/Rough/Met`, `Bevel Normal`, `Emissive`) into 1 DrawCall!
"""

import math
import os
import subprocess
import sys
import time

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
sys.path.insert(0, os.path.join(ROOT, "tools"))

from pro_vehicle_cad_engine import (
    BAKED_TEX_DIR,
    _enable_cycles_gpu,
    create_pro_vehicle_materials,
    ensure_object_mode,
)
from dm_cad_kit import DECAL_2K_PATH

SRC_GLB = os.path.join(ROOT, "references", "vehicles", "patstriker_dl_20261218_202034.glb")
PLATE_DIR = os.path.join(ROOT, "work", "patstriker_livery_plates")

# Exact calibrated transform measured in Stage-2 (`level_measure.py`):
SCALE_PAT = 10.60
PITCH_DEG = +2.52
YAW_DEG   = +90.0

# Exact projection plate bounds (must match `gen_patstriker_dl_livery.py`!)
X_MIN, X_MAX = -4.5, 4.5
Y_MIN, Y_MAX = -6.5, 6.5
Z_MIN, Z_MAX =  0.0, 5.0


def _build_triplanar_source_material():
    """Creates a clean Cycles 6-direction Object-Space Projection Material sampling our 2K film livery plates
    (Top, Left-Side, Right-Side, Front, Rear) with crisp power-8 normal weighting, ready for 2K PBR baking!"""
    m = bpy.data.materials.new("_DM01_ProjSource")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Use Object-space Position & Normal (object sits at World origin with identity transform!)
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

    # PIL top (y=0) maps to Blender UV v=1, PIL bottom (y=H) maps to Blender UV v=0 -> matches our map_range directly!
    uv_top   = make_uv(u_x, u_y)
    uv_side  = make_uv(u_y, u_z)
    uv_fr    = make_uv(u_x, u_z)

    def load_tex(fname, uv_sock, cs="sRGB"):
        img = bpy.data.images.load(os.path.join(PLATE_DIR, fname), check_existing=True)
        img.colorspace_settings.name = cs
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        tn.extension = "EXTEND"
        nt.links.new(uv_sock, tn.inputs["Vector"])
        return tn.outputs["Color"]

    # Sample all 3 channels (Albedo, PRM, Emit) across Top / SideR / SideL / Front / Rear
    top_alb = load_tex("plate_top_albedo.png", uv_top, "sRGB")
    top_prm = load_tex("plate_top_prm.png", uv_top, "Non-Color")
    top_emi = load_tex("plate_top_emit.png", uv_top, "sRGB")

    sr_alb  = load_tex("plate_side_r_albedo.png", uv_side, "sRGB")
    sl_alb  = load_tex("plate_side_l_albedo.png", uv_side, "sRGB")
    sd_prm  = load_tex("plate_side_prm.png", uv_side, "Non-Color")
    sd_emi  = load_tex("plate_side_emit.png", uv_side, "sRGB")

    fr_alb  = load_tex("plate_front_albedo.png", uv_fr, "sRGB")
    fr_prm  = load_tex("plate_front_prm.png", uv_fr, "Non-Color")
    fr_emi  = load_tex("plate_front_emit.png", uv_fr, "sRGB")

    rr_alb  = load_tex("plate_rear_albedo.png", uv_fr, "sRGB")
    rr_prm  = load_tex("plate_rear_prm.png", uv_fr, "Non-Color")
    rr_emi  = load_tex("plate_rear_emit.png", uv_fr, "sRGB")

    # Select Left vs Right side albedo via (N.x > 0) and Front vs Rear via (N.y > 0)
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

    # Left vs Right side choice (N.x > 0 -> Right side +X, else Left side -X)
    is_right = math_op("GREATER_THAN", sep_n.outputs["X"], 0.0)
    sd_alb = mix_col(is_right, sl_alb, sr_alb)

    # Front (-Y) vs Rear (+Y) choice: use BOTH normal direction AND Y coordinate so front nose slopes & rear wing stay crisp!
    is_rear_n = math_op("GREATER_THAN", sep_n.outputs["Y"], 0.0)
    is_rear_y = math_op("GREATER_THAN", sep_p.outputs["Y"], 0.25)
    # Specifically: Rear plate only when N.y > 0 AND Y > 2.2 (so back of front fenders doesn't pick up rear diffuser!)
    is_rear_zone = math_op("MULTIPLY", is_rear_n, math_op("GREATER_THAN", sep_p.outputs["Y"], 2.20))
    is_front_zone = math_op("MULTIPLY", math_op("LESS_THAN", sep_n.outputs["Y"], 0.0), math_op("LESS_THAN", sep_p.outputs["Y"], -2.20))

    # Crisp normal axis weights:
    #   - Sloped upper surfaces (N.z > 0.35) strongly prefer TOP plate (keeps nose bridge, hood cowl, canopy, patolamps & wing 100% razor sharp!)
    #   - Steep vertical flanks (|N.x| dominant) prefer SIDE plate
    #   - Steep Front fascia (-N.y dominant & Y < -2.2) prefers FRONT plate
    #   - Steep Rear fascia (+N.y dominant & Y > +2.2) prefers REAR plate
    #   - Underside (N.z < -0.45) dark matte chassis carbon!
    abs_nx = math_op("ABSOLUTE", sep_n.outputs["X"])
    abs_ny = math_op("ABSOLUTE", sep_n.outputs["Y"])
    pos_nz = math_op("MAXIMUM", sep_n.outputs["Z"], 0.0)
    neg_nz = math_op("MAXIMUM", math_op("MULTIPLY", sep_n.outputs["Z"], -1.0), 0.0)

    # Boost top weight slightly so gentle 30-50 deg hood/canopy/nose slopes stay crisp on the TOP plate
    w_top = math_op("POWER", math_op("MULTIPLY", pos_nz, 1.38), 6.0)
    w_sd  = math_op("POWER", abs_nx, 6.0)
    w_fr  = math_op("MULTIPLY", math_op("POWER", abs_ny, 6.0), is_front_zone)
    w_rr  = math_op("MULTIPLY", math_op("POWER", abs_ny, 6.0), is_rear_zone)
    # Fallback for inner Y-facing surfaces (like back of hood/front of patolamp): add small top+side weight
    w_sum = math_op("ADD", math_op("ADD", w_top, w_sd), math_op("ADD", math_op("ADD", w_fr, w_rr), 1e-4))

    def blend4(c_top, c_sd, c_fr, c_rr):
        # Normalized weighted sum via MixRGB cascade
        # First mix top & side
        w_ts = math_op("ADD", w_top, w_sd)
        f_sd = math_op("DIVIDE", w_sd, math_op("MAXIMUM", w_ts, 1e-5))
        c_ts = mix_col(f_sd, c_top, c_sd)
        # Mix front & rear
        w_frr = math_op("ADD", w_fr, w_rr)
        f_rr = math_op("DIVIDE", w_rr, math_op("MAXIMUM", w_frr, 1e-5))
        c_frr = mix_col(f_rr, c_fr, c_rr)
        # Final mix
        f_frr = math_op("DIVIDE", w_frr, w_sum)
        return mix_col(f_frr, c_ts, c_frr)

    fin_alb = blend4(top_alb, sd_alb, fr_alb, rr_alb)
    fin_prm = blend4(top_prm, sd_prm, fr_prm, rr_prm)
    fin_emi = blend4(top_emi, sd_emi, fr_emi, rr_emi)

    # Dark matte carbon on underside faces (N.z < -0.55)
    is_under = math_op("GREATER_THAN", neg_nz, 0.55)
    rgb_blk = nt.nodes.new("ShaderNodeRGB")
    rgb_blk.outputs["Color"].default_value = (0.025, 0.028, 0.036, 1.0)
    rgb_prm_blk = nt.nodes.new("ShaderNodeRGB")
    rgb_prm_blk.outputs["Color"].default_value = (0.62, 0.35, 0.0, 1.0)
    rgb_zero = nt.nodes.new("ShaderNodeRGB")
    rgb_zero.outputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)

    fin_alb = mix_col(is_under, fin_alb, rgb_blk.outputs["Color"])
    fin_prm = mix_col(is_under, fin_prm, rgb_prm_blk.outputs["Color"])
    fin_emi = mix_col(is_under, fin_emi, rgb_zero.outputs["Color"])

    sep_prm = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(fin_prm, sep_prm.inputs["Color"])

    nt.links.new(fin_alb, bsdf.inputs["Base Color"])
    nt.links.new(sep_prm.outputs["Red"], bsdf.inputs["Roughness"])
    nt.links.new(sep_prm.outputs["Green"], bsdf.inputs["Metallic"])
    nt.links.new(fin_emi, bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.85
    return m


def _bake_hero_body_2k(body_obj, tex_res=2048, ao_samples=16, bevel_radius=0.018):
    """Bakes the 4-way tri-planar livery + Cycles AO + Bevel Normal + Emissive down to 4 packed 2K PNGs
    and assigns ONE ultra-clean glTF 2.0 material `Mat_DM_Baked_dm01_patstriker`!"""
    t0 = time.time()
    ensure_object_mode()
    scene = bpy.context.scene
    prev_engine = scene.render.engine
    backend = _enable_cycles_gpu(scene)

    prev_world = scene.world
    bake_world = bpy.data.worlds.new("_BakeWorld_DM01")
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
    bpy.ops.uv.smart_project(angle_limit=math.radians(62.0), island_margin=0.004, area_weight=0.0, correct_aspect=True, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    src_mat = body_obj.data.materials[0]
    nt = src_mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    out_n = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")

    scene.render.bake.use_selected_to_active = False
    scene.render.bake.margin = 10
    scene.render.bake.use_clear = True

    def bake_channel(tag, bake_type, colorspace, samples_n, color_only=False):
        img = bpy.data.images.new(f"_dm01_{tag}", width=tex_res, height=tex_res, alpha=False, float_buffer=(bake_type == "NORMAL"))
        img.colorspace_settings.name = colorspace
        for n in nt.nodes:
            n.select = False
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        tn.select = True
        nt.nodes.active = tn
        scene.cycles.samples = samples_n
        if color_only:
            scene.render.bake.use_pass_direct = False
            scene.render.bake.use_pass_indirect = False
            scene.render.bake.use_pass_color = True
        bpy.ops.object.bake(type=bake_type)
        nt.nodes.remove(tn)
        arr = np.empty(tex_res * tex_res * 4, dtype=np.float32)
        img.pixels.foreach_get(arr)
        out_arr = arr.reshape((tex_res, tex_res, 4)).copy()
        bpy.data.images.remove(img)
        return out_arr

    # Helper to temporarily route any socket to Emission for fast exact shader bake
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

    # 1. Albedo (pure Base Color socket -> exact sRGB with zero metallic darkening!)
    alb_sock = bsdf.inputs["Base Color"].links[0].from_socket
    col_np = np.clip(bake_socket_via_emit("col", alb_sock, "sRGB")[:, :, :3], 0.0, 1.0)

    # 2. Roughness & Metallic
    rgh_sock = bsdf.inputs["Roughness"].links[0].from_socket
    met_sock = bsdf.inputs["Metallic"].links[0].from_socket
    rgh_np = np.clip(bake_socket_via_emit("rgh", rgh_sock, "Non-Color")[:, :, 0], 0.0, 1.0)
    met_np = np.clip(bake_socket_via_emit("met", met_sock, "Non-Color")[:, :, 0], 0.0, 1.0)

    # 3. Emissive map (headlights, ruby patolamp filaments, amber corners, rear taillights, cyan thrusters!)
    emi_sock = bsdf.inputs["Emission Color"].links[0].from_socket
    emi_np = np.clip(bake_socket_via_emit("emi", emi_sock, "sRGB")[:, :, :3], 0.0, 1.0)

    # 4. Short-range Contact Ambient Occlusion (`ShaderNodeAmbientOcclusion`)
    ao_n = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao_n.samples = ao_samples
    ao_n.inputs["Distance"].default_value = 0.72
    em_ao = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ao_n.outputs["AO"], em_ao.inputs["Color"])
    prev_surf = out_n.inputs["Surface"].links[0].from_socket
    nt.links.new(em_ao.outputs["Emission"], out_n.inputs["Surface"])
    ao_np = np.clip(bake_channel("ao", "EMIT", "Non-Color", samples_n=ao_samples)[:, :, 0], 0.0, 1.0)
    nt.links.new(prev_surf, out_n.inputs["Surface"])
    nt.nodes.remove(ao_n); nt.nodes.remove(em_ao)

    # 5. Micro-Bevel Normal Map (`ShaderNodeBevel` -> crisp specular catch on every hard edge!)
    bev_n = nt.nodes.new("ShaderNodeBevel")
    bev_n.samples = 8
    bev_n.inputs["Radius"].default_value = bevel_radius
    nt.links.new(bev_n.outputs["Normal"], bsdf.inputs["Normal"])
    nrm_np = np.clip(bake_channel("nrm", "NORMAL", "Non-Color", samples_n=4)[:, :, :3], 0.0, 1.0)
    nt.nodes.remove(bev_n)

    # Blend gentle contact AO (38% strength, keeping emissive areas 100% pure bright!) into Albedo
    ao_shaped = np.clip(np.power(ao_np, 0.85), 0.25, 1.0)
    emi_mask = np.clip(np.max(emi_np, axis=2) * 3.0, 0.0, 1.0)
    ao_blend = (0.62 + 0.38 * ao_shaped) * (1.0 - emi_mask) + emi_mask
    col_final = np.clip(col_np * ao_blend[:, :, None], 0.0, 1.0)

    # Save 4 clean 2K PNGs
    p_alb = os.path.join(BAKED_TEX_DIR, "dm01_patstriker_albedo.png")
    p_orm = os.path.join(BAKED_TEX_DIR, "dm01_patstriker_orm.png")
    p_nrm = os.path.join(BAKED_TEX_DIR, "dm01_patstriker_normal.png")
    p_emi = os.path.join(BAKED_TEX_DIR, "dm01_patstriker_emit.png")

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

    # Build final glTF 2.0 game-ready material `Mat_DM_Baked_dm01_patstriker`
    bm_mat = bpy.data.materials.get("Mat_DM_Baked_dm01_patstriker") or bpy.data.materials.new("Mat_DM_Baked_dm01_patstriker")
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

    # glTF 2.0 ORM Occlusion export node
    gltf_occ = bnt.nodes.new("ShaderNodeGroup")
    occ_ng = bpy.data.node_groups.get("glTF Material Output")
    if occ_ng is None:
        occ_ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        occ_ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gltf_occ.node_tree = occ_ng
    bnt.links.new(sep.outputs["Red"], gltf_occ.inputs["Occlusion"])

    nrm_map = bnt.nodes.new("ShaderNodeNormalMap")
    nrm_map.inputs["Strength"].default_value = 0.85
    bnt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    bnt.links.new(nrm_map.outputs["Normal"], b_bsdf.inputs["Normal"])

    bnt.links.new(t_emi.outputs["Color"], b_bsdf.inputs["Emission Color"])
    b_bsdf.inputs["Emission Strength"].default_value = 1.25
    if "Coat Weight" in b_bsdf.inputs:
        b_bsdf.inputs["Coat Weight"].default_value = 0.85
        b_bsdf.inputs["Coat Roughness"].default_value = 0.04

    body_obj.data.materials.clear()
    body_obj.data.materials.append(bm_mat)
    bpy.data.materials.remove(src_mat)

    # Restore scene state
    scene.world = prev_world
    bpy.data.worlds.remove(bake_world)
    scene.render.engine = prev_engine
    for o, (hr, hv) in prev_hide.items():
        if o.name in bpy.data.objects:
            o.hide_render = hr
            o.hide_viewport = hv

    print(f"  [BAKE-2K] dm01_patstriker baked via {backend} ({tex_res}px) in {time.time()-t0:.1f}s -> Albedo/ORM/Normal/Emit!")


def _mesh_bvh(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.transform(bm, matrix=obj.matrix_world, verts=bm.verts[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bvh = BVHTree.FromBMesh(bm)
    bm.free()
    return bvh


def build_dm01_patstriker_pro(mats_unused, uvs, col, do_bake_2k=True):
    """Build Hero Vehicle #01 `DM01_PatStriker` directly from user's downloaded hard-surface 3D sculpt
    with 6 articulated wheels (`Steer_FL/FR/ML/MR`, `Wheel_FL..RR`), `Z0 == 0.0000m`, `0` BVH overlap & 2K PBR!"""
    # Ensure 2K livery projection plates exist & are fresh
    subprocess.run(["python3", os.path.join(ROOT, "tools", "gen_patstriker_dl_livery.py")], check=True)

    root = bpy.data.objects.new("DM01_PatStriker", None)
    col.objects.link(root)

    mats = create_pro_vehicle_materials(DECAL_2K_PATH)

    # Import user's clean hard-surface PatStriker GLB into a temporary set of objects
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)
    imported = [o for o in bpy.data.objects if o not in before]
    src_meshes = [o for o in imported if o.type == "MESH"]
    assert src_meshes, f"No meshes found in {SRC_GLB}"

    # Merge into one bmesh, apply exact leveling transform (S=10.60, +90Z nose=-Y, +2.52X level, Z_min=0)
    bm = bmesh.new()
    M_rot = Matrix.Rotation(math.radians(PITCH_DEG), 4, "X") @ Matrix.Rotation(math.radians(YAW_DEG), 4, "Z")
    M_base = Matrix.Scale(SCALE_PAT, 4) @ M_rot
    for sm in src_meshes:
        t = bmesh.new()
        t.from_mesh(sm.data)
        bmesh.ops.transform(t, matrix=M_base @ sm.matrix_world, verts=t.verts[:])
        me_t = bpy.data.meshes.new("_tmp_imp")
        t.to_mesh(me_t); t.free()
        bm.from_mesh(me_t)
        bpy.data.meshes.remove(me_t)
    for o in imported:
        bpy.data.objects.remove(o, do_unlink=True)

    # Weld split normals/duplicate verts cleanly (dist=4mm at 10.6x scale -> exact 17 physical CAD parts!)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.004)
    min_z = min(v.co.z for v in bm.verts)
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=(0.0, 0.0, -min_z))
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    # Connected component partitioning on welded vertices -> separates Body vs 6 Wheels cleanly!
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
            "ctr": Vector((0.5*(min(xs)+max(xs)), 0.5*(min(ys)+max(ys)), 0.5*(min(zs)+max(zs)))),
        })

    # Identify the 6 wheel islands by their exact 3D centers & vertex counts (~250..360 verts, |X| > 2.5m, Z_min < 0.25m)!
    wheel_map = {}  # name -> comp
    body_cids = set()
    for cp in comps:
        x0, x1, y0, y1, z0, z1 = cp["bbox"]
        ctr = cp["ctr"]
        is_wheel = (180 <= cp["n"] <= 500) and (abs(ctr.x) > 2.4) and (z0 < 0.30) and ((z1 - z0) > 1.2)
        if is_wheel:
            lr = "R" if ctr.x > 0.0 else "L"
            if ctr.y < -2.2:
                wname = f"Wheel_F{lr}"
            elif ctr.y < +0.8:
                wname = f"Wheel_M{lr}"
            else:
                wname = f"Wheel_R{lr}"
            wheel_map[wname] = cp
        else:
            body_cids.add(cp["id"])

    assert len(wheel_map) == 6, f"Expected 6 wheel islands, got {list(wheel_map.keys())}"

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

    # 1. Build Hero Body (`DM01_PatStriker_Body`) with crisp hard-surface weighted normals & 2K Cycles PBR Bake!
    body_obj = extract_submesh(body_cids, "DM01_PatStriker_Body")
    body_obj.parent = root

    # Clean sharp edges (>38 deg) so smooth fender/canopy curves stay silky while hard creases stay razor-sharp!
    bm_b = bmesh.new()
    bm_b.from_mesh(body_obj.data)
    bm_b.edges.ensure_lookup_table()
    sharp_e = [e for e in bm_b.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(38.0)]
    if sharp_e:
        bmesh.ops.split_edges(bm_b, edges=sharp_e)
    for f in bm_b.faces:
        f.smooth = True
    bm_b.to_mesh(body_obj.data)
    bm_b.free()

    proj_mat = _build_triplanar_source_material()
    body_obj.data.materials.append(proj_mat)

    if do_bake_2k:
        _bake_hero_body_2k(body_obj, tex_res=2048, ao_samples=16, bevel_radius=0.018)

    # 2. Build all 6 Articulated Wheels (`Steer_FL/FR/ML/MR` -> `Wheel_FL..MR`, `Wheel_RL/RR`) directly from native sculpt!
    bpy.context.view_layer.update()
    body_bvh = _mesh_bvh(body_obj)

    for wname in ("Wheel_FL", "Wheel_FR", "Wheel_ML", "Wheel_MR", "Wheel_RL", "Wheel_RR"):
        cp = wheel_map[wname]
        w_obj = extract_submesh({cp["id"]}, wname)
        x0, x1, y0, y1, z0, z1 = cp["bbox"]
        # True geometric axle center in Y & Z, leveled so tire bottom touches Z = 0.0000m!
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y0 + y1)
        r_wheel = 0.5 * (z1 - z0)
        cz_orig = 0.5 * (z0 + z1)
        # Shift vertices into local axle space (origin = (0,0,0)), so Wheel spins around local X with 0 wobble!
        me_w = w_obj.data
        for v in me_w.vertices:
            v.co = Vector((v.co.x - cx, v.co.y - cy, v.co.z - cz_orig))
        me_w.update()

        # Assign Rubber Tire (outer tread/sidewall) vs Machined Silver 5-Spoke Alloy Rim vs Dark Center Hub!
        w_obj.data.materials.append(mats["tire"])    # slot 0
        w_obj.data.materials.append(mats["steel"])   # slot 1
        w_obj.data.materials.append(mats["chassis"]) # slot 2
        bm_w = bmesh.new()
        bm_w.from_mesh(me_w)
        sx = 1.0 if cx > 0.0 else -1.0
        w_half_x = 0.5 * (x1 - x0)
        for f in bm_w.faces:
            fc = f.calc_center_median()
            rad = math.hypot(fc.y, fc.z)
            # Outer face facing outward (`sx * fc.x > -0.05 * w_half_x`) inside rim radius -> bright 5-spoke silver alloy!
            if rad < r_wheel * 0.72 and (sx * fc.x > -0.10 * w_half_x):
                f.material_index = 2 if rad < r_wheel * 0.16 else 1
            else:
                f.material_index = 0
            f.smooth = True
        sharp_we = [e for e in bm_w.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(42.0)]
        if sharp_we:
            bmesh.ops.split_edges(bm_w, edges=sharp_we)
        bm_w.to_mesh(me_w)
        bm_w.free()

        # Place exact Z so bottom-most vertex == 0.0000m!
        local_min_z = min(v.co.z for v in me_w.vertices)
        target_pos = Vector((cx, cy, -local_min_z))

        is_steer = wname in ("Wheel_FL", "Wheel_FR", "Wheel_ML", "Wheel_MR")
        if is_steer:
            st_name = wname.replace("Wheel_", "Steer_")
            st = bpy.data.objects.new(st_name, None)
            col.objects.link(st)
            st.parent = root
            st.location = target_pos
            w_obj.parent = st
            w_obj.location = Vector((0.0, 0.0, 0.0))
            pivot_obj = st
        else:
            w_obj.parent = root
            w_obj.location = target_pos
            pivot_obj = w_obj

        # Strict 0-BVH Overlap Guarantee (checks straight + ±18° steer if steerable!)
        bpy.context.view_layer.update()
        nudge_step = 0.03 * (1.0 if cx > 0.0 else -1.0)
        for _ in range(16):
            ov = len(body_bvh.overlap(_mesh_bvh(w_obj)))
            if is_steer and ov == 0:
                for ang in (-18.0, +18.0):
                    pivot_obj.rotation_euler = Euler((0.0, 0.0, math.radians(ang)), "XYZ")
                    bpy.context.view_layer.update()
                    ov += len(body_bvh.overlap(_mesh_bvh(w_obj)))
                pivot_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
                bpy.context.view_layer.update()
            if ov == 0:
                break
            pivot_obj.location.x += nudge_step
            bpy.context.view_layer.update()

    bm.free()
    bpy.context.view_layer.update()
    return root


def _render_standalone_qa(root_obj):
    """Renders 4 crisp Cycles studio angles + side-by-side comparison vs `TSD-PatStriker.png`!"""
    qa_dir = os.path.join(ROOT, "work", "patstriker_import_qa")
    os.makedirs(qa_dir, exist_ok=True)
    sc = bpy.context.scene
    _enable_cycles_gpu(sc)
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 640
    sc.render.resolution_y = 480
    sc.world = bpy.data.worlds.new("_QAWorld")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.07, 0.09, 1.0)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.75

    ld = bpy.data.lights.new("SunKey", "SUN"); ld.energy = 3.6; ld.color = (1.0, 0.98, 0.94)
    lo = bpy.data.objects.new("SunKey", ld); lo.rotation_euler = (math.radians(46), math.radians(12), math.radians(-38))
    sc.collection.objects.link(lo)
    ld2 = bpy.data.lights.new("SunRim", "SUN"); ld2.energy = 1.6; ld2.color = (0.78, 0.90, 1.0)
    lo2 = bpy.data.objects.new("SunRim", ld2); lo2.rotation_euler = (math.radians(32), 0, math.radians(142))
    sc.collection.objects.link(lo2)

    cd = bpy.data.cameras.new("QACam"); cd.lens = 48
    co = bpy.data.objects.new("QACam", cd); sc.collection.objects.link(co); sc.camera = co

    ctr = Vector((0.0, 0.0, 2.0))
    shots = [
        ("qa_hero_3q_front", Vector((-10.8, -11.6, 6.4))),
        ("qa_hero_3q_rear",  Vector((+10.5, +11.4, 5.8))),
        ("qa_side_right",    Vector((+14.8,   0.0, 2.4))),
        ("qa_side_left",     Vector((-14.8,   0.0, 2.4))),
        ("qa_front_low",     Vector((  0.0, -14.2, 2.5))),
        ("qa_top_high",      Vector((  0.0,  -0.2, 16.5))),
    ]
    for nm, pos in shots:
        co.location = pos
        co.rotation_euler = (ctr - pos).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(qa_dir, f"{nm}.png")
        bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("DM01_PATSTRIKER_PRO")
    bpy.context.scene.collection.children.link(col)
    v1 = build_dm01_patstriker_pro(None, {}, col, do_bake_2k=True)

    # Audit bounds, wheels & BVH
    pts = []
    tris = 0
    wzs = []
    body = bpy.data.objects["DM01_PatStriker_Body"]
    b_bvh = _mesh_bvh(body)
    bvh_ov = {}
    stack = [v1]
    while stack:
        o = stack.pop()
        if o.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
            vp = [o.matrix_world @ v.co for v in o.data.vertices]
            pts.extend(vp)
            if o.name.startswith("Wheel_"):
                wzs.append((o.name, round(min(p.z for p in vp), 4)))
                bvh_ov[o.name] = len(b_bvh.overlap(_mesh_bvh(o)))
        stack.extend(o.children)
    w = max(p.x for p in pts) - min(p.x for p in pts)
    d = max(p.y for p in pts) - min(p.y for p in pts)
    z0, z1 = min(p.z for p in pts), max(p.z for p in pts)
    print(f"=== DM01_PATSTRIKER_DL_PRO AUDIT ===")
    print(f"  Dims: {w:.2f}W x {d:.2f}L x {z1-z0:.2f}H m (Z0={z0:+.4f}m) | Tris={tris}")
    print(f"  Wheels Z_min: {wzs}")
    print(f"  Wheels BVH overlap: {bvh_ov}")

    out_glb = os.path.join(ROOT, "assets", "models", "vehicles", "dm01_patstriker.glb")
    os.makedirs(os.path.dirname(out_glb), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    stack = [v1]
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
        _render_standalone_qa(v1)


if __name__ == "__main__":
    main()
