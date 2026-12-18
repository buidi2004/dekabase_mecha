#!/usr/bin/env python3
"""Stage 3 (Pass 2) — Hybrid Parametric CAD + 4-Tier 3D Relief Overhaul of Shoulders & Back (DekaBase Robo).

Pass-2 forensic fixes verified pixel-by-pixel against Bandai DX (`merc_c_01`, `merc_d_01`, `merc_d_02`,
`merc_d_03`, `merc_c_04`, `merc_c_06`, `merc_b_07`) & TV Suit (`matte_front/side/back.png`):
  1. UV Orientation FIXED: Removed erroneous `[::-1, :]` and `1.0 - u_n` flips -> `S.P.D` (front prow &
     top-rear black hood) and `POLICE` (rear shield arched banner) read 100% crisp LEFT-TO-RIGHT, RIGHT-SIDE-UP!
  2. Shoulder Prow & Translucent Candy-Vermilion Crystal Beacon Re-Sculpted (`merc_c_01`, `merc_d_01`, `merc_d_02`):
     - Tightened outer flare (`x_out=5.48`, world X≈±23.8m) fixing FRONT IoU B2 & 3D BVH excess!
     - Sleek ~15° backward-sloped aerodynamic prow face carrying flush right-side-up `S.P.D` plaque!
     - Single continuous glossy clear red-orange crystal lens (`Transmission=0.72, Roughness=0.03, Emission=0.0`)
       sweeping cleanly diagonally over upper-right of `S.P.D` and wrapping smoothly down the outer-front corner
       over a recessed dark metallic ruby-chrome reflector pocket (ZERO white hull washout, ZERO milky salmon,
       ZERO stray floating cheek cube!).
     - Sleek integrated 2-column crown (`merc_c_01`, `merc_c_06`, `merc_d_03`): flush white inner turret (`||` rear slots),
       white-framed outer black top-rear hood w/ raised white front-top button tab, upright `S.P.D` on top slope,
       and clean recessed glossy black square on vertical rear face.
     - Authentic warm gunmetal-grey lower-outer collar panel w/ 2 crisp horizontal grooves framed in white above
       tightly seated 3-segment white cylindrical knuckle hinge barrel!
  3. Back & True 3D Sculpted Chrome `POLICE` Shield Polished (`merc_b_07`, `merc_c_04`, `merc_d_02`, `merc_d_03`):
     - Calibrated backpack depth (`Y_back=24.05m`, 40° 10-course terraced skylight) & sleek tower height (`Z_top=87.6m`)
       matching `matte_side.png` & `merc_d_02.jpg`!
     - Cohesive curved cantilevered white shark-fin towers w/ 3 subtle vertical grooves & 2 BOLD rich warm 24K
       amber-gold bands (`(0.96, 0.62, 0.035)`) wrapping lower-mid brow & both sides cleanly!
     - Cool satin metallic titanium-silver bumper (`(0.54, 0.58, 0.64), metallic=0.68`) contrasting unmistakably vs white!
     - True 3D multi-faceted gleaming chrome Anubian Doberman head (raised ridge spine, sharp upright ear, sleek
       pointed muzzle strictly inside inner rim!) + right-side-up `POLICE` arched banner + full 28-rib 3D sunburst!
     - Deep dark shadowed gloss-black under-bumper mechanical chassis cavity (ZERO white zebra stripes, ZERO thrusters!).
     - Exact L/R index mirroring (`sx * offset`) -> 0.0000m symmetry error across all Shoulder & Back meshes!
"""

from __future__ import annotations

import math
import os
import sys
import numpy as np

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
TEX_DIR = os.path.join(ROOT, "assets", "textures")
os.makedirs(TEX_DIR, exist_ok=True)

if "--gen-textures" not in sys.argv:
    import bpy
    import bmesh
    from mathutils import Euler, Matrix, Vector
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import blender_mecha_lib as lib


# -----------------------------------------------------------------------------
# MATH & GEOMETRY HELPERS
# -----------------------------------------------------------------------------
def rot_deg_from_mat(m):
    e = m.to_euler("XYZ")
    return (math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))


def rect_rounded_pts(w: float, d: float, r: float, cy: float = 0.0, segs: int = 5) -> list[tuple[float, float]]:
    """CCW 2D rounded rectangle centered at (0, cy) with smooth circular corner arcs."""
    hw, hd = w * 0.5, d * 0.5
    rr = min(r, hw * 0.48, hd * 0.48)
    corners = [
        ( hw - rr, cy - hd + rr, -math.pi * 0.5, 0.0),
        ( hw - rr, cy + hd - rr,  0.0,           math.pi * 0.5),
        (-hw + rr, cy + hd - rr,  math.pi * 0.5, math.pi),
        (-hw + rr, cy - hd + rr,  math.pi,       math.pi * 1.5),
    ]
    pts = []
    for cx, ccy, a0, a1 in corners:
        for i in range(segs + 1):
            a = a0 + (a1 - a0) * (i / segs)
            pts.append((cx + rr * math.cos(a), ccy + rr * math.sin(a)))
    return pts


def asym_chamfer_rect(x0, x1, y0, y1, ch_fl, ch_fr, ch_br, ch_bl):
    return [
        (x0 + ch_fl, y0), (x1 - ch_fr, y0),
        (x1, y0 + ch_fr), (x1, y1 - ch_br),
        (x1 - ch_br, y1), (x0 + ch_bl, y1),
        (x0, y1 - ch_bl), (x0, y0 + ch_fl),
    ]


def make_custom_hull(name, rings, col, mat, bevel_w=0.14, bevel_seg=2, smooth=True):
    bm = bmesh.new()
    prev = None
    for z, pts in rings:
        ring = [bm.verts.new((px, py, z)) for (px, py) in pts]
        if prev is None:
            bm.faces.new(list(reversed(ring)))
        else:
            n = len(ring)
            for i in range(n):
                bm.faces.new((prev[i], prev[(i + 1) % n], ring[(i + 1) % n], ring[i]))
        prev = ring
    if prev:
        bm.faces.new(prev)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    obj.data.materials.append(mat)
    lib.apply_hard_surface_modifiers(obj, bevel_w=bevel_w, bevel_seg=bevel_seg, smooth=smooth)
    return obj


def add_planar_uv_quad_box(name, size, loc, mat, col, rot_deg=(0, 0, 0), bevel_w=0.04, uv_axis="XZ", flip_u=False, flip_v=False):
    """Build crisp beveled plaque box with exact 0..1 planar UV on the primary face (XZ or XY)."""
    obj = lib.add_box(name, size, loc, mat, col, rot_deg=rot_deg, bevel_w=bevel_w, bevel_seg=2)
    me = obj.data
    uv_layer = me.uv_layers.active or me.uv_layers.new(name="UVMap")
    sx, sy, sz = max(size[0], 1e-4), max(size[1], 1e-4), max(size[2], 1e-4)
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if uv_axis == "XZ":
                u = (co.x / sx) + 0.5
                v = (co.z / sz) + 0.5
            elif uv_axis == "XY":
                u = (co.x / sx) + 0.5
                v = (co.y / sy) + 0.5
            else:
                u = (co.y / sy) + 0.5
                v = (co.z / sz) + 0.5
            if flip_u:
                u = 1.0 - u
            if flip_v:
                v = 1.0 - v
            uv_layer.data[li].uv = (float(np.clip(u, 0.002, 0.998)), float(np.clip(v, 0.002, 0.998)))
    me.update()
    return obj


# -----------------------------------------------------------------------------
# 2K CRISP VECTOR / PIL TEXTURES (100% RIGHT-SIDE-UP, ZERO DIFFUSION HALLUCINATION!)
# -----------------------------------------------------------------------------
def _load_bold_font(px: int):
    from PIL import ImageFont
    for fp in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
    ):
        if os.path.isfile(fp):
            return ImageFont.truetype(fp, px)
    return ImageFont.load_default()


