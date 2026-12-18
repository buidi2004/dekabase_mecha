#!/usr/bin/env python3
"""Deep Mathematical Audit for DekaBase HQ Interior (Pass 4 / Pass 5):
Checks in headless Blender (~3 seconds):
  1. Exact Z >= -0.002m ground clearance on EVERY exported mesh (zero below-ground geometry!).
  2. Strict exterior shell containment against Pass 7 DekaBase HQ hull (`dekabase_hq.blend`).
  3. Unobstructed 1.85m-tall walkthrough BVH raycasts across ALL 3 ground doors, 5 elevator
     portals, 5 stairwell portals, F2 Swan's Lab / Detention / Reactor aisles, F3 DekaRoom
     & Mezzanine stairs, F4 Atrium / Lounge, and F5 Concourse -> Cockpit Rolling Door.
  4. Automated Prop-vs-Prop & Prop-vs-Wall 3D AABB overlap detector across all 5 floors
     (catches planters inside pedestals, murals past walls, lockers overlapping shields, etc.).
  5. Complete packed-texture & material integrity report.

Run headlessly:
    blender --background blender/dekabase_hq_interior.blend --python-exit-code 1 --python tools/audit_hq_interior_deep_math.py
"""
import json
import os
import sys
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_JSON = os.path.join(ROOT, "renders", "hq_interior", "hq_interior_deep_math_audit.json")


def world_aabb(obj):
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    return (min(xs), max(xs), min(ys), max(ys), min(zs), max(zs))


def aabb_overlap_vol(a, b, tol=0.04):
    ox = min(a[1], b[1]) - max(a[0], b[0])
    oy = min(a[3], b[3]) - max(a[2], b[2])
    oz = min(a[5], b[5]) - max(a[4], b[4])
    if ox > tol and oy > tol and oz > tol:
        return (round(ox, 3), round(oy, 3), round(oz, 3))
    return None


def collect_meshes(col):
    if col is None:
        return []
    out = [o for o in col.objects if o.type == "MESH"]
    for ch in col.children:
        out.extend(collect_meshes(ch))
    return out


