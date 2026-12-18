#!/usr/bin/env python3
"""Export movie-grade DekaBase Crawler (Form 2 · 44.0m H x 81.7m L x 51.56m W 1:1) to game-ready
glTF 2.0 (.glb) for Godot 4.8 Forward+:
  - Consolidates 01_DekaBase_Crawler sub-collections into 6 clean delivery meshes
    (AR_DekaBase_Crawler_*_LOD0 / _LOD1), applying modifiers, removing degenerate faces,
    ensuring exact min_z == 0.000m, clean UVs, and zero '.001' names.
  - Preserves ALL 10 packed 2K PBR textures while detaching Cycles-only procedural links.
  - Exports:
      assets/models/dekabase_crawler.glb       (LOD0 Hero Mobile Fortress)
      assets/models/dekabase_crawler_lod1.glb  (LOD1 Optimized Distant Variant)
      assets/models/dekabase_crawler_manifest.json

Run headlessly:
    blender --background blender/dekabase_crawler.blend --python tools/export_dekabase_crawler_glb.py
"""
import json
import os
import sys
import bpy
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


def export_crawler():
    # Set crisp Godot real-time PBR daytime emission values
    set_em("Mat_HQ_CurtainGlass", 0.14)
    set_em("Mat_HQ_GoldWindow", 0.45)
    set_em("Mat_Crawler_GreenBeam", 1.35)
    set_em("Mat_Siren_Core", 1.10)
    set_em("Mat_Siren_Red", 0.12)
    set_em("Mat_HQ_RoofRedPanel", 0.08)

    saved_links, saved_trans = hq_exp.detach_cycles_only_nodes()
    deps = bpy.context.evaluated_depsgraph_get()

    exp_col = bpy.data.collections.new("_EXPORT_CRAWLER_TEMP")
    bpy.context.scene.collection.children.link(exp_col)

    groups = [
        ("02_CRWL_FrontTorso",         "AR_DekaBase_Crawler_FrontTorso_LOD0"),
        ("03_CRWL_FrontWingTreads",    "AR_DekaBase_Crawler_FrontWingTreads_LOD0"),
        ("04_CRWL_DogHead_Roof",       "AR_DekaBase_Crawler_DogHeadRoof_LOD0"),
        ("05_CRWL_MidWaist_Coupling",  "AR_DekaBase_Crawler_MidWaist_LOD0"),
        ("06_CRWL_RearHulls_Treads",   "AR_DekaBase_Crawler_RearHullsTreads_LOD0"),
        ("07_CRWL_PopUp_GreenTurrets", "AR_DekaBase_Crawler_GreenTurrets_LOD0"),
    ]
    lod0_objs = []
    for src, out_nm in groups:
        m = hq_exp.build_consolidated_mesh(src, out_nm, exp_col, deps)
        if m:
            lod0_objs.append(m)

    # Verify exact bounds & snap min_z to 0.000m
    xs, ys, zs = [], [], []
    for o in lod0_objs:
        for v in o.data.vertices:
            xs.append(v.co.x); ys.append(v.co.y); zs.append(v.co.z)
    z_shift = -min(zs)
    if abs(z_shift) > 1e-6:
        for o in lod0_objs:
            for v in o.data.vertices:
                v.co.z += z_shift
            o.data.update()
        zs = [z + z_shift for z in zs]

    lod0_tris = hq_exp.count_tris(lod0_objs)
    lod0_names = [o.name for o in lod0_objs]

    # Export LOD0
    bpy.ops.object.select_all(action="DESELECT")
    for o in lod0_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = lod0_objs[0]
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

    # Build & export LOD1 (~28% polycount via Planar/Collapse decimate preserving UVs & materials)
    lod1_objs = []
    for o in lod0_objs:
        o1 = o.copy()
        o1.data = o.data.copy()
        o1.name = o.name.replace("_LOD0", "_LOD1")
        o1.data.name = o1.name
        exp_col.objects.link(o1)
        dec = o1.modifiers.new("Decimate", "DECIMATE")
        dec.decimate_type = "COLLAPSE"
        dec.ratio = 0.28
        dec.delimit = {"MATERIAL", "UV"}
        bpy.context.view_layer.objects.active = o1
        bpy.ops.object.modifier_apply(modifier="Decimate")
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

    # Clean up temporary export objects & restore Cycles nodes
    for o in list(exp_col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.collections.remove(exp_col)
    hq_exp.restore_cycles_nodes(saved_links, saved_trans)

    mb0 = round(os.path.getsize(GLB_LOD0) / 1e6, 2)
    mb1 = round(os.path.getsize(GLB_LOD1) / 1e6, 2)
    manifest = {
        "asset": "AR_DekaBase_Crawler",
        "category": "vehicle / mobile_fortress",
        "scale_unit": "1 unit = 1 meter (Blender Z-up -Y forward -> glTF +Y up)",
        "bounds_meters": {
            "x": [round(min(xs), 3), round(max(xs), 3)],
            "y": [round(min(ys), 3), round(max(ys), 3)],
            "z": [round(min(zs), 4), round(max(zs), 4)],
            "width_total_m": round(max(xs) - min(xs), 3),
            "length_total_m": round(max(ys) - min(ys), 3),
            "height_total_m": round(max(zs) - min(zs), 3),
        },
        "exports": {
            "lod0": {"path": "assets/models/dekabase_crawler.glb", "meshes": lod0_names, "tris": lod0_tris, "size_mb": mb0},
            "lod1": {"path": "assets/models/dekabase_crawler_lod1.glb", "tris": lod1_tris, "size_mb": mb1},
        },
        "references": [
            "User uploaded 3D spatial blockout (references/crawler/user_crawler_ref.glb)",
            "Pass 7 DekaBase HQ CAD modules (blender/dekabase_hq.blend)",
            "Wotafa 1080p DX Crawler 360-deg review (wc_side34_1080p, wc_turret_1080p)",
            "Bandai DX Crawler orthos (merc_b_06/07/08.jpg) & Toei Ep.49/Crawler HD frames (crwl_head_04, ep49 e_005)",
        ],
    }
    with open(MANIFEST_OUT, "w") as f:
        json.dump(manifest, f, indent=2)
    print(f"CRAWLER_GLB_EXPORT_OK: LOD0={lod0_tris} tris ({mb0} MB) | LOD1={lod1_tris} tris ({mb1} MB)")
    print(f"  BOUNDS: W={manifest['bounds_meters']['width_total_m']}m L={manifest['bounds_meters']['length_total_m']}m H={manifest['bounds_meters']['height_total_m']}m minZ={manifest['bounds_meters']['z'][0]}m")


if __name__ == "__main__":
    export_crawler()
