#!/usr/bin/env python3
"""Generate crisp 2K film-accurate textures for the Tokusou Sentai Dekaranger
PatStriker #01 / Dekaranger Robo (45m) Cockpit, calibrated from official 2004 Toei TV
frames in references/dekaranger_robo_cockpit/PatStriker_Cockpit.png.

Outputs in assets/textures/dekaranger_cockpit/:
  - tex_transom_1_red.png        (1024x1024 RGB)  : Glowing crimson #1 PatStriker plaque
  - tex_transom_wing_L.png       (1024x512  RGB)  : Left angled telemetry wing ('A' + 6-hex + scope)
  - tex_transom_wing_R.png       (1024x512  RGB)  : Right angled telemetry wing (6-hex + grid + 'A')
  - tex_soffit_telemetry.png     (1024x512  RGB)  : Sloped ceiling PatStriker schematic + purple wave
  - tex_spd_hood_cowl.png        (1024x512  RGB)  : Matte charcoal binnacle hood with bold 'S.P.D ★'
  - tex_console_patstriker.png   (1024x512  RGB)  : Angled side console PatStriker diagnostic screen
  - tex_console_5squad_link.png  (1024x512  RGB)  : 5-DekaMachine Combiner Squad Link Monitor
  - tex_radar_green_crt.png      (512x512   RGB)  : Recessed green phosphor tactical radar CRT
  - tex_police_hex_red.png       (1024x1024 RGBA) : Translucent crimson hex plate + POLICE dog crest
"""

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "dekaranger_cockpit")
CREST_SRC = os.path.join(ROOT, "assets", "textures", "cockpit", "tex_spd_police_crest.png")
os.makedirs(OUT_DIR, exist_ok=True)


def load_font(size: int, bold: bool = True):
    cands = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-SemiBold.ttf"),
    ] if bold else [
        os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-Medium.ttf"),
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for p in cands:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def draw_hex(d: ImageDraw.ImageDraw, cx: float, cy: float, r: float, fill, outline=None, width=2, flat=True):
    pts = []
    off = 0.0 if flat else 30.0
    for i in range(6):
        a = math.radians(off + i * 60.0)
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    d.polygon(pts, fill=fill, outline=outline)
    if outline and width > 1:
        d.line(pts + [pts[0]], fill=outline, width=width)


def draw_warning_triangle_a(d: ImageDraw.ImageDraw, cx: float, cy: float, w: float, h: float):
    # Iconic Toei red wireframe warning triangle with internal 'A' crossbar bars
    top = (cx, cy - h * 0.5)
    bl = (cx - w * 0.5, cy + h * 0.5)
    br = (cx + w * 0.5, cy + h * 0.5)
    d.polygon([top, br, bl], fill=(165, 16, 26), outline=(255, 225, 225))
    d.line([top, br, bl, top], fill=(235, 240, 246), width=5)
    # Inner dark triangle cutout
    itop = (cx, cy - h * 0.28)
    ibl = (cx - w * 0.30, cy + h * 0.36)
    ibr = (cx + w * 0.30, cy + h * 0.36)
    d.polygon([itop, ibr, ibl], fill=(42, 46, 52), outline=(225, 34, 46))
    # Horizontal crimson A-bar + vertical notches
    d.rectangle([cx - w * 0.22, cy + h * 0.04, cx + w * 0.22, cy + h * 0.14], fill=(235, 42, 52))
    d.rectangle([cx - w * 0.14, cy + h * 0.22, cx + w * 0.14, cy + h * 0.28], fill=(235, 238, 244))


def gen_transom_1_red():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    nx = (xx - S * 0.5) / (S * 0.5)
    ny = (yy - S * 0.5) / (S * 0.5)
    rad = np.sqrt(nx * nx + ny * ny)
    glow = np.clip(1.0 - 0.38 * rad, 0.45, 1.0)
    arr = np.zeros((S, S, 3), dtype=np.uint8)
    arr[:, :, 0] = np.clip(226 * glow + 18, 0, 255).astype(np.uint8)
    arr[:, :, 1] = np.clip(24 * glow, 0, 255).astype(np.uint8)
    arr[:, :, 2] = np.clip(38 * glow, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, "RGB")
    d = ImageDraw.Draw(img)

    # Subtle outer metallic frame bezel
    d.rectangle([0, 0, S - 1, S - 1], outline=(82, 88, 96), width=26)
    d.rectangle([24, 24, S - 25, S - 25], outline=(255, 110, 125), width=6)

    # Exact Tokusou Sentai Dekaranger stylized angular white numeral "1" (sharp angled top wing + vertical pillar)
    poly_1 = [
        (S * 0.505, S * 0.135),  # top right apex
        (S * 0.595, S * 0.135),  # top right corner
        (S * 0.595, S * 0.875),  # bottom right
        (S * 0.495, S * 0.875),  # bottom left
        (S * 0.495, S * 0.440),  # inner shaft notch
        (S * 0.360, S * 0.440),  # left wing bottom-left corner
        (S * 0.360, S * 0.350),  # left wing outer nose
    ]
    # Soft white bloom behind '1'
    bloom = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bloom)
    bd.polygon(poly_1, fill=(255, 220, 225, 190))
    bloom = bloom.filter(ImageFilter.GaussianBlur(18))
    img = Image.alpha_composite(img.convert("RGBA"), bloom).convert("RGB")
    d = ImageDraw.Draw(img)
    d.polygon(poly_1, fill=(250, 252, 255))
    img.save(os.path.join(OUT_DIR, "tex_transom_1_red.png"), optimize=True)
    print("  [TEX] tex_transom_1_red.png")


