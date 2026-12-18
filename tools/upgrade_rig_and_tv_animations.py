#!/usr/bin/env python3
"""Production Rigging & Tokusatsu TV Animation Suite for DekaBase Robo (`Armature_DekaBase`) — Pass 2 (True RHR).

Upgrades `Armature_DekaBase` inside `blender/dekabase_master.blend` with ZERO Rest-Pose mesh drift (`0.0000 m`):
  - True Blender Right-Hand-Rule (robot facing -Y, +Z up, +X robot's left):
      * World -X pitch = LOOK UP / LEAN BACK / RAISE ARM FORWARD / SWING LEG FORWARD / FLEX ELBOW FORWARD
      * World +X pitch = LOOK DOWN / LEAN FORWARD / SWING ARM BACK / SWING LEG BACK / BEND KNEE BACK
      * World -Y roll  = ABDUCT LEFT LIMB OUTWARD (+X) / SHRUG LEFT SHOULDER UP
      * World +Y roll  = ABDUCT RIGHT LIMB OUTWARD (-X) / SHRUG RIGHT SHOULDER UP
      * World +Z yaw   = TURN LEFT (CCW from top) / OPEN LEFT CHEST HATCH OUTWARD (+88° Z)
      * World -Z yaw   = TURN RIGHT (CW from top) / OPEN RIGHT CHEST HATCH OUTWARD (-88° Z)
  - Pass-2 Fixes:
      1. Fixed all X-pitch & Y-abduction signs across ALL 8 `AN_DekaBase_*` clips + `LIMIT_ROTATION` X-bounds!
      2. Clamped `Bone_Foot_L/R` ankle flexion to ±5° so heavy boot soles never tear out of the rigid outer shin skirt!
      3. Telescoped `Bone_Volcanic_Core` cleanly forward (`w_loc=(0, -3.4, 0)`) during `VOLC_DOORS_OPEN` & `VOLC_FIRE_RECOIL`
         so the spinning plasma turbine protrudes prominently from the open chest while arms sweep wide-back (0 BVH clip!).
      4. Added automated kinematic direction assertions verifying Look Up/Down/Left/Right, Punch Forward, Finger Missile
         Forward, Walk Natural Knee Bend, and Volcanic Buster Wide-Clear Arms before saving!

Usage:
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/upgrade_rig_and_tv_animations.py
"""

import math
import os
import bpy
from mathutils import Euler, Matrix, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")


def world_delta_to_bone_local_euler(bone_rest_mat3: Matrix, world_xyz_deg: tuple[float, float, float]) -> Euler:
    """Convert true Blender Right-Hand-Rule world-space XYZ Euler delta `(pitch_x, roll_y, yaw_z)` into bone-local XYZ."""
    rx, ry, rz = (math.radians(a) for a in world_xyz_deg)
    m_world = Euler((rx, ry, rz), "XYZ").to_matrix()
    m_local = bone_rest_mat3.inverted() @ m_world @ bone_rest_mat3
    return m_local.to_euler("XYZ")


def world_delta_to_bone_local_loc(bone_rest_mat3: Matrix, world_loc: tuple[float, float, float]) -> Vector:
    return bone_rest_mat3.inverted() @ Vector(world_loc)


def upgrade_armature_preserve_world(arm_obj):
    if arm_obj.animation_data:
        arm_obj.animation_data.action = None
        for trk in arm_obj.animation_data.nla_tracks:
            trk.mute = True
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    saved_mesh_state = []
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.parent == arm_obj and obj.parent_type == "BONE":
            bname = obj.parent_bone
            if bname == "Bone_Leg_Lower_L" and obj.name.startswith("Foot_"):
                bname = "Bone_Foot_L"
            elif bname == "Bone_Leg_Lower_R" and obj.name.startswith("Foot_"):
                bname = "Bone_Foot_R"
            saved_mesh_state.append((obj, bname, obj.matrix_world.copy()))
            obj.parent = None
            obj.matrix_world = saved_mesh_state[-1][2]

    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_obj.data.edit_bones

    def upsert_bone(name, head, tail, parent_name=None, roll=0.0):
        b = eb.get(name) or eb.new(name)
        b.use_connect = False
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = roll
        b.parent = eb[parent_name] if parent_name else None
        return b

    # Core spine chain: Root -> Pelvis -> Waist -> Torso_Upper -> Neck -> Robo_Head
    upsert_bone("Bone_Root",         (0.0,  0.00,  0.00), (0.0,  0.00,  5.00), None)
    upsert_bone("Bone_Pelvis",       (0.0,  0.00, 45.00), (0.0,  0.00, 50.60), "Bone_Root")
    upsert_bone("Bone_Waist",        (0.0,  1.70, 50.60), (0.0,  1.70, 53.60), "Bone_Pelvis")
    upsert_bone("Bone_Torso_Upper",  (0.0,  1.70, 53.60), (0.0,  1.70, 77.60), "Bone_Waist")
    upsert_bone("Bone_Neck",         (0.0,  2.55, 77.60), (0.0,  2.55, 78.80), "Bone_Torso_Upper")
    upsert_bone("Bone_Robo_Head",    (0.0,  2.55, 78.80), (0.0,  2.55, 89.66), "Bone_Neck")
    upsert_bone("Bone_Anubian_Crest",(0.0, 14.00, 66.00), (0.0, 18.00, 82.00), "Bone_Torso_Upper")

    # Chest Volcanic Core (aligned 1:1 to open firing port Z=67.50m!) + Retractable 4-Quad Gold Bay + Door Hinges (`Y=-14.40m`)
    upsert_bone("Bone_Volcanic_Core", (0.0, -13.60, 67.50), (0.0, -16.10, 67.50), "Bone_Torso_Upper")
    upsert_bone("Bone_Chest_MidGold", (0.0, -16.20, 67.50), (0.0, -17.50, 67.50), "Bone_Torso_Upper")
    upsert_bone("Bone_Chest_Hatch_L", ( 12.72, -14.40, 67.20), ( 12.72, -14.40, 71.20), "Bone_Torso_Upper")
    upsert_bone("Bone_Chest_Hatch_R", (-12.72, -14.40, 67.20), (-12.72, -14.40, 71.20), "Bone_Torso_Upper")

    for tag, sx in (("L", 1.0), ("R", -1.0)):
        upsert_bone(f"Bone_Shoulder_{tag}", (sx * 13.70,  1.20, 74.10), (sx * 18.25,  1.20, 74.10), "Bone_Torso_Upper")
        upsert_bone(f"Bone_UpperArm_{tag}", (sx * 18.25,  0.20, 69.00), (sx * 19.40, -0.55, 60.80), f"Bone_Shoulder_{tag}")
        upsert_bone(f"Bone_Forearm_{tag}",  (sx * 19.40, -0.55, 60.80), (sx * 24.40, -13.40, 49.60), f"Bone_UpperArm_{tag}")
        upsert_bone(f"Bone_Hand_{tag}",     (sx * 24.40, -13.40, 49.60),(sx * 27.00, -20.80, 43.20), f"Bone_Forearm_{tag}")

    for tag, sx in (("L", 1.0), ("R", -1.0)):
        upsert_bone(f"Bone_Leg_Upper_{tag}",  (sx *  7.50,  2.20, 45.00), (sx * 11.40,  3.20, 39.80), "Bone_Pelvis")
        upsert_bone(f"Bone_Leg_Lower_{tag}",  (sx * 11.40,  3.20, 39.80), (sx * 17.40,  2.00, 10.60), f"Bone_Leg_Upper_{tag}")
        upsert_bone(f"Bone_Foot_{tag}",       (sx * 17.40,  2.00, 10.60), (sx * 17.40, -8.00, 10.60), f"Bone_Leg_Lower_{tag}")
        upsert_bone(f"Bone_Knee_Cannon_{tag}",(sx * 12.60,-12.00, 36.20), (sx * 12.60,-17.00, 36.20), f"Bone_Leg_Lower_{tag}")

    # 6 -> 8 Zero-Geometry Live Weapon Muzzle Socket Bones (auto-measuring shoulder ruby beacon lenses!)
    sh_muzzle_l = ( 18.60, -7.20, 75.80)
    sh_muzzle_r = (-18.60, -7.20, 75.80)
    for tag, sx in (("L", 1.0), ("R", -1.0)):
        b_cand = [
            (o, mw) for o, bn, mw in saved_mesh_state
            if bn == f"Bone_Shoulder_{tag}" and any(k in o.name.lower() for k in ("beacon", "siren", "ruby", "lens"))
        ]
        if b_cand:
            pts = [mw @ Vector(c) for o, mw in b_cand for c in o.bound_box]
            cx = sum(p.x for p in pts) / len(pts)
            cy = min(p.y for p in pts) - 0.35
            cz = sum(p.z for p in pts) / len(pts)
            if tag == "L":
                sh_muzzle_l = (round(cx, 3), round(cy, 3), round(cz, 3))
            else:
                sh_muzzle_r = (round(cx, 3), round(cy, 3), round(cz, 3))

    upsert_bone("Bone_Muzzle_Volcanic",   (  0.00, -14.95, 67.50), (  0.00, -17.95, 67.50), "Bone_Volcanic_Core")
    upsert_bone("Bone_Muzzle_EyeLaser",   (  0.00,  -4.40, 82.60), (  0.00,  -7.40, 82.60), "Bone_Robo_Head")
    upsert_bone("Bone_Muzzle_Knee_L",     ( 13.25, -14.55, 33.51), ( 13.25, -17.55, 33.51), "Bone_Knee_Cannon_L")
    upsert_bone("Bone_Muzzle_Knee_R",     (-13.25, -14.55, 33.51), (-13.25, -17.55, 33.51), "Bone_Knee_Cannon_R")
    upsert_bone("Bone_Muzzle_Hand_L",     ( 26.80, -21.20, 46.20), ( 26.80, -24.20, 46.20), "Bone_Hand_L")
    upsert_bone("Bone_Muzzle_Hand_R",     (-26.80, -21.20, 46.20), (-26.80, -24.20, 46.20), "Bone_Hand_R")
    upsert_bone("Bone_Muzzle_Shoulder_L", sh_muzzle_l, (sh_muzzle_l[0], sh_muzzle_l[1] - 3.0, sh_muzzle_l[2]), "Bone_Shoulder_L")
    upsert_bone("Bone_Muzzle_Shoulder_R", sh_muzzle_r, (sh_muzzle_r[0], sh_muzzle_r[1] - 3.0, sh_muzzle_r[2]), "Bone_Shoulder_R")
    upsert_bone("Bone_Muzzle_CatchRope",  (-24.20, -14.80, 50.40), (-24.20, -17.80, 50.40), "Bone_Forearm_R")

    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()

    max_drift = 0.0
    for obj, bname, orig_mw in saved_mesh_state:
        bone = arm_obj.data.bones[bname]
        tail_mat = arm_obj.matrix_world @ bone.matrix_local @ Matrix.Translation((0.0, bone.length, 0.0))
        obj.parent = arm_obj
        obj.parent_type = "BONE"
        obj.parent_bone = bname
        obj.matrix_parent_inverse = tail_mat.inverted()
        obj.matrix_basis = orig_mw
    bpy.context.view_layer.update()

    for obj, bname, orig_mw in saved_mesh_state:
        drift = (obj.matrix_world.translation - orig_mw.translation).length
        max_drift = max(max_drift, drift)
    print(f"[Rig Upgrade Pass 2] Re-parented {len(saved_mesh_state)} meshes across {len(arm_obj.data.bones)} bones | max_drift={max_drift:.6f}m")
    assert max_drift < 1e-4, f"Mesh drift detected: {max_drift}m!"

    # Mechanical LIMIT_ROTATION constraints (True RHR: -X = Look UP / Lean Back, +X = Look DOWN / Lean Forward!)
    bpy.ops.object.mode_set(mode="POSE")
    limits_local_deg = {
        "Bone_Waist":         ((-22, 26), (-24, 24), (-10, 10)),
        "Bone_Neck":          ((-15, 14), (-18, 18), (-8, 8)),
        "Bone_Robo_Head":     ((-24, 18), (-42, 42), (-10, 10)),
        "Bone_Chest_Hatch_L": ((0, 0),    (0, 114),  (0, 0)),
        "Bone_Chest_Hatch_R": ((0, 0),    (-114, 0), (0, 0)),
    }
    for bname, (lx, ly, lz) in limits_local_deg.items():
        pb = arm_obj.pose.bones[bname]
        for c in list(pb.constraints):
            pb.constraints.remove(c)
        con = pb.constraints.new("LIMIT_ROTATION")
        con.owner_space = "LOCAL"
        con.use_transform_limit = True
        con.use_limit_x = True; con.min_x, con.max_x = math.radians(lx[0]), math.radians(lx[1])
        con.use_limit_y = True; con.min_y, con.max_y = math.radians(ly[0]), math.radians(ly[1])
        con.use_limit_z = True; con.min_z, con.max_z = math.radians(lz[0]), math.radians(lz[1])
    bpy.ops.object.mode_set(mode="OBJECT")


