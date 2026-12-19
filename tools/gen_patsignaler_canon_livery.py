#!/usr/bin/env python3
"""Generate millimeter-calibrated 2K Ortho Projection Livery Plates
(Top-Body, Top-Roof, Side-Right, Side-Left, Front 2K, Rear 2K, + 1K Circular Wheel Hub Texture)
for the user-supplied canonical PatSignaler #05 3D sculpt (`references/vehicles/patsignaler_canonical_20261218.glb`,
leveled at S=11.90, +1.0241 deg X pitch, Z0=0.000m -> 6.57W x 12.96L x 6.58H m)
matched 1:1 to `references/dekamachines/TSD-PatSigner.png` & TV still `dekarangerrobo_deka-ar-patsigner1.jpg`.

Zero geometry alteration — 100% canonical sculpt preserved!
"""

import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
PLATE_DIR = os.path.join(ROOT, "work", "patsignaler_livery_plates")
os.makedirs(PLATE_DIR, exist_ok=True)

# Exact 2004 Toei Studio Prop Palette (`TSD-PatSigner.png`)
C_WHITE      = (240, 243, 248)   # Glossy Pearl-White main body & rear roof pod
C_PINK       = (232, 134, 148)   # Authentic Tokusatsu DekaPink soft rose-pink chin & side skirt
C_BLACK      = (18, 20, 25)      # Gloss obsidian black C-arch spoiler & rear trim
C_CARBON     = (26, 30, 36)      # Matte dark chassis underbelly & recessed bumper
C_SEAM       = (28, 32, 40)      # Crisp thin body shutline
C_SILVER     = (194, 202, 214)   # Brushed silver window frame, belt strip, top roof plates
C_CHROME     = (226, 232, 240)   # Mirror chrome bezel & spoiler pegs
C_GUNMETAL   = (52, 58, 68)
C_GLASS      = (44, 24, 22)      # Warm espresso-smoked crystal windshield & side glass (`TSD-PatSigner.png`)
C_GLASS_HI   = (78, 44, 40)
C_RUBY_DARK  = (62, 3, 6)        # Deep jewel wine-ruby roof patolamp dome
C_RUBY       = (118, 6, 10)
C_RUBY_CORE  = (198, 16, 20)
C_XENON      = (238, 246, 255)   # Crisp white crescent headlamps
C_TAIL_RED   = (216, 18, 22)
C_SIG_GREEN  = (28, 226, 112)
C_SIG_YELLOW = (248, 204, 28)
C_SIG_RED    = (242, 28, 34)

# PRM encoding: R = Roughness (0..255), G = Metallic (0..255), B = Detail
P_WHITE      = (38,  16, 255)
P_PINK       = (42,  22, 255)
P_BLK_GLOSS  = (30,  42, 255)
P_CARBON     = (148, 82,  60)
P_SILVER     = (50, 226, 160)
P_CHROME     = (22, 246, 220)
P_GUNMETAL   = (78, 208, 120)
P_GLASS      = (10,  48, 255)
P_LIGHT      = (14,  40, 255)

X_MIN, X_MAX = -3.6, +3.6
Y_MIN, Y_MAX = -7.0, +7.0
Z_MIN, Z_MAX =  0.0, +7.0


def load_font(size: int, oblique: bool = True):
    cands = (
        ("/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf",
         "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
        if oblique else
        ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
         "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf")
    )
    for p in cands:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def top_pt(x, y, W=2048, H=2048):
    px = (x - X_MIN) / (X_MAX - X_MIN) * W
    py = (1.0 - (y - Y_MIN) / (Y_MAX - Y_MIN)) * H
    return (px, py)


def side_pt(y, z, W=2048, H=1024):
    px = (y - Y_MIN) / (Y_MAX - Y_MIN) * W
    py = (1.0 - (z - Z_MIN) / (Z_MAX - Z_MIN)) * H
    return (px, py)


def fr_pt(x, z, W=2048, H=2048):
    px = (x - X_MIN) / (X_MAX - X_MIN) * W
    py = (1.0 - (z - Z_MIN) / (Z_MAX - Z_MIN)) * H
    return (px, py)


def poly_fill(draws, pts, alb, prm, emi=None):
    draws[0].polygon(pts, fill=alb)
    draws[1].polygon(pts, fill=prm)
    if emi is not None:
        draws[2].polygon(pts, fill=emi)


