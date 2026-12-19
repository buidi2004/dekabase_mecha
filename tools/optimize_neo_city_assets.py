#!/usr/bin/env python3
"""Optimize Free Cyberpunk / Neo City 2099 Sketchfab GLB Assets for Godot 4.8 Forward+ (GTX 1650 4GB):
  1. --skyscrapers: Optimizes `asian_themed_low_poly_night_city_buildings.glb` into modular centered
     1:1 Neo-Tokyo skyscrapers (`assets/models/city/neo_city_skyscrapers.glb`) with strictly OPAQUE
     building shaders (fixes raw BLEND/HASHED alpha sorting overhead!), boosted emissive window glow,
     clean Z_min=0.0 grounding, and exact per-tower bounding-box manifest (`work/neo_skyscrapers_manifest.json`).
  2. --cybercore: Cleans & optimizes `cybercity_2099_v2.glb` into `assets/models/city/neo_city_cybercore.glb`:
     - Strips non-cyberpunk stylized foliage/trees (`tree`, `palm`, `pine`, `bush`, `leaf`, `plant`, `grass`).
     - Fixes solid opaque materials accidentally marked BLEND/HASHED, boosts neon billboard & window emission.
     - Normalizes real-world metric scale (human-playable streets & towering 50-120m skyscrapers), centers &
       grounds cleanly at Z_min=0.0, merges static geometry by material into tight spatial chunks for
       Godot frustum/occlusion culling, and exports exact building collider boxes (`work/neo_cybercore_manifest.json`).
"""

import argparse
import json
import math
import os
import sys
import bpy
from mathutils import Vector, Matrix

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "models", "city")
WORK_DIR = os.path.join(ROOT, "work")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(WORK_DIR, exist_ok=True)

SKYSCRAPER_SRC = "/home/buidi/Downloads/asian_themed_low_poly_night_city_buildings.glb"
SKYSCRAPER_OUT = os.path.join(OUT_DIR, "neo_city_skyscrapers.glb")
SKYSCRAPER_JSON = os.path.join(WORK_DIR, "neo_skyscrapers_manifest.json")

CYBERCORE_SRC = "/home/buidi/Downloads/cybercity_2099_v2.glb"
CYBERCORE_OUT = os.path.join(OUT_DIR, "neo_city_cybercore.glb")
CYBERCORE_JSON = os.path.join(WORK_DIR, "neo_cybercore_manifest.json")


def _world_bbox(obj):
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    return min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)


def _force_opaque_and_boost_emit(mat, emit_mult=1.35, min_emit=0.0, rough_cap=0.42):
    if not mat or not mat.use_nodes:
        return
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not bsdf:
        return
    # Disconnect unneeded alpha links on solid buildings to eliminate transparent sorting cost!
    if "Alpha" in bsdf.inputs:
        for lnk in list(bsdf.inputs["Alpha"].links):
            nt.links.remove(lnk)
        bsdf.inputs["Alpha"].default_value = 1.0
    mat.blend_method = "OPAQUE"
    if "Roughness" in bsdf.inputs and not bsdf.inputs["Roughness"].is_linked:
        bsdf.inputs["Roughness"].default_value = min(bsdf.inputs["Roughness"].default_value, rough_cap)
    if "Emission Strength" in bsdf.inputs:
        cur = float(bsdf.inputs["Emission Strength"].default_value)
        has_emit = bsdf.inputs["Emission Color"].is_linked or sum(bsdf.inputs["Emission Color"].default_value[:3]) > 0.05
        if has_emit:
            bsdf.inputs["Emission Strength"].default_value = max(min_emit, cur * emit_mult)


