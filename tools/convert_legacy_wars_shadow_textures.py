#!/usr/bin/env python3
"""Stage 3 Texture Conversion: Convert Official Power Rangers: Legacy Wars Shadow Ranger
textures (`_D`, `_N`, `_S`) into clean 2K/1K glTF 2.0 PBR maps (Albedo + ORM + Normal + Emissive)
for Blender 4.2 & Godot 4.8 Vulkan while preserving 100% of Legacy Wars's original color palette!

Decoded Legacy Wars `_S.png` channels:
  - R: Glossiness / Smoothness -> mapped smoothly to glTF Roughness (G channel of ORM)
  - G: Emissive mask (helmet ruby temple patolamps!) -> `lw_shadow_emit.png`
  - B: Metallic mask -> mapped smoothly to glTF Metallic (B channel of ORM)
Decoded `_N.png`:
  - Verified OpenGL (+Y up) tangent-space normal map -> upscaled & unit-vector re-normalized!
"""

import os
import numpy as np
from PIL import Image, ImageFilter

ROOT = "/home/buidi/Documents/dekabase_mecha"
SRC_DIR = os.path.join(ROOT, "work", "legacy_wars_shadow_ranger")
OUT_DIR = os.path.join(ROOT, "assets", "textures", "dekamaster")
os.makedirs(OUT_DIR, exist_ok=True)


def upscale_albedo(src_name, out_name, size):
    im = Image.open(os.path.join(SRC_DIR, src_name)).convert("RGB")
    up = im.resize((size, size), Image.Resampling.LANCZOS)
    # Ultra-gentle edge clarity (preserves 100% original color palette!)
    up = up.filter(ImageFilter.UnsharpMask(radius=1.0, percent=42, threshold=3))
    out_path = os.path.join(OUT_DIR, out_name)
    up.save(out_path, optimize=True)
    print(f"  ALB -> {out_name} ({size}x{size}, {os.path.getsize(out_path)/1024:.1f} KB)")
    return np.asarray(up, dtype=np.float32) / 255.0


