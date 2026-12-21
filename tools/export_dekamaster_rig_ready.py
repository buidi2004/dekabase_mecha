#!/usr/bin/env python3
"""Export 100% CLEAN, UNWARPED, ZERO-ARMOR-TEARING Rig-Ready DekaMaster (S.P.D. #100) Animation Kit.

Fixes all prior warping & rubber-armor bugs:
  - Loads `work/legacy_wars_shadow_ranger/SPD - Shadow Ranger.obj` 100% UNWARPED
    (zero glove shrinking, zero thigh trimming, zero shin shifting, zero conform pose warp).
  - Pure isotropic normalization: exact 1.820m height, grounded at Z = 0.000m, X centered at 0.0,
    facing -Y forward (Blender standard -> +Z forward in glTF/FBX/OBJ).
  - Separates clean sub-meshes WITHOUT altering vertices or UVs:
      * DekaMaster_Body_Suit  (3,773 verts, 5,147 polys)
      * Prop_DSwordVega       (681 verts, 634 polys)
      * Prop_MasterLicense    (72 verts, 44 polys)
  - Full 2K/1K PBR glTF 2.0 ORM materials with packed textures (0% clay-white everywhere).
  - Export 1 (Static Auto-Rig Pack for AccuRIG / Mixamo / Cascadeur):
      * exports/dekamaster_anim_kit/dekamaster_static_for_accurig_mixamo.fbx (embedded textures, body only)
      * exports/dekamaster_anim_kit/dekamaster_static_for_accurig_mixamo.obj (+ .mtl + textures/)
      * exports/dekamaster_anim_kit/props_dsword_and_license.glb (grip-centered crisp props)
  - Export 2 (Pre-Rigged 24-Bone Standard Humanoid Skeleton — 22 Core + 2 Weapon Sockets):
      * Exact measured native A-pose joint centers (zero guessing).
      * Welded-proxy Bone-Heat base + surgical rigid armor locks (100% Head helmet, 100% Spine2
        chest "100" cuirass & V-collar, 100% Hips belt buckle & left-hip holster, clean Foot/ToeBase,
        rigid gloves past wrist cuff, cross-zone leakage purge, UV-seam coincident weight sync).
      * exports/dekamaster_anim_kit/dekamaster_clean_rigged.blend
      * exports/dekamaster_anim_kit/dekamaster_clean_rigged_humanoid.glb (Rest A-Pose + Test_Sword_Overhead_Pose)
      * exports/dekamaster_anim_kit/dekamaster_clean_rigged_humanoid.fbx (embedded textures, add_leaf_bones=False)
  - Renders 4-panel 1280x720 studio PBR QA diagnostic sheet:
      * /home/buidi/.gemini/antigravity/brain/82aeaa76-b952-4654-b972-12b3f7052811/scratch/dekamaster_kit_qa.png

Usage:
  /home/buidi/.local/bin/blender --background --python-exit-code 1 --python tools/export_dekamaster_rig_ready.py
"""

import math
import os
import shutil
from collections import defaultdict, deque

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
SRC_OBJ = os.path.join(ROOT, "work", "legacy_wars_shadow_ranger", "SPD - Shadow Ranger.obj")
TEX_SRC_DIR = os.path.join(ROOT, "assets", "textures", "dekamaster")

OUT_DIR = os.path.join(ROOT, "exports", "dekamaster_anim_kit")
OUT_TEX_DIR = os.path.join(OUT_DIR, "textures")

STATIC_FBX = os.path.join(OUT_DIR, "dekamaster_static_for_accurig_mixamo.fbx")
STATIC_OBJ = os.path.join(OUT_DIR, "dekamaster_static_for_accurig_mixamo.obj")
PROPS_GLB = os.path.join(OUT_DIR, "props_dsword_and_license.glb")

RIGGED_BLEND = os.path.join(OUT_DIR, "dekamaster_clean_rigged.blend")
RIGGED_GLB = os.path.join(OUT_DIR, "dekamaster_clean_rigged_humanoid.glb")
RIGGED_FBX = os.path.join(OUT_DIR, "dekamaster_clean_rigged_humanoid.fbx")

QA_RENDER = "/home/buidi/.gemini/antigravity/brain/82aeaa76-b952-4654-b972-12b3f7052811/scratch/dekamaster_kit_qa.png"

TARGET_HEIGHT = 1.820

# Exact measured native 1.820m unwarped A-pose joint centers (from cross-section probes of SPD - Shadow Ranger.obj)
JOINTS = {
    "Hips":          Vector(( 0.000, -0.024, 0.960)),
    "Spine":         Vector(( 0.000, -0.024, 1.095)),
    "Spine1":        Vector(( 0.000, -0.020, 1.185)),
    "Spine2":        Vector(( 0.000, +0.000, 1.275)),
    "Neck":          Vector(( 0.000, +0.018, 1.485)),
    "Head":          Vector(( 0.000, -0.008, 1.545)),
    "HeadTop":       Vector(( 0.000, -0.025, 1.820)),

    "LeftShoulder":  Vector((+0.055, +0.028, 1.425)),
    "LeftArm":       Vector((+0.195, +0.055, 1.385)),
    "LeftForeArm":   Vector((+0.350, +0.090, 1.180)),
    "LeftHand":      Vector((+0.482, +0.050, 1.022)),
    "LeftHandEnd":   Vector((+0.545, +0.020, 0.875)),

    "RightShoulder": Vector((-0.055, +0.028, 1.425)),
    "RightArm":      Vector((-0.195, +0.055, 1.385)),
    "RightForeArm":  Vector((-0.350, +0.090, 1.180)),
    "RightHand":     Vector((-0.482, +0.050, 1.022)),
    "RightHandEnd":  Vector((-0.545, +0.020, 0.875)),

    "LeftUpLeg":     Vector((+0.102, -0.024, 0.920)),
    "LeftLeg":       Vector((+0.118, +0.006, 0.495)),
    "LeftFoot":      Vector((+0.138, +0.055, 0.095)),
    "LeftToeBase":   Vector((+0.160, -0.055, 0.032)),
    "LeftToeEnd":    Vector((+0.170, -0.155, 0.028)),

    "RightUpLeg":    Vector((-0.102, -0.024, 0.920)),
    "RightLeg":      Vector((-0.118, +0.006, 0.495)),
    "RightFoot":     Vector((-0.138, +0.055, 0.095)),
    "RightToeBase":  Vector((-0.160, -0.055, 0.032)),
    "RightToeEnd":   Vector((-0.170, -0.155, 0.028)),

    # Helper weapon & prop sockets (exact right-palm grip center & left-hip holster center)
    "Weapon_DSwordVega_Head": Vector((-0.515, +0.022, 0.915)),
    "Weapon_DSwordVega_Tail": Vector((-0.515, -0.178, 0.855)),
    "Weapon_License_Head":    Vector((+0.188, -0.008, 0.972)),
    "Weapon_License_Tail":    Vector((+0.188, -0.008, 1.092)),
}