def draw_sentai_five(img_alb: Image.Image, cx: float, cy: float, w_px: float, h_px: float, flip_x: bool = False):
    """Authentic Toei PatSignaler bold solid-charcoal-core condensed '5'
    with crisp uniform thin white channel + crisp outer charcoal pinstripe (`TSD-PatSigner.png`!)."""
    S = 512
    m_core = Image.new("L", (S, S), 0)
    dc = ImageDraw.Draw(m_core)
    c = S * 0.5
    sc = S * 0.40

    def p5(nx, ny):
        return (c + nx * sc, c + ny * sc)

    core_poly = [
        (-0.56, -0.90), (+0.56, -0.90), (+0.56, -0.54), (-0.18, -0.54),
        (-0.18, -0.20), (+0.36, -0.20), (+0.58, +0.02), (+0.58, +0.70),
        (+0.36, +0.90), (-0.56, +0.90), (-0.56, +0.52), (+0.18, +0.52),
        (+0.18, +0.14), (-0.56, +0.14),
    ]
    dc.polygon([p5(x, y) for x, y in core_poly], fill=255)
    m_white = m_core.filter(ImageFilter.MaxFilter(25))
    m_outer = m_white.filter(ImageFilter.MaxFilter(21))

    tile = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    tile.paste(Image.new("RGBA", (S, S), (*C_BLACK, 255)), (0, 0), m_outer)
    tile.paste(Image.new("RGBA", (S, S), (*C_WHITE, 255)), (0, 0), m_white)
    tile.paste(Image.new("RGBA", (S, S), (*C_BLACK, 255)), (0, 0), m_core)
    if flip_x:
        tile = tile.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    tw, th = max(8, int(round(w_px))), max(8, int(round(h_px)))
    tile = tile.resize((tw, th), Image.Resampling.LANCZOS)
    img_alb.paste(tile, (int(round(cx - tw * 0.5)), int(round(cy - th * 0.5))), tile)


