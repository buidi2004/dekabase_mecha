#!/usr/bin/env python3
"""Chuẩn hóa & Cắt tự động bộ ảnh đa góc (4-View Orthographic Turnaround -> 4 ảnh vuông 1024x1024 gióng hàng ngang chuẩn 100%):
- Loại bỏ nền xám/bóng nhẹ quanh nền trắng -> trắng tinh #FFFFFF (cộng thêm bản PNG trong suốt RGBA).
- Tự phát hiện 4 vùng góc chiếu (Front · Left · Back · Right), cân bằng chiều cao & đường chân đế ngang hàng tuyệt đối.
- Xuất sẵn ảnh từng góc 1024x1024 dùng ngay cho Tripo AI P2.0 / Meshy 7.1 & N1 / Hyper3D Rodin / Hunyuan3D.
- Xuất thêm ảnh `qa_alignment_sheet.png` kẻ sẵn 5 đường gióng ngang chuẩn kỹ thuật để kiểm tra bằng mắt!

Cách chạy:
    python3 tools/chuan_hoa_multiview_ai.py
"""

import os
from typing import List, Tuple
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "ai_3d_pipeline", "raw_sheets")
OUT_DIR = os.path.join(ROOT, "ai_3d_pipeline", "multiview_ready")

FONT_BOLD_PATH = os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-SemiBold.ttf")

CLUSTERS = [
    ("01a_head_robo", "raw_01a_head_robo.png", "CUM 1A · DAU CANH SAT DEKABASE ROBO", ["FRONT", "LEFT", "BACK", "RIGHT"]),
    ("01b_anubian_crest", "raw_01b_anubian_crest.png", "CUM 1B · PHU HIEU DAU CHO ANUBIAN", ["FRONT", "LEFT", "BACK", "RIGHT"]),
    ("02_chest_volcanic", "raw_02_chest_volcanic.png", "CUM 2 · GIAP NGUC MO & LUOI VOLCANIC BUSTER", ["FRONT", "LEFT", "BACK", "RIGHT"]),
    ("03_shoulder_arm_l", "raw_03_shoulder_arm_l.png", "CUM 3 · VAI PHAO DAI & TAY FINGER MISSILES (TRAI)", ["FRONT", "OUTER", "BACK", "INNER"]),
    ("04a_knee_cannon", "raw_04a_knee_cannon.png", "CUM 4A · PHAO NONG DOI KNEE BRACE / CRAWLER BEAM", ["FRONT", "LEFT", "BACK", "RIGHT"]),
    ("04b_crawler_treads", "raw_04b_crawler_treads.png", "CUM 4B · BANH XICH CRAWLER & 5 TRUC BANH LAN", ["FRONT", "LEFT", "BACK", "RIGHT"]),
]


def load_font(sz: int):
    if os.path.exists(FONT_BOLD_PATH):
        return ImageFont.truetype(FONT_BOLD_PATH, sz)
    return ImageFont.load_default()


def is_fg_pixel(r: int, g: int, b: int, thresh: int = 240) -> bool:
    return (r < thresh) or (g < thresh) or (b < thresh)


