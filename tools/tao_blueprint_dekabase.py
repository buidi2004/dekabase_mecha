#!/usr/bin/env python3
"""Sinh bộ 3 bản vẽ Blueprint Kỹ Thuật 4K (3840x2160) tỷ lệ 1:1 theo mét cho DekaBase (SPD):
1) blueprints/blueprint_dekabase_hq.png  — DekaBase Căn Cứ (68m cao x 42m dài x 35m rộng)
2) blueprints/blueprint_crawler.png      — DekaBase Crawler (44m cao x 82m dài x 35m rộng)
3) blueprints/blueprint_robo.png         — DekaBase Robo (88.5m cao x 35m rộng + đối chiếu nhà 25 tầng)
"""

import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "blueprints")
FONT_REG = os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-Medium.ttf")
FONT_BOLD = os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-SemiBold.ttf")

W, H = 3840, 2160

# Bảng màu CAD Blueprint chuẩn kỹ thuật hàng không / Mecha SPD
BG_DARK = (10, 19, 34)
BG_PANEL = (13, 25, 45)
GRID_MINOR = (21, 39, 68)
GRID_MAJOR = (32, 62, 106)
BORDER_OUT = (82, 152, 232)
BORDER_DIM = (48, 92, 150)

# Màu phân khu vật liệu Anubicium
C_WHITE = (224, 232, 242)
C_WHITE_SH = (182, 196, 214)
C_BLUE = (34, 96, 184)
C_BLUE_LT = (58, 134, 224)
C_DARK = (46, 56, 72)
C_DARK_DEEP = (26, 33, 44)
C_GLASS = (54, 192, 242)
C_GLASS_HI = (156, 234, 255)
C_SIREN = (238, 56, 56)
C_GOLD = (242, 196, 62)
C_CYAN_GRID = (64, 214, 238)
C_INK = (232, 244, 255)
C_DIM = (112, 206, 255)
C_PIVOT = (255, 198, 66)
C_TEXT = (228, 240, 255)
C_TEXT_SUB = (146, 184, 224)


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = FONT_BOLD if bold else FONT_REG
    if os.path.exists(p):
        return ImageFont.truetype(p, size)
    return ImageFont.load_default()


F_TITLE = load_font(44, True)
F_SUB = load_font(22, False)
F_HDR = load_font(26, True)
F_LBL = load_font(20, True)
F_DIM = load_font(20, True)
F_NOTE = load_font(18, False)
F_TINY = load_font(15, True)
F_SPD = load_font(26, True)


def draw_vector_tri(dr, cx, cy, direction: str, size: float = 8.0, fill=C_GOLD):
    """Vẽ mũi tên tam giác vector (thay thế ký tự Unicode thiếu trong font)."""
    if direction == "up":
        pts = [(cx, cy - size), (cx - size * 0.85, cy + size * 0.7), (cx + size * 0.85, cy + size * 0.7)]
    elif direction == "left":
        pts = [(cx - size, cy), (cx + size * 0.7, cy - size * 0.85), (cx + size * 0.7, cy + size * 0.85)]
    else:
        pts = [(cx + size, cy), (cx - size * 0.7, cy - size * 0.85), (cx - size * 0.7, cy + size * 0.85)]
    dr.polygon(pts, fill=fill)


def init_sheet(sheet_code: str, title: str, subtitle: str, scale_ppm: float):
    img = Image.new("RGB", (W, H), BG_DARK)
    dr = ImageDraw.Draw(img)

    # Khung bản vẽ CAD kép
    dr.rectangle([28, 28, W - 28, H - 28], outline=BORDER_OUT, width=3)
    dr.rectangle([40, 40, W - 40, H - 40], outline=BORDER_DIM, width=1)

    # Lưới 1m & 5m toàn tờ theo đúng scale_ppm
    x = 60.0
    while x < W - 60:
        dr.line([(x, 150), (x, H - 180)], fill=GRID_MINOR, width=1)
        x += scale_ppm
    y = 150.0
    while y < H - 180:
        dr.line([(60, y), (W - 60, y)], fill=GRID_MINOR, width=1)
        y += scale_ppm
    x = 60.0
    while x < W - 60:
        dr.line([(x, 150), (x, H - 180)], fill=GRID_MAJOR, width=1)
        x += scale_ppm * 5.0
    y = 150.0
    while y < H - 180:
        dr.line([(60, y), (W - 60, y)], fill=GRID_MAJOR, width=1)
        y += scale_ppm * 5.0

    # Thanh tiêu đề kỹ thuật phía trên
    dr.rectangle([42, 42, W - 42, 146], fill=BG_PANEL, outline=BORDER_OUT, width=2)
    dr.rectangle([42, 42, 310, 146], fill=(20, 48, 92), outline=BORDER_OUT, width=2)
    dr.text((66, 60), "S.P.D. EARTH", font=F_HDR, fill=C_GOLD)
    dr.text((66, 98), sheet_code, font=F_LBL, fill=C_DIM)

    dr.text((340, 52), title, font=F_TITLE, fill=C_TEXT)
    dr.text((342, 108), subtitle, font=F_SUB, fill=C_TEXT_SUB)

    # Hộp tỷ lệ mét bên phải header
    dr.rectangle([W - 560, 52, W - 56, 136], fill=(16, 33, 60), outline=BORDER_DIM, width=1)
    dr.text((W - 540, 62), f"TỶ LỆ CHUẨN 1:1 · {scale_ppm:.1f} px = 1,0 m", font=F_LBL, fill=C_GOLD)
    dr.text((W - 540, 96), "HỆ TỌA ĐỘ: BLENDER / GODOT (+Y UP · 1 UNIT = 1 M)", font=F_TINY, fill=C_TEXT_SUB)

    # Khối chú thích vật liệu & thước tỷ lệ đáy trang
    dr.rectangle([42, H - 172, W - 42, H - 42], fill=BG_PANEL, outline=BORDER_OUT, width=2)
    swatches = [
        (C_WHITE, "Anubicium Trắng"),
        (C_BLUE, "Giáp Xanh SPD"),
        (C_DARK, "Khung Khớp Đen"),
        (C_GLASS, "Kính Xanh / Visor"),
        (C_SIREN, "Đèn Còi Đỏ"),
        (C_GOLD, "Lưới Volcanic / Khớp (+)"),
    ]
    sx = 70
    dr.text((sx, H - 156), "CHÚ THÍCH VẬT LIỆU & KHỚP CƠ KHÍ (RIGID-BODY · ZERO WEIGHT PAINT):", font=F_LBL, fill=C_DIM)
    for col, lbl in swatches:
        dr.rectangle([sx, H - 114, sx + 34, H - 82], fill=col, outline=C_INK, width=2)
        dr.text((sx + 46, H - 109), lbl, font=F_NOTE, fill=C_TEXT)
        sx += 340

    # Thước đo 0..20m chuẩn thực tế góc phải đáy
    rx0 = W - 640
    ry0 = H - 114
    dr.text((rx0, H - 154), "THƯỚC ĐO TỶ LỆ THỰC (MÉT)", font=F_LBL, fill=C_GOLD)
    for m5 in range(4):
        bx0 = rx0 + m5 * 5 * scale_ppm
        bx1 = rx0 + (m5 + 1) * 5 * scale_ppm
        fill_c = C_DIM if (m5 % 2 == 0) else BG_DARK
        dr.rectangle([bx0, ry0, bx1, ry0 + 22], fill=fill_c, outline=C_INK, width=2)
        dr.text((bx0 - 6, ry0 + 28), f"{m5 * 5}m", font=F_TINY, fill=C_TEXT)
    dr.text((rx0 + 20 * scale_ppm - 10, ry0 + 28), "20m", font=F_TINY, fill=C_GOLD)

    return img, dr


