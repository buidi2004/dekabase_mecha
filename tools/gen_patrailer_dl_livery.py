#!/usr/bin/env python3
"""Generate millimeter-calibrated 2K Ortho Projection Livery Plates (Top, SideR, SideL, Front, Rear)
for the user-supplied hard-surface PatRailer #03 3D sculpt (`patrailer_dl_20261218_230421.glb`,
calibrated at S=14.10, centered X/Y, Z0=0.000m -> 5.87W x 15.52L x 6.54H m)
matched 1:1 to `references/dekamachines/TSD-PatTrailer.png`!

Coordinate mapping (world meters -> pixel UV):
  - TOP   (2048x2048): X in [-3.5, +3.5] (u=0..1), Y in [-8.2, +8.2] (v=0..1; v=0 Front -Y, v=1 Rear +Y)
  - SIDE  (2048x1024): Y in [-8.2, +8.2] (u=0..1), Z in [0.0, 7.0]   (v=0..1)
  - FRONT (1024x1024): X in [-3.5, +3.5] (u=0..1), Z in [0.0, 7.0]   (v=0..1)
  - REAR  (1024x1024): X in [-3.5, +3.5] (u=0..1), Z in [0.0, 7.0]   (v=0..1)
"""

import os
from PIL import Image, ImageDraw, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
PLATE_DIR = os.path.join(ROOT, "work", "patrailer_livery_plates")
os.makedirs(PLATE_DIR, exist_ok=True)

# Exact 2004 Toei Studio Prop PatRailer Palette (`TSD-PatTrailer.png`)
C_GREEN      = (16, 114, 52)     # Deep metallic Dekaranger Emerald PatGreen
C_GREEN_DARK = (10, 78, 36)
C_WHITE      = (236, 240, 244)   # Crisp Pearl-White Cargo & Cab Roof
C_WHITE_SH   = (204, 212, 220)
C_BLACK      = (14, 17, 22)      # Gloss Smoked-Black Panoramic Windshield & Grille
C_WIN_HI     = (32, 40, 50)
C_CARBON     = (24, 28, 34)      # Underbody / Hitch / Axle Chassis
C_SEAM       = (26, 32, 38)
C_SILVER     = (196, 204, 214)   # Brushed Chrome Windshield Rails & Louvers
C_CHROME     = (228, 234, 242)
C_GUNMETAL   = (66, 74, 84)
C_GOLD_OLIVE = (172, 164, 128)   # Authentic metallic champagne-gold/silver `TSD-PatTrailer.png` crest/S.P.D/3
C_GOLD_DARK  = (88, 84, 68)
C_RUBY       = (96, 4, 8)        # Deep Crystal Wine-Ruby Roof Patolamp (ZERO orange blowout!)
C_RUBY_DARK  = (54, 2, 5)
C_RUBY_CORE  = (176, 14, 18)
C_VISOR_RED  = (68, 14, 16)      # Dorsal cab scoop smoked-ruby nose lens
C_XENON      = (238, 246, 255)
C_TAIL_RED   = (224, 18, 20)

# PRM encoding: R = Roughness (0..255), G = Metallic (0..255), B = Detail
P_GREEN      = (36,  72, 255)    # Glossy clearcoat emerald metallic (rough=0.14, met=0.28)
P_WHITE      = (44,  18, 255)    # Glossy pearl-white armor (rough=0.17, met=0.07)
P_WINDSHIELD = (10,  58, 255)    # Mirror-gloss smoked glass (rough=0.04, met=0.23)
P_CARBON     = (145, 92, 60)     # Matte chassis carbon
P_SILVER     = (48, 226, 180)    # Brushed silver rail
P_CHROME     = (22, 248, 220)    # Mirror chrome projector & rail
P_GUNMETAL   = (76, 210, 120)
P_GOLD_META  = (62, 188, 160)    # Satin metallic badge/lettering
P_GLASS      = (10,  52, 255)    # Crystal ruby patolamp
P_LIGHT      = (14,  45, 255)

X_MIN, X_MAX = -3.5, 3.5
Y_MIN, Y_MAX = -8.2, 8.2
Z_MIN, Z_MAX =  0.0, 7.0


def load_font(size: int, italic: bool = True):
    paths = (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-BoldItalic.ttf",
    ) if italic else (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    )
    for p in paths:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def top_pt(x, y, W=2048, H=2048):
    return ((x - X_MIN) / (X_MAX - X_MIN) * W, (1.0 - (y - Y_MIN) / (Y_MAX - Y_MIN)) * H)


def side_pt(y, z, W=2048, H=1024):
    return ((y - Y_MIN) / (Y_MAX - Y_MIN) * W, (1.0 - (z - Z_MIN) / (Z_MAX - Z_MIN)) * H)


def fr_pt(x, z, W=1024, H=1024):
    return ((x - X_MIN) / (X_MAX - X_MIN) * W, (1.0 - (z - Z_MIN) / (Z_MAX - Z_MIN)) * H)


def poly_fill(draws, pts, alb, prm, emi=None):
    draws[0].polygon(pts, fill=alb)
    draws[1].polygon(pts, fill=prm)
    if emi is not None:
        draws[2].polygon(pts, fill=emi)


