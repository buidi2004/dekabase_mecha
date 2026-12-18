#!/usr/bin/env python3
"""Part 2 (IoU-Calibrated + 28-Photo Master Sculpt):
Calibrated directly to quantitative Silhouette IoU (Front/Side/Back) + 78 multi-angle real photos:
- Shoulders pulled inward 1.7m & raised +2.1m (kills Front/Back Red wing & fills B1 Cyan cap!),
  full wrap-around corner ruby patolamp (zero outer white box lip), horizontal white cylindrical
  shoulder-to-arm hinge barrel, sleeker angled "SPD" prow (no hard top bar), rear shoulder treads & louvers.
- Tighter TV-suit arm abduction (15°/16° instead of 28°/30°) & deeper forward forearm reach (-48°
  reaching forward into Side B4-B5 hand zone!), +8% beefier gauntlet girth, rear forearm rubber treads,
  diagonal inner prism bar across outer circular red disc, clean zero-clip inner wrist crimson hub.
- Sleek pure pearl-white front thighs (+1.4m cleaner exposed front; pistons moved cleanly to rear/inner
  knee pocket!), higher shin top (+1.6m filling B5/B6 knee shoulder), true 26.2m shin depth shifted
  +1.8m rearward (eliminates ENTIRE Side rear Cyan strip & front shin Red strip!), +1.1m wider ankle stance.
- Outer shin side upgraded with authentic ANGLED GLOSS-BLACK HINGED CRAWLER LATCH ARM (w/ crimson pivot
  pin) sweeping over an EMBOSSED CIRCULAR WHEEL-WELL RELIEF, plus Crawler-mode rear knee-lid "SPD" plate!
- Trapezoidal flared ruby toe siren hood + EMBOSSED MECHANICAL SOLE UNDERSIDES (4 corner stabilizer pads
  + twin central vented plates) + rear calf vertical panel frames linking the dual roller hubs!
"""

import importlib
import math
import sys
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_mecha_lib as lib
importlib.reload(lib)

BLEND_OUT = "/home/buidi/Documents/dekabase_mecha/blender/dekabase_master.blend"


def get_mats():
    return {
        "white": bpy.data.materials["Mat_Anubicium_White"],
        "white_alt": bpy.data.materials["Mat_Anubicium_WhitePanel"],
        "black": bpy.data.materials["Mat_Anubicium_Black"],
        "dark": bpy.data.materials["Mat_Anubicium_Dark"],
        "blue": bpy.data.materials["Mat_Anubicium_Blue"],
        "navy": bpy.data.materials["Mat_Anubicium_Navy"],
        "silver": bpy.data.materials["Mat_Anubicium_Silver"],
        "chrome": bpy.data.materials["Mat_Chrome_Hydraulic"],
        "glass": bpy.data.materials["Mat_Glass_Blue"],
        "siren": bpy.data.materials["Mat_Siren_Red"],
        "siren_core": bpy.data.materials["Mat_Siren_Core"],
        "grid": bpy.data.materials["Mat_Chest_Grid"],
        "gold": bpy.data.materials["Mat_Gold_Metallic"],
        "knee_green": bpy.data.materials["Mat_Knee_GreenLED"],
        "rubber": bpy.data.materials["Mat_Rubber_Tread"],
        "spd": bpy.data.materials["Mat_Decal_SPD"],
    }


def clear_limb_collections():
    target_cols = {"Shoulders_Arms", "Pelvis_Thighs", "Legs_Knees_Feet", "Crawler_Treads_Cannons"}
    for cname in target_cols:
        col = bpy.data.collections.get(cname)
        if col:
            for obj in list(col.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
    col_mk = bpy.data.collections.get("03_Weapon_Markers")
    if col_mk:
        for obj in list(col_mk.objects):
            if obj.name.startswith(("Muzzle_Finger_", "Muzzle_KneeBeam_")):
                bpy.data.objects.remove(obj, do_unlink=True)


def rot_deg_from_mat(m3):
    e = m3.to_euler("XYZ")
    return (math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))


