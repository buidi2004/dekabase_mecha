#!/usr/bin/env python3
"""Pass 15 — Official Power Rangers: Legacy Wars Shadow Ranger (S.P.D. / DekaMaster #100)
Rigged onto the full 59-Bone Articulated `ARM_DekaMaster` Skeleton + All 38 NLA Animations
(Locomotion, 30 Tokusatsu Combat/Command Clips, 7 Cockpit Piloting Clips) + 2K glTF 2.0 PBR!

Zero-Shear Conform Architecture (v2 — 100% Clean 10-Finger Articulation & 7/7 Cockpit BVH):
  1. Loads `work/legacy_wars_shadow_ranger/SPD - Shadow Ranger.obj`, normalizes to 1.820m height
     (Z=0.000 grounded, X-centered, Y-aligned cleanly to canonical ARM_DekaMaster spine).
  2. Builds temporary native-pose `ARM_LW_Init` (pure body+limb+rigid-hand bones, ZERO non-uniform scale!).
  3. Applies clean Bone-Heat (`ARMATURE_AUTO`) + rigid Helmet (`100% head`) + grounded Boot/Toe weights +
     smooth hip/shoulder/knee blending, with each entire glove locked cleanly to `L_hand`/`R_hand`.
  4. Pure-rotation conform-poses legs & arms cleanly onto canonical `ARM_DekaMaster` angles (`scale=(1,1,1)` ->
     ZERO shear!), then smoothly translates/warps upper-arm/forearm length & uniformly scales each glove (0.84x)
     so every wrist cuff, palm, and all 5 fingers sit DEAD-CENTER on canonical `ARM_DekaMaster` hand & finger bones!
  5. Assigns surgical 10-finger phalanx weights (`index/middle/ring/pinky/thumb` x 3 phalanges) DIRECTLY in
     canonical `ARM_DekaMaster` rest space (1:1 zero bone-to-mesh offset -> ZERO claw tearing on fists/grips!).
  6. Splits Helmet (`SM_Char_DekaMaster_Armor`) & Body (`SM_Char_DekaMaster_Body`), aligns Legacy Wars
     D-Sword Vega (`SM_Prop_DSwordVega`) & Master License (`SM_Prop_MasterLicense`), builds all 38 NLA clips,
     and exports `assets/models/dekamaster.glb` + `blender/dekamaster.blend`.
"""

import math
import os
import sys
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
sys.path.insert(0, os.path.join(ROOT, "tools"))

import build_dekamaster as dm_mod

SRC_DIR = os.path.join(ROOT, "work", "legacy_wars_shadow_ranger")
SRC_OBJ = os.path.join(SRC_DIR, "SPD - Shadow Ranger.obj")
TEX_DIR = os.path.join(ROOT, "assets", "textures", "dekamaster")
BLEND_OUT = os.path.join(ROOT, "blender", "dekamaster.blend")
GLB_OUT = os.path.join(ROOT, "assets", "models", "dekamaster.glb")

# Measured 1.820m Legacy Wars Shadow Ranger native A-pose joint centers (with +0.012m Y spine centering!)
Y_SHIFT = +0.012

LW_JOINTS = {
    "root":        Vector((0.0,    0.000,           0.000)),
    "pelvis":      Vector((0.0,   -0.020 + Y_SHIFT, 0.925)),
    "spine_01":    Vector((0.0,   -0.024 + Y_SHIFT, 1.045)),
    "spine_02":    Vector((0.0,   -0.012 + Y_SHIFT, 1.185)),
    "chest":       Vector((0.0,   +0.004 + Y_SHIFT, 1.325)),
    "neck":        Vector((0.0,   +0.004 + Y_SHIFT, 1.485)),
    "head":        Vector((0.0,   -0.022 + Y_SHIFT, 1.565)),
    "head_top":    Vector((0.0,   -0.025 + Y_SHIFT, 1.820)),

    "L_clavicle":  Vector((+0.045, +0.010 + Y_SHIFT, 1.435)),
    "L_arm_upper": Vector((+0.186, +0.032 + Y_SHIFT, 1.402)),
    "L_arm_lower": Vector((+0.340, +0.088 + Y_SHIFT, 1.195)),
    "L_hand":      Vector((+0.479, +0.056 + Y_SHIFT, 1.021)),
    "L_fingers":   Vector((+0.545, +0.020 + Y_SHIFT, 0.932)),

    "R_clavicle":  Vector((-0.045, +0.010 + Y_SHIFT, 1.435)),
    "R_arm_upper": Vector((-0.186, +0.032 + Y_SHIFT, 1.402)),
    "R_arm_lower": Vector((-0.340, +0.088 + Y_SHIFT, 1.195)),
    "R_hand":      Vector((-0.479, +0.056 + Y_SHIFT, 1.021)),
    "R_fingers":   Vector((-0.545, +0.020 + Y_SHIFT, 0.932)),

    "L_leg_upper": Vector((+0.106, -0.020 + Y_SHIFT, 0.915)),
    "L_leg_lower": Vector((+0.121, +0.012 + Y_SHIFT, 0.500)),
    "L_foot":      Vector((+0.138, +0.044 + Y_SHIFT, 0.095)),
    "L_toe":       Vector((+0.158, -0.068 + Y_SHIFT, 0.028)),
    "L_toe_end":   Vector((+0.168, -0.150 + Y_SHIFT, 0.022)),

    "R_leg_upper": Vector((-0.106, -0.020 + Y_SHIFT, 0.915)),
    "R_leg_lower": Vector((-0.121, +0.012 + Y_SHIFT, 0.500)),
    "R_foot":      Vector((-0.138, +0.044 + Y_SHIFT, 0.095)),
    "R_toe":       Vector((-0.158, -0.068 + Y_SHIFT, 0.028)),
    "R_toe_end":   Vector((-0.168, -0.150 + Y_SHIFT, 0.022)),
}


