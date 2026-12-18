#!/usr/bin/env python3
"""Build DekaBase HQ (Untransformed S.P.D. Earth Branch Headquarters, 68.0 m 1:1) — PASS 4 DEEP OPTIMIZATION (Part 2):
Opens blender/dekabase_hq.blend (from Pass 4 Part 1) and builds:
  * 03_HQ_SideWalls_WingPods:
    - Tapered mirrored sapphire side curtain walls seamlessly hugging the pyramidal loft (±15.8m -> ±13.3m, Z=39.0..52.0m),
      overlaid with the bold white 45-deg geometric "K/Y" structural exoskeleton truss, vertical black rear column (uvfa_006),
      and rear chamfered armored flank fin.
    - Sculpted cantilevered wing pods (X=±16.8..±25.4m -> FRONT B4/B5=50.8m exact! Y=-17.6..+8.2m, Z=26.2..39.2m):
      * AUTHENTIC BLACK CATERPILLAR TREAD TRACKS + 4 ROAD WHEELS TUCKED DIRECTLY UNDER EACH WING POD (crwl_macro_06 & 11!)
      * Multi-chamfered armored front pod with angled underside chin wedge, obsidian 'S.P.D' front faceplate, sloped 7-fin
        radiator hood, outer side cheek rivets/slot, massive rear vertical cylindrical hinge column (crwl_011), glowing
        blood-ruby multi-bulb Patolamp siren bar, and grid-paneled rear forearm armor (uvfa_side_06!).
  * 04_HQ_DogHead_RoofGantry:
    - Richly detailed technical roof deck (Z=52.0..54.0m): HVAC fan grilles, rooftop cable conduits, perimeter safety ribs,
      glowing cyan chin prism, twin secondary rooftop red sirens perched right behind brow turrets (lfel_front_03/05!),
      and twin rear-deck red rectangular lightbars (uvfa_side_00/03!).
    - TALL, PROUD, HEROIC TOEI ANUBIAN DOG HEAD (Z=53.6..68.00m -> 14.4m tall! Keeps B0=6.0m & B1=8.1m RAZOR-EXACT!):
      * Sculpted tall armored neck collar w/ intake louvers, angular jet-black chin keel w/ +4 deg heroic attitude,
        long bold white snout (Y=-15.6m) with 5 LARGE warm-lit serrated '▼' tooth bay windows (crwl_head_03 & q_tv_mini_01!),
        gloss-black upper mask, silver nose prow + mini SPD forehead badge, 2 bright angled golden-amber bridge eyes,
        tall close-set swept-back white/cobalt jackal ears peaking at EXACT 68.00m, & 3 black rear dorsal nape stripes.
    - Canonical Toei slim beveled light-grey structural rear roof boom (Y=+1.4..+15.6m -> SIDE B0=25.4m!) on stepped dark pedestal.
  * 05_HQ_RearBulkhead:
    - Upper gloss-black rear mechanical bulkhead (Z=34.0..46.8m, Y=+19.0m) w/ central docking hatch, twin 2x2 hollow
      thruster nozzles, hydraulic manifold pipes & service ladder rails.
    - Stepped mid-rear gunmetal bridge (Z=24.4..34.0m, Y=+14.8m matching SIDE B5=37.0m!) w/ angled louver banks.
    - Twin monumental matte concrete-white vertical rear monoliths (Z=0.0..24.4m, Y=+13.2m, uvfa_rear_03!) w/ thick
      beveled borders, deep recessed 2K relief blast doors, dark gunmetal sloped top cowls, and royal-blue trim caps.
  * 06_Ground_Plaza_Context + Dual Film Lighting (Day Patrol & Night Alert) + 12 Multi-Angle QA Cameras!

Run headlessly:
    blender --background --python tools/build_dekabase_hq_part2_details_scene.py
"""

import importlib
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_mecha_lib as lib
import build_dekabase_hq_part1_hull as part1
import build_dekabase_hq_head as head_mod
importlib.reload(lib)
importlib.reload(part1)
importlib.reload(head_mod)

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND_PATH = os.path.join(ROOT, "blender", "dekabase_hq.blend")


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
        "rubber": bpy.data.materials["Mat_Rubber_Tread"],
        "dog_eyes": bpy.data.materials["Mat_Dog_Eyes_Gold"],
        "brow_cream": bpy.data.materials["Mat_HQ_BrowCreamLight"],
        "gold_win": bpy.data.materials["Mat_HQ_GoldWindow"],
        "roof_red": bpy.data.materials["Mat_HQ_RoofRedPanel"],
        "boom_spd": bpy.data.materials["Mat_HQ_BoomSPD"],
        "curtain_glass": bpy.data.materials["Mat_HQ_CurtainGlass"],
        "spd_shield": bpy.data.materials["Mat_HQ_SPD_Shield"],
        "spd_wing": bpy.data.materials["Mat_HQ_SPD_WingSign"],
        "rear_sole": bpy.data.materials["Mat_HQ_RearSolePanel"],
        "plaza_concrete": bpy.data.materials["Mat_Plaza_Concrete"],
    }


def clear_part2_collections():
    names = (
        "03_HQ_SideWalls_WingPods",
        "04_HQ_DogHead_RoofGantry",
        "05_HQ_RearBulkhead",
        "06_Ground_Plaza_Context",
        "07_Light_DayPatrol",
        "07_Light_NightAlert",
        "08_QA_Cameras",
    )
    for cname in names:
        col = bpy.data.collections.get(cname)
        if col:
            for obj in list(col.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.lights, bpy.data.cameras):
        for db in list(coll):
            if db.users == 0:
                coll.remove(db, do_unlink=True)


def side_x_at_z(sx, z):
    """Exact tapered upper side wall X coordinate matching Part 1 pyramidal loft (Z=39.0 -> 15.80m, Z=52.0 -> 13.30m)."""
    t = max(0.0, min(1.0, (z - 39.0) / 13.0))
    return sx * (15.80 - t * 2.50)


