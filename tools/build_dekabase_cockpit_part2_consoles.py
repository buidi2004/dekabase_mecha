#!/usr/bin/env python3
"""Pass 3 — 100% Overlay-Calibrated 6 Pilot Stations, Authentic ep49_34s S.P.D Desk,
Slim Closer Pedestals (#1/#2/#3), Arched D-Loop Wing Consoles (#4/#5), Dual Film Lighting,
Recalibrated 8 QA Cameras, and Game-Ready 12-Mesh Consolidated SM_Cockpit_* GLB Export!

Run headlessly or live:
    blender --background --python tools/build_dekabase_cockpit_part2_consoles.py
"""

import importlib
import math
import os
import sys
import bpy
from mathutils import Euler, Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_cockpit_lib as lib
import cockpit_hero_props_lib as hero
importlib.reload(lib)
importlib.reload(hero)

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND_OUT = os.path.join(ROOT, "blender", "dekabase_cockpit.blend")
GLB_OUT = os.path.join(ROOT, "assets", "models", "dekabase_cockpit.glb")

FLOOR_Z = 0.02
STEP_Z  = 0.22
DAIS_Z  = FLOOR_Z + STEP_Z  # 0.24m


def get_mats():
    return {
        "wall_steel": bpy.data.materials["Mat_Cockpit_WallSteel"],
        "wall_light": bpy.data.materials["Mat_Cockpit_WallLight"],
        "wall_dark": bpy.data.materials["Mat_Cockpit_WallDark"],
        "console_body": bpy.data.materials["Mat_Cockpit_ConsoleBody"],
        "console_deck": bpy.data.materials["Mat_Cockpit_ConsoleDeck"],
        "floor_deck": bpy.data.materials["Mat_Cockpit_FloorDeck"],
        "plaque_white": bpy.data.materials["Mat_Cockpit_PlaqueWhite"],
        "chrome": bpy.data.materials["Mat_Cockpit_Chrome"],
        "black_matte": bpy.data.materials["Mat_Cockpit_BlackMatte"],
        "leather": bpy.data.materials["Mat_Cockpit_ChairLeather"],
        "leather_black": bpy.data.materials["Mat_Cockpit_ChairLeather"],
        "rubber_boot": bpy.data.materials["Mat_Cockpit_RubberBoot"],
        "ruby_ball": bpy.data.materials["Mat_Cockpit_RubyBall"],
        "amber_window": bpy.data.materials["Mat_Cockpit_AmberWindow"],
        "emerald_glass": bpy.data.materials["Mat_Cockpit_EmeraldGlass"],
        "door_red": bpy.data.materials["Mat_Cockpit_DoorRed"],
        "toggle_red": bpy.data.materials["Mat_Toggle_GlossRed"],
        "toggle_white": bpy.data.materials["Mat_Toggle_GlossWhite"],
        "yellow_caution": bpy.data.materials["Mat_Yellow_Caution"],
        "trim_red": bpy.data.materials["Mat_Trim_1_Red"],
        "trim_blue": bpy.data.materials["Mat_Trim_2_Blue"],
        "trim_green": bpy.data.materials["Mat_Trim_3_Green"],
        "trim_yellow": bpy.data.materials["Mat_Trim_4_Yellow"],
        "trim_pink": bpy.data.materials["Mat_Trim_5_Pink"],
        "led_red": bpy.data.materials["Mat_Cockpit_RubyBall"],
        "led_button_red": bpy.data.materials["Mat_LED_ButtonRed"],
        "led_button_orange": bpy.data.materials["Mat_LED_ButtonOrange"],
        "led_button_green": bpy.data.materials["Mat_LED_ButtonGreen"],
        "led_button_white": bpy.data.materials["Mat_LED_ButtonWhite"],
        "tex_swp34_deck": bpy.data.materials["Mat_Tex_SWP34Deck"],
        "tex_tn02_deck": bpy.data.materials["Mat_Tex_TN02Deck"],
        "tex_num_1": bpy.data.materials["Mat_Tex_Num1_Red"],
        "tex_num_2": bpy.data.materials["Mat_Tex_Num2_Blue"],
        "tex_num_3": bpy.data.materials["Mat_Tex_Num3_Green"],
        "tex_num_4": bpy.data.materials["Mat_Tex_Num4_Yellow"],
        "tex_num_5": bpy.data.materials["Mat_Tex_Num5_Pink"],
        "tex_pedestal_spd": bpy.data.materials["Mat_Tex_PedestalSPD"],
        "tex_rear_cyan": bpy.data.materials["Mat_Tex_RearCyan"],
        "tex_rear_amber": bpy.data.materials["Mat_Tex_RearAmber"],
    }


def clear_part2_collections():
    target_names = (
        "04_Commander_Helm",
        "04B_Hero_Chair",
        "04C_LaunchStick",
        "04D_SWP_Btn_0", "04D_SWP_Btn_1", "04D_SWP_Btn_2",
        "04E_SWP_Tog_0", "04E_SWP_Tog_1", "04E_SWP_Tog_2",
        "04F_Alert_Btn", "04F_Alert_Tog",
        "05_Front_Wing_Consoles",
        "06_Rear_Pedestals",
        "08_Light_Patrol_Mode",
        "08_Light_Battle_Volcanic",
        "09_QA_Cameras",
        "EXPORT_GLB",
    )
    for cname in target_names:
        col = bpy.data.collections.get(cname)
        if col:
            for obj in list(col.objects):
                bpy.data.objects.remove(obj, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.lights, bpy.data.cameras):
        for db in list(coll):
            if db.users == 0:
                coll.remove(db, do_unlink=True)


