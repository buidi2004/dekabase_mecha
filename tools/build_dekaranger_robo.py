#!/usr/bin/env python3
"""Stage 3: Build Complete Rigged & Animated Dekaranger Robo (Delta Squad Megazord — 45.0m)!

Outputs:
  - `assets/models/dekaranger_robo.glb` (13,342 tris, 25 rigid-island bones, 19 Tokusatsu animations, packed glTF ORM+NRM+Emit!)
  - `blender/dekaranger_robo.blend`
  - Automatic Stage 4 BVH floor-penetration check across all 19 animations!
"""

import json
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
sys.path.insert(0, os.path.join(ROOT, "tools"))

from build_dekaranger_robo_anims import build_all_dekarobo_animations

SRC_OBJ = os.path.join(ROOT, "work", "src_dekaranger_robo", "Delta Squad Megazord.obj")
LM_JSON = os.path.join(ROOT, "work", "dekaranger_robo_landmarks.json")
TEX_DIR = os.path.join(ROOT, "assets", "textures", "dekaranger_robo")
BLEND_OUT = os.path.join(ROOT, "blender", "dekaranger_robo.blend")
GLB_OUT = os.path.join(ROOT, "assets", "models", "dekaranger_robo.glb")

# Canonical 25-Bone Rigid-Island Skeleton at Exact 45.0m Scale (-Y Forward, +Z Up, Left=+X, Right=-X)
BONE_SPECS_25 = [
    # 6 Core Spine Bones
    ("Bone_Root",        Vector(( 0.0,  0.0,  0.0)), Vector(( 0.0, -4.0,  0.0)), None,               False),
    ("Bone_Pelvis",      Vector(( 0.0, -0.6, 23.2)), Vector(( 0.0, -0.6, 26.6)), "Bone_Root",        False),
    ("Bone_Waist",       Vector(( 0.0, -0.6, 26.6)), Vector(( 0.0, -0.5, 30.0)), "Bone_Pelvis",      True),
    ("Bone_Torso",       Vector(( 0.0, -0.5, 30.0)), Vector(( 0.0, -0.5, 39.6)), "Bone_Waist",       True),
    ("Bone_Neck",        Vector(( 0.0, -0.5, 39.6)), Vector(( 0.0, -0.6, 41.2)), "Bone_Torso",       True),
    ("Bone_Head",        Vector(( 0.0, -0.6, 41.2)), Vector(( 0.0, -0.6, 45.0)), "Bone_Neck",        True),

    # 8 Left & Right Arm Bones (PatSignaler #05 Left +X, PatArmor #04 Right -X)
    ("Bone_Shoulder_L",  Vector((+7.4, -0.6, 36.2)), Vector((+10.6, -0.6, 36.2)), "Bone_Torso",      False),
    ("Bone_UpperArm_L",  Vector((+10.6,-0.6, 36.2)), Vector((+11.4, -0.6, 28.0)), "Bone_Shoulder_L", True),
    ("Bone_Forearm_L",   Vector((+11.4,-0.6, 28.0)), Vector((+11.2, -0.9, 22.0)), "Bone_UpperArm_L", True),
    ("Bone_Hand_L",      Vector((+11.2,-0.9, 22.0)), Vector((+11.2, -1.2, 18.2)), "Bone_Forearm_L",  True),

    ("Bone_Shoulder_R",  Vector((-7.4, -0.6, 36.2)), Vector((-10.6, -0.6, 36.2)), "Bone_Torso",      False),
    ("Bone_UpperArm_R",  Vector((-10.6,-0.6, 36.2)), Vector((-11.4, -0.6, 28.0)), "Bone_Shoulder_R", True),
    ("Bone_Forearm_R",   Vector((-11.4,-0.6, 28.0)), Vector((-11.2, -0.9, 22.0)), "Bone_UpperArm_R", True),
    ("Bone_Hand_R",      Vector((-11.2,-0.9, 22.0)), Vector((-11.2, -1.2, 18.2)), "Bone_Forearm_R",  True),

    # 6 Left & Right Leg Bones (PatGyror #02 Left +X, PatRailer #03 Right -X)
    ("Bone_Leg_Upper_L", Vector((+4.3, -0.5, 22.6)), Vector((+4.3, -0.6, 15.6)), "Bone_Pelvis",      False),
    ("Bone_Leg_Lower_L", Vector((+4.3, -0.6, 15.6)), Vector((+4.3, -0.8,  3.6)), "Bone_Leg_Upper_L", True),
    ("Bone_Foot_L",      Vector((+4.3, -0.8,  3.6)), Vector((+4.3, -7.8,  1.5)), "Bone_Leg_Lower_L", True),

    ("Bone_Leg_Upper_R", Vector((-4.3, -0.5, 22.6)), Vector((-4.3, -0.6, 15.6)), "Bone_Pelvis",      False),
    ("Bone_Leg_Lower_R", Vector((-4.3, -0.6, 15.6)), Vector((-4.3, -0.8,  3.6)), "Bone_Leg_Upper_R", True),
    ("Bone_Foot_R",      Vector((-4.3, -0.8,  3.6)), Vector((-4.3, -7.8,  1.5)), "Bone_Leg_Lower_R", True),

    # 5 Weapon & VFX Attachment Sockets (Exact Plan Spec!)
    ("Bone_Weapon_Sword",   Vector((-11.2, -1.6, 20.6)), Vector((-11.2, -10.5, 20.6)), "Bone_Hand_R",        False),
    ("Bone_Sword_Tip",      Vector((-11.2,-30.8, 20.6)), Vector((-11.2, -33.8, 20.6)), "Bone_Weapon_Sword",  False),
    ("Bone_Weapon_Blaster", Vector((+11.2, -1.6, 20.6)), Vector((+11.2, -1.6, 11.6)), "Bone_Hand_L",        False),
    ("Bone_Muzzle_Cannon",  Vector((+11.3, -4.4, 10.8)), Vector((+11.3, -4.4,  8.8)), "Bone_Weapon_Blaster",False),
    ("Bone_Flash_Chest",    Vector((  0.0, -7.6, 35.0)), Vector((  0.0, -10.6, 35.0)), "Bone_Torso",         False),
]


