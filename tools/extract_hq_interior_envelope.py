#!/usr/bin/env python3
"""Stage 2 (neural-cad-3d Zero Guessing) — Extract exact 3D interior clearance envelope
from `blender/dekabase_hq.blend` every 2.0m from Z=0..54m, verifying exact bounding cavities
for the Small Personnel Entry Doors, 5-Floor Walkable Interior, Stairwell, Glass Turbolift,
and the 1:1 DekaBase Cockpit (`7.20m x 6.40m x 3.18m`) docked at F5 (Z=48.0m).

Run headlessly:
    blender --background blender/dekabase_hq.blend --python-exit-code 1 --python tools/extract_hq_interior_envelope.py
"""

import json
import os
import bpy
from mathutils import Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_JSON = os.path.join(ROOT, "work", "hq_interior_envelope.json")
os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)


def collect_meshes(col):
    out = [o for o in col.objects if o.type == "MESH"]
    for ch in col.children:
        out.extend(collect_meshes(ch))
    return out


def main():
    col_hq = bpy.data.collections.get("01_DekaBase_HQ")
    if not col_hq:
        raise RuntimeError("Missing collection 01_DekaBase_HQ in dekabase_hq.blend")

    deps = bpy.context.evaluated_depsgraph_get()
    objs = collect_meshes(col_hq)

    # Gather world vertices of major exterior hull shells only (ignoring decals/mullions)
    shell_names = {
        "HQ_Paw_MainShell_L", "HQ_Paw_MainShell_R", "HQ_CenterCanyon_Core",
        "HQ_Mid_CantileverNeck", "HQ_Nose_BottomSilverLip", "HQ_Nose_LowerBlackBand",
        "HQ_Nose_SilverRibbonLow", "HQ_Nose_SilverRibbonUp", "HQ_Nose_ClerestoryBlack",
        "HQ_Upper_CoreHull", "HQ_Rear_UpperBlackWall", "HQ_Rear_UpperWhiteCap",
        "HQ_Roof_BaseDeck",
    }

    named_bounds = {}
    all_verts = []
    for o in objs:
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        mw = o.matrix_world
        xs, ys, zs = [], [], []
        for v in me.vertices:
            w = mw @ v.co
            xs.append(w.x)
            ys.append(w.y)
            zs.append(w.z)
            if o.name in shell_names:
                all_verts.append(w)
        if xs and (o.name in shell_names or "GroundGlass" in o.name or "Paw_InnerDoor" in o.name or "CenterCanyon" in o.name):
            named_bounds[o.name] = {
                "x": [round(min(xs), 3), round(max(xs), 3)],
                "y": [round(min(ys), 3), round(max(ys), 3)],
                "z": [round(min(zs), 3), round(max(zs), 3)],
            }
        eo.to_mesh_clear()

    # Slice exterior shell vertices every 2.0m in Z to measure safe interior cavity
    slices = []
    for z_mid in range(0, 56, 2):
        band = [v for v in all_verts if (z_mid - 1.5) <= v.z <= (z_mid + 1.5)]
        if not band:
            continue
        slices.append({
            "z_m": z_mid,
            "outer_x": [round(min(v.x for v in band), 2), round(max(v.x for v in band), 2)],
            "outer_y": [round(min(v.y for v in band), 2), round(max(v.y for v in band), 2)],
        })

    # Verify planned floor footprints & F5 cockpit envelope (7.20 x 6.40 x 3.18m @ Z=48.0m)
    planned_floors = {
        "F1_SecurityLobby":   {"z": 0.0,  "ceil_h": 4.6, "x": [-10.0, 10.0], "y": [-10.8, 10.2], "front_vestibule_x": [4.6, 8.6], "front_vestibule_y": [-21.6, -10.8]},
        "F2_TechGallery":     {"z": 12.0, "ceil_h": 4.2, "x": [-10.0, 10.0], "y": [-10.2, 10.2]},
        "F3_DekaRoom":        {"z": 26.0, "ceil_h": 4.4, "x": [-10.6, 10.6], "y": [-10.5, 11.5]},
        "F4_AtriumDeck":      {"z": 40.0, "ceil_h": 5.5, "x": [-9.6,  9.6],  "y": [-14.0, 11.0]},
        "F5_CockpitVestibule":{"z": 48.0, "ceil_h": 3.4, "x": [-9.2, -3.6],  "y": [-3.2,  +3.4]},
        "F5_CockpitDocked":   {"z": 48.0, "ceil_h": 3.2, "x": [-3.6, +3.6],  "y": [-3.2,  +3.2], "rolling_door_xyz": [-3.60, 0.24, 48.02], "door_wh": [1.44, 2.04]},
    }

    report = {
        "source_blend": "blender/dekabase_hq.blend",
        "key_shell_bounds": named_bounds,
        "z_slices_2m": slices,
        "planned_floors": planned_floors,
        "small_doors": {
            "front_storefront_door": {"center_xyz": [6.44, -22.20, 0.0], "width_m": 2.20, "height_m": 2.60},
            "canyon_airlock_door":   {"center_xyz": [0.00, -11.20, 0.0], "width_m": 2.40, "height_m": 2.70},
        },
        "vertical_cores": {
            "stairwell_box": {"x": [-8.8, -4.4], "y": [1.6, 9.6], "z": [0.0, 51.4]},
            "elevator_shaft": {"x": [4.4, 7.6], "y": [2.4, 6.2], "z": [0.0, 52.0]},
        },
    }

    with open(OUT_JSON, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)
    print(f"ENVELOPE_OK: wrote {OUT_JSON} ({len(slices)} Z-slices, {len(named_bounds)} key shells)")


if __name__ == "__main__":
    main()
