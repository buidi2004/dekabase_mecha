#!/usr/bin/env python3
"""Generate photorealistic 2K PBR texture maps for Megalo City (Tokusou Sentai Dekaranger)
plus the 2K in-world S.P.D. Megalo City Tactical Blueprint Map.

Outputs into assets/textures/city/:
  - Asphalt road (albedo, normal, orm) + Japanese white crosswalk markings
  - Weathered pale concrete DekaBase HQ compound plaza (albedo, normal, orm)
  - Landscaped park grass & brick planter wall (albedo, normal)
  - 6 authentic 2004 Tokyo/Odaiba architectural facade PBR sets (albedo, glass/rough mask, emission night-lit):
      1. white_concrete  (chalky Tokyo concrete + dark punched windows)
      2. beige_balcony   (warm tan concrete + horizontal Japanese balconies)
      3. teal_glass      (reflective steel-teal curtain wall + silver mullions)
      4. ribbed_curved   (iconic pale-grey curved horizontal-ribbon tower from tv_tokuonna_dekabase.jpg)
      5. olive_resid     (weathered olive-sage Japanese mid-rise apartments from crwl_058.jpg)
      6. dark_slate      (dark corporate charcoal-blue glass/stone skyscraper)
  - spd_megalo_city_map_2k.png (Command-room wireframe Megalo City tactical map matching lfel_042.jpg)
"""

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "city")
FONT_BOLD = os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-SemiBold.ttf")
FONT_REG = os.path.join(ROOT, "assets", "fonts", "BeVietnamPro-Medium.ttf")
os.makedirs(OUT_DIR, exist_ok=True)


