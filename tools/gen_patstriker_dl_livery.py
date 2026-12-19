#!/usr/bin/env python3
"""Generate millimeter-calibrated 2K Ortho Projection Livery Plates (Top, Side, Front, Rear)
for the user-supplied hard-surface PatStriker #01 3D sculpt (`patstriker_dl_20261218_202034.glb`,
leveled at S=10.60, +90Z, +2.52X, Z0=0.000m) matched 1:1 to `references/dekamachines/TSD-PatStriker.png`.

Coordinate mapping (world meters -> pixel UV):
  - TOP   (2048x2048): X in [-4.5, +4.5] (u=0..1), Y in [-6.5, +6.5] (v=0..1, v=0 is Front -Y, v=1 is Rear +Y)
                       PIL image y=0 is TOP (v=1 = Rear +Y), y=H-1 is BOTTOM (v=0 = Front -Y)!
  - SIDE  (2048x1024): Y in [-6.5, +6.5] (u=0..1, u=0 is Front -Y, u=1 is Rear +Y),
                       Z in [0.0, 5.0]   (v=0..1, PIL y=H-1 is Z=0, y=0 is Z=5.0)
  - FRONT (1024x1024): X in [-4.5, +4.5] (u=0..1), Z in [0.0, 5.0] (v=0..1)
  - REAR  (1024x1024): X in [-4.5, +4.5] (u=0..1), Z in [0.0, 5.0] (v=0..1)
"""

import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
PLATE_DIR = os.path.join(ROOT, "work", "patstriker_livery_plates")
QA_DIR = os.path.join(ROOT, "work", "patstriker_import_qa")
os.makedirs(PLATE_DIR, exist_ok=True)
os.makedirs(QA_DIR, exist_ok=True)

# Exact 2004 Toei Studio Prop Palette (`TSD-PatStriker.png`)
C_RED       = (204, 22, 26)
C_RED_DEEP  = (146, 12, 16)
C_WHITE     = (238, 241, 246)
C_WHITE_SH  = (205, 212, 222)
C_BLACK     = (18, 20, 25)
C_CARBON    = (28, 32, 39)
C_SEAM      = (14, 16, 20)
C_SILVER    = (186, 194, 206)
C_CHROME    = (222, 228, 236)
C_GUNMETAL  = (62, 68, 78)
C_VISOR     = (44, 6, 10)
C_VISOR_HI  = (96, 16, 22)
C_RUBY      = (96, 4, 8)
C_RUBY_DARK = (54, 2, 5)
C_RUBY_CORE = (176, 14, 18)
C_AMBER     = (232, 118, 12)
C_XENON     = (238, 245, 255)
C_TAIL_RED  = (224, 20, 22)
C_CYAN      = (36, 196, 248)
C_GOLD      = (228, 188, 92)

# PRM encoding: R = Roughness (0..255), G = Metallic (0..255), B = Clearcoat/Detail (unused in ORM, kept clean)
P_RED_PAINT = (38,  68, 255)   # Glossy metallic clearcoat PatRed (rough=0.15, met=0.27)
P_WHITE     = (44,  18, 255)   # Glossy Pearl-White (rough=0.17, met=0.07)
P_BLK_GLOSS = (32,  42, 255)   # Piano-black hood U-channel & chin (rough=0.13, met=0.16)
P_CARBON    = (140, 96, 60)    # Matte dark carbon rocker/diffuser (rough=0.55, met=0.38)
P_SILVER    = (56, 220, 160)   # Brushed silver trim (rough=0.22, met=0.86)
P_CHROME    = (24, 246, 220)   # Mirror chrome reflector/trim (rough=0.09, met=0.96)
P_GUNMETAL  = (78, 212, 120)   # Gunmetal side pod/intake (rough=0.31, met=0.83)
P_GLASS     = (12,  52, 255)   # Smoked ruby visor / crystal patolamp (rough=0.05, met=0.20)
P_LIGHT     = (16,  45, 255)   # Headlamp/taillight lens


def load_font(size: int):
    for p in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-BoldItalic.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def load_font_upright(size: int):
    for p in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


# World-to-pixel helpers
X_MIN, X_MAX = -4.5, 4.5
Y_MIN, Y_MAX = -6.5, 6.5
Z_MIN, Z_MAX =  0.0, 5.0


def top_pt(x, y, W=2048, H=2048):
    px = (x - X_MIN) / (X_MAX - X_MIN) * W
    py = (1.0 - (y - Y_MIN) / (Y_MAX - Y_MIN)) * H
    return (px, py)


def side_pt(y, z, W=2048, H=1024):
    px = (y - Y_MIN) / (Y_MAX - Y_MIN) * W
    py = (1.0 - (z - Z_MIN) / (Z_MAX - Z_MIN)) * H
    return (px, py)


def fr_pt(x, z, W=1024, H=1024):
    px = (x - X_MIN) / (X_MAX - X_MIN) * W
    py = (1.0 - (z - Z_MIN) / (Z_MAX - Z_MIN)) * H
    return (px, py)


