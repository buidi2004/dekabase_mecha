#!/usr/bin/env python3
"""Build COMPLETE, film-accurate, real-mocap-driven DekaRed (#01 — Banban Akaza) live asset.

Reuses the proven unwarped T-pose calibrated world-space delta retargeting architecture from
`tools/build_dekamaster_real_mocap.py` and the clean unwarped Wii `ch05_re0.dae` loader + sculpted
white combat gloves from `tools/export_dekared_rig_ready.py`.

Strict Safety & Compatibility Rules:
  - NEVER modifies dekamaster.glb, dekamaster.blend, dekamaster_anim_kit/, or build_dekamaster_real_mocap.py.
  - Preserves existing `work/dekared_pre_mocap_backup.glb` (only creates if missing).
  - Keeps cockpit substring contract in `scripts/gameplay/dekaranger_robo_cockpit.gd:1095-1101`:
      * SM_Char_DekaRed_Body    (suit + boots + wrist cuffs, visible in cockpit)
      * SM_Char_DekaRed_Belt    (belt + buckle + dual hip holsters, visible in cockpit)
      * SM_Char_DekaRed_Gloves  (contains "Glove" -> hidden in cockpit for XR gloves!)
      * SM_Char_DekaRed_Helmet  (contains "Helmet" -> hidden in 1P cockpit!)
      * SM_Char_DekaRed_Visor   (contains "Visor" -> hidden in 1P cockpit!)
      * SM_Prop_DMagnum01       (contains "DMagnum" -> hidden in cockpit!)
      * SM_Prop_DMagnum02       (contains "DMagnum" -> hidden in cockpit!)
      * SM_Prop_SPLicense       (contains "SPLicense" -> hidden in cockpit; hinged lid!)
  - Exact 29-bone live-game skeleton ARM_DekaRed (23 core + 6 sockets; 0 unused finger bones).
  - Bakes ALL 38 unique real-mocap-driven `AN_DekaRed_*` clips at 30fps from Quaternius UAL +
    Bandai Namco Research Motion Dataset (15 BVH files across both mocap folders!).
  - Outputs:
      * assets/models/dekared.glb
      * blender/dekared.blend
      * exports/dekared_anim_kit/dekared_with_real_mocap.glb
      * /home/buidi/.gemini/antigravity/brain/75b4ef16-c96c-435a-9268-8ebbb06d9d23/dekared_real_mocap_blender_qa.png

Usage:
  /home/buidi/.local/bin/blender --background --python-exit-code 1 --python tools/build_dekared_real_mocap.py
"""

from __future__ import annotations

import json
import math
import os
import shutil
import struct
from collections import defaultdict
from typing import Callable, Dict, List, Optional, Sequence, Tuple

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
RAW_DAE = os.path.join(ROOT, "assets", "raw_imports", "dekared", "ch05_re0.dae")
TEX_SRC_DIR = os.path.join(ROOT, "assets", "textures", "dekared")

QUATERNIUS_GLTF = os.path.join(
    ROOT, "assets", "animations", "dekamaster_mocap", "quaternius", "AnimationLibrary_Godot_Standard.gltf"
)
BANDAI_DIRS = [
    os.path.join(ROOT, "assets", "animations", "dekamaster_mocap", "bandai_namco"),
    os.path.join(ROOT, "assets", "animations", "dekared_mocap", "bandai_namco"),
]

OUT_GLB = os.path.join(ROOT, "assets", "models", "dekared.glb")
OUT_BLEND = os.path.join(ROOT, "blender", "dekared.blend")
OUT_KIT_GLB = os.path.join(ROOT, "exports", "dekared_anim_kit", "dekared_with_real_mocap.glb")
BACKUP_GLB = os.path.join(ROOT, "work", "dekared_pre_mocap_backup.glb")
QA_PNG = "/home/buidi/.gemini/antigravity/brain/75b4ef16-c96c-435a-9268-8ebbb06d9d23/dekared_real_mocap_blender_qa.png"

TARGET_HEIGHT = 1.800
TARGET_FPS = 30.0
QUATERNIUS_FPS = 24.0
BANDAI_FPS = 30.0

# Relaxed tactical curl glove specs (adapted from tools/export_dekared_rig_ready.py)
FINGER_SPECS = [
    ("index",  +0.0265, 0.96, 0.0094, -0.0010, +0.0012),
    ("middle", +0.0088, 1.00, 0.0097,  0.0000, +0.0024),
    ("ring",   -0.0088, 0.95, 0.0092, -0.0018, +0.0010),
    ("pinky",  -0.0260, 0.80, 0.0084, -0.0052, -0.0012),
]
FINGER_L1, FINGER_L2, FINGER_L3 = 0.044, 0.029, 0.023

# Exact top-down hierarchy order for 22 core deforming body bones (plus root = 23 core)
BODY_CHAIN_ORDER: Tuple[str, ...] = (
    "pelvis",
    "spine_01",
    "spine_02",
    "chest",
    "neck",
    "head",
    "L_clavicle",
    "L_arm_upper",
    "L_arm_lower",
    "L_hand",
    "R_clavicle",
    "R_arm_upper",
    "R_arm_lower",
    "R_hand",
    "L_leg_upper",
    "L_leg_lower",
    "L_foot",
    "L_toe",
    "R_leg_upper",
    "R_leg_lower",
    "R_foot",
    "R_toe",
)

SOCKET_BONES_6: Tuple[str, ...] = (
    "weapon_holster_R",
    "weapon_holster_L",
    "weapon_magnum_R",
    "weapon_magnum_L",
    "weapon_license",
    "weapon_license_lid",
)

ALL_29_BONES: Tuple[str, ...] = (
    "root",
    *BODY_CHAIN_ORDER,
    *SOCKET_BONES_6,
)

# Official Wii ch05_re0.dae -> canonical 23-core names (for blending original weights)
DAE_TO_CORE = {
    "hips":       "pelvis",
    "spine":      "spine_01",
    "spine1":     "chest",
    "neck":       "neck",
    "head":       "head",
    "l_shoulder": "L_clavicle",
    "l_arm":      "L_arm_upper",
    "l_forearm":  "L_arm_lower",
    "l_hand":     "L_hand",
    "r_shoulder": "R_clavicle",
    "r_arm":      "R_arm_upper",
    "r_forearm":  "R_arm_lower",
    "r_hand":     "R_hand",
    "l_upleg":    "L_leg_upper",
    "l_leg":      "L_leg_lower",
    "l_foot":     "L_foot",
    "l_toebase":  "L_toe",
    "r_upleg":    "R_leg_upper",
    "r_leg":      "R_leg_lower",
    "r_foot":     "R_foot",
    "r_toebase":  "R_toe",
}

# Quaternius bone mapping (tgt -> src)
QUATERNIUS_MAP: Dict[str, str] = {
    "pelvis":      "DEF-hips",
    "spine_01":    "DEF-spine.001",
    "spine_02":    "DEF-spine.002",
    "chest":       "DEF-spine.003",
    "neck":        "DEF-neck",
    "head":        "DEF-head",
    "L_clavicle":  "DEF-shoulder.L",
    "L_arm_upper": "DEF-upper_arm.L",
    "L_arm_lower": "DEF-forearm.L",
    "L_hand":      "DEF-hand.L",
    "R_clavicle":  "DEF-shoulder.R",
    "R_arm_upper": "DEF-upper_arm.R",
    "R_arm_lower": "DEF-forearm.R",
    "R_hand":      "DEF-hand.R",
    "L_leg_upper": "DEF-thigh.L",
    "L_leg_lower": "DEF-shin.L",
    "L_foot":      "DEF-foot.L",
    "L_toe":       "DEF-toe.L",
    "R_leg_upper": "DEF-thigh.R",
    "R_leg_lower": "DEF-shin.R",
    "R_foot":      "DEF-foot.R",
    "R_toe":       "DEF-toe.R",
}

# Bandai Namco BVH bone mapping (tgt -> src; spine_02 interpolates Spine & Chest)
BANDAI_MAP: Dict[str, str] = {
    "pelvis":      "Hips",
    "spine_01":    "Spine",
    "chest":       "Chest",
    "neck":        "Neck",
    "head":        "Head",
    "L_clavicle":  "Shoulder_L",
    "L_arm_upper": "UpperArm_L",
    "L_arm_lower": "LowerArm_L",
    "L_hand":      "Hand_L",
    "R_clavicle":  "Shoulder_R",
    "R_arm_upper": "UpperArm_R",
    "R_arm_lower": "LowerArm_R",
    "R_hand":      "Hand_R",
    "L_leg_upper": "UpperLeg_L",
    "L_leg_lower": "LowerLeg_L",
    "L_foot":      "Foot_L",
    "L_toe":       "Toes_L",
    "R_leg_upper": "UpperLeg_R",
    "R_leg_lower": "LowerLeg_R",
    "R_foot":      "Foot_R",
}


def _ortho_basis(x_col: Sequence[float], y_col: Sequence[float], z_col: Sequence[float]) -> Matrix:
    vy = Vector(y_col).normalized()
    vz = Vector(z_col)
    vz = (vz - vy * vz.dot(vy)).normalized()
    vx = vy.cross(vz).normalized()
    if vx.dot(Vector(x_col)) < 0.0:
        vx = -vx
    vz = vx.cross(vy).normalized()
    return Matrix((vx, vy, vz)).transposed()


_FOOT_PITCH_Y = -0.77
_FOOT_PITCH_Z = -0.64
_TOE_PITCH_Y = -0.92
_TOE_PITCH_Z = -0.39

BANDAI_CANONICAL_T: Dict[str, Matrix] = {
    "Hips":       _ortho_basis(( 1, 0,  0), ( 0, 0,  1), ( 0, -1, 0)),
    "Spine":      _ortho_basis(( 0, 1,  0), ( 0, 0,  1), ( 1,  0, 0)),
    "Chest":      _ortho_basis(( 0, 1,  0), ( 0, 0,  1), ( 1,  0, 0)),
    "Neck":       _ortho_basis(( 0, 1,  0), ( 0, 0,  1), ( 1,  0, 0)),
    "Head":       _ortho_basis(( 0, 1,  0), ( 0, 0,  1), ( 1,  0, 0)),

    "Shoulder_L": _ortho_basis(( 0, 0, -1), ( 1, 0,  0), ( 0, -1, 0)),
    "UpperArm_L": _ortho_basis(( 0, 0, -1), ( 1, 0,  0), ( 0, -1, 0)),
    "LowerArm_L": _ortho_basis(( 0, 0, -1), ( 1, 0,  0), ( 0, -1, 0)),
    "Hand_L":     _ortho_basis(( 0, 0, -1), ( 1, 0,  0), ( 0, -1, 0)),

    "Shoulder_R": _ortho_basis(( 0, 0, -1), (-1, 0,  0), ( 0,  1, 0)),
    "UpperArm_R": _ortho_basis(( 0, 0, -1), (-1, 0,  0), ( 0,  1, 0)),
    "LowerArm_R": _ortho_basis(( 0, 0, -1), (-1, 0,  0), ( 0,  1, 0)),
    "Hand_R":     _ortho_basis(( 0, 0, -1), (-1, 0,  0), ( 0,  1, 0)),

    "UpperLeg_L": _ortho_basis((-1, 0,  0), ( 0, 0, -1), ( 0, -1, 0)),
    "LowerLeg_L": _ortho_basis((-1, 0,  0), ( 0, 0, -1), ( 0, -1, 0)),
    "Foot_L":     _ortho_basis((-1, 0,  0), ( 0, _FOOT_PITCH_Y, _FOOT_PITCH_Z), ( 0, -0.64,  0.77)),
    "Toes_L":     _ortho_basis((-1, 0,  0), ( 0, _TOE_PITCH_Y,  _TOE_PITCH_Z),  ( 0, -0.39,  0.92)),

    "UpperLeg_R": _ortho_basis(( 1, 0,  0), ( 0, 0, -1), ( 0,  1, 0)),
    "LowerLeg_R": _ortho_basis(( 1, 0,  0), ( 0, 0, -1), ( 0,  1, 0)),
    "Foot_R":     _ortho_basis(( 1, 0,  0), ( 0, _FOOT_PITCH_Y, _FOOT_PITCH_Z), ( 0,  0.64, -0.77)),
    "Toes_R":     _ortho_basis(( 1, 0,  0), ( 0, _TOE_PITCH_Y,  _TOE_PITCH_Z),  ( 0,  0.39, -0.92)),
}

R_ARM_BONES = ("R_clavicle", "R_arm_upper", "R_arm_lower", "R_hand")
L_ARM_BONES = ("L_clavicle", "L_arm_upper", "L_arm_lower", "L_hand")


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / max(1e-8, edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def ensure_backup():
    if os.path.isfile(OUT_GLB) and not os.path.isfile(BACKUP_GLB):
        os.makedirs(os.path.dirname(BACKUP_GLB), exist_ok=True)
        shutil.copy2(OUT_GLB, BACKUP_GLB)
        print(f"[BACKUP] Created -> {BACKUP_GLB}")
    elif os.path.isfile(BACKUP_GLB):
        print(f"[BACKUP] Verified existing -> {BACKUP_GLB} ({os.path.getsize(BACKUP_GLB)/1024:.1f} KB)")


def find_bvh_path(filename: str) -> str:
    for d in BANDAI_DIRS:
        p = os.path.join(d, filename)
        if os.path.isfile(p):
            return p
    raise FileNotFoundError(f"BVH file not found in {BANDAI_DIRS}: {filename}")


# ---------------------------------------------------------------------------
# 1. PBR Materials (glTF 2.0 ORM, IOR = 1.50, packed cleanly)
# ---------------------------------------------------------------------------

def get_or_create_gltf_ao_group():
    ng = bpy.data.node_groups.get("glTF Material Output")
    if ng is None:
        ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return ng


def create_pbr_materials():
    def load_img(fname, cs="sRGB"):
        p = os.path.join(TEX_SRC_DIR, fname)
        if not os.path.isfile(p):
            raise FileNotFoundError(f"Missing texture: {p}")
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

    def build_mat(
        name, alb_f=None, orm_f=None, nrm_f=None,
        base_color=(0.85, 0.12, 0.10, 1.0), metallic=0.0, roughness=0.42,
        coat=0.0, coat_rough=0.10, normal_strength=0.75,
        emit_color=None, emit_strength=0.0, spec_ior=0.52,
    ):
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
            emit_color=(1.0, 0.92, 0.85, 1.0), emit_strength=0.40, spec_ior=0.52,
        ),
    }


# ---------------------------------------------------------------------------
# 2. Clean Unwarped Geometry, Sculpted Curled White Gloves & Hinged Props
# ---------------------------------------------------------------------------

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


def build_sculpted_white_gloves(mat_glove, joints, cuff_info, col):
    """Build 1 clean pair of sculpted curled satin-white leather combat gloves snug inside wrist cuffs."""
    me = bpy.data.meshes.new("SM_Char_DekaRed_Gloves_Mesh")
    obj = bpy.data.objects.new("SM_Char_DekaRed_Gloves", me)
    obj.data.materials.append(mat_glove)
    col.objects.link(obj)

    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")

    for tag in ("L", "R"):
        sx = +1.0 if tag == "L" else -1.0
        p_wr = joints[f"{tag}_hand"]
        p_mcp = joints[f"{tag}_hand_end"]
        h_dir = Vector((sx, 0.0, 0.0))
        uy_th = Vector((0.0, -1.0, 0.0))
        ux_dors = Vector((0.0, 0.0, +1.0))

        p_wr_fit = Vector((p_wr.x, cuff_info[f"{tag}_cy"], cuff_info[f"{tag}_cz"]))

        # Palm base nests snugly inside native wrist cuff (|x|=0.695..0.720)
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

        # 4 sculpted 3-phalanx fingers with crisp tactical trigger/pistol curl
        for f_idx, (_, lat_f, len_sc, rad_f, mcp_drop, dors_arch) in enumerate(FINGER_SPECS):
            f_base = p_mcp + uy_th * lat_f + h_dir * mcp_drop + ux_dors * dors_arch
            l1, l2, l3 = FINGER_L1 * len_sc, FINGER_L2 * len_sc, FINGER_L3 * len_sc
            curl_gain = 1.18 + 0.16 * float(f_idx)
            splay_lat = lat_f * 0.06
            f_stations = [
                (-0.008,              rad_f * 1.15, 0.94, +0.0018),
                (+0.004,              rad_f * 1.06, 0.95, +0.0022),
                (l1 * 0.48,           rad_f * 0.95, 0.94, -0.0022 * curl_gain),
                (l1 * 0.88,           rad_f * 0.97, 0.98, -0.0072 * curl_gain),
                (l1,                  rad_f * 0.98, 1.00, -0.0095 * curl_gain),
                (l1 + l2 * 0.45,      rad_f * 0.86, 0.94, -0.0175 * curl_gain),
                (l1 + l2 * 0.88,      rad_f * 0.84, 0.96, -0.0255 * curl_gain),
                (l1 + l2,             rad_f * 0.82, 0.96, -0.0285 * curl_gain),
                (l1 + l2 + l3 * 0.68, rad_f * 0.72, 0.88, -0.0365 * curl_gain),
                (l1 + l2 + l3,        rad_f * 0.36, 0.76, -0.0410 * curl_gain),
            ]
            f_rings = []
            for sf_cur, rf_cur, flat_d, curl_drop in f_stations:
                t_f = max(0.0, sf_cur / max(1e-5, l1 + l2 + l3))
                # Curl hooks back slightly under palm for snug gun-grip wrap
                retract = 0.24 * t_f * t_f
                fc = f_base + h_dir * (sf_cur * (1.0 - retract)) + ux_dors * curl_drop + uy_th * (splay_lat * t_f)
                f_rings.append([
                    fc + ux_dors * (math.cos(2.0 * math.pi * k / 10.0) * rf_cur * flat_d)
                       + uy_th   * (math.sin(2.0 * math.pi * k / 10.0) * rf_cur)
                    for k in range(10)
                ])
            _add_loft(bm, f_rings, mat_idx=0)

        # Opposable curled thumb + thenar pad
        p_cmc = p_wr + h_dir * 0.024 + uy_th * 0.024 - ux_dors * 0.008
        t_dir = (h_dir * 0.70 + uy_th * 0.62 - ux_dors * 0.34).normalized()
        p_tmcp = p_cmc + t_dir * 0.036
        p_tipj = p_tmcp + t_dir * 0.029
        p_ttip = p_tipj + t_dir * 0.023
        ut_side = ux_dors.cross(t_dir).normalized()
        ut_dors = t_dir.cross(ut_side).normalized()
        lt1, lt2, lt3 = (p_tmcp - p_cmc).length, (p_tipj - p_tmcp).length, (p_ttip - p_tipj).length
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
    print(f"[GLOVES] SM_Char_DekaRed_Gloves: verts={len(me.vertices)} polys={len(me.polygons)}")
    return obj


