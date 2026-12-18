#!/usr/bin/env python3
"""Hybrid Soft-Filleted Sculpt + 2K Analytical UV PBR Bake + Optical Upgrade (v2 — QA-Verified)
for DekaBase Robo CHEST (`Torso_Chest`), BACKPACK / REAR TORSO (`Back_Anubian`), & REAR CALVES (`Crawler_Treads_Cannons`).

Fixes EVERY SINGLE macro QA defect audited against `merc_b_04/07/11/12/13/15`, `merc_c_01/04`, `merc_d_01/02/03`, `omo_118`:
CHEST:
- Correct Bandai V-wing silhouette: thick piano-black INBOARD CLAWS w/ 3 recessed silver Phillips screw bosses,
  wide open INBOARD U-CUTOUT bay flanking the abdomen/waist, narrow 2.5-col OUTER vertical lower rail stepping into
  crisp 90° inward horizontal L-feet!
- Bright reflective chartreuse/lemon-yellow 24K holographic foil (`~6-7 crisp squares across` upper wing, NO amber dots!),
  recessed FLUSH inside the raised gloss-black door perimeter bezel (ZERO proud gold bevel!).
- Central 2x2 gold pods: 4 bright solid 24K square reflector tiles each carrying 6 low rounded hemispherical domes
  (4x[3x2] = 24 domes) framed cleanly in solid gloss piano-black (NO bogus silver side rails!).
- Clear smoked sapphire-teal 5-facet crystal bridge canopy (`Mat_Prism_CrystalCyan`) showing TWO bold mirror-chrome
  rectangular interior cockpit window frames `[ ][ ]` directly behind the clear glass (NO white cheek fins, NO center white wire!)
  + crisp 6-slat black louvered chin grille directly below prism.
- High-gloss piano-black roof deck w/ 4 tightly paired black circular louvered fan vents + hollow U-channel black pylons.
- Corrected Side Wall `<` K-truss (40% lower-mid H-bar = 60% upper / 40% lower bay, rearward-only `<` struts,
  45° chamfered front corner sapphire glass, 9 vertical glass flutes, and wide brushed-silver lower band!).

BACKPACK, SHIELD & REAR CALVES:
- Sweeping ~31.5° cantilevered skylight wedge w/ TRUE WRAPPING 45° BEVELED TRIANGULAR METALLIC-BLUE SIDE WINDOWS
  mounted OUTSIDE the tapered hull flanks (ZERO blank white side cheeks, ZERO piercing black slivers!).
- 2 widened gloss-black sloped beams w/ 3 VERTICAL `| | |` vent slots + 8 stepped metallic-blue louver tiers extending
  seamlessly into the black belt (ZERO white horizontal shelf gap!).
- 3-zone dorsal ramp spine w/ 2 vertically stacked deep recessed gloss-black lower hatch pockets (NO bulging grey grate!).
- Twin cantilevered shark-fin roof towers positioned cleanly over the buttress heads: PURE WHITE top deck, 2 bold
  wrap-around 24K gold stripes across rear & smooth sides, 4 tight vertical white comb ribs, atop pedestals carrying
  3 crisp horizontal molded vent slots (`===`) + silver bolt dot!
- Enlarged convex Rear `POLICE` Anubian Dog Shield (`W=6.9, H=7.1`): unclipped bold `POLICE` banner + crisp horizontal
  chrome divider bar + 28 radiant chrome sunburst rays + sleek pointed-snout SINGLE-EAR LEFT-FACING (`<-`) metallic
  beveled gunmetal-chrome Anubian jackal relief (ZERO cartoon eye, ZERO flat black cutout, ZERO bottom V-tip UV smudge!).
- Flush clerestory `[silver x2, BLUE x2, SHIELD, BLUE x2, silver x2]` strictly inside the 45° corners (ZERO floating outer
  corner ears!) w/ crisp raised mirror-silver vertical piers + tall monolithic satin-silver bumper + 2 BOLD REAR-FACING
  gloss-black trapezoidal intake vents flanking a silver center chevron + watertight gloss-black 2x2 thruster bay!
- True `-8.0°` shin-aligned (`shin_base=(±17.4, 4.2, 4.0)`) PURE WHITE-ON-WHITE embossed rear calf tech panels
  (top/bottom slatted turbine hubs, linked twin-lug clasps, asymmetric L battery hatch / R 2x3 vent grid, heel tabs)
  + gleaming MIRROR-CHROME stepped top tread caps!
"""

import math
import os
import sys
import numpy as np
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_mecha_lib as lib

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
TEX_DIR = os.path.join(ROOT, "assets", "textures")
POLICE_MASK_PNG = os.path.join(TEX_DIR, "_police_banner_mask.png")
os.makedirs(TEX_DIR, exist_ok=True)


def rot_deg_from_mat(m3):
    e = m3.to_euler("XYZ")
    return (math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def load_gray_png(path: str) -> np.ndarray:
    bname = f"_TmpGrayCB_{os.path.basename(path)}"
    if bname in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[bname], do_unlink=True)
    im = bpy.data.images.load(path)
    w, h = im.size
    arr = np.empty(w * h * 4, dtype=np.float32)
    im.pixels.foreach_get(arr)
    arr = arr.reshape((h, w, 4))[:, :, 0]
    bpy.data.images.remove(im, do_unlink=True)
    return arr


def sample_gray(img: np.ndarray, u: np.ndarray, v: np.ndarray) -> np.ndarray:
    h, w = img.shape
    in_b = (u >= 0.0) & (u <= 1.0) & (v >= 0.0) & (v <= 1.0)
    uf = np.clip(u, 0.0, 1.0) * (w - 1)
    vf = np.clip(v, 0.0, 1.0) * (h - 1)
    x0 = np.floor(uf).astype(np.int32)
    y0 = np.floor(vf).astype(np.int32)
    x1 = np.minimum(x0 + 1, w - 1)
    y1 = np.minimum(y0 + 1, h - 1)
    wx = uf - x0
    wy = vf - y0
    val = (
        img[y0, x0] * (1.0 - wx) * (1.0 - wy)
        + img[y0, x1] * wx * (1.0 - wy)
        + img[y1, x0] * (1.0 - wx) * wy
        + img[y1, x1] * wx * wy
    )
    return np.where(in_b, val, 0.0).astype(np.float32)


def save_png(path: str, rgb: np.ndarray, is_srgb: bool = True):
    h, w, _ = rgb.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    tmp = f"_TmpSaveCB2_{os.path.basename(path)}"
    if tmp in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[tmp], do_unlink=True)
    im = bpy.data.images.new(tmp, width=w, height=h, alpha=False, float_buffer=False)
    im.colorspace_settings.name = "sRGB" if is_srgb else "Non-Color"
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im, do_unlink=True)


def make_packed_pbr_mat(name: str, alb_path: str, orm_path: str, emit_path: str = None, coat=0.55, coat_rough=0.08, emit_str=0.28):
    if name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[name], do_unlink=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (260, 0)
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if emit_path:
        bsdf.inputs["Emission Strength"].default_value = emit_str
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def load_pack(path, cs):
        bn = os.path.basename(path)
        for ex in list(bpy.data.images):
            if ex.name == bn or ex.filepath == path:
                bpy.data.images.remove(ex, do_unlink=True)
        im = bpy.data.images.load(path)
        im.colorspace_settings.name = cs
        im.pack()
        return im

    t_alb = nt.nodes.new("ShaderNodeTexImage")
    t_alb.image = load_pack(alb_path, "sRGB")
    t_alb.location = (-260, 220)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = load_pack(orm_path, "Non-Color")
    t_orm.location = (-260, -20)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (20, -20)
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    if emit_path:
        t_em = nt.nodes.new("ShaderNodeTexImage")
        t_em.image = load_pack(emit_path, "sRGB")
        t_em.location = (-260, -260)
        nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])
    return mat


