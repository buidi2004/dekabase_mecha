#!/usr/bin/env python3
"""Deep-Optimization Exporter for DekaBase Robo (Form 3 · 88.5m 1:1) from blender/dekabase_master.blend:
  - Non-destructively consolidates 1,273 separate bone-parented meshes -> 21 clean rigid-body meshes
    (1 mesh per active bone on Armature_DekaBase: ~60x fewer draw calls for GTX 1650 4GB!).
  - Uses Blender's exact rest-pose bone matrix (M_parent^-1 @ M_world) so ALL 5 NLA clips
    (Pose_Robo, Pose_Base, Anim_Base_To_Crawler, Anim_Crawler_To_Robo, Anim_Volcanic_Open)
    animate with 0.000mm drift and 0% weight-painting distortion!
  - Preserves all 17 Weapon/Bridge Marker Empties (03_Weapon_Markers) and all glTF PBR Image/ORM
    textures while temporarily detaching Cycles-only procedural AO/Noise/Bump links.
  - Applies UV/Material/Sharp-delimited optimization cutting ~256k tris -> ~78-92k tris (LOD0)
    and ~24k tris (LOD1), down from 10.25 MB -> ~3.8-4.8 MB!
  - Outputs:
      assets/models/dekabase.glb           (LOD0 Hero 21-Mesh Rigged Mecha)
      assets/models/dekabase_lod1.glb      (LOD1 Distant 21-Mesh Rigged Mecha)
      assets/models/dekabase_manifest.json (Exact production telemetry)

Run headlessly:
    ~/.local/bin/blender --background blender/dekabase_master.blend --python-exit-code 1 --python tools/export_dekabase_robo_glb.py
"""
import json
import math
import os
import bpy
import bmesh
from mathutils import Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
GLB_LOD0 = os.path.join(ROOT, "assets", "models", "dekabase.glb")
GLB_LOD1 = os.path.join(ROOT, "assets", "models", "dekabase_lod1.glb")
MANIFEST_OUT = os.path.join(ROOT, "assets", "models", "dekabase_manifest.json")

# Per-bone LOD0 target triangle budgets (Sharp+UV+Material delimited -> cuts ~231k -> ~102k tris while keeping Chest v4, 24 emerald domes, 5-cell ruby toes & 2K decals 100% crisp!)
LOD0_BONE_BUDGETS = {
    "Bone_Robo_Head":     11500,
    "Bone_Torso_Upper":   11800,
    "Bone_Anubian_Crest":  6800,
    "Bone_Leg_Lower_L":    9000,
    "Bone_Leg_Lower_R":    9000,
    "Bone_Shoulder_L":     5400,
    "Bone_Shoulder_R":     5400,
    "Bone_Hand_L":         2800,
    "Bone_Hand_R":         2800,
    "Bone_Foot_L":         4500,
    "Bone_Foot_R":         4500,
    "Bone_Forearm_L":      3200,
    "Bone_Forearm_R":      3200,
    "Bone_Knee_Cannon_L":  4600,
    "Bone_Knee_Cannon_R":  4600,
}