def beveled_rect(dr, x0, y0, x1, y1, bev, fill, outline=C_INK, width=3):
    if x1 < x0:
        x0, x1 = x1, x0
    if y1 < y0:
        y0, y1 = y1, y0
    b = min(bev, (x1 - x0) * 0.25, (y1 - y0) * 0.25)
    pts = [
        (x0 + b, y0), (x1 - b, y0),
        (x1, y0 + b), (x1, y1 - b),
        (x1 - b, y1), (x0 + b, y1),
        (x0, y1 - b), (x0, y0 + b),
    ]
    dr.polygon(pts, fill=fill)
    dr.polygon(pts, outline=outline, width=width)


def draw_pivot(dr, x, y, label="", dx=18, dy=-15):
    """Vẽ dấu thập khớp bản lề kèm hộp nền tối tương phản cao (đọc rõ trên cả giáp trắng lẫn vàng!)."""
    r = 10
    dr.ellipse([x - r, y - r, x + r, y + r], fill=BG_DARK, outline=C_PIVOT, width=3)
    dr.line([(x - r - 6, y), (x + r + 6, y)], fill=C_PIVOT, width=2)
    dr.line([(x, y - r - 6), (x, y + r + 6)], fill=C_PIVOT, width=2)
    if label:
        tw = dr.textlength(label, font=F_TINY)
        bx0 = x + dx
        by0 = y + dy
        dr.rectangle([bx0 - 6, by0 - 4, bx0 + tw + 8, by0 + 22], fill=BG_DARK, outline=C_PIVOT, width=1)
        dr.text((bx0, by0), label, font=F_TINY, fill=C_PIVOT)


def draw_dim_v(dr, x, y_top, y_bot, label):
    dr.line([(x, y_top), (x, y_bot)], fill=C_DIM, width=2)
    dr.line([(x - 14, y_top), (x + 14, y_top)], fill=C_DIM, width=2)
    dr.line([(x - 14, y_bot), (x + 14, y_bot)], fill=C_DIM, width=2)
    dr.polygon([(x, y_top), (x - 6, y_top + 14), (x + 6, y_top + 14)], fill=C_DIM)
    dr.polygon([(x, y_bot), (x - 6, y_bot - 14), (x + 6, y_bot - 14)], fill=C_DIM)
    ym = (y_top + y_bot) * 0.5
    tw = dr.textlength(label, font=F_DIM)
    dr.rectangle([x - tw * 0.5 - 10, ym - 16, x + tw * 0.5 + 10, ym + 16], fill=BG_DARK, outline=C_DIM, width=1)
    dr.text((x - tw * 0.5, ym - 12), label, font=F_DIM, fill=C_GOLD)


def draw_dim_h(dr, x_l, x_r, y, label):
    dr.line([(x_l, y), (x_r, y)], fill=C_DIM, width=2)
    dr.line([(x_l, y - 14), (x_l, y + 14)], fill=C_DIM, width=2)
    dr.line([(x_r, y - 14), (x_r, y + 14)], fill=C_DIM, width=2)
    dr.polygon([(x_l, y), (x_l + 14, y - 6), (x_l + 14, y + 6)], fill=C_DIM)
    dr.polygon([(x_r, y), (x_r - 14, y - 6), (x_r - 14, y + 6)], fill=C_DIM)
    xm = (x_l + x_r) * 0.5
    tw = dr.textlength(label, font=F_DIM)
    dr.rectangle([xm - tw * 0.5 - 10, y - 16, xm + tw * 0.5 + 10, y + 16], fill=BG_DARK, outline=C_DIM, width=1)
    dr.text((xm - tw * 0.5, y - 12), label, font=F_DIM, fill=C_GOLD)


def draw_callout(dr, x0, y0, x1, y1, text, right=True):
    dr.ellipse([x0 - 5, y0 - 5, x0 + 5, y0 + 5], fill=C_GOLD)
    dr.line([(x0, y0), (x1, y1)], fill=C_GOLD, width=2)
    tw = dr.textlength(text, font=F_NOTE)
    tx_end = x1 + tw + 20 if right else x1 - tw - 20
    dr.line([(x1, y1), (tx_end, y1)], fill=C_GOLD, width=2)
    tx = x1 + 10 if right else x1 - tw - 10
    dr.rectangle([tx - 6, y1 - 28, tx + tw + 6, y1 - 3], fill=BG_DARK)
    dr.text((tx, y1 - 26), text, font=F_NOTE, fill=C_TEXT)


def draw_anubian_emblem(dr, cx, cy, scale_px):
    """Vẽ biểu tượng đầu chó Anubian đặc trưng của DekaBase (chính giữa mặt tiền)."""
    s = scale_px
    ear_l = [(cx - 4.4 * s, cy - 1.5 * s), (cx - 5.2 * s, cy - 6.8 * s), (cx - 1.9 * s, cy - 3.6 * s)]
    ear_r = [(cx + 4.4 * s, cy - 1.5 * s), (cx + 5.2 * s, cy - 6.8 * s), (cx + 1.9 * s, cy - 3.6 * s)]
    dr.polygon(ear_l, fill=C_BLUE, outline=C_INK, width=3)
    dr.polygon(ear_r, fill=C_BLUE, outline=C_INK, width=3)
    dr.polygon([(cx - 4.2 * s, cy - 2.3 * s), (cx - 4.6 * s, cy - 5.4 * s), (cx - 2.5 * s, cy - 3.4 * s)], fill=C_GOLD)
    dr.polygon([(cx + 4.2 * s, cy - 2.3 * s), (cx + 4.6 * s, cy - 5.4 * s), (cx + 2.5 * s, cy - 3.4 * s)], fill=C_GOLD)
    face = [
        (cx - 4.8 * s, cy - 2.5 * s), (cx + 4.8 * s, cy - 2.5 * s),
        (cx + 3.8 * s, cy + 2.6 * s), (cx + 1.8 * s, cy + 4.8 * s),
        (cx - 1.8 * s, cy + 4.8 * s), (cx - 3.8 * s, cy + 2.6 * s),
    ]
    dr.polygon(face, fill=C_BLUE_LT, outline=C_INK, width=3)
    dr.polygon([(cx - 3.6 * s, cy - 0.8 * s), (cx - 0.8 * s, cy - 0.2 * s), (cx - 1.4 * s, cy + 0.9 * s), (cx - 3.2 * s, cy + 0.5 * s)], fill=C_GOLD, outline=C_INK, width=2)
    dr.polygon([(cx + 3.6 * s, cy - 0.8 * s), (cx + 0.8 * s, cy - 0.2 * s), (cx + 1.4 * s, cy + 0.9 * s), (cx + 3.2 * s, cy + 0.5 * s)], fill=C_GOLD, outline=C_INK, width=2)
    beveled_rect(dr, cx - 2.0 * s, cy + 1.2 * s, cx + 2.0 * s, cy + 4.4 * s, 0.5 * s, C_WHITE, C_INK, 2)
    dr.polygon([(cx - 1.1 * s, cy + 1.5 * s), (cx + 1.1 * s, cy + 1.5 * s), (cx, cy + 2.8 * s)], fill=C_DARK_DEEP, outline=C_INK, width=2)


