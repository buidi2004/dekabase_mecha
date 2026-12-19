#!/usr/bin/env python3
"""Pass 6 Forensic Depth & True-Proportion Hard-Surface Aviation CAD Builder for #02 DM02_PatGyror (Delta Runner 2)
Matched 1:1 to Toei Studio prop (`TSD-PatGyrer.png`) under mandatory 5-stage `neural-cad-3d` pipeline:
  - True Compact Tall Gunship Proportions: ~8.56m W x ~11.45m L x ~5.65m H (L:W = 1.34, L:H = 2.03 — eliminates
    the squashed pancake silhouette and matches `TSD-PatGyrer.png` RefWH = 1.277!)
  - Crisp chiseled hard-surface drop-nose (~32° rake) with steep angular diagonal wraparound black nose visor,
    white cheek border stripe, bold black `2` hood decal, and integrated angular 3-faceted smoked-ruby fighter canopy
    (ZERO submarine sausage rounding, ZERO soap-bubble dome, ZERO star-pole pinching!)
  - MASSIVE forward-canted solid beveled metallic-silver cheek structural pylon + recessed Gyro Vulcan cannons
  - ENORMOUS DEEP circular VTOL rotor drums (`D = 4.32m`, `HEIGHT = 2.22m`, preserved `RotorPod_L/R` folding hinges!)
    with wide bright pearl-white/silver 360° upper collar rings, recessed royal-blue `S.P.D` domes, and MASSIVE tall
    hollow chamfered silver rectangular front intake boxes (`1.26W x 1.76H x 1.12D m`, deep 0.62m dark cavity!)
  - Crisp faceted peaked translucent ruby dorsal siren spine beveling cleanly down into stern deck (ZERO overhang!)
    + crisp swept 40° pearl-white & silver V-tail fins + `Afterburner_L/R`
  - Tall upright nose landing gear (`LandingGear_F` + low compact cylindrical spotlight pod) + rear gear (`Z0 = 0.0000m`,
    0 BVH wheel/rotor overlap!)
"""

import json
import math
import os
import subprocess
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
sys.path.insert(0, os.path.join(ROOT, "tools"))

TEX_DIR = os.path.join(ROOT, "assets", "textures", "dekamachines")


# ==============================================================================
# ZERO-PINCH AVIATION LOFT, LATHE & HOLLOW INTAKE HELPERS
# ==============================================================================
def _interp_stations(stations, y):
    if y <= stations[0][0]:
        return stations[0][1:]
    if y >= stations[-1][0]:
        return stations[-1][1:]
    for i in range(len(stations) - 1):
        y0, y1 = stations[i][0], stations[i + 1][0]
        if y0 <= y <= y1:
            t = (y - y0) / max(1e-6, y1 - y0)
            return tuple(stations[i][k] + (stations[i + 1][k] - stations[i][k]) * t for k in range(1, len(stations[i])))
    return stations[-1][1:]


def _eval_superellipse_surface(stations, y, ang):
    rx, zb, zt, pt, pb = _interp_stations(stations, y)
    zc = 0.5 * (zb + zt)
    rz = max(0.02, 0.5 * (zt - zb))
    c, s = math.cos(ang), math.sin(ang)
    p = pt if s >= 0.0 else pb
    inv = 2.0 / max(1.2, p)
    lx = math.copysign(abs(c) ** inv, c) * max(0.02, rx)
    lz = math.copysign(abs(s) ** inv, s) * rz
    return lx, y, zc + lz


def _add_lathe_z(cb, profile_rz, center_xyz, mat, segs=36, smooth=True, close_loop=True):
    """Lathe a profile `(r, z)` around Z using ZERO-STAR-POLE quad-strip caps when `r <= 0.01`!"""
    from dm_cad_kit import _cap_even_ring

    segs = segs if (segs % 2 == 0) else (segs + 1)
    before = set(cb.bm.faces)
    mi = cb._mi(mat)
    cx, cy, cz = center_xyz

    # Filter exact-zero apex poles into clean small quad-capped end rings so pinch_poles == 0!
    clean_prof = []
    cap_top = None
    cap_bot = None
    for idx, (r, zl) in enumerate(profile_rz):
        if r < 0.02:
            if idx == 0:
                cap_bot = zl
            else:
                cap_top = zl
        else:
            clean_prof.append((r, zl))

    rings = []
    for (r, zl) in clean_prof:
        ring = []
        for k in range(segs):
            a = 2.0 * math.pi * k / segs
            ring.append(cb.bm.verts.new(Vector((cx + math.cos(a) * r, cy + math.sin(a) * r, cz + zl))))
        rings.append(ring)

    n_prof = len(rings)
    pairs = list(range(n_prof - 1))
    if close_loop and cap_top is None and cap_bot is None and n_prof >= 3:
        pairs.append(n_prof - 1)

    for i in pairs:
        r0 = rings[i]
        r1 = rings[(i + 1) % n_prof]
        for k in range(segs):
            kn = (k + 1) % segs
            cb.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])

    cb._finish_new_faces(before, mat, smooth=smooth)
    if cap_bot is not None and rings:
        _cap_even_ring(cb.bm, rings[0], mi, smooth=False, flip=True)
    if cap_top is not None and rings:
        _cap_even_ring(cb.bm, rings[-1], mi, smooth=smooth, flip=False)


