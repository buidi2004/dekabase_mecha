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
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "cockpit")
os.makedirs(OUT_DIR, exist_ok=True)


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
    d.polygon(banner_out, fill=(185, 196, 204, 255))

    banner_in = [
        (cx - 0.300 * S, cy - 0.258 * S), (cx - 0.160 * S, cy - 0.304 * S),
        (cx,             cy - 0.318 * S), (cx + 0.160 * S, cy - 0.304 * S),
        (cx + 0.300 * S, cy - 0.258 * S), (cx + 0.285 * S, cy - 0.172 * S),
        (cx + 0.148 * S, cy - 0.218 * S), (cx,             cy - 0.232 * S),
        (cx - 0.148 * S, cy - 0.218 * S), (cx - 0.285 * S, cy - 0.172 * S),
    ]
    d.polygon(banner_in, fill=(12, 15, 19, 255))

    # Centered crisp 'POLICE' lettering strictly inside curved black ribbon (zero edge clipping!)
    font_pol = load_font(104, bold=True)
    word = "POLICE"
    xs = [-0.210, -0.126, -0.044, 0.028, 0.100, 0.188]
    ys = [-0.232, -0.262, -0.276, -0.276, -0.262, -0.232]
    for ch, rx, ry in zip(word, xs, ys):
        bbox = d.textbbox((0, 0), ch, font=font_pol)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        d.text((cx + rx * S - tw / 2, cy + ry * S - th / 2 - 8), ch, font=font_pol, fill=(230, 238, 244, 255))

    # Smooth, iconic Anubian Dog-Head / Jackal profile facing LEFT (24 smooth contour vertices, zero stray lines!)
    dog_poly = [
        (cx + 0.015 * S, cy - 0.178 * S),  # sharp tall Anubis ear apex
        (cx + 0.058 * S, cy - 0.120 * S),  # upper rear ear edge
        (cx + 0.102 * S, cy - 0.068 * S),  # ear base / occiput
        (cx + 0.165 * S, cy - 0.015 * S),  # crown-to-neck sweep
        (cx + 0.228 * S, cy + 0.048 * S),  # upper nape
        (cx + 0.278 * S, cy + 0.118 * S),  # broad upper shoulder
        (cx + 0.282 * S, cy + 0.172 * S),  # outer shoulder curve
        (cx + 0.235 * S, cy + 0.245 * S),  # mid-right neck contour
        (cx + 0.162 * S, cy + 0.318 * S),  # lower-right neck taper
        (cx + 0.072 * S, cy + 0.376 * S),  # lower bevel right
        (cx - 0.008 * S, cy + 0.402 * S),  # bottom shield tip split
        (cx - 0.016 * S, cy + 0.355 * S),  # lower front throat
        (cx - 0.018 * S, cy + 0.215 * S),  # mid throat
        (cx - 0.025 * S, cy + 0.155 * S),  # upper throat corner
        (cx - 0.095 * S, cy + 0.152 * S),  # clean jaw angle
        (cx - 0.178 * S, cy + 0.138 * S),  # lower muzzle
        (cx - 0.258 * S, cy + 0.112 * S),  # chin taper
        (cx - 0.296 * S, cy + 0.076 * S),  # lower nose tip
        (cx - 0.304 * S, cy + 0.040 * S),  # sharp jackal nose apex
        (cx - 0.235 * S, cy + 0.008 * S),  # upper muzzle bridge
        (cx - 0.148 * S, cy - 0.032 * S),  # brow incline
        (cx - 0.088 * S, cy - 0.068 * S),  # forehead arch
        (cx - 0.045 * S, cy - 0.115 * S),  # front ear base
    ]
    d.polygon(dog_poly, fill=(238, 244, 248, 255))

    save_ss(img, "tex_spd_police_crest.png", (1024, 1024))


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
    # A) Left wall SPD frieze (3.3m segment -> 2048x384 RGBA, big commanding SPD spanning the red door!)
    W, H = 3072, 512
    im_spd = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im_spd)
    _draw_chunky_circuit_blocks(d, 0, W, H, seed=0)
    _draw_bold_hollow_spd(d, W // 2, H // 2, int(W * 0.42), H)
    save_ss(im_spd, "tex_circuit_wall_spd.png", (2048, 340))

    # B) Tileable rear/right wall circuit frieze (represents exactly 2.2m of wall per UV 1.0!)
    W2, H2 = 2400, 512
    im_rear = Image.new("RGBA", (W2, H2), (0, 0, 0, 0))
    d2 = ImageDraw.Draw(im_rear)
    _draw_chunky_circuit_blocks(d2, 0, W2, H2, seed=1)
    save_ss(im_rear, "tex_circuit_wall_rear.png", (1600, 340))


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

    # Panel 1: Rainbow spectrum bars
    x0 = pad
    d.rectangle([x0, pad, x0 + pw, pad + ph], fill=(3, 4, 6), outline=(28, 34, 38), width=4)
    colors = [
        (30, 175, 255), (30, 235, 225), (40, 240, 110), (140, 245, 50),
        (245, 230, 35), (255, 160, 25), (255, 65, 35), (245, 35, 140), (165, 45, 245)
    ]
    bh = (ph - 40) // len(colors)
    widths = [0.68, 0.85, 0.92, 0.78, 0.95, 0.82, 0.74, 0.88, 0.62]
    for i, (c, wf) in enumerate(zip(colors, widths)):
        by = pad + 20 + i * bh
        bw = int((pw - 36) * wf)
        d.rectangle([x0 + 18, by + 5, x0 + 18 + bw, by + bh - 6], fill=c)
        for tx in range(x0 + 18, x0 + pw - 18, 42):
            d.line([(tx, by + 5), (tx, by + bh - 6)], fill=(3, 4, 6), width=4)

    # Panel 2: Dark crimson & cream tactical readout (toned down cream so it doesn't blow out in Battle Mode!)
    x1 = x0 + pw + gap
    d.rectangle([x1, pad, x1 + pw, pad + ph], fill=(115, 108, 90), outline=(32, 36, 40), width=4)
    d.rectangle([x1 + 24, pad + 24, x1 + pw - 24, pad + int(ph * 0.50)], fill=(12, 8, 10))
    for rx in range(x1 + 40, x1 + pw - 40, 34):
        hh = int(60 + 82 * abs(math.sin(rx * 0.04)))
        d.rectangle([rx, pad + int(ph * 0.47) - hh, rx + 20, pad + int(ph * 0.47)], fill=(235, 65, 42))
    d.rectangle([x1 + 24, pad + int(ph * 0.55), x1 + pw // 2 - 8, pad + ph - 24], fill=(105, 28, 25))
    d.rectangle([x1 + pw // 2 + 8, pad + int(ph * 0.55), x1 + pw - 24, pad + ph - 24], fill=(16, 36, 48))

    # Panel 3: Diagonal split Blue / Emerald wedge
    x2 = x1 + pw + gap
    d.rectangle([x2, pad, x2 + pw, pad + ph], fill=(10, 36, 108), outline=(32, 46, 54), width=4)
    d.polygon([
        (x2 + 12, pad + ph - 12), (x2 + pw - 12, pad + 12), (x2 + pw - 12, pad + ph - 12),
    ], fill=(28, 215, 118))
    d.line([(x2 + 16, pad + ph - 16), (x2 + pw - 16, pad + 16)], fill=(220, 255, 240), width=16)

    # Panel 4: ICONIC GLOWING EMERALD GREEN RING 'O' (ep16_11s, ep16_59s, rkyv_wide_183s!)
    x3 = x2 + pw + gap
    d.rectangle([x3, pad, x3 + pw, pad + ph], fill=(2, 6, 4), outline=(24, 62, 40), width=4)
    rcx, rcy = x3 + pw // 2, pad + ph // 2
    rad = int(min(pw, ph) * 0.37)
    halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hd.ellipse([rcx - rad, rcy - rad, rcx + rad, rcy + rad], outline=(35, 255, 115, 230), width=52)
    halo = halo.filter(ImageFilter.GaussianBlur(20))
    im.paste(halo.convert("RGB"), (0, 0), halo.split()[3])
    d = ImageDraw.Draw(im)
    d.ellipse([rcx - rad, rcy - rad, rcx + rad, rcy + rad], outline=(95, 255, 155), width=36)
    d.ellipse([rcx - rad + 8, rcy - rad + 8, rcx + rad - 8, rcy + rad - 8], outline=(235, 255, 242), width=14)
    save_ss(im, "tex_overhead_mon_a.png", (1536, 480))

    # --- POD B: Magenta Grid | Emerald Dual Wave + 5 Glowing Orbs ---
    W2, H2 = 2048, 768
    im2 = Image.new("RGB", (W2, H2), (2, 3, 4))
    d2 = ImageDraw.Draw(im2)
    pad, midx = 30, W2 // 2
    lx0, ly0, lx1, ly1 = pad, pad, midx - 22, H2 - pad
    d2.rectangle([lx0, ly0, lx1, ly1], fill=(10, 6, 24), outline=(45, 38, 68), width=5)
    d2.rectangle([lx0 + 24, ly0 + 24, lx1 - 24, ly0 + 88], fill=(24, 155, 245))
    for gy in range(ly0 + 125, ly1 - 30, 56):
        d2.line([(lx0 + 24, gy), (lx1 - 24, gy)], fill=(195, 48, 210), width=5)
    for gx in range(lx0 + 40, lx1 - 20, 88):
        d2.line([(gx, ly0 + 125), (gx, ly1 - 30)], fill=(120, 38, 195), width=4)
    pts = [(lx0 + 30 + i * 24, int(ly0 + 410 + 120 * math.sin(i * 0.42) * math.cos(i * 0.14))) for i in range(36)]
    d2.line(pts, fill=(255, 160, 245), width=14)

    rx0, ry0, rx1, ry1 = midx + 22, pad, W2 - pad, int(H2 * 0.62)
    d2.rectangle([rx0, ry0, rx1, ry1], fill=(3, 14, 9), outline=(36, 120, 72), width=5)
    for k in range(2):
        bx0 = rx0 + 28 + k * ((rx1 - rx0 - 76) // 2 + 20)
        bw = (rx1 - rx0 - 76) // 2
        d2.rectangle([bx0, ry0 + 24, bx0 + bw, ry1 - 24], fill=(6, 42, 26), outline=(72, 245, 140), width=6)
        wpts = [(bx0 + 18 + i * 22, int((ry0 + ry1) / 2 + 95 * math.sin(i * 0.55 + k * 2.0))) for i in range(16)]
        d2.line(wpts, fill=(140, 255, 190), width=12)

    orb_cols = [(255, 34, 38), (255, 140, 20), (255, 228, 30), (38, 240, 90), (34, 205, 255)]
    oy = int(H2 * 0.80)
    ospan = (rx1 - rx0) - 90
    orad = 64
    for i, oc in enumerate(orb_cols):
        ox = rx0 + 45 + int(i * ospan / 4)
        d2.ellipse([ox - orad - 8, oy - orad - 8, ox + orad + 8, oy + orad + 8], fill=(14, 16, 20))
        d2.ellipse([ox - orad, oy - orad, ox + orad, oy + orad], fill=oc)
        d2.ellipse([ox - orad // 2, oy - orad // 2, ox + orad // 3, oy + orad // 3], fill=(255, 255, 255))
    save_ss(im2, "tex_overhead_mon_b.png", (1536, 576))


# =============================================================================
# 4. SWP34 MAGNETIC SYSTEM & SP LICENSE CENTRAL DECK (Exact UV->Meter Alignment!)
# =============================================================================
def gen_swp34_console_panel():
    """Mapped onto Helm_DeckGraphics (1.70m x 0.70m) with normal_dir='+Z':
      - Pilot Left (+X = +0.85m) -> u = 0.0  (px_x = 0)
      - Pilot Right (-X = -0.85m) -> u = 1.0 (px_x = W)
      - Top / Front (-Y = -0.35m) -> v = 1.0 (px_y = 0 in Pillow!)
      - Bottom / Pilot (+Y = +0.35m) -> v = 0.0 (px_y = H in Pillow!)
    Formula:
      px_x(local_x) = (0.85 - local_x) / 1.70 * W
      px_y(local_y) = (0.35 + local_y) / 0.70 * H
    """
    W, H = 2048, 844  # Exact 1.70 : 0.70 aspect ratio!
    im = Image.new("RGB", (W, H), (138, 146, 152))  # Mid cool brushed aluminum (never clips to white under AgX!)
    d = ImageDraw.Draw(im)

    def to_px(lx, ly):
        return (int((0.85 - lx) / 1.70 * W), int((0.35 + ly) / 0.70 * H))

    # Subtle brushed metal horizontal micro-grain
    for y in range(0, H, 3):
        sh = 135 + (y % 9) // 3
        d.line([(0, y), (W, y)], fill=(sh, sh + 8, sh + 13), width=1)

    # Outer recessed bevel border & center split divider
    d.rectangle([24, 24, W - 24, H - 24], outline=(62, 70, 76), width=8)
    cx_div, _ = to_px(0.0, 0.0)
    d.line([(cx_div, 24), (cx_div, H - 24)], fill=(54, 62, 68), width=8)

    # --- LEFT HALF (local_x in [+0.82 .. +0.04]): SWP34 MAGNETIC SYSTEM (exact ep49_110s 3x3 column grid!) ---
    x_l0, y_t0 = to_px(+0.80, -0.30)
    x_l1, y_b0 = to_px(+0.05, +0.26)
    d.rectangle([x_l0, y_t0, x_l1, y_b0], fill=(124, 132, 138), outline=(58, 66, 72), width=6)

    f_hdr = load_font(26, bold=True)
    f_name = load_font(38, bold=True)
    f_lbl = load_font(22, bold=True)
    hx, hy = to_px(+0.66, -0.28)
    d.text((hx, hy), "S.P.D. EARTH BRANCH // MAIN HELM UNIT-01", font=f_hdr, fill=(32, 38, 42))

    # 3 ALIGNED COLUMNS: bx = +0.58, +0.42, +0.26
    # Row 1 (y = -0.14): Reddish-brown translucent label strips (exact ep49_110s!)
    # Row 2 (y = -0.01): Recessed square button sockets (3D white pushbuttons sit here!)
    # Row 3 (y = +0.12): Toggle switch mounting sockets + black dash ticks (3D bat-handle toggles sit here!)
    for idx, bx in enumerate((+0.58, +0.42, +0.26)):
        # Brown/crimson translucent status label window (above button)
        p0 = to_px(bx + 0.045, -0.175)
        p1 = to_px(bx - 0.045, -0.105)
        d.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=(92, 42, 36), outline=(44, 48, 52), width=4)
        d.rectangle([p0[0] + 6, p0[1] + 6, p1[0] - 6, p1[1] - 6], fill=(128, 58, 46))
        # Dark recessed outline for square white pushbutton (Row 2, y = -0.01)
        b0 = to_px(bx + 0.042, -0.052)
        b1 = to_px(bx - 0.042, +0.032)
        d.rectangle([b0[0], b0[1], b1[0], b1[1]], fill=(54, 60, 66), outline=(36, 40, 44), width=4)
        # Black divider dash tick between button & toggle
        d0 = to_px(bx + 0.025, +0.055)
        d1 = to_px(bx - 0.025, +0.068)
        d.rectangle([d0[0], d0[1], d1[0], d1[1]], fill=(36, 40, 44))
        # Circular chrome-nut mounting ring guide for toggle switch (Row 3, y = +0.12)
        tc = to_px(bx, +0.12)
        d.ellipse([tc[0] - 26, tc[1] - 26, tc[0] + 26, tc[1] + 26], fill=(64, 70, 76), outline=(38, 42, 46), width=4)

    # Bottom metallic nameplate 'SWP34 MAGNETIC SYSTEM' strictly inside lower bay
    np0 = to_px(+0.72, +0.185)
    np1 = to_px(+0.12, +0.245)
    d.rectangle([np0[0], np0[1], np1[0], np1[1]], fill=(108, 116, 122), outline=(52, 58, 64), width=4)
    d.text((np0[0] + 34, np0[1] + 12), "SWP34  MAGNETIC  SYSTEM", font=f_name, fill=(24, 28, 32))

    # --- RIGHT HALF (local_x in [-0.05 .. -0.80]): SP / MASTER LICENSE DOCK (exact rkyv_189s!) ---
    # Crisp crimson-red perimeter frame strictly inside right panel
    r0 = to_px(-0.07, -0.27)
    r1 = to_px(-0.78, +0.27)
    d.rectangle([r0[0], r0[1], r1[0], r1[1]], fill=(134, 142, 148), outline=(168, 18, 22), width=12)
    d.rectangle([r0[0] + 22, r0[1] + 22, r1[0] - 22, r1[1] - 22], outline=(76, 84, 90), width=4)

    # Top recessed emerald light bar trough (EXACTLY at y = -0.195 -> 3D green bar sits squarely inside!)
    g0 = to_px(-0.14, -0.220)
    g1 = to_px(-0.70, -0.170)
    d.rectangle([g0[0], g0[1], g1[0], g1[1]], fill=(24, 62, 38), outline=(42, 48, 52), width=5)

    # Center recessed dark cradle cavity guide (x = -0.42, y = +0.01)
    c0 = to_px(-0.22, -0.12)
    c1 = to_px(-0.62, +0.14)
    d.rectangle([c0[0], c0[1], c1[0], c1[1]], fill=(38, 42, 48), outline=(22, 26, 30), width=6)

    # Strictly-inside crisp labels (ZERO border overflow!)
    lbl_pos = to_px(-0.13, +0.175)
    d.text((lbl_pos[0] + 18, lbl_pos[1]), "SP / MASTER LICENSE DOCK", font=f_hdr, fill=(26, 30, 34))
    sub_pos = to_px(-0.18, +0.218)
    d.text((sub_pos[0] + 24, sub_pos[1]), "LICENSE / IN  ▲  S.P.D. AUTH", font=f_lbl, fill=(142, 20, 24))

    save_ss(im, "tex_swp34_console_panel.png", (1700, 700))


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