def draw_police_shield_patrailer(im_alb, im_prm, cx, cy, rad, mirror_x=False):
    """Crisp `TSD-PatTrailer.png` metallic silver-gold `POLICE` Anubian Dog Crest on white gooseneck!"""
    sz = int(rad * 2.4)
    tmp_a = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    tmp_p = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    da = ImageDraw.Draw(tmp_a)
    dp = ImageDraw.Draw(tmp_p)
    mx, my = sz * 0.5, sz * 0.5

    sh_out = [
        (mx - rad * 0.84, my - rad * 0.88),
        (mx + rad * 0.84, my - rad * 0.88),
        (mx + rad * 0.78, my + rad * 0.16),
        (mx,              my + rad * 0.96),
        (mx - rad * 0.78, my + rad * 0.16),
    ]
    sh_in = [
        (mx - rad * 0.70, my - rad * 0.74),
        (mx + rad * 0.70, my - rad * 0.74),
        (mx + rad * 0.65, my + rad * 0.12),
        (mx,              my + rad * 0.80),
        (mx - rad * 0.65, my + rad * 0.12),
    ]
    da.polygon(sh_out, fill=(*C_GOLD_OLIVE, 255), outline=(*C_GOLD_DARK, 255))
    dp.polygon(sh_out, fill=(*P_GOLD_META, 255))
    da.polygon(sh_in, fill=(238, 240, 242, 255), outline=(*C_GOLD_DARK, 255))

    # Top POLICE arch band
    da.rectangle([mx - rad * 0.64, my - rad * 0.68, mx + rad * 0.64, my - rad * 0.30], fill=(*C_GOLD_OLIVE, 255))
    f_pol = load_font(max(12, int(rad * 0.30)), italic=False)
    tb = da.textbbox((0, 0), "POLICE", font=f_pol)
    da.text((mx - (tb[2] - tb[0]) * 0.5 - tb[0], my - rad * 0.63 - tb[1]), "POLICE", fill=(248, 248, 242, 255), font=f_pol)

    # Stylized Anubian Dog Head profile facing forward (`TSD-PatTrailer.png`!)
    da.polygon([
        (mx - rad * 0.52, my + rad * 0.22),
        (mx - rad * 0.44, my - rad * 0.22),
        (mx - rad * 0.10, my - rad * 0.12),
        (mx + rad * 0.15, my - rad * 0.24),
        (mx + rad * 0.48, my + rad * 0.08),
        (mx + rad * 0.34, my + rad * 0.34),
        (mx,              my + rad * 0.62),
    ], fill=(*C_GOLD_OLIVE, 255))
    # Bright white dog-head negative-space silhouette like the official prop
    da.polygon([
        (mx - rad * 0.46, my + rad * 0.20),
        (mx - rad * 0.16, my - rad * 0.10),
        (mx + rad * 0.02, my - rad * 0.14),
        (mx + rad * 0.40, my + rad * 0.16),
        (mx + rad * 0.18, my + rad * 0.26),
        (mx - rad * 0.30, my + rad * 0.26),
    ], fill=(244, 246, 248, 255))

    if mirror_x:
        tmp_a = tmp_a.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        tmp_p = tmp_p.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    im_alb.paste(tmp_a, (int(cx - sz * 0.5), int(cy - sz * 0.5)), tmp_a)
    im_prm.paste(tmp_p, (int(cx - sz * 0.5), int(cy - sz * 0.5)), tmp_p)


def draw_sentai_three(im_alb, im_prm, cx, cy, h_px, fg=C_GOLD_OLIVE, outline=C_GOLD_DARK, mirror_x=False, rot_deg=0.0):
    """Iconic angular Dekaranger PatRailer numeral `'3'` (`TSD-PatTrailer.png` blocky Sentai 3 with inner cutout!)."""
    w = int(h_px * 0.72)
    h = int(h_px)
    pad = 16
    ta = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    tp = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    da = ImageDraw.Draw(ta); dp = ImageDraw.Draw(tp)
    x0, y0, x1, y1 = pad, pad, pad + w, pad + h
    ym = pad + h * 0.5
    bar = h * 0.19
    stem = w * 0.34
    # Outer blocky '3' silhouette
    pts = [
        (x0, y0), (x1, y0), (x1, y1), (x0, y1),
        (x0, y1 - bar), (x1 - stem, y1 - bar), (x1 - stem, ym + bar * 0.48),
        (x0 + w * 0.18, ym + bar * 0.48), (x0 + w * 0.18, ym - bar * 0.48),
        (x1 - stem, ym - bar * 0.48), (x1 - stem, y0 + bar), (x0, y0 + bar),
    ]
    da.polygon(pts, fill=(*fg, 255), outline=(*outline, 255))
    dp.polygon(pts, fill=(*P_GOLD_META, 255))
    # Crisp white inner stylized hollow stripe (`TSD-PatTrailer.png`!)
    sw = max(3, int(bar * 0.28))
    da.line([
        (x0 + sw * 2, y0 + bar * 0.5), (x1 - stem * 0.5, y0 + bar * 0.5),
        (x1 - stem * 0.5, y1 - bar * 0.5), (x0 + sw * 2, y1 - bar * 0.5),
    ], fill=(240, 244, 248, 255), width=sw)
    da.line([(x0 + w * 0.24, ym), (x1 - stem * 0.5, ym)], fill=(240, 244, 248, 255), width=sw)

    if mirror_x:
        ta = ta.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        tp = tp.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    if abs(rot_deg) > 0.1:
        ta = ta.rotate(rot_deg, resample=Image.Resampling.BICUBIC, expand=True)
        tp = tp.rotate(rot_deg, resample=Image.Resampling.BICUBIC, expand=True)
    im_alb.paste(ta, (int(cx - ta.width * 0.5), int(cy - ta.height * 0.5)), ta)
    im_prm.paste(tp, (int(cx - tp.width * 0.5), int(cy - tp.height * 0.5)), tp)