def gen_transom_wings():
    W, H = 1024, 512

    # --- LEFT WING (PatStriker_Cockpit.png top-left panel) ---
    imgL = Image.new("RGB", (W, H), (118, 125, 134))
    d = ImageDraw.Draw(imgL)
    d.rectangle([8, 8, W - 9, H - 9], outline=(58, 64, 72), width=14)
    # Far-left red warning triangle 'A'
    draw_warning_triangle_a(d, 175, 275, 220, 340)
    # Top 6-hexagon diagnostic color cluster
    hex_cols = [
        (370, 96, (242, 218, 38)),
        (468, 96, (175, 232, 62)),
        (566, 96, (218, 226, 234)),
        (664, 96, (214, 222, 230)),
        (762, 96, (44, 206, 172)),
        (860, 96, (230, 42, 72)),
    ]
    for hx, hy, hc in hex_cols:
        draw_hex(d, hx, hy, 44, hc, outline=(36, 42, 50), width=4)
    # Horizontal cyan/blue telemetry status rail
    d.rectangle([332, 162, 932, 222], fill=(26, 36, 48), outline=(145, 212, 238), width=4)
    d.rectangle([348, 178, 720, 206], fill=(56, 176, 238))
    d.rectangle([736, 178, 916, 206], fill=(238, 62, 74))
    # Lower dual screens: left dark tactical graph + right white-cyan sine oscilloscope
    d.rectangle([332, 248, 640, 456], fill=(22, 34, 44), outline=(196, 210, 224), width=5)
    for gx in range(360, 635, 36):
        d.line([(gx, 254), (gx, 450)], fill=(38, 84, 102), width=2)
    for gy in range(278, 450, 34):
        d.line([(338, gy), (634, gy)], fill=(38, 84, 102), width=2)
    pts_g = [(350 + i * 24, 385 - int(math.sin(i * 0.55) * 48 + i * 3)) for i in range(12)]
    d.line(pts_g, fill=(132, 248, 255), width=5)

    d.rectangle([664, 248, 932, 456], fill=(22, 30, 38), outline=(218, 226, 236), width=5)
    pts_w = [(678 + i * 16, 336 + int(math.sin(i * 1.35) * 58)) for i in range(16)]
    d.line(pts_w, fill=(238, 250, 255), width=5)
    d.rectangle([680, 412, 914, 438], fill=(64, 234, 152))
    imgL.save(os.path.join(OUT_DIR, "tex_transom_wing_L.png"), optimize=True)

    # --- RIGHT WING (PatStriker_Cockpit.png top-right panel) ---
    imgR = Image.new("RGB", (W, H), (118, 125, 134))
    d = ImageDraw.Draw(imgR)
    d.rectangle([8, 8, W - 9, H - 9], outline=(58, 64, 72), width=14)
    # Far-right red warning triangle 'A'
    draw_warning_triangle_a(d, W - 175, 275, 220, 340)
    # Top 6-hexagon cluster (yellow, red, blue, magenta, green, cyan)
    hex_cols_r = [
        (164, 96, (242, 204, 34)),
        (262, 96, (238, 48, 62)),
        (360, 96, (48, 156, 246)),
        (458, 96, (226, 76, 184)),
        (556, 96, (68, 226, 108)),
        (654, 96, (72, 214, 236)),
    ]
    for hx, hy, hc in hex_cols_r:
        draw_hex(d, hx, hy, 44, hc, outline=(36, 42, 50), width=4)
    # Mid dual bar sliders
    d.rectangle([92, 162, 692, 222], fill=(26, 38, 52), outline=(92, 198, 244), width=4)
    d.rectangle([108, 174, 676, 192], fill=(62, 192, 250))
    d.rectangle([108, 198, 520, 212], fill=(240, 196, 52))
    # Lower glowing lime-green tactical keypad + curved radar sweep box
    d.rectangle([92, 248, 692, 456], fill=(24, 88, 72), outline=(142, 244, 118), width=7)
    # Left matrix keypad cells
    for r in range(4):
        for c in range(6):
            x0, y0 = 114 + c * 42, 276 + r * 38
            col = (196, 248, 218) if (r + c) % 3 != 0 else (72, 220, 248)
            d.rectangle([x0, y0, x0 + 32, y0 + 28], fill=col)
    # Right quarter-arc radar sweep
    d.pieslice([390, 274, 668, 552], 180, 270, fill=(32, 156, 168), outline=(190, 255, 190), width=4)
    d.arc([440, 324, 618, 502], 180, 270, fill=(230, 255, 140), width=4)
    d.line([(529, 413), (425, 315)], fill=(255, 242, 112), width=5)
    imgR.save(os.path.join(OUT_DIR, "tex_transom_wing_R.png"), optimize=True)
    print("  [TEX] tex_transom_wing_L.png + tex_transom_wing_R.png")