def find_four_columns(img: Image.Image) -> List[Tuple[int, int, int, int]]:
    """Phát hiện 4 góc nhìn dọc theo trục X; tự động chọn 4 cụm lớn nhất hoặc tách thông minh nếu 2 góc chạm gần."""
    w, h = img.size
    rgb = img.convert("RGB")
    px = rgb.load()

    # Đếm mật độ điểm ảnh tiền cảnh theo từng cột X (bỏ 2% viền chống nhiễu mép)
    y0, y1 = int(h * 0.02), int(h * 0.98)
    col_counts = [0] * w
    for x in range(w):
        cnt = 0
        for y in range(y0, y1, 2):
            r, g, b = px[x, y]
            if is_fg_pixel(r, g, b, 236):
                cnt += 1
        col_counts[x] = cnt

    # Tách các khoảng X liên tục có tiền cảnh
    min_col = max(3, int((y1 - y0) * 0.008))
    segs = []
    in_seg = False
    s_start = 0
    for x in range(w):
        if col_counts[x] >= min_col:
            if not in_seg:
                s_start = x
                in_seg = True
        else:
            if in_seg:
                if x - s_start >= int(w * 0.04):
                    segs.append((s_start, x - 1))
                in_seg = False
    if in_seg and w - s_start >= int(w * 0.04):
        segs.append((s_start, w - 1))

    # Gộp các đoạn nhỏ cách nhau < 1.8% bề rộng ảnh (chi tiết rời như ăng-ten/đầu đạn cùng 1 góc)
    merged = []
    gap_tol = int(w * 0.018)
    for a, b in segs:
        if merged and (a - merged[-1][1]) <= gap_tol:
            merged[-1] = (merged[-1][0], b)
        else:
            merged.append((a, b))

    # Nếu chưa đủ 4 cụm (do 2 cụm dính hoặc chia đều), tự tách cụm rộng nhất tại cột có mật độ nhỏ nhất quanh giữa
    while len(merged) < 4 and merged:
        widest_i = max(range(len(merged)), key=lambda i: merged[i][1] - merged[i][0])
        a, b = merged[widest_i]
        lo = a + int((b - a) * 0.35)
        hi = a + int((b - a) * 0.65)
        split_x = min(range(lo, hi + 1), key=lambda x: col_counts[x])
        merged[widest_i : widest_i + 1] = [(a, split_x - 1), (split_x + 1, b)]

    # Nếu > 4 cụm (nhiễu lặt vặt), lấy 4 cụm diện tích lớn nhất rồi sắp theo thứ tự trái->phải
    if len(merged) > 4:
        merged.sort(key=lambda ab: sum(col_counts[ab[0] : ab[1] + 1]), reverse=True)
        merged = sorted(merged[:4], key=lambda ab: ab[0])

    # Tìm bbox (x0, y0, x1, y1) chính xác cho từng cụm
    boxes = []
    for xa, xb in merged:
        bx0, bx1, by0, by1 = xb, xa, h, 0
        for x in range(max(0, xa), min(w, xb + 1)):
            for y in range(y0, y1):
                r, g, b = px[x, y]
                if is_fg_pixel(r, g, b, 238):
                    if x < bx0: bx0 = x
                    if x > bx1: bx1 = x
                    if y < by0: by0 = y
                    if y > by1: by1 = y
        if bx1 > bx0 and by1 > by0:
            pad = 8
            boxes.append((max(0, bx0 - pad), max(0, by0 - pad), min(w, bx1 + pad), min(h, by1 + pad)))
    return boxes


def clean_white_and_alpha(crop: Image.Image) -> Tuple[Image.Image, Image.Image]:
    """Đẩy nền gần trắng về trắng tuyệt đối #FFFFFF và tạo bản nền trong suốt RGBA sạch biên."""
    rgb = crop.convert("RGB")
    w, h = rgb.size
    out_rgb = Image.new("RGB", (w, h), (255, 255, 255))
    out_rgba = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    src = rgb.load()
    dr = out_rgb.load()
    da = out_rgba.load()

    # Flood-fill nhẹ từ viền để chỉ xóa nền ngoài, không bao giờ đục thủng giáp trắng Anubicium bên trong!
    visited = [[False] * h for _ in range(w)]
    stack = []
    for x in range(w):
        stack.append((x, 0)); stack.append((x, h - 1))
    for y in range(h):
        stack.append((0, y)); stack.append((w - 1, y))

    bg = [[False] * h for _ in range(w)]
    while stack:
        cx, cy = stack.pop()
        if cx < 0 or cx >= w or cy < 0 or cy >= h or visited[cx][cy]:
            continue
        visited[cx][cy] = True
        r, g, b = src[cx, cy]
        # Điểm nền gần trắng & độ bão hòa cực thấp
        if min(r, g, b) >= 232 and (max(r, g, b) - min(r, g, b)) <= 16:
            bg[cx][cy] = True
            stack.append((cx + 1, cy))
            stack.append((cx - 1, cy))
            stack.append((cx, cy + 1))
            stack.append((cx, cy - 1))

    for x in range(w):
        for y in range(h):
            if bg[x][y]:
                dr[x, y] = (255, 255, 255)
                da[x, y] = (255, 255, 255, 0)
            else:
                r, g, b = src[x, y]
                dr[x, y] = (r, g, b)
                da[x, y] = (r, g, b, 255)
    return out_rgb, out_rgba