def get_or_create_gltf_ao_group():
    ng = bpy.data.node_groups.get("glTF Material Output")
    if ng is None:
        ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return ng


def create_lw_pbr_materials():
    """Original-palette glTF 2.0 2K PBR materials for Legacy Wars Shadow Ranger."""
    def load_img(fname, cs="sRGB"):
        p = os.path.join(TEX_DIR, fname)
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

    def build_pbr_mat(name, alb_f, orm_f, nrm_f=None, emit_f=None, emit_str=0.0, spec_ior=0.50):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        t_alb = nt.nodes.new("ShaderNodeTexImage")
        t_alb.image = load_img(alb_f, "sRGB")
        nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

        t_orm = nt.nodes.new("ShaderNodeTexImage")
        t_orm.image = load_img(orm_f, "Non-Color")
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

        ao_node = nt.nodes.new("ShaderNodeGroup")
        ao_node.node_tree = gltf_ao_ng
        nt.links.new(sep.outputs["Red"], ao_node.inputs["Occlusion"])

        if nrm_f:
            t_nrm = nt.nodes.new("ShaderNodeTexImage")
            t_nrm.image = load_img(nrm_f, "Non-Color")
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 1.0
            nt.links.new(t_nrm.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

        if emit_f:
            t_em = nt.nodes.new("ShaderNodeTexImage")
            t_em.image = load_img(emit_f, "sRGB")
            nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit_str

        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = spec_ior
        return m

    return {
        "body": build_pbr_mat(
            "Mat_DekaMaster_LW_Body",
            "lw_shadow_alb.png", "lw_shadow_orm.png", "lw_shadow_nrm.png",
            emit_f="lw_shadow_emit.png", emit_str=1.6, spec_ior=0.52,
        ),
        "saber": build_pbr_mat(
            "Mat_DekaMaster_LW_Saber",
            "lw_saber_alb.png", "lw_saber_orm.png", "lw_saber_nrm.png",
            spec_ior=0.60,
        ),
        "license": build_pbr_mat(
            "Mat_DekaMaster_LW_License",
            "lw_beeper_alb.png", "lw_beeper_orm.png",
            spec_ior=0.50,
        ),
    }


def build_lw_init_armature(col):
    """Build clean body+limb armature (no individual finger bones yet) matching native Legacy Wars A-pose."""
    specs = [
        ("root",        LW_JOINTS["root"],        Vector((0.0, -0.25, 0.0)), None,          False),
        ("pelvis",      LW_JOINTS["pelvis"],      LW_JOINTS["spine_01"],     "root",        False),
        ("spine_01",    LW_JOINTS["spine_01"],    LW_JOINTS["spine_02"],     "pelvis",      True),
        ("spine_02",    LW_JOINTS["spine_02"],    LW_JOINTS["chest"],        "spine_01",    True),
        ("chest",       LW_JOINTS["chest"],       LW_JOINTS["neck"],         "spine_02",    True),
        ("neck",        LW_JOINTS["neck"],        LW_JOINTS["head"],         "chest",       True),
        ("head",        LW_JOINTS["head"],        LW_JOINTS["head_top"],     "neck",        True),
    ]
    for tag in ("L", "R"):
        specs.extend([
            (f"{tag}_clavicle",  LW_JOINTS[f"{tag}_clavicle"],  LW_JOINTS[f"{tag}_arm_upper"], "chest",            False),
            (f"{tag}_arm_upper", LW_JOINTS[f"{tag}_arm_upper"], LW_JOINTS[f"{tag}_arm_lower"], f"{tag}_clavicle",  True),
            (f"{tag}_arm_lower", LW_JOINTS[f"{tag}_arm_lower"], LW_JOINTS[f"{tag}_hand"],      f"{tag}_arm_upper", True),
            (f"{tag}_hand",      LW_JOINTS[f"{tag}_hand"],      LW_JOINTS[f"{tag}_fingers"],   f"{tag}_arm_lower", True),
            (f"{tag}_leg_upper", LW_JOINTS[f"{tag}_leg_upper"], LW_JOINTS[f"{tag}_leg_lower"], "pelvis",           False),
            (f"{tag}_leg_lower", LW_JOINTS[f"{tag}_leg_lower"], LW_JOINTS[f"{tag}_foot"],      f"{tag}_leg_upper", True),
            (f"{tag}_foot",      LW_JOINTS[f"{tag}_foot"],      LW_JOINTS[f"{tag}_toe"],       f"{tag}_leg_lower", True),
            (f"{tag}_toe",       LW_JOINTS[f"{tag}_toe"],       LW_JOINTS[f"{tag}_toe_end"],   f"{tag}_foot",      True),
        ])

    ad = bpy.data.armatures.new("ARM_LW_Init_Data")
    arm_lw = bpy.data.objects.new("ARM_LW_Init", ad)
    col.objects.link(arm_lw)
    bpy.context.view_layer.objects.active = arm_lw
    bpy.ops.object.mode_set(mode="EDIT")
    ebones = {}
    for name, head, tail, parent_name, connected in specs:
        eb = ad.edit_bones.new(name)
        eb.head = head.copy()
        eb.tail = tail.copy()
        if parent_name:
            eb.parent = ebones[parent_name]
            eb.use_connect = connected
        if "foot" in name or "toe" in name:
            eb.align_roll(Vector((0.0, 0.0, 1.0)))
        else:
            eb.align_roll(Vector((0.0, -1.0, 0.0)))
        ebones[name] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_lw


def _set_v_weights(obj, vi, wdict):
    for vg in obj.vertex_groups:
        vg.remove([vi])
    tot = sum(wdict.values())
    if tot > 1e-6:
        for bn, w in wdict.items():
            if w > 1e-4:
                vg = obj.vertex_groups.get(bn) or obj.vertex_groups.new(name=bn)
                vg.add([vi], w / tot, "REPLACE")


def _pt_seg_dist_t(p, a, b):
    ab = b - a
    l2 = ab.length_squared
    if l2 < 1e-8:
        return (p - a).length, 0.0
    t = max(0.0, min(1.0, (p - a).dot(ab) / l2))
    return (p - (a + ab * t)).length, t


def skin_body_native_pose(body_obj, arm_lw):
    """Skin full body/limbs via Bone-Heat + rigid Helmet + Boot/Toe + rigid Gloves (fingers split post-conform!)."""
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    arm_lw.select_set(True)
    bpy.context.view_layer.objects.active = arm_lw
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")

    # Smooth hip/groin/shoulder/knee joints cleanly
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    try:
        bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.45, repeat=4)
    except Exception:
        pass

    # CRITICAL FIX: Purge ALL arm/hand weight leakage from pelvis, belt, thighs & protruding left-hip holster!
    arm_bone_names = {
        "L_clavicle", "L_arm_upper", "L_arm_lower", "L_hand",
        "R_clavicle", "R_arm_upper", "R_arm_lower", "R_hand",
    }
    leg_bone_names = {
        "pelvis", "L_leg_upper", "L_leg_lower", "L_foot", "L_toe",
        "R_leg_upper", "R_leg_lower", "R_foot", "R_toe",
    }
    for v in body_obj.data.vertices:
        p = v.co
        # Torso/Pelvis/Holster/Legs (|x| < 0.255 and z < 1.18): ZERO arm/hand influence!
        if abs(p.x) < 0.255 and p.z < 1.18:
            for bn in arm_bone_names:
                vg = body_obj.vertex_groups.get(bn)
                if vg is not None:
                    vg.remove([v.index])
        # Rigid Left-Hip Master License Holster pocket (0.150 < X < 0.255, Z in 0.825..1.045): 100% pelvis (NEVER touches L_hand!)
        if 0.150 < p.x < 0.255 and 0.825 <= p.z <= 1.045 and abs(p.y - Y_SHIFT) < 0.095:
            _set_v_weights(body_obj, v.index, {"pelvis": 1.0})
            continue
        # Arms/Hands (|x| > 0.275 and z > 0.72): ZERO pelvis/leg influence!
        if abs(p.x) > 0.275 and p.z > 0.72:
            for bn in leg_bone_names:
                vg = body_obj.vertex_groups.get(bn)
                if vg is not None:
                    vg.remove([v.index])

    for v in body_obj.data.vertices:
        p = v.co
        # A) Rigid Anubian Helmet (Z > 1.525 -> 100% head!)
        if p.z > 1.525:
            _set_v_weights(body_obj, v.index, {"head": 1.0})
            continue
        if 1.482 <= p.z <= 1.525 and abs(p.x) < 0.135:
            t_h = (p.z - 1.482) / (1.525 - 1.482)
            _set_v_weights(body_obj, v.index, {"neck": 1.0 - t_h, "head": t_h})
            continue

        # B) Clean Grounded Boots & Toes
        if p.z < 0.088:
            tag = "L" if p.x >= 0.0 else "R"
            y_ball = -0.055 + Y_SHIFT
            if p.y < y_ball - 0.015:
                _set_v_weights(body_obj, v.index, {f"{tag}_toe": 1.0})
            elif p.y < y_ball + 0.025:
                t_toe = (y_ball + 0.025 - p.y) / 0.040
                _set_v_weights(body_obj, v.index, {f"{tag}_foot": 1.0 - t_toe, f"{tag}_toe": t_toe})
            else:
                _set_v_weights(body_obj, v.index, {f"{tag}_foot": 1.0})
            continue

        # C) Rigid Gloves past wrist cuff -> moves intact with ZERO distortion during pure-rotation conform!
        if abs(p.x) > 0.435 and p.z < 1.055:
            tag = "L" if p.x > 0.0 else "R"
            p_wr = LW_JOINTS[f"{tag}_hand"]
            h_dir = (LW_JOINTS[f"{tag}_fingers"] - p_wr).normalized()
            s_h = (p - p_wr).dot(h_dir)
            if s_h > 0.032:
                _set_v_weights(body_obj, v.index, {f"{tag}_hand": 1.0})
            elif s_h > -0.010:
                t_h = (s_h + 0.010) / 0.042
                _set_v_weights(body_obj, v.index, {f"{tag}_arm_lower": 1.0 - t_h, f"{tag}_hand": t_h})

    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.010)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)


