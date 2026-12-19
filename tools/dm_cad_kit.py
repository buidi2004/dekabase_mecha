#!/usr/bin/env python3
"""Pass 5 Heavy Smooth-Curved Automotive CAD Toolkit + Authentic Toei Dekaranger 2K Decal Atlas
+ 5 Canonical Lathe-Revolution Wheels (`Z_min == 0.0000m`)!
Upgrades for DM03 PatRailer, DM04 PatArmor & DM05 PatSignaler:
  - `add_superellipse_loft`: 24-32pt curved superellipse multi-station automotive hulls with rounded dome caps
  - `add_rounded_box`: 3-segment smooth-beveled automotive fillet panels (zero razor-sharp CG boxes!)
  - `add_rounded_pill`: seamless oval-stadium horizontal capsule domes (PatSignaler oversized ruby pill siren!)
  - `add_curved_decal`: surface-conforming `nu x nv` curved grid decal projection onto domed hoods/doors/roofs!
  - Auto-sharp edge splitting (>44°) in `to_mesh_obj()` so smooth curved panels gleam with liquid-gloss highlights
    while crisp armor creases stay razor sharp in Blender AND Godot 4.8 Vulkan!
  - Upgraded canonical wheels: DM03 4-hole convex domed silver truck dish, DM04 concave brushed-silver SWAT disc,
    DM05 gigantic crowned balloon tire + hemispherical satin-black dome with 4 radial pill grooves & 2-tier silver boss!
"""

import json
import math
import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND_SRC = os.path.join(ROOT, "blender", "dekaranger_robo.blend")
TEX_DIR = os.path.join(ROOT, "assets", "textures", "dekamachines")
DECAL_2K_PATH = os.path.join(TEX_DIR, "dekamachines_hd_decals_2k.png")
DECAL_UV_JSON = os.path.join(TEX_DIR, "dekamachines_hd_uvs.json")
FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_BOLD_OBL = "/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf"
os.makedirs(TEX_DIR, exist_ok=True)


def _draw_sentai_digit(dr, digit, cx, cy, scale, fg=(16, 18, 24), stripe=None):
    """Draw authentic sharp geometric block-italic Tokusou Sentai Dekaranger numerals (`1..5`)."""
    s = scale

    def pt(nx, ny, slant=0.14):
        return (cx + (nx - ny * slant) * s, cy + ny * s)

    def poly(coords, col=fg):
        dr.polygon([pt(x, y) for x, y in coords], fill=col)

    if digit == "1":
        poly([(-0.48, -0.52), (+0.12, -0.92), (+0.38, -0.92), (+0.38, +0.92), (-0.08, +0.92), (-0.08, -0.44), (-0.48, -0.22)])
        poly([(-0.56, +0.64), (+0.62, +0.64), (+0.62, +0.92), (-0.56, +0.92)])
        if stripe:
            poly([(+0.18, -0.82), (+0.30, -0.82), (+0.30, +0.58), (+0.18, +0.58)], stripe)
    elif digit == "2":
        poly([(-0.68, -0.90), (+0.68, -0.90), (+0.82, -0.68), (+0.82, -0.10), (+0.58, +0.16),
              (-0.26, +0.16), (-0.26, +0.54), (+0.82, +0.54), (+0.82, +0.90), (-0.78, +0.90),
              (-0.78, +0.02), (-0.54, -0.20), (+0.34, -0.20), (+0.34, -0.54), (-0.68, -0.54)])
    elif digit == "3":
        poly([(-0.70, -0.90), (+0.68, -0.90), (+0.84, -0.66), (+0.84, -0.18), (+0.58, -0.02),
              (+0.84, +0.16), (+0.84, +0.66), (+0.68, +0.90), (-0.72, +0.90), (-0.72, +0.54),
              (+0.34, +0.54), (+0.34, +0.16), (-0.36, +0.16), (-0.36, -0.18), (+0.34, -0.18),
              (+0.34, -0.54), (-0.70, -0.54)])
    elif digit == "4":
        poly([(+0.06, -0.92), (+0.52, -0.92), (+0.52, +0.92), (+0.08, +0.92), (+0.08, +0.46),
              (-0.84, +0.46), (-0.84, +0.10), (+0.06, -0.92)])
        poly([(-0.34, +0.12), (+0.08, +0.12), (+0.08, -0.36)], (245, 247, 250))
        poly([(+0.52, +0.10), (+0.82, +0.10), (+0.82, +0.46), (+0.52, +0.46)])
    elif digit == "5":
        # Authentic Toei PatSignaler (#05) tall, upright, condensed double-outline stencil `5` (W/H ~ 0.56, slant=0.0!)
        def p5(nx, ny):
            return (cx + nx * s, cy + ny * s)

        def poly5(coords, col=fg):
            dr.polygon([p5(x, y) for x, y in coords], fill=col)

        # Outer bold condensed charcoal `5`
        poly5([
            (-0.52, -0.94), (+0.52, -0.94), (+0.52, -0.60), (-0.18, -0.60),
            (-0.18, -0.22), (+0.36, -0.22), (+0.56, -0.02), (+0.56, +0.72),
            (+0.36, +0.94), (-0.54, +0.94), (-0.54, +0.58), (+0.18, +0.58),
            (+0.18, +0.12), (-0.52, +0.12),
        ], fg)
        # Crisp inner pearl-white Toei double-outline stencil channel running through the numeral stroke!
        ch_col = (245, 247, 250)
        poly5([(-0.41, -0.82), (+0.42, -0.82), (+0.42, -0.72), (-0.31, -0.72), (-0.31, -0.08),
               (+0.32, -0.08), (+0.44, +0.05), (+0.44, +0.65), (+0.31, +0.81), (-0.43, +0.81),
               (-0.43, +0.71), (+0.26, +0.71), (+0.34, +0.60), (+0.34, +0.09), (+0.26, +0.01),
               (-0.41, +0.01)], ch_col)


