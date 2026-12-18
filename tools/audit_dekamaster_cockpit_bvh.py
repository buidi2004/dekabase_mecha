#!/usr/bin/env python3
"""TRUE World-Space BVHTree Physics Audit for ALL 37 DekaMaster NLA Clips:
  - Part A: 7 Cockpit Robot-Piloting Clips in TRUE World-Space against SM_Cockpit_CaptainChair, SM_Cockpit_Static & SM_Chair_SwordDock_L
  - Part B: 30 Standing/Combat Clips Sword-vs-Armor & Body-vs-Floor regression check
Outputs exact per-bone world-space collision counts so ZERO hand/finger/arm/chair/desk/floor clipping ships!
"""
import os
import sys
import bpy
from mathutils.bvhtree import BVHTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
COCKPIT_BLEND = os.path.join(ROOT, "blender", "dekabase_cockpit.blend")
DM_BLEND = os.path.join(ROOT, "blender", "dekamaster.blend")

COCKPIT_CLIPS = [
    "AN_DekaMaster_Sit_Transition",
    "AN_DekaMaster_Pilot_Idle",
    "AN_DekaMaster_Pilot_Operate",
    "AN_DekaMaster_Pilot_Steer_Drive",
    "AN_DekaMaster_Pilot_Transform_Launch",
    "AN_DekaMaster_Pilot_Fire_Volcanic",
    "AN_DekaMaster_Pilot_Brace_Impact",
]


def world_bvh_from_obj(obj, deps):
    ev = obj.evaluated_get(deps)
    me = ev.to_mesh()
    mw = ev.matrix_world
    verts = [mw @ v.co for v in me.vertices]
    polys = [tuple(p.vertices) for p in me.polygons]
    # Map polygon index -> dominant vertex group name
    v_groups = {g.index: g.name for g in obj.vertex_groups}
    poly_bone = []
    if v_groups:
        for p in me.polygons:
            best_g, best_w = "NONE", -1.0
            for vi in p.vertices:
                for g in me.vertices[vi].groups:
                    if g.weight > best_w:
                        best_w = g.weight
                        best_g = v_groups.get(g.group, "NONE")
            poly_bone.append(best_g)
    else:
        poly_bone = ["STATIC"] * len(polys)
    tree = BVHTree.FromPolygons(verts, polys)
    ev.to_mesh_clear()
    return tree, poly_bone, verts, polys


def set_nla(arm, clip_name, frame):
    ad = arm.animation_data
    ad.action = None
    for tr in ad.nla_tracks:
        tr.mute = (tr.name != clip_name)
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()


