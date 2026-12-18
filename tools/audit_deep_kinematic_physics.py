#!/usr/bin/env python3
"""
DEEP 3D KINEMATIC & PHYSICS AUDITOR (All-Pair Mesh BVHTree + Loop Wrap + Angular Jerk + Stride/CoM):
Checks EVERY bipedal clip in blender/dekabase_master.blend for:
  1. Floor sink / air float on EVERY integer frame (step=1!)
  2. Sole tilt & Left-vs-Right dual-foot Z imbalance on two-foot stances
  3. ALL-PAIR true triangle-mesh BVHTree collisions:
     - ArmL/ArmR vs Chest/Torso
     - ArmL vs LegL, ArmR vs LegR (arms/hands clipping thighs/knees/wings!)
     - LegL vs LegR (inner leg tower interpenetration!)
     - Head vs Shoulders (Anubian head/ears clipping shoulder armor!)
     - Chest_Hatch_L vs ArmL, Chest_Hatch_R vs ArmR (open ±88° doors clipping arms!)
  4. Loop wrap continuity (first frame vs last frame pose delta on looping clips!)
  5. Peak bone angular velocity (deg/frame) catching unnatural snaps/jerks!
  6. Physical stride distance (m/cycle) on Walk / Walk_Back / Sprint / Strafe for zero-skate Godot speed matching!

Run headlessly:
  ~/.local/bin/blender --background blender/dekabase_master.blend --python-exit-code 1 --python tools/audit_deep_kinematic_physics.py
"""
import json
import math
import os
import sys
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_JSON = os.path.join(ROOT, "work", "deep_physics_audit.json")

LOOP_CLIPS = {
    "AN_DekaBase_Idle_Scan",
    "AN_DekaBase_Look_Sweep",
    "AN_DekaBase_Walk",
    "AN_DekaBase_Walk_Back",
    "AN_DekaBase_Sprint_Charge",
    "AN_DekaBase_Turn_L",
    "AN_DekaBase_Turn_R",
    "AN_DekaBase_Strafe_L",
    "AN_DekaBase_Strafe_R",
}

SINGLE_LEG_OR_FALL_CLIPS = {
    "AN_DekaBase_Walk",
    "AN_DekaBase_Walk_Back",
    "AN_DekaBase_Sprint_Charge",
    "AN_DekaBase_Turn_L",
    "AN_DekaBase_Turn_R",
    "AN_DekaBase_Strafe_L",
    "AN_DekaBase_Strafe_R",
    "AN_DekaBase_Heavy_Stomp_Quake",
    "AN_DekaBase_Low_Sweep_Kick",
    "AN_DekaBase_Knockdown_Back",
    "AN_DekaBase_Knockdown_Side",
    "AN_DekaBase_Knee_Drop_Brace",
}


def walk_col(col):
    out = [o for o in col.objects if o.type == "MESH" and not o.hide_viewport]
    for ch in col.children:
        out.extend(walk_col(ch))
    return out


def build_mesh_bvh(objs, deps, shrink_eps=0.25):
    verts = []
    polys = []
    for o in objs:
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        if not me or len(me.polygons) == 0:
            eo.to_mesh_clear()
            continue
        mw = o.matrix_world
        nmat = mw.to_3x3().inverted_safe().transposed()
        base = len(verts)
        for v in me.vertices:
            wn = nmat @ v.normal
            if wn.length > 1e-6:
                wn.normalize()
            verts.append((mw @ v.co) - wn * shrink_eps)
        for p in me.polygons:
            if len(p.vertices) >= 3:
                v0 = base + p.vertices[0]
                for i in range(1, len(p.vertices) - 1):
                    polys.append((v0, base + p.vertices[i], base + p.vertices[i + 1]))
        eo.to_mesh_clear()
    if not polys:
        return None
    return BVHTree.FromPolygons(verts, polys)


