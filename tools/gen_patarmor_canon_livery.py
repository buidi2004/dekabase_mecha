#!/usr/bin/env python3
"""Generate millimeter-calibrated 2K Ortho Projection Livery Plates
(Top-Body, Top-Turret, Side-Right, Side-Left, Front 2K, Rear 2K, + 1K Wheel Tire/Rim Texture)
for the user-supplied canonical PatArmor #04 3D sculpt (`references/vehicles/patarmor_canonical_20261218.glb`,
leveled at S=11.65, +90° Z yaw nose=-Y, +0.6528° X pitch, Z0=0.000m -> 7.57W x 13.17L x 6.56H m)
matched 1:1 to `references/dekamachines/TSD-PatArmor.png` & TV still `dekarangerrobo_deka-ar-patarmor1.jpg`.

Zero visible geometry alteration — 100% canonical sculpt preserved with rich grounded dark-armored Toei tones!
"""

import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
PLATE_DIR = os.path.join(ROOT, "work", "patarmor_livery_plates")
os.makedirs(PLATE_DIR, exist_ok=True)

# Rich, Grounded 2004 Toei Studio Prop Palette (`TSD-PatArmor.png`, deep grounded armored tones!)
C_YELLOW     = (214, 146, 8)     # Rich grounded Tokusatsu Deka-Yellow / Deep Golden-Marigold armor
C_YELLOW_SH  = (168, 110, 6)     # Deep shadow-gold armor recess
C_WHITE      = (212, 217, 224)   # Grounded tactical Pearl-White upper cab & floodlight drums
C_WHITE_SH   = (176, 183, 194)
C_BLACK      = (14, 16, 21)      # Deep obsidian black front V-grille, C-jaw pockets & rear armor
C_CARBON     = (22, 25, 32)      # Matte dark armored chassis & undercarriage
C_SEAM       = (16, 19, 25)      # Crisp recessed armor panel seam
C_SILVER     = (156, 165, 180)   # Brushed dark tactical steel/silver brow band & trim
C_CHROME     = (204, 212, 224)   # Machined chrome lamp bezels & pivot rings
C_GUNMETAL   = (40, 46, 56)      # Dark tactical gunmetal rear drum caps & recesses
C_GLASS      = (10, 12, 17)      # Deep dark obsidian-smoked tactical SWAT slit windshield
C_GLASS_HI   = (24, 28, 36)
C_RUBY_DARK  = (52, 2, 5)        # Deep jewel wine-ruby pyramid roof beacons
C_RUBY       = (108, 5, 9)
C_RUBY_CORE  = (188, 16, 20)
C_HALOGEN    = (246, 224, 168)   # Warm tungsten/halogen floodlight & headlamp glow
C_FLOOD_GLOW = (232, 178, 76)    # Iconic warm golden 6-louver floodlight glow (`dekarangerrobo_deka-ar-patarmor1.jpg`!)
C_TAIL_RED   = (205, 14, 18)

# PRM encoding: R = Roughness (0..255), G = Metallic (0..255), B = Detail
P_YELLOW     = (44,  34, 255)    # Satin-gloss metallic golden armor (rough=0.17, met=0.13)
P_WHITE      = (46,  18, 255)    # Satin-gloss tactical pearl-white
P_BLK_GLOSS  = (34,  48, 255)    # Deep armored black grille & bezel
P_CARBON     = (152, 88,  60)    # Matte dark armored carbon
P_SILVER     = (54, 224, 160)    # Brushed metallic silver brow & trim
P_CHROME     = (24, 246, 220)    # Mirror chrome bezels
P_GUNMETAL   = (86, 208, 120)    # Dark metallic gunmetal
P_GLASS      = (12,  52, 255)    # Smoked mirror-gloss glass & ruby beacons
P_LIGHT      = (16,  42, 255)

# Exact projection plate bounds (must match `build_dm04_patarmor_pro.py`!)
X_MIN, X_MAX = -4.2, +4.2
Y_MIN, Y_MAX = -7.2, +7.2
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


def draw_sentai_four(img_alb: Image.Image, cx: float, cy: float, w_px: float, h_px: float, flip_x: bool = False):
    """Authentic Toei PatArmor bold solid-charcoal-core angular '4' with crisp uniform white channel
    and outer dark pinstripe (`TSD-PatArmor.png` 1:1!)."""
    S = 512
    m_core = Image.new("L", (S, S), 0)
    dc = ImageDraw.Draw(m_core)
    c = S * 0.5
    sc = S * 0.40

    def p4(nx, ny):
        return (c + nx * sc, c + ny * sc)

    # Bold Tokusatsu angular '4' outer silhouette minus inner triangle cutout
    outer_4 = [
        (-0.08, -0.90), (+0.54, -0.90), (+0.54, +0.16), (+0.78, +0.16),
        (+0.78, +0.50), (+0.54, +0.50), (+0.54, +0.90), (+0.10, +0.90),
        (+0.10, +0.50), (-0.74, +0.50), (-0.74, +0.16),
    ]
    dc.polygon([p4(x, y) for x, y in outer_4], fill=255)
    # Cut out the crisp interior triangle hole of the '4'
    hole_4 = [(+0.10, -0.34), (+0.10, +0.16), (-0.28, +0.16)]
    dc.polygon([p4(x, y) for x, y in hole_4], fill=0)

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


