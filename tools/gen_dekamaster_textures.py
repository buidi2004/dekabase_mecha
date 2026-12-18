#!/usr/bin/env python3
"""Generate authentic Toei Dekaranger DekaMaster (#100) 2K PBR + Emblem Texture Atlas (Pass 11).
Pixel-calibrated against 1920x1080 film stills: dm_judge_003s/009s/016s/034s/054s, dm_vs100_060s/075s/110s.

Key Pass 11 Film-Accuracy Upgrades:
  - Authentic cool Metallic Steel-Ice-Blue armor + distinct glossy FRP Helmet Ice-Blue (zero Crayola cobalt!).
  - Deep Metallic Ruby-Crimson accents (zero orange shift!).
  - Charcoal-Graphite stretch undersuit (#202226) with subtle micro-weave grain (zero flat #000000 vinyl!).
  - Brushed Warm Titanium-Pewter gunmetal hardware & brushed metallic steel D-Sword Vega (zero chalk white, zero fake gold!).
  - Anti-blowout 2K forehead POLICE dog-shield crest, flush shoulder [S.P.D =] plate & sculpted gunmetal belt buckle.

Outputs in assets/textures/dekamaster/:
  - atlas_dekamaster_albedo.png (2048x2048 RGB, sRGB)
  - atlas_dekamaster_orm.png    (2048x2048 RGB, Non-Color: R=AO, G=Roughness, B=Metallic)
  - atlas_manifest.json         (exact Blender/glTF UV boxes [u0, v_bot, u1, v_top])
"""

import json
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "dekamaster")
os.makedirs(OUT_DIR, exist_ok=True)

FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def lin_to_srgb_u8(c: float) -> int:
    c = max(0.0, min(1.0, float(c)))
    s = 12.92 * c if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055
    return int(round(max(0.0, min(1.0, s)) * 255.0))


def lin_to_u8(v: float) -> int:
    return int(round(max(0.0, min(1.0, float(v))) * 255.0))


def pil_box_to_uv(px0, py0, px1, py1, w, h, pad_px=0.0):
    u0 = (px0 + pad_px) / w
    u1 = (px1 - pad_px) / w
    v_top = 1.0 - (py0 + pad_px) / h
    v_bot = 1.0 - (py1 - pad_px) / h
    return [round(u0, 6), round(v_bot, 6), round(u1, 6), round(v_top, 6)]


# Authentic Toei DekaMaster Film-Calibrated PBR Palette (ZERO Crayola blue, ZERO orange-red, ZERO fake gold!)
# name -> (linear_rgb, metallic, roughness, texture_style)
SWATCH_DEFS = [
    ("sky_blue_armor",      (0.195, 0.345, 0.495), 0.68, 0.26, "urethane"),  # Authentic Toei cool satin-metallic steel-cerulean body armor (dm_judge_054s/034s)
    ("spandex_black",       (0.0155, 0.0170, 0.0205), 0.00, 0.66, "weave"),  # Charcoal-graphite stretch fabric undersuit w/ micro-weave
    ("armor_black",         (0.0110, 0.0125, 0.0155), 0.18, 0.26, "satin"),  # Deep charcoal-black cuirass core, mouth grooves & sword collar
    ("leather_black",       (0.0095, 0.0108, 0.0135), 0.06, 0.42, "leather"),# Satin-matte black synthetic leather gloves, boots & holster
    ("silver_chrome",       (0.750, 0.785, 0.825), 0.94, 0.14, "brushed"),   # Brushed chrome '1' frame, glove armor plates, belt rails
    ("crimson_red",         (0.490, 0.012, 0.016), 0.24, 0.20, "enamel"),    # Rich glossy metallic ruby-crimson '00', collar, cuffs, belt, knees
    ("gunmetal_pad",        (0.155, 0.155, 0.160), 0.88, 0.34, "brushed"),   # Brushed warm titanium-pewter shoulder pods, elbow pads, buckle
    ("pale_blue_trim",      (0.560, 0.700, 0.835), 0.80, 0.20, "urethane"),  # Pale metallic steel-silver thigh piping & glove fingertip caps
]