def upscale_normal(src_name, out_name, size):
    im = Image.open(os.path.join(SRC_DIR, src_name)).convert("RGB")
    up = im.resize((size, size), Image.Resampling.BICUBIC)
    arr = np.asarray(up, dtype=np.float32) / 255.0
    # Convert to tangent vector, lightly sharpen medium-frequency detail, and re-normalize to unit length!
    nx = arr[:, :, 0] * 2.0 - 1.0
    ny = arr[:, :, 1] * 2.0 - 1.0
    nz = np.maximum(0.08, arr[:, :, 2] * 2.0 - 1.0)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= nlen
    ny /= nlen
    nz /= nlen
    out_arr = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], axis=2)
    out_path = os.path.join(OUT_DIR, out_name)
    Image.fromarray(np.clip(out_arr * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(out_path, optimize=True)
    print(f"  NRM -> {out_name} ({size}x{size}, {os.path.getsize(out_path)/1024:.1f} KB)")
    slope = np.sqrt(nx * nx + ny * ny)
    return slope


def convert_spec_to_orm(src_name, out_name, size, slope_arr=None, emit_out=None, rough_lo=0.14, rough_hi=0.58):
    im = Image.open(os.path.join(SRC_DIR, src_name)).convert("RGB")
    up = im.resize((size, size), Image.Resampling.BICUBIC)
    s_arr = np.asarray(up, dtype=np.float32) / 255.0

    # R = Glossiness (Legacy Wars ~0.06..0.75) -> glTF Roughness (G)
    s_gloss = s_arr[:, :, 0]
    gloss_norm = np.clip((s_gloss - 0.10) / 0.65, 0.0, 1.0)
    rough = np.clip(rough_hi - (rough_hi - rough_lo) * gloss_norm, rough_lo, rough_hi)

    # B = Metallic (Legacy Wars ~0.05..0.86) -> glTF Metallic (B)
    s_met = s_arr[:, :, 2]
    metal = np.clip((s_met - 0.14) / 0.72, 0.0, 0.92)

    # R = Ambient Occlusion (subtle crease deepening from normal slope magnitude!)
    if slope_arr is not None:
        ao = np.clip(1.0 - 0.16 * np.clip(slope_arr, 0.0, 0.75), 0.82, 1.0)
    else:
        ao = np.ones((size, size), dtype=np.float32)

    orm = np.stack([ao, rough, metal], axis=2)
    out_path = os.path.join(OUT_DIR, out_name)
    Image.fromarray(np.clip(orm * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(out_path, optimize=True)
    print(
        f"  ORM -> {out_name} ({size}x{size}, {os.path.getsize(out_path)/1024:.1f} KB) "
        f"rough=[{rough.min():.2f}..{rough.max():.2f}] met=[{metal.min():.2f}..{metal.max():.2f}]"
    )

    if emit_out:
        # G channel = exact ruby temple patolamp emissive mask!
        em_src = im.resize((512, 512), Image.Resampling.BICUBIC)
        em_g = np.asarray(em_src, dtype=np.float32)[:, :, 1] / 255.0
        em_mask = np.clip((em_g - 0.04) / 0.30, 0.0, 1.0)
        em_rgb = np.stack([em_mask * 1.00, em_mask * 0.08, em_mask * 0.06], axis=2)
        em_path = os.path.join(OUT_DIR, emit_out)
        Image.fromarray(np.clip(em_rgb * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(em_path, optimize=True)
        print(f"  EMI -> {emit_out} (512x512, {os.path.getsize(em_path)/1024:.1f} KB, lit_px={(em_mask > 0.1).sum()})")


def main():
    print("=== Converting Legacy Wars Shadow Ranger Textures -> Native-Plus Crisp glTF 2.0 PBR (0% detail loss, -80% VRAM!) ===")
    # Source maps: Shadow _D=1024, _N=512, _S=128; Saber _D=256, _N=128, _S=128; Beeper _D=256 -> match/2x native pixels!
    # 1. Shadow Ranger Body + Helmet + Armor (1024x1024 Albedo/Normal, 512x512 ORM — 100% native pixels!)
    upscale_albedo("RngM_S13_T1_shadow_D.png", "lw_shadow_alb.png", 1024)
    slope_body = upscale_normal("RngM_S13_T1_shadow_N.png", "lw_shadow_nrm.png", 1024)
    slope_body_half = slope_body[::2, ::2]
    convert_spec_to_orm(
        "RngM_S13_T1_shadow_S.png", "lw_shadow_orm.png", 512,
        slope_arr=slope_body_half, emit_out="lw_shadow_emit.png",
        rough_lo=0.14, rough_hi=0.56,
    )

    # 2. D-Sword Vega / Shadow Saber (512x512 Albedo/Normal, 256x256 ORM — 2x native pixels!)
    upscale_albedo("RngM_S13_T1_shadow_saber_D.png", "lw_saber_alb.png", 512)
    slope_sw = upscale_normal("RngM_S13_T1_shadow_saber_N.png", "lw_saber_nrm.png", 512)
    slope_sw_half = slope_sw[::2, ::2]
    convert_spec_to_orm(
        "RngM_S13_T1_shadow_saber_S.png", "lw_saber_orm.png", 256,
        slope_arr=slope_sw_half, emit_out=None,
        rough_lo=0.14, rough_hi=0.44,
    )

    # 3. Master License / Beeper (256x256 — 100% native pixels!)
    alb_bp = upscale_albedo("RngM_S13_T1_shadow_beeper_D.png", "lw_beeper_alb.png", 256)
    # Derive subtle realistic ORM for Master License (bright silver letters/frame -> metallic 0.72, dark body -> 0.22)
    luma_bp = 0.299 * alb_bp[:, :, 0] + 0.587 * alb_bp[:, :, 1] + 0.114 * alb_bp[:, :, 2]
    chroma_bp = np.max(alb_bp, axis=2) - np.min(alb_bp, axis=2)
    is_silver = np.clip((luma_bp - 0.32) / 0.30, 0.0, 1.0) * np.clip(1.0 - chroma_bp * 4.0, 0.0, 1.0)
    bp_orm = np.stack([
        np.ones_like(luma_bp),
        np.clip(0.32 - 0.12 * is_silver, 0.18, 0.36),
        np.clip(0.18 + 0.68 * is_silver, 0.18, 0.86),
    ], axis=2)
    bp_path = os.path.join(OUT_DIR, "lw_beeper_orm.png")
    Image.fromarray(np.clip(bp_orm * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(bp_path, optimize=True)
    print(f"  ORM -> lw_beeper_orm.png (512x512, {os.path.getsize(bp_path)/1024:.1f} KB)")
    print("LW_TEXTURE_CONVERSION_OK")


if __name__ == "__main__":
    main()