def draw_spd_boxed(im_alb, im_prm, cx, cy, size, mirror_x=False):
    """Crisp `TSD-PatTrailer.png` bordered metallic gold-olive `S.P.D` badge on white trailer flank!"""
    f = load_font(size, italic=False)
    tmp_a = Image.new("RGBA", (420, 150), (0, 0, 0, 0))
    tmp_p = Image.new("RGBA", (420, 150), (0, 0, 0, 0))
    da = ImageDraw.Draw(tmp_a); dp = ImageDraw.Draw(tmp_p)
    da.rectangle([10, 12, 410, 138], fill=(242, 245, 248, 255), outline=(*C_GOLD_OLIVE, 255), width=5)
    dp.rectangle([10, 12, 410, 138], fill=(*P_WHITE, 255), outline=(*P_GOLD_META, 255), width=5)
    tb = da.textbbox((0, 0), "S.P.D", font=f)
    tx = 210 - (tb[2] - tb[0]) * 0.5 - tb[0]
    ty = 75 - (tb[3] - tb[1]) * 0.5 - tb[1]
    da.text((tx, ty), "S.P.D", fill=(*C_GOLD_OLIVE, 255), font=f)
    # Crisp dark subtle bevel shadow edge
    da.text((tx - 2, ty - 2), "S.P.D", fill=(*C_GOLD_DARK, 255), font=f)
    dp.text((tx, ty), "S.P.D", fill=(*P_GOLD_META, 255), font=f)
    if mirror_x:
        tmp_a = tmp_a.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        tmp_p = tmp_p.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    im_alb.paste(tmp_a, (int(cx - 210), int(cy - 75)), tmp_a)
    im_prm.paste(tmp_p, (int(cx - 210), int(cy - 75)), tmp_p)


