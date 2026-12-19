#!/usr/bin/env python3
"""Shared Museum-Grade Tileable PBR Material Map Generator (Albedo / ORM / Tangent-Space Normal)
for BOTH Form 1A (`dekabase_cockpit_form1_hq.glb`) and Form 2 (`dekabase_cockpit.glb`).

Produces compact, seamlessly tileable 512x512 glTF 2.0 native PBR textures:
  - ORM channel layout: R = Ambient Occlusion, G = Roughness, B = Metallic
  - Normal map layout: OpenGL / glTF (+X right, +Y up, +Z out) tangent-space normal
"""

import os
import numpy as np
from PIL import Image, ImageFilter

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "cockpit", "pbr_maps")
os.makedirs(OUT_DIR, exist_ok=True)


def height_to_normal(h: np.ndarray, strength: float = 2.0) -> np.ndarray:
    """Convert a seamlessly tileable float32 heightfield [0..1] into an OpenGL/glTF uint8 tangent-space normal map."""
    h = h.astype(np.float32)
    # Periodic Scharr-like gradient for seamless tiling & razor-clean micro bevels
    dx = (
        3.0 * (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1))
        + np.roll(np.roll(h, -1, axis=0), -1, axis=1)
        - np.roll(np.roll(h, -1, axis=0), 1, axis=1)
        + np.roll(np.roll(h, 1, axis=0), -1, axis=1)
        - np.roll(np.roll(h, 1, axis=0), 1, axis=1)
    ) / 10.0
    dy = (
        3.0 * (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0))
        + np.roll(np.roll(h, -1, axis=0), -1, axis=1)
        + np.roll(np.roll(h, -1, axis=0), 1, axis=1)
        - np.roll(np.roll(h, 1, axis=0), -1, axis=1)
        - np.roll(np.roll(h, 1, axis=0), 1, axis=1)
    ) / 10.0

    # OpenGL tangent space: +U is right (+X), +V is up (-row), so flip dy sign for +Y up
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len

    rgb = np.stack([
        np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    return rgb


def tile_noise(size: int, grid: int, rng: np.random.Generator) -> np.ndarray:
    """Fast seamlessly tileable smooth value noise via bilinear upsampling."""
    base = rng.random((grid, grid), dtype=np.float32)
    im = Image.fromarray((base * 255.0).astype(np.uint8), "L")
    # Pad by 1 tile border using periodic wrap before smooth resize for 100% seamless edges
    padded = np.pad(base, 1, mode="wrap")
    pim = Image.fromarray((padded * 255.0).astype(np.uint8), "L")
    up_sz = int(round(size * (grid + 2) / grid))
    up = np.asarray(pim.resize((up_sz, up_sz), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
    crop = int(round(size / grid))
    return up[crop:crop + size, crop:crop + size]


def fbm_tile(size: int, octaves: list[tuple[int, float]], seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    w_tot = 0.0
    for g, w in octaves:
        acc += tile_noise(size, g, rng) * w
        w_tot += w
    return acc / max(w_tot, 1e-6)


def save_rgb(arr: np.ndarray, name: str):
    p = os.path.join(OUT_DIR, name)
    Image.fromarray(arr.astype(np.uint8), "RGB").save(p, optimize=True)
    kb = os.path.getsize(p) / 1024.0
    print(f"  [PBR] {name:36s} {arr.shape[1]}x{arr.shape[0]} ({kb:6.1f} KB)")


def build_wall_brushed_steel():
    """1. Anodized satin brushed steel / painted bulkhead panels (subtle seam lines, horizontal micro-grain, rivet dimples)."""
    S = 512
    rng = np.random.default_rng(101)
    # Anisotropic horizontal brushed streaks (seamless)
    streak_1d = rng.normal(0.5, 0.16, (S, 16)).astype(np.float32)
    st_im = Image.fromarray(np.clip(streak_1d * 255.0, 0, 255).astype(np.uint8), "L")
    streaks = np.asarray(st_im.resize((S, S), Image.Resampling.BILINEAR), dtype=np.float32) / 255.0

    # Subtle powder-coat micro-stipple & broad studio paint sheen variation
    broad = fbm_tile(S, [(4, 0.55), (12, 0.30), (32, 0.15)], seed=102)
    fine = fbm_tile(S, [(64, 0.6), (128, 0.4)], seed=103)

    # Architectural panel bevel grid (2x2 panels per tile) + subtle countersunk rivets near panel corners
    h = np.full((S, S), 0.72, dtype=np.float32)
    h += (streaks - 0.5) * 0.055 + (fine - 0.5) * 0.035 + (broad - 0.5) * 0.025

    ao = np.full((S, S), 0.96, dtype=np.float32) - (1.0 - broad) * 0.05
    # Crisp 3px chamfered panel grooves at 0 and S//2
    for pos in (0, S // 2):
        for off, depth in ((-2, 0.08), (-1, 0.22), (0, 0.38), (1, 0.22), (2, 0.08)):
            idx = (pos + off) % S
            h[idx, :] -= depth * 0.55
            h[:, idx] -= depth * 0.40
            ao[idx, :] = np.minimum(ao[idx, :], 1.0 - depth * 0.62)
            ao[:, idx] = np.minimum(ao[:, idx], 1.0 - depth * 0.52)

    # Subtle countersunk corner micro-rivets
    yy, xx = np.mgrid[0:S, 0:S]
    for cy in (20, S // 2 - 20, S // 2 + 20, S - 20):
        for cx in (20, S // 2 - 20, S // 2 + 20, S - 20):
            dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
            ring = np.clip(1.0 - np.abs(dist - 3.2) / 1.5, 0.0, 1.0)
            h -= ring * 0.18
            ao -= ring * 0.14

    # Neutral light grey tint-friendly albedo (modulated by material Base Color or per-surface tint)
    # Wait: in glTF, BaseColorTexture multiplies BaseColorFactor! So a neutral ~0.92..1.00 micro-albedo works with ANY tint!
    alb_val = np.clip(0.95 + (streaks - 0.5) * 0.06 + (broad - 0.5) * 0.05 - (1.0 - ao) * 0.24, 0.68, 1.0)
    alb = np.stack([alb_val, alb_val, alb_val], axis=-1) * 255.0

    # Roughness variation around 0.42..0.54 (satin studio painted steel)
    rough = np.clip(0.44 + (broad - 0.5) * 0.14 + (streaks - 0.5) * 0.08 + (1.0 - ao) * 0.22, 0.28, 0.72)
    # Metallic around 0.18 (slightly more metallic along brushed highlights, less in seam grooves)
    met = np.clip(0.18 + (streaks - 0.5) * 0.06 - (1.0 - ao) * 0.14, 0.02, 0.30)

    orm = np.stack([np.clip(ao * 255, 0, 255), np.clip(rough * 255, 0, 255), np.clip(met * 255, 0, 255)], axis=-1)
    nrm = height_to_normal(h, strength=2.6)

    save_rgb(alb, "pbr_wall_steel_albedo.png")
    save_rgb(orm, "pbr_wall_steel_orm.png")
    save_rgb(nrm, "pbr_wall_steel_normal.png")


def build_gunmetal_console():
    """2. Bead-blasted dark anodized gunmetal console & podium chassis (fine stipple + machined seam bevels)."""
    S = 512
    broad = fbm_tile(S, [(4, 0.5), (12, 0.35), (28, 0.15)], seed=201)
    stipple = fbm_tile(S, [(64, 0.45), (128, 0.55)], seed=202)
    h = 0.65 + (stipple - 0.5) * 0.08 + (broad - 0.5) * 0.04
    ao = np.full((S, S), 0.96, dtype=np.float32) - (1.0 - broad) * 0.06

    # Crisp chassis plate divider seam
    for pos in (0, S // 2):
        for off, depth in ((-1, 0.18), (0, 0.34), (1, 0.18)):
            idx = (pos + off) % S
            h[idx, :] -= depth * 0.45
            ao[idx, :] = np.minimum(ao[idx, :], 1.0 - depth * 0.55)

    alb_val = np.clip(0.94 + (broad - 0.5) * 0.08 + (stipple - 0.5) * 0.05 - (1.0 - ao) * 0.25, 0.65, 1.0)
    alb = np.stack([alb_val, alb_val, alb_val], axis=-1) * 255.0
    rough = np.clip(0.38 + (broad - 0.5) * 0.14 + (stipple - 0.5) * 0.08, 0.24, 0.62)
    met = np.clip(0.32 + (broad - 0.5) * 0.08, 0.18, 0.48)

    orm = np.stack([np.clip(ao * 255, 0, 255), np.clip(rough * 255, 0, 255), np.clip(met * 255, 0, 255)], axis=-1)
    nrm = height_to_normal(h, strength=2.8)

    save_rgb(alb, "pbr_gunmetal_albedo.png")
    save_rgb(orm, "pbr_gunmetal_orm.png")
    save_rgb(nrm, "pbr_gunmetal_normal.png")


def build_floor_deck():
    """3. Industrial command-bridge anti-slip charcoal steel floor deck (micro-ribbed tread + panel seams + scuff breakup)."""
    S = 512
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    broad = fbm_tile(S, [(4, 0.55), (10, 0.30), (24, 0.15)], seed=301)
    fine = fbm_tile(S, [(64, 0.5), (128, 0.5)], seed=302)

    # Subtle diagonal diamond micro-tread bars (non-noisy, architectural studio floor scale!)
    u = (xx + yy) / 16.0
    v = (xx - yy) / 16.0
    cell_u = np.abs((u % 2.0) - 1.0)
    cell_v = np.abs((v % 2.0) - 1.0)
    tread = np.clip(1.0 - np.maximum(cell_u * 2.2, cell_v * 0.7), 0.0, 1.0) * 0.12
    tread2 = np.clip(1.0 - np.maximum(cell_v * 2.2, cell_u * 0.7), 0.0, 1.0) * 0.12
    h = 0.55 + np.maximum(tread, tread2) + (fine - 0.5) * 0.03
    ao = np.full((S, S), 0.94, dtype=np.float32) - (1.0 - broad) * 0.08

    # Deck plate expansion joints
    for pos in (0, S // 2):
        for off, depth in ((-2, 0.10), (-1, 0.25), (0, 0.42), (1, 0.25), (2, 0.10)):
            idx = (pos + off) % S
            h[idx, :] -= depth * 0.65
            h[:, idx] -= depth * 0.65
            ao[idx, :] = np.minimum(ao[idx, :], 1.0 - depth * 0.70)
            ao[:, idx] = np.minimum(ao[:, idx], 1.0 - depth * 0.70)

    alb_val = np.clip(0.92 + (broad - 0.5) * 0.10 + tread * 0.35 - (1.0 - ao) * 0.28, 0.62, 1.0)
    alb = np.stack([alb_val, alb_val, alb_val], axis=-1) * 255.0
    # Slight polished wear on high tread peaks, rougher matte in recessed floor pockets
    rough = np.clip(0.46 + (broad - 0.5) * 0.16 - np.maximum(tread, tread2) * 0.75 + (1.0 - ao) * 0.20, 0.26, 0.74)
    met = np.clip(0.28 + np.maximum(tread, tread2) * 0.55 - (1.0 - ao) * 0.15, 0.08, 0.46)

    orm = np.stack([np.clip(ao * 255, 0, 255), np.clip(rough * 255, 0, 255), np.clip(met * 255, 0, 255)], axis=-1)
    nrm = height_to_normal(h, strength=3.0)

    save_rgb(alb, "pbr_floor_deck_albedo.png")
    save_rgb(orm, "pbr_floor_deck_orm.png")
    save_rgb(nrm, "pbr_floor_deck_normal.png")


def build_captain_leather():
    """4. Tactile pebbled matte-black studio leather with subtle tailored stitch grooves (Captain's Chair & bolster)."""
    S = 512
    # Multi-scale organic pebble cellular grain using Voronoi-like minimum distance on a wrapped jittered grid
    rng = np.random.default_rng(401)
    cells = 36
    pts_x = (np.arange(cells)[None, :] + rng.uniform(0.15, 0.85, (cells, cells))) / cells
    pts_y = (np.arange(cells)[:, None] + rng.uniform(0.15, 0.85, (cells, cells))) / cells

    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S
    cy = np.floor(yy * cells).astype(np.int32)
    cx = np.floor(xx * cells).astype(np.int32)

    d1 = np.full((S, S), 10.0, dtype=np.float32)
    d2 = np.full((S, S), 10.0, dtype=np.float32)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            ny = (cy + oy) % cells
            nx = (cx + ox) % cells
            px = pts_x[ny, nx] + (np.floor((cx + ox) / cells))
            py = pts_y[ny, nx] + (np.floor((cy + oy) / cells))
            # Wrap delta cleanly in [-0.5, 0.5]
            dx = ((px - xx + 0.5) % 1.0) - 0.5
            dy = ((py - yy + 0.5) % 1.0) - 0.5
            dist = np.sqrt(dx * dx + dy * dy) * cells
            closer = dist < d1
            d2 = np.where(closer, d1, np.minimum(d2, dist))
            d1 = np.where(closer, dist, d1)

    # Smooth domed leather pebble ridge (`d2 - d1` is 0 at crease, >0 at pebble center)
    pebble = np.clip((d2 - d1) * 1.45, 0.0, 1.0) ** 0.65
    creases = fbm_tile(S, [(6, 0.55), (16, 0.45)], seed=402)
    h = 0.50 + pebble * 0.24 + (creases - 0.5) * 0.10

    # Tailored vertical panel stitch seam every 256px
    ao = np.clip(0.84 + pebble * 0.16, 0.72, 1.0)
    for sx in (0, S // 2):
        for off, dep in ((-2, 0.10), (-1, 0.24), (0, 0.36), (1, 0.24), (2, 0.10)):
            ix = (sx + off) % S
            h[:, ix] -= dep * 0.55
            ao[:, ix] = np.minimum(ao[:, ix], 1.0 - dep * 0.65)
        # Tiny stitch dashes alongside the groove
        for sy in range(4, S, 16):
            ix_l = (sx - 6) % S
            ix_r = (sx + 6) % S
            h[sy:sy + 7, ix_l - 1:ix_l + 2] += 0.10
            h[sy:sy + 7, ix_r - 1:ix_r + 2] += 0.10

    # Deep rich charcoal-black leather albedo (never pure dead 0,0,0 so specular pebble reads in AgX & Vulkan!)
    base_v = np.clip(0.085 + pebble * 0.030 + (creases - 0.5) * 0.022, 0.055, 0.145) * ao
    alb = np.stack([base_v * 0.96, base_v * 0.98, base_v * 1.06], axis=-1) * 255.0
    # Satin sheen on pebble tops (R=0.33), deeper matte in leather valleys (R=0.58)
    rough = np.clip(0.56 - pebble * 0.22 + (creases - 0.5) * 0.08, 0.28, 0.66)
    met = np.full((S, S), 0.03, dtype=np.float32)

    orm = np.stack([np.clip(ao * 255, 0, 255), np.clip(rough * 255, 0, 255), np.clip(met * 255, 0, 255)], axis=-1)
    nrm = height_to_normal(h, strength=3.4)

    save_rgb(alb, "pbr_captain_leather_albedo.png")
    save_rgb(orm, "pbr_captain_leather_orm.png")
    save_rgb(nrm, "pbr_captain_leather_normal.png")


def build_machined_chrome():
    """5. CNC brushed aluminum & machined chrome (fine linear machining streaks for levers, rollers, louvers, bezels)."""
    S = 512
    rng = np.random.default_rng(501)
    # Fine horizontal CNC lathe lines
    lines = rng.normal(0.5, 0.22, (S, 8)).astype(np.float32)
    l_im = Image.fromarray(np.clip(lines * 255.0, 0, 255).astype(np.uint8), "L")
    brushed = np.asarray(l_im.resize((S, S), Image.Resampling.BILINEAR), dtype=np.float32) / 255.0
    broad = fbm_tile(S, [(4, 0.6), (12, 0.4)], seed=502)

    h = 0.50 + (brushed - 0.5) * 0.10 + (broad - 0.5) * 0.02
    ao = np.full((S, S), 0.98, dtype=np.float32) - (1.0 - brushed) * 0.04
    alb_val = np.clip(0.95 + (brushed - 0.5) * 0.07, 0.84, 1.0)
    alb = np.stack([alb_val, alb_val, alb_val], axis=-1) * 255.0
    rough = np.clip(0.18 + (brushed - 0.5) * 0.11 + (broad - 0.5) * 0.04, 0.10, 0.30)
    met = np.full((S, S), 0.92, dtype=np.float32)

    orm = np.stack([np.clip(ao * 255, 0, 255), np.clip(rough * 255, 0, 255), np.clip(met * 255, 0, 255)], axis=-1)
    nrm = height_to_normal(h, strength=1.8)

    save_rgb(alb, "pbr_machined_chrome_albedo.png")
    save_rgb(orm, "pbr_machined_chrome_orm.png")
    save_rgb(nrm, "pbr_machined_chrome_normal.png")


def main():
    print("Generating Shared Museum-Grade Tileable PBR Normal+ORM Maps...")
    build_wall_brushed_steel()
    build_gunmetal_console()
    build_floor_deck()
    build_captain_leather()
    build_machined_chrome()
    print(f"SHARED_PBR_MAPS_READY -> {OUT_DIR}")


if __name__ == "__main__":
    main()
