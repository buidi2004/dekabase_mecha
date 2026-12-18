#!/usr/bin/env python3
"""Generate crisp 2K glTF-native PBR textures for DekaBase Robo Hybrid Arms:
1. arm_prow_spd_albedo/orm.png       (2048x1024): Flat flush-printed ultra-bold extended italic "S.P.D"
                                                  with crisp square dots on molded pearl-white shoulder prow.
2. arm_cap_spd_albedo/orm.png        (1024x1024): Glossy jet-black shoulder turret cap w/ crisp white "S.P.D" (merc_c_04).
3. arm_shoulder_side_albedo/orm/nrm  (1024x1024): Clean pearl-white outer shoulder wall w/ hair-thin molded seams (ZERO thick stripes!).
4. arm_forearm_side_albedo/orm/nrm   (1024x1024): Clean 3-plane pearl-white forearm armor w/ hair-thin horizontal grooves.
5. arm_wrist_bezel_albedo/orm/nrm    (1024x1024): Wide matte pearl-white circular bezel w/ 8 flush hair-thin radial grooves.
"""

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = "/home/buidi/Documents/dekabase_mecha"
TEX_DIR = os.path.join(ROOT, "assets", "textures")
os.makedirs(TEX_DIR, exist_ok=True)

FONT_CANDIDATES = [
    "/usr/share/fonts/opentype/urw-base35/NimbusSans-BoldItalic.otf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-BoldItalic.ttf",
]
FONT_PATH = next((p for p in FONT_CANDIDATES if os.path.exists(p)), None)


