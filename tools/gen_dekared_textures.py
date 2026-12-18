#!/usr/bin/env python3
"""Generate crisp 1K PBR textures (Albedo, Tangent Normal, glTF ORM, D-Magnum PBR & Red #01 S.P. License)
from the official Wii Ranger Cross DekaRed textures in assets/raw_imports/dekared/."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
RAW_DIR = os.path.join(ROOT, "assets", "raw_imports", "dekared")
OUT_DIR = os.path.join(ROOT, "assets", "textures", "dekared")
os.makedirs(OUT_DIR, exist_ok=True)


def height_to_normal(height_img, strength=2.4):
    """Convert greyscale bump/height map to true OpenGL/glTF tangent-space RGB normal map."""
    h = np.asarray(height_img.convert("L"), dtype=np.float32) / 255.0
    # Sobel derivatives with wrap-safe edge clamping
    hp = np.pad(h, 1, mode="edge")
    dx = (
        (hp[:-2, 2:] + 2.0 * hp[1:-1, 2:] + hp[2:, 2:])
        - (hp[:-2, :-2] + 2.0 * hp[1:-1, :-2] + hp[2:, :-2])
    ) * (strength * 0.25)
    dy = (
        (hp[2:, :-2] + 2.0 * hp[2:, 1:-1] + hp[2:, 2:])
        - (hp[:-2, :-2] + 2.0 * hp[:-2, 1:-1] + hp[:-2, 2:])
    ) * (strength * 0.25)
    nx = -dx
    ny = -dy
    nz = np.ones_like(h)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([
        np.clip((nx * inv * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * inv * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * inv * 0.5 + 0.5) * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    return Image.fromarray(rgb, mode="RGB")


def build_suit_textures():
    # 1. Enhanced 1024x1024 Albedo (clean Lanczos upscale + subtle micro-sharpening & richer Toei crimson!)
    src_alb = Image.open(os.path.join(RAW_DIR, "ch05_re0.png")).convert("RGBA")
    alb = src_alb.resize((1024, 1024), Image.Resampling.LANCZOS)
    alb_rgb = alb.convert("RGB")
    alb_rgb = alb_rgb.filter(ImageFilter.UnsharpMask(radius=1.4, percent=135, threshold=3))
    alb_rgb = ImageEnhance.Color(alb_rgb).enhance(1.08)
    alb_rgb = ImageEnhance.Contrast(alb_rgb).enhance(1.04)
    alb_rgb.save(os.path.join(OUT_DIR, "dekared_albedo.png"))

    # 2. True Tangent-Space Normal Map (512x512) from ch05_re0_bump.png
    src_bump = Image.open(os.path.join(RAW_DIR, "ch05_re0_bump.png")).resize((512, 512), Image.Resampling.LANCZOS)
    nrm = height_to_normal(src_bump, strength=2.6)
    nrm.save(os.path.join(OUT_DIR, "dekared_normal.png"))

    # 3. Physically-Calibrated glTF ORM (R=AO, G=Roughness, B=Metallic)
    arr = np.asarray(alb_rgb, dtype=np.float32) / 255.0
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)

    # AO derived gently from luminance + bump cavity
    bump_1k = np.asarray(src_bump.resize((1024, 1024), Image.Resampling.LANCZOS).convert("L"), dtype=np.float32) / 255.0
    ao = np.clip(0.84 + 0.16 * bump_1k, 0.72, 1.0)

    # Roughness:
    # - Saturated red spandex: satin 0.44
    # - Deep black spandex/trim: 0.48
    # - Bright white/silver leather & metallic badge/stripes: sleek 0.26..0.30
    is_silver_white = (lum > 0.62) & (sat < 0.16)
    is_red = (r > 0.45) & (r - g > 0.22)
    rough = np.full((1024, 1024), 0.46, dtype=np.float32)
    rough[is_red] = 0.40
    rough[is_silver_white] = 0.27

    # Metallic: subtle silver trim gleam on medium-bright neutral grey/silver pixels
    is_metal_grey = (lum > 0.40) & (lum < 0.78) & (sat < 0.08)
    metal = np.full((1024, 1024), 0.04, dtype=np.float32)
    metal[is_metal_grey] = 0.55

    orm = np.stack([
        np.clip(ao * 255.0, 0, 255),
        np.clip(rough * 255.0, 0, 255),
        np.clip(metal * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    Image.fromarray(orm, mode="RGB").save(os.path.join(OUT_DIR, "dekared_orm.png"))


def build_dmagnum_textures():
    src_w = Image.open(os.path.join(RAW_DIR, "wp05_re10_128.png")).convert("RGB")
    alb = src_w.resize((512, 512), Image.Resampling.LANCZOS)
    alb = alb.filter(ImageFilter.UnsharpMask(radius=1.2, percent=155, threshold=2))
    alb = ImageEnhance.Contrast(alb).enhance(1.08)
    alb.save(os.path.join(OUT_DIR, "dmagnum_albedo.png"))

    arr = np.asarray(alb, dtype=np.float32) / 255.0
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)

    ao = np.clip(0.86 + 0.14 * lum, 0.75, 1.0)
    rough = np.where(sat > 0.25, 0.24, np.where(lum > 0.55, 0.20, 0.34))
    metal = np.where((sat < 0.16) & (lum > 0.28), 0.76, np.where(sat > 0.25, 0.32, 0.45))

    orm = np.stack([
        np.clip(ao * 255.0, 0, 255),
        np.clip(rough * 255.0, 0, 255),
        np.clip(metal * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    Image.fromarray(orm, mode="RGB").save(os.path.join(OUT_DIR, "dmagnum_orm.png"))


def build_red_sp_license_texture():
    """Crisp 512x512 Red #01 DekaRed S.P. License (Outer Red Badge Cover + Inner O/X Judgement Screen)."""
    W, H = 512, 512
    im = Image.new("RGB", (W, H), (22, 24, 28))
    dr = ImageDraw.Draw(im)
    try:
        f_big = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 52)
        f_med = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 28)
        f_sm = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 19)
    except Exception:
        f_big = f_med = f_sm = ImageFont.load_default()

    # Left Half (x=0..255): Outer Red/Silver S.P. License Body & #01 Crest
    dr.rectangle([8, 8, 248, 504], fill=(196, 22, 24), outline=(228, 232, 238), width=6)
    dr.rectangle([22, 26, 234, 220], fill=(232, 236, 242), outline=(140, 148, 160), width=4)
    dr.polygon([(128, 42), (212, 86), (192, 198), (128, 212), (64, 198), (44, 86)], fill=(185, 18, 22), outline=(245, 206, 56), width=4)
    dr.text((78, 72), "S.P.D", fill=(255, 255, 255), font=f_med)
    dr.text((92, 118), "01", fill=(255, 222, 74), font=f_big)
    # Keypad / Speaker Grille on lower cover
    dr.rectangle([28, 250, 228, 476], fill=(28, 32, 38), outline=(210, 216, 224), width=3)
    for row in range(3):
        for col in range(3):
            bx = 44 + col * 58
            by = 270 + row * 48
            dr.rectangle([bx, by, bx + 46, by + 34], fill=(64, 72, 84), outline=(170, 178, 190), width=2)
    dr.rectangle([44, 424, 212, 462], fill=(215, 28, 28), outline=(245, 245, 248), width=2)
    dr.text((62, 432), "EMERGENCY", fill=(255, 255, 255), font=f_sm)

    # Right Half (x=256..511): Inner Judgement O / X Illuminated Screen!
    dr.rectangle([264, 8, 504, 504], fill=(18, 22, 30), outline=(220, 226, 234), width=6)
    # Top half: O (Green) and X (Red) Judgement Lights
    dr.rectangle([280, 28, 386, 252], fill=(14, 152, 62), outline=(160, 255, 190), width=4)
    dr.ellipse([300, 88, 366, 188], outline=(230, 255, 238), width=10)
    dr.rectangle([394, 28, 488, 252], fill=(208, 24, 24), outline=(255, 165, 160), width=4)
    dr.line([(412, 86), (470, 192)], fill=(255, 238, 238), width=11)
    dr.line([(470, 86), (412, 192)], fill=(255, 238, 238), width=11)
    # Lower Judgement Banner
    dr.rectangle([280, 276, 488, 484], fill=(26, 32, 44), outline=(235, 62, 54), width=3)
    dr.text((302, 304), "JUDGEMENT", fill=(255, 222, 74), font=f_med)
    dr.text((298, 354), "S.P.D. #01", fill=(255, 92, 84), font=f_med)
    dr.text((312, 404), "DEKARED", fill=(242, 248, 255), font=f_med)

    im.save(os.path.join(OUT_DIR, "sp_license_red.png"))


if __name__ == "__main__":
    build_suit_textures()
    build_dmagnum_textures()
    build_red_sp_license_texture()
    print("GENERATED_DEKARED_PBR_TEXTURES_OK ->", OUT_DIR)