def gen_soffit_telemetry():
    W, H = 1024, 512
    img = Image.new("RGB", (W, H), (88, 96, 108))
    d = ImageDraw.Draw(img)
    d.rectangle([6, 6, W - 7, H - 7], outline=(42, 48, 56), width=12)

    # Left half: Cyan blueprint of PatStriker 6-wheel cruiser + yellow numeric telemetry
    d.rectangle([28, 28, 500, 484], fill=(22, 46, 72), outline=(92, 206, 244), width=5)
    # Grid
    for gx in range(52, 496, 44):
        d.line([(gx, 32), (gx, 480)], fill=(34, 78, 112), width=2)
    for gy in range(52, 480, 44):
        d.line([(32, gy), (496, gy)], fill=(34, 78, 112), width=2)
    # Top-down wireframe PatStriker cruiser
    d.rounded_rectangle([140, 74, 388, 360], radius=36, outline=(146, 236, 255), width=6)
    d.rounded_rectangle([188, 134, 340, 290], radius=18, outline=(255, 112, 120), width=5)
    for wy in (104, 212, 310):
        d.rectangle([108, wy, 138, wy + 46], outline=(160, 244, 255), width=4)
        d.rectangle([390, wy, 420, wy + 46], outline=(160, 244, 255), width=4)
    f_sm = load_font(38, True)
    d.text((54, 404), "PATSTRIKER #01 · 500 KM/H", font=f_sm, fill=(246, 232, 92))

    # Right half: Purple/violet frequency wave + red diagnostic bars (exact PatStriker_Cockpit.png right soffit!)
    d.rectangle([524, 28, 996, 244], fill=(42, 28, 66), outline=(188, 118, 255), width=5)
    pts = [(544 + i * 24, 136 + int(math.sin(i * 0.9) * 62)) for i in range(19)]
    d.line(pts, fill=(198, 140, 255), width=6)
    for px, py in pts[::2]:
        d.line([(px, 136), (px, py)], fill=(128, 88, 218), width=3)

    d.rectangle([524, 268, 996, 484], fill=(32, 38, 48), outline=(112, 224, 240), width=5)
    bar_cols = [(238, 52, 62), (56, 152, 246), (56, 216, 112), (244, 210, 48), (244, 108, 178)]
    bar_vals = [0.92, 0.86, 0.88, 0.84, 0.90]
    for idx, (bc, bv) in enumerate(zip(bar_cols, bar_vals)):
        by = 290 + idx * 36
        d.rectangle([546, by, 546 + int(420 * bv), by + 22], fill=bc)
    img.save(os.path.join(OUT_DIR, "tex_soffit_telemetry.png"), optimize=True)
    print("  [TEX] tex_soffit_telemetry.png")