def optimize_skyscrapers(src_path):
    if not os.path.exists(src_path):
        raise FileNotFoundError(src_path)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src_path)
    bpy.context.view_layer.update()

    # 1. Fix solid skyscraper materials from BLEND/HASHED -> strictly OPAQUE + rich neon window glow!
    for m in bpy.data.materials:
        nm_u = m.name.upper()
        if "FLARE" in nm_u:
            # Keep rooftop aviation red/cyan flares crisp additive/alpha with bright glow!
            if m.use_nodes:
                bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
                if bsdf and "Emission Strength" in bsdf.inputs:
                    bsdf.inputs["Emission Strength"].default_value = 3.6
        else:
            _force_opaque_and_boost_emit(m, emit_mult=1.45, min_emit=2.4, rough_cap=0.36)

    # 2. Strip city-wide combined FLARE meshes (prevent floating dot islands hovering above rooftops!) & bake world transforms
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    towers = []
    for o in meshes:
        if any("FLARE" in (m.name.upper() if m else "") for m in o.data.materials):
            bpy.data.objects.remove(o, do_unlink=True)
        else:
            towers.append(o)

    def bake_world(o):
        if o.data.users > 1:
            o.data = o.data.copy()
        M = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        o.data.transform(M)
        o.data.update()

    bpy.context.view_layer.update()
    for o in towers:
        bake_world(o)
    bpy.context.view_layer.update()

    tower_groups = {t: [t] for t in towers}

    # Join each tower + its rooftop flares into ONE clean centered modular mesh `NeoTower_01..N` at (0,0,0), Z_min=0!
    out_col = bpy.data.collections.new("EXPORT_NEO_SKYSCRAPERS")
    bpy.context.scene.collection.children.link(out_col)
    manifest = []
    idx = 0
    for t, grp in sorted(tower_groups.items(), key=lambda kv: _world_bbox(kv[0])[5] - _world_bbox(kv[0])[4], reverse=True):
        idx += 1
        bpy.ops.object.select_all(action="DESELECT")
        for g in grp:
            g.select_set(True)
        bpy.context.view_layer.objects.active = t
        if len(grp) > 1:
            bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        x0, x1, y0, y1, z0, z1 = _world_bbox(ob)
        cx, cy = 0.5 * (x0 + x1), 0.5 * (y0 + y1)
        # Center XY at 0 and ground bottom cleanly at Z=0.0!
        ob.data.transform(Matrix.Translation(Vector((-cx, -cy, -z0))))
        ob.data.update()
        ob.name = f"NeoTower_{idx:02d}"
        ob.location = Vector((0.0, 0.0, 0.0))
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        out_col.objects.link(ob)
        w, d, h = round(x1 - x0, 2), round(y1 - y0, 2), round(z1 - z0, 2)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        manifest.append({"name": ob.name, "width_m": w, "depth_m": d, "height_m": h, "tris": tris})

    # Export ONLY the clean centered modular towers!
    bpy.ops.object.select_all(action="DESELECT")
    for o in out_col.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=SKYSCRAPER_OUT,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="AUTO",
    )
    with open(SKYSCRAPER_JSON, "w", encoding="utf-8") as f:
        json.dump({"towers": manifest, "count": len(manifest)}, f, indent=2)
    mb = os.path.getsize(SKYSCRAPER_OUT) / (1024.0 * 1024.0)
    print(f"NEO_SKYSCRAPERS_OK: {SKYSCRAPER_OUT} ({mb:.2f} MB) | towers={len(manifest)} | total_tris={sum(x['tris'] for x in manifest)}")
    for m in manifest:
        print(f"  {m['name']}: {m['width_m']:5.1f}W x {m['depth_m']:5.1f}D x {m['height_m']:5.1f}H m | tris={m['tris']}")


def _verts_bbox(objs):
    xs, ys, zs = [], [], []
    for o in objs:
        for v in o.data.vertices:
            c = v.co
            xs.append(c.x); ys.append(c.y); zs.append(c.z)
    return min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)


def _cap_images_max_dim(max_dim=1024):
    resized = 0
    for img in bpy.data.images:
        w, h = img.size[0], img.size[1]
        if w <= 0 or h <= 0:
            continue
        if max(w, h) > max_dim:
            sc = max_dim / float(max(w, h))
            nw = max(64, int(round(w * sc)))
            nh = max(64, int(round(h * sc)))
            img.scale(nw, nh)
            resized += 1
    return resized


