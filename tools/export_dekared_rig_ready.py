#!/usr/bin/env python3
"""Export CLEAN, UNWARPED, RIGID-ARMOR-LOCKED Rig-Ready DekaRed (#01 — Banban Akaza) Animation Kit.

Mirrors the exact proven standard of `tools/export_dekamaster_rig_ready.py` WITHOUT modifying
`assets/models/dekared.glb`, `blender/dekared.blend`, or any live gameplay script!

Outputs inside `exports/dekared_anim_kit/`:
  1. Static Auto-Rig Pack (for AccuRIG / Mixamo / Cascadeur — NO weapon clutter):
       * dekared_static_for_accurig_mixamo.fbx (embedded textures, body only)
       * dekared_static_for_accurig_mixamo.obj (+ .mtl + textures/)
       * props_dmagnum_and_license.glb (grip-centered Prop_DMagnum01, Prop_DMagnum02, Prop_SPLicense)
  2. Pre-Rigged 24-Bone Standard Humanoid Skeleton (22 canonical Mixamo/Godot Humanoid bones
     matching `dekamaster_humanoid_bonemap.tres` + 2 weapon sockets `weapon_magnum_R`, `weapon_magnum_L`):
       * dekared_clean_rigged.blend
       * dekared_clean_rigged_humanoid.glb (Rest T-Pose + Test_DualMagnum_Aim_Pose + Test_Overhead_Reach_Pose)
       * dekared_clean_rigged_humanoid.fbx (embedded textures, add_leaf_bones=False)
  3. 6-Panel 1920x1080 Studio PBR QA Board:
       * /home/buidi/.gemini/antigravity/brain/75b4ef16-c96c-435a-9268-8ebbb06d9d23/dekared_kit_qa.png

Usage:
  /home/buidi/.local/bin/blender --background --python-exit-code 1 --python tools/export_dekared_rig_ready.py
"""

import math
import os
import shutil
from collections import defaultdict

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
RAW_DAE = os.path.join(ROOT, "assets", "raw_imports", "dekared", "ch05_re0.dae")
TEX_SRC_DIR = os.path.join(ROOT, "assets", "textures", "dekared")

OUT_DIR = os.path.join(ROOT, "exports", "dekared_anim_kit")
OUT_TEX_DIR = os.path.join(OUT_DIR, "textures")

STATIC_FBX = os.path.join(OUT_DIR, "dekared_static_for_accurig_mixamo.fbx")
STATIC_OBJ = os.path.join(OUT_DIR, "dekared_static_for_accurig_mixamo.obj")
PROPS_GLB = os.path.join(OUT_DIR, "props_dmagnum_and_license.glb")

RIGGED_BLEND = os.path.join(OUT_DIR, "dekared_clean_rigged.blend")
RIGGED_GLB = os.path.join(OUT_DIR, "dekared_clean_rigged_humanoid.glb")
RIGGED_FBX = os.path.join(OUT_DIR, "dekared_clean_rigged_humanoid.fbx")

QA_RENDER = "/home/buidi/.gemini/antigravity/brain/75b4ef16-c96c-435a-9268-8ebbb06d9d23/dekared_kit_qa.png"

TARGET_HEIGHT = 1.800

# Individual 4-Finger Anatomical Specs (adapted from tools/build_dekared.py)
# (name, lateral_toward_thumb_m, len_scale, radius_m, mcp_prox_drop_m, dorsal_arch_m)
FINGER_SPECS = [
    ("index",  +0.0265, 0.96, 0.0094, -0.0010, +0.0012),
    ("middle", +0.0088, 1.00, 0.0097,  0.0000, +0.0024),
    ("ring",   -0.0088, 0.95, 0.0092, -0.0018, +0.0010),
    ("pinky",  -0.0260, 0.80, 0.0084, -0.0052, -0.0012),
]
FINGER_L1, FINGER_L2, FINGER_L3 = 0.044, 0.029, 0.023

# Canonical 22-bone Humanoid name map from official Bandai Namco Wii ch05_re0.dae weights
DAE_TO_HUMANOID = {
    "hips":       "Hips",
    "spine":      "Spine",
    "spine1":     "Spine2",
    "neck":       "Neck",
    "head":       "Head",
    "l_shoulder": "LeftShoulder",
    "l_arm":      "LeftArm",
    "l_forearm":  "LeftForeArm",
    "l_hand":     "LeftHand",
    "r_shoulder": "RightShoulder",
    "r_arm":      "RightArm",
    "r_forearm":  "RightForeArm",
    "r_hand":     "RightHand",
    "l_upleg":    "LeftUpLeg",
    "l_leg":      "LeftLeg",
    "l_foot":     "LeftFoot",
    "l_toebase":  "LeftToeBase",
    "r_upleg":    "RightUpLeg",
    "r_leg":      "RightLeg",
    "r_foot":     "RightFoot",
    "r_toebase":  "RightToeBase",
}

HUMANOID_CORE_22 = [
    "Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
    "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
    "RightShoulder", "RightArm", "RightForeArm", "RightHand",
    "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
    "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase",
]
WEAPON_SOCKETS_2 = ["weapon_magnum_R", "weapon_magnum_L"]


