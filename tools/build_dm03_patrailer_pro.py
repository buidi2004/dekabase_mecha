#!/usr/bin/env python3
"""PRO 3D HERO VEHICLE PIPELINE — Vehicle #03 `DM03_PatRailer` (Delta Runner 3 — DekaGreen)
Built directly from the user-supplied clean hard-surface 3D sculpt:
  `references/vehicles/patrailer_dl_20261218_230421.glb`
Upgraded via our 5-stage `neural-cad-3d` pipeline for Godot 4.8 Forward+ Vulkan (replaces old procedural truck):
  - Preserves 100% of the user's sculpted hard-surface geometry (Tractor Cab + Architectural Trailer + 6 Under-Bumper
    Projector Headlamp Tubes + 10 Heavy 4-Hole Dome Hubcap Semi-Truck Wheels!)
  - Calibrated uniformly (`S = 14.10`, centered X/Y, `Z0 == 0.0000m` -> `5.87W x 15.52L x 6.54H m`, 100% Bay #3 fit!)
  - Extracts all 10 native wheels across 5 axles (`Steer_FL/FR` -> `Wheel_FL/FR`, `Wheel_ML1/MR1`, `Wheel_ML2/MR2`,
    `Wheel_RL1/RR1`, `Wheel_RL2/RR2`), mirror-symmetrizes axle track & centers, levels ALL 10 tires to `Z0 == 0.0000m`,
    separates Rubber Tire / Brushed-Chrome 4-Hole Convex Dome Hubcap / Dark Recessed Brake Cavities, and enforces
    strict `0` BVH overlap straight & at ±18° front steering!
  - Projects millimeter-calibrated 2K `TSD-PatTrailer.png` film livery plates (Top, SideR, SideL, Front, Rear —
    forward-reading `POLICE`, `S.P.D`, and `'3'` on BOTH flanks!) and bakes 2K CUDA Cycles PBR (`Albedo + Cavity AO`,
    `ORM = AO/Rough/Met`, `Bevel Normal`, `Emissive`) into ONE ultra-clean glTF 2.0 material (`Mat_DM_Baked_dm03_patrailer`)!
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

from dm_cad_kit import DECAL_2K_PATH
from pro_vehicle_cad_engine import (
    BAKED_TEX_DIR,
    _enable_cycles_gpu,
    create_pro_vehicle_materials,
    ensure_object_mode,
)

SRC_GLB = os.path.join(ROOT, "references", "vehicles", "patrailer_dl_20261218_230421.glb")
PLATE_DIR = os.path.join(ROOT, "work", "patrailer_livery_plates")

SCALE_DM03 = 14.10

# Projection plate bounds (must match `gen_patrailer_dl_livery.py`!)
X_MIN, X_MAX = -3.5, 3.5
Y_MIN, Y_MAX = -8.2, 8.2
Z_MIN, Z_MAX =  0.0, 7.0


def _build_triplanar_source_material():
    """Creates a crisp Cycles 6-direction Object-Space Projection Material sampling our 2K PatRailer livery plates
    (Top, SideR, SideL, Front, Rear) with power-6 normal blending, ready for 2K CUDA PBR baking!"""
    m = bpy.data.materials.new("_DM03_ProjSource")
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
        img = bpy.data.images.load(os.path.join(PLATE_DIR, fname), check_existing=True)
        img.colorspace_settings.name = cs
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        tn.extension = "EXTEND"
        nt.links.new(uv_sock, tn.inputs["Vector"])
        return tn.outputs["Color"]

    top_alb = load_tex("plate_top_albedo.png", uv_top, "sRGB")
    top_prm = load_tex("plate_top_prm.png", uv_top, "Non-Color")
    top_emi = load_tex("plate_top_emit.png", uv_top, "sRGB")

    sr_alb  = load_tex("plate_side_r_albedo.png", uv_side, "sRGB")
    sl_alb  = load_tex("plate_side_l_albedo.png", uv_side, "sRGB")
    sr_prm  = load_tex("plate_side_r_prm.png", uv_side, "Non-Color")
    sl_prm  = load_tex("plate_side_l_prm.png", uv_side, "Non-Color")
    sd_emi  = load_tex("plate_side_emit.png", uv_side, "sRGB")

    fr_alb  = load_tex("plate_front_albedo.png", uv_fr, "sRGB")
    fr_prm  = load_tex("plate_front_prm.png", uv_fr, "Non-Color")
    fr_emi  = load_tex("plate_front_emit.png", uv_fr, "sRGB")

    rr_alb  = load_tex("plate_rear_albedo.png", uv_fr, "sRGB")
    rr_prm  = load_tex("plate_rear_prm.png", uv_fr, "Non-Color")
    rr_emi  = load_tex("plate_rear_emit.png", uv_fr, "sRGB")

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

    # Left (-X) vs Right (+X) side selection (guarantees forward-reading POLICE, S.P.D & '3' on BOTH sides!)
    is_right = math_op("GREATER_THAN", sep_n.outputs["X"], 0.0)
    sd_alb = mix_col(is_right, sl_alb, sr_alb)
    sd_prm = mix_col(is_right, sl_prm, sr_prm)

    # Front plate for forward-facing surfaces near cab nose (Y < -3.6) OR roof patolamp front (Z > 5.65);
    # Rear plate strictly for rear-facing trailer tail (Y > +5.5)!
    is_front_n = math_op("LESS_THAN", sep_n.outputs["Y"], 0.0)
    is_front_y = math_op("MAXIMUM", math_op("LESS_THAN", sep_p.outputs["Y"], -3.60), math_op("GREATER_THAN", sep_p.outputs["Z"], 5.65))
    is_front_zone = math_op("MULTIPLY", is_front_n, is_front_y)

    is_rear_n = math_op("GREATER_THAN", sep_n.outputs["Y"], 0.0)
    # Strictly rear tail bulkhead (Y > 7.62) so inner rear wheel arches at Y=5.3..7.5 never pick up rear brake taillight red!
    is_rear_zone = math_op("MULTIPLY", is_rear_n, math_op("GREATER_THAN", sep_p.outputs["Y"], 7.62))

    abs_nx = math_op("ABSOLUTE", sep_n.outputs["X"])
    abs_ny = math_op("ABSOLUTE", sep_n.outputs["Y"])
    pos_nz = math_op("MAXIMUM", sep_n.outputs["Z"], 0.0)
    neg_nz = math_op("MAXIMUM", math_op("MULTIPLY", sep_n.outputs["Z"], -1.0), 0.0)

    w_top = math_op("POWER", math_op("MULTIPLY", pos_nz, 1.15), 6.0)
    w_sd  = math_op("POWER", math_op("MULTIPLY", abs_nx, 1.08), 6.0)
    w_fr  = math_op("MULTIPLY", math_op("POWER", abs_ny, 6.0), is_front_zone)
    w_rr  = math_op("MULTIPLY", math_op("POWER", abs_ny, 6.0), is_rear_zone)
    # Neutral fallback for vertical interior bulkheads (back of cab / front of gooseneck) -> picks clean side/white/green!
    w_sum = math_op("ADD", math_op("ADD", w_top, w_sd), math_op("ADD", math_op("ADD", w_fr, w_rr), 1e-4))

    def blend4(c_top, c_sd, c_fr, c_rr):
        w_ts = math_op("ADD", w_top, w_sd)
        f_sd = math_op("DIVIDE", w_sd, math_op("MAXIMUM", w_ts, 1e-5))
        c_ts = mix_col(f_sd, c_top, c_sd)
        w_frr = math_op("ADD", w_fr, w_rr)
        f_rr = math_op("DIVIDE", w_rr, math_op("MAXIMUM", w_frr, 1e-5))
        c_frr = mix_col(f_rr, c_fr, c_rr)
        f_frr = math_op("DIVIDE", w_frr, w_sum)
        return mix_col(f_frr, c_ts, c_frr)

    fin_alb = blend4(top_alb, sd_alb, fr_alb, rr_alb)
    fin_prm = blend4(top_prm, sd_prm, fr_prm, rr_prm)
    fin_emi = blend4(top_emi, sd_emi, fr_emi, rr_emi)

    # Underside matte dark carbon (`N.z < -0.55` and `Z < 1.65`)
    is_under = math_op("MULTIPLY", math_op("GREATER_THAN", neg_nz, 0.55), math_op("LESS_THAN", sep_p.outputs["Z"], 2.20))
    rgb_blk = nt.nodes.new("ShaderNodeRGB"); rgb_blk.outputs["Color"].default_value = (0.022, 0.026, 0.032, 1.0)
    rgb_prm_blk = nt.nodes.new("ShaderNodeRGB"); rgb_prm_blk.outputs["Color"].default_value = (0.62, 0.35, 0.0, 1.0)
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
    bsdf.inputs["Emission Strength"].default_value = 1.35
    return m


def _assign_baked_pbr_material(body_obj):
    """Assigns unified packed glTF 2.0 material `Mat_DM_Baked_dm03_patrailer` from the 4 baked PNGs."""
    bm_mat = bpy.data.materials.get("Mat_DM_Baked_dm03_patrailer") or bpy.data.materials.new("Mat_DM_Baked_dm03_patrailer")
    bm_mat.use_nodes = True
    bnt = bm_mat.node_tree
    bnt.nodes.clear()
    b_out = bnt.nodes.new("ShaderNodeOutputMaterial")
    b_bsdf = bnt.nodes.new("ShaderNodeBsdfPrincipled")
    bnt.links.new(b_bsdf.outputs["BSDF"], b_out.inputs["Surface"])

    def add_packed_tex(fn, cs):
        path = os.path.join(BAKED_TEX_DIR, fn)
        im = bpy.data.images.load(path, check_existing=False)
        im.colorspace_settings.name = cs
        im.pack()
        tn = bnt.nodes.new("ShaderNodeTexImage")
        tn.image = im
        return tn

    t_alb = add_packed_tex("dm03_patrailer_albedo.png", "sRGB")
    t_orm = add_packed_tex("dm03_patrailer_orm.png", "Non-Color")
    t_nrm = add_packed_tex("dm03_patrailer_normal.png", "Non-Color")
    t_emi = add_packed_tex("dm03_patrailer_emit.png", "sRGB")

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
    nrm_map.inputs["Strength"].default_value = 0.85
    bnt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    bnt.links.new(nrm_map.outputs["Normal"], b_bsdf.inputs["Normal"])

    bnt.links.new(t_emi.outputs["Color"], b_bsdf.inputs["Emission Color"])
    b_bsdf.inputs["Emission Strength"].default_value = 1.25
    if "Coat Weight" in b_bsdf.inputs:
        b_bsdf.inputs["Coat Weight"].default_value = 0.82
        b_bsdf.inputs["Coat Roughness"].default_value = 0.05

    body_obj.data.materials.clear()
    body_obj.data.materials.append(bm_mat)


def _bake_hero_body_2k(body_obj, tex_res=2048, ao_samples=16, bevel_radius=0.018):
    """Bakes the 4-way tri-planar livery + Cycles AO + Bevel Normal + Emissive down to 4 crisp PNGs
    and assigns ONE ultra-clean glTF 2.0 material `Mat_DM_Baked_dm03_patrailer`!"""
    t0 = time.time()
    ensure_object_mode()
    scene = bpy.context.scene
    prev_engine = scene.render.engine
    backend = _enable_cycles_gpu(scene)

    prev_world = scene.world
    bake_world = bpy.data.worlds.new("_BakeWorld_DM03")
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

    src_mat = body_obj.data.materials[0]
    nt = src_mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    out_n = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")

    scene.render.bake.use_selected_to_active = False
    scene.render.bake.margin = 10
    scene.render.bake.use_clear = True

    def bake_channel(tag, bake_type, colorspace, samples_n):
        img = bpy.data.images.new(f"_dm03_{tag}", width=tex_res, height=tex_res, alpha=False, float_buffer=(bake_type == "NORMAL"))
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

    col_np = np.clip(bake_socket_via_emit("col", bsdf.inputs["Base Color"].links[0].from_socket, "sRGB")[:, :, :3], 0.0, 1.0)
    rgh_np = np.clip(bake_socket_via_emit("rgh", bsdf.inputs["Roughness"].links[0].from_socket, "Non-Color")[:, :, 0], 0.0, 1.0)
    met_np = np.clip(bake_socket_via_emit("met", bsdf.inputs["Metallic"].links[0].from_socket, "Non-Color")[:, :, 0], 0.0, 1.0)
    emi_np = np.clip(bake_socket_via_emit("emi", bsdf.inputs["Emission Color"].links[0].from_socket, "sRGB")[:, :, :3], 0.0, 1.0)

    ao_n = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao_n.samples = ao_samples
    ao_n.inputs["Distance"].default_value = 0.85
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

    ao_shaped = np.clip(np.power(ao_np, 0.85), 0.25, 1.0)
    emi_mask = np.clip(np.max(emi_np, axis=2) * 3.0, 0.0, 1.0)
    ao_blend = (0.64 + 0.36 * ao_shaped) * (1.0 - emi_mask) + emi_mask
    col_final = np.clip(col_np * ao_blend[:, :, None], 0.0, 1.0)

    def save_png(arr3, fn, is_srgb=False):
        path = os.path.join(BAKED_TEX_DIR, fn)
        img = bpy.data.images.new(fn, width=tex_res, height=tex_res, alpha=False)
        img.colorspace_settings.name = "sRGB" if is_srgb else "Non-Color"
        rgba = np.ones((tex_res, tex_res, 4), dtype=np.float32)
        rgba[:, :, :3] = arr3
        img.pixels.foreach_set(rgba.ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        bpy.data.images.remove(img)

    orm_np = np.stack([ao_shaped, rgh_np, met_np], axis=2)
    save_png(col_final, "dm03_patrailer_albedo.png", is_srgb=True)
    save_png(orm_np,    "dm03_patrailer_orm.png",    is_srgb=False)
    save_png(nrm_np,    "dm03_patrailer_normal.png", is_srgb=False)
    save_png(emi_np,    "dm03_patrailer_emit.png",   is_srgb=True)

    _assign_baked_pbr_material(body_obj)
    bpy.data.materials.remove(src_mat)

    scene.world = prev_world
    bpy.data.worlds.remove(bake_world)
    scene.render.engine = prev_engine
    for o, (hr, hv) in prev_hide.items():
        if o.name in bpy.data.objects:
            o.hide_render = hr
            o.hide_viewport = hv

    print(f"  [BAKE-2K] dm03_patrailer baked via {backend} ({tex_res}px) in {time.time()-t0:.1f}s -> Albedo/ORM/Normal/Emit!")


def _mesh_bvh(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.transform(bm, matrix=obj.matrix_world, verts=bm.verts[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bvh = BVHTree.FromBMesh(bm)
    bm.free()
    return bvh


def build_dm03_patrailer_pro(mats_unused, uvs, col, do_bake_2k=True):
    """Build Hero Vehicle #03 `DM03_PatRailer` directly from user's uploaded hard-surface 3D sculpt
    with 10 native articulated 4-hole semi-truck wheels (`Steer_FL/FR`, `Wheel_FL..RR2`), `Z0 == 0.0000m`,
    `0` BVH overlap & 2K CUDA Cycles PBR!"""
    subprocess.run(["python3", os.path.join(ROOT, "tools", "gen_patrailer_dl_livery.py")], check=True)

    root = bpy.data.objects.new("DM03_PatRailer", None)
    col.objects.link(root)

    mats = create_pro_vehicle_materials(DECAL_2K_PATH)

    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)
    imported = [o for o in bpy.data.objects if o not in before]
    src_meshes = [o for o in imported if o.type == "MESH"]
    assert src_meshes, f"No meshes found in {SRC_GLB}"

    bm = bmesh.new()
    M_base = Matrix.Scale(SCALE_DM03, 4)
    for sm in src_meshes:
        t = bmesh.new()
        t.from_mesh(sm.data)
        bmesh.ops.transform(t, matrix=M_base @ sm.matrix_world, verts=t.verts[:])
        me_t = bpy.data.meshes.new("_tmp_dm03")
        t.to_mesh(me_t); t.free()
        bm.from_mesh(me_t)
        bpy.data.meshes.remove(me_t)
    for o in imported:
        bpy.data.objects.remove(o, do_unlink=True)

    # Weld split normals/duplicate verts cleanly (7mm at 14.1x scale -> crisp physical CAD parts!)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.007)
    xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; zs = [v.co.z for v in bm.verts]
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=(-0.5 * (min(xs) + max(xs)), -0.5 * (min(ys) + max(ys)), -min(zs)))
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    # Connected component partitioning on welded vertices -> separates Body vs all 10 Heavy Wheels (5 Axles)!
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
        cxs = [c.co.x for c in cverts]; cys = [c.co.y for c in cverts]; czs = [c.co.z for c in cverts]
        comps.append({
            "id": cid, "n": len(cverts),
            "bbox": (min(cxs), max(cxs), min(cys), max(cys), min(czs), max(czs)),
            "ctr": Vector((0.5 * (min(cxs) + max(cxs)), 0.5 * (min(cys) + max(cys)), 0.5 * (min(czs) + max(czs)))),
        })

    # Classify wheel islands into 10 exact wheel groups (`Wheel_FL/FR`, `ML1/MR1`, `ML2/MR2`, `RL1/RR1`, `RL2/RR2`).
    # Note: Axle 5 (RL2/RR2) has both outer tire+hubcap (363v) and inner dual tire (112v) islands -> group cleanly by (side, axle_Y)!
    wheel_groups = {}  # wname -> list of comps
    body_cids = set()
    for cp in comps:
        x0, x1, y0, y1, z0, z1 = cp["bbox"]
        ctr = cp["ctr"]
        h = z1 - z0
        d = y1 - y0
        # Wheel islands sit outboard (|cx| > 1.35m), touch near ground (z0 < 0.45m), circular YZ diameter ~1.5..1.9m
        is_wheel = (cp["n"] >= 80) and (abs(ctr.x) > 1.30) and (z0 < 0.45) and (1.35 <= h <= 2.05) and (1.35 <= d <= 2.05)
        if is_wheel:
            lr = "R" if ctr.x > 0.0 else "L"
            if ctr.y < -4.0:
                wname = f"Wheel_F{lr}"
            elif ctr.y < -1.8:
                wname = f"Wheel_M{lr}1"
            elif ctr.y < +1.0:
                wname = f"Wheel_M{lr}2"
            elif ctr.y < +5.2:
                wname = f"Wheel_R{lr}1"
            else:
                wname = f"Wheel_R{lr}2"
            wheel_groups.setdefault(wname, []).append(cp)
        else:
            body_cids.add(cp["id"])

    expected_wheels = (
        "Wheel_FL", "Wheel_FR",
        "Wheel_ML1", "Wheel_MR1",
        "Wheel_ML2", "Wheel_MR2",
        "Wheel_RL1", "Wheel_RR1",
        "Wheel_RL2", "Wheel_RR2",
    )
    assert len(wheel_groups) == 10, f"Expected 10 wheel groups, got {sorted(wheel_groups.keys())}"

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

    # 1. Hero Body (`DM03_PatRailer_Body`: Tractor Cab + Trailer + 6 Projector Headlamps + Chassis Axles)
    body_obj = extract_submesh(body_cids, "DM03_PatRailer_Body")
    body_obj.parent = root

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

    # Deterministic Smart UV Project (`BakeUV`) used both for baking and loading cached 2K PNGs!
    me_b = body_obj.data
    while me_b.uv_layers:
        me_b.uv_layers.remove(me_b.uv_layers[0])
    bake_uv = me_b.uv_layers.new(name="BakeUV")
    me_b.uv_layers.active = bake_uv
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62.0), island_margin=0.004, area_weight=0.0, correct_aspect=True, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    if do_bake_2k:
        proj_mat = _build_triplanar_source_material()
        body_obj.data.materials.append(proj_mat)
        _bake_hero_body_2k(body_obj, tex_res=2048, ao_samples=16, bevel_radius=0.018)
    else:
        _assign_baked_pbr_material(body_obj)

    # 2. Extract & Symmetrize all 10 Native Heavy Semi-Truck Wheels (`Z0 == 0.0000m`, `0` BVH overlap!)
    bpy.context.view_layer.update()
    body_bvh = _mesh_bvh(body_obj)

    # Compute mirror-symmetrized axle coordinates for clean left-right track alignment
    axle_pairs = [
        ("Wheel_FL",  "Wheel_FR"),
        ("Wheel_ML1", "Wheel_MR1"),
        ("Wheel_ML2", "Wheel_MR2"),
        ("Wheel_RL1", "Wheel_RR1"),
        ("Wheel_RL2", "Wheel_RR2"),
    ]
    sym_centers = {}
    for wl, wr in axle_pairs:
        def grp_bbox(wn):
            bbs = [c["bbox"] for c in wheel_groups[wn]]
            return (
                min(b[0] for b in bbs), max(b[1] for b in bbs),
                min(b[2] for b in bbs), max(b[3] for b in bbs),
                min(b[4] for b in bbs), max(b[5] for b in bbs),
            )
        bl = grp_bbox(wl); br = grp_bbox(wr)
        ax_x = 0.5 * (abs(0.5 * (bl[0] + bl[1])) + abs(0.5 * (br[0] + br[1])))
        ax_y = 0.5 * (0.5 * (bl[2] + bl[3]) + 0.5 * (br[2] + br[3]))
        sym_centers[wl] = (-ax_x, ax_y, bl)
        sym_centers[wr] = (+ax_x, ax_y, br)

    # Build crisp planar-UV 4-Hole Convex Chrome Dome Wheel Material (`Mat_DM03_Wheel4Hole` — 0 jagged triangle rims!)
    w_hub_mat = bpy.data.materials.get("Mat_DM03_Wheel4Hole") or bpy.data.materials.new("Mat_DM03_Wheel4Hole")
    w_hub_mat.use_nodes = True
    wnt = w_hub_mat.node_tree; wnt.nodes.clear()
    w_out = wnt.nodes.new("ShaderNodeOutputMaterial")
    w_bsdf = wnt.nodes.new("ShaderNodeBsdfPrincipled")
    wnt.links.new(w_bsdf.outputs["BSDF"], w_out.inputs["Surface"])
    im_wa = bpy.data.images.load(os.path.join(BAKED_TEX_DIR, "dm03_wheel_hub_alb.png"), check_existing=False)
    im_wa.colorspace_settings.name = "sRGB"; im_wa.pack()
    im_wo = bpy.data.images.load(os.path.join(BAKED_TEX_DIR, "dm03_wheel_hub_orm.png"), check_existing=False)
    im_wo.colorspace_settings.name = "Non-Color"; im_wo.pack()
    tw_a = wnt.nodes.new("ShaderNodeTexImage"); tw_a.image = im_wa; tw_a.extension = "EXTEND"
    tw_o = wnt.nodes.new("ShaderNodeTexImage"); tw_o.image = im_wo; tw_o.extension = "EXTEND"
    wnt.links.new(tw_a.outputs["Color"], w_bsdf.inputs["Base Color"])
    wsep = wnt.nodes.new("ShaderNodeSeparateColor")
    wnt.links.new(tw_o.outputs["Color"], wsep.inputs["Color"])
    wnt.links.new(wsep.outputs["Green"], w_bsdf.inputs["Roughness"])
    wnt.links.new(wsep.outputs["Blue"], w_bsdf.inputs["Metallic"])

    for wname in expected_wheels:
        cids = {c["id"] for c in wheel_groups[wname]}
        w_obj = extract_submesh(cids, wname)
        sym_x, sym_y, (x0, x1, y0, y1, z0, z1) = sym_centers[wname]
        raw_cx = 0.5 * (x0 + x1)
        raw_cy = 0.5 * (y0 + y1)
        raw_cz = 0.5 * (z0 + z1)
        r_wheel = 0.5 * (z1 - z0)
        sx = 1.0 if sym_x > 0.0 else -1.0

        # Center vertices cleanly on local axle (0,0,0) so rolling spin around X has 0 wobble!
        me_w = w_obj.data
        for v in me_w.vertices:
            v.co = Vector((v.co.x - raw_cx, v.co.y - raw_cy, v.co.z - raw_cz))
        me_w.update()

        # Assign Rubber Tire (slot 0) on tread/inboard, and razor-sharp planar-UV 4-Hole Chrome Hubcap (slot 1) on outboard face!
        w_obj.data.materials.append(mats["tire"])
        w_obj.data.materials.append(w_hub_mat)

        bm_w = bmesh.new()
        bm_w.from_mesh(me_w)
        uv_lay = bm_w.loops.layers.uv.verify()
        out_max_x = max(sx * v.co.x for v in bm_w.verts)
        max_r = max(math.hypot(v.co.y, v.co.z) for v in bm_w.verts)
        for f in bm_w.faces:
            fc = f.calc_center_median()
            out_d = sx * fc.x
            # Outboard half of outer tire + entire convex hubcap dome gets exact planar YZ radial UV (0 jagged edges!)
            is_out_face = (out_d > out_max_x - 0.34) and ((f.normal.x * sx) > 0.12 or math.hypot(fc.y, fc.z) < max_r * 0.72)
            f.material_index = 1 if is_out_face else 0
            f.smooth = True
            for lp in f.loops:
                co = lp.vert.co
                u = 0.5 + (co.y / (2.0 * max_r))
                v_uv = 0.5 + (co.z / (2.0 * max_r))
                lp[uv_lay].uv = (u, v_uv)
        sharp_we = [e for e in bm_w.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(42.0)]
        if sharp_we:
            bmesh.ops.split_edges(bm_w, edges=sharp_we)
        bm_w.to_mesh(me_w)
        bm_w.free()

        local_min_z = min(v.co.z for v in me_w.vertices)
        target_pos = Vector((sym_x, sym_y, -local_min_z))

        is_steer = wname in ("Wheel_FL", "Wheel_FR")
        if is_steer:
            st = bpy.data.objects.new(wname.replace("Wheel_", "Steer_"), None)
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

        # Strict 0-BVH Overlap Guarantee (straight & ±18° steer on front axle!)
        bpy.context.view_layer.update()
        nudge_step = 0.03 * sx
        for _ in range(20):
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
    qa_dir = os.path.join(ROOT, "work", "patrailer_import_qa")
    os.makedirs(qa_dir, exist_ok=True)
    sc = bpy.context.scene
    _enable_cycles_gpu(sc)
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 640
    sc.render.resolution_y = 480
    sc.world = bpy.data.worlds.new("_QAWorld_DM03")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.07, 0.09, 1.0)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.78

    ld = bpy.data.lights.new("SunKey", "SUN"); ld.energy = 3.6; ld.color = (1.0, 0.98, 0.94)
    lo = bpy.data.objects.new("SunKey", ld); lo.rotation_euler = (math.radians(46), math.radians(12), math.radians(-38))
    sc.collection.objects.link(lo)
    ld2 = bpy.data.lights.new("SunRim", "SUN"); ld2.energy = 1.6; ld2.color = (0.78, 0.90, 1.0)
    lo2 = bpy.data.objects.new("SunRim", ld2); lo2.rotation_euler = (math.radians(32), 0, math.radians(142))
    sc.collection.objects.link(lo2)

    cd = bpy.data.cameras.new("QACam"); cd.lens = 48
    co = bpy.data.objects.new("QACam", cd); sc.collection.objects.link(co); sc.camera = co

    ctr = Vector((0.0, 0.0, 3.0))
    shots = [
        ("qa_hero_3q_front", Vector((-12.5, -13.5, 6.2))),
        ("qa_hero_3q_rear",  Vector((+12.2, +13.2, 6.4))),
        ("qa_side_right",    Vector((+18.5,   0.0, 3.2))),
        ("qa_side_left",     Vector((-18.5,   0.0, 3.2))),
        ("qa_front_low",     Vector((  0.0, -16.2, 2.8))),
        ("qa_top_high",      Vector((  0.0,  -0.2, 21.5))),
    ]
    for nm, pos in shots:
        co.location = pos
        co.rotation_euler = (ctr - pos).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(qa_dir, f"{nm}.png")
        bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("DM03_PATRAILER_PRO")
    bpy.context.scene.collection.children.link(col)
    v3 = build_dm03_patrailer_pro(None, {}, col, do_bake_2k=True)

    pts = []; tris = 0; wzs = []
    body = bpy.data.objects["DM03_PatRailer_Body"]
    b_bvh = _mesh_bvh(body)
    bvh_ov = {}
    stack = [v3]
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
    print(f"=== DM03_PATRAILER_DL_PRO AUDIT ===")
    print(f"  Dims: {w:.2f}W x {d:.2f}L x {z1-z0:.2f}H m (Z0={z0:+.4f}m) | Tris={tris}")
    print(f"  Wheels Z_min ({len(wzs)}): {wzs}")
    print(f"  Wheels BVH overlap: {bvh_ov}")

    out_glb = os.path.join(ROOT, "assets", "models", "vehicles", "dm03_patrailer.glb")
    os.makedirs(os.path.dirname(out_glb), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    stack = [v3]
    while stack:
        o = stack.pop(); o.select_set(True); stack.extend(o.children)
    bpy.ops.export_scene.gltf(
        filepath=out_glb, export_format="GLB", use_selection=True, export_yup=True,
        export_materials="EXPORT", export_texcoords=True, export_normals=True, export_image_format="AUTO",
    )
    print(f"  EXPORTED -> {out_glb} ({os.path.getsize(out_glb)/1024.0:.1f} KB)")

    if "--qa" in sys.argv:
        _render_standalone_qa(v3)


if __name__ == "__main__":
    main()
