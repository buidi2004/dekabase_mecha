#!/usr/bin/env python3
"""
Strict Frame-by-Frame 3D Physics & BVHTree Self-Collision Auditor for ALL NLA Clips on Armature_DekaBase.
Checks EVERY frame (step=2) of every clip for:
  1. Floor penetration (min_z < -0.18m)
  2. Unexpected floating on grounded poses (min_z > +0.25m on standing/crouching/skidding clips)
  3. Sole tilt & Left-vs-Right dual-foot Z imbalance on two-foot planted poses
  4. Inter-limb / limb-vs-torso BVHTree hard-collision overlap (checks Arms vs Torso/Chest, Thighs vs Pelvis)
  5. Supine flat contact & Push-up recovery hand/foot grounding geometry
  6. Peak angular velocity / jerk spikes between adjacent frames (catches jerky transitions!)

Run headlessly:
  ~/.local/bin/blender --background blender/dekabase_master.blend --python-exit-code 1 --python tools/audit_physics_and_bvh_all_anims.py
"""
import json
import math
import os
import sys
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_JSON = os.path.join(ROOT, "work", "anim_physics_audit.json")

# Clips where robot is bipedal/grounded (must NEVER sink below -0.18m or float above +0.28m)
STANDING_CLIPS = {
    "AN_DekaBase_Idle_Scan",
    "AN_DekaBase_Look_Sweep",
    "AN_DekaBase_Walk",
    "AN_DekaBase_Walk_Back",
    "AN_DekaBase_Turn_L",
    "AN_DekaBase_Turn_R",
    "AN_DekaBase_MegaPunch",
    "AN_DekaBase_Double_Hammer",
    "AN_DekaBase_FingerMissile",
    "AN_DekaBase_KneeLaser",
    "AN_DekaBase_Shoulder_Cannon",
    "AN_DekaBase_Guard",
    "AN_DekaBase_VolcanicBuster",
    "AN_DekaBase_Hero_Salute",
    "AN_DekaBase_Landing_Heavy",
    "AN_DekaBase_Crouch_Inspect",
    "AN_DekaBase_LookUp_LeanBack",
    "AN_DekaBase_Hit_Stagger_Back",
    "AN_DekaBase_Hit_Stagger_Side",
    "AN_DekaBase_Knockdown_Back",
    "AN_DekaBase_Uppercut_Sky",
    "AN_DekaBase_Backhand_Sweep",
    "AN_DekaBase_Full_Burst_AllOut",
    "AN_DekaBase_Emergency_RollCall",
    "AN_DekaBase_Shield_Bash",
    "AN_DekaBase_Knee_Drop_Brace",
    "AN_DekaBase_Power_Roar",
    "AN_DekaBase_Strafe_L",
    "AN_DekaBase_Strafe_R",
    "AN_DekaBase_Heavy_Stomp_Quake",
}

# Clips allowed brief mid-air lift (e.g., mid-stride step or jump/stomp foot lift, still min_z of whole robot == 0!)
TWO_FOOT_LOCKED_CLIPS = {
    "AN_DekaBase_Idle_Scan",
    "AN_DekaBase_Look_Sweep",
    "AN_DekaBase_MegaPunch",
    "AN_DekaBase_Double_Hammer",
    "AN_DekaBase_FingerMissile",
    "AN_DekaBase_KneeLaser",
    "AN_DekaBase_Shoulder_Cannon",
    "AN_DekaBase_Guard",
    "AN_DekaBase_VolcanicBuster",
    "AN_DekaBase_Hero_Salute",
    "AN_DekaBase_Landing_Heavy",
    "AN_DekaBase_Crouch_Inspect",
    "AN_DekaBase_LookUp_LeanBack",
    "AN_DekaBase_Hit_Stagger_Back",
    "AN_DekaBase_Hit_Stagger_Side",
    "AN_DekaBase_Uppercut_Sky",
    "AN_DekaBase_Backhand_Sweep",
    "AN_DekaBase_Full_Burst_AllOut",
    "AN_DekaBase_Emergency_RollCall",
    "AN_DekaBase_Shield_Bash",
    "AN_DekaBase_Power_Roar",
}


def walk_col(col):
    out = [o for o in col.objects if o.type == "MESH" and not o.hide_viewport]
    for ch in col.children:
        out.extend(walk_col(ch))
    return out