def gen_top_plates():
    W, H = 2048, 2048
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Lower Tractor Chassis & Exposed Green Frame/Fenders around Cab (`Y in [-8.2, -0.4], |X| > 1.38`)
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 1.48, sx * 3.50])
        poly_fill(D, [top_pt(x0, -8.2), top_pt(x1, -8.2), top_pt(x1, +0.2), top_pt(x0, +0.2)], C_GREEN, P_GREEN)
    # Green protruding front bumper lip (`Y < -7.25`)
    poly_fill(D, [top_pt(-3.5, -8.2), top_pt(+3.5, -8.2), top_pt(+3.5, -7.25), top_pt(-3.5, -7.25)], C_GREEN, P_GREEN)

    # 2. Tractor Cab Upper White Shinkansen Roof (`|X| <= 1.50, Y in [-7.25, -3.75]`)
    poly_fill(D, [top_pt(-1.55, -7.25), top_pt(+1.55, -7.25), top_pt(+1.55, -3.75), top_pt(-1.55, -3.75)], C_WHITE, P_WHITE)
    # Bold black-outlined white `'3'` on front nose hood of tractor cab (`Y = -6.54`)!
    cx3, cy3 = top_pt(0.0, -6.54)
    draw_sentai_three(alb, prm, cx3, cy3, h_px=165, fg=C_BLACK, outline=C_BLACK)
    # Dorsal Aero Roof Scoop (`|X| <= 0.65, Y in [-6.05, -4.05]`) with Smoked-Ruby Forward Lens + Chrome Trim
    poly_fill(D, [top_pt(-0.62, -6.05), top_pt(+0.62, -6.05), top_pt(+0.72, -4.05), top_pt(-0.72, -4.05)], C_SILVER, P_CHROME)
    poly_fill(D, [top_pt(-0.48, -5.98), top_pt(+0.48, -5.98), top_pt(+0.52, -5.32), top_pt(-0.52, -5.32)], C_VISOR_RED, P_GLASS, emi=(64, 6, 8))
    poly_fill(D, [top_pt(-0.52, -5.30), top_pt(+0.52, -5.30), top_pt(+0.58, -4.12), top_pt(-0.58, -4.12)], C_WHITE, P_WHITE)

    # 3. Exposed Green Tractor Fifth-Wheel Deck between Cab & Trailer (`Y in [-3.85, -3.20]`)
    poly_fill(D, [top_pt(-1.85, -3.85), top_pt(+1.85, -3.85), top_pt(+1.85, -3.15), top_pt(-1.85, -3.15)], C_GREEN_DARK, P_GREEN)

    # 4. Crisp Pearl-White Trailer Roof Deck (`Y in [-3.20, +7.85]`) + Roofline Louver Seam Lines
    poly_fill(D, [top_pt(-2.15, -3.20), top_pt(+2.15, -3.20), top_pt(+2.15, +7.85), top_pt(-2.15, +7.85)], C_WHITE, P_WHITE)
    for k in range(7):
        ly = +2.25 + k * 0.62
        for sx in (-1.0, +1.0):
            x0, x1 = sorted([sx * 1.62, sx * 2.15])
            D[0].line([top_pt(x0, ly), top_pt(x1, ly)], fill=C_SEAM, width=5)

    # 5. HERO 2-TIER T-SHAPED CRYSTAL RUBY REAR ROOF PATOLAMP BLOCK (`Y in [+2.35, +7.60]`)!
    # Forward ruby spine + wide rear ruby patolamp bar (deep wine-ruby with internal chrome/ruby reflector cores!)
    poly_fill(D, [top_pt(-1.38, +2.35), top_pt(+1.38, +2.35), top_pt(+1.38, +7.60), top_pt(-1.38, +7.60)], C_RUBY_DARK, P_GLASS, emi=(34, 1, 2))
    poly_fill(D, [top_pt(-1.24, +2.50), top_pt(+1.24, +2.50), top_pt(+1.24, +7.45), top_pt(-1.24, +7.45)], C_RUBY, P_GLASS, emi=(58, 2, 4))
    # Rear wide T-wing ruby strobes (`|X| in [0.50..1.72], Y in [+5.55..+7.55]`)
    poly_fill(D, [top_pt(-1.72, +5.55), top_pt(+1.72, +5.55), top_pt(+1.72, +7.55), top_pt(-1.72, +7.55)], C_RUBY_DARK, P_GLASS, emi=(38, 1, 2))
    poly_fill(D, [top_pt(-1.58, +5.70), top_pt(+1.58, +5.70), top_pt(+1.58, +7.40), top_pt(-1.58, +7.40)], C_RUBY, P_GLASS, emi=(64, 3, 5))
    # Internal rotary reflector hot cores
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.62, sx * 1.44])
        poly_fill(D, [top_pt(x0, +6.15), top_pt(x1, +6.15), top_pt(x1, +7.05), top_pt(x0, +7.05)], C_RUBY_CORE, P_GLASS, emi=(135, 9, 10))
    # Forward spine glowing core
    poly_fill(D, [top_pt(-0.68, +3.35), top_pt(+0.68, +3.35), top_pt(+0.68, +5.20), top_pt(-0.68, +5.20)], C_RUBY_CORE, P_GLASS, emi=(125, 8, 10))
    # Signature Pearl-White / Silver Center Bridge Arch straddling the rear roof patolamp (`TSD-PatTrailer.png`!)
    poly_fill(D, [top_pt(-0.46, +5.65), top_pt(+0.46, +5.65), top_pt(+0.46, +7.55), top_pt(-0.46, +7.55)], C_WHITE, P_WHITE, emi=(0, 0, 0))
    D[0].line([top_pt(-0.46, +5.65), top_pt(-0.46, +7.55)], fill=C_SILVER, width=6)
    D[0].line([top_pt(+0.46, +5.65), top_pt(+0.46, +7.55)], fill=C_SILVER, width=6)

    alb.save(os.path.join(PLATE_DIR, "plate_top_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_top_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_top_emit.png"))