def gen_spd_hood_cowl():
    W, H = 1024, 512
    rng = np.random.default_rng(7)
    base = np.full((H, W, 3), [56, 63, 70], dtype=np.float32)
    noise = rng.normal(0.0, 3.2, (H, W, 1))
    # Subtle brushed metallic top-to-bottom highlight
    grad = np.linspace(1.18, 0.78, H).reshape(H, 1, 1)
    arr = np.clip(base * grad + noise, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, "RGB")
    d = ImageDraw.Draw(img)

    # Molded top ridge highlight & panel grooves
    d.rectangle([0, 0, W, 24], fill=(78, 86, 94))
    d.line([(0, 28), (W, 28)], fill=(30, 34, 38), width=5)
    d.line([(0, 484), (W, 484)], fill=(24, 28, 32), width=8)

    # Iconic bold overlapping "S.P.D ★" hood stencil (matches PatStriker_Cockpit.png!)
    # Draw crisp 5-point star overlapping the 'D'
    scx, scy = 706, 256
    r_out, r_in = 178, 66
    star_pts = []
    for i in range(10):
        ang = math.radians(-90 + i * 36)
        r = r_out if i % 2 == 0 else r_in
        star_pts.append((scx + math.cos(ang) * r, scy + math.sin(ang) * r))
    # Film-authentic 2004 Toei satin slate-steel cowl with glossy obsidian S.P.D ★ + bright brushed-silver embossed bevel rim!
    d.rectangle([0, 0, W, 38], fill=(92, 102, 114))
    d.rectangle([0, 38, W, 46], fill=(158, 170, 184))
    d.rectangle([48, H - 46, W - 48, H - 36], fill=(82, 92, 104))
    # Crisp silver embossed bevel edge under obsidian star (matches PatStriker_Cockpit.png 1:1!)
    d.polygon([(x + 6, y + 6) for x, y in star_pts], fill=(184, 198, 212))
    d.polygon([(x - 3, y - 3) for x, y in star_pts], fill=(156, 170, 184))
    d.polygon(star_pts, fill=(14, 18, 24), outline=(206, 218, 232))

    # Wide bold Tokusatsu "S.P.D" letters: obsidian black core + crisp brushed-silver relief outline!
    f_spd = load_font(204, True)
    txt = "S.P.D"
    tlayer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    td = ImageDraw.Draw(tlayer)
    td.text((112, 140), txt, font=f_spd, fill=(192, 206, 222, 255), stroke_width=10, stroke_fill=(198, 212, 226, 255))
    td.text((108, 136), txt, font=f_spd, fill=(14, 18, 24, 255), stroke_width=4, stroke_fill=(224, 234, 246, 255))
    img = Image.alpha_composite(img.convert("RGBA"), tlayer).convert("RGB")
    img.save(os.path.join(OUT_DIR, "tex_spd_hood_cowl.png"), optimize=True)
    print("  [TEX] tex_spd_hood_cowl.png")


def gen_console_patstriker():
    # Exact match to the tilted multi-color PatStriker diagnostic screen on BOTH side consoles in PatStriker_Cockpit.png!
    W, H = 1024, 512
    img = Image.new("RGB", (W, H), (22, 34, 56))
    d = ImageDraw.Draw(img)
    d.rectangle([10, 10, W - 11, H - 11], outline=(168, 224, 246), width=10)
    # Four vivid diagonal corner wing bars (blue, green, yellow, red/magenta) converging on central PatStriker silhouette
    d.polygon([(24, 24), (310, 24), (390, 185), (24, 235)], fill=(44, 152, 244))
    d.polygon([(W - 24, 24), (W - 310, 24), (W - 390, 185), (W - 24, 235)], fill=(62, 218, 108))
    d.polygon([(24, H - 24), (310, H - 24), (390, H - 185), (24, H - 235)], fill=(244, 208, 44))
    d.polygon([(W - 24, H - 24), (W - 310, H - 24), (W - 390, H - 185), (W - 24, H - 235)], fill=(238, 62, 118))

    # Central dark tactical diamond + glowing crimson/white PatStriker cruiser emblem
    d.polygon([(512, 36), (760, 256), (512, 476), (264, 256)], fill=(18, 28, 46), outline=(232, 246, 255), width=8)
    d.rounded_rectangle([438, 104, 586, 408], radius=34, fill=(224, 34, 46), outline=(248, 252, 255), width=6)
    d.rounded_rectangle([466, 174, 558, 314], radius=16, fill=(44, 196, 248), outline=(255, 255, 255), width=4)
    # Lightbar on PatStriker roof
    d.rectangle([454, 228, 510, 252], fill=(255, 42, 42))
    d.rectangle([514, 228, 570, 252], fill=(42, 136, 255))
    img.save(os.path.join(OUT_DIR, "tex_console_patstriker.png"), optimize=True)
    print("  [TEX] tex_console_patstriker.png")


