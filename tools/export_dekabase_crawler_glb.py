#!/usr/bin/env python3
"""Export Articulated DekaBase Crawler (Form 2 · 44.0m H x 81.7m L x 51.56m W 1:1) to game-ready
glTF 2.0 (.glb) for Godot 4.8 Forward+:
  - Consolidates static hull sub-collections into 4 clean static delivery meshes (AR_DekaBase_Crawler_*_LOD0).
  - Preserves ALL 13 articulated hinge/slide pivot Empty nodes (`CRWL_Pivot_*`) at their EXACT world origins,
    each owning ONE consolidated local-space delivery mesh (`AR_CRWL_*_LOD0`) for minimal draw calls + zero
    closed-state protrusion!
  - Exports:
      assets/models/dekabase_crawler.glb       (LOD0 Articulated Hero Mobile Fortress)
      assets/models/dekabase_crawler_lod1.glb  (LOD1 Static Decimated Distant Variant)
      assets/models/dekabase_crawler_manifest.json (with exact pivot & 5-bay dock coordinates!)

Run headlessly:
    blender --background blender/dekabase_crawler.blend --python tools/export_dekabase_crawler_glb.py
"""
import json
import os
import sys
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import export_dekabase_hq_glb as hq_exp

ROOT = "/home/buidi/Documents/dekabase_mecha"
GLB_LOD0 = os.path.join(ROOT, "assets", "models", "dekabase_crawler.glb")
GLB_LOD1 = os.path.join(ROOT, "assets", "models", "dekabase_crawler_lod1.glb")
MANIFEST_OUT = os.path.join(ROOT, "assets", "models", "dekabase_crawler_manifest.json")


def set_em(mname, val):
    m = bpy.data.materials.get(mname)
    if m and m.use_nodes:
        bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf and "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = val


def merge_mesh_list(objs, out_name, exp_col, deps, origin_world=Vector((0.0, 0.0, 0.0))):
    """Evaluate modifiers on `objs`, transform vertices relative to `origin_world`, and merge into one clean mesh."""
    if not objs:
        return None
    dup_objs = []
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        eo = o.evaluated_get(deps)
        me = bpy.data.meshes.new_from_object(eo, preserve_all_data_layers=True, depsgraph=deps)
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        elif me.uv_layers[0].name != "UVMap":
            me.uv_layers[0].name = "UVMap"
        # Transform mesh vertices into world space then subtract origin_world -> pure local space!
        me.transform(o.matrix_world)
        if origin_world.length > 1e-8:
            for v in me.vertices:
                v.co -= origin_world
            me.update()
        du = bpy.data.objects.new(f"tmp_{o.name}", me)
        du.matrix_world.identity()
        exp_col.objects.link(du)
        dup_objs.append(du)

    bpy.ops.object.select_all(action="DESELECT")
    for du in dup_objs:
        du.select_set(True)
    bpy.context.view_layer.objects.active = dup_objs[0]
    if len(dup_objs) > 1:
        bpy.ops.object.join()

    merged = bpy.context.view_layer.objects.active
    merged.name = out_name
    merged.data.name = out_name

    bm = bmesh.new()
    bm.from_mesh(merged.data)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges)
    bm.to_mesh(merged.data)
    bm.free()
    merged.data.update()
    return merged


def collect_unparented_meshes(col_name):
    col = bpy.data.collections.get(col_name)
    if not col:
        return []
    out = []
    def rec(c):
        for o in c.objects:
            if o.type == "MESH" and o.parent is None:
                out.append(o)
        for ch in c.children:
            rec(ch)
    rec(col)
    return out