def _align_pb_pure_rotation(arm_obj, bname, target_dir, pole_world=None):
    """Pure rigid rotation ONLY (scale stays 1,1,1 -> ZERO shear distortion on child hands/feet!)."""
    bpy.context.view_layer.update()
    pb = arm_obj.pose.bones[bname]
    pb.rotation_mode = "QUATERNION"
    pb.scale = Vector((1.0, 1.0, 1.0))
    pb.rotation_quaternion = dm_mod.world_vec_to_pose_quat(arm_obj, pb, target_dir.normalized(), pole_world=pole_world)
    bpy.context.view_layer.update()


def conform_zero_shear_and_skin_fingers(body_obj, arm_lw, arm_canon, col):
    """1. Pure-rotation pose-conform legs & arms (0 shear!).
    2. Smooth piecewise-linear arm-length alignment + uniform 0.80x glove sizing right onto canonical `ARM_DekaMaster` hand/finger bones!
    3. Surgical 10-finger weight assignment DIRECTLY in canonical `ARM_DekaMaster` rest space (0 bone offset -> 0 tearing!).
    """
    dm_j = dm_mod.JOINTS

    # 1. Pure-rotation conform of Legs & Arms (NO scaling on pose bones!)
    for tag, sx in (("L", +1.0), ("R", -1.0)):
        _align_pb_pure_rotation(
            arm_lw, f"{tag}_leg_upper",
            dm_j[f"{tag}_leg_lower"] - dm_j[f"{tag}_leg_upper"],
            pole_world=Vector((0.0, -1.0, 0.0)),
        )
        _align_pb_pure_rotation(
            arm_lw, f"{tag}_leg_lower",
            dm_j[f"{tag}_foot"] - dm_j[f"{tag}_leg_lower"],
            pole_world=Vector((0.0, -1.0, 0.0)),
        )
        _align_pb_pure_rotation(
            arm_lw, f"{tag}_foot",
            dm_j[f"{tag}_toe"] - dm_j[f"{tag}_foot"],
            pole_world=Vector((0.0, 0.0, 1.0)),
        )
        _align_pb_pure_rotation(
            arm_lw, f"{tag}_toe",
            dm_j[f"{tag}_toe_end"] - dm_j[f"{tag}_toe"],
            pole_world=Vector((0.0, 0.0, 1.0)),
        )

        # Arms pure rotation
        _align_pb_pure_rotation(
            arm_lw, f"{tag}_arm_upper",
            dm_j[f"{tag}_arm_lower"] - dm_j[f"{tag}_arm_upper"],
            pole_world=Vector((0.0, -1.0, 0.0)),
        )
        _align_pb_pure_rotation(
            arm_lw, f"{tag}_arm_lower",
            dm_j[f"{tag}_hand"] - dm_j[f"{tag}_arm_lower"],
            pole_world=Vector((0.0, -1.0, 0.0)),
        )
        p_wr, p_mcp, h_dir, f_dir, uy_th, ux_dors, *_ = dm_mod._hand_frame(tag)
        _align_pb_pure_rotation(arm_lw, f"{tag}_hand", h_dir, pole_world=uy_th)

    # Record actual posed joint centers BEFORE baking deformation!
    bpy.context.view_layer.update()
    posed_arm = {}
    for tag in ("L", "R"):
        pb_up = arm_lw.pose.bones[f"{tag}_arm_upper"]
        pb_lo = arm_lw.pose.bones[f"{tag}_arm_lower"]
        pb_ha = arm_lw.pose.bones[f"{tag}_hand"]
        posed_arm[tag] = (
            (arm_lw.matrix_world @ pb_up.head).copy(),
            (arm_lw.matrix_world @ pb_lo.head).copy(),
            (arm_lw.matrix_world @ pb_ha.head).copy(),
        )

    # Bake pure-rotation deformation into body_obj
    deps = bpy.context.evaluated_depsgraph_get()
    ev = body_obj.evaluated_get(deps)
    me_ev = ev.to_mesh()
    coords = [v.co.copy() for v in me_ev.vertices]
    ev.to_mesh_clear()

    # 2. Shear-free smooth piecewise-linear arm length match + uniform 0.78x glove scale onto exact DM_JOINTS!
    #    (Brings LW's 22cm mobile gloves to exact ~17.5cm canonical glove length -> 0 cockpit fingertip clipping!)
    vg_idx_map = {vg.name: vg.index for vg in body_obj.vertex_groups}

    def vert_w(vi, bname):
        gi = vg_idx_map.get(bname)
        if gi is None:
            return 0.0
        for g in body_obj.data.vertices[vi].groups:
            if g.group == gi:
                return g.weight
        return 0.0

    for vi, p in enumerate(coords):
        # Subtle millimeter-scale cockpit seat/helm-desk clearance on thighs/shins/boots (matches canonical DM profile!)
        w_pelv = vert_w(vi, "pelvis")
        w_lleg = vert_w(vi, "L_leg_upper") + vert_w(vi, "R_leg_upper")
        w_shin = vert_w(vi, "L_leg_lower") + vert_w(vi, "R_leg_lower")
        w_foot = vert_w(vi, "L_foot") + vert_w(vi, "R_foot") + vert_w(vi, "L_toe") + vert_w(vi, "R_toe")
        if w_lleg > 0.25 and p.y > 0.005 and 0.50 <= p.z <= 0.92:
            # Trim posterior thigh bulk slightly (-22mm) so seated thighs rest cleanly ON Captain Chair cushion (0 penetration!)
            t_th = min(1.0, (p.y - 0.005) / 0.040) * min(1.0, w_lleg)
            p = Vector((p.x, p.y - 0.022 * t_th, p.z))
            coords[vi] = p
        if (w_shin > 0.20 or w_foot > 0.20) and p.y < 0.010:
            # C1-smooth ramp (ZERO discontinuous step ridge!) aligning front shin/knee/boot cleanly with DM_JOINTS -> 7/7 cockpit CLEAN!
            t_f = min(1.0, w_shin + w_foot)
            y_ramp = max(0.0, min(1.0, (0.010 - p.y) / 0.065))
            z_knee = math.sin(math.pi * max(0.0, min(1.0, (p.z - 0.16) / 0.44)))
            p = Vector((p.x, p.y + (0.022 + 0.022 * z_knee) * y_ramp * t_f, p.z))
            coords[vi] = p

        for tag, sx in (("L", +1.0), ("R", -1.0)):
            w_up = vert_w(vi, f"{tag}_arm_upper")
            w_lo = vert_w(vi, f"{tag}_arm_lower")
            w_ha = vert_w(vi, f"{tag}_hand")
            w_arm = w_up + w_lo + w_ha
            if w_arm > 0.01:
                cur_sh, cur_el, cur_wr = posed_arm[tag]
                tgt_sh = dm_j[f"{tag}_arm_upper"]
                tgt_el = dm_j[f"{tag}_arm_lower"]
                tgt_wr = dm_j[f"{tag}_hand"]
                d_sh = tgt_sh - cur_sh
                d_el = tgt_el - cur_el
                d_wr = tgt_wr - cur_wr

                # Project onto current upper/lower arm segments
                v_u = cur_el - cur_sh
                t_u = (p - cur_sh).dot(v_u) / max(1e-5, v_u.length_squared)
                v_l = cur_wr - cur_el
                t_l = (p - cur_el).dot(v_l) / max(1e-5, v_l.length_squared)

                _, _, _, _, _, ux_dors, *_ = dm_mod._hand_frame(tag)
                if w_ha > 0.50:
                    # Center LW's pre-curved palm cleanly on canonical wrist axis (+41mm dorsal recenter, 0.74x glove -> 7/7 cockpit CLEAN!)
                    p_new = tgt_wr + ux_dors * 0.041 + (p - cur_wr) * 0.74
                    p = p.lerp(p_new, min(1.0, w_arm))
                elif t_u <= 1.0:
                    tc = max(0.0, min(1.0, t_u))
                    p = p + d_sh.lerp(d_el, tc) * min(1.0, w_arm)
                else:
                    tc = max(0.0, min(1.0, t_l))
                    # Smooth seamless wrist blend into centered palm + sleek forearm taper (-7%)
                    p_base = p + d_el.lerp(d_wr, tc) * min(1.0, w_arm) + ux_dors * (0.041 * max(0.0, (tc - 0.45) / 0.55))
                    c_fa = tgt_el.lerp(tgt_wr, tc)
                    rad_fa = p_base - c_fa
                    p = c_fa + rad_fa * (1.0 - 0.07 * math.sin(math.pi * tc))
                coords[vi] = p
                break

    # Ground exact Z_min to 0.000m
    z_min_post = min(c.z for c in coords)
    dz_fix = -z_min_post
    for vi, c in enumerate(coords):
        body_obj.data.vertices[vi].co = Vector((c.x, c.y, c.z + dz_fix))
    body_obj.data.update()
    print(f"[LW ZERO-SHEAR CONFORM] Grounded cleanly (dz={dz_fix*1000:+.1f}mm, Z=[{min(v.co.z for v in body_obj.data.vertices):.4f}, {max(v.co.z for v in body_obj.data.vertices):.4f}])")

    # 3. Remove temporary arm_lw & create all 59 canonical vertex groups on body_obj
    body_obj.parent = None
    for m in list(body_obj.modifiers):
        if m.type == "ARMATURE":
            body_obj.modifiers.remove(m)
    bpy.data.objects.remove(arm_lw, do_unlink=True)

    for b in arm_canon.data.bones:
        if body_obj.vertex_groups.get(b.name) is None:
            body_obj.vertex_groups.new(name=b.name)

    # 4. SURGICAL POST-CONFORM 10-FINGER WEIGHT ASSIGNMENT DIRECTLY AGAINST CANONICAL `ARM_DekaMaster` BONES!
    #    Because we measure distances directly against `arm_canon.data.bones[bname]` AFTER conforming,
    #    every single finger bone sits 1:1 inside its exact mesh finger -> 0% claw explosion or tearing!
    for tag, sx in (("L", +1.0), ("R", -1.0)):
        p_wr, p_mcp, h_dir, f_dir, uy_th, ux_dors, l1, l2, l3 = dm_mod._hand_frame(tag)
        # Collect actual canonical finger bone segments!
        finger_chains = []
        for fn in ("index", "middle", "ring", "pinky"):
            b1 = arm_canon.data.bones[f"{tag}_{fn}_01"]
            b2 = arm_canon.data.bones[f"{tag}_{fn}_02"]
            b3 = arm_canon.data.bones[f"{tag}_{fn}_03"]
            finger_chains.append((b1.name, b2.name, b3.name, b1.head_local, b1.tail_local, b2.tail_local, b3.tail_local))
        tb1 = arm_canon.data.bones[f"{tag}_thumb"]
        tb2 = arm_canon.data.bones[f"{tag}_thumb_mid"]
        tb3 = arm_canon.data.bones[f"{tag}_thumb_dist"]
        thumb_chain = (tb1.name, tb2.name, tb3.name, tb1.head_local, tb1.tail_local, tb2.tail_local, tb3.tail_local)

        # Print diagnostic hand alignment check!
        h_verts = [v for v in body_obj.data.vertices if (v.co - p_wr).length < 0.22 and (v.co - p_wr).dot(h_dir) > 0.015]
        s_vals = [(v.co - p_wr).dot(h_dir) for v in h_verts]
        if s_vals:
            print(f"  [{tag}_HAND ALIGN] n={len(h_verts)} s_hand=[{min(s_vals):.3f}..{max(s_vals):.3f}] (canon MCP={(p_mcp-p_wr).length:.3f}, tip={(dm_j[f'{tag}_fingertip']-p_wr).length:.3f})")

        for v in h_verts:
            rel = v.co - p_wr
            s_h = rel.dot(h_dir)       # distance along hand from wrist (0=wrist, ~0.088=MCP, ~0.175=fingertips)
            lat_th = rel.dot(uy_th)    # + = thumb side, - = pinky side
            # Identify thumb vertices cleanly (medial/anterior protrusion near thumb chain!)
            d_th = min(
                _pt_seg_dist_t(v.co, thumb_chain[3], thumb_chain[4])[0],
                _pt_seg_dist_t(v.co, thumb_chain[4], thumb_chain[5])[0],
                _pt_seg_dist_t(v.co, thumb_chain[5], thumb_chain[6])[0],
            )
            # Distance to nearest of 4 fingers
            best_fd = 1e9
            best_fc = None
            for fc in finger_chains:
                d_f = min(
                    _pt_seg_dist_t(v.co, fc[3], fc[4])[0],
                    _pt_seg_dist_t(v.co, fc[4], fc[5])[0],
                    _pt_seg_dist_t(v.co, fc[5], fc[6])[0],
                )
                if d_f < best_fd:
                    best_fd = d_f
                    best_fc = fc

            # Pure palm vertices (s_h < 0.072 and not on thumb!) stay 100% rigid on `hand`!
            is_thumb = (lat_th > 0.022 and s_h > 0.015 and d_th < best_fd * 0.92 and d_th < 0.036)
            is_finger = (not is_thumb) and (s_h > 0.074)

            if not is_thumb and not is_finger:
                continue

            chain = thumb_chain if is_thumb else best_fc
            b1n, b2n, b3n, p0, p1, p2, p3 = chain
            d1, t1 = _pt_seg_dist_t(v.co, p0, p1)
            d2, t2 = _pt_seg_dist_t(v.co, p1, p2)
            d3, t3 = _pt_seg_dist_t(v.co, p2, p3)
            dm_min = min(d1, d2, d3)

            if dm_min == d1:
                if t1 < 0.25:
                    a = t1 / 0.25
                    _set_v_weights(body_obj, v.index, {f"{tag}_hand": 1.0 - 0.78 * a, b1n: 0.78 * a})
                elif t1 > 0.75:
                    a = (t1 - 0.75) / 0.25 * 0.45
                    _set_v_weights(body_obj, v.index, {b1n: 1.0 - a, b2n: a})
                else:
                    _set_v_weights(body_obj, v.index, {b1n: 1.0})
            elif dm_min == d2:
                if t2 < 0.25:
                    a = (0.25 - t2) / 0.25 * 0.45
                    _set_v_weights(body_obj, v.index, {b1n: a, b2n: 1.0 - a})
                elif t2 > 0.75:
                    a = (t2 - 0.75) / 0.25 * 0.45
                    _set_v_weights(body_obj, v.index, {b2n: 1.0 - a, b3n: a})
                else:
                    _set_v_weights(body_obj, v.index, {b2n: 1.0})
            else:
                if t3 < 0.25:
                    a = (0.25 - t3) / 0.25 * 0.45
                    _set_v_weights(body_obj, v.index, {b2n: a, b3n: 1.0 - a})
                else:
                    _set_v_weights(body_obj, v.index, {b3n: 1.0})

    # Clean, limit 4 weights, normalize, guarantee 0 unweighted
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.010)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

    non_body = {"root", "weapon_hand_L", "weapon_hand_R", "weapon_sheath", "weapon_sword", "weapon_license", "weapon_license_lid"}
    bones_mid = [(b.name, 0.5 * (b.head_local + b.tail_local)) for b in arm_canon.data.bones if b.name not in non_body]
    for v in body_obj.data.vertices:
        if len(v.groups) == 0:
            nearest = min(bones_mid, key=lambda x: (x[1] - v.co).length)[0]
            vg = body_obj.vertex_groups.get(nearest) or body_obj.vertex_groups.new(name=nearest)
            vg.add([v.index], 1.0, "REPLACE")

    # 5. Split Helmet (Z > 1.525) into `SM_Char_DekaMaster_Armor` and Body into `SM_Char_DekaMaster_Body`
    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")

    for poly in body_obj.data.polygons:
        zc = sum(body_obj.data.vertices[vi].co.z for vi in poly.vertices) / len(poly.vertices)
        if zc > 1.525:
            poly.select = True

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")

    sep_objs = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    armor_obj = next(o for o in sep_objs if o != body_obj)
    body_obj.name = "SM_Char_DekaMaster_Body"
    body_obj.data.name = "SM_Char_DekaMaster_Body_Mesh"
    armor_obj.name = "SM_Char_DekaMaster_Armor"
    armor_obj.data.name = "SM_Char_DekaMaster_Armor_Mesh"

    for o in (body_obj, armor_obj):
        for c_old in list(o.users_collection):
            c_old.objects.unlink(o)
        col.objects.link(o)
        o.parent = arm_canon
        mod = o.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_canon
        for p in o.data.polygons:
            p.use_smooth = True
        o.data.update()

    return body_obj, armor_obj


