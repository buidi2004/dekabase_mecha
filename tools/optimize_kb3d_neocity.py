#!/usr/bin/env python3
"""Optimize KitBash3D Mini Kit: Neo City (`kb3d_neocity-native.blend`) for Godot 4.x Vulkan.

Outputs:
  - assets/models/city/kb3d_neocity_buildings.glb (6 modular hero LG/MD buildings, centered X/Y=0, Z_min=0)
  - assets/models/city/kb3d_neocity_props.glb     (3 modular street kiosks/stalls SM_A/B/C)
  - work/kb3d_neocity_manifest.json               (exact metric dimensions + polycounts per mesh)

Optimizations for GTX 1650 4GB / Android compatibility:
  - Downscales 2K/4K PNG textures to 1024px (signage/screens/banners/decals) or 512px (tiled PBR) via Pillow
    into `work/kb3d_neocity_tex_opt/` so VRAM & GLB size stay compact.
  - Rewires KitBash3D Mix Shader glass materials directly to opaque glossy Principled BSDF (glTF drops Mix Shader).
  - Removes Height/Displacement nodes and unneeded alpha links on opaque building materials.
  - Wires & boosts neon/screen emissive textures for dramatic Neo-Tokyo night lighting under ACES/Glow.
  - Joins each building group into 1 multi-material mesh and collapses geometry to game-ready poly budgets.
"""

import argparse
import glob
import json
import os
import sys

import bpy
from mathutils import Matrix, Vector

try:
    from PIL import Image as PILImage
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "models", "city")
WORK_DIR = os.path.join(ROOT, "work")
TEX_CACHE = os.path.join(WORK_DIR, "kb3d_neocity_tex_opt")

BLDG_BUDGETS = {
    "KB3D_NEC_BldgLG_A_grp": ("KB3D_BldgLG_A", 28000),
    "KB3D_NEC_BldgLG_B_grp": ("KB3D_BldgLG_B", 22000),
    "KB3D_NEC_BldgLG_C_grp": ("KB3D_BldgLG_C", 26000),
    "KB3D_NEC_BldgMD_A_grp": ("KB3D_BldgMD_A", 14000),
    "KB3D_NEC_BldgMD_B_grp": ("KB3D_BldgMD_B", 16000),
    "KB3D_NEC_BldgMD_C_grp": ("KB3D_BldgMD_C", 20000),
}

PROP_BUDGETS = {
    "KB3D_NEC_BldgSM_A_grp": ("KB3D_PropSM_A", 4500),
    "KB3D_NEC_BldgSM_B_grp": ("KB3D_PropSM_B", 7000),
    "KB3D_NEC_BldgSM_C_grp": ("KB3D_PropSM_C", 7500),
}

HIGHRES_KEYS = ("banner", "screen", "decal", "letters")
EMIT_BOOST = {
    "KB3D_NEC_LightBlue": 4.8,
    "KB3D_NEC_LightRed": 4.6,
    "KB3D_NEC_LightWhite": 4.2,
    "KB3D_NEC_LightYellow": 4.4,
    "KB3D_NEC_LightsA": 4.2,
    "KB3D_NEC_Screens": 3.4,
    "KB3D_NEC_BannerA": 2.6,
    "KB3D_NEC_Letters": 3.6,
    "KB3D_NEC_GlassLamps": 3.5,
}
GLASS_MATS = {"KB3D_NEC_GlassTinted", "KB3D_NEC_GlassBlack", "KB3D_NEC_GlassBottle"}
ALPHA_CLIP_MATS = {"KB3D_NEC_DecalSheet", "KB3D_NEC_LeavesBush", "KB3D_NEC_TreeWlnutLeaf", "KB3D_NEC_BannerA"}


def _find_tex_index(search_roots):
    idx = {}
    for root in search_roots:
        if not root or not os.path.isdir(root):
            continue
        for pat in ("*.png", "*.jpg", "*.jpeg", "*.PNG", "*.JPG"):
            for p in glob.glob(os.path.join(root, "**", pat), recursive=True):
                idx[os.path.basename(p).lower()] = p
    return idx


def _optimize_tex(src_path, is_highres=False, is_normal=False):
    if not src_path or not os.path.exists(src_path):
        return None
    # Resize & optimize using pre-built cache (built by system python3 PIL) or Blender im.scale fallback
    os.makedirs(TEX_CACHE, exist_ok=True)
    max_sz = 1024 if is_highres else 512
    base = os.path.splitext(os.path.basename(src_path))[0]
    for cand_ext in (".jpg", ".png"):
        dst = os.path.join(TEX_CACHE, f"{base}_{max_sz}{cand_ext}")
        if os.path.exists(dst) and os.path.getsize(dst) > 0:
            return dst
    if not HAS_PIL:
        return src_path
    try:
        with PILImage.open(src_path) as im:
            w, h = im.size
            if max(w, h) > max_sz:
                scale = max_sz / float(max(w, h))
                nw = max(16, int(round(w * scale)))
                nh = max(16, int(round(h * scale)))
                im = im.resize((nw, nh), PILImage.Resampling.LANCZOS)
            if im.mode not in ("RGB", "RGBA", "L"):
                im = im.convert("RGBA" if "A" in im.getbands() else "RGB")
            im.save(dst, format="PNG", optimize=True)
        return dst
    except Exception as exc:
        print(f"[WARN] PIL resize failed for {src_path}: {exc}")
        return src_path