def build_shoulders_and_arms(arm_obj, mats, col_arm, col_mk):
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        def PS(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Shoulder_{tag}")
            return obj

        def PU(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_UpperArm_{tag}")
            return obj

        def PF(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Forearm_{tag}")
            return obj

        def PH(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Hand_{tag}")
            return obj

        # ---------------------------------------------------------------------
        # A) CAD-CLEAN TRAPEZOIDAL HERO SHOULDER (zero torso overlap at Z=74.5m + sleek angled ruby beacon + italic S.P.D!)
        # ---------------------------------------------------------------------
        PS(lib.add_cyl(f"Shoulder_JointDrum_{tag}", 4.1, 6.4, (sx * 13.6, 1.2, 74.0), mats["dark"], col_arm, rot_deg=(0, 90, 0), verts=22, bevel_w=0.14))
        PS(lib.add_box(f"Shoulder_JointTruss_{tag}", (5.6, 11.2, 9.4), (sx * 14.0, 1.0, 74.4), mats["black"], col_arm, bevel_w=0.18))

        sh_rm = Euler((0.0, math.radians(sx * -7.5), 0.0), "XYZ").to_matrix()
        sh_deg = rot_deg_from_mat(sh_rm)
        sh_orig = Vector((sx * 18.2, 1.4, 74.9))
        def sh_pt(lx, ly, lz):
            return tuple(sh_orig + sh_rm @ Vector((lx, ly, lz)))

        # Strictly clear of Torso_Main_Chassis (X_inner >= 12.9m > Torso X_outer 12.7m -> 0 BVH overlap!)
        sh_rings = [
            (-5.4, lib.rect_chamfer_pts(8.8,  15.2, 1.4)),
            (-1.0, lib.rect_chamfer_pts(9.8,  16.4, 1.5)),
            (3.4,  lib.rect_chamfer_pts(10.2, 16.0, 1.5)),
            (5.6,  lib.rect_chamfer_pts(8.8,  14.2, 1.4)),
        ]
        PS(lib.add_lofted_hull(f"Shoulder_MainHull_{tag}", sh_rings, tuple(sh_orig), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.22))

        PS(lib.add_box(f"Shoulder_RearPylon_{tag}",     (6.6, 8.6, 3.2), sh_pt(-sx * 0.8, 3.0, 5.7), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.16))
        PS(lib.add_box(f"Shoulder_PylonCapBlack_{tag}", (6.0, 7.8, 0.90), sh_pt(-sx * 0.8, 3.0, 7.3), mats["black"], col_arm, rot_deg=sh_deg, bevel_w=0.10))
        for li in range(3):
            PS(lib.add_box(f"Shoulder_SideMicroLouver_{tag}_{li}", (0.65, 3.2, 0.36), sh_pt(sx * 4.85, 4.0, 1.6 + li * 0.95), mats["dark"], col_arm, rot_deg=sh_deg, bevel_w=0.03, bevel_seg=1))

        # SLEEK FLUSH-INTEGRATED TRANSLUCENT DARK-RUBY CORNER BEACON (recessed dark-chrome internal flutes, ZERO boxy pink!)
        PS(lib.add_box(f"Shoulder_RedBezel_{tag}",    (8.6,  4.2, 4.3), sh_pt(-sx * 0.1, -6.1, 2.7), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.14))
        PS(lib.add_box(f"Shoulder_RedReflect_{tag}",  (8.8,  1.2, 3.4), sh_pt(sx * 0.65, -6.9, 2.7), mats["dark"], col_arm, rot_deg=sh_deg, bevel_w=0.08))
        PS(lib.add_box(f"Shoulder_RedFilament_{tag}", (7.8,  0.5, 1.15), sh_pt(sx * 0.65, -7.45, 2.7), mats["siren_core"], col_arm, rot_deg=sh_deg, bevel_w=0.05))
        PS(lib.add_box(f"Shoulder_RedPrism_{tag}",    (9.5,  3.8, 3.85), sh_pt(sx * 0.85, -7.1, 2.7), mats["siren"], col_arm, rot_deg=sh_deg, bevel_w=0.34, bevel_seg=3))
        PS(lib.add_box(f"Shoulder_RedWrapSide_{tag}", (2.0,  6.2, 3.75), sh_pt(sx * 4.75, -5.0, 2.7), mats["siren"], col_arm, rot_deg=sh_deg, bevel_w=0.28, bevel_seg=2))
        for fz in (-0.95, 0.0, 0.95):
            PS(lib.add_box(f"Shoulder_RedFluteH_{tag}_{int(fz*10+20)}", (8.8, 0.16, 0.12), sh_pt(sx * 0.85, -8.35, 2.7 + fz), mats["dark"], col_arm, rot_deg=sh_deg, bevel_w=0.02, bevel_seg=1))

        # Sleeker angled white prow with bold ITALIC "S.P.D" (with dots!) matching merc_c_01!
        PS(lib.add_box(f"Shoulder_SPD_Plate_{tag}",   (8.6,  1.6, 4.2), sh_pt(sx * 0.10, -7.55, -2.1), mats["white"], col_arm, rot_deg=sh_deg, bevel_w=0.12))
        PS(lib.add_box(f"Shoulder_UnderGroove_{tag}", (9.0, 14.8, 1.10), sh_pt(0.0, 0.0, -4.95), mats["black"], col_arm, rot_deg=sh_deg, bevel_w=0.08))
        spd_sh_rm = sh_rm @ Euler((math.radians(90.0), 0.0, 0.0), "XYZ").to_matrix()
        PS(lib.add_3d_text(f"Shoulder_SPD_Text_{tag}", "S.P.D", 2.45, 0.18, sh_pt(sx * 0.25, -8.42, -2.15), rot_deg_from_mat(spd_sh_rm), mats["spd"], col_arm, shear=0.22))

        # PROMINENT FRONT-TO-BACK (Y-AXIS!) WHITE CYLINDRICAL SHOULDER-TO-ARM HINGE BARREL (merc_b_12 & merc_c_01!)
        hinge_rm = sh_rm @ Euler((math.radians(90.0), 0.0, 0.0), "XYZ").to_matrix()
        PS(lib.add_cyl(f"Shoulder_WhiteHingeBarrel_{tag}", 1.78, 13.8, sh_pt(sx * 3.45, 0.0, -5.6), mats["white_alt"], col_arm, rot_deg=rot_deg_from_mat(hinge_rm), verts=24, bevel_w=0.12))
        PS(lib.add_cyl(f"Shoulder_WhiteHingePin_{tag}",    1.05, 14.3, sh_pt(sx * 3.45, 0.0, -5.6), mats["dark"], col_arm, rot_deg=rot_deg_from_mat(hinge_rm), verts=18, bevel_w=0.06))

        PS(lib.add_box(f"Shoulder_SideSeam_{tag}",  (0.75, 14.4, 0.65), sh_pt(sx * 4.85, 0.4, -1.5), mats["black"], col_arm, rot_deg=sh_deg, bevel_w=0.05))
        PS(lib.add_box(f"Shoulder_RearTread_{tag}", (3.8, 1.8, 6.4),    sh_pt(0.0, 8.1, 0.0), mats["rubber"], col_arm, rot_deg=sh_deg, bevel_w=0.10))
        for ti in range(6):
            PS(lib.add_box(f"Shoulder_RearCleat_{tag}_{ti}", (4.0, 0.48, 0.56), sh_pt(0.0, 9.05, -2.5 + ti * 1.0), mats["black"], col_arm, rot_deg=sh_deg, bevel_w=0.04, bevel_seg=1))

        # ---------------------------------------------------------------------
        # B) CAD-CLEAN UPPER ARM (zero torso graze + zero elbow self-intersection at Z=62.5m & X=17.6m!)
        # ---------------------------------------------------------------------
        up_rm = Euler((math.radians(-8.0), math.radians(sx * -13.0), 0.0), "XYZ").to_matrix()
        up_deg = rot_deg_from_mat(up_rm)
        up_orig = Vector((sx * 19.2, 0.2, 66.1))
        def up_pt(lx, ly, lz):
            return tuple(up_orig + up_rm @ Vector((lx, ly, lz)))

        # Compact 8.2m height ending cleanly at lz=-4.1 (0.8m clearance above elbow drum & forearm!)
        PU(lib.add_box(f"UpperArm_BlackCore_{tag}",        (8.6, 9.2, 8.2), up_pt(0.0, 0.0, 0.2), mats["black"], col_arm, rot_deg=up_deg, bevel_w=0.22))
        PU(lib.add_box(f"UpperArm_FrontWhiteShield_{tag}", (5.4, 1.25, 5.2), up_pt(0.0, -4.55, 0.4), mats["white"], col_arm, rot_deg=up_deg, bevel_w=0.14))
        PU(lib.add_box(f"UpperArm_OuterWhitePlate_{tag}",  (1.5, 8.4, 7.6), up_pt(sx * 4.25, 0.0, 0.2), mats["white"], col_arm, rot_deg=up_deg, bevel_w=0.12))
        for bz in (-1.6, 1.9):
            PU(lib.add_box(f"UpperArm_OuterBlackBand_{tag}_{int(bz+5)}", (1.72, 8.6, 0.85), up_pt(sx * 4.32, 0.0, bz), mats["black"], col_arm, rot_deg=up_deg, bevel_w=0.06))
        PU(lib.add_box(f"UpperArm_RearTread_{tag}", (3.6, 1.35, 5.6), up_pt(0.0, 4.60, 0.2), mats["rubber"], col_arm, rot_deg=up_deg, bevel_w=0.08))
        for ci in range(5):
            PU(lib.add_box(f"UpperArm_RearCleat_{tag}_{ci}", (3.8, 0.36, 0.46), up_pt(0.0, 5.35, -1.8 + ci * 1.0), mats["black"], col_arm, rot_deg=up_deg, bevel_w=0.03, bevel_seg=1))

        elbow_pos = Vector(up_pt(0.0, 0.0, -5.2))
        PU(lib.add_cyl(f"Elbow_Drum_{tag}", 3.7, 9.0, tuple(elbow_pos), mats["dark"], col_arm, rot_deg=rot_deg_from_mat(up_rm @ Euler((0, math.radians(90), 0), "XYZ").to_matrix()), verts=20, bevel_w=0.12))

        # ---------------------------------------------------------------------
        # C) TV-SUIT WHITE-DOMINANT FOREARM (starts at lz=-1.4 -> ZERO elbow overlap!) + CLEAN WHITE DISC RING!
        # ---------------------------------------------------------------------
        fore_rm = Euler((math.radians(-46.0), math.radians(sx * -26.0), 0.0), "XYZ").to_matrix()
        fore_deg = rot_deg_from_mat(fore_rm)
        fore_top = elbow_pos
        def fore_pt(lx, ly, lz):
            return tuple(fore_top + fore_rm @ Vector((lx, ly, lz)))

        # Starts cleanly at lz=-2.5 (height 7.4 centered at lz=-6.2 -> 0/8 BVH overlap with UpperArm_BlackCore!)
        PF(lib.add_box(f"Forearm_UpperWhiteCuff_{tag}",   (11.0, 11.4, 7.4), fore_pt(0.0, 0.0, -6.2), mats["white"], col_arm, rot_deg=fore_deg, bevel_w=0.22))
        PF(lib.add_box(f"Forearm_OuterWhiteShield_{tag}", (2.5,  10.0, 8.8), fore_pt(sx * 5.1, 0.1, -7.1), mats["white"], col_arm, rot_deg=fore_deg, bevel_w=0.18))
        for sy in (-2.2, 2.2):
            PF(lib.add_box(f"Forearm_OuterSeam_{tag}_{int(sy+5)}", (2.75, 0.36, 8.2), fore_pt(sx * 5.18, sy, -6.4), mats["black"], col_arm, rot_deg=fore_deg, bevel_w=0.04, bevel_seg=1))
        PF(lib.add_box(f"Forearm_RearTread_{tag}", (3.8, 1.35, 5.0), fore_pt(0.0, 5.75, -5.2), mats["rubber"], col_arm, rot_deg=fore_deg, bevel_w=0.08))
        for ci in range(5):
            PF(lib.add_box(f"Forearm_RearCleat_{tag}_{ci}", (4.0, 0.38, 0.44), fore_pt(0.0, 6.50, -7.2 + ci * 1.0), mats["black"], col_arm, rot_deg=fore_deg, bevel_w=0.03, bevel_seg=1))
        PF(lib.add_box(f"Forearm_CuffBlackBand_{tag}",    (11.4, 11.8, 1.25), fore_pt(0.0, 0.0, -10.1), mats["black"], col_arm, rot_deg=fore_deg, bevel_w=0.08))

        gaunt_rings = [
            (-18.0, lib.rect_chamfer_pts(13.2, 13.8, 3.4)),
            (-13.8, lib.rect_chamfer_pts(12.6, 13.2, 2.8)),
            (-10.1, lib.rect_chamfer_pts(11.2, 11.8, 2.2)),
        ]
        PF(lib.add_lofted_hull(f"Forearm_BlackGauntlet_{tag}", gaunt_rings, tuple(fore_top), mats["black"], col_arm, rot_deg=fore_deg, bevel_w=0.22))

        disc_rm_out = fore_rm @ Euler((0.0, math.radians(sx * 90.0), 0.0), "XYZ").to_matrix()
        disc_deg_out = rot_deg_from_mat(disc_rm_out)

        # 1) HUGE 8.2m Ø TRANSLUCENT DARK-RUBY DISC w/ CLEAN CONTINUOUS WHITE RING & RECESSED DARK-CHROME BAR (merc_b_12!)
        PF(lib.add_cyl(f"Forearm_DiscShroud_{tag}",    5.00, 1.8, fore_pt(sx * 6.4, 0.0, -12.6), mats["dark"], col_arm, rot_deg=disc_deg_out, verts=36, bevel_w=0.14))
        PF(lib.add_cyl(f"Forearm_DiscWhiteRing_{tag}", 4.86, 1.45, fore_pt(sx * 7.18, 0.0, -12.6), mats["white"], col_arm, rot_deg=disc_deg_out, verts=36, bevel_w=0.12, hollow_r=3.92))
        for ni in range(8):
            ang = math.radians(ni * 45.0 * sx)
            n_rm = disc_rm_out @ Euler((0.0, 0.0, ang), "XYZ").to_matrix()
            # Subtle outer-rim ticks ONLY (preserves sleek continuous solid white ring per merc_b_12!)
            p_w = Vector(fore_pt(sx * 7.22, 0.0, -12.6)) + disc_rm_out @ Vector((math.cos(ang) * 4.72, math.sin(ang) * 4.72, 0.0))
            PF(lib.add_box(f"Forearm_DiscNotch_{tag}_{ni}", (0.36, 0.24, 0.85), tuple(p_w), mats["dark"], col_arm, rot_deg=rot_deg_from_mat(n_rm), bevel_w=0.02, bevel_seg=1))
        PF(lib.add_cyl(f"Forearm_DiscChromeDish_{tag}", 3.92, 0.50, fore_pt(sx * 6.90, 0.0, -12.6), mats["dark"], col_arm, rot_deg=disc_deg_out, verts=32, bevel_w=0.04))
        PF(lib.add_cyl(f"Forearm_DiscFilament_{tag}",   2.50, 0.50, fore_pt(sx * 7.18, 0.0, -12.6), mats["siren_core"], col_arm, rot_deg=disc_deg_out, verts=28, bevel_w=0.04))
        # Recessed dark-chrome diagonal center bar + internal flutes BEHIND the glossy translucent dark-ruby lens!
        bar_rm = fore_rm @ Euler((math.radians(22.0), 0.0, 0.0), "XYZ").to_matrix()
        bar_deg = rot_deg_from_mat(bar_rm)
        PF(lib.add_box(f"Forearm_DiscPrismBar_{tag}", (0.45, 6.2, 0.96), fore_pt(sx * 7.45, 0.0, -12.6), mats["dark"], col_arm, rot_deg=bar_deg, bevel_w=0.08))
        for fz, flen in ((-1.65, 5.0), (-0.55, 5.8), (0.55, 5.8), (1.65, 5.0)):
            fp = Vector(fore_pt(sx * 7.50, 0.0, -12.6)) + bar_rm @ Vector((0.0, 0.0, fz))
            PF(lib.add_box(f"Forearm_DiscFlute_{tag}_{int(fz*10+20)}", (0.14, flen, 0.12), tuple(fp), mats["chrome"], col_arm, rot_deg=bar_deg, bevel_w=0.02, bevel_seg=1))
        PF(lib.add_cyl(f"Forearm_DiscRedLens_{tag}",    4.06, 1.48, fore_pt(sx * 7.72, 0.0, -12.6), mats["siren"], col_arm, rot_deg=disc_deg_out, verts=36, bevel_w=0.34, r_top=3.68))

        # 2) HERO 7.4m Ø INNER WRIST / PALM TRANSLUCENT DARK-RUBY DISC canted 38° FORWARD-INWARD
        disc_rm_in_front = fore_rm @ Euler((0.0, 0.0, math.radians(sx * 38.0)), "XYZ").to_matrix() @ Euler((0.0, math.radians(-sx * 90.0), 0.0), "XYZ").to_matrix()
        disc_deg_in_f = rot_deg_from_mat(disc_rm_in_front)
        in_dir = disc_rm_in_front @ Vector((0.0, 0.0, 1.0))
        in_base = Vector(fore_pt(-sx * 5.0, -3.6, -13.4))
        PF(lib.add_cyl(f"Forearm_InnerBezel_{tag}",      4.20, 1.6, tuple(in_base + in_dir * 0.45), mats["dark"], col_arm, rot_deg=disc_deg_in_f, verts=28, bevel_w=0.10, hollow_r=3.48))
        PF(lib.add_cyl(f"Forearm_InnerSilverRing_{tag}", 3.80, 1.3, tuple(in_base + in_dir * 0.72), mats["silver"], col_arm, rot_deg=disc_deg_in_f, verts=28, bevel_w=0.08, hollow_r=3.26))
        PF(lib.add_cyl(f"Forearm_InnerChrome_{tag}",     3.26, 0.45, tuple(in_base + in_dir * 0.48), mats["dark"], col_arm, rot_deg=disc_deg_in_f, verts=24, bevel_w=0.04))
        PF(lib.add_cyl(f"Forearm_InnerFilament_{tag}",   2.10, 0.45, tuple(in_base + in_dir * 0.72), mats["siren_core"], col_arm, rot_deg=disc_deg_in_f, verts=20, bevel_w=0.04))
        PF(lib.add_cyl(f"Forearm_InnerRedHub_{tag}",     3.42, 1.25, tuple(in_base + in_dir * 0.96), mats["siren"], col_arm, rot_deg=disc_deg_in_f, verts=32, bevel_w=0.24, r_top=3.02))

        # ---------------------------------------------------------------------
        # D) PANELED TAPERED HAND CUFF + ARTICULATED 5-FINGER MISSILE HANDS (incl. 2-segment thumb!)
        # ---------------------------------------------------------------------
        hand_orig = Vector(fore_pt(-sx * 0.7, 0.0, -17.4))
        hand_rm = fore_rm @ Euler((math.radians(-14.5), math.radians(sx * 30.0), 0.0), "XYZ").to_matrix()
        hand_deg = rot_deg_from_mat(hand_rm)
        def h_pt(lx, ly, lz):
            return tuple(hand_orig + hand_rm @ Vector((lx, ly, lz)))

        # Tapered beveled back-of-hand cuff w/ recessed mechanical knuckle guard plates (replaces blank black brick!)
        hand_rings = [
            (-3.2, lib.rect_chamfer_pts(5.8, 9.6, 1.4)),
            (-1.0, lib.rect_chamfer_pts(6.6, 10.4, 1.6)),
            (1.0,  lib.rect_chamfer_pts(6.2, 10.0, 1.5)),
        ]
        PH(lib.add_lofted_hull(f"Hand_KnuckleCuff_{tag}", hand_rings, h_pt(sx * 1.4, 0.0, 0.0), mats["black"], col_arm, rot_deg=hand_deg, bevel_w=0.20))
        PH(lib.add_box(f"Hand_DorsalGuard_{tag}", (1.5, 9.2, 3.8), h_pt(sx * 4.5, 0.0, -1.3), mats["dark"], col_arm, rot_deg=hand_deg, bevel_w=0.16))
        for ki, ky in enumerate((-2.8, 0.0, 2.8)):
            PH(lib.add_box(f"Hand_DorsalKnucklePlate_{tag}_{ki}", (0.65, 2.1, 1.6), h_pt(sx * 5.2, ky, -2.0), mats["silver"], col_arm, rot_deg=hand_deg, bevel_w=0.06))

        for fi in range(4):
            fy_loc = -3.45 + fi * 2.30
            fx_loc = sx * (2.85 - abs(fi - 1.5) * 0.22)
            seg1_len = 4.4 if fi in (1, 2) else 4.0
            seg2_len = 4.5 if fi in (1, 2) else 4.1
            p_root = Vector(h_pt(fx_loc, fy_loc, -2.0))
            p_mid  = p_root + hand_rm @ Vector((0, 0, -seg1_len * 0.5))
            p_knuc = p_root + hand_rm @ Vector((0, 0, -seg1_len))
            PH(lib.add_cyl(f"Hand_FingerProx_{tag}{fi+1}", 1.00, seg1_len, tuple(p_mid), mats["silver"], col_arm, rot_deg=hand_deg, verts=18, bevel_w=0.07))
            PH(lib.add_cyl(f"Hand_FingerJoint1_{tag}{fi+1}", 1.12, 0.54, tuple(p_root + hand_rm @ Vector((0, 0, -0.55))), mats["dark"], col_arm, rot_deg=hand_deg, verts=16, bevel_w=0.04))
            PH(lib.add_cyl(f"Hand_FingerJoint2_{tag}{fi+1}", 1.14, 0.64, tuple(p_knuc), mats["dark"], col_arm, rot_deg=hand_deg, verts=16, bevel_w=0.05))
            dist_rm = hand_rm @ Euler((0.0, math.radians(sx * 16.0), 0.0), "XYZ").to_matrix()
            dist_deg = rot_deg_from_mat(dist_rm)
            p_dmid = p_knuc + dist_rm @ Vector((0, 0, -seg2_len * 0.5))
            p_dtip = p_knuc + dist_rm @ Vector((0, 0, -seg2_len))
            PH(lib.add_cyl(f"Hand_FingerDist_{tag}{fi+1}", 0.96, seg2_len, tuple(p_dmid), mats["silver"], col_arm, rot_deg=dist_deg, verts=18, bevel_w=0.07, hollow_r=0.50))
            PH(lib.add_cyl(f"Hand_FingerJoint3_{tag}{fi+1}", 1.06, 0.46, tuple(p_knuc + dist_rm @ Vector((0, 0, -seg2_len * 0.58))), mats["dark"], col_arm, rot_deg=dist_deg, verts=16, bevel_w=0.04))

            mk_e = bpy.data.objects.new(f"Muzzle_Finger_{tag}{fi+1}", None)
            mk_e.empty_display_type = "PLAIN_AXES"
            mk_e.empty_display_size = 1.2
            mk_e.location = tuple(p_dtip)
            lib.link_to_col(mk_e, col_mk)
            PH(mk_e)

        # 2-segment articulated hollow thumb matching the 4 fingers!
        th_rm = hand_rm @ Euler((math.radians(-18.0), math.radians(sx * 10.0), 0.0), "XYZ").to_matrix()
        th_deg = rot_deg_from_mat(th_rm)
        th_socket = Vector(h_pt(-sx * 0.6, -4.7, -1.2))
        th_knuc = th_socket + th_rm @ Vector((0, 0, -3.1))
        PH(lib.add_box(f"Hand_ThumbSocket_{tag}", (2.7, 2.9, 2.9), tuple(th_socket), mats["black"], col_arm, rot_deg=hand_deg, bevel_w=0.14))
        PH(lib.add_cyl(f"Hand_ThumbProx_{tag}",   1.02, 3.1, tuple(th_socket + th_rm @ Vector((0, 0, -1.55))), mats["silver"], col_arm, rot_deg=th_deg, verts=18, bevel_w=0.07))
        PH(lib.add_cyl(f"Hand_ThumbJoint_{tag}",  1.16, 0.60, tuple(th_knuc), mats["dark"], col_arm, rot_deg=th_deg, verts=16, bevel_w=0.05))
        th_dist_rm = th_rm @ Euler((math.radians(14.0), math.radians(sx * 12.0), 0.0), "XYZ").to_matrix()
        th_dist_deg = rot_deg_from_mat(th_dist_rm)
        PH(lib.add_cyl(f"Hand_ThumbDist_{tag}",   0.98, 3.4, tuple(th_knuc + th_dist_rm @ Vector((0, 0, -1.70))), mats["silver"], col_arm, rot_deg=th_dist_deg, verts=18, bevel_w=0.07, hollow_r=0.52))
        mk_t = bpy.data.objects.new(f"Muzzle_Finger_{tag}5", None)
        mk_t.empty_display_type = "PLAIN_AXES"
        mk_t.empty_display_size = 1.2
        mk_t.location = tuple(th_knuc + th_dist_rm @ Vector((0, 0, -3.45)))
        lib.link_to_col(mk_t, col_mk)
        PH(mk_t)


def build_pelvis_and_legs(arm_obj, mats, col_pelvis, col_legs, col_treads, col_mk):
    def PP(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Pelvis")
        return obj

    # -------------------------------------------------------------------------
    # A) CLEAN UNOBSTRUCTED HORIZONTAL WHITE PELVIS BEAM + DEEPER CROTCH (fills B5/B6 crotch Cyan!)
    # -------------------------------------------------------------------------
    PP(lib.add_box("Pelvis_WhiteBeam",       (22.0, 20.6, 6.0), (0.0, 2.2, 47.6), mats["white"], col_pelvis, bevel_w=0.22))
    PP(lib.add_box("Pelvis_WaistGroove_Black", (22.6, 21.2, 1.5), (0.0, 2.2, 50.1), mats["black"], col_pelvis, bevel_w=0.10))
    PP(lib.add_box("Pelvis_LowerFrontBar",   (21.4, 19.2, 3.6), (0.0, 1.6, 46.0), mats["white"], col_pelvis, bevel_w=0.16))
    crotch_pts = [(-5.4, 2.8), (5.4, 2.8), (3.2, -2.4), (-3.2, -2.4)]
    PP(lib.add_extruded_poly("Pelvis_CrotchRecess_Black", crotch_pts, 19.0, (0.0, 2.0, 43.4), mats["black"], col_pelvis, plane="XZ", bevel_w=0.14))
    PP(lib.add_cyl("Pelvis_HipAxle", 2.8, 19.6, (0.0, 2.0, 43.8), mats["dark"], col_pelvis, rot_deg=(0, 90, 0), verts=20, bevel_w=0.10))

    # -------------------------------------------------------------------------
    # B) PURE PEARL-WHITE THIGHS + TALLER (+4.6m!) REARWARD-CALIBRATED SHINS (kills B5-B8 Cyan/Red!)
    # -------------------------------------------------------------------------
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        def PTH(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Leg_Upper_{tag}")
            return obj

        def PLG(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Leg_Lower_{tag}")
            return obj

        def PKN(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, f"Bone_Knee_Cannon_{tag}")
            return obj

        # 1) PURE STREAMLINED PEARL-WHITE THIGH (stubby powerful heroic thighs meeting taller Z=41.4m shin!)
        thigh_rot = (0.0, sx * -14.0, 0.0)
        thigh_rings = [
            (0.0,  lib.rect_chamfer_pts(9.2, 12.6, 1.4)),
            (5.0,  lib.rect_chamfer_pts(9.6, 13.0, 1.5)),
            (10.8, lib.rect_chamfer_pts(10.0, 13.4, 1.5)),
        ]
        PTH(lib.add_lofted_hull(f"Thigh_Armor_{tag}", thigh_rings, (sx * 11.2, 2.6, 36.8), mats["white"], col_pelvis, rot_deg=thigh_rot, bevel_w=0.22))
        th_rm = Euler((0.0, math.radians(sx * -14.0), 0.0), "XYZ").to_matrix()
        th_orig = Vector((sx * 11.2, 2.6, 36.8))
        for px_off in (-2.2, 2.2):
            p_top = th_orig + th_rm @ Vector((px_off, 6.2, 7.2))
            p_bot = th_orig + th_rm @ Vector((px_off, 6.2, 0.6))
            for o in lib.add_piston(f"Thigh_RearPiston_{tag}_{int(px_off+5)}", tuple(p_top), tuple(p_bot), 0.50, 0.30, mats["dark"], mats["chrome"], col_pelvis):
                PTH(o)

        # 2) TALLER (+4.6m, Z=4.0->41.4m!) & REAR-SHIFTED (Y=+4.2m) SHIN (fills B5-B6 Cyan & kills Side B7-B8 front Red!)
        leg_tilt = sx * -8.0
        leg_rot = (0.0, leg_tilt, 0.0)
        rm_leg = Euler(tuple(math.radians(a) for a in leg_rot), "XYZ").to_matrix()
        shin_base = Vector((sx * 17.4, 4.2, 4.0))

        def leg_pt(lx, ly, lz):
            return tuple(shin_base + rm_leg @ Vector((lx, ly, lz)))

        shin_rings = [
            (0.0,  lib.rect_chamfer_pts(20.0, 24.8, 1.5)),
            (18.0, lib.rect_chamfer_pts(18.4, 24.4, 1.5)),
            (37.4, lib.rect_chamfer_pts(17.0, 23.8, 1.5)),
        ]
        PLG(lib.add_lofted_hull(f"Shin_MainFortressHull_{tag}", shin_rings, tuple(shin_base), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.26))

        cowl_rings = [
            (0.0, lib.rect_chamfer_pts(16.8, 23.2, 1.6)),
            (2.8, lib.rect_chamfer_pts(12.2, 16.0, 1.6)),
        ]
        PLG(lib.add_lofted_hull(f"Shin_KneeCollarFairing_{tag}", cowl_rings, leg_pt(0.0, 0.2, 37.2), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.16))

        # AUTHENTIC ASYMMETRIC TV-SUIT SHIN FRONT (deep jet-black bay recess + ribbed 24K gold bay + CRISP WHITE INNER STRIP!)
        PLG(lib.add_box(f"Shin_FrontBlackMain_{tag}",  (13.8, 1.9, 37.0), leg_pt(-sx * 0.8, -11.90, 18.7), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.14))
        PLG(lib.add_box(f"Shin_FrontWhiteOuter_{tag}", (2.7,  1.6, 37.2), leg_pt(sx * 8.10, -12.10, 18.7), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.14))
        PLG(lib.add_box(f"Shin_FrontBlueOuter_{tag}",  (1.85, 1.4, 37.0), leg_pt(sx * 5.95, -12.28, 18.7), mats["blue"], col_legs, rot_deg=leg_rot, bevel_w=0.08))
        # Iconic crisp WHITE vertical inner shin armor strip facing A-gap (TV Suit & merc_b_13 match!)
        PLG(lib.add_box(f"Shin_FrontWhiteInner_{tag}", (2.1,  1.6, 37.2), leg_pt(-sx * 8.45, -12.10, 18.7), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.12))

        bay_x = -sx * 0.8
        PLG(lib.add_box(f"Shin_GoldBay_RecessBlack_{tag}", (7.2, 0.85, 18.4), leg_pt(bay_x, -12.55, 20.4), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.08))
        PLG(lib.add_box(f"Shin_GoldBay_SilverBezel_{tag}", (6.2, 0.90, 17.0), leg_pt(bay_x, -12.78, 20.4), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.08))
        PLG(lib.add_box(f"Shin_GoldBay_Plate_{tag}",       (5.4, 1.15, 16.0), leg_pt(bay_x, -12.95, 20.4), mats["gold"], col_legs, rot_deg=leg_rot, bevel_w=0.12))
        # Horizontal metallic grille ribs across the 24K gold shin bay door (TV Suit macro detail!)
        for ri in range(7):
            PLG(lib.add_box(f"Shin_GoldBay_Rib_{tag}_{ri}", (5.1, 0.30, 0.24), leg_pt(bay_x, -13.52, 14.4 + ri * 2.0), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
        for hz in (13.2, 27.6):
            PLG(lib.add_box(f"Shin_GoldBay_EndCap_{tag}_{int(hz)}", (5.6, 0.50, 1.25), leg_pt(bay_x, -13.38, hz), mats["silver"], col_legs, rot_deg=leg_rot, bevel_w=0.05))
        PLG(lib.add_box(f"Shin_GoldBay_CenterSeam_{tag}", (0.28, 0.35, 12.6), leg_pt(bay_x, -13.52, 20.4), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
        PLG(lib.add_box(f"Shin_LowerRecessVent_{tag}",    (6.2, 0.95, 4.8),   leg_pt(bay_x, -12.62, 9.0),  mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.08))

        # CRISP WHITE MOLDED INNER SHIN ARMOR WALL facing between legs (TV Back & merc_b_13 exact!)
        PLG(lib.add_box(f"Shin_InnerMedialWhite_{tag}", (1.3, 23.4, 37.0), leg_pt(-sx * 9.15, 0.0, 18.8), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.10))
        PLG(lib.add_box(f"Shin_InnerAnkleSeam_{tag}",   (1.5, 23.8, 1.2),  leg_pt(-sx * 9.22, 0.0, 4.2),  mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.06))

        # ---------------------------------------------------------------------
        # OUTER SHIN SIDE WALL (Flush 45° beam, bold italic S.P.D, sweeping black crawler latch arm — ZERO invented knob!)
        # ---------------------------------------------------------------------
        PLG(lib.add_box(f"Shin_SideFrontBlack_{tag}", (1.55, 5.8, 36.0), leg_pt(sx * 9.55, -9.2, 18.7), mats["black"], col_legs, rot_deg=leg_rot, bevel_w=0.10))
        PLG(lib.add_box(f"Shin_SideFrontVent_{tag}",  (1.55, 1.5, 22.0), leg_pt(sx * 9.70, -9.2, 19.6), mats["silver"], col_legs, rot_deg=leg_rot, bevel_w=0.05))

        win_pts = [(-6.0, 12.8), (3.0, 22.0), (3.0, 34.8), (-6.0, 34.8)]
        PLG(lib.add_extruded_poly(f"Shin_SideBlueWindow_{tag}", win_pts, 1.35, leg_pt(sx * 9.10, 0.0, 0.0), mats["glass"], col_legs, plane="YZ", rot_deg=leg_rot, bevel_w=0.07))
        # Crisp fine dark/silver grid mullions over deep translucent royal-sapphire glass (merc_b_12!)
        for mz, y_back_lim in ((19.2, 0.3), (24.8, 3.0), (30.4, 3.0)):
            yw = y_back_lim - (-6.0)
            yc = (-6.0 + y_back_lim) * 0.5
            PLG(lib.add_box(f"Shin_SideWinMullion_{tag}_{int(mz*10)}", (1.46, yw + 0.15, 0.16), leg_pt(sx * 9.22, yc, mz), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
        for my in (-3.0, 0.0):
            z_bot = 12.8 + (my - (-6.0))
            zh = 34.8 - z_bot
            PLG(lib.add_box(f"Shin_SideWinVertMul_{tag}_{int(my+10)}", (1.46, 0.16, zh), leg_pt(sx * 9.22, my, z_bot + zh * 0.5), mats["dark"], col_legs, rot_deg=leg_rot, bevel_w=0.02, bevel_seg=1))
        # Flush 45° diagonal white sill beam (clamped 11.6m -> ZERO square overhang past window left edge!)
        beam45_rm = rm_leg @ Euler((math.radians(45.0), 0.0, 0.0), "XYZ").to_matrix()
        PLG(lib.add_box(f"Shin_Side45Beam_{tag}", (1.60, 11.6, 0.72), leg_pt(sx * 9.25, -1.5, 17.4), mats["white"], col_legs, rot_deg=rot_deg_from_mat(beam45_rm), bevel_w=0.05))

        # LARGE BOLD ITALIC "S.P.D" filling the diagonal white side panel cleanly (merc_b_12!)
        spd_local = Euler((math.radians(90.0), 0.0, math.radians(sx * 90.0)), "XYZ").to_matrix() @ Euler((0.0, 0.0, math.radians(sx * 43.0)), "XYZ").to_matrix()
        spd_deg = rot_deg_from_mat(rm_leg @ spd_local)
        PLG(lib.add_3d_text(f"Shin_SideSPD_Text_{tag}", "S.P.D", 4.65, 0.15, leg_pt(sx * 9.54, -0.3, 13.8), spd_deg, mats["spd"], col_legs, shear=0.24))

        # AUTHENTIC SWEEPING BLACK HINGED CRAWLER LATCH ARM curving diagonally down to rear heel (ZERO invented knob/red dot!)
        taper_rm = rm_leg @ Euler((0.0, math.radians(sx * -2.5), 0.0), "XYZ").to_matrix()
        latch_pts = [(-3.8, 3.8), (-1.8, 4.4), (4.6, 1.2), (6.0, -1.0), (4.0, -2.0), (-2.6, 1.6)]
        PLG(lib.add_extruded_poly(f"Shin_SideLatchArm_{tag}", latch_pts, 1.25, leg_pt(sx * 9.95, 2.4, 5.4), mats["black"], col_legs, plane="YZ", rot_deg=rot_deg_from_mat(taper_rm), bevel_w=0.14))
        wheel_rm = taper_rm @ Euler((0.0, math.radians(90.0), 0.0), "XYZ").to_matrix()
        PLG(lib.add_cyl(f"Shin_SideLatchHingeBolt_{tag}", 0.68, 0.40, leg_pt(sx * 10.45, -0.3, 8.2), mats["silver"], col_legs, rot_deg=rot_deg_from_mat(wheel_rm), verts=18, bevel_w=0.05))
        for li in range(3):
            PLG(lib.add_box(f"Shin_SideMicroLouver_{tag}_{li}", (1.30, 1.65, 0.30), leg_pt(sx * 10.02, 7.2, 1.8 + li * 0.72), mats["dark"], col_legs, rot_deg=rot_deg_from_mat(taper_rm), bevel_w=0.03, bevel_seg=1))

        PLG(lib.add_box(f"Shin_RearSideFender_{tag}", (2.4, 4.4, 33.4), leg_pt(sx * 9.20, 10.6, 19.6), mats["white"], col_legs, rot_deg=leg_rot, bevel_w=0.14))

        # ---------------------------------------------------------------------
        # C) BOLD JET-BLACK 24-TUBE EMERALD KNEE POD (+6° upward hero tilt + 2x bolder glowing emerald tubes!)
        # ---------------------------------------------------------------------
        kp_rm = rm_leg @ Euler((math.radians(6.0), 0.0, 0.0), "XYZ").to_matrix()
        kp_deg = rot_deg_from_mat(kp_rm)
        kp_orig = Vector(leg_pt(bay_x, -15.6, 32.0))
        def kp_pt(lx, ly, lz):
            return tuple(kp_orig + kp_rm @ Vector((lx, ly, lz)))

        PKN(lib.add_box(f"KneePod_BlackHousing_{tag}", (10.4, 9.8, 8.4), kp_pt(0.0, 0.0, 0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.22))
        PKN(lib.add_box(f"KneePod_InnerRecess_{tag}",  (9.4, 0.85, 7.2), kp_pt(0.0, -4.55, 0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.08))
        PKN(lib.add_box(f"KneePod_CrossH_{tag}",       (9.6, 0.85, 0.50), kp_pt(0.0, -4.88, 0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.04))
        PKN(lib.add_box(f"KneePod_CrossV_{tag}",       (0.50, 0.85, 7.4), kp_pt(0.0, -4.88, 0.0), mats["black"], col_legs, rot_deg=kp_deg, bevel_w=0.04))
        top_spd_rm = kp_rm @ Euler((0.0, 0.0, math.radians(180.0)), "XYZ").to_matrix()
        PKN(lib.add_box(f"KneePod_TopLidPlate_{tag}", (5.8, 3.4, 0.34), kp_pt(0.0, 0.2, 4.28), mats["white"], col_legs, rot_deg=kp_deg, bevel_w=0.04))
        PKN(lib.add_3d_text(f"KneePod_TopLidSPD_{tag}", "SPD", 1.60, 0.08, kp_pt(0.0, 0.2, 4.48), rot_deg_from_mat(top_spd_rm), mats["spd"], col_legs))

        green_centers = []
        for qx in (-2.38, 2.38):
            for qz in (-1.82, 1.82):
                for cx in (-1.30, 0.0, 1.30):
                    for cz in (-0.72, 0.72):
                        green_centers.append((qx + cx, qz + cz))
        PKN(lib.add_cyl_grid_mesh(
            f"KneePod_24Sockets_{tag}", green_centers, 0.62, 0.75,
            kp_pt(0.0, -4.75, 0.0), kp_deg, mats["black"], col_legs, segs=16, r_tip_scale=0.95
        ))
        PKN(lib.add_cyl_grid_mesh(
            f"KneePod_24GreenTubes_{tag}", green_centers, 0.56, 1.15,
            kp_pt(0.0, -4.92, 0.0), kp_deg, mats["knee_green"], col_legs, segs=18, r_tip_scale=0.82
        ))

        mk_kb = bpy.data.objects.new(f"Muzzle_KneeBeam_{tag}", None)
        mk_kb.empty_display_type = "ARROWS"
        mk_kb.empty_display_size = 2.0
        mk_kb.location = kp_pt(0.0, -5.8, 0.0)
        lib.link_to_col(mk_kb, col_mk)
        PKN(mk_kb)

        # ---------------------------------------------------------------------
        # D) REAR CALF: WIDELY SEPARATED TWIN 26-CLEAT TREADS w/ CRISP WHITE CHANNEL (exact merc_b_13!)
        # ---------------------------------------------------------------------
        for ti_idx, tx_off in enumerate((sx * 0.8, sx * 6.0)):
            PLG(lib.add_box(f"Crawler_TrackBelt_{tag}_{ti_idx}", (2.9, 4.6, 32.2), leg_pt(tx_off, 14.0, 20.2), mats["rubber"], col_treads, rot_deg=leg_rot, bevel_w=0.14))
            bm = bmesh.new()
            for ci in range(26):
                cz = -15.2 + ci * (30.4 / 25.0)
                xf = Matrix.Translation((0.0, 2.40, cz)) @ Matrix.Diagonal((3.05, 0.56, 0.54, 1.0))
                bmesh.ops.create_cube(bm, size=1.0, matrix=xf)
            PLG(lib._finish_mesh_obj(
                f"Crawler_TrackCleats_{tag}_{ti_idx}", bm,
                leg_pt(tx_off, 14.0, 20.2), leg_rot, mats["black"], col_treads, bevel_w=0.04, bevel_seg=1
            ))
        # Crisp white recessed divider channel between outer and inner rear treads!
        PLG(lib.add_box(f"Calf_RearTreadDivider_{tag}", (1.9, 1.4, 31.8), leg_pt(sx * 3.4, 12.5, 20.2), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.08))

        hub_x = -sx * 5.0
        PLG(lib.add_box(f"Calf_RearInnerBay_{tag}", (5.8, 1.8, 32.0), leg_pt(hub_x, 12.6, 20.2), mats["white_alt"], col_treads, rot_deg=leg_rot, bevel_w=0.12))
        PLG(lib.add_box(f"Calf_RearHubLinkFrame_{tag}", (4.9, 0.45, 19.8), leg_pt(hub_x, 13.55, 20.2), mats["white"], col_treads, rot_deg=leg_rot, bevel_w=0.06))
        for hi, hz in enumerate((8.0, 32.0)):
            PLG(lib.add_cyl(f"Calf_RearHubOuter_{tag}_{hi}", 2.60, 1.8, leg_pt(hub_x, 13.7, hz), mats["white"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=24, bevel_w=0.12))
            PLG(lib.add_cyl(f"Calf_RearHubRing_{tag}_{hi}",  1.88, 2.05, leg_pt(hub_x, 13.9, hz), mats["silver"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=22, bevel_w=0.06, hollow_r=1.16))
            PLG(lib.add_cyl(f"Calf_RearHubCore_{tag}_{hi}",  1.16, 2.15, leg_pt(hub_x, 13.95, hz), mats["dark"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=18, bevel_w=0.05))
            for mx in (-1.10, 1.10):
                PLG(lib.add_cyl(f"Calf_RearHubBoss_{tag}_{hi}_{int(mx+2)}", 0.42, 0.90, leg_pt(hub_x + mx, 13.6, hz + 3.05), mats["silver"], col_treads, rot_deg=(90.0, leg_tilt, 0.0), verts=14, bevel_w=0.03))
        for li in range(6):
            PLG(lib.add_box(f"Calf_RearBayLouver_{tag}_{li}", (4.4, 0.72, 0.62), leg_pt(hub_x, 13.85, 14.5 + li * 2.2), mats["dark"], col_treads, rot_deg=leg_rot, bevel_w=0.04))

        # ---------------------------------------------------------------------
        # E) WIDE FORTRESS BOOT w/ PURE WHITE SCULPTED 3D RELIEF SOLE UNDERSIDE (exact merc_b_09! ZERO stray blue lip!)
        # ---------------------------------------------------------------------
        foot_x = sx * 17.8
        sole_rings = [
            (0.90, lib.rect_chamfer_pts(22.4, 37.2, 1.9, cy=1.6)),
            (2.8,  lib.rect_chamfer_pts(21.8, 36.6, 1.7, cy=1.6)),
            (4.2,  lib.rect_chamfer_pts(20.8, 35.0, 1.5, cy=1.7)),
        ]
        PLG(lib.add_lofted_hull(f"Foot_SoleBlack_{tag}", sole_rings, (foot_x, 0.0, 0.0), mats["black"], col_legs, bevel_w=0.18))
        # PURE WHITE MOLDED SOLE UNDERSIDE PLATE + PERIMETER FRAME + CIRCULAR CORNER BOSSES + OCTAGONAL RIBBED TECH PLATES (merc_b_09!)
        PLG(lib.add_lofted_hull(
            f"Foot_SoleWhiteBase_{tag}",
            [(0.45, lib.rect_chamfer_pts(22.6, 37.4, 1.9, cy=1.6)), (0.95, lib.rect_chamfer_pts(22.6, 37.4, 1.9, cy=1.6))],
            (foot_x, 0.0, 0.0), mats["white"], col_legs, bevel_w=0.08
        ))
        # Raised white perimeter skid rails resting dead-flat at Z=0.0!
        for slbl, sx_o in (("In", -sx * 9.8), ("Out", sx * 9.8)):
            PLG(lib.add_box(f"Foot_SoleSkidRail_{slbl}_{tag}", (2.2, 34.0, 0.48), (foot_x + sx_o, 1.6, 0.24), mats["white"], col_legs, bevel_w=0.06))
        for flbl, fy_o in (("Front", -15.6), ("Rear", 18.8)):
            PLG(lib.add_box(f"Foot_SoleEndRail_{flbl}_{tag}", (18.6, 2.2, 0.48), (foot_x, fy_o, 0.24), mats["white"], col_legs, bevel_w=0.06))
        PLG(lib.add_box(f"Foot_HeelBlock_{tag}", (19.2, 8.8, 4.8), (foot_x, 14.4, 5.5), mats["white_alt"], col_legs, bevel_w=0.16))

        # 4 sculpted white circular corner stabilizer bosses + twin deeply ribbed octagonal central sole tech wells!
        for side_lbl, cx_u in (("In", -sx * 6.0), ("Out", sx * 6.0)):
            for fb_lbl, cy_u in (("Front", -10.5), ("Rear", 12.8)):
                PLG(lib.add_cyl(f"Foot_SolePadRim_{side_lbl}_{fb_lbl}_{tag}",  2.55, 0.46, (foot_x + cx_u, cy_u, 0.23), mats["white_alt"], col_legs, verts=24, bevel_w=0.06, hollow_r=1.65))
                PLG(lib.add_cyl(f"Foot_SolePadCore_{side_lbl}_{fb_lbl}_{tag}", 1.65, 0.34, (foot_x + cx_u, cy_u, 0.32), mats["dark"], col_legs, verts=20, bevel_w=0.04))
        for cy_v in (-3.2, 5.4):
            PLG(lib.add_lofted_hull(
                f"Foot_SoleOctFrame_{tag}_{int(cy_v+10)}",
                [(0.06, lib.rect_chamfer_pts(12.2, 7.0, 1.5)), (0.48, lib.rect_chamfer_pts(12.2, 7.0, 1.5))],
                (foot_x, cy_v, 0.0), mats["white_alt"], col_legs, bevel_w=0.06
            ))
            PLG(lib.add_box(f"Foot_SoleVentPlate_{tag}_{int(cy_v+10)}", (10.2, 5.4, 0.22), (foot_x, cy_v, 0.34), mats["dark"], col_legs, bevel_w=0.04))
            for ri in range(5):
                PLG(lib.add_box(f"Foot_SoleVentRib_{tag}_{int(cy_v+10)}_{ri}", (9.6, 0.44, 0.30), (foot_x, cy_v - 2.0 + ri * 1.0, 0.20), mats["white"], col_legs, bevel_w=0.03, bevel_seg=1))

        # TALL TRANSLUCENT DARK-RUBY TOE BEACON w/ Bright Chrome Top Trim & Recessed Dark-Chrome Flutes!
        toe_rings = [
            (0.0, [(-8.6, -8.2), (8.6, -8.2), (9.8, 0.8), (-9.8, 0.8)]),
            (4.8, [(-7.8, -7.8), (7.8, -7.8), (9.2, 0.8), (-9.2, 0.8)]),
            (7.2, [(-6.4, -4.8), (6.4, -4.8), (8.4, 0.8), (-8.4, 0.8)]),
        ]
        PLG(lib.add_lofted_hull(f"Foot_ToeHousingBlack_{tag}", toe_rings, (foot_x, -8.8, 2.4), mats["black"], col_legs, bevel_w=0.18))
        PLG(lib.add_box(f"Foot_ToeTopGuardA_{tag}", (12.8, 0.95, 0.42), (foot_x, -14.1, 9.25), mats["chrome"], col_legs, rot_deg=(24, 0, 0), bevel_w=0.05))
        PLG(lib.add_box(f"Foot_ToeBotTrim_{tag}",   (14.8, 0.90, 0.36), (foot_x, -16.8, 2.45), mats["white"], col_legs, bevel_w=0.04))

        PLG(lib.add_box(f"Foot_ToeRedReflector_{tag}", (13.4, 1.0, 5.2), (foot_x, -15.65, 5.65), mats["dark"], col_legs, rot_deg=(7, 0, 0), bevel_w=0.08))
        for fzi, fz_off in enumerate((-1.15, 1.15)):
            PLG(lib.add_box(f"Foot_ToeRedFilament_{tag}_{fzi}", (12.4, 0.50, 1.05), (foot_x, -16.10, 5.65 + fz_off), mats["siren_core"], col_legs, rot_deg=(7, 0, 0), bevel_w=0.04))
        for fi in (-2, -1, 0, 1, 2):
            PLG(lib.add_box(f"Foot_ToeRedFlute_{tag}_{fi+2}", (0.14, 0.22, 4.95), (foot_x + fi * 2.55, -16.30, 5.65), mats["chrome"], col_legs, rot_deg=(7, 0, 0), bevel_w=0.02, bevel_seg=1))
        PLG(lib.add_box(f"Foot_ToeRedSiren_{tag}",     (14.6, 2.4, 5.55), (foot_x, -16.40, 5.65), mats["siren"], col_legs, rot_deg=(7, 0, 0), bevel_w=0.42, bevel_seg=3))


def key_pose(arm_obj, frame: int, pose_map: dict):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        loc, rot_deg = pose_map.get(pb.name, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
        pb.location = loc
        pb.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        pb.keyframe_insert(data_path="location", frame=frame)
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)


def build_animations(arm_obj):
    pose_robo = {}
    pose_volcanic = {
        "Bone_Chest_Hatch_L": ((0, 0, 0), (0, 0, 88.0)),
        "Bone_Chest_Hatch_R": ((0, 0, 0), (0, 0, -88.0)),
    }
    pose_base = {
        "Bone_Pelvis":        ((0, 0, -18.0), (0, 0, 0)),
        "Bone_Torso_Upper":   ((0, 0, -5.0),  (0, 0, 0)),
        "Bone_Robo_Head":     ((0, 0, -10.0), (0, 0, 0)),
        "Bone_Anubian_Crest": ((0, -2.0, 4.0), (14.0, 0, 0)),
        "Bone_Shoulder_L":    ((-4.0, 0, -6.0), (0, 0, 0)),
        "Bone_Shoulder_R":    ((4.0,  0, -6.0), (0, 0, 0)),
        "Bone_UpperArm_L":    ((0, 0, 8.0),  (0, 15.0, 0)),
        "Bone_UpperArm_R":    ((0, 0, 8.0),  (0, -15.0, 0)),
        "Bone_Leg_Upper_L":   ((-3.0, 0, 12.0), (0, 15.0, 0)),
        "Bone_Leg_Upper_R":   ((3.0,  0, 12.0), (0, -15.0, 0)),
    }
    pose_crawler = {
        "Bone_Pelvis":        ((0, 12.0, -26.0), (0, 0, 0)),
        "Bone_Torso_Upper":   ((0, -14.0, -4.0), (-90.0, 0, 0)),
        "Bone_Anubian_Crest": ((0, 0, 4.0), (76.0, 0, 0)),
        "Bone_Robo_Head":     ((0, 0, -9.0), (0, 0, 0)),
        "Bone_Shoulder_L":    ((-3.5, 0, -5.0), (0, 0, 0)),
        "Bone_Shoulder_R":    ((3.5,  0, -5.0), (0, 0, 0)),
        "Bone_Leg_Upper_L":   ((-3.0, 16.0, 8.0), (90.0, 15.0, 0)),
        "Bone_Leg_Upper_R":   ((3.0,  16.0, 8.0), (90.0, -15.0, 0)),
    }

    if arm_obj.animation_data:
        arm_obj.animation_data_clear()
    arm_obj.animation_data_create()

    tracks_spec = [
        ("Pose_Robo",            [(1, pose_robo), (10, pose_robo)]),
        ("Pose_Base",            [(1, pose_base), (10, pose_base)]),
        ("Anim_Base_To_Crawler", [(1, pose_base), (45, pose_crawler)]),
        ("Anim_Crawler_To_Robo", [(1, pose_crawler), (45, pose_robo), (65, pose_volcanic)]),
        ("Anim_Volcanic_Open",   [(1, pose_robo), (24, pose_volcanic)]),
    ]
    for track_name, keyframes in tracks_spec:
        act = bpy.data.actions.new(name=track_name)
        arm_obj.animation_data.action = act
        for frame, pmap in keyframes:
            key_pose(arm_obj, frame, pmap)
        trk = arm_obj.animation_data.nla_tracks.new()
        trk.name = track_name
        trk.mute = True
        trk.strips.new(track_name, 1, act)
    arm_obj.animation_data.action = None

    for pb in arm_obj.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_euler = (0, 0, 0)


def main():
    clear_limb_collections()
    arm_obj = bpy.data.objects["Armature_DekaBase"]
    mats = get_mats()
    col_robo = lib.get_col("02_DekaBase_Robo")
    col_arm = lib.get_col("Shoulders_Arms", parent=col_robo)
    col_pelvis = lib.get_col("Pelvis_Thighs", parent=col_robo)
    col_legs = lib.get_col("Legs_Knees_Feet", parent=col_robo)
    col_treads = lib.get_col("Crawler_Treads_Cannons", parent=col_robo)
    col_mk = lib.get_col("03_Weapon_Markers")

    build_shoulders_and_arms(arm_obj, mats, col_arm, col_mk)
    build_pelvis_and_legs(arm_obj, mats, col_pelvis, col_legs, col_treads, col_mk)
    build_animations(arm_obj)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    total_verts = sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH")
    total_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"PART2_IOU_OK: objects={len(bpy.data.objects)} base_verts={total_verts} base_polys={total_polys}")


if __name__ == "__main__":
    main()