def fbm_tileable(h, w, octaves=(4, 8, 16, 32, 64), seed=42):
    """Fast tileable periodic fBm noise in [0, 1]."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    amp_sum = 0.0
    amp = 1.0
    for freq in octaves:
        gh = max(2, min(h, freq))
        gw = max(2, min(w, freq))
        grid = rng.random((gh, gw), dtype=np.float32)
        im = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
        up = np.asarray(im.resize((w, h), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
        acc += up * amp
        amp_sum += amp
        amp *= 0.52
    acc /= max(1e-6, amp_sum)
    return np.clip(acc, 0.0, 1.0)


def height_to_normal(height_map, strength=2.2):
    """Convert scalar height [0,1] into tangent-space RGB normal map."""
    h = height_map.astype(np.float32)
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(h)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([
        (nx * inv * 0.5 + 0.5),
        (ny * inv * 0.5 + 0.5),
        (nz * inv * 0.5 + 0.5),
    ], axis=-1)
    return Image.fromarray(np.clip(rgb * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def save_rgb(arr_f01, name):
    im = Image.fromarray(np.clip(arr_f01 * 255.0, 0, 255).astype(np.uint8), mode="RGB")
    im.save(os.path.join(OUT_DIR, name), optimize=True)


def gen_asphalt():
    S = 512
    n_macro = fbm_tileable(S, S, (4, 8, 16), seed=101)
    n_micro = fbm_tileable(S, S, (32, 64, 128, 256), seed=102)
    rng = np.random.default_rng(103)
    speck = rng.normal(0.0, 0.026, (S, S)).astype(np.float32)

    # Authentic 2004 Toei sun-bleached dusty Japanese asphalt (#686b68..#787a75 sRGB matching crwl_033 & crwl_058!)
    base = 0.425 + (n_macro - 0.5) * 0.065 + (n_micro - 0.5) * 0.052 + speck
    x = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    tire = (
        np.exp(-((x - 0.22) / 0.075) ** 2)
        + np.exp(-((x - 0.38) / 0.075) ** 2)
        + np.exp(-((x - 0.62) / 0.075) ** 2)
        + np.exp(-((x - 0.78) / 0.075) ** 2)
    )
    base = base - tire * 0.042

    crack_n = np.abs(fbm_tileable(S, S, (6, 12, 24), seed=109) - 0.5)
    crack = np.clip((0.011 - crack_n) / 0.011, 0.0, 1.0) * 0.42
    base = base * (1.0 - crack * 0.30)

    albedo = np.stack([base * 1.00, base * 1.005, base * 0.985], axis=-1)
    save_rgb(albedo, "asphalt_albedo.png")

    hmap = np.clip(n_micro * 0.70 + speck * 1.3 - crack * 0.30, 0.0, 1.0)
    height_to_normal(hmap, strength=2.6).save(os.path.join(OUT_DIR, "asphalt_normal.png"), optimize=True)

    ao = np.clip(0.88 + n_micro * 0.12 - crack * 0.25, 0.50, 1.0)
    rough = np.clip(0.84 - tire * 0.18 + (n_macro - 0.5) * 0.08 - crack * 0.22, 0.42, 0.95)
    met = np.zeros_like(ao)
    save_rgb(np.stack([ao, rough, met], axis=-1), "asphalt_orm.png")


def gen_plaza_concrete():
    """Pale weathered Japanese architectural concrete slabs with RAZOR-FINE expansion joints (tv_tokuonna_dekabase.jpg)."""
    S = 512
    n_macro = fbm_tileable(S, S, (4, 8, 16), seed=201)
    n_fine = fbm_tileable(S, S, (32, 64, 128), seed=202)

    tiles = 4
    y_idx, x_idx = np.mgrid[0:S, 0:S]
    tx = (x_idx * tiles) // S
    ty = (y_idx * tiles) // S
    fx = (x_idx * tiles) % S / float(S)
    fy = (y_idx * tiles) % S / float(S)

    rng = np.random.default_rng(204)
    tile_tone = rng.uniform(-0.022, 0.022, (tiles, tiles)).astype(np.float32)
    tone_map = tile_tone[ty, tx]

    # Razor-fine subtle concrete expansion joint (low contrast so zero bathroom-tile grid!)
    seam_w = 0.0065
    seam = ((fx < seam_w) | (fx > 1.0 - seam_w) | (fy < seam_w) | (fy > 1.0 - seam_w)).astype(np.float32)
    seam_im = Image.fromarray((seam * 255).astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(0.5))
    seam_s = np.asarray(seam_im, dtype=np.float32) / 255.0

    # Neutral weathered pale Tokyo architectural concrete (#aeb2ad sRGB, rich macro weathering)
    base = 0.645 + tone_map + (n_macro - 0.5) * 0.095 + (n_fine - 0.5) * 0.045 - seam_s * 0.065
    albedo = np.stack([base * 1.00, base * 1.004, base * 0.99], axis=-1)
    save_rgb(albedo, "plaza_concrete_albedo.png")

    hmap = np.clip(0.62 + n_fine * 0.28 - seam_s * 0.18, 0.0, 1.0)
    height_to_normal(hmap, strength=1.4).save(os.path.join(OUT_DIR, "plaza_concrete_normal.png"), optimize=True)

    ao = np.clip(1.0 - seam_s * 0.14 - (1.0 - n_macro) * 0.12, 0.62, 1.0)
    rough = np.clip(0.82 + (n_macro - 0.5) * 0.10 + seam_s * 0.06, 0.65, 0.96)
    met = np.full_like(ao, 0.02)
    save_rgb(np.stack([ao, rough, met], axis=-1), "plaza_concrete_orm.png")


def gen_park_grass_and_brick():
    S = 512
    n1 = fbm_tileable(S, S, (6, 12, 24, 64), seed=301)
    n2 = fbm_tileable(S, S, (32, 96, 192), seed=302)
    # Rich multi-tone natural Japanese hillside grass + soil/moss patches (gives sculpted hills real organic breakup!)
    n_moss = fbm_tileable(S, S, (3, 7, 15), seed=309)
    moss = np.clip((n_moss - 0.56) * 2.8, 0.0, 0.65)
    r = (0.09 + n1 * 0.08 + (n2 - 0.5) * 0.05) * (1.0 - moss * 0.22) + moss * 0.14
    g = (0.20 + n1 * 0.13 + (n2 - 0.5) * 0.07) * (1.0 - moss * 0.30) + moss * 0.16
    b = (0.065 + n1 * 0.05 + (n2 - 0.5) * 0.03) * (1.0 - moss * 0.20) + moss * 0.08
    save_rgb(np.stack([r, g, b], axis=-1), "park_grass_albedo.png")
    height_to_normal(n2 * 0.72 + n1 * 0.28, strength=3.2).save(os.path.join(OUT_DIR, "park_grass_normal.png"), optimize=True)

    # Authentic Japanese Concrete Interlocking Slope Retaining Wall Blocks (間知ブロック — crwl_034 & Tokyo embankments!)
    y_s, x_s = np.mgrid[0:S, 0:S]
    s_rows, s_cols = 12, 10
    sr = (y_s * s_rows) // S
    sshift = (sr % 2) * (S // (s_cols * 2))
    sc = (((x_s + sshift) % S) * s_cols) // S
    sfy = ((y_s * s_rows) % S) / float(S)
    sfx = (((x_s + sshift) % S) * s_cols % S) / float(S)
    joint = ((sfy < 0.07) | (sfx < 0.055)).astype(np.float32)
    rng_s = np.random.default_rng(312)
    stone_var = rng_s.uniform(-0.055, 0.055, (s_rows, s_cols)).astype(np.float32)[sr, sc]
    ns = fbm_tileable(S, S, (8, 24, 64), seed=313)
    # Subtle mossy rainwater streak near bottom of retaining blocks
    moss_s = np.clip((ns - 0.62) * 2.5, 0.0, 0.45)
    sb_v = np.where(joint > 0.5, 0.28, 0.52 + stone_var + (ns - 0.5) * 0.11)
    save_rgb(np.stack([
        sb_v * (1.0 - moss_s * 0.30),
        sb_v * (1.0 - moss_s * 0.12) + moss_s * 0.06,
        sb_v * (1.0 - moss_s * 0.35),
    ], axis=-1), "stone_retaining_albedo.png")
    height_to_normal(1.0 - joint * 0.85 + ns * 0.25, strength=3.6).save(os.path.join(OUT_DIR, "stone_retaining_normal.png"), optimize=True)

    # Rugged Coastal Basalt Rock / Weathered Tetrapod Concrete Texture
    nr1 = fbm_tileable(S, S, (4, 12, 32, 96), seed=318)
    nr2 = fbm_tileable(S, S, (16, 48, 128), seed=319)
    crk = np.abs(nr1 - 0.5)
    rk_base = 0.28 + (nr1 - 0.5) * 0.14 + (nr2 - 0.5) * 0.10 - np.clip((0.03 - crk) / 0.03, 0.0, 1.0) * 0.12
    save_rgb(np.stack([rk_base * 0.98, rk_base * 1.00, rk_base * 1.02], axis=-1), "cliff_rock_albedo.png")
    height_to_normal(nr1 * 0.55 + nr2 * 0.45, strength=4.2).save(os.path.join(OUT_DIR, "cliff_rock_normal.png"), optimize=True)

    # Dark reddish-brown Japanese planter brick (crwl_033.jpg brick planters)
    y_i, x_i = np.mgrid[0:S, 0:S]
    rows = 16
    cols = 8
    row = (y_i * rows) // S
    shift = (row % 2) * (S // (cols * 2))
    col = (((x_i + shift) % S) * cols) // S
    fy = ((y_i * rows) % S) / float(S)
    fx = (((x_i + shift) % S) * cols % S) / float(S)
    mortar = ((fy < 0.09) | (fx < 0.055)).astype(np.float32)
    rng = np.random.default_rng(305)
    btone = rng.uniform(-0.05, 0.05, (rows, cols)).astype(np.float32)[row, col]
    nb = fbm_tileable(S, S, (16, 48, 128), seed=306)
    br = np.where(mortar > 0.5, 0.58, 0.42 + btone + (nb - 0.5) * 0.08)
    bg = np.where(mortar > 0.5, 0.57, 0.23 + btone * 0.6 + (nb - 0.5) * 0.05)
    bb = np.where(mortar > 0.5, 0.54, 0.18 + btone * 0.5 + (nb - 0.5) * 0.04)
    save_rgb(np.stack([br, bg, bb], axis=-1), "brick_planter_albedo.png")
    height_to_normal(1.0 - mortar * 0.7 + nb * 0.2, strength=3.0).save(os.path.join(OUT_DIR, "brick_planter_normal.png"), optimize=True)


def gen_botanical_foliage_and_harbor_steel():
    """Generate crisp 512x512 alpha-cutout botanical leaf-cluster cards (kills low-poly blob trees!)
    plus weathered corrugated industrial harbor warehouse steel texture."""
    # 1. Broadleaf Japanese park tree leaf-cluster RGBA card (512x512)
    S = 512
    for fname, is_pine, seed in [
        ("tree_foliage_broad.png", False, 601),
        ("tree_foliage_pine.png",  True,  602),
    ]:
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        dr = ImageDraw.Draw(im)
        rng = np.random.default_rng(seed)
        # Subtle dark twigs in center
        for _ in range(10):
            ang = rng.uniform(0, math.tau)
            rlen = rng.uniform(70, 175)
            dr.line([S // 2, S // 2, int(S // 2 + math.cos(ang) * rlen), int(S // 2 + math.sin(ang) * rlen)],
                    fill=(42, 34, 24, 255), width=4)
        # 420 overlapping natural Japanese leaves / pine needle clusters inside organic silhouette!
        n_leaves = 460 if not is_pine else 520
        for _ in range(n_leaves):
            rad = rng.beta(1.2, 1.6) * (S * 0.44)
            ang = rng.uniform(0, math.tau)
            cx = S * 0.5 + math.cos(ang) * rad
            cy = S * 0.5 + math.sin(ang) * rad
            # Depth shading: inner center leaves darker, outer sun-kissed leaves slightly brighter olive-green!
            bright = 0.55 + 0.55 * (rad / (S * 0.44)) + rng.uniform(-0.12, 0.14)
            if not is_pine:
                col = (
                    int(np.clip(48 * bright, 16, 108)),
                    int(np.clip(92 * bright, 34, 152)),
                    int(np.clip(38 * bright, 14, 84)),
                    255,
                )
                rx = rng.uniform(11, 22)
                ry = rng.uniform(7, 15)
                dr.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col)
            else:
                col = (
                    int(np.clip(34 * bright, 14, 84)),
                    int(np.clip(74 * bright, 28, 130)),
                    int(np.clip(42 * bright, 16, 90)),
                    255,
                )
                l_ang = ang + rng.uniform(-0.5, 0.5)
                l_len = rng.uniform(14, 26)
                dr.line([cx - math.cos(l_ang) * l_len, cy - math.sin(l_ang) * l_len,
                         cx + math.cos(l_ang) * l_len, cy + math.sin(l_ang) * l_len], fill=col, width=5)
        im.save(os.path.join(OUT_DIR, fname), optimize=True)

    # 2. Weathered Corrugated Industrial Harbor Warehouse Steel (512x512)
    n_rust = fbm_tileable(S, S, (4, 12, 32, 64), seed=610)
    x = np.linspace(0.0, 1.0, S, dtype=np.float32)[None, :]
    ribs = 0.5 + 0.5 * np.sin(x * math.tau * 36.0)
    # Subtle horizontal bolted panel seams
    y = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    hseam = (np.abs((y * 4.0) % 1.0 - 0.5) > 0.485).astype(np.float32)
    base = 0.36 + (ribs - 0.5) * 0.08 + (n_rust - 0.5) * 0.09 - hseam * 0.14
    rust_m = np.clip((n_rust - 0.64) * 3.5, 0.0, 0.55)
    sr = base * (1.0 - rust_m) + 0.42 * rust_m
    sg = base * 1.02 * (1.0 - rust_m) + 0.24 * rust_m
    sb = base * 1.06 * (1.0 - rust_m) + 0.16 * rust_m
    save_rgb(np.stack([sr, sg, sb], axis=-1), "harbor_steel_albedo.png")
    height_to_normal(ribs * 0.75 + n_rust * 0.25 - hseam * 0.3, strength=3.0).save(
        os.path.join(OUT_DIR, "harbor_steel_normal.png"), optimize=True
    )


def build_facade_set(name, cfg):
    """Build 1024x1024 architectural facade texture set:
      - facade_<name>_albedo.png (concrete/glass/mullions/balconies/weathering)
      - facade_<name>_mask.png   (R=glass_mask, G=roughness, B=ambient_occlusion)
      - facade_<name>_emit.png   (RGB night-time lit office/apartment windows, sparse clusters like ep49/e_002.jpg)
    Grid represents 4 floors vertically x 6 window bays horizontally (tileable!).
    """
    S = 1024
    floors = cfg["floors"]
    bays = cfg["bays"]
    rng = np.random.default_rng(cfg["seed"])

    wall_col = np.array(cfg["wall_rgb"], dtype=np.float32)
    trim_col = np.array(cfg["trim_rgb"], dtype=np.float32)
    glass_dark = np.array(cfg["glass_dark"], dtype=np.float32)
    glass_sky = np.array(cfg["glass_sky"], dtype=np.float32)

    n_wall = fbm_tileable(S, S, (6, 16, 48, 128), seed=cfg["seed"] + 1)
    n_streak = fbm_tileable(S, S, (4, 16, 32), seed=cfg["seed"] + 2)
    # Stretch noise vertically for subtle Tokyo concrete rainwater weathering streaks
    streak_im = Image.fromarray((n_streak * 255).astype(np.uint8), mode="L").resize((S, S // 4), Image.Resampling.BILINEAR).resize((S, S), Image.Resampling.BILINEAR)
    streak = np.asarray(streak_im, dtype=np.float32) / 255.0

    alb = np.ones((S, S, 3), dtype=np.float32) * wall_col[None, None, :]
    alb *= (0.93 + 0.14 * n_wall[:, :, None]) * (0.95 + 0.08 * streak[:, :, None])
    glass_mask = np.zeros((S, S), dtype=np.float32)
    rough = np.full((S, S), cfg.get("wall_rough", 0.84), dtype=np.float32)
    ao = np.full((S, S), 0.96, dtype=np.float32)
    emit = np.zeros((S, S, 3), dtype=np.float32)

    fh = S // floors
    bw = S // bays
    wx0_f, wx1_f = cfg["win_x"]
    wy0_f, wy1_f = cfg["win_y"]
    has_balcony = cfg.get("balcony", False)
    is_ribbon = cfg.get("ribbon", False)
    is_curtain = cfg.get("curtain", False)

    # Pre-assign realistic office/apartment room lighting (clustered horizontally like real Japanese offices!)
    lit_prob = cfg.get("lit_prob", 0.28)
    for fl in range(floors):
        y0 = fl * fh
        y1 = (fl + 1) * fh if fl < floors - 1 else S
        # Horizontal slab seam / cornice line at each floor
        seam_h = max(3, int(fh * 0.055))
        alb[y0:y0 + seam_h, :] = trim_col * (0.90 + 0.15 * n_wall[y0:y0 + seam_h, :, None])
        ao[y0:y0 + seam_h + 4, :] *= 0.82

        if is_ribbon:
            # Continuous horizontal glass ribbon band (iconic curved ribbed tower behind DekaBase!)
            ry0 = y0 + int(fh * wy0_f)
            ry1 = y0 + int(fh * wy1_f)
            # Deep top shadow under concrete overhang
            alb[ry0:ry0 + 7, :] = glass_dark * 0.45
            ao[ry0:ry0 + 10, :] = 0.55
            # Recessed glass band + fine vertical mullions
            for x in range(S):
                bay_f = (x % bw) / float(bw)
                if bay_f < 0.07 or bay_f > 0.93:
                    alb[ry0:ry1, x] = trim_col * 0.72
                    rough[ry0:ry1, x] = 0.55
                else:
                    grad = np.linspace(0.0, 1.0, ry1 - ry0, dtype=np.float32)[:, None]
                    col_g = glass_dark * (1.0 - grad * 0.45) + glass_sky * (grad * 0.55)
                    alb[ry0:ry1, x] = col_g
                    glass_mask[ry0:ry1, x] = 1.0
                    rough[ry0:ry1, x] = 0.10
            # Ribbed spandrel flutes on concrete band
            for x in range(0, S, 16):
                alb[y0:ry0, x:x + 4] *= 0.86
                alb[ry1:y1, x:x + 4] *= 0.86
                ao[y0:ry0, x:x + 4] *= 0.84
                ao[ry1:y1, x:x + 4] *= 0.84

        # Per-bay window/curtain/balcony generation
        office_lit_run = rng.random() < lit_prob
        for b in range(bays):
            x0 = b * bw
            x1 = (b + 1) * bw if b < bays - 1 else S
            if rng.random() < 0.35:
                office_lit_run = rng.random() < lit_prob
            wx0 = x0 + int(bw * wx0_f)
            wx1 = x0 + int(bw * wx1_f)
            wy0 = y0 + int(fh * wy0_f)
            wy1 = y0 + int(fh * wy1_f)

            if not is_ribbon:
                # Subtle outer aluminum window frame
                fr = 4
                alb[max(y0, wy0 - fr):min(y1, wy1 + fr), max(x0, wx0 - fr):min(x1, wx1 + fr)] = trim_col * 0.68
                ao[max(y0, wy0 - fr):min(y1, wy1 + fr), max(x0, wx0 - fr):min(x1, wx1 + fr)] = 0.72

                # Glass pane with vertical sky reflection gradient + slight room interior color
                gh = max(1, wy1 - wy0)
                gw = max(1, wx1 - wx0)
                gy = np.linspace(0.0, 1.0, gh, dtype=np.float32)[:, None, None]
                gx = np.linspace(0.0, 1.0, gw, dtype=np.float32)[None, :, None]
                room_tint = rng.uniform(0.75, 1.18, 3).astype(np.float32)
                pane = glass_dark[None, None, :] * room_tint[None, None, :] * (0.72 + 0.35 * gy) + glass_sky[None, None, :] * (0.28 + 0.30 * (1.0 - gy) + 0.12 * gx)
                # Venetian blind hint on ~40% of offices (very Japanese!)
                if rng.random() < 0.42:
                    blind_h = int(gh * rng.uniform(0.22, 0.55))
                    pane[:blind_h, :, :] = pane[:blind_h, :, :] * 0.55 + np.array([0.55, 0.58, 0.62], dtype=np.float32) * 0.45
                # Center vertical mullion split on wider windows
                if gw > 44:
                    mid = gw // 2
                    pane[:, mid - 2:mid + 2, :] = trim_col * 0.55
                alb[wy0:wy1, wx0:wx1] = pane
                glass_mask[wy0:wy1, wx0:wx1] = 1.0
                rough[wy0:wy1, wx0:wx1] = 0.08 if is_curtain else 0.14
                # Top recess shadow cast onto window top
                alb[wy0:min(wy1, wy0 + 8), wx0:wx1] *= 0.52
                ao[wy0:min(wy1, wy0 + 10), wx0:wx1] *= 0.60

            if has_balcony:
                # Japanese concrete balcony slab & handrail across lower 42% of floor
                bal_y0 = y0 + int(fh * 0.56)
                bal_y1 = y0 + int(fh * 0.90)
                # Dark recessed shadow cavity behind balcony wall
                alb[wy0:bal_y0, x0 + 4:x1 - 4] *= 0.78
                ao[wy0:bal_y0, x0 + 4:x1 - 4] *= 0.76
                # Solid concrete balcony parapet slab
                alb[bal_y0:bal_y1, x0 + 3:x1 - 3] = wall_col * (1.04 + 0.06 * n_wall[bal_y0:bal_y1, x0 + 3:x1 - 3, None])
                glass_mask[bal_y0:bal_y1, x0 + 3:x1 - 3] = 0.0
                rough[bal_y0:bal_y1, x0 + 3:x1 - 3] = 0.85
                # Thin metal top handrail & bottom drip shadow
                alb[bal_y0 - 6:bal_y0 - 2, x0 + 3:x1 - 3] = trim_col * 0.48
                alb[bal_y1:min(y1, bal_y1 + 6), x0:x1] *= 0.62
                ao[bal_y1:min(y1, bal_y1 + 8), x0:x1] *= 0.62

            # Night-lit office/residential window emission (warm amber #f0b254 + cool fluorescent #cfe6ff)
            if office_lit_run:
                warm = rng.random() < cfg.get("warm_prob", 0.55)
                ecol = np.array([1.00, 0.74, 0.36], dtype=np.float32) if warm else np.array([0.74, 0.88, 1.00], dtype=np.float32)
                ecol *= rng.uniform(0.65, 1.15)
                ey0 = wy0 + 4
                ey1 = (y0 + int(fh * 0.54)) if has_balcony else (wy1 - 4)
                if ey1 > ey0 + 4:
                    ex0 = wx0 + 4 if not is_ribbon else x0 + 6
                    ex1 = wx1 - 4 if not is_ribbon else x1 - 6
                    # Subtle interior ceiling-downward light gradient
                    grad_e = np.linspace(1.15, 0.62, ey1 - ey0, dtype=np.float32)[:, None, None]
                    emit[ey0:ey1, ex0:ex1] = ecol[None, None, :] * grad_e

    if is_curtain:
        # Crisp bright metallic aluminum curtain-wall grid lines across entire facade
        for fl in range(floors):
            y0 = fl * fh
            alb[y0:y0 + 10, :] = trim_col * 0.92
            glass_mask[y0:y0 + 10, :] = 0.0
            rough[y0:y0 + 10, :] = 0.32
        for b in range(bays):
            x0 = b * bw
            alb[:, x0:x0 + 7] = trim_col * 0.90
            glass_mask[:, x0:x0 + 7] = 0.0
            rough[:, x0:x0 + 7] = 0.32

    save_rgb(alb, f"facade_{name}_albedo.png")
    save_rgb(np.stack([glass_mask, rough, ao], axis=-1), f"facade_{name}_mask.png")
    save_rgb(emit, f"facade_{name}_emit.png")


def gen_all_facades():
    presets = {
        # 1. Chalky Japanese concrete office/commercial tower with Showa deep-punched windows (crwl_043 & crwl_063!)
        "white_concrete": dict(
            seed=401, floors=4, bays=6,
            wall_rgb=(0.81, 0.82, 0.80), trim_rgb=(0.66, 0.68, 0.67),
            glass_dark=(0.08, 0.12, 0.16), glass_sky=(0.30, 0.42, 0.48),
            win_x=(0.22, 0.78), win_y=(0.24, 0.70), balcony=False, ribbon=False, curtain=False,
            wall_rough=0.86, lit_prob=0.58, warm_prob=0.74,
        ),
        # 2. Warm tan/beige Japanese balcony office/apartment block (crwl_048.jpg, lfel_014.jpg)
        "beige_balcony": dict(
            seed=402, floors=4, bays=5,
            wall_rgb=(0.71, 0.66, 0.58), trim_rgb=(0.56, 0.52, 0.46),
            glass_dark=(0.12, 0.14, 0.17), glass_sky=(0.34, 0.42, 0.48),
            win_x=(0.10, 0.90), win_y=(0.14, 0.60), balcony=True, ribbon=False, curtain=False,
            wall_rough=0.86, lit_prob=0.28, warm_prob=0.72,
        ),
        # 3. Reflective steel-teal glass curtain-wall Tokyo skyscraper (lfel_014.jpg, tv_tokuonna_dekabase.jpg)
        "teal_glass": dict(
            seed=403, floors=4, bays=6,
            wall_rgb=(0.17, 0.27, 0.36), trim_rgb=(0.54, 0.60, 0.65),
            glass_dark=(0.12, 0.22, 0.31), glass_sky=(0.44, 0.62, 0.72),
            win_x=(0.05, 0.95), win_y=(0.08, 0.92), balcony=False, ribbon=False, curtain=True,
            wall_rough=0.36, lit_prob=0.34, warm_prob=0.35,
        ),
        # 4. Iconic pale-grey ribbed horizontal-ribbon curved tower behind DekaBase's left shoulder!
        "ribbed_curved": dict(
            seed=404, floors=5, bays=8,
            wall_rgb=(0.74, 0.76, 0.75), trim_rgb=(0.56, 0.59, 0.60),
            glass_dark=(0.13, 0.19, 0.24), glass_sky=(0.42, 0.54, 0.62),
            win_x=(0.0, 1.0), win_y=(0.34, 0.74), balcony=False, ribbon=True, curtain=False,
            wall_rough=0.80, lit_prob=0.32, warm_prob=0.40,
        ),
        # 5. Weathered olive-sage Japanese mid-rise apartments (crwl_058.jpg)
        "olive_resid": dict(
            seed=405, floors=4, bays=5,
            wall_rgb=(0.54, 0.57, 0.52), trim_rgb=(0.43, 0.46, 0.42),
            glass_dark=(0.11, 0.13, 0.15), glass_sky=(0.30, 0.39, 0.44),
            win_x=(0.12, 0.88), win_y=(0.16, 0.62), balcony=True, ribbon=False, curtain=False,
            wall_rough=0.88, lit_prob=0.26, warm_prob=0.78,
        ),
        # 6. Sleek dark charcoal-slate corporate high-rise (tv_tokuonna_dekabase.jpg, ep49/e_002.jpg)
        "dark_slate": dict(
            seed=406, floors=4, bays=6,
            wall_rgb=(0.24, 0.28, 0.34), trim_rgb=(0.42, 0.47, 0.53),
            glass_dark=(0.09, 0.14, 0.20), glass_sky=(0.35, 0.48, 0.60),
            win_x=(0.08, 0.92), win_y=(0.12, 0.86), balcony=False, ribbon=False, curtain=True,
            wall_rough=0.48, lit_prob=0.36, warm_prob=0.42,
        ),
    }
    for name, cfg in presets.items():
        build_facade_set(name, cfg)


def gen_spd_tactical_map_2k():
    """Generate crisp 2048x1280 S.P.D. Megalo City Command-Room Tactical Map (lfel_042.jpg + crwl_10s.jpg style)
    used on the in-world S.P.D. Outdoor Briefing Board & reference blueprint."""
    W, H = 2048, 1280
    im = Image.new("RGB", (W, H), (7, 19, 38))
    dr = ImageDraw.Draw(im)

    try:
        f_title = ImageFont.truetype(FONT_BOLD, 42)
        f_sub = ImageFont.truetype(FONT_REG, 22)
        f_lbl = ImageFont.truetype(FONT_BOLD, 24)
        f_sm = ImageFont.truetype(FONT_REG, 19)
    except Exception:
        f_title = f_sub = f_lbl = f_sm = ImageFont.load_default()

    # Outer tactical frame
    dr.rectangle([18, 18, W - 18, H - 18], outline=(38, 198, 255), width=4)
    dr.rectangle([28, 28, W - 28, H - 28], outline=(24, 96, 150), width=2)

    # Header bar
    dr.rectangle([34, 34, W - 34, 118], fill=(10, 32, 64))
    dr.line([34, 118, W - 34, 118], fill=(44, 212, 255), width=3)
    dr.text((64, 48), "S.P.D. EARTH BRANCH  //  BẢN ĐỒ CHIẾN THUẬT MEGALO CITY", fill=(78, 232, 255), font=f_title)
    dr.text((W - 490, 62), "D.B.D.S. SECTOR GRID · 1:1800M", fill=(255, 214, 72), font=f_sub)

    # Map viewport region (matches exact MegaloCityLayout world X in [-760..+760], Z in [-720..+460])
    mx0, my0, mx1, my1 = 56, 146, 1510, 1226
    dr.rectangle([mx0, my0, mx1, my1], fill=(5, 16, 33), outline=(42, 188, 245), width=3)

    def w2m(wx, wz):
        u = (wx + 760.0) / 1520.0
        v = (wz + 720.0) / 1180.0
        return (int(mx0 + u * (mx1 - mx0)), int(my0 + v * (my1 - my0)))

    # Megalo Bay water polygon (South & East bay matching exact 3D coastline!)
    bay_poly = [
        w2m(255, -720), w2m(760, -720), w2m(760, 460), w2m(-760, 460),
        w2m(-760, 185), w2m(-220, 185), w2m(-140, 145), w2m(155, 145),
        w2m(245, 70), w2m(255, -260),
    ]
    dr.polygon(bay_poly, fill=(8, 42, 82), outline=(42, 182, 242))

    # Fine sector coordinate grid
    for gx in range(-600, 700, 150):
        p0, p1 = w2m(gx, -720), w2m(gx, 460)
        dr.line([p0, p1], fill=(16, 58, 96), width=1)
    for gz in range(-600, 450, 150):
        p0, p1 = w2m(-760, gz), w2m(760, gz)
        dr.line([p0, p1], fill=(16, 58, 96), width=1)

    # Green S.P.D. Compound Park Berms & Waterfront Park
    for bx0, bz0, bx1, bz1 in [(-115, -35, -52, 85), (52, -35, 118, 85), (-115, 62, 118, 138), (118, -32, 238, 125)]:
        p0, p1 = w2m(bx0, bz0), w2m(bx1, bz1)
        dr.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=(14, 62, 54), outline=(40, 178, 134), width=2)

    # Harbor container quay
    hp0, hp1 = w2m(215, -340), w2m(335, 30)
    dr.rectangle([hp0[0], hp0[1], hp1[0], hp1[1]], fill=(28, 38, 56), outline=(126, 176, 215), width=2)

    # Major Roads & Highways (glowing cyan wireframe roads matching lfel_042.jpg!)
    # Central Megalo Boulevard
    dr.line([w2m(0, -680), w2m(0, -40)], fill=(54, 216, 255), width=14)
    dr.line([w2m(0, -680), w2m(0, -40)], fill=(195, 245, 255), width=2)
    # Frontage Waterfront Arterial
    dr.line([w2m(-660, -52), w2m(245, -52)], fill=(54, 216, 255), width=10)
    # Cross Streets
    for cz in (-155, -265, -375, -485):
        dr.line([w2m(-640, cz), w2m(245, cz)], fill=(36, 148, 210), width=6)
    for cx in (-220, -390, 185):
        dr.line([w2m(cx, -640), w2m(cx, 125)], fill=(36, 148, 210), width=6)

    # Elevated Shuto-Megalo Expressway Viaduct (amber/gold curve)
    shuto_pts = [w2m(-185, 135), w2m(-185, -490), w2m(-120, -575), w2m(165, -575), w2m(255, -495)]
    dr.line(shuto_pts, fill=(255, 198, 64), width=8)

    # Megalo Bay Rainbow Suspension Bridge
    dr.line([w2m(245, 10), w2m(720, 260)], fill=(130, 232, 255), width=10)
    for bx, bz in [(385, 84), (565, 178)]:
        p = w2m(bx, bz)
        dr.rectangle([p[0] - 8, p[1] - 8, p[0] + 8, p[1] + 8], fill=(255, 255, 255), outline=(44, 210, 255), width=2)

    # DekaBase HQ Compound Plinth & Icon
    p0, p1 = w2m(-58, -36), w2m(58, 64)
    dr.rectangle([p0[0], p0[1], p1[0], p1[1]], fill=(22, 68, 122), outline=(88, 236, 255), width=3)
    hq_c = w2m(0, 26)
    dr.polygon([(hq_c[0], hq_c[1] - 20), (hq_c[0] + 18, hq_c[1] + 14), (hq_c[0] - 18, hq_c[1] + 14)], fill=(70, 236, 255), outline=(255, 255, 255))

    # Giant 75m Alienizer Mechanoid Threat Zone
    boss_c = w2m(0, -295)
    for r_ring in (46, 28):
        dr.ellipse([boss_c[0] - r_ring, boss_c[1] - r_ring, boss_c[0] + r_ring, boss_c[1] + r_ring], outline=(255, 68, 56), width=3)
    dr.ellipse([boss_c[0] - 10, boss_c[1] - 10, boss_c[0] + 10, boss_c[1] + 10], fill=(255, 68, 56))

    # District Callout Labels
    labels = [
        (0, 52, "KHU 01 · DEKABASE HQ", (100, 245, 255)),
        (0, -195, "KHU 02 · ĐẠI LỘ MEGALO", (255, 224, 96)),
        (-420, -240, "KHU 03 · TÀI CHÍNH TÂY", (175, 225, 255)),
        (-285, -565, "KHU 04 · CAO TỐC SHUTO", (255, 205, 80)),
        (295, -185, "KHU 05 · CẢNG CONTAINER", (165, 228, 255)),
        (485, 245, "KHU 06 · VỊNH MEGALO & CẦU TREO", (110, 224, 255)),
        (165, 50, "KHU 07 · CÔNG VIÊN VEN VỊNH", (105, 240, 178)),
        (10, -645, "KHU 08 · THÁP MEGALO & BẮC ĐÔ THỊ", (190, 230, 255)),
    ]
    for wx, wz, txt, col in labels:
        p = w2m(wx, wz)
        tw = len(txt) * 12
        dr.rectangle([p[0] - tw // 2 - 8, p[1] - 14, p[0] + tw // 2 + 8, p[1] + 16], fill=(5, 18, 36))
        dr.text((p[0] - tw // 2, p[1] - 12), txt, fill=col, font=f_sm)

    # Right Sidebar (lfel_042.jpg + crwl_10s.jpg D.B.D.S. telemetry aesthetic)
    sx0, sy0, sx1, sy1 = 1538, 146, W - 56, 1226
    dr.rectangle([sx0, sy0, sx1, sy1], fill=(8, 24, 48), outline=(42, 188, 245), width=3)

    # D.B.D.S. Hex Badge
    cx, cy = (sx0 + sx1) // 2, 265
    hex_pts = [(cx + int(76 * math.cos(math.radians(a))), cy + int(76 * math.sin(math.radians(a)))) for a in range(30, 390, 60)]
    dr.polygon(hex_pts, fill=(14, 52, 98), outline=(66, 225, 255))
    dr.text((cx - 46, cy - 22), "S.P.D.", fill=(255, 220, 74), font=f_title)
    dr.text((cx - 58, cy + 28), "D.B.D.S. HQ", fill=(150, 236, 255), font=f_sm)

    # Wireframe Earth Globe (from lfel_042.jpg mid-left screen!)
    gy = 475
    dr.ellipse([cx - 88, gy - 88, cx + 88, gy + 88], outline=(46, 212, 255), width=3)
    for rx in (28, 58):
        dr.ellipse([cx - rx, gy - 88, cx + rx, gy + 88], outline=(28, 138, 195), width=2)
    for dy in (-52, -24, 0, 24, 52):
        hw = int(math.sqrt(max(1, 88 * 88 - dy * dy)))
        dr.line([cx - hw, gy + dy, cx + hw, gy + dy], fill=(28, 138, 195), width=2)
    dr.text((sx0 + 42, gy + 104), "EARTH BRANCH · TOKYO BAY", fill=(160, 232, 255), font=f_sm)

    # Sector Legend
    ly = 640
    dr.line([sx0 + 24, ly - 16, sx1 - 24, ly - 16], fill=(34, 140, 200), width=2)
    dr.text((sx0 + 28, ly), "CHÚ GIẢI TÁC CHIẾN", fill=(255, 214, 72), font=f_lbl)
    items = [
        ((70, 236, 255), "Căn cứ DekaBase HQ (68m)"),
        ((255, 68, 56), "Mục tiêu Quái vật 75m"),
        ((54, 216, 255), "Đại lộ Chiến đấu Robot"),
        ((255, 198, 64), "Cao tốc Trên cao Shuto"),
        ((40, 178, 134), "Công viên & Đồi cây S.P.D."),
        ((130, 232, 255), "Vịnh Megalo & Cầu Rainbow"),
    ]
    for i, (col, text) in enumerate(items):
        yy = ly + 52 + i * 48
        dr.rectangle([sx0 + 30, yy + 4, sx0 + 54, yy + 24], fill=col)
        dr.text((sx0 + 70, yy + 2), text, fill=(224, 242, 255), font=f_sm)

    # Twin yellow alert triangles (lfel_042.jpg signature UI detail)
    for ty in (1040, 1110):
        dr.polygon([(sx1 - 64, ty), (sx1 - 28, ty + 22), (sx1 - 64, ty + 44)], fill=(255, 212, 54))
    dr.text((sx0 + 30, 1052), "PHÍM [M]: MỞ BẢN ĐỒ SỐNG", fill=(110, 240, 255), font=f_sm)
    dr.text((sx0 + 30, 1094), "PHÍM [N]: NGÀY / ĐÊM PHIM", fill=(255, 222, 92), font=f_sm)
    dr.text((sx0 + 30, 1136), "TRẠNG THÁI: TUẦN TRA S.P.D.", fill=(86, 246, 168), font=f_sm)

    im.save(os.path.join(OUT_DIR, "spd_megalo_city_map_2k.png"), optimize=True)


def main():
    print("Generating Megalo City 2K PBR textures...")
    gen_asphalt()
    gen_plaza_concrete()
    gen_park_grass_and_brick()
    gen_botanical_foliage_and_harbor_steel()
    gen_all_facades()
    gen_spd_tactical_map_2k()
    files = sorted(os.listdir(OUT_DIR))
    print(f"DONE: Generated {len(files)} textures in {OUT_DIR}")
    for f in files:
        sz = os.path.getsize(os.path.join(OUT_DIR, f)) // 1024
        print(f"  - {f} ({sz} KB)")


if __name__ == "__main__":
    main()