def process_cluster(cid: str, raw_file: str, title: str, labels: List[str]):
    raw_path = os.path.join(RAW_DIR, raw_file)
    if not os.path.exists(raw_path):
        print(f"[SKIP] Chưa có file gốc: {raw_path}")
        return False

    img = Image.open(raw_path).convert("RGB")
    boxes = find_four_columns(img)
    if len(boxes) != 4:
        print(f"[WARN] {cid}: phát hiện {len(boxes)} cụm thay vì 4! Dùng chia 4 khung đều dự phòng.")
        w, h = img.size
        qw = w // 4
        boxes = [(i * qw, int(h * 0.04), (i + 1) * qw, int(h * 0.96)) for i in range(4)]

    c_dir = os.path.join(OUT_DIR, cid)
    os.makedirs(c_dir, exist_ok=True)

    # Căn chuẩn tỷ lệ đồng nhất theo chiều cao mục tiêu (78% của khung 1024px = 798px, hoặc giới hạn bề ngang 84% = 860px)
    S = 1024
    target_h = 790
    max_w = 860
    cleaned_views = []
    # Trước tiên tính hệ số scale chung sao cho chiều cao đỉnh-đáy đồng bộ tuyệt đối giữa cả 4 góc!
    crops_clean = []
    for box in boxes:
        cr = img.crop(box)
        cr_rgb, cr_rgba = clean_white_and_alpha(cr)
        # Bbox chặt sau khi dọn nền trắng
        ab = cr_rgba.getbbox()
        if ab:
            cr_rgb = cr_rgb.crop(ab)
            cr_rgba = cr_rgba.crop(ab)
        crops_clean.append((cr_rgb, cr_rgba))

    # Tính max_aspect để không góc nào bị tràn chiều ngang khi đồng bộ chiều cao!
    max_aspect = max(c[0].size[0] / max(1, c[0].size[1]) for c in crops_clean)
    eff_h = min(target_h, int(max_w / max(0.25, max_aspect)))
    base_y = (S + eff_h) // 2  # Đường chân đế ngang hàng tuyệt đối giữa 4 ảnh!

    names = ["01_front", "02_left", "03_back", "04_right"]
    for idx, (cr_rgb, cr_rgba) in enumerate(crops_clean):
        cw, ch = cr_rgb.size
        nh = eff_h
        nw = max(1, int(round(cw * (nh / max(1, ch)))))
        res_rgb = cr_rgb.resize((nw, nh), Image.Resampling.LANCZOS)
        res_rgba = cr_rgba.resize((nw, nh), Image.Resampling.LANCZOS)

        canvas_w = Image.new("RGB", (S, S), (255, 255, 255))
        canvas_a = Image.new("RGBA", (S, S), (255, 255, 255, 0))
        px_x = (S - nw) // 2
        px_y = base_y - nh
        canvas_w.paste(res_rgb, (px_x, px_y))
        canvas_a.paste(res_rgba, (px_x, px_y))

        canvas_w.save(os.path.join(c_dir, f"{names[idx]}.png"))
        canvas_a.save(os.path.join(c_dir, f"{names[idx]}_transparent.png"))
        cleaned_views.append(canvas_w)

    # Tạo bảng kiểm định đường gióng ngang QA (2400 x 720)
    qa_w, qa_h = 2400, 720
    qa = Image.new("RGB", (qa_w, qa_h), (246, 249, 252))
    draw = ImageDraw.Draw(qa)
    # Thanh tiêu đề xanh SPD trên cùng
    draw.rectangle([0, 0, qa_w, 64], fill=(14, 34, 68))
    draw.text((28, 16), f"S.P.D. MULTI-VIEW QA  |  {title}  (1024x1024 · Giong hang ngang 100%)", fill=(255, 218, 72), font=load_font(26))

    tile = 580
    top_y = 92
    for i, vw in enumerate(cleaned_views):
        tx = 20 + i * 595
        th = vw.resize((tile, tile), Image.Resampling.LANCZOS)
        qa.paste(th, (tx, top_y))
        draw.rectangle([tx, top_y, tx + tile, top_y + tile], outline=(190, 206, 224), width=2)
        draw.rectangle([tx, top_y + tile - 36, tx + 165, top_y + tile], fill=(14, 34, 68))
        draw.text((tx + 14, top_y + tile - 30), f"{i + 1}. {labels[i]}", fill=(120, 224, 255), font=load_font(20))

    # Kẻ 5 đường gióng ngang kỹ thuật xuyên suốt cả 4 góc (Đỉnh · 25% · Tâm 50% · 75% · Đáy)
    y_top_obj = top_y + int((base_y - eff_h) * (tile / S))
    y_bot_obj = top_y + int(base_y * (tile / S))
    for k, frac in enumerate([0.0, 0.25, 0.50, 0.75, 1.0]):
        gy = int(y_top_obj + (y_bot_obj - y_top_obj) * frac)
        col = (220, 48, 48) if frac in (0.0, 1.0) else (28, 162, 220)
        for dx in range(12, qa_w - 12, 18):
            draw.line([(dx, gy), (min(dx + 10, qa_w - 12), gy)], fill=col, width=2 if frac in (0.0, 1.0) else 1)

    qa_path = os.path.join(c_dir, "qa_alignment_sheet.png")
    qa.save(qa_path)
    print(f"[OK] {cid}: xuất 4 góc 1024px + transparent + {qa_path}")
    return True


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    ok = 0
    for cid, rf, title, labels in CLUSTERS:
        if process_cluster(cid, rf, title, labels):
            ok += 1
    print(f"[DONE] Đã chuẩn hóa & gióng hàng ngang {ok}/{len(CLUSTERS)} cụm Multi-View AI 3D.")


if __name__ == "__main__":
    main()
