#!/usr/bin/env python3
"""Build Articulated DekaBase Crawler (Form 2 · Mobile Fortress, 44.0 m H x 81.7 m L x 51.56 m W 1:1) — PART 2:
Opens blender/dekabase_crawler.blend (from Part 1) and builds:
  * 05_CRWL_MidWaist_Coupling  : Articulated dark mechanical waist coupling bridge, hinge drums & hydraulics
  * 06_CRWL_RearHulls_Treads   : Twin massive rear crawler hulls hollowed into C-shaped ribbed Bays #02 (R, PatGyror)
                                 and #03 (L, PatRailer) with Bay #02 crimson VTOL alarm strips (`crwl_031`), Bay #03
                                 white bay flood strips (`crwl_030`), articulated outer flank doors carrying windows,
                                 diagonal S.P.D., shroud & 8-spoke ruby turbines (`CRWL_Pivot_RearDoor_L/R`), and
                                 fold-down side launch ramps/VTOL deck (`CRWL_Pivot_RearRamp_L/R`)!
  * 07_CRWL_PopUp_GreenTurrets : Twin iconic articulated 4x4 emerald-green optical beam cannon turrets mounted on
                                 hinge pivots (`CRWL_Pivot_GreenTurret_L/R`)!
  * Global Y-Centering (translating ONLY root objects so every parented pivot stays 100% rigid!) & QA Cameras!

Run headlessly:
    blender --background --python tools/build_dekabase_crawler_part2_rear_turrets.py
"""
import importlib
import math
import os
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_mecha_lib as lib
import build_dekabase_hq_part1_hull as part1
import build_dekabase_crawler_part1_front as crwl1

importlib.reload(lib)
importlib.reload(part1)
importlib.reload(crwl1)

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND_PATH = os.path.join(ROOT, "blender", "dekabase_crawler.blend")


def get_mats():
    return {
        "white": bpy.data.materials["Mat_Anubicium_White"],
        "white_alt": bpy.data.materials["Mat_Anubicium_WhitePanel"],
        "black": bpy.data.materials["Mat_Anubicium_Black"],
        "dark": bpy.data.materials["Mat_Anubicium_Dark"],
        "blue": bpy.data.materials["Mat_Anubicium_Blue"],
        "navy": bpy.data.materials["Mat_Anubicium_Navy"],
        "silver": bpy.data.materials["Mat_Anubicium_Silver"],
        "silver_arch": bpy.data.materials["Mat_HQ_SilverArch"],
        "chrome": bpy.data.materials["Mat_Chrome_Hydraulic"],
        "glass": bpy.data.materials["Mat_Glass_Blue"],
        "cyan_glass": bpy.data.materials["Mat_Glass_Cyan"],
        "siren": bpy.data.materials["Mat_Siren_Red"],
        "siren_core": bpy.data.materials["Mat_Siren_Core"],
        "ruby_bowl": bpy.data.materials["Mat_HQ_RubyBowl"],
        "rubber": bpy.data.materials["Mat_Rubber_Tread"],
        "dog_eyes": bpy.data.materials["Mat_Dog_Eyes_Gold"],
        "gold_win": bpy.data.materials["Mat_HQ_GoldWindow"],
        "roof_red": bpy.data.materials["Mat_HQ_RoofRedPanel"],
        "brow_cream": bpy.data.materials["Mat_HQ_BrowCreamLight"],
        "green_beam": bpy.data.materials["Mat_Crawler_GreenBeam"],
        "green_back": bpy.data.materials["Mat_Crawler_GreenReflector"],
        "curtain_glass": bpy.data.materials["Mat_HQ_CurtainGlass"],
        "spd_stencil": bpy.data.materials["Mat_HQ_SPD_FlankStencil"],
        "rear_sole": bpy.data.materials["Mat_HQ_RearSolePanel"],
        "plaza_concrete": bpy.data.materials["Mat_Plaza_Concrete"],
        "bay_flood_white": bpy.data.materials["Mat_Crawler_BayFloodWhite"],
        "bay_alarm_red": bpy.data.materials["Mat_Crawler_BayAlarmRed"],
        "bay_caution_yellow": bpy.data.materials["Mat_Crawler_CautionYellow"],
    }