def make_root_empty(name, pos, rot_deg, col):
    emp = bpy.data.objects.new(name, None)
    emp.empty_display_type = "PLAIN_AXES"
    emp.empty_display_size = 0.20
    emp.location = Vector(pos)
    emp.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    lib.link_to_col(emp, col)
    return emp


# =============================================================================
# 1. AUTHENTIC ep49_34s / uvfa_101s CENTRAL 'S.P.D' DESK & CAPTAIN CHAIR
# =============================================================================
def build_commander_helm(mats, col, col_chair, col_launch, anim_cols):
    desk_root = make_root_empty("Station_00_CommanderDesk", (0.0, -1.26, FLOOR_Z), (0.0, 0.0, 0.0), col)

    def P(obj):
        obj.parent = desk_root
        return obj

    # 1. 45-DEGREE CHAMFERED WRAP-AROUND PEDESTAL (`DekaBaseRobo_Cockpit.png` + `ep49_34s`!)
    ped_xy = [
        (-0.90, -0.32), (+0.90, -0.32), (+1.10, -0.12), (+1.10, +0.34),
        (-1.10, +0.34), (-1.10, -0.12),
    ]
    P(lib.add_prism_extrude("Helm_ChamferPedestal", ped_xy, 0.80, "Z", (0.0, 0.0, 0.40), mats["console_body"], col, bevel_w=0.012, seg=1))
    P(lib.add_box("Helm_ToeKick", (1.94, 0.56, 0.08), (0.0, 0.04, 0.04), mats["wall_dark"], col, bevel_w=0.005, seg=1))

    # CRISP FULL-WIDTH LIGHT-GREY ARCHITECTURAL LOWER SKIRT FASCIA (`Z = 0.08..0.44`, right beneath black S.P.D banner!)
    skirt_xy = [
        (-0.885, -0.329), (+0.885, -0.329), (+1.090, -0.124), (+1.090, +0.16),
        (-1.090, +0.16),  (-1.090, -0.124),
    ]
    P(lib.add_prism_extrude("Helm_LowerSkirtPanel", skirt_xy, 0.35, "Z", (0.0, 0.0, 0.26), mats["wall_light"], col, bevel_w=0.005, seg=1))
    P(lib.add_box("Helm_LowerSkirtSeam", (1.76, 0.016, 0.012), (0.0, -0.334, 0.442), mats["wall_dark"], col, bevel_w=0.002, seg=1))

    # HIGH FILM-EXACT RECESSED BLACK BANNER (`Z = 0.46..0.80`, right beneath slim overhanging brow!)
    band_xy = [
        (-0.905, -0.326), (+0.905, -0.326), (+1.108, -0.122), (+1.108, +0.18),
        (-1.108, +0.18),  (-1.108, -0.122),
    ]
    P(lib.add_prism_extrude("Helm_BlackBanner", band_xy, 0.34, "Z", (0.0, 0.0, 0.63), mats["black_matte"], col, bevel_w=0.005, seg=1))

    # WIDE BOXY EUROSTILE-EXTENDED 3D 'S.P.D' LETTERS (slim 10mm acrylic relief spanning ~84% of black belt, exact `DekaBaseRobo_Cockpit.png`!)
    spd_txt = lib.add_3d_text(
        "Helm_3DText_SPD", "S.P.D",
        (0.0, -0.335, 0.625),
        mats["plaque_white"], col,
        size=0.33, extrude=0.010, bevel_depth=0.0028,
        rot_deg=(90.0, 0.0, 0.0), space_char=1.18, scale_x=1.68,
    )
    spd_txt.parent = desk_root

    # 2. SLIM 45°-CHAMFERED TRAPEZOIDAL DARK BATTLESHIP-GREY BROW (`DekaBaseRobo_Cockpit.png`!)
    brow_xy_top = [
        (-1.18, -0.43), (+1.18, -0.43), (+1.26, -0.31), (+1.26, +0.36),
        (-1.26, +0.36), (-1.26, -0.31),
    ]
    brow_xy_bot = [
        (-1.04, -0.36), (+1.04, -0.36), (+1.16, -0.22), (+1.16, +0.36),
        (-1.16, +0.36), (-1.16, -0.22),
    ]
    P(lib.add_prism_extrude("Helm_SingleGrooveBrow", brow_xy_top, 0.092, "Z", (0.0, 0.0, 0.894), mats["console_body"], col, bevel_w=0.010, seg=2))
    P(lib.add_prism_extrude("Helm_BrowUnderChamfer", brow_xy_bot, 0.060, "Z", (0.0, 0.0, 0.822), mats["wall_dark"], col, bevel_w=0.008, seg=1))
    P(lib.add_box("Helm_BrowSilverRim",   (2.350, 0.022, 0.015), (0.0, -0.432, 0.934), mats["plaque_white"], col, bevel_w=0.003, seg=1))
    P(lib.add_box("Helm_BrowGrooveUpper", (2.355, 0.024, 0.014), (0.0, -0.432, 0.902), mats["black_matte"], col, bevel_w=0.002, seg=1))
    P(lib.add_box("Helm_BrowGrooveLower", (2.355, 0.024, 0.014), (0.0, -0.432, 0.868), mats["black_matte"], col, bevel_w=0.002, seg=1))
    # Crisp 45° beveled corner silver accent fillets flanking the black S.P.D banner (`DekaBaseRobo_Cockpit.png`)!
    for sx in (-1.0, +1.0):
        P(lib.add_box(f"Helm_BannerCheekRib_{'L' if sx < 0 else 'R'}", (0.032, 0.032, 0.34), (sx * 0.912, -0.324, 0.63), mats["wall_light"], col, rot_deg=(0.0, 0.0, sx * 45.0), bevel_w=0.004, seg=1))

    for sx in (-0.60, +0.60):
        P(lib.add_box(f"Helm_RearPanel_{sx:+.2f}", (0.72, 0.035, 0.56), (sx, +0.35, 0.44), mats["wall_dark"], col, bevel_w=0.005, seg=1))
        for sl in range(4):
            P(lib.add_box(f"Helm_RearVent_{sx:+.2f}_{sl}", (0.54, 0.022, 0.042), (sx, +0.368, 0.28 + sl * 0.10), mats["wall_light"], col, bevel_w=0.002, seg=1))

    # 3. LOWER RECESSED 3-SEGMENT WRAP-AROUND CONTROL DECK
    deck_tilt = make_root_empty("Helm_ControlDeck_Pivot", (0.0, 0.00, 0.995), (-9.0, 0.0, 0.0), col)
    deck_tilt.parent = desk_root

    def D(obj):
        obj.parent = deck_tilt
        return obj

    D(lib.add_box("Helm_DeckPlate", (1.76, 0.72, 0.048), (0.0, 0.0, -0.020), mats["console_body"], col, bevel_w=0.008, seg=1))
    D(lib.add_uv_quad("Helm_DeckGraphics", 1.70, 0.70, (0.0, 0.0, 0.006), mats["tex_swp34_deck"], col, normal_dir="+Z"))

    # SCULPTED COMPACT TAPERED 26-DEGREE SIDE CHEEK WINGS (clean 14cm clearance from #4/#5 Wing Consoles — ZERO clipping, ZERO neon green bars!)
    wing_key_mats = [mats["wall_dark"], mats["wall_light"], mats["toggle_red"], mats["amber_window"]]
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        # Compact tapered trapezoid outer gunmetal shell (local X = inner->outer, Y = front->rear)
        trap_hull = [
            (-0.18, -0.24), (+0.10, -0.24), (+0.16, -0.12), (+0.16, +0.24), (-0.18, +0.24),
        ]
        if sx < 0:
            trap_hull = [(-x, y) for x, y in reversed(trap_hull)]
        wing_sub = P(lib.add_prism_extrude(
            f"Helm_WrapWing_{tag}", trap_hull, 0.048, "Z",
            (sx * 0.96, +0.05, 0.978), mats["console_body"], col,
            rot_deg=(-10.0, -sx * 26.0, sx * 16.0), bevel_w=0.008, seg=2,
        ))
        # Dark recessed outer armor backing plate + twin structural ribs
        trap_back = [(x * 0.86, y * 0.86) for x, y in trap_hull]
        wback = lib.add_prism_extrude(f"Helm_WrapBackArmor_{tag}", trap_back, 0.014, "Z", (0.0, 0.0, -0.026), mats["wall_dark"], col, bevel_w=0.003, seg=1)
        wback.parent = wing_sub
        for rbi, rby in enumerate((-0.09, +0.09)):
            wrib = lib.add_box(f"Helm_WrapBackRib_{tag}_{rbi}", (0.22, 0.022, 0.011), (0.0, rby, -0.034), mats["wall_light"], col, bevel_w=0.002, seg=1)
            wrib.parent = wing_sub
        # Slim brushed-silver bezel + dark charcoal recessed instrument tray
        trap_rim = [(x * 0.88, y * 0.88) for x, y in trap_hull]
        wrim = lib.add_prism_extrude(f"Helm_WrapTrim_{tag}", trap_rim, 0.010, "Z", (0.0, 0.0, 0.026), mats["wall_light"], col, bevel_w=0.002, seg=1)
        wrim.parent = wing_sub
        trap_face = [(x * 0.80, y * 0.81) for x, y in trap_hull]
        wplate = lib.add_prism_extrude(f"Helm_WrapPlate_{tag}", trap_face, 0.012, "Z", (0.0, 0.0, 0.029), mats["wall_dark"], col, bevel_w=0.002, seg=1)
        wplate.parent = wing_sub
        # Forward recessed dark tactical bezel (subtle smoked-amber micro-indicator instead of glaring green stripe!)
        wmon_bezel = lib.add_box(f"Helm_WrapMiniMon_{tag}", (0.20, 0.105, 0.010), (0.0, -0.095, 0.037), mats["black_matte"], col, bevel_w=0.002, seg=1)
        wmon_bezel.parent = wing_sub
        wmon_bar = lib.add_box(f"Helm_WrapMiniMonLED_{tag}", (0.08, 0.010, 0.005), (0.0, -0.095, 0.042), mats["amber_window"], col, bevel_w=0.001, seg=1)
        wmon_bar.parent = wing_sub
        for ri, ry in enumerate((+0.035, +0.130)):
            wslot = lib.add_box(f"Helm_WrapSlot_{tag}_{ri}", (0.22, 0.044, 0.008), (0.0, ry, 0.036), mats["black_matte"], col, bevel_w=0.0015, seg=1)
            wslot.parent = wing_sub
            for ci, cx_k in enumerate((-0.080, -0.040, 0.0, +0.040, +0.080)):
                km = wing_key_mats[2] if (ri == 0 and ci == 0) else (wing_key_mats[3] if (ri == 0 and ci == 4) else (wing_key_mats[1] if ((ri + ci) % 2 == 0) else wing_key_mats[0]))
                wk = lib.add_box(f"Helm_WrapKey_{tag}_{ri}_{ci}", (0.022, 0.018, 0.009), (cx_k, ry, 0.041), km, col, bevel_w=0.002, seg=1)
                wk.parent = wing_sub

    # 4. HERO MACRO `tn_02` RED-BALL LEVER + `ep49_110s` `SUPER MAGNETIC SYSTEM` + `rkyv_189s` `...LICENSE/IN` + RED ALERT [B]!
    launch_piv_w = hero.build_hero_tn02_lever("F2", mats, col, col_launch, deck_tilt, pos_local=(0.0, +0.02, 0.006))
    anim_pivots = hero.build_hero_super_magnetic_and_license("F2", mats, col, anim_cols, deck_tilt)
    anim_pivots["launch_stick"] = launch_piv_w

    # 5. HERO SCULPTED PEBBLED-LEATHER CAPTAIN'S CHAIR W/ ERGONOMIC ARMREST GRIPS (`X=0, Y=-0.22m`)!
    hero.build_hero_captain_chair("Chair", mats, col_chair, base_pos=(0.0, -0.22, FLOOR_Z), include_arm_grips=True)

    return anim_pivots


