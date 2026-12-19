#!/usr/bin/env python3
"""PRO 3D STUDIO-PROP RECONSTRUCTION — Vehicle #02 `DM02_PatGyror` (Delta Runner 2)
Matched zone-by-zone, layer-by-layer to official 3K Toei Studio Prop (`TSD-PatGyrer.png`, 3141×2475):
  - Compact tall aerospace gunship proportions (~8.60W x 11.40L x 5.72H m, L:W = 1.33, Hangar-compliant!)
  - Real Blender 4.2 C++ EXACT Boolean carved fuselage panel seams, recessed dorsal hatch & hollow deep beveled
    silver VTOL front intake tunnels (with angled internal compressor stator vanes deep inside!)
  - 2-Layer Translucent Smoked-Ruby 3-Faceted Fighter Canopy (`Mat_DM_CrystalRubyVisor`) over dark pilot cockpit & HUD
  - HERO 2-Layer Faceted Translucent Crystal Ruby Dorsal Siren Spine (`Mat_DM_CrystalRuby`) revealing machined
    internal chrome parabolic strobe reflectors, ribs & glowing ruby filaments inside!
  - Enormous deep stepped circular VTOL rotor drums (`RotorPod_L/R` folding hinges preserved + `Rotor_L/R` 0 BVH overlap!)
    with 360° bright white/silver collars, recessed blue domes, perimeter armor rivets & unbaked razor-sharp `S.P.D`
  - Detailed upright scissor-link nose landing gear + 2-layer glass parabolic spotlight (`LandingGear_F/RL/RR`,
    `Afterburner_L/R`, `Z0 == 0.0000m`, `0` wheel & rotor BVH overlap!)
  - NVIDIA GTX 1650 CUDA Cycles 2K/1K PBR Bake (Body 2K + Pods 1K) + Unbaked 2K Crisp Decals!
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

from dm_cad_kit import AutoCADBuilder, DECAL_2K_PATH, DECAL_UV_JSON, build_styled_wheel
from build_dm02_patgyror_smooth import (
    _add_crisp_swept_fin,
    _add_lathe_z,
    _build_afterburner_cone,
    _build_detailed_vtol_rotor,
    _eval_superellipse_surface,
    _interp_stations,
)
from pro_vehicle_cad_engine import (
    add_2layer_parabolic_headlamp,
    add_micro_rivets_row,
    apply_pro_bevel_and_weighted_normals,
    bake_vehicle_opaque_pbr_2k,
    boolean_op,
    carve_panel_seam_box,
    create_pro_vehicle_materials,
    join_objects_clean,
    make_box_cutter,
    make_mesh_obj,
    strip_unused_material_slots,
)


def _build_pro_hollow_intake_obj(name, outer_w, outer_h, wall, depth, loc, mats, col):
    """Build ONE solid manifold chamfered brushed-silver VTOL intake shroud and EXACT BOOLEAN CARVE
    a deep (`0.82 * depth`) rectangular tunnel opening cleanly toward `-Y`, revealing dark-gunmetal walls
    and recessed angled metallic compressor stator vanes deep inside (ZERO flat plug, ZERO blue bleed!)."""
    cx, cy, cz = loc
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    res = bmesh.ops.create_cube(bm, size=1.0)
    M = Matrix.Translation(Vector((cx, cy, cz))) @ Matrix.Diagonal((outer_w, depth, outer_h, 1.0))
    bmesh.ops.transform(bm, matrix=M, verts=res["verts"])
    for f in bm.faces:
        f.material_index = 0
        f.smooth = False
    obj = make_mesh_obj(name, bm, [mats["steel"], mats["chassis"], mats["seam_dark"]], col)

    # EXACT BOOLEAN CARVE deep hollow rectangular intake mouth opening cleanly out the front (`-Y`)!
    iw = outer_w - 2.0 * wall
    ih = outer_h - 2.0 * wall
    cut = make_box_cutter(f"Cut_Intake_{name}", (iw, depth * 0.92, ih), (cx, cy - depth * 0.14, cz), (0.0, 0.0, 0.0), mats["chassis"], col)
    boolean_op(obj, cut, "DIFFERENCE", "EXACT")
    # Crisp outer perimeter bevel around the intake lip + face-area weighted normals!
    apply_pro_bevel_and_weighted_normals(obj, bevel_width=0.048, bevel_segs=2, angle_deg=32.0, split_sharp_deg=44.0)
    return obj


def build_dm02_patgyror_pro(mats_unused, uvs, col, do_bake_2k=True):
    """Build PRO 3D Studio-Prop #02 DM02_PatGyror with Exact Booleans, 2-Layer Crystal Ruby Canopy & Dorsal Siren,
    Preserved `RotorPod_L/R` + `Rotor_L/R` + `LandingGear_F/RL/RR` + `Afterburner_L/R` & CUDA Cycles PBR Bake!"""
    root = bpy.data.objects.new("DM02_PatGyror", None)
    col.objects.link(root)

    mats = create_pro_vehicle_materials(DECAL_2K_PATH)
    mat_list = list(mats.values())

    cb_op  = AutoCADBuilder(mat_list)
    cb_cr  = AutoCADBuilder(mat_list)
    cb_dec = AutoCADBuilder(mat_list)

    # ==========================================================================
    # 1. CHISELED HIGH-CLEARANCE GUNSHIP FUSELAGE + STEEP 34° WHITE DROP-NOSE
    #    Neural-3D Proxy Cues #1 & #2: sleeker forward bullet nose -> broader angular stern & upward-ramping rear cowl!
    # ==========================================================================
    cb_fus = AutoCADBuilder(mat_list)
    lower_blue_stations = [
        (-5.86,  0.24,  1.70,  2.08,  4.2,   4.2),
        (-5.15,  0.64,  1.74,  2.48,  4.6,   4.6),
        (-4.20,  0.98,  1.80,  3.06,  5.2,   5.0),
        (-3.05,  1.18,  1.86,  3.52,  5.8,   5.2),
        (-1.60,  1.24,  1.86,  3.62,  6.0,   5.4),
        (+0.80,  1.24,  1.88,  3.64,  6.0,   5.4),
        (+2.65,  1.30,  1.90,  3.64,  6.2,   5.6),
        (+4.20,  1.26,  1.98,  3.58,  6.0,   5.4),
        (+5.18,  1.08,  2.14,  3.42,  5.6,   5.0),
    ]
    cb_fus.add_superellipse_loft(lower_blue_stations, mats["blue"], n_ring=32, dome_front=0.05, dome_rear=0.14)

    upper_white_stations = [
        (-5.88,  0.22,  2.02,  2.30,  3.8,   4.4),
        (-5.15,  0.60,  2.38,  2.90,  4.4,   4.8),
        (-4.20,  0.94,  2.86,  3.64,  4.8,   5.2),
        (-3.15,  1.14,  3.36,  4.34,  5.2,   5.4),
        (-2.15,  1.20,  3.52,  4.48,  5.6,   5.6),
        (-0.60,  1.24,  3.54,  4.54,  5.8,   5.6),
        (+1.80,  1.28,  3.56,  4.66,  6.0,   5.8),
        (+3.85,  1.28,  3.54,  4.84,  6.2,   5.8),
        (+4.98,  1.14,  3.38,  4.74,  5.8,   5.4),
    ]
    cb_fus.add_superellipse_loft(upper_white_stations, mats["white"], n_ring=32, dome_front=0.05, dome_rear=0.16)

    # Crisp Cobalt-Blue Transverse Nose-Tip Accent Band wrapping cleanly edge-to-edge (`TSD-PatGyrer.png`!)
    cb_fus.add_superellipse_loft([
        (-5.68,  0.39,  2.08,  2.48,  4.0,  4.6),
        (-5.48,  0.50,  2.18,  2.66,  4.2,  4.7),
        (-5.26,  0.62,  2.30,  2.84,  4.4,  4.8),
    ], mats["blue"], n_ring=32, cap_front=False, cap_rear=False)

    fus_obj = cb_fus.to_mesh_obj("DM02_Fuselage_Master", None, col, split_sharp_deg=0.0)
    strip_unused_material_slots(fus_obj)
    for m_add in (mats["seam_dark"], mats["cockpit_int"]):
        if m_add.name not in [m.name for m in fus_obj.data.materials]:
            fus_obj.data.materials.append(m_add)

    # EXACT BOOLEAN CARVE 1: Crisp recessed pilot cockpit cavity underneath the 3-faceted ruby canopy!
    ck_cut = make_box_cutter("Cut_DM02_Cockpit", (1.42, 1.98, 0.56), (0.0, -2.18, 4.44), (+10.0, 0.0, 0.0), mats["cockpit_int"], col)
    boolean_op(fus_obj, ck_cut, "DIFFERENCE", "EXACT")
    # EXACT BOOLEAN CARVE 2: Recessed dorsal mechanical hatch recess between canopy & ruby dorsal siren (`TSD-PatGyrer.png`!)
    carve_panel_seam_box(fus_obj, (1.14, 0.88, 0.16), (0.0, -0.82, 4.54), (0.0, 0.0, 0.0), mats["seam_dark"], col, "Cut_DorsalHatch")
    # EXACT BOOLEAN CARVE 3: Aerospace structural panel-line grooves across upper white deck & stern flanks!
    carve_panel_seam_box(fus_obj, (2.56, 0.036, 0.14), (0.0, -3.55, 4.10), (+24.0, 0.0, 0.0), mats["seam_dark"], col, "Seam_NoseBreak")
    carve_panel_seam_box(fus_obj, (2.56, 0.036, 0.18), (0.0, -0.05, 4.52), (0.0, 0.0, 0.0), mats["seam_dark"], col, "Seam_MidDeck")
    carve_panel_seam_box(fus_obj, (2.70, 0.036, 0.24), (0.0, +3.72, 4.78), (0.0, 0.0, 0.0), mats["seam_dark"], col, "Seam_SternBreak")
    for sx in (-1.0, +1.0):
        carve_panel_seam_box(fus_obj, (0.14, 2.20, 0.036), (sx * 1.28, +3.30, 2.86), (0.0, 0.0, 0.0), mats["seam_dark"], col, f"Seam_AftSide_{sx:+.0f}")

    apply_pro_bevel_and_weighted_normals(fus_obj, bevel_width=0.0, bevel_segs=1, split_sharp_deg=44.0)

    # Crisp Sculpted Dorsal Hatch Plate + Chevron Vent Grilles nestled cleanly inside carved dorsal recess (`TSD-PatGyrer.png`!)
    cb_op.add_tapered_prism(1.04, 0.88, 0.78, 0.64, 0.10, (0.0, -0.82, 4.54), mats["steel"], bevel=0.02, segs=2, smooth=True)
    cb_op.add_tapered_prism(0.66, 0.34, 0.56, 0.30, 0.08, (0.0, -0.82, 4.59), mats["white"], bevel=0.02, segs=1, smooth=False)

    # ==========================================================================
    # 2. DIAGONAL ANGULAR WRAP-AROUND BLACK NOSE VISOR + WHITE CHEEK STRIPE
    #    & TRUE 2-LAYER TRANSLUCENT RUBY FIGHTER CANOPY OVER PILOT COCKPIT!
    # ==========================================================================
    visor_stations = [
        (-5.90,  0.27,  1.80,  2.20,  4.2,   4.4),
        (-5.15,  0.68,  2.06,  2.60,  4.6,   4.8),
        (-4.20,  1.02,  2.52,  3.14,  5.0,   5.2),
        (-3.25,  1.20,  3.02,  3.60,  5.6,   5.4),
        (-2.82,  1.24,  3.22,  3.76,  5.8,   5.6),
    ]
    cb_op.add_superellipse_loft(visor_stations, mats["black_gloss"], n_ring=32, dome_front=0.04)
    for z_off, h_str, m_str in ((+0.02, 0.08, mats["white"]), (-0.08, 0.08, mats["white"])):
        stripe_st = [
            (y, rx + 0.022, (zt + z_off) if z_off > 0 else (zb + z_off), (zt + z_off + h_str) if z_off > 0 else (zb + z_off + h_str), pt, pb)
            for (y, rx, zb, zt, pt, pb) in visor_stations
        ]
        cb_op.add_superellipse_loft(stripe_st, m_str, n_ring=28)

    # Dark Pilot Cockpit Seat + Instrument HUD Console visible subtly inside the 2-layer translucent ruby canopy!
    cb_op.add_rounded_box((0.96, 1.38, 0.32), (0.0, -2.26, 4.30), mats["cockpit_int"], bevel=0.04, segs=2)
    cb_op.add_rounded_box((0.46, 0.42, 0.56), (0.0, -1.78, 4.52), mats["gunmetal"], bevel=0.05, segs=2)
    cb_cr.add_rounded_box((0.52, 0.14, 0.10), (0.0, -2.72, 4.44), mats["exhaust"], bevel=0.01, segs=1)

    # Angular White/Silver Outer Canopy Frame Base + Crisp Brushed-Chrome Forward Mullions!
    canopy_frame_st = [
        (-3.46,  0.58,  4.22,  4.40,  5.2,   5.6),
        (-2.78,  0.90,  4.32,  4.64,  5.6,   5.8),
        (-1.72,  0.92,  4.38,  4.68,  5.8,   5.8),
        (-0.96,  0.74,  4.42,  4.62,  5.6,   5.8),
    ]
    cb_op.add_superellipse_loft(canopy_frame_st, mats["white"], n_ring=28)

    # TRUE 2-LAYER TRANSLUCENT SMOKED-RUBY FIGHTER CANOPY SHELL (`Mat_DM_CrystalRubyVisor`, `alpha=0.70`!)
    canopy_glass_st = [
        (-3.38,  0.50,  4.28,  4.46,  4.8,   5.4),
        (-2.75,  0.82,  4.40,  4.90,  5.2,   5.6),
        (-1.72,  0.84,  4.46,  4.96,  5.4,   5.6),
        (-1.04,  0.66,  4.48,  4.72,  5.2,   5.6),
    ]
    cb_cr.add_superellipse_loft(canopy_glass_st, mats["crystal_ruby_visor"], n_ring=28)
    for sx in (-1.0, +1.0):
        cb_op.add_rounded_box((0.08, 0.78, 0.12), (sx * 0.42, -3.02, 4.68), mats["chrome"], rot_deg=(+30.0, 0.0, sx * -14.0), bevel=0.02, segs=2)
        cb_op.add_rounded_box((0.08, 0.96, 0.10), (sx * 0.76, -2.24, 4.86), mats["steel"],  rot_deg=(+3.0, sx * -20.0, 0.0), bevel=0.02, segs=1)

    # ==========================================================================
    # 3. CHUNKY FLUSH FORWARD-CANTED METALLIC WHITE-SILVER CHEEK STRUCTURAL PYLON
    #    + FAIRED GYRO VULCAN CANNONS + MICRO RIVETS + CRISP UNBAKED DECALS!
    # ==========================================================================
    for sx in (-1.0, +1.0):
        ax = "+X" if sx > 0 else "-X"
        cb_op.add_tapered_prism(
            0.44, 0.38, 0.72, 0.58, 2.54,
            (sx * 1.24, -2.18, 3.12), mats["white"],
            y_shift_top=-0.56, bevel=0.07, segs=2, smooth=True,
        )
        # Stepped brushed-silver outer structural plate + recessed vertical slot detail (`TSD-PatGyrer.png`!)
        cb_op.add_tapered_prism(
            0.16, 0.14, 0.36, 0.28, 2.24,
            (sx * 1.43, -2.18, 3.12), mats["steel"],
            y_shift_top=-0.49, bevel=0.03, segs=2, smooth=True,
        )
        cb_op.add_tapered_prism(
            0.05, 0.05, 0.10, 0.08, 1.88,
            (sx * 1.505, -2.18, 3.12), mats["seam_dark"],
            y_shift_top=-0.41, bevel=0.008, segs=1, smooth=False,
        )
        cb_op.add_rounded_box((0.48, 0.68, 0.26), (sx * 1.22, -2.46, 4.35), mats["white"], bevel=0.06, segs=2)
        cb_op.add_rounded_box((0.48, 0.74, 0.22), (sx * 1.22, -1.90, 1.94), mats["gunmetal"], bevel=0.04, segs=2)

        # Unbaked razor-sharp `POLICE` blue shield directly on the blue fuselage cheek behind Vulcan cannon!
        cb_dec.add_decal(0.64, 0.66, (sx * 1.182, -3.38, 2.34), ax, mats["decal"], uvs["POLICE_SHIELD_BLUE"])

        # Sculpted cobalt-blue cheek cannon fairing + multi-stepped machined Gyro Vulcan barrel + dark hollow muzzle!
        cb_op.add_rounded_box((0.36, 1.48, 0.36), (sx * 0.92, -4.18, 1.98), mats["blue"],     bevel=0.08, segs=2)
        cb_op.add_cyl(0.130, 0.96, (sx * 0.94, -4.45, 1.98), mats["gunmetal"], rot_deg=(90.0, 0.0, 0.0), segs=18)
        cb_op.add_cyl(0.095, 0.62, (sx * 0.94, -5.06, 1.98), mats["steel"],    rot_deg=(90.0, 0.0, 0.0), segs=16)
        cb_op.add_cyl(0.075, 0.22, (sx * 0.94, -5.44, 1.98), mats["chrome"],   rot_deg=(90.0, 0.0, 0.0), segs=16)
        cb_op.add_hollow_ring(0.075, 0.046, 0.14, (sx * 0.94, -5.54, 1.98), mats["gunmetal"], segs=14, rot_deg=(90.0, 0.0, 0.0))
        cb_op.add_cyl(0.046, 0.08, (sx * 0.94, -5.50, 1.98), mats["chassis"],  rot_deg=(90.0, 0.0, 0.0), segs=12)

        # Aft white flank trim rail + machined aviation rivets seated flush on broader angular stern!
        cb_op.add_rounded_box((0.18, 3.12, 0.26), (sx * 1.27, +3.25, 3.30), mats["white"], bevel=0.05, segs=2)
        add_micro_rivets_row(cb_op, (sx * 1.33, +2.05, 3.30), (sx * 1.33, +4.45, 3.30), 6, 0.024, 0.018, ax, mats["steel"])

    # Unbaked Razor-Sharp Nose `2` Decal hugging the steep chiseled pearl-white drop-nose slope!
    def fn_nose_2(u, v):
        y = -5.22 + v * 1.12
        ang = math.radians(110.0 - u * 40.0)
        x, yy, z = _eval_superellipse_surface(upper_white_stations, y, ang)
        rx, zb, zt, _, _ = _interp_stations(upper_white_stations, y)
        zc = 0.5 * (zb + zt)
        nv = Vector((x, 0.0, z - zc)).normalized()
        p = Vector((x, yy, z)) + nv * 0.028
        return (p.x, p.y, p.z)

    cb_dec.add_curved_decal(fn_nose_2, mats["decal"], uvs["N2"], nu=8, nv=8)

    # ==========================================================================
    # 4. HERO 2-LAYER FACETED TRANSLUCENT CRYSTAL RUBY DORSAL SIREN SPINE
    #    Reveals 3 machined chrome parabolic reflectors & glowing ruby filaments inside!
    # ==========================================================================
    # Sculpted upward-ramping pearl-white lower cradle fairings + stepped white stern fairing block (Neural-3D Proxy Cue #2!)
    for sx in (-1.0, +1.0):
        cb_op.add_tapered_prism(
            0.38, 0.24, 5.05, 4.40, 0.48,
            (sx * 0.68, +2.35, 4.68), mats["white"],
            y_shift_top=0.22, rot_deg=(+3.8, sx * -14.0, 0.0), bevel=0.06, segs=2, smooth=True,
        )
    # Prominent upward-ramping pearl-white stern housing seamlessly cradling the peaked tail of the ruby siren!
    cb_op.add_tapered_prism(1.44, 1.18, 1.98, 1.44, 0.78, (0.0, +3.75, 4.90), mats["white"], bevel=0.08, segs=2, smooth=True)
    # Brushed-chrome internal reflector tray + 4 machined chrome parabolic strobe dishes + glowing ruby filaments!
    cb_op.add_rounded_box((1.06, 4.92, 0.14), (0.0, +2.20, 4.68), mats["chrome"], rot_deg=(+2.8, 0.0, 0.0), bevel=0.03, segs=2)
    cb_op.add_rounded_box((0.20, 4.30, 0.22), (0.0, +2.10, 4.98), mats["chrome"], rot_deg=(+8.0, 0.0, 0.0), bevel=0.02, segs=1)
    for ry_b, rz_b, rh_b in ((+0.35, 4.80, 0.30), (+1.45, 5.00, 0.44), (+2.55, 5.20, 0.56), (+3.65, 5.34, 0.54)):
        cb_op.add_cyl(0.24, rh_b, (0.0, ry_b, rz_b), mats["chrome"], segs=18, r2=0.18)
        cb_cr.add_cyl(0.14, rh_b * 0.80, (0.0, ry_b, rz_b + 0.04), mats["siren_red"], segs=14)
        # Internal angled chrome prism divider ribs visible right through the crystal ruby!
        cb_op.add_rounded_box((0.86, 0.06, rh_b * 0.75), (0.0, ry_b + 0.46, rz_b + 0.04), mats["chrome"], bevel=0.012, segs=1)

    # OUTER FACETED TRANSLUCENT CRYSTAL RUBY DORSAL SIREN SHELL (`Mat_DM_CrystalRuby`, `alpha=0.52`!)
    siren_ruby_stations = [
        (-0.55,  0.34,  4.50,  4.68,  5.0,   5.0),
        (+0.55,  0.48,  4.56,  5.12,  5.4,   5.4),
        (+2.25,  0.54,  4.64,  5.58,  5.8,   5.8),
        (+3.55,  0.54,  4.72,  5.76,  5.8,   5.8),  # Tall jewel dorsal siren peak!
        (+4.45,  0.48,  4.70,  5.32,  5.4,   5.4),  # Clean crisp rear ruby prism face nestled flush into white stern cowl!
        (+4.86,  0.40,  4.64,  4.92,  5.0,   5.0),
    ]
    cb_cr.add_superellipse_loft(siren_ruby_stations, mats["crystal_ruby"], n_ring=26)

    # ==========================================================================
    # 5. RAZOR-SLEEK SWEPT 40° PEARL-WHITE & SILVER V-TAIL FINS + STERN THRUSTERS
    #    (Neural-3D Proxy Cue #4: thinner aerodynamic airfoil roots `0.13 / 0.055`!)
    # ==========================================================================
    for sx in (-1.0, +1.0):
        _add_crisp_swept_fin(
            cb_op,
            root_pos=(sx * 1.12, +3.95, 3.88),
            tip_pos=(sx * 2.94, +5.28, 5.66),
            root_chord=2.35, tip_chord=1.00, root_thick=0.13, tip_thick=0.055,
            mat=mats["white"],
        )
        _add_crisp_swept_fin(
            cb_op,
            root_pos=(sx * 1.14, +3.08, 3.90),
            tip_pos=(sx * 2.92, +4.82, 5.63),
            root_chord=0.36, tip_chord=0.20, root_thick=0.14, tip_thick=0.062,
            mat=mats["steel"],
        )
        # Twin Recessed Machined Stern Jet Exhaust Nozzles + internal afterburner ring!
        cb_op.add_cyl(0.44, 0.72, (sx * 0.58, +5.10, 2.74), mats["gunmetal"], rot_deg=(90.0, 0.0, 0.0), segs=24, r2=0.36)
        cb_op.add_hollow_ring(0.40, 0.30, 0.24, (sx * 0.58, +5.44, 2.74), mats["chrome"], segs=24, rot_deg=(90.0, 0.0, 0.0))
        cb_op.add_cyl(0.30, 0.14, (sx * 0.58, +5.42, 2.74), mats["chassis"], rot_deg=(90.0, 0.0, 0.0), segs=18)

    # Rear brake light housing + crystal ruby cover
    cb_op.add_rounded_box((1.34, 0.18, 0.28), (0.0, +5.28, 3.44), mats["chassis"], bevel=0.03, segs=2)
    cb_cr.add_rounded_box((1.22, 0.10, 0.20), (0.0, +5.35, 3.44), mats["taillight"], bevel=0.02, segs=2)

    # Ventral Gyro Wapper Emitter Ring
    cb_op.add_cyl(0.62, 0.16, (0.0, -0.55, 1.86), mats["steel"],   segs=24)
    cb_op.add_cyl(0.42, 0.12, (0.0, -0.55, 1.82), mats["chassis"], segs=20)
    cb_cr.add_cyl(0.26, 0.08, (0.0, -0.55, 1.79), mats["exhaust"], segs=18)

    # Wing-root hinge barrels on fuselage (`RotorPod_L/R` attach here — Neural-3D Proxy Cue #3 tighter/higher shoulder hug!)
    for sx in (-1.0, +1.0):
        hinge_x, ry, rz = sx * 1.14, +1.05, 3.24
        cb_op.add_cyl(0.28, 2.40, (hinge_x, ry, rz), mats["steel"], rot_deg=(90.0, 0.0, 0.0), segs=20)
        cb_op.add_cyl(0.32, 0.30, (hinge_x, ry - 1.05, rz), mats["chrome"], rot_deg=(90.0, 0.0, 0.0), segs=18)
        cb_op.add_cyl(0.32, 0.30, (hinge_x, ry + 1.05, rz), mats["chrome"], rot_deg=(90.0, 0.0, 0.0), segs=18)

    # Join fuselage + opaque fuselage CAD -> ONE unified 2K CUDA Cycles baked `DM02_PatGyror_Body`!
    op_extra = cb_op.to_mesh_obj("DM02_OpaqueExtra", None, col, split_sharp_deg=44.0)
    opaque_body = join_objects_clean("DM02_PatGyror_Body", [fus_obj, op_extra], root, col)
    if do_bake_2k:
        bake_vehicle_opaque_pbr_2k(opaque_body, "dm02_patgyror", tex_res=2048, ao_samples=16, bevel_radius=0.020, ao_distance=0.80)

    # Separate clean children for Translucent Crystal Ruby Canopy/Siren & Razor-Sharp Unbaked Decals!
    strip_unused_material_slots(cb_cr.to_mesh_obj("DM02_PatGyror_CrystalFX", root, col, split_sharp_deg=44.0))
    strip_unused_material_slots(cb_dec.to_mesh_obj("DM02_PatGyror_Decals", root, col, split_sharp_deg=0.0))

    # Dynamic Scalable Afterburner Plasma Cones (`Afterburner_L/R` contract preserved!)
    _build_afterburner_cone("Afterburner_L", (-0.58, +5.42, 2.74), root, mats, col)
    _build_afterburner_cone("Afterburner_R", (+0.58, +5.42, 2.74), root, mats, col)

    # ==========================================================================
    # 6. ENORMOUS DEEP CIRCULAR VTOL ROTOR DRUMS (`RotorPod_L/R` folding hinges preserved!)
    #    With EXACT BOOLEAN CARVED hollow beveled silver front intake tunnels + angled stator vanes
    #    + 1K CUDA Cycles PBR Bake per pod + unbaked crisp curved white `S.P.D` on blue domes!
    # ==========================================================================
    for sx, tag in ((-1.0, "L"), (+1.0, "R")):
        hinge_x, ry, rz = sx * 1.14, +1.05, 3.24
        pod_root = bpy.data.objects.new(f"RotorPod_{tag}", None)
        pod_root.location = Vector((hinge_x, ry, rz))
        pod_root.parent = root
        col.objects.link(pod_root)

        dx = sx * 0.92  # World center X = sx * 2.06m -> Total Width = 8.48m <= 8.65m (Neural-3D Proxy Cue #3)!
        pb = AutoCADBuilder(mat_list)
        pb_dec = AutoCADBuilder(mat_list)
        pb_fx  = AutoCADBuilder(mat_list)

        # Solid royal-blue inboard structural wing root STRICTLY INBOARD of spinning rotor (`0` BVH!)
        pb.add_rounded_box((0.40, 2.25, 1.48), (sx * 0.06, 0.0, -0.08), mats["blue"], bevel=0.10, segs=2)
        pb.add_cyl(0.24, 2.15, (0.0, 0.0, 0.0), mats["gunmetal"], rot_deg=(90.0, 0.0, 0.0), segs=18)

        # 6A. Deep Stepped Royal-Blue Cylindrical Rotor Drum with 2 crisp recessed equatorial panel grooves (`TSD-PatGyrer.png`!)
        drum_prof = [
            (1.64, -1.32), (1.94, -1.34), (2.10, -1.18), (2.16, -0.86),
            (2.16, -0.34), (2.09, -0.30), (2.09, -0.22), (2.16, -0.18),
            (2.16, +0.16), (2.08, +0.20), (2.08, +0.28), (2.16, +0.32),
            (2.16, +0.62), (1.64, +0.62), (1.56, +0.34), (1.56, -1.06),
        ]
        _add_lathe_z(pb, drum_prof, (dx, 0.0, 0.0), mats["blue"], segs=40, smooth=True, close_loop=True)

        # 6B. Wide Bright Pearl-White 360° Upper Collar Ring + Brushed-Silver Outer Rim Trim Band!
        collar_prof = [
            (1.44, +0.64), (1.46, +0.88), (1.58, +1.02), (1.86, +1.04),
            (2.06, +0.98), (2.18, +0.82), (2.16, +0.62), (1.64, +0.62),
        ]
        _add_lathe_z(pb, collar_prof, (dx, 0.0, 0.0), mats["white"], segs=40, smooth=True, close_loop=True)
        pb.add_hollow_ring(2.19, 2.12, 0.16, (dx, 0.0, +0.66), mats["steel"], segs=40)
        pb.add_hollow_ring(1.48, 1.36, 0.16, (dx, 0.0, +0.74), mats["chassis"], segs=36)

        # 8 crisp machined silver armor bolts around the annular collar recess!
        for bk in range(8):
            ba = 2.0 * math.pi * bk / 8.0 + math.radians(22.5)
            pb.add_cyl(0.055, 0.06, (dx + math.cos(ba) * 1.44, math.sin(ba) * 1.44, +0.82), mats["steel"], segs=10)

        # Lower gunmetal exhaust collar framing underside 6-port hover well
        lower_rim_prof = [(1.52, -1.30), (1.82, -1.38), (1.96, -1.34), (1.94, -1.18), (1.58, -1.16)]
        _add_lathe_z(pb, lower_rim_prof, (dx, 0.0, 0.0), mats["gunmetal"], segs=36, smooth=True, close_loop=True)

        # 6C. Recessed Smooth Royal-Blue Dome Cap + Unbaked Razor-Sharp Curved White `S.P.D`!
        dome_prof = [(1.38, +0.64), (1.38, +0.76)]
        for k in range(1, 7):
            t = k / 7.0
            dome_prof.append((1.38 * math.cos(t * math.pi * 0.48), +0.76 + 0.22 * math.sin(t * math.pi * 0.48)))
        dome_prof.append((0.0, +0.98))
        _add_lathe_z(pb, dome_prof, (dx, 0.0, 0.0), mats["blue"], segs=36, smooth=True, close_loop=False)

        def fn_spd_dome(u, v, _dx=dx):
            lx = (u - 0.5) * 1.84
            ly = (v - 0.5) * 0.78
            rr = min(1.34, math.hypot(lx, ly))
            ang_d = math.acos(min(1.0, rr / 1.38))
            lz = +0.76 + 0.22 * math.sin(ang_d) + 0.024
            return (_dx + lx, ly, lz)

        pb_dec.add_curved_decal(fn_spd_dome, mats["decal"], uvs["SPD_BLUE"], nu=8, nv=4)

        # 6D. Deep Underside 6-Port Circular Hover-Thruster Well (strictly clear of `Rotor_L/R` -> 0 BVH overlap!)
        pb.add_cyl(1.56, 0.16, (dx, 0.0, +0.46), mats["chassis"], segs=32, smooth_side=False)
        for pk in range(6):
            pa = 2.0 * math.pi * pk / 6.0 + math.radians(30.0)
            px, py = dx + math.cos(pa) * 1.08, math.sin(pa) * 1.08
            pb.add_cyl(0.32, 0.22, (px, py, -0.94), mats["steel"],   segs=18, r2=0.28)
            pb.add_cyl(0.22, 0.18, (px, py, -0.98), mats["chassis"], segs=16)
            pb_fx.add_cyl(0.13, 0.12, (px, py, -1.03), mats["headlight"], segs=14)
        for ang_z in (0.0, 60.0, 120.0):
            pb.add_box((3.10, 0.12, 0.08), (dx, 0.0, -1.06), mats["steel"], rot_deg=(0.0, 0.0, ang_z), bevel=0.02)

        # 6E. EXACT-BOOLEAN CARVED TALL HOLLOW BEVELED SILVER FRONT INTAKE TUNNEL + DEEP STATOR VANES!
        ix = dx + sx * 0.44
        pb.add_rounded_box((1.36, 0.68, 1.88), (ix, -1.72, -0.30), mats["blue"], bevel=0.12, segs=2)
        intake_obj = _build_pro_hollow_intake_obj(f"_DM02_Intake_{tag}", 1.38, 1.94, 0.18, 0.90, (ix, -2.62, -0.30), mats, col)
        # Deeply recessed dark-gunmetal internal compressor stator vanes (`y = -2.38`, 70cm behind lip -> realistic cavity depth!)
        for vz in (-0.52, -0.26, 0.0, +0.26, +0.52):
            pb.add_box((0.96, 0.22, 0.042), (ix, -2.36, -0.30 + vz), mats["gunmetal"], rot_deg=(+14.0, 0.0, 0.0), bevel=0.008)
        pb.add_rounded_box((1.34, 0.09, 0.09), (ix, -3.05, +0.62), mats["chrome"], bevel=0.02, segs=2)
        pb.add_rounded_box((1.34, 0.09, 0.09), (ix, -3.05, -1.22), mats["chrome"], bevel=0.02, segs=2)

        pod_extra = pb.to_mesh_obj(f"_DM02_PodExtra_{tag}", None, col, split_sharp_deg=44.0)
        pod_shroud = join_objects_clean(f"RotorPod_{tag}_Shroud", [pod_extra, intake_obj], pod_root, col)
        if do_bake_2k:
            bake_vehicle_opaque_pbr_2k(pod_shroud, f"dm02_pod_{tag.lower()}", tex_res=1024, ao_samples=16, bevel_radius=0.020, ao_distance=0.85)

        strip_unused_material_slots(pb_dec.to_mesh_obj(f"RotorPod_{tag}_Decals", pod_root, col, split_sharp_deg=0.0))
        strip_unused_material_slots(pb_fx.to_mesh_obj(f"RotorPod_{tag}_FX", pod_root, col, split_sharp_deg=44.0))

        # Articulated spinning 6-blade VTOL turbine fan STRICTLY CLEAR (`R=0.58`, `0.92 - 0.58 = 0.34 > 0.32` -> EXACT 0 BVH overlap!)
        _build_detailed_vtol_rotor(f"Rotor_{tag}", 0.58, (dx, 0.0, -0.22), pod_root, mats, col)

    # ==========================================================================
    # 7. DETAILED UPRIGHT SCISSOR-LINK RETRACTABLE 4-WHEEL LANDING GEAR + 2-LAYER SPOTLIGHT (`Z0 == 0.0000m`!)
    # ==========================================================================
    lg_f = bpy.data.objects.new("LandingGear_F", None)
    lg_f.location = Vector((0.0, -4.58, 2.12))
    lg_f.parent = root
    col.objects.link(lg_f)

    fg_op = AutoCADBuilder(mat_list)
    fg_cr = AutoCADBuilder(mat_list)
    fg_op.add_rounded_box((0.66, 1.05, 0.34), (0.0, 0.0, -0.10), mats["chassis"], bevel=0.05, segs=2)
    fg_op.add_cyl(0.14, 1.62, (0.0, +0.02, -0.82), mats["steel"],    rot_deg=(+2.0, 0.0, 0.0), segs=18)
    fg_op.add_cyl(0.17, 0.36, (0.0, +0.02, -0.44), mats["chrome"],   rot_deg=(+2.0, 0.0, 0.0), segs=18)
    fg_op.add_cyl(0.085, 1.12, (0.0, +0.36, -0.66), mats["gunmetal"], rot_deg=(-22.0, 0.0, 0.0), segs=14)
    # Machined aviation scissor torque link (`TSD-PatGyrer.png`!)
    fg_op.add_rounded_box((0.10, 0.42, 0.09), (0.0, +0.20, -1.06), mats["steel"], rot_deg=(-36.0, 0.0, 0.0), bevel=0.02, segs=1)
    fg_op.add_rounded_box((0.10, 0.42, 0.09), (0.0, +0.20, -1.34), mats["steel"], rot_deg=(+36.0, 0.0, 0.0), bevel=0.02, segs=1)
    fg_op.add_cyl(0.08, 0.36, (0.0, 0.0, -1.66), mats["steel"], rot_deg=(0.0, 90.0, 0.0), segs=14)
    # Detailed cylindrical silver forward spotlight pod + TRUE 2-layer parabolic glass lens!
    fg_op.add_cyl(0.09, 0.38, (0.0, -0.24, -1.16), mats["steel"],  rot_deg=(90.0, 0.0, 0.0), segs=14)
    fg_op.add_cyl(0.28, 0.50, (0.0, -0.62, -1.18), mats["steel"],  rot_deg=(90.0, 0.0, 0.0), segs=24)
    add_2layer_parabolic_headlamp(fg_op, fg_cr, 0.25, 0.20, (0.0, -0.88, -1.18), mats, facing="-Y")
    strip_unused_material_slots(fg_op.to_mesh_obj("LandingGear_F_Strut", lg_f, col, split_sharp_deg=44.0))
    strip_unused_material_slots(fg_cr.to_mesh_obj("LandingGear_F_Glass", lg_f, col, split_sharp_deg=44.0))

    for sx, st in ((-1.0, "L"), (+1.0, "R")):
        build_styled_wheel(f"Wheel_F{st}", 0.46, 0.28, (sx * 0.42, 0.0, -1.66), lg_f, mats, col, style="aircraft", steer=True)

    for sx, tag in ((-1.0, "L"), (+1.0, "R")):
        lg_r = bpy.data.objects.new(f"LandingGear_R{tag}", None)
        lg_r.location = Vector((sx * 1.04, +2.65, 2.24))
        lg_r.parent = root
        col.objects.link(lg_r)

        rg = AutoCADBuilder(mat_list)
        rg.add_rounded_box((0.36, 1.18, 1.72), (sx * -0.02, 0.0, -0.64), mats["blue"],  bevel=0.08, segs=2)
        rg.add_rounded_box((0.16, 0.84, 1.26), (sx * +0.10, 0.0, -0.72), mats["white"], bevel=0.04, segs=2)
        rg.add_tapered_prism(0.48, 0.64, 1.48, 1.72, 0.44, (sx * -0.06, 0.0, -0.02), mats["blue"], bevel=0.08, segs=2, smooth=True)
        rg.add_cyl(0.11, 1.56, (0.0, 0.0, -0.82), mats["steel"], segs=16)
        rg.add_cyl(0.085, 0.14, (sx * 0.08, 0.0, -1.66), mats["steel"], rot_deg=(0.0, 90.0, 0.0), segs=14)
        strip_unused_material_slots(rg.to_mesh_obj(f"LandingGear_R{tag}_Leg", lg_r, col, split_sharp_deg=44.0))

        build_styled_wheel(f"Wheel_R{tag}", 0.58, 0.38, (sx * 0.44, 0.0, -1.66), lg_r, mats, col, style="aircraft", steer=False)

    return root


if __name__ == "__main__":
    subprocess.run(["python3", os.path.join(ROOT, "tools", "dm_cad_kit.py"), "--gen-decals"], check=True)
    with open(DECAL_UV_JSON, "r", encoding="utf-8") as f:
        uvs = json.load(f)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("PRO_DM02")
    bpy.context.scene.collection.children.link(col)
    v2 = build_dm02_patgyror_pro(None, uvs, col, do_bake_2k=True)
    out_blend = os.path.join(ROOT, "work", "_pro_dm02_test.blend")
    bpy.ops.wm.save_as_mainfile(filepath=out_blend)
    print("SAVED_PRO_DM02_BLEND ->", out_blend)
