#!/usr/bin/env python3
"""
Pass 6 — Film-Exact Sculpted Smooth-Bevel & Carved-Recess 2004 Toei PatStriker #01 / Dekaranger Robo (45m) Cockpit!

Upgrades over Pass 5 (eliminating harsh 90-deg blocky shapes -> authentic studio-prop sculpted curvature):
  - Angle-aware Smooth Normals (_finalize_bm: smooth curved surfaces + razor-clean >44-deg architectural creases!)
  - Multi-segment curved fillets (seg=2..3) & beveled cylinder caps everywhere (zero raw flat-shaded facets!)
  - Sculpted tapered trapezoidal automotive central S.P.D ★ cowl hood with smooth curved top roll-over shoulder,
    recessed horizontal seam channel, swept pilot gauge brow overhang & tapered corner fender pods!
  - TRUE CARVED-IN 3D RECESSES (add_recessed_well & add_cyl_hood):
      * Deep 45-deg mitered side red louver window cutouts with curved airfoil louver blades
      * Hollow sculpted cylindrical CRT radar sun-shades & analog chrome dial rings
      * Concave parabolic radar dome bowl + curved 2-arch wire cage (matching PatStriker_Cockpit.png!)
      * Deep recessed console wells for PatStriker screens, 6x4 tactical keypad & 6 curved intake gills
      * Vaulted rear hatch with smooth half-cylinder steel flutes, domed ruby sphere beacons & concave silver speaker cones
  - Curved 12-segment Bezier contoured ribbed X-harness straps + sculpted chamfered 4-point hydraulic clamp yokes!
  - Rounded cylindrical ergonomic throttle T-grip, silky 36x16 steering wheel rim, tapered fighter-jet switch pod &
    hollow arched acrylic missile-guard flip-cover over [R] JUSTICE FLASH! + Red/Blue [Z] STROBE switch!
"""

import json
import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

ROOT = "/home/buidi/Documents/dekabase_mecha"
TEX_DIR = os.path.join(ROOT, "assets/textures/dekaranger_cockpit")
GLB_OUT = os.path.join(ROOT, "assets/models/dekaranger_robo_cockpit.glb")
WORK_DIR = os.path.join(ROOT, "work/patstriker_cockpit_qa")
BLEND_OUT = os.path.join(WORK_DIR, "dekaranger_robo_cockpit.blend")
os.makedirs(WORK_DIR, exist_ok=True)

with open(os.path.join(TEX_DIR, "pat_atlas_manifest.json"), "r") as _f:
    ATLAS_MANIFEST = json.load(_f)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m, do_unlink=True)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat, do_unlink=True)
    for img in list(bpy.data.images):
        bpy.data.images.remove(img, do_unlink=True)


def get_col(name):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(col)
    return col