def gen_console_5squad_link():
    # Dedicated 5-DekaMachine Combiner Status Screen (Pat Striker Đỏ · Pat Gyro Xanh dương · Pat Armor Xanh lá · Pat Signer Vàng · Pat Ambulance Hồng)
    W, H = 1024, 512
    img = Image.new("RGB", (W, H), (10, 20, 34))
    d = ImageDraw.Draw(img)
    d.rectangle([8, 8, W - 9, H - 9], outline=(62, 212, 255), width=6)
    d.rectangle([16, 16, W - 17, 78], fill=(18, 42, 72))
    f_hdr = load_font(30, True)
    f_nm = load_font(24, True)
    f_sub = load_font(18, True)
    d.text((34, 28), "TOKUSOU GATTAI  ·  DEKARANGER ROBO 45M (5 PATMACHINES LINKED)", font=f_hdr, fill=(255, 224, 92))

    # Left 5 unit status rows
    units = [
        ("01", "PAT STRIKER",   "ĐẦU & THÂN · DEKARED (LÁI CHÍNH)", (236, 42, 48)),
        ("02", "PAT GYRO",      "TAY TRÁI · DEKABLUE · LINK 100%",   (42, 146, 246)),
        ("03", "PAT ARMOR",     "TAY PHẢI · DEKAGREEN · LINK 100%",  (46, 212, 108)),
        ("04", "PAT SIGNER",    "CHÂN PHẢI · DEKAYELLOW · LINK 100%",(246, 208, 40)),
        ("05", "PAT AMBULANCE", "CHÂN TRÁI · DEKAPINK · LINK 100%",  (242, 92, 174)),
    ]
    for idx, (num, nm, role, col) in enumerate(units):
        y0 = 96 + idx * 78
        d.rounded_rectangle([26, y0, 660, y0 + 68], radius=10, fill=(18, 30, 48), outline=col, width=3)
        draw_hex(d, 68, y0 + 34, 26, col, outline=(255, 255, 255), width=2)
        d.text((52, y0 + 20), num, font=f_nm, fill=(12, 16, 22) if idx in (2, 3) else (255, 255, 255))
        d.text((112, y0 + 8), nm, font=f_nm, fill=col)
        d.text((112, y0 + 38), role, font=f_sub, fill=(208, 226, 242))
        d.rounded_rectangle([540, y0 + 18, 646, y0 + 50], radius=6, fill=(22, 96, 58), outline=(92, 255, 168), width=2)
        d.text((556, y0 + 23), "ONLINE", font=f_sub, fill=(168, 255, 212))

    # Right schematic panel: Color-coded 5-Machine Combined Dekaranger Robo Diagram!
    d.rounded_rectangle([684, 96, 996, 486], radius=12, fill=(14, 26, 44), outline=(88, 218, 255), width=3)
    d.text((712, 108), "5-UNIT COMBINER CORE", font=f_sub, fill=(112, 232, 255))
    # Head + Torso (#01 Red)
    d.rectangle([814, 146, 866, 188], fill=(236, 42, 48), outline=(255, 255, 255), width=3)
    d.rectangle([786, 194, 894, 306], fill=(214, 36, 44), outline=(255, 230, 230), width=3)
    d.text((826, 236), "01", font=f_nm, fill=(255, 255, 255))
    # Left Arm (#02 Blue)
    d.rectangle([714, 198, 776, 326], fill=(42, 146, 246), outline=(220, 242, 255), width=3)
    d.text((730, 246), "02", font=f_nm, fill=(255, 255, 255))
    # Right Arm (#03 Green)
    d.rectangle([904, 198, 966, 326], fill=(46, 212, 108), outline=(220, 255, 232), width=3)
    d.text((920, 246), "03", font=f_nm, fill=(12, 24, 16))
    # Right Leg (#04 Yellow)
    d.rectangle([846, 316, 906, 448], fill=(246, 208, 40), outline=(255, 250, 210), width=3)
    d.text((862, 368), "04", font=f_nm, fill=(20, 18, 10))
    # Left Leg (#05 Pink)
    d.rectangle([774, 316, 834, 448], fill=(242, 92, 174), outline=(255, 224, 242), width=3)
    d.text((790, 368), "05", font=f_nm, fill=(255, 255, 255))
    d.text((736, 456), "GATTAI SYNC: 100%", font=f_sub, fill=(118, 255, 178))

    img.save(os.path.join(OUT_DIR, "tex_console_5squad_link.png"), optimize=True)
    print("  [TEX] tex_console_5squad_link.png")


def gen_radar_green_crt():
    S = 512
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx = cy = S * 0.5
    dx, dy = (xx - cx) / (S * 0.48), (yy - cy) / (S * 0.48)
    r = np.sqrt(dx * dx + dy * dy)
    ang = (np.degrees(np.arctan2(dy, dx)) + 360.0) % 360.0
    sweep = np.clip(1.0 - ((ang - 210.0) % 360.0) / 110.0, 0.0, 1.0) ** 2.2
    bg = np.clip(0.30 + 0.55 * sweep, 0.0, 1.0) * np.clip(1.08 - 0.55 * r, 0.15, 1.0)
    arr = np.zeros((S, S, 3), dtype=np.uint8)
    arr[:, :, 0] = np.clip(28 * bg, 0, 255).astype(np.uint8)
    arr[:, :, 1] = np.clip(228 * bg, 0, 255).astype(np.uint8)
    arr[:, :, 2] = np.clip(92 * bg, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, "RGB")
    d = ImageDraw.Draw(img)
    for frac in (0.28, 0.56, 0.84, 0.96):
        rr = S * 0.48 * frac
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=(118, 255, 168), width=3)
    d.line([(cx, 12), (cx, S - 12)], fill=(90, 232, 138), width=2)
    d.line([(12, cy), (S - 12, cy)], fill=(90, 232, 138), width=2)
    # Target blips
    for bx, by, col in [(cx + 88, cy - 110, (255, 86, 68)), (cx - 62, cy - 82, (255, 236, 82)), (cx + 122, cy + 54, (140, 255, 180))]:
        d.ellipse([bx - 12, by - 12, bx + 12, by + 12], fill=col)
    img.save(os.path.join(OUT_DIR, "tex_radar_green_crt.png"), optimize=True)
    print("  [TEX] tex_radar_green_crt.png")