def build_hinged_sp_license(mats, joints, col):
    """Build articulated Red #01 S.P. License (lower keypad -> weapon_license, hinged lid -> weapon_license_lid)."""
    me = bpy.data.meshes.new("SM_Prop_SPLicense_Mesh")
    obj = bpy.data.objects.new("SM_Prop_SPLicense", me)
    col.objects.link(obj)
    obj.data.materials.append(mats["license"])
    obj.data.materials.append(mats["lic_scr"])

    vg_base = obj.vertex_groups.new(name="weapon_license").index
    vg_lid = obj.vertex_groups.new(name="weapon_license_lid").index

    bm = bmesh.new()
    uv_lay = bm.loops.layers.uv.new("UVMap")
    dvert_lay = bm.verts.layers.deform.new()

    p0 = joints["license_head"]
    p1 = joints["license_tail"]  # == hinge center == weapon_license_lid head!
    w, t, h = 0.064, 0.015, 0.088

    def add_box_uv(center, dims, vg_i, mat_i, front_uv):
        ret = bmesh.ops.create_cube(bm, size=1.0)
        verts = ret["verts"]
        for v in verts:
            v.co = Vector((
                v.co.x * dims[0] + center.x,
                v.co.y * dims[1] + center.y,
                v.co.z * dims[2] + center.z,
            ))
            v[dvert_lay][vg_i] = 1.0
        for f in set(f for v in verts for f in v.link_faces):
            f.material_index = mat_i
            f.smooth = False
            n = f.normal
            u0, u1, v0, v1 = front_uv
            for lp in f.loops:
                if abs(n.y) > 0.5:
                    lx = (lp.vert.co.x - (center.x - dims[0] * 0.5)) / max(1e-5, dims[0])
                    lz = (lp.vert.co.z - (center.z - dims[2] * 0.5)) / max(1e-5, dims[2])
                    if n.y < 0:
                        lp[uv_lay].uv = (u0 + (u1 - u0) * lx, v0 + (v1 - v0) * lz)
                    else:
                        lp[uv_lay].uv = (u0 + (u1 - u0) * (1.0 - lx), v0 + (v1 - v0) * lz)
                else:
                    lp[uv_lay].uv = (0.06, 0.06)

    # Lower keypad/badge body (maps left half of sp_license_red.png: Red #01 + keypad)
    add_box_uv(p0 + Vector((0.0, 0.0, h * 0.5)), (w, t, h), vg_base, 0, front_uv=(0.02, 0.48, 0.02, 0.98))
    # Hinge barrel
    add_box_uv(p1, (w * 1.04, t * 1.15, 0.011), vg_base, 0, front_uv=(0.04, 0.14, 0.04, 0.14))
    # Upper hinged Judgement screen lid (starts open in rest pose; folded shut ~175 deg in holstered clips!)
    add_box_uv(p1 + Vector((0.0, -0.002, h * 0.5)), (w * 0.96, t * 0.80, h * 0.94), vg_lid, 1, front_uv=(0.52, 0.98, 0.02, 0.98))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.uv_layers[0].name = "UVMap"
    me.uv_layers[0].active = True
    me.uv_layers[0].active_render = True
    me.update()
    print(f"[PROP] SM_Prop_SPLicense: verts={len(me.vertices)} polys={len(me.polygons)} (hinged lid!)")
    return obj


def import_unwarped_dekared_parts(col, mats):
    """Import Wii ch05_re0.dae isotropically scaled to 1.8000m, drop 14 hand blobs, keep cockpit-safe meshes."""
    bpy.ops.wm.collada_import(filepath=RAW_DAE)
    bpy.context.view_layer.update()

    removed_hands = 0
    for i in range(14):
        o = bpy.data.objects.get(f"polygon{i}")
        if o:
            bpy.data.objects.remove(o, do_unlink=True)
            removed_hands += 1
    assert removed_hands == 14, f"Expected 14 removed Wii hand blobs, got {removed_hands}"

    body_part_names = ("polygon14", "polygon15", "polygon16", "polygon17", "polygon19")
    all_pts = []
    for pn in body_part_names:
        o = bpy.data.objects[pn]
        mw = o.matrix_world
        all_pts.extend([mw @ v.co for v in o.data.vertices])

    raw_zmin = min(p.z for p in all_pts)
    raw_zmax = max(p.z for p in all_pts)
    raw_xmin = min(p.x for p in all_pts)
    raw_xmax = max(p.x for p in all_pts)
    cx = 0.5 * (raw_xmin + raw_xmax)
    sc = TARGET_HEIGHT / (raw_zmax - raw_zmin)

    def norm_pt(p: Vector) -> Vector:
        return Vector(((p.x - cx) * sc, p.y * sc, (p.z - raw_zmin) * sc))

    # Native joint positions from ch05_re0.dae
    raw_arm = bpy.data.objects["Armature"]
    mw_arm = raw_arm.matrix_world.copy()
    dj = {b.name: norm_pt(mw_arm @ b.head_local) for b in raw_arm.data.bones}

    # Measure exact Dual D-Magnum holstered grip centers directly from polygon20!
    o20 = bpy.data.objects["polygon20"]
    mw20 = o20.matrix_world.copy()
    bm20 = bmesh.new()
    bm20.from_mesh(o20.data)
    bm20.transform(mw20)
    for v in bm20.verts:
        v.co = norm_pt(v.co)

    def measure_grip_center(pred):
        gp = [v.co for v in bm20.verts if pred(v.co.x)]
        grip_pts = [p for p in gp if p.y > 0.012 and p.z > 1.015]
        cx_g = sum(p.x for p in gp) / len(gp)
        cy_g = sum(p.y for p in grip_pts) / len(grip_pts)
        cz_g = sum(p.z for p in grip_pts) / len(grip_pts)
        return Vector((cx_g, cy_g, cz_g))

    hol_r_pos = measure_grip_center(lambda x: x < 0.0)
    hol_l_pos = measure_grip_center(lambda x: x > 0.0)
    print(f"[HOLSTERS] R_grip=({hol_r_pos.x:+.4f},{hol_r_pos.y:+.4f},{hol_r_pos.z:.4f}) | "
          f"L_grip=({hol_l_pos.x:+.4f},{hol_l_pos.y:+.4f},{hol_l_pos.z:.4f})")

    joints = {
        "root":         Vector((0.0, 0.0, 0.0)),
        "root_tail":    Vector((0.0, -0.350, 0.0)),

        "pelvis":       dj["hips"].copy(),
        "spine_01":     dj["spine"].copy(),
        "spine_02":     0.5 * (dj["spine"] + dj["spine1"]),
        "chest":        dj["spine1"].copy(),
        "neck":         dj["neck"].copy(),
        "head":         dj["head"].copy(),
        "head_top":     Vector((dj["head"].x, dj["head"].y, TARGET_HEIGHT)),

        "L_clavicle":   dj["l_shoulder"].copy(),
        "L_arm_upper":  dj["l_arm"].copy(),
        "L_arm_lower":  dj["l_forearm"].copy(),
        "L_hand":       dj["l_hand"].copy(),
        "L_hand_end":   dj["l_hand"] + Vector((+0.089, 0.0, 0.0)),

        "R_clavicle":   dj["r_shoulder"].copy(),
        "R_arm_upper":  dj["r_arm"].copy(),
        "R_arm_lower":  dj["r_forearm"].copy(),
        "R_hand":       dj["r_hand"].copy(),
        "R_hand_end":   dj["r_hand"] + Vector((-0.089, 0.0, 0.0)),

        "L_leg_upper":  dj["l_upleg"].copy(),
        "L_leg_lower":  dj["l_leg"].copy(),
        "L_foot":       dj["l_foot"].copy(),
        "L_toe":        dj["l_toebase"].copy(),
        "L_toe_end":    Vector((dj["l_toebase"].x, dj["l_toebase"].y - 0.0812, 0.0320)),

        "R_leg_upper":  dj["r_upleg"].copy(),
        "R_leg_lower":  dj["r_leg"].copy(),
        "R_foot":       dj["r_foot"].copy(),
        "R_toe":        dj["r_toebase"].copy(),
        "R_toe_end":    Vector((dj["r_toebase"].x, dj["r_toebase"].y - 0.0812, 0.0320)),

        # Exact holstered D-Magnum sockets (barrel points -Z down, top slide faces -Y forward!)
        "hol_r_head":   hol_r_pos.copy(),
        "hol_r_tail":   hol_r_pos + Vector((0.0, 0.0, -0.180)),
        "hol_l_head":   hol_l_pos.copy(),
        "hol_l_tail":   hol_l_pos + Vector((0.0, 0.0, -0.180)),

        # Rear-left belt SP License dock + hinged screen lid
        "license_head": Vector((+0.114, +0.112, 1.038)),
        "license_tail": Vector((+0.114, +0.112, 1.126)),
        "lid_tail":     Vector((+0.114, +0.112, 1.210)),
    }

    # Normalize each body part isotropically, preserving official DAE weights in vertex groups
    def prep_part(pname, new_name, mat_obj):
        o = bpy.data.objects[pname]
        mw = o.matrix_world.copy()
        o.parent = None
        for mod in list(o.modifiers):
            o.modifiers.remove(mod)
        o.matrix_world = Matrix.Identity(4)

        me = o.data
        vg_map_idx = {vg.index: vg.name for vg in o.vertex_groups}
        orig_ws = []
        for v in me.vertices:
            v.co = norm_pt(mw @ v.co)
            wd = {}
            for g in v.groups:
                old_bn = vg_map_idx.get(g.group, "")
                new_bn = DAE_TO_CORE.get(old_bn)
                if new_bn and g.weight > 1e-5:
                    wd[new_bn] = wd.get(new_bn, 0.0) + g.weight
            orig_ws.append(wd)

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

        o.vertex_groups.clear()
        for bn in BODY_CHAIN_ORDER:
            o.vertex_groups.new(name=bn)
        for vi, wd in enumerate(orig_ws):
            for bn, w in wd.items():
                o.vertex_groups[bn].add([vi], w, "REPLACE")

        o.name = new_name
        me.name = f"{new_name}_Mesh"
        for c in list(o.users_collection):
            c.objects.unlink(o)
        col.objects.link(o)
        return o

    o_belt = prep_part("polygon14", "SM_Char_DekaRed_Belt", mats["belt"])
    o_suit = prep_part("polygon15", "SM_Char_DekaRed_Suit_Tmp", mats["suit"])
    o_boots = prep_part("polygon16", "SM_Char_DekaRed_Boots_Tmp", mats["suit"])
    o_helmet = prep_part("polygon17", "SM_Char_DekaRed_Helmet", mats["helmet"])
    o_visor = prep_part("polygon19", "SM_Char_DekaRed_Visor", mats["visor"])

    # Measure native wrist cuff centroids from boots mesh before joining
    cuff_info = {}
    for side_tag, pred in (("L", lambda p: p.x > 0.69), ("R", lambda p: p.x < -0.69)):
        outer = [v.co for v in o_boots.data.vertices if v.co.z > 1.2 and pred(v.co)]
        cuff_info[f"{side_tag}_cy"] = sum(p.y for p in outer) / len(outer)
        cuff_info[f"{side_tag}_cz"] = sum(p.z for p in outer) / len(outer)

    # Tag suit vs boots cleanly before joining into ONE `SM_Char_DekaRed_Body`
    for o, tid in ((o_suit, 1), (o_boots, 2)):
        attr = o.data.attributes.new(name="_subtag", type="INT", domain="POINT")
        attr.data.foreach_set("value", [tid] * len(o.data.vertices))
    bpy.ops.object.select_all(action="DESELECT")
    o_suit.select_set(True)
    o_boots.select_set(True)
    bpy.context.view_layer.objects.active = o_suit
    bpy.ops.object.join()
    o_body = bpy.context.view_layer.objects.active
    o_body.name = "SM_Char_DekaRed_Body"
    o_body.data.name = "SM_Char_DekaRed_Body_Mesh"
    sub_attr = o_body.data.attributes["_subtag"]
    sub_vals = [0] * len(o_body.data.vertices)
    sub_attr.data.foreach_get("value", sub_vals)
    o_body.data.attributes.remove(sub_attr)
    body_subtags = ["suit" if t == 1 else "boots" for t in sub_vals]

    # Build 1 clean sculpted curled satin-white glove pair (separate mesh matching cockpit "Glove" rule!)
    o_gloves = build_sculpted_white_gloves(mats["glove"], joints, cuff_info, col)

    # Split polygon20 cleanly into SM_Prop_DMagnum01 (Right, X<0) & SM_Prop_DMagnum02 (Left, X>0)
    # Keep vertices in exact normalized world holstered pose until rigid bone-space skinning!
    def extract_magnum(obj_name, keep_pred):
        bm_g = bm20.copy()
        del_f = [f for f in bm_g.faces if not keep_pred(f.calc_center_median().x)]
        bmesh.ops.delete(bm_g, geom=del_f, context="FACES")
        loose = [v for v in bm_g.verts if not v.link_faces]
        if loose:
            bmesh.ops.delete(bm_g, geom=loose, context="VERTS")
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
        return og

    o_mag1 = extract_magnum("SM_Prop_DMagnum01", lambda x: x < 0.0)
    o_mag2 = extract_magnum("SM_Prop_DMagnum02", lambda x: x > 0.0)
    bm20.free()
    bpy.data.objects.remove(o20, do_unlink=True)
    bpy.data.objects.remove(raw_arm, do_unlink=True)

    # Build hinged Red #01 S.P. License
    o_lic = build_hinged_sp_license(mats, joints, col)

    # Purge ALL orphan Collada materials and images safely (avoids Blender 4.2 Collada refcount bug!)
    for m in list(bpy.data.materials):
        if m.name.startswith("ch05_") and m.users == 0:
            if m.use_nodes and m.node_tree:
                for nd in m.node_tree.nodes:
                    if nd.type == "TEX_IMAGE" and nd.image is not None:
                        nd.image = None
            bpy.data.materials.remove(m, do_unlink=True)
    for im in list(bpy.data.images):
        if im.name in (
            "ch05_re0.png", "ch05_re0_bump.png", "body_specular.png",
            "met_specular.png", "parts_specular.png", "wp05_re10_128.png",
        ) and im.users == 0:
            bpy.data.images.remove(im, do_unlink=True)
    for m in bpy.data.materials:
        if m.use_nodes:
            bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf and bsdf.inputs["IOR"].default_value <= 0.0:
                bsdf.inputs["IOR"].default_value = 1.50

    b_zs = [v.co.z for v in o_body.data.vertices] + [v.co.z for v in o_helmet.data.vertices]
    print(f"[IMPORT] 1.800m normalized Z=[{min(b_zs):.4f}, {max(b_zs):.4f}] | "
          f"body={len(o_body.data.vertices)}v helmet={len(o_helmet.data.vertices)}v "
          f"visor={len(o_visor.data.vertices)}v belt={len(o_belt.data.vertices)}v "
          f"gloves={len(o_gloves.data.vertices)}v mag1={len(o_mag1.data.vertices)}v "
          f"mag2={len(o_mag2.data.vertices)}v lic={len(o_lic.data.vertices)}v")
    parts = {
        "body": o_body,
        "belt": o_belt,
        "gloves": o_gloves,
        "helmet": o_helmet,
        "visor": o_visor,
        "mag1": o_mag1,
        "mag2": o_mag2,
        "lic": o_lic,
    }
    return parts, joints, body_subtags


# ---------------------------------------------------------------------------
# 3. Exact 29-Bone Live-Game Armature + 100% Rigid Armor Skinning
# ---------------------------------------------------------------------------

