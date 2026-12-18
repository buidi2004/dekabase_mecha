#!/usr/bin/env python3
"""Quantitative Silhouette IoU + 10-Band Width Profile Calibrator (following blender-image-to-3d gate protocol).

1) Builds clean border-floodfill RGBA mattes for real TV suit Front / Left Side / Back
   (preserving interior royal-blue glass & stripes, stripping the outer blue grid background & watermark).
2) Renders transparent-background orthographic Front / Left Side / Back views from dekabase_master.blend.
3) Runs `.agents/skills/blender-image-to-3d/scripts/compose_review.py --measure` + generates
   a unified 3-view Cyan(missing)/Red(excess)/Green(overlap) Silhouette Diff & Band-Width report!
"""

import collections
import json
import os
import subprocess
import sys
import numpy as np
from PIL import Image, ImageDraw

ROOT = "/home/buidi/Documents/dekabase_mecha"
REFS = os.path.join(ROOT, "references")
MATTES = os.path.join(REFS, "mattes")
IOU_DIR = os.path.join(ROOT, "renders", "iou_qa")
COMPOSE_PY = os.path.join(ROOT, ".agents/skills/blender-image-to-3d/scripts/compose_review.py")
BLENDER = os.path.expanduser("~/.local/bin/blender")
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")

os.makedirs(MATTES, exist_ok=True)
os.makedirs(IOU_DIR, exist_ok=True)