def gen_side_plates():
    W, H = 2048, 1024
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. LOWER EMERALD-GREEN TRACTOR CHASSIS & TRAILER ARMORED SKIRT (`TSD-PatTrailer.png`!)
    # Tractor lower emerald green: front bumper -> wheel arch -> rises sharply along windshield bottom -> tractor frame deck!
    tractor_green = [
        side_pt(-8.20, 0.00), side_pt(-0.05, 0.00),
        side_pt(-0.05, 3.14), side_pt(-3.95, 3.14),
        side_pt(-3.95, 3.92), side_pt(-6.60, 2.38),
        side_pt(-8.20, 2.30),
    ]
    poly_fill(D, tractor_green, C_GREEN, P_GREEN)

    # Trailer lower emerald-green heavy armored skirt (`Y in [-0.25, +8.20], Z < 2.65`, rising cleanly behind gooseneck!)
    trailer_green = [
        side_pt(-0.25, 0.00), side_pt(+8.20, 0.00),
        side_pt(+8.20, 2.72), side_pt(+3.20, 2.68),
        side_pt(+0.05, 2.52), side_pt(-0.25, 2.52),
    ]
    poly_fill(D, trailer_green, C_GREEN, P_GREEN)

    # Dark matte carbon underbody axles/diff/wheelwell shadows (`Z < 1.35`, keeping front bumper & skirts green!)
    poly_fill(D, [side_pt(-6.70, 0.00), side_pt(+7.20, 0.00), side_pt(+7.20, 1.38), side_pt(-6.70, 1.38)], C_CARBON, P_CARBON)

    # 2. TRACTOR CAB SWEPT WRAP-AROUND GLOSSY SMOKED-BLACK PANORAMIC WINDSHIELD (`TSD-PatTrailer.png`!)
    # Exact upward-swept diagonal band across cab side (`Y in [-7.65, -3.92]`) framed in bright chrome rails!
    ws_poly = [
        side_pt(-7.75, 2.32), side_pt(-6.60, 2.38),
        side_pt(-3.92, 3.92), side_pt(-3.92, 4.74),
        side_pt(-6.65, 3.95), side_pt(-7.75, 3.88),
    ]
    poly_fill(D, ws_poly, C_BLACK, P_WINDSHIELD)
    # Subtle glass highlight band inside curved windshield
    ws_hi = [
        side_pt(-7.40, 3.45), side_pt(-6.50, 3.50),
        side_pt(-4.05, 4.46), side_pt(-4.05, 4.64),
        side_pt(-6.58, 3.82), side_pt(-7.40, 3.76),
    ]
    poly_fill(D, ws_hi, C_WIN_HI, P_WINDSHIELD)
    # Crisp bright brushed-chrome upper & lower windshield border rails (`TSD-PatTrailer.png`!)
    D[0].line([side_pt(-7.75, 3.88), side_pt(-6.65, 3.95), side_pt(-3.92, 4.74)], fill=C_CHROME, width=10)
    D[1].line([side_pt(-7.75, 3.88), side_pt(-6.65, 3.95), side_pt(-3.92, 4.74)], fill=P_CHROME, width=10)
    D[0].line([side_pt(-7.75, 2.32), side_pt(-6.60, 2.38), side_pt(-3.92, 3.92)], fill=C_CHROME, width=10)
    D[1].line([side_pt(-7.75, 2.32), side_pt(-6.60, 2.38), side_pt(-3.92, 3.92)], fill=P_CHROME, width=10)

    # Dorsal roof scoop side profile (`Y in [-6.10, -4.00], Z > 4.92`)
    poly_fill(D, [side_pt(-6.10, 4.92), side_pt(-5.45, 4.92), side_pt(-5.45, 5.38), side_pt(-6.10, 5.25)], C_VISOR_RED, P_GLASS, emi=(64, 6, 8))

    # 3. 6 UNDER-BUMPER PROJECTOR HEADLAMP SIDE PROFILE (`Y in [-7.65, -7.15], Z in [0.72, 1.18]`)
    poly_fill(D, [side_pt(-7.68, 0.72), side_pt(-7.15, 0.72), side_pt(-7.15, 1.18), side_pt(-7.68, 1.18)], C_CHROME, P_CHROME)

    # 4. ARCHITECTURAL TRAILER SEAMS, UPPER RECESSES & GREEN SKIRT STEP SEAMS (`TSD-PatTrailer.png`!)
    # Crisp vertical panel seam lines
    for sy in (-3.65, -0.05, +0.35, +2.05, +6.10, +7.55):
        D[0].line([side_pt(sy, 2.55), side_pt(sy, 5.65)], fill=C_SEAM, width=4)
    # Recessed gooseneck upper rectangular trim box (`Y in [-2.95, -0.55], Z in [4.95, 5.45]`)
    D[0].rectangle([side_pt(-2.95, 5.45), side_pt(-0.55, 4.95)], outline=C_SEAM, width=4)
    # 3 Inverted-trapezoid upper armor pockets (`Y in [+2.35, +5.85], Z in [4.50, 5.05]`)
    for k in range(3):
        yc = +2.85 + k * 1.25
        trap = [side_pt(yc - 0.42, 5.06), side_pt(yc + 0.42, 5.06), side_pt(yc + 0.28, 4.52), side_pt(yc - 0.28, 4.52)]
        D[0].polygon(trap, fill=C_WHITE_SH, outline=C_SEAM)
    # Subtle silver/dark contour around the 3 vertical panel ribs (`Y in [+0.45, +1.95], Z in [2.68, 4.05]`)
    for k in range(3):
        ry = +0.58 + k * 0.46
        D[0].rectangle([side_pt(ry, 4.02), side_pt(ry + 0.30, 2.70)], outline=C_SEAM, width=4)
    # Lower green skirt trapezoid armor recess (`Y in [+0.45, +2.10], Z in [1.75, 2.38]`)
    D[0].polygon([side_pt(+0.55, 2.38), side_pt(+1.95, 2.38), side_pt(+2.12, 1.78), side_pt(+0.40, 1.78)], outline=(6, 48, 22))
    # Horizontal armor seam separating white upper cargo wall from green lower skirt
    D[0].line([side_pt(-0.20, 2.58), side_pt(+7.80, 2.72)], fill=C_SEAM, width=6)

    # 5. HERO 2-TIER CRYSTAL RUBY REAR ROOF PATOLAMP SIDE PROFILE (`Y in [+2.30, +7.65], Z in [5.68, 6.65]`)!
    poly_fill(D, [side_pt(+2.30, 5.68), side_pt(+7.65, 5.68), side_pt(+7.65, 6.65), side_pt(+2.30, 6.65)], C_RUBY_DARK, P_GLASS, emi=(36, 1, 2))
    poly_fill(D, [side_pt(+2.50, 5.76), side_pt(+7.50, 5.76), side_pt(+7.50, 6.48), side_pt(+2.50, 6.48)], C_RUBY, P_GLASS, emi=(64, 3, 5))
    poly_fill(D, [side_pt(+5.85, 5.95), side_pt(+7.25, 5.95), side_pt(+7.25, 6.32), side_pt(+5.85, 6.32)], C_RUBY_CORE, P_GLASS, emi=(138, 9, 10))
    # White roof bridge arch peak on very top rear (`Y in [+5.90, +7.50], Z > 6.38`)
    poly_fill(D, [side_pt(+5.85, 6.42), side_pt(+7.50, 6.42), side_pt(+7.50, 6.65), side_pt(+5.85, 6.65)], C_WHITE, P_WHITE, emi=(0, 0, 0))

    # 6. GRAPHIC DECALS — BOTH RIGHT (+X) AND LEFT (-X) SIDES READ 100% FORWARD!
    alb_l = alb.copy()
    prm_l = prm.copy()

    # A) `POLICE` Anubian Dog Shield on White Gooseneck (`Y = -1.75, Z = 4.10`)
    px_sh, py_sh = side_pt(-1.75, 4.10)
    draw_police_shield_patrailer(alb,   prm,   px_sh, py_sh, rad=92, mirror_x=False)
    draw_police_shield_patrailer(alb_l, prm_l, px_sh, py_sh, rad=92, mirror_x=True)

    # B) Bordered Metallic `S.P.D` on White Mid-Rear Trailer Wall (`Y = +4.18, Z = 3.55`)
    px_sp, py_sp = side_pt(+4.18, 3.55)
    draw_spd_boxed(alb,   prm,   px_sp, py_sp, size=86, mirror_x=False)
    draw_spd_boxed(alb_l, prm_l, px_sp, py_sp, size=86, mirror_x=True)

    # C) Tall Stylized Numeral `'3'` on Rear White Corner Pillar (`Y = +6.92, Z = 3.92`)
    px_3, py_3 = side_pt(+6.92, 3.92)
    draw_sentai_three(alb,   prm,   px_3, py_3, h_px=215, fg=C_GOLD_OLIVE, outline=C_GOLD_DARK, mirror_x=False)
    draw_sentai_three(alb_l, prm_l, px_3, py_3, h_px=215, fg=C_GOLD_OLIVE, outline=C_GOLD_DARK, mirror_x=True)

    alb.save(os.path.join(PLATE_DIR, "plate_side_r_albedo.png"))
    alb_l.save(os.path.join(PLATE_DIR, "plate_side_l_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_side_r_prm.png"))
    prm_l.save(os.path.join(PLATE_DIR, "plate_side_l_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_side_emit.png"))


