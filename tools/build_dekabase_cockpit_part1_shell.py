#!/usr/bin/env python3
"""Pass 3 — 100% Overlay-Calibrated Toei Soundstage Architecture for DekaBase Robo Cockpit:
  - Exact Toei envelope: HALF_W=3.60m, HALF_D=3.20m, WALL_H=2.52m, CEIL_H=3.18m, SPINE_HW=1.65m (18.7 deg soffit)
  - Ground-flush floor slab (min Z = 0.000m -> zero roundtrip.py below-ground errors!)
  - Giant Hex POLICE Crest (R=0.90m, Z=2.38m) touching ceiling directly + glowing white chin slit light
  - Continuous '\___/' glowing white circuit frieze cradle + 26cm sub-frieze dark greeble conduit band
    + smooth light-sage trapezoidal lower armor (non-canonical RearMon_Cyan/Amber removed!)
  - Twin 5x5 perforated silver ceiling vent plates, 5 deep outer soffit gusset fins, 5x3 waffle corner
    diffusers, wide 2.65m flat-slat chrome louvers, chunky 0.30m 'H' skylights, flush wedge-mounted pods
    with Rear-Right Inner = Pod A (Green Ring 'O' on inner edge!)
  - 12-slat silver corrugated left rolling door + slim 5cm red jambs + 35-deg front-left diagonal beam
  - Elevated Right Status Column (Z=1.31..2.25m flush under frieze) with white jackal square!

Run headlessly or live:
    blender --background --python tools/build_dekabase_cockpit_part1_shell.py
"""

import importlib
import math
import os
import sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_cockpit_lib as lib
importlib.reload(lib)

ROOT = "/home/buidi/Documents/dekabase_mecha"
REF_DIR = os.path.join(ROOT, "references", "cockpit")
BLEND_OUT = os.path.join(ROOT, "blender", "dekabase_cockpit.blend")

# Exact overlay-calibrated 2004 Toei soundstage interior dimensions!
FLOOR_Z  = 0.02   # Floor slab occupies Z = 0.000 -> 0.020m so min_z == 0.000m!
HALF_W   = 3.60   # X in [-3.60, +3.60] (7.20m wide)
HALF_D   = 3.20   # Y in [-3.20, +3.20] (6.40m deep)
WALL_H   = 2.52   # Vertical wall height before 18.7-deg canted soffit
CEIL_H   = 3.18   # Flat central ceiling deck height
SPINE_HW = 1.65   # Flat central spine half-width (soffit slope = atan2(0.66, 1.95) = 18.7 deg!)
STEP_Z   = 0.22   # Rear raised dais surface height above FLOOR_Z (total Z = 0.24m)
CHAM_X   = 2.50   # Rear chamfer corner starts at X = ±2.50 @ Y = +3.20
CHAM_Y   = 2.10   # Rear chamfer corner meets side wall at Y = +2.10 @ X = ±3.60


def load_reference_planes(col_ref):
    specs = [
        ("Ref_Hero_183s", "rkyv_wide_183s.jpg", (-4.4, 6.5, 1.9), 3.6),
        ("Ref_Sym_101s",  "uvfa_101s.jpg",      ( 0.0, 6.5, 1.9), 3.6),
        ("Ref_Dark_49s",  "ep16_49s.jpg",       (+4.4, 6.5, 1.9), 3.6),
    ]
    for name, fname, loc, size in specs:
        p = os.path.join(REF_DIR, fname)
        if not os.path.exists(p):
            continue
        emp = bpy.data.objects.new(name, None)
        emp.empty_display_type = "IMAGE"
        emp.empty_display_size = size
        emp.location = loc
        emp.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        emp.hide_render = True
        emp.data = bpy.data.images.load(p, check_existing=True)
        lib.link_to_col(emp, col_ref)


