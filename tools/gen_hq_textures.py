#!/usr/bin/env python3
"""Generate museum-grade 2K architectural PBR textures & decals for DekaBase HQ
(Tokusou Sentai Dekaranger — Untransformed S.P.D. Earth Branch Headquarters, 68.0 m).

Textures generated into assets/textures/hq/:
  1. tex_hq_curtain_glass_albedo.png  (2048x2048) — Mirrored royal-sapphire skyscraper curtain-wall glass
                                                    with dark structural mullions, multi-story floor slabs & depth
  2. tex_hq_curtain_glass_orm.png     (1024x1024) — Packed ORM (R=AO, G=Roughness, B=Metallic)
  3. tex_hq_curtain_glass_emit.png    (1024x1024) — Night Alert / Patrol illuminated office window grid
  4. tex_hq_spd_shield_albedo.png     (1024x1024) — Arched chrome/silver S.P.D. Dog-Head Police Shield ('POLICE')
  5. tex_hq_spd_shield_orm.png        (1024x1024) — Brushed chrome/enamel ORM for nose emblem
  6. tex_hq_spd_wing_decal.png        (1024x512)  — Crisp white bold 'S.P.D' on jet-black wing faceplate
  7. tex_hq_spd_flank_stripe.png      (1024x512)  — Bold dark-gunmetal 'S.P.D' diagonal flank hull stencil (RGBA)
  8. tex_hq_rear_sole_albedo.png      (1024x2048) — Architectural molded panel relief for twin vertical rear plates
  9. tex_hq_rear_sole_bump.png        (1024x2048) — Crisp height/bump map for rear sole architectural panels
"""

import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "hq")
os.makedirs(OUT_DIR, exist_ok=True)