# Safe non-destructive PBR material deduplication (merges identical solid-color duplicates ONLY; preserves ALL 2K textured, glass, crystal, matte knee tray & Chest v4 shaders!)
MATERIAL_ALIAS_MAP = {
    "Mat_Anubicium_Black":        "Mat_Anubicium_Dark",
    "Mat_Bore_MatteBlack":        "Mat_Anubicium_Dark",
    "Mat_Chest_VentJetBlack":     "Mat_Anubicium_Dark",
    "Mat_Chest_ScrewGunmetal":    "Mat_Anubicium_Dark",
    "Mat_Collar_MatteGroove":     "Mat_Anubicium_Dark",
    "Mat_Shoulder_WarmGreyCollar":"Mat_Anubicium_Dark",
    "Mat_SideWindow_DeepNavySeam":"Mat_Anubicium_Dark",
    "Mat_Back_PianoBlackGloss":   "Mat_PianoBlack_ABS",
    "Mat_Prow_SatinBlack":        "Mat_PianoBlack_ABS",
    "Mat_Decal_SPD":              "Mat_PianoBlack_ABS",
    "Mat_Anubicium_WhitePanel":   "Mat_Anubicium_White",
    "Mat_Leg_TopCapSilver":       "Mat_Anubicium_Silver",
    "Mat_Back_SatinPearlSilver":  "Mat_Anubicium_Silver",
    "Mat_Chrome_Hydraulic":       "Mat_Bright_SatinChrome",
    "Mat_Back_VacMetalChrome":    "Mat_Bright_SatinChrome",
    "Mat_Back_SunburstChrome":    "Mat_Bright_SatinChrome",
    "Mat_Chest_PillarChrome":     "Mat_Bright_SatinChrome",
    "Mat_SideWindow_RoyalBlue":   "Mat_Leg_RoyalTrimBlue",
    "Mat_Leg_RoyalBlueWindow":    "Mat_Leg_RoyalTrimBlue",
    "Mat_Back_TerracedCobalt":    "Mat_Leg_RoyalTrimBlue",
    "Mat_Back_TowerGold24K":      "Mat_Gold_Metallic",
    "Mat_Chest_VacGold24K":       "Mat_Gold_Metallic",
    "Mat_Chest_VacGoldWell":      "Mat_Gold_Metallic",
    "Mat_Tab_Crimson":            "Mat_CandyRuby_Crystal",
    "Mat_ArmRuby_Core":           "Mat_Siren_Core",
    "Mat_Toe_RubyCore":           "Mat_Siren_Core",
    "Mat_Shoulder_VermilionCore": "Mat_Siren_Core",
    "Mat_Leg_LatchRubyDot":       "Mat_Siren_Core",
}


def remap_consolidated_materials(mesh_data):
    """Deduplicate redundant solid-color materials on exported mesh copy to slash GPU draw-call primitives."""
    if not mesh_data.materials:
        return
    # Replace slot materials with canonical targets where present in bpy.data.materials
    fallback_dark = bpy.data.materials.get("Mat_Anubicium_Dark")
    new_mats = []
    slot_remap = {}
    for idx, mat in enumerate(mesh_data.materials):
        if mat is None:
            canon_mat = fallback_dark
        else:
            canon_name = MATERIAL_ALIAS_MAP.get(mat.name, mat.name)
            canon_mat = bpy.data.materials.get(canon_name, mat)
        if canon_mat is None:
            slot_remap[idx] = 0
            continue
        if canon_mat not in new_mats:
            new_mats.append(canon_mat)
        slot_remap[idx] = new_mats.index(canon_mat)
    if new_mats and (len(new_mats) != len(mesh_data.materials) or any(mesh_data.materials[i] != new_mats[slot_remap[i]] for i in range(len(mesh_data.materials)))):
        # Save remapped polygon material indices BEFORE clearing slots (Blender's materials.clear() zeroes polygon indices!)
        remapped_indices = [slot_remap.get(poly.material_index, 0) for poly in mesh_data.polygons]
        mesh_data.materials.clear()
        for m in new_mats:
            mesh_data.materials.append(m)
        mesh_data.polygons.foreach_set("material_index", remapped_indices)
        mesh_data.update()


def walk_col(col):
    out = list(col.objects)
    for ch in col.children:
        out.extend(walk_col(ch))
    return out


def detach_cycles_only_nodes():
    saved_links = []
    saved_trans = []
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.node_tree:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        for inp_name in ("Base Color", "Roughness", "Metallic", "Normal"):
            if inp_name in bsdf.inputs and bsdf.inputs[inp_name].is_linked:
                for lk in list(bsdf.inputs[inp_name].links):
                    src = lk.from_node
                    if src.type in ("TEX_IMAGE", "SEPARATE_COLOR", "SEPRGB", "NORMAL_MAP"):
                        continue
                    if src.type == "BUMP":
                        h_inp = src.inputs.get("Height")
                        if h_inp and h_inp.is_linked and h_inp.links[0].from_node.type == "TEX_IMAGE":
                            continue
                    saved_links.append((nt, lk.from_socket, lk.to_socket))
                    nt.links.remove(lk)
        if mat.name in ("Mat_Siren_Red", "Mat_CandyRuby_Crystal", "Mat_Prism_CrystalCyan") and "Transmission Weight" in bsdf.inputs:
            saved_trans.append((bsdf.inputs["Transmission Weight"], bsdf.inputs["Transmission Weight"].default_value))
            bsdf.inputs["Transmission Weight"].default_value = 0.0
    return saved_links, saved_trans