def build_live_game_armature(col, joints):
    # weapon_holster_R/L & weapon_magnum_R/L share exact holstered rest orientation:
    #   +Y = world (0, 0, -1) (barrel straight down in holster -> straight forward when aimed!)
    #   +Z = world (0, -1, 0) (top slide forward in holster -> UP when aimed!)
    #   +X = world (-1, 0, 0) (right side of gun!)
    specs = [
        ("root",               joints["root"],         joints["root_tail"],    None,             False, Vector((0, 0, 1)),  False),
        ("pelvis",             joints["pelvis"],       joints["spine_01"],     "root",           False, Vector((0, -1, 0)), True),
        ("spine_01",           joints["spine_01"],     joints["spine_02"],     "pelvis",         True,  Vector((0, -1, 0)), True),
        ("spine_02",           joints["spine_02"],     joints["chest"],        "spine_01",       True,  Vector((0, -1, 0)), True),
        ("chest",              joints["chest"],        joints["neck"],         "spine_02",       True,  Vector((0, -1, 0)), True),
        ("neck",               joints["neck"],         joints["head"],         "chest",          True,  Vector((0, -1, 0)), True),
        ("head",               joints["head"],         joints["head_top"],     "neck",           True,  Vector((0, -1, 0)), True),

        ("L_clavicle",         joints["L_clavicle"],   joints["L_arm_upper"],  "chest",          False, Vector((0, 0, 1)),  True),
        ("L_arm_upper",        joints["L_arm_upper"],  joints["L_arm_lower"],  "L_clavicle",     True,  Vector((0, 0, 1)),  True),
        ("L_arm_lower",        joints["L_arm_lower"],  joints["L_hand"],       "L_arm_upper",    True,  Vector((0, 0, 1)),  True),
        ("L_hand",             joints["L_hand"],       joints["L_hand_end"],   "L_arm_lower",    True,  Vector((0, 0, 1)),  True),

        ("R_clavicle",         joints["R_clavicle"],   joints["R_arm_upper"],  "chest",          False, Vector((0, 0, 1)),  True),
        ("R_arm_upper",        joints["R_arm_upper"],  joints["R_arm_lower"],  "R_clavicle",     True,  Vector((0, 0, 1)),  True),
        ("R_arm_lower",        joints["R_arm_lower"],  joints["R_hand"],       "R_arm_upper",    True,  Vector((0, 0, 1)),  True),
        ("R_hand",             joints["R_hand"],       joints["R_hand_end"],   "R_arm_lower",    True,  Vector((0, 0, 1)),  True),

        ("L_leg_upper",        joints["L_leg_upper"],  joints["L_leg_lower"],  "pelvis",         False, Vector((0, -1, 0)), True),
        ("L_leg_lower",        joints["L_leg_lower"],  joints["L_foot"],       "L_leg_upper",    True,  Vector((0, -1, 0)), True),
        ("L_foot",             joints["L_foot"],       joints["L_toe"],        "L_leg_lower",    True,  Vector((0, 0, 1)),  True),
        ("L_toe",              joints["L_toe"],        joints["L_toe_end"],    "L_foot",         True,  Vector((0, 0, 1)),  True),

        ("R_leg_upper",        joints["R_leg_upper"],  joints["R_leg_lower"],  "pelvis",         False, Vector((0, -1, 0)), True),
        ("R_leg_lower",        joints["R_leg_lower"],  joints["R_foot"],       "R_leg_upper",    True,  Vector((0, -1, 0)), True),
        ("R_foot",             joints["R_foot"],       joints["R_toe"],        "R_leg_lower",    True,  Vector((0, 0, 1)),  True),
        ("R_toe",              joints["R_toe"],        joints["R_toe_end"],    "R_foot",         True,  Vector((0, 0, 1)),  True),

        # 6 live-game weapon & license sockets
        ("weapon_holster_R",   joints["hol_r_head"],   joints["hol_r_tail"],   "pelvis",         False, Vector((0, -1, 0)), False),
        ("weapon_holster_L",   joints["hol_l_head"],   joints["hol_l_tail"],   "pelvis",         False, Vector((0, -1, 0)), False),
        ("weapon_magnum_R",    joints["hol_r_head"],   joints["hol_r_tail"],   "root",           False, Vector((0, -1, 0)), False),
        ("weapon_magnum_L",    joints["hol_l_head"],   joints["hol_l_tail"],   "root",           False, Vector((0, -1, 0)), False),
        ("weapon_license",     joints["license_head"], joints["license_tail"], "root",           False, Vector((0, -1, 0)), False),
        ("weapon_license_lid", joints["license_tail"], joints["lid_tail"],     "weapon_license", False, Vector((0, -1, 0)), False),
    ]

    arm_data = bpy.data.armatures.new("ARM_DekaRed_Data")
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new("ARM_DekaRed", arm_data)
    col.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    ebones = {}
    for name, head, tail, parent_name, connected, roll_vec, body_def in specs:
        eb = arm_data.edit_bones.new(name)
        eb.head = head.copy()
        eb.tail = tail.copy()
        if parent_name:
            eb.parent = ebones[parent_name]
            eb.use_connect = connected
        eb.align_roll(roll_vec)
        eb.use_deform = body_def
        ebones[name] = eb

    bpy.ops.object.mode_set(mode="OBJECT")
    arm_obj.show_in_front = True
    assert len(arm_data.bones) == 29, f"Expected 29 bones, got {len(arm_data.bones)}"
    print(f"[ARMATURE] Built ARM_DekaRed with {len(arm_data.bones)} bones (23 core + 6 sockets)")
    return arm_obj


def _get_v_wdict(obj, vi, idx_to_name):
    return {idx_to_name[g.group]: g.weight for g in obj.data.vertices[vi].groups if g.weight > 1e-5}


def _set_v_wdict(obj, vi, wdict):
    for vg in obj.vertex_groups:
        vg.remove([vi])
    tot = sum(w for w in wdict.values() if w > 1e-5)
    if tot > 1e-6:
        for bn, w in wdict.items():
            if w > 1e-5:
                vg = obj.vertex_groups.get(bn) or obj.vertex_groups.new(name=bn)
                vg.add([vi], w / tot, "REPLACE")


def skin_all_meshes_rigid(parts: dict, arm_obj, col, body_subtags: List[str]):
    """Skin SM_Char_DekaRed_Body with Bone-Heat+DAE blend + 100% rigid locks on armor/helmet/visor/belt/gloves/props."""
    o_body = parts["body"]
    o_belt = parts["belt"]
    o_gloves = parts["gloves"]
    o_helmet = parts["helmet"]
    o_visor = parts["visor"]
    o_mag1 = parts["mag1"]
    o_mag2 = parts["mag2"]
    o_lic = parts["lic"]

    # Snapshot original mapped DAE weights on body
    orig_idx = {vg.index: vg.name for vg in o_body.vertex_groups}
    fb_ws = [_get_v_wdict(o_body, vi, orig_idx) for vi in range(len(o_body.data.vertices))]

    # Welded temp proxy for seamless Bone-Heat across UV seams
    proxy_mesh = o_body.data.copy()
    proxy_obj = bpy.data.objects.new("_TMP_DR_PROXY", proxy_mesh)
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
    proxy_idx = {vg.index: vg.name for vg in proxy_obj.vertex_groups}

    o_body.vertex_groups.clear()
    for bn in BODY_CHAIN_ORDER:
        o_body.vertex_groups.new(name=bn)

    for vi, v in enumerate(o_body.data.vertices):
        _, p_idx, _ = kd.find(v.co)
        wd_bh = _get_v_wdict(proxy_obj, p_idx, proxy_idx)
        wd_fb = fb_ws[vi]
        if wd_bh and wd_fb:
            merged = defaultdict(float)
            for bn, w in wd_bh.items():
                merged[bn] += 0.50 * w
            for bn, w in wd_fb.items():
                merged[bn] += 0.50 * w
            _set_v_wdict(o_body, vi, merged)
        elif wd_bh:
            _set_v_wdict(o_body, vi, wd_bh)
        elif wd_fb:
            _set_v_wdict(o_body, vi, wd_fb)

    bpy.data.objects.remove(proxy_obj, do_unlink=True)
    bpy.data.meshes.remove(proxy_mesh, do_unlink=True)

    # Re-enable deform on ALL 29 bones so glTF exports weapon & holster sockets cleanly
    for b in arm_obj.data.bones:
        b.use_deform = True

    idx_to_name = {vg.index: vg.name for vg in o_body.vertex_groups}
    arm_bones = {
        "L_clavicle", "L_arm_upper", "L_arm_lower", "L_hand",
        "R_clavicle", "R_arm_upper", "R_arm_lower", "R_hand",
    }
    leg_hip_bones = {
        "pelvis",
        "L_leg_upper", "L_leg_lower", "L_foot", "L_toe",
        "R_leg_upper", "R_leg_lower", "R_foot", "R_toe",
    }
    torso_head_bones = {"spine_01", "spine_02", "chest", "neck", "head"}

    for v in o_body.data.vertices:
        vi = v.index
        p = v.co
        ax = abs(p.x)
        ptag = body_subtags[vi]
        wd = _get_v_wdict(o_body, vi, idx_to_name)

        # Cross-zone purge
        if ax < 0.240 and p.z < 1.240:
            for bn in arm_bones:
                wd.pop(bn, None)
        if ax > 0.260 and p.z > 0.850:
            for bn in leg_hip_bones:
                wd.pop(bn, None)
        if ax > 0.300 and p.z > 0.850:
            for bn in torso_head_bones:
                wd.pop(bn, None)

        # Rigid wrist cuff rings -> 100% arm_lower
        if ptag == "boots" and p.z > 1.20:
            side = "L" if p.x >= 0.0 else "R"
            _set_v_wdict(o_body, vi, {f"{side}_arm_lower": 1.0})
            continue

        # Clean Boot / Foot / Toe separation
        if ptag == "boots" and p.z < 0.140:
            side = "L" if p.x >= 0.0 else "R"
            y_ball = -0.024
            if p.z > 0.105:
                t_leg = smoothstep(0.105, 0.140, p.z)
                _set_v_wdict(o_body, vi, {f"{side}_foot": 1.0 - t_leg, f"{side}_leg_lower": t_leg})
            elif p.y < y_ball - 0.015:
                _set_v_wdict(o_body, vi, {f"{side}_toe": 1.0})
            elif p.y < y_ball + 0.018:
                t_toe = smoothstep(y_ball + 0.018, y_ball - 0.015, p.y)
                _set_v_wdict(o_body, vi, {f"{side}_foot": 1.0 - t_toe, f"{side}_toe": t_toe})
            else:
                _set_v_wdict(o_body, vi, {f"{side}_foot": 1.0})
            continue

        # Suit neck transition
        if ptag == "suit" and 1.525 <= p.z <= 1.595 and ax < 0.075:
            t_nh = smoothstep(1.535, 1.585, p.z)
            t_sn = smoothstep(1.525, 1.555, p.z)
            _set_v_wdict(o_body, vi, {
                "head": t_nh,
                "neck": (1.0 - t_nh) * t_sn,
                "chest": (1.0 - t_nh) * (1.0 - t_sn),
            })
            continue

        # RIGID CHEST "1" & SPD BADGE PLAQUE -> 100% chest (|x| <= 0.190 front!)
        x_rigid_chest = 0.190 if p.y < -0.020 else 0.148
        if ptag == "suit" and 1.300 <= p.z <= 1.525 and ax <= x_rigid_chest:
            _set_v_wdict(o_body, vi, {"chest": 1.0})
            continue

        if ptag == "suit" and 1.300 <= p.z <= 1.525 and x_rigid_chest < ax < 0.235:
            t_arm = smoothstep(x_rigid_chest, 0.235, ax)
            for bn in ("neck", "head", "pelvis", "spine_01", "spine_02"):
                wd.pop(bn, None)
            side = "L" if p.x >= 0.0 else "R"
            wd_arm_only = {bn: w for bn, w in wd.items() if bn in (f"{side}_clavicle", f"{side}_arm_upper")}
            tot_a = sum(wd_arm_only.values())
            if tot_a > 1e-6:
                blended = {"chest": 1.0 - t_arm}
                for bn, w in wd_arm_only.items():
                    blended[bn] = blended.get(bn, 0.0) + (w / tot_a) * t_arm
                _set_v_wdict(o_body, vi, blended)
            else:
                _set_v_wdict(o_body, vi, {"chest": 1.0 - t_arm, f"{side}_arm_upper": t_arm})
            continue

        # Ribcage & abdomen transitions
        if ptag == "suit" and 1.240 <= p.z < 1.300 and ax < 0.200:
            t_s2 = smoothstep(1.240, 1.300, p.z)
            _set_v_wdict(o_body, vi, {"spine_02": 1.0 - t_s2, "chest": t_s2})
            continue
        if ptag == "suit" and 1.135 <= p.z < 1.240 and ax < 0.200:
            if p.z < 1.185:
                t_sp = smoothstep(1.135, 1.185, p.z)
                _set_v_wdict(o_body, vi, {"pelvis": 1.0 - t_sp, "spine_01": t_sp})
            else:
                t_s1 = smoothstep(1.185, 1.240, p.z)
                _set_v_wdict(o_body, vi, {"spine_01": 1.0 - t_s1, "spine_02": t_s1})
            continue

        # Waistband tucked under belt -> 100% pelvis
        if ptag == "suit" and 1.010 <= p.z < 1.135 and ax < 0.220:
            _set_v_wdict(o_body, vi, {"pelvis": 1.0})
            continue

        # Groin / upper-hip blend
        if ptag == "suit" and 0.870 <= p.z < 1.010 and ax < 0.220:
            side = "L" if p.x >= 0.0 else "R"
            opp = "R" if side == "L" else "L"
            for bn in (f"{opp}_leg_upper", f"{opp}_leg_lower", "spine_01", "spine_02", "chest"):
                wd.pop(bn, None)
            if ax < 0.025 and p.z > 0.910:
                _set_v_wdict(o_body, vi, {"pelvis": 1.0})
                continue
            t_hip = smoothstep(0.870, 1.010, p.z)
            tot_cur = sum(wd.values())
            if tot_cur > 1e-6:
                blended = {"pelvis": t_hip}
                for bn, w in wd.items():
                    blended[bn] = blended.get(bn, 0.0) + (w / tot_cur) * (1.0 - t_hip)
                _set_v_wdict(o_body, vi, blended)
            else:
                _set_v_wdict(o_body, vi, {"pelvis": t_hip, f"{side}_leg_upper": 1.0 - t_hip})
            continue

        if wd:
            _set_v_wdict(o_body, vi, wd)

    # UV-seam weight sync on body
    idx_to_name = {vg.index: vg.name for vg in o_body.vertex_groups}
    buckets = defaultdict(list)
    for v in o_body.data.vertices:
        key = (body_subtags[v.index], int(round(v.co.x * 10000)), int(round(v.co.y * 10000)), int(round(v.co.z * 10000)))
        buckets[key].append(v.index)
    for vids in buckets.values():
        if len(vids) <= 1:
            continue
        merged = defaultdict(float)
        for vi in vids:
            for bn, w in _get_v_wdict(o_body, vi, idx_to_name).items():
                merged[bn] += w
        if merged:
            for vi in vids:
                _set_v_wdict(o_body, vi, merged)

    bpy.ops.object.select_all(action="DESELECT")
    o_body.select_set(True)
    bpy.context.view_layer.objects.active = o_body
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.005)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

    bones_mid = [(bn, 0.5 * (arm_obj.data.bones[bn].head_local + arm_obj.data.bones[bn].tail_local)) for bn in BODY_CHAIN_ORDER]
    for v in o_body.data.vertices:
        if len(v.groups) == 0:
            nearest = min(bones_mid, key=lambda x: (x[1] - v.co).length)[0]
            _set_v_wdict(o_body, v.index, {nearest: 1.0})

    def bind_rigid_single(obj, bname):
        obj.vertex_groups.clear()
        vg = obj.vertex_groups.new(name=bname)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        obj.parent = arm_obj
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj

    # 100% Rigid armor & props
    bind_rigid_single(o_belt, "pelvis")
    bind_rigid_single(o_helmet, "head")
    bind_rigid_single(o_visor, "head")
    # D-Magnums are ALREADY in exact normalized holstered world pose matching weapon_magnum_R/L rest bones!
    bind_rigid_single(o_mag1, "weapon_magnum_R")
    bind_rigid_single(o_mag2, "weapon_magnum_L")

    # Gloves: past wrist cuff (|x| >= 0.720) -> 100% L_hand / R_hand, inside cuff blends smoothly!
    o_gloves.vertex_groups.clear()
    for bn in ("L_arm_lower", "L_hand", "R_arm_lower", "R_hand"):
        o_gloves.vertex_groups.new(name=bn)
    for v in o_gloves.data.vertices:
        side = "L" if v.co.x >= 0.0 else "R"
        ax = abs(v.co.x)
        if ax >= 0.720:
            _set_v_wdict(o_gloves, v.index, {f"{side}_hand": 1.0})
        else:
            t_h = smoothstep(0.693, 0.720, ax)
            _set_v_wdict(o_gloves, v.index, {f"{side}_arm_lower": 1.0 - t_h, f"{side}_hand": t_h})
    o_gloves.parent = arm_obj
    mod_g = o_gloves.modifiers.new("Armature", "ARMATURE")
    mod_g.object = arm_obj

    # Parent body and SP License (SP License already carries weapon_license + weapon_license_lid weights!)
    o_body.parent = arm_obj
    mod_b = o_body.modifiers.new("Armature", "ARMATURE")
    mod_b.object = arm_obj

    o_lic.parent = arm_obj
    mod_l = o_lic.modifiers.new("Armature", "ARMATURE")
    mod_l.object = arm_obj

    # Strict QA assertion
    idx_to_name = {vg.index: vg.name for vg in o_body.vertex_groups}
    max_inf = max(len(v.groups) for v in o_body.data.vertices)
    chest_bad = 0
    for v in o_body.data.vertices:
        p = v.co
        x_lim = 0.190 if p.y < -0.020 else 0.148
        if body_subtags[v.index] == "suit" and 1.300 <= p.z <= 1.525 and abs(p.x) <= x_lim:
            wd = _get_v_wdict(o_body, v.index, idx_to_name)
            if wd.get("chest", 0.0) < 0.999 or any(bn in wd for bn in arm_bones):
                chest_bad += 1
    glove_bad = sum(
        1 for v in o_gloves.data.vertices
        if abs(v.co.x) >= 0.720 and max((g.weight for g in v.groups if o_gloves.vertex_groups[g.group].name == ("L_hand" if v.co.x >= 0 else "R_hand")), default=0.0) < 0.999
    )
    print(f"[WEIGHT QA] body max_inf={max_inf} | chest_leaks={chest_bad} | glove_leaks={glove_bad}")
    assert max_inf <= 4 and chest_bad == 0 and glove_bad == 0


