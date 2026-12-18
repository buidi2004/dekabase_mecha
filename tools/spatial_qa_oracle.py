#!/usr/bin/env python3
"""Stage 4 — Spatial QA Oracle (2D Silhouette XOR + Canny Structural Edge Diff).

Mathematically compares an orthographic/matched 3D render against a reference photo:
  - Border-connected background segmentation (safe for white mecha on white studio bg!)
  - Exact Silhouette IoU + Aspect-Ratio delta
  - Color-coded XOR Diff map (Grey=Match, GREEN=MISSING_IN_3D, RED=EXCESS_IN_3D)
  - Canny Structural Edge Overlap + Edge F1 (flags missing internal brackets/louvers)
  - 4-panel labeled QA board ([REF | RENDER | XOR DIFF | CANNY EDGES])
  - JSON defect report with Top 5 normalized [x, y, w, h] bounding boxes
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

import cv2
import numpy as np


def extract_foreground_mask(img_raw: np.ndarray, bg_thresh: int = 20) -> tuple[np.ndarray, np.ndarray]:
    """Return (bgr, binary_fg_mask) using alpha when present, else border-floodfill."""
    if img_raw is None:
        raise ValueError("Failed to read image (cv2.imread returned None).")

    if img_raw.ndim == 2:
        bgr = cv2.cvtColor(img_raw, cv2.COLOR_GRAY2BGR)
        alpha = None
    elif img_raw.shape[2] == 4:
        bgr = img_raw[:, :, :3].copy()
        alpha = img_raw[:, :, 3]
    else:
        bgr = img_raw[:, :, :3].copy()
        alpha = None

    # Use true alpha matte when image actually has transparent border pixels
    if alpha is not None and float((alpha < 20).mean()) > 0.02:
        mask = (alpha > 20).astype(np.uint8) * 255
        return bgr, mask

    # Border-connected floodfill against outer-frame median color (never punches holes inside white armor!)
    h, w = bgr.shape[:2]
    border_pixels = np.concatenate(
        [bgr[0, :, :], bgr[-1, :, :], bgr[:, 0, :], bgr[:, -1, :]],
        axis=0,
    )
    bg_color = np.median(border_pixels, axis=0).astype(np.int16)
    diff = np.max(np.abs(bgr.astype(np.int16) - bg_color[None, None, :]), axis=2)
    bg_cand = (diff <= bg_thresh).astype(np.uint8)

    num_labels, labels = cv2.connectedComponents(bg_cand, connectivity=4)
    border_labels = set(np.unique(labels[0, :]).tolist())
    border_labels.update(np.unique(labels[-1, :]).tolist())
    border_labels.update(np.unique(labels[:, 0]).tolist())
    border_labels.update(np.unique(labels[:, -1]).tolist())
    border_labels.discard(0)

    is_bg = np.isin(labels, list(border_labels))
    fg = (~is_bg).astype(np.uint8) * 255

    # Clean 1-2px studio fringe noise while preserving crisp silhouette corners
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
    fg = cv2.morphologyEx(fg, cv2.MORPH_OPEN, kernel, iterations=1)
    fg = cv2.morphologyEx(fg, cv2.MORPH_CLOSE, kernel, iterations=1)
    return bgr, fg


def normalize_silhouette(
    img_raw: np.ndarray,
    size: int = 512,
    bg_thresh: int = 20,
) -> tuple[np.ndarray, np.ndarray, float]:
    """Tightly crop to foreground bbox, center on uniform square canvas, return (bgr, bool_mask, aspect_wh)."""
    bgr, mask = extract_foreground_mask(img_raw, bg_thresh=bg_thresh)
    ys, xs = np.where(mask > 127)
    if len(xs) == 0:
        raise ValueError("Empty foreground silhouette mask — check image background or --bg-thresh.")

    x0, x1, y0, y1 = int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())
    crop_bgr = bgr[y0 : y1 + 1, x0 : x1 + 1]
    crop_mask = mask[y0 : y1 + 1, x0 : x1 + 1]

    ch, cw = crop_mask.shape
    aspect_wh = float(cw / max(ch, 1))
    scale = (size * 0.90) / max(ch, cw)
    nh, nw = max(1, int(round(ch * scale))), max(1, int(round(cw * scale)))

    rs_bgr = cv2.resize(crop_bgr, (nw, nh), interpolation=cv2.INTER_AREA)
    rs_mask = cv2.resize(crop_mask, (nw, nh), interpolation=cv2.INTER_NEAREST)

    canvas_bgr = np.full((size, size, 3), 24, dtype=np.uint8)
    canvas_mask = np.zeros((size, size), dtype=np.uint8)
    oy, ox = (size - nh) // 2, (size - nw) // 2
    canvas_bgr[oy : oy + nh, ox : ox + nw] = np.where(rs_mask[:, :, None] > 127, rs_bgr, 24)
    canvas_mask[oy : oy + nh, ox : ox + nw] = rs_mask
    return canvas_bgr, (canvas_mask > 127), aspect_wh


def top_defect_regions(
    bin_map: np.ndarray,
    label: str,
    size: int,
    fg_area: int,
    min_area: int = 120,
    top_k: int = 5,
) -> list[dict[str, Any]]:
    """Extract largest connected error blobs with normalized XYWH bounding boxes."""
    num, _, stats, _ = cv2.connectedComponentsWithStats(bin_map.astype(np.uint8), connectivity=8)
    boxes: list[dict[str, Any]] = []
    for idx in range(1, num):
        x, y, w, h, area = (int(v) for v in stats[idx])
        if area < min_area:
            continue
        boxes.append(
            {
                "type": label,
                "area_px": area,
                "area_pct_fg": round(100.0 * area / max(fg_area, 1), 2),
                "pixel_bbox_xywh": [x, y, w, h],
                "norm_bbox_xywh": [
                    round(x / size, 3),
                    round(y / size, 3),
                    round(w / size, 3),
                    round(h / size, 3),
                ],
                "center_norm_xy": [
                    round((x + 0.5 * w) / size, 3),
                    round((y + 0.5 * h) / size, 3),
                ],
            }
        )
    boxes.sort(key=lambda b: b["area_px"], reverse=True)
    return boxes[:top_k]


def _header_tile(img: np.ndarray, title: str, subtitle: str = "") -> np.ndarray:
    """Attach a crisp dark header strip above a panel for the 4-panel QA board."""
    h, w = img.shape[:2]
    bar_h = 44
    out = np.full((h + bar_h, w, 3), 18, dtype=np.uint8)
    out[bar_h:, :] = img
    cv2.putText(out, title, (10, 20), cv2.FONT_HERSHEY_SIMPLEX, 0.54, (240, 240, 240), 1, cv2.LINE_AA)
    if subtitle:
        cv2.putText(out, subtitle, (10, 38), cv2.FONT_HERSHEY_SIMPLEX, 0.44, (150, 210, 255), 1, cv2.LINE_AA)
    return out


def run_oracle(
    ref_path: str,
    render_path: str,
    out_prefix: str,
    size: int = 512,
    min_area: int = 120,
    bg_thresh: int = 20,
) -> dict[str, Any]:
    ref_raw = cv2.imread(ref_path, cv2.IMREAD_UNCHANGED)
    ren_raw = cv2.imread(render_path, cv2.IMREAD_UNCHANGED)
    if ref_raw is None:
        raise FileNotFoundError(f"Could not read --ref image: {ref_path}")
    if ren_raw is None:
        raise FileNotFoundError(f"Could not read --render image: {render_path}")

    ref_bgr, ref_m, ref_aspect = normalize_silhouette(ref_raw, size=size, bg_thresh=bg_thresh)
    ren_bgr, ren_m, ren_aspect = normalize_silhouette(ren_raw, size=size, bg_thresh=bg_thresh)

    inter = int(np.logical_and(ref_m, ren_m).sum())
    union = int(np.logical_or(ref_m, ren_m).sum())
    ref_area = int(ref_m.sum())
    iou = float(inter / max(union, 1))

    missing = np.logical_and(ref_m, ~ren_m)
    excess = np.logical_and(~ref_m, ren_m)
    missing_ratio = float(missing.sum() / max(ref_area, 1))
    excess_ratio = float(excess.sum() / max(ref_area, 1))

    xor_vis = np.full_like(ref_bgr, 16)
    xor_vis[np.logical_and(ref_m, ren_m)] = (210, 210, 210)
    xor_vis[missing] = (40, 235, 60)   # BGR Green = MISSING_IN_3D
    xor_vis[excess] = (40, 55, 245)    # BGR Red   = EXCESS_IN_3D

    miss_boxes = top_defect_regions(missing, "MISSING_IN_3D", size, ref_area, min_area=min_area, top_k=5)
    exc_boxes = top_defect_regions(excess, "EXCESS_IN_3D", size, ref_area, min_area=min_area, top_k=5)

    # Annotate top defect boxes directly on XOR map for instant visual triage
    xor_annot = xor_vis.copy()
    for idx, box in enumerate(miss_boxes, start=1):
        x, y, w, h = box["pixel_bbox_xywh"]
        cv2.rectangle(xor_annot, (x, y), (x + w, y + h), (0, 255, 160), 1)
        cv2.putText(xor_annot, f"M{idx}", (x + 2, max(12, y + 12)), cv2.FONT_HERSHEY_SIMPLEX, 0.42, (255, 255, 255), 1, cv2.LINE_AA)
    for idx, box in enumerate(exc_boxes, start=1):
        x, y, w, h = box["pixel_bbox_xywh"]
        cv2.rectangle(xor_annot, (x, y), (x + w, y + h), (90, 140, 255), 1)
        cv2.putText(xor_annot, f"E{idx}", (x + 2, max(12, y + 12)), cv2.FONT_HERSHEY_SIMPLEX, 0.42, (255, 255, 255), 1, cv2.LINE_AA)

    # Internal structural Canny edge overlap (dilated 3px tolerance for F1 score)
    ref_gray = cv2.cvtColor(ref_bgr, cv2.COLOR_BGR2GRAY)
    ren_gray = cv2.cvtColor(ren_bgr, cv2.COLOR_BGR2GRAY)
    ref_edge = (cv2.Canny(ref_gray, 60, 150) > 0) & ref_m
    ren_edge = (cv2.Canny(ren_gray, 60, 150) > 0) & ren_m

    tol_k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
    ref_dil = cv2.dilate(ref_edge.astype(np.uint8), tol_k) > 0
    ren_dil = cv2.dilate(ren_edge.astype(np.uint8), tol_k) > 0
    edge_prec = float((ren_edge & ref_dil).sum() / max(int(ren_edge.sum()), 1))
    edge_rec = float((ref_edge & ren_dil).sum() / max(int(ref_edge.sum()), 1))
    edge_f1 = float(2.0 * edge_prec * edge_rec / max(edge_prec + edge_rec, 1e-6))

    edge_vis = np.full_like(ref_bgr, 14)
    edge_vis[ref_edge] = (30, 235, 60)   # Green = Reference internal lines
    edge_vis[ren_edge] = (40, 60, 245)   # Red   = 3D Render internal lines
    edge_vis[ref_edge & ren_dil] = (245, 245, 245)
    edge_vis[ren_edge & ref_dil] = (245, 245, 245)

    # 4-panel labeled diagnostic board
    p1 = _header_tile(ref_bgr, "1. REFERENCE (NORMALIZED)", f"aspect W/H = {ref_aspect:.3f}")
    p2 = _header_tile(ren_bgr, "2. 3D RENDER (NORMALIZED)", f"aspect W/H = {ren_aspect:.3f} (diff {ren_aspect - ref_aspect:+.3f})")
    p3 = _header_tile(xor_annot, f"3. XOR SILHOUETTE (IoU={iou:.4f})", "GREEN=Missing in 3D | RED=Excess in 3D")
    p4 = _header_tile(edge_vis, f"4. STRUCTURAL EDGES (F1={edge_f1:.3f})", "WHITE=Aligned | GREEN=Ref | RED=3D")
    board = np.concatenate([p1, p2, p3, p4], axis=1)

    out_base = Path(out_prefix)
    out_base.parent.mkdir(parents=True, exist_ok=True)
    xor_path = f"{out_prefix}_xor.png"
    edge_path = f"{out_prefix}_edges.png"
    board_path = f"{out_prefix}_board.png"
    report_path = f"{out_prefix}_report.json"

    cv2.imwrite(xor_path, xor_annot)
    cv2.imwrite(edge_path, edge_vis)
    cv2.imwrite(board_path, board)

    # Strip pixel_bbox_xywh from compact JSON report
    clean_defects = []
    for box in miss_boxes + exc_boxes:
        entry = {k: v for k, v in box.items() if k != "pixel_bbox_xywh"}
        clean_defects.append(entry)

    report = {
        "ref_path": ref_path,
        "render_path": render_path,
        "silhouette_iou": round(iou, 4),
        "edge_f1": round(edge_f1, 4),
        "ref_aspect_wh": round(ref_aspect, 4),
        "render_aspect_wh": round(ren_aspect, 4),
        "aspect_diff": round(ren_aspect - ref_aspect, 4),
        "missing_ratio": round(missing_ratio, 4),
        "excess_ratio": round(excess_ratio, 4),
        "gate_pass_iou_090": bool(iou >= 0.90),
        "outputs": {
            "xor_png": xor_path,
            "edges_png": edge_path,
            "board_png": board_path,
            "report_json": report_path,
        },
        "top_defects": clean_defects,
    }
    with open(report_path, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=2)
    print(json.dumps(report, indent=2))
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description="Stage 4 Spatial QA Oracle (Silhouette XOR + Canny Edge Diff)")
    parser.add_argument("--ref", required=True, help="Reference photo or alpha matte")
    parser.add_argument("--render", required=True, help="Matched 3D render image")
    parser.add_argument("--out", default="work/qa_oracle", help="Output path prefix")
    parser.add_argument("--size", type=int, default=512, help="Square canvas resolution (default 512)")
    parser.add_argument("--min-area", type=int, default=120, help="Minimum defect blob area in px")
    parser.add_argument("--bg-thresh", type=int, default=20, help="Border background color tolerance")
    args = parser.parse_args()
    run_oracle(
        ref_path=args.ref,
        render_path=args.render,
        out_prefix=args.out,
        size=args.size,
        min_area=args.min_area,
        bg_thresh=args.bg_thresh,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