def draw_chest_grid(dr, x0, y0, x1, y1):
    dr.rectangle([x0, y0, x1, y1], fill=C_DARK_DEEP, outline=C_GOLD, width=3)
    cols, rows = 8, 6
    cw = (x1 - x0) / cols
    ch = (y1 - y0) / rows
    for r in range(rows):
        for c in range(cols):
            cx0 = x0 + c * cw + 4
            cy0 = y0 + r * ch + 4
            cx1 = x0 + (c + 1) * cw - 4
            cy1 = y0 + (r + 1) * ch - 4
            dist_c = abs(c - (cols - 1) * 0.5) + abs(r - (rows - 1) * 0.5)
            cell_col = C_GOLD if dist_c < 2.2 else C_CYAN_GRID
            dr.rectangle([cx0, cy0, cx1, cy1], fill=cell_col, outline=C_DARK_DEEP, width=2)


def draw_ground_line(dr, x0, x1, y):
    dr.line([(x0, y), (x1, y)], fill=C_INK, width=4)
    for gx in range(int(x0), int(x1), 24):
        dr.line([(gx, y), (gx - 12, y + 14)], fill=BORDER_OUT, width=2)


def make_blueprint_hq():
    ppm = 21.0  # 68m = 1428px
    img, dr = init_sheet(
        "BP-01 / HQ",
        "DEKABASE — CĂN CỨ SPD TRÁI ĐẤT (DẠNG TRỤ SỞ)",
        "Kích thước chuẩn nguyên tác: Cao 68,0 m · Dài 42,0 m · Rộng 35,0 m · Trọng lượng 12.000 tấn · Tốc độ 0 km/h",
        ppm,
    )
    gy = 1825.0

    # --- 1) MẶT ĐỨNG CHÍNH DIỆN (FRONT ELEVATION) ---
    cx_f = 960.0
    dr.text((cx_f - 310, 174), "1. MẶT ĐỨNG CHÍNH DIỆN (FRONT · 35 m × 68 m)", font=F_HDR, fill=C_GOLD)
    draw_ground_line(dr, cx_f - 460, cx_f + 460, gy)

    # Hai trụ hầm phóng chân đế (Cao 26m, rộng 15m mỗi trụ, cách nhau 5m -> tổng 35m)
    for side in (-1, 1):
        lx0 = cx_f + (2.5 * ppm if side > 0 else -17.5 * ppm)
        lx1 = cx_f + (17.5 * ppm if side > 0 else -2.5 * ppm)
        beveled_rect(dr, lx0, gy - 26 * ppm, lx1, gy, 18, C_WHITE, C_INK, 3)
        beveled_rect(dr, lx0 + 18, gy - 24 * ppm, lx1 - 18, gy - 14 * ppm, 10, C_BLUE, C_INK, 2)
        beveled_rect(dr, lx0 + 34, gy - 12 * ppm, lx1 - 34, gy - 12, 8, C_DARK_DEEP, C_GOLD, 3)
        for sl in range(1, 5):
            yy = gy - 12 * ppm + sl * (2.4 * ppm)
            dr.line([(lx0 + 38, yy), (lx1 - 38, yy)], fill=BORDER_OUT, width=2)
        bay_lbl = "HẦM PHÓNG 01" if side < 0 else "HẦM PHÓNG 02"
        dr.text((lx0 + 52, gy - 6.6 * ppm), bay_lbl, font=F_TINY, fill=C_GOLD)

    beveled_rect(dr, cx_f - 14.5 * ppm, gy - 36 * ppm, cx_f + 14.5 * ppm, gy - 18 * ppm, 16, C_DARK, C_INK, 3)
    beveled_rect(dr, cx_f - 15.0 * ppm, gy - 60 * ppm, cx_f + 15.0 * ppm, gy - 32 * ppm, 22, C_WHITE, C_INK, 3)
    for side in (-1, 1):
        sx0 = cx_f + (11.5 * ppm if side > 0 else -17.0 * ppm)
        sx1 = cx_f + (17.0 * ppm if side > 0 else -11.5 * ppm)
        beveled_rect(dr, sx0, gy - 54 * ppm, sx1, gy - 30 * ppm, 12, C_BLUE, C_INK, 3)
        dr.text((sx0 + 24, gy - 43 * ppm), "SPD", font=F_SPD, fill=C_GOLD)

    glass_l = [
        (cx_f - 13.8 * ppm, gy - 54 * ppm), (cx_f - 4.0 * ppm, gy - 68 * ppm),
        (cx_f - 1.2 * ppm, gy - 68 * ppm), (cx_f - 8.2 * ppm, gy - 52 * ppm),
    ]
    glass_r = [
        (cx_f + 13.8 * ppm, gy - 54 * ppm), (cx_f + 4.0 * ppm, gy - 68 * ppm),
        (cx_f + 1.2 * ppm, gy - 68 * ppm), (cx_f + 8.2 * ppm, gy - 52 * ppm),
    ]
    dr.polygon(glass_l, fill=C_GLASS, outline=C_INK, width=3)
    dr.polygon(glass_r, fill=C_GLASS, outline=C_INK, width=3)
    dr.line([(cx_f - 11.2 * ppm, gy - 54 * ppm), (cx_f - 3.6 * ppm, gy - 65 * ppm)], fill=C_GLASS_HI, width=4)
    dr.line([(cx_f + 11.2 * ppm, gy - 54 * ppm), (cx_f + 3.6 * ppm, gy - 65 * ppm)], fill=C_GLASS_HI, width=4)

    beveled_rect(dr, cx_f - 4.6 * ppm, gy - 67.5 * ppm, cx_f + 4.6 * ppm, gy - 58 * ppm, 10, C_WHITE_SH, C_INK, 3)
    dr.rectangle([cx_f - 3.2 * ppm, gy - 66 * ppm, cx_f - 1.4 * ppm, gy - 63.5 * ppm], fill=C_SIREN, outline=C_INK, width=2)
    dr.rectangle([cx_f + 1.4 * ppm, gy - 66 * ppm, cx_f + 3.2 * ppm, gy - 63.5 * ppm], fill=C_SIREN, outline=C_INK, width=2)

    draw_anubian_emblem(dr, cx_f, gy - 45 * ppm, ppm * 1.12)

    # Khớp xoay + thước đo tách thoáng 0 chồng lấn!
    draw_pivot(dr, cx_f, gy - 32 * ppm, "Pivot gập thân 90° (Y=32m)")
    draw_dim_v(dr, cx_f - 25.5 * ppm, gy - 68 * ppm, gy, "68,0 m (CAO TỔNG)")
    draw_dim_v(dr, cx_f + 22.0 * ppm, gy - 26 * ppm, gy, "26,0 m (TRỤ HẦM)")
    draw_dim_h(dr, cx_f - 17.5 * ppm, cx_f + 17.5 * ppm, gy + 66, "35,0 m (RỘNG TỔNG)")

    # 3 Callout đặt lệch rõ khỏi trục kích thước & cung xoay!
    draw_callout(dr, cx_f - 7.5 * ppm, gy - 62 * ppm, cx_f - 27.0 * ppm, gy - 66 * ppm, "2 Mảng kính xanh nghiêng (Bridge)", right=False)
    draw_callout(dr, cx_f + 5.0 * ppm, gy - 51.0 * ppm, cx_f + 19.5 * ppm, gy - 58.0 * ppm, "Đầu chó Anubian (Tháp chỉ huy Crawler)", right=True)
    draw_callout(dr, cx_f + 12.0 * ppm, gy - 4.5 * ppm, cx_f + 23.0 * ppm, gy - 4.5 * ppm, "Cửa hầm phóng DekaMachine / PatWings", right=True)

    # --- 2) MẶT BÊN (SIDE ELEVATION · 42 m × 68 m) ---
    cx_s = 2350.0
    dr.text((cx_s - 250, 174), "2. MẶT BÊN PHẢI (SIDE · 42 m × 68 m)", font=F_HDR, fill=C_GOLD)
    draw_ground_line(dr, cx_s - 480, cx_s + 480, gy)

    beveled_rect(dr, cx_s - 21 * ppm, gy - 26 * ppm, cx_s + 21 * ppm, gy, 18, C_WHITE, C_INK, 3)
    beveled_rect(dr, cx_s - 18 * ppm, gy - 10 * ppm, cx_s + 18 * ppm, gy - 2 * ppm, 8, C_DARK_DEEP, C_DIM, 2)
    dr.text((cx_s - 13 * ppm, gy - 6.8 * ppm), "KHOANG BÁNH XÍCH CRAWLER (GẤP GỌN)", font=F_TINY, fill=C_DIM)

    body_side = [
        (cx_s - 15 * ppm, gy - 26 * ppm), (cx_s + 13 * ppm, gy - 26 * ppm),
        (cx_s + 11 * ppm, gy - 60 * ppm), (cx_s - 9 * ppm, gy - 68 * ppm),
        (cx_s - 15 * ppm, gy - 58 * ppm),
    ]
    dr.polygon(body_side, fill=C_WHITE, outline=C_INK, width=3)
    dr.polygon([
        (cx_s - 13 * ppm, gy - 56 * ppm), (cx_s - 7 * ppm, gy - 66 * ppm),
        (cx_s + 4 * ppm, gy - 62 * ppm), (cx_s - 3 * ppm, gy - 50 * ppm),
    ], fill=C_GLASS, outline=C_INK, width=3)
    beveled_rect(dr, cx_s - 18.5 * ppm, gy - 50 * ppm, cx_s - 13 * ppm, gy - 38 * ppm, 8, C_BLUE, C_INK, 3)
    beveled_rect(dr, cx_s + 11 * ppm, gy - 44 * ppm, cx_s + 18 * ppm, gy - 26 * ppm, 8, C_DARK, C_GOLD, 2)

    dr.arc([cx_s - 31 * ppm, gy - 64 * ppm, cx_s + 15 * ppm, gy - 18 * ppm], start=185, end=262, fill=C_PIVOT, width=4)
    dr.rectangle([cx_s - 30.2 * ppm, gy - 69.2 * ppm, cx_s - 14.5 * ppm, gy - 66.8 * ppm], fill=BG_DARK)
    dr.text((cx_s - 30.0 * ppm, gy - 69.0 * ppm), "GẬP NGANG 90° -> CRAWLER", font=F_LBL, fill=C_PIVOT)
    draw_pivot(dr, cx_s - 4 * ppm, gy - 32 * ppm, "Bản lề thân", dx=18, dy=-12)
    draw_dim_h(dr, cx_s - 21 * ppm, cx_s + 21 * ppm, gy + 66, "42,0 m (CHIỀU DÀI CĂN CỨ)")
    draw_dim_v(dr, cx_s + 23.0 * ppm, gy - 68 * ppm, gy, "68,0 m")

    # --- 3) MẶT BẰNG NHÌN TỪ TRÊN (TOP PLAN · 35 m × 42 m) ---
    cx_t = 3260.0
    cy_t = 885.0
    dr.text((cx_t - 230, 174), "3. MẶT BẰNG (TOP · 35 × 42 m)", font=F_HDR, fill=C_GOLD)
    beveled_rect(dr, cx_t - 17.5 * ppm, cy_t - 21 * ppm, cx_t + 17.5 * ppm, cy_t + 21 * ppm, 18, C_WHITE_SH, C_INK, 3)
    dr.rectangle([cx_t - 2.5 * ppm, cy_t - 21 * ppm, cx_t + 2.5 * ppm, cy_t + 21 * ppm], fill=C_DARK, outline=BORDER_OUT, width=2)
    beveled_rect(dr, cx_t - 14 * ppm, cy_t - 13 * ppm, cx_t + 14 * ppm, cy_t + 11 * ppm, 16, C_WHITE, C_INK, 3)
    beveled_rect(dr, cx_t - 12.5 * ppm, cy_t - 11 * ppm, cx_t - 2.5 * ppm, cy_t + 5 * ppm, 8, C_GLASS, C_INK, 3)
    beveled_rect(dr, cx_t + 2.5 * ppm, cy_t - 11 * ppm, cx_t + 12.5 * ppm, cy_t + 5 * ppm, 8, C_GLASS, C_INK, 3)
    beveled_rect(dr, cx_t - 5 * ppm, cy_t - 17 * ppm, cx_t + 5 * ppm, cy_t - 11 * ppm, 6, C_BLUE, C_INK, 2)
    draw_vector_tri(dr, cx_t - 96, cy_t - 23.2 * ppm, "up", 9.0, C_GOLD)
    dr.text((cx_t - 78, cy_t - 23.8 * ppm), "MẶT TIỀN (-Z)", font=F_LBL, fill=C_GOLD)
    draw_dim_h(dr, cx_t - 17.5 * ppm, cx_t + 17.5 * ppm, cy_t + 24.5 * ppm, "35,0 m")
    draw_dim_v(dr, cx_t + 20.5 * ppm, cy_t - 21 * ppm, cy_t + 21 * ppm, "42,0 m")

    dr.rectangle([2890, 1490, W - 70, 1860], fill=(14, 29, 52), outline=BORDER_OUT, width=2)
    dr.text((2920, 1515), "THÔNG SỐ DỰNG BLENDER (DẠNG CĂN CỨ)", font=F_LBL, fill=C_GOLD)
    notes = [
        "• Đối xứng hoàn toàn theo trục X (dùng Mirror X khi Blockout).",
        "• Toàn bộ khối chính là Beveled Box (Bevel 0,35 m · 2 seg).",
        "• 2 cửa hầm đáy mở trượt dọc cao 11,5 m x rộng 10,5 m.",
        "• Tách rời 2 mảng kính xanh để đặt Phòng Chỉ Huy 3D phía sau.",
        "• Đặt điểm Pivot gốc (0, 0, 0) đúng tâm tiếp đất giữa 2 trụ.",
    ]
    for i, n in enumerate(notes):
        dr.text((2920, 1560 + i * 52), n, font=F_NOTE, fill=C_TEXT)

    out_path = os.path.join(OUT_DIR, "blueprint_dekabase_hq.png")
    img.save(out_path, optimize=True)
    return out_path