def draw_spd_sponson_badge(img_alb: Image.Image, cx: float, cy: float, w_px: float, h_px: float, flip_x: bool = False):
    """Crisp framed black `S.P.D` badge on yellow front armored sponson (`TSD-PatArmor.png` exact!)."""
    W0, H0 = 600, 220
    tile = Image.new("RGBA", (W0, H0), (*C_YELLOW, 255))
    td = ImageDraw.Draw(tile)
    td.rectangle([8, 8, W0 - 8, H0 - 8], outline=(*C_BLACK, 255), width=18)
    f = load_font(150, oblique=True)
    txt = "S.P.D"
    tb = td.textbbox((0, 0), txt, font=f)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    tx, ty = (W0 - tw) // 2 - tb[0], (H0 - th) // 2 - tb[1] - 4
    # Subtle bold stroke so S.P.D pops cleanly from medium/long camera distances!
    for ox, oy in ((0, 0), (2, 0), (-2, 0), (0, 2)):
        td.text((tx + ox, ty + oy), txt, fill=(*C_BLACK, 255), font=f)
    if flip_x:
        tile = tile.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    bw, bh = max(12, int(round(w_px))), max(12, int(round(h_px)))
    tile = tile.resize((bw, bh), Image.Resampling.LANCZOS)
    img_alb.paste(tile, (int(round(cx - bw * 0.5)), int(round(cy - bh * 0.5))), tile)


def draw_police_roof_emblem(img_alb: Image.Image, img_prm: Image.Image, cx: float, cy: float, rad: float):
    """Compact metallic-silver & black S.P.D. POLICE crest on the white cab roof between twin ruby beacons!"""
    S = 256
    tile = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    tp = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dr = ImageDraw.Draw(tile)
    dp = ImageDraw.Draw(tp)
    c = S // 2
    sh_o = [(c - 96, 20), (c + 96, 20), (c + 92, c + 22), (c, S - 18), (c - 92, c + 22)]
    sh_i = [(c - 78, 36), (c + 78, 36), (c + 74, c + 16), (c, S - 36), (c - 74, c + 16)]
    dr.polygon(sh_o, fill=(*C_CHROME, 255), outline=(*C_BLACK, 255))
    dp.polygon(sh_o, fill=(*P_CHROME, 255))
    dr.polygon(sh_i, fill=(*C_BLACK, 255))
    dp.polygon(sh_i, fill=(*P_BLK_GLOSS, 255))
    dog = [(c - 44, c + 16), (c - 52, c), (c - 22, c - 10), (c - 14, c - 36), (c, c - 12), (c + 14, c - 36), (c + 26, c - 10), (c + 44, c + 10), (c + 30, c + 44), (c, c + 64), (c - 24, c + 48)]
    dr.polygon(dog, fill=(*C_CHROME, 255))
    sz = max(12, int(round(rad * 2.0)))
    tile = tile.resize((sz, sz), Image.Resampling.LANCZOS)
    tp = tp.resize((sz, sz), Image.Resampling.LANCZOS)
    img_alb.paste(tile, (int(round(cx - sz * 0.5)), int(round(cy - sz * 0.5))), tile)
    img_prm.paste(tp, (int(round(cx - sz * 0.5)), int(round(cy - sz * 0.5))), tp)


def gen_top_body_plates():
    """TOP projection for Main Armored Body (`Z < 3.45m` for lower sponsons + `Y < +2.10` for cab/hood)!"""
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_YELLOW)
    prm = Image.new("RGB", (W, H), P_YELLOW)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Pearl-White Arrowhead V-Hood & Central SWAT Cab Spine (`ortho_top`: tight hood crease so ZERO white bleeds onto yellow front sponson tops!)
    white_hull = [
        top_pt( 0.00, -6.58),
        top_pt(+1.38, -5.18), top_pt(+1.72, -3.65), top_pt(+1.92, -1.85),
        top_pt(+2.05, +2.30), top_pt(-2.05, +2.30),
        top_pt(-1.92, -1.85), top_pt(-1.72, -3.65), top_pt(-1.38, -5.18),
    ]
    poly_fill(D, white_hull, C_WHITE, P_WHITE)
    D[0].line(white_hull + [white_hull[0]], fill=C_SEAM, width=8)

    # Rear White Upper Shoulder Deck behind cab (`Y in [+2.20..+6.45], |X| <= 3.15`)
    rear_white_deck = [
        top_pt(-3.12, +2.20), top_pt(+3.12, +2.20),
        top_pt(+3.12, +5.95), top_pt(-3.12, +5.95),
    ]
    poly_fill(D, rear_white_deck, C_WHITE, P_WHITE)
    D[0].line(rear_white_deck + [rear_white_deck[0]], fill=C_SEAM, width=6)

    # Dark gunmetal rear recessed trough between twin floodlight cradles (`|X| < 1.05, Y in [+2.30..+5.90]`)
    poly_fill(D, [top_pt(-1.02, +2.30), top_pt(+1.02, +2.30), top_pt(+1.02, +5.95), top_pt(-1.02, +5.95)], C_GUNMETAL, P_GUNMETAL)

    # 2. Bold Hood `"4"` Numeral on the white arrowhead V-hood (`X=0, Y=-5.15` — crisp single-source TOP projection!)
    fx, fy = top_pt(0.0, -5.05)
    draw_sentai_four(alb, fx, fy, w_px=390, h_px=270)

    # Twin brushed metallic-silver hood intake louvers flanking the V-hood (`TSD-PatArmor.png`!)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.85, sx * 1.50])
        poly_fill(D, [top_pt(x0, -4.55), top_pt(x1, -4.75), top_pt(x1, -4.52), top_pt(x0, -4.32)], C_SILVER, P_SILVER)
        D[0].line([top_pt(x0, -4.55), top_pt(x1, -4.75)], fill=C_SEAM, width=5)

    # 3. Brushed Silver Forehead Band + Dark Smoked Windshield Top Strip (`Y in [-3.95..-2.05]`, backup for sloped top)
    poly_fill(D, [top_pt(-1.85, -3.95), top_pt(+1.85, -3.95), top_pt(+1.65, -2.15), top_pt(-1.65, -2.15)], C_WHITE, P_WHITE)
    # Compact S.P.D. POLICE roof emblem between the twin roof beacons (`X=0, Y=-1.08`)
    px, py = top_pt(0.0, -1.08)
    draw_police_roof_emblem(alb, prm, px, py, rad=76)

    # 4. Crisp armored panel lines & chamfer creases on the 4 Golden Deka-Yellow Sponsons!
    for sx in (-1.0, +1.0):
        # Front yellow sponson top armor blister pad (`TSD-PatArmor.png`!)
        x0, x1 = sorted([sx * 2.35, sx * 2.95])
        poly_fill(D, [top_pt(x0, -3.85), top_pt(x1, -3.85), top_pt(x1, -2.65), top_pt(x0, -2.65)], C_YELLOW_SH, P_YELLOW)
        D[0].line([top_pt(x0, -3.85), top_pt(x1, -3.85), top_pt(x1, -2.65), top_pt(x0, -2.65), top_pt(x0, -3.85)], fill=C_SEAM, width=5)
        # Rear sponson armor facet crease
        D[0].line([top_pt(sx * 2.40, +2.05), top_pt(sx * 3.78, +2.60)], fill=C_SEAM, width=6)
        D[0].line([top_pt(sx * 3.15, +2.30), top_pt(sx * 3.15, +5.95)], fill=C_SEAM, width=5)

    alb.save(os.path.join(PLATE_DIR, "plate_top_body_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_top_body_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_top_body_emit.png"))