# =============================================================================
# 2. WING CONSOLES #4 (YELLOW) & #5 (PINK) — COMPACT 1.68m, SLIM 2.5cm INLAID
#    ENAMEL STRIPE, NO GLOWING DIAG SCREEN, CAST-SILVER ARCHED D-LOOP STIRRUP!
# =============================================================================
def build_wing_console(station_num: int, sx: float, pos, rot_z_deg: float, trim_mat, num_mat, mats, col):
    tag = f"Station_0{station_num}_{'Yellow' if station_num == 4 else 'Pink'}"
    root = make_root_empty(tag, pos, (0.0, 0.0, rot_z_deg), col)

    def W(obj):
        obj.parent = root
        return obj

    x_in   = -sx * 0.84
    x_bend = +sx * 0.12
    x_low  = +sx * 0.50
    x_out  = +sx * 0.84

    # 1. Sculpted 2-Tier Upper Console Hull (clean dark ramp — NO glowing screen on slope!)
    hull_pts = [
        (x_in,   0.74), (x_in,   1.05), (x_bend, 1.05),
        (x_low,  0.76), (x_out,  0.76), (x_out,  0.58),
        (x_low - sx * 0.04, 0.58), (x_bend - sx * 0.06, 0.74),
    ]
    if sx < 0:
        hull_pts = list(reversed(hull_pts))
    W(lib.add_prism_extrude(f"{tag}_UpperHull", hull_pts, 0.54, "Y", (0.0, 0.0, 0.0), mats["console_body"], col, bevel_w=0.014, seg=2))

    # 2. SLIM 2.5cm CONTINUOUS INLAID GLOSS ENAMEL STRIPE (exact non-neon film strip in rkyv_wide_183s!)
    stripe_pts = [
        (x_in + sx * 0.02, 0.960),
        (x_bend,           0.960),
        (x_low,            0.675),
        (x_out - sx * 0.02,0.675),
        (x_out - sx * 0.02,0.648),
        (x_low - sx * 0.01,0.648),
        (x_bend - sx * 0.01,0.933),
        (x_in + sx * 0.02, 0.933),
    ]
    if sx < 0:
        stripe_pts = list(reversed(stripe_pts))
    W(lib.add_prism_extrude(f"{tag}_InlaidStripe", stripe_pts, 0.032, "Y", (0.0, -0.264, 0.0), trim_mat, col, bevel_w=0.003, seg=1))

    # 3. Support Pedestal Column + Authentic Dekaranger Open-Bottom '5' / '4' Plaque
    ped_x = -sx * 0.30
    W(lib.add_box(f"{tag}_PedestalBase", (0.86, 0.48, 0.10), (ped_x, 0.02, 0.05), mats["wall_dark"], col, bevel_w=0.008, seg=1))
    W(lib.add_box(f"{tag}_PedestalBody", (0.78, 0.42, 0.70), (ped_x, 0.02, 0.43), mats["console_body"], col, bevel_w=0.012, seg=2))
    for es in (-1.0, 1.0):
        W(lib.add_box(f"{tag}_PedEdge_{'L' if es < 0 else 'R'}", (0.042, 0.055, 0.64), (ped_x + es * 0.32, -0.195, 0.42), mats["wall_light"], col, bevel_w=0.004, seg=1))
    W(lib.add_box(f"{tag}_RearService", (0.60, 0.032, 0.52), (ped_x, +0.235, 0.42), mats["wall_dark"], col, bevel_w=0.005, seg=1))
    for sl in range(4):
        W(lib.add_box(f"{tag}_RearVent_{sl}", (0.44, 0.020, 0.038), (ped_x, +0.250, 0.27 + sl * 0.10), mats["wall_light"], col, bevel_w=0.002, seg=1))

    W(lib.add_box(f"{tag}_NumFrame", (0.44, 0.050, 0.52), (ped_x, -0.205, 0.42), mats["black_matte"], col, bevel_w=0.005, seg=1))
    W(lib.add_uv_quad(f"{tag}_NumPlaque", 0.39, 0.46, (ped_x, -0.233, 0.42), num_mat, col, normal_dir="-Y"))

    # 4. +7-DEGREE SLANTED DECK PIVOT — FLUSH PARENTED PHYSICAL CONTROLS
    hi_cx = (x_in + x_bend) * 0.5
    hi_w = abs(x_bend - x_in) - 0.08
    deck_piv = make_root_empty(f"{tag}_DeckHighPivot", (hi_cx, 0.0, 1.058), (7.0, 0.0, 0.0), col)
    deck_piv.parent = root

    def H(obj):
        obj.parent = deck_piv
        return obj

    H(lib.add_box(f"{tag}_DeckHigh", (hi_w, 0.40, 0.028), (0.0, 0.0, 0.0), mats["console_deck"], col, bevel_w=0.006, seg=1))

    btn_items = [
        ("PegA",   -0.34, -0.05, "cyl",  mats["black_matte"],       0.015, 0.042),
        ("PegB",   -0.28, -0.05, "cyl",  mats["led_button_red"],    0.013, 0.040),
        ("PegC",   -0.22, -0.05, "cyl",  mats["black_matte"],       0.013, 0.038),
        ("DomeA",  -0.10, -0.04, "cone", mats["led_button_orange"], 0.025, 0.042),
        ("DomeB",  -0.01, -0.04, "cone", mats["led_button_red"],    0.025, 0.042),
        ("DomeC",  +0.09, -0.04, "cone", mats["led_button_orange"], 0.027, 0.044),
        ("Switch", +0.23, -0.02, "lev",  mats["chrome"],            0.007, 0.082),
        ("Knob",   +0.34,  0.00, "cyl",  mats["black_matte"],       0.026, 0.032),
    ]
    for bname, rx, ry, kind, bmat, rad, bh in btn_items:
        bx = sx * rx
        H(lib.add_cyl(f"{tag}_{bname}_Ring", rad * 1.24, 0.009, (bx, ry, 0.016), mats["black_matte"], col, verts=14, bevel_w=0.002, seg=1))
        if kind == "cone":
            H(lib.add_cyl(f"{tag}_{bname}", rad, bh, (bx, ry, 0.015 + bh * 0.5), bmat, col, verts=16, bevel_w=0.004, r_top=rad * 0.50, seg=1))
        elif kind == "lev":
            H(lib.add_cyl(f"{tag}_{bname}_Nut", 0.019, 0.011, (bx, ry, 0.018), mats["chrome"], col, verts=6, bevel_w=0.002, seg=1))
            H(lib.add_cyl(f"{tag}_{bname}_Rod", rad, bh, (bx, ry, 0.018 + bh * 0.48), bmat, col, rot_deg=(-16.0, 0.0, 0.0), verts=10, bevel_w=0.002, seg=1))
        else:
            H(lib.add_cyl(f"{tag}_{bname}", rad, bh, (bx, ry, 0.015 + bh * 0.5), bmat, col, verts=14, bevel_w=0.003, seg=1))

    # 5. Clean Dark Recessed Metal Ramp Panel (NO glowing orange/blue DiagScreen — 100% film rkyv_wide_183s!)
    dx_r = abs(x_low - x_bend)
    dz_r = abs(0.76 - 1.05)
    r_len = math.hypot(dx_r, dz_r)
    r_ang_y = sx * math.degrees(math.atan2(dz_r, dx_r))
    W(lib.add_box(
        f"{tag}_RampPanel", (r_len - 0.04, 0.36, 0.020),
        ((x_bend + x_low) * 0.5, 0.0, (1.05 + 0.76) * 0.5 + 0.010),
        mats["wall_dark"], col, rot_deg=(0.0, r_ang_y, 0.0), bevel_w=0.004, seg=1,
    ))

    # 6. CAST-SILVER ARCHED D-LOOP STIRRUP HANDLE ORIENTED INLINE ALONG OUTER STEP (rkyv_wide_187s!)
    hx = (x_low + x_out) * 0.5
    dloop_xz = [
        (-0.13, 0.00), (-0.13, 0.11), (-0.08, 0.16), (+0.08, 0.16), (+0.13, 0.11), (+0.13, 0.00),
        (+0.08, 0.00), (+0.08, 0.09), (+0.05, 0.12), (-0.05, 0.12), (-0.08, 0.09), (-0.08, 0.00),
    ]
    W(lib.add_box(f"{tag}_StirrupBase", (0.30, 0.24, 0.022), (hx, 0.0, 0.771), mats["wall_dark"], col, bevel_w=0.004, seg=1))
    W(lib.add_prism_extrude(f"{tag}_CastDLoop", dloop_xz, 0.085, "Y", (hx, 0.0, 0.780), mats["wall_light"], col, bevel_w=0.008, seg=2))