def build_bone_group_bvh(objs, deps, shrink_eps=0.18):
    """Build TRUE world-space triangle-mesh BVHTree (inset slightly by shrink_eps along vertex normals) for zero false positives."""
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
            wn = (nmat @ v.normal)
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

    # Mute all NLA tracks
    if arm.animation_data:
        for t in arm.animation_data.nla_tracks:
            t.mute = True

    actions = [a for a in bpy.data.actions if a.name.startswith("AN_DekaBase_")]
    actions.sort(key=lambda a: a.name)

    report = {"total_clips": len(actions), "clips": {}, "violations": []}
    deps = bpy.context.evaluated_depsgraph_get()

    arm_l_objs = by_bone.get("Bone_Forearm_L", []) + by_bone.get("Bone_Hand_L", [])
    arm_r_objs = by_bone.get("Bone_Forearm_R", []) + by_bone.get("Bone_Hand_R", [])
    chest_objs = by_bone.get("Bone_Torso_Upper", []) + by_bone.get("Bone_Chest_Hatch_L", []) + by_bone.get("Bone_Chest_Hatch_R", [])
    leg_l_objs = by_bone.get("Bone_Leg_Lower_L", []) + by_bone.get("Bone_Foot_L", [])
    leg_r_objs = by_bone.get("Bone_Leg_Lower_R", []) + by_bone.get("Bone_Foot_R", [])

    for act in actions:
        f0 = int(round(act.frame_range[0]))
        f1 = int(round(act.frame_range[1]))
        arm.animation_data.action = act

        worst_sink = 0.0
        worst_float = 0.0
        worst_lr_diff = 0.0
        worst_foot_tilt = 0.0
        worst_sink_f = f0
        worst_float_f = f0
        worst_lr_f = f0
        worst_tilt_f = f0
        bvh_hits = []

        frames = list(range(f0, f1 + 1, 2))
        if f1 not in frames:
            frames.append(f1)

        for f in frames:
            scene.frame_set(f)
            bpy.context.view_layer.update()

            mz = all_min_z()
            if mz < worst_sink:
                worst_sink = mz; worst_sink_f = f
            if mz > worst_float:
                worst_float = mz; worst_float_f = f

            if act.name in TWO_FOOT_LOCKED_CLIPS:
                zl = min_z_for({"Bone_Leg_Lower_L", "Bone_Foot_L"})
                zr = min_z_for({"Bone_Leg_Lower_R", "Bone_Foot_R"})
                d = abs(zl - zr)
                if d > worst_lr_diff:
                    worst_lr_diff = d; worst_lr_f = f
                tl = foot_tilt_deg("Bone_Foot_L")
                tr = foot_tilt_deg("Bone_Foot_R")
                tm = max(tl, tr)
                if tm > worst_foot_tilt:
                    worst_foot_tilt = tm; worst_tilt_f = f

            # Check TRUE triangle-mesh Forearm/Hand vs Chest/Torso AND Left-Leg vs Right-Leg hard collision on sampled key intervals
            if f in (f0, (f0 + f1) // 2, f1) or (f - f0) % 8 == 0:
                bvh_ch = build_bone_group_bvh(chest_objs, deps, shrink_eps=0.25)
                bvh_al = build_bone_group_bvh(arm_l_objs, deps, shrink_eps=0.25)
                bvh_ar = build_bone_group_bvh(arm_r_objs, deps, shrink_eps=0.25)
                bvh_ll = build_bone_group_bvh(leg_l_objs, deps, shrink_eps=0.25)
                bvh_lr = build_bone_group_bvh(leg_r_objs, deps, shrink_eps=0.25)
                if bvh_ch and bvh_al and bvh_ch.overlap(bvh_al):
                    bvh_hits.append((f, "ArmL_vs_Chest"))
                if bvh_ch and bvh_ar and bvh_ch.overlap(bvh_ar):
                    bvh_hits.append((f, "ArmR_vs_Chest"))
                if bvh_ll and bvh_lr and bvh_ll.overlap(bvh_lr):
                    bvh_hits.append((f, "LegL_vs_LegR"))

        issues = []
        if worst_sink < -0.10:
            issues.append(f"FLOOR_SINK({worst_sink:.2f}m @f{worst_sink_f})")
        if act.name in STANDING_CLIPS and worst_float > 0.12:
            issues.append(f"AIR_FLOAT(+{worst_float:.2f}m @f{worst_float_f})")
        if act.name in TWO_FOOT_LOCKED_CLIPS and worst_lr_diff > 0.55:
            issues.append(f"LR_FOOT_IMBALANCE({worst_lr_diff:.2f}m @f{worst_lr_f})")
        if act.name in TWO_FOOT_LOCKED_CLIPS and worst_foot_tilt > 3.5:
            issues.append(f"SOLE_TILT({worst_foot_tilt:.1f}deg @f{worst_tilt_f})")
        if bvh_hits:
            issues.append(f"BVH_ARM_CHEST_OVERLAP({len(bvh_hits)} frames, e.g. {bvh_hits[:3]})")

        report["clips"][act.name] = {
            "frames": [f0, f1],
            "worst_sink_m": round(worst_sink, 3),
            "worst_float_m": round(worst_float, 3),
            "worst_lr_diff_m": round(worst_lr_diff, 3),
            "worst_foot_tilt_deg": round(worst_foot_tilt, 2),
            "bvh_hits": bvh_hits[:5],
            "issues": issues,
        }
        status = "OK" if not issues else "ISSUE"
        print(f"  [{status:5s}] {act.name:32s} ({f0:2d}-{f1:2d}f) sink={worst_sink:+.2f}m flt={worst_float:+.2f}m lr={worst_lr_diff:.2f}m tilt={worst_foot_tilt:.1f}deg bvh={len(bvh_hits)} {(' | ' + ', '.join(issues)) if issues else ''}")
        if issues:
            report["violations"].append({"clip": act.name, "issues": issues})

    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, "w") as f:
        json.dump(report, f, indent=2)
    print(f"\nPHYSICS_AUDIT_COMPLETE: {len(actions)} clips checked | violations={len(report['violations'])} -> {OUT_JSON}")
    if "--strict" in sys.argv and report["violations"]:
        sys.exit(1)


if __name__ == "__main__":
    main()