def make_blueprint_crawler():
    # Tỷ lệ thống nhất 100% 17.5 px/m trên cả 3 hình chiếu (82m = 1435px, 44m = 770px, 35m = 612.5px)!
    ppm = 17.5
    img, dr = init_sheet(
        "BP-02 / CRAWLER",
        "DEKABASE CRAWLER — PHÁO ĐÀI DI ĐỘNG (DẠNG BÁNH XÍCH)",
        "Kích thước chuẩn nguyên tác: Cao 44,0 m · Dài 82,0 m · Rộng 35,0 m · Trọng lượng 12.000 tấn · Tốc độ 120 km/h",
        ppm,
    )

    # --- 1) MẶT BÊN (SIDE ELEVATION · 82 m × 44 m) ---
    x_front = 300.0
    gy = 1125.0  # 44m đỉnh nằm tại y = 355 (cách tiêu đề mục 150px, cách header 209px!)
    dr.text((x_front, 174), "1. MẶT BÊN PHẢI (SIDE ELEVATION · 82,0 m × 44,0 m)", font=F_HDR, fill=C_GOLD)
    draw_ground_line(dr, x_front - 80, x_front + 82 * ppm + 110, gy)

    # Hệ bánh xích trước & sau (10 bánh lăn bố trí thoáng 0 chồng lấn!)
    beveled_rect(dr, x_front + 3.5 * ppm, gy - 10 * ppm, x_front + 35.0 * ppm, gy, 12, C_DARK_DEEP, C_INK, 3)
    beveled_rect(dr, x_front + 43.5 * ppm, gy - 12 * ppm, x_front + 82.0 * ppm, gy, 14, C_DARK_DEEP, C_INK, 3)
    for wx_m in [7.5, 13.5, 19.5, 25.5, 31.5]:
        wx = x_front + wx_m * ppm
        r = 2.55 * ppm
        dr.ellipse([wx - r, gy - r * 2.0 - 4, wx + r, gy - 4], fill=C_DARK, outline=C_GOLD, width=3)
        dr.ellipse([wx - r * 0.45, gy - r * 1.45 - 4, wx + r * 0.45, gy - r * 0.55 - 4], fill=C_WHITE_SH, outline=C_INK, width=2)
    for wx_m in [48.0, 55.5, 63.0, 70.5, 78.0]:
        wx = x_front + wx_m * ppm
        r = 3.25 * ppm
        dr.ellipse([wx - r, gy - r * 2.0 - 4, wx + r, gy - 4], fill=C_DARK, outline=C_GOLD, width=3)
        dr.ellipse([wx - r * 0.45, gy - r * 1.45 - 4, wx + r * 0.45, gy - r * 0.55 - 4], fill=C_WHITE_SH, outline=C_INK, width=2)

    # Nửa thân trước (gập ngang 90°)
    nose = [
        (x_front, gy - 13 * ppm), (x_front + 10 * ppm, gy - 32 * ppm),
        (x_front + 44 * ppm, gy - 32 * ppm), (x_front + 44 * ppm, gy - 9.5 * ppm),
        (x_front + 2 * ppm, gy - 9.5 * ppm),
    ]
    dr.polygon(nose, fill=C_WHITE, outline=C_INK, width=3)
    dr.polygon([
        (x_front + 5 * ppm, gy - 14.5 * ppm), (x_front + 12 * ppm, gy - 29 * ppm),
        (x_front + 35 * ppm, gy - 29 * ppm), (x_front + 38 * ppm, gy - 14.5 * ppm),
    ], fill=C_GLASS, outline=C_INK, width=3)
    dr.line([(x_front + 10 * ppm, gy - 26 * ppm), (x_front + 33 * ppm, gy - 26 * ppm)], fill=C_GLASS_HI, width=3)
    beveled_rect(dr, x_front + 28 * ppm, gy - 21.5 * ppm, x_front + 45 * ppm, gy - 10.5 * ppm, 8, C_BLUE, C_INK, 3)
    dr.text((x_front + 33.5 * ppm, gy - 17.2 * ppm), "SPD", font=F_SPD, fill=C_GOLD)

    # Tháp chỉ huy đầu chó Anubian trên đỉnh (đạt chuẩn 44,0 m!)
    beveled_rect(dr, x_front + 16 * ppm, gy - 40.5 * ppm, x_front + 34 * ppm, gy - 31.5 * ppm, 10, C_BLUE_LT, C_INK, 3)
    dr.polygon([
        (x_front + 24 * ppm, gy - 40.5 * ppm), (x_front + 36 * ppm, gy - 44.0 * ppm),
        (x_front + 32 * ppm, gy - 35.5 * ppm),
    ], fill=C_BLUE, outline=C_GOLD, width=3)
    dr.rectangle([x_front + 17 * ppm, gy - 37.5 * ppm, x_front + 23 * ppm, gy - 34 * ppm], fill=C_GOLD, outline=C_INK, width=2)

    # Khối chân đế duỗi ra sau (X=44..82m) + cụm pháo Crawler Beam
    beveled_rect(dr, x_front + 44 * ppm, gy - 26.5 * ppm, x_front + 81 * ppm, gy - 11.5 * ppm, 12, C_WHITE_SH, C_INK, 3)
    beveled_rect(dr, x_front + 47 * ppm, gy - 23.5 * ppm, x_front + 74 * ppm, gy - 14.5 * ppm, 8, C_BLUE, C_INK, 2)
    beveled_rect(dr, x_front + 48 * ppm, gy - 36 * ppm, x_front + 66 * ppm, gy - 26 * ppm, 8, C_DARK, C_INK, 3)
    beveled_rect(dr, x_front + 36 * ppm, gy - 34.5 * ppm, x_front + 50 * ppm, gy - 29.5 * ppm, 4, C_WHITE, C_GOLD, 3)
    dr.ellipse([x_front + 34.8 * ppm, gy - 34.2 * ppm, x_front + 37.2 * ppm, gy - 29.8 * ppm], fill=C_CYAN_GRID, outline=C_INK, width=2)

    draw_pivot(dr, x_front + 44 * ppm, gy - 19 * ppm, "Khớp nối thân-chân (0° Crawler)", dx=16, dy=-12)
    draw_dim_h(dr, x_front, x_front + 82 * ppm, gy + 56, "82,0 m (CHIỀU DÀI PHÁO ĐÀI CRAWLER)")
    draw_dim_v(dr, x_front + 87.0 * ppm, gy - 44 * ppm, gy, "44,0 m (CAO ĐỈNH)")

    # Callouts nằm gọn trong vùng trống y = 260..320 (cách tiêu đề y=204 hơn 60px!)
    draw_callout(dr, x_front + 24 * ppm, gy - 41 * ppm, x_front + 17 * ppm, gy - 47.5 * ppm, "Đầu Anubian xoay lên đỉnh thành Tháp Chỉ Huy", right=True)
    draw_callout(dr, x_front + 44 * ppm, gy - 33 * ppm, x_front + 56 * ppm, gy - 47.5 * ppm, "Cụm nòng Crawler Beam (sau chuyển thành Knee Brace Beam)", right=True)
    draw_callout(dr, x_front + 63 * ppm, gy - 5 * ppm, x_front + 66 * ppm, gy + 115, "2 Khối trụ chân đế duỗi ngang lộ bánh xích & 10 trục lăn", right=True)

    # --- 2) MẶT TRƯỚC (FRONT · 35 m × 44 m) góc phải trên ---
    cx_fr = 3150.0
    dr.text((cx_fr - 220, 174), "2. MẶT TRƯỚC (FRONT · 35 × 44 m)", font=F_HDR, fill=C_GOLD)
    draw_ground_line(dr, cx_fr - 420, cx_fr + 420, gy)
    for side in (-1, 1):
        lx0 = cx_fr + (3 * ppm if side > 0 else -17.5 * ppm)
        lx1 = cx_fr + (17.5 * ppm if side > 0 else -3 * ppm)
        beveled_rect(dr, lx0, gy - 12 * ppm, lx1, gy, 8, C_DARK_DEEP, C_INK, 3)
        beveled_rect(dr, lx0 + 12, gy - 30 * ppm, lx1 - 8, gy - 11.5 * ppm, 10, C_WHITE, C_INK, 3)
        beveled_rect(dr, lx0 + 24, gy - 28 * ppm, lx1 - 18, gy - 16 * ppm, 6, C_GLASS, C_INK, 3)
    beveled_rect(dr, cx_fr - 10 * ppm, gy - 32 * ppm, cx_fr + 10 * ppm, gy - 10 * ppm, 12, C_WHITE_SH, C_INK, 3)
    draw_anubian_emblem(dr, cx_fr, gy - 36.5 * ppm, ppm * 0.95)
    for side in (-1, 1):
        bx = cx_fr + side * 13.5 * ppm
        dr.ellipse([bx - 2.3 * ppm, gy - 35 * ppm, bx + 2.3 * ppm, gy - 30.4 * ppm], fill=C_DARK, outline=C_GOLD, width=3)
        dr.ellipse([bx - 1.1 * ppm, gy - 33.8 * ppm, bx + 1.1 * ppm, gy - 31.6 * ppm], fill=C_CYAN_GRID)
    draw_dim_h(dr, cx_fr - 17.5 * ppm, cx_fr + 17.5 * ppm, gy + 56, "35,0 m (RỘNG)")

    # --- 3) MẶT BẰNG NHÌN TỪ TRÊN (TOP PLAN · 82 m × 35 m — ĐÚNG 1:1 17.5 px/m!) ---
    ty_mid = 1615.0
    tx0 = 300.0
    dr.text((tx0, 1252), "3. MẶT BẰNG PHÁO ĐÀI (TOP PLAN · 82,0 m × 35,0 m · CHUẨN 1:1)", font=F_HDR, fill=C_GOLD)
    for side in (-1, 1):
        y0 = ty_mid + (2.5 * ppm if side > 0 else -17.5 * ppm)
        y1 = ty_mid + (17.5 * ppm if side > 0 else -2.5 * ppm)
        beveled_rect(dr, tx0 + 42 * ppm, y0, tx0 + 82 * ppm, y1, 10, C_WHITE_SH, C_INK, 3)
        beveled_rect(dr, tx0 + 48 * ppm, y0 + 20, tx0 + 68 * ppm, y1 - 20, 8, C_DARK, C_GOLD, 2)
        beveled_rect(dr, tx0 + 36 * ppm, y0 + 42, tx0 + 50 * ppm, y1 - 42, 4, C_WHITE, C_CYAN_GRID, 2)
    beveled_rect(dr, tx0, ty_mid - 16 * ppm, tx0 + 44 * ppm, ty_mid + 16 * ppm, 16, C_WHITE, C_INK, 3)
    beveled_rect(dr, tx0 + 8 * ppm, ty_mid - 15 * ppm, tx0 + 36 * ppm, ty_mid - 7 * ppm, 8, C_GLASS, C_INK, 2)
    beveled_rect(dr, tx0 + 8 * ppm, ty_mid + 7 * ppm, tx0 + 36 * ppm, ty_mid + 15 * ppm, 8, C_GLASS, C_INK, 2)
    beveled_rect(dr, tx0 + 16 * ppm, ty_mid - 6 * ppm, tx0 + 34 * ppm, ty_mid + 6 * ppm, 8, C_BLUE_LT, C_GOLD, 3)
    dr.text((tx0 + 18.5 * ppm, ty_mid - 10), "THÁP ANUBIAN", font=F_TINY, fill=C_GOLD)
    draw_dim_h(dr, tx0, tx0 + 82 * ppm, ty_mid + 19.2 * ppm, "82,0 m")
    draw_dim_v(dr, tx0 + 86.0 * ppm, ty_mid - 17.5 * ppm, ty_mid + 17.5 * ppm, "35,0 m")

    dr.rectangle([2060, 1345, W - 70, 1930], fill=(14, 29, 52), outline=BORDER_OUT, width=2)
    dr.text((2095, 1378), "TRÌNH TỰ BIẾN HÌNH BASE -> CRAWLER (68 m SANG 44 × 82 m)", font=F_HDR, fill=C_GOLD)
    steps = [
        "1. Khởi động còi báo động đỏ + phát loa sơ tán toàn bộ nhân viên khỏi khoang dưới.",
        "2. Hai trụ chân đế (Leg_Upper / Leg_Lower) trượt về sau +36 m, hạ lộ hệ bánh xích & 10 trục lăn.",
        "3. Khối thân chính (Torso_Upper) xoay bản lề Pitch -90° nằm ngang thành thân tàu pháo đài.",
        "4. Hai mảng kính xanh dương xoay dọc thành 2 sườn bọc thép; đầu Anubian xoay +90° lên đỉnh.",
        "5. Hai cụm pháo Crawler Beam dựng chốt sau lưng — sẵn sàng khai hỏa ở vận tốc 120 km/h.",
        "6. Khi chuyển tiếp sang Robo: 2 trụ sau bung mở dựng đứng làm chân trụ, pháo khóa 2 bên gối.",
    ]
    for i, st in enumerate(steps):
        dr.text((2095, 1442 + i * 72), st, font=F_SUB, fill=C_TEXT)

    out_path = os.path.join(OUT_DIR, "blueprint_crawler.png")
    img.save(out_path, optimize=True)
    return out_path