def clear_part2_collections():
    names = (
        "05_CRWL_MidWaist_Coupling",
        "06_CRWL_RearHulls_Treads",
        "07_CRWL_PopUp_GreenTurrets",
        "07B_CRWL_RearPivots",
        "08_Ground_Plaza_Context",
        "09_Light_DayPatrol",
        "09_Light_NightAlert",
        "10_Cameras_QA",
    )
    for cname in names:
        c = bpy.data.collections.get(cname)
        if c:
            for obj in list(c.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
            bpy.data.collections.remove(c)


def build_mid_waist_coupling(mats, col):
    lib.add_box("CRWL_Waist_CoreFrame",  (24.6, 7.6, 13.4), (0.0, +20.2, 8.8),  mats["dark"],  col, bevel_w=0.16, bevel_seg=2)
    lib.add_box("CRWL_Waist_UpperDeck",  (20.4, 5.4, 2.2),  (0.0, +20.4, 16.0), mats["black"], col, bevel_w=0.12, bevel_seg=1)
    lib.add_box("CRWL_Waist_LowerSkid",  (22.0, 6.2, 1.8),  (0.0, +20.4, 2.4),  mats["black"], col, bevel_w=0.12, bevel_seg=1)
    lib.add_cyl("CRWL_Waist_CenterAxle", 1.85, 28.0, (0.0, +20.6, 8.6), mats["dark"], col, rot_deg=(0.0, 90.0, 0.0), verts=24, bevel_w=0.10)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_cyl(f"CRWL_Waist_SideDrum_{tag}",  2.30, 2.2, (sx * 14.2, +20.6, 8.6), mats["silver_arch"], col, rot_deg=(0.0, 90.0, 0.0), verts=22, bevel_w=0.08)
        for pi, pz in enumerate((5.4, 12.2)):
            lib.add_cyl(f"CRWL_Waist_HydrCyl_{tag}_{pi}", 0.52, 6.6, (sx * 11.4, +20.4, pz), mats["chrome"], col, rot_deg=(90.0, 0.0, 0.0), verts=16, bevel_w=0.04)
            lib.add_cyl(f"CRWL_Waist_HydrCollar_{tag}_{pi}", 0.78, 2.4, (sx * 11.4, +18.8, pz), mats["dark"], col, rot_deg=(90.0, 0.0, 0.0), verts=16, bevel_w=0.04)


def build_rear_hulls_and_treads(mats, col, col_rear_piv):
    """Twin monumental rear crawler leg hulls hollowed into Bay #02 (R, PatGyror) & Bay #03 (L, PatRailer)
    with full articulated swinging outer flank doors (`CRWL_Pivot_RearDoor_L/R`) & fold-down side ramps
    (`CRWL_Pivot_RearRamp_L/R`)! Sealed 100% flush at rot=0 -> identical Pass 7 closed silhouette!
    """
    lib.add_box("CRWL_Rear_InnerSpine", (7.4, 28.0, 14.0), (0.0, +38.5, 10.6), mats["black"], col, bevel_w=0.14, bevel_seg=1)

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # 1. MASSIVE REAR CATERPILLAR TANK TREADS GROUNDED AT EXACT Z = 0.000m (static!)
        tread_yz = [
            (+27.8, 0.00), (+51.8, 0.00), (+54.2, 1.85), (+53.6, 4.45),
            (+26.0, 4.45), (+25.2, 2.00),
        ]
        lib.add_extruded_poly(f"CRWL_Rear_TreadBelt_{tag}", tread_yz, 13.6, (sx * 12.6, 0.0, 0.0), mats["rubber"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TreadCore_{tag}", (14.2, 26.2, 2.8), (sx * 12.6, +39.8, 2.25), mats["black"], col, bevel_w=0.10, bevel_seg=1)
        for wi in range(6):
            wy = 28.6 + wi * 4.48
            lib.add_cyl(f"CRWL_Rear_RoadWheel_{tag}_{wi}", 1.55, 14.6, (sx * 12.6, wy, 1.95), mats["dark"], col, rot_deg=(0.0, 90.0, 0.0), verts=20, bevel_w=0.06)
            lib.add_cyl(f"CRWL_Rear_WheelHub_{tag}_{wi}",  0.72, 14.85,(sx * 12.6, wy, 1.95), mats["silver_arch"], col, rot_deg=(0.0, 90.0, 0.0), verts=16, bevel_w=0.04)
        for ci in range(12):
            cy = 28.6 + ci * 2.08
            lib.add_box(f"CRWL_Rear_TreadCleat_{tag}_{ci}", (13.9, 0.56, 0.34), (sx * 12.6, cy, 0.17), mats["dark"], col, bevel_w=0.03, bevel_seg=1)

        skirt_yz = [(+27.2, 1.65), (+52.6, 1.65), (+53.8, 4.95), (+52.4, 6.65), (+28.6, 6.65), (+27.2, 4.80)]
        lib.add_extruded_poly(f"CRWL_Rear_TreadSkirt_{tag}", skirt_yz, 2.05, (sx * 20.1, 0.0, 0.0), mats["white"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
        for si, sy in enumerate((34.2, 40.4, 46.6)):
            lib.add_box(f"CRWL_Rear_SkirtSeam_{tag}_{si}", (0.18, 0.20, 4.6), (sx * 21.12, sy, 4.15), mats["dark"], col, bevel_w=0.02, bevel_seg=1)

        shoe_yz = [(+21.8, 1.60), (+27.4, 1.60), (+27.4, 7.60), (+24.4, 7.60), (+21.8, 4.60)]
        lib.add_extruded_poly(f"CRWL_Rear_ChromeBumper_{tag}", shoe_yz, 15.8, (sx * 12.6, 0.0, 0.0), mats["chrome"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_BumperCap_{tag}", (16.2, 3.2, 2.2), (sx * 12.6, +26.4, 7.20), mats["black"], col, rot_deg=(18.0, 0.0, 0.0), bevel_w=0.12, bevel_seg=1)

        # 2. C-SHAPED HOLLOW RIBBED REAR HANGAR BAY (#02 R PatGyror / #03 L PatRailer)!
        #    Outer envelope IDENTICAL to Pass 7 (X=sx*[3.2..20.6], Y=[21.6..57.2], Z=[4.2..23.4])
        #    Interior clear volume: 14.2m W x 30.8m L x 16.8m H (fits PatGyror & PatRailer w/ >5m margin!)
        lib.add_box(f"CRWL_Rear_BayFloor_{tag}",     (17.4, 34.8, 0.90), (sx * 11.9, +39.4,  4.65), mats["white"], col, bevel_w=0.16, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_BayFloorDeck_{tag}", (14.4, 30.8, 0.14), (sx * 12.4, +39.4,  5.14), mats["dark"],  col, bevel_w=0.02, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_BayRoof_{tag}",      (17.4, 34.6, 1.40), (sx * 11.9, +39.4, 22.70), mats["white"], col, bevel_w=0.18, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_BayInnerWall_{tag}", ( 2.2, 35.2, 19.2), (sx *  4.3, +39.4, 13.80), mats["white"], col, bevel_w=0.16, bevel_seg=2)
        # OPEN FRONT PORTAL ARCH for Rear Bays #02 & #03 (`crwl_030.jpg`, `crwl_031.jpg`, `crwl_033.jpg` 1:1 — allows #03 NOSE-FIRST exit & #02 crimson reveal!)
        lib.add_box(f"CRWL_Rear_BayFrontHeader_{tag}", (17.4, 2.2, 3.8), (sx * 11.9, +22.7, 20.60), mats["white"], col, bevel_w=0.14, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_BayFrontPostIn_{tag}", ( 2.4, 2.2, 14.0), (sx *  5.0, +22.7, 12.20), mats["white"], col, bevel_w=0.12, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_BayFrontPostOut_{tag}",( 1.8, 2.2, 14.0), (sx * 19.6, +22.7, 12.20), mats["white"], col, bevel_w=0.12, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_BayTailWall_{tag}",  (17.4,  2.2, 19.2), (sx * 11.9, +56.1, 13.80), mats["white"], col, bevel_w=0.18, bevel_seg=2)
        # Inner dark armored liner + 6 structural ribs + floor guide tracks + canonical bay lights!
        lib.add_box(f"CRWL_Rear_BayInnerLiner_{tag}", (0.28, 30.6, 16.6), (sx * 5.55, +39.4, 13.50), mats["dark"], col, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_BayTrackA_{tag}",     (0.36, 26.0, 0.12), (sx * 9.8,  +39.4,  5.24), mats["bay_caution_yellow"], col, bevel_w=0.02, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_BayTrackB_{tag}",     (0.36, 26.0, 0.12), (sx * 15.2, +39.4,  5.24), mats["bay_caution_yellow"], col, bevel_w=0.02, bevel_seg=1)
        bay_light_mat = mats["bay_alarm_red"] if tag == "R" else mats["bay_flood_white"]
        for ri in range(6):
            ry = 26.8 + ri * 5.0
            lib.add_box(f"CRWL_Rear_BayRibV_{tag}_{ri}", (0.55, 0.65, 16.4), (sx * 5.85, ry, 13.50), mats["silver_arch"], col, bevel_w=0.04, bevel_seg=1)
            lib.add_box(f"CRWL_Rear_BayRibT_{tag}_{ri}", (13.6, 0.65, 0.55), (sx * 12.4, ry, 21.75), mats["silver_arch"], col, bevel_w=0.04, bevel_seg=1)
            lib.add_box(f"CRWL_Rear_BayLamp_{tag}_{ri}", (9.6,  0.90, 0.22), (sx * 12.6, ry + 2.2, 21.82), bay_light_mat, col, bevel_w=0.02, bevel_seg=1)
        if tag == "R":
            # Blazing crimson rear bulkhead wall + RECESSED OCTAGONAL VTOL DOWNWASH EXHAUST BLAST GRATE inside Bay #02 (`crwl_031` 1:1!)
            lib.add_box("CRWL_Rear_Bay02_CrimsonWall", (11.2, 0.24, 9.6), (sx * 12.2, +54.7, 13.8), mats["bay_alarm_red"], col, bevel_w=0.04, bevel_seg=1)
            lib.add_cyl("CRWL_Rear_Bay02_VTOLGrateRing", 4.65, 0.16, (sx * 12.4, +39.4, 5.24), mats["silver_arch"], col, verts=8, bevel_w=0.03)
            lib.add_cyl("CRWL_Rear_Bay02_VTOLGrateCore", 4.10, 0.18, (sx * 12.4, +39.4, 5.25), mats["black"],       col, verts=8)
            for gi in range(5):
                gy_g = 36.2 + gi * 1.60
                lib.add_box(f"CRWL_Rear_Bay02_VTOLBar_{gi}", (7.6, 0.24, 0.16), (sx * 12.4, gy_g, 5.30), mats["dark"], col, bevel_w=0.02, bevel_seg=1)
        else:
            # Heavy Semi-Truck Front Hydraulic Wheel Chocks & Rear Exhaust Blast Deflector inside Bay #03 (`crwl_030`!)
            for c_off in (-2.4, +2.4):
                lib.add_box(f"CRWL_Rear_Bay03_Chock_{int(c_off*10)}", (0.76, 0.65, 0.36), (sx * 12.4 + c_off, +29.5, 5.36), mats["silver_arch"], col, bevel_w=0.03, bevel_seg=1)
            lib.add_box("CRWL_Rear_Bay03_BlastDef", (6.8, 0.36, 2.4), (sx * 12.4, +52.5, 6.25), mats["silver_arch"], col, rot_deg=(+38.0, 0.0, 0.0), bevel_w=0.04, bevel_seg=1)

        # Front vertical upper header trim on rear hull (above open portal!)
        lib.add_box(f"CRWL_Rear_FrontVent_{tag}", (10.4, 0.65, 2.8), (sx * 11.8, +21.55, 20.6), mats["black"], col, bevel_w=0.08, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_FrontLug_{tag}",  (1.40, 1.45, 5.2), (sx * 19.6, +21.55, 17.6), mats["white_alt"], col, bevel_w=0.10, bevel_seg=1)

        # 3. ARTICULATED SWINGING REAR BAY OUTER FLANK DOOR (`CRWL_Pivot_RearDoor_L/R`)
        #    Vertical hinge at rear outer corner `(sx * 20.55, +55.2, 5.0)` -> swings OUT +-92 deg!
        piv_door = crwl1.make_pivot(f"CRWL_Pivot_RearDoor_{tag}", (sx * 20.55, +55.2, 5.0), col_rear_piv)
        door_parts = []
        # Outer white structural door slab + DETAILED PALE-SILVER RIBBED & TRUSS-BRACED INNER DOOR ARMOR (`wc_009`, `crwl_033`!)
        door_parts.append(lib.add_box(f"CRWL_RearDoor_MainSlab_{tag}",  (1.22, 31.4, 17.0), (sx * 19.99, +39.5, 13.60), mats["white"], col_rear_piv, bevel_w=0.16, bevel_seg=2))
        door_parts.append(lib.add_box(f"CRWL_RearDoor_InnerBack_{tag}", (0.28, 30.2, 16.0), (sx * 19.32, +39.5, 13.60), mats["dark"],  col_rear_piv, bevel_w=0.04, bevel_seg=1))
        for rdi, rdy in enumerate((+26.2, +31.5, +36.8, +42.1, +47.4, +52.7)):
            door_parts.append(lib.add_box(f"CRWL_RearDoor_InRibV_{tag}_{rdi}", (0.34, 0.62, 15.6), (sx * 19.12, rdy, 13.60), mats["silver_arch"], col_rear_piv, bevel_w=0.04, bevel_seg=1))
        for rdz in (6.4, 13.6, 20.8):
            door_parts.append(lib.add_box(f"CRWL_RearDoor_InRibH_{tag}_{int(rdz)}", (0.34, 29.8, 0.65), (sx * 19.12, +39.5, rdz), mats["silver_arch"], col_rear_piv, bevel_w=0.04, bevel_seg=1))
        door_parts.append(lib.add_box(f"CRWL_RearDoor_InCaution_{tag}", (0.36, 29.4, 0.48), (sx * 19.10, +39.5, 5.85), mats["bay_caution_yellow"], col_rear_piv, bevel_w=0.02, bevel_seg=1))
        for db_y in (+31.5, +47.4):
            door_parts.append(lib.add_box(f"CRWL_RearDoor_InPanel_{tag}_{int(db_y)}", (0.24, 9.2, 5.4), (sx * 19.18, db_y, 17.2), mats["white_alt"], col_rear_piv, bevel_w=0.06, bevel_seg=1))
            door_parts.append(lib.add_box(f"CRWL_RearDoor_InDiag_{tag}_{int(db_y)}",  (0.32, 11.4, 0.45), (sx * 19.08, db_y, 10.0), mats["silver_arch"], col_rear_piv, rot_deg=(+34.0, 0.0, 0.0), bevel_w=0.03, bevel_seg=1))
        # Upper Front Mechanical Locking Latch Lug + 3 STACKED VERTICAL BARREL HINGE KNUCKLES & HYDRAULIC SWING ARM (`wc_027`, `crwl_030/031`!)
        door_parts.append(lib.add_box(f"CRWL_RearDoor_LockLug_{tag}", (0.78, 1.25, 0.95), (sx * 19.12, +24.4, 19.8), mats["chrome"], col_rear_piv, bevel_w=0.04, bevel_seg=1))
        for hzi, hz_r in enumerate((7.2, 13.6, 20.0)):
            door_parts.append(lib.add_cyl(f"CRWL_RearDoor_HingeDrum_{tag}_{hzi}", 0.62, 1.85, (sx * 20.38, +55.1, hz_r), mats["dark"],   col_rear_piv, verts=18, bevel_w=0.05))
            door_parts.append(lib.add_cyl(f"CRWL_RearDoor_HingePin_{tag}_{hzi}",  0.34, 2.25, (sx * 20.38, +55.1, hz_r), mats["chrome"], col_rear_piv, verts=14, bevel_w=0.03))
            lib.add_box(f"CRWL_RearDoor_StaticClevis_{tag}_{hzi}", (1.25, 1.35, 1.30), (sx * 19.65, +56.0, hz_r), mats["silver_arch"], col, bevel_w=0.05, bevel_seg=1)
        door_parts.append(lib.add_cyl(f"CRWL_RearDoor_SwingHydr_{tag}", 0.28, 4.2, (sx * 18.85, +52.5, 13.6), mats["chrome"], col_rear_piv, rot_deg=(90.0, 0.0, 0.0), verts=14))

        # A) Upper-Front Trapezoidal Vertical-Mullion Sapphire Window (mounted on door!)
        wx = sx * 20.66
        win_pts = [(wx, +23.4, 12.6), (wx, +36.4, 12.6), (wx, +42.4, 20.4), (wx, +23.4, 20.4)]
        if sx < 0:
            win_pts = list(reversed(win_pts))
        door_parts.append(part1.add_quad_prism_uv(f"CRWL_Rear_FlankGlass_{tag}", win_pts, (-sx * 0.24, 0.0, 0.0), mats["glass"], col_rear_piv))
        door_parts.append(part1.add_beam_between(f"CRWL_Rear_WinTop_{tag}",  (sx * 20.72, +23.2, 20.50), (sx * 20.72, +42.6, 20.50), 0.30, 0.34, mats["black"], col_rear_piv))
        door_parts.append(part1.add_beam_between(f"CRWL_Rear_WinBot_{tag}",  (sx * 20.72, +23.2, 12.52), (sx * 20.72, +36.6, 12.52), 0.30, 0.34, mats["black"], col_rear_piv))
        door_parts.append(part1.add_beam_between(f"CRWL_Rear_WinFwd_{tag}",  (sx * 20.72, +23.3, 12.50), (sx * 20.72, +23.3, 20.52), 0.30, 0.34, mats["black"], col_rear_piv))
        door_parts.append(part1.add_beam_between(f"CRWL_Rear_WinDiag_{tag}", (sx * 20.72, +36.5, 12.52), (sx * 20.72, +42.5, 20.50), 0.32, 0.34, mats["black"], col_rear_piv))
        for mi in range(7):
            my = 25.0 + mi * 2.45
            mz_bot = 12.6 if my <= 36.4 else (12.6 + ((my - 36.4) / 6.0) * 7.8)
            if mz_bot < 20.0:
                door_parts.append(part1.add_beam_between(f"CRWL_Rear_WinMul_{tag}_{mi}", (sx * 20.74, my, mz_bot), (sx * 20.74, my, 20.4), 0.14, 0.14, mats["silver_arch"], col_rear_piv))
        for hi, hz in enumerate((15.2, 17.8)):
            hy_end = 36.4 + ((hz - 12.6) / 7.8) * 6.0
            door_parts.append(part1.add_beam_between(f"CRWL_Rear_WinHor_{tag}_{hi}", (sx * 20.72, +23.4, hz), (sx * 20.72, hy_end, hz), 0.10, 0.12, mats["navy"], col_rear_piv))

        # B) Crisp Diagonal 'S.P.D' Charcoal Stencil (mounted on door!)
        s_p0 = Vector((sx * 20.80, +35.0, 8.8))
        s_p1 = Vector((sx * 20.80, +45.6, 20.4))
        s_dir = (s_p1 - s_p0).normalized()
        s_up = Vector((0.0, -s_dir.z, s_dir.y)).normalized() * 1.95
        spd_quad = ([s_p0 - s_up, s_p1 - s_up, s_p1 + s_up, s_p0 + s_up] if sx > 0 else [s_p1 - s_up, s_p0 - s_up, s_p0 + s_up, s_p1 + s_up])
        spd_obj = part1.add_quad_prism_uv(f"CRWL_Rear_SPDStencil_{tag}", spd_quad, (-sx * 0.04, 0.0, 0.0), mats["spd_stencil"], col_rear_piv)
        spd_obj.visible_shadow = False
        door_parts.append(spd_obj)

        # C) L-Diagonal Gloss-Black Turbine Shroud + 4 Chrome Pipes (mounted on door!)
        shroud_yz = [(+27.8, 6.4), (+55.2, 6.4), (+55.2, 19.6), (+48.8, 19.6), (+38.8, 8.8), (+28.6, 8.8)]
        door_parts.append(lib.add_extruded_poly(f"CRWL_Rear_DarkShroud_{tag}", shroud_yz, 0.90, (sx * 20.60, 0.0, 0.0), mats["black"], col_rear_piv, plane="YZ", bevel_w=0.12, bevel_seg=2))
        for pi in range(4):
            y0 = 40.4 + pi * 1.25
            z0 = 6.8 + pi * 0.32
            door_parts.append(part1.add_beam_between(f"CRWL_Rear_DiagPipe_{tag}_{pi}", (sx * 21.16, y0, z0), (sx * 21.16, y0 + 5.6, z0 + 5.4), 0.44, 0.44, mats["silver_arch"], col_rear_piv))

        # D) HUGE 8-Spoke Brushed-Silver Blood-Ruby Optical Turbine (mounted on door!)
        tx, ty, tz = sx * 21.15, +50.4, 12.6
        door_parts.append(lib.add_cyl(f"CRWL_Rear_TurbBack_{tag}", 5.55, 1.35, (sx * 20.65, ty, tz), mats["black"], col_rear_piv, rot_deg=(0.0, 90.0, 0.0), verts=36, bevel_w=0.12))
        door_parts.append(lib.add_cyl(f"CRWL_Rear_TurbRing_{tag}", 5.30, 1.30, (tx, ty, tz), mats["silver_arch"], col_rear_piv, rot_deg=(0.0, 90.0, 0.0), verts=36, bevel_w=0.12, hollow_r=3.68))
        for ri in range(8):
            ang = math.radians(ri * 45.0 + 22.5)
            sy_off = math.cos(ang) * 4.46
            sz_off = math.sin(ang) * 4.46
            door_parts.append(lib.add_box(f"CRWL_Rear_TurbSpoke_{tag}_{ri}", (0.85, 1.85, 0.78), (sx * 21.38, ty + sy_off, tz + sz_off), mats["black"], col_rear_piv, rot_deg=(math.degrees(ang), 0.0, 0.0), bevel_w=0.05, bevel_seg=1))
            door_parts.append(lib.add_cyl(f"CRWL_Rear_TurbBolt_{tag}_{ri}", 0.22, 0.45, (sx * 21.74, ty + math.cos(math.radians(ri * 45.0)) * 4.78, tz + math.sin(math.radians(ri * 45.0)) * 4.78), mats["chrome"], col_rear_piv, rot_deg=(0.0, 90.0, 0.0), verts=10))
        door_parts.append(lib.add_cyl(f"CRWL_Rear_RubyBowl_{tag}", 3.72, 0.72, (sx * 20.95, ty, tz), mats["ruby_bowl"], col_rear_piv, rot_deg=(0.0, 90.0, 0.0), verts=32))
        for bi, by_off in enumerate((-1.45, 0.0, +1.45)):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.66 if bi == 1 else 0.54, location=(sx * 21.48, ty + by_off, tz))
            bobj = bpy.context.active_object
            bobj.name = f"CRWL_Rear_RubyBulb_{tag}_{bi}"
            bobj.data.materials.append(mats["siren_core"])
            for p in bobj.data.polygons: p.use_smooth = True
            for c in list(bobj.users_collection): c.objects.unlink(bobj)
            col_rear_piv.objects.link(bobj)
            door_parts.append(bobj)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=36, ring_count=20, radius=3.68, location=(sx * 21.18, ty, tz))
        dobj = bpy.context.active_object
        dobj.name = f"CRWL_Rear_RubyLens_{tag}"
        dobj.scale = (0.44, 1.0, 1.0)
        dobj.data.materials.append(mats["siren"])
        for p in dobj.data.polygons: p.use_smooth = True
        for c in list(dobj.users_collection): c.objects.unlink(dobj)
        col_rear_piv.objects.link(dobj)
        door_parts.append(dobj)
        crwl1.parent_keep_world(door_parts, piv_door)

        # 3B. ARTICULATED FOLD-DOWN REAR SIDE RAMP / VTOL PAD w/ 4 BARREL HINGES, TRACTION RIBS & HYDRAULIC STAY-ARMS (`wc_001/027/030`!)
        piv_rr = crwl1.make_pivot(f"CRWL_Pivot_RearRamp_{tag}", (sx * 19.0, +39.0, 5.15), col_rear_piv)
        rr_parts = [
            lib.add_box(f"CRWL_RearRamp_Deck_{tag}",   (0.42, 18.6, 13.5), (sx * 18.95, +39.0, 11.90), mats["dark"], col_rear_piv, bevel_w=0.05, bevel_seg=1),
            lib.add_box(f"CRWL_RearRamp_CurbF_{tag}",  (0.58,  0.58, 13.3), (sx * 18.95, +29.9, 11.90), mats["bay_caution_yellow"], col_rear_piv, bevel_w=0.03, bevel_seg=1),
            lib.add_box(f"CRWL_RearRamp_CurbR_{tag}",  (0.58,  0.58, 13.3), (sx * 18.95, +48.1, 11.90), mats["bay_caution_yellow"], col_rear_piv, bevel_w=0.03, bevel_seg=1),
            lib.add_box(f"CRWL_RearRamp_TipLip_{tag}", (0.52, 18.8,  0.52), (sx * 18.95, +39.0, 18.55), mats["silver_arch"], col_rear_piv, bevel_w=0.04, bevel_seg=1),
        ]
        # 4 Heavy Bottom Cylindrical Barrel Hinge Knuckles + 6 Transverse Traction Ribs + Twin Hydraulic Stay-Arms!
        for hy_rr in (+31.5, +36.5, +41.5, +46.5):
            rr_parts.append(lib.add_cyl(f"CRWL_RearRamp_Hinge_{tag}_{int(hy_rr)}", 0.34, 1.35, (sx * 18.98, hy_rr, 5.18), mats["chrome"], col_rear_piv, rot_deg=(90.0, 0.0, 0.0), verts=14, bevel_w=0.03))
        for rrz in (7.0, 9.2, 11.4, 13.6, 15.8, 17.6):
            rr_parts.append(lib.add_box(f"CRWL_RearRamp_Rib_{tag}_{int(rrz*10)}", (0.54, 17.4, 0.22), (sx * 18.95, +39.0, rrz), mats["silver_arch"], col_rear_piv, bevel_w=0.02, bevel_seg=1))
        for say_rr in (+30.4, +47.6):
            rr_parts.append(lib.add_cyl(f"CRWL_RearRamp_StayArm_{tag}_{int(say_rr)}", 0.18, 6.2, (sx * 18.65, say_rr, 9.2), mats["chrome"], col_rear_piv, rot_deg=(0.0, sx * -10.0, 0.0), verts=12))
        crwl1.parent_keep_world(rr_parts, piv_rr)

        # 4. TOP REAR DECK: RECESSED TURRET STOWAGE BAY + TAIL RED LIGHTBAR HOOD (static!)
        lib.add_box(f"CRWL_Rear_TurretBayFloor_{tag}", (11.2, 22.8, 0.65), (sx * 11.4, +35.6, 22.85), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_TurretBayWallOut_{tag}", (2.4, 24.4, 1.65), (sx * 18.6, +35.6, 23.65), mats["white"], col, bevel_w=0.12, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TurretBayWallIn_{tag}",  (2.4, 24.4, 1.65), (sx * 4.4,  +35.6, 23.65), mats["white"], col, bevel_w=0.12, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TurretBayLipFwd_{tag}",  (14.8, 2.2, 1.65), (sx * 11.4, +23.2, 23.65), mats["white"], col, bevel_w=0.12, bevel_seg=2)

        tail_yz = [(+47.6, 23.2), (+56.6, 23.2), (+56.0, 26.8), (+50.4, 26.8)]
        lib.add_extruded_poly(f"CRWL_Rear_TailHood_{tag}", tail_yz, 13.6, (sx * 11.6, 0.0, 0.0), mats["black"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TailSirenCore_{tag}", (10.4, 3.6, 0.95), (sx * 11.6, +53.2, 27.15), mats["siren_core"], col, bevel_w=0.06, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_TailSirenLens_{tag}", (11.6, 4.4, 1.35), (sx * 11.6, +53.2, 27.25), mats["siren"], col, bevel_w=0.14, bevel_seg=2)

        # 5. REAR TAIL TRANSOM: TWIN MONUMENTAL 2K RELIEF BLAST-DOOR MONOLITHS (static!)
        lib.add_box(f"CRWL_Rear_TailFrame_{tag}", (15.6, 1.4, 20.6), (sx * 11.6, +57.15, 13.0), mats["white"], col, bevel_w=0.20, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TailRecess_{tag}",(12.4, 0.5, 18.0), (sx * 11.6, +57.68, 12.8), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
        part1.add_uv_panel(
            f"CRWL_Rear_BlastDoorUV_{tag}", 11.6, 17.2,
            (sx * 11.6, +57.92, 12.8), (0.0, 0.0, 180.0),
            mats["rear_sole"], col, uv_scale=(1.0, 1.0), thickness=0.14,
        )
        lib.add_box(f"CRWL_Rear_TailCenterRib_{tag}", (0.36, 0.24, 16.8), (sx * 11.6, +58.02, 12.8), mats["silver_arch"], col, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_TailHorRib_{tag}",    (11.4, 0.24, 0.36), (sx * 11.6, +58.02, 12.8), mats["silver_arch"], col, bevel_w=0.03, bevel_seg=1)


def build_popup_green_turrets(mats, col, col_rear_piv):
    """TWIN ICONIC POP-UP 4x4 EMERALD-GREEN OPTICAL BEAM CANNON TURRETS (`crwl_012.jpg`, `crwl_033.jpg` 1:1!)
    2-Pivot Self-Leveling Rig:
      - CRWL_Pivot_GreenTurret_L/R     : Twin hydraulic arms elevating steeply (+65 deg film angle!)
      - CRWL_Pivot_GreenTurretHead_L/R : Child yoke pivot counter-rotating so the 4x4 green lens head aims DEAD-LEVEL FORWARD!
    """
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        cx = sx * 11.4
        # Static deck hinge base mount
        lib.add_box(f"CRWL_Turret_BaseMount_{tag}", (7.6, 4.2, 2.2), (cx, +45.0, 23.8), mats["black"], col, bevel_w=0.12, bevel_seg=1)
        lib.add_cyl(f"CRWL_Turret_BasePivot_{tag}", 1.45, 8.2, (cx, +45.0, 24.6), mats["dark"], col, rot_deg=(0.0, 90.0, 0.0), verts=20, bevel_w=0.08)

        # 1) Arm Elevation Pivot at rear hinge drum `(cx, +45.0, 24.6)`
        piv_t = crwl1.make_pivot(f"CRWL_Pivot_GreenTurret_{tag}", (cx, +45.0, 24.6), col_rear_piv)
        arm_parts = []
        for ai, ax_off in enumerate((-2.85, +2.85)):
            ax = cx + sx * ax_off
            arm_parts.append(part1.add_beam_between(f"CRWL_Turret_Arm_{tag}_{ai}", (ax, +45.0, 24.4), (ax, +34.2, 31.8), 1.85, 2.65, mats["black"], col_rear_piv))
            ahx = cx + sx * ax_off * 0.55
            arm_parts.append(part1.add_beam_between(f"CRWL_Turret_Hydr_{tag}_{ai}", (ahx, +43.2, 24.0), (ahx, +35.0, 30.0), 0.62, 0.62, mats["chrome"], col_rear_piv))
        arm_parts.append(lib.add_box(f"CRWL_Turret_ArmCross_{tag}", (6.8, 2.4, 2.1), (cx, +39.6, 28.1), mats["dark"], col_rear_piv, rot_deg=(36.0, 0.0, 0.0), bevel_w=0.08, bevel_seg=1))
        crwl1.parent_keep_world(arm_parts, piv_t)

        # 2) Child Self-Leveling Cannon Head Pivot at top yoke `(cx, +34.2, 31.8)` (`crwl_012.jpg` & `crwl_033.jpg`!)
        tx, ty, tz = cx, +31.8, 32.4
        piv_h = crwl1.make_pivot(f"CRWL_Pivot_GreenTurretHead_{tag}", (cx, +34.2, 31.8), col_rear_piv)
        head_parts = []
        head_parts.append(lib.add_box(f"CRWL_Turret_Housing_{tag}",  (8.4, 5.2, 6.4), (tx, ty, tz), mats["black"], col_rear_piv, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.22, bevel_seg=2))
        head_parts.append(lib.add_box(f"CRWL_Turret_RearPack_{tag}", (7.2, 2.4, 5.2), (tx, ty + 3.0, tz + 0.2), mats["silver_arch"], col_rear_piv, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.14, bevel_seg=1))
        head_parts.append(lib.add_box(f"CRWL_Turret_TopHood_{tag}",  (8.8, 5.6, 0.75),(tx, ty - 0.15, tz + 3.25), mats["silver_arch"], col_rear_piv, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.10, bevel_seg=1))
        for si, sgn in enumerate((-1.0, +1.0)):
            head_parts.append(lib.add_cyl(f"CRWL_Turret_SidePivot_{tag}_{si}", 1.35, 0.72, (tx + sx * sgn * 4.25, ty + 0.4, tz - 0.2), mats["silver_arch"], col_rear_piv, rot_deg=(0.0, 90.0, 0.0), verts=18, bevel_w=0.06))

        head_parts.append(lib.add_box(f"CRWL_Turret_BayBack_{tag}", (7.3, 0.55, 5.4), (tx, ty - 2.38, tz), mats["green_back"], col_rear_piv, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.04, bevel_seg=1))
        for r in range(4):
            for c in range(4):
                lx = tx + sx * (-2.46 + c * 1.64)
                lz = tz + (-1.80 + r * 1.20)
                ly = ty - 2.54 - (lz - tz) * math.sin(math.radians(5.0))
                head_parts.append(lib.add_cyl(
                    f"CRWL_Turret_Lens_{tag}_{r}_{c}",
                    0.54, 0.40, (lx, ly, lz),
                    mats["green_beam"], col_rear_piv, rot_deg=(85.0, 0.0, 0.0), verts=14, bevel_w=0.05,
                ))
        for gi in range(3):
            gx = tx + sx * (-1.64 + gi * 1.64)
            w_bar = 0.40 if gi == 1 else 0.18
            head_parts.append(lib.add_box(f"CRWL_Turret_GridV_{tag}_{gi}", (w_bar, 0.48, 5.45), (gx, ty - 2.62, tz), mats["silver_arch"] if gi == 1 else mats["black"], col_rear_piv, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.02, bevel_seg=1))
            gz = tz + (-1.20 + gi * 1.20)
            head_parts.append(lib.add_box(f"CRWL_Turret_GridH_{tag}_{gi}", (7.35, 0.48, w_bar), (tx, ty - 2.62, gz), mats["silver_arch"] if gi == 1 else mats["black"], col_rear_piv, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.02, bevel_seg=1))
        crwl1.parent_keep_world(head_parts, piv_h)
        crwl1.parent_keep_world([piv_h], piv_t)


def center_crawler_in_y():
    """Center the entire 81.7m DekaBase Crawler cleanly around Y=0 & snap minZ == 0.000m.
    CRITICAL: Translates ONLY root objects (`o.parent is None`) so parented pivot hierarchies stay 100% rigid!
    """
    col_root = bpy.data.collections.get("01_DekaBase_Crawler")
    if not col_root:
        return
    def rec(c):
        out = list(c.objects)
        for ch in c.children:
            out.extend(rec(ch))
        return out
    objs = list(dict.fromkeys(rec(col_root)))
    bpy.context.view_layer.update()
    ys, zs = [], []
    for o in objs:
        if o.type == "MESH":
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                ys.append(w.y); zs.append(w.z)
    dy = -0.5 * (min(ys) + max(ys))
    dz = -min(zs)
    for o in objs:
        if o.parent is None:
            o.location = Vector(o.location) + Vector((0.0, dy, dz))
    bpy.context.view_layer.update()
    return dy, dz


def build_plaza_lights_cameras(mats):
    col_plaza = lib.get_col("08_Ground_Plaza_Context")
    col_day = lib.get_col("09_Light_DayPatrol")
    col_night = lib.get_col("09_Light_NightAlert")
    col_cam = lib.get_col("10_Cameras_QA")

    lib.add_box("CRWL_Plaza_Ground", (420.0, 420.0, 0.6), (0.0, 0.0, -0.30), mats["plaza_concrete"], col_plaza)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"CRWL_Plaza_LaneMark_{tag}", (0.7, 360.0, 0.06), (sx * 28.5, 0.0, 0.03), mats["white_alt"], col_plaza)

    scene = bpy.context.scene
    world = bpy.data.worlds.new("World_CRWL_DayPatrol")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = True
    sky.sun_elevation = math.radians(38.0)
    sky.sun_rotation = math.radians(36.0)
    sky.air_density = 1.05
    sky.dust_density = 0.75
    bg.inputs["Strength"].default_value = 0.44
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    def add_light(name, ltype, loc, target, energy, color, col_t, size=18.0):
        ld = bpy.data.lights.new(name, ltype)
        ld.energy = energy
        ld.color = color
        if ltype == "AREA":
            ld.size = size
        elif ltype == "SUN":
            ld.angle = math.radians(1.1)
        lo = bpy.data.objects.new(name, ld)
        lo.location = Vector(loc)
        if target is not None:
            lo.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        lib.link_to_col(lo, col_t)
        return lo

    add_light("Light_Day_KeySun",  "SUN",  (+75.0, -85.0, 95.0), (0.0, 0.0, 18.0), 2.4, (1.0, 0.97, 0.91), col_day)
    add_light("Light_Day_SkyFill", "AREA", (-85.0, -45.0, 62.0), (0.0, 0.0, 20.0), 42000.0, (0.76, 0.88, 1.0), col_day, size=48.0)
    add_light("Light_Day_RimBack", "AREA", (+15.0, +95.0, 52.0), (0.0, 0.0, 22.0), 28000.0, (0.94, 0.97, 1.0), col_day, size=44.0)

    add_light("Light_Night_Moon",    "SUN",  (-65.0, -75.0, 80.0), (0.0, 0.0, 20.0), 0.35, (0.38, 0.56, 1.0), col_night)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        add_light(f"Light_Night_GreenBeam_{tag}", "AREA", (sx * 11.4, +11.0, 35.0), (sx * 11.4, -35.0, 20.0), 120000.0, (0.10, 1.0, 0.35), col_night, size=8.0)
        add_light(f"Light_Night_SirenRed_{tag}",  "POINT",(sx * 24.0, -24.0, 15.0), None, 22000.0, (1.0, 0.08, 0.05), col_night)
        add_light(f"Light_Night_TurbRed_{tag}",   "POINT",(sx * 25.0, +33.0, 14.0), None, 26000.0, (1.0, 0.08, 0.05), col_night)
    col_night.hide_viewport = True
    col_night.hide_render = True

    def add_cam(name, loc, target, lens=42.0, ortho_scale=None):
        cd = bpy.data.cameras.new(name)
        cd.clip_start = 0.5
        cd.clip_end = 1200.0
        if ortho_scale is not None:
            cd.type = "ORTHO"
            cd.ortho_scale = ortho_scale
        else:
            cd.type = "PERSP"
            cd.lens = lens
        co = bpy.data.objects.new(name, cd)
        co.location = Vector(loc)
        co.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        lib.link_to_col(co, col_cam)
        return co

    add_cam("Cam_CRWL_Ortho_SideR", (+160.0,   0.0, 22.0), (0.0,   0.0, 22.0), ortho_scale=92.0)
    add_cam("Cam_CRWL_Ortho_Front", (   0.0, -160.0, 22.0),(0.0,   0.0, 22.0), ortho_scale=62.0)
    add_cam("Cam_CRWL_Ortho_Back",  (   0.0, +160.0, 22.0),(0.0,   0.0, 22.0), ortho_scale=62.0)
    add_cam("Cam_CRWL_Ortho_Top",   (   0.0,   0.0, 180.0),(0.0,   0.0, 20.0), ortho_scale=94.0)
    add_cam("Cam_CRWL_Hero34",      (+82.0, -76.0, 34.0), (0.0,  -2.0, 18.0), lens=42.0)
    add_cam("Cam_CRWL_FrontLow",    (+28.0, -96.0,  9.5), (0.0,  -4.0, 20.0), lens=38.0)
    add_cam("Cam_CRWL_Rear34",      (+80.0, +84.0, 38.0), (0.0,  +4.0, 18.0), lens=42.0)
    add_cam("Cam_CRWL_TopAerial",   (+66.0, -68.0, 74.0), (0.0,   0.0, 18.0), lens=42.0)
    add_cam("Cam_CRWL_MacroTurret", (+42.0, -10.0, 42.0), (0.0, +14.0, 31.0), lens=50.0)
    add_cam("Cam_CRWL_MacroHead",   (+24.0, -42.0, 46.0), (0.0, -21.0, 36.0), lens=48.0)
    bpy.context.scene.camera = bpy.data.objects["Cam_CRWL_Hero34"]


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
    clear_part2_collections()
    mats = get_mats()

    col_root = lib.get_col("01_DekaBase_Crawler")
    col_waist = lib.get_col("05_CRWL_MidWaist_Coupling", parent=col_root)
    col_rear = lib.get_col("06_CRWL_RearHulls_Treads", parent=col_root)
    col_turret = lib.get_col("07_CRWL_PopUp_GreenTurrets", parent=col_root)
    col_rear_piv = lib.get_col("07B_CRWL_RearPivots", parent=col_root)

    build_mid_waist_coupling(mats, col_waist)
    build_rear_hulls_and_treads(mats, col_rear, col_rear_piv)
    build_popup_green_turrets(mats, col_turret, col_rear_piv)
    dy, dz = center_crawler_in_y()
    build_plaza_lights_cameras(mats)

    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)

    def rec(c):
        out = list(c.objects)
        for ch in c.children:
            out.extend(rec(ch))
        return out
    all_objs = list(dict.fromkeys(rec(col_root)))
    meshes = [o for o in all_objs if o.type == "MESH"]
    pivots = [o for o in all_objs if o.type == "EMPTY" and o.name.startswith("CRWL_Pivot_")]
    bpy.context.view_layer.update()
    xs, ys, zs = [], [], []
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
    print(f"CRAWLER_PART2_OK: {BLEND_PATH} | meshes={len(meshes)} | pivots={len(pivots)} | dY={dy:.3f} dZ={dz:.4f}")
    for p in sorted(pivots, key=lambda x: x.name):
        loc = p.matrix_world.translation
        print(f"  PIVOT {p.name:28s}: ({loc.x:+7.2f}, {loc.y:+7.2f}, {loc.z:+7.2f}) | children={len(p.children)}")
    print(f"  X=[{min(xs):.2f}, {max(xs):.2f}] (W={max(xs)-min(xs):.2f}m)")
    print(f"  Y=[{min(ys):.2f}, {max(ys):.2f}] (L={max(ys)-min(ys):.2f}m)")
    print(f"  Z=[{min(zs):.3f}, {max(zs):.3f}] (H={max(zs)-min(zs):.3f}m)")


if __name__ == "__main__":
    main()