def gen_top_turret_plates():
    """TOP projection strictly for Rear Floodlight Drums, Center Spine & Twin Ruby Beacons (`Z >= 3.55m` & `Y > -2.0`)!"""
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Twin Chunky Translucent Jewel-Ruby Roof Beacons (`comp[11, 12]`: |X| in [0.38..1.16], Y in [-1.88..-0.30])
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.36, sx * 1.18])
        poly_fill(D, [top_pt(x0, -1.90), top_pt(x1, -1.90), top_pt(x1, -0.28), top_pt(x0, -0.28)], C_RUBY_DARK, P_GLASS, emi=(38, 1, 2))
        ix0, ix1 = sorted([sx * 0.48, sx * 1.06])
        poly_fill(D, [top_pt(ix0, -1.72), top_pt(ix1, -1.72), top_pt(ix1, -0.46), top_pt(ix0, -0.46)], C_RUBY, P_GLASS, emi=(82, 5, 6))
        cx0, cx1 = sorted([sx * 0.62, sx * 0.92])
        poly_fill(D, [top_pt(cx0, -1.45), top_pt(cx1, -1.45), top_pt(cx1, -0.72), top_pt(cx0, -0.72)], C_RUBY_CORE, P_GLASS, emi=(165, 14, 16))

    # Compact POLICE crest on white roof between beacons (`X=0, Y=-1.08`)
    px, py = top_pt(0.0, -1.08)
    draw_police_roof_emblem(alb, prm, px, py, rad=76)

    # 2. Twin Rear Floodlight Cylindrical Drums (`|X| in [0.85..2.76], Y in [+2.45..+5.85]`): Pearl-White barrels + dark gunmetal rear rims!
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.88, sx * 2.76])
        poly_fill(D, [top_pt(x0, +2.45), top_pt(x1, +2.45), top_pt(x1, +5.45), top_pt(x0, +5.45)], C_WHITE, P_WHITE)
        poly_fill(D, [top_pt(x0, +5.45), top_pt(x1, +5.45), top_pt(x1, +5.95), top_pt(x0, +5.95)], C_GUNMETAL, P_GUNMETAL)
        D[0].line([top_pt(x0, +3.75), top_pt(x1, +3.75)], fill=C_SEAM, width=6)
        D[0].line([top_pt(x0, +5.45), top_pt(x1, +5.45)], fill=C_SEAM, width=7)
        # Top floodlight bracket lugs (`comp[9, 10]`): Brushed Metallic Silver
        lx0, lx1 = sorted([sx * 1.20, sx * 1.74])
        poly_fill(D, [top_pt(lx0, +3.76), top_pt(lx1, +3.76), top_pt(lx1, +4.86), top_pt(lx0, +4.86)], C_SILVER, P_SILVER)
        # Outer side pivot caps (`comp[5, 6]`: |X| > 2.72): Dark Gunmetal + Silver Trim Ring
        px0, px1 = sorted([sx * 2.72, sx * 3.28])
        poly_fill(D, [top_pt(px0, +3.80), top_pt(px1, +3.80), top_pt(px1, +4.76), top_pt(px0, +4.76)], C_SILVER, P_SILVER)

    # 3. Center Mechanical Spine & Top Rail (`comp[2]`: |X| <= 0.82, Y in [-0.95..+5.92])
    poly_fill(D, [top_pt(-0.82, -0.95), top_pt(+0.82, -0.95), top_pt(+0.82, +3.70), top_pt(-0.82, +3.70)], C_SILVER, P_SILVER)
    poly_fill(D, [top_pt(-0.56, -0.85), top_pt(+0.56, -0.85), top_pt(+0.56, +3.65), top_pt(-0.56, +3.65)], C_GUNMETAL, P_GUNMETAL)
    # Rear elevated bridge block (`comp[2]`, Y in [+3.70..+5.92]) — Pearl-White housing with dark top gunmetal rail
    poly_fill(D, [top_pt(-0.82, +3.70), top_pt(+0.82, +3.70), top_pt(+0.82, +5.92), top_pt(-0.82, +5.92)], C_WHITE, P_WHITE)
    poly_fill(D, [top_pt(-0.52, +4.20), top_pt(+0.52, +4.20), top_pt(+0.52, +5.86), top_pt(-0.52, +5.86)], C_GUNMETAL, P_GUNMETAL)
    D[0].line([top_pt(-0.82, +3.70), top_pt(+0.82, +3.70)], fill=C_SEAM, width=7)

    alb.save(os.path.join(PLATE_DIR, "plate_top_turret_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_top_turret_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_top_turret_emit.png"))