def load_font(size: int):
    for p in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-SemiBold.ttf"),
    ):
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def gen_curtain_glass():
    """2K mirrored royal-sapphire skyscraper curtain-wall glass matching Toei miniature q_tv_mini_01."""
    S = 2048
    alb = Image.new("RGB", (S, S), (10, 44, 128))
    orm = Image.new("RGB", (S, S), (255, 16, 175))  # AO=1.0, Rough=0.06, Metal=0.69
    emi = Image.new("RGB", (S, S), (0, 0, 0))

    da = ImageDraw.Draw(alb)
    do = ImageDraw.Draw(orm)
    de = ImageDraw.Draw(emi)

    rng = random.Random(20040215)  # Dekaranger premiere date!
    cols, rows = 8, 12
    cw = S / cols
    rh = S / rows

    # Paint individual mirrored glass panes with subtle multi-story architectural floor reflections
    for r in range(rows):
        y0, y1 = int(r * rh), int((r + 1) * rh)
        # Spandrel floor slab band at bottom 22% of each story
        sp_y = int(y0 + rh * 0.78)
        for c in range(cols):
            x0, x1 = int(c * cw), int((c + 1) * cw)
            # Subtle per-pane sky reflection variation
            dv = rng.randint(-6, 8)
            base_r = max(4, min(28, 10 + dv // 2))
            base_g = max(36, min(92, 58 + dv))
            base_b = max(125, min(205, 162 + dv * 2))
            da.rectangle([x0 + 6, y0 + 5, x1 - 6, sp_y], fill=(base_r, base_g, base_b))
            # Subtle upper sky reflection sheen inside top 35% of pane
            da.rectangle([x0 + 8, y0 + 7, x1 - 8, int(y0 + rh * 0.34)],
                         fill=(base_r + 10, base_g + 24, min(230, base_b + 30)))
            # Dark navy interior floor-slab spandrel
            da.rectangle([x0 + 6, sp_y, x1 - 6, y1 - 5], fill=(6, 18, 52))
            do.rectangle([x0 + 6, sp_y, x1 - 6, y1 - 5], fill=(210, 48, 130))

            # Night Mode illuminated office lights (~32% of panes lit warm-cyan / cool-white)
            if rng.random() < 0.34:
                is_warm = rng.random() < 0.25
                ec = (255, 225, 165) if is_warm else (155, 225, 255)
                inten = rng.uniform(0.45, 0.95)
                ec = tuple(int(v * inten) for v in ec)
                de.rectangle([x0 + 14, y0 + 14, x1 - 14, sp_y - 10], fill=ec)

    # Crisp metallic anodized vertical mullions + horizontal transom rails
    for c in range(cols + 1):
        xx = int(c * cw)
        bw = 10 if (c % 2 == 0) else 6
        da.rectangle([xx - bw, 0, xx + bw, S], fill=(16, 22, 34))
        da.rectangle([xx - bw // 2, 0, xx + bw // 2, S], fill=(95, 112, 136))
        do.rectangle([xx - bw, 0, xx + bw, S], fill=(175, 92, 205))
        de.rectangle([xx - bw, 0, xx + bw, S], fill=(0, 0, 0))

    for r in range(rows + 1):
        yy = int(r * rh)
        bh = 8 if (r % 2 == 0) else 5
        da.rectangle([0, yy - bh, S, yy + bh], fill=(12, 16, 26))
        do.rectangle([0, yy - bh, S, yy + bh], fill=(160, 105, 195))
        de.rectangle([0, yy - bh, S, yy + bh], fill=(0, 0, 0))

    alb.save(os.path.join(OUT_DIR, "tex_hq_curtain_glass_albedo.png"))
    orm.resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT_DIR, "tex_hq_curtain_glass_orm.png"))
    emi.filter(ImageFilter.GaussianBlur(1.5)).resize((1024, 1024), Image.LANCZOS).save(
        os.path.join(OUT_DIR, "tex_hq_curtain_glass_emit.png")
    )
    print("OK tex_hq_curtain_glass_{albedo,orm,emit}.png")


def gen_spd_shield():
    """Arched metallic silver/chrome S.P.D. Police Shield with black canine head (matching q_tv_mini_01!)."""
    S = 2048
    alb = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    orm = Image.new("RGB", (S, S), (255, 52, 235))  # AO=1, Rough=0.20, Metal=0.92
    da = ImageDraw.Draw(alb)
    do = ImageDraw.Draw(orm)
    cx, cy = S * 0.5, S * 0.5

    def shield_poly(sc=1.0):
        half = [
            (0.00, -0.46), (0.16, -0.445), (0.31, -0.405), (0.41, -0.345),
            (0.445, -0.25), (0.435, -0.05), (0.385, 0.14), (0.285, 0.30),
            (0.155, 0.415), (0.00, 0.475),
        ]
        r = [(cx + x * S * sc, cy + y * S * sc) for x, y in half]
        l = [(cx - x * S * sc, cy + y * S * sc) for x, y in reversed(half[1:-1])]
        return r + l

    # Outer gleaming chrome bezel -> dark recessed rim -> brushed silver field (Toei miniature exact palette!)
    da.polygon(shield_poly(0.97), fill=(220, 226, 234, 255))
    da.polygon(shield_poly(0.90), fill=(18, 22, 28, 255))
    da.polygon(shield_poly(0.84), fill=(176, 184, 194, 255))
    do.polygon(shield_poly(0.90), fill=(165, 85, 110))
    do.polygon(shield_poly(0.84), fill=(245, 58, 225))

    # Subtle sunburst rays across silver field
    for ang_deg in range(-65, 70, 13):
        rad = math.radians(ang_deg)
        x2 = cx + math.sin(rad) * S * 0.36
        y2 = cy + 0.05 * S - math.cos(rad) * S * 0.36
        da.line([(cx, cy + 0.08 * S), (x2, y2)], fill=(154, 162, 174, 255), width=8)

    # Top curved 'POLICE' banner (clean margin so all 6 letters sit crisply inside!)
    ban = [
        (cx - 0.30 * S, cy - 0.275 * S), (cx, cy - 0.335 * S), (cx + 0.30 * S, cy - 0.275 * S),
        (cx + 0.28 * S, cy - 0.165 * S), (cx, cy - 0.215 * S), (cx - 0.28 * S, cy - 0.165 * S),
    ]
    da.polygon(ban, fill=(18, 22, 28, 255))
    f_pol = load_font(int(S * 0.056))
    da.text((cx, cy - 0.258 * S), "POLICE", font=f_pol, fill=(236, 240, 246, 255), anchor="mm")

    # Iconic sharp geometric Anubian Dog-Head profile (facing viewer's left per q_tv_mini_01!)
    dog_pts = [
        (cx + 0.05 * S, cy + 0.32 * S),  # front throat
        (cx - 0.09 * S, cy + 0.14 * S),  # lower jaw back
        (cx - 0.26 * S, cy + 0.08 * S),  # lower jaw tip
        (cx - 0.31 * S, cy - 0.01 * S),  # nose tip
        (cx - 0.28 * S, cy - 0.08 * S),  # bridge of snout
        (cx - 0.12 * S, cy - 0.12 * S),  # brow
        (cx - 0.04 * S, cy - 0.20 * S),  # front ear base
        (cx + 0.05 * S, cy - 0.29 * S),  # front ear tip
        (cx + 0.10 * S, cy - 0.18 * S),  # between ears
        (cx + 0.17 * S, cy - 0.29 * S),  # rear ear tip
        (cx + 0.23 * S, cy - 0.13 * S),  # rear ear back
        (cx + 0.25 * S, cy + 0.04 * S),  # nape
        (cx + 0.21 * S, cy + 0.22 * S),  # lower neck back
        (cx + 0.14 * S, cy + 0.32 * S),  # neck base
    ]
    # Dark outline + charcoal-gunmetal silhouette + silver eye glint
    da.polygon(dog_pts, fill=(32, 36, 44, 255), outline=(235, 240, 246, 255), width=10)
    do.polygon(dog_pts, fill=(195, 76, 175))
    eye_pts = [
        (cx - 0.14 * S, cy - 0.06 * S),
        (cx - 0.04 * S, cy - 0.09 * S),
        (cx - 0.06 * S, cy - 0.02 * S),
        (cx - 0.15 * S, cy - 0.02 * S),
    ]
    da.polygon(eye_pts, fill=(238, 244, 250, 255))

    alb.resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT_DIR, "tex_hq_spd_shield_albedo.png"))
    orm.resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT_DIR, "tex_hq_spd_shield_orm.png"))
    print("OK tex_hq_spd_shield_{albedo,orm}.png")


