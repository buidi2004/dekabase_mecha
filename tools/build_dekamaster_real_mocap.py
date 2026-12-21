#!/usr/bin/env python3
"""Build 100% UNWARPED, RIGID-ARMOR, REAL-MOCAP-ANIMATED DekaMaster (#100) GLB + BLEND.

Replaces procedural animations with mathematically exact world-space rest-pose delta
retargeting from verified real motion capture libraries:
  - Quaternius Universal Animation Library (AnimationLibrary_Godot_Standard.gltf)
  - Bandai Namco Research Motion Dataset (8 Japanese combat/action BVH files)

Architecture:
  1. 100% unwarped SPD - Shadow Ranger.obj normalized isotropically to exact 1.820m height,
     grounded at Z=0.000m, X centered at 0.0, facing -Y forward (Blender standard -> +Z glTF).
  2. Exact 26-bone live-game skeleton ARM_DekaMaster compatible with:
       - scripts/gameplay/dekamaster_controller.gd
       - scripts/gameplay/universal_walkable_bridge.gd
       - scripts/mecha/dekabase_commander_controller.gd
  3. 100% rigid armor weights (Weight=1.0 on Anubis Helmet, "100" Chest Cuirass & V-Collar,
     Belt & Left-Hip Holster, Rigid Gloves, Prop_DSwordVega, Prop_MasterLicense), UV-seam sync,
     <=4 influences, 0 leaks, all 9 2K/1K PBR textures packed.
  4. T-pose calibrated world-space delta retargeting (zero twisted bones, zero backward knees),
     exact quaternion hemisphere continuity, in-place XY centering, vertical Z scaling +
     per-frame lowest-vertex ground clamp (Z >= 0.000m), seated Captain Chair alignment,
     millimeter-locked R_hand sword grip + sheath docking + handoff timing synced to Godot's
     _DekaMasterWeaponLockModifier.
  5. All 38 AN_DekaMaster_* clips baked cleanly at 30fps as NLA tracks -> exported to:
       - assets/models/dekamaster.glb
       - blender/dekamaster.blend
       - exports/dekamaster_anim_kit/dekamaster_with_real_mocap.glb
  6. Renders 4-pose studio PBR sanity check sheet for visual verification.

Usage:
  /home/buidi/.local/bin/blender --background --python-exit-code 1 --python tools/build_dekamaster_real_mocap.py
"""

from __future__ import annotations

import json
import math
import os
import shutil
import struct
from collections import defaultdict, deque
from typing import Dict, List, Optional, Sequence, Tuple

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
SRC_OBJ = os.path.join(ROOT, "work", "legacy_wars_shadow_ranger", "SPD - Shadow Ranger.obj")
TEX_SRC_DIR = os.path.join(ROOT, "assets", "textures", "dekamaster")

QUATERNIUS_GLTF = os.path.join(
    ROOT, "assets", "animations", "dekamaster_mocap", "quaternius", "AnimationLibrary_Godot_Standard.gltf"
)
BANDAI_DIR = os.path.join(
    ROOT, "assets", "animations", "dekamaster_mocap", "bandai_namco"
)

OUT_GLB = os.path.join(ROOT, "assets", "models", "dekamaster.glb")
OUT_BLEND = os.path.join(ROOT, "blender", "dekamaster.blend")
OUT_KIT_GLB = os.path.join(ROOT, "exports", "dekamaster_anim_kit", "dekamaster_with_real_mocap.glb")
BACKUP_GLB = os.path.join(ROOT, "work", "dekamaster_pre_mocap_backup.glb")

CHECK_PNG = "/home/buidi/.gemini/antigravity/brain/82aeaa76-b952-4654-b972-12b3f7052811/scratch/dm_mocap_blender_check.png"

TARGET_HEIGHT = 1.820
TARGET_FPS = 30.0
QUATERNIUS_FPS = 24.0
BANDAI_FPS = 30.0

# Exact measured native 1.820m unwarped A-pose joint centers (SPD - Shadow Ranger.obj)
JOINTS = {
    "root":          Vector(( 0.000,  0.000, 0.000)),
    "root_tail":     Vector(( 0.000, -0.350, 0.000)),

    "pelvis":        Vector(( 0.000, -0.024, 0.960)),
    "spine_01":      Vector(( 0.000, -0.024, 1.095)),
    "spine_02":      Vector(( 0.000, -0.020, 1.185)),
    "chest":         Vector(( 0.000,  0.000, 1.275)),
    "neck":          Vector(( 0.000, +0.018, 1.485)),
    "head":          Vector(( 0.000, -0.008, 1.545)),
    "head_top":      Vector(( 0.000, -0.025, 1.820)),

    "L_clavicle":    Vector((+0.055, +0.028, 1.425)),
    "L_arm_upper":   Vector((+0.195, +0.055, 1.385)),
    "L_arm_lower":   Vector((+0.350, +0.090, 1.180)),
    "L_hand":        Vector((+0.482, +0.050, 1.022)),
    "L_hand_end":    Vector((+0.545, +0.020, 0.875)),

    "R_clavicle":    Vector((-0.055, +0.028, 1.425)),
    "R_arm_upper":   Vector((-0.195, +0.055, 1.385)),
    "R_arm_lower":   Vector((-0.350, +0.090, 1.180)),
    "R_hand":        Vector((-0.482, +0.050, 1.022)),
    "R_hand_end":    Vector((-0.545, +0.020, 0.875)),

    "L_leg_upper":   Vector((+0.102, -0.024, 0.920)),
    "L_leg_lower":   Vector((+0.118, +0.006, 0.495)),
    "L_foot":        Vector((+0.138, +0.055, 0.095)),
    "L_toe":         Vector((+0.160, -0.055, 0.032)),
    "L_toe_end":     Vector((+0.170, -0.155, 0.028)),

    "R_leg_upper":   Vector((-0.102, -0.024, 0.920)),
    "R_leg_lower":   Vector((-0.118, +0.006, 0.495)),
    "R_foot":        Vector((-0.138, +0.055, 0.095)),
    "R_toe":         Vector((-0.160, -0.055, 0.032)),
    "R_toe_end":     Vector((-0.170, -0.155, 0.028)),

    # Left-hip rear sheath clasp seated cleanly against the outer-rear corner of the black holster loop:
    # - hanging L_hand clears holster/crossguard cleanly in Idle_Stand
    # - pommel stays cleanly below the red belt upper rim (Z ~ 1.02m) with no floating air gap
    # - sleek thigh-hugging ~17.5 deg backward rake / ~10.7 deg outward cant (NO ~45 deg stiff tail!)
    "sheath_head":   Vector((+0.235, +0.095, 0.962)),
    # Katana-style hip carry: ~50 deg off vertical, raked well BEHIND the thigh (no cane-like vertical pole, no ground/leg touching)
    "sheath_dir":    Vector((+0.180, +0.620, -0.760)).normalized(),

    # Left-hip Master License holster socket
    "license_head":  Vector((+0.188, -0.008, 0.972)),
    "license_tail":  Vector((+0.188, -0.008, 1.092)),
}

# Strict top-down hierarchy order for core body bones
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

FINGER_GROUPS: Tuple[str, ...] = ("index", "middle", "ring", "pinky")
FINGER_BONES_L: Tuple[str, ...] = tuple(
    [f"L_{g}_{s}" for g in FINGER_GROUPS for s in ("01", "02", "03")] + ["L_thumb_01", "L_thumb_02"]
)
FINGER_BONES_R: Tuple[str, ...] = tuple(
    [f"R_{g}_{s}" for g in FINGER_GROUPS for s in ("01", "02", "03")] + ["R_thumb_01", "R_thumb_02"]
)
ALL_FINGER_BONES: Tuple[str, ...] = FINGER_BONES_L + FINGER_BONES_R

ALL_26_BONES: Tuple[str, ...] = (
    "root",
    *BODY_CHAIN_ORDER,
    "weapon_sheath",
    "weapon_sword",
    "weapon_license",
    *ALL_FINGER_BONES,
)

SCABBARD_SHORTEN = 0.78  # compact scabbard length factor (tip clears knee/calf height)
SCABBARD_TIP_LEN = 0.865 * SCABBARD_SHORTEN

# Quaternius bone mapping (src -> tgt)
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
    # R_toe handled cleanly via Foot_R because 7 Bandai BVHs have zero-length Toes_R End Site!
}


def _ortho_basis(x_col: Sequence[float], y_col: Sequence[float], z_col: Sequence[float]) -> Matrix:
    """Build exact right-handed 3x3 orthonormal matrix from world-space column vectors (X, Y, Z)."""
    vy = Vector(y_col).normalized()
    vz = Vector(z_col)
    vz = (vz - vy * vz.dot(vy)).normalized()
    vx = vy.cross(vz).normalized()
    if vx.dot(Vector(x_col)) < 0.0:
        vx = -vx
    vz = vx.cross(vy).normalized()
    return Matrix((vx, vy, vz)).transposed()