def _load_blender_img(path, colorspace="sRGB", cache=None):
    if cache is None:
        cache = {}
    key = (path, colorspace)
    if key in cache:
        return cache[key]
    im = bpy.data.images.load(path, check_existing=True)
    im.colorspace_settings.name = colorspace
    cache[key] = im
    return im


def _fix_materials(tex_index):
    img_cache = {}
    linked_count = 0
    missing_count = 0

    for mat in bpy.data.materials:
        if not mat.name.startswith("KB3D_NEC_"):
            continue
        if not mat.use_nodes:
            mat.use_nodes = True
        nt = mat.node_tree
        nodes = nt.nodes
        links = nt.links

        bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
        out = next((n for n in nodes if n.type == "OUTPUT_MATERIAL"), None)
        if not bsdf or not out:
            continue

        # Remove Height / Displacement links & nodes (unsupported by glTF)
        for lnk in list(out.inputs["Displacement"].links):
            links.remove(lnk)

        # Ensure Principled BSDF goes directly to Material Output (fixes Mix Shader glass!)
        for lnk in list(out.inputs["Surface"].links):
            links.remove(lnk)
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        is_highres = any(k in mat.name.lower() for k in HIGHRES_KEYS)

        # Re-path existing TEX_IMAGE nodes to optimized local textures
        for n in list(nodes):
            if n.type != "TEX_IMAGE" or not n.image:
                continue
            fname = os.path.basename(n.image.filepath.replace("\\", "/")) or n.image.name
            fn_low = fname.lower()
            if "_height" in fn_low or "_refraction" in fn_low:
                nodes.remove(n)
                continue
            src = tex_index.get(fn_low)
            if not src:
                base_low = os.path.splitext(fn_low)[0]
                for k, v in tex_index.items():
                    if os.path.splitext(k)[0] == base_low:
                        src = v
                        break
            if src:
                is_norm = "_normal" in fn_low
                is_color = "_basecolor" in fn_low or "_emissive" in fn_low
                opt = _optimize_tex(src, is_highres=is_highres, is_normal=is_norm)
                cs = "sRGB" if is_color else "Non-Color"
                n.image = _load_blender_img(opt, cs, img_cache)
                linked_count += 1
            else:
                missing_count += 1

        # Handle glass materials as crisp opaque dark reflective glass (0 alpha-sort cost!)
        if mat.name in GLASS_MATS:
            for lnk in list(bsdf.inputs["Alpha"].links):
                links.remove(lnk)
            bsdf.inputs["Alpha"].default_value = 1.0
            mat.blend_method = "OPAQUE"
            if not bsdf.inputs["Base Color"].is_linked:
                bsdf.inputs["Base Color"].default_value = (0.04, 0.08, 0.13, 1.0)
            bsdf.inputs["Metallic"].default_value = 0.72
            bsdf.inputs["Roughness"].default_value = 0.14
        elif mat.name in ALPHA_CLIP_MATS:
            mat.blend_method = "CLIP"
            if hasattr(mat, "alpha_threshold"):
                mat.alpha_threshold = 0.45
        else:
            for lnk in list(bsdf.inputs["Alpha"].links):
                links.remove(lnk)
            bsdf.inputs["Alpha"].default_value = 1.0
            mat.blend_method = "OPAQUE"

        # Boost emissive glow for Neo City night skyline!
        if mat.name in EMIT_BOOST:
            bsdf.inputs["Emission Strength"].default_value = EMIT_BOOST[mat.name]
            # If emissive texture exists but isn't linked, link it!
            if not bsdf.inputs["Emission Color"].is_linked:
                em_key = f"{mat.name}_emissive.png".lower()
                if em_key in tex_index:
                    opt = _optimize_tex(tex_index[em_key], is_highres=is_highres, is_normal=False)
                    tn = nodes.new("ShaderNodeTexImage")
                    tn.image = _load_blender_img(opt, "sRGB", img_cache)
                    links.new(tn.outputs["Color"], bsdf.inputs["Emission Color"])
        elif bsdf.inputs["Emission Color"].is_linked:
            bsdf.inputs["Emission Strength"].default_value = max(
                float(bsdf.inputs["Emission Strength"].default_value), 2.0
            )

        # Slightly clamp roughness on metal/concrete so wet night sky reflects cleanly
        if not bsdf.inputs["Roughness"].is_linked and bsdf.inputs["Roughness"].default_value > 0.65:
            bsdf.inputs["Roughness"].default_value = 0.60

    print(f"[MAT] Re-linked {linked_count} textures, {missing_count} missing refs")


