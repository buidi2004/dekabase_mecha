#!/usr/bin/env python3
"""Pass 2 — Generate Museum-Grade Film-Accurate 2K Cockpit Textures for
Tokusou Sentai Dekaranger - DekaBase Robo Cockpit (Blender 4.2 AgX + glTF 2.0).

Pass 2 upgrades from visual QA audit:
  1. Smooth high-res Anubian Jackal/Dog-Head silhouette & centered 'POLICE' ribbon (zero clipping/stray lines)
  2. Alpha-transparent chunky glowing white circuit-trace wall friezes (no black box, no pinstripes, tileable)
     + bold wide hollow 'SPD' over the left red doorway
  3. True open-left Dekaranger geometric numerals '1'..'5' (fixed '3' reading as '8' & '5' reading as '6'!)
  4. Merged/overlapping bold 'SPD★' waist stencil (rkyv_wide_183s)
  5. Mid-cool-grey matte metallic SWP34 + SP License deck with 100% aligned 3x3 column grid (zero border overflow!)
  6. True-black backgrounds on overhead monitors A & B for pitch-black Battle Mode (ep16_49s)
  7. Soft-bloomed full-width red laser crosshairs + yellow-white double target rings on Front HUD (ep16_1s)
"""

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "cockpit")
os.makedirs(OUT_DIR, exist_ok=True)