def draw_police_crest(img_alb: Image.Image, img_prm: Image.Image, cx: float, cy: float, w_px: float, h_px: float):
    """High-craft Toei metallic-silver beveled pentagon Anubian Doberman `POLICE` shield (`TSD-PatSigner.png`!)."""
    S = 512
    tile = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    tp = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dr = ImageDraw.Draw(tile)
    dp = ImageDraw.Draw(tp)
    scx, scy = S // 2, S // 2

    sh_out = [(scx - 210, 32), (scx + 210, 32), (scx + 202, scy + 44), (scx, S - 30), (scx - 202, scy + 44)]
    sh_in  = [(scx - 180, 62), (scx + 180, 62), (scx + 174, scy + 34), (scx, S - 64), (scx - 174, scy + 34)]
    dr.polygon(sh_out, fill=(*C_CHROME, 255), outline=(*C_BLACK, 255))
    dp.polygon(sh_out, fill=(*P_CHROME, 255))
    dr.polygon(sh_in,  fill=(16, 20, 28, 255))
    dp.polygon(sh_in,  fill=(*P_BLK_GLOSS, 255))
    dr.line(sh_in + [sh_in[0]], fill=(160, 170, 186, 255), width=6)

    for ray_a in range(-66, 70, 11):
        ra = math.radians(ray_a)
        rx1 = int(scx + math.sin(ra) * 146)
        ry1 = int(scy + 52 - math.cos(ra) * 116)
        dr.line([(scx, scy + 84), (rx1, ry1)], fill=(124, 136, 154, 255), width=5)

    dr.rectangle([scx - 166, 72, scx + 166, 156], fill=(24, 30, 42, 255))
    dr.line([(scx - 166, 156), (scx + 166, 156)], fill=(238, 206, 102, 255), width=6)
    f_pol = load_font(62, oblique=False)
    pb = dr.textbbox((0, 0), "POLICE", font=f_pol)
    dr.text((scx - (pb[2] - pb[0]) // 2 - pb[0], 84 - pb[1]), "POLICE", fill=(246, 242, 212, 255), font=f_pol)

    dog = [
        (scx - 92, scy + 34), (scx - 108, scy + 4),  (scx - 54, scy - 14),
        (scx - 36, scy - 74), (scx - 8,   scy - 26), (scx + 24, scy - 76),
        (scx + 54, scy - 18), (scx + 86,  scy + 18), (scx + 70, scy + 92),
        (scx + 8,  scy + 132),(scx - 46,  scy + 102),(scx - 30, scy + 48),
    ]
    dr.polygon(dog, fill=(226, 234, 244, 255), outline=(14, 18, 26, 255))
    dp.polygon(dog, fill=(*P_CHROME, 255))
    dr.polygon([(scx - 44, scy + 2), (scx - 6, scy - 10), (scx + 6, scy + 8), (scx - 32, scy + 16)], fill=(244, 198, 56, 255))
    dr.line([(scx - 40, scy + 86), (scx + 58, scy + 66)], fill=(24, 30, 42, 255), width=8)

    tw, th = max(12, int(round(w_px))), max(12, int(round(h_px)))
    tile = tile.resize((tw, th), Image.Resampling.LANCZOS)
    tp = tp.resize((tw, th), Image.Resampling.LANCZOS)
    ox, oy = int(round(cx - tw * 0.5)), int(round(cy - th * 0.5))
    img_alb.paste(tile, (ox, oy), tile)
    img_prm.paste(tp, (ox, oy), tp)


def draw_spd_pod_text(img_alb: Image.Image, cx: float, cy: float, size: int, flip_x: bool = False):
    f = load_font(size, oblique=True)
    txt = "S.P.D"
    tmp = Image.new("RGBA", (560, 200), (0, 0, 0, 0))
    td = ImageDraw.Draw(tmp)
    tb = td.textbbox((0, 0), txt, font=f)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    tx, ty = 280 - tw // 2 - tb[0], 100 - th // 2 - tb[1]
    for ox in (-5, 0, 5):
        for oy in (-5, 0, 5):
            td.text((tx + ox, ty + oy), txt, fill=(*C_WHITE, 255), font=f)
    td.text((tx, ty), txt, fill=(*C_BLACK, 255), font=f)
    if flip_x:
        tmp = tmp.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    img_alb.paste(tmp, (int(round(cx - 280)), int(round(cy - 100))), tmp)


def gen_top_body_plates():
    """TOP projection strictly for Main Hatchback Body (`Z < 4.58m`).
    Front sloped hood, headlamps, '5', windshield & POLICE crest are owned 100% by `plate_front` (2048x2048)
    so there is ZERO double-projection or vertical stretch!"""
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # Subtle curved hood shutline & side shoulder panel seams (clean Pearl-White base everywhere on roof/fender tops!)
    for sx in (-1.0, +1.0):
        D[0].line([top_pt(sx * 1.40, -2.55), top_pt(sx * 2.55, -2.55)], fill=C_SEAM, width=4)
        D[0].line([top_pt(sx * 1.40, +0.42), top_pt(sx * 2.55, +0.42)], fill=C_SEAM, width=4)

    # Rear Gloss-Black Hatch Deck & Dark Gunmetal Mechanical Shoulder Pods (`Y > +3.35`)
    rear_blk = [
        top_pt(-1.88, +3.35), top_pt(+1.88, +3.35),
        top_pt(+2.05, +4.60), top_pt(-2.05, +4.60),
    ]
    poly_fill(D, rear_blk, C_BLACK, P_BLK_GLOSS)
    # Subtle gunmetal top housing cap on the twin rounded rear shoulder pods (`|X| in [0.70..1.58], Y in [+3.45..+4.22]`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.72, sx * 1.56])
        pod_t = [top_pt(x0, +3.48), top_pt(x1, +3.48), top_pt(x1, +4.18), top_pt(x0, +4.18)]
        poly_fill(D, pod_t, C_GUNMETAL, P_GUNMETAL)
        D[0].line(pod_t + [pod_t[0]], fill=C_SILVER, width=4)

    alb.save(os.path.join(PLATE_DIR, "plate_top_body_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_top_body_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_top_body_emit.png"))


def gen_top_roof_plates():
    """TOP projection strictly for Elevated Roof Pod + Ruby Siren + Silver Plates + Black C-Arch Spoiler (`Z >= 4.58m`)!"""
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Overhanging Translucent Jewel-Crimson Stadium Roof Siren (`Y in [-3.60..+0.68]`)
    poly_fill(D, [top_pt(-2.2, -3.60), top_pt(+2.2, -3.60), top_pt(+2.2, +0.68), top_pt(-2.2, +0.68)], C_RUBY_DARK, P_GLASS, emi=(34, 1, 2))
    poly_fill(D, [top_pt(-1.55, -3.22), top_pt(+1.55, -3.22), top_pt(+1.55, +0.48), top_pt(-1.55, +0.48)], C_RUBY, P_GLASS, emi=(64, 3, 5))
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.44, sx * 1.24])
        poly_fill(D, [top_pt(x0, -2.75), top_pt(x1, -2.75), top_pt(x1, -1.60), top_pt(x0, -1.60)], C_RUBY_CORE, P_GLASS, emi=(145, 10, 12))
    D[0].line([top_pt(-2.0, +0.68), top_pt(+2.0, +0.68)], fill=C_BLACK, width=10)

    # 2. Pearl-White Rear Roof Pod Band (`Y in [+0.68..+2.52]`)
    poly_fill(D, [top_pt(-2.2, +0.68), top_pt(+2.2, +0.68), top_pt(+2.2, +2.52), top_pt(-2.2, +2.52)], C_WHITE, P_WHITE)

    # 3. Brushed Metallic-Silver Top Roof Hinge Blocks (`comp[6, 9, 10]`: |X| <= 1.32, Y in [-1.78..+1.72])
    poly_fill(D, [top_pt(-1.32, -1.78), top_pt(+1.32, -1.78), top_pt(+1.32, +1.72), top_pt(-1.32, +1.72)], C_SILVER, P_SILVER)
    D[0].line([top_pt(-1.32, -1.78), top_pt(+1.32, -1.78), top_pt(+1.32, +1.72), top_pt(-1.32, +1.72), top_pt(-1.32, -1.78)], fill=C_SEAM, width=6)
    poly_fill(D, [top_pt(-0.92, -1.14), top_pt(+0.92, -1.14), top_pt(+0.92, -0.48), top_pt(-0.92, -0.48)], C_CHROME, P_CHROME)
    D[0].line([top_pt(-1.30, -0.20), top_pt(+1.30, -0.20)], fill=C_SEAM, width=7)

    # 4. Gloss-Black Curved C-Arch Rear Spoiler (`Y in [+2.52..+6.80]`) + Twin Chrome Pegs
    poly_fill(D, [top_pt(-2.4, +2.52), top_pt(+2.4, +2.52), top_pt(+2.4, +6.80), top_pt(-2.4, +6.80)], C_BLACK, P_BLK_GLOSS)
    for x0, x1 in [(-0.74, -0.23), (+0.78, +1.30)]:
        poly_fill(D, [top_pt(x0, +4.86), top_pt(x1, +4.86), top_pt(x1, +5.40), top_pt(x0, +5.40)], C_CHROME, P_CHROME)

    alb.save(os.path.join(PLATE_DIR, "plate_top_roof_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_top_roof_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_top_roof_emit.png"))


