#!/usr/bin/env python3
"""Stage 2 — Convert Delta Squad Megazord (Dekaranger Robo) Legacy Wars _D/_N/_S textures
into glTF-native ORM PBR + Selective Siren/Visor Emissive Maps for Blender & Godot 4.8 AgX.
"""
from pathlib import Path
import numpy as np
from PIL import Image

SRC = Path("/home/buidi/Documents/dekabase_mecha/work/src_dekaranger_robo")
OUT = Path("/home/buidi/Documents/dekabase_mecha/work/tex_dekaranger_robo")


def build_pbr_set(prefix: str, out_prefix: str, is_weapon: bool = False) -> None:
    d_img = Image.open(SRC / f"{prefix}_D.png").convert("RGB")
    w, h = d_img.size
    n_img = Image.open(SRC / f"{prefix}_N.png").convert("RGB").resize((w, h), Image.BILINEAR)
    s_img = Image.open(SRC / f"{prefix}_S.png").convert("RGBA").resize((w, h), Image.BILINEAR)

    d = np.array(d_img, dtype=np.float32) / 255.0
    n = np.array(n_img, dtype=np.float32) / 255.0
    s = np.array(s_img, dtype=np.float32) / 255.0

    sr = s[..., 0]  # Specular / metallic response in Legacy Wars Unity shader
    sg = s[..., 1]  # Glow / special mask
    sb = s[..., 2]  # Glossiness / smoothness

    lum = 0.2126 * d[..., 0] + 0.7152 * d[..., 1] + 0.0722 * d[..., 2]
    mx = d.max(axis=-1)
    mn = d.min(axis=-1)
    sat = (mx - mn) / np.maximum(1e-4, mx)

    # 1. Ambient Occlusion (R): derive crisp micro-crevice darkening from normal steepness + dark panel seams
    nx = n[..., 0] * 2.0 - 1.0
    ny = n[..., 1] * 2.0 - 1.0
    steep = np.clip(np.sqrt(nx * nx + ny * ny), 0.0, 1.0)
    ao = np.clip(1.0 - steep * 0.22 - np.clip((0.18 - lum) * 0.9, 0.0, 0.18), 0.68, 1.0)

    # 2. Roughness (G): map Legacy Wars gloss (sb) cleanly to realistic Tokusatsu painted armor & chrome steel
    if is_weapon:
        rough = np.clip(0.82 - sb * 0.62, 0.16, 0.62)
    else:
        rough = np.clip(0.80 - sb * 0.56, 0.15, 0.66)

    # 3. Metallic (B): high metallic on steel/chrome blades & mechanical joints, semi-metallic on car armor, dielectric on sirens
    if is_weapon:
        is_steel = np.clip((0.35 - sat) / 0.25, 0.0, 1.0)
        metallic = np.clip(0.28 + sr * 0.45 + is_steel * 0.28, 0.20, 0.90)
    else:
        is_siren_glass = (d[..., 0] > 0.65) & (d[..., 1] < 0.24) & (d[..., 2] < 0.24) & (sr > 0.78) & (sb > 0.80)
        is_neutral_metal = np.clip((0.26 - sat) / 0.22, 0.0, 1.0) * np.clip((lum - 0.08) / 0.25, 0.0, 1.0)
        metallic = np.clip(0.14 + sr * 0.30 + is_neutral_metal * 0.36, 0.10, 0.78)
        metallic = np.where(is_siren_glass, 0.08, metallic)
        rough = np.where(is_siren_glass, 0.14, rough)

    # 4. Selective Emissive Mask (ONLY sirens, visor/eyes, weapon energy indicators — NEVER red PatStriker paint!)
    em = np.zeros_like(d)
    if is_weapon:
        red_ind = (sg > 0.15) | ((d[..., 0] > 0.65) & (d[..., 1] < 0.25) & (sb > 0.85))
        yel_ind = (d[..., 0] > 0.72) & (d[..., 1] > 0.60) & (d[..., 2] < 0.28) & (sb > 0.78)
        em[red_ind] = np.array([1.0, 0.18, 0.10], dtype=np.float32) * 0.95
        em[yel_ind] = np.array([1.0, 0.84, 0.28], dtype=np.float32) * 0.85
    else:
        # Strict UV-whitelisted emissive mask: ONLY genuine cyan head visor, yellow eye optics, and PatSignaler #5 shoulder siren!
        # Guarantees 0% unintended glow on glossy red PatStriker #1 chest hood, red helmet shell, or red rear armor!
        yy, xx = np.mgrid[0:h, 0:w]
        u = xx.astype(np.float32) / float(w)
        v = yy.astype(np.float32) / float(h)

        # 1. Head Cyan-Blue Visor (u: 0.000..0.115, v: 0.115..0.155)
        uv_visor = (u >= 0.000) & (u <= 0.115) & (v >= 0.115) & (v <= 0.155)
        cyan_visor = uv_visor & (d[..., 2] > 0.42) & (d[..., 1] > 0.35) & (d[..., 0] < 0.42)

        # 2. Head Golden-Yellow Optic Strip (u: 0.112..0.165, v: 0.105..0.145)
        uv_eyes = (u >= 0.112) & (u <= 0.165) & (v >= 0.105) & (v <= 0.145)
        eye_gold = uv_eyes & (d[..., 0] > 0.65) & (d[..., 1] > 0.55) & (d[..., 2] < 0.35)

        # 3. Left Shoulder PatSignaler #5 Red Police Siren Lightbar (u: 0.180..0.240, v: 0.675..0.720)
        uv_siren_l = (u >= 0.180) & (u <= 0.240) & (v >= 0.675) & (v <= 0.720)
        red_siren = uv_siren_l & (d[..., 0] > 0.62) & (d[..., 1] < 0.26) & (d[..., 2] < 0.26)

        em[cyan_visor] = np.array([0.16, 0.86, 1.0], dtype=np.float32) * 1.00
        em[eye_gold]   = np.array([1.0, 0.88, 0.28], dtype=np.float32) * 0.90
        em[red_siren]  = np.array([1.0, 0.16, 0.10], dtype=np.float32) * 1.00

    # 5. Subtle AgX Albedo discipline (prevent crushed blacks while preserving vivid Sentai primary colors)
    alb = np.clip(d * 1.04 + 0.012 * (1.0 - lum[..., None]), 0.0, 0.94)

    orm = np.stack([ao, rough, metallic], axis=-1)
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((alb * 255.0).round().astype(np.uint8), "RGB").save(OUT / f"{out_prefix}_albedo.png", optimize=True)
    n_img.save(OUT / f"{out_prefix}_normal.png", optimize=True)
    Image.fromarray((orm * 255.0).round().astype(np.uint8), "RGB").save(OUT / f"{out_prefix}_orm.png", optimize=True)

    em_sz = (w // 2, h // 2)
    Image.fromarray((np.clip(em, 0.0, 1.0) * 255.0).round().astype(np.uint8), "RGB").resize(em_sz, Image.BILINEAR).save(
        OUT / f"{out_prefix}_emissive.png", optimize=True
    )

    em_pct = 100.0 * float((em.max(axis=-1) > 0.05).mean())
    print(f"PBR_OK [{out_prefix}]: {w}x{h} | rough_mean={rough.mean():.2f} met_mean={metallic.mean():.2f} ao_mean={ao.mean():.2f} em_cov={em_pct:.2f}%")


if __name__ == "__main__":
    build_pbr_set("Mgzd_S13_T1_deltasquadmegazord", "body", is_weapon=False)
    build_pbr_set("Mgzd_S13_T1_deltasquadmegazord_sword", "weapon", is_weapon=True)