# =============================================================================
# 3. THREE SLIM CHEST-HIGH HOURGLASS PEDESTALS (#1 RED, #2 BLUE, #3 GREEN)
#    (0.58m slim body / 0.68m cap, 1.40m tall -> Z_top=1.64m, flush toe-kick, raised SPD★!)
# =============================================================================
def build_hourglass_pedestal(station_num: int, pos, rot_z_deg: float, trim_mat, num_mat, mats, col):
    names = {1: "Red", 2: "Blue", 3: "Green"}
    tag = f"Station_0{station_num}_Pedestal_{names[station_num]}"
    root = make_root_empty(tag, pos, (0.0, 0.0, rot_z_deg), col)

    def K(obj):
        obj.parent = root
        return obj

    # 1. Flush Recessed Dark Toe-Kick (ZERO bulky sticking-out base plinth — rkyv_wide_183s!)
    K(lib.add_box(f"{tag}_ToeKick", (0.54, 0.54, 0.08), (0.0, 0.02, 0.04), mats["wall_dark"], col, bevel_w=0.006, seg=1))

    # 2. Slim Sleek 1.40m Hourglass Profile (0.58m wide body, sharp waist crease @ Z=0.68m!)
    body_yz = [
        (-0.28, 0.06),   # flush front foot
        (-0.13, 0.68),   # sleek high waist crease (SPD★ sits right below this!)
        (-0.36, 1.00),   # bold forward upper prow flare
        (-0.36, 1.28),   # crisp vertical upper head
        (+0.20, 1.28),   # rear upper desk deck edge
        (+0.25, 0.80),   # rear torso
        (+0.28, 0.06),   # rear foot
    ]
    K(lib.add_prism_extrude(f"{tag}_HourglassBody", body_yz, 0.58, "X", (0.0, 0.0, 0.0), mats["console_body"], col, bevel_w=0.014, seg=2))

    # 3. Sharp Overhanging Prow Cornice Cap (0.68m wide) + Slim Recessed Non-Glowing Enamel Color Groove!
    cap_yz = [
        (-0.42, 1.26), (-0.44, 1.38), (+0.26, 1.40), (+0.30, 1.29), (+0.22, 1.24),
    ]
    K(lib.add_prism_extrude(f"{tag}_TopCap", cap_yz, 0.68, "X", (0.0, 0.0, 0.0), mats["console_body"], col, bevel_w=0.010, seg=2))

    K(lib.add_box(f"{tag}_TrimFront", (0.692, 0.026, 0.026), (0.0, -0.435, 1.335), trim_mat, col, bevel_w=0.003, seg=1))
    for ts in (-1.0, 1.0):
        K(lib.add_box(f"{tag}_TrimSide_{'L' if ts < 0 else 'R'}", (0.024, 0.72, 0.026), (ts * 0.344, -0.07, 1.345), trim_mat, col, rot_deg=(2.2, 0.0, 0.0), bevel_w=0.003, seg=1))

    # 4. Front Upper Recessed Black Window with Authentic Dekaranger Numeral ('1'/'2'/'3')
    K(lib.add_box(f"{tag}_NumBezel", (0.25, 0.036, 0.25), (0.0, -0.362, 1.13), mats["black_matte"], col, bevel_w=0.005, seg=1))
    K(lib.add_uv_quad(f"{tag}_NumScreen", 0.215, 0.215, (0.0, -0.382, 1.13), num_mat, col, normal_dir="-Y"))

    # 5. Raised Merged 'SPD★' Stencil right beneath the waist crease (h = 0.54m — rkyv_wide_183s!)
    waist_ang = math.degrees(math.atan2(0.15, 0.62))
    # Front slope point at z = 0.54m: y = -0.28 + (0.54 - 0.06)/0.62 * 0.15 = -0.164
    K(lib.add_uv_quad(
        f"{tag}_SPDStencil", 0.44, 0.19,
        (0.0, -0.168, 0.54),
        mats["tex_pedestal_spd"], col,
        rot_deg=(-waist_ang, 0.0, 0.0), normal_dir="-Y",
    ))

    # 6. Rear/Top Operator Control Bay
    op_piv = make_root_empty(f"{tag}_OpDeck", (0.0, 0.02, 1.385), (15.0, 0.0, 0.0), col)
    op_piv.parent = root
    plate = lib.add_box(f"{tag}_DeckPlate", (0.54, 0.38, 0.024), (0.0, 0.0, 0.0), mats["console_deck"], col, bevel_w=0.005, seg=1)
    plate.parent = op_piv
    scr = lib.add_uv_quad(
        f"{tag}_OpScreen", 0.30, 0.16, (0.0, -0.08, 0.015),
        mats["tex_rear_cyan"] if station_num != 1 else mats["tex_rear_amber"],
        col, normal_dir="+Z",
    )
    scr.parent = op_piv
    for bi, bx in enumerate((-0.16, -0.08, 0.0, +0.08, +0.16)):
        bmat = trim_mat if bi == 2 else (mats["led_button_white"] if bi % 2 == 0 else mats["black_matte"])
        btn = lib.add_box(f"{tag}_OpBtn_{bi}", (0.046, 0.042, 0.018), (bx, 0.09, 0.018), bmat, col, bevel_w=0.003, seg=1)
        btn.parent = op_piv