def build_floor_and_walls(mats, col):
    # 1. Ground-flush Main Floor Slab (Z = 0.000 -> +0.020m -> ZERO below-ground geometry!)
    lib.add_box("Floor_Main_Slab", (HALF_W * 2 + 0.4, HALF_D * 2 + 0.4, FLOOR_Z), (0.0, 0.0, FLOOR_Z * 0.5), mats["floor_deck"], col, bevel_w=0.004, seg=1)
    for ix in (-2.4, -1.2, 0.0, 1.2, 2.4):
        lib.add_box(f"Floor_SeamX_{ix:+.1f}", (0.018, HALF_D * 1.94, 0.004), (ix, 0.0, FLOOR_Z + 0.002), mats["wall_dark"], col, bevel_w=0.001, seg=1)
    for iy in (-2.0, -1.0, 0.0):
        lib.add_box(f"Floor_SeamY_{iy:+.1f}", (HALF_W * 1.94, 0.018, 0.004), (0.0, iy, FLOOR_Z + 0.002), mats["wall_dark"], col, bevel_w=0.001, seg=1)

    # 2. Two-Step Rear Raised Platform (Step 1: +0.11m @ Y=+0.18m, Step 2: +0.22m @ Y=+0.38m)
    step_defs = [("StepA", 0.18, FLOOR_Z + 0.11, 0.11), ("StepB", 0.38, FLOOR_Z + STEP_Z, 0.112)]
    for sname, sy0, sz_top, sh in step_defs:
        pts = [
            (-HALF_W - 0.05, sy0 + 0.30),
            (-2.15, sy0), (+2.15, sy0),
            (+HALF_W + 0.05, sy0 + 0.30),
            (+HALF_W + 0.05, HALF_D + 0.05),
            (-HALF_W - 0.05, HALF_D + 0.05),
        ]
        lib.add_prism_extrude(f"Floor_Rear_{sname}", pts, sh, "Z", (0.0, 0.0, sz_top - sh * 0.5), mats["floor_deck"], col, bevel_w=0.006, seg=1)
        lib.add_box(f"Floor_NosingC_{sname}", (4.30, 0.042, 0.016), (0.0, sy0 + 0.010, sz_top - 0.004), mats["chrome"], col, bevel_w=0.003, seg=1)
        for sx in (-1.0, 1.0):
            dx, dy = HALF_W - 2.15, 0.30
            ln = math.hypot(dx, dy)
            ang = math.degrees(math.atan2(dy, dx))
            lib.add_box(
                f"Floor_Nosing_{sname}_{'L' if sx < 0 else 'R'}",
                (ln, 0.042, 0.016),
                (sx * (2.15 + dx * 0.5), sy0 + dy * 0.5, sz_top - 0.004),
                mats["chrome"], col, rot_deg=(0.0, 0.0, sx * ang), bevel_w=0.003, seg=1,
            )

    # 3. Rear Wall Main Shell (pushed back to Y = +3.27m so 7cm deep recessed industrial greeble bays sit visibly IN FRONT of rear shell
    #    AND strictly BEHIND the `\___/` circuit frieze at Y = +3.16m — ZERO buried pipes, ZERO clipping!)
    lib.add_box("Wall_Rear_Outer", (HALF_W * 2 + 0.4, 0.22, CEIL_H + 0.10), (0.0, HALF_D + 0.18, CEIL_H * 0.5 + 0.05), mats["wall_steel"], col, bevel_w=0.010, seg=1)
    lib.add_box("Wall_Rear_Baseboard", (5.2, 0.08, 0.14), (0.0, HALF_D - 0.03, FLOOR_Z + STEP_Z + 0.07), mats["wall_dark"], col, bevel_w=0.006, seg=1)

    # Smooth light-sage trapezoidal lower wall armor panels flanking center command alcove (60-deg chamfered inner shoulders!)
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        trap_pts = [
            (sx * 0.62, FLOOR_Z + STEP_Z + 0.12),
            (sx * 2.46, FLOOR_Z + STEP_Z + 0.12),
            (sx * 2.46, 1.48),
            (sx * 1.18, 1.48),
            (sx * 0.62, 1.02),
        ]
        if sx < 0:
            trap_pts = list(reversed(trap_pts))
        lib.add_prism_extrude(f"Wall_Rear_SageArmor_{tag}", trap_pts, 0.055, "Y", (0.0, HALF_D - 0.025, 0.0), mats["wall_sage"], col, bevel_w=0.010, seg=1)
        # Subtle recessed vertical divider groove on each sage slab
        lib.add_box(f"Wall_Rear_SageSeam_{tag}", (0.025, 0.02, 1.05), (sx * 1.78, HALF_D - 0.055, 0.88), mats["wall_dark"], col, bevel_w=0.002, seg=1)

    # Center recessed 3-panel command alcove directly beneath the hexagonal crest cradle (rkyv_wide_135s!)
    lib.add_box("Wall_Rear_CenterAlcove", (1.28, 0.04, 1.00), (0.0, HALF_D - 0.015, FLOOR_Z + STEP_Z + 0.52), mats["wall_dark"], col, bevel_w=0.006, seg=1)
    for ax in (-0.38, 0.0, +0.38):
        lib.add_box(f"Wall_Rear_AlcovePanel_{ax:+.2f}", (0.32, 0.035, 0.84), (ax, HALF_D - 0.038, FLOOR_Z + STEP_Z + 0.52), mats["console_body"], col, bevel_w=0.006, seg=1)

    # CONTINUOUS FULL-SPAN DARK MECHANICAL GREEBLE CONDUIT BAY RECESSED CLEANLY BEHIND '\___/' FRIEZE (`rkyv_wide_135s` & `ep49_66s`!)
    # Recessed at Y = HALF_D - 0.004 w/ solid dark backing plates (visible cleanly ABOVE & BELOW '\___/', ZERO red backlight bleed!)
    lib.add_greeble_alcove("Greeble_RearSubL",    (-1.82, HALF_D - 0.004, 1.56), 1.38, 0.28, 0.064, "-Y", mats, col)
    lib.add_greeble_alcove("Greeble_RearSubR",    (+1.82, HALF_D - 0.004, 1.56), 1.38, 0.28, 0.064, "-Y", mats, col)
    lib.add_greeble_alcove("Greeble_RearMidL",    (-0.92, HALF_D - 0.004, 1.52), 0.54, 0.34, 0.064, "-Y", mats, col)
    lib.add_greeble_alcove("Greeble_RearMidR",    (+0.92, HALF_D - 0.004, 1.52), 0.54, 0.34, 0.064, "-Y", mats, col)
    lib.add_greeble_alcove("Greeble_RearCradleC", ( 0.00, HALF_D - 0.002, 1.64), 1.18, 0.14, 0.058, "-Y", mats, col)
    # Upper recessed mechanical service alcoves flanking the giant hexagonal crest (Z = 2.42m!) w/ dark sealed backing plates!
    for gx_u, g_tag in ((-1.78, "L"), (+1.78, "R")):
        lib.add_box(f"Greeble_RearUpBack_{g_tag}", (1.42, 0.03, 0.48), (gx_u, HALF_D + 0.048, 2.42), mats["wall_dark"], col, bevel_w=0.003, seg=1)
    lib.add_greeble_alcove("Greeble_RearUpL", (-1.78, HALF_D - 0.004, 2.42), 1.36, 0.44, 0.075, "-Y", mats, col)
    lib.add_greeble_alcove("Greeble_RearUpR", (+1.78, HALF_D - 0.004, 2.42), 1.36, 0.44, 0.075, "-Y", mats, col)

    # 4. Two 45-degree Chamfered Rear Corner Bulkheads ((±2.50, +3.20) -> (±3.60, +2.10))
    cham_len = math.hypot(HALF_W - CHAM_X, HALF_D - CHAM_Y)
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        cx = sx * (CHAM_X + (HALF_W - CHAM_X) * 0.5)
        cy = CHAM_Y + (HALF_D - CHAM_Y) * 0.5
        rot_z = -sx * 45.0
        lib.add_box(f"Wall_CornerRear_{tag}", (cham_len + 0.24, 0.22, CEIL_H + 0.10), (cx + sx * 0.08, cy + 0.08, CEIL_H * 0.5 + 0.05), mats["wall_steel"], col, rot_deg=(0.0, 0.0, rot_z), bevel_w=0.010, seg=1)
        lib.add_box(f"Wall_CornerDado_{tag}", (cham_len + 0.02, 0.055, 0.065), (cx, cy, 1.48), mats["wall_sage"], col, rot_deg=(0.0, 0.0, rot_z), bevel_w=0.005, seg=1)
        lib.add_box(f"Wall_CornerPost_{tag}", (0.12, 0.12, CEIL_H), (sx * (CHAM_X + 0.06), HALF_D - 0.04, CEIL_H * 0.5), mats["wall_dark"], col, rot_deg=(0.0, 0.0, rot_z), bevel_w=0.006, seg=1)

    # 5. LEFT WALL (X = -3.60m): AUTHENTIC 12-SLAT COOL-SILVER CORRUGATED ROLLING DOOR + SLIM 5cm RED JAMBS
    #    + 35-DEGREE FRONT-LEFT DIAGONAL BULKHEAD BEAM & CONDUIT RAMP (rkyv_wide_187s & 183s!)
    door_y = 0.24
    door_w = 1.44
    door_h = 2.04
    y_f0, y_f1 = -HALF_D - 0.08, door_y - door_w * 0.5
    lib.add_box("Wall_Left_Front", (0.22, y_f1 - y_f0, WALL_H + 0.14), (-HALF_W - 0.11, (y_f0 + y_f1) * 0.5, WALL_H * 0.5 + 0.07), mats["wall_steel"], col, bevel_w=0.010, seg=1)
    y_r0, y_r1 = door_y + door_w * 0.5, CHAM_Y + 0.14
    lib.add_box("Wall_Left_Rear",  (0.22, y_r1 - y_r0, WALL_H + 0.14), (-HALF_W - 0.11, (y_r0 + y_r1) * 0.5, WALL_H * 0.5 + 0.07), mats["wall_steel"], col, bevel_w=0.010, seg=1)
    lib.add_box("Wall_Left_Header",(0.22, door_w + 0.10, WALL_H + 0.14 - door_h), (-HALF_W - 0.11, door_y, (door_h + WALL_H + 0.14) * 0.5), mats["wall_steel"], col, bevel_w=0.009, seg=1)

    # Shallow recessed 12-slat cool-silver vertical corrugated rolling-shutter door (rkyv_wide_187s!)
    # Placed in dedicated collection `07_RollingDoor` so glTF exports SM_Cockpit_RollingDoor independently for animation!
    col_door = lib.get_col("07_RollingDoor")
    lib.add_box("Door_BackPlate", (0.04, door_w + 0.06, door_h + 0.04), (-HALF_W - 0.14, door_y, FLOOR_Z + door_h * 0.5), mats["wall_dark"], col_door, bevel_w=0.003, seg=1)
    n_slats = 12
    slat_w = (door_w - 0.06) / n_slats
    for si in range(n_slats):
        sy = (door_y - (door_w - 0.06) * 0.5) + (si + 0.5) * slat_w
        lib.add_box(f"Door_SilverSlat_{si}", (0.045, slat_w * 0.80, door_h - 0.04), (-HALF_W - 0.10, sy, FLOOR_Z + door_h * 0.5), mats["wall_light"], col_door, bevel_w=0.004, seg=1)
    # Center door parting shadow line
    lib.add_box("Door_CenterSeam", (0.055, 0.018, door_h - 0.02), (-HALF_W - 0.09, door_y, FLOOR_Z + door_h * 0.5), mats["black_matte"], col_door, bevel_w=0.001, seg=1)
    # SLIM 5cm VERTICAL CRIMSON RED JAMB STRIPS (NO thick top red lintel — exact match to rkyv_wide_187s & 183s!)
    lib.add_box("Door_RedJamb_F", (0.14, 0.052, door_h), (-HALF_W - 0.04, door_y - door_w * 0.5 + 0.026, FLOOR_Z + door_h * 0.5), mats["door_red"], col, bevel_w=0.004, seg=1)
    lib.add_box("Door_RedJamb_R", (0.14, 0.052, door_h), (-HALF_W - 0.04, door_y + door_w * 0.5 - 0.026, FLOOR_Z + door_h * 0.5), mats["door_red"], col, bevel_w=0.004, seg=1)
    # Slim outer silver portal casing
    lib.add_box("Door_Casing_F", (0.08, 0.085, door_h + 0.06), (-HALF_W + 0.02, door_y - door_w * 0.5 - 0.042, FLOOR_Z + door_h * 0.5 + 0.03), mats["wall_light"], col, bevel_w=0.007, seg=1)
    lib.add_box("Door_Casing_R", (0.08, 0.085, door_h + 0.06), (-HALF_W + 0.02, door_y + door_w * 0.5 + 0.042, FLOOR_Z + door_h * 0.5 + 0.03), mats["wall_light"], col, bevel_w=0.007, seg=1)
    lib.add_box("Door_HeaderTrim",(0.08, door_w + 0.17, 0.065), (-HALF_W + 0.02, door_y, FLOOR_Z + door_h + 0.032), mats["wall_light"], col, bevel_w=0.007, seg=1)

    # NEW 35-DEGREE DIAGONAL FRONT-LEFT STRUCTURAL BULKHEAD BEAM & RECESSED PIPING BAY (rkyv_wide_187s far-left!)
    lib.add_box("Wall_Left_DiagBeam", (0.14, 1.92, 0.16), (-HALF_W + 0.06, -1.45, 1.46), mats["wall_light"], col, rot_deg=(35.0, 0.0, 0.0), bevel_w=0.010, seg=1)
    lib.add_box("Wall_Left_DiagInset",(0.06, 1.60, 0.58), (-HALF_W + 0.02, -1.55, 0.96), mats["wall_dark"], col, bevel_w=0.006, seg=1)
    for pk, pz in enumerate((0.82, 0.96, 1.12)):
        lib.add_cyl(f"Wall_Left_Pipe_{pk}", 0.018, 1.48, (-HALF_W + 0.06, -1.55, pz), mats["chrome"] if pk != 1 else mats["greeble_copper"], col, rot_deg=(90.0, 0.0, 0.0), verts=12, bevel_w=0.002, seg=1)
    lib.add_cyl("Wall_Left_GaugeA", 0.075, 0.04, (-HALF_W + 0.06, -1.15, 1.02), mats["wall_light"], col, rot_deg=(0.0, 90.0, 0.0), verts=16, bevel_w=0.003, seg=1)
    lib.add_cyl("Wall_Left_GaugeB", 0.060, 0.04, (-HALF_W + 0.06, -1.92, 0.88), mats["chrome"], col, rot_deg=(0.0, 90.0, 0.0), verts=16, bevel_w=0.003, seg=1)

    # 6. RIGHT WALL (X = +3.60m) + ELEVATED AUTHENTIC STATUS COLUMN (Z = 1.31..2.25m, flush under circuit frieze!)
    lib.add_box("Wall_Right_Main", (0.22, HALF_D * 2 + 0.2, WALL_H + 0.14), (+HALF_W + 0.11, -0.25, WALL_H * 0.5 + 0.07), mats["wall_steel"], col, bevel_w=0.010, seg=1)
    lib.add_box("Wall_Right_Dado", (0.06, HALF_D * 1.85, 0.065), (+HALF_W - 0.025, -0.20, 1.24), mats["wall_sage"], col, bevel_w=0.005, seg=1)
    lib.add_box("Wall_Right_Baseboard", (0.08, HALF_D * 1.9, 0.14), (+HALF_W - 0.03, -0.20, FLOOR_Z + 0.07), mats["wall_dark"], col, bevel_w=0.006, seg=1)
    for py in (-2.10, -0.80, +0.40, +1.85):
        lib.add_box(f"Wall_Right_PilasterLow_{py:+.2f}", (0.075, 0.12, 1.18), (+HALF_W - 0.03, py, FLOOR_Z + 0.60), mats["wall_light"], col, bevel_w=0.007, seg=1)

    # ELEVATED RIGHT-WALL MULTI-COLOR STATUS RACK (exact Z=1.31..2.25m height under right circuit frieze — ep16_49s & uvfa_101s!)
    lib.add_box("WallRight_StatusHousing", (0.11, 0.96, 1.00), (+HALF_W - 0.04, +0.92, 1.76), mats["black_matte"], col, bevel_w=0.009, seg=1)
    lib.add_uv_quad("WallRight_StatusScreen", 0.88, 0.92, (+HALF_W - 0.098, +0.92, 1.76), mats["tex_right_status"], col, normal_dir="-X")