def gen_spd_decals():
    """Crisp S.P.D signage textures for wing pods (huge bold white on pure obsidian black) and diagonal flank stencil."""
    # 1. Wing Pod front pure jet-black faceplate with HUGE bold wide white 'S.P.D' (matching q_tv_mini_01!)
    W, H = 1024, 512
    wing = Image.new("RGB", (W, H), (3, 4, 6))
    dw = ImageDraw.Draw(wing)
    dw.rectangle([10, 10, W - 10, H - 10], outline=(18, 22, 28), width=6)
    tmp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dt = ImageDraw.Draw(tmp)
    f = load_font(310)
    dt.text((W * 0.5, H * 0.50), "S.P.D", font=f, fill=(248, 250, 255, 255), anchor="mm")
    tmp_wide = tmp.resize((int(W * 1.06), int(H * 0.88)), Image.LANCZOS)
    ox = (W - tmp_wide.width) // 2
    oy = (H - tmp_wide.height) // 2
    wing.paste(tmp_wide, (ox, oy), tmp_wide)
    wing.save(os.path.join(OUT_DIR, "tex_hq_spd_wing_decal.png"))

    # 2. Diagonal flank crisp dark-charcoal/black 'S.P.D' stencil on pale-grey chamfered panel (crwl_008 exact!)
    flank = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    df = ImageDraw.Draw(flank)
    f2 = load_font(325)
    df.text((W * 0.5, H * 0.50), "S.P.D", font=f2, fill=(10, 13, 18, 255), anchor="mm")
    flank.save(os.path.join(OUT_DIR, "tex_hq_spd_flank_stripe.png"))

    # 3. Dedicated Pure Vertical-Mullion Royal-Cobalt Glass for lower flank window (crwl_008 exact!)
    G = 1024
    fg = Image.new("RGB", (G, G), (8, 38, 128))
    dfg = ImageDraw.Draw(fg)
    for c in range(10):
        x0 = int(c * G / 10)
        x1 = int((c + 1) * G / 10)
        dfg.rectangle([x0 + 5, 0, x1 - 5, G], fill=(10, 48, 152))
        dfg.rectangle([x0 + 6, 0, x1 - 6, int(G * 0.35)], fill=(18, 68, 178))
        dfg.rectangle([x0 - 4, 0, x0 + 4, G], fill=(138, 152, 168))
    fg.save(os.path.join(OUT_DIR, "tex_hq_flank_vert_glass.png"))
    print("OK tex_hq_spd_wing_decal.png, tex_hq_spd_flank_stripe.png & tex_hq_flank_vert_glass.png")