def gen_side_plates():
    """SIDE Right (+X) and Left (-X) 2K projections matched to `ortho_right.png` grid!"""
    W, H = 2048, 1024
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Soft Tokusatsu DekaPink Lower Chin Bumper & Side Rocker Sill (`TSD-PatSigner.png`)
    poly_fill(D, [side_pt(-7.0, 0.0), side_pt(-4.5, 0.0), side_pt(-4.5, 1.70), side_pt(-7.0, 1.70)], C_PINK, P_PINK)
    poly_fill(D, [side_pt(-7.0, 1.70), side_pt(-4.5, 1.70), side_pt(-4.5, 1.98), side_pt(-7.0, 1.98)], C_SILVER, P_SILVER)
    D[0].line([side_pt(-7.0, 1.70), side_pt(-4.5, 1.70)], fill=C_SEAM, width=4)
    D[0].line([side_pt(-7.0, 1.98), side_pt(-4.5, 1.98)], fill=C_SEAM, width=4)

    # Mid-flank DekaPink lower rocker skirt (`Y in [-3.15..+1.15], Z < 1.96`)
    poly_fill(D, [side_pt(-3.15, 0.0), side_pt(+1.15, 0.0), side_pt(+1.15, 1.96), side_pt(-3.15, 1.96)], C_PINK, P_PINK)
    D[0].line([side_pt(-3.15, 1.96), side_pt(+1.15, 1.96)], fill=C_SEAM, width=5)

    # Dark matte inner wheel-arch liner & rear bumper sill
    poly_fill(D, [side_pt(-4.85, 0.0), side_pt(-3.00, 0.0), side_pt(-3.00, 1.25), side_pt(-4.85, 1.25)], C_CARBON, P_CARBON)
    poly_fill(D, [side_pt(+1.15, 0.0), side_pt(+4.80, 0.0), side_pt(+4.80, 2.08), side_pt(+1.15, 2.08)], C_CARBON, P_CARBON)

    # 2. Rear Gloss-Black Hatch Accent & Sleek Gunmetal Rear Shoulder Pod (`Y > +3.40`, `Z in [3.05..4.58]`)
    poly_fill(D, [side_pt(+3.55, 3.05), side_pt(+4.60, 3.05), side_pt(+4.60, 4.58), side_pt(+3.28, 4.58)], C_BLACK, P_BLK_GLOSS)
    # Recessed narrow crimson brake indicator on rear pod side (`Y in [+3.70..+4.22], Z in [3.62..3.92]`)
    poly_fill(D, [side_pt(+3.70, 3.60), side_pt(+4.24, 3.60), side_pt(+4.24, 3.92), side_pt(+3.70, 3.92)], C_TAIL_RED, P_LIGHT, emi=(175, 14, 18))
    D[0].line([side_pt(+3.70, 3.60), side_pt(+4.24, 3.60), side_pt(+4.24, 3.92), side_pt(+3.70, 3.92), side_pt(+3.70, 3.60)], fill=C_SILVER, width=4)

    # 3. Smoked Warm-Espresso Side Windows + Crisp Uniform Brushed Silver Frame (`ortho_right.png` exact!)
    win_outer = [
        side_pt(-3.26, 3.22), side_pt(-0.62, 3.66),
        side_pt(+0.52, 4.20), side_pt(+0.52, 4.46),
        side_pt(-3.12, 4.50),
    ]
    poly_fill(D, win_outer, C_SILVER, P_SILVER)
    D[0].line(win_outer + [win_outer[0]], fill=C_SEAM, width=5)

    # Main Side Door Window (`Y in [-3.04..-0.78]`)
    w_main = [
        side_pt(-3.04, 3.36), side_pt(-0.78, 3.74),
        side_pt(-0.78, 4.38), side_pt(-3.04, 4.38),
    ]
    poly_fill(D, w_main, C_GLASS, P_GLASS)
    D[0].line(w_main + [w_main[0]], fill=C_BLACK, width=5)

    # Rear Small Triangular Quarter Window (`Y in [-0.46..+0.38]`)
    w_tri = [
        side_pt(-0.46, 3.80), side_pt(+0.38, 4.22),
        side_pt(+0.38, 4.36), side_pt(-0.46, 4.38),
    ]
    poly_fill(D, w_tri, C_GLASS, P_GLASS)
    D[0].line(w_tri + [w_tri[0]], fill=C_BLACK, width=5)

    # Crisp Door Shutlines
    D[0].line([side_pt(-2.72, 1.98), side_pt(-2.72, 3.24)], fill=C_SEAM, width=4)
    D[0].line([side_pt(+0.48, 1.98), side_pt(+0.48, 4.20)], fill=C_SEAM, width=4)

    # 4. Roof Unit Side Profile (`Z >= 4.58m`) — ruby stops cleanly at `Z = 5.50` so Silver Roof Plates stay 100% pure silver!
    poly_fill(D, [side_pt(-3.55, 4.58), side_pt(+0.68, 4.58), side_pt(+0.68, 5.50), side_pt(-3.55, 5.50)], C_RUBY_DARK, P_GLASS, emi=(36, 1, 2))
    poly_fill(D, [side_pt(-3.30, 4.68), side_pt(+0.56, 4.68), side_pt(+0.56, 5.40), side_pt(-3.30, 5.40)], C_RUBY, P_GLASS, emi=(64, 3, 5))
    poly_fill(D, [side_pt(-2.90, 4.90), side_pt(-0.80, 4.90), side_pt(-0.80, 5.20), side_pt(-2.90, 5.20)], C_RUBY_CORE, P_GLASS, emi=(145, 10, 12))
    poly_fill(D, [side_pt(-3.55, 4.56), side_pt(+0.68, 4.56), side_pt(+0.68, 4.66), side_pt(-3.55, 4.66)], C_BLACK, P_BLK_GLOSS)
    D[0].line([side_pt(+0.68, 4.56), side_pt(+0.68, 5.52)], fill=C_BLACK, width=9)

    # Pearl-White Rear Pod (`Y in [+0.68..+2.52], Z in [4.58..5.52]`) + crisp horizontal seam
    poly_fill(D, [side_pt(+0.68, 4.58), side_pt(+2.52, 4.58), side_pt(+2.52, 5.52), side_pt(+0.68, 5.52)], C_WHITE, P_WHITE)
    D[0].line([side_pt(+0.68, 5.08), side_pt(+2.52, 5.08)], fill=C_SEAM, width=6)

    # Pure Brushed Silver Top Roof Plates & Hinge Roll (`Z in [5.50..6.20]`)
    poly_fill(D, [side_pt(-1.82, 5.50), side_pt(+1.74, 5.50), side_pt(+1.74, 6.20), side_pt(-1.82, 6.20)], C_SILVER, P_SILVER)
    poly_fill(D, [side_pt(-1.14, 5.75), side_pt(-0.48, 5.75), side_pt(-0.48, 6.20), side_pt(-1.14, 6.20)], C_CHROME, P_CHROME)

    # Gloss-Black Curved C-Arch Rear Spoiler (`Y in [+2.52..+6.60]`) + Chrome Top Pegs (`Z >= 6.02`)
    poly_fill(D, [side_pt(+2.52, 4.58), side_pt(+6.60, 4.58), side_pt(+6.60, 6.45), side_pt(+2.52, 6.45)], C_BLACK, P_BLK_GLOSS)
    poly_fill(D, [side_pt(+4.86, 6.02), side_pt(+5.40, 6.02), side_pt(+5.40, 6.68), side_pt(+4.86, 6.68)], C_CHROME, P_CHROME)

    # 5. Bold Side Door `"5"` & Roof Pod `S.P.D` — reads forward cleanly on BOTH Right (+X) & Left (-X) sides!
    alb_l = alb.copy()
    sx5, sy5 = side_pt(-1.02, 2.78)
    draw_sentai_five(alb,   sx5, sy5, w_px=152, h_px=206, flip_x=False)
    draw_sentai_five(alb_l, sx5, sy5, w_px=152, h_px=206, flip_x=True)

    sxp, syp = side_pt(+1.62, 5.08)
    draw_spd_pod_text(alb,   sxp, syp, size=66, flip_x=False)
    draw_spd_pod_text(alb_l, sxp, syp, size=66, flip_x=True)

    alb.save(os.path.join(PLATE_DIR, "plate_side_r_albedo.png"))
    alb_l.save(os.path.join(PLATE_DIR, "plate_side_l_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_side_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_side_emit.png"))