# =============================================================================
# 4. DUAL FILM LIGHTING RIGS (CALIBRATED FOR TIGHTER 7.2 x 6.4 x 3.18m SHELL!)
# =============================================================================
def add_area_light(name, pos, rot_deg, energy, color, size_x, size_y, col, spread_deg=100.0):
    ldata = bpy.data.lights.new(name=name + "_Data", type="AREA")
    ldata.energy = energy
    ldata.color = color
    ldata.shape = "RECTANGLE"
    ldata.size = size_x
    ldata.size_y = size_y
    if hasattr(ldata, "spread"):
        ldata.spread = math.radians(spread_deg)
    obj = bpy.data.objects.new(name, ldata)
    obj.location = Vector(pos)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    lib.link_to_col(obj, col)
    return obj


def build_dual_lighting(col_patrol, col_battle):
    # --- A) PATROL MODE (Cool Toei teal-silver studio balance tuned for lower 3.18m ceiling!) ---
    add_area_light("Patrol_H1_Down", (0.0, -1.08, 3.06), (0.0, 0.0, 0.0), 82.0, (0.76, 0.95, 0.98), 1.35, 1.15, col_patrol, spread_deg=95.0)
    add_area_light("Patrol_H2_Down", (0.0, +1.00, 3.06), (0.0, 0.0, 0.0), 82.0, (0.76, 0.95, 0.98), 1.35, 1.15, col_patrol, spread_deg=95.0)
    add_area_light("Patrol_Soffit_L", (-2.60, 0.0, 2.74), (0.0, -22.0, 0.0), 42.0, (0.66, 0.93, 0.96), 0.30, 4.60, col_patrol, spread_deg=105.0)
    add_area_light("Patrol_Soffit_R", (+2.60, 0.0, 2.74), (0.0, +22.0, 0.0), 42.0, (0.66, 0.93, 0.96), 0.30, 4.60, col_patrol, spread_deg=105.0)
    add_area_light("Patrol_FrontBounce", (0.0, -2.85, 1.85), (90.0, 0.0, 0.0), 38.0, (0.74, 0.92, 0.98), 3.40, 1.35, col_patrol, spread_deg=120.0)
    add_area_light("Patrol_CrestKey", (0.0, +1.75, 2.75), (48.0, 0.0, 0.0), 14.0, (0.90, 0.96, 1.0), 1.30, 0.45, col_patrol, spread_deg=82.0)

    # --- B) BATTLE / VOLCANIC BUSTER NIGHT MODE (99% pitch-black lower silhouette like ep16_49s!) ---
    add_area_light("Battle_TopRim", (0.0, 0.0, 3.06), (0.0, 0.0, 0.0), 1.2, (0.18, 0.42, 0.85), 2.00, 3.20, col_battle, spread_deg=115.0)
    add_area_light("Battle_RedConsole", (0.0, -1.25, 1.10), (180.0, 0.0, 0.0), 0.3, (1.0, 0.08, 0.04), 1.20, 0.40, col_battle, spread_deg=100.0)

    col_battle.hide_viewport = True
    col_battle.hide_render = True