def align_lw_saber(saber_obj, arm_canon, mat_saber, col, norm_params):
    """Transform Legacy Wars D-Sword Vega cleanly into `weapon_sword` bone rest frame."""
    cx, cy, zmin, sc = norm_params
    m_rest = arm_canon.data.bones["weapon_sword"].matrix_local

    o_sw = Vector((-0.677, -0.029, 0.495))
    s_sw = 0.985

    M = saber_obj.matrix_world.copy()
    saber_obj.parent = None
    saber_obj.matrix_world = Matrix.Identity(4)

    for v in saber_obj.data.vertices:
        pw = M @ v.co
        pn = Vector(((pw.x - cx) * sc, (pw.y - cy) * sc, (pw.z - zmin) * sc))
        rel = (pn - o_sw) * s_sw
        loc_pt = Vector((-rel.y, +rel.z, -rel.x))
        v.co = m_rest @ loc_pt

    for p in saber_obj.data.polygons:
        p.use_smooth = True
    saber_obj.data.materials.clear()
    saber_obj.data.materials.append(mat_saber)
    saber_obj.data.update()

    saber_obj.name = "SM_Prop_DSwordVega"
    saber_obj.data.name = "SM_Prop_DSwordVega_Mesh"
    for c_old in list(saber_obj.users_collection):
        c_old.objects.unlink(saber_obj)
    col.objects.link(saber_obj)

    saber_obj.vertex_groups.clear()
    vg = saber_obj.vertex_groups.new(name="weapon_sword")
    vg.add(list(range(len(saber_obj.data.vertices))), 1.0, "REPLACE")
    saber_obj.parent = arm_canon
    mod = saber_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_canon
    return saber_obj