def gen_side_plates():
    """SIDE Right (+X) and Left (-X) 2K projections matched millimeter-exact to `ortho_right.png`!"""
    W, H = 2048, 1024
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Rich Golden Deka-Yellow Armored Lower Hull & Front/Rear Sponsons (`ortho_right.png` exact creases!)
    # - Front prow & front sponson top reaches Z=2.70 along Y in [-4.45..+1.05] (ZERO white bleed onto yellow shoulder!)
    # - Rear massive armored wheel sponson: Y in [+1.35..+6.55], Z < 3.05 (matches horizontal crease at Z=3.05!)
    yellow_body = [
        side_pt(-7.00, 0.00), side_pt(+7.00, 0.00),
        side_pt(+7.00, 3.05), side_pt(+1.42, 3.05),
        side_pt(+1.05, 2.70), side_pt(-4.45, 2.68),
        side_pt(-6.60, 2.26), side_pt(-7.00, 2.18),
    ]
    poly_fill(D, yellow_body, C_YELLOW, P_YELLOW)
    # Crisp dark armor seam separating Pearl-White upper cab from Golden Deka-Yellow lower armor!
    D[0].line([side_pt(-6.60, 2.26), side_pt(-4.45, 2.68), side_pt(+1.05, 2.70), side_pt(+1.42, 3.05), side_pt(+6.65, 3.05)], fill=C_SEAM, width=8)

    # Dark obsidian-black rear corner bumper plate (`Y > +6.12`, `Z < 3.05`) — keeps yellow rear cheek clean!
    poly_fill(D, [side_pt(+6.12, 0.00), side_pt(+7.00, 0.00), side_pt(+7.00, 3.05), side_pt(+6.12, 3.05)], C_BLACK, P_BLK_GLOSS)
    D[0].line([side_pt(+6.12, 0.70), side_pt(+6.12, 3.05)], fill=C_SEAM, width=6)

    # Vertical armored facet seams on front & rear yellow sponsons (`TSD-PatArmor.png`!)
    D[0].line([side_pt(-4.68, 0.85), side_pt(-4.68, 2.62)], fill=C_SEAM, width=5)
    D[0].line([side_pt(-0.85, 0.85), side_pt(-0.85, 2.70)], fill=C_SEAM, width=5)
    D[0].line([side_pt(+1.42, 0.85), side_pt(+1.42, 3.05)], fill=C_SEAM, width=6)
    D[0].line([side_pt(+2.35, 0.85), side_pt(+2.35, 4.35)], fill=C_SEAM, width=5)
    D[0].line([side_pt(+5.35, 0.85), side_pt(+5.35, 4.35)], fill=C_SEAM, width=5)

    # 2. Brushed Metallic-Silver Wrap-Around SWAT Brow Band & Corner Micro-Vent Gills (`Z in [4.40..4.88], Y in [-3.40..-0.60]`)
    brow_s = [
        side_pt(-3.35, 4.40), side_pt(-0.62, 4.40),
        side_pt(-0.62, 4.88), side_pt(-2.90, 4.88),
    ]
    poly_fill(D, brow_s, C_SILVER, P_SILVER)
    D[0].line(brow_s + [brow_s[0]], fill=C_SEAM, width=5)
    # 3 crisp rear micro-vent gills on silver brow corner (`TSD-PatArmor.png`!)
    for gi in range(3):
        gy = -1.18 + gi * 0.16
        D[0].line([side_pt(gy, 4.48), side_pt(gy, 4.80)], fill=C_SEAM, width=5)

    # Side Smoked SWAT Corner Window (`Y in [-3.80..-1.75], Z in [3.68..4.34]`) framed in metallic silver!
    win_f = [
        side_pt(-3.75, 3.62), side_pt(-1.68, 3.68),
        side_pt(-1.68, 4.34), side_pt(-3.22, 4.34),
    ]
    win_g = [
        side_pt(-3.55, 3.74), side_pt(-1.82, 3.78),
        side_pt(-1.82, 4.24), side_pt(-3.16, 4.24),
    ]
    poly_fill(D, win_f, C_SILVER, P_SILVER)
    poly_fill(D, win_g, C_GLASS, P_GLASS)
    D[0].line(win_g + [win_g[0]], fill=C_BLACK, width=5)

    # Small recessed dark gunmetal notch behind the white cab (`Y in [+1.80..+2.42], Z in [3.45..4.15]`, `TSD-PatArmor.png`)
    poly_fill(D, [side_pt(+1.80, 3.45), side_pt(+2.38, 3.45), side_pt(+2.38, 4.18), side_pt(+1.80, 4.18)], C_BLACK, P_BLK_GLOSS)

    # 3. Twin Chunky Jewel-Ruby Pyramid Roof Beacons (`comp[11, 12]`: Y in [-1.88..-0.30], Z in [5.00..5.96])
    poly_fill(D, [side_pt(-1.88, 5.00), side_pt(-0.30, 5.00), side_pt(-0.30, 5.96), side_pt(-1.88, 5.96)], C_RUBY_DARK, P_GLASS, emi=(40, 2, 2))
    poly_fill(D, [side_pt(-1.74, 5.14), side_pt(-0.44, 5.14), side_pt(-0.44, 5.84), side_pt(-1.74, 5.84)], C_RUBY, P_GLASS, emi=(86, 5, 6))
    poly_fill(D, [side_pt(-1.46, 5.32), side_pt(-0.72, 5.32), side_pt(-0.72, 5.66), side_pt(-1.46, 5.66)], C_RUBY_CORE, P_GLASS, emi=(165, 14, 16))
    poly_fill(D, [side_pt(-1.90, 4.98), side_pt(-0.28, 4.98), side_pt(-0.28, 5.14), side_pt(-1.90, 5.14)], C_SILVER, P_CHROME)

    # 4. Rear Floodlight Drum Side Barrel (`Y in [+2.45..+5.92], Z in [3.55..5.98]`): Pearl-White + Gunmetal Pivot Hub (`comp[5, 6]`)!
    poly_fill(D, [side_pt(+2.45, 3.55), side_pt(+5.50, 3.55), side_pt(+5.50, 5.98), side_pt(+2.45, 5.98)], C_WHITE, P_WHITE)
    poly_fill(D, [side_pt(+5.50, 3.55), side_pt(+5.98, 3.55), side_pt(+5.98, 5.98), side_pt(+5.50, 5.98)], C_GUNMETAL, P_GUNMETAL)
    D[0].line([side_pt(+5.50, 3.55), side_pt(+5.50, 5.98)], fill=C_SEAM, width=6)
    # Circular metallic silver/gunmetal side pivot cap (`comp[5, 6]`: Y_ctr=+4.28, Z_ctr=+4.58, rad=0.44)
    pcx, pcy = side_pt(+4.28, 4.58)
    pr_o = int(0.45 / 14.4 * W)
    pr_i = int(0.28 / 14.4 * W)
    D[0].ellipse([pcx - pr_o, pcy - pr_o, pcx + pr_o, pcy + pr_o], fill=C_SILVER, outline=C_SEAM, width=5)
    D[1].ellipse([pcx - pr_o, pcy - pr_o, pcx + pr_o, pcy + pr_o], fill=P_SILVER)
    D[0].ellipse([pcx - pr_i, pcy - pr_i, pcx + pr_i, pcy + pr_i], fill=C_GUNMETAL, outline=C_CHROME, width=4)
    D[1].ellipse([pcx - pr_i, pcy - pr_i, pcx + pr_i, pcy + pr_i], fill=P_GUNMETAL)

    # Top bridge gunmetal rail (`comp[2]`: Y in [+3.70..+5.92], Z in [5.75..6.65])
    poly_fill(D, [side_pt(+3.70, 5.75), side_pt(+5.92, 5.75), side_pt(+5.92, 6.65), side_pt(+3.70, 6.65)], C_GUNMETAL, P_GUNMETAL)

    # 5. GIANT BOLD SIDE `"4"` ON WHITE CAB FLANK (`Y = +0.58, Z = 3.82`) + FRAMED `S.P.D` ON SCULPTED FRONT YELLOW SPONSON PLATE (`Y = -3.26, Z = 1.54`)!
    # Right (+X) normal orientation; Left (-X) horizontally flipped in U so BOTH sides read forward cleanly!
    alb_l = alb.copy()
    sx4, sy4 = side_pt(+0.56, 3.82)
    draw_sentai_four(alb,   sx4, sy4, w_px=220, h_px=262, flip_x=False)
    draw_sentai_four(alb_l, sx4, sy4, w_px=220, h_px=262, flip_x=True)

    sxs, sys_ = side_pt(-3.26, 1.54)
    draw_spd_sponson_badge(alb,   sxs, sys_, w_px=262, h_px=98, flip_x=False)
    draw_spd_sponson_badge(alb_l, sxs, sys_, w_px=262, h_px=98, flip_x=True)

    alb.save(os.path.join(PLATE_DIR, "plate_side_r_albedo.png"))
    alb_l.save(os.path.join(PLATE_DIR, "plate_side_l_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_side_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_side_emit.png"))