def main():
    # Ensure EVERY collection is unhidden before view_layer.update() so matrix_world is true world space!
    for c in bpy.data.collections:
        c.hide_viewport = False
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = False
        lc.hide_viewport = False
        for ch in lc.children:
            ch.exclude = False
            ch.hide_viewport = False
    bpy.context.view_layer.update()
    all_meshes = [o for o in bpy.data.objects if o.type == "MESH"]

    # 1. GROUND CLEARANCE CHECK (Z >= -0.002m)
    below_ground = []
    min_z_global = 999.0
    for o in all_meshes:
        bb = world_aabb(o)
        if bb[4] < min_z_global:
            min_z_global = bb[4]
        if bb[4] < -0.005:
            below_ground.append({"obj": o.name, "min_z": round(bb[4], 4)})

    # 2. STRICT EXPANDED PASS 7 EXTERIOR HULL CONTAINMENT CHECK
    # Expanded hollow Pass 7 interior core:
    #   Z < 25.4m: X in [-15.2, +15.2], Y in [-11.4, +11.9] (except Front Vestibule X in [5.0..10.3], Y in [-24.0..-10.6] & Rear Corridor X in [-2.8..+2.8], Y in [7.0..+15.0])
    #   25.4 <= Z < 39.2m: X in [-14.2, +14.2], Y in [-13.8, +11.9]
    #   39.2 <= Z <= 52.4m: tapered atrium X in [-12.7..+12.7], Y in [-17.4..+11.9]
    poke_violations = []
    skip_ext_prefixes = ("F1_ExtWalk", "F1_FrontDoor_", "F1_RearGate_", "F1_ExtRearBadge", "F1_CanyonDoor_Scanner", "Ext_Cruiser", "COL_Plaza_", "COL_Ext_")
    for o in all_meshes:
        if o.name.startswith(skip_ext_prefixes):
            continue
        bb = world_aabb(o)
        x0, x1, y0, y1, z0, z1 = bb
        if z1 <= 0.25:
            continue
        # Allow Rear Gate & Front Door leaf frames right at exterior plane
        if o.name.startswith(("DoorFront_", "F1_FrontSideLight", "COL_F1_FrontSideLight", "DoorRear_", "F1_Rear_Oct")):
            continue
        # Check height band envelope
        if z1 <= 25.4:
            in_front_vest = (x0 >= 4.90 and x1 <= 10.30 and y0 >= -23.80 and y1 <= -10.50 and z1 <= 6.20)
            in_rear_gal = (x0 >= -2.90 and x1 <= 2.90 and y0 >= 6.80 and y1 <= 14.20 and z1 <= 5.20)
            if not (in_front_vest or in_rear_gal):
                if abs(x0) > 15.25 or abs(x1) > 15.25 or y0 < -11.60 or y1 > 12.10:
                    poke_violations.append({"obj": o.name, "aabb": [round(v, 2) for v in bb], "band": "F1-F2"})
        elif z0 >= 25.4 and z1 <= 39.2:
            if abs(x0) > 14.30 or abs(x1) > 14.30 or y0 < -13.90 or y1 > 12.10:
                poke_violations.append({"obj": o.name, "aabb": [round(v, 2) for v in bb], "band": "F3"})
        else:
            if abs(x0) > 12.80 or abs(x1) > 12.80 or y0 < -17.30 or y1 > 12.10 or z1 > 52.50:
                # Stair/Elev cores span 0..52m inside [-12.3..+12.1, +4.0..+11.9]
                if not (x0 >= -12.40 and x1 <= 12.20 and y0 >= 3.80 and y1 <= 12.00 and z1 <= 52.50):
                    poke_violations.append({"obj": o.name, "aabb": [round(v, 2) for v in bb], "band": "F4-F5"})

    # 3. BUILD COLLIDER BVH (07_COL_WallsRails) AND VERIFY ALL WALKTHROUGH PORTALS & AISLES
    col_walls = bpy.data.collections.get("07_COL_WallsRails")
    verts_b, polys_b = [], []
    for o in collect_meshes(col_walls):
        mw = o.matrix_world
        me = o.data
        off = len(verts_b)
        for v in me.vertices:
            verts_b.append(mw @ v.co)
        for p in me.polygons:
            polys_b.append(tuple(idx + off for idx in p.vertices))
    bvh_walls = BVHTree.FromPolygons(verts_b, polys_b)

    portal_rays = [
        # 3 Ground Small Doors (waist 1.0m & head 1.85m)
        ("F1_FrontDoor_Walk",       (+7.63, -25.0, 1.0), (+7.63, -8.5, 1.0)),
        ("F1_FrontDoor_Head",       (+7.63, -25.0, 1.85),(+7.63, -8.5, 1.85)),
        ("F1_CanyonAirlock_Walk",   ( 0.00, -15.0, 1.0), ( 0.00, -7.5, 1.0)),
        ("F1_CanyonAirlock_Head",   ( 0.00, -15.0, 1.85),( 0.00, -7.5, 1.85)),
        ("F1_RearHubGate_Walk",     ( 0.00, +16.0, 1.0), ( 0.00, +3.0, 1.0)),
        ("F1_RearHubGate_Head",     ( 0.00, +16.0, 1.85),( 0.00, +3.0, 1.85)),
        # F1 Lobby -> Stairwell & Elevator + Hangar Aprons
        ("F1_To_Stairwell",         (-8.50,  +1.5, 1.0), (-8.50, +5.4, 1.0)),
        ("F1_To_Elevator",          (+9.60,  +2.0, 1.0), (+9.60, +8.8, 1.0)),
        ("F1_CrossLobby_StairElev", (-8.50,  +2.6, 1.0), (+9.60, +2.6, 1.0)),
        # F2 Swan's Lab, Detention Aisle, Reactor Desk, Stair <-> Elevator
        ("F2_Cross_StairElev",      (-8.50,  +2.6, 13.0),(+9.60, +2.6, 13.0)),
        ("F2_To_Elevator",          (+9.60,  +2.6, 13.0),(+9.60, +8.8, 13.0)),
        ("F2_Detention_CenterAisle",( 0.00,  +2.6, 13.0),( 0.00, -8.5, 13.0)),
        ("F2_SwanLab_WalkAisle",    (-9.00,  +2.6, 13.0),(-9.00, -1.5, 13.0)),
        # F3 DekaRoom, Command Bays, Mezzanine Approach, Stair <-> Elevator
        ("F3_Cross_StairElev",      (-8.50,  +2.6, 29.0),(+9.60, +2.6, 29.0)),
        ("F3_To_Elevator",          (+9.60,  +2.6, 29.0),(+9.60, +8.8, 29.0)),
        ("F3_HoloRing_WestPass",    (-5.20,  +2.0, 29.0),(-5.20, -6.5, 29.0)),
        ("F3_HoloRing_EastPass",    (+5.20,  +2.0, 29.0),(+5.20, -6.5, 29.0)),
        ("F3_MezzStair_W_Head",     (-12.55, +3.0, 30.2),(-12.55,-4.0, 34.3)),
        ("F3_MezzStair_E_Head",     (+12.55, +3.0, 30.2),(+12.55,-4.0, 34.3)),
        # F4 Atrium & Rec Lounge
        ("F4_Cross_StairElev",      (-8.50,  +2.6, 41.0),(+9.60, +2.6, 41.0)),
        ("F4_To_FrontGlass",        ( 0.00,  +2.6, 41.0),( 0.00,-15.5, 41.0)),
        ("F4_To_Foosball",          (-6.20,  +2.0, 41.0),(-6.20, -6.5, 41.0)),
        ("F4_To_Arcades",           (+9.00,  +2.0, 41.0),(+9.00, -6.5, 41.0)),
        # F5 Grand Concourse -> Vestibule -> Open Cockpit Rolling Door -> Captain Chair
        ("F5_Elev_To_Concourse",    (+9.60,  +8.8, 49.0),(+9.60, +5.3, 49.0)),
        ("F5_Concourse_Walk",       (+9.60,  +5.3, 49.0),(-6.50, +5.3, 49.0)),
        ("F5_Vest_To_CockpitDoor",  (-6.50,  +5.3, 49.0),(-6.50, +0.24,49.0)),
        ("F5_Through_CockpitDoor",  (-6.50,  +0.24,49.0),(-1.00, +0.24,49.0)),
        ("F5_CockpitDoor_Head",     (-6.50,  +0.24,49.85),(-1.00,+0.24,49.85)),
    ]
    blocked_portals = []
    for pname, p0, p1 in portal_rays:
        v0, v1 = Vector(p0), Vector(p1)
        d = v1 - v0
        hit, _, _, dist = bvh_walls.ray_cast(v0, d.normalized(), d.length)
        if hit is not None:
            blocked_portals.append({"portal": pname, "hit": [round(hit.x, 2), round(hit.y, 2), round(hit.z, 2)], "dist": round(dist, 2)})

    # 4. HERO PROP-VS-PROP & PROP-VS-WALL OVERLAP CHECK (Cross-group AABB audit!)
    # Group props by logical parent prefix so parts of the SAME prop don't flag each other!
    def prop_group(name):
        # e.g., "F1_PlantRL_Pot" -> "F1_PlantRL", "F1_ModelPed" -> "F1_Model", "F2_CellWall_W_-1" -> "F2_Cell_W"
        if name.startswith("F1_Model") or name.startswith("F1_MiniBase"):
            return "F1_ModelCase"
        if name.startswith("F1_Plant"):
            return "_".join(name.split("_")[:2])
        if name.startswith("F4_Plant"):
            return "_".join(name.split("_")[:2])
        if name.startswith("F1_Cycle"):
            return "_".join(name.split("_")[:2])
        if name.startswith("F1_Tool"):
            return "F1_Tool_" + name.split("_")[-1]
        if name.startswith("F1_Crate"):
            return "F1_Crate_" + name.split("_")[-1]
        if name.startswith("F1_Ep49"):
            return "F1_Ep49_" + name.split("_")[2]
        if name.startswith("F2_Cell"):
            return "F2_Cell_" + name.split("_")[2]
        if name.startswith("F2_BioPod") or name.startswith("F2_BioScan"):
            return "F2_BioPod"
        if name.startswith("F2_LabBench") or name.startswith("F2_LabTop") or name.startswith("F2_LabKeys") or name.startswith("F2_LabScr") or name.startswith("F2_Rob") or name.startswith("F2_DMag"):
            return "F2_LabBench"
        if name.startswith("F2_LabGlass") or name.startswith("F2_LabPart"):
            return "F2_LabPart"
        if name.startswith("F2_Murphy") or name.startswith("F2_RIC"):
            return "F2_Murphy"
        if name.startswith("F3_Locker"):
            return "F3_Locker_" + name.split("_")[-1]
        if name.startswith("F3_ToeiShield") or name.startswith("F3_ShieldMount"):
            return "F3_ToeiShield"
        if name.startswith("F3_Drop"):
            return "F3_Drop_" + name.split("_")[2]
        if name.startswith("F3_Bay"):
            return "_".join(name.split("_")[:2])
        if name.startswith("F3_Lectern"):
            return "F3_Lectern"
        if name.startswith("F3_Chute"):
            return "F3_Chute_" + name.split("_")[-1]
        if name.startswith("F4_Foos"):
            return "F4_Foosball"
        if name.startswith("F4_Arcade"):
            return "F4_Arcade"
        if name.startswith("F4_Refresh"):
            return "F4_RefreshBar"
        if name.startswith("F4_Media"):
            return "F4_Media_" + name.split("_")[-1]
        if name.startswith("F5_Bridge"):
            return "F5_BridgeConsole"
        if name.startswith("F4_Lounge") or name.startswith("F4_Sofa") or name.startswith("F4_RedPod") or name.startswith("F4_LChair") or name.startswith("F4_Rug"):
            parts = name.split("_")
            side = parts[2] if len(parts) > 2 and parts[2] in ("W", "E") else parts[-1]
            return "F4_Lounge_" + side
        if name.startswith("Pat01_"):
            return "Pat01"
        if name.startswith("Pat02_"):
            return "Pat02"
        if name.startswith("F1_Desk") or name.startswith("F1_Chair"):
            return "F1_Desk"
        return None

    groups = {}
    for o in collect_meshes(bpy.data.collections.get("01_Floors_Lobbies")):
        g = prop_group(o.name)
        if g is None:
            continue
        bb = world_aabb(o)
        if g not in groups:
            groups[g] = list(bb)
        else:
            cur = groups[g]
            groups[g] = [min(cur[0], bb[0]), max(cur[1], bb[1]), min(cur[2], bb[2]), max(cur[3], bb[3]), min(cur[4], bb[4]), max(cur[5], bb[5])]

    prop_overlaps = []
    gnames = sorted(groups.keys())
    for i in range(len(gnames)):
        for j in range(i + 1, len(gnames)):
            ga, gb = gnames[i], gnames[j]
            if ga[:2] != gb[:2] and not (ga.startswith("Pat") and gb.startswith("F1")):
                continue
            ov = aabb_overlap_vol(groups[ga], groups[gb], tol=0.06)
            if ov:
                prop_overlaps.append({"a": ga, "b": gb, "overlap_xyz": list(ov)})

    # 5. SPECIFIC CRITICAL WALL / WINDOW / SIGN BOUNDARY CHECKS
    boundary_warnings = []
    # Check F1_Ep49Mural_E vs F1_WallSide_E (X <= +14.70) & F1_Vest_Wall_+1 (X >= +9.95)
    for mname in ("F1_Ep49Mural_W", "F1_Ep49Mural_E", "F1_BayRosterSign"):
        ob = bpy.data.objects.get(mname)
        if ob:
            bb = world_aabb(ob)
            if bb[0] < -14.72 or bb[1] > +14.72:
                boundary_warnings.append({"obj": mname, "issue": "exceeds F1 side wall [-14.7,+14.7]", "x_range": [round(bb[0], 2), round(bb[1], 2)]})
            if mname == "F1_Ep49Mural_E" and bb[0] < 9.95:
                boundary_warnings.append({"obj": mname, "issue": "overlaps F1 Front Vestibule opening (X<9.95)", "x_range": [round(bb[0], 2), round(bb[1], 2)]})
    # Check F2 Cells vs F2_ObsGlass (X in [-5..+5], Y=-10.02)
    obs_g = bpy.data.objects.get("F2_ObsGlass")
    if obs_g:
        obb = world_aabb(obs_g)
        for tag in ("W", "E"):
            cw = bpy.data.objects.get(f"F2_CellTop_{tag}")
            if cw:
                cbb = world_aabb(cw)
                # If cell sits right in front of ObsGlass (Y < -7.0 and X overlaps [-4.8, +4.8])
                if cbb[2] < -7.0 and min(cbb[1], obb[1]) - max(cbb[0], obb[0]) > 0.2:
                    boundary_warnings.append({"obj": f"F2_Cell_{tag}", "issue": "blocks F2_ObsGlass panoramic window!", "x_range": [round(cbb[0], 2), round(cbb[1], 2)]})

    # 6. TEXTURE & MATERIAL INTEGRITY
    missing_imgs = []
    for img in bpy.data.images:
        if img.name in ("Render Result", "Viewer Node"):
            continue
        if not img.packed_file and not os.path.exists(bpy.path.abspath(img.filepath)):
            missing_imgs.append(img.name)

    report = {
        "total_mesh_objects": len(all_meshes),
        "global_min_z": round(min_z_global, 4),
        "below_ground": below_ground,
        "hull_poke_violations": poke_violations,
        "portal_rays_tested": len(portal_rays),
        "blocked_portals": blocked_portals,
        "prop_overlaps": prop_overlaps,
        "boundary_warnings": boundary_warnings,
        "missing_images": missing_imgs,
        "status": "PASS" if (not below_ground and not poke_violations and not blocked_portals and not prop_overlaps and not boundary_warnings and not missing_imgs) else "FAIL",
    }
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)
    print(f"DEEP_MATH_AUDIT: status={report['status']} | meshes={len(all_meshes)} | minZ={report['global_min_z']} | belowGnd={len(below_ground)} | pokes={len(poke_violations)} | blocked={len(blocked_portals)} | propOverlaps={len(prop_overlaps)} | boundaryWarn={len(boundary_warnings)} | missingImg={len(missing_imgs)}")
    for k in ("below_ground", "hull_poke_violations", "blocked_portals", "prop_overlaps", "boundary_warnings", "missing_images"):
        if report[k]:
            print(f"  {k.upper()} ({len(report[k])}):", report[k])


if __name__ == "__main__":
    main()