# ---------------------------------------------------------------------------
# 4. Target T-Pose Calibration + Dual D-Magnum & SP License Grip Matrices
# ---------------------------------------------------------------------------

def build_target_calibration(arm_obj, joints):
    m_rest_4: Dict[str, Matrix] = {}
    m_rest_3: Dict[str, Matrix] = {}
    m_rest_rel_3: Dict[str, Matrix] = {}
    m_tgt_T: Dict[str, Matrix] = {}
    parents: Dict[str, Optional[str]] = {}

    for b in arm_obj.data.bones:
        m_rest_4[b.name] = b.matrix_local.copy()
        m_rest_3[b.name] = b.matrix_local.to_3x3().copy()
        parents[b.name] = b.parent.name if b.parent else None

    for bn in ALL_29_BONES:
        p = parents[bn]
        if p is not None:
            m_rest_rel_3[bn] = m_rest_3[p].inverted() @ m_rest_3[bn]
        else:
            m_rest_rel_3[bn] = m_rest_3[bn].copy()

    # Exact A/T -> canonical T-pose rotation (ch05_re0.dae is already pure T-pose; tiny <1 deg cleanup!)
    for bn in BODY_CHAIN_ORDER:
        b = arm_obj.data.bones[bn]
        rest_y = (b.tail_local - b.head_local).normalized()
        r_a2t = Matrix.Identity(3)
        if bn in ("L_clavicle", "L_arm_upper", "L_arm_lower", "L_hand"):
            r_a2t = rest_y.rotation_difference(Vector((+1.0, 0.0, 0.0))).to_matrix()
        elif bn in ("R_clavicle", "R_arm_upper", "R_arm_lower", "R_hand"):
            r_a2t = rest_y.rotation_difference(Vector((-1.0, 0.0, 0.0))).to_matrix()
        elif bn in ("L_leg_upper", "L_leg_lower", "R_leg_upper", "R_leg_lower"):
            r_a2t = rest_y.rotation_difference(Vector((0.0, 0.0, -1.0))).to_matrix()
        elif bn in ("L_foot", "R_foot", "L_toe", "R_toe"):
            horiz = Vector((rest_y.x, rest_y.y, 0.0))
            if horiz.length > 1e-4:
                yaw_err = math.atan2(horiz.x, -horiz.y)
                r_a2t = Matrix.Rotation(yaw_err, 3, "Z")
        m_tgt_T[bn] = r_a2t @ m_rest_3[bn]

    # Exact grip transforms for Dual D-Magnum 01 (R_hand) & D-Magnum 02 (L_hand) in T-pose!
    # Bone local axes of weapon_magnum_R/L:
    #   +Y = muzzle/barrel forward along fingers (-X for R, +X for L in T-pose)
    #   +Z = top slide/sights along thumb edge (-Y for BOTH hands in T-pose -> UP when aiming forward!)
    #   +X = right side of gun (+Y x +Z)
    def make_gun_in_hand(hand_name: str, is_left: bool) -> Matrix:
        sx = +1.0 if is_left else -1.0
        hp = arm_obj.data.bones[hand_name].head_local
        # Nestled squarely inside curled gloved palm (0.000mm floating gap!)
        grip_pos = Vector((hp.x + sx * 0.044, hp.y + 0.000, hp.z - 0.018))
        gy = Vector((sx, 0.0, 0.0))      # barrel forward along fingers
        gz = Vector((0.0, -1.0, 0.0))    # top sights along thumb (-Y in T-pose -> UP +Z when aiming!)
        gx = gy.cross(gz).normalized()
        gz = gx.cross(gy).normalized()
        mg = Matrix((gx, gy, gz)).transposed().to_4x4()
        mg.translation = grip_pos
        return m_rest_4[hand_name].inverted() @ mg

    m_mag_r_in_rh = make_gun_in_hand("R_hand", is_left=False)
    m_mag_l_in_lh = make_gun_in_hand("L_hand", is_left=True)

    # Holster rest transforms relative to pelvis
    m_hol_r_in_pel = m_rest_4["pelvis"].inverted() @ m_rest_4["weapon_holster_R"]
    m_hol_l_in_pel = m_rest_4["pelvis"].inverted() @ m_rest_4["weapon_holster_L"]

    # SP License in pelvis (belt dock) & in L_hand (presented upright facing forward!)
    m_lic_in_pel = m_rest_4["pelvis"].inverted() @ m_rest_4["weapon_license"]
    l_hp = arm_obj.data.bones["L_hand"].head_local
    l_pos = Vector((l_hp.x + 0.052, l_hp.y - 0.005, l_hp.z - 0.020))
    l_y = Vector((0.0, -1.0, 0.0))       # top hinge/lid along thumb edge
    l_z = Vector((+1.0, 0.0, 0.0))       # front badge/screen faces outward/forward
    l_x = l_y.cross(l_z).normalized()
    l_z = l_x.cross(l_y).normalized()
    m_lic_hand = Matrix((l_x, l_y, l_z)).transposed().to_4x4()
    m_lic_hand.translation = l_pos
    m_lic_in_lh = m_rest_4["L_hand"].inverted() @ m_lic_hand

    # Left arm lengths for analytical 2-bone IK during Hybrid Magnum combine!
    lh_palm_local = Vector((0.0, +0.052, -0.022))
    l1_arm = (arm_obj.data.bones["L_arm_lower"].head_local - arm_obj.data.bones["L_arm_upper"].head_local).length
    l2_arm = (arm_obj.data.bones["L_hand"].head_local - arm_obj.data.bones["L_arm_lower"].head_local).length

    return {
        "m_rest_4": m_rest_4,
        "m_rest_3": m_rest_3,
        "m_rest_rel_3": m_rest_rel_3,
        "m_tgt_T": m_tgt_T,
        "parents": parents,
        "m_mag_r_in_rh": m_mag_r_in_rh,
        "m_mag_l_in_lh": m_mag_l_in_lh,
        "m_hol_r_in_pel": m_hol_r_in_pel,
        "m_hol_l_in_pel": m_hol_l_in_pel,
        "m_lic_in_pel": m_lic_in_pel,
        "m_lic_in_lh": m_lic_in_lh,
        "lh_palm_local": lh_palm_local,
        "l1_arm": l1_arm,
        "l2_arm": l2_arm,
        "tgt_pelvis_z": joints["pelvis"].z,
    }


# ---------------------------------------------------------------------------
# 5. Mocap Sampling (Quaternius UAL + All Bandai Namco BVHs)
# ---------------------------------------------------------------------------

def _eval_bone_world_3x3(arm_obj, bname: str) -> Matrix:
    pb = arm_obj.pose.bones[bname]
    return (arm_obj.matrix_world @ pb.matrix).to_3x3().normalized()


def _eval_bone_world_head(arm_obj, bname: str) -> Vector:
    pb = arm_obj.pose.bones[bname]
    return arm_obj.matrix_world @ pb.head