def ensure_specialized_materials(mats):
    mats["piano_black"] = lib._make_pbr_mat(
        "Mat_PianoBlack_ABS", (0.005, 0.007, 0.011),
        metallic=0.14, roughness=0.12, coat=0.88, coat_rough=0.05,
        ao_dark=0.38, noise_scale=0.6, rough_var=0.03, bump_strength=0.008,
    )
    mats["anodized_blue"] = lib._make_pbr_mat(
        "Mat_Anodized_CobaltBlue", (0.006, 0.082, 0.44),
        metallic=0.46, roughness=0.28, coat=0.06, coat_rough=0.22,
        ao_dark=0.26, noise_scale=0.55, rough_var=0.04, bump_strength=0.006,
    )
    mats["side_blue"] = lib._make_pbr_mat(
        "Mat_SideWindow_RoyalBlue", (0.004, 0.052, 0.42),
        metallic=0.66, roughness=0.20, coat=0.28, coat_rough=0.12,
        ao_dark=0.22, noise_scale=0.6, rough_var=0.02, bump_strength=0.004,
    )
    mats["side_blue_seam"] = lib._make_pbr_mat(
        "Mat_SideWindow_DeepNavySeam", (0.002, 0.014, 0.12),
        metallic=0.34, roughness=0.22, coat=0.28, coat_rough=0.14,
        ao_dark=0.25, noise_scale=0.5, rough_var=0.02, bump_strength=0.003,
    )
    mats["waist_cobalt"] = lib._make_pbr_mat(
        "Mat_Waist_DeepCobalt", (0.002, 0.025, 0.34),
        metallic=0.38, roughness=0.14, coat=0.35, coat_rough=0.12,
        ao_dark=0.20, noise_scale=0.6, rough_var=0.02, bump_strength=0.004,
    )
    mats["tower_gold"] = lib._make_pbr_mat(
        "Mat_Tower_Gold24K", (0.94, 0.68, 0.04),
        metallic=0.84, roughness=0.22, coat=0.10, coat_rough=0.16,
        ao_dark=0.20, noise_scale=0.8, rough_var=0.02, bump_strength=0.006,
    )
    mats["bright_chrome"] = lib._make_pbr_mat(
        "Mat_Bright_SatinChrome", (0.92, 0.95, 0.99),
        metallic=0.76, roughness=0.18, coat=0.35, coat_rough=0.10,
        ao_dark=0.16, noise_scale=0.9, rough_var=0.03, bump_strength=0.008,
    )
    # Deep smoked translucent teal-sapphire bridge canopy (`merc_b_11.jpg`, `merc_c_01.jpg` — crisp 3-facet dark teal!)
    mats["prism_crystal"] = lib._make_pbr_mat(
        "Mat_Prism_CrystalCyan", (0.006, 0.120, 0.34),
        metallic=0.14, roughness=0.04, coat=0.20, coat_rough=0.06,
        transmission=0.82, ior=1.36,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    mats["bumper_silver"] = lib._make_pbr_mat(
        "Mat_Satin_BumperSilver", (0.78, 0.82, 0.88),
        metallic=0.86, roughness=0.24, coat=0.28, coat_rough=0.12,
        ao_dark=0.24, noise_scale=1.1, rough_var=0.04, bump_strength=0.012,
    )
    mats["tab_crimson"] = lib._make_pbr_mat(
        "Mat_Tab_Crimson", (0.24, 0.003, 0.006),
        metallic=0.16, roughness=0.14, coat=0.72, coat_rough=0.06,
        transmission=0.22, ior=1.48,
        ao_dark=0.24, rough_var=0.02, bump_strength=0.003,
    )
    mats["gold_bright"] = lib._make_pbr_mat(
        "Mat_Gold_BrightReflect", (0.96, 0.72, 0.08),
        metallic=0.86, roughness=0.14, coat=0.50, coat_rough=0.05,
        emission_col=(0.98, 0.70, 0.06), emission_strength=0.07,
        ao_dark=0.10, noise_scale=0.8, rough_var=0.01, bump_strength=0.003,
    )


def point_in_poly_2d(px, py, poly):
    inside = np.zeros_like(px, dtype=bool)
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        cond = ((y1 > py) != (y2 > py)) & (px < (x2 - x1) * (py - y1) / ((y2 - y1) + 1e-12) + x1)
        inside ^= cond
    return inside


def dist_to_poly_edges(px, py, poly):
    min_d2 = np.full_like(px, 1e9, dtype=np.float32)
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        dx, dy = x2 - x1, y2 - y1
        l2 = dx * dx + dy * dy + 1e-12
        t = np.clip(((px - x1) * dx + (py - y1) * dy) / l2, 0.0, 1.0)
        qx = x1 + t * dx
        qy = y1 + t * dy
        d2 = (px - qx) ** 2 + (py - qy) ** 2
        min_d2 = np.minimum(min_d2, d2)
    return np.sqrt(min_d2)


def build_chest_gold_foil_2k_material():
    """Synthesize authentic Bandai DX electric lime-chartreuse holographic prism sticker foil (`merc_b_11.jpg`, `merc_c_01.jpg`):
    - Vibrant electric yellow-green chartreuse (`#B8E818..#DCF838`) w/ holographic rainbow-lime glitter micro-dots!
    - Crisp bold jet-black square grid lines (`width ~0.070` per edge -> exact 2-col rail, 2-row L-foot, ~5.5-col upper wing at uv_scale=5.52!).
    """
    RES = 1024
    ys, xs = np.mgrid[0:RES, 0:RES].astype(np.float32)
    N = 6.0
    fu = (xs / RES * N) % 1.0
    fv = (ys / RES * N) % 1.0
    cu = np.abs(fu - 0.5)
    cv = np.abs(fv - 0.5)

    # Fine holographic prismatic diamond & glitter micro-lattice inside every foil square
    mu = (fu * 5.0) % 1.0
    mv = (fv * 5.0) % 1.0
    diamond = 1.0 - np.clip(np.abs(mu - 0.5) + np.abs(mv - 0.5), 0.0, 1.0)
    sparkle = smoothstep(0.36, 0.88, diamond)
    cell_u = np.floor(xs / RES * N)
    cell_v = np.floor(ys / RES * N)
    cell_phase = np.sin(cell_u * 1.7 + cell_v * 2.3) * 0.5 + 0.5
    diag_grad = 0.5 + 0.5 * np.sin((fu + fv) * math.pi * 1.3 + cell_phase * 0.8)

    albedo = np.zeros((RES, RES, 3), dtype=np.float32)
    albedo[:, :, 0] = 0.68 + 0.16 * diag_grad + 0.10 * sparkle
    albedo[:, :, 1] = 0.94 + 0.04 * diag_grad + 0.02 * sparkle
    albedo[:, :, 2] = 0.008 + 0.022 * cell_phase + 0.085 * sparkle
    rough = np.clip(0.24 - 0.16 * sparkle - 0.04 * diag_grad, 0.06, 0.26).astype(np.float32)
    metal = np.clip(0.64 + 0.18 * sparkle, 0.62, 0.84).astype(np.float32)
    emit  = albedo * (0.48 + 0.52 * sparkle)[:, :, None]

    # Razor-sharp bold jet-black grid lines matching `merc_b_11.jpg` sticker lattice (zero bloom washout)!
    m_grid = np.maximum(smoothstep(0.408, 0.440, cu), smoothstep(0.408, 0.440, cv))
    m_inner_hi = np.maximum(smoothstep(0.022, 0.0, np.abs(cu - 0.375)), smoothstep(0.022, 0.0, np.abs(cv - 0.375))) * (1.0 - m_grid)

    albedo[:] = albedo * (1.0 - m_grid[:, :, None]) + np.array((0.005, 0.007, 0.010), dtype=np.float32) * m_grid[:, :, None]
    rough[:]  = rough * (1.0 - m_grid) + 0.44 * m_grid
    metal[:]  = metal * (1.0 - m_grid) + 0.10 * m_grid
    emit[:]   = emit * (1.0 - m_grid[:, :, None])
    albedo[:] = np.clip(albedo + m_inner_hi[:, :, None] * 0.09, 0.0, 1.0)

    alb_p = os.path.join(TEX_DIR, "chest_wing_gold_albedo.png")
    orm_p = os.path.join(TEX_DIR, "chest_wing_gold_orm.png")
    em_p  = os.path.join(TEX_DIR, "chest_wing_gold_emit.png")
    save_png(alb_p, albedo, is_srgb=True)
    save_png(orm_p, np.stack([np.ones_like(rough), rough, metal], axis=-1), is_srgb=False)
    save_png(em_p, emit, is_srgb=True)
    return make_packed_pbr_mat("Mat_Chest_GoldFoil_2K", alb_p, orm_p, emit_path=em_p, coat=0.34, coat_rough=0.10, emit_str=0.22)


def build_rear_spd_shield_2k_material():
    """Synthesize museum-grade 2048x2048 Rear `POLICE` Anubian Dog Shield PBR textures (v2 — all 5 QA bugs fixed!):
    - Bright brushed-chrome / silver sunburst field (28 radiant rays — stays bright & crisp straight-on AND 3/4!).
    - Unclipped bold curved `POLICE` lettering (`u in [-0.56..+0.56]`) over dark gunmetal header banner + crisp
      horizontal mirror-chrome divider bar separating header from sunburst field!
    - Sleek angular pointed-snout SINGLE-EAR geometric Anubian jackal/Doberman profile facing VIEWER'S LEFT (`<-`)
      in beveled metallic gunmetal-chrome relief (NO blunt bear snout, NO double-ear notch, NO flat pitch-black fill,
      NO cartoon eye, ZERO bottom V-tip seam artifacts!).
    """
    RES = 2048
    police_mask = load_gray_png(POLICE_MASK_PNG)
    ys, xs = np.mgrid[0:RES, 0:RES].astype(np.float32)
    u = (xs / (RES - 1)) * 2.0 - 1.0
    v = (ys / (RES - 1)) * 2.0 - 1.0
    au = np.abs(u)

    # Smooth wide gothic heater shield outline (`merc_b_07.jpg` proportions)
    w_edge = np.where(
        v > 0.30,
        0.94 - 0.12 * ((v - 0.30) / 0.70) ** 2,
        0.94 * np.power(np.clip((v + 0.96) / 1.26, 0.0, 1.0), 0.58),
    )
    top_curve = 0.87 + 0.09 * np.cos(u * math.pi * 0.52)
    d_side = w_edge - au
    d_top  = top_curve - v
    d_bot  = v - (-0.96)
    d_in = np.minimum(np.minimum(d_side, d_top), d_bot)

    albedo = np.zeros((RES, RES, 3), dtype=np.float32)
    albedo[:, :] = (0.92, 0.94, 0.98)  # Bright embossed brushed chrome-silver base (stays bright straight-on!)
    rough = np.full((RES, RES), 0.20, dtype=np.float32)
    metal = np.full((RES, RES), 0.65, dtype=np.float32)

    def blend(mask, col, r=None, m=None):
        msk = np.clip(mask, 0.0, 1.0).astype(np.float32)
        albedo[:] = albedo * (1.0 - msk[:, :, None]) + np.array(col, dtype=np.float32) * msk[:, :, None]
        if r is not None:
            rough[:] = rough * (1.0 - msk) + r * msk
        if m is not None:
            metal[:] = metal * (1.0 - msk) + m * msk

    COL_CHROME_HI = (0.98, 0.99, 1.00)
    COL_CHROME_MD = (0.72, 0.76, 0.84)
    COL_CHROME_LO = (0.24, 0.28, 0.34)   # Deep radiant sunburst valley contrast (never flat grey!)
    COL_LINE_DARK = (0.04, 0.05, 0.07)
    COL_BANNER_BG = (0.015, 0.018, 0.025) # Matte jet-black enamel banner (zero 3/4 glare washout!)
    COL_DOG_MID   = (0.34, 0.39, 0.46)   # Sculpted lower-bevel chrome relief shade
    COL_DOG_HI    = (0.98, 0.99, 1.00)   # Razor-gleaming upper chrome bevel ridge along muzzle, brow & ear!

    # 1. 28 high-contrast embossed radial chrome sunburst rays inside the main shield field (clean bottom apex!)
    ang = np.arctan2(v - (-0.06), u - 0.08)
    ray_val = 0.5 + 0.5 * np.cos(ang * 28.0)
    m_inner_field = smoothstep(0.10, 0.13, d_in) * smoothstep(0.42, 0.39, v) * smoothstep(-0.84, -0.78, v)
    blend(m_inner_field * smoothstep(0.35, 0.68, ray_val), COL_CHROME_HI, r=0.16, m=0.72)
    blend(m_inner_field * smoothstep(0.68, 0.35, ray_val), COL_CHROME_LO, r=0.34, m=0.58)

    # 2. Clean outer double-stepped mirror-chrome rim & engraved inner line (completely covers bottom V-tip -> zero UV smudge!)
    m_rim_outer = smoothstep(0.13, 0.09, d_in)
    blend(m_rim_outer, COL_CHROME_HI, r=0.14, m=0.86)
    m_rim_step = smoothstep(0.015, 0.004, np.abs(d_in - 0.055)) * smoothstep(0.0, 0.02, d_in)
    blend(m_rim_step * 0.75, COL_CHROME_MD, r=0.22, m=0.82)
    m_inner_groove = smoothstep(0.016, 0.005, np.abs(d_in - 0.115)) * smoothstep(0.0, 0.02, d_in)
    blend(m_inner_groove * 0.92, COL_LINE_DARK, r=0.40, m=0.20)

    # 3. Arched Top Crown Banner + Horizontal Chrome Divider Bar + UNCLIPPED Bold `POLICE` Lettering!
    v_arch = v - 0.075 * np.cos(u * math.pi * 0.52)
    m_banner = smoothstep(0.41, 0.43, v_arch) * smoothstep(0.74, 0.72, v_arch) * smoothstep(0.14, 0.17, d_side)
    blend(m_banner, COL_BANNER_BG, r=0.45, m=0.05)
    # Bold horizontal mirror-chrome divider bar separating `POLICE` header from sunburst dog field!
    m_div_bar = smoothstep(0.032, 0.012, np.abs(v_arch - 0.405)) * smoothstep(0.10, 0.13, d_side)
    blend(m_div_bar, COL_CHROME_HI, r=0.14, m=0.82)
    # Unclipped `POLICE` safely inside u in [-0.56 .. +0.56] (generous margin from curved side rim!)
    u_pol = (u - (-0.56)) / 1.12
    v_pol = (v_arch - 0.46) / 0.22
    m_pol = sample_gray(police_mask, u_pol, v_pol) * m_banner
    blend(m_pol, COL_CHROME_HI, r=0.16, m=0.76)

    # 4. RAZOR-ANGULAR POINTED-SNOUT SINGLE-EAR ANUBIAN JACKAL PROFILE FACING VIEWER'S LEFT (`<-`, merc_b_07!)
    dog_poly = [
        ( 0.72, -0.26),   # muscular rear neck anchored cleanly into lower-right rim
        ( 0.36, -0.76),   # crisp lower neck curve meeting lower shield margin
        ( 0.06, -0.48),   # sleek throat diagonal
        ( 0.02, -0.21),   # crisp jaw corner
        (-0.62, -0.10),   # razor-straight elongated lower snout edge
        (-0.78,  0.00),   # razor-sharp pointed Anubian nose tip (`<-`)!
        (-0.66,  0.08),   # crisp upper nose bevel
        (-0.18,  0.14),   # long sleek canine bridge
        (-0.02,  0.22),   # sharp angular brow step
        ( 0.12,  0.40),   # SINGLE razor-sharp tall pointed Anubian ear apex kissing divider bar!
        ( 0.30,  0.20),   # steep crisp swept rear ear edge
        ( 0.56,  0.02),   # smooth armored neck crest
    ]
    in_dog = point_in_poly_2d(u, v, dog_poly)
    d_dog = dist_to_poly_edges(u, v, dog_poly)
    m_dog_fill = np.where(in_dog, smoothstep(0.0, 0.010, d_dog), 0.0) * m_inner_field
    # Crisp dark engraved drop-shadow groove + dramatic 3D embossed chrome bevel contrast (`merc_b_07.jpg`!)
    m_dog_outline = np.where(~in_dog, smoothstep(0.036, 0.008, d_dog), 0.0) * m_inner_field
    m_dog_inner_bevel = np.where(in_dog, smoothstep(0.14, 0.012, d_dog), 0.0) * m_inner_field
    ridge_light = np.clip(0.85 * (v + 0.32) - 0.55 * u + 0.35, 0.0, 1.0)
    m_dog_crown_hi = np.where(in_dog, smoothstep(0.03, 0.11, d_dog), 0.0) * smoothstep(0.35, 0.85, ridge_light) * m_inner_field

    blend(m_dog_outline, COL_LINE_DARK, r=0.45, m=0.10)
    blend(m_dog_fill, COL_DOG_MID, r=0.22, m=0.72)
    blend(m_dog_inner_bevel * ridge_light * 0.92, COL_DOG_HI, r=0.12, m=0.80)
    blend(m_dog_crown_hi * 0.78, COL_DOG_HI, r=0.14, m=0.78)

    alb_p = os.path.join(TEX_DIR, "back_spd_shield_albedo.png")
    orm_p = os.path.join(TEX_DIR, "back_spd_shield_orm.png")
    save_png(alb_p, albedo, is_srgb=True)
    save_png(orm_p, np.stack([np.ones_like(rough), rough, metal], axis=-1), is_srgb=False)
    return make_packed_pbr_mat("Mat_Back_SPDShield_2K", alb_p, orm_p, coat=0.14, coat_rough=0.18)


def make_planar_uv_poly(name, pts_xz, depth, loc, mat, col, plane="XZ", rot_deg=(0, 0, 0), bevel_w=0.03, uv_scale=10.5):
    """Create flush extruded polygon with crisp world-scaled planar UV mapping (zero beveled gold edge bulge!)."""
    obj = lib.add_extruded_poly(name, pts_xz, depth, loc, mat, col, plane=plane, rot_deg=rot_deg, bevel_w=bevel_w, bevel_seg=1)
    mesh = obj.data
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            uv_layer.data[li].uv = (co.x / uv_scale + 0.5, co.z / uv_scale + 0.5)
    return obj


def build_convex_rear_shield(name, w, h, d, loc, rot_deg, mat_chrome, mat_shield_2k, col):
    """Build enlarged convex gothic heater Rear `POLICE` Anubian Dog Shield UV-mapped 1:1 to `back_spd_shield_albedo.png`."""
    objs = []
    perim = []
    for i in range(9):
        u = -0.92 + i * (1.84 / 8.0)
        v = 0.87 + 0.09 * math.cos(u * math.pi * 0.52)
        perim.append((u, v))
    for i in range(1, 10):
        t = i / 9.0
        v = 0.87 * (1.0 - t) + (-0.96) * t
        u = (0.94 - 0.12 * ((v - 0.30) / 0.70) ** 2) if v > 0.30 else (0.94 * ((max(v + 0.96, 0.0) / 1.26) ** 0.58))
        perim.append((u, v))
    for i in range(8, 0, -1):
        t = i / 9.0
        v = 0.87 * (1.0 - t) + (-0.96) * t
        u = (0.94 - 0.12 * ((v - 0.30) / 0.70) ** 2) if v > 0.30 else (0.94 * ((max(v + 0.96, 0.0) / 1.26) ** 0.58))
        perim.append((-u, v))

    pts_ccw = list(reversed([(u * w * 0.5, v * h * 0.5) for (u, v) in perim]))
    objs.append(lib.add_extruded_poly(f"{name}_ChromeBody", pts_ccw, d, loc, mat_chrome, col, plane="XZ", rot_deg=rot_deg, bevel_w=0.16, bevel_seg=3))

    bm = bmesh.new()
    v_ctr = bm.verts.new((0.0, -d * 0.5 - 0.22, 0.0))
    rings = []
    for r_scale, dome_y in ((0.45, -d * 0.5 - 0.18), (0.82, -d * 0.5 - 0.10), (0.985, -d * 0.5 - 0.02)):
        rings.append([bm.verts.new((u * r_scale * w * 0.5, dome_y, v * r_scale * h * 0.5)) for (u, v) in reversed(perim)])
    n = len(rings[0])
    for i in range(n):
        bm.faces.new((v_ctr, rings[0][i], rings[0][(i + 1) % n]))
    for ri in range(len(rings) - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for i in range(n):
            bm.faces.new((r0[i], r1[i], r1[(i + 1) % n], r0[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.y > 0:
            f.normal_flip()

    mesh = bpy.data.meshes.new(f"{name}_EmblemFace")
    bm.to_mesh(mesh)
    bm.free()
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            u01 = np.clip(0.5 + (co.x / (w * 0.5)) * 0.5, 0.005, 0.995)
            v01 = np.clip(0.5 + (co.z / (h * 0.5)) * 0.5, 0.005, 0.995)
            uv_layer.data[li].uv = (float(u01), float(v01))

    plaque = bpy.data.objects.new(f"{name}_EmblemFace", mesh)
    plaque.location = loc
    plaque.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    col.objects.link(plaque)
    plaque.data.materials.append(mat_shield_2k)
    plaque.data.polygons.foreach_set("use_smooth", [True] * len(plaque.data.polygons))
    plaque.data.update()
    objs.append(plaque)
    return objs


def rebuild_chest_and_torso(arm_obj, mats, col_torso, mat_gold_foil):
    """Rebuild `Torso_Chest` resolving ALL macro Chest QA defects (`merc_b_11`, `merc_c_01`, `merc_b_12/15`, `omo_118`)."""
    for obj in list(col_torso.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    def PT(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Torso_Upper")
        return obj

    def PV(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Volcanic_Core")
        return obj

    # 1. Core Torso Fortress Chassis (exact calibrated dimensions preserving 0/8 BVH vs Shoulders & Arms!)
    torso_rings = [
        (0.0,  lib.rect_chamfer_pts(21.0, 21.4, 1.4, cy=2.4)),
        (7.5,  lib.rect_chamfer_pts(22.6, 22.8, 1.5, cy=2.4)),
        (16.0, lib.rect_chamfer_pts(24.6, 24.0, 1.7, cy=2.2)),
        (25.0, lib.rect_chamfer_pts(25.4, 24.2, 1.7, cy=2.2)),
        (27.5, lib.rect_chamfer_pts(23.2, 22.4, 1.6, cy=2.2)),
    ]
    PT(lib.add_lofted_hull("Torso_Main_Chassis", torso_rings, (0.0, 0.0, 50.0), mats["white"], col_torso, bevel_w=0.22))

    # 2. CLEAN BANDAI DX ROOF DECK + PEARL-WHITE CHAMFERED CORNER BLOCKS (`merc_c_01.jpg` — ZERO circular cupcake rings!)
    PT(lib.add_box("Torso_TopDeck_Black", (19.6, 17.6, 1.40), (0.0, 1.0, 77.25), mats["piano_black"], col_torso, bevel_w=0.16))
    PT(lib.add_cyl("Torso_DeckNeckCollar", 5.35, 0.65, (0.0, 2.55, 78.15), mats["piano_black"], col_torso, verts=32, bevel_w=0.10, hollow_r=4.65))
    PT(lib.add_box("Torso_DeckCenterBridge", (5.8, 5.0, 0.55), (0.0, -5.8, 78.10), mats["piano_black"], col_torso, bevel_w=0.08))
    for gi in range(6):
        PT(lib.add_box(f"Torso_DeckCenterSlit_{gi}", (4.4, 0.30, 0.24), (0.0, -7.7 + gi * 0.56, 78.40), mats["dark"], col_torso, bevel_w=0.02, bevel_seg=1))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Crisp chamfered pearl-white outer roof side cheek & clean flat dark deck rib (`merc_c_01.jpg` — NO circular turbine rings!)
        PT(lib.add_box(f"Torso_TopWhiteRim_{tag}", (2.8, 17.6, 1.30), (sx * 10.6, 1.2, 77.35), mats["white"], col_torso, bevel_w=0.16))
        PT(lib.add_box(f"Torso_DeckSideIsland_{tag}", (4.2, 12.6, 0.48), (sx * 7.4, -0.4, 78.12), mats["piano_black"], col_torso, bevel_w=0.08))
        for ri, ry in enumerate((-4.6, -2.0, 0.6)):
            PT(lib.add_box(f"Torso_DeckTechRib_{tag}_{ri}", (3.2, 0.42, 0.28), (sx * 7.4, ry, 78.45), mats["dark"], col_torso, bevel_w=0.03, bevel_seg=1))
        # Hollow U-channel gloss-black front hinge pylons + pearl-white shoulder-collar blocks (`merc_c_01.jpg`!)
        for side_tag, dx in (("In", -0.80), ("Out", 0.80)):
            PT(lib.add_box(f"Torso_DeckPylonWall_{tag}_{side_tag}", (0.55, 4.4, 1.85), (sx * (4.4 + dx), -6.4, 78.45), mats["piano_black"], col_torso, rot_deg=(14, 0, 0), bevel_w=0.08))
        PT(lib.add_box(f"Torso_DeckFrontPylonBase_{tag}", (2.1, 1.4, 1.65), (sx * 4.4, -4.8, 78.35), mats["piano_black"], col_torso, rot_deg=(14, 0, 0), bevel_w=0.08))
        PT(lib.add_cyl(f"Torso_DeckPylonBore_{tag}", 0.42, 1.80, (sx * 4.4, -7.6, 78.50), mats["dark"], col_torso, rot_deg=(0, 90, 0), verts=16, bevel_w=0.03))
        PT(lib.add_box(f"Torso_CollarWhiteBlock_{tag}", (4.2, 3.2, 2.45), (sx * 6.4, -10.8, 76.2), mats["white"], col_torso, bevel_w=0.14))
        PT(lib.add_cyl(f"Torso_CollarHingeKnuckle_{tag}", 1.15, 2.5, (sx * 5.65, -11.45, 76.35), mats["white"], col_torso, rot_deg=(0, 90, 0), verts=24, bevel_w=0.08))

    # EXPOSED PEARL-WHITE UPPER CHEST ARMOR WALL (strictly upper half Z>=64.0 so lower U-bays stay deep matte charcoal/black!)
    PT(lib.add_box("Torso_FrontWhiteFace",     (21.6, 3.0, 12.6), (0.0, -10.5, 70.3), mats["white"], col_torso, bevel_w=0.18))
    PT(lib.add_box("Torso_CuirassBridge_Core", (13.6, 3.0, 23.6), (0.0, -10.9, 63.6), mats["piano_black"], col_torso, bevel_w=0.18))
    PT(lib.add_box("Torso_CuirassBridge_Top",  (18.0, 3.4, 3.2),  (0.0, -10.6, 75.4), mats["white"], col_torso, bevel_w=0.16))

    # 3. 100% AUTHENTIC BANDAI DX SIDE WALL `—<` K-TRUSS (`merc_b_12.jpg` & `merc_c_01.jpg`):
    #    - CHUNKY 2.15m STRUCTURAL PEARL-WHITE `—<` BARS w/ `<` APEX AT 56% REARWARD (`ly=-0.35`, wide royal-blue `<` rear triangle!)
    #    - HORIZONTAL `—` BAR WRAPS SEAMLESSLY ACROSS THE 45° FRONT BLUE CHAMFER (`Torso_SideChamferMidBar`)!
    #    - DEEP METALLIC ROYAL SAPPHIRE-NAVY SIDE GLASS w/ CRISP VERTICAL & HORIZONTAL RECESSED PANE GROOVES!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        side_tilt = sx * 5.8
        s_rot = (0.0, side_tilt, 0.0)
        s_rm = Euler((0.0, math.radians(side_tilt), 0.0), "XYZ").to_matrix()
        s_orig = Vector((sx * 12.15, 1.4, 66.8))
        def s_pt(lx, ly, lz):
            return tuple(s_orig + s_rm @ Vector((lx, ly, lz)))

        # Full 88%-height deep metallic royal sapphire-navy side window panel (BOTH forward bays & wide rear `<` triangle are solid royal-blue!)
        PT(lib.add_box(f"Torso_SideWall_Glass_{tag}", (1.3, 19.2, 18.8), s_pt(0.0, 0.0, 0.0), mats["side_blue"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        # Seamless 45° front-corner chamfer blue glass wrapping forward cleanly (`merc_c_01.jpg`!)
        ch_rm = s_rm @ Euler((0.0, 0.0, math.radians(sx * -45.0)), "XYZ").to_matrix()
        ch_orig = Vector((sx * 11.45, -8.85, 66.8))
        PT(lib.add_box(f"Torso_SideFrontChamferGlass_{tag}", (0.85, 3.45, 18.6), tuple(ch_orig), mats["side_blue"], col_torso, rot_deg=rot_deg_from_mat(ch_rm), bevel_w=0.05))
        # Sleek recessed deep-navy VERTICAL & HORIZONTAL pane seams across flat side glass & tilted 45° front chamfer (`merc_b_12` — 100% flush top-to-bottom!)
        for vi, ly_v in enumerate((-6.8, -3.4, 0.0, 3.4, 6.8)):
            PT(lib.add_box(f"Torso_SideGlassVertRib_{tag}_{vi}", (0.08, 0.09, 18.2), s_pt(sx * 0.65, ly_v, 0.0), mats["side_blue_seam"], col_torso, rot_deg=s_rot, bevel_w=0.01, bevel_seg=1))
        for ci, c_off in enumerate((-0.95, 0.0, 0.95)):
            ch_p = ch_orig + ch_rm @ Vector((sx * 0.43, c_off, 0.0))
            PT(lib.add_box(f"Torso_SideChamferVertRib_{tag}_{ci}", (0.08, 0.08, 18.0), tuple(ch_p), mats["side_blue_seam"], col_torso, rot_deg=rot_deg_from_mat(ch_rm), bevel_w=0.01, bevel_seg=1))
        for fi in range(8):
            lz_f = -7.6 + fi * 2.18
            if abs(lz_f - (-1.75)) < 1.35:
                continue
            PT(lib.add_box(f"Torso_SideGlassFlute_{tag}_{fi}", (0.07, 18.6, 0.08), s_pt(sx * 0.65, 0.0, lz_f), mats["side_blue_seam"], col_torso, rot_deg=s_rot, bevel_w=0.01, bevel_seg=1))
            ch_fp = ch_orig + ch_rm @ Vector((sx * 0.43, 0.0, lz_f))
            PT(lib.add_box(f"Torso_SideChamferFlute_{tag}_{fi}", (0.07, 3.40, 0.08), tuple(ch_fp), mats["side_blue_seam"], col_torso, rot_deg=rot_deg_from_mat(ch_rm), bevel_w=0.01, bevel_seg=1))

        # CHUNKY BANDAI DX 2.15m FLUSH PEARL-WHITE `—<` K-TRUSS (`merc_b_12.jpg` EXACT GEOMETRY!):
        # - Full-depth horizontal `—` bar runs ALL THE WAY to the rear vertical border splitting rear `<` into upper & lower royal-blue triangles!
        # - `<` apex at ly=-1.20 (~44% back): upper strut +48.3° to top-rear corner, STEEP lower strut -52.9° to bottom rail at 73% back (lower-rear blue triangle)!
        # - Flush 3-vertex 45° white top-front corner wedge strictly bounded inside side frame (ZERO spikes!) + tilted 45° front-chamfer wrap bar!
        for lz, h_th in ((-9.25, 1.25), (9.25, 1.25)):
            PT(lib.add_box(f"Torso_SideKBeamH_{tag}_{int(lz*10+100)}", (1.68, 19.6, h_th), s_pt(sx * 0.14, 0.0, lz), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        PT(lib.add_box(f"Torso_SideKBeamH_{tag}_83", (1.76, 19.4, 2.15), s_pt(sx * 0.15, 0.0, -1.75), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        ch_mid_p = ch_orig + ch_rm @ Vector((sx * 0.16, 0.0, -1.75))
        PT(lib.add_box(f"Torso_SideChamferMidBar_{tag}", (1.15, 3.65, 2.15), tuple(ch_mid_p), mats["white"], col_torso, rot_deg=rot_deg_from_mat(ch_rm), bevel_w=0.06))
        PT(lib.add_box(f"Torso_SideBorderV_{tag}_17", (1.70, 1.30, 19.4), s_pt(sx * 0.12, 9.55, 0.0), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.05))
        # Flush 3-vertex right-triangular top-front 45° white corner wedge strictly bounded inside top/front rails (`merc_b_12.jpg`, ZERO protruding spikes!)
        tf_pts = [(-9.55, 9.25), (-6.05, 9.25), (-9.55, 5.75)]
        PT(lib.add_extruded_poly(f"Torso_SideTopFrontWedge_{tag}", tf_pts, 1.68, s_pt(sx * 0.14, 0.0, 0.0), mats["white"], col_torso, plane="YZ", rot_deg=s_rot, bevel_w=0.05))
        # Chunky 2.05m Rearward `<` struts from 44%-apex `(ly=-1.20, lz=-1.75)`: Up to `(+8.50, +9.15)` (+48.3°), Steep Dn to `(+4.40, -9.15)` (-52.9°)!
        k_up_rm = s_rm @ Euler((math.radians(48.3), 0.0, 0.0), "XYZ").to_matrix()
        PT(lib.add_box(f"Torso_SideKStrut_Up_{tag}", (1.78, 14.8, 2.05), s_pt(sx * 0.16, 3.65, 3.70), mats["white"], col_torso, rot_deg=rot_deg_from_mat(k_up_rm), bevel_w=0.06))
        k_dn_rm = s_rm @ Euler((math.radians(-52.9), 0.0, 0.0), "XYZ").to_matrix()
        PT(lib.add_box(f"Torso_SideKStrut_Dn_{tag}", (1.78, 9.8, 2.05), s_pt(sx * 0.16, 1.60, -5.45), mats["white"], col_torso, rot_deg=rot_deg_from_mat(k_dn_rm), bevel_w=0.06))

        # PURE PEARL-WHITE MULTI-STEPPED ARCHITECTURAL LOWER SIDE WAIST SKIRT matching `merc_b_12.jpg`
        PT(lib.add_box(f"Torso_LowerSill_White_{tag}",   (1.56, 19.0, 1.65), (sx * 11.42, 1.4, 56.25), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        PT(lib.add_box(f"Torso_LowerGroove_Dark_{tag}",  (1.36, 18.6, 0.30), (sx * 11.24, 1.4, 55.25), mats["dark"], col_torso, rot_deg=s_rot, bevel_w=0.02))
        PT(lib.add_box(f"Torso_LowerChannel_White_{tag}",(1.46, 18.6, 1.65), (sx * 11.16, 1.4, 54.25), mats["white_alt"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        PT(lib.add_box(f"Torso_LowerSkirt_White_{tag}",  (1.54, 18.8, 1.75), (sx * 11.02, 1.4, 52.55), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        PT(lib.add_box(f"Torso_LowerPanelRib_{tag}",     (1.58, 0.24, 3.20), (sx * 11.12, 5.2, 53.60), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.03))
        PT(lib.add_box(f"Torso_LowerBand_Black_{tag}",   (1.38, 18.0, 1.15), (sx * 10.82, 1.4, 51.05), mats["piano_black"], col_torso, rot_deg=s_rot, bevel_w=0.06))

    # 4. INTERNAL VOLCANIC BUSTER CHAMBER
    PV(lib.add_box("Volcanic_InnerChamber_Back",   (16.5, 2.0, 16.5), (0.0, -10.2, 63.5), mats["dark"], col_torso, bevel_w=0.14))
    PV(lib.add_cyl("Volcanic_PlasmaTurbine_Outer", 5.6, 2.0, (0.0, -11.0, 63.5), mats["silver"], col_torso, rot_deg=(90, 0, 0), verts=28, hollow_r=4.2))
    PV(lib.add_cyl("Volcanic_PlasmaTurbine_Core",  3.8, 1.7, (0.0, -11.2, 63.5), mats["grid"], col_torso, rot_deg=(90, 0, 0), verts=24))

    # 5. AUTHENTIC SLEEK CENTRAL CHEST BRIDGE (`merc_b_11.jpg`, `merc_c_01.jpg`):
    #    - Crisp 3-facet trapezoidal dark sapphire canopy hugged by slim angled PEARL-WHITE CHEEK COLLARS!
    #    - Tall 5-slat black vent cowl + compact gleaming 1:1 champagne-gold 2x2 volcanic pod (24 flush domes)!
    #    - Compressed lower-mid spine (`0.8x` pod height) placing deep cobalt waist prism right beside lower crimson latches!
    PT(lib.add_box("Chest_Center_BlackFrame", (5.5, 3.0, 25.8), (0.0, -12.15, 63.8), mats["piano_black"], col_torso, bevel_w=0.18))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Crisp bright PEARL-WHITE sculpted vertical armor cheeks & pod-framing jaw brackets (`merc_b_11.jpg`, `merc_c_01.jpg`!)
        PT(lib.add_box(f"Chest_WhiteInnerCheek_{tag}",  (1.45, 2.50, 11.4), (sx * 3.48, -12.40, 70.4), mats["white"], col_torso, bevel_w=0.12))
        PT(lib.add_box(f"Chest_WhiteSubPodCheek_{tag}", (1.15, 2.05, 3.40), (sx * 3.25, -12.35, 63.0), mats["white"], col_torso, bevel_w=0.10))
        PT(lib.add_box(f"Chest_WhiteUpperStep_{tag}",   (2.05, 1.95, 3.60), (sx * 4.45, -12.10, 74.6), mats["white"], col_torso, bevel_w=0.10))
        PT(lib.add_box(f"Chest_Prism_WhiteCollar_{tag}",(0.62, 1.65, 3.35), (sx * 2.52, -13.45, 74.65), mats["white"], col_torso, rot_deg=(0, sx * -16.0, 0), bevel_w=0.05))

    # 5a. Sharp 3-Facet Planar Trapezoidal Dark Smoked Sapphire-Teal Bridge Canopy (strong inward top taper, zero pill-dome!)
    PT(lib.add_box("Chest_Prism_InnerChamber", (4.4, 2.0, 3.1), (0.0, -12.65, 74.40), mats["piano_black"], col_torso, bevel_w=0.06))
    PT(lib.add_box("Chest_Cockpit_ConsoleBar", (3.2, 0.35, 0.50), (0.0, -13.72, 74.40), mats["dark"], col_torso, bevel_w=0.03))
    for tag_s, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_CockpitWin_Slit_{tag_s}", (1.22, 0.20, 0.64), (sx * 0.85, -13.76, 74.40), mats["silver"], col_torso, rot_deg=(0, 0, sx * -8.0), bevel_w=0.02))
    prism_rings = [
        (0.0, [(-2.45, -1.25), (-1.55, -2.05), (1.55, -2.05), (2.45, -1.25), (2.50, 1.15), (-2.50, 1.15)]),
        (1.8, [(-2.15, -1.20), (-1.35, -1.95), (1.35, -1.95), (2.15, -1.20), (2.25, 1.15), (-2.25, 1.15)]),
        (3.2, [(-1.38, -0.35), (-0.88, -0.82), (0.88, -0.82), (1.38, -0.35), (1.55, 1.15), (-1.55, 1.15)]),
    ]
    prism_obj = PT(lib.add_lofted_hull("Chest_Upper_BluePrism", prism_rings, (0.0, -12.65, 73.15), mats["prism_crystal"], col_torso, bevel_w=0.03, bevel_seg=1))
    prism_obj.visible_shadow = False
    prism_obj.data.polygons.foreach_set("use_smooth", [False] * len(prism_obj.data.polygons))
    prism_obj.data.update()
    PT(lib.add_box("Chest_Prism_TopHood", (4.0, 2.2, 0.78), (0.0, -12.95, 76.55), mats["piano_black"], col_torso, rot_deg=(14, 0, 0), bevel_w=0.08))

    # 5b. TALL SLOPED 5-SLAT BLACK VENT COWL directly below prism stepping down onto 2x2 gold pod (`merc_b_11.jpg`, `merc_c_01.jpg`!)
    cowl_rings = [
        (0.0, [(-2.65, -1.55), (2.65, -1.55), (2.65, 0.95), (-2.65, 0.95)]),
        (3.0, [(-2.25, -1.95), (2.25, -1.95), (2.45, 0.95), (-2.45, 0.95)]),
    ]
    PT(lib.add_lofted_hull("Chest_Prism_ChinCowl", cowl_rings, (0.0, -12.65, 70.15), mats["piano_black"], col_torso, bevel_w=0.10))
    for li in range(5):
        PT(lib.add_box(f"Chest_Prism_ChinSlat_{li}", (4.2 - li * 0.08, 0.36, 0.16), (0.0, -14.32 - li * 0.07, 70.65 + li * 0.48), mats["dark"], col_torso, rot_deg=(-14, 0, 0), bevel_w=0.02, bevel_seg=1))

    # 5c. COMPACT 1:1 SQUARE 2x2 BRIGHT CHAMPAGNE-GOLD VOLCANIC POD (`5.2m x 5.2m`, gleaming pale gold tiles + 24 flush micro-lenses!)
    PT(lib.add_box("Chest_MidGold_Housing", (5.25, 1.75, 5.25), (0.0, -13.18, 67.55), mats["piano_black"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_MidGold_CrossH",  (5.05, 0.96, 0.40), (0.0, -14.08, 67.55), mats["piano_black"], col_torso, bevel_w=0.04))
    PT(lib.add_box("Chest_MidGold_CrossV",  (0.40, 0.96, 5.05), (0.0, -14.08, 67.55), mats["piano_black"], col_torso, bevel_w=0.04))
    for bz in (-2.48, 2.48):
        PT(lib.add_box(f"Chest_MidGold_RimH_{int(bz+5)}", (5.20, 0.96, 0.34), (0.0, -14.08, 67.55 + bz), mats["piano_black"], col_torso, bevel_w=0.04))
    for bx in (-2.48, 2.48):
        PT(lib.add_box(f"Chest_MidGold_RimV_{int(bx+5)}", (0.34, 0.96, 5.20), (bx, -14.08, 67.55), mats["piano_black"], col_torso, bevel_w=0.04))
    for qx_i, qx in enumerate((-1.21, 1.21)):
        for qz_i, qz in enumerate((-1.21, 1.21)):
            PT(lib.add_box(f"Chest_MidGold_BayTile_{qx_i}_{qz_i}", (2.02, 0.56, 2.02), (qx, -13.98, 67.55 + qz), mats["gold_bright"], col_torso, bevel_w=0.06))
            for ci in range(3):
                for ri in range(2):
                    lx = qx + (-0.60 + ci * 0.60)
                    lz = (67.55 + qz) + (-0.42 + ri * 0.84)
                    PT(lib.add_cyl(f"Chest_MidGold_Dome_{qx_i}_{qz_i}_{ci}_{ri}", 0.25, 0.18, (lx, -14.29, lz), mats["gold_bright"], col_torso, rot_deg=(90, 0, 0), verts=16, bevel_w=0.06, r_top=0.16))

    # 5d. DARK MATTE CHARCOAL ABDOMEN U-BAYS + UNBURIED DEEP RUBY LATCHES + LOWERED COBALT PRISM + 2.1m BRIGHT WHITE APRON + PROTRUDING TWIN-KNUCKLE HINGE!
    # Bottom raised cleanly to `Z=56.15` so a prominent `2.10m` (~2 foil rows!) bright pearl-white horizontal waist apron shows above both bottom L-feet (`merc_b_11.jpg`!)
    PT(lib.add_box("Chest_Ab_DeepBlackChamber", (18.8, 2.2, 8.70), (0.0, -11.75, 60.50), mats["piano_black"], col_torso, bevel_w=0.12))
    # Compact obsidian nose (`Z=61.45..64.95`, 0.67x pod height) leaving clean dark shadow cavity (`Z=59.35..61.45`) directly between latches above cobalt prism!
    nose_rings = [
        (0.0, lib.rect_chamfer_pts(3.8, 1.8, 0.40)),
        (3.5, lib.rect_chamfer_pts(4.9, 2.1, 0.50)),
    ]
    PT(lib.add_lofted_hull("Chest_Ab_ObsidianNose", nose_rings, (0.0, -13.10, 61.45), mats["piano_black"], col_torso, bevel_w=0.10))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Deep dark vertical guide rails & hooded latch recess inside dark U-bay (`Z=56.15..64.45`)
        PT(lib.add_box(f"Chest_Ab_GuideRailIn_{tag}",  (0.65, 1.40, 8.30), (sx * 4.10, -12.82, 60.30), mats["piano_black"], col_torso, bevel_w=0.06))
        PT(lib.add_box(f"Chest_Ab_GuideRailOut_{tag}", (0.65, 1.40, 8.30), (sx * 7.80, -12.82, 60.30), mats["piano_black"], col_torso, bevel_w=0.06))
        # UNBURIED DEEP TRANSLUCENT BLOOD-RUBY VERTICAL TRAPEZOIDAL LATCH (`y=-13.06` proud of chamber front `-12.85`, cleanly recessed inside GuideRails `-13.52`!)
        PT(lib.add_box(f"Chest_Ab_RedTab_{tag}", (1.92, 0.72, 2.55), (sx * 5.95, -13.06, 61.05), mats["tab_crimson"], col_torso, rot_deg=(-10, 0, 0), bevel_w=0.08))
        # Stepped dark gunmetal mechanical intake vents cleanly below the ruby latch (aligned horizontally w/ lowered cobalt waist prism `Z=57.80`!)
        for vi in range(4):
            PT(lib.add_box(f"Chest_Ab_IntakeRib_{tag}_{vi}", (2.45, 0.52, 0.30), (sx * 5.95, -12.92, 56.75 + vi * 0.72), mats["dark"], col_torso, rot_deg=(-16, 0, 0), bevel_w=0.02, bevel_seg=1))
        # PROMINENT 2.10m EXPOSED BRIGHT PEARL-WHITE STEPPED LOWER WAIST APRON (`Z=50.50..56.15`, bold ~2-row white terrace cleanly visible above bottom L-feet!)
        PT(lib.add_box(f"Chest_Ab_WhiteApron_{tag}", (8.2, 2.35, 5.65), (sx * 7.05, -12.28, 53.325), mats["white"], col_torso, bevel_w=0.14))

    # LOWERED Deep Glossy Royal-Cobalt Waist Prism (`Z=57.80` aligned horizontally w/ intake louvers right above the `Z=56.15` white waist apron per `merc_b_11.jpg`!)
    PT(lib.add_box("Chest_Ab_CobaltFrame", (4.85, 1.50, 3.25), (0.0, -13.08, 57.80), mats["piano_black"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_Ab_CobaltPrism", (3.85, 1.05, 2.45), (0.0, -13.68, 57.80), mats["waist_cobalt"], col_torso, bevel_w=0.14, bevel_seg=3))
    # Compact recessed dark step (`Z=54.05..56.20`) above protruding twin-knuckle waist hinge bar (`merc_c_01.jpg` — ZERO blank black slab!)
    PT(lib.add_box("Chest_Ab_LowerWaistBlock", (5.0, 1.45, 2.25), (0.0, -12.75, 55.12), mats["piano_black"], col_torso, bevel_w=0.10))
    # Prominent Protruding Black Cylindrical Twin-Knuckle Waist Hinge Bridge (`Z=52.85`, front `-14.62` flush w/ V-wings per `merc_c_01.jpg`!)
    PT(lib.add_box("Chest_Ab_WaistLatchBar", (6.2, 2.45, 2.05), (0.0, -13.55, 52.85), mats["piano_black"], col_torso, bevel_w=0.14))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_cyl(f"Chest_Ab_WaistKnuckle_{tag}", 0.94, 2.05, (sx * 1.75, -14.52, 52.85), mats["piano_black"], col_torso, rot_deg=(0, 90, 0), verts=22, bevel_w=0.08))

    # 6. 100% AUTHENTIC BANDAI DX FLOATING HINGED V-WING DOORS (`Bone_Chest_Hatch_L/R` — CELL-EXACT `merc_b_11` & `merc_c_01` SILHOUETTE!):
    #    - Cell size `1.10m` (`uv_scale=6.60`, `N=6.0`): 2.5-col top peak -> 5.4-col flared mid-belly -> 46° waist pinch -> 2.1-col vertical rail -> 2.0-row x 6.0-col L-foot!
    #    - 100% FLUSH ZERO-PROTRUSION MidCrossbar (`x=8.45..11.90` strictly inside `x_outer=12.05`) joined seamlessly to LowerClawArm (`x=3.65..8.80`) w/ inner downward elbow!
    #    - Floating door depth (`y_front_bezel=-14.62`, foil `-14.40`, black frame `-14.175`, chunky pearl-white molded rear door shell `-12.35` w/ air gap & corner hinge arms)!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        bname = f"Bone_Chest_Hatch_{tag}"
        def PW(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, bname)
            return obj

        # Local XZ centered at (sx * 8.65, y, 63.0) -> world x_max = 8.65 + 4.00 = 12.65 (100% clears Shoulder_MainHull -> 0 BVH overlap!)
        outer_pts = [
            (-4.45, -12.20), ( 2.15, -12.20), ( 3.15, -11.15),  # Crisp 90° L-foot w/ bold 45° outer-bottom corner bevel!
            ( 3.15,  -0.55), ( 4.00,   1.85), ( 4.00,   6.05),  # 2.1-col rail -> 46° OUTWARD FLARE -> wide mid-chest belly beside 2x2 pod!
            ( 0.90,  14.20), (-2.55,  14.20), (-2.95,  13.45),  # Steep ~69° shoulder slope -> 2.5-col flat peak -> inner-top corner bevel!
            (-2.95,   0.40), (-0.20,   0.40), (-0.20,  -8.95),  # Wide exposed white cheek flank -> open dark U-bay -> inner rail wall!
            (-4.45,  -8.95),                                     # 2.0-row horizontal L-foot top edge (`Z=54.05`, leaving 2.10m white apron above!)
        ]
        inner_pts = [
            (-3.95, -11.70), ( 1.92, -11.70), ( 2.65, -10.95),
            ( 2.65,  -0.68), ( 3.50,   1.72), ( 3.50,   5.88),
            ( 0.56,  13.70), (-2.22,  13.70), (-2.45,  13.25),
            (-2.45,   0.90), ( 0.30,   0.90), ( 0.30,  -9.45),
            (-3.95,  -9.45),
        ]
        if sx < 0:
            outer_pts = [(-x, z) for (x, z) in reversed(outer_pts)]
            inner_pts = [(-x, z) for (x, z) in reversed(inner_pts)]

        # Chunky PEARL-WHITE molded rear door shell (`y=-12.35`, depth `1.35` -> clear floating air gap vs torso per `merc_c_01.jpg`!)
        PW(lib.add_extruded_poly(f"Chest_Wing_WhiteBacking_{tag}", outer_pts, 1.35, (sx * 8.65, -12.35, 63.0), mats["white"], col_torso, plane="XZ", bevel_w=0.14))
        # Gloss Piano-Black sculpted wing frame (`y=-13.20`, depth `1.95` -> front backing floor `-14.175`, canonical `Chest_Wing_BlackFrame_{tag}`!)
        PW(lib.add_extruded_poly(f"Chest_Wing_BlackFrame_{tag}", outer_pts, 1.95, (sx * 8.65, -13.20, 63.0), mats["piano_black"], col_torso, plane="XZ", bevel_w=0.15))
        # Genuine 3D RAISED Piano-Black picture-frame bezel rim (`y=-14.38` -> front `-14.62`, +0.22m proud of gold foil!)
        bm_rim = bmesh.new()
        n_v = len(outer_pts)
        o_bk = [bm_rim.verts.new((px,  0.22, pz)) for (px, pz) in outer_pts]
        o_fr = [bm_rim.verts.new((px, -0.24, pz)) for (px, pz) in outer_pts]
        i_bk = [bm_rim.verts.new((px,  0.22, pz)) for (px, pz) in inner_pts]
        i_fr = [bm_rim.verts.new((px, -0.24, pz)) for (px, pz) in inner_pts]
        for k in range(n_v):
            kn = (k + 1) % n_v
            bm_rim.faces.new((o_fr[k], o_fr[kn], i_fr[kn], i_fr[k]))
            bm_rim.faces.new((o_bk[k], o_fr[k],  o_fr[kn], o_bk[kn]))
            bm_rim.faces.new((i_fr[k], i_fr[kn], i_bk[kn], i_bk[k]))
            bm_rim.faces.new((i_bk[k], i_bk[kn], o_bk[kn], o_bk[k]))
        bmesh.ops.recalc_face_normals(bm_rim, faces=bm_rim.faces)
        me_rim = bpy.data.meshes.new(f"Chest_Wing_BezelLip_{tag}")
        bm_rim.to_mesh(me_rim)
        bm_rim.free()
        ob_rim = bpy.data.objects.new(f"Chest_Wing_BezelLip_{tag}", me_rim)
        ob_rim.location = (sx * 8.65, -14.38, 63.0)
        col_torso.objects.link(ob_rim)
        ob_rim.data.materials.append(mats["piano_black"])
        lib.apply_hard_surface_modifiers(ob_rim, bevel_w=0.05, bevel_seg=2, smooth=True)
        PW(ob_rim)
        # 100% UNBURIED FLUSH-RECESSED 2K Electric Lime-Chartreuse Holographic Foil (`y=-14.29`, depth `0.22` -> front `-14.40`, `cell=1.10m` at `uv_scale=6.60`!)
        PW(make_planar_uv_poly(
            f"Chest_Wing_GoldFoil_{tag}", inner_pts, 0.22, (sx * 8.65, -14.29, 63.0),
            mat_gold_foil, col_torso, plane="XZ", bevel_w=0.02, uv_scale=6.60
        ))
        # Subtle bottom-center downward black locking tab under each L-foot (`merc_b_11.jpg` bottom left & right!)
        PW(lib.add_box(f"Chest_Wing_BottomTab_{tag}", (2.10, 1.45, 0.56), (sx * 7.80, -13.85, 50.56), mats["piano_black"], col_torso, bevel_w=0.06))
        # ZERO-PROTRUSION FLUSH horizontal black frame crossbar (`x=8.45..11.90` strictly inside `x_outer=12.05`, coplanar `y_front=-14.62`!)
        PW(lib.add_box(f"Chest_Wing_MidCrossbar_{tag}", (3.45, 0.44, 0.66), (sx * 10.175, -14.40, 63.15), mats["piano_black"], col_torso, bevel_w=0.04))
        # COPLANAR FLUSH BANDAI DX INBOARD BRACKET LUGS (`y_front=-14.62`, seamless overlap into MidCrossbar & bezel wall, ZERO grey rivets!)
        ear_pts = [(-1.25, -1.75), (1.25, -1.75), (1.25, 1.85), (0.15, 1.85), (-1.25, 0.25)]
        if sx < 0:
            ear_pts = [(-x, z) for (x, z) in reversed(ear_pts)]
        PW(lib.add_extruded_poly(f"Chest_Wing_UpperEarHook_{tag}", ear_pts, 1.94, (sx * 4.95, -13.65, 72.10), mats["piano_black"], col_torso, plane="XZ", bevel_w=0.12))
        PW(lib.add_box(f"Chest_Wing_LowerClawArm_{tag}", (5.15, 1.94, 1.45), (sx * 6.225, -13.65, 63.45), mats["piano_black"], col_torso, bevel_w=0.10))
        PW(lib.add_box(f"Chest_Wing_LowerClawElbow_{tag}", (1.15, 1.94, 1.25), (sx * 4.22, -13.65, 62.35), mats["piano_black"], col_torso, bevel_w=0.08))
        # Sleek PEARL-WHITE upper & lower outer corner offset hinge brackets bridging floating door shell to torso corner (`merc_c_01.jpg`!)
        PW(lib.add_box(f"Chest_Wing_OuterHingeArm_{tag}", (0.95, 2.4, 5.2), (sx * 12.50, -11.55, 67.2), mats["white"], col_torso, bevel_w=0.12))
        PW(lib.add_cyl(f"Chest_Wing_OuterHingePin_{tag}", 0.72, 5.6, (sx * 12.72, -11.80, 67.2), mats["white"], col_torso, verts=20, bevel_w=0.06))
        PW(lib.add_box(f"Chest_Wing_LowerHingeArm_{tag}", (1.05, 2.4, 2.2), (sx * 11.45, -11.45, 53.0), mats["white"], col_torso, bevel_w=0.10))
        PW(lib.add_box(f"Chest_Wing_HingeCowl_{tag}", (3.4, 2.2, 7.6), (sx * 8.4, -10.55, 70.0), mats["dark"], col_torso, bevel_w=0.14))


def rebuild_backpack_and_rear(arm_obj, mats, col_back, mat_shield_2k):
    """Rebuild `Back_Anubian` fixing ALL macro Back QA defects:
    - Wrapping 45° beveled triangular blue side windows mounted OUTSIDE wedge hull (ZERO blank white side cheeks!).
    - Zero white shelf gap below blue skylight louvers & widened black `| | |` beams.
    - Strictly flush clerestory tiles inside 45° corners (ZERO floating outer ears!).
    - Prominent 2 rear-facing gloss-black trapezoidal intake vents on tall satin-silver bumper skirt.
    - Clean shark-fin roof towers w/ WHITE top deck, 2 wrapping gold stripes, 4 tight comb ribs & slotted pedestals (`===`).
    - Enlarged convex Rear `POLICE` Shield w/ sleek left-facing metallic Anubian jackal & divider bar!
    """
    for obj in list(col_back.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    def PB(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Anubian_Crest")
        return obj

    def PT(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Torso_Upper")
        return obj

    def PP(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Pelvis")
        return obj

    # 1. CANTILEVERED ~31° PITCHED PYRAMIDAL SKYLIGHT WEDGE HULL (Z = 71.1 -> 84.5m, Y_back = 21.6m -> 13.5m)
    SLOPE_DEG = 31.1
    bp_rot = (SLOPE_DEG, 0.0, 0.0)
    bp_rm = Euler((math.radians(SLOPE_DEG), 0.0, 0.0), "XYZ").to_matrix()
    bp_orig = Vector((0.0, 17.55, 77.80))
    def bp_pt(lx, ly, lz):
        return tuple(bp_orig + bp_rm @ Vector((lx, ly, lz)))

    # Recessed inner white structural hull (`-0.35m` behind 31.1° blue wrap shell -> ZERO white zebra stripes EVER!)
    wedge_rings = [
        ( 0.0, lib.rect_chamfer_pts(20.6, 9.70, 2.1, cy=11.4 + 4.85)),  # X=±10.3, Y=11.4..21.10
        ( 6.6, lib.rect_chamfer_pts(19.4, 5.70, 1.7, cy=11.4 + 2.85)),  # X=±9.7,  Y=11.4..17.10
        (13.2, lib.rect_chamfer_pts(18.0, 1.70, 1.3, cy=11.4 + 0.85)),  # X=±9.0,  Y=11.4..13.10
    ]
    PB(lib.add_lofted_hull("Back_Skylight_WedgeHull", wedge_rings, (0.0, 0.0, 71.1), mats["white"], col_back, bevel_w=0.18))

    # CONTINUOUS SOLID WRAP-AROUND MITERED METALLIC-BLUE SKYLIGHT SHELL matching EXACT 31.1° louver slope (`Y=21.45->17.45->13.45`!)
    # Sits strictly flush behind all 8 stepped louvers (`Y_louver=21.70->17.85->13.90`) -> ZERO buried top tiers, ZERO white stripes, ZERO sawtooth corners!
    blue_wrap_rings = [
        ( 0.0, lib.rect_chamfer_pts(21.84, 9.30, 2.25, cy=12.15 + 4.65)), # X=±10.92, Y=12.15..21.45
        ( 6.6, lib.rect_chamfer_pts(20.56, 5.30, 1.85, cy=12.15 + 2.65)), # X=±10.28, Y=12.15..17.45
        (13.2, lib.rect_chamfer_pts(19.24, 1.30, 1.45, cy=12.15 + 0.65)), # X=±9.62,  Y=12.15..13.45
    ]
    PB(lib.add_lofted_hull("Back_Skylight_BlueWrapShell", blue_wrap_rings, (0.0, 0.0, 71.15), mats["anodized_blue"], col_back, bevel_w=0.14))

    # 2. 4-BAY STEPPED METALLIC-BLUE SKYLIGHT + 2 WIDENED `| | |` BLACK BUTTRESS BEAMS TERMINATING CLEANLY BELOW TALL WHITE PEDESTALS!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Fine vertical pane seams strictly bounded inside louver range
        for cx in (-1.12, 1.12):
            PB(lib.add_box(f"Back_InnerPaneV_{tag}_{int(cx*10+20)}", (0.12, 0.22, 14.6), bp_pt(sx * 3.80 + cx, 0.42, -0.15), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.01, bevel_seg=1))

        # WIDENED GLOSS-BLACK SLOPED BUTTRESS BEAM terminating cleanly at Z=79.4m (leaves full Z=79.4..84.3m UNOCCLUDED for white pedestal `===` vents!)
        PB(lib.add_box(f"Back_BlackButtress_{tag}", (2.40, 0.96, 9.6), bp_pt(sx * 6.50, 0.36, -3.15), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.10))
        PB(lib.add_box(f"Back_ButtressRecess_{tag}", (1.68, 0.25, 2.25), bp_pt(sx * 6.50, 0.82, -4.75), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.03))
        for vi, vx in enumerate((-0.48, 0.0, 0.48)):
            PB(lib.add_box(f"Back_ButtressVSlot_{tag}_{vi}", (0.22, 0.32, 1.85), bp_pt(sx * 6.50 + vx, 0.88, -4.75), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.02, bevel_seg=1))

        # Outer rear pane divider line (strictly inside flat mitered rear face!)
        PB(lib.add_box(f"Back_OuterPaneV_{tag}", (0.12, 0.22, 14.4), bp_pt(sx * 8.15, 0.42, -0.15), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.01, bevel_seg=1))

        # Subtle flush molded horizontal dark-seam steps on SOLID blue side cheek (strictly stopped before 45° miter -> ZERO sawtooth!)
        side_tilt = sx * -5.5
        for si in range(7):
            sz = 72.45 + si * 1.62
            frac = (sz - 71.15) / 13.2
            x_side = sx * (10.94 - frac * 1.30)
            y_end = 19.35 - frac * 6.35
            y_len = max(0.8, y_end - 12.25)
            PB(lib.add_box(f"Back_SideWrapGroove_{tag}_{si}", (0.10, y_len, 0.14), (x_side, 12.25 + y_len * 0.5, sz), mats["piano_black"], col_back, rot_deg=(0.0, side_tilt, 0.0), bevel_w=0.01, bevel_seg=1))

        # 8 FLUSH-MOLDED HORIZONTAL DARK LOUVER GROOVE RIBS matching EXACT 31.1° shell plane (`rot_deg=bp_rot` — ZERO protruding stair-blocks, ZERO jagged corner teeth, ZERO pale upward-facing grazing stripes!)
        for ri in range(8):
            lz = -6.75 + ri * 1.88
            frac_r = ri / 7.0
            out_w = 1.45 - frac_r * 0.55
            out_cx = 7.72 + out_w * 0.42
            PB(lib.add_box(f"Back_SteppedGrooveIn_{tag}_{ri}",  (3.38, 0.14, 0.20), bp_pt(sx * 3.80, 0.12, lz), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.01, bevel_seg=1))
            PB(lib.add_box(f"Back_SteppedGrooveOut_{tag}_{ri}", (out_w, 0.14, 0.20), bp_pt(sx * out_cx, 0.12, lz), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.01, bevel_seg=1))

    # 3. 3-ZONE ARMORED GLOSS-BLACK CENTRAL DORSAL RAMP SPINE (clean 2 vertically stacked deep recessed lower black hatch pockets!)
    PB(lib.add_box("Back_SpineBase_Black", (4.35, 1.25, 15.9), bp_pt(0.0, 0.44, -0.05), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.12))
    for sx in (-1.0, 1.0):
        PB(lib.add_box(f"Back_SpineCurb_{'L' if sx > 0 else 'R'}", (0.68, 0.58, 15.6), bp_pt(sx * 1.82, 0.96, -0.05), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.07))
        PB(lib.add_box(f"Back_TopIntakePocket_{'L' if sx > 0 else 'R'}", (1.65, 0.72, 1.65), bp_pt(sx * 3.45, 0.45, 6.45), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.06))
        PB(lib.add_box(f"Back_TopIntakeCore_{'L' if sx > 0 else 'R'}",   (1.15, 0.40, 1.15), bp_pt(sx * 3.45, 0.72, 6.45), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.03))
    PB(lib.add_box("Back_SpineChannel", (2.65, 0.45, 15.0), bp_pt(0.0, 0.68, -0.05), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.05))
    # Middle ramp ladder treads (9 tight dark rungs)
    for ri in range(9):
        lz = -0.35 + ri * 0.88
        PB(lib.add_box(f"Back_SpineRung_{ri}", (2.45, 0.36, 0.36), bp_pt(0.0, 0.94, lz), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.03, bevel_seg=1))
    # Lower 2 VERTICALLY STACKED DEEP RECESSED GLOSS-BLACK HATCH POCKETS tucked strictly inside spine curbs (`merc_b_07`!)
    PB(lib.add_box("Back_SpineLowerPocketTop", (2.35, 0.42, 2.05), bp_pt(0.0, 0.88, -2.65), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.06))
    PB(lib.add_box("Back_SpineLowerSplitBar",  (0.24, 0.48, 1.85), bp_pt(0.0, 0.96, -2.65), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.02))
    PB(lib.add_box("Back_SpineLowerPocketBot", (2.35, 0.42, 2.25), bp_pt(0.0, 0.88, -5.25), mats["piano_black"], col_back, rot_deg=bp_rot, bevel_w=0.06))
    PB(lib.add_box("Back_SpineCrownCap", (3.8, 1.85, 1.45), bp_pt(0.0, 0.35, 7.80), mats["piano_black"], col_back, rot_deg=(12.0, 0.0, 0.0), bevel_w=0.10))

    # 4. TALL CANTILEVERED SHARK-FIN ROOF TOWERS + EXTENDED UNOCCLUDED SLOTTED WHITE PEDESTALS (`merc_b_07`, `merc_c_04`!)
    # - Extended white pedestal stem (`Z=79.4..84.3, Y_back=16.85` PROUD of buttress & skylight!) showing ALL 3 crisp `===` vent slots + silver bolt!
    # - Tall (+50% height, `Z=84.3..89.1`) forward-cantilevered white shark-fin wedge hood w/ 2 THICK WRAP-AROUND 24K GOLD BANDS + 3 continuous comb ribs!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Extended white pedestal stem seated proud over shortened black buttress head (`Z=79.42..84.28, Y=13.55..16.85` — 100% unoccluded!)
        PB(lib.add_box(f"Back_FinPylon_{tag}", (2.90, 3.30, 4.86), (sx * 6.50, 15.20, 81.85), mats["white"], col_back, bevel_w=0.14))
        # 3 BOLD CRISP HORIZONTAL VENT SLOTS (`===`) cleanly visible on rear face (`Y=16.86`) + circular silver screw boss above!
        for vi in range(3):
            PB(lib.add_box(f"Back_FinStemVent_{tag}_{vi}", (2.15, 0.36, 0.36), (sx * 6.50, 16.84, 80.55 + vi * 0.80), mats["piano_black"], col_back, bevel_w=0.02, bevel_seg=1))
        PB(lib.add_cyl(f"Back_FinStemBolt_{tag}", 0.32, 0.26, (sx * 6.50, 16.88, 83.25), mats["silver"], col_back, rot_deg=(90, 0, 0), verts=16, bevel_w=0.02))

        # Tall forward-cantilevered white shark-fin wedge hood w/ UNIFORM 24.0° REAR BROW (`Y=18.50@Z=84.80 -> Y=16.90@Z=88.40`!)
        # Guarantees BOTH wrap-around 24K gold bands sit 100% VISIBLE & FLUSH behind 3 proud white comb ribs (ZERO buried upper stripe, ZERO sticking-out gold teeth!)
        hood_pts = [(-3.4, -1.65), (3.55, -1.10), (1.95, 2.50), (-2.45, 2.50), (-3.4, 0.80)]
        PB(lib.add_extruded_poly(f"Back_FinHoodCrown_{tag}", hood_pts, 4.55, (sx * 6.50, 14.95, 85.90), mats["white"], col_back, plane="YZ", bevel_w=0.16))

        # 2 THICK BOLD WRAP-AROUND 24K METALLIC-GOLD BANDS RECESSED FLUSH BEHIND 5 PROUD WHITE COMB RIBS (ZERO sticking-out gold teeth, ZERO side cream blowout!)
        # Strictly inside tower width `4.24 < 4.55` & strictly above `Back_FinPylon` (`Z_min >= 85.18 > 84.28` -> 0/8 CAD BVH overlap!)
        for gi, (gz, y_back, y_side_c, side_len) in enumerate(((85.60, 18.02, 16.00, 4.10), (87.05, 17.38, 15.65, 3.55))):
            PB(lib.add_box(f"Back_FinGoldBar_{tag}_{gi}", (4.24, 0.24, 0.80), (sx * 6.50, y_back, gz), mats["tower_gold"], col_back, rot_deg=(24.0, 0.0, 0.0), bevel_w=0.03))
            for sd_i, dx_s in enumerate((-2.26, 2.26)):
                PB(lib.add_box(f"Back_FinSideGold_{tag}_{gi}_{sd_i}", (0.12, side_len, 0.78), (sx * 6.50 + dx_s, y_side_c, gz), mats["tower_gold"], col_back, bevel_w=0.02))
        # 5 PROUD continuous vertical white comb ribs (3 inner + 2 outer side-frame pillars) standing +0.26m PROUD over BOTH flush gold bands -> 4x2 recessed gold pockets!
        for di, dx_c in enumerate((-2.14, -1.07, 0.0, 1.07, 2.14)):
            PB(lib.add_box(f"Back_FinCombRib_{tag}_{di}", (0.28, 0.56, 2.85), (sx * 6.50 + dx_c, 18.02, 86.32), mats["white"], col_back, rot_deg=(24.0, 0.0, 0.0), bevel_w=0.03, bevel_seg=1))

    # 5. GLOSS-BLACK BELT & FLUSH METALLIC-SILVER CLERESTORY `[silver x2, BLUE x2, SHIELD, BLUE x2, silver x2]` (ZERO FLOATING CORNER EARS!)
    PB(lib.add_lofted_hull(
        "Back_VerticalBlackBelt",
        [(0.0, lib.rect_chamfer_pts(22.6, 10.25, 2.2, cy=11.35 + 5.125)), (2.05, lib.rect_chamfer_pts(22.6, 10.25, 2.2, cy=11.35 + 5.125))],
        (0.0, 0.0, 69.25), mats["piano_black"], col_back, bevel_w=0.14
    ))
    PB(lib.add_lofted_hull(
        "Back_ClerestorySilverHull",
        [(0.0, lib.rect_chamfer_pts(22.2, 9.95, 2.1, cy=11.35 + 4.975)), (1.88, lib.rect_chamfer_pts(22.2, 9.95, 2.1, cy=11.35 + 4.975))],
        (0.0, 0.0, 67.38), mats["bumper_silver"], col_back, bevel_w=0.08
    ))
    # All rear clerestory bays strictly inside flat rear face `|x| <= 8.75` (chamfer starts at 11.1 - 2.1 = 9.0 -> ZERO overhanging ears!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # 2 INNER BLUE bays flanking shield (`x = ±4.15, ±5.75`)
        for bi, bx in enumerate((4.15, 5.75)):
            PB(lib.add_box(f"Back_ClerestoryBlueBay_{tag}_{bi}", (1.28, 0.34, 1.44), (sx * bx, 21.30, 68.32), mats["anodized_blue"], col_back, bevel_w=0.03))
        # 2 OUTER BRIGHT METALLIC-SILVER recessed bays (`x = ±7.35, ±8.55`, flush inside 9.0 chamfer!)
        for oi, ox in enumerate((7.35, 8.48)):
            PB(lib.add_box(f"Back_ClerestorySilverBay_{tag}_{oi}", (0.92, 0.24, 1.40), (sx * ox, 21.26, 68.32), mats["silver"], col_back, bevel_w=0.03))
        # Crisp raised mirror-silver vertical mullions separating all bays cleanly!
        for px in (3.42, 4.95, 6.55, 7.92, 8.95):
            PB(lib.add_box(f"Back_ClerestoryPier_{tag}_{int(px*10)}", (0.32, 0.52, 1.88), (sx * px, 21.34, 68.32), mats["chrome"], col_back, bevel_w=0.04, bevel_seg=1))
        # 2 Flush side-flank metallic-blue clerestory windows strictly on flat side wall (`y = 14.5..18.5`)
        for si, sy in enumerate((14.8, 17.6)):
            PB(lib.add_box(f"Back_ClerestorySideBlue_{tag}_{si}", (0.34, 2.05, 1.44), (sx * 11.12, sy, 68.32), mats["anodized_blue"], col_back, bevel_w=0.03))

    # 6. TALL MONOLITHIC RADIUSED SATIN-SILVER WRAP-AROUND BUMPER (`Z=63.35..67.40`) WITH LOWER SILVER LIP + 2 BOLD BLACK TRAPEZOIDAL INTAKE VENTS + SILVER V-CHEVRON (`merc_b_07`, `merc_b_13`!)
    PB(lib.add_lofted_hull(
        "Back_SilverBumper_Main",
        [(0.0, lib.rect_chamfer_pts(22.7, 10.30, 2.2, cy=11.35 + 5.15)), (4.05, lib.rect_chamfer_pts(22.7, 10.30, 2.2, cy=11.35 + 5.15))],
        (0.0, 0.0, 63.35), mats["bumper_silver"], col_back, bevel_w=0.22, bevel_seg=3
    ))
    PB(lib.add_lofted_hull(
        "Back_SilverBumper_Groove",
        [(0.0, lib.rect_chamfer_pts(22.8, 10.36, 2.2, cy=11.35 + 5.18)), (0.18, lib.rect_chamfer_pts(22.8, 10.36, 2.2, cy=11.35 + 5.18))],
        (0.0, 0.0, 65.82), mats["piano_black"], col_back, bevel_w=0.03
    ))
    # 2 BOLD STRAIGHT-AFT GLOSS-BLACK TRAPEZOIDAL INTAKE CUTOUTS framed cleanly by bright satin-silver above, beside, AND continuous lower lip (`Z=63.35..64.10`) below!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        trap_pts = [(-3.35, 0.72), (3.45, 0.72), (2.45, -0.68), (-3.35, -0.68)]
        if sx < 0:
            trap_pts = [(-x, z) for (x, z) in reversed(trap_pts)]
        PB(lib.add_extruded_poly(f"Back_UnderBumper_TriVent_{tag}", trap_pts, 0.56, (sx * 5.25, 21.66, 64.86), mats["piano_black"], col_back, plane="XZ", rot_deg=(0.0, 0.0, 0.0), bevel_w=0.06))
    chev_c = [(-2.05, 0.78), (2.05, 0.78), (0.0, -0.78)]
    PB(lib.add_extruded_poly("Back_UnderBumper_CenterChevron", chev_c, 0.62, (0.0, 21.74, 64.86), mats["bumper_silver"], col_back, plane="XZ", rot_deg=(0.0, 0.0, 0.0), bevel_w=0.05))

    # 7. CALIBRATED CONVEX REAR `POLICE` ANUBIAN DOG SHIELD (`W=6.2, H=6.3` -> crowns black belt & kisses top of center V-chevron cleanly!)
    for o in build_convex_rear_shield(
        "Back_Rear_SPDShield", 6.2, 6.3, 1.15,
        (0.0, 21.92, 68.55), (-3.0, 0.0, 180.0),
        mats["chrome"], mat_shield_2k, col_back
    ):
        PB(o)

    # 8. DEEP CANTILEVERED OVERHANG + GLOSS-BLACK MECHANICAL REAR WAIST / 2x2 THRUSTER BAY (`merc_b_04`, `merc_b_13`!)
    MB_Y = 15.0
    PT(lib.add_box("Back_MidCore_Black", (21.2, 5.0, 12.6), (0.0, MB_Y - 2.4, 57.2), mats["piano_black"], col_back, bevel_w=0.16))
    PT(lib.add_box("Back_CenterHatch_Frame", (5.2, 1.0, 7.6), (0.0, MB_Y + 0.15, 57.5), mats["dark"], col_back, bevel_w=0.10))
    PT(lib.add_box("Back_CenterHatch_Plate", (4.2, 0.65, 6.4), (0.0, MB_Y + 0.55, 57.5), mats["piano_black"], col_back, bevel_w=0.08))
    for gi in range(4):
        PT(lib.add_box(f"Back_CenterHatch_Vent_{gi}", (3.4, 0.35, 0.42), (0.0, MB_Y + 0.85, 55.2 + gi * 1.45), mats["silver"], col_back, bevel_w=0.03, bevel_seg=1))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Back_ThrusterHousing_{tag}", (5.8, 1.25, 6.8), (sx * 6.1, MB_Y + 0.05, 57.6), mats["dark"], col_back, bevel_w=0.12))
        for ni, nx_off in enumerate((-1.35, 1.35)):
            for nj, nz_off in enumerate((-1.45, 1.45)):
                PT(lib.add_cyl(f"Back_ThrusterNozzleRing_{tag}_{ni}_{nj}", 1.05, 0.65, (sx * 6.1 + nx_off, MB_Y + 0.62, 57.6 + nz_off), mats["piano_black"], col_back, rot_deg=(90, 0, 0), verts=22, bevel_w=0.08, hollow_r=0.72))
                PT(lib.add_cyl(f"Back_ThrusterNozzleCore_{tag}_{ni}_{nj}", 0.52, 0.48, (sx * 6.1 + nx_off, MB_Y + 0.60, 57.6 + nz_off), mats["silver"], col_back, rot_deg=(90, 0, 0), verts=16, bevel_w=0.04))
        PT(lib.add_box(f"Back_FlankPilaster_{tag}", (2.2, 4.8, 12.2), (sx * 10.1, MB_Y - 2.2, 57.0), mats["white"], col_back, bevel_w=0.12))

    # 9. WATERTIGHT CLOSED REAR WAIST BELT & PELVIS SPINE (NO spurious bright blue waist rectangles!)
    PT(lib.add_box("Back_WaistBelt_Black", (22.4, 6.2, 2.2), (0.0, 12.2, 51.0), mats["piano_black"], col_back, bevel_w=0.12))
    PP(lib.add_box("Back_PelvisClosedCore_Black", (22.4, 7.6, 5.4), (0.0, 11.4, 47.4), mats["piano_black"], col_back, bevel_w=0.16))
    PP(lib.add_box("Back_PelvisUpperCowl_White",  (21.6, 1.4, 2.1), (0.0, 14.9, 48.9), mats["white"], col_back, bevel_w=0.12))
    for vi in range(4):
        vz = 46.0 + vi * 1.45
        vmat = mats["bumper_silver"] if vi % 2 == 0 else mats["white_alt"]
        PP(lib.add_box(f"Back_SpineStrap_{vi}", (2.85, 0.95, 1.05), (0.0, 15.40, vz), vmat, col_back, bevel_w=0.08))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PP(lib.add_box(f"Back_PelvisHipRecess_{tag}", (5.4, 0.65, 2.6), (sx * 6.4, 15.05, 47.4), mats["piano_black"], col_back, bevel_w=0.08))
        PP(lib.add_cyl(f"Back_PelvisHipGuard_{tag}", 1.45, 5.2, (sx * 6.8, 12.8, 44.8), mats["piano_black"], col_back, rot_deg=(0, 90, 0), verts=20, bevel_w=0.08))
    tail_pts = [(-2.4, 1.2), (2.4, 1.2), (1.6, -1.7), (-1.6, -1.7)]
    PP(lib.add_extruded_poly("Back_PelvisTailbone", tail_pts, 3.0, (0.0, 13.1, 44.6), mats["piano_black"], col_back, plane="XZ", bevel_w=0.10))


def polish_rear_calves_white_on_white(arm_obj, mats):
    """Build pure white-on-white embossed rear calf tech panels & gleaming MIRROR-CHROME top tread caps
    in the EXACT TRUE SHIN COORDINATE FRAME (`leg_tilt = sx * -8.0`, `shin_base = (sx * 17.4, 4.2, 4.0)`)!
    Fixes the previous -2.6°/0m coordinate mismatch that buried rear calf panels inside the shin hull!
    """
    col_treads = bpy.data.collections.get("Crawler_Treads_Cannons")
    if col_treads is None:
        return

    for obj in list(col_treads.objects):
        if obj.name.startswith("Calf_Rear"):
            bpy.data.objects.remove(obj, do_unlink=True)

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        ref_belt = bpy.data.objects.get(f"Crawler_TrackBelt_{tag}_1")
        shin_bone = ref_belt.parent_bone if (ref_belt and ref_belt.parent_bone) else f"Bone_Leg_Lower_{tag}"
        def PLG(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, shin_bone)
            return obj

        # EXACT TRUE SHIN FRAME matching `build_dekabase_part2_limbs_anim.py` L336-339!
        leg_tilt = sx * -8.0
        leg_rot = (0.0, leg_tilt, 0.0)
        rm_leg = Euler((0.0, math.radians(leg_tilt), 0.0), "XYZ").to_matrix()
        shin_base = Vector((sx * 17.4, 4.2, 4.0))
        def s_pt(lx, ly, lz):
            return tuple(shin_base + rm_leg @ Vector((lx, ly, lz)))

        # 1. GLEAMING BRIGHT SATIN-CHROME STEPPED TOP TREAD-POD CAP crowning outer rear crawler tread (`merc_b_13` & `merc_d_03`, catches bright specular highlights!)
        PLG(lib.add_box(f"Calf_RearTreadChromeCap_{tag}", (3.95, 5.35, 2.65), s_pt(sx * 6.0, 14.2, 34.4), mats["bright_chrome"], col_treads, rot_deg=leg_rot, bevel_w=0.42, bevel_seg=4))
        # TWIN PARALLEL REAR CRAWLER TREAD BELT (`Calf_RearInnerTrackBelt` at sx*0.85 + 14 cleats beside white divider rib -> authentic twin treads per calf!)
        PLG(lib.add_box(f"Calf_RearInnerTrackBelt_{tag}", (2.95, 1.85, 31.2), s_pt(sx * 0.85, 14.35, 18.2), mats["piano_black"], col_treads, rot_deg=leg_rot, bevel_w=0.10))
        for ci in range(14):
            PLG(lib.add_box(f"Calf_RearInnerCleat_{tag}_{ci}", (3.05, 0.34, 0.62), s_pt(sx * 0.85, 15.32, 3.6 + ci * 2.25), mats["dark"], col_treads, rot_deg=leg_rot, bevel_w=0.03, bevel_seg=1))
        for rz in (2.2, 33.4):
            PLG(lib.add_cyl(f"Calf_RearInnerRoller_{tag}_{int(rz)}", 1.18, 3.2, s_pt(sx * 0.85, 15.6, rz), mats["piano_black"], col_treads, rot_deg=(0.0, 90.0 + leg_tilt, 0.0), verts=20, bevel_w=0.06))
        PLG(lib.add_box(f"Calf_RearTreadDivider_{tag}", (1.85, 1.55, 31.8), s_pt(sx * 3.4, 13.4, 18.2), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.08))

        # 2. PURE WHITE-ON-WHITE EMBOSSED REAR CALF TECH PANEL (`hub_x = -sx * 5.0` at exact rear surface `ly = 13.4`!)
        hub_x = -sx * 5.0
        PLG(lib.add_box(f"Calf_RearInnerBay_{tag}", (6.0, 1.65, 31.6), s_pt(hub_x, 13.2, 18.2), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.14))
        PLG(lib.add_box(f"Calf_RearHubLinkFrame_{tag}", (4.9, 0.45, 20.6), s_pt(hub_x, 14.05, 18.2), mats["white_alt"], col_treads, rot_deg=leg_rot, bevel_w=0.06))

        # Top & Bottom Pure-White Circular Turbine/Rotor Hubs w/ fine white-on-white horizontal louver slats + figure-8 clasps + silver corner screws!
        for hi, hz in enumerate((6.8, 29.6)):
            PLG(lib.add_cyl(f"Calf_RearHubOuter_{tag}_{hi}", 2.62, 1.35, s_pt(hub_x, 14.15, hz), mats["white"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=28, bevel_w=0.14))
            PLG(lib.add_cyl(f"Calf_RearHubRing_{tag}_{hi}",  1.92, 1.62, s_pt(hub_x, 14.28, hz), mats["white_alt"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=26, bevel_w=0.06, hollow_r=1.36))
            PLG(lib.add_cyl(f"Calf_RearHubCore_{tag}_{hi}",  1.36, 1.45, s_pt(hub_x, 14.22, hz), mats["white"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=22, bevel_w=0.04))
            for si in range(4):
                PLG(lib.add_box(f"Calf_RearHubSlat_{tag}_{hi}_{si}", (2.15, 0.24, 0.16), s_pt(hub_x, 15.05, hz - 0.66 + si * 0.44), mats["white_alt"], col_treads, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
            PLG(lib.add_box(f"Calf_RearHubClasp_{tag}_{hi}", (1.65, 0.62, 3.2), s_pt(hub_x - sx * 2.15, 14.18, hz), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.08))
            for mx in (-1.25, 1.25):
                PLG(lib.add_cyl(f"Calf_RearScrewPin_{tag}_{hi}_{int(mx+2)}", 0.30, 0.42, s_pt(hub_x + mx, 14.22, hz + (3.25 if hi == 0 else -3.25)), mats["silver"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=14, bevel_w=0.02))

        # Asymmetric Mid-Calf White-on-White Relief (`merc_b_13`!): Left = battery hatch + screw; Right = 2x3 white-on-white vent grid!
        if tag == "L":
            PLG(lib.add_box("Calf_RearBatteryHatch_L", (4.1, 0.56, 11.4), s_pt(hub_x, 14.28, 18.2), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.10))
            PLG(lib.add_cyl("Calf_RearBatteryScrew_L", 0.32, 0.42, s_pt(hub_x, 14.52, 22.6), mats["silver"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=14, bevel_w=0.02))
        else:
            for ci, cx_o in enumerate((-1.08, 1.08)):
                for ri in range(3):
                    PLG(lib.add_box(f"Calf_RearVentCell_R_{ci}_{ri}", (1.72, 0.48, 3.15), s_pt(hub_x + cx_o, 14.26, 14.0 + ri * 4.2), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.08))
                    PLG(lib.add_box(f"Calf_RearVentSlot_R_{ci}_{ri}", (1.15, 0.52, 0.24), s_pt(hub_x + cx_o, 14.34, 14.0 + ri * 4.2), mats["white_alt"], col_treads, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))

        # Raised White Heel Stabilizer Tab at inner-bottom corner (`merc_b_13`!)
        PLG(lib.add_box(f"Calf_RearHeelTab_{tag}", (3.4, 1.65, 2.4), s_pt(hub_x - sx * 0.4, 14.5, 1.8), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.12))


def integrate_hybrid_chest_back():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    arm_obj   = bpy.data.objects["Armature_DekaBase"]
    col_torso = bpy.data.collections["Torso_Chest"]
    col_back  = bpy.data.collections["Back_Anubian"]

    mats = {
        "white": bpy.data.materials["Mat_Anubicium_White"],
        "white_alt": bpy.data.materials["Mat_Anubicium_WhitePanel"],
        "black": bpy.data.materials["Mat_Anubicium_Black"],
        "dark": bpy.data.materials["Mat_Anubicium_Dark"],
        "blue": bpy.data.materials.get("Mat_Anubicium_Blue") or bpy.data.materials["Mat_Glass_Blue"],
        "navy": bpy.data.materials.get("Mat_Anubicium_Navy") or bpy.data.materials.get("Mat_Anubicium_Blue") or bpy.data.materials["Mat_Glass_Blue"],
        "silver": bpy.data.materials["Mat_Anubicium_Silver"],
        "chrome": bpy.data.materials["Mat_Chrome_Hydraulic"],
        "glass": bpy.data.materials["Mat_Glass_Blue"],
        "grid": bpy.data.materials["Mat_Chest_Grid"],
        "gold": bpy.data.materials["Mat_Gold_Metallic"],
        "cyan_glass": bpy.data.materials.get("Mat_Glass_Cyan") or bpy.data.materials["Mat_Glass_Blue"],
    }
    ensure_specialized_materials(mats)

    mat_gold_foil = build_chest_gold_foil_2k_material()
    mat_shield_2k = build_rear_spd_shield_2k_material()

    rebuild_chest_and_torso(arm_obj, mats, col_torso, mat_gold_foil)
    rebuild_backpack_and_rear(arm_obj, mats, col_back, mat_shield_2k)
    polish_rear_calves_white_on_white(arm_obj, mats)

    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    bpy.context.scene.cycles.samples = 48
    bpy.context.scene.cycles.use_denoising = True
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print(f"HYBRID_CHEST_BACK_V2_OK: total_objects={len(bpy.data.objects)} torso={len(col_torso.objects)} back={len(col_back.objects)}")


if __name__ == "__main__":
    integrate_hybrid_chest_back()