def build_ceiling_and_monitors(mats, col):
    """Build exact Toei 3.18m ceiling: chunky 0.30m twin 'H' skylights, wide 2.65m flat-slat chrome louvers,
    twin 5x5 perforated ventilation plates, 5 deep soffit gusset fins, L-cove lights + 5x3 waffle corner diffusers,
    and flush wedge-mounted overhead monitor pods with Rear-Right Inner = Pod A (Green Ring 'O'!).
    """
    # 1. Central Flat Ceiling Spine Slab (Z = 3.18 -> 3.36m)
    lib.add_box("Ceil_Center_Slab", (SPINE_HW * 2 + 0.28, HALF_D * 2 + 0.36, 0.18), (0.0, 0.0, CEIL_H + 0.09), mats["wall_steel"], col, bevel_w=0.009, seg=1)

    # 2. CHUNKY TWIN 'H'-SHAPED FLUSH SKYLIGHTS (0.30m bold bars, legs at X=±0.62m matching rkyv_wide_183s!)
    for idx, hy in enumerate((-1.08, +1.00)):
        tag = f"Ceil_H{idx + 1}"
        for s_tag, sx in (("L", -1.0), ("R", 1.0)):
            lib.add_box(f"{tag}_Leg_{s_tag}", (0.30, 1.18, 0.020), (sx * 0.62, hy, CEIL_H - 0.005), mats["led_ceiling_h"], col, bevel_w=0.003, seg=1)
            lib.add_box(f"{tag}_Rim_{s_tag}", (0.028, 1.22, 0.024), (sx * 0.785, hy, CEIL_H - 0.007), mats["wall_dark"], col, bevel_w=0.002, seg=1)
        lib.add_box(f"{tag}_Cross", (1.02, 0.30, 0.020), (0.0, hy, CEIL_H - 0.005), mats["led_ceiling_h"], col, bevel_w=0.003, seg=1)

    # 3. WIDE 2.65m FLAT-SLAT CHROME CEILING LOUVER BANKS (exact uvfa_101s & rkyv_wide_183s ceiling signature!)
    for li, ly in enumerate((-2.15, -0.04, +2.06)):
        lib.add_box(f"Ceil_LouverRecess_{li}", (2.68, 0.56, 0.026), (0.0, ly, CEIL_H - 0.004), mats["wall_dark"], col, bevel_w=0.004, seg=1)
        for pi in range(7):
            py = ly - 0.24 + pi * 0.08
            lib.add_box(f"Ceil_LouverSlat_{li}_{pi}", (2.62, 0.036, 0.018), (0.0, py, CEIL_H - 0.020), mats["chrome"], col, bevel_w=0.003, seg=1)

    # 4. 18.7-DEGREE CANTED SIDE CEILING SOFFITS (X = ±1.65 @ Z=3.18 -> X = ±3.60 @ Z=2.52)
    dx = HALF_W - SPINE_HW       # 1.95 m
    dz = CEIL_H - WALL_H         # 0.66 m
    soffit_w = math.hypot(dx, dz) # ~2.06 m
    soffit_ang = math.degrees(math.atan2(dz, dx))  # 18.7 deg!
    mid_x = SPINE_HW + dx * 0.5  # 2.625 m
    mid_z = WALL_H + dz * 0.5    # 2.85 m

    for tag, sx in (("L", -1.0), ("R", 1.0)):
        lib.add_box(
            f"Ceil_Soffit_{tag}",
            (soffit_w + 0.22, HALF_D * 2 + 0.36, 0.18),
            (sx * (mid_x + 0.04), 0.0, mid_z + 0.08),
            mats["wall_steel"], col, rot_deg=(0.0, sx * soffit_ang, 0.0), bevel_w=0.010, seg=1,
        )
        # 5 DEEP ANGLED STRUCTURAL SOFFIT GUSSET FINS along outer ceiling haunches (top-left of rkyv_wide_183s/187s!)
        for fi, fy in enumerate((-2.35, -1.25, -0.15, +0.95, +2.05)):
            lib.add_box(
                f"Ceil_GussetFin_{tag}_{fi}",
                (0.76, 0.075, 0.18),
                (sx * (HALF_W - 0.44), fy, WALL_H + 0.09),
                mats["wall_steel"], col, rot_deg=(0.0, sx * soffit_ang, 0.0), bevel_w=0.008, seg=1,
            )

        # Twin Flush Segmented Linear White Fluorescent Cove Rails running fore-to-aft (rkyv_wide_183s top-right!)
        strip_x = sx * (SPINE_HW + dx * 0.58)
        strip_z = CEIL_H - dz * 0.58 - 0.010
        lib.add_box(f"Ceil_LEDTrack_{tag}", (0.24, HALF_D * 1.80, 0.028), (strip_x, 0.0, strip_z), mats["wall_dark"], col, rot_deg=(0.0, sx * soffit_ang, 0.0), bevel_w=0.003, seg=1)
        lib.add_box(f"Ceil_LEDStrip_{tag}", (0.18, HALF_D * 1.76, 0.020), (strip_x - sx * 0.006, 0.0, strip_z - 0.014), mats["led_ceiling_strip"], col, rot_deg=(0.0, sx * soffit_ang, 0.0), bevel_w=0.002, seg=1)
        for bi in range(-10, 11):
            lib.add_box(
                f"Ceil_LEDBaffle_{tag}_{bi + 10}",
                (0.20, 0.028, 0.030),
                (strip_x - sx * 0.009, bi * 0.27, strip_z - 0.017),
                mats["wall_light"], col, rot_deg=(0.0, sx * soffit_ang, 0.0), bevel_w=0.001, seg=1,
            )

        # NEW TWIN 5x5 PERFORATED SILVER CEILING VENTILATION PLATES (above SPD door & right status wall — rkyv_wide_183s!)
        vent_x = sx * (SPINE_HW + dx * 0.46)
        vent_z = CEIL_H - dz * 0.46 - 0.016
        lib.add_perforated_vent_plate(f"Ceil_PerfVent_{tag}", (vent_x, +0.32, vent_z), (0.0, sx * soffit_ang, 0.0), 0.78, 0.66, mats, col)

        # Clean flush-tucked 5x3 waffle corner diffuser sitting smoothly inside 18.7-deg soffit (ZERO protruding edge or orphaned cove stub!)
        waf_x = sx * (SPINE_HW + dx * 0.50)
        waf_z = CEIL_H - dz * 0.50 + 0.008
        lib.add_waffle_diffuser(f"Ceil_WaffleRear_{tag}", (waf_x, +2.38, waf_z), (0.0, sx * soffit_ang, -sx * 16.0), 0.34, 0.42, mats, col)

    # 5. SYMMETRIC 4-CRT OVERHEAD WEDGE PODS — DEEP FLUSH CEILING SOFFIT SHROUDS (ZERO FLOATING GAP, 100% SYMMETRICAL `ep16_49s`!)
    pod_specs = [
        ("OverheadMon_FL_PodA", (-1.76, -0.62, 2.84), (-22.0,  20.0,  22.0), 0.90, 0.32, mats["tex_mon_a"], False),
        ("OverheadMon_RL_PodB", (-1.24, +1.28, 2.94), (-22.0,  20.0,  18.0), 0.86, 0.32, mats["tex_mon_b"], False),
        ("OverheadMon_RR_PodA", (+1.24, +1.28, 2.94), (-22.0, -20.0, -18.0), 0.86, 0.32, mats["tex_mon_a"], True),
        ("OverheadMon_FR_PodB", (+1.76, -0.62, 2.84), (-22.0, -20.0, -22.0), 0.90, 0.32, mats["tex_mon_b"], True),
    ]
    col_crts = lib.get_col("02B_Overhead_CRTs")
    for pname, pos, rot_deg, pw, ph, tmat, flip_u in pod_specs:
        housing = lib.add_box(f"{pname}_Box", (pw + 0.07, 0.16, ph + 0.07), pos, mats["black_matte"], col, rot_deg=rot_deg, bevel_w=0.009, seg=1)
        scr = lib.add_uv_quad(f"{pname}_Screen", pw, ph, (0.0, -0.083, 0.0), tmat, col_crts, normal_dir="-Y", flip_u=flip_u)
        scr.parent = housing
        # Deep angled dark metallic ceiling-integration shroud reaching solidly into the 18.7-deg soffit (ZERO detached gap!)
        wedge = lib.add_box(f"{pname}_WedgeMount", (pw * 0.92, 0.28, 0.42), (0.0, 0.08, ph * 0.5 + 0.18), mats["wall_dark"], col, bevel_w=0.008, seg=1)
        wedge.parent = housing