def render_spd_alpha(width: int, height: int, scale_x: float = 0.84, scale_y: float = 0.64) -> np.ndarray:
    """Render 4x supersampled ultra-bold extended italic 'S.P.D' with crisp oblique square dots."""
    cw, ch = 1600, 560
    im = Image.new("L", (cw, ch), 0)
    dr = ImageDraw.Draw(im)
    font = ImageFont.truetype(FONT_PATH, 360)

    def put_ch(ch_s, x, y):
        dr.text((x, y), ch_s, fill=255, font=font, stroke_width=14, stroke_fill=255)

    # Tightly tracked heavy italic S . P . D with crisp parallelogram square dots
    put_ch("S",  90, 72)
    dr.polygon([(452, 362), (518, 362), (498, 428), (432, 428)], fill=255)
    put_ch("P", 545, 72)
    dr.polygon([(912, 362), (978, 362), (958, 428), (892, 428)], fill=255)
    put_ch("D", 1005, 72)

    bbox = im.getbbox()
    crop = im.crop(bbox)
    tw = int(width * scale_x)
    th = int(height * scale_y)
    crop_r = crop.resize((tw, th), Image.Resampling.LANCZOS)

    out = Image.new("L", (width, height), 0)
    out.paste(crop_r, ((width - tw) // 2, (height - th) // 2))
    return np.asarray(out, dtype=np.float32) / 255.0


def height_to_normal_png(hmap: np.ndarray, path: str, strength: float = 2.8):
    """Convert float height map [0..1] to OpenGL tangent-space Normal Map PNG."""
    gx = np.roll(hmap, -1, axis=1) - np.roll(hmap, 1, axis=1)
    gy = np.roll(hmap, -1, axis=0) - np.roll(hmap, 1, axis=0)
    nx = -gx * strength
    ny =  gy * strength  # OpenGL +Y up tangent space
    nz = np.ones_like(hmap)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    rgb = np.stack([(nx / ln) * 0.5 + 0.5, (ny / ln) * 0.5 + 0.5, (nz / ln) * 0.5 + 0.5], axis=-1)
    Image.fromarray(np.clip(rgb * 255.0, 0, 255).astype(np.uint8), "RGB").save(path)


def save_rgb(arr01: np.ndarray, path: str):
    Image.fromarray(np.clip(arr01 * 255.0, 0, 255).astype(np.uint8), "RGB").save(path)


def gen_shoulder_prow_textures():
    """2048x1024 flat-printed ultra-bold italic gunmetal-black 'S.P.D' on pearl-white shoulder prow."""
    W, H = 2048, 1024
    # Pearl ceramic white sRGB base (~0.94, 0.95, 0.97)
    alb = np.ones((H, W, 3), dtype=np.float32) * np.array([0.935, 0.945, 0.965], dtype=np.float32)
    rough = np.full((H, W), 0.25, dtype=np.float32)
    metal = np.full((H, W), 0.10, dtype=np.float32)
    hmap = np.ones((H, W), dtype=np.float32)

    # Subtle molded recessed perimeter frame groove (1.5mm hair-thin Bandai panel border)
    yy, xx = np.mgrid[0:H, 0:W]
    u = xx / float(W)
    v = yy / float(H)
    edge_groove = (
        ((np.abs(v - 0.06) < 0.005) | (np.abs(v - 0.94) < 0.005)) & (u > 0.04) & (u < 0.96)
    ) | (
        ((np.abs(u - 0.04) < 0.003) | (np.abs(u - 0.96) < 0.003)) & (v > 0.06) & (v < 0.94)
    )
    hmap[edge_groove] = 0.55
    alb[edge_groove] *= 0.72

    # Ultra-bold extended italic S.P.D print (sRGB dark gunmetal-black tampo ink)
    spd = render_spd_alpha(W, H, scale_x=0.82, scale_y=0.62)
    ink = np.array([0.055, 0.062, 0.078], dtype=np.float32)
    alb = alb * (1.0 - spd[:, :, None]) + ink * spd[:, :, None]
    rough = rough * (1.0 - spd) + 0.19 * spd
    metal = metal * (1.0 - spd) + 0.24 * spd

    save_rgb(alb, os.path.join(TEX_DIR, "arm_prow_spd_albedo.png"))
    save_rgb(np.stack([np.ones_like(rough), rough, metal], axis=-1), os.path.join(TEX_DIR, "arm_prow_spd_orm.png"))
    height_to_normal_png(hmap, os.path.join(TEX_DIR, "arm_prow_spd_nrm.png"), strength=2.2)


def gen_shoulder_cap_textures():
    """1024x1024 glossy jet-black top-rear shoulder turret cap w/ crisp secondary white S.P.D print (merc_c_04)."""
    W, H = 1024, 1024
    alb = np.ones((H, W, 3), dtype=np.float32) * np.array([0.055, 0.062, 0.078], dtype=np.float32)
    rough = np.full((H, W), 0.18, dtype=np.float32)
    metal = np.full((H, W), 0.16, dtype=np.float32)

    # Crisp white S.P.D stencil printed cleanly in the middle band
    spd = render_spd_alpha(W, H, scale_x=0.72, scale_y=0.30)
    white_ink = np.array([0.92, 0.94, 0.97], dtype=np.float32)
    alb = alb * (1.0 - spd[:, :, None]) + white_ink * spd[:, :, None]
    rough = rough * (1.0 - spd) + 0.24 * spd
    metal = metal * (1.0 - spd) + 0.08 * spd

    save_rgb(alb, os.path.join(TEX_DIR, "arm_cap_spd_albedo.png"))
    save_rgb(np.stack([np.ones_like(rough), rough, metal], axis=-1), os.path.join(TEX_DIR, "arm_cap_spd_orm.png"))


def gen_armor_panel_textures(prefix: str, h_lines, v_lines, bottom_band_v: float = 0.0):
    """1024x1024 clean pearl-white armor with ONLY hair-thin 1-2mm Bandai recessed molded seams (NO thick black stripes!)."""
    W, H = 1024, 1024
    yy, xx = np.mgrid[0:H, 0:W]
    u = xx / float(W)
    v = yy / float(H)

    alb = np.ones((H, W, 3), dtype=np.float32) * np.array([0.935, 0.945, 0.965], dtype=np.float32)
    rough = np.full((H, W), 0.25, dtype=np.float32)
    metal = np.full((H, W), 0.10, dtype=np.float32)
    hmap = np.ones((H, W), dtype=np.float32)

    groove = np.zeros((H, W), dtype=np.float32)
    for vl, u0, u1 in h_lines:
        g = np.exp(-(((v - vl) / 0.0028) ** 2)) * ((u >= u0) & (u <= u1))
        groove = np.maximum(groove, g)
    for ul, v0, v1 in v_lines:
        g = np.exp(-(((u - ul) / 0.0028) ** 2)) * ((v >= v0) & (v <= v1))
        groove = np.maximum(groove, g)

    # Subtle micro-AO darkening inside hair-thin molded seams (reads as precision Bandai molding, NOT black stripes!)
    alb = alb * (1.0 - 0.38 * groove[:, :, None])
    hmap = 1.0 - 0.65 * groove
    rough = rough + 0.12 * groove

    # Optional crisp dark recessed cavity strictly along the bottom underside edge (e.g. above shoulder hinge barrel)
    if bottom_band_v > 0.0:
        # Image row 0 = top (v=0), bottom edge is v > (1 - bottom_band_v)
        m_bot = np.clip((v - (1.0 - bottom_band_v)) / 0.008, 0.0, 1.0)
        alb = alb * (1.0 - m_bot[:, :, None]) + np.array([0.05, 0.055, 0.07], dtype=np.float32) * m_bot[:, :, None]
        rough = rough * (1.0 - m_bot) + 0.22 * m_bot

    save_rgb(alb, os.path.join(TEX_DIR, f"{prefix}_albedo.png"))
    save_rgb(np.stack([np.ones_like(rough), rough, metal], axis=-1), os.path.join(TEX_DIR, f"{prefix}_orm.png"))
    height_to_normal_png(hmap, os.path.join(TEX_DIR, f"{prefix}_nrm.png"), strength=3.0)


def gen_wrist_bezel_textures():
    """1024x1024 matte pearl-white circular wrist bezel w/ 8 flush hair-thin recessed radial grooves & step shadow."""
    W, H = 1024, 1024
    yy, xx = np.mgrid[0:H, 0:W]
    du = (xx / float(W) - 0.5) * 2.0
    dv = (yy / float(H) - 0.5) * 2.0
    r = np.hypot(du, dv)
    ang = np.arctan2(dv, du)

    alb = np.ones((H, W, 3), dtype=np.float32) * np.array([0.92, 0.935, 0.955], dtype=np.float32)
    rough = np.full((H, W), 0.30, dtype=np.float32)
    metal = np.full((H, W), 0.12, dtype=np.float32)
    hmap = np.ones((H, W), dtype=np.float32)

    # 8 flush hair-thin recessed radial mechanical seams (every 45 deg, strictly on white bezel band r in [0.76..0.98])
    rad_groove = np.zeros((H, W), dtype=np.float32)
    for k in range(8):
        a0 = k * math.pi / 4.0 + math.pi / 8.0
        da = np.abs(np.arctan2(np.sin(ang - a0), np.cos(ang - a0)))
        line_w = da * np.maximum(r, 0.1)
        g = np.exp(-((line_w / 0.0055) ** 2)) * ((r > 0.77) & (r < 0.985))
        rad_groove = np.maximum(rad_groove, g.astype(np.float32))

    # Crisp inner raised-step concentric ring groove at r = 0.83
    ring_groove = np.exp(-(((r - 0.83) / 0.0065) ** 2))
    g_all = np.maximum(rad_groove, ring_groove * 0.85)

    alb = alb * (1.0 - 0.42 * g_all[:, :, None])
    hmap = 1.0 - 0.70 * g_all
    rough = rough + 0.14 * g_all

    save_rgb(alb, os.path.join(TEX_DIR, "arm_wrist_bezel_albedo.png"))
    save_rgb(np.stack([np.ones_like(rough), rough, metal], axis=-1), os.path.join(TEX_DIR, "arm_wrist_bezel_orm.png"))
    height_to_normal_png(hmap, os.path.join(TEX_DIR, "arm_wrist_bezel_nrm.png"), strength=3.0)


if __name__ == "__main__":
    print("FONT:", FONT_PATH)
    gen_shoulder_prow_textures()
    gen_shoulder_cap_textures()
    # Shoulder outer wall: 1 clean vertical seam + 2 subtle horizontal step lines + recessed bottom hinge cavity
    gen_armor_panel_textures(
        "arm_shoulder_side",
        h_lines=[(0.30, 0.05, 0.95), (0.64, 0.05, 0.95)],
        v_lines=[(0.48, 0.06, 0.86)],
        bottom_band_v=0.11,
    )
    # Forearm outer wall: 3 clean hair-thin horizontal molded panel grooves + 1 subtle rear step (NO thick black stripes!)
    gen_armor_panel_textures(
        "arm_forearm_side",
        h_lines=[(0.22, 0.06, 0.94), (0.50, 0.06, 0.94), (0.76, 0.06, 0.92)],
        v_lines=[(0.26, 0.06, 0.90), (0.74, 0.06, 0.90)],
        bottom_band_v=0.0,
    )
    gen_wrist_bezel_textures()
    print("ARM_2K_PBR_TEXTURES_OK")
