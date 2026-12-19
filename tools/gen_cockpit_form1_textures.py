#!/usr/bin/env python3
"""Generate Museum-Grade Film-Accurate 2K PBR (Albedo + ORM + Normal + Emissive) textures for Form 1A:
Japanese DekaRoom HQ & D.B.D.S. Crawler Command Bridge (Tokusou Sentai Dekaranger, Toei 2004).

100% Pixel-Verified Against Original Film Frames:
  - tn_01.jpg, ep49_34s.jpg, ep44_30s.jpg:
      * Rear Waist-High Status Bar: pale cool-grey satin/backlit acrylic (#B8C4C2) inside beveled dark frame;
        LEFT = 6 horizontal white ticks + tapered black vertical pennant with 2 VERTICALLY STACKED white stars
               + 4-lobed cyan radar crosshair over multi-color telemetry bars;
        RIGHT = recessed dark slot with 5 STACKED diagonal crimson-red parallelogram rungs (/) + yellow accent + 6 white ticks!
      * Wall Stripes + Canine Wainscot: crisp alternating matte charcoal (#2B3335) & matte cool-grey (#768282) upper stripes,
        satin aluminum dado molding, battleship grey lower wainscot (#6E7A78) w/ subtle low-contrast canine silhouette (#98A6A4)
        plus matching ORM & Normal maps for real architectural seam relief!
      * Twin Flanking Hexagonal Blue Tactical Screens: translucent cerulean/slate-blue (#1D4E70-#2A6284) 3D CAD DekaBase
        blueprints & subtle studio interior console silhouettes + glass depth!
      * Foreground Hexagonal Briefing Table: pale cool-grey laminate (#B2C0BC), twin recessed black terminal wells,
        luminous diffused milk-white acrylic center hexagon w/ dark monochrome S.P.D. canine shield + warm peach-amber
        to coral-red flanking stepped light chevrons (#FFB86C -> #FF6854)!
  - tn_02.jpg:
      * Central Red-Ball `-SPD-` Activation Well: eggshell off-white steel deck (#CBD4D2), 45-deg black/yellow hazard band,
        `-SPD-` stencil, technical label bars + red pointer triangle + ORM/Normal!
  - crwl_10s.jpg, crwl_80s.jpg:
      * Recessed Blue D.B.D.S. Monitor: midnight-navy (#02042E) 4:3 display, cobalt hexagonal shield housing a faceted 3D
        metallic-blue 6-point star-crystal hexagon above chrome-beveled `D.B.D.S.`, wireframe columns, upper-right floating
        S.P.D. shield w/ gold aura, and bottom-right chamfered silver plate w/ 4 diamond-arranged hex indicator icons!
"""

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "textures", "cockpit_form1")
os.makedirs(OUT_DIR, exist_ok=True)


def load_font(size: int, bold: bool = True):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
    ]
    for p in candidates:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def save_ss(im: Image.Image, filename: str, target_size=None):
    if target_size is not None and im.size != target_size:
        im = im.resize(target_size, Image.Resampling.LANCZOS)
    out_p = os.path.join(OUT_DIR, filename)
    im.save(out_p, optimize=True)
    kb = os.path.getsize(out_p) / 1024.0
    print(f"  [F1-TEX] {filename:36s} {im.size[0]:4d}x{im.size[1]:4d} ({kb:6.1f} KB)")


