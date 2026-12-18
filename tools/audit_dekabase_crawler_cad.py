#!/usr/bin/env python3
"""CAD Quality Gate Audit for DekaBase Crawler (44.0m H x ~81.3m L x 51.56m W 1:1).
Run:
    blender --background blender/dekabase_crawler.blend --python tools/audit_dekabase_crawler_cad.py
"""
import json
import os
import bpy
from mathutils import Vector

OUT = "/home/buidi/Documents/dekabase_mecha/renders/crawler/crawler_cad_audit.json"
os.makedirs(os.path.dirname(OUT), exist_ok=True)


def rec_objs(col):
    out = list(col.objects)
    for ch in col.children:
        out.extend(rec_objs(ch))
    return out


def main():
    col = bpy.data.collections.get("01_DekaBase_Crawler")
    if not col:
        raise RuntimeError("Missing 01_DekaBase_Crawler collection!")
    meshes = [o for o in rec_objs(col) if o.type == "MESH"]
    deps = bpy.context.evaluated_depsgraph_get()

    tot_verts = 0
    tot_tris = 0
    xs, ys, zs = [], [], []
    zero_faces = []
    dot001 = []
    bbox_by_name = {}

    for o in meshes:
        if ".00" in o.name:
            dot001.append(o.name)
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        tot_verts += len(me.vertices)
        for p in me.polygons:
            tot_tris += max(0, len(p.vertices) - 2)
            if p.area < 1e-7:
                zero_faces.append(o.name)
        mw = eo.matrix_world
        ox, oy, oz = [], [], []
        for v in me.vertices:
            w = mw @ v.co
            ox.append(w.x); oy.append(w.y); oz.append(w.z)
        if ox:
            xs.extend((min(ox), max(ox)))
            ys.extend((min(oy), max(oy)))
            zs.extend((min(oz), max(oz)))
            bbox_by_name[o.name] = (min(ox), max(ox), min(oy), max(oy), min(oz), max(oz))
        eo.to_mesh_clear()

    # Check exact L/R mirror symmetry across X=0
    sym_issues = []
    checked = 0
    max_sym_err = 0.0
    for nm, bL in bbox_by_name.items():
        if "_L" in nm:
            nmR = nm.replace("_L", "_R")
            if nmR in bbox_by_name:
                checked += 1
                bR = bbox_by_name[nmR]
                err = max(
                    abs(bL[0] + bR[1]), abs(bL[1] + bR[0]),
                    abs(bL[2] - bR[2]), abs(bL[3] - bR[3]),
                    abs(bL[4] - bR[4]), abs(bL[5] - bR[5]),
                )
                max_sym_err = max(max_sym_err, err)
                if err > 0.02:
                    sym_issues.append((nm, round(err, 4)))

    min_z = min(zs)
    max_z = max(zs)
    report = {
        "mesh_objects": len(meshes),
        "evaluated_verts": tot_verts,
        "evaluated_tris": tot_tris,
        "bounds_m": {
            "x": [round(min(xs), 3), round(max(xs), 3)],
            "y": [round(min(ys), 3), round(max(ys), 3)],
            "z": [round(min_z, 4), round(max_z, 4)],
            "width_m": round(max(xs) - min(xs), 3),
            "length_m": round(max(ys) - min(ys), 3),
            "height_m": round(max_z - min_z, 3),
        },
        "ground_contact_err_m": round(abs(min_z), 5),
        "lr_pairs_checked": checked,
        "max_symmetry_err_m": round(max_sym_err, 5),
        "symmetry_issues": sym_issues,
        "zero_area_faces": sorted(set(zero_faces)),
        "dot001_names": dot001,
        "status": "PASS" if (abs(min_z) <= 0.005 and not sym_issues and not zero_faces and not dot001) else "FAIL",
    }
    with open(OUT, "w") as f:
        json.dump(report, f, indent=2)
    print("CRAWLER_CAD_AUDIT:", json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
