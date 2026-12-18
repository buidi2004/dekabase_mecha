#!/usr/bin/env python3
"""Pass 2 — Generate 16 crisp 2K/1K PIL textures for the Spacious Film-Accurate DekaBase HQ Interior:
  - S.P.D. Earth Branch 7.0m Grand Lobby Floor Medallion
  - Complete Wayfinding Signage System (Amber=Stairs, Cyan=Elevator, Split Overhead Banner, Gold=Cockpit)
  - Authentic Toei DekaRoom 2048x768 Giant Panoramic Command Screen (5 Ranger statuses + City Radar + Alienizer Tracker)
  - Swan's Lab, DekaMachine Hangar, Illuminated Elevator Cabin Floor Directory, & F1..F5 Headers
"""

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "hq_interior")
os.makedirs(OUT_DIR, exist_ok=True)


def get_font(size: int, bold: bool = True):
    candidates = [
        "/home/buidi/Documents/dekabase_mecha/assets/fonts/BeVietnamPro-SemiBold.ttf" if bold else "/home/buidi/Documents/dekabase_mecha/assets/fonts/BeVietnamPro-Medium.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for p in candidates:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def draw_centered(dr, xy, text, font, fill):
    bb = dr.textbbox((0, 0), text, font=font)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    dr.text((xy[0] - w * 0.5, xy[1] - h * 0.5 - bb[1] * 0.32), text, font=font, fill=fill)


def make_floor_emblem():
    S = 1024
    img = Image.new("RGBA", (S, S), (24, 30, 42, 255))
    dr = ImageDraw.Draw(img)
    cx, cy = S // 2, S // 2
    dr.ellipse((20, 20, S - 20, S - 20), fill=(16, 32, 66, 255), outline=(195, 210, 230, 255), width=14)
    dr.ellipse((58, 58, S - 58, S - 58), fill=(10, 48, 114, 255), outline=(52, 186, 252, 255), width=8)
    dr.ellipse((156, 156, S - 156, S - 156), fill=(14, 26, 52, 255), outline=(236, 190, 52, 255), width=10)
    for a in range(0, 360, 15):
        rad = math.radians(a)
        r0 = 435 if a % 45 == 0 else 448
        dr.line((cx + math.cos(rad) * r0, cy + math.sin(rad) * r0, cx + math.cos(rad) * 468, cy + math.sin(rad) * 468),
                fill=(120, 215, 255, 255), width=5 if a % 45 == 0 else 2)
    sh = [
        (cx, cy - 230), (cx + 158, cy - 172), (cx + 178, cy - 52),
        (cx + 146, cy + 98), (cx, cy + 236),
        (cx - 146, cy + 98), (cx - 178, cy - 52), (cx - 158, cy - 172),
    ]
    dr.polygon(sh, fill=(22, 64, 146, 255))
    dr.line(sh + [sh[0]], fill=(246, 204, 68, 255), width=12)
    draw_centered(dr, (cx, cy - 52), "S.P.D.", get_font(124, True), (255, 248, 220, 255))
    draw_centered(dr, (cx, cy + 62), "EARTH BRANCH", get_font(40, True), (112, 222, 255, 255))
    draw_centered(dr, (cx, cy + 124), "DEKABASE HQ · 68M", get_font(32, True), (246, 204, 68, 255))
    draw_centered(dr, (cx, 110), "SPECIAL POLICE DEKARANGER", get_font(34, True), (225, 240, 255, 255))
    draw_centered(dr, (cx, S - 110), "GRAND ATRIUM · COMMAND ACCESS", get_font(30, True), (120, 220, 255, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_spd_floor_emblem.png"))


def make_header_sign(filename, badge_txt, main_txt, sub_txt, accent=(45, 190, 255)):
    W, H = 1024, 256
    img = Image.new("RGBA", (W, H), (8, 16, 30, 255))
    dr = ImageDraw.Draw(img)
    dr.rectangle((8, 8, W - 8, H - 8), fill=(12, 24, 46, 255), outline=accent + (255,), width=8)
    dr.rectangle((22, 22, 220, H - 22), fill=accent + (255,))
    b_sz = 74 if len(badge_txt) <= 3 else (56 if len(badge_txt) <= 4 else 48)
    draw_centered(dr, (121, H // 2), badge_txt, get_font(b_sz, True), (8, 16, 30, 255))
    max_tw = W - 252 - 74
    m_sz = 54
    while m_sz > 28 and dr.textbbox((0, 0), main_txt, font=get_font(m_sz, True))[2] > max_tw:
        m_sz -= 2
    s_sz = 32
    while s_sz > 18 and dr.textbbox((0, 0), sub_txt, font=get_font(s_sz, False))[2] > max_tw:
        s_sz -= 2
    dr.text((250, 44), main_txt, font=get_font(m_sz, True), fill=(244, 249, 255, 255))
    dr.text((252, 138), sub_txt, font=get_font(s_sz, False), fill=(155, 226, 255, 255))
    dr.rectangle((W - 54, 26, W - 26, H - 26), fill=(244, 194, 48, 255))
    img.save(os.path.join(OUT_DIR, filename))


def make_wayfinding_split():
    """High-contrast double-column overhead hanging sign: LEFT=AMBER STAIRS | RIGHT=CYAN ELEVATOR!"""
    W, H = 1536, 320
    img = Image.new("RGBA", (W, H), (8, 14, 26, 255))
    dr = ImageDraw.Draw(img)
    # Left half: AMBER STAIRS
    dr.rectangle((10, 10, W // 2 - 8, H - 10), fill=(28, 22, 10, 255), outline=(252, 186, 40, 255), width=8)
    dr.rectangle((26, 26, 150, H - 26), fill=(252, 186, 40, 255))
    draw_centered(dr, (88, H // 2), "◀", get_font(104, True), (12, 14, 20, 255))
    dr.text((178, 52), "CẦU THANG BỘ", font=get_font(62, True), fill=(255, 220, 110, 255))
    dr.text((180, 146), "OPEN STAIRCASE · F1 → F5", font=get_font(36, False), fill=(245, 240, 225, 255))
    dr.text((180, 208), "LỐI ĐI BỘ RỘNG 3,2M (TRÁI)", font=get_font(30, True), fill=(252, 186, 40, 255))

    # Right half: CYAN ELEVATOR
    dr.rectangle((W // 2 + 8, 10, W - 10, H - 10), fill=(10, 24, 44, 255), outline=(52, 212, 255, 255), width=8)
    dr.rectangle((W - 150, 26, W - 26, H - 26), fill=(52, 212, 255, 255))
    draw_centered(dr, (W - 88, H // 2), "▶", get_font(104, True), (8, 16, 28, 255))
    dr.text((W // 2 + 44, 52), "THANG MÁY KÍNH", font=get_font(62, True), fill=(108, 234, 255, 255))
    dr.text((W // 2 + 46, 146), "GLASS TURBOLIFT · F1 ↔ F5", font=get_font(36, False), fill=(235, 248, 255, 255))
    dr.text((W // 2 + 46, 208), "LÊN BUỒNG LÁI TRONG 5 GIÂY (PHẢI)", font=get_font(30, True), fill=(52, 212, 255, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_way_both.png"))


def make_wayfinding_single(filename, arrow, title, sub, accent, bg):
    W, H = 1024, 256
    img = Image.new("RGBA", (W, H), bg + (255,))
    dr = ImageDraw.Draw(img)
    dr.rectangle((8, 8, W - 8, H - 8), fill=bg + (255,), outline=accent + (255,), width=9)
    if arrow == "◀":
        dr.rectangle((22, 22, 162, H - 22), fill=accent + (255,))
        draw_centered(dr, (92, H // 2), "◀", get_font(92, True), (10, 14, 22, 255))
        tx = 192
    else:
        dr.rectangle((W - 162, 22, W - 22, H - 22), fill=accent + (255,))
        draw_centered(dr, (W - 92, H // 2), arrow, get_font(86, True), (10, 14, 22, 255))
        tx = 44
    dr.text((tx, 42), title, font=get_font(56, True), fill=(248, 250, 255, 255))
    dr.text((tx, 136), sub, font=get_font(32, True), fill=accent + (255,))
    img.save(os.path.join(OUT_DIR, filename))


def make_elev_cabin_panel():
    W, H = 512, 1024
    img = Image.new("RGBA", (W, H), (10, 18, 32, 255))
    dr = ImageDraw.Draw(img)
    dr.rectangle((10, 10, W - 10, H - 10), fill=(12, 22, 40, 255), outline=(56, 208, 255, 255), width=6)
    draw_centered(dr, (W // 2, 58), "S.P.D. TURBOLIFT", get_font(38, True), (96, 230, 255, 255))
    draw_centered(dr, (W // 2, 106), "BẤM PHÍM [1–5] CHỌN TẦNG", get_font(24, True), (240, 248, 255, 255))
    rows = [
        ("5", "F5 · 48m", "BUỒNG LÁI CHỈ HUY", (252, 194, 48)),
        ("4", "F4 · 40m", "SẢNH KÍNH XANH",    (62, 226, 248)),
        ("3", "F3 · 28m", "PHÒNG HỌP DEKAROOM",(82, 174, 255)),
        ("2", "F2 · 12m", "PHÒNG LAB SWAN-SAN",(120, 224, 215)),
        ("1", "F1 ·  0m", "ĐẠI SẢNH & HANGAR", (86, 244, 162)),
    ]
    for i, (key_n, fl, name, col) in enumerate(rows):
        y0 = 158 + i * 162
        dr.rectangle((28, y0, W - 28, y0 + 136), fill=(16, 32, 58, 255), outline=col + (255,), width=4)
        dr.ellipse((44, y0 + 22, 136, y0 + 114), fill=col + (255,))
        draw_centered(dr, (90, y0 + 68), key_n, get_font(56, True), (10, 16, 28, 255))
        dr.text((158, y0 + 22), fl, font=get_font(34, True), fill=col + (255,))
        dr.text((158, y0 + 74), name, font=get_font(25, True), fill=(238, 246, 255, 255))
    draw_centered(dr, (W // 2, H - 36), "[E] LÊN THẲNG BUỒNG LÁI / XUỐNG F1", get_font(22, True), (252, 200, 62, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_elev_panel.png"))


def make_dekaroom_giant_screen():
    """Authentic Toei DekaRoom 2048x768 panoramic tactical display (cyan grid, radar, 5 Ranger statuses!)."""
    W, H = 2048, 768
    img = Image.new("RGBA", (W, H), (6, 16, 34, 255))
    dr = ImageDraw.Draw(img)
    for g in range(0, W, 48):
        dr.line((g, 0, g, H), fill=(14, 42, 78, 255), width=2)
    for g in range(0, H, 48):
        dr.line((0, g, W, g), fill=(14, 42, 78, 255), width=2)
    dr.rectangle((14, 14, W - 14, H - 14), outline=(56, 210, 255, 255), width=8)
    dr.rectangle((22, 22, W - 22, 92), fill=(12, 44, 92, 255))
    draw_centered(dr, (W // 2, 57), "S.P.D. EARTH BRANCH · DEKAROOM CENTRAL COMMAND NETWORK · JUDGEMENT ONLINE", get_font(36, True), (210, 246, 255, 255))

    # Left: Megalopolis Sector Map & Alienizer Radar
    rcx, rcy = 370, 425
    for r in (85, 165, 245):
        dr.ellipse((rcx - r, rcy - r, rcx + r, rcy + r), outline=(48, 224, 212, 255), width=4)
    dr.line((rcx - 265, rcy, rcx + 265, rcy), fill=(48, 224, 212, 255), width=3)
    dr.line((rcx, rcy - 265, rcx, rcy + 265), fill=(48, 224, 212, 255), width=3)
    dr.polygon([(rcx, rcy), (rcx + 185, rcy - 170), (rcx + 235, rcy - 55)], fill=(42, 232, 200, 90))
    for bx, by, lbl in ((rcx + 115, rcy - 92, "ALERT-01"), (rcx - 140, rcy + 65, "PATROL-2"), (rcx + 60, rcy + 130, "SECTOR-7")):
        dr.ellipse((bx - 12, by - 12, bx + 12, by + 12), fill=(255, 72, 52, 255))
        dr.text((bx + 18, by - 14), lbl, font=get_font(22, True), fill=(255, 190, 140, 255))
    draw_centered(dr, (rcx, 134), "EARTH SECTOR TACTICAL RADAR", get_font(30, True), (112, 232, 255, 255))

    # Center: DekaBase 68m Status Wireframe Block
    dr.rectangle((690, 118, 1360, 720), fill=(10, 26, 54, 255), outline=(64, 188, 255, 255), width=4)
    draw_centered(dr, (1025, 152), "DEKABASE HQ · 68.0M SYSTEM CORE", get_font(30, True), (252, 210, 72, 255))
    bars = [
        ("ANUBICIUM HULL INTEGRITY", 0.99, (74, 240, 196)),
        ("DEKAMACHINE LAUNCH BAYS",  1.00, (66, 198, 255)),
        ("TURBOLIFT & STAIRWELLS",   1.00, (98, 250, 142)),
        ("COCKPIT BRIDGE LINK (F5)", 1.00, (252, 198, 56)),
        ("VOLCANIC BUSTER CORE",     0.96, (255, 110, 62)),
    ]
    for i, (lbl, frac, col) in enumerate(bars):
        y0 = 205 + i * 96
        dr.text((726, y0), lbl, font=get_font(26, True), fill=(230, 244, 255, 255))
        dr.rectangle((726, y0 + 38, 1320, y0 + 68), fill=(18, 36, 66, 255), outline=(88, 170, 224, 255), width=2)
        dr.rectangle((730, y0 + 42, int(730 + 586 * frac), y0 + 64), fill=col + (255,))

    # Right: 5 Dekaranger + DekaMaster Active Roster Badges
    dr.rectangle((1400, 118, 2010, 720), fill=(10, 26, 54, 255), outline=(64, 188, 255, 255), width=4)
    draw_centered(dr, (1705, 152), "S.P.D. SQUAD TELEMETRY", get_font(30, True), (112, 232, 255, 255))
    rangers = [
        ("100", "DEKAMASTER · BOSS KRUGER", (44, 130, 255)),
        ("01",  "DEKARED · PATSTRIKER",     (242, 48, 48)),
        ("02",  "DEKABLUE · PATGYRER",      (42, 148, 252)),
        ("03",  "DEKAGREEN · PATTRAILER",   (44, 214, 108)),
        ("04",  "DEKAYELLOW · PATARMOR",    (250, 208, 40)),
        ("05",  "DEKAPINK · PATSIGNER",     (246, 108, 184)),
    ]
    for i, (num, title, col) in enumerate(rangers):
        y0 = 198 + i * 82
        dr.rectangle((1430, y0, 1980, y0 + 66), fill=(16, 36, 68, 255), outline=col + (255,), width=4)
        dr.rectangle((1430, y0, 1528, y0 + 66), fill=col + (255,))
        draw_centered(dr, (1479, y0 + 33), num, get_font(34, True), (10, 14, 24, 255))
        dr.text((1548, y0 + 18), title, font=get_font(26, True), fill=(242, 248, 255, 255))

    img.save(os.path.join(OUT_DIR, "tex_int_dekaroom_wide.png"))


def make_cutaway_map():
    S = 1024
    img = Image.new("RGBA", (S, S), (8, 16, 32, 255))
    dr = ImageDraw.Draw(img)
    for g in range(0, S, 32):
        dr.line((g, 0, g, S), fill=(18, 42, 76, 255), width=1)
        dr.line((0, g, S, g), fill=(18, 42, 76, 255), width=1)
    dr.rectangle((14, 14, S - 14, S - 14), outline=(58, 198, 255, 255), width=6)
    draw_centered(dr, (S // 2, 52), "DEKABASE HQ · 68.0M FLOOR DIRECTORY", get_font(40, True), (245, 250, 255, 255))
    draw_centered(dr, (S // 2, 100), "◀ CẦU THANG BỘ (VÀNG)   |   THANG MÁY KÍNH (XANH) ▶", get_font(26, True), (112, 226, 255, 255))

    tower = [(340, 155), (684, 155), (750, 305), (810, 305), (810, 560), (860, 620), (860, 885), (164, 885), (164, 620), (214, 560), (214, 305), (274, 305)]
    dr.polygon(tower, fill=(14, 34, 66, 255))
    dr.line(tower + [tower[0]], fill=(92, 212, 255, 255), width=5)

    dr.rectangle((245, 225, 345, 872), fill=(52, 42, 18, 255), outline=(252, 192, 50, 255), width=5)
    dr.rectangle((679, 225, 779, 872), fill=(16, 78, 118, 255), outline=(66, 236, 255, 255), width=5)

    floors = [
        (258, "F5 · 48m", "BUỒNG LÁI CHỈ HUY (COCKPIT)",  (255, 198, 56)),
        (378, "F4 · 40m", "SẢNH KÍNH XANH ATRIUM",        (68, 228, 255)),
        (518, "F3 · 28m", "ĐẠI SẢNH DEKAROOM (PHIM)",     (110, 196, 255)),
        (692, "F2 · 12m", "SWAN'S LAB & LÒ PHẢN ỨNG",     (128, 226, 218)),
        (834, "F1 ·  0m", "ĐẠI SẢNH & HANGAR (3 CỬA NHỎ)",(92, 248, 168)),
    ]
    for fy, code, label, col in floors:
        dr.line((185, fy, 839, fy), fill=col + (255,), width=4)
        dr.rectangle((366, fy - 34, 658, fy + 10), fill=(10, 24, 48, 255), outline=col + (255,), width=3)
        draw_centered(dr, (512, fy - 12), code, get_font(26, True), col + (255,))
        draw_centered(dr, (512, fy + 28), label, get_font(20, True), (235, 245, 255, 255))

    draw_centered(dr, (295, 938), "◀ THANG BỘ 3,2M", get_font(28, True), (252, 192, 50, 255))
    draw_centered(dr, (729, 938), "THANG MÁY 4,2M ▶", get_font(28, True), (66, 236, 255, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_cutaway_map.png"))


def make_tactical_screen():
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (7, 16, 30, 255))
    dr = ImageDraw.Draw(img)
    for g in range(0, W, 32):
        dr.line((g, 0, g, H), fill=(16, 40, 68, 255), width=1)
    for g in range(0, H, 32):
        dr.line((0, g, W, g), fill=(16, 40, 68, 255), width=1)
    dr.rectangle((10, 10, W - 10, H - 10), outline=(56, 200, 255, 255), width=5)
    rcx, rcy = 240, 275
    for r in (55, 110, 165):
        dr.ellipse((rcx - r, rcy - r, rcx + r, rcy + r), outline=(48, 215, 200, 255), width=3)
    dr.line((rcx - 175, rcy, rcx + 175, rcy), fill=(48, 215, 200, 255), width=2)
    dr.line((rcx, rcy - 175, rcx, rcy + 175), fill=(48, 215, 200, 255), width=2)
    dr.polygon([(rcx, rcy), (rcx + 120, rcy - 115), (rcx + 158, rcy - 45)], fill=(40, 230, 190, 95))
    dr.text((46, 24), "S.P.D. EARTH BRANCH · TACTICAL GRID & BASE TELEMETRY", font=get_font(28, True), fill=(120, 230, 255, 255))
    bars = [
        ("ANUBICIUM REACTOR", 0.96, (70, 235, 195)),
        ("TURBOLIFT CORE F1-F5", 1.00, (70, 195, 255)),
        ("3x ENTRY AIRLOCKS", 1.00, (250, 205, 65)),
        ("COCKPIT LINK READY", 1.00, (95, 248, 130)),
    ]
    for i, (lbl, frac, col) in enumerate(bars):
        y0 = 115 + i * 88
        dr.text((470, y0), lbl, font=get_font(25, True), fill=(225, 242, 255, 255))
        dr.rectangle((470, y0 + 36, 965, y0 + 64), fill=(18, 36, 62, 255), outline=(80, 160, 215, 255), width=2)
        dr.rectangle((474, y0 + 40, int(474 + 487 * frac), y0 + 60), fill=col + (255,))
    img.save(os.path.join(OUT_DIR, "tex_int_tactical_screen.png"))


def height_to_normal_map(h_img, strength=2.6):
    """Convert a grayscale height PIL Image into a crisp OpenGL tangent-space Normal map."""
    h = np.asarray(h_img.convert("L"), dtype=np.float32) / 255.0
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    nz = np.ones_like(h)
    nx = -dx
    ny = dy  # OpenGL +Y up
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack(((nx * inv * 0.5 + 0.5), (ny * inv * 0.5 + 0.5), (nz * inv * 0.5 + 0.5)), axis=-1)
    return Image.fromarray(np.clip(rgb * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def save_orm_map(ao_img, rough_img, metal_img, out_name):
    """Pack glTF 2.0 ORM texture: R = Ambient Occlusion, G = Roughness, B = Metallic."""
    r = ao_img.convert("L")
    g = rough_img.convert("L")
    b = metal_img.convert("L")
    Image.merge("RGB", (r, g, b)).save(os.path.join(OUT_DIR, out_name))


def make_pbr_wall_panel():
    """Authentic SPD Base.jpg (#13) brushed architectural alloy wall plating with seams, rivets & ORM map."""
    S = 1024
    rng = np.random.default_rng(101)
    grain = np.repeat(rng.normal(0.0, 3.6, (S, S // 4)), 4, axis=1)
    base = np.clip(198 + grain, 174, 218).astype(np.uint8)
    alb = np.stack([base - 10, base - 3, np.clip(base + 8, 0, 255)], axis=-1)
    img = Image.fromarray(alb, mode="RGB")
    dr = ImageDraw.Draw(img)

    h_img = Image.new("L", (S, S), 185)
    hdr = ImageDraw.Draw(h_img)
    ao_img = Image.new("L", (S, S), 245)
    adr = ImageDraw.Draw(ao_img)
    r_arr = np.clip(92 + grain * 2.2, 66, 128).astype(np.uint8)  # satin brushed alloy ~0.36 roughness
    r_img = Image.fromarray(r_arr, mode="L")
    rdr = ImageDraw.Draw(r_img)
    m_img = Image.new("L", (S, S), 82)  # ~0.32 metallic coated alloy
    mdr = ImageDraw.Draw(m_img)

    for x in (0, 512):
        dr.rectangle((x, 0, x + 7, S), fill=(76, 88, 106))
        dr.rectangle((x + 7, 0, x + 11, S), fill=(228, 238, 248))
        hdr.rectangle((x, 0, x + 8, S), fill=38)
        adr.rectangle((x - 4, 0, x + 12, S), fill=95)
        rdr.rectangle((x, 0, x + 8, S), fill=205)
        mdr.rectangle((x, 0, x + 8, S), fill=25)
    for y in (0, 340, 680):
        dr.rectangle((0, y, S, y + 7), fill=(76, 88, 106))
        dr.rectangle((0, y + 7, S, y + 11), fill=(228, 238, 248))
        hdr.rectangle((0, y, S, y + 8), fill=38)
        adr.rectangle((0, y - 4, S, y + 12), fill=95)
        rdr.rectangle((0, y, S, y + 8), fill=205)
        mdr.rectangle((0, y, S, y + 8), fill=25)
    for px in (34, 546):
        for py in (36, 376, 716):
            pw, ph = 446, 272
            dr.rectangle((px, py, px + pw, py + ph), outline=(136, 150, 170), width=3)
            hdr.rectangle((px, py, px + pw, py + ph), outline=110, width=4)
            adr.rectangle((px, py, px + pw, py + ph), outline=165, width=5)
            if py == 716:
                for vi in range(7):
                    vy = py + 150 + vi * 14
                    dr.rectangle((px + 34, vy, px + 180, vy + 6), fill=(62, 74, 92))
                    hdr.rectangle((px + 34, vy, px + 180, vy + 6), fill=32)
                    adr.rectangle((px + 32, vy - 2, px + 182, vy + 8), fill=70)
                    rdr.rectangle((px + 34, vy, px + 180, vy + 6), fill=220)
            for bx in (px + 14, px + pw - 14):
                for by in (py + 14, py + ph - 14):
                    dr.ellipse((bx - 5, by - 5, bx + 5, by + 5), fill=(108, 122, 142))
                    hdr.ellipse((bx - 5, by - 5, bx + 5, by + 5), fill=90)
                    adr.ellipse((bx - 6, by - 6, bx + 6, by + 6), fill=115)
                    mdr.ellipse((bx - 5, by - 5, bx + 5, by + 5), fill=195)
    img.save(os.path.join(OUT_DIR, "tex_pbr_wall_panel.png"))
    height_to_normal_map(h_img.filter(ImageFilter.GaussianBlur(1.0)), strength=3.0).save(os.path.join(OUT_DIR, "tex_pbr_wall_panel_nrm.png"))
    save_orm_map(ao_img.filter(ImageFilter.GaussianBlur(2.0)), r_img, m_img, "tex_pbr_wall_panel_orm.png")


def make_pbr_steel_bulkhead():
    """Authentic Command Room (#1, #11, #15) gunmetal-blue ribbed steel bulkhead walls w/ ORM map."""
    S = 1024
    rng = np.random.default_rng(202)
    grain = np.repeat(rng.normal(0.0, 3.2, (S // 4, S)), 4, axis=0)
    b = np.clip(98 + grain, 72, 128).astype(np.uint8)
    alb = np.stack([np.clip(b - 14, 0, 255), np.clip(b - 4, 0, 255), np.clip(b + 18, 0, 255)], axis=-1)
    img = Image.fromarray(alb, mode="RGB")
    dr = ImageDraw.Draw(img)
    h_img = Image.new("L", (S, S), 150)
    hdr = ImageDraw.Draw(h_img)
    ao_img = Image.new("L", (S, S), 235)
    adr = ImageDraw.Draw(ao_img)
    r_img = Image.fromarray(np.clip(82 + grain * 2.4, 52, 120).astype(np.uint8), mode="L")
    rdr = ImageDraw.Draw(r_img)
    m_img = Image.new("L", (S, S), 165)  # ~0.65 brushed architectural steel!
    mdr = ImageDraw.Draw(m_img)

    for i in range(0, S, 128):
        dr.rectangle((i, 0, i + 26, S), fill=(128, 144, 168))
        dr.rectangle((i + 26, 0, i + 36, S), fill=(42, 52, 68))
        dr.rectangle((i + 118, 0, i + 128, S), fill=(42, 52, 68))
        hdr.rectangle((i, 0, i + 26, S), fill=232)
        hdr.rectangle((i + 26, 0, i + 36, S), fill=34)
        hdr.rectangle((i + 118, 0, i + 128, S), fill=34)
        adr.rectangle((i + 24, 0, i + 38, S), fill=80)
        adr.rectangle((i + 116, 0, i + 128, S), fill=80)
        rdr.rectangle((i, 0, i + 26, S), fill=58)   # raised rib catches crisp specular sheen!
        rdr.rectangle((i + 26, 0, i + 36, S), fill=195)
        mdr.rectangle((i, 0, i + 26, S), fill=215)
    for y in (0, 256, 512, 768):
        dr.rectangle((0, y, S, y + 12), fill=(50, 60, 78))
        dr.rectangle((0, y + 12, S, y + 18), fill=(144, 160, 184))
        hdr.rectangle((0, y, S, y + 12), fill=30)
        adr.rectangle((0, y - 3, S, y + 15), fill=82)
        rdr.rectangle((0, y, S, y + 12), fill=200)
        for rx in range(44, S, 128):
            dr.ellipse((rx - 4, y + 28, rx + 4, y + 36), fill=(62, 74, 94))
            hdr.ellipse((rx - 4, y + 28, rx + 4, y + 36), fill=82)
    img.save(os.path.join(OUT_DIR, "tex_pbr_steel_bulkhead.png"))
    height_to_normal_map(h_img.filter(ImageFilter.GaussianBlur(1.1)), strength=3.6).save(os.path.join(OUT_DIR, "tex_pbr_steel_bulkhead_nrm.png"))
    save_orm_map(ao_img.filter(ImageFilter.GaussianBlur(2.2)), r_img, m_img, "tex_pbr_steel_bulkhead_orm.png")


def make_pbr_floor_grid():
    """Authentic SPD Base.jpg (#13) & Command Room (#15) glossy dark-slate slotted metallic deck tiles w/ ORM!
    Polished tile centers (roughness ~0.18) catch SSR floor reflections while seams stay dark matte!
    """
    S = 1024
    rng = np.random.default_rng(303)
    noise = rng.normal(0.0, 2.8, (S, S))
    b = np.clip(74 + noise, 54, 96).astype(np.uint8)
    alb = np.stack([np.clip(b - 9, 0, 255), np.clip(b - 2, 0, 255), np.clip(b + 14, 0, 255)], axis=-1)
    img = Image.fromarray(alb, mode="RGB")
    dr = ImageDraw.Draw(img)
    h_img = Image.new("L", (S, S), 180)
    hdr = ImageDraw.Draw(h_img)
    ao_img = Image.new("L", (S, S), 245)
    adr = ImageDraw.Draw(ao_img)
    # Glossy metallic floor tiles (~0.18 roughness) -> catches rich film-set reflections in Godot SSR!
    r_img = Image.fromarray(np.clip(48 + noise * 2.5, 32, 74).astype(np.uint8), mode="L")
    rdr = ImageDraw.Draw(r_img)
    m_img = Image.new("L", (S, S), 145)  # ~0.57 metallic sheen
    mdr = ImageDraw.Draw(m_img)

    step = 256
    for gx in range(0, S, step):
        dr.rectangle((gx, 0, gx + 7, S), fill=(28, 34, 46))
        hdr.rectangle((gx, 0, gx + 7, S), fill=30)
        adr.rectangle((gx - 4, 0, gx + 11, S), fill=75)
        rdr.rectangle((gx, 0, gx + 7, S), fill=215)
        mdr.rectangle((gx, 0, gx + 7, S), fill=30)
    for gy in range(0, S, step):
        dr.rectangle((0, gy, S, gy + 7), fill=(28, 34, 46))
        hdr.rectangle((0, gy, S, gy + 7), fill=30)
        adr.rectangle((0, gy - 4, S, gy + 11), fill=75)
        rdr.rectangle((0, gy, S, gy + 7), fill=215)
        mdr.rectangle((0, gy, S, gy + 7), fill=30)
    for ty in range(0, S, step):
        for tx in range(0, S, step):
            dr.rectangle((tx + 14, ty + 14, tx + step - 14, ty + step - 14), outline=(98, 114, 138), width=2)
            hdr.rectangle((tx + 14, ty + 14, tx + step - 14, ty + step - 14), outline=212, width=2)
            for ry in range(ty + 36, ty + step - 28, 36):
                for rx in range(tx + 34, tx + step - 28, 56):
                    dr.rectangle((rx, ry, rx + 28, ry + 7), fill=(104, 120, 144))
                    hdr.rectangle((rx, ry, rx + 28, ry + 7), fill=238)
                    rdr.rectangle((rx, ry, rx + 28, ry + 7), fill=96)   # raised anti-slip bars slightly rougher
                    mdr.rectangle((rx, ry, rx + 28, ry + 7), fill=195)
            for cx, cy in ((tx + 22, ty + 22), (tx + step - 22, ty + 22), (tx + 22, ty + step - 22), (tx + step - 22, ty + step - 22)):
                dr.ellipse((cx - 4, cy - 4, cx + 4, cy + 4), fill=(40, 48, 62))
                hdr.ellipse((cx - 4, cy - 4, cx + 4, cy + 4), fill=55)
                adr.ellipse((cx - 5, cy - 5, cx + 5, cy + 5), fill=110)
    img.save(os.path.join(OUT_DIR, "tex_pbr_floor_grid.png"))
    height_to_normal_map(h_img.filter(ImageFilter.GaussianBlur(0.9)), strength=3.2).save(os.path.join(OUT_DIR, "tex_pbr_floor_grid_nrm.png"))
    save_orm_map(ao_img.filter(ImageFilter.GaussianBlur(2.0)), r_img, m_img, "tex_pbr_floor_grid_orm.png")


def make_pbr_hangar_deck():
    """Authentic Hangar Hall (#24) satin epoxy industrial concrete-steel deck w/ ORM wear & joints."""
    S = 1024
    rng = np.random.default_rng(404)
    n1 = rng.normal(0.0, 5.2, (S, S))
    n2 = np.repeat(np.repeat(rng.normal(0.0, 6.2, (S // 8, S // 8)), 8, axis=0), 8, axis=1)
    b = np.clip(58 + n1 + n2, 38, 84).astype(np.uint8)
    alb = np.stack([b - 4, b, b + 8], axis=-1)
    img = Image.fromarray(alb, mode="RGB")
    dr = ImageDraw.Draw(img)
    h_img = Image.new("L", (S, S), 160)
    hdr = ImageDraw.Draw(h_img)
    ao_img = Image.new("L", (S, S), 240)
    adr = ImageDraw.Draw(ao_img)
    r_img = Image.fromarray(np.clip(115 + n2 * 3.5, 72, 175).astype(np.uint8), mode="L")
    rdr = ImageDraw.Draw(r_img)
    m_img = Image.new("L", (S, S), 48)

    for g in (0, 512):
        dr.rectangle((g, 0, g + 8, S), fill=(24, 28, 36))
        dr.rectangle((0, g, S, g + 8), fill=(24, 28, 36))
        hdr.rectangle((g, 0, g + 8, S), fill=32)
        hdr.rectangle((0, g, S, g + 8), fill=32)
        adr.rectangle((g - 4, 0, g + 12, S), fill=85)
        adr.rectangle((0, g - 4, S, g + 12), fill=85)
        rdr.rectangle((g, 0, g + 8, S), fill=225)
        rdr.rectangle((0, g, S, g + 8), fill=225)
    for cx, cy in ((256, 256), (768, 256), (256, 768), (768, 768)):
        dr.rectangle((cx - 38, cy - 3, cx + 38, cy + 3), fill=(134, 148, 166))
        dr.rectangle((cx - 3, cy - 38, cx + 3, cy + 38), fill=(134, 148, 166))
    for sx in range(-S, S * 2, 64):
        dr.polygon([(sx, 0), (sx + 32, 0), (sx + 10, 34), (sx - 22, 34)], fill=(216, 156, 24))
    dr.rectangle((0, 34, S, 40), fill=(24, 28, 36))
    img.save(os.path.join(OUT_DIR, "tex_pbr_hangar_deck.png"))
    height_to_normal_map(h_img.filter(ImageFilter.GaussianBlur(1.2)), strength=2.8).save(os.path.join(OUT_DIR, "tex_pbr_hangar_deck_nrm.png"))
    save_orm_map(ao_img.filter(ImageFilter.GaussianBlur(2.0)), r_img, m_img, "tex_pbr_hangar_deck_orm.png")


def make_pbr_console_keys():
    """Authentic SPD Base 7 & 8 (#3, #14) backlit sci-fi police tactile keyboard & telemetry strip."""
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (22, 28, 38, 255))
    dr = ImageDraw.Draw(img)
    dr.rectangle((6, 6, W - 6, H - 6), outline=(112, 134, 162, 255), width=6)

    # Top diagnostic bar + signature green S.P.D. console badge (#3 SPD Base 8!)
    dr.rectangle((22, 20, 740, 170), fill=(12, 22, 38, 255), outline=(64, 178, 232, 255), width=3)
    for bx in range(42, 720, 26):
        bh = 24 + ((bx * 37) % 108)
        col = (248, 186, 46, 255) if bx % 78 == 0 else ((52, 218, 248, 255) if bx % 52 == 0 else (76, 232, 138, 255))
        dr.rectangle((bx, 156 - bh, bx + 16, 156), fill=col)
    # Signature bright emerald S.P.D. plaque on top-right
    dr.rectangle((762, 24, W - 24, 166), fill=(18, 148, 72, 255), outline=(190, 255, 215, 255), width=4)
    draw_centered(dr, (881, 78), "S.P.D.", get_font(56, True), (242, 255, 246, 255))
    draw_centered(dr, (881, 132), "ONLINE", get_font(24, True), (210, 255, 225, 255))

    # Lower densely packed tactile illuminated keyboard matrix
    palette = [(52, 206, 252), (250, 186, 42), (242, 68, 56), (76, 236, 132), (170, 204, 236), (44, 118, 212)]
    for row in range(6):
        y0 = 198 + row * 48
        for col_i in range(18):
            x0 = 28 + col_i * 53
            c = palette[(row * 5 + col_i * 3) % len(palette)]
            if (row + col_i) % 4 == 0:
                c = (52, 68, 92)
            dr.rectangle((x0, y0, x0 + 42, y0 + 34), fill=c + (255,), outline=(14, 18, 26, 255), width=2)
    img.save(os.path.join(OUT_DIR, "tex_pbr_console_keys.png"))


def make_spd_arch_logo():
    """Authentic Command Room (#1, #11, #15, #17, #22) glowing cobalt-cyan 'S.P.D.' arch header."""
    W, H = 1024, 256
    img = Image.new("RGBA", (W, H), (8, 18, 42, 255))
    dr = ImageDraw.Draw(img)
    dr.rectangle((10, 10, W - 10, H - 10), fill=(10, 28, 72, 255), outline=(66, 198, 255, 255), width=8)
    # Soft backlit horizontal glow bands
    for gy in range(28, H - 28, 16):
        dr.line((26, gy, W - 26, gy), fill=(16, 48, 116, 255), width=3)
    draw_centered(dr, (W // 2, H // 2 - 4), "S . P . D .", get_font(148, True), (108, 226, 255, 255))
    draw_centered(dr, (W // 2, H // 2 - 4), "S . P . D .", get_font(142, True), (220, 248, 255, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_spd_arch_logo.png"))


def make_spd_shield_wall():
    """Authentic Toei DekaRoom (#2 dekaroom_tv1_02.jpg & #13 SPD Base.jpg) metallic S.P.D. Police Shield plaque."""
    S = 1024
    img = Image.new("RGBA", (S, S), (18, 24, 34, 255))
    dr = ImageDraw.Draw(img)
    cx, cy = S // 2, S // 2
    sh_out = [
        (cx, 54), (cx + 350, 148), (cx + 392, 390),
        (cx + 320, 710), (cx, 966),
        (cx - 320, 710), (cx - 392, 390), (cx - 350, 148),
    ]
    sh_in = [
        (cx, 104), (cx + 306, 186), (cx + 342, 396),
        (cx + 278, 678), (cx, 906),
        (cx - 278, 678), (cx - 342, 396), (cx - 306, 186),
    ]
    dr.polygon(sh_out, fill=(214, 226, 240, 255), outline=(92, 110, 134, 255))
    dr.polygon(sh_in, fill=(14, 36, 86, 255))
    dr.line(sh_in + [sh_in[0]], fill=(246, 204, 62, 255), width=14)
    # Stylized S.P.D. Anubian Police Dog Head Silhouette inside the shield (#2 Toei!)
    dog = [
        (cx - 110, 560), (cx - 125, 390), (cx - 165, 270), (cx - 65, 345),
        (cx + 15, 330), (cx + 165, 420), (cx + 145, 485), (cx + 45, 515),
        (cx + 80, 610), (cx - 10, 650), (cx - 110, 560),
    ]
    dr.polygon(dog, fill=(224, 236, 248, 255))
    dr.polygon([(cx + 18, 405), (cx + 76, 422), (cx + 42, 444)], fill=(252, 200, 48, 255))
    draw_centered(dr, (cx, 238), "S.P.D. · POLICE", get_font(62, True), (244, 249, 255, 255))
    draw_centered(dr, (cx, 742), "SPECIAL POLICE", get_font(54, True), (112, 224, 255, 255))
    draw_centered(dr, (cx, 812), "DEKARANGER", get_font(46, True), (248, 208, 72, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_spd_shield_wall.png"))


def make_holo_table():
    """Authentic Command Room (#15, #19, #21, #22) glowing octagonal holographic briefing tabletop."""
    S = 1024
    img = Image.new("RGBA", (S, S), (12, 68, 108, 255))
    dr = ImageDraw.Draw(img)
    cx, cy = S // 2, S // 2
    for g in range(0, S, 32):
        dr.line((g, 0, g, S), fill=(26, 128, 174, 255), width=2)
        dr.line((0, g, S, g), fill=(26, 128, 174, 255), width=2)
    # Bright octagonal framing border
    oct_pts = []
    for i in range(8):
        a = math.radians(22.5 + i * 45)
        oct_pts.append((cx + math.cos(a) * 475, cy + math.sin(a) * 475))
    dr.polygon(oct_pts, fill=(18, 92, 140, 255))
    dr.line(oct_pts + [oct_pts[0]], fill=(148, 246, 255, 255), width=16)
    # Concentric Earth Sector Hologram Rings & City Grid
    for r, w in ((380, 6), (290, 4), (195, 6), (95, 4)):
        dr.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(126, 244, 255, 255), width=w)
    for a in range(0, 360, 30):
        rad = math.radians(a)
        dr.line((cx + math.cos(rad) * 95, cy + math.sin(rad) * 95, cx + math.cos(rad) * 395, cy + math.sin(rad) * 395), fill=(72, 214, 248, 255), width=3)
    # Tactical city block nodes + red Alienizer alert pins
    for px, py, sz in ((380, 340, 28), (640, 410, 34), (470, 650, 30), (610, 640, 24)):
        dr.rectangle((px - sz, py - sz, px + sz, py + sz), outline=(180, 252, 255, 255), width=4)
    for ax, ay in ((560, 360), (410, 580)):
        dr.ellipse((ax - 18, ay - 18, ax + 18, ay + 18), fill=(255, 86, 62, 255), outline=(255, 240, 210, 255), width=4)
    draw_centered(dr, (cx, cy - 26), "S.P.D.", get_font(86, True), (235, 252, 255, 255))
    draw_centered(dr, (cx, cy + 40), "TACTICAL BRIEFING", get_font(30, True), (158, 246, 255, 255))
    draw_centered(dr, (cx, 130), "MEGALOPOLIS EARTH BRANCH · LIVE HOLO-LINK", get_font(28, True), (218, 250, 255, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_holo_table.png"))


def make_hangar_blastdoor():
    """Authentic giant ribbed steel DekaMachine Launch Bay Blast Door with hazard chevrons."""
    S = 1024
    img = Image.new("RGBA", (S, S), (58, 66, 78, 255))
    dr = ImageDraw.Draw(img)
    # Heavy horizontal armored blast door slats
    for y in range(0, S - 140, 88):
        dr.rectangle((16, y + 6, S - 16, y + 78), fill=(76, 86, 102, 255), outline=(34, 40, 50, 255), width=5)
        dr.line((24, y + 14, S - 24, y + 14), fill=(116, 128, 146, 255), width=3)
    # Vertical center seam & hydraulic lock plates
    dr.rectangle((S // 2 - 8, 0, S // 2 + 8, S), fill=(26, 30, 38, 255))
    dr.rectangle((190, 260, S - 190, 520), fill=(16, 44, 96, 255), outline=(244, 194, 44, 255), width=8)
    draw_centered(dr, (S // 2, 344), "S.P.D. LAUNCH BAY", get_font(62, True), (242, 248, 255, 255))
    draw_centered(dr, (S // 2, 440), "DEKAMACHINE SCRAMBLE", get_font(42, True), (252, 206, 62, 255))
    # Bold yellow-black industrial hazard chevrons along bottom 140px
    dr.rectangle((0, S - 140, S, S), fill=(24, 26, 30, 255))
    for sx in range(-S, S * 2, 96):
        dr.polygon([(sx, S - 134), (sx + 48, S - 134), (sx + 10, S), (sx - 38, S)], fill=(246, 182, 28, 255))
    dr.rectangle((0, S - 146, S, S - 134), fill=(18, 20, 24, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_hangar_blastdoor.png"))


def make_e012_wall_mural():
    """Authentic Toei Ep.49 (e_012.jpg) bold sloped hangar tunnel wall graphic: giant outlined S.P.D. & safety bar."""
    W, H = 1536, 384
    img = Image.new("RGBA", (W, H), (186, 196, 208, 255))
    dr = ImageDraw.Draw(img)
    # Brushed panel seams
    for x in range(0, W, 384):
        dr.line((x, 0, x, H), fill=(110, 122, 138, 255), width=5)
    dr.rectangle((0, 0, W, 34), fill=(22, 62, 140, 255))
    dr.rectangle((0, H - 46, W, H), fill=(26, 30, 38, 255))
    for sx in range(-W, W * 2, 72):
        dr.polygon([(sx, H - 42), (sx + 36, H - 42), (sx + 18, H), (sx - 18, H)], fill=(238, 178, 32, 255))
    # Huge bold italic S.P.D. Earth Branch tunnel stencil
    dr.text((48, 52), "S.P.D.", font=get_font(192, True), fill=(18, 28, 48, 255))
    dr.text((56, 58), "S.P.D.", font=get_font(192, True), fill=(24, 72, 162, 255))
    dr.rectangle((700, 68, W - 44, 266), fill=(18, 30, 52, 255), outline=(44, 152, 232, 255), width=6)
    draw_centered(dr, ((700 + W - 44) // 2, 128), "DEKABASE HANGAR SECTOR", get_font(44, True), (238, 246, 255, 255))
    draw_centered(dr, ((700 + W - 44) // 2, 206), "BAYS 01-05 · PATROL LAUNCH CORRIDOR", get_font(28, True), (108, 224, 255, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_e012_wall_spd.png"))


def make_drop_monitor():
    """Authentic SPD Base 9.jpg (#9) overhead drop-down multi-badge tactical status monitor pod."""
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (10, 18, 34, 255))
    dr = ImageDraw.Draw(img)
    dr.rectangle((10, 10, W - 10, H - 10), fill=(12, 24, 48, 255), outline=(66, 200, 255, 255), width=7)
    dr.rectangle((22, 22, W - 22, 92), fill=(18, 52, 114, 255))
    draw_centered(dr, (W // 2, 57), "S.P.D. CENTRAL TELEMETRY · ACTIVE SQUAD FEED", get_font(34, True), (225, 248, 255, 255))
    # 4 mini suspect/diagnostic window tiles + central S.P.D. badge (exact SPD Base 9.jpg layout!)
    panels = [
        (36,  114, 280, 310, (242, 68, 54),  "ALERT FEED"),
        (304, 114, 512, 310, (52, 178, 255), "S.P.D. NET"),
        (536, 114, 744, 310, (68, 228, 134), "UNIT SYNC"),
        (768, 114, 988, 310, (250, 198, 48), "JUDGEMENT"),
    ]
    for x0, y0, x1, y1, col, lbl in panels:
        dr.rectangle((x0, y0, x1, y1), fill=(14, 30, 56, 255), outline=col + (255,), width=4)
        dr.rectangle((x0, y0, x1, y0 + 38), fill=col + (255,))
        draw_centered(dr, ((x0 + x1) // 2, y0 + 19), lbl, get_font(22, True), (10, 14, 24, 255))
        for ri in range(4):
            ry = y0 + 56 + ri * 32
            bw = int((x1 - x0 - 28) * (0.45 + 0.14 * ((ri * 3 + x0) % 4)))
            dr.rectangle((x0 + 14, ry, x0 + 14 + bw, ry + 16), fill=col + (255,))
    # Lower waveform & status strip
    dr.rectangle((36, 336, W - 36, H - 30), fill=(8, 20, 38, 255), outline=(56, 180, 232, 255), width=3)
    pts = [(48 + i * 24, 412 + int(math.sin(i * 0.55) * 38)) for i in range(39)]
    dr.line(pts, fill=(76, 246, 212, 255), width=5)
    img.save(os.path.join(OUT_DIR, "tex_int_drop_monitor.png"))


def make_armory_locker():
    """Illuminated S.P.D. Ranger Suit & Helmet Armory Locker glass display (`01`-`05` + `100`)."""
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (14, 22, 36, 255))
    dr = ImageDraw.Draw(img)
    units = [
        ("100", "MASTER", (42, 134, 252)),
        ("01",  "RED",    (238, 46, 46)),
        ("02",  "BLUE",   (44, 146, 252)),
        ("03",  "GREEN",  (42, 208, 108)),
        ("04",  "YELLOW", (248, 204, 40)),
        ("05",  "PINK",   (242, 106, 180)),
    ]
    cw = W // len(units)
    for i, (num, nm, col) in enumerate(units):
        x0 = i * cw + 8
        x1 = (i + 1) * cw - 8
        dr.rectangle((x0, 12, x1, H - 12), fill=(10, 20, 38, 255), outline=col + (255,), width=5)
        dr.rectangle((x0 + 6, 18, x1 - 6, 86), fill=col + (255,))
        draw_centered(dr, ((x0 + x1) // 2, 52), num, get_font(44, True), (10, 14, 24, 255))
        # Stylized illuminated helmet & chest armor silhouette inside glass locker
        cx = (x0 + x1) // 2
        dr.ellipse((cx - 38, 118, cx + 38, 198), fill=col + (255,), outline=(235, 246, 255, 255), width=3)
        dr.rectangle((cx - 28, 144, cx + 28, 166), fill=(12, 16, 24, 255))
        dr.polygon([(cx - 48, 218), (cx + 48, 218), (cx + 38, 370), (cx - 38, 370)], fill=col + (255,))
        dr.rectangle((cx - 48, 218, cx - 8, 370), fill=(26, 32, 46, 255))
        dr.rectangle((cx - 42, 260, cx + 42, 282), fill=(242, 246, 252, 255))
        draw_centered(dr, (cx, 412), nm, get_font(26, True), (235, 245, 255, 255))
        dr.rectangle((x0 + 18, 444, x1 - 18, 474), fill=(20, 148, 86, 255))
        draw_centered(dr, (cx, 459), "READY", get_font(18, True), (240, 255, 245, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_armory_locker.png"))


def make_floor_spd_stencil():
    """Authentic Command Room 4.jpg (#5) dark glossy metallic deck w/ bold stenciled 'S.P.D.' floor graphic."""
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (22, 32, 48, 255))
    dr = ImageDraw.Draw(img)
    for g in range(0, W, 128):
        dr.line((g, 0, g, H), fill=(32, 46, 68, 255), width=3)
    for g in range(0, H, 128):
        dr.line((0, g, W, g), fill=(32, 46, 68, 255), width=3)
    dr.rectangle((16, 16, W - 16, H - 16), outline=(56, 152, 212, 255), width=6)
    draw_centered(dr, (W // 2, H // 2 - 22), "S . P . D .", get_font(174, True), (58, 92, 138, 255))
    draw_centered(dr, (W // 2, H - 86), "SPECIAL POLICE DEKARANGER · COMMAND DECK", get_font(30, True), (82, 168, 224, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_floor_spd_stencil.png"))


def make_bioscan_holo():
    """Translucent glowing cyan anatomical & DekaBase wireframe blueprint for F2 Swan's Lab Bio-Scan Pod."""
    W, H = 512, 1024
    img = Image.new("RGBA", (W, H), (8, 42, 68, 175))
    dr = ImageDraw.Draw(img)
    for y in range(0, H, 32):
        dr.line((0, y, W, y), fill=(36, 168, 218, 150), width=2)
    dr.rectangle((12, 12, W - 12, H - 12), outline=(108, 242, 255, 255), width=6)
    draw_centered(dr, (W // 2, 56), "SWAN LAB · BIO-SCAN", get_font(34, True), (195, 250, 255, 255))
    # DNA double helix + humanoid biometric scan rings
    for i in range(36):
        yy = 130 + i * 20
        x1 = W // 2 + int(math.sin(i * 0.42) * 110)
        x2 = W // 2 - int(math.sin(i * 0.42) * 110)
        dr.line((x1, yy, x2, yy), fill=(72, 232, 248, 220), width=3)
        dr.ellipse((x1 - 7, yy - 7, x1 + 7, yy + 7), fill=(180, 252, 255, 255))
        dr.ellipse((x2 - 7, yy - 7, x2 + 7, yy + 7), fill=(88, 220, 255, 255))
    draw_centered(dr, (W // 2, H - 72), "ANUBICIUM CELL SYNC: 99.8%", get_font(26, True), (120, 252, 198, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_bioscan_holo.png"))


def make_arcade_sim_screen():
    """Glowing S.P.D. Combat & Driving Simulator Cabinet Screen for F4 Rec Lounge (SPD Base 6.jpg!)."""
    W, H = 512, 512
    img = Image.new("RGBA", (W, H), (10, 18, 38, 255))
    dr = ImageDraw.Draw(img)
    dr.rectangle((8, 8, W - 8, H - 8), outline=(62, 212, 255, 255), width=8)
    dr.rectangle((20, 20, W - 20, 96), fill=(22, 68, 162, 255))
    draw_centered(dr, (W // 2, 58), "S.P.D. SIMULATOR", get_font(42, True), (255, 226, 82, 255))
    # Perspective synth/tactical pursuit highway grid
    for i in range(-4, 5):
        dr.line((W // 2 + i * 18, 210, W // 2 + i * 90, H - 24), fill=(52, 208, 255, 255), width=3)
    for hy in (240, 285, 345, 420):
        dr.line((24, hy, W - 24, hy), fill=(52, 208, 255, 255), width=3)
    dr.ellipse((W // 2 - 48, 130, W // 2 + 48, 226), outline=(255, 76, 56, 255), width=6)
    draw_centered(dr, (W // 2, 178), "TARGET", get_font(22, True), (255, 190, 120, 255))
    draw_centered(dr, (W // 2, H - 56), "READY PLAYER · B-SQUAD", get_font(26, True), (126, 250, 172, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_arcade_sim.png"))


def make_swat_armory():
    """Authentic 2004 Dekaranger S.W.A.T. Tactical Weapon Rack (D-Revolver, D-Magnum, S.W.A.T. Vest, SP License)."""
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (12, 20, 34, 255))
    dr = ImageDraw.Draw(img)
    dr.rectangle((10, 10, W - 10, H - 10), fill=(10, 18, 32, 255), outline=(56, 194, 255, 255), width=6)
    dr.rectangle((18, 18, W - 18, 80), fill=(18, 52, 114, 255))
    draw_centered(dr, (W // 2, 49), "S.P.D. S.W.A.T. TACTICAL ARMORY · EARTH BRANCH", get_font(32, True), (242, 248, 255, 255))
    slots = [
        ("D-REVOLVER",  "SWAT RIFLE",   (246, 168, 36)),
        ("D-MAGNUM 01", "SIDEARM PAIR", (236, 56, 50)),
        ("SWAT VEST",   "BALLISTIC MK2",(56, 176, 252)),
        ("D-BAZOOKA",   "HEAVY CANNON", (72, 228, 134)),
    ]
    sw = (W - 44) // 4
    for i, (nm, sub, col) in enumerate(slots):
        x0 = 22 + i * sw + 8
        x1 = 22 + (i + 1) * sw - 8
        cx = (x0 + x1) // 2
        dr.rectangle((x0, 96, x1, H - 24), fill=(14, 28, 50, 255), outline=col + (255,), width=4)
        dr.rectangle((x0 + 6, 102, x1 - 6, 146), fill=col + (255,))
        draw_centered(dr, (cx, 124), nm, get_font(22, True), (10, 14, 22, 255))
        # Crisp metallic weapon / gear vector silhouette
        if i == 0:  # D-Revolver rifle
            dr.rectangle((x0 + 22, 228, x1 - 24, 266), fill=(62, 108, 182, 255), outline=(232, 242, 255, 255), width=3)
            dr.rectangle((x0 + 36, 208, x1 - 42, 232), fill=(246, 174, 38, 255))
            dr.rectangle((x0 + 44, 266, x0 + 78, 326), fill=(36, 46, 62, 255))
            dr.rectangle((x1 - 54, 236, x1 - 16, 256), fill=(224, 234, 246, 255))
        elif i == 1:  # Twin D-Magnum blasters
            for dy in (188, 268):
                dr.rectangle((x0 + 38, dy, x1 - 36, dy + 32), fill=(222, 52, 48, 255), outline=(240, 246, 255, 255), width=3)
                dr.rectangle((x0 + 52, dy + 32, x0 + 82, dy + 64), fill=(34, 42, 56, 255))
        elif i == 2:  # S.W.A.T. tactical vest armor
            dr.polygon([(cx - 56, 182), (cx + 56, 182), (cx + 46, 336), (cx - 46, 336)], fill=(40, 52, 74, 255), outline=(188, 224, 255, 255), width=3)
            dr.rectangle((cx - 46, 210, cx + 46, 246), fill=(226, 62, 48, 255))
            dr.rectangle((cx - 38, 262, cx + 38, 314), fill=(238, 192, 46, 255))
        else:  # Heavy D-Bazooka
            dr.rectangle((x0 + 20, 222, x1 - 20, 278), fill=(52, 168, 102, 255), outline=(234, 248, 240, 255), width=3)
            dr.ellipse((x1 - 48, 214, x1 - 14, 286), fill=(22, 32, 46, 255), outline=(248, 206, 56, 255), width=4)
        draw_centered(dr, (cx, 386), sub, get_font(22, True), (210, 236, 255, 255))
        dr.rectangle((x0 + 22, 422, x1 - 22, 456), fill=(20, 148, 86, 255))
        draw_centered(dr, (cx, 439), "ARMED · LOCK", get_font(18, True), (240, 255, 245, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_swat_armory.png"))


def make_murphy_kennel_panel():
    """Authentic Tokusou Sentai Dekaranger Ep.49-50 Murphy K9 / R.I.C. Charging Bay & System Reboot Panel."""
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (14, 26, 44, 255))
    dr = ImageDraw.Draw(img)
    dr.rectangle((10, 10, W - 10, H - 10), fill=(16, 30, 52, 255), outline=(72, 228, 188, 255), width=8)
    dr.rectangle((22, 22, W - 22, 106), fill=(22, 68, 134, 255))
    draw_centered(dr, (W // 2, 64), "MURPHY K9 · R.I.C. CHARGING BAY", get_font(44, True), (242, 250, 255, 255))
    # Left status telemetry + Right Ep.49-50 Hidden Reboot Override Switch!
    dr.rectangle((36, 132, 540, H - 36), fill=(10, 22, 40, 255), outline=(62, 206, 252, 255), width=4)
    dr.text((58, 156), "UNIT: K-9 ROBOTIC CANINE", font=get_font(28, True), fill=(116, 234, 255, 255))
    dr.text((58, 204), "MODE: D-BAZOOKA READY", font=get_font(28, True), fill=(252, 206, 56, 255))
    dr.text((58, 252), "BATTERY CHARGE: 100%", font=get_font(28, True), fill=(84, 244, 146, 255))
    dr.rectangle((58, 308, 512, 356), fill=(16, 44, 34, 255), outline=(84, 244, 146, 255), width=3)
    dr.rectangle((66, 316, 496, 348), fill=(68, 238, 134, 255))
    dr.text((58, 382), "SWAN SHIRATORI LAB · BAY K9", font=get_font(24, False), fill=(208, 232, 250, 255))

    dr.rectangle((566, 132, W - 36, H - 36), fill=(36, 14, 16, 255), outline=(252, 82, 62, 255), width=5)
    draw_centered(dr, (778, 178), "EP.49-50 OVERRIDE", get_font(32, True), (255, 214, 72, 255))
    dr.ellipse((708, 218, 848, 358), fill=(232, 42, 36, 255), outline=(255, 224, 120, 255), width=8)
    draw_centered(dr, (778, 288), "REBOOT", get_font(30, True), (255, 250, 240, 255))
    draw_centered(dr, (778, 404), "DEKABASE CORE RESET", get_font(26, True), (255, 190, 176, 255))
    img.save(os.path.join(OUT_DIR, "tex_int_murphy_kennel.png"))


def make_refreshment_bar():
    """Authentic SPD Base 5.jpg Rec Lounge Refreshment & Coffee Dispenser Station UI for F4."""
    W, H = 768, 384
    img = Image.new("RGB", (W, H), (16, 26, 44))
    dr = ImageDraw.Draw(img)
    dr.rectangle((8, 8, W - 8, H - 8), fill=(18, 32, 56), outline=(72, 206, 252), width=6)
    dr.rectangle((18, 18, W - 18, 82), fill=(22, 66, 138))
    draw_centered(dr, (W // 2, 50), "S.P.D. REC LOUNGE · REFRESHMENT BAR", get_font(30, True), (242, 248, 255))
    items = [("ESPRESSO", (246, 178, 54)), ("GREEN TEA", (76, 224, 136)), ("ENERGY-X", (56, 204, 255)), ("WATER", (174, 226, 255))]
    bw = (W - 44) // 4
    for i, (lbl, col) in enumerate(items):
        x0 = 22 + i * bw + 8
        x1 = 22 + (i + 1) * bw - 8
        dr.rectangle((x0, 104, x1, H - 28), fill=(12, 22, 40), outline=col, width=4)
        dr.rectangle((x0 + 10, 118, x1 - 10, 168), fill=col)
        draw_centered(dr, ((x0 + x1) // 2, 143), lbl, get_font(22, True), (10, 16, 26))
        dr.ellipse(((x0 + x1) // 2 - 26, 206, (x0 + x1) // 2 + 26, 258), fill=(26, 42, 68), outline=col, width=4)
        draw_centered(dr, ((x0 + x1) // 2, 304), "READY", get_font(20, True), (126, 246, 178))
    img.save(os.path.join(OUT_DIR, "tex_int_refreshment_bar.png"), optimize=True)


def make_bridge_ready_panel():
    """F5 Cockpit Vestibule 'BRIDGE SYSTEM READY' holographic tactical airlock display."""
    W, H = 768, 512
    img = Image.new("RGB", (W, H), (8, 18, 34))
    dr = ImageDraw.Draw(img)
    dr.rectangle((10, 10, W - 10, H - 10), fill=(10, 22, 42), outline=(250, 198, 48), width=7)
    dr.rectangle((22, 22, W - 22, 98), fill=(24, 54, 112))
    draw_centered(dr, (W // 2, 60), "F5 COMMAND BRIDGE · AIRLOCK SYNC", get_font(32, True), (255, 228, 96))
    rows = [
        ("CAPTAIN CHAIR LINK", "ONLINE", (76, 242, 146)),
        ("VOLCANIC BUSTER 60M", "STANDBY", (62, 212, 255)),
        ("HULL TRANSFORMATION", "3 FORMS", (252, 202, 56)),
        ("ROLLING SHUTTER F5",  "UNLOCKED", (76, 242, 146)),
    ]
    for i, (k, v, col) in enumerate(rows):
        y0 = 122 + i * 86
        dr.rectangle((32, y0, W - 32, y0 + 68), fill=(14, 30, 56), outline=(44, 118, 188), width=3)
        dr.text((54, y0 + 18), k, font=get_font(26, True), fill=(232, 244, 255))
        dr.rectangle((W - 220, y0 + 12, W - 48, y0 + 56), fill=col)
        draw_centered(dr, (W - 134, y0 + 34), v, get_font(24, True), (10, 16, 26))
    img.save(os.path.join(OUT_DIR, "tex_int_bridge_ready.png"), optimize=True)


def optimize_all_output_textures():
    """Convert ALL opaque RGBA textures -> optimized RGB PNG (zero visual loss, -25% to -55% VRAM & smaller GLB!).
    Keeps alpha ONLY on genuinely transparent textures (`tex_int_bioscan_holo.png`).
    """
    keep_alpha = {"tex_int_bioscan_holo.png"}
    # Right-size small/medium signs where texel density is already >300px/m while keeping ALL 4 PBR 1024px maps untouched!
    max_dims = {
        "tex_int_dekaroom_wide.png": (1536, 576),
        "tex_int_cutaway_map.png":   (1024, 768),
        "tex_int_e012_wall_spd.png": (1024, 256),
        "tex_int_way_both.png":      (1024, 214),
        "tex_int_spd_floor_emblem.png": (1024, 1024),
        "tex_int_holo_table.png":    (768, 768),
        "tex_int_hangar_blastdoor.png": (768, 768),
        "tex_int_spd_shield_wall.png": (512, 512),
    }
    saved_bytes = 0
    for fn in sorted(os.listdir(OUT_DIR)):
        if not fn.endswith(".png"):
            continue
        p = os.path.join(OUT_DIR, fn)
        before = os.path.getsize(p)
        im = Image.open(p)
        changed = False
        if fn in max_dims and (im.width > max_dims[fn][0] or im.height > max_dims[fn][1]):
            im = im.resize(max_dims[fn], Image.Resampling.LANCZOS)
            changed = True
        if fn not in keep_alpha and im.mode == "RGBA":
            im = im.convert("RGB")
            changed = True
        if changed or fn.startswith("tex_int_"):
            im.save(p, optimize=True)
            saved_bytes += max(0, before - os.path.getsize(p))
    return saved_bytes


def main():
    make_floor_emblem()
    make_header_sign("tex_int_door_sign_entry.png", "SPD", "PERSONNEL ENTRY", "LỐI VÀO CĂN CỨ DEKABASE 68M · CHỈ HUY", (46, 196, 255))
    make_header_sign("tex_int_floor_F1.png", "F1", "ĐẠI SẢNH & HANGAR", "GRAND SECURITY LOBBY · 0.0M", (66, 232, 168))
    make_header_sign("tex_int_floor_F2.png", "F2", "SWAN'S LAB & LÒ CORE", "PHÒNG THÍ NGHIỆM · PHÒNG GIAM · 12.0M", (72, 204, 245))
    make_header_sign("tex_int_floor_F3.png", "F3", "ĐẠI SẢNH DEKAROOM", "PHÒNG CHỈ HUY TÁC CHIẾN · 28.0M", (84, 168, 255))
    make_header_sign("tex_int_floor_F4.png", "F4", "SẢNH KÍNH ATRIUM", "ĐÀI QUAN SÁT & PHÒNG SINH HOẠT · 40.0M", (54, 228, 248))
    make_header_sign("tex_int_floor_F5.png", "F5", "BUỒNG LÁI CHỈ HUY", "COMMAND COCKPIT ACCESS · 48.0M", (252, 194, 48))
    make_header_sign("tex_int_hangar_sign.png", "BAY", "DEKAMACHINE HANGAR", "KHU ĐỖ & PHÓNG XE TUẦN TRA S.P.D.", (246, 182, 42))
    make_header_sign("tex_int_swan_lab_sign.png", "LAB", "SWAN SHIRATORI LAB", "NGHIÊN CỨU & PHÂN TÍCH CÔNG NGHỆ S.P.D.", (120, 236, 224))
    make_header_sign("tex_int_detention_sign.png", "CELL", "ALIENIZER DETENTION", "KHU GIAM GIỮ LASER AN NINH CAO · S.P.D.", (248, 68, 52))
    make_header_sign("tex_int_bay_roster.png", "01-05", "DEKAMACHINE BAYS", "PATSTRIKER · PATGYRER · PATTRAILER · PATARMOR · PATSIGNER", (250, 196, 48))
    make_wayfinding_split()
    make_wayfinding_single("tex_int_way_stairs.png",   "◀", "CẦU THANG BỘ · STAIRS", "LỐI ĐI BỘ RỘNG 3,2M (F1 → F5)", (252, 186, 40), (26, 20, 10))
    make_wayfinding_single("tex_int_way_elevator.png", "▶", "THANG MÁY KÍNH · LIFT", "CABIN 4,2M · BẤM [1–5] LÊN F5", (52, 212, 255), (10, 22, 40))
    make_wayfinding_single("tex_int_way_cockpit.png",  "◀", "BUỒNG LÁI CHỈ HUY",     "COMMAND COCKPIT · CỬA CUỐN F5", (252, 196, 50), (24, 18, 10))
    make_elev_cabin_panel()
    make_dekaroom_giant_screen()
    make_cutaway_map()
    make_tactical_screen()
    # Pass 3 ORM PBR Material Maps & Film Show Displays
    make_pbr_wall_panel()
    make_pbr_steel_bulkhead()
    make_pbr_floor_grid()
    make_pbr_hangar_deck()
    make_pbr_console_keys()
    make_spd_arch_logo()
    make_spd_shield_wall()
    make_holo_table()
    make_hangar_blastdoor()
    # Pass 4 Master Film-Set Deep Props, Murals, Drop Monitors & Armory Lockers
    make_e012_wall_mural()
    make_drop_monitor()
    make_armory_locker()
    make_floor_spd_stencil()
    make_bioscan_holo()
    make_arcade_sim_screen()
    # Pass 5 + Pass 6 Multi-Episode Canon Upgrades (S.W.A.T. Armory, Murphy K9 Kennel, Rec Bar & F5 Bridge Panel!)
    make_swat_armory()
    make_murphy_kennel_panel()
    make_refreshment_bar()
    make_bridge_ready_panel()
    saved_b = optimize_all_output_textures()
    print(f"HQ_INT_TEX_V6_OK: generated 45 optimized Pass 6 PBR + ORM + film textures (saved {saved_b/1024:.0f} KB disk, RGB VRAM optimized!) in {OUT_DIR}")


if __name__ == "__main__":
    main()
