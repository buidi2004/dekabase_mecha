#!/usr/bin/env python3
"""CAD Geometry, Symmetry, Ground-Contact & Budget Validator for DekaBase HQ (blender/dekabase_hq.blend).

Run headlessly:
    blender --background blender/dekabase_hq.blend --python tools/audit_dekabase_hq_cad.py
"""

import json
import os
import bpy
import bmesh
from mathutils import Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_JSON = os.path.join(ROOT, "renders", "hq", "hq_cad_audit.json")


def run_audit():
    col_hq = bpy.data.collections.get("01_DekaBase_HQ")
    assert col_hq is not None, "Missing 01_DekaBase_HQ collection!"

    def rec(c):
        out = [o for o in c.objects if o.type == "MESH"]
        for ch in c.children:
            out.extend(rec(ch))
        return out

    objs = rec(col_hq)
    deps = bpy.context.evaluated_depsgraph_get()

    min_x = min_y = min_z = 1e9
    max_x = max_y = max_z = -1e9
    total_verts = total_tris = 0
    zero_area_objs = []
    dot001_names = []
    lr_map = {}

    for o in objs:
        if ".00" in o.name:
            dot001_names.append(o.name)
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        me.calc_loop_triangles()
        total_verts += len(me.vertices)
        total_tris += len(me.loop_triangles)

        # World bounds from evaluated verts
        mw = o.matrix_world
        for v in me.vertices:
            w = mw @ v.co
            if w.x < min_x: min_x = w.x
            if w.x > max_x: max_x = w.x
            if w.y < min_y: min_y = w.y
            if w.y > max_y: max_y = w.y
            if w.z < min_z: min_z = w.z
            if w.z > max_z: max_z = w.z

        # Degenerate check on base mesh
        bm = bmesh.new()
        bm.from_mesh(o.data)
        zf = sum(1 for f in bm.faces if f.calc_area() < 1e-6)
        bm.free()
        if zf > 0:
            zero_area_objs.append([o.name, zf])
        eo.to_mesh_clear()

        # L/R symmetry pair matching
        if o.name.endswith("_L") or "_L_" in o.name:
            k = o.name.replace("_L_", "_X_")
            if k.endswith("_L"): k = k[:-2] + "_X"
            lr_map.setdefault(k, {})["L"] = o
        elif o.name.endswith("_R") or "_R_" in o.name:
            k = o.name.replace("_R_", "_X_")
            if k.endswith("_R"): k = k[:-2] + "_X"
            lr_map.setdefault(k, {})["R"] = o

    max_sym_err = 0.0
    sym_issues = []
    pairs = 0
    for k, pair in lr_map.items():
        if "L" in pair and "R" in pair:
            pairs += 1
            ol, or_ = pair["L"], pair["R"]
            cl = sum((ol.matrix_world @ Vector(c) for c in ol.bound_box), Vector()) / 8.0
            cr = sum((or_.matrix_world @ Vector(c) for c in or_.bound_box), Vector()) / 8.0
            err = abs(cl.x + cr.x) + abs(cl.y - cr.y) + abs(cl.z - cr.z)
            if err > max_sym_err:
                max_sym_err = err
            if err > 0.05:
                sym_issues.append([round(err, 4), k])

    report = {
        "mesh_objects": len(objs),
        "evaluated_verts": total_verts,
        "evaluated_tris": total_tris,
        "bounds_m": {
            "x": [round(min_x, 4), round(max_x, 4)],
            "y": [round(min_y, 4), round(max_y, 4)],
            "z": [round(min_z, 4), round(max_z, 4)],
            "width_m": round(max_x - min_x, 3),
            "depth_m": round(max_y - min_y, 3),
            "height_m": round(max_z - min_z, 3),
        },
        "ground_contact_err_m": round(abs(min_z), 5),
        "lr_pairs_checked": pairs,
        "max_symmetry_err_m": round(max_sym_err, 5),
        "symmetry_issues": sym_issues,
        "zero_area_faces": zero_area_objs,
        "dot001_names": dot001_names,
        "status": "PASS" if (abs(min_z) < 0.01 and max_sym_err < 0.05 and not zero_area_objs and not dot001_names) else "WARN",
    }
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, "w") as f:
        json.dump(report, f, indent=2)
    print("HQ_CAD_AUDIT:", json.dumps(report, indent=2))


if __name__ == "__main__":
    run_audit()