def build_emblem_and_circuitry(mats, col):
    """Build the Giant Ceiling-Touching Hexagonal POLICE Crest (R=0.90m, Z=2.38m) + Glowing Chin Slit
    AND Continuous '\___/' Glowing White Circuit Frieze Cradle on 1.8cm Sculpted Silver Molding Channel!
    """
    # 1. GIANT HEXAGONAL BACKLIT PLAQUE + 3D SHIELD 'POLICE' CREST (top edge Z=3.16m touching ceiling!)
    crest_z = 2.38
    crest_y = HALF_D - 0.10
    R_hex = 0.90  # Flat-top height = 2 * 0.90 * sin(60) = 1.559m -> Z = 1.60 -> 3.16m (touches 3.18m ceiling!)
    hex_pts = [(R_hex * math.cos(math.radians(a)), R_hex * math.sin(math.radians(a))) for a in (0, 60, 120, 180, 240, 300)]

    # Backlit luminous halo behind plaque (dimmed cleanly to 0 in Battle Mode)
    hex_halo = [(x * 1.035, y * 1.035) for x, y in hex_pts]
    lib.add_prism_extrude("Crest_Hex_HaloGlow", hex_halo, 0.045, "Y", (0.0, HALF_D - 0.028, crest_z), mats["led_crest_halo"], col, bevel_w=0.004, seg=1)
    # Wide 10cm chamfered silver outer hexagonal bevel frame + recessed dark chamfer ring + medium-steel inner hex (`DekaBaseRobo_Cockpit.png`!)
    lib.add_prism_extrude("Crest_Hex_Plaque", hex_pts, 0.11, "Y", (0.0, crest_y, crest_z), mats["plaque_white"], col, bevel_w=0.036, seg=2)
    hex_groove = [(x * 0.88, y * 0.88) for x, y in hex_pts]
    lib.add_prism_extrude("Crest_Hex_InnerGroove", hex_groove, 0.026, "Y", (0.0, crest_y - 0.052, crest_z), mats["wall_dark"], col, bevel_w=0.004, seg=1)
    # Light-steel inner hexagon field so the black POLICE shield outline POPS crisply just like `DekaBaseRobo_Cockpit.png`!
    hex_in = [(x * 0.83, y * 0.83) for x, y in hex_pts]
    lib.add_prism_extrude("Crest_Hex_InnerField", hex_in, 0.022, "Y", (0.0, crest_y - 0.059, crest_z), mats["wall_light"], col, bevel_w=0.006, seg=1)
    # SIGNATURE GLOWING WHITE HORIZONTAL CHIN SLIT LIGHT right beneath shield point (raised +5cm to peek cleanly over #1!)
    lib.add_box("Crest_Chin_LightSlit", (0.72, 0.032, 0.042), (0.0, crest_y - 0.068, crest_z - 0.59), mats["led_ceiling_strip"], col, bevel_w=0.003, seg=1)

    # Enlarged 3D Shield strictly matched to 1.22m decal (zero ghost overhang!)
    s_sc = 1.24
    shield_pts = [
        ( 0.00 * s_sc,  0.465 * s_sc), ( 0.24 * s_sc,  0.435 * s_sc), ( 0.41 * s_sc,  0.375 * s_sc), ( 0.45 * s_sc,  0.310 * s_sc),
        ( 0.45 * s_sc,  0.140 * s_sc), ( 0.41 * s_sc, -0.040 * s_sc), ( 0.34 * s_sc, -0.210 * s_sc), ( 0.21 * s_sc, -0.360 * s_sc),
        ( 0.00 * s_sc, -0.465 * s_sc), (-0.21 * s_sc, -0.360 * s_sc), (-0.34 * s_sc, -0.210 * s_sc), (-0.41 * s_sc, -0.040 * s_sc),
        (-0.45 * s_sc,  0.140 * s_sc), (-0.45 * s_sc,  0.310 * s_sc), (-0.41 * s_sc,  0.375 * s_sc), (-0.24 * s_sc,  0.435 * s_sc),
    ]
    lib.add_prism_extrude("Crest_Shield_3DBacking", shield_pts, 0.038, "Y", (0.0, crest_y - 0.072, crest_z + 0.02), mats["wall_dark"], col, bevel_w=0.007, seg=1)
    lib.add_uv_quad("Crest_Shield_Decal", 1.21, 1.21, (0.0, crest_y - 0.094, crest_z + 0.02), mats["tex_police_crest"], col, normal_dir="-Y")

    # 2. CONTINUOUS SEAMLESS MITERED '\___/' GLOWING WHITE CIRCUIT FRIEZE CRADLE (`band_h=0.35m` matching rkyv_wide_135s/183s!)
    band_h = 0.35

    def add_sculpted_circuit(name, p0, p1, tex_mat, normal_inward, tile_world=True):
        v0, v1 = Vector(p0), Vector(p1)
        mid = (v0 + v1) * 0.5
        diff = v1 - v0
        length = diff.length
        n = Vector(normal_inward).normalized()
        ux = diff.normalized()
        uy = -n
        uz = ux.cross(uy).normalized()
        ux = uy.cross(uz).normalized()
        basis = Matrix((
            (ux.x, uy.x, uz.x, 0.0),
            (ux.y, uy.y, uz.y, 0.0),
            (ux.z, uy.z, uz.z, 0.0),
            (0.0,  0.0,  0.0,  1.0),
        ))
        rot_deg = tuple(math.degrees(a) for a in basis.to_euler("XYZ"))
        u_sc = max(0.32, length / 2.05) if tile_world else 1.0
        # Authentic `rkyv_wide_135s.jpg` / `DekaBaseRobo_Cockpit.png` wide beveled satin-silver channel rail + dark recessed lip!
        chan = lib.add_box(f"{name}_SilverRail", (length + 0.012, 0.018, band_h + 0.078), mid + n * 0.003, mats["wall_light"], col, rot_deg=rot_deg, bevel_w=0.005, seg=2)
        recess = lib.add_box(f"{name}_Molding", (length + 0.006, 0.010, band_h + 0.022), (0.0, -0.007, 0.0), mats["wall_dark"], col, bevel_w=0.002, seg=1)
        recess.parent = chan
        q = lib.add_uv_quad_tiled(f"{name}_Glow", length + 0.008, band_h, (0.0, -0.014, 0.0), tex_mat, col, normal_dir="-Y", u_scale=u_sc)
        q.parent = chan
        return chan

    def add_rear_glow_only(name, p0, p1, tex_mat, y_off=-0.052):
        v0, v1 = Vector(p0), Vector(p1)
        mid = (v0 + v1) * 0.5
        d_vec = v1 - v0
        length = d_vec.length
        ux = d_vec.normalized()
        uy = Vector((0.0, 1.0, 0.0))
        uz = ux.cross(uy).normalized()
        ux = uy.cross(uz).normalized()
        basis = Matrix((
            (ux.x, uy.x, uz.x, 0.0),
            (ux.y, uy.y, uz.y, 0.0),
            (ux.z, uy.z, uz.z, 0.0),
            (0.0,  0.0,  0.0,  1.0),
        ))
        rot_deg = tuple(math.degrees(a) for a in basis.to_euler("XYZ"))
        u_sc = max(0.32, length / 2.05)
        return lib.add_uv_quad_tiled(f"{name}_Glow", length + 0.006, band_h, (mid.x, HALF_D + y_off, mid.z), tex_mat, col, rot_deg=rot_deg, normal_dir="-Y", u_scale=u_sc)

    def miter_cradle_poly(half_h):
        # Mathematically exact constant-thickness miter polygon along rear `\___/` (k = (1 - 0.6441) / 0.7649 = 0.4653)!
        k = 0.4653 * half_h
        top = [(-CHAM_X, 1.93 + half_h), (-1.14 + k, 1.93 + half_h), (-0.66 + k, 1.36 + half_h),
               (+0.66 - k, 1.36 + half_h), (+1.14 - k, 1.93 + half_h), (+CHAM_X, 1.93 + half_h)]
        bot = [(+CHAM_X, 1.93 - half_h), (+1.14 + k, 1.93 - half_h), (+0.66 + k, 1.36 - half_h),
               (-0.66 - k, 1.36 - half_h), (-1.14 - k, 1.93 - half_h), (-CHAM_X, 1.93 - half_h)]
        return top + bot

    # A) LEFT WALL (X = -3.58m, Z = 2.32m): Front jog -> Bold Hollow 'SPD' over corrugated silver door -> Corner drop!
    add_sculpted_circuit("Circuit_Left_FrontJog", (-HALF_W + 0.02, -2.70, 2.04), (-HALF_W + 0.02, -1.25, 2.32), mats["tex_circuit_rear"], (+1, 0, 0), tile_world=True)
    add_sculpted_circuit("Circuit_Left_SPD",      (-HALF_W + 0.02, -1.25, 2.32), (-HALF_W + 0.02, +1.68, 2.32), mats["tex_circuit_spd"],  (+1, 0, 0), tile_world=False)
    add_sculpted_circuit("Circuit_Left_RearStub", (-HALF_W + 0.022, +1.68, 2.32), (-HALF_W + 0.022, +2.08, 2.32), mats["tex_circuit_rear"], (+1, 0, 0), tile_world=True)
    # 45-degree rear-left corner drop down to Z = 1.93m!
    add_sculpted_circuit("Circuit_CornerRL_Drop", (-HALF_W + 0.05, +2.08, 2.32), (-CHAM_X, HALF_D - 0.04, 1.93), mats["tex_circuit_rear"], (+0.707, -0.707, 0), tile_world=True)

    # B) REAR WALL (Y = +3.16m): SINGLE SEAMLESS MITERED '\___/' SILVER CHANNEL RAIL + DARK RECESS + FLUSH CIRCUIT QUADS (0 PROTRUDING CORNERS!)
    lib.add_prism_extrude("Circuit_Rear_UnifiedSilverRail", miter_cradle_poly((band_h + 0.074) * 0.5), 0.018, "Y", (0.0, HALF_D - 0.036, 0.0), mats["wall_light"], col, bevel_w=0.004, seg=2)
    lib.add_prism_extrude("Circuit_Rear_UnifiedDarkChannel", miter_cradle_poly((band_h + 0.018) * 0.5), 0.010, "Y", (0.0, HALF_D - 0.044, 0.0), mats["wall_dark"], col, bevel_w=0.002, seg=1)
    add_rear_glow_only("Circuit_Rear_LeftOuter", (-CHAM_X, 0.0, 1.93), (-1.14, 0.0, 1.93), mats["tex_circuit_rear"], y_off=-0.052)
    add_rear_glow_only("Circuit_Rear_LeftDrop",  (-1.14,   0.0, 1.93), (-0.66, 0.0, 1.36), mats["tex_circuit_rear"], y_off=-0.054)
    add_rear_glow_only("Circuit_Rear_CradleBot", (-0.66,   0.0, 1.36), (+0.66, 0.0, 1.36), mats["tex_circuit_rear"], y_off=-0.052)
    lib.add_box("Circuit_Rear_CenterNodeL", (0.042, 0.022, 0.22), (-0.045, HALF_D - 0.062, 1.54), mats["led_ceiling_strip"], col, bevel_w=0.002, seg=1)
    lib.add_box("Circuit_Rear_CenterNodeR", (0.042, 0.022, 0.22), (+0.045, HALF_D - 0.062, 1.54), mats["led_ceiling_strip"], col, bevel_w=0.002, seg=1)
    add_rear_glow_only("Circuit_Rear_RightRise", (+0.66,   0.0, 1.36), (+1.14, 0.0, 1.93), mats["tex_circuit_rear"], y_off=-0.054)
    add_rear_glow_only("Circuit_Rear_RightOuter",(+1.14,   0.0, 1.93), (+CHAM_X, 0.0, 1.93), mats["tex_circuit_rear"], y_off=-0.052)

    # C) RIGHT WALL (X = +3.58m, Z = 2.32m — sits cleanly RIGHT ABOVE the elevated Right Status Column Z=1.31..2.25m!)
    add_sculpted_circuit("Circuit_CornerRR_Rise", (+CHAM_X, HALF_D - 0.04, 1.93), (+HALF_W - 0.05, +2.08, 2.32), mats["tex_circuit_rear"], (-0.707, -0.707, 0), tile_world=True)
    add_sculpted_circuit("Circuit_Right_Main",    (+HALF_W - 0.02, +2.08, 2.32), (+HALF_W - 0.02, -1.25, 2.32), mats["tex_circuit_rear"], (-1, 0, 0), tile_world=True)
    add_sculpted_circuit("Circuit_Right_FrontJog",(+HALF_W - 0.02, -1.25, 2.32), (+HALF_W - 0.02, -2.70, 2.04), mats["tex_circuit_rear"], (-1, 0, 0), tile_world=True)


