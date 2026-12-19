#!/usr/bin/env python3
"""Build DekaBase HQ (Untransformed S.P.D. Earth Branch Headquarters, 68.0 m 1:1) — PASS 4 DEEP OPTIMIZATION (Part 1):
Calibrated mathematically to exact 10-band ground-truth proportions across ALL 4 DX Orthos + Toei Miniature (`q_tv_mini_01`,
`lfel_front_03/05`, `lfel_side_04/07`, `crwl_macro_00/06/11`, `crwl_008`, `crwl_head_03`, `uvfa_side_00..06`, `uvfa_rear_03`):
  - Grounded wide pyramidal lower stance (Z = 0.0..25.6m): stocky 2x5 wide ground blue lobby glass (Z=1.2..6.5m),
    bold flared sloped glass skirt (Z=6.5..11.8m), chunky black-framed 3-yellow-bar upper bay (Z=11.8..21.8m),
    prominent wrap-around upper mezzanine blue curtain wall with crisp vertical mullions (Z=21.4..25.6m).
  - Lower outer flanks (crwl_008 1:1): pure sapphire trapezoidal window w/ 7 straight physical vertical silver mullions,
    wide unobstructed 48-deg pale-grey diagonal S.P.D corridor, charcoal turbine shroud with fine silver architectural
    panel grid lines, 4 multi-stage chrome hydraulic brace pipes w/ collar rings, giant 8-spoke brushed-silver turbine
    drum (R=6.6m, X=±23.6m matching B7=47.2m exact!) w/ true smooth optical curved blood-ruby hemisphere + 3 glowing
    incandescent crimson bulbs, and faceted metallic-silver/concrete 3-bay armored tread fenders (X=±21.8m, B9=43.1m).
  - Under-chin cantilever belly (crwl_macro_11): flat dark mechanical belly plate w/ structural keel ribs & twin recessed bays.
  - Heavy multi-tiered brushed gunmetal-silver & black nose apron (Z=27.4..39.0m, Y_front=-23.0m, stepped rear undercut
    at Y=+14.8m below Z=34.0m matching SIDE B5=37.0m!), twin recessed bottom intake vents, dark glossy Toei clerestory
    belt (high contrast so silver S.P.D. Police Shield & sapphire atrium pop!).
  - TRUE PYRAMIDAL TAPERED SLOPED BLUE GLASS ATRIUM (Z=39.0..52.0m): tapers cleanly inward from ±15.8m at Z=39.0m to
    ±13.4m at Z=52.0m (matching FRONT B2=27.2m, BACK B2=28.1m, SIDE B3/B4=42.2m & Toei pyramidal silhouette!),
    slender 6-rung silver central escalator spine, and chunky inboard brow prow turrets (X=±7.4m, Y_front=-19.0m
    matching SIDE B2=39.1m!) w/ 3 warm-cream recessed slit lights & 3-slit vertical pillars.

Run headlessly:
    blender --background --python tools/build_dekabase_hq_part1_hull.py
"""

import importlib
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_mecha_lib as lib
importlib.reload(lib)

ROOT = "/home/buidi/Documents/dekabase_mecha"
TEX_DIR = os.path.join(ROOT, "assets", "textures", "hq")
REF_DIR = os.path.join(ROOT, "references", "hq")
BLEND_OUT = os.path.join(ROOT, "blender", "dekabase_hq.blend")


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"
    scene.render.fps = 30
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = -0.10