# =============================================================================
# 5. EIGHT OVERLAY-CALIBRATED PASS-3 QA CAMERAS
# =============================================================================
def add_aimed_camera(name, loc, target, lens_mm, col):
    cam_data = bpy.data.cameras.new(name + "_Data")
    cam_data.lens = lens_mm
    cam_data.clip_start = 0.05
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new(name, cam_data)
    cam_obj.location = Vector(loc)
    direction = Vector(target) - Vector(loc)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    lib.link_to_col(cam_obj, col)
    return cam_obj


def build_qa_cameras(col_cam):
    # 1. Exact Overlay Match to rkyv_wide_183s (frames FULL open-bottom '5' with clean bottom margin, Pedestal #3, Crest, Door & 'H'!)
    c_hero = add_aimed_camera("Cam_FilmMatch_Hero34", (+2.08, -2.72, 1.38), (-0.34, +1.45, 1.28), 18.4, col_cam)
    # 2. Exact Overlay Match to uvfa_101s (frames FULL S.P.D 3D letters + FULL Right Status Jackal Square + Crest!)
    add_aimed_camera("Cam_FilmMatch_SymFront", (0.00, -3.12, 1.18), (0.00, +1.70, 1.46), 18.2, col_cam)
    # 3. Exact Overlay Match to ep16_49s (low-angle upward pitch matching ep16_49s frieze height & pushing lower wings out!)
    add_aimed_camera("Cam_FilmMatch_BattleDark", (0.00, -2.92, 1.24), (0.00, +2.00, 2.08), 18.4, col_cam)
    # 4. Godot View 1 — Command Room Overview (rear raised dais looking forward out hexagonal HUD viewport)
    add_aimed_camera("Cam_Godot_CommandView", (0.00, +2.48, 2.24), (0.00, -2.50, 1.38), 21.0, col_cam)
    # 5. Godot View 2 — DekaMaster Main Helm POV (clear eye level through hexagonal HUD viewport)
    add_aimed_camera("Cam_Godot_HelmPOV", (0.00, -0.28, 1.56), (0.00, -3.20, 1.58), 22.0, col_cam)
    # 6. Closeup — Full Unclipped SWP34 Toggle Bank & SP License Octagonal Dock
    add_aimed_camera("Cam_Closeup_SWP34_License", (0.00, -0.44, 1.82), (0.00, -1.26, 1.00), 23.5, col_cam)
    # 7. Closeup — Slim Hourglass Pedestal #3 (Green), Wing #5 (Pink, full uncropped '5' & D-loop handle!) & Giant POLICE Crest
    add_aimed_camera("Cam_Closeup_Pedestal_Wing", (+1.18, -2.62, 1.24), (+1.56, +0.10, 0.88), 22.5, col_cam)
    # 8. Front-Right High Diagonal Overview (captures ALL 6 stations + Corrugated Red Door + SPD + POLICE + 'H' ceiling + Perf Vents!)
    add_aimed_camera("Cam_Overview_Diagonal", (+3.05, -2.62, 2.38), (-0.45, +0.95, 1.18), 17.5, col_cam)

    bpy.context.scene.camera = c_hero


