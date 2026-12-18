#!/usr/bin/env python3
"""Stage 1-2 Proxy Preparation: Normalize & Symmetrize `/home/buidi/Downloads/black-ranger-v2.glb`
into `work/proxy_black_ranger_frame.glb` (1.800m, Z=0.000, -Y Forward, X-centered).

Why symmetrize the clean Right side (X <= 0)?
  - `black-ranger-v2.glb` carries a sword sheath/holster behind the left thigh/knee and a Dino Morpher
    on the left forearm (`X > 0`), while the Right half (`X <= 0`) is 100% pure uninterrupted Tokusatsu
    stunt-actor anatomy & satin suit folds!
  - Mirroring the clean Right half across X=0 (with proper face-normal reversal) preserves 100% of the
    original 4K BaseColor + 4K Normal UVs on BOTH halves while eliminating every asymmetric weapon/holster
    artifact BEFORE Stage 3 Cycles Normal/AO baking and Stage 4 BVH probing.
"""

import json
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
SRC_GLB = "/home/buidi/Downloads/black-ranger-v2.glb"
OUT_GLB = os.path.join(ROOT, "work", "proxy_black_ranger_frame.glb")
OUT_JSON = os.path.join(ROOT, "work", "proxy_black_ranger_frame_metrics.json")


def band_stats(pts, z0, z1, x_min=-9.0, x_max=+9.0):
    sub = [p for p in pts if z0 <= p.z <= z1 and x_min <= p.x <= x_max]
    if not sub:
        return None
    xs = [p.x for p in sub]
    ys = [p.y for p in sub]
    zs = [p.z for p in sub]
    return {
        "count": len(sub),
        "width": round(max(xs) - min(xs), 4),
        "depth": round(max(ys) - min(ys), 4),
        "x_min": round(min(xs), 4),
        "x_max": round(max(xs), 4),
        "x_mid": round(0.5 * (min(xs) + max(xs)), 4),
        "y_min": round(min(ys), 4),
        "y_max": round(max(ys), 4),
        "y_mid": round(0.5 * (min(ys) + max(ys)), 4),
        "z_mid": round(0.5 * (min(zs) + max(zs)), 4),
    }


def main():
    os.makedirs(os.path.join(ROOT, "work"), exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)
    bpy.context.view_layer.update()

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert len(meshes) >= 1, "No mesh found in black-ranger-v2.glb"
    obj = meshes[0]

    # 1. Bake world matrix and normalize to exact 1.800m height, Z_min=0.000, X-centered
    M = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world = Matrix.Identity(4)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)

    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    zmin, zmax = min(zs), max(zs)
    h_raw = zmax - zmin
    sc = 1.800 / h_raw
    cx = 0.5 * (min(xs) + max(xs))
    # Align ground/toe Y so proxy matches DekaMaster's canonical Y origin (-0.016 at toes)
    cy = 0.5 * (min(ys) + max(ys))

    for v in bm.verts:
        v.co = Vector(((v.co.x - cx) * sc, (v.co.y - cy) * sc, (v.co.z - zmin) * sc))

    # 2. Clean Right Half (x <= +0.003) -> delete dirty Left Half (hip sword holster & wrist morpher)
    #    Also trim Dino helmet above neck (z > 1.505) & protruding shoulder wing spikes above rounded deltoids!
    del_left = [v for v in bm.verts if v.co.x > 0.003 or v.co.z > 1.510]
    bmesh.ops.delete(bm, geom=del_left, context="VERTS")

    # Trim sharp outer shoulder-wing blade tips (on black-ranger-v2, crisp flat wing spikes stick out at z > 1.435, x < -0.185)
    wing_verts = [
        v for v in bm.verts
        if v.co.z > 1.448 and v.co.x < -0.175
    ]
    if wing_verts:
        bmesh.ops.delete(bm, geom=wing_verts, context="VERTS")

    # Snap centerline seam verts cleanly to x = 0.0
    for v in bm.verts:
        if abs(v.co.x) < 0.003:
            v.co.x = 0.0

    # 3. Duplicate clean Right half into Left half (+X) by mirroring X and reversing face winding!
    bm_r = bm.copy()
    for v in bm_r.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm_r, faces=list(bm_r.faces))

    # Merge mirrored half back into bm via temporary mesh copy (preserves UVs cleanly!)
    me_l = bpy.data.meshes.new("_tmp_mirrored_L")
    bm_r.to_mesh(me_l)
    bm_r.free()
    bm.from_mesh(me_l)
    bpy.data.meshes.remove(me_l)

    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    obj.name = "_NEURAL_PROXY_BlackRangerFrame"
    obj.data.name = "_NEURAL_PROXY_BlackRangerFrame_Mesh"
    obj.data.update()

    # Remove any leftover empties/cameras/lights
    for o in list(bpy.context.scene.objects):
        if o != obj:
            bpy.data.objects.remove(o, do_unlink=True)

    # 4. Measure clean symmetric anatomical bands & exact limb centerlines for pose-matched baking!
    pts = [v.co.copy() for v in obj.data.vertices]
    metrics = {
        "source": SRC_GLB,
        "target_height_m": 1.800,
        "verts": len(obj.data.vertices),
        "polys": len(obj.data.polygons),
        "z_range": [round(min(p.z for p in pts), 4), round(max(p.z for p in pts), 4)],
        "torso_bands": {
            "pelvis":   band_stats(pts, 0.86, 0.96, -0.22, +0.22),
            "waist":    band_stats(pts, 1.03, 1.11, -0.19, +0.19),
            "ribcage":  band_stats(pts, 1.16, 1.24, -0.21, +0.21),
            "chest":    band_stats(pts, 1.28, 1.37, -0.23, +0.23),
            "shoulder": band_stats(pts, 1.38, 1.44, -0.28, +0.28),
            "neck":     band_stats(pts, 1.46, 1.505, -0.12, +0.12),
        },
        "left_leg_bands": {
            "foot_sole": band_stats(pts, 0.01, 0.07, 0.02, 0.45),
            "ankle":     band_stats(pts, 0.11, 0.17, 0.02, 0.45),
            "calf_max":  band_stats(pts, 0.30, 0.38, 0.02, 0.45),
            "knee":      band_stats(pts, 0.46, 0.53, 0.02, 0.45),
            "thigh_mid": band_stats(pts, 0.65, 0.74, 0.02, 0.30),
            "thigh_hi":  band_stats(pts, 0.78, 0.85, 0.02, 0.28),
        },
        "left_arm_bands": {
            "deltoid":   band_stats(pts, 1.35, 1.43, 0.18, 0.36),
            "upper_arm": band_stats(pts, 1.22, 1.30, 0.21, 0.36),
            "elbow":     band_stats(pts, 1.11, 1.17, 0.23, 0.38),
            "forearm":   band_stats(pts, 0.98, 1.06, 0.25, 0.42),
            "wrist":     band_stats(pts, 0.89, 0.95, 0.28, 0.44),
        },
    }

    with open(OUT_JSON, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2)

    # 5. Export clean symmetric high-res proxy GLB (packing 4K BaseColor + 4K Normal for Cycles baking!)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="AUTO",
    )
    print(f"PROXY_BR_FRAME_OK -> {OUT_GLB} ({os.path.getsize(OUT_GLB)/(1024*1024):.2f} MB, verts={metrics['verts']}, polys={metrics['polys']})")
    print(json.dumps(metrics, indent=2))


if __name__ == "__main__":
    main()