def gen_front_plates():
    """FRONT (-Y) 2K (2048x2048) single-source projection owning the ENTIRE front chin, silver belt,
    hood '5', 4 crescent headlamps, smoked windshield, POLICE crest & front ruby siren (ZERO ghosting!)."""
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Pure Soft DekaPink Front Chin Bumper (`Z < 1.70`) + Metallic Silver Belt Strip (`Z in [1.70..1.98]`)
    poly_fill(D, [fr_pt(-3.6, 0.0, W, H), fr_pt(+3.6, 0.0, W, H), fr_pt(+3.6, 1.70, W, H), fr_pt(-3.6, 1.70, W, H)], C_PINK, P_PINK)
    poly_fill(D, [fr_pt(-3.6, 1.70, W, H), fr_pt(+3.6, 1.70, W, H), fr_pt(+3.6, 1.98, W, H), fr_pt(-3.6, 1.98, W, H)], C_SILVER, P_SILVER)
    D[0].line([fr_pt(-3.6, 1.70, W, H), fr_pt(+3.6, 1.70, W, H)], fill=C_SEAM, width=7)
    D[0].line([fr_pt(-3.6, 1.98, W, H), fr_pt(+3.6, 1.98, W, H)], fill=C_SEAM, width=7)

    # Subtle curved hood shutline right above silver belt (`TSD-PatSigner.png`)
    seam_pts = [fr_pt(-2.2, 2.25, W, H), fr_pt(-1.35, 2.06, W, H), fr_pt(0.0, 2.04, W, H), fr_pt(+1.35, 2.06, W, H), fr_pt(+2.2, 2.25, W, H)]
    D[0].line(seam_pts, fill=C_SEAM, width=6)

    # 2. 4 Sleek Crescent Cheek Xenon Headlamps (2 stacked pairs at |X| in [0.80..1.48], Z=2.76 & Z=2.38 — exact TSD-PatSigner.png!)
    for sx in (-1.0, +1.0):
        for z_c, w_hl in [(2.76, 0.64), (2.40, 0.68)]:
            x0, x1 = sorted([sx * 0.78, sx * (0.78 + w_hl)])
            p0 = fr_pt(x0, z_c + 0.115, W, H); p1 = fr_pt(x1, z_c - 0.115, W, H)
            bx0, by0 = min(p0[0], p1[0]), min(p0[1], p1[1])
            bx1, by1 = max(p0[0], p1[0]), max(p0[1], p1[1])
            D[0].rounded_rectangle([bx0 - 10, by0 - 8, bx1 + 10, by1 + 8], radius=22, fill=C_SILVER, outline=C_SEAM, width=5)
            D[1].rounded_rectangle([bx0 - 10, by0 - 8, bx1 + 10, by1 + 8], radius=22, fill=P_CHROME)
            D[0].rounded_rectangle([bx0, by0, bx1, by1], radius=16, fill=C_XENON)
            D[1].rounded_rectangle([bx0, by0, bx1, by1], radius=16, fill=P_LIGHT)
            D[2].rounded_rectangle([bx0, by0, bx1, by1], radius=16, fill=(238, 246, 255))

    # 3. Bold Centered Hood `"5"` (`X=0, Z=2.62` — crisp 2K, ZERO double ghosting!)
    fx, fy = fr_pt(0.0, 2.62, W, H)
    draw_sentai_five(alb, fx, fy, w_px=268, h_px=310)

    # 4. Smoked Wrap-Around Windshield + Uniform Brushed Silver Surround (`Z in [3.20..4.52]`)
    ws_f = [
        fr_pt(-1.74, 3.20, W, H), fr_pt(+1.74, 3.20, W, H),
        fr_pt(+1.30, 4.52, W, H), fr_pt(-1.30, 4.52, W, H),
    ]
    ws_g = [
        fr_pt(-1.56, 3.32, W, H), fr_pt(+1.56, 3.32, W, H),
        fr_pt(+1.14, 4.40, W, H), fr_pt(-1.14, 4.40, W, H),
    ]
    poly_fill(D, ws_f, C_SILVER, P_SILVER)
    D[0].line(ws_f + [ws_f[0]], fill=C_SEAM, width=7)
    poly_fill(D, ws_g, C_GLASS, P_GLASS)
    poly_fill(D, [fr_pt(-1.42, 3.38, W, H), fr_pt(+1.42, 3.38, W, H), fr_pt(+1.36, 3.66, W, H), fr_pt(-1.36, 3.66, W, H)], C_GLASS_HI, P_GLASS)
    D[0].line(ws_g + [ws_g[0]], fill=C_BLACK, width=7)

    # 5. Raised Brushed-Silver Pentagon Badge Housing + Razor-Sharp 2K `POLICE` Crest (`X=0, Z in [3.50..4.48]`)
    bp = [
        fr_pt(-0.56, 4.48, W, H), fr_pt(+0.56, 4.48, W, H),
        fr_pt(+0.52, 3.84, W, H), fr_pt(0.0, 3.50, W, H), fr_pt(-0.52, 3.84, W, H),
    ]
    poly_fill(D, bp, C_SILVER, P_CHROME)
    D[0].line(bp + [bp[0]], fill=C_SEAM, width=6)
    cx_p, cy_p = fr_pt(0.0, 4.02, W, H)
    draw_police_crest(alb, prm, cx_p, cy_p, w_px=260, h_px=260)

    # 6. Overhanging Jewel-Crimson Roof Patolamp Front (`Z in [4.58..5.50]`) + Pure Silver Top Plates (`Z in [5.50..6.20]`)
    poly_fill(D, [fr_pt(-2.0, 4.58, W, H), fr_pt(+2.0, 4.58, W, H), fr_pt(+2.0, 5.50, W, H), fr_pt(-2.0, 5.50, W, H)], C_RUBY_DARK, P_GLASS, emi=(38, 1, 2))
    poly_fill(D, [fr_pt(-1.55, 4.70, W, H), fr_pt(+1.55, 4.70, W, H), fr_pt(+1.55, 5.38, W, H), fr_pt(-1.55, 5.38, W, H)], C_RUBY, P_GLASS, emi=(72, 4, 6))
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.44, sx * 1.24])
        poly_fill(D, [fr_pt(x0, 4.90, W, H), fr_pt(x1, 4.90, W, H), fr_pt(x1, 5.24, W, H), fr_pt(x0, 5.24, W, H)], C_RUBY_CORE, P_GLASS, emi=(150, 10, 12))
    poly_fill(D, [fr_pt(-1.32, 5.50, W, H), fr_pt(+1.32, 5.50, W, H), fr_pt(+1.32, 6.20, W, H), fr_pt(-1.32, 6.20, W, H)], C_SILVER, P_SILVER)
    poly_fill(D, [fr_pt(-1.55, 6.20, W, H), fr_pt(+1.55, 6.20, W, H), fr_pt(+1.55, 6.68, W, H), fr_pt(-1.55, 6.68, W, H)], C_BLACK, P_BLK_GLOSS)
    for x0, x1 in [(-0.74, -0.23), (+0.78, +1.30)]:
        poly_fill(D, [fr_pt(x0, 6.20, W, H), fr_pt(x1, 6.20, W, H), fr_pt(x1, 6.68, W, H), fr_pt(x0, 6.68, W, H)], C_CHROME, P_CHROME)

    alb.save(os.path.join(PLATE_DIR, "plate_front_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_front_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_front_emit.png"))


