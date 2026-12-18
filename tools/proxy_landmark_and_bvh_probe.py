#!/usr/bin/env python3
"""Blender Headless Stage 2 / 3 / 4 Geometric Oracle & Auto-Baker.

Modes (pass after `--` to Blender):
  1. --extract-landmarks (Stage 2):
     Slices a neural proxy .glb into horizontal cross-sections (default every 5% height),
     measures exact 3D bounding boxes, lateral/frontal multi-tier relief protrusion depths,
     and dominant bevel/chamfer face slopes -> work/proxy_landmarks.json.

  2. --bvh-probe (Stage 4):
     Loads a target Blender scene collection and aligns a neural proxy .glb, builds
     bidirectional BVHTrees (CAD->Proxy AND Proxy->CAD), samples 2,500+ surface points,
     and reports Top 5 XYZ deviation hotspots (>3% model width) -> work/qa_hotspots.json.

  3. --bake-subpart (Stage 3 Track B):
     Optionally crops a localized sculpted sub-part from the proxy .glb, decimates a
     sharp-preserving low-poly game mesh to --target-tris, Smart-UV unwraps it, and
     Cycles-bakes 2K Tangent Normal + AO maps packed into baked_subpart.glb.

Usage:
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/proxy_landmark_and_bvh_probe.py -- --extract-landmarks --proxy work/proxy_neural.glb --target-height 89.66 --out work/proxy_landmarks.json
  ~/.local/bin/blender --background blender/dekabase_master.blend --python-exit-code 1 --python tools/proxy_landmark_and_bvh_probe.py -- --bvh-probe --proxy work/proxy_neural.glb --collection Legs_Knees_Feet --out work/qa_hotspots.json
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/proxy_landmark_and_bvh_probe.py -- --bake-subpart --proxy work/proxy_neural.glb --out-dir work/baked_part --target-tris 8000
"""

from __future__ import annotations

import argparse
import json
import math
import os
import random
import sys
from collections import defaultdict
from pathlib import Path
from typing import Any

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser(description="Blender Stage 2/3/4 Neural-CAD Geometry Oracle & Baker")
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--extract-landmarks", action="store_true", help="Stage 2 cross-section & relief measurement")
    mode.add_argument("--bvh-probe", action="store_true", help="Stage 4 bidirectional 3D BVHTree surface deviation probe")
    mode.add_argument("--bake-subpart", action="store_true", help="Stage 3 Track B decimate + Cycles 2K Normal/AO bake")

    p.add_argument("--proxy", required=True, help="Input neural proxy mesh (.glb/.gltf/.obj/.fbx)")
    p.add_argument("--out", default="work/oracle_out.json", help="Output JSON file (--extract-landmarks / --bvh-probe)")
    p.add_argument("--target-height", type=float, default=0.0, help="Normalize proxy height in meters (0 = keep raw scale)")
    p.add_argument("--slices", type=int, default=20, help="Number of horizontal height slices (default 20 = every 5%)")
    p.add_argument("--rot-z-deg", type=float, default=0.0, help="Optional Z rotation (degrees) applied to proxy")

    # BVH probe args
    p.add_argument("--collection", default="", help="Target Blender collection name (empty = all scene meshes)")
    p.add_argument("--x-side", choices=("all", "pos", "neg"), default="all", help="Optional filter for +X or -X side limbs")
    p.add_argument("--samples", type=int, default=2500, help="Surface sample points per direction")
    p.add_argument("--threshold-pct", type=float, default=3.0, help="Hotspot deviation threshold (% of model width)")
    p.add_argument("--align-mode", choices=("bbox", "height"), default="bbox", help="Proxy-to-CAD alignment mode")

    # Bake subpart args
    p.add_argument("--out-dir", default="work/baked_part", help="Output directory for --bake-subpart")
    p.add_argument("--target-tris", type=int, default=8000, help="Target triangle count for low-poly baked mesh")
    p.add_argument("--crop-norm", default="", help="Optional normalized crop bbox 'x0,x1,y0,y1,z0,z1' in [0..1]")
    p.add_argument("--res", type=int, default=2048, help="Bake texture resolution (default 2048)")
    p.add_argument("--bake-samples", type=int, default=16, help="Cycles AO bake samples (default 16)")
    return p.parse_args(argv)