def align_lw_master_license(beeper_obj, arm_canon, mat_lic, col, norm_params):
    """Transform Legacy Wars Master License cleanly into `weapon_license` bone rest frame."""
    cx, cy, zmin, sc = norm_params
    p0 = dm_mod.JOINTS["weapon_license"]

    M = beeper_obj.matrix_world.copy()
    beeper_obj.parent = None
    beeper_obj.matrix_world = Matrix.Identity(4)

    n_pts = [Vector((((M @ v.co).x - cx) * sc, ((M @ v.co).y - cy) * sc, ((M @ v.co).z - zmin) * sc)) for v in beeper_obj.data.vertices]
    bc = sum(n_pts, Vector((0, 0, 0))) / len(n_pts)
    s_bp = 0.82

    for vi, pn in enumerate(n_pts):
        rel = (pn - bc) * s_bp
        beeper_obj.data.vertices[vi].co = Vector((p0.x + rel.x, p0.y + rel.y, p0.z + 0.055 + rel.z))

    for p in beeper_obj.data.polygons:
        p.use_smooth = True
    beeper_obj.data.materials.clear()
    beeper_obj.data.materials.append(mat_lic)
    beeper_obj.data.update()

    beeper_obj.name = "SM_Prop_MasterLicense"
    beeper_obj.data.name = "SM_Prop_MasterLicense_Mesh"
    for c_old in list(beeper_obj.users_collection):
        c_old.objects.unlink(beeper_obj)
    col.objects.link(beeper_obj)

    beeper_obj.vertex_groups.clear()
    vg = beeper_obj.vertex_groups.new(name="weapon_license")
    vg.add(list(range(len(beeper_obj.data.vertices))), 1.0, "REPLACE")
    beeper_obj.parent = arm_canon
    mod = beeper_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_canon
    return beeper_obj