# =============================================================================
# PART 2A: TAPERED SIDE K/Y-TRUSS CURTAIN GLASS & SCULPTED WING PODS + UNDER-WING TREADS
# =============================================================================
def build_side_walls_and_wing_pods(mats, col):
    Z0, Z1 = 39.0, 52.0
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # 1. TAPERED UPPER SIDE CURTAIN-WALL GLASS (hugs the exact ±15.8m -> ±13.3m pyramidal incline!)
        sg_pts = [
            (sx * 15.84, -18.2, Z0 + 0.10),
            (sx * 15.84,  +9.8, Z0 + 0.10),
            (sx * 13.34,  +9.8, Z1 - 0.10),
            (sx * 13.34,  -6.2, Z1 - 0.10),
        ]
        if sx < 0:
            sg_pts = list(reversed(sg_pts))
        part1.add_quad_prism_uv(
            f"HQ_SideWall_Glass_{tag}", sg_pts, (-sx * 0.30, 0.0, 0.0),
            mats["curtain_glass"], col, uv_coords=[(0, 0), (1.35, 0), (1.35, 0.85), (0.58, 0.85)],
        )

        # BOLD WHITE TAPERED GEOMETRIC "K / Y" EXOSKELETON TRUSS (hugging exact side slope!)
        def sp(y, z, off=0.14):
            return (side_x_at_z(sx, z) + sx * off, y, z)

        part1.add_beam_between(f"HQ_SideTruss_TopBeam_{tag}",  sp(-6.2, Z1 - 0.2), sp(+10.0, Z1 - 0.2), 0.72, 0.96, mats["white"], col)
        part1.add_beam_between(f"HQ_SideTruss_BotBeam_{tag}",  sp(-18.2, Z0 + 0.2), sp(+10.0, Z0 + 0.2), 0.72, 0.96, mats["white"], col)
        part1.add_beam_between(f"HQ_SideTruss_FrontEdge_{tag}",sp(-18.2, Z0 + 0.2), sp(-6.2, Z1 - 0.2),  0.76, 1.02, mats["white"], col)
        part1.add_beam_between(f"HQ_SideTruss_VertCol_{tag}",  sp(+2.0, Z0 + 0.2),  sp(+2.0, Z1 - 0.2),  0.78, 1.18, mats["white"], col)
        # Signature 45-deg white K/Y diagonal struts meeting at node (+2.0, 45.4)
        node = sp(+2.0, 45.4)
        part1.add_beam_between(f"HQ_SideTruss_DiagUp_{tag}",   node, sp(-5.8, Z1 - 0.3),  0.74, 1.08, mats["white"], col)
        part1.add_beam_between(f"HQ_SideTruss_DiagDown_{tag}", node, sp(-11.2, Z0 + 0.3), 0.74, 1.08, mats["white"], col)
        part1.add_beam_between(f"HQ_SideTruss_MidRear_{tag}",  node, sp(+9.8, 42.6),      0.74, 1.02, mats["white"], col)

        # Tapered vertical black rear structural column (uvfa_006 exact!) + rear chamfered armored flank wall
        col_rings = [
            (0.0,     [(-0.5, +9.6), (+0.5, +9.6), (+0.5, +11.4), (-0.5, +11.4)]),
            (Z1 - Z0, [(-0.5 - sx * 2.5, +9.6), (+0.5 - sx * 2.5, +9.6), (+0.5 - sx * 2.5, +11.4), (-0.5 - sx * 2.5, +11.4)]),
        ]
        lib.add_lofted_hull(f"HQ_SideWall_BlackCol_{tag}", col_rings, (sx * 15.65, 0.0, Z0), mats["black"], col, bevel_w=0.10, bevel_seg=1)

        rear_rings = [
            (0.0,     [(-0.6, +11.4), (+0.6, +11.4), (+0.6, +18.7), (-0.6, +18.7)]),
            (Z1 - Z0, [(-0.6 - sx * 2.5, +11.4), (+0.6 - sx * 2.5, +11.4), (+0.6 - sx * 2.5, +18.2), (-0.6 - sx * 2.5, +18.2)]),
        ]
        lib.add_lofted_hull(f"HQ_SideWall_RearArmor_{tag}", rear_rings, (sx * 15.60, 0.0, Z0), mats["white"], col, bevel_w=0.14, bevel_seg=2)
        part1.add_beam_between(f"HQ_SideWall_RearGroove_{tag}", sp(+14.0, Z0 + 0.4, 0.16), sp(+14.0, Z1 - 0.4, 0.16), 0.24, 0.28, mats["dark"], col)

        # 2. SCULPTED CANTILEVERED SIDE ARM WING PODS (X_out=±25.45m -> FRONT B4/B5=50.9m EXACT! Z=26.2..39.2m)
        wy = -2.8
        lib.add_box(f"HQ_Wing_MountYoke_{tag}", (4.2, 18.2, 7.6), (sx * 16.8, -1.2 + wy, 32.0), mats["dark"], col, bevel_w=0.14, bevel_seg=1)

        # A) AUTHENTIC UNDER-WING CATERPILLAR TREAD TRACKS + 4 ROAD WHEELS (crwl_macro_06 & crwl_macro_11 EXACT!!)
        lib.add_box(f"HQ_Wing_UnderTreadBelt_{tag}", (5.6, 17.6, 2.05), (sx * 20.6, -1.8 + wy, 26.35), mats["rubber"], col, bevel_w=0.22, bevel_seg=2)
        lib.add_box(f"HQ_Wing_UnderTreadFrame_{tag}",(6.0, 15.6, 1.35), (sx * 20.6, -1.8 + wy, 26.40), mats["black"], col, bevel_w=0.12, bevel_seg=1)
        for wi in range(4):
            w_y = -8.0 + wy + wi * 4.15
            lib.add_cyl(f"HQ_Wing_UnderWheel_{tag}_{wi}", 0.92, 6.2, (sx * 20.6, w_y, 26.35), mats["dark"], col, rot_deg=(0.0, 90.0, 0.0), verts=18, bevel_w=0.06)
            lib.add_cyl(f"HQ_Wing_UnderWheelHub_{tag}_{wi}", 0.42, 6.35, (sx * 20.6, w_y, 26.35), mats["silver_arch"], col, rot_deg=(0.0, 90.0, 0.0), verts=14, bevel_w=0.04)

        # B) Multi-Chamfered Sculpted Front Garage/Siren Pod (X = sx*[17.2 .. 25.4], Y = -17.4..-5.6, Z = 27.2..37.4m)
        pod_rings = [
            (0.0,  lib.rect_chamfer_pts(7.2, 10.6, 1.4, cy=-8.4 + wy)),   # Z = 27.2m (tapered underside chin!)
            (1.8,  lib.rect_chamfer_pts(8.2, 11.8, 1.5, cy=-8.7 + wy)),   # Z = 29.0m
            (7.8,  lib.rect_chamfer_pts(8.2, 11.8, 1.5, cy=-8.7 + wy)),   # Z = 35.0m
            (10.2, lib.rect_chamfer_pts(6.9, 10.2, 1.2, cy=-8.4 + wy)),   # Z = 37.4m
        ]
        lib.add_lofted_hull(f"HQ_Wing_FrontPod_{tag}", pod_rings, (sx * 21.1, 0.0, 27.2), mats["white"], col, bevel_w=0.20, bevel_seg=2)

        # Angled obsidian-black front prow bezel + HUGE bold crisp white 'S.P.D' sign (ONLY on front face per Toei!)
        lib.add_box(f"HQ_Wing_SPDBezel_{tag}", (6.4, 0.95, 5.4), (sx * 21.2, -14.60 + wy, 31.4), mats["black"], col, bevel_w=0.10, bevel_seg=2)
        part1.add_uv_panel(
            f"HQ_Wing_SPD_UV_{tag}", 6.0, 3.3,
            (sx * 21.2, -15.10 + wy, 31.6), (0.0, 0.0, 0.0),
            mats["spd_wing"], col, uv_scale=(1.0, 1.0), thickness=0.0,
        )
        # Angled dark chin wedge directly under S.P.D faceplate (q_tv_mini_01 & crwl_macro_11!)
        lib.add_box(f"HQ_Wing_FrontChinWedge_{tag}", (6.0, 1.6, 1.6), (sx * 21.2, -13.95 + wy, 28.05), mats["black"], col, rot_deg=(28.0, 0.0, 0.0), bevel_w=0.08, bevel_seg=1)

        # Sloped 7-fin metallic radiator hood directly above S.P.D faceplate (symmetrically indexed!)
        lib.add_box(f"HQ_Wing_TopGrilleRecess_{tag}", (5.2, 0.72, 2.0), (sx * 21.2, -14.22 + wy, 35.55), mats["dark"], col, rot_deg=(-18.0, 0.0, 0.0), bevel_w=0.06, bevel_seg=1)
        for fi in range(7):
            fx = sx * (21.2 + (-2.04 + fi * 0.68))
            lib.add_box(f"HQ_Wing_GrilleFin_{tag}_{fi}", (0.22, 0.76, 1.80), (fx, -14.36 + wy, 35.58), mats["silver"], col, rot_deg=(-18.0, 0.0, 0.0), bevel_w=0.02, bevel_seg=1)

        # Sculpted outer wing cheek armor w/ recessed slot & twin micro vent ribs (crwl_head_03 & q_tv_mini_01!)
        lib.add_box(f"HQ_Wing_OuterCheek_{tag}", (0.75, 6.8, 6.8), (sx * 25.12, -8.8 + wy, 32.0), mats["white_alt"], col, bevel_w=0.14, bevel_seg=2)
        lib.add_box(f"HQ_Wing_OuterHatch_{tag}", (0.26, 3.0, 4.0), (sx * 25.48, -8.8 + wy, 32.0), mats["dark"], col, bevel_w=0.04, bevel_seg=1)

        # GLOWING JEWEL BLOOD-RUBY FACETED MULTI-BULB PATOLAMP SIREN BAR ON WING TOP (Z=37.2..39.4m!)
        lib.add_box(f"HQ_Wing_SirenBase_{tag}", (6.2, 8.8, 0.55), (sx * 20.9, -8.6 + wy, 37.35), mats["silver"], col, bevel_w=0.08, bevel_seg=1)
        lib.add_box(f"HQ_Wing_SirenCore_{tag}", (4.6, 6.6, 1.25), (sx * 20.9, -8.6 + wy, 38.20), mats["siren_core"], col, bevel_w=0.10, bevel_seg=1)
        for bi in range(3):
            lib.add_cyl(f"HQ_Wing_SirenBulb_{tag}_{bi}", 0.64, 1.35, (sx * 20.9, -10.8 + wy + bi * 2.2, 38.30), mats["siren_core"], col, verts=16, bevel_w=0.08)
        siren_rings = [
            (0.0, lib.rect_chamfer_pts(5.9, 8.4, 0.9, cy=-8.6 + wy)),
            (1.4, lib.rect_chamfer_pts(5.3, 7.6, 0.8, cy=-8.6 + wy)),
            (2.1, lib.rect_chamfer_pts(4.2, 6.4, 0.6, cy=-8.6 + wy)),
        ]
        lib.add_lofted_hull(f"HQ_Wing_SirenLens_{tag}", siren_rings, (sx * 20.9, 0.0, 37.50), mats["siren"], col, bevel_w=0.14, bevel_seg=2)

        # C) MASSIVE VERTICAL CYLINDRICAL HINGE COLUMN AT MID-FLANK (crwl_011 & crwl_macro_06 EXACT!)
        lib.add_cyl(f"HQ_Wing_HingeColumn_{tag}", 2.05, 9.8, (sx * 23.6, -2.2 + wy, 32.2), mats["white"], col, verts=28, bevel_w=0.18)
        for ri, rz in enumerate((28.0, 36.4)):
            lib.add_cyl(f"HQ_Wing_HingeCap_{tag}_{ri}", 2.18, 0.68, (sx * 23.6, -2.2 + wy, rz), mats["white_alt"], col, verts=28, bevel_w=0.08)

        # D) Rear Armored Forearm Wing Housing w/ Recessed Grid Paneling (uvfa_side_06!)
        lib.add_box(f"HQ_Wing_RearHousing_{tag}", (8.0, 11.4, 9.0), (sx * 20.4, +4.4 + wy, 32.0), mats["white"], col, bevel_w=0.22, bevel_seg=2)
        lib.add_box(f"HQ_Wing_RearTopBay_{tag}",  (5.6,  7.6, 0.68), (sx * 20.4, +4.0 + wy, 36.55), mats["black"], col, bevel_w=0.08, bevel_seg=1)
        # Refined architectural panel seam ribs on outer flank of rear forearm (uvfa_side_06!)
        for gi in range(3):
            lib.add_box(f"HQ_Wing_RearGridV_{tag}_{gi}", (0.09, 0.09, 8.2), (sx * 24.38, +0.8 + wy + gi * 3.4, 32.0), mats["silver_arch"], col, bevel_w=0.02, bevel_seg=1)
        lib.add_box(f"HQ_Wing_RearGridH_{tag}", (0.09, 10.6, 0.09), (sx * 24.38, +4.4 + wy, 32.0), mats["silver_arch"], col, bevel_w=0.02, bevel_seg=1)
        # Rear exhaust/fist bay on back face
        lib.add_box(f"HQ_Wing_RearExhaustBay_{tag}", (5.2, 0.72, 5.4), (sx * 20.4, +10.02 + wy, 31.8), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
        lib.add_box(f"HQ_Wing_RearFistBlock_{tag}",  (3.4, 1.10, 3.9), (sx * 20.4, +9.78 + wy, 31.6), mats["silver_arch"], col, bevel_w=0.10, bevel_seg=1)


# =============================================================================
# PART 2B: DETAILED TECHNICAL ROOF DECK, TALL HEROIC TOEI DOG HEAD (68.00m) & REAR BOOM
# Calibrated to B0=6.0m Front / 25.4m Side, B1=8.1m Front / 24.4m Side!
# =============================================================================
def build_dog_head_and_roof_gantry(mats, col):
    # 1. RICHLY DETAILED TECHNICAL ROOF DECK (Z = 52.0 .. 53.8m — keeps B1 at Z=57.8m 100% CLEAN!)
    deck_xy = lib.rect_chamfer_pts(22.2, 24.4, chamfer=2.4, cy=+4.4)
    lib.add_extruded_poly("HQ_Roof_MechDeck", deck_xy, 1.9, (0.0, 0.0, 52.95), mats["black"], col, plane="XY", bevel_w=0.14, bevel_seg=2)
    lib.add_box("HQ_Roof_CenterPedestal", (11.2, 17.6, 1.2), (0.0, +3.6, 54.0), mats["dark"], col, bevel_w=0.12, bevel_seg=1)

    # Rooftop architectural micro-details for Top/Aerial 3/4 views (HVAC fan pods, conduit pipes, catwalk ribs!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Twin circular HVAC ventilation fan grilles on roof deck
        for fi, fy in enumerate((+2.2, +6.6)):
            lib.add_cyl(f"HQ_Roof_HVACRing_{tag}_{fi}", 1.65, 0.55, (sx * 8.0, fy, 54.15), mats["silver_arch"], col, verts=20, bevel_w=0.06, hollow_r=1.22)
            lib.add_cyl(f"HQ_Roof_HVACHub_{tag}_{fi}",  0.52, 0.45, (sx * 8.0, fy, 54.10), mats["dark"], col, verts=12, bevel_w=0.04)
        # Longitudinal armored cable conduit running along roof flank
        lib.add_box(f"HQ_Roof_Conduit_{tag}", (0.65, 16.4, 0.45), (sx * 10.6, +4.4, 54.05), mats["silver_arch"], col, bevel_w=0.05, bevel_seg=1)

    # Glowing crystal-cyan collar prism tucked right under the dog's chin!
    lib.add_box("HQ_Roof_CyanPrismBezel", (6.6, 2.4, 2.0), (0.0, -7.8, 53.6), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
    lib.add_box("HQ_Roof_CyanPrismGlass", (5.8, 2.6, 1.48), (0.0, -8.0, 53.65), mats["cyan_glass"], col, bevel_w=0.10, bevel_seg=2)

    # TWIN SECONDARY ROOFTOP RED SIREN BARS perched directly behind the inboard brow turrets (lfel_front_03/05!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Roof_SirenBase_{tag}", (2.9, 5.2, 0.90), (sx * 7.2, -3.4, 54.1), mats["dark"], col, rot_deg=(0.0, -sx * 14.0, 0.0), bevel_w=0.08, bevel_seg=1)
        lib.add_box(f"HQ_Roof_SirenCore_{tag}", (1.9, 3.8, 0.80), (sx * 7.2, -3.4, 54.7), mats["siren_core"], col, rot_deg=(0.0, -sx * 14.0, 0.0), bevel_w=0.06, bevel_seg=1)
        lib.add_box(f"HQ_Roof_SirenLens_{tag}", (2.4, 4.4, 1.05), (sx * 7.2, -3.4, 54.8), mats["siren"], col, rot_deg=(0.0, -sx * 14.0, 0.0), bevel_w=0.12, bevel_seg=2)

        # Twin rear-deck red rectangular lightbars (uvfa_side_00/03!)
        lib.add_box(f"HQ_Roof_RearSirenHousing_{tag}", (3.4, 5.0, 1.35), (sx * 8.2, +11.2, 54.0), mats["black"], col, bevel_w=0.10, bevel_seg=1)
        lib.add_box(f"HQ_Roof_RearSirenGlow_{tag}",    (2.2, 3.6, 0.72), (sx * 8.2, +11.2, 54.8), mats["siren_core"], col, bevel_w=0.06, bevel_seg=1)
        lib.add_box(f"HQ_Roof_RearSirenLens_{tag}",    (2.7, 4.2, 0.98), (sx * 8.2, +11.2, 54.9), mats["siren"], col, bevel_w=0.12, bevel_seg=2)

    # 2. TALL, PROUD, HEROIC TOEI ANUBIAN DOG HEAD APEX TURRET (Z = 53.8 .. 68.00m -> 14.2m TALL! crwl_head_03 & q_tv_mini_01!)
    # Sculpted tall white armored neck column (Z = 54.0 .. 58.8m, W = 8.4m -> matches FRONT B1 = 8.1m EXACT!)
    collar_rings = [
        (0.0, lib.rect_chamfer_pts(8.8, 12.6, 1.6, cy=-2.0)),   # Z = 54.0m
        (2.6, lib.rect_chamfer_pts(8.2, 11.8, 1.5, cy=-2.2)),   # Z = 56.6m
        (4.8, lib.rect_chamfer_pts(7.8, 10.8, 1.4, cy=-2.6)),   # Z = 58.8m
    ]
    lib.add_lofted_hull("HQ_Dog_NeckCollar", collar_rings, (0.0, 0.0, 54.0), mats["white"], col, bevel_w=0.16, bevel_seg=2)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        for si in range(3):
            lib.add_box(f"HQ_Dog_CollarLouv_{tag}_{si}", (0.32, 6.4, 0.36), (sx * 4.22, -2.2, 55.2 + si * 0.95), mats["dark"], col, bevel_w=0.03, bevel_seg=1)

    # Bold angular jet-black lower jaw keel — baked chin-up taper, 100% watertight seal into white snout cheek (crwl_head_04!)
    jaw_rings = [
        (0.00, [(-3.30, -1.8), (+3.30, -1.8), (+2.75, -9.2),  (+1.45, -11.8), (-1.45, -11.8), (-2.75, -9.2)]),
        (1.15, [(-3.65, -1.6), (+3.65, -1.6), (+3.15, -10.5), (+1.80, -13.2), (-1.80, -13.2), (-3.15, -10.5)]),
        (2.45, [(-3.95, -1.4), (+3.95, -1.4), (+3.35, -11.2), (+2.02, -13.9), (-2.02, -13.9), (-3.35, -11.2)]),
    ]
    lib.add_lofted_hull("HQ_Dog_LowerBlackJaw", jaw_rings, (0.0, 0.0, 56.85), mats["black"], col, bevel_w=0.14, bevel_seg=2)

    # Long sleek white upper snout cheek band (Z = 59.05 .. 61.85m, Y=-14.1m calibrated to SIDE_R B1 + crwl_head_04!)
    snout_white_rings = [
        (0.0, [(-4.1, +2.8), (+4.1, +2.8), (+3.90, -4.8), (+3.35, -11.4), (+2.05, -14.1), (-2.05, -14.1), (-3.35, -11.4), (-3.90, -4.8)]),
        (1.8, [(-4.0, +2.7), (+4.0, +2.7), (+3.80, -4.6), (+3.20, -11.2), (+1.95, -13.9), (-1.95, -13.9), (-3.20, -11.2), (-3.80, -4.6)]),
        (2.8, [(-3.5, +2.4), (+3.5, +2.4), (+3.30, -4.2), (+2.75, -10.6), (+1.68, -13.2), (-1.68, -13.2), (-2.75, -10.6), (-3.30, -4.2)]),
    ]
    lib.add_lofted_hull("HQ_Dog_WhiteSnoutCheek", snout_white_rings, (0.0, 0.0, 59.05), mats["white"], col, bevel_w=0.14, bevel_seg=2)

    # 5/5 BOLD UNCLIPPED WARM-LIT TRIANGULAR '▼' TOOTH BAY WINDOWS flush along planar cheek + front cheek wrap (crwl_head_04!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        p_t0 = Vector((sx * 3.85, -5.0, 60.05))
        p_t1 = Vector((sx * 3.27, -11.2, 60.15))
        dt_v = p_t1 - p_t0
        ang_z = math.degrees(math.atan2(dt_v.x, -dt_v.y))
        n_out = Vector((sx * 0.996, -0.093, 0.0))
        mid_t = (p_t0 + p_t1) * 0.5
        # Dark recessed tooth channel backing seated cleanly onto planar cheek
        lib.add_box(f"HQ_Dog_ToothFrame_{tag}", (0.30, dt_v.length + 0.25, 1.56), tuple(mid_t + n_out * 0.10), mats["black"], col, rot_deg=(0.0, 0.0, ang_z), bevel_w=0.03, bevel_seg=1)
        # Warm glowing window pane strip 100% proud outside white cheek armor
        lib.add_box(f"HQ_Dog_ToothGlowStrip_{tag}", (0.24, dt_v.length - 0.10, 1.24), tuple(mid_t + n_out * 0.20), mats["brow_cream"], col, rot_deg=(0.0, 0.0, ang_z), bevel_w=0.02, bevel_seg=1)
        # 5 bold dark triangular '▼' serrated mullions 100% proud with zero clipping!
        for ti in range(5):
            frac = (ti + 0.5) / 5.0
            tp = p_t0.lerp(p_t1, frac) + n_out * 0.30
            t_pts = [(-0.52, +0.66), (+0.52, +0.66), (0.0, -0.58)]
            lib.add_extruded_poly(f"HQ_Dog_ToothMullion_{tag}_{ti}", t_pts, 0.22, tuple(tp), mats["black"], col, plane="YZ", rot_deg=(0.0, 0.0, ang_z), bevel_w=0.02, bevel_seg=1)

        # Angled front snout cheek tooth window wrap connecting planar cheek (-11.2) smoothly to front nose tip (-13.9)!
        fc_a = Vector((sx * 3.26, -11.30, 59.52))
        fc_b = Vector((sx * 2.02, -13.92, 59.56))
        fc_c = Vector((sx * 1.98, -13.86, 60.80))
        fc_d = Vector((sx * 3.20, -11.24, 60.76))
        fc_n = (fc_d - fc_a).cross(fc_b - fc_a).normalized()
        if fc_n.x * sx < 0:
            fc_n = -fc_n
        fc_pts = [fc_a, fc_b, fc_c, fc_d] if sx > 0 else [fc_b, fc_a, fc_d, fc_c]
        part1.add_quad_prism_uv(f"HQ_Dog_FrontCheekFrame_{tag}", [p - fc_n * 0.02 for p in fc_pts], fc_n * 0.20, mats["black"], col)
        fc_in = [
            fc_a.lerp(fc_b, 0.08) + Vector((0, 0, 0.14)),
            fc_a.lerp(fc_b, 0.92) + Vector((0, 0, 0.14)),
            fc_d.lerp(fc_c, 0.92) - Vector((0, 0, 0.14)),
            fc_d.lerp(fc_c, 0.08) - Vector((0, 0, 0.14)),
        ]
        if sx < 0:
            fc_in = [fc_in[1], fc_in[0], fc_in[3], fc_in[2]]
        part1.add_quad_prism_uv(f"HQ_Dog_FrontCheekGlow_{tag}", [p + fc_n * 0.04 for p in fc_in], fc_n * 0.20, mats["brow_cream"], col)
        # Single crisp '▼' tooth divider centered on angled front cheek glow
        fc_mid = (fc_a + fc_b + fc_c + fc_d) * 0.25 + fc_n * 0.24
        fc_ang = math.degrees(math.atan2((fc_b - fc_a).x, -(fc_b - fc_a).y))
        lib.add_extruded_poly(f"HQ_Dog_FrontCheekTooth_{tag}", [(-0.46, +0.62), (+0.46, +0.62), (0.0, -0.54)], 0.20, tuple(fc_mid), mats["black"], col, plane="YZ", rot_deg=(0.0, 0.0, fc_ang), bevel_w=0.02, bevel_seg=1)

    # Glowing front nose tooth/bridge window bar (lfel_front_03 & crwl_head_04!)
    lib.add_box("HQ_Dog_FrontNoseGlow", (3.5, 0.36, 1.15), (0.0, -14.08, 60.20), mats["brow_cream"], col, bevel_w=0.04, bevel_seg=1)
    for pi, fi in enumerate((-1.02, 0.0, +1.02)):
        lib.add_box(f"HQ_Dog_FrontNosePost_{pi}", (0.28, 0.44, 1.26), (fi, -14.14, 60.20), mats["black"], col, bevel_w=0.02, bevel_seg=1)

    # Sweeping gloss-black upper canine snout mask + silver ridge + chamfered nose prow (Z = 61.55 .. 64.05m)
    snout_black_rings = [
        (0.0, [(-3.5, +2.6), (+3.5, +2.6), (+3.30, -4.2), (+2.75, -10.5), (+1.78, -13.8), (-1.78, -13.8), (-2.75, -10.5), (-3.30, -4.2)]),
        (1.5, [(-2.8, +2.2), (+2.8, +2.2), (+2.60, -3.6), (+2.08,  -9.5), (+1.28, -12.5), (-1.28, -12.5), (-2.08,  -9.5), (-2.60, -3.6)]),
        (2.5, [(-1.8, +1.8), (+1.8, +1.8), (+1.70, -3.0), (+1.28,  -7.8), (+0.78, -10.4), (-0.78, -10.4), (-1.28,  -7.8), (-1.70, -3.0)]),
    ]
    lib.add_lofted_hull("HQ_Dog_UpperBlackMask", snout_black_rings, (0.0, 0.0, 61.55), mats["black"], col, bevel_w=0.12, bevel_seg=2)
    lib.add_box("HQ_Dog_CrownSilverStrip", (0.74, 9.0, 0.36), (0.0, -5.4, 64.08), mats["silver"], col, rot_deg=(4.0, 0.0, 0.0), bevel_w=0.04, bevel_seg=1)
    lib.add_box("HQ_Dog_NoseSilverProw",   (2.9, 0.96, 1.38), (0.0, -13.82, 61.52), mats["silver_arch"], col, rot_deg=(12.0, 0.0, 0.0), bevel_w=0.08, bevel_seg=1)

    # 2 Fierce angled glowing golden-amber bridge eyes — mathematically flush on the sloping black mask facet!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        ea0 = Vector((sx * 2.75, -10.5, 61.55))
        ea1 = Vector((sx * 1.78, -13.8, 61.55))
        eb0 = Vector((sx * 2.08,  -9.5, 63.05))
        eb1 = Vector((sx * 1.28, -12.5, 63.05))
        def eye_surf(s, u):
            return (1.0 - u) * ((1.0 - s) * ea0 + s * ea1) + u * ((1.0 - s) * eb0 + s * eb1)
        n_eye = (eye_surf(0.4, 0.9) - eye_surf(0.4, 0.3)).cross(eye_surf(0.7, 0.6) - eye_surf(0.1, 0.6)).normalized()
        if n_eye.x * sx < 0:
            n_eye = -n_eye
        rim_uv = [(0.04, 0.30), (0.76, 0.22), (0.80, 0.78), (0.14, 0.86)]
        eye_uv = [(0.10, 0.38), (0.70, 0.30), (0.74, 0.72), (0.18, 0.78)]
        rim_pts = [eye_surf(s, u) - n_eye * 0.04 for (s, u) in rim_uv]
        eye_pts = [eye_surf(s, u) + n_eye * 0.02 for (s, u) in eye_uv]
        if sx < 0:
            rim_pts = list(reversed(rim_pts))
            eye_pts = list(reversed(eye_pts))
        part1.add_quad_prism_uv(f"HQ_Dog_GoldEyeRim_{tag}", rim_pts, n_eye * 0.14, mats["silver"], col)
        part1.add_quad_prism_uv(f"HQ_Dog_GoldEye_{tag}",    eye_pts, n_eye * 0.16, mats["dog_eyes"], col)

    # 3 crisp horizontal black dorsal stripes on rear nape (merc_b_04!)
    for si in range(3):
        lib.add_box(f"HQ_Dog_RearNapeStripe_{si}", (3.8, 0.55, 0.40), (0.0, +2.85 + si * 0.35, 62.6 - si * 0.85), mats["black"], col, rot_deg=(-18.0, 0.0, 0.0), bevel_w=0.03, bevel_seg=1)

    # TWIN TALL CLOSE-SET SWEPT-BACK ANUBIAN JACKAL EARS — LOCAL-SPACE ORIGIN, PEAKING AT EXACT 68.00 m & FRONT B0=6.0 m!!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        ear_yz_local = [
            (-2.4, 0.0),
            (+2.2, -0.3),
            (+1.4, 6.20),   # Peaks cleanly at Z = 61.85 + 6.15 = 68.00m EXACT!
            (+0.2, 6.20),
            (-1.7, 3.00),
        ]
        lib.add_extruded_poly(
            f"HQ_Dog_EarBlade_{tag}", ear_yz_local, 1.24,
            (sx * 2.05, -3.8, 61.85), mats["white"], col,
            plane="YZ", rot_deg=(0.0, sx * 4.0, 0.0), bevel_w=0.09, bevel_seg=2,
        )
        inner_yz_local = [
            (-2.1, 0.40),
            (+0.6, 0.30),
            (+0.9, 5.40),
            (+0.2, 5.40),
            (-1.5, 2.70),
        ]
        lib.add_extruded_poly(
            f"HQ_Dog_EarInnerBlue_{tag}", inner_yz_local, 0.72,
            (sx * 1.82, -4.02, 61.85), mats["blue"], col,
            plane="YZ", rot_deg=(0.0, sx * 4.0, 0.0), bevel_w=0.04, bevel_seg=1,
        )

    # 3. CANONICAL TOEI SLIM BEVELED LIGHT-GREY REAR ROOF GANTRY BOOM (Z=61.6..65.6m, Y=+1.4..+16.6m -> SIDE B0 EXACT!)
    boom_yz = [(+1.4, 61.6), (+15.4, 61.6), (+16.6, 62.6), (+16.6, 65.0), (+15.2, 65.6), (+1.4, 65.0)]
    lib.add_extruded_poly("HQ_Roof_RearBoomArm", boom_yz, 3.4, (0.0, 0.0, 0.0), mats["white_alt"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Roof_BoomRecess_{tag}", (0.26, 10.6, 1.20), (sx * 1.68, +8.5, 63.45), mats["dark"], col, bevel_w=0.04, bevel_seg=1)
    # Stepped rear vertical gantry tower & dark pedestal (uvfa_side_00 & merc_b_04 — sleek B1 depth!)
    lib.add_box("HQ_Roof_RearGantryTower",    (3.8, 2.8, 10.2), (0.0, +13.4, 57.1), mats["white"], col, bevel_w=0.16, bevel_seg=2)
    lib.add_box("HQ_Roof_RearGantryPedestal", (5.0, 3.8,  3.0), (0.0, +13.4, 53.0), mats["black"], col, bevel_w=0.14, bevel_seg=2)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_cyl(f"HQ_Roof_RearPedestalBoss_{tag}", 0.96, 1.5, (sx * 2.0, +15.0, 53.0), mats["dark"], col, rot_deg=(90.0, 0.0, 0.0), verts=20, bevel_w=0.08)


# =============================================================================
# PART 2C: DETAILED REAR BULKHEAD & TWIN MONUMENTAL REAR MONOLITHS (uvfa_rear_03 + dx_back)
# =============================================================================
def build_rear_bulkhead(mats, col):
    # 1. UPPER REAR GLOSS-BLACK MECHANICAL BULKHEAD (Y=+19.0m, Z=34.0..46.8m)
    lib.add_box("HQ_Rear_UpperBlackWall", (29.8, 1.2, 12.8), (0.0, +18.7, 40.4), mats["black"], col, bevel_w=0.16, bevel_seg=2)
    # Tapered chamfered white upper rear cap matching tapered upper loft (W=29.8m -> 26.6m at Z=52.0m!)
    cap_rings = [
        (0.0, [(-14.9, +17.2), (+14.9, +17.2), (+14.9, +19.2), (-14.9, +19.2)]),
        (5.2, [(-13.2, +16.8), (+13.2, +16.8), (+13.2, +18.6), (-13.2, +18.6)]),
    ]
    lib.add_lofted_hull("HQ_Rear_UpperWhiteCap", cap_rings, (0.0, 0.0, 46.8), mats["white"], col, bevel_w=0.18, bevel_seg=2)

    # Central docking hatch + flanking twin 2x2 hollow thruster pods + rear hydraulic manifold pipes & service rails!
    lib.add_box("HQ_Rear_CenterDockFrame", (8.0, 0.72, 7.2), (0.0, +19.22, 40.4), mats["dark"], col, bevel_w=0.10, bevel_seg=2)
    lib.add_box("HQ_Rear_CenterDockDoor",  (6.2, 0.55, 5.4), (0.0, +19.38, 40.4), mats["black"], col, bevel_w=0.08, bevel_seg=1)
    lib.add_box("HQ_Rear_CenterDockSlot",  (3.4, 0.45, 2.2), (0.0, +19.50, 40.4), mats["dark"], col, bevel_w=0.05, bevel_seg=1)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Rear_VentBay_{tag}", (8.4, 0.65, 8.2), (sx * 9.5, +19.18, 40.4), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
        for ci, ox in enumerate((-1.95, +1.95)):
            for ri, oz in enumerate((-1.85, +1.85)):
                lib.add_cyl(
                    f"HQ_Rear_ThrusterRing_{tag}_{ci}_{ri}", 1.40, 0.72,
                    (sx * (9.5 + ox), +19.38, 40.4 + oz), mats["black"], col,
                    rot_deg=(90.0, 0.0, 0.0), verts=22, bevel_w=0.06, hollow_r=0.88,
                )
        # Vertical rear structural conduit pipes flanking center docking hatch (extra rear realism!)
        lib.add_cyl(f"HQ_Rear_Pipe_{tag}", 0.28, 11.4, (sx * 4.75, +19.35, 40.4), mats["silver_arch"], col, verts=12, bevel_w=0.03)

    # 2. STEPPED MID-REAR DARK GUNMETAL STRUCTURAL BRIDGE (Z=24.4..34.0m, Y=+14.8m -> matches SIDE B5=37.0m!)
    lib.add_box("HQ_Rear_MidBridgeCore", (29.2, 4.0, 9.6), (0.0, +13.4, 29.2), mats["dark"], col, bevel_w=0.14, bevel_seg=1)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Rear_MidLouver_{tag}", (8.6, 0.85, 5.8), (sx * 8.4, +15.35, 29.2), mats["black"], col, bevel_w=0.08, bevel_seg=1)
        for sl in range(4):
            lib.add_box(f"HQ_Rear_MidSlat_{tag}_{sl}", (7.4, 0.45, 0.50), (sx * 8.4, +15.72, 27.3 + sl * 1.25), mats["silver_arch"], col, rot_deg=(18.0, 0.0, 0.0), bevel_w=0.03, bevel_seg=1)

    # 3. TWIN MONUMENTAL VERTICAL MATTE CONCRETE REAR MONOLITHS (Z=0.0..24.4m, Y=+13.2m, uvfa_rear_03 & dx_back!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Rear_MonolithSlab_{tag}", (14.8, 1.85, 24.0), (sx * 9.9, +13.65, 12.0), mats["white"], col, bevel_w=0.22, bevel_seg=2)
        lib.add_box(f"HQ_Rear_BlastRecess_{tag}",  (11.8, 0.45, 21.0), (sx * 9.9, +14.48, 11.8), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
        part1.add_uv_panel(
            f"HQ_Rear_BlastDoorUV_{tag}", 11.4, 20.6,
            (sx * 9.9, +14.72, 11.8), (0.0, 0.0, 180.0),
            mats["rear_sole"], col, uv_scale=(1.0, 1.0), thickness=0.14,
        )
        # Dark gunmetal sloped rear top cowls capping each monolith (uvfa_rear_03 exact!)
        cowl_yz = [(+11.8, 23.8), (+14.8, 23.8), (+14.4, 26.0), (+11.8, 26.6)]
        lib.add_extruded_poly(f"HQ_Rear_TopCowl_{tag}", cowl_yz, 14.2, (sx * 9.9, 0.0, 0.0), mats["dark"], col, plane="YZ", bevel_w=0.14, bevel_seg=2)
        lib.add_box(f"HQ_Rear_TopBlueAccent_{tag}", (13.0, 0.55, 0.80), (sx * 9.9, +14.62, 24.2), mats["blue"], col, bevel_w=0.06, bevel_seg=1)

    # 4. REAR HUB PLAZA PERSONNEL GATE PORTAL (X in [-1.50..+1.50], Y=+13.2m, Z=0..2.95m — faces Hub Plaza in Sandbox!)
    lib.add_box("HQ_RearGate_UpperWall", (5.4, 0.70, 21.4), (0.0, +13.20, 13.70), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
    lib.add_box("HQ_RearGate_JambL",     (1.10, 0.85, 3.10), (-2.05, +13.28, 1.55), mats["silver_arch"], col, bevel_w=0.04, bevel_seg=1)
    lib.add_box("HQ_RearGate_JambR",     (1.10, 0.85, 3.10), (+2.05, +13.28, 1.55), mats["silver_arch"], col, bevel_w=0.04, bevel_seg=1)
    lib.add_box("HQ_RearGate_Header",    (5.20, 0.95, 0.42), (0.0,   +13.38, 3.18), mats["blue"], col, bevel_w=0.04, bevel_seg=1)
    lib.add_box("HQ_RearGate_Awning",    (5.20, 1.45, 0.14), (0.0,   +14.12, 3.38), mats["silver_arch"], col, bevel_w=0.03, bevel_seg=1)
    lib.add_box("HQ_RearGate_LedStrip",  (4.60, 0.14, 0.08), (0.0,   +13.95, 3.10), mats["brow_cream"], col, bevel_w=0.01, bevel_seg=1)


# =============================================================================
# PART 2D: GROUND PLAZA, DUAL FILM LIGHTING & 12 MULTI-ANGLE QA CAMERAS
# =============================================================================
def build_plaza_lights_cameras(mats):
    col_plaza = lib.get_col("06_Ground_Plaza_Context")
    col_day   = lib.get_col("07_Light_DayPatrol")
    col_night = lib.get_col("07_Light_NightAlert")
    col_cam   = lib.get_col("08_QA_Cameras")

    # Ground concrete S.P.D. launch tarmac apron (excluded from GLB!)
    lib.add_box("Plaza_Concrete_Apron", (240.0, 240.0, 0.30), (0.0, 0.0, -0.15), mats["plaza_concrete"], col_plaza, bevel_w=0.0, bevel_seg=1)
    lib.add_box("Plaza_CenterRunway", (6.4, 48.0, 0.04), (0.0, -44.0, 0.02), mats["dark"], col_plaza, bevel_w=0.0, bevel_seg=1)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"Plaza_RunwayLine_{tag}", (0.35, 48.0, 0.05), (sx * 3.4, -44.0, 0.025), mats["white_alt"], col_plaza, bevel_w=0.0, bevel_seg=1)

    # Daylight Patrol World (crisp Odaiba daylight sky!)
    world = bpy.data.worlds.new("World_HQ_Day")
    bpy.context.scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = False
    sky.sun_elevation = math.radians(42.0)
    sky.sun_rotation = math.radians(-38.0)
    sky.air_density = 1.2
    sky.dust_density = 1.1
    bg.inputs["Strength"].default_value = 0.42
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    def add_light(name, ltype, loc, rot_deg, energy, color, col, size=10.0, angle_deg=2.0):
        ld = bpy.data.lights.new(name=name, type=ltype)
        ld.energy = energy
        ld.color = color
        if ltype == "SUN": ld.angle = math.radians(angle_deg)
        elif ltype == "AREA": ld.size = size
        elif ltype == "POINT": ld.shadow_soft_size = size
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        lib.link_to_col(lo, col)
        return lo

    add_light("Day_Key_Sun",  "SUN",  (50.0, -70.0, 90.0), (46.0, 0.0, 32.0),  3.6, (1.0, 0.97, 0.92), col_day, angle_deg=1.8)
    add_light("Day_Fill_Sky", "AREA", (-75.0, -55.0, 62.0), (54.0, 0.0, -52.0), 42000.0, (0.76, 0.88, 1.0), col_day, size=48.0)
    add_light("Day_Rim_Back", "AREA", (10.0,  +85.0, 58.0), (62.0, 0.0, 175.0), 28000.0, (0.85, 0.92, 1.0), col_day, size=44.0)

    add_light("Night_Moon_Rim", "SUN", (-60.0, +70.0, 80.0), (52.0, 0.0, -142.0), 0.34, (0.48, 0.66, 1.0), col_night, angle_deg=2.5)
    add_light("Night_City_Uplight_F", "AREA", (0.0, -48.0, 4.0), (112.0, 0.0, 0.0), 15000.0, (0.55, 0.72, 1.0), col_night, size=36.0)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        add_light(f"Night_SirenGlow_{tag}",   "POINT", (sx * 21.0, -11.4, 41.2), (0, 0, 0), 26000.0, (1.0, 0.04, 0.02), col_night, size=2.4)
        add_light(f"Night_TurbineGlow_{tag}", "POINT", (sx * 25.4,  +5.4, 12.4), (0, 0, 0), 24000.0, (1.0, 0.03, 0.015), col_night, size=2.8)
    col_night.hide_viewport = True
    col_night.hide_render = True

    def add_cam(name, loc, target, lens=45.0, ortho_scale=None):
        cd = bpy.data.cameras.new(name)
        cd.clip_start = 0.5
        cd.clip_end = 1000.0
        if ortho_scale is not None:
            cd.type = "ORTHO"
            cd.ortho_scale = ortho_scale
        else:
            cd.type = "PERSP"
            cd.lens = lens
        co = bpy.data.objects.new(name, cd)
        co.location = Vector(loc)
        direction = Vector(target) - Vector(loc)
        co.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        lib.link_to_col(co, col_cam)
        return co

    # 4 Pure Orthographics (SideR at +X so nose faces LEFT matching dx_side_r.png!)
    add_cam("Cam_Ortho_Front", (0.0, -140.0, 34.0), (0.0, 0.0, 34.0), ortho_scale=76.0)
    add_cam("Cam_Ortho_SideR", (+140.0, 0.0, 34.0), (0.0, 0.0, 34.0), ortho_scale=76.0)
    add_cam("Cam_Ortho_Back",  (0.0, +140.0, 34.0), (0.0, 0.0, 34.0), ortho_scale=76.0)
    add_cam("Cam_Ortho_SideL", (-140.0, 0.0, 34.0), (0.0, 0.0, 34.0), ortho_scale=76.0)

    # 8 Multi-Angle Cinematic & Macro Inspection Cameras!
    add_cam("Cam_TV_Hero34",          (+52.0, -72.0, 10.0), (0.0, -2.5, 32.0), lens=36.0)  # q_tv_mini_01 / lfel_side_04
    add_cam("Cam_TV_FrontLow",        (0.0, -104.0, 10.5),  (0.0, -2.0, 33.5), lens=40.0)  # lfel_front_03/05
    add_cam("Cam_Macro_FlankTurbine", (+55.0,  -2.5, 13.0), (+18.0, +1.0, 13.6), lens=55.0)# crwl_008 macro
    add_cam("Cam_Macro_DogHead",      (+26.0, -34.0, 56.5), (0.0, -5.5, 61.2), lens=50.0)  # crwl_head_03 / merc_b_15 macro
    add_cam("Cam_Rear34_Elev",        (+78.0, +86.0, 46.0), (0.0,  0.0, 33.0), lens=42.0)  # merc_a_10 / uvfa_rear_03
    add_cam("Cam_Top_Aerial34",       (+58.0, -56.0, 88.0), (0.0,  0.0, 34.0), lens=44.0)  # Elevated aerial bird's-eye roof deck
    add_cam("Cam_Low_Underside",      (+42.0, -54.0,  4.5), (0.0, -4.0, 31.0), lens=32.0)  # crwl_macro_11 underside & under-wing treads
    add_cam("Cam_TV_WideSide",        (+112.0, -52.0, 22.0), (0.0,  0.0, 33.0), lens=44.0)  # tv_spd_delta_base_1600 wide side

    # 6 Dedicated Dog Head Multi-Angle Macro Inspection Cameras (Pass 6!)
    add_cam("Cam_Head_Front",         (0.0,  -36.0, 61.0), (0.0, -4.0, 61.0), ortho_scale=22.0)  # merc_b_02 front
    add_cam("Cam_Head_SideR",         (+38.0,  +1.0, 60.5), (0.0, +1.0, 60.5), ortho_scale=35.0)  # merc_b_03 side
    add_cam("Cam_Head_Back",          (0.0,  +36.0, 60.5), (0.0, +4.0, 60.5), ortho_scale=22.0)  # merc_b_04 back
    add_cam("Cam_Head_Hero34Low",     (+22.0, -30.0, 56.2), (0.0, -4.5, 61.4), lens=50.0)         # q_tv_mini_01 / crwl_head_04
    add_cam("Cam_Head_Top34",         (+20.0, -24.0, 75.0), (0.0, -3.5, 60.5), lens=46.0)         # User aerial close-up angle!
    add_cam("Cam_Head_TopDown",       (0.0,   -3.0, 96.0), (0.0, -2.5, 61.0), ortho_scale=32.0)  # omo_090 overhead

    bpy.context.scene.camera = bpy.data.objects["Cam_TV_Hero34"]


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
    clear_part2_collections()
    mats = get_mats()

    col_hq = lib.get_col("01_DekaBase_HQ")
    col_side = lib.get_col("03_HQ_SideWalls_WingPods", parent=col_hq)
    col_head = lib.get_col("04_HQ_DogHead_RoofGantry", parent=col_hq)
    col_rear = lib.get_col("05_HQ_RearBulkhead", parent=col_hq)

    build_side_walls_and_wing_pods(mats, col_side)
    head_mod.build_dog_head_and_roof_gantry(mats, col_head)
    build_rear_bulkhead(mats, col_rear)
    build_plaza_lights_cameras(mats)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    def rec(c):
        out = list(c.objects)
        for ch in c.children: out.extend(rec(ch))
        return out
    hq_meshes = [o for o in rec(col_hq) if o.type == "MESH"]
    xs, ys, zs = [], [], []
    for o in hq_meshes:
        mw = o.matrix_world
        for corner in o.bound_box:
            w = mw @ Vector(corner)
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
    print(f"HQ_PASS4_PART2_OK: {BLEND_PATH} | hq_meshes={len(hq_meshes)}")
    print(f"  BOUNDS X=[{min(xs):.2f}, {max(xs):.2f}] (W={max(xs)-min(xs):.2f}m)")
    print(f"  BOUNDS Y=[{min(ys):.2f}, {max(ys):.2f}] (D={max(ys)-min(ys):.2f}m)")
    print(f"  BOUNDS Z=[{min(zs):.2f}, {max(zs):.2f}] (H={max(zs)-min(zs):.2f}m)")


if __name__ == "__main__":
    main()