def gen_front_plates():
    W, H = 1024, 1024
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Lower Emerald-Green Tractor Front Bumper & Fenders (`Z < 2.25`)
    poly_fill(D, [fr_pt(-3.5, 0.0), fr_pt(+3.5, 0.0), fr_pt(+3.5, 2.26), fr_pt(-3.5, 2.26)], C_GREEN, P_GREEN)
    # Dark under-bumper valance (`Z < 1.25`)
    poly_fill(D, [fr_pt(-2.0, 0.0), fr_pt(+2.0, 0.0), fr_pt(+2.0, 1.24), fr_pt(-2.0, 1.24)], C_GREEN_DARK, P_GREEN)

    # 2. 6 HOLLOW CHROME UNDER-BUMPER PROJECTOR HEADLAMPS (`2x3` banks: X=±0.49, ±0.92, ±1.35, Z=0.96)!
    for sx in (-1.0, +1.0):
        for hx in (0.49, 0.92, 1.35):
            cx, cy = fr_pt(sx * hx, 0.96)
            ro = int(0.18 / 7.0 * W)
            ri = int(0.11 / 7.0 * W)
            D[0].ellipse([cx - ro, cy - ro, cx + ro, cy + ro], fill=C_CHROME, outline=C_BLACK, width=3)
            D[1].ellipse([cx - ro, cy - ro, cx + ro, cy + ro], fill=P_CHROME)
            D[0].ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=C_XENON)
            D[1].ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=P_LIGHT)
            D[2].ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=(238, 246, 255))

    # 3. Smoked-Black Wrap-Around Panoramic Cab Windshield Band (`Z in [2.26, 3.88]`)
    poly_fill(D, [fr_pt(-2.2, 2.26), fr_pt(+2.2, 2.26), fr_pt(+2.2, 3.88), fr_pt(-2.2, 3.88)], C_BLACK, P_WINDSHIELD)
    D[0].line([fr_pt(-2.2, 3.88), fr_pt(+2.2, 3.88)], fill=C_CHROME, width=8)
    D[1].line([fr_pt(-2.2, 3.88), fr_pt(+2.2, 3.88)], fill=P_CHROME, width=8)
    D[0].line([fr_pt(-2.2, 2.26), fr_pt(+2.2, 2.26)], fill=C_CHROME, width=8)
    D[1].line([fr_pt(-2.2, 2.26), fr_pt(+2.2, 2.26)], fill=P_CHROME, width=8)

    # 4. Tall 10-Louver Chrome Radiator Grille (`|X| < 1.12, Z in [2.26, 3.88]`, `TSD-PatTrailer.png`!)
    poly_fill(D, [fr_pt(-1.12, 2.26), fr_pt(+1.12, 2.26), fr_pt(+1.12, 3.88), fr_pt(-1.12, 3.88)], C_BLACK, P_CARBON)
    D[0].rectangle([fr_pt(-1.12, 3.88), fr_pt(+1.12, 2.26)], outline=C_CHROME, width=8)
    D[1].rectangle([fr_pt(-1.12, 3.88), fr_pt(+1.12, 2.26)], outline=P_CHROME, width=8)
    for k in range(10):
        gz = 2.38 + k * 0.148
        D[0].line([fr_pt(-1.04, gz), fr_pt(+1.04, gz)], fill=C_SILVER, width=5)
        D[1].line([fr_pt(-1.04, gz), fr_pt(+1.04, gz)], fill=P_CHROME, width=5)

    # 5. Dorsal Roof Scoop Smoked-Ruby Forward Lens (`|X| < 0.56, Z in [4.88, 5.32]`)
    poly_fill(D, [fr_pt(-0.62, 4.86), fr_pt(+0.62, 4.86), fr_pt(+0.56, 5.34), fr_pt(-0.56, 5.34)], C_SILVER, P_CHROME)
    poly_fill(D, [fr_pt(-0.48, 4.94), fr_pt(+0.48, 4.94), fr_pt(+0.42, 5.26), fr_pt(-0.42, 5.26)], C_VISOR_RED, P_GLASS, emi=(78, 8, 10))

    # 6. Rear Roof Crystal Ruby Patolamp visible towering above cab (`Z > 5.72`)!
    poly_fill(D, [fr_pt(-1.68, 5.72), fr_pt(+1.68, 5.72), fr_pt(+1.68, 6.65), fr_pt(-1.68, 6.65)], C_RUBY_DARK, P_GLASS, emi=(38, 1, 2))
    poly_fill(D, [fr_pt(-1.45, 5.84), fr_pt(+1.45, 5.84), fr_pt(+1.45, 6.46), fr_pt(-1.45, 6.46)], C_RUBY, P_GLASS, emi=(64, 3, 5))
    poly_fill(D, [fr_pt(-0.46, 5.72), fr_pt(+0.46, 5.72), fr_pt(+0.46, 6.65), fr_pt(-0.46, 6.65)], C_WHITE, P_WHITE, emi=(0, 0, 0))

    alb.save(os.path.join(PLATE_DIR, "plate_front_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_front_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_front_emit.png"))