EXTRA_SWATCHES = [
    # (name, box_px, linear_rgb, metallic, roughness, texture_style)
    ("helmet_ice_blue",     (24, 1848, 224, 2024),   (0.215, 0.365, 0.510), 0.72, 0.22, "frp"),     # Authentic Toei metallic pearl-FRP ice-steel-blue helmet shell (dm_judge_054s!)
    ("sword_silver_bright", (244, 1848, 444, 2024),  (0.935, 0.955, 0.985), 0.86, 0.12, "brushed"), # Gleaming bright mirror-chrome Anubis dog head, wing & central fuller!
    ("sword_blade_steel",   (464, 1848, 664, 2024),  (0.248, 0.295, 0.438), 0.92, 0.20, "brushed"), # Cool metallic slate-blue-steel blade & pommel (user photo!)
    ("sword_crimson",       (684, 1848, 884, 2024),  (0.540, 0.014, 0.018), 0.44, 0.18, "enamel"),  # Deep metallic ruby-crimson blade frame, ribbed mouth & trigger!
    ("sword_steel_dark",    (904, 1848, 1104, 2024), (0.145, 0.160, 0.190), 0.88, 0.30, "brushed"), # Dark machined spine teeth & recessed brow crease
    ("sword_gold_accent",   (1124, 1848, 1264, 2024),(0.780, 0.810, 0.850), 0.95, 0.14, "brushed"), # Legacy alias -> mirror chrome (0 fake yellow gold!)
]


def paint_textured_swatch(alb_arr, orm_arr, x0, y0, x1, y1, lin_rgb, met, rough, style):
    h, w = y1 - y0, x1 - x0
    base_rgb = np.array([lin_to_srgb_u8(c) for c in lin_rgb], dtype=np.float32)
    base_r = float(rough) * 255.0
    base_m = float(met) * 255.0

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    alb_tile = np.broadcast_to(base_rgb[None, None, :], (h, w, 3)).copy()
    ao_tile = np.full((h, w), 255.0, dtype=np.float32)
    r_tile = np.full((h, w), base_r, dtype=np.float32)
    m_tile = np.full((h, w), base_m, dtype=np.float32)

    if style == "weave":
        # Subtle athletic twill weave (diagonal fine ribs + gentle micro-sheen variation)
        w1 = np.sin((xx + yy) * (2.0 * math.pi / 4.0))
        w2 = np.sin((xx - yy) * (2.0 * math.pi / 4.0))
        pat = 0.55 * w1 + 0.45 * w2
        alb_tile += pat[:, :, None] * 2.2
        r_tile += pat * 7.0
        ao_tile -= np.maximum(0.0, -pat) * 6.0
    elif style == "leather":
        # Fine synthetic pebble grain (deterministic trig hash)
        g = np.sin(xx * 0.73 + np.cos(yy * 0.91) * 2.1) * np.cos(yy * 0.67 + np.sin(xx * 0.83) * 1.9)
        alb_tile += g[:, :, None] * 1.8
        r_tile += g * 9.0
        ao_tile -= np.maximum(0.0, -g) * 5.0
    elif style == "brushed":
        # Fine directional brushed metal streaks
        s1 = np.sin(yy * 1.35 + np.sin(xx * 0.04) * 3.0) + 0.5 * np.sin(yy * 3.1)
        alb_tile += s1[:, :, None] * 3.2
        r_tile += s1 * 5.5
    elif style == "urethane":
        # Ultra-subtle metallic pearl micro-flake
        fl = np.sin(xx * 1.7 + yy * 2.3) * np.cos(xx * 2.9 - yy * 1.1)
        alb_tile += fl[:, :, None] * 1.4
        r_tile += fl * 3.0

    alb_arr[y0:y1, x0:x1, :] = np.clip(alb_tile, 0, 255).astype(np.uint8)
    orm_arr[y0:y1, x0:x1, 0] = np.clip(ao_tile, 210, 255).astype(np.uint8)
    orm_arr[y0:y1, x0:x1, 1] = np.clip(r_tile, 12, 245).astype(np.uint8)
    orm_arr[y0:y1, x0:x1, 2] = np.clip(m_tile, 0, 255).astype(np.uint8)