def gen_front_plates():
    """FRONT (-Y) 2K (2048x2048) single-source projection owning the V-prow black grille,
    twin C-jaw 2x2 halogen headlamps, sloped SWAT slit windshield, silver forehead band,
    twin ruby roof beacons & front faces of the iconic 6-louver rear floodlight drums!"""
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Golden Deka-Yellow Lower Armor Front Bumper & Sponsons (`Z < 2.48`)
    poly_fill(D, [fr_pt(-4.2, 0.0, W, H), fr_pt(+4.2, 0.0, W, H), fr_pt(+4.2, 2.48, W, H), fr_pt(-4.2, 2.48, W, H)], C_YELLOW, P_YELLOW)

    # Iconic Gloss-Black V-Protruding Front Ram Grille w/ Crisp Brushed-Silver Perimeter Frame (`TSD-PatArmor.png` exact!)
    vg_out = [
        fr_pt(-1.82, 2.22, W, H), fr_pt(0.0, 2.02, W, H), fr_pt(+1.82, 2.22, W, H),
        fr_pt(+1.74, 1.06, W, H), fr_pt(0.0, 0.90, W, H), fr_pt(-1.74, 1.06, W, H),
    ]
    vg_in = [
        fr_pt(-1.68, 2.08, W, H), fr_pt(0.0, 1.88, W, H), fr_pt(+1.68, 2.08, W, H),
        fr_pt(+1.60, 1.18, W, H), fr_pt(0.0, 1.04, W, H), fr_pt(-1.60, 1.18, W, H),
    ]
    poly_fill(D, vg_out, C_SILVER, P_CHROME)
    D[0].line(vg_out + [vg_out[0]], fill=C_SEAM, width=7)
    poly_fill(D, vg_in, C_BLACK, P_BLK_GLOSS)
    # Center metallic-silver vertical prow ridge crease (`TSD-PatArmor.png`)
    D[0].line([fr_pt(0.0, 0.90, W, H), fr_pt(0.0, 2.15, W, H)], fill=C_SILVER, width=14)

    # 2. Twin Carved Gloss-Black C-Jaw Headlamp Pockets (`|X| in [1.86..2.66], Z in [1.18..1.94]` exact `ortho_front` recess!)
    # Keeps outer yellow sponson cheek (`|X| > 2.66`) 100% pure golden-yellow with ZERO wrap-around smudge!
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 1.86, sx * 2.66])
        p0 = fr_pt(x0, 1.94, W, H); p1 = fr_pt(x1, 1.18, W, H)
        bx0, by0 = min(p0[0], p1[0]), min(p0[1], p1[1])
        bx1, by1 = max(p0[0], p1[0]), max(p0[1], p1[1])
        D[0].rectangle([bx0, by0, bx1, by1], fill=C_BLACK, outline=C_SEAM, width=6)
        D[1].rectangle([bx0, by0, bx1, by1], fill=P_BLK_GLOSS)
        for lx in (sx * 2.07, sx * 2.45):
            cx, cy = fr_pt(lx, 1.56, W, H)
            ro = int(0.165 / 8.4 * W)
            ri = int(0.110 / 8.4 * W)
            D[0].ellipse([cx - ro, cy - ro, cx + ro, cy + ro], fill=C_CHROME, outline=C_BLACK, width=5)
            D[1].ellipse([cx - ro, cy - ro, cx + ro, cy + ro], fill=P_CHROME)
            D[0].ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=C_HALOGEN)
            D[1].ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=P_LIGHT)
            D[2].ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=(248, 230, 180))

    # 3. White V-Hood Nose Ridge Transition (`Z in [2.36..3.52]`)
    poly_fill(D, [fr_pt(-2.25, 2.38, W, H), fr_pt(+2.25, 2.38, W, H), fr_pt(+2.05, 3.55, W, H), fr_pt(-2.05, 3.55, W, H)], C_WHITE, P_WHITE)

    # 4. Brushed Metallic-Silver Forehead Armor Band (`Z in [4.40..4.88]`) & 3-Pane Smoked SWAT Slit Windshield (`Z in [3.62..4.36]`)!
    poly_fill(D, [fr_pt(-2.05, 4.40, W, H), fr_pt(+2.05, 4.40, W, H), fr_pt(+1.75, 4.88, W, H), fr_pt(-1.75, 4.88, W, H)], C_SILVER, P_SILVER)
    D[0].line([fr_pt(-2.05, 4.40, W, H), fr_pt(+2.05, 4.40, W, H)], fill=C_SEAM, width=7)
    D[0].line([fr_pt(-1.75, 4.88, W, H), fr_pt(+1.75, 4.88, W, H)], fill=C_SEAM, width=7)

    # Metallic-silver windshield surround frame
    ws_frame = [fr_pt(-1.82, 3.60, W, H), fr_pt(+1.82, 3.60, W, H), fr_pt(+1.66, 4.38, W, H), fr_pt(-1.66, 4.38, W, H)]
    poly_fill(D, ws_frame, C_SILVER, P_SILVER)
    D[0].line(ws_frame + [ws_frame[0]], fill=C_SEAM, width=6)
    # Center main deep obsidian-smoked glass slit (`|X| <= 1.06`)
    ws_c = [fr_pt(-1.08, 3.70, W, H), fr_pt(+1.08, 3.70, W, H), fr_pt(+0.98, 4.28, W, H), fr_pt(-0.98, 4.28, W, H)]
    poly_fill(D, ws_c, C_GLASS, P_GLASS)
    poly_fill(D, [fr_pt(-0.94, 4.10, W, H), fr_pt(+0.94, 4.10, W, H), fr_pt(+0.92, 4.24, W, H), fr_pt(-0.92, 4.24, W, H)], C_GLASS_HI, P_GLASS)
    D[0].line(ws_c + [ws_c[0]], fill=C_BLACK, width=7)
    # Left & Right angled corner slit panes (`|X| in [1.22..1.66]`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 1.22, sx * 1.66])
        wp = [fr_pt(x0, 3.74, W, H), fr_pt(x1, 3.74, W, H), fr_pt(x1, 4.24, W, H), fr_pt(x0, 4.24, W, H)]
        poly_fill(D, wp, C_GLASS, P_GLASS)
        D[0].line(wp + [wp[0]], fill=C_BLACK, width=5)

    # 5. ICONIC TWIN 6-LOUVER PARABOLIC GOLDEN FLOODLIGHT DRUMS (front face visible at `|X| in [1.05..2.72], Z in [3.95..5.65]`!)
    for sx in (-1.0, +1.0):
        cx, cy = fr_pt(sx * 1.88, 4.78, W, H)
        r_out = int(0.84 / 8.4 * W)
        r_in  = int(0.68 / 8.4 * W)
        D[0].ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=C_WHITE, outline=C_SEAM, width=7)
        D[1].ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=P_WHITE)
        # Warm golden parabolic tungsten interior glowing behind 6 crisp dark louvers!
        D[0].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=C_FLOOD_GLOW)
        D[1].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=P_LIGHT)
        D[2].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=(245, 194, 96))
        # 6 crisp dark armored horizontal louver blades across the drum face (`TSD-PatArmor.png`!)
        for li in range(6):
            frac = -0.68 + li * (1.36 / 5.0)
            ly = cy + frac * r_in
            half_chord = math.sqrt(max(0.0, 1.0 - frac * frac)) * r_in
            lh = max(5, int(r_in * 0.085))
            D[0].rectangle([cx - half_chord, ly - lh, cx + half_chord, ly + lh], fill=C_GUNMETAL, outline=C_BLACK, width=2)
            D[1].rectangle([cx - half_chord, ly - lh, cx + half_chord, ly + lh], fill=P_GUNMETAL)
            D[2].rectangle([cx - half_chord, ly - lh, cx + half_chord, ly + lh], fill=(0, 0, 0))
        D[0].ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], outline=C_SILVER, width=8)

    # 6. Twin Chunky Crystal Ruby Roof Pyramid Beacons (`|X| in [0.38..1.16], Z in [5.00..5.96]`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.38, sx * 1.16])
        poly_fill(D, [fr_pt(x0, 5.00, W, H), fr_pt(x1, 5.00, W, H), fr_pt(x1, 5.96, W, H), fr_pt(x0, 5.96, W, H)], C_RUBY_DARK, P_GLASS, emi=(42, 2, 2))
        ix0, ix1 = sorted([sx * 0.48, sx * 1.06])
        poly_fill(D, [fr_pt(ix0, 5.14, W, H), fr_pt(ix1, 5.14, W, H), fr_pt(ix1, 5.82, W, H), fr_pt(ix0, 5.82, W, H)], C_RUBY, P_GLASS, emi=(88, 5, 6))
        cx0, cx1 = sorted([sx * 0.62, sx * 0.92])
        poly_fill(D, [fr_pt(cx0, 5.32, W, H), fr_pt(cx1, 5.32, W, H), fr_pt(cx1, 5.66, W, H), fr_pt(cx0, 5.66, W, H)], C_RUBY_CORE, P_GLASS, emi=(170, 14, 16))
        poly_fill(D, [fr_pt(x0, 4.98, W, H), fr_pt(x1, 4.98, W, H), fr_pt(x1, 5.14, W, H), fr_pt(x0, 5.14, W, H)], C_SILVER, P_CHROME)

    # Center bridge dark front aperture (`|X| <= 0.65, Z in [5.25..6.58]`)
    poly_fill(D, [fr_pt(-0.76, 5.20, W, H), fr_pt(+0.76, 5.20, W, H), fr_pt(+0.76, 6.58, W, H), fr_pt(-0.76, 6.58, W, H)], C_WHITE, P_WHITE)
    poly_fill(D, [fr_pt(-0.46, 5.42, W, H), fr_pt(+0.46, 5.42, W, H), fr_pt(+0.46, 6.42, W, H), fr_pt(-0.46, 6.42, W, H)], C_BLACK, P_BLK_GLOSS)

    alb.save(os.path.join(PLATE_DIR, "plate_front_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_front_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_front_emit.png"))