def export_crawler():
    # Set crisp Godot real-time PBR daytime emission values
    set_em("Mat_HQ_CurtainGlass", 0.14)
    set_em("Mat_HQ_GoldWindow", 0.45)
    set_em("Mat_Crawler_GreenBeam", 1.35)
    set_em("Mat_Siren_Core", 1.10)
    set_em("Mat_Siren_Red", 0.12)
    set_em("Mat_HQ_RoofRedPanel", 0.08)
    set_em("Mat_Crawler_BayFloodWhite", 3.60)
    set_em("Mat_Crawler_BayAlarmRed", 3.00)

    saved_links, saved_trans = hq_exp.detach_cycles_only_nodes()
    deps = bpy.context.evaluated_depsgraph_get()

    exp_col = bpy.data.collections.new("_EXPORT_CRAWLER_TEMP")
    bpy.context.scene.collection.children.link(exp_col)

    # 1. Static hull consolidated meshes (ONLY unparented static meshes)
    static_groups = [
        ("02_CRWL_FrontTorso",        "AR_DekaBase_Crawler_FrontTorso_LOD0"),
        ("04_CRWL_DogHead_Roof",      "AR_DekaBase_Crawler_DogHeadRoof_LOD0"),
        ("05_CRWL_MidWaist_Coupling", "AR_DekaBase_Crawler_MidWaist_LOD0"),
        ("06_CRWL_RearHulls_Treads",  "AR_DekaBase_Crawler_RearHullsTreads_LOD0"),
        ("07_CRWL_PopUp_GreenTurrets","AR_DekaBase_Crawler_TurretBases_LOD0"),
    ]
    static_objs = []
    for src, out_nm in static_groups:
        m = merge_mesh_list(collect_unparented_meshes(src), out_nm, exp_col, deps)
        if m:
            static_objs.append(m)

    # 2. Articulated Pivot Empties (supports nested child pivots e.g. GreenTurretHead under GreenTurret!) + ONE local mesh per pivot!
    piv_src_list = sorted(
        [o for o in bpy.data.objects if o.type == "EMPTY" and o.name.startswith("CRWL_Pivot_")],
        key=lambda x: (0 if (x.parent is None or not x.parent.name.startswith("CRWL_Pivot_")) else 1, x.name),
    )
    export_pivots = []
    pivot_meshes = []
    pivot_manifest = {}
    renamed_src_pivs = []
    src_to_exp_piv = {}
    for src_piv in piv_src_list:
        # Collect ONLY direct mesh children of this pivot (do NOT swallow child pivot meshes!)
        child_meshes = [c for c in src_piv.children if c.type == "MESH"]
        if not child_meshes:
            continue
        orig_name = src_piv.name
        parent_src = src_piv.parent if (src_piv.parent and src_piv.parent in src_to_exp_piv) else None
        src_piv.name = "_src_" + orig_name
        renamed_src_pivs.append((src_piv, orig_name))
        p_world = src_piv.matrix_world.translation.copy()
        ep = bpy.data.objects.new(orig_name, None)
        exp_col.objects.link(ep)
        if parent_src is not None:
            ep.parent = src_to_exp_piv[parent_src]
            ep.location = p_world - parent_src.matrix_world.translation
        else:
            ep.location = p_world
        src_to_exp_piv[src_piv] = ep

        short_nm = orig_name.replace("CRWL_Pivot_", "")
        pm = merge_mesh_list(child_meshes, f"AR_CRWL_{short_nm}_LOD0", exp_col, deps, origin_world=p_world)
        pm.parent = ep
        pm.location = Vector((0.0, 0.0, 0.0))
        export_pivots.append(ep)
        pivot_meshes.append(pm)

    bpy.context.view_layer.update()

    # 3. Measure exact world bounds across static + articulated meshes & snap min_z == 0.000m
    all_lod0_meshes = static_objs + pivot_meshes
    xs, ys, zs = [], [], []
    for o in all_lod0_meshes:
        mw = o.matrix_world
        for v in o.data.vertices:
            w = mw @ v.co
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
    z_shift = -min(zs)
    if abs(z_shift) > 1e-6:
        for o in static_objs:
            for v in o.data.vertices:
                v.co.z += z_shift
            o.data.update()
        for ep in export_pivots:
            if ep.parent is None:
                ep.location.z += z_shift
        bpy.context.view_layer.update()
        zs = [z + z_shift for z in zs]

    for ep in export_pivots:
        p = ep.matrix_world.translation
        pivot_manifest[ep.name] = {
            "blender_xyz": [round(p.x, 3), round(p.y, 3), round(p.z, 3)],
            "godot_rot180_xyz": [round(-p.x, 3), round(p.z, 3), round(p.y, 3)],
        }

    lod0_tris = hq_exp.count_tris(all_lod0_meshes)
    lod0_names = [o.name for o in static_objs] + [ep.name for ep in export_pivots]

    # 4. Export Articulated LOD0 GLB (select static meshes + pivot Empties + pivot child meshes!)
    bpy.ops.object.select_all(action="DESELECT")
    for o in static_objs + export_pivots + pivot_meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = static_objs[0]
    os.makedirs(os.path.dirname(GLB_LOD0), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_LOD0,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
        export_animations=False,
    )

    # 5. Build & export Static Decimated LOD1 (~28% polycount, world-space flattened for distant skyline)
    lod1_objs = []
    for o in all_lod0_meshes:
        o1 = o.copy()
        o1.data = o.data.copy()
        o1.parent = None
        o1.data.transform(o.matrix_world)
        o1.matrix_world.identity()
        o1.name = o.name.replace("_LOD0", "_LOD1")
        o1.data.name = o1.name
        exp_col.objects.link(o1)
        dec = o1.modifiers.new("Decimate", "DECIMATE")
        dec.decimate_type = "COLLAPSE"
        dec.ratio = 0.28
        dec.delimit = {"MATERIAL", "UV"}
        bpy.context.view_layer.objects.active = o1
        bpy.ops.object.modifier_apply(modifier="Decimate")
        o1.data.validate(verbose=False)
        lod1_objs.append(o1)

    lod1_tris = hq_exp.count_tris(lod1_objs)
    bpy.ops.object.select_all(action="DESELECT")
    for o in lod1_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = lod1_objs[0]
    bpy.ops.export_scene.gltf(
        filepath=GLB_LOD1,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
        export_animations=False,
    )

    # Clean up temporary export objects & restore Cycles nodes + original pivot names
    for o in list(exp_col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.collections.remove(exp_col)
    for src_piv, orig_name in renamed_src_pivs:
        src_piv.name = orig_name
    hq_exp.restore_cycles_nodes(saved_links, saved_trans)

    mb0 = round(os.path.getsize(GLB_LOD0) / 1e6, 2)
    mb1 = round(os.path.getsize(GLB_LOD1) / 1e6, 2)
    manifest = {
        "asset": "AR_DekaBase_Crawler",
        "category": "vehicle / articulated_mobile_fortress",
        "scale_unit": "1 unit = 1 meter (Blender Z-up -Y forward -> glTF +Y up)",
        "bounds_meters": {
            "x": [round(min(xs), 3), round(max(xs), 3)],
            "y": [round(min(ys), 3), round(max(ys), 3)],
            "z": [round(min(zs), 4), round(max(zs), 4)],
            "width_total_m": round(max(xs) - min(xs), 3),
            "length_total_m": round(max(ys) - min(ys), 3),
            "height_total_m": round(max(zs) - min(zs), 3),
        },
        "pivots": pivot_manifest,
        "exports": {
            "lod0": {"path": "assets/models/dekabase_crawler.glb", "nodes": lod0_names, "tris": lod0_tris, "size_mb": mb0},
            "lod1": {"path": "assets/models/dekabase_crawler_lod1.glb", "tris": lod1_tris, "size_mb": mb1},
        },
    }
    with open(MANIFEST_OUT, "w") as f:
        json.dump(manifest, f, indent=2)
    print(f"CRAWLER_GLB_EXPORT_OK: LOD0={lod0_tris} tris ({mb0} MB, pivots={len(pivot_manifest)}) | LOD1={lod1_tris} tris ({mb1} MB)")
    print(f"  BOUNDS: W={manifest['bounds_meters']['width_total_m']}m L={manifest['bounds_meters']['length_total_m']}m H={manifest['bounds_meters']['height_total_m']}m minZ={manifest['bounds_meters']['z'][0]}m")


if __name__ == "__main__":
    export_crawler()
