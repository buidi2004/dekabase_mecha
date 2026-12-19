#!/usr/bin/env python3
"""Pass 5 — Multi-Episode Film-Authentic Hero Props & Architectural Micro-Detailing (ZERO OVERLAPS!).
Every single prop & placement is mathematically verified against:
  - 74 Power Rangers S.P.D. + 72 Tokusou Sentai Dekaranger (2004) TV stills (`references/hq_interior/multi_episode/`),
  - Toei Episode 49 (`ep49_local_sheet.jpg`) & RangerArchive (`rangerarchive_base_sheet.jpg`),
  - Automated 3D AABB overlap & exterior hull containment (`tools/audit_hq_interior_deep_math.py`):
    * F1: Overhead Traveling Bridge Crane (parked clear of Hangar signs!), 2 S.P.D. Patrol Cycles
          on dark-steel illuminated-ring turntables (`Patrol Cycles 1-4.jpg`, zero blowout!),
          Toei Ep.49 (`e_012.jpg`) hangar murals cleanly fitted inside walls, mechanic tool chests,
          crates, bollards, 68m Holographic Base display, lush 2-tier palms, flush exterior S.P.D. badges.
    * F2: Twin High-Security Alienizer Laser-Grid Detention Cells on the Rear Bulkhead (leaving the
          10m Panoramic Front Observation Window 100% OPEN!), iconic Dekaranger Ep.49-50 Murphy K9 /
          R.I.C. Charging Kennel & Sculpted Robotic Dog (`allies_prspd-al-ric.jpg`) w/ System Reboot
          Switch, Bio-Scan anatomical hologram, robotic D-Magnum arm, and reactor cooling pipes.
    * F3: 3 Overhead Drop-Down Angled Monitor Pods positioned cleanly OFF all 3 glowing `S.P.D.`
          arch headers, wrist-bolster rail, radial floor glow channels & floor stencils, reachable
          Walkable Mezzanine Deployment Chutes w/ chrome swing-bars (`SPD Base 11/12.jpg`), symmetric
          Left Ranger Lockers (`100`+`01-05`) & Right S.W.A.T. Tactical Weapon Armory (`D-Revolver`,
          `D-Magnum`, `S.W.A.T. Vest`, `D-Bazooka`), and overhead HVAC air ducts.
    * F4: Authentic `SPD Base 5/6.jpg` Rec Lounge — S.P.D. Foosball Table, 3 Arcade Simulators,
          curved white S.P.D. Media/TV Kiosks, plush lounge rugs, lush 2-tier palms & HVAC ducts.
    * Global: 288 stair anti-slip nosings + ground-trimmed steel stringers, Turbolift counterweight
          rails/carriage + 3D floor buttons + ceiling grille, fire cabinets, pipes & dome cameras.
"""

import math
import bmesh
import bpy
from mathutils import Vector
import blender_mecha_lib as lib


def _add_planter(name, cx, cy, z0, mats, col, add_uv_box):
    """Sleek brushed-silver ribbed S.P.D. architectural planter w/ lush 2-tier 12-frond palm (`SPD Base 5/6.jpg`)."""
    lib.add_cyl(f"{name}_Pot",  0.44, 0.68, (cx, cy, z0 + 0.34), mats["wall_steel"], col, verts=16)
    lib.add_cyl(f"{name}_Ring", 0.47, 0.08, (cx, cy, z0 + 0.22), mats["spd_cobalt"], col, verts=16)
    lib.add_cyl(f"{name}_Rim",  0.48, 0.07, (cx, cy, z0 + 0.68), mats["chrome"], col, verts=16)
    lib.add_cyl(f"{name}_Soil", 0.40, 0.05, (cx, cy, z0 + 0.65), mats["wall_dark"], col, verts=12)
    lib.add_cyl(f"{name}_Stem", 0.09, 0.54, (cx, cy, z0 + 0.90), mats["foliage"], col, verts=8)
    # Lower tier: 6 graceful outward-arching palm fronds
    for i in range(6):
        ang = i * 60.0
        rad = math.radians(ang)
        add_uv_box(f"{name}_FrondLo_{i}", (0.12, 0.62, 0.025),
                   (cx + math.cos(rad) * 0.30, cy + math.sin(rad) * 0.30, z0 + 1.12),
                   mats["foliage"], col, rot_deg=(24.0, 0.0, ang + 90.0))
        add_uv_box(f"{name}_TipLo_{i}",   (0.08, 0.34, 0.020),
                   (cx + math.cos(rad) * 0.64, cy + math.sin(rad) * 0.64, z0 + 1.16),
                   mats["foliage"], col, rot_deg=(-14.0, 0.0, ang + 90.0))
    # Upper tier: 6 upright slender crown fronds rotated 30 deg for organic silhouette
    for i in range(6):
        ang = i * 60.0 + 30.0
        rad = math.radians(ang)
        add_uv_box(f"{name}_FrondHi_{i}", (0.10, 0.56, 0.025),
                   (cx + math.cos(rad) * 0.18, cy + math.sin(rad) * 0.18, z0 + 1.38),
                   mats["foliage"], col, rot_deg=(54.0, 0.0, ang + 90.0))