def gen_rear_plates():
    W, H = 1024, 1024
    alb = Image.new("RGB", (W, H), C_WHITE)
    prm = Image.new("RGB", (W, H), P_WHITE)
    emi = Image.new("RGB", (W, H), (0, 0, 0))
    D = (ImageDraw.Draw(alb), ImageDraw.Draw(prm), ImageDraw.Draw(emi))

    # 1. Lower Emerald-Green Rear Armored Bumper (`Z < 2.68`) + Dark Under-Diffuser (`Z < 1.35`)
    poly_fill(D, [fr_pt(-3.5, 0.0), fr_pt(+3.5, 0.0), fr_pt(+3.5, 2.70), fr_pt(-3.5, 2.70)], C_GREEN, P_GREEN)
    poly_fill(D, [fr_pt(-2.2, 0.0), fr_pt(+2.2, 0.0), fr_pt(+2.2, 1.38), fr_pt(-2.2, 1.38)], C_CARBON, P_CARBON)

    # 2. Twin Recessed Crimson Brake Taillights strictly on rear bumper face (`|X| in [0.82..1.62], Z in [1.98..2.44]`)!
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.82, sx * 1.62])
        poly_fill(D, [fr_pt(x0, 1.96), fr_pt(x1, 1.96), fr_pt(x1, 2.46), fr_pt(x0, 2.46)], C_SILVER, P_CHROME)
        ix0, ix1 = sorted([sx * 0.89, sx * 1.55])
        poly_fill(D, [fr_pt(ix0, 2.02), fr_pt(ix1, 2.02), fr_pt(ix1, 2.40), fr_pt(ix0, 2.40)], C_TAIL_RED, P_LIGHT, emi=(228, 16, 18))

    # 3. Crisp Pearl-White Rear Cargo Doors with Center Seam, Horizontal Lock Bars & `S.P.D` Badge
    D[0].line([fr_pt(0.0, 2.72), fr_pt(0.0, 5.68)], fill=C_SEAM, width=6)
    D[0].rectangle([fr_pt(-1.82, 5.45), fr_pt(+1.82, 2.86)], outline=C_SEAM, width=5)
    # Brushed steel vertical cargo lock rods
    for rx in (-0.34, +0.34):
        D[0].line([fr_pt(rx, 2.90), fr_pt(rx, 5.40)], fill=C_SILVER, width=8)
        D[1].line([fr_pt(rx, 2.90), fr_pt(rx, 5.40)], fill=P_CHROME, width=8)
    # Crisp `S.P.D` on upper rear cargo bulkhead (`Z = 4.55`)
    cx_r, cy_r = fr_pt(0.0, 4.55)
    draw_spd_boxed(alb, prm, cx_r, cy_r, size=70, mirror_x=False)

    # 4. Rear Roof Crystal Ruby Patolamp Block (`Z > 5.72`) + White Center Arch
    poly_fill(D, [fr_pt(-1.72, 5.72), fr_pt(+1.72, 5.72), fr_pt(+1.72, 6.65), fr_pt(-1.72, 6.65)], C_RUBY_DARK, P_GLASS, emi=(38, 1, 2))
    poly_fill(D, [fr_pt(-1.55, 5.84), fr_pt(+1.55, 5.84), fr_pt(+1.55, 6.48), fr_pt(-1.55, 6.48)], C_RUBY, P_GLASS, emi=(64, 3, 5))
    for sx in (-1.0, +1.0):
        x0, x1 = sorted([sx * 0.62, sx * 1.44])
        poly_fill(D, [fr_pt(x0, 5.96), fr_pt(x1, 5.96), fr_pt(x1, 6.36), fr_pt(x0, 6.36)], C_RUBY_CORE, P_GLASS, emi=(135, 9, 10))
    poly_fill(D, [fr_pt(-0.46, 5.72), fr_pt(+0.46, 5.72), fr_pt(+0.46, 6.65), fr_pt(-0.46, 6.65)], C_WHITE, P_WHITE, emi=(0, 0, 0))

    alb.save(os.path.join(PLATE_DIR, "plate_rear_albedo.png"))
    prm.save(os.path.join(PLATE_DIR, "plate_rear_prm.png"))
    emi.save(os.path.join(PLATE_DIR, "plate_rear_emit.png"))