def import_proxy_into_collection(proxy_path: str, col_name: str, rot_z_deg: float = 0.0) -> list[bpy.types.Object]:
    """Import .glb/.gltf/.obj/.fbx cleanly into an isolated collection and return mesh objects."""
    if not os.path.isfile(proxy_path):
        raise FileNotFoundError(f"Proxy mesh not found: {proxy_path}")

    before = set(bpy.data.objects)
    ext = Path(proxy_path).suffix.lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=proxy_path)
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=proxy_path)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=proxy_path)
    else:
        raise ValueError(f"Unsupported proxy format: {ext}")

    imported = [o for o in bpy.data.objects if o not in before]
    col = bpy.data.collections.new(col_name)
    bpy.context.scene.collection.children.link(col)
    for o in imported:
        for old_col in list(o.users_collection):
            old_col.objects.unlink(o)
        col.objects.link(o)

    if abs(rot_z_deg) > 1e-6:
        rot_m = Matrix.Rotation(math.radians(rot_z_deg), 4, "Z")
        for o in imported:
            if o.parent is None:
                o.matrix_world = rot_m @ o.matrix_world

    bpy.context.view_layer.update()
    meshes = [o for o in imported if o.type == "MESH" and len(o.data.vertices) > 0]
    if not meshes:
        raise RuntimeError(f"Imported proxy contained zero valid mesh objects: {proxy_path}")
    return meshes


