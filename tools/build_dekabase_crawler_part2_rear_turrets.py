#!/usr/bin/env python3
"""Build DekaBase Crawler (Form 2 · Mobile Fortress, 44.0 m H x ~81.3 m L x 51.56 m W 1:1) — PART 2:
Opens blender/dekabase_crawler.blend (from Part 1) and builds:
  * 05_CRWL_MidWaist_Coupling  : Articulated dark mechanical waist coupling bridge, twin heavy hinge drums
                                 & 4 chrome hydraulic struts joining Front Torso to Twin Rear Crawler Hulls.
  * 06_CRWL_RearHulls_Treads   : Twin massive rear crawler hulls (Y=+21.5..+57.2m, Z=0.000..23.6m) with:
                                 - Continuous black tank caterpillar treads + 14 cleats + 6 silver road wheels
                                 - Sculpted white armored tread skirt + front angled brushed-chrome bumper cap
                                 - Upper-front trapezoidal sapphire window w/ 7 vertical silver mullions
                                 - Diagonal 'S.P.D' charcoal stencil + diagonal dark turbine shroud
                                 - HUGE 8-spoke brushed-silver blood-ruby optical turbine + 3 glowing bulbs + 4 chrome pipes
                                 - Top recessed turret stowage bays + sloped black rear tail hoods w/ red lightbars
                                 - Twin monumental rear 2K relief blast-door sole panels (tex_hq_rear_sole)
  * 07_CRWL_PopUp_GreenTurrets : Twin iconic pop-up articulated 4x4 glowing emerald-green optical beam cannon
                                 turrets on forward-angled black hydraulic arms (ep49 e_005 & wc_turret_1080p 1:1!).
  * Global Y-Centering (dY=-17.0m -> Y=[-40.7, +40.6]m), 08_Ground_Plaza_Context, Dual Day/Night Lighting &
    10 Multi-Angle QA Cameras!

Run headlessly:
    blender --background --python tools/build_dekabase_crawler_part2_rear_turrets.py
"""
import importlib
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_mecha_lib as lib
import build_dekabase_hq_part1_hull as part1

importlib.reload(lib)
importlib.reload(part1)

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
    }