def gen_wheel_hub_textures():
    """Generate crisp 512x512 planar YZ Wheel Albedo & ORM maps (`TSD-PatTrailer.png` brushed-chrome convex
    dome hubcap with 4 crisp anti-aliased dark oval cooling holes + center hub boss + dark rubber tire!)."""
    import math
    S = 512
    # High-res 2x supersample (1024 -> 512 LANCZOS) for razor-sharp circular hubcap rim & 4 oval holes!
    W = S * 2
    cx = cy = W * 0.5
    R = W * 0.5
    alb = Image.new("RGB", (W, W), (22, 24, 28))       # Deep charcoal tire rubber
    orm = Image.new("RGB", (W, W), (240, 198, 6))      # AO=0.94, Rough=0.78, Met=0.02
    da = ImageDraw.Draw(alb)
    do = ImageDraw.Draw(orm)

    # Outer rubber sidewall ridge ring (`0.68..0.82 R`)
    r_sw = R * 0.78
    da.ellipse([cx - r_sw, cy - r_sw, cx + r_sw, cy + r_sw], outline=(34, 38, 44), width=10)

    # Crisp circular brushed-chrome convex dome hubcap (`r <= 0.65 R`) with dark bead lip
    r_lip = R * 0.66
    r_hub = R * 0.635
    da.ellipse([cx - r_lip, cy - r_lip, cx + r_lip, cy + r_lip], fill=(16, 18, 22))
    da.ellipse([cx - r_hub, cy - r_hub, cx + r_hub, cy + r_hub], fill=(212, 218, 226))
    do.ellipse([cx - r_hub, cy - r_hub, cx + r_hub, cy + r_hub], fill=(250, 42, 236))  # Rough=0.16, Met=0.93

    # Subtle machined concentric chrome highlight rings inside dome
    r_mid = R * 0.56
    da.ellipse([cx - r_mid, cy - r_mid, cx + r_mid, cy + r_mid], fill=(224, 230, 238))
    r_in = R * 0.23
    da.ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=(200, 208, 218), outline=(120, 128, 138), width=6)

    # 4 Razor-Sharp Oval Dark Cooling Holes at 45°, 135°, 225°, 315° (`TSD-PatTrailer.png` signature look!)
    for k in range(4):
        ang = math.radians(k * 90.0 + 45.0)
        hx = cx + math.cos(ang) * (R * 0.40)
        hy = cy + math.sin(ang) * (R * 0.40)
        hr = R * 0.112
        # Dark chrome bezel rim around each oval hole
        da.ellipse([hx - hr - 5, hy - hr - 5, hx + hr + 5, hy + hr + 5], fill=(92, 98, 108))
        da.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=(12, 14, 18))
        do.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=(90, 210, 20))  # Deep AO + matte dark brake cavity!

    out_dir = os.path.join(ROOT, "assets", "textures", "dekamachines", "baked_2k")
    os.makedirs(out_dir, exist_ok=True)
    alb.resize((S, S), Image.Resampling.LANCZOS).save(os.path.join(out_dir, "dm03_wheel_hub_alb.png"), optimize=True)
    orm.resize((S, S), Image.Resampling.LANCZOS).save(os.path.join(out_dir, "dm03_wheel_hub_orm.png"), optimize=True)


def main():
    gen_top_plates()
    gen_side_plates()
    gen_front_plates()
    gen_rear_plates()
    gen_wheel_hub_textures()
    print(f"GENERATED 2K PatRailer #03 Livery Projection Plates + 512px 4-Hole Wheel Hub -> {PLATE_DIR}")


if __name__ == "__main__":
    main()