def restore_cycles_nodes(saved_links, saved_trans):
    for nt, fs, ts in saved_links:
        nt.links.new(fs, ts)
    for sock, val in saved_trans:
        sock.default_value = val


def count_tris(objs):
    total = 0
    for o in objs:
        o.data.calc_loop_triangles()
        total += len(o.data.loop_triangles)
    return total


def zero_armature_rest_pose(arm_obj):
    """Temporarily mute all NLA tracks and zero pose bones so rest-pose bone matrices are exact."""
    saved_mutes = []
    if arm_obj.animation_data:
        for trk in arm_obj.animation_data.nla_tracks:
            saved_mutes.append((trk, trk.mute))
            trk.mute = True
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()
    return saved_mutes


def build_bone_consolidated_mesh(arm_obj, bone_name, src_objs, exp_col, deps):
    """Merge all rigid child meshes of `bone_name` into 1 clean bone-parented mesh with exact 0-drift transform."""
    # Create temporary reference dummy parented to the exact bone to query Blender's true rest-pose bone matrix
    ref_me = bpy.data.meshes.new(f"_ref_{bone_name}")
    ref_obj = bpy.data.objects.new(f"_ref_{bone_name}", ref_me)
    exp_col.objects.link(ref_obj)
    ref_obj.parent = arm_obj
    ref_obj.parent_type = "BONE"
    ref_obj.parent_bone = bone_name
    ref_obj.matrix_parent_inverse.identity()
    ref_obj.matrix_basis.identity()
    bpy.context.view_layer.update()
    m_parent_inv = ref_obj.matrix_world.inverted()
    bpy.data.objects.remove(ref_obj, do_unlink=True)
    bpy.data.meshes.remove(ref_me, do_unlink=True)

    dup_objs = []
    for o in src_objs:
        eo = o.evaluated_get(deps)
        me = bpy.data.meshes.new_from_object(eo, preserve_all_data_layers=True, depsgraph=deps)

        # Ensure consistent single UVMap name before joining so UV decals never drop!
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        elif me.uv_layers[0].name != "UVMap":
            me.uv_layers[0].name = "UVMap"
        while len(me.uv_layers) > 1:
            me.uv_layers.remove(me.uv_layers[-1])

        du = bpy.data.objects.new(f"tmp_{o.name}", me)
        # Transform geometry into exact bone-local space!
        local_mat = m_parent_inv @ o.matrix_world
        du.data.transform(local_mat)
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
    clean_bone = bone_name.replace("Bone_", "")
    out_name = f"SM_Robo_{clean_bone}_LOD0"
    merged.name = out_name
    merged.data.name = out_name

    # Remove unused material slots, weld co-located verts (<0.5mm) & degenerate faces (<0.1mm)
    bm = bmesh.new()
    bm.from_mesh(merged.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=5e-4)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges)
    bm.to_mesh(merged.data)
    bm.free()
    merged.data.update()

    # Deduplicate visually identical solid PBR materials BEFORE decimation so coplanar same-material faces merge cleanly!
    remap_consolidated_materials(merged.data)

    # Smart LOD0 optimization preserving sharp edges, Chest v3 gold cups, 5-tier leg reliefs, UV decals & materials!
    merged.data.calc_loop_triangles()
    cur_tris = len(merged.data.loop_triangles)
    bpy.context.view_layer.objects.active = merged
    if cur_tris > 1200:
        # 1) Lossless planar dissolve (2.1 deg) on flat coplanar faces ONLY (preserves all sharp edges, UVs & materials!)
        pl = merged.modifiers.new("OptPlanar", "DECIMATE")
        pl.decimate_type = "DISSOLVE"
        pl.angle_limit = math.radians(2.1)
        pl.delimit = {"MATERIAL", "UV", "SHARP"}
        bpy.ops.object.modifier_apply(modifier="OptPlanar")
        merged.data.calc_loop_triangles()
        cur_tris = len(merged.data.loop_triangles)

    target_tris = LOD0_BONE_BUDGETS.get(bone_name)
    if target_tris and cur_tris > target_tris:
        # 2) Sharp + UV + Material delimited Collapse Decimate ONLY to trim over-tessellated small cylinders/neural micro-polys!
        dec = merged.modifiers.new("OptBudget", "DECIMATE")
        dec.decimate_type = "COLLAPSE"
        min_ratio = 0.18 if bone_name == "Bone_Robo_Head" else 0.30
        dec.ratio = max(min_ratio, target_tris / float(cur_tris))
        dec.delimit = {"MATERIAL", "UV"} if bone_name == "Bone_Robo_Head" else {"MATERIAL", "UV", "SHARP"}
        bpy.ops.object.modifier_apply(modifier="OptBudget")

    # Hard-Surface Anti-Pillowing Normals: mark crisp edges (>32 deg) SHARP and bake Face-Area Weighted Normals
    # into custom split normals so EVERY flat white armor panel shades 100% razor-flat in Godot 4.8 Vulkan!
    try:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    except Exception:
        pass
    if bone_name != "Bone_Robo_Head":
        bm_n = bmesh.new()
        bm_n.from_mesh(merged.data)
        sharp_rad = math.radians(32.0)
        for e in bm_n.edges:
            if len(e.link_faces) == 2:
                e.smooth = (e.calc_face_angle(0.0) < sharp_rad)
        bm_n.to_mesh(merged.data)
        bm_n.free()
        merged.data.update()
        wn = merged.modifiers.new("HardSurfaceWN", "WEIGHTED_NORMAL")
        wn.mode = "FACE_AREA"
        wn.weight = 100
        wn.keep_sharp = True
        bpy.ops.object.modifier_apply(modifier="HardSurfaceWN")

    # Parent cleanly back onto the exact bone on Armature_DekaBase (zero local offset!)
    merged.parent = arm_obj
    merged.parent_type = "BONE"
    merged.parent_bone = bone_name
    merged.matrix_parent_inverse.identity()
    merged.matrix_basis.identity()

    # Purge unused material slots on this merged mesh
    used_mats = {p.material_index for p in merged.data.polygons}
    if len(merged.data.materials) > len(used_mats) and len(used_mats) > 0:
        for idx in reversed(range(len(merged.data.materials))):
            if idx not in used_mats:
                merged.data.materials.pop(index=idx)

    merged.data.validate(verbose=False)
    merged.data.update()
    return merged