def _height_img_to_normal(h_im: Image.Image, strength: float = 2.4) -> Image.Image:
    h = np.asarray(h_im.convert("L"), dtype=np.float32) / 255.0
    dx = np.zeros_like(h)
    dy = np.zeros_like(h)
    dx[:, 1:-1] = (h[:, 2:] - h[:, :-2]) * 0.5
    dy[1:-1, :] = (h[2:, :] - h[:-2, :]) * 0.5
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([
        np.clip((nx * inv * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * inv * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * inv * 0.5 + 0.5) * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    return Image.fromarray(rgb, "RGB")


def load_font(size: int, bold: bool = True):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-SemiBold.ttf"),
        os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-Medium.ttf"),
    ] if bold else [
        os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-Medium.ttf"),
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ]
    for p in candidates:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def save_ss(img_hi: Image.Image, fname: str, size: tuple[int, int]):
    p = os.path.join(OUT_DIR, fname)
    img_hi.resize(size, Image.Resampling.LANCZOS).save(p)
    print(f"  [TEX P2] {fname} ({size[0]}x{size[1]} {img_hi.mode})")


# =============================================================================
# 1. GIANT S.P.D. POLICE ANUBIAN DOG-HEAD SHIELD CREST (Clean Smooth Silhouette)
# =============================================================================
def gen_spd_police_crest():
    S = 2048
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = S * 0.5, S * 0.5

    def shield_poly(scale=1.0):
        pts_half = [
            (0.00, -0.455), (0.14, -0.448), (0.28, -0.422), (0.39, -0.372),
            (0.435, -0.315), (0.440, -0.180), (0.415, -0.020), (0.362, 0.140),
            (0.275, 0.280), (0.155, 0.390), (0.00, 0.465),
        ]
        right = [(cx + x * S * scale, cy + y * S * scale) for x, y in pts_half]
        left = [(cx - x * S * scale, cy + y * S * scale) for x, y in reversed(pts_half[1:-1])]
        return right + left

    # Brushed silver outer rim -> crisp dark inner outline -> subtle silver thread -> jet-black obsidian field
    d.polygon(shield_poly(0.97), fill=(198, 208, 214, 255))
    d.polygon(shield_poly(0.915), fill=(18, 22, 26, 255))
    d.polygon(shield_poly(0.892), fill=(172, 184, 192, 255))
    d.polygon(shield_poly(0.858), fill=(7, 9, 12, 255))

    # Top curved metallic "POLICE" ribbon (generous height so all 6 letters sit strictly centered inside!)
    banner_out = [
        (cx - 0.325 * S, cy - 0.270 * S), (cx - 0.170 * S, cy - 0.320 * S),
        (cx,             cy - 0.336 * S), (cx + 0.170 * S, cy - 0.320 * S),
        (cx + 0.325 * S, cy - 0.270 * S), (cx + 0.305 * S, cy - 0.155 * S),
        (cx + 0.155 * S, cy - 0.205 * S), (cx,             cy - 0.220 * S),
        (cx - 0.155 * S, cy - 0.205 * S), (cx - 0.305 * S, cy - 0.155 * S),
    ]
    banner_in = [
        (cx - 0.308 * S, cy - 0.260 * S), (cx - 0.165 * S, cy - 0.308 * S),
        (cx,             cy - 0.324 * S), (cx + 0.165 * S, cy - 0.308 * S),
        (cx + 0.308 * S, cy - 0.260 * S), (cx + 0.292 * S, cy - 0.168 * S),
        (cx + 0.150 * S, cy - 0.216 * S), (cx,             cy - 0.231 * S),
        (cx - 0.150 * S, cy - 0.216 * S), (cx - 0.292 * S, cy - 0.168 * S),
    ]
    # High-contrast brushed-silver curved "POLICE" ribbon w/ bold jet-black lettering (exact `tn_01.jpg` & `rkyv_wide_135s.jpg`!)
    d.polygon(banner_out, fill=(24, 28, 32, 255))
    d.polygon(banner_in, fill=(214, 222, 228, 255))

    # Centered ultra-bold jet-black 'POLICE' lettering filling ~76% of silver ribbon (ZERO edge clipping, 100% legible!)
    font_pol = load_font(154, bold=True)
    word = "POLICE"
    xs = [-0.210, -0.124, -0.044, 0.025, 0.102, 0.190]
    ys = [-0.246, -0.270, -0.281, -0.281, -0.270, -0.246]
    for ch, rx, ry in zip(word, xs, ys):
        bbox = d.textbbox((0, 0), ch, font=font_pol, stroke_width=3)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        d.text(
            (cx + rx * S - tw / 2 - bbox[0], cy + ry * S - th / 2 - bbox[1]),
            ch, font=font_pol, fill=(8, 10, 14, 255), stroke_width=3, stroke_fill=(8, 10, 14, 255),
        )

    # Authentic Dekaranger Anubian Jackal profile facing LEFT (blunt vertical snout + stepped concave muzzle bridge + sharp ear!)
    dog_poly = [
        (cx + 0.020 * S, cy - 0.184 * S),  # razor tall Anubis ear apex
        (cx + 0.056 * S, cy - 0.118 * S),  # rear ear sweep
        (cx + 0.095 * S, cy - 0.064 * S),  # ear base / occiput
        (cx + 0.165 * S, cy - 0.014 * S),  # crown-to-neck sweep
        (cx + 0.228 * S, cy + 0.048 * S),  # upper nape
        (cx + 0.278 * S, cy + 0.118 * S),  # broad upper shoulder
        (cx + 0.282 * S, cy + 0.172 * S),  # outer shoulder curve
        (cx + 0.235 * S, cy + 0.245 * S),  # mid-right neck contour
        (cx + 0.162 * S, cy + 0.318 * S),  # lower-right neck taper
        (cx + 0.072 * S, cy + 0.376 * S),  # lower bevel right
        (cx - 0.008 * S, cy + 0.402 * S),  # bottom shield tip split
        (cx - 0.016 * S, cy + 0.355 * S),  # lower front throat
        (cx - 0.018 * S, cy + 0.215 * S),  # mid throat
        (cx - 0.024 * S, cy + 0.148 * S),  # crisp jaw-throat corner
        (cx - 0.115 * S, cy + 0.146 * S),  # strong lower jaw horizontal
        (cx - 0.222 * S, cy + 0.130 * S),  # lower chin taper
        (cx - 0.286 * S, cy + 0.104 * S),  # lower blunt snout corner
        (cx - 0.296 * S, cy + 0.036 * S),  # crisp vertical blunt nose tip!
        (cx - 0.268 * S, cy + 0.022 * S),  # flat top of nose bridge
        (cx - 0.182 * S, cy + 0.006 * S),  # straight muzzle bridge
        (cx - 0.125 * S, cy - 0.036 * S),  # stepped brow ridge!
        (cx - 0.072 * S, cy - 0.074 * S),  # forehead arch
        (cx - 0.038 * S, cy - 0.122 * S),  # front ear notch
    ]
    d.polygon(dog_poly, fill=(234, 240, 244, 255))

    # Paired Museum-Grade ORM (R=AO, G=Roughness, B=Metallic) & Relief Normal Map for POLICE Shield Crest!
    hm = Image.new("L", (S, S), 100)
    rm = Image.new("L", (S, S), 120)
    mm = Image.new("L", (S, S), 30)
    dh, dr, dm = ImageDraw.Draw(hm), ImageDraw.Draw(rm), ImageDraw.Draw(mm)
    # Brushed chrome outer rim (high metallic, satin-gloss, raised)
    dh.polygon(shield_poly(0.97), fill=225)
    dr.polygon(shield_poly(0.97), fill=68)   # R ~ 0.27
    dm.polygon(shield_poly(0.97), fill=224)  # M ~ 0.88
    # Recessed matte-satin jet-black inner field (R ~ 0.53, M = 0.02 -> stays rich black under ceiling light!)
    dh.polygon(shield_poly(0.858), fill=115)
    dr.polygon(shield_poly(0.858), fill=136)
    dm.polygon(shield_poly(0.858), fill=6)
    # Raised satin-anodized POLICE ribbon (R ~ 0.52 -> ZERO glare washout on black POLICE letters!)
    dh.polygon(banner_out, fill=215)
    dr.polygon(banner_out, fill=92)
    dm.polygon(banner_out, fill=190)
    dh.polygon(banner_in, fill=165)
    dr.polygon(banner_in, fill=132)
    dm.polygon(banner_in, fill=36)
    # Raised satin white enamel canine head (~12mm film relief!)
    dh.polygon(dog_poly, fill=232)
    dr.polygon(dog_poly, fill=104)
    dm.polygon(dog_poly, fill=10)

    ao_arr = np.clip(180 + (np.asarray(hm.filter(ImageFilter.GaussianBlur(8)), dtype=np.float32) - 100) * 0.65, 130, 255).astype(np.uint8)
    orm_im = Image.merge("RGB", (Image.fromarray(ao_arr, "L"), rm, mm))
    nrm_im = _height_img_to_normal(hm.filter(ImageFilter.GaussianBlur(3)), strength=3.0)

    save_ss(img, "tex_spd_police_crest.png", (1024, 1024))
    save_ss(orm_im, "tex_spd_police_crest_orm.png", (512, 512))
    save_ss(nrm_im, "tex_spd_police_crest_normal.png", (512, 512))


# =============================================================================
# 2. ALPHA-MASKED CHUNKY GLOWING WHITE CIRCUIT-TRACE WALL FRIEZES (Tileable!)
# =============================================================================
def _draw_chunky_circuit_blocks(d: ImageDraw.ImageDraw, x0: int, x1: int, h: int, seed: int = 0):
    """Draw 2.5x sparser, bolder, ultra-clean Dekaranger frosted-white circuit traces
    directly matching rkyv_wide_183s & rkyv_243s — ZERO background box, ZERO thin border rails!
    """
    col = (248, 252, 255, 255)
    t = int(h * 0.155)  # chunky bold stroke matching film scale!
    top_y = int(h * 0.16)
    mid_y = h // 2 - t // 2
    bot_y = int(h * 0.84) - t

    unit = int(h * 1.15)  # wide generous horizontal spacing so glyphs never look noisy!
    cx = x0 + int(h * 0.18)
    idx = seed
    while cx < x1 - int(unit * 0.85):
        pat = idx % 4
        if pat == 0:
            # Long top runner + down-hook + isolated bold square dot (exact rkyv_243s left!)
            d.rectangle([cx, top_y, cx + int(unit * 0.72), top_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.56), top_y, cx + int(unit * 0.56) + t, bot_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.56), bot_y, cx + int(unit * 0.90), bot_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.08), bot_y, cx + int(unit * 0.08) + t, bot_y + t], fill=col)
        elif pat == 1:
            # Wide lower L-bar + upper stepped bracket + center dot (exact rkyv_wide_183s right wall!)
            d.rectangle([cx, bot_y, cx + int(unit * 0.64), bot_y + t], fill=col)
            d.rectangle([cx, mid_y, cx + t, bot_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.28), top_y, cx + int(unit * 0.88), top_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.72), top_y, cx + int(unit * 0.72) + t, mid_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.34), mid_y, cx + int(unit * 0.34) + t, mid_y + t], fill=col)
        elif pat == 2:
            # Bold twin parallel bars + vertical drop connector
            d.rectangle([cx, top_y, cx + int(unit * 0.44), top_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.30), top_y, cx + int(unit * 0.30) + t, bot_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.30), mid_y, cx + int(unit * 0.86), mid_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.72), top_y, cx + int(unit * 0.72) + t, top_y + t], fill=col)
            d.rectangle([cx, bot_y, cx + int(unit * 0.16) + t, bot_y + t], fill=col)
        else:
            # Stepped U-canyon + trailing dash & square node
            d.rectangle([cx, top_y, cx + t, bot_y + t], fill=col)
            d.rectangle([cx, bot_y, cx + int(unit * 0.56), bot_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.26), top_y, cx + int(unit * 0.82), top_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.72), mid_y, cx + int(unit * 0.88), mid_y + t], fill=col)
            d.rectangle([cx + int(unit * 0.72), bot_y, cx + int(unit * 0.72) + t, bot_y + t], fill=col)

        cx += int(unit * 1.06)
        idx += 1


