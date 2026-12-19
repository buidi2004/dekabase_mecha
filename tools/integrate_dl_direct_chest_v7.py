#!/usr/bin/env python3
"""Stage 3A (v7.1 Direct DX Extraction — QA Polished) — 1:1 Direct Extracted Front Chest & Belly from `work/proxy_dekabase_new_dl.glb`.

v7.1 Fixes Applied:
  - `HIGH-1` & `MED-1`: Deepened Volcanic chamber (`Y = -11.40m`) + solid top roof baffle (`Z=63.72m`) + stowed
    `Bone_Volcanic_Core` at `volc_y = -14.10m` (ZERO cannon peeking behind closed medallion in Top-Down view!).
    Paired with `+8.60m` deep inward retraction of `Bone_Chest_MidGold` & `-6.10m` forward cannon telescope.
  - `HIGH-2`: Added solid mechanical twin-knuckle Satin-Chrome + Dark-Steel Articulated Hinge Arms bolted between
    `Chest_DX_FrontBellyMonolith` and the `(±14.40, -19.20, 60.88)` wing pivot barrels + recessed inner door panel
    framing on rear of wings -> ZERO floating daylight gaps during `±102°` Volcanic Buster opening!
  - `HIGH-3` + `LOW-1/2`: Unified ALL front & front-bevel faces of the swept DX wings (`ny < -0.22`) onto ONE clean,
    luminous Warm 24K Brushed Metallic Gold shader (`Mat_Chest_WingGold_24K`, crisp delicate etched panel lines,
    ZERO olive-brown Godot darkening, ZERO pale-tan L-foot corner misfire), harmonized 100% with the central gold
    medallion & v6.2 leg gold bays!
  - `HIGH-4` + `MED-3`: Non-destructive `bmesh.ops.bisect_plane` knife-cut edge loops along EVERY material boundary
    plane (`Z=47.6, 52.8, 56.6, 65.4, 73.5`, `X=±2.62, ±4.95, ±7.20, ±8.90`) BEFORE painting faces -> 0% jagged
    black/white/silver sawtooth triangles, solid Piano-Black collar underside lip (kills white slit), and pulled
    `Torso_BridgeSpine_White` back to `Y=-4.60m` (kills Top-Down z-fighting dots!).

Run headlessly:
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/integrate_dl_direct_chest_v7.py
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
TOOLS_DIR = os.path.join(ROOT, "tools")
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import blender_mecha_lib as lib  # noqa: E402

BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
PROXY_GLB = os.path.join(ROOT, "work", "proxy_dekabase_new_dl.glb")
TEX_DIR = os.path.join(ROOT, "assets", "textures")

Z_SHIFT = 0.4201
VOLC_Z = 60.88


def rot_deg_from_mat(m):
    e = m.to_euler("XYZ")
    return (math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0 + 1e-12), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def save_png(path: str, rgb: np.ndarray, is_srgb: bool = True):
    h, w, _ = rgb.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    name = os.path.basename(path)
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "sRGB" if is_srgb else "Non-Color"
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def generate_clean_24k_wing_gold_mat():
    """Synthesize clean, luminous Warm 24K Brushed Metallic Gold 1024x1024 PBR maps (`Mat_Chest_WingGold_24K`)
    with delicate metallic-amber etched architectural panel lines (NO thick dark grid bars, NO muddy olive tint!)."""
    RES = 1024
    ys, xs = np.mgrid[0:RES, 0:RES].astype(np.float32)
    u = xs / (RES - 1)
    v = ys / (RES - 1)

    # Luminous warm 24K brushed gold base matching v6.2 shin gold bays (`(0.98, 0.74, 0.16)`)
    albedo = np.zeros((RES, RES, 3), dtype=np.float32)
    albedo[:, :] = (0.97, 0.73, 0.15)
    # Ultra-fine horizontal brushed satin gold shimmer (+/- 2.5% micro sheen, ZERO muddy speckles!)
    brush = 0.5 + 0.5 * np.sin(v * 240.0 * math.pi) * 0.5 + 0.25 * np.sin((v * 510.0 + u * 8.0) * math.pi)
    albedo *= (0.975 + 0.040 * brush)[:, :, None]

    # Delicate, refined warm-bronze architectural panel lines (4 horizontal & 2 vertical subtle etched seams — ZERO thick black bars!)
    seam = np.zeros((RES, RES), dtype=np.float32)
    for vy in (0.20, 0.42, 0.64, 0.84):
        seam = np.maximum(seam, smoothstep(0.0045, 0.0015, np.abs(v - vy)))
    for ux in (0.36, 0.72):
        seam = np.maximum(seam, smoothstep(0.0045, 0.0015, np.abs(u - ux)))
    # Subtle darker warm amber inside etched lines (NOT black!)
    albedo = albedo * (1.0 - seam[:, :, None] * 0.34) + np.array((0.52, 0.32, 0.04), dtype=np.float32) * (seam[:, :, None] * 0.34)

    rough = np.full((RES, RES), 0.22, dtype=np.float32) + seam * 0.14 - 0.02 * brush
    metal = np.full((RES, RES), 0.60, dtype=np.float32) - seam * 0.10
    emit = np.clip(albedo * 0.92, 0.0, 1.0)

    alb_p = os.path.join(TEX_DIR, "chest_wing_gold_v7_albedo.png")
    orm_p = os.path.join(TEX_DIR, "chest_wing_gold_v7_orm.png")
    em_p  = os.path.join(TEX_DIR, "chest_wing_gold_v7_emit.png")
    save_png(alb_p, albedo, is_srgb=True)
    save_png(orm_p, np.stack([np.ones_like(rough), np.clip(rough, 0.05, 0.95), np.clip(metal, 0.0, 1.0)], axis=-1), is_srgb=False)
    save_png(em_p,  emit, is_srgb=True)

    mat = bpy.data.materials.get("Mat_Chest_WingGold_24K") or bpy.data.materials.new("Mat_Chest_WingGold_24K")
    mat.use_nodes = True
    mat.use_fake_user = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Coat Weight"].default_value = 0.52
    bsdf.inputs["Coat Roughness"].default_value = 0.08
    bsdf.inputs["Emission Strength"].default_value = 0.28
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def load_pack(p, cs):
        base = os.path.basename(p)
        for im in list(bpy.data.images):
            if im.name == base or im.filepath == p:
                bpy.data.images.remove(im)
        im = bpy.data.images.load(p, check_existing=False)
        im.name = base
        im.colorspace_settings.name = cs
        im.pack()
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = im
        return n

    n_alb = load_pack(alb_p, "sRGB")
    n_orm = load_pack(orm_p, "Non-Color")
    n_em  = load_pack(em_p,  "sRGB")
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(n_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    nt.links.new(n_em.outputs["Color"], bsdf.inputs["Emission Color"])
    return mat


def ensure_chest_materials():
    """Ensure every chest PBR shader is valid, warm 24K gold calibrated, and Godot 4.8 Vulkan ready."""
    def get_or_make(name, col, metallic=0.1, roughness=0.25, coat=0.4, coat_rough=0.1,
                    em_col=None, em_str=0.0, ao_dark=0.18):
        m = bpy.data.materials.get(name)
        if m is None:
            m = lib._make_pbr_mat(
                name, col, metallic=metallic, roughness=roughness,
                coat=coat, coat_rough=coat_rough,
                emission_col=em_col, emission_strength=em_str,
                ao_dark=ao_dark, rough_var=0.015, bump_strength=0.004,
            )
        m.use_fake_user = True
        return m

    mats = {
        "white":          get_or_make("Mat_Anubicium_White",       (0.89, 0.91, 0.94), metallic=0.08, roughness=0.22, coat=0.45),
        "white_alt":      get_or_make("Mat_Anubicium_WhitePanel",  (0.78, 0.81, 0.86), metallic=0.14, roughness=0.28, coat=0.35),
        "piano_black":    get_or_make("Mat_PianoBlack_ABS",        (0.022, 0.024, 0.030), metallic=0.16, roughness=0.18, coat=0.68, coat_rough=0.07),
        "dark":           get_or_make("Mat_Anubicium_Dark",        (0.055, 0.062, 0.075), metallic=0.58, roughness=0.34, coat=0.20),
        "vent_jet_black": get_or_make("Mat_Chest_VentJetBlack",    (0.012, 0.014, 0.018), metallic=0.15, roughness=0.72, coat=0.04),
        "silver":         get_or_make("Mat_Bright_SatinChrome",    (0.78, 0.81, 0.87), metallic=0.88, roughness=0.18, coat=0.42),
        "chrome":         get_or_make("Mat_Chrome_Hydraulic",      (0.88, 0.91, 0.95), metallic=0.96, roughness=0.09, coat=0.35),
        "royal_blue":     get_or_make("Mat_Leg_RoyalTrimBlue",     (0.012, 0.135, 0.62), metallic=0.44, roughness=0.17, coat=0.74, coat_rough=0.07),
        "side_blue":      get_or_make("Mat_SideWindow_RoyalBlue",  (0.014, 0.135, 0.58), metallic=0.46, roughness=0.14, coat=0.80, coat_rough=0.05),
    }

    # Dedicated Bandai DX Satin-Matte Charcoal Black ABS for Chest Prow Hood (Coat=0.0, Roughness=0.40 -> kills mirror-white sun-glint slit at Z=69.70!)
    old_sb = bpy.data.materials.get("Mat_Chest_SatinBlack_ABS")
    if old_sb is not None:
        bpy.data.materials.remove(old_sb, do_unlink=True)
    mats["chest_satin_black"] = lib._make_pbr_mat(
        "Mat_Chest_SatinBlack_ABS", (0.018, 0.021, 0.027),
        metallic=0.10, roughness=0.42, coat=0.0, coat_rough=0.42,
        ao_dark=0.18, rough_var=0.012, bump_strength=0.003,
    )

    # Bright warm 24K gold for central medallion (100% harmonized with v6.2 shin gold bays & wing gold!)
    mats["gold_24k"] = get_or_make(
        "Mat_Shin_GoldBay_24K", (0.98, 0.72, 0.14),
        metallic=0.58, roughness=0.22, coat=0.50, coat_rough=0.08,
        em_col=(0.95, 0.66, 0.12), em_str=0.32, ao_dark=0.14,
    )

    # Clean, bright Warm 24K Wing Gold (NOT affected by legacy Mat_Chest_GoldFoil_2K brown override!)
    mats["wing_gold_24k"] = generate_clean_24k_wing_gold_mat()

    mats["volc_plasma_outer"] = lib._make_pbr_mat(
        "Mat_Volcanic_PlasmaOuter", (0.08, 0.76, 1.00),
        metallic=0.12, roughness=0.12, coat=0.70, coat_rough=0.05,
        emission_col=(0.12, 0.85, 1.00), emission_strength=3.20,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    mats["volc_plasma_core"] = lib._make_pbr_mat(
        "Mat_Volcanic_PlasmaCore", (0.92, 0.98, 1.00),
        metallic=0.05, roughness=0.06, coat=0.40,
        emission_col=(0.95, 0.99, 1.00), emission_strength=6.50,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    mats["volc_accel_gold"] = lib._make_pbr_mat(
        "Mat_Volcanic_AccelGold", (0.98, 0.72, 0.12),
        metallic=0.82, roughness=0.18, coat=0.50,
        emission_col=(1.00, 0.66, 0.10), emission_strength=0.65,
        ao_dark=0.12, rough_var=0.01, bump_strength=0.0,
    )

    for k, m in mats.items():
        assert m is not None, f"Chest material '{k}' is None!"
        m.use_fake_user = True
    return mats


# =============================================================================
# DIRECT DX CHEST & BELLY EXTRACTION UTILITIES
# =============================================================================

def load_normalized_dx_chest_islands(glb_path: str):
    existing_objs = set(bpy.data.objects)
    existing_meshes = set(bpy.data.meshes)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    new_objs = [o for o in bpy.data.objects if o not in existing_objs]
    src_obj = [o for o in new_objs if o.type == "MESH"][0]

    bm = bmesh.new()
    bm.from_mesh(src_obj.data)
    M = src_obj.matrix_world.copy()

    for o in new_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me not in existing_meshes and me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    raw_pts = [M @ v.co for v in bm.verts]
    mn = Vector((min(p.x for p in raw_pts), min(p.y for p in raw_pts), min(p.z for p in raw_pts)))
    mx = Vector((max(p.x for p in raw_pts), max(p.y for p in raw_pts), max(p.z for p in raw_pts)))
    cx, cy = 0.5 * (mn.x + mx.x), 0.5 * (mn.y + mx.y)
    scale = 89.663 / (mx.z - mn.z)
    for v in bm.verts:
        w = M @ v.co
        v.co = Vector(((w.x - cx) * scale, (w.y - cy) * scale, (w.z - mn.z) * scale - Z_SHIFT))

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.05)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.faces.ensure_lookup_table()

    visited = set()
    islands = []
    for f in bm.faces:
        if f.index in visited:
            continue
        st = [f]
        visited.add(f.index)
        cf = []
        while st:
            cur = st.pop()
            cf.append(cur)
            for e in cur.edges:
                for lf in e.link_faces:
                    if lf.index not in visited:
                        visited.add(lf.index)
                        st.append(lf)
        vs = {v for f2 in cf for v in f2.verts}
        imn = Vector((min(v.co.x for v in vs), min(v.co.y for v in vs), min(v.co.z for v in vs)))
        imx = Vector((max(v.co.x for v in vs), max(v.co.y for v in vs), max(v.co.z for v in vs)))
        islands.append((len(cf), cf, imn, imx))

    classified = {}
    for nf, cf, imn, imx in islands:
        xc = 0.5 * (imn.x + imx.x)
        key = None
        if nf > 3500 and imn.z > 38.0 and imx.z < 81.0:
            key = "torso"
        elif 240 <= nf <= 320 and imn.x > 3.0 and imn.y < -21.0 and imx.z > 70.0:
            key = "wing_L"
        elif 55 <= nf <= 85 and imn.x > 11.0 and imn.y < -18.5 and 60.0 < imn.z < 64.0:
            key = "strut_L"
        elif 150 <= nf <= 210 and imn.x > 2.0 and imx.x < 6.5 and imn.y < -18.0 and imx.z < 48.0:
            key = "tab_L"
        elif 90 <= nf <= 140 and abs(xc) < 1.0 and imn.y < -19.5 and 56.0 < imn.z < 60.0:
            key = "medallion"

        if key is not None:
            b_out = bmesh.new()
            vmap = {}
            for f in cf:
                nv = []
                for v in f.verts:
                    if v.index not in vmap:
                        vmap[v.index] = b_out.verts.new(v.co)
                    nv.append(vmap[v.index])
                try:
                    b_out.faces.new(nv)
                except ValueError:
                    pass
            bmesh.ops.recalc_face_normals(b_out, faces=b_out.faces)
            classified[key] = b_out

    bm.free()
    expected = {"torso", "wing_L", "strut_L", "tab_L", "medallion"}
    assert set(classified.keys()) == expected, f"Chest island mismatch: {set(classified.keys())} vs {expected}"
    print(f"[DX Chest Extract] Loaded all 5 core DX chest/belly source islands cleanly (z_shift={Z_SHIFT:.4f}m)")
    return classified


def seal_boundary_loops(bm_in: bmesh.types.BMesh, cap_mat_idx: int = 0):
    bm_in.edges.ensure_lookup_table()
    b_edges = [e for e in bm_in.edges if e.is_boundary]
    if b_edges:
        res = bmesh.ops.holes_fill(bm_in, edges=b_edges, sides=0)
        new_fs = res.get("faces", [])
        for f in new_fs:
            f.material_index = cap_mat_idx
        if new_fs:
            tri_res = bmesh.ops.triangulate(bm_in, faces=new_fs)
            for f in tri_res.get("faces", []):
                f.material_index = cap_mat_idx
    bmesh.ops.recalc_face_normals(bm_in, faces=bm_in.faces)


def mirror_bmesh_x(bm_src: bmesh.types.BMesh) -> bmesh.types.BMesh:
    bm_m = bm_src.copy()
    for v in bm_m.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm_m, faces=bm_m.faces)
    bmesh.ops.recalc_face_normals(bm_m, faces=bm_m.faces)
    return bm_m


def knife_slice_plane(bm: bmesh.types.BMesh, plane_co, plane_no):
    """Non-destructive planar knife cut inserting razor-straight material boundary edge loops across long DX triangles!"""
    geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
    bmesh.ops.bisect_plane(
        bm, geom=geom, dist=1e-4,
        plane_co=plane_co, plane_no=plane_no,
        clear_outer=False, clear_inner=False,
    )


def build_front_torso_with_volcanic_chamber(bm_torso_full: bmesh.types.BMesh, y_back_cut: float = -5.40, x_side_clip: float = 14.20) -> bmesh.types.BMesh:
    """Extract the exact DX front chest & belly facade (`Y <= y_back_cut`, side flanks cleanly capped at `|X| <= x_side_clip`),
    extrude its real 5.16x5.53m square front opening deep back to `Y = -11.40m` (housing stowed Volcanic Core cleanly!),
    and insert crisp planar knife-cut boundary loops along every material transition plane (ZERO sawtooth triangle bleed!)."""
    bm = bm_torso_full.copy()
    bm.edges.ensure_lookup_table()

    # 1. Extrude the real pre-existing 5.16x5.53m square Volcanic cavity backward to Y = -11.40m!
    front_cavity_edges = [
        e for e in bm.edges
        if e.is_boundary
        and all(abs(v.co.x) < 3.0 and v.co.y < -16.0 and 57.5 < v.co.z < 64.2 for v in e.verts)
    ]
    if front_cavity_edges:
        ext = bmesh.ops.extrude_edge_only(bm, edges=front_cavity_edges)
        ext_verts = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
        ext_edges = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMEdge)]
        ext_faces = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMFace)]
        for v in ext_verts:
            v.co.y = -11.40
        for f in ext_faces:
            f.material_index = 4
        cap_res = bmesh.ops.holes_fill(bm, edges=ext_edges, sides=0)
        cap_fs = cap_res.get("faces", [])
        for f in cap_fs:
            f.material_index = 4
        if cap_fs:
            t_res = bmesh.ops.triangulate(bm, faces=cap_fs)
            for f in t_res.get("faces", []):
                f.material_index = 4
        print(f"[DX Chest Chamber] Extruded real 5.16x5.53m Volcanic cavity ({len(front_cavity_edges)} edges) -> Y=-11.40m backstop!")

    # 2. Bisect rear (`Y = -5.40m`) & side flanks (`X = ±14.20m`) cleanly into watertight closed solid
    def clip_plane(plane_co, plane_no, cap_idx=3):
        geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
        res = bmesh.ops.bisect_plane(
            bm, geom=geom, dist=1e-4,
            plane_co=plane_co, plane_no=plane_no,
            clear_outer=True, clear_inner=False,
        )
        cut_edges = [g for g in res.get("geom_cut", []) if isinstance(g, bmesh.types.BMEdge)]
        if cut_edges:
            f_res = bmesh.ops.holes_fill(bm, edges=cut_edges, sides=0)
            nfs = f_res.get("faces", [])
            for f in nfs:
                f.material_index = cap_idx
            if nfs:
                t_res = bmesh.ops.triangulate(bm, faces=nfs)
                for f in t_res.get("faces", []):
                    f.material_index = cap_idx

    clip_plane((0.0, y_back_cut, 0.0), (0.0, 1.0, 0.0), cap_idx=3)
    clip_plane(( x_side_clip, 0.0, 0.0), ( 1.0, 0.0, 0.0), cap_idx=0)
    clip_plane((-x_side_clip, 0.0, 0.0), (-1.0, 0.0, 0.0), cap_idx=0)
    seal_boundary_loops(bm, cap_mat_idx=3)

    # 3. Non-destructive planar knife slices along EVERY color-zone seam so NO long triangle ever straddles 2 materials!
    #    Eliminates 100% of black/white sawtooth spikes on torso sidewalls, recessed belly, collar lip & twin cylinders!
    for z_seam in (47.50, 51.22, 52.80, 56.70, 65.35, 71.38, 73.60):
        knife_slice_plane(bm, (0.0, 0.0, z_seam), (0.0, 0.0, 1.0))
    for x_seam in (-8.80, -7.20, -4.92, -3.60, -2.62, 2.62, 3.60, 4.92, 7.20, 8.80):
        knife_slice_plane(bm, (x_seam, 0.0, 0.0), (1.0, 0.0, 0.0))
    for y_seam in (-15.30, -11.50, -10.84, -9.80):
        knife_slice_plane(bm, (0.0, y_seam, 0.0), (0.0, 1.0, 0.0))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def paint_dx_front_torso_faces(bm: bmesh.types.BMesh):
    """Surgical Bandai DX PBR painting on knife-sliced `Chest_DX_FrontBellyMonolith` (ZERO jagged sawtooth bleed!).
    Slot 0: White Armor (`Mat_Anubicium_White`)
    Slot 1: Piano Black ABS (`Mat_PianoBlack_ABS`) — central prow hood, collar underside recess & deep belly bay
    Slot 2: Satin Chrome (`Mat_Bright_SatinChrome`) — twin vertical hydraulic cylinders flanking medallion
    Slot 3: Dark Steel (`Mat_Anubicium_Dark`) — rear cut cap, lower waist skirt (`Z < 47.50`), collar vents
    Slot 4: Vent Jet Black (`Mat_Chest_VentJetBlack`) — Volcanic Buster recessed chamber interior
    Slot 5: Royal Blue (`Mat_Leg_RoyalTrimBlue`) — central recessed belly accent panel
    """
    bm.faces.ensure_lookup_table()
    bm.normal_update()
    for f in bm.faces:
        if f.material_index == 4:
            continue
        c = f.calc_center_median()
        n = f.normal
        ax = abs(c.x)
        idx = 0

        # Rear bisect cap face (`y > -5.55, ny > 0.80`) -> Dark Steel
        if c.y > -5.55 and n.y > 0.80:
            idx = 3

        # Entire lower waist block (`Z < 47.50`) -> Clean uniform Dark Steel (ZERO black-vs-grey diagonal slashes!)
        elif c.z < 47.50:
            idx = 3

        # Twin sculpted vertical hydraulic piston cylinders (`|X| in [2.62..4.92], Y < -15.30, Z in [56.70..65.35]`)
        elif 2.62 <= ax <= 4.92 and c.y < -15.30 and 56.70 <= c.z <= 65.35:
            idx = 2

        # Central hooded prow (`|X| <= 7.20, Y < -11.50, Z in [52.80..71.40]`) + top flat prow brow (`|X| <= 3.60, Y < -10.83, Z in [69.00..71.40]`)
        # Terminates razor-cleanly at Z=71.38 / Y=-10.84 so the 45° white collar deck above stays 100% pure white (kills MED-3 white slit!)
        elif (ax <= 7.20 and c.y < -11.50 and 52.80 <= c.z <= 71.40) or (ax <= 3.60 and c.y < -10.83 and 69.00 <= c.z <= 71.40):
            idx = 1

        # Recessed stepped belly bay (`Z in [47.50..52.80], Y < -9.80`) -> Clean uniform Satin Black across full recessed shelf + crisp vertical Royal Blue center!
        elif 47.50 <= c.z <= 52.80 and ax <= 14.20 and c.y < -9.80:
            if 48.20 <= c.z <= 51.23 and ax <= 5.40 and c.y < -12.80 and n.y < -0.90:
                idx = 5
            else:
                idx = 1

        # Twin upper collar front intake slots (`Z > 73.60, Y < -6.80, ny < -0.55, |X| in [2.20..10.60]`) -> Dark Steel
        elif c.z > 73.60 and c.y < -6.80 and n.y < -0.55 and 2.20 <= ax <= 10.60:
            idx = 3

        f.material_index = idx


def paint_dx_wing_faces(bm_w: bmesh.types.BMesh):
    """Unified Warm 24K Wing Gold on ALL front & front-bevel faces (ZERO pale-tan L-foot corner misfire!).
    Slot 0: Warm 24K Brushed Wing Gold (`Mat_Chest_WingGold_24K`) — all front & front-facing chamfer bevels (`ny < -0.22`)!
    Slot 1: Piano Black ABS (`Mat_PianoBlack_ABS`) — strictly perimeter edge walls & rear inner door face!
    """
    bm_w.faces.ensure_lookup_table()
    bm_w.normal_update()
    for f in bm_w.faces:
        c = f.calc_center_median()
        n = f.normal
        # Include ALL front & front-facing slanted bevel chamfers (including lower-outer L-foot corners!)
        if n.y < -0.22 and c.y < -19.60:
            f.material_index = 0
        else:
            f.material_index = 1


def paint_dx_medallion_faces(bm_m: bmesh.types.BMesh):
    """Slot 0: Bright Warm 24K Gold (`Mat_Shin_GoldBay_24K`), Slot 1: Piano Black bezel/sides."""
    bm_m.faces.ensure_lookup_table()
    bm_m.normal_update()
    for f in bm_m.faces:
        c = f.calc_center_median()
        n = f.normal
        f.material_index = 0 if (c.y < -19.85 and n.y < -0.45) else 1


def paint_dx_tab_faces(bm_t: bmesh.types.BMesh):
    """Slot 0: Satin Chrome (`Mat_Bright_SatinChrome`), Slot 1: Royal Blue front accent recess."""
    bm_t.faces.ensure_lookup_table()
    bm_t.normal_update()
    for f in bm_t.faces:
        c = f.calc_center_median()
        n = f.normal
        f.material_index = 1 if (c.y < -18.40 and n.y < -0.70 and 42.20 <= c.z <= 45.40) else 0


def paint_dx_strut_faces(bm_s: bmesh.types.BMesh):
    """Slot 0: Satin Chrome outer hinge fin, Slot 1: Dark Gunmetal root."""
    bm_s.faces.ensure_lookup_table()
    bm_s.normal_update()
    for f in bm_s.faces:
        c = f.calc_center_median()
        f.material_index = 0 if abs(c.x) > 14.0 else 1


def finalize_dx_chest_obj(name: str, bm_in: bmesh.types.BMesh, mat_list: list, col,
                          sharp_deg: float = 18.0, wing_uv_sx: float = 0.0, box_uv_scale: float = 0.0):
    """Convert repaired DX chest bmesh into razor-sharp hard-surface mesh with EdgeSplit + WeightedNormal + clean UVs."""
    bm_in.edges.ensure_lookup_table()
    bm_in.faces.ensure_lookup_table()
    sharp_rad = math.radians(sharp_deg)
    for f in bm_in.faces:
        f.smooth = True
    for e in bm_in.edges:
        if e.is_boundary or len(e.link_faces) != 2:
            e.smooth = False
        else:
            e.smooth = (e.calc_face_angle(0.0) < sharp_rad)

    mesh = bpy.data.meshes.new(name)
    bm_in.to_mesh(mesh)
    bm_in.free()

    for m in mat_list:
        mesh.materials.append(m)

    if abs(wing_uv_sx) > 0.5:
        uv_layer = mesh.uv_layers.new(name="UVMap")
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                vco = mesh.vertices[mesh.loops[li].vertex_index].co
                u = float(np.clip((abs(vco.x) - 4.40) / 10.20, 0.0, 1.0))
                v = float(np.clip((vco.z - 40.40) / 34.10, 0.0, 1.0))
                uv_layer.data[li].uv = (u, v)
    elif box_uv_scale > 0.0:
        uv_layer = mesh.uv_layers.new(name="UVMap")
        for poly in mesh.polygons:
            nx, ny, nz = abs(poly.normal.x), abs(poly.normal.y), abs(poly.normal.z)
            for li in poly.loop_indices:
                vco = mesh.vertices[mesh.loops[li].vertex_index].co
                if nz >= nx and nz >= ny:
                    uv = (vco.x * box_uv_scale, vco.y * box_uv_scale)
                elif nx >= ny:
                    uv = (vco.y * box_uv_scale, vco.z * box_uv_scale)
                else:
                    uv = (vco.x * box_uv_scale, vco.z * box_uv_scale)
                uv_layer.data[li].uv = uv

    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)

    es = obj.modifiers.new(name="EdgeSplit_DX", type="EDGE_SPLIT")
    es.use_edge_angle = False
    es.use_edge_sharp = True
    wn = obj.modifiers.new(name="WeightedNormal_DX", type="WEIGHTED_NORMAL")
    wn.keep_sharp = True
    wn.weight = 85
    return obj


def integrate_dl_direct_chest_v7():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    arm_obj    = bpy.data.objects["Armature_DekaBase"]
    col_torso  = bpy.data.collections["Torso_Chest"]
    col_pelvis = bpy.data.collections["Pelvis_Thighs"]
    col_mk     = bpy.data.collections["03_Weapon_Markers"]

    # Force Rest Pose before building & rigid-parenting (0.0000mm drift!)
    if arm_obj.animation_data:
        arm_obj.animation_data.action = None
        for trk in arm_obj.animation_data.nla_tracks:
            trk.mute = True
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    mats = ensure_chest_materials()

    # Clear ONLY `Torso_Chest` and `Muzzle_VolcanicBuster` (preserve Head, Shoulders_Arms, Back_Anubian, and v6.2 Direct DX Legs 100%!)
    for obj in list(col_torso.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for obj in list(col_mk.objects):
        if obj.name == "Muzzle_VolcanicBuster":
            bpy.data.objects.remove(obj, do_unlink=True)
    for pname in ("Pelvis_FrontSkirtTrim", "Pelvis_CrotchWhiteShield", "Pelvis_CrotchBlueAccent"):
        po = col_pelvis.objects.get(pname)
        if po is not None:
            bpy.data.objects.remove(po, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    # 1. Extract, knife-slice, & repair all 5 core DX Front Chest & Belly source islands!
    dx = load_normalized_dx_chest_islands(PROXY_GLB)
    bm_front_torso = build_front_torso_with_volcanic_chamber(dx["torso"], y_back_cut=-5.40, x_side_clip=14.20)
    dx["torso"].free()

    for key in ("wing_L", "strut_L", "tab_L", "medallion"):
        seal_boundary_loops(dx[key], cap_mat_idx=1)

    paint_dx_front_torso_faces(bm_front_torso)
    paint_dx_wing_faces(dx["wing_L"])
    paint_dx_medallion_faces(dx["medallion"])
    paint_dx_tab_faces(dx["tab_L"])
    paint_dx_strut_faces(dx["strut_L"])

    # Trim medallion rear thickness cleanly to Y <= -18.00 so stowed cannon has >2.6m gap when closed!
    geom_m = list(dx["medallion"].verts) + list(dx["medallion"].edges) + list(dx["medallion"].faces)
    res_m = bmesh.ops.bisect_plane(
        dx["medallion"], geom=geom_m, dist=1e-4,
        plane_co=(0.0, -18.00, 0.0), plane_no=(0.0, 1.0, 0.0),
        clear_outer=True, clear_inner=False,
    )
    cm_edges = [g for g in res_m.get("geom_cut", []) if isinstance(g, bmesh.types.BMEdge)]
    if cm_edges:
        nfs = bmesh.ops.holes_fill(dx["medallion"], edges=cm_edges, sides=0).get("faces", [])
        for f in nfs:
            f.material_index = 1
        if nfs:
            bmesh.ops.triangulate(dx["medallion"], faces=nfs)
    seal_boundary_loops(dx["medallion"], cap_mat_idx=1)

    # 2. Update Chest/Volcanic bone pivots cleanly (`volc_y = -14.10m` stowed deep inside chamber -> ZERO Top-Down peek!)
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_obj.data.edit_bones

    def set_bone(name, head, tail, parent_name):
        b = eb.get(name) or eb.new(name)
        b.use_connect = False
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = 0.0
        b.parent = eb[parent_name]
        return b

    set_bone("Bone_Volcanic_Core",   (  0.00, -14.10, VOLC_Z), (  0.00, -16.60, VOLC_Z), "Bone_Torso_Upper")
    set_bone("Bone_Muzzle_Volcanic", (  0.00, -15.60, VOLC_Z), (  0.00, -18.60, VOLC_Z), "Bone_Volcanic_Core")
    set_bone("Bone_Chest_MidGold",   (  0.00, -19.20, VOLC_Z), (  0.00, -20.60, VOLC_Z), "Bone_Torso_Upper")
    set_bone("Bone_Chest_Hatch_L",   ( 14.30, -19.10, VOLC_Z), ( 14.30, -19.10, VOLC_Z + 4.0), "Bone_Torso_Upper")
    set_bone("Bone_Chest_Hatch_R",   (-14.30, -19.10, VOLC_Z), (-14.30, -19.10, VOLC_Z + 4.0), "Bone_Torso_Upper")

    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()

    def PT(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Torso_Upper")
        return obj

    def PV(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Volcanic_Core")
        return obj

    def PMG(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Chest_MidGold")
        return obj

    def PH(obj, tag):
        lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Chest_Hatch_{tag}")
        return obj

    # =========================================================================
    # 3. EXACT DIRECT DX FRONT CHEST & BELLY + CHAMBER ROOF BAFFLE + REAR BRIDGE
    # =========================================================================
    torso_mats = [
        mats["white"], mats["chest_satin_black"], mats["silver"],
        mats["dark"], mats["vent_jet_black"], mats["royal_blue"],
    ]
    PT(finalize_dx_chest_obj(
        "Chest_DX_FrontBellyMonolith", bm_front_torso, torso_mats, col_torso,
        sharp_deg=18.0, box_uv_scale=0.04,
    ))

    # Solid dark roof baffle sealing the top gap behind the closed medallion (`MED-1`: ZERO cannon peek in Top-Down view!)
    PT(lib.add_box("Chest_VolcanicChamber_TopBaffle", (5.40, 6.80, 0.55), (0.0, -14.80, 63.75), mats["piano_black"], col_torso, bevel_w=0.04))
    PT(lib.add_box("Chest_VolcanicChamber_BotBaffle", (5.40, 6.80, 0.55), (0.0, -14.80, 57.95), mats["piano_black"], col_torso, bevel_w=0.04))

    # Watertight Rear-Mid Torso Bridge Core strictly pulled back behind Y = -5.40m (`Y = -4.60..+9.20m` -> ZERO Top-Down z-fighting!)
    PT(lib.add_box("Torso_BridgeSpine_White", (22.6, 13.8, 27.6), (0.0,  2.30, 61.80), mats["white"], col_torso, bevel_w=0.22))
    PT(lib.add_box("Torso_BridgeNeckDeck",    (19.2, 13.0,  2.0), (0.0,  2.00, 75.60), mats["white"], col_torso, bevel_w=0.16))
    PT(lib.add_box("Torso_BridgeLowerWaist",  (21.0, 12.8,  6.2), (0.0,  2.00, 48.20), mats["dark"],  col_torso, bevel_w=0.16))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        s_orig = Vector((sx * 11.45, 2.5, 66.2))
        s_rm = Euler((0.0, math.radians(sx * 3.0), 0.0), "XYZ").to_matrix()
        s_rot = rot_deg_from_mat(s_rm)

        def s_pt(lx, ly, lz):
            return tuple(s_orig + s_rm @ Vector((lx, ly, lz)))

        PT(lib.add_box(f"Torso_SideBlueGlass_{tag}", (0.65, 13.0, 17.2), s_pt(sx * 0.25, 0.0, 0.0), mats["side_blue"], col_torso, rot_deg=s_rot, bevel_w=0.05))
        for lz, h_th in ((-8.65, 1.25), (8.65, 1.25), (-1.45, 2.00)):
            PT(lib.add_box(f"Torso_SideKBeamH_{tag}_{int(lz*10+100)}", (1.45, 13.8, h_th), s_pt(sx * 0.14, 0.0, lz), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        PT(lib.add_box(f"Torso_SideLowerSill_{tag}",  (1.38, 13.4, 1.65), (sx * 11.20, 2.5, 55.6), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        PT(lib.add_box(f"Torso_SideLowerSkirt_{tag}", (1.35, 13.0, 2.20), (sx * 10.95, 2.5, 52.4), mats["white_alt"], col_torso, rot_deg=s_rot, bevel_w=0.08))

        # SOLID MECHANICAL ARTICULATED HINGE ARM linking Torso sidewall (`Y=-10.2`) directly to Wing Pivot Axis (`±14.30, -19.10, 60.88`)!
        # Hidden 100% cleanly behind closed wings; eliminates floating wing sky-gap (`HIGH-2`) when doors swing open ±102°!
        PT(lib.add_box(f"Chest_WingHingeMount_{tag}",   (2.20, 9.20, 4.40), (sx * 13.10, -14.20, VOLC_Z), mats["dark"],   col_torso, bevel_w=0.14))
        PT(lib.add_box(f"Chest_WingHingeRib_{tag}",     (2.50, 8.20, 1.40), (sx * 13.20, -14.60, VOLC_Z), mats["silver"], col_torso, bevel_w=0.08))
        PT(lib.add_cyl(f"Chest_WingHingePinTorso_{tag}", 1.15, 7.60,        (sx * 14.30, -19.10, VOLC_Z), mats["dark"],   col_torso, verts=20, bevel_w=0.08))
        for kz in (-2.5, 2.5):
            PT(lib.add_cyl(f"Chest_WingHingeCollar_{tag}_{int(kz+5)}", 1.42, 1.45, (sx * 14.30, -19.10, VOLC_Z + kz), mats["silver"], col_torso, verts=20, bevel_w=0.06))

    # =========================================================================
    # 4. EXACT DX CENTRAL SQUARE MEDALLION (`Bone_Chest_MidGold`, retracts +8.60m deep inside chest!)
    # =========================================================================
    PMG(finalize_dx_chest_obj(
        "Chest_DX_CenterMedallion", dx["medallion"].copy(), [mats["gold_24k"], mats["piano_black"]], col_torso, sharp_deg=20.0,
    ))
    PMG(lib.add_box("Chest_Medallion_CrossH", (4.55, 0.14, 0.24), (0.0, -20.26, VOLC_Z), mats["piano_black"], col_torso, bevel_w=0.02))
    PMG(lib.add_box("Chest_Medallion_CrossV", (0.24, 0.14, 4.95), (0.0, -20.26, VOLC_Z), mats["piano_black"], col_torso, bevel_w=0.02))

    # =========================================================================
    # 5. EXACT DX LEFT & RIGHT SWEPT CHEST WINGS + HINGE KNUCKLES + INNER DOOR DETAIL + BELLY TABS
    # =========================================================================
    for tag, sx in (("L", 1.0), ("R", -1.0)):
        is_mir = (sx < 0.0)
        bm_w = mirror_bmesh_x(dx["wing_L"]) if is_mir else dx["wing_L"].copy()
        bm_s = mirror_bmesh_x(dx["strut_L"]) if is_mir else dx["strut_L"].copy()
        bm_t = mirror_bmesh_x(dx["tab_L"]) if is_mir else dx["tab_L"].copy()

        # Cantilevered Swept Warm-24K Gold Wing Door (`Bone_Chest_Hatch_L/R`)
        PH(finalize_dx_chest_obj(
            f"Chest_DX_GoldWing_{tag}", bm_w,
            [mats["wing_gold_24k"], mats["piano_black"]], col_torso,
            sharp_deg=18.0, wing_uv_sx=sx,
        ), tag)
        # Splayed Outer Wing Hinge Fin bolted directly onto the pivot knuckle (`Bone_Chest_Hatch_L/R`)
        PH(finalize_dx_chest_obj(
            f"Chest_DX_WingHingeFin_{tag}", bm_s,
            [mats["silver"], mats["dark"]], col_torso, sharp_deg=22.0,
        ), tag)
        # Heavy door-side hinge knuckle & structural backing bar linking pivot pin `(±14.30, -19.10)` solidly into wing & fin!
        PH(lib.add_cyl(f"Chest_WingDoorKnuckle_{tag}",   1.48, 2.80,        (sx * 14.30, -19.10, VOLC_Z), mats["dark"],   col_torso, verts=20, bevel_w=0.06), tag)
        PH(lib.add_box(f"Chest_WingDoorBridge_{tag}",    (3.20, 1.40, 4.20),(sx * 13.00, -19.75, VOLC_Z), mats["dark"],   col_torso, bevel_w=0.10), tag)
        # Crisp mechanical inner door recessed panel frame & silver structural ribs flush against wing rear wall (`Y=-19.98`)
        # Strictly tucked inside swept wing outline (`X=[6.7..12.1], Z=[50.7..68.3]`) so ZERO sliver peeks out in Top-Down view!
        PH(lib.add_box(f"Chest_WingInnerFrame_{tag}",    (5.40, 0.36, 17.6),(sx * 9.40,  -19.80, 59.50),  mats["dark"],   col_torso, bevel_w=0.06), tag)
        for rz in (53.5, 59.5, 65.5):
            PH(lib.add_box(f"Chest_WingInnerRib_{tag}_{int(rz)}", (4.60, 0.34, 0.65), (sx * 9.40, -19.62, rz), mats["silver"], col_torso, bevel_w=0.04), tag)

        # Twin Lower Belly Buckle / Latch Tabs (`Bone_Torso_Upper`)
        PT(finalize_dx_chest_obj(
            f"Chest_DX_BellyLatchTab_{tag}", bm_t,
            [mats["silver"], mats["royal_blue"]], col_torso, sharp_deg=22.0,
        ))

    for k in ("wing_L", "strut_L", "tab_L", "medallion"):
        dx[k].free()

    # =========================================================================
    # 6. SCULPTED 19-OBJECT 8-VANE VOLCANIC BUSTER PLASMA CANNON (`Bone_Volcanic_Core` @ Y=-14.10m, Z=60.88m!)
    #    Stowed 1.8m deeper inside real DX chamber (`front vanes -15.38m` -> ZERO Top-Down peek behind closed medallion!)
    #    Telescopes ΔY = -6.10m proudly forward to Y=-20.20m / vanes -21.48m during Volcanic Buster!
    # =========================================================================
    volc_y = -14.10
    PV(lib.add_cyl("Volcanic_Barrel_OctShroud",    2.42, 2.00, (0.0, volc_y,        VOLC_Z), mats["piano_black"], col_torso, rot_deg=(90, 0, 0), verts=8,  bevel_w=0.09, hollow_r=1.92))
    PV(lib.add_cyl("Volcanic_Accel_OuterRing",     2.06, 1.50, (0.0, volc_y - 0.35, VOLC_Z), mats["silver"],      col_torso, rot_deg=(90, 0, 0), verts=32, bevel_w=0.05, hollow_r=1.68))
    PV(lib.add_cyl("Volcanic_InnerThroat_Wall",    1.72, 1.20, (0.0, volc_y - 0.10, VOLC_Z), mats["vent_jet_black"], col_torso, rot_deg=(90, 0, 0), verts=28, hollow_r=1.52))
    PV(lib.add_cyl("Volcanic_PlasmaLens_Back",     1.66, 0.34, (0.0, volc_y + 0.42, VOLC_Z), mats["dark"],        col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.03))
    PV(lib.add_cyl("Volcanic_PlasmaLens_Outer",    1.52, 0.32, (0.0, volc_y - 0.36, VOLC_Z), mats["volc_plasma_outer"], col_torso, rot_deg=(90, 0, 0), verts=28, bevel_w=0.06))
    PV(lib.add_cyl("Volcanic_Core_GridRing",       1.28, 0.14, (0.0, volc_y - 0.62, VOLC_Z), mats["piano_black"], col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.02, hollow_r=1.02))
    for ci in range(4):
        PV(lib.add_box(f"Volcanic_Core_CrossStrut_{ci}", (3.00, 0.12, 0.15), (0.0, volc_y - 0.62, VOLC_Z), mats["piano_black"], col_torso, rot_deg=(0, ci * 45.0, 0), bevel_w=0.02, bevel_seg=1))
    PV(lib.add_cyl("Volcanic_PlasmaLens_Bullseye", 0.58, 0.24, (0.0, volc_y - 0.56, VOLC_Z), mats["volc_plasma_core"], col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.05))
    for vi in range(8):
        ang = (2.0 * math.pi * vi) / 8.0 + math.pi / 8.0
        vx = math.cos(ang) * 1.72
        vz = VOLC_Z + math.sin(ang) * 1.72
        v_mat = mats["volc_accel_gold"] if (vi % 2 == 0) else mats["piano_black"]
        PV(lib.add_box(f"Volcanic_Iris_Vane_{vi}", (0.80, 0.42, 0.52), (vx, volc_y - 1.02, vz), v_mat, col_torso, rot_deg=(0, math.degrees(-ang), 0), bevel_w=0.04))

    mk_v = bpy.data.objects.new("Muzzle_VolcanicBuster", None)
    mk_v.empty_display_type = "SPHERE"
    mk_v.empty_display_size = 2.0
    mk_v.location = (0.0, -15.60, VOLC_Z)
    lib.link_to_col(mk_v, col_mk)
    PV(mk_v)

    none_mats = [o.name for o in bpy.data.objects if o.type == "MESH" and (len(o.data.materials) == 0 or any(m is None for m in o.data.materials))]
    if none_mats:
        raise RuntimeError(f"NONE_MATERIAL_GATE_FAILED ({len(none_mats)}): {none_mats[:10]}")

    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)

    c_objs = [o for o in col_torso.objects if o.type == "MESH"]
    xs, ys, zs = [], [], []
    dx_bd = 0
    for o in c_objs:
        for b in o.bound_box:
            w = o.matrix_world @ Vector(b)
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
        if "_DX_" in o.name:
            bc = bmesh.new()
            bc.from_mesh(o.data)
            dx_bd += sum(1 for e in bc.edges if e.is_boundary)
            bc.free()
    print(
        f"DIRECT_DX_CHEST_V7_3_OK: total_objects={len(bpy.data.objects)} torso_objs={len(col_torso.objects)} "
        f"dx_chest_open_bd={dx_bd} X=[{min(xs):.2f},{max(xs):.2f}] Y=[{min(ys):.2f},{max(ys):.2f}] "
        f"Z=[{min(zs):.2f},{max(zs):.2f}] none_mats=0"
    )


if __name__ == "__main__":
    integrate_dl_direct_chest_v7()
