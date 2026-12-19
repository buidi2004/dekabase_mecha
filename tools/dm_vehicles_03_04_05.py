#!/usr/bin/env python3
"""Pass 5 HEAVY SOFT-BEVELED & SMOOTH-CURVED Film-Accurate Builders for:
  - DM03_PatRailer   (#03 Green  — Shinkansen-Aero Semi-Tractor + Soft-Beveled 2-Tier Armored Trailer + 10 Domed 4-Hole Wheels)
  - DM04_PatArmor    (#04 Yellow — Arrowhead V-Prow Rounded Wedge + Plump Beveled Yellow Sponsons + Giant 6-Louver Drums)
  - DM05_PatSignaler (#05 Pink   — 100% Compound-Curved Egg-Dome Micro-Car + Plump Ruby Pill Pod + 4 Gigantic Balloon Tires)
Sculpted directly from official 3K Toei studio cutouts (`TSD-PatTrailer.png`, `TSD-PatArmor.png`, `TSD-PatSigner.png`)
using multi-station superellipse lofting, 3-segment automotive bevels, seamless oval pill domes & surface-conforming curved decals!
"""
import math
import bpy
from mathutils import Vector
from dm_cad_kit import (
    AutoCADBuilder,
    _superellipse_pt,
    build_ripped_hull,
    build_styled_wheel,
    join_clean_body,
)


def _interp_station(stations, y):
    """Linearly interpolate superellipse `(rx, z_bot, z_top, p_top, p_bot)` at arbitrary `y` for surface-conforming decals."""
    if y <= stations[0][0]:
        return stations[0][1:]
    if y >= stations[-1][0]:
        return stations[-1][1:]
    for i in range(len(stations) - 1):
        y0 = stations[i][0]
        y1 = stations[i + 1][0]
        if y0 <= y <= y1:
            t = (y - y0) / max(1e-6, (y1 - y0))
            return tuple(stations[i][k] * (1.0 - t) + stations[i + 1][k] * t for k in range(1, 6))
    return stations[-1][1:]


def _top_dome_xyz(stations, x, y, offset_z=0.04):
    """Exact `(x, y, z)` on top crown of a superellipse loft with perpendicular offset `offset_z`."""
    rx, zb, zt, pt, _ = _interp_station(stations, y)
    zc = 0.5 * (zb + zt)
    rz = 0.5 * (zt - zb)
    nx = max(-0.98, min(0.98, x / max(0.05, rx)))
    # Superellipse top profile: |x/rx|^p + |z/rz|^p = 1
    z_rel = max(0.0, 1.0 - abs(nx) ** pt) ** (1.0 / pt)
    return (x, y, zc + rz * z_rel + offset_z)


def _side_dome_xyz(stations, sx, y, z, offset_x=0.04):
    """Exact `(x, y, z)` on side barrel (`sx = -1` or `+1`) of a superellipse loft with outward offset `offset_x`."""
    rx, zb, zt, pt, pb = _interp_station(stations, y)
    zc = 0.5 * (zb + zt)
    rz = max(0.05, 0.5 * (zt - zb))
    nz = max(-0.98, min(0.98, (z - zc) / rz))
    p = pt if nz >= 0.0 else pb
    x_rel = max(0.0, 1.0 - abs(nz) ** p) ** (1.0 / p)
    return (sx * (rx * x_rel + offset_x), y, z)