def extract_tv_suit_matte(in_path: str, out_path: str, erase_bottom_right_logo: bool = False):
    """Flood-fill outer blue cyber-grid backdrop from image edges while preserving ALL interior blue armor."""
    im = Image.open(in_path).convert("RGB")
    arr = np.array(im, dtype=np.int16)
    h, w, _ = arr.shape

    if erase_bottom_right_logo:
        # Surgically strip ONLY the yellow lightning channel logo in bottom-right of ref_suit_back.png
        # (robot boots end at y=357 and x=207; preserve 100% of right boot!)
        arr[int(h * 0.895):, :] = arr[4, 4]
        arr[int(h * 0.805):, int(w * 0.928):] = arr[4, 4]
        sub = arr[int(h * 0.80):, int(w * 0.84):]
        yel = (sub[:, :, 0] > 125) & (sub[:, :, 1] > 105) & ((sub[:, :, 0] - sub[:, :, 2]) > 25)
        sub[yel] = arr[4, 4]

    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    # Outer cyber-grid backdrop has strong blue dominance (b > r + 28 and b > g + 14) and moderate-to-dark luminance
    # Also allow thin blue glow halo around silhouette (b > r + 22 and r < 115)
    is_bg_color = ((b - r) > 26) & ((b - g) > 12) & (r < 125) & (g < 165)

    visited = np.zeros((h, w), dtype=bool)
    q = collections.deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_color[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_color[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_color[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Also flood-fill inside the clean V-gap between legs (seed bottom-center at y=h-3, x=w//2)
    for sx in range(int(w * 0.44), int(w * 0.56)):
        if is_bg_color[h - 3, sx] and not visited[h - 3, sx]:
            visited[h - 3, sx] = True
            q.append((h - 3, sx))
    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_color[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Keep only largest connected foreground component (eliminates tiny floating cyber-grid star specks!)
    fg = ~visited
    comp_id = np.zeros((h, w), dtype=np.int32)
    cur_id = 0
    sizes = {}
    for y in range(h):
        for x in range(w):
            if fg[y, x] and comp_id[y, x] == 0:
                cur_id += 1
                cq = collections.deque([(y, x)])
                comp_id[y, x] = cur_id
                cnt = 0
                while cq:
                    py, px = cq.popleft()
                    cnt += 1
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = py + dy, px + dx
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and comp_id[ny, nx] == 0:
                            comp_id[ny, nx] = cur_id
                            cq.append((ny, nx))
                sizes[cur_id] = cnt
    if sizes:
        main_id = max(sizes, key=sizes.get)
        fg = (comp_id == main_id)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(arr, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.where(fg, 255, 0).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(out_path)
    return out_path


def render_transparent_orthos():
    """Render transparent-background Front, Left Side, and Back ortho views from dekabase_master.blend."""
    py_expr = f"""
import bpy, os
bpy.ops.wm.open_mainfile(filepath={BLEND!r})
cp = bpy.context.preferences.addons['cycles'].preferences
cp.compute_device_type = 'CUDA'
cp.get_devices()
for d in cp.devices: d.use = (d.type == 'CUDA')
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'GPU'
scene.cycles.samples = 2
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 1
scene.cycles.transmission_bounces = 0
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.use_nodes = False
floor = bpy.data.objects.get('Studio_Hangar_Floor')
if floor:
    floor.hide_render = True
for cam_name, fname in [('Cam_Front', 'ren_front.png'), ('Cam_Left', 'ren_side.png'), ('Cam_Back', 'ren_back.png')]:
    scene.camera = bpy.data.objects[cam_name]
    scene.render.resolution_x = 640
    scene.render.resolution_y = 800
    scene.render.filepath = os.path.join({IOU_DIR!r}, fname)
    bpy.ops.render.render(write_still=True)
print('TRANSPARENT_ORTHOS_OK')
"""
    subprocess.run([BLENDER, "--background", "--python-expr", py_expr], check=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


def make_diff_overlay(ref_matte_p: str, ren_p: str, out_diff_p: str, height: int = 512):
    """Create color-coded pixel diff map: Green=Match, Cyan=Missing in 3D, Red=Excess in 3D + IoU & 10-band report."""
    r_im = Image.open(ref_matte_p).convert("RGBA")
    n_im = Image.open(ren_p).convert("RGBA")
    rm = r_im.getchannel("A").point(lambda v: 255 if v > 16 else 0)
    nm = n_im.getchannel("A").point(lambda v: 255 if v > 16 else 0)
    rb, nb = rm.getbbox(), nm.getbbox()
    rm_c = rm.crop(rb)
    nm_c = nm.crop(nb)

    def fit_h(m, h):
        return m.resize((max(1, int(round(m.width * h / m.height))), h), Image.NEAREST)

    rm_s = fit_h(rm_c, height)
    nm_s = fit_h(nm_c, height)
    W = max(rm_s.width, nm_s.width) + 24

    def pad_center(m):
        c = Image.new("L", (W, height), 0)
        c.paste(m, ((W - m.width) // 2, 0))
        return np.array(c) > 127

    a = pad_center(rm_s)
    b = pad_center(nm_s)
    inter = int(np.logical_and(a, b).sum())
    union = int(np.logical_or(a, b).sum())
    iou_val = inter / union if union else 0.0

    # Color-coded diff canvas: Green=both, Cyan=ref only (missing in 3D!), Red=3D only (excess in 3D!)
    vis = np.full((height, W, 3), (18, 22, 30), dtype=np.uint8)
    vis[np.logical_and(a, b)] = (75, 225, 130)      # Match = Green
    vis[np.logical_and(a, ~b)] = (50, 215, 255)     # Ref only (MISSING in 3D) = Cyan
    vis[np.logical_and(~a, b)] = (255, 70, 90)      # 3D only (EXCESS in 3D) = Red

    # Compute 10-band width deltas (Band 0 = Top/Head -> Band 9 = Bottom/Feet)
    band_labels = [
        "B0 HeadTop", "B1 Head/Sh", "B2 Sh/UpCh", "B3 Chest/Arm", "B4 Ab/Fore",
        "B5 Pelv/Hand", "B6 Thighs", "B7 Knees", "B8 Shins", "B9 Boots"
    ]
    bands_info = []
    img_vis = Image.fromarray(vis, "RGB")
    draw = ImageDraw.Draw(img_vis)
    for bi in range(10):
        y = int((bi + 0.5) * height / 10)
        xs_a = np.where(a[y])[0]
        xs_b = np.where(b[y])[0]
        wa = (xs_a[-1] - xs_a[0] + 1) / height if len(xs_a) else 0.0
        wb = (xs_b[-1] - xs_b[0] + 1) / height if len(xs_b) else 0.0
        delta = wb - wa
        bands_info.append({
            "band": band_labels[bi],
            "ref_w": round(wa, 4),
            "ren_w": round(wb, 4),
            "delta": round(delta, 4),
        })
        draw.line([(0, y), (W, y)], fill=(60, 65, 80), width=1)
        col = (140, 255, 160) if abs(delta) <= 0.05 else ((255, 120, 120) if delta > 0 else (100, 225, 255))
        draw.text((4, max(0, y - 12)), f"{bi}:{delta:+.2f}", fill=col)

    img_vis.save(out_diff_p)
    return {
        "iou": round(iou_val, 4),
        "ref_aspect": round(rm_c.width / rm_c.height, 4),
        "ren_aspect": round(nm_c.width / nm_c.height, 4),
        "bands": bands_info,
    }


def main():
    m_front = extract_tv_suit_matte(os.path.join(REFS, "ref_suit_front.png"),  os.path.join(MATTES, "matte_front.png"), False)
    m_side  = extract_tv_suit_matte(os.path.join(REFS, "ref_suit_side_l.png"), os.path.join(MATTES, "matte_side.png"),  False)
    m_back  = extract_tv_suit_matte(os.path.join(REFS, "ref_suit_back.png"),   os.path.join(MATTES, "matte_back.png"),  True)

    render_transparent_orthos()

    report = {}
    diff_imgs = []
    for key, mp, rp in [
        ("front", m_front, os.path.join(IOU_DIR, "ren_front.png")),
        ("side",  m_side,  os.path.join(IOU_DIR, "ren_side.png")),
        ("back",  m_back,  os.path.join(IOU_DIR, "ren_back.png")),
    ]:
        # Run official installed blender-image-to-3d compose_review.py!
        comp_out = os.path.join(IOU_DIR, f"compose_{key}.png")
        subprocess.run([
            sys.executable, COMPOSE_PY,
            "--ref", mp, "--render", rp, "--out", comp_out,
            "--overlay", "0.5", "--gameplay-px", "128", "--measure", "--height", "640"
        ], check=True)
        diff_out = os.path.join(IOU_DIR, f"diff_{key}.png")
        info = make_diff_overlay(mp, rp, diff_out, height=512)
        report[key] = info
        diff_imgs.append((key, diff_out, info["iou"]))

    # Stitch 3-view Cyan/Red/Green Silhouette Diff Board
    ims = [Image.open(p) for _, p, _ in diff_imgs]
    pad = 16
    tw = sum(im.width for im in ims) + pad * 4
    th = max(im.height for im in ims) + 64
    board = Image.new("RGB", (tw, th), (14, 16, 22))
    draw = ImageDraw.Draw(board)
    draw.text((16, 8), "SILHOUETTE IoU DIFF MAP — GREEN=Match | CYAN=Missing in 3D (Real Suit has mass) | RED=Excess in 3D (Sticks out past Suit)", fill=(255, 225, 110))
    cx = pad
    for (key, _, iou_v), im in zip(diff_imgs, ims):
        draw.text((cx, 34), f"{key.upper()}  IoU = {iou_v:.4f}", fill=(120, 255, 180) if iou_v >= 0.85 else (255, 160, 100))
        board.paste(im, (cx, 54))
        cx += im.width + pad
    board_p = os.path.join(IOU_DIR, "iou_diff_board.png")
    board.save(board_p)

    rep_p = os.path.join(IOU_DIR, "iou_report.json")
    with open(rep_p, "w") as f:
        json.dump(report, f, indent=2)
    print("\n=== QUANTITATIVE SILHOUETTE IoU REPORT ===")
    for k, v in report.items():
        print(f"  {k.upper():6s}: IoU={v['iou']:.4f} | aspect ref={v['ref_aspect']:.3f} vs 3D={v['ren_aspect']:.3f}")
        for b in v["bands"]:
            flag = " <-- FIX" if abs(b["delta"]) > 0.05 else ""
            print(f"    {b['band']:13s}: ref={b['ref_w']:.3f} 3D={b['ren_w']:.3f} delta={b['delta']:+.3f}{flag}")
    print("BOARD:", board_p)


if __name__ == "__main__":
    main()