def gen_police_hex_red():
    S = 1024
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = S * 0.5
    # Translucent crimson hexagonal acrylic plaque (exact PatStriker_Cockpit.png rear hatch glowing red hexagon!)
    draw_hex(d, cx, cy, S * 0.46, fill=(216, 36, 56, 212), outline=(255, 118, 136, 245), width=14, flat=False)
    draw_hex(d, cx, cy, S * 0.42, fill=(196, 28, 48, 190), outline=(255, 180, 190, 165), width=4, flat=False)
    # Composite existing razor-sharp POLICE dog-head shield crest right in the center!
    if os.path.exists(CREST_SRC):
        crest = Image.open(CREST_SRC).convert("RGBA").resize((int(S * 0.68), int(S * 0.68)), Image.Resampling.LANCZOS)
        ox = int((S - crest.width) * 0.5)
        oy = int((S - crest.height) * 0.5)
        img.alpha_composite(crest, (ox, oy))
    img.save(os.path.join(OUT_DIR, "tex_police_hex_red.png"), optimize=True)
    print("  [TEX] tex_police_hex_red.png")


def _lin_to_srgb_u8(c: float) -> int:
    c = max(0.0, min(1.0, float(c)))
    s = 12.92 * c if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055
    return int(round(max(0.0, min(1.0, s)) * 255.0))


def gen_packed_pbr_and_led_atlases():
    """Pack ALL solid metallic PBR swatches into 1 single ORM Atlas (512x256) and ALL solid LED swatches
    into 1 single Emissive Atlas (512x128) -> cuts cockpit static draw calls ~3x while adding brushed grain!"""
    import json
    PBR_DEFS = [
        ("wall_silver",   (0.165, 0.180, 0.195), 0.46, 0.44),
        ("wall_mid",      (0.095, 0.108, 0.120), 0.52, 0.42),
        ("wall_dark",     (0.032, 0.038, 0.044), 0.48, 0.44),
        ("console_grey",  (0.115, 0.126, 0.138), 0.46, 0.40),
        ("hood_charcoal", (0.048, 0.056, 0.064), 0.26, 0.48),
        ("chrome",        (0.680, 0.720, 0.770), 0.92, 0.18),
        ("steel_clamp",   (0.285, 0.305, 0.335), 0.74, 0.30),
        ("black_rubber",  (0.015, 0.017, 0.020), 0.06, 0.48),
        ("leather",       (0.014, 0.016, 0.019), 0.04, 0.42),
        ("crimson_paint", (0.540, 0.022, 0.030), 0.28, 0.26),
        ("gold_badge",    (0.880, 0.680, 0.140), 0.90, 0.20),
        ("caution_yel",   (0.820, 0.620, 0.030), 0.10, 0.28),
    ]
    W, H, cols, rows = 512, 256, 4, 4
    cw, ch = W // cols, H // rows
    albedo = np.zeros((H, W, 3), dtype=np.uint8)
    orm = np.zeros((H, W, 3), dtype=np.uint8)
    manifest = {"pbr": {}, "led": {}}
    for idx, (key, rgb, met, rough) in enumerate(PBR_DEFS):
        r_i, c_i = divmod(idx, cols)
        x0, y0, x1, y1 = c_i * cw, r_i * ch, (c_i + 1) * cw, (r_i + 1) * ch
        for ch_i in range(3):
            albedo[y0:y1, x0:x1, ch_i] = _lin_to_srgb_u8(rgb[ch_i])
        orm[y0:y1, x0:x1, 0] = 255
        orm[y0:y1, x0:x1, 1] = int(round(rough * 255))
        orm[y0:y1, x0:x1, 2] = int(round(met * 255))
        pad = 12.0
        manifest["pbr"][key] = [
            round((x0 + pad) / W, 5), round(1.0 - (y1 - pad) / H, 5),
            round((x1 - pad) / W, 5), round(1.0 - (y0 + pad) / H, 5),
        ]
    Image.fromarray(albedo, "RGB").save(os.path.join(OUT_DIR, "atlas_pat_pbr_albedo.png"), optimize=True)
    Image.fromarray(orm, "RGB").save(os.path.join(OUT_DIR, "atlas_pat_pbr_orm.png"), optimize=True)

    LED_DEFS = [
        ("led_red",      (1.00, 0.03, 0.06)),
        ("led_red_soft", (0.72, 0.04, 0.08)),
        ("led_blue",     (0.06, 0.36, 1.00)),
        ("led_amber",    (1.00, 0.46, 0.04)),
        ("led_green",    (0.06, 1.00, 0.32)),
        ("led_cyan",     (0.10, 0.90, 1.00)),
        ("led_pink",     (1.00, 0.18, 0.60)),
        ("led_white",    (0.92, 0.96, 1.00)),
    ]
    LW, LH, lcols, lrows = 512, 128, 4, 2
    lcw, lch = LW // lcols, LH // lrows
    led_img = np.zeros((LH, LW, 3), dtype=np.uint8)
    for idx, (key, rgb) in enumerate(LED_DEFS):
        r_i, c_i = divmod(idx, lcols)
        x0, y0, x1, y1 = c_i * lcw, r_i * lch, (c_i + 1) * lcw, (r_i + 1) * lch
        for ch_i in range(3):
            led_img[y0:y1, x0:x1, ch_i] = _lin_to_srgb_u8(rgb[ch_i])
        pad = 12.0
        manifest["led"][key] = [
            round((x0 + pad) / LW, 5), round(1.0 - (y1 - pad) / LH, 5),
            round((x1 - pad) / LW, 5), round(1.0 - (y0 + pad) / LH, 5),
        ]
    Image.fromarray(led_img, "RGB").save(os.path.join(OUT_DIR, "atlas_pat_led.png"), optimize=True)
    with open(os.path.join(OUT_DIR, "pat_atlas_manifest.json"), "w") as f:
        json.dump(manifest, f, indent=2)
    print("  [ATLAS] atlas_pat_pbr_albedo.png + atlas_pat_pbr_orm.png + atlas_pat_led.png")