def sample_quaternius_library() -> Tuple[Dict[str, List[dict]], float]:
    needed = {
        "Idle_Loop_Rig",
        "Walk_Loop_Rig",
        "Jog_Fwd_Loop_Rig",
        "Sprint_Loop_Rig",
        "Crouch_Idle_Loop_Rig",
        "Idle_Talking_Loop_Rig",
        "Interact_Rig",
        "Sitting_Idle_Loop_Rig",
        "Sitting_Talking_Loop_Rig",
        "Driving_Loop_Rig",
        "Pistol_Idle_Loop_Rig",
        "Pistol_Aim_Neutral_Rig",
        "Pistol_Aim_Down_Rig",
        "Pistol_Aim_Up_Rig",
        "Pistol_Reload_Rig",
        "Pistol_Shoot_Rig",
        "Punch_Enter_Rig",
        "Punch_Jab_Rig",
        "Punch_Cross_Rig",
        "Jump_Start_Rig",
        "Jump_Loop_Rig",
        "Jump_Land_Rig",
        "Roll_Rig",
        "Hit_Chest_Rig",
        "Spell_Simple_Enter_Rig",
        "Spell_Simple_Idle_Loop_Rig",
        "Spell_Simple_Shoot_Rig",
        "Spell_Simple_Exit_Rig",
    }

    before_objs = set(bpy.data.objects)
    before_acts = set(bpy.data.actions)
    before_meshes = set(bpy.data.meshes)
    before_arms = set(bpy.data.armatures)
    before_mats = set(bpy.data.materials)

    bpy.ops.import_scene.gltf(filepath=QUATERNIUS_GLTF)
    new_objs = [o for o in bpy.data.objects if o not in before_objs]
    rig = next(o for o in new_objs if o.type == "ARMATURE")
    src_rest_3 = {
        src_b: (rig.matrix_world.to_3x3() @ rig.data.bones[src_b].matrix_local.to_3x3()).normalized()
        for src_b in QUATERNIUS_MAP.values()
    }
    src_rest_inv = {k: m.inverted() for k, m in src_rest_3.items()}
    src_hip_rest_z = (rig.matrix_world @ rig.data.bones["DEF-hips"].head_local).z

    rig.animation_data_create()
    for tr in rig.animation_data.nla_tracks:
        tr.mute = True

    samples: Dict[str, List[dict]] = {}
    for aname in sorted(needed):
        act = bpy.data.actions.get(aname)
        if act is None:
            raise KeyError(f"Quaternius action missing: {aname}")
        rig.animation_data.action = act
        f0 = int(round(act.frame_range[0]))
        f1 = int(round(act.frame_range[1]))
        frames = []
        for f in range(f0, f1 + 1):
            bpy.context.scene.frame_set(f)
            bpy.context.view_layer.update()
            hip_pos = _eval_bone_world_head(rig, "DEF-hips")
            rots = {}
            for tgt_b, src_b in QUATERNIUS_MAP.items():
                m_pose = _eval_bone_world_3x3(rig, src_b)
                rots[tgt_b] = (m_pose @ src_rest_inv[src_b]).to_quaternion().normalized()
            frames.append({"hip": hip_pos.copy(), "rots": rots, "fps": QUATERNIUS_FPS})
        samples[aname] = frames

    for o in new_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        if a not in before_acts:
            bpy.data.actions.remove(a, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m not in before_meshes:
            bpy.data.meshes.remove(m, do_unlink=True)
    for ar in list(bpy.data.armatures):
        if ar not in before_arms:
            bpy.data.armatures.remove(ar, do_unlink=True)
    for mt in list(bpy.data.materials):
        if mt not in before_mats:
            bpy.data.materials.remove(mt, do_unlink=True)

    print(f"[MOCAP] Sampled {len(samples)} Quaternius clips (src_hip_rest_z={src_hip_rest_z:.4f}m)")
    return samples, src_hip_rest_z


def sample_bandai_bvh(filename: str, f_start: int, f_end: int) -> Tuple[List[dict], float]:
    path = find_bvh_path(filename)
    before_objs = set(bpy.data.objects)
    before_acts = set(bpy.data.actions)
    before_arms = set(bpy.data.armatures)

    bpy.ops.import_anim.bvh(filepath=path, global_scale=0.01, axis_forward="-Z", axis_up="Y")
    new_objs = [o for o in bpy.data.objects if o not in before_objs]
    arm = next(o for o in new_objs if o.type == "ARMATURE")
    act = arm.animation_data.action
    af0, af1 = int(round(act.frame_range[0])), int(round(act.frame_range[1]))
    f_start = max(af0, f_start)
    f_end = min(af1, f_end)

    src_hip_rest_z = 0.9399
    t_inv = {bn: m.inverted() for bn, m in BANDAI_CANONICAL_T.items()}

    frames = []
    for f in range(f_start, f_end + 1):
        bpy.context.scene.frame_set(f)
        bpy.context.view_layer.update()
        hip_pos = _eval_bone_world_head(arm, "Hips")
        rots: Dict[str, Quaternion] = {}
        for tgt_b, src_b in BANDAI_MAP.items():
            m_pose = _eval_bone_world_3x3(arm, src_b)
            rots[tgt_b] = (m_pose @ t_inv[src_b]).to_quaternion().normalized()
        q_s1 = rots["spine_01"]
        q_ch = rots["chest"]
        if q_s1.dot(q_ch) < 0.0:
            q_ch = -q_ch
        rots["spine_02"] = q_s1.slerp(q_ch, 0.5).normalized()
        rots["R_toe"] = rots["R_foot"].copy()
        frames.append({"hip": hip_pos.copy(), "rots": rots, "fps": BANDAI_FPS})

    for o in new_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        if a not in before_acts:
            bpy.data.actions.remove(a, do_unlink=True)
    for ar in list(bpy.data.armatures):
        if ar not in before_arms:
            bpy.data.armatures.remove(ar, do_unlink=True)

    return frames, src_hip_rest_z


# ---------------------------------------------------------------------------
# 6. Frame Utilities + Exact Sagittal Akimbo Mirroring
# ---------------------------------------------------------------------------

def _lerp_frame(f0: dict, f1: dict, t: float) -> dict:
    hip = f0["hip"].lerp(f1["hip"], t)
    rots = {}
    for bn in BODY_CHAIN_ORDER:
        q0 = f0["rots"][bn]
        q1 = f1["rots"][bn]
        if q0.dot(q1) < 0.0:
            q1 = -q1
        rots[bn] = q0.slerp(q1, t).normalized()
    return {"hip": hip, "rots": rots, "fps": TARGET_FPS}


def resample_frames(frames: List[dict], out_count: int, loop: bool = False) -> List[dict]:
    n = len(frames)
    if n == 0 or out_count <= 1:
        return [frames[0]] if frames else []
    res = []
    for i in range(out_count):
        u = (i / float(out_count - 1)) * (n - 1)
        idx0 = min(n - 1, int(math.floor(u)))
        idx1 = min(n - 1, idx0 + 1)
        res.append(_lerp_frame(frames[idx0], frames[idx1], u - idx0))
    if loop and len(res) >= 2:
        res[-1] = _lerp_frame(res[0], res[0], 0.0)
    return res


def splice_segments(segments: List[List[dict]], xfade: int = 4) -> List[dict]:
    if not segments:
        return []
    norm_segs = []
    for seg in segments:
        if not seg:
            continue
        x0, y0 = seg[0]["hip"].x, seg[0]["hip"].y
        norm_segs.append([
            {
                "hip": Vector((fr["hip"].x - x0, fr["hip"].y - y0, fr["hip"].z)),
                "rots": {k: v.copy() for k, v in fr["rots"].items()},
                "fps": fr.get("fps", TARGET_FPS),
            }
            for fr in seg
        ])
    out = list(norm_segs[0])
    for seg in norm_segs[1:]:
        k = min(xfade, len(out) - 1, len(seg) - 1)
        if k > 0:
            blended_tail = []
            for j in range(k):
                t = smoothstep(0.0, 1.0, (j + 1) / float(k + 1))
                blended_tail.append(_lerp_frame(out[len(out) - k + j], seg[j], t))
            out = out[:-k] + blended_tail + seg[k:]
        else:
            out.extend(seg)
    return out


def blend_bone_subset(base_frames: List[dict], over_frames: List[dict], bones: Sequence[str], weight: float = 1.0) -> List[dict]:
    n = len(base_frames)
    over_r = resample_frames(over_frames, n, loop=False)
    out = []
    for i in range(n):
        fr = {
            "hip": base_frames[i]["hip"].copy(),
            "rots": {k: v.copy() for k, v in base_frames[i]["rots"].items()},
            "fps": TARGET_FPS,
        }
        for bn in bones:
            q0 = fr["rots"][bn]
            q1 = over_r[i]["rots"][bn]
            if q0.dot(q1) < 0.0:
                q1 = -q1
            fr["rots"][bn] = q0.slerp(q1, weight).normalized()
        out.append(fr)
    return out


def _mirror_q_yz(q: Quaternion) -> Quaternion:
    """Exact sagittal-plane (X -> -X) mirror of world-space delta quaternion: (w, x, -y, -z)."""
    return Quaternion((q.w, q.x, -q.y, -q.z)).normalized()


def make_akimbo_mirror(frames: List[dict], phase_shift: int = 0, weight: float = 1.0) -> List[dict]:
    """Mirror right pistol arm (R_clavicle..R_hand) cleanly onto left arm (L_clavicle..L_hand) for Dual Akimbo!"""
    n = len(frames)
    out = []
    pairs = list(zip(R_ARM_BONES, L_ARM_BONES))
    for i in range(n):
        src_i = (i + phase_shift) % n
        rots = {k: v.copy() for k, v in frames[i]["rots"].items()}
        for r_bn, l_bn in pairs:
            q_mir = _mirror_q_yz(frames[src_i]["rots"][r_bn])
            if weight >= 0.999:
                rots[l_bn] = q_mir
            else:
                q0 = rots[l_bn]
                if q0.dot(q_mir) < 0.0:
                    q_mir = -q_mir
                rots[l_bn] = q0.slerp(q_mir, weight).normalized()
        out.append({"hip": frames[i]["hip"].copy(), "rots": rots, "fps": TARGET_FPS})
    return out


def apply_world_delta_overlay(frames: List[dict], bone_deltas_fn: Callable[[float], Dict[str, Quaternion]]) -> List[dict]:
    n = len(frames)
    out = []
    for i, fr in enumerate(frames):
        t = i / max(1.0, float(n - 1))
        rots = {k: v.copy() for k, v in fr["rots"].items()}
        ov = bone_deltas_fn(t)
        for bn, q_add in ov.items():
            if bn in rots:
                rots[bn] = (q_add @ rots[bn]).normalized()
        out.append({"hip": fr["hip"].copy(), "rots": rots, "fps": TARGET_FPS})
    return out


def q_euler_deg(rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> Quaternion:
    return Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ").to_quaternion()


def make_neutral_aim_pose(q_src: List[dict], pitch_x_deg: float = 0.0, yaw_r: float = -6.0, yaw_l: float = +6.0) -> List[dict]:
    """Ensure dual-wielding guns aim razor forward along -Y (with optional pitch/yaw spreads)."""
    # Use clean mirrored arm deltas over mocap base stance so legs/torso breathe naturally from real mocap!
    ak = make_akimbo_mirror(q_src, phase_shift=0, weight=1.0)
    return apply_world_delta_overlay(
        ak,
        lambda t: {
            "R_arm_upper": q_euler_deg(rx=pitch_x_deg, rz=yaw_r),
            "R_hand": q_euler_deg(rx=pitch_x_deg * 0.2),
            "L_arm_upper": q_euler_deg(rx=pitch_x_deg, rz=yaw_l),
            "L_hand": q_euler_deg(rx=pitch_x_deg * 0.2),
        },
    )


def build_direct_aim_arm_delta(
    arm_obj,
    cal: dict,
    dir_world: Vector,
    is_left: bool,
    up_hint: Vector = Vector((0.0, 0.0, 1.0)),
    elbow_out: float = 0.22,
    elbow_down: float = 0.28,
) -> Dict[str, Quaternion]:
    """Compute crisp 2-segment world-space deltas from T-pose:
    upper arm opens slightly outward/down for natural athletic elbow bend (never straight sticks
    or crossing the chin!), while forearm + hand lock razor-straight onto `dir_world` with sights UP!
    """
    sx = +1.0 if is_left else -1.0
    pfx = "L" if is_left else "R"
    t_axis = Vector((sx, 0.0, 0.0))

    def _orient_with_up(u_vec: Vector, up_vec: Vector) -> Quaternion:
        u = u_vec.normalized()
        qa = t_axis.rotation_difference(u)
        sights_after = (qa @ Vector((0.0, -1.0, 0.0))).normalized()
        up_p = up_vec - u * up_vec.dot(u)
        if up_p.length > 1e-4:
            up_p.normalize()
            return (sights_after.rotation_difference(up_p) @ qa).normalized()
        return qa.normalized()

    u_hand = dir_world.normalized()
    q_fore = _orient_with_up(u_hand, up_hint)

    # Upper arm angles outward (sx * elbow_out) and slightly down (-elbow_down) before bending into target aim!
    u_upper = (u_hand + Vector((sx * elbow_out, +0.06 * (abs(elbow_out) + abs(elbow_down)), -elbow_down))).normalized()
    q_upper = _orient_with_up(u_upper, up_hint)
    return {
        f"{pfx}_arm_upper": q_upper,
        f"{pfx}_arm_lower": q_fore,
        f"{pfx}_hand": q_fore,
    }


def square_torso_to_forward(frames: List[dict], ref_frames: List[dict], weight: float = 0.72) -> List[dict]:
    """Blend bladed 1-hand pistol torso twist back toward balanced Akimbo front-facing stance."""
    torso_bones = ("spine_01", "spine_02", "chest", "neck", "head")
    return blend_bone_subset(frames, ref_frames, torso_bones, weight=weight)


def apply_direct_aim_arms(
    frames: List[dict],
    arm_obj,
    cal: dict,
    r_dir_fn: Callable[[float], Vector],
    l_dir_fn: Callable[[float], Vector],
    r_up_fn: Optional[Callable[[float], Vector]] = None,
    l_up_fn: Optional[Callable[[float], Vector]] = None,
    blend_fn: Optional[Callable[[float], float]] = None,
    elbow_bend_deg: float = 16.0,
) -> List[dict]:
    """Blend natural 2-segment bent-elbow Akimbo gun-aiming vectors (sights strictly UP!) onto mocap body."""
    n = len(frames)
    out = []
    # Map scalar elbow_bend_deg cleanly into outward/downward upper-arm bend ratios
    k = max(0.0, min(1.5, elbow_bend_deg / 18.0))
    el_out = 0.24 * k
    el_down = 0.30 * k
    for i, fr in enumerate(frames):
        t = i / max(1.0, float(n - 1))
        w = 1.0 if blend_fn is None else blend_fn(t)
        rots = {k_b: v.copy() for k_b, v in fr["rots"].items()}
        if w > 1e-4:
            ru = r_up_fn(t) if r_up_fn else Vector((0.0, 0.0, 1.0))
            lu = l_up_fn(t) if l_up_fn else Vector((0.0, 0.0, 1.0))
            dr = build_direct_aim_arm_delta(arm_obj, cal, r_dir_fn(t), is_left=False, up_hint=ru, elbow_out=el_out, elbow_down=el_down)
            dl = build_direct_aim_arm_delta(arm_obj, cal, l_dir_fn(t), is_left=True, up_hint=lu, elbow_out=el_out, elbow_down=el_down)
            for bn, q_tgt in {**dr, **dl}.items():
                q0 = rots[bn]
                q1 = q_tgt
                if q0.dot(q1) < 0.0:
                    q1 = -q1
                rots[bn] = q0.slerp(q1, w).normalized()
        out.append({"hip": fr["hip"].copy(), "rots": rots, "fps": TARGET_FPS})
    return out


# ---------------------------------------------------------------------------
# 7. Bake Clips to NLA (with Exact Weapon Sync, Hybrid Combine & Lid Flip!)
# ---------------------------------------------------------------------------

def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()


def _slerp_mat4(m0: Matrix, m1: Matrix, t: float) -> Matrix:
    l0, q0, _ = m0.decompose()
    l1, q1, _ = m1.decompose()
    if q0.dot(q1) < 0.0:
        q1 = -q1
    l = l0.lerp(l1, t)
    q = q0.slerp(q1, t).normalized()
    res = q.to_matrix().to_4x4()
    res.translation = l
    return res


def _set_pose_bone_world_matrix(arm_obj, cal, bname: str, m_world_4: Matrix, prev_q: Dict[str, Quaternion]):
    pb = arm_obj.pose.bones[bname]
    pb.rotation_mode = "QUATERNION"
    p_name = cal["parents"][bname]
    if p_name is not None:
        m_p_pose = arm_obj.pose.bones[p_name].matrix
        m_p_rest = cal["m_rest_4"][p_name]
        m_rel_rest = m_p_rest.inverted() @ cal["m_rest_4"][bname]
        m_basis = (m_p_pose @ m_rel_rest).inverted() @ m_world_4
    else:
        m_basis = cal["m_rest_4"][bname].inverted() @ m_world_4
    loc, rot, _ = m_basis.decompose()
    rot = rot.normalized()
    if bname in prev_q and rot.dot(prev_q[bname]) < 0.0:
        rot = -rot
    prev_q[bname] = rot.copy()
    pb.location = loc
    pb.rotation_quaternion = rot
    pb.scale = Vector((1.0, 1.0, 1.0))


def _solve_left_arm_support_ik(arm_obj, cal: dict, target_palm_w: Vector, prev_q: Dict[str, Quaternion]):
    """2-bone analytical IK pulling L_hand palm directly under the combined Hybrid Magnum barrel."""
    pb_u = arm_obj.pose.bones["L_arm_upper"]
    pb_l = arm_obj.pose.bones["L_arm_lower"]
    pb_h = arm_obj.pose.bones["L_hand"]

    m_h_cur = pb_h.matrix.to_3x3().normalized()
    wrist_target = target_palm_w - (m_h_cur @ cal["lh_palm_local"])
    l1, l2 = cal["l1_arm"], cal["l2_arm"]
    s_pos = pb_u.head.copy()
    e_fk = pb_l.head.copy()

    to_w = wrist_target - s_pos
    dist = to_w.length
    min_d = max(0.08, abs(l1 - l2) + 0.02)
    max_d = max(min_d + 0.01, l1 + l2 - 0.015)
    if dist < 1e-5:
        return
    u_dir = to_w / dist
    d_c = max(min_d, min(max_d, dist))

    pole_vec = e_fk - s_pos
    pole_perp = pole_vec - u_dir * pole_vec.dot(u_dir)
    if pole_perp.length < 1e-4:
        pole_perp = Vector((0.6, 0.2, -0.75))
        pole_perp = pole_perp - u_dir * pole_perp.dot(u_dir)
    pole_perp.normalize()

    cos_a = max(-1.0, min(1.0, (l1 * l1 + d_c * d_c - l2 * l2) / (2.0 * l1 * d_c)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    e_pos = s_pos + u_dir * (l1 * cos_a) + pole_perp * (l1 * sin_a)
    w_pos = s_pos + u_dir * d_c

    def _apply_dir(bname: str, new_y_dir: Vector):
        pb = arm_obj.pose.bones[bname]
        m_cur = pb.matrix.to_3x3().normalized()
        y_cur = m_cur.col[1].normalized()
        r_w = y_cur.rotation_difference(new_y_dir.normalized()).to_matrix()
        m_des = (r_w @ m_cur).normalized()
        p_name = cal["parents"][bname]
        m_p_pose = arm_obj.pose.bones[p_name].matrix.to_3x3().normalized()
        m_expected = m_p_pose @ cal["m_rest_rel_3"][bname]
        q = (m_expected.inverted() @ m_des).to_quaternion().normalized()
        if bname in prev_q and q.dot(prev_q[bname]) < 0.0:
            q = -q
        prev_q[bname] = q.copy()
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = q
        bpy.context.view_layer.update()

    _apply_dir("L_arm_upper", e_pos - s_pos)
    _apply_dir("L_arm_lower", w_pos - e_pos)


def bake_clip_to_nla(
    arm_obj,
    body_obj,
    cal: dict,
    clip_name: str,
    frames: List[dict],
    src_hip_rest_z: float,
    *,
    gun_mode: str = "holster",         # "holster" | "hand" | "draw" | "victory_holster" | "hybrid" | "flourish"
    license_mode: str = "holster",     # "holster" | "present"
    ground_mode: str = "plant",        # "plant" | "air_clamp" | "seated"
    xy_sway_clamp: float = 0.05,
    spin_deg_fn: Optional[Callable[[float], float]] = None,
    air_arc_fn: Optional[Callable[[float], float]] = None,
    recoil_r_fn: Optional[Callable[[float], float]] = None,
    recoil_l_fn: Optional[Callable[[float], float]] = None,
    seated_target_pelvis_z: float = 0.56,
    seated_target_pelvis_y: float = -0.08,
):
    act = bpy.data.actions.new(clip_name)
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = act

    n = len(frames)
    hip_ratio = cal["tgt_pelvis_z"] / max(0.3, src_hip_rest_z)
    mean_x = sum(fr["hip"].x for fr in frames) / max(1, n)
    mean_y = sum(fr["hip"].y for fr in frames) / max(1, n)

    m_rest_4 = cal["m_rest_4"]
    m_rest_rel_3 = cal["m_rest_rel_3"]
    m_tgt_T = cal["m_tgt_T"]
    parents = cal["parents"]
    pel_rest_inv_3 = cal["m_rest_3"]["pelvis"].inverted()
    pel_rest_head = m_rest_4["pelvis"].translation

    prev_q: Dict[str, Quaternion] = {}

    for i, fr in enumerate(frames):
        frame_idx = i + 1
        t_sec = i / TARGET_FPS
        t_01 = i / max(1.0, float(n - 1))

        # 1. Root bone (optional 360 spin)
        pb_root = arm_obj.pose.bones["root"]
        pb_root.rotation_mode = "QUATERNION"
        pb_root.location = Vector((0.0, 0.0, 0.0))
        pb_root.scale = Vector((1.0, 1.0, 1.0))
        if spin_deg_fn is not None:
            yaw_rad = math.radians(spin_deg_fn(t_01))
            r_world_root = Matrix.Rotation(yaw_rad, 3, "Z")
            r_basis_root = cal["m_rest_3"]["root"].inverted() @ r_world_root @ cal["m_rest_3"]["root"]
            q_r = r_basis_root.to_quaternion().normalized()
            if "root" in prev_q and q_r.dot(prev_q["root"]) < 0.0:
                q_r = -q_r
            prev_q["root"] = q_r.copy()
            pb_root.rotation_quaternion = q_r
            m_pose_world = {"root": r_world_root @ cal["m_rest_3"]["root"]}
            r_spin_3 = r_world_root
        else:
            pb_root.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
            m_pose_world = {"root": cal["m_rest_3"]["root"].copy()}
            r_spin_3 = Matrix.Identity(3)

        # 2. Top-down world-space delta solve for all 22 core bones
        for bn in BODY_CHAIN_ORDER:
            q_delta = fr["rots"][bn]
            r_motion = r_spin_3 @ q_delta.to_matrix()
            m_des_world = r_motion @ m_tgt_T[bn]
            p_name = parents[bn]
            m_p_pose = m_pose_world[p_name]
            m_expected = m_p_pose @ m_rest_rel_3[bn]
            q = (m_expected.inverted() @ m_des_world).to_quaternion().normalized()
            if bn in prev_q and q.dot(prev_q[bn]) < 0.0:
                q = -q
            prev_q[bn] = q.copy()
            pb = arm_obj.pose.bones[bn]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = q
            pb.scale = Vector((1.0, 1.0, 1.0))
            if bn != "pelvis":
                pb.location = Vector((0.0, 0.0, 0.0))
            m_pose_world[bn] = m_des_world

        # 3. Pelvis translation
        dx = (fr["hip"].x - mean_x) * hip_ratio
        dy = (fr["hip"].y - mean_y) * hip_ratio
        if xy_sway_clamp <= 0.0:
            dx = dy = 0.0
        else:
            dx = max(-xy_sway_clamp, min(xy_sway_clamp, dx))
            dy = max(-xy_sway_clamp, min(xy_sway_clamp, dy))

        if ground_mode == "seated":
            tgt_z = seated_target_pelvis_z + (fr["hip"].z - frames[0]["hip"].z) * hip_ratio
            tgt_y = seated_target_pelvis_y + dy * 0.35
            tgt_x = dx * 0.35
        else:
            tgt_z = fr["hip"].z * hip_ratio
            if air_arc_fn is not None:
                tgt_z += air_arc_fn(t_01)
            tgt_x = dx
            tgt_y = dy

        pel_world_delta = Vector((tgt_x, tgt_y, tgt_z)) - (r_spin_3 @ pel_rest_head)
        arm_obj.pose.bones["pelvis"].location = pel_rest_inv_3 @ (r_spin_3.inverted() @ pel_world_delta)

        # 4. Exact lowest-vertex ground clamp (Z >= 0.000m!)
        bpy.context.view_layer.update()
        deps = bpy.context.evaluated_depsgraph_get()
        ev = body_obj.evaluated_get(deps)
        me = ev.to_mesh()
        z_min = min(v.co.z for v in me.vertices)
        ev.to_mesh_clear()

        dz_fix = -z_min if ground_mode == "plant" else (-z_min if z_min < 0.0 else 0.0)
        if abs(dz_fix) > 1e-5:
            arm_obj.pose.bones["pelvis"].location += pel_rest_inv_3 @ (r_spin_3.inverted() @ Vector((0.0, 0.0, dz_fix)))
            bpy.context.view_layer.update()

        # 5. Rigid Dual D-Magnum & SP License Sockets
        m_pel_world = arm_obj.pose.bones["pelvis"].matrix.copy()
        m_hol_r_world = arm_obj.pose.bones["weapon_holster_R"].matrix.copy()
        m_hol_l_world = arm_obj.pose.bones["weapon_holster_L"].matrix.copy()
        m_rh_world = arm_obj.pose.bones["R_hand"].matrix.copy()
        m_lh_world = arm_obj.pose.bones["L_hand"].matrix.copy()

        m_mag_r_hand = m_rh_world @ cal["m_mag_r_in_rh"]
        m_mag_l_hand = m_lh_world @ cal["m_mag_l_in_lh"]

        # Optional muzzle-flip recoil kickback on guns (local X axis pitches barrel UP!)
        if recoil_r_fn is not None:
            rk_r = recoil_r_fn(t_01)
            if abs(rk_r) > 1e-4:
                m_mag_r_hand = m_mag_r_hand @ Matrix.Rotation(math.radians(-rk_r), 4, "X")
        if recoil_l_fn is not None:
            rk_l = recoil_l_fn(t_01)
            if abs(rk_l) > 1e-4:
                m_mag_l_hand = m_mag_l_hand @ Matrix.Rotation(math.radians(-rk_l), 4, "X")

        if gun_mode == "holster":
            m_mr_des, m_ml_des = m_hol_r_world, m_hol_l_world
        elif gun_mode == "hand":
            m_mr_des, m_ml_des = m_mag_r_hand, m_mag_l_hand
        elif gun_mode == "draw":
            # Synced 1:1 to dekamaster_controller.gd: <0.36s holster, 0.36..0.56s free handoff, >=0.56s hand!
            if t_sec < 0.36:
                m_mr_des, m_ml_des = m_hol_r_world, m_hol_l_world
            elif t_sec < 0.56:
                u = smoothstep(0.36, 0.56, t_sec)
                m_mr_des = _slerp_mat4(m_hol_r_world, m_mag_r_hand, u)
                m_ml_des = _slerp_mat4(m_hol_l_world, m_mag_l_hand, u)
            else:
                m_mr_des, m_ml_des = m_mag_r_hand, m_mag_l_hand
        elif gun_mode == "victory_holster":
            # Synced 1:1 to dekamaster_controller.gd: <0.48s hand, 0.48..0.84s free flourish->holster, >=0.84s holster!
            if t_sec < 0.48:
                # Cool pre-holster barrel twirl!
                spin_a = 360.0 * smoothstep(0.10, 0.46, t_sec)
                m_mr_des = m_mag_r_hand @ Matrix.Rotation(math.radians(spin_a), 4, "X")
                m_ml_des = m_mag_l_hand @ Matrix.Rotation(math.radians(spin_a), 4, "X")
            elif t_sec < 0.84:
                u = smoothstep(0.48, 0.84, t_sec)
                m_mr_des = _slerp_mat4(m_mag_r_hand, m_hol_r_world, u)
                m_ml_des = _slerp_mat4(m_mag_l_hand, m_hol_l_world, u)
            else:
                m_mr_des, m_ml_des = m_hol_r_world, m_hol_l_world
        elif gun_mode == "flourish":
            # Dual-gun 720 deg finger-twirl spin peaking at t~0.90s then crisp ready snap at t~1.42s!
            spin_r = 720.0 * smoothstep(0.15, 0.80, t_01)
            spin_l = -720.0 * smoothstep(0.20, 0.82, t_01)
            m_mr_des = m_mag_r_hand @ Matrix.Rotation(math.radians(spin_r), 4, "X")
            m_ml_des = m_mag_l_hand @ Matrix.Rotation(math.radians(spin_l), 4, "X")
        elif gun_mode == "hybrid":
            # Iconic Ep.01/15 Hybrid Magnum! Controller unlocks weapon_magnum_L during VEGA_IMPULSE!
            # t < 0.40s: separate in hands; 0.40..0.78s: combine L flush under R barrel; 0.78..2.05s: LOCKED STACKED; 2.05..2.50s: split!
            m_mr_des = m_mag_r_hand
            m_combined_rel = Matrix.Translation(Vector((0.0, +0.048, -0.052)))
            m_ml_combined = m_mr_des @ m_combined_rel
            if t_sec < 0.40:
                m_ml_des = m_mag_l_hand
            elif t_sec < 0.78:
                u = smoothstep(0.40, 0.78, t_sec)
                m_ml_des = _slerp_mat4(m_mag_l_hand, m_ml_combined, u)
            elif t_sec < 2.05:
                m_ml_des = m_ml_combined
                # Support left palm seamlessly right around lower D-Magnum 02 grip during combine/fire!
                palm_tgt = (m_ml_combined @ Vector((0.0, -0.008, -0.022)))
                _solve_left_arm_support_ik(arm_obj, cal, palm_tgt, prev_q)
            elif t_sec < 2.50:
                u = smoothstep(2.05, 2.50, t_sec)
                m_ml_des = _slerp_mat4(m_ml_combined, m_mag_l_hand, u)
            else:
                m_ml_des = m_mag_l_hand
        else:
            m_mr_des, m_ml_des = m_hol_r_world, m_hol_l_world

        _set_pose_bone_world_matrix(arm_obj, cal, "weapon_magnum_R", m_mr_des, prev_q)
        _set_pose_bone_world_matrix(arm_obj, cal, "weapon_magnum_L", m_ml_des, prev_q)

        # SP License #01 + Hinged Lid (closed 175 deg in holster; flips dramatically open to 0 deg during Judgement/Henshin!)
        m_lic_hol = m_pel_world @ cal["m_lic_in_pel"]
        m_lic_hand = m_lh_world @ cal["m_lic_in_lh"]
        pb_lid = arm_obj.pose.bones["weapon_license_lid"]
        pb_lid.rotation_mode = "QUATERNION"
        if license_mode == "present":
            if t_01 < 0.16:
                m_lic_des = _slerp_mat4(m_lic_hol, m_lic_hand, smoothstep(0.0, 0.16, t_01))
                lid_fold_deg = 175.0 * (1.0 - smoothstep(0.06, 0.16, t_01))
            elif t_01 > 0.84:
                m_lic_des = _slerp_mat4(m_lic_hand, m_lic_hol, smoothstep(0.84, 1.0, t_01))
                lid_fold_deg = 175.0 * smoothstep(0.84, 0.94, t_01)
            else:
                m_lic_des = m_lic_hand
                lid_fold_deg = 0.0
        else:
            m_lic_des = m_lic_hol
            lid_fold_deg = 175.0

        _set_pose_bone_world_matrix(arm_obj, cal, "weapon_license", m_lic_des, prev_q)
        q_lid = Euler((math.radians(lid_fold_deg), 0.0, 0.0), "XYZ").to_quaternion().normalized()
        if "weapon_license_lid" in prev_q and q_lid.dot(prev_q["weapon_license_lid"]) < 0.0:
            q_lid = -q_lid
        prev_q["weapon_license_lid"] = q_lid.copy()
        pb_lid.rotation_quaternion = q_lid

        # 6. Keyframe all 29 bones
        for bn in ALL_29_BONES:
            pb = arm_obj.pose.bones[bn]
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame_idx)
            if bn in ("root", "pelvis", "weapon_magnum_R", "weapon_magnum_L", "weapon_license"):
                pb.keyframe_insert(data_path="location", frame=frame_idx)

    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "LINEAR"

    tr = arm_obj.animation_data.nla_tracks.new()
    tr.name = clip_name
    st = tr.strips.new(clip_name, 1, act)
    st.action_frame_start = 1
    st.action_frame_end = n
    tr.mute = True
    arm_obj.animation_data.action = None
    print(f"  [CLIP] {clip_name:36s} frames={n:3d} ({n/TARGET_FPS:.2f}s) gun={gun_mode:15s} ground={ground_mode}")


# ---------------------------------------------------------------------------
# 8. Build ALL 38 Unique Real-Mocap `AN_DekaRed_*` Clips
# ---------------------------------------------------------------------------

def build_all_38_clips(arm_obj, body_obj, cal):
    q_lib, q_hip_z = sample_quaternius_library()

    # Load real Bandai Namco Japanese mocap BVH clips (from BOTH dekamaster_mocap & dekared_mocap!)
    bn_slash1_p1, b_hip_z = sample_bandai_bvh("dataset-1_slash_normal_001.bvh", 34, 88)
    bn_slash1_p2, _ = sample_bandai_bvh("dataset-1_slash_normal_001.bvh", 172, 226)
    bn_slash2_p1, _ = sample_bandai_bvh("dataset-1_slash_normal_002.bvh", 22, 92)
    bn_kick_p1, _ = sample_bandai_bvh("dataset-1_kick_normal_001.bvh", 32, 88)
    bn_kick_p2, _ = sample_bandai_bvh("dataset-1_kick_normal_001.bvh", 166, 226)
    bn_kick_p3, _ = sample_bandai_bvh("dataset-1_kick_normal_001.bvh", 300, 354)
    bn_punch1, _ = sample_bandai_bvh("dataset-1_punch_normal_001.bvh", 12, 54)
    bn_punch2, _ = sample_bandai_bvh("dataset-1_punch_normal_002.bvh", 38, 82)
    bn_dash, _ = sample_bandai_bvh("dataset-1_dash_masculinity_001.bvh", 8, 48)
    bn_guide, _ = sample_bandai_bvh("dataset-1_guide_proud_001.bvh", 1, 110)
    bn_call, _ = sample_bandai_bvh("dataset-1_call_normal_001.bvh", 10, 95)
    bn_respond, _ = sample_bandai_bvh("dataset-1_respond_normal_001.bvh", 5, 95)
    bn_byebye, _ = sample_bandai_bvh("dataset-1_byebye_happy_001.bvh", 10, 75)
    bn_walk_back, _ = sample_bandai_bvh("dataset-1_walk-back_normal_001.bvh", 1, 31)
    bn_walk_left, _ = sample_bandai_bvh("dataset-1_walk-left_normal_001.bvh", 10, 58)
    bn_walk_right, _ = sample_bandai_bvh("dataset-1_walk-right_normal_001.bvh", 10, 58)

    FWD = Vector((0.0, -1.0, 0.0))

    # --- LOCOMOTION (6) ---
    # 1. Idle_Stand
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Idle_Stand",
                     resample_frames(q_lib["Idle_Loop_Rig"], 75, loop=True), q_hip_z,
                     gun_mode="holster", ground_mode="plant", xy_sway_clamp=0.02)

    # 2. Walk
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Walk",
                     resample_frames(q_lib["Walk_Loop_Rig"], 36, loop=True), q_hip_z,
                     gun_mode="holster", ground_mode="plant", xy_sway_clamp=0.0)

    # 3. Run
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Run",
                     resample_frames(q_lib["Jog_Fwd_Loop_Rig"], 24, loop=True), q_hip_z,
                     gun_mode="holster", ground_mode="plant", xy_sway_clamp=0.0)

    # 4. Gun_Idle (Akimbo Dual D-Magnum — squared torso, R on -X / L on +X! frame 0 calibrates Godot!)
    gun_idle_base = square_torso_to_forward(
        resample_frames(q_lib["Pistol_Idle_Loop_Rig"], 50, loop=True),
        q_lib["Idle_Loop_Rig"],
        weight=0.72,
    )
    gun_idle_f = apply_direct_aim_arms(
        gun_idle_base, arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.14, -0.98, -0.06 + 0.02 * math.sin(2.0 * math.pi * t))).normalized(),
        l_dir_fn=lambda t: Vector((+0.14, -0.98, -0.09 - 0.02 * math.sin(2.0 * math.pi * t))).normalized(),
        elbow_bend_deg=20.0,
    )
    gun_idle_f[-1] = _lerp_frame(gun_idle_f[0], gun_idle_f[0], 0.0)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Gun_Idle",
                     gun_idle_f, q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.02)

    # 5. Gun_Walk (Walk legs + razor-straight Dual Akimbo aim!)
    gun_walk_f = apply_direct_aim_arms(
        resample_frames(q_lib["Walk_Loop_Rig"], 36, loop=True), arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.12, -0.98, -0.06)).normalized(),
        l_dir_fn=lambda t: Vector((+0.12, -0.98, -0.08)).normalized(),
        elbow_bend_deg=18.0,
    )
    gun_walk_f[-1] = _lerp_frame(gun_walk_f[0], gun_walk_f[0], 0.0)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Gun_Walk",
                     gun_walk_f, q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.0)

    # 6. Gun_Sprint (Sprint legs + swept-ready Akimbo dual guns!)
    gun_sprint_f = apply_direct_aim_arms(
        resample_frames(q_lib["Sprint_Loop_Rig"], 22, loop=True), arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.30, -0.78, -0.54)).normalized(),
        l_dir_fn=lambda t: Vector((+0.30, -0.78, -0.54)).normalized(),
        elbow_bend_deg=22.0,
    )
    gun_sprint_f[-1] = _lerp_frame(gun_sprint_f[0], gun_sprint_f[0], 0.0)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Gun_Sprint",
                     gun_sprint_f, q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.0)

    # --- GUN-FU COMBAT & SKILLS (16) ---
    # 7. Gun_Draw (holster <0.36s, free 0.36..0.56s, hand >=0.56s)
    draw_seq = splice_segments([
        resample_frames(q_lib["Idle_Loop_Rig"][:16], 14),
        resample_frames(q_lib["Pistol_Idle_Loop_Rig"][:22], 24),
    ], xfade=4)
    draw_f = apply_direct_aim_arms(
        square_torso_to_forward(resample_frames(draw_seq, 35, loop=False), q_lib["Idle_Loop_Rig"], weight=0.72),
        arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.20, -0.22, -0.95)).lerp(Vector((-0.12, -0.98, -0.04)), smoothstep(0.32, 0.72, t)).normalized(),
        l_dir_fn=lambda t: Vector((+0.20, -0.22, -0.95)).lerp(Vector((+0.12, -0.98, -0.04)), smoothstep(0.32, 0.72, t)).normalized(),
        elbow_bend_deg=18.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Gun_Draw",
                     draw_f, q_hip_z,
                     gun_mode="draw", ground_mode="plant", xy_sway_clamp=0.03)

    # 8. Gun_Shoot_Combo (4-beat Akimbo alternated Pistol_Shoot R->L->R+L->dual! _WINS_MAGNUM=[0.20..0.36, 0.64..0.84, 1.04..1.24])
    pshoot = q_lib["Pistol_Shoot_Rig"]
    shoot_seq = splice_segments([
        resample_frames(pshoot, 16),
        resample_frames(pshoot, 16),
        resample_frames(pshoot, 20),
    ], xfade=2)
    shoot_raw = square_torso_to_forward(resample_frames(shoot_seq, 48, loop=False), q_lib["Idle_Loop_Rig"], weight=0.70)
    def _bump(t, center, width):
        return math.exp(-((t - center) / width) ** 2)
    shoot_f = apply_direct_aim_arms(
        shoot_raw, arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.12, -0.98, +0.02 + 0.18 * (_bump(t, 0.18, 0.05) + _bump(t, 0.72, 0.06)))).normalized(),
        l_dir_fn=lambda t: Vector((+0.12, -0.98, +0.02 + 0.18 * (_bump(t, 0.48, 0.05) + _bump(t, 0.72, 0.06)))).normalized(),
        elbow_bend_deg=16.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Gun_Shoot_Combo",
                     shoot_f, q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.06,
                     recoil_r_fn=lambda t: 12.0 * (_bump(t, 0.18, 0.05) + _bump(t, 0.72, 0.06)),
                     recoil_l_fn=lambda t: 12.0 * (_bump(t, 0.48, 0.05) + _bump(t, 0.72, 0.06)))

    # 9. Gun_Guard_Aim (braced cross-arm deflector Akimbo aim, loop=true!)
    guard_f = apply_direct_aim_arms(
        resample_frames(q_lib["Crouch_Idle_Loop_Rig"], 36, loop=True), arm_obj, cal,
        r_dir_fn=lambda t: Vector((+0.34, -0.88, +0.30)).normalized(),
        l_dir_fn=lambda t: Vector((-0.34, -0.88, +0.30)).normalized(),
        elbow_bend_deg=26.0,
    )
    guard_f[-1] = _lerp_frame(guard_f[0], guard_f[0], 0.0)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Gun_Guard_Aim",
                     guard_f, q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.02)

    # 10. Gun_Flourish (dual-gun twirl spin -> ready!)
    flourish_f = apply_direct_aim_arms(
        square_torso_to_forward(resample_frames(q_lib["Pistol_Reload_Rig"], 50, loop=False), q_lib["Idle_Loop_Rig"], weight=0.65),
        arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.24 - 0.18 * math.sin(2.0 * math.pi * t), -0.90, +0.16 * math.sin(math.pi * t))).normalized(),
        l_dir_fn=lambda t: Vector((+0.24 + 0.18 * math.sin(2.0 * math.pi * t), -0.90, +0.16 * math.sin(math.pi * t))).normalized(),
        elbow_bend_deg=20.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Gun_Flourish",
                     flourish_f, q_hip_z,
                     gun_mode="flourish", ground_mode="plant", xy_sway_clamp=0.04)

    # 11. Gun_Kata_360 (360 deg spinning Akimbo burst! heroic bent elbows + dynamic crouch! _WINS_WHIRL_DR=[0.25..0.55, 0.78..1.15])
    kata_base = blend_bone_subset(
        resample_frames(bn_slash1_p1, 54, loop=False),
        q_lib["Crouch_Idle_Loop_Rig"],
        ("L_leg_upper", "L_leg_lower", "R_leg_upper", "R_leg_lower"),
        weight=0.38,
    )
    kata_f = apply_direct_aim_arms(
        kata_base, arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.68, -0.70, +0.08)).normalized(),
        l_dir_fn=lambda t: Vector((+0.78, -0.58, -0.02)).normalized(),
        elbow_bend_deg=24.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Gun_Kata_360",
                     kata_f, b_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.04,
                     spin_deg_fn=lambda t: -360.0 * smoothstep(0.08, 0.88, t),
                     recoil_r_fn=lambda t: 10.0 * (_bump(t, 0.25, 0.08) + _bump(t, 0.56, 0.08)),
                     recoil_l_fn=lambda t: 10.0 * (_bump(t, 0.25, 0.08) + _bump(t, 0.56, 0.08)))

    # 12. Hybrid_Magnum (iconic Ep.01/15 combine L-gun flush under R-gun barrel + 2H beam blast at t=1.05s / 2.77s!)
    hyb_seq = splice_segments([
        resample_frames(q_lib["Pistol_Idle_Loop_Rig"][:20], 24),
        resample_frames(q_lib["Pistol_Aim_Neutral_Rig"], 32),
        resample_frames(q_lib["Pistol_Shoot_Rig"], 24),
        resample_frames(q_lib["Pistol_Idle_Loop_Rig"][:16], 18),
    ], xfade=4)
    hyb_base = square_torso_to_forward(
        blend_bone_subset(resample_frames(hyb_seq, 83, loop=False), q_lib["Crouch_Idle_Loop_Rig"], ("L_leg_upper", "L_leg_lower", "R_leg_upper", "R_leg_lower"), weight=0.22),
        q_lib["Idle_Loop_Rig"],
        weight=0.78,
    )
    hyb_f = apply_direct_aim_arms(
        hyb_base, arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.06, -0.99, +0.02 + 0.12 * _bump(t, 0.39, 0.05))).normalized(),
        l_dir_fn=lambda t: Vector((+0.12 * (1.0 - smoothstep(0.14, 0.28, t)), -0.99, -0.05 + 0.12 * _bump(t, 0.39, 0.05))).normalized(),
        elbow_bend_deg=18.0,
    )
    hyb_f = apply_world_delta_overlay(
        hyb_f,
        lambda t: {
            "spine_02": q_euler_deg(rx=+10.0 * _bump(t, 0.40, 0.06) + 3.0 * math.sin(18.0 * math.pi * t) * (1.0 if 0.38 <= t <= 0.68 else 0.0)),
            "chest":    q_euler_deg(rx=+8.0 * _bump(t, 0.40, 0.06)),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Hybrid_Magnum",
                     hyb_f, q_hip_z,
                     gun_mode="hybrid", ground_mode="plant", xy_sway_clamp=0.04,
                     recoil_r_fn=lambda t: 10.0 * _bump(t, 0.40, 0.05))

    # 13. Air_Dropshot (Jump_Start -> dynamic tucked aerial dual downward fire -> Jump_Land!)
    air_seq = splice_segments([
        resample_frames(q_lib["Jump_Start_Rig"], 10),
        resample_frames(q_lib["Pistol_Aim_Down_Rig"], 16),
        resample_frames(q_lib["Jump_Land_Rig"], 12),
    ], xfade=2)
    air_base = square_torso_to_forward(resample_frames(air_seq, 36, loop=False), q_lib["Idle_Loop_Rig"], weight=0.65)
    air_base = apply_world_delta_overlay(
        air_base,
        lambda t: {
            "L_leg_upper": q_euler_deg(rx=-38.0 * math.sin(math.pi * smoothstep(0.05, 0.80, t))),
            "L_leg_lower": q_euler_deg(rx=+64.0 * math.sin(math.pi * smoothstep(0.05, 0.80, t))),
            "R_leg_upper": q_euler_deg(rx=-16.0 * math.sin(math.pi * smoothstep(0.05, 0.80, t))),
            "R_leg_lower": q_euler_deg(rx=+46.0 * math.sin(math.pi * smoothstep(0.05, 0.80, t))),
        },
    )
    air_f = apply_direct_aim_arms(
        air_base, arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.20, -0.78, -0.58 + 0.18 * _bump(t, 0.42, 0.12))).normalized(),
        l_dir_fn=lambda t: Vector((+0.20, -0.78, -0.58 + 0.18 * _bump(t, 0.42, 0.12))).normalized(),
        elbow_bend_deg=18.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Air_Dropshot",
                     air_f, q_hip_z,
                     gun_mode="hand", ground_mode="air_clamp", xy_sway_clamp=0.05,
                     air_arc_fn=lambda t: 0.72 * math.sin(math.pi * smoothstep(0.06, 0.72, t)) if t < 0.72 else 0.0,
                     recoil_r_fn=lambda t: 12.0 * _bump(t, 0.35, 0.10),
                     recoil_l_fn=lambda t: 12.0 * _bump(t, 0.48, 0.10))

    # 14. Phantom_Dash (Bandai dash low swept Akimbo burst, ~0.60s!)
    dash_f = apply_direct_aim_arms(
        resample_frames(bn_dash, 18, loop=False), arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.34, -0.86, -0.36)).normalized(),
        l_dir_fn=lambda t: Vector((+0.34, -0.86, -0.36)).normalized(),
        elbow_bend_deg=20.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Phantom_Dash",
                     dash_f, b_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.0)

    # 15. Tactical_Dodge (Quaternius Roll combat dodge!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Tactical_Dodge",
                     resample_frames(q_lib["Roll_Rig"], 32, loop=False), q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.04)

    # 16. QuickDraw_Blink ([U] snap side-step quick-draw double tap!)
    qd_seq = splice_segments([
        resample_frames(bn_walk_left[:16], 14),
        resample_frames(pshoot, 22),
    ], xfade=3)
    qd_f = apply_direct_aim_arms(
        square_torso_to_forward(resample_frames(qd_seq, 35, loop=False), q_lib["Idle_Loop_Rig"], weight=0.60),
        arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.25, -0.25, -0.92)).lerp(Vector((-0.10, -0.99, +0.06 * _bump(t, 0.34, 0.08))), smoothstep(0.08, 0.28, t)).normalized(),
        l_dir_fn=lambda t: Vector((+0.25, -0.25, -0.92)).lerp(Vector((+0.10, -0.99, +0.06 * _bump(t, 0.42, 0.08))), smoothstep(0.08, 0.28, t)).normalized(),
        elbow_bend_deg=16.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_QuickDraw_Blink",
                     qd_f, b_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.06,
                     recoil_r_fn=lambda t: 13.0 * _bump(t, 0.32, 0.07),
                     recoil_l_fn=lambda t: 13.0 * _bump(t, 0.42, 0.07))

    # 17. Burst_Barrage ([R] rapid 5-shot stepping barrage!)
    barrage_seq = splice_segments([
        resample_frames(bn_walk_right[:18], 16),
        resample_frames(pshoot, 14),
        resample_frames(pshoot, 14),
    ], xfade=2)
    barrage_f = apply_direct_aim_arms(
        square_torso_to_forward(resample_frames(barrage_seq, 41, loop=False), q_lib["Idle_Loop_Rig"], weight=0.60),
        arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.10, -0.98, +0.03 + 0.14 * (_bump(t, 0.16, 0.05) + _bump(t, 0.48, 0.05) + _bump(t, 0.80, 0.05)))).normalized(),
        l_dir_fn=lambda t: Vector((+0.10, -0.98, +0.03 + 0.14 * (_bump(t, 0.32, 0.05) + _bump(t, 0.64, 0.05) + _bump(t, 0.80, 0.05)))).normalized(),
        elbow_bend_deg=16.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Burst_Barrage",
                     barrage_f, b_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.06,
                     recoil_r_fn=lambda t: 11.0 * (_bump(t, 0.16, 0.04) + _bump(t, 0.48, 0.04) + _bump(t, 0.80, 0.05)),
                     recoil_l_fn=lambda t: 11.0 * (_bump(t, 0.32, 0.04) + _bump(t, 0.64, 0.04) + _bump(t, 0.80, 0.05)))

    # 18. BackSpin_Shot ([B] evasive spinning back-shot!)
    bspin_seq = splice_segments([
        resample_frames(bn_walk_back, 22),
        resample_frames(q_lib["Pistol_Aim_Neutral_Rig"], 24),
    ], xfade=4)
    bspin_f = apply_direct_aim_arms(
        resample_frames(bspin_seq, 45, loop=False), arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.14, -0.98, +0.04)).normalized(),
        l_dir_fn=lambda t: Vector((+0.54, -0.82, +0.02)).normalized(),
        elbow_bend_deg=18.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_BackSpin_Shot",
                     bspin_f, b_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.05,
                     spin_deg_fn=lambda t: +360.0 * smoothstep(0.10, 0.82, t),
                     recoil_r_fn=lambda t: 12.0 * _bump(t, 0.34, 0.07),
                     recoil_l_fn=lambda t: 12.0 * _bump(t, 0.42, 0.07))

    # 19. CrossFire_X ([N] crossed-arms X-blast finisher! xwins=[0.26..0.50, 0.84..1.12])
    xf_f = apply_direct_aim_arms(
        square_torso_to_forward(resample_frames(q_lib["Pistol_Shoot_Rig"], 48, loop=False), q_lib["Idle_Loop_Rig"], weight=0.65),
        arm_obj, cal,
        r_dir_fn=lambda t: Vector((+0.34 * (1.0 - smoothstep(0.55, 0.85, t)) - 0.12 * smoothstep(0.55, 0.85, t), -0.90, +0.04 + 0.12 * _bump(t, 0.60, 0.07))).normalized(),
        l_dir_fn=lambda t: Vector((-0.34 * (1.0 - smoothstep(0.55, 0.85, t)) + 0.12 * smoothstep(0.55, 0.85, t), -0.90, -0.02 + 0.12 * _bump(t, 0.60, 0.07))).normalized(),
        elbow_bend_deg=20.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_CrossFire_X",
                     xf_f, q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.04,
                     recoil_r_fn=lambda t: 12.0 * (_bump(t, 0.24, 0.06) + _bump(t, 0.62, 0.07)),
                     recoil_l_fn=lambda t: 12.0 * (_bump(t, 0.24, 0.06) + _bump(t, 0.62, 0.07)))

    # 20. Rising_Fang (crouch -> rising double uppercut shot Pistol_Aim_Up!)
    rf_seq = splice_segments([
        resample_frames(q_lib["Crouch_Idle_Loop_Rig"][:16], 16),
        resample_frames(q_lib["Pistol_Aim_Up_Rig"], 26),
    ], xfade=4)
    rf_f = apply_direct_aim_arms(
        square_torso_to_forward(resample_frames(rf_seq, 41, loop=False), q_lib["Idle_Loop_Rig"], weight=0.60),
        arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.14, -0.92, -0.35)).lerp(Vector((-0.12, -0.58, +0.80)), smoothstep(0.20, 0.65, t)).normalized(),
        l_dir_fn=lambda t: Vector((+0.14, -0.92, -0.35)).lerp(Vector((+0.12, -0.58, +0.80)), smoothstep(0.20, 0.65, t)).normalized(),
        elbow_bend_deg=16.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Rising_Fang",
                     rf_f, q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.05,
                     recoil_r_fn=lambda t: 12.0 * _bump(t, 0.62, 0.08),
                     recoil_l_fn=lambda t: 12.0 * _bump(t, 0.62, 0.08))

    # 21. Thrust_PointBlank (lunge step-in point-blank twin Gun-Fu blast!)
    pb_f = apply_direct_aim_arms(
        resample_frames(bn_punch1, 42, loop=False), arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.08, -0.99, +0.02 + 0.12 * _bump(t, 0.25, 0.08))).normalized(),
        l_dir_fn=lambda t: Vector((+0.08, -0.99, -0.02 + 0.12 * _bump(t, 0.25, 0.08))).normalized(),
        elbow_bend_deg=14.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Thrust_PointBlank",
                     pb_f, b_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.08,
                     recoil_r_fn=lambda t: 14.0 * _bump(t, 0.25, 0.06),
                     recoil_l_fn=lambda t: 14.0 * _bump(t, 0.25, 0.06))

    # 22. Hyakunin_Chain5 (5-target sweeping Akimbo chain!)
    hc5_seq = splice_segments([
        resample_frames(bn_walk_left[:18], 18),
        resample_frames(bn_walk_right[:18], 18),
        resample_frames(bn_slash2_p1[:28], 26),
        resample_frames(pshoot, 28),
    ], xfade=3)
    def _sweep_yaw(t):
        return 0.62 * math.sin(4.0 * math.pi * t) * (1.0 - smoothstep(0.75, 1.0, t))
    hc5_f = apply_direct_aim_arms(
        resample_frames(hc5_seq, 88, loop=False), arm_obj, cal,
        r_dir_fn=lambda t: Vector((_sweep_yaw(t) - 0.18, -0.95, +0.04)).normalized(),
        l_dir_fn=lambda t: Vector((_sweep_yaw(t) + 0.18, -0.95, +0.04)).normalized(),
        elbow_bend_deg=16.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Hyakunin_Chain5",
                     hc5_f, b_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.08,
                     recoil_r_fn=lambda t: 10.0 * sum(_bump(t, c, 0.04) for c in (0.14, 0.34, 0.54, 0.72, 0.88)),
                     recoil_l_fn=lambda t: 10.0 * sum(_bump(t, c, 0.04) for c in (0.24, 0.44, 0.64, 0.88)))

    # --- DEFENSE & COUNTER (2) ---
    # 23. Deflect_Tri (3-vector barrel parry deflect!)
    df_seq = splice_segments([
        resample_frames(bn_slash1_p1[:20], 14),
        resample_frames(bn_slash1_p2[:20], 14),
        resample_frames(bn_slash2_p1[:20], 16),
    ], xfade=3)
    df_f = apply_direct_aim_arms(
        resample_frames(df_seq, 42, loop=False), arm_obj, cal,
        r_dir_fn=lambda t: Vector((-0.44 * math.sin(3.0 * math.pi * t), -0.80, +0.34 * math.cos(2.0 * math.pi * t))).normalized(),
        l_dir_fn=lambda t: Vector((+0.44 * math.sin(3.0 * math.pi * t), -0.80, -0.24 * math.cos(2.0 * math.pi * t))).normalized(),
        elbow_bend_deg=24.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Deflect_Tri",
                     df_f, b_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.05)

    # 24. Parry_Riposte (snap parry -> instant counter shot!)
    pr_seq = splice_segments([
        resample_frames(guard_f[:14], 12),
        resample_frames(pshoot, 28),
    ], xfade=3)
    pr_f = apply_direct_aim_arms(
        square_torso_to_forward(resample_frames(pr_seq, 40, loop=False), q_lib["Idle_Loop_Rig"], weight=0.65),
        arm_obj, cal,
        r_dir_fn=lambda t: Vector((+0.34, -0.84, +0.32)).lerp(Vector((-0.10, -0.99, +0.05)), smoothstep(0.18, 0.36, t)).normalized(),
        l_dir_fn=lambda t: Vector((-0.34, -0.84, +0.32)).lerp(Vector((+0.10, -0.99, +0.04)), smoothstep(0.18, 0.36, t)).normalized(),
        elbow_bend_deg=18.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Parry_Riposte",
                     pr_f, q_hip_z,
                     gun_mode="hand", ground_mode="plant", xy_sway_clamp=0.06,
                     recoil_r_fn=lambda t: 15.0 * _bump(t, 0.28, 0.06),
                     recoil_l_fn=lambda t: 15.0 * _bump(t, 0.28, 0.06))

    # --- UNARMED JUUKUNDOU & REACTIONS (3) ---
    # 25. Melee_Combo (_WINS_MELEE=[0.32..0.48, 0.84..1.04, 1.64..1.84])
    melee_seq = splice_segments([
        resample_frames(q_lib["Punch_Jab_Rig"], 18),
        resample_frames(q_lib["Punch_Cross_Rig"], 20),
        resample_frames(bn_kick_p1, 25),
    ], xfade=3)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Melee_Combo",
                     resample_frames(melee_seq, 59, loop=False), q_hip_z,
                     gun_mode="holster", ground_mode="plant", xy_sway_clamp=0.09)

    # 26. Unarmed_Roundhouse (_WINS_ROUNDHOUSE=[0.68..0.92, 1.20..1.48, 1.88..2.08])
    kick_seq = splice_segments([
        resample_frames(bn_punch2, 24),
        resample_frames(bn_kick_p2, 24),
        resample_frames(bn_kick_p3, 25),
    ], xfade=3)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Unarmed_Roundhouse",
                     resample_frames(kick_seq, 69, loop=False), b_hip_z,
                     gun_mode="holster", ground_mode="plant", xy_sway_clamp=0.11)

    # 27. Hit_Stagger
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Hit_Stagger",
                     resample_frames(q_lib["Hit_Chest_Rig"], 22, loop=False), q_hip_z,
                     gun_mode="holster", ground_mode="plant", xy_sway_clamp=0.04)

    # --- HERO & STORY (5) ---
    # 28. Hero_RollCall (#1 pose — Bandai proud guide + energetic arm sweep!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Hero_RollCall",
                     resample_frames(bn_guide, 74, loop=False), b_hip_z,
                     gun_mode="holster", ground_mode="plant", xy_sway_clamp=0.04)

    # 29. Judgement_Time (left hand thrusting open hinged SP License #01! judge_lid_scan=0.26s)
    judge_seq = splice_segments([
        resample_frames(q_lib["Spell_Simple_Enter_Rig"], 22),
        resample_frames(q_lib["Spell_Simple_Idle_Loop_Rig"][:28], 32),
        resample_frames(q_lib["Spell_Simple_Shoot_Rig"], 22),
    ], xfade=3)
    judge_f = apply_world_delta_overlay(
        resample_frames(judge_seq, 75, loop=False),
        lambda t: {
            "L_arm_upper": q_euler_deg(rx=36.0 * math.sin(math.pi * smoothstep(0.04, 0.88, t))),
            "L_arm_lower": q_euler_deg(rx=18.0 * math.sin(math.pi * smoothstep(0.04, 0.88, t))),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Judgement_Time",
                     judge_f, q_hip_z,
                     gun_mode="holster", license_mode="present", ground_mode="plant", xy_sway_clamp=0.03)

    # 30. Emergency_Henshin (chest-swipe Face On! henshin_lid_flash=0.28s)
    henshin_seq = splice_segments([
        resample_frames(bn_call[:24], 20),
        resample_frames(q_lib["Spell_Simple_Enter_Rig"], 24),
        resample_frames(q_lib["Spell_Simple_Shoot_Rig"], 24),
    ], xfade=3)
    henshin_f = apply_world_delta_overlay(
        resample_frames(henshin_seq, 67, loop=False),
        lambda t: {
            "L_arm_upper": q_euler_deg(rx=42.0 * math.sin(math.pi * smoothstep(0.08, 0.86, t)),
                                       rz=-28.0 * math.sin(2.0 * math.pi * smoothstep(0.10, 0.65, t))),
            "L_arm_lower": q_euler_deg(rx=24.0 * math.sin(math.pi * smoothstep(0.08, 0.86, t))),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Emergency_Henshin",
                     henshin_f, q_hip_z,
                     gun_mode="holster", license_mode="present", ground_mode="plant", xy_sway_clamp=0.03)

    # 31. Talk_Command
    talk_seq = splice_segments([
        resample_frames(bn_respond, 45),
        resample_frames(q_lib["Idle_Talking_Loop_Rig"], 48),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Talk_Command",
                     resample_frames(talk_seq, 90, loop=False), q_hip_z,
                     gun_mode="holster", ground_mode="plant", xy_sway_clamp=0.02)

    # 32. Victory_Holster (hand <0.48s gun-spin flourish, free 0.48..0.84s, holster >=0.84s!)
    vic_seq = splice_segments([
        resample_frames(q_lib["Pistol_Idle_Loop_Rig"][:16], 16),
        resample_frames(bn_byebye[:28], 26),
    ], xfade=4)
    vic_f = apply_direct_aim_arms(
        resample_frames(vic_seq, 42, loop=False), arm_obj, cal,
        r_dir_fn=lambda t: Vector((+0.02, -0.96, +0.10)).lerp(Vector((-0.18, -0.25, -0.95)), smoothstep(0.32, 0.66, t)).normalized(),
        l_dir_fn=lambda t: Vector((-0.02, -0.96, +0.10)).lerp(Vector((+0.18, -0.25, -0.95)), smoothstep(0.32, 0.66, t)).normalized(),
        blend_fn=lambda t: 1.0 - smoothstep(0.68, 0.90, t),
        elbow_bend_deg=16.0,
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Victory_Holster",
                     vic_f, q_hip_z,
                     gun_mode="victory_holster", ground_mode="plant", xy_sway_clamp=0.03)

    # --- COCKPIT PILOT (6) ---
    pilot_idle_f = apply_world_delta_overlay(
        resample_frames(q_lib["Sitting_Idle_Loop_Rig"], 50, loop=True),
        lambda t: {
            "L_arm_upper": q_euler_deg(rx=14.0, rz=-10.0),
            "R_arm_upper": q_euler_deg(rx=14.0, rz=+10.0),
            "L_arm_lower": q_euler_deg(rx=8.0),
            "R_arm_lower": q_euler_deg(rx=8.0),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Pilot_Idle",
                     pilot_idle_f, q_hip_z, gun_mode="holster", ground_mode="seated", xy_sway_clamp=0.01)

    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Pilot_Operate",
                     resample_frames(q_lib["Sitting_Talking_Loop_Rig"], 60, loop=True), q_hip_z,
                     gun_mode="holster", ground_mode="seated", xy_sway_clamp=0.01)

    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Pilot_Steer_Drive",
                     resample_frames(q_lib["Driving_Loop_Rig"], 50, loop=True), q_hip_z,
                     gun_mode="holster", ground_mode="seated", xy_sway_clamp=0.01)

    pilot_launch_f = apply_world_delta_overlay(
        resample_frames(q_lib["Sitting_Talking_Loop_Rig"], 54, loop=False),
        lambda t: {
            "chest":       q_euler_deg(rx=-12.0 * math.sin(math.pi * t)),
            "R_arm_upper": q_euler_deg(rx=24.0 * math.sin(math.pi * t)),
            "R_arm_lower": q_euler_deg(rx=16.0 * math.sin(math.pi * t)),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Pilot_Transform_Launch",
                     pilot_launch_f, q_hip_z, gun_mode="holster", ground_mode="seated", xy_sway_clamp=0.01)

    pilot_fire_f = apply_world_delta_overlay(
        resample_frames(q_lib["Driving_Loop_Rig"], 50, loop=True),
        lambda t: {
            "chest": q_euler_deg(rx=-6.0 + 3.0 * math.sin(6.0 * math.pi * t)),
            "head":  q_euler_deg(rx=+4.0),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Pilot_Fire_Volcanic",
                     pilot_fire_f, q_hip_z, gun_mode="holster", ground_mode="seated", xy_sway_clamp=0.01)

    pilot_brace_f = apply_world_delta_overlay(
        resample_frames(q_lib["Sitting_Idle_Loop_Rig"], 34, loop=False),
        lambda t: {
            "spine_02": q_euler_deg(rx=-14.0 * math.sin(math.pi * t)),
            "chest":    q_euler_deg(rx=-10.0 * math.sin(math.pi * t)),
            "head":     q_euler_deg(rx=-12.0 * math.sin(math.pi * t)),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaRed_Pilot_Brace_Impact",
                     pilot_brace_f, q_hip_z, gun_mode="holster", ground_mode="seated", xy_sway_clamp=0.01)

    reset_pose(arm_obj)
    n_tracks = len(arm_obj.animation_data.nla_tracks)
    print(f"[CLIPS COMPLETE] Built {n_tracks} real-mocap AN_DekaRed_* NLA tracks!")
    assert n_tracks == 38, f"Expected 38 NLA tracks, got {n_tracks}"


# ---------------------------------------------------------------------------
# 9. Gun Aim Mathematical Verification + Export + 6-Panel Studio QA Sheet
# ---------------------------------------------------------------------------

def verify_gun_alignment(arm_obj):
    """Print exact muzzle forward & top-sights up vectors in Gun_Idle frame 1 & Hybrid_Magnum frame 36!"""
    def probe(cname, fr):
        arm_obj.animation_data.action = None
        for tr in arm_obj.animation_data.nla_tracks:
            tr.mute = (tr.name != cname)
        bpy.context.scene.frame_set(fr)
        bpy.context.view_layer.update()
        mr = arm_obj.pose.bones["weapon_magnum_R"].matrix
        ml = arm_obj.pose.bones["weapon_magnum_L"].matrix
        print(f"[AIM CHECK] {cname} f{fr}: "
              f"R_muzzle={tuple(round(x,3) for x in mr.to_3x3().col[1].normalized())} "
              f"R_up={tuple(round(x,3) for x in mr.to_3x3().col[2].normalized())} | "
              f"L_muzzle={tuple(round(x,3) for x in ml.to_3x3().col[1].normalized())} "
              f"L_up={tuple(round(x,3) for x in ml.to_3x3().col[2].normalized())} | "
              f"sep={(mr.translation - ml.translation).length:.3f}m")
    probe("AN_DekaRed_Idle_Stand", 1)
    probe("AN_DekaRed_Gun_Idle", 1)
    probe("AN_DekaRed_Hybrid_Magnum", 36)
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = True
    reset_pose(arm_obj)


def export_all_outputs(arm_obj, parts: dict):
    bpy.context.scene.render.fps = int(TARGET_FPS)
    bpy.context.scene.render.fps_base = 1.0

    arm_obj.animation_data.action = None
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = False
    reset_pose(arm_obj)

    export_objs = [arm_obj, *parts.values()]
    bpy.ops.object.select_all(action="DESELECT")
    for o in export_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    os.makedirs(os.path.dirname(OUT_KIT_GLB), exist_ok=True)
    os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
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
        export_def_bones=False,
        export_rest_position_armature=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="",
        export_optimize_animation_size=True,
    )
    shutil.copy2(OUT_GLB, OUT_KIT_GLB)

    # Verify GLB header & metadata directly!
    with open(OUT_GLB, "rb") as f:
        f.read(12)
        chunk_len, _ = struct.unpack("<I4s", f.read(8))
        gj = json.loads(f.read(chunk_len).decode("utf-8"))
    anim_names = [a["name"] for a in gj.get("animations", [])]
    joint_count = len(gj["skins"][0]["joints"]) if gj.get("skins") else 0
    mesh_names = [m["name"] for m in gj.get("meshes", [])]
    img_count = len(gj.get("images", []))
    sz_mb = os.path.getsize(OUT_GLB) / (1024.0 * 1024.0)
    print(f"[GLB VERIFY] {OUT_GLB}: {sz_mb:.2f} MB | anims={len(anim_names)} | joints={joint_count} | images={img_count}")
    print(f"[GLB MESHES] {mesh_names}")
    assert len(anim_names) == 38, f"Expected 38 exported animations, got {len(anim_names)}"
    assert len(set(anim_names)) == 38, "Duplicate animation names!"
    assert all(n.startswith("AN_DekaRed_") for n in anim_names), f"Unexpected names: {anim_names}"
    assert joint_count == 29, f"Expected 29 skin joints, got {joint_count}"

    # Mute NLA tracks and save clean Rest T-pose .blend
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = True
    reset_pose(arm_obj)
    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"[BLEND] Saved -> {OUT_BLEND} ({os.path.getsize(OUT_BLEND)/(1024*1024):.2f} MB)")


def render_6panel_qa(arm_obj):
    os.makedirs(os.path.dirname(QA_PNG), exist_ok=True)
    tmp_dir = os.path.dirname(QA_PNG)

    col_studio = bpy.data.collections.new("_QA_Studio")
    bpy.context.scene.collection.children.link(col_studio)

    world = bpy.data.worlds.new("DR_QA_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.11, 0.13, 0.18, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    def add_area(name, loc, target, energy, size, color=(1.0, 1.0, 1.0)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector(target) - lo.location).to_track_quat("-Z", "Y").to_euler()
        col_studio.objects.link(lo)

    add_area("Key_FR", (-2.2, -3.4, 2.5), (0.0, 0.0, 1.0), 380.0, 2.2, (1.0, 0.98, 0.95))
    add_area("Fill_FL", (+2.6, -2.6, 1.5), (0.0, 0.0, 0.95), 210.0, 2.8, (0.85, 0.92, 1.0))
    add_area("Rim_BT", (+1.5, +3.2, 2.7), (0.0, 0.0, 1.1), 320.0, 2.2, (0.95, 0.82, 0.82))

    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=2.8, depth=0.02, location=(0.0, 0.0, -0.01))
    floor = bpy.context.active_object
    for c in list(floor.users_collection):
        c.objects.unlink(floor)
    col_studio.objects.link(floor)
    mf = bpy.data.materials.new("Mat_QA_Floor")
    mf.use_nodes = True
    mf.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (0.14, 0.16, 0.21, 1.0)
    mf.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value = 0.42
    floor.data.materials.append(mf)

    cd = bpy.data.cameras.new("QA_Cam")
    cam = bpy.data.objects.new("QA_Cam", cd)
    col_studio.objects.link(cam)
    scene = bpy.context.scene
    scene.camera = cam
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 24
    scene.render.resolution_x = 640
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    panels = [
        ("AN_DekaRed_Idle_Stand",      18, (+0.95, -3.55, 1.05), (0.00, 0.00, 0.94), 40.0, "1. IDLE_STAND (HOLSTERED + SPD BADGE)"),
        ("AN_DekaRed_Gun_Idle",        10, (-1.15, -2.95, 1.15), (0.00, -0.15, 1.05), 38.0, "2. GUN_IDLE (AKIMBO DUAL D-MAGNUM)"),
        ("AN_DekaRed_Gun_Shoot_Combo",  9, (-2.35, -1.95, 1.25), (0.00, -0.25, 1.05), 38.0, "3. GUN_SHOOT_COMBO (RECOIL ACTION)"),
        ("AN_DekaRed_Gun_Kata_360",    32, (-2.15, +2.35, 1.28), (0.00,  0.00, 0.98), 38.0, "4. GUN_KATA_360 (SPIN BURST)"),
        ("AN_DekaRed_Hybrid_Magnum",   36, (-1.95, -1.85, 1.32), (0.00, -0.35, 1.18), 42.0, "5. HYBRID_MAGNUM (COMBINED ULTIMATE!)"),
        ("AN_DekaRed_Air_Dropshot",    16, (-2.55, -2.35, 1.30), (0.00, -0.15, 1.12), 36.0, "6. AIR_DROPSHOT (JUMP DOWNWARD AIM)"),
    ]

    imgs = []
    for idx, (cname, fr, cloc, ctgt, lens, label) in enumerate(panels):
        arm_obj.animation_data.action = None
        for tr in arm_obj.animation_data.nla_tracks:
            tr.mute = (tr.name != cname)
        scene.frame_set(fr)
        cd.lens = lens
        cam.location = Vector(cloc)
        cam.rotation_euler = (Vector(ctgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()

        p_path = os.path.join(tmp_dir, f"_dr_mocap_p{idx}.png")
        scene.render.filepath = p_path
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(p_path, check_existing=False)
        w, h = im.size
        arr = np.array(im.pixels[:], dtype=np.float32).reshape((h, w, 4))
        bpy.data.images.remove(im)
        if os.path.isfile(p_path):
            os.remove(p_path)
        imgs.append((arr, label))

    FONT = {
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
        "R": ["11110","10001","10001","11110","10100","10010","10001"],
        "S": ["01111","10000","10000","01110","00001","00001","11110"],
        "T": ["11111","00100","00100","00100","00100","00100","00100"],
        "U": ["10001","10001","10001","10001","10001","10001","01110"],
        "W": ["10001","10001","10001","10101","10101","11011","10001"],
        "Y": ["10001","10001","01010","00100","00100","00100","00100"],
        "0": ["01110","10011","10101","10101","11001","10001","01110"],
        "1": ["00100","01100","00100","00100","00100","00100","01110"],
        "2": ["01110","10001","00001","00110","01000","10000","11111"],
        "3": ["11110","00001","00001","01110","00001","00001","11110"],
        "4": ["00010","00110","01010","10010","11111","00010","00010"],
        "5": ["11111","10000","11110","00001","00001","10001","01110"],
        "6": ["00110","01000","10000","11110","10001","10001","01110"],
        " ": ["00000","00000","00000","00000","00000","00000","00000"],
        "-": ["00000","00000","00000","11111","00000","00000","00000"],
        "+": ["00000","00100","00100","11111","00100","00100","00000"],
        ".": ["00000","00000","00000","00000","00000","01100","01100"],
        "(": ["00010","00100","01000","01000","01000","00100","00010"],
        ")": ["01000","00100","00010","00010","00010","00100","01000"],
        "!": ["00100","00100","00100","00100","00100","00000","00100"],
        "_": ["00000","00000","00000","00000","00000","00000","11111"],
    }

    def stamp(panel, text):
        h, w, _ = panel.shape
        sc = 2
        bar_h = 7 * sc + 14
        panel[h - bar_h:h, :, :3] = panel[h - bar_h:h, :, :3] * 0.20 + np.array([0.05, 0.05, 0.09], dtype=np.float32) * 0.80
        panel[h - bar_h:h - bar_h + 2, :, :3] = np.array([0.92, 0.22, 0.18], dtype=np.float32)
        cx = 10
        top_y = h - 7
        for ch in text.upper():
            g = FONT.get(ch, FONT[" "])
            for ri, row in enumerate(g):
                for ci, bit in enumerate(row):
                    if bit == "1":
                        y0 = top_y - (ri + 1) * sc + 1
                        y1 = top_y - ri * sc + 1
                        x0 = cx + ci * sc
                        x1 = x0 + sc
                        if 0 <= y0 and y1 <= h and x1 <= w:
                            panel[y0:y1, x0:x1, :3] = np.array([0.96, 0.97, 1.00], dtype=np.float32)
            cx += 6 * sc

    for arr, label in imgs:
        stamp(arr, label)

    grid = np.zeros((1080, 1920, 4), dtype=np.float32)
    grid[540:1080,    0: 640, :] = imgs[0][0]
    grid[540:1080,  640:1280, :] = imgs[1][0]
    grid[540:1080, 1280:1920, :] = imgs[2][0]
    grid[  0: 540,    0: 640, :] = imgs[3][0]
    grid[  0: 540,  640:1280, :] = imgs[4][0]
    grid[  0: 540, 1280:1920, :] = imgs[5][0]
    bcol = np.array([0.90, 0.22, 0.18, 1.0], dtype=np.float32)
    grid[539:541, :, :] = bcol
    grid[:, 639:641, :] = bcol
    grid[:, 1279:1281, :] = bcol

    out_im = bpy.data.images.new("DR_Mocap_QA_1920x1080", width=1920, height=1080, alpha=False)
    out_im.pixels.foreach_set(grid.ravel())
    out_im.filepath_raw = QA_PNG
    out_im.file_format = "PNG"
    out_im.save()
    bpy.data.images.remove(out_im)
    print(f"[QA PNG] Saved 1920x1080 6-panel board -> {QA_PNG} ({os.path.getsize(QA_PNG)/1024:.1f} KB)")


def main():
    ensure_backup()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = int(TARGET_FPS)

    col_export = bpy.data.collections.new("EXPORT_DEKARED")
    bpy.context.scene.collection.children.link(col_export)

    mats = create_pbr_materials()
    parts, joints, body_subtags = import_unwarped_dekared_parts(col_export, mats)
    arm_obj = build_live_game_armature(col_export, joints)
    skin_all_meshes_rigid(parts, arm_obj, col_export, body_subtags)

    cal = build_target_calibration(arm_obj, joints)
    build_all_38_clips(arm_obj, parts["body"], cal)
    verify_gun_alignment(arm_obj)
    export_all_outputs(arm_obj, parts)
    render_6panel_qa(arm_obj)

    print("BUILD_DEKARED_REAL_MOCAP_COMPLETE")


if __name__ == "__main__":
    main()