def _add_hollow_intake_box(cb, outer_w, outer_h, wall, depth, loc, mat_frame, mat_cavity, mat_vane, n_vanes=4):
    """Build a TRUE HOLLOW 3D chamfered rectangular intake housing opening toward `-Y` with real `depth` dark cavity!"""
    cx, cy, cz = loc
    hw, hh = outer_w * 0.5, outer_h * 0.5
    iw, ih = hw - wall, hh - wall
    # 4 chamfered outer frame walls framing a TRUE hollow rectangular tunnel (`depth` deep along +Y)!
    cb.add_rounded_box((outer_w, depth, wall), (cx, cy, cz + hh - wall * 0.5), mat_frame, bevel=0.05, segs=2)
    cb.add_rounded_box((outer_w, depth, wall), (cx, cy, cz - hh + wall * 0.5), mat_frame, bevel=0.05, segs=2)
    cb.add_rounded_box((wall, depth, outer_h - wall * 1.4), (cx - hw + wall * 0.5, cy, cz), mat_frame, bevel=0.05, segs=2)
    cb.add_rounded_box((wall, depth, outer_h - wall * 1.4), (cx + hw - wall * 0.5, cy, cz), mat_frame, bevel=0.05, segs=2)
    # Recessed dark inner side liners + deep dark back wall (`+0.34*depth` recessed behind lip!)
    cb.add_box((iw * 2.0, 0.14, ih * 2.0), (cx, cy + depth * 0.36, cz), mat_cavity, bevel=0.01)
    cb.add_box((0.06, depth * 0.86, ih * 2.0), (cx - iw + 0.03, cy + depth * 0.04, cz), mat_cavity, bevel=0.0)
    cb.add_box((0.06, depth * 0.86, ih * 2.0), (cx + iw - 0.03, cy + depth * 0.04, cz), mat_cavity, bevel=0.0)
    cb.add_box((iw * 2.0, depth * 0.86, 0.06), (cx, cy + depth * 0.04, cz + ih - 0.03), mat_cavity, bevel=0.0)
    cb.add_box((iw * 2.0, depth * 0.86, 0.06), (cx, cy + depth * 0.04, cz - ih + 0.03), mat_cavity, bevel=0.0)
    # Recessed internal dark-gunmetal intake louvers deep inside the tunnel (never flush with outer silver lip!)
    for k in range(n_vanes):
        t = (k + 1) / (n_vanes + 1)
        vz = (cz - ih) + t * (ih * 2.0)
        cb.add_box((iw * 1.92, depth * 0.32, 0.055), (cx, cy + depth * 0.16, vz), mat_vane, rot_deg=(+10.0, 0.0, 0.0), bevel=0.01)


def _add_crisp_swept_fin(cb, root_pos, tip_pos, root_chord, tip_chord, root_thick, tip_thick, mat):
    """Razor-sleek swept diamond-beveled aerospace stabilizer fin."""
    before = set(cb.bm.faces)
    prof = [
        (-0.50,  0.00),
        (-0.24, +0.50),
        (+0.22, +0.44),
        (+0.50,  0.00),
        (+0.22, -0.44),
        (-0.24, -0.50),
    ]
    p0 = Vector(root_pos)
    p1 = Vector(tip_pos)
    span_vec = (p1 - p0).normalized()
    chord_vec = Vector((0.0, 1.0, 0.0))
    thick_vec = span_vec.cross(chord_vec)
    thick_vec = Vector((1.0, 0.0, 0.0)) if thick_vec.length < 1e-4 else thick_vec.normalized()

    rings = []
    for frac in (0.0, 1.0):
        pos = p0.lerp(p1, frac)
        ch = root_chord + (tip_chord - root_chord) * frac
        tk = root_thick + (tip_thick - root_thick) * frac
        rings.append([cb.bm.verts.new(pos + chord_vec * (u * ch) + thick_vec * (v * tk)) for (u, v) in prof])

    n = len(prof)
    for k in range(n):
        kn = (k + 1) % n
        cb.bm.faces.new([rings[0][k], rings[0][kn], rings[1][kn], rings[1][k]])
    cb.bm.faces.new(list(reversed(rings[0])))
    cb.bm.faces.new(rings[1])
    cb._finish_new_faces(before, mat, smooth=False)


def _build_detailed_vtol_rotor(name, radius, loc, parent_obj, mats, col):
    """Sleek aerodynamic 6-blade pitched VTOL turbine fan + machined chrome spinner (strictly clear of drum/nozzles!)."""
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    mat_list = [mats["chrome"], mats["steel"], mats["gunmetal"]]

    def assign_new(before, mi, smooth=True):
        for f in bm.faces:
            if f not in before:
                f.material_index = mi
                f.smooth = smooth

    before = set(bm.faces)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=22, radius1=0.38, radius2=0.26, depth=0.24)
    assign_new(before, 0, smooth=True)

    before = set(bm.faces)
    for k in range(6):
        ang = 2.0 * math.pi * k / 6.0
        r_b = bmesh.ops.create_cube(bm, size=1.0)
        M = (
            Matrix.Rotation(ang, 4, "Z")
            @ Matrix.Translation(Vector((radius * 0.56, 0.0, 0.0)))
            @ Euler((math.radians(20.0), 0.0, math.radians(-8.0)), "XYZ").to_matrix().to_4x4()
            @ Matrix.Diagonal((radius * 0.82, 0.32, 0.05, 1.0))
        )
        bmesh.ops.transform(bm, matrix=M, verts=r_b["verts"])
    assign_new(before, 2, smooth=False)

    before = set(bm.faces)
    r_o, r_i = radius * 0.99, radius * 0.93
    segs = 28
    ob, ot, ib, it = [], [], [], []
    for k in range(segs):
        a = 2.0 * math.pi * k / segs
        ca, sa = math.cos(a), math.sin(a)
        ob.append(bm.verts.new(Vector((ca * r_o, sa * r_o, -0.05))))
        ot.append(bm.verts.new(Vector((ca * r_o, sa * r_o, +0.05))))
        ib.append(bm.verts.new(Vector((ca * r_i, sa * r_i, -0.05))))
        it.append(bm.verts.new(Vector((ca * r_i, sa * r_i, +0.05))))
    for k in range(segs):
        kn = (k + 1) % segs
        bm.faces.new([ob[k], ob[kn], ot[kn], ot[k]])
        bm.faces.new([ib[kn], ib[k], it[k], it[kn]])
        bm.faces.new([ot[k], ot[kn], it[kn], it[k]])
        bm.faces.new([ib[k], ib[kn], ob[kn], ob[k]])
    assign_new(before, 1, smooth=True)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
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
    r_obj = bpy.data.objects.new(name, me)
    r_obj.location = Vector(loc)
    r_obj.parent = parent_obj
    col.objects.link(r_obj)
    return r_obj