def main():
    scene = bpy.context.scene
    arm = bpy.data.objects["Armature_DekaBase"]
    col_robo = bpy.data.collections["02_DekaBase_Robo"]
    robo_meshes = walk_col(col_robo)

    by_bone = {}
    for o in robo_meshes:
        if o.parent == arm and o.parent_bone:
            by_bone.setdefault(o.parent_bone, []).append(o)

    def min_z_for(bone_names):
        mz = 1e9
        for bn in bone_names:
            for o in by_bone.get(bn, ()):
                mw = o.matrix_world
                for c in o.bound_box:
                    z = (mw @ Vector(c)).z
                    if z < mz:
                        mz = z
        return mz if mz < 1e8 else 0.0

    def all_min_z():
        mz = 1e9
        for o in robo_meshes:
            mw = o.matrix_world
            for c in o.bound_box:
                z = (mw @ Vector(c)).z
                if z < mz:
                    mz = z
        return mz

    def foot_tilt_deg(bname):
        pb = arm.pose.bones[bname]
        m_delta = (arm.matrix_world @ pb.matrix).to_3x3() @ (arm.matrix_world @ pb.bone.matrix_local).to_3x3().inverted()
        up = (m_delta @ Vector((0.0, 0.0, 1.0))).normalized()
        return math.degrees(math.acos(max(-1.0, min(1.0, up.z))))

    if arm.animation_data:
        for t in arm.animation_data.nla_tracks:
            t.mute = True

    actions = sorted([a for a in bpy.data.actions if a.name.startswith("AN_DekaBase_")], key=lambda a: a.name)
    deps = bpy.context.evaluated_depsgraph_get()

    groups = {
        "ArmL":   by_bone.get("Bone_Forearm_L", []) + by_bone.get("Bone_Hand_L", []),
        "ArmR":   by_bone.get("Bone_Forearm_R", []) + by_bone.get("Bone_Hand_R", []),
        "Chest":  by_bone.get("Bone_Torso_Upper", []),
        "HatchL": by_bone.get("Bone_Chest_Hatch_L", []),
        "HatchR": by_bone.get("Bone_Chest_Hatch_R", []),
        "LegL":   by_bone.get("Bone_Leg_Lower_L", []) + by_bone.get("Bone_Foot_L", []) + by_bone.get("Bone_Knee_Cannon_L", []),
        "LegR":   by_bone.get("Bone_Leg_Lower_R", []) + by_bone.get("Bone_Foot_R", []) + by_bone.get("Bone_Knee_Cannon_R", []),
        "Head":   by_bone.get("Bone_Robo_Head", []),
        "ShL":    by_bone.get("Bone_Shoulder_L", []),
        "ShR":    by_bone.get("Bone_Shoulder_R", []),
    }
    collision_pairs = [
        ("ArmL", "Chest",  0.25),
        ("ArmR", "Chest",  0.25),
        ("ArmL", "HatchL", 0.25),
        ("ArmR", "HatchR", 0.25),
        ("ArmL", "LegL",   0.30),
        ("ArmR", "LegR",   0.30),
        ("LegL", "LegR",   0.30),
        ("Head", "ShL",    0.25),
        ("Head", "ShR",    0.25),
    ]

    key_bones = [
        "Bone_Pelvis", "Bone_Waist", "Bone_Robo_Head",
        "Bone_UpperArm_L", "Bone_UpperArm_R",
        "Bone_Leg_Upper_L", "Bone_Leg_Upper_R",
        "Bone_Leg_Lower_L", "Bone_Leg_Lower_R",
    ]

    report = {"total_clips": len(actions), "clips": {}, "violations": [], "stride_metrics": {}}

    for act in actions:
        f0 = int(round(act.frame_range[0]))
        f1 = int(round(act.frame_range[1]))
        arm.animation_data.action = act

        worst_sink = 0.0; worst_float = 0.0; worst_lr = 0.0; worst_tilt = 0.0
        worst_ang_vel = 0.0; worst_ang_bone = ""; worst_ang_f = f0
        bvh_hits = []
        prev_quats = None
        first_quats = None
        foot_l_ys = []; foot_r_ys = []; foot_l_xs = []; foot_r_xs = []

        for f in range(f0, f1 + 1):
            scene.frame_set(f)
            bpy.context.view_layer.update()

            mz = all_min_z()
            if mz < worst_sink: worst_sink = mz
            if mz > worst_float: worst_float = mz

            if act.name not in SINGLE_LEG_OR_FALL_CLIPS:
                zl = min_z_for({"Bone_Leg_Lower_L", "Bone_Foot_L"})
                zr = min_z_for({"Bone_Leg_Lower_R", "Bone_Foot_R"})
                worst_lr = max(worst_lr, abs(zl - zr))
                worst_tilt = max(worst_tilt, foot_tilt_deg("Bone_Foot_L"), foot_tilt_deg("Bone_Foot_R"))

            # Angular velocity check across key articulated bones (deg/frame)
            cur_quats = {}
            for bn in key_bones:
                pb = arm.pose.bones[bn]
                cur_quats[bn] = pb.matrix_basis.to_quaternion()
            if first_quats is None:
                first_quats = cur_quats
            if prev_quats is not None:
                for bn, q in cur_quats.items():
                    ang = math.degrees(q.rotation_difference(prev_quats[bn]).angle)
                    if ang > worst_ang_vel:
                        worst_ang_vel = ang; worst_ang_bone = bn; worst_ang_f = f
            prev_quats = cur_quats

            # Track foot positions for physical stride-length telemetry
            fl_w = arm.matrix_world @ arm.pose.bones["Bone_Foot_L"].head
            fr_w = arm.matrix_world @ arm.pose.bones["Bone_Foot_R"].head
            foot_l_ys.append(fl_w.y); foot_r_ys.append(fr_w.y)
            foot_l_xs.append(fl_w.x); foot_r_xs.append(fr_w.x)

            # All-pair true triangle-mesh BVH check every 4 frames + midpoint + endpoints
            if f in (f0, (f0 + f1) // 2, f1) or (f - f0) % 4 == 0:
                bvhs = {}
                for g1, g2, eps in collision_pairs:
                    k1 = (g1, eps); k2 = (g2, eps)
                    if k1 not in bvhs: bvhs[k1] = build_mesh_bvh(groups[g1], deps, shrink_eps=eps)
                    if k2 not in bvhs: bvhs[k2] = build_mesh_bvh(groups[g2], deps, shrink_eps=eps)
                    if bvhs[k1] and bvhs[k2] and bvhs[k1].overlap(bvhs[k2]):
                        bvh_hits.append((f, f"{g1}_vs_{g2}"))

        # Loop wrap seam error (first frame vs last frame)
        wrap_err_deg = 0.0
        if act.name in LOOP_CLIPS and first_quats and prev_quats:
            for bn in key_bones:
                wrap_err_deg = max(wrap_err_deg, math.degrees(first_quats[bn].rotation_difference(prev_quats[bn]).angle))

        # Physical stride measurement for locomotion clips (symmetric BOTH feet!)
        if act.name in ("AN_DekaBase_Walk", "AN_DekaBase_Walk_Back", "AN_DekaBase_Sprint_Charge", "AN_DekaBase_Strafe_L", "AN_DekaBase_Strafe_R"):
            span_y = max(max(foot_l_ys) - min(foot_l_ys), max(foot_r_ys) - min(foot_r_ys))
            span_x = max(max(foot_l_xs) - min(foot_l_xs), max(foot_r_xs) - min(foot_r_xs))
            dur_s = (f1 - f0) / 30.0
            # Full cycle = 2 steps = 2 * leading-foot excursion
            cycle_m = round(2.0 * max(span_y, span_x), 2)
            nat_kmh = round((cycle_m / max(dur_s, 0.1)) * 3.6, 1)
            report["stride_metrics"][act.name] = {"cycle_m": cycle_m, "dur_s": round(dur_s, 2), "natural_kmh": nat_kmh}

        issues = []
        if worst_sink < -0.08: issues.append(f"FLOOR_SINK({worst_sink:.2f}m)")
        if worst_float > 0.10: issues.append(f"AIR_FLOAT(+{worst_float:.2f}m)")
        if act.name not in SINGLE_LEG_OR_FALL_CLIPS and worst_lr > 0.45: issues.append(f"LR_DIFF({worst_lr:.2f}m)")
        if act.name not in SINGLE_LEG_OR_FALL_CLIPS and worst_tilt > 3.5: issues.append(f"SOLE_TILT({worst_tilt:.1f}deg)")
        if wrap_err_deg > 1.0: issues.append(f"LOOP_SEAM({wrap_err_deg:.1f}deg)")
        if worst_ang_vel > 22.0: issues.append(f"JERK({worst_ang_vel:.1f}deg/f {worst_ang_bone}@f{worst_ang_f})")
        if bvh_hits: issues.append(f"BVH_COLLISION({len(bvh_hits)}: {bvh_hits[:3]})")

        report["clips"][act.name] = {
            "frames": [f0, f1],
            "sink_m": round(worst_sink, 3),
            "float_m": round(worst_float, 3),
            "lr_diff_m": round(worst_lr, 3),
            "sole_tilt_deg": round(worst_tilt, 2),
            "peak_ang_vel_deg_f": round(worst_ang_vel, 1),
            "wrap_err_deg": round(wrap_err_deg, 2),
            "bvh_hits": bvh_hits[:6],
            "issues": issues,
        }
        st = "OK" if not issues else "ISSUE"
        print(f"  [{st:5s}] {act.name:32s} sink={worst_sink:+.2f} flt={worst_float:+.2f} lr={worst_lr:.2f} tilt={worst_tilt:4.1f} vel={worst_ang_vel:4.1f} wrap={wrap_err_deg:3.1f} bvh={len(bvh_hits)} {(' | ' + ', '.join(issues)) if issues else ''}")
        if issues:
            report["violations"].append({"clip": act.name, "issues": issues})

    print("STRIDE_METRICS:", json.dumps(report["stride_metrics"]))
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, "w") as f:
        json.dump(report, f, indent=2)
    print(f"DEEP_PHYSICS_AUDIT_COMPLETE: {len(actions)} clips | violations={len(report['violations'])} -> {OUT_JSON}")
    if "--strict" in sys.argv and report["violations"]:
        sys.exit(1)


if __name__ == "__main__":
    main()