def _world_bbox(obj):
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    return min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)


def _bake_world(o):
    if o.data.users > 1:
        o.data = o.data.copy()
    M = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = Matrix.Identity(4)
    o.data.transform(M)
    o.data.update()


def _export_groups(budget_map, out_glb, manifest_list, category):
    groups = {}
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            continue
        top = o
        while top.parent:
            top = top.parent
        if top.name in budget_map:
            groups.setdefault(top.name, []).append(o)

    exported = []
    for grp_name, (out_name, target_polys) in sorted(budget_map.items()):
        objs = groups.get(grp_name, [])
        if not objs:
            print(f"[WARN] Group not found: {grp_name}")
            continue
        for o in objs:
            _bake_world(o)
        # Clear pre-existing modifiers before joining/decimating so Decimate is always clean & first
        for o in objs:
            o.modifiers.clear()
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = out_name
        obj.data.name = f"{out_name}_Mesh"

        # Center X/Y=0, ground Z_min=0
        x0, x1, y0, y1, z0, z1 = _world_bbox(obj)
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y0 + y1)
        shift = Matrix.Translation(Vector((-cx, -cy, -z0)))
        obj.data.transform(shift)
        obj.data.update()

        orig_polys = len(obj.data.polygons)
        if orig_polys > target_polys:
            ratio = max(0.05, float(target_polys) / float(orig_polys))
            mod = obj.modifiers.new(name="Decimate", type="DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = ratio
            mod.use_collapse_triangulate = False
            bpy.ops.object.modifier_apply(modifier=mod.name)

        final_polys = len(obj.data.polygons)
        x0, x1, y0, y1, z0, z1 = _world_bbox(obj)
        size_xyz = [round(x1 - x0, 2), round(y1 - y0, 2), round(z1 - z0, 2)]
        print(f"[EXPORT] {out_name}: {orig_polys:,} -> {final_polys:,} polys | size={size_xyz}m (Blender XYZ)")
        manifest_list.append({
            "name": out_name,
            "source_group": grp_name,
            "category": category,
            "orig_polys": orig_polys,
            "final_polys": final_polys,
            "width_x": size_xyz[0],
            "depth_z_godot": size_xyz[1],
            "height_y_godot": size_xyz[2],
            "materials": [m.name for m in obj.data.materials if m],
        })
        exported.append(obj)

    if not exported:
        print(f"[WARN] Nothing exported for {out_glb}")
        return

    bpy.ops.object.select_all(action="DESELECT")
    for o in exported:
        o.select_set(True)
    bpy.context.view_layer.objects.active = exported[0]
    os.makedirs(os.path.dirname(out_glb), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_jpeg_quality=82,
        export_keep_originals=False,
    )
    sz_mb = os.path.getsize(out_glb) / (1024.0 * 1024.0)
    print(f"[DONE] Wrote {out_glb} ({sz_mb:.2f} MB)")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--blend", default=os.path.join(WORK_DIR, "kb3d_neocity_raw", "kb3d_neocity-native.blend"))
    ap.add_argument("--tex-dir", default=os.path.join(WORK_DIR, "kb3d_neocity_raw"))
    args = ap.parse_args(argv)

    print(f"[INFO] Opening {args.blend} (PIL={HAS_PIL})")
    bpy.ops.wm.open_mainfile(filepath=args.blend)

    # Remove default Cube / cameras / lights so only clean Neo City assets are exported
    for o in list(bpy.data.objects):
        if o.name == "Cube" or o.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(o, do_unlink=True)

    tex_index = _find_tex_index([args.tex_dir, os.path.join(WORK_DIR, "kb3d_neocity_raw")])
    print(f"[INFO] Indexed {len(tex_index)} texture files")
    _fix_materials(tex_index)

    manifest = []
    _export_groups(
        BLDG_BUDGETS,
        os.path.join(OUT_DIR, "kb3d_neocity_buildings.glb"),
        manifest,
        "building",
    )
    _export_groups(
        PROP_BUDGETS,
        os.path.join(OUT_DIR, "kb3d_neocity_props.glb"),
        manifest,
        "prop",
    )
    mpath = os.path.join(WORK_DIR, "kb3d_neocity_manifest.json")
    with open(mpath, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"[DONE] Manifest saved to {mpath}")


if __name__ == "__main__":
    main()