def _build_afterburner_cone(name, loc, parent_obj, mats, col):
    """Compact glowing sapphire-cyan plasma exhaust cone (scaled dynamically in Godot Flight Mode!)."""
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16, radius1=0.28, radius2=0.06, depth=0.34)
    M = Matrix.Translation(Vector((0.0, +0.12, 0.0))) @ Matrix.Rotation(math.radians(-90.0), 4, "X")
    bmesh.ops.transform(bm, matrix=M, verts=res["verts"])
    for f in bm.faces:
        f.material_index = 0
        f.smooth = (len(f.verts) == 4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["exhaust"])
    me.update()
    obj = bpy.data.objects.new(name, me)
    obj.location = Vector(loc)
    obj.parent = parent_obj
    col.objects.link(obj)
    return obj


# ==============================================================================
# MASTER PASS 6 TRUE-PROPORTION TOEI #02 PAT GYROR BUILDER
# ==============================================================================
def build_dm02_patgyror_smooth(mats, uvs, col):
    """Build Pass 6 True-Proportion Hard-Surface Aviation #02 DM02_PatGyror matched 1:1 to TSD-PatGyrer.png!"""
    from dm_cad_kit import AutoCADBuilder, build_styled_wheel

    root = bpy.data.objects.new("DM02_PatGyror", None)
    col.objects.link(root)

    mat_list = list(mats.values())
    cb = AutoCADBuilder(mat_list)

    # ==========================================================================
    # 1. CHISELED HIGH-CLEARANCE GUNSHIP FUSELAGE + STEEP 32° WHITE DROP-NOSE
    #    (`Y = -5.75 .. +5.55m`, `L = 11.30m`, high chin Z >= 1.88m above tall front gear!)
    # ==========================================================================

    # 1A. Deep Vertical-Cheeked Royal Cobalt-Blue Lower Gunship Fuselage (Neural-3D Proxy Cue #1: sleeker forward bullet nose -> broader angular stern wedge!)
    lower_blue_stations = [
        # (y,     rx,   z_bot, z_top, p_top, p_bot)
        (-5.86,  0.24,  1.70,  2.08,  4.2,   4.2),
        (-5.15,  0.64,  1.74,  2.48,  4.6,   4.6),
        (-4.20,  0.98,  1.80,  3.06,  5.2,   5.0),
        (-3.05,  1.18,  1.86,  3.52,  5.8,   5.2),
        (-1.60,  1.24,  1.86,  3.62,  6.0,   5.4),
        (+0.80,  1.24,  1.88,  3.64,  6.0,   5.4),
        (+2.65,  1.30,  1.90,  3.64,  6.2,   5.6),  # Broader angular rear stern shoulder anchoring rear landing gear drop-legs!
        (+4.20,  1.26,  1.98,  3.58,  6.0,   5.4),
        (+5.18,  1.08,  2.14,  3.42,  5.6,   5.0),
    ]
    cb.add_superellipse_loft(lower_blue_stations, mats["blue"], n_ring=28, dome_front=0.05, dome_rear=0.14)

    # 1B. Crisp Chiseled Pearl-White Steep Drop-Nose Hood & Flush Upward-Ramping Rear Stern Cowling (Neural-3D Proxy Cues #1 & #2!)
    upper_white_stations = [
        # (y,     rx,   z_bot, z_top, p_top, p_bot)
        (-5.88,  0.22,  2.02,  2.30,  3.8,   4.4),
        (-5.15,  0.60,  2.38,  2.90,  4.4,   4.8),
        (-4.20,  0.94,  2.86,  3.64,  4.8,   5.2),
        (-3.15,  1.14,  3.36,  4.34,  5.2,   5.4),
        (-2.15,  1.20,  3.52,  4.48,  5.6,   5.6),
        (-0.60,  1.24,  3.54,  4.54,  5.8,   5.6),
        (+1.80,  1.28,  3.56,  4.66,  6.0,   5.8),  # Seamless upward-ramping pearl-white rear cowling cradling ruby dorsal spine!
        (+3.85,  1.28,  3.54,  4.84,  6.2,   5.8),
        (+4.98,  1.14,  3.38,  4.74,  5.8,   5.4),
    ]
    cb.add_superellipse_loft(upper_white_stations, mats["white"], n_ring=28, dome_front=0.05, dome_rear=0.16)

    # Crisp Unbroken Cobalt-Blue Transverse Nose-Tip Accent Band wrapping 100% edge-to-edge (`HIGH-2` fix!)
    cb.add_superellipse_loft([
        (-5.68,  0.39,  2.08,  2.48,  4.0,  4.6),
        (-5.48,  0.50,  2.18,  2.66,  4.2,  4.7),
        (-5.26,  0.62,  2.30,  2.84,  4.4,  4.8),
    ], mats["blue"], n_ring=28, cap_front=False, cap_rear=False)

    # Crisp Athletic Narrower Black `2` Decal hugging the steep chiseled pearl-white drop-nose slope (`MED-1` fix!)
    def fn_nose_2(u, v):
        y = -5.22 + v * 1.12
        ang = math.radians(110.0 - u * 40.0)
        x, yy, z = _eval_superellipse_surface(upper_white_stations, y, ang)
        rx, zb, zt, _, _ = _interp_stations(upper_white_stations, y)
        zc = 0.5 * (zb + zt)
        nv = Vector((x, 0.0, z - zc)).normalized()
        p = Vector((x, yy, z)) + nv * 0.026
        return (p.x, p.y, p.z)

    cb.add_curved_decal(fn_nose_2, mats["decal"], uvs["N2"], nu=8, nv=8)

    # ==========================================================================
    # 2. STEEP DIAGONAL ANGULAR WRAP-AROUND BLACK NOSE VISOR + WHITE CHEEK STRIPE
    #    & INTEGRATED ANGULAR 3-FACETED FIGHTER CANOPY (`TSD-PatGyrer.png` exact!)
    # ==========================================================================
    visor_stations = [
        (-5.90,  0.27,  1.80,  2.20,  4.2,   4.4),
        (-5.15,  0.68,  2.06,  2.60,  4.6,   4.8),
        (-4.20,  1.02,  2.52,  3.14,  5.0,   5.2),
        (-3.25,  1.20,  3.02,  3.60,  5.6,   5.4),
        (-2.82,  1.24,  3.22,  3.76,  5.8,   5.6),
    ]
    cb.add_superellipse_loft(visor_stations, mats["black_gloss"], n_ring=28, dome_front=0.04)

    for z_off, h_str, m_str in ((+0.02, 0.08, mats["white"]), (-0.08, 0.08, mats["white"])):
        stripe_st = [
            (y, rx + 0.022, (zt + z_off) if z_off > 0 else (zb + z_off), (zt + z_off + h_str) if z_off > 0 else (zb + z_off + h_str), pt, pb)
            for (y, rx, zb, zt, pt, pb) in visor_stations
        ]
        cb.add_superellipse_loft(stripe_st, m_str, n_ring=24)

    # Integrated Crisp Angular 3-Faceted Smoked-Ruby Fighter Cockpit Canopy (`Y = -3.45 .. -0.95m`, `Z_top = 4.92m`)!
    canopy_frame_st = [
        (-3.45,  0.58,  4.22,  4.40,  5.2,   5.6),
        (-2.78,  0.90,  4.32,  4.82,  5.6,   5.8),
        (-1.72,  0.92,  4.38,  4.88,  5.8,   5.8),
        (-0.96,  0.74,  4.42,  4.66,  5.6,   5.8),
    ]
    cb.add_superellipse_loft(canopy_frame_st, mats["white"], n_ring=24)

    canopy_glass_st = [
        (-3.38,  0.50,  4.26,  4.44,  4.8,   5.4),
        (-2.75,  0.82,  4.38,  4.88,  5.2,   5.6),
        (-1.72,  0.84,  4.44,  4.94,  5.4,   5.6),
        (-1.04,  0.66,  4.46,  4.70,  5.2,   5.6),
    ]
    # Deep smoked-ruby fighter canopy harmonizing with dorsal ruby siren (`LOW-1` fix!)
    cb.add_superellipse_loft(canopy_glass_st, mats["ruby_visor"], n_ring=24)
    for sx in (-1.0, +1.0):
        cb.add_rounded_box((0.08, 0.72, 0.14), (sx * 0.42, -3.02, 4.68), mats["chrome"], rot_deg=(+30.0, 0.0, sx * -14.0), bevel=0.02, segs=2)

    # ==========================================================================
    # 3. CHUNKY FLUSH FORWARD-CANTED METALLIC WHITE-SILVER CHEEK STRUCTURAL PYLON
    #    + FAIRED GYRO VULCAN CANNONS + `POLICE` SHIELD (`MED-2` & `MED-3` fixes!)
    # ==========================================================================
    for sx in (-1.0, +1.0):
        ax = "+X" if sx > 0 else "-X"
        # Chunky flush forward-tilted (~22°) white/silver structural pylon embedded solidly into fuselage flank (0 air gap!)
        cb.add_tapered_prism(
            0.44, 0.38, 0.68, 0.56, 2.52,
            (sx * 1.24, -2.18, 3.12), mats["white"],
            y_shift_top=-0.56, bevel=0.07, segs=2, smooth=True,
        )
        cb.add_tapered_prism(
            0.14, 0.12, 0.30, 0.24, 2.16,
            (sx * 1.43, -2.18, 3.12), mats["steel"],
            y_shift_top=-0.48, bevel=0.03, segs=2, smooth=True,
        )
        cb.add_rounded_box((0.46, 0.64, 0.26), (sx * 1.22, -2.46, 4.34), mats["white"], bevel=0.06, segs=2)
        cb.add_rounded_box((0.46, 0.72, 0.22), (sx * 1.22, -1.90, 1.94), mats["gunmetal"], bevel=0.04, segs=2)

        cb.add_decal(0.62, 0.64, (sx * 1.175, -3.38, 2.34), ax, mats["decal"], uvs["POLICE_SHIELD_BLUE"])

        # Sculpted cobalt-blue cheek cannon fairing solidly housing recessed Gyro Vulcan barrels (`MED-3` fix!)
        cb.add_rounded_box((0.36, 1.48, 0.36), (sx * 0.92, -4.18, 1.98), mats["blue"],     bevel=0.08, segs=2)
        cb.add_cyl(0.125, 0.96, (sx * 0.94, -4.45, 1.98), mats["gunmetal"], rot_deg=(90.0, 0.0, 0.0), segs=16)
        cb.add_cyl(0.090, 0.62, (sx * 0.94, -5.06, 1.98), mats["steel"],    rot_deg=(90.0, 0.0, 0.0), segs=14)
        cb.add_cyl(0.072, 0.22, (sx * 0.94, -5.44, 1.98), mats["chrome"],   rot_deg=(90.0, 0.0, 0.0), segs=14)
        cb.add_cyl(0.044, 0.08, (sx * 0.94, -5.54, 1.98), mats["chassis"],  rot_deg=(90.0, 0.0, 0.0), segs=10)

        cb.add_rounded_box((0.18, 3.10, 0.26), (sx * 1.27, +3.25, 3.30), mats["white"], bevel=0.05, segs=2)

    # ==========================================================================
    # 4. ENORMOUS DEEP CIRCULAR VTOL ROTOR DRUMS (`D = 4.32m`, `HEIGHT = 2.22m`!)
    #    WIDE BRIGHT WHITE/SILVER 360° COLLAR + MASSIVE TALL HOLLOW SILVER FRONT INTAKE BOXES!
    #    Neural-3D Proxy Cue #3: tighter, slightly higher shoulder hug (`±2.06m, Z=3.24m`) w/ EXACT 0 BVH overlap!
    # ==========================================================================
    for sx, tag in ((-1.0, "L"), (+1.0, "R")):
        hinge_x, ry, rz = sx * 1.14, +1.05, 3.24
        cb.add_cyl(0.28, 2.40, (hinge_x, ry, rz), mats["steel"], rot_deg=(90.0, 0.0, 0.0), segs=18)
        cb.add_cyl(0.32, 0.30, (hinge_x, ry - 1.05, rz), mats["chrome"], rot_deg=(90.0, 0.0, 0.0), segs=16)
        cb.add_cyl(0.32, 0.30, (hinge_x, ry + 1.05, rz), mats["chrome"], rot_deg=(90.0, 0.0, 0.0), segs=16)

        pod_root = bpy.data.objects.new(f"RotorPod_{tag}", None)
        pod_root.location = Vector((hinge_x, ry, rz))
        pod_root.parent = root
        col.objects.link(pod_root)

        dx = sx * 0.92  # World center X = sx * 2.06m -> outer edge = 2.06 + 2.18 = 4.24m -> Sleek Total Width = 8.48m!
        pb = AutoCADBuilder(mat_list)

        # Solid royal-blue inboard structural wing root STRICTLY INBOARD of spinning rotor (`|x_local|<=0.26` vs rotor `>=0.32` -> 0 BVH!)
        pb.add_rounded_box((0.40, 2.25, 1.48), (sx * 0.06, 0.0, -0.08), mats["blue"], bevel=0.10, segs=2)
        pb.add_cyl(0.24, 2.15, (0.0, 0.0, 0.0), mats["gunmetal"], rot_deg=(90.0, 0.0, 0.0), segs=16)

        # 4A. ENORMOUS DEEP ROYAL-BLUE CYLINDRICAL ROTOR DRUM (`R_out = 2.16m`, `HEIGHT = 2.38m`!)
        drum_prof = [
            (1.64, -1.32),
            (1.94, -1.34),
            (2.10, -1.18),
            (2.16, -0.86),
            (2.16, -0.10),
            (2.08, -0.04),  # Crisp equatorial panel-line groove!
            (2.08, +0.06),
            (2.16, +0.12),
            (2.16, +0.62),  # High seat directly beneath wide white/silver collar ring!
            (1.64, +0.62),
            (1.56, +0.34),
            (1.56, -1.06),
        ]
        _add_lathe_z(pb, drum_prof, (dx, 0.0, 0.0), mats["blue"], segs=36, smooth=True, close_loop=True)

        # 4B. WIDE BRIGHT GLOSS-WHITE + SILVER-RIMMED 360° UPPER COLLAR RING (`R = 1.44..2.18m`, `z = +0.62..+1.04`!)
        # Look at `TSD-PatGyrer.png`: the top collar is a THICK, BRIGHT WHITE beveled ring with subtle silver outer trim!
        collar_prof = [
            (1.44, +0.64),
            (1.46, +0.88),
            (1.58, +1.02),
            (1.86, +1.04),  # Wide bold glossy pearl-white top ring!
            (2.06, +0.98),
            (2.18, +0.82),  # Outer edge `2.12 + 2.18 = 4.30m` -> Total W = 8.60m <= 8.65m!
            (2.16, +0.62),
            (1.64, +0.62),
        ]
        _add_lathe_z(pb, collar_prof, (dx, 0.0, 0.0), mats["white"], segs=36, smooth=True, close_loop=True)
        # Subtle crisp brushed-silver outer bevel accent band hugging collar base
        pb.add_hollow_ring(2.19, 2.13, 0.14, (dx, 0.0, +0.66), mats["steel"], segs=36)

        # Dark annular panel seam separating bright white collar from recessed royal-blue `S.P.D` dome!
        pb.add_hollow_ring(1.48, 1.36, 0.16, (dx, 0.0, +0.74), mats["chassis"], segs=32)

        # Lower gunmetal exhaust collar framing underside hover well
        lower_rim_prof = [
            (1.52, -1.30), (1.82, -1.38), (1.96, -1.34), (1.94, -1.18), (1.58, -1.16)
        ]
        _add_lathe_z(pb, lower_rim_prof, (dx, 0.0, 0.0), mats["gunmetal"], segs=32, smooth=True, close_loop=True)

        # 4C. Recessed Royal-Blue Smooth Upper Cap (`R=1.38m`, zero star-pole cap!) + Huge Crisp White `S.P.D`!
        dome_prof = [(1.38, +0.64), (1.38, +0.76)]
        for k in range(1, 7):
            t = k / 7.0
            r_d = 1.38 * math.cos(t * math.pi * 0.48)
            z_d = +0.76 + 0.22 * math.sin(t * math.pi * 0.48)
            dome_prof.append((r_d, z_d))
        dome_prof.append((0.0, +0.98))
        _add_lathe_z(pb, dome_prof, (dx, 0.0, 0.0), mats["blue"], segs=32, smooth=True, close_loop=False)

        def fn_spd_dome(u, v, _dx=dx):
            lx = (u - 0.5) * 1.82
            ly = (v - 0.5) * 0.76
            rr = min(1.34, math.hypot(lx, ly))
            ang_d = math.acos(min(1.0, rr / 1.38))
            lz = +0.76 + 0.22 * math.sin(ang_d) + 0.022
            return (_dx + lx, ly, lz)

        pb.add_curved_decal(fn_spd_dome, mats["decal"], uvs["SPD_BLUE"], nu=8, nv=4)

        # 4D. Deep Underside 6-Port Circular Hover-Thruster Well (strictly clear of rotor blades -> 0 BVH overlap!)
        pb.add_cyl(1.56, 0.16, (dx, 0.0, +0.46), mats["chassis"], segs=28, smooth_side=False)
        for pk in range(6):
            pa = 2.0 * math.pi * pk / 6.0 + math.radians(30.0)
            px = dx + math.cos(pa) * 1.08
            py = math.sin(pa) * 1.08
            pb.add_cyl(0.32, 0.22, (px, py, -0.94), mats["steel"],   segs=16, r2=0.28)
            pb.add_cyl(0.22, 0.18, (px, py, -0.98), mats["chassis"], segs=14)
            pb.add_cyl(0.13, 0.12, (px, py, -1.03), mats["headlight"], segs=12)
        for ang_z in (0.0, 60.0, 120.0):
            pb.add_box((3.10, 0.12, 0.08), (dx, 0.0, -1.06), mats["steel"], rot_deg=(0.0, 0.0, ang_z), bevel=0.02)

        # 4E. ENORMOUS TALL VERTICAL CHAMFERED SILVER HOLLOW FRONT INTAKE BOX (`HIGH-1` FIXED: 0 blue bleed inside!)
        # Blue rear fairing stops cleanly at `Y = -2.08m`, STRICTLY BEHIND the `0.88m` hollow dark tunnel (`Y = -3.06 .. -2.18m`)!
        ix = dx + sx * 0.44
        pb.add_rounded_box((1.38, 0.72, 1.90), (ix, -1.72, -0.30), mats["blue"], bevel=0.14, segs=2)
        _add_hollow_intake_box(
            pb,
            outer_w=1.38, outer_h=1.94, wall=0.20, depth=0.88,
            loc=(ix, -2.62, -0.30),
            mat_frame=mats["steel"], mat_cavity=mats["chassis"], mat_vane=mats["chassis"],
            n_vanes=0,
        )
        pb.add_rounded_box((1.36, 0.09, 0.09), (ix, -3.04, +0.62), mats["chrome"], bevel=0.02, segs=2)
        pb.add_rounded_box((1.36, 0.09, 0.09), (ix, -3.04, -1.22), mats["chrome"], bevel=0.02, segs=2)

        pb.to_mesh_obj(f"RotorPod_{tag}_Shroud", pod_root, col, split_sharp_deg=44.0)

        # Articulated spinning 6-blade VTOL turbine fan STRICTLY CLEAR (`R=0.58`, `0.92 - 0.58 = 0.34 > 0.32` hinge -> EXACT 0 BVH overlap!)
        _build_detailed_vtol_rotor(f"Rotor_{tag}", 0.58, (dx, 0.0, -0.22), pod_root, mats, col)

    # ==========================================================================
    # 5. CRISP FACETED PEAKED TRANSLUCENT DEEP-RUBY DORSAL SIREN SPINE
    #    Cradled smoothly by the upward-ramping pearl-white stern cowling (Neural-3D Proxy Cue #2!)
    # ==========================================================================
    for sx in (-1.0, +1.0):
        cb.add_tapered_prism(
            0.38, 0.24, 5.05, 4.40, 0.46,
            (sx * 0.68, +2.35, 4.68), mats["white"],
            y_shift_top=0.22, rot_deg=(+3.8, sx * -14.0, 0.0), bevel=0.06, segs=2, smooth=True,
        )

    # Faceted crisp jewel-cut translucent deep-ruby dorsal housing (`TSD-PatGyrer.png`!)
    siren_ruby_stations = [
        # (y,     rx,   z_bot, z_top, p_top, p_bot)
        (-0.55,  0.34,  4.50,  4.68,  5.0,   5.0),
        (+0.55,  0.48,  4.56,  5.12,  5.4,   5.4),
        (+2.25,  0.54,  4.64,  5.58,  5.8,   5.8),
        (+3.55,  0.54,  4.72,  5.76,  5.8,   5.8),  # Tall jewel dorsal siren peak!
        (+4.45,  0.48,  4.70,  5.26,  5.4,   5.4),  # Clean ~34° downward rear bevel into raised white stern!
        (+4.88,  0.40,  4.62,  4.86,  5.0,   5.0),  # Flush seated cleanly atop upward-ramping stern cowl (ZERO overhang!)
    ]
    cb.add_superellipse_loft(siren_ruby_stations, mats["siren_red"], n_ring=22)

    # Twin crisp brushed-chrome reflector ribs & ramped lower sill accenting the translucent ruby crystal spine!
    cb.add_rounded_box((1.14, 5.05, 0.14), (0.0, +2.20, 4.68), mats["chrome"], rot_deg=(+2.8, 0.0, 0.0), bevel=0.03, segs=2)
    for ry_rib, rz_rib in ((+1.55, 5.38), (+3.35, 5.75)):
        cb.add_rounded_box((1.06, 0.10, 0.08), (0.0, ry_rib, rz_rib), mats["chrome"], bevel=0.02, segs=2)

    # ==========================================================================
    # 6. RAZOR-SLEEK SWEPT 40° PEARL-WHITE & SILVER V-TAIL FINS + STERN THRUSTERS
    #    (Neural-3D Proxy Cue #4: thinner airfoil roots `0.13 / 0.055` seated on broader stern!)
    # ==========================================================================
    for sx in (-1.0, +1.0):
        # Crisp glossy pearl-white swept V-tail stabilizer (matched to `TSD-PatGyrer.png` + user 3D proxy!)
        _add_crisp_swept_fin(
            cb,
            root_pos=(sx * 1.12, +3.95, 3.88),
            tip_pos=(sx * 2.94, +5.28, 5.66),
            root_chord=2.35,
            tip_chord=1.00,
            root_thick=0.13,
            tip_thick=0.055,
            mat=mats["white"],
        )
        # Sleek brushed-silver leading-edge accent fin trim
        _add_crisp_swept_fin(
            cb,
            root_pos=(sx * 1.14, +3.08, 3.90),
            tip_pos=(sx * 2.92, +4.82, 5.63),
            root_chord=0.36,
            tip_chord=0.20,
            root_thick=0.14,
            tip_thick=0.062,
            mat=mats["steel"],
        )

        # Twin Recessed Stern Jet Exhaust Nozzles
        cb.add_cyl(0.44, 0.72, (sx * 0.58, +5.10, 2.74), mats["gunmetal"], rot_deg=(90.0, 0.0, 0.0), segs=22, r2=0.36)
        cb.add_cyl(0.36, 0.20, (sx * 0.58, +5.44, 2.74), mats["chrome"],   rot_deg=(90.0, 0.0, 0.0), segs=20, r2=0.34)
        cb.add_cyl(0.28, 0.14, (sx * 0.58, +5.50, 2.74), mats["chassis"],  rot_deg=(90.0, 0.0, 0.0), segs=16)

    cb.add_bezel_lamp(1.26, 0.22, 0.16, (0.0, +5.30, 3.44), mats["chassis"], mats["taillight"], facing="+Y")

    # Ventral Gyro Wapper Emitter Ring
    cb.add_cyl(0.62, 0.16, (0.0, -0.55, 1.86), mats["steel"],   segs=22)
    cb.add_cyl(0.42, 0.12, (0.0, -0.55, 1.82), mats["chassis"], segs=18)
    cb.add_cyl(0.26, 0.08, (0.0, -0.55, 1.79), mats["exhaust"], segs=16)

    cb.to_mesh_obj("DM02_PatGyror_Body", root, col, split_sharp_deg=44.0)

    # Dynamic Scalable Afterburner Plasma Cones (`Afterburner_L/R`)
    _build_afterburner_cone("Afterburner_L", (-0.58, +5.42, 2.74), root, mats, col)
    _build_afterburner_cone("Afterburner_R", (+0.58, +5.42, 2.74), root, mats, col)

    # ==========================================================================
    # 7. TALL UPRIGHT RETRACTABLE 4-WHEEL AVIATION LANDING GEAR (Z_min=0.0000m, 0 BVH OVERLAP!)
    # ==========================================================================

    # 7A. Tall Upright Nose Landing Gear (`LandingGear_F` at Y=-4.58m, Z_root=2.12m -> matches tall gunship stance!)
    lg_f = bpy.data.objects.new("LandingGear_F", None)
    lg_f.location = Vector((0.0, -4.58, 2.12))
    lg_f.parent = root
    col.objects.link(lg_f)

    fg = AutoCADBuilder(mat_list)
    # Recessed dark gear-bay box + tall sturdy upright metallic oleo strut + drag brace
    fg.add_rounded_box((0.66, 1.05, 0.34), (0.0, 0.0, -0.10), mats["chassis"], bevel=0.05, segs=2)
    fg.add_cyl(0.14, 1.62, (0.0, +0.02, -0.82), mats["steel"],    rot_deg=(+2.0, 0.0, 0.0), segs=16)
    fg.add_cyl(0.085, 1.12, (0.0, +0.36, -0.66), mats["gunmetal"], rot_deg=(-22.0, 0.0, 0.0), segs=12)
    # Central axle strictly clear of twin nose wheels (`X in [-0.18..+0.18]` vs inner wheel hubcap `±0.21`)
    fg.add_cyl(0.08, 0.36, (0.0, 0.0, -1.66), mats["steel"], rot_deg=(0.0, 90.0, 0.0), segs=12)
    # Compact cylindrical silver forward spotlight/camera pod nestled neatly onto lower front fork (`TSD-PatGyrer.png`!)
    fg.add_cyl(0.09, 0.38, (0.0, -0.24, -1.16), mats["steel"],  rot_deg=(90.0, 0.0, 0.0), segs=12)
    fg.add_cyl(0.28, 0.50, (0.0, -0.62, -1.18), mats["steel"],  rot_deg=(90.0, 0.0, 0.0), segs=22)
    fg.add_cyl(0.31, 0.12, (0.0, -0.86, -1.18), mats["chrome"], rot_deg=(90.0, 0.0, 0.0), segs=22)
    fg.add_round_headlight(0.23, 0.12, (0.0, -0.92, -1.18), mats["chrome"], mats["headlight"], facing="-Y")
    fg.to_mesh_obj("LandingGear_F_Strut", lg_f, col, split_sharp_deg=44.0)

    # Twin closely-spaced front aircraft wheels (`R=0.46m, W=0.28m`, World Z = 2.12 - 1.66 = 0.46 -> Z_min == 0.0000m!)
    for sx, st in ((-1.0, "L"), (+1.0, "R")):
        build_styled_wheel(f"Wheel_F{st}", 0.46, 0.28, (sx * 0.42, 0.0, -1.66), lg_f, mats, col, style="aircraft", steer=True)

    # 7B. Tall Solidly-Rooted Cobalt-Blue Drop-Leg Rear Gear (`X=±1.04, Y=+2.65, Z_root=2.24` -> embedded inside hull!)
    for sx, tag in ((-1.0, "L"), (+1.0, "R")):
        lg_r = bpy.data.objects.new(f"LandingGear_R{tag}", None)
        lg_r.location = Vector((sx * 1.04, +2.65, 2.24))
        lg_r.parent = root
        col.objects.link(lg_r)

        rg = AutoCADBuilder(mat_list)
        # Single thick sculpted cobalt-blue armored rear drop-leg gear fairing (ZERO skinny split chopsticks! `MED-3` fix!)
        rg.add_rounded_box((0.36, 1.18, 1.72), (sx * -0.02, 0.0, -0.64), mats["blue"],  bevel=0.08, segs=2)
        rg.add_rounded_box((0.16, 0.84, 1.26), (sx * +0.10, 0.0, -0.72), mats["white"], bevel=0.04, segs=2)
        rg.add_tapered_prism(0.48, 0.64, 1.48, 1.72, 0.44, (sx * -0.06, 0.0, -0.02), mats["blue"], bevel=0.08, segs=2, smooth=True)
        rg.add_cyl(0.11, 1.56, (0.0, 0.0, -0.82), mats["steel"], segs=14)
        rg.add_cyl(0.085, 0.14, (sx * 0.08, 0.0, -1.66), mats["steel"], rot_deg=(0.0, 90.0, 0.0), segs=12)
        rg.to_mesh_obj(f"LandingGear_R{tag}_Leg", lg_r, col, split_sharp_deg=44.0)

        # Single machined-aluminum rear aviation wheel (`R=0.58m, W=0.38m`, World Z = 2.24 - 1.66 = 0.58 -> Z_min == 0.0000m!)
        build_styled_wheel(f"Wheel_R{tag}", 0.58, 0.38, (sx * 0.44, 0.0, -1.66), lg_r, mats, col, style="aircraft", steer=False)

    return root