def poly_fill(draws, pts, alb, prm, emi=None):
    draws[0].polygon(pts, fill=alb)
    draws[1].polygon(pts, fill=prm)
    if emi is not None:
        draws[2].polygon(pts, fill=emi)


def draw_police_shield(dr_alb, dr_prm, cx, cy, rad):
    """Crisp `TSD-PatStriker.png` gold/silver & black Anubian Dog POLICE crest on canopy white brow."""
    sh_out = [
        (cx - rad * 0.88, cy - rad * 0.86),
        (cx + rad * 0.88, cy - rad * 0.86),
        (cx + rad * 0.82, cy + rad * 0.14),
        (cx,              cy + rad * 0.96),
        (cx - rad * 0.82, cy + rad * 0.14),
    ]
    sh_in = [
        (cx - rad * 0.72, cy - rad * 0.70),
        (cx + rad * 0.72, cy - rad * 0.70),
        (cx + rad * 0.67, cy + rad * 0.10),
        (cx,              cy + rad * 0.78),
        (cx - rad * 0.67, cy + rad * 0.10),
    ]
    dr_alb.polygon(sh_out, fill=C_GOLD, outline=C_BLACK)
    dr_prm.polygon(sh_out, fill=P_CHROME)
    dr_alb.polygon(sh_in, fill=(232, 228, 212), outline=C_BLACK)
    # Top POLICE dark bar
    dr_alb.rectangle([cx - rad * 0.68, cy - rad * 0.66, cx + rad * 0.68, cy - rad * 0.28], fill=(24, 28, 36))
    f_pol = load_font_upright(max(12, int(rad * 0.30)))
    tb = dr_alb.textbbox((0, 0), "POLICE", font=f_pol)
    dr_alb.text((cx - (tb[2] - tb[0]) * 0.5 - tb[0], cy - rad * 0.62 - tb[1]), "POLICE", fill=(248, 224, 136), font=f_pol)
    # Stylized Anubian wolf/dog silhouette inside shield
    wolf = [
        (cx - rad * 0.42, cy + rad * 0.10),
        (cx - rad * 0.28, cy - rad * 0.22),
        (cx - rad * 0.10, cy - rad * 0.04),
        (cx + rad * 0.10, cy - rad * 0.04),
        (cx + rad * 0.28, cy - rad * 0.22),
        (cx + rad * 0.42, cy + rad * 0.10),
        (cx,              cy + rad * 0.58),
    ]
    dr_alb.polygon(wolf, fill=(20, 24, 32))
    # Subtle silver horizon flash across crest like TSD-PatStriker.png
    dr_alb.polygon([
        (cx - rad * 0.58, cy + rad * 0.20),
        (cx + rad * 0.58, cy + rad * 0.20),
        (cx,              cy - rad * 0.16),
    ], fill=(238, 240, 244))
    dr_alb.line([(cx - rad * 0.58, cy + rad * 0.20), (cx + rad * 0.58, cy + rad * 0.20)], fill=C_BLACK, width=max(2, int(rad * 0.04)))


def draw_sentai_one(dr_alb, cx, cy, h_px):
    """Iconic Dekaranger PatStriker bold black-outlined white `'1'` hood numeral (`TSD-PatStriker.png`)!
    In top view, front of car is DOWN (+py), so the numeral `'1'` is readable facing front (-Y) or top!
    Looking at `TSD-PatStriker.png`, the top of `'1'` points toward the cockpit (+Y / up in PIL) and base toward nose (-Y / down in PIL)!
    """
    w = h_px * 0.62
    # Bold black silhouette of angular Sentai "1"
    outer = [
        (cx - w * 0.48, cy - h_px * 0.34),
        (cx + w * 0.10, cy - h_px * 0.52),
        (cx + w * 0.34, cy - h_px * 0.52),
        (cx + w * 0.34, cy + h_px * 0.52),
        (cx - w * 0.20, cy + h_px * 0.52),
        (cx - w * 0.20, cy - h_px * 0.14),
        (cx - w * 0.48, cy - h_px * 0.06),
    ]
    # Crisp inner white hollow stripe (`TSD-PatStriker.png`!)
    inner = [
        (cx - w * 0.34, cy - h_px * 0.27),
        (cx + w * 0.08, cy - h_px * 0.41),
        (cx + w * 0.20, cy - h_px * 0.41),
        (cx + w * 0.20, cy + h_px * 0.41),
        (cx - w * 0.06, cy + h_px * 0.41),
        (cx - w * 0.06, cy - h_px * 0.20),
        (cx - w * 0.34, cy - h_px * 0.14),
    ]
    dr_alb.polygon(outer, fill=C_BLACK)
    dr_alb.polygon(inner, fill=C_WHITE)