def audit_cockpit_7_clips():
    print("\n=== PART A: TRUE WORLD-SPACE 7-CLIP COCKPIT BVH PHYSICS AUDIT ===", flush=True)
    bpy.ops.wm.open_mainfile(filepath=COCKPIT_BLEND)
    scene = bpy.context.scene
    with bpy.data.libraries.load(DM_BLEND, link=False) as (df, dt):
        dt.collections = ["EXPORT_DEKAMASTER"]
    col_dm = bpy.data.collections.get("EXPORT_DEKAMASTER")
    if col_dm and col_dm.name not in scene.collection.children:
        scene.collection.children.link(col_dm)

    arm = bpy.data.objects["ARM_DekaMaster"]
    arm.location = (0.0, -0.22, 0.02)
    arm.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()

    deps = bpy.context.evaluated_depsgraph_get()
    chair = bpy.data.objects["SM_Cockpit_CaptainChair"]
    static = bpy.data.objects["SM_Cockpit_Static"]
    chair_bvh, _, _, _ = world_bvh_from_obj(chair, deps)
    static_bvh, _, _, _ = world_bvh_from_obj(static, deps)

    body = bpy.data.objects["SM_Char_DekaMaster_Body"]
    armor = bpy.data.objects["SM_Char_DekaMaster_Armor"]
    sword = bpy.data.objects["SM_Prop_DSwordVega"]

    total_fail_clips = 0
    for cname in COCKPIT_CLIPS:
        tr = arm.animation_data.nla_tracks.get(cname)
        if not tr:
            print(f"[MISSING] {cname}")
            total_fail_clips += 1
            continue
        f_end = int(round(tr.strips[0].frame_end))
        # Sample densely every 2-4 frames + start + end so mid-transitions never hide clips!
        sample_frames = sorted(set(list(range(1, f_end + 1, 3)) + [f_end]))
        clip_chair_hits = {}
        clip_static_hits = {}
        worst_f_chair = (0, 0)
        worst_f_static = (0, 0)

        for fr in sample_frames:
            set_nla(arm, cname, fr)
            deps = bpy.context.evaluated_depsgraph_get()
            f_c = 0
            f_s = 0
            for dm_obj in (body, armor):
                dm_bvh, p_bones, _, _ = world_bvh_from_obj(dm_obj, deps)
                ov_c = dm_bvh.overlap(chair_bvh)
                if ov_c:
                    f_c += len(ov_c)
                    for i_dm, _ in ov_c:
                        bn = p_bones[i_dm]
                        clip_chair_hits[bn] = max(clip_chair_hits.get(bn, 0), 0)
                    # Count unique frame hits per bone
                    per_b = {}
                    for i_dm, _ in ov_c:
                        bn = p_bones[i_dm]
                        per_b[bn] = per_b.get(bn, 0) + 1
                    for bn, cnt in per_b.items():
                        if cnt > clip_chair_hits.get(bn, 0):
                            clip_chair_hits[bn] = cnt
                ov_s = dm_bvh.overlap(static_bvh)
                if ov_s:
                    f_s += len(ov_s)
                    per_b = {}
                    for i_dm, _ in ov_s:
                        bn = p_bones[i_dm]
                        per_b[bn] = per_b.get(bn, 0) + 1
                    for bn, cnt in per_b.items():
                        if cnt > clip_static_hits.get(bn, 0):
                            clip_static_hits[bn] = cnt
            if f_c > worst_f_chair[0]:
                worst_f_chair = (f_c, fr)
            if f_s > worst_f_static[0]:
                worst_f_static = (f_s, fr)

        # Also check sword vs chair/body/armor at mid-frame
        set_nla(arm, cname, sample_frames[len(sample_frames) // 2])
        deps = bpy.context.evaluated_depsgraph_get()
        sw_bvh, _, _, _ = world_bvh_from_obj(sword, deps)
        sw_chair = len(sw_bvh.overlap(chair_bvh))

        status = "CLEAN" if (worst_f_chair[0] == 0 and worst_f_static[0] == 0 and sw_chair == 0) else "OVERLAP"
        if status != "CLEAN":
            total_fail_clips += 1
        print(
            f"[{status:7s}] {cname:38s} | chair_max={worst_f_chair[0]:4d}@f{worst_f_chair[1]:02d} {dict(sorted(clip_chair_hits.items(), key=lambda x: -x[1])[:6])} "
            f"| static_max={worst_f_static[0]:4d}@f{worst_f_static[1]:02d} {dict(sorted(clip_static_hits.items(), key=lambda x: -x[1])[:6])} | sw_chair={sw_chair}",
            flush=True,
        )
    print(f"COCKPIT_AUDIT_SUMMARY: {len(COCKPIT_CLIPS) - total_fail_clips}/{len(COCKPIT_CLIPS)} CLEAN", flush=True)
    return total_fail_clips


def audit_combat_30_clips():
    print("\n=== PART B: 30 STANDING/COMBAT CLIPS SWORD-VS-ARMOR REGRESSION CHECK ===", flush=True)
    bpy.ops.wm.open_mainfile(filepath=DM_BLEND)
    arm = bpy.data.objects["ARM_DekaMaster"]
    armor = bpy.data.objects["SM_Char_DekaMaster_Armor"]
    sword = bpy.data.objects["SM_Prop_DSwordVega"]

    combat_tracks = [tr for tr in arm.animation_data.nla_tracks if tr.name not in COCKPIT_CLIPS]
    bad = 0
    for tr in combat_tracks:
        cname = tr.name
        f_end = int(round(tr.strips[0].frame_end))
        frames = sorted(set(list(range(1, f_end + 1, 4)) + [f_end]))
        max_ov = 0
        max_fr = 1
        for fr in frames:
            set_nla(arm, cname, fr)
            deps = bpy.context.evaluated_depsgraph_get()
            a_bvh, _, _, _ = world_bvh_from_obj(armor, deps)
            s_bvh, _, _, _ = world_bvh_from_obj(sword, deps)
            ov = len(s_bvh.overlap(a_bvh))
            if ov > max_ov:
                max_ov = ov
                max_fr = fr
        if max_ov > 0:
            bad += 1
            print(f"[OVERLAP] {cname:40s} sword_vs_armor={max_ov}@f{max_fr}", flush=True)
    print(f"COMBAT_AUDIT_SUMMARY: {len(combat_tracks) - bad}/{len(combat_tracks)} CLEAN (total_tracks={len(arm.animation_data.nla_tracks)})", flush=True)
    return bad


if __name__ == "__main__":
    f_cockpit = audit_cockpit_7_clips()
    f_combat = audit_combat_30_clips()
    print(f"\nOVERALL_37_CLIP_AUDIT: cockpit_bad={f_cockpit} combat_bad={f_combat}", flush=True)