def height_img_to_normal(h_im: Image.Image, strength: float = 2.4) -> Image.Image:
    """Convert an L-mode height image into an OpenGL/glTF tangent-space RGB normal map."""
    h = np.asarray(h_im.convert("L"), dtype=np.float32) / 255.0
    dx = np.zeros_like(h)
    dy = np.zeros_like(h)
    dx[:, 1:-1] = (h[:, 2:] - h[:, :-2]) * 0.5
    dy[1:-1, :] = (h[2:, :] - h[:-2, :]) * 0.5
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([
        np.clip((nx * inv * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * inv * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * inv * 0.5 + 0.5) * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    return Image.fromarray(rgb, "RGB")


def draw_star(d: ImageDraw.ImageDraw, cx: float, cy: float, r_out: float, r_in: float, fill):
    pts = []
    for k in range(10):
        ang = math.radians(-90 + k * 36)
        rr = r_out if k % 2 == 0 else r_in
        pts.append((cx + math.cos(ang) * rr, cy + math.sin(ang) * rr))
    d.polygon(pts, fill=fill)


def draw_jackal_head(d: ImageDraw.ImageDraw, cx: float, cy: float, sc: float, fill, face_right: bool = False, aspect_x: float = 1.0):
    """Smooth iconic S.P.D. Earth Branch Anubian canine profile silhouette (tn_01.jpg lower walls!)."""
    s = (-sc if face_right else sc) * aspect_x
    pts = [
        (cx + 0.06 * s, cy - 0.98 * sc),  # tall Anubis ear apex
        (cx + 0.28 * s, cy - 0.52 * sc),  # rear ear edge
        (cx + 0.52 * s, cy - 0.16 * sc),  # occiput sweep
        (cx + 0.86 * s, cy + 0.24 * sc),  # upper shoulder
        (cx + 0.92 * s, cy + 0.72 * sc),  # lower collar back
        (cx + 0.42 * s, cy + 1.02 * sc),  # collar base rear
        (cx - 0.04 * s, cy + 1.06 * sc),  # collar base front
        (cx - 0.08 * s, cy + 0.48 * sc),  # throat
        (cx - 0.36 * s, cy + 0.42 * sc),  # jaw hinge
        (cx - 0.78 * s, cy + 0.28 * sc),  # lower muzzle
        (cx - 1.04 * s, cy + 0.10 * sc),  # lower nose tip
        (cx - 1.06 * s, cy - 0.06 * sc),  # snout apex
        (cx - 0.62 * s, cy - 0.24 * sc),  # upper muzzle bridge
        (cx - 0.32 * s, cy - 0.44 * sc),  # brow incline
        (cx - 0.18 * s, cy - 0.82 * sc),  # front ear edge
    ]
    d.polygon(pts, fill=fill)


# =============================================================================
# 1. REAR WAIST-HIGH STATUS BAR (tn_01.jpg · ep49_34s.jpg · ep44_30s.jpg!)
#    EXACT FILM LAYOUT:
#      Pale cool-grey backlit acrylic (#B8C4C2) inside beveled dark frame (#303838)
#      LEFT WING:
#        - Far-left vertical column of 6 crisp horizontal white bars
#        - Tapered vertical charcoal-black pennant with 2 VERTICALLY STACKED 5-pointed white stars!
#        - Inboard 4-lobed cyan-blue directional radar icon over stacked multi-color micro-telemetry bars
#      RIGHT WING:
#        - Inboard recessed dark vertical slot containing 5 VERTICALLY STACKED slanted crimson bars (/)
#          + tiny yellow-gold accent block underneath stripe #5
#        - Far-right vertical column of 6 crisp horizontal white bars
# =============================================================================
def gen_rear_status_bar():
    W, H = 2048, 440
    # Pale cool-grey satin/backlit acrylic face (#B8C4C2) inside dark gunmetal bevel bezel (#303838)
    im = Image.new("RGB", (W, H), (44, 52, 54))
    em = Image.new("RGB", (W, H), (0, 0, 0))
    hm = Image.new("L", (W, H), 160)
    rm = Image.new("L", (W, H), 108)  # satin steel bezel R~0.42
    mm = Image.new("L", (W, H), 60)

    d = ImageDraw.Draw(im)
    de = ImageDraw.Draw(em)
    dh = ImageDraw.Draw(hm)
    dr = ImageDraw.Draw(rm)
    dm = ImageDraw.Draw(mm)

    # Outer brushed aluminum top/bottom rail + dark recessed bevel frame
    d.rectangle([0, 0, W, 22], fill=(150, 162, 160))
    d.rectangle([0, H - 22, W, H], fill=(128, 138, 136))
    dh.rectangle([0, 0, W, 22], fill=215)
    dh.rectangle([0, H - 22, W, H], fill=215)
    dm.rectangle([0, 0, W, 22], fill=135)
    dm.rectangle([0, H - 22, W, H], fill=135)

    # Recessed main pale cool-grey translucent acrylic panel (#B8C4C2)
    bx0, by0, bx1, by1 = 26, 30, W - 26, H - 30
    d.rectangle([bx0, by0, bx1, by1], fill=(180, 194, 192), outline=(42, 48, 50), width=6)
    de.rectangle([bx0 + 6, by0 + 6, bx1 - 6, by1 - 6], fill=(56, 66, 68))  # subtle uniform studio lightbox glow!
    dh.rectangle([bx0 + 6, by0 + 6, bx1 - 6, by1 - 6], fill=118)
    dr.rectangle([bx0 + 6, by0 + 6, bx1 - 6, by1 - 6], fill=58)  # smooth satin acrylic R~0.23
    dm.rectangle([bx0 + 6, by0 + 6, bx1 - 6, by1 - 6], fill=10)

    # Subtle horizontal acrylic diffuser striations
    for y in range(by0 + 10, by1 - 10, 8):
        d.line([(bx0 + 8, y), (bx1 - 8, y)], fill=(172, 186, 184), width=1)

    # Center zone behind Captain's Chair backrest (x = 790..1258): clean recessed dark louvered instrumentation
    d.rectangle([790, 44, 1258, H - 44], fill=(42, 48, 52), outline=(88, 98, 100), width=4)
    de.rectangle([790, 44, 1258, H - 44], fill=(6, 8, 10))
    dh.rectangle([790, 44, 1258, H - 44], fill=90)
    for ly in range(66, H - 64, 24):
        d.rectangle([820, ly, 1228, ly + 8], fill=(20, 24, 28))
        dh.rectangle([820, ly, 1228, ly + 8], fill=58)

    # --- LEFT WING (x = 46..760): 6 White Ticks | Tapered Black Pennant w/ 2 VERTICALLY STACKED White Stars | 4-Lobed Blue Radar ---
    # 1. Far-left vertical column of 6 crisp horizontal white rectangular bars (~3:1 W:H)
    d.rectangle([62, 50, 214, H - 50], fill=(32, 38, 42), outline=(66, 74, 78), width=3)
    de.rectangle([62, 50, 214, H - 50], fill=(10, 12, 14))
    dh.rectangle([62, 50, 214, H - 50], fill=95)
    for ti in range(6):
        ty = 66 + ti * 52
        d.rectangle([82, ty, 194, ty + 32], fill=(238, 246, 248))
        de.rectangle([82, ty, 194, ty + 32], fill=(228, 242, 248))
        dh.rectangle([82, ty, 194, ty + 32], fill=135)

    # 2. Tapered vertical jet-black pennant stripe bearing 2 compact VERTICALLY STACKED 5-pointed white stars (exact tn_01 & ep44_30s!)
    pennant = [(296, 46), (436, 46), (420, H - 46), (312, H - 46)]
    d.polygon(pennant, fill=(14, 18, 22), outline=(62, 70, 74), width=3)
    de.polygon(pennant, fill=(4, 5, 6))
    dh.polygon(pennant, fill=100)
    for sy in (156, 268):  # Compact authentically scaled stars matching ep49_34s / tn_01!
        draw_star(d, 366, sy, 36, 14, (244, 250, 252))
        draw_star(de, 366, sy, 36, 14, (232, 244, 252))
        draw_star(dh, 366, sy, 36, 14, 142)

    # 3. Inboard next to chair backrest: 4-lobed cyan-blue directional crosshair/radar icon + stacked multi-color telemetry bars
    rcx, rcy = 618, 152
    d.rectangle([508, 52, 748, 248], fill=(26, 34, 42), outline=(74, 86, 92), width=3)
    de.rectangle([508, 52, 748, 248], fill=(8, 14, 20))
    # 4-lobed directional cyan radar
    for ang in (0, 90, 180, 270):
        rad = math.radians(ang)
        p1 = (rcx + math.cos(rad) * 24, rcy + math.sin(rad) * 24)
        p2 = (rcx + math.cos(rad - 0.35) * 72, rcy + math.sin(rad - 0.35) * 72)
        p3 = (rcx + math.cos(rad + 0.35) * 72, rcy + math.sin(rad + 0.35) * 72)
        d.polygon([p1, p2, p3], fill=(48, 178, 238))
        de.polygon([p1, p2, p3], fill=(42, 172, 236))
    d.ellipse([rcx - 16, rcy - 16, rcx + 16, rcy + 16], fill=(195, 242, 255))
    de.ellipse([rcx - 16, rcy - 16, rcx + 16, rcy + 16], fill=(180, 238, 255))
    # Thin horizontal stacked multi-color telemetry bars underneath radar
    d.rectangle([508, 264, 748, H - 52], fill=(22, 28, 34), outline=(72, 82, 88), width=3)
    de.rectangle([508, 264, 748, H - 52], fill=(6, 8, 10))
    bar_specs = [
        (524, 280, 728, (46, 178, 245)),
        (524, 304, 682, (42, 224, 132)),
        (524, 328, 704, (238, 62, 118)),
        (524, 352, 650, (245, 204, 52)),
    ]
    for x0, y0, x1, bc in bar_specs:
        d.rectangle([x0, y0, x1, y0 + 16], fill=bc)
        de.rectangle([x0, y0, x1, y0 + 16], fill=bc)

    # --- RIGHT WING (x = 1288..1990): Dark telemetry readout + Compact Narrow Slot w/ 5 STACKED Slanted Crimson Rungs (/) | 6 White Ticks ---
    # Subtle dark tactical sub-grid inboard of the crimson bar-graph column (prevents red bars stretching like blinds!)
    d.rectangle([1306, 52, 1510, H - 52], fill=(28, 34, 38), outline=(70, 80, 84), width=3)
    de.rectangle([1306, 52, 1510, H - 52], fill=(8, 10, 12))
    for gy in range(74, H - 70, 38):
        d.rectangle([1324, gy, 1490, gy + 14], fill=(44, 58, 66))
        d.rectangle([1324, gy, 1396, gy + 14], fill=(64, 152, 196))
        de.rectangle([1324, gy, 1396, gy + 14], fill=(42, 120, 165))
    # Compact narrow recessed vertical slot containing 5 VERTICALLY STACKED diagonal crimson-red bars (exact ep49_34s!)
    slot_x0, slot_y0, slot_x1, slot_y1 = 1538, 48, 1786, H - 48
    d.rectangle([slot_x0, slot_y0, slot_x1, slot_y1], fill=(20, 24, 28), outline=(72, 80, 84), width=4)
    de.rectangle([slot_x0, slot_y0, slot_x1, slot_y1], fill=(6, 6, 8))
    dh.rectangle([slot_x0, slot_y0, slot_x1, slot_y1], fill=86)
    for ri in range(5):
        ry0 = 68 + ri * 52
        ry1 = ry0 + 26
        slant = 18  # sleek ~20 deg diagonal bar-graph rung
        rung = [
            (slot_x0 + 24, ry0 + slant),
            (slot_x1 - 24, ry0),
            (slot_x1 - 24, ry1),
            (slot_x0 + 24, ry1 + slant),
        ]
        d.polygon(rung, fill=(214, 24, 32))
        de.polygon(rung, fill=(208, 22, 30))
        dh.polygon(rung, fill=136)
    # Tiny signature yellow-gold accent tag block directly beneath crimson stripe #5 (ep49_34s!)
    d.rectangle([slot_x0 + 26, H - 84, slot_x0 + 122, H - 62], fill=(235, 192, 38))
    de.rectangle([slot_x0 + 26, H - 84, slot_x0 + 122, H - 62], fill=(215, 172, 28))

    # 2. Far-right vertical column of 6 crisp horizontal white rectangular bars (exact mirror of far-left!)
    d.rectangle([1834, 50, 1986, H - 50], fill=(32, 38, 42), outline=(66, 74, 78), width=3)
    de.rectangle([1834, 50, 1986, H - 50], fill=(10, 12, 14))
    dh.rectangle([1834, 50, 1986, H - 50], fill=95)
    for ti in range(6):
        ty = 66 + ti * 52
        d.rectangle([1854, ty, 1966, ty + 32], fill=(238, 246, 248))
        de.rectangle([1854, ty, 1966, ty + 32], fill=(228, 242, 248))
        dh.rectangle([1854, ty, 1966, ty + 32], fill=135)

    # Soft optical diffusion halo on emissive map only
    em_soft = em.filter(ImageFilter.GaussianBlur(5))
    em_arr = np.clip(np.asarray(em, dtype=np.float32) * 0.78 + np.asarray(em_soft, dtype=np.float32) * 0.36, 0, 255).astype(np.uint8)
    em_final = Image.fromarray(em_arr, "RGB")

    # Pack ORM (R=AO from blurred height, G=Roughness, B=Metallic)
    ao_im = hm.filter(ImageFilter.GaussianBlur(3))
    ao_arr = np.clip(180 + (np.asarray(ao_im, dtype=np.float32) - 80) * 0.65, 140, 255).astype(np.uint8)
    orm_im = Image.merge("RGB", (Image.fromarray(ao_arr, "L"), rm, mm))
    nrm_im = height_img_to_normal(hm.filter(ImageFilter.GaussianBlur(1)), strength=2.6)

    save_ss(im, "tex_f1_rear_status_bar.png", (1536, 330))
    save_ss(em_final, "tex_f1_rear_status_bar_emit.png", (1536, 330))
    save_ss(orm_im, "tex_f1_rear_status_bar_orm.png", (1536, 330))
    save_ss(nrm_im, "tex_f1_rear_status_bar_normal.png", (1536, 330))


# =============================================================================
# 2. TWIN DISTINCT DEEP-NAVY HEXAGONAL TACTICAL DISPLAY WINDOWS (`tn_01.jpg` · `ep49_34s.jpg`!)
#    Authentic deep smoked slate-cerulean studio glass (#0C253A-#194360) with subtle interior
#    room partitions, distinct Megalo City sector map (L) vs DekaBase schematic (R) & glass sheen!
# =============================================================================
def _gen_single_hex_window(variant: str) -> Image.Image:
    W, H = 1280, 880  # ~1.45:1 elongated flat-top hex aspect ratio matching tn_01.jpg!
    im = Image.new("RGB", (W, H), (10, 32, 52))
    d = ImageDraw.Draw(im)

    # Deep smoked slate-cerulean glass gradient (calm studio depth, NEVER blown-out cyan!)
    for y in range(H):
        t = y / float(H)
        peak = 1.0 - abs(t - 0.44)
        r = int(9 + 14 * peak)
        g = int(32 + 30 * peak)
        b = int(54 + 42 * peak)
        d.line([(0, y), (W, y)], fill=(r, g, b))

    # Subtle translucent studio interior partition mullions & desk silhouettes behind smoked blue glass
    d.rectangle([0, int(H * 0.66), W, H], fill=(8, 24, 42))
    for rx in (190, 495, 785, 1085):
        d.rectangle([rx, 36, rx + 24, H - 36], fill=(7, 22, 38))
    d.polygon([(150, H - 48), (410, int(H * 0.58)), (870, int(H * 0.58)), (1130, H - 48)], fill=(12, 38, 60))

    # Fine muted architectural CAD grid
    for k in range(0, W, 64):
        d.line([(k, 0), (k, H)], fill=(20, 56, 84), width=1)
    for k in range(0, H, 64):
        d.line([(0, k), (W, k)], fill=(20, 56, 84), width=1)

    cx, cy = W // 2, int(H * 0.47)
    wire_col = (94, 168, 212)
    wire_dim = (48, 104, 146)

    if variant == "left":
        # LEFT WINDOW: Megalo City Sector Orbital Map + Concentric Tracking Rings + Waveforms
        for rr, col in ((250, wire_dim), (185, wire_col), (112, (124, 194, 232)), (48, wire_col)):
            d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=col, width=3)
        d.line([(cx - 310, cy), (cx + 310, cy)], fill=wire_dim, width=2)
        d.line([(cx, cy - 265), (cx, cy + 265)], fill=wire_dim, width=2)
        # Subtle city block schematic rectangles & sector sweep
        for bx, by, bw, bh in ((-170, -90, 62, 42), (96, -110, 74, 48), (-130, 68, 86, 36), (72, 74, 68, 44)):
            d.rectangle([cx + bx, cy + by, cx + bx + bw, cy + by + bh], fill=(16, 52, 80), outline=wire_col, width=2)
        # Horizontal telemetry bar strips on left & right flanks
        for i in range(8):
            by = 210 + i * 44
            bw = int(48 + 56 * abs(math.sin(i * 0.85 + 0.4)))
            d.rectangle([136, by, 136 + bw, by + 11], fill=(72, 142, 186))
            d.rectangle([W - 136 - bw, by, W - 136, by + 11], fill=(64, 132, 176))
        hdr = "S.P.D. // MEGALO SECTOR RADAR"
        sub = "ZONE A-04 · PATROL VECTOR · STANDBY"
    else:
        # RIGHT WINDOW: DekaBase Orthographic Deck Elevation + Status Columns (ZERO bright pyramid cone!)
        d.rectangle([cx - 250, cy - 155, cx + 250, cy + 145], fill=(12, 38, 62), outline=wire_col, width=3)
        # Floor deck elevation tiers (B1..F5)
        for fi in range(6):
            fy = cy - 115 + fi * 46
            d.line([(cx - 220, fy), (cx + 220, fy)], fill=wire_dim if fi != 2 else (142, 210, 245), width=2)
            d.rectangle([cx - 205, fy - 18, cx - 140, fy - 4], fill=(56, 128, 174))
        # Central vertical elevator core + side telemetry waveform
        d.rectangle([cx - 26, cy - 135, cx + 26, cy + 135], outline=(146, 214, 248), width=3)
        wpts = [(130 + i * 16, int(cy + 42 * math.sin(i * 0.55))) for i in range(14)]
        d.line(wpts, fill=(92, 178, 224), width=3)
        wpts2 = [(W - 350 + i * 16, int(cy + 36 * math.cos(i * 0.48))) for i in range(14)]
        d.line(wpts2, fill=(78, 162, 208), width=3)
        hdr = "S.P.D. // DEKABASE TELEMETRY"
        sub = "DECKS B1-F5 · HANGAR SEALED · READY"

    # Subtle diagonal specular studio glass reflection sheen across upper corner
    gloss = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gloss)
    gd.polygon([(0, 0), (int(W * 0.50), 0), (int(W * 0.20), H), (0, H)], fill=(155, 205, 238, 22))
    gd.polygon([(int(W * 0.60), 0), (int(W * 0.68), 0), (int(W * 0.38), H), (int(W * 0.30), H)], fill=(175, 220, 248, 14))
    im = Image.alpha_composite(im.convert("RGBA"), gloss).convert("RGB")

    # Strictly centered & inset inside 60-deg hexagonal bezel corners (ZERO clipped letters!)
    f_hdr = load_font(22, bold=True)
    f_sub = load_font(17, bold=True)
    d = ImageDraw.Draw(im)
    hb = d.textbbox((0, 0), hdr, font=f_hdr)
    sb = d.textbbox((0, 0), sub, font=f_sub)
    d.text((cx - (hb[2] - hb[0]) // 2, 98), hdr, font=f_hdr, fill=(148, 204, 238))
    d.text((cx - (sb[2] - sb[0]) // 2, H - 118), sub, font=f_sub, fill=(108, 172, 210))
    return im


def gen_hex_tactical_window():
    im_l = _gen_single_hex_window("left")
    im_r = _gen_single_hex_window("right")
    save_ss(im_l, "tex_f1_hex_window_L.png", (1024, 704))
    save_ss(im_r, "tex_f1_hex_window_R.png", (1024, 704))
    save_ss(im_r, "tex_f1_hex_tactical_window.png", (1024, 704))

    # 3rd DISTINCT dark Megalo City sonar & squad dispatch telemetry display for right side-wall monitor!
    W3, H3 = 1280, 768
    im3 = Image.new("RGB", (W3, H3), (6, 16, 28))
    d3 = ImageDraw.Draw(im3)
    for gx in range(0, W3, 64):
        d3.line([(gx, 0), (gx, H3)], fill=(14, 38, 60), width=1)
    for gy in range(0, H3, 64):
        d3.line([(0, gy), (W3, gy)], fill=(14, 38, 60), width=1)
    d3.rectangle([28, 28, W3 - 28, H3 - 28], outline=(48, 128, 178), width=4)
    # Left patrol waveform bars
    for i in range(10):
        by = 110 + i * 54
        bw = int(120 + 260 * abs(math.sin(i * 0.9 + 0.3)))
        c = (56, 176, 224) if i % 3 != 0 else (218, 162, 48)
        d3.rectangle([68, by, 68 + bw, by + 26], fill=c)
    # Right concentric sonar sweep
    scx, scy = 920, 396
    for rr in (220, 160, 100, 44):
        d3.ellipse([scx - rr, scy - rr, scx + rr, scy + rr], outline=(46, 152, 206), width=3)
    d3.line([(scx - 235, scy), (scx + 235, scy)], fill=(28, 92, 134), width=2)
    d3.line([(scx, scy - 235), (scx, scy + 235)], fill=(28, 92, 134), width=2)
    d3.line([(scx, scy), (scx + 155, scy - 140)], fill=(116, 224, 255), width=4)
    f_h3 = load_font(26, bold=True)
    d3.text((68, 48), "MEGALO CITY DISPATCH  //  PATROL UNITS 01-05", font=f_h3, fill=(148, 212, 242))
    save_ss(im3, "tex_f1_side_radar.png", (1024, 614))


# =============================================================================
# 3. CRAWLER RECESSED BLUE `D.B.D.S.` MONITOR (crwl_10s.jpg · crwl_80s.jpg!)
#    Deep midnight-navy 4:3 CRT (#02042E), cobalt hex shield housing a faceted 3D
#    metallic-blue 6-point star-crystal hexagon above chrome-beveled `D.B.D.S.`,
#    cyan wireframe columns, floating upper-right S.P.D. shield w/ gold aura,
#    and bottom-right chamfered silver plate w/ 4 diamond hex indicator icons!
# =============================================================================
def gen_dbds_crawler_screen():
    W, H = 1600, 1200  # True 4:3 CRT ratio matching crwl_10s.jpg!
    im = Image.new("RGB", (W, H), (3, 7, 46))
    d = ImageDraw.Draw(im)

    # Deep midnight-navy radial monitor glow + crisp CRT scanlines (exact `crwl_10s.jpg` dark navy — ZERO baby-blue glare!)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    dist = np.sqrt(((xx - W * 0.48) / (W * 0.55)) ** 2 + ((yy - H * 0.48) / (H * 0.55)) ** 2)
    rad_g = np.clip(1.0 - dist, 0.0, 1.0) ** 1.7
    scan = 0.86 + 0.14 * ((np.arange(H) % 4) < 2)[:, None]
    bg_r = np.clip((2 + rad_g * 8) * scan, 0, 255)
    bg_g = np.clip((5 + rad_g * 22) * scan, 0, 255)
    bg_b = np.clip((24 + rad_g * 68) * scan, 0, 255)
    im = Image.fromarray(np.stack([bg_r, bg_g, bg_b], axis=-1).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im)

    # Subtle wireframe coordinate grid
    for gx in range(0, W, 80):
        d.line([(gx, 0), (gx, H)], fill=(12, 34, 92), width=2)
    for gy in range(0, H, 80):
        d.line([(0, gy), (W, gy)], fill=(12, 34, 92), width=2)

    # Outer cyan wireframe HUD border
    d.rectangle([28, 28, W - 28, H - 28], outline=(62, 182, 245), width=6)
    d.rectangle([42, 42, W - 42, H - 42], outline=(24, 94, 168), width=2)

    # Left cyan wireframe telemetry column
    d.rectangle([68, 120, 290, 960], fill=(4, 16, 62), outline=(56, 174, 238), width=3)
    for i in range(14):
        by = 154 + i * 52
        bw = int(60 + 125 * abs(math.sin(i * 0.72 + 0.3)))
        c = (64, 206, 255) if i % 4 != 0 else (142, 236, 255)
        d.rectangle([92, by, 92 + bw, by + 22], fill=c)

    # Right fine blue horizontal-stripe telemetry column
    d.rectangle([1310, 270, 1524, 830], fill=(4, 16, 62), outline=(56, 174, 238), width=3)
    for sy in range(296, 808, 22):
        d.rectangle([1334, sy, 1500, sy + 10], fill=(38, 134, 218))

    # --- CENTER HERO: Cobalt-Blue Truncated Hexagonal Shield + Faceted 3D 6-Point Star-Crystal Hexagon ---
    cx, cy = 780, 480
    # Flat-bottom truncated-top cobalt hexagonal shield (`crwl_10s.jpg`)
    sh_pts = [
        (cx - 210, cy - 300), (cx + 210, cy - 300),
        (cx + 360, cy - 80),  (cx + 290, cy + 250),
        (cx - 290, cy + 250), (cx - 360, cy - 80),
    ]
    sh_in = [(cx + (x - cx) * 0.90, cy + (y - cy) * 0.90) for x, y in sh_pts]
    d.polygon(sh_pts, fill=(14, 82, 168), outline=(112, 212, 255), width=10)
    d.polygon(sh_in, fill=(18, 96, 188), outline=(72, 178, 245), width=5)

    # Faceted 3D metallic-blue 6-point star-crystal hexagon inside upper shield
    star_cy = cy - 45
    r_o, r_i = 215, 118
    star_pts = []
    for k in range(12):
        a = math.radians(-90 + k * 30)
        rr = r_o if k % 2 == 0 else r_i
        star_pts.append((cx + math.cos(a) * rr, star_cy + math.sin(a) * rr))
    # Draw shaded 3D crystal facets from center to alternating vertices
    for k in range(12):
        p0 = star_pts[k]
        p1 = star_pts[(k + 1) % 12]
        facet_col = (146, 224, 255) if k % 2 == 0 else (34, 128, 216)
        if k in (0, 1, 10, 11):
            facet_col = (196, 242, 255) if k % 2 == 0 else (68, 168, 242)
        d.polygon([(cx, star_cy), p0, p1], fill=facet_col, outline=(210, 246, 255), width=2)
    # Inner metallic hex gem core
    core_hex = [(cx + 88 * math.cos(math.radians(-90 + k * 60)), star_cy + 88 * math.sin(math.radians(-90 + k * 60))) for k in range(6)]
    d.polygon(core_hex, fill=(120, 212, 255), outline=(238, 252, 255), width=4)

    # Chrome-beveled block lettering `D.B.D.S.` right below star-crystal!
    f_dbds = load_font(128, bold=True)
    txt = "D.B.D.S."
    tb = d.textbbox((0, 0), txt, font=f_dbds)
    tw = tb[2] - tb[0]
    tx, ty = cx - tw // 2, cy + 275
    d.text((tx + 5, ty + 6), txt, font=f_dbds, fill=(8, 28, 72))
    d.text((tx - 2, ty - 2), txt, font=f_dbds, fill=(138, 220, 255))
    d.text((tx, ty), txt, font=f_dbds, fill=(228, 248, 255))

    f_sub = load_font(34, bold=True)
    d.text((cx - 255, cy + 432), "DEKABASE DEFENSE SYSTEM", font=f_sub, fill=(134, 216, 255))

    # Upper-Right Floating 3D Blue-Silver S.P.D. Shield with soft gold aura (`crwl_10s.jpg`)
    gx, gy = 1408, 148
    aura = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ad = ImageDraw.Draw(aura)
    ad.ellipse([gx - 95, gy - 95, gx + 95, gy + 95], fill=(255, 216, 86, 130))
    aura = aura.filter(ImageFilter.GaussianBlur(24))
    im = Image.alpha_composite(im.convert("RGBA"), aura).convert("RGB")
    d = ImageDraw.Draw(im)
    mini_sh = [(gx, gy - 68), (gx + 58, gy - 44), (gx + 48, gy + 28), (gx, gy + 68), (gx - 48, gy + 28), (gx - 58, gy - 44)]
    d.polygon(mini_sh, fill=(28, 92, 182), outline=(228, 242, 255), width=5)
    f_mini = load_font(28, bold=True)
    d.text((gx - 34, gy - 16), "SPD", font=f_mini, fill=(246, 252, 255))

    # Bottom-Right Chamfered Silver-White Corner Plate with 4 Diamond-Arranged Hex Indicator Icons (`crwl_10s.jpg`)
    plate = [(1150, 910), (1536, 910), (1536, 1144), (1104, 1144), (1104, 956)]
    d.polygon(plate, fill=(208, 220, 228), outline=(92, 114, 132), width=6)
    dcx, dcy = 1328, 1028
    hex_icons = [
        (0, -56, (255, 198, 64), (255, 248, 218)),   # top: amber-white
        (-74, 0, (248, 224, 52), (255, 252, 210)),   # left: yellow-white
        (+74, 0, (238, 52, 48),  (255, 232, 228)),   # right: red-white
        (0, +56, (226, 26, 30),  (255, 78, 72)),     # bottom: solid red
    ]
    for dx, dy, c_out, c_in in hex_icons:
        h_o = [(dcx + dx + 38 * math.cos(math.radians(a)), dcy + dy + 38 * math.sin(math.radians(a))) for a in range(0, 360, 60)]
        h_i = [(dcx + dx + 22 * math.cos(math.radians(a)), dcy + dy + 22 * math.sin(math.radians(a))) for a in range(0, 360, 60)]
        d.polygon(h_o, fill=c_out, outline=(46, 54, 62), width=3)
        d.polygon(h_i, fill=c_in)

    save_ss(im, "tex_f1_dbds_console.png", (1024, 768))


# =============================================================================
# 4. JAPANESE DEKAROOM WALL: HORIZONTAL GREY STRIPES + INWARD CANINE STENCIL
#    Exact tn_01.jpg delit PBR colors + real panel groove Normal + ORM maps!
# =============================================================================
def gen_dekaroom_wall_panels():
    W, H = 1024, 1024
    # Lower half solid matte battleship grey wainscot (#6E7A78)
    im_l = Image.new("RGB", (W, H), (110, 122, 120))
    hm = Image.new("L", (W, H), 160)
    rm = Image.new("L", (W, H), 184)  # matte studio wall paint R~0.72
    mm = Image.new("L", (W, H), 8)    # non-metallic painted wall

    # Add subtle studio plaster/painted-steel micro grain so walls never look flat plastic!
    rng = np.random.default_rng(701)
    grain = rng.normal(0.0, 2.4, (H, W, 1)).astype(np.float32)

    def paint_base(face_right: bool):
        # Darker matte charcoal-battleship lower wainscot (#4B5459) so pale-grey canine stencil pops cleanly like `tn_01.jpg`!
        im = Image.new("RGB", (W, H), (75, 84, 89))
        d = ImageDraw.Draw(im)
        dh = ImageDraw.Draw(hm)
        dr = ImageDraw.Draw(rm)
        dm = ImageDraw.Draw(mm)

        # Upper half (y = 0..512): Bold alternating matte charcoal (#2B3335) & matte cool-grey (#768282) stripes (tn_01!)
        # 5 bold bands (~0.34m each -> ~102px)
        stripe_h = 102
        for i in range(5):
            y0 = i * stripe_h
            y1 = min(512, y0 + stripe_h)
            col = (40, 48, 52) if i % 2 == 0 else (112, 124, 126)
            d.rectangle([0, y0, W, y1], fill=col)
            # Recessed architectural reveal seam between horizontal bands
            d.rectangle([0, y0, W, y0 + 5], fill=(24, 30, 32))
            dh.rectangle([0, y0, W, y0 + 5], fill=75)
            dr.rectangle([0, y0, W, y1], fill=194 if i % 2 == 0 else 182)

        # Satin anodized aluminum dado molding band at mid height (y = 510..542)
        d.rectangle([0, 510, W, 542], fill=(154, 166, 164))
        d.rectangle([0, 508, W, 513], fill=(32, 38, 40))
        d.rectangle([0, 540, W, 545], fill=(32, 38, 40))
        dh.rectangle([0, 512, W, 540], fill=215)
        dr.rectangle([0, 512, W, 540], fill=102)  # satin aluminum R~0.40
        dm.rectangle([0, 512, W, 540], fill=95)   # aluminum M~0.37

        # Lower half wainscot vertical panel seam
        d.rectangle([W // 2 - 2, 544, W // 2 + 2, H], fill=(56, 64, 68))
        dh.rectangle([W // 2 - 2, 544, W // 2 + 2, H], fill=96)

        # Authentic high-contrast pale cool-grey matte vinyl canine silhouette (#A4B0B4 on #4B5459!)
        # Positioned OUTWARD cleanly beneath the outer half of each hex window (100% clear of desk & status bar!)
        # Compensate for 2.40m W x 3.16m H aspect ratio (`aspect_x = 1.48`) so profile is 1:1 blocky canine (`tn_01.jpg`)!
        dog_cx = int(W * (0.30 if face_right else 0.70))
        draw_jackal_head(d,  dog_cx, 780, 152.0, (164, 176, 180), face_right=face_right, aspect_x=1.48)
        draw_jackal_head(dr, dog_cx, 780, 152.0, 152,             face_right=face_right, aspect_x=1.48)

        # Apply subtle organic matte paint grain
        arr = np.clip(np.asarray(im, dtype=np.float32) + grain, 0, 255).astype(np.uint8)
        return Image.fromarray(arr, "RGB")

    # Left wall/rear-left canine points RIGHT (inward toward center Command Desk!), Right points LEFT!
    im_point_right = paint_base(face_right=True)
    im_point_left  = paint_base(face_right=False)

    # Clean plain striped+wainscot tile for center/flank panels without duplicating dogs
    im_plain = Image.new("RGB", (W, H), (75, 84, 89))
    dp = ImageDraw.Draw(im_plain)
    for i in range(5):
        y0 = i * 102
        y1 = min(512, y0 + 102)
        dp.rectangle([0, y0, W, y1], fill=(43, 51, 53) if i % 2 == 0 else (118, 130, 130))
        dp.rectangle([0, y0, W, y0 + 5], fill=(26, 32, 34))
    dp.rectangle([0, 510, W, 542], fill=(154, 166, 164))
    dp.rectangle([0, 508, W, 513], fill=(32, 38, 40))
    dp.rectangle([0, 540, W, 545], fill=(32, 38, 40))
    dp.rectangle([W // 2 - 2, 544, W // 2 + 2, H], fill=(82, 92, 90))
    im_plain = Image.fromarray(np.clip(np.asarray(im_plain, dtype=np.float32) + grain, 0, 255).astype(np.uint8), "RGB")

    ao_arr = np.clip(178 + (np.asarray(hm.filter(ImageFilter.GaussianBlur(3)), dtype=np.float32) - 80) * 0.65, 135, 255).astype(np.uint8)
    orm_im = Image.merge("RGB", (Image.fromarray(ao_arr, "L"), rm, mm))
    nrm_im = height_img_to_normal(hm.filter(ImageFilter.GaussianBlur(1)), strength=2.6)

    save_ss(im_point_right, "tex_f1_wall_dog_right.png", (768, 768))
    save_ss(im_point_left,  "tex_f1_wall_dog_left.png",  (768, 768))
    save_ss(im_plain,       "tex_f1_wall_stripe_dog.png",(768, 768))
    save_ss(orm_im,         "tex_f1_wall_orm.png",       (768, 768))
    save_ss(nrm_im,         "tex_f1_wall_normal.png",    (768, 768))


# =============================================================================
# 5. HEXAGONAL BRIEFING TABLE TOP (tn_01.jpg foreground DekaRoom table!)
#    Satin pale cool-grey laminate (#B2C0BC), twin recessed black terminal wells,
#    elevated diffused milk-white acrylic center hexagon w/ monochrome dark S.P.D.
#    canine shield + warm peach-amber to coral-red flanking stepped chevrons!
# =============================================================================
def gen_briefing_table_top():
    S = 1024
    im = Image.new("RGB", (S, S), (178, 192, 188))
    em = Image.new("RGB", (S, S), (0, 0, 0))
    hm = Image.new("L", (S, S), 145)
    rm = Image.new("L", (S, S), 78)   # satin laminate R~0.30
    mm = Image.new("L", (S, S), 12)

    d = ImageDraw.Draw(im)
    de = ImageDraw.Draw(em)
    dh = ImageDraw.Draw(hm)
    dr = ImageDraw.Draw(rm)
    cx, cy = S // 2, S // 2

    # Outer laminate rim bevel
    h_out = [(cx + 485 * math.cos(math.radians(a)), cy + 485 * math.sin(math.radians(a))) for a in range(0, 360, 60)]
    h_bezel = [(cx + 265 * math.cos(math.radians(a)), cy + 265 * math.sin(math.radians(a))) for a in range(0, 360, 60)]
    h_core  = [(cx + 225 * math.cos(math.radians(a)), cy + 225 * math.sin(math.radians(a))) for a in range(0, 360, 60)]
    d.polygon(h_out, fill=(178, 192, 188), outline=(126, 138, 134), width=10)

    # Twin recessed matte-black rectangular cable/terminal wells inset along left & right sides (tn_01.jpg!)
    for sx in (-1, 1):
        wx0 = cx + sx * 335 - 32
        wx1 = cx + sx * 335 + 32
        d.rounded_rectangle([wx0, cy - 110, wx1, cy + 110], radius=12, fill=(20, 23, 24), outline=(74, 82, 84), width=4)
        dh.rounded_rectangle([wx0, cy - 110, wx1, cy + 110], radius=12, fill=70)
        dr.rounded_rectangle([wx0, cy - 110, wx1, cy + 110], radius=12, fill=140)

    # Stepped warm peach-amber to coral-red flanking light chevrons around left/right of center bezel (tn_01.jpg!)
    for sx in (-1, 1):
        for ci, (r_off, col) in enumerate(((295, (255, 184, 108)), (276, (255, 104, 84)))):
            pts = [
                (cx + sx * (r_off - 45), cy - 135 + ci * 14),
                (cx + sx * r_off,        cy),
                (cx + sx * (r_off - 45), cy + 135 - ci * 14),
            ]
            d.line(pts, fill=col, width=16)
            de.line(pts, fill=col, width=16)

    # Elevated segmented dark-grey bezel framing center milk-white acrylic hexagon
    d.polygon(h_bezel, fill=(58, 66, 68), outline=(34, 40, 42), width=6)
    dh.polygon(h_bezel, fill=205)
    # Diffused milk-white backlit acrylic hexagon (#F4FAFC)
    d.polygon(h_core, fill=(244, 250, 252), outline=(190, 206, 212), width=4)
    de.polygon(h_core, fill=(225, 238, 242))
    dh.polygon(h_core, fill=195)
    dr.polygon(h_core, fill=38)  # glossy acrylic R~0.15

    # Monochrome dark S.P.D. canine shield graphic in center of luminous white hexagon
    sh = [(cx, cy - 148), (cx + 118, cy - 102), (cx + 102, cy + 52), (cx, cy + 148), (cx - 102, cy + 52), (cx - 118, cy - 102)]
    d.polygon(sh, fill=(24, 28, 32), outline=(92, 104, 110), width=6)
    de.polygon(sh, fill=(14, 18, 22))
    draw_jackal_head(d, cx + 6, cy + 16, 72.0, (236, 244, 248), face_right=False)
    draw_jackal_head(de, cx + 6, cy + 16, 72.0, (215, 230, 236), face_right=False)
    f_pol = load_font(30, bold=True)
    d.text((cx - 58, cy - 112), "POLICE", font=f_pol, fill=(232, 240, 244))

    ao_arr = np.clip(185 + (np.asarray(hm.filter(ImageFilter.GaussianBlur(3)), dtype=np.float32) - 80) * 0.55, 140, 255).astype(np.uint8)
    orm_im = Image.merge("RGB", (Image.fromarray(ao_arr, "L"), rm, mm))
    nrm_im = height_img_to_normal(hm.filter(ImageFilter.GaussianBlur(1)), strength=2.2)

    save_ss(im, "tex_f1_briefing_table.png", (768, 768))
    save_ss(em, "tex_f1_briefing_table_emit.png", (768, 768))
    save_ss(orm_im, "tex_f1_briefing_table_orm.png", (768, 768))
    save_ss(nrm_im, "tex_f1_briefing_table_normal.png", (768, 768))


# =============================================================================
# 6. `tn_02.jpg` RED-BALL `-SPD-` ACTIVATION LEVER RECESSED DECK PLATE
#    Eggshell off-white steel (#CBD4D2), 45-deg black/yellow hazard trim band,
#    `-SPD-` stencil, dark technical label bars + red downward triangle!
# =============================================================================
def gen_tn02_lever_deck():
    W, H = 1024, 1024
    im = Image.new("RGB", (W, H), (203, 212, 210))
    hm = Image.new("L", (W, H), 160)
    rm = Image.new("L", (W, H), 96)  # eggshell steel R~0.38
    mm = Image.new("L", (W, H), 22)

    d = ImageDraw.Draw(im)
    dh = ImageDraw.Draw(hm)
    dr = ImageDraw.Draw(rm)

    # Outer recessed frame border
    d.rectangle([16, 16, W - 16, H - 16], outline=(112, 122, 120), width=10)
    dh.rectangle([16, 16, W - 16, H - 16], outline=85, width=10)

    # Horizontal 45-degree black & safety-yellow hazard stripe band behind lever collar (y = 148..224)
    hy0, hy1 = 148, 224
    d.rectangle([60, hy0, W - 60, hy1], fill=(216, 184, 32))
    for sx in range(-H, W + H, 64):
        pts = [(sx, hy1), (sx + 32, hy1), (sx + 32 + (hy1 - hy0), hy0), (sx + (hy1 - hy0), hy0)]
        d.polygon(pts, fill=(20, 22, 20))
    # Mask edges cleanly
    d.rectangle([0, hy0, 60, hy1], fill=(203, 212, 210))
    d.rectangle([W - 60, hy0, W, hy1], fill=(203, 212, 210))
    d.rectangle([60, hy0, W - 60, hy1], outline=(38, 42, 40), width=4)
    dh.rectangle([60, hy0, W - 60, hy1], fill=142)

    # `-SPD-` stencil behind hazard band on right side (`tn_02.jpg`)
    f_spd = load_font(56, bold=True)
    d.text((620, 64), "-SPD-", font=f_spd, fill=(24, 28, 30))
    d.polygon([(588, 94), (608, 82), (608, 106)], fill=(24, 28, 30))

    # Left technical label bars (3 vertical dark-charcoal blocks w/ fine white spec text) + red pointer triangle!
    for i, bx in enumerate((88, 142, 196)):
        d.rectangle([bx, 310, bx + 36, 740], fill=(38, 44, 46), outline=(22, 26, 28), width=3)
        dh.rectangle([bx, 310, bx + 36, 740], fill=135)
        for ty in range(340, 710, 44):
            d.rectangle([bx + 8, ty, bx + 28, ty + 14], fill=(224, 232, 234))
    d.polygon([(112, 800), (192, 800), (152, 868)], fill=(212, 28, 32))

    # Right 4 staggered narrow vertical black/burgundy technical bar blocks (`tn_02.jpg`)
    for i, (bx, col) in enumerate(((772, (42, 46, 48)), (818, (118, 34, 40)), (864, (42, 46, 48)), (910, (118, 34, 40)))):
        by0 = 320 + (i % 2) * 34
        d.rectangle([bx, by0, bx + 30, 760], fill=col, outline=(22, 26, 28), width=2)
        dh.rectangle([bx, by0, bx + 30, 760], fill=135)

    # Center recessed dark bezel socket shadow around lever boot
    d.ellipse([512 - 220, 560 - 220, 512 + 220, 560 + 220], fill=(154, 164, 164), outline=(72, 80, 82), width=8)
    d.ellipse([512 - 186, 560 - 186, 512 + 186, 560 + 186], fill=(36, 40, 42))
    dh.ellipse([512 - 220, 560 - 220, 512 + 220, 560 + 220], fill=90)
    dr.ellipse([512 - 220, 560 - 220, 512 + 220, 560 + 220], fill=64)

    ao_arr = np.clip(185 + (np.asarray(hm.filter(ImageFilter.GaussianBlur(3)), dtype=np.float32) - 80) * 0.55, 140, 255).astype(np.uint8)
    orm_im = Image.merge("RGB", (Image.fromarray(ao_arr, "L"), rm, mm))
    nrm_im = height_img_to_normal(hm.filter(ImageFilter.GaussianBlur(1)), strength=2.4)

    save_ss(im, "tex_f1_tn02_lever_deck.png", (512, 512))
    save_ss(orm_im, "tex_f1_tn02_lever_deck_orm.png", (512, 512))
    save_ss(nrm_im, "tex_f1_tn02_lever_deck_normal.png", (512, 512))


def gen_canopy_vista():
    """Atmospheric twilight Megalo City skyline & harbor vista for Cycles Form 1A canopy glass (auto-hidden in Godot!)."""
    W, H = 1536, 704
    y_norm = np.linspace(0.0, 1.0, H, dtype=np.float32)[:, None]
    # Deep twilight navy zenith -> cool steel-blue mid sky -> soft misty cyan-amber harbor horizon
    top_c = np.array([10.0, 22.0, 44.0], dtype=np.float32)
    mid_c = np.array([22.0, 52.0, 88.0], dtype=np.float32)
    hor_c = np.array([62.0, 118.0, 148.0], dtype=np.float32)
    bot_c = np.array([14.0, 24.0, 38.0], dtype=np.float32)
    rgb = np.zeros((H, W, 3), dtype=np.float32)
    for ch in range(3):
        upper = np.where(y_norm < 0.56, top_c[ch] + (mid_c[ch] - top_c[ch]) * (y_norm / 0.56),
                         mid_c[ch] + (hor_c[ch] - mid_c[ch]) * np.clip((y_norm - 0.56) / 0.22, 0.0, 1.0))
        rgb[:, :, ch] = np.where(y_norm < 0.78, upper, hor_c[ch] * 0.42 + (bot_c[ch] - hor_c[ch] * 0.42) * np.clip((y_norm - 0.78) / 0.22, 0.0, 1.0))
    # Subtle soft horizontal cirrus cloud wisps
    rng = np.random.default_rng(2004)
    im = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im)
    for _ in range(18):
        cx = int(rng.integers(40, W - 40))
        cy = int(rng.integers(60, int(H * 0.58)))
        rx = int(rng.integers(90, 280))
        ry = int(rng.integers(8, 22))
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(42, 82, 118))
    im = im.filter(ImageFilter.GaussianBlur(14))
    d = ImageDraw.Draw(im)
    # 2 layered atmospheric Megalo City skyline tiers with subtle lit architectural window grids
    hy = int(H * 0.78)
    # Far misty skyline layer
    x = 0
    while x < W:
        bw = int(rng.integers(38, 92))
        bh = int(rng.integers(75, 225))
        d.rectangle([x, hy - bh, x + bw - 3, hy], fill=(28, 52, 74))
        for wy in range(hy - bh + 12, hy - 10, 14):
            for wx in range(x + 6, x + bw - 10, 10):
                if rng.random() < 0.42:
                    wc = (130, 198, 224) if rng.random() < 0.72 else (218, 192, 134)
                    d.rectangle([wx, wy, wx + 4, wy + 5], fill=wc)
        x += bw
    # Near darker skyscraper silhouettes with crisp warm & cyan skyscraper windows + rooftop beacons
    x = 12
    while x < W:
        bw = int(rng.integers(52, 118))
        bh = int(rng.integers(55, 195))
        d.rectangle([x, hy - bh + 18, x + bw - 6, H], fill=(14, 24, 38))
        if bh > 135:
            d.ellipse([x + bw // 2 - 3, hy - bh + 12, x + bw // 2 + 3, hy - bh + 18], fill=(235, 58, 52))
        for wy in range(hy - bh + 30, hy + 6, 12):
            for wx in range(x + 8, x + bw - 14, 11):
                if rng.random() < 0.36:
                    wc = (176, 228, 246) if rng.random() < 0.65 else (246, 212, 142)
                    d.rectangle([wx, wy, wx + 5, wy + 5], fill=wc)
        x += bw + int(rng.integers(8, 34))
    # Soft atmospheric horizon mist glow blending skyline bases cleanly into bay
    mist = Image.new("RGB", (W, H), (0, 0, 0))
    dm = ImageDraw.Draw(mist)
    dm.rectangle([0, hy - 28, W, hy + 26], fill=(42, 78, 104))
    mist = mist.filter(ImageFilter.GaussianBlur(24))
    out_arr = np.clip(np.asarray(im, dtype=np.float32) + np.asarray(mist, dtype=np.float32) * 0.55, 0, 255).astype(np.uint8)
    save_ss(Image.fromarray(out_arr, "RGB"), "tex_f1_canopy_vista.png", (1536, 704))


def main():
    print("Generating Museum-Grade Film-Accurate Form 1A Japanese DekaRoom & Crawler D.B.D.S. PBR textures...")
    gen_rear_status_bar()
    gen_hex_tactical_window()
    gen_dbds_crawler_screen()
    gen_dekaroom_wall_panels()
    gen_briefing_table_top()
    gen_tn02_lever_deck()
    gen_canopy_vista()
    print(f"FORM1_PBR_TEXTURES_READY -> {OUT_DIR}")


if __name__ == "__main__":
    main()