# Exact Bandai Namco canonical T-pose world-space 3x3 matrices (verified from Maya local-X hierarchy!)
# Every column is the bone's Blender local (X, Y, Z) axis when the actor stands in canonical T-pose facing -Y:
#   - Arms horizontal along +X (L) / -X (R), palms DOWN (-Z), thumbs FORWARD (-Y)
#   - Spine upright (+Z), Legs vertical (-Z), Feet flat pointing -Y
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


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / max(1e-8, edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def ensure_backup():
    if os.path.isfile(OUT_GLB) and not os.path.isfile(BACKUP_GLB):
        os.makedirs(os.path.dirname(BACKUP_GLB), exist_ok=True)
        shutil.copy2(OUT_GLB, BACKUP_GLB)
        print(f"[BACKUP] Backed up old GLB -> {BACKUP_GLB}")
    elif os.path.isfile(BACKUP_GLB):
        print(f"[BACKUP] Verified existing backup: {BACKUP_GLB} ({os.path.getsize(BACKUP_GLB)/1024:.1f} KB)")


# ---------------------------------------------------------------------------
# 1. Materials & Unwarped Mesh Loader (100% Pass-1 Verified Fidelity)
# ---------------------------------------------------------------------------

def get_or_create_gltf_ao_group():
    ng = bpy.data.node_groups.get("glTF Material Output")
    if ng is None:
        ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return ng


def create_pbr_materials():
    """Create full packed 2K/1K glTF 2.0 ORM PBR materials directly from assets/textures/dekamaster."""
    def load_img(fname, cs="sRGB"):
        p = os.path.join(TEX_SRC_DIR, fname)
        if not os.path.isfile(p):
            raise FileNotFoundError(f"Missing required PBR texture: {p}")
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

    def build_mat(name, alb_f, orm_f, nrm_f=None, emit_f=None, emit_str=0.0, spec_ior=0.52):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        out.location = (400, 0)
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.location = (100, 0)
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        t_alb = nt.nodes.new("ShaderNodeTexImage")
        t_alb.location = (-350, 260)
        t_alb.image = load_img(alb_f, "sRGB")
        nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

        t_orm = nt.nodes.new("ShaderNodeTexImage")
        t_orm.location = (-350, -20)
        t_orm.image = load_img(orm_f, "Non-Color")
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        sep.location = (-80, -20)
        nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

        ao_node = nt.nodes.new("ShaderNodeGroup")
        ao_node.location = (140, 240)
        ao_node.node_tree = gltf_ao_ng
        nt.links.new(sep.outputs["Red"], ao_node.inputs["Occlusion"])

        if nrm_f:
            t_nrm = nt.nodes.new("ShaderNodeTexImage")
            t_nrm.location = (-350, -300)
            t_nrm.image = load_img(nrm_f, "Non-Color")
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.location = (-80, -300)
            nmap.inputs["Strength"].default_value = 1.0
            nt.links.new(t_nrm.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

        if emit_f:
            t_em = nt.nodes.new("ShaderNodeTexImage")
            t_em.location = (-350, -560)
            t_em.image = load_img(emit_f, "sRGB")
            nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit_str

        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = spec_ior
        return m

    return {
        "body": build_mat(
            "Mat_DekaMaster_Body",
            "lw_shadow_alb.png", "lw_shadow_orm.png", "lw_shadow_nrm.png",
            emit_f="lw_shadow_emit.png", emit_str=1.5, spec_ior=0.52,
        ),
        "saber": build_mat(
            "Mat_DekaMaster_DSwordVega",
            "lw_saber_alb.png", "lw_saber_orm.png", "lw_saber_nrm.png",
            spec_ior=0.60,
        ),
        "license": build_mat(
            "Mat_DekaMaster_MasterLicense",
            "lw_beeper_alb.png", "lw_beeper_orm.png",
            spec_ior=0.52,
        ),
        "scabbard": build_mat(
            "Mat_DekaMaster_Scabbard",
            "dekamaster_scabbard_alb.png", "dekamaster_scabbard_orm.png",
            spec_ior=0.56,
        ),
    }


def generate_scabbard_textures():
    """Generate crisp 512x512 packed PBR albedo + ORM textures for the closed tactical D-Sword Vega scabbard using numpy + bpy."""
    alb_p = os.path.join(TEX_SRC_DIR, "dekamaster_scabbard_alb.png")
    orm_p = os.path.join(TEX_SRC_DIR, "dekamaster_scabbard_orm.png")
    W, H = 512, 512

    # Note: image rows run bottom(0=chape tip) -> top(H-1=pommel cap), matching Blender UV V=[0..1].
    alb = np.empty((H, W, 4), dtype=np.float32)
    orm = np.empty((H, W, 4), dtype=np.float32)
    alb[..., 3] = 1.0
    orm[..., 3] = 1.0

    # Diagonal matte dark tactical carbon-gunmetal weave
    yy, xx = np.mgrid[0:H, 0:W]
    checker = ((xx // 8 + yy // 8) % 2 == 0)
    base_c = np.where(checker, 28.0, 19.0) / 255.0
    alb[..., 0] = base_c
    alb[..., 1] = (np.where(checker, 32.0, 23.0)) / 255.0
    alb[..., 2] = (np.where(checker, 40.0, 30.0)) / 255.0
    orm[..., 0] = 235.0 / 255.0  # AO
    orm[..., 1] = 138.0 / 255.0  # Roughness (~0.54)
    orm[..., 2] = 125.0 / 255.0  # Metallic (~0.49)

    def _fill_top(y0, y1, x0, x1, rgb, o_rgb):
        # y0, y1 measured from top (0=pommel cap, 512=tip chape)
        r0, r1 = H - y1, H - y0
        alb[r0:r1, x0:x1, 0:3] = np.array(rgb, dtype=np.float32) / 255.0
        orm[r0:r1, x0:x1, 0:3] = np.array(o_rgb, dtype=np.float32) / 255.0

    # Closed hilt cap (y in [0, 68]) — dark charcoal grip + silver pommel end + red ring
    _fill_top(0, 68, 0, W, (32, 35, 42), (220, 155, 70))
    _fill_top(0, 18, 0, W, (148, 160, 178), (245, 72, 225))
    _fill_top(18, 25, 0, W, (185, 34, 38), (235, 92, 165))

    # Throat collar ferrule (y in [68, 108]) — brushed tactical silver + SPD red ring
    _fill_top(68, 94, 0, W, (138, 152, 172), (240, 78, 220))
    _fill_top(94, 108, 0, W, (195, 30, 36), (235, 92, 165))

    # Sleek SPD metallic red spine inlay stripe + flanking steel-blue bevel accents
    _fill_top(108, 466, 240, 272, (185, 28, 34), (238, 86, 175))
    _fill_top(114, 460, 226, 236, (70, 130, 198), (238, 82, 200))
    _fill_top(114, 460, 276, 286, (70, 130, 198), (238, 82, 200))

    # Panel seam bands across scabbard body
    for sy in (210, 330, 446):
        _fill_top(sy, sy + 5, 0, W, (12, 14, 18), (150, 170, 90))

    # Closed tip chape cap (y in [464, 512]) — armored brushed silver + thin red band
    _fill_top(464, 474, 0, W, (195, 30, 36), (235, 92, 165))
    _fill_top(474, 512, 0, W, (134, 148, 168), (242, 74, 224))

    os.makedirs(TEX_SRC_DIR, exist_ok=True)
    for arr, path, cs in ((alb, alb_p, "sRGB"), (orm, orm_p, "Non-Color")):
        im = bpy.data.images.new(os.path.basename(path), width=W, height=H, alpha=False)
        im.colorspace_settings.name = cs
        im.pixels.foreach_set(arr.ravel())
        im.filepath_raw = path
        im.file_format = "PNG"
        im.save()
        bpy.data.images.remove(im)


def build_closed_scabbard_mesh(mats):
    """Build a sleek, manifold, chamfered closed dark tactical scabbard mesh in weapon_sword bone space."""
    bm = bmesh.new()
    # Hexagonal bevelled cross-section rings: (y_along_bone, half_x_thickness, half_z_width)
    # y < 0.06 is compact closed grip/pommel cap; y in [0.06, 0.865] is closed dark tactical scabbard!
    rings_spec = [
        (-0.085, 0.015, 0.022),  # closed pommel cap tip
        (-0.068, 0.021, 0.030),  # pommel shoulder
        (+0.055, 0.021, 0.030),  # grip top
        (+0.068, 0.024, 0.039),  # throat ferrule lip
        (+0.115, 0.024, 0.039),  # throat ferrule bottom
        (+0.130, 0.019, 0.034),  # scabbard body upper
        (+0.500, 0.018, 0.032),  # scabbard body mid
        (+0.805, 0.016, 0.028),  # scabbard body lower
        (+0.818, 0.019, 0.031),  # chape ferrule collar
        (+0.856, 0.016, 0.026),  # chape taper
        (+0.865, 0.008, 0.013),  # closed tip cap
    ]
    # 8-vertex chamfered tactical octagon profile
    prof = [
        (-0.55, -1.00), (+0.55, -1.00),
        (+1.00, -0.50), (+1.00, +0.50),
        (+0.55, +1.00), (-0.55, +1.00),
        (-1.00, +0.50), (-1.00, -0.50),
    ]
    uv_layer = bm.loops.layers.uv.new("UVMap")
    ring_verts = []
    for y_pos, hx, hz in rings_spec:
        rv = [bm.verts.new(Vector((px * hx, y_pos * SCABBARD_SHORTEN, pz * hz))) for px, pz in prof]
        ring_verts.append(rv)

    n_seg = len(prof)
    y_min, y_max = rings_spec[0][0], rings_spec[-1][0]
    for ri in range(len(ring_verts) - 1):
        r0, r1 = ring_verts[ri], ring_verts[ri + 1]
        v0 = 1.0 - (rings_spec[ri][0] - y_min) / (y_max - y_min)
        v1 = 1.0 - (rings_spec[ri + 1][0] - y_min) / (y_max - y_min)
        for si in range(n_seg):
            sn = (si + 1) % n_seg
            u0 = si / float(n_seg)
            u1 = (si + 1) / float(n_seg)
            f = bm.faces.new((r0[si], r0[sn], r1[sn], r1[si]))
            f.smooth = False
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    # Close both ends cleanly (manifold solid!)
    f_bot = bm.faces.new(list(reversed(ring_verts[0])))
    for lp in f_bot.loops:
        lp[uv_layer].uv = (0.5, 0.99)
    f_top = bm.faces.new(ring_verts[-1])
    for lp in f_top.loops:
        lp[uv_layer].uv = (0.5, 0.01)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Prop_DSwordVega_Sheath_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["scabbard"])
    obj = bpy.data.objects.new("Prop_DSwordVega_Sheath", me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def import_unwarped_meshes(mats):
    """Import SPD - Shadow Ranger.obj with ZERO warping, purely isotropic scale + grounding."""
    bpy.ops.wm.obj_import(filepath=SRC_OBJ)
    bpy.context.view_layer.update()

    raw_body = bpy.data.objects["RngM_S13_T1_shadow_msh_0"]
    raw_saber = bpy.data.objects["RngM_S13_T1_shadow_saber_msh_0"]
    raw_beeper = bpy.data.objects["RngM_S13_T1_beeper_msh_0"]

    M_b = raw_body.matrix_world.copy()
    raw_body.parent = None
    raw_body.matrix_world = Matrix.Identity(4)
    bpts = [M_b @ v.co for v in raw_body.data.vertices]
    zmin, zmax = min(p.z for p in bpts), max(p.z for p in bpts)
    xmin, xmax = min(p.x for p in bpts), max(p.x for p in bpts)
    ymin, ymax = min(p.y for p in bpts), max(p.y for p in bpts)
    cx = 0.5 * (xmin + xmax)
    cy = 0.5 * (ymin + ymax)
    sc = TARGET_HEIGHT / (zmax - zmin)

    for vi, p in enumerate(bpts):
        raw_body.data.vertices[vi].co = Vector(((p.x - cx) * sc, (p.y - cy) * sc, (p.z - zmin) * sc))
    for poly in raw_body.data.polygons:
        poly.use_smooth = True
    raw_body.data.materials.clear()
    raw_body.data.materials.append(mats["body"])
    if raw_body.data.uv_layers:
        raw_body.data.uv_layers[0].name = "UVMap"
    raw_body.data.update()
    raw_body.name = "DekaMaster_Body"
    raw_body.data.name = "DekaMaster_Body_Mesh"

    # Prop_DSwordVega centered at handle grip (0,0,0), blade along +Z
    M_s = raw_saber.matrix_world.copy()
    raw_saber.parent = None
    raw_saber.matrix_world = Matrix.Identity(4)
    spts_norm = [
        Vector((((M_s @ v.co).x - cx) * sc, ((M_s @ v.co).y - cy) * sc, ((M_s @ v.co).z - zmin) * sc))
        for v in raw_saber.data.vertices
    ]
    saber_grip = Vector((-0.6770, -0.0294, 0.4950))
    for vi, p in enumerate(spts_norm):
        raw_saber.data.vertices[vi].co = p - saber_grip
    for poly in raw_saber.data.polygons:
        poly.use_smooth = True
    raw_saber.data.materials.clear()
    raw_saber.data.materials.append(mats["saber"])
    if raw_saber.data.uv_layers:
        raw_saber.data.uv_layers[0].name = "UVMap"
    raw_saber.data.update()
    raw_saber.name = "Prop_DSwordVega"
    raw_saber.data.name = "Prop_DSwordVega_Mesh"

    # Prop_MasterLicense centered at geometric center (0,0,0)
    M_l = raw_beeper.matrix_world.copy()
    raw_beeper.parent = None
    raw_beeper.matrix_world = Matrix.Identity(4)
    lpts_norm = [
        Vector((((M_l @ v.co).x - cx) * sc, ((M_l @ v.co).y - cy) * sc, ((M_l @ v.co).z - zmin) * sc))
        for v in raw_beeper.data.vertices
    ]
    lic_center = Vector((
        0.5 * (min(p.x for p in lpts_norm) + max(p.x for p in lpts_norm)),
        0.5 * (min(p.y for p in lpts_norm) + max(p.y for p in lpts_norm)),
        0.5 * (min(p.z for p in lpts_norm) + max(p.z for p in lpts_norm)),
    ))
    for vi, p in enumerate(lpts_norm):
        raw_beeper.data.vertices[vi].co = p - lic_center
    for poly in raw_beeper.data.polygons:
        poly.use_smooth = True
    raw_beeper.data.materials.clear()
    raw_beeper.data.materials.append(mats["license"])
    if raw_beeper.data.uv_layers:
        raw_beeper.data.uv_layers[0].name = "UVMap"
    raw_beeper.data.update()
    raw_beeper.name = "Prop_MasterLicense"
    raw_beeper.data.name = "Prop_MasterLicense_Mesh"

    for m in list(bpy.data.materials):
        if m.users == 0 and m != mats.get("scabbard"):
            bpy.data.materials.remove(m)

    b_zs = [v.co.z for v in raw_body.data.vertices]
    print(f"[MESH] DekaMaster_Body: {len(raw_body.data.vertices)} verts, Z=[{min(b_zs):.4f},{max(b_zs):.4f}] | "
          f"Prop_DSwordVega: {len(raw_saber.data.vertices)} verts | Prop_MasterLicense: {len(raw_beeper.data.vertices)} verts")
    return raw_body, raw_saber, raw_beeper


# ---------------------------------------------------------------------------
# 2. Exact Live-Game 26-Bone Unwarped Armature + Rigid Armor Skinning
# ---------------------------------------------------------------------------

def build_live_game_armature(col):
    sh_h = JOINTS["sheath_head"]
    sh_d = JOINTS["sheath_dir"]
    specs = [
        # (name, head, tail, parent, connected, roll_vec, body_deform_during_heat)
        ("root",           JOINTS["root"],         JOINTS["root_tail"],     None,           False, Vector((0, 0, 1)),  False),
        ("pelvis",         JOINTS["pelvis"],       JOINTS["spine_01"],      "root",         False, Vector((0, -1, 0)), True),
        ("spine_01",       JOINTS["spine_01"],     JOINTS["spine_02"],      "pelvis",       True,  Vector((0, -1, 0)), True),
        ("spine_02",       JOINTS["spine_02"],     JOINTS["chest"],         "spine_01",     True,  Vector((0, -1, 0)), True),
        ("chest",          JOINTS["chest"],        JOINTS["neck"],          "spine_02",     True,  Vector((0, -1, 0)), True),
        ("neck",           JOINTS["neck"],         JOINTS["head"],          "chest",        True,  Vector((0, -1, 0)), True),
        ("head",           JOINTS["head"],         JOINTS["head_top"],      "neck",         True,  Vector((0, -1, 0)), True),

        ("L_clavicle",     JOINTS["L_clavicle"],   JOINTS["L_arm_upper"],   "chest",        False, Vector((0, 0, 1)),  True),
        ("L_arm_upper",    JOINTS["L_arm_upper"],  JOINTS["L_arm_lower"],   "L_clavicle",   True,  Vector((0, 0, 1)),  True),
        ("L_arm_lower",    JOINTS["L_arm_lower"],  JOINTS["L_hand"],        "L_arm_upper",  True,  Vector((0, 0, 1)),  True),
        ("L_hand",         JOINTS["L_hand"],       JOINTS["L_hand_end"],    "L_arm_lower",  True,  Vector((0, 0, 1)),  True),

        ("R_clavicle",     JOINTS["R_clavicle"],   JOINTS["R_arm_upper"],   "chest",        False, Vector((0, 0, 1)),  True),
        ("R_arm_upper",    JOINTS["R_arm_upper"],  JOINTS["R_arm_lower"],   "R_clavicle",   True,  Vector((0, 0, 1)),  True),
        ("R_arm_lower",    JOINTS["R_arm_lower"],  JOINTS["R_hand"],        "R_arm_upper",  True,  Vector((0, 0, 1)),  True),
        ("R_hand",         JOINTS["R_hand"],       JOINTS["R_hand_end"],    "R_arm_lower",  True,  Vector((0, 0, 1)),  True),

        ("L_leg_upper",    JOINTS["L_leg_upper"],  JOINTS["L_leg_lower"],   "pelvis",       False, Vector((0, -1, 0)), True),
        ("L_leg_lower",    JOINTS["L_leg_lower"],  JOINTS["L_foot"],        "L_leg_upper",  True,  Vector((0, -1, 0)), True),
        ("L_foot",         JOINTS["L_foot"],       JOINTS["L_toe"],         "L_leg_lower",  True,  Vector((0, 0, 1)),  True),
        ("L_toe",          JOINTS["L_toe"],        JOINTS["L_toe_end"],     "L_foot",       True,  Vector((0, 0, 1)),  True),

        ("R_leg_upper",    JOINTS["R_leg_upper"],  JOINTS["R_leg_lower"],   "pelvis",       False, Vector((0, -1, 0)), True),
        ("R_leg_lower",    JOINTS["R_leg_lower"],  JOINTS["R_foot"],        "R_leg_upper",  True,  Vector((0, -1, 0)), True),
        ("R_foot",         JOINTS["R_foot"],       JOINTS["R_toe"],         "R_leg_lower",  True,  Vector((0, 0, 1)),  True),
        ("R_toe",          JOINTS["R_toe"],        JOINTS["R_toe_end"],     "R_foot",       True,  Vector((0, 0, 1)),  True),

        # Exact live-game weapon & prop bones (weapon_sword rest pose == weapon_sheath rest orientation!)
        ("weapon_sheath",  sh_h,                   sh_h + sh_d * 0.22,      "pelvis",       False, Vector((1, 0, 0)),  False),
        ("weapon_sword",   sh_h,                   sh_h + sh_d * 0.85,      "root",         False, Vector((1, 0, 0)),  False),
        ("weapon_license", JOINTS["license_head"], JOINTS["license_tail"],  "root",         False, Vector((0, -1, 0)), False),
    ]

    # Add 28 real articulated finger bones (4 fingers x 3 phalanges + thumb x 2 per hand -> 54 bones total!)
    # Exact centers derived from measured normalized SPD - Shadow Ranger.obj hand geometry.
    l_finger_chains = {
        "index":  [Vector((0.548, -0.033, 0.900)), Vector((0.548, -0.034, 0.868)), Vector((0.545, -0.032, 0.840)), Vector((0.541, -0.033, 0.810))],
        "middle": [Vector((0.562, +0.008, 0.900)), Vector((0.566, +0.009, 0.864)), Vector((0.552, +0.016, 0.834)), Vector((0.545, +0.018, 0.807))],
        "ring":   [Vector((0.563, +0.041, 0.896)), Vector((0.569, +0.041, 0.864)), Vector((0.554, +0.039, 0.837)), Vector((0.541, +0.048, 0.811))],
        "pinky":  [Vector((0.560, +0.066, 0.894)), Vector((0.566, +0.066, 0.871)), Vector((0.555, +0.066, 0.845)), Vector((0.544, +0.064, 0.819))],
    }
    l_thumb_chain = [Vector((0.478, -0.022, 0.948)), Vector((0.456, -0.035, 0.910)), Vector((0.440, -0.040, 0.872))]

    for side, sx in (("L", +1.0), ("R", -1.0)):
        parent_hand = f"{side}_hand"
        for grp, pts in l_finger_chains.items():
            prev_p = parent_hand
            for seg_i in range(3):
                h_p = Vector((pts[seg_i].x * sx, pts[seg_i].y, pts[seg_i].z))
                t_p = Vector((pts[seg_i + 1].x * sx, pts[seg_i + 1].y, pts[seg_i + 1].z))
                b_name = f"{side}_{grp}_0{seg_i + 1}"
                # roll_vec = (0, -1, 0) puts bone +Z forward (-Y Blender), so R_z(+a) curls L inward & R_z(-a) curls R inward!
                specs.append((b_name, h_p, t_p, prev_p, seg_i > 0, Vector((0, -1, 0)), False))
                prev_p = b_name
        prev_t = parent_hand
        for ti in range(2):
            h_p = Vector((l_thumb_chain[ti].x * sx, l_thumb_chain[ti].y, l_thumb_chain[ti].z))
            t_p = Vector((l_thumb_chain[ti + 1].x * sx, l_thumb_chain[ti + 1].y, l_thumb_chain[ti + 1].z))
            t_name = f"{side}_thumb_0{ti + 1}"
            specs.append((t_name, h_p, t_p, prev_t, ti > 0, Vector((0, -1, 0)), False))
            prev_t = t_name

    arm_data = bpy.data.armatures.new("ARM_DekaMaster_Data")
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new("ARM_DekaMaster", arm_data)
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
    print(f"[ARMATURE] Built ARM_DekaMaster with {len(arm_data.bones)} bones")
    return arm_obj


def find_holster_vertex_indices(body_obj):
    bm = bmesh.new()
    bm.from_mesh(body_obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.verts.ensure_lookup_table()

    visited = [False] * len(bm.verts)
    holster_coords = []
    for v in bm.verts:
        if visited[v.index]:
            continue
        comp = []
        q = deque([v])
        visited[v.index] = True
        while q:
            cur = q.popleft()
            comp.append(cur.co.copy())
            for e in cur.link_edges:
                ov = e.other_vert(cur)
                if not visited[ov.index]:
                    visited[ov.index] = True
                    q.append(ov)
        if len(comp) < 200:
            xs = [p.x for p in comp]
            zs = [p.z for p in comp]
            if min(xs) > 0.14 and max(zs) < 1.06 and min(zs) > 0.80:
                holster_coords.extend(comp)
    bm.free()

    holster_idx = set()
    if holster_coords:
        kd = KDTree(len(holster_coords))
        for i, co in enumerate(holster_coords):
            kd.insert(co, i)
        kd.balance()
        for v in body_obj.data.vertices:
            _, _, dist = kd.find(v.co)
            if dist < 0.001:
                holster_idx.add(v.index)
    return holster_idx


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


def skin_body_with_rigid_armor(body_obj, arm_obj, col):
    """Welded-proxy ARMATURE_AUTO base + 100% rigid armor locks on helmet, '100' cuirass, belt/holster, gloves."""
    proxy_mesh = body_obj.data.copy()
    proxy_obj = bpy.data.objects.new("_TMP_WELDED_PROXY", proxy_mesh)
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

    body_obj.vertex_groups.clear()
    for bn in BODY_CHAIN_ORDER:
        body_obj.vertex_groups.new(name=bn)

    for v in body_obj.data.vertices:
        _, p_idx, _ = kd.find(v.co)
        wdict = _get_v_wdict(proxy_obj, p_idx, proxy_idx_to_name)
        _set_v_wdict(body_obj, v.index, wdict)

    bpy.data.objects.remove(proxy_obj, do_unlink=True)
    bpy.data.meshes.remove(proxy_mesh, do_unlink=True)

    body_obj.parent = arm_obj
    mod = body_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    # Re-enable deform on ALL 26 bones so glTF exports root, weapon_sheath, weapon_sword, weapon_license!
    for b in arm_obj.data.bones:
        b.use_deform = True

    holster_verts = find_holster_vertex_indices(body_obj)
    idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}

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

    l_wr = JOINTS["L_hand"]
    l_hdir = (JOINTS["L_hand_end"] - l_wr).normalized()
    r_wr = JOINTS["R_hand"]
    r_hdir = (JOINTS["R_hand_end"] - r_wr).normalized()

    for v in body_obj.data.vertices:
        vi = v.index
        p = v.co
        ax = abs(p.x)
        wd = _get_v_wdict(body_obj, vi, idx_to_name)

        # Cross-zone leakage purge
        if ax < 0.245 and p.z < 1.185:
            for bn in arm_bones:
                wd.pop(bn, None)
        if ax > 0.270 and p.z > 0.720:
            for bn in leg_hip_bones:
                wd.pop(bn, None)
        if ax > 0.310 and p.z > 0.720:
            for bn in torso_head_bones:
                wd.pop(bn, None)

        # Rigid Left-Hip Holster (100% pelvis)
        if vi in holster_verts:
            _set_v_wdict(body_obj, vi, {"pelvis": 1.0})
            continue

        # Rigid Anubis Helmet (100% head)
        if p.z > 1.525 or (p.z > 1.510 and p.y < -0.095 and ax < 0.105):
            _set_v_wdict(body_obj, vi, {"head": 1.0})
            continue

        # Smooth inner neck transition
        if 1.480 <= p.z <= 1.525 and ax < 0.085 and p.y < 0.095:
            t_nh = smoothstep(1.480, 1.525, p.z)
            t_sn = smoothstep(1.480, 1.500, p.z)
            _set_v_wdict(body_obj, vi, {
                "head": t_nh,
                "neck": (1.0 - t_nh) * t_sn,
                "chest": (1.0 - t_nh) * (1.0 - t_sn),
            })
            continue

        # Rigid Chest "100" Cuirass & V-Collar (100% chest, ZERO arm bleed!)
        x_rigid_chest = 0.160 if p.y < -0.040 else 0.152
        if 1.235 <= p.z <= 1.525 and ax <= x_rigid_chest:
            _set_v_wdict(body_obj, vi, {"chest": 1.0})
            continue

        # Tight deltoid crease transition
        if 1.235 <= p.z <= 1.505 and x_rigid_chest < ax < 0.212:
            t_arm = smoothstep(x_rigid_chest, 0.212, ax)
            for bn in ("neck", "head", "pelvis", "spine_01", "spine_02"):
                wd.pop(bn, None)
            tot_cur = sum(wd.values())
            if tot_cur > 1e-6:
                blended = {"chest": 1.0 - t_arm}
                for bn, w in wd.items():
                    blended[bn] = blended.get(bn, 0.0) + (w / tot_cur) * t_arm
                _set_v_wdict(body_obj, vi, blended)
            else:
                side = "L" if p.x > 0 else "R"
                _set_v_wdict(body_obj, vi, {"chest": 1.0 - t_arm, f"{side}_arm_upper": t_arm})
            continue

        # Ribcage transition
        if 1.185 <= p.z < 1.235 and ax < 0.210:
            t_s2 = smoothstep(1.185, 1.235, p.z)
            _set_v_wdict(body_obj, vi, {"spine_02": 1.0 - t_s2, "chest": t_s2})
            continue

        # Abdomen transition
        if 1.105 <= p.z < 1.185 and ax < 0.210:
            if p.z < 1.140:
                t_sp = smoothstep(1.105, 1.140, p.z)
                _set_v_wdict(body_obj, vi, {"pelvis": 1.0 - t_sp, "spine_01": t_sp})
            else:
                t_s1 = smoothstep(1.140, 1.185, p.z)
                _set_v_wdict(body_obj, vi, {"spine_01": 1.0 - t_s1, "spine_02": t_s1})
            continue

        # Rigid Red Belt + Silver Buckle (100% pelvis)
        if 0.960 <= p.z <= 1.105 and ax < 0.245:
            _set_v_wdict(body_obj, vi, {"pelvis": 1.0})
            continue

        # Upper-hip / groin blend
        if 0.850 <= p.z < 0.960 and ax < 0.245:
            side = "L" if p.x >= 0.0 else "R"
            opp = "R" if side == "L" else "L"
            for bn in (f"{opp}_leg_upper", f"{opp}_leg_lower", "spine_01", "spine_02", "chest"):
                wd.pop(bn, None)
            if ax < 0.032 and p.z > 0.875:
                _set_v_wdict(body_obj, vi, {"pelvis": 1.0})
                continue
            t_hip = smoothstep(0.845, 0.960, p.z)
            tot_cur = sum(wd.values())
            if tot_cur > 1e-6:
                blended = {"pelvis": t_hip}
                for bn, w in wd.items():
                    blended[bn] = blended.get(bn, 0.0) + (w / tot_cur) * (1.0 - t_hip)
                _set_v_wdict(body_obj, vi, blended)
            else:
                _set_v_wdict(body_obj, vi, {"pelvis": t_hip, f"{side}_leg_upper": 1.0 - t_hip})
            continue

        # Rigid Boots & Toes (z < 0.090)
        if p.z < 0.090:
            side = "L" if p.x >= 0.0 else "R"
            y_ball = -0.055
            if p.y < y_ball - 0.015:
                _set_v_wdict(body_obj, vi, {f"{side}_toe": 1.0})
            elif p.y < y_ball + 0.022:
                t_toe = smoothstep(y_ball + 0.022, y_ball - 0.015, p.y)
                _set_v_wdict(body_obj, vi, {f"{side}_foot": 1.0 - t_toe, f"{side}_toe": t_toe})
            else:
                _set_v_wdict(body_obj, vi, {f"{side}_foot": 1.0})
            continue

        # Rigid Gloves past Red Wrist Cuff
        if ax > 0.420 and p.z < 1.085:
            is_left = p.x > 0.0
            side = "L" if is_left else "R"
            p_wr = l_wr if is_left else r_wr
            h_dir = l_hdir if is_left else r_hdir
            s_h = (p - p_wr).dot(h_dir)
            if s_h > 0.024:
                _set_v_wdict(body_obj, vi, {f"{side}_hand": 1.0})
                continue
            elif s_h > -0.012:
                t_h = smoothstep(-0.012, 0.024, s_h)
                _set_v_wdict(body_obj, vi, {f"{side}_arm_lower": 1.0 - t_h, f"{side}_hand": t_h})
                continue

        if wd:
            _set_v_wdict(body_obj, vi, wd)

    # Clean articulated finger & thumb weights on the sculpted hands (leaves wrist/palm solidly on L_hand/R_hand!)
    for bn in ALL_FINGER_BONES:
        if bn not in body_obj.vertex_groups:
            body_obj.vertex_groups.new(name=bn)

    finger_y_bins = [
        ("index",  -0.060, -0.012),
        ("middle", -0.012, +0.028),
        ("ring",   +0.028, +0.055),
        ("pinky",  +0.055, +0.100),
    ]
    f_assigned = 0
    for v in body_obj.data.vertices:
        vi = v.index
        p = v.co
        ax = abs(p.x)
        if p.z > 0.960 or ax < 0.425:
            continue
        side = "L" if p.x > 0.0 else "R"
        # Thumb region (inner anterior digit)
        if ax < 0.506 and p.y < -0.005 and 0.865 <= p.z <= 0.952:
            if p.z > 0.916:
                t = smoothstep(0.952, 0.916, p.z)
                _set_v_wdict(body_obj, vi, {f"{side}_hand": 1.0 - t, f"{side}_thumb_01": t})
            elif p.z > 0.896:
                t = smoothstep(0.916, 0.896, p.z)
                _set_v_wdict(body_obj, vi, {f"{side}_thumb_01": 1.0 - t, f"{side}_thumb_02": t})
            else:
                _set_v_wdict(body_obj, vi, {f"{side}_thumb_02": 1.0})
            f_assigned += 1
            continue
        # 4 main fingers below knuckle line (Z < 0.906, X outside thumb)
        if ax >= 0.505 and p.z < 0.908:
            grp = "middle"
            for gname, y0, y1 in finger_y_bins:
                if y0 <= p.y < y1:
                    grp = gname
                    break
            # Smooth phalanx bands along Z: knuckle (0.908..0.892) -> 01 (0.892..0.866) -> 02 (0.866..0.838) -> 03 (<0.838)
            if p.z > 0.892:
                t = smoothstep(0.908, 0.892, p.z)
                _set_v_wdict(body_obj, vi, {f"{side}_hand": 1.0 - t, f"{side}_{grp}_01": t})
            elif p.z > 0.870:
                _set_v_wdict(body_obj, vi, {f"{side}_{grp}_01": 1.0})
            elif p.z > 0.858:
                t = smoothstep(0.870, 0.858, p.z)
                _set_v_wdict(body_obj, vi, {f"{side}_{grp}_01": 1.0 - t, f"{side}_{grp}_02": t})
            elif p.z > 0.842:
                _set_v_wdict(body_obj, vi, {f"{side}_{grp}_02": 1.0})
            elif p.z > 0.830:
                t = smoothstep(0.842, 0.830, p.z)
                _set_v_wdict(body_obj, vi, {f"{side}_{grp}_02": 1.0 - t, f"{side}_{grp}_03": t})
            else:
                _set_v_wdict(body_obj, vi, {f"{side}_{grp}_03": 1.0})
            f_assigned += 1
    print(f"[FINGERS] Assigned clean articulated phalanx weights to {f_assigned} hand vertices")

    # Coincident UV-seam weight sync
    idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
    buckets = defaultdict(list)
    for v in body_obj.data.vertices:
        key = (int(round(v.co.x * 10000)), int(round(v.co.y * 10000)), int(round(v.co.z * 10000)))
        buckets[key].append(v.index)

    for vids in buckets.values():
        if len(vids) <= 1:
            continue
        merged = defaultdict(float)
        for vi in vids:
            for bn, w in _get_v_wdict(body_obj, vi, idx_to_name).items():
                merged[bn] += w
        if merged:
            for vi in vids:
                _set_v_wdict(body_obj, vi, merged)

    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.005)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

    bones_mid = [(bn, 0.5 * (arm_obj.data.bones[bn].head_local + arm_obj.data.bones[bn].tail_local)) for bn in BODY_CHAIN_ORDER]
    for v in body_obj.data.vertices:
        if len(v.groups) == 0:
            nearest = min(bones_mid, key=lambda x: (x[1] - v.co).length)[0]
            _set_v_wdict(body_obj, v.index, {nearest: 1.0})

    # Verify rigid armor locks mathematically
    idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
    max_inf = max(len(v.groups) for v in body_obj.data.vertices)
    chest_bad = helmet_bad = holster_bad = 0
    for v in body_obj.data.vertices:
        p = v.co
        wd = _get_v_wdict(body_obj, v.index, idx_to_name)
        if abs(p.x) < 0.145 and 1.24 <= p.z <= 1.50 and not (abs(p.x) < 0.085 and p.z > 1.480):
            if wd.get("chest", 0.0) < 0.999 or any(bn in wd for bn in arm_bones):
                chest_bad += 1
        if p.z > 1.525 and wd.get("head", 0.0) < 0.999:
            helmet_bad += 1
        if v.index in holster_verts and wd.get("pelvis", 0.0) < 0.999:
            holster_bad += 1

    print(f"[WEIGHT QA] max_inf={max_inf} | chest_leaks={chest_bad} | helmet_leaks={helmet_bad} | holster_leaks={holster_bad}")
    assert max_inf <= 4 and chest_bad == 0 and helmet_bad == 0 and holster_bad == 0


def skin_props_to_armature(saber_obj, sheath_obj, license_obj, arm_obj):
    """Rigidly skin Prop_DSwordVega -> weapon_sword, Prop_DSwordVega_Sheath -> weapon_sheath, Prop_MasterLicense -> weapon_license."""
    # Prop_DSwordVega local mesh has grip=(0,0,0), blade=+Z, cutting-edge=-X, flat=+/-Y.
    # Map into weapon_sword bone space: bone +Y = blade (+Z), bone +Z = cutting-edge (-X), bone +X = flat (-Y) (det=+1).
    m_sw = arm_obj.data.bones["weapon_sword"].matrix_local
    saber_obj.location = Vector((0.0, 0.0, 0.0))
    saber_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    for v in saber_obj.data.vertices:
        sx, sy, sz = v.co.x, v.co.y, v.co.z
        v.co = m_sw @ Vector((-sy, sz, -sx))
    saber_obj.data.update()

    saber_obj.vertex_groups.clear()
    vg_sw = saber_obj.vertex_groups.new(name="weapon_sword")
    vg_sw.add(list(range(len(saber_obj.data.vertices))), 1.0, "REPLACE")
    saber_obj.parent = arm_obj
    mod_sw = saber_obj.modifiers.new("Armature", "ARMATURE")
    mod_sw.object = arm_obj

    # Prop_DSwordVega_Sheath is built directly in weapon_sheath bone space (y along bone, closed tip at y=0.865)
    m_sh = arm_obj.data.bones["weapon_sheath"].matrix_local
    sheath_obj.location = Vector((0.0, 0.0, 0.0))
    sheath_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    for v in sheath_obj.data.vertices:
        v.co = m_sh @ v.co
    sheath_obj.data.update()

    sheath_obj.vertex_groups.clear()
    vg_sh = sheath_obj.vertex_groups.new(name="weapon_sheath")
    vg_sh.add(list(range(len(sheath_obj.data.vertices))), 1.0, "REPLACE")
    sheath_obj.parent = arm_obj
    mod_sh = sheath_obj.modifiers.new("Armature", "ARMATURE")
    mod_sh.object = arm_obj

    # Prop_MasterLicense in weapon_license rest space (docked flush in left-hip holster)
    m_lic = arm_obj.data.bones["weapon_license"].matrix_local
    license_obj.location = Vector((0.0, 0.0, 0.0))
    license_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    for v in license_obj.data.vertices:
        lx, ly, lz = v.co.x, v.co.y, v.co.z
        v.co = m_lic @ Vector((ly, lz, -lx))
    license_obj.data.update()

    license_obj.vertex_groups.clear()
    vg_lic = license_obj.vertex_groups.new(name="weapon_license")
    vg_lic.add(list(range(len(license_obj.data.vertices))), 1.0, "REPLACE")
    license_obj.parent = arm_obj
    mod_lic = license_obj.modifiers.new("Armature", "ARMATURE")
    mod_lic.object = arm_obj
    print("[PROPS] Skinned Prop_DSwordVega -> weapon_sword, Prop_DSwordVega_Sheath -> weapon_sheath, Prop_MasterLicense -> weapon_license")


# ---------------------------------------------------------------------------
# 3. Target Canonical T-Pose Calibration & Weapon Grip Matrices
# ---------------------------------------------------------------------------

def build_target_calibration(arm_obj):
    """Precompute exact rest matrices, A->T calibration matrices, and calibrated R_hand sword / L_hand license offsets."""
    m_rest_4: Dict[str, Matrix] = {}
    m_rest_3: Dict[str, Matrix] = {}
    m_rest_rel_3: Dict[str, Matrix] = {}
    m_tgt_T: Dict[str, Matrix] = {}
    parents: Dict[str, Optional[str]] = {}

    for b in arm_obj.data.bones:
        m_rest_4[b.name] = b.matrix_local.copy()
        m_rest_3[b.name] = b.matrix_local.to_3x3().copy()
        parents[b.name] = b.parent.name if b.parent else None

    for bn in ALL_26_BONES:
        p = parents[bn]
        if p is not None:
            m_rest_rel_3[bn] = m_rest_3[p].inverted() @ m_rest_3[bn]
        else:
            m_rest_rel_3[bn] = m_rest_3[bn].copy()

    # Build clean anatomical A-pose -> canonical T-pose rotation for each body bone
    for bn in BODY_CHAIN_ORDER:
        b = arm_obj.data.bones[bn]
        rest_y = (b.tail_local - b.head_local).normalized()
        r_a2t = Matrix.Identity(3)

        if bn in ("L_arm_upper", "L_arm_lower", "L_hand"):
            r_a2t = rest_y.rotation_difference(Vector((+1.0, 0.0, 0.0))).to_matrix()
        elif bn in ("R_arm_upper", "R_arm_lower", "R_hand"):
            r_a2t = rest_y.rotation_difference(Vector((-1.0, 0.0, 0.0))).to_matrix()
        elif bn == "L_clavicle":
            r_a2t = rest_y.rotation_difference(Vector((+1.0, 0.0, 0.0))).to_matrix()
        elif bn == "R_clavicle":
            r_a2t = rest_y.rotation_difference(Vector((-1.0, 0.0, 0.0))).to_matrix()
        elif bn in ("L_leg_upper", "L_leg_lower", "R_leg_upper", "R_leg_lower"):
            r_a2t = rest_y.rotation_difference(Vector((0.0, 0.0, -1.0))).to_matrix()
        elif bn in ("L_foot", "R_foot", "L_toe", "R_toe"):
            # Remove slight rest toe-out yaw (~10 deg) while preserving exact flat sole pitch!
            horiz = Vector((rest_y.x, rest_y.y, 0.0))
            if horiz.length > 1e-4:
                yaw_err = math.atan2(horiz.x, -horiz.y)
                r_a2t = Matrix.Rotation(yaw_err, 3, "Z")

        m_tgt_T[bn] = r_a2t @ m_rest_3[bn]

    # Calibrated weapon_sword transform in R_hand local space:
    # In unwarped rest pose, DekaMaster's closed right fist palm hollow is at (-0.512, +0.015, 0.922).
    # Blade (+Y of weapon_sword) extends straight forward-down out of the thumb-index side of the closed fist
    # along (-0.08, -0.94, -0.33). Local +Z (top spine) aligns upward so local -Z (finger guard / cutting edge)
    # faces forward-down in ready stance, up in jodan overhead, and cleanly down into downward strikes!
    grip_pos = Vector((-0.512, +0.015, 0.922))
    grip_y = Vector((-0.08, -0.94, -0.33)).normalized()
    grip_z = Vector((0.0, -0.33, +0.94))
    grip_z = (grip_z - grip_y * grip_z.dot(grip_y)).normalized()
    grip_x = grip_y.cross(grip_z).normalized()
    grip_z = grip_x.cross(grip_y).normalized()
    m_grip_rest = Matrix((grip_x, grip_y, grip_z)).transposed().to_4x4()
    m_grip_rest.translation = grip_pos
    m_sw_in_rh = m_rest_4["R_hand"].inverted() @ m_grip_rest
    # Mirror palm-hollow offset in L_hand local space for analytical two-handed katana grip IK
    lh_palm_local = Vector((+0.0187, +0.1084, -0.0048))
    l1_arm = (arm_obj.data.bones["L_arm_lower"].head_local - arm_obj.data.bones["L_arm_upper"].head_local).length
    l2_arm = (arm_obj.data.bones["L_hand"].head_local - arm_obj.data.bones["L_arm_lower"].head_local).length

    # Calibrated weapon_license transform in pelvis (docked in holster) and in L_hand (presented forward!)
    m_lic_in_pel = m_rest_4["pelvis"].inverted() @ m_rest_4["weapon_license"]

    # When raised in L_hand: badge sits neatly in left palm hollow (+0.512, +0.015, 0.922),
    # facing outward/forward so holographic S.P.D. judgement badge projects clearly forward!
    l_pos = Vector((+0.502, -0.012, 0.915))
    l_y = Vector((+0.25, -0.35, -0.90)).normalized()  # top of badge along thumb/up when arm raises
    l_z = Vector((+0.90, -0.30, +0.25)).normalized()
    l_z = (l_z - l_y * l_z.dot(l_y)).normalized()
    l_x = l_y.cross(l_z).normalized()
    l_z = l_x.cross(l_y).normalized()
    m_l_lic_rest = Matrix((l_x, l_y, l_z)).transposed().to_4x4()
    m_l_lic_rest.translation = l_pos
    m_lic_in_lh = m_rest_4["L_hand"].inverted() @ m_l_lic_rest

    # Precompute mathematically verified finger inward-curl rotation axis sign (+1 or -1 around local Z)
    finger_curl_sign: Dict[str, float] = {}
    for bn in ALL_FINGER_BONES:
        b = arm_obj.data.bones[bn]
        is_left = bn.startswith("L_")
        # Palm inward direction in character rest space: L palm faces (-1,0,0), R palm faces (+1,0,0)
        palm_in = Vector((-1.0, +0.25, 0.0)).normalized() if ("thumb" in bn and is_left) else (
            Vector((+1.0, +0.25, 0.0)).normalized() if ("thumb" in bn and not is_left) else (
                Vector((-1.0, 0.0, 0.0)) if is_left else Vector((+1.0, 0.0, 0.0))
            )
        )
        m3 = b.matrix_local.to_3x3()
        v_plus = (m3 @ Matrix.Rotation(math.radians(30.0), 3, "Z") @ Vector((0.0, 1.0, 0.0))) - (m3 @ Vector((0.0, 1.0, 0.0)))
        finger_curl_sign[bn] = +1.0 if v_plus.dot(palm_in) >= 0.0 else -1.0

    # Sanity assert: left & right finger curl signs must be strictly opposite!
    print(f"[FINGER SIGNS] L_index={finger_curl_sign['L_index_01']:+.0f} R_index={finger_curl_sign['R_index_01']:+.0f} "
          f"L_thumb={finger_curl_sign['L_thumb_01']:+.0f} R_thumb={finger_curl_sign['R_thumb_01']:+.0f}")
    assert finger_curl_sign["L_index_01"] * finger_curl_sign["R_index_01"] < 0.0, (
        f"Unexpected finger curl signs: {finger_curl_sign['L_index_01']}, {finger_curl_sign['R_index_01']}"
    )

    return {
        "m_rest_4": m_rest_4,
        "m_rest_3": m_rest_3,
        "m_rest_rel_3": m_rest_rel_3,
        "m_tgt_T": m_tgt_T,
        "parents": parents,
        "m_sw_in_rh": m_sw_in_rh,
        "lh_palm_local": lh_palm_local,
        "l1_arm": l1_arm,
        "l2_arm": l2_arm,
        "m_lic_in_pel": m_lic_in_pel,
        "m_lic_in_lh": m_lic_in_lh,
        "tgt_pelvis_z": JOINTS["pelvis"].z,
        "finger_curl_sign": finger_curl_sign,
    }


# ---------------------------------------------------------------------------
# 4. Mocap Sampling (World-Space Motion Delta Extraction)
# ---------------------------------------------------------------------------

def _eval_bone_world_3x3(arm_obj, bname: str) -> Matrix:
    pb = arm_obj.pose.bones[bname]
    return (arm_obj.matrix_world @ pb.matrix).to_3x3().normalized()


def _eval_bone_world_head(arm_obj, bname: str) -> Vector:
    pb = arm_obj.pose.bones[bname]
    return arm_obj.matrix_world @ pb.head


def sample_quaternius_library() -> Tuple[Dict[str, List[dict]], float]:
    """Import Quaternius glTF once in a clean scratch scene/collection and extract world-space deltas for needed clips."""
    needed = {
        "Idle_Loop_Rig",
        "Walk_Loop_Rig",
        "Jog_Fwd_Loop_Rig",
        "Sprint_Loop_Rig",
        "Idle_Talking_Loop_Rig",
        "Sitting_Enter_Rig",
        "Sitting_Idle_Loop_Rig",
        "Sitting_Talking_Loop_Rig",
        "Driving_Loop_Rig",
        "Sword_Idle_Rig",
        "Sword_Attack_Rig",
        "Punch_Jab_Rig",
        "Punch_Cross_Rig",
        "Jump_Start_Rig",
        "Roll_Rig",
        "Hit_Chest_Rig",
        "Spell_Simple_Enter_Rig",
        "Spell_Simple_Idle_Loop_Rig",
        "Spell_Simple_Shoot_Rig",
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

    # Cleanly delete all temporary Quaternius imports so zero clutter leaks into final .blend/.glb!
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
    """Import one Bandai Namco BVH at global_scale=0.01 and extract exact canonical T-pose world deltas."""
    path = os.path.join(BANDAI_DIR, filename)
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

    src_hip_rest_z = 0.9399  # Measured Bandai standing Hips height at global_scale=0.01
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
        # Bridge spine_02 cleanly halfway between Spine and Chest world deltas!
        q_s1 = rots["spine_01"]
        q_ch = rots["chest"]
        if q_s1.dot(q_ch) < 0.0:
            q_ch = -q_ch
        rots["spine_02"] = q_s1.slerp(q_ch, 0.5).normalized()
        # Keep R_toe clean (matches R_foot yaw/horizontal, avoiding zero-length Toes_R BVH artifact)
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
# 5. Frame Resampling, Splicing, Upper-Body Blending & Procedural Accents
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
    """Resample a frame list smoothly to exact `out_count` frames at 30fps."""
    n = len(frames)
    if n == 0 or out_count <= 1:
        return [frames[0]] if frames else []
    res = []
    for i in range(out_count):
        if loop:
            u = (i / float(out_count - 1)) * (n - 1)
        else:
            u = (i / float(out_count - 1)) * (n - 1)
        idx0 = min(n - 1, int(math.floor(u)))
        idx1 = min(n - 1, idx0 + 1)
        frac = u - idx0
        res.append(_lerp_frame(frames[idx0], frames[idx1], frac))
    if loop and len(res) >= 2:
        # Guarantee bit-exact loop seam frame[-1] == frame[0]
        res[-1] = _lerp_frame(res[0], res[0], 0.0)
    return res


def splice_segments(segments: List[List[dict]], xfade: int = 4) -> List[dict]:
    """Concatenate multiple mocap clips with smooth hip-centered crossfade transitions."""
    if not segments:
        return []
    # Normalize each segment's starting XY to (0,0) so hip never snaps across splice boundaries
    norm_segs = []
    for seg in segments:
        if not seg:
            continue
        x0, y0 = seg[0]["hip"].x, seg[0]["hip"].y
        ns = []
        for fr in seg:
            ns.append({
                "hip": Vector((fr["hip"].x - x0, fr["hip"].y - y0, fr["hip"].z)),
                "rots": {k: v.copy() for k, v in fr["rots"].items()},
                "fps": fr.get("fps", TARGET_FPS),
            })
        norm_segs.append(ns)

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
    """Blend specific bones (e.g., right sword arm) from `over_frames` onto `base_frames`."""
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


def apply_world_delta_overlay(
    frames: List[dict],
    bone_deltas_fn,
) -> List[dict]:
    """Left-multiply subtle world-space quaternion overlays on specific bones per normalized time t in [0,1]."""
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


# ---------------------------------------------------------------------------
# 6. Exact Hierarchy Bake to ARM_DekaMaster Action + NLA Track
# ---------------------------------------------------------------------------

def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()


def _set_pose_bone_world_matrix(arm_obj, cal, bname: str, m_world_4: Matrix, prev_q: Dict[str, Quaternion]):
    """Set an unconstrained pose bone (parented to root) to exact world-space 4x4 transform."""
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


def _solve_left_arm_two_hand_ik(
    arm_obj,
    cal: dict,
    m_sw_des: Matrix,
    prev_q: Dict[str, Quaternion],
    grip_y_offset: float = -0.092,
):
    """Analytical clavicle protraction + law-of-cosines 2-bone IK locking L_hand palm onto lower D-Sword Vega handle."""
    sw_origin = m_sw_des.translation.copy()
    sw_y = m_sw_des.to_3x3().col[1].normalized()
    lh_palm_target = sw_origin + sw_y * grip_y_offset

    pb_cl = arm_obj.pose.bones["L_clavicle"]
    pb_u = arm_obj.pose.bones["L_arm_upper"]
    pb_l = arm_obj.pose.bones["L_arm_lower"]
    pb_h = arm_obj.pose.bones["L_hand"]

    # Keep L_hand orientation as natural as possible while wrapping perpendicular to the sword shaft
    m_h_cur = pb_h.matrix.to_3x3().normalized()
    lh_y_cur = m_h_cur.col[1].normalized()
    lh_y_perp = lh_y_cur - sw_y * lh_y_cur.dot(sw_y)
    if lh_y_perp.length < 1e-4:
        lh_y_perp = sw_y.cross(m_sw_des.to_3x3().col[2].normalized())
    lh_y_perp.normalize()
    r_align = lh_y_cur.rotation_difference(lh_y_perp).to_matrix()
    m_h_des_3 = (r_align @ m_h_cur).normalized()

    wrist_target = lh_palm_target - (m_h_des_3 @ cal["lh_palm_local"])
    l1 = cal["l1_arm"]
    l2 = cal["l2_arm"]
    max_reach = l1 + l2 - 0.018

    # Natural kendō clavicle protraction (up to 26 deg) when target exceeds relaxed shoulder reach
    s_cur = pb_u.head.copy()
    if (wrist_target - s_cur).length > max_reach - 0.02:
        cl_h = pb_cl.head.copy()
        v_cur = (s_cur - cl_h).normalized()
        v_tgt = (wrist_target - cl_h).normalized()
        ang = v_cur.angle(v_tgt)
        if ang > 1e-4:
            max_cl = math.radians(26.0)
            frac = min(1.0, max_cl / ang)
            q_cl_w = Quaternion((1.0, 0.0, 0.0, 0.0)).slerp(v_cur.rotation_difference(v_tgt), frac)
            m_cl_des = (q_cl_w.to_matrix() @ pb_cl.matrix.to_3x3().normalized()).normalized()
            m_p_cl = arm_obj.pose.bones[cal["parents"]["L_clavicle"]].matrix.to_3x3().normalized()
            m_exp_cl = m_p_cl @ cal["m_rest_rel_3"]["L_clavicle"]
            q_cl = (m_exp_cl.inverted() @ m_cl_des).to_quaternion().normalized()
            if "L_clavicle" in prev_q and q_cl.dot(prev_q["L_clavicle"]) < 0.0:
                q_cl = -q_cl
            prev_q["L_clavicle"] = q_cl.copy()
            pb_cl.rotation_mode = "QUATERNION"
            pb_cl.rotation_quaternion = q_cl
            bpy.context.view_layer.update()

    s_pos = pb_u.head.copy()
    e_fk = pb_l.head.copy()

    to_w = wrist_target - s_pos
    dist = to_w.length
    min_d = max(0.08, abs(l1 - l2) + 0.02)
    max_d = max(min_d + 0.01, max_reach)
    if dist < 1e-5:
        return
    u_dir = to_w / dist
    d_clamped = max(min_d, min(max_d, dist))

    # Preserve original Bandai elbow bend plane (pole vector)
    pole_vec = (e_fk - s_pos)
    pole_perp = pole_vec - u_dir * pole_vec.dot(u_dir)
    if pole_perp.length < 1e-4:
        pole_perp = Vector((0.8, 0.4, -0.4))
        pole_perp = pole_perp - u_dir * pole_perp.dot(u_dir)
    pole_perp.normalize()

    cos_a = max(-1.0, min(1.0, (l1 * l1 + d_clamped * d_clamped - l2 * l2) / (2.0 * l1 * d_clamped)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    e_pos = s_pos + u_dir * (l1 * cos_a) + pole_perp * (l1 * sin_a)
    w_pos = s_pos + u_dir * d_clamped

    def _apply_dir_rot(bname: str, new_y_dir: Vector):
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

    _apply_dir_rot("L_arm_upper", e_pos - s_pos)
    _apply_dir_rot("L_arm_lower", w_pos - e_pos)

    # Set L_hand exact world orientation perpendicular to handle shaft
    m_p_pose = arm_obj.pose.bones["L_arm_lower"].matrix.to_3x3().normalized()
    m_expected_h = m_p_pose @ cal["m_rest_rel_3"]["L_hand"]
    q_h = (m_expected_h.inverted() @ m_h_des_3).to_quaternion().normalized()
    if "L_hand" in prev_q and q_h.dot(prev_q["L_hand"]) < 0.0:
        q_h = -q_h
    prev_q["L_hand"] = q_h.copy()
    pb_h.rotation_mode = "QUATERNION"
    pb_h.rotation_quaternion = q_h
    bpy.context.view_layer.update()


def bake_clip_to_nla(
    arm_obj,
    body_obj,
    cal: dict,
    clip_name: str,
    frames: List[dict],
    src_hip_rest_z: float,
    *,
    sword_mode: str = "sheath",        # "sheath" | "hand" | "draw" | "iaido" | "victory_sheath"
    license_mode: str = "holster",     # "holster" | "present"
    ground_mode: str = "plant",        # "plant" | "air_clamp" | "seated" | "sit_transition"
    xy_sway_clamp: float = 0.06,       # 0.0 for Walk/Run/Sprint/Dash; small sway for combat/kicks
    two_handed: bool = False,          # analytical L_hand IK onto lower tsuka grip for Bandai 2H katana clips
    spin_deg_fn=None,                  # optional root yaw spin function f(t) -> deg
    air_arc_fn=None,                   # optional vertical jump lift f(t) -> meters
    seated_target_pelvis_z: float = 0.56,
    seated_target_pelvis_y: float = -0.08,
):
    """Retarget frames onto ARM_DekaMaster using exact world-space rest-pose delta math & push to NLA."""
    act = bpy.data.actions.new(clip_name)
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = act

    n = len(frames)
    hip_ratio = cal["tgt_pelvis_z"] / max(0.3, src_hip_rest_z)
    # Reference XY for centering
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

        # 1. Root bone (optional 360 spin for Whirlwind / Spinning Back Slash)
        pb_root = arm_obj.pose.bones["root"]
        pb_root.rotation_mode = "QUATERNION"
        pb_root.location = Vector((0.0, 0.0, 0.0))
        pb_root.scale = Vector((1.0, 1.0, 1.0))
        if spin_deg_fn is not None:
            yaw_rad = math.radians(spin_deg_fn(t_01))
            # Root bone local +Z is world +Z, so world Z spin = local Z rotation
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

        # 2. Top-down exact world-space rotation solve for all 22 core body bones
        for bn in BODY_CHAIN_ORDER:
            q_delta = fr["rots"][bn]
            r_motion = r_spin_3 @ q_delta.to_matrix()
            m_des_world = r_motion @ m_tgt_T[bn]

            p_name = parents[bn]
            m_p_pose = m_pose_world[p_name]
            m_expected = m_p_pose @ m_rest_rel_3[bn]
            r_basis = m_expected.inverted() @ m_des_world
            q = r_basis.to_quaternion().normalized()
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

        # 3. Pelvis translation (centered XY + scaled vertical Z)
        dx = (fr["hip"].x - mean_x) * hip_ratio
        dy = (fr["hip"].y - mean_y) * hip_ratio
        if xy_sway_clamp <= 0.0:
            dx = dy = 0.0
        else:
            dx = max(-xy_sway_clamp, min(xy_sway_clamp, dx))
            dy = max(-xy_sway_clamp, min(xy_sway_clamp, dy))

        if ground_mode == "seated":
            # Align pelvis cleanly for Captain Chair seating (butt centered on cushion, thighs forward -Y)
            tgt_z = seated_target_pelvis_z + (fr["hip"].z - frames[0]["hip"].z) * hip_ratio
            tgt_y = seated_target_pelvis_y + dy * 0.35
            tgt_x = dx * 0.35
        elif ground_mode == "sit_transition":
            # Smooth transition from standing (Z~0.92, Y~0.0) to seated (Z=seated_target_pelvis_z, Y=seated_target_pelvis_y)
            raw_z = fr["hip"].z * hip_ratio
            s_blend = smoothstep(0.55, 1.0, t_01)
            tgt_z = raw_z * (1.0 - s_blend) + seated_target_pelvis_z * s_blend
            tgt_y = dy * (1.0 - s_blend) + seated_target_pelvis_y * s_blend
            tgt_x = dx * 0.4
        else:
            tgt_z = fr["hip"].z * hip_ratio
            if air_arc_fn is not None:
                tgt_z += air_arc_fn(t_01)
            tgt_x = dx
            tgt_y = dy

        # World pelvis delta from rest head (accounting for root spin if active)
        pel_world_delta = Vector((tgt_x, tgt_y, tgt_z)) - (r_spin_3 @ pel_rest_head)
        # Convert world pelvis delta into pelvis local space (root rotation applied)
        pel_local_loc = pel_rest_inv_3 @ (r_spin_3.inverted() @ pel_world_delta)
        arm_obj.pose.bones["pelvis"].location = pel_local_loc

        # 4. Evaluate actual deformed mesh lowest vertex for exact Z >= 0.000m ground contact!
        bpy.context.view_layer.update()
        deps = bpy.context.evaluated_depsgraph_get()
        ev = body_obj.evaluated_get(deps)
        me = ev.to_mesh()
        z_min = min(v.co.z for v in me.vertices)
        ev.to_mesh_clear()

        dz_fix = 0.0
        if ground_mode == "plant":
            dz_fix = -z_min
        elif ground_mode in ("air_clamp", "seated", "sit_transition"):
            if z_min < 0.0:
                dz_fix = -z_min
        if abs(dz_fix) > 1e-5:
            arm_obj.pose.bones["pelvis"].location += pel_rest_inv_3 @ (r_spin_3.inverted() @ Vector((0.0, 0.0, dz_fix)))
            bpy.context.view_layer.update()

        # 5. Exact weapon_sword & weapon_license placement!
        # Gently swivel weapon_sheath upward only if closed scabbard tip would dip below Z=0.20m during high kicks
        pb_sh = arm_obj.pose.bones["weapon_sheath"]
        pb_sh.rotation_mode = "QUATERNION"
        pb_sh.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        bpy.context.view_layer.update()
        if sword_mode == "sheath" and ground_mode == "plant":
            sh_h_w = pb_sh.head.copy()
            sh_y_w = pb_sh.matrix.to_3x3().col[1].normalized()
            tip_w = sh_h_w + sh_y_w * SCABBARD_TIP_LEN
            min_tip_z = 0.42
            if tip_w.z < min_tip_z and sh_h_w.z > 0.15:
                cur_dir = (tip_w - sh_h_w).normalized()
                horiz = Vector((cur_dir.x, cur_dir.y, 0.0))
                if horiz.length < 1e-4:
                    horiz = Vector((0.3, 0.9, 0.0))
                horiz.normalize()
                req_dz = max(-0.98, min(0.95, (min_tip_z - sh_h_w.z) / SCABBARD_TIP_LEN))
                req_h = math.sqrt(max(0.0, 1.0 - req_dz * req_dz))
                des_dir = Vector((horiz.x * req_h, horiz.y * req_h, req_dz)).normalized()
                r_swivel = cur_dir.rotation_difference(des_dir).to_matrix()
                m_sh_des_3 = (r_swivel @ pb_sh.matrix.to_3x3().normalized()).normalized()
                m_p_sh = arm_obj.pose.bones["pelvis"].matrix.to_3x3().normalized()
                q_sh = ((m_p_sh @ cal["m_rest_rel_3"]["weapon_sheath"]).inverted() @ m_sh_des_3).to_quaternion().normalized()
                if "weapon_sheath" in prev_q and q_sh.dot(prev_q["weapon_sheath"]) < 0.0:
                    q_sh = -q_sh
                prev_q["weapon_sheath"] = q_sh.copy()
                pb_sh.rotation_quaternion = q_sh
                bpy.context.view_layer.update()
            else:
                prev_q["weapon_sheath"] = Quaternion((1.0, 0.0, 0.0, 0.0))
        else:
            prev_q["weapon_sheath"] = Quaternion((1.0, 0.0, 0.0, 0.0))

        m_sh_world = pb_sh.matrix.copy()
        m_rh_world = arm_obj.pose.bones["R_hand"].matrix.copy()
        m_lh_world = arm_obj.pose.bones["L_hand"].matrix.copy()
        m_pel_world = arm_obj.pose.bones["pelvis"].matrix.copy()

        m_sw_hand = m_rh_world @ cal["m_sw_in_rh"]
        if sword_mode == "sheath":
            m_sw_des = m_sh_world
        elif sword_mode == "hand":
            m_sw_des = m_sw_hand
        elif sword_mode == "draw":
            # Synced exactly to dekamaster_controller.gd: <0.44s sheath, 0.44..0.72s handoff, >=0.72s hand
            if t_sec < 0.44:
                m_sw_des = m_sh_world
            elif t_sec < 0.72:
                m_sw_des = _slerp_mat4(m_sh_world, m_sw_hand, smoothstep(0.44, 0.72, t_sec))
            else:
                m_sw_des = m_sw_hand
        elif sword_mode == "iaido":
            # Synced exactly to dekamaster_controller.gd: <0.50s sheath, 0.50..0.72s lightning draw, >=0.72s hand
            if t_sec < 0.50:
                m_sw_des = m_sh_world
            elif t_sec < 0.72:
                m_sw_des = _slerp_mat4(m_sh_world, m_sw_hand, smoothstep(0.50, 0.72, t_sec))
            else:
                m_sw_des = m_sw_hand
        elif sword_mode == "victory_sheath":
            # Synced exactly to dekamaster_controller.gd: <0.68s hand, 0.68..1.38s sheath return, >=1.38s sheath
            if t_sec < 0.68:
                m_sw_des = m_sw_hand
            elif t_sec < 1.38:
                m_sw_des = _slerp_mat4(m_sw_hand, m_sh_world, smoothstep(0.68, 1.38, t_sec))
            else:
                m_sw_des = m_sh_world
        else:
            m_sw_des = m_sh_world

        _set_pose_bone_world_matrix(arm_obj, cal, "weapon_sword", m_sw_des, prev_q)

        # Analytical two-handed katana grip IK: pulls L_hand palm hollow cleanly onto lower handle
        # (0.092m behind R_hand, clear of pommel & crossguard) for wider-shouldered DekaMaster armor!
        if two_handed and sword_mode == "hand":
            _solve_left_arm_two_hand_ik(arm_obj, cal, m_sw_des, prev_q, grip_y_offset=-0.092)

        m_lic_holster = m_pel_world @ cal["m_lic_in_pel"]
        m_lic_hand = m_lh_world @ cal["m_lic_in_lh"]
        if license_mode == "present":
            if t_01 < 0.18:
                m_lic_des = _slerp_mat4(m_lic_holster, m_lic_hand, smoothstep(0.0, 0.18, t_01))
            elif t_01 > 0.85:
                m_lic_des = _slerp_mat4(m_lic_hand, m_lic_holster, smoothstep(0.85, 1.0, t_01))
            else:
                m_lic_des = m_lic_hand
        else:
            m_lic_des = m_lic_holster
        _set_pose_bone_world_matrix(arm_obj, cal, "weapon_license", m_lic_des, prev_q)

        # 5B. Authentic articulated hand/finger grip poses!
        # Degrees for (01, 02, 03, thumb_01, thumb_02) inward curl toward palm.
        CURL_PRESETS = {
            "relaxed": (20.0, 26.0, 18.0, 14.0, 12.0),
            "guard":   (30.0, 38.0, 26.0, 22.0, 18.0),
            "pilot":   (18.0, 22.0, 14.0, 10.0,  8.0),
            "fist":    (66.0, 76.0, 56.0, 42.0, 32.0),
            "grip":    (74.0, 82.0, 62.0, 48.0, 38.0),
        }
        def _blend_p(p0, p1, k):
            return tuple(p0[j] * (1.0 - k) + p1[j] * k for j in range(5))

        is_combat_unarmed = ("Melee" in clip_name or "Roundhouse" in clip_name)
        if ground_mode in ("seated", "sit_transition"):
            p_r = CURL_PRESETS["pilot"]
            p_l = CURL_PRESETS["pilot"]
        elif sword_mode == "hand":
            p_r = CURL_PRESETS["grip"]
            p_l = CURL_PRESETS["grip"] if two_handed else CURL_PRESETS["guard"]
        elif sword_mode == "draw":
            k_g = smoothstep(0.32, 0.62, t_sec)
            p_r = _blend_p(CURL_PRESETS["relaxed"], CURL_PRESETS["grip"], k_g)
            p_l = CURL_PRESETS["guard"]
        elif sword_mode == "iaido":
            k_g = smoothstep(0.35, 0.58, t_sec)
            p_r = _blend_p(CURL_PRESETS["guard"], CURL_PRESETS["grip"], k_g)
            p_l = CURL_PRESETS["guard"]
        elif sword_mode == "victory_sheath":
            k_g = smoothstep(0.95, 1.45, t_sec)
            p_r = _blend_p(CURL_PRESETS["grip"], CURL_PRESETS["relaxed"], k_g)
            p_l = CURL_PRESETS["relaxed"]
        elif license_mode == "present":
            k_l = math.sin(math.pi * smoothstep(0.05, 0.92, t_01))
            p_r = CURL_PRESETS["relaxed"]
            p_l = _blend_p(CURL_PRESETS["relaxed"], CURL_PRESETS["grip"], k_l * 0.88)
        elif is_combat_unarmed:
            p_r = CURL_PRESETS["fist"]
            p_l = CURL_PRESETS["fist"]
        else:
            p_r = CURL_PRESETS["relaxed"]
            p_l = CURL_PRESETS["relaxed"]

        f_signs = cal["finger_curl_sign"]
        for side, preset in (("L", p_l), ("R", p_r)):
            for grp in FINGER_GROUPS:
                for seg_i, seg_n in enumerate(("01", "02", "03")):
                    bn = f"{side}_{grp}_{seg_n}"
                    pb_f = arm_obj.pose.bones[bn]
                    pb_f.rotation_mode = "QUATERNION"
                    ang_r = math.radians(preset[seg_i] * f_signs[bn])
                    q_f = Quaternion((0.0, 0.0, 1.0), ang_r).normalized()
                    if bn in prev_q and q_f.dot(prev_q[bn]) < 0.0:
                        q_f = -q_f
                    prev_q[bn] = q_f.copy()
                    pb_f.rotation_quaternion = q_f
                    pb_f.location = Vector((0.0, 0.0, 0.0))
                    pb_f.scale = Vector((1.0, 1.0, 1.0))
            for ti, t_seg in enumerate(("01", "02")):
                bn = f"{side}_thumb_{t_seg}"
                pb_t = arm_obj.pose.bones[bn]
                pb_t.rotation_mode = "QUATERNION"
                ang_r = math.radians(preset[3 + ti] * f_signs[bn])
                q_t = Quaternion((0.0, 0.0, 1.0), ang_r).normalized()
                if bn in prev_q and q_t.dot(prev_q[bn]) < 0.0:
                    q_t = -q_t
                prev_q[bn] = q_t.copy()
                pb_t.rotation_quaternion = q_t
                pb_t.location = Vector((0.0, 0.0, 0.0))
                pb_t.scale = Vector((1.0, 1.0, 1.0))

        # 6. Keyframe all 54 bones cleanly on frame_idx
        for bn in ALL_26_BONES:
            pb = arm_obj.pose.bones[bn]
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame_idx)
            if bn in ("root", "pelvis", "weapon_sword", "weapon_license"):
                pb.keyframe_insert(data_path="location", frame=frame_idx)

    # Set linear interpolation on all keyframes for 100% faithful frame-sampled mocap playback
    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "LINEAR"

    # Push cleanly onto an NLA track with exact name = clip_name
    tr = arm_obj.animation_data.nla_tracks.new()
    tr.name = clip_name
    st = tr.strips.new(clip_name, 1, act)
    st.action_frame_start = 1
    st.action_frame_end = n
    tr.mute = True
    arm_obj.animation_data.action = None
    print(f"  [CLIP] {clip_name:40s} frames={n:3d} ({n/TARGET_FPS:.2f}s) sword={sword_mode:14s} ground={ground_mode}")


# ---------------------------------------------------------------------------
# 7. Build ALL 38 Real-Mocap Clips
# ---------------------------------------------------------------------------

def build_all_38_clips(arm_obj, body_obj, cal):
    q_lib, q_hip_z = sample_quaternius_library()

    # Load all needed Bandai Namco real Japanese mocap phrases
    bn_slash1_p1, b_hip_z = sample_bandai_bvh("dataset-1_slash_normal_001.bvh", 34, 88)
    bn_slash1_p2, _ = sample_bandai_bvh("dataset-1_slash_normal_001.bvh", 172, 226)
    bn_slash1_p3, _ = sample_bandai_bvh("dataset-1_slash_normal_001.bvh", 314, 368)

    bn_slash2_p1, _ = sample_bandai_bvh("dataset-1_slash_normal_002.bvh", 22, 92)
    bn_slash2_p2, _ = sample_bandai_bvh("dataset-1_slash_normal_002.bvh", 168, 250)
    bn_slash2_p3, _ = sample_bandai_bvh("dataset-1_slash_normal_002.bvh", 358, 434)

    bn_kick_p1, _ = sample_bandai_bvh("dataset-1_kick_normal_001.bvh", 32, 88)
    bn_kick_p2, _ = sample_bandai_bvh("dataset-1_kick_normal_001.bvh", 166, 226)
    bn_kick_p3, _ = sample_bandai_bvh("dataset-1_kick_normal_001.bvh", 300, 354)

    bn_punch1, _ = sample_bandai_bvh("dataset-1_punch_normal_001.bvh", 12, 54)
    bn_punch2, _ = sample_bandai_bvh("dataset-1_punch_normal_002.bvh", 38, 82)
    bn_dash, _ = sample_bandai_bvh("dataset-1_dash_masculinity_001.bvh", 8, 46)
    bn_guide, _ = sample_bandai_bvh("dataset-1_guide_proud_001.bvh", 1, 108)

    r_arm_bones = ("R_clavicle", "R_arm_upper", "R_arm_lower", "R_hand")
    l_arm_bones = ("L_clavicle", "L_arm_upper", "L_arm_lower", "L_hand")

    # 1. Idle_Stand
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Idle_Stand",
                     resample_frames(q_lib["Idle_Loop_Rig"], 75, loop=True), q_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.02)

    # 2. Walk
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Walk",
                     resample_frames(q_lib["Walk_Loop_Rig"], 40, loop=True), q_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.0)

    # 3. Run
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Run",
                     resample_frames(q_lib["Jog_Fwd_Loop_Rig"], 26, loop=True), q_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.0)

    # 4. Talk_Command
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Talk_Command",
                     resample_frames(q_lib["Idle_Talking_Loop_Rig"], 72, loop=False), q_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.02)

    # 5. Hero_RollCall (Bandai proud Japanese commander roll call!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Hero_RollCall",
                     resample_frames(bn_guide, 76, loop=False), b_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.04)

    # 6. Sit_Transition
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sit_Transition",
                     resample_frames(q_lib["Sitting_Enter_Rig"], 38, loop=False), q_hip_z,
                     sword_mode="sheath", ground_mode="sit_transition", xy_sway_clamp=0.04,
                     seated_target_pelvis_z=0.56, seated_target_pelvis_y=-0.08)

    # 7. Pilot_Idle (Captain Chair aligned: knees forward -Y, thighs horizontal, hands forward!)
    pilot_idle_f = apply_world_delta_overlay(
        resample_frames(q_lib["Sitting_Idle_Loop_Rig"], 50, loop=True),
        lambda t: {
            "L_arm_upper": q_euler_deg(rx=14.0, rz=-10.0),
            "R_arm_upper": q_euler_deg(rx=14.0, rz=+10.0),
            "L_arm_lower": q_euler_deg(rx=8.0),
            "R_arm_lower": q_euler_deg(rx=8.0),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Pilot_Idle",
                     pilot_idle_f, q_hip_z,
                     sword_mode="sheath", ground_mode="seated", xy_sway_clamp=0.01,
                     seated_target_pelvis_z=0.56, seated_target_pelvis_y=-0.08)

    # 8. Pilot_Operate
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Pilot_Operate",
                     resample_frames(q_lib["Sitting_Talking_Loop_Rig"], 60, loop=True), q_hip_z,
                     sword_mode="sheath", ground_mode="seated", xy_sway_clamp=0.01,
                     seated_target_pelvis_z=0.56, seated_target_pelvis_y=-0.08)

    # 9. Pilot_Steer_Drive
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Pilot_Steer_Drive",
                     resample_frames(q_lib["Driving_Loop_Rig"], 50, loop=True), q_hip_z,
                     sword_mode="sheath", ground_mode="seated", xy_sway_clamp=0.01,
                     seated_target_pelvis_z=0.56, seated_target_pelvis_y=-0.08)

    # 10. Pilot_Transform_Launch (heroic forward lever push!)
    pilot_launch_f = apply_world_delta_overlay(
        resample_frames(q_lib["Sitting_Talking_Loop_Rig"], 54, loop=False),
        lambda t: {
            "chest":       q_euler_deg(rx=-12.0 * math.sin(math.pi * t)),
            "R_arm_upper": q_euler_deg(rx=24.0 * math.sin(math.pi * t)),
            "R_arm_lower": q_euler_deg(rx=16.0 * math.sin(math.pi * t)),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Pilot_Transform_Launch",
                     pilot_launch_f, q_hip_z,
                     sword_mode="sheath", ground_mode="seated", xy_sway_clamp=0.01,
                     seated_target_pelvis_z=0.56, seated_target_pelvis_y=-0.08)

    # 11. Pilot_Fire_Volcanic (tense firing brace!)
    pilot_fire_f = apply_world_delta_overlay(
        resample_frames(q_lib["Driving_Loop_Rig"], 50, loop=True),
        lambda t: {
            "chest": q_euler_deg(rx=-6.0 + 3.0 * math.sin(6.0 * math.pi * t)),
            "head":  q_euler_deg(rx=+4.0),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Pilot_Fire_Volcanic",
                     pilot_fire_f, q_hip_z,
                     sword_mode="sheath", ground_mode="seated", xy_sway_clamp=0.01,
                     seated_target_pelvis_z=0.56, seated_target_pelvis_y=-0.08)

    # 12. Pilot_Brace_Impact (impact recoil brace!)
    pilot_brace_f = apply_world_delta_overlay(
        resample_frames(q_lib["Sitting_Idle_Loop_Rig"], 34, loop=False),
        lambda t: {
            "spine_02": q_euler_deg(rx=-14.0 * math.sin(math.pi * t)),
            "chest":    q_euler_deg(rx=-10.0 * math.sin(math.pi * t)),
            "head":     q_euler_deg(rx=-12.0 * math.sin(math.pi * t)),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Pilot_Brace_Impact",
                     pilot_brace_f, q_hip_z,
                     sword_mode="sheath", ground_mode="seated", xy_sway_clamp=0.01,
                     seated_target_pelvis_z=0.56, seated_target_pelvis_y=-0.08)

    # 13. Melee_Combo (Jab + Power Cross + High Thrust Kick!)
    melee_seq = splice_segments([
        resample_frames(q_lib["Punch_Jab_Rig"], 22),
        resample_frames(q_lib["Punch_Cross_Rig"], 24),
        resample_frames(bn_kick_p1, 26),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Melee_Combo",
                     melee_seq, q_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.10)

    # 14. Unarmed_Roundhouse_Chain (Bandai real martial arts kicks: thrust + spinning roundhouse!)
    kick_seq = splice_segments([
        resample_frames(bn_punch2, 22),
        resample_frames(bn_kick_p1, 26),
        resample_frames(bn_kick_p2, 32),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Unarmed_Roundhouse_Chain",
                     kick_seq, b_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.12)

    # 15. Sword_Idle_Combat (Quaternius Sword_Idle — Frame 0 calibrates Godot sw_in_rh!)
    sw_idle_f = resample_frames(q_lib["Sword_Idle_Rig"], 50, loop=True)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sword_Idle_Combat",
                     sw_idle_f, q_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.02)

    # 16. Sword_Walk (Walk legs/torso + Sword_Idle right sword arm!)
    sw_walk_f = blend_bone_subset(
        resample_frames(q_lib["Walk_Loop_Rig"], 40, loop=True),
        sw_idle_f,
        r_arm_bones,
        weight=0.88,
    )
    sw_walk_f[-1] = _lerp_frame(sw_walk_f[0], sw_walk_f[0], 0.0)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sword_Walk",
                     sw_walk_f, q_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.0)

    # 17. Sword_Sprint (Sprint legs/torso + katana swept cleanly back-outward!)
    sw_sprint_base = resample_frames(q_lib["Sprint_Loop_Rig"], 22, loop=True)
    sw_sprint_f = apply_world_delta_overlay(
        blend_bone_subset(sw_sprint_base, sw_idle_f[:22], r_arm_bones, weight=0.45),
        lambda t: {
            "R_arm_upper": q_euler_deg(rx=-26.0, rz=-24.0),
            "R_arm_lower": q_euler_deg(rx=-16.0, rz=-12.0),
            "R_hand":      q_euler_deg(rx=-12.0),
        },
    )
    sw_sprint_f[-1] = _lerp_frame(sw_sprint_f[0], sw_sprint_f[0], 0.0)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sword_Sprint",
                     sw_sprint_f, q_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.0)

    # 18. Sword_Draw (Idle -> reach across to left hip at t=0.44s -> draw cleanly into Sword_Idle by t=0.72s!)
    draw_seq = splice_segments([
        resample_frames(q_lib["Idle_Loop_Rig"][:18], 16),
        resample_frames(q_lib["Spell_Simple_Enter_Rig"], 14),
        resample_frames(q_lib["Sword_Idle_Rig"][:20], 20),
    ], xfade=4)
    draw_f = apply_world_delta_overlay(
        resample_frames(draw_seq, 42, loop=False),
        lambda t: {
            # Peak cross-body reach right around t=0.35 (frame 14, t=0.46s) to meet left-hip sheath!
            "R_arm_upper": q_euler_deg(rx=28.0 * math.exp(-((t - 0.34) / 0.16) ** 2),
                                       rz=+38.0 * math.exp(-((t - 0.34) / 0.16) ** 2)),
            "R_arm_lower": q_euler_deg(rx=20.0 * math.exp(-((t - 0.34) / 0.16) ** 2),
                                       rz=+22.0 * math.exp(-((t - 0.34) / 0.16) ** 2)),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sword_Draw",
                     draw_f, q_hip_z,
                     sword_mode="draw", ground_mode="plant", xy_sway_clamp=0.03)

    # 19. Sword_Flourish (Bandai slash_001 phrase 1 ceremonial display!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sword_Flourish",
                     resample_frames(bn_slash1_p1, 56, loop=False), b_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.08, two_handed=True)

    # 20. Sword_Slash_Combo (Bandai slash_001 3-hit authentic Japanese katana combo!)
    slash_combo_seq = splice_segments([
        resample_frames(bn_slash1_p1, 24),
        resample_frames(bn_slash1_p2, 24),
        resample_frames(bn_slash1_p3, 26),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sword_Slash_Combo",
                     slash_combo_seq, b_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.10, two_handed=True)

    # 21. HyakuNin_Chain5 (Bandai slash_002 + slash_001 5-slash barrage!)
    chain5_seq = splice_segments([
        resample_frames(bn_slash1_p1, 20),
        resample_frames(bn_slash2_p1, 22),
        resample_frames(bn_slash1_p2, 20),
        resample_frames(bn_slash2_p2, 22),
        resample_frames(bn_slash2_p3, 24),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_HyakuNin_Chain5",
                     chain5_seq, b_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.12, two_handed=True)

    # 22. Iaido_Blink_Slash (Sheathed crouch -> lightning draw at 0.50..0.72s -> Quaternius Sword_Attack!)
    iaido_seq = splice_segments([
        resample_frames(q_lib["Idle_Loop_Rig"][:16], 18),
        resample_frames(q_lib["Sword_Attack_Rig"], 30),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Iaido_Blink_Slash",
                     resample_frames(iaido_seq, 44, loop=False), q_hip_z,
                     sword_mode="iaido", ground_mode="plant", xy_sway_clamp=0.08)

    # 23. Sword_Thrust_Lunge (Quaternius Sword_Attack crisp lunge!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sword_Thrust_Lunge",
                     resample_frames(q_lib["Sword_Attack_Rig"], 40, loop=False), q_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.10)

    # 24. Rising_Vega_Fang (Bandai slash_002 phrase 1 authentic low-to-high rising slash!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Rising_Vega_Fang",
                     resample_frames(bn_slash2_p1, 46, loop=False), b_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.12, two_handed=True)

    # 25. Vega_Impulse (Bandai slash_002 phrase 2 dramatic full-power finisher!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Vega_Impulse",
                     resample_frames(bn_slash2_p2, 64, loop=False), b_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.12, two_handed=True)

    # 26. HyakuNin_Whirlwind (Bandai slash_001 phrase 2 + clean 360 deg root spin!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_HyakuNin_Whirlwind",
                     resample_frames(bn_slash1_p2, 46, loop=False), b_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.04,
                     two_handed=True,
                     spin_deg_fn=lambda t: -360.0 * smoothstep(0.12, 0.88, t))

    # 27. Spinning_Back_Slash (Quaternius Sword_Attack + clean 360 deg reverse spin!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Spinning_Back_Slash",
                     resample_frames(q_lib["Sword_Attack_Rig"], 42, loop=False), q_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.04,
                     spin_deg_fn=lambda t: +360.0 * smoothstep(0.10, 0.85, t))

    # 28. Cross_X_Execution (Bandai downward kesagiri + Bandai upward diagonal gyaku-kesagiri X-cut!)
    cross_x_seq = splice_segments([
        resample_frames(bn_slash1_p1, 30),
        resample_frames(bn_slash2_p1, 34),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Cross_X_Execution",
                     cross_x_seq, b_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.10, two_handed=True)

    # 29. Air_HelmBreaker (Jump_Start + overhead Sword_Attack cleave with smooth jump height arc!)
    helm_seq = splice_segments([
        resample_frames(q_lib["Jump_Start_Rig"][:18], 16),
        resample_frames(q_lib["Sword_Attack_Rig"], 26),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Air_HelmBreaker",
                     resample_frames(helm_seq, 38, loop=False), q_hip_z,
                     sword_mode="hand", ground_mode="air_clamp", xy_sway_clamp=0.06,
                     air_arc_fn=lambda t: 0.65 * math.sin(math.pi * smoothstep(0.08, 0.72, t)) if t < 0.72 else 0.0)

    # 30. Sword_Guard_Parry (Sword_Idle raised into high diagonal tokusatsu guard!)
    guard_f = apply_world_delta_overlay(
        resample_frames(q_lib["Sword_Idle_Rig"], 36, loop=True),
        lambda t: {
            "R_arm_upper": q_euler_deg(rx=32.0, rz=+28.0),
            "R_arm_lower": q_euler_deg(rx=18.0, rz=+16.0),
            "R_hand":      q_euler_deg(rx=14.0, ry=-24.0),
            "L_arm_upper": q_euler_deg(rx=18.0, rz=-16.0),
        },
    )
    guard_f[-1] = _lerp_frame(guard_f[0], guard_f[0], 0.0)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Sword_Guard_Parry",
                     guard_f, q_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.02)

    # 31. Laser_Deflect_Tri (Rapid triple deflection sweeps from smooth Bandai katana phrases!)
    deflect_seq = splice_segments([
        resample_frames(bn_slash1_p1[8:42], 18),
        resample_frames(bn_slash1_p2[8:42], 18),
        resample_frames(bn_slash2_p1[12:52], 18),
    ], xfade=6)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Laser_Deflect_Tri",
                     resample_frames(deflect_seq, 44, loop=False), b_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.06, two_handed=True)

    # 32. Parry_Riposte_Counter (Brief guard -> explosive counter slash!)
    riposte_seq = splice_segments([
        resample_frames(guard_f[:14], 14),
        resample_frames(q_lib["Sword_Attack_Rig"], 32),
    ], xfade=4)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Parry_Riposte_Counter",
                     resample_frames(riposte_seq, 42, loop=False), q_hip_z,
                     sword_mode="hand", ground_mode="plant", xy_sway_clamp=0.08)

    # 33. Victory_Sheath (Sword_Idle -> smooth hand-to-sheath sweep at 0.68..1.38s -> Idle_Stand!)
    sheath_seq = splice_segments([
        resample_frames(q_lib["Sword_Idle_Rig"][:22], 22),
        resample_frames(q_lib["Idle_Loop_Rig"][:34], 34),
    ], xfade=6)
    sheath_f = apply_world_delta_overlay(
        resample_frames(sheath_seq, 52, loop=False),
        lambda t: {
            "R_arm_upper": q_euler_deg(rx=24.0 * math.exp(-((t - 0.60) / 0.16) ** 2),
                                       rz=+36.0 * math.exp(-((t - 0.60) / 0.16) ** 2)),
            "R_arm_lower": q_euler_deg(rx=18.0 * math.exp(-((t - 0.60) / 0.16) ** 2),
                                       rz=+20.0 * math.exp(-((t - 0.60) / 0.16) ** 2)),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Victory_Sheath",
                     sheath_f, q_hip_z,
                     sword_mode="victory_sheath", ground_mode="plant", xy_sway_clamp=0.03)

    # 34. Emergency_Henshin (Spell_Simple_Enter + Shoot with Master License raised proudly in L_hand!)
    henshin_seq = splice_segments([
        resample_frames(q_lib["Spell_Simple_Enter_Rig"], 24),
        resample_frames(q_lib["Spell_Simple_Shoot_Rig"], 24),
        resample_frames(q_lib["Idle_Loop_Rig"][:14], 14),
    ], xfade=4)
    henshin_f = apply_world_delta_overlay(
        resample_frames(henshin_seq, 54, loop=False),
        lambda t: {
            "L_arm_upper": q_euler_deg(rx=42.0 * math.sin(math.pi * smoothstep(0.08, 0.88, t))),
            "L_arm_lower": q_euler_deg(rx=22.0 * math.sin(math.pi * smoothstep(0.08, 0.88, t))),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Emergency_Henshin",
                     henshin_f, q_hip_z,
                     sword_mode="sheath", license_mode="present", ground_mode="plant", xy_sway_clamp=0.03)

    # 35. Judgement_Time (Spell_Simple_Idle + Shoot with Master License presented forward in L_hand!)
    judge_seq = splice_segments([
        resample_frames(q_lib["Spell_Simple_Idle_Loop_Rig"][:30], 32),
        resample_frames(q_lib["Spell_Simple_Shoot_Rig"], 22),
        resample_frames(q_lib["Idle_Loop_Rig"][:12], 12),
    ], xfade=4)
    judge_f = apply_world_delta_overlay(
        resample_frames(judge_seq, 60, loop=False),
        lambda t: {
            "L_arm_upper": q_euler_deg(rx=36.0 * math.sin(math.pi * smoothstep(0.05, 0.90, t))),
            "L_arm_lower": q_euler_deg(rx=16.0 * math.sin(math.pi * smoothstep(0.05, 0.90, t))),
        },
    )
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Judgement_Time",
                     judge_f, q_hip_z,
                     sword_mode="sheath", license_mode="present", ground_mode="plant", xy_sway_clamp=0.03)

    # 36. Phantom_Dash (Bandai high-speed masculine dash burst!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Phantom_Dash",
                     resample_frames(bn_dash, 28, loop=False), b_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.0)

    # 37. Tactical_Dodge_Roll (Quaternius Roll_Rig!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Tactical_Dodge_Roll",
                     resample_frames(q_lib["Roll_Rig"], 36, loop=False), q_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.04)

    # 38. Hit_Stagger (Quaternius Hit_Chest_Rig!)
    bake_clip_to_nla(arm_obj, body_obj, cal, "AN_DekaMaster_Hit_Stagger",
                     resample_frames(q_lib["Hit_Chest_Rig"], 20, loop=False), q_hip_z,
                     sword_mode="sheath", ground_mode="plant", xy_sway_clamp=0.04)

    reset_pose(arm_obj)
    n_tracks = len(arm_obj.animation_data.nla_tracks)
    print(f"[CLIPS COMPLETE] Built {n_tracks} real-mocap AN_DekaMaster_* NLA tracks!")
    assert n_tracks == 38, f"Expected 38 NLA tracks, got {n_tracks}"