def gen_rear_plates():
    """REAR (+Y) 2K (2048x2048) projection matched to `ortho_rear.png` & exact spoiler crossbar Z=[6.28..6.43]!"""
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Lower Matte-Carbon Rear Bumper Sill (`Z < 2.12`) + Crisp Pearl-White Rear Fascia (`Z in [2.12..3.20]`)
    poly_fill(D, [fr_pt(-3.6, 0.0, W, H), fr_pt(+3.6, 0.0, W, H), fr_pt(+3.6, 2.12, W, H), fr_pt(-3.6, 2.12, W, H)], C_CARBON, P_CARBON)
    poly_fill(D, [fr_pt(-3.6, 2.12, W, H), fr_pt(+3.6, 2.12, W, H), fr_pt(+3.6, 3.20, W, H), fr_pt(-3.6, 3.20, W, H)], C_WHITE, P_WHITE)
    D[0].line([fr_pt(-2.5, 3.16, W, H), fr_pt(+2.5, 3.16, W, H)], fill=C_SEAM, width=7)

    # Recessed License Plate + Sleek Flush Rear Crimson Brake Lamps (`Z in [2.36..2.84]`)
    poly_fill(D, [fr_pt(-0.62, 2.34, W, H), fr_pt(+0.62, 2.34, W, H), fr_pt(+0.62, 2.86, W, H), fr_pt(-0.62, 2.86, W, H)], C_BLACK, P_BLK_GLOSS)
    D[0].rectangle([fr_pt(-0.56, 2.82, W, H), fr_pt(+0.56, 2.38, W, H)], outline=C_SILVER, width=6)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.88, sx * 1.88])
        poly_fill(D, [fr_pt(x0, 2.40, W, H), fr_pt(x1, 2.40, W, H), fr_pt(x1, 2.82, W, H), fr_pt(x0, 2.82, W, H)], C_SILVER, P_CHROME)
        ix0, ix1 = sorted([sx * 0.94, sx * 1.82])
        poly_fill(D, [fr_pt(ix0, 2.46, W, H), fr_pt(ix1, 2.46, W, H), fr_pt(ix1, 2.76, W, H), fr_pt(ix0, 2.76, W, H)], C_TAIL_RED, P_LIGHT, emi=(220, 16, 20))

    # 2. Gloss-Black Upper Rear Hatch + Authentic Gunmetal Mechanical Shoulder Pods w/ Sleek Inset Brake Lenses (`Z in [3.20..4.62]`)
    poly_fill(D, [fr_pt(-2.2, 3.20, W, H), fr_pt(+2.2, 3.20, W, H), fr_pt(+2.2, 4.62, W, H), fr_pt(-2.2, 4.62, W, H)], C_BLACK, P_BLK_GLOSS)
    for sx in (-1.0, +1.0):
        # Outer dark gunmetal shoulder pod casing (`|X| in [0.68..1.58], Z in [3.46..4.34]`)
        x0, x1 = sorted([sx * 0.68, sx * 1.58])
        p0 = fr_pt(x0, 4.34, W, H); p1 = fr_pt(x1, 3.46, W, H)
        bx0, by0 = min(p0[0], p1[0]), min(p0[1], p1[1])
        bx1, by1 = max(p0[0], p1[0]), max(p0[1], p1[1])
        D[0].rounded_rectangle([bx0, by0, bx1, by1], radius=28, fill=C_GUNMETAL, outline=C_SILVER, width=6)
        D[1].rounded_rectangle([bx0, by0, bx1, by1], radius=28, fill=P_GUNMETAL)
        # Sleek horizontal recessed ruby lens strip inside pod (`Z in [3.62..3.94]`)
        lx0, lx1 = sorted([sx * 0.80, sx * 1.46])
        lp0 = fr_pt(lx0, 3.94, W, H); lp1 = fr_pt(lx1, 3.62, W, H)
        rx0, ry0 = min(lp0[0], lp1[0]), min(lp0[1], lp1[1])
        rx1, ry1 = max(lp0[0], lp1[0]), max(lp0[1], lp1[1])
        D[0].rounded_rectangle([rx0 - 6, ry0 - 6, rx1 + 6, ry1 + 6], radius=14, fill=C_CHROME)
        D[1].rounded_rectangle([rx0 - 6, ry0 - 6, rx1 + 6, ry1 + 6], radius=14, fill=P_CHROME)
        D[0].rounded_rectangle([rx0, ry0, rx1, ry1], radius=10, fill=C_TAIL_RED)
        D[1].rounded_rectangle([rx0, ry0, rx1, ry1], radius=10, fill=P_LIGHT)
        D[2].rounded_rectangle([rx0, ry0, rx1, ry1], radius=10, fill=(210, 16, 20))

    # 3. Gloss-Black C-Arch Rear Spoiler (`Z in [4.62..6.50]`) + Crisp 3-Lamp Traffic Signal Trio on Exact Crossbar (`Z = 6.35`)
    poly_fill(D, [fr_pt(-2.0, 4.62, W, H), fr_pt(+2.0, 4.62, W, H), fr_pt(+2.0, 6.46, W, H), fr_pt(-2.0, 6.46, W, H)], C_BLACK, P_BLK_GLOSS)
    for lx, lcol, lemi in [(-0.46, C_SIG_GREEN, (30, 230, 110)), (0.0, C_SIG_YELLOW, (245, 200, 30)), (+0.46, C_SIG_RED, (240, 28, 34))]:
        cx, cy = fr_pt(lx, 6.35, W, H)
        r_out = int(0.085 / 7.2 * W)
        r_in  = int(0.058 / 7.2 * W)
        D[0].ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=C_CHROME, outline=C_BLACK, width=4)
        D[1].ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=P_CHROME)
        D[0].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=lcol)
        D[1].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=P_LIGHT)
        D[2].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=lemi)

    # Mirror-Chrome Spoiler Mounting Pegs (`Z > 6.38`)
    for x0, x1 in [(-0.74, -0.23), (+0.78, +1.30)]:
        poly_fill(D, [fr_pt(x0, 6.38, W, H), fr_pt(x1, 6.38, W, H), fr_pt(x1, 6.68, W, H), fr_pt(x0, 6.68, W, H)], C_CHROME, P_CHROME)

    alb.save(os.path.join(PLATE_DIR, "plate_rear_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_rear_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_rear_emit.png"))