def clear_part2_collections():
    names = (
        "05_CRWL_MidWaist_Coupling",
        "06_CRWL_RearHulls_Treads",
        "07_CRWL_PopUp_GreenTurrets",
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
    """Articulated dark mechanical coupling bridge joining Front Torso (Y=+19.5m) to Rear Hulls (Y=+21.8m)."""
    lib.add_box("CRWL_Waist_CoreFrame",  (24.6, 7.6, 13.4), (0.0, +20.2, 8.8),  mats["dark"],  col, bevel_w=0.16, bevel_seg=2)
    lib.add_box("CRWL_Waist_UpperDeck",  (20.4, 5.4, 2.2),  (0.0, +20.4, 16.0), mats["black"], col, bevel_w=0.12, bevel_seg=1)
    lib.add_box("CRWL_Waist_LowerSkid",  (22.0, 6.2, 1.8),  (0.0, +20.4, 2.4),  mats["black"], col, bevel_w=0.12, bevel_seg=1)
    # Central armored horizontal hinge axle
    lib.add_cyl("CRWL_Waist_CenterAxle", 1.85, 28.0, (0.0, +20.6, 8.6), mats["dark"], col, rot_deg=(0.0, 90.0, 0.0), verts=24, bevel_w=0.10)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_cyl(f"CRWL_Waist_SideDrum_{tag}",  2.30, 2.2, (sx * 14.2, +20.6, 8.6), mats["silver_arch"], col, rot_deg=(0.0, 90.0, 0.0), verts=22, bevel_w=0.08)
        for pi, pz in enumerate((5.4, 12.2)):
            lib.add_cyl(f"CRWL_Waist_HydrCyl_{tag}_{pi}", 0.52, 6.6, (sx * 11.4, +20.4, pz), mats["chrome"], col, rot_deg=(90.0, 0.0, 0.0), verts=16, bevel_w=0.04)
            lib.add_cyl(f"CRWL_Waist_HydrCollar_{tag}_{pi}", 0.78, 2.4, (sx * 11.4, +18.8, pz), mats["dark"], col, rot_deg=(90.0, 0.0, 0.0), verts=16, bevel_w=0.04)


def build_rear_hulls_and_treads(mats, col):
    """Twin monumental rear crawler leg hulls (Y=+21.5..+57.2m, Z=0.000..23.6m, wc_side34_1080p & merc_b_08 1:1!)."""
    # Central recessed connecting bulkhead deep inside rear hull canyon (keeps hulls structurally united!)
    lib.add_box("CRWL_Rear_InnerSpine", (7.4, 28.0, 14.0), (0.0, +38.5, 10.6), mats["black"], col, bevel_w=0.14, bevel_seg=1)

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # ---------------------------------------------------------------------
        # 1. MASSIVE REAR CATERPILLAR TANK TREADS GROUNDED AT EXACT Z = 0.000m!
        # ---------------------------------------------------------------------
        # Continuous beveled tank tread silhouette in YZ (Z=0.000..4.55m, Y=+25.2..+54.0m!)
        tread_yz = [
            (+27.8, 0.00), (+51.8, 0.00), (+54.2, 1.85), (+53.6, 4.45),
            (+26.0, 4.45), (+25.2, 2.00),
        ]
        lib.add_extruded_poly(f"CRWL_Rear_TreadBelt_{tag}", tread_yz, 13.6, (sx * 12.6, 0.0, 0.0), mats["rubber"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
        # Inner dark armored tread frame & 6 heavy gunmetal/silver road wheels (visible below skirt!)
        lib.add_box(f"CRWL_Rear_TreadCore_{tag}", (14.2, 26.2, 2.8), (sx * 12.6, +39.8, 2.25), mats["black"], col, bevel_w=0.10, bevel_seg=1)
        for wi in range(6):
            wy = 28.6 + wi * 4.48
            lib.add_cyl(f"CRWL_Rear_RoadWheel_{tag}_{wi}", 1.55, 14.6, (sx * 12.6, wy, 1.95), mats["dark"], col, rot_deg=(0.0, 90.0, 0.0), verts=20, bevel_w=0.06)
            lib.add_cyl(f"CRWL_Rear_WheelHub_{tag}_{wi}",  0.72, 14.85,(sx * 12.6, wy, 1.95), mats["silver_arch"], col, rot_deg=(0.0, 90.0, 0.0), verts=16, bevel_w=0.04)
        # 12 crisp raised transverse tread cleats along the ground-contact bottom & sloped front/rear ends
        for ci in range(12):
            cy = 28.6 + ci * 2.08
            lib.add_box(f"CRWL_Rear_TreadCleat_{tag}_{ci}", (13.9, 0.56, 0.34), (sx * 12.6, cy, 0.17), mats["dark"], col, bevel_w=0.03, bevel_seg=1)

        # LONG SCULPTED WHITE ARMORED TREAD SKIRT FENDER (wc_side34_1080p & merc_b_08 1:1!)
        skirt_yz = [(+27.2, 1.65), (+52.6, 1.65), (+53.8, 4.95), (+52.4, 6.65), (+28.6, 6.65), (+27.2, 4.80)]
        lib.add_extruded_poly(f"CRWL_Rear_TreadSkirt_{tag}", skirt_yz, 2.05, (sx * 20.1, 0.0, 0.0), mats["white"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
        for si, sy in enumerate((34.2, 40.4, 46.6)):
            lib.add_box(f"CRWL_Rear_SkirtSeam_{tag}_{si}", (0.18, 0.20, 4.6), (sx * 21.12, sy, 4.15), mats["dark"], col, bevel_w=0.02, bevel_seg=1)

        # Iconic Front Angled Brushed-Chrome Corner Bumper Shoe on front of rear tread (wc_side34_1080p!)
        shoe_yz = [(+21.8, 1.60), (+27.4, 1.60), (+27.4, 7.60), (+24.4, 7.60), (+21.8, 4.60)]
        lib.add_extruded_poly(f"CRWL_Rear_ChromeBumper_{tag}", shoe_yz, 15.8, (sx * 12.6, 0.0, 0.0), mats["chrome"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_BumperCap_{tag}", (16.2, 3.2, 2.2), (sx * 12.6, +26.4, 7.20), mats["black"], col, rot_deg=(18.0, 0.0, 0.0), bevel_w=0.12, bevel_seg=1)

        # ---------------------------------------------------------------------
        # 2. MONUMENTAL SCULPTED WHITE REAR CRAWLER ARMOR HULL (Z=4.2..23.4m!)
        # ---------------------------------------------------------------------
        hull_yz = [
            (+22.2, 4.2), (+56.8, 4.2), (+57.2, 22.4), (+55.8, 23.4),
            (+23.0, 23.4), (+21.6, 22.0), (+21.6, 7.4),
        ]
        lib.add_extruded_poly(f"CRWL_Rear_MainHull_{tag}", hull_yz, 17.4, (sx * 11.9, 0.0, 0.0), mats["white"], col, plane="YZ", bevel_w=0.22, bevel_seg=2)

        # Front vertical nose details on rear hull (white hinge ear & dark vent pocket per wc_turret_1080p!)
        lib.add_box(f"CRWL_Rear_FrontVent_{tag}", (10.4, 0.65, 9.6), (sx * 11.4, +21.55, 16.5), mats["black"], col, bevel_w=0.08, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_FrontLug_{tag}",  (1.40, 1.45, 5.2), (sx * 18.8, +21.55, 17.6), mats["white_alt"], col, bevel_w=0.10, bevel_seg=1)

        # ---------------------------------------------------------------------
        # 3. OUTER FLANK SIGNATURE: TRAPEZOIDAL SAPPHIRE WINDOW + DIAGONAL 'S.P.D'
        #    + DIAGONAL DARK SHROUD + HUGE 8-SPOKE BLOOD-RUBY OPTICAL TURBINE!
        #    Matches wc_side34_1080p.jpg, wc_turret_1080p.jpg & merc_b_08.jpg 1:1!
        # ---------------------------------------------------------------------
        # A) Upper-Front Trapezoidal Vertical-Mullion Sapphire Window (Y=+23.4..+41.8m, Z=12.6..20.4m)
        wx = sx * 20.66
        win_pts = [(wx, +23.4, 12.6), (wx, +36.4, 12.6), (wx, +42.4, 20.4), (wx, +23.4, 20.4)]
        if sx < 0:
            win_pts = list(reversed(win_pts))
        part1.add_quad_prism_uv(f"CRWL_Rear_FlankGlass_{tag}", win_pts, (-sx * 0.24, 0.0, 0.0), mats["glass"], col)
        # Black architectural window border framing the trapezoidal sapphire window
        part1.add_beam_between(f"CRWL_Rear_WinTop_{tag}",  (sx * 20.72, +23.2, 20.50), (sx * 20.72, +42.6, 20.50), 0.30, 0.34, mats["black"], col)
        part1.add_beam_between(f"CRWL_Rear_WinBot_{tag}",  (sx * 20.72, +23.2, 12.52), (sx * 20.72, +36.6, 12.52), 0.30, 0.34, mats["black"], col)
        part1.add_beam_between(f"CRWL_Rear_WinFwd_{tag}",  (sx * 20.72, +23.3, 12.50), (sx * 20.72, +23.3, 20.52), 0.30, 0.34, mats["black"], col)
        part1.add_beam_between(f"CRWL_Rear_WinDiag_{tag}", (sx * 20.72, +36.5, 12.52), (sx * 20.72, +42.5, 20.50), 0.32, 0.34, mats["black"], col)
        # 7 crisp vertical brushed-silver mullions + 2 subtle horizontal transom dividers (wc_turret_1080p!)
        for mi in range(7):
            my = 25.0 + mi * 2.45
            mz_bot = 12.6 if my <= 36.4 else (12.6 + ((my - 36.4) / 6.0) * 7.8)
            if mz_bot < 20.0:
                part1.add_beam_between(f"CRWL_Rear_WinMul_{tag}_{mi}", (sx * 20.74, my, mz_bot), (sx * 20.74, my, 20.4), 0.14, 0.14, mats["silver_arch"], col)
        for hi, hz in enumerate((15.2, 17.8)):
            hy_end = 36.4 + ((hz - 12.6) / 7.8) * 6.0
            part1.add_beam_between(f"CRWL_Rear_WinHor_{tag}_{hi}", (sx * 20.72, +23.4, hz), (sx * 20.72, hy_end, hz), 0.10, 0.12, mats["navy"], col)

        # B) Crisp Diagonal 'S.P.D' Charcoal Stencil sweeping up-and-back (wc_side34_1080p 1:1!)
        s_p0 = Vector((sx * 20.80, +35.0, 8.8))
        s_p1 = Vector((sx * 20.80, +45.6, 20.4))
        s_dir = (s_p1 - s_p0).normalized()
        s_up = Vector((0.0, -s_dir.z, s_dir.y)).normalized() * 1.95
        if sx > 0:
            spd_quad = [s_p0 - s_up, s_p1 - s_up, s_p1 + s_up, s_p0 + s_up]
        else:
            spd_quad = [s_p1 - s_up, s_p0 - s_up, s_p0 + s_up, s_p1 + s_up]
        spd_obj = part1.add_quad_prism_uv(f"CRWL_Rear_SPDStencil_{tag}", spd_quad, (-sx * 0.04, 0.0, 0.0), mats["spd_stencil"], col)
        spd_obj.visible_shadow = False

        # C) BOLD L-DIAGONAL GLOSS-BLACK TURBINE SHROUD BAND + 4 STEPPED CHROME PIPES (merc_b_08 & wc_side34_1080p 1:1!)
        # Proud outer armor shroud sweeping cleanly under the diagonal 'S.P.D' down onto the tread skirt!
        shroud_yz = [
            (+27.8, 6.4), (+55.8, 6.4), (+55.8, 19.6), (+48.8, 19.6),
            (+38.8, 8.8), (+28.6, 8.8),
        ]
        lib.add_extruded_poly(f"CRWL_Rear_DarkShroud_{tag}", shroud_yz, 0.90, (sx * 20.60, 0.0, 0.0), mats["black"], col, plane="YZ", bevel_w=0.12, bevel_seg=2)
        for pi in range(4):
            y0 = 40.4 + pi * 1.25
            z0 = 6.8 + pi * 0.32
            part1.add_beam_between(f"CRWL_Rear_DiagPipe_{tag}_{pi}", (sx * 21.16, y0, z0), (sx * 21.16, y0 + 5.6, z0 + 5.4), 0.44, 0.44, mats["silver_arch"], col)

        # D) HUGE 8-SPOKE BRUSHED-SILVER BLOOD-RUBY OPTICAL TURBINE (R=5.30m, perched at rear flank per merc_b_08!)
        tx, ty, tz = sx * 21.15, +50.4, 12.6
        lib.add_cyl(f"CRWL_Rear_TurbBack_{tag}", 5.55, 1.35, (sx * 20.65, ty, tz), mats["black"], col, rot_deg=(0.0, 90.0, 0.0), verts=36, bevel_w=0.12)
        lib.add_cyl(f"CRWL_Rear_TurbRing_{tag}", 5.30, 1.30, (tx, ty, tz), mats["silver_arch"], col, rot_deg=(0.0, 90.0, 0.0), verts=36, bevel_w=0.12, hollow_r=3.68)
        for ri in range(8):
            ang = math.radians(ri * 45.0 + 22.5)
            sy_off = math.cos(ang) * 4.46
            sz_off = math.sin(ang) * 4.46
            lib.add_box(f"CRWL_Rear_TurbSpoke_{tag}_{ri}", (0.85, 1.85, 0.78), (sx * 21.38, ty + sy_off, tz + sz_off), mats["black"], col, rot_deg=(math.degrees(ang), 0.0, 0.0), bevel_w=0.05, bevel_seg=1)
            lib.add_cyl(f"CRWL_Rear_TurbBolt_{tag}_{ri}", 0.22, 0.45, (sx * 21.74, ty + math.cos(math.radians(ri * 45.0)) * 4.78, tz + math.sin(math.radians(ri * 45.0)) * 4.78), mats["chrome"], col, rot_deg=(0.0, 90.0, 0.0), verts=10)
        # Inner dark ruby reflector bowl + 3 horizontal glowing red core bulbs + smooth convex blood-ruby optical lens!
        lib.add_cyl(f"CRWL_Rear_RubyBowl_{tag}", 3.72, 0.72, (sx * 20.95, ty, tz), mats["ruby_bowl"], col, rot_deg=(0.0, 90.0, 0.0), verts=32)
        for bi, by_off in enumerate((-1.45, 0.0, +1.45)):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.66 if bi == 1 else 0.54, location=(sx * 21.48, ty + by_off, tz))
            bobj = bpy.context.active_object
            bobj.name = f"CRWL_Rear_RubyBulb_{tag}_{bi}"
            bobj.data.materials.append(mats["siren_core"])
            for p in bobj.data.polygons: p.use_smooth = True
            for c in list(bobj.users_collection): c.objects.unlink(bobj)
            col.objects.link(bobj)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=36, ring_count=20, radius=3.68, location=(sx * 21.18, ty, tz))
        dobj = bpy.context.active_object
        dobj.name = f"CRWL_Rear_RubyLens_{tag}"
        dobj.scale = (0.44, 1.0, 1.0)
        dobj.data.materials.append(mats["siren"])
        for p in dobj.data.polygons: p.use_smooth = True
        for c in list(dobj.users_collection): c.objects.unlink(dobj)
        col.objects.link(dobj)

        # ---------------------------------------------------------------------
        # 4. TOP REAR DECK: RECESSED TURRET STOWAGE BAY + TAIL RED LIGHTBAR HOOD!
        #    Matches wc_turret_1080p.jpg & merc_b_08.jpg 1:1!
        # ---------------------------------------------------------------------
        lib.add_box(f"CRWL_Rear_TurretBayFloor_{tag}", (11.2, 22.8, 0.65), (sx * 11.4, +35.6, 22.85), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_TurretBayWallOut_{tag}", (2.4, 24.4, 1.65), (sx * 18.6, +35.6, 23.65), mats["white"], col, bevel_w=0.12, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TurretBayWallIn_{tag}",  (2.4, 24.4, 1.65), (sx * 4.4,  +35.6, 23.65), mats["white"], col, bevel_w=0.12, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TurretBayLipFwd_{tag}",  (14.8, 2.2, 1.65), (sx * 11.4, +23.2, 23.65), mats["white"], col, bevel_w=0.12, bevel_seg=2)

        # Iconic Sloped Black Rear Tail Siren Hood w/ Wide Glowing Red Lightbar (wc_turret_1080p right edge & merc_b_08!)
        tail_yz = [(+47.6, 23.2), (+56.6, 23.2), (+56.0, 26.8), (+50.4, 26.8)]
        lib.add_extruded_poly(f"CRWL_Rear_TailHood_{tag}", tail_yz, 13.6, (sx * 11.6, 0.0, 0.0), mats["black"], col, plane="YZ", bevel_w=0.16, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TailSirenCore_{tag}", (10.4, 3.6, 0.95), (sx * 11.6, +53.2, 27.15), mats["siren_core"], col, bevel_w=0.06, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_TailSirenLens_{tag}", (11.6, 4.4, 1.35), (sx * 11.6, +53.2, 27.25), mats["siren"], col, bevel_w=0.14, bevel_seg=2)

        # 5. REAR TAIL TRANSOM: TWIN MONUMENTAL 2K RELIEF BLAST-DOOR MONOLITHS + SCULPTED GROOVES!
        lib.add_box(f"CRWL_Rear_TailFrame_{tag}", (15.6, 1.4, 20.6), (sx * 11.6, +57.15, 13.0), mats["white"], col, bevel_w=0.20, bevel_seg=2)
        lib.add_box(f"CRWL_Rear_TailRecess_{tag}",(12.4, 0.5, 18.0), (sx * 11.6, +57.68, 12.8), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
        part1.add_uv_panel(
            f"CRWL_Rear_BlastDoorUV_{tag}", 11.6, 17.2,
            (sx * 11.6, +57.92, 12.8), (0.0, 0.0, 180.0),
            mats["rear_sole"], col, uv_scale=(1.0, 1.0), thickness=0.14,
        )
        # Sculpted mechanical latch ribs framing blast door so relief reads crisply in all lighting!
        lib.add_box(f"CRWL_Rear_TailCenterRib_{tag}", (0.36, 0.24, 16.8), (sx * 11.6, +58.02, 12.8), mats["silver_arch"], col, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"CRWL_Rear_TailHorRib_{tag}",    (11.4, 0.24, 0.36), (sx * 11.6, +58.02, 12.8), mats["silver_arch"], col, bevel_w=0.03, bevel_seg=1)


def build_popup_green_turrets(mats, col):
    """TWIN ICONIC POP-UP 4x4 EMERALD-GREEN OPTICAL BEAM CANNON TURRETS (ep49 e_005, crwl_head_04 & merc_b_06/07/08 1:1!)."""
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        cx = sx * 11.4
        # 1) Rear deck hinge base drum anchored inside turret bay
        lib.add_box(f"CRWL_Turret_BaseMount_{tag}", (7.6, 4.2, 2.2), (cx, +45.0, 23.8), mats["black"], col, bevel_w=0.12, bevel_seg=1)
        lib.add_cyl(f"CRWL_Turret_BasePivot_{tag}", 1.45, 8.2, (cx, +45.0, 24.6), mats["dark"], col, rot_deg=(0.0, 90.0, 0.0), verts=20, bevel_w=0.08)

        # 2) Heavy Chunky Forward-Angled Black Articulated Support Arms (compact height matching merc_b_08 & wc_turret_1080p!)
        for ai, ax_off in enumerate((-2.85, +2.85)):
            ax = cx + sx * ax_off
            part1.add_beam_between(
                f"CRWL_Turret_Arm_{tag}_{ai}",
                (ax, +45.0, 24.4), (ax, +34.2, 31.8),
                1.85, 2.65, mats["black"], col,
            )
            ahx = cx + sx * ax_off * 0.55
            part1.add_beam_between(
                f"CRWL_Turret_Hydr_{tag}_{ai}",
                (ahx, +43.2, 24.0), (ahx, +35.0, 30.0),
                0.62, 0.62, mats["chrome"], col,
            )
        lib.add_box(f"CRWL_Turret_ArmCross_{tag}", (6.8, 2.4, 2.1), (cx, +39.6, 28.1), mats["dark"], col, rot_deg=(36.0, 0.0, 0.0), bevel_w=0.08, bevel_seg=1)

        # 3) Heavy Chamfered Gloss-Black Beam-Cannon Pod Housing (compact muscular height Z=29.2..35.8m matching merc_b_08!)
        tx, ty, tz = cx, +31.8, 32.4
        lib.add_box(f"CRWL_Turret_Housing_{tag}",  (8.4, 5.2, 6.4), (tx, ty, tz), mats["black"], col, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.22, bevel_seg=2)
        lib.add_box(f"CRWL_Turret_RearPack_{tag}", (6.6, 2.2, 4.8), (tx, ty + 3.0, tz + 0.2), mats["dark"], col, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.14, bevel_seg=1)
        lib.add_box(f"CRWL_Turret_TopHood_{tag}",  (8.8, 5.6, 0.75),(tx, ty - 0.15, tz + 3.25), mats["dark"], col, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.10, bevel_seg=1)
        for si, sgn in enumerate((-1.0, +1.0)):
            lib.add_cyl(f"CRWL_Turret_SidePivot_{tag}_{si}", 1.35, 0.72, (tx + sx * sgn * 4.25, ty + 0.4, tz - 0.2), mats["silver_arch"], col, rot_deg=(0.0, 90.0, 0.0), verts=18, bevel_w=0.06)

        # 4) DEEP RECESSED EMERALD REFLECTOR BAY + 4x4 = 16 GLOWING EMERALD-GREEN OPTICAL BEAM LENSES!
        lib.add_box(f"CRWL_Turret_BayBack_{tag}", (7.3, 0.55, 5.4), (tx, ty - 2.38, tz), mats["green_back"], col, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.04, bevel_seg=1)
        for r in range(4):
            for c in range(4):
                lx = tx + sx * (-2.46 + c * 1.64)
                lz = tz + (-1.80 + r * 1.20)
                ly = ty - 2.54 - (lz - tz) * math.sin(math.radians(5.0))
                lib.add_box(
                    f"CRWL_Turret_Lens_{tag}_{r}_{c}",
                    (1.24, 0.36, 0.84), (lx, ly, lz),
                    mats["green_beam"], col, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.08, bevel_seg=2,
                )
        for gi in range(3):
            gx = tx + sx * (-1.64 + gi * 1.64)
            lib.add_box(f"CRWL_Turret_GridV_{tag}_{gi}", (0.22, 0.46, 5.45), (gx, ty - 2.62, tz), mats["black"], col, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.02, bevel_seg=1)
            gz = tz + (-1.20 + gi * 1.20)
            lib.add_box(f"CRWL_Turret_GridH_{tag}_{gi}", (7.35, 0.46, 0.22), (tx, ty - 2.62, gz), mats["black"], col, rot_deg=(-5.0, 0.0, 0.0), bevel_w=0.02, bevel_seg=1)


def center_crawler_in_y():
    """Center the entire 81.3m DekaBase Crawler cleanly around Y=0 (dY = -17.0m) & verify minZ == 0.000m."""
    col_root = bpy.data.collections.get("01_DekaBase_Crawler")
    if not col_root:
        return
    def rec(c):
        out = list(c.objects)
        for ch in c.children:
            out.extend(rec(ch))
        return out
    objs = rec(col_root)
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
        o.location = Vector(o.location) + Vector((0.0, dy, dz))


def build_plaza_lights_cameras(mats):
    col_plaza = lib.get_col("08_Ground_Plaza_Context")
    col_day = lib.get_col("09_Light_DayPatrol")
    col_night = lib.get_col("09_Light_NightAlert")
    col_cam = lib.get_col("10_Cameras_QA")

    # Wide concrete tarmac boulevard plaza (1:1 scale for 81m fortress!)
    lib.add_box("CRWL_Plaza_Ground", (420.0, 420.0, 0.6), (0.0, 0.0, -0.30), mats["plaza_concrete"], col_plaza)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"CRWL_Plaza_LaneMark_{tag}", (0.7, 360.0, 0.06), (sx * 28.5, 0.0, 0.03), mats["white_alt"], col_plaza)

    # 1) Nishita Physical Daylight Sky + 3-Point Film Lights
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

    # 2) Dramatic Night Alert Lighting (Emerald Green Turret Glow + Red Patrol Sirens!)
    add_light("Light_Night_Moon",    "SUN",  (-65.0, -75.0, 80.0), (0.0, 0.0, 20.0), 0.35, (0.38, 0.56, 1.0), col_night)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        add_light(f"Light_Night_GreenBeam_{tag}", "AREA", (sx * 11.4, +11.0, 35.0), (sx * 11.4, -35.0, 20.0), 120000.0, (0.10, 1.0, 0.35), col_night, size=8.0)
        add_light(f"Light_Night_SirenRed_{tag}",  "POINT",(sx * 24.0, -24.0, 15.0), None, 22000.0, (1.0, 0.08, 0.05), col_night)
        add_light(f"Light_Night_TurbRed_{tag}",   "POINT",(sx * 25.0, +33.0, 14.0), None, 26000.0, (1.0, 0.08, 0.05), col_night)
    col_night.hide_viewport = True
    col_night.hide_render = True

    # 3) 10 Multi-Angle QA & Blueprint Cameras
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

    # Pure Orthographics (SideR at +X so nose -Y faces LEFT matching merc_b_08.jpg!)
    add_cam("Cam_CRWL_Ortho_SideR", (+160.0,   0.0, 22.0), (0.0,   0.0, 22.0), ortho_scale=92.0)
    add_cam("Cam_CRWL_Ortho_Front", (   0.0, -160.0, 22.0),(0.0,   0.0, 22.0), ortho_scale=62.0)
    add_cam("Cam_CRWL_Ortho_Back",  (   0.0, +160.0, 22.0),(0.0,   0.0, 22.0), ortho_scale=62.0)
    add_cam("Cam_CRWL_Ortho_Top",   (   0.0,   0.0, 180.0),(0.0,   0.0, 20.0), ortho_scale=94.0)

    # Multi-Angle Hero, Macro & Cinematic Shots
    add_cam("Cam_CRWL_Hero34",      (+82.0, -76.0, 34.0), (0.0,  -2.0, 18.0), lens=42.0)  # merc_b_06 / wc_023
    add_cam("Cam_CRWL_FrontLow",    (+28.0, -96.0,  9.5), (0.0,  -4.0, 20.0), lens=38.0)  # crwl_head_04 heroic low front
    add_cam("Cam_CRWL_Rear34",      (+80.0, +84.0, 38.0), (0.0,  +4.0, 18.0), lens=42.0)  # wc_026 rear 3/4
    add_cam("Cam_CRWL_TopAerial",   (+66.0, -68.0, 74.0), (0.0,   0.0, 18.0), lens=42.0)  # aerial showcase
    add_cam("Cam_CRWL_MacroTurret", (+42.0, -10.0, 42.0), (0.0, +14.0, 31.0), lens=50.0)  # 4x4 green turrets & waist macro
    add_cam("Cam_CRWL_MacroHead",   (+24.0, -42.0, 46.0), (0.0, -21.0, 36.0), lens=48.0)  # Pass 7 head on Crawler roof!

    bpy.context.scene.camera = bpy.data.objects["Cam_CRWL_Hero34"]


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
    clear_part2_collections()
    mats = get_mats()

    col_root = lib.get_col("01_DekaBase_Crawler")
    col_waist = lib.get_col("05_CRWL_MidWaist_Coupling", parent=col_root)
    col_rear = lib.get_col("06_CRWL_RearHulls_Treads", parent=col_root)
    col_turret = lib.get_col("07_CRWL_PopUp_GreenTurrets", parent=col_root)

    build_mid_waist_coupling(mats, col_waist)
    build_rear_hulls_and_treads(mats, col_rear)
    build_popup_green_turrets(mats, col_turret)
    center_crawler_in_y()
    build_plaza_lights_cameras(mats)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)

    def rec(c):
        out = list(c.objects)
        for ch in c.children:
            out.extend(rec(ch))
        return out
    meshes = [o for o in rec(col_root) if o.type == "MESH"]
    bpy.context.view_layer.update()
    xs, ys, zs = [], [], []
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
    print(f"CRAWLER_PART2_OK: {BLEND_PATH} | crawler_meshes={len(meshes)}")
    print(f"  X=[{min(xs):.2f}, {max(xs):.2f}] (W={max(xs)-min(xs):.2f}m)")
    print(f"  Y=[{min(ys):.2f}, {max(ys):.2f}] (L={max(ys)-min(ys):.2f}m)")
    print(f"  Z=[{min(zs):.3f}, {max(zs):.3f}] (H={max(zs)-min(zs):.3f}m)")


if __name__ == "__main__":
    main()