# ---------------------------------------------------------------------------
# 8. Export GLB + BLEND + Kit Copy & Verify GLB Binary Header
# ---------------------------------------------------------------------------

def export_all_outputs(arm_obj, body_obj, saber_obj, sheath_obj, license_obj):
    bpy.context.scene.render.fps = int(TARGET_FPS)
    bpy.context.scene.render.fps_base = 1.0

    # Unmute all 38 NLA tracks for glTF export while keeping active action None
    arm_obj.animation_data.action = None
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = False
    reset_pose(arm_obj)

    bpy.ops.object.select_all(action="DESELECT")
    for o in (arm_obj, body_obj, saber_obj, sheath_obj, license_obj):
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

    # Verify GLB JSON chunk directly (exact clip count, exact clip names, exact bone count)
    with open(OUT_GLB, "rb") as f:
        magic, version, length = struct.unpack("<4sII", f.read(12))
        chunk_len, chunk_type = struct.unpack("<I4s", f.read(8))
        gltf_json = json.loads(f.read(chunk_len).decode("utf-8"))
    anim_names = [a["name"] for a in gltf_json.get("animations", [])]
    joint_count = len(gltf_json["skins"][0]["joints"]) if gltf_json.get("skins") else 0
    img_count = len(gltf_json.get("images", []))
    sz_mb = os.path.getsize(OUT_GLB) / (1024.0 * 1024.0)
    print(f"[GLB VERIFY] {OUT_GLB}: {sz_mb:.2f} MB | animations={len(anim_names)} | skin_joints={joint_count} | images={img_count}")
    assert len(anim_names) == 38, f"Expected 38 exported animations, got {len(anim_names)}: {anim_names}"
    assert all(n.startswith("AN_DekaMaster_") for n in anim_names), f"Unexpected animation names: {anim_names}"
    assert joint_count == len(ALL_26_BONES), f"Expected {len(ALL_26_BONES)} skin joints, got {joint_count}"

    # Mute all NLA tracks so saved .blend opens in crisp Rest A-Pose
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = True
    reset_pose(arm_obj)
    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"[BLEND] Saved -> {OUT_BLEND} ({os.path.getsize(OUT_BLEND)/(1024*1024):.2f} MB)")