def make_textured_mat(
    name: str,
    albedo_path: str,
    orm_path: str = None,
    emit_path: str = None,
    bump_path: str = None,
    metallic: float = 0.0,
    roughness: float = 0.25,
    coat: float = 0.0,
    coat_rough: float = 0.05,
    emit_strength: float = 0.0,
    bump_strength: float = 0.25,
    use_alpha: bool = False,
):
    existing = bpy.data.materials.get(name)
    if existing:
        bpy.data.materials.remove(existing, do_unlink=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (620, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (260, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough

    tex_alb = nt.nodes.new("ShaderNodeTexImage")
    tex_alb.location = (-360, 220)
    img_a = bpy.data.images.load(albedo_path, check_existing=True)
    img_a.colorspace_settings.name = "sRGB"
    tex_alb.image = img_a
    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])
    if use_alpha:
        nt.links.new(tex_alb.outputs["Alpha"], bsdf.inputs["Alpha"])

    if orm_path and os.path.exists(orm_path):
        tex_orm = nt.nodes.new("ShaderNodeTexImage")
        tex_orm.location = (-360, -80)
        img_o = bpy.data.images.load(orm_path, check_existing=True)
        img_o.colorspace_settings.name = "Non-Color"
        tex_orm.image = img_o
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        sep.location = (-40, -80)
        nt.links.new(tex_orm.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    if emit_path and os.path.exists(emit_path):
        tex_em = nt.nodes.new("ShaderNodeTexImage")
        tex_em.location = (-360, -360)
        img_e = bpy.data.images.load(emit_path, check_existing=True)
        img_e.colorspace_settings.name = "sRGB"
        tex_em.image = img_e
        nt.links.new(tex_em.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength

    if bump_path and os.path.exists(bump_path):
        tex_b = nt.nodes.new("ShaderNodeTexImage")
        tex_b.location = (-360, -620)
        img_b = bpy.data.images.load(bump_path, check_existing=True)
        img_b.colorspace_settings.name = "Non-Color"
        tex_b.image = img_b
        bump = nt.nodes.new("ShaderNodeBump")
        bump.location = (-40, -560)
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.08
        nt.links.new(tex_b.outputs["Color"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def create_hq_materials():
    """Film-grade Toei Tokusatsu miniature PBR suite calibrated for Blender 4.2 AgX + Godot 4.8 glTF."""
    mats = lib.create_film_materials()

    # Matte architectural cool off-white concrete-Anubicium (exact Toei miniature finish!)
    mats["white"] = lib._make_pbr_mat(
        "Mat_Anubicium_White", (0.77, 0.80, 0.83),
        metallic=0.08, roughness=0.34, coat=0.18, coat_rough=0.18,
        ao_dark=0.38, noise_scale=0.32, rough_var=0.06, bump_strength=0.026,
    )
    mats["white_alt"] = lib._make_pbr_mat(
        "Mat_Anubicium_WhitePanel", (0.62, 0.66, 0.70),
        metallic=0.18, roughness=0.36, coat=0.14, coat_rough=0.20,
        ao_dark=0.40, noise_scale=0.42, rough_var=0.06, bump_strength=0.030,
    )
    # Brushed gunmetal-silver metallic nose apron & structural steel (q_tv_mini_01 / lfel_side_07!)
    mats["silver_arch"] = lib._make_pbr_mat(
        "Mat_HQ_SilverArch", (0.48, 0.52, 0.57),
        metallic=0.80, roughness=0.25, coat=0.22, coat_rough=0.14,
        ao_dark=0.38, noise_scale=0.45, rough_var=0.05, bump_strength=0.018,
    )
    # Dark tinted clerestory window glass (glossy dark obsidian-navy so front belt stays moody like q_tv_mini_01!)
    mats["clerestory_glass"] = lib._make_pbr_mat(
        "Mat_HQ_ClerestoryDark", (0.008, 0.025, 0.085),
        metallic=0.52, roughness=0.05, coat=1.0, coat_rough=0.02,
        emission_col=(0.08, 0.24, 0.52), emission_strength=0.04,
        ao_dark=0.20, rough_var=0.01, bump_strength=0.0,
    )
    # Deep jewel blood-ruby siren acrylic + crimson core + burgundy bowl (ZERO salmon-pink washout!)
    mats["siren"] = lib._make_pbr_mat(
        "Mat_Siren_Red", (0.24, 0.001, 0.001),
        metallic=0.04, roughness=0.02, coat=1.0, coat_rough=0.01,
        emission_col=(0.42, 0.001, 0.0005), emission_strength=0.07,
        transmission=0.58, ior=1.52, ao_dark=0.12, rough_var=0.002, bump_strength=0.002,
    )
    mats["siren_core"] = lib._make_pbr_mat(
        "Mat_Siren_Core", (0.88, 0.001, 0.0005),
        metallic=0.0, roughness=0.12, coat=0.0,
        emission_col=(0.95, 0.002, 0.0005), emission_strength=0.95,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    mats["ruby_bowl"] = lib._make_pbr_mat(
        "Mat_HQ_RubyBowl", (0.12, 0.001, 0.001),
        metallic=0.78, roughness=0.16, coat=0.65,
        ao_dark=0.20, rough_var=0.02, bump_strength=0.004,
    )
    # Warm-cream backlit architectural light slits (brow prow pods & dog snout triangular tooth band!)
    mats["brow_cream"] = lib._make_pbr_mat(
        "Mat_HQ_BrowCreamLight", (0.96, 0.90, 0.72),
        metallic=0.08, roughness=0.18, coat=0.45, coat_rough=0.08,
        emission_col=(1.0, 0.90, 0.60), emission_strength=0.68,
        ao_dark=0.12, rough_var=0.02, bump_strength=0.004,
    )
    # Rich saturated metallic amber-gold luminous bridge & snout tooth windows (wh_08 & tn_04 exact!)
    mats["gold_win"] = lib._make_pbr_mat(
        "Mat_HQ_GoldWindow", (0.94, 0.62, 0.04),
        metallic=0.40, roughness=0.14, coat=0.85, coat_rough=0.05,
        emission_col=(1.0, 0.72, 0.08), emission_strength=0.36,
        ao_dark=0.16, rough_var=0.02, bump_strength=0.005,
    )
    # Glossy crimson-red flush shoulder cowling warning panels (wh_08 & wh_13 exact!)
    mats["roof_red"] = lib._make_pbr_mat(
        "Mat_HQ_RoofRedPanel", (0.76, 0.035, 0.025),
        metallic=0.12, roughness=0.16, coat=0.82, coat_rough=0.05,
        emission_col=(0.95, 0.05, 0.03), emission_strength=0.06,
        ao_dark=0.22, rough_var=0.02, bump_strength=0.006,
    )
    mats["boom_spd"] = make_textured_mat(
        "Mat_HQ_BoomSPD",
        albedo_path=os.path.join(TEX_DIR, "tex_hq_boom_spd.png"),
        metallic=0.18, roughness=0.24, coat=0.35,
        use_alpha=True,
    )
    # Rich saturated Toei yellow-gold paw shutter bars (q_tv_mini_01 exact!)
    mats["paw_yellow"] = lib._make_pbr_mat(
        "Mat_HQ_PawYellowGold", (1.0, 0.56, 0.004),
        metallic=0.16, roughness=0.22, coat=0.52, coat_rough=0.08,
        emission_col=(1.0, 0.54, 0.002), emission_strength=0.08,
        ao_dark=0.24, noise_scale=0.5, rough_var=0.03, bump_strength=0.010,
    )
    # 2K Mirrored Royal-Sapphire Skyscraper Curtain-Wall Glass (Day reflections + Night lit office panes!)
    mats["curtain_glass"] = make_textured_mat(
        "Mat_HQ_CurtainGlass",
        albedo_path=os.path.join(TEX_DIR, "tex_hq_curtain_glass_albedo.png"),
        orm_path=os.path.join(TEX_DIR, "tex_hq_curtain_glass_orm.png"),
        emit_path=os.path.join(TEX_DIR, "tex_hq_curtain_glass_emit.png"),
        metallic=0.68, roughness=0.05, coat=1.0, coat_rough=0.02,
        emit_strength=0.10,
    )
    mats["spd_shield"] = make_textured_mat(
        "Mat_HQ_SPD_Shield",
        albedo_path=os.path.join(TEX_DIR, "tex_hq_spd_shield_albedo.png"),
        orm_path=os.path.join(TEX_DIR, "tex_hq_spd_shield_orm.png"),
        metallic=0.88, roughness=0.18, coat=0.45, coat_rough=0.06,
        use_alpha=True,
    )
    mats["spd_wing"] = make_textured_mat(
        "Mat_HQ_SPD_WingSign",
        albedo_path=os.path.join(TEX_DIR, "tex_hq_spd_wing_decal.png"),
        metallic=0.14, roughness=0.18, coat=0.55, coat_rough=0.08,
    )
    mats["spd_stencil"] = make_textured_mat(
        "Mat_HQ_SPD_FlankStencil",
        albedo_path=os.path.join(TEX_DIR, "tex_hq_spd_flank_stripe.png"),
        metallic=0.22, roughness=0.24, coat=0.28,
        use_alpha=True,
    )
    mats["rear_sole"] = make_textured_mat(
        "Mat_HQ_RearSolePanel",
        albedo_path=os.path.join(TEX_DIR, "tex_hq_rear_sole_albedo.png"),
        bump_path=os.path.join(TEX_DIR, "tex_hq_rear_sole_bump.png"),
        metallic=0.14, roughness=0.30, coat=0.20, bump_strength=0.38,
    )
    mats["plaza_concrete"] = lib._make_pbr_mat(
        "Mat_Plaza_Concrete", (0.28, 0.31, 0.35),
        metallic=0.02, roughness=0.82, ao_dark=0.42, noise_scale=0.14, rough_var=0.10, bump_strength=0.06,
    )
    # Film-authentic warm amber runway threshold studs (`lfel_side_06.jpg`, `lfel_009.jpg`) & deep pitch-black cavern void
    mats["amber_runway"] = lib._make_pbr_mat(
        "Mat_HQ_AmberRunway", (1.0, 0.42, 0.04),
        metallic=0.04, roughness=0.10, coat=0.7,
        emission_col=(1.0, 0.44, 0.04), emission_strength=7.80,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    mats["cavern_void"] = lib._make_pbr_mat(
        "Mat_HQ_CavernVoid", (0.010, 0.012, 0.018),
        metallic=0.0, roughness=0.95, coat=0.0,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    mats["tunnel_fluor"] = lib._make_pbr_mat(
        "Mat_HQ_TunnelFluor", (0.94, 0.97, 1.0),
        metallic=0.0, roughness=0.12, coat=0.3,
        emission_col=(0.94, 0.97, 1.0), emission_strength=2.10,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )

    for m in mats.values():
        m.use_fake_user = True
    return mats


def add_uv_panel(name, w, h, loc, rot_deg, mat, col, uv_scale=(1.0, 1.0), thickness=0.0):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    hw, hh = w * 0.5, h * 0.5
    us, vs = uv_scale
    if thickness > 0.001:
        ht = thickness * 0.5
        f0 = bm.verts.new((-hw, -ht, -hh))
        f1 = bm.verts.new((+hw, -ht, -hh))
        f2 = bm.verts.new((+hw, -ht, +hh))
        f3 = bm.verts.new((-hw, -ht, +hh))
        b0 = bm.verts.new((-hw, +ht, -hh))
        b1 = bm.verts.new((+hw, +ht, -hh))
        b2 = bm.verts.new((+hw, +ht, +hh))
        b3 = bm.verts.new((-hw, +ht, +hh))
        ff = bm.faces.new((f0, f1, f2, f3))
        bf = bm.faces.new((b1, b0, b3, b2))
        s0 = bm.faces.new((b0, f0, f3, b3))
        s1 = bm.faces.new((f1, b1, b2, f2))
        s2 = bm.faces.new((f3, f2, b2, b3))
        s3 = bm.faces.new((b0, b1, f1, f0))
        for loop, uv in zip(ff.loops, [(0, 0), (us, 0), (us, vs), (0, vs)]):
            loop[uv_layer].uv = uv
        for loop, uv in zip(bf.loops, [(0, 0), (us, 0), (us, vs), (0, vs)]):
            loop[uv_layer].uv = uv
        for sf in (s0, s1, s2, s3):
            for loop in sf.loops:
                loop[uv_layer].uv = (0.02, 0.02)
    else:
        v0 = bm.verts.new((-hw, 0.0, -hh))
        v1 = bm.verts.new((+hw, 0.0, -hh))
        v2 = bm.verts.new((+hw, 0.0, +hh))
        v3 = bm.verts.new((-hw, 0.0, +hh))
        f = bm.faces.new((v0, v1, v2, v3))
        for loop, uv in zip(f.loops, [(0, 0), (us, 0), (us, vs), (0, vs)]):
            loop[uv_layer].uv = uv
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    lib.link_to_col(obj, col)
    return obj


def add_quad_prism_uv(name, pts_3d_front, depth_vec, mat, col, uv_coords=None):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    dv = Vector(depth_vec)
    fv = [bm.verts.new(Vector(p)) for p in pts_3d_front]
    ff = bm.faces.new(fv)
    uvs = uv_coords if uv_coords else [(0, 0), (1, 0), (1, 1), (0, 1)]
    for loop, uv in zip(ff.loops, uvs):
        loop[uv_layer].uv = uv
    if dv.length >= 1e-5:
        bv = [bm.verts.new(Vector(p) + dv) for p in pts_3d_front]
        bf = bm.faces.new(list(reversed(bv)))
        n = len(fv)
        sides = [bm.faces.new((fv[i], fv[(i + 1) % n], bv[(i + 1) % n], bv[i])) for i in range(n)]
        for loop, uv in zip(bf.loops, reversed(uvs)):
            loop[uv_layer].uv = uv
        for sf in sides:
            for loop in sf.loops:
                loop[uv_layer].uv = (0.02, 0.02)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    lib.link_to_col(obj, col)
    return obj


def add_beam_between(name, p0, p1, w_x, w_y, mat, col):
    v0, v1 = Vector(p0), Vector(p1)
    dv = v1 - v0
    if dv.length < 0.04:
        return None
    rot = dv.normalized().to_track_quat("Z", "Y").to_euler()
    return lib.add_box(name, (w_x, w_y, dv.length), tuple((v0 + v1) * 0.5), mat, col,
                       rot_deg=tuple(math.degrees(a) for a in rot), bevel_w=min(0.06, w_x * 0.2), bevel_seg=1)


def load_reference_planes(col_ref):
    specs = [
        ("REF_DX_Front",   os.path.join(REF_DIR, "mattes", "dx_front.png"),  (0.0,  34.0, 34.0), (90.0, 0.0,   0.0), 76.0),
        ("REF_DX_SideR",   os.path.join(REF_DIR, "mattes", "dx_side_r.png"), (-38.0, 0.0, 34.0), (90.0, 0.0,  90.0), 76.0),
        ("REF_DX_Back",    os.path.join(REF_DIR, "mattes", "dx_back.png"),   (0.0, -38.0, 34.0), (90.0, 0.0, 180.0), 76.0),
        ("REF_TV_Mini34",  os.path.join(REF_DIR, "tv_web", "q_tv_mini_01.jpg"), (46.0, 20.0, 34.0), (90.0, 0.0, -34.0), 72.0),
    ]
    for name, path, loc, rot_deg, sz in specs:
        if not os.path.exists(path):
            continue
        emp = bpy.data.objects.new(name, None)
        emp.empty_display_type = "IMAGE"
        emp.empty_display_size = sz
        emp.location = loc
        emp.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        emp.use_empty_image_alpha = True
        emp.color = (1.0, 1.0, 1.0, 0.45)
        emp.hide_render = True
        emp.data = bpy.data.images.load(path, check_existing=True)
        lib.link_to_col(emp, col_ref)


# =============================================================================
# PART 1A: STOCKY GROUNDED LOWER PAWS, 3 YELLOW BARS, MEZZANINE & 8-SPOKE TURBINES
# Calibrated to B6=34.3m, B7=47.2m, B8=47.7m, B9=43.1m, Side B7..B9=35.3..36.9m!
# =============================================================================
def add_hollow_loft(name, outer_rings, inner_rings, loc, mat, col, bevel_w=0.14, bevel_seg=1, open_inner_front=False):
    """Build a 100% manifold pure-quad hollow shell between matched-order outer & inner polygons
    so exterior silhouettes, overhangs, and bevels remain 100% Pass-7 identical while keeping the
    interior building shaft (Z=0..52m) completely open for walkable floors, stairwell, & elevator!
    """
    bm = bmesh.new()
    o_verts = [[bm.verts.new((x, y, z)) for (x, y) in pts] for (z, pts) in outer_rings]
    i_verts = [[bm.verts.new((x, y, z)) for (x, y) in pts] for (z, pts) in inner_rings]
    n = len(o_verts[0])
    for ri in range(len(o_verts) - 1):
        o0, o1 = o_verts[ri], o_verts[ri + 1]
        i0, i1 = i_verts[ri], i_verts[ri + 1]
        for k in range(n):
            kn = (k + 1) % n
            bm.faces.new((o0[k], o0[kn], o1[kn], o1[k]))
            if not (open_inner_front and k in (0, 1, n - 1)):
                bm.faces.new((i1[k], i1[kn], i0[kn], i0[k]))
    # Top & bottom annular rings (pure quads, zero n-gons!)
    ob, ib = o_verts[0], i_verts[0]
    ot, it = o_verts[-1], i_verts[-1]
    for k in range(n):
        kn = (k + 1) % n
        bm.faces.new((ib[k], ib[kn], ob[kn], ob[k]))
        bm.faces.new((ot[k], ot[kn], it[kn], it[k]))
    if not open_inner_front:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return lib._finish_mesh_obj(name, bm, loc, (0.0, 0.0, 0.0), mat, col, bevel_w=bevel_w, bevel_seg=bevel_seg)


def add_hollow_ring_extrude(name, outer_xy, inner_xy, height, loc, mat, col, bevel_w=0.14, bevel_seg=1):
    hz = height * 0.5
    return add_hollow_loft(name, [(-hz, outer_xy), (+hz, outer_xy)], [(-hz, inner_xy), (+hz, inner_xy)], loc, mat, col, bevel_w=bevel_w, bevel_seg=bevel_seg)


def build_lower_paws_and_treads(mats, col, col_slide_l=None, col_slide_r=None, col_cavern=None):
    # Hollow Central Launch Bay Canyon back wall (Y=-11.0m) with wide 3.00m x 2.95m open Personnel Airlock Portal!
    lib.add_box("HQ_CenterCanyon_CoreWall_L", (3.1, 0.60, 25.4), (+3.05, -10.90, 12.70), mats["dark"], col, bevel_w=0.06, bevel_seg=1)
    lib.add_box("HQ_CenterCanyon_CoreWall_R", (3.1, 0.60, 25.4), (-3.05, -10.90, 12.70), mats["dark"], col, bevel_w=0.06, bevel_seg=1)
    lib.add_box("HQ_CenterCanyon_CoreHeader", (3.2, 0.60, 22.45), (0.0, -10.90, 14.175), mats["dark"], col, bevel_w=0.06, bevel_seg=1)
    lib.add_box("HQ_CenterCanyon_CoreTopCap", (9.2, 22.8, 1.00), (0.0, +0.40, 24.90), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
    for zi, bz in enumerate((3.35, 7.20, 11.60, 16.00, 20.40)):
        lib.add_box(f"HQ_CenterCanyon_Beam_{zi}", (5.2, 0.65, 0.68), (0.0, -11.2, bz), mats["black"], col, bevel_w=0.05, bevel_seg=1)
    # Start central canyon structural shaft cleanly above personnel door header (Z=3.45..21.90m)!
    lib.add_box("HQ_CenterCanyon_Shaft", (2.6, 1.1, 18.45), (0.0, -11.5, 12.675), mats["silver_arch"], col, bevel_w=0.08, bevel_seg=1)
    # Recessed ceiling garage light bars inside dark launch tunnel (lfel_011!)
    for li in range(3):
        lib.add_box(f"HQ_CenterCanyon_Lamp_{li}", (2.4, 0.55, 0.22), (0.0, -13.5 - li * 2.2, 10.6), mats["brow_cream"], col, bevel_w=0.02, bevel_seg=1)

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        col_slide = (col_slide_l if tag == "L" else col_slide_r) or col
        col_cav = col_cavern or col

        # 1. STOCKY WIDE LOWER PAW SHELL — 100% Pass 7 exterior silhouette when closed, split cleanly along canonical
        #    40-deg rear front-paw slope (`lfel_side_04..06.jpg`) so the entire lower flank + diagonal S.P.D + red turbine
        #    slides rearward +18.5m to reveal DekaBase HQ's integrated 11.7m x 12.2m Launch Cavern!
        paw_front_outer_yz = [
            (-22.2,  0.0),   # Bold forward ground plinth (matches B9 Side = 35.4m!)
            (-14.4,  0.0),   # Front slanted cavern threshold sill (lfel_side_06!)
            (-10.8, 16.5),   # Tall slanted ~77-deg cavern arch brow reaching right under wing pod (lfel_side_06!)
            (-11.0, 25.4),   # Meets upper lintel cleanly
            (-15.2, 25.4),   # Mezzanine upper face
            (-15.2, 22.4),   # Paw shelf step
            (-17.8, 22.4),   # Upper paw cornice
            (-17.8, 11.8),   # Base of upper yellow-bar bay
            (-22.2,  6.5),   # Bold 41-deg flared sloped skirt!
        ]
        lib.add_extruded_poly(
            f"HQ_Paw_OuterFront_{tag}", paw_front_outer_yz, 2.10,
            (sx * 16.45, 0.0, 0.0), mats["white"], col,
            plane="YZ", bevel_w=0.18, bevel_seg=2,
        )
        # Canonical lower front-paw vertical sapphire window plinth (`lfel_side_06.jpg`, `lfel_011.jpg`!)
        lib.add_box(f"HQ_Paw_LowGlassFrame_{tag}", (0.28, 6.2, 4.4), (sx * 17.52, -18.2, 3.1), mats["black"], col, bevel_w=0.05, bevel_seg=1)
        lib.add_box(f"HQ_Paw_LowGlassPane_{tag}",  (0.16, 5.6, 3.7), (sx * 17.60, -18.2, 3.1), mats["glass"], col, bevel_w=0.02, bevel_seg=1)
        for pmi in range(4):
            pmy = -20.2 + pmi * 1.32
            lib.add_box(f"HQ_Paw_LowGlassMul_{tag}_{pmi}", (0.22, 0.14, 3.85), (sx * 17.64, pmy, 3.1), mats["silver_arch"], col, bevel_w=0.01, bevel_seg=1)
        # Fixed upper lintel band above sliding flank (Z = 20.55..25.4m, Y = -11.2..+13.2m)
        lib.add_box(
            f"HQ_Paw_OuterTopLintel_{tag}", (2.10, 24.4, 4.85),
            (sx * 16.45, +1.0, 22.975), mats["white"], col,
            bevel_w=0.14, bevel_seg=1,
        )
        # Sliding lower outer flank wall (seals flush with HQ_Paw_OuterFront at slide=0; glides rearward +18.5m to open bay!)
        flank_slide_yz = [
            (-14.35,  0.0),
            (+13.20,  0.0),
            (+13.20, 20.55),
            (-13.85, 20.55),
            (-13.85, 13.50),
            (-11.40, 13.50),
        ]
        lib.add_extruded_poly(
            f"HQ_Flank_SlideWall_{tag}", flank_slide_yz, 2.04,
            (sx * 16.48, 0.0, 0.0), mats["white"], col_slide,
            plane="YZ", bevel_w=0.14, bevel_seg=2,
        )
        # Mechanical Sliding Door Hardware on Moving Flank (`lfel_side_04..08`: 40-deg armored jamb, 4 chrome lock pins, inner waffle ribs, top/bottom roller bogies!)
        lib.add_box(f"HQ_Flank_InnerWaffleBack_{tag}", (0.28, 22.0, 15.6), (sx * 15.42, +0.2, 8.25), mats["dark"], col_slide, bevel_w=0.04, bevel_seg=1)
        for fwri, fwry in enumerate((-9.5, -5.0, -0.5, +4.0, +8.5)):
            lib.add_box(f"HQ_Flank_InnerRibV_{tag}_{fwri}", (0.24, 0.45, 15.2), (sx * 15.26, fwry, 8.25), mats["silver_arch"], col_slide, bevel_w=0.03, bevel_seg=1)
        for fwrz in (3.2, 8.2, 13.2):
            lib.add_box(f"HQ_Flank_InnerRibH_{tag}_{int(fwrz)}", (0.24, 21.6, 0.42), (sx * 15.26, +0.2, fwrz), mats["silver_arch"], col_slide, bevel_w=0.03, bevel_seg=1)
        # 40-deg Slanted Armored Leading Jamb & 4 Chrome Hydraulic Locking Bolt Pins along the breakaway seam!
        p_j0 = Vector((sx * 16.45, -14.20, 0.4))
        p_j1 = Vector((sx * 16.45, -11.40, 13.4))
        dj = p_j1 - p_j0
        ang_j = math.degrees(math.atan2(dj.y, dj.z))
        lib.add_box(f"HQ_Flank_LeadJamb_{tag}", (1.92, 0.36, dj.length - 0.2), tuple((p_j0 + p_j1) * 0.5), mats["dark"], col_slide, rot_deg=(-ang_j, 0.0, 0.0), bevel_w=0.04, bevel_seg=1)
        for lpi in range(4):
            f_lp = 0.16 + lpi * 0.22
            lp_pos = p_j0.lerp(p_j1, f_lp) + Vector((0.0, -0.22, 0.0))
            lib.add_cyl(f"HQ_Flank_LockPin_{tag}_{lpi}", 0.22, 0.56, tuple(lp_pos), mats["chrome"], col_slide, rot_deg=(90.0, 0.0, 0.0), verts=14, bevel_w=0.03)
        # Top & Bottom Articulated Wheeled Roller Bogie Carriages recessed strictly at floor trench (`Z=0.22`) & top lintel (`Z=16.38`)!
        for bgy in (-11.6, -3.5, +5.5):
            for bgz in (0.22, 16.38):
                lib.add_box(f"HQ_Flank_Bogie_{tag}_{int(bgy)}_{int(bgz*10)}", (0.48, 1.40, 0.34), (sx * 15.56, bgy, bgz), mats["dark"], col_slide, bevel_w=0.03, bevel_seg=1)
                lib.add_cyl(f"HQ_Flank_BogieWheel_{tag}_{int(bgy)}_{int(bgz*10)}", 0.18, 0.54, (sx * 15.56, bgy, bgz), mats["chrome"], col_slide, rot_deg=(0.0, 90.0, 0.0), verts=12)

        # DEEP 5.4M-WIDE SHADOWED RIBBED LAUNCH CAVERN (`lfel_side_05..06`, `lfel_010` 1:1 — 100% CLEAR OPEN PORTAL!)
        lib.add_box(f"HQ_Cavern_BackWall_{tag}",   (0.32, 25.4, 17.2), (sx * 12.10, -0.5,  8.50), mats["cavern_void"], col_cav, bevel_w=0.02, bevel_seg=1)
        lib.add_box(f"HQ_Cavern_FrontWall_{tag}",  (5.40, 0.36, 17.0), (sx * 14.80, -13.1, 8.50), mats["dark"],        col_cav, bevel_w=0.04, bevel_seg=1)
        lib.add_box(f"HQ_Cavern_RearWall_{tag}",   (5.40, 0.36, 17.0), (sx * 14.80, +12.0, 8.50), mats["dark"],        col_cav, bevel_w=0.04, bevel_seg=1)
        lib.add_box(f"HQ_Cavern_UpperWall_{tag}",  (0.42, 25.4,  4.4), (sx * 15.20, -0.4, 18.55), mats["cavern_void"], col_cav, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"HQ_Cavern_UpperFascia_{tag}",(2.05, 25.0,  4.0), (sx * 16.35, -0.4, 18.60), mats["black"],       col_cav, bevel_w=0.06, bevel_seg=1)
        lib.add_box(f"HQ_Cavern_Ceiling_{tag}",    (5.50, 25.4,  0.65),(sx * 14.85, -0.5, 16.65), mats["black"],       col_cav, bevel_w=0.05, bevel_seg=1)
        lib.add_box(f"HQ_Cavern_FloorDeck_{tag}",  (5.60, 25.4,  0.18),(sx * 14.90, -0.5,  0.09), mats["dark"],        col_cav, bevel_w=0.02, bevel_seg=1)
        # 5 Deep Receding Structural Portal Arch Ribs curving 5m inside the shadowed cavern (`lfel_side_06`)
        for rbi, rby in enumerate((-11.8, -8.2, -4.6, -1.0, +2.6)):
            lib.add_box(f"HQ_Cavern_CeilRib_{tag}_{rbi}", (5.10, 0.52, 0.62), (sx * 14.80, rby, 16.05), mats["dark"], col_cav, bevel_w=0.04, bevel_seg=1)
            lib.add_box(f"HQ_Cavern_BackRib_{tag}_{rbi}", (0.55, 0.56, 16.0), (sx * 12.45, rby,  8.10), mats["dark"], col_cav, bevel_w=0.04, bevel_seg=1)
        # Twin Heavy Double-Rail Chrome I-Tracks + 18-Tooth Steel Drive Gear Rack RECESSED FLUSH in floor sill trench (`Z=0.14`) & under top lintel (`Z=16.48`) — 0 bars crossing portal!
        for rz in (0.14, 16.48):
            lib.add_box(f"HQ_Cavern_TrackHousing_{tag}_{int(rz*10)}", (0.50, 25.2, 0.24), (sx * 15.85, -0.5, rz), mats["dark"],   col_cav, bevel_w=0.02, bevel_seg=1)
            lib.add_box(f"HQ_Cavern_SlideRailA_{tag}_{int(rz*10)}",   (0.20, 25.0, 0.08), (sx * 15.65, -0.5, rz + 0.07), mats["chrome"], col_cav, bevel_w=0.01, bevel_seg=1)
            lib.add_box(f"HQ_Cavern_SlideRailB_{tag}_{int(rz*10)}",   (0.20, 25.0, 0.08), (sx * 15.65, -0.5, rz - 0.07), mats["chrome"], col_cav, bevel_w=0.01, bevel_seg=1)
            for gti in range(18):
                gty = -12.0 + gti * 1.32
                lib.add_box(f"HQ_Cavern_GearTooth_{tag}_{int(rz*10)}_{gti}", (0.24, 0.50, 0.10), (sx * 15.96, gty, rz), mats["silver_arch"], col_cav, bevel_w=0.01, bevel_seg=1)
        # Dual Rear Hydraulic Slide Actuator Cylinders tucked strictly INSIDE the rear slide pocket (`Y = +3.2..+11.6`, 100% clear of open portal!)
        for hcz in (2.2, 14.8):
            lib.add_cyl(f"HQ_Cavern_HydrBarrel_{tag}_{int(hcz)}", 0.34, 6.2, (sx * 14.65, +8.4, hcz), mats["dark"],   col_cav, rot_deg=(90.0, 0.0, 0.0), verts=14, bevel_w=0.04)
            lib.add_cyl(f"HQ_Cavern_HydrRod_{tag}_{int(hcz)}",    0.18, 4.2, (sx * 14.65, +4.4, hcz), mats["chrome"], col_cav, rot_deg=(90.0, 0.0, 0.0), verts=12)
        # 8 SLEEK RECESSED WARM-ORANGE AMBER RUNWAY THRESHOLD STUDS + BEVELED SILL RAMP (`lfel_side_06.jpg`, `lfel_009.jpg` 1:1!)
        lib.add_box(f"HQ_Cavern_SillCurb_{tag}", (0.82, 13.8, 0.22), (sx * 17.18, -7.2, 0.11), mats["black"], col_cav, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"HQ_Cavern_SillLip_{tag}",  (0.50, 13.6, 0.10), (sx * 17.64, -7.2, 0.12), mats["silver_arch"], col_cav, rot_deg=(0.0, sx * 10.0, 0.0), bevel_w=0.02, bevel_seg=1)
        for ai in range(8):
            ay = -13.1 + ai * 1.64
            lib.add_box(f"HQ_Cavern_AmberHousing_{tag}_{ai}", (0.34, 0.72, 0.12), (sx * 17.30, ay, 0.24), mats["dark"],         col_cav, bevel_w=0.02, bevel_seg=1)
            lib.add_box(f"HQ_Cavern_AmberSill_{tag}_{ai}",    (0.26, 0.56, 0.16), (sx * 17.36, ay, 0.30), mats["amber_runway"], col_cav, bevel_w=0.03, bevel_seg=1)
        for bi, by in enumerate((-10.4, -4.4)):
            lib.add_cyl(f"HQ_Cavern_RedBeacon_{tag}_{bi}", 0.36, 0.44, (sx * 16.45, by, 15.95), mats["siren_core"], col_cav, verts=14, bevel_w=0.05)

        # Rear closing slab behind expanded interior core (Y in [+12.0 .. +13.2], X in [2.5 .. 15.5])
        lib.add_box(f"HQ_Paw_RearShell_{tag}", (13.0, 1.2, 25.4), (sx * 9.0, +12.6, 12.7), mats["white"], col, bevel_w=0.14, bevel_seg=1)

        # Front paw section (Y in [-22.2 .. -10.8], X in [2.5 .. 15.5]):
        front_paw_yz = [
            (-22.2,  0.0), (-10.8,  0.0), (-10.8, 25.4),
            (-15.2, 25.4), (-15.2, 22.4), (-17.8, 22.4),
            (-17.8, 11.8), (-22.2,  6.5),
        ]
        if tag == "R":
            lib.add_extruded_poly(
                "HQ_Paw_MainShell_R", front_paw_yz, 13.0,
                (-9.00, 0.0, 0.0), mats["white"], col,
                plane="YZ", bevel_w=0.20, bevel_seg=2,
            )
        else:
            # Left Paw splits parametrically around the GRAND Double-Bay Front Entry Vestibule (X in [5.34..9.92], Z in [0..6.0])!
            lib.add_extruded_poly(
                "HQ_Paw_MainShell_L_In", front_paw_yz, 2.84,
                (+3.92, 0.0, 0.0), mats["white"], col,
                plane="YZ", bevel_w=0.16, bevel_seg=2,
            )
            lib.add_extruded_poly(
                "HQ_Paw_MainShell_L_Out", front_paw_yz, 5.58,
                (+12.71, 0.0, 0.0), mats["white"], col,
                plane="YZ", bevel_w=0.16, bevel_seg=2,
            )
            # Upper bridge section directly above the 6.0m-tall double-bay front glass entrance vestibule!
            front_paw_up_yz = [
                (-22.2,  6.0), (-10.8,  6.0), (-10.8, 25.4),
                (-15.2, 25.4), (-15.2, 22.4), (-17.8, 22.4),
                (-17.8, 11.8), (-22.2,  6.5),
            ]
            lib.add_extruded_poly(
                "HQ_Paw_MainShell_L_OverDoor", front_paw_up_yz, 4.62,
                (+7.63, 0.0, 0.0), mats["white"], col,
                plane="YZ", bevel_w=0.12, bevel_seg=1,
            )

        # Ground concrete foundation plinth (Z = 0.0..1.20m) — open across Left double-bay doorway X in [5.34..9.92]!
        if tag == "R":
            lib.add_box(f"HQ_Paw_GroundPlinth_{tag}", (15.2, 0.55, 1.20), (sx * 10.0, -22.12, 0.60), mats["white_alt"], col, bevel_w=0.08, bevel_seg=1)
        else:
            lib.add_box("HQ_Paw_GroundPlinth_L_In",  (2.94, 0.55, 1.20), (+3.87, -22.12, 0.60), mats["white_alt"], col, bevel_w=0.08, bevel_seg=1)
            lib.add_box("HQ_Paw_GroundPlinth_L_Out", (7.68, 0.55, 1.20), (+13.76, -22.12, 0.60), mats["white_alt"], col, bevel_w=0.08, bevel_seg=1)

        # 2. WIDE STOCKY 2x5 GROUND-FLOOR BLUE LOBBY GLASS (Z = 1.2..6.3m, q_tv_mini_01 & lfel_011 exact!)
        if tag == "R":
            lib.add_box(f"HQ_Paw_GroundBezel_{tag}", (13.0, 0.45, 5.2), (sx * 10.0, -22.14, 3.80), mats["black"], col, bevel_w=0.06, bevel_seg=1)
            add_uv_panel(
                f"HQ_Paw_GroundGlass_{tag}", 12.2, 4.55,
                (sx * 10.0, -22.38, 3.80), (0.0, 0.0, 0.0),
                mats["curtain_glass"], col, uv_scale=(0.86, 0.24), thickness=0.14,
            )
            lib.add_box(f"HQ_Paw_GroundTransom_{tag}", (12.4, 0.24, 0.26), (sx * 10.0, -22.46, 3.80), mats["white"], col, bevel_w=0.03, bevel_seg=1)
        else:
            # Split bezel & storefront glass cleanly around Grand Front Personnel Entry (X in [5.34..9.92], Z in [0.0..3.68])!
            lib.add_box("HQ_Paw_GroundBezel_L_In",  (1.84, 0.45, 5.20), (+4.42, -22.14, 3.80), mats["black"], col, bevel_w=0.06, bevel_seg=1)
            lib.add_box("HQ_Paw_GroundBezel_L_Out", (6.58, 0.45, 5.20), (+13.21, -22.14, 3.80), mats["black"], col, bevel_w=0.06, bevel_seg=1)
            lib.add_box("HQ_Paw_GroundBezel_L_Top", (4.68, 0.45, 2.72), (+7.63, -22.14, 5.04), mats["black"], col, bevel_w=0.06, bevel_seg=1)
            add_uv_panel("HQ_Paw_GroundGlass_L_In",  1.42, 4.55, (+4.61, -22.38, 3.80), (0.0, 0.0, 0.0), mats["curtain_glass"], col, uv_scale=(0.12, 0.24), thickness=0.08)
            add_uv_panel("HQ_Paw_GroundGlass_L_Out", 6.18, 4.55, (+13.01, -22.38, 3.80), (0.0, 0.0, 0.0), mats["curtain_glass"], col, uv_scale=(0.44, 0.24), thickness=0.08)
            add_uv_panel("HQ_Paw_GroundGlass_L_Top", 4.54, 2.28, (+7.63, -22.38, 4.94), (0.0, 0.0, 0.0), mats["curtain_glass"], col, uv_scale=(0.32, 0.12), thickness=0.08)
            lib.add_box("HQ_Paw_GroundTransom_L", (12.4, 0.24, 0.26), (+10.0, -22.46, 3.80), mats["white"], col, bevel_w=0.03, bevel_seg=1)
            # Grand Human-Scale S.P.D. Exterior Door Portal Awning & Frame (X=+7.63, W=4.6m bay, 3.0x2.9m sliding door!)
            lib.add_box("HQ_SmallDoor_ExtFrame_L", (0.16, 0.60, 3.68), (+5.34, -22.28, 1.84), mats["silver_arch"], col, bevel_w=0.02, bevel_seg=1)
            lib.add_box("HQ_SmallDoor_ExtFrame_R", (0.16, 0.60, 3.68), (+9.92, -22.28, 1.84), mats["silver_arch"], col, bevel_w=0.02, bevel_seg=1)
            lib.add_box("HQ_SmallDoor_ExtHeader",  (4.80, 0.66, 0.30), (+7.63, -22.32, 3.16), mats["blue"], col, bevel_w=0.03, bevel_seg=1)
            lib.add_box("HQ_SmallDoor_ExtAwning",  (4.96, 1.35, 0.12), (+7.63, -22.96, 3.30), mats["silver_arch"], col, bevel_w=0.02, bevel_seg=1)
            lib.add_box("HQ_SmallDoor_ExtLedStrip",(4.60, 0.14, 0.08), (+7.63, -22.74, 3.04), mats["brow_cream"], col, bevel_w=0.01, bevel_seg=1)
        for mi in range(4):
            mx = sx * (5.25 + mi * 2.38)
            if tag == "L" and mi == 1:
                # Upper-pane mullion ONLY above Z=3.80m so the grand double-bay entrance below is 100% unobstructed!
                lib.add_box(f"HQ_Paw_GroundMullion_{tag}_{mi}", (0.22, 0.26, 2.35), (mx, -22.46, 4.98), mats["white"], col, bevel_w=0.02, bevel_seg=1)
            else:
                lib.add_box(f"HQ_Paw_GroundMullion_{tag}_{mi}", (0.22, 0.26, 4.7), (mx, -22.46, 3.80), mats["white"], col, bevel_w=0.02, bevel_seg=1)

        # 3. COMPACT FLARED 41-DEG SLOPED BLUE CURTAIN SKIRT (Z = 6.5..11.8m, Y = -22.2..-17.8m)
        s_dy, s_dz = 4.4, 5.3
        s_len = math.hypot(s_dy, s_dz)
        s_ang = math.degrees(math.atan2(s_dy, s_dz))
        lib.add_box(f"HQ_Paw_SlopeBezel_{tag}", (12.4, 0.42, s_len + 0.1), (sx * 10.0, -20.02, 9.15), mats["black"], col, rot_deg=(-s_ang, 0.0, 0.0), bevel_w=0.06, bevel_seg=1)
        add_uv_panel(
            f"HQ_Paw_SlopeGlass_{tag}", 11.6, s_len - 0.35,
            (sx * 10.0, -20.22, 9.18), (-s_ang, 0.0, 0.0),
            mats["curtain_glass"], col, uv_scale=(0.80, 0.36), thickness=0.14,
        )
        for mi in range(4):
            mx = sx * (5.45 + mi * 2.28)
            lib.add_box(f"HQ_Paw_SlopeMullion_{tag}_{mi}", (0.18, 0.22, s_len - 0.3), (mx, -20.30, 9.22), mats["silver"], col, rot_deg=(-s_ang, 0.0, 0.0), bevel_w=0.02, bevel_seg=1)

        # Sculpted diagonal white cheek piers + stepped outer service hatch blocks (q_tv_mini_01!)
        cheek_yz = [(-22.3, 0.0), (-17.5, 0.0), (-17.5, 22.4), (-18.1, 22.4), (-18.1, 11.6), (-22.5, 6.3)]
        lib.add_extruded_poly(f"HQ_Paw_InnerPier_{tag}", cheek_yz, 1.48, (sx * 3.22, 0.0, 0.0), mats["white"], col, plane="YZ", bevel_w=0.14, bevel_seg=2)
        lib.add_extruded_poly(f"HQ_Paw_OuterPier_{tag}", cheek_yz, 1.85, (sx * 16.65, 0.0, 0.0), mats["white"], col, plane="YZ", bevel_w=0.14, bevel_seg=2)
        for hi, (hy, hz) in enumerate(((-20.2, 9.6), (-18.8, 13.4))):
            lib.add_box(f"HQ_Paw_OuterStep_{tag}_{hi}", (1.55, 0.65, 0.90), (sx * 16.65, hy, hz), mats["white_alt"], col, rot_deg=(-24, 0, 0), bevel_w=0.06, bevel_seg=1)

        # 4. CHUNKY UPPER PAW BAY W/ 3 ICONIC VIBRANT YELLOW HORIZONTAL SHUTTER BARS (Z = 11.8..21.8m)
        lib.add_box(f"HQ_Paw_UpperFrame_{tag}", (12.0, 0.70, 9.8), (sx * 9.9, -17.82, 16.8), mats["black"], col, bevel_w=0.10, bevel_seg=2)
        add_uv_panel(
            f"HQ_Paw_UpperGlass_{tag}", 10.4, 8.6,
            (sx * 9.9, -18.16, 16.8), (0.0, 0.0, 0.0),
            mats["curtain_glass"], col, uv_scale=(0.70, 0.52), thickness=0.12,
        )
        for bi, bz in enumerate((14.45, 16.65, 18.85)):
            lib.add_box(f"HQ_Paw_YellowBar_{tag}_{bi}", (9.4, 0.52, 1.38), (sx * 9.9, -18.36, bz), mats["paw_yellow"], col, bevel_w=0.07, bevel_seg=2)
            lib.add_box(f"HQ_Paw_YellowSplit_{tag}_{bi}", (0.24, 0.56, 1.42), (sx * 9.9, -18.38, bz), mats["black"], col, bevel_w=0.02, bevel_seg=1)

        # Top brushed-silver stepped cornice cap + mechanical hatch blocks (Z = 21.8..23.3m)
        lib.add_box(f"HQ_Paw_TopCap_{tag}", (12.6, 3.6, 1.05), (sx * 9.9, -16.4, 22.45), mats["silver_arch"], col, bevel_w=0.12, bevel_seg=2)
        lib.add_box(f"HQ_Paw_TopRim_{tag}", (11.6, 2.2, 0.42), (sx * 9.9, -16.8, 23.12), mats["white"], col, bevel_w=0.08, bevel_seg=1)

        # 5. INNER CANYON ARCHITECTURAL DOORWAY ON PAW INNER WALL (q_tv_mini_01 exact!)
        lib.add_box(f"HQ_Paw_InnerDoorFrame_{tag}",  (0.38, 5.0, 9.0), (sx * 2.48, -17.8, 4.7), mats["white_alt"], col, bevel_w=0.07, bevel_seg=1)
        lib.add_box(f"HQ_Paw_InnerDoorRecess_{tag}", (0.28, 3.6, 7.6), (sx * 2.36, -17.8, 4.1), mats["dark"], col, bevel_w=0.05, bevel_seg=1)
        lib.add_box(f"HQ_Paw_InnerDoorLeaf_{tag}",   (0.22, 3.2, 7.0), (sx * 2.42, -17.8, 3.9), mats["silver_arch"], col, bevel_w=0.04, bevel_seg=1)
        lib.add_box(f"HQ_Paw_InnerDoorSeam_{tag}",   (0.26, 0.16, 7.0), (sx * 2.38, -17.8, 3.9), mats["black"], col, bevel_w=0.02, bevel_seg=1)

        # 6. PROMINENT UPPER MEZZANINE WRAP-AROUND L-SHAPED BLUE CURTAIN WALL (Z = 20.6..25.6m, q_tv_mini_01 & crwl_macro_06!)
        lib.add_box(f"HQ_Mezz_FrontBezel_{tag}", (14.4, 0.52, 4.4), (sx * 10.1, -15.28, 23.4), mats["black"], col, bevel_w=0.08, bevel_seg=1)
        add_uv_panel(
            f"HQ_Mezz_FrontGlass_{tag}", 13.2, 3.5,
            (sx * 10.1, -15.56, 23.45), (0.0, 0.0, 0.0),
            mats["curtain_glass"], col, uv_scale=(0.84, 0.22), thickness=0.12,
        )
        # Outer front corner wrap vertical blue curtain wall dropping down to Z=15.8m (flush inside X=+-17.5m flank!)
        lib.add_box(f"HQ_Mezz_CornerBezel_{tag}", (3.1, 0.55, 9.6), (sx * 15.55, -15.28, 20.6), mats["black"], col, bevel_w=0.08, bevel_seg=1)
        add_uv_panel(
            f"HQ_Mezz_CornerGlass_{tag}", 2.3, 8.6,
            (sx * 15.55, -15.58, 20.6), (0.0, 0.0, 0.0),
            mats["curtain_glass"], col, uv_scale=(0.20, 0.56), thickness=0.12,
        )
        # Side wrap of the upper L-shaped corner window (crwl_macro_06 & uvfa_side_00 exact!)
        lib.add_box(f"HQ_Mezz_SideWrapBezel_{tag}", (0.45, 5.2, 4.4), (sx * 17.56, -12.6, 23.4), mats["black"], col, bevel_w=0.06, bevel_seg=1)
        add_uv_panel(
            f"HQ_Mezz_SideWrapGlass_{tag}", 4.4, 3.5,
            (sx * 17.78, -12.6, 23.4), (0.0, 0.0, sx * 90.0),
            mats["glass"], col, uv_scale=(1.0, 1.0), thickness=0.08,
        )
        for mi in range(3):
            lib.add_box(f"HQ_Mezz_SideWrapMul_{tag}_{mi}", (0.16, 0.14, 3.5), (sx * 17.84, -14.0 + mi * 1.4, 23.4), mats["silver"], col, bevel_w=0.02, bevel_seg=1)

        # 7. LOWER OUTER FLANK — TRAPEZOIDAL VERTICAL-MULLION WINDOW + DIAGONAL 'S.P.D' + GRID-LINED SHROUD (crwl_008 1:1!)
        #    Assigned to `col_slide` so the entire lower flank + tread + circular red turbine slides rearward as 1 crisp unit!
        win_pts = [
            (sx * 17.62, -13.6, 13.8),
            (sx * 17.62,  -6.6, 13.8),
            (sx * 17.62,  -1.4, 20.2),
            (sx * 17.62, -13.6, 20.2),
        ]
        if sx < 0:
            win_pts = list(reversed(win_pts))
        add_quad_prism_uv(
            f"HQ_Flank_LowerGlass_{tag}", win_pts, (-sx * 0.35, 0.0, 0.0),
            mats["glass"], col_slide, uv_coords=[(0, 0), (1, 0), (1, 1), (0, 1)],
        )
        lib.add_box(f"HQ_Flank_WinTop_{tag}",   (0.46, 12.8, 0.54), (sx * 17.58, -7.5, 20.45), mats["black"], col_slide, bevel_w=0.05, bevel_seg=1)
        lib.add_box(f"HQ_Flank_WinBot_{tag}",   (0.46,  7.6, 0.54), (sx * 17.58, -10.1, 13.55), mats["black"], col_slide, bevel_w=0.05, bevel_seg=1)
        lib.add_box(f"HQ_Flank_WinFront_{tag}", (0.46, 0.54, 7.2),  (sx * 17.58, -13.85, 17.00), mats["black"], col_slide, bevel_w=0.05, bevel_seg=1)
        p_w0 = Vector((sx * 17.58, -6.6, 13.6))
        p_w1 = Vector((sx * 17.58, -1.3, 20.3))
        dw_v = p_w1 - p_w0
        ang_w = math.degrees(math.atan2(dw_v.z, dw_v.y))
        lib.add_box(f"HQ_Flank_WinDiagFrame_{tag}", (0.48, dw_v.length + 0.5, 0.54), tuple((p_w0 + p_w1) * 0.5), mats["black"], col_slide, rot_deg=(ang_w, 0.0, 0.0), bevel_w=0.04, bevel_seg=1)
        # 7 razor-straight vertical thin silver mullions (zero distortion!)
        for mi in range(7):
            my = -12.3 + mi * 1.54
            z_bot = 13.8 if my <= -6.6 else 13.8 + (my + 6.6) * (6.4 / 5.2)
            mh = max(0.8, 20.2 - z_bot)
            lib.add_box(f"HQ_Flank_VertMullion_{tag}_{mi}", (0.16, 0.14, mh), (sx * 17.68, my, z_bot + mh * 0.5), mats["silver"], col_slide, bevel_w=0.02, bevel_seg=1)

        # Diagonal recessed pale-grey S.P.D corridor & crisp 3D stencil quad (crwl_008 exact!)
        u_dir = Vector((0.0, 0.62, 0.785)).normalized()
        v_dir = Vector((0.0, -0.785, 0.62)).normalized()
        c_spd = Vector((sx * 17.68, -2.5, 13.5))
        half_u, half_v = 5.1, 2.05
        if sx > 0:
            q_spd = [c_spd - u_dir * half_u - v_dir * half_v, c_spd + u_dir * half_u - v_dir * half_v,
                     c_spd + u_dir * half_u + v_dir * half_v, c_spd - u_dir * half_u + v_dir * half_v]
        else:
            q_spd = [c_spd + u_dir * half_u - v_dir * half_v, c_spd - u_dir * half_u - v_dir * half_v,
                     c_spd - u_dir * half_u + v_dir * half_v, c_spd + u_dir * half_u + v_dir * half_v]
        add_quad_prism_uv(
            f"HQ_Flank_SPD_Decal_{tag}", q_spd, (-sx * 0.06, 0.0, 0.0),
            mats["spd_stencil"], col_slide, uv_coords=[(0, 0), (1, 0), (1, 1), (0, 1)],
        )

        # Dark charcoal curved crawler tread & turbine sub-frame (X = sx*[17.5 .. 21.6])
        tread_yz = [
            (-20.0,  0.0), (+11.8,  0.0), (+12.8,  6.2), (+12.2, 14.4),
            ( +8.4, 19.6), ( +3.6, 19.2), ( -3.8,  8.0), (-18.4,  8.0),
            (-20.4,  5.2),
        ]
        lib.add_extruded_poly(
            f"HQ_Tread_DarkHousing_{tag}", tread_yz, 4.1,
            (sx * 19.55, 0.0, 0.0), mats["black"], col_slide,
            plane="YZ", bevel_w=0.22, bevel_seg=2,
        )
        # Fine diagonal silver architectural panel grid lines on dark turbine shroud (crwl_008 micro-detail!)
        for gi in range(3):
            p_g0 = (sx * 21.62, -2.4 + gi * 1.4, 8.2)
            p_g1 = (sx * 21.62, +3.6 + gi * 1.4, 15.8)
            add_beam_between(f"HQ_Tread_SilverGrid_{tag}_{gi}", p_g0, p_g1, 0.08, 0.08, mats["silver_arch"], col_slide)
        lib.add_box(f"HQ_Tread_RubberBelt_{tag}", (3.0, 28.5, 1.30), (sx * 19.5, -4.0, 0.65), mats["rubber"], col_slide, bevel_w=0.14, bevel_seg=1)

        # FACETED METALLIC-SILVER / CONCRETE 3-BAY ARMORED FENDER BUMPERS (reaches X=±21.8m -> B9=43.6m vs 43.1m!)
        front_fend_yz = [(-20.8, 0.2), (-13.6, 0.2), (-13.6, 6.8), (-18.0, 6.8), (-20.8, 4.2)]
        lib.add_extruded_poly(f"HQ_Tread_FrontBumper_{tag}", front_fend_yz, 3.8, (sx * 19.9, 0.0, 0.0), mats["silver_arch"], col_slide, plane="YZ", bevel_w=0.22, bevel_seg=2)
        for ri in range(3):
            lib.add_box(f"HQ_Tread_FrontBumperRib_{tag}_{ri}", (0.26, 0.30, 5.6), (sx * 21.82, -19.0 + ri * 2.0, 3.3), mats["dark"], col_slide, bevel_w=0.03, bevel_seg=1)

        side_fend_yz = [(-12.2, 0.3), (+4.0, 0.3), (+4.0, 5.0), (+0.6, 6.2), (-10.4, 7.0), (-12.2, 5.4)]
        lib.add_extruded_poly(f"HQ_Tread_SideFender_{tag}", side_fend_yz, 4.0, (sx * 19.8, 0.0, 0.0), mats["white_alt"], col_slide, plane="YZ", bevel_w=0.22, bevel_seg=2)
        for bi in range(4):
            by = -10.4 + bi * 4.5
            bh = 6.2 if bi < 3 else 4.8
            lib.add_box(f"HQ_Tread_SideFenderSeam_{tag}_{bi}", (0.28, 0.34, bh), (sx * 21.82, by, 0.5 + bh * 0.5), mats["dark"], col_slide, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"HQ_Tread_ToeRail_{tag}", (4.2, 18.0, 0.58), (sx * 19.9, -3.5, 0.29), mats["dark"], col_slide, bevel_w=0.05, bevel_seg=1)

        # 8. GIANT 8-SPOKE BRUSHED-SILVER TURBINE & TRUE CURVED OPTICAL RUBY DOME (X_tip=±23.8m -> B7=47.6m vs 47.2m!)
        hub_y, hub_z = +5.4, 12.4
        lib.add_cyl(f"HQ_Turbine_BlackOuter_{tag}", 6.65, 4.2, (sx * 20.2, hub_y, hub_z), mats["black"], col_slide, rot_deg=(0.0, 90.0, 0.0), verts=36, bevel_w=0.24)
        lib.add_cyl(f"HQ_Turbine_SilverRing_{tag}", 6.12, 4.5, (sx * 20.35, hub_y, hub_z), mats["silver"], col_slide, rot_deg=(0.0, 90.0, 0.0), verts=36, bevel_w=0.20)
        for si in range(8):
            ang = math.radians(si * 45.0 + 22.5)
            sy = hub_y + math.cos(ang) * 5.08
            sz = hub_z + math.sin(ang) * 5.08
            lib.add_box(f"HQ_Turbine_SpokeCavity_{tag}_{si}", (0.68, 1.98, 1.00), (sx * 22.46, sy, sz), mats["dark"], col_slide, rot_deg=(math.degrees(ang), 0.0, 0.0), bevel_w=0.05, bevel_seg=1)
            # Micro bevel bolt boss between each pair of spokes on outer silver ring (crwl_008!)
            ang_b = math.radians(si * 45.0)
            lib.add_cyl(f"HQ_Turbine_RimBolt_{tag}_{si}", 0.24, 0.22, (sx * 22.66, hub_y + math.cos(ang_b) * 5.32, hub_z + math.sin(ang_b) * 5.32), mats["silver_arch"], col_slide, rot_deg=(0.0, 90.0, 0.0), verts=10, bevel_w=0.03)
        lib.add_cyl(f"HQ_Turbine_Reflector_{tag}", 4.25, 0.45, (sx * 22.28, hub_y, hub_z), mats["ruby_bowl"], col_slide, rot_deg=(0.0, 90.0, 0.0), verts=32, bevel_w=0.04)
        for bi, by_off in enumerate((-1.62, 0.0, +1.62)):
            lib.add_cyl(f"HQ_Turbine_LampBulb_{tag}_{bi}", 0.58, 0.68, (sx * 22.50, hub_y + by_off, hub_z), mats["siren_core"], col_slide, rot_deg=(0.0, 90.0, 0.0), verts=18, bevel_w=0.10)

        # Smooth 5-ring convex optical hemisphere ruby dome protruding cleanly to X = ±24.0m
        bm_d = bmesh.new()
        segs_d = 36
        rings_d = []
        for frac_r, dx in [(1.00, 0.0), (0.94, 0.50), (0.78, 1.02), (0.50, 1.44), (0.16, 1.66)]:
            r = 4.20 * frac_r
            rings_d.append([bm_d.verts.new((sx * dx, math.cos(2.0 * math.pi * k / segs_d) * r, math.sin(2.0 * math.pi * k / segs_d) * r)) for k in range(segs_d)])
        for ri in range(len(rings_d) - 1):
            r0, r1 = rings_d[ri], rings_d[ri + 1]
            for k in range(segs_d):
                kn = (k + 1) % segs_d
                bm_d.faces.new((r0[k], r0[kn], r1[kn], r1[k]) if sx > 0 else (r0[kn], r0[k], r1[k], r1[kn]))
        bm_d.faces.new(rings_d[-1] if sx > 0 else list(reversed(rings_d[-1])))
        bm_d.faces.new(list(reversed(rings_d[0])) if sx > 0 else rings_d[0])
        lib._finish_mesh_obj(f"HQ_Turbine_RubyDome_{tag}", bm_d, (sx * 22.38, hub_y, hub_z), (0, 0, 0), mats["siren"], col_slide, bevel_w=0.0, smooth=True)

        # 4 stepped chrome/silver hydraulic brace pipes w/ machined collar rings proudly visible (crwl_008!)
        for pi in range(4):
            p_start = (sx * 21.75, -2.0 + pi * 1.04, 5.8 + pi * 0.62)
            p_end   = (sx * 21.75, +1.0 + pi * 1.00, 9.2 + pi * 0.62)
            lib.add_piston(f"HQ_Turbine_Pipe_{tag}_{pi}", p_start, p_end, 0.56, 0.35, mats["silver_arch"], mats["chrome"], col_slide)


# =============================================================================
# PART 1B: CANTILEVERED NOSE APRON, DARK CLERESTORY & TRUE PYRAMIDAL TAPERED ATRIUM
# Calibrated to B2=27.2m, B3=27.9m..35.9m, B4=42.1m side, B5=37.0m side!
# =============================================================================
def build_mid_nose_and_sloped_atrium(mats, col):
    def nose_ring(w, y_front, y_back, cham_f=4.4, cham_b=2.4):
        hw = w * 0.5
        return [
            (-hw + cham_f, y_front), (+hw - cham_f, y_front),
            (+hw, y_front + cham_f), (+hw, y_back - cham_b),
            (+hw - cham_b, y_back),  (-hw + cham_b, y_back),
            (-hw, y_back - cham_b),  (-hw, y_front + cham_f),
        ]

    # Shared EXPANDED hollow interior shaft polygon (28.4m x 27.4m grand DekaRoom/Atrium core — zero internal horizontal slabs!)
    inner_mid = nose_ring(28.4, -14.8, +12.6, cham_f=1.6, cham_b=1.2)

    # 1. RECESSED CANTILEVERED UNDER-BELLY NECK (Z = 25.2 .. 27.4m, hollowed cleanly around interior core!)
    add_hollow_ring_extrude("HQ_Mid_CantileverNeck", nose_ring(29.8, -18.0, +12.8, 3.2, 3.2), inner_mid, 2.3, (0.0, 0.0, 26.35), mats["black"], col, bevel_w=0.14, bevel_seg=1)
    # Detailed flat dark mechanical underside belly plate + keel spine + twin recessed maintenance bays (crwl_macro_11!)
    lib.add_box("HQ_Mid_BellyKeel", (2.8, 26.0, 0.55), (0.0, -4.2, 25.32), mats["dark"], col, bevel_w=0.06, bevel_seg=1)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Mid_BellyBay_{tag}", (8.6, 12.2, 0.38), (sx * 7.8, -8.8, 25.28), mats["dark"], col, bevel_w=0.06, bevel_seg=1)
        lib.add_box(f"HQ_Mid_BellyBayInner_{tag}", (6.8, 9.6, 0.28), (sx * 7.8, -8.8, 25.18), mats["black"], col, bevel_w=0.04, bevel_seg=1)

    # 2. HEAVY MULTI-TIERED BRUSHED GUNMETAL-SILVER & BLACK WRAPPING NOSE APRON (Z = 27.4 .. 39.0m, 100% HOLLOW CORE!)
    # Bottom cantilevered brushed-silver cornice lip (Z = 27.4..29.1m) + twin recessed intake slots (crwl_macro_11!)
    add_hollow_ring_extrude("HQ_Nose_BottomSilverLip", nose_ring(31.4, -22.5, +14.8, 4.2, 2.0), inner_mid, 1.72, (0.0, 0.0, 28.25), mats["silver_arch"], col, bevel_w=0.16, bevel_seg=2)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Nose_BottomIntake_{tag}", (5.4, 0.40, 0.72), (sx * 6.8, -22.46, 28.25), mats["black"], col, bevel_w=0.04, bevel_seg=1)

    # Deep recessed jet-black horizontal architectural shadow channel (Z = 29.1..31.4m)
    add_hollow_ring_extrude("HQ_Nose_LowerBlackBand",  nose_ring(30.6, -21.9, +14.6, 4.0, 2.0), inner_mid, 2.35, (0.0, 0.0, 30.25), mats["black"], col, bevel_w=0.10, bevel_seg=1)
    # Lower brushed gunmetal-silver architectural fascia ribbon (Z = 31.4..33.4m)
    add_hollow_ring_extrude("HQ_Nose_SilverRibbonLow", nose_ring(32.0, -22.9, +15.2, 4.4, 2.2), inner_mid, 2.04, (0.0, 0.0, 32.40), mats["silver_arch"], col, bevel_w=0.16, bevel_seg=2)
    # Razor recessed dark reveal groove (Z = 33.4..33.85m)
    add_hollow_ring_extrude("HQ_Nose_SilverGroove",    nose_ring(31.4, -22.6, +17.6, 4.2, 2.2), inner_mid, 0.50, (0.0, 0.0, 33.62), mats["dark"], col, bevel_w=0.05, bevel_seg=1)
    # Upper brushed gunmetal-silver architectural fascia ribbon (Z = 33.85..35.85m, meets rear upper wall Y=+19.0!)
    add_hollow_ring_extrude("HQ_Nose_SilverRibbonUp",  nose_ring(32.0, -22.9, +19.0, 4.4, 2.2), inner_mid, 2.02, (0.0, 0.0, 34.85), mats["silver_arch"], col, bevel_w=0.16, bevel_seg=2)

    # 3. DEEP GLOSS-BLACK TOEI CLERESTORY BELT (Z = 35.85..39.05m, front Y=-22.85m, rear Y=+19.2m -> SIDE D=42.05m!)
    add_hollow_ring_extrude("HQ_Nose_ClerestoryBlack", nose_ring(31.8, -22.85, +19.2, 4.4, 2.2), inner_mid, 3.25, (0.0, 0.0, 37.45), mats["black"], col, bevel_w=0.14, bevel_seg=2)
    # Subtle dark-tinted obsidian-navy clerestory window panes + crisp thin metallic mullions (high Toei contrast!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        add_uv_panel(
            f"HQ_Clerestory_FrontGlass_{tag}", 8.4, 2.25,
            (sx * 7.6, -22.90, 37.45), (0.0, 0.0, 0.0),
            mats["clerestory_glass"], col, uv_scale=(1.0, 1.0), thickness=0.10,
        )
        for mi in range(5):
            mx = sx * (4.1 + mi * 1.75)
            lib.add_box(f"HQ_Clerestory_Mullion_{tag}_{mi}", (0.18, 0.24, 2.45), (mx, -22.96, 37.45), mats["silver_arch"], col, bevel_w=0.02, bevel_seg=1)
        add_uv_panel(
            f"HQ_Clerestory_ChamGlass_{tag}", 4.6, 2.25,
            (sx * 13.78, -20.78, 37.45), (0.0, 0.0, sx * 45.0),
            mats["clerestory_glass"], col, uv_scale=(1.0, 1.0), thickness=0.10,
        )

    # 4. HERO ARCHED CHROME/SILVER S.P.D. POLICE SHIELD EMBLEM (Dead-center Y=-23.35m, Z=35.2m, W=6.0m x H=7.2m!)
    shield_pts = [
        (0.0, -3.55), (1.45, -2.55), (2.45, -0.85), (2.92, +1.55),
        (2.45, +2.85), (1.30, +3.35), (0.0, +3.55),
        (-1.30, +3.35), (-2.45, +2.85), (-2.92, +1.55), (-2.45, -0.85), (-1.45, -2.55),
    ]
    lib.add_extruded_poly("HQ_Nose_SPDShield_Body", shield_pts, 0.95, (0.0, -23.18, 35.25), mats["chrome"], col, plane="XZ", bevel_w=0.12, bevel_seg=2)
    add_uv_panel(
        "HQ_Nose_SPDShield_CrestUV", 6.0, 7.1,
        (0.0, -23.70, 35.25), (0.0, 0.0, 0.0),
        mats["spd_shield"], col, uv_scale=(1.0, 1.0), thickness=0.0,
    )

    # 5. TRUE PYRAMIDAL TAPERED SLOPED BLUE GLASS ATRIUM & MAIN UPPER FORTRESS CITADEL (Z = 39.0 .. 52.0m!)
    # CRITICAL PASS 4 PROPORTION FIX: Tapers inward from W=31.6m (±15.8m) at Z=39.0m -> W=26.6m (±13.3m) at Z=52.0m!
    # Locks FRONT B2=27.2m, BACK B2=28.1m, HERO 3/4 pyramidal silhouette, AND keeps B1 (57.8m) 100% clean for the Dog Head!
    Z0, Z1 = 39.0, 52.0
    core_rings = [
        (0.0,     nose_ring(31.6, -22.5, +19.1, 4.3, 2.2)),   # Z = 39.0m (front half-w=11.5m, side x=±15.8m)
        (Z1 - Z0, nose_ring(26.6,  -9.6, +18.4, 3.4, 2.0)),   # Z = 52.0m (front half-w=9.9m,  side x=±13.3m)
    ]
    # Hollow EXPANDED interior tapered cavity (F4 24x20m Atrium + F5 4.5m Concourse + Docked Cockpit fit w/ wide margin!)
    inner_upper_rings = [
        (0.0,     nose_ring(28.0, -21.0, +14.5, 3.0, 1.2)),
        (Z1 - Z0, nose_ring(24.2,  -8.8, +14.5, 2.2, 1.0)),
    ]
    add_hollow_loft("HQ_Upper_CoreHull", core_rings, inner_upper_rings, (0.0, 0.0, Z0), mats["white"], col, bevel_w=0.22, bevel_seg=2, open_inner_front=True)

    # Tapered front sloped sapphire curtain-wall glass wings (single-sided outward so interior F4/F5 sees out cleanly!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Front main sloped blue glass wing (inner edge X=±2.8m along spine -> outer corner tapers ±11.5m -> ±9.9m!)
        f_pts = [
            (sx *  2.75, -22.56, Z0 + 0.05),
            (sx * 11.48, -22.56, Z0 + 0.05),
            (sx *  9.88,  -9.66, Z1 - 0.05),
            (sx *  2.75,  -9.66, Z1 - 0.05),
        ]
        if sx < 0:
            f_pts = list(reversed(f_pts))
        add_quad_prism_uv(
            f"HQ_Atrium_SlopeGlass_{tag}", f_pts, (0.0, 0.0, 0.0),
            mats["curtain_glass"], col, uv_coords=[(0, 0), (0.72, 0), (0.62, 0.92), (0, 0.92)],
        )
        # 5 crisp physical silver vertical-sloped mullions cleanly interpolating along the tapered front wing!
        for mi in range(5):
            u = (mi + 0.5) / 5.0
            p0 = (sx * (2.75 + u * (11.48 - 2.75)), -22.64, Z0 + 0.08)
            p1 = (sx * (2.75 + u * ( 9.88 - 2.75)),  -9.74, Z1 - 0.08)
            add_beam_between(f"HQ_Atrium_Mullion_{tag}_{mi}", p0, p1, 0.18, 0.22, mats["silver"], col)

        # Tapered 45-deg front-side chamfer glass corner wing (single-sided outward for panoramic interior view!)
        cham_pts = [
            (sx * 11.50, -22.54, Z0 + 0.05),
            (sx * 15.82, -18.22, Z0 + 0.05),
            (sx * 13.32,  -6.22, Z1 - 0.05),
            (sx *  9.90,  -9.64, Z1 - 0.05),
        ]
        if sx < 0:
            cham_pts = list(reversed(cham_pts))
        add_quad_prism_uv(
            f"HQ_Atrium_ChamGlass_{tag}", cham_pts, (0.0, 0.0, 0.0),
            mats["curtain_glass"], col, uv_coords=[(0, 0), (0.42, 0), (0.36, 0.92), (0, 0.92)],
        )
        # Crisp black-anodized corner spine edge separating front glass from chamfer glass
        add_beam_between(f"HQ_Atrium_ChamEdge_{tag}", (sx * 11.50, -22.62, Z0), (sx * 9.90, -9.72, Z1), 0.42, 0.42, mats["black"], col)

    # 6. SLENDER 6-RUNG BRUSHED-SILVER CENTRAL ESCALATOR SPINE RAMP (W=4.8m, Z=39.0..52.2m!)
    atr_dy = (-9.66) - (-22.56)   # 12.90m
    atr_dz = Z1 - Z0              # 13.00m
    atr_len = math.hypot(atr_dy, atr_dz)
    atr_ang = math.degrees(math.atan2(atr_dy, atr_dz))  # ~44.8 deg
    atr_yc = (-22.56 + -9.66) * 0.5
    atr_zc = (Z0 + Z1) * 0.5
    lib.add_box("HQ_Atrium_SpineChannel", (4.9, 0.72, atr_len + 0.3), (0.0, atr_yc - 0.24, atr_zc + 0.24), mats["black"], col, rot_deg=(-atr_ang, 0.0, 0.0), bevel_w=0.08, bevel_seg=1)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Atrium_SpineRail_{tag}", (0.60, 0.98, atr_len + 0.35), (sx * 2.30, atr_yc - 0.38, atr_zc + 0.38), mats["silver_arch"], col, rot_deg=(-atr_ang, 0.0, 0.0), bevel_w=0.08, bevel_seg=2)
    for ri in range(6):
        t = (ri + 0.65) / 6.6
        ry = -22.5 + t * atr_dy - 0.50
        rz = Z0 + t * atr_dz + 0.50
        lib.add_box(f"HQ_Atrium_SpineRung_{ri}",     (3.7, 1.02, 0.52), (0.0, ry, rz), mats["silver"], col, bevel_w=0.05, bevel_seg=1)
        lib.add_box(f"HQ_Atrium_SpineRungDark_{ri}", (3.2, 0.76, 0.28), (0.0, ry - 0.22, rz - 0.28), mats["dark"], col, bevel_w=0.03, bevel_seg=1)

    # 7. CHUNKY INBOARD BROW PROW TURRETS (X=±7.4m close to Dog Neck, Y_front=-19.2m matching SIDE B2=39.1m, Z_top=53.5m!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        hood_yz = [
            (-19.2, 48.6), (-8.4, 48.6), (-8.4, 53.4), (-12.4, 53.4), (-19.2, 50.2),
        ]
        lib.add_extruded_poly(
            f"HQ_Prow_Hood_{tag}", hood_yz, 4.8,
            (sx * 7.4, 0.0, 0.0), mats["white"], col,
            plane="YZ", bevel_w=0.22, bevel_seg=2,
        )
        lib.add_box(f"HQ_Prow_HoodSideRecess_{tag}", (0.28, 5.6, 1.9), (sx * 9.82, -13.0, 50.9), mats["dark"], col, bevel_w=0.04, bevel_seg=1)
        # 3 stepped warm-cream backlit slit bars wrapping brow turret front/top slope (q_tv_mini_01 & crwl_head_03!)
        for gi, (gy, gz) in enumerate(((-17.8, 50.1), (-16.0, 51.3), (-14.2, 52.5))):
            lib.add_box(
                f"HQ_Prow_CreamBar_{tag}_{gi}", (4.25, 1.30, 0.54),
                (sx * 7.4, gy, gz), mats["brow_cream"], col,
                rot_deg=(-35.0, 0.0, 0.0), bevel_w=0.06, bevel_seg=2,
            )
        # Narrow white vertical support pier embedded into sloped blue glass w/ 3 dark horizontal intake slits!
        lib.add_box(f"HQ_Prow_SupportPier_{tag}", (2.4, 1.8, 4.6), (sx * 7.4, -16.5, 46.8), mats["white"], col, bevel_w=0.14, bevel_seg=2)
        for si in range(3):
            lib.add_box(f"HQ_Prow_PierSlit_{tag}_{si}", (1.72, 0.28, 0.26), (sx * 7.4, -17.45, 45.7 + si * 0.78), mats["black"], col, bevel_w=0.02, bevel_seg=1)


def main():
    reset_scene()
    mats = create_hq_materials()

    col_ref = lib.get_col("00_References")
    col_hq = lib.get_col("01_DekaBase_HQ")
    col_paws = lib.get_col("01_HQ_LowerPaws_Treads", parent=col_hq)
    col_slide_l = lib.get_col("01B_HQ_FlankSlide_L", parent=col_hq)
    col_slide_r = lib.get_col("01C_HQ_FlankSlide_R", parent=col_hq)
    col_cavern = lib.get_col("01D_HQ_LaunchCavern", parent=col_hq)
    col_nose = lib.get_col("02_HQ_MidNose_Atrium", parent=col_hq)

    load_reference_planes(col_ref)
    build_lower_paws_and_treads(mats, col_paws, col_slide_l, col_slide_r, col_cavern)
    build_mid_nose_and_sloped_atrium(mats, col_nose)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    n_objs = sum(1 for o in bpy.data.objects if o.type == "MESH")
    n_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"HQ_PASS4_PART1_OK: {BLEND_OUT} | meshes={n_objs} | base_polys={n_polys}")


if __name__ == "__main__":
    main()