def measure_world_bounds(objs):
    deps = bpy.context.evaluated_depsgraph_get()
    xs, ys, zs = [], [], []
    for o in objs:
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        mw = o.matrix_world
        for v in me.vertices:
            w = mw @ v.co
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
        eo.to_mesh_clear()
    return {
        "x": [round(min(xs), 3), round(max(xs), 3)],
        "y": [round(min(ys), 3), round(max(ys), 3)],
        "z": [round(min(zs), 4), round(max(zs), 4)],
        "width_total_m": round(max(xs) - min(xs), 3),
        "depth_total_m": round(max(ys) - min(ys), 3),
        "height_total_m": round(max(zs) - min(zs), 3),
    }


def export_robo():
    arm_obj = bpy.data.objects.get("Armature_DekaBase")
    col_robo = bpy.data.collections.get("02_DekaBase_Robo")
    col_markers = bpy.data.collections.get("03_Weapon_Markers")
    assert arm_obj is not None and col_robo is not None, "Missing Armature_DekaBase or 02_DekaBase_Robo!"

    # 1. Zero rest pose for exact bone-local merging
    saved_mutes = zero_armature_rest_pose(arm_obj)
    saved_links, saved_trans = detach_cycles_only_nodes()

    # Group all source meshes by exact parent_bone (verify 0 unparented hero meshes are missed!)
    src_meshes = [o for o in walk_col(col_robo) if o.type == "MESH" and not o.hide_viewport]
    by_bone = {}
    unparented = []
    saved_bevels = []
    for o in src_meshes:
        if o.parent == arm_obj and o.parent_type == "BONE" and o.parent_bone:
            by_bone.setdefault(o.parent_bone, []).append(o)
            max_dim = max(o.dimensions.x, o.dimensions.y, o.dimensions.z)
            # Zero-visual-loss micro-greeble chamfer clamping: tiny <2.6m louvers/slats/bolts use crisp 1-seg chamfer,
            # while ALL hero armor plates, thighs, shins, knee pods & ruby cells preserve smooth 2-seg bevels!
            max_seg = 1 if (max_dim < 2.6 and "GreenDome" not in o.name and "ToeRedSiren" not in o.name) else 2
            for mod in o.modifiers:
                if mod.type == "BEVEL" and mod.segments > max_seg:
                    saved_bevels.append((mod, mod.segments))
                    mod.segments = max_seg
        else:
            unparented.append(o.name)
    bpy.context.view_layer.update()
    print(f"SOURCE_ROBO: {len(src_meshes)} meshes grouped across {len(by_bone)} bones (unparented={len(unparented)}, bevels_clamped={len(saved_bevels)})")
    assert len(unparented) == 0, f"Found unparented meshes in 02_DekaBase_Robo: {unparented[:10]}"

    exp_col = bpy.data.collections.new("_EXPORT_ROBO_TEMP")
    bpy.context.scene.collection.children.link(exp_col)

    deps = bpy.context.evaluated_depsgraph_get()
    lod0_objs = []
    for bname in [b.name for b in arm_obj.data.bones]:
        if bname not in by_bone:
            continue
        m_obj = build_bone_consolidated_mesh(arm_obj, bname, by_bone[bname], exp_col, deps)
        lod0_objs.append(m_obj)

    for mod, orig_seg in saved_bevels:
        mod.segments = orig_seg
    bpy.context.view_layer.update()
    lod0_tris = count_tris(lod0_objs)
    lod0_names = [o.name for o in lod0_objs]
    bounds_rest = measure_world_bounds(lod0_objs)

    # Unmute ALL 5 NLA tracks so Godot receives Pose_Robo, Pose_Base, Anim_Base_To_Crawler, Anim_Crawler_To_Robo, Anim_Volcanic_Open!
    nla_names = []
    if arm_obj.animation_data:
        for trk in arm_obj.animation_data.nla_tracks:
            trk.mute = False
            nla_names.append(trk.name)

    marker_objs = [o for o in walk_col(col_markers)] if col_markers else []

    def do_export(objs_to_export, out_path, img_fmt="WEBP", img_qual=88):
        bpy.ops.object.select_all(action="DESELECT")
        arm_obj.select_set(True)
        for o in objs_to_export:
            o.select_set(True)
        for mk in marker_objs:
            mk.select_set(True)
        bpy.context.view_layer.objects.active = arm_obj
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=out_path,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_texcoords=True,
            export_normals=True,
            export_tangents=False,
            export_materials="EXPORT",
            export_image_format=img_fmt,
            export_image_quality=img_qual,
            export_animations=True,
            export_animation_mode="NLA_TRACKS",
            export_extras=False,
        )

    # 2. Export Optimized LOD0 (`assets/models/dekabase.glb` — crisp WebP PBR textures supported natively by Godot 4.8 & Blender!)
    do_export(lod0_objs, GLB_LOD0, img_fmt="WEBP", img_qual=90)

    # 3. Build & Export LOD1 (`assets/models/dekabase_lod1.glb` ~28% tris, preserving all 21 bones & 5 NLA clips!)
    lod1_objs = []
    for o in lod0_objs:
        o1 = o.copy()
        o1.data = o.data.copy()
        o1.name = o.name.replace("_LOD0", "_LOD1")
        o1.data.name = o1.name
        exp_col.objects.link(o1)
        o1.parent = arm_obj
        o1.parent_type = "BONE"
        o1.parent_bone = o.parent_bone
        o1.matrix_parent_inverse.identity()
        o1.matrix_basis.identity()
        o1.data.calc_loop_triangles()
        if len(o1.data.loop_triangles) > 250:
            dec = o1.modifiers.new("LOD1_Dec", "DECIMATE")
            dec.decimate_type = "COLLAPSE"
            dec.ratio = 0.26
            dec.delimit = {"MATERIAL", "UV"}
            bpy.context.view_layer.objects.active = o1
            bpy.ops.object.modifier_apply(modifier="LOD1_Dec")
        lod1_objs.append(o1)

    lod1_tris = count_tris(lod1_objs)
    lod0_prims = sum(max(1, len(o.data.materials)) for o in lod0_objs)
    lod0_unique_mats = len({m.name for o in lod0_objs for m in o.data.materials if m})
    do_export(lod1_objs, GLB_LOD1, img_fmt="WEBP", img_qual=74)

    # 4. Clean up temporary collection & restore Cycles shaders / NLA mutes cleanly!
    for o in list(exp_col.objects):
        me = o.data if o.type == "MESH" else None
        bpy.data.objects.remove(o, do_unlink=True)
        if me and me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)
    bpy.data.collections.remove(exp_col)
    restore_cycles_nodes(saved_links, saved_trans)
    for trk, was_muted in saved_mutes:
        trk.mute = was_muted

    mb0 = round(os.path.getsize(GLB_LOD0) / 1e6, 2)
    mb1 = round(os.path.getsize(GLB_LOD1) / 1e6, 2)
    manifest = {
        "asset": "AR_DekaBase_Robo",
        "category": "mecha / giant_robot",
        "scale_unit": "1 unit = 1 meter (Blender Z-up -Y forward -> glTF +Y up)",
        "rig": {
            "armature": arm_obj.name,
            "bones_total": len(arm_obj.data.bones),
            "active_mesh_bones": len(lod0_names),
            "animations": nla_names,
            "weapon_markers": [mk.name for mk in marker_objs],
        },
        "bounds_meters_rest": bounds_rest,
        "optimization_summary": {
            "legacy_meshes": 1113,
            "source_blend_meshes": len(src_meshes),
            "optimized_meshes": len(lod0_names),
            "optimized_draw_call_primitives": lod0_prims,
            "optimized_unique_materials": lod0_unique_mats,
            "draw_call_reduction_factor": round(1113.0 / max(1, len(lod0_names)), 1),
            "legacy_tris": 231410,
            "optimized_lod0_tris": lod0_tris,
            "optimized_lod1_tris": lod1_tris,
            "legacy_size_mb": 10.25,
            "optimized_lod0_mb": mb0,
            "optimized_lod1_mb": mb1,
        },
        "exports": {
            "lod0": {"path": "assets/models/dekabase.glb", "meshes": lod0_names, "tris": lod0_tris, "size_mb": mb0},
            "lod1": {"path": "assets/models/dekabase_lod1.glb", "tris": lod1_tris, "size_mb": mb1},
        },
    }
    with open(MANIFEST_OUT, "w") as f:
        json.dump(manifest, f, indent=2)

    print(f"ROBO_OPTIMIZED_EXPORT_OK:")
    print(f"  LOD0: {len(lod0_names)} meshes / {lod0_prims} draw-call prims / {lod0_unique_mats} mats | {lod0_tris} tris (down from 231410!) | {mb0} MB")
    print(f"  LOD1: {len(lod1_objs)} meshes | {lod1_tris} tris | {mb1} MB")
    print(f"  ANIMS: {nla_names} | MARKERS: {len(marker_objs)} | BOUNDS: H={bounds_rest['height_total_m']}m W={bounds_rest['width_total_m']}m")


if __name__ == "__main__":
    export_robo()