def gen_analog_gauge_dial():
    """High-precision mechanical Speedometer & Reactor Output analog instrument dial face."""
    S = 512
    img = Image.new("RGB", (S, S), (12, 18, 24))
    d = ImageDraw.Draw(img)
    cx = cy = S * 0.5
    d.ellipse([14, 14, S - 14, S - 14], fill=(16, 24, 34), outline=(146, 168, 186), width=10)
    d.arc([44, 44, S - 44, S - 44], 135, 340, fill=(44, 212, 255), width=10)
    d.arc([44, 44, S - 44, S - 44], 340, 405, fill=(246, 48, 56), width=14)
    f_sm = load_font(30, True)
    for i in range(11):
        ang = math.radians(135 + i * 27.0)
        r0, r1 = 174, 210
        col = (255, 76, 68) if i >= 8 else (220, 242, 255)
        d.line([(cx + math.cos(ang) * r0, cy + math.sin(ang) * r0), (cx + math.cos(ang) * r1, cy + math.sin(ang) * r1)], fill=col, width=7)
    d.text((cx - 72, cy + 72), "SPD-01", font=f_sm, fill=(255, 224, 86))
    d.text((cx - 88, cy + 114), "KM/H · %", font=load_font(26, True), fill=(118, 232, 255))
    img.save(os.path.join(OUT_DIR, "tex_analog_gauge.png"), optimize=True)
    print("  [TEX] tex_analog_gauge.png")


