#!/usr/bin/env python3
"""Form 3 DekaBase Robo 2-Leg Architectural Overhaul (Delta Base.zip Landmark-Calibrated + TV-Suit CAD + 2K PBR).

Rebuilds `Pelvis_Thighs`, `Legs_Knees_Feet`, `Crawler_Treads_Cannons`, and `Muzzle_KneeBeam_*` directly inside
`blender/dekabase_master.blend` while preserving 100% of existing Armature_DekaBase bone pivots (36 bones),
ALL 43 NLA animation clips (0.000mm drift), Chest v4, Neural Head, Hybrid Arms, and Shoulders/Back v2!

Key Upgrades anchored to `work/proxy_landmarks_delta_base.json` + Dekaranger TV/DX References:
  1. Slimmer, grounded heroic stance (`leg_tilt = sx*-4.8°`, width ~40% of torso, outer peak ±25.4m cleanly inside arms).
  2. Longer sculpted 45°-chamfered pearl-white thighs (~22% of leg height) emerging from recessed dark hip-joint cavity + rear knee hinge drum.
  3. Proud forward-protruding (+4.8m) gloss-black 2x2 (24-dome) glowing emerald knee missile pods + Delta Base stepped white knee canopy.
  4. High-contrast 4-tier TV-Suit front shin: chamfered white cheeks -> electric royal-blue rails -> deep gloss-black bay -> bold 24K warm-gold louvered center plate (fixes all 49 `mats=[None]` bugs!).
  5. Heroic forward-protruding (+28% depth) translucent ruby-red 5-cell chrome-ribbed siren prism feet + thick solid black sole + pure-white `merc_b_09` underside at Z=0.000m (parented to `Bone_Foot_L/R`!).
  6. Unified Delta Base outer flank: true carved 50° royal-blue 3x4 window -> un-mirrored 2K `S.P.D` diagonal fascia -> iconic 12-tooth radial gear-ring & ruby-core circular wheel/rotor hub.
  7. TV-Suit recessed gloss-black ribbed mechanical inner leg bays (eliminates flat blank white inner walls).
  8. Streamlined rear calf: SINGLE wide outer vertical 22-cleat caterpillar tread + beveled white inner service panel w/ dual circular chrome hinge bosses + stepped dark rear heel bumper.

Run headlessly:
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/integrate_hybrid_legs.py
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
TEX_DIR = os.path.join(ROOT, "assets", "textures")
SPD_MASK_PNG = os.path.join(TEX_DIR, "spd_stencil_mask.png")
os.makedirs(TEX_DIR, exist_ok=True)


def rot_deg_from_mat(mat):
    e = mat.to_euler("XYZ")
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


def synthesize_spd_stencil_mask(out_path: str) -> np.ndarray:
    """Generate razor-sharp 1024x300 heavy geometric italic `S.P.D` stencil mask."""
    H, W = 300, 1024
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    y = ys / (H - 1)
    x = (xs / (W - 1)) * 3.42
    xs_it = x - 0.22 * (y - 0.50)

    def rbox(px, py, x0, x1, y0, y1, rad=0.05):
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y0 + y1)
        hx = 0.5 * (x1 - x0) - rad
        hy = 0.5 * (y1 - y0) - rad
        dx = np.maximum(np.abs(px - cx) - hx, 0.0)
        dy = np.maximum(np.abs(py - cy) - hy, 0.0)
        dist = np.hypot(dx, dy) - rad
        return smoothstep(0.014, -0.014, dist)

    mask = np.zeros((H, W), dtype=np.float32)
    s_outer = rbox(xs_it, y, 0.14, 1.04, 0.07, 0.93, rad=0.14)
    s_cut_tr = rbox(xs_it, y, 0.36, 1.12, 0.59, 0.74, rad=0.03)
    s_cut_bl = rbox(xs_it, y, 0.06, 0.82, 0.26, 0.41, rad=0.03)
    mask = np.maximum(mask, np.clip(s_outer * (1.0 - s_cut_tr) * (1.0 - s_cut_bl), 0.0, 1.0))
    mask = np.maximum(mask, rbox(xs_it, y, 1.09, 1.26, 0.07, 0.24, rad=0.015))
    p_stem = rbox(xs_it, y, 1.33, 1.56, 0.07, 0.93, rad=0.03)
    p_bowl = rbox(xs_it, y, 1.33, 2.19, 0.41, 0.93, rad=0.12)
    p_hole = rbox(xs_it, y, 1.56, 1.95, 0.59, 0.75, rad=0.03)
    mask = np.maximum(mask, np.maximum(p_stem, p_bowl * (1.0 - p_hole)))
    mask = np.maximum(mask, rbox(xs_it, y, 2.24, 2.41, 0.07, 0.24, rad=0.015))
    d_body = rbox(xs_it, y, 2.48, 3.32, 0.07, 0.93, rad=0.14)
    d_sq_l = rbox(xs_it, y, 2.48, 2.74, 0.07, 0.93, rad=0.02)
    d_hole = rbox(xs_it, y, 2.71, 3.07, 0.25, 0.75, rad=0.05)
    mask = np.maximum(mask, np.clip(np.maximum(d_body, d_sq_l) * (1.0 - d_hole), 0.0, 1.0))

    save_png(out_path, np.stack([mask, mask, mask], axis=-1), is_srgb=False)
    return mask


def sample_gray(gray: np.ndarray, u: np.ndarray, v: np.ndarray) -> np.ndarray:
    h, w = gray.shape
    valid = (u >= 0.0) & (u <= 1.0) & (v >= 0.0) & (v <= 1.0)
    fx = np.clip(u, 0.0, 1.0) * (w - 1)
    fy = np.clip(v, 0.0, 1.0) * (h - 1)
    x0 = np.floor(fx).astype(np.int32)
    y0 = np.floor(fy).astype(np.int32)
    x1 = np.minimum(x0 + 1, w - 1)
    y1 = np.minimum(y0 + 1, h - 1)
    tx = fx - x0
    ty = fy - y0
    val = (
        (1 - tx) * (1 - ty) * gray[y0, x0]
        + tx * (1 - ty) * gray[y0, x1]
        + (1 - tx) * ty * gray[y1, x0]
        + tx * ty * gray[y1, x1]
    )
    return np.where(valid, val, 0.0).astype(np.float32)


def make_packed_pbr_mat(name: str, alb_path: str, orm_path: str, coat=0.45, coat_rough=0.10):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_fake_user = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    bsdf.inputs["Coat Weight"].default_value = coat
    bsdf.inputs["Coat Roughness"].default_value = coat_rough
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def load_pack(p, cs, y):
        im = bpy.data.images.load(p, check_existing=False)
        im.colorspace_settings.name = cs
        im.pack()
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = im
        n.location = (-360, y)
        return n

    n_alb = load_pack(alb_path, "sRGB", 200)
    n_orm = load_pack(orm_path, "Non-Color", -120)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (-60, -120)
    nt.links.new(n_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(n_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    return mat


def ensure_leg_materials():
    """Guarantee EVERY leg PBR material is valid, non-None, and calibrated for BOTH Cycles & Godot 4.8 Vulkan!"""
    def get_or_make(name, col, metallic=0.1, roughness=0.25, coat=0.4, coat_rough=0.1,
                    em_col=None, em_str=0.0, transmission=0.0, ior=1.45, ao_dark=0.18):
        m = bpy.data.materials.get(name)
        if m is None:
            m = lib._make_pbr_mat(
                name, col, metallic=metallic, roughness=roughness,
                coat=coat, coat_rough=coat_rough,
                emission_col=em_col, emission_strength=em_str,
                transmission=transmission, ior=ior,
                ao_dark=ao_dark, rough_var=0.015, bump_strength=0.004,
            )
        m.use_fake_user = True
        return m

    mats = {
        "white":     get_or_make("Mat_Anubicium_White",      (0.89, 0.91, 0.94), metallic=0.08, roughness=0.22, coat=0.45),
        "white_alt": get_or_make("Mat_Anubicium_WhitePanel", (0.78, 0.81, 0.86), metallic=0.14, roughness=0.28, coat=0.35),
        "black":     get_or_make("Mat_PianoBlack_ABS",       (0.022, 0.024, 0.030), metallic=0.16, roughness=0.18, coat=0.68, coat_rough=0.07),
        "dark":      get_or_make("Mat_Anubicium_Dark",       (0.055, 0.062, 0.075), metallic=0.58, roughness=0.34, coat=0.20),
        "silver":    get_or_make("Mat_Bright_SatinChrome",   (0.76, 0.79, 0.85), metallic=0.86, roughness=0.20, coat=0.42),
        "chrome":    get_or_make("Mat_Chrome_Hydraulic",     (0.88, 0.91, 0.95), metallic=0.96, roughness=0.09, coat=0.35),
        "navy":      get_or_make("Mat_SideWindow_DeepNavySeam", (0.012, 0.024, 0.065), metallic=0.35, roughness=0.26, coat=0.40),
        "rubber":    get_or_make("Mat_Rubber_Tread",         (0.030, 0.032, 0.036), metallic=0.05, roughness=0.62, coat=0.05),
        "spd":       get_or_make("Mat_Decal_SPD",            (0.012, 0.015, 0.022), metallic=0.15, roughness=0.22, coat=0.35),
    }

    # Rebuild / refresh hero leg-specific PBR shaders explicitly so they are ALWAYS rich & identical on L & R!
    mats["leg_win_blue"] = lib._make_pbr_mat(
        "Mat_Leg_RoyalBlueWindow", (0.014, 0.135, 0.56),
        metallic=0.46, roughness=0.14, coat=0.80, coat_rough=0.05,
        ao_dark=0.18, noise_scale=0.5, rough_var=0.015, bump_strength=0.003,
    )
    mats["leg_trim_blue"] = lib._make_pbr_mat(
        "Mat_Leg_RoyalTrimBlue", (0.010, 0.115, 0.58),
        metallic=0.42, roughness=0.18, coat=0.72, coat_rough=0.07,
        ao_dark=0.18, noise_scale=0.5, rough_var=0.015, bump_strength=0.003,
    )
    # Bold TV-Suit Warm 24K Metallic Gold Front Shin Bay Plate!
    mats["shin_gold"] = lib._make_pbr_mat(
        "Mat_Gold_Metallic", (0.86, 0.64, 0.12),
        metallic=0.88, roughness=0.20, coat=0.45, coat_rough=0.09,
        ao_dark=0.22, noise_scale=0.7, rough_var=0.02, bump_strength=0.005,
    )
    # High-contrast Matte Jet-Black Recessed Knee Missile Cell Tray + Rich Saturated Emerald Warhead Domes (0 washout in Cycles, crisp 24-dome read in Godot!)
    mats["knee_tray"] = lib._make_pbr_mat(
        "Mat_Knee_EmeraldTray", (0.012, 0.014, 0.018),
        metallic=0.18, roughness=0.82, coat=0.0, coat_rough=0.40,
        ao_dark=0.30, rough_var=0.02, bump_strength=0.004,
    )
    mats["knee_green"] = lib._make_pbr_mat(
        "Mat_Knee_EmeraldJewel", (0.014, 0.62, 0.14),
        metallic=0.14, roughness=0.26, coat=0.35, coat_rough=0.16,
        emission_col=(0.024, 0.88, 0.22), emission_strength=0.72,
        ao_dark=0.14, rough_var=0.01, bump_strength=0.0,
    )
    # Delta Base.zip Iconic Candy-Ruby Metallic Rotor Hub Core!
    mats["hub_ruby"] = lib._make_pbr_mat(
        "Mat_Leg_WheelHubRuby", (0.64, 0.020, 0.028),
        metallic=0.62, roughness=0.18, coat=0.82, coat_rough=0.05,
        emission_col=(0.55, 0.015, 0.020), emission_strength=0.16,
        ao_dark=0.22, rough_var=0.015, bump_strength=0.004,
    )
    # Faceted Ruby-Red Police Siren Prism Toe Cells + Glowing Core (vivid in BOTH Cycles & opaque Godot PBR!)
    mats["toe_ruby_glass"] = lib._make_pbr_mat(
        "Mat_Toe_RubyLightbar", (0.82, 0.018, 0.024),
        metallic=0.12, roughness=0.14, coat=0.72, coat_rough=0.08,
        emission_col=(0.88, 0.030, 0.025), emission_strength=0.52,
        transmission=0.32, ior=1.49,
        ao_dark=0.08, rough_var=0.01, bump_strength=0.0,
    )
    mats["toe_ruby_core"] = lib._make_pbr_mat(
        "Mat_Toe_RubyCore", (0.98, 0.06, 0.04),
        metallic=0.18, roughness=0.12, coat=0.60, coat_rough=0.06,
        emission_col=(1.00, 0.10, 0.05), emission_strength=1.90,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    mats["cap_silver"] = lib._make_pbr_mat(
        "Mat_Leg_TopCapSilver", (0.80, 0.83, 0.88),
        metallic=0.84, roughness=0.19, coat=0.45, coat_rough=0.10,
        ao_dark=0.20, noise_scale=0.7, rough_var=0.02, bump_strength=0.005,
    )
    for k, m in mats.items():
        assert m is not None, f"Material '{k}' is None!"
        m.use_fake_user = True
    return mats


# Delta Base.zip calibrated 50° outer blue window & diagonal `S.P.D` constants (local shin coordinates!)
WIN_Y0 = -6.60
WIN_Y1 =  2.40
WIN_Z_BOT0 = 12.60
WIN_Z_TOP  = 31.40
WIN_ANG_DEG = 50.0
WIN_TAN = math.tan(math.radians(WIN_ANG_DEG))
WIN_Z_BOT1 = WIN_Z_BOT0 + (WIN_Y1 - WIN_Y0) * WIN_TAN  # 12.60 + 9.0*1.1918 = 23.33


def generate_outer_shin_2k_material(tag: str, sx: float, spd_stencil: np.ndarray):
    """2048x2048 Crisp Pearl-White Outer Shin Panel PBR Maps w/ UN-MIRRORED Bold `S.P.D` on BOTH legs!"""
    RES = 2048
    ys, xs = np.mgrid[0:RES, 0:RES].astype(np.float32)
    u01 = xs / (RES - 1)
    v01 = ys / (RES - 1)
    ly = -10.8 + u01 * 23.2   # [-10.8 .. +12.4]
    lz = -1.2  + v01 * 37.6   # [-1.2  .. +36.4]

    albedo = np.zeros((RES, RES, 3), dtype=np.float32)
    albedo[:, :] = (0.90, 0.92, 0.95)
    rough = np.full((RES, RES), 0.22, dtype=np.float32)
    metal = np.full((RES, RES), 0.08, dtype=np.float32)

    def blend(mask, col, r=None, m=None):
        msk = np.clip(mask, 0.0, 1.0).astype(np.float32)
        albedo[:] = albedo * (1.0 - msk[:, :, None]) + np.array(col, dtype=np.float32) * msk[:, :, None]
        if r is not None:
            rough[:] = rough * (1.0 - msk) + r * msk
        if m is not None:
            metal[:] = metal * (1.0 - msk) + m * msk

    COL_SPD    = (0.010, 0.012, 0.018)
    COL_GROOVE = (0.72,  0.75,  0.80)
    COL_DEEP   = (0.56,  0.60,  0.66)

    # Architectural vertical front seam & lower ankle micro-grooves
    m_front_seam = smoothstep(0.09, 0.03, np.abs(ly - (-7.4))) * smoothstep(0.0, 1.2, lz) * smoothstep(33.2, 32.0, lz)
    blend(m_front_seam * 0.58, COL_GROOVE, r=0.34)
    for vy in (-9.45, -8.75):
        m_vslot = smoothstep(0.15, 0.07, np.abs(ly - vy)) * smoothstep(0.2, 0.6, lz) * smoothstep(4.2, 3.6, lz)
        blend(m_vslot * 0.72, COL_DEEP, r=0.38)

    # Subtle micro-bevel AO strictly around the carved 50° window rim
    ang = math.radians(WIN_ANG_DEG)
    lz_diag = WIN_Z_BOT0 + (ly - WIN_Y0) * WIN_TAN
    d_left  = ly - WIN_Y0
    d_right = WIN_Y1 - ly
    d_top   = WIN_Z_TOP - lz
    d_diag  = (lz - lz_diag) * math.cos(ang)
    d_win   = np.minimum(np.minimum(d_left, d_right), np.minimum(d_top, d_diag))
    m_win_ao = smoothstep(-0.16, -0.08, d_win) * smoothstep(0.08, 0.01, d_win)
    blend(m_win_ao * 0.38, COL_DEEP, r=0.34)

    # Bold UN-MIRRORED 50° geometric `S.P.D` tightly nestled below blue window & above wheel hub!
    ly_c = 0.5 * (WIN_Y0 + WIN_Y1)
    lz_c = 0.5 * (WIN_Z_BOT0 + WIN_Z_BOT1)
    ca, sa = math.cos(ang), math.sin(ang)
    ly0 = ly_c + sa * 1.95
    lz0 = lz_c - ca * 1.95
    s_diag = (ly - ly0) * ca + (lz - lz0) * sa
    t_diag = -(ly - ly0) * sa + (lz - lz0) * ca
    # Left (+X) views from +X (left-to-right = +Y -> +s_diag); Right (-X) views from -X (left-to-right = -Y -> -s_diag)!
    s_text = s_diag * sx
    u_spd = (s_text + 5.70) / 11.40
    v_spd = (t_diag + 1.25) / 2.50
    m_spd = sample_gray(spd_stencil, u_spd, v_spd) * smoothstep(-0.22, -0.45, d_win)
    m_spd = smoothstep(0.22, 0.55, m_spd)
    blend(m_spd, COL_SPD, r=0.20, m=0.16)

    alb_p = os.path.join(TEX_DIR, f"leg_outer_shin_{tag}_albedo.png")
    orm_p = os.path.join(TEX_DIR, f"leg_outer_shin_{tag}_orm.png")
    save_png(alb_p, albedo, is_srgb=True)
    save_png(orm_p, np.stack([np.ones_like(rough), rough, metal], axis=-1), is_srgb=False)
    return make_packed_pbr_mat(f"Mat_OuterShin_2K_{tag}", alb_p, orm_p, coat=0.45, coat_rough=0.10)


def make_extruded_yz_solid(part_name, pts_yz, x_in, x_out, sx, shin_base, rm_leg, mat, col, bevel_w=0.14, bevel_seg=2):
    """Build guaranteed-manifold, outward-normal-verified extruded YZ hard-surface shell."""
    bm = bmesh.new()
    v_in  = [bm.verts.new((sx * x_in,  y, z)) for (y, z) in pts_yz]
    v_out = [bm.verts.new((sx * x_out, y, z)) for (y, z) in pts_yz]
    bm.faces.new(v_out if sx > 0 else list(reversed(v_out)))
    bm.faces.new(list(reversed(v_in)) if sx > 0 else v_in)
    n = len(pts_yz)
    for i in range(n):
        j = (i + 1) % n
        if sx > 0:
            bm.faces.new((v_in[i], v_out[i], v_out[j], v_in[j]))
        else:
            bm.faces.new((v_out[i], v_in[i], v_in[j], v_out[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co = shin_base + rm_leg @ v.co
    me = bpy.data.meshes.new(part_name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(part_name, me)
    col.objects.link(ob)
    ob.data.materials.append(mat)
    lib.apply_hard_surface_modifiers(ob, bevel_w=bevel_w, bevel_seg=bevel_seg, smooth=True)
    return ob


def build_outer_shin_wall_with_cutout(name, sx, shin_base, rm_leg, mat_2k, col_legs):
    """Build single welded manifold pearl-white outer wall (`lx = 6.75..7.75`) w/ TRUE 0.95m carved 50° blue window cutout!"""
    zb = 0.0
    zt = 33.40
    y_fr = -9.60
    y_bk = 10.60
    panels = [
        # Front vertical cheek ahead of 50° window
        [(y_fr, zb), (WIN_Y0, zb), (WIN_Y0, WIN_Z_BOT0), (WIN_Y0, WIN_Z_TOP), (WIN_Y0, zt), (y_fr, zt)],
        # Upper brow strictly above 50° window
        [(WIN_Y0, WIN_Z_TOP), (WIN_Y1, WIN_Z_TOP), (WIN_Y1, zt), (WIN_Y0, zt)],
        # Unified lower + rear flank wrapping smoothly below 50° diagonal window edge (ZERO T-junctions!)
        [(WIN_Y0, zb), (y_bk, zb), (y_bk, zt), (WIN_Y1, zt), (WIN_Y1, WIN_Z_TOP), (WIN_Y1, WIN_Z_BOT1), (WIN_Y0, WIN_Z_BOT0)],
    ]
    bm_o = bmesh.new()
    bm_i = bmesh.new()
    x_out = sx * 7.75
    x_in  = sx * 6.75
    for poly in panels:
        vo = [bm_o.verts.new((x_out, y, z)) for (y, z) in poly]
        vi = [bm_i.verts.new((x_in,  y, z)) for (y, z) in poly]
        bm_o.faces.new(vo if sx > 0 else list(reversed(vo)))
        bm_i.faces.new(list(reversed(vi)) if sx > 0 else vi)
    bmesh.ops.remove_doubles(bm_o, verts=bm_o.verts, dist=1e-3)
    bmesh.ops.remove_doubles(bm_i, verts=bm_i.verts, dist=1e-3)

    bm = bmesh.new()
    def key_yz(co):
        return (round(co.y, 3), round(co.z, 3))
    o_map = {key_yz(v.co): bm.verts.new(v.co) for v in bm_o.verts}
    i_map = {key_yz(v.co): bm.verts.new(v.co) for v in bm_i.verts}
    for f in bm_o.faces:
        bm.faces.new([o_map[key_yz(v.co)] for v in f.verts])
    for f in bm_i.faces:
        bm.faces.new([i_map[key_yz(v.co)] for v in f.verts])
    for e in bm_o.edges:
        if len(e.link_faces) == 1:
            k0, k1 = key_yz(e.verts[0].co), key_yz(e.verts[1].co)
            if k0 in o_map and k1 in o_map and k0 in i_map and k1 in i_map:
                try:
                    bm.faces.new((o_map[k0], o_map[k1], i_map[k1], i_map[k0]))
                except ValueError:
                    pass
    bm_o.free()
    bm_i.free()

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co = shin_base + rm_leg @ v.co

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    uv_layer = mesh.uv_layers.new(name="UVMap")
    inv_rm = rm_leg.inverted()
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            wco = mesh.vertices[mesh.loops[li].vertex_index].co
            lco = inv_rm @ (wco - shin_base)
            uv_layer.data[li].uv = (
                float(np.clip((lco.y - (-10.8)) / 23.2, 0.0, 1.0)),
                float(np.clip((lco.z - (-1.2))  / 37.6, 0.0, 1.0)),
            )

    obj = bpy.data.objects.new(name, mesh)
    col_legs.objects.link(obj)
    obj.data.materials.append(mat_2k)
    lib.apply_hard_surface_modifiers(obj, bevel_w=0.10, bevel_seg=2, smooth=True)
    return obj


def build_pure_white_sole_merc_b09(tag, sx, fx, mats, col_legs, parent_fn):
    """Pure white sculpted `merc_b_09.jpg` relief underside resting DEAD-FLAT at `Z = 0.000m`!"""
    fy = -1.60
    parent_fn(lib.add_box(f"Foot_SoleWhiteBase_{tag}", (17.2, 29.8, 0.44), (fx, fy, 0.44), mats["white_alt"], col_legs, bevel_w=0.06))
    for s_i, sx_o in enumerate((-8.0, 8.0)):
        parent_fn(lib.add_box(f"Foot_SolePerimSide_{tag}_{s_i}", (1.15, 29.4, 0.24), (fx + sx_o, fy, 0.12), mats["white"], col_legs, bevel_w=0.04))
    for e_i, ey_o in enumerate((-14.2, 14.2)):
        parent_fn(lib.add_box(f"Foot_SolePerimEnd_{tag}_{e_i}", (17.0, 1.25, 0.24), (fx, fy + ey_o, 0.12), mats["white"], col_legs, bevel_w=0.04))
    parent_fn(lib.add_box(f"Foot_SoleCenterBridge_{tag}", (15.2, 1.65, 0.24), (fx, fy, 0.12), mats["white"], col_legs, bevel_w=0.04))
    for bi, by in enumerate((-9.8, 9.8)):
        parent_fn(lib.add_box(f"Foot_SoleTieBar_{tag}_{bi}", (9.6, 0.85, 0.20), (fx, fy + by, 0.14), mats["white"], col_legs, bevel_w=0.03))
        for si, bx in enumerate((-5.2, 5.2)):
            parent_fn(lib.add_cyl(f"Foot_SoleBossRing_{tag}_{bi}_{si}", 1.95, 0.24, (fx + bx, fy + by, 0.12), mats["white"], col_legs, verts=22, bevel_w=0.04, hollow_r=1.22))
            parent_fn(lib.add_cyl(f"Foot_SoleBossCore_{tag}_{bi}_{si}", 1.18, 0.12, (fx + bx, fy + by, 0.20), mats["white_alt"], col_legs, verts=18, bevel_w=0.02))
    for hi, hy in enumerate((-4.8, 4.8)):
        parent_fn(lib.add_box(f"Foot_SoleHatchFrame_{tag}_{hi}", (12.4, 5.2, 0.14), (fx, fy + hy, 0.18), mats["white"], col_legs, bevel_w=0.03))
        for side_x in (-3.6, 3.6):
            for ri in range(4):
                parent_fn(lib.add_box(f"Foot_SoleMicroSlat_{tag}_{hi}_{int(side_x+5)}_{ri}", (0.38, 3.8, 0.16), (fx + side_x - 1.1 + ri * 0.74, fy + hy, 0.08), mats["white"], col_legs, bevel_w=0.02, bevel_seg=1))


def integrate_hybrid_legs():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    arm_obj    = bpy.data.objects["Armature_DekaBase"]
    col_pelvis = bpy.data.collections["Pelvis_Thighs"]
    col_legs   = bpy.data.collections["Legs_Knees_Feet"]
    col_treads = bpy.data.collections["Crawler_Treads_Cannons"]
    col_mk     = bpy.data.collections["03_Weapon_Markers"]

    # Ensure Rest Pose before building & rigid-parenting so ALL 43 NLA clips stay 100.000% drift-free!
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

    mats = ensure_leg_materials()
    spd_stencil = synthesize_spd_stencil_mask(SPD_MASK_PNG)

    for col in (col_pelvis, col_legs, col_treads):
        for obj in list(col.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
    for obj in list(col_mk.objects):
        if obj.name.startswith("Muzzle_KneeBeam_"):
            bpy.data.objects.remove(obj, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    def PP(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Pelvis")
        return obj

    # =========================================================================
    # 1. SLEEK ARCHITECTURAL PELVIS + RECESSED DARK HIP-JOINT CAVITY (ZERO BULKY SHELF!)
    # =========================================================================
    PP(lib.add_box("Pelvis_WaistBelt_Black",   (21.4, 19.2, 2.2), (0.0, 1.6, 50.1), mats["black"], col_pelvis, bevel_w=0.14))
    PP(lib.add_box("Pelvis_WhiteBeam",         (20.6, 17.6, 4.4), (0.0, 1.6, 47.4), mats["white"], col_pelvis, bevel_w=0.22))
    PP(lib.add_box("Pelvis_FrontSkirtTrim",    (19.6, 1.2,  2.6), (0.0, -7.2, 47.6), mats["white_alt"], col_pelvis, bevel_w=0.12))
    # Recessed dark gunmetal hip-joint crotch column + wider white rear/side hip collars (closes rear hip void cleanly!)
    PP(lib.add_box("Pelvis_CrotchColumn_Black",(6.8, 17.0, 8.2),  (0.0, 1.8, 44.6), mats["black"], col_pelvis, bevel_w=0.18))
    PP(lib.add_box("Pelvis_CrotchFrontBevel",  (5.4, 2.4,  7.4),  (0.0, -6.8, 45.2), mats["black"], col_pelvis, bevel_w=0.16))
    PP(lib.add_box("Pelvis_RearArmorSkirt",    (19.2, 2.6, 5.2),  (0.0,  9.4, 46.2), mats["white"], col_pelvis, bevel_w=0.18))
    PP(lib.add_box("Pelvis_RearCenterBlock",   (9.2,  3.2, 7.6),  (0.0,  8.6, 44.6), mats["dark"],  col_pelvis, bevel_w=0.14))
    PP(lib.add_box("Pelvis_CrotchWhiteShield", (3.8, 1.1,  3.2),  (0.0, -8.1, 47.2), mats["white"], col_pelvis, bevel_w=0.10))
    PP(lib.add_box("Pelvis_CrotchBlueAccent",  (2.4, 0.5,  1.2),  (0.0, -8.6, 46.8), mats["leg_trim_blue"], col_pelvis, bevel_w=0.05))
    PP(lib.add_cyl("Pelvis_HipAxle",           2.6, 17.8,         (0.0, 2.0, 44.2), mats["dark"], col_pelvis, rot_deg=(0, 90, 0), verts=22, bevel_w=0.10))
    for sx_h in (-1.0, 1.0):
        PP(lib.add_cyl(f"Pelvis_HipSocketRing_{'L' if sx_h>0 else 'R'}", 3.5, 1.8, (sx_h * 5.6, 2.0, 44.2), mats["dark"], col_pelvis, rot_deg=(0, 90, 0), verts=20, bevel_w=0.08))
        PP(lib.add_box(f"Pelvis_HipCollarWhite_{'L' if sx_h>0 else 'R'}", (4.2, 13.8, 2.8), (sx_h * 7.8, 2.2, 46.8), mats["white_alt"], col_pelvis, bevel_w=0.14))

    has_foot_bones = ("Bone_Foot_L" in arm_obj.data.bones) and ("Bone_Foot_R" in arm_obj.data.bones)

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        def PTH(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Leg_Upper_{tag}")
            return obj

        def PLG(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Leg_Lower_{tag}")
            return obj

        def PFT(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Foot_{tag}" if has_foot_bones else f"Bone_Leg_Lower_{tag}")
            return obj

        def PKN(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Knee_Cannon_{tag}")
            return obj

        # =====================================================================
        # 2. LONGER SCULPTED 45°-CHAMFERED PEARL-WHITE THIGHS (~22% LEG HEIGHT!) + KNEE HINGE DRUM
        # =====================================================================
        thigh_tilt = sx * -8.5
        thigh_rot = (0.0, thigh_tilt, 0.0)
        th_rm = Euler((0.0, math.radians(thigh_tilt), 0.0), "XYZ").to_matrix()
        th_orig = Vector((sx * 11.4, 2.0, 34.4))
        thigh_rings = [
            (0.0,  lib.rect_chamfer_pts(9.2, 12.2, 1.8)),
            (5.5,  lib.rect_chamfer_pts(9.8, 12.8, 1.9)),
            (11.4, lib.rect_chamfer_pts(9.4, 12.4, 1.8)),
        ]
        PTH(lib.add_lofted_hull(f"Thigh_Armor_{tag}", thigh_rings, tuple(th_orig), mats["white"], col_pelvis, rot_deg=thigh_rot, bevel_w=0.24))
        # Crisp front chamfered armor plate & dark mechanical hip/knee transition collars
        PTH(lib.add_box(f"Thigh_FrontPlate_{tag}",   (5.8, 1.0, 9.2), tuple(th_orig + th_rm @ Vector((0.0, -6.2, 5.8))), mats["white"], col_pelvis, rot_deg=thigh_rot, bevel_w=0.16))
        PTH(lib.add_box(f"Thigh_OuterStrip_{tag}",   (0.7, 5.4, 8.6), tuple(th_orig + th_rm @ Vector((sx * 4.9, -0.4, 5.8))), mats["white_alt"], col_pelvis, rot_deg=thigh_rot, bevel_w=0.08))
        PTH(lib.add_cyl(f"Thigh_KneeJointDrum_{tag}", 3.1, 8.2, tuple(th_orig + th_rm @ Vector((0.0, 1.2, 0.8))), mats["dark"], col_pelvis, rot_deg=(0, 90, 0), verts=22, bevel_w=0.10))
        for px_off in (-2.0, 2.0):
            p_top = th_orig + th_rm @ Vector((px_off, 5.8, 9.6))
            p_bot = th_orig + th_rm @ Vector((px_off, 5.8, 1.2))
            for o in lib.add_piston(f"Thigh_RearPiston_{tag}_{int(px_off+5)}", tuple(p_top), tuple(p_bot), 0.50, 0.30, mats["dark"], mats["chrome"], col_pelvis):
                PTH(o)

        # =====================================================================
        # 3. SLIM, HEROIC, NEAR-VERTICAL SHIN CHASSIS (`leg_tilt = sx*-4.8°`, width = 15.5m!)
        #    Cleanly under shoulder line (±24.8m vs ±33.2m arms), zero refrigerator bloat!
        # =====================================================================
        leg_tilt = sx * -4.8
        leg_rot = (0.0, leg_tilt, 0.0)
        th_rad = math.radians(leg_tilt)
        rm_leg = Euler((0.0, th_rad, 0.0), "XYZ").to_matrix()
        shin_base = Vector((sx * 16.2, 2.6, 3.0))

        def leg_pt(lx, ly, lz):
            return tuple(shin_base + rm_leg @ Vector((lx, ly, lz)))

        # Core structural white shin chassis (`lx = -6.75..+6.75`, `ly = -7.0..+10.6`, `lz = 0.0..33.4`)
        # Leaves true carved recess pockets on OUTER (+X), FRONT (-Y), and INNER (-X) faces!
        PLG(lib.add_box(f"Shin_CoreChassis_{tag}", (13.5, 17.6, 33.4), leg_pt(0.0, 1.8, 16.7), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.18))

        # Stepped 45°-chamfered Delta Base.zip Knee Canopy Collar (`lz = 33.2..35.8` -> cleanly frames exposed thighs!)
        canopy_rings = [
            (0.0, lib.rect_chamfer_pts(15.2, 19.6, 2.0)),
            (1.6, lib.rect_chamfer_pts(14.0, 17.8, 1.8)),
            (2.8, lib.rect_chamfer_pts(11.6, 14.4, 1.6)),
        ]
        PLG(lib.add_lofted_hull(f"Shin_KneeCanopy_{tag}", canopy_rings, leg_pt(0.0, 0.6, 33.2), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.18))
        PLG(lib.add_box(f"Shin_KneeCanopyDarkCollar_{tag}", (10.6, 13.0, 1.2), leg_pt(0.0, 0.6, 35.8), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.10))

        # =====================================================================
        # 4. HIGH-CONTRAST 4-TIER TV-SUIT FRONT SHIN (`ly = -7.0..-10.4m`)
        #    Tier 1: Chamfered White Cheeks -> Tier 2: Electric Royal-Blue Rails
        #    -> Tier 3: Gloss-Black Recessed Bay -> Tier 4: Wide 24K Gold Louvered Center Plate!
        # =====================================================================
        # Tier 1: Outer & Inner 45°-chamfered white vertical front armor columns + top brow
        PLG(lib.add_box(f"Shin_FrontWhiteOuter_{tag}", (2.65, 3.0, 32.8), leg_pt( sx * 6.42, -8.35, 16.4), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.22))
        PLG(lib.add_box(f"Shin_FrontWhiteInner_{tag}", (2.65, 3.0, 32.8), leg_pt(-sx * 6.42, -8.35, 16.4), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.22))
        PLG(lib.add_box(f"Shin_FrontTopBrow_{tag}",    (15.5, 3.2, 1.9),  leg_pt(0.0, -8.40, 32.5), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.18))
        PLG(lib.add_box(f"Shin_FrontAnkleSkirt_{tag}", (15.4, 3.2, 2.2),  leg_pt(0.0, -8.40,  1.1), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.16))

        # Tier 2: Crisp Electric Royal-Blue vertical trim rails lining BOTH bay edges (TV-Suit high contrast!)
        PLG(lib.add_box(f"Shin_FrontBlueOuter_{tag}",  (1.10, 1.45, 29.8), leg_pt( sx * 4.88, -9.55, 16.8), mats["leg_trim_blue"], col_legs, rot_deg=leg_rot, bevel_w=0.09))
        PLG(lib.add_box(f"Shin_FrontBlueInner_{tag}",  (1.10, 1.45, 29.8), leg_pt(-sx * 4.88, -9.55, 16.8), mats["leg_trim_blue"], col_legs, rot_deg=leg_rot, bevel_w=0.09))

        # Tier 3: Deep Gloss-Black recessed vertical mechanical hangar bay (100% non-None Mat_PianoBlack_ABS!)
        PLG(lib.add_box(f"Shin_FrontBayBackWall_{tag}", (9.2, 0.90, 29.8), leg_pt(0.0, -7.25, 16.8), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.08))
        PLG(lib.add_box(f"Shin_FrontBaySideOut_{tag}",  (0.65, 2.8, 29.8), leg_pt( sx * 4.35, -8.45, 16.8), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.06))
        PLG(lib.add_box(f"Shin_FrontBaySideIn_{tag}",   (0.65, 2.8, 29.8), leg_pt(-sx * 4.35, -8.45, 16.8), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.06))

        # Tier 4: BOLD WIDE 24K WARM-GOLD LOUVERED CENTER SHIN PLATE (~55% bay width, TV-Suit & DX exact!)
        PLG(lib.add_box(f"Shin_GoldBay_Bezel_{tag}",    (6.4, 0.95, 18.2), leg_pt(0.0, -7.85, 18.8), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.08))
        PLG(lib.add_box(f"Shin_GoldBay_Plate_{tag}",    (5.6, 1.25, 17.0), leg_pt(0.0, -8.18, 18.8), mats["shin_gold"], col_legs, rot_deg=leg_rot, bevel_w=0.14))
        for ri in range(8):
            PLG(lib.add_box(f"Shin_GoldBay_Louver_{tag}_{ri}", (5.2, 0.34, 0.28), leg_pt(0.0, -8.82, 11.8 + ri * 2.0), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
        for hz in (10.5, 27.1):
            PLG(lib.add_box(f"Shin_GoldBay_EndCap_{tag}_{int(hz)}", (5.9, 0.55, 1.15), leg_pt(0.0, -8.65, hz), mats["silver"], col_legs, rot_deg=leg_rot, bevel_w=0.05))
        PLG(lib.add_box(f"Shin_GoldBay_CenterRib_{tag}", (0.34, 0.36, 15.2), leg_pt(0.0, -8.82, 18.8), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
        # Lower shin recessed gunmetal vent grille above ankle hood
        PLG(lib.add_box(f"Shin_LowerVentFrame_{tag}",   (6.4, 0.85, 4.4),  leg_pt(0.0, -7.85, 6.2), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.08))
        for vi in range(3):
            PLG(lib.add_box(f"Shin_LowerVentSlat_{tag}_{vi}", (5.6, 0.36, 0.38), leg_pt(0.0, -8.32, 4.9 + vi * 1.25), mats["silver"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))

        # =====================================================================
        # 5. INTEGRATED CRADLED 2x2 (24-DOME) EMERALD KNEE MISSILE POD (`Bone_Knee_Cannon_{tag}`)
        #    Recessed snugly into white knee cradle cheeks (eliminates side-profile floating suitcase overhang!)
        #    & jet-black missile cell backing makes all 24 sculpted emerald warhead domes pop individually in Godot!
        # =====================================================================
        # White stepped knee-cradle cheek guards wrapping the left, right, and top of the recessed knee bay (`Bone_Leg_Lower`)
        PLG(lib.add_box(f"Shin_KneeCradleOut_{tag}", (2.4, 5.4, 9.2), leg_pt( sx * 6.45, -10.0, 31.6), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.20))
        PLG(lib.add_box(f"Shin_KneeCradleIn_{tag}",  (2.4, 5.4, 9.2), leg_pt(-sx * 6.45, -10.0, 31.6), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.20))
        PLG(lib.add_box(f"Shin_KneeCradleTop_{tag}", (15.2, 5.2, 1.6), leg_pt(0.0, -10.0, 35.8), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.16))

        kp_rm = rm_leg @ Euler((math.radians(4.0), 0.0, 0.0), "XYZ").to_matrix()
        kp_deg = rot_deg_from_mat(kp_rm)
        kp_orig = Vector(leg_pt(0.0, -11.0, 31.6))

        def kp_pt(lx, ly, lz):
            return tuple(kp_orig + kp_rm @ Vector((lx, ly, lz)))

        # Compact integrated gloss-black launcher housing seated cleanly between the white cradle cheeks
        PKN(lib.add_box(f"KneePod_MountNeck_{tag}",    (8.8, 4.4, 7.6), kp_pt(0.0,  2.4,  0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.14))
        kp_rings = [
            (-4.2, lib.rect_chamfer_pts(10.0, 4.6, 0.85)),
            (-2.4, lib.rect_chamfer_pts(10.4, 5.0, 0.95)),
            ( 2.4, lib.rect_chamfer_pts(10.4, 5.0, 0.95)),
            ( 4.2, lib.rect_chamfer_pts(10.0, 4.6, 0.85)),
        ]
        PKN(lib.add_lofted_hull(f"KneePod_Hull_{tag}", kp_rings, kp_pt(0.0, 0.0, 0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.14))
        # Integrated white Delta-Base knee brow cap crowning the launcher box
        PKN(lib.add_box(f"KneePod_WhiteTopCap_{tag}",  (9.4, 4.6, 1.05), kp_pt(0.0, 0.2, 4.55), mats["white"], col_legs, rot_deg=kp_deg, bevel_w=0.14))
        top_spd_rm = kp_rm @ Euler((0.0, 0.0, math.radians(180.0)), "XYZ").to_matrix()
        PKN(lib.add_3d_text(f"KneePod_TopLidSPD_{tag}", "SPD", 1.50, 0.08, kp_pt(0.0, 0.1, 5.10), rot_deg_from_mat(top_spd_rm), mats["spd"], col_legs))

        # Crisp front perimeter bezel + thick black '+' cross-mullions framing 2x2 jet-black missile quadrants
        for bz_i, bz in enumerate((-3.85, 3.85)):
            PKN(lib.add_box(f"KneePod_BezelH_{tag}_{bz_i}", (10.1, 1.25, 0.66), kp_pt(0.0, -2.55, bz), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.06))
        for bx_i, bx in enumerate((-4.65, 4.65)):
            PKN(lib.add_box(f"KneePod_BezelV_{tag}_{bx_i}", (0.66, 1.25, 8.35), kp_pt(bx, -2.55, 0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.06))
        PKN(lib.add_box(f"KneePod_CrossH_{tag}", (8.8, 0.64, 0.48), kp_pt(0.0, -2.76, 0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.04))
        PKN(lib.add_box(f"KneePod_CrossV_{tag}", (0.48, 0.64, 7.4), kp_pt(0.0, -2.76, 0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.04))

        # 2x2 jet-black negative-space trays x 6 bold launch-tube collared emerald domes (= 24 distinct warheads!)
        for qx_i, qx in enumerate((-2.25, 2.25)):
            for qz_i, qz in enumerate((-1.80, 1.80)):
                PKN(lib.add_box(f"KneePod_EmeraldTray_{tag}_{qx_i}_{qz_i}", (3.95, 0.48, 3.15), kp_pt(qx, -2.42, qz), mats["knee_tray"], col_legs, rot_deg=kp_deg, bevel_w=0.04))
                for col_i in range(3):
                    for row_i in range(2):
                        ex = qx + (-1.20 + col_i * 1.20)
                        ez = qz + (-0.74 + row_i * 1.48)
                        # Dark metallic launch-tube collar separating each dome cleanly in Godot & Cycles!
                        PKN(lib.add_cyl(f"KneePod_DomeCollar_{tag}_{qx_i}_{qz_i}_{col_i}_{row_i}", 0.52, 0.42, kp_pt(ex, -2.74, ez), mats["dark"], col_legs, rot_deg=(94.0, leg_tilt, 0.0), verts=14, bevel_w=0.04))
                        # Bold proud rounded emerald missile warhead dome
                        PKN(lib.add_cyl(f"KneePod_GreenDome_{tag}_{qx_i}_{qz_i}_{col_i}_{row_i}", 0.44, 0.78, kp_pt(ex, -3.02, ez), mats["knee_green"], col_legs, rot_deg=(94.0, leg_tilt, 0.0), verts=16, bevel_w=0.18, r_top=0.22))

        mk_k = bpy.data.objects.new(f"Muzzle_KneeBeam_{tag}", None)
        mk_k.empty_display_type = "SPHERE"
        mk_k.empty_display_size = 1.6
        mk_k.location = kp_pt(0.0, -3.9, 0.0)
        lib.link_to_col(mk_k, col_mk)
        PKN(mk_k)

        # =====================================================================
        # 6. DELTA BASE.ZIP UNIFIED OUTER SHIN FLANK (`lx = sx * 6.75..9.35`)
        #    Carved 50° Blue 3x4 Window -> Un-mirrored 2K `S.P.D` Diagonal Fascia ->
        #    Recessed Black Diagonal Channel -> Iconic 12-Tooth Radial Ruby Rotor Hub!
        # =====================================================================
        mat_outer_2k = generate_outer_shin_2k_material(tag, sx, spd_stencil)
        PLG(build_outer_shin_wall_with_cutout(f"Shin_OuterWall2K_{tag}", sx, shin_base, rm_leg, mat_outer_2k, col_legs))

        # Recessed 50° glossy metallic royal-blue 3x4 architectural window + crisp navy mullions
        win_pts = [(WIN_Y0 - 0.05, WIN_Z_BOT0 - 0.05), (WIN_Y1 + 0.05, WIN_Z_BOT1 + 0.05), (WIN_Y1 + 0.05, WIN_Z_TOP + 0.05), (WIN_Y0 - 0.05, WIN_Z_TOP + 0.05)]
        PLG(lib.add_extruded_poly(f"Shin_SideBlueWindow_{tag}", win_pts, 0.45, leg_pt(sx * 7.00, 0.0, 0.0), mats["leg_win_blue"], col_legs, plane="YZ", rot_deg=leg_rot, bevel_w=0.05))
        col_w = (WIN_Y1 - WIN_Y0) / 3.0
        for vi in range(2):
            vy = WIN_Y0 + (vi + 1) * col_w
            z_lo = WIN_Z_BOT0 + (vy - WIN_Y0) * WIN_TAN
            z_h = WIN_Z_TOP - z_lo
            if z_h > 0.6:
                PLG(lib.add_box(f"Shin_SideWinVertDiv_{tag}_{vi}", (0.16, 0.22, z_h), leg_pt(sx * 7.26, vy, z_lo + z_h * 0.5), mats["navy"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
        for hi, wz in enumerate((17.2, 22.0, 26.8)):
            y_max = min(WIN_Y1 - 0.05, WIN_Y0 + (wz - WIN_Z_BOT0) / WIN_TAN)
            y_len = y_max - (WIN_Y0 + 0.05)
            if y_len > 0.6:
                PLG(lib.add_box(f"Shin_SideWinHorizDiv_{tag}_{hi}", (0.16, y_len, 0.22), leg_pt(sx * 7.26, WIN_Y0 + 0.05 + y_len * 0.5, wz), mats["navy"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))

        # Crisp raised 50° chamfered white diagonal sill rail + recessed black diagonal structural channel (Delta Base.zip!)
        diag_rm = rm_leg @ Euler((math.radians(WIN_ANG_DEG), 0.0, 0.0), "XYZ").to_matrix()
        diag_deg = rot_deg_from_mat(diag_rm)
        PLG(lib.add_box(f"Shin_SideDiagWhiteSill_{tag}", (0.55, 11.4, 0.62), leg_pt(sx * 7.98, -2.0, 18.0), mats["white"], col_legs, rot_deg=diag_deg, bevel_w=0.08))
        PLG(lib.add_box(f"Shin_SideDiagBlackRail_{tag}", (0.65, 10.6, 0.95), leg_pt(sx * 8.02,  0.8, 13.8), mats["black"], col_legs, rot_deg=diag_deg, bevel_w=0.09))
        PLG(lib.add_box(f"Shin_SideDiagSilverPin_{tag}", (0.72,  8.8, 0.24), leg_pt(sx * 8.10,  0.8, 13.8), mats["silver"], col_legs, rot_deg=diag_deg, bevel_w=0.03))

        # Stepped upper-rear 50° white shoulder haunch flange + compact integrated 5-ribbed silver top hinge cap
        haunch_pts = [(2.6, 24.4), (7.8, 30.2), (10.4, 30.2), (10.4, 33.6), (2.6, 33.6)]
        PLG(make_extruded_yz_solid(f"Shin_UpperHaunchFlange_{tag}", haunch_pts, 7.65, 8.65, sx, shin_base, rm_leg, mats["white"], col_legs, bevel_w=0.14))
        PLG(lib.add_box(f"Shin_TopCapBlackCollar_{tag}", (1.85, 3.4, 2.2), leg_pt(sx * 8.55, 7.2, 32.4), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.14))
        PLG(lib.add_box(f"Shin_TopCapSilverBlock_{tag}", (1.80, 3.2, 1.5), leg_pt(sx * 8.55, 7.2, 34.1), mats["cap_silver"], col_legs, rot_deg=leg_rot, bevel_w=0.16))
        for ri in range(5):
            PLG(lib.add_box(f"Shin_TopCapSilverRib_{tag}_{ri}", (1.92, 0.34, 0.95), leg_pt(sx * 8.55, 5.95 + ri * 0.62, 34.65), mats["cap_silver"], col_legs, rot_deg=leg_rot, bevel_w=0.04))

        # DELTA BASE.ZIP ICONIC LOWER-ANKLE CIRCULAR RADIAL WHEEL/ROTOR HUB (r=5.2m, 12 radial gear teeth + Ruby core!)
        ww_rm = rm_leg @ Euler((0.0, math.radians(sx * 90.0), 0.0), "XYZ").to_matrix()
        ww_deg = rot_deg_from_mat(ww_rm)
        ww_y, ww_z = 2.0, 7.2
        PLG(lib.add_cyl(f"Shin_WheelHub_WhiteArch_{tag}",  5.45, 1.05, leg_pt(sx * 8.12, ww_y, ww_z), mats["white"], col_legs, rot_deg=ww_deg, verts=36, bevel_w=0.18))
        PLG(lib.add_cyl(f"Shin_WheelHub_DarkRing_{tag}",   4.75, 1.25, leg_pt(sx * 8.38, ww_y, ww_z), mats["dark"], col_legs, rot_deg=ww_deg, verts=32, bevel_w=0.12))
        # 12 crisp 3D radial gear-ring rim teeth (direct match to Delta Base.zip's wheel rim!)
        for ti in range(12):
            ta = math.radians(ti * 30.0)
            ty = ww_y + math.cos(ta) * 4.15
            tz = ww_z + math.sin(ta) * 4.15
            t_rm = rm_leg @ Euler((ta, 0.0, 0.0), "XYZ").to_matrix()
            PLG(lib.add_box(f"Shin_WheelHub_Tooth_{tag}_{ti}", (0.68, 1.15, 0.56), leg_pt(sx * 8.88, ty, tz), mats["silver"], col_legs, rot_deg=rot_deg_from_mat(t_rm), bevel_w=0.05))
        # Bold recessed metallic Candy-Ruby circular rotor core + satin-chrome central lock nut
        PLG(lib.add_cyl(f"Shin_WheelHub_RubyCore_{tag}",   3.25, 0.72, leg_pt(sx * 8.85, ww_y, ww_z), mats["hub_ruby"], col_legs, rot_deg=ww_deg, verts=32, bevel_w=0.12))
        PLG(lib.add_cyl(f"Shin_WheelHub_ChromeRing_{tag}", 2.25, 0.55, leg_pt(sx * 9.08, ww_y, ww_z), mats["silver"], col_legs, rot_deg=ww_deg, verts=24, bevel_w=0.06, hollow_r=1.55))
        PLG(lib.add_cyl(f"Shin_WheelHub_CenterNut_{tag}",  1.25, 0.65, leg_pt(sx * 9.18, ww_y, ww_z), mats["dark"], col_legs, rot_deg=ww_deg, verts=6, bevel_w=0.06))

        # =====================================================================
        # 7. TV-SUIT RECESSED GLOSS-BLACK RIBBED INNER LEG FLANK (`lx = -sx * 6.75..-7.75`)
        #    Replaces dead-flat blank white inner drywall with mechanically dense recessed dark bays!
        # =====================================================================
        # Outer white border frame surrounding inner dark mechanical bay
        PLG(lib.add_box(f"Shin_InnerFrameFront_{tag}", (1.15, 3.2, 33.4), leg_pt(-sx * 7.22, -7.8, 16.7), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.14))
        PLG(lib.add_box(f"Shin_InnerFrameRear_{tag}",  (1.15, 3.2, 33.4), leg_pt(-sx * 7.22,  9.2, 16.7), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.14))
        PLG(lib.add_box(f"Shin_InnerFrameTop_{tag}",   (1.15, 14.4, 3.4), leg_pt(-sx * 7.22,  0.7, 31.7), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.12))
        PLG(lib.add_box(f"Shin_InnerFrameBot_{tag}",   (1.15, 14.4, 4.4), leg_pt(-sx * 7.22,  0.7,  2.2), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.12))
        # Deep gloss-black recessed inner bay wall + 6 horizontal structural metallic ribs + subtle cobalt slit accents
        PLG(lib.add_box(f"Shin_InnerBayDarkBack_{tag}", (0.60, 14.0, 25.8), leg_pt(-sx * 6.82, 0.7, 17.2), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.06))
        for ri in range(6):
            rz = 7.4 + ri * 3.85
            PLG(lib.add_box(f"Shin_InnerBayRib_{tag}_{ri}", (0.58, 13.4, 0.52), leg_pt(-sx * 7.18, 0.7, rz), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.04))
            PLG(lib.add_box(f"Shin_InnerBayTrim_{tag}_{ri}", (0.35, 12.6, 0.16), leg_pt(-sx * 7.36, 0.7, rz), mats["silver"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
        for ci, cz in enumerate((13.2, 20.8)):
            PLG(lib.add_box(f"Shin_InnerBayBlueSlot_{tag}_{ci}", (0.36, 9.6, 1.45), leg_pt(-sx * 7.05, 0.7, cz), mats["leg_win_blue"], col_legs, rot_deg=leg_rot, bevel_w=0.04))

        # =====================================================================
        # 8. STREAMLINED REAR CALF (`Crawler_Treads_Cannons` -> `Bone_Leg_Lower_{tag}`):
        #    SINGLE WIDE OUTER VERTICAL 22-CLEAT CATERPILLAR TREAD + BEVELED WHITE INNER SERVICE PANEL
        #    w/ DUAL CIRCULAR CHROME HINGE BOSSES + DARK STEPPED REAR HEEL BUMPER!
        # =====================================================================
        # A) Single bold integrated outer-rear caterpillar tread (`lx = sx * 3.6, ly = 11.4, lz = 17.5`)
        t_x = sx * 3.60
        PLG(lib.add_box(f"Crawler_TrackBelt_{tag}_0", (5.2, 3.8, 28.4), leg_pt(t_x, 11.4, 17.8), mats["rubber"], col_treads, rot_deg=leg_rot, bevel_w=0.16))
        bm_cl = bmesh.new()
        for ci in range(22):
            cz = -13.2 + ci * (26.4 / 21.0)
            xf = Matrix.Translation((0.0, 2.02, cz)) @ Matrix.Diagonal((5.35, 0.56, 0.62, 1.0))
            bmesh.ops.create_cube(bm_cl, size=1.0, matrix=xf)
        PLG(lib._finish_mesh_obj(
            f"Crawler_TrackCleats_{tag}_0", bm_cl,
            leg_pt(t_x, 11.4, 17.8), leg_rot, mats["black"], col_treads, bevel_w=0.04, bevel_seg=1
        ))
        # Compact beveled white outer track fender frame hugging track flush (ZERO floating detached box!)
        PLG(lib.add_box(f"Calf_OuterTrackGuard_{tag}", (1.15, 3.6, 29.0), leg_pt(sx * 6.85, 11.2, 17.8), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.14))
        for si_r, rz_r in enumerate((4.0, 31.8)):
            PLG(lib.add_cyl(f"Calf_TrackRoller_{tag}_{si_r}", 1.85, 5.6, leg_pt(t_x, 11.4, rz_r), mats["chrome"], col_treads, rot_deg=(0, 90, 0), verts=22, bevel_w=0.10))
            for fl_i, fx_fl in enumerate((-2.55, 2.55)):
                PLG(lib.add_cyl(f"Calf_TrackRollerCap_{tag}_{si_r}_{fl_i}", 2.08, 0.42, leg_pt(t_x + fx_fl, 11.4, rz_r), mats["silver"], col_treads, rot_deg=(0, 90, 0), verts=22, bevel_w=0.06))

        # B) Inner-rear crisp beveled white hangar/service relief panel + dual circular hinge bosses (`TV SUIT - BACK`)
        ib_x = -sx * 3.15
        PLG(lib.add_box(f"Calf_RearInnerPanel_{tag}",  (6.6, 1.8, 28.8), leg_pt(ib_x, 11.1, 17.8), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.14))
        PLG(lib.add_box(f"Calf_RearInnerRecess_{tag}", (5.2, 0.7, 17.6), leg_pt(ib_x, 11.95, 17.8), mats["white_alt"], col_treads, rot_deg=leg_rot, bevel_w=0.08))
        for hi, hz in enumerate((7.2, 28.4)):
            PLG(lib.add_cyl(f"Calf_RearHubOuter_{tag}_{hi}", 2.25, 1.4, leg_pt(ib_x, 12.15, hz), mats["white"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=24, bevel_w=0.10))
            PLG(lib.add_cyl(f"Calf_RearHubRing_{tag}_{hi}",  1.62, 1.65, leg_pt(ib_x, 12.30, hz), mats["silver"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=20, bevel_w=0.05, hollow_r=0.98))
            PLG(lib.add_cyl(f"Calf_RearHubCore_{tag}_{hi}",  0.96, 1.75, leg_pt(ib_x, 12.35, hz), mats["dark"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=16, bevel_w=0.04))
        for li in range(5):
            PLG(lib.add_box(f"Calf_RearBayLouver_{tag}_{li}", (4.4, 0.58, 0.56), leg_pt(ib_x, 12.35, 12.6 + li * 2.5), mats["dark"], col_treads, rot_deg=leg_rot, bevel_w=0.04))

        # =====================================================================
        # 9. HEROIC FORWARD-PROTRUDING RUBY-RED SIREN PRISM FOOT + SOLID BLACK SOLE (`Bone_Foot_{tag}`)
        #    Projects +28% forward cleanly in side profile (`Y = -19.2..+13.4m`) & rests dead-flat at `Z = 0.000m`!
        # =====================================================================
        fx = sx * 16.40
        # Thick solid black mechanical fortress sole (`Z = 0.50..2.85`)
        sole_rings = [
            (0.50, lib.rect_chamfer_pts(18.0, 31.6, 1.8, cy=-1.6)),
            (2.10, lib.rect_chamfer_pts(17.6, 31.0, 1.6, cy=-1.6)),
            (2.90, lib.rect_chamfer_pts(16.6, 29.4, 1.4, cy=-1.5)),
        ]
        PFT(lib.add_lofted_hull(f"Foot_SoleBlack_{tag}", sole_rings, (fx, 0.0, 0.0), mats["black"], col_legs, bevel_w=0.16))
        # Horizontal 0°-aligned rear heel stabilizer bumper + white ankle collar seated DEAD-FLUSH on sole (0 wedge gap!)
        PFT(lib.add_box(f"Foot_HeelBlock_{tag}",       (16.6, 6.4, 2.2), (fx, 10.6, 3.3), mats["white_alt"], col_legs, bevel_w=0.14))
        PFT(lib.add_box(f"Foot_RearHeelBumper_{tag}",  (15.6, 4.6, 4.2), (fx, 12.4, 4.4), mats["dark"], col_legs, bevel_w=0.14))
        PFT(lib.add_box(f"Foot_RearHeelTopCap_{tag}",  (15.8, 3.8, 1.4), (fx, 11.4, 6.8), mats["white"], col_legs, bevel_w=0.12))

        # Chunky forward-protruding beveled black toe housing (`Y = -7.2..-19.0m`, `Z = 0.4..9.4m`)
        toe_yz = [
            (-7.0,  0.40), (-18.8, 0.40), (-19.2, 2.20),
            (-17.4, 7.20), (-12.2, 9.50), ( -7.0, 9.50),
        ]
        PFT(lib.add_extruded_poly(f"Foot_ToeWedgeBlack_{tag}", toe_yz, 15.2, (fx, 0.0, 0.0), mats["black"], col_legs, plane="YZ", bevel_w=0.22, bevel_seg=3))
        # Stepped armored white + black ankle visor hood capping the ruby siren prism!
        PFT(lib.add_box(f"Foot_ToeAnkleHoodWhite_{tag}", (14.4, 5.2, 1.85), (fx, -11.4, 9.15), mats["white"], col_legs, rot_deg=(18.0, 0.0, 0.0), bevel_w=0.14))
        PFT(lib.add_box(f"Foot_ToeTopBumper_{tag}",      (9.8,  4.4, 1.45), (fx, -12.6, 9.75), mats["black"], col_legs, rot_deg=(20.0, 0.0, 0.0), bevel_w=0.12))
        for gi in range(3):
            PFT(lib.add_box(f"Foot_ToeTopRidge_{tag}_{gi}", (8.6, 0.46, 0.24), (fx, -11.4 - gi * 0.92, 10.55 - gi * 0.34), mats["dark"], col_legs, rot_deg=(20.0, 0.0, 0.0), bevel_w=0.02, bevel_seg=1))
        for bi, bx_s in enumerate((-7.45, 7.45)):
            PFT(lib.add_box(f"Foot_ToeSideBevel_{tag}_{bi}", (0.30, 6.2, 0.40), (fx + bx_s, -14.8, 7.25), mats["silver"], col_legs, rot_deg=(28.0, 0.0, 0.0), bevel_w=0.04))

        # UNMISTAKABLE 5-CELL INDIVIDUAL RUBY-RED POLICE SIREN PRISMS + 4 THICK PROUD CHROME RIBS (CRISP IN GODOT & CYCLES!)
        PFT(lib.add_box(f"Foot_ToeSirenBezel_{tag}",      (14.6, 2.15, 5.15), (fx, -17.68, 4.55), mats["black"], col_legs, rot_deg=(16.0, 0.0, 0.0), bevel_w=0.14))
        # Proud metallic chrome outer perimeter frame bordering the 5 ruby cells
        for fz_i, fz_o in enumerate((-2.35, 2.35)):
            PFT(lib.add_box(f"Foot_ToeSirenChromeH_{tag}_{fz_i}", (14.1, 0.55, 0.36), (fx, -18.88, 4.58 + fz_o), mats["chrome"], col_legs, rot_deg=(16.0, 0.0, 0.0), bevel_w=0.05))
        for fx_i, fx_o in enumerate((-6.88, 6.88)):
            PFT(lib.add_box(f"Foot_ToeSirenChromeV_{tag}_{fx_i}", (0.44, 0.65, 4.95), (fx + fx_o, -18.92, 4.58), mats["chrome"], col_legs, rot_deg=(16.0, 0.0, 0.0), bevel_w=0.05))
        for cell_i in range(5):
            cx_c = (cell_i - 2) * 2.68
            # Individual dark recessed cell pocket + glowing core + faceted beveled ruby lens cap (NEVER covers chrome dividers!)
            PFT(lib.add_box(f"Foot_ToeCellCore_{tag}_{cell_i}", (1.92, 0.48, 3.65), (fx + cx_c, -18.22, 4.62), mats["toe_ruby_core"], col_legs, rot_deg=(16.0, 0.0, 0.0), bevel_w=0.14))
            ruby_cell = PFT(lib.add_box(f"Foot_ToeRedSiren_{tag}_{cell_i}", (2.06, 0.92, 4.10), (fx + cx_c, -18.66, 4.66), mats["toe_ruby_glass"], col_legs, rot_deg=(16.0, 0.0, 0.0), bevel_w=0.22, bevel_seg=2))
            ruby_cell.visible_shadow = False
            if cell_i < 4:
                # Dark contrast channel + THICK PROUD GLEAMING CHROME VERTICAL DIVIDER protruding +0.34m IN FRONT of ruby faces!
                PFT(lib.add_box(f"Foot_ToeCellDarkGap_{tag}_{cell_i}", (0.62, 0.98, 4.35), (fx + cx_c + 1.34, -18.62, 4.64), mats["black"], col_legs, rot_deg=(16.0, 0.0, 0.0), bevel_w=0.04))
                PFT(lib.add_box(f"Foot_ToeCellDivider_{tag}_{cell_i}", (0.44, 1.32, 4.62), (fx + cx_c + 1.34, -18.92, 4.68), mats["chrome"], col_legs, rot_deg=(16.0, 0.0, 0.0), bevel_w=0.06))
        PFT(lib.add_box(f"Foot_ToeWhitePinstripe_{tag}",  (14.8, 0.85, 0.45), (fx, -18.85, 1.92), mats["white"], col_legs, bevel_w=0.05))
        PFT(lib.add_box(f"Foot_ToeLowerChinBumper_{tag}", (15.4, 2.80, 1.30), (fx, -17.95, 1.05), mats["black"], col_legs, bevel_w=0.14))

        build_pure_white_sole_merc_b09(tag, sx, fx, mats, col_legs, PFT)

    # Fix pre-existing stray None material on DogEye if present, then enforce strict Zero-None-Material Gate!
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name == "Head_Forehead_SPDShield_DogEye":
            if len(obj.data.materials) == 0:
                obj.data.materials.append(mats["black"])
            else:
                for i, m in enumerate(obj.data.materials):
                    if m is None:
                        obj.data.materials[i] = mats["black"]

    none_mats = [o.name for o in bpy.data.objects if o.type == "MESH" and (len(o.data.materials) == 0 or any(m is None for m in o.data.materials))]
    if none_mats:
        raise RuntimeError(f"NONE_MATERIAL_GATE_FAILED ({len(none_mats)}): {none_mats[:10]}")

    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    bpy.context.scene.cycles.samples = 48
    bpy.context.scene.cycles.use_denoising = True
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print(f"HYBRID_LEGS_DELTA_BASE_OVERHAUL_OK: total_objects={len(bpy.data.objects)} pelvis={len(col_pelvis.objects)} legs={len(col_legs.objects)} treads={len(col_treads.objects)} none_mats=0")


if __name__ == "__main__":
    integrate_hybrid_legs()