def cleanup_collection(col_name: str) -> None:
    col = bpy.data.collections.get(col_name)
    if not col:
        return
    for o in list(col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.collections.remove(col)


def collect_mesh_objects_recursive(col: bpy.types.Collection) -> list[bpy.types.Object]:
    objs = [o for o in col.objects if o.type == "MESH" and len(o.data.vertices) > 0]
    for child in col.children:
        objs.extend(collect_mesh_objects_recursive(child))
    return objs


def evaluated_bmesh_world(objs: list[bpy.types.Object], transform: Matrix | None = None) -> bmesh.types.BMesh:
    """Merge evaluated world-space meshes of all objects into a single triangulated BMesh."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new()
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        if not me or len(me.vertices) == 0:
            eval_obj.to_mesh_clear()
            continue
        tmp = bmesh.new()
        tmp.from_mesh(me)
        mat = obj.matrix_world.copy()
        if transform is not None:
            mat = transform @ mat
        bmesh.ops.transform(tmp, matrix=mat, verts=tmp.verts)
        bmesh.ops.triangulate(tmp, faces=tmp.faces[:])

        vert_map = [bm.verts.new(v.co) for v in tmp.verts]
        for f in tmp.faces:
            try:
                bm.faces.new([vert_map[v.index] for v in f.verts])
            except ValueError:
                pass
        tmp.free()
        eval_obj.to_mesh_clear()

    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    bm.normal_update()
    return bm


def bbox_of_bmesh(bm: bmesh.types.BMesh) -> tuple[Vector, Vector]:
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    return Vector((min(xs), min(ys), min(zs))), Vector((max(xs), max(ys), max(zs)))


def percentile(vals: list[float], p: float) -> float:
    if not vals:
        return 0.0
    s = sorted(vals)
    idx = (len(s) - 1) * (p / 100.0)
    lo = int(math.floor(idx))
    hi = min(len(s) - 1, lo + 1)
    frac = idx - lo
    return s[lo] * (1.0 - frac) + s[hi] * frac


def run_extract_landmarks(args: argparse.Namespace) -> None:
    """Stage 2: Extract 3D bbox, 5%-height cross-sections, relief depths, and chamfer angles."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    meshes = import_proxy_into_collection(args.proxy, "_NEURAL_PROXY_TMP", rot_z_deg=args.rot_z_deg)
    bm = evaluated_bmesh_world(meshes)
    mn, mx = bbox_of_bmesh(bm)
    size = mx - mn

    scale = (args.target_height / size.z) if (args.target_height > 0.0 and size.z > 1e-6) else 1.0
    cx = 0.5 * (mn.x + mx.x)
    cy = 0.5 * (mn.y + mx.y)
    # Normalize: center X=0, center Y=0, ground Z=0, target height
    norm_mat = Matrix.Scale(scale, 4) @ Matrix.Translation(Vector((-cx, -cy, -mn.z)))
    bmesh.ops.transform(bm, matrix=norm_mat, verts=bm.verts)
    bm.normal_update()
    mn, mx = bbox_of_bmesh(bm)
    size = mx - mn

    # Horizontal cross-sections every 100/slices % of height
    n_slices = max(4, args.slices)
    slices_data: list[dict[str, Any]] = []
    for i in range(n_slices):
        z0 = mn.z + size.z * (i / n_slices)
        z1 = mn.z + size.z * ((i + 1) / n_slices)
        sv = [v.co for v in bm.verts if z0 <= v.co.z <= z1]
        if not sv:
            slices_data.append(
                {
                    "slice_idx": i,
                    "z_pct_range": [round(100.0 * i / n_slices, 1), round(100.0 * (i + 1) / n_slices, 1)],
                    "z_range_m": [round(z0, 4), round(z1, 4)],
                    "sample_verts": 0,
                }
            )
            continue
        xs = [p.x for p in sv]
        ys = [p.y for p in sv]
        slices_data.append(
            {
                "slice_idx": i,
                "z_pct_range": [round(100.0 * i / n_slices, 1), round(100.0 * (i + 1) / n_slices, 1)],
                "z_range_m": [round(z0, 4), round(z1, 4)],
                "x_min_m": round(min(xs), 4),
                "x_max_m": round(max(xs), 4),
                "width_x_m": round(max(xs) - min(xs), 4),
                "y_min_front_m": round(min(ys), 4),
                "y_max_back_m": round(max(ys), 4),
                "depth_y_m": round(max(ys) - min(ys), 4),
                "sample_verts": len(sv),
            }
        )

    # Multi-tier 3D Relief Protrusion Depths across lower / mid / upper thirds
    relief_bands: list[dict[str, Any]] = []
    for label, frac0, frac1 in (("lower_third", 0.0, 0.333), ("mid_third", 0.333, 0.667), ("upper_third", 0.667, 1.001)):
        z0, z1 = mn.z + size.z * frac0, mn.z + size.z * frac1
        bv = [v.co for v in bm.verts if z0 <= v.co.z <= z1]
        if not bv:
            continue
        abs_x = [abs(p.x) for p in bv]
        front_d = [-p.y for p in bv if p.y < 0.0]
        rear_d = [p.y for p in bv if p.y > 0.0]
        relief_bands.append(
            {
                "band": label,
                "z_range_m": [round(z0, 4), round(min(mx.z, z1), 4)],
                "lateral_abs_x_p50_m": round(percentile(abs_x, 50), 4),
                "lateral_abs_x_p85_m": round(percentile(abs_x, 85), 4),
                "lateral_abs_x_max_m": round(max(abs_x), 4),
                "lateral_relief_step_max_minus_p85_m": round(max(abs_x) - percentile(abs_x, 85), 4),
                "front_negY_p50_m": round(percentile(front_d, 50), 4) if front_d else 0.0,
                "front_negY_max_m": round(max(front_d), 4) if front_d else 0.0,
                "front_relief_step_max_minus_p50_m": round(max(front_d) - percentile(front_d, 50), 4) if front_d else 0.0,
                "rear_posY_max_m": round(max(rear_d), 4) if rear_d else 0.0,
            }
        )

    # Dominant chamfer/bevel face slopes (angles 15..75 deg from cardinal axes, weighted by face area)
    angle_hist: dict[int, float] = defaultdict(float)
    for f in bm.faces:
        area = f.calc_area()
        if area <= 1e-8:
            continue
        n = f.normal
        # Angle from nearest axis plane
        c_max = max(abs(n.x), abs(n.y), abs(n.z))
        ang = math.degrees(math.acos(max(-1.0, min(1.0, c_max))))
        if 12.0 <= ang <= 52.0:
            bucket = int(round(ang / 5.0) * 5)
            angle_hist[bucket] += area
    top_chamfers = [
        {"angle_deg_approx": deg, "area_m2": round(area, 4)}
        for deg, area in sorted(angle_hist.items(), key=lambda kv: kv[1], reverse=True)[:5]
    ]

    report = {
        "mode": "extract_landmarks",
        "proxy_path": args.proxy,
        "normalization": {
            "applied_scale": round(scale, 6),
            "target_height_m": round(size.z, 4),
            "ground_z_m": round(mn.z, 6),
        },
        "overall_bbox": {
            "min_xyz_m": [round(mn.x, 4), round(mn.y, 4), round(mn.z, 4)],
            "max_xyz_m": [round(mx.x, 4), round(mx.y, 4), round(mx.z, 4)],
            "size_xyz_m": [round(size.x, 4), round(size.y, 4), round(size.z, 4)],
            "aspect_w_over_h": round(size.x / max(size.z, 1e-6), 4),
            "aspect_d_over_h": round(size.y / max(size.z, 1e-6), 4),
            "vert_count": len(bm.verts),
            "tri_count": len(bm.faces),
        },
        "relief_bands": relief_bands,
        "dominant_chamfer_angles": top_chamfers,
        "horizontal_slices": slices_data,
    }

    bm.free()
    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"LANDMARKS_OK: out={out_path} height={size.z:.4f}m width={size.x:.4f}m depth={size.y:.4f}m slices={len(slices_data)}")