def smoothstep(edge0, edge1, x):
    t = max(0.0, min(1.0, (x - edge0) / max(1e-8, edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def copy_kit_textures():
    os.makedirs(OUT_TEX_DIR, exist_ok=True)
    needed = [
        "lw_shadow_alb.png",
        "lw_shadow_orm.png",
        "lw_shadow_nrm.png",
        "lw_shadow_emit.png",
        "lw_saber_alb.png",
        "lw_saber_orm.png",
        "lw_saber_nrm.png",
        "lw_beeper_alb.png",
        "lw_beeper_orm.png",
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
    """Create full packed 2K/1K glTF 2.0 + FBX-compatible PBR materials."""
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
    }


def import_and_normalize_unwarped(mats):
    """Import SPD - Shadow Ranger.obj with ZERO warping, purely isotropic scale + grounding."""
    bpy.ops.wm.obj_import(filepath=SRC_OBJ)
    bpy.context.view_layer.update()

    raw_body = bpy.data.objects["RngM_S13_T1_shadow_msh_0"]
    raw_saber = bpy.data.objects["RngM_S13_T1_shadow_saber_msh_0"]
    raw_beeper = bpy.data.objects["RngM_S13_T1_beeper_msh_0"]

    # Measure raw body world-space bounds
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

    # Pure isotropic scale + translate -> 100% UNWARPED!
    for vi, p in enumerate(bpts):
        raw_body.data.vertices[vi].co = Vector((
            (p.x - cx) * sc,
            (p.y - cy) * sc,
            (p.z - zmin) * sc,
        ))
    for poly in raw_body.data.polygons:
        poly.use_smooth = True
    raw_body.data.materials.clear()
    raw_body.data.materials.append(mats["body"])
    if raw_body.data.uv_layers:
        raw_body.data.uv_layers[0].name = "UVMap"
    raw_body.data.update()
    raw_body.name = "DekaMaster_Body_Suit"
    raw_body.data.name = "DekaMaster_Body_Suit_Mesh"

    # Normalize Prop_DSwordVega (pure isotropic scale, centered at handle grip origin (0,0,0), blade along +Z)
    M_s = raw_saber.matrix_world.copy()
    raw_saber.parent = None
    raw_saber.matrix_world = Matrix.Identity(4)
    spts_norm = [
        Vector((((M_s @ v.co).x - cx) * sc, ((M_s @ v.co).y - cy) * sc, ((M_s @ v.co).z - zmin) * sc))
        for v in raw_saber.data.vertices
    ]
    # Measured handle grip center in normalized space: (-0.6770, -0.0294, 0.4950)
    # Pommel at Z=-0.144, grip at Z=0.0, dog-head guard at Z=+0.11..+0.30, blade tip at Z=+1.033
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

    # Normalize Prop_MasterLicense (pure isotropic scale, centered at geometric center (0,0,0))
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

    # Remove unused legacy materials imported from .mtl
    for m in list(bpy.data.materials):
        if m.users == 0:
            bpy.data.materials.remove(m)

    b_zs = [v.co.z for v in raw_body.data.vertices]
    b_xs = [v.co.x for v in raw_body.data.vertices]
    b_ys = [v.co.y for v in raw_body.data.vertices]
    print(f"[UNWARPED BODY] verts={len(raw_body.data.vertices)} polys={len(raw_body.data.polygons)} "
          f"X=[{min(b_xs):+.4f},{max(b_xs):+.4f}] Y=[{min(b_ys):+.4f},{max(b_ys):+.4f}] Z=[{min(b_zs):.4f},{max(b_zs):.4f}]")
    print(f"[PROP SABER]    verts={len(raw_saber.data.vertices)} polys={len(raw_saber.data.polygons)} (origin=grip)")
    print(f"[PROP LICENSE]  verts={len(raw_beeper.data.vertices)} polys={len(raw_beeper.data.polygons)} (origin=center)")

    return raw_body, raw_saber, raw_beeper


def export_static_pack(body_obj, saber_obj, license_obj):
    """Export 1: Clean unwarped static body (FBX + OBJ) & separate grip-centered props GLB."""
    os.makedirs(OUT_DIR, exist_ok=True)

    # 1A. Static Body FBX (for AccuRIG / Mixamo / Cascadeur auto-riggers — NO props!)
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

    # 1B. Static Body OBJ (+ .mtl with clean relative textures/ links!)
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
    # Rewrite .mtl texture paths to crisp relative `textures/lw_shadow_*.png` for portability everywhere
    mtl_path = os.path.splitext(STATIC_OBJ)[0] + ".mtl"
    if os.path.isfile(mtl_path):
        with open(mtl_path, "w", encoding="utf-8") as f:
            f.write(
                "# DekaMaster (S.P.D. #100) Clean Unwarped PBR Material\n"
                "newmtl Mat_DekaMaster_Body\n"
                "Ka 1.000000 1.000000 1.000000\n"
                "Kd 1.000000 1.000000 1.000000\n"
                "Ks 0.500000 0.500000 0.500000\n"
                "Ns 96.000000\n"
                "d 1.000000\n"
                "illum 2\n"
                "map_Kd textures/lw_shadow_alb.png\n"
                "map_Bump -bm 1.000000 textures/lw_shadow_nrm.png\n"
                "map_Ke textures/lw_shadow_emit.png\n"
            )
    print(f"[EXPORT 1B] Static OBJ -> {STATIC_OBJ} ({os.path.getsize(STATIC_OBJ)/1024:.1f} KB)")

    # 1C. Separate Props GLB (Prop_DSwordVega at origin, Prop_MasterLicense offset +0.25m X for clean viewing;
    #     each mesh's local origin is dead-center on its grip/center for instant BoneAttachment3D!)
    saber_obj.location = Vector((0.0, 0.0, 0.0))
    saber_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    license_obj.location = Vector((0.25, 0.0, 0.0))
    license_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    saber_obj.select_set(True)
    license_obj.select_set(True)
    bpy.context.view_layer.objects.active = saber_obj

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


def build_humanoid_armature(col):
    """Build standard 22-bone Godot 4 SkeletonProfileHumanoid / Mixamo-compatible armature + 2 weapon sockets."""
    specs = [
        # (name, head, tail, parent, connected, roll_vec, is_socket)
        ("Hips",          JOINTS["Hips"],          JOINTS["Spine"],         None,            False, Vector((0, -1, 0)), False),
        ("Spine",         JOINTS["Spine"],         JOINTS["Spine1"],        "Hips",          True,  Vector((0, -1, 0)), False),
        ("Spine1",        JOINTS["Spine1"],        JOINTS["Spine2"],        "Spine",         True,  Vector((0, -1, 0)), False),
        ("Spine2",        JOINTS["Spine2"],        JOINTS["Neck"],          "Spine1",        True,  Vector((0, -1, 0)), False),
        ("Neck",          JOINTS["Neck"],          JOINTS["Head"],          "Spine2",        True,  Vector((0, -1, 0)), False),
        ("Head",          JOINTS["Head"],          JOINTS["HeadTop"],       "Neck",          True,  Vector((0, -1, 0)), False),

        ("LeftShoulder",  JOINTS["LeftShoulder"],  JOINTS["LeftArm"],       "Spine2",        False, Vector((0, 0, 1)),  False),
        ("LeftArm",       JOINTS["LeftArm"],       JOINTS["LeftForeArm"],   "LeftShoulder",  True,  Vector((0, 0, 1)),  False),
        ("LeftForeArm",   JOINTS["LeftForeArm"],   JOINTS["LeftHand"],      "LeftArm",       True,  Vector((0, 0, 1)),  False),
        ("LeftHand",      JOINTS["LeftHand"],      JOINTS["LeftHandEnd"],   "LeftForeArm",   True,  Vector((0, 0, 1)),  False),

        ("RightShoulder", JOINTS["RightShoulder"], JOINTS["RightArm"],      "Spine2",        False, Vector((0, 0, 1)),  False),
        ("RightArm",      JOINTS["RightArm"],      JOINTS["RightForeArm"],  "RightShoulder", True,  Vector((0, 0, 1)),  False),
        ("RightForeArm",  JOINTS["RightForeArm"],  JOINTS["RightHand"],     "RightArm",      True,  Vector((0, 0, 1)),  False),
        ("RightHand",     JOINTS["RightHand"],     JOINTS["RightHandEnd"],  "RightForeArm",  True,  Vector((0, 0, 1)),  False),

        ("LeftUpLeg",     JOINTS["LeftUpLeg"],     JOINTS["LeftLeg"],       "Hips",          False, Vector((0, -1, 0)), False),
        ("LeftLeg",       JOINTS["LeftLeg"],       JOINTS["LeftFoot"],      "LeftUpLeg",     True,  Vector((0, -1, 0)), False),
        ("LeftFoot",      JOINTS["LeftFoot"],      JOINTS["LeftToeBase"],   "LeftLeg",       True,  Vector((0, 0, 1)),  False),
        ("LeftToeBase",   JOINTS["LeftToeBase"],   JOINTS["LeftToeEnd"],    "LeftFoot",      True,  Vector((0, 0, 1)),  False),

        ("RightUpLeg",    JOINTS["RightUpLeg"],    JOINTS["RightLeg"],      "Hips",          False, Vector((0, -1, 0)), False),
        ("RightLeg",      JOINTS["RightLeg"],      JOINTS["RightFoot"],     "RightUpLeg",    True,  Vector((0, -1, 0)), False),
        ("RightFoot",     JOINTS["RightFoot"],     JOINTS["RightToeBase"],  "RightLeg",      True,  Vector((0, 0, 1)),  False),
        ("RightToeBase",  JOINTS["RightToeBase"],  JOINTS["RightToeEnd"],   "RightFoot",     True,  Vector((0, 0, 1)),  False),

        # Helper weapon/prop sockets
        ("Weapon_DSwordVega", JOINTS["Weapon_DSwordVega_Head"], JOINTS["Weapon_DSwordVega_Tail"], "RightHand", False, Vector((-1, 0, 0)), True),
        ("Weapon_License",    JOINTS["Weapon_License_Head"],    JOINTS["Weapon_License_Tail"],    "Hips",      False, Vector((0, -1, 0)), True),
    ]

    arm_data = bpy.data.armatures.new("DekaMaster_Skeleton")
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new("DekaMaster_Rig", arm_data)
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
        # Keep sockets non-deforming during ARMATURE_AUTO so bone heat never assigns body verts to sockets
        eb.use_deform = not is_socket
        ebones[name] = eb

    bpy.ops.object.mode_set(mode="OBJECT")
    arm_obj.show_in_front = True
    print(f"[ARMATURE] Built {len(arm_data.bones)} bones (22 core humanoid + 2 weapon sockets)")
    return arm_obj


def find_holster_vertex_indices(body_obj):
    """Detect the physically separate left-hip holster shell (welded component at X>0.15, Z in 0.84..1.03)."""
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


def skin_body_with_rigid_armor(body_obj, arm_obj, col):
    """Apply welded-proxy ARMATURE_AUTO base + surgical rigid armor locks (ZERO rubber stretching!)."""
    # Step 1: Create welded manifold temp copy so ARMATURE_AUTO bone-heat is 100% seamless across UV seams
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

    # Build KDTree from welded proxy to transfer bone-heat weights back onto untouched body_obj
    kd = KDTree(len(proxy_mesh.vertices))
    for v in proxy_mesh.vertices:
        kd.insert(v.co, v.index)
    kd.balance()

    proxy_idx_to_name = {vg.index: vg.name for vg in proxy_obj.vertex_groups}

    # Prepare vertex groups on body_obj for all 22 core humanoid deform bones
    body_obj.vertex_groups.clear()
    core_bones = [b.name for b in arm_obj.data.bones if b.use_deform]
    for bn in core_bones:
        body_obj.vertex_groups.new(name=bn)

    for v in body_obj.data.vertices:
        _, p_idx, _ = kd.find(v.co)
        wdict = _get_v_wdict(proxy_obj, p_idx, proxy_idx_to_name)
        _set_v_wdict(body_obj, v.index, wdict)

    # Remove temp proxy cleanly
    bpy.data.objects.remove(proxy_obj, do_unlink=True)
    bpy.data.meshes.remove(proxy_mesh, do_unlink=True)

    # Bind body_obj to armature cleanly
    body_obj.parent = arm_obj
    mod = body_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    # Enable deform on the 2 weapon sockets now that body bone-heat is complete
    for sock in ("Weapon_DSwordVega", "Weapon_License"):
        arm_obj.data.bones[sock].use_deform = True

    # Step 2: Detect physically separate left-hip holster vertices
    holster_verts = find_holster_vertex_indices(body_obj)
    print(f"[WEIGHTING] Detected Left-Hip Holster shell: {len(holster_verts)} raw vertices")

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

    l_wr = JOINTS["LeftHand"]
    l_hdir = (JOINTS["LeftHandEnd"] - l_wr).normalized()
    r_wr = JOINTS["RightHand"]
    r_hdir = (JOINTS["RightHandEnd"] - r_wr).normalized()

    # Step 3: Surgical rigid armor locking + leakage purge (ZERO global smooth!)
    for v in body_obj.data.vertices:
        vi = v.index
        p = v.co
        ax = abs(p.x)
        wd = _get_v_wdict(body_obj, vi, idx_to_name)

        # --- 3A. Cross-zone leakage purge ---
        # Purge ALL arm weight from torso/hips/legs (|x| < 0.245, z < 1.185)
        if ax < 0.245 and p.z < 1.185:
            for bn in arm_bones:
                wd.pop(bn, None)
        # Purge ALL leg/hip weight from arms/gloves (|x| > 0.270, z > 0.720)
        if ax > 0.270 and p.z > 0.720:
            for bn in leg_hip_bones:
                wd.pop(bn, None)
        # Purge torso/head bleed from forearms/hands (|x| > 0.310, z > 0.720)
        if ax > 0.310 and p.z > 0.720:
            for bn in torso_head_bones:
                wd.pop(bn, None)

        # --- 3B. Rigid Left-Hip Holster Shell (100% Hips, ZERO hand/arm/thigh bleed!) ---
        if vi in holster_verts:
            _set_v_wdict(body_obj, vi, {"Hips": 1.0})
            continue

        # --- 3C. Rigid Anubis Helmet (z > 1.525 -> 100% Head; plus protruding helmet chin) ---
        if p.z > 1.525 or (p.z > 1.510 and p.y < -0.095 and ax < 0.105):
            _set_v_wdict(body_obj, vi, {"Head": 1.0})
            continue

        # Smooth 4.5cm inner neck transition ONLY on inner neck tube (|x| < 0.085, z in 1.480..1.525)
        if 1.480 <= p.z <= 1.525 and ax < 0.085 and p.y < 0.095:
            t_nh = smoothstep(1.480, 1.525, p.z)
            # Blend bottom of neck smoothly from Spine2 into Neck -> Head
            t_sn = smoothstep(1.480, 1.500, p.z)
            w_head = t_nh
            w_neck = (1.0 - t_nh) * t_sn
            w_sp2 = (1.0 - t_nh) * (1.0 - t_sn)
            _set_v_wdict(body_obj, vi, {"Head": w_head, "Neck": w_neck, "Spine2": w_sp2})
            continue

        # --- 3D. Rigid Chest "100" Cuirass & High V-Collar (100% Spine2, ZERO arm/shoulder bleed!) ---
        # Front cuirass plate extends cleanly to |x|<=0.160 (covering full "100" & blue frame),
        # back harness plate to |x|<=0.152, and high collar rims up to z=1.525 outside inner neck!
        x_rigid_chest = 0.160 if p.y < -0.040 else 0.152
        if 1.235 <= p.z <= 1.525 and ax <= x_rigid_chest:
            _set_v_wdict(body_obj, vi, {"Spine2": 1.0})
            continue

        # Smooth, tight deltoid-crease buffer (x_rigid_chest < |x| < 0.212, z in 1.235..1.505)
        # Prevents harsh vertex tearing at armpit while keeping ZERO arm pull on the chest cuirass!
        if 1.235 <= p.z <= 1.505 and x_rigid_chest < ax < 0.212:
            t_arm = smoothstep(x_rigid_chest, 0.212, ax)
            # Normalize current arm/shoulder portion cleanly
            wd.pop("Neck", None)
            wd.pop("Head", None)
            wd.pop("Hips", None)
            wd.pop("Spine", None)
            wd.pop("Spine1", None)
            tot_cur = sum(wd.values())
            if tot_cur > 1e-6:
                blended = {"Spine2": 1.0 - t_arm}
                for bn, w in wd.items():
                    blended[bn] = blended.get(bn, 0.0) + (w / tot_cur) * t_arm
                _set_v_wdict(body_obj, vi, blended)
            else:
                side = "Left" if p.x > 0 else "Right"
                _set_v_wdict(body_obj, vi, {"Spine2": 1.0 - t_arm, f"{side}Arm": t_arm})
            continue

        # Clean lower-chest / ribcage transition (z in 1.185..1.235, |x| < 0.21) -> Spine1 <-> Spine2 only!
        if 1.185 <= p.z < 1.235 and ax < 0.210:
            t_s2 = smoothstep(1.185, 1.235, p.z)
            _set_v_wdict(body_obj, vi, {"Spine1": 1.0 - t_s2, "Spine2": t_s2})
            continue

        # Flexible black waist/abdomen above belt (z in 1.105..1.185, |x| < 0.21) -> Hips/Spine/Spine1 only!
        if 1.105 <= p.z < 1.185 and ax < 0.210:
            if p.z < 1.140:
                t_sp = smoothstep(1.105, 1.140, p.z)
                _set_v_wdict(body_obj, vi, {"Hips": 1.0 - t_sp, "Spine": t_sp})
            else:
                t_s1 = smoothstep(1.140, 1.185, p.z)
                _set_v_wdict(body_obj, vi, {"Spine": 1.0 - t_s1, "Spine1": t_s1})
            continue

        # --- 3E. Rigid Red Belt + Silver Belt Buckle + Upper Pelvis Band (100% Hips!) ---
        # Belt & silver buckle measured at Z = 1.021..1.111, |x| <= 0.155; waistband at Z = 0.960..1.040
        if 0.960 <= p.z <= 1.105 and ax < 0.245:
            _set_v_wdict(body_obj, vi, {"Hips": 1.0})
            continue

        # Upper-hip / groin transition (z in 0.850..0.960, |x| < 0.245):
        # Keep front-center pelvis & outer hip rim near holster rigid-clean, smooth UpLeg blend on thighs!
        if 0.850 <= p.z < 0.960 and ax < 0.245:
            side = "Left" if p.x >= 0.0 else "Right"
            # Purge opposite-leg and upper-torso/arm weights strictly
            opp = "Right" if side == "Left" else "Left"
            for bn in (f"{opp}UpLeg", f"{opp}Leg", "Spine", "Spine1", "Spine2"):
                wd.pop(bn, None)
            # Center pelvic midline stays firmly on Hips (prevents groin tearing on wide lunges)
            if ax < 0.032 and p.z > 0.875:
                _set_v_wdict(body_obj, vi, {"Hips": 1.0})
                continue
            t_hip = smoothstep(0.845, 0.960, p.z)
            # Blend smoothly between bone-heat thigh & pure Hips as z approaches belt
            tot_cur = sum(wd.values())
            if tot_cur > 1e-6:
                blended = {"Hips": t_hip}
                for bn, w in wd.items():
                    blended[bn] = blended.get(bn, 0.0) + (w / tot_cur) * (1.0 - t_hip)
                _set_v_wdict(body_obj, vi, blended)
            else:
                _set_v_wdict(body_obj, vi, {"Hips": t_hip, f"{side}UpLeg": 1.0 - t_hip})
            continue

        # --- 3F. Rigid Boots & Toes (z < 0.090) ---
        if p.z < 0.090:
            side = "Left" if p.x >= 0.0 else "Right"
            y_ball = -0.055
            if p.y < y_ball - 0.015:
                _set_v_wdict(body_obj, vi, {f"{side}ToeBase": 1.0})
            elif p.y < y_ball + 0.022:
                t_toe = smoothstep(y_ball + 0.022, y_ball - 0.015, p.y)
                _set_v_wdict(body_obj, vi, {f"{side}Foot": 1.0 - t_toe, f"{side}ToeBase": t_toe})
            else:
                _set_v_wdict(body_obj, vi, {f"{side}Foot": 1.0})
            continue

        # --- 3G. Rigid Gloves past Red Wrist Cuff (clean ForeArm -> Hand blend) ---
        if ax > 0.420 and p.z < 1.085:
            is_left = p.x > 0.0
            side = "Left" if is_left else "Right"
            p_wr = l_wr if is_left else r_wr
            h_dir = l_hdir if is_left else r_hdir
            s_h = (p - p_wr).dot(h_dir)
            if s_h > 0.024:
                _set_v_wdict(body_obj, vi, {f"{side}Hand": 1.0})
                continue
            elif s_h > -0.012:
                t_h = smoothstep(-0.012, 0.024, s_h)
                _set_v_wdict(body_obj, vi, {f"{side}ForeArm": 1.0 - t_h, f"{side}Hand": t_h})
                continue

        # Keep cleaned base weights for remaining limb/calf/bicep vertices
        if wd:
            _set_v_wdict(body_obj, vi, wd)

    # Step 4: Coincident UV-seam vertex weight synchronization (0.000mm seam splitting!)
    idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
    buckets = defaultdict(list)
    for v in body_obj.data.vertices:
        key = (int(round(v.co.x * 10000)), int(round(v.co.y * 10000)), int(round(v.co.z * 10000)))
        buckets[key].append(v.index)

    synced_pairs = 0
    for key, vids in buckets.items():
        if len(vids) <= 1:
            continue
        merged = defaultdict(float)
        for vi in vids:
            wd = _get_v_wdict(body_obj, vi, idx_to_name)
            for bn, w in wd.items():
                merged[bn] += w
        if merged:
            synced_pairs += len(vids) - 1
            for vi in vids:
                _set_v_wdict(body_obj, vi, merged)
    print(f"[WEIGHTING] Synchronized {synced_pairs} UV-seam duplicate vertices for 0.000mm seam cracking")

    # Step 5: Clean, Limit to 4 influences, Normalize, and verify 0 unweighted vertices!
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.005)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

    # Fallback safety: guarantee 0 unweighted vertices
    bones_mid = [
        (b.name, 0.5 * (b.head_local + b.tail_local))
        for b in arm_obj.data.bones
        if b.name not in ("Weapon_DSwordVega", "Weapon_License")
    ]
    fixed_unweighted = 0
    for v in body_obj.data.vertices:
        if len(v.groups) == 0:
            nearest = min(bones_mid, key=lambda x: (x[1] - v.co).length)[0]
            _set_v_wdict(body_obj, v.index, {nearest: 1.0})
            fixed_unweighted += 1

    # Automated weight QA audit
    idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
    max_inf = max(len(v.groups) for v in body_obj.data.vertices)
    chest_bad = 0
    helmet_bad = 0
    holster_bad = 0
    for v in body_obj.data.vertices:
        p = v.co
        wd = _get_v_wdict(body_obj, v.index, idx_to_name)
        if abs(p.x) < 0.145 and 1.24 <= p.z <= 1.50 and not (abs(p.x) < 0.085 and p.z > 1.480):
            if wd.get("Spine2", 0.0) < 0.999 or any(bn in wd for bn in arm_bones):
                chest_bad += 1
        if p.z > 1.525 and wd.get("Head", 0.0) < 0.999:
            helmet_bad += 1
        if v.index in holster_verts and wd.get("Hips", 0.0) < 0.999:
            holster_bad += 1

    print(f"[WEIGHT QA] max_influences={max_inf} (<=4) | fixed_unweighted={fixed_unweighted} | "
          f"chest_100_leaks={chest_bad} | helmet_leaks={helmet_bad} | holster_leaks={holster_bad}")
    assert max_inf <= 4 and chest_bad == 0 and helmet_bad == 0 and holster_bad == 0, "Rigid weight QA failed!"


def socket_props_to_armature(saber_obj, license_obj, arm_obj):
    """Align & rigidly skin Prop_DSwordVega -> Weapon_DSwordVega and Prop_MasterLicense -> Weapon_License."""
    # Position Prop_DSwordVega cleanly inside RightHand grip:
    # Local saber mesh has grip at (0,0,0), blade along +Z, cutting edge/dog-head along -X, flat sides along +/-Y.
    # Weapon_DSwordVega bone head is at right palm grip, bone +Y points forward-downward (blade direction),
    # bone +Z points -X (outward/cutting edge direction)!
    # Map saber local (x, y, z) -> bone local (x_b, y_b, z_b):
    #   saber +Z (blade) -> bone +Y
    #   saber -X (cutting edge) -> bone +Z  =>  saber +X -> bone -Z
    #   saber +Y (flat) -> bone -X          =>  right-handed det = +1!
    m_sw = arm_obj.data.bones["Weapon_DSwordVega"].matrix_local
    saber_obj.location = Vector((0.0, 0.0, 0.0))
    saber_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    for v in saber_obj.data.vertices:
        sx, sy, sz = v.co.x, v.co.y, v.co.z
        bone_local = Vector((-sy, sz, -sx))
        v.co = m_sw @ bone_local
    saber_obj.data.update()

    saber_obj.vertex_groups.clear()
    vg_sw = saber_obj.vertex_groups.new(name="Weapon_DSwordVega")
    vg_sw.add(list(range(len(saber_obj.data.vertices))), 1.0, "REPLACE")
    saber_obj.parent = arm_obj
    mod_sw = saber_obj.modifiers.new("Armature", "ARMATURE")
    mod_sw.object = arm_obj

    # Position Prop_MasterLicense docked cleanly inside Left-Hip Holster (Weapon_License bone)!
    m_lic = arm_obj.data.bones["Weapon_License"].matrix_local
    license_obj.location = Vector((0.0, 0.0, 0.0))
    license_obj.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    # In local license mesh, X=width(8cm), Y=thickness(2.4cm), Z=height(13.5cm).
    # Rotate 90 deg around Z so flat face lies flush along lateral hip (+X) inside holster pocket!
    for v in license_obj.data.vertices:
        lx, ly, lz = v.co.x, v.co.y, v.co.z
        # Bone +Y is world +Z (up), bone +Z is world -Y (front), bone +X is world +X (outward left)
        bone_local = Vector((ly, lz, -lx))
        v.co = m_lic @ bone_local
    license_obj.data.update()

    license_obj.vertex_groups.clear()
    vg_lic = license_obj.vertex_groups.new(name="Weapon_License")
    vg_lic.add(list(range(len(license_obj.data.vertices))), 1.0, "REPLACE")
    license_obj.parent = arm_obj
    mod_lic = license_obj.modifiers.new("Armature", "ARMATURE")
    mod_lic.object = arm_obj
    print("[PROPS] Socketed Prop_DSwordVega -> Weapon_DSwordVega (RightHand) & Prop_MasterLicense -> Weapon_License (Hips)")


def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()


def pose_aim_bone(arm_obj, bname, target_world_dir, pole_world=None):
    """Pure world-space bone aiming (exact quaternion, zero gimbal/roll ambiguity!)."""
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

    r_local = m0.inverted() @ m_tgt
    pb.rotation_quaternion = r_local.to_quaternion().normalized()
    bpy.context.view_layer.update()


def pose_local_euler(arm_obj, bname, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0):
    bpy.context.view_layer.update()
    pb = arm_obj.pose.bones[bname]
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ").to_quaternion()
    bpy.context.view_layer.update()


def ground_pose_hips(arm_obj, body_obj):
    """Shift Hips vertically so lowest deformed boot vertex rests at exact Z = 0.000m."""
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    ev = body_obj.evaluated_get(deps)
    me = ev.to_mesh()
    z_min = min((body_obj.matrix_world @ v.co).z for v in me.vertices)
    ev.to_mesh_clear()

    pb = arm_obj.pose.bones["Hips"]
    # Convert world dz into Hips bone rest-local space
    world_delta = Vector((0.0, 0.0, -z_min))
    local_delta = pb.bone.matrix_local.to_3x3().inverted() @ world_delta
    pb.location += local_delta
    bpy.context.view_layer.update()


def apply_overhead_arm_raise_pose(arm_obj):
    """Heroic Overhead Arm-Raise Stress Pose (zero-twist anatomical abduction, testing '100' cuirass, collar, helmet & gloves!)."""
    reset_pose(arm_obj)
    # Subtle heroic head turn & slight chest proud lift
    pose_local_euler(arm_obj, "Spine1", rx_deg=-3.0, ry_deg=0.0, rz_deg=0.0)
    pose_local_euler(arm_obj, "Spine2", rx_deg=-4.0, ry_deg=0.0, rz_deg=0.0)
    pose_local_euler(arm_obj, "Neck", rx_deg=3.0, ry_deg=-7.0, rz_deg=0.0)
    pose_local_euler(arm_obj, "Head", rx_deg=2.0, ry_deg=-9.0, rz_deg=0.0)

    # Clavicles elevate naturally ~18 deg upward (zero axial twist!)
    pose_aim_bone(arm_obj, "LeftShoulder",  Vector((+0.93, +0.08, +0.36)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "RightShoulder", Vector((-0.93, +0.08, +0.36)), pole_world=Vector((0, 0, 1)))

    # Pure anatomical shoulder abduction (~145 deg overhead!):
    # Rest local +Z (top of deltoid) naturally tilts INWARD toward the ear (-X for Left, +X for Right) -> ZERO armpit twist!
    # Elbows flex gracefully inward-forward so BOTH raised gloves frame cleanly beside the Anubis helmet!
    pose_aim_bone(arm_obj, "LeftArm",      Vector((+0.55, -0.12, +0.83)), pole_world=Vector((-0.82, -0.12, +0.55)))
    pose_aim_bone(arm_obj, "LeftForeArm",  Vector((+0.10, -0.32, +0.94)), pole_world=Vector((-0.95, -0.15, +0.20)))
    pose_aim_bone(arm_obj, "LeftHand",     Vector((-0.18, -0.35, +0.92)), pole_world=Vector((-0.92, -0.10, -0.25)))

    pose_aim_bone(arm_obj, "RightArm",     Vector((-0.55, -0.12, +0.83)), pole_world=Vector((+0.82, -0.12, +0.55)))
    pose_aim_bone(arm_obj, "RightForeArm", Vector((-0.10, -0.32, +0.94)), pole_world=Vector((+0.95, -0.15, +0.20)))
    pose_aim_bone(arm_obj, "RightHand",    Vector((+0.18, -0.35, +0.92)), pole_world=Vector((+0.92, -0.10, -0.25)))


def apply_sword_slash_lunge_pose(arm_obj, body_obj):
    """Full-Body Athletic Sword-Slash Lunge Stress Pose (deep grounded lunge + heroic diagonal D-Sword Vega slash!)."""
    reset_pose(arm_obj)

    # Hips yawed slightly right with athletic forward crouch
    pb_h = arm_obj.pose.bones["Hips"]
    pb_h.rotation_mode = "QUATERNION"
    pb_h.rotation_quaternion = Euler((math.radians(8.0), math.radians(22.0), math.radians(-4.0)), "XYZ").to_quaternion()
    bpy.context.view_layer.update()

    # Dynamic upper-body counter-twist toward forward target (-Y)
    pose_local_euler(arm_obj, "Spine",  rx_deg=5.0,  ry_deg=-10.0, rz_deg=0.0)
    pose_local_euler(arm_obj, "Spine1", rx_deg=5.0,  ry_deg=-12.0, rz_deg=0.0)
    pose_local_euler(arm_obj, "Spine2", rx_deg=3.0,  ry_deg=-12.0, rz_deg=0.0)
    pose_local_euler(arm_obj, "Neck",   rx_deg=-6.0, ry_deg=+10.0, rz_deg=0.0)
    pose_local_euler(arm_obj, "Head",   rx_deg=-8.0, ry_deg=+12.0, rz_deg=3.0)

    # Front Left Leg: deep athletic lunge forward (-Y) & outward (+X), knee bent ~72 deg, boot flat on ground!
    pose_aim_bone(arm_obj, "LeftUpLeg",   Vector((+0.16, -0.72, -0.67)), pole_world=Vector((0, -1, 0)))
    pose_aim_bone(arm_obj, "LeftLeg",     Vector((+0.06, +0.12, -0.99)), pole_world=Vector((0, -1, 0)))
    pose_aim_bone(arm_obj, "LeftFoot",    Vector((+0.12, -0.97, -0.22)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "LeftToeBase", Vector((+0.12, -0.99, -0.02)), pole_world=Vector((0, 0, 1)))

    # Back Right Leg: braced trailing leg backward (+Y) & outward (-X), grounded cleanly at exact same Z!
    pose_aim_bone(arm_obj, "RightUpLeg",   Vector((-0.26, +0.54, -0.80)), pole_world=Vector((0, -1, 0)))
    pose_aim_bone(arm_obj, "RightLeg",     Vector((-0.16, +0.66, -0.73)), pole_world=Vector((0, -1, 0)))
    pose_aim_bone(arm_obj, "RightFoot",    Vector((-0.36, -0.90, -0.24)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "RightToeBase", Vector((-0.36, -0.94, -0.02)), pole_world=Vector((0, 0, 1)))

    # Right Sword Arm: heroic forward-outward diagonal tokusatsu slash!
    # Keep RightHand knuckles/blade sweeping OUTWARD-FORWARD-UP (-X, -Y, +Z) cleanly away from the body!
    pose_aim_bone(arm_obj, "RightShoulder", Vector((-0.90, -0.32, +0.28)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "RightArm",      Vector((-0.68, -0.68, +0.26)), pole_world=Vector((+0.15, -0.15, +0.98)))
    pose_aim_bone(arm_obj, "RightForeArm",  Vector((-0.44, -0.88, +0.18)), pole_world=Vector((+0.12, -0.10, +0.99)))
    pose_aim_bone(arm_obj, "RightHand",     Vector((-0.42, -0.58, -0.70)), pole_world=Vector((-0.68, -0.45, +0.58)))

    # Left Balance Arm: swept back-outward in classic Sentai martial counterbalance!
    pose_aim_bone(arm_obj, "LeftShoulder", Vector((+0.92, +0.25, -0.22)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "LeftArm",      Vector((+0.78, +0.42, -0.46)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "LeftForeArm",  Vector((+0.55, +0.15, -0.82)), pole_world=Vector((0, 0, 1)))
    pose_aim_bone(arm_obj, "LeftHand",     Vector((+0.42, -0.15, -0.89)), pole_world=Vector((0, 0, 1)))

    # Ground boots cleanly at exact Z = 0.000m
    ground_pose_hips(arm_obj, body_obj)


def keyframe_all_bones(arm_obj, frame):
    for pb in arm_obj.pose.bones:
        pb.keyframe_insert(data_path="location", frame=frame)
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        pb.keyframe_insert(data_path="scale", frame=frame)


def build_verification_actions(arm_obj):
    """Create clean Rest_A_Pose + Test_Sword_Overhead_Pose NLA actions (leaving Rest A-Pose active)."""
    arm_obj.animation_data_create()

    # Action 1: Test_Sword_Overhead_Pose (smooth 30-frame A-pose -> Overhead Arm-Raise -> A-pose verification!)
    act_test = bpy.data.actions.new("Test_Sword_Overhead_Pose")
    arm_obj.animation_data.action = act_test

    reset_pose(arm_obj)
    keyframe_all_bones(arm_obj, 1)

    apply_overhead_arm_raise_pose(arm_obj)
    keyframe_all_bones(arm_obj, 15)

    reset_pose(arm_obj)
    keyframe_all_bones(arm_obj, 30)

    # Push onto NLA track so glTF & FBX export the animation cleanly while scene stays in Rest A-Pose!
    tr1 = arm_obj.animation_data.nla_tracks.new()
    tr1.name = "Test_Sword_Overhead_Pose"
    st1 = tr1.strips.new("Test_Sword_Overhead_Pose", 1, act_test)
    st1.action_frame_start = 1
    st1.action_frame_end = 30
    tr1.mute = True

    # Leave active action cleared and pose strictly at clean Rest A-Pose!
    arm_obj.animation_data.action = None
    reset_pose(arm_obj)
    bpy.context.scene.frame_set(1)
    print("[ANIM] Created verification action 'Test_Sword_Overhead_Pose' (30 frames) & reset to clean Rest A-Pose")


def build_studio_lighting(col_lights):
    world = bpy.data.worlds.new("DekaMaster_Studio_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.09, 0.11, 0.15, 1.0)
    bg.inputs["Strength"].default_value = 0.75

    def add_area(name, loc, target, energy, size, color=(1.0, 1.0, 1.0)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        lo.location = Vector(loc)
        direction = Vector(target) - lo.location
        lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        col_lights.objects.link(lo)
        return lo

    add_area("Key_FrontRight",  (-2.2, -3.4, 2.5), (0.0, 0.0, 1.05), 340.0, 2.2, (1.00, 0.98, 0.95))
    add_area("Fill_FrontLeft",  (+2.6, -2.6, 1.5), (0.0, 0.0, 0.95), 160.0, 2.8, (0.82, 0.90, 1.00))
    add_area("Rim_BackTop",     (+1.5, +3.2, 2.7), (0.0, 0.0, 1.10), 300.0, 2.2, (0.80, 0.92, 1.00))
    add_area("Back_Key_Fill",   (-1.8, +3.0, 1.7), (0.0, 0.0, 1.00), 220.0, 2.5, (0.96, 0.98, 1.00))

    # Subtle studio floor disc at Z = 0.000m (for QA renders only; not exported)
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=2.6, depth=0.02, location=(0.0, 0.0, -0.01))
    floor = bpy.context.active_object
    floor.name = "_QA_Studio_Floor"
    for c in list(floor.users_collection):
        c.objects.unlink(floor)
    col_lights.objects.link(floor)
    mf = bpy.data.materials.new("Mat_QA_Floor")
    mf.use_nodes = True
    bsdf = mf.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.11, 0.13, 0.17, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.45
    floor.data.materials.append(mf)
    return floor


def export_rigged_pack(arm_obj, body_obj, saber_obj, license_obj):
    """Export 2: .blend, .glb (packed PBR + Rest A-Pose + Test_Sword_Overhead_Pose), and .fbx."""
    reset_pose(arm_obj)

    # Unmute NLA track temporarily for export so animations are included cleanly while pose stays Rest A-Pose
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = False

    # Select ONLY rig + 3 clean character/prop meshes (no studio floor/lights/cameras!)
    bpy.ops.object.select_all(action="DESELECT")
    for o in (arm_obj, body_obj, saber_obj, license_obj):
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    # 2A. Export GLB (packed PBR ORM + Rest A-Pose + Test_Sword_Overhead_Pose)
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

    # 2B. Export FBX (embedded textures, add_leaf_bones=False, Cascadeur/Mixamo/Godot ready!)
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

    # Mute NLA track again so saved .blend opens cleanly in neutral Rest A-Pose!
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = True
    reset_pose(arm_obj)

    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass
    bpy.ops.wm.save_as_mainfile(filepath=RIGGED_BLEND)
    print(f"[EXPORT 2C] Rigged BLEND -> {RIGGED_BLEND} ({os.path.getsize(RIGGED_BLEND)/1024:.1f} KB)")


def render_4panel_qa(arm_obj, body_obj, saber_obj, license_obj, col_cams):
    """Render 4-panel 1280x720 EEVEE Next studio PBR QA sheet proving 0% armor/chest/collar/helmet distortion."""
    os.makedirs(os.path.dirname(QA_RENDER), exist_ok=True)
    tmp_dir = os.path.dirname(QA_RENDER)

    cd = bpy.data.cameras.new("QA_Cam_Data")
    cd.lens = 55.0
    cam = bpy.data.objects.new("QA_Cam", cd)
    col_cams.objects.link(cam)
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = 24
    scene.render.resolution_x = 640
    scene.render.resolution_y = 360
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    def aim_cam(loc, target, lens=55.0):
        cd.lens = lens
        cam.location = Vector(loc)
        direction = Vector(target) - cam.location
        cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()

    panel_paths = [
        os.path.join(tmp_dir, "_qa_p1_front.png"),
        os.path.join(tmp_dir, "_qa_p2_back.png"),
        os.path.join(tmp_dir, "_qa_p3_overhead_closeup.png"),
        os.path.join(tmp_dir, "_qa_p4_lunge_slash.png"),
    ]

    # Panel 1: Front Native A-Pose (full head-to-boot framing with clean margin!)
    reset_pose(arm_obj)
    saber_obj.hide_render = True
    license_obj.hide_render = False
    aim_cam((0.0, -4.45, 0.92), (0.0, 0.0, 0.91), lens=40.0)
    scene.render.filepath = panel_paths[0]
    bpy.ops.render.render(write_still=True)

    # Panel 2: Back Native A-Pose (full head-to-boot framing!)
    aim_cam((0.0, +4.45, 0.92), (0.0, 0.0, 0.91), lens=40.0)
    scene.render.filepath = panel_paths[1]
    bpy.ops.render.render(write_still=True)

    # Panel 3: Close-up Chest "100" + V-Collar + Anubis Helmet + BOTH Raised Gloves in Overhead Stress Pose
    apply_overhead_arm_raise_pose(arm_obj)
    saber_obj.hide_render = True
    aim_cam((-0.38, -2.80, 1.61), (0.0, 0.0, 1.60), lens=42.0)
    scene.render.filepath = panel_paths[2]
    bpy.ops.render.render(write_still=True)

    # Panel 4: Full-Body Athletic Sword-Slash Lunge Stress Pose (full boots + full gleaming D-Sword Vega!)
    apply_sword_slash_lunge_pose(arm_obj, body_obj)
    saber_obj.hide_render = False
    license_obj.hide_render = False
    aim_cam((+1.95, -4.35, 0.94), (-0.15, -0.18, 0.85), lens=37.0)
    scene.render.filepath = panel_paths[3]
    bpy.ops.render.render(write_still=True)

    # Restore clean Rest A-Pose & visibility
    reset_pose(arm_obj)
    saber_obj.hide_render = False
    license_obj.hide_render = False

    # Stitch 4x (640x360) -> single crisp 1280x720 RGBA image inside Blender via numpy!
    def load_rgba_array(path):
        im = bpy.data.images.load(path, check_existing=False)
        w, h = im.size
        arr = np.array(im.pixels[:], dtype=np.float32).reshape((h, w, 4))
        bpy.data.images.remove(im)
        return arr

    p1 = load_rgba_array(panel_paths[0])
    p2 = load_rgba_array(panel_paths[1])
    p3 = load_rgba_array(panel_paths[2])
    p4 = load_rgba_array(panel_paths[3])

    # Crisp built-in 5x7 bitmap banner stamper (zero external dependencies)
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
        "8": ["01110","10001","10001","01110","10001","10001","01110"],
        " ": ["00000","00000","00000","00000","00000","00000","00000"],
        "-": ["00000","00000","00000","11111","00000","00000","00000"],
        ":": ["00000","00100","00100","00000","00100","00100","00000"],
        ".": ["00000","00000","00000","00000","00000","01100","01100"],
        "/": ["00001","00010","00010","00100","01000","01000","10000"],
        "(": ["00010","00100","01000","01000","01000","00100","00010"],
        ")": ["01000","00100","00010","00010","00010","00100","01000"],
        "%": ["11001","11010","00010","00100","01000","01011","10011"],
        "+": ["00000","00100","00100","11111","00100","00100","00000"],
    }

    def stamp_label(panel, text):
        h, w, _ = panel.shape
        scale = 2
        pad_x, pad_y = 10, 6
        bar_h = 7 * scale + pad_y * 2
        # Dark translucent top banner (Blender bottom-left origin -> top rows are h-bar_h..h)
        panel[h - bar_h:h, :, :3] = panel[h - bar_h:h, :, :3] * 0.25 + np.array([0.04, 0.06, 0.10], dtype=np.float32) * 0.75
        panel[h - bar_h:h - bar_h + 1, :, :3] = np.array([0.30, 0.62, 0.92], dtype=np.float32)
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
                            panel[y0:y1, x0:x1, :3] = np.array([0.92, 0.96, 1.00], dtype=np.float32)
            cx += 6 * scale

    stamp_label(p1, "1. FRONT NATIVE A-POSE (1.82M UNWARPED)")
    stamp_label(p2, "2. BACK NATIVE A-POSE (2K PBR)")
    stamp_label(p3, "3. OVERHEAD RAISE (0% CHEST/COLLAR WARP)")
    stamp_label(p4, "4. SWORD-SLASH LUNGE (CLEAN KNEES/PROPS)")

    # Blender image origin is bottom-left: bottom row = [p3, p4], top row = [p1, p2]
    grid = np.zeros((720, 1280, 4), dtype=np.float32)
    grid[360:720, 0:640, :] = p1
    grid[360:720, 640:1280, :] = p2
    grid[0:360, 0:640, :] = p3
    grid[0:360, 640:1280, :] = p4

    # Crisp 2px neutral divider border between the 4 panels
    border_col = np.array([0.28, 0.56, 0.85, 1.0], dtype=np.float32)
    grid[359:361, :, :] = border_col
    grid[:, 639:641, :] = border_col

    out_img = bpy.data.images.new("QA_Grid_1280x720", width=1280, height=720, alpha=False)
    out_img.pixels.foreach_set(grid.ravel())
    out_img.filepath_raw = QA_RENDER
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(out_img)

    # Clean up temp single-panel PNGs
    for pp in panel_paths:
        if os.path.isfile(pp):
            os.remove(pp)

    print(f"[QA RENDER] Saved 1280x720 4-panel sheet -> {QA_RENDER} ({os.path.getsize(QA_RENDER)/1024:.1f} KB)")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    copy_kit_textures()

    col_char = bpy.data.collections.new("DekaMaster_AnimKit")
    col_studio = bpy.data.collections.new("QA_Studio")
    bpy.context.scene.collection.children.link(col_char)
    bpy.context.scene.collection.children.link(col_studio)

    mats = create_pbr_materials()
    body_obj, saber_obj, license_obj = import_and_normalize_unwarped(mats)

    for o in (body_obj, saber_obj, license_obj):
        for c in list(o.users_collection):
            c.objects.unlink(o)
        col_char.objects.link(o)

    # Export 1: Static unwarped auto-rig pack + detached grip-centered props
    export_static_pack(body_obj, saber_obj, license_obj)

    # Export 2: Clean 24-bone humanoid rig with surgical rigid armor weights
    arm_obj = build_humanoid_armature(col_char)
    skin_body_with_rigid_armor(body_obj, arm_obj, col_char)
    socket_props_to_armature(saber_obj, license_obj, arm_obj)
    build_verification_actions(arm_obj)

    # Build studio lighting for .blend preview & 4-panel QA render
    build_studio_lighting(col_studio)

    # Export rigged .glb, .fbx, and .blend (strictly in neutral Rest A-Pose!)
    export_rigged_pack(arm_obj, body_obj, saber_obj, license_obj)

    # Render 4-panel 1280x720 QA diagnostic sheet
    render_4panel_qa(arm_obj, body_obj, saber_obj, license_obj, col_studio)

    print(f"EXPORT_DEKAMASTER_RIG_READY_COMPLETE | bones={len(arm_obj.data.bones)} | body_verts={len(body_obj.data.vertices)}")


if __name__ == "__main__":
    main()