def draw_spd_text(dr_alb, cx, cy, size, fg=C_BLACK, rot_deg=0.0):
    f = load_font(size)
    txt = "S.P.D"
    tb = dr_alb.textbbox((0, 0), txt, font=f)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    if abs(rot_deg) < 0.1:
        dr_alb.text((cx - tw * 0.5 - tb[0], cy - th * 0.5 - tb[1]), txt, fill=fg, font=f)
        return
    pad = 24
    tmp = Image.new("RGBA", (tw + pad * 2, th + pad * 2), (0, 0, 0, 0))
    td = ImageDraw.Draw(tmp)
    td.text((pad - tb[0], pad - tb[1]), txt, fill=(*fg, 255), font=f)
    tmp = tmp.rotate(rot_deg, resample=Image.Resampling.BICUBIC, expand=True)
    # Paste via parent image? We can access dr_alb._image cleanly
    im = dr_alb._image
    im.paste(tmp, (int(cx - tmp.width * 0.5), int(cy - tmp.height * 0.5)), tmp)


def gen_top_plates():
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_RED)
    prm = Image.new("RGB", (W, H), P_RED_PAINT)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Pearl-White Rear Section (Haunches + Shoulder Blocks + Open-Bridge Wing, Y > +2.85)
    # Tapered slightly forward at center behind patolamps (+2.95) and curving along flanks (+3.15)
    rear_white = [
        top_pt(-4.4, +3.15), top_pt(-2.5, +2.90), top_pt(0.0, +2.85),
        top_pt(+2.5, +2.90), top_pt(+4.4, +3.15),
        top_pt(+4.4, +6.50), top_pt(-4.4, +6.50),
    ]
    poly_fill(D, rear_white, C_WHITE, P_WHITE)

    # Dark engine bay trough between the patolamp deck and open rear wing bridge (`Y in [+3.25, +4.60], |X| < 1.80`)
    poly_fill(D, [top_pt(-1.82, +3.25), top_pt(+1.82, +3.25), top_pt(+1.82, +4.55), top_pt(-1.82, +4.55)], C_GUNMETAL, P_GUNMETAL)
    # Center gunmetal mechanical spine cap (`|X| < 0.72, Y in [+3.10, +4.70]`)
    poly_fill(D, [top_pt(-0.68, +3.10), top_pt(+0.68, +3.10), top_pt(+0.68, +4.72), top_pt(-0.68, +4.72)], C_SILVER, P_SILVER)
    poly_fill(D, [top_pt(-0.56, +3.55), top_pt(+0.56, +3.55), top_pt(+0.56, +4.55), top_pt(-0.56, +4.55)], (118, 124, 134), P_GUNMETAL)

    # Open-Bridge Pearl-White Rear Spoiler Top Deck (`|X| < 2.20, Y in [+4.65, +6.05]`)
    poly_fill(D, [top_pt(-2.25, +4.68), top_pt(+2.25, +4.68), top_pt(+2.25, +6.10), top_pt(-2.25, +6.10)], C_WHITE, P_WHITE)
    # Crisp Rear Spoiler Pylon Stepped Red/Silver Vent Ribs (`|X| in [1.85..2.30], Y in [+4.20..+5.10]`)
    for sx in (-1.0, +1.0):
        x_in, x_out = sorted([sx * 1.84, sx * 2.28])
        poly_fill(D, [top_pt(x_in, +4.25), top_pt(x_out, +4.25), top_pt(x_out, +5.15), top_pt(x_in, +5.15)], C_WHITE_SH, P_WHITE)
        for k in range(6):
            yy = +4.32 + k * 0.13
            D[0].polygon([top_pt(x_in + 0.04, yy), top_pt(x_out - 0.04, yy), top_pt(x_out - 0.04, yy + 0.05), top_pt(x_in + 0.04, yy + 0.05)], fill=(190, 52, 48))

    # Bold `S.P.D` on Rear Spoiler Top Wing (`TSD-PatStriker.png` — rotated 180° or readable from front/top!)
    sx_c, sy_c = top_pt(0.0, +5.38)
    draw_spd_text(D[0], sx_c, sy_c, size=140, fg=C_BLACK, rot_deg=180.0)

    # 2. Front Gloss-Black Chin Lip (`Y < -5.25`)
    chin = [
        top_pt(-3.5, -5.00), top_pt(-1.8, -5.30), top_pt(0.0, -5.35),
        top_pt(+1.8, -5.30), top_pt(+3.5, -5.00),
        top_pt(+4.4, -6.50), top_pt(-4.4, -6.50),
    ]
    poly_fill(D, chin, C_BLACK, P_BLK_GLOSS)

    # 3. Wide Gloss-Black U-Channel Hood Surround (`TSD-PatStriker.png` exact tapered U-shape cleanly framing hood & nose!)
    hood_u = [
        top_pt(-1.72, -4.62), top_pt(+1.72, -4.62),
        top_pt(+1.88, -3.35), top_pt(+1.82, -0.55),
        top_pt(+1.55, +0.35), top_pt(-1.55, +0.35),
        top_pt(-1.82, -0.55), top_pt(-1.88, -3.35),
    ]
    poly_fill(D, hood_u, C_BLACK, P_BLK_GLOSS)

    # 4. Raised Pearl-White Center Hood Cowl (`|X| <= 1.15, Y in [-3.42, -0.78]`, leaving crisp black moat behind nose!)
    hood_cowl = [
        top_pt(-0.84, -3.42), top_pt(+0.84, -3.42),
        top_pt(+1.16, -2.72), top_pt(+1.14, -0.95),
        top_pt(+0.98, -0.55), top_pt(-0.98, -0.55),
        top_pt(-1.14, -0.95), top_pt(-1.16, -2.72),
    ]
    poly_fill(D, hood_cowl, C_WHITE, P_WHITE)
    D[0].line(hood_cowl + [hood_cowl[0]], fill=C_SILVER, width=6)

    # Bold black-outlined white `"1"` numeral on the white center hood cowl (`TSD-PatStriker.png`)!
    ox, oy = top_pt(0.0, -2.18)
    draw_sentai_one(D[0], ox, oy, h_px=275)

    # 5. Raised Pearl-White Trapezoidal Front Nose Bridge (`|X| <= 1.16, Y in [-5.48, -4.16]` — crisp black moat behind!)
    nose_br = [
        top_pt(-1.08, -5.48), top_pt(+1.08, -5.48),
        top_pt(+1.18, -4.32), top_pt(+0.94, -4.16),
        top_pt(-0.94, -4.16), top_pt(-1.18, -4.32),
    ]
    poly_fill(D, nose_br, C_WHITE, P_WHITE)
    # 7 crisp vertical recessed dark grille slots along leading nose slope (`Y in [-5.30, -4.76]`)
    for k in range(7):
        gx = -0.78 + k * 0.26
        slot = [top_pt(gx - 0.055, -5.28), top_pt(gx + 0.055, -5.28), top_pt(gx + 0.055, -4.78), top_pt(gx - 0.055, -4.78)]
        poly_fill(D, slot, C_CARBON, P_CARBON)
        D[0].line(slot + [slot[0]], fill=(148, 155, 166), width=3)
    # Crisp `S.P.D` on flat upper deck of white front nose bridge (`Y = -4.46`)
    nx, ny = top_pt(0.0, -4.46)
    draw_spd_text(D[0], nx, ny, size=66, fg=C_BLACK, rot_deg=0.0)

    # 6. Twin Swept Triangular Fender Xenon Headlamps embedded cleanly inside crimson front fenders (`TSD-PatStriker.png`!)
    for sx in (-1.0, +1.0):
        hl_out = [
            top_pt(sx * 1.98, -4.55),
            top_pt(sx * 2.74, -4.25),
            top_pt(sx * 2.52, -3.05),
            top_pt(sx * 2.10, -3.35),
        ]
        hl_in = [
            top_pt(sx * 2.10, -4.40),
            top_pt(sx * 2.58, -4.18),
            top_pt(sx * 2.44, -3.28),
            top_pt(sx * 2.16, -3.50),
        ]
        hl_lamp = [
            top_pt(sx * 2.16, -4.30),
            top_pt(sx * 2.50, -4.12),
            top_pt(sx * 2.42, -3.72),
            top_pt(sx * 2.18, -3.88),
        ]
        poly_fill(D, hl_out, C_SILVER, P_CHROME)
        poly_fill(D, hl_in, (72, 82, 98), P_GLASS)
        poly_fill(D, hl_lamp, C_XENON, P_LIGHT, emi=(230, 242, 255))

    # 7. White Angled Cockpit Cheek Shrouds (`|X| in [0.85..2.18], Y in [-0.95..+1.25]`)
    for sx in (-1.0, +1.0):
        cheek = [
            top_pt(sx * 0.85, -0.92),
            top_pt(sx * 1.42, -0.78),
            top_pt(sx * 2.20, +0.30),
            top_pt(sx * 2.15, +1.25),
            top_pt(sx * 0.85, +1.25),
        ]
        poly_fill(D, cheek, C_WHITE, P_WHITE)
        D[0].line(cheek + [cheek[0]], fill=C_SILVER, width=5)

    # 8. Smoked-Ruby Cockpit Canopy Windshield filling 100% of sculpted concave recess (`|X| <= 0.90, Y in [-1.02..+0.32]`)
    canopy = [
        top_pt(-0.82, -1.02), top_pt(+0.82, -1.02),
        top_pt(+0.92, -0.35), top_pt(+0.84, +0.34),
        top_pt(-0.84, +0.34), top_pt(-0.92, -0.35),
    ]
    poly_fill(D, canopy, C_VISOR, P_GLASS)
    poly_fill(D, [top_pt(-0.62, -0.82), top_pt(+0.62, -0.82), top_pt(+0.70, -0.48), top_pt(-0.70, -0.48)], C_VISOR_HI, P_GLASS)
    D[0].line(canopy + [canopy[0]], fill=C_BLACK, width=9)

    # 9. White Dome Brow sitting directly on rounded dome crest (`Y in [+0.26..+1.22]`) carrying crisp `POLICE` Shield!
    brow = [
        top_pt(-0.76, +0.26), top_pt(+0.76, +0.26),
        top_pt(+0.88, +0.86), top_pt(+0.70, +1.24),
        top_pt(-0.70, +1.24), top_pt(-0.88, +0.86),
    ]
    poly_fill(D, brow, C_WHITE, P_WHITE)
    D[0].line(brow + [brow[0]], fill=C_SILVER, width=5)
    bx, by = top_pt(0.0, +0.76)
    draw_police_shield(D[0], D[1], bx, by, rad=82)

    # 10. HERO MASSIVE TWIN PRISMATIC CRYSTAL RUBY PATOLAMPS (`Y in [+1.08..+3.12]`) — Deep Wine-Ruby Jewel Depth!
    poly_fill(D, [top_pt(-2.55, +1.05), top_pt(+2.55, +1.05), top_pt(+2.55, +3.18), top_pt(-2.55, +3.18)], C_SILVER, P_SILVER)
    for sx in (-1.0, +1.0):
        x_in, x_out = sorted([sx * 0.56, sx * 2.46])
        dome = [top_pt(x_in, +1.12), top_pt(x_out, +1.12), top_pt(x_out, +3.08), top_pt(x_in, +3.08)]
        poly_fill(D, dome, C_RUBY_DARK, P_GLASS, emi=(32, 1, 2))
        # Inner crystal faceted ruby shell + localized parabolic chrome/ruby reflector cores (ZERO orange blowout!)
        ix0, ix1 = sorted([sx * 0.68, sx * 2.34])
        poly_fill(D, [top_pt(ix0, +1.24), top_pt(ix1, +1.24), top_pt(ix1, +2.94), top_pt(ix0, +2.94)], C_RUBY, P_GLASS, emi=(54, 2, 4))
        for k in range(2):
            ry = +1.64 + k * 0.72
            rx0, rx1 = sorted([sx * 0.92, sx * 1.96])
            bar = [top_pt(rx0, ry - 0.14), top_pt(rx1, ry - 0.14), top_pt(rx1, ry + 0.14), top_pt(rx0, ry + 0.14)]
            poly_fill(D, bar, C_RUBY_CORE, P_GLASS, emi=(125, 8, 10))
        # Crisp amber outer rear corner strobe lenses (`TSD-PatStriker.png` exact!)
        ax0, ax1 = sorted([sx * 1.98, sx * 2.46])
        amb = [top_pt(ax0, +2.38), top_pt(ax1, +2.38), top_pt(ax1, +3.06), top_pt(ax0, +3.06)]
        poly_fill(D, amb, C_AMBER, P_GLASS, emi=(185, 86, 6))
        D[0].line(dome + [dome[0]], fill=(42, 2, 4), width=7)

    # Center Silver & Gloss-Black H-Bridge Spine dividing the twin ruby patolamps (`|X| < 0.58`)
    poly_fill(D, [top_pt(-0.56, +1.08), top_pt(+0.56, +1.08), top_pt(+0.56, +3.18), top_pt(-0.56, +3.18)], C_SILVER, P_CHROME)
    poly_fill(D, [top_pt(-0.38, +1.25), top_pt(+0.38, +1.25), top_pt(+0.38, +2.98), top_pt(-0.38, +2.98)], (44, 48, 56), P_BLK_GLOSS)
    # Cross H-bar silver rivet strip
    poly_fill(D, [top_pt(-0.56, +1.96), top_pt(+0.56, +1.96), top_pt(+0.56, +2.24), top_pt(-0.56, +2.24)], C_SILVER, P_CHROME)

    # Crisp thin panel seams along fenders
    for sx in (-1.0, +1.0):
        D[0].line([top_pt(sx * 2.25, -2.55), top_pt(sx * 3.30, -2.55)], fill=C_SEAM, width=5)
        D[0].line([top_pt(sx * 2.25, -0.35), top_pt(sx * 3.30, -0.35)], fill=C_SEAM, width=5)

    alb.save(os.path.join(PLATE_DIR, "plate_top_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_top_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_top_emit.png"))
    return alb