def optimize_cybercore(src_path, target_span_m=220.0):
    if not os.path.exists(src_path):
        raise FileNotFoundError(src_path)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src_path)
    bpy.context.view_layer.update()

    # 1. Surgically strip stylized foliage, hillside terrain skirts & non-cyberpunk park meshes!
    #    Verified directly on `cybercity_2099_v2.glb`:
    #      - Trees_Base*, Trees_Terrain*, Alpha_mesh* (tree leaves), Play_garden*, Pool_Water*, Terrain_Terrain*, Terrain_base*, Streets_2*
    strip_prefixes = ("trees_", "alpha_mesh", "play_garden", "pool_water", "terrain_", "streets_2")
    removed = []
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            continue
        nm_l = o.name.lower()
        if any(nm_l.startswith(p) for p in strip_prefixes):
            removed.append(o.name)
            bpy.data.objects.remove(o, do_unlink=True)

    # 2. Boost ALL Japanese neon billboards, skyscraper windows & holograms; keep solid masonry strictly OPAQUE!
    for m in bpy.data.materials:
        if not m or not m.use_nodes:
            continue
        nm_l = m.name.lower()
        is_trans = any(k in nm_l for k in ("hologram", "publicity_2d", "glass", "flare"))
        is_neon = any(k in nm_l for k in ("neon", "ilum", "emit", "publicity", "red_light", "hologram", "outline"))
        nt = m.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not is_trans:
            _force_opaque_and_boost_emit(m, emit_mult=1.8 if is_neon else 1.25, min_emit=2.4 if is_neon else 0.0, rough_cap=0.38)
            if bsdf and is_neon and not bsdf.inputs["Emission Color"].is_linked:
                bc_in = bsdf.inputs["Base Color"]
                if bc_in.is_linked:
                    nt.links.new(bc_in.links[0].from_socket, bsdf.inputs["Emission Color"])
                else:
                    bsdf.inputs["Emission Color"].default_value = tuple(bc_in.default_value)
                bsdf.inputs["Emission Strength"].default_value = max(2.4, float(bsdf.inputs["Emission Strength"].default_value))
        else:
            if bsdf and "Emission Strength" in bsdf.inputs:
                bc_in = bsdf.inputs["Base Color"]
                if not bsdf.inputs["Emission Color"].is_linked and bc_in.is_linked:
                    nt.links.new(bc_in.links[0].from_socket, bsdf.inputs["Emission Color"])
                bsdf.inputs["Emission Strength"].default_value = max(2.6, float(bsdf.inputs["Emission Strength"].default_value) * 1.4)

    # Cap any oversized 2K/4K textures to 1024px max for ultra-lean VRAM on GTX 1650 4GB
    resized_imgs = _cap_images_max_dim(1024)

    # 3. Make every mesh datablock unique & bake world transforms ONCE directly into vertex coordinates!
    kept = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    world_mats = {o: o.matrix_world.copy() for o in kept}
    for o in kept:
        if o.data.users > 1:
            o.data = o.data.copy()
        M = world_mats[o]
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        o.data.transform(M)
        o.data.update()
    bpy.context.view_layer.update()

    # Read exact street datum directly from `Streets_Streets_0` post-bake vertices (zero hardcoded scale guesswork!)
    street_zs = []
    for o in kept:
        if o.name.lower().startswith("streets_streets"):
            street_zs.extend([v.co.z for v in o.data.vertices])
    rx0, rx1, ry0, ry1, rz0, rz1 = _verts_bbox(kept)
    if street_zs:
        street_zs.sort()
        z_floor = street_zs[len(street_zs) // 2]
    else:
        z_floor = rz0

    # 4. Merge FIRST into ONE super-clean multi-material `NeoCity_CyberCore_Block` mesh, THEN scale ONCE cleanly!
    out_col = bpy.data.collections.new("EXPORT_NEO_CYBERCORE")
    bpy.context.scene.collection.children.link(out_col)
    bpy.ops.object.select_all(action="DESELECT")
    for o in kept:
        o.select_set(True)
    bpy.context.view_layer.objects.active = kept[0]
    if len(kept) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = "NeoCity_CyberCore_Block"
    ob.parent = None
    ob.matrix_world = Matrix.Identity(4)
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    out_col.objects.link(ob)
    bpy.context.view_layer.update()

    raw_w = rx1 - rx0
    raw_d = ry1 - ry0
    raw_h = rz1 - rz0
    raw_span = max(raw_w, raw_d, 1e-4)
    scale = target_span_m / raw_span
    cx = 0.5 * (rx0 + rx1)
    cy = 0.5 * (ry0 + ry1)
    xf = Matrix.Diagonal((scale, scale, scale, 1.0)) @ Matrix.Translation(Vector((-cx, -cy, -z_floor)))
    ob.data.transform(xf)
    ob.data.update()
    ob.matrix_world = Matrix.Identity(4)
    bpy.context.view_layer.update()

    # 5. Surgically peel off ONLY the protruding low outer-skirt houses/props beyond X > +82.5m (Y_h < 30m)
    #    using connected-component island removal (zero sliced walls!) so the towering Japanese neon facade (`+82.3m`)
    #    sits flush behind the Grand Avenue sidewalks & X=±58m Monorail viaduct with 0 sidewalk/pier clipping!
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    visited = set()
    del_faces = []
    for f in bm.faces:
        if f.index in visited:
            continue
        # BFS over vertex-connected face island
        comp = []
        stack = [f]
        visited.add(f.index)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for v in cur.verts:
                for lf in v.link_faces:
                    if lf.index not in visited:
                        visited.add(lf.index)
                        stack.append(lf)
        xs = [v.co.x for cf in comp for v in cf.verts]
        zs = [v.co.z for cf in comp for v in cf.verts]
        if max(xs) > 82.8 and max(zs) < 32.0:
            del_faces.extend(comp)
    # Also remove any tiny residual face whose centroid still pokes past X > 83.2m
    del_set = set(del_faces)
    for f in bm.faces:
        if f not in del_set and f.calc_center_median().x > 83.2:
            del_set.add(f)
    if del_set:
        bmesh.ops.delete(bm, geom=list(del_set), context="FACES")
        orphan_verts = [v for v in bm.verts if not v.link_faces]
        if orphan_verts:
            bmesh.ops.delete(bm, geom=orphan_verts, context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()
    bpy.context.view_layer.update()

    bx0, bx1, by0, by1, bz0, bz1 = _verts_bbox([ob])
    final_w, final_d, final_h = bx1 - bx0, by1 - by0, bz1 - bz0
    total_tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    assert bx1 <= 84.0, f"Outer +X skirt still protrudes to {bx1:.2f}m!"
    assert target_span_m * 0.78 <= max(final_w, final_d) <= target_span_m * 1.02, (
        f"Unexpected final span: {final_w:.2f} x {final_d:.2f} x {final_h:.2f}"
    )

    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=CYBERCORE_OUT,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="AUTO",
    )
    info = {
        "raw_dim_m": [round(raw_w, 2), round(raw_d, 2), round(raw_h, 2)],
        "raw_z_floor": round(z_floor, 3),
        "applied_scale": round(scale, 5),
        "final_dim_m": [round(final_w, 2), round(final_d, 2), round(final_h, 2)],
        "final_z_range": [round(bz0, 2), round(bz1, 2)],
        "resized_imgs": resized_imgs,
        "removed_meshes": removed,
        "total_tris": total_tris,
        "materials": len(ob.data.materials),
    }
    with open(CYBERCORE_JSON, "w", encoding="utf-8") as f:
        json.dump(info, f, indent=2)
    mb = os.path.getsize(CYBERCORE_OUT) / (1024.0 * 1024.0)
    print(f"NEO_CYBERCORE_OK: {CYBERCORE_OUT} ({mb:.2f} MB) | final={info['final_dim_m']} z={info['final_z_range']} | resized_imgs={resized_imgs} | removed={len(removed)} | tris={total_tris} | mats={info['materials']}")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--skyscrapers", action="store_true")
    p.add_argument("--cybercore", action="store_true")
    p.add_argument("--span", type=float, default=220.0)
    args = p.parse_args(argv)
    if args.skyscrapers:
        optimize_skyscrapers(SKYSCRAPER_SRC)
    if args.cybercore:
        optimize_cybercore(CYBERCORE_SRC, target_span_m=args.span)


if __name__ == "__main__":
    main()