def gen_rear_plates():
    """REAR (+Y) 2K (2048x2048) dark-armored heavy SWAT bulkhead + twin dark gunmetal floodlight drum backs!"""
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_GUNMETAL)
    prm = Image.new("RGB", (W, H), P_GUNMETAL)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Outer Golden Deka-Yellow Rear Fender Cheek Edges (`|X| > 3.10, Z < 3.05`) + White Upper Corners (`Z in [3.05..3.95]`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 3.12, sx * 4.20])
        poly_fill(D, [fr_pt(x0, 0.0, W, H), fr_pt(x1, 0.0, W, H), fr_pt(x1, 3.05, W, H), fr_pt(x0, 3.05, W, H)], C_YELLOW, P_YELLOW)
        poly_fill(D, [fr_pt(x0, 3.05, W, H), fr_pt(x1, 3.05, W, H), fr_pt(x1, 4.10, W, H), fr_pt(x0, 4.10, W, H)], C_WHITE, P_WHITE)

    # 2. Heavy Obsidian-Black Armored Rear Bulkhead Plate (`|X| <= 3.12, Z < 3.70`) — rich, dark tactical SWAT armor!
    poly_fill(D, [fr_pt(-3.12, 0.70, W, H), fr_pt(+3.12, 0.70, W, H), fr_pt(+3.12, 3.70, W, H), fr_pt(-3.12, 3.70, W, H)], C_BLACK, P_BLK_GLOSS)
    # Recessed brushed-silver tactical frame & dark armored vent slats
    D[0].rectangle([fr_pt(-2.92, 3.50, W, H), fr_pt(+2.92, 1.05, W, H)], outline=C_GUNMETAL, width=10)
    poly_fill(D, [fr_pt(-1.12, 1.35, W, H), fr_pt(+1.12, 1.35, W, H), fr_pt(+1.12, 3.22, W, H), fr_pt(-1.12, 3.22, W, H)], C_CARBON, P_CARBON)
    for vi in range(5):
        vz = 1.60 + vi * 0.34
        D[0].line([fr_pt(-0.92, vz, W, H), fr_pt(+0.92, vz, W, H)], fill=C_GUNMETAL, width=12)

    # Twin Recessed Crimson Armored Brake Taillights (`|X| in [1.45..2.70], Z in [2.16..2.74]`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 1.45, sx * 2.70])
        poly_fill(D, [fr_pt(x0, 2.16, W, H), fr_pt(x1, 2.16, W, H), fr_pt(x1, 2.76, W, H), fr_pt(x0, 2.76, W, H)], C_SILVER, P_CHROME)
        ix0, ix1 = sorted([sx * 1.54, sx * 2.61])
        poly_fill(D, [fr_pt(ix0, 2.24, W, H), fr_pt(ix1, 2.24, W, H), fr_pt(ix1, 2.68, W, H), fr_pt(ix0, 2.68, W, H)], C_TAIL_RED, P_LIGHT, emi=(220, 16, 20))

    # 3. Twin Rear Dark Gunmetal Floodlight Drum Backplates (`|X| in [0.90..2.76], Z in [3.85..5.68]`)
    for sx in (-1.0, +1.0):
        cx, cy = fr_pt(sx * 1.84, 4.76, W, H)
        r_o = int(0.90 / 8.4 * W)
        r_m = int(0.72 / 8.4 * W)
        r_i = int(0.32 / 8.4 * W)
        D[0].ellipse([cx - r_o, cy - r_o, cx + r_o, cy + r_o], fill=C_GUNMETAL, outline=C_BLACK, width=8)
        D[1].ellipse([cx - r_o, cy - r_o, cx + r_o, cy + r_o], fill=P_GUNMETAL)
        D[0].ellipse([cx - r_m, cy - r_m, cx + r_m, cy + r_m], fill=C_CARBON, outline=C_SILVER, width=8)
        D[1].ellipse([cx - r_m, cy - r_m, cx + r_m, cy + r_m], fill=P_CARBON)
        D[0].ellipse([cx - r_i, cy - r_i, cx + r_i, cy + r_i], fill=C_SILVER, outline=C_BLACK, width=6)
        D[1].ellipse([cx - r_i, cy - r_i, cx + r_i, cy + r_i], fill=P_SILVER)

    # Center Elevated Rear Bridge Housing (`|X| <= 0.80, Z in [3.80..6.58]`)
    poly_fill(D, [fr_pt(-0.80, 3.80, W, H), fr_pt(+0.80, 3.80, W, H), fr_pt(+0.80, 6.58, W, H), fr_pt(-0.80, 6.58, W, H)], C_WHITE, P_WHITE)
    poly_fill(D, [fr_pt(-0.56, 5.20, W, H), fr_pt(+0.56, 5.20, W, H), fr_pt(+0.56, 6.45, W, H), fr_pt(-0.56, 6.45, W, H)], C_GUNMETAL, P_GUNMETAL)
    D[0].rectangle([fr_pt(-0.56, 6.45, W, H), fr_pt(+0.56, 5.20, W, H)], outline=C_SILVER, width=6)

    alb.save(os.path.join(PLATE_DIR, "plate_rear_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_rear_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_rear_emit.png"))