def gen_rear_sole_relief():
    """Architectural molded panel lines & structural ribs for the twin tall white rear plates (merc_b_04)."""
    W, H = 1024, 2048
    alb = Image.new("RGB", (W, H), (226, 232, 240))
    bmp = Image.new("L", (W, H), 165)
    da = ImageDraw.Draw(alb)
    db = ImageDraw.Draw(bmp)

    def groove_rect(x0, y0, x1, y1, w=10):
        da.rectangle([x0, y0, x1, y1], outline=(162, 170, 182), width=w)
        db.rectangle([x0, y0, x1, y1], outline=75, width=w)

    def raised_rect(x0, y0, x1, y1):
        da.rectangle([x0, y0, x1, y1], fill=(234, 239, 246), outline=(172, 180, 192), width=7)
        db.rectangle([x0, y0, x1, y1], fill=215, outline=85, width=7)

    # Outer chamfered perimeter
    groove_rect(36, 36, W - 36, H - 36, w=14)
    groove_rect(82, 82, W - 82, H - 82, w=8)

    # Upper & lower octagonal mechanical access hatches + circular bolt bosses (matching merc_b_04!)
    for y_off in (150, 1080):
        raised_rect(130, y_off, W - 130, y_off + 760)
        groove_rect(190, y_off + 70, W - 190, y_off + 690, w=8)
        # Central H-rib
        raised_rect(310, y_off + 190, W - 310, y_off + 570)
        da.line([(130, y_off + 380), (W - 130, y_off + 380)], fill=(158, 166, 178), width=10)
        db.line([(130, y_off + 380), (W - 130, y_off + 380)], fill=70, width=10)
        # Twin circular mechanical boss rings
        for cx_b in (260, W - 260):
            for cy_b in (y_off + 115, y_off + 645):
                da.ellipse([cx_b - 46, cy_b - 46, cx_b + 46, cy_b + 46], fill=(214, 220, 230), outline=(145, 152, 165), width=8)
                db.ellipse([cx_b - 46, cy_b - 46, cx_b + 46, cy_b + 46], fill=115, outline=55, width=8)
                da.ellipse([cx_b - 22, cy_b - 22, cx_b + 22, cy_b + 22], fill=(236, 240, 246), outline=(160, 168, 180), width=5)
                db.ellipse([cx_b - 22, cy_b - 22, cx_b + 22, cy_b + 22], fill=215, outline=85, width=5)

    # Center horizontal coupling joint
    da.rectangle([82, 955, W - 82, 1045], fill=(198, 206, 218), outline=(142, 150, 162), width=8)
    db.rectangle([82, 955, W - 82, 1045], fill=105, outline=55, width=8)

    alb.save(os.path.join(OUT_DIR, "tex_hq_rear_sole_albedo.png"))
    bmp.filter(ImageFilter.GaussianBlur(1.2)).save(os.path.join(OUT_DIR, "tex_hq_rear_sole_bump.png"))
    print("OK tex_hq_rear_sole_{albedo,bump}.png")


if __name__ == "__main__":
    gen_curtain_glass()
    gen_spd_shield()
    gen_spd_decals()
    gen_rear_sole_relief()
    print("ALL_HQ_TEXTURES_READY:", OUT_DIR)