def link_col(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


# =============================================================================
# PACKED ORM PBR + LED ATLAS MATERIALS (Ultra-Low Draw Calls + Rich Metallic Look)
# =============================================================================
def mk_packed_pbr_mat():
    m = bpy.data.materials.new("Mat_Pat_PackedORM_PBR")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")

    img_alb = bpy.data.images.load(os.path.join(TEX_DIR, "atlas_pat_pbr_albedo.png"), check_existing=True)
    img_alb.colorspace_settings.name = "sRGB"
    tex_alb = nt.nodes.new("ShaderNodeTexImage")
    tex_alb.image = img_alb
    tex_alb.interpolation = "Closest"
    tex_alb.location = (-460, 220)
    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])

    img_orm = bpy.data.images.load(os.path.join(TEX_DIR, "atlas_pat_pbr_orm.png"), check_existing=True)
    img_orm.colorspace_settings.name = "Non-Color"
    tex_orm = nt.nodes.new("ShaderNodeTexImage")
    tex_orm.image = img_orm
    tex_orm.interpolation = "Closest"
    tex_orm.location = (-460, -100)

    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (-220, -100)
    nt.links.new(tex_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    gltf_out = nt.nodes.new("ShaderNodeGroup")
    gltf_ng = bpy.data.node_groups.get("glTF Material Output")
    if gltf_ng is None:
        gltf_ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        gltf_ng.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gltf_out.node_tree = gltf_ng
    gltf_out.location = (60, -240)
    nt.links.new(sep.outputs["Red"], gltf_out.inputs["Occlusion"])
    return m


def mk_packed_led_mat():
    m = bpy.data.materials.new("Mat_Pat_PackedLED")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.05
    bsdf.inputs["Roughness"].default_value = 0.16
    img = bpy.data.images.load(os.path.join(TEX_DIR, "atlas_pat_led.png"), check_existing=True)
    img.colorspace_settings.name = "sRGB"
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    tex.location = (-360, 120)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 2.6
    return m


def mk_solid_em(name, col, em_str=2.5, roughness=0.14):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*col, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.06
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Emission Color"].default_value = (*col, 1.0)
    bsdf.inputs["Emission Strength"].default_value = em_str
    return m


def mk_tex_mat(name, fname, metallic=0.12, roughness=0.30, em_str=1.5, alpha_blend=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    img = bpy.data.images.load(os.path.join(TEX_DIR, fname), check_existing=True)
    img.colorspace_settings.name = "sRGB"
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.location = (-360, 120)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if em_str > 0.0:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_str
    if alpha_blend:
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        m.blend_method = "BLEND"
    return m


def build_materials():
    pbr_atlas = mk_packed_pbr_mat()
    led_atlas = mk_packed_led_mat()
    mats = {
        "_pbr_atlas": pbr_atlas,
        "_led_atlas": led_atlas,
        # Dynamic individually controllable emissive materials
        "dyn_siren_red":   mk_solid_em("Mat_Pat_DynSirenRed",   (1.00, 0.04, 0.08), 3.0),
        "dyn_siren_blue":  mk_solid_em("Mat_Pat_DynSirenBlue",  (0.06, 0.38, 1.00), 3.0),
        "dyn_btn_0":       mk_solid_em("Mat_Pat_DynBtn0",       (1.00, 0.34, 0.16), 1.8),
        "dyn_btn_1":       mk_solid_em("Mat_Pat_DynBtn1",       (0.18, 0.96, 0.52), 1.8),
        "dyn_btn_2":       mk_solid_em("Mat_Pat_DynBtn2",       (0.86, 0.94, 1.00), 1.8),
        "dyn_btn_3":       mk_solid_em("Mat_Pat_DynBtn3",       (1.00, 0.12, 0.14), 2.4),
        "dyn_btn_4":       mk_solid_em("Mat_Pat_DynBtn4",       (1.00, 0.72, 0.08), 1.8),
        "dyn_btn_5":       mk_solid_em("Mat_Pat_DynBtn5",       (0.18, 0.86, 1.00), 1.8),
        "dyn_btn_strobe":  mk_solid_em("Mat_Pat_DynBtnStrobe",  (1.00, 0.08, 0.12), 2.8),
        "dyn_strobe_blue": mk_solid_em("Mat_Pat_DynStrobeBlue", (0.08, 0.44, 1.00), 2.8),
        "dyn_beacon_red":  mk_solid_em("Mat_Pat_DynBeaconRed",  (1.00, 0.06, 0.08), 2.2, roughness=0.08),
        "dyn_sync_1":      mk_solid_em("Mat_Pat_DynSync1",      (1.00, 0.06, 0.08), 2.4),
        "dyn_sync_2":      mk_solid_em("Mat_Pat_DynSync2",      (0.08, 0.44, 1.00), 2.4),
        "dyn_sync_3":      mk_solid_em("Mat_Pat_DynSync3",      (0.08, 0.96, 0.36), 2.4),
        "dyn_sync_4":      mk_solid_em("Mat_Pat_DynSync4",      (1.00, 0.78, 0.08), 2.4),
        "dyn_sync_5":      mk_solid_em("Mat_Pat_DynSync5",      (1.00, 0.20, 0.62), 2.4),
        "safety_glass":    mk_solid_em("Mat_Pat_SafetyCover",   (0.92, 0.08, 0.12), 0.72, roughness=0.08),
        # 2K textured decals, backlit button legends, keypad & live screens
        "tex_num_1":       mk_tex_mat("Mat_Pat_TexNum1",      "tex_transom_1_red.png",      0.08, 0.24, 2.0),
        "tex_wing_l":      mk_tex_mat("Mat_Pat_TexWingL",     "tex_transom_wing_L.png",     0.14, 0.30, 1.15),
        "tex_wing_r":      mk_tex_mat("Mat_Pat_TexWingR",     "tex_transom_wing_R.png",     0.14, 0.30, 1.15),
        "tex_soffit":      mk_tex_mat("Mat_Pat_TexSoffit",    "tex_soffit_telemetry.png",   0.12, 0.30, 1.05),
        "tex_spd_hood":    mk_tex_mat("Mat_Pat_TexSpdHood",   "tex_spd_hood_cowl.png",      0.34, 0.28, 0.36),
        "tex_pat_scr":     mk_tex_mat("Mat_Pat_TexPatScr",    "tex_console_patstriker.png", 0.08, 0.24, 1.55),
        "tex_5squad":      mk_tex_mat("Mat_Pat_Tex5Squad",    "tex_console_5squad_link.png",0.08, 0.24, 1.75),
        "tex_radar":       mk_tex_mat("Mat_Pat_TexRadarCRT",  "tex_radar_green_crt.png",    0.06, 0.22, 1.95),
        "tex_gauge":       mk_tex_mat("Mat_Pat_TexAnalogDial","tex_analog_gauge.png",       0.10, 0.24, 1.15),
        "tex_btn_legends": mk_tex_mat("Mat_Pat_TexBtnLegends","tex_btn_legends_atlas.png",  0.08, 0.22, 1.55),
        "tex_keypad":      mk_tex_mat("Mat_Pat_TexKeypad",    "tex_tactical_keypad.png",    0.14, 0.34, 0.72),
        "tex_crest":       mk_tex_mat("Mat_Pat_TexPoliceHex", "tex_police_hex_red.png",     0.10, 0.24, 1.15, alpha_blend=True),
    }
    return mats


def _resolve_mat_and_uv(mats, mat_key):
    if mat_key in ATLAS_MANIFEST["pbr"]:
        r = ATLAS_MANIFEST["pbr"][mat_key]
        return mats["_pbr_atlas"], ((r[0] + r[2]) * 0.5, (r[1] + r[3]) * 0.5)
    if mat_key in ATLAS_MANIFEST["led"]:
        r = ATLAS_MANIFEST["led"][mat_key]
        return mats["_led_atlas"], ((r[0] + r[2]) * 0.5, (r[1] + r[3]) * 0.5)
    return mats[mat_key], None


def _finalize_bm(bm, mesh, uv_pt, smooth_angle_deg=44.0):
    """Unified UVMap swatching + angle-aware smooth shading (silky curved bevels, crisp >44-deg creases in glTF!)."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    if uv_pt is not None:
        for f in bm.faces:
            for lp in f.loops:
                lp[uv_layer].uv = uv_pt
    for f in bm.faces:
        f.smooth = True
    if smooth_angle_deg < 179.0:
        thresh = math.radians(smooth_angle_deg)
        sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh]
        if sharp:
            bmesh.ops.split_edges(bm, edges=sharp)
    bm.to_mesh(mesh)
    bm.free()


# =============================================================================
# PASS 6 SCULPTED HARD-SURFACE CAD PRIMITIVES (Smooth Fillets + Carved Recesses)
# =============================================================================
def add_box(name, size, loc, mat_key, mats, col, rot_deg=(0, 0, 0), bevel_w=0.006, seg=2, parent=None):
    mat, uv_pt = _resolve_mat_and_uv(mats, mat_key)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel_w > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel_w, min(size) * 0.30), segments=seg, affect="EDGES", clamp_overlap=True)
    _finalize_bm(bm, mesh, uv_pt, 46.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_tapered_prism(name, bot_w, bot_d, top_w, top_d, height, loc, mat_key, mats, col, top_shift_x=0.0, top_shift_y=0.0, rot_deg=(0, 0, 0), bevel_w=0.018, seg=3, parent=None):
    """Sculpted tapered trapezoidal automotive prism with multi-segment curved edge fillets (zero 90-deg bricks!)."""
    mat, uv_pt = _resolve_mat_and_uv(mats, mat_key)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    hz = height * 0.5
    bw, bd = bot_w * 0.5, bot_d * 0.5
    tw, td = top_w * 0.5, top_d * 0.5
    v0 = bm.verts.new((-bw, -bd, -hz))
    v1 = bm.verts.new((+bw, -bd, -hz))
    v2 = bm.verts.new((+bw, +bd, -hz))
    v3 = bm.verts.new((-bw, +bd, -hz))
    v4 = bm.verts.new((-tw + top_shift_x, -td + top_shift_y, +hz))
    v5 = bm.verts.new((+tw + top_shift_x, -td + top_shift_y, +hz))
    v6 = bm.verts.new((+tw + top_shift_x, +td + top_shift_y, +hz))
    v7 = bm.verts.new((-tw + top_shift_x, +td + top_shift_y, +hz))
    bm.faces.new((v0, v3, v2, v1))
    bm.faces.new((v4, v5, v6, v7))
    bm.faces.new((v0, v1, v5, v4))
    bm.faces.new((v1, v2, v6, v5))
    bm.faces.new((v2, v3, v7, v6))
    bm.faces.new((v3, v0, v4, v7))
    if bevel_w > 0.0:
        max_b = min(bot_w, bot_d, top_w, top_d, height) * 0.28
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel_w, max_b), segments=seg, affect="EDGES", clamp_overlap=True)
    _finalize_bm(bm, mesh, uv_pt, 46.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_cyl(name, r1, r2, depth, segs, loc, mat_key, mats, col, rot_deg=(0, 0, 0), cap_bevel=True, parent=None):
    mat, uv_pt = _resolve_mat_and_uv(mats, mat_key)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    if cap_bevel and min(r1, r2) > 0.006 and depth > 0.008:
        cap_edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(55.0)]
        if cap_edges:
            boff = min(min(r1, r2) * 0.16, depth * 0.20, 0.005)
            bmesh.ops.bevel(bm, geom=cap_edges, offset=boff, segments=2, affect="EDGES", clamp_overlap=True)
    _finalize_bm(bm, mesh, uv_pt, 48.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_cyl_hood(name, r_in, r_out, depth, segs, loc, mat_key, mats, col, rot_deg=(0, 0, 0), slant=0.0, parent=None):
    """True carved hollow cylindrical sun-shade bezel (for Green CRT Radars, Analog Dials & Beacons!)."""
    mat, uv_pt = _resolve_mat_and_uv(mats, mat_key)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    hz = depth * 0.5
    bot_in, bot_out, top_in, top_out = [], [], [], []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        ca, sa = math.cos(a), math.sin(a)
        dz_top = slant * sa
        bot_in.append(bm.verts.new((ca * r_in, sa * r_in, -hz)))
        bot_out.append(bm.verts.new((ca * r_out, sa * r_out, -hz)))
        top_in.append(bm.verts.new((ca * r_in, sa * r_in, +hz + dz_top)))
        top_out.append(bm.verts.new((ca * r_out, sa * r_out, +hz + dz_top)))
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((bot_out[i], bot_out[j], top_out[j], top_out[i]))
        bm.faces.new((top_in[i], top_in[j], bot_in[j], bot_in[i]))
        bm.faces.new((top_out[i], top_out[j], top_in[j], top_in[i]))
        bm.faces.new((bot_in[i], bot_in[j], bot_out[j], bot_out[i]))
    lip_edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(55.0)]
    if lip_edges:
        bmesh.ops.bevel(bm, geom=lip_edges, offset=min((r_out - r_in) * 0.28, depth * 0.16, 0.004), segments=2, affect="EDGES", clamp_overlap=True)
    _finalize_bm(bm, mesh, uv_pt, 48.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_domed_lens(name, radius, height, segs, rings, loc, mat_key, mats, col, rot_deg=(0, 0, 0), parent=None):
    """Smooth hemispherical glass dome (for all 4 rear ruby alarm beacons, indicator jewels & toggle tips!)."""
    mat, uv_pt = _resolve_mat_and_uv(mats, mat_key)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    v_rings = []
    for r_i in range(rings):
        phi = (0.5 * math.pi * r_i) / rings  # 0 at equator -> pi/2 at pole
        rr = radius * math.cos(phi)
        zz = height * math.sin(phi)
        ring = [bm.verts.new((rr * math.cos(2.0 * math.pi * s / segs), rr * math.sin(2.0 * math.pi * s / segs), zz)) for s in range(segs)]
        v_rings.append(ring)
    apex = bm.verts.new((0.0, 0.0, height))
    for r_i in range(rings - 1):
        r0, r1 = v_rings[r_i], v_rings[r_i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    top_r = v_rings[-1]
    for s in range(segs):
        sn = (s + 1) % segs
        bm.faces.new((top_r[s], top_r[sn], apex))
    bm.faces.new(list(reversed(v_rings[0])))
    _finalize_bm(bm, mesh, uv_pt, 62.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_concave_dish(name, r_outer, depth, segs, loc, mat_key, mats, col, rot_deg=(0, 0, 0), parent=None):
    """True smooth concave parabolic bowl/speaker cone recessed cleanly along -Z."""
    mat, uv_pt = _resolve_mat_and_uv(mats, mat_key)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    rings = 4
    v_rings = []
    for ri in range(1, rings + 1):
        t = ri / float(rings)
        rr = r_outer * t
        zz = -depth * (1.0 - t * t)
        v_rings.append([bm.verts.new((rr * math.cos(2.0 * math.pi * s / segs), rr * math.sin(2.0 * math.pi * s / segs), zz)) for s in range(segs)])
    center = bm.verts.new((0.0, 0.0, -depth))
    for s in range(segs):
        sn = (s + 1) % segs
        bm.faces.new((center, v_rings[0][s], v_rings[0][sn]))
    for ri in range(rings - 1):
        r0, r1 = v_rings[ri], v_rings[ri + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r1[s], r1[sn], r0[sn]))
    _finalize_bm(bm, mesh, uv_pt, 68.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_recessed_well(name, outer_w, outer_h, inner_w, inner_h, depth, loc, rot_deg, mat_key, mats, col, bevel_w=0.006, seg=2, parent=None):
    """True carved-in 3D mitered architectural recess frame (sloped inner reveal walls, zero flat slab sticking out!)."""
    mat, uv_pt = _resolve_mat_and_uv(mats, mat_key)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    ow, oh = outer_w * 0.5, outer_h * 0.5
    iw, ih = inner_w * 0.5, inner_h * 0.5
    # Slight chamfer taper from outer front lip into recessed inner well (carved look!)
    iw_f, ih_f = iw + (ow - iw) * 0.25, ih + (oh - ih) * 0.25
    hz = depth * 0.5
    # Outer perimeter front & back
    of = [bm.verts.new(p) for p in ((-ow, -oh, +hz), (+ow, -oh, +hz), (+ow, +oh, +hz), (-ow, +oh, +hz))]
    ob = [bm.verts.new(p) for p in ((-ow, -oh, -hz), (+ow, -oh, -hz), (+ow, +oh, -hz), (-ow, +oh, -hz))]
    # Inner chamfered cutout front & recessed back
    inf = [bm.verts.new(p) for p in ((-iw_f, -ih_f, +hz), (+iw_f, -ih_f, +hz), (+iw_f, +ih_f, +hz), (-iw_f, +ih_f, +hz))]
    inb = [bm.verts.new(p) for p in ((-iw, -ih, -hz), (+iw, -ih, -hz), (+iw, +ih, -hz), (-iw, +ih, -hz))]
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((of[i], of[j], inf[j], inf[i]))   # front face border
        bm.faces.new((inf[i], inf[j], inb[j], inb[i])) # sloped carved inner reveal wall!
        bm.faces.new((ob[j], ob[i], of[i], of[j]))     # outer perimeter wall
        bm.faces.new((inb[j], inb[i], ob[i], ob[j]))   # rear cap
    if bevel_w > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel_w, (ow - iw_f) * 0.35, depth * 0.22), segments=seg, affect="EDGES", clamp_overlap=True)
    _finalize_bm(bm, mesh, uv_pt, 44.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_torus(name, major_r, minor_r, maj_seg, min_seg, loc, mat_key, mats, col, rot_deg=(0, 0, 0), parent=None):
    mat, uv_pt = _resolve_mat_and_uv(mats, mat_key)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    rings = []
    for i in range(maj_seg):
        theta = (2.0 * math.pi * i) / maj_seg
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(min_seg):
            phi = (2.0 * math.pi * j) / min_seg
            cp, sp = math.cos(phi), math.sin(phi)
            rr = major_r + minor_r * cp
            ring.append(bm.verts.new((rr * ct, rr * st, minor_r * sp)))
        rings.append(ring)
    for i in range(maj_seg):
        r0 = rings[i]
        r1 = rings[(i + 1) % maj_seg]
        for j in range(min_seg):
            jn = (j + 1) % min_seg
            bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
    _finalize_bm(bm, mesh, uv_pt, 85.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_curved_strap(name, p0, p1, p2, width, thick, segs, ribs, mat_strap, mat_rib, mats, col, parent=None):
    """Smooth quadratic Bezier curved contoured harness strap hugging DekaRed's chest (zero stiff straight planks!)."""
    def _bez(t):
        u = 1.0 - t
        return p0 * (u * u) + p1 * (2.0 * u * t) + p2 * (t * t)

    def _tan(t):
        return (2.0 * (1.0 - t) * (p1 - p0) + 2.0 * t * (p2 - p1)).normalized()

    mat, uv_pt = _resolve_mat_and_uv(mats, mat_strap)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    hw, ht = width * 0.5, thick * 0.5
    # Rounded 8-point stadium cross-section (zero sharp strap edges!)
    prof = [
        (-hw, -ht * 0.55), (-hw * 0.72, -ht), (+hw * 0.72, -ht), (+hw, -ht * 0.55),
        (+hw, +ht * 0.55), (+hw * 0.72, +ht), (-hw * 0.72, +ht), (-hw, +ht * 0.55),
    ]
    rings = []
    for i in range(segs + 1):
        t = i / float(segs)
        c = _bez(t)
        tv = _tan(t)
        side = tv.cross(Vector((0.0, 1.0, 0.0)))
        if side.length_squared < 0.01:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        norm = side.cross(tv).normalized()
        rings.append([bm.verts.new(c + side * px + norm * py) for px, py in prof])
    for i in range(segs):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(len(prof)):
            jn = (j + 1) % len(prof)
            bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    _finalize_bm(bm, mesh, uv_pt, 60.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    link_col(obj, col)

    # Molded smooth rounded horizontal grip ribs marching smoothly along the curve
    for ri in range(ribs):
        t = (ri + 0.5) / float(ribs)
        c = _bez(t)
        tv = _tan(t)
        q = Vector((0.0, 0.0, 1.0)).rotation_difference(tv)
        e_deg = tuple(math.degrees(a) for a in q.to_euler("XYZ"))
        add_box(f"{name}_Rib_{ri}", (width * 1.06, thick * 1.24, 0.014), c, mat_rib, mats, col, rot_deg=e_deg, bevel_w=0.004, seg=2, parent=parent)
    return obj


def add_basis_quad(name, width, height, center, right_vec, up_vec, mat_key, mats, col, parent=None):
    r = Vector(right_vec).normalized()
    u = Vector(up_vec).normalized()
    u = (u - r * u.dot(r)).normalized()
    c = Vector(center)
    hw, hh = width * 0.5, height * 0.5
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    v0 = bm.verts.new(c - r * hw - u * hh)
    v1 = bm.verts.new(c + r * hw - u * hh)
    v2 = bm.verts.new(c + r * hw + u * hh)
    v3 = bm.verts.new(c - r * hw + u * hh)
    f = bm.faces.new((v0, v1, v2, v3))
    for loop, uv in zip(f.loops, ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mats[mat_key])
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_basis_disc(name, radius, segs, center, right_vec, up_vec, mat_key, mats, col, parent=None):
    r = Vector(right_vec).normalized()
    u = Vector(up_vec).normalized()
    u = (u - r * u.dot(r)).normalized()
    c = Vector(center)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    vs = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        vs.append(bm.verts.new(c + r * (math.cos(a) * radius) + u * (math.sin(a) * radius)))
    f = bm.faces.new(vs)
    for i, loop in enumerate(f.loops):
        a = (2.0 * math.pi * i) / segs
        loop[uv_layer].uv = (0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mats[mat_key])
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


def add_empty(name, loc, col, rot_deg=(0, 0, 0), parent=None):
    emp = bpy.data.objects.new(name, None)
    emp.location = Vector(loc)
    emp.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    if parent:
        emp.parent = parent
    link_col(emp, col)
    return emp


def add_toggle_switch(name, loc, rot_deg, stalk_tilt_deg, mats, col):
    add_cyl(name + "_Nut", 0.011, 0.011, 0.008, 6, loc, "chrome", mats, col, rot_deg=rot_deg, cap_bevel=False)
    e = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix()
    up_d = e @ Vector((0, 0, 1))
    stk_rot = (rot_deg[0] + stalk_tilt_deg, rot_deg[1], rot_deg[2])
    add_cyl(name + "_Stalk", 0.0032, 0.0046, 0.028, 10, Vector(loc) + up_d * 0.014, "chrome", mats, col, rot_deg=stk_rot, cap_bevel=True)


def add_rotary_knob(name, loc, rot_deg, radius, mats, col):
    e = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix()
    up_d = e @ Vector((0, 0, 1))
    fwd_d = e @ Vector((0, 1, 0))
    p = Vector(loc)
    add_cyl(name + "_Base", radius * 1.18, radius * 1.24, 0.008, 18, p, "chrome", mats, col, rot_deg=rot_deg)
    add_cyl(name + "_Cap",  radius, radius * 0.86, 0.018, 18, p + up_d * 0.011, "black_rubber", mats, col, rot_deg=rot_deg)
    add_box(name + "_Pip",  (radius * 0.24, radius * 0.70, 0.004), p + up_d * 0.021 + fwd_d * (radius * 0.26), "chrome", mats, col, rot_deg=rot_deg, bevel_w=0.001, seg=2)


def add_micro_push_btn(name, loc, rot_deg, mat_key, mats, col, round_btn=True, sz=0.014):
    e = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix()
    up_d = e @ Vector((0, 0, 1))
    p = Vector(loc)
    if round_btn:
        add_cyl(name + "_Bez", sz * 1.16, sz * 1.24, 0.007, 14, p, "chrome", mats, col, rot_deg=rot_deg)
        add_domed_lens(name + "_Cap", sz * 0.84, 0.011, 14, 4, p + up_d * 0.004, mat_key, mats, col, rot_deg=rot_deg)
    else:
        add_box(name + "_Bez", (sz * 2.1, sz * 1.6, 0.008), p, "wall_dark", mats, col, rot_deg=rot_deg, bevel_w=0.002, seg=2)
        add_box(name + "_Cap", (sz * 1.7, sz * 1.2, 0.011), p + up_d * 0.008, mat_key, mats, col, rot_deg=rot_deg, bevel_w=0.003, seg=2)


def add_legend_quad(name, width, height, center, right_vec, up_vec, cell_idx, mats, col, parent=None):
    r = Vector(right_vec).normalized()
    u = Vector(up_vec).normalized()
    u = (u - r * u.dot(r)).normalized()
    c = Vector(center)
    hw, hh = width * 0.5, height * 0.5
    row_i, col_i = divmod(cell_idx, 4)
    u0, u1 = col_i * 0.25 + 0.006, (col_i + 1) * 0.25 - 0.006
    v1, v0 = 1.0 - row_i * 0.5 - 0.012, 1.0 - (row_i + 1) * 0.5 + 0.012

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    v_0 = bm.verts.new(c - r * hw - u * hh)
    v_1 = bm.verts.new(c + r * hw - u * hh)
    v_2 = bm.verts.new(c + r * hw + u * hh)
    v_3 = bm.verts.new(c - r * hw + u * hh)
    f = bm.faces.new((v_0, v_1, v_2, v_3))
    for lp, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        lp[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mats["tex_btn_legends"])
    if parent:
        obj.parent = parent
    link_col(obj, col)
    return obj


# =============================================================================
# 1. SCULPTED TRAPEZOIDAL POD SHELL + CARVED LOUVER CUTOUTS + VAULTED BULKHEAD
# =============================================================================
def build_pod_shell(mats, col, col_telem):
    FLOOR_Z = 0.02
    WALL_Z = 1.66
    CEIL_Z = 2.08
    Y_FRONT = -1.42
    Y_REAR = 1.28
    DEPTH = Y_REAR - Y_FRONT
    Y_MID = (Y_FRONT + Y_REAR) * 0.5

    add_box("Floor_Main", (2.26, DEPTH + 0.16, FLOOR_Z), (0.0, Y_MID, FLOOR_Z * 0.5), "wall_dark", mats, col, bevel_w=0.005, seg=2)
    for rx in (-0.34, 0.0, +0.34):
        add_box(f"Floor_Rib_{rx:+.2f}", (0.042, DEPTH - 0.28, 0.008), (rx, Y_MID, FLOOR_Z + 0.004), "wall_mid", mats, col, bevel_w=0.003, seg=2)
    for sx in (-0.42, +0.42):
        add_cyl(f"Floor_Conduit_{sx:+.2f}", 0.018, 0.018, 1.35, 14, (sx, -0.35, FLOOR_Z + 0.016), "steel_clamp", mats, col, rot_deg=(90, 0, 0))

    # Flat central ceiling deck + sculpted tapered crimson 6-ribbed overhead warning block right above red '1'!
    add_box("Ceiling_TopDeck", (1.36, DEPTH + 0.16, 0.10), (0.0, Y_MID, CEIL_Z + 0.05), "wall_mid", mats, col, bevel_w=0.008, seg=2)
    add_tapered_prism("Ceiling_VentBox", 0.40, 0.20, 0.46, 0.25, 0.068, (0.0, 0.84, CEIL_Z - 0.028), "crimson_paint", mats, col, bevel_w=0.010, seg=3)
    add_box("Ceiling_VentGlow", (0.36, 0.16, 0.014), (0.0, 0.84, CEIL_Z - 0.062), "led_red_soft", mats, col, bevel_w=0.002, seg=2)
    for vi in range(6):
        add_box(f"Ceiling_VentRib_{vi}", (0.014, 0.18, 0.022), (-0.155 + vi * 0.062, 0.84, CEIL_Z - 0.064), "wall_dark", mats, col, bevel_w=0.003, seg=2)

    for tag, sx in (("L", -1.0), ("R", +1.0)):
        tilt_y = -sx * 4.8
        add_box(f"Wall_SideLower_{tag}", (0.12, DEPTH + 0.10, 0.86), (sx * 1.08, Y_MID, 0.44), "wall_silver", mats, col, rot_deg=(0, tilt_y, 0), bevel_w=0.008, seg=2)
        add_box(f"Wall_SideFront_{tag}", (0.12, 0.94, 0.82), (sx * 1.00, -0.97, 1.25), "wall_silver", mats, col, rot_deg=(0, tilt_y, 0), bevel_w=0.008, seg=2)
        add_box(f"Wall_SideRear_{tag}",  (0.12, 0.86, 0.82), (sx * 1.00, +0.87, 1.25), "wall_silver", mats, col, rot_deg=(0, tilt_y, 0), bevel_w=0.008, seg=2)
        add_box(f"Wall_SideTop_{tag}",   (0.12, 1.04, 0.18), (sx * 0.96, -0.03, 1.59), "wall_silver", mats, col, rot_deg=(0, tilt_y, 0), bevel_w=0.008, seg=2)

        # TRUE CARVED-IN 3D 45-DEG CHAMFERED RED LOUVER WINDOW REVEAL + 6 CURVED AIRFOIL LOUVER BLADES!
        add_box(f"Louver_BackGlow_{tag}", (0.03, 0.94, 0.62), (sx * 1.12, -0.03, 1.18), "led_red", mats, col, rot_deg=(0, tilt_y, 0), bevel_w=0.002, seg=1)
        # Carved mitered recessed window frame facing inward toward cabin (X->Y=1.04m wide, Y->Z=0.70m tall, +Z->inward normal!)
        add_recessed_well(
            f"Louver_CarvedFrame_{tag}", 1.04, 0.70, 0.88, 0.56, 0.095,
            (sx * 1.01, -0.03, 1.18), (90.0 - sx * tilt_y, 0.0, -sx * 90.0),
            "wall_mid", mats, col, bevel_w=0.008, seg=3
        )
        for si in range(6):
            # Rounded airfoil-profile louver blades cleanly tucked inside the carved crimson lightwell!
            add_tapered_prism(
                f"Louver_Slat_{tag}_{si}", 0.115, 0.88, 0.088, 0.88, 0.020,
                (sx * 1.04, -0.03, 0.93 + si * 0.098), "wall_silver", mats, col,
                rot_deg=(0, sx * 22.0, 0), bevel_w=0.006, seg=3
            )

        # Chamfered vertical clip frame & metallic trim bar flanking louver (0.12m wide along Y x 0.44m tall along Z!)
        add_recessed_well(
            f"Side_ClipFrame_{tag}", 0.12, 0.44, 0.075, 0.36, 0.042,
            (sx * 0.965, +0.58, 1.16), (90.0 - sx * tilt_y, 0.0, -sx * 90.0),
            "wall_dark", mats, col, bevel_w=0.005, seg=2
        )
        add_box(f"Side_ClipPlate_{tag}", (0.024, 0.072, 0.35), (sx * 0.955, +0.58, 1.16), "steel_clamp", mats, col, rot_deg=(0, tilt_y, 0), bevel_w=0.006, seg=3)

        # 45-deg Sloped Upper Side Soffit + Rounded Architectural Corner Molding + Live Telemetry Strip
        dx, dz = 0.94 - 0.62, CEIL_Z - WALL_Z
        soff_len = math.hypot(dx, dz)
        soff_ang = math.degrees(math.atan2(dz, dx))
        sx_mid = sx * 0.78
        sz_mid = (WALL_Z + CEIL_Z) * 0.5
        add_box(f"Soffit_Panel_{tag}", (soff_len + 0.08, DEPTH + 0.10, 0.08), (sx_mid + sx * 0.03, Y_MID, sz_mid + 0.03), "wall_mid", mats, col, rot_deg=(0, sx * soff_ang, 0), bevel_w=0.008, seg=2)
        # Smooth rounded corner fillet molding along wall-to-soffit seam
        add_cyl(f"Soffit_SeamBead_{tag}", 0.022, 0.022, DEPTH - 0.08, 14, (sx * 0.935, Y_MID, WALL_Z - 0.01), "wall_dark", mats, col, rot_deg=(90, 0, 0))
        n_in = Vector((-sx * dz, 0.0, -dx)).normalized()
        u_soff = Vector((-sx * dx, 0.0, dz)).normalized()
        r_soff = u_soff.cross(n_in).normalized()
        add_basis_quad(f"Soffit_Screen_{tag}", 1.18, 0.40, Vector((sx_mid, 0.22, sz_mid)) + n_in * 0.014, r_soff, u_soff, "tex_soffit", mats, col_telem)

    # Rear Bulkhead (Y = +1.28m) — Deep Carved Vaulted Hatch + Rounded Half-Cylinder Flutes + Domed Ruby Beacons + Concave Speaker Dials!
    add_box("Wall_Rear_Main", (2.22, 0.14, CEIL_Z + 0.08), (0.0, Y_REAR + 0.07, CEIL_Z * 0.5), "wall_silver", mats, col, bevel_w=0.010, seg=2)
    add_recessed_well("Rear_HatchVaultFrame", 0.90, 1.54, 0.76, 1.40, 0.070, (0.0, Y_REAR - 0.025, 0.89), (90, 0, 0), "wall_dark", mats, col, bevel_w=0.008, seg=3)
    add_box("Rear_HatchPlate", (0.78, 0.035, 1.42), (0.0, Y_REAR - 0.015, 0.89), "wall_mid", mats, col, bevel_w=0.005, seg=2)
    for fi in range(7):
        # Smooth rounded half-cylinder architectural flutes instead of square bars!
        add_cyl(f"Rear_HatchFlute_{fi}", 0.015, 0.015, 1.36, 14, (-0.30 + fi * 0.10, Y_REAR - 0.034, 0.89), "wall_silver", mats, col)
    add_box("Rear_HatchTopGlow", (0.74, 0.028, 0.034), (0.0, Y_REAR - 0.055, 1.57), "led_red", mats, col, bevel_w=0.006, seg=2)
    add_basis_quad("Rear_PoliceHexCrest", 0.64, 0.64, (0.0, Y_REAR - 0.072, 1.30), (1, 0, 0), (0, 0, 1), "tex_crest", mats, col)

    for tag, sx in (("L", -1.0), ("R", +1.0)):
        bx = sx * 0.56
        add_tapered_prism(f"Rear_ColInner_{tag}", 0.21, 0.09, 0.19, 0.075, 1.48, (bx, Y_REAR - 0.04, 0.88), "wall_silver", mats, col, bevel_w=0.010, seg=3)
        for bi, bz in enumerate((1.46, 1.25)):
            # True carved recessed bezel pocket + hollow chamfered ring + GLOSSY DOMED RUBY SPHERE BEACON!
            add_recessed_well(f"Beacon_Pocket_{tag}_{bi}", 0.155, 0.155, 0.118, 0.118, 0.034, (bx, Y_REAR - 0.082, bz), (90, 0, 0), "wall_mid", mats, col, bevel_w=0.006, seg=2)
            add_cyl_hood(f"Beacon_Rim_{tag}_{bi}", 0.049, 0.062, 0.034, 24, (bx, Y_REAR - 0.090, bz), "wall_dark", mats, col, rot_deg=(90, 0, 0))
            add_domed_lens(f"Beacon_Lens_{tag}_{bi}", 0.048, 0.034, 24, 7, (bx, Y_REAR - 0.092, bz), "dyn_beacon_red", mats, get_col("ANIM_Beacons"), rot_deg=(90, 0, 0))
            add_box(f"Beacon_Plate_{tag}_{bi}", (0.108, 0.008, 0.020), (bx, Y_REAR - 0.088, bz - 0.088), "wall_silver", mats, col, bevel_w=0.003, seg=2)
        for di, dz in enumerate((0.95, 0.77)):
            # Smooth rubber torus ring + true CONCAVE silver speaker/pressure cone + domed ruby center jewel!
            add_torus(f"Gauge_Outer_{tag}_{di}", 0.060, 0.011, 24, 10, (bx, Y_REAR - 0.084, dz), "black_rubber", mats, col, rot_deg=(90, 0, 0))
            add_concave_dish(f"Gauge_Face_{tag}_{di}", 0.055, 0.018, 24, (bx, Y_REAR - 0.086, dz), "chrome", mats, col, rot_deg=(90, 0, 0))
            add_domed_lens(f"Gauge_Dot_{tag}_{di}", 0.012, 0.010, 14, 4, (bx, Y_REAR - 0.082, dz), "led_red", mats, col, rot_deg=(90, 0, 0))
        ox = sx * 0.76
        add_tapered_prism(f"Rear_ColOuter_{tag}", 0.18, 0.075, 0.16, 0.062, 1.48, (ox, Y_REAR - 0.03, 0.88), "wall_silver", mats, col, bevel_w=0.009, seg=3)
        for ri, (rz, lmat) in enumerate(((1.48, "led_amber"), (1.37, "led_amber"), (1.26, "led_green"))):
            add_recessed_well(f"LedPod_Box_{tag}_{ri}", 0.130, 0.066, 0.106, 0.044, 0.024, (ox, Y_REAR - 0.070, rz), (90, 0, 0), "wall_dark", mats, col, bevel_w=0.004, seg=2)
            for li in (-1, 0, 1):
                add_box(f"LedPod_Dot_{tag}_{ri}_{li}", (0.022, 0.014, 0.019), (ox + li * 0.032, Y_REAR - 0.078, rz), lmat, mats, col, bevel_w=0.004, seg=2)
        for ki in (-1, 0, 1):
            add_rotary_knob(f"Rear_MicroKnob_{tag}_{ki}", (ox + ki * 0.038, Y_REAR - 0.072, 1.15), (-90, 0, 0), 0.012, mats, col)

    # Canted Upper Rear Transom ('Wing L | Red 1 | Wing R') -> Sculpted Tapered Trapezoid matching 45-deg soffit slopes!
    tr_ang = 24.0
    tr_rad = math.radians(tr_ang)
    tr_y, tr_z = 1.05, 1.86
    add_tapered_prism("Transom_MainHousing", 1.72, 0.095, 1.28, 0.085, 0.44, (0.0, tr_y + 0.048, tr_z + 0.022), "wall_mid", mats, col, rot_deg=(-tr_ang, 0, 0), bevel_w=0.010, seg=3)
    r_tr = Vector((1.0, 0.0, 0.0))
    u_tr = Vector((0.0, -math.sin(tr_rad), math.cos(tr_rad))).normalized()
    n_tr = r_tr.cross(u_tr).normalized()
    p_tr = Vector((0.0, tr_y, tr_z)) + n_tr * 0.005
    add_basis_quad("Transom_Center_1", 0.38, 0.40, p_tr, r_tr, u_tr, "tex_num_1", mats, col)
    add_basis_quad("Transom_Wing_L",   0.58, 0.40, p_tr + Vector((-0.49, 0.0, 0.0)), r_tr, u_tr, "tex_wing_l", mats, col_telem)
    add_basis_quad("Transom_Wing_R",   0.58, 0.40, p_tr + Vector((+0.49, 0.0, 0.0)), r_tr, u_tr, "tex_wing_r", mats, col_telem)

    # Front Panoramic Armored Windshield Frame (smooth tapered chamfered A-pillars & contoured glare lip!)
    add_box("Front_LowerWall", (2.18, 0.14, 0.56), (0.0, Y_FRONT + 0.04, 0.29), "wall_dark", mats, col, bevel_w=0.010, seg=2)
    for tag, sx in (("L", -1.0), ("R", +1.0)):
        add_tapered_prism(f"Front_APillar_{tag}", 0.125, 0.15, 0.095, 0.13, 1.28, (sx * 0.97, Y_FRONT + 0.06, 1.22), "wall_mid", mats, col, rot_deg=(0, -sx * 5.0, 0), bevel_w=0.012, seg=3)
        add_box(f"Front_APillarTrim_{tag}", (0.024, 0.030, 1.12), (sx * 0.91, Y_FRONT + 0.10, 1.22), "crimson_paint", mats, col, rot_deg=(0, -sx * 5.0, 0), bevel_w=0.006, seg=2)
    add_tapered_prism("Front_UpperBrow", 1.92, 0.20, 1.72, 0.18, 0.22, (0.0, Y_FRONT + 0.09, 1.98), "wall_mid", mats, col, bevel_w=0.016, seg=3)
    add_box("Front_GlareLip", (1.76, 0.18, 0.046), (0.0, Y_FRONT + 0.16, 1.88), "hood_charcoal", mats, col, bevel_w=0.012, seg=3)


# =============================================================================
# 2. ERGONOMIC RACING BUCKET SEAT + SCULPTED 4-POINT HARNESS YOKES & CURVED STRAPS
# =============================================================================
def build_seat_and_harness(mats, col):
    add_tapered_prism("Seat_BasePedestal", 0.38, 0.42, 0.30, 0.34, 0.40, (0.0, -0.08, 0.21), "wall_dark", mats, col, bevel_w=0.016, seg=3)
    add_tapered_prism("Seat_Cushion", 0.52, 0.50, 0.48, 0.46, 0.11, (0.0, -0.14, 0.455), "leather", mats, col, bevel_w=0.026, seg=3)
    for sx in (-1.0, +1.0):
        add_tapered_prism(f"Seat_ThighBolster_{sx:+.0f}", 0.095, 0.46, 0.070, 0.42, 0.14, (sx * 0.27, -0.14, 0.52), "leather", mats, col, rot_deg=(0, sx * 14, 0), bevel_w=0.022, seg=3)
    add_tapered_prism("Seat_Backrest", 0.48, 0.12, 0.40, 0.10, 0.66, (0.0, +0.10, 0.84), "leather", mats, col, rot_deg=(7, 0, 0), bevel_w=0.026, seg=3)
    add_tapered_prism("Seat_BackShell", 0.52, 0.065, 0.44, 0.055, 0.72, (0.0, +0.16, 0.86), "steel_clamp", mats, col, rot_deg=(7, 0, 0), bevel_w=0.016, seg=3)
    for sx in (-1.0, +1.0):
        add_tapered_prism(f"Seat_RibBolster_{sx:+.0f}", 0.09, 0.17, 0.07, 0.14, 0.52, (sx * 0.25, +0.06, 0.85), "leather", mats, col, rot_deg=(7, 0, sx * 18), bevel_w=0.022, seg=3)
    add_tapered_prism("Seat_HeadrestPad", 0.30, 0.10, 0.24, 0.085, 0.16, (0.0, +0.12, 1.18), "leather", mats, col, bevel_w=0.022, seg=3)
    for sx in (-1.0, +1.0):
        add_tapered_prism(f"Seat_CollarWing_{sx:+.0f}", 0.11, 0.13, 0.08, 0.10, 0.16, (sx * 0.19, +0.08, 1.14), "steel_clamp", mats, col, rot_deg=(0, 0, -sx * 24), bevel_w=0.014, seg=3)

    # Articulated Sculpted 4-Point Mechanical Shoulder Harness Clamps + Smooth 12-Seg Bezier Ribbed X-Straps!
    col_har = get_col("ANIM_HarnessRig")
    h_piv = add_empty("SM_PatCockpit_HarnessRig", (0.0, +0.26, 1.00), col_har)
    h_off = Vector((0.0, +0.26, 1.00))
    for tag, sx in (("L", -1.0), ("R", +1.0)):
        add_tapered_prism(f"Harness_RearPylon_{tag}", 0.095, 0.74, 0.075, 0.70, 0.09, (sx * 0.40, +0.76, 1.15), "wall_mid", mats, col, bevel_w=0.012, seg=3)
        add_cyl(f"Harness_Piston_{tag}", 0.019, 0.019, 0.52, 16, (sx * 0.40, +0.62, 1.22), "chrome", mats, col, rot_deg=(90, 0, 0))
        # Tapered sculpted industrial hydraulic clamp yokes + cylindrical pivot knuckles!
        add_tapered_prism(f"Harness_UpperArm_{tag}",  0.24, 0.105, 0.20, 0.085, 0.11, Vector((sx * 0.42, +0.34, 1.19)) - h_off, "steel_clamp", mats, col_har, rot_deg=(0, sx * 34, 0), bevel_w=0.016, seg=3, parent=h_piv)
        add_tapered_prism(f"Harness_UpperHead_{tag}", 0.115, 0.125, 0.092, 0.105, 0.195, Vector((sx * 0.51, +0.30, 1.15)) - h_off, "steel_clamp", mats, col_har, rot_deg=(0, sx * 34, 0), bevel_w=0.016, seg=3, parent=h_piv)
        add_cyl(f"Harness_Knuckle_{tag}",   0.044, 0.044, 0.115, 18, Vector((sx * 0.35, +0.26, 1.22)) - h_off, "wall_dark", mats, col_har, rot_deg=(90, 0, 0), parent=h_piv)
        add_cyl(f"Harness_BoltPin_{tag}",   0.024, 0.024, 0.135, 16, Vector((sx * 0.46, +0.30, 1.18)) - h_off, "chrome", mats, col_har, rot_deg=(90, 0, 0), parent=h_piv)
        add_domed_lens(f"Harness_LockLED_{tag}", 0.013, 0.010, 12, 4, Vector((sx * 0.51, +0.235, 1.16)) - h_off, "led_green", mats, col_har, rot_deg=(90, 0, 0), parent=h_piv)
        add_tapered_prism(f"Harness_LowerArm_{tag}",   0.145, 0.62, 0.115, 0.58, 0.09, (sx * 0.41, +0.64, 0.75), "steel_clamp", mats, col, bevel_w=0.012, seg=3)
        add_tapered_prism(f"Harness_LowerClamp_{tag}", 0.095, 0.115, 0.080, 0.098, 0.175, Vector((sx * 0.41, +0.26, 0.77)) - h_off, "steel_clamp", mats, col_har, bevel_w=0.014, seg=3, parent=h_piv)

        # Smooth 12-segment Bezier contoured black rubber X-harness straps hugging DekaRed's chest!
        p0 = Vector((sx * 0.34, +0.18, 1.19)) - h_off
        p1 = Vector((sx * 0.20, -0.24, 1.07)) - h_off
        p2 = Vector((sx * 0.14, -0.28, 0.79)) - h_off
        add_curved_strap(f"Harness_Strap_{tag}", p0, p1, p2, 0.072, 0.022, 12, 10, "black_rubber", "wall_mid", mats, col_har, parent=h_piv)


# =============================================================================
# 3. SCULPTED AUTOMOTIVE S.P.D ★ HOOD + CARVED CONSOLES + HOODED CRTS + KEYPAD
# =============================================================================
def build_consoles_and_dash(mats, col, col_telem, col_rad, col_5sq, col_pmfd):
    # A. SCULPTED TAPERED AUTOMOTIVE INSTRUMENT BINNACLE HOOD ('S.P.D ★' — zero harsh 90-deg slab!)
    add_tapered_prism("Dash_CenterBase", 0.62, 0.38, 0.54, 0.30, 0.50, (0.0, -0.79, 0.27), "wall_dark", mats, col, bevel_w=0.022, seg=3)
    # Main tapered automotive cowl body (wide 0.68m base -> smooth curved 0.56m rounded top shoulder!)
    add_tapered_prism("Dash_CenterHood", 0.68, 0.33, 0.56, 0.25, 0.39, (0.0, -0.78, 0.785), "hood_charcoal", mats, col, top_shift_y=+0.022, rot_deg=(-8, 0, 0), bevel_w=0.036, seg=3)
    # Recessed horizontal styling groove & lower sculpted valance trim below S.P.D ★
    add_tapered_prism("Dash_FrontValance", 0.64, 0.07, 0.60, 0.05, 0.11, (0.0, -0.925, 0.625), "wall_dark", mats, col, rot_deg=(-12, 0, 0), bevel_w=0.012, seg=3)
    # Swept rounded upper glare-shield brow overhanging Pilot Analog Gauges & SP License
    add_tapered_prism("Dash_PilotBrow", 0.58, 0.18, 0.50, 0.12, 0.042, (0.0, -0.68, 0.968), "hood_charcoal", mats, col, rot_deg=(-6, 0, 0), bevel_w=0.014, seg=3)

    # Flush-mounted S.P.D ★ front emblem fascia (exact front slope matching Dash_CenterHood!)
    ang_hd = math.radians(11.0)
    r_hd = Vector((1.0, 0.0, 0.0))
    u_hd = Vector((0.0, math.sin(ang_hd), math.cos(ang_hd))).normalized()
    n_hd = r_hd.cross(u_hd).normalized()
    add_basis_quad("Dash_SPD_FrontCowl", 0.54, 0.23, Vector((0.0, -0.78, 0.815)) + n_hd * 0.162, r_hd, u_hd, "tex_spd_hood", mats, col)

    # Pilot-Facing 1P Sculpted Instrument Recess + 3D Docked SP License #01 + Hollow Chrome Analog Gauge Rings!
    add_tapered_prism("Dash_PilotBezel", 0.58, 0.052, 0.54, 0.044, 0.20, (0.0, -0.635, 0.87), "wall_dark", mats, col, rot_deg=(-18, 0, 0), bevel_w=0.010, seg=3)
    add_box("Dash_SPLic_Body", (0.112, 0.026, 0.082), (0.0, -0.628, 0.905), "crimson_paint", mats, col, rot_deg=(-18, 0, 0), bevel_w=0.006, seg=3)
    add_recessed_well("Dash_SPLic_Trim", 0.124, 0.094, 0.104, 0.074, 0.018, (0.0, -0.624, 0.905), (-108, 0, 0), "chrome", mats, col, bevel_w=0.003, seg=2)
    add_box("Dash_SPLic_Gold", (0.056, 0.008, 0.036), (0.0, -0.612, 0.893), "gold_badge", mats, col, rot_deg=(-18, 0, 0), bevel_w=0.002, seg=2)
    add_box("Dash_SPLic_LedO", (0.028, 0.008, 0.024), (-0.022, -0.610, 0.928), "led_cyan", mats, col, rot_deg=(-18, 0, 0), bevel_w=0.002, seg=2)
    add_box("Dash_SPLic_LedX", (0.028, 0.008, 0.024), (+0.022, -0.610, 0.928), "led_red", mats, col, rot_deg=(-18, 0, 0), bevel_w=0.002, seg=2)

    m_dash = Euler((math.radians(-18), 0.0, 0.0), "XYZ").to_matrix()
    r_d = m_dash @ Vector((-1.0, 0.0, 0.0))
    u_d = m_dash @ Vector((0.0, 0.0, 1.0))
    n_d = r_d.cross(u_d).normalized()
    for gx, gnm in ((-0.215, "Speed"), (+0.215, "Power")):
        gp = Vector((gx, -0.628, 0.912))
        # Hollow sculpted chrome watch-bezel ring framing recessed analog dial!
        add_cyl_hood(f"Gauge_Bezel_{gnm}", 0.058, 0.072, 0.028, 28, gp + n_d * 0.006, "chrome", mats, col, rot_deg=(72, 0, 0), slant=0.006)
        add_basis_disc(f"Gauge_Dial_{gnm}", 0.059, 28, gp + n_d * 0.011, r_d, u_d, "tex_gauge", mats, col)

    # =========================================================================
    # LEFT SIDE OF FRAME (-X = PILOT'S RIGHT HAND!): Sculpted Console + Recessed Screen + Throttle Quadrant
    # =========================================================================
    ang_s = math.radians(26.0)
    ca, sa = math.cos(ang_s), math.sin(ang_s)
    add_tapered_prism("Console_Left_Base", 0.56, 1.48, 0.48, 1.42, 0.56, (-0.78, -0.46, 0.30), "console_grey", mats, col, bevel_w=0.022, seg=3)
    add_tapered_prism("Console_Left_Slope", 0.58, 1.44, 0.52, 1.38, 0.10, (-0.72, -0.46, 0.62), "wall_mid", mats, col, rot_deg=(0, 26, 0), bevel_w=0.018, seg=3)
    n_l = Vector((sa, 0.0, ca)).normalized()
    u_l = Vector((-ca, 0.0, sa)).normalized()
    r_l = Vector((0.0, 1.0, 0.0))
    # Carved recessed bezel frame around Left PatStriker Diagnostic Screen!
    p_lscr = Vector((-0.73, +0.04, 0.62)) + n_l * 0.054
    add_recessed_well("Console_Left_PatFrame", 0.30, 0.43, 0.24, 0.37, 0.026, p_lscr, (0, 26, 0), "wall_dark", mats, col, bevel_w=0.005, seg=2)
    add_basis_quad("Console_Left_PatScreen", 0.37, 0.24, p_lscr + n_l * 0.004, r_l, u_l, "tex_pat_scr", mats, col_telem)

    # Raised Sculpted Mechanical Throttle Quadrant Housing (tapered chamfered sides + smooth recessed slot!)
    add_tapered_prism("Throttle_Pedestal", 0.16, 0.36, 0.135, 0.33, 0.14, (-0.46, -0.44, 0.61), "wall_dark", mats, col, bevel_w=0.012, seg=3)
    add_tapered_prism("Throttle_TrackHousing", 0.15, 0.37, 0.125, 0.34, 0.062, (-0.46, -0.44, 0.69), "wall_mid", mats, col, rot_deg=(0, 10, 0), bevel_w=0.012, seg=3)
    for ti in range(7):
        add_box(f"Throttle_Notch_{ti}", (0.044, 0.012, 0.016), (-0.43, -0.56 + ti * 0.04, 0.722), "chrome", mats, col, bevel_w=0.003, seg=2)
    add_cyl("Throttle_DetentDiscA", 0.052, 0.052, 0.024, 24, (-0.54, -0.50, 0.70), "steel_clamp", mats, col, rot_deg=(0, 90, 0))
    add_cyl("Throttle_DetentDiscB", 0.038, 0.038, 0.024, 24, (-0.54, -0.40, 0.70), "steel_clamp", mats, col, rot_deg=(0, 90, 0))

    # Swept Aerodynamic Tapered Corner Fender Cowls flanking bottom-left & bottom-right foreground (PatStriker_Cockpit.png!)
    for sx, tag in ((-1.0, "L"), (+1.0, "R")):
        add_tapered_prism(
            f"Hood_CornerCowl_{tag}", 0.22, 0.26, 0.12, 0.16, 0.155,
            (sx * 0.72, -1.04, 0.72), "hood_charcoal", mats, col,
            top_shift_x=-sx * 0.025, top_shift_y=+0.025,
            rot_deg=(-14, sx * 12, sx * 16), bevel_w=0.024, seg=3
        )

    for si in range(6):
        sp = Vector((-0.78, -0.26 - si * 0.072, 0.65)) + n_l * 0.056
        add_toggle_switch(f"Toggle_L_{si}", sp, (0, 26, 0), -18 if si % 2 == 0 else 18, mats, col)
    add_tapered_prism("LeftWall_SubPanel", 0.042, 0.25, 0.032, 0.22, 0.155, (-0.95, -0.44, 0.78), "wall_dark", mats, col, bevel_w=0.008, seg=2)
    add_rotary_knob("LeftWall_Dial_0", (-0.93, -0.38, 0.80), (0, 90, 0), 0.020, mats, col)
    add_rotary_knob("LeftWall_Dial_1", (-0.93, -0.48, 0.76), (0, 90, 0), 0.018, mats, col)
    add_micro_push_btn("LeftWall_PilotLED", (-0.93, -0.43, 0.83), (0, 90, 0), "led_red", mats, col, True, 0.010)
    for fi, fmat in enumerate(("led_red", "led_amber", "led_green", "led_cyan")):
        fp = Vector((-0.56 - (fi % 2) * 0.068, -0.74 - (fi // 2) * 0.062, 0.60)) + n_l * 0.052
        add_micro_push_btn(f"FrontLeft_Btn_{fi}", fp, (0, 26, 0), fmat, mats, col, False, 0.016)
    add_rotary_knob("FrontLeft_Selector", Vector((-0.74, -0.82, 0.66)) + n_l * 0.055, (0, 26, 0), 0.026, mats, col)

    # Front-Left A-Pillar 5-DEKAMACHINE COMBINER SQUAD LINK MONITOR (sleek tapered bezel + carved screen reveal!)
    yaw_l = math.radians(36.0)
    pitch_m = math.radians(-12.0)
    m_l = Euler((pitch_m, 0.0, yaw_l), "XYZ").to_matrix()
    r_5sq = m_l @ Vector((-1.0, 0.0, 0.0))
    u_5sq = m_l @ Vector((0.0, 0.0, 1.0))
    n_5sq = r_5sq.cross(u_5sq).normalized()
    add_tapered_prism("Console_5Squad_Bezel", 0.43, 0.044, 0.40, 0.036, 0.245, (-0.70, -1.16, 0.90), "wall_dark", mats, col, rot_deg=(-12, 0, 36), bevel_w=0.010, seg=3)
    add_recessed_well("Console_5Squad_Frame", 0.41, 0.225, 0.365, 0.185, 0.020, Vector((-0.70, -1.16, 0.90)) + n_5sq * 0.022, (-102, 0, 36), "steel_clamp", mats, col, bevel_w=0.004, seg=2)
    add_basis_quad("SM_PatScreen_5Squad", 0.37, 0.19, Vector((-0.70, -1.16, 0.90)) + n_5sq * 0.026, r_5sq, u_5sq, "tex_5squad", mats, col_5sq)

    # =========================================================================
    # RIGHT SIDE OF FRAME (+X = PILOT'S LEFT HAND!): Sculpted Console + Concave Radar Bowl + Hooded CRTs + Recessed Keypad
    # =========================================================================
    add_tapered_prism("Console_Right_Base", 0.56, 1.48, 0.48, 1.42, 0.56, (+0.78, -0.46, 0.30), "console_grey", mats, col, bevel_w=0.022, seg=3)
    add_tapered_prism("Console_Right_Slope", 0.58, 1.44, 0.52, 1.38, 0.10, (+0.72, -0.46, 0.62), "wall_mid", mats, col, rot_deg=(0, -26, 0), bevel_w=0.018, seg=3)
    n_r = Vector((-sa, 0.0, ca)).normalized()
    u_r = Vector((ca, 0.0, sa)).normalized()
    r_r = Vector((0.0, -1.0, 0.0))

    # Carved recessed bezel around Right PatStriker Diagnostic Screen
    p_rscr = Vector((+0.73, +0.04, 0.62)) + n_r * 0.054
    add_recessed_well("Console_Right_PatFrame", 0.30, 0.43, 0.24, 0.37, 0.026, p_rscr, (0, -26, 0), "wall_dark", mats, col, bevel_w=0.005, seg=2)
    add_basis_quad("Console_Right_PatScreen", 0.37, 0.24, p_rscr + n_r * 0.004, r_r, u_r, "tex_pat_scr", mats, col_telem)

    # True CONCAVE Hemispherical Radar Dome Bowl + Hollow Rim + Curved 2-Arch Protective Dome Cage (PatStriker_Cockpit.png!)
    p_dish = Vector((+0.73, -0.26, 0.62)) + n_r * 0.055
    add_cyl_hood("Console_Right_DishRing", 0.082, 0.104, 0.036, 26, p_dish + n_r * 0.008, "wall_dark", mats, col, rot_deg=(0, -26, 0))
    add_concave_dish("Console_Right_DishBowl", 0.084, 0.028, 26, p_dish + n_r * 0.010, "wall_silver", mats, col, rot_deg=(0, -26, 0))
    add_torus("Console_Right_DishRim", 0.088, 0.009, 28, 12, p_dish + n_r * 0.026, "chrome", mats, col, rot_deg=(0, -26, 0))

    # Twin HOLLOW ANGLED CYLINDRICAL SUN-SHADE HOODS around the Glowing Green CRT Radar Scopes (carved deep wells!)
    for ri, ry in enumerate((-0.48, -0.72)):
        p_crt = Vector((+0.74, ry, 0.62)) + n_r * 0.056
        add_cyl_hood(f"RadarCRT_Hood_{ri}", 0.080, 0.100, 0.042, 28, p_crt + n_r * 0.012, "wall_dark", mats, col, rot_deg=(0, -26, 0), slant=0.014)
        add_torus(f"RadarCRT_Lip_{ri}", 0.088, 0.006, 28, 10, p_crt + n_r * 0.032, "steel_clamp", mats, col, rot_deg=(0, -26, 0))
        add_basis_disc(f"RadarCRT_Face_{ri}", 0.081, 28, p_crt + n_r * 0.014, r_r, u_r, "tex_radar", mats, col_rad)
    for ci, (cy, cm) in enumerate(((-0.37, "led_green"), (-0.59, "led_amber"), (-0.61, "led_red"), (-0.83, "led_cyan"))):
        cp = Vector((+0.68, cy, 0.595)) + n_r * 0.056
        add_micro_push_btn(f"CRT_CalBtn_{ci}", cp, (0, -26, 0), cm, mats, col, False, 0.012)
    add_rotary_knob("CRT_TuneKnob_0", Vector((+0.62, -0.48, 0.57)) + n_r * 0.056, (0, -26, 0), 0.018, mats, col)
    add_rotary_knob("CRT_TuneKnob_1", Vector((+0.62, -0.72, 0.57)) + n_r * 0.056, (0, -26, 0), 0.018, mats, col)

    # Raised Sculpted Upper Console Rail + Film-Exact 12-Button / 3-Knob Array marching beneath the right red louver!
    add_tapered_prism("Console_Right_RailBar", 0.085, 1.18, 0.068, 1.14, 0.028, Vector((+0.91, -0.34, 0.715)) + n_r * 0.046, "wall_dark", mats, col, rot_deg=(0, -26, 0), bevel_w=0.008, seg=3)
    rail_mats = ("led_red", "black_rubber", "led_green", "chrome", "led_amber", "black_rubber", "led_red", "led_cyan", "chrome", "led_green", "led_red", "black_rubber")
    for ui, rmat in enumerate(rail_mats):
        up_p = Vector((+0.91, +0.16 - ui * 0.082, 0.72)) + n_r * 0.060
        if ui in (2, 7, 10):
            add_rotary_knob(f"RightRail_Knob_{ui}", up_p, (0, -26, 0), 0.017, mats, col)
        else:
            add_micro_push_btn(f"RightRail_Btn_{ui}", up_p, (0, -26, 0), rmat, mats, col, (ui % 2 == 0), 0.013)

    # Carved Recessed 6x4 TACTICAL MECHANICAL KEYPAD WELL + Smooth Ergonomic Contoured Palm-Rest Cushion!
    kp_p = Vector((+0.57, -0.82, 0.555)) + n_r * 0.054
    add_recessed_well("Console_Right_KeypadFrame", 0.215, 0.235, 0.172, 0.192, 0.026, kp_p, (0, -26, 0), "wall_dark", mats, col, bevel_w=0.005, seg=2)
    add_basis_quad("Console_Right_Keypad", 0.175, 0.195, kp_p + n_r * 0.004, r_r, u_r, "tex_keypad", mats, col)
    add_tapered_prism("Console_Right_PalmPod", 0.105, 0.14, 0.075, 0.11, 0.062, (+0.44, -0.88, 0.58), "black_rubber", mats, col, rot_deg=(-10, -14, 0), bevel_w=0.020, seg=3)

    for si in range(6):
        sp = Vector((+0.84, -0.32 - si * 0.072, 0.68)) + n_r * 0.056
        add_toggle_switch(f"Toggle_R_{si}", sp, (0, -26, 0), 16 if si % 2 == 0 else -16, mats, col)

    # Front-Right A-Pillar PatStriker Tactical MFD (sleek tapered bezel + carved screen reveal!)
    m_r = Euler((pitch_m, 0.0, -yaw_l), "XYZ").to_matrix()
    r_rmfd = m_r @ Vector((-1.0, 0.0, 0.0))
    u_rmfd = m_r @ Vector((0.0, 0.0, 1.0))
    n_rmfd = r_rmfd.cross(u_rmfd).normalized()
    add_tapered_prism("Console_RightMFD_Bezel", 0.41, 0.044, 0.38, 0.036, 0.235, (+0.70, -1.16, 0.90), "wall_dark", mats, col, rot_deg=(-12, 0, -36), bevel_w=0.010, seg=3)
    add_recessed_well("Console_RightMFD_Frame", 0.39, 0.215, 0.345, 0.175, 0.020, Vector((+0.70, -1.16, 0.90)) + n_rmfd * 0.022, (-102, 0, -36), "steel_clamp", mats, col, bevel_w=0.004, seg=2)
    add_basis_quad("SM_PatScreen_PatMFD", 0.35, 0.18, Vector((+0.70, -1.16, 0.90)) + n_rmfd * 0.026, r_rmfd, u_rmfd, "tex_pat_scr", mats, col_pmfd)

    # Carved Recessed Vent Slot + 6 Curved Airfoil Intake Louver Gills on front-right edge!
    p_vent = Vector((+0.84, -0.915, 0.675)) + n_r * 0.054
    add_recessed_well("Console_Right_VentSlot", 0.19, 0.26, 0.15, 0.22, 0.028, p_vent, (0, -26, 0), "wall_dark", mats, col, bevel_w=0.005, seg=2)
    for vi in range(6):
        p_v = Vector((+0.84, -0.82 - vi * 0.038, 0.675)) + n_r * 0.058
        add_tapered_prism(f"Console_Right_Vent_{vi}", 0.15, 0.020, 0.138, 0.014, 0.026, p_v, "black_rubber", mats, col, rot_deg=(0, -26, 0), bevel_w=0.005, seg=2)


# =============================================================================
# 4. ALL ARTICULATED MECHANICAL PARTS + EXACT IK GRIP SOCKET EMPTIES
# =============================================================================
def build_animated_parts(mats):
    # A. SILKY 36x16 STEERING WHEEL + SCULPTED GRIP SWELLS + THUMB TRIGGERS + EXACT IK GRIP SOCKETS
    col_sw = get_col("ANIM_SteeringWheel")
    sw_piv = add_empty("SM_PatCockpit_SteeringWheel", (0.0, -0.51, 0.86), col_sw, rot_deg=(-66.0, 0.0, 0.0))
    add_cyl("SW_Column", 0.032, 0.040, 0.24, 22, (0.0, 0.0, -0.14), "wall_dark", mats, col_sw, parent=sw_piv)
    add_torus("SW_Rim", 0.168, 0.021, 36, 16, (0.0, 0.0, 0.0), "black_rubber", mats, col_sw, parent=sw_piv)
    add_cyl("SW_TopCenterStripe", 0.0225, 0.0225, 0.026, 16, (0.0, +0.168, 0.0), "crimson_paint", mats, col_sw, rot_deg=(0, 90, 0), parent=sw_piv)
    for sx in (-1.0, +1.0):
        add_cyl(f"SW_GripBolster_{sx:+.0f}", 0.0245, 0.0245, 0.068, 16, (sx * 0.166, 0.0, 0.0), "wall_mid", mats, col_sw, rot_deg=(90, 0, 0), parent=sw_piv)
        add_tapered_prism(f"SW_ThumbPod_{sx:+.0f}", 0.030, 0.030, 0.024, 0.024, 0.016, (sx * 0.136, 0.012, 0.014), "wall_dark", mats, col_sw, bevel_w=0.004, seg=2, parent=sw_piv)
        add_domed_lens(f"SW_ThumbBtn_{sx:+.0f}", 0.0085, 0.007, 14, 4, (sx * 0.136, 0.012, 0.020), "led_red" if sx > 0 else "led_cyan", mats, col_sw, parent=sw_piv)
    add_tapered_prism("SW_SpokeBar",  0.32, 0.044, 0.30, 0.032, 0.022, (0.0, -0.015, -0.008), "steel_clamp", mats, col_sw, bevel_w=0.006, seg=3, parent=sw_piv)
    add_tapered_prism("SW_SpokeDown", 0.052, 0.15, 0.040, 0.14, 0.022, (0.0, -0.095, -0.008), "steel_clamp", mats, col_sw, bevel_w=0.006, seg=3, parent=sw_piv)
    add_cyl("SW_HubCap", 0.058, 0.050, 0.034, 24, (0.0, 0.0, 0.008), "wall_dark", mats, col_sw, parent=sw_piv)
    add_torus("SW_HubRing", 0.052, 0.0045, 28, 10, (0.0, 0.0, 0.024), "chrome", mats, col_sw, parent=sw_piv)
    add_box("SW_HubGreenLED", (0.070, 0.018, 0.014), (0.0, 0.004, 0.026), "led_green", mats, col_sw, bevel_w=0.004, seg=2, parent=sw_piv)
    add_empty("Grip_Wheel_L", (+0.168, 0.018, 0.012), col_sw, parent=sw_piv)
    add_empty("Grip_Wheel_R", (-0.168, 0.018, 0.012), col_sw, parent=sw_piv)

    # B. ERGONOMIC ROUNDED CYLINDRICAL THROTTLE / GATTAI POWER LEVER (zero brick handle!)
    col_th = get_col("ANIM_ThrottleLever")
    th_piv = add_empty("SM_PatCockpit_ThrottleLever", (-0.45, -0.44, 0.69), col_th)
    add_tapered_prism("TH_Arm", 0.034, 0.052, 0.026, 0.038, 0.22, (0.0, 0.0, 0.10), "steel_clamp", mats, col_th, rot_deg=(10, 0, 0), bevel_w=0.007, seg=3, parent=th_piv)
    add_box("TH_ArmSlot", (0.036, 0.015, 0.105), (0.0, 0.0, 0.10), "wall_dark", mats, col_th, rot_deg=(10, 0, 0), bevel_w=0.004, seg=2, parent=th_piv)
    # Contoured cylindrical rubber T-grip + flared rounded chrome end-caps + ergonomic curved red trigger!
    add_cyl("TH_Handle",     0.025, 0.025, 0.114, 24, (0.0, -0.022, 0.21), "black_rubber", mats, col_th, rot_deg=(0, 90, 0), parent=th_piv)
    add_cyl("TH_ChromeCapL", 0.027, 0.022, 0.016, 22, (-0.062, -0.022, 0.21), "chrome", mats, col_th, rot_deg=(0, -90, 0), parent=th_piv)
    add_cyl("TH_ChromeCapR", 0.027, 0.022, 0.016, 22, (+0.062, -0.022, 0.21), "chrome", mats, col_th, rot_deg=(0, 90, 0), parent=th_piv)
    add_cyl("TH_RedTrigger", 0.011, 0.011, 0.064, 16, (0.0, -0.046, 0.212), "led_red", mats, col_th, rot_deg=(0, 90, 0), parent=th_piv)
    add_empty("Grip_Throttle_R", (0.0, -0.012, 0.222), col_th, parent=th_piv)

    # C. SLEEK TAPERED FIGHTER-JET SWITCH POD + 6 BACKLIT BUTTONS + HOLLOW ARCHED GUARD + DEDICATED [Z] STROBE SWITCH!
    col_mech = get_col("ANIM_MechanicalControls")
    col_con = get_col("03_Consoles")
    ang_pod = math.radians(18.0)
    n_pod = Vector((-math.sin(ang_pod), 0.0, math.cos(ang_pod))).normalized()
    m_pod = Euler((0.0, -ang_pod, 0.0), "XYZ").to_matrix()
    r_pod = m_pod @ Vector((-1.0, 0.0, 0.0))
    u_pod = m_pod @ Vector((0.0, -1.0, 0.0))

    add_tapered_prism("SwitchPod_Pedestal", 0.20, 0.33, 0.175, 0.30, 0.15, (+0.455, -0.49, 0.67), "wall_dark", mats, col_con, bevel_w=0.016, seg=3)
    add_tapered_prism("SwitchPod_Deck",     0.195, 0.32, 0.175, 0.30, 0.028, (+0.450, -0.49, 0.755), "wall_mid", mats, col_con, rot_deg=(0, -18, 0), bevel_w=0.010, seg=3)
    add_box("SwitchPod_RedTrim", (0.178, 0.014, 0.014), (+0.450, -0.642, 0.768), "crimson_paint", mats, col_con, rot_deg=(0, -18, 0), bevel_w=0.004, seg=2)
    btn_positions = [
        (0, (+0.415, -0.39, 0.745)),
        (1, (+0.415, -0.46, 0.745)),
        (2, (+0.485, -0.39, 0.768)),
        (3, (+0.415, -0.53, 0.745)),
        (4, (+0.485, -0.46, 0.768)),
        (5, (+0.485, -0.53, 0.768)),
    ]
    for bi, bpos in btn_positions:
        bp = Vector(bpos) + n_pod * 0.026
        # True carved recessed chrome collar well around every mechanical keycap!
        add_recessed_well(f"BtnBezel_{bi}", 0.056, 0.056, 0.044, 0.044, 0.018, bp + n_pod * 0.004, (0, -18, 0), "chrome", mats, col_con, bevel_w=0.003, seg=2)
        add_box(f"BtnPip_{bi}", (0.016, 0.006, 0.006), bp + u_pod * 0.032 + n_pod * 0.011, "led_green" if bi != 3 else "led_red", mats, col_con, rot_deg=(0, -18, 0), bevel_w=0.002, seg=2)
        btn_piv = add_empty(f"SM_PatCockpit_Btn_{bi}", bp + n_pod * 0.014, col_mech, rot_deg=(0, -18, 0))
        add_tapered_prism(f"BtnBody_{bi}", 0.043, 0.043, 0.038, 0.038, 0.026, (0.0, 0.0, 0.0), f"dyn_btn_{bi}", mats, col_mech, bevel_w=0.005, seg=3, parent=btn_piv)
        add_legend_quad(f"BtnLegend_{bi}", 0.034, 0.034, (0.0, 0.0, 0.0142), (-1, 0, 0), (0, -1, 0), bi, mats, col_mech, parent=btn_piv)
        if bi == 3:
            # Sculpted hollow fighter-jet acrylic missile-guard flip-cover (top lid + 2 side skirts + finger tab!)
            hinge_p = bp + Vector((0.0, -0.028, 0.022))
            cov_piv = add_empty("SM_PatCockpit_SafetyCover", hinge_p, col_mech, rot_deg=(0, -18, 0))
            add_cyl("SafetyCover_HingePin", 0.005, 0.005, 0.058, 12, (0.0, 0.0, 0.002), "chrome", mats, col_mech, rot_deg=(0, 90, 0), parent=cov_piv)
            add_tapered_prism("SafetyCover_Top", 0.056, 0.064, 0.046, 0.052, 0.008, (0.0, +0.028, 0.030), "safety_glass", mats, col_mech, bevel_w=0.003, seg=2, parent=cov_piv)
            for sx_c in (-0.026, +0.026):
                add_box(f"SafetyCover_Side_{sx_c:+.3f}", (0.005, 0.062, 0.030), (sx_c, +0.028, 0.016), "safety_glass", mats, col_mech, bevel_w=0.002, seg=2, parent=cov_piv)
            add_box("SafetyCover_Tab", (0.028, 0.010, 0.006), (0.0, +0.062, 0.028), "crimson_paint", mats, col_mech, bevel_w=0.002, seg=2, parent=cov_piv)
            add_empty("Grip_Switch_L", bp + n_pod * 0.035, col_mech)

    # C2. DEDICATED IN-COCKPIT POLICE STROBE LIGHTS SWITCH [Z] (Split Red/Blue Push-Switch + Rounded U-Guards + Domed Chrome Toggle!)
    st_bp = Vector((+0.422, -0.602, 0.748)) + n_pod * 0.026
    add_recessed_well("StrobeSwitch_Bezel", 0.068, 0.060, 0.054, 0.046, 0.020, st_bp + n_pod * 0.004, (0, -18, 0), "chrome", mats, col_con, bevel_w=0.003, seg=2)
    # Smooth rounded cylindrical chrome protective U-guard rails flanking Strobe Switch
    for gx in (-0.035, +0.035):
        add_cyl(f"StrobeGuardBar_{gx:+.3f}", 0.004, 0.004, 0.050, 10, st_bp + r_pod * gx + n_pod * 0.026, "chrome", mats, col_con, rot_deg=(90, 0, 0))
        for gy in (-0.023, +0.023):
            add_cyl(f"StrobeGuardPost_{gx:+.3f}_{gy:+.3f}", 0.004, 0.004, 0.022, 10, st_bp + r_pod * gx + u_pod * gy + n_pod * 0.015, "chrome", mats, col_con, rot_deg=(0, -18, 0))
    st_piv = add_empty("SM_PatCockpit_Btn_Strobe", st_bp + n_pod * 0.015, col_mech, rot_deg=(0, -18, 0))
    add_tapered_prism("StrobeBody_Red",  0.026, 0.044, 0.023, 0.039, 0.026, (+0.013, 0.0, 0.0), "dyn_btn_strobe",  mats, col_mech, bevel_w=0.004, seg=3, parent=st_piv)
    add_tapered_prism("StrobeBody_Blue", 0.026, 0.044, 0.023, 0.039, 0.026, (-0.013, 0.0, 0.0), "dyn_strobe_blue", mats, col_mech, bevel_w=0.004, seg=3, parent=st_piv)
    add_legend_quad("StrobeLegend_Cap", 0.046, 0.036, (0.0, 0.0, 0.0145), (-1, 0, 0), (0, -1, 0), 6, mats, col_mech, parent=st_piv)
    # Adjacent Articulated Chrome Master Toggle Lever with smooth domed red ball tip!
    tg_p = Vector((+0.492, -0.602, 0.770)) + n_pod * 0.030
    add_cyl("StrobeToggle_Nut", 0.014, 0.015, 0.012, 6, tg_p, "chrome", mats, col_con, rot_deg=(0, -18, 0), cap_bevel=False)
    tg_piv = add_empty("SM_PatCockpit_Toggle_Strobe", tg_p + n_pod * 0.008, col_mech, rot_deg=(0, -18, 0))
    add_cyl("StrobeToggle_Stalk", 0.0042, 0.0058, 0.038, 12, (0.0, 0.0, 0.019), "chrome", mats, col_mech, parent=tg_piv)
    add_domed_lens("StrobeToggle_Tip", 0.0095, 0.012, 16, 5, (0.0, 0.0, 0.036), "dyn_btn_strobe", mats, col_mech, parent=tg_piv)
    add_empty("Grip_Strobe_L", st_bp + n_pod * 0.036, col_mech)

    # D. 5 INDIVIDUAL DEKAMACHINE COLOR SYNC LEDs CROWNING PILOT DASH BROW (#01 Red -> #05 Pink)
    for idx in range(5):
        lx = -0.20 + idx * 0.10
        add_box(f"SM_PatCockpit_SyncLED_{idx+1}", (0.068, 0.018, 0.022), (lx, -0.648, 0.978), f"dyn_sync_{idx+1}", mats, col_mech, rot_deg=(-12, 0, 0), bevel_w=0.005, seg=2)

    # E. TWIN ARTICULATED CONTOURED FOOT PEDALS aligned directly under DekaRed's boots!
    for sx, nm in ((-0.15, "SM_PatCockpit_PedalAccel"), (+0.15, "SM_PatCockpit_PedalBrake")):
        ppiv = add_empty(nm, (sx, -0.55, 0.04), col_mech)
        add_tapered_prism(nm + "_Plate", 0.110, 0.020, 0.092, 0.018, 0.17, (0.0, -0.03, 0.08), "steel_clamp", mats, col_mech, rot_deg=(-32, 0, 0), bevel_w=0.005, seg=2, parent=ppiv)
        add_tapered_prism(nm + "_Pad",   0.088, 0.012, 0.076, 0.010, 0.13, (0.0, -0.02, 0.08), "black_rubber", mats, col_mech, rot_deg=(-32, 0, 0), bevel_w=0.003, seg=2, parent=ppiv)

    # F. SPINNING 3D PARABOLIC RADAR DISH + CURVED 2-ARCH DOME CAGE inside Concave Right Console Bowl!
    ang_s = math.radians(26.0)
    n_r = Vector((-math.sin(ang_s), 0.0, math.cos(ang_s))).normalized()
    p_dish = Vector((+0.73, -0.26, 0.62)) + n_r * 0.074
    dish_piv = add_empty("SM_PatCockpit_RadarDish", p_dish, col_mech, rot_deg=(0, -26, 0))
    add_concave_dish("RadarDish_Cup", 0.072, 0.024, 24, (0.0, 0.0, 0.024), "chrome", mats, col_mech, parent=dish_piv)
    add_cyl("RadarDish_BarA", 0.005, 0.005, 0.145, 10, (0.0, 0.0, 0.030), "steel_clamp", mats, col_mech, rot_deg=(0, 90, 0), parent=dish_piv)
    add_cyl("RadarDish_BarB", 0.005, 0.005, 0.145, 10, (0.0, 0.0, 0.030), "steel_clamp", mats, col_mech, rot_deg=(90, 0, 0), parent=dish_piv)
    add_domed_lens("RadarDish_Horn", 0.014, 0.018, 16, 5, (0.0, 0.0, 0.026), "led_green", mats, col_mech, parent=dish_piv)

    # G. TWIN LIVE 3D MECHANICAL ANALOG NEEDLES (Speedo & Justice Reactor Power!)
    m_dash = Euler((math.radians(-18), 0.0, 0.0), "XYZ").to_matrix()
    n_d = (m_dash @ Vector((-1.0, 0.0, 0.0))).cross(m_dash @ Vector((0.0, 0.0, 1.0))).normalized()
    for gx, nm in ((-0.215, "SM_PatCockpit_NeedleSpeed"), (+0.215, "SM_PatCockpit_NeedlePower")):
        npiv = add_empty(nm, Vector((gx, -0.628, 0.912)) + n_d * 0.017, col_mech, rot_deg=(-18, 0, 0))
        add_tapered_prism(nm + "_Bar", 0.007, 0.004, 0.0025, 0.003, 0.048, (0.0, 0.0, 0.020), "led_red", mats, col_mech, bevel_w=0.001, seg=1, parent=npiv)
        add_cyl(nm + "_Cap", 0.010, 0.009, 0.008, 16, (0.0, 0.0, 0.0), "chrome", mats, col_mech, rot_deg=(90, 0, 0), parent=npiv)

    # H. OVERHEAD AERODYNAMIC ROUNDED RED & BLUE S.P.D. POLICE STROBE LIGHTBARS
    add_tapered_prism("SM_PatCockpit_SirenRed",  0.39, 0.052, 0.35, 0.042, 0.044, (-0.42, -1.24, 1.84), "dyn_siren_red",  mats, col_mech, bevel_w=0.012, seg=3)
    add_tapered_prism("SM_PatCockpit_SirenBlue", 0.39, 0.052, 0.35, 0.042, 0.044, (+0.42, -1.24, 1.84), "dyn_siren_blue", mats, col_mech, bevel_w=0.012, seg=3)

    # I. ARTICULATED 2-DOF OVERHEAD S.P.D. G-FORCE PENDULUM TAG (swings physically on turns, braking, recoil & Boss hits!)
    # Mounted cleanly on upper right windshield brow (X=-0.28, Y=-1.18, Z=1.84 -> visible in 1P & Toei Front, zero crosshair overlap!)
    add_cyl("GForce_MountRing", 0.016, 0.014, 0.018, 14, (-0.28, -1.18, 1.855), "chrome", mats, col_con)
    gf_piv = add_empty("SM_PatCockpit_GForceTag", (-0.28, -1.18, 1.848), col_mech)
    add_cyl("GForce_Cord",      0.0028, 0.0028, 0.115, 8, (0.0, 0.0, -0.058), "chrome", mats, col_mech, cap_bevel=False, parent=gf_piv)
    add_tapered_prism("GForce_BadgeBody", 0.056, 0.010, 0.044, 0.008, 0.068, (0.0, 0.0, -0.145), "crimson_paint", mats, col_mech, bevel_w=0.003, seg=2, parent=gf_piv)
    add_tapered_prism("GForce_BadgeTrim", 0.062, 0.006, 0.048, 0.005, 0.074, (0.0, 0.0, -0.145), "gold_badge", mats, col_mech, bevel_w=0.002, seg=2, parent=gf_piv)
    add_domed_lens("GForce_BadgeStar", 0.013, 0.007, 12, 4, (0.0, +0.005, -0.145), "led_amber", mats, col_mech, rot_deg=(-90, 0, 0), parent=gf_piv)
    add_domed_lens("GForce_BadgeStarF", 0.013, 0.007, 12, 4, (0.0, -0.005, -0.145), "led_amber", mats, col_mech, rot_deg=(+90, 0, 0), parent=gf_piv)


# =============================================================================
# 5. CONSOLIDATE & EXPORT CLEAN LOW-DRAWCALL GLB
# =============================================================================
def _join_collection_meshes(col_names, out_name, apply_rot_scale=True):
    objs = []
    for cname in col_names:
        c = bpy.data.collections.get(cname)
        if c:
            objs.extend([o for o in c.objects if o.type == "MESH"])
    if not objs:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    res = bpy.context.view_layer.objects.active
    res.name = out_name
    if apply_rot_scale:
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return res


def consolidate_and_export_glb():
    _join_collection_meshes(("01_PodShell", "02_SeatHarness", "03_Consoles"), "SM_PatCockpit_Static", True)
    _join_collection_meshes(("SCR_Telemetry",), "SM_PatScreen_Telemetry", True)
    _join_collection_meshes(("SCR_RadarCRTs",), "SM_PatScreen_RadarCRTs", True)
    _join_collection_meshes(("ANIM_Beacons",), "SM_PatCockpit_RearBeacons", True)

    for piv_nm in (
        "SM_PatCockpit_SteeringWheel",
        "SM_PatCockpit_ThrottleLever",
        "SM_PatCockpit_SafetyCover",
        "SM_PatCockpit_HarnessRig",
        "SM_PatCockpit_Btn_0",
        "SM_PatCockpit_Btn_1",
        "SM_PatCockpit_Btn_2",
        "SM_PatCockpit_Btn_3",
        "SM_PatCockpit_Btn_4",
        "SM_PatCockpit_Btn_5",
        "SM_PatCockpit_Btn_Strobe",
        "SM_PatCockpit_Toggle_Strobe",
        "SM_PatCockpit_PedalAccel",
        "SM_PatCockpit_PedalBrake",
        "SM_PatCockpit_RadarDish",
        "SM_PatCockpit_NeedleSpeed",
        "SM_PatCockpit_NeedlePower",
        "SM_PatCockpit_GForceTag",
    ):
        piv = bpy.data.objects.get(piv_nm)
        if not piv:
            continue
        child_meshes = [c for c in piv.children if c.type == "MESH"]
        if len(child_meshes) > 1:
            bpy.ops.object.select_all(action="DESELECT")
            for cm in child_meshes:
                cm.select_set(True)
            bpy.context.view_layer.objects.active = child_meshes[0]
            bpy.ops.object.join()
            bpy.context.view_layer.objects.active.name = piv_nm + "_Mesh"

    # Strict unified-UV audit so duplicate UVMap.001 bugs can NEVER happen again!
    for o in bpy.data.objects:
        if o.type == "MESH" and len(o.data.uv_layers) > 1:
            raise RuntimeError(f"Duplicate UV layers on {o.name}: {[u.name for u in o.data.uv_layers]}")

    deps = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    total_meshes = 0
    mat_set = set()
    for o in bpy.data.objects:
        if o.type == "MESH":
            total_meshes += 1
            for m in o.data.materials:
                if m:
                    mat_set.add(m.name)
            me = o.evaluated_get(deps).to_mesh()
            me.calc_loop_triangles()
            total_tris += len(me.loop_triangles)
            o.evaluated_get(deps).to_mesh_clear()

    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)

    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_apply=False,
        export_yup=True,
    )
    kb = os.path.getsize(GLB_OUT) / 1024.0
    print(f"PATSTRIKER_COCKPIT_PASS6_OK: meshes={total_meshes} tris={total_tris} unique_mats={len(mat_set)} size={kb:.1f}KB path={GLB_OUT}")


def main():
    clear_scene()
    mats = build_materials()
    col_shell = get_col("01_PodShell")
    col_seat  = get_col("02_SeatHarness")
    col_cons  = get_col("03_Consoles")
    col_telem = get_col("SCR_Telemetry")
    col_rad   = get_col("SCR_RadarCRTs")
    col_5sq   = get_col("SCR_5Squad")
    col_pmfd  = get_col("SCR_PatMFD")

    build_pod_shell(mats, col_shell, col_telem)
    build_seat_and_harness(mats, col_seat)
    build_consoles_and_dash(mats, col_cons, col_telem, col_rad, col_5sq, col_pmfd)
    build_animated_parts(mats)
    consolidate_and_export_glb()


if __name__ == "__main__":
    main()