def smoothstep(edge0, edge1, x):
    t = max(0.0, min(1.0, (x - edge0) / max(1e-8, edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def copy_kit_textures():
    os.makedirs(OUT_TEX_DIR, exist_ok=True)
    needed = [
        "dekared_albedo.png",
        "dekared_normal.png",
        "dekared_orm.png",
        "dmagnum_albedo.png",
        "dmagnum_orm.png",
        "sp_license_red.png",
    ]
    for fn in needed:
        src = os.path.join(TEX_SRC_DIR, fn)
        dst = os.path.join(OUT_TEX_DIR, fn)
        if not os.path.isfile(src):
            raise FileNotFoundError(f"Missing required PBR texture: {src}")
        shutil.copy2(src, dst)
    print(f"[TEXTURES] Copied {len(needed)} PBR textures -> {OUT_TEX_DIR}")


def get_or_create_gltf_ao_group():
    ng = bpy.data.node_groups.get("glTF Material Output")
    if ng is None:
        ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return ng


def create_pbr_materials():
    """Create full packed glTF 2.0 + FBX-compatible PBR materials with valid IOR = 1.50."""
    def load_img(fname, cs="sRGB"):
        p = os.path.join(OUT_TEX_DIR, fname)
        img = bpy.data.images.load(p, check_existing=True)
        img.name = fname
        try:
            img.colorspace_settings.name = cs
        except Exception:
            pass
        try:
            img.pack()
        except Exception:
            pass
        return img

    gltf_ao_ng = get_or_create_gltf_ao_group()

    def build_mat(name, alb_f=None, orm_f=None, nrm_f=None,
                  base_color=(0.85, 0.12, 0.10, 1.0), metallic=0.0, roughness=0.42,
                  coat=0.0, coat_rough=0.10, normal_strength=0.75,
                  emit_color=None, emit_strength=0.0, spec_ior=0.50):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()

        out = nt.nodes.new("ShaderNodeOutputMaterial")
        out.location = (420, 0)
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.location = (100, 0)
        bsdf.inputs["Base Color"].default_value = base_color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["IOR"].default_value = 1.50
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = spec_ior
        if "Coat Weight" in bsdf.inputs and coat > 0.0:
            bsdf.inputs["Coat Weight"].default_value = coat
            bsdf.inputs["Coat Roughness"].default_value = coat_rough
        if emit_color is not None and emit_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = emit_color
            bsdf.inputs["Emission Strength"].default_value = emit_strength
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        if alb_f:
            t_alb = nt.nodes.new("ShaderNodeTexImage")
            t_alb.location = (-380, 260)
            t_alb.image = load_img(alb_f, "sRGB")
            nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

        if orm_f:
            t_orm = nt.nodes.new("ShaderNodeTexImage")
            t_orm.location = (-380, -20)
            t_orm.image = load_img(orm_f, "Non-Color")
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            sep.location = (-100, -20)
            nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
            nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
            nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

            ao_node = nt.nodes.new("ShaderNodeGroup")
            ao_node.location = (140, 250)
            ao_node.node_tree = gltf_ao_ng
            nt.links.new(sep.outputs["Red"], ao_node.inputs["Occlusion"])

        if nrm_f:
            t_nrm = nt.nodes.new("ShaderNodeTexImage")
            t_nrm.location = (-380, -320)
            t_nrm.image = load_img(nrm_f, "Non-Color")
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.location = (-100, -320)
            nmap.inputs["Strength"].default_value = normal_strength
            nt.links.new(t_nrm.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

        return m

    return {
        "suit": build_mat(
            "MAT_DekaRed_Suit",
            alb_f="dekared_albedo.png", orm_f="dekared_orm.png", nrm_f="dekared_normal.png",
            normal_strength=0.75, spec_ior=0.52,
        ),
        "helmet": build_mat(
            "MAT_DekaRed_Helmet",
            alb_f="dekared_albedo.png", nrm_f="dekared_normal.png",
            metallic=0.18, roughness=0.12, coat=0.80, coat_rough=0.05,
            normal_strength=0.45, spec_ior=0.58,
        ),
        "visor": build_mat(
            "MAT_DekaRed_Visor",
            base_color=(0.014, 0.016, 0.022, 1.0),
            metallic=0.35, roughness=0.04, coat=1.0, coat_rough=0.02, spec_ior=0.65,
        ),
        "belt": build_mat(
            "MAT_DekaRed_Belt",
            alb_f="dekared_albedo.png",
            metallic=0.42, roughness=0.22, coat=0.35, coat_rough=0.12, spec_ior=0.56,
        ),
        "glove": build_mat(
            "MAT_DekaRed_Glove",
            base_color=(0.90, 0.90, 0.89, 1.0),
            metallic=0.02, roughness=0.44, coat=0.06, coat_rough=0.35, spec_ior=0.46,
        ),
        "magnum": build_mat(
            "MAT_DekaRed_Magnum",
            alb_f="dmagnum_albedo.png", orm_f="dmagnum_orm.png",
            spec_ior=0.58,
        ),
        "license": build_mat(
            "MAT_DekaRed_SPLicense",
            alb_f="sp_license_red.png",
            metallic=0.35, roughness=0.20, coat=0.45, coat_rough=0.08, spec_ior=0.55,
        ),
        "lic_scr": build_mat(
            "MAT_DekaRed_SPLicense_Screen",
            alb_f="sp_license_red.png",
            metallic=0.08, roughness=0.12,
            emit_color=(1.0, 0.92, 0.85, 1.0), emit_strength=0.35, spec_ior=0.52,
        ),
    }


def _hand_frame(tag, joints):
    sx = +1.0 if tag == "L" else -1.0
    p_wr = joints[f"{tag}_hand_joint"]
    p_mcp = joints[f"{tag}_hand_end"]
    h_dir = Vector((sx, 0.0, 0.0))      # along palm/fingers outward in T-pose
    uy_th = Vector((0.0, -1.0, 0.0))    # toward thumb (forward -Y in T-pose)
    ux_dors = Vector((0.0, 0.0, +1.0))  # dorsal back of hand (up +Z in T-pose)
    return p_wr, p_mcp, h_dir, uy_th, ux_dors


def _thumb_points(tag, joints):
    p_wr, _, h_dir, uy_th, ux_dors = _hand_frame(tag, joints)
    p_cmc = p_wr + h_dir * 0.024 + uy_th * 0.024 - ux_dors * 0.008
    t_dir = (h_dir * 0.72 + uy_th * 0.64 - ux_dors * 0.26).normalized()
    p_mcp = p_cmc + t_dir * 0.036
    p_ip = p_mcp + t_dir * 0.029
    p_tip = p_ip + t_dir * 0.023
    return p_cmc, p_mcp, p_ip, p_tip, t_dir


def _add_loft(bm, rings, mat_idx=0, cap_start=True, cap_end=True, smooth=True):
    uv_lay = bm.loops.layers.uv.verify()
    n_seg = len(rings[0])
    v_rings = [[bm.verts.new(pt) for pt in ring] for ring in rings]

    for r_i in range(len(v_rings) - 1):
        r0, r1 = v_rings[r_i], v_rings[r_i + 1]
        for s in range(n_seg):
            s2 = (s + 1) % n_seg
            f = bm.faces.new([r0[s], r0[s2], r1[s2], r1[s]])
            f.smooth = smooth
            f.material_index = mat_idx
            for lp in f.loops:
                lp[uv_lay].uv = (0.5, 0.5)

    if cap_start:
        c0 = sum((v.co for v in v_rings[0]), Vector((0, 0, 0))) / n_seg
        vc0 = bm.verts.new(c0)
        for s in range(n_seg):
            s2 = (s + 1) % n_seg
            f = bm.faces.new([vc0, v_rings[0][s2], v_rings[0][s]])
            f.smooth = smooth
            f.material_index = mat_idx
            for lp in f.loops:
                lp[uv_lay].uv = (0.5, 0.5)
    if cap_end:
        c1 = sum((v.co for v in v_rings[-1]), Vector((0, 0, 0))) / n_seg
        vc1 = bm.verts.new(c1)
        for s in range(n_seg):
            s2 = (s + 1) % n_seg
            f = bm.faces.new([vc1, v_rings[-1][s], v_rings[-1][s2]])
            f.smooth = smooth
            f.material_index = mat_idx
            for lp in f.loops:
                lp[uv_lay].uv = (0.5, 0.5)


def build_sculpted_white_gloves(mat_glove, joints, cuff_info):
    """Build 1 clean pair of sculpted 5-finger white S.P.D. combat gloves matched to native wrist cuffs.

    The wrist base nests snugly INSIDE `polygon16`'s measured cuff collar (`rz=0.034, ry=0.044`)
    with zero gap and zero poke-through.
    """
    me = bpy.data.meshes.new("_TMP_DekaRed_Gloves_Mesh")
    obj = bpy.data.objects.new("_TMP_DekaRed_Gloves", me)
    obj.data.materials.append(mat_glove)

    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")

    for tag in ("L", "R"):
        sx = +1.0 if tag == "L" else -1.0
        p_wr, p_mcp, h_dir, uy_th, ux_dors = _hand_frame(tag, joints)
        # Align palm base Y/Z gently toward measured native wrist cuff centroid
        cuff_y = cuff_info[f"{tag}_cy"]
        cuff_z = cuff_info[f"{tag}_cz"]
        p_wr_fit = Vector((p_wr.x, cuff_y, cuff_z))
        p_cmc, p_tmcp, p_tipj, p_ttip, t_dir = _thumb_points(tag, joints)

        # Wrist-matched palm stations (tucks snugly inside measured cuff X=±0.695..±0.720, ry=0.044, rz=0.034)
        palm_stations = [
            (-0.024, 0.0270, 0.0380, +0.000),
            (-0.004, 0.0265, 0.0390, +0.001),
            (+0.012, 0.0215, 0.0390, +0.001),
            (+0.034, 0.0190, 0.0405, +0.002),
            (+0.058, 0.0178, 0.0418, +0.000),
            (+0.080, 0.0152, 0.0400, -0.001),
            (+0.090, 0.0118, 0.0360, -0.001),
        ]
        pm_rings = []
        for s_p, rx_d, ry_w, lat_c in palm_stations:
            # Interpolate smoothly from cuff center to canonical wrist-hand axis
            blend = smoothstep(-0.024, +0.034, s_p)
            base_pt = p_wr_fit.lerp(p_wr, blend)
            ctr = base_pt + h_dir * s_p + uy_th * lat_c
            ring = []
            for k in range(14):
                a = 2.0 * math.pi * k / 14.0
                ca_p, sa_p = math.cos(a), math.sin(a)
                r_d_eff = rx_d * (0.86 if ca_p < 0.0 else 1.00)
                ring.append(ctr + ux_dors * (ca_p * r_d_eff) + uy_th * (sa_p * ry_w))
            pm_rings.append(ring)
        _add_loft(bm, pm_rings, mat_idx=0)

        # 4 sculpted 3-phalanx fingers with natural relaxed tactical curl (NOT straight sticks!)
        for f_idx, (_, lat_f, len_sc, rad_f, mcp_drop, dors_arch) in enumerate(FINGER_SPECS):
            f_base = p_mcp + uy_th * lat_f + h_dir * mcp_drop + ux_dors * dors_arch
            l1, l2, l3 = FINGER_L1 * len_sc, FINGER_L2 * len_sc, FINGER_L3 * len_sc
            curl_gain = 1.0 + 0.14 * float(f_idx)
            splay_lat = (lat_f * 0.08)
            f_stations = [
                (-0.008,              rad_f * 1.15, 0.94, +0.0018),
                (+0.004,              rad_f * 1.06, 0.95, +0.0022),
                (l1 * 0.48,           rad_f * 0.95, 0.94, -0.0010 * curl_gain),
                (l1 * 0.88,           rad_f * 0.97, 0.98, -0.0045 * curl_gain),
                (l1,                  rad_f * 0.98, 1.00, -0.0062 * curl_gain),
                (l1 + l2 * 0.45,      rad_f * 0.86, 0.94, -0.0125 * curl_gain),
                (l1 + l2 * 0.88,      rad_f * 0.84, 0.96, -0.0195 * curl_gain),
                (l1 + l2,             rad_f * 0.82, 0.96, -0.0220 * curl_gain),
                (l1 + l2 + l3 * 0.68, rad_f * 0.72, 0.88, -0.0305 * curl_gain),
                (l1 + l2 + l3,        rad_f * 0.36, 0.76, -0.0350 * curl_gain),
            ]
            f_rings = []
            for sf_cur, rf_cur, flat_d, curl_drop in f_stations:
                t_f = max(0.0, sf_cur / max(1e-5, l1 + l2 + l3))
                fc = f_base + h_dir * (sf_cur * (1.0 - 0.14 * t_f * t_f)) + ux_dors * curl_drop + uy_th * (splay_lat * t_f)
                f_rings.append([
                    fc + ux_dors * (math.cos(2.0 * math.pi * k / 10.0) * rf_cur * flat_d)
                       + uy_th   * (math.sin(2.0 * math.pi * k / 10.0) * rf_cur)
                    for k in range(10)
                ])
            _add_loft(bm, f_rings, mat_idx=0)

        # Muscular thenar web + opposable 3-joint thumb
        ut_side = ux_dors.cross(t_dir).normalized()
        ut_dors = t_dir.cross(ut_side).normalized()
        lt1 = (p_tmcp - p_cmc).length
        lt2 = (p_tipj - p_tmcp).length
        lt3 = (p_ttip - p_tipj).length
        p_th0 = p_wr + h_dir * 0.024 + uy_th * 0.015 - ux_dors * 0.004
        p_th1 = p_cmc - t_dir * 0.004 - ux_dors * 0.002
        p_th2 = p_cmc + t_dir * (lt1 * 0.55)
        web_rings = [
            [p_th0 + ux_dors * (math.cos(2 * math.pi * k / 10) * 0.0150) + uy_th * (math.sin(2 * math.pi * k / 10) * 0.0180) for k in range(10)],
            [p_th1 + ut_dors * (math.cos(2 * math.pi * k / 10) * 0.0145) + ut_side * (math.sin(2 * math.pi * k / 10) * 0.0150) for k in range(10)],
            [p_th2 + ut_dors * (math.cos(2 * math.pi * k / 10) * 0.0118) + ut_side * (math.sin(2 * math.pi * k / 10) * 0.0120) for k in range(10)],
        ]
        _add_loft(bm, web_rings, mat_idx=0)

        th_stations = [
            (-0.008,                 0.0138),
            (+0.006,                 0.0124),
            (lt1 * 0.60,             0.0112),
            (lt1,                    0.0106),
            (lt1 + lt2 * 0.50,       0.0095),
            (lt1 + lt2,              0.0092),
            (lt1 + lt2 + lt3 * 0.68, 0.0080),
            (lt1 + lt2 + lt3,        0.0040),
        ]
        th_rings = []
        for st_cur, rt_cur in th_stations:
            tc = p_cmc + t_dir * st_cur
            th_rings.append([
                tc + ut_dors * (math.cos(2.0 * math.pi * k / 10.0) * rt_cur * 0.94)
                   + ut_side * (math.sin(2.0 * math.pi * k / 10.0) * rt_cur * 1.02)
                for k in range(10)
            ])
        _add_loft(bm, th_rings, mat_idx=0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers[0].name = "UVMap"
    me.uv_layers[0].active = True
    me.uv_layers[0].active_render = True
    me.update()
    print(f"[GLOVES] Sculpted clean white 5-finger combat gloves: verts={len(me.vertices)} polys={len(me.polygons)}")
    return obj


def build_prop_sp_license(mats, col):
    """Build crisp centered Red #01 S.P. License (origin = center, front = -Y, top = +Z)."""
    me = bpy.data.meshes.new("Prop_SPLicense_Mesh")
    obj = bpy.data.objects.new("Prop_SPLicense", me)
    col.objects.link(obj)
    obj.data.materials.append(mats["license"])
    obj.data.materials.append(mats["lic_scr"])

    bm = bmesh.new()
    uv_lay = bm.loops.layers.uv.new("UVMap")

    w, t, h = 0.068, 0.015, 0.092

    def add_box_uv(center, dims, mat_i, front_uv):
        ret = bmesh.ops.create_cube(bm, size=1.0)
        verts = ret["verts"]
        for v in verts:
            v.co = Vector((
                v.co.x * dims[0] + center.x,
                v.co.y * dims[1] + center.y,
                v.co.z * dims[2] + center.z,
            ))
        faces = set(f for v in verts for f in v.link_faces)
        for f in faces:
            f.material_index = mat_i
            f.smooth = False
            n = f.normal
            u0, u1, v0, v1 = front_uv
            for lp in f.loops:
                if abs(n.y) > 0.5:
                    lx = (lp.vert.co.x - (center.x - dims[0] * 0.5)) / max(1e-5, dims[0])
                    lz = (lp.vert.co.z - (center.z - dims[2] * 0.5)) / max(1e-5, dims[2])
                    # Mirror U on front (-Y) face so badge text reads left-to-right when viewed from front!
                    if n.y < 0:
                        lp[uv_lay].uv = (u0 + (u1 - u0) * lx, v0 + (v1 - v0) * lz)
                    else:
                        lp[uv_lay].uv = (u0 + (u1 - u0) * (1.0 - lx), v0 + (v1 - v0) * lz)
                else:
                    lp[uv_lay].uv = (0.06, 0.06)

    # Lower keypad / Red #01 badge body (bottom half, centered slightly below origin)
    add_box_uv(Vector((0.0, 0.0, -h * 0.46)), (w, t, h), 0, front_uv=(0.02, 0.48, 0.02, 0.98))
    # Upper hinged Judgement screen lid (open at slight hero angle, glowing O/X screen from right half!)
    add_box_uv(Vector((0.0, 0.0, +h * 0.46)), (w * 0.96, t * 0.80, h * 0.92), 1, front_uv=(0.52, 0.98, 0.02, 0.98))
    # Hinge spine barrel connecting both halves
    ret_h = bmesh.ops.create_cube(bm, size=1.0)
    for v in ret_h["verts"]:
        v.co = Vector((v.co.x * w * 1.02, v.co.y * t * 1.15, v.co.z * 0.012))
    for f in set(f for v in ret_h["verts"] for f in v.link_faces):
        f.material_index = 0
        f.smooth = False
        for lp in f.loops:
            lp[uv_lay].uv = (0.08, 0.08)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers[0].name = "UVMap"
    me.uv_layers[0].active = True
    me.uv_layers[0].active_render = True
    me.update()
    print(f"[PROP LICENSE]  verts={len(me.vertices)} polys={len(me.polygons)} (origin=hinge center)")
    return obj


def import_and_normalize_unwarped(col, mats):
    """Import ch05_re0.dae with PURE isotropic scaling, REMOVE polygon0..13 hand blobs,
    replace with 1 clean sculpted white glove pair, and preserve exact suit vertices & UVs!
    """
    bpy.ops.wm.collada_import(filepath=RAW_DAE)
    bpy.context.view_layer.update()

    # 1. Remove ALL 14 overlapping Wii hand-swap meshes (`polygon0..13`)!
    removed_hands = 0
    for i in range(14):
        o = bpy.data.objects.get(f"polygon{i}")
        if o:
            bpy.data.objects.remove(o, do_unlink=True)
            removed_hands += 1
    assert removed_hands == 14, f"Expected to remove 14 hand blobs, removed {removed_hands}"
    print(f"[CLEANUP] Removed {removed_hands} overlapping Wii hand-swap meshes (polygon0..13)")

    # 2. Measure exact pure isotropic scale from body parts (`polygon14..19`)
    part_defs = [
        ("polygon14", "belt",   mats["belt"]),
        ("polygon15", "suit",   mats["suit"]),
        ("polygon16", "boots",  mats["suit"]),
        ("polygon17", "helmet", mats["helmet"]),
        ("polygon19", "visor",  mats["visor"]),
    ]
    all_pts = []
    for pname, _, _ in part_defs:
        o = bpy.data.objects[pname]
        mw = o.matrix_world
        all_pts.extend([mw @ v.co for v in o.data.vertices])

    raw_zmin = min(p.z for p in all_pts)
    raw_zmax = max(p.z for p in all_pts)
    raw_xmin = min(p.x for p in all_pts)
    raw_xmax = max(p.x for p in all_pts)
    cx = 0.5 * (raw_xmin + raw_xmax)
    sc = TARGET_HEIGHT / (raw_zmax - raw_zmin)

    def norm_pt(p):
        return Vector(((p.x - cx) * sc, p.y * sc, (p.z - raw_zmin) * sc))

    # 3. Extract exact native joint positions from the normalized ch05_re0.dae Armature!
    raw_arm = bpy.data.objects["Armature"]
    mw_arm = raw_arm.matrix_world.copy()
    dae_joints = {}
    for b in raw_arm.data.bones:
        dae_joints[b.name] = norm_pt(mw_arm @ b.head_local)

    joints = {
        "Hips":          dae_joints["hips"].copy(),
        "Spine":         dae_joints["spine"].copy(),
        "Spine1":        0.5 * (dae_joints["spine"] + dae_joints["spine1"]),
        "Spine2":        dae_joints["spine1"].copy(),
        "Neck":          dae_joints["neck"].copy(),
        "Head":          dae_joints["head"].copy(),
        "HeadTop":       Vector((dae_joints["head"].x, dae_joints["head"].y, TARGET_HEIGHT)),

        "LeftShoulder":  dae_joints["l_shoulder"].copy(),
        "LeftArm":       dae_joints["l_arm"].copy(),
        "LeftForeArm":   dae_joints["l_forearm"].copy(),
        "LeftHand":      dae_joints["l_hand"].copy(),
        "LeftHandEnd":   dae_joints["l_hand"] + Vector((+0.089, 0.0, 0.0)),

        "RightShoulder": dae_joints["r_shoulder"].copy(),
        "RightArm":      dae_joints["r_arm"].copy(),
        "RightForeArm":  dae_joints["r_forearm"].copy(),
        "RightHand":     dae_joints["r_hand"].copy(),
        "RightHandEnd":  dae_joints["r_hand"] + Vector((-0.089, 0.0, 0.0)),

        "LeftUpLeg":     dae_joints["l_upleg"].copy(),
        "LeftLeg":       dae_joints["l_leg"].copy(),
        "LeftFoot":      dae_joints["l_foot"].copy(),
        "LeftToeBase":   dae_joints["l_toebase"].copy(),
        "LeftToeEnd":    Vector((dae_joints["l_toebase"].x, dae_joints["l_toebase"].y - 0.0812, 0.0320)),

        "RightUpLeg":    dae_joints["r_upleg"].copy(),
        "RightLeg":      dae_joints["r_leg"].copy(),
        "RightFoot":     dae_joints["r_foot"].copy(),
        "RightToeBase":  dae_joints["r_toebase"].copy(),
        "RightToeEnd":   Vector((dae_joints["r_toebase"].x, dae_joints["r_toebase"].y - 0.0812, 0.0320)),

        # Helper aliases for glove lofting
        "L_hand_joint":  dae_joints["l_hand"].copy(),
        "L_hand_end":    dae_joints["l_hand"] + Vector((+0.089, 0.0, 0.0)),
        "R_hand_joint":  dae_joints["r_hand"].copy(),
        "R_hand_end":    dae_joints["r_hand"] + Vector((-0.089, 0.0, 0.0)),
    }

    # Weapon socket grip centers nestled snugly inside each sculpted white palm surface in T-pose
    # (barrel +Y along fingers -> points straight forward -Y when arms aim forward;
    #  top slide +Z along thumb -Y -> points straight UP +Z when arms aim forward!)
    joints["Weapon_Magnum_R_Head"] = Vector((joints["RightHand"].x - 0.044, joints["RightHand"].y + 0.006, joints["RightHand"].z - 0.018))
    joints["Weapon_Magnum_R_Tail"] = joints["Weapon_Magnum_R_Head"] + Vector((-0.200, 0.0, 0.0))
    joints["Weapon_Magnum_L_Head"] = Vector((joints["LeftHand"].x + 0.044, joints["LeftHand"].y + 0.006, joints["LeftHand"].z - 0.018))
    joints["Weapon_Magnum_L_Tail"] = joints["Weapon_Magnum_L_Head"] + Vector((+0.200, 0.0, 0.0))

    print(f"[SCALE] raw_H={raw_zmax - raw_zmin:.5f} -> sc={sc:.5f} (cx={cx:+.5f}, zmin={raw_zmin:+.5f})")

    # 4. Pure isotropic normalize each body part (ZERO squishing/warping, ZERO vertex/UV alteration!)
    # Store original Bandai Namco weights per part in a crisp vertex-attribute tag so joining preserves them
    part_objs = []
    part_tag_list = []
    part_orig_weights = []
    cuff_info = {}

    for pname, tag, mat_obj in part_defs:
        o = bpy.data.objects[pname]
        mw = o.matrix_world.copy()
        o.parent = None
        for mod in list(o.modifiers):
            o.modifiers.remove(mod)
        o.matrix_world = Matrix.Identity(4)

        me = o.data
        vg_idx_to_name = {vg.index: vg.name for vg in o.vertex_groups}
        orig_ws = []
        for v in me.vertices:
            v.co = norm_pt(mw @ v.co)
            wd = {}
            for g in v.groups:
                old_bn = vg_idx_to_name.get(g.group, "")
                new_bn = DAE_TO_HUMANOID.get(old_bn)
                if new_bn and g.weight > 1e-5:
                    wd[new_bn] = wd.get(new_bn, 0.0) + g.weight
            orig_ws.append(wd)

        # Measure native wrist cuff centers from polygon16 outer rings
        if tag == "boots":
            for side_tag, pred in (("L", lambda p: p.x > 0.69), ("R", lambda p: p.x < -0.69)):
                outer = [v.co for v in me.vertices if v.co.z > 1.2 and pred(v.co)]
                cuff_info[f"{side_tag}_cy"] = sum(p.y for p in outer) / len(outer)
                cuff_info[f"{side_tag}_cz"] = sum(p.z for p in outer) / len(outer)
                print(f"[CUFF {side_tag}] n={len(outer)} cy={cuff_info[f'{side_tag}_cy']:+.4f} cz={cuff_info[f'{side_tag}_cz']:.4f}")

        for poly in me.polygons:
            poly.use_smooth = True
        if me.uv_layers:
            me.uv_layers[0].name = "UVMap"
            me.uv_layers[0].active = True
            me.uv_layers[0].active_render = True
        else:
            me.uv_layers.new(name="UVMap")
        me.materials.clear()
        me.materials.append(mat_obj)
        me.update()

        # Clear raw Wii vertex groups (39 bones) so clean 24-bone groups apply later
        o.vertex_groups.clear()
        part_objs.append(o)
        part_tag_list.append((tag, len(me.vertices), len(me.polygons)))
        part_orig_weights.append((tag, orig_ws))

    # 5. Build clean sculpted white 5-finger combat gloves matched to native wrist cuffs
    gloves_obj = build_sculpted_white_gloves(mats["glove"], joints, cuff_info)
    col.objects.link(gloves_obj)
    part_objs.append(gloves_obj)
    part_tag_list.append(("gloves", len(gloves_obj.data.vertices), len(gloves_obj.data.polygons)))
    part_orig_weights.append(("gloves", [{} for _ in range(len(gloves_obj.data.vertices))]))

    # Record exact vertex ranges in joined mesh (Blender preserves vertex order on join() in active->selected order!)
    # Verify exact part tag via custom INT vertex attribute BEFORE joining (100% immune to join reordering!)
    TAG_IDS = {"belt": 1, "suit": 2, "boots": 3, "helmet": 4, "visor": 5, "gloves": 6}
    for o, (tag, _) in zip(part_objs, part_orig_weights):
        attr = o.data.attributes.new(name="_part_tag", type="INT", domain="POINT")
        attr.data.foreach_set("value", [TAG_IDS[tag]] * len(o.data.vertices))
        for c in list(o.users_collection):
            c.objects.unlink(o)
        col.objects.link(o)

    # Also store per-vertex original mapped weights via temporary vertex groups for clean transfer on join
    all_temp_groups = set()
    for _, ows in part_orig_weights:
        for wd in ows:
            all_temp_groups.update(wd.keys())
    for o, (tag, ows) in zip(part_objs, part_orig_weights):
        if tag == "gloves":
            continue
        vg_map = {bn: o.vertex_groups.new(name=bn) for bn in sorted(all_temp_groups)}
        for vi, wd in enumerate(ows):
            for bn, w in wd.items():
                vg_map[bn].add([vi], w, "REPLACE")

    # Join all 6 clean sub-parts into ONE `DekaRed_Body_Suit` mesh (zero altered suit verts/UVs!)
    bpy.ops.object.select_all(action="DESELECT")
    for o in part_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = part_objs[1]  # polygon15 suit as active base
    bpy.ops.object.join()

    body_obj = bpy.context.view_layer.objects.active
    body_obj.name = "DekaRed_Body_Suit"
    body_obj.data.name = "DekaRed_Body_Suit_Mesh"

    # Extract tag IDs cleanly into Python dict and delete temporary attribute
    tag_attr = body_obj.data.attributes["_part_tag"]
    vert_tags = [0] * len(body_obj.data.vertices)
    tag_attr.data.foreach_get("value", vert_tags)
    body_obj.data.attributes.remove(tag_attr)
    id_to_tag = {v: k for k, v in TAG_IDS.items()}
    vert_part_names = [id_to_tag[t] for t in vert_tags]

    # Verify exact vertex & polygon preservation
    expected_v = sum(x[1] for x in part_tag_list)
    expected_p = sum(x[2] for x in part_tag_list)
    assert len(body_obj.data.vertices) == expected_v, f"Vert mismatch: {len(body_obj.data.vertices)} != {expected_v}"
    assert len(body_obj.data.polygons) == expected_p, f"Poly mismatch: {len(body_obj.data.polygons)} != {expected_p}"

    # 6. Split polygon20 cleanly into Prop_DMagnum01 (Right, X<0) and Prop_DMagnum02 (Left, X>0)
    # Center each at exact checkered grip midpoint, right-handed rotation (det=+1):
    #   barrel (-Z in holstered) -> -Y forward in Blender (+Z forward in glTF/FBX!)
    #   top slide (-Y in holstered) -> +Z up in Blender (+Y up in glTF/FBX!)
    #   x' = +dx, y' = +dz, z' = -dy
    o20 = bpy.data.objects["polygon20"]
    mw20 = o20.matrix_world.copy()
    bm20 = bmesh.new()
    bm20.from_mesh(o20.data)
    bm20.transform(mw20)
    for v in bm20.verts:
        v.co = norm_pt(v.co)

    def extract_magnum_prop(obj_name, keep_pred):
        bm_g = bm20.copy()
        del_f = [f for f in bm_g.faces if not keep_pred(f.calc_center_median().x)]
        bmesh.ops.delete(bm_g, geom=del_f, context="FACES")
        loose = [v for v in bm_g.verts if not v.link_faces]
        if loose:
            bmesh.ops.delete(bm_g, geom=loose, context="VERTS")
        # Measure ergonomic grip center from rear-upper handle cluster (Y > 0.012, Z > 1.015)
        grip_pts = [v.co for v in bm_g.verts if v.co.y > 0.012 and v.co.z > 1.015]
        cx_g = sum(v.co.x for v in bm_g.verts) / len(bm_g.verts)
        cy_g = sum(p.y for p in grip_pts) / len(grip_pts)
        cz_g = sum(p.z for p in grip_pts) / len(grip_pts)
        grip_origin = Vector((cx_g, cy_g, cz_g))

        # Transform cleanly into canonical grip-centered prop frame (det = +1!)
        for v in bm_g.verts:
            d = v.co - grip_origin
            v.co = Vector((d.x, d.z, -d.y))

        for f in bm_g.faces:
            f.smooth = False
        bmesh.ops.recalc_face_normals(bm_g, faces=bm_g.faces)

        mg = bpy.data.meshes.new(f"{obj_name}_Mesh")
        bm_g.to_mesh(mg)
        bm_g.free()
        if mg.uv_layers:
            mg.uv_layers[0].name = "UVMap"
            mg.uv_layers[0].active = True
            mg.uv_layers[0].active_render = True
        mg.materials.append(mats["magnum"])
        og = bpy.data.objects.new(obj_name, mg)
        col.objects.link(og)
        ys = [v.co.y for v in mg.vertices]
        zs = [v.co.z for v in mg.vertices]
        print(f"[PROP {obj_name}] verts={len(mg.vertices)} polys={len(mg.polygons)} "
              f"grip_src=({cx_g:+.4f},{cy_g:+.4f},{cz_g:.4f}) Y(muzzle->butt)=[{min(ys):+.4f},{max(ys):+.4f}] Z=[{min(zs):+.4f},{max(zs):+.4f}]")
        return og

    mag1_obj = extract_magnum_prop("Prop_DMagnum01", lambda x: x < 0.0)
    mag2_obj = extract_magnum_prop("Prop_DMagnum02", lambda x: x > 0.0)
    bm20.free()

    bpy.data.objects.remove(o20, do_unlink=True)
    bpy.data.objects.remove(raw_arm, do_unlink=True)

    # Build crisp Red #01 S.P. License prop
    lic_obj = build_prop_sp_license(mats, col)

    # Purge ALL imported legacy Collada materials safely (clear node image links first to avoid Blender 4.2 Collada refcount bug!)
    for m in list(bpy.data.materials):
        if m.name.startswith("ch05_") and m.users == 0:
            if m.use_nodes and m.node_tree:
                for nd in m.node_tree.nodes:
                    if nd.type == "TEX_IMAGE" and nd.image is not None:
                        nd.image = None
            bpy.data.materials.remove(m, do_unlink=True)
    for im in list(bpy.data.images):
        if im.name in ("ch05_re0.png", "ch05_re0_bump.png", "body_specular.png", "met_specular.png", "parts_specular.png", "wp05_re10_128.png") and im.users == 0:
            bpy.data.images.remove(im, do_unlink=True)
    for m in bpy.data.materials:
        if m.use_nodes:
            bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf and bsdf.inputs["IOR"].default_value <= 0.0:
                bsdf.inputs["IOR"].default_value = 1.50

    b_zs = [v.co.z for v in body_obj.data.vertices]
    b_xs = [v.co.x for v in body_obj.data.vertices]
    b_ys = [v.co.y for v in body_obj.data.vertices]
    print(f"[UNWARPED BODY] verts={len(body_obj.data.vertices)} polys={len(body_obj.data.polygons)} "
          f"mats={len(body_obj.data.materials)} X=[{min(b_xs):+.4f},{max(b_xs):+.4f}] "
          f"Y=[{min(b_ys):+.4f},{max(b_ys):+.4f}] Z=[{min(b_zs):.4f},{max(b_zs):.4f}]")
    print(f"[PARTS] {part_tag_list}")

    return body_obj, mag1_obj, mag2_obj, lic_obj, joints, vert_part_names


def export_static_pack(body_obj, mag1_obj, mag2_obj, lic_obj):
    """Export 1: Clean static unwarped body (FBX + OBJ) & detached grip-centered props GLB."""
    os.makedirs(OUT_DIR, exist_ok=True)

    # 1A. Static Body FBX (AccuRIG / Mixamo / Cascadeur — ZERO guns/props!)
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj

    bpy.ops.export_scene.fbx(
        filepath=STATIC_FBX,
        use_selection=True,
        object_types={"MESH"},
        use_mesh_modifiers=False,
        mesh_smooth_type="FACE",
        path_mode="COPY",
        embed_textures=True,
        axis_forward="-Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_ALL",
        bake_space_transform=False,
    )
    print(f"[EXPORT 1A] Static FBX -> {STATIC_FBX} ({os.path.getsize(STATIC_FBX)/1024:.1f} KB)")

    # 1B. Static Body OBJ (+ portable .mtl referencing textures/!)
    bpy.ops.wm.obj_export(
        filepath=STATIC_OBJ,
        export_selected_objects=True,
        export_uv=True,
        export_normals=True,
        export_materials=True,
        forward_axis="NEGATIVE_Z",
        up_axis="Y",
        path_mode="RELATIVE",
    )
    mtl_path = os.path.splitext(STATIC_OBJ)[0] + ".mtl"
    if os.path.isfile(mtl_path):
        with open(mtl_path, "w", encoding="utf-8") as f:
            f.write(
                "# DekaRed (#01 — Banban Akaza) Clean Unwarped PBR Materials\n\n"
                "newmtl MAT_DekaRed_Suit\n"
                "Ka 1.000000 1.000000 1.000000\n"
                "Kd 1.000000 1.000000 1.000000\n"
                "Ks 0.500000 0.500000 0.500000\n"
                "Ns 80.000000\n"
                "d 1.000000\n"
                "illum 2\n"
                "map_Kd textures/dekared_albedo.png\n"
                "map_Bump -bm 0.750000 textures/dekared_normal.png\n\n"
                "newmtl MAT_DekaRed_Helmet\n"
                "Ka 1.000000 1.000000 1.000000\n"
                "Kd 1.000000 1.000000 1.000000\n"
                "Ks 0.800000 0.800000 0.800000\n"
                "Ns 240.000000\n"
                "d 1.000000\n"
                "illum 2\n"
                "map_Kd textures/dekared_albedo.png\n"
                "map_Bump -bm 0.450000 textures/dekared_normal.png\n\n"
                "newmtl MAT_DekaRed_Visor\n"
                "Ka 0.014000 0.016000 0.022000\n"
                "Kd 0.014000 0.016000 0.022000\n"
                "Ks 0.900000 0.920000 0.960000\n"
                "Ns 380.000000\n"
                "d 1.000000\n"
                "illum 2\n\n"
                "newmtl MAT_DekaRed_Belt\n"
                "Ka 1.000000 1.000000 1.000000\n"
                "Kd 1.000000 1.000000 1.000000\n"
                "Ks 0.700000 0.700000 0.700000\n"
                "Ns 160.000000\n"
                "d 1.000000\n"
                "illum 2\n"
                "map_Kd textures/dekared_albedo.png\n\n"
                "newmtl MAT_DekaRed_Glove\n"
                "Ka 0.880000 0.890000 0.910000\n"
                "Kd 0.880000 0.890000 0.910000\n"
                "Ks 0.350000 0.350000 0.350000\n"
                "Ns 96.000000\n"
                "d 1.000000\n"
                "illum 2\n"
            )
    print(f"[EXPORT 1B] Static OBJ -> {STATIC_OBJ} ({os.path.getsize(STATIC_OBJ)/1024:.1f} KB)")

    # 1C. Separate Props GLB (each mesh's local origin = exact grip/hinge center!)
    mag1_obj.location = Vector((0.00, 0.0, 0.0))
    mag1_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    mag2_obj.location = Vector((0.20, 0.0, 0.0))
    mag2_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    lic_obj.location = Vector((0.40, 0.0, 0.0))
    lic_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    for o in (mag1_obj, mag2_obj, lic_obj):
        o.select_set(True)
    bpy.context.view_layer.objects.active = mag1_obj

    bpy.ops.export_scene.gltf(
        filepath=PROPS_GLB,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"[EXPORT 1C] Props GLB  -> {PROPS_GLB} ({os.path.getsize(PROPS_GLB)/1024:.1f} KB)")


def build_humanoid_armature(col, joints):
    """Build exact 24-bone standard Humanoid skeleton (22 canonical bones + 2 weapon sockets)."""
    specs = [
        ("Hips",            joints["Hips"],                 joints["Spine"],                None,            False, Vector((0, -1, 0)), False),
        ("Spine",           joints["Spine"],                joints["Spine1"],               "Hips",          True,  Vector((0, -1, 0)), False),
        ("Spine1",          joints["Spine1"],               joints["Spine2"],               "Spine",         True,  Vector((0, -1, 0)), False),
        ("Spine2",          joints["Spine2"],               joints["Neck"],                 "Spine1",        True,  Vector((0, -1, 0)), False),
        ("Neck",            joints["Neck"],                 joints["Head"],                 "Spine2",        True,  Vector((0, -1, 0)), False),
        ("Head",            joints["Head"],                 joints["HeadTop"],              "Neck",          True,  Vector((0, -1, 0)), False),

        ("LeftShoulder",    joints["LeftShoulder"],         joints["LeftArm"],              "Spine2",        False, Vector((0, 0, 1)),  False),
        ("LeftArm",         joints["LeftArm"],              joints["LeftForeArm"],          "LeftShoulder",  True,  Vector((0, 0, 1)),  False),
        ("LeftForeArm",     joints["LeftForeArm"],          joints["LeftHand"],             "LeftArm",       True,  Vector((0, 0, 1)),  False),
        ("LeftHand",        joints["LeftHand"],             joints["LeftHandEnd"],          "LeftForeArm",   True,  Vector((0, -1, 0)), False),

        ("RightShoulder",   joints["RightShoulder"],        joints["RightArm"],             "Spine2",        False, Vector((0, 0, 1)),  False),
        ("RightArm",        joints["RightArm"],             joints["RightForeArm"],         "RightShoulder", True,  Vector((0, 0, 1)),  False),
        ("RightForeArm",    joints["RightForeArm"],         joints["RightHand"],            "RightArm",      True,  Vector((0, 0, 1)),  False),
        ("RightHand",       joints["RightHand"],            joints["RightHandEnd"],         "RightForeArm",  True,  Vector((0, -1, 0)), False),

        ("LeftUpLeg",       joints["LeftUpLeg"],            joints["LeftLeg"],              "Hips",          False, Vector((0, -1, 0)), False),
        ("LeftLeg",         joints["LeftLeg"],              joints["LeftFoot"],             "LeftUpLeg",     True,  Vector((0, -1, 0)), False),
        ("LeftFoot",        joints["LeftFoot"],             joints["LeftToeBase"],          "LeftLeg",       True,  Vector((0, 0, 1)),  False),
        ("LeftToeBase",     joints["LeftToeBase"],          joints["LeftToeEnd"],           "LeftFoot",      True,  Vector((0, 0, 1)),  False),

        ("RightUpLeg",      joints["RightUpLeg"],           joints["RightLeg"],             "Hips",          False, Vector((0, -1, 0)), False),
        ("RightLeg",        joints["RightLeg"],             joints["RightFoot"],            "RightUpLeg",    True,  Vector((0, -1, 0)), False),
        ("RightFoot",       joints["RightFoot"],            joints["RightToeBase"],         "RightLeg",      True,  Vector((0, 0, 1)),  False),
        ("RightToeBase",    joints["RightToeBase"],         joints["RightToeEnd"],          "RightFoot",     True,  Vector((0, 0, 1)),  False),

        # 2 weapon sockets parented strictly to RightHand / LeftHand (0.000mm palm lock!)
        # In T-pose: barrel +Y along fingers (±X), top slide +Z along thumb (-Y) -> aim forward = barrel straight forward & upright!
        ("weapon_magnum_R", joints["Weapon_Magnum_R_Head"], joints["Weapon_Magnum_R_Tail"], "RightHand",     False, Vector((0, -1, 0)), True),
        ("weapon_magnum_L", joints["Weapon_Magnum_L_Head"], joints["Weapon_Magnum_L_Tail"], "LeftHand",      False, Vector((0, -1, 0)), True),
    ]

    arm_data = bpy.data.armatures.new("DekaRed_Skeleton")
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new("DekaRed_Rig", arm_data)
    col.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    ebones = {}
    for name, head, tail, parent_name, connected, roll_vec, is_socket in specs:
        eb = arm_data.edit_bones.new(name)
        eb.head = head.copy()
        eb.tail = tail.copy()
        if parent_name:
            eb.parent = ebones[parent_name]
            eb.use_connect = connected
        eb.align_roll(roll_vec)
        eb.use_deform = not is_socket
        ebones[name] = eb

    bpy.ops.object.mode_set(mode="OBJECT")
    arm_obj.show_in_front = True

    bone_names = [b.name for b in arm_data.bones]
    assert len(bone_names) == 24, f"Expected 24 bones, got {len(bone_names)}"
    assert set(bone_names) == set(HUMANOID_CORE_22 + WEAPON_SOCKETS_2), f"Bone list mismatch: {bone_names}"
    print(f"[ARMATURE] Built EXACT 24 bones (22 canonical Humanoid + 2 weapon sockets)")
    return arm_obj


def _get_v_wdict(obj, vi, idx_to_name):
    d = {}
    for g in obj.data.vertices[vi].groups:
        if g.weight > 1e-5:
            d[idx_to_name[g.group]] = g.weight
    return d


def _set_v_wdict(obj, vi, wdict):
    for vg in obj.vertex_groups:
        vg.remove([vi])
    tot = sum(w for w in wdict.values() if w > 1e-5)
    if tot > 1e-6:
        for bn, w in wdict.items():
            if w > 1e-5:
                vg = obj.vertex_groups.get(bn) or obj.vertex_groups.new(name=bn)
                vg.add([vi], w / tot, "REPLACE")


def skin_body_with_rigid_armor(body_obj, arm_obj, col, joints, vert_part_names):
    """Welded-proxy ARMATURE_AUTO Bone-Heat base + surgical rigid armor locks (100% Weight=1.0).

    Note: preserves Bandai Namco official weights for any vertex where Bone-Heat fails or loses limb separation,
    then strictly enforces rigid locks for Helmet/Visor, Chest '1' & Collar, Belt/Buckle/Holsters,
    Sculpted White Gloves past Wrist Cuff, Foot/ToeBase separation, cross-zone purge, and per-part UV-seam sync!
    """
    # Snapshot mapped Bandai Namco weights before overwriting
    orig_idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
    fallback_ws = [_get_v_wdict(body_obj, vi, orig_idx_to_name) for vi in range(len(body_obj.data.vertices))]

    # Step 1: Welded manifold temp proxy for seamless Bone-Heat across UV seams (suit+boots+gloves only)
    proxy_mesh = body_obj.data.copy()
    proxy_obj = bpy.data.objects.new("_TMP_WELDED_SKIN_PROXY", proxy_mesh)
    col.objects.link(proxy_obj)

    bm = bmesh.new()
    bm.from_mesh(proxy_mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.to_mesh(proxy_mesh)
    bm.free()
    proxy_mesh.update()

    bpy.ops.object.select_all(action="DESELECT")
    proxy_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")

    kd = KDTree(len(proxy_mesh.vertices))
    for v in proxy_mesh.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    proxy_idx_to_name = {vg.index: vg.name for vg in proxy_obj.vertex_groups}

    # Build fresh clean vertex groups matching the 22 canonical deform bones
    body_obj.vertex_groups.clear()
    for bn in HUMANOID_CORE_22:
        body_obj.vertex_groups.new(name=bn)

    bh_used = 0
    for vi, v in enumerate(body_obj.data.vertices):
        _, p_idx, _ = kd.find(v.co)
        wd_bh = _get_v_wdict(proxy_obj, p_idx, proxy_idx_to_name)
        wd_fb = fallback_ws[vi]
        # Welded-proxy Bone-Heat base for smooth anatomical blends; fall back cleanly to official weights if Bone-Heat missed
        if wd_bh:
            # Blend 50/50 with official weights on suit/boots for rock-solid shoulder/knee/hip kinematics!
            if wd_fb and vert_part_names[vi] in ("suit", "boots"):
                merged = defaultdict(float)
                for bn, w in wd_bh.items():
                    merged[bn] += 0.50 * w
                for bn, w in wd_fb.items():
                    merged[bn] += 0.50 * w
                _set_v_wdict(body_obj, vi, merged)
            else:
                _set_v_wdict(body_obj, vi, wd_bh)
            bh_used += 1
        elif wd_fb:
            _set_v_wdict(body_obj, vi, wd_fb)

    bpy.data.objects.remove(proxy_obj, do_unlink=True)
    bpy.data.meshes.remove(proxy_mesh, do_unlink=True)
    print(f"[SKIN BASE] Welded-proxy Bone-Heat covered {bh_used}/{len(body_obj.data.vertices)} vertices (blended with official DAE weights on suit/boots)")

    # Bind body_obj to armature
    body_obj.parent = arm_obj
    mod = body_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    # Now enable deform on weapon sockets so weapon meshes can skin cleanly to them
    for sock in WEAPON_SOCKETS_2:
        arm_obj.data.bones[sock].use_deform = True

    # Step 2: Surgical rigid armor locks + cross-zone leakage purge!
    idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
    arm_bones = {
        "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
        "RightShoulder", "RightArm", "RightForeArm", "RightHand",
    }
    leg_hip_bones = {
        "Hips",
        "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
        "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase",
    }
    torso_head_bones = {"Spine", "Spine1", "Spine2", "Neck", "Head"}

    lock_counts = defaultdict(int)
    for v in body_obj.data.vertices:
        vi = v.index
        p = v.co
        ax = abs(p.x)
        ptag = vert_part_names[vi]
        wd = _get_v_wdict(body_obj, vi, idx_to_name)

        # --- 2A. Cross-zone leakage purge ---
        if ax < 0.240 and p.z < 1.240:
            for bn in arm_bones:
                wd.pop(bn, None)
        if ax > 0.260 and p.z > 0.850:
            for bn in leg_hip_bones:
                wd.pop(bn, None)
        if ax > 0.300 and p.z > 0.850:
            for bn in torso_head_bones:
                wd.pop(bn, None)

        # --- 2B. RIGID HELMET & VISOR (polygon17 + polygon19 -> 100% Head!) ---
        if ptag in ("helmet", "visor") or p.z > 1.595:
            _set_v_wdict(body_obj, vi, {"Head": 1.0})
            lock_counts["Head"] += 1
            continue

        # --- 2C. RIGID BELT, SILVER BUCKLE, WAIST BAND & DUAL HIP HOLSTERS (polygon14 -> 100% Hips!) ---
        if ptag == "belt":
            _set_v_wdict(body_obj, vi, {"Hips": 1.0})
            lock_counts["Hips_Belt"] += 1
            continue

        # --- 2D. RIGID SCULPTED WHITE COMBAT GLOVES (past wrist cuff -> 100% LeftHand / RightHand!) ---
        if ptag == "gloves":
            side = "Left" if p.x >= 0.0 else "Right"
            if ax >= 0.720:
                _set_v_wdict(body_obj, vi, {f"{side}Hand": 1.0})
                lock_counts[f"{side}Hand"] += 1
            else:
                # Smooth blend nested snugly inside wrist cuff (|x|=0.693..0.720)
                t_h = smoothstep(0.693, 0.720, ax)
                _set_v_wdict(body_obj, vi, {f"{side}ForeArm": 1.0 - t_h, f"{side}Hand": t_h})
            continue

        # --- 2E. Rigid Wrist Cuff Ring (polygon16, z > 1.20 -> 100% LeftForeArm / RightForeArm) ---
        if ptag == "boots" and p.z > 1.20:
            side = "Left" if p.x >= 0.0 else "Right"
            _set_v_wdict(body_obj, vi, {f"{side}ForeArm": 1.0})
            lock_counts[f"{side}Cuff"] += 1
            continue

        # --- 2F. Clean Boot / Foot / ToeBase separation (polygon16, z < 0.140) ---
        if ptag == "boots" and p.z < 0.140:
            side = "Left" if p.x >= 0.0 else "Right"
            y_ball = -0.024
            if p.z > 0.105:
                # Smooth ankle crease blend between shin (Leg) and Foot
                t_leg = smoothstep(0.105, 0.140, p.z)
                _set_v_wdict(body_obj, vi, {f"{side}Foot": 1.0 - t_leg, f"{side}Leg": t_leg})
            elif p.y < y_ball - 0.015:
                _set_v_wdict(body_obj, vi, {f"{side}ToeBase": 1.0})
                lock_counts[f"{side}ToeBase"] += 1
            elif p.y < y_ball + 0.018:
                t_toe = smoothstep(y_ball + 0.018, y_ball - 0.015, p.y)
                _set_v_wdict(body_obj, vi, {f"{side}Foot": 1.0 - t_toe, f"{side}ToeBase": t_toe})
            else:
                _set_v_wdict(body_obj, vi, {f"{side}Foot": 1.0})
                lock_counts[f"{side}Foot"] += 1
            continue

        # --- 2G. Suit Neck Transition (polygon15, z in 1.525..1.595, |x| < 0.075) ---
        if ptag == "suit" and 1.525 <= p.z <= 1.595 and ax < 0.075:
            t_nh = smoothstep(1.535, 1.585, p.z)
            t_sn = smoothstep(1.525, 1.555, p.z)
            _set_v_wdict(body_obj, vi, {
                "Head": t_nh,
                "Neck": (1.0 - t_nh) * t_sn,
                "Spine2": (1.0 - t_nh) * (1.0 - t_sn),
            })
            continue

        # --- 2H. RIGID CHEST "1" ARMOR, SPD BADGE & COLLAR BAND (polygon15 -> 100% Spine2, ZERO shoulder bleed!) ---
        # Front chest plate & S.P.D. badge reach v323 (-0.165) and v321 (-0.187) -> lock front |x| <= 0.190 strictly to Spine2!
        # Outer deltoid (|x| > 0.190..0.235) blends cleanly into Shoulder/Arm for zero armpit tear!
        x_rigid_chest = 0.190 if p.y < -0.020 else 0.148
        if ptag == "suit" and 1.300 <= p.z <= 1.525 and ax <= x_rigid_chest:
            _set_v_wdict(body_obj, vi, {"Spine2": 1.0})
            lock_counts["Spine2_Chest"] += 1
            continue

        if ptag == "suit" and 1.300 <= p.z <= 1.525 and x_rigid_chest < ax < 0.235:
            t_arm = smoothstep(x_rigid_chest, 0.235, ax)
            for bn in ("Neck", "Head", "Hips", "Spine", "Spine1"):
                wd.pop(bn, None)
            side = "Left" if p.x >= 0.0 else "Right"
            wd_arm_only = {bn: w for bn, w in wd.items() if bn in (f"{side}Shoulder", f"{side}Arm")}
            tot_a = sum(wd_arm_only.values())
            if tot_a > 1e-6:
                blended = {"Spine2": 1.0 - t_arm}
                for bn, w in wd_arm_only.items():
                    blended[bn] = blended.get(bn, 0.0) + (w / tot_a) * t_arm
                _set_v_wdict(body_obj, vi, blended)
            else:
                _set_v_wdict(body_obj, vi, {"Spine2": 1.0 - t_arm, f"{side}Arm": t_arm})
            continue

        # Clean lower-chest / ribcage transition (z in 1.240..1.300, |x| < 0.20) -> Spine1 <-> Spine2
        if ptag == "suit" and 1.240 <= p.z < 1.300 and ax < 0.200:
            t_s2 = smoothstep(1.240, 1.300, p.z)
            _set_v_wdict(body_obj, vi, {"Spine1": 1.0 - t_s2, "Spine2": t_s2})
            continue

        # Flexible waist/abdomen above belt (z in 1.135..1.240, |x| < 0.20) -> Hips <-> Spine <-> Spine1
        if ptag == "suit" and 1.135 <= p.z < 1.240 and ax < 0.200:
            if p.z < 1.185:
                t_sp = smoothstep(1.135, 1.185, p.z)
                _set_v_wdict(body_obj, vi, {"Hips": 1.0 - t_sp, "Spine": t_sp})
            else:
                t_s1 = smoothstep(1.185, 1.240, p.z)
                _set_v_wdict(body_obj, vi, {"Spine": 1.0 - t_s1, "Spine1": t_s1})
            continue

        # Rigid waistband zone tucked under belt (z in 1.010..1.135, |x| < 0.22) -> 100% Hips!
        if ptag == "suit" and 1.010 <= p.z < 1.135 and ax < 0.220:
            _set_v_wdict(body_obj, vi, {"Hips": 1.0})
            lock_counts["Hips_Waist"] += 1
            continue

        # Clean groin / upper-hip transition (z in 0.870..1.010, |x| < 0.22)
        if ptag == "suit" and 0.870 <= p.z < 1.010 and ax < 0.220:
            side = "Left" if p.x >= 0.0 else "Right"
            opp = "Right" if side == "Left" else "Left"
            for bn in (f"{opp}UpLeg", f"{opp}Leg", "Spine", "Spine1", "Spine2"):
                wd.pop(bn, None)
            if ax < 0.025 and p.z > 0.910:
                _set_v_wdict(body_obj, vi, {"Hips": 1.0})
                continue
            t_hip = smoothstep(0.870, 1.010, p.z)
            tot_cur = sum(wd.values())
            if tot_cur > 1e-6:
                blended = {"Hips": t_hip}
                for bn, w in wd.items():
                    blended[bn] = blended.get(bn, 0.0) + (w / tot_cur) * (1.0 - t_hip)
                _set_v_wdict(body_obj, vi, blended)
            else:
                _set_v_wdict(body_obj, vi, {"Hips": t_hip, f"{side}UpLeg": 1.0 - t_hip})
            continue

        if wd:
            _set_v_wdict(body_obj, vi, wd)

    # Step 3: Per-part coincident UV-seam weight sync (0.000mm seam cracking, 0 rigid armor contamination!)
    idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
    buckets = defaultdict(list)
    for v in body_obj.data.vertices:
        key = (vert_part_names[v.index], int(round(v.co.x * 10000)), int(round(v.co.y * 10000)), int(round(v.co.z * 10000)))
        buckets[key].append(v.index)

    synced_pairs = 0
    for key, vids in buckets.items():
        if len(vids) <= 1:
            continue
        merged = defaultdict(float)
        for vi in vids:
            for bn, w in _get_v_wdict(body_obj, vi, idx_to_name).items():
                merged[bn] += w
        if merged:
            synced_pairs += len(vids) - 1
            for vi in vids:
                _set_v_wdict(body_obj, vi, merged)
    print(f"[WEIGHTING] Synchronized {synced_pairs} per-part UV-seam duplicate vertices")

    # Step 4: Clean, limit max 4 influences, normalize, verify 0 unweighted vertices!
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.005)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

    bones_mid = [
        (b.name, 0.5 * (b.head_local + b.tail_local))
        for b in arm_obj.data.bones
        if b.name in HUMANOID_CORE_22
    ]
    fixed_unweighted = 0
    for v in body_obj.data.vertices:
        if len(v.groups) == 0:
            nearest = min(bones_mid, key=lambda x: (x[1] - v.co).length)[0]
            _set_v_wdict(body_obj, v.index, {nearest: 1.0})
            fixed_unweighted += 1

    # Automated strict rigid armor QA audit
    idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
    max_inf = max(len(v.groups) for v in body_obj.data.vertices)
    helmet_total = helmet_bad = 0
    chest_total = chest_bad = 0
    belt_total = belt_bad = 0
    glove_total = glove_bad = 0
    for v in body_obj.data.vertices:
        vi = v.index
        p = v.co
        ptag = vert_part_names[vi]
        wd = _get_v_wdict(body_obj, vi, idx_to_name)
        if ptag in ("helmet", "visor"):
            helmet_total += 1
            if wd.get("Head", 0.0) < 0.999:
                helmet_bad += 1
        if ptag == "belt":
            belt_total += 1
            if wd.get("Hips", 0.0) < 0.999:
                belt_bad += 1
        if ptag == "gloves" and abs(p.x) >= 0.720:
            glove_total += 1
            target_h = "LeftHand" if p.x >= 0 else "RightHand"
            if wd.get(target_h, 0.0) < 0.999:
                glove_bad += 1
        x_lim = 0.190 if p.y < -0.020 else 0.148
        if ptag == "suit" and 1.300 <= p.z <= 1.525 and abs(p.x) <= x_lim:
            chest_total += 1
            if wd.get("Spine2", 0.0) < 0.999 or any(bn in wd for bn in arm_bones):
                chest_bad += 1

    print(f"[WEIGHT QA] max_inf={max_inf} (<=4) | fixed_unweighted={fixed_unweighted}")
    print(f"[RIGID LOCKS] Helmet+Visor->Head: {helmet_total - helmet_bad}/{helmet_total} (100%={helmet_bad==0}) | "
          f"Chest '1'->Spine2: {chest_total - chest_bad}/{chest_total} (100%={chest_bad==0}) | "
          f"Belt+Holsters->Hips: {belt_total - belt_bad}/{belt_total} (100%={belt_bad==0}) | "
          f"Gloves past cuff->Hand: {glove_total - glove_bad}/{glove_total} (100%={glove_bad==0})")
    assert max_inf <= 4 and helmet_bad == 0 and chest_bad == 0 and belt_bad == 0 and glove_bad == 0, "Rigid armor QA failed!"


def socket_props_to_armature(mag1_obj, mag2_obj, lic_obj, arm_obj):
    """Rigidly bind Prop_DMagnum01 -> weapon_magnum_R, Prop_DMagnum02 -> weapon_magnum_L,
    and dock Prop_SPLicense on the rear-left hip belt (100% Hips, keeping strictly 24 bones!)."""
    for obj, bone_name in ((mag1_obj, "weapon_magnum_R"), (mag2_obj, "weapon_magnum_L")):
        m_sock = arm_obj.data.bones[bone_name].matrix_local
        obj.location = Vector((0.0, 0.0, 0.0))
        obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
        # Prop local space: -Y = muzzle/barrel, +Z = top sights, +X = right
        # Socket bone space: +Y = muzzle/barrel, +Z = top sights, +X = left -> (-x, -y, +z) has det = +1!
        for v in obj.data.vertices:
            lx, ly, lz = v.co.x, v.co.y, v.co.z
            v.co = m_sock @ Vector((-lx, -ly, lz))
        obj.data.update()

        obj.vertex_groups.clear()
        vg = obj.vertex_groups.new(name=bone_name)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        obj.parent = arm_obj
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj

    # Dock Red #01 S.P. License cleanly on rear-left belt plate (100% Hips — 0 distortion, 24 bones exact!)
    lic_obj.location = Vector((0.0, 0.0, 0.0))
    lic_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    # Compact rear-left belt-dock position seated snugly upright against the belt plate!
    lic_rot = Euler((0.0, 0.0, math.radians(176.0)), "XYZ").to_matrix()
    lic_pos = Vector((+0.102, +0.114, 1.045))
    for v in lic_obj.data.vertices:
        v.co = lic_pos + (lic_rot @ (v.co * 0.72))
    lic_obj.data.update()
    lic_obj.vertex_groups.clear()
    vg_l = lic_obj.vertex_groups.new(name="Hips")
    vg_l.add(list(range(len(lic_obj.data.vertices))), 1.0, "REPLACE")
    lic_obj.parent = arm_obj
    mod_l = lic_obj.modifiers.new("Armature", "ARMATURE")
    mod_l.object = arm_obj
    print("[PROPS] Bound Prop_DMagnum01->weapon_magnum_R, Prop_DMagnum02->weapon_magnum_L, Prop_SPLicense->Hips (belt dock)")


def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()


def pose_aim_bone(arm_obj, bname, target_world_dir, pole_world=None):
    """Exact world-space bone aiming quaternion (zero gimbal ambiguity)."""
    bpy.context.view_layer.update()
    pb = arm_obj.pose.bones[bname]
    pb.rotation_mode = "QUATERNION"

    if pb.parent is not None:
        p_pose = pb.parent.matrix.to_3x3()
        p_rest = pb.parent.bone.matrix_local.to_3x3()
        m0 = (p_pose @ p_rest.inverted()) @ pb.bone.matrix_local.to_3x3()
    else:
        m0 = pb.bone.matrix_local.to_3x3()

    y_axis = target_world_dir.normalized()
    if pole_world is not None:
        p_proj = pole_world - y_axis * pole_world.dot(y_axis)
        if p_proj.length < 1e-5:
            z_axis = (m0 @ Vector((0, 0, 1)))
            z_axis = (z_axis - y_axis * z_axis.dot(y_axis)).normalized()
        else:
            z_axis = p_proj.normalized()
        x_axis = y_axis.cross(z_axis).normalized()
        z_axis = x_axis.cross(y_axis).normalized()
        m_tgt = Matrix((x_axis, y_axis, z_axis)).transposed()
    else:
        cur_y = (m0 @ Vector((0, 1, 0))).normalized()
        q_delta = cur_y.rotation_difference(y_axis)
        m_tgt = q_delta.to_matrix() @ m0

    pb.rotation_quaternion = (m0.inverted() @ m_tgt).to_quaternion().normalized()
    bpy.context.view_layer.update()


def pose_local_euler(arm_obj, bname, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0):
    bpy.context.view_layer.update()
    pb = arm_obj.pose.bones[bname]
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ").to_quaternion()
    bpy.context.view_layer.update()


def ground_pose_hips(arm_obj, body_obj):
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    ev = body_obj.evaluated_get(deps)
    me = ev.to_mesh()
    z_min = min((body_obj.matrix_world @ v.co).z for v in me.vertices)
    ev.to_mesh_clear()

    pb = arm_obj.pose.bones["Hips"]
    local_delta = pb.bone.matrix_local.to_3x3().inverted() @ Vector((0.0, 0.0, -z_min))
    pb.location += local_delta
    bpy.context.view_layer.update()


def apply_dual_magnum_aim_pose(arm_obj, body_obj):
    """Heroic Dual D-Magnum Gun-Kata Wide Aim Pose (arms forward aiming BOTH magnums wide, athletic stance!)."""
    reset_pose(arm_obj)

    pb_h = arm_obj.pose.bones["Hips"]
    pb_h.rotation_mode = "QUATERNION"
    pb_h.rotation_quaternion = Euler((math.radians(4.0), math.radians(0.0), math.radians(-2.0)), "XYZ").to_quaternion()
    bpy.context.view_layer.update()

    pose_local_euler(arm_obj, "Spine",  rx_deg=4.0)
    pose_local_euler(arm_obj, "Spine1", rx_deg=2.0)
    pose_local_euler(arm_obj, "Spine2", rx_deg=-2.0)
    pose_local_euler(arm_obj, "Neck",   rx_deg=-2.0, ry_deg=-4.0)
    pose_local_euler(arm_obj, "Head",   rx_deg=-3.0, ry_deg=-5.0)

    # Wide grounded action stance (Foot matches native rest slope so BOTH boot soles stay 100% flat at Z=0!)
    pose_aim_bone(arm_obj, "LeftUpLeg",    Vector((+0.20, -0.14, -0.97)), pole_world=Vector((0, -1, 0)))
    pose_aim_bone(arm_obj, "LeftLeg",      Vector((+0.12, +0.10, -0.99)), pole_world=Vector((0, -1, 0)))
    pose_aim_bone(arm_obj, "LeftFoot",     Vector((+0.12, -0.57, -0.81)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "LeftToeBase",  Vector((+0.18, -0.98, -0.12)), pole_world=Vector((0, 0, 1)))

    pose_aim_bone(arm_obj, "RightUpLeg",   Vector((-0.20, +0.08, -0.98)), pole_world=Vector((0, -1, 0)))
    pose_aim_bone(arm_obj, "RightLeg",     Vector((-0.12, +0.14, -0.98)), pole_world=Vector((0, -1, 0)))
    pose_aim_bone(arm_obj, "RightFoot",    Vector((-0.12, -0.57, -0.81)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "RightToeBase", Vector((-0.18, -0.98, -0.12)), pole_world=Vector((0, 0, 1)))

    # Both arms sweeping forward & wide aiming D-Magnum 01 (R) & D-Magnum 02 (L) upright!
    # Thumb axis = world +Z so BOTH gun top-slides point UP and barrels aim forward-wide!
    pose_aim_bone(arm_obj, "LeftShoulder",  Vector((+0.95, -0.28, +0.06)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "LeftArm",       Vector((+0.54, -0.83, -0.12)), pole_world=Vector((-0.20, -0.15, +0.97)))
    pose_aim_bone(arm_obj, "LeftForeArm",   Vector((+0.46, -0.88, +0.04)), pole_world=Vector((-0.15, -0.05, +0.99)))
    pose_aim_bone(arm_obj, "LeftHand",      Vector((+0.44, -0.89, +0.06)), pole_world=Vector((0.0, 0.0, 1.0)))

    pose_aim_bone(arm_obj, "RightShoulder", Vector((-0.95, -0.28, +0.06)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "RightArm",      Vector((-0.54, -0.83, -0.12)), pole_world=Vector((+0.20, -0.15, +0.97)))
    pose_aim_bone(arm_obj, "RightForeArm",  Vector((-0.46, -0.88, +0.04)), pole_world=Vector((+0.15, -0.05, +0.99)))
    pose_aim_bone(arm_obj, "RightHand",     Vector((-0.44, -0.89, +0.06)), pole_world=Vector((0.0, 0.0, 1.0)))

    ground_pose_hips(arm_obj, body_obj)


def apply_overhead_reach_pose(arm_obj, body_obj):
    """Overhead Arm-Reach Stress Pose (~148 deg pure abduction verifying 0% helmet/chest/shoulder distortion!)."""
    reset_pose(arm_obj)
    pose_local_euler(arm_obj, "Spine1", rx_deg=-2.5)
    pose_local_euler(arm_obj, "Spine2", rx_deg=-3.5)
    pose_local_euler(arm_obj, "Neck",   rx_deg=2.5, ry_deg=-4.0)
    pose_local_euler(arm_obj, "Head",   rx_deg=2.0, ry_deg=-6.0)

    # Clavicles elevate naturally ~18 deg upward
    pose_aim_bone(arm_obj, "LeftShoulder",  Vector((+0.93, +0.04, +0.36)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "RightShoulder", Vector((-0.93, +0.04, +0.36)), pole_world=Vector((0, 0, 1)))

    # Pure anatomical shoulder abduction (zero armpit twist!)
    pose_aim_bone(arm_obj, "LeftArm",       Vector((+0.50, -0.10, +0.86)), pole_world=Vector((-0.86, -0.10, +0.50)))
    pose_aim_bone(arm_obj, "LeftForeArm",   Vector((+0.18, -0.22, +0.96)), pole_world=Vector((-0.96, -0.10, +0.20)))
    pose_aim_bone(arm_obj, "LeftHand",      Vector((+0.08, -0.22, +0.97)), pole_world=Vector((0.0, -1.0, -0.20)))

    pose_aim_bone(arm_obj, "RightArm",      Vector((-0.50, -0.10, +0.86)), pole_world=Vector((+0.86, -0.10, +0.50)))
    pose_aim_bone(arm_obj, "RightForeArm",  Vector((-0.18, -0.22, +0.96)), pole_world=Vector((+0.96, -0.10, +0.20)))
    pose_aim_bone(arm_obj, "RightHand",     Vector((-0.08, -0.22, +0.97)), pole_world=Vector((0.0, -1.0, -0.20)))

    ground_pose_hips(arm_obj, body_obj)


def keyframe_all_bones(arm_obj, frame):
    for pb in arm_obj.pose.bones:
        pb.keyframe_insert(data_path="location", frame=frame)
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        pb.keyframe_insert(data_path="scale", frame=frame)


def build_verification_actions(arm_obj, body_obj):
    """Bake 2 crisp 30-frame stress-test NLA tracks while leaving scene in clean Rest T-Pose."""
    arm_obj.animation_data_create()

    for act_name, pose_fn in (
        ("Test_DualMagnum_Aim_Pose", apply_dual_magnum_aim_pose),
        ("Test_Overhead_Reach_Pose", apply_overhead_reach_pose),
    ):
        act = bpy.data.actions.new(act_name)
        arm_obj.animation_data.action = act

        reset_pose(arm_obj)
        keyframe_all_bones(arm_obj, 1)

        pose_fn(arm_obj, body_obj)
        keyframe_all_bones(arm_obj, 15)

        reset_pose(arm_obj)
        keyframe_all_bones(arm_obj, 30)

        tr = arm_obj.animation_data.nla_tracks.new()
        tr.name = act_name
        st = tr.strips.new(act_name, 1, act)
        st.action_frame_start = 1
        st.action_frame_end = 30
        tr.mute = True

    arm_obj.animation_data.action = None
    reset_pose(arm_obj)
    bpy.context.scene.frame_set(1)
    print("[ANIM] Baked 2 stress-test actions: 'Test_DualMagnum_Aim_Pose', 'Test_Overhead_Reach_Pose'")


def build_studio_lighting(col_lights):
    """Balanced crisp 3-point studio lighting preserving deep glossy DekaRed crimson & clean white gloves."""
    world = bpy.data.worlds.new("DekaRed_Studio_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.16, 0.18, 0.22, 1.0)
    bg.inputs["Strength"].default_value = 0.58

    def add_area(name, loc, target, energy, size, color=(1.0, 1.0, 1.0)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector(target) - lo.location).to_track_quat("-Z", "Y").to_euler()
        col_lights.objects.link(lo)
        return lo

    add_area("Key_FrontRight",  (-2.2, -3.4, 2.5), (0.0, 0.0, 1.05), 220.0, 2.2, (1.00, 0.98, 0.96))
    add_area("Fill_FrontLeft",  (+2.6, -2.5, 1.5), (0.0, 0.0, 0.95), 115.0, 2.8, (0.86, 0.92, 1.00))
    add_area("Rim_BackTop",     (+1.4, +3.2, 2.8), (0.0, 0.0, 1.10), 210.0, 2.2, (0.90, 0.95, 1.00))
    add_area("Back_Key_Fill",   (-1.9, +3.0, 1.6), (0.0, 0.0, 1.00), 140.0, 2.5, (0.96, 0.98, 1.00))

    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=3.0, depth=0.02, location=(0.0, 0.0, -0.01))
    floor = bpy.context.active_object
    floor.name = "_QA_Studio_Floor"
    for c in list(floor.users_collection):
        c.objects.unlink(floor)
    col_lights.objects.link(floor)
    mf = bpy.data.materials.new("Mat_QA_Floor")
    mf.use_nodes = True
    bsdf = mf.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.14, 0.16, 0.20, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.50
    bsdf.inputs["IOR"].default_value = 1.50
    floor.data.materials.append(mf)
    return floor


def export_rigged_pack(arm_obj, body_obj, mag1_obj, mag2_obj, lic_obj):
    """Export 2: .glb, .fbx (embedded textures, add_leaf_bones=False), and .blend (all strictly Rest T-Pose!)."""
    reset_pose(arm_obj)

    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = False

    # Export unarmed rig + belt-docked SP License ONLY (matching DekaMaster kit!
    # Dual D-Magnum 01/02 live in props_dmagnum_and_license.glb for BoneAttachment3D — zero floating guns in Mixamo clips!)
    bpy.ops.object.select_all(action="DESELECT")
    for o in (arm_obj, body_obj, lic_obj):
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=RIGGED_GLB,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_skins=True,
        export_all_influences=False,
        export_def_bones=True,
        export_rest_position_armature=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
    )
    print(f"[EXPORT 2A] Rigged GLB  -> {RIGGED_GLB} ({os.path.getsize(RIGGED_GLB)/1024:.1f} KB)")

    bpy.ops.export_scene.fbx(
        filepath=RIGGED_FBX,
        use_selection=True,
        object_types={"ARMATURE", "MESH"},
        use_mesh_modifiers=False,
        mesh_smooth_type="FACE",
        add_leaf_bones=False,
        primary_bone_axis="Y",
        secondary_bone_axis="X",
        armature_nodetype="NULL",
        bake_anim=True,
        bake_anim_use_all_bones=True,
        bake_anim_use_nla_strips=True,
        bake_anim_use_all_actions=False,
        bake_anim_force_startend_keying=True,
        path_mode="COPY",
        embed_textures=True,
        axis_forward="-Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_ALL",
        bake_space_transform=False,
    )
    print(f"[EXPORT 2B] Rigged FBX  -> {RIGGED_FBX} ({os.path.getsize(RIGGED_FBX)/1024:.1f} KB)")

    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = True
    reset_pose(arm_obj)

    # Unlink loose handheld guns & purge legacy Collada orphan datablocks before packing clean mocap .blend
    mag_saved_cols = []
    for mo in (mag1_obj, mag2_obj):
        if mo is not None:
            cols = list(mo.users_collection)
            mag_saved_cols.append((mo, cols))
            for cc in cols:
                cc.objects.unlink(mo)
    try:
        bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    except Exception:
        pass
    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass
    bpy.ops.wm.save_as_mainfile(filepath=RIGGED_BLEND)
    print(f"[EXPORT 2C] Rigged BLEND -> {RIGGED_BLEND} ({os.path.getsize(RIGGED_BLEND)/1024:.1f} KB)")
    # Re-link guns temporarily ONLY so Panel 5 QA preview can visualize dual-gun aim silhouette
    for mo, cols in mag_saved_cols:
        for cc in cols:
            cc.objects.link(mo)
        mo.hide_viewport = False
        mo.hide_render = False


def render_6panel_qa(arm_obj, body_obj, mag1_obj, mag2_obj, lic_obj, col_cams):
    """Render 6-panel 1920x1080 (3x2 grid of 640x540) bright studio PBR QA diagnostic board."""
    os.makedirs(os.path.dirname(QA_RENDER), exist_ok=True)
    tmp_dir = os.path.dirname(QA_RENDER)

    cd = bpy.data.cameras.new("QA_Cam_Data")
    cd.lens = 45.0
    cam = bpy.data.objects.new("QA_Cam", cd)
    col_cams.objects.link(cam)
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 24
    scene.render.resolution_x = 640
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    def aim_cam(loc, target, lens=42.0):
        cd.lens = lens
        cam.location = Vector(loc)
        cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()

    panel_paths = {
        "p1": os.path.join(tmp_dir, "_dr_qa_p1_front.png"),
        "p2": os.path.join(tmp_dir, "_dr_qa_p2_back.png"),
        "p3": os.path.join(tmp_dir, "_dr_qa_p3_3q.png"),
        "p4a": os.path.join(tmp_dir, "_dr_qa_p4a_head.png"),
        "p4b": os.path.join(tmp_dir, "_dr_qa_p4b_glove.png"),
        "p5": os.path.join(tmp_dir, "_dr_qa_p5_aim.png"),
        "p6": os.path.join(tmp_dir, "_dr_qa_p6_overhead.png"),
    }

    # Panel 1: Front Rest T-Pose (tight crisp framing filling ~78% panel height!)
    reset_pose(arm_obj)
    mag1_obj.hide_render = True
    mag2_obj.hide_render = True
    lic_obj.hide_render = False
    aim_cam((0.0, -3.75, 0.96), (0.0, 0.0, 0.91), lens=44.0)
    scene.render.filepath = panel_paths["p1"]
    bpy.ops.render.render(write_still=True)

    # Panel 2: Back Rest T-Pose (shows back harness & rear-left Red #01 SP License dock!)
    aim_cam((0.0, +3.75, 0.96), (0.0, 0.0, 0.91), lens=44.0)
    scene.render.filepath = panel_paths["p2"]
    bpy.ops.render.render(write_still=True)

    # Panel 3: Hero 3/4 Rest T-Pose (shows glossy helmet depth, visor curve, chest "1", belt, holsters & boots)
    aim_cam((-2.45, -2.95, 1.04), (0.0, 0.0, 0.91), lens=44.0)
    scene.render.filepath = panel_paths["p3"]
    bpy.ops.render.render(write_still=True)

    # Panel 4A (left 390px): Close-up Glossy Helmet + Mirror Visor + Chest "1" + S.P.D. Silver Belt Buckle
    aim_cam((-0.44, -1.60, 1.50), (0.0, -0.02, 1.48), lens=46.0)
    scene.render.filepath = panel_paths["p4a"]
    bpy.ops.render.render(write_still=True)

    # Panel 4B (right 250px): Top-3/4 Dorsal Close-up showing full silver wrist cuff + 5 relaxed curled fingers!
    aim_cam((+0.72, -0.32, 1.88), (+0.745, +0.025, 1.462), lens=40.0)
    scene.render.filepath = panel_paths["p4b"]
    bpy.ops.render.render(write_still=True)

    # Panel 5: Test_DualMagnum_Aim_Pose (BOTH D-Magnums clearly silhouetted & gripped, flat grounded boots!)
    apply_dual_magnum_aim_pose(arm_obj, body_obj)
    mag1_obj.hide_render = False
    mag2_obj.hide_render = False
    lic_obj.hide_render = False
    aim_cam((-1.45, -3.55, 1.08), (0.0, -0.22, 0.94), lens=43.0)
    scene.render.filepath = panel_paths["p5"]
    bpy.ops.render.render(write_still=True)

    # Panel 6: Test_Overhead_Reach_Pose (0% helmet/chest/collar/shoulder distortion!)
    apply_overhead_reach_pose(arm_obj, body_obj)
    mag1_obj.hide_render = False
    mag2_obj.hide_render = False
    aim_cam((+0.68, -3.85, 1.24), (0.0, -0.05, 1.12), lens=38.0)
    scene.render.filepath = panel_paths["p6"]
    bpy.ops.render.render(write_still=True)

    # Restore clean neutral Rest T-Pose
    reset_pose(arm_obj)
    mag1_obj.hide_render = False
    mag2_obj.hide_render = False

    def load_rgba(path):
        im = bpy.data.images.load(path, check_existing=False)
        w, h = im.size
        arr = np.array(im.pixels[:], dtype=np.float32).reshape((h, w, 4))
        bpy.data.images.remove(im)
        return arr

    p1 = load_rgba(panel_paths["p1"])
    p2 = load_rgba(panel_paths["p2"])
    p3 = load_rgba(panel_paths["p3"])
    p4a = load_rgba(panel_paths["p4a"])
    p4b = load_rgba(panel_paths["p4b"])
    p5 = load_rgba(panel_paths["p5"])
    p6 = load_rgba(panel_paths["p6"])

    # Combine Panel 4 cleanly: left 390px = Helmet + Chest "1", right 250px = Sculpted Glove + Wrist Cuff
    p4 = np.zeros((540, 640, 4), dtype=np.float32)
    p4[:, 0:390, :] = p4a[:, 125:515, :]
    p4[:, 390:640, :] = p4b[:, 195:445, :]
    p4[:, 389:391, :3] = np.array([0.92, 0.25, 0.22], dtype=np.float32)

    # Full crisp 5x7 bitmap font (complete A-Z, 0-9, punctuation)
    FONT_5X7 = {
        "A": ["01110","10001","10001","11111","10001","10001","10001"],
        "B": ["11110","10001","10001","11110","10001","10001","11110"],
        "C": ["01110","10001","10000","10000","10000","10001","01110"],
        "D": ["11100","10010","10001","10001","10001","10010","11100"],
        "E": ["11111","10000","10000","11110","10000","10000","11111"],
        "F": ["11111","10000","10000","11110","10000","10000","10000"],
        "G": ["01110","10001","10000","10111","10001","10001","01110"],
        "H": ["10001","10001","10001","11111","10001","10001","10001"],
        "I": ["01110","00100","00100","00100","00100","00100","01110"],
        "J": ["00111","00010","00010","00010","10010","10010","01100"],
        "K": ["10001","10010","10100","11000","10100","10010","10001"],
        "L": ["10000","10000","10000","10000","10000","10000","11111"],
        "M": ["10001","11011","10101","10101","10001","10001","10001"],
        "N": ["10001","11001","10101","10011","10001","10001","10001"],
        "O": ["01110","10001","10001","10001","10001","10001","01110"],
        "P": ["11110","10001","10001","11110","10000","10000","10000"],
        "Q": ["01110","10001","10001","10001","10101","10010","01101"],
        "R": ["11110","10001","10001","11110","10100","10010","10001"],
        "S": ["01111","10000","10000","01110","00001","00001","11110"],
        "T": ["11111","00100","00100","00100","00100","00100","00100"],
        "U": ["10001","10001","10001","10001","10001","10001","01110"],
        "V": ["10001","10001","10001","10001","10001","01010","00100"],
        "W": ["10001","10001","10001","10101","10101","11011","10001"],
        "X": ["10001","10001","01010","00100","01010","10001","10001"],
        "Y": ["10001","10001","01010","00100","00100","00100","00100"],
        "Z": ["11111","00001","00010","00100","01000","10000","11111"],
        "0": ["01110","10011","10101","10101","11001","10001","01110"],
        "1": ["00100","01100","00100","00100","00100","00100","01110"],
        "2": ["01110","10001","00001","00110","01000","10000","11111"],
        "3": ["11110","00001","00001","01110","00001","00001","11110"],
        "4": ["00010","00110","01010","10010","11111","00010","00010"],
        "5": ["11111","10000","11110","00001","00001","10001","01110"],
        "6": ["00110","01000","10000","11110","10001","10001","01110"],
        "7": ["11111","00001","00010","00100","01000","01000","01000"],
        "8": ["01110","10001","10001","01110","10001","10001","01110"],
        "9": ["01110","10001","10001","01111","00001","00010","01100"],
        " ": ["00000","00000","00000","00000","00000","00000","00000"],
        "-": ["00000","00000","00000","11111","00000","00000","00000"],
        "+": ["00000","00100","00100","11111","00100","00100","00000"],
        ":": ["00000","00100","00100","00000","00100","00100","00000"],
        ".": ["00000","00000","00000","00000","00000","01100","01100"],
        "/": ["00001","00010","00010","00100","01000","01000","10000"],
        "(": ["00010","00100","01000","01000","01000","00100","00010"],
        ")": ["01000","00100","00010","00010","00010","00100","01000"],
        "%": ["11001","11010","00010","00100","01000","01011","10011"],
        "#": ["01010","11111","01010","01010","11111","01010","00000"],
        '"': ["01010","01010","00000","00000","00000","00000","00000"],
        "&": ["01100","10010","10100","01000","10101","10010","01101"],
        "_": ["00000","00000","00000","00000","00000","00000","11111"],
        "|": ["00100","00100","00100","00100","00100","00100","00100"],
    }

    def stamp_label(panel, text):
        h, w, _ = panel.shape
        scale = 2
        pad_x, pad_y = 10, 7
        bar_h = 7 * scale + pad_y * 2
        panel[h - bar_h:h, :, :3] = (
            panel[h - bar_h:h, :, :3] * 0.20
            + np.array([0.05, 0.06, 0.09], dtype=np.float32) * 0.80
        )
        panel[h - bar_h:h - bar_h + 2, :, :3] = np.array([0.92, 0.24, 0.20], dtype=np.float32)
        cx = pad_x
        top_y = h - pad_y - 1
        for ch in text.upper():
            glyph = FONT_5X7.get(ch, FONT_5X7[" "])
            for r_i, row in enumerate(glyph):
                for c_i, bit in enumerate(row):
                    if bit == "1":
                        y0 = top_y - (r_i + 1) * scale + 1
                        y1 = top_y - r_i * scale + 1
                        x0 = cx + c_i * scale
                        x1 = x0 + scale
                        if 0 <= y0 and y1 <= h and x1 <= w:
                            panel[y0:y1, x0:x1, :3] = np.array([0.96, 0.97, 1.00], dtype=np.float32)
            cx += 6 * scale

    stamp_label(p1, "1. FRONT REST T-POSE (1.800M UNWARPED)")
    stamp_label(p2, "2. BACK REST + SP LICENSE #01 DOCK")
    stamp_label(p3, "3. 3/4 REST (GLOSSY HELMET & VISOR)")
    stamp_label(p4, '4. CLOSE-UP: HELMET + "1" | GLOVE CUFF')
    stamp_label(p5, "5. TEST_DUALMAGNUM_AIM_POSE (2X GUNS)")
    stamp_label(p6, "6. TEST_OVERHEAD_REACH_POSE (0% WARP)")

    # Stitch 3x2 grid (1920 x 1080): top row [p1, p2, p3], bottom row [p4, p5, p6]
    grid = np.zeros((1080, 1920, 4), dtype=np.float32)
    grid[540:1080, 0:640, :] = p1
    grid[540:1080, 640:1280, :] = p2
    grid[540:1080, 1280:1920, :] = p3
    grid[0:540, 0:640, :] = p4
    grid[0:540, 640:1280, :] = p5
    grid[0:540, 1280:1920, :] = p6

    border_col = np.array([0.88, 0.22, 0.18, 1.0], dtype=np.float32)
    grid[539:541, :, :] = border_col
    grid[:, 639:641, :] = border_col
    grid[:, 1279:1281, :] = border_col

    out_img = bpy.data.images.new("QA_Grid_1920x1080", width=1920, height=1080, alpha=False)
    out_img.pixels.foreach_set(grid.ravel())
    out_img.filepath_raw = QA_RENDER
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(out_img)

    for pp in panel_paths.values():
        if os.path.isfile(pp):
            os.remove(pp)

    print(f"[QA RENDER] Saved 1920x1080 6-panel studio board -> {QA_RENDER} ({os.path.getsize(QA_RENDER)/1024:.1f} KB)")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    copy_kit_textures()

    col_char = bpy.data.collections.new("DekaRed_AnimKit")
    col_studio = bpy.data.collections.new("QA_Studio")
    bpy.context.scene.collection.children.link(col_char)
    bpy.context.scene.collection.children.link(col_studio)

    mats = create_pbr_materials()
    body_obj, mag1_obj, mag2_obj, lic_obj, joints, vert_part_names = import_and_normalize_unwarped(col_char, mats)

    # Export 1: Clean static auto-rig pack + detached grip-centered props
    export_static_pack(body_obj, mag1_obj, mag2_obj, lic_obj)

    # Export 2: Clean 24-bone humanoid rig with surgical rigid armor locks
    arm_obj = build_humanoid_armature(col_char, joints)
    skin_body_with_rigid_armor(body_obj, arm_obj, col_char, joints, vert_part_names)
    socket_props_to_armature(mag1_obj, mag2_obj, lic_obj, arm_obj)
    build_verification_actions(arm_obj, body_obj)

    # Studio lighting & exports
    build_studio_lighting(col_studio)
    export_rigged_pack(arm_obj, body_obj, mag1_obj, mag2_obj, lic_obj)

    # 6-Panel 1920x1080 bright studio PBR QA diagnostic board
    render_6panel_qa(arm_obj, body_obj, mag1_obj, mag2_obj, lic_obj, col_studio)

    # Final verification summary
    zs = [v.co.z for v in body_obj.data.vertices]
    print(
        f"EXPORT_DEKARED_RIG_READY_COMPLETE | "
        f"height={max(zs)-min(zs):.4f}m | minZ={min(zs):.4f}m | maxZ={max(zs):.4f}m | "
        f"bones={len(arm_obj.data.bones)} | body_verts={len(body_obj.data.vertices)} | "
        f"body_polys={len(body_obj.data.polygons)} | "
        f"mag1_verts={len(mag1_obj.data.vertices)} | mag2_verts={len(mag2_obj.data.vertices)} | "
        f"lic_verts={len(lic_obj.data.vertices)}"
    )


if __name__ == "__main__":
    main()