def sample_bmesh_surface(bm: bmesh.types.BMesh, n_samples: int, seed: int = 42) -> list[Vector]:
    """Deterministic area-weighted random surface point sampling on triangulated BMesh."""
    rng = random.Random(seed)
    faces = [f for f in bm.faces if len(f.verts) >= 3]
    areas = [max(f.calc_area(), 1e-12) for f in faces]
    total = sum(areas)
    if total <= 0.0 or not faces:
        return []
    cum: list[float] = []
    acc = 0.0
    for a in areas:
        acc += a / total
        cum.append(acc)

    import bisect

    pts: list[Vector] = []
    for _ in range(n_samples):
        r = rng.random()
        fidx = min(len(faces) - 1, bisect.bisect_left(cum, r))
        f = faces[fidx]
        v0, v1, v2 = f.verts[0].co, f.verts[1].co, f.verts[2].co
        u, v = rng.random(), rng.random()
        if u + v > 1.0:
            u, v = 1.0 - u, 1.0 - v
        pts.append(v0 + u * (v1 - v0) + v * (v2 - v0))
    return pts


def cluster_hotspots(
    deviations: list[tuple[Vector, float]],
    direction: str,
    model_width: float,
    z_min: float,
    z_height: float,
    threshold_m: float,
    top_k: int = 5,
) -> list[dict[str, Any]]:
    """Group outlier surface points into spatially distinct XYZ hotspots."""
    cell = max(model_width * 0.12, 0.05)
    buckets: dict[tuple[int, int, int], list[tuple[Vector, float]]] = defaultdict(list)
    for pt, dist in deviations:
        if dist < threshold_m:
            continue
        key = (int(math.floor(pt.x / cell)), int(math.floor(pt.y / cell)), int(math.floor(pt.z / cell)))
        buckets[key].append((pt, dist))

    clusters: list[dict[str, Any]] = []
    for items in buckets.values():
        cx = sum(p.x for p, _ in items) / len(items)
        cy = sum(p.y for p, _ in items) / len(items)
        cz = sum(p.z for p, _ in items) / len(items)
        dists = [d for _, d in items]
        max_d = max(dists)
        mean_d = sum(dists) / len(dists)
        clusters.append(
            {
                "direction": direction,
                "center_xyz_m": [round(cx, 4), round(cy, 4), round(cz, 4)],
                "norm_height_pct": round(100.0 * (cz - z_min) / max(z_height, 1e-6), 1),
                "max_dev_m": round(max_d, 4),
                "mean_dev_m": round(mean_d, 4),
                "max_dev_pct_width": round(100.0 * max_d / max(model_width, 1e-6), 2),
                "sample_count": len(items),
            }
        )
    clusters.sort(key=lambda c: (c["max_dev_m"] * math.log1p(c["sample_count"])), reverse=True)
    return clusters[:top_k]