def draw_forehead_badge(alb_img, orm_img, box):
    """Draw 1:1 Toei S.P.D. Guard-Dog forehead shield crest (dm_judge_054s / ref_helmet_closeup):
    Double-beveled brushed silver shield rim, curved pewter POLICE arch, deep black interior,
    and razor-sharp solid geometric chrome Doberman/Anubian silhouette (ZERO cartoon dark eye hole!).
    """
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    bg_srgb = tuple(lin_to_srgb_u8(c) for c in (0.215, 0.365, 0.510))
    tile = Image.new("RGB", (w, h), bg_srgb)
    orm_t = Image.new("RGB", (w, h), (255, lin_to_u8(0.24), lin_to_u8(0.72)))
    d = ImageDraw.Draw(tile)
    do = ImageDraw.Draw(orm_t)

    cx = w // 2
    shield_out = [
        (cx, int(h * 0.03)),
        (int(w * 0.74), int(h * 0.07)),
        (int(w * 0.91), int(h * 0.17)),
        (int(w * 0.93), int(h * 0.40)),
        (int(w * 0.84), int(h * 0.65)),
        (int(w * 0.67), int(h * 0.85)),
        (cx, int(h * 0.97)),
        (int(w * 0.33), int(h * 0.85)),
        (int(w * 0.16), int(h * 0.65)),
        (int(w * 0.07), int(h * 0.40)),
        (int(w * 0.09), int(h * 0.17)),
        (int(w * 0.26), int(h * 0.07)),
    ]
    # Brushed satin silver outer bezel (anti-blowout 196..206 sRGB, R=0.28)
    d.polygon(shield_out, fill=(198, 206, 214))
    do.polygon(shield_out, fill=(255, lin_to_u8(0.28), lin_to_u8(0.86)))

    # Crisp dark bevel channel separating rim from inner shield field
    shield_mid = [
        (cx, int(h * 0.085)),
        (int(w * 0.70), int(h * 0.12)),
        (int(w * 0.85), int(h * 0.21)),
        (int(w * 0.86), int(h * 0.41)),
        (int(w * 0.78), int(h * 0.63)),
        (int(w * 0.63), int(h * 0.80)),
        (cx, int(h * 0.91)),
        (int(w * 0.37), int(h * 0.80)),
        (int(w * 0.22), int(h * 0.63)),
        (int(w * 0.14), int(h * 0.41)),
        (int(w * 0.15), int(h * 0.21)),
        (int(w * 0.30), int(h * 0.12)),
    ]
    d.polygon(shield_mid, fill=(18, 20, 24))
    do.polygon(shield_mid, fill=(255, lin_to_u8(0.30), lin_to_u8(0.20)))

    # Subtle metallic-slate arched POLICE banner (matching dm_judge_054s muted pewter header!)
    banner = [
        (int(w * 0.17), int(h * 0.25)),
        (int(w * 0.34), int(h * 0.15)),
        (cx, int(h * 0.125)),
        (int(w * 0.66), int(h * 0.15)),
        (int(w * 0.83), int(h * 0.25)),
        (int(w * 0.79), int(h * 0.34)),
        (cx, int(h * 0.275)),
        (int(w * 0.21), int(h * 0.34)),
    ]
    d.polygon(banner, fill=(172, 180, 190))
    do.polygon(banner, fill=(255, lin_to_u8(0.34), lin_to_u8(0.76)))
    try:
        f_pol = ImageFont.truetype(FONT_BOLD, int(h * 0.084))
    except Exception:
        f_pol = ImageFont.load_default()
    tb = d.textbbox((0, 0), "POLICE", font=f_pol)
    tw, _ = tb[2] - tb[0], tb[3] - tb[1]
    d.text((cx - tw // 2 - tb[0], int(h * 0.160) - tb[1]), "POLICE", fill=(16, 18, 22), font=f_pol)

    # Iconic solid geometric chrome S.P.D. Doberman/Anubian guard-dog silhouette (dm_judge_054s 1:1, NO black triangle eye!)
    dog_poly = [
        (int(w * 0.50), int(h * 0.29)),  # sharp forward-leaning triangular ear tip
        (int(w * 0.67), int(h * 0.42)),  # clean diagonal rear skull/ear edge
        (int(w * 0.80), int(h * 0.56)),  # sweeping upper back of neck
        (int(w * 0.68), int(h * 0.77)),  # lower rear neck tapering to shield rim
        (int(w * 0.50), int(h * 0.89)),  # crisp shield-tip neck base
        (int(w * 0.44), int(h * 0.75)),  # clean throat sweep
        (int(w * 0.42), int(h * 0.64)),  # angular under-jaw corner
        (int(w * 0.21), int(h * 0.63)),  # crisp straight lower muzzle
        (int(w * 0.17), int(h * 0.55)),  # squared-off canine snout tip
        (int(w * 0.38), int(h * 0.43)),  # straight sloped nasal bridge
        (int(w * 0.43), int(h * 0.36)),  # crisp brow stop up into ear
    ]
    d.polygon(dog_poly, fill=(214, 222, 232))
    do.polygon(dog_poly, fill=(255, lin_to_u8(0.24), lin_to_u8(0.88)))

    alb_img.paste(tile, (x0, y0))
    orm_img.paste(orm_t, (x0, y0))


def draw_shoulder_spd_plate(alb_img, orm_img, box):
    """Draw right-shoulder [S.P.D =] satin-black nameplate w/ crisp silver letters & amber status bars."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    tile = Image.new("RGB", (w, h), (16, 18, 22))
    orm_t = Image.new("RGB", (w, h), (255, lin_to_u8(0.38), lin_to_u8(0.14)))
    d = ImageDraw.Draw(tile)
    do = ImageDraw.Draw(orm_t)

    d.rectangle([10, 10, w - 11, h - 11], outline=(192, 202, 212), width=8)
    do.rectangle([10, 10, w - 11, h - 11], outline=(255, lin_to_u8(0.22), lin_to_u8(0.88)), width=8)

    try:
        font = ImageFont.truetype(FONT_BOLD, int(h * 0.56))
    except Exception:
        font = ImageFont.load_default()
    d.text((int(w * 0.08), int(h * 0.19)), "S.P.D", fill=(224, 232, 240), font=font)
    bx0, bx1 = int(w * 0.78), int(w * 0.92)
    d.rectangle([bx0, int(h * 0.28), bx1, int(h * 0.44)], fill=(228, 142, 28))
    d.rectangle([bx0, int(h * 0.54), bx1, int(h * 0.70)], fill=(228, 142, 28))

    alb_img.paste(tile, (x0, y0))
    orm_img.paste(orm_t, (x0, y0))


def draw_belt_buckle(alb_img, orm_img, box):
    """Draw sculpted octagonal gunmetal/silver S.P.D. commander belt buckle (dm_judge_034s / 003s)."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    tile = Image.new("RGB", (w, h), (78, 82, 88))
    orm_t = Image.new("RGB", (w, h), (255, lin_to_u8(0.32), lin_to_u8(0.86)))
    d = ImageDraw.Draw(tile)
    do = ImageDraw.Draw(orm_t)

    # Outer beveled silver-pewter frame
    d.rectangle([14, 14, w - 15, h - 15], fill=(176, 184, 194), outline=(104, 110, 118), width=8)
    do.rectangle([14, 14, w - 15, h - 15], fill=(255, lin_to_u8(0.24), lin_to_u8(0.90)))
    # Recessed dark gunmetal center cavity
    d.rectangle([48, 40, w - 49, h - 41], fill=(28, 32, 38))
    do.rectangle([48, 40, w - 49, h - 41], fill=(230, lin_to_u8(0.36), lin_to_u8(0.50)))
    # Crisp ruby-crimson accent bar + S.P.D emblem text
    d.rectangle([74, int(h * 0.32), int(w * 0.30), int(h * 0.68)], fill=(182, 20, 26))
    try:
        font = ImageFont.truetype(FONT_BOLD, int(h * 0.34))
    except Exception:
        font = ImageFont.load_default()
    d.text((int(w * 0.35), int(h * 0.31)), "S.P.D", fill=(216, 224, 232), font=font)

    alb_img.paste(tile, (x0, y0))
    orm_img.paste(orm_t, (x0, y0))


def draw_master_license_screen(alb_img, orm_img, box):
    """Draw authentic DekaMaster Master License inner Judgement O (Green) / X (Red) LED screen & #100 keypad."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    tile = Image.new("RGB", (w, h), (16, 20, 28))
    orm_t = Image.new("RGB", (w, h), (255, lin_to_u8(0.24), lin_to_u8(0.35)))
    d = ImageDraw.Draw(tile)
    do = ImageDraw.Draw(orm_t)
    d.rectangle([4, 4, w - 5, h - 5], outline=(196, 206, 218), width=5)
    do.rectangle([4, 4, w - 5, h - 5], outline=(255, lin_to_u8(0.18), lin_to_u8(0.92)), width=5)
    ox, oy, orad = int(w * 0.25), int(h * 0.44), int(h * 0.24)
    d.rectangle([14, 14, int(w * 0.48), int(h * 0.74)], fill=(10, 38, 28), outline=(46, 232, 148), width=3)
    d.ellipse([ox - orad, oy - orad, ox + orad, oy + orad], outline=(62, 255, 168), width=8)
    rx, ry, rrad = int(w * 0.74), int(h * 0.44), int(h * 0.22)
    d.rectangle([int(w * 0.52), 14, w - 15, int(h * 0.74)], fill=(48, 12, 16), outline=(255, 58, 48), width=3)
    d.line([(rx - rrad, ry - rrad), (rx + rrad, ry + rrad)], fill=(255, 76, 62), width=9)
    d.line([(rx + rrad, ry - rrad), (rx - rrad, ry + rrad)], fill=(255, 76, 62), width=9)
    d.rectangle([14, int(h * 0.78), w - 15, h - 12], fill=(42, 48, 58))
    try:
        f_sm = ImageFont.truetype(FONT_BOLD, max(12, int(h * 0.14)))
    except Exception:
        f_sm = ImageFont.load_default()
    d.text((int(w * 0.12), int(h * 0.79)), "S.P.D. #100  JUDGEMENT", fill=(215, 228, 240), font=f_sm)
    alb_img.paste(tile, (x0, y0))
    orm_img.paste(orm_t, (x0, y0))


def draw_master_license_cover(alb_img, orm_img, box):
    """Draw authentic DekaMaster black-titanium & chrome outer Master License cover w/ S.P.D. #100 shield badge."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    tile = Image.new("RGB", (w, h), (26, 30, 38))
    orm_t = Image.new("RGB", (w, h), (255, lin_to_u8(0.28), lin_to_u8(0.86)))
    d = ImageDraw.Draw(tile)
    do = ImageDraw.Draw(orm_t)
    d.rectangle([6, 6, w - 7, h - 7], outline=(198, 208, 220), width=6)
    do.rectangle([6, 6, w - 7, h - 7], outline=(255, lin_to_u8(0.18), lin_to_u8(0.94)), width=6)
    cx, cy = w // 2, h // 2
    sh = [(cx, 18), (cx + 48, 32), (cx + 54, cy + 12), (cx + 28, h - 22), (cx, h - 14),
          (cx - 28, h - 22), (cx - 54, cy + 12), (cx - 48, 32)]
    d.polygon(sh, fill=(212, 220, 230), outline=(14, 16, 22))
    d.rectangle([18, cy - 10, cx - 60, cy + 10], fill=(192, 22, 28))
    d.rectangle([cx + 60, cy - 10, w - 19, cy + 10], fill=(192, 22, 28))
    try:
        f_m = ImageFont.truetype(FONT_BOLD, max(14, int(h * 0.22)))
    except Exception:
        f_m = ImageFont.load_default()
    d.text((cx - 34, cy - 20), "100", fill=(16, 20, 28), font=f_m)
    alb_img.paste(tile, (x0, y0))
    orm_img.paste(orm_t, (x0, y0))


def draw_dsword_grip_panel(alb_img, orm_img, box):
    """Draw authentic D-Sword Vega jet-black grip side panel w/ bold raised chrome S.P.D. tech embossing & crimson notch (ref_dsword_vega_user.jpg!)."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    tile = Image.new("RGB", (w, h), (12, 13, 16))
    orm_t = Image.new("RGB", (w, h), (255, lin_to_u8(0.34), lin_to_u8(0.14)))
    d = ImageDraw.Draw(tile)
    do = ImageDraw.Draw(orm_t)
    # Recessed dark bevel border
    d.rectangle([2, 2, w - 3, h - 3], outline=(52, 56, 64), width=2)
    # Top (guard-side) 3 bold chrome horizontal ladder bars (exact photo match!)
    for idx_b in range(3):
        yy = int(h * (0.04 + idx_b * 0.068))
        bh = max(5, int(h * 0.040))
        d.rectangle([int(w * 0.14), yy, int(w * 0.86), yy + bh], fill=(242, 246, 252))
        do.rectangle([int(w * 0.14), yy, int(w * 0.86), yy + bh], fill=(255, lin_to_u8(0.12), lin_to_u8(0.88)))
    # Crisp ruby-crimson mechanical accent square below ladder bars
    d.rectangle([int(w * 0.36), int(h * 0.25), int(w * 0.72), int(h * 0.305)], fill=(210, 20, 26))
    do.rectangle([int(w * 0.36), int(h * 0.25), int(w * 0.72), int(h * 0.305)], fill=(255, lin_to_u8(0.18), lin_to_u8(0.38)))
    # Bold vertical metallic-silver stylized 'S P D' embossed tech plate blocks down lower grip!
    try:
        f_g = ImageFont.truetype(FONT_BOLD, max(16, int(w * 0.68)))
    except Exception:
        f_g = ImageFont.load_default()
    for ci, ch in enumerate(("S", "P", "D", "1", "0", "0")):
        cy = int(h * (0.34 + ci * 0.104))
        ch_h = max(8, int(h * 0.084))
        d.rectangle([int(w * 0.12), cy, int(w * 0.88), cy + ch_h], fill=(20, 22, 28), outline=(228, 234, 244), width=3)
        do.rectangle([int(w * 0.12), cy, int(w * 0.88), cy + ch_h], fill=(255, lin_to_u8(0.14), lin_to_u8(0.86)))
        tb = d.textbbox((0, 0), ch, font=f_g)
        tw, th = tb[2] - tb[0], tb[3] - tb[1]
        d.text((w // 2 - tw // 2 - tb[0], cy + (ch_h - th) // 2 - tb[1]), ch, fill=(244, 248, 254), font=f_g)
    alb_img.paste(tile, (x0, y0))
    orm_img.paste(orm_t, (x0, y0))


def main():
    W, H = 2048, 2048
    alb_arr = np.full((H, W, 3), 24, dtype=np.uint8)
    orm_arr = np.zeros((H, W, 3), dtype=np.uint8)
    orm_arr[:, :, 0] = 255
    orm_arr[:, :, 1] = lin_to_u8(0.35)
    orm_arr[:, :, 2] = lin_to_u8(0.25)

    manifest = {}

    # Top half (Y: 0..1024): 4x2 grid of 512x512 textured PBR swatches (40px gutter -> zero mip bleed!)
    cw, ch = 512, 512
    for idx, (sname, lin_rgb, met, rough, style) in enumerate(SWATCH_DEFS):
        r_i, c_i = divmod(idx, 4)
        x0, y0 = c_i * cw, r_i * ch
        x1, y1 = x0 + cw, y0 + ch
        paint_textured_swatch(alb_arr, orm_arr, x0, y0, x1, y1, lin_rgb, met, rough, style)
        manifest[sname] = {"mode": "swatch", "uv": pil_box_to_uv(x0, y0, x1, y1, W, H, pad_px=40.0)}

    # Extra dedicated swatches in bottom strip (Y: 1848..2024)
    for sname, (x0, y0, x1, y1), lin_rgb, met, rough, style in EXTRA_SWATCHES:
        paint_textured_swatch(alb_arr, orm_arr, x0, y0, x1, y1, lin_rgb, met, rough, style)
        manifest[sname] = {"mode": "swatch", "uv": pil_box_to_uv(x0, y0, x1, y1, W, H, pad_px=16.0)}

    alb = Image.fromarray(alb_arr, mode="RGB")
    orm = Image.fromarray(orm_arr, mode="RGB")

    # Middle-lower half (Y: 1024..1824): Crisp 2K badges & nameplates!
    b_crest = (32, 1056, 800, 1824)
    draw_forehead_badge(alb, orm, b_crest)
    manifest["decal_forehead_crest"] = {"mode": "rect", "uv": pil_box_to_uv(*b_crest, W, H, pad_px=4.0)}

    b_spd = (864, 1072, 1984, 1432)
    draw_shoulder_spd_plate(alb, orm, b_spd)
    manifest["decal_shoulder_spd"] = {"mode": "rect", "uv": pil_box_to_uv(*b_spd, W, H, pad_px=4.0)}

    b_belt = (864, 1468, 1984, 1824)
    draw_belt_buckle(alb, orm, b_belt)
    manifest["decal_belt_buckle"] = {"mode": "rect", "uv": pil_box_to_uv(*b_belt, W, H, pad_px=4.0)}

    b_lic_scr = (1284, 1848, 1584, 2024)
    draw_master_license_screen(alb, orm, b_lic_scr)
    manifest["decal_master_license_screen"] = {"mode": "rect", "uv": pil_box_to_uv(*b_lic_scr, W, H, pad_px=4.0)}

    b_lic_cov = (1600, 1848, 1900, 2024)
    draw_master_license_cover(alb, orm, b_lic_cov)
    manifest["decal_master_license_cover"] = {"mode": "rect", "uv": pil_box_to_uv(*b_lic_cov, W, H, pad_px=4.0)}

    b_sw_grip = (1916, 1848, 2036, 2024)
    draw_dsword_grip_panel(alb, orm, b_sw_grip)
    manifest["decal_dsword_grip"] = {"mode": "rect", "uv": pil_box_to_uv(*b_sw_grip, W, H, pad_px=2.0)}

    p_alb = os.path.join(OUT_DIR, "atlas_dekamaster_albedo.png")
    p_orm = os.path.join(OUT_DIR, "atlas_dekamaster_orm.png")
    alb.save(p_alb, optimize=True)
    orm.save(p_orm, optimize=True)

    with open(os.path.join(OUT_DIR, "atlas_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    print(
        f"DEKAMASTER_ATLAS_P11_OK: albedo={os.path.getsize(p_alb)/1024:.1f} KB, "
        f"orm={os.path.getsize(p_orm)/1024:.1f} KB (2048x2048, {len(manifest)} entries)"
    )


if __name__ == "__main__":
    main()