# ==============================================================================
# 1. DM03_PatRailer (#03 GREEN — SHINKANSEN-AERO TRACTOR + SOFT-BEVELED 2-TIER ARMORED TRAILER + 10 WHEELS)
# ==============================================================================
def build_dm03_patrailer(src_data, mats, uvs, col):
    root = bpy.data.objects.new("DM03_PatRailer", None)
    col.objects.link(root)

    sel = [isl for isl in src_data["islands"] if isl["dom_vg"] in ("Bone_Leg_Lower_R", "Bone_Foot_R")]
    cx_leg = 0.5 * (min(i["x0"] for i in sel) + max(i["x1"] for i in sel))

    def xform(p, isl):
        qx = p.x - cx_leg
        if isl["dom_vg"] == "Bone_Foot_R":
            return Vector((qx, p.y - 2.05, p.z + 0.10))
        return Vector((qx, (p.z - 4.00), (-p.y) + 2.70))

    # Separated Legacy Wars core safely tucked inside solid CAD tractor/trailer frame (0.000m bleed-through!)
    hull = build_ripped_hull(
        "DM03_PatRailer_Hull", src_data, sel, xform,
        fit_spec=(3.00, 10.20, 1.80, 1.78, 0.80), parent_obj=root, col=col,
    )

    cb = AutoCADBuilder(list(mats.values()))

    # 1. Heavy Semi-Truck Twin Steel Frame Rails, Ribbed Green Tractor Deck & Articulated Fifth-Wheel Hitch!
    for sx in (-1.0, +1.0):
        cb.add_rounded_box((0.48, 15.00, 0.58), (sx * 1.44, +0.10, 1.24), mats["chassis"], bevel=0.06, segs=2)
        # Exposed studded/ribbed emerald-green tractor frame deck & horizontal hydraulic hinge cylinder behind front fender!
        cb.add_rounded_box((0.52, 4.40, 0.48), (sx * 2.18, -1.85, 1.56), mats["green"], bevel=0.06, segs=2)
        cb.add_cyl(0.28, 1.35, (sx * 2.48, -4.12, 1.62), mats["green"], rot_deg=(90.0, 0.0, 0.0), segs=18)
        cb.add_cyl(0.18, 0.35, (sx * 2.48, -3.38, 1.62), mats["steel"], rot_deg=(90.0, 0.0, 0.0), segs=14)
        for ry in (-3.25, -2.55, -1.85, -1.15, -0.45):
            cb.add_cyl(0.10, 0.14, (sx * 2.46, ry, 1.62), mats["steel"], rot_deg=(0.0, 90.0, 0.0), segs=10)
    cb.add_rounded_box((4.40, 9.60, 0.62), (0.0, +3.10, 1.64), mats["chassis"], bevel=0.08, segs=2)
    cb.add_rounded_box((4.15, 2.55, 0.30), (0.0, -2.25, 1.62), mats["steel"], bevel=0.05, segs=2)
    cb.add_cyl(1.40, 0.38, (0.0, -2.15, 1.88), mats["gunmetal"], segs=24)

    # 2. ULTRA-SLEEK CURVED SHINKANSEN-STYLE AERO TRACTOR CAB (`TSD-PatTrailer.png`!)
    # Sculpted rounded emerald-green lower bumper & sweeping diagonal S-arc tractor lower body (`n_ring=32` smooth!)
    cab_green_st = [
        (-8.46, 2.02, 1.02, 1.56, 2.6, 2.4),
        (-8.22, 2.48, 0.96, 1.82, 3.2, 2.8),
        (-7.50, 2.66, 0.96, 2.02, 3.8, 3.2),
        (-6.20, 2.74, 0.98, 2.26, 4.0, 3.4),
        (-4.80, 2.74, 1.04, 2.74, 4.0, 3.4),
        (-3.55, 2.72, 1.12, 3.16, 4.0, 3.4),
    ]
    cb.add_superellipse_loft(cab_green_st, mats["green"], n_ring=32)

    # Glossy-black curved panoramic wraparound canopy sweeping smoothly around superellipse nose corners & up the S-arc!
    cab_glass_st = [
        (-8.26, 2.18, 1.80, 3.16, 2.8, 2.8),
        (-7.75, 2.54, 1.98, 3.46, 3.2, 3.2),
        (-6.50, 2.68, 2.22, 3.74, 3.4, 3.4),
        (-5.00, 2.70, 2.68, 3.92, 3.4, 3.4),
        (-3.55, 2.68, 3.12, 3.98, 3.4, 3.4),
    ]
    cb.add_superellipse_loft(cab_glass_st, mats["glass"], n_ring=32)

    # TWO CONTINUOUS CRISP METALLIC SILVER TRIM STRIPES hugging the curved superellipse canopy FLUSH (zero wing overhang!)
    cb.add_superellipse_loft([
        (-8.20, 2.08, 1.76, 1.88, 2.8, 2.8),
        (-7.68, 2.46, 1.94, 2.06, 3.2, 3.2),
        (-6.45, 2.66, 2.18, 2.30, 3.4, 3.4),
        (-4.95, 2.70, 2.64, 2.76, 3.4, 3.4),
        (-3.55, 2.69, 3.08, 3.20, 3.4, 3.4),
    ], mats["chrome"], n_ring=32)
    cb.add_superellipse_loft([
        (-7.72, 2.18, 3.42, 3.54, 3.0, 3.0),
        (-6.45, 2.42, 3.70, 3.82, 3.2, 3.2),
        (-5.00, 2.48, 3.88, 4.00, 3.2, 3.2),
        (-3.55, 2.48, 3.94, 4.06, 3.2, 3.2),
    ], mats["chrome"], n_ring=32)

    # Convex Arched Pearl-White Aero Cab Roof Dome (smooth lateral crown `p_top=2.4`!)
    cab_white_st = [
        (-7.92, 2.02, 3.40, 3.64, 2.4, 3.4),
        (-7.25, 2.32, 3.56, 4.06, 2.4, 3.4),
        (-6.10, 2.48, 3.78, 4.44, 2.4, 3.4),
        (-4.85, 2.50, 3.92, 4.64, 2.4, 3.4),
        (-3.55, 2.48, 3.98, 4.70, 2.4, 3.4),
    ]
    cb.add_superellipse_loft(cab_white_st, mats["white"], n_ring=32)

    # Surface-conforming curved `3` decal hugging the arched convex white cab nose roof!
    cb.add_curved_decal(
        lambda u, v: _top_dome_xyz(cab_white_st, (u - 0.5) * 1.48, -7.20 + v * 1.56, offset_z=0.045),
        mats["decal"], uvs["N3"], nu=6, nv=6,
    )
    # Twin small raised white forward-facing wedge nostril intakes flanking `3` on roof shoulders (`TSD-PatTrailer.png`)!
    for sx in (-1.0, +1.0):
        cb.add_tapered_prism(0.54, 0.42, 1.05, 0.72, 0.32, (sx * 1.48, -6.55, 4.18), mats["white"], y_shift_top=0.14, rot_deg=(+16.0, sx * 12.0, 0.0), bevel=0.06, segs=2, smooth=True)
        cb.add_box((0.36, 0.14, 0.16), (sx * 1.48, -7.06, 4.08), mats["chassis"], rot_deg=(+16.0, sx * 12.0, 0.0), bevel=0.02)
    # Sleek tapered center dorsal roof scoop with dark tinted intake vent & beveled brushed-silver cheeks (film #03 has NO cab patolamp!)
    cb.add_tapered_prism(1.26, 0.94, 2.15, 1.65, 0.42, (0.0, -4.65, 4.82), mats["white"], y_shift_top=0.18, bevel=0.08, segs=3, smooth=True)
    cb.add_tapered_prism(0.92, 0.74, 0.36, 0.24, 0.30, (0.0, -5.68, 4.80), mats["glass"], rot_deg=(-20.0, 0.0, 0.0), bevel=0.05, segs=2, smooth=True)
    for sx in (-1.0, +1.0):
        cb.add_rounded_box((0.14, 1.75, 0.32), (sx * 0.62, -4.60, 4.80), mats["steel"], bevel=0.03, segs=2)

    # Tall Subtly-Convex Vertical Central Radiator Grille (~45% nose width) with 9 REAL 3D Silver Horizontal Louvers!
    cb.add_rounded_box((2.18, 0.34, 1.98), (0.0, -8.22, 2.52), mats["chrome"], rot_deg=(-12.0, 0.0, 0.0), bevel=0.06, segs=2)
    cb.add_rounded_box((1.96, 0.26, 1.78), (0.0, -8.32, 2.52), mats["black_gloss"], rot_deg=(-12.0, 0.0, 0.0), bevel=0.04, segs=2)
    for k in range(9):
        lz = 1.78 + k * 0.185
        ly = -8.46 + (lz - 2.52) * math.tan(math.radians(12.0))
        cb.add_box((1.84, 0.10, 0.065), (0.0, ly, lz), mats["steel"], rot_deg=(-12.0, 0.0, 0.0), bevel=0.015)

    # 6 PROTRUDING UNDER-BUMPER CYLINDRICAL CHROME PROJECTOR HEADLAMP TUBES (`3 left + 3 right`, `TSD-PatTrailer.png`!)
    cb.add_rounded_box((2.20, 0.30, 0.32), (0.0, -8.40, 1.12), mats["steel"], bevel=0.05, segs=2)
    for sx in (-1.0, +1.0):
        for lx_off in (-0.36, 0.0, +0.36):
            tx = sx * 1.82 + lx_off
            cb.add_cyl(0.16, 0.44, (tx, -8.46, 1.04), mats["chrome"],    rot_deg=(90.0, 0.0, 0.0), segs=18)
            cb.add_cyl(0.11, 0.14, (tx, -8.68, 1.04), mats["headlight"], rot_deg=(90.0, 0.0, 0.0), segs=16)

    # 3. SOFTLY-BEVELED TWO-TIER ARMORED PEARL-WHITE & EMERALD-GREEN SEMI-TRAILER (`y=-1.75..+8.25`)
    # Forward gooseneck overhang (`y=-1.75..+1.15`, bottom Z=2.56 clearing tandem rear tractor wheels!)
    cb.add_rounded_box((5.46, 3.05, 2.74), (0.0, -0.25, 3.94), mats["white"], bevel=0.14, segs=3)
    # Angled chamfered belly transition from gooseneck down to full-depth main trailer (`y=+1.15..+8.25`)
    cb.add_tapered_prism(5.38, 5.44, 1.10, 1.65, 1.02, (0.0, +1.05, 2.12), mats["green"], y_shift_top=-0.25, bevel=0.10, segs=2, smooth=True)
    # Main soft-beveled armored trailer container (`y=+1.05..+8.25`, `Z=2.45..5.34m`)
    cb.add_rounded_box((5.48, 7.25, 2.90), (0.0, +4.65, 3.90), mats["white"], bevel=0.14, segs=3)
    # Soft-beveled upper roof crown & subtle central armor ridge
    cb.add_tapered_prism(5.20, 4.55, 9.55, 8.90, 0.34, (0.0, +3.25, 5.46), mats["white"], bevel=0.10, segs=3, smooth=True)
    cb.add_rounded_box((1.48, 6.20, 0.22), (0.0, +1.95, 5.66), mats["steel"], bevel=0.05, segs=2)

    for sx in (-1.0, +1.0):
        ax = "+X" if sx > 0 else "-X"
        # Forward gooseneck corner post, upper sunken panel groove & crisp gold/silver `POLICE` wolf shield!
        cb.add_rounded_box((0.14, 0.26, 2.55), (sx * 2.74, -1.60, 3.94), mats["white"], bevel=0.04, segs=2)
        cb.add_rounded_box((0.10, 1.85, 0.36), (sx * 2.74, -0.20, 4.88), mats["steel"], bevel=0.03, segs=2)
        cb.add_decal(1.48, 1.52, (sx * 2.77, -0.22, 3.84), ax, mats["decal"], uvs["POLICE_SHIELD"])
        # Vertical stepped pilaster pillar with fine horizontal tick notches separating overhang & main wall (`TSD-PatTrailer.png`)!
        cb.add_rounded_box((0.20, 0.34, 2.72), (sx * 2.76, +1.18, 3.92), mats["white"], bevel=0.04, segs=2)
        for tz in (2.88, 3.38, 3.88, 4.38, 4.88):
            cb.add_box((0.24, 0.18, 0.05), (sx * 2.78, +1.18, tz), mats["gunmetal"], bevel=0.01)
        # 7 evenly spaced vertical recessed roofline header grooves (`y=+4.20..+7.65`, `z=5.12`)
        for gy in [4.25 + k * 0.56 for k in range(7)]:
            cb.add_box((0.10, 0.18, 0.34), (sx * 2.75, gy, 5.10), mats["gunmetal"], bevel=0.015)
        # 3 BOLD DEEPLY RECESSED INVERTED-TRAPEZOID ARMOR POCKETS along upper-mid wall (`TSD-PatTrailer.png`!)
        for ty in (+2.55, +4.00, +5.45):
            cb.add_tapered_prism(0.16, 0.16, 0.92, 1.18, 0.60, (sx * 2.75, ty, 4.56), mats["steel"], bevel=0.03, segs=2, smooth=True)
            cb.add_tapered_prism(0.18, 0.18, 0.70, 0.96, 0.42, (sx * 2.77, ty, 4.56), mats["gunmetal"], bevel=0.02)
        # 3 tall vertical rounded-rectangle ribbed armor panels side-by-side (`y=+1.68..+2.52`, ahead of `S.P.D`!)
        for ry in (+1.68, +2.06, +2.44):
            cb.add_rounded_box((0.14, 0.26, 1.16), (sx * 2.76, ry, 3.38), mats["white"], bevel=0.04, segs=2)
            cb.add_box((0.16, 0.12, 0.96), (sx * 2.77, ry, 3.38), mats["steel"], bevel=0.015)
        # Crisp inset rectangular border + olive-gold `S.P.D` (`y=+4.55`) & bold blocky `3` (`y=+7.15`)!
        cb.add_decal(2.90, 0.98, (sx * 2.78, +4.58, 3.36), ax, mats["decal"], uvs["SPD_TRAILER"])
        cb.add_decal(1.22, 1.44, (sx * 2.78, +7.18, 3.66), ax, mats["decal"], uvs["N3"])
        # Soft-beveled emerald-green lower armored skirt with horizontal step moldings!
        cb.add_rounded_box((0.36, 7.18, 0.96), (sx * 2.70, +4.65, 2.02), mats["green"], bevel=0.08, segs=2)
        cb.add_rounded_box((0.14, 7.15, 0.12), (sx * 2.84, +4.65, 2.52), mats["steel"], bevel=0.02, segs=2)

    # 4. TWO-TIER SOFT-BEVELED TRANSLUCENT RUBY REAR ROOF AERO LIGHTBAR + CENTRAL WHITE/SILVER BRIDGE ARCH (`TSD-PatTrailer.png`!)
    cb.add_rounded_box((4.48, 3.05, 0.24), (0.0, +6.55, 5.56), mats["white"], bevel=0.06, segs=2)
    # Lower sloped forward ruby prism stepping up into taller, wider softly-beveled rear ruby prism dome!
    cb.add_tapered_prism(3.85, 3.35, 1.65, 1.25, 0.42, (0.0, +5.85, 5.82), mats["siren_red"], y_shift_top=0.18, bevel=0.10, segs=3, smooth=True)
    cb.add_tapered_prism(4.32, 3.85, 1.38, 1.02, 0.66, (0.0, +7.25, 5.96), mats["siren_red"], bevel=0.14, segs=3, smooth=True)
    # Sleek curved white/silver central bridge arch straddling rear beacon crown!
    cb.add_rounded_box((0.88, 0.36, 0.78), (0.0, +7.25, 5.98), mats["white"], bevel=0.08, segs=2)
    cb.add_rounded_box((0.96, 0.24, 0.18), (0.0, +7.25, 6.36), mats["chrome"], bevel=0.04, segs=2)

    # 5. Soft-Beveled Armored Double-Door Rear Cargo Ramp, Chrome Lock Bars & Ruby Taillights!
    cb.add_rounded_box((5.34, 0.48, 2.86), (0.0, +8.16, 3.88), mats["white"], bevel=0.08, segs=2)
    cb.add_box((0.10, 0.56, 2.70), (0.0, +8.20, 3.88), mats["chassis"], bevel=0.02)
    for sx in (-1.0, +1.0):
        cb.add_cyl(0.055, 2.55, (sx * 0.46, +8.44, 3.88), mats["chrome"], segs=10)
        cb.add_cyl(0.055, 2.55, (sx * 1.08, +8.44, 3.88), mats["chrome"], segs=10)
        for hz in (2.85, 3.88, 4.86):
            cb.add_rounded_box((0.24, 0.20, 0.14), (sx * 2.56, +8.40, hz), mats["gunmetal"], bevel=0.02, segs=2)
        cb.add_bezel_lamp(0.96, 0.38, 0.22, (sx * 1.88, +8.40, 1.82), mats["chassis"], mats["taillight"], facing="+Y")
        cb.add_rounded_box((0.34, 0.14, 0.34), (sx * 2.52, +8.44, 1.82), mats["amber"], bevel=0.03, segs=2)
    cb.add_rounded_box((5.46, 0.66, 0.84), (0.0, +8.18, 1.68), mats["green"], bevel=0.08, segs=2)
    cb.add_decal(2.50, 0.40, (0.0, +8.54, 1.62), "+Y", mats["decal"], uvs["HAZARD"])

    # 6. CANONICAL 5-AXLE (10-WHEEL!) HEAVY SEMI-TRUCK SUSPENSION & SOFT-LIPPED GREEN FENDERS (`TSD-PatTrailer.png`!)
    axle_ys = [-6.05, -2.55, -0.15, +3.35, +5.75]
    for sx in (-1.0, +1.0):
        # Sweeping green tandem arch bridges connecting tandem pairs smoothly!
        cb.add_rounded_box((0.92, 2.55, 0.28), (sx * 2.74, -1.35, 2.38), mats["green"], bevel=0.08, segs=2)
        cb.add_rounded_box((0.92, 2.55, 0.28), (sx * 2.74, +4.55, 2.38), mats["green"], bevel=0.08, segs=2)
        for ay in axle_ys:
            cb.add_wheel_arch_fender(sx * 2.76, ay, 1.08, 1.08, 0.96, mats["green"], mats["chassis"], segs=18, thick=0.20, clearance=0.18, lip_bevel=True)
    for ay in axle_ys:
        cb.add_axle_suspension(5.55, ay, 1.08, 0.24, mats["steel"], mats["chassis"], mats["caliper"])

    caps = cb.to_mesh_obj("DM03_PatRailer_Caps", root, col, split_sharp_deg=44.0)
    join_clean_body("DM03_PatRailer_Body", hull, caps, root)

    # 10 CANONICAL CONVEX-DOMED 4-HOLE BRUSHED-SILVER HEAVY TRUCK WHEELS (`Z_min == 0.0000m`!)
    wheel_tags = [("F", -6.05, True), ("M1", -2.55, False), ("M2", -0.15, False), ("R1", +3.35, False), ("R2", +5.75, False)]
    for tag, wy, is_st in wheel_tags:
        for sx, st in ((-1.0, "L"), (+1.0, "R")):
            build_styled_wheel(f"Wheel_{tag}{st}", 1.08, 0.88, (sx * 2.76, wy, 1.08), root, mats, col, style="truck", steer=is_st)
    return root