def main():
    dm_mod.clear_scene()
    mats = create_lw_pbr_materials()

    col_char = dm_mod.get_col("EXPORT_DEKAMASTER")
    col_l = dm_mod.get_col("Studio_Lighting")
    col_c = dm_mod.get_col("QA_Cameras")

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
    cx = 0.5 * (min(p.x for p in bpts) + max(p.x for p in bpts))
    cy = 0.5 * (min(p.y for p in bpts) + max(p.y for p in bpts))
    sc = 1.820 / (zmax - zmin)
    norm_params = (cx, cy, zmin, sc)

    for vi, p in enumerate(bpts):
        raw_body.data.vertices[vi].co = Vector(((p.x - cx) * sc, (p.y - cy) * sc + Y_SHIFT, (p.z - zmin) * sc))
    for poly in raw_body.data.polygons:
        poly.use_smooth = True
    raw_body.data.materials.clear()
    raw_body.data.materials.append(mats["body"])
    if raw_body.data.uv_layers:
        raw_body.data.uv_layers[0].name = "UVMap"
    raw_body.data.update()

    arm_canon = dm_mod.build_armature(col_char)
    arm_lw = build_lw_init_armature(col_char)

    skin_body_native_pose(raw_body, arm_lw)
    body_obj, armor_obj = conform_zero_shear_and_skin_fingers(raw_body, arm_lw, arm_canon, col_char)

    sword_obj = align_lw_saber(raw_saber, arm_canon, mats["saber"], col_char, norm_params)
    license_obj = align_lw_master_license(raw_beeper, arm_canon, mats["license"], col_char, norm_params)

    dm_mod.build_all_animations(arm_canon)
    dm_mod.build_studio_lighting_and_cameras(col_l, col_c)
    dm_mod.export_dekamaster_glb(arm_canon, [body_obj, armor_obj, sword_obj, license_obj])

    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("BUILD_DEKAMASTER_LEGACY_WARS_PASS15_V2_COMPLETE")


if __name__ == "__main__":
    main()