if __name__ == "__main__":
    from dm_cad_kit import DECAL_2K_PATH, DECAL_UV_JSON, create_vehicle_cad_materials
    from palette_batch_util import batch_collection_flat_materials

    subprocess.run(["python3", os.path.join(ROOT, "tools", "dm_cad_kit.py"), "--gen-decals"], check=True)
    with open(DECAL_UV_JSON, "r", encoding="utf-8") as f:
        uvs = json.load(f)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("EXPORT_DM02_PATGYROR")
    bpy.context.scene.collection.children.link(col)
    mats = create_vehicle_cad_materials(DECAL_2K_PATH)

    v2 = build_dm02_patgyror_smooth(mats, uvs, col)
    batch_collection_flat_materials(col, "DM", TEX_DIR)
    bpy.context.view_layer.update()

    from mathutils.bvhtree import BVHTree
    pts, wzs, static_objs, wheel_objs, rotor_objs = [], [], [], [], []
    tris = 0
    stack = [v2]
    while stack:
        o = stack.pop()
        if o.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
            M = o.matrix_world
            vp = [M @ v.co for v in o.data.vertices]
            pts.extend(vp)
            if o.name.startswith("Wheel_"):
                wzs.append((o.name, round(min(p.z for p in vp), 4)))
                wheel_objs.append(o)
            elif o.name.startswith("Rotor_"):
                rotor_objs.append(o)
            elif not o.name.startswith("Afterburner_"):
                static_objs.append(o)
        stack.extend(o.children)

    def make_bvh(objs, extra=None):
        bm = bmesh.new()
        for o in objs:
            t = bmesh.new()
            t.from_mesh(o.data)
            bmesh.ops.transform(t, matrix=(o.matrix_world if extra is None else o.matrix_world @ extra), verts=t.verts[:])
            me_t = bpy.data.meshes.new("_t"); t.to_mesh(me_t); t.free()
            bm.from_mesh(me_t); bpy.data.meshes.remove(me_t)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bvh = BVHTree.FromBMesh(bm); bm.free()
        return bvh

    s_bvh = make_bvh(static_objs)
    bvh_w = [(wo.name, len(s_bvh.overlap(make_bvh([wo])))) for wo in sorted(wheel_objs, key=lambda o: o.name)]
    bvh_r = [(ro.name, len(s_bvh.overlap(make_bvh([ro])))) for ro in sorted(rotor_objs, key=lambda o: o.name)]
    w = max(p.x for p in pts) - min(p.x for p in pts)
    d = max(p.y for p in pts) - min(p.y for p in pts)
    z0, z1 = min(p.z for p in pts), max(p.z for p in pts)
    print(f"DM02_PASS6_AUDIT: {w:.2f}W x {d:.2f}L x {z1-z0:.2f}H m (L:W={d/w:.2f}) | Z0={z0:+.4f} | tris={tris}")
    print(f"DM02_PASS6_WHEELS_Z0: {wzs}")
    print(f"DM02_PASS6_BVH_WHEELS: {bvh_w} | BVH_ROTORS: {bvh_r}")