def gen_wheel_textures():
    """1024x1024 Razor-Sharp Circular Tactical Wheel Texture (Matte Black Tire + Brushed Silver Armored Rim)."""
    S = 1024
    alb = Image.new("RGB", (S, S), (20, 22, 27))
    orm = Image.new("RGB", (S, S), (230, 218, 8))
    da = ImageDraw.Draw(alb)
    do = ImageDraw.Draw(orm)
    c = S * 0.5
    R = S * 0.46

    def circ(frac, col_a, col_o, outline_a=None, w=0):
        rr = R * frac
        box = [c - rr, c - rr, c + rr, c + rr]
        da.ellipse(box, fill=col_a, outline=outline_a, width=w)
        do.ellipse(box, fill=col_o)

    # Dark rubber sidewall (`0.68..1.0`) + heavy brushed-silver tactical dish rim (`<=0.66`) + dark center lug hub (`<=0.24`)
    circ(0.66, (176, 184, 198), (248, 52, 226), outline_a=(26, 30, 38), w=8)
    circ(0.48, (148, 156, 170), (235, 64, 218))
    circ(0.24, (32, 36, 44), (210, 88, 160), outline_a=(212, 220, 232), w=6)

    alb.save(os.path.join(PLATE_DIR, "dm04_wheel_albedo.png"))
    orm.save(os.path.join(PLATE_DIR, "dm04_wheel_orm.png"))


def main():
    gen_top_body_plates()
    gen_top_turret_plates()
    gen_side_plates()
    gen_front_plates()
    gen_rear_plates()
    gen_wheel_textures()
    print(f"GENERATED 2K PatArmor Canonical Livery + Wheel Textures -> {PLATE_DIR}")


if __name__ == "__main__":
    main()