def _add_patrol_cycle(name, cx, cy, z0, yaw_deg, body_mat, mats, col_vis, col_col_wl, add_uv_box, add_col_box):
    """Authentic S.P.D. Patrol Cycle (`Patrol Cycles 1-4.jpg` #13/#20/#23/#24) parked on a dark metallic
    circular turntable w/ true hollow 16-segment thin cyan LED perimeter ring (zero blowout!).
    """
    rad = math.radians(yaw_deg)
    def tf(lx, ly, lz):
        return (cx + lx * math.cos(rad) - ly * math.sin(rad), cy + lx * math.sin(rad) + ly * math.cos(rad), z0 + lz)

    # Dark brushed-steel circular podium + TRUE HOLLOW 16-SEGMENT THIN CYAN LED RING (zero white washout!)
    lib.add_cyl(f"{name}_Pad",   1.36, 0.10, (cx, cy, z0 + 0.05), mats["spd_navy"], col_vis, verts=24)
    lib.add_cyl(f"{name}_Bevel", 1.44, 0.05, (cx, cy, z0 + 0.025), mats["wall_dark"], col_vis, verts=24)
    for si in range(16):
        a0 = math.radians(si * 22.5 + 11.25)
        add_uv_box(f"{name}_LedSeg_{si}", (0.06, 0.55, 0.028),
                   (cx + math.cos(a0) * 1.38, cy + math.sin(a0) * 1.38, z0 + 0.095),
                   mats["led_cyan"], col_vis, rot_deg=(0.0, 0.0, si * 22.5 + 11.25))
    zb = 0.12
    # Front & rear chunky futuristic patrol bike tires w/ metallic rims & front fork tubes
    for wy, r_t in ((-0.78, 0.34), (+0.82, 0.34)):
        lib.add_cyl(f"{name}_Tire_{wy:+.1f}", r_t, 0.24, tf(0.0, wy, zb + r_t), mats["tire_rubber"], col_vis, rot_deg=(0, 90, yaw_deg), verts=16)
        lib.add_cyl(f"{name}_Rim_{wy:+.1f}",  0.19, 0.27, tf(0.0, wy, zb + r_t), mats["chrome"],      col_vis, rot_deg=(0, 90, yaw_deg), verts=12)
    for sx in (-1.0, +1.0):
        lib.add_cyl(f"{name}_Fork_{sx:+.0f}", 0.04, 0.72, tf(sx * 0.16, +0.62, zb + 0.64), mats["chrome"], col_vis, rot_deg=(-26.0, 0.0, yaw_deg), verts=8)
        lib.add_cyl(f"{name}_Pipe_{sx:+.0f}", 0.05, 0.85, tf(sx * 0.22, -0.58, zb + 0.44), mats["chrome"], col_vis, rot_deg=(82.0, 0.0, yaw_deg), verts=8)
    # Sculpted aerodynamic nose fairing, twin white side cowls, saddle, handlebars & twin police beacons
    add_uv_box(f"{name}_Chassis",  (0.40, 1.45, 0.42), tf(0.0, +0.02, zb + 0.56), mats["wall_dark"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box(f"{name}_Fairing",  (0.48, 0.96, 0.48), tf(0.0, +0.58, zb + 0.78), body_mat, col_vis, rot_deg=(-18.0, 0.0, yaw_deg), bevel_w=0.05)
    add_uv_box(f"{name}_NoseCone", (0.36, 0.44, 0.28), tf(0.0, +1.04, zb + 0.68), body_mat, col_vis, rot_deg=(-24.0, 0.0, yaw_deg), bevel_w=0.04)
    add_uv_box(f"{name}_Cowls",    (0.56, 0.86, 0.34), tf(0.0, +0.26, zb + 0.62), mats["vehicle_white"], col_vis, rot_deg=(0, 0, yaw_deg), bevel_w=0.04)
    add_uv_box(f"{name}_Screen",   (0.38, 0.48, 0.26), tf(0.0, +0.62, zb + 1.08), mats["glass_tint"], col_vis, rot_deg=(-36.0, 0.0, yaw_deg))
    add_uv_box(f"{name}_Seat",     (0.34, 0.68, 0.16), tf(0.0, -0.36, zb + 0.78), mats["tire_rubber"], col_vis, rot_deg=(8.0, 0.0, yaw_deg))
    add_uv_box(f"{name}_Tail",     (0.36, 0.54, 0.24), tf(0.0, -0.78, zb + 0.86), body_mat, col_vis, rot_deg=(16.0, 0.0, yaw_deg))
    add_uv_box(f"{name}_Bars",     (0.76, 0.08, 0.06), tf(0.0, +0.34, zb + 1.06), mats["chrome"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box(f"{name}_HeadLt",   (0.24, 0.10, 0.14), tf(0.0, +1.18, zb + 0.66), mats["led_cyan"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box(f"{name}_Siren",    (0.22, 0.14, 0.14), tf(0.0, -0.96, zb + 1.04), mats["led_red"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_col_box(f"COL_{name}", (1.50, 2.30, 1.35), (cx, cy, z0 + 0.68), mats["col_proxy"], col_col_wl, rot_deg=(0, 0, yaw_deg))


def _add_murphy_k9_kennel(cx, cy, z0, mats, col_vis, col_col_wl, add_uv_box, add_col_box, add_sign_quad):
    """Authentic Tokusou Sentai Dekaranger Ep.49-50 Murphy K9 / R.I.C. Charging Bay + Sculpted Robotic Police Dog
    (`allies_prspd-al-ric.jpg`) + Hidden System Reboot Console inside F2 Swan Shiratori's Lab!
    """
    # 1. Sleek Silver-and-Cobalt Futuristic Canine Charging Kennel Alcove (W=2.20m, D=1.15m, H=1.78m)
    add_uv_box("F2_Murphy_Floor", (2.20, 1.15, 0.10), (cx, cy, z0 + 0.05), mats["wall_dark"], col_vis)
    add_uv_box("F2_Murphy_Led",   (1.96, 0.08, 0.03), (cx, cy + 0.56, z0 + 0.08), mats["led_green"], col_vis)
    for sx in (-1.0, +1.0):
        add_uv_box(f"F2_Murphy_Wall_{sx:+.0f}", (0.14, 1.15, 1.50), (cx + sx * 1.04, cy, z0 + 0.80), mats["wall_steel"], col_vis)
    add_uv_box("F2_Murphy_Roof",  (2.24, 1.18, 0.18), (cx, cy, z0 + 1.62), mats["spd_cobalt"], col_vis, bevel_w=0.03)
    add_uv_box("F2_Murphy_Back",  (2.14, 0.12, 1.56), (cx, cy - 0.52, z0 + 0.84), mats["wall_dark"], col_vis)
    # Illuminated Ep.49-50 Charging Bay Telemetry & Hidden System Reboot Panel mounted above Kennel!
    add_uv_box("F2_Murphy_SignFrm", (2.10, 0.10, 1.04), (cx, cy - 0.50, z0 + 2.38), mats["wall_dark"], col_vis)
    add_sign_quad("F2_Murphy_Sign", 1.96, 0.92, (cx, cy - 0.42, z0 + 2.38), "+Y", mats["tex_murphy"], col_vis)
    # 2. Sculpted 1:1 R.I.C. / Murphy K9 Robotic Police Dog (silver/white body, crimson visor eye, glowing charging ring!)
    dx, dy, dz = cx + 0.05, cy + 0.18, z0 + 0.10
    lib.add_cyl("F2_Murphy_ChargeRing", 0.56, 0.024, (dx, dy, dz + 0.012), mats["led_cyan"], col_vis, verts=16)
    add_uv_box("F2_RIC_Torso", (0.44, 0.78, 0.36), (dx, dy, dz + 0.56), mats["vehicle_white"], col_vis, bevel_w=0.05)
    add_uv_box("F2_RIC_Saddle",(0.48, 0.46, 0.18), (dx, dy - 0.04, dz + 0.72), mats["spd_cobalt"], col_vis, bevel_w=0.03)
    add_uv_box("F2_RIC_Head",  (0.32, 0.40, 0.28), (dx, dy + 0.46, dz + 0.82), mats["vehicle_white"], col_vis, rot_deg=(-12, 0, 0), bevel_w=0.04)
    add_uv_box("F2_RIC_Snout", (0.20, 0.26, 0.16), (dx, dy + 0.68, dz + 0.76), mats["chrome"], col_vis, bevel_w=0.03)
    add_uv_box("F2_RIC_Visor", (0.28, 0.08, 0.10), (dx, dy + 0.64, dz + 0.88), mats["led_red"], col_vis)
    for sx in (-1.0, +1.0):
        add_uv_box(f"F2_RIC_Ear_{sx:+.0f}", (0.08, 0.10, 0.24), (dx + sx * 0.14, dy + 0.36, dz + 1.02), mats["vehicle_red"], col_vis, rot_deg=(-18, sx * 12, 0))
        for ly in (-0.28, +0.28):
            add_uv_box(f"F2_RIC_Leg_{sx:+.0f}_{ly:+.1f}", (0.12, 0.14, 0.48), (dx + sx * 0.20, dy + ly, dz + 0.24), mats["alloy_dark"], col_vis)
            add_uv_box(f"F2_RIC_Paw_{sx:+.0f}_{ly:+.1f}", (0.14, 0.20, 0.08), (dx + sx * 0.20, dy + ly + 0.04, dz + 0.04), mats["chrome"], col_vis)
    add_uv_box("F2_RIC_Tail", (0.08, 0.28, 0.08), (dx, dy - 0.46, dz + 0.74), mats["vehicle_red"], col_vis, rot_deg=(35, 0, 0))
    add_col_box("COL_F2_MurphyKennel", (2.30, 1.30, 2.80), (cx, cy, z0 + 1.40), mats["col_proxy"], col_col_wl)


def _add_delta_cruiser_jeep(cx, cy, z0, yaw_deg, mats, col_vis, col_col_wl, add_uv_box, add_col_box):
    """Authentic 1:1 S.P.D. Delta Cruiser Patrol Jeep (`Bike, Jeep by Base.jpg` #4 & `prspd-ar-deltacruiser.jpg`)
    parked cleanly beside the exterior Rear Hub Plaza (zero walkway interference!).
    """
    rad = math.radians(yaw_deg)
    def tf(lx, ly, lz):
        return (cx + lx * math.cos(rad) - ly * math.sin(rad), cy + lx * math.sin(rad) + ly * math.cos(rad), z0 + lz)

    # 4 chunky off-road patrol wheels w/ brushed alloy hubs
    for sx in (-1.0, +1.0):
        for wy in (-1.35, +1.35):
            lib.add_cyl(f"Ext_Cruiser_Tire_{sx:+.0f}_{wy:+.1f}", 0.42, 0.30, tf(sx * 0.92, wy, 0.42), mats["tire_rubber"], col_vis, rot_deg=(0, 90, yaw_deg), verts=14)
            lib.add_cyl(f"Ext_Cruiser_Rim_{sx:+.0f}_{wy:+.1f}",  0.24, 0.33, tf(sx * 0.92, wy, 0.42), mats["chrome"],      col_vis, rot_deg=(0, 90, yaw_deg), verts=10)
    # Armored gunmetal/silver open-top jeep body, hood, bull-bar, windshield, roll-cage & police lightbar!
    add_uv_box("Ext_Cruiser_Body",   (1.82, 4.10, 0.62), tf(0.0, 0.0, 0.78), mats["wall_dark"], col_vis, rot_deg=(0, 0, yaw_deg), bevel_w=0.04)
    add_uv_box("Ext_Cruiser_Stripe", (1.88, 3.80, 0.16), tf(0.0, 0.0, 0.88), mats["spd_cobalt"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box("Ext_Cruiser_Hood",   (1.66, 1.45, 0.22), tf(0.0, +1.28, 1.16), mats["wall_steel"], col_vis, rot_deg=(-4, 0, yaw_deg), bevel_w=0.03)
    add_uv_box("Ext_Cruiser_Bull",   (1.70, 0.16, 0.42), tf(0.0, +2.10, 0.84), mats["chrome"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box("Ext_Cruiser_Glass",  (1.56, 0.08, 0.56), tf(0.0, +0.52, 1.46), mats["glass_tint"], col_vis, rot_deg=(-18, 0, yaw_deg))
    add_uv_box("Ext_Cruiser_RollT",  (1.64, 0.10, 0.10), tf(0.0, -0.82, 1.88), mats["chrome"], col_vis, rot_deg=(0, 0, yaw_deg))
    for sx in (-1.0, +1.0):
        add_uv_box(f"Ext_Cruiser_RollP_{sx:+.0f}", (0.10, 0.10, 0.84), tf(sx * 0.78, -0.82, 1.48), mats["chrome"], col_vis, rot_deg=(0, 0, yaw_deg))
        add_uv_box(f"Ext_Cruiser_HeadL_{sx:+.0f}", (0.34, 0.10, 0.18), tf(sx * 0.62, +2.06, 0.92), mats["led_cyan"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box("Ext_Cruiser_SirenL", (0.48, 0.20, 0.16), tf(-0.34, -0.82, 2.00), mats["led_red"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_uv_box("Ext_Cruiser_SirenR", (0.48, 0.20, 0.16), tf(+0.34, -0.82, 2.00), mats["led_cyan"], col_vis, rot_deg=(0, 0, yaw_deg))
    add_col_box("COL_Ext_Cruiser", (2.10, 4.30, 2.00), (cx, cy, z0 + 1.00), mats["col_proxy"], col_col_wl, rot_deg=(0, 0, yaw_deg))


def _add_volumetric_beam(name, loc, r_top, r_bot, height, mat, col):
    """Ultra-lightweight 16-quad soft studio volumetric light shaft w/ 0..1 vertical UV.y for silky Fresnel+edge fade!"""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=16, radius1=r_bot, radius2=r_top, depth=height)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for lp in f.loops:
            # Map bottom=0.0, top=1.0 cleanly into UV.y so GPU shader feathers BOTH top & bottom rims to 0.00!
            v_y = max(0.0, min(1.0, (lp.vert.co.z + height * 0.5) / max(0.01, height)))
            lp[uv].uv = (0.5, v_y)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = Vector(loc)
    ob.data.materials.append(mat)
    lib.link_to_col(ob, col)
    return ob


def _add_wall_greebles(prefix, wall_x, y_positions, z0, ceil_h, inward_sign, mats, col, add_uv_box):
    """Vertical steel conduit pipe bundles + emergency red safety cabinets + overhead dome cameras."""
    for i, yy in enumerate(y_positions):
        for dy in (-0.10, +0.10):
            lib.add_cyl(f"{prefix}_Pipe_{i}_{dy:+.1f}", 0.055, ceil_h - 0.5, (wall_x + inward_sign * 0.16, yy + dy, z0 + ceil_h * 0.5), mats["alloy_dark"], col, verts=8)
        if i % 2 == 0:
            add_uv_box(f"{prefix}_FireCab_{i}", (0.18, 0.52, 0.78), (wall_x + inward_sign * 0.18, yy + 0.58, z0 + 1.48), mats["vehicle_red"], col, bevel_w=0.015)
            add_uv_box(f"{prefix}_FireWin_{i}", (0.20, 0.34, 0.34), (wall_x + inward_sign * 0.19, yy + 0.58, z0 + 1.62), mats["glass_clear"], col)
            add_uv_box(f"{prefix}_CamArm_{i}", (0.34, 0.10, 0.10), (wall_x + inward_sign * 0.24, yy - 0.45, z0 + min(ceil_h - 0.65, 3.90)), mats["wall_dark"], col)
            lib.add_cyl(f"{prefix}_CamDome_{i}", 0.11, 0.12, (wall_x + inward_sign * 0.38, yy - 0.45, z0 + min(ceil_h - 0.72, 3.82)), mats["glass_tint"], col, verts=10)


def add_f1_film_details(mats, col_vis, col_col_wl, add_uv_box, add_col_box, add_sign_quad):
    """Pass 5 F1 Grand Atrium & Hangar deep film props — 100% overlap-free & sign-clear!"""
    z0 = 0.02
    # 1. MONUMENTAL OVERHEAD YELLOW-AND-STEEL TRAVELING BRIDGE CRANE (Z = 8.55m; trolley parked @ -7.80 clear of West sign!)
    cy_cr = -4.60
    for dy in (-0.82, +0.82):
        add_uv_box(f"F1_CraneGirder_{dy:+.1f}", (28.6, 0.36, 0.68), (0.0, cy_cr + dy, 8.55), mats["safety_amber"], col_vis)
        add_uv_box(f"F1_CraneRail_{dy:+.1f}",   (28.6, 0.44, 0.10), (0.0, cy_cr + dy, 8.92), mats["wall_dark"], col_vis)
    for sx in (-1.0, +1.0):
        add_uv_box(f"F1_CraneEndTruck_{sx:+.0f}", (0.65, 2.30, 0.76), (sx * 14.05, cy_cr, 8.55), mats["wall_dark"], col_vis)
    tx = -7.80
    add_uv_box("F1_CraneTrolley", (2.10, 1.95, 0.48), (tx, cy_cr, 9.05), mats["wall_dark"], col_vis)
    lib.add_cyl("F1_CraneDrum",   0.34, 1.10, (tx, cy_cr, 8.55), mats["chrome"], col_vis, rot_deg=(90, 0, 0), verts=14)
    for dx in (-0.28, +0.28):
        lib.add_cyl(f"F1_CraneCable_{dx:+.1f}", 0.03, 1.40, (tx + dx, cy_cr, 7.75), mats["alloy_dark"], col_vis, verts=6)
    add_uv_box("F1_CraneHookBlk", (0.72, 0.40, 0.56), (tx, cy_cr, 6.90), mats["safety_amber"], col_vis, bevel_w=0.03)
    add_uv_box("F1_CraneHook",    (0.18, 0.16, 0.40), (tx, cy_cr, 6.46), mats["alloy_dark"], col_vis)

    # 2. 2 AUTHENTIC S.P.D. PATROL CYCLES ON DARK-STEEL ILLUMINATED-RING TURNTABLES (`Patrol Cycles 1-4.jpg`!)
    _add_patrol_cycle("F1_CycleRed01",   -12.10, +1.65, z0, -36.0, mats["vehicle_red"], mats, col_vis, col_col_wl, add_uv_box, add_col_box)
    _add_patrol_cycle("F1_CycleGreen03", +12.10, +1.65, z0, +36.0, mats["r_green"],     mats, col_vis, col_col_wl, add_uv_box, add_col_box)

    # 3. TOEI EPISODE 49 (`e_012.jpg`) GIANT 'S.P.D.' HANGAR MURALS + GUARDRAILS (100% INSIDE WALL BOUNDS!)
    # West: X in [-13.20..-8.40] (W=4.80); East: X in [+10.25..+14.45] (W=4.20 -> cleanly clear of Front Vestibule & East Wall!)
    for tag, mx, mw in (("W", -10.80, 4.80), ("E", +12.35, 4.20)):
        add_sign_quad(f"F1_Ep49Mural_{tag}", mw, 1.25, (mx, -10.60, 2.95), "+Y", mats["tex_e012_wall"], col_vis)
        for gz in (0.62, 1.12):
            add_uv_box(f"F1_Ep49Rail_{tag}_{gz:.1f}", (mw, 0.06, 0.06), (mx, -10.56, gz), mats["chrome"], col_vis)
    add_sign_quad("F1_BayRosterSign", 5.80, 1.24, (-8.20, -10.60, 5.60), "+Y", mats["tex_bay_roster"], col_vis)

    # 4. HANGAR MAINTENANCE TOOLS, CAUTION BOLLARDS & SUPPLY CRATES (cleanly clear of Ep.49 guardrails by >= 0.40m!)
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F1_ToolChest_{tag}", (0.72, 1.28, 1.12), (sx * 13.85, -9.25, z0 + 0.56), mats["vehicle_red"], col_vis, bevel_w=0.02)
        add_uv_box(f"F1_ToolTop_{tag}",   (0.76, 1.32, 0.06), (sx * 13.85, -9.25, z0 + 1.14), mats["chrome"], col_vis)
        add_col_box(f"COL_F1_Tool_{tag}", (0.82, 1.38, 1.20), (sx * 13.85, -9.25, z0 + 0.60), mats["col_proxy"], col_col_wl)
        add_uv_box(f"F1_CrateA_{tag}", (1.02, 1.18, 0.72), (sx * 12.40, -9.35, z0 + 0.36), mats["spd_navy"], col_vis, bevel_w=0.03)
        add_uv_box(f"F1_CrateB_{tag}", (0.80, 0.92, 0.56), (sx * 12.40, -9.35, z0 + 1.00), mats["spd_cobalt"], col_vis, rot_deg=(0, 0, 12.0), bevel_w=0.03)
        add_col_box(f"COL_F1_Crate_{tag}", (1.12, 1.28, 1.30), (sx * 12.40, -9.35, z0 + 0.65), mats["col_proxy"], col_col_wl)
        for by in (-8.2, -0.8):
            lib.add_cyl(f"F1_Bollard_{tag}_{by:+.1f}", 0.11, 0.96, (sx * 9.85, by, z0 + 0.48), mats["safety_amber"], col_vis, verts=10)
            lib.add_cyl(f"F1_BollCap_{tag}_{by:+.1f}", 0.12, 0.14, (sx * 9.85, by, z0 + 0.84), mats["wall_dark"], col_vis, verts=10)
            add_col_box(f"COL_F1_Bollard_{tag}_{by:+.1f}", (0.28, 0.28, 0.98), (sx * 9.85, by, z0 + 0.49), mats["col_proxy"], col_col_wl)

    # 5. F1 GRAND LOBBY HOLOGRAPHIC 68M SCALE MODEL SHOWCASE + 4 SYMMETRIC LUSH PALMS (ZERO OVERLAP!)
    add_uv_box("F1_ModelPed",  (1.50, 1.50, 0.96), (-3.75, +5.80, z0 + 0.48), mats["wall_steel"], col_vis, bevel_w=0.03)
    add_uv_box("F1_ModelCase", (1.38, 1.38, 1.32), (-3.75, +5.80, z0 + 1.62), mats["glass_clear"], col_vis)
    add_uv_box("F1_MiniBase1", (0.72, 0.62, 0.28), (-3.75, +5.80, z0 + 1.12), mats["holo_cyan"], col_vis)
    add_uv_box("F1_MiniBase2", (0.48, 0.42, 0.44), (-3.75, +5.80, z0 + 1.48), mats["holo_cyan"], col_vis)
    add_uv_box("F1_MiniBase3", (0.28, 0.36, 0.34), (-3.75, +5.80, z0 + 1.86), mats["holo_cyan"], col_vis)
    add_col_box("COL_F1_ModelCase", (1.60, 1.60, 2.30), (-3.75, +5.80, z0 + 1.15), mats["col_proxy"], col_col_wl)

    # 4 Lush 2-Tier Palms cleanly flanking Security Desk & Front Vestibule corners (0.000m overlap!) + solid colliders!
    for nm, (px, py) in (("F1_PlantRL", (-3.55, -0.40)), ("F1_PlantRR", (+3.55, -0.40)),
                         ("F1_PlantFL", (+4.55, -9.85)), ("F1_PlantFR", (+10.65, -9.25))):
        _add_planter(nm, px, py, z0, mats, col_vis, add_uv_box)
        add_col_box(f"COL_{nm}", (1.04, 1.04, 1.65), (px, py, z0 + 0.825), mats["col_proxy"], col_col_wl)

    # 6. EXTERIOR GROUND-LEVEL 'S.P.D.' WALL PLAQUES FLUSH ON REAL REAR HULL (`Y=+14.84` vs hull `+14.79`!)
    for sx in (-1.0, +1.0):
        add_uv_box(f"F1_ExtRearBadgeFrm_{sx:+.0f}", (2.42, 0.08, 0.68), (sx * 4.40, +14.83, 2.45), mats["wall_dark"], col_vis)
        add_sign_quad(f"F1_ExtRearBadge_{sx:+.0f}", 2.26, 0.56, (sx * 4.40, +14.89, 2.45), "+Y", mats["tex_spd_arch"], col_vis)
    # Iconic 1:1 S.P.D. Delta Cruiser Patrol Jeep parked cleanly beside the Rear Hub Gate (`Bike, Jeep by Base.jpg` #4!)
    _add_delta_cruiser_jeep(+6.60, +17.40, 0.0, -26.0, mats, col_vis, col_col_wl, add_uv_box, add_col_box)

    # 7. SOFT STUDIO VOLUMETRIC LIGHT SHAFTS ABOVE HANGAR BAYS + WALL CONDUIT RISERS
    _add_volumetric_beam("F1_VolBeam_W", (-12.20, -4.60, 5.40), 0.70, 2.85, 8.20, mats["vol_beam_warm"], col_vis)
    _add_volumetric_beam("F1_VolBeam_E", (+12.20, -4.60, 5.40), 0.70, 2.85, 8.20, mats["vol_beam_cyan"], col_vis)
    _add_wall_greebles("F1_W", -14.70, (-8.0, -1.2), z0, 10.5, +1.0, mats, col_vis, add_uv_box)
    _add_wall_greebles("F1_E", +14.70, (-8.0, -1.2), z0, 10.5, -1.0, mats, col_vis, add_uv_box)


def add_f2_film_details(mats, col_vis, col_col_wl, add_uv_box, add_col_box, add_sign_quad):
    """Pass 5 F2 Swan's Lab + Murphy K9/R.I.C. Kennel + Rear-Wall Detention Cells (10m Front Window 100% OPEN!)."""
    z2, h2 = 12.00, 6.50

    # 1. TWIN HIGH-SECURITY ALIENIZER LASER-GRID DETENTION CELLS ON REAR BULKHEAD (Y in [+4.85..+7.08], facing -Y!)
    # Leaves the entire 10m Panoramic Front Observation Window & S.P.D. Arch Logo 100% OPEN & UNOBSTRUCTED!
    # Mount Detention Header flush on a sleek fascia beam right above the cell fronts (Y=+4.82) so 100% of text is readable!
    add_uv_box("F2_DetentionFascia", (7.10, 0.16, 0.96), (0.0, +4.92, z2 + 4.02), mats["wall_dark"], col_vis)
    add_sign_quad("F2_DetentionBanner", 4.40, 0.90, (0.0, +4.82, z2 + 4.02), "-Y", mats["tex_detention"], col_vis)
    for tag, cx in (("W", -1.95), ("E", +1.95)):
        for sx in (-1.0, +1.0):
            add_uv_box(f"F2_CellWall_{tag}_{sx:+.0f}", (0.22, 2.24, 3.45), (cx + sx * 1.48, +5.96, z2 + 1.725), mats["wall_dark"], col_vis)
        add_uv_box(f"F2_CellTop_{tag}", (3.18, 2.30, 0.36), (cx, +5.96, z2 + 3.36), mats["wall_steel"], col_vis)
        add_uv_box(f"F2_CellBench_{tag}", (2.25, 0.62, 0.46), (cx, +6.68, z2 + 0.23), mats["wall_steel"], col_vis)
        # 6 Vertical Glowing Crimson-Orange Laser Containment Beams across cell mouth (Y = +4.86, facing -Y!)
        add_uv_box(f"F2_CellEmitB_{tag}", (2.78, 0.14, 0.10), (cx, +4.86, z2 + 0.05), mats["wall_dark"], col_vis)
        add_uv_box(f"F2_CellEmitT_{tag}", (2.78, 0.14, 0.12), (cx, +4.86, z2 + 3.12), mats["wall_dark"], col_vis)
        for bi in range(6):
            bx = cx - 1.12 + bi * 0.448
            lib.add_cyl(f"F2_CellLaser_{tag}_{bi}", 0.032, 3.02, (bx, +4.86, z2 + 1.58), mats["led_red"], col_vis, verts=8)
        add_uv_box(f"F2_CellHazard_{tag}", (3.00, 0.16, 0.016), (cx, +4.58, z2 + 0.008), mats["safety_amber"], col_vis)
        add_col_box(f"COL_F2_Cell_{tag}", (3.22, 2.38, 3.55), (cx, +5.96, z2 + 1.78), mats["col_proxy"], col_col_wl)

    # 2. SWAN'S LAB UPGRADE: Murphy K9 / R.I.C. Charging Kennel (Ep.49-50 Reboot!) + Bio-Scan Holo + Robotic Arm!
    _add_murphy_k9_kennel(-8.20, -9.25, z2, mats, col_vis, col_col_wl, add_uv_box, add_col_box, add_sign_quad)

    # Translucent Glowing Anatomical Bio-Scan Hologram suspended INSIDE the Bio-Scan Pod @ (-5.60, -5.40)!
    add_sign_quad("F2_BioScanHoloF", 1.32, 2.35, (-5.60, -5.40, z2 + 1.82), "+Y", mats["tex_bioscan"], col_vis)
    add_sign_quad("F2_BioScanHoloS", 1.32, 2.35, (-5.60, -5.40, z2 + 1.82), "+X", mats["tex_bioscan"], col_vis)

    # Articulated Robotic Calibration Arm + Twin Sculpted D-Magnum Blasters on Lab Bench #0 (-10.4, -7.4)
    add_uv_box("F2_RobBase", (0.36, 0.36, 0.18), (-12.0, -7.40, z2 + 1.15), mats["wall_dark"], col_vis)
    add_uv_box("F2_RobArm1", (0.14, 0.14, 0.72), (-11.9, -7.40, z2 + 1.54), mats["safety_amber"], col_vis, rot_deg=(0, 22, 0))
    add_uv_box("F2_RobArm2", (0.64, 0.10, 0.10), (-11.55, -7.40, z2 + 1.82), mats["chrome"], col_vis, rot_deg=(0, -14, 0))
    for dx in (-11.35, -10.85):
        add_uv_box(f"F2_DMagnum_{dx:.1f}", (0.12, 0.42, 0.16), (dx, -7.25, z2 + 1.14), mats["vehicle_red"], col_vis)
        add_uv_box(f"F2_DMagBar_{dx:.1f}", (0.08, 0.36, 0.08), (dx, -7.08, z2 + 1.18), mats["chrome"], col_vis)
    # Glass S.P.D. Prototype Display Case on Lab Bench #1 (-10.4, -3.2) holding Anubicium Power Cells & SP License!
    add_uv_box("F2_ProtoCase", (1.24, 0.62, 0.58), (-9.25, -3.20, z2 + 1.36), mats["glass_clear"], col_vis)
    for ci, cx_c in enumerate((-9.55, -9.25, -8.95)):
        lib.add_cyl(f"F2_ProtoCell_{ci}", 0.07, 0.34, (cx_c, -3.20, z2 + 1.28), mats["led_cyan"] if ci != 1 else mats["gold_trim"], col_vis, verts=10)

    # 3. TWIN REACTOR OVERHEAD COOLING CONDUITS & HAZARD FLOOR TRIM (East Wing)
    for rx in (+7.0, +11.6):
        lib.add_cyl(f"F2_CoolPipe_{rx:.1f}", 0.24, 4.20, (rx, -7.8, z2 + h2 - 0.52), mats["chrome"], col_vis, rot_deg=(90, 0, 0), verts=12)
        lib.add_cyl(f"F2_GlowCoil_{rx:.1f}", 1.48, 0.14, (rx, -5.8, z2 + 2.05), mats["led_cyan"], col_vis, verts=20)
        lib.add_cyl(f"F2_GlowCoil2_{rx:.1f}",1.48, 0.14, (rx, -5.8, z2 + 4.65), mats["led_cyan"], col_vis, verts=20)
    add_uv_box("F2_ReacHazard", (5.40, 0.18, 0.016), (+9.30, -1.80, z2 + 0.008), mats["safety_amber"], col_vis)

    # 4. F2 CONDUIT RISERS, FIRE CABINETS & CAMERAS
    _add_wall_greebles("F2_W", -14.70, (-9.0, -0.5, +3.2), z2, h2, +1.0, mats, col_vis, add_uv_box)
    _add_wall_greebles("F2_E", +14.70, (-9.0, -0.5, +3.2), z2, h2, -1.0, mats, col_vis, add_uv_box)


def add_f3_film_details(mats, col_vis, col_col_wl, add_uv_box, add_col_box, add_sign_quad):
    """Pass 5 F3 DekaRoom 1:1 Film Set Deep Details — ALL 3 `S.P.D.` Arch Logos 100% UNOBSTRUCTED,
    Symmetric Suit Lockers + S.W.A.T. Weapon Armory, Reachable Mezzanine Deployment Chutes!
    """
    z3, h3 = 28.00, 8.00
    hx, hy = 0.0, -4.40

    # 1. 3 AUTHENTIC OVERHEAD DROP-DOWN MONITOR PODS (`SPD Base 9.jpg` #9) — CLEANLY OFF ALL 3 'S.P.D.' ARCH LOGOS!
    # Left/Right pods hang in the open diagonal valleys between BayC & BayW/E; Center pod hangs high on the Ceiling Ring!
    drop_specs = [
        ("C", ( 0.00, -7.85), z3 + 6.90,   0.0, 2.20, 0.88),
        ("W", (-4.30, -7.20), z3 + 4.85, -20.0, 1.88, 0.88),
        ("E", (+4.30, -7.20), z3 + 4.85, +20.0, 1.88, 0.88),
    ]
    for tag, (dx, dy), dz, dyaw, pw, ph in drop_specs:
        strut_h = max(0.45, (z3 + h3) - (dz + ph * 0.5))
        rad = math.radians(dyaw)
        for sx in (-1.0, +1.0):
            add_uv_box(f"F3_DropStrut_{tag}_{sx:+.0f}", (0.08, 0.08, strut_h),
                       (dx + sx * (pw * 0.34) * math.cos(rad), dy + sx * (pw * 0.34) * math.sin(rad), dz + ph * 0.5 + strut_h * 0.5),
                       mats["chrome"], col_vis)
        add_uv_box(f"F3_DropPod_{tag}", (pw, 0.28, ph), (dx, dy, dz), mats["wall_steel"], col_vis, rot_deg=(-20.0, 0.0, dyaw), bevel_w=0.03)
        add_sign_quad(f"F3_DropScr_{tag}", pw - 0.18, ph - 0.14, (dx - math.sin(rad) * 0.17, dy + math.cos(rad) * 0.17, dz - 0.02), "+Y", mats["tex_drop_mon"], col_vis, rot_deg=(-20.0, 0.0, dyaw))

    # 2. 3 GLOWING RADIAL SUNKEN FLOOR LIGHT CHANNELS + STENCILED 'S.P.D.' FLOOR PLAQUES (`Command Room 4.jpg` #5!)
    add_uv_box("F3_RadGlow_C", (0.18, 2.80, 0.016), (0.0, -8.90, z3 + 0.008), mats["led_cyan"], col_vis)
    add_uv_box("F3_RadGlow_W", (0.18, 3.60, 0.016), (-4.45, -6.95, z3 + 0.008), mats["led_cyan"], col_vis, rot_deg=(0, 0, -48.0))
    add_uv_box("F3_RadGlow_E", (0.18, 3.60, 0.016), (+4.45, -6.95, z3 + 0.008), mats["led_cyan"], col_vis, rot_deg=(0, 0, +48.0))
    add_sign_quad("F3_FloorStencil_L", 2.80, 1.40, (-5.40, -1.60, z3 + 0.012), "+Z", mats["tex_floor_spd"], col_vis)
    add_sign_quad("F3_FloorStencil_R", 2.80, 1.40, (+5.40, -1.60, z3 + 0.012), "+Z", mats["tex_floor_spd"], col_vis)

    # 3. BACKLIT 'S.P.D.' SKIRT PLAQUES ON CENTRAL HOLOGRAM TABLE + ANGLED CONSOLE KEYPADS!
    for ki, (kx, ky, krot) in enumerate(((0.0, +1.50, 0.0), (0.0, -1.50, 180.0))):
        add_sign_quad(f"F3_HoloSkirt_{ki}", 1.18, 0.28, (hx + kx, hy + ky, z3 + 0.56), "+Y" if ki == 0 else "-Y", mats["tex_spd_arch"], col_vis)
    for ki, (kx, ky, krot) in enumerate(((0.0, +2.02, 0.0), (0.0, -2.02, 180.0), (-2.02, 0.0, -90.0), (+2.02, 0.0, +90.0))):
        add_sign_quad(f"F3_HoloKeys_{ki}", 1.18, 0.28, (hx + kx, hy + ky, z3 + 1.12), "+Z", mats["tex_console"], col_vis, rot_deg=(0, 0, krot))

    # 4. ROUNDED METALLIC WRIST-BOLSTER RAIL + COMMANDER DOGGIE KRUGER'S TACTICAL LECTERN (`#23 Commander Cruger.jpg`!)
    lib.add_cyl("F3_CenterBolster", 0.09, 8.20, (0.0, -11.35, z3 + 1.12), mats["alloy_dark"], col_vis, rot_deg=(0, 90, 0), verts=12)
    # Sculpted Commander Command Lectern cleanly positioned between Holo Table (-4.4) & Center Bay (-10.55) -> ZERO overlap!
    add_uv_box("F3_Lectern_Base",  (1.25, 0.72, 0.10), (0.0, -8.10, z3 + 0.05), mats["wall_dark"], col_vis)
    add_uv_box("F3_Lectern_Stem",  (0.96, 0.48, 1.06), (0.0, -8.10, z3 + 0.60), mats["wall_steel"], col_vis, bevel_w=0.03)
    add_uv_box("F3_Lectern_Top",   (1.22, 0.62, 0.12), (0.0, -8.06, z3 + 1.18), mats["spd_cobalt"], col_vis, rot_deg=(+16, 0, 0), bevel_w=0.02)
    add_sign_quad("F3_Lectern_Pad", 1.02, 0.44, (0.0, -8.04, z3 + 1.26), "+Z", mats["tex_console"], col_vis, rot_deg=(+16, 0, 0))
    add_sign_quad("F3_Lectern_Logo",0.78, 0.22, (0.0, -7.84, z3 + 0.80), "+Y", mats["tex_spd_arch"], col_vis)
    add_col_box("COL_F3_Lectern",  (1.30, 0.80, 1.30), (0.0, -8.10, z3 + 0.65), mats["col_proxy"], col_col_wl)
    # Subtle Cinematic Volumetric Haze Cone streaming from Octagonal Ceiling Ring onto Holo Table!
    _add_volumetric_beam("F3_HoloVolCone", (hx, hy, z3 + 4.45), 1.45, 3.10, 5.40, mats["vol_beam_cyan"], col_vis)

    # 5. REACHABLE DEPLOYMENT CHUTE SHROUDS & CHROME OVERHEAD SWING-BARS (`SPD Base 11/12.jpg` #11/#16!)
    # Aligned 1:1 with the Walkable Mezzanine Balconies (01/02 West, 04/05 East) + Ground Bay (03 Green)!
    chute_specs = [
        ("01_Red",    -1.0, -6.30, z3 + 5.38),
        ("02_Blue",   -1.0, -4.65, z3 + 5.38),
        ("03_Green",  -1.0, +4.65, z3 + 1.48),
        ("04_Yellow", +1.0, -6.30, z3 + 5.38),
        ("05_Pink",   +1.0, -4.65, z3 + 5.38),
    ]
    for ctag, sx, cy, cz in chute_specs:
        add_uv_box(f"F3_ChuteHood_{ctag}", (0.62, 1.54, 0.20), (sx * 13.28, cy, cz + 0.92), mats["wall_steel"], col_vis)
        lib.add_cyl(f"F3_ChuteBar_{ctag}", 0.036, 1.16, (sx * 13.12, cy, cz + 0.68), mats["chrome"], col_vis, rot_deg=(90, 0, 0), verts=10)
        add_sign_quad(f"F3_ChuteSpd_{ctag}", 1.12, 0.28, (sx * 12.95, cy, cz + 0.92), "-X" if sx > 0 else "+X", mats["tex_spd_arch"], col_vis)

    # 6. SYMMETRIC REAR BULKHEAD: LEFT RANGER SUIT LOCKERS (`100`+`01-05`) | RIGHT S.W.A.T. TACTICAL ARMORY!
    # Cleanly flanking F3_ToeiShield (X in [-1.30..+1.30], Z >= 2.40) w/ 0.30m symmetric gap & ZERO overlap!
    add_uv_box("F3_LockerCab_L", (3.20, 0.40, 2.28), (-3.20, +6.94, z3 + 1.14), mats["wall_dark"], col_vis)
    add_sign_quad("F3_LockerFace_L", 3.00, 1.96, (-3.20, +6.72, z3 + 1.16), "-Y", mats["tex_armory"], col_vis)
    add_col_box("COL_F3_Locker_L", (3.28, 0.50, 2.34), (-3.20, +6.94, z3 + 1.17), mats["col_proxy"], col_col_wl)

    add_uv_box("F3_LockerCab_R", (3.20, 0.40, 2.28), (+3.20, +6.94, z3 + 1.14), mats["wall_dark"], col_vis)
    add_sign_quad("F3_LockerFace_R", 3.00, 1.96, (+3.20, +6.72, z3 + 1.16), "-Y", mats["tex_swat_armory"], col_vis)
    add_col_box("COL_F3_Locker_R", (3.28, 0.50, 2.34), (+3.20, +6.94, z3 + 1.17), mats["col_proxy"], col_col_wl)

    # 7. EXPOSED OVERHEAD INDUSTRIAL HVAC AIR DUCTS ABOVE MEZZANINE
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F3_HvacDuct_{tag}", (0.78, 17.6, 0.56), (sx * 12.60, -3.60, z3 + h3 - 0.52), mats["alloy_dark"], col_vis)
        for hy in (-10.0, -5.5, -1.0, +3.5):
            add_uv_box(f"F3_HvacStrap_{tag}_{hy:+.1f}", (0.86, 0.14, 0.64), (sx * 12.60, hy, z3 + h3 - 0.52), mats["chrome"], col_vis)


def add_f4_film_details(mats, col_vis, col_col_wl, add_uv_box, add_col_box, add_sign_quad):
    """Pass 5 F4 Sapphire Atrium & Authentic `SPD Base 5/6.jpg` Rec Lounge Props (Foosball Table,
    3 Glowing S.P.D. Arcade Simulators, Curved White S.P.D. Media Kiosks, Rugs, Lush Palms & HVAC!).
    """
    z4 = 40.00

    # 1. WEST WING: FUTURISTIC S.P.D. FOOSBALL / TACTICAL TABLE (`SPD Base 5.jpg` #14!) @ (-8.2, -5.2)
    fx, fy = -8.20, -5.20
    add_uv_box("F4_FoosBase",  (1.55, 2.30, 0.86), (fx, fy, z4 + 0.43), mats["wall_steel"], col_vis, bevel_w=0.04)
    add_uv_box("F4_FoosPitch", (1.30, 2.02, 0.06), (fx, fy, z4 + 0.88), mats["foliage"], col_vis)
    add_uv_box("F4_FoosRailL", (0.12, 2.34, 0.20), (fx - 0.72, fy, z4 + 0.94), mats["spd_cobalt"], col_vis)
    add_uv_box("F4_FoosRailR", (0.12, 2.34, 0.20), (fx + 0.72, fy, z4 + 0.94), mats["spd_cobalt"], col_vis)
    for ri in range(6):
        ry = fy - 0.78 + ri * 0.31
        lib.add_cyl(f"F4_FoosRod_{ri}", 0.02, 1.95, (fx, ry, z4 + 0.96), mats["chrome"], col_vis, rot_deg=(0, 90, 0), verts=8)
        p_mat = mats["r_red"] if ri % 2 == 0 else mats["r_blue"]
        for px in (-0.34, 0.0, +0.34):
            add_uv_box(f"F4_FoosPl_{ri}_{px:+.1f}", (0.08, 0.08, 0.16), (fx + px, ry, z4 + 0.96), p_mat, col_vis)
    add_col_box("COL_F4_Foosball", (1.75, 2.45, 1.10), (fx, fy, z4 + 0.55), mats["col_proxy"], col_col_wl)

    # 2. EAST WING: 3 GLOWING S.P.D. ARCADE / COMBAT SIMULATOR CABINETS (`SPD Base 6.jpg`!) @ (+11.15, -4.6..-7.0)
    for ai, ay in enumerate((-4.6, -5.8, -7.0)):
        add_uv_box(f"F4_ArcadeBody_{ai}", (0.92, 0.96, 2.05), (+11.15, ay, z4 + 1.025), mats["spd_navy"], col_vis, bevel_w=0.04)
        add_uv_box(f"F4_ArcadeDeck_{ai}", (0.36, 0.92, 0.14), (+10.58, ay, z4 + 0.96), mats["spd_cobalt"], col_vis)
        add_sign_quad(f"F4_ArcadeScr_{ai}", 0.78, 0.76, (+10.66, ay, z4 + 1.46), "-X", mats["tex_arcade"], col_vis, rot_deg=(0, -14, 0))
        add_uv_box(f"F4_ArcadeTop_{ai}", (0.24, 0.88, 0.24), (+10.76, ay, z4 + 1.94), mats["led_cyan"], col_vis)
    add_col_box("COL_F4_Arcades", (1.35, 3.60, 2.15), (+11.00, -5.80, z4 + 1.08), mats["col_proxy"], col_col_wl)

    # 3. AUTHENTIC `SPD Base 6.jpg` CURVED WHITE S.P.D. MEDIA KIOSKS + PLUSH LOUNGE RUGS!
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        lx, ly = sx * 7.60, -10.40
        # Soft navy circular lounge rug beneath coffee table & sofa
        lib.add_cyl(f"F4_Rug_{tag}", 2.35, 0.014, (lx, ly + 0.45, z4 + 0.007), mats["spd_navy"], col_vis, verts=24)
        # Iconic white sculpted S.P.D. Media/TV Kiosk standing cleanly beside lounge @ Y = -12.60 (facing +Y toward sofa!)
        kx, ky = sx * 7.60, -12.75
        add_uv_box(f"F4_MediaBody_{tag}", (1.85, 0.44, 1.56), (kx, ky, z4 + 0.78), mats["wall_white"], col_vis, bevel_w=0.05)
        add_uv_box(f"F4_MediaTrim_{tag}", (1.92, 0.48, 0.12), (kx, ky, z4 + 1.56), mats["spd_cobalt"], col_vis)
        add_sign_quad(f"F4_MediaScr_{tag}", 1.46, 0.82, (kx, ky + 0.24, z4 + 1.02), "+Y", mats["tex_radar"], col_vis)
        add_sign_quad(f"F4_MediaLogo_{tag}", 1.12, 0.28, (kx, ky + 0.24, z4 + 0.36), "+Y", mats["tex_spd_arch"], col_vis)
        add_col_box(f"COL_F4_Media_{tag}", (1.95, 0.56, 1.65), (kx, ky, z4 + 0.82), mats["col_proxy"], col_col_wl)

    # 4. LUSH 2-TIER INDOOR PALMS (`SPD Base 5/6.jpg`!) flanking F4 Lounge & Piers (0.000m overlap w/ rugs!) + solid colliders!
    for nm, (px, py) in (("F4_PlantWL", (-11.15, -13.05)), ("F4_PlantER", (+11.15, -13.05)),
                         ("F4_PlantWR", (-10.85,  -1.80)), ("F4_PlantEL", (+10.85,  -1.80))):
        _add_planter(nm, px, py, z4, mats, col_vis, add_uv_box)
        add_col_box(f"COL_{nm}", (1.10, 1.10, 1.80), (px, py, z4 + 0.90), mats["col_proxy"], col_col_wl)

    # 5. AUTHENTIC `SPD Base 5.jpg` REAR-WALL S.P.D. REFRESHMENT & COFFEE DISPENSER BAR @ (-2.2, +6.82)
    add_uv_box("F4_Refresh_Cab",  (3.20, 0.62, 1.04), (-2.20, +6.74, z4 + 0.52), mats["wall_steel"], col_vis, bevel_w=0.03)
    add_uv_box("F4_Refresh_Top",  (3.32, 0.72, 0.08), (-2.20, +6.72, z4 + 1.08), mats["chrome"], col_vis)
    add_uv_box("F4_Refresh_Back", (3.20, 0.22, 1.56), (-2.20, +6.94, z4 + 1.86), mats["wall_dark"], col_vis)
    add_sign_quad("F4_Refresh_UI", 2.96, 1.28, (-2.20, +6.80, z4 + 1.88), "-Y", mats["tex_refresh_bar"], col_vis)
    add_col_box("COL_F4_Refresh", (3.36, 0.78, 2.55), (-2.20, +6.74, z4 + 1.28), mats["col_proxy"], col_col_wl)

    # 6. EXPOSED BRUSHED-SILVER OVERHEAD HVAC DUCTS & RECESSED CYLINDRICAL DOWNLIGHTS (`SPD Base 6.jpg`!)
    for tag, sx in (("W", -1.0), ("E", +1.0)):
        add_uv_box(f"F4_Hvac_{tag}", (0.68, 10.6, 0.44), (sx * 8.40, +1.0, z4 + 6.08), mats["alloy_dark"], col_vis)
        for dy in (-3.2, +0.2, +3.6):
            lib.add_cyl(f"F4_DownCan_{tag}_{dy:+.1f}", 0.22, 0.26, (sx * 4.40, dy, z4 + 6.26), mats["wall_dark"], col_vis, verts=12)
            lib.add_cyl(f"F4_DownGlow_{tag}_{dy:+.1f}", 0.16, 0.04, (sx * 4.40, dy, z4 + 6.13), mats["led_white"], col_vis, verts=12)


def add_f5_film_details(mats, col_vis, col_col_wl, add_uv_box, add_col_box, add_sign_quad):
    """Pass 6 F5 Command Concourse & Cockpit Vestibule Tactical Airlock Console + Pressure Floor Strips."""
    z5 = 48.02
    # Illuminated "F5 COMMAND BRIDGE · AIRLOCK SYNC" Status Console on Vestibule West Wall (-9.28, -1.25)
    add_uv_box("F5_BridgeBase", (0.56, 1.72, 1.02), (-9.20, -1.25, z5 + 0.51), mats["wall_steel"], col_vis, bevel_w=0.03)
    add_uv_box("F5_BridgeFrame",(0.14, 1.62, 1.08), (-9.40, -1.25, z5 + 1.68), mats["wall_dark"], col_vis)
    add_sign_quad("F5_BridgeScr", 1.50, 0.96, (-9.30, -1.25, z5 + 1.68), "+X", mats["tex_bridge_rdy"], col_vis)
    add_col_box("COL_F5_BridgeCon", (0.68, 1.82, 2.25), (-9.20, -1.25, z5 + 1.12), mats["col_proxy"], col_col_wl)
    # Recessed glowing cyan airlock floor ribs guiding right into the Silver Rolling Door!
    for rx in (-5.90, -5.20, -4.50):
        add_uv_box(f"F5_AirlockRib_{rx:.1f}", (0.12, 1.48, 0.014), (rx, +0.24, z5 + 0.007), mats["led_cyan"], col_vis)


def add_stair_and_elevator_micro_details(mats, col_stair, col_shaft, col_dyn, add_uv_box):
    """Add anti-slip amber/chrome step nosings on ALL 288 stair treads, ground-trimmed structural steel
    stringers, Turbolift counterweight guide rails & 3D physical glowing elevator floor buttons!
    """
    y_s1, y_n0 = 5.80, 10.00
    x_w0, x_w1 = -11.80, -8.70
    x_e0, x_e1 = -8.30,  -5.20
    bm_nose = bmesh.new()
    for k in range(12):
        z_bot = 0.02 if k == 0 else k * 4.00
        z_mid = k * 4.00 + 2.00
        z_top = 48.02 if k == 11 else (k * 4.00 + 4.00)
        for fx0, fx1, ya, yb, za, zb, ydir in (
            (x_w0, x_w1, y_s1, y_n0, z_bot, z_mid, +1.0),
            (x_e0, x_e1, y_n0, y_s1, z_mid, z_top, -1.0),
        ):
            fw = fx1 - fx0 - 0.14
            fx_c = 0.5 * (fx0 + fx1)
            dy_s = (yb - ya) / 12.0
            dz_s = (zb - za) / 12.0
            for si in range(12):
                ny = ya + si * dy_s + (0.04 if ydir > 0 else -0.04)
                nz = za + (si + 0.5) * dz_s + 0.006
                ret = bmesh.ops.create_cube(bm_nose, size=1.0)
                for v in ret["verts"]:
                    v.co.x = fx_c + v.co.x * fw
                    v.co.y = ny + v.co.y * 0.055
                    v.co.z = nz + v.co.z * 0.014
            s_ya = ya + (0.62 if (k == 0 and ydir > 0) else 0.0)
            s_za = za + (0.30 if (k == 0 and ydir > 0) else 0.0)
            s_run = abs(yb - s_ya)
            slope_len = math.hypot(s_run, zb - s_za)
            slope_deg = math.degrees(math.atan2(zb - s_za, s_run))
            rot_x = slope_deg if ydir > 0 else -slope_deg
            add_uv_box(f"Stair_Stringer_{k}_{ydir:+.0f}", (0.10, slope_len, 0.28),
                       (fx0 + 0.06 if ydir > 0 else fx1 - 0.06, 0.5 * (s_ya + yb), 0.5 * (s_za + zb) - 0.14),
                       mats["wall_steel"], col_stair, rot_deg=(rot_x, 0.0, 0.0))
    bmesh.ops.recalc_face_normals(bm_nose, faces=bm_nose.faces)
    me_n = bpy.data.meshes.new("Stair_All288_Nosings")
    bm_nose.to_mesh(me_n)
    bm_nose.free()
    me_n.uv_layers.new(name="UVMap")
    ob_n = bpy.data.objects.new("Stair_All288_Nosings", me_n)
    ob_n.data.materials.append(mats["safety_amber"])
    lib.link_to_col(ob_n, col_stair)

    for sx in (-1.0, +1.0):
        add_uv_box(f"Elev_CWTrack_{sx:+.0f}", (0.14, 0.16, 51.6), (9.60 + sx * 1.12, 11.44, 25.8), mats["alloy_dark"], col_shaft)
        lib.add_cyl(f"Elev_Cable_{sx:+.0f}", 0.032, 51.4, (9.60 + sx * 0.42, 11.34, 25.7), mats["chrome"], col_shaft, verts=8)
    add_uv_box("Elev_Counterweight", (2.10, 0.22, 3.60), (9.60, 11.38, 22.0), mats["wall_dark"], col_shaft)
    add_uv_box("Elev_CWStripe",      (2.14, 0.24, 0.28), (9.60, 11.38, 22.0), mats["safety_amber"], col_shaft)

    cab_col = bpy.data.collections.get("DYN_Elevator_Cabin")
    if cab_col:
        btn_mats = [mats["led_green"], mats["led_cyan"], mats["led_cobalt"], mats["led_cyan"], mats["safety_amber"]]
        for bi in range(5):
            lib.add_cyl(f"Cab_Btn3D_{bi+1}", 0.042, 0.05, (11.46, 8.55, 0.94 + bi * 0.26), btn_mats[bi], cab_col, rot_deg=(0, 90, 0), verts=10)
        add_uv_box("Cab_VentGrille", (1.60, 0.42, 0.06), (9.60, 10.85, 3.24), mats["alloy_dark"], cab_col)