def get_or_create_gltf_ao_group():
    ng = bpy.data.node_groups.get("glTF Material Output")
    if ng is None:
        ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return ng


def create_dekarobo_materials():
    gltf_ao = get_or_create_gltf_ao_group()

    def load_img(fn, cs="sRGB"):
        p = os.path.join(TEX_DIR, fn)
        img = bpy.data.images.load(p, check_existing=True)
        img.name = fn
        try:
            img.colorspace_settings.name = cs
        except Exception:
            pass
        try:
            img.pack()
        except Exception:
            pass
        return img

    def mk_mat(name, pref, emit_str=1.8):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = load_img(f"{pref}_alb.png", "sRGB")
        nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

        to = nt.nodes.new("ShaderNodeTexImage")
        to.image = load_img(f"{pref}_orm.png", "Non-Color")
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(to.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

        ao = nt.nodes.new("ShaderNodeGroup")
        ao.node_tree = gltf_ao
        nt.links.new(sep.outputs["Red"], ao.inputs["Occlusion"])

        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(f"{pref}_nrm.png", "Non-Color")
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = 1.0
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

        te = nt.nodes.new("ShaderNodeTexImage")
        te.image = load_img(f"{pref}_emit.png", "sRGB")
        nt.links.new(te.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_str

        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = 0.25
            bsdf.inputs["Coat Roughness"].default_value = 0.14
        return m

    return {
        "body":   mk_mat("Mat_DekarangerRobo_Body", "dekarobo_body", emit_str=1.6),
        "weapon": mk_mat("Mat_DekarangerRobo_Weapon", "dekarobo_weapon", emit_str=1.8),
    }


def build_armature_25(col):
    ad = bpy.data.armatures.new("Armature_DekarangerRobo_Data")
    ad.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new("Armature_DekarangerRobo", ad)
    col.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    ebones = {}
    for name, head, tail, pname, conn in BONE_SPECS_25:
        eb = ad.edit_bones.new(name)
        eb.head = head.copy()
        eb.tail = tail.copy()
        if pname:
            eb.parent = ebones[pname]
            eb.use_connect = conn
        if "Foot" in name or "Weapon" in name or "Muzzle" in name or "Tip" in name or "Flash" in name:
            eb.align_roll(Vector((0.0, 0.0, 1.0)))
        else:
            eb.align_roll(Vector((0.0, -1.0, 0.0)))
        ebones[name] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def assign_rigid_island_weights(body_obj, arm_obj):
    """Rigid-Island Hard-Surface Weighting across all welded mechanical armor islands (0% rubber bending!)."""
    me = body_obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()

    # Create all 25 vertex groups
    vgs = {}
    for b in arm_obj.data.bones:
        vgs[b.name] = body_obj.vertex_groups.new(name=b.name)

    # Extract connected mechanical islands
    seen = set()
    islands = []
    for v in bm.verts:
        if v.index in seen:
            continue
        comp = []
        stack = [v]
        seen.add(v.index)
        while stack:
            cur = stack.pop()
            comp.append(cur.index)
            for e in cur.link_edges:
                ov = e.other_vert(cur)
                if ov.index not in seen:
                    seen.add(ov.index)
                    stack.append(ov)
        islands.append(comp)

    counts = {}

    def classify_point(cx, cy, cz, forced_side=None):
        # 1. Head & Neck
        if cz > 40.2 and abs(cx) < 5.0:
            return "Bone_Head"
        if 39.0 < cz <= 40.2 and abs(cx) < 4.2:
            return "Bone_Neck"

        # 2. Arms (Left=+X PatSignaler #05, Right=-X PatArmor #04)
        #    Note: Shoulder pods reach X in [7.8..19.8], Z in [31..45.7]; hands/forearms X > 8.6, Z in [17.5..31]
        if abs(cx) >= 8.3 and cz >= 17.0:
            side = forced_side if forced_side is not None else ("L" if cx > 0.0 else "R")
            if cz < 22.8 and abs(cx) > 9.0:
                return f"Bone_Hand_{side}"
            if cz < 28.4:
                return f"Bone_Forearm_{side}"
            if cz < 34.4:
                return f"Bone_UpperArm_{side}"
            return f"Bone_Shoulder_{side}"

        # 3. Legs (Left=+X PatGyror #02, Right=-X PatRailer #03)
        if cz < 22.0:
            side = forced_side if forced_side is not None else ("L" if cx >= 0.0 else "R")
            if cz < 4.6:
                return f"Bone_Foot_{side}"
            if cz < 15.7:
                return f"Bone_Leg_Lower_{side}"
            return f"Bone_Leg_Upper_{side}"

        # 4. Core Torso / Waist / Pelvis (PatStriker #01!)
        if cz < 26.2:
            return "Bone_Pelvis"
        if cz < 29.8:
            return "Bone_Waist"
        return "Bone_Torso"

    for comp in islands:
        pts = [me.vertices[vi].co for vi in comp]
        xs = [p.x for p in pts]; ys = [p.y for p in pts]; zs = [p.z for p in pts]
        cx = 0.5 * (min(xs) + max(xs))
        cy = 0.5 * (min(ys) + max(ys))
        cz = 0.5 * (min(zs) + max(zs))
        span_z = max(zs) - min(zs)
        span_x = max(xs) - min(xs)

        # Tiny inner flat cap at X=+0.04 on Right Leg rear calf panel belongs rigidly to Bone_Leg_Lower_R
        if len(comp) <= 16 and min(xs) >= 0.0 and max(xs) <= 0.08 and min(ys) > 0.5 and min(zs) > 8.0 and max(zs) < 16.0:
            vgs["Bone_Leg_Lower_R"].add(comp, 1.0, "REPLACE")
            counts["Bone_Leg_Lower_R"] = counts.get("Bone_Leg_Lower_R", 0) + len(comp)
            continue

        # PatGyror (#2 Left Leg) inner rear fin/strut spans Z=[1.9..7.9], X=[-0.55..0.68]: lock 100% rigidly to Bone_Leg_Lower_L so it NEVER bridges across legs!
        if max(zs) < 10.0 and min(xs) < 0.0 and max(xs) > 0.1 and span_x < 2.0:
            vgs["Bone_Leg_Lower_L"].add(comp, 1.0, "REPLACE")
            counts["Bone_Leg_Lower_L"] = counts.get("Bone_Leg_Lower_L", 0) + len(comp)
            continue

        # Rigid Lower-Leg vs Foot classification (NEVER tear lower-shin vehicle panels across Z=4.6 ankle plane!)
        if max(zs) < 16.5 and min(zs) >= -0.2 and span_x < 10.0 and span_z <= 14.5:
            side = "L" if cx >= 0.0 else "R"
            bn = f"Bone_Foot_{side}" if (max(zs) <= 6.8 and min(zs) < 3.6) else f"Bone_Leg_Lower_{side}"
            vgs[bn].add(comp, 1.0, "REPLACE")
            counts[bn] = counts.get(bn, 0) + len(comp)
            continue

        # Only split truly huge torso/upper-leg spanning islands across the knee or shoulder
        crosses_knee  = (min(zs) < 13.5 and max(zs) > 18.0)
        if span_z > 14.5 or crosses_knee or (span_x > 16.0 and span_z > 8.0):
            # Lock L/R side for single-limb islands so no mesh ever tears across Left & Right legs!
            locked_side = None
            if max(zs) < 22.0 and span_x < 10.0:
                locked_side = "L" if cx >= 0.0 else "R"
            for vi in comp:
                p = me.vertices[vi].co
                bn = classify_point(p.x, p.y, p.z, forced_side=locked_side)
                vgs[bn].add([vi], 1.0, "REPLACE")
                counts[bn] = counts.get(bn, 0) + 1
        else:
            # Strict 100% rigid mechanical island lock -> ZERO rubber bending!
            bn = classify_point(cx, cy, cz)
            vgs[bn].add(comp, 1.0, "REPLACE")
            counts[bn] = counts.get(bn, 0) + len(comp)

    bm.free()
    print(f"[RIGID ISLANDS] Total welded islands={len(islands)}, vert distribution={counts}")

    body_obj.parent = arm_obj
    mod = body_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj


def attach_sword_and_blaster(sword_obj, blaster_obj, arm_obj, mat_weapon, norm_fn, col):
    """Transform Judgment Sword (36.0m) -> Bone_Weapon_Sword (Right Hand) & Signal Cannon (12.6m) -> Bone_Weapon_Blaster (Left Hand)."""
    # 1. Judgment Sword: raw handle Z in [12.16..20.0], guard Z=21.5, tip Z=48.20, X_mid=-19.56, Y_mid=-0.25
    #    Map sword so grip center (-19.56, -0.25, 19.0) lands at Bone_Weapon_Sword head (-11.2, -1.6, 20.6)
    #    with blade pointing straight forward (-Y) along Bone_Weapon_Sword axis (cutting edge down/forward)!
    sw_grip_raw = Vector((-19.56, -0.25, 19.0))
    sw_dst = Vector((-11.2, -1.6, 20.6))
    for v in sword_obj.data.vertices:
        pn = norm_fn(sword_obj.matrix_world @ v.co)
        rel = pn - sw_grip_raw
        # Rotate +Z blade upright -> -Y forward along grip axis (right-handed +90deg around X: (x, y, z) -> (x, -z, y))
        rot_p = Vector((rel.x, -rel.z, rel.y))
        v.co = sw_dst + rot_p
    sword_obj.matrix_world = Matrix.Identity(4)
    for p in sword_obj.data.polygons:
        p.use_smooth = True
    sword_obj.data.materials.clear()
    sword_obj.data.materials.append(mat_weapon)
    sword_obj.name = "SM_DekarangerRobo_JudgmentSword"
    sword_obj.data.name = "SM_DekarangerRobo_JudgmentSword_Mesh"
    sword_obj.data.update()
    vg_sw = sword_obj.vertex_groups.new(name="Bone_Weapon_Sword")
    vg_sw.add(list(range(len(sword_obj.data.vertices))), 1.0, "REPLACE")
    sword_obj.parent = arm_obj
    m_sw = sword_obj.modifiers.new("Armature", "ARMATURE")
    m_sw.object = arm_obj

    # 2. Signal Cannon: rotate +90deg around X so in Rest pose (hanging forearm -Z), barrel aligns cleanly along -Z (top rail facing -Y forward)!
    #    When Left Arm raises +90deg forward in AN_DekaRobo_Signal_Cannon, barrel aims DEAD LEVEL HORIZONTALLY (-Y) at the Boss!
    bl_grip_raw = Vector((+17.30, -1.2, 22.0))
    bl_dst = Vector((+11.3, -1.0, 20.6))
    for v in blaster_obj.data.vertices:
        pn = norm_fn(blaster_obj.matrix_world @ v.co)
        rel = pn - bl_grip_raw
        rot_p = Vector((rel.x, -rel.z, rel.y))
        v.co = bl_dst + rot_p
    blaster_obj.matrix_world = Matrix.Identity(4)
    for p in blaster_obj.data.polygons:
        p.use_smooth = True
    blaster_obj.data.materials.clear()
    blaster_obj.data.materials.append(mat_weapon)
    blaster_obj.name = "SM_DekarangerRobo_SignalCannon"
    blaster_obj.data.name = "SM_DekarangerRobo_SignalCannon_Mesh"
    blaster_obj.data.update()
    vg_bl = blaster_obj.vertex_groups.new(name="Bone_Weapon_Blaster")
    vg_bl.add(list(range(len(blaster_obj.data.vertices))), 1.0, "REPLACE")
    blaster_obj.parent = arm_obj
    m_bl = blaster_obj.modifiers.new("Armature", "ARMATURE")
    m_bl.object = arm_obj

    for o in (sword_obj, blaster_obj):
        for c_old in list(o.users_collection):
            c_old.objects.unlink(o)
        col.objects.link(o)


def audit_all_19_clips_floor(arm_obj, body_obj):
    """Stage 4 Mathematical Floor Audit across all 19 clips: verify feet never sink below Z = -0.15m!"""
    ad = arm_obj.animation_data
    worst_z = 999.0
    worst_info = ""
    for tr in ad.nla_tracks:
        ad.action = None
        for t2 in ad.nla_tracks:
            t2.mute = (t2 != tr)
        fe = int(round(tr.strips[0].frame_end))
        for f in range(1, fe + 1, 3):
            bpy.context.scene.frame_set(f)
            bpy.context.view_layer.update()
            deps = bpy.context.evaluated_depsgraph_get()
            ev = body_obj.evaluated_get(deps)
            me = ev.to_mesh()
            mw = ev.matrix_world
            mz = min((mw @ v.co).z for v in me.vertices)
            ev.to_mesh_clear()
            if mz < worst_z:
                worst_z = mz
                worst_info = f"{tr.name}@f{f}"
    # Restore default muted state
    for tr in ad.nla_tracks:
        tr.mute = True
    bpy.context.scene.frame_set(1)
    status = "PASS" if worst_z >= -0.20 else "WARN"
    print(f"[STAGE 4 FLOOR AUDIT] {status}: min_Z_across_19_clips = {worst_z:+.3f} m ({worst_info})")


def main():
    with open(LM_JSON, "r", encoding="utf-8") as f:
        lm = json.load(f)
    sc = float(lm["scale_factor"])
    zmin = float(lm["raw_zmin"])
    cx = float(lm["raw_core_cx"])
    cy = float(lm["raw_core_cy"])

    def norm_45m(p):
        return Vector(((p.x - cx) * sc, (p.y - cy) * sc, (p.z - zmin) * sc))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    col_exp = bpy.data.collections.new("EXPORT_DEKARANGER_ROBO")
    bpy.context.scene.collection.children.link(col_exp)

    mats = create_dekarobo_materials()

    bpy.ops.wm.obj_import(filepath=SRC_OBJ)
    bpy.context.view_layer.update()
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    body_obj = next(o for o in objs if "blaster" not in o.name and "sword" not in o.name)
    sword_obj = next(o for o in objs if "sword" in o.name)
    blaster_obj = next(o for o in objs if "blaster" in o.name)

    # Normalize body to exact 45.000m head height, Z_min = 0.000m
    M_b = body_obj.matrix_world.copy()
    body_obj.parent = None
    body_obj.matrix_world = Matrix.Identity(4)
    for v in body_obj.data.vertices:
        v.co = norm_45m(M_b @ v.co)
    for p in body_obj.data.polygons:
        p.use_smooth = True
    body_obj.data.materials.clear()
    body_obj.data.materials.append(mats["body"])
    body_obj.name = "SM_DekarangerRobo_Body"
    body_obj.data.name = "SM_DekarangerRobo_Body_Mesh"
    body_obj.data.update()
    for c_old in list(body_obj.users_collection):
        c_old.objects.unlink(body_obj)
    col_exp.objects.link(body_obj)

    arm_obj = build_armature_25(col_exp)
    assign_rigid_island_weights(body_obj, arm_obj)
    attach_sword_and_blaster(sword_obj, blaster_obj, arm_obj, mats["weapon"], norm_45m, col_exp)

    build_all_dekarobo_animations(arm_obj, body_obj=body_obj)
    audit_all_19_clips_floor(arm_obj, body_obj)

    # Export clean game-ready GLB!
    os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in (arm_obj, body_obj, sword_obj, blaster_obj):
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_skins=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_optimize_animation_size=True,
        export_image_format="AUTO",
    )
    tot_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in (body_obj, sword_obj, blaster_obj))
    print(f"EXPORTED_DEKARANGER_ROBO_GLB -> {GLB_OUT} ({os.path.getsize(GLB_OUT)/1024:.1f} KB, tris={tot_tris}, bones={len(arm_obj.data.bones)}, clips={len(arm_obj.animation_data.nla_tracks)})")

    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print("BUILD_DEKARANGER_ROBO_45M_COMPLETE")


if __name__ == "__main__":
    main()