# ==============================================================================
# 2. DM04_PatArmor (#04 YELLOW — COMPACT TALL SWAT BULLDOG WEDGE, CHAMFERED ARMOR SPONSONS, TRUE C-JAW HEADLAMPS & 0 BVH!)
#    Matched 1:1 to `TSD-PatArmor.png`: ~7.84W x 10.30L x 6.68H m (L:W = 1.31, 0 pinchPoles, 0 sharpSmooth, 0 wheel BVH!)
# ==============================================================================
def _add_monolithic_sponson(cb, sx, y_f, y_r, y_w, r_cut, x_in, x_skirt_in, x_out, z_bot, z_top_f, z_top_r, mat_outer, mat_well, top_chamfer_x=0.38):
    """Build ONE monolithic chamfered-shoulder sloped armored yellow sponson with carved arched wheel well (`0 BVH overlap`!).
    Outer upper ridge slopes inward (`top_chamfer_x`) like cast Tokusatsu armor (ZERO cardboard-box tabletop wall!)
    and outer lower edge arches cleanly up over the wheel so tires sit naturally inside a sculpted wheel arch!"""
    import bmesh

    def _extrude_yz_slab(pts_yz, x0, x1, mat, bevel=0.08, segs=2, top_taper_x=0.0):
        xa, xb = (min(x0, x1), max(x0, x1))
        z_hi = max(p[1] for p in pts_yz)
        z_lo = min(p[1] for p in pts_yz)
        z_span = max(0.1, z_hi - z_lo)
        before = set(cb.bm.faces)
        n = len(pts_yz)
        va, vb = [], []
        for (py, pz) in pts_yz:
            tf = max(0.0, (pz - (z_lo + z_span * 0.52)) / (z_span * 0.48)) if top_taper_x > 0.0 else 0.0
            dx_in = top_taper_x * tf
            x_a = xa + (dx_in if sx < 0 else 0.0)
            x_b = xb - (dx_in if sx > 0 else 0.0)
            va.append(cb.bm.verts.new(Vector((x_a, py, pz))))
            vb.append(cb.bm.verts.new(Vector((x_b, py, pz))))
        new_fs = [cb.bm.faces.new(list(reversed(va))), cb.bm.faces.new(vb)]
        for k in range(n):
            kn = (k + 1) % n
            new_fs.append(cb.bm.faces.new([va[k], va[kn], vb[kn], vb[k]]))
        if bevel > 0.0:
            edges = list({e for f in new_fs for e in f.edges})
            bmesh.ops.bevel(cb.bm, geom=edges, offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
        cb._finish_new_faces(before, mat, smooth=(segs >= 2))

    # 1. Outer unbroken sloped chamfered skirt shell STRICTLY OUTBOARD of tire (`0 BVH overlap`!)
    outer_yz = [
        (y_f + 0.14, z_bot),
        (y_f,        z_bot + 0.24),
        (y_f,        z_top_f - 0.14),
        (y_f + 0.24, z_top_f),
        (y_r - 0.14, z_top_r),
        (y_r,        z_top_r - 0.14),
        (y_r,        z_bot + 0.12),
        (y_r - 0.12, z_bot),
        (y_w + 1.24, z_bot),
        (y_w + 1.00, z_bot + 0.28),
        (y_w + 0.56, z_bot + 0.48),
        (y_w,        z_bot + 0.54),
        (y_w - 0.56, z_bot + 0.48),
        (y_w - 1.00, z_bot + 0.28),
        (y_w - 1.24, z_bot),
    ]
    _extrude_yz_slab(outer_yz, sx * x_skirt_in, sx * x_out, mat_outer, bevel=0.07, segs=2, top_taper_x=top_chamfer_x)

    # 2. Inboard wheel-arch armor core carving smooth UPPER arch cleanly OVER tire (`z_min >= z_bot`, 0 BVH overlap!)
    z_w = r_cut - 0.14
    dz_cut = z_bot - z_w
    dx_arch = math.sqrt(max(0.04, r_cut * r_cut - dz_cut * dz_cut)) if abs(dz_cut) < r_cut else 0.0
    ang_start = math.atan2(dz_cut, +dx_arch)
    ang_end = math.pi - ang_start
    arch_pts = [(y_w + math.cos(ang_start + (ang_end - ang_start) * (i / 10.0)) * r_cut,
                 z_w + math.sin(ang_start + (ang_end - ang_start) * (i / 10.0)) * r_cut) for i in range(11)]

    inner_yz = [
        (y_f + 0.12, z_bot),
        (y_f,        z_bot + 0.22),
        (y_f,        z_top_f - 0.12),
        (y_f + 0.24, z_top_f),
        (y_r - 0.14, z_top_r),
        (y_r,        z_top_r - 0.12),
        (y_r,        z_bot + 0.12),
        (y_r - 0.12, z_bot),
    ] + arch_pts
    _extrude_yz_slab(inner_yz, sx * x_in, sx * (x_skirt_in + 0.04), mat_outer, bevel=0.05, segs=2, top_taper_x=0.0)
    cb.add_box((abs(x_skirt_in - x_in) * 0.88, r_cut * 1.45, 0.10), (sx * 0.5 * (x_in + x_skirt_in), y_w, z_w + r_cut + 0.04), mat_well, bevel=0.01)


def build_dm04_patarmor(src_data, mats, uvs, col):
    root = bpy.data.objects.new("DM04_PatArmor", None)
    col.objects.link(root)

    cb = AutoCADBuilder(list(mats.values()))

    # 1. HEAVY INBOARD ARMORED CHASSIS TUB (`X in [-2.12..+2.12]` strictly clear of tires `|X|>=2.34`!)
    cb.add_rounded_box((4.16, 9.10, 1.56), (0.0, +0.05, 1.76), mats["chassis"], bevel=0.10, segs=2)

    # 2. WIDE BULLDOG GOLDEN-YELLOW V-PROW BUMPER FRAMING HUGE DEEP BLACK V-CHEVRON NOSE GRILLE (`TSD-PatArmor.png`!)
    cb.add_loft_hull([
        (-5.24, 0.22, 0.28, 0.22, 0.96, 1.76, 2.58),
        (-4.58, 2.02, 2.16, 1.98, 0.88, 1.76, 2.62),
        (-3.98, 2.14, 2.28, 2.10, 0.90, 1.78, 2.62),
    ], mats["yellow"])
    cb.add_loft_hull([
        (-5.27, 0.14, 0.20, 0.14, 1.14, 1.76, 2.36),
        (-4.66, 1.84, 1.94, 1.82, 1.10, 1.76, 2.38),
        (-4.30, 1.92, 2.02, 1.90, 1.12, 1.76, 2.38),
    ], mats["steel"])
    cb.add_loft_hull([
        (-5.31, 0.10, 0.16, 0.10, 1.22, 1.76, 2.28),
        (-4.72, 1.72, 1.80, 1.70, 1.18, 1.76, 2.30),
        (-4.40, 1.78, 1.86, 1.76, 1.20, 1.76, 2.30),
    ], mats["black_gloss"])
    cb.add_tapered_prism(3.55, 3.20, 0.85, 0.65, 0.22, (0.0, -4.55, 0.86), mats["gunmetal"], bevel=0.05, segs=2, smooth=True)

    # 3. CRISP ARROWHEAD V-POINTED PEARL-WHITE HOOD + TALL PYRAMIDAL SWAT TURRET CAB (`z_roof = 5.96m`, `HIGH-5` fix!)
    hood_st = [
        (-5.16, 1.06, 2.54, 2.74, 4.8, 5.2),
        (-4.35, 1.96, 2.48, 3.18, 5.4, 5.6),
        (-3.00, 2.34, 2.48, 3.72, 5.8, 6.0),
        (-1.60, 2.48, 2.48, 4.18, 6.0, 6.0),
    ]
    cb.add_superellipse_loft(hood_st, mats["white"], n_ring=32, dome_front=0.04)

    cab_st = [
        (-1.64, 2.46, 2.48, 4.16, 6.0, 6.0),
        (-0.32, 2.34, 2.48, 5.90, 6.0, 6.0),
        (+1.10, 2.34, 2.48, 5.98, 6.0, 6.0),
        (+2.50, 2.32, 2.48, 5.96, 6.0, 6.0),
        (+3.85, 2.26, 2.48, 5.82, 5.8, 6.0),
        (+4.60, 2.10, 2.48, 5.14, 5.4, 5.8),
    ]
    cb.add_superellipse_loft(cab_st, mats["white"], n_ring=32, dome_rear=0.14)

    # Bold athletic curved `4` decal hugging the pointed V-hood + FLUSH FLAT chrome hood tie-down bars (`HIGH-2` FIXED!)
    cb.add_curved_decal(
        lambda u, v: _top_dome_xyz(hood_st, (u - 0.5) * 1.84, -4.34 + v * 1.72, offset_z=0.040),
        mats["decal"], uvs["N4"], nu=6, nv=6,
    )
    for sx in (-1.0, +1.0):
        # Lying FLAT along the sloped white V-hood surface (`rot_x = 90 + 20 = 110°` — ZERO vertical nail-pins!)
        cb.add_cyl(0.042, 0.72, (sx * 1.58, -4.18, 3.24), mats["chrome"], rot_deg=(110.0, 0.0, sx * -16.0), segs=12)

    # 4. CONTINUOUS WRAP-AROUND SATIN-SILVER ARMORED VISOR BAND + PROUD 3-PANE DARK SWAT WINDSHIELD (`HIGH-1` FIXED!)
    visor_band_st = [
        (-1.62, 2.49, 4.18, 4.38, 6.0, 6.0),
        (-0.88, 2.44, 4.24, 5.44, 6.0, 6.0),
        (-0.22, 2.42, 4.30, 5.58, 6.0, 6.0),
        (+0.38, 2.40, 4.46, 5.40, 6.0, 6.0),
    ]
    cb.add_superellipse_loft(visor_band_st, mats["steel"], n_ring=32)
    # PROUD FRONT 3-PANE DARK GLASS (`rot=-35.4°` matching exact visor slope, front face 16cm PROUD of steel band!)
    cb.add_tapered_prism(4.06, 3.68, 0.36, 0.28, 0.82, (0.0, -1.32, 4.84), mats["glass"], rot_deg=(-35.4, 0.0, 0.0), bevel=0.04, segs=2, smooth=True)
    # Continuous wrap-around dark side window slit proudly flanking the steel band (`|x|=2.47 > 2.42`)!
    visor_side_glass_st = [
        (-1.02, 2.47, 4.44, 5.18, 5.8, 5.8),
        (-0.26, 2.46, 4.50, 5.26, 5.8, 5.8),
        (+0.28, 2.44, 4.64, 5.16, 5.8, 5.8),
    ]
    cb.add_superellipse_loft(visor_side_glass_st, mats["glass"], n_ring=32)
    cb.add_rounded_box((1.50, 0.20, 0.14), (0.0, -1.72, 4.24), mats["chassis"], rot_deg=(-18.0, 0.0, 0.0), bevel=0.02, segs=2)
    for sx in (-1.0, +1.0):
        # Twin proud brushed-silver vertical armor mullions crisply dividing the 3 dark front panes!
        cb.add_rounded_box((0.12, 0.42, 0.88), (sx * 0.86, -1.36, 4.86), mats["steel"], rot_deg=(-35.4, 0.0, 0.0), bevel=0.02, segs=2)
        # Sleek corner A-pillar seamlessly joining front 3-pane glass & side window slit!
        cb.add_rounded_box((0.18, 0.24, 0.96), (sx * 2.40, -0.88, 4.88), mats["steel"], rot_deg=(-22.0, 0.0, 0.0), bevel=0.02, segs=2)
        # 100% UNOBSTRUCTED BOLD SIDE `4` cleanly framed inside exposed white rear cab flank (`HIGH-3` FIXED!)
        cb.add_curved_decal(
            lambda u, v, sx=sx: _side_dome_xyz(cab_st, sx, (+0.45 + u * 1.04) if sx > 0 else (+1.49 - u * 1.04), 3.82 + v * 1.66, offset_x=0.044),
            mats["decal"], uvs["N4"], nu=5, nv=5,
        )

    # 5. CHAMFERED MONOLITHIC GOLDEN-YELLOW SPONSONS + TRUE CARVED C-JAW HEADLAMPS (`HIGH-1` & `HIGH-4` FIXED!)
    for sx in (-1.0, +1.0):
        ax = "+X" if sx > 0 else "-X"

        # 5A. FRONT CHAMFERED MONOLITHIC YELLOW PONTOON (`y=-4.62..+0.42`, opening into TRUE C-JAW cavity at `-4.98m`!)
        _add_monolithic_sponson(
            cb, sx, y_f=-4.62, y_r=+0.42, y_w=-2.35, r_cut=1.38,
            x_in=1.96, x_skirt_in=3.44, x_out=3.90,
            z_bot=0.90, z_top_f=2.60, z_top_r=3.36,
            mat_outer=mats["yellow"], mat_well=mats["chassis"], top_chamfer_x=0.40,
        )
        # Raised beveled golden-yellow rectangular armor blister pad on top crest of front pontoon (`TSD-PatArmor.png`!)
        cb.add_rounded_box((0.96, 2.55, 0.24), (sx * 2.86, -2.18, 3.12), mats["yellow"], rot_deg=(+8.5, 0.0, 0.0), bevel=0.07, segs=2)

        # TRUE CARVED C-JAW FRONT HEADLAMP POCKET (`HIGH-1` FIXED: overhanging yellow lips + recessed dark cavity + EXPOSED chrome twin lamps!)
        cb.add_rounded_box((1.72, 0.44, 0.44), (sx * 2.96, -4.76, 2.34), mats["yellow"], bevel=0.08, segs=2)
        cb.add_rounded_box((1.72, 0.44, 0.42), (sx * 2.96, -4.76, 1.12), mats["yellow"], bevel=0.08, segs=2)
        cb.add_rounded_box((0.24, 0.44, 1.10), (sx * 3.74, -4.76, 1.72), mats["yellow"], bevel=0.05, segs=2)
        cb.add_rounded_box((0.24, 0.44, 1.10), (sx * 2.18, -4.76, 1.72), mats["yellow"], bevel=0.05, segs=2)
        cb.add_box((1.44, 0.14, 0.90), (sx * 2.96, -4.60, 1.72), mats["chassis"], bevel=0.01)
        cb.add_round_headlight(0.25, 0.24, (sx * 2.64, -4.78, 1.72), mats["chrome"], mats["headlight"], facing="-Y")
        cb.add_round_headlight(0.25, 0.24, (sx * 3.28, -4.78, 1.72), mats["chrome"], mats["headlight"], facing="-Y")

        # HUGE BOLD BLACK-BORDERED `S.P.D` seamlessly flush on the lower unbroken vertical flank of front pontoon!
        cb.add_decal(2.44, 0.94, (sx * 3.912, -2.06, 1.74), ax, mats["decal"], uvs["SPD_YELLOW"])

        # Natural clean 6cm shadow chamfer gap between Front Pontoon (`+0.42`) & Rear Armor Block (`+0.50`) — ZERO painted black trench!

        # 5B. TALL CHAMFERED MONOLITHIC REAR YELLOW ARMOR BLOCK (`y=+0.50..+4.92`, front shoulder `z=3.58` strictly BELOW side `4`!)
        _add_monolithic_sponson(
            cb, sx, y_f=+0.50, y_r=+4.92, y_w=+2.55, r_cut=1.38,
            x_in=1.96, x_skirt_in=3.44, x_out=3.90,
            z_bot=0.90, z_top_f=3.58, z_top_r=3.98,
            mat_outer=mats["yellow"], mat_well=mats["chassis"], top_chamfer_x=0.38,
        )

        # THICK SCULPTED PEARL-WHITE UPPER DRUM-CRADLE SHOULDER starting cleanly at `Y=+1.66m` (`21cm` BEHIND side `4`!)
        cb.add_rounded_box((1.78, 2.95, 1.24), (sx * 2.68, +3.14, 4.62), mats["white"], bevel=0.16, segs=3)

    # 6. TWIN CHUNKY RUBY BEACONS + HIGH BROAD WHITE ROOF BRIDGE (`z = 6.54m`!) + TUCKED MASSIVE 6-LOUVER DRUMS (`y=+3.08m`)!
    cb.add_cyl(0.46, 0.18, (0.0, +0.28, 6.02), mats["steel"], segs=22)
    cb.add_cyl(0.34, 0.20, (0.0, +0.28, 6.06), mats["white"], segs=20)
    cb.add_rounded_box((3.44, 2.86, 1.32), (0.0, +3.08, 5.88), mats["white"], bevel=0.18, segs=3)
    cb.add_rounded_box((1.92, 1.98, 0.56), (0.0, +3.00, 6.40), mats["white"], bevel=0.12, segs=2)

    for sx in (-1.0, +1.0):
        cb.add_rounded_box((0.92, 1.04, 0.16), (sx * 0.96, +0.28, 5.98), mats["steel"], bevel=0.04, segs=2)
        cb.add_tapered_prism(0.84, 0.50, 0.94, 0.56, 0.66, (sx * 0.96, +0.28, 6.36), mats["siren_red"], bevel=0.10, segs=3, smooth=True)

        cb.add_cyl(1.20, 2.74, (sx * 2.40, +3.08, 5.40), mats["white"], rot_deg=(90.0, 0.0, 0.0), segs=32)
        cb.add_hollow_ring(1.24, 0.98, 0.52, (sx * 2.40, +1.68, 5.40), mats["chrome"],  segs=32, rot_deg=(90.0, 0.0, 0.0))
        cb.add_hollow_ring(0.98, 0.91, 0.52, (sx * 2.40, +1.74, 5.40), mats["chassis"], segs=28, rot_deg=(90.0, 0.0, 0.0))
        cb.add_cyl(0.92, 0.14, (sx * 2.40, +1.96, 5.40), mats["chassis"], rot_deg=(90.0, 0.0, 0.0), segs=26)
        cb.add_cyl(0.56, 0.12, (sx * 2.40, +1.92, 5.40), mats["headlight"], rot_deg=(90.0, 0.0, 0.0), segs=22)
        for flz in (-0.66, -0.40, -0.13, +0.13, +0.40, +0.66):
            half_w = math.sqrt(max(0.05, 0.98 * 0.98 - flz * flz)) * 1.92
            cb.add_box((half_w, 0.22, 0.072), (sx * 2.40, +1.62, 5.40 + flz), mats["chrome"], rot_deg=(+10.0, 0.0, 0.0), bevel=0.012)
        cb.add_hollow_ring(1.14, 0.96, 0.24, (sx * 2.40, +4.46, 5.40), mats["steel"],    segs=26, rot_deg=(90.0, 0.0, 0.0))
        cb.add_cyl(0.96, 0.28, (sx * 2.40, +4.48, 5.40), mats["gunmetal"], rot_deg=(90.0, 0.0, 0.0), segs=24)
        cb.add_cyl(0.52, 0.14, (sx * 2.40, +4.60, 5.40), mats["chrome"],   rot_deg=(90.0, 0.0, 0.0), segs=20)
        cb.add_cyl(0.58, 0.26, (sx * 3.60, +3.08, 5.40), mats["white"],    rot_deg=(0.0, 90.0, 0.0), segs=22)
        cb.add_cyl(0.36, 0.18, (sx * 3.72, +3.08, 5.40), mats["chrome"],   rot_deg=(0.0, 90.0, 0.0), segs=18)
        for lz in (-0.44, 0.0, +0.44):
            cb.add_rounded_box((0.18, 1.96, 0.10), (sx * 3.56, +3.08, 5.40 + lz), mats["steel"], bevel=0.02, segs=2)
        cb.add_bezel_lamp(1.12, 0.42, 0.22, (sx * 1.85, +4.96, 2.58), mats["chassis"], mats["taillight"], facing="+Y")

    cb.add_rounded_box((4.40, 1.05, 2.86), (0.0, +4.46, 2.54), mats["yellow"], bevel=0.16, segs=3)
    cb.add_rounded_box((2.35, 0.34, 0.88), (0.0, +4.92, 2.62), mats["white"], bevel=0.06, segs=2)
    cb.add_decal(1.85, 0.68, (0.0, +5.10, 2.62), "+Y", mats["decal"], uvs["SPD_WHITE"])
    cb.add_rounded_box((5.60, 0.64, 0.64), (0.0, +4.80, 1.30), mats["gunmetal"], bevel=0.10, segs=2)

    # Heavy Armored Axles (`span = 4.48m` -> `|x| <= 2.24m < 2.34m` inner wheel face -> EXACT 0 BVH OVERLAP!)
    cb.add_axle_suspension(4.48, -2.35, 1.24, 0.26, mats["steel"], mats["chassis"], mats["caliper"])
    cb.add_axle_suspension(4.48, +2.55, 1.24, 0.26, mats["steel"], mats["chassis"], mats["caliper"])

    cb.to_mesh_obj("DM04_PatArmor_Body", root, col, split_sharp_deg=44.0)

    for sx, st in ((-1.0, "L"), (+1.0, "R")):
        build_styled_wheel(f"Wheel_F{st}", 1.24, 0.96, (sx * 2.82, -2.35, 1.24), root, mats, col, style="swat", steer=True)
        build_styled_wheel(f"Wheel_R{st}", 1.24, 0.96, (sx * 2.82, +2.55, 1.24), root, mats, col, style="swat", steer=False)
    return root


# ==============================================================================
# 3. DM05_PatSignaler (#05 PINK — UNIFIED ZERO-PINCH EGG SHELL, CONFORMAL GLASS, PROUD CRESCENT LAMPS & BULGING BALLOON TIRES!)
#    Matched 1:1 to `TSD-PatSigner.png`: ~7.82W x 9.34L x 6.46H m (L:W = 1.19, wheelbase = 4.76m, 0 pinch, 0 BVH!)
# ==============================================================================
def build_dm05_patsignaler(src_data, mats, uvs, col):
    root = bpy.data.objects.new("DM05_PatSignaler", None)
    col.objects.link(root)

    cb = AutoCADBuilder(list(mats.values()))

    # 1. TUCKED UNDERBODY + ONE SINGLE UNIFIED ZERO-PINCH BANDED EGG HULL (`HIGH-3` FIXED: 0 pink sausage pinch!)
    cb.add_rounded_box((3.20, 6.80, 0.72), (0.0, +0.02, 1.54), mats["chassis"], bevel=0.10, segs=2)

    egg_st = [
        (-4.35,  1.42,  1.06,  2.42,  2.0,   2.2),
        (-3.84,  1.96,  0.94,  3.02,  2.0,   2.2),
        (-3.10,  2.06,  0.92,  3.62,  2.1,   2.3),
        (-2.36,  2.06,  0.92,  4.24,  2.1,   2.4),
        (-1.40,  2.24,  0.92,  4.86,  2.2,   2.4),
        (+0.02,  2.46,  0.92,  5.08,  2.2,   2.4),
        (+1.44,  2.24,  0.92,  4.98,  2.2,   2.4),
        (+2.40,  2.06,  0.92,  4.66,  2.3,   2.4),
        (+3.30,  2.04,  0.94,  3.96,  2.3,   2.3),
        (+3.94,  1.86,  0.98,  3.22,  2.1,   2.2),
        (+4.30,  1.40,  1.10,  2.56,  2.0,   2.2),
    ]
    cb.add_unified_banded_egg(
        egg_st,
        z_pink_top=1.70, z_belt_top=1.98,
        mat_pink=mats["pink"], mat_belt=mats["chrome"], mat_white=mats["white"],
        n_ring=48, dome_front=0.34, dome_rear=0.30, belt_proud=0.026,
    )

    def _egg_pt_norm(y_s, ang_rad):
        rx, zb, zt, pt, pb = _interp_station(egg_st, y_s)
        zc = 0.5 * (zb + zt)
        rz = max(0.05, 0.5 * (zt - zb))
        c, s = math.cos(ang_rad), math.sin(ang_rad)
        p = pt if s >= 0.0 else pb
        inv = 2.0 / max(1.2, p)
        lx = math.copysign(abs(c) ** inv, c) * rx
        lz = math.copysign(abs(s) ** inv, s) * rz
        eps_a = 0.015
        c2, s2 = math.cos(ang_rad + eps_a), math.sin(ang_rad + eps_a)
        p2 = pt if s2 >= 0.0 else pb
        lx2 = math.copysign(abs(c2) ** (2.0 / max(1.2, p2)), c2) * rx
        lz2 = math.copysign(abs(s2) ** (2.0 / max(1.2, p2)), s2) * rz
        t_ang = Vector((lx2 - lx, 0.0, lz2 - lz))
        y_n = min(egg_st[-1][0], max(egg_st[0][0], y_s + 0.04))
        rx_n, zb_n, zt_n, pt_n, pb_n = _interp_station(egg_st, y_n)
        zc_n, rz_n = 0.5 * (zb_n + zt_n), max(0.05, 0.5 * (zt_n - zb_n))
        lx_n = math.copysign(abs(c) ** inv, c) * rx_n
        lz_n = math.copysign(abs(s) ** inv, s) * rz_n
        t_y = Vector((lx_n - lx, y_n - y_s, (zc_n + lz_n) - (zc + lz)))
        n = t_y.cross(t_ang)
        if n.length < 1e-5:
            n = Vector((lx / max(0.1, rx), 0.0, lz / max(0.1, rz)))
        n.normalize()
        if n.x * lx + n.z * lz < 0.0:
            n = -n
        return Vector((lx, y_s, zc + lz)), n

    # Crisp upright athletic curved `5` decal centered cleanly on the plump white snout (`MED-2` fix!)
    cb.add_curved_decal(
        lambda u, v: _top_dome_xyz(egg_st, (u - 0.5) * 0.98, -4.16 + v * 1.22, offset_z=0.042),
        mats["decal"], uvs["N5"], nu=6, nv=6,
    )

    # 2. 4 PROUD CONFORMAL SILVER-BEZELED CRESCENT HEADLAMP LENSES ON TRUE OUTER SKIN (`HIGH-1` FIXED — 0 buried dents!)
    for sx in (-1.0, +1.0):
        for ang0_d, ang1_d, y0_l, y1_l in (
            (54.0, 26.0, -4.08, -3.54),
            (32.0, 10.0, -4.16, -3.68),
        ):
            def _fn_cr_skin(t, sx=sx, a0=ang0_d, a1=ang1_d, y0=y0_l, y1=y1_l):
                ang_deg = a0 + (a1 - a0) * t
                ang_rad = math.radians(ang_deg if sx > 0 else (180.0 - ang_deg))
                y_s = y0 + (y1 - y0) * (t ** 1.05)
                p, n = _egg_pt_norm(y_s, ang_rad)
                u_up = Vector((-sx * math.sin(math.radians(ang_deg)), 0.15, math.cos(math.radians(ang_deg)))).normalized()
                return p + n * 0.018, n, u_up

            cb.add_curved_crescent_lamp(_fn_cr_skin, mats["steel"], mats["headlight"], segs=8, half_h=0.105, bezel_pad=0.044, depth=0.048, mat_housing=mats["chassis"])

    # 3. RAZOR-CLEAN CONFORMAL WRAP-AROUND SILVER-FRAMED DARK GREENHOUSE (`HIGH-2` FIXED — 0 sawtooth bites, 0 floating lip!)
    def _fn_ws(u, v, y_lo=-3.06, y_hi=-0.78, half_ang_lo=56.0, half_ang_hi=68.0):
        y_s = y_lo + (y_hi - y_lo) * v
        ha = half_ang_lo + (half_ang_hi - half_ang_lo) * v
        ang_rad = math.radians(90.0 - ha + (2.0 * ha) * u)
        return _egg_pt_norm(y_s, ang_rad)

    cb.add_conformal_shell_patch(lambda u, v: _fn_ws(u, v, -3.12, -0.72, 60.0, 72.0), 14, 6, 0.008, 0.044, mats["steel"])
    cb.add_conformal_shell_patch(lambda u, v: _fn_ws(u, v, -3.02, -0.82, 54.0, 66.0), 14, 6, 0.020, 0.064, mats["glass"])

    # ENLARGED (+25%) 3D BEVELED METALLIC-SILVER `POLICE` SHIELD MEDALLION nestled flush in top-center windshield apex!
    cb.add_tapered_prism(1.36, 1.14, 0.28, 0.18, 1.26, (0.0, -1.86, 4.66), mats["chrome"], rot_deg=(-35.0, 0.0, 0.0), bevel=0.06, segs=3, smooth=True)
    cb.add_decal(1.04, 1.04, (0.0, -1.99, 4.77), "-Y", mats["decal"], uvs["POLICE_SHIELD_DARK"], rot_deg=(-35.0, 0.0, 0.0))

    # Conformal wrap-around silver-framed side door & rear triangular quarter windows
    for sx in (-1.0, +1.0):
        def _fn_sw(u, v, sx=sx, y0=-0.76, y1=+2.64, a_lo=26.0, a_hi=68.0):
            y_s = y0 + (y1 - y0) * u
            a_top = a_hi - 10.0 * (u ** 1.4)
            a_bot = a_lo + 8.0 * (u ** 1.3)
            ang_d = a_bot + (a_top - a_bot) * v
            ang_rad = math.radians(ang_d if sx > 0 else (180.0 - ang_d))
            return _egg_pt_norm(y_s, ang_rad)

        cb.add_conformal_shell_patch(lambda u, v, sx=sx: _fn_sw(u, v, sx, -0.78, +2.68, 22.0, 70.0), 10, 5, 0.008, 0.044, mats["steel"])
        cb.add_conformal_shell_patch(lambda u, v, sx=sx: _fn_sw(u, v, sx, -0.66, +2.54, 26.0, 64.0), 10, 5, 0.020, 0.062, mats["glass"])
        cb.add_conformal_shell_patch(lambda u, v, sx=sx: _fn_sw(u, v, sx, +1.20, +1.48, 21.0, 70.0), 2, 4, 0.022, 0.072, mats["white"])

        # 100% UNOBSTRUCTED TALL BOLD CURVED DOOR `5` cleanly centered between the balloon tires (`HIGH-4` fix!)
        cb.add_curved_decal(
            lambda u, v, sx=sx: _side_dome_xyz(egg_st, sx, (-0.54 + u * 1.12) if sx > 0 else (+0.58 - u * 1.12), 2.12 + v * 1.46, offset_x=0.044),
            mats["decal"], uvs["N5"], nu=5, nv=5,
        )

    cb.add_conformal_shell_patch(lambda u, v: _fn_ws(u, v, +3.10, +4.08, 50.0, 38.0), 10, 4, 0.010, 0.048, mats["glass"])
    cb.add_rounded_box((3.00, 0.40, 0.72), (0.0, +4.34, 2.30), mats["black_gloss"], bevel=0.12, segs=3)
    for sx in (-1.0, +1.0):
        cb.add_bezel_lamp(0.86, 0.34, 0.24, (sx * 1.02, +4.50, 2.42), mats["chrome"], mats["taillight"], facing="+Y")

    # 4. FLUSH SEAMLESS STADIUM RUBY + WHITE SIREN POD + PROMINENT 2-TIER SILVER TOP DECK (`MED-1` FIXED!)
    cb.add_stadium_barrel(
        y_front=-0.56, y_rear=+1.42, y_split=+0.50,
        rx=1.94, z_bot=4.88, z_top=6.08,
        mat_front=mats["siren_red"], mat_rear=mats["white"],
        n_ring=36, dome_f=0.40, dome_r=0.38, p_top=2.6, p_bot=2.8,
    )
    cb.add_rounded_box((2.46, 1.38, 0.16), (0.0, +0.44, 6.14), mats["steel"],  bevel=0.04, segs=2)
    cb.add_rounded_box((1.96, 0.88, 0.14), (0.0, +0.52, 6.28), mats["chrome"], bevel=0.04, segs=2)
    cb.add_cyl(0.11, 1.88, (0.0, +0.56, 6.38), mats["chrome"], rot_deg=(0.0, 90.0, 0.0), segs=18)
    for sx in (-1.0, +1.0):
        ax = "+X" if sx > 0 else "-X"
        cb.add_decal(0.94, 0.38, (sx * 1.962, +0.96, 5.50), ax, mats["decal"], uvs["SPD_WHITE"])

    # 5. TRUE SWEPT-BACK CURVED BLACK C-ARCH REAR SPOILER (`MED-1` FIXED — ZERO vertical posts, ZERO half-clipped green lamp!)
    for sx in (-1.0, +1.0):
        cb.add_tapered_prism(0.28, 0.24, 0.72, 0.62, 0.78, (sx * 1.54, +2.06, 5.18), mats["black_gloss"], y_shift_top=+0.34, bevel=0.07, segs=2, smooth=True)
        cb.add_tapered_prism(0.26, 0.22, 0.68, 0.56, 0.68, (sx * 1.54, +2.42, 5.76), mats["black_gloss"], y_shift_top=+0.16, bevel=0.07, segs=2, smooth=True)
        cb.add_cyl(0.10, 0.14, (sx * 1.38, +2.48, 6.38), mats["chrome"], segs=14)
    cb.add_rounded_box((3.24, 0.62, 0.52), (0.0, +2.50, 6.12), mats["black_gloss"], bevel=0.12, segs=3)
    cb.add_rounded_box((3.12, 0.18, 0.07), (0.0, +2.20, 6.36), mats["steel"], bevel=0.02, segs=2)
    # Compact centered 3-color signal lenses (`x = ±0.52`, raised cleanly -> ZERO half-clip behind siren barrel!)
    for lx, lmat in ((-0.52, mats["siren_red"]), (0.0, mats["amber"]), (+0.52, mats["sig_green"])):
        cb.add_round_headlight(0.15, 0.12, (lx, +2.20, 6.14), mats["chrome"], lmat, facing="-Y")
    cb.add_rounded_box((1.92, 0.10, 0.42), (0.0, +2.80, 6.12), mats["white"], bevel=0.03, segs=2)
    cb.add_decal(1.68, 0.36, (0.0, +2.86, 6.12), "+Y", mats["decal"], uvs["SPD_WHITE"])

    # Heavy Armored Axles (`span = 4.22m` -> `|x| <= 2.11m < 2.18m` inner tire face -> EXACT 0 BVH OVERLAP!)
    cb.add_axle_suspension(4.22, -2.36, 1.56, 0.26, mats["steel"], mats["chassis"], mats["caliper"])
    cb.add_axle_suspension(4.22, +2.40, 1.56, 0.26, mats["steel"], mats["chassis"], mats["caliper"])

    cb.to_mesh_obj("DM05_PatSignaler_Body", root, col, split_sharp_deg=44.0)

    # 4 GIGANTIC PROTRUDING WAFFLE-TREAD SPHERICAL BALLOON TIRES (`R=1.56m, W=1.44m, X=±2.90m`, wheelbase=4.76m, Z0 == 0.0000m!)
    for sx, st in ((-1.0, "L"), (+1.0, "R")):
        build_styled_wheel(f"Wheel_F{st}", 1.56, 1.44, (sx * 2.90, -2.36, 1.56), root, mats, col, style="dome", steer=True)
        build_styled_wheel(f"Wheel_R{st}", 1.56, 1.44, (sx * 2.90, +2.40, 1.56), root, mats, col, style="dome", steer=False)
    return root