def gen_btn_legends_atlas():
    """4x2 crisp backlit Tokusatsu mechanical push-button legend atlas (Q/F/T/R/B/C/Z-STROBE/G)."""
    W, H = 1024, 512
    cw, ch = W // 4, H // 2
    img = Image.new("RGB", (W, H), (14, 18, 26))
    d = ImageDraw.Draw(img)
    f_key = load_font(56, True)
    f_lbl = load_font(28, True)
    cells = [
        ("Q", "CANNON",  (255, 118, 52),  (68, 24, 12)),   # 0: Signal Cannon
        ("F", "KICK",    (62, 244, 138),  (12, 56, 30)),   # 1: Spin Kick 360
        ("T", "FLASH",   (216, 244, 255), (30, 56, 74)),   # 2: PatArmor Flash
        ("R", "JUSTICE", (255, 58, 64),   (78, 12, 16)),   # 3: JUSTICE FLASH! (guarded)
        ("B", "SIREN",   (255, 196, 42),  (68, 48, 10)),   # 4: Alert Siren
        ("C", "CAM-3P",  (68, 224, 255),  (12, 52, 68)),   # 5: 3-POV Cam
        ("Z", "STROBE",  (255, 255, 255), (20, 26, 44)),   # 6: Dedicated Split Red/Blue Police Strobe!
        ("G", "S.P.D",   (255, 220, 86),  (60, 44, 12)),   # 7: Roll Call
    ]
    for idx, (ktxt, sub, fg, bg) in enumerate(cells):
        r_i, c_i = divmod(idx, 4)
        x0, y0 = c_i * cw, r_i * ch
        x1, y1 = x0 + cw, y0 + ch
        d.rectangle([x0 + 6, y0 + 6, x1 - 6, y1 - 6], fill=bg, outline=fg, width=6)
        if idx == 6:
            # Split RED (left) / ELECTRIC BLUE (right) Patlamp dual-lens switch face!
            d.rectangle([x0 + 12, y0 + 12, x0 + cw // 2 - 2, y1 - 12], fill=(228, 22, 34))
            d.rectangle([x0 + cw // 2 + 2, y0 + 12, x1 - 12, y1 - 12], fill=(22, 108, 248))
            d.rectangle([x0 + cw // 2 - 3, y0 + 12, x0 + cw // 2 + 3, y1 - 12], fill=(242, 248, 255))
            d.rounded_rectangle([x0 + 28, y0 + 38, x1 - 28, y1 - 38], radius=14, fill=(14, 18, 28), outline=(255, 255, 255), width=4)
        elif idx == 3:
            # Hazard chevron border for JUSTICE FLASH master switch
            for hi in range(-4, 10):
                px = x0 + hi * 32
                d.line([(px, y0 + 10), (px + 22, y0 + 34)], fill=(255, 214, 48), width=10)
                d.line([(px, y1 - 34), (px + 22, y1 - 10)], fill=(255, 214, 48), width=10)
            d.rectangle([x0 + 18, y0 + 42, x1 - 18, y1 - 42], fill=(124, 14, 22), outline=(255, 220, 96), width=4)
        # Keycap top-center backlit key letter + bottom function label
        d.text((x0 + cw // 2 - 24, y0 + 54), ktxt, font=f_key, fill=(255, 255, 255))
        d.text((x0 + 38, y0 + 150), sub, font=f_lbl, fill=fg)
        # Tiny corner LED status bar
        d.rectangle([x0 + 24, y0 + 22, x0 + 82, y0 + 34], fill=fg)
    img.save(os.path.join(OUT_DIR, "tex_btn_legends_atlas.png"), optimize=True)
    print("  [TEX] tex_btn_legends_atlas.png")


def gen_tactical_keypad():
    """Exact 2004 Toei film recessed 6x4 tactical mechanical keyboard matrix under the twin green CRT scopes."""
    S = 512
    img = Image.new("RGB", (S, S), (18, 22, 28))
    d = ImageDraw.Draw(img)
    d.rectangle([6, 6, S - 7, S - 7], fill=(22, 28, 36), outline=(104, 118, 134), width=6)
    cols, rows = 6, 4
    pad = 18
    kw = (S - pad * 2) // cols
    kh = (S - pad * 2 - 42) // rows
    f_k = load_font(22, True)
    # Top status micro-LED strip
    for li, col in enumerate(((255, 52, 52), (56, 236, 124), (56, 236, 124), (255, 204, 48), (62, 208, 255), (255, 62, 168))):
        lx = pad + li * kw + 14
        d.rectangle([lx, 18, lx + 42, 32], fill=col, outline=(18, 24, 30), width=2)
    labels = [
        "P1", "P2", "P3", "P4", "P5", "LK",
        "RD", "GY", "AR", "SG", "AM", "GT",
        "SW", "CN", "FL", "SH", "SR", "ST",
        "01", "02", "03", "04", "05", "EX",
    ]
    for r_i in range(rows):
        for c_i in range(cols):
            x0 = pad + c_i * kw + 5
            y0 = 48 + r_i * kh + 5
            x1 = x0 + kw - 10
            y1 = y0 + kh - 10
            is_hi = (r_i == 3 and c_i == 5) or (r_i == 0 and c_i == 0)
            fill_k = (62, 26, 30) if is_hi else (36, 44, 54)
            out_k = (232, 72, 76) if is_hi else (94, 112, 132)
            d.rounded_rectangle([x0, y0, x1, y1], radius=6, fill=fill_k, outline=out_k, width=3)
            d.rectangle([x0 + 8, y0 + 8, x1 - 8, y0 + 14], fill=(120, 218, 255) if not is_hi else (255, 92, 92))
            d.text((x0 + 16, y0 + 28), labels[r_i * cols + c_i], font=f_k, fill=(214, 232, 246))
    img.save(os.path.join(OUT_DIR, "tex_tactical_keypad.png"), optimize=True)
    print("  [TEX] tex_tactical_keypad.png")


if __name__ == "__main__":
    print("=== GENERATING 2K PATSTRIKER #01 / DEKARANGER ROBO COCKPIT TEXTURES & ATLASES ===")
    gen_transom_1_red()
    gen_transom_wings()
    gen_soffit_telemetry()
    gen_spd_hood_cowl()
    gen_console_patstriker()
    gen_console_5squad_link()
    gen_radar_green_crt()
    gen_police_hex_red()
    gen_packed_pbr_and_led_atlases()
    gen_analog_gauge_dial()
    gen_btn_legends_atlas()
    gen_tactical_keypad()
    print("ALL_PATSTRIKER_COCKPIT_TEXTURES_OK!")