def gen_side_plates():
    W, H = 2048, 1024
    alb = Image.new("RGB", (W, H), C_RED)
    prm = Image.new("RGB", (W, H), P_RED_PAINT)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Lower Gloss-Black Chin Bumper & Matte-Carbon Side Rocker Skirt (`Z < 1.56` sloping gently up toward rear!)
    lower_blk = [
        side_pt(-6.50, 0.00), side_pt(+6.50, 0.00),
        side_pt(+6.50, 1.92), side_pt(+3.20, 1.92),
        side_pt(+2.30, 1.85), side_pt(-0.60, 1.50),
        side_pt(-4.70, 1.48), side_pt(-5.80, 1.62),
        side_pt(-6.50, 1.65),
    ]
    poly_fill(D, lower_blk, C_BLACK, P_BLK_GLOSS)

    # Matte carbon inner wheel-arch liner & diffuser underbelly (`Z < 1.25`)
    poly_fill(D, [side_pt(-6.50, 0.00), side_pt(+6.50, 0.00), side_pt(+6.50, 1.28), side_pt(-6.50, 1.28)], C_CARBON, P_CARBON)

    # 2. Pearl-White Rear Haunch & Elevated Wing Pylon (`TSD-PatStriker.png` crisp diagonal cut!)
    rear_white = [
        side_pt(+2.90, 2.85), side_pt(+3.45, 1.92),
        side_pt(+6.50, 1.92), side_pt(+6.50, 5.00),
        side_pt(+2.80, 5.00),
    ]
    poly_fill(D, rear_white, C_WHITE, P_WHITE)
    # Crisp dark diagonal seam separating Red Mid-Flank from White Rear Haunch!
    D[0].line([side_pt(+2.90, 2.85), side_pt(+3.45, 1.92)], fill=C_SEAM, width=8)

    # 3. White Cockpit Cheek Shroud (`Y in [-0.70..+1.25], Z in [2.65..3.55]`)
    cheek = [
        side_pt(-0.65, 2.75), side_pt(+1.20, 2.82),
        side_pt(+1.20, 3.60), side_pt(+0.05, 3.55),
    ]
    poly_fill(D, cheek, C_WHITE, P_WHITE)

    # 4. Smoked-Ruby Canopy Side Profile (`Y in [-0.55..+0.95], Z in [3.25..4.00]`)
    poly_fill(D, [side_pt(-0.55, 3.15), side_pt(+0.95, 3.35), side_pt(+0.95, 4.05), side_pt(+0.05, 3.95)], C_VISOR, P_GLASS)

    # 5. Massive Prismatic Crystal Ruby Roof Patolamp Side Profile (`Y in [+1.05..+3.15], Z in [3.12..4.55]`)
    pato = [side_pt(+1.05, 3.12), side_pt(+3.12, 3.12), side_pt(+3.12, 4.55), side_pt(+1.05, 4.55)]
    poly_fill(D, pato, C_RUBY_DARK, P_GLASS, emi=(36, 1, 2))
    poly_fill(D, [side_pt(+1.18, 3.24), side_pt(+2.98, 3.24), side_pt(+2.98, 4.35), side_pt(+1.18, 4.35)], C_RUBY, P_GLASS, emi=(58, 3, 4))
    poly_fill(D, [side_pt(+1.38, 3.56), side_pt(+2.35, 3.56), side_pt(+2.35, 3.86), side_pt(+1.38, 3.86)], C_RUBY_CORE, P_GLASS, emi=(125, 8, 10))
    poly_fill(D, [side_pt(+2.42, 3.38), side_pt(+3.10, 3.38), side_pt(+3.10, 4.18), side_pt(+2.42, 4.18)], C_AMBER, P_GLASS, emi=(185, 86, 6))
    poly_fill(D, [side_pt(+1.05, 2.88), side_pt(+3.15, 2.88), side_pt(+3.15, 3.16), side_pt(+1.05, 3.16)], C_SILVER, P_SILVER)

    # 6. White Front Nose Bridge Side Profile (`Y in [-5.55..-4.05], Z in [1.62..2.55]`)
    poly_fill(D, [side_pt(-5.60, 1.62), side_pt(-4.05, 2.15), side_pt(-4.05, 2.58), side_pt(-5.60, 2.25)], C_WHITE, P_WHITE)

    # 7. Iconic `TSD-PatStriker.png` Red & Silver Lightning Bolt on Black Side Rocker (`Y in [-0.35..+0.45], Z in [0.95..1.80]`)
    bolt_out = [
        side_pt(-0.18, 1.05), side_pt(+0.05, 1.48), side_pt(-0.08, 1.48),
        side_pt(+0.22, 1.98), side_pt(+0.38, 1.98), side_pt(+0.12, 1.44),
        side_pt(+0.26, 1.44), side_pt(-0.02, 1.05),
    ]
    poly_fill(D, bolt_out, C_SILVER, P_CHROME)
    bolt_in = [
        side_pt(-0.10, 1.12), side_pt(+0.10, 1.48), side_pt(+0.00, 1.48),
        side_pt(+0.25, 1.90), side_pt(+0.32, 1.90), side_pt(+0.08, 1.46),
        side_pt(+0.18, 1.46), side_pt(-0.02, 1.12),
    ]
    poly_fill(D, bolt_in, C_RED, P_RED_PAINT)

    # 8. Flank Cooling Louver Gills (`TSD-PatStriker.png` 9 dark diagonal gills at Y in [+0.65..+2.45], Z in [1.96..2.26])
    for gi in range(9):
        gy = +0.72 + gi * 0.19
        gill = [side_pt(gy, 1.96), side_pt(gy + 0.08, 1.96), side_pt(gy + 0.12, 2.26), side_pt(gy + 0.04, 2.26)]
        poly_fill(D, gill, C_SEAM, P_CARBON)

    # Gunmetal Side Exhaust Pod (`Y in [+1.12..+2.56], Z in [1.74..2.06]`)
    poly_fill(D, [side_pt(+1.10, 1.72), side_pt(+2.58, 1.72), side_pt(+2.58, 2.05), side_pt(+1.10, 2.05)], C_GUNMETAL, P_GUNMETAL)

    # Fuel Hatch Seam Box on Front Red Fender (`Y in [-2.65..-2.05], Z in [1.80..2.22]`)
    D[0].rectangle([side_pt(-2.62, 2.22), side_pt(-2.05, 1.80)], outline=C_SEAM, width=5)

    # 9. Bold `S.P.D` centered cleanly inside the flat White Rear Haunch (`TSD-PatStriker.png`!) — Right side (+X) reads forward!
    alb_l = alb.copy()
    sx_c, sy_c = side_pt(+4.42, 2.46)
    draw_spd_text(D[0], sx_c, sy_c, size=94, fg=C_BLACK, rot_deg=0.0)
    # Left side (-X) needs horizontally flipped `S.P.D` in Y-ascending U so it reads 100% FORWARD when viewed from -X!
    tmp_spd = Image.new("RGBA", (480, 160), (0, 0, 0, 0))
    td = ImageDraw.Draw(tmp_spd)
    draw_spd_text(td, 240, 80, size=94, fg=C_BLACK, rot_deg=0.0)
    tmp_spd = tmp_spd.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    alb_l.paste(tmp_spd, (int(sx_c - 240), int(sy_c - 80)), tmp_spd)

    alb.save(os.path.join(PLATE_DIR, "plate_side_r_albedo.png"))
    alb_l.save(os.path.join(PLATE_DIR, "plate_side_l_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_side_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_side_emit.png"))
    return alb