def generate_hd_decal_atlas_2k():
    """Generate authentic 2048x1024 Toei Sentai DekaMachine Decal Atlas (`1..5`, `S.P.D` white/yellow-boxed/blue/trailer,
    gold/silver `POLICE` wolf shield on white/dark/blue, horizontal louver grille, clipped hazard chevrons)."""
    from PIL import Image, ImageDraw, ImageFont

    W, H = 2048, 1024
    C_WHITE  = (245, 247, 250)
    C_YELLOW = (255, 196, 12)
    C_BLUE   = (12, 48, 154)
    C_DARK   = (16, 18, 24)
    C_SILVER = (206, 214, 224)

    im = Image.new("RGB", (W, H), C_WHITE)
    dr = ImageDraw.Draw(im)
    try:
        f_spd = ImageFont.truetype(FONT_BOLD_OBL if os.path.exists(FONT_BOLD_OBL) else FONT_BOLD, 168)
        f_spd_sm = ImageFont.truetype(FONT_BOLD_OBL if os.path.exists(FONT_BOLD_OBL) else FONT_BOLD, 146)
        f_pol = ImageFont.truetype(FONT_BOLD, 34)
    except Exception:
        f_spd = f_spd_sm = f_pol = ImageFont.load_default()

    uvs = {}

    def uv_rect(x0, y0, x1, y1, m=12):
        return ((x0 + m) / W, 1.0 - (y1 - m) / H, (x1 - m) / W, 1.0 - (y0 + m) / H)

    # Row 0 (Y=0..512): Five borderless authentic geometric Dekaranger numerals `N1..N5` on Pearl White!
    cw = 408
    stripes = [C_WHITE, None, None, None, C_SILVER]
    for i, digit in enumerate(["1", "2", "3", "4", "5"]):
        x0, y0, x1, y1 = i * cw, 0, (i + 1) * cw, 512
        dr.rectangle([x0, y0, x1, y1], fill=C_WHITE)
        _draw_sentai_digit(dr, digit, (x0 + x1) // 2, 256, 176, fg=C_DARK, stripe=stripes[i])
        uvs[f"N{digit}"] = uv_rect(x0, y0, x1, y1, 16)

    # Row 1 Left (0..512, 512..768): Borderless bold italic `S.P.D` on Pearl White
    x0, y0, x1, y1 = 0, 512, 512, 768
    dr.rectangle([x0, y0, x1, y1], fill=C_WHITE)
    tb = dr.textbbox((0, 0), "S.P.D", font=f_spd)
    dr.text((x0 + (512 - (tb[2] - tb[0])) // 2 - tb[0], y0 + (256 - (tb[3] - tb[1])) // 2 - tb[1] - 4), "S.P.D", fill=C_DARK, font=f_spd)
    uvs["SPD_WHITE"] = uv_rect(x0, y0, x1, y1, 12)

    # Row 1 Bottom-Left (0..512, 768..1024): Canonical TSD-PatArmor.png `S.P.D` inside crisp black border box on Toei Yellow!
    x0, y0, x1, y1 = 0, 768, 512, 1024
    dr.rectangle([x0, y0, x1, y1], fill=C_YELLOW)
    dr.rectangle([x0 + 20, y0 + 24, x1 - 20, y1 - 24], outline=C_DARK, width=10)
    dr.text((x0 + (512 - (tb[2] - tb[0])) // 2 - tb[0], y0 + (256 - (tb[3] - tb[1])) // 2 - tb[1] - 4), "S.P.D", fill=C_DARK, font=f_spd)
    uvs["SPD_YELLOW"] = uv_rect(x0, y0, x1, y1, 12)

    # Row 1 Mid-Top (512..1024, 512..768): Crisp white `S.P.D` on Cobalt Blue (PatGyror domes!)
    x0, y0, x1, y1 = 512, 512, 1024, 768
    dr.rectangle([x0, y0, x1, y1], fill=C_BLUE)
    tb2 = dr.textbbox((0, 0), "S.P.D", font=f_spd_sm)
    dr.text((x0 + (512 - (tb2[2] - tb2[0])) // 2 - tb2[0], y0 + (256 - (tb2[3] - tb2[1])) // 2 - tb2[1] - 4), "S.P.D", fill=C_WHITE, font=f_spd_sm)
    uvs["SPD_BLUE"] = uv_rect(x0, y0, x1, y1, 12)

    def _draw_shield(x0, y0, x1, y1, bg, rim_col, fill_col, head_bg=(32, 38, 48)):
        dr.rectangle([x0, y0, x1, y1], fill=bg)
        cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
        sh_out = [(cx - 98, y0 + 20), (cx + 98, y0 + 20), (cx + 92, cy + 26), (cx, y1 - 20), (cx - 92, cy + 26)]
        dr.polygon(sh_out, fill=rim_col, outline=C_DARK)
        sh_in = [(cx - 82, y0 + 34), (cx + 82, y0 + 34), (cx + 76, cy + 20), (cx, y1 - 34), (cx - 76, cy + 20)]
        dr.polygon(sh_in, fill=fill_col, outline=(48, 56, 70))
        dr.rectangle([cx - 76, y0 + 40, cx + 76, y0 + 80], fill=head_bg)
        pb = dr.textbbox((0, 0), "POLICE", font=f_pol)
        dr.text((cx - (pb[2] - pb[0]) // 2 - pb[0], y0 + 44), "POLICE", fill=(248, 224, 132), font=f_pol)
        wolf = [(cx - 42, cy + 14), (cx - 30, cy - 26), (cx - 10, cy - 6), (cx + 10, cy - 6), (cx + 30, cy - 26), (cx + 42, cy + 14), (cx, cy + 62)]
        dr.polygon(wolf, fill=(22, 28, 38))

    # Gold/Silver Police Shield on Pearl White (PatStriker & PatRailer!)
    _draw_shield(512, 768, 768, 1024, C_WHITE, (176, 152, 92), (228, 222, 202))
    uvs["POLICE_SHIELD"] = uv_rect(512, 768, 768, 1024, 10)

    # Studio-Prop Metallic-Silver `POLICE` Anubian Crest (blends seamlessly onto 3D beveled silver pentagon!)
    sx0, sy0, sx1, sy1 = 768, 768, 1024, 1024
    scx, scy = (sx0 + sx1) // 2, (sy0 + sy1) // 2
    dr.rectangle([sx0, sy0, sx1, sy1], fill=(184, 192, 204))
    sh_outer = [(scx - 108, sy0 + 14), (scx + 108, sy0 + 14), (scx + 104, scy + 24), (scx, sy1 - 14), (scx - 104, scy + 24)]
    sh_dark  = [(scx - 98,  sy0 + 24), (scx + 98,  sy0 + 24), (scx + 94,  scy + 20), (scx, sy1 - 24), (scx - 94,  scy + 20)]
    sh_inner = [(scx - 86,  sy0 + 34), (scx + 86,  sy0 + 34), (scx + 82,  scy + 16), (scx, sy1 - 36), (scx - 82,  scy + 16)]
    dr.polygon(sh_outer, fill=(214, 222, 232), outline=(42, 48, 58))
    dr.polygon(sh_dark,  fill=(24, 30, 40),    outline=(16, 20, 28))
    dr.polygon(sh_inner, fill=(226, 232, 240), outline=(58, 66, 78))
    # Subtle radiating speed/sunburst rays behind the Anubian guard-dog crest
    for ray_a in range(-65, 70, 13):
        ra = math.radians(ray_a)
        rx1 = int(scx + math.sin(ra) * 76)
        ry1 = int(scy + 24 - math.cos(ra) * 64)
        dr.line([(scx, scy + 42), (rx1, ry1)], fill=(192, 202, 214), width=2)
    # Dark navy header band + bright metallic gold-white `POLICE`
    dr.rectangle([scx - 82, sy0 + 38, scx + 82, sy0 + 84], fill=(18, 24, 36))
    dr.line([(scx - 82, sy0 + 84), (scx + 82, sy0 + 84)], fill=(212, 182, 92), width=3)
    pb_dm5 = dr.textbbox((0, 0), "POLICE", font=f_pol)
    dr.text((scx - (pb_dm5[2] - pb_dm5[0]) // 2 - pb_dm5[0], sy0 + 44), "POLICE", fill=(246, 236, 178), font=f_pol)
    # Detailed stylized Toei S.P.D. Anubian Doberman head emblem facing forward-left
    dog_head = [
        (scx - 46, scy + 18), (scx - 54, scy + 2),  (scx - 28, scy - 8),
        (scx - 18, scy - 36), (scx - 4,  scy - 14), (scx + 12, scy - 38),
        (scx + 26, scy - 10), (scx + 42, scy + 8),  (scx + 36, scy + 46),
        (scx + 4,  scy + 68), (scx - 24, scy + 52), (scx - 16, scy + 24),
    ]
    dr.polygon(dog_head, fill=(22, 28, 38), outline=(12, 16, 22))
    # Sharp golden visor/eye slit & collar highlight on dog emblem
    dr.polygon([(scx - 22, scy + 2), (scx - 4, scy - 4), (scx + 2, scy + 4), (scx - 16, scy + 8)], fill=(236, 198, 72))
    dr.line([(scx - 20, scy + 44), (scx + 30, scy + 34)], fill=(216, 224, 236), width=4)
    uvs["POLICE_SHIELD_DARK"] = uv_rect(768, 768, 1024, 1024, 10)

    # Silver Police Shield on Exact Cobalt Blue (PatGyror blue cheek!)
    _draw_shield(1024, 512, 1280, 768, C_BLUE, (226, 232, 242), (214, 222, 234), head_bg=(24, 30, 42))
    uvs["POLICE_SHIELD_BLUE"] = uv_rect(1024, 512, 1280, 768, 10)

    # PatSignaler White Roof Pod Side Plate (`S.P.D` with continuous dark horizontal bisecting pinstripe!)
    px0, py0, px1, py1 = 1280, 512, 1536, 768
    dr.rectangle([px0, py0, px1, py1], fill=C_WHITE)
    dr.rectangle([px0, py0 + 122, px1, py0 + 134], fill=(24, 28, 36))
    try:
        f_spd_pod = ImageFont.truetype(FONT_BOLD_OBL if os.path.exists(FONT_BOLD_OBL) else FONT_BOLD, 74)
    except Exception:
        f_spd_pod = f_spd_sm
    tbp = dr.textbbox((0, 0), "S.P.D", font=f_spd_pod)
    twp, thp = tbp[2] - tbp[0], tbp[3] - tbp[1]
    txp = px0 + (256 - twp) // 2 - tbp[0]
    typ = py0 + (256 - thp) // 2 - tbp[1] - 2
    # Crisp thin pearl-white halo around letters so `S.P.D` reads razor-sharp right across the horizontal seam!
    for ox, oy in ((-3, 0), (3, 0), (0, -3), (0, 3), (-2, -2), (2, 2)):
        dr.text((txp + ox, typ + oy), "S.P.D", fill=C_WHITE, font=f_spd_pod)
    dr.text((txp, typ), "S.P.D", fill=C_DARK, font=f_spd_pod)
    uvs["SPD_POD_LINE"] = uv_rect(px0, py0, px1, py1, 8)
    uvs["TRAFFIC_SIGNAL"] = uv_rect(px0, py0, px1, py1, 8)

    # Slatted Dark Radiator Grille with fine horizontal silver louvers
    x0, y0, x1, y1 = 1024, 768, 1536, 1024
    dr.rectangle([x0, y0, x1, y1], fill=(12, 14, 18))
    for k in range(10):
        gy = y0 + 18 + k * 23
        dr.rectangle([x0 + 16, gy, x1 - 16, gy + 9], fill=(72, 80, 92))
    dr.rectangle([x0 + 8, y0 + 8, x1 - 8, y1 - 8], outline=(192, 202, 214), width=8)
    uvs["GRILLE"] = uv_rect(x0, y0, x1, y1, 8)

    # Clipped Hazard Yellow-Black Diagonal Chevron (strictly inside 512x256 tile!)
    haz_im = Image.new("RGB", (512, 256), C_YELLOW)
    haz_dr = ImageDraw.Draw(haz_im)
    for k in range(-6, 14):
        px = k * 64
        haz_dr.polygon([(px, 256), (px + 32, 256), (px + 128, 0), (px + 96, 0)], fill=C_DARK)
    im.paste(haz_im, (1536, 512))
    uvs["HAZARD"] = uv_rect(1536, 512, 2048, 768, 10)

    # Canonical TSD-PatTrailer.png Inset Rectangular Border + Olive-Gold/Dark `S.P.D` White Side Plate!
    x0, y0, x1, y1 = 1536, 768, 2048, 1024
    dr.rectangle([x0, y0, x1, y1], fill=C_WHITE)
    dr.rectangle([x0 + 18, y0 + 22, x1 - 18, y1 - 22], outline=(152, 158, 168), width=8)
    dr.rectangle([x0 + 28, y1 - 38, x1 - 28, y1 - 28], fill=(22, 146, 54))
    dr.text((x0 + (512 - (tb[2] - tb[0])) // 2 - tb[0], y0 + (256 - (tb[3] - tb[1])) // 2 - tb[1] - 6), "S.P.D", fill=(108, 102, 54), font=f_spd)
    uvs["SPD_TRAILER"] = uv_rect(x0, y0, x1, y1, 10)

    im.save(DECAL_2K_PATH, optimize=True)
    with open(DECAL_UV_JSON, "w", encoding="utf-8") as f:
        json.dump(uvs, f, indent=2)
    print(f"HD_DECAL_ATLAS_2K_OK -> {DECAL_2K_PATH} ({W}x{H}, {len(uvs)} regions)")
    return DECAL_2K_PATH, uvs


def create_vehicle_cad_materials(decal_path):
    """Glossy Toei Studio Clearcoat PBR + True Deep Ruby Polycarbonate Sirens + Satin Silver Trim."""
    import bpy

    def mk(name, rgba, met=0.18, rough=0.20, coat=0.80, emit=None, emit_str=0.0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = met
        bsdf.inputs["Roughness"].default_value = rough
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat
            bsdf.inputs["Coat Roughness"].default_value = 0.05
        if emit is not None:
            bsdf.inputs["Emission Color"].default_value = emit
            bsdf.inputs["Emission Strength"].default_value = emit_str
        return m

    mats = {
        "chassis":    mk("Mat_DM_DarkChassis", (0.042, 0.046, 0.058, 1.0), met=0.58, rough=0.40, coat=0.15),
        "black_gloss":mk("Mat_DM_GlossBlack",  (0.014, 0.016, 0.022, 1.0), met=0.22, rough=0.12, coat=0.95),
        "gunmetal":   mk("Mat_DM_Gunmetal",    (0.18, 0.20, 0.24, 1.0),    met=0.84, rough=0.26, coat=0.30),
        "steel":      mk("Mat_DM_BrushedSteel",(0.62, 0.66, 0.72, 1.0),    met=0.88, rough=0.20, coat=0.50),
        "chrome":     mk("Mat_DM_AlloyRim",    (0.86, 0.89, 0.93, 1.0),    met=0.95, rough=0.10, coat=0.70),
        "tire":       mk("Mat_DM_RubberTire",  (0.024, 0.026, 0.030, 1.0), met=0.02, rough=0.76, coat=0.0),
        "caliper":    mk("Mat_DM_BrakeCaliper",(0.76, 0.06, 0.04, 1.0),    met=0.55, rough=0.24, coat=0.45),
        "white":      mk("Mat_DM_PearlWhite",  (0.915, 0.930, 0.955, 1.0), met=0.08, rough=0.14, coat=0.98),
        "glass":      mk("Mat_DM_TintedGlass", (0.008, 0.016, 0.032, 1.0), met=0.28, rough=0.03, coat=1.00),
        "ruby_visor": mk("Mat_DM_RubyVisor",   (0.28, 0.008, 0.014, 1.0),  met=0.24, rough=0.04, coat=1.00),
        "red":        mk("Mat_DM_PatRed",      (0.76, 0.022, 0.028, 1.0),  met=0.38, rough=0.15, coat=0.96),
        "blue":       mk("Mat_DM_PatBlue",     (0.022, 0.16, 0.72, 1.0),   met=0.42, rough=0.16, coat=0.95),
        "green":      mk("Mat_DM_PatGreen",    (0.018, 0.34, 0.095, 1.0),  met=0.36, rough=0.16, coat=0.95),
        "yellow":     mk("Mat_DM_PatYellow",   (1.00, 0.54, 0.002, 1.0),   met=0.02, rough=0.11, coat=1.00),
        "pink":       mk("Mat_DM_PatPink",     (0.98, 0.46, 0.64, 1.0),    met=0.05, rough=0.13, coat=1.00),
        # Deep ruby polycarbonate beacons & crystal lenses (ZERO AgX salmon-pink washout!)
        "siren_red":  mk("Mat_DM_SirenRed",    (0.42, 0.002, 0.004, 1.0),  met=0.16, rough=0.03, coat=1.00, emit=(0.56, 0.001, 0.002, 1.0), emit_str=0.52),
        "siren_blue": mk("Mat_DM_SirenBlue",   (0.01, 0.18, 0.82, 1.0),    met=0.14, rough=0.04, coat=1.00, emit=(0.02, 0.24, 0.90, 1.0),  emit_str=0.90),
        "taillight":  mk("Mat_DM_Taillight",   (0.58, 0.004, 0.004, 1.0),  met=0.14, rough=0.05, coat=1.00, emit=(0.74, 0.004, 0.004, 1.0), emit_str=0.92),
        "headlight":  mk("Mat_DM_Headlight",   (0.88, 0.93, 0.98, 1.0),    met=0.24, rough=0.04, coat=1.00, emit=(0.94, 0.96, 1.00, 1.0),  emit_str=1.25),
        "exhaust":    mk("Mat_DM_TurboGlow",   (0.04, 0.42, 0.68, 1.0),    met=0.35, rough=0.12, coat=0.60, emit=(0.06, 0.56, 0.88, 1.0),  emit_str=1.05),
        "amber":      mk("Mat_DM_SignalAmber", (0.86, 0.44, 0.008, 1.0),   met=0.12, rough=0.06, coat=1.00, emit=(0.92, 0.50, 0.01, 1.0),  emit_str=1.05),
        "sig_green":  mk("Mat_DM_SignalGreen", (0.01, 0.68, 0.12, 1.0),    met=0.12, rough=0.06, coat=1.00, emit=(0.02, 0.78, 0.14, 1.0),  emit_str=1.05),
    }

    md = bpy.data.materials.new("Mat_DM_HD_Decals")
    md.use_nodes = True
    nt = md.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    img = bpy.data.images.load(decal_path, check_existing=True)
    img.colorspace_settings.name = "sRGB"
    img.pack()
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.14
    bsdf.inputs["Metallic"].default_value = 0.08
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.98
        bsdf.inputs["Coat Roughness"].default_value = 0.05
    mats["decal"] = md
    return mats


def _cap_even_ring(bm, ring, mat_idx, smooth=False, flip=False):
    """Zero-star-pole quad-strip closure for any even-length vertex loop (`len >= 6`, max valence <= 6!).
    Eliminates 100% of high-valence triangle-fan pinching on rounded noses, chins, domes & wheel hubs."""
    n = len(ring)
    if n < 3:
        return
    if n < 6 or (n % 2 != 0):
        vs = list(reversed(ring)) if flip else list(ring)
        f = bm.faces.new(vs)
        f.material_index = mat_idx
        f.smooth = smooth
        return
    tris_quads = [[ring[0], ring[1], ring[n - 1]]]
    for k in range(1, n // 2 - 1):
        tris_quads.append([ring[k], ring[k + 1], ring[n - 1 - k], ring[n - k]])
    tris_quads.append([ring[n // 2 - 1], ring[n // 2], ring[n // 2 + 1]])
    for verts in tris_quads:
        vs = list(reversed(verts)) if flip else verts
        f = bm.faces.new(vs)
        f.material_index = mat_idx
        f.smooth = smooth


def _superellipse_pt(ang, rx, rz, p_top, p_bot):
    """Evaluate smooth automotive superellipse `(x, z)` at angle `ang` (`0..2*pi`).
    `p=2.0` is a pure organic ellipse/dome; `p=3.5` is sleek rounded automotive bodywork; `p=6.0` is soft-beveled armor!"""
    c = math.cos(ang)
    s = math.sin(ang)
    p = p_top if s >= 0.0 else p_bot
    inv = 2.0 / max(1.2, p)
    x = math.copysign(abs(c) ** inv, c) * rx
    z = math.copysign(abs(s) ** inv, s) * rz
    return x, z


class AutoCADBuilder:
    """Pass 5 Heavy Curved-Surface Automotive CAD Builder with Superellipse Lofting, Multi-Segment Soft Fillets,
    Seamless Oval-Stadium Pill Beacons, Surface-Conforming Curved Decals & Auto-Sharp Edge Splitting (`>44°`)!"""

    def __init__(self, mat_list):
        import bmesh
        self.mat_list = mat_list
        self.mat_idx = {m.name: i for i, m in enumerate(mat_list)}
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def _mi(self, mat):
        return self.mat_idx[mat.name]

    def _finish_new_faces(self, before_faces, mat, smooth=False):
        mi = self._mi(mat)
        for f in self.bm.faces:
            if f not in before_faces:
                f.material_index = mi
                f.smooth = smooth

    def add_box(self, size, loc, mat, rot_deg=(0.0, 0.0, 0.0), bevel=0.08, segs=1, smooth=False):
        import bmesh
        from mathutils import Euler, Matrix, Vector
        before = set(self.bm.faces)
        res = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = res["verts"]
        M = (
            Matrix.Translation(Vector(loc))
            @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
            @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
        )
        bmesh.ops.transform(self.bm, matrix=M, verts=verts)
        if bevel > 0.0:
            faces = list({f for v in verts for f in v.link_faces})
            edges = list({e for f in faces for e in f.edges})
            b_eff = min(bevel, min(size) * 0.34)
            bmesh.ops.bevel(self.bm, geom=edges, offset=b_eff, segments=segs, affect="EDGES", clamp_overlap=True)
        self._finish_new_faces(before, mat, smooth=(smooth or segs >= 2))

    def add_rounded_box(self, size, loc, mat, rot_deg=(0.0, 0.0, 0.0), bevel=0.16, segs=3):
        """Heavy soft-beveled 3-segment molded automotive armor panel (liquid-gloss edge highlights!)."""
        self.add_box(size, loc, mat, rot_deg=rot_deg, bevel=bevel, segs=segs, smooth=True)

    def add_tapered_prism(self, w_bot, w_top, l_bot, l_top, height, loc, mat, y_shift_top=0.0, rot_deg=(0.0, 0.0, 0.0), bevel=0.08, segs=1, smooth=False):
        import bmesh
        from mathutils import Euler, Matrix, Vector
        before = set(self.bm.faces)
        hz = height * 0.5
        hb_x, ht_x = w_bot * 0.5, w_top * 0.5
        hb_y, ht_y = l_bot * 0.5, l_top * 0.5
        pts = [
            (-hb_x, -hb_y, -hz), (+hb_x, -hb_y, -hz), (+hb_x, +hb_y, -hz), (-hb_x, +hb_y, -hz),
            (-ht_x, -ht_y + y_shift_top, +hz), (+ht_x, -ht_y + y_shift_top, +hz),
            (+ht_x, +ht_y + y_shift_top, +hz), (-ht_x, +ht_y + y_shift_top, +hz),
        ]
        M = Matrix.Translation(Vector(loc)) @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        vs = [self.bm.verts.new(M @ Vector(p)) for p in pts]
        quads = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        new_fs = [self.bm.faces.new([vs[i] for i in q]) for q in quads]
        if bevel > 0.0:
            edges = list({e for f in new_fs for e in f.edges})
            b_eff = min(bevel, min(w_bot, w_top, l_bot, l_top, height) * 0.28)
            bmesh.ops.bevel(self.bm, geom=edges, offset=b_eff, segments=segs, affect="EDGES", clamp_overlap=True)
        self._finish_new_faces(before, mat, smooth=(smooth or segs >= 2))

    def add_loft_hull(self, stations, mat, smooth_sides=False):
        """Legacy 6-point loft kept for DM01/DM02 100% compatibility."""
        from mathutils import Vector
        before = set(self.bm.faces)
        rings = []
        for (y, xhb, xhm, xht, zb, zm, zt) in stations:
            pts = [(-xhb, y, zb), (+xhb, y, zb), (+xhm, y, zm), (+xht, y, zt), (-xht, y, zt), (-xhm, y, zm)]
            rings.append([self.bm.verts.new(Vector(p)) for p in pts])
        n = len(rings[0])
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for k in range(n):
                kn = (k + 1) % n
                self.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
        self.bm.faces.new(list(reversed(rings[0])))
        self.bm.faces.new(rings[-1])
        self._finish_new_faces(before, mat, smooth=smooth_sides)

    def add_superellipse_loft(self, stations, mat, n_ring=28, cap_front=True, cap_rear=True, x_off=0.0, dome_front=0.0, dome_rear=0.0):
        """HIGH-DENSITY SMOOTH COMPOUND-CURVED AUTOMOTIVE LOFT along Y with ZERO-PINCH QUAD-STRIP CAPS!
        Each station is `(y, rx, z_bot, z_top, p_top, p_bot)`.
        When `dome_front > 0` or `dome_rear > 0`, adds 3 smooth cosine-rounded dome rings ending in a
        zero-star-pole quad-strip cap (0 pinch poles, 0 harsh 90° flat-cap crease!)."""
        from mathutils import Vector
        n_ring = n_ring if (n_ring % 2 == 0) else (n_ring + 1)
        before = set(self.bm.faces)
        mi = self._mi(mat)

        def make_ring(y, rx, zc, rz, pt, pb):
            ring = []
            for k in range(n_ring):
                ang = 2.0 * math.pi * k / n_ring
                lx, lz = _superellipse_pt(ang, max(0.015, rx), max(0.015, rz), pt, pb)
                ring.append(self.bm.verts.new(Vector((x_off + lx, y, zc + lz))))
            return ring

        rings = []
        if cap_front and dome_front > 0.0:
            y0, rx0, zb0, zt0, pt0, pb0 = stations[0]
            zc0, rz0 = 0.5 * (zb0 + zt0), max(0.02, 0.5 * (zt0 - zb0))
            for a_deg in (72.0, 48.0, 24.0):
                ar = math.radians(a_deg)
                rings.append(make_ring(y0 - dome_front * math.sin(ar), rx0 * math.cos(ar), zc0, rz0 * math.cos(ar), pt0, pb0))

        for (y, rx, zb, zt, pt, pb) in stations:
            zc = 0.5 * (zb + zt)
            rz = max(0.02, 0.5 * (zt - zb))
            rings.append(make_ring(y, rx, zc, rz, pt, pb))

        if cap_rear and dome_rear > 0.0:
            y1, rx1, zb1, zt1, pt1, pb1 = stations[-1]
            zc1, rz1 = 0.5 * (zb1 + zt1), max(0.02, 0.5 * (zt1 - zb1))
            for a_deg in (24.0, 48.0, 72.0):
                ar = math.radians(a_deg)
                rings.append(make_ring(y1 + dome_rear * math.sin(ar), rx1 * math.cos(ar), zc1, rz1 * math.cos(ar), pt1, pb1))

        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for k in range(n_ring):
                kn = (k + 1) % n_ring
                self.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])

        self._finish_new_faces(before, mat, smooth=True)
        if cap_front:
            _cap_even_ring(self.bm, rings[0], mi, smooth=(dome_front > 0.0), flip=True)
        if cap_rear:
            _cap_even_ring(self.bm, rings[-1], mi, smooth=(dome_rear > 0.0), flip=False)

    def add_stadium_barrel(self, y_front, y_rear, y_split, rx, z_bot, z_top, mat_front, mat_rear, n_ring=32, dome_f=0.55, dome_r=0.45, p_top=2.6, p_bot=2.8):
        """ONE continuous, zero-seam, zero-pinch compound-curved stadium pod (PatSignaler ruby+white roof siren!).
        Front (`y <= y_split`) gets `mat_front`, rear (`y > y_split`) gets `mat_rear` on ONE shared unbroken silhouette!"""
        from mathutils import Vector
        n_ring = n_ring if (n_ring % 2 == 0) else (n_ring + 1)
        zc = 0.5 * (z_bot + z_top)
        rz = max(0.02, 0.5 * (z_top - z_bot))
        mi_f, mi_r = self._mi(mat_front), self._mi(mat_rear)

        def mk_r(y, sx, sz):
            r = []
            for k in range(n_ring):
                ang = 2.0 * math.pi * k / n_ring
                lx, lz = _superellipse_pt(ang, max(0.02, rx * sx), max(0.02, rz * sz), p_top, p_bot)
                r.append(self.bm.verts.new(Vector((lx, y, zc + lz))))
            return r

        stations_y = []
        for a_deg in (76.0, 56.0, 34.0, 14.0):
            ar = math.radians(a_deg)
            stations_y.append((y_front - dome_f * math.sin(ar), math.cos(ar), math.cos(ar)))
        # Straight/gently-crowned central stadium barrel cleanly hitting exact `y_split`!
        mid_ys = sorted({y_front, y_split, y_rear})
        for yv in mid_ys:
            stations_y.append((yv, 1.0, 1.0))
        for a_deg in (14.0, 34.0, 56.0, 76.0):
            ar = math.radians(a_deg)
            stations_y.append((y_rear + dome_r * math.sin(ar), math.cos(ar), math.cos(ar)))

        rings = [mk_r(yv, sx, sz) for (yv, sx, sz) in stations_y]
        for i in range(len(rings) - 1):
            ym = 0.5 * (stations_y[i][0] + stations_y[i + 1][0])
            mi = mi_f if ym <= y_split + 1e-4 else mi_r
            r0, r1 = rings[i], rings[i + 1]
            for k in range(n_ring):
                kn = (k + 1) % n_ring
                f = self.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
                f.material_index = mi
                f.smooth = True
        _cap_even_ring(self.bm, rings[0], mi_f, smooth=True, flip=True)
        _cap_even_ring(self.bm, rings[-1], mi_r, smooth=True, flip=False)

    def add_curved_crescent_lamp(self, fn_surface_norm, mat_bezel, mat_lens, segs=8, half_h=0.11, bezel_pad=0.045, depth=0.045):
        """Sleek continuous flush-recessed curved almond/crescent headlamp strip hugging a curved dome surface!
        `fn_surface_norm(t)` (`t in [0..1]`) returns `(Vector_pos, Vector_normal, Vector_up_tangent)`."""
        from mathutils import Vector

        def sweep_ribbon(mat, h_scale, off_n, thickness):
            before = set(self.bm.faces)
            rings = []
            for i in range(segs + 1):
                t = i / segs
                p, n, u_up = fn_surface_norm(t)
                # Almond/crescent vertical taper: sleekly pointed tips, plump center!
                taper = math.sin(math.pi * t) ** 0.55
                hh = max(0.014, (half_h * h_scale) * taper)
                c_out = p + n * (off_n + thickness)
                c_in  = p + n * (off_n - 0.025)
                rings.append([
                    self.bm.verts.new(c_in  - u_up * hh),
                    self.bm.verts.new(c_out - u_up * (hh * 0.78)),
                    self.bm.verts.new(c_out + u_up * (hh * 0.78)),
                    self.bm.verts.new(c_in  + u_up * hh),
                ])
            for i in range(segs):
                r0, r1 = rings[i], rings[i + 1]
                for k in range(4):
                    kn = (k + 1) % 4
                    self.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
            self.bm.faces.new(list(reversed(rings[0])))
            self.bm.faces.new(rings[-1])
            self._finish_new_faces(before, mat, smooth=True)

    def add_curved_crescent_lamp(self, fn_surface_norm, mat_bezel, mat_lens, segs=8, half_h=0.11, bezel_pad=0.045, depth=0.045, mat_housing=None):
        """Sleek continuous flush-recessed high-contrast curved almond/crescent headlamp strip hugging a curved dome!
        Includes outer silver bezel + recessed dark charcoal housing + 3 distinct bright LED crystal beads!"""
        from mathutils import Vector

        def sweep_ribbon(mat, h_scale, off_n, thickness, t_lo=0.0, t_hi=1.0, n_seg=segs):
            before = set(self.bm.faces)
            rings = []
            for i in range(n_seg + 1):
                u = i / n_seg
                t = t_lo + (t_hi - t_lo) * u
                p, n, u_up = fn_surface_norm(t)
                taper = math.sin(math.pi * u) ** 0.55
                hh = max(0.012, (half_h * h_scale) * taper)
                c_out = p + n * (off_n + thickness)
                c_in  = p + n * (off_n - 0.020)
                rings.append([
                    self.bm.verts.new(c_in  - u_up * hh),
                    self.bm.verts.new(c_out - u_up * (hh * 0.78)),
                    self.bm.verts.new(c_out + u_up * (hh * 0.78)),
                    self.bm.verts.new(c_in  + u_up * hh),
                ])
            for i in range(n_seg):
                r0, r1 = rings[i], rings[i + 1]
                for k in range(4):
                    kn = (k + 1) % 4
                    self.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
            self.bm.faces.new(list(reversed(rings[0])))
            self.bm.faces.new(rings[-1])
            self._finish_new_faces(before, mat, smooth=True)

        # 1. Sleek outer brushed-silver rim
        sweep_ribbon(mat_bezel, 1.0 + bezel_pad / max(0.02, half_h), 0.008, depth * 0.65)
        # 2. High-contrast dark recessed inner lamp pocket (eliminates pale white-on-white washout!)
        if mat_housing is not None:
            sweep_ribbon(mat_housing, 0.84, 0.016, depth * 0.88)
            # 3 crisp glowing crystal LED segments nestled cleanly inside the dark crescent channel!
            for (t0, t1) in ((0.10, 0.34), (0.38, 0.62), (0.66, 0.90)):
                sweep_ribbon(mat_lens, 0.56, 0.024, depth * 1.08, t_lo=t0, t_hi=t1, n_seg=4)
        else:
            sweep_ribbon(mat_lens, 0.74, 0.018, depth * 1.10)

    def add_unified_banded_egg(self, stations, z_pink_top, z_belt_top, mat_pink, mat_belt, mat_white, n_ring=48, dome_front=0.32, dome_rear=0.28, belt_proud=0.022):
        """Build ONE continuous, unbroken, zero-pinch multi-material egg hull (`pink` lower valance +
        LASER-STRAIGHT proud `chrome` wraparound belt + `white` upper dome) using exact `bisect_plane` cuts!
        Mathematically eliminates BOTH double-chin pinching AND shark-tooth material stair-stepping!"""
        import bmesh
        from mathutils import Vector
        n_ring = n_ring if (n_ring % 2 == 0) else (n_ring + 1)
        mi_p, mi_b, mi_w = self._mi(mat_pink), self._mi(mat_belt), self._mi(mat_white)
        before_faces = set(self.bm.faces)
        before_verts = set(self.bm.verts)

        def make_ring(y, rx, zc, rz, pt, pb):
            ring = []
            for k in range(n_ring):
                ang = 2.0 * math.pi * k / n_ring
                lx, lz = _superellipse_pt(ang, max(0.02, rx), max(0.02, rz), pt, pb)
                ring.append(self.bm.verts.new(Vector((lx, y, zc + lz))))
            return ring

        rings = []
        y0, rx0, zb0, zt0, pt0, pb0 = stations[0]
        zc0, rz0 = 0.5 * (zb0 + zt0), max(0.02, 0.5 * (zt0 - zb0))
        for a_deg in (72.0, 50.0, 26.0):
            ar = math.radians(a_deg)
            rings.append(make_ring(y0 - dome_front * math.sin(ar), rx0 * math.cos(ar), zc0, rz0 * math.cos(ar), pt0, pb0))
        for (y, rx, zb, zt, pt, pb) in stations:
            rings.append(make_ring(y, rx, 0.5 * (zb + zt), max(0.02, 0.5 * (zt - zb)), pt, pb))
        y1, rx1, zb1, zt1, pt1, pb1 = stations[-1]
        zc1, rz1 = 0.5 * (zb1 + zt1), max(0.02, 0.5 * (zt1 - zb1))
        for a_deg in (26.0, 50.0, 72.0):
            ar = math.radians(a_deg)
            rings.append(make_ring(y1 + dome_rear * math.sin(ar), rx1 * math.cos(ar), zc1, rz1 * math.cos(ar), pt1, pb1))

        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for k in range(n_ring):
                kn = (k + 1) % n_ring
                f = self.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
                f.smooth = True

        _cap_even_ring(self.bm, rings[0],  mi_w, smooth=True, flip=True)
        _cap_even_ring(self.bm, rings[-1], mi_w, smooth=True, flip=False)

        # Slice EXACT horizontal planes at `z_pink_top` and `z_belt_top` -> 100% LASER-STRAIGHT belt seams (ZERO zigzag!)
        for z_cut in (z_pink_top, z_belt_top):
            egg_fs = [f for f in self.bm.faces if f not in before_faces]
            egg_es = list({e for f in egg_fs for e in f.edges})
            egg_vs = list({v for f in egg_fs for v in f.verts})
            bmesh.ops.bisect_plane(
                self.bm,
                geom=egg_vs + egg_es + egg_fs,
                plane_co=(0.0, 0.0, z_cut),
                plane_no=(0.0, 0.0, 1.0),
                clear_inner=False,
                clear_outer=False,
            )

        # Assign exact materials by face centroid Z & flare ONLY interior chrome-belt vertices subtly outward!
        for f in self.bm.faces:
            if f not in before_faces:
                z_mid = sum(v.co.z for v in f.verts) / len(f.verts)
                f.material_index = mi_p if z_mid < z_pink_top else (mi_b if z_mid <= z_belt_top else mi_w)
                f.smooth = True
        if belt_proud > 0.0:
            for v in self.bm.verts:
                if v not in before_verts and (z_pink_top - 0.002) <= v.co.z <= (z_belt_top + 0.002):
                    r_xy = math.hypot(v.co.x, v.co.y)
                    if r_xy > 0.1:
                        v.co.x += (v.co.x / r_xy) * belt_proud
                        v.co.y += (v.co.y / r_xy) * (belt_proud * 0.65)

    def add_conformal_shell_patch(self, fn_pos_norm, nu, nv, offset_in, offset_out, mat):
        """Extrude a watertight curved solid shell strictly outside a parametric surface `fn_pos_norm(u, v) -> (pos, norm)`!
        Guarantees 0% grazing sawtooth clipping & razor-clean beveled edges for conformal windshields & cheek trims!"""
        before = set(self.bm.faces)
        g_in, g_out = [], []
        for iv in range(nv + 1):
            fv = iv / nv
            ri, ro = [], []
            for iu in range(nu + 1):
                fu = iu / nu
                p, n = fn_pos_norm(fu, fv)
                ri.append(self.bm.verts.new(p + n * offset_in))
                ro.append(self.bm.verts.new(p + n * offset_out))
            g_in.append(ri)
            g_out.append(ro)
        for iv in range(nv):
            for iu in range(nu):
                self.bm.faces.new([g_out[iv][iu], g_out[iv][iu + 1], g_out[iv + 1][iu + 1], g_out[iv + 1][iu]])
                self.bm.faces.new([g_in[iv][iu + 1], g_in[iv][iu], g_in[iv + 1][iu], g_in[iv + 1][iu + 1]])
        for iu in range(nu):
            self.bm.faces.new([g_in[0][iu], g_in[0][iu + 1], g_out[0][iu + 1], g_out[0][iu]])
            self.bm.faces.new([g_out[nv][iu], g_out[nv][iu + 1], g_in[nv][iu + 1], g_in[nv][iu]])
        for iv in range(nv):
            self.bm.faces.new([g_out[iv][0], g_out[iv + 1][0], g_in[iv + 1][0], g_in[iv][0]])
            self.bm.faces.new([g_in[iv][nu], g_in[iv + 1][nu], g_out[iv + 1][nu], g_out[iv][nu]])
        self._finish_new_faces(before, mat, smooth=True)

    def add_rounded_pill(self, width, depth, height, loc, mat, segs_u=24, segs_v=10, rot_deg=(0.0, 0.0, 0.0), p_x=3.2, p_y=2.2, p_z=2.2):
        """Seamless smooth-domed horizontal oval-stadium capsule/pill with ZERO-PINCH quad-strip pole caps!"""
        from mathutils import Euler, Matrix, Vector
        segs_u = segs_u if (segs_u % 2 == 0) else (segs_u + 1)
        before = set(self.bm.faces)
        mi = self._mi(mat)
        M = Matrix.Translation(Vector(loc)) @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        rx, ry, rz = width * 0.5, depth * 0.5, height * 0.5
        rings = []
        for iv in range(1, segs_v):
            phi = -0.5 * math.pi + math.pi * iv / segs_v
            cphi, sphi = math.cos(phi), math.sin(phi)
            z = math.copysign(abs(sphi) ** (2.0 / p_z), sphi) * rz
            rad_s = abs(cphi) ** (2.0 / p_z)
            ring = []
            for iu in range(segs_u):
                th = 2.0 * math.pi * iu / segs_u
                cth, sth = math.cos(th), math.sin(th)
                x = math.copysign(abs(cth) ** (2.0 / p_x), cth) * rx * rad_s
                y = math.copysign(abs(sth) ** (2.0 / p_y), sth) * ry * rad_s
                ring.append(self.bm.verts.new(M @ Vector((x, y, z))))
            rings.append(ring)
        for iv in range(len(rings) - 1):
            r0, r1 = rings[iv], rings[iv + 1]
            for iu in range(segs_u):
                iun = (iu + 1) % segs_u
                self.bm.faces.new([r0[iu], r0[iun], r1[iun], r1[iu]])
        self._finish_new_faces(before, mat, smooth=True)
        _cap_even_ring(self.bm, rings[0], mi, smooth=True, flip=True)
        _cap_even_ring(self.bm, rings[-1], mi, smooth=True, flip=False)

    def add_curved_decal(self, fn_xyz, mat_decal, uv_box, nu=6, nv=6):
        """Project a crisp `nu x nv` mesh decal directly onto ANY curved 3D loft surface `fn_xyz(u, v)` (`u,v in [0,1]`)!
        Eliminates flat-card poking or center-sinking on domed noses, doors & rounded cab roofs!"""
        from mathutils import Vector
        u0, v0, u1, v1 = uv_box
        mi = self._mi(mat_decal)
        grid = []
        for iv in range(nv + 1):
            fv = iv / nv
            row = []
            for iu in range(nu + 1):
                fu = iu / nu
                row.append(self.bm.verts.new(Vector(fn_xyz(fu, fv))))
            grid.append(row)
        for iv in range(nv):
            fv0, fv1 = iv / nv, (iv + 1) / nv
            for iu in range(nu):
                fu0, fu1 = iu / nu, (iu + 1) / nu
                f = self.bm.faces.new([grid[iv][iu], grid[iv][iu + 1], grid[iv + 1][iu + 1], grid[iv + 1][iu]])
                f.material_index = mi
                f.smooth = True
                uvs_q = [
                    (u0 + (u1 - u0) * fu0, v0 + (v1 - v0) * fv0),
                    (u0 + (u1 - u0) * fu1, v0 + (v1 - v0) * fv0),
                    (u0 + (u1 - u0) * fu1, v0 + (v1 - v0) * fv1),
                    (u0 + (u1 - u0) * fu0, v0 + (v1 - v0) * fv1),
                ]
                for lp, uv in zip(f.loops, uvs_q):
                    lp[self.uv].uv = uv

    def add_cyl(self, radius, depth, loc, mat, rot_deg=(0.0, 0.0, 0.0), segs=22, r2=None, smooth_side=True):
        import bmesh
        from mathutils import Euler, Matrix, Vector
        before = set(self.bm.faces)
        res = bmesh.ops.create_cone(
            self.bm, cap_ends=True, cap_tris=False, segments=segs,
            radius1=radius, radius2=(radius if r2 is None else r2), depth=depth,
        )
        M = Matrix.Translation(Vector(loc)) @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(self.bm, matrix=M, verts=res["verts"])
        mi = self._mi(mat)
        for f in self.bm.faces:
            if f not in before:
                f.material_index = mi
                f.smooth = (smooth_side and len(f.verts) == 4)

    def add_hollow_ring(self, r_outer, r_inner, height, loc, mat, segs=32, rot_deg=(0.0, 0.0, 0.0)):
        from mathutils import Euler, Matrix, Vector
        M = Matrix.Translation(Vector(loc)) @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        hz = height * 0.5
        ob, ot, ib, it = [], [], [], []
        for k in range(segs):
            a = 2.0 * math.pi * k / segs
            ca, sa = math.cos(a), math.sin(a)
            ob.append(self.bm.verts.new(M @ Vector((ca * r_outer, sa * r_outer, -hz))))
            ot.append(self.bm.verts.new(M @ Vector((ca * r_outer, sa * r_outer, +hz))))
            ib.append(self.bm.verts.new(M @ Vector((ca * r_inner, sa * r_inner, -hz))))
            it.append(self.bm.verts.new(M @ Vector((ca * r_inner, sa * r_inner, +hz))))
        mi = self._mi(mat)
        for k in range(segs):
            kn = (k + 1) % segs
            f1 = self.bm.faces.new([ob[k], ob[kn], ot[kn], ot[k]]); f1.material_index = mi; f1.smooth = True
            f2 = self.bm.faces.new([ib[kn], ib[k], it[k], it[kn]]); f2.material_index = mi; f2.smooth = True
            f3 = self.bm.faces.new([ot[k], ot[kn], it[kn], it[k]]); f3.material_index = mi; f3.smooth = False
            f4 = self.bm.faces.new([ib[k], ib[kn], ob[kn], ob[k]]); f4.material_index = mi; f4.smooth = False

    def add_wheel_arch_fender(self, side_x, y_center, z_axle, r_wheel, width_x, mat_outer, mat_inner, segs=18, thick=0.22, clearance=0.20, lip_bevel=True):
        """Plump smooth-lipped automotive wheel-arch eyebrow flare (>=0.20m clearance, Z >= 0.30m strictly!)."""
        from mathutils import Vector
        sx = 1.0 if side_x > 0 else -1.0
        r_in = r_wheel + clearance
        r_out = r_in + thick
        r_mid = r_in + thick * 0.55
        x_in = side_x - sx * (width_x * 0.52)
        x_out_edge = side_x + sx * (width_x * 0.40)
        x_out_peak = side_x + sx * (width_x * 0.48)
        mi_o = self._mi(mat_outer)
        ri_in, ri_out, rm_out, ro_out, ro_in = [], [], [], [], []
        for k in range(segs + 1):
            ang = math.radians(12.0 + 156.0 * k / segs)
            cy = y_center - math.cos(ang) * r_in
            cz = max(0.32, z_axle + math.sin(ang) * r_in)
            my = y_center - math.cos(ang) * r_mid
            mz = max(0.32, z_axle + math.sin(ang) * r_mid)
            oy = y_center - math.cos(ang) * r_out
            oz = max(0.32, z_axle + math.sin(ang) * r_out)
            ri_in.append(self.bm.verts.new(Vector((x_in, cy, cz))))
            ri_out.append(self.bm.verts.new(Vector((x_out_edge, cy, cz))))
            rm_out.append(self.bm.verts.new(Vector((x_out_peak if lip_bevel else x_out_edge, my, mz))))
            ro_out.append(self.bm.verts.new(Vector((x_out_edge, oy, oz))))
            ro_in.append(self.bm.verts.new(Vector((x_in, oy, oz))))
        for k in range(segs):
            if sx > 0:
                qs = [
                    ([ro_in[k], ro_in[k+1], ro_out[k+1], ro_out[k]], True),
                    ([ro_out[k], ro_out[k+1], rm_out[k+1], rm_out[k]], True),
                    ([rm_out[k], rm_out[k+1], ri_out[k+1], ri_out[k]], True),
                    ([ri_out[k], ri_out[k+1], ri_in[k+1], ri_in[k]], True),
                    ([ro_in[k], ri_in[k], ri_in[k+1], ro_in[k+1]], False),
                ]
            else:
                qs = [
                    ([ro_out[k], ro_out[k+1], ro_in[k+1], ro_in[k]], True),
                    ([rm_out[k], rm_out[k+1], ro_out[k+1], ro_out[k]], True),
                    ([ri_out[k], ri_out[k+1], rm_out[k+1], rm_out[k]], True),
                    ([ri_in[k], ri_in[k+1], ri_out[k+1], ri_out[k]], True),
                    ([ri_in[k], ro_in[k], ro_in[k+1], ri_in[k+1]], False),
                ]
            for verts_q, sm in qs:
                f = self.bm.faces.new(verts_q)
                f.material_index = mi_o; f.smooth = sm
        for end_vs in (
            [ri_in[0], ri_out[0], rm_out[0], ro_out[0], ro_in[0]],
            [ri_out[-1], ri_in[-1], ro_in[-1], ro_out[-1], rm_out[-1]],
        ):
            ef = self.bm.faces.new(end_vs)
            ef.material_index = mi_o; ef.smooth = False
        self.add_cyl(r_in * 0.66, 0.14, (x_in, y_center, z_axle + 0.16), mat_inner, rot_deg=(0.0, 90.0, 0.0), segs=18, smooth_side=False)

    def add_bezel_lamp(self, w, h, d, loc, mat_bezel, mat_lens, rot_deg=(0.0, 0.0, 0.0), facing="-Y"):
        self.add_rounded_box((w + 0.14, d, h + 0.12), loc, mat_bezel, rot_deg=rot_deg, bevel=0.04, segs=2)
        off = -d * 0.42 if facing == "-Y" else (+d * 0.42 if facing == "+Y" else 0.0)
        self.add_rounded_box((w, d * 0.36, h), (loc[0], loc[1] + off, loc[2]), mat_lens, rot_deg=rot_deg, bevel=0.03, segs=2)

    def add_round_headlight(self, radius, depth, loc, mat_bezel, mat_lens, facing="-Y"):
        self.add_cyl(radius * 1.18, depth, loc, mat_bezel, rot_deg=(90.0, 0.0, 0.0), segs=20)
        off = -depth * 0.45 if facing == "-Y" else (+depth * 0.45 if facing == "+Y" else 0.0)
        self.add_cyl(radius * 0.90, depth * 0.32, (loc[0], loc[1] + off, loc[2]), mat_lens, rot_deg=(90.0, 0.0, 0.0), segs=18)

    def add_patolamp_bar(self, width, depth, height, loc, mat_base, mat_left, mat_right, mat_center=None):
        x, y, z = loc
        self.add_rounded_box((width * 1.02, depth * 1.04, height * 0.22), (x, y, z - height * 0.39), mat_base, bevel=0.04, segs=2)
        if mat_center is not None:
            side_w = width * 0.38
            self.add_tapered_prism(side_w, side_w * 0.82, depth, depth * 0.72, height * 0.84, (x - width * 0.30, y, z + height * 0.10), mat_left, bevel=0.12, segs=3, smooth=True)
            self.add_tapered_prism(side_w, side_w * 0.82, depth, depth * 0.72, height * 0.84, (x + width * 0.30, y, z + height * 0.10), mat_right, bevel=0.12, segs=3, smooth=True)
            self.add_tapered_prism(width * 0.24, width * 0.20, depth * 0.92, depth * 0.76, height * 0.78, (x, y, z + height * 0.08), mat_center, bevel=0.08, segs=2, smooth=True)
        else:
            self.add_tapered_prism(width, width * 0.86, depth, depth * 0.72, height * 0.86, (x, y, z + height * 0.10), mat_left, bevel=0.14, segs=3, smooth=True)
            self.add_box((0.14, depth * 0.96, height * 0.80), (x, y, z + height * 0.08), mat_base, bevel=0.02)

    def add_axle_suspension(self, x_span, y_pos, z_pos, radius, mat_steel, mat_chassis, mat_caliper):
        self.add_cyl(radius, x_span, (0.0, y_pos, z_pos), mat_steel, rot_deg=(0.0, 90.0, 0.0), segs=12)
        self.add_cyl(radius * 1.50, 0.90, (0.0, y_pos, z_pos), mat_chassis, rot_deg=(0.0, 90.0, 0.0), segs=12)
        for sx in (-1.0, +1.0):
            self.add_cyl(radius * 0.50, 1.00, (sx * (x_span * 0.36), y_pos, z_pos + 0.42), mat_chassis, rot_deg=(0.0, sx * -24.0, 0.0), segs=8)
            self.add_box((0.24, radius * 1.7, radius * 1.5), (sx * (x_span * 0.44), y_pos - 0.15, z_pos + 0.22), mat_caliper, bevel=0.04)

    def add_decal(self, w, h, loc, normal_axis, mat_decal, uv_box, rot_deg=(0.0, 0.0, 0.0)):
        from mathutils import Euler, Matrix, Vector
        u0, v0, u1, v1 = uv_box
        hw, hh = w * 0.5, h * 0.5
        if normal_axis == "+Z":
            pts = [(-hw, -hh, 0), (+hw, -hh, 0), (+hw, +hh, 0), (-hw, +hh, 0)]
        elif normal_axis == "-Y":
            pts = [(-hw, 0, -hh), (+hw, 0, -hh), (+hw, 0, +hh), (-hw, 0, +hh)]
        elif normal_axis == "+Y":
            pts = [(+hw, 0, -hh), (-hw, 0, -hh), (-hw, 0, +hh), (+hw, 0, +hh)]
        elif normal_axis == "+X":
            pts = [(0, -hw, -hh), (0, +hw, -hh), (0, +hw, +hh), (0, -hw, +hh)]
        else:  # "-X"
            pts = [(0, +hw, -hh), (0, -hw, -hh), (0, -hw, +hh), (0, +hw, +hh)]
        M = Matrix.Translation(Vector(loc)) @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        vs = [self.bm.verts.new(M @ Vector(p)) for p in pts]
        f = self.bm.faces.new(vs)
        f.material_index = self._mi(mat_decal)
        f.smooth = False
        for lp, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
            lp[self.uv].uv = uv

    def to_mesh_obj(self, name, parent_obj, col, split_sharp_deg=44.0):
        import bpy, bmesh
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        # Auto-split edges sharper than 44° so smooth curved automotive surfaces stay liquid-gloss
        # while hard panel creases stay razor sharp natively inside glTF 2.0 & Godot 4.8 Vulkan!
        if split_sharp_deg > 0.0:
            thr = math.radians(split_sharp_deg)
            sharp_edges = [
                e for e in self.bm.edges
                if len(e.link_faces) == 2 and (e.link_faces[0].smooth or e.link_faces[1].smooth)
                and e.calc_face_angle(0.0) > thr
            ]
            if sharp_edges:
                bmesh.ops.split_edges(self.bm, edges=sharp_edges)
        me = bpy.data.meshes.new(name + "_Mesh")
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mat_list:
            me.materials.append(m)
        me.update()
        obj = bpy.data.objects.new(name, me)
        col.objects.link(obj)
        obj.parent = parent_obj
        return obj


# ==============================================================================
# PASS 5 CANONICAL LATHE-REVOLUTION WHEEL BUILDER (EXACT TOEI RIMS, Z_min == 0.0000m!)
# ==============================================================================
def _add_lathed_tire(bm, radius, width, segs, mat_idx, rounded=False):
    from mathutils import Vector
    hw = width * 0.5
    r_bead = radius * (0.58 if not rounded else 0.50)
    r_sh = radius * (0.83 if rounded else 0.90)
    r_cr = radius
    r_gr = radius * 0.970

    if rounded:
        # PatSignaler plump crowned spherical balloon tire carcass (sits slightly below blocky 3D waffle lugs -> exact R!)
        r_cr = radius * 0.968
        r_gr = radius * 0.946
        prof = [
            (-hw * 0.92, r_bead),
            (-hw * 1.00, r_bead + (r_sh - r_bead) * 0.54),
            (-hw * 0.96, r_sh),
            (-hw * 0.82, radius * 0.938),
            (-hw * 0.62, r_cr * 0.992),
            (-hw * 0.54, r_gr),
            (-hw * 0.46, r_cr * 0.996),
            (-hw * 0.22, r_cr),
            (-hw * 0.16, r_gr),
            (-hw * 0.10, r_cr),
            (+hw * 0.10, r_cr),
            (+hw * 0.16, r_gr),
            (+hw * 0.22, r_cr),
            (+hw * 0.46, r_cr * 0.996),
            (+hw * 0.54, r_gr),
            (+hw * 0.62, r_cr * 0.992),
            (+hw * 0.82, radius * 0.938),
            (+hw * 0.96, r_sh),
            (+hw * 1.00, r_bead + (r_sh - r_bead) * 0.54),
            (+hw * 0.92, r_bead),
        ]
    else:
        prof = [
            (-hw * 0.96, r_bead),
            (-hw * 1.00, r_sh),
            (-hw * 0.86, r_cr),
            (-hw * 0.38, r_cr),
            (-hw * 0.32, r_gr),
            (-hw * 0.26, r_cr),
            (+hw * 0.26, r_cr),
            (+hw * 0.32, r_gr),
            (+hw * 0.38, r_cr),
            (+hw * 0.86, r_cr),
            (+hw * 1.00, r_sh),
            (+hw * 0.96, r_bead),
        ]

    rings = []
    for (px, pr) in prof:
        ring = []
        for k in range(segs):
            a = 2.0 * math.pi * k / segs
            ring.append(bm.verts.new(Vector((px, math.cos(a) * pr, math.sin(a) * pr))))
        rings.append(ring)

    n_p = len(prof)
    for i in range(n_p - 1):
        is_sidewall = (i == 0 or i == n_p - 2)
        for k in range(segs):
            kn = (k + 1) % segs
            f = bm.faces.new([rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k]])
            f.material_index = mat_idx
            f.smooth = not is_sidewall


def build_styled_wheel(name, radius, width, loc, parent_obj, mats, col, style="racing", steer=False):
    """Build 5 canon-accurate Toei DekaMachine wheels centered strictly at `(0,0,0)` spin axis (`Z_min == 0.0000m`)!
    Upgraded Pass 5 styles:
      - 'truck' (#03 PatRailer): fat rounded barrel tire + STRONGLY CONVEX DOMED brushed-silver dish hubcap
        with flat raised center boss & 4 evenly spaced (90°) dark circular/oval holes (`TSD-PatTrailer.png` exact!)
      - 'swat'  (#04 PatArmor):  wide rounded-shoulder tire + sleek concave brushed-silver metallic disc rim (`TSD-PatArmor.png`!)
      - 'dome'  (#05 PatSignaler): gigantic crowned balloon tire + MASSIVE CONVEX HEMISPHERICAL satin-black dome (~84% dia)
        with 4 evenly spaced (90°) radial pill grooves & 2-tier metallic satin-silver stepped center boss (`TSD-PatSigner.png`!)
    """
    import bpy, bmesh
    from mathutils import Matrix, Vector

    attach_parent = parent_obj
    if steer:
        st_name = name.replace("Wheel_", "Steer_")
        st_empty = bpy.data.objects.new(st_name, None)
        st_empty.location = Vector(loc)
        st_empty.parent = parent_obj
        col.objects.link(st_empty)
        attach_parent = st_empty
        wheel_loc = Vector((0.0, 0.0, 0.0))
    else:
        wheel_loc = Vector(loc)

    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    # 0=tire, 1=chrome(silver alloy), 2=chassis(dark well), 3=gunmetal, 4=steel(brushed silver), 5=black_gloss(satin black dome)
    mat_list = [mats["tire"], mats["chrome"], mats["chassis"], mats["gunmetal"], mats["steel"], mats["black_gloss"]]

    def add_x_cyl(r1, r2, dep, x_off, mi, segs=24, smooth_s=True):
        before = set(bm.faces)
        res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=dep)
        bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector((x_off, 0.0, 0.0))) @ Matrix.Rotation(math.radians(90.0), 4, "Y"), verts=res["verts"])
        for f in bm.faces:
            if f not in before:
                f.material_index = mi
                f.smooth = (smooth_s and len(f.verts) == 4)

    def add_lathed_dome_cap(r_base, x_base, x_peak, sx, mi, segs=28, rings_n=6):
        """Build a silky smooth convex hemispherical dome cap on wheel side `sx` with ZERO star-pole pinch!"""
        segs = segs if (segs % 2 == 0) else (segs + 1)
        rings = []
        for ir in range(rings_n):
            t = ir / (rings_n - 1)  # 0 at rim base -> 1 near apex
            ang = t * (math.pi * 0.44)
            r_cur = r_base * math.cos(ang)
            x_cur = x_base + sx * (x_peak - abs(x_base)) * math.sin(ang)
            ring = []
            for k in range(segs):
                a = 2.0 * math.pi * k / segs
                ring.append(bm.verts.new(Vector((x_cur, math.cos(a) * r_cur, math.sin(a) * r_cur))))
            rings.append(ring)
        for ir in range(rings_n - 1):
            r0, r1 = rings[ir], rings[ir + 1]
            for k in range(segs):
                kn = (k + 1) % segs
                vs = [r0[k], r0[kn], r1[kn], r1[k]] if sx > 0 else [r0[kn], r0[k], r1[k], r1[kn]]
                f = bm.faces.new(vs); f.material_index = mi; f.smooth = True
        _cap_even_ring(bm, rings[-1], mi, smooth=True, flip=(sx < 0))

    lathe_segs = 28 if style == "truck" else (32 if style == "dome" else 28)
    _add_lathed_tire(bm, radius, width, segs=lathe_segs, mat_idx=0, rounded=(style == "dome"))

    rim_r = radius * (0.76 if style == "dome" else (0.62 if style == "truck" else 0.60))
    hw = width * 0.5
    add_x_cyl(rim_r * 0.94, rim_r * 0.94, width * 0.56, 0.0, 2, segs=24, smooth_s=True)

    if style == "dome":
        # DM05 PatSignaler ICONIC OFF-ROAD WAFFLE-TREAD BALLOON TIRE (`Z_min == 0.0000m` strictly!)
        # 24 circumferential blocky waffle lugs in 3 staggered rows hugging exact radius `radius`!
        n_lugs = 24
        lug_arc = (2.0 * math.pi * radius / n_lugs) * 0.62
        row_specs = [
            (0.0,        hw * 0.42, radius * 1.000, 0.0),
            (-hw * 0.56, hw * 0.36, radius * 0.986, 0.5),
            (+hw * 0.56, hw * 0.36, radius * 0.986, 0.5),
        ]
        for rx_off, rw_x, r_lug_out, phase in row_specs:
            lug_h = r_lug_out * 0.056
            r_mid = r_lug_out - lug_h * 0.5
            for k in range(n_lugs):
                ang = 2.0 * math.pi * (k + phase) / n_lugs
                before = set(bm.faces)
                r_lg = bmesh.ops.create_cube(bm, size=1.0)
                M_lg = (
                    Matrix.Translation(Vector((rx_off, math.cos(ang) * r_mid, math.sin(ang) * r_mid)))
                    @ Matrix.Rotation(ang, 4, "X")
                    @ Matrix.Diagonal((rw_x, lug_h, lug_arc, 1.0))
                )
                bmesh.ops.transform(bm, matrix=M_lg, verts=r_lg["verts"])
                for f in bm.faces:
                    if f not in before:
                        f.material_index = 0; f.smooth = False

        # MASSIVE PROUDLY BULGING CONVEX HEMISPHERICAL GLOSSY-BLACK DOME ON OUTBOARD FACE ONLY (`0` inboard body BVH overlap!)
        out_sx = +1.0 if loc[0] >= 0.0 else -1.0
        in_sx = -out_sx
        # Clean flush inboard brake-drum hubcap strictly inside tire envelope (`|x|<=hw*0.92` -> 0 BVH overlap!)
        add_x_cyl(radius * 0.62, radius * 0.58, 0.14, in_sx * (hw * 0.78), 2, segs=24, smooth_s=True)
        # Proudly bulging convex glossy-black hemisphere on OUTBOARD side (`+0.28m` proud!) + 4 recessed dimples + 2-tier silver stud!
        add_lathed_dome_cap(radius * 0.73, out_sx * (hw * 0.76), hw * 1.38, out_sx, 5, segs=32, rings_n=8)
        for k in range(4):
            ang = math.radians(k * 90.0 + 45.0)
            before = set(bm.faces)
            r_sl = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=radius * 0.088, radius2=radius * 0.072, depth=0.07)
            M_sl = (
                Matrix.Translation(Vector((out_sx * (hw * 1.16), math.cos(ang) * radius * 0.44, math.sin(ang) * radius * 0.44)))
                @ Matrix.Rotation(ang, 4, "X")
                @ Matrix.Rotation(out_sx * math.radians(28.0), 4, "Y")
                @ Matrix.Diagonal((1.0, 2.05, 0.80, 1.0))
                @ Matrix.Rotation(math.radians(90.0), 4, "Y")
            )
            bmesh.ops.transform(bm, matrix=M_sl, verts=r_sl["verts"])
            for f in bm.faces:
                if f not in before:
                    f.material_index = 2; f.smooth = False
        add_x_cyl(radius * 0.25, radius * 0.22, 0.16, out_sx * (hw * 1.34), 4, segs=24, smooth_s=True)
        add_x_cyl(radius * 0.14, radius * 0.13, 0.18, out_sx * (hw * 1.40), 1, segs=20, smooth_s=True)

    elif style == "truck":
        # DM03 PatRailer ICONIC STRONGLY CONVEX DOMED BRUSHED-SILVER DISH HUBCAP + 4 EVENLY SPACED (90°) DARK HOLES + CENTER BOSS!
        add_x_cyl(rim_r * 1.02, rim_r * 1.02, width * 0.86, 0.0, 4, segs=24, smooth_s=True)
        for sx in (-1.0, +1.0):
            add_lathed_dome_cap(rim_r * 0.98, sx * (hw * 0.74), hw * 1.04, sx, 1, segs=26, rings_n=5)
            # 4 evenly spaced (90°) recessed dark circular/oval cooling holes punched into the convex silver dome!
            for k in range(4):
                ang = math.radians(k * 90.0 + 45.0)
                before = set(bm.faces)
                rc = bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=rim_r * 0.17, radius2=rim_r * 0.15, depth=0.14)
                M_h = (
                    Matrix.Translation(Vector((sx * (hw * 0.92), math.cos(ang) * rim_r * 0.56, math.sin(ang) * rim_r * 0.56)))
                    @ Matrix.Rotation(math.radians(90.0), 4, "Y")
                )
                bmesh.ops.transform(bm, matrix=M_h, verts=rc["verts"])
                for f in bm.faces:
                    if f not in before:
                        f.material_index = 2; f.smooth = False
            # Flat-topped raised brushed-silver circular center boss (~29% rim dia!)
            add_x_cyl(rim_r * 0.30, rim_r * 0.28, 0.18, sx * (hw * 1.04), 4, segs=20, smooth_s=True)
            add_x_cyl(rim_r * 0.20, rim_r * 0.19, 0.14, sx * (hw * 1.09), 1, segs=18, smooth_s=True)

    elif style == "swat":
        # DM04 PatArmor clean slightly recessed CONCAVE BRUSHED-SILVER METALLIC DISC RIM (`TSD-PatArmor.png` exact!)
        add_x_cyl(rim_r * 1.04, rim_r * 1.04, width * 0.90, 0.0, 1, segs=26, smooth_s=True)
        add_x_cyl(rim_r * 0.86, rim_r * 0.86, width * 0.92, 0.0, 4, segs=26, smooth_s=True)
        for sx in (-1.0, +1.0):
            # Clean concave metallic disc + central machined hub + 6 subtle perimeter recess lugs
            r_in, r_out = (rim_r * 0.84, rim_r * 0.44) if sx > 0 else (rim_r * 0.44, rim_r * 0.84)
            add_x_cyl(r_in, r_out, width * 0.14, sx * (hw * 0.84), 4, segs=24, smooth_s=True)
            add_x_cyl(rim_r * 0.34, rim_r * 0.30, 0.16, sx * (hw * 0.88), 1, segs=18, smooth_s=True)
            add_x_cyl(rim_r * 0.18, rim_r * 0.16, 0.16, sx * (hw * 0.92), 3, segs=16, smooth_s=True)

    elif style == "aircraft":
        add_x_cyl(rim_r * 1.02, rim_r * 1.02, width * 0.92, 0.0, 1, segs=22, smooth_s=True)
        for sx in (-1.0, +1.0):
            add_x_cyl(rim_r * 0.78, rim_r * 0.78, 0.10, sx * (hw * 0.88), 4, segs=20, smooth_s=True)
            add_x_cyl(rim_r * 0.28, rim_r * 0.24, 0.18, sx * (hw * 0.92), 1, segs=14, smooth_s=True)
            for k in range(6):
                ang = 2.0 * math.pi * k / 6.0
                before = set(bm.faces)
                rc = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=rim_r * 0.08, radius2=rim_r * 0.08, depth=0.10)
                bmesh.ops.transform(
                    bm,
                    matrix=Matrix.Translation(Vector((sx * (hw * 0.91), math.cos(ang) * rim_r * 0.50, math.sin(ang) * rim_r * 0.50)))
                    @ Matrix.Rotation(math.radians(90.0), 4, "Y"),
                    verts=rc["verts"],
                )
                for f in bm.faces:
                    if f not in before:
                        f.material_index = 3; f.smooth = False

    else:  # 'racing' (DM01 PatStriker concave 5-spoke silver alloy + brake disc)
        add_x_cyl(rim_r * 1.04, rim_r * 1.04, width * 0.90, 0.0, 1, segs=26, smooth_s=True)
        add_x_cyl(rim_r * 0.86, rim_r * 0.86, width * 0.92, 0.0, 2, segs=24, smooth_s=True)
        add_x_cyl(rim_r * 0.72, rim_r * 0.72, width * 0.82, 0.0, 4, segs=22, smooth_s=True)
        for k in range(5):
            ang = 2.0 * math.pi * k / 5.0
            before = set(bm.faces)
            r_sp = bmesh.ops.create_cube(bm, size=1.0)
            M_sp = (
                Matrix.Translation(Vector((0.0, math.cos(ang) * rim_r * 0.48, math.sin(ang) * rim_r * 0.48)))
                @ Matrix.Rotation(ang, 4, "X")
                @ Matrix.Diagonal((width * 0.94, rim_r * 0.86, rim_r * 0.20, 1.0))
            )
            bmesh.ops.transform(bm, matrix=M_sp, verts=r_sp["verts"])
            for f in bm.faces:
                if f not in before:
                    f.material_index = 1; f.smooth = False
        add_x_cyl(rim_r * 0.30, rim_r * 0.26, width * 0.98, 0.0, 1, segs=18, smooth_s=True)
        add_x_cyl(rim_r * 0.16, rim_r * 0.14, width * 1.02, 0.0, 3, segs=14, smooth_s=True)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Auto-split sharp wheel creases (>42°) for crisp rims + buttery-smooth curved domes!
    thr = math.radians(42.0)
    sh = [e for e in bm.edges if len(e.link_faces) == 2 and (e.link_faces[0].smooth or e.link_faces[1].smooth) and e.calc_face_angle(0.0) > thr]
    if sh:
        bmesh.ops.split_edges(bm, edges=sh)

    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()
    for m in mat_list:
        me.materials.append(m)
    me.update()
    w_obj = bpy.data.objects.new(name, me)
    w_obj.location = wheel_loc
    w_obj.parent = attach_parent
    col.objects.link(w_obj)
    return w_obj


def build_vtol_rotor(name, radius, loc, parent_obj, mats, col):
    import bpy, bmesh
    from mathutils import Euler, Matrix, Vector

    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    mat_list = [mats["chrome"], mats["gunmetal"], mats["blue"]]

    def assign_new(before, mi, smooth=False):
        for f in bm.faces:
            if f not in before:
                f.material_index = mi
                f.smooth = smooth

    before = set(bm.faces)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=18, radius1=0.38, radius2=0.28, depth=0.30)
    assign_new(before, 0, smooth=True)

    before = set(bm.faces)
    for k in range(6):
        ang = 2.0 * math.pi * k / 6.0
        r_b = bmesh.ops.create_cube(bm, size=1.0)
        M = (
            Matrix.Rotation(ang, 4, "Z")
            @ Matrix.Translation(Vector((radius * 0.54, 0.0, 0.0)))
            @ Euler((math.radians(16.0), 0.0, 0.0), "XYZ").to_matrix().to_4x4()
            @ Matrix.Diagonal((radius * 0.88, 0.28, 0.05, 1.0))
        )
        bmesh.ops.transform(bm, matrix=M, verts=r_b["verts"])
    assign_new(before, 1, smooth=False)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()
    for m in mat_list:
        me.materials.append(m)
    me.update()
    r_obj = bpy.data.objects.new(name, me)
    r_obj.location = Vector(loc)
    r_obj.parent = parent_obj
    col.objects.link(r_obj)
    return r_obj


# ==============================================================================
# LEGACY WARS DELTA SQUAD MEGAZORD ISLAND EXTRACTOR
# ==============================================================================
def load_megazord_islands():
    import bpy
    bpy.ops.wm.open_mainfile(filepath=BLEND_SRC)
    src = bpy.data.objects["SM_DekarangerRobo_Body"]
    arm = bpy.data.objects.get("Armature_DekarangerRobo")
    if arm and arm.animation_data:
        arm.animation_data.action = None
        for tr in arm.animation_data.nla_tracks:
            tr.mute = True
    bpy.context.view_layer.update()

    me = src.data
    mat_body = me.materials[0]
    vg_map = {vg.index: vg.name for vg in src.vertex_groups}
    v_gn = {}
    for v in me.vertices:
        if v.groups:
            bg = max(v.groups, key=lambda g: g.weight)
            v_gn[v.index] = vg_map.get(bg.group, "NONE")
        else:
            v_gn[v.index] = "NONE"

    uv_layer = me.uv_layers.active
    verts_co = [v.co.copy() for v in me.vertices]
    polys_data = [([vi for vi in p.vertices], [uv_layer.data[li].uv.copy() for li in p.loop_indices]) for p in me.polygons]

    adj = [set() for _ in range(len(verts_co))]
    v_to_polys = [[] for _ in range(len(verts_co))]
    for pi, (v_ids, _) in enumerate(polys_data):
        for vi in v_ids:
            v_to_polys[vi].append(pi)
        n = len(v_ids)
        for k in range(n):
            a, b = v_ids[k], v_ids[(k + 1) % n]
            adj[a].add(b); adj[b].add(a)

    seen = [False] * len(verts_co)
    islands = []
    for vi in range(len(verts_co)):
        if seen[vi]:
            continue
        comp = []; st = [vi]; seen[vi] = True
        while st:
            cur = st.pop(); comp.append(cur)
            for nb in adj[cur]:
                if not seen[nb]:
                    seen[nb] = True; st.append(nb)
        poly_set = set()
        for cvi in comp:
            poly_set.update(v_to_polys[cvi])
        if not poly_set:
            continue
        pts = [verts_co[cvi] for cvi in comp]
        xs = [p.x for p in pts]; ys = [p.y for p in pts]; zs = [p.z for p in pts]
        g_counts = {}
        for cvi in comp:
            gn = v_gn[cvi]
            g_counts[gn] = g_counts.get(gn, 0) + 1
        dom_vg = max(g_counts.items(), key=lambda kv: kv[1])[0]
        islands.append({
            "id": len(islands), "verts": comp, "polys": sorted(poly_set), "nverts": len(comp), "dom_vg": dom_vg,
            "x0": min(xs), "x1": max(xs), "y0": min(ys), "y1": max(ys), "z0": min(zs), "z1": max(zs),
            "cx": 0.5 * (min(xs) + max(xs)), "cy": 0.5 * (min(ys) + max(ys)), "cz": 0.5 * (min(zs) + max(zs)),
        })
    return {"verts_co": verts_co, "polys_data": polys_data, "islands": islands, "mat_body": mat_body}


def build_ripped_hull(name, src_data, island_list, xform_fn, fit_spec, parent_obj, col):
    import bpy, bmesh
    from mathutils import Vector

    verts_co = src_data["verts_co"]
    polys_data = src_data["polys_data"]
    raw_polys = []
    for isl in island_list:
        for pi in isl["polys"]:
            v_ids, uvs = polys_data[pi]
            raw_polys.append(([xform_fn(verts_co[vi], isl) for vi in v_ids], uvs))

    all_pts = [p for pts, _ in raw_polys for p in pts]
    x0 = min(p.x for p in all_pts); x1 = max(p.x for p in all_pts)
    y0 = min(p.y for p in all_pts); y1 = max(p.y for p in all_pts)
    z0 = min(p.z for p in all_pts); z1 = max(p.z for p in all_pts)
    cx, cy = 0.5 * (x0 + x1), 0.5 * (y0 + y1)
    tw, tl, th, z_bot, y_off = fit_spec
    sx = tw / max(0.01, x1 - x0)
    sy = tl / max(0.01, y1 - y0)
    sz = th / max(0.01, z1 - z0)

    bm = bmesh.new()
    uv_lay = bm.loops.layers.uv.new("UVMap")
    for pts, uvs in raw_polys:
        npts = [Vector(((p.x - cx) * sx, (p.y - cy) * sy + y_off, z_bot + (p.z - z0) * sz)) for p in pts]
        bvs = [bm.verts.new(p) for p in npts]
        try:
            f = bm.faces.new(bvs)
            f.material_index = 0
            f.smooth = True
            for lp, uv in zip(f.loops, uvs):
                lp[uv_lay].uv = uv
        except ValueError:
            pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(src_data["mat_body"])
    me.update()
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    obj.parent = parent_obj
    return obj


def join_clean_body(body_name, hull_obj, cap_obj, parent_obj):
    import bpy
    bpy.ops.object.select_all(action="DESELECT")
    hull_obj.select_set(True)
    cap_obj.select_set(True)
    bpy.context.view_layer.objects.active = hull_obj
    bpy.ops.object.join()
    hull_obj.name = body_name
    hull_obj.data.name = body_name + "_Mesh"
    hull_obj.parent = parent_obj
    me = hull_obj.data
    old_mats = list(me.materials)
    used_mats = sorted({p.material_index for p in me.polygons if p.material_index < len(old_mats)})
    if len(used_mats) < len(old_mats):
        idx_map = {old_i: new_i for new_i, old_i in enumerate(used_mats)}
        new_mats = [old_mats[old_i] for old_i in used_mats]
        poly_new_idx = [idx_map.get(p.material_index, 0) for p in me.polygons]
        me.materials.clear()
        for m in new_mats:
            me.materials.append(m)
        for p, ni in zip(me.polygons, poly_new_idx):
            p.material_index = ni
    me.update()
    return hull_obj


if __name__ == "__main__":
    if "--gen-decals" in sys.argv:
        generate_hd_decal_atlas_2k()