def build_all_animations(arm_obj):
    bpy.context.scene.render.fps = 30
    bpy.context.scene.render.fps_base = 1.0
    rest_m3 = {b.name: b.matrix_local.to_3x3() for b in arm_obj.data.bones}

    if arm_obj.animation_data:
        arm_obj.animation_data_clear()
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    arm_obj.animation_data_create()

    anim_bones = [b.name for b in arm_obj.data.bones if not b.name.startswith("Bone_Muzzle_")]

    # Collect all visible Robo meshes for exact analytical ground-seating (Z_min == 0.000m, zero float/floor-sink!)
    col_robo = bpy.data.collections.get("02_DekaBase_Robo")
    def _gather_meshes(col):
        res = [o for o in col.objects if o.type == "MESH" and not o.hide_viewport]
        for ch in col.children:
            res.extend(_gather_meshes(ch))
        return res
    robo_meshes = _gather_meshes(col_robo) if col_robo else []

    def measure_current_min_z() -> float:
        bpy.context.view_layer.update()
        mz = 1e9
        for o in robo_meshes:
            mw = o.matrix_world
            for c in o.bound_box:
                z = (mw @ Vector(c)).z
                if z < mz:
                    mz = z
        return mz if mz < 1e8 else 0.0

    def measure_bones_min_z(bone_set: set[str]) -> float:
        bpy.context.view_layer.update()
        mz = 1e9
        for o in robo_meshes:
            if o.parent == arm_obj and o.parent_bone in bone_set:
                mw = o.matrix_world
                for c in o.bound_box:
                    z = (mw @ Vector(c)).z
                    if z < mz:
                        mz = z
        return mz if mz < 1e8 else 0.0

    def measure_bones_max_z(bone_set: set[str]) -> float:
        bpy.context.view_layer.update()
        mx = -1e9
        for o in robo_meshes:
            if o.parent == arm_obj and o.parent_bone in bone_set:
                mw = o.matrix_world
                for c in o.bound_box:
                    z = (mw @ Vector(c)).z
                    if z > mx:
                        mx = z
        return mx if mx > -1e8 else 0.0

    def apply_pose_preview(world_pose_map: dict):
        arm_obj.animation_data.action = None
        for bname in anim_bones:
            pb = arm_obj.pose.bones[bname]
            pb.rotation_mode = "XYZ"
            w_loc, w_rot_deg = world_pose_map.get(bname, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
            pb.location = world_delta_to_bone_local_loc(rest_m3[bname], w_loc)
            pb.rotation_euler = world_delta_to_bone_local_euler(rest_m3[bname], w_rot_deg)

    def auto_ground_pose(world_pose_map: dict, target_min_z: float = 0.0) -> dict:
        """Exact analytical ground seating: shifts Bone_Pelvis world Z so lowest mesh vertex sits flush at target_min_z."""
        pm = dict(world_pose_map)
        apply_pose_preview(pm)
        mz = measure_current_min_z()
        dz = target_min_z - mz
        p_loc, p_rot = pm.get("Bone_Pelvis", ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
        pm["Bone_Pelvis"] = ((p_loc[0], p_loc[1], round(p_loc[2] + dz, 4)), p_rot)
        return pm

    def key_world_pose(frame: int, world_pose_map: dict):
        for bname in anim_bones:
            pb = arm_obj.pose.bones[bname]
            pb.rotation_mode = "XYZ"
            w_loc, w_rot_deg = world_pose_map.get(bname, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
            pb.location = world_delta_to_bone_local_loc(rest_m3[bname], w_loc)
            pb.rotation_euler = world_delta_to_bone_local_euler(rest_m3[bname], w_rot_deg)
            pb.keyframe_insert(data_path="location", frame=frame)
            pb.keyframe_insert(data_path="rotation_euler", frame=frame)

    def finalize_action_bezier(act, is_loop: bool = False):
        for fc in act.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
                kp.handle_left_type = "AUTO_CLAMPED"
                kp.handle_right_type = "AUTO_CLAMPED"
            if is_loop:
                fc.update()

    # =========================================================================
    # TRUE RIGHT-HAND-RULE KEY POSES (Robot faces -Y, +Z Up, +X Left):
    #   -X = Look UP / Lean BACK / Arm FORWARD / Leg FORWARD / Elbow FLEX FORWARD
    #   +X = Look DOWN / Lean FWD / Arm BACK   / Leg BACK    / Knee BEND BACK
    #   -Y = Left Limb OUTWARD (+X) / Left Shoulder UP
    #   +Y = Right Limb OUTWARD (-X) / Right Shoulder UP
    #   +Z = Turn LEFT (CCW) / Left Chest Hatch Open (+88°)
    #   -Z = Turn RIGHT (CW) / Right Chest Hatch Open (-88°)
    # =========================================================================
    P_ROBO = {}

    P_VOLCANIC_OPEN_ONLY = {
        "Bone_Chest_Hatch_L": ((0, 0, 0),    (0.0, 0.0,  102.0)),
        "Bone_Chest_Hatch_R": ((0, 0, 0),    (0.0, 0.0, -102.0)),
        "Bone_Chest_MidGold": ((0,  3.20, -4.60), (0.0, 0.0, 0.0)),
        "Bone_Volcanic_Core": ((0, -3.70, 0),(0.0, 90.0,  0.0)),
    }
    P_BASE = {
        "Bone_Pelvis":        ((0, 0, -18.0), (0, 0, 0)),
        "Bone_Torso_Upper":   ((0, 0, -5.0),  (0, 0, 0)),
        "Bone_Robo_Head":     ((0, 0, -10.0), (0, 0, 0)),
        "Bone_Anubian_Crest": ((0, -2.0, 4.0),(14.0, 0, 0)),
        "Bone_Shoulder_L":    ((-4.0, 0, -6.0),(0, 0, 0)),
        "Bone_Shoulder_R":    (( 4.0, 0, -6.0),(0, 0, 0)),
        "Bone_UpperArm_L":    ((0, 0, 8.0),   (0,  15.0, 0)),
        "Bone_UpperArm_R":    ((0, 0, 8.0),   (0, -15.0, 0)),
        "Bone_Leg_Upper_L":   ((-3.0, 0, 12.0),(0,  15.0, 0)),
        "Bone_Leg_Upper_R":   (( 3.0, 0, 12.0),(0, -15.0, 0)),
    }
    P_CRAWLER = {
        "Bone_Pelvis":        ((0, 12.0, -26.0), (0, 0, 0)),
        "Bone_Torso_Upper":   ((0, -14.0, -4.0), (-90.0, 0, 0)),
        "Bone_Anubian_Crest": ((0, 0, 4.0),      (76.0, 0, 0)),
        "Bone_Robo_Head":     ((0, 0, -9.0),     (0, 0, 0)),
        "Bone_Shoulder_L":    ((-3.5, 0, -5.0),  (0, 0, 0)),
        "Bone_Shoulder_R":    (( 3.5, 0, -5.0),  (0, 0, 0)),
        "Bone_Leg_Upper_L":   ((-3.0, 16.0, 8.0),(90.0,  15.0, 0)),
        "Bone_Leg_Upper_R":   (( 3.0, 16.0, 8.0),(90.0, -15.0, 0)),
    }

    # 2) AN_DekaBase_Idle_Scan (90f seamless loop: alive hydraulic breathing + head scan L/R + slight look up/down + subtle waist sway, 0mm foot drift!)
    IDLE_0 = auto_ground_pose({
        "Bone_Pelvis":     ((0, 0,  0.0), ( 0.0,  0.0,  0.0)),
        "Bone_Waist":      ((0, 0,  0.0), (-0.5,  0.0,  0.0)),
        "Bone_Neck":       ((0, 0,  0.0), (-1.0,  0.0,  0.0)),
        "Bone_Robo_Head":  ((0, 0,  0.0), (-1.5,  0.0,  0.0)),
        "Bone_UpperArm_L": ((0, 0,  0.0), (-2.0, -3.5,  0.0)),
        "Bone_UpperArm_R": ((0, 0,  0.0), (-2.0,  3.5,  0.0)),
    })
    IDLE_SCAN_L = auto_ground_pose({
        "Bone_Pelvis":     ((0, 0,  0.0), ( 0.0,  0.0,  0.0)),
        "Bone_Waist":      ((0, 0,  0.25),(-1.5, -0.8,  5.5)),
        "Bone_Neck":       ((0, 0,  0.0), (-2.5,  0.0,  6.0)),
        "Bone_Robo_Head":  ((0, 0,  0.0), (-4.5,  0.0, 18.0)),
        "Bone_Shoulder_L": ((0, 0,  0.30),( 0.0, -2.0,  0.0)),
        "Bone_Shoulder_R": ((0, 0,  0.30),( 0.0,  2.0,  0.0)),
        "Bone_UpperArm_L": ((0, 0,  0.0), (-4.0, -4.5,  0.0)),
        "Bone_UpperArm_R": ((0, 0,  0.0), (-1.0,  4.0,  0.0)),
    })
    IDLE_CENTER_DN = auto_ground_pose({
        "Bone_Pelvis":     ((0, 0,  0.0), ( 0.0,  0.0,  0.0)),
        "Bone_Waist":      ((0, 0, -0.20),( 1.5,  0.0,  0.0)),
        "Bone_Neck":       ((0, 0,  0.0), ( 2.5,  0.0,  0.0)),
        "Bone_Robo_Head":  ((0, 0,  0.0), ( 5.0,  0.0,  0.0)),
        "Bone_UpperArm_L": ((0, 0,  0.0), ( 0.0, -3.5,  0.0)),
        "Bone_UpperArm_R": ((0, 0,  0.0), ( 0.0,  3.5,  0.0)),
    })
    IDLE_SCAN_R = auto_ground_pose({
        "Bone_Pelvis":     ((0, 0,  0.0), ( 0.0,  0.0,  0.0)),
        "Bone_Waist":      ((0, 0,  0.25),(-1.5,  0.8, -5.5)),
        "Bone_Neck":       ((0, 0,  0.0), (-2.5,  0.0, -6.0)),
        "Bone_Robo_Head":  ((0, 0,  0.0), (-4.5,  0.0,-18.0)),
        "Bone_Shoulder_L": ((0, 0,  0.30),( 0.0, -2.0,  0.0)),
        "Bone_Shoulder_R": ((0, 0,  0.30),( 0.0,  2.0,  0.0)),
        "Bone_UpperArm_L": ((0, 0,  0.0), (-1.0, -4.0,  0.0)),
        "Bone_UpperArm_R": ((0, 0,  0.0), (-4.0,  4.5,  0.0)),
    })

    # 3) AN_DekaBase_Look_Sweep (96f explicit ROM showcase: Head L +34° -> R -34° -> Look UP -16° -> Look DOWN +12° + Waist ±17°)
    LOOK_LEFT = auto_ground_pose({
        "Bone_Waist":      ((0, 0, 0.0), (-1.0, -1.2,  17.0)),
        "Bone_Neck":       ((0, 0, 0.0), (-1.5,  0.0,  10.0)),
        "Bone_Robo_Head":  ((0, 0, 0.0), (-2.5,  0.0,  34.0)),
        "Bone_UpperArm_L": ((0, 0, 0.0), (-6.0, -6.0,   0.0)),
        "Bone_UpperArm_R": ((0, 0, 0.0), ( 4.0,  6.0,   0.0)),
    })
    LOOK_RIGHT = auto_ground_pose({
        "Bone_Waist":      ((0, 0, 0.0), (-1.0,  1.2, -17.0)),
        "Bone_Neck":       ((0, 0, 0.0), (-1.5,  0.0, -10.0)),
        "Bone_Robo_Head":  ((0, 0, 0.0), (-2.5,  0.0, -34.0)),
        "Bone_UpperArm_L": ((0, 0, 0.0), ( 4.0, -6.0,   0.0)),
        "Bone_UpperArm_R": ((0, 0, 0.0), (-6.0,  6.0,   0.0)),
    })
    LOOK_UP = auto_ground_pose({
        "Bone_Waist":      ((0, 0, 0.0), (-6.5,  0.0,   0.0)), # True RHR: -X leans torso slightly back / gazes UP!
        "Bone_Neck":       ((0, -0.6, 1.4), (-7.5,  0.0, 0.0)),
        "Bone_Robo_Head":  ((0, 0, 0.0), (-15.0, 0.0,   0.0)), # Head tilts clearly UP (+29° total!)
        "Bone_Shoulder_L": ((0, 0, 0.3), ( 0.0, -3.5,   0.0)),
        "Bone_Shoulder_R": ((0, 0, 0.3), ( 0.0,  3.5,   0.0)),
        "Bone_UpperArm_L": ((0, 0, 0.0), ( 2.0, -5.0,   0.0)),
        "Bone_UpperArm_R": ((0, 0, 0.0), ( 2.0,  5.0,   0.0)),
    })
    LOOK_DOWN = auto_ground_pose({
        "Bone_Waist":      ((0, 0, 0.0), ( 5.5,  0.0,   0.0)), # True RHR: +X pitches torso slightly forward / gazes DOWN!
        "Bone_Neck":       ((0, 0, 0.0), ( 5.5,  0.0,   0.0)),
        "Bone_Robo_Head":  ((0, 0, 0.0), (11.0,  0.0,   0.0)), # Head tilts clearly DOWN (-22° total!)
        "Bone_UpperArm_L": ((0, 0, 0.0), (-5.0, -5.0,   0.0)),
        "Bone_UpperArm_R": ((0, 0, 0.0), (-5.0,  5.0,   0.0)),
    })

    # 4) AN_DekaBase_Walk (48f heavy 88.5m Tokusatsu stomp: True RHR natural knee bend +X, forward thigh -X, tight ±5° ankle!)
    WALK_L_CONTACT = {
        "Bone_Pelvis":     (( 0.8, 0.0, -1.0), ( 2.0, -1.5,  4.0)),
        "Bone_Waist":      (( 0.0, 0.0,  0.0), ( 2.0,  1.0, -7.5)), # opposite waist counter-twist!
        "Bone_Robo_Head":  (( 0.0, 0.0,  0.0), (-2.0,  0.0,  3.5)), # eyes locked level forward!
        "Bone_Leg_Upper_L":(( 0.0, 0.0,  0.0), (-21.0, 0.0,  0.0)), # -X swings Left thigh cleanly FORWARD!
        "Bone_Leg_Lower_L":(( 0.0, 0.0,  0.0), ( 18.0, 0.0,  0.0)), # +X bends Left knee naturally BACKWARD!
        "Bone_Foot_L":     (( 0.0, 0.0,  0.0), (  4.0, 0.0,  0.0)), # clamped ≤5° -> zero shin/sole gap!
        "Bone_Leg_Upper_R":(( 0.0, 0.0,  0.0), ( 11.0, 0.0,  0.0)), # +X swings Right thigh BACK push-off!
        "Bone_Leg_Lower_R":(( 0.0, 0.0,  0.0), (  6.0, 0.0,  0.0)), # +X subtle backward knee flex!
        "Bone_Foot_R":     (( 0.0, 0.0,  0.0), ( -5.0, 0.0,  0.0)), # clamped ≤5° -> zero sole tear!
        "Bone_UpperArm_L": (( 0.0, 0.0,  0.0), ( 12.0,-2.0,  0.0)), # +X swings Left arm BACK (opposite L leg!)
        "Bone_Forearm_L":  (( 0.0, 0.0,  0.0), ( -8.0, 0.0,  0.0)), # -X natural forward elbow bend!
        "Bone_UpperArm_R": (( 0.0, 0.0,  0.0), (-14.0, 2.0,  0.0)), # -X swings Right arm FORWARD!
        "Bone_Forearm_R":  (( 0.0, 0.0,  0.0), (-14.0, 0.0,  0.0)), # -X natural forward elbow flex!
    }
    WALK_L_PASS = {
        "Bone_Pelvis":     (( 1.3, 0.0,  0.7), ( 1.0, -2.0,  0.0)),
        "Bone_Waist":      (( 0.0, 0.0,  0.0), ( 1.0,  1.5,  0.0)),
        "Bone_Robo_Head":  (( 0.0, 0.0,  0.0), (-1.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L":(( 0.0, 0.0,  0.0), ( -2.0, 0.0,  0.0)), # L planted heavy weight
        "Bone_Leg_Lower_L":(( 0.0, 0.0,  0.0), (  4.0, 0.0,  0.0)),
        "Bone_Foot_L":     (( 0.0, 0.0,  0.0), ( -2.0, 0.0,  0.0)),
        "Bone_Leg_Upper_R":(( 0.0, 0.0,  0.0), (-14.0, 0.0,  0.0)), # R knee lifts forward passing through!
        "Bone_Leg_Lower_R":(( 0.0, 0.0,  0.0), ( 22.0, 0.0,  0.0)), # natural backward knee flex!
        "Bone_Foot_R":     (( 0.0, 0.0,  0.0), ( -4.0, 0.0,  0.0)),
        "Bone_UpperArm_L": (( 0.0, 0.0,  0.0), (  0.0,-2.0,  0.0)),
        "Bone_UpperArm_R": (( 0.0, 0.0,  0.0), ( -2.0, 2.0,  0.0)),
    }
    WALK_R_CONTACT = {
        "Bone_Pelvis":     ((-0.8, 0.0, -1.0), ( 2.0,  1.5, -4.0)),
        "Bone_Waist":      (( 0.0, 0.0,  0.0), ( 2.0, -1.0,  7.5)),
        "Bone_Robo_Head":  (( 0.0, 0.0,  0.0), (-2.0,  0.0, -3.5)),
        "Bone_Leg_Upper_R":(( 0.0, 0.0,  0.0), (-21.0, 0.0,  0.0)),
        "Bone_Leg_Lower_R":(( 0.0, 0.0,  0.0), ( 18.0, 0.0,  0.0)),
        "Bone_Foot_R":     (( 0.0, 0.0,  0.0), (  4.0, 0.0,  0.0)),
        "Bone_Leg_Upper_L":(( 0.0, 0.0,  0.0), ( 11.0, 0.0,  0.0)),
        "Bone_Leg_Lower_L":(( 0.0, 0.0,  0.0), (  6.0, 0.0,  0.0)),
        "Bone_Foot_L":     (( 0.0, 0.0,  0.0), ( -5.0, 0.0,  0.0)),
        "Bone_UpperArm_R": (( 0.0, 0.0,  0.0), ( 12.0, 2.0,  0.0)),
        "Bone_Forearm_R":  (( 0.0, 0.0,  0.0), ( -8.0, 0.0,  0.0)),
        "Bone_UpperArm_L": (( 0.0, 0.0,  0.0), (-14.0,-2.0,  0.0)),
        "Bone_Forearm_L":  (( 0.0, 0.0,  0.0), (-14.0, 0.0,  0.0)),
    }
    WALK_R_PASS = {
        "Bone_Pelvis":     ((-1.3, 0.0,  0.7), ( 1.0,  2.0,  0.0)),
        "Bone_Waist":      (( 0.0, 0.0,  0.0), ( 1.0, -1.5,  0.0)),
        "Bone_Robo_Head":  (( 0.0, 0.0,  0.0), (-1.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R":(( 0.0, 0.0,  0.0), ( -2.0, 0.0,  0.0)),
        "Bone_Leg_Lower_R":(( 0.0, 0.0,  0.0), (  4.0, 0.0,  0.0)),
        "Bone_Foot_R":     (( 0.0, 0.0,  0.0), ( -2.0, 0.0,  0.0)),
        "Bone_Leg_Upper_L":(( 0.0, 0.0,  0.0), (-14.0, 0.0,  0.0)),
        "Bone_Leg_Lower_L":(( 0.0, 0.0,  0.0), ( 22.0, 0.0,  0.0)),
        "Bone_Foot_L":     (( 0.0, 0.0,  0.0), ( -4.0, 0.0,  0.0)),
        "Bone_UpperArm_L": (( 0.0, 0.0,  0.0), ( -2.0,-2.0,  0.0)),
        "Bone_UpperArm_R": (( 0.0, 0.0,  0.0), (  0.0, 2.0,  0.0)),
    }

    # 5) AN_DekaBase_MegaPunch (36f — Zero-Sum Flat-Foot BOTH legs, zero floor sink, zero sole tilt!)
    PUNCH_WINDUP = auto_ground_pose({
        "Bone_Pelvis":     ((0, 0.0,  0.0), ( 0.0,  0.0, -8.0)),
        "Bone_Waist":      ((0, 0.0,  0.0), (-4.0,  0.0,-16.0)),
        "Bone_Robo_Head":  ((0, 0.0,  0.0), ( 2.0,  0.0, 22.0)),
        "Bone_Shoulder_R": ((0, 0.0,  0.0), ( 0.0,  2.0,-10.0)),
        "Bone_UpperArm_R": ((0, 0.0,  0.0), ( 26.0, 16.0, 0.0)),
        "Bone_Forearm_R":  ((0, 0.0,  0.0), (-34.0, 0.0,  0.0)),
        "Bone_UpperArm_L": ((0, 0.0,  0.0), (-34.0,-12.0, 0.0)),
        "Bone_Forearm_L":  ((0, 0.0,  0.0), (-20.0, 0.0,  0.0)),
        "Bone_Leg_Upper_L":((0, 0.0,  0.0), (-12.0, -2.0, 0.0)), # Zero-Sum X & Y: 0 -12 +14 -2 = 0°, Y: -2+2=0°!
        "Bone_Leg_Lower_L":((0, 0.0,  0.0), ( 14.0,  0.0, 0.0)),
        "Bone_Foot_L":     ((0, 0.0,  0.0), ( -2.0,  2.0, 0.0)),
        "Bone_Leg_Upper_R":((0, 0.0,  0.0), (-12.0,  2.0, 0.0)),
        "Bone_Leg_Lower_R":((0, 0.0,  0.0), ( 14.0,  0.0, 0.0)),
        "Bone_Foot_R":     ((0, 0.0,  0.0), ( -2.0, -2.0, 0.0)),
    })
    PUNCH_IMPACT = auto_ground_pose({
        "Bone_Pelvis":     ((0, -1.8, 0.0), ( 4.0,  0.0,  8.0)),
        "Bone_Waist":      ((0,  0.0, 0.0), ( 6.0,  0.0, 20.0)),
        "Bone_Robo_Head":  ((0,  0.0, 0.0), (-5.0,  0.0,-26.0)),
        "Bone_Shoulder_R": ((0,  0.0, 0.0), ( 0.0,  2.0, 10.0)),
        "Bone_UpperArm_R": ((0,  0.0, 0.0), (-44.0, 10.0, 4.0)),
        "Bone_Forearm_R":  ((0,  0.0, 0.0), (  6.0,  0.0, 0.0)),
        "Bone_UpperArm_L": ((0,  0.0, 0.0), ( 20.0,-18.0, 0.0)),
        "Bone_Forearm_L":  ((0,  0.0, 0.0), (-18.0,  0.0, 0.0)),
        "Bone_Leg_Upper_L":((0,  0.0, 0.0), (-20.0, -2.0, 0.0)), # Zero-Sum X & Y L: +4 -20 +18 -2 = 0°, Y: -2+2=0°!
        "Bone_Leg_Lower_L":((0,  0.0, 0.0), ( 18.0,  0.0, 0.0)),
        "Bone_Foot_L":     ((0,  0.0, 0.0), ( -2.0,  2.0, 0.0)),
        "Bone_Leg_Upper_R":((0,  0.0, 0.0), ( -8.0,  2.0, 0.0)), # Zero-Sum X & Y R: +4 -8 +6 -2 = 0°, Y: +2-2=0°!
        "Bone_Leg_Lower_R":((0,  0.0, 0.0), (  6.0,  0.0, 0.0)),
        "Bone_Foot_R":     ((0,  0.0, 0.0), ( -2.0, -2.0, 0.0)),
    })

    # 6) AN_DekaBase_FingerMissile (40f — Zero-Sum Flat-Foot, auto-grounded Z=0.000m!)
    FINGER_AIM = auto_ground_pose({
        "Bone_Pelvis":     ((0, 0.5,  0.0), ( 0.0,  0.0,  0.0)),
        "Bone_Waist":      ((0, 0.0,  0.0), (-3.0,  0.0,  0.0)),
        "Bone_Robo_Head":  ((0, 0.0,  0.0), ( 3.0,  0.0,  0.0)),
        "Bone_UpperArm_L": ((0, 0.0,  0.0), (-38.0,-10.0, -2.0)),
        "Bone_Forearm_L":  ((0, 0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Hand_L":     ((0, 0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_UpperArm_R": ((0, 0.0,  0.0), (-38.0, 10.0,  2.0)),
        "Bone_Forearm_R":  ((0, 0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Hand_R":     ((0, 0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L":((0, 0.0,  0.0), (-10.0, -2.0,  0.0)),
        "Bone_Leg_Lower_L":((0, 0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_L":     ((0, 0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R":((0, 0.0,  0.0), (-10.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R":((0, 0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_R":     ((0, 0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })
    FINGER_RECOIL = auto_ground_pose({
        "Bone_Pelvis":     ((0, 1.0,  0.0), (-2.0,  0.0,  0.0)),
        "Bone_Waist":      ((0, 0.0,  0.0), (-5.5,  0.0,  0.0)),
        "Bone_Robo_Head":  ((0, 0.0,  0.0), ( 5.0,  0.0,  0.0)),
        "Bone_UpperArm_L": ((0, 0.0,  0.0), (-44.0,-12.0, -2.0)),
        "Bone_Forearm_L":  ((0, 0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_UpperArm_R": ((0, 0.0,  0.0), (-44.0, 12.0,  2.0)),
        "Bone_Forearm_R":  ((0, 0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L":((0, 0.0,  0.0), (-12.0, -2.0,  0.0)), # Zero-Sum: -2 -12 +16 -2 = 0°, Y: -2+2=0°!
        "Bone_Leg_Lower_L":((0, 0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_L":     ((0, 0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R":((0, 0.0,  0.0), (-12.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R":((0, 0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_R":     ((0, 0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })

    # 7) AN_DekaBase_KneeLaser (42f — Canonical TV Knee Brace Beam, Zero-Sum X & Y Flat-Foot!)
    KNEE_BEAM_BRACE = auto_ground_pose({
        "Bone_Pelvis":       ((0, 0.0,  0.0), ( 2.0,  0.0,  0.0)),
        "Bone_Waist":        ((0, 0.0,  0.0), ( 5.0,  0.0,  0.0)),
        "Bone_Robo_Head":    ((0, 0.0,  0.0), (-6.5,  0.0,  0.0)),
        "Bone_Shoulder_L":   ((0, 0.0,  0.0), ( 0.0, -4.0, -6.0)),
        "Bone_Shoulder_R":   ((0, 0.0,  0.0), ( 0.0,  4.0,  6.0)),
        "Bone_UpperArm_L":   ((0, 0.0,  0.0), ( 18.0,-22.0, 0.0)),
        "Bone_UpperArm_R":   ((0, 0.0,  0.0), ( 18.0, 22.0, 0.0)),
        "Bone_Forearm_L":    ((0, 0.0,  0.0), (-18.0,  0.0, 0.0)),
        "Bone_Forearm_R":    ((0, 0.0,  0.0), (-18.0,  0.0, 0.0)),
        "Bone_Leg_Upper_L":  ((0, 0.0,  0.0), (-15.0, -2.5, 0.0)), # Zero-Sum X & Y: +2 -15 +16 -3 = 0°, Y: -2.5+2.5=0°!
        "Bone_Leg_Lower_L":  ((0, 0.0,  0.0), ( 16.0,  0.0, 0.0)),
        "Bone_Foot_L":       ((0, 0.0,  0.0), ( -3.0,  2.5, 0.0)),
        "Bone_Leg_Upper_R":  ((0, 0.0,  0.0), (-15.0,  2.5, 0.0)),
        "Bone_Leg_Lower_R":  ((0, 0.0,  0.0), ( 16.0,  0.0, 0.0)),
        "Bone_Foot_R":       ((0, 0.0,  0.0), ( -3.0, -2.5, 0.0)),
        "Bone_Knee_Cannon_L":((0, -0.8, 0.0), ( -3.0,  0.0, 0.0)),
        "Bone_Knee_Cannon_R":((0, -0.8, 0.0), ( -3.0,  0.0, 0.0)),
    })

    # 8) AN_DekaBase_Guard (24f — Heavy braced fortress Anubicium Guard, forearms cleanly forward clear of chest!)
    GUARD_HOLD = auto_ground_pose({
        "Bone_Pelvis":     ((0, 0.8,  0.0), ( 2.0,  0.0,  0.0)),
        "Bone_Waist":      ((0, 0.0,  0.0), ( 4.5,  0.0,  4.0)),
        "Bone_Robo_Head":  ((0, 0.0,  0.0), (-2.0,  0.0, -4.0)),
        "Bone_UpperArm_L": ((0, 0.0,  0.0), (-42.0, -6.0, -6.0)), # Cleanly forward & wide-clear in front of chest doors!
        "Bone_Forearm_L":  ((0, 0.0,  0.0), (-22.0,  0.0, -6.0)),
        "Bone_UpperArm_R": ((0, 0.0,  0.0), (-42.0,  6.0,  6.0)),
        "Bone_Forearm_R":  ((0, 0.0,  0.0), (-22.0,  0.0,  6.0)),
        "Bone_Leg_Upper_L":((0, 0.0,  0.0), (-14.0, -2.0,  0.0)), # Zero-Sum X & Y: +2 -14 +15 -3 = 0°, Y: -2+2=0°!
        "Bone_Leg_Lower_L":((0, 0.0,  0.0), ( 15.0,  0.0,  0.0)),
        "Bone_Foot_L":     ((0, 0.0,  0.0), ( -3.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R":((0, 0.0,  0.0), (-14.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R":((0, 0.0,  0.0), ( 15.0,  0.0,  0.0)),
        "Bone_Foot_R":     ((0, 0.0,  0.0), ( -3.0, -2.0,  0.0)),
    })

    # 9) AN_DekaBase_VolcanicBuster (72f — Zero-Sum X & Y Flat-Foot + auto-grounded Z=0.000m!)
    VOLC_BRACE = auto_ground_pose({
        "Bone_Pelvis":       ((0, 0.0,  0.0), (-2.0,  0.0,  0.0)),
        "Bone_Waist":        ((0, 0.0,  0.0), (-3.5,  0.0,  0.0)),
        "Bone_Robo_Head":    ((0, 0.0,  0.0), ( 3.5,  0.0,  0.0)),
        "Bone_Shoulder_L":   ((0, 0.0,  0.0), ( 0.0, -5.0, -8.0)),
        "Bone_Shoulder_R":   ((0, 0.0,  0.0), ( 0.0,  5.0,  8.0)),
        "Bone_UpperArm_L":   ((0, 0.0,  0.0), ( 18.0,-24.0, 0.0)),
        "Bone_UpperArm_R":   ((0, 0.0,  0.0), ( 18.0, 24.0, 0.0)),
        "Bone_Forearm_L":    ((0, 0.0,  0.0), (-22.0,  0.0, 0.0)),
        "Bone_Forearm_R":    ((0, 0.0,  0.0), (-22.0,  0.0, 0.0)),
        "Bone_Leg_Upper_L":  ((0, 0.0,  0.0), (-11.0, -2.5, 0.0)), # Zero-Sum X & Y: -2 -11 +16 -3 = 0°, Y: -2.5+2.5=0°!
        "Bone_Leg_Lower_L":  ((0, 0.0,  0.0), ( 16.0,  0.0, 0.0)),
        "Bone_Foot_L":       ((0, 0.0,  0.0), ( -3.0,  2.5, 0.0)),
        "Bone_Leg_Upper_R":  ((0, 0.0,  0.0), (-11.0,  2.5, 0.0)),
        "Bone_Leg_Lower_R":  ((0, 0.0,  0.0), ( 16.0,  0.0, 0.0)),
        "Bone_Foot_R":       ((0, 0.0,  0.0), ( -3.0, -2.5, 0.0)),
    })
    VOLC_DOORS_OPEN = auto_ground_pose({
        **VOLC_BRACE,
        "Bone_Chest_Hatch_L": ((0,  0.0, 0), (0.0,  0.0,  102.0)),
        "Bone_Chest_Hatch_R": ((0,  0.0, 0), (0.0,  0.0, -102.0)),
        "Bone_Chest_MidGold": ((0,  3.20, -4.60), (0.0, 0.0, 0.0)),
        "Bone_Volcanic_Core": ((0, -3.70, 0),(0.0, 90.0,   0.0)),
    })
    VOLC_FIRE_RECOIL = auto_ground_pose({
        **VOLC_DOORS_OPEN,
        "Bone_Pelvis":        ((0,  1.2,  0.0), (-3.0,  0.0,  0.0)),
        "Bone_Waist":         ((0,  0.0,  0.0), (-8.5,  0.0,  0.0)),
        "Bone_Robo_Head":     ((0,  0.0,  0.0), ( 8.5,  0.0,  0.0)),
        "Bone_UpperArm_L":    ((0,  0.0,  0.0), ( 26.0,-32.0, 0.0)),
        "Bone_UpperArm_R":    ((0,  0.0,  0.0), ( 26.0, 32.0, 0.0)),
        "Bone_Volcanic_Core": ((0, -3.85, 0.0), ( 0.0, 270.0, 0.0)),
        "Bone_Leg_Upper_L":   ((0,  0.0,  0.0), (-12.0, -2.5, 0.0)), # Zero-Sum X & Y: -3 -12 +18 -3 = 0°!
        "Bone_Leg_Lower_L":   ((0,  0.0,  0.0), ( 18.0,  0.0, 0.0)),
        "Bone_Foot_L":        ((0,  0.0,  0.0), ( -3.0,  2.5, 0.0)),
        "Bone_Leg_Upper_R":   ((0,  0.0,  0.0), (-12.0,  2.5, 0.0)),
        "Bone_Leg_Lower_R":   ((0,  0.0,  0.0), ( 18.0,  0.0, 0.0)),
        "Bone_Foot_R":        ((0,  0.0,  0.0), ( -3.0, -2.5, 0.0)),
    })

    # =========================================================================
    # 10) AN_DekaBase_Crouch_Inspect (54f — Heavy 12,600-ton Stoop / Khom người xuống quan sát, auto-grounded Z=0.000m!)
    # =========================================================================
    CROUCH_ANTICIP = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  0.0,  0.0), ( 2.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 4.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( 3.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-6.0, -1.5,  0.0)),
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 8.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), (-2.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-6.0,  1.5,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 8.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), (-2.0,  0.0,  0.0)),
    })
    CROUCH_DEEP = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  2.6,  0.0), (10.0,  0.0,  0.0)), # +10° hip hinge + +26° waist = +36° dramatic stoop!
        "Bone_Waist":       ((0.0,  0.0,  0.0), (26.0,  0.0,  0.0)), # +X deep forward torso stoop (khom người sâu chuẩn phim!)
        "Bone_Neck":        ((0.0,  0.0,  0.0), ( 8.0,  0.0,  0.0)), # +X neck tilts downward
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (10.0,  0.0,  0.0)), # +X head inspects street / team below!
        "Bone_Shoulder_L":  ((0.0,  0.0, -0.5), ( 0.0, -4.0,  6.0)),
        "Bone_Shoulder_R":  ((0.0,  0.0, -0.5), ( 0.0,  4.0, -6.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-26.0,-16.0, 0.0)), # Arms drop forward-outward clear of knees!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-14.0,  0.0, 0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-26.0, 16.0, 0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-14.0,  0.0, 0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-46.0, -2.5, 0.0)), # Zero-sum X & Y flat foot: +10 -46 +40 -4 = 0°, Y: -2.5+2.5=0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 40.0,  0.0, 0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -4.0,  2.5, 0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-46.0,  2.5, 0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 40.0,  0.0, 0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -4.0, -2.5, 0.0)),
    })

    # =========================================================================
    # 11) AN_DekaBase_LookUp_LeanBack (56f — Dramatic Skyward Look-Up + Upper-Body Lean-Back, Full Anubian Head Proudly Visible!)
    # =========================================================================
    LOOKUP_LEAN_PEAK = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, -2.0,  0.0), ( -4.0,  0.0, 0.0)), # Subtle hip lean back keeping feet flat!
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -9.0,  0.0, 0.0)), # -13° total lean back (dramatic chest open WITHOUT hiding helmet!)
        "Bone_Neck":        ((0.0, -1.6,  3.8), (-10.0,  0.0, 0.0)), # Hydraulic neck lift (+3.8m Z, -1.6m Y) puts entire snout/visor proud above collar!
        "Bone_Robo_Head":   ((0.0, -0.6,  0.8), (-22.0,  0.0, 0.0)), # Total -45° skyward gaze — full Anubian snout, gold eyes, ears & visor clearly visible!
        "Bone_Shoulder_L":  ((0.0,  0.6, -0.8), (  0.0, -4.0,-5.0)), # Shoulders relax back/down opening full sightline to head & ruby collar beacons!
        "Bone_Shoulder_R":  ((0.0,  0.6, -0.8), (  0.0,  4.0, 5.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 14.0,-18.0, 0.0)), # Arms flare back-wide for natural counterweight!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-14.0,  0.0, 0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 14.0, 18.0, 0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-14.0,  0.0, 0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-11.0, -2.0, 0.0)), # Zero-sum X & Y flat foot: -4 -11 +18 -3 = 0.0°, Y: -2 +2 = 0.0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 18.0,  0.0, 0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -3.0,  2.0, 0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-11.0,  2.0, 0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 18.0,  0.0, 0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -3.0, -2.0, 0.0)),
    })

    # =========================================================================
    # 12) AN_DekaBase_Hit_Stagger_Back (42f — Giant Monster Blast Recoil + Dual-Foot Flat Grounded Backward Skid!)
    # =========================================================================
    HIT_IMPACT = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  3.6,  0.0), ( -6.0,  0.0, -7.0)), # Smooth pelvis recoil (zero cantilevered waist wedge!)
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -9.0,  1.5, -8.0)), # -15° controlled blast jolt — waist stays tightly seated on pelvis!
        "Bone_Neck":        ((0.0, -1.2,  3.0), ( -7.0,  0.0, -4.0)), # Head/crest stays proudly visible above chest/shoulder during hit shock!
        "Bone_Robo_Head":   ((0.0, -0.3,  0.5), (-11.0,  0.0, -8.0)),
        "Bone_Shoulder_L":  ((0.0,  0.5, -0.4), (  0.0, -5.0, -8.0)),
        "Bone_Shoulder_R":  ((0.0,  0.5, -0.4), (  0.0,  5.0,  8.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 18.0,-28.0,  0.0)), # Arms flung wide in impact shock!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 22.0, 32.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-12.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-20.0, -2.0,  0.0)), # Asymmetric stagger L forward brace (-6 -20 +27 -1 = 0°, Y: -2+2=0°!)
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 27.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -1.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), ( -6.0,  2.0,  0.0)), # Asymmetric stagger R trailing brace (-6 -6 +13 -1 = 0°, Y: +2-2=0°!)
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 13.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -1.0, -2.0,  0.0)),
    })
    HIT_SKID_BRACE = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  7.2,  0.0), (  4.0,  0.0, -5.0)), # Smooth pelvis transition (-6° -> +4°) -> <2.5° sole tilt on EVERY frame!
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 18.0,  0.0, -6.0)),
        "Bone_Neck":        ((0.0,  0.0,  0.0), ( -6.0,  0.0,  4.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (-12.0,  0.0,  8.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-26.0,-24.0,  0.0)),
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-18.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-18.0, 24.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-26.0, -2.0,  0.0)), # Exact Zero-Sum X & Y L: +4 -26 +24 -2 = 0°, Y: -2+2=0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 24.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-12.0,  2.0,  0.0)), # Exact Zero-Sum X & Y R: +4 -12 +10 -2 = 0°, Y: +2-2=0°!
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 10.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })

    # =========================================================================
    # 13) AN_DekaBase_Knockdown_Back (96f — Overwhelming Monster Blow -> TRUE FLAT SUPINE (-94°) -> Grounded Rise Recovery!)
    # =========================================================================
    KD_STAGGER = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  4.2,  0.0), (-14.0,  0.0, -6.0)), # Knocked off balance backward!
        "Bone_Waist":       ((0.0,  0.0,  0.0), (-18.0,  0.0, -8.0)),
        "Bone_Neck":        ((0.0,  0.0,  0.0), (-10.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (-14.0,  0.0, -8.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( -8.0,-34.0,  0.0)),
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-14.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (  8.0, 36.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-12.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-10.0, -4.0,  0.0)),
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 25.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -1.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), ( -2.0,  4.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 17.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -1.0,  0.0,  0.0)),
    })
    KD_FALLING = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, 14.0,  0.0), (-54.0,  0.0, -3.0)), # Falling past tipping point!
        "Bone_Waist":       ((0.0,  0.0,  0.0), (-10.0,  0.0,  0.0)),
        "Bone_Neck":        ((0.0,  0.0,  0.0), (  6.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( 10.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 14.0,-44.0,  0.0)), # Arms splayed wide breaking fall!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), ( 10.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 14.0, 44.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), ( 10.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-18.0, -6.0,  0.0)),
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 24.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-14.0,  6.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 20.0,  0.0,  0.0)),
    }, target_min_z=0.15)
    KD_IMPACT_FLAT = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, 22.0,  0.0), (-84.8,  0.0,  0.0)), # TRUE FLAT SUPINE SLAM — BOTH backpack AND streamlined calves hit Z=0.00m!
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -1.0,  0.0,  0.0)),
        "Bone_Neck":        ((0.0,  0.0,  0.0), (  6.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( 10.0,  0.0, -8.0)),
        "Bone_Shoulder_L":  ((0.0,  0.0,  0.0), (  4.0, -6.0,  0.0)),
        "Bone_Shoulder_R":  ((0.0,  0.0,  0.0), (  4.0,  6.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 20.0,-58.0,  0.0)), # Arms splayed low & wide beside supine hull (ZERO skyward arms!)
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 20.0, 58.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), ( -1.0, -6.0,  0.0)), # Natural impact knee flex resting streamlined heels on asphalt!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), ( -1.0,  6.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)),
    }, target_min_z=0.0)
    KD_SETTLED = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, 23.0,  0.0), (-85.0,  0.0,  0.0)), # Settled DEAD FLAT on armored backpack + streamlined rear calf tread!
        "Bone_Waist":       ((0.0,  0.0,  0.0), (  0.0,  0.0,  0.0)),
        "Bone_Neck":        ((0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( 12.0,  0.0, 14.0)), # Head turning/groaning scanning threat!
        "Bone_Shoulder_L":  ((0.0,  0.0,  0.0), (  6.0, -6.0,  0.0)),
        "Bone_Shoulder_R":  ((0.0,  0.0,  0.0), (  6.0,  6.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 48.0,-72.0,  0.0)), # +Rx swings arm toward supine BACK (=DOWN to asphalt!) -> dead flat beside hull!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), ( 26.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 48.0, 72.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), ( 26.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (  0.0, -5.0,  0.0)),
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), (  7.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (  0.0,  5.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), (  7.0,  0.0,  0.0)),
    }, target_min_z=0.0)
    KD_SITUP = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, 17.0,  0.0), (-50.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 26.0,  0.0,  0.0)),
        "Bone_Neck":        ((0.0, -0.6,  1.2), ( 10.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 38.0,-30.0,  0.0)),
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 38.0, 30.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-20.0, -3.0,  0.0)),
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 44.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-20.0,  3.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 44.0,  0.0,  0.0)),
    }, target_min_z=0.0)
    KD_PUSHUP = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, 11.5,  0.0), (-26.0,  0.0, -8.0)), # Heavy Tokusatsu asymmetric one-arm brace + forward-heave recovery!
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 26.0,  0.0,  6.0)), # World 0° straining forward-up with proud unobstructed head!
        "Bone_Neck":        ((0.0, -1.0,  2.4), ( -4.0,  0.0,  2.0)), # Hydraulic neck lift keeps full Anubian chin/snout 100% clear!
        "Bone_Robo_Head":   ((0.0, -0.3,  0.4), (  2.0,  0.0,  2.0)),
        "Bone_Shoulder_L":  ((0.0,  0.4,  0.4), (  6.0, -6.0,  0.0)),
        "Bone_Shoulder_R":  ((0.0, -0.4, -0.4), (  0.0,  5.0,  6.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 38.0,-24.0,  0.0)), # Left arm braced firmly back-down pushing torso up!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-10.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-30.0, 12.0,  0.0)), # Right fist drives down onto raised right knee bracing heave!
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-24.0, -2.0,  0.0)), # Exact Zero-Sum X & Y BOTH legs: -26 -24 +50 +0 = 0°, diff=0.000m!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 50.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), (  0.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-24.0,  2.0,  0.0)), # Right knee forward-high under right brace fist! (-26 -24 +50 = 0°!)
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 50.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), (  0.0, -2.0,  0.0)),
    }, target_min_z=0.0)
    KD_RISE_BRACE = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  3.5,  0.0), (  2.0,  0.0,  0.0)), # Rising steadily upright onto planted soles!
        "Bone_Waist":       ((0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-14.0,-16.0,  0.0)),
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-14.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-14.0, 16.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-14.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-18.0, -4.0,  0.0)), # Zero-Sum: +2 -18 +19 -3 = 0.0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 19.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -3.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-18.0,  4.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 19.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -3.0,  0.0,  0.0)),
    }, target_min_z=0.0)

    # =========================================================================
    # 14–21) 8 MORE FILM-ACCURATE DEKARANGER TV ANIMATIONS (Ep. 14, 15, 24, 44, 49, 50!)
    # =========================================================================
    # 14) AN_DekaBase_Walk_Back (48f loop — Heavy Tactical Reverse Stomp for [S] key!)
    WBACK_L_PLANT = auto_ground_pose({
        "Bone_Pelvis":      (( 0.8, 0.0,  0.0), ( 3.0, -1.2, -3.5)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( 3.0,  1.0,  6.5)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), (-4.0,  0.0, -3.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), ( 10.0, 0.0,  0.0)), # L steps back (+X)
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), (  6.0, 0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -4.0, 0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), (-16.0, 0.0,  0.0)), # R front brace
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), ( 15.0, 0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -2.0, 0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), (-12.0,-4.0,  0.0)), # Guarding arms up
        "Bone_Forearm_L":   (( 0.0, 0.0,  0.0), (-16.0, 0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), (  8.0, 4.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0, 0.0,  0.0), (-12.0, 0.0,  0.0)),
    })
    WBACK_L_PASS = auto_ground_pose({
        "Bone_Pelvis":      (( 1.2, 0.0,  0.0), ( 2.0, -1.5,  0.0)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( 2.0,  1.2,  0.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), (-2.5,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), ( -3.0, 0.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), (  4.0, 0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -2.0, 0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), (-12.0, 0.0,  0.0)), # R lifts to step back!
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), ( 22.0, 0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -4.0, 0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), ( -6.0,-4.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0, 0.0,  0.0), (-14.0, 0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), ( -6.0, 4.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0, 0.0,  0.0), (-14.0, 0.0,  0.0)),
    })
    WBACK_R_PLANT = auto_ground_pose({
        "Bone_Pelvis":      ((-0.8, 0.0,  0.0), ( 3.0,  1.2,  3.5)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( 3.0, -1.0, -6.5)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), (-4.0,  0.0,  3.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), ( 10.0, 0.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), (  6.0, 0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -4.0, 0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), (-16.0, 0.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), ( 15.0, 0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -2.0, 0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), (-12.0, 4.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0, 0.0,  0.0), (-16.0, 0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), (  8.0,-4.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0, 0.0,  0.0), (-12.0, 0.0,  0.0)),
    })
    WBACK_R_PASS = auto_ground_pose({
        "Bone_Pelvis":      ((-1.2, 0.0,  0.0), ( 2.0,  1.5,  0.0)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( 2.0, -1.2,  0.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), (-2.5,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), ( -3.0, 0.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), (  4.0, 0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -2.0, 0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), (-12.0, 0.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), ( 22.0, 0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -4.0, 0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), ( -6.0,-4.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0, 0.0,  0.0), (-14.0, 0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), ( -6.0, 4.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0, 0.0,  0.0), (-14.0, 0.0,  0.0)),
    })

    # 15 & 16) AN_DekaBase_Turn_L / Turn_R (32f loops — Heavy In-Place Stomping Pivot Turns for [A]/[D]!)
    TURN_L_STEP = auto_ground_pose({
        "Bone_Pelvis":      (( 1.0, 0.0,  0.0), ( 1.5, -1.2,  7.0)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( 1.0,  0.0, 12.0)), # Waist leads LEFT (+Z)
        "Bone_Neck":        (( 0.0, 0.0,  0.0), ( 0.0,  0.0,  8.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), (-1.5,  0.0, 16.0)), # Head tracks into turn!
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), ( -6.0, -2.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -3.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), (-15.0,  2.0,  0.0)), # R lifts stomping around!
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), (  6.0, -8.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), (-12.0,  8.0,  0.0)),
    })
    TURN_L_PLANT = auto_ground_pose({
        "Bone_Pelvis":      ((-0.6, 0.0,  0.0), ( 2.0,  0.0,  3.0)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( 1.5,  0.0,  8.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), (-1.5,  0.0, 10.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), (-12.0, -3.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), (-12.0,  3.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), ( -4.0, -5.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), ( -4.0,  5.0,  0.0)),
    })
    TURN_R_STEP = auto_ground_pose({
        "Bone_Pelvis":      ((-1.0, 0.0,  0.0), ( 1.5,  1.2, -7.0)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( 1.0,  0.0,-12.0)),
        "Bone_Neck":        (( 0.0, 0.0,  0.0), ( 0.0,  0.0, -8.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), (-1.5,  0.0,-16.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), ( -6.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -3.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), (-15.0, -2.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), (  6.0,  8.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), (-12.0, -8.0,  0.0)),
    })
    TURN_R_PLANT = auto_ground_pose({
        "Bone_Pelvis":      (( 0.6, 0.0,  0.0), ( 2.0,  0.0, -3.0)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( 1.5,  0.0, -8.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), (-1.5,  0.0,-10.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), (-12.0, -3.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), (-12.0,  3.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), ( -4.0, -5.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), ( -4.0,  5.0,  0.0)),
    })

    # 17) AN_DekaBase_Double_Hammer (46f — Ep. 15/49 Twin-Fist Overhead Anubicium Smash!)
    HAMMER_HOIST = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  1.0,  0.0), ( -3.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -7.0,  0.0,  0.0)), # Controlled heroic hoist — head & visor clearly visible!
        "Bone_Neck":        ((0.0, -1.0,  2.4), (  4.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0, -0.3,  0.4), (  6.0,  0.0,  0.0)), # Locked straight on enemy!
        "Bone_Shoulder_L":  ((0.0,  0.0,  0.8), (  0.0, -6.0,  0.0)),
        "Bone_Shoulder_R":  ((0.0,  0.0,  0.8), (  0.0,  6.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-102.0,  6.0, 22.0)), # RHR Euler: when Rx<-90°, +Z swings L arm cleanly OUTWARD (+X) -> 0 BVH overlap!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), ( -10.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-102.0, -6.0,-22.0)), # RHR Euler: when Rx<-90°, -Z swings R arm cleanly OUTWARD (-X) -> 0 BVH overlap!
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), ( -10.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), ( -10.0, -2.0, 0.0)), # Zero-Sum X & Y: -3 -10 +15 -2 = 0.0°, Y: -2+2=0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), (  15.0,  0.0, 0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), (  -2.0,  2.0, 0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), ( -10.0,  2.0, 0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), (  15.0,  0.0, 0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), (  -2.0, -2.0, 0.0)),
    })
    HAMMER_SLAM = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, -1.8,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)), # World +30° explosive downward smash!
        "Bone_Neck":        ((0.0,  0.0,  0.0), ( -8.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (-14.0,  0.0,  0.0)),
        "Bone_Shoulder_L":  ((0.0,  0.0, -0.5), (  0.0,  4.0,  8.0)),
        "Bone_Shoulder_R":  ((0.0,  0.0, -0.5), (  0.0, -4.0, -8.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-26.0,-14.0,-10.0)), # Twin fists crash forward-down cleanly clear of knees!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-26.0, 14.0, 10.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-38.0, -2.5,  0.0)), # Zero-Sum X & Y: +8 -38 +33 -3 = 0.0°, Y: -2.5+2.5=0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 33.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -3.0,  2.5,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-38.0,  2.5,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 33.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -3.0, -2.5,  0.0)),
    })

    # 18) AN_DekaBase_Hero_Salute (68f — Ep. 14/44 Iconic S.P.D. Victory Fist-Thrust & Judgement Roll-Call Pose!)
    HERO_SALUTE_HOLD = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  0.0,  0.0), ( -2.0,  0.0,  6.0)), # Heroic angled 3/4 victory stance!
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -5.0,  0.0,  8.0)), # Chest proud & open!
        "Bone_Neck":        ((0.0,  0.0,  0.8), ( -2.0,  0.0, -4.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( -4.0,  0.0,-10.0)), # Confident straight-ahead gaze!
        "Bone_Shoulder_R":  ((0.0,  0.0,  0.8), (  0.0,  6.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-92.0, -8.0,-24.0)), # Triumphant right fist raised high outward-clear (-Z swings R outward -> 0 BVH overlap!)
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_Shoulder_L":  ((0.0,  0.0,  0.0), (  0.0, -3.0, -4.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 12.0,-16.0,  0.0)), # Left fist clenched proudly at hip!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-30.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-12.0, -2.0,  0.0)), # Zero-Sum X & Y flat soles: -2 -12 +16 -2 = 0°, Y: -2+2=0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-12.0,  2.0,  0.0)), # Zero-Sum X & Y flat soles: -2 -12 +16 -2 = 0°, Y: +2-2=0°!
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })
    HERO_SALUTE_NOD = auto_ground_pose({
        **HERO_SALUTE_HOLD,
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (  5.0,  0.0,-10.0)), # Subtle S.P.D. victory nod!
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-96.0, -8.0,-24.0)),
    })

    # 19) AN_DekaBase_Shoulder_Cannon (44f — Twin Ruby-Beacon Shoulder Plasma Barrage Lock-On Stance!)
    SHOULDER_AIM = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  0.6,  0.0), (  4.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)), # Leaning forward locking BOTH shoulder ruby beacons on target!
        "Bone_Neck":        ((0.0,  0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( -8.0,  0.0,  0.0)),
        "Bone_Shoulder_L":  ((0.0, -0.8,  0.5), (  4.0, -5.0,  6.0)), # Shoulders thrust cleanly forward aiming cannons!
        "Bone_Shoulder_R":  ((0.0, -0.8,  0.5), (  4.0,  5.0, -6.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 16.0,-22.0,  0.0)), # Arms swept back-wide clear of shoulder firing cones!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-20.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 16.0, 22.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-20.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-22.0, -2.5,  0.0)), # Zero-Sum X & Y: +4 -22 +20 -2 = 0.0°, Y: -2.5+2.5=0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 20.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.5,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-22.0,  2.5,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 20.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.5,  0.0)),
    })
    SHOULDER_RECOIL = auto_ground_pose({
        **SHOULDER_AIM,
        "Bone_Waist":       ((0.0,  0.0,  0.0), (  2.0,  0.0,  0.0)), # Twin cannon firing recoil kick!
        "Bone_Shoulder_L":  ((0.0,  0.6,  0.8), ( -4.0, -7.0, -4.0)),
        "Bone_Shoulder_R":  ((0.0,  0.6,  0.8), ( -4.0,  7.0,  4.0)),
    })

    # 20) AN_DekaBase_Landing_Heavy (46f — 12,600-ton Hydraulic Arrival / Transform-Complete Ground Impact!)
    LANDING_SQUAT = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  1.6,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 18.0,  0.0,  0.0)), # Heavy hydraulic impact compression!
        "Bone_Neck":        ((0.0,  0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (-12.0,  0.0,  0.0)), # Fierce upward glare from landing crouch!
        "Bone_Shoulder_L":  ((0.0,  0.0, -0.6), (  0.0, -6.0,  0.0)),
        "Bone_Shoulder_R":  ((0.0,  0.0, -0.6), (  0.0,  6.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-18.0,-26.0,  0.0)), # Arms braced wide-low stabilizing 12,600 tons!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-18.0, 26.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-44.0, -2.5,  0.0)), # Zero-Sum X & Y: +8 -44 +39 -3 = 0.0°, Y: -2.5+2.5=0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 39.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -3.0,  2.5,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-44.0,  2.5,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 39.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -3.0, -2.5,  0.0)),
    })
    LANDING_PROUD = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  0.0,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -4.0,  0.0,  0.0)), # Proud hydraulic chest rise!
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (  2.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (  8.0,-14.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (  8.0, 14.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), ( -8.0, -3.0,  0.0)),
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), ( -8.0,  3.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0,  0.0,  0.0)),
    })

    # 21) AN_DekaBase_Hit_Stagger_Side (40f — Directional Side/Flank Monster Blow Recoil, Dual-Foot Flat Grounded!)
    HIT_SIDE_IMPACT = auto_ground_pose({
        "Bone_Pelvis":      ((-3.2, 0.8,  0.0), (  2.0,  0.0,-10.0)), # Lateral jolt right (-X), roll 0° -> BOTH feet flat!
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( -6.0, 12.0,-18.0)), # Upper torso whips sideways from left flank blow!
        "Bone_Neck":        (( 0.0, 0.0,  0.4), ( -4.0,  6.0, -8.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), ( -6.0,  8.0,-18.0)),
        "Bone_Shoulder_L":  (( 0.0, 0.0,  0.8), (  0.0, -8.0,-12.0)),
        "Bone_Shoulder_R":  (( 0.0, 0.0, -0.4), (  0.0,  6.0,  8.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), (-18.0, -8.0, -8.0)), # Near arm guards struck left ribs with crisp light gap clear of chest bezel!
        "Bone_Forearm_L":   (( 0.0, 0.0,  0.0), (-22.0,  0.0, -4.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), ( 16.0, 34.0,  0.0)), # Far arm flings wide balancing lateral jolt!
        "Bone_Forearm_R":   (( 0.0, 0.0,  0.0), (-14.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), (-18.0, -2.0,  0.0)), # Zero-Sum X & Y: +2 -18 +18 -2 = 0.0°, Y: -2+2=0°!
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), ( 18.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), (-18.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), ( 18.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })

    # =========================================================================
    # 22–31) 10 MORE DEEP FILM-ACCURATE DEKARANGER ANIMATIONS (EXPANDING TO 35 CLIPS TOTAL!)
    # =========================================================================
    # 22) AN_DekaBase_Uppercut_Sky (44f — Ep. 14/24 Rising Skyward Anubicium Uppercut!)
    UPPERCUT_COIL = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  1.4,  0.0), (  6.0,  0.0,-10.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 14.0,  0.0,-16.0)),
        "Bone_Neck":        ((0.0,  0.0,  0.4), ( -6.0,  0.0, 10.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (-10.0,  0.0, 16.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 22.0, 18.0,  0.0)), # Right fist loaded low-back!
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-28.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-30.0,-14.0,  0.0)), # Left guard arm forward!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-22.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-26.0, -2.0,  0.0)), # Zero-Sum X & Y: +6 -26 +22 -2 = 0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-26.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })
    UPPERCUT_SKY = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, -1.6,  0.0), ( -3.0,  0.0, 10.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -8.0,  0.0, 18.0)), # Explosive skyward upper-body torque!
        "Bone_Neck":        ((0.0, -1.2,  2.4), ( -6.0,  0.0, -8.0)),
        "Bone_Robo_Head":   ((0.0, -0.3,  0.4), (-12.0,  0.0,-16.0)), # Head tracking launched monster skyward!
        "Bone_Shoulder_R":  ((0.0, -0.6,  1.2), (  0.0,  6.0,  6.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-102.0, -8.0,-22.0)), # Skyward uppercut swung cleanly outward (-Z) -> 0 BVH overlap!
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), ( -10.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (  24.0,-22.0, 0.0)), # Left arm swept back for counter-torque!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), ( -18.0,  0.0, 0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), ( -16.0, -2.0, 0.0)), # Zero-Sum X & Y: -3 -16 +21 -2 = 0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), (  21.0,  0.0, 0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), (  -2.0,  2.0, 0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (  -6.0,  2.0, 0.0)), # Zero-Sum X & Y: -3 -6 +11 -2 = 0°!
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), (  11.0,  0.0, 0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), (  -2.0, -2.0, 0.0)),
    })

    # 23) AN_DekaBase_Backhand_Sweep (44f — Ep. 15/49 Heavy 12,600-ton Horizontal Backhand Cleave!)
    BACKHAND_COIL = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  0.8,  0.0), (  3.0,  0.0, 12.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), (  5.0,  0.0, 18.0)), # Coiled strongly left!
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( -4.0,  0.0,-24.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-44.0, 18.0,  4.0)), # Coiled cleanly forward-outward clear of chest (0 BVH overlap!)
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-16.0,  0.0,  4.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 18.0,-22.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-14.0, -2.0,  0.0)),
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 13.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-14.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 13.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })
    BACKHAND_SWEEP = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, -0.8,  0.0), (  2.0,  0.0,-12.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), (  3.0,  0.0,-22.0)), # Explosive horizontal sweep right!
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( -3.0,  0.0, 26.0)),
        "Bone_Shoulder_R":  ((0.0,  0.0,  0.5), (  0.0,  8.0,-12.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-26.0, 52.0,-10.0)), # Giant right forearm sweeps wide outward!
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-18.0,-22.0,  0.0)),
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-20.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-14.0, -2.0,  0.0)), # Zero-Sum: +2 -14 +14 -2 = 0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-14.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })

    # 24) AN_DekaBase_Full_Burst_AllOut (76f — Ep. 49/50 Finale ALL-OUT FULL BURST: Chest + Shoulders + Knees + 10 Fingers!)
    FULL_BURST_OPEN = auto_ground_pose({
        "Bone_Pelvis":       ((0.0,  0.8,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_Waist":        ((0.0,  0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Neck":         ((0.0, -0.6,  1.2), (  2.0,  0.0,  0.0)),
        "Bone_Robo_Head":    ((0.0,  0.0,  0.0), (  4.0,  0.0,  0.0)),
        "Bone_Chest_Hatch_L":((0.0,  0.0,  0.0), (  0.0,  0.0, 102.0)), # Doors splayed wide open as solar reflectors!
        "Bone_Chest_Hatch_R":((0.0,  0.0,  0.0), (  0.0,  0.0,-102.0)),
        "Bone_Chest_MidGold":((0.0,  3.20,-4.60), ( 0.0,  0.0,   0.0)), # 4-quad gold bay retracted cleanly behind firing port!
        "Bone_Volcanic_Core":((0.0, -3.70, 0.0), (  0.0, 180.0, 0.0)), # Sculpted circular plasma cannon telescoped proud!
        "Bone_Shoulder_L":   ((0.0, -0.4,  0.4), (  2.0, -6.0, -6.0)), # Shoulder ruby cannons locked straight forward!
        "Bone_Shoulder_R":   ((0.0, -0.4,  0.4), (  2.0,  6.0,  6.0)),
        "Bone_UpperArm_L":   ((0.0,  0.0,  0.0), (-30.0,-36.0,  0.0)), # Arms wide clear of 108° splayed doors!
        "Bone_Forearm_L":    ((0.0,  0.0,  0.0), ( -8.0,  0.0,  0.0)),
        "Bone_UpperArm_R":   ((0.0,  0.0,  0.0), (-30.0, 36.0,  0.0)),
        "Bone_Forearm_R":    ((0.0,  0.0,  0.0), ( -8.0,  0.0,  0.0)),
        "Bone_Knee_Cannon_L":((0.0, -1.0,  0.0), ( -3.0,  0.0,  0.0)),
        "Bone_Knee_Cannon_R":((0.0, -1.0,  0.0), ( -3.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L":  ((0.0,  0.0,  0.0), (-16.0, -2.5,  0.0)), # Zero-Sum X & Y: -2 -16 +20 -2 = 0°!
        "Bone_Leg_Lower_L":  ((0.0,  0.0,  0.0), ( 20.0,  0.0,  0.0)),
        "Bone_Foot_L":       ((0.0,  0.0,  0.0), ( -2.0,  2.5,  0.0)),
        "Bone_Leg_Upper_R":  ((0.0,  0.0,  0.0), (-16.0,  2.5,  0.0)),
        "Bone_Leg_Lower_R":  ((0.0,  0.0,  0.0), ( 20.0,  0.0,  0.0)),
        "Bone_Foot_R":       ((0.0,  0.0,  0.0), ( -2.0, -2.5,  0.0)),
    })
    FULL_BURST_RECOIL = auto_ground_pose({
        **FULL_BURST_OPEN,
        "Bone_Pelvis":       ((0.0,  2.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Waist":        ((0.0,  0.0,  0.0), ( -8.0,  0.0,  0.0)),
        "Bone_Robo_Head":    ((0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)),
        "Bone_Volcanic_Core":((0.0, -3.85, 0.0), (  0.0, 340.0, 0.0)),
        "Bone_Leg_Upper_L":  ((0.0,  0.0,  0.0), (-18.0, -2.5,  0.0)), # Zero-Sum: -4 -18 +24 -2 = 0°!
        "Bone_Leg_Lower_L":  ((0.0,  0.0,  0.0), ( 24.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R":  ((0.0,  0.0,  0.0), (-18.0,  2.5,  0.0)),
        "Bone_Leg_Lower_R":  ((0.0,  0.0,  0.0), ( 24.0,  0.0,  0.0)),
    })

    # 25) AN_DekaBase_Emergency_RollCall (72f — Ep. 14 Iconic S.P.D. First-Deployment Heroic Roll-Call!)
    ROLLCALL_POSE = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  0.0,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Neck":        ((0.0, -0.5,  1.2), ( -2.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( -2.0,  0.0,  0.0)),
        "Bone_Shoulder_L":  ((0.0,  0.0,  0.6), (  0.0, -5.0, -4.0)),
        "Bone_Shoulder_R":  ((0.0,  0.0,  0.6), (  0.0,  5.0,  4.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (  8.0,-22.0,  0.0)), # Proud hero fists flexed symmetrically at waist!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-38.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (  8.0, 22.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-38.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-10.0, -2.5,  0.0)), # Zero-Sum: -2 -10 +14 -2 = 0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.5,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-10.0,  2.5,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.5,  0.0)),
    })
    ROLLCALL_SNAP_L = auto_ground_pose({**ROLLCALL_POSE, "Bone_Waist": ((0,0,0), (-4,0, 10)), "Bone_Robo_Head": ((0,0,0), (-3,0, 24))})
    ROLLCALL_SNAP_R = auto_ground_pose({**ROLLCALL_POSE, "Bone_Waist": ((0,0,0), (-4,0,-10)), "Bone_Robo_Head": ((0,0,0), (-3,0,-24))})

    # 26) AN_DekaBase_Shield_Bash (42f — Heavy Armored Shoulder & Forearm Counter-Ram!)
    SHIELD_BASH_RAM = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, -2.4,  0.0), (  6.0,  0.0,-14.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 10.0,  0.0,-18.0)), # Drives armored Left shoulder & forearm straight into enemy!
        "Bone_Neck":        ((0.0, -0.4,  1.0), ( -4.0,  0.0, 12.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), ( -8.0,  0.0, 20.0)),
        "Bone_Shoulder_L":  ((0.0, -1.0,  0.6), (  0.0, -6.0, 12.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-48.0,-10.0, -4.0)), # Braced armored ram well ahead of chest!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-20.0,  0.0, -8.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 22.0, 24.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-24.0, -2.0,  0.0)), # Zero-Sum: +6 -24 +20 -2 = 0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 20.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-10.0,  2.0,  0.0)), # Zero-Sum: +6 -10 +6 -2 = 0°!
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), (  6.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })

    # 27) AN_DekaBase_Knee_Drop_Brace (52f — Heavy One-Knee Grounded Sniper/Siege Stance!)
    KNEE_DROP_HOLD = auto_ground_pose({
        "Bone_Pelvis":      ((0.0,  2.2,  0.0), (  6.0,  0.0,  8.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( 12.0,  0.0, -8.0)), # Low steady artillery torso!
        "Bone_Neck":        ((0.0, -0.6,  1.2), ( -6.0,  0.0,  0.0)),
        "Bone_Robo_Head":   ((0.0,  0.0,  0.0), (-10.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), (-42.0,-12.0,  0.0)), # Twin arms locked level aiming forward!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), (-42.0, 12.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-48.0, -2.0,  0.0)), # Front anchor leg deep flat bend (+6 -48 +44 -2 = 0°!)
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 44.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), ( -4.0,  2.0,  0.0)), # Trailing deep knee-drop brace!
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 46.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -6.0, -2.0,  0.0)),
    })

    # 28) AN_DekaBase_Power_Roar (58f — Ep. 24/50 Anubicium Reactor Overdrive Power-Up Roar!)
    POWER_ROAR_PEAK = auto_ground_pose({
        "Bone_Pelvis":      ((0.0, -1.6,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Waist":       ((0.0,  0.0,  0.0), ( -9.0,  0.0,  0.0)), # Proud open chest overdrive surge!
        "Bone_Neck":        ((0.0, -1.5,  3.6), ( -9.0,  0.0,  0.0)), # Full Anubian helmet raised heroically skyward!
        "Bone_Robo_Head":   ((0.0, -0.5,  0.7), (-18.0,  0.0,  0.0)),
        "Bone_Shoulder_L":  ((0.0,  0.4,  0.8), (  0.0, -8.0,-10.0)),
        "Bone_Shoulder_R":  ((0.0,  0.4,  0.8), (  0.0,  8.0, 10.0)),
        "Bone_UpperArm_L":  ((0.0,  0.0,  0.0), ( 16.0,-38.0,  0.0)), # Twin fists roaring wide outward & flexed!
        "Bone_Forearm_L":   ((0.0,  0.0,  0.0), (-34.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  ((0.0,  0.0,  0.0), ( 16.0, 38.0,  0.0)),
        "Bone_Forearm_R":   ((0.0,  0.0,  0.0), (-34.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": ((0.0,  0.0,  0.0), (-18.0, -2.5,  0.0)), # Zero-Sum X & Y: -4 -18 +24 -2 = 0°!
        "Bone_Leg_Lower_L": ((0.0,  0.0,  0.0), ( 24.0,  0.0,  0.0)),
        "Bone_Foot_L":      ((0.0,  0.0,  0.0), ( -2.0,  2.5,  0.0)),
        "Bone_Leg_Upper_R": ((0.0,  0.0,  0.0), (-18.0,  2.5,  0.0)),
        "Bone_Leg_Lower_R": ((0.0,  0.0,  0.0), ( 24.0,  0.0,  0.0)),
        "Bone_Foot_R":      ((0.0,  0.0,  0.0), ( -2.0, -2.5,  0.0)),
    })

    # 29 & 30) AN_DekaBase_Strafe_L / Strafe_R (36f seamless loops — Armored Tactical Sidestep!)
    STRAFE_L_STEP = auto_ground_pose({
        "Bone_Pelvis":      (( 2.4, 0.0,  0.0), (  2.0, -2.0,  6.0)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), (  4.0,  2.0, -6.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), ( -3.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), (-26.0,-14.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0, 0.0,  0.0), (-20.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), (-20.0, 14.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0, 0.0,  0.0), (-18.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), (-16.0, -8.0,  0.0)), # L steps wide left!
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -2.0,  8.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), (-10.0,  3.0,  0.0)), # R lifts slightly gliding in!
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -4.0, -3.0,  0.0)),
    })
    STRAFE_R_STEP = auto_ground_pose({
        "Bone_Pelvis":      ((-2.4, 0.0,  0.0), (  2.0,  2.0, -6.0)),
        "Bone_Waist":       (( 0.0, 0.0,  0.0), (  4.0, -2.0,  6.0)),
        "Bone_Robo_Head":   (( 0.0, 0.0,  0.0), ( -3.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0, 0.0,  0.0), (-26.0, 14.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0, 0.0,  0.0), (-20.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0, 0.0,  0.0), (-20.0,-14.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0, 0.0,  0.0), (-18.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0, 0.0,  0.0), (-16.0,  8.0,  0.0)), # R steps wide right!
        "Bone_Leg_Lower_R": (( 0.0, 0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0, 0.0,  0.0), ( -2.0, -8.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0, 0.0,  0.0), (-10.0, -3.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0, 0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0, 0.0,  0.0), ( -4.0,  3.0,  0.0)),
    })

    # 31) AN_DekaBase_Heavy_Stomp_Quake (48f — Ep. 15/44 12,600-ton Right-Foot Seismic Stomp Earthquake!)
    STOMP_RAISE = auto_ground_pose({
        "Bone_Pelvis":      (( 3.4, 0.0,  0.0), ( -3.0, -2.0,  4.0)), # Weight locked cleanly over Left planted sole!
        "Bone_Waist":       (( 0.0, 0.0,  0.0), ( -4.0,  3.0, -4.0)),
        "Bone_Neck":        (( 0.0, -0.4, 1.0), (  2.0,  0.0,  0.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0, 0.0), (  5.0,  0.0,  0.0)), # Glaring straight down at stomp target!
        "Bone_UpperArm_L":  (( 0.0,  0.0, 0.0), (  4.0,-32.0,  0.0)), # Arms spread wide balancing 12,600 tons on 1 foot!
        "Bone_Forearm_L":   (( 0.0,  0.0, 0.0), (-18.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0, 0.0), (-16.0, 28.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0, 0.0), (-22.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0, 0.0), ( -6.0,  0.0,  0.0)), # Left anchor sole dead-flat on Z=0!
        "Bone_Leg_Lower_L": (( 0.0,  0.0, 0.0), ( 11.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0, 0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0, 0.0), (-46.0,  2.0,  0.0)), # Massive Right leg hoisted high off asphalt!
        "Bone_Leg_Lower_R": (( 0.0,  0.0, 0.0), ( 36.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0, 0.0), (  4.0,  0.0,  0.0)),
    })
    STOMP_CRUSH = auto_ground_pose({
        "Bone_Pelvis":      ((-1.0, -1.0, 0.0), (  6.0,  0.0, -4.0)), # Explosive thunderous stomp down onto BOTH soles!
        "Bone_Waist":       (( 0.0,  0.0, 0.0), ( 14.0,  0.0,  4.0)),
        "Bone_Neck":        (( 0.0,  0.0, 0.0), ( -6.0,  0.0,  0.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0, 0.0), (-10.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0, 0.0), ( 12.0,-24.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0, 0.0), (-16.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0, 0.0), (-18.0, 22.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0, 0.0), (-18.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0, 0.0), (-26.0, -2.0,  0.0)), # Zero-Sum X & Y: +6 -26 +22 -2 = 0°!
        "Bone_Leg_Lower_L": (( 0.0,  0.0, 0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0, 0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0, 0.0), (-30.0,  2.0,  0.0)), # Right foot slams forward-flat (+6 -30 +26 -2 = 0°!)
        "Bone_Leg_Lower_R": (( 0.0,  0.0, 0.0), ( 26.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0, 0.0), ( -2.0, -2.0,  0.0)),
    })

    # =========================================================================
    # 32–39) 8 DEEP PHYSICS & CANONICAL FILM ANIMATIONS (35 -> 43 NLA TRACKS!)
    # =========================================================================
    # 32) AN_DekaBase_Brake_Skid_Stop (40f — 12,600-ton Heavy Heel-Digging Emergency Brake Skid!)
    BRAKE_SKID_DIG = auto_ground_pose({
        "Bone_Pelvis":      (( 0.0, -1.8,  0.0), ( -5.0,  0.0, -6.0)), # Pelvis leans back digging armored heels into asphalt!
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( -5.0,  0.0,  6.0)), # Counter-leaning inertia while keeping proud head visibility!
        "Bone_Neck":        (( 0.0, -1.6,  3.6), (  6.0,  0.0,  0.0)), # Hydraulic neck lift keeps full Anubian snout, visor & beacons 100% clear!
        "Bone_Robo_Head":   (( 0.0, -0.6,  0.8), ( 10.0,  0.0,  0.0)), # Eyes locked straight ahead down boulevard!
        "Bone_Shoulder_L":  (( 0.0,  0.4,  0.4), (  0.0, -6.0, -6.0)),
        "Bone_Shoulder_R":  (( 0.0,  0.4,  0.4), (  0.0,  6.0,  6.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( 26.0,-26.0,  0.0)), # Twin arms flung back-wide for braking counter-balance!
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-22.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), ( 20.0, 26.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-22.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-35.0, -2.0,  0.0)), # Zero-Sum X & Y: -5 -35 +40 +0 = 0°!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 40.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), (  0.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-29.0,  2.0,  0.0)), # Zero-Sum X & Y: -5 -29 +34 +0 = 0°!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 34.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), (  0.0, -2.0,  0.0)),
    })

    # 33) AN_DekaBase_Sprint_Charge (36f seamless loop — Ep. 15/49 12,600-ton Armored Bull-Charge Sprint!)
    SPRINT_L_DRIVE = auto_ground_pose({
        "Bone_Pelvis":      ((-1.0,  0.0,  0.0), (  6.0, -1.6,  6.0)), # Aggressive forward charge lean!
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( 10.0,  1.2, -9.0)), # Heavy shoulder counter-pump!
        "Bone_Neck":        (( 0.0, -0.4,  0.8), ( -6.0,  0.0,  3.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), ( -8.0,  0.0,  3.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-32.0,  0.0,  0.0)), # Deep front power stride!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 26.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), (  0.0,  1.6,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)), # Trailing push-off leg!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -8.0,  1.6,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( 22.0,-14.0,  0.0)), # Pumping fists wide clear of chest!
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-32.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-32.0, 14.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-28.0,  0.0,  0.0)),
    })
    SPRINT_L_PASS = auto_ground_pose({
        "Bone_Pelvis":      ((-1.4,  0.0,  0.0), (  7.0, -1.8,  0.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), (  9.0,  1.4,  0.0)),
        "Bone_Neck":        (( 0.0, -0.4,  0.8), ( -6.0,  0.0,  0.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), ( -8.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-14.0,  0.0,  0.0)), # Planted Left weight-bearing mid-stance
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), (  9.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -2.0,  1.8,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-22.0,  0.0,  0.0)), # High-knee Right forward swing!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 38.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -8.0,  1.8,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( -4.0,-14.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-30.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), ( -4.0, 14.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-30.0,  0.0,  0.0)),
    })
    SPRINT_R_DRIVE = auto_ground_pose({
        "Bone_Pelvis":      (( 1.0,  0.0,  0.0), (  6.0,  1.6, -6.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( 10.0, -1.2,  9.0)),
        "Bone_Neck":        (( 0.0, -0.4,  0.8), ( -6.0,  0.0, -3.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), ( -8.0,  0.0, -3.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-32.0,  0.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 26.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), (  0.0, -1.6,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -8.0, -1.6,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), ( 22.0, 14.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-32.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), (-32.0,-14.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-28.0,  0.0,  0.0)),
    })
    SPRINT_R_PASS = auto_ground_pose({
        "Bone_Pelvis":      (( 1.4,  0.0,  0.0), (  7.0,  1.8,  0.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), (  9.0, -1.4,  0.0)),
        "Bone_Neck":        (( 0.0, -0.4,  0.8), ( -6.0,  0.0,  0.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), ( -8.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-14.0,  0.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), (  9.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -2.0, -1.8,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-22.0,  0.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 38.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -8.0, -1.8,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( -4.0,-14.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-30.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), ( -4.0, 14.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-30.0,  0.0,  0.0)),
    })

    # 34) AN_DekaBase_Knockdown_Side (92f — TRUE FLAT Lateral Crash onto Right Armored Shoulder + Right Leg at Z=0 + Recovery!)
    KDS_STAGGER = auto_ground_pose({
        "Bone_Pelvis":      ((-6.0,  2.0,  0.0), ( -4.0,-24.0, -8.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( -2.0, -6.0, -6.0)),
        "Bone_Neck":        (( 0.0, -0.8,  1.8), (  0.0, -4.0, -6.0)),
        "Bone_Robo_Head":   (( 0.0, -0.3,  0.4), (  2.0, -4.0,-10.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), (-16.0,-18.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-22.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-22.0, 26.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-14.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-16.0, -4.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-12.0,  4.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 18.0,  0.0,  0.0)),
    })
    KDS_FALLING = auto_ground_pose({
        "Bone_Pelvis":      ((-14.0, 4.0,  0.0), ( -4.0,-56.0,-12.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), (  0.0, -4.0, -4.0)),
        "Bone_Neck":        (( 0.0, -1.0,  2.0), (  2.0,  4.0,  4.0)),
        "Bone_Robo_Head":   (( 0.0, -0.4,  0.5), (  4.0,  6.0,  8.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), (-22.0,-10.0,  0.0)), # Top Left arm drops forward/down with gravity (NEVER sticks skyward!)
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-24.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-38.0, 28.0,  0.0)), # Bottom Right arm reaches forward cushioning side crash!
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-14.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-22.0, -7.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 28.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), ( -8.0,  5.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
    })
    KDS_SIDE_FLAT = auto_ground_pose({
        "Bone_Pelvis":      ((-22.0, 6.0,  0.0), ( -4.0,-91.0,-12.0)), # TRUE FLAT 91.0° LATERAL ROLL: Forearm_R + slimmer Leg_Lower_R + Shoulder_R flat on Z=0!
        "Bone_Waist":       (( 0.0,  0.0,  0.0), (  0.0,  0.0,  0.0)),
        "Bone_Neck":        (( 0.0, -1.2,  2.6), (  4.0,  8.0,  6.0)), # Anubian head lifted proud & looking forward clear of shoulder!
        "Bone_Robo_Head":   (( 0.0, -0.5,  0.6), (  6.0, 10.0, 14.0)),
        "Bone_Shoulder_L":  (( 0.0,  0.0,  0.0), (  4.0,  4.0,  0.0)),
        "Bone_Shoulder_R":  (( 0.0,  0.0,  0.0), (  0.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), (-40.0,  8.0, -8.0)), # Top Left arm slumped DOWNWARD by gravity in front of torso (0 skyward stick, 0 BVH!)
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-18.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-66.0,  0.0, 16.0)), # Bottom Right arm extended forward parallel to asphalt (0 side-plank lift, 0 BVH!)
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-12.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-26.0, -9.0,  0.0)), # Top Left leg bent forward clear of Right leg (0 LegL-vs-LegR BVH!)
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 30.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), ( -6.0,  4.0,  0.0)), # Bottom Right leg resting full-length flat on Z=0!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), (  8.0,  0.0,  0.0)),
    })
    KDS_ROLL_BRACE = auto_ground_pose({
        "Bone_Pelvis":      ((-12.0, 5.0,  0.0), (-22.0,-34.0,-10.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( 16.0, 12.0,  6.0)),
        "Bone_Neck":        (( 0.0, -1.0,  2.2), ( -2.0,  4.0,  4.0)),
        "Bone_Robo_Head":   (( 0.0, -0.4,  0.4), (  4.0,  4.0,  6.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( 12.0,-22.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-18.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-30.0, 24.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-24.0, -5.0,  0.0)),
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 42.0,  0.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-20.0,  5.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 38.0,  0.0,  0.0)),
    })

    # 35) AN_DekaBase_Guard_Impact (34f — Reactive Blocked Boss-Beam Knee Compression & 3m Heel-Skid Brace!)
    GUARD_IMPACT_ABSORB = auto_ground_pose({
        "Bone_Pelvis":      (( 0.0,  3.2,  0.0), (  2.0,  0.0, -6.0)), # Heavy hydraulic compression sliding 3.2m backward!
        "Bone_Waist":       (( 0.0,  0.0,  0.0), (  8.0,  0.0,  6.0)), # Braced lean forward into boss plasma wave!
        "Bone_Neck":        (( 0.0, -0.4,  0.6), ( -4.0,  0.0,  0.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), ( -6.0,  0.0,  0.0)),
        "Bone_Shoulder_L":  (( 0.0, -0.8,  0.6), (  0.0, -6.0,  8.0)),
        "Bone_Shoulder_R":  (( 0.0, -0.8,  0.6), (  0.0,  6.0, -8.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), (-58.0, -8.0, -6.0)), # Twin gauntlets locked firmly ahead of chest (0 BVH!)
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-24.0,  0.0, -6.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-58.0,  8.0,  6.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-24.0,  0.0,  6.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-30.0, -2.0,  0.0)), # Zero-Sum X & Y: +2 -30 +32 -4 = 0°!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 32.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -4.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-30.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 32.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -4.0, -2.0,  0.0)),
    })

    # 36) AN_DekaBase_Head_Butt_Ram (44f — Close-Range Armored Anubian Headbutt Grapple-Breaker!)
    HEADBUTT_COIL = auto_ground_pose({
        "Bone_Pelvis":      (( 0.0,  1.2,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), (-12.0,  0.0,  0.0)), # Draws Anubian helmet far back!
        "Bone_Neck":        (( 0.0, -0.6,  1.6), ( -6.0,  0.0,  0.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), (-12.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( 14.0,-26.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-26.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), ( 14.0, 26.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-26.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-16.0, -2.0,  0.0)), # Zero-Sum: -4 -16 +22 -2 = 0°!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-16.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })
    HEADBUTT_SLAM = auto_ground_pose({
        "Bone_Pelvis":      (( 0.0, -2.4,  0.0), (  6.0,  0.0,  0.0)), # Lunges forward slamming armored brow!
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( 18.0,  0.0,  0.0)),
        "Bone_Neck":        (( 0.0, -0.8,  1.2), (  8.0,  0.0,  0.0)),
        "Bone_Robo_Head":   (( 0.0, -0.4,  0.0), ( 16.0,  0.0,  0.0)), # Heavy brow strike!
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( 26.0,-30.0,  0.0)), # Arms whip back maximizing headbutt torque!
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), ( 26.0, 30.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-26.0, -2.0,  0.0)), # Zero-Sum: +6 -26 +22 -2 = 0°!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-26.0,  2.0,  0.0)),
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })

    # 37) AN_DekaBase_Low_Sweep_Kick (50f — Ep. 24/49 Heavy 12,600-ton Breaching Front Push-Kick!)
    KICK_CHAMBER = auto_ground_pose({
        "Bone_Pelvis":      (( 3.4,  0.6,  0.0), ( -4.0, -2.0,  6.0)), # CoM shifted squarely over planted Left sole!
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( -4.0,  3.0, -6.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), (  4.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( -8.0,-26.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-22.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-16.0, 26.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-24.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), ( -8.0,  0.0,  0.0)), # Left anchor dead-flat on Z=0!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), (  0.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-42.0,  4.0,  0.0)), # Right knee chambered high!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 44.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), (  0.0,  0.0,  0.0)),
    })
    KICK_THRUST = auto_ground_pose({
        "Bone_Pelvis":      (( 3.8, -1.2,  0.0), ( -6.0, -2.5,  8.0)), # Leans back counterbalancing massive 40-ton leg extension!
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( -5.0,  3.5, -8.0)), # Balanced lean keeping full Anubian head proudly above chest rim!
        "Bone_Neck":        (( 0.0, -1.6,  3.6), (  6.0,  0.0,  0.0)), # Hydraulic neck lift exposes snout, red visor & beacons cleanly!
        "Bone_Robo_Head":   (( 0.0, -0.6,  0.8), ( 10.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( 14.0,-34.0,  0.0)), # Wide balance arms (0 Arm-Leg or Arm-Chest BVH!)
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-16.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), ( 18.0, 34.0,  0.0)),
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-18.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), ( -6.0,  0.0,  0.0)), # Left sole flat (-6 -6 +12 = 0°!)
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 12.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), (  0.0,  2.5,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-54.0,  5.0,  0.0)), # Massive armored front breaching kick!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 14.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), (-10.0,  0.0,  0.0)), # Heavy flat sole thrust forward into boss chest!
    })

    # 38) AN_DekaBase_Catch_Rope_Throw (56f — Ep. 14/24 S.P.D. Catch-Rope Arrest Tether Launch & Pull-Back!)
    ROPE_LAUNCH = auto_ground_pose({
        "Bone_Pelvis":      (( 0.0, -1.6,  0.0), (  4.0,  0.0,  8.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), (  6.0,  0.0, 14.0)), # Torso twists launching Right Catch-Rope straight ahead!
        "Bone_Neck":        (( 0.0, -0.4,  1.0), ( -4.0,  0.0, -6.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), ( -4.0,  0.0,-14.0)),
        "Bone_Shoulder_R":  (( 0.0, -0.8,  0.5), (  0.0,  6.0,  8.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-58.0, 16.0,  0.0)), # Right forearm launcher aimed straight at target!
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), ( -4.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), ( 14.0,-24.0,  0.0)),
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-24.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-20.0, -2.0,  0.0)), # Zero-Sum: +4 -20 +18 -2 = 0°!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 18.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-12.0,  2.0,  0.0)), # Zero-Sum: +4 -12 +10 -2 = 0°!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 10.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })
    ROPE_PULL_BRACE = auto_ground_pose({
        "Bone_Pelvis":      (( 0.0,  2.6,  0.0), ( -5.0,  0.0, -8.0)), # Heavy tug-of-war backward lean hauling restrained boss!
        "Bone_Waist":       (( 0.0,  0.0,  0.0), ( -8.0,  0.0,-14.0)),
        "Bone_Neck":        (( 0.0, -0.5,  1.2), (  4.0,  0.0,  6.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), (  6.0,  0.0, 14.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-34.0, 22.0,  0.0)), # Hauling Catch-Rope taut with bent power elbow!
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-28.0,  0.0,  0.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), (-40.0,-20.0,  0.0)), # Left stabilizer arm forward bracing pull!
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-24.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-26.0, -2.0,  0.0)), # Zero-Sum: -5 -26 +33 -2 = 0°!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 33.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -2.0,  2.0,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-22.0,  2.0,  0.0)), # Zero-Sum: -5 -22 +29 -2 = 0°!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 29.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -2.0, -2.0,  0.0)),
    })

    # 39) AN_DekaBase_Battle_Ready_Intro (64f — Ep. 14 Combat-Ready Fist-Clench & Shoulder-Flare Entrance!)
    BATTLE_READY_HOLD = auto_ground_pose({
        "Bone_Pelvis":      (( 0.0,  0.4,  0.0), (  2.0,  0.0,  6.0)),
        "Bone_Waist":       (( 0.0,  0.0,  0.0), (  4.0,  0.0, -6.0)), # Confident fighting stance squared at giant boss!
        "Bone_Neck":        (( 0.0, -0.5,  1.2), ( -2.0,  0.0,  0.0)),
        "Bone_Robo_Head":   (( 0.0,  0.0,  0.0), (  2.0,  0.0,  0.0)),
        "Bone_Shoulder_L":  (( 0.0,  0.0,  0.8), (  0.0, -6.0, -4.0)),
        "Bone_Shoulder_R":  (( 0.0,  0.0,  0.8), (  0.0,  6.0,  4.0)),
        "Bone_UpperArm_L":  (( 0.0,  0.0,  0.0), (-34.0,-16.0,  0.0)), # Left lead boxing guard fist high & forward!
        "Bone_Forearm_L":   (( 0.0,  0.0,  0.0), (-26.0,  0.0,  0.0)),
        "Bone_UpperArm_R":  (( 0.0,  0.0,  0.0), (-14.0, 20.0,  0.0)), # Right power fist cocked beside ribs!
        "Bone_Forearm_R":   (( 0.0,  0.0,  0.0), (-36.0,  0.0,  0.0)),
        "Bone_Leg_Upper_L": (( 0.0,  0.0,  0.0), (-22.0, -2.5,  0.0)), # Zero-Sum: +2 -22 +22 -2 = 0°!
        "Bone_Leg_Lower_L": (( 0.0,  0.0,  0.0), ( 22.0,  0.0,  0.0)),
        "Bone_Foot_L":      (( 0.0,  0.0,  0.0), ( -2.0,  2.5,  0.0)),
        "Bone_Leg_Upper_R": (( 0.0,  0.0,  0.0), (-16.0,  2.5,  0.0)), # Zero-Sum: +2 -16 +16 -2 = 0°!
        "Bone_Leg_Lower_R": (( 0.0,  0.0,  0.0), ( 16.0,  0.0,  0.0)),
        "Bone_Foot_R":      (( 0.0,  0.0,  0.0), ( -2.0, -2.5,  0.0)),
    })

    # Also auto-ground WALK & TURN poses cleanly
    WALK_L_CONTACT = auto_ground_pose(WALK_L_CONTACT, 0.0)
    WALK_L_PASS    = auto_ground_pose(WALK_L_PASS,    0.0)
    WALK_R_CONTACT = auto_ground_pose(WALK_R_CONTACT, 0.0)
    WALK_R_PASS    = auto_ground_pose(WALK_R_PASS,    0.0)

    tracks_spec = [
        ("Pose_Robo",                   False, [(1, P_ROBO), (10, P_ROBO)]),
        ("Pose_Base",                   False, [(1, P_BASE), (10, P_BASE)]),
        ("Anim_Base_To_Crawler",        False, [(1, P_BASE), (45, P_CRAWLER)]),
        ("Anim_Crawler_To_Robo",        False, [(1, P_CRAWLER), (45, P_ROBO), (65, P_VOLCANIC_OPEN_ONLY)]),
        ("Anim_Volcanic_Open",          False, [(1, P_ROBO), (12, VOLC_BRACE), (24, VOLC_DOORS_OPEN)]),
        ("AN_DekaBase_Idle_Scan",       True,  [(1, IDLE_0), (24, IDLE_SCAN_L), (48, IDLE_CENTER_DN), (72, IDLE_SCAN_R), (90, IDLE_0)]),
        ("AN_DekaBase_Look_Sweep",      True,  [(1, P_ROBO), (18, LOOK_LEFT), (42, LOOK_RIGHT), (60, LOOK_UP), (78, LOOK_DOWN), (96, P_ROBO)]),
        ("AN_DekaBase_Walk",            True,  [(1, WALK_L_CONTACT), (13, WALK_L_PASS), (25, WALK_R_CONTACT), (37, WALK_R_PASS), (48, WALK_L_CONTACT)]),
        ("AN_DekaBase_Walk_Back",       True,  [(1, WBACK_L_PLANT), (13, WBACK_L_PASS), (25, WBACK_R_PLANT), (37, WBACK_R_PASS), (48, WBACK_L_PLANT)]),
        ("AN_DekaBase_Sprint_Charge",   True,  [(1, SPRINT_L_DRIVE), (10, SPRINT_L_PASS), (19, SPRINT_R_DRIVE), (28, SPRINT_R_PASS), (36, SPRINT_L_DRIVE)]),
        ("AN_DekaBase_Brake_Skid_Stop", False, [(1, P_ROBO), (8, BRAKE_SKID_DIG), (22, BRAKE_SKID_DIG), (40, P_ROBO)]),
        ("AN_DekaBase_Turn_L",          True,  [(1, P_ROBO), (9, TURN_L_STEP), (18, TURN_L_PLANT), (26, TURN_L_STEP), (32, P_ROBO)]),
        ("AN_DekaBase_Turn_R",          True,  [(1, P_ROBO), (9, TURN_R_STEP), (18, TURN_R_PLANT), (26, TURN_R_STEP), (32, P_ROBO)]),
        ("AN_DekaBase_Strafe_L",        True,  [(1, P_ROBO), (10, STRAFE_L_STEP), (19, TURN_L_PLANT), (28, STRAFE_L_STEP), (36, P_ROBO)]),
        ("AN_DekaBase_Strafe_R",        True,  [(1, P_ROBO), (10, STRAFE_R_STEP), (19, TURN_R_PLANT), (28, STRAFE_R_STEP), (36, P_ROBO)]),
        ("AN_DekaBase_MegaPunch",       False, [(1, P_ROBO), (10, PUNCH_WINDUP), (17, PUNCH_IMPACT), (25, PUNCH_IMPACT), (36, P_ROBO)]),
        ("AN_DekaBase_Double_Hammer",   False, [(1, P_ROBO), (14, HAMMER_HOIST), (24, HAMMER_SLAM), (32, HAMMER_SLAM), (46, P_ROBO)]),
        ("AN_DekaBase_Uppercut_Sky",    False, [(1, P_ROBO), (11, UPPERCUT_COIL), (23, UPPERCUT_SKY), (33, UPPERCUT_SKY), (46, P_ROBO)]),
        ("AN_DekaBase_Backhand_Sweep",  False, [(1, P_ROBO), (11, BACKHAND_COIL), (20, BACKHAND_SWEEP), (30, BACKHAND_SWEEP), (44, P_ROBO)]),
        ("AN_DekaBase_Shield_Bash",     False, [(1, P_ROBO), (10, PUNCH_WINDUP), (19, SHIELD_BASH_RAM), (29, SHIELD_BASH_RAM), (42, P_ROBO)]),
        ("AN_DekaBase_Head_Butt_Ram",   False, [(1, P_ROBO), (12, HEADBUTT_COIL), (21, HEADBUTT_SLAM), (30, HEADBUTT_SLAM), (44, P_ROBO)]),
        ("AN_DekaBase_Low_Sweep_Kick",  False, [(1, P_ROBO), (12, KICK_CHAMBER), (22, KICK_THRUST), (32, KICK_THRUST), (40, KICK_CHAMBER), (50, P_ROBO)]),
        ("AN_DekaBase_Heavy_Stomp_Quake",False,[(1, P_ROBO), (14, STOMP_RAISE), (20, STOMP_RAISE), (28, STOMP_CRUSH), (36, STOMP_CRUSH), (48, P_ROBO)]),
        ("AN_DekaBase_Catch_Rope_Throw",False, [(1, P_ROBO), (10, PUNCH_WINDUP), (20, ROPE_LAUNCH), (32, ROPE_PULL_BRACE), (44, ROPE_PULL_BRACE), (56, P_ROBO)]),
        ("AN_DekaBase_FingerMissile",   False, [(1, P_ROBO), (10, FINGER_AIM), (18, FINGER_RECOIL), (26, FINGER_AIM), (32, FINGER_RECOIL), (40, P_ROBO)]),
        ("AN_DekaBase_KneeLaser",       False, [(1, P_ROBO), (10, KNEE_BEAM_BRACE), (32, KNEE_BEAM_BRACE), (42, P_ROBO)]),
        ("AN_DekaBase_Shoulder_Cannon", False, [(1, P_ROBO), (10, SHOULDER_AIM), (18, SHOULDER_RECOIL), (24, SHOULDER_AIM), (30, SHOULDER_RECOIL), (36, SHOULDER_AIM), (44, P_ROBO)]),
        ("AN_DekaBase_Guard",           False, [(1, P_ROBO), (10, GUARD_HOLD), (24, GUARD_HOLD)]),
        ("AN_DekaBase_Guard_Impact",    False, [(1, GUARD_HOLD), (7, GUARD_IMPACT_ABSORB), (20, GUARD_IMPACT_ABSORB), (34, GUARD_HOLD)]),
        ("AN_DekaBase_Knee_Drop_Brace", False, [(1, P_ROBO), (14, KNEE_DROP_HOLD), (38, KNEE_DROP_HOLD), (52, P_ROBO)]),
        ("AN_DekaBase_VolcanicBuster",  False, [(1, P_ROBO), (14, VOLC_BRACE), (26, VOLC_DOORS_OPEN), (38, VOLC_FIRE_RECOIL), (54, VOLC_FIRE_RECOIL), (64, VOLC_BRACE), (72, P_ROBO)]),
        ("AN_DekaBase_Full_Burst_AllOut",False,[(1, P_ROBO), (12, VOLC_BRACE), (24, FULL_BURST_OPEN), (38, FULL_BURST_RECOIL), (56, FULL_BURST_RECOIL), (66, VOLC_BRACE), (76, P_ROBO)]),
        ("AN_DekaBase_Battle_Ready_Intro",False,[(1, P_ROBO), (12, LANDING_SQUAT), (26, BATTLE_READY_HOLD), (48, BATTLE_READY_HOLD), (64, P_ROBO)]),
        ("AN_DekaBase_Hero_Salute",     False, [(1, P_ROBO), (16, HERO_SALUTE_HOLD), (38, HERO_SALUTE_HOLD), (46, HERO_SALUTE_NOD), (56, HERO_SALUTE_HOLD), (68, P_ROBO)]),
        ("AN_DekaBase_Emergency_RollCall",False,[(1, P_ROBO), (14, ROLLCALL_POSE), (28, ROLLCALL_SNAP_L), (42, ROLLCALL_SNAP_R), (54, ROLLCALL_POSE), (62, ROLLCALL_POSE), (72, P_ROBO)]),
        ("AN_DekaBase_Power_Roar",      False, [(1, P_ROBO), (11, LANDING_SQUAT), (24, POWER_ROAR_PEAK), (42, POWER_ROAR_PEAK), (58, P_ROBO)]),
        ("AN_DekaBase_Landing_Heavy",   False, [(1, LANDING_SQUAT), (12, LANDING_SQUAT), (28, LANDING_PROUD), (38, LANDING_PROUD), (46, P_ROBO)]),
        ("AN_DekaBase_Crouch_Inspect",  False, [(1, P_ROBO), (8, CROUCH_ANTICIP), (20, CROUCH_DEEP), (38, CROUCH_DEEP), (54, P_ROBO)]),
        ("AN_DekaBase_LookUp_LeanBack", False, [(1, P_ROBO), (18, LOOKUP_LEAN_PEAK), (40, LOOKUP_LEAN_PEAK), (56, P_ROBO)]),
        ("AN_DekaBase_Hit_Stagger_Back",False, [(1, P_ROBO), (6, HIT_IMPACT), (16, HIT_SKID_BRACE), (26, HIT_SKID_BRACE), (42, P_ROBO)]),
        ("AN_DekaBase_Hit_Stagger_Side",False, [(1, P_ROBO), (7, HIT_SIDE_IMPACT), (18, HIT_SIDE_IMPACT), (40, P_ROBO)]),
        ("AN_DekaBase_Knockdown_Back",  False, [(1, P_ROBO), (10, KD_STAGGER), (21, KD_FALLING), (32, KD_IMPACT_FLAT), (42, KD_SETTLED), (54, KD_SETTLED), (62, KD_SITUP), (72, KD_PUSHUP), (84, KD_RISE_BRACE), (96, P_ROBO)]),
        ("AN_DekaBase_Knockdown_Side",  False, [(1, P_ROBO), (11, KDS_STAGGER), (22, KDS_FALLING), (34, KDS_SIDE_FLAT), (50, KDS_SIDE_FLAT), (62, KDS_ROLL_BRACE), (74, KD_PUSHUP), (82, KD_RISE_BRACE), (92, P_ROBO)]),
    ]

    scene = bpy.context.scene
    pb_pelvis = arm_obj.pose.bones["Bone_Pelvis"]
    m3_pelvis = rest_m3["Bone_Pelvis"]

    def bake_exact_ground_lock(act, f0: int, f1: int):
        """Eliminate 100% of nonlinear in-between FK floor sink & air floating by locking Bone_Pelvis.Z on EVERY frame."""
        arm_obj.animation_data.action = act
        for f in range(f0, f1 + 1):
            scene.frame_set(f)
            bpy.context.view_layer.update()
            mz = measure_current_min_z()
            if abs(mz) > 0.002:
                delta_local = world_delta_to_bone_local_loc(m3_pelvis, (0.0, 0.0, -mz))
                pb_pelvis.location = Vector(pb_pelvis.location) + delta_local
            pb_pelvis.keyframe_insert(data_path="location", frame=f)
        for fc in act.fcurves:
            if fc.data_path == 'pose.bones["Bone_Pelvis"].location':
                for kp in fc.keyframe_points:
                    kp.interpolation = "LINEAR"

    for track_name, is_loop, keyframes in tracks_spec:
        act = bpy.data.actions.new(name=track_name)
        arm_obj.animation_data.action = act
        for frame, pmap in keyframes:
            key_world_pose(frame, pmap)
        finalize_action_bezier(act, is_loop=is_loop)
        if track_name.startswith("AN_DekaBase_"):
            bake_exact_ground_lock(act, keyframes[0][0], keyframes[-1][0])
        trk = arm_obj.animation_data.nla_tracks.new()
        trk.name = track_name
        trk.mute = True
        strip = trk.strips.new(track_name, 1, act)
        strip.action_frame_start = keyframes[0][0]
        strip.action_frame_end = keyframes[-1][0]

    # =========================================================================
    # AUTOMATED KINEMATIC DIRECTION ASSERTIONS (ZERO INVERTED SIGNS POSSIBLE!)
    # =========================================================================
    scene = bpy.context.scene
    def eval_pose(act_name, frame):
        arm_obj.animation_data.action = bpy.data.actions[act_name]
        scene.frame_set(frame)
        bpy.context.view_layer.update()

    def bone_fwd(bname):
        pb = arm_obj.pose.bones[bname]
        # World -Y transformed by bone pose delta from rest
        m_delta = (arm_obj.matrix_world @ pb.matrix).to_3x3() @ (arm_obj.matrix_world @ pb.bone.matrix_local).to_3x3().inverted()
        return (m_delta @ Vector((0.0, -1.0, 0.0))).normalized()

    def bone_tail_world(bname):
        return arm_obj.matrix_world @ arm_obj.pose.bones[bname].tail

    # 1) Look Up vs Look Down
    eval_pose("AN_DekaBase_Look_Sweep", 60)
    up_nose = bone_fwd("Bone_Robo_Head")
    assert up_nose.z > 0.35, f"LOOK_UP nose.z should be >0.35, got {up_nose}"
    eval_pose("AN_DekaBase_Look_Sweep", 78)
    dn_nose = bone_fwd("Bone_Robo_Head")
    assert dn_nose.z < -0.25, f"LOOK_DOWN nose.z should be <-0.25, got {dn_nose}"

    # 2) Mega Punch R hand thrusts FORWARD (-Y!) at chest height (55 < Z < 78)
    eval_pose("AN_DekaBase_MegaPunch", 17)
    punch_hand_r = bone_tail_world("Bone_Hand_R")
    assert punch_hand_r.y < -24.0 and 54.0 < punch_hand_r.z < 78.0, f"PUNCH_IMPACT Hand_R must thrust level forward, got {punch_hand_r}"

    # 3) Finger Missile BOTH hands raised cleanly LEVEL FORWARD (-Y < -25, 58 < Z < 78!)
    eval_pose("AN_DekaBase_FingerMissile", 18)
    fm_l = bone_tail_world("Bone_Hand_L")
    fm_r = bone_tail_world("Bone_Hand_R")
    assert fm_l.y < -25.0 and fm_r.y < -25.0 and 58.0 < fm_l.z < 78.0, f"FINGER_RECOIL hands must aim level forward, got L={fm_l}, R={fm_r}"

    # 4) Volcanic Buster: arms swept WIDE-OUTWARD & BACK (|X|>28, Y>-10 -> zero door collision!) + turbine exposed (Y<-14.4!)
    eval_pose("AN_DekaBase_VolcanicBuster", 42)
    vb_l = bone_tail_world("Bone_Hand_L")
    vb_r = bone_tail_world("Bone_Hand_R")
    vb_core = bone_tail_world("Bone_Volcanic_Core")
    assert vb_l.x > 32.0 and vb_r.x < -32.0 and vb_l.y > -20.0, f"VOLC arms must clear doors wide, got L={vb_l}, R={vb_r}"
    vb_torso_y = (arm_obj.matrix_world @ arm_obj.pose.bones["Bone_Torso_Upper"].head).y
    assert (vb_core.y - vb_torso_y) < -15.5, f"VOLC turbine core must telescope proud of chest, got rel_y={vb_core.y - vb_torso_y:.2f}"

    # 5) Walk stride: L leg forward (-Y), R leg back (+Y), L knee bends naturally backward + grounded Z==0!
    eval_pose("AN_DekaBase_Walk", 1)
    thigh_l = (bone_tail_world("Bone_Leg_Upper_L") - (arm_obj.matrix_world @ arm_obj.pose.bones["Bone_Leg_Upper_L"].head)).normalized()
    shin_l  = (bone_tail_world("Bone_Leg_Lower_L") - (arm_obj.matrix_world @ arm_obj.pose.bones["Bone_Leg_Lower_L"].head)).normalized()
    walk_mz = measure_current_min_z()
    assert thigh_l.y < 0.0 and shin_l.y > thigh_l.y, f"WALK L leg must stride forward & bend knee back: thigh={thigh_l}, shin={shin_l}"
    assert -0.10 <= walk_mz <= 0.15, f"WALK must be ground-locked at Z=0, got min_z={walk_mz:.3f}"

    # 6) Automated Dual-Foot Flat Grounding Assertion across ALL 2-foot grounded physics & film poses!
    def assert_dual_foot_grounded(act_name: str, frame: int, max_lr_diff: float = 0.45):
        eval_pose(act_name, frame)
        mz = measure_current_min_z()
        mz_l = measure_bones_min_z({"Bone_Leg_Lower_L", "Bone_Foot_L"})
        mz_r = measure_bones_min_z({"Bone_Leg_Lower_R", "Bone_Foot_R"})
        diff = abs(mz_l - mz_r)
        assert -0.10 <= mz <= 0.15, f"{act_name}@{frame} floor contact failed: min_z={mz:.3f}"
        assert diff <= max_lr_diff, f"{act_name}@{frame} dual-foot imbalance: L={mz_l:.3f}m R={mz_r:.3f}m (diff={diff:.3f}m > {max_lr_diff}m)"
        return mz, mz_l, mz_r

    # 6a) Crouch / Stoop Down
    cr_mz, _, _ = assert_dual_foot_grounded("AN_DekaBase_Crouch_Inspect", 28)
    cr_nose = bone_fwd("Bone_Robo_Head")
    cr_head_z = (arm_obj.matrix_world @ arm_obj.pose.bones["Bone_Robo_Head"].head).z
    assert cr_nose.z < -0.50 and cr_head_z < 75.0, f"CROUCH check failed: nose={cr_nose}, head_z={cr_head_z:.1f}"

    # 7) Look-Up Lean-Back (skyward gaze + proud visible helmet + BOTH feet flat!)
    lu_mz, _, _ = assert_dual_foot_grounded("AN_DekaBase_LookUp_LeanBack", 28)
    lu_nose = bone_fwd("Bone_Robo_Head")
    assert lu_nose.z > 0.55, f"LOOKUP_LEAN_BACK check failed: nose={lu_nose}"

    # 8) Hit Stagger Impact (f6) & Backward Skid (f18) — BOTH feet flush on Z=0!
    assert_dual_foot_grounded("AN_DekaBase_Hit_Stagger_Back", 6, max_lr_diff=0.55)
    st_mz, st_l, st_r = assert_dual_foot_grounded("AN_DekaBase_Hit_Stagger_Back", 18, max_lr_diff=0.55)
    st_pel_y = (arm_obj.matrix_world @ arm_obj.pose.bones["Bone_Pelvis"].head).y
    assert st_pel_y > 6.5, f"HIT_STAGGER skid check failed: pel_y={st_pel_y:.1f}"

    # 9) Knockdown Fall-Back: TRUE FLAT SUPINE (BOTH backpack AND calves near Z=0, hands low beside body!) -> Grounded Push-Up -> Upright!
    eval_pose("AN_DekaBase_Knockdown_Back", 44)
    kd_head_z = (arm_obj.matrix_world @ arm_obj.pose.bones["Bone_Robo_Head"].head).z
    kd_mz = measure_current_min_z()
    kd_back_z = measure_bones_min_z({"Bone_Torso_Upper", "Bone_Anubian_Crest"})
    kd_legs_z = measure_bones_min_z({"Bone_Leg_Lower_L", "Bone_Leg_Lower_R", "Bone_Foot_L", "Bone_Foot_R"})
    kd_arms_max_z = measure_bones_max_z({"Bone_Forearm_L", "Bone_Forearm_R", "Bone_Hand_L", "Bone_Hand_R"})
    assert kd_head_z < 28.0 and -0.12 <= kd_mz <= 0.20, f"KNOCKDOWN_FLAT failed: head_z={kd_head_z:.1f}, min_z={kd_mz:.3f}"
    assert kd_back_z < 1.2 and kd_legs_z < 2.2, f"KNOCKDOWN must rest flat on BOTH backpack ({kd_back_z:.2f}m) & legs ({kd_legs_z:.2f}m)!"
    assert kd_arms_max_z < 34.0, f"KNOCKDOWN arms must rest splayed low beside torso (max_z={kd_arms_max_z:.1f}m < 34m)!"
    assert_dual_foot_grounded("AN_DekaBase_Knockdown_Back", 72, max_lr_diff=0.45)
    eval_pose("AN_DekaBase_Knockdown_Back", 96)
    rec_head_z = (arm_obj.matrix_world @ arm_obj.pose.bones["Bone_Robo_Head"].head).z
    assert rec_head_z > 77.0, f"KNOCKDOWN_RECOVER failed: head_z={rec_head_z:.1f}"

    # 10) New Film Animations Verification (Double Hammer, Hero Salute, Shoulder Cannon, Landing Heavy, Side Hit, Walk Back)
    assert_dual_foot_grounded("AN_DekaBase_Double_Hammer", 14)
    dh_l = bone_tail_world("Bone_Hand_L"); dh_r = bone_tail_world("Bone_Hand_R")
    assert dh_l.z > 82.0 and dh_r.z > 82.0, f"DOUBLE_HAMMER hoist hands must rise overhead (>82m), got L={dh_l.z:.1f}, R={dh_r.z:.1f}"
    assert_dual_foot_grounded("AN_DekaBase_Double_Hammer", 24)
    assert_dual_foot_grounded("AN_DekaBase_Hero_Salute", 26)
    hs_r = bone_tail_world("Bone_Hand_R")
    assert hs_r.z > 76.0, f"HERO_SALUTE right fist must rise high (>76m), got {hs_r}"
    assert_dual_foot_grounded("AN_DekaBase_Shoulder_Cannon", 18)
    assert_dual_foot_grounded("AN_DekaBase_Landing_Heavy", 6)
    assert_dual_foot_grounded("AN_DekaBase_Hit_Stagger_Side", 12)
    assert_dual_foot_grounded("AN_DekaBase_Brake_Skid_Stop", 15)
    assert_dual_foot_grounded("AN_DekaBase_Guard_Impact", 12)
    assert_dual_foot_grounded("AN_DekaBase_Head_Butt_Ram", 25)
    assert_dual_foot_grounded("AN_DekaBase_Catch_Rope_Throw", 20)
    assert_dual_foot_grounded("AN_DekaBase_Catch_Rope_Throw", 38)
    assert_dual_foot_grounded("AN_DekaBase_Battle_Ready_Intro", 34)
    eval_pose("AN_DekaBase_Sprint_Charge", 1)
    assert -0.10 <= measure_current_min_z() <= 0.15, "SPRINT_CHARGE must be grounded at Z=0"
    eval_pose("AN_DekaBase_Low_Sweep_Kick", 26)
    assert -0.10 <= measure_current_min_z() <= 0.15, "LOW_SWEEP_KICK anchor foot must be grounded at Z=0"
    eval_pose("AN_DekaBase_Knockdown_Side", 42)
    kds_mz = measure_current_min_z()
    kds_sh_z = measure_bones_min_z({"Bone_Shoulder_R", "Bone_Torso_Upper", "Bone_Forearm_R"})
    kds_leg_z = measure_bones_min_z({"Bone_Leg_Lower_R", "Bone_Foot_R"})
    kds_arm_z = measure_bones_max_z({"Bone_UpperArm_L", "Bone_Forearm_L", "Bone_Hand_L"})
    assert -0.12 <= kds_mz <= 0.20, f"KNOCKDOWN_SIDE floor failed: min_z={kds_mz:.3f}"
    assert kds_sh_z < 2.2 and kds_leg_z < 3.6, f"KNOCKDOWN_SIDE must rest FLAT on BOTH R-flank ({kds_sh_z:.2f}m) & R-leg ({kds_leg_z:.2f}m)!"
    assert kds_arm_z < 60.0, f"KNOCKDOWN_SIDE top L-arm must collapse with gravity (max_z={kds_arm_z:.1f}m < 60m)!"
    print(f"[Knockdown Side PASS] MinZ={kds_mz:+.2f} RFlankZ={kds_sh_z:.2f}m RLegZ={kds_leg_z:.2f}m TopArmMaxZ={kds_arm_z:.1f}m")
    eval_pose("AN_DekaBase_Walk_Back", 1)
    assert -0.10 <= measure_current_min_z() <= 0.15, "WALK_BACK must be grounded at Z=0"

    print(f"[Kinematic Verify PASS] UpZ={up_nose.z:+.2f} DnZ={dn_nose.z:+.2f} PunchR_Y={punch_hand_r.y:.1f} FingerL_Y={fm_l.y:.1f} VolcL={tuple(round(v,1) for v in vb_l)} CoreY={vb_core.y:.1f}")
    print(f"[Physics Verify PASS] WalkMZ={walk_mz:+.3f} Crouch(HeadZ={cr_head_z:.1f},MZ={cr_mz:+.3f}) LookUpLean(NoseZ={lu_nose.z:+.2f},MZ={lu_mz:+.3f}) Skid(L={st_l:+.2f},R={st_r:+.2f}) Supine(HeadZ={kd_head_z:.1f},BackZ={kd_back_z:.2f},LegsZ={kd_legs_z:.2f},ArmMaxZ={kd_arms_max_z:.1f})")
    sh_l_pos = tuple(round(v, 2) for v in arm_obj.data.bones["Bone_Muzzle_Shoulder_L"].head)
    sh_r_pos = tuple(round(v, 2) for v in arm_obj.data.bones["Bone_Muzzle_Shoulder_R"].head)
    print(f"[Film Actions PASS] DoubleHammerHoistZ={dh_l.z:.1f} HeroSaluteR_Z={hs_r.z:.1f} ShoulderMuzzles=({sh_l_pos}, {sh_r_pos}) TotalClips={len(tracks_spec)}")

    # Restore Rest Pose cleanly
    arm_obj.animation_data.action = None
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    print(f"[Animations Pass 2] Built {len(tracks_spec)} NLA tracks cleanly at 30fps (ALL assertions PASSED!)")


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    arm_obj = bpy.data.objects["Armature_DekaBase"]
    upgrade_armature_preserve_world(arm_obj)
    build_all_animations(arm_obj)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("UPGRADE_RIG_AND_TV_ANIMATIONS_PASS2_OK")


if __name__ == "__main__":
    main()