def run_bvh_probe(args: argparse.Namespace) -> None:
    """Stage 4: Bidirectional BVHTree surface deviation probe between CAD collection and neural proxy."""
    if args.collection:
        col = bpy.data.collections.get(args.collection)
        if col is None:
            avail = [c.name for c in bpy.data.collections]
            raise ValueError(f"Collection '{args.collection}' not found. Available: {avail}")
        cad_objs = collect_mesh_objects_recursive(col)
    else:
        cad_objs = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith("_NEURAL_PROXY")]

    if args.x_side != "all":
        filtered = []
        for o in cad_objs:
            cx = sum((o.matrix_world @ Vector(c)).x for c in o.bound_box) / 8.0
            if (args.x_side == "pos" and cx >= 0.0) or (args.x_side == "neg" and cx <= 0.0):
                filtered.append(o)
        cad_objs = filtered

    if not cad_objs:
        raise RuntimeError("No target CAD mesh objects found to probe.")

    bm_cad = evaluated_bmesh_world(cad_objs)
    cad_mn, cad_mx = bbox_of_bmesh(bm_cad)
    cad_size = cad_mx - cad_mn
    cad_center = 0.5 * (cad_mn + cad_mx)

    proxy_col_name = "_NEURAL_PROXY_PROBE_TMP"
    proxy_objs = import_proxy_into_collection(args.proxy, proxy_col_name, rot_z_deg=args.rot_z_deg)
    bm_proxy = evaluated_bmesh_world(proxy_objs)
    prx_mn, prx_mx = bbox_of_bmesh(bm_proxy)
    prx_size = prx_mx - prx_mn
    prx_center = 0.5 * (prx_mn + prx_mx)

    # Align proxy onto CAD bbox cleanly (uniform scale by height so proxy aspect errors stay visible!)
    scale = cad_size.z / max(prx_size.z, 1e-6)
    if args.align_mode == "bbox":
        align_mat = Matrix.Translation(cad_center) @ Matrix.Scale(scale, 4) @ Matrix.Translation(-prx_center)
    else:
        # Align bottom-center (Z=min, X/Y centered)
        cad_bot = Vector((cad_center.x, cad_center.y, cad_mn.z))
        prx_bot = Vector((prx_center.x, prx_center.y, prx_mn.z))
        align_mat = Matrix.Translation(cad_bot) @ Matrix.Scale(scale, 4) @ Matrix.Translation(-prx_bot)

    bmesh.ops.transform(bm_proxy, matrix=align_mat, verts=bm_proxy.verts)
    bm_proxy.normal_update()

    bvh_proxy = BVHTree.FromBMesh(bm_proxy)
    bvh_cad = BVHTree.FromBMesh(bm_cad)

    cad_pts = sample_bmesh_surface(bm_cad, args.samples, seed=42)
    proxy_pts = sample_bmesh_surface(bm_proxy, args.samples, seed=99)

    fwd_devs: list[tuple[Vector, float]] = []
    for p in cad_pts:
        _, _, _, dist = bvh_proxy.find_nearest(p)
        if dist is not None:
            fwd_devs.append((p, float(dist)))

    rev_devs: list[tuple[Vector, float]] = []
    for p in proxy_pts:
        _, _, _, dist = bvh_cad.find_nearest(p)
        if dist is not None:
            rev_devs.append((p, float(dist)))

    model_w = max(cad_size.x, 1e-6)
    thresh_m = model_w * (args.threshold_pct / 100.0)

    def summarize(devs: list[tuple[Vector, float]]) -> dict[str, Any]:
        ds = [d for _, d in devs]
        over = sum(1 for d in ds if d > thresh_m)
        return {
            "sample_count": len(ds),
            "mean_m": round(sum(ds) / max(len(ds), 1), 4),
            "median_m": round(percentile(ds, 50), 4),
            "p95_m": round(percentile(ds, 95), 4),
            "max_m": round(max(ds), 4) if ds else 0.0,
            "mean_pct_width": round(100.0 * (sum(ds) / max(len(ds), 1)) / model_w, 2),
            "p95_pct_width": round(100.0 * percentile(ds, 95) / model_w, 2),
            "points_above_threshold_pct": round(100.0 * over / max(len(ds), 1), 2),
        }

    fwd_summary = summarize(fwd_devs)
    rev_summary = summarize(rev_devs)

    hot_missing = cluster_hotspots(rev_devs, "MISSING_RELIEF_ON_CAD", model_w, cad_mn.z, cad_size.z, thresh_m, top_k=5)
    hot_excess = cluster_hotspots(fwd_devs, "EXCESS_ON_CAD", model_w, cad_mn.z, cad_size.z, thresh_m, top_k=5)
    combined = sorted(hot_missing + hot_excess, key=lambda h: h["max_dev_m"], reverse=True)[:5]

    report = {
        "mode": "bvh_probe",
        "collection": args.collection or "<ALL_SCENE_MESHES>",
        "cad_object_count": len(cad_objs),
        "proxy_path": args.proxy,
        "align_mode": args.align_mode,
        "cad_bbox_size_xyz_m": [round(cad_size.x, 4), round(cad_size.y, 4), round(cad_size.z, 4)],
        "threshold_pct_width": args.threshold_pct,
        "threshold_m": round(thresh_m, 4),
        "cad_to_proxy": fwd_summary,
        "proxy_to_cad": rev_summary,
        "gate_pass": bool(max(fwd_summary["p95_pct_width"], rev_summary["p95_pct_width"]) <= args.threshold_pct),
        "top_5_hotspots": combined,
        "missing_relief_hotspots": hot_missing,
        "excess_geometry_hotspots": hot_excess,
    }

    bm_cad.free()
    bm_proxy.free()
    cleanup_collection(proxy_col_name)

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(
        f"BVH_PROBE_OK: out={out_path} cad->proxy_p95={fwd_summary['p95_pct_width']:.2f}% "
        f"proxy->cad_p95={rev_summary['p95_pct_width']:.2f}% hotspots={len(combined)}"
    )