def gen_front_plates():
    W, H = 1024, 1024
    alb = Image.new("RGB", (W, H), C_RED)
    prm = Image.new("RGB", (W, H), P_RED_PAINT)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # Gloss-Black Front Chin Bumper & Lower Intake (`Z < 1.62`)
    poly_fill(D, [fr_pt(-4.5, 0.0), fr_pt(+4.5, 0.0), fr_pt(+4.5, 1.58), fr_pt(-4.5, 1.58)], C_BLACK, P_BLK_GLOSS)
    # Recessed dark slatted radiator grille (`|X| < 1.25, Z in [0.85..1.48]`)
    poly_fill(D, [fr_pt(-1.28, 0.85), fr_pt(+1.28, 0.85), fr_pt(+1.28, 1.48), fr_pt(-1.28, 1.48)], C_CARBON, P_CARBON)
    for k in range(5):
        zz = 0.92 + k * 0.11
        D[0].line([fr_pt(-1.20, zz), fr_pt(+1.20, zz)], fill=C_GUNMETAL, width=6)

    # Gloss-Black Hood U-Channel (`|X| < 2.10, Z in [1.58..2.65]`)
    poly_fill(D, [fr_pt(-2.05, 1.58), fr_pt(+2.05, 1.58), fr_pt(+1.95, 2.68), fr_pt(-1.95, 2.68)], C_BLACK, P_BLK_GLOSS)

    # Pearl-White 7-Slot Front Nose Bridge (`|X| < 1.18, Z in [1.48..2.58]`)
    poly_fill(D, [fr_pt(-1.18, 1.48), fr_pt(+1.18, 1.48), fr_pt(+1.06, 2.58), fr_pt(-1.06, 2.58)], C_WHITE, P_WHITE)
    for k in range(7):
        gx = -0.84 + k * 0.28
        poly_fill(D, [fr_pt(gx - 0.065, 1.56), fr_pt(gx + 0.065, 1.56), fr_pt(gx + 0.065, 2.28), fr_pt(gx - 0.065, 2.28)], C_CARBON, P_CARBON)

    # White Cheek Shrouds & Smoked-Ruby Cockpit Canopy (`Z in [2.68..3.85]`)
    poly_fill(D, [fr_pt(-2.15, 2.68), fr_pt(+2.15, 2.68), fr_pt(+2.05, 3.45), fr_pt(-2.05, 3.45)], C_WHITE, P_WHITE)
    poly_fill(D, [fr_pt(-0.88, 2.85), fr_pt(+0.88, 2.85), fr_pt(+0.80, 3.85), fr_pt(-0.80, 3.85)], C_VISOR, P_GLASS)
    # White Dome Brow + `POLICE` Shield
    poly_fill(D, [fr_pt(-0.76, 3.55), fr_pt(+0.76, 3.55), fr_pt(+0.68, 4.18), fr_pt(-0.68, 4.18)], C_WHITE, P_WHITE)
    bx, by = fr_pt(0.0, 3.86)
    draw_police_shield(D[0], D[1], bx, by, rad=46)

    # Massive Twin Crystal Ruby Roof Patolamps (`Z in [3.28..4.55]`) + Silver H-Bridge
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.56, sx * 2.48])
        poly_fill(D, [fr_pt(x0, 3.28), fr_pt(x1, 3.28), fr_pt(x1, 4.55), fr_pt(x0, 4.55)], C_RUBY_DARK, P_GLASS, emi=(36, 1, 2))
        ix0, ix1 = sorted([sx * 0.85, sx * 2.15])
        poly_fill(D, [fr_pt(ix0, 3.52), fr_pt(ix1, 3.52), fr_pt(ix1, 4.08), fr_pt(ix0, 4.08)], C_RUBY_CORE, P_GLASS, emi=(125, 8, 10))
    poly_fill(D, [fr_pt(-0.56, 3.28), fr_pt(+0.56, 3.28), fr_pt(+0.56, 4.55), fr_pt(-0.56, 4.55)], C_SILVER, P_CHROME)

    # Twin Swept Fender Xenon Headlamps (`|X| in [1.98..2.70], Z in [1.95..2.45]`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 1.98, sx * 2.70])
        poly_fill(D, [fr_pt(x0, 1.95), fr_pt(x1, 1.95), fr_pt(x1, 2.42), fr_pt(x0, 2.42)], C_SILVER, P_CHROME)
        ix0, ix1 = sorted([sx * 2.08, sx * 2.60])
        poly_fill(D, [fr_pt(ix0, 2.04), fr_pt(ix1, 2.04), fr_pt(ix1, 2.34), fr_pt(ix0, 2.34)], C_XENON, P_LIGHT, emi=(240, 248, 255))

    alb.save(os.path.join(PLATE_DIR, "plate_front_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_front_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_front_emit.png"))
    return alb