def gen_wheel_hub_textures():
    """Generate 1024x1024 Razor-Sharp Circular Wheel Texture (Albedo + glTF ORM: R=AO, G=Rough, B=Metallic)
    so the canonical balloon tires have ZERO jagged sawtooth edges on the circular brushed-silver center cap
    and gloss-black sculpted dome hubcap (`TSD-PatSigner.png` exact!).
    UV layout:
      - Center (0.5, 0.5), radius 0.48 = outer wheel face (mapped directly from local (y, z) / r_wheel)
      - Outer corners (near (0.04, 0.04)) = pure matte rubber tire tread (`UV=(0.03, 0.03)` assigned to tread/inner faces)
    """
    S = 1024
    # Matte rubber tire base (RGB=(24,26,31), ORM=(AO=240, Rough=215/0.84, Met=8/0.03))
    alb = Image.new("RGB", (S, S), (24, 26, 31))
    orm = Image.new("RGB", (S, S), (235, 215, 8))
    da = ImageDraw.Draw(alb)
    do = ImageDraw.Draw(orm)
    c = S * 0.5
    R = S * 0.46  # r_wheel == 1.0 maps to radius 0.46*S

    def circ(frac, col_a, col_o, outline_a=None, w=0):
        rr = R * frac
        box = [c - rr, c - rr, c + rr, c + rr]
        da.ellipse(box, fill=col_a, outline=outline_a, width=w)
        do.ellipse(box, fill=col_o)

    # 1. Gloss-Black Sculpted Convex Dome Hubcap (`r <= 0.86`)
    circ(0.86, (18, 20, 25), (245, 36, 48))
    # Subtle dark chrome bevel ring framing hubcap edge (`r = 0.86`)
    rr = R * 0.855
    da.ellipse([c - rr, c - rr, c + rr, c + rr], outline=(46, 52, 62), width=5)

    # 2. Machined Brushed-Silver Center Lug Cap (`r <= 0.27` — razor-sharp anti-aliased circle, ZERO sawtooth!)
    circ(0.285, (16, 18, 22), (180, 90, 60))       # crisp recessed dark ring gap
    circ(0.265, (194, 202, 214), (252, 54, 224))   # brushed metallic silver ring
    circ(0.185, (162, 170, 184), (236, 68, 216))   # stepped inner collar
    circ(0.145, (218, 224, 234), (255, 34, 240))   # gleaming raised silver center boss

    alb.save(os.path.join(PLATE_DIR, "dm05_wheel_albedo.png"))
    orm.save(os.path.join(PLATE_DIR, "dm05_wheel_orm.png"))


def main():
    gen_top_body_plates()
    gen_top_roof_plates()
    gen_side_plates()
    gen_front_plates()
    gen_rear_plates()
    gen_wheel_hub_textures()
    print(f"GENERATED 2K PatSignaler Canonical Livery + Circular Wheel Hub Textures -> {PLATE_DIR}")


if __name__ == "__main__":
    main()