def run_bake_subpart(args: argparse.Namespace) -> None:
    """Stage 3 Track B: Extract/crop proxy sub-part, decimate cleanly, and Cycles-bake 2K Normal + AO."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    meshes = import_proxy_into_collection(args.proxy, "_BAKE_SRC", rot_z_deg=args.rot_z_deg)
    bm_high = evaluated_bmesh_world(meshes)
    mn, mx = bbox_of_bmesh(bm_high)
    size = mx - mn

    # Optional normalized bbox crop [x0,x1,y0,y1,z0,z1] in [0..1]
    if args.crop_norm:
        vals = [float(v.strip()) for v in args.crop_norm.split(",")]
        if len(vals) != 6:
            raise ValueError("--crop-norm must have 6 comma-separated floats: x0,x1,y0,y1,z0,z1")
        x0, x1, y0, y1, z0, z1 = vals
        del_faces = []
        for f in bm_high.faces:
            c = f.calc_center_median()
            nx = (c.x - mn.x) / max(size.x, 1e-6)
            ny = (c.y - mn.y) / max(size.y, 1e-6)
            nz = (c.z - mn.z) / max(size.z, 1e-6)
            if not (x0 <= nx <= x1 and y0 <= ny <= y1 and z0 <= nz <= z1):
                del_faces.append(f)
        if del_faces:
            bmesh.ops.delete(bm_high, geom=del_faces, context="FACES")
            loose_v = [v for v in bm_high.verts if not v.link_faces]
            if loose_v:
                bmesh.ops.delete(bm_high, geom=loose_v, context="VERTS")
        bm_high.verts.ensure_lookup_table()
        bm_high.faces.ensure_lookup_table()
        if len(bm_high.faces) == 0:
            raise RuntimeError(f"--crop-norm '{args.crop_norm}' left zero faces.")

    high_tris = len(bm_high.faces)
    mn, mx = bbox_of_bmesh(bm_high)
    diag = (mx - mn).length

    # Create clean HighPoly and LowPoly objects
    cleanup_collection("_BAKE_SRC")
    me_high = bpy.data.meshes.new("HighPoly_Proxy")
    bm_high.to_mesh(me_high)
    bm_high.free()
    for poly in me_high.polygons:
        poly.use_smooth = True
    obj_high = bpy.data.objects.new("HighPoly_Proxy", me_high)
    bpy.context.scene.collection.objects.link(obj_high)

    me_low = me_high.copy()
    me_low.name = "LowPoly_Baked"
    obj_low = bpy.data.objects.new("LowPoly_Baked", me_low)
    bpy.context.scene.collection.objects.link(obj_low)

    # Decimate low-poly copy to target triangle budget
    if high_tris > args.target_tris > 0:
        ratio = max(0.01, min(1.0, args.target_tris / float(high_tris)))
        mod = obj_low.modifiers.new(name="Decimate", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        bpy.context.view_layer.objects.active = obj_low
        bpy.ops.object.modifier_apply(modifier=mod.name)

    # Smooth shade + Smart UV unwrap low-poly mesh
    bpy.ops.object.select_all(action="DESELECT")
    obj_low.select_set(True)
    bpy.context.view_layer.objects.active = obj_low
    bpy.ops.object.shade_smooth()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.015)
    bpy.ops.object.mode_set(mode="OBJECT")

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    res = args.res

    # Setup Cycles bake (CPU works reliably headless on any Linux GPU/VRAM)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = max(4, args.bake_samples)
    scene.cycles.use_denoising = False
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.cage_extrusion = max(0.002, diag * 0.025)
    scene.render.bake.max_ray_distance = max(0.005, diag * 0.06)
    scene.render.bake.margin = 8

    # Create target material & bake images
    mat = bpy.data.materials.new(name="Mat_Baked_Subpart")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out_node = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.78, 0.78, 0.80, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35
    nt.links.new(bsdf.outputs["BSDF"], out_node.inputs["Surface"])

    img_norm = bpy.data.images.new("baked_normal", width=res, height=res, alpha=False)
    img_norm.colorspace_settings.name = "Non-Color"
    img_ao = bpy.data.images.new("baked_ao", width=res, height=res, alpha=False)
    img_ao.colorspace_settings.name = "Non-Color"

    tex_norm = nt.nodes.new("ShaderNodeTexImage")
    tex_norm.image = img_norm
    tex_ao = nt.nodes.new("ShaderNodeTexImage")
    tex_ao.image = img_ao

    obj_low.data.materials.clear()
    obj_low.data.materials.append(mat)

    # Bake 1: Tangent Normal Map
    bpy.ops.object.select_all(action="DESELECT")
    obj_high.select_set(True)
    obj_low.select_set(True)
    bpy.context.view_layer.objects.active = obj_low
    nt.nodes.active = tex_norm
    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
    norm_path = str(out_dir / "normal.png")
    img_norm.filepath_raw = norm_path
    img_norm.file_format = "PNG"
    img_norm.save()

    # Bake 2: Ambient Occlusion Map
    nt.nodes.active = tex_ao
    bpy.ops.object.bake(type="AO")
    ao_path = str(out_dir / "ao.png")
    img_ao.filepath_raw = ao_path
    img_ao.file_format = "PNG"
    img_ao.save()

    # Wire baked maps into glTF-native Principled BSDF
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex_norm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    # Export clean low-poly GLB with embedded textures
    bpy.ops.object.select_all(action="DESELECT")
    obj_low.select_set(True)
    bpy.context.view_layer.objects.active = obj_low
    glb_path = str(out_dir / "baked_subpart.glb")
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )

    low_tris = sum(len(p.vertices) - 2 for p in obj_low.data.polygons)
    report = {
        "mode": "bake_subpart",
        "proxy_path": args.proxy,
        "crop_norm": args.crop_norm or None,
        "high_poly_tris": high_tris,
        "low_poly_tris": low_tris,
        "bake_resolution": res,
        "outputs": {
            "glb": glb_path,
            "normal_png": norm_path,
            "ao_png": ao_path,
        },
    }
    rep_path = out_dir / "bake_report.json"
    rep_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"BAKE_SUBPART_OK: high={high_tris} -> low={low_tris} tris, res={res}px, glb={glb_path}")


def main() -> int:
    args = parse_args()
    if args.extract_landmarks:
        run_extract_landmarks(args)
    elif args.bvh_probe:
        run_bvh_probe(args)
    elif args.bake_subpart:
        run_bake_subpart(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