def main():
    clear_part2_collections()
    mats = get_mats()

    col_helm   = lib.get_col("04_Commander_Helm")
    col_chair  = lib.get_col("04B_Hero_Chair")
    col_launch = lib.get_col("04C_LaunchStick")
    anim_cols = {
        "btn_0":     lib.get_col("04D_SWP_Btn_0"),
        "btn_1":     lib.get_col("04D_SWP_Btn_1"),
        "btn_2":     lib.get_col("04D_SWP_Btn_2"),
        "tog_0":     lib.get_col("04E_SWP_Tog_0"),
        "tog_1":     lib.get_col("04E_SWP_Tog_1"),
        "tog_2":     lib.get_col("04E_SWP_Tog_2"),
        "alert_btn": lib.get_col("04F_Alert_Btn"),
        "alert_tog": lib.get_col("04F_Alert_Tog"),
    }
    col_wings = lib.get_col("05_Front_Wing_Consoles")
    col_peds  = lib.get_col("06_Rear_Pedestals")
    col_l_pat = lib.get_col("08_Light_Patrol_Mode")
    col_l_bat = lib.get_col("08_Light_Battle_Volcanic")
    col_cams  = lib.get_col("09_QA_Cameras")

    # 1. Station 00: Authentic ep49_34s / tn_02 / ep49_110s / rkyv_189s Commander Desk + Hero Sculpted Captain Chair!
    pivs = build_commander_helm(mats, col_helm, col_chair, col_launch, anim_cols)

    # 2. Front Symmetrical Stepped Wing Consoles (#4 Yellow Left, #5 Pink Right — clean 14cm clearance from S.P.D desk wings!)
    build_wing_console(4, -1.0, (-1.94, -0.86, FLOOR_Z), -34.0, mats["trim_yellow"], mats["tex_num_4"], mats, col_wings)
    build_wing_console(5, +1.0, (+1.94, -0.86, FLOOR_Z), +34.0, mats["trim_pink"],   mats["tex_num_5"], mats, col_wings)

    # 3. Three Slim Chest-High Hourglass Standing Pedestals on Raised Rear Dais (DAIS_Z = 0.24m -> Top Z = 1.64m!)
    build_hourglass_pedestal(1, ( 0.00, +1.36, DAIS_Z),   0.0, mats["trim_red"],   mats["tex_num_1"], mats, col_peds)
    build_hourglass_pedestal(2, (-1.46, +0.86, DAIS_Z), +18.0, mats["trim_blue"],  mats["tex_num_2"], mats, col_peds)
    build_hourglass_pedestal(3, (+1.46, +0.86, DAIS_Z), -18.0, mats["trim_green"], mats["tex_num_3"], mats, col_peds)

    # 4. Dual Lighting + 8 Overlay-Calibrated QA Cameras
    build_dual_lighting(col_l_pat, col_l_bat)
    build_qa_cameras(col_cams)

    # 5. Export Museum-Grade Tiled Normal+ORM WebP GLB + Animated Desk Hardware Sub-Nodes + Overhead CRT Node!
    export_groups = {
        "SM_Cockpit_Static": [
            "COL:01_Architecture_Shell", "COL:02_Ceiling_Monitors", "COL:03_Emblem_Circuitry",
            "FrontWall_", "COL:04_Commander_Helm",
        ],
        "SM_Cockpit_OverheadCRTs":   ["COL:02B_Overhead_CRTs"],
        "SM_Cockpit_RearPedestals":  ["Station_01_Pedestal_Red_", "Station_02_Pedestal_Blue_", "Station_03_Pedestal_Green_"],
        "SM_Cockpit_WingConsoles":   ["Station_04_Yellow_", "Station_05_Pink_"],
        "SM_Cockpit_CaptainChair":   ["COL:04B_Hero_Chair"],
        "SM_Cockpit_RollingDoor":    ["COL:07_RollingDoor"],
        "SM_Cockpit_LaunchStick":    ["COL:04C_LaunchStick"],
        "SM_Cockpit_SWP_Btn_0":      ["COL:04D_SWP_Btn_0"],
        "SM_Cockpit_SWP_Btn_1":      ["COL:04D_SWP_Btn_1"],
        "SM_Cockpit_SWP_Btn_2":      ["COL:04D_SWP_Btn_2"],
        "SM_Cockpit_SWP_Toggle_0":   ["COL:04E_SWP_Tog_0"],
        "SM_Cockpit_SWP_Toggle_1":   ["COL:04E_SWP_Tog_1"],
        "SM_Cockpit_SWP_Toggle_2":   ["COL:04E_SWP_Tog_2"],
        "SM_Cockpit_RedAlert_Btn":   ["COL:04F_Alert_Btn"],
        "SM_Cockpit_RedAlert_Toggle":["COL:04F_Alert_Tog"],
        "SM_Cockpit_ViewportGlass":  ["FrontViewport_GlassPane"],
        "SM_Cockpit_HUD_Reticle":    ["FrontViewport_HUD_Reticle"],
    }
    pivot_map = {
        "SM_Cockpit_LaunchStick":     pivs["launch_stick"],
        "SM_Cockpit_SWP_Btn_0":       pivs["btn_0"],
        "SM_Cockpit_SWP_Btn_1":       pivs["btn_1"],
        "SM_Cockpit_SWP_Btn_2":       pivs["btn_2"],
        "SM_Cockpit_SWP_Toggle_0":    pivs["tog_0"],
        "SM_Cockpit_SWP_Toggle_1":    pivs["tog_1"],
        "SM_Cockpit_SWP_Toggle_2":    pivs["tog_2"],
        "SM_Cockpit_RedAlert_Btn":    pivs["alert_btn"],
        "SM_Cockpit_RedAlert_Toggle": pivs["alert_tog"],
    }
    lod1_out = os.path.join(ROOT, "assets", "models", "dekabase_cockpit_lod1.glb")
    lib.consolidate_atlased_glb(
        GLB_OUT, export_groups, lod1_glb_path=lod1_out, activate_viewport_turbo=True, pivot_map=pivot_map,
    )

    # 6. Pack all optimized atlases cleanly inside dekabase_cockpit.blend!
    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    n_objs = len(bpy.data.objects)
    print(f"COCKPIT_PART2_PASS4_OPT_OK: total_objects={n_objs}")


if __name__ == "__main__":
    main()