# ---------------------------------------------------------------------------
# 9. Quick Studio PBR 4-Pose Sanity Check Render
# ---------------------------------------------------------------------------

def render_4pose_sanity_check(arm_obj, body_obj, saber_obj, license_obj):
    os.makedirs(os.path.dirname(CHECK_PNG), exist_ok=True)
    tmp_dir = os.path.dirname(CHECK_PNG)

    col_studio = bpy.data.collections.new("_QA_Studio")
    bpy.context.scene.collection.children.link(col_studio)

    world = bpy.data.worlds.new("DM_QA_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.09, 0.11, 0.15, 1.0)
    bg.inputs["Strength"].default_value = 0.78

    def add_area(name, loc, target, energy, size, color=(1.0, 1.0, 1.0)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector(target) - lo.location).to_track_quat("-Z", "Y").to_euler()
        col_studio.objects.link(lo)

    add_area("Key_FR", (-2.2, -3.4, 2.5), (0.0, 0.0, 1.0), 340.0, 2.2, (1.0, 0.98, 0.95))
    add_area("Fill_FL", (+2.6, -2.6, 1.5), (0.0, 0.0, 0.95), 170.0, 2.8, (0.82, 0.90, 1.0))
    add_area("Rim_BT", (+1.5, +3.2, 2.7), (0.0, 0.0, 1.1), 300.0, 2.2, (0.80, 0.92, 1.0))

    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=2.6, depth=0.02, location=(0.0, 0.0, -0.01))
    floor = bpy.context.active_object
    for c in list(floor.users_collection):
        c.objects.unlink(floor)
    col_studio.objects.link(floor)
    mf = bpy.data.materials.new("Mat_QA_Floor")
    mf.use_nodes = True
    mf.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (0.11, 0.13, 0.17, 1.0)
    mf.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value = 0.45
    floor.data.materials.append(mf)

    cd = bpy.data.cameras.new("QA_Cam")
    cam = bpy.data.objects.new("QA_Cam", cd)
    col_studio.objects.link(cam)
    scene = bpy.context.scene
    scene.camera = cam
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 20
    scene.render.resolution_x = 640
    scene.render.resolution_y = 360
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    def set_clip_frame(clip_name, frame):
        arm_obj.animation_data.action = None
        for tr in arm_obj.animation_data.nla_tracks:
            tr.mute = (tr.name != clip_name)
        scene.frame_set(frame)
        bpy.context.view_layer.update()

    def aim_cam(loc, target, lens=40.0):
        cd.lens = lens
        cam.location = Vector(loc)
        cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()

    panels = [
        ("AN_DekaMaster_Idle_Stand", 20, (+1.15, -3.95, 0.96), (0.05, 0.0, 0.92), 40.0, "1. IDLE STAND (QUATERNIUS)"),
        ("AN_DekaMaster_Sword_Idle_Combat", 15, (+0.55, -2.95, 0.98), (-0.18, 0.05, 0.90), 38.0, "2. SWORD IDLE COMBAT (GRIP CHECK)"),
        ("AN_DekaMaster_Sword_Slash_Combo", 18, (-2.85, -1.75, 1.15), (0.05, -0.55, 1.00), 38.0, "3. SWORD SLASH COMBO (BANDAI)"),
        ("AN_DekaMaster_Unarmed_Roundhouse_Chain", 56, (-3.15, -1.25, 1.02), (0.0, -0.35, 0.90), 38.0, "4. ROUNDHOUSE KICK (BANDAI)"),
    ]

    imgs = []
    for idx, (cname, fr, cloc, ctgt, lens, label) in enumerate(panels):
        set_clip_frame(cname, fr)
        aim_cam(cloc, ctgt, lens)
        p_path = os.path.join(tmp_dir, f"_dm_mocap_p{idx}.png")
        scene.render.filepath = p_path
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(p_path, check_existing=False)
        w, h = im.size
        arr = np.array(im.pixels[:], dtype=np.float32).reshape((h, w, 4))
        bpy.data.images.remove(im)
        if os.path.isfile(p_path):
            os.remove(p_path)
        imgs.append((arr, label))

    # Crisp 5x7 banner labels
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
        "1": ["00100","01100","00100","00100","00100","00100","01110"],
        "2": ["01110","10001","00001","00110","01000","10000","11111"],
        "3": ["11110","00001","00001","01110","00001","00001","11110"],
        "4": ["00010","00110","01010","10010","11111","00010","00010"],
        " ": ["00000","00000","00000","00000","00000","00000","00000"],
        ".": ["00000","00000","00000","00000","00000","01100","01100"],
        "(": ["00010","00100","01000","01000","01000","00100","00010"],
        ")": ["01000","00100","00010","00010","00010","00100","01000"],
    }

    def stamp(panel, text):
        h, w, _ = panel.shape
        sc = 2
        bar_h = 7 * sc + 12
        panel[h - bar_h:h, :, :3] = panel[h - bar_h:h, :, :3] * 0.25 + np.array([0.04, 0.06, 0.10], dtype=np.float32) * 0.75
        panel[h - bar_h:h - bar_h + 1, :, :3] = np.array([0.30, 0.62, 0.92], dtype=np.float32)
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
                            panel[y0:y1, x0:x1, :3] = np.array([0.92, 0.96, 1.00], dtype=np.float32)
            cx += 6 * sc

    for arr, label in imgs:
        stamp(arr, label)

    grid = np.zeros((720, 1280, 4), dtype=np.float32)
    grid[360:720, 0:640, :] = imgs[0][0]
    grid[360:720, 640:1280, :] = imgs[1][0]
    grid[0:360, 0:640, :] = imgs[2][0]
    grid[0:360, 640:1280, :] = imgs[3][0]
    bcol = np.array([0.28, 0.56, 0.85, 1.0], dtype=np.float32)
    grid[359:361, :, :] = bcol
    grid[:, 639:641, :] = bcol

    out_im = bpy.data.images.new("DM_Mocap_Check_1280x720", width=1280, height=720, alpha=False)
    out_im.pixels.foreach_set(grid.ravel())
    out_im.filepath_raw = CHECK_PNG
    out_im.file_format = "PNG"
    out_im.save()
    bpy.data.images.remove(out_im)
    print(f"[QA CHECK PNG] Saved -> {CHECK_PNG} ({os.path.getsize(CHECK_PNG)/1024:.1f} KB)")


def main():
    ensure_backup()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = int(TARGET_FPS)

    col_export = bpy.data.collections.new("EXPORT_DEKAMASTER")
    bpy.context.scene.collection.children.link(col_export)

    generate_scabbard_textures()
    mats = create_pbr_materials()
    body_obj, saber_obj, license_obj = import_unwarped_meshes(mats)
    sheath_obj = build_closed_scabbard_mesh(mats)
    for o in (body_obj, saber_obj, sheath_obj, license_obj):
        for c in list(o.users_collection):
            c.objects.unlink(o)
        col_export.objects.link(o)

    arm_obj = build_live_game_armature(col_export)
    skin_body_with_rigid_armor(body_obj, arm_obj, col_export)
    skin_props_to_armature(saber_obj, sheath_obj, license_obj, arm_obj)

    cal = build_target_calibration(arm_obj)
    build_all_38_clips(arm_obj, body_obj, cal)
    export_all_outputs(arm_obj, body_obj, saber_obj, sheath_obj, license_obj)
    render_4pose_sanity_check(arm_obj, body_obj, saber_obj, license_obj)

    print("BUILD_DEKAMASTER_REAL_MOCAP_COMPLETE")


if __name__ == "__main__":
    main()