def make_blueprint_robo():
    ppm = 17.5  # 88.5m = 1548px
    img, dr = init_sheet(
        "BP-03 / ROBO",
        "DEKABASE ROBO — ROBOT CẢNH SÁT SIÊU KHỔNG LỒ (88,5 M)",
        "Kích thước chuẩn nguyên tác: Cao 88,5 m · Rộng 35,0 m · Trọng lượng 12.600 tấn · Tốc độ 80 km/h · Volcanic Buster 60 Triệu Mã Lực",
        ppm,
    )
    gy = 1840.0

    # --- 0) CỘT SO SÁNH TỶ LỆ (TÒA CAO ỐC 25 TẦNG 80m + XE CẢNH SÁT 4,5m) ---
    bx0 = 96.0
    dr.text((bx0, 174), "ĐỐI CHIẾU TỶ LỆ 1:1", font=F_HDR, fill=C_DIM)
    draw_ground_line(dr, bx0 - 20, bx0 + 380, gy)
    dr.rectangle([bx0 + 26, gy - 80 * ppm, bx0 + 246, gy], fill=(18, 34, 58), outline=BORDER_OUT, width=2)
    for fl in range(1, 25):
        fy = gy - fl * 3.2 * ppm
        dr.line([(bx0 + 40, fy), (bx0 + 232, fy)], fill=(38, 72, 118), width=2)
    dr.text((bx0 + 36, gy - 83.2 * ppm), "CAO ỐC 25 TẦNG (80 m)", font=F_TINY, fill=C_DIM)
    dr.rectangle([bx0 + 268, gy - 1.8 * ppm, bx0 + 268 + 4.5 * ppm, gy], fill=C_WHITE, outline=C_GOLD, width=2)
    dr.rectangle([bx0 + 268 + 1.8 * ppm, gy - 2.3 * ppm, bx0 + 268 + 2.7 * ppm, gy - 1.8 * ppm], fill=C_SIREN)
    dr.text((bx0 + 258, gy - 5.0 * ppm), "XE SPD (4,5m)", font=F_TINY, fill=C_GOLD)

    # --- 1) MẶT TRƯỚC (FRONT ELEVATION · 35 m × 88,5 m) ---
    cx = 1285.0
    dr.text((cx - 320, 174), "1. MẶT TRƯỚC — MỞ GIÁP NGỰC VOLCANIC BUSTER (88,5 m)", font=F_HDR, fill=C_GOLD)
    draw_ground_line(dr, cx - 500, cx + 500, gy)

    # Đôi chân trụ hộp siêu đầm rộng khớp chính xác ±17.5m (tổng 35,0 m!)
    for side in (-1, 1):
        lx0 = cx + (2.0 * ppm if side > 0 else -17.5 * ppm)
        lx1 = cx + (17.5 * ppm if side > 0 else -2.0 * ppm)
        beveled_rect(dr, lx0, gy - 26 * ppm, lx1, gy, 14, C_WHITE, C_INK, 3)
        beveled_rect(dr, lx0 + 20, gy - 22 * ppm, lx1 - 20, gy - 6 * ppm, 8, C_BLUE, C_INK, 2)
        beveled_rect(dr, lx0 + 34, gy - 6 * ppm, lx1 - 34, gy - 6, 4, C_DARK_DEEP, C_GOLD, 2)
        beveled_rect(dr, lx0 + 12, gy - 42 * ppm, lx1 - 12, gy - 25 * ppm, 10, C_WHITE_SH, C_INK, 3)
        # Pháo Knee Brace Beam gắn ngoài đầu gối (Y=19..28m — hoàn toàn bên dưới tay Y>=32m!)
        kx0 = lx1 if side > 0 else lx0 - 4.0 * ppm
        kx1 = lx1 + 4.0 * ppm if side > 0 else lx0
        beveled_rect(dr, kx0, gy - 28 * ppm, kx1, gy - 19 * ppm, 6, C_DARK, C_GOLD, 3)
        kcx = (kx0 + kx1) * 0.5
        dr.ellipse([kcx - 1.3 * ppm, gy - 25.0 * ppm, kcx + 1.3 * ppm, gy - 22.0 * ppm], fill=C_CYAN_GRID, outline=C_INK, width=2)

    # Khối hông dày vững (Y=40..50m)
    beveled_rect(dr, cx - 15.0 * ppm, gy - 50 * ppm, cx + 15.0 * ppm, gy - 40 * ppm, 12, C_DARK, C_INK, 3)
    beveled_rect(dr, cx - 4.5 * ppm, gy - 49 * ppm, cx + 4.5 * ppm, gy - 40.5 * ppm, 6, C_GOLD, C_INK, 2)

    # Khối ngực vuông vức (Y=50..76m)
    beveled_rect(dr, cx - 13.0 * ppm, gy - 76 * ppm, cx + 13.0 * ppm, gy - 50 * ppm, 16, C_WHITE, C_INK, 3)
    draw_chest_grid(dr, cx - 9.5 * ppm, gy - 72 * ppm, cx + 9.5 * ppm, gy - 54 * ppm)
    beveled_rect(dr, cx - 13.5 * ppm, gy - 73 * ppm, cx - 9.8 * ppm, gy - 53 * ppm, 6, C_BLUE, C_GOLD, 3)
    beveled_rect(dr, cx + 9.8 * ppm, gy - 73 * ppm, cx + 13.5 * ppm, gy - 53 * ppm, 6, C_BLUE, C_GOLD, 3)

    # 2 Vai vuông chữ SPD + tay chống bạo động kết thúc tại Y=32m (khớp 100% Mặt Bên & Mặt Sau, không đè pháo gối!)
    for side in (-1, 1):
        sx0 = cx + (12.5 * ppm if side > 0 else -22.5 * ppm)
        sx1 = cx + (22.5 * ppm if side > 0 else -12.5 * ppm)
        beveled_rect(dr, sx0, gy - 78 * ppm, sx1, gy - 62 * ppm, 12, C_BLUE, C_INK, 3)
        dr.text((sx0 + 50, gy - 71.5 * ppm), "SPD", font=F_SPD, fill=C_GOLD)
        ax0 = cx + (14.0 * ppm if side > 0 else -21.5 * ppm)
        ax1 = cx + (21.5 * ppm if side > 0 else -14.0 * ppm)
        beveled_rect(dr, ax0, gy - 62 * ppm, ax1, gy - 51 * ppm, 8, C_DARK, C_INK, 3)
        beveled_rect(dr, ax0 - 6, gy - 51 * ppm, ax1 + 6, gy - 38 * ppm, 10, C_WHITE, C_INK, 3)
        beveled_rect(dr, ax0 + 10, gy - 49 * ppm, ax1 - 10, gy - 40 * ppm, 6, C_BLUE_LT, C_INK, 2)
        beveled_rect(dr, ax0 + 6, gy - 38 * ppm, ax1 - 6, gy - 32.5 * ppm, 6, C_DARK_DEEP, C_GOLD, 2)
        for fi in range(5):
            fx = ax0 + 14 + fi * ((ax1 - ax0 - 28) / 4.0)
            dr.ellipse([fx - 5, gy - 33.4 * ppm, fx + 5, gy - 31.6 * ppm], fill=C_SIREN, outline=C_INK, width=1)

    # Đầu Cảnh Sát Chống Bạo Động (Y=76..88.5m!)
    beveled_rect(dr, cx - 5.2 * ppm, gy - 87.5 * ppm, cx + 5.2 * ppm, gy - 76 * ppm, 12, C_WHITE, C_INK, 3)
    beveled_rect(dr, cx - 4.0 * ppm, gy - 88.5 * ppm, cx + 4.0 * ppm, gy - 84.5 * ppm, 6, C_BLUE, C_GOLD, 2)
    beveled_rect(dr, cx - 4.4 * ppm, gy - 83.5 * ppm, cx + 4.4 * ppm, gy - 79.2 * ppm, 6, C_GLASS, C_INK, 3)
    dr.line([(cx - 3.6 * ppm, gy - 82 * ppm), (cx + 3.6 * ppm, gy - 82 * ppm)], fill=C_GLASS_HI, width=3)
    beveled_rect(dr, cx - 3.2 * ppm, gy - 79 * ppm, cx + 3.2 * ppm, gy - 76.4 * ppm, 4, C_DARK, C_INK, 2)
    beveled_rect(dr, cx - 7.4 * ppm, gy - 84.5 * ppm, cx - 5.2 * ppm, gy - 78.5 * ppm, 5, C_SIREN, C_INK, 3)
    beveled_rect(dr, cx + 5.2 * ppm, gy - 84.5 * ppm, cx + 7.4 * ppm, gy - 78.5 * ppm, 5, C_SIREN, C_INK, 3)

    # Khớp & kích thước thoáng tuyệt đối (88.5m cách cẳng tay trái >35px!)
    draw_pivot(dr, cx, gy - 44 * ppm, "Pelvis (Y=44m)", dx=18, dy=-12)
    draw_dim_v(dr, cx - 33.0 * ppm, gy - 88.5 * ppm, gy, "88,5 m (CAO TỔNG ROBO)")
    draw_dim_h(dr, cx - 17.5 * ppm, cx + 17.5 * ppm, gy + 66, "35,0 m (RỘNG THÂN / CHÂN)")

    draw_callout(dr, cx + 6.5 * ppm, gy - 82 * ppm, cx + 23.5 * ppm, gy - 85 * ppm, "Mũ chống bạo động + Visor + 2 Đèn còi đỏ", right=True)
    draw_callout(dr, cx + 6.0 * ppm, gy - 63 * ppm, cx + 24.5 * ppm, gy - 66 * ppm, "Lưới Đen–Xanh/Vàng (Volcanic Buster 60M HP)", right=True)
    draw_callout(dr, cx + 18.5 * ppm, gy - 33 * ppm, cx + 25.0 * ppm, gy - 36 * ppm, "5 nòng Finger Missiles mỗi tay + Catch Rope", right=True)
    draw_callout(dr, cx + 19.5 * ppm, gy - 23.5 * ppm, cx + 25.0 * ppm, gy - 17 * ppm, "Pháo gối Knee Brace Beams (từ Crawler Beam)", right=True)

    # --- 2) MẶT BÊN (SIDE ELEVATION · 88,5 m) ---
    cx_s = 2590.0
    dr.text((cx_s - 200, 174), "2. MẶT BÊN (SIDE · DÀY GIÁP & LƯNG)", font=F_HDR, fill=C_GOLD)
    draw_ground_line(dr, cx_s - 340, cx_s + 340, gy)
    beveled_rect(dr, cx_s - 13 * ppm, gy - 26 * ppm, cx_s + 11 * ppm, gy, 12, C_WHITE, C_INK, 3)
    beveled_rect(dr, cx_s + 6 * ppm, gy - 24 * ppm, cx_s + 12 * ppm, gy - 2 * ppm, 6, C_DARK_DEEP, C_DIM, 2)
    beveled_rect(dr, cx_s - 9 * ppm, gy - 44 * ppm, cx_s + 9 * ppm, gy - 25 * ppm, 10, C_WHITE_SH, C_INK, 3)
    beveled_rect(dr, cx_s - 15 * ppm, gy - 28 * ppm, cx_s - 4 * ppm, gy - 21 * ppm, 6, C_DARK, C_GOLD, 3)
    beveled_rect(dr, cx_s - 11 * ppm, gy - 76 * ppm, cx_s + 11 * ppm, gy - 44 * ppm, 14, C_WHITE, C_INK, 3)
    beveled_rect(dr, cx_s + 9 * ppm, gy - 74 * ppm, cx_s + 16 * ppm, gy - 48 * ppm, 10, C_GLASS, C_INK, 3)
    beveled_rect(dr, cx_s - 5 * ppm, gy - 77 * ppm, cx_s + 6 * ppm, gy - 62 * ppm, 10, C_BLUE, C_INK, 3)
    beveled_rect(dr, cx_s - 4 * ppm, gy - 62 * ppm, cx_s + 4 * ppm, gy - 32 * ppm, 8, C_WHITE_SH, C_INK, 3)
    beveled_rect(dr, cx_s - 5.5 * ppm, gy - 88.5 * ppm, cx_s + 5.5 * ppm, gy - 76 * ppm, 10, C_WHITE, C_INK, 3)
    beveled_rect(dr, cx_s - 6.0 * ppm, gy - 83.5 * ppm, cx_s - 1.5 * ppm, gy - 79 * ppm, 4, C_GLASS, C_INK, 2)
    beveled_rect(dr, cx_s - 1.0 * ppm, gy - 84.5 * ppm, cx_s + 2.5 * ppm, gy - 78.5 * ppm, 4, C_SIREN, C_INK, 2)
    draw_vector_tri(dr, cx_s - 122, gy + 61, "left", 9.0, C_GOLD)
    dr.text((cx_s - 104, gy + 50), "MẶT TRƯỚC (-Z)", font=F_LBL, fill=C_GOLD)

    # --- 3) MẶT SAU (BACK ELEVATION · 88,5 m) ---
    cx_b = 3370.0
    dr.text((cx_b - 220, 174), "3. MẶT SAU (BACK · GIÁP LƯNG & BÁNH XÍCH)", font=F_HDR, fill=C_GOLD)
    draw_ground_line(dr, cx_b - 400, cx_b + 400, gy)
    for side in (-1, 1):
        lx0 = cx_b + (2.0 * ppm if side > 0 else -17.5 * ppm)
        lx1 = cx_b + (17.5 * ppm if side > 0 else -2.0 * ppm)
        beveled_rect(dr, lx0, gy - 42 * ppm, lx1, gy, 12, C_WHITE_SH, C_INK, 3)
        beveled_rect(dr, lx0 + 28, gy - 38 * ppm, lx1 - 28, gy - 4 * ppm, 6, C_DARK_DEEP, C_DIM, 2)
        for tr in range(1, 9):
            yy = gy - 4 * ppm - tr * 3.8 * ppm
            dr.line([(lx0 + 32, yy), (lx1 - 32, yy)], fill=C_DARK, width=3)
    beveled_rect(dr, cx_b - 13 * ppm, gy - 76 * ppm, cx_b + 13 * ppm, gy - 44 * ppm, 14, C_WHITE, C_INK, 3)
    beveled_rect(dr, cx_b - 11.5 * ppm, gy - 74 * ppm, cx_b - 2.0 * ppm, gy - 54 * ppm, 8, C_GLASS, C_INK, 3)
    beveled_rect(dr, cx_b + 2.0 * ppm, gy - 74 * ppm, cx_b + 11.5 * ppm, gy - 54 * ppm, 8, C_GLASS, C_INK, 3)
    beveled_rect(dr, cx_b - 5.5 * ppm, gy - 54 * ppm, cx_b + 5.5 * ppm, gy - 45 * ppm, 8, C_BLUE, C_GOLD, 2)
    for side in (-1, 1):
        sx0 = cx_b + (12.5 * ppm if side > 0 else -20.5 * ppm)
        sx1 = cx_b + (20.5 * ppm if side > 0 else -12.5 * ppm)
        beveled_rect(dr, sx0, gy - 78 * ppm, sx1, gy - 62 * ppm, 10, C_BLUE, C_INK, 3)
        beveled_rect(dr, sx0 + 8, gy - 62 * ppm, sx1 - 8, gy - 32 * ppm, 8, C_DARK, C_INK, 2)
    beveled_rect(dr, cx_b - 5.2 * ppm, gy - 88.5 * ppm, cx_b + 5.2 * ppm, gy - 76 * ppm, 10, C_WHITE_SH, C_INK, 3)

    out_path = os.path.join(OUT_DIR, "blueprint_robo.png")
    img.save(out_path, optimize=True)
    return out_path


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    paths = [make_blueprint_hq(), make_blueprint_crawler(), make_blueprint_robo()]
    for p in paths:
        sz = os.path.getsize(p) / (1024 * 1024)
        print(f"[OK] {p} ({sz:.2f} MB)")