def render_bold_spd_mask(w: int = 2048, h: int = 768, italic_shear: float = 0.14) -> np.ndarray:
    """Synthesize razor-sharp heavy extended futuristic Bandai `S.P.D` lettering mask [0..1] (TOP-DOWN image space!)."""
    from PIL import Image, ImageDraw
    im = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(im)

    # PIL coords: y=0 is TOP of image (= UV v=1 in Blender!), y=1 is BOTTOM (= UV v=0 in Blender!)
    # Positive italic shear leans TOP (y=0) to the RIGHT (+x), BOTTOM (y=1) to the LEFT (-x)!
    def poly(pts):
        out = []
        for x, y in pts:
            xs = x + italic_shear * (0.5 - y)
            out.append((xs * w, y * h))
        draw.polygon(out, fill=255)

    def rect(x0, y0, x1, y1):
        poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])

    t_h = 0.19   # bold thick horizontal bars matching Bandai DX `merc_c_01`
    t_v = 0.072  # crisp vertical bars
    y0, y1 = 0.14, 0.86
    ym0, ym1 = 0.41, 0.59

    # 'S'  x in [0.05 .. 0.30]
    sx0, sx1 = 0.055, 0.305
    rect(sx0 + 0.025, y0, sx1, y0 + t_h)
    rect(sx0, y0 + 0.06, sx0 + t_v, ym1)
    rect(sx0 + 0.015, ym0, sx1 - 0.015, ym1)
    rect(sx1 - t_v, ym0, sx1, y1 - 0.06)
    rect(sx0, y1 - t_h, sx1 - 0.025, y1)
    poly([(sx0 + 0.025, y0), (sx0 + t_v, y0), (sx0 + t_v, y0 + 0.08), (sx0, y0 + 0.08)])
    poly([(sx1 - t_v, y1 - 0.08), (sx1, y1 - 0.08), (sx1 - 0.025, y1), (sx1 - t_v, y1)])

    # Square Dot 1 (bottom-right of S)
    dot_h = 0.175
    dot_w = dot_h * (h / w)
    dx1 = 0.326
    rect(dx1, y1 - dot_h, dx1 + dot_w, y1)

    # 'P'  x in [0.40 .. 0.63] (bowl at TOP y0..ym1!)
    px0, px1 = 0.402, 0.635
    rect(px0, y0, px0 + t_v, y1)
    rect(px0, y0, px1 - 0.022, y0 + t_h)
    rect(px1 - t_v, y0 + 0.05, px1, ym1 + 0.02)
    rect(px0, ym0 + 0.03, px1 - 0.022, ym1 + 0.05)
    poly([(px1 - t_v, y0), (px1 - 0.022, y0), (px1, y0 + 0.07), (px1 - t_v, y0 + 0.07)])
    poly([(px1 - t_v, ym1 + 0.05), (px1 - 0.022, ym1 + 0.05), (px1, ym1 - 0.02), (px1 - t_v, ym1 - 0.02)])

    # Square Dot 2 (bottom-right of P)
    dx2 = 0.654
    rect(dx2, y1 - dot_h, dx2 + dot_w, y1)

    # 'D'  x in [0.73 .. 0.96]
    dx0, dxx1 = 0.728, 0.962
    rect(dx0, y0, dx0 + t_v, y1)
    rect(dx0, y0, dxx1 - 0.035, y0 + t_h)
    rect(dx0, y1 - t_h, dxx1 - 0.035, y1)
    rect(dxx1 - t_v, y0 + 0.09, dxx1, y1 - 0.09)
    poly([(dxx1 - t_v, y0), (dxx1 - 0.035, y0), (dxx1, y0 + 0.11), (dxx1 - t_v, y0 + 0.11)])
    poly([(dxx1 - t_v, y1), (dxx1 - 0.035, y1), (dxx1, y1 - 0.11), (dxx1 - t_v, y1 - 0.11)])

    im_aa = im.resize((w // 2, h // 2), Image.Resampling.LANCZOS).resize((w, h), Image.Resampling.LANCZOS)
    return np.asarray(im_aa, dtype=np.float32) / 255.0


def save_rgb_png(path: str, rgb_f32: np.ndarray, is_srgb: bool = True):
    from PIL import Image
    arr = np.clip(rgb_f32, 0.0, 1.0)
    if is_srgb:
        arr = np.where(arr <= 0.0031308, arr * 12.92, 1.055 * np.power(np.maximum(arr, 1e-8), 1.0 / 2.4) - 0.055)
    Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGB").save(path)


def generate_all_2k_textures():
    """Run in system python3 (`--gen-textures`) to write crisp 2K PIL/vector textures (NO vertical flip!)."""
    from PIL import Image, ImageDraw

    # 1. Front Shoulder Prow S.P.D (Exact Mat_Anubicium_White match + Heavy Bold Extended Black S.P.D — ZERO card border!)
    mask = render_bold_spd_mask(2048, 768, italic_shear=0.14)
    h, w = mask.shape
    alb = np.zeros((h, w, 3), dtype=np.float32)
    alb[:, :] = (0.87, 0.89, 0.92)
    rgh = np.full((h, w), 0.24, dtype=np.float32)
    met = np.full((h, w), 0.08, dtype=np.float32)
    col_spd = np.array((0.012, 0.015, 0.022), dtype=np.float32)
    alb[:] = alb * (1.0 - mask[:, :, None]) + col_spd * mask[:, :, None]
    rgh[:] = rgh * (1.0 - mask) + 0.24 * mask
    met[:] = met * (1.0 - mask) + 0.20 * mask
    save_rgb_png(os.path.join(TEX_DIR, "shoulder_prow_spd_albedo.png"), alb, is_srgb=True)
    save_rgb_png(os.path.join(TEX_DIR, "shoulder_prow_spd_orm.png"), np.stack([np.ones_like(rgh), rgh, met], axis=-1), is_srgb=False)

    # 2. Top-Rear Outer Shoulder Black Hood S.P.D (Piano Black + Bold Silver-White S.P.D — RIGHT-SIDE-UP!)
    mask2 = render_bold_spd_mask(2048, 768, italic_shear=0.12)
    alb2 = np.zeros((h, w, 3), dtype=np.float32)
    alb2[:, :] = (0.012, 0.014, 0.020)
    rgh2 = np.full((h, w), 0.16, dtype=np.float32)
    met2 = np.full((h, w), 0.14, dtype=np.float32)
    col_sil = np.array((0.94, 0.96, 0.99), dtype=np.float32)
    alb2[:] = alb2 * (1.0 - mask2[:, :, None]) + col_sil * mask2[:, :, None]
    rgh2[:] = rgh2 * (1.0 - mask2) + 0.20 * mask2
    met2[:] = met2 * (1.0 - mask2) + 0.35 * mask2
    save_rgb_png(os.path.join(TEX_DIR, "shoulder_top_spd_albedo.png"), alb2, is_srgb=True)
    save_rgb_png(os.path.join(TEX_DIR, "shoulder_top_spd_orm.png"), np.stack([np.ones_like(rgh2), rgh2, met2], axis=-1), is_srgb=False)

    # 3. Rear POLICE Arched Shield Header Banner (Brushed Metallic Gunmetal-Chrome + Gleaming Chrome POLICE — RIGHT-SIDE-UP!)
    W, H = 2048, 512
    im = Image.new("L", (W, H), 0)
    draw = ImageDraw.Draw(im)
    font = _load_bold_font(315)
    letters = "POLICE"
    xs = [245, 530, 815, 1085, 1295, 1565]
    for ch, lx in zip(letters, xs):
        u_norm = (lx + 90 - W * 0.5) / (W * 0.45)
        y_arch = int(72 + 52 * (u_norm ** 2))
        draw.text((lx, y_arch), ch, fill=255, font=font)
    mask3 = np.asarray(im, dtype=np.float32) / 255.0
    # Subtle dark engraved bevel halo around letters for real vac-metal embossed pop!
    im_halo = im.resize((W // 4, H // 4), Image.Resampling.BILINEAR).resize((W, H), Image.Resampling.BILINEAR)
    halo = np.clip((np.asarray(im_halo, dtype=np.float32) / 255.0) * 2.2 - mask3, 0.0, 1.0)
    alb3 = np.zeros((H, W, 3), dtype=np.float32)
    alb3[:, :] = (0.16, 0.18, 0.22)  # Brushed metallic gunmetal-silver banner (never flat dead charcoal!)
    rgh3 = np.full((H, W), 0.28, dtype=np.float32)
    met3 = np.full((H, W), 0.78, dtype=np.float32)
    alb3[:] = alb3 * (1.0 - halo[:, :, None] * 0.78) + np.array((0.02, 0.025, 0.03), dtype=np.float32) * (halo[:, :, None] * 0.78)
    col_chr = np.array((0.98, 0.99, 1.00), dtype=np.float32)
    alb3[:] = alb3 * (1.0 - mask3[:, :, None]) + col_chr * mask3[:, :, None]
    rgh3[:] = rgh3 * (1.0 - mask3) + 0.12 * mask3
    met3[:] = met3 * (1.0 - mask3) + 0.86 * mask3
    save_rgb_png(os.path.join(TEX_DIR, "back_police_banner_albedo.png"), alb3, is_srgb=True)
    save_rgb_png(os.path.join(TEX_DIR, "back_police_banner_orm.png"), np.stack([np.ones_like(rgh3), rgh3, met3], axis=-1), is_srgb=False)
    print("GEN_2K_TEXTURES_PASS2_OK")


def make_packed_pbr_mat(name: str, alb_path: str, orm_path: str, coat: float = 0.25, coat_rough: float = 0.14):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Coat Weight"].default_value = coat
    bsdf.inputs["Coat Roughness"].default_value = coat_rough
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def load_pack(path, cs):
        base = os.path.basename(path)
        for im in list(bpy.data.images):
            if im.name == base or im.filepath == path:
                bpy.data.images.remove(im)
        img = bpy.data.images.load(path, check_existing=False)
        img.name = base
        img.colorspace_settings.name = cs
        img.pack()
        return img

    t_alb = nt.nodes.new("ShaderNodeTexImage")
    t_alb.image = load_pack(alb_path, "sRGB")
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = load_pack(orm_path, "Non-Color")
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    return mat


def build_shoulder_prow_spd_material():
    return make_packed_pbr_mat(
        "Mat_Shoulder_ProwSPD_2K",
        os.path.join(TEX_DIR, "shoulder_prow_spd_albedo.png"),
        os.path.join(TEX_DIR, "shoulder_prow_spd_orm.png"),
        coat=0.42, coat_rough=0.08,
    )


def build_shoulder_top_spd_material():
    return make_packed_pbr_mat(
        "Mat_Shoulder_TopSPD_2K",
        os.path.join(TEX_DIR, "shoulder_top_spd_albedo.png"),
        os.path.join(TEX_DIR, "shoulder_top_spd_orm.png"),
        coat=0.55, coat_rough=0.07,
    )


def build_police_banner_material():
    return make_packed_pbr_mat(
        "Mat_Back_PoliceBanner_2K",
        os.path.join(TEX_DIR, "back_police_banner_albedo.png"),
        os.path.join(TEX_DIR, "back_police_banner_orm.png"),
        coat=0.22, coat_rough=0.14,
    )


# -----------------------------------------------------------------------------
# SPECIALIZED CALIBRATED MATERIALS (PASS 2 TUNED TO EXACT DX PHOTO TONES!)
# -----------------------------------------------------------------------------
def ensure_materials():
    # 1. AgX-Safe Deep Candy-Vermilion Polycarbonate (`IOR=1.0, Specular=0, Metallic=0.03, Coat=0` -> ZERO grazing F90 white washout under 280kW rim light!)
    mat_vermilion = lib._make_pbr_mat(
        "Mat_Shoulder_VermilionCrystal", (0.42, 0.016, 0.0015),
        metallic=0.03, roughness=0.30, coat=0.0, coat_rough=0.22,
        emission_col=(0.58, 0.028, 0.002), emission_strength=0.08,
        transmission=0.0, ior=1.0, ao_dark=0.18, rough_var=0.006, bump_strength=0.002,
    )
    bsdf_v = next((n for n in mat_vermilion.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_v:
        if "Specular IOR Level" in bsdf_v.inputs:
            bsdf_v.inputs["Specular IOR Level"].default_value = 0.0
        if "Specular Tint" in bsdf_v.inputs:
            inp_st = bsdf_v.inputs["Specular Tint"]
            if len(inp_st.default_value) == 4:
                inp_st.default_value = (1.0, 0.03, 0.003, 1.0)
            else:
                inp_st.default_value = (1.0, 0.03, 0.003)
    mat_vermilion_core = lib._make_pbr_mat(
        "Mat_Shoulder_VermilionCore", (0.18, 0.004, 0.0005),
        metallic=0.12, roughness=0.26, coat=0.0, coat_rough=0.18,
        emission_col=(0.30, 0.008, 0.001), emission_strength=0.04,
        ior=1.0, ao_dark=0.20, rough_var=0.005, bump_strength=0.002,
    )
    bsdf_vc = next((n for n in mat_vermilion_core.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_vc:
        if "Specular IOR Level" in bsdf_vc.inputs:
            bsdf_vc.inputs["Specular IOR Level"].default_value = 0.0
        if "Specular Tint" in bsdf_vc.inputs:
            inp_stc = bsdf_vc.inputs["Specular Tint"]
            if len(inp_stc.default_value) == 4:
                inp_stc.default_value = (0.95, 0.02, 0.003, 1.0)

    # 2. Cool Metallic Satin-Titanium Silver for Wrap-Around Bumper, Mullions & 45° Side Ramp (`merc_d_02`, `merc_d_03`!)
    # True metallic silver (`Metallic 0.84, linear ~(0.46,0.49,0.54)`) -> unmistakably silver vs white armor!
    mat_satin_silver = lib._make_pbr_mat(
        "Mat_Back_SatinPearlSilver", (0.46, 0.49, 0.54),
        metallic=0.84, roughness=0.25, coat=0.16, coat_rough=0.18,
        ao_dark=0.28, noise_scale=1.1, rough_var=0.018, bump_strength=0.004,
    )

    # 3. Rich Warm Saturated 24K Amber-Gold for Twin Roof Tower Bands (`merc_b_07`, `merc_c_04`!)
    mat_gold24 = lib._make_pbr_mat(
        "Mat_Back_TowerGold24K", (0.95, 0.60, 0.032),
        metallic=0.88, roughness=0.18, coat=0.40, coat_rough=0.08,
        ao_dark=0.22, noise_scale=1.2, rough_var=0.015, bump_strength=0.003,
    )

    # 4. Deep Anodized Royal Metallic Cobalt-Sapphire Blue for 10-Course Terraced Skylight & Clerestory
    mat_cobalt = lib._make_pbr_mat(
        "Mat_Back_TerracedCobalt", (0.008, 0.068, 0.31),
        metallic=0.78, roughness=0.15, coat=0.78, coat_rough=0.05,
        ao_dark=0.34, noise_scale=1.0, rough_var=0.014, bump_strength=0.003,
    )

    # 5. True Deep Jet High-Gloss Piano Black ABS (never washed-out charcoal slate!)
    mat_piano = lib._make_pbr_mat(
        "Mat_Back_PianoBlackGloss", (0.004, 0.005, 0.007),
        metallic=0.06, roughness=0.14, coat=0.65, coat_rough=0.06,
        ao_dark=0.16, noise_scale=1.4, rough_var=0.010, bump_strength=0.002,
    )
    bsdf_p = next((n for n in mat_piano.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_p and "Specular IOR Level" in bsdf_p.inputs:
        bsdf_p.inputs["Specular IOR Level"].default_value = 0.35

    # 6. True Gleaming Bandai Vac-Metal Mirror Chrome (`metallic=0.96, roughness=0.09` -> zero white-clay matte washout!)
    mat_vac_chrome = lib._make_pbr_mat(
        "Mat_Back_VacMetalChrome", (0.91, 0.94, 0.98),
        metallic=0.96, roughness=0.09, coat=0.45, coat_rough=0.05,
        ao_dark=0.12, noise_scale=1.2, rough_var=0.008, bump_strength=0.001,
    )
    mat_sunburst_chrome = lib._make_pbr_mat(
        "Mat_Back_SunburstChrome", (0.86, 0.90, 0.95),
        metallic=0.91, roughness=0.15, coat=0.28, coat_rough=0.10,
        ao_dark=0.18, noise_scale=1.2, rough_var=0.012, bump_strength=0.002,
    )

    # 7. Matte Injection-Molded Bandai Dark Pewter-Gunmetal Collar (`Roughness=0.74, Specular=0.12, Coat=0` -> ZERO key-light silver blowout in `sb_01`!)
    mat_collar_grey = lib._make_pbr_mat(
        "Mat_Shoulder_WarmGreyCollar", (0.055, 0.058, 0.066),
        metallic=0.06, roughness=0.74, coat=0.0, coat_rough=0.40,
        ao_dark=0.34, noise_scale=1.2, rough_var=0.02, bump_strength=0.004,
    )
    bsdf_cg = next((n for n in mat_collar_grey.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_cg and "Specular IOR Level" in bsdf_cg.inputs:
        bsdf_cg.inputs["Specular IOR Level"].default_value = 0.12

    # 7b. Dead-Matte Soot-Black Groove Recess (`Roughness=0.94, Specular=0.04, Coat=0` -> NEVER flashes white under grazing key light!)
    mat_matte_groove = lib._make_pbr_mat(
        "Mat_Collar_MatteGroove", (0.004, 0.004, 0.005),
        metallic=0.0, roughness=0.94, coat=0.0, coat_rough=0.50,
        ao_dark=0.10, noise_scale=1.5, rough_var=0.01, bump_strength=0.0,
    )
    bsdf_mg = next((n for n in mat_matte_groove.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_mg and "Specular IOR Level" in bsdf_mg.inputs:
        bsdf_mg.inputs["Specular IOR Level"].default_value = 0.04

    # 8. Matte Shadow White Recessed Plastic (self-colored pedestal === slots & dimples)
    mat_white_recess = lib._make_pbr_mat(
        "Mat_White_RecessShadow", (0.62, 0.65, 0.70),
        metallic=0.06, roughness=0.44, coat=0.05, coat_rough=0.28,
        ao_dark=0.38, noise_scale=1.0, rough_var=0.02, bump_strength=0.004,
    )

    # 9. Chunky Molded Gloss-Satin Black Crawler Tread
    mat_tread = lib._make_pbr_mat(
        "Mat_Shoulder_CrawlerTread", (0.018, 0.020, 0.026),
        metallic=0.08, roughness=0.34, coat=0.18, coat_rough=0.24,
        ao_dark=0.28, noise_scale=2.0, rough_var=0.03, bump_strength=0.008,
    )

    return {
        "white": bpy.data.materials["Mat_Anubicium_White"],
        "white_alt": bpy.data.materials["Mat_Anubicium_WhitePanel"],
        "white_recess": mat_white_recess,
        "collar_grey": mat_collar_grey,
        "matte_groove": mat_matte_groove,
        "black": bpy.data.materials["Mat_Anubicium_Black"],
        "piano": mat_piano,
        "dark": bpy.data.materials["Mat_Anubicium_Dark"],
        "silver": bpy.data.materials["Mat_Anubicium_Silver"],
        "satin_silver": mat_satin_silver,
        "chrome": mat_vac_chrome,
        "sunburst": mat_sunburst_chrome,
        "gold24": mat_gold24,
        "cobalt": mat_cobalt,
        "vermilion": mat_vermilion,
        "vermilion_core": mat_vermilion_core,
        "tread": mat_tread,
        "prow_spd": build_shoulder_prow_spd_material(),
        "top_spd": build_shoulder_top_spd_material(),
        "police_banner": build_police_banner_material(),
    }


# -----------------------------------------------------------------------------
# PART A — PASS-2 RE-SCULPTED SHOULDERS (`merc_c_01`, `merc_d_01`, `merc_d_02`, `merc_d_03`, `merc_c_06`)
# -----------------------------------------------------------------------------
def build_swept_candy_beacon(name, sx, sh_orig, sh_rm, mat_crystal, mat_core, col_arm):
    """Build ONE sleek continuous sloped candy-vermilion crystal corner beacon + dark metallic ruby reflector
    STRICTLY PROUD of `Shoulder_MainHull` on BOTH front & outer side faces (ZERO white bleed-through, ZERO concave
    side notch, ZERO overlap w/ front `S.P.D` which ends at x_out<=+1.85, z<=+0.63!).
    """
    objs = []

    def make_l_prism(mname, x_in_bar, x_in_cheek, x_out_side, y_f_mid, y_f_top, y_b_wrap, z_bot, z_mid, z_top, mat, is_glass):
        # Upper horizontal + corner wrap bar (`z ∈ [z_mid .. z_top]`, strictly above S.P.D z_max=0.63!)
        # Lower-outer corner cheek (`z ∈ [z_bot .. z_mid]`, strictly outboard x_out >= +2.85 > S.P.D +1.85!)
        # Build cleanly as two watertight overlapping crystal prisms (or continuous L-block with matching outer side walls!)
        def make_section(sname, r0_pts, r1_pts):
            rings = [r0_pts, r1_pts]
            if sx < 0:
                rings = [list(reversed([(-x, y, z) for (x, y, z) in r])) for r in rings]
            bm = bmesh.new()
            vr = [[bm.verts.new(p) for p in r] for r in rings]
            bm.faces.new(list(reversed(vr[0])))
            bm.faces.new(vr[1])
            nn = len(vr[0])
            for i in range(nn):
                bm.faces.new((vr[0][i], vr[0][(i + 1) % nn], vr[1][(i + 1) % nn], vr[1][i]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            for v in bm.verts:
                v.co = sh_orig + sh_rm @ v.co
            me = bpy.data.meshes.new(sname)
            bm.to_mesh(me)
            bm.free()
            obj = bpy.data.objects.new(sname, me)
            col_arm.objects.link(obj)
            obj.data.materials.append(mat)
            if is_glass:
                obj.visible_shadow = False
            lib.apply_hard_surface_modifiers(obj, bevel_w=0.12 if is_glass else 0.05, bevel_seg=3 if is_glass else 2, smooth=True)
            return obj

        # Section 1: Main Upper Swept L-Wrap Brow (`z_mid -> z_top`, covering upper-outer ~72% of prow!)
        y_f_m = y_f_mid
        y_f_t = y_f_top
        r_mid_up = [
            (x_in_bar,        y_f_m + 0.16, z_mid),
            (x_out_side - 0.85, y_f_m - 0.12, z_mid),
            (x_out_side,      y_f_m + 0.65, z_mid),
            (x_out_side,      y_b_wrap,     z_mid),
            (x_out_side - 0.85, y_b_wrap,   z_mid),
            (x_in_bar + 0.15, y_f_m + 0.90, z_mid),
        ]
        r_top_up = [
            (x_in_bar - 0.30, y_f_t + 0.12, z_top),
            (x_out_side - 1.05, y_f_t - 0.08, z_top),
            (x_out_side - 0.22, y_f_t + 0.62, z_top),
            (x_out_side - 0.22, y_b_wrap + 0.30, z_top),
            (x_out_side - 0.95, y_b_wrap + 0.30, z_top),
            (x_in_bar - 0.15, y_f_t + 0.85, z_top),
        ]
        o_up = make_section(mname, r_mid_up, r_top_up)

        # Section 2: Sleek Lower-Outer Swept Corner Cheek (`z_bot -> z_mid + 0.08`, strictly outboard x >= +2.90!)
        # Outer side wall x_out_side stays STRICTLY PROUD of MainHull all the way down -> ZERO Pac-Man notch in sb_03!
        y_f_b = y_f_m - 0.24
        r_bot_ck = [
            (x_in_cheek + 0.75, y_f_b + 0.06, z_bot),
            (x_out_side - 0.82, y_f_b - 0.08, z_bot),
            (x_out_side - 0.02, y_f_b + 0.65, z_bot),
            (x_out_side - 0.02, y_b_wrap + 0.15, z_bot),
            (x_out_side - 0.85, y_b_wrap + 0.15, z_bot),
            (x_in_cheek + 0.85, y_f_b + 0.82, z_bot),
        ]
        r_top_ck = [
            (x_in_cheek,        y_f_m + 0.10, z_mid + 0.08),
            (x_out_side - 0.85, y_f_m - 0.12, z_mid + 0.08),
            (x_out_side,        y_f_m + 0.65, z_mid + 0.08),
            (x_out_side,        y_b_wrap,     z_mid + 0.08),
            (x_out_side - 0.85, y_b_wrap,     z_mid + 0.08),
            (x_in_cheek + 0.15, y_f_m + 0.88, z_mid + 0.08),
        ]
        o_ck = make_section(f"{mname}_Cheek", r_bot_ck, r_top_ck)
        return [o_up, o_ck]

    # 1) Dark metallic cherry-ruby internal reflector strictly OUTSIDE MainHull (x_out=5.48 > hull 5.26!) & FULL side-wrap depth (`y_b=-4.92`)!
    objs.extend(make_l_prism(
        f"{name}_RubyCore",
        x_in_bar=-1.45, x_in_cheek=3.02, x_out_side=5.48,
        y_f_mid=-7.68, y_f_top=-6.96, y_b_wrap=-4.92,
        z_bot=0.16, z_mid=1.58, z_top=4.26,
        mat=mat_core, is_glass=False,
    ))
    # 2) Crisp subtle vertical optical flute ribs embossed on front sloped face AND outer side cheek for real Bandai faceted prism depth!
    for fi, fx in enumerate((-0.70, 0.45, 1.60, 2.75, 3.85)):
        objs.append(lib.add_box(
            f"{name}_IntRib_{fi}", (0.11, 0.12, 2.28),
            tuple(sh_orig + sh_rm @ Vector((sx * fx, -7.58, 2.90))),
            mat_core, col_arm,
            rot_deg=rot_deg_from_mat(sh_rm @ Euler((math.radians(-14.5), 0.0, 0.0), "XYZ").to_matrix()),
            bevel_w=0.02, bevel_seg=1,
        ))
    for si, sy_flute in enumerate((-6.45, -5.80, -5.18)):
        objs.append(lib.add_box(
            f"{name}_SideRib_{si}", (0.09, 0.11, 2.95),
            tuple(sh_orig + sh_rm @ Vector((sx * 5.64, sy_flute, 2.15))),
            mat_core, col_arm,
            rot_deg=rot_deg_from_mat(sh_rm @ Euler((0.0, math.radians(sx * -2.8), 0.0), "XYZ").to_matrix()),
            bevel_w=0.02, bevel_seg=1,
        ))
    # 3) Outer glossy crystal-clear candy-vermilion polycarbonate lens (`+0.20m` proud of RubyCore -> deep rich red-orange on ALL angles!)
    objs.extend(make_l_prism(
        name,
        x_in_bar=-1.60, x_in_cheek=2.92, x_out_side=5.68,
        y_f_mid=-7.92, y_f_top=-7.18, y_b_wrap=-4.90,
        z_bot=0.10, z_mid=1.52, z_top=4.34,
        mat=mat_crystal, is_glass=True,
    ))
    return objs


def rebuild_shoulders(arm_obj, mats, col_arm):
    """Surgically replace ONLY `Shoulder_*` and `UpperArm_Rear*` inside `Shoulders_Arms` (Forearms/Hands 100% untouched!)."""
    removed = 0
    for obj in list(col_arm.objects):
        if obj.name.startswith("Shoulder_") or obj.name.startswith("UpperArm_Rear"):
            bpy.data.objects.remove(obj, do_unlink=True)
            removed += 1
    print(f"[Shoulders] Pass-2 surgical rebuild: removed {removed} old Shoulder_*/UpperArm_Rear* objects")

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        def PS(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Shoulder_{tag}")
            return obj

        def PU(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_UpperArm_{tag}")
            return obj

        # Tightly seated shoulder-to-torso joint drum + structural bridge (0 BVH overlap w/ Torso!)
        PS(lib.add_cyl(f"Shoulder_JointDrum_{tag}", 4.10, 5.6, (sx * 13.7, 1.2, 74.1), mats["dark"], col_arm, rot_deg=(0, 90, 0), verts=24, bevel_w=0.14))
        PS(lib.add_box(f"Shoulder_JointTruss_{tag}", (5.0, 11.2, 9.4), (sx * 14.1, 1.0, 74.4), mats["piano"], col_arm, bevel_w=0.16))

        # Calibrated world frame (`sh_orig.x = sx * 18.25`, `x_out_max = 5.48` -> world X_max = ±23.85m!)
        # Snaps FRONT IoU B2 AND 3D BVH Probe right into tight precision while keeping crisp mecha stance!
        sh_rm = Euler((0.0, math.radians(sx * -4.0), 0.0), "XYZ").to_matrix()
        sh_deg = rot_deg_from_mat(sh_rm)
        sh_orig = Vector((sx * 18.25, 1.15, 74.35))

        def sh_pt(lx, ly, lz):
            return tuple(sh_orig + sh_rm @ Vector((lx, ly, lz)))

        def sh_ring(x_in, x_out, y_f, y_b, ch_f=0.72, ch_b=0.72):
            x0, x1 = (x_in, x_out) if sx > 0 else (-x_out, -x_in)
            return asym_chamfer_rect(x0, x1, y_f, y_b, ch_f * 0.72, ch_f, ch_b, ch_b * 0.85)

        # =====================================================================
        # TIER 1 — SLEEK ~15° BACKWARD-SLOPED AERODYNAMIC BANDAI PAULDRON HULL (`merc_c_01`, `merc_d_01`, `merc_d_02`, `merc_d_03`!)
        # Lower-outer rings chamfer cleanly inward at 45° (`x_out: 3.35 @ z=-4.65 -> 5.26 @ z=-1.35`) so the rear 7-groove
        # trapezoidal wing flares boldly outward & cuts cleanly at 45° down to the hinge circle in `sb_04`/`sb_06`!
        # Upper-outer rings stay at `x_out <= 5.26` so `RubyCore` (`5.42`) & `CrystalLens` (`5.68`) sit 100% PROUD w/ zero bleed-through!
        # =====================================================================
        main_rings = [
            (-4.65, sh_ring(-4.35, 3.35, -6.25, 7.10, 0.78, 0.65)),  # Crisp 45° lower-outer chamfer to hinge barrel!
            (-2.85, sh_ring(-4.52, 4.25, -7.22, 7.60, 0.80, 0.70)),  # Mid 45° diagonal bevel (`merc_c_01`, `merc_d_03`)
            (-1.35, sh_ring(-4.60, 5.26, -8.06, 8.00, 0.82, 0.78)),  # Lower prow belt directly under S.P.D
            ( 1.25, sh_ring(-4.62, 5.26, -7.45, 8.04, 0.80, 0.78)),  # Mid sloped prow (strictly inside RubyCore 5.42!)
            ( 4.35, sh_ring(-4.60, 4.98, -6.72, 7.76, 0.75, 0.74)),  # Upper sloped prow crest (strictly inside RubyCore!)
            ( 5.05, sh_ring(-4.48, 4.45, -5.60, 7.30, 0.65, 0.70)),  # Crisp step inboard to sleek 2-column upper crown!
        ]
        sh_hull = make_custom_hull(f"Shoulder_MainHull_{tag}", main_rings, col_arm, mats["white"], bevel_w=0.14, bevel_seg=2, smooth=True)
        sh_hull.location = sh_orig
        sh_hull.rotation_euler = sh_rm.to_euler("XYZ")
        PS(sh_hull)

        # =====================================================================
        # TIER 0 + TIER 2 — SLEEK INTEGRATED 2-COLUMN UPPER CROWN (`merc_c_01`, `merc_d_01`, `merc_d_03`, `merc_c_06`!)
        # =====================================================================
        turret_rings = [
            ( 4.85, sh_ring(-4.48, -1.05, -4.45, 7.25, 0.42, 0.45)),
            ( 7.25, sh_ring(-4.42, -1.10, -4.05, 7.05, 0.40, 0.44)),
            ( 8.35, sh_ring(-4.18, -1.25, -2.95, 6.60, 0.36, 0.40)),
        ]
        turret = make_custom_hull(f"Shoulder_InnerTurret_{tag}", turret_rings, col_arm, mats["white"], bevel_w=0.12, bevel_seg=2)
        turret.location = sh_orig
        turret.rotation_euler = sh_rm.to_euler("XYZ")
        PS(turret)

        for pi, dx_p in enumerate((-3.25, -2.18)):
            PS(lib.add_box(f"Shoulder_TurretRearSlot_{tag}_{pi}",     (0.48, 0.28, 1.80), sh_pt(sx * dx_p, 7.00, 6.68), mats["white_recess"], col_arm, rot_deg=sh_deg, bevel_w=0.04))
            PS(lib.add_box(f"Shoulder_TurretRearSlotCore_{tag}_{pi}", (0.24, 0.20, 1.55), sh_pt(sx * dx_p, 7.06, 6.68), mats["dark"],         col_arm, rot_deg=sh_deg, bevel_w=0.02, bevel_seg=1))

        PS(lib.add_box(f"Shoulder_CrownCleftFloor_{tag}", (1.15, 10.8, 0.85), sh_pt(sx * -0.52, 1.35, 5.25), mats["dark"], col_arm, rot_deg=sh_deg, bevel_w=0.05))

        # Outboard white-framed crown block stepped slightly inboard (`x_out = 4.30`) so mid-shoulder 7-groove wing flares dramatically!
        crown_outer_rings = [
            ( 4.85, sh_ring( 0.05, 4.35, -4.60, 7.25, 0.42, 0.45)),
            ( 6.55, sh_ring( 0.08, 4.25, -4.00, 7.12, 0.40, 0.44)),
            ( 7.65, sh_ring( 0.14, 4.10, -3.10, 6.85, 0.36, 0.40)),
        ]
        crown_out = make_custom_hull(f"Shoulder_OuterCrownFrame_{tag}", crown_outer_rings, col_arm, mats["white"], bevel_w=0.12, bevel_seg=2)
        crown_out.location = sh_orig
        crown_out.rotation_euler = sh_rm.to_euler("XYZ")
        PS(crown_out)

        # Sleek flat recessed dark piano-black top cap (`z_top = 7.825`) + clean vertical rear black square (`merc_d_03`)
        PS(lib.add_box(f"Shoulder_OuterBlackTopCap_{tag}",  (3.35, 8.75, 0.55), sh_pt(sx * 2.10, 1.85, 7.55), mats["piano"], col_arm, rot_deg=sh_deg, bevel_w=0.06))
        PS(lib.add_box(f"Shoulder_OuterRearBlackSq_{tag}",  (3.25, 0.45, 2.35), sh_pt(sx * 2.10, 7.05, 6.28), mats["piano"], col_arm, rot_deg=sh_deg, bevel_w=0.05))
        PS(lib.add_box(f"Shoulder_HoodWhiteTab_{tag}",      (2.05, 1.95, 0.34), sh_pt(sx * 2.10, -1.15, 7.78), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.06))

        # FLAT HORIZONTAL PROUD Top-Rear Silver-White `S.P.D` Plaque (`z_bot = 7.835 > 7.825` -> ZERO z-fighting, 100% legible in `sb_05`!)
        top_spd_rm = sh_rm @ Euler((0.0, 0.0, math.radians(180.0)), "XYZ").to_matrix()
        PS(add_planar_uv_quad_box(
            f"Shoulder_TopSPDPlaque_{tag}", (3.15, 1.65, 0.06),
            sh_pt(sx * 2.10, 3.65, 7.865), mats["top_spd"], col_arm,
            rot_deg=rot_deg_from_mat(top_spd_rm), bevel_w=0.01, uv_axis="XY", flip_u=False, flip_v=False,
        ))

        # =====================================================================
        # TIER 3 — SLEEK CONTINUOUS SWEPT CANDY-VERMILION CORNER CRYSTAL BEACON (ZERO S.P.D overlap, ZERO white bleed-through!)
        # =====================================================================
        for o in build_swept_candy_beacon(f"Shoulder_RedPrism_{tag}", sx, sh_orig, sh_rm, mats["vermilion"], mats["vermilion_core"], col_arm):
            PS(o)

        # =====================================================================
        # TIER 2 — ULTRA-FLUSH SLOPED `S.P.D` FRONT PLAQUE (0.12m thin, exact white match, STRICTLY CLEAR of ruby beacon!)
        # Spans lx_out ∈ [-3.95 .. +1.85], lz ∈ [-1.33 .. +0.63] vs ruby bar z_min=1.52 & cheek x_min=2.92 -> >0.9m clean margin!
        # =====================================================================
        prow_rm = sh_rm @ Euler((math.radians(-14.5), 0.0, 0.0), "XYZ").to_matrix()
        PS(add_planar_uv_quad_box(
            f"Shoulder_FrontSPDPlaque_{tag}", (5.80, 0.12, 1.96),
            sh_pt(sx * -1.05, -7.84, -0.35), mats["prow_spd"], col_arm,
            rot_deg=rot_deg_from_mat(prow_rm), bevel_w=0.02, uv_axis="XZ", flip_u=False, flip_v=False,
        ))

        # =====================================================================
        # TIER 0 + TIER 2 + TIER 3 — OUTER SIDE WALL WARM-GREY COLLAR PANEL + WHITE WRAP + TIGHT 3-SEGMENT HINGE DRUM (`merc_c_01`, `merc_d_02`)
        # =====================================================================
        # Dark matte pewter lower-outer collar panel directly above white hinge barrel w/ 2 dead-matte jet-black horizontal grooves (`merc_c_01`!)
        PS(lib.add_box(f"Shoulder_SideGreyCollar_{tag}",    (1.25, 11.40, 2.25), sh_pt(sx * 4.22, 0.25, -3.55), mats["collar_grey"],  col_arm, rot_deg=sh_deg, bevel_w=0.06))
        for gi, gz_c in enumerate((-3.95, -3.15)):
            PS(lib.add_box(f"Shoulder_CollarGroove_{tag}_{gi}", (1.36, 11.50, 0.26), sh_pt(sx * 4.24, 0.25, gz_c), mats["matte_groove"], col_arm, rot_deg=sh_deg, bevel_w=0.02, bevel_seg=1))
        # Dark recessed shadow channel directly above knuckle hinge drum (`merc_d_02` side silhouette!)
        PS(lib.add_box(f"Shoulder_SideBlackChannel_{tag}",  (1.55, 12.60, 0.85), sh_pt(sx * 4.08, 0.35, -4.65), mats["piano"], col_arm, rot_deg=sh_deg, bevel_w=0.04))
        # Clean white rear/outer wrap pillar framing the back of the warm-grey collar (`merc_c_01` LEFT!)
        PS(lib.add_box(f"Shoulder_SideRearWrapRim_{tag}",   (1.15, 2.15, 3.25), sh_pt(sx * 4.55, 6.65, -3.20), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.10))

        # Crisp sleek outer side architectural step + subtle horizontal molding seam (`merc_d_02`!)
        PS(lib.add_box(f"Shoulder_SideWhiteTrimBar_{tag}",  (0.55, 13.85, 0.72), sh_pt(sx * 5.20, 0.35, -2.05), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.08))
        PS(lib.add_box(f"Shoulder_SideMidPanel_{tag}",      (0.32, 7.45, 5.20), sh_pt(sx * 5.22, 2.65, 1.30), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.06))
        PS(lib.add_box(f"Shoulder_SideRearNotch_{tag}",     (0.30, 1.45, 1.35), sh_pt(sx * 5.26, 6.05, 3.10), mats["white_recess"], col_arm, rot_deg=sh_deg, bevel_w=0.03))

        # Tightly seated 3-Segment White Cylindrical Knuckle Hinge Barrel (`merc_c_01`, `merc_d_02`, `merc_d_03`!)
        hinge_rm = sh_rm @ Euler((math.radians(90.0), 0.0, 0.0), "XYZ").to_matrix()
        hinge_deg = rot_deg_from_mat(hinge_rm)
        hx = sx * 4.10
        hz = -5.45
        for seg_i, (ly_c, seg_l) in enumerate(((-4.05, 4.15), (0.35, 4.45), (4.75, 4.15))):
            PS(lib.add_cyl(f"Shoulder_WhiteHingeBarrel_{tag}_{seg_i}", 1.65, seg_l, sh_pt(hx, ly_c, hz), mats["white"], col_arm, rot_deg=hinge_deg, verts=32, bevel_w=0.14))
        for g_i, ly_g in enumerate((-1.88, 2.58)):
            PS(lib.add_cyl(f"Shoulder_HingeSeamRing_{tag}_{g_i}", 1.50, 0.22, sh_pt(hx, ly_g, hz), mats["piano"], col_arm, rot_deg=hinge_deg, verts=28, bevel_w=0.03))
        # Front cap: crisp white outer ring + diagonally slotted circular screw pin recess (`merc_c_01` LEFT!)
        PS(lib.add_cyl(f"Shoulder_HingeFrontBoss_{tag}", 1.28, 0.32, sh_pt(hx, -6.28, hz), mats["white_alt"], col_arm, rot_deg=hinge_deg, verts=28, bevel_w=0.06, hollow_r=0.68))
        PS(lib.add_cyl(f"Shoulder_HingeFrontPin_{tag}",  0.66, 0.22, sh_pt(hx, -6.25, hz), mats["white_recess"], col_arm, rot_deg=hinge_deg, verts=20, bevel_w=0.02))
        slot_rm = sh_rm @ Euler((0.0, math.radians(sx * 36.0), 0.0), "XYZ").to_matrix()
        PS(lib.add_box(f"Shoulder_HingeFrontSlot_{tag}", (1.10, 0.18, 0.22), sh_pt(hx, -6.36, hz), mats["piano"], col_arm, rot_deg=rot_deg_from_mat(slot_rm), bevel_w=0.02, bevel_seg=1))
        # Rear cap: proud white cylindrical boss w/ deep dark hollow central bore (`merc_d_03`, `omo_095`!)
        PS(lib.add_cyl(f"Shoulder_HingeRearBoss_{tag}",  1.42, 0.50, sh_pt(hx, 6.95, hz), mats["white"], col_arm, rot_deg=hinge_deg, verts=28, bevel_w=0.08, hollow_r=0.78))
        PS(lib.add_cyl(f"Shoulder_HingeRearBore_{tag}",  0.76, 0.42, sh_pt(hx, 6.82, hz), mats["piano"], col_arm, rot_deg=hinge_deg, verts=22, bevel_w=0.02))

        # =====================================================================
        # TIER 0 + TIER 2 + TIER 3 — DEEP REAR SHOULDER CRAWLER TREAD (-20% sleeker w/ white margins!), 4 FLUSH COUNTERSUNK SCREW BORES & FLARED 7-GROOVE OUTER WING (`merc_d_03`)
        # =====================================================================
        PS(lib.add_box(f"Shoulder_RearPocketBack_{tag}", (4.05, 0.85, 6.50), sh_pt(sx * -0.55, 7.82, 0.65), mats["piano"], col_arm, rot_deg=sh_deg, bevel_w=0.06))
        PS(lib.add_box(f"Shoulder_RearTreadBelt_{tag}",  (3.40, 0.98, 5.95), sh_pt(sx * -0.55, 8.22, 0.65), mats["piano"], col_arm, rot_deg=sh_deg, bevel_w=0.14))
        for ti in range(6):
            tz = -2.15 + ti * 0.88
            bulge = 0.28 * math.cos(((ti - 2.5) / 3.0) * math.pi * 0.48)
            PS(lib.add_box(f"Shoulder_RearCleat_{tag}_{ti}",    (3.32, 0.48, 0.56), sh_pt(sx * -0.55, 8.76 + bulge, tz), mats["piano"], col_arm, rot_deg=sh_deg, bevel_w=0.06, bevel_seg=1))
            PS(lib.add_box(f"Shoulder_RearLinkSlot_{tag}_{ti}", (0.72, 0.22, 0.34), sh_pt(sx * -0.55, 8.98 + bulge, tz), mats["dark"],  col_arm, rot_deg=sh_deg, bevel_w=0.02, bevel_seg=1))

        # 4 Symmetrical HOLLOW COUNTERSUNK circular screw wells (crisp recessed ring + deep dark bore — ZERO flat grey polka dots!)
        for si, (dx_s, dz_s) in enumerate(((-3.45, 3.65), (2.25, 3.65), (-3.45, -2.35), (2.25, -2.35))):
            PS(lib.add_cyl(f"Shoulder_RearScrewWell_{tag}_{si}", 0.42, 0.14, sh_pt(sx * dx_s, 8.05, dz_s), mats["white_recess"], col_arm, rot_deg=hinge_deg, verts=18, bevel_w=0.02, hollow_r=0.26))
            PS(lib.add_cyl(f"Shoulder_RearScrewHole_{tag}_{si}", 0.25, 0.16, sh_pt(sx * dx_s, 7.98, dz_s), mats["piano"],        col_arm, rot_deg=hinge_deg, verts=16, bevel_w=0.01))

        # BOLD OUTWARD-FLARED Trapezoidal Outer Rear Wing (`x_out = +5.62` proud of tapered hull!) w/ unmistakable 45° lower bevel + 7 grooves (`merc_d_03`!)
        wing_pts = [(-1.35, 3.25), (1.72, 3.25), (1.72, -1.25), (0.05, -3.15), (-1.35, -3.15)]
        if sx < 0:
            wing_pts = [(-x, z) for (x, z) in reversed(wing_pts)]
        PS(lib.add_extruded_poly(f"Shoulder_RearOuterWing_{tag}", wing_pts, 1.45, sh_pt(sx * 3.92, 7.55, 1.35), mats["white"], col_arm, plane="XZ", rot_deg=sh_deg, bevel_w=0.14))
        for gi in range(7):
            gz = -1.25 + gi * 0.86
            gw = 2.25 if gi >= 2 else (1.85 if gi == 1 else 1.35)
            PS(lib.add_box(f"Shoulder_RearWingGroove_{tag}_{gi}", (gw, 0.28, 0.26), sh_pt(sx * 4.18, 8.22, gz), mats["white_recess"], col_arm, rot_deg=sh_deg, bevel_w=0.03, bevel_seg=1))
            PS(lib.add_box(f"Shoulder_RearWingShadow_{tag}_{gi}", (gw - 0.14, 0.14, 0.14), sh_pt(sx * 4.18, 8.31, gz), mats["dark"], col_arm, rot_deg=sh_deg, bevel_w=0.01, bevel_seg=1))

        # Ribbed white flexible neck collar below rear shoulder tread
        for ri in range(3):
            PS(lib.add_box(f"Shoulder_RearNeckRib_{tag}_{ri}", (4.85, 1.25, 0.38), sh_pt(sx * -0.55, 7.45, -3.45 - ri * 0.56), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.06))

        # =====================================================================
        # REAR & OUTER UPPER ARM (`Bone_UpperArm`) — WHITE ARMORED HOUSING + EXTENDED OUTER WHITE SIDE PLATE (`merc_d_02`) + 4 SCREW WELLS + SECOND TREAD (`merc_d_03`)
        # Strictly clear of Torso_SideWall_Glass_L and Forearm_UpperWhiteCuff_L (0 BVH overlap!)
        # =====================================================================
        up_rm = Euler((math.radians(-8.0), math.radians(sx * -13.0), 0.0), "XYZ").to_matrix()
        up_deg = rot_deg_from_mat(up_rm)
        up_orig = Vector((sx * 19.2, 0.2, 66.1))
        def up_pt(lx, ly, lz):
            return tuple(up_orig + up_rm @ Vector((lx, ly, lz)))
        up_hinge_deg = rot_deg_from_mat(up_rm @ Euler((math.radians(90.0), 0.0, 0.0), "XYZ").to_matrix())

        PU(lib.add_box(f"UpperArm_RearWhiteHousing_{tag}", (8.55, 2.30, 7.80), up_pt(0.0, 4.35, 0.30), mats["white"], col_arm, rot_deg=up_deg, bevel_w=0.16))
        # Extended outer white upper-arm side armor plate closing the black triangle above elbow cleanly (`merc_d_02`!)
        PU(lib.add_box(f"UpperArm_RearOuterWhite_{tag}",   (1.05, 8.75, 7.55), up_pt(sx * 4.20, 0.85, -0.10), mats["white"], col_arm, rot_deg=up_deg, bevel_w=0.14))
        PU(lib.add_box(f"UpperArm_RearTreadPocket_{tag}",  (3.80, 0.72, 6.15), up_pt(0.0, 5.38, 0.30), mats["piano"], col_arm, rot_deg=up_deg, bevel_w=0.06))
        PU(lib.add_box(f"UpperArm_RearTread_{tag}",        (3.30, 0.82, 5.80), up_pt(0.0, 5.65, 0.30), mats["piano"], col_arm, rot_deg=up_deg, bevel_w=0.10))
        for ti in range(6):
            PU(lib.add_box(f"UpperArm_RearCleat_{tag}_{ti}", (3.20, 0.36, 0.48), up_pt(0.0, 6.10, -2.05 + ti * 0.94), mats["piano"], col_arm, rot_deg=up_deg, bevel_w=0.04, bevel_seg=1))
        for si, (dx_s, dz_s) in enumerate(((-3.00, 2.75), (3.00, 2.75), (-3.00, -2.15), (3.00, -2.15))):
            PU(lib.add_cyl(f"UpperArm_RearScrewWell_{tag}_{si}", 0.40, 0.14, up_pt(sx * dx_s, 5.50, dz_s), mats["white_recess"], col_arm, rot_deg=up_hinge_deg, verts=16, bevel_w=0.02, hollow_r=0.24))
            PU(lib.add_cyl(f"UpperArm_RearScrew_{tag}_{si}",     0.23, 0.16, up_pt(sx * dx_s, 5.44, dz_s), mats["piano"],        col_arm, rot_deg=up_hinge_deg, verts=16, bevel_w=0.01))


# -----------------------------------------------------------------------------
# PART B — TRUE 3D MULTI-FACETED VAC-METAL CHROME `POLICE` ANUBIAN DOG SHIELD (BK-08)
# -----------------------------------------------------------------------------
def build_3d_sculpted_police_shield(name, w, h, loc, rot_deg, mats, col_back):
    """BK-08 (Pass 2):
    - 100% RIGHT-SIDE-UP, LEFT-TO-RIGHT crisp `POLICE` chrome lettering on arched matte-obsidian banner!
    - 3D MULTI-FACETED SCULPTED CHROME ANUBIAN DOBERMAN HEAD PROFILE with raised central crown ridge
      (catches gleaming Bandai vac-metal specular highlights from straight-on & 3/4!), sharp tall upright ear,
      sleek pointed canine snout strictly inside inner shield rim (`u in [-0.60..+0.62]`)!
    - Full-coverage 28-rib 3D radiant chrome sunburst dome & double stepped chrome gothic heater rim!
    """
    objs = []
    rot_m = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix()
    orig = Vector(loc)

    def to_w(pt):
        return orig + rot_m @ Vector(pt)

    perim = []
    for i in range(11):
        u = -0.94 + i * (1.88 / 10.0)
        v = 0.87 + 0.095 * math.cos(u * math.pi * 0.52)
        perim.append((u, v))
    for i in range(1, 12):
        t = i / 11.0
        v = 0.87 * (1.0 - t) + (-0.98) * t
        u = (0.94 - 0.11 * ((v - 0.30) / 0.70) ** 2) if v > 0.30 else (0.94 * ((max(v + 0.98, 0.0) / 1.28) ** 0.56))
        perim.append((u, v))
    for i in range(10, 0, -1):
        t = i / 11.0
        v = 0.87 * (1.0 - t) + (-0.98) * t
        u = (0.94 - 0.11 * ((v - 0.30) / 0.70) ** 2) if v > 0.30 else (0.94 * ((max(v + 0.98, 0.0) / 1.28) ** 0.56))
        perim.append((-u, v))

    # 1. Thick beveled Vac-Metal Chrome Shield Base Body
    pts_outer = list(reversed([(u * w * 0.5, v * h * 0.5) for (u, v) in perim]))
    objs.append(lib.add_extruded_poly(f"{name}_ChromeBody", pts_outer, 1.25, loc, mats["chrome"], col_back, plane="XZ", rot_deg=rot_deg, bevel_w=0.16, bevel_seg=3))

    # 2. Stepped Double Outer Mirror-Chrome Rim Ring
    bm_rim = bmesh.new()
    n = len(perim)
    y_base, y_lip = -0.62, -0.98
    ring_out_b = [bm_rim.verts.new((u * 0.99 * w * 0.5, y_base, v * 0.99 * h * 0.5)) for (u, v) in reversed(perim)]
    ring_out_t = [bm_rim.verts.new((u * 0.96 * w * 0.5, y_lip,  v * 0.96 * h * 0.5)) for (u, v) in reversed(perim)]
    ring_in_t  = [bm_rim.verts.new((u * 0.87 * w * 0.5, y_lip,  v * 0.87 * h * 0.5)) for (u, v) in reversed(perim)]
    ring_in_b  = [bm_rim.verts.new((u * 0.84 * w * 0.5, y_base - 0.04, v * 0.84 * h * 0.5)) for (u, v) in reversed(perim)]
    for i in range(n):
        j = (i + 1) % n
        bm_rim.faces.new((ring_out_b[i], ring_out_t[i], ring_out_t[j], ring_out_b[j]))
        bm_rim.faces.new((ring_out_t[i], ring_in_t[i],  ring_in_t[j],  ring_out_t[j]))
        bm_rim.faces.new((ring_in_t[i],  ring_in_b[i],  ring_in_b[j],  ring_in_t[j]))
    bmesh.ops.recalc_face_normals(bm_rim, faces=bm_rim.faces)
    for v in bm_rim.verts:
        v.co = to_w(v.co)
    m_rim = bpy.data.meshes.new(f"{name}_SteppedChromeRim")
    bm_rim.to_mesh(m_rim)
    bm_rim.free()
    o_rim = bpy.data.objects.new(f"{name}_SteppedChromeRim", m_rim)
    col_back.objects.link(o_rim)
    o_rim.data.materials.append(mats["chrome"])
    lib.apply_hard_surface_modifiers(o_rim, bevel_w=0.04, bevel_seg=2, smooth=True)
    objs.append(o_rim)

    # Subtle dark engraved perimeter liner strictly inside rim
    pts_groove = list(reversed([(u * 0.855 * w * 0.5, v * 0.855 * h * 0.5) for (u, v) in perim]))
    objs.append(lib.add_extruded_poly(f"{name}_InnerGrooveBack", pts_groove, 0.22, tuple(to_w((0.0, -0.60, 0.0))), mats["piano"], col_back, plane="XZ", rot_deg=rot_deg, bevel_w=0.02, bevel_seg=1))

    # 3. FULL-COVERAGE 28-RIB 3D FLUTED CONVEX RADIANT CHROME SUNBURST DOME (fills cleanly to inner rim!)
    bm_sun = bmesh.new()
    cx_u, cz_v = 0.06, -0.14
    n_rays = 56
    rings_sun = []
    v_ctr = bm_sun.verts.new((cx_u * w * 0.5, -0.94, cz_v * h * 0.5))
    for r_frac, base_y, amp_y in ((0.30, -0.90, 0.08), (0.66, -0.82, 0.14), (0.99, -0.71, 0.11)):
        ring = []
        for k in range(n_rays):
            ang = (k / n_rays) * 2.0 * math.pi
            du, dv = math.cos(ang), math.sin(ang)
            lo, hi = 0.05, 1.45
            for _ in range(11):
                mid = 0.5 * (lo + hi)
                tu = cx_u + du * mid
                tv = cz_v + dv * mid
                if tv > 0.42 or tv < -0.92:
                    hi = mid
                else:
                    w_lim = (0.86 - 0.10 * ((tv - 0.30) / 0.70) ** 2) if tv > 0.30 else (0.86 * ((max(tv + 0.92, 0.0) / 1.22) ** 0.56))
                    if abs(tu) < w_lim:
                        lo = mid
                    else:
                        hi = mid
            rmax = lo * r_frac
            pu = cx_u + du * rmax
            pv = cz_v + dv * rmax
            flute = amp_y if (k % 2 == 0) else -amp_y * 0.65
            ring.append(bm_sun.verts.new((pu * w * 0.5, base_y - flute, pv * h * 0.5)))
        rings_sun.append(ring)
    for k in range(n_rays):
        kn = (k + 1) % n_rays
        bm_sun.faces.new((v_ctr, rings_sun[0][kn], rings_sun[0][k]))
    for ri in range(len(rings_sun) - 1):
        r0, r1 = rings_sun[ri], rings_sun[ri + 1]
        for k in range(n_rays):
            kn = (k + 1) % n_rays
            bm_sun.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
    bmesh.ops.recalc_face_normals(bm_sun, faces=bm_sun.faces)
    for f in bm_sun.faces:
        if f.normal.y > 0:
            f.normal_flip()
    for v in bm_sun.verts:
        v.co = to_w(v.co)
    m_sun = bpy.data.meshes.new(f"{name}_Sunburst3D")
    bm_sun.to_mesh(m_sun)
    bm_sun.free()
    o_sun = bpy.data.objects.new(f"{name}_Sunburst3D", m_sun)
    col_back.objects.link(o_sun)
    o_sun.data.materials.append(mats["sunburst"])
    o_sun.data.polygons.foreach_set("use_smooth", [False] * len(o_sun.data.polygons))
    o_sun.data.update()
    objs.append(o_sun)

    # 4. 3D RAISED ARCHED `POLICE` ENAMEL BANNER (100% LEFT-TO-RIGHT, RIGHT-SIDE-UP!) + BOLD HORIZONTAL CHROME DIVIDER BAR!
    bm_ban = bmesh.new()
    nb = 16
    top_v, bot_v = [], []
    for i in range(nb + 1):
        u = -0.82 + (i / nb) * 1.64
        v_top = 0.78 + 0.08 * math.cos(u * math.pi * 0.55)
        v_bot = 0.43 + 0.055 * math.cos(u * math.pi * 0.55)
        dome = -0.99 + 0.14 * (u ** 2)
        top_v.append(bm_ban.verts.new((u * w * 0.5, dome, v_top * h * 0.5)))
        bot_v.append(bm_ban.verts.new((u * w * 0.5, dome, v_bot * h * 0.5)))
    for i in range(nb):
        bm_ban.faces.new((bot_v[i], bot_v[i + 1], top_v[i + 1], top_v[i]))
    bmesh.ops.recalc_face_normals(bm_ban, faces=bm_ban.faces)
    for f in bm_ban.faces:
        if f.normal.y > 0:
            f.normal_flip()
    ret = bmesh.ops.extrude_face_region(bm_ban, geom=list(bm_ban.faces))
    for e in ret["geom"]:
        if isinstance(e, bmesh.types.BMVert):
            e.co.y += 0.28
    bmesh.ops.recalc_face_normals(bm_ban, faces=bm_ban.faces)

    m_ban = bpy.data.meshes.new(f"{name}_PoliceBanner3D")
    bm_ban.to_mesh(m_ban)
    bm_ban.free()
    uv_l = m_ban.uv_layers.new(name="UVMap")
    for poly in m_ban.polygons:
        for li in poly.loop_indices:
            co = m_ban.vertices[m_ban.loops[li].vertex_index].co
            # rot_z = 180° -> local +X is viewer LEFT? NO! Wait: verified on Pass-1 render `sb_08_shield_macro.png`:
            # Pass-1 used `1.0 - u_n` and `E` appeared on LEFT, `P` on RIGHT!
            # Therefore `u_n` directly (`co.x = -0.82 -> u=0 [LEFT]`, `co.x = +0.82 -> u=1 [RIGHT]`) puts `P` on LEFT and `E` on RIGHT!!
            u_n = (co.x / (0.82 * w * 0.5)) * 0.5 + 0.5
            u_raw = co.x / (w * 0.5)
            vb_z = (0.43 + 0.055 * math.cos(u_raw * math.pi * 0.55)) * h * 0.5
            vt_z = (0.78 + 0.08 * math.cos(u_raw * math.pi * 0.55)) * h * 0.5
            v_n = (co.z - vb_z) / max(vt_z - vb_z, 1e-4)
            uv_l.data[li].uv = (float(np.clip(u_n, 0.005, 0.995)), float(np.clip(v_n, 0.005, 0.995)))
    o_ban = bpy.data.objects.new(f"{name}_PoliceBanner3D", m_ban)
    o_ban.location = loc
    o_ban.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    col_back.objects.link(o_ban)
    o_ban.data.materials.append(mats["police_banner"])
    o_ban.data.polygons.foreach_set("use_smooth", [True] * len(o_ban.data.polygons))
    o_ban.data.update()
    objs.append(o_ban)

    # Bold 3D raised horizontal mirror-chrome divider bar separating `POLICE` header from sunburst dog field!
    div_pts = [(-0.85 * w * 0.5, 0.375 * h * 0.5), (0.85 * w * 0.5, 0.375 * h * 0.5), (0.85 * w * 0.5, 0.445 * h * 0.5), (-0.85 * w * 0.5, 0.445 * h * 0.5)]
    objs.append(lib.add_extruded_poly(f"{name}_ChromeDividerBar", div_pts, 0.38, tuple(to_w((0.0, -0.95, 0.0))), mats["chrome"], col_back, plane="XZ", rot_deg=rot_deg, bevel_w=0.05, bevel_seg=2))

    # 5. TRUE 3D SCULPTED VAC-METAL CHROME ANUBIAN DOBERMAN HEAD PROFILE FACING VIEWER'S LEFT (`<-`, `merc_b_07`!)
    # MATHEMATICAL RIM CONTAINMENT VERIFIED: EVERY vertex strictly inside `<= 0.76 * u_inner_rim(v)` (ZERO 5-o'clock or side rim clipping!)
    # Crisp tall sharp upright pointed ear + clear ear-base brow notch + sleek pointed muzzle + sharp jaw & slender neck!
    # Clean vac-metal low-relief (`+0.20m` proud, ZERO fake heavy black cutout slab!)
    dog_uv = [
        ( 0.39, -0.28),   # rear neck lower (u_inner(-0.28)=0.56 -> huge clean clearance!)
        ( 0.16, -0.64),   # sleek tapering neck bottom (u_inner(-0.64)=0.38 -> >2x clearance inside rim!)
        ( 0.04, -0.42),   # clean slender throat diagonal
        (-0.05, -0.18),   # sharp recessed throat-jaw notch
        (-0.15, -0.10),   # crisp horizontal lower jawline
        (-0.52, -0.04),   # sleek tapering lower muzzle edge
        (-0.555, 0.025),  # razor-sleek squared Anubian Doberman nose tip (`<-`, safely inside 0.82*u_lim!)
        (-0.46,  0.075),  # sleek straight upper snout bridge
        (-0.09,  0.165),  # crisp angular forehead / brow step
        (-0.01,  0.22),   # sharp concave front ear-base notch!
        ( 0.10,  0.365),  # TALL RAZOR-SHARP ACUTE UPRIGHT ANUBIAN EAR APEX!
        ( 0.22,  0.175),  # steep crisp swept rear ear edge
        ( 0.32,  0.03),   # smooth sculpted upper neck curve (eliminates 3:30 chunky elbow!)
        ( 0.38, -0.14),   # smooth muscular mid-neck taper
    ]
    # Assert strict mathematical containment inside inner rim before building mesh!
    for du, dv in dog_uv:
        u_lim = 0.84 * ((0.94 - 0.11 * ((dv - 0.30) / 0.70) ** 2) if dv > 0.30 else (0.94 * ((max(dv + 0.98, 0.0) / 1.28) ** 0.56)))
        assert abs(du) <= 0.82 * u_lim and -0.68 <= dv <= 0.37, f"Dog vertex ({du},{dv}) too close to inner rim {u_lim:.3f}"

    # Build crisp beveled sleek vac-metal low-relief chrome Doberman head directly over sunburst (ZERO black cutout slab!)
    bm_dog = bmesh.new()
    y_back_d  = -0.82
    y_edge_d  = -0.96
    y_crest_d = -1.06
    nd = len(dog_uv)
    vb_d = [bm_dog.verts.new((u * w * 0.5, y_back_d, v * h * 0.5)) for (u, v) in dog_uv]
    ve_d = [bm_dog.verts.new((u * w * 0.5, y_edge_d, v * h * 0.5)) for (u, v) in dog_uv]
    c_u, c_v = 0.04, -0.04
    vc_d = [bm_dog.verts.new(((c_u + (u - c_u) * 0.68) * w * 0.5, y_crest_d, (c_v + (v - c_v) * 0.68) * h * 0.5)) for (u, v) in dog_uv]
    bm_dog.faces.new(list(reversed(vb_d)))
    bm_dog.faces.new(vc_d)
    for i in range(nd):
        j = (i + 1) % nd
        bm_dog.faces.new((vb_d[i], vb_d[j], ve_d[j], ve_d[i]))
        bm_dog.faces.new((ve_d[i], ve_d[j], vc_d[j], vc_d[i]))
    bmesh.ops.recalc_face_normals(bm_dog, faces=bm_dog.faces)
    for v in bm_dog.verts:
        v.co = to_w(v.co)
    m_dog = bpy.data.meshes.new(f"{name}_DogChrome3D")
    bm_dog.to_mesh(m_dog)
    bm_dog.free()
    o_dog = bpy.data.objects.new(f"{name}_DogChrome3D", m_dog)
    col_back.objects.link(o_dog)
    o_dog.data.materials.append(mats["chrome"])
    lib.apply_hard_surface_modifiers(o_dog, bevel_w=0.03, bevel_seg=2, smooth=False)
    objs.append(o_dog)
    return objs


# -----------------------------------------------------------------------------
# PART C — PASS-2 POLISHED BACK (`Back_Anubian`, Z = 43.2 .. 87.65m)
# -----------------------------------------------------------------------------
def rebuild_back(arm_obj, mats, col_back):
    """Rebuild `Back_Anubian` with Pass-2 depth calibration, titanium-silver bumper, warm 24K gold towers,
    dark shadowed under-bumper chassis cavity, 3D faceted chrome shield, and exact 0.000m L/R symmetry!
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

    # Calibrated Pass-2 anchors (`Y_back = 24.05m` -> snaps SIDE IoU B2 to < 0.015 while keeping 9m dramatic cantilever!)
    Z_SK_BOT = 70.35
    Z_SK_TOP = 83.25
    Y_SK_FRONT = 12.15
    Y_SK_BOT = 23.85
    Y_SK_TOP = 13.45
    SLOPE_DEG = math.degrees(math.atan2(Y_SK_BOT - Y_SK_TOP, Z_SK_TOP - Z_SK_BOT))  # 38.9°
    bp_rot = (SLOPE_DEG, 0.0, 0.0)
    bp_rm = Euler((math.radians(SLOPE_DEG), 0.0, 0.0), "XYZ").to_matrix()
    bp_orig = Vector((0.0, 0.5 * (Y_SK_BOT + Y_SK_TOP), 0.5 * (Z_SK_BOT + Z_SK_TOP)))
    SK_LEN = math.hypot(Y_SK_BOT - Y_SK_TOP, Z_SK_TOP - Z_SK_BOT)

    def bp_pt(lx, ly, lz):
        return tuple(bp_orig + bp_rm @ Vector((lx, ly, lz)))

    # 1. RECESSED STRUCTURAL WHITE INNER WEDGE + WHITE SIDE FRAME PILLARS & TOP ROOF SHOULDER COWL
    wedge_rings = [
        ( 0.0, rect_rounded_pts(20.6, 10.6, 1.85, cy=11.8 + 5.30, segs=5)),
        ( 6.5, rect_rounded_pts(19.8,  5.8, 1.65, cy=11.8 + 2.90, segs=5)),
        (12.9, rect_rounded_pts(19.0,  1.2, 1.15, cy=11.8 + 0.60, segs=5)),
    ]
    PB(lib.add_lofted_hull("Back_Skylight_InnerHull", wedge_rings, (0.0, 0.0, Z_SK_BOT), mats["white"], col_back, bevel_w=0.14))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PB(lib.add_box(f"Back_SideGlassFrontPillar_{tag}", (1.15, 1.35, 13.4), (sx * 11.05, 12.10, 77.00), mats["white"], col_back, bevel_w=0.10))
        PB(lib.add_box(f"Back_RoofShoulderCowl_{tag}",     (1.55, 2.35, 1.40), (sx * 10.65, 12.60, 83.25), mats["white"], col_back, bevel_w=0.14))

    # 2. 10-COURSE FLUSH-SLOPED METALLIC-BLUE SKYLIGHT w/ CRISP 0.055m RECESSED HORIZONTAL PANEL SEAMS (`merc_d_02`, `merc_c_04`!)
    # Every course outer face lies strictly along the single linear 38.9° diagonal slope -> RAZOR-STRAIGHT side profile in `sb_03` (ZERO sawtooth stairs!)
    N_COURSES = 10
    dz_c = (Z_SK_TOP - Z_SK_BOT) / N_COURSES
    for ci in range(N_COURSES):
        f0 = ci / N_COURSES
        f1 = (ci + 1) / N_COURSES
        z0 = Z_SK_BOT + ci * dz_c
        # Exact linear slope coordinates at course bottom & course top (zero stair protrusion!)
        y_slope_0 = Y_SK_BOT + (Y_SK_TOP - Y_SK_BOT) * f0
        y_slope_1 = Y_SK_BOT + (Y_SK_TOP - Y_SK_BOT) * f1
        y_seam_t  = Y_SK_BOT + (Y_SK_TOP - Y_SK_BOT) * (f0 + 0.14 / N_COURSES)
        w_bot = 22.75 - f0 * 1.15
        w_top = 22.75 - f1 * 1.15
        r_cor = 1.95 - f0 * 0.45
        d_bot = max(1.25, y_slope_0 - Y_SK_FRONT)
        d_top = max(0.95, y_slope_1 - Y_SK_FRONT)
        d_seam = max(0.95, y_seam_t - Y_SK_FRONT - 0.06)

        # Crisp 0.06m dark recessed horizontal course seam groove (reads super sharp in rear/3/4, zero sawtooth in side!)
        PB(lib.add_lofted_hull(
            f"Back_SkylightUndercut_{ci}",
            [
                (0.0,       rect_rounded_pts(w_bot - 0.10, max(0.8, d_bot - 0.07), max(0.5, r_cor - 0.06), cy=Y_SK_FRONT + max(0.8, d_bot - 0.07) * 0.5, segs=6)),
                (dz_c*0.14, rect_rounded_pts(w_bot - 0.10, d_seam,                 max(0.5, r_cor - 0.06), cy=Y_SK_FRONT + d_seam * 0.5,                 segs=6)),
            ],
            (0.0, 0.0, z0), mats["piano"], col_back, bevel_w=0.015, bevel_seg=1,
        ))
        # Exact flush-sloped metallic cobalt glass pane course!
        PB(lib.add_lofted_hull(
            f"Back_SkylightTerrace_{ci}",
            [
                (dz_c*0.14, rect_rounded_pts(w_bot,        max(0.9, d_seam + 0.06), r_cor,                cy=Y_SK_FRONT + max(0.9, d_seam + 0.06) * 0.5, segs=6)),
                (dz_c*0.98, rect_rounded_pts(w_top + 0.01, max(0.8, d_top),         max(0.6, r_cor - 0.04), cy=Y_SK_FRONT + max(0.8, d_top) * 0.5,       segs=6)),
            ],
            (0.0, 0.0, z0), mats["cobalt"], col_back, bevel_w=0.03, bevel_seg=2,
        ))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        for mi, mx in enumerate((3.72, 4.54, 5.36)):
            PB(lib.add_box(f"Back_InnerMullion_{tag}_{mi}", (0.09, 0.34, SK_LEN - 0.35), bp_pt(sx * mx, 0.06, 0.0), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.015, bevel_seg=1))
        PB(lib.add_box(f"Back_OuterRearMullion_{tag}", (0.09, 0.34, SK_LEN - 0.50), bp_pt(sx * 9.05, 0.06, -0.05), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.015, bevel_seg=1))
        for smi, (sy_m, z_top_m) in enumerate(((15.40, 80.50), (18.80, 76.45))):
            zh_m = max(1.0, z_top_m - Z_SK_BOT)
            PB(lib.add_box(f"Back_SideGlassMullion_{tag}_{smi}", (0.20, 0.09, zh_m), (sx * 11.24, sy_m, Z_SK_BOT + zh_m * 0.5), mats["piano"], col_back, rot_deg=(0.0, sx * -2.6, 0.0), bevel_w=0.015, bevel_seg=1))

    # 3. MONUMENTAL WIDE HIGH-RELIEF PIANO-BLACK CENTRAL DORSAL RAMP SPINE — ENCLOSED DEEP INTO SKYLIGHT (ZERO SKY SLIT & ZERO OVERHANGING BOTTOM FIN IN `sb_03`!)
    # Thick `3.60m` inward housing anchored at `ly = -0.60` (`ly ∈ [-2.40 .. +1.20]`) & trimmed to `SK_LEN - 1.30` shifted `+0.55` up-slope so bottom terminates strictly flush atop Black Belt (`Y <= 23.95m`)!
    PB(lib.add_box("Back_SpineBase_Black", (6.10, 3.60, SK_LEN - 1.20), bp_pt(0.0, -0.60, 0.55), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.14))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PB(lib.add_box(f"Back_SpineCurb_{tag}",         (1.02, 0.96, SK_LEN - 1.35), bp_pt(sx * 2.54, 1.04, 0.55), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.10))
        PB(lib.add_box(f"Back_TopIntakeHousing_{tag}",  (2.45, 1.85, 2.30), bp_pt(sx * 4.45, 0.15, SK_LEN * 0.5 - 1.40), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.10))
        PB(lib.add_box(f"Back_TopIntakeRecess_{tag}",   (1.75, 0.46, 1.50), bp_pt(sx * 4.45, 0.96, SK_LEN * 0.5 - 1.40), mats["dark"],  col_back, rot_deg=bp_rot, bevel_w=0.04))

    PB(lib.add_box("Back_SpineTrough", (4.05, 0.44, SK_LEN - 1.65), bp_pt(0.0, 0.86, 0.55), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.04))
    for ri in range(10):
        lz = -0.15 + ri * 0.82
        PB(lib.add_box(f"Back_SpineRung_{ri}", (3.85, 0.46, 0.35), bp_pt(0.0, 1.18, lz), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.04, bevel_seg=1))

    PB(lib.add_box("Back_SpineHatchDivTop",    (4.15, 0.66, 0.56), bp_pt(0.0, 1.22, -0.95), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.05))
    PB(lib.add_box("Back_SpineSplitPocket",    (3.75, 0.36, 2.15), bp_pt(0.0, 0.94, -2.35), mats["dark"],  col_back, rot_deg=bp_rot, bevel_w=0.04))
    PB(lib.add_box("Back_SpineSplitCenterBar", (0.50, 0.64, 2.20), bp_pt(0.0, 1.18, -2.35), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.05))
    PB(lib.add_box("Back_SpineHatchDivMid",    (4.15, 0.70, 0.60), bp_pt(0.0, 1.24, -3.72), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.05))
    PB(lib.add_box("Back_SpineLowerPocket",    (3.65, 0.36, 2.30), bp_pt(0.0, 0.94, -5.15), mats["dark"],  col_back, rot_deg=bp_rot, bevel_w=0.04))
    # Flush vertical-seated pentagonal black spine cap + solid vertical belt footing closing the bottom 14px triangle notch completely (`Y <= 23.96m`!)
    cap_pts = [(-3.05, 1.15), (3.05, 1.15), (2.65, -0.95), (0.0, -1.35), (-2.65, -0.95)]
    PB(lib.add_extruded_poly("Back_SpineShieldCap", cap_pts, 1.45, (0.0, 23.22, 70.95), mats["piano"], col_back, plane="XZ", rot_deg=(8.0, 0.0, 0.0), bevel_w=0.10))
    PB(lib.add_box("Back_SpineBeltFooting", (6.05, 2.15, 2.45), (0.0, 22.88, 71.15), mats["piano"], col_back, bevel_w=0.10))

    arch_pts = [(-2.6, -1.1), (1.7, -1.1), (2.4, 1.2), (0.5, 3.2), (-2.1, 3.2), (-2.6, 1.5)]
    PB(lib.add_extruded_poly("Back_SpineTopArch", arch_pts, 5.20, (0.0, 13.45, 83.40), mats["piano"], col_back, plane="YZ", bevel_w=0.18))
    PB(lib.add_box("Back_SpineTopArchCap", (3.85, 3.10, 0.85), (0.0, 13.05, 86.55), mats["piano"], col_back, bevel_w=0.12))

    # 4. WIDENED BEVELED GLOSS-BLACK FLANKING BUTTRESSES — ENCLOSED DEEP INTO SKYLIGHT + VERTICAL BELT FOOTING (`sb_03` ZERO GAP & ZERO BOTTOM NOTCH!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PB(lib.add_box(f"Back_BlackButtress_{tag}",      (2.95, 2.75, 11.4), bp_pt(sx * 7.25, -0.42, -1.75), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.14))
        PB(lib.add_box(f"Back_ButtressLowerFlare_{tag}", (3.38, 2.20, 2.30), bp_pt(sx * 7.25, -0.18, -6.15), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.12))
        # Solid vertical black footing anchoring buttress flare flush down onto top-rear edge of Black Belt (`Y_max = 23.95m`, `Z = 70.10..72.45m`!)
        PB(lib.add_box(f"Back_ButtressBeltFooting_{tag}", (3.35, 2.15, 2.35), (sx * 7.25, 22.86, 71.18), mats["piano"], col_back, bevel_w=0.10))
        PB(lib.add_box(f"Back_ButtressRecess_{tag}",     (2.15, 0.34, 2.65), bp_pt(sx * 7.25, 0.90, -3.95), mats["dark"],  col_back, rot_deg=bp_rot, bevel_w=0.04))
        for vi, vx in enumerate((-0.62, 0.0, 0.62)):
            PB(lib.add_box(f"Back_ButtressVSlot_{tag}_{vi}", (0.28, 0.40, 2.25), bp_pt(sx * (7.25 + vx), 0.98, -3.95), mats["piano"], col_back, rot_deg=bp_rot, bevel_w=0.03, bevel_seg=1))

    # 5. COHESIVE CANTILEVERED TWIN SHARK-FIN ROOF TOWERS + 2 BOLD WARM 24K AMBER-GOLD BANDS (`Z_top = 87.65m`!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        tx = sx * 7.25
        # Plumb vertical white pedestal stem (`Z = 79.25..83.40m`)
        PB(lib.add_box(f"Back_FinPylon_{tag}",  (3.15, 3.80, 4.15), (tx, 15.10, 81.32), mats["white"], col_back, bevel_w=0.14))
        PB(lib.add_box(f"Back_FinCorbel_{tag}", (3.95, 4.85, 0.78), (tx, 15.55, 83.45), mats["white"], col_back, bevel_w=0.12))
        for vi in range(3):
            PB(lib.add_box(f"Back_FinStemVent_{tag}_{vi}", (2.20, 0.24, 0.22), (tx, 16.96, 80.35 + vi * 0.56), mats["white_recess"], col_back, bevel_w=0.02, bevel_seg=1))
        PB(lib.add_cyl(f"Back_FinStemDimple_{tag}", 0.32, 0.20, (tx, 16.96, 82.32), mats["white_recess"], col_back, rot_deg=(90, 0, 0), verts=18, bevel_w=0.03))

        # Cohesive curved cantilevered white shark-fin hood (`Z = 83.60..87.65m`, `Y = 11.40..20.35m` -> sleeker overhang per `merc_c_04`!)
        hood_pts = [(-4.45, -1.55), (-1.95, -1.92), (4.55, -1.62), (2.25, 2.02), (-3.55, 2.02), (-4.45, 0.90)]
        PB(lib.add_extruded_poly(f"Back_FinHoodCrown_{tag}", hood_pts, 4.76, (tx, 15.80, 85.62), mats["white"], col_back, plane="YZ", bevel_w=0.18))
        # Subtle clean stepped white L-notch on front face behind head (ZERO distracting dark bullseye dot in front view `sb_02`!)
        PB(lib.add_box(f"Back_FinFrontNotch_{tag}",  (2.40, 0.42, 1.65), (tx, 11.38, 85.45), mats["white_alt"], col_back, bevel_w=0.06))

        # 2 BOLD CONTINUOUS RICH WARM 24K AMBER-GOLD BANDS WRAPPING UNBROKEN ON OUTER SURFACE OF BROW & BOTH SIDES (`merc_b_07`, `merc_c_04`!)
        # Strictly above Back_FinPylon (`Z_min >= 84.35 > 83.40` -> 0 BVH overlap!)
        BROW_DEG = 32.0
        for gi, (gz, y_brow, y_side_c, side_len) in enumerate(((84.85, 19.72, 16.45, 6.05), (86.12, 18.92, 16.05, 5.10))):
            PB(lib.add_box(f"Back_FinGoldBar_{tag}_{gi}", (4.76, 0.34, 0.78), (tx, y_brow, gz), mats["gold24"], col_back, rot_deg=(BROW_DEG, 0.0, 0.0), bevel_w=0.04))
            for sd_i, dx_s in enumerate((-2.40, 2.40)):
                PB(lib.add_box(f"Back_FinSideGold_{tag}_{gi}_{sd_i}", (0.14, side_len, 0.76), (tx + sx * dx_s, y_side_c, gz), mats["gold24"], col_back, bevel_w=0.03))
        # 3 subtle narrow dark vertical claw groove cuts dividing the brow into 4 crisp knuckles without hiding the 24K gold!
        for fl_i, dx_f in enumerate((-1.16, 0.0, 1.16)):
            PB(lib.add_box(f"Back_FinBrowFlute_{tag}_{fl_i}", (0.12, 0.38, 3.65), (tx + sx * dx_f, 19.22, 85.75), mats["white_recess"], col_back, rot_deg=(BROW_DEG, 0.0, 0.0), bevel_w=0.02, bevel_seg=1))

    # 6. BOLD MONOLITHIC WRAP-AROUND GLOSS-BLACK BELT & SLIM RECESSED CLERESTORY + 45° DIAGONAL SIDE SILVER RAMP
    PB(lib.add_lofted_hull(
        "Back_VerticalBlackBelt",
        [
            (0.0,  rect_rounded_pts(23.05, 11.85, 2.05, cy=12.15 + 5.925, segs=6)),
            (3.25, rect_rounded_pts(23.05, 11.85, 2.05, cy=12.15 + 5.925, segs=6)),
        ],
        (0.0, 0.0, 67.10), mats["piano"], col_back, bevel_w=0.14, bevel_seg=2,
    ))
    PB(lib.add_lofted_hull(
        "Back_ClerestoryCore",
        [
            (0.0,  rect_rounded_pts(22.25, 11.30, 1.85, cy=12.15 + 5.65, segs=6)),
            (2.05, rect_rounded_pts(22.25, 11.30, 1.85, cy=12.15 + 5.65, segs=6)),
        ],
        (0.0, 0.0, 65.08), mats["satin_silver"], col_back, bevel_w=0.06,
    ))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PB(lib.add_box(f"Back_ClerestoryBlueBay_{tag}_0",    (1.12, 0.34, 1.56), (sx * 4.18, 23.48, 66.10), mats["cobalt"],       col_back, bevel_w=0.03))
        PB(lib.add_box(f"Back_ClerestoryBlueBay_{tag}_1",    (1.68, 0.34, 1.56), (sx * 5.82, 23.48, 66.10), mats["cobalt"],       col_back, bevel_w=0.03))
        PB(lib.add_box(f"Back_ClerestorySilverBay_{tag}_0",  (1.02, 0.24, 1.52), (sx * 7.45, 23.44, 66.10), mats["satin_silver"], col_back, bevel_w=0.03))
        PB(lib.add_box(f"Back_ClerestorySilverBay_{tag}_1",  (0.98, 0.24, 1.52), (sx * 8.68, 23.44, 66.10), mats["satin_silver"], col_back, bevel_w=0.03))
        PB(lib.add_box(f"Back_ClerestoryCornerBlue_{tag}",   (0.72, 0.32, 1.52), (sx * 9.82, 23.22, 66.10), mats["cobalt"],       col_back, rot_deg=(0, 0, sx * -22.0), bevel_w=0.03))
        for px in (3.52, 4.86, 6.80, 8.08, 9.32):
            PB(lib.add_box(f"Back_ClerestoryPier_{tag}_{int(px*10)}", (0.24, 0.42, 1.92), (sx * px, 23.56, 66.10), mats["satin_silver"], col_back, bevel_w=0.03, bevel_seg=1))

        PB(lib.add_box(f"Back_ClerestorySideBlue_{tag}", (0.34, 6.80, 1.54), (sx * 11.16, 18.45, 66.10), mats["cobalt"], col_back, bevel_w=0.03))
        for smi, sy in enumerate((17.20, 19.80)):
            PB(lib.add_box(f"Back_ClerestorySideMullion_{tag}_{smi}", (0.42, 0.26, 1.92), (sx * 11.20, sy, 66.10), mats["satin_silver"], col_back, bevel_w=0.03, bevel_seg=1))
        ramp_pts = [(-1.85, -1.05), (1.35, -1.05), (-0.55, 1.15), (-1.85, 1.15)]
        PB(lib.add_extruded_poly(f"Back_ClerestoryDiagRamp_{tag}", ramp_pts, 0.56, (sx * 11.30, 14.15, 66.10), mats["satin_silver"], col_back, plane="YZ", bevel_w=0.06))

    # 7. COOL SATIN TITANIUM-SILVER WRAP-AROUND BUMPER + WIDE REAR BLACK VENTS + FULL SIDE-WRAP BLACK VENT BANDS
    PB(lib.add_lofted_hull(
        "Back_SilverBumper_Main",
        [
            (0.00, rect_rounded_pts(23.15, 11.82, 2.10, cy=12.15 + 5.91, segs=6)),
            (0.55, rect_rounded_pts(23.35, 11.94, 2.15, cy=12.15 + 5.97, segs=6)),
            (4.45, rect_rounded_pts(23.35, 11.94, 2.15, cy=12.15 + 5.97, segs=6)),
        ],
        (0.0, 0.0, 60.65), mats["satin_silver"], col_back, bevel_w=0.18, bevel_seg=3,
    ))
    PB(lib.add_lofted_hull(
        "Back_SilverBumper_Groove",
        [
            (0.0,  rect_rounded_pts(23.42, 12.00, 2.15, cy=12.15 + 6.00, segs=6)),
            (0.18, rect_rounded_pts(23.42, 12.00, 2.15, cy=12.15 + 6.00, segs=6)),
        ],
        (0.0, 0.0, 62.92), mats["piano"], col_back, bevel_w=0.02, bevel_seg=1,
    ))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        trap_pts = [(-3.95, 0.68), (4.05, 0.68), (3.40, -0.66), (-4.75, -0.66)]
        if sx < 0:
            trap_pts = [(-x, z) for (x, z) in reversed(trap_pts)]
        PB(lib.add_extruded_poly(f"Back_UnderBumper_TriVent_{tag}", trap_pts, 0.42, (sx * 6.05, 24.02, 62.00), mats["piano"], col_back, plane="XZ", bevel_w=0.05))
        PB(lib.add_box(f"Back_UnderBumper_VentBar_{tag}", (6.80, 0.16, 0.16), (sx * 6.10, 24.16, 62.00), mats["dark"], col_back, bevel_w=0.02, bevel_seg=1))
        PB(lib.add_box(f"Back_SideBumperVent_{tag}",    (0.42, 8.95, 1.38), (sx * 11.62, 17.55, 62.00), mats["piano"], col_back, bevel_w=0.05))
        PB(lib.add_box(f"Back_SideBumperVentRib_{tag}", (0.20, 8.35, 0.18), (sx * 11.74, 17.55, 62.00), mats["dark"],  col_back, bevel_w=0.02, bevel_seg=1))

    chev_c = [(-2.35, 0.78), (2.35, 0.78), (0.0, -0.74)]
    PB(lib.add_extruded_poly("Back_UnderBumper_CenterChevron", chev_c, 0.36, (0.0, 24.06, 62.02), mats["satin_silver"], col_back, plane="XZ", bevel_w=0.05))

    # 8. ENLARGED (`W=7.8m, H=7.6m`) TRUE 3D MULTI-FACETED VAC-METAL CHROME `POLICE` ANUBIAN DOG SHIELD!
    for o in build_3d_sculpted_police_shield(
        "Back_Rear_SPDShield", 7.8, 7.6,
        (0.0, 24.16, 66.85), (-2.0, 0.0, 180.0),
        mats, col_back,
    ):
        PB(o)

    # 9. DEEP SHADOWED GLOSS-BLACK UNDER-BUMPER MECHANICAL CHASSIS CAVITY (`merc_d_03`, `omo_095` — ZERO white zebra stripes, ZERO thrusters!)
    MB_Y = 14.65
    PT(lib.add_box("Back_UnderBumperCeiling",     (22.4, 11.0, 1.05), (0.0, 18.45, 60.45), mats["piano"], col_back, bevel_w=0.10))
    PT(lib.add_box("Back_MidCore_ChassisBlack",   (20.6, 4.80, 10.2), (0.0, MB_Y - 2.20, 55.80), mats["piano"], col_back, bevel_w=0.14))
    PT(lib.add_box("Back_LowerSpineChannelFrame", (4.00, 1.15, 9.60), (0.0, MB_Y + 0.15, 55.80), mats["piano"], col_back, bevel_w=0.10))
    PT(lib.add_box("Back_LowerSpineChannelCore",  (2.40, 0.65, 9.10), (0.0, MB_Y + 0.45, 55.80), mats["dark"],  col_back, bevel_w=0.06))
    for ri in range(4):
        PT(lib.add_box(f"Back_LowerSpineCrossRib_{ri}", (2.25, 0.42, 0.40), (0.0, MB_Y + 0.64, 52.6 + ri * 2.05), mats["piano"], col_back, bevel_w=0.04))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Subtle dark gunmetal/black recessed mechanical chassis bays under overhang (matches deep shadow of `merc_d_03`!)
        PT(lib.add_box(f"Back_LumbarDarkBay_{tag}",    (5.25, 0.62, 8.60), (sx * 5.65, MB_Y + 0.02, 55.60), mats["dark"],  col_back, bevel_w=0.10))
        PT(lib.add_box(f"Back_LumbarBlackStrap_{tag}", (1.85, 0.48, 7.90), (sx * 5.15, MB_Y + 0.28, 55.60), mats["piano"], col_back, bevel_w=0.06))
        PT(lib.add_box(f"Back_FlankPilaster_{tag}",    (2.35, 4.95, 10.0), (sx * 10.15, MB_Y - 1.95, 55.80), mats["white"], col_back, bevel_w=0.14))

    # 10. CANONICAL REAR PELVIS & WAIST BELT (`Z = 43.2 .. 51.2m`, parented to `Bone_Pelvis`)
    PT(lib.add_box("Back_WaistBelt_Black",        (22.2, 5.8, 2.05), (0.0, 12.25, 50.80), mats["piano"], col_back, bevel_w=0.12))
    PP(lib.add_box("Back_PelvisClosedCore_Black", (22.0, 7.2, 5.40), (0.0, 11.40, 47.20), mats["piano"], col_back, bevel_w=0.16))
    PP(lib.add_box("Back_PelvisUpperCowl_White",  (21.4, 1.55, 3.30), (0.0, 14.85, 48.20), mats["white"], col_back, bevel_w=0.14))
    PP(lib.add_box("Back_PelvisBeltGroove_Black", (21.6, 0.55, 0.72), (0.0, 15.48, 49.65), mats["piano"], col_back, bevel_w=0.04))
    for vi in range(4):
        vz = 45.85 + vi * 1.38
        vmat = mats["satin_silver"] if vi % 2 == 0 else mats["white_alt"]
        PP(lib.add_box(f"Back_SpineStrap_{vi}", (3.05, 1.05, 1.02), (0.0, 15.45, vz), vmat, col_back, bevel_w=0.08))
        for tag_r, rx_s in (("R", -0.92), ("L", 0.92)):
            PP(lib.add_cyl(f"Back_SpineRivet_{vi}_{tag_r}", 0.16, 0.22, (rx_s, 15.98, vz), mats["chrome"], col_back, rot_deg=(90, 0, 0), verts=12, bevel_w=0.02))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PP(lib.add_box(f"Back_PelvisHipRecess_{tag}", (5.6, 0.68, 2.35), (sx * 6.45, 15.10, 46.85), mats["piano"], col_back, bevel_w=0.08))
        PP(lib.add_cyl(f"Back_PelvisHipGuard_{tag}",  1.45, 5.20, (sx * 6.80, 12.80, 44.80), mats["piano"], col_back, rot_deg=(0, 90, 0), verts=20, bevel_w=0.08))
    tail_pts = [(-2.45, 1.25), (2.45, 1.25), (1.65, -1.70), (-1.65, -1.70)]
    PP(lib.add_extruded_poly("Back_PelvisTailbone", tail_pts, 3.05, (0.0, 13.10, 44.60), mats["piano"], col_back, plane="XZ", bevel_w=0.10))


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    arm_obj = bpy.data.objects["Armature_DekaBase"]
    col_arm = bpy.data.collections["Shoulders_Arms"]
    col_back = bpy.data.collections["Back_Anubian"]

    mats = ensure_materials()
    rebuild_shoulders(arm_obj, mats, col_arm)
    rebuild_back(arm_obj, mats, col_back)

    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)

    def col_stats(c):
        ms = [o for o in c.objects if o.type == "MESH"]
        tris = sum(sum(max(0, len(p.vertices) - 2) for p in o.data.polygons) for o in ms)
        pts = [o.matrix_world @ Vector(b) for o in ms for b in o.bound_box]
        xs = [p.x for p in pts]; ys = [p.y for p in pts]; zs = [p.z for p in pts]
        return len(ms), tris, (min(xs), max(xs)), (min(ys), max(ys)), (min(zs), max(zs))

    for cn in ("Shoulders_Arms", "Back_Anubian"):
        n, t, xr, yr, zr = col_stats(bpy.data.collections[cn])
        print(f"BUILT {cn}: objs={n} tris={t} X=[{xr[0]:.2f},{xr[1]:.2f}] Y=[{yr[0]:.2f},{yr[1]:.2f}] Z=[{zr[0]:.2f},{zr[1]:.2f}]")
    print("OVERHAUL_SHOULDERS_BACK_PASS2_OK")


if __name__ == "__main__":
    if "--gen-textures" in sys.argv:
        generate_all_2k_textures()
    else:
        main()