def _draw_bold_hollow_spd(d: ImageDraw.ImageDraw, cx: int, cy: int, w_total: int, h_total: int):
    """Draw wide, bold hollow-outlined white 'SPD' over transparent RGBA background (exact rkyv_wide_183s & ep16_11s!)."""
    col = (250, 254, 255, 255)
    clr = (0, 0, 0, 0)
    # Clear transparent zone behind SPD so glyphs never crowd the letters
    d.rectangle([cx - int(w_total * 0.56), 0, cx + int(w_total * 0.56), h_total], fill=clr)

    lw = int(w_total * 0.30)
    gap = int(w_total * 0.05)
    lh = int(h_total * 0.74)
    y0 = cy - lh // 2
    y1 = cy + lh // 2
    ym = cy
    st = max(24, int(lh * 0.21))
    cut = max(10, int(st * 0.38))

    # S
    sx = cx - w_total // 2
    d.rectangle([sx, y0, sx + lw, y0 + st], fill=col)
    d.rectangle([sx, y0, sx + st, ym + st // 2], fill=col)
    d.rectangle([sx, ym - st // 2, sx + lw, ym + st // 2], fill=col)
    d.rectangle([sx + lw - st, ym - st // 2, sx + lw, y1], fill=col)
    d.rectangle([sx, y1 - st, sx + lw, y1], fill=col)
    d.rectangle([sx + cut, y0 + cut, sx + lw - cut, y0 + st - cut], fill=clr)
    d.rectangle([sx + cut, ym - st // 2 + cut, sx + lw - cut, ym + st // 2 - cut], fill=clr)
    d.rectangle([sx + cut, y1 - st + cut, sx + lw - cut, y1 - cut], fill=clr)

    # P
    px = sx + lw + gap
    d.rectangle([px, y0, px + st, y1], fill=col)
    d.rectangle([px, y0, px + lw, y0 + st], fill=col)
    d.rectangle([px + lw - st, y0, px + lw, ym + st // 2], fill=col)
    d.rectangle([px, ym - st // 2, px + lw, ym + st // 2], fill=col)
    d.rectangle([px + cut, y0 + cut, px + st - cut, y1 - cut], fill=clr)
    d.rectangle([px + st, y0 + cut, px + lw - cut, y0 + st - cut], fill=clr)
    d.rectangle([px + lw - st + cut, y0 + cut, px + lw - cut, ym + st // 2 - cut], fill=clr)

    # D
    dx = px + lw + gap
    d.polygon([
        (dx, y0), (dx + lw - st, y0), (dx + lw, y0 + st),
        (dx + lw, y1 - st), (dx + lw - st, y1), (dx, y1)
    ], fill=col)
    d.polygon([
        (dx + st, y0 + st), (dx + lw - st - cut, y0 + st),
        (dx + lw - st, y0 + st + cut), (dx + lw - st, y1 - st - cut),
        (dx + lw - st - cut, y1 - st), (dx + st, y1 - st)
    ], fill=clr)
    d.rectangle([dx + cut, y0 + cut, dx + st - cut, y1 - cut], fill=clr)


def gen_circuit_friezes():
    # A) Left wall SPD frieze (3.3m segment -> 2048x340 RGBA, frosted-acrylic soft-edge glow!)
    W, H = 3072, 512
    im_spd = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im_spd)
    _draw_chunky_circuit_blocks(d, 0, W, H, seed=0)
    _draw_bold_hollow_spd(d, W // 2, H // 2, int(W * 0.42), H)
    # Frosted-acrylic optical edge softening (authentic backlit diffuser look instead of raw harsh pixels!)
    soft_spd = im_spd.filter(ImageFilter.GaussianBlur(6))
    arr_s = np.asarray(im_spd, dtype=np.float32)
    arr_b = np.asarray(soft_spd, dtype=np.float32)
    arr_s[..., :3] = np.clip(arr_s[..., :3] * 0.78 + arr_b[..., :3] * 0.24, 0, 255)
    arr_s[..., 3] = np.clip(np.maximum(arr_s[..., 3], arr_b[..., 3] * 0.72), 0, 255)
    save_ss(Image.fromarray(arr_s.astype(np.uint8), "RGBA"), "tex_circuit_wall_spd.png", (2048, 340))

    # B) Tileable rear/right wall circuit frieze (represents exactly 2.2m of wall per UV 1.0!)
    W2, H2 = 2400, 512
    im_rear = Image.new("RGBA", (W2, H2), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(im_rear)
    _draw_chunky_circuit_blocks(d2, 0, W2, H2, seed=1)
    soft_r = im_rear.filter(ImageFilter.GaussianBlur(6))
    arr_r = np.asarray(im_rear, dtype=np.float32)
    arr_rb = np.asarray(soft_r, dtype=np.float32)
    arr_r[..., :3] = np.clip(arr_r[..., :3] * 0.78 + arr_rb[..., :3] * 0.24, 0, 255)
    arr_r[..., 3] = np.clip(np.maximum(arr_r[..., 3], arr_rb[..., 3] * 0.72), 0, 255)
    save_ss(Image.fromarray(arr_r.astype(np.uint8), "RGBA"), "tex_circuit_wall_rear.png", (1600, 340))


# =============================================================================
# 3. OVERHEAD ANGLED MONITORS A & B (TRUE-BLACK BACKGROUND FOR BATTLE MODE!)
# =============================================================================
def gen_overhead_monitors():
    # --- POD A: Rainbow spectrum | Cream/Red schematic | Blue/Green wedge | Glowing Emerald Ring 'O' ---
    W, H = 2048, 640
    im = Image.new("RGB", (W, H), (2, 3, 4))
    d = ImageDraw.Draw(im)
    pad, gap = 26, 22
    pw = (W - 2 * pad - 3 * gap) // 4
    ph = H - 2 * pad

    # --- POD A: Authentic Dark Tokusatsu CRT Glass (`rkyv_wide_135s` & `ep16_49s` — zero MS-Paint neon!) ---
    W, H = 2048, 640
    im = Image.new("RGB", (W, H), (3, 6, 8))
    d = ImageDraw.Draw(im)
    pad, gap = 26, 22
    pw = (W - 2 * pad - 3 * gap) // 4
    ph = H - 2 * pad

    # Panel 1: Refined monochrome teal-amber frequency bars on deep CRT glass
    x0 = pad
    d.rectangle([x0, pad, x0 + pw, pad + ph], fill=(4, 10, 14), outline=(18, 30, 36), width=4)
    colors = [
        (36, 138, 178), (38, 162, 166), (42, 174, 128), (74, 168, 92),
        (162, 156, 56), (178, 118, 42), (172, 66, 48), (118, 72, 132), (54, 124, 172)
    ]
    bh = (ph - 44) // len(colors)
    widths = [0.68, 0.82, 0.88, 0.74, 0.90, 0.78, 0.70, 0.82, 0.58]
    for i, (c, wf) in enumerate(zip(colors, widths)):
        by = pad + 22 + i * bh
        bw = int((pw - 40) * wf)
        d.rectangle([x0 + 20, by + 8, x0 + 20 + bw, by + bh - 8], fill=c)
        for tx in range(x0 + 20, x0 + pw - 20, 44):
            d.line([(tx, by + 8), (tx, by + bh - 8)], fill=(4, 10, 14), width=5)

    # Panel 2: Dark slate CRT tactical telemetry readout & muted amber waveform
    x1 = x0 + pw + gap
    d.rectangle([x1, pad, x1 + pw, pad + ph], fill=(5, 11, 15), outline=(20, 32, 38), width=4)
    for gy in range(pad + 44, pad + ph - 30, 44):
        d.line([(x1 + 22, gy), (x1 + pw - 22, gy)], fill=(12, 28, 36), width=2)
    for rx in range(x1 + 36, x1 + pw - 36, 30):
        hh = int(42 + 68 * abs(math.sin(rx * 0.045)))
        d.rectangle([rx, pad + int(ph * 0.48) - hh, rx + 16, pad + int(ph * 0.48)], fill=(176, 86, 42))
    d.rectangle([x1 + 24, pad + int(ph * 0.58), x1 + pw // 2 - 8, pad + ph - 26], fill=(14, 34, 44), outline=(42, 112, 136), width=3)
    d.rectangle([x1 + pw // 2 + 8, pad + int(ph * 0.58), x1 + pw - 24, pad + ph - 26], fill=(28, 18, 16), outline=(128, 56, 44), width=3)

    # Panel 3: Deep cobalt-teal CAD sector radar & clean diagonal vector scanline
    x2 = x1 + pw + gap
    d.rectangle([x2, pad, x2 + pw, pad + ph], fill=(5, 16, 28), outline=(22, 42, 54), width=4)
    scx2, scy2 = x2 + pw // 2, pad + ph // 2
    for rr in (150, 104, 58):
        d.ellipse([scx2 - rr, scy2 - rr, scx2 + rr, scy2 + rr], outline=(34, 128, 148), width=4)
    d.line([(x2 + 20, pad + ph - 24), (x2 + pw - 20, pad + 24)], fill=(54, 188, 144), width=8)
    d.line([(x2 + 24, scy2), (x2 + pw - 24, scy2)], fill=(22, 74, 96), width=2)

    # Panel 4: ICONIC GLOWING EMERALD GREEN RING 'O' (ep16_11s, ep16_59s, rkyv_wide_183s!)
    x3 = x2 + pw + gap
    d.rectangle([x3, pad, x3 + pw, pad + ph], fill=(2, 6, 5), outline=(18, 48, 34), width=4)
    rcx, rcy = x3 + pw // 2, pad + ph // 2
    rad = int(min(pw, ph) * 0.34)
    halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hd.ellipse([rcx - rad, rcy - rad, rcx + rad, rcy + rad], outline=(28, 215, 102, 185), width=42)
    halo = halo.filter(ImageFilter.GaussianBlur(20))
    im.paste(halo.convert("RGB"), (0, 0), halo.split()[3])
    d = ImageDraw.Draw(im)
    d.ellipse([rcx - rad, rcy - rad, rcx + rad, rcy + rad], outline=(62, 215, 124), width=26)
    d.ellipse([rcx - rad + 8, rcy - rad + 8, rcx + rad - 8, rcy + rad - 8], outline=(188, 240, 206), width=9)
    arr_a = np.asarray(im, dtype=np.float32)
    scan_a = (0.82 + 0.18 * ((np.arange(H) % 4) < 2))[:, None, None]
    im = Image.fromarray(np.clip(arr_a * scan_a, 0, 255).astype(np.uint8), "RGB")
    save_ss(im, "tex_overhead_mon_a.png", (1536, 480))

    # --- POD B: Refined Dark Teal/Indigo Technical Oscilloscope + 5 Subtle Ranger Indicator Lamps ---
    W2, H2 = 2048, 768
    im2 = Image.new("RGB", (W2, H2), (3, 6, 8))
    d2 = ImageDraw.Draw(im2)
    pad, midx = 30, W2 // 2
    lx0, ly0, lx1, ly1 = pad, pad, midx - 22, H2 - pad
    d2.rectangle([lx0, ly0, lx1, ly1], fill=(5, 11, 18), outline=(22, 36, 48), width=5)
    d2.rectangle([lx0 + 24, ly0 + 24, lx1 - 24, ly0 + 78], fill=(18, 86, 132))
    for gy in range(ly0 + 120, ly1 - 30, 56):
        d2.line([(lx0 + 24, gy), (lx1 - 24, gy)], fill=(24, 62, 88), width=3)
    for gx in range(lx0 + 40, lx1 - 20, 88):
        d2.line([(gx, ly0 + 120), (gx, ly1 - 30)], fill=(18, 48, 72), width=2)
    pts = [(lx0 + 30 + i * 24, int(ly0 + 410 + 96 * math.sin(i * 0.42) * math.cos(i * 0.14))) for i in range(36)]
    d2.line(pts, fill=(84, 198, 224), width=8)

    rx0, ry0, rx1, ry1 = midx + 22, pad, W2 - pad, int(H2 * 0.64)
    d2.rectangle([rx0, ry0, rx1, ry1], fill=(3, 12, 10), outline=(24, 72, 52), width=5)
    for k in range(2):
        bx0 = rx0 + 28 + k * ((rx1 - rx0 - 76) // 2 + 20)
        bw = (rx1 - rx0 - 76) // 2
        d2.rectangle([bx0, ry0 + 24, bx0 + bw, ry1 - 24], fill=(4, 24, 18), outline=(42, 152, 98), width=4)
        wpts = [(bx0 + 18 + i * 22, int((ry0 + ry1) / 2 + 78 * math.sin(i * 0.55 + k * 2.0))) for i in range(16)]
        d2.line(wpts, fill=(88, 204, 146), width=8)

    # 5 Compact Recessed Ranger Unit Status Indicators (crisp, non-toy!)
    orb_cols = [(196, 36, 38), (198, 114, 28), (196, 174, 38), (36, 174, 82), (38, 152, 198)]
    oy = int(H2 * 0.81)
    ospan = (rx1 - rx0) - 110
    orad = 42
    for i, oc in enumerate(orb_cols):
        ox = rx0 + 55 + int(i * ospan / 4)
        d2.ellipse([ox - orad - 10, oy - orad - 10, ox + orad + 10, oy + orad + 10], fill=(14, 18, 22), outline=(36, 46, 54), width=4)
        d2.ellipse([ox - orad, oy - orad, ox + orad, oy + orad], fill=oc)
        d2.ellipse([ox - orad // 2, oy - orad // 2, ox + orad // 4, oy + orad // 4], fill=(215, 228, 236))
    arr_b = np.asarray(im2, dtype=np.float32)
    scan_b = (0.82 + 0.18 * ((np.arange(H2) % 4) < 2))[:, None, None]
    im2 = Image.fromarray(np.clip(arr_b * scan_b, 0, 255).astype(np.uint8), "RGB")
    save_ss(im2, "tex_overhead_mon_b.png", (1536, 576))


# =============================================================================
# 4. SWP34 MAGNETIC SYSTEM & SP LICENSE CENTRAL DECK (Exact UV->Meter Alignment!)
# =============================================================================
def gen_swp34_console_panel():
    """Museum-Grade Film-Exact `ep49_110s.jpg` (SUPER MAGNETIC SYSTEM) & `rkyv_189s.jpg` (...LICENSE/IN) Deck
    + paired ORM (Roughness/Metallic/AO) & Tangent-Space Normal Maps!
    Mapped onto Helm_DeckGraphics (1.70m x 0.70m) with normal_dir='+Z':
      - Pilot Left (+X = +0.85m) -> u = 0.0  (px_x = 0)
      - Pilot Right (-X = -0.85m) -> u = 1.0 (px_x = W)
      - Top / Front (-Y = -0.35m) -> v = 1.0 (px_y = 0 in Pillow!)
      - Bottom / Pilot (+Y = +0.35m) -> v = 0.0 (px_y = H in Pillow!)
    """
    W, H = 2048, 844
    # Satin naval blue-grey enamel deck (#8A9BA6) matching ep49_110s.jpg!
    im = Image.new("RGB", (W, H), (138, 155, 166))
    hm = Image.new("L", (W, H), 160)
    rm = Image.new("L", (W, H), 92)   # satin enamel R ~ 0.36
    mm = Image.new("L", (W, H), 36)   # subtle metallic M ~ 0.14
    d = ImageDraw.Draw(im)
    dh, dr, dm = ImageDraw.Draw(hm), ImageDraw.Draw(rm), ImageDraw.Draw(mm)

    def to_px(lx, ly):
        return (int((0.85 - lx) / 1.70 * W), int((0.35 + ly) / 0.70 * H))

    # Realistic anisotropic brushed aluminum/enamel horizontal micro-grain
    rng = np.random.default_rng(110)
    row_n = rng.normal(0.0, 2.2, (H, 1, 1)).astype(np.float32)
    pix_n = rng.normal(0.0, 1.4, (H, W, 1)).astype(np.float32)

    # Outer recessed bevel border & center split divider
    d.rectangle([20, 20, W - 20, H - 20], outline=(48, 56, 62), width=8)
    dh.rectangle([20, 20, W - 20, H - 20], outline=90, width=8)
    cx_div, _ = to_px(0.0, 0.0)
    d.line([(cx_div, 20), (cx_div, H - 20)], fill=(38, 46, 52), width=10)
    dh.line([(cx_div, 20), (cx_div, H - 20)], fill=72, width=10)

    # --- LEFT HALF (local_x in [+0.82 .. +0.04]): `ep49_110s.jpg` SUPER MAGNETIC SYSTEM ---
    x_l0, y_t0 = to_px(+0.80, -0.30)
    x_l1, y_b0 = to_px(+0.05, +0.27)
    d.rectangle([x_l0, y_t0, x_l1, y_b0], fill=(138, 155, 166), outline=(34, 38, 40), width=5)
    dh.rectangle([x_l0, y_t0, x_l1, y_b0], outline=115, width=5)

    # Crisp 2.5mm printed matte-black technical L-bracket lines framing the 3x3 control matrix (ep49_110s!)
    bx_a, by_a = to_px(+0.76, -0.25)
    bx_b, by_b = to_px(+0.08, +0.24)
    d.rectangle([bx_a, by_a, bx_b, by_b], outline=(34, 38, 40), width=4)
    # Fine horizontal technical line passing behind upper-left emerald pilot jewel (x=+0.72, y=-0.22)
    ey_px = to_px(+0.72, -0.22)[1]
    d.line([(bx_a, ey_px), (to_px(+0.56, -0.22)[0], ey_px)], fill=(34, 38, 40), width=3)

    f_name = load_font(34, bold=True)
    f_lbl = load_font(20, bold=True)
    f_tiny = load_font(15, bold=True)
    # Clean sleek technical header rule matching `ep49_110s.jpg` (zero cramped grazing-angle top-border text!)
    hl0 = to_px(+0.76, -0.278)
    hl1 = to_px(+0.08, -0.278)
    d.line([hl0, hl1], fill=(42, 48, 54), width=5)
    dh.line([hl0, hl1], fill=104, width=5)

    # 3 ALIGNED COLUMNS: bx = +0.58, +0.42, +0.26
    sub_tags = ("MAG-A1", "MAG-B2", "MAG-C3")
    for idx, bx in enumerate((+0.58, +0.42, +0.26)):
        # Row 1: Sleek 4.2:1 dark recessed slot STRICTLY MATCHING the slim 3D smoked-amber lens (`ep49_110s` — ZERO split bar!)
        p0 = to_px(bx + 0.044, -0.152)
        p1 = to_px(bx - 0.044, -0.124)
        d.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=(28, 30, 34), outline=(18, 20, 24), width=3)
        dh.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=92)
        dr.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=42)
        dm.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=12)

        # Row 2: Deep matte charcoal-black recessed square collar for milky-white dome pushbutton (y=-0.01)
        b0 = to_px(bx + 0.044, -0.054)
        b1 = to_px(bx - 0.044, +0.034)
        d.rectangle([b0[0], b0[1], b1[0], b1[1]], fill=(38, 40, 43), outline=(20, 22, 24), width=4)
        dh.rectangle([b0[0], b0[1], b1[0], b1[1]], fill=82)
        dr.rectangle([b0[0], b0[1], b1[0], b1[1]], fill=165)

        # Crisp black dash tick connecting button & toggle
        d0 = to_px(bx + 0.022, +0.054)
        d1 = to_px(bx - 0.022, +0.068)
        d.rectangle([d0[0], d0[1], d1[0], d1[1]], fill=(28, 32, 34))

        # Row 3: Compact chrome toggle mounting collar guide (y=+0.12)
        tc = to_px(bx, +0.12)
        d.ellipse([tc[0] - 18, tc[1] - 18, tc[0] + 18, tc[1] + 18], fill=(78, 86, 92), outline=(34, 38, 42), width=3)
        dh.ellipse([tc[0] - 18, tc[1] - 18, tc[0] + 18, tc[1] + 18], fill=115)

    # Bottom recessed nameplate 'SUPER MAGNETIC SYSTEM' + parallel micro-text sub-strip + grey triangle (`ep49_110s.jpg`!)
    np0 = to_px(+0.74, +0.175)
    np1 = to_px(+0.11, +0.232)
    d.rectangle([np0[0], np0[1], np1[0], np1[1]], fill=(154, 170, 180), outline=(44, 50, 54), width=4)
    dh.rectangle([np0[0], np0[1], np1[0], np1[1]], fill=185)
    d.text((np0[0] + 24, np0[1] + 10), "SUPER  MAGNETIC  SYSTEM", font=f_name, fill=(20, 24, 28))
    # Parallel dark technical sub-label strip
    sp0 = to_px(+0.74, +0.236)
    sp1 = to_px(+0.22, +0.262)
    d.rectangle([sp0[0], sp0[1], sp1[0], sp1[1]], fill=(32, 36, 40))
    d.text((sp0[0] + 18, sp0[1] + 4), "D.B.D.S. MAGNETIC LOCKOUT // UNIT-01", font=f_tiny, fill=(214, 224, 232))
    # Cool-grey triangle decal overlapping bottom bracket (`ep49_110s.jpg`)
    gt_c = to_px(+0.15, +0.252)
    d.polygon([(gt_c[0], gt_c[1] - 18), (gt_c[0] + 20, gt_c[1] + 16), (gt_c[0] - 20, gt_c[1] + 16)], fill=(154, 166, 174), outline=(38, 42, 46), width=2)

    # --- RIGHT HALF (local_x in [-0.05 .. -0.80]): `rkyv_189s.jpg` SP / MASTER LICENSE DOCK ---
    # Crisp matte off-white deck plate (#D6DCE0) inside thin crimson-red pinstripe border (#B81E24)!
    r0 = to_px(-0.07, -0.275)
    r1 = to_px(-0.78, +0.275)
    d.rectangle([r0[0], r0[1], r1[0], r1[1]], fill=(214, 220, 224), outline=(184, 30, 36), width=9)
    d.rectangle([r0[0] + 18, r0[1] + 18, r1[0] - 18, r1[1] - 18], outline=(94, 102, 108), width=3)
    dh.rectangle([r0[0], r0[1], r1[0], r1[1]], fill=172)
    dr.rectangle([r0[0] + 10, r0[1] + 10, r1[0] - 10, r1[1] - 10], fill=104)  # matte off-white R~0.41
    dm.rectangle([r0[0] + 10, r0[1] + 10, r1[0] - 10, r1[1] - 10], fill=14)

    # Recessed vented emerald light slot trough (`|||||||||` at y = -0.195 — rkyv_189s.jpg!)
    g0 = to_px(-0.14, -0.222)
    g1 = to_px(-0.70, -0.168)
    d.rectangle([g0[0], g0[1], g1[0], g1[1]], fill=(14, 48, 28), outline=(44, 50, 54), width=5)
    dh.rectangle([g0[0], g0[1], g1[0], g1[1]], fill=72)
    for vx in range(g0[0] + 18, g1[0] - 12, 26):
        d.rectangle([vx, g0[1] + 6, vx + 10, g1[1] - 6], fill=(28, 34, 36))
        dh.rectangle([vx, g0[1] + 6, vx + 10, g1[1] - 6], fill=145)

    # Dark recessed octagonal cradle shadow strictly INSIDE the silver octagonal dock footprint (ZERO protruding corner mat!)
    c0 = to_px(-0.31, -0.078)
    c1 = to_px(-0.57, +0.094)
    d.rectangle([c0[0], c0[1], c1[0], c1[1]], fill=(44, 48, 54), outline=(22, 26, 30), width=4)
    dh.rectangle([c0[0], c0[1], c1[0], c1[1]], fill=82)

    # Metallic silver framed `...LICENSE / IN ▲` badge at lower-right (`rkyv_189s.jpg`)
    lb0 = to_px(-0.34, +0.182)
    lb1 = to_px(-0.74, +0.246)
    d.rectangle([lb0[0], lb0[1], lb1[0], lb1[1]], fill=(176, 186, 192), outline=(58, 64, 70), width=4)
    dh.rectangle([lb0[0], lb0[1], lb1[0], lb1[1]], fill=198)
    dm.rectangle([lb0[0], lb0[1], lb1[0], lb1[1]], fill=155)
    d.text((lb0[0] + 18, lb0[1] + 12), "...LICENSE / IN", font=f_lbl, fill=(20, 24, 28))
    # (3D beveled crimson triangle sits cleanly inside right badge end via cockpit_hero_props_lib -> ZERO double triangle!)
    # Crisp high-contrast left sub-caption
    d.text((to_px(-0.11, +0.198)[0], to_px(-0.11, +0.198)[1]), "S.P.D. AUTH", font=f_tiny, fill=(28, 34, 40))

    # Apply subtle metallic micro-grain to albedo
    im_arr = np.clip(np.asarray(im, dtype=np.float32) + row_n + pix_n, 0, 255).astype(np.uint8)
    im = Image.fromarray(im_arr, "RGB")

    ao_arr = np.clip(182 + (np.asarray(hm.filter(ImageFilter.GaussianBlur(3)), dtype=np.float32) - 80) * 0.65, 130, 255).astype(np.uint8)
    orm_im = Image.merge("RGB", (Image.fromarray(ao_arr, "L"), rm, mm))
    nrm_im = _height_img_to_normal(hm.filter(ImageFilter.GaussianBlur(1)), strength=2.6)

    save_ss(im, "tex_swp34_console_panel.png", (1700, 700))
    save_ss(orm_im, "tex_swp34_console_panel_orm.png", (1024, 422))
    save_ss(nrm_im, "tex_swp34_console_panel_normal.png", (1024, 422))


# =============================================================================
# 5. DEKARANGER TRUE GEOMETRIC BLOCK NUMERALS (1-5) + MERGED 'SPD★' STENCIL
# =============================================================================
def _draw_deka_numeral(d: ImageDraw.ImageDraw, digit: int, col: tuple[int, int, int], S: int):
    """Draw authentic Dekaranger geometric block numerals with 100% open/unambiguous silhouettes!"""
    m = int(S * 0.18)
    x0, x1 = m, S - m
    y0, y1 = int(S * 0.11), int(S * 0.89)
    xm, ym = S // 2, S // 2
    t = int(S * 0.135)

    if digit == 1:
        d.rectangle([xm - t // 2, y0, xm + t // 2, y1], fill=col)
        d.rectangle([xm - int(t * 1.45), y0, xm + t // 2, y0 + t], fill=col)
        d.rectangle([x0 + int(t * 0.7), y1 - t, x1 - int(t * 0.7), y1], fill=col)
    elif digit == 2:
        d.rectangle([x0, y0, x1, y0 + t], fill=col)
        d.rectangle([x1 - t, y0, x1, ym + t // 2], fill=col)
        d.rectangle([x0, ym - t // 2, x1, ym + t // 2], fill=col)
        d.rectangle([x0, ym - t // 2, x0 + t, y1], fill=col)
        d.rectangle([x0, y1 - t, x1, y1], fill=col)
    elif digit == 3:
        # AUTHENTIC DEKARANGER CHEST-EMBLEM '3' (split-stem geometric green badge seen on Pedestal #3 in rkyv_wide_183s!)
        d.rectangle([x0 + int(t * 0.6), y0, x1, y0 + t], fill=col)
        d.rectangle([x1 - t, y0, x1, y1], fill=col)
        d.rectangle([x0 + int(t * 1.15), ym - t // 2, x1, ym + t // 2], fill=col)
        d.rectangle([x0 + int(t * 0.6), y1 - t, x1, y1], fill=col)
        # Signature Dekaranger left vertical split-bar accent (clearly detached from top/bottom bars so it NEVER reads as '8'!)
        gap_s = int(t * 0.72)
        d.rectangle([x0, y0 + t + gap_s, x0 + int(t * 0.80), ym - int(t * 0.45)], fill=col)
        d.rectangle([x0, ym + int(t * 0.45), x0 + int(t * 0.80), y1 - t - gap_s], fill=col)
    elif digit == 4:
        d.rectangle([x0, y0, x0 + t, ym + t // 2], fill=col)
        d.rectangle([x0, ym - t // 2, x1, ym + t // 2], fill=col)
        d.rectangle([x1 - t, y0, x1, y1], fill=col)
    elif digit == 5:
        # AUTHENTIC DEKARANGER STENCIL '5' seen on Wing #5 in rkyv_wide_183s/187s!
        # Tall full-height left vertical stem + detached top-right dash + center bridge + right lower leg (OPEN BOTTOM!)
        gap_s = int(t * 0.65)
        d.rectangle([x0, y0, x0 + t, y1], fill=col)                         # full-height left stem
        d.rectangle([x0 + t + gap_s, y0, x1, y0 + t], fill=col)             # detached top-right horizontal bar
        d.rectangle([x0, ym - t // 2, x1, ym + t // 2], fill=col)           # bold horizontal center bridge
        d.rectangle([x1 - t, ym - t // 2, x1, y1], fill=col)                # right lower vertical leg (clean open bottom!)


def gen_numerals_and_stencils():
    S = 1024
    specs = [
        (1, "red",    (245, 28, 38)),
        (2, "blue",   (24, 128, 255)),
        (3, "green",  (30, 236, 92)),
        (4, "yellow", (252, 206, 22)),
        (5, "pink",   (242, 34, 126)),
    ]
    for dig, cname, col in specs:
        im = Image.new("RGB", (S, S), (5, 7, 9))
        glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        _draw_deka_numeral(gd, dig, (*col, 165), S)
        glow = glow.filter(ImageFilter.GaussianBlur(20))
        im.paste(glow.convert("RGB"), (0, 0), glow.split()[3])
        d = ImageDraw.Draw(im)
        _draw_deka_numeral(d, dig, col, S)
        d.rectangle([16, 16, S - 16, S - 16], outline=(28, 34, 38), width=14)
        save_ss(im, f"tex_num_{dig}_{cname}.png", (512, 512))

    # Merged/overlapping bold wide 'SPD★' waist stencil (exact match to Pedestal #3 in rkyv_wide_183s!)
    W, H = 1024, 440
    im_s = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ds = ImageDraw.Draw(im_s)
    f_spd = load_font(235, bold=True)
    # Draw crisp bold SPD slightly left-of-center, then overlap 5-pointed star right into the 'D'!
    ds.text((75, 80), "SPD", font=f_spd, fill=(176, 190, 194, 230))
    scx, scy = 665, 220  # overlaps cleanly into the right side of 'D'!
    r_out, r_in = 172, 68
    spts = []
    for k in range(10):
        ang = math.radians(-90 + k * 36)
        rr = r_out if k % 2 == 0 else r_in
        spts.append((scx + math.cos(ang) * rr, scy + math.sin(ang) * rr))
    ds.polygon(spts, fill=(196, 208, 212, 235))
    # Horizontal subtle speed cutout stripe across SPD★ for authentic stencil punch
    ds.rectangle([60, 214, 920, 226], fill=(0, 0, 0, 0))
    save_ss(im_s, "tex_pedestal_spd_stencil.png", (512, 220))


# =============================================================================
# 6. RIGHT WALL STATUS COLUMN & REAR MONITORS (High-contrast dark bg for Battle Mode!)
# =============================================================================
def gen_wall_status_screens():
    """Pass 3 — Authentic Right-Wall Multi-Color Status Panel (exact match to ep16_49s & uvfa_101s!):
    2-tier layout:
      - Upper tier: Glowing green circle dial | Red/blue telemetry gauges | SIGNATURE bright white square
        bearing dark S.P.D. jackal-head icon next to twin glowing orange-red pill lamps!
      - Horizontal crisp white divider bar
      - Lower tier: 2 compact rows of glowing orange/yellow/cyan/blue indicator tiles + right vertical yellow bar!
    """
    W, H = 1024, 1080
    im = Image.new("RGB", (W, H), (3, 5, 7))
    d = ImageDraw.Draw(im)

    # Outer dark technical bezel
    d.rectangle([16, 16, W - 16, H - 16], outline=(38, 48, 54), width=8)

    # --- UPPER TIER (y: 36 .. 580) ---
    # 1. Top-Left: Glowing Bright Emerald Green Circle Gauge + red/amber sub-bars
    d.rectangle([38, 42, 330, 310], fill=(4, 14, 10), outline=(42, 62, 54), width=5)
    d.ellipse([96, 86, 272, 262], outline=(55, 250, 125), width=20)
    d.ellipse([136, 126, 232, 222], outline=(190, 255, 215), width=8)
    # 2. Top-Mid: Red & Electric Blue Horizontal Telemetry Bars
    d.rectangle([350, 42, 668, 310], fill=(8, 12, 20), outline=(42, 52, 66), width=5)
    for i in range(6):
        by = 62 + i * 38
        bw = int(120 + 145 * abs(math.sin(i * 1.15 + 0.5)))
        c = (252, 48, 36) if i < 2 else ((42, 180, 255) if i < 4 else (255, 190, 32))
        d.rectangle([372, by, 372 + bw, by + 22], fill=c)
    # 3. Top-Right: Twin Bright Orange-Red Pill Lamps + Amber Vertical Matrix (ep16_49s!)
    d.rectangle([688, 42, 986, 310], fill=(16, 8, 6), outline=(56, 42, 38), width=5)
    d.rounded_rectangle([718, 68, 845, 134], radius=24, fill=(255, 82, 24))
    d.rounded_rectangle([865, 68, 962, 134], radius=24, fill=(255, 42, 32))
    for r in range(3):
        for c_i in range(4):
            d.rectangle([718 + c_i * 62, 158 + r * 44, 764 + c_i * 62, 188 + r * 44],
                        fill=(255, 165, 24) if (r + c_i) % 2 == 0 else (255, 72, 32))

    # 4. Mid-Left: Glowing Blue Sector Radar + Cyan Waveform
    d.rectangle([38, 330, 560, 565], fill=(6, 16, 32), outline=(40, 74, 108), width=5)
    cx, cy = 185, 448
    for rr in (38, 72, 100):
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=(48, 185, 255), width=5)
    d.line([(cx - 105, cy), (cx + 105, cy)], fill=(120, 228, 255), width=3)
    d.line([(cx, cy - 105), (cx, cy + 105)], fill=(120, 228, 255), width=3)
    wpts = [(325 + i * 15, int(448 + 62 * math.sin(i * 0.65))) for i in range(15)]
    d.line(wpts, fill=(68, 245, 160), width=8)

    # 5. Mid-Right SIGNATURE: BRIGHT WHITE SQUARE WITH DARK S.P.D. JACKAL-HEAD SILHOUETTE (visible in ep16_49s & uvfa_101s!)
    d.rectangle([584, 330, 816, 565], fill=(242, 248, 252), outline=(90, 104, 114), width=6)
    jx, jy = 700, 448
    jackal = [
        (jx + 8, jy - 78), (jx + 34, jy - 30), (jx + 68, jy + 15), (jx + 74, jy + 62),
        (jx + 16, jy + 92), (jx - 6, jy + 92), (jx - 8, jy + 32), (jx - 45, jy + 30),
        (jx - 80, jy + 12), (jx - 84, jy - 8), (jx - 32, jy - 34),
    ]
    d.polygon(jackal, fill=(14, 18, 24))
    # Twin glowing red/orange vertical indicator pills beside the white jackal square
    d.rounded_rectangle([842, 342, 972, 438], radius=16, fill=(255, 58, 32))
    d.rounded_rectangle([842, 456, 972, 554], radius=16, fill=(255, 152, 22))

    # --- CRISP HORIZONTAL WHITE DIVIDER BAR (y: 590..610) ---
    d.rectangle([38, 592, 986, 610], fill=(228, 240, 248))

    # --- LOWER TIER (y: 634 .. 1042): 2 compact rows of colorful indicator tiles + right vertical yellow bar ---
    tile_cols_r1 = [(255, 148, 24), (255, 224, 34), (40, 195, 255), (255, 52, 40), (48, 236, 118)]
    tile_cols_r2 = [(38, 160, 255), (255, 62, 42), (255, 175, 26), (255, 232, 42), (44, 212, 255)]
    for row_i, cols in enumerate((tile_cols_r1, tile_cols_r2)):
        ty0 = 640 + row_i * 198
        ty1 = ty0 + 172
        for ci, tc in enumerate(cols):
            tx0 = 38 + ci * 168
            tx1 = tx0 + 152
            d.rectangle([tx0, ty0, tx1, ty1], fill=(10, 14, 20), outline=(44, 54, 62), width=4)
            d.rectangle([tx0 + 14, ty0 + 16, tx1 - 14, ty1 - 46], fill=tc)
            d.rectangle([tx0 + 14, ty1 - 32, tx0 + 95, ty1 - 14], fill=(215, 228, 238))

    # Signature Right Vertical Glowing Yellow Bar spanning the lower tier (ep16_49s!)
    d.rectangle([896, 640, 986, 1010], fill=(24, 20, 6), outline=(72, 64, 26), width=5)
    for gy in range(658, 990, 32):
        d.rectangle([912, gy, 970, gy + 20], fill=(255, 226, 36))

    save_ss(im, "tex_right_wall_status.png", (768, 810))

    # Rear cyan & amber screens (darker backgrounds for crisp contrast)
    W2, H2 = 1024, 1024
    im_l = Image.new("RGB", (W2, H2), (6, 14, 26))
    dl = ImageDraw.Draw(im_l)
    for gy in range(0, H2, 48):
        dl.line([(0, gy), (W2, gy)], fill=(18, 46, 82), width=2)
    for gx in range(0, W2, 48):
        dl.line([(gx, 0), (gx, H2)], fill=(18, 46, 82), width=2)
    dl.ellipse([120, 140, 620, 640], outline=(75, 210, 255), width=8)
    dl.ellipse([210, 230, 530, 550], outline=(55, 170, 240), width=5)
    dl.line([(370, 120), (370, 660)], fill=(100, 225, 255), width=4)
    dl.line([(100, 390), (640, 390)], fill=(100, 225, 255), width=4)
    for i in range(10):
        by = 140 + i * 52
        bw = int(120 + 180 * abs(math.cos(i * 0.6)))
        dl.rectangle([670, by, 670 + bw, by + 28], fill=(85, 220, 255))
    dl.rectangle([80, 720, 944, 920], fill=(10, 28, 52), outline=(95, 215, 255), width=6)
    f_t = load_font(42, bold=True)
    dl.text((120, 785), "DEKABASE SECTOR SCAN  //  OK", font=f_t, fill=(145, 235, 255))
    save_ss(im_l, "tex_rear_mon_cyan.png", (512, 512))

    im_r = Image.new("RGB", (W2, H2), (10, 5, 3))
    dr = ImageDraw.Draw(im_r)
    for gy in range(28, H2 - 28, 34):
        bright = 185 + int(70 * abs(math.sin(gy * 0.025)))
        dr.rectangle([42, gy, W2 - 42, gy + 18], fill=(245, int(bright * 0.56), 12))
        for gx in (280, 520, 760):
            dr.rectangle([gx, gy, gx + 20, gy + 18], fill=(10, 5, 3))
    save_ss(im_r, "tex_rear_mon_amber.png", (512, 512))


# =============================================================================
# 7. FRONT HEXAGONAL VIEWPORT TARGETING HUD (Exact ep16_1s soft-glow crosshairs!)
# =============================================================================
def gen_front_hud_reticle():
    W, H = 2048, 1024
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    cx, cy = W // 2, H // 2
    r_out, r_in = 228, 162

    # Soft atmospheric red laser crosshairs spanning FULL viewport width & height (ep16_1s!)
    gd.line([(0, cy), (cx - r_out - 12, cy)], fill=(255, 35, 25, 190), width=14)
    gd.line([(cx + r_out + 12, cy), (W, cy)], fill=(255, 35, 25, 190), width=14)
    gd.line([(cx, 0), (cx, cy - r_out - 12)], fill=(255, 35, 25, 190), width=14)
    gd.line([(cx, cy + r_out + 12), (cx, H)], fill=(255, 35, 25, 190), width=14)
    # Soft yellow-white glow under concentric double target rings
    for sa in (10, 100, 190, 280):
        gd.arc([cx - r_out, cy - r_out, cx + r_out, cy + r_out], sa, sa + 70, fill=(255, 240, 145, 210), width=26)
        gd.arc([cx - r_in, cy - r_in, cx + r_in, cy + r_in], sa + 6, sa + 64, fill=(255, 248, 185, 180), width=18)
    glow = glow.filter(ImageFilter.GaussianBlur(10))

    # Crisp core layer on top of soft optical bloom (NO non-canonical cyan brackets!)
    core = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(core)
    d.line([(0, cy), (cx - r_out - 8, cy)], fill=(255, 65, 52, 235), width=4)
    d.line([(cx + r_out + 8, cy), (W, cy)], fill=(255, 65, 52, 235), width=4)
    d.line([(cx, 0), (cx, cy - r_out - 8)], fill=(255, 65, 52, 235), width=4)
    d.line([(cx, cy + r_out + 8), (cx, H)], fill=(255, 65, 52, 235), width=4)

    for sa in (10, 100, 190, 280):
        d.arc([cx - r_out, cy - r_out, cx + r_out, cy + r_out], sa, sa + 70, fill=(255, 250, 195, 255), width=10)
        d.arc([cx - r_in, cy - r_in, cx + r_in, cy + r_in], sa + 6, sa + 64, fill=(255, 252, 222, 240), width=7)

    tick_col = (255, 246, 175, 250)
    d.line([(cx - r_out - 28, cy), (cx - r_in + 20, cy)], fill=tick_col, width=7)
    d.line([(cx + r_in - 20, cy), (cx + r_out + 28, cy)], fill=tick_col, width=7)
    d.line([(cx, cy - r_out - 28), (cx, cy - r_in + 20)], fill=tick_col, width=7)
    d.line([(cx, cy + r_in - 20), (cx, cy + r_out + 28)], fill=tick_col, width=7)

    final = Image.alpha_composite(glow, core)
    save_ss(final, "tex_front_hud_reticle.png", (1536, 768))


def main():
    print("Generating Pass 2 film-accurate DekaBase Robo cockpit textures...")
    gen_spd_police_crest()
    gen_circuit_friezes()
    gen_overhead_monitors()
    gen_swp34_console_panel()
    gen_numerals_and_stencils()
    gen_wall_status_screens()
    gen_front_hud_reticle()
    print(f"PASS2_TEXTURES_READY -> {OUT_DIR}")


if __name__ == "__main__":
    main()