def gen_rear_plates():
    W, H = 1024, 1024
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # Lower Carbon Venturi Rear Diffuser & Recessed Tail Fascia (`Z < 2.82`)
    poly_fill(D, [fr_pt(-4.5, 0.0), fr_pt(+4.5, 0.0), fr_pt(+4.5, 2.78), fr_pt(-4.5, 2.78)], C_CARBON, P_CARBON)
    # White outer rear fender haunches framing the dark tail fascia (`|X| > 2.55, Z > 1.85`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 2.58, sx * 4.50])
        poly_fill(D, [fr_pt(x0, 1.85), fr_pt(x1, 1.85), fr_pt(x1, 3.25), fr_pt(x0, 3.25)], C_WHITE, P_WHITE)

    # Twin Recessed Crimson Brake Taillights (`|X| in [1.18..2.46], Z in [2.14..2.66]`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 1.18, sx * 2.46])
        poly_fill(D, [fr_pt(x0, 2.12), fr_pt(x1, 2.12), fr_pt(x1, 2.68), fr_pt(x0, 2.68)], C_SILVER, P_CHROME)
        ix0, ix1 = sorted([sx * 1.26, sx * 2.38])
        poly_fill(D, [fr_pt(ix0, 2.20), fr_pt(ix1, 2.20), fr_pt(ix1, 2.60), fr_pt(ix0, 2.60)], C_TAIL_RED, P_LIGHT, emi=(235, 18, 20))

    # Twin Glowing Cyan Jet Exhaust Thrusters (`|X| in [0.55..1.45], Z in [1.38..2.00]`)
    for sx in (-1.0, +1.0):
        cx, cy = fr_pt(sx * 1.00, 1.70)
        r_out = int(0.36 / 9.0 * W)
        r_in = int(0.24 / 9.0 * W)
        D[0].ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=C_GUNMETAL, outline=C_SILVER, width=5)
        D[1].ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=P_GUNMETAL)
        D[0].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=C_CYAN)
        D[1].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=P_LIGHT)
        D[2].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=(42, 205, 255))

    # Rear Roof Patolamps visible above spoiler (`Z > 3.72`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.56, sx * 2.48])
        poly_fill(D, [fr_pt(x0, 3.76), fr_pt(x1, 3.76), fr_pt(x1, 4.55), fr_pt(x0, 4.55)], C_RUBY_DARK, P_GLASS, emi=(36, 1, 2))
        ax0, ax1 = sorted([sx * 1.98, sx * 2.48])
        poly_fill(D, [fr_pt(ax0, 3.76), fr_pt(ax1, 3.76), fr_pt(ax1, 4.28), fr_pt(ax0, 4.28)], C_AMBER, P_GLASS, emi=(185, 86, 6))
    poly_fill(D, [fr_pt(-0.56, 3.76), fr_pt(+0.56, 3.76), fr_pt(+0.56, 4.55), fr_pt(-0.56, 4.55)], C_SILVER, P_CHROME)

    # White Open-Bridge Rear Spoiler Edge (`Z in [3.15..3.76]`)
    poly_fill(D, [fr_pt(-2.45, 3.25), fr_pt(+2.45, 3.25), fr_pt(+2.45, 3.76), fr_pt(-2.45, 3.76)], C_WHITE, P_WHITE)

    alb.save(os.path.join(PLATE_DIR, "plate_rear_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_rear_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_rear_emit.png"))
    return alb


def main():
    gen_top_plates()
    gen_side_plates()
    gen_front_plates()
    gen_rear_plates()
    print(f"GENERATED 4x3 2K PatStriker Livery Projection Plates -> {PLATE_DIR}")


if __name__ == "__main__":
    main()