def build_front_hexagonal_viewport(mats, col):
    """Build exact ep16_1s Front Hexagonal Panoramic Viewport matched to the tighter 7.20x3.18m envelope."""
    vy = -HALF_D
    # Aperture: X in [-2.12, +2.12] (4.24m wide), Z in [1.00, 2.74] (1.74m tall), 45-deg corners!
    lib.add_box("FrontWall_LowerApron", (HALF_W * 2 + 0.4, 0.30, 1.00), (0.0, vy - 0.13, 0.50), mats["wall_steel"], col, bevel_w=0.012, seg=1)
    lib.add_box("FrontWall_SillTrim",   (HALF_W * 2 + 0.2, 0.38, 0.095), (0.0, vy - 0.08, 1.00), mats["wall_dark"], col, bevel_w=0.008, seg=1)
    for vx in (-1.95, -0.82, +0.82, +1.95):
        lib.add_box(f"FrontWall_LowerPanel_{vx:+.2f}", (0.96, 0.036, 0.66), (vx, vy + 0.03, 0.54), mats["wall_light"], col, bevel_w=0.007, seg=1)
        for sl in range(4):
            lib.add_box(f"FrontWall_VentSlat_{vx:+.2f}_{sl}", (0.74, 0.026, 0.048), (vx, vy + 0.052, 0.34 + sl * 0.12), mats["wall_dark"], col, bevel_w=0.002, seg=1)
    lib.add_box("FrontWall_CenterRecess", (0.64, 0.04, 0.68), (0.0, vy + 0.03, 0.54), mats["wall_dark"], col, bevel_w=0.007, seg=1)

    lib.add_box("FrontWall_UpperHeader", (HALF_W * 2 + 0.4, 0.30, 0.62), (0.0, vy - 0.13, 3.05), mats["wall_steel"], col, bevel_w=0.012, seg=1)
    lib.add_box("FrontWall_HeaderTrim",  (HALF_W * 2 + 0.2, 0.38, 0.095), (0.0, vy - 0.08, 2.74), mats["wall_dark"], col, bevel_w=0.008, seg=1)

    for tag, sx in (("L", -1.0), ("R", 1.0)):
        cw = (HALF_W + 0.20) - 2.12
        lib.add_box(f"FrontWall_Cheek_{tag}", (cw, 0.30, 1.78), (sx * (2.12 + cw * 0.5), vy - 0.13, 1.87), mats["wall_steel"], col, bevel_w=0.012, seg=1)
        tri_top = [(0.0, 0.0), (sx * 0.68, 0.0), (sx * 0.68, -0.68)]
        lib.add_prism_extrude(f"FrontWall_HexCornerTop_{tag}", tri_top, 0.34, "Y", (sx * 1.44, vy - 0.11, 2.74), mats["wall_dark"], col, bevel_w=0.010, seg=1)
        tri_bot = [(0.0, 0.0), (sx * 0.68, 0.0), (sx * 0.68, +0.68)]
        lib.add_prism_extrude(f"FrontWall_HexCornerBot_{tag}", tri_bot, 0.34, "Y", (sx * 1.44, vy - 0.11, 1.00), mats["wall_dark"], col, bevel_w=0.010, seg=1)
        lib.add_box(f"FrontWall_HexBevelTop_{tag}", (0.98, 0.14, 0.07), (sx * 1.78, vy + 0.02, 2.40), mats["wall_light"], col, rot_deg=(0.0, sx * 45.0, 0.0), bevel_w=0.007, seg=1)
        lib.add_box(f"FrontWall_HexBevelBot_{tag}", (0.98, 0.14, 0.07), (sx * 1.78, vy + 0.02, 1.34), mats["wall_light"], col, rot_deg=(0.0, -sx * 45.0, 0.0), bevel_w=0.007, seg=1)
        lib.add_box(f"FrontWall_CheekLight_{tag}", (0.10, 0.04, 0.96), (sx * 2.82, vy + 0.04, 1.87), mats["led_ceiling_strip"], col, bevel_w=0.003, seg=1)
        lib.add_box(f"FrontWall_CheekFrame_{tag}", (0.20, 0.06, 1.12), (sx * 2.82, vy + 0.02, 1.87), mats["wall_dark"], col, bevel_w=0.007, seg=1)

    lib.add_uv_quad("FrontViewport_GlassPane", 4.30, 1.76, (0.0, vy - 0.16, 1.87), mats["glass_viewport"], col, normal_dir="+Y")
    lib.add_uv_quad("FrontViewport_HUD_Reticle", 4.08, 1.70, (0.0, vy + 0.04, 1.87), mats["tex_hud_reticle"], col, normal_dir="+Y")


def main():
    lib.clear_scene_safe()
    mats = lib.create_cockpit_materials()
    for m in mats.values():
        m.use_fake_user = True

    col_ref   = lib.get_col("00_Cockpit_References")
    col_shell = lib.get_col("01_Architecture_Shell")
    col_ceil  = lib.get_col("02_Ceiling_Monitors")
    col_emb   = lib.get_col("03_Emblem_Circuitry")
    col_vp    = lib.get_col("07_Front_Viewport_HUD")

    load_reference_planes(col_ref)
    build_floor_and_walls(mats, col_shell)
    build_ceiling_and_monitors(mats, col_ceil)
    build_emblem_and_circuitry(mats, col_emb)
    build_front_hexagonal_viewport(mats, col_vp)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    n_objs = len(bpy.data.objects)
    n_verts = sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH")
    print(f"COCKPIT_PART1_PASS3_OK: objects={n_objs} base_verts={n_verts}")


if __name__ == "__main__":
    main()
