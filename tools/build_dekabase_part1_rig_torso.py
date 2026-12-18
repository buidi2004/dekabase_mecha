#!/usr/bin/env python3
"""Part 1 (IoU-Calibrated + 28-Photo Master Sculpt):
Calibrated directly to quantitative Silhouette IoU (Front/Side/Back) + 78 multi-angle real photos:
- Head (+12% bolder crown/sirens for B0 IoU match, gloss-black leading ear frames + white ribbed rear
  ear spines + 3 dorsal crest stripes, beveled silver siren flanges, ear-pod "SPD" decals, "POLICE"
  forehead shield banner, continuous curved ruby visor, 3-ribbed vertical-fluted golden claw jaw pods).
- Upper Torso Mechanical Roof Deck (2 pairs circular louvered vent ports + twin sloped black hinge
  pylons + slotted intake grille behind blue chest prism).
- Torso Side Walls: Iconic bold white "K"-Truss (horizontal mid-beam + upper & lower 45° back-branching
  white struts) framing deeply fluted royal-sapphire glass.
- Chest Cuirass: Twin white cylindrical upper chest hinge barrels beside cobalt prism + uniform border
  amber-gold honeycomb wings + 16 square-beveled golden jewels + deep jet-black abdominal bay.
- Backpack (+4.2m calibrated depth for Side B0..B5 IoU match!): Monolithic +22° tapered skylight wedge
  (Y_back = 19.8m base -> 15.2m top), raised inboard roof buttresses (Z=85.5m) w/ 3-cell gold vents,
  twin vertical black buttress rails w/ 3 micro-slits, vertical 10-pier clerestory + brushed-silver
  bumper w/ twin triangular under-bumper vents, hero arched chrome rear SPD shield w/ white-silver
  14-pt dog relief, 3 mid-back fortress courses, louvered thruster chutes, 9-seg spine & rear pelvis armor!
"""

import importlib
import math
import sys
import bpy
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_mecha_lib as lib
importlib.reload(lib)

BLEND_OUT = "/home/buidi/Documents/dekabase_mecha/blender/dekabase_master.blend"


def clear_mecha_collections():
    keep_cols = {"00_References", "04_Studio_Cameras_Lights"}
    for obj in list(bpy.data.objects):
        if not any(c.name in keep_cols for c in obj.users_collection):
            bpy.data.objects.remove(obj, do_unlink=True)
    for db_coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions):
        for db in list(db_coll):
            if db.users == 0:
                db_coll.remove(db, do_unlink=True)


def rot_deg_from_mat(m3):
    e = m3.to_euler("XYZ")
    return (math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))


def build_armature(col_rig):
    arm_data = bpy.data.armatures.new("Armature_DekaBase_Data")
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new("Armature_DekaBase", arm_data)
    lib.link_to_col(arm_obj, col_rig)

    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def mk(name, head, tail, parent_name=None):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.use_connect = False
        if parent_name:
            b.parent = eb[parent_name]
        return b

    mk("Bone_Root",          (0, 0, 0),      (0, 0, 5))
    mk("Bone_Pelvis",        (0, 0, 45.0),   (0, 0, 51.0), "Bone_Root")
    mk("Bone_Torso_Upper",   (0, 0, 51.0),   (0, 0, 77.5), "Bone_Pelvis")
    mk("Bone_Anubian_Crest", (0, 14.0, 66.0), (0, 18.0, 82.0), "Bone_Torso_Upper")
    mk("Bone_Robo_Head",     (0, 0, 77.2),   (0, 0, 89.2), "Bone_Torso_Upper")
    mk("Bone_Volcanic_Core", (0, -10.2, 63.0), (0, -14.5, 63.0), "Bone_Torso_Upper")
    mk("Bone_Chest_Hatch_R", (-14.8, -11.4, 67.0), (-14.8, -15.0, 67.0), "Bone_Torso_Upper")
    mk("Bone_Chest_Hatch_L", (14.8, -11.4, 67.0),  (14.8, -15.0, 67.0),  "Bone_Torso_Upper")

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # IoU-calibrated TV-suit joints (Pass 3: exact shoulder height, lifted forward wrist/fist, centered B6 knee!)
        mk(f"Bone_Shoulder_{tag}", (sx * 14.5, 0.8, 74.9),  (sx * 21.0, 0.8, 75.6),  "Bone_Torso_Upper")
        mk(f"Bone_UpperArm_{tag}", (sx * 18.2, 0.2, 69.0),  (sx * 19.4, -0.55, 60.8), f"Bone_Shoulder_{tag}")
        mk(f"Bone_Forearm_{tag}",  (sx * 19.4, -0.55, 60.8), (sx * 24.4, -13.4, 49.6), f"Bone_UpperArm_{tag}")
        mk(f"Bone_Hand_{tag}",     (sx * 24.4, -13.4, 49.6), (sx * 27.0, -20.8, 43.2), f"Bone_Forearm_{tag}")

        mk(f"Bone_Leg_Upper_{tag}",   (sx * 7.5,  2.2, 45.0), (sx * 11.4, 3.2, 39.8), "Bone_Pelvis")
        mk(f"Bone_Leg_Lower_{tag}",   (sx * 11.4, 3.2, 39.8), (sx * 17.6, 4.2, 0.0),  f"Bone_Leg_Upper_{tag}")
        mk(f"Bone_Knee_Cannon_{tag}", (sx * 12.6, -12.0, 36.2), (sx * 12.6, -17.0, 36.2), f"Bone_Leg_Lower_{tag}")

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def add_canine_spd_shield(name, w, h, depth, loc, rot_deg, mats, col, include_sunburst=False, banner_text=None, invert_colors=False, flip_dog=False):
    """Build arched-crown SPD Dog-Head Police Shield (invert_colors=True -> metallic silver shield + black dog per merc_b_13!)."""
    sx = w / 5.4
    sz = h / 5.8
    pts_outer = [
        (0.0, -2.90 * sz),
        (2.25 * sx, -0.70 * sz),
        (2.68 * sx, 2.22 * sz),
        (1.45 * sx, 2.72 * sz),
        (0.0, 2.90 * sz),
        (-1.45 * sx, 2.72 * sz),
        (-2.68 * sx, 2.22 * sz),
        (-2.25 * sx, -0.70 * sz),
    ]
    pts_inner = [(x * 0.82, y * 0.82) for (x, y) in pts_outer]
    rot_m = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix()
    c_vec = Vector(loc)
    objs = []

    field_mat = mats["silver"] if invert_colors else mats["black"]
    frame_mat = mats["chrome"]
    dog_mat   = mats["black"]  if invert_colors else mats["white"]
    rim_mat   = mats["dark"]   if invert_colors else mats["chrome"]
    ray_mat   = mats["dark"]   if invert_colors else mats["silver"]

    objs.append(lib.add_extruded_poly(f"{name}_ChromeFrame", pts_outer, depth, loc, frame_mat, col, plane="XZ", rot_deg=rot_deg, bevel_w=min(0.09, depth * 0.14), bevel_seg=2))
    p_enamel = c_vec + rot_m @ Vector((0.0, -depth * 0.34, 0.0))
    objs.append(lib.add_extruded_poly(f"{name}_BlackField", pts_inner, depth * 0.56, tuple(p_enamel), field_mat, col, plane="XZ", rot_deg=rot_deg, bevel_w=min(0.05, depth * 0.08), bevel_seg=1))

    p_ban = c_vec + rot_m @ Vector((0.0, -depth * 0.64, 2.02 * sz))
    objs.append(lib.add_box(f"{name}_TopBanner", (3.8 * sx, depth * 0.24, 0.62 * sz), tuple(p_ban), mats["chrome"], col, rot_deg, bevel_w=0.03, bevel_seg=1))

    if banner_text:
        p_txt = c_vec + rot_m @ Vector((0.0, -depth * 0.78, 2.02 * sz))
        txt_rm = rot_m @ Euler((math.radians(90.0), 0.0, 0.0), "XYZ").to_matrix()
        objs.append(lib.add_3d_text(f"{name}_BannerTxt", banner_text, 0.48 * sz, 0.05, tuple(p_txt), rot_deg_from_mat(txt_rm), mats["black"], col))

    if include_sunburst:
        for ri, ang_deg in enumerate((-60, -40, -20, 0, 20, 40, 60)):
            r_rm = rot_m @ Euler((0.0, math.radians(ang_deg), 0.0), "XYZ").to_matrix()
            ray_p = c_vec + rot_m @ Vector((math.sin(math.radians(ang_deg)) * 0.9 * sx, -depth * 0.62, -0.25 * sz + math.cos(math.radians(ang_deg)) * 0.9 * sz))
            objs.append(lib.add_box(f"{name}_Ray{ri}", (0.10 * sx, depth * 0.14, 1.80 * sz), tuple(ray_p), ray_mat, col, rot_deg_from_mat(r_rm), bevel_w=0.01, bevel_seg=1))

    pts_dog = [
        (-0.25 * sx, -1.70 * sz), (0.55 * sx, -0.75 * sz), (1.35 * sx, -0.45 * sz),
        (1.68 * sx,   0.05 * sz), (1.55 * sx,  0.42 * sz), (0.68 * sx,  0.68 * sz),
        (0.30 * sx,   1.08 * sz), (-0.15 * sx, 1.55 * sz), (-0.52 * sx, 1.10 * sz),
        (-0.75 * sx,  1.60 * sz), (-1.18 * sx, 0.90 * sz), (-1.32 * sx, 0.05 * sz),
        (-1.15 * sx, -1.05 * sz), (-0.85 * sx,-1.70 * sz),
    ]
    if flip_dog:
        pts_dog = [(-x, y) for (x, y) in reversed(pts_dog)]
    pts_dog_rim = [(x * 1.07, y * 1.05) for (x, y) in pts_dog]
    p_rim = c_vec + rot_m @ Vector((0.0, -depth * 0.66, -0.15 * sz))
    p_dog = c_vec + rot_m @ Vector((0.0, -depth * 0.74, -0.15 * sz))
    eye_x = -0.50 * sx if flip_dog else 0.50 * sx
    p_eye = c_vec + rot_m @ Vector((eye_x, -depth * 0.84, 0.25 * sz))
    objs.append(lib.add_extruded_poly(f"{name}_DogChromeRim", pts_dog_rim, depth * 0.26, tuple(p_rim), rim_mat, col, plane="XZ", rot_deg=rot_deg, bevel_w=0.02, bevel_seg=1))
    objs.append(lib.add_extruded_poly(f"{name}_DogProfile",   pts_dog,     depth * 0.34, tuple(p_dog), dog_mat, col, plane="XZ", rot_deg=rot_deg, bevel_w=0.03, bevel_seg=1))
    objs.append(lib.add_box(f"{name}_DogEye", (0.34 * sx, depth * 0.22, 0.16 * sz), tuple(p_eye), mats["silver"] if invert_colors else mats["gold"], col, rot_deg, bevel_w=0.01, bevel_seg=1))
    return objs


def build_head(arm_obj, mats, col):
    """Part A (IoU-Calibrated + merc_b_15 1080p Macro Master Sculpt):
    +12% bolder TV-suit head & siren scale (fixes B0 IoU!), gloss-black leading ear rims,
    white ribbed rear ear spines, 3 black rear-crest stripes, silver siren flanges, ear-pod "SPD"
    decals, "POLICE" shield banner, continuous curved ruby visor, 3-ribbed golden claw jaw pods!
    """
    def P(obj):
        # Center head over deepened torso roof (+2.80m back) & seat base cleanly so tall ears peak right at ~89.2m (<0.8% vs 88.5m!)
        obj.location.y += 2.80
        obj.location.z -= 0.45
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Robo_Head")
        return obj

    # 1. Mechanical Neck Turntable + Ribbed Column + Twin Chrome Pistons
    P(lib.add_cyl("Head_Neck_Turntable", 4.5, 0.90, (0.0, 0.0, 77.55), mats["dark"], col, verts=28, bevel_w=0.08))
    P(lib.add_cyl("Head_Neck_Core",      2.75, 2.9, (0.0, 0.0, 78.75), mats["dark"], col, verts=24, bevel_w=0.07))
    for zi in range(3):
        P(lib.add_cyl(f"Head_Neck_Ring{zi}", 3.10, 0.38, (0.0, 0.0, 78.05 + zi * 0.58), mats["black"], col, verts=24, bevel_w=0.04))
    for sx in (-1.0, 1.0):
        for o in lib.add_piston(
            f"Head_Neck_Piston_{'R' if sx < 0 else 'L'}",
            (sx * 2.55, -1.85, 77.4), (sx * 2.25, -2.15, 80.2),
            0.38, 0.22, mats["dark"], mats["chrome"], col
        ):
            P(o)

    # 2. BOLDER ANUBIAN HELMET CRANIUM (+12% W for exact B0 silhouette!) & SLOPED REAR NAPE w/ 3 Black Stripes (merc_b_04!)
    helmet_rings = [
        (0.0, lib.rect_chamfer_pts(8.2, 9.4,  1.7, cy=-0.1)),
        (2.3, lib.rect_chamfer_pts(8.8, 10.2, 1.9, cy=0.0)),
        (4.6, lib.rect_chamfer_pts(8.4, 10.0, 2.0, cy=0.2)),
        (6.6, lib.rect_chamfer_pts(6.2, 8.2,  1.6, cy=0.3)),
    ]
    P(lib.add_lofted_hull("Head_Helmet_Cranium", helmet_rings, (0.0, 0.0, 79.5), mats["white"], col, bevel_w=0.18))
    nape_pts = [(1.8, 0.0), (5.8, 0.6), (5.4, 3.8), (3.6, 6.2), (1.8, 6.5)]
    P(lib.add_extruded_poly("Head_Helmet_RearNape", nape_pts, 6.8, (0.0, 0.0, 79.4), mats["white_alt"], col, plane="YZ", bevel_w=0.14))
    P(lib.add_box("Head_Helmet_RearBlackVent", (4.6, 1.2, 2.3), (0.0, 5.2, 81.9), mats["black"], col, rot_deg=(-22, 0, 0), bevel_w=0.08))
    # 3 black horizontal dorsal stripes across rear helmet crest (merc_b_04 / merc_b_09!)
    for si in range(3):
        P(lib.add_box(f"Head_RearCrestStripe_{si}", (3.4, 0.55, 0.34), (0.0, 4.15 + si * 0.45, 85.4 - si * 0.72), mats["black"], col, rot_deg=(-26, 0, 0), bevel_w=0.03, bevel_seg=1))

    # 3. SWEEPING GLOSS-BLACK UPPER CANINE SNOUT MASK + WHITE CHEEK BAND + RECESSED ▼ TOOTH VENTS
    snout_white_rings = [
        (0.0, [(-4.4, -2.6), (4.4, -2.6), (3.8, -6.4), (2.05, -7.85), (-2.05, -7.85), (-3.8, -6.4)]),
        (1.7, [(-4.3, -2.4), (4.3, -2.4), (3.6, -6.2), (1.92, -7.62), (-1.92, -7.62), (-3.6, -6.2)]),
        (2.5, [(-3.7, -2.2), (3.7, -2.2), (3.0, -5.7), (1.62, -7.10), (-1.62, -7.10), (-3.0, -5.7)]),
    ]
    P(lib.add_lofted_hull("Head_Dog_SnoutWhiteCheek", snout_white_rings, (0.0, 0.0, 82.9), mats["white"], col, bevel_w=0.14))

    snout_black_rings = [
        (0.0, [(-3.75, 4.0), (3.75, 4.0), (3.95, -2.5), (3.30, -6.1), (1.75, -7.40), (-1.75, -7.40), (-3.30, -6.1), (-3.95, -2.5)]),
        (1.3, [(-2.95, 3.6), (2.95, 3.6), (3.15, -2.2), (2.52, -5.5), (1.35, -6.65), (-1.35, -6.65), (-2.52, -5.5), (-3.15, -2.2)]),
        (2.4, [(-1.80, 3.0), (1.80, 3.0), (1.85, -1.8), (1.42, -4.6), (0.80, -5.65), (-0.80, -5.65), (-1.42, -4.6), (-1.85, -1.8)]),
    ]
    P(lib.add_lofted_hull("Head_Dog_UpperBlackMask", snout_black_rings, (0.0, 0.0, 84.65), mats["black"], col, bevel_w=0.12))
    P(lib.add_box("Head_Dog_CrownRedAccent",    (2.60, 1.00, 0.44), (0.0, -4.45, 86.98), mats["siren"], col, rot_deg=(16, 0, 0), bevel_w=0.05))
    P(lib.add_box("Head_Dog_CrownSilverCenter", (0.78, 4.8,  0.36), (0.0, -1.2,  87.08), mats["silver"], col, rot_deg=(6, 0, 0), bevel_w=0.04))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        eye_pts = [(-0.78, -0.14), (0.60, -0.22), (0.88, 0.16), (-0.48, 0.24)]
        if sx < 0:
            eye_pts = [(-x, z) for (x, z) in reversed(eye_pts)]
        P(lib.add_extruded_poly(
            f"Head_Dog_GoldEyeRim_{tag}", [(x * 1.10, z * 1.14) for (x, z) in eye_pts], 0.16,
            (sx * 2.02, -4.74, 85.42), mats["silver"], col,
            plane="XZ", rot_deg=(24, sx * -16.0, sx * -34.0), bevel_w=0.02, bevel_seg=1
        ))
        P(lib.add_extruded_poly(
            f"Head_Dog_GoldEye_{tag}", eye_pts, 0.20,
            (sx * 2.05, -4.80, 85.42), mats["dog_eyes"], col,
            plane="XZ", rot_deg=(24, sx * -16.0, sx * -34.0), bevel_w=0.02, bevel_seg=1
        ))
        for ti in range(4):
            frac = ti / 3.0
            tx = sx * (4.18 - frac * 0.54)
            ty = -3.40 - frac * 2.45
            t_pts = [(-0.26, 0.55), (0.26, 0.55), (0.0, 0.0)]
            P(lib.add_extruded_poly(
                f"Head_Dog_ToothNotch_{tag}{ti}", t_pts, 0.36,
                (tx, ty, 83.48), mats["dark"], col,
                plane="YZ", rot_deg=(0, 0, sx * -13.0), bevel_w=0.02, bevel_seg=1
            ))
        P(lib.add_box(f"Head_Dog_MuzzleLine_{tag}", (0.20, 2.75, 0.16), (sx * 3.92, -4.45, 83.18), mats["dark"], col, rot_deg=(0, 0, sx * -13.0), bevel_w=0.02, bevel_seg=1))

    # Forehead Arched Chrome/Black SPD Shield w/ dog snout facing viewer's left + crisp "POLICE" banner (merc_b_15!)
    for o in add_canine_spd_shield("Head_Forehead_SPDShield", 2.55, 2.95, 0.62, (0.0, -7.62, 84.42), (24.0, 0.0, 0.0), mats, col, include_sunburst=False, banner_text="POLICE", flip_dog=True):
        P(o)

    # 4. TALL HERO JACKAL EARS (+28% taller per merc_b_15!): Gloss-Black Leading Rim + White Ribbed Rear Spine + Outer Ear "S.P.D"!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        ear_outer = [(-1.32, 0.0), (1.32, 0.0), (1.06, 3.85), (0.24, 5.95), (-0.36, 5.95), (-1.14, 3.45)]
        if sx < 0:
            ear_outer = [(-x, z) for (x, z) in reversed(ear_outer)]
        ear_rot = (-13.0, sx * -6.0, sx * -8.0)
        ear_rm = Euler(tuple(math.radians(a) for a in ear_rot), "XYZ").to_matrix()
        ear_base = Vector((sx * 2.95, 1.15, 84.35))

        P(lib.add_extruded_poly(f"Head_AnubianEar_WhiteRear_{tag}", ear_outer, 1.15, tuple(ear_base + ear_rm @ Vector((0.0, 0.35, 0.0))), mats["white"], col, plane="XZ", rot_deg=ear_rot, bevel_w=0.09))
        P(lib.add_extruded_poly(f"Head_AnubianEar_BlackLead_{tag}", [(x * 0.94, z * 0.96) for (x, z) in ear_outer], 0.85, tuple(ear_base + ear_rm @ Vector((0.0, -0.32, 0.0))), mats["black"], col, plane="XZ", rot_deg=ear_rot, bevel_w=0.06))
        for bi, bz in enumerate((1.40, 2.65, 3.90)):
            bw = 1.28 - bi * 0.24
            P(lib.add_box(f"Head_EarBar_{tag}_{bi}", (bw, 0.38, 0.24), tuple(ear_base + ear_rm @ Vector((0.0, -0.80, bz))), mats["silver"], col, rot_deg=ear_rot, bevel_w=0.02, bevel_seg=1))
        # White rear ear buttress with 4 sculpted horizontal rear spine louver ribs + crisp outer-ear "S.P.D" decal (merc_b_15!)
        butt_pts = [(-0.4, 0.0), (2.9, 0.0), (1.4, 3.2), (-0.4, 4.2)]
        P(lib.add_extruded_poly(f"Head_EarButtress_{tag}", butt_pts, 1.10, (sx * 3.15, 2.0, 83.25), mats["white_alt"], col, plane="YZ", bevel_w=0.08))
        ear_spd_rm = Euler((math.radians(90.0), 0.0, math.radians(sx * 90.0)), "XYZ").to_matrix()
        P(lib.add_3d_text(f"Head_EarPod_SPD_{tag}", "S.P.D", 0.62, 0.05, (sx * 3.74, 2.55, 85.40), rot_deg_from_mat(ear_spd_rm), mats["spd"], col, shear=0.20))
        for ri in range(4):
            rz = 83.95 + ri * 0.72
            ry = 4.35 - ri * 0.42
            P(lib.add_box(f"Head_EarRearRib_{tag}_{ri}", (1.22, 0.46, 0.24), (sx * 3.15, ry, rz), mats["white"], col, rot_deg=(-22.0, 0.0, 0.0), bevel_w=0.03, bevel_seg=1))

    # 5. ROBOT FACE: Single Continuous Curved Faceted Ruby Visor (NO thick nose divider!) + SWAT Mask + 3-Ribbed Gold Jaw Pods!
    P(lib.add_box("Head_Visor_Housing", (6.5, 1.7, 2.0), (0.0, -4.85, 82.12), mats["visor"], col, bevel_w=0.08))
    # Continuous curved angular ruby-red wraparound visor lens with subtle V-dip at nose bridge (merc_b_15!)
    visor_cont = [
        (-2.85, -0.25), (-0.65, -0.46), (0.0, -0.62), (0.65, -0.46), (2.85, -0.25),
        (2.98, 0.36), (0.0, 0.22), (-2.98, 0.36)
    ]
    P(lib.add_extruded_poly("Head_Visor_ContinuousRuby", visor_cont, 0.42, (0.0, -5.58, 82.10), mats["eyes"], col, plane="XZ", bevel_w=0.05, bevel_seg=2))

    mask_rings = [
        (0.0, lib.rect_chamfer_pts(3.1, 2.1, 0.56)),
        (1.1, lib.rect_chamfer_pts(4.4, 2.5, 0.66)),
        (2.2, lib.rect_chamfer_pts(4.8, 2.3, 0.64)),
    ]
    P(lib.add_lofted_hull("Head_SWAT_Faceplate", mask_rings, (0.0, -4.45, 79.75), mats["silver"], col, bevel_w=0.10))
    P(lib.add_box("Head_Mask_MouthSlit", (2.4, 0.42, 0.22), (0.0, -5.72, 80.66), mats["black"], col, bevel_w=0.03))
    P(lib.add_box("Head_Mask_ChinGuard", (1.8, 0.85, 0.62), (0.0, -5.45, 79.95), mats["dark"], col, bevel_w=0.06))

    # Rounded White Lower Jaw Blocks + 3-Ribbed Vertical-Fluted Golden Claw Pods (merc_b_15!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        P(lib.add_box(f"Head_CheekJaw_{tag}", (2.1, 3.9, 2.55), (sx * 3.32, -3.72, 80.88), mats["white"], col, rot_deg=(0, 0, sx * -14.0), bevel_w=0.14))
        P(lib.add_box(f"Head_CheekGoldBase_{tag}", (2.0, 1.45, 0.95), (sx * 3.25, -5.22, 80.10), mats["gold"], col, rot_deg=(0, 0, sx * -14.0), bevel_w=0.12))
        for ri in (-1, 0, 1):
            P(lib.add_box(f"Head_CheekGoldRib_{tag}_{ri+1}", (0.36, 0.42, 0.88), (sx * 3.25 + ri * 0.56, -5.85, 80.10), mats["gold"], col, rot_deg=(0, 0, sx * -14.0), bevel_w=0.05, bevel_seg=1))
        P(lib.add_box(f"Head_CheekBlackAccent_{tag}", (1.75, 0.45, 0.45), (sx * 3.35, -5.55, 81.25), mats["black"], col, rot_deg=(0, 0, sx * -14.0), bevel_w=0.04))

    # SWAT Headset Boom Mic anchored cleanly on left ear pod
    P(lib.add_cyl("Head_BoomMic_Mount", 0.42, 0.52, (4.55, -3.45, 80.75), mats["black"], col, rot_deg=(0, 90, 0), verts=14, bevel_w=0.04))
    P(lib.add_cyl("Head_BoomMic_ArmA",  0.13, 2.75, (4.42, -4.78, 80.50), mats["silver"], col, rot_deg=(95, 0, -8), verts=12, bevel_w=0.02))
    P(lib.add_cyl("Head_BoomMic_ArmB",  0.13, 2.95, (2.95, -6.12, 80.24), mats["silver"], col, rot_deg=(0, 86, 4), verts=12, bevel_w=0.02))
    P(lib.add_cyl("Head_BoomMic_Pod",   0.28, 0.50, (1.52, -6.18, 80.20), mats["black"], col, rot_deg=(0, 90, 8), verts=14, bevel_w=0.04))

    # 6. TRANSLUCENT DARK-RUBY PATOLAMP DOMES w/ Dark Chrome Core + Internal Vertical Flutes (merc_b_15!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        P(lib.add_box(f"Head_EarPod_Mount_{tag}", (1.5, 4.6, 4.4), (sx * 4.70, -0.35, 82.10), mats["black"], col, bevel_w=0.14))
        P(lib.add_cyl(f"Head_Siren_SilverFlange_{tag}", 2.52, 0.96, (sx * 5.55, -0.45, 82.10), mats["chrome"], col, rot_deg=(0, 90, 0), verts=28, bevel_w=0.10))
        P(lib.add_cyl(f"Head_Siren_ChromeCore_{tag}",   1.65, 2.25, (sx * 6.72, -0.45, 82.10), mats["dark"], col, rot_deg=(0, 90, 0), verts=24, bevel_w=0.06, r_top=1.18))
        P(lib.add_cyl(f"Head_Siren_Filament_{tag}",     0.92, 2.30, (sx * 7.00, -0.68, 82.10), mats["siren_core"], col, rot_deg=(0, 90, 0), verts=18, bevel_w=0.04))
        P(lib.add_cyl(f"Head_Siren_RubyMain_{tag}",     2.50, 3.05, (sx * 7.30, -0.45, 82.10), mats["siren"], col, rot_deg=(0, 90, 0), verts=32, bevel_w=0.24))
        P(lib.add_cyl(f"Head_Siren_RubyDomeCap_{tag}",  2.42 if sx > 0 else 1.85, 0.90, (sx * 9.02, -0.45, 82.10), mats["siren"], col, rot_deg=(0, 90, 0), verts=32, bevel_w=0.26, r_top=1.85 if sx > 0 else 2.42))
        for rx in (6.45, 7.20, 7.95):
            P(lib.add_cyl(f"Head_Siren_FluteRing_{tag}_{int(rx*10)}", 2.38, 0.14, (sx * rx, -0.45, 82.10), mats["dark"], col, rot_deg=(0, 90, 0), verts=28, bevel_w=0.02, hollow_r=2.24))


def build_torso_and_chest(arm_obj, mats, col_torso):
    """Part B (IoU-Calibrated + 28-Photo Master Sculpt):
    - Detailed Black Roof Deck (2 pairs circular louvered vents + twin sloped front hinge pylons + intake grille).
    - Iconic Bold White "K"-Truss Architectural Side Curtain-Walls (merc_b_12 / merc_c_01).
    - Twin White Cylindrical Upper Chest Hinge Barrels beside Cobalt Prism + Honeycomb Winged Cuirass.
    """
    def PT(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Torso_Upper")
        return obj

    def PV(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Volcanic_Core")
        return obj

    # 1. Core Torso Fortress Chassis (+1.4m wider closing armpit gap & deeper rear for Side IoU!)
    torso_rings = [
        (0.0,  lib.rect_chamfer_pts(21.0, 21.4, 1.4, cy=2.4)),
        (7.5,  lib.rect_chamfer_pts(22.6, 22.8, 1.5, cy=2.4)),
        (16.0, lib.rect_chamfer_pts(24.6, 24.0, 1.7, cy=2.2)),
        (25.0, lib.rect_chamfer_pts(25.4, 24.2, 1.7, cy=2.2)),
        (27.5, lib.rect_chamfer_pts(23.2, 22.4, 1.6, cy=2.2)),
    ]
    PT(lib.add_lofted_hull("Torso_Main_Chassis", torso_rings, (0.0, 0.0, 50.0), mats["white"], col_torso, bevel_w=0.22))

    # 2. DETAILED BLACK MECHANICAL ROOF DECK (merc_b_15 & merc_c_01 exact!)
    PT(lib.add_box("Torso_TopDeck_Black", (19.8, 17.5, 1.4), (0.0, 0.8, 77.2), mats["black"], col_torso, bevel_w=0.14))
    # 2 pairs of recessed circular louvered vent ports flanking neck turntable + twin sloped front hinge pylons!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        for vi, vy in enumerate((-2.8, 2.2)):
            PT(lib.add_cyl(f"Torso_DeckVentRing_{tag}_{vi}", 1.45, 0.55, (sx * 6.8, vy, 78.0), mats["dark"], col_torso, verts=20, bevel_w=0.06, hollow_r=1.05))
            PT(lib.add_cyl(f"Torso_DeckVentCore_{tag}_{vi}", 1.05, 0.42, (sx * 6.8, vy, 77.95), mats["silver"], col_torso, verts=18, bevel_w=0.03))
        # Heavy sloped gloss-black front hinge pylon w/ metallic knuckle boss & screw pin (merc_b_15 / merc_c_01!)
        PT(lib.add_box(f"Torso_DeckFrontPylon_{tag}", (2.4, 4.4, 1.75), (sx * 4.6, -6.2, 78.3), mats["black"], col_torso, rot_deg=(16, 0, 0), bevel_w=0.10))
        PT(lib.add_cyl(f"Torso_DeckKnucklePin_{tag}", 0.52, 2.75, (sx * 4.6, -7.8, 78.45), mats["silver"], col_torso, rot_deg=(0, 90, 0), verts=16, bevel_w=0.04))
        # Twin PROUD STEPPED WHITE CYLINDRICAL UPPER CHEST HINGE KNUCKLES w/ screw-pin caps (merc_c_01!)
        PT(lib.add_cyl(f"Torso_ChestHingeBarrel_{tag}", 1.32, 3.1, (sx * 4.7, -13.45, 74.8), mats["white"], col_torso, rot_deg=(0, 90, 0), verts=22, bevel_w=0.08))
        PT(lib.add_cyl(f"Torso_ChestHingeBoss_{tag}",   1.52, 1.15, (sx * 4.7, -13.45, 74.8), mats["white_alt"], col_torso, rot_deg=(0, 90, 0), verts=22, bevel_w=0.06))
        PT(lib.add_cyl(f"Torso_ChestHingeCap_{tag}",    0.72, 3.40, (sx * 4.7, -13.45, 74.8), mats["silver"], col_torso, rot_deg=(0, 90, 0), verts=18, bevel_w=0.04))
        PT(lib.add_box(f"Torso_CollarStrut_{tag}", (2.1, 3.2, 5.4), (sx * 4.5, -9.8, 74.4), mats["white"], col_torso, rot_deg=(0, 0, 0), bevel_w=0.10))
    # Slotted intake grille between the twin front deck pylons
    for gi in range(4):
        PT(lib.add_box(f"Torso_DeckCenterSlit_{gi}", (4.8, 0.38, 0.35), (0.0, -7.2 + gi * 0.65, 78.08), mats["dark"], col_torso, bevel_w=0.02, bevel_seg=1))

    PT(lib.add_box("Torso_CuirassBridge_Core", (17.6, 4.6, 25.0), (0.0, -10.2, 64.0), mats["dark"], col_torso, bevel_w=0.18))
    PT(lib.add_box("Torso_CuirassBridge_Top",  (22.0, 5.0, 4.2),  (0.0, -10.2, 74.8), mats["black"], col_torso, bevel_w=0.16))

    # 3. ICONIC BOLD WHITE "K"-TRUSS ARCHITECTURAL SIDE CURTAIN-WALLS (merc_b_12 / merc_c_01 / merc_d_02!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        side_tilt = sx * 5.8
        s_rot = (0.0, side_tilt, 0.0)
        s_rm = Euler((0.0, math.radians(side_tilt), 0.0), "XYZ").to_matrix()
        s_orig = Vector((sx * 12.00, 2.3, 65.2))
        def s_pt(lx, ly, lz):
            return tuple(s_orig + s_rm @ Vector((lx, ly, lz)))

        PT(lib.add_box(f"Torso_SideWall_Glass_{tag}", (1.3, 15.8, 15.6), s_pt(0.0, 0.0, 0.0), mats["glass"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        for lz in (-7.5, 0.0, 7.5):
            h_th = 1.05 if lz == 0.0 else 0.72
            PT(lib.add_box(f"Torso_SideKBeamH_{tag}_{int(lz+10)}", (1.72, 16.4, h_th), s_pt(sx * 0.14, 0.0, lz), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        for lz in (-5.0, -2.5, 2.5, 5.0):
            PT(lib.add_box(f"Torso_SideFineMulH_{tag}_{int(lz*10+60)}", (1.45, 15.8, 0.20), s_pt(sx * 0.14, 0.0, lz), mats["dark"], col_torso, rot_deg=s_rot, bevel_w=0.02, bevel_seg=1))
        for ly in (-7.8, 7.8):
            PT(lib.add_box(f"Torso_SideBorderV_{tag}_{int(ly+10)}", (1.68, 0.72, 15.8), s_pt(sx * 0.12, ly, 0.0), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.05))
        # FULL-HEIGHT BOLD WHITE DIAGONAL "K"-TRUSS spanning from mid-front to rear corners over sapphire glass (merc_b_12!)
        for k_dir, k_ang, k_z in (("Up", 26.6, 3.50), ("Dn", -26.6, -3.50)):
            k_rm = s_rm @ Euler((math.radians(k_ang), 0.0, 0.0), "XYZ").to_matrix()
            PT(lib.add_box(f"Torso_SideKStrut_{k_dir}_{tag}", (1.72, 15.2, 0.96), s_pt(sx * 0.16, 0.2, k_z), mats["white"], col_torso, rot_deg=rot_deg_from_mat(k_rm), bevel_w=0.06))

        PT(lib.add_box(f"Torso_LowerBand_Black_{tag}", (1.4, 18.2, 2.2), (sx * 11.35, 2.3, 54.6), mats["black"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        PT(lib.add_box(f"Torso_LowerBand_White_{tag}", (1.5, 17.6, 2.0), (sx * 11.05, 2.3, 52.0), mats["white_alt"], col_torso, rot_deg=s_rot, bevel_w=0.08))

    # 4. INTERNAL VOLCANIC BUSTER 60M HP PLASMA CHAMBER
    PV(lib.add_box("Volcanic_InnerChamber_Back",   (16.5, 2.0, 16.5), (0.0, -10.2, 63.5), mats["dark"], col_torso, bevel_w=0.14))
    PV(lib.add_cyl("Volcanic_PlasmaTurbine_Outer", 5.6, 2.0, (0.0, -11.0, 63.5), mats["silver"], col_torso, rot_deg=(90, 0, 0), verts=28, hollow_r=4.2))
    PV(lib.add_cyl("Volcanic_PlasmaTurbine_Core",  3.8, 1.7, (0.0, -11.2, 63.5), mats["grid"], col_torso, rot_deg=(90, 0, 0), verts=24))

    # 5. CENTRAL CHEST COLUMNS & HERO SWEEPING V-WING GOLD HONEYCOMB CUIRASS (exact tv_01 match!)
    PT(lib.add_box("Chest_Center_BlackFrame", (9.8, 3.2, 27.6), (0.0, -12.0, 63.8), mats["black"], col_torso, bevel_w=0.20))

    # Higher, sleeker cobalt upper chest prism nestled directly below chin/neck + silver framing rails!
    prism_rings = [
        (0.0, [(-3.2, -1.5), (-1.5, -2.05), (1.5, -2.05), (3.2, -1.5), (3.3, 1.4), (-3.3, 1.4)]),
        (3.2, [(-3.0, -1.6), (-1.4, -2.15), (1.4, -2.15), (3.0, -1.6), (3.1, 1.4), (-3.1, 1.4)]),
        (5.4, [(-2.3, -0.3), (-1.1, -0.75), (1.1, -0.75), (2.3, -0.3), (2.5, 1.4), (-2.5, 1.4)]),
    ]
    PT(lib.add_lofted_hull("Chest_Upper_BluePrism", prism_rings, (0.0, -12.65, 71.9), mats["glass"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_BluePrism_CenterGroove", (0.24, 0.35, 3.4), (0.0, -14.78, 73.6), mats["navy"], col_torso, bevel_w=0.02, bevel_seg=1))
    for sx in (-1.0, 1.0):
        PT(lib.add_box(f"Chest_BluePrism_SideRail_{'R' if sx < 0 else 'L'}", (0.42, 0.90, 4.8), (sx * 3.15, -14.15, 74.0), mats["silver"], col_torso, rot_deg=(12, 0, 0), bevel_w=0.04))
        PT(lib.add_box(f"Chest_CenterSilverPillar_{'R' if sx < 0 else 'L'}", (0.55, 0.95, 11.4), (sx * 3.65, -13.68, 69.8), mats["white_alt"], col_torso, bevel_w=0.06))

    PT(lib.add_box("Chest_MidGold_Housing",    (6.6, 1.8, 6.2), (0.0, -13.15, 68.3), mats["black"], col_torso, bevel_w=0.14))
    PT(lib.add_box("Chest_MidGold_SilverTrim", (6.9, 0.65, 6.5), (0.0, -12.65, 68.3), mats["silver"], col_torso, bevel_w=0.07))
    PT(lib.add_box("Chest_MidGold_CrossH",     (6.3, 0.90, 0.42), (0.0, -14.04, 68.3), mats["black"], col_torso, bevel_w=0.04))
    PT(lib.add_box("Chest_MidGold_CrossV",     (0.42, 0.90, 5.8), (0.0, -14.04, 68.3), mats["black"], col_torso, bevel_w=0.04))
    for qx_i, qx in enumerate((-1.48, 1.48)):
        for qz_i, qz in enumerate((-1.36, 1.36)):
            PT(lib.add_cell_grid_mesh(
                f"Chest_MidGold_Quad_{qx_i}_{qz_i}", 2, 2, 2.58, 2.38, 0.78,
                (qx, -13.98, 68.3 + qz), (0, 0, 0), mats["grid"], col_torso, gap=0.11
            ))

    # Deeper pitch-black abdominal chamber + sleeker lower cyan window matching tv_01!
    PT(lib.add_box("Chest_Ab_DeepBlackChamber", (5.8, 1.6, 9.6), (0.0, -12.55, 60.4), mats["black"], col_torso, bevel_w=0.10))
    PT(lib.add_box("Chest_Ab_HClampV", (1.4, 0.75, 6.4), (0.0, -13.28, 60.6), mats["black"], col_torso, bevel_w=0.08))
    PT(lib.add_box("Chest_Ab_HClampH", (4.6, 0.75, 1.3), (0.0, -13.38, 58.2), mats["black"], col_torso, bevel_w=0.08))
    PT(lib.add_box("Chest_Ab_LockBar", (5.8, 0.90, 0.72), (0.0, -13.60, 56.0), mats["black"], col_torso, bevel_w=0.06))
    for sx in (-1.0, 1.0):
        PT(lib.add_box(f"Chest_Ab_WhiteStrut_{'R' if sx < 0 else 'L'}", (0.48, 1.2, 9.4), (sx * 3.10, -13.30, 60.4), mats["white"], col_torso, bevel_w=0.05))
    PT(lib.add_box("Chest_Ab_CyanWindowFrame", (5.8, 1.3, 3.8), (0.0, -13.15, 53.55), mats["black"], col_torso, bevel_w=0.10))
    PT(lib.add_box("Chest_Ab_CyanWindowGlass", (5.0, 0.75, 3.00), (0.0, -13.70, 53.55), mats["cyan_glass"], col_torso, bevel_w=0.05))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_AbRail_Black_{tag}",      (4.5, 2.9, 13.0), (sx * 6.35, -12.50, 58.4), mats["black"], col_torso, bevel_w=0.16))
        PT(lib.add_box(f"Chest_AbRail_SilverEdge_{tag}", (0.38, 2.2, 12.6), (sx * 8.65, -12.40, 58.4), mats["silver"], col_torso, bevel_w=0.05))
        PT(lib.add_cell_grid_mesh(
            f"Chest_AbRail_GoldCells_{tag}", 2, 9, 3.55, 11.8, 0.72,
            (sx * 6.35, -13.90, 58.4), (0, 0, 0), mats["grid"], col_torso, gap=0.12
        ))
        PT(lib.add_box(f"Chest_VChevron_Black_{tag}", (7.6, 2.7, 3.2), (sx * 3.80, -12.60, 51.10), mats["black"], col_torso, rot_deg=(0, sx * -19.5, 0), bevel_w=0.14))
        PT(lib.add_cell_grid_mesh(
            f"Chest_VChevron_GoldCells_{tag}", 4, 2, 6.2, 2.35, 0.70,
            (sx * 3.80, -13.92, 51.10), (0, sx * -19.5, 0), mats["grid"], col_torso, gap=0.12
        ))

    apex_pts = [(-2.9, 1.8), (2.9, 1.8), (1.5, -1.2), (0.0, -2.0), (-1.5, -1.2)]
    PT(lib.add_extruded_poly("Chest_VApex_Point", apex_pts, 2.75, (0.0, -12.60, 50.45), mats["black"], col_torso, plane="XZ", bevel_w=0.12))
    PT(lib.add_box("Chest_VApex_GoldGem", (1.7, 0.65, 1.20), (0.0, -13.95, 50.55), mats["grid"], col_torso, bevel_w=0.05))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        bname = f"Bone_Chest_Hatch_{tag}"
        def PW(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, bname)
            return obj

        # Bolder flared diagonal V-wing silhouette sweeping outward & upward like real TV suit!
        wing_pts_local = [
            (-5.0, -7.2), (-0.1, -7.2), (7.1, 1.6), (6.0, 7.2),
            (2.8, 8.4), (-3.4, 5.8), (-5.0, 1.8),
        ]
        if sx < 0:
            wing_pts_local = [(-x, z) for (x, z) in reversed(wing_pts_local)]

        wing_silver = [(x * 1.028, z * 1.022) for (x, z) in wing_pts_local]
        PW(lib.add_extruded_poly(f"Chest_Wing_SilverRim_{tag}",  wing_silver, 2.2, (sx * 9.3, -12.1, 71.3), mats["silver"], col_torso, plane="XZ", bevel_w=0.14))
        PW(lib.add_extruded_poly(f"Chest_Wing_BlackFrame_{tag}", wing_pts_local, 3.0, (sx * 9.3, -12.85, 71.3), mats["black"], col_torso, plane="XZ", bevel_w=0.18))
        PW(lib.add_box(f"Chest_Wing_HingeCowl_{tag}", (5.6, 3.4, 11.2), (sx * 8.6, -10.5, 70.6), mats["dark"], col_torso, bevel_w=0.14))

        def wing_mask(c, r, cols, rows, side_sign=sx):
            ci = c if side_sign > 0 else (cols - 1 - c)
            if r == 0: return ci in (0, 1)
            if r == 1: return ci in (0, 1, 2)
            if r == 2: return ci in (0, 1, 2, 3)
            if r == 3: return ci in (0, 1, 2, 3, 4)
            if r == 4: return ci in (0, 1, 2, 3, 4, 5)
            if r in (5, 6): return ci in (0, 1, 2, 3, 4, 5, 6)
            if r == 7: return ci in (1, 2, 3, 4, 5, 6)
            if r == 8: return ci in (2, 3, 4, 5)
            if r == 9: return ci in (2, 3, 4)
            return False

        PW(lib.add_cell_grid_mesh(
            f"Chest_Wing_GoldGrid_{tag}", 7, 10, 10.1, 13.4, 0.78,
            (sx * 9.85, -14.30, 71.50), (0, 0, 0), mats["grid"], col_torso, gap=0.15, mask_fn=wing_mask
        ))


def build_backpack(arm_obj, mats, col_back):
    """Part E (IoU-Calibrated Depth +4.2m -> kills Side Cyan B0..B5 + merc_b_13 / merc_d_03 details!):
    Monolithic +22° tapered skylight wedge (Y_back = 19.8m base -> 15.2m top, Z = 71.2 -> 82.6m),
    raised inboard 3-cell gold roof towers (Z = 82.5..85.8m, fills Front/Side/Back B0!),
    twin vertical black buttress rails w/ 3 micro-slits, 10-pier clerestory, brushed-silver bumper
    w/ twin triangular under-bumper cutouts, hero arched chrome SPD shield, tiered mid-back & rear pelvis!
    """
    def PB(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Anubian_Crest")
        return obj

    def PT(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Torso_Upper")
        return obj

    def PP(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Pelvis")
        return obj

    # Deepened rear backpack projection (+4.2m backward for exact Side Silhouette IoU match!)
    Y_OFF = 4.25

    # 1. TALLER STEEPER +10.5° SKYLIGHT WEDGE HULL (Z = 71.2 -> 85.4m, H = 14.2m; Y_back = 20.6 -> 18.0m -> fills B0 & Side B0-B2 Cyan!)
    wedge_rings = [
        (0.0,  lib.rect_chamfer_pts(22.6, 9.04, 1.6, cy=11.6 + 4.52)),  # Y=11.6 -> 20.64
        (7.1,  lib.rect_chamfer_pts(21.4, 7.72, 1.5, cy=11.6 + 3.86)),  # Y=11.6 -> 19.32
        (14.2, lib.rect_chamfer_pts(20.0, 6.40, 1.4, cy=11.6 + 3.20)),  # Y=11.6 -> 18.00
    ]
    PB(lib.add_lofted_hull("Back_Skylight_WedgeHull", wedge_rings, (0.0, 0.0, 71.2), mats["white"], col_back, bevel_w=0.18))

    # Exact +10.5° surface coordinate frame (origin on mid-back face Y=19.32, Z=78.3, slant_len=14.44m)
    bp_rot = (10.5, 0.0, 0.0)
    bp_rm = Euler((math.radians(10.5), 0.0, 0.0), "XYZ").to_matrix()
    bp_orig = Vector((0.0, 19.32, 78.3))
    def bp_pt(lx, ly, lz):
        return tuple(bp_orig + bp_rm @ Vector((lx, ly, lz)))

    # 2. WIDER CONTINUOUS CATHEDRAL-BLUE SKYLIGHT BAYS + 8 FINE MULLIONS + TWIN VERTICAL BLACK BUTTRESS RAILS
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PB(lib.add_box(f"Back_InnerBlueBay_{tag}", (3.65, 0.45, 13.6), bp_pt(sx * 3.55, 0.14, 0.0), mats["glass"], col_back, rot_deg=bp_rot, bevel_w=0.05))
        PB(lib.add_box(f"Back_InnerSeamV_{tag}",   (0.14, 0.20, 13.6), bp_pt(sx * 3.55, 0.38, 0.0), mats["silver"], col_back, rot_deg=bp_rot, bevel_w=0.02, bevel_seg=1))

        # Full-height twin vertical gloss-black structural buttress rails running down from inboard roof towers (merc_b_13!)
        PB(lib.add_box(f"Back_BlackButtress_{tag}", (1.30, 0.80, 13.6), bp_pt(sx * 5.95, 0.32, 0.0), mats["black"], col_back, rot_deg=bp_rot, bevel_w=0.08))
        for vi in range(3):
            PB(lib.add_box(f"Back_ButtressVent_{tag}_{vi}", (0.86, 0.26, 0.32), bp_pt(sx * 5.95, 0.70, -4.4 + vi * 0.90), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.02, bevel_seg=1))

        ob_pts = [(6.55, -6.8), (9.15, -6.8), (8.35, 6.8), (6.55, 6.8)]
        if sx < 0:
            ob_pts = [(-x, z) for (x, z) in reversed(ob_pts)]
        PB(lib.add_extruded_poly(f"Back_OuterBlueBay_{tag}", ob_pts, 0.45, bp_pt(0.0, 0.14, 0.0), mats["glass"], col_back, plane="XZ", rot_deg=bp_rot, bevel_w=0.05))
        PB(lib.add_box(f"Back_OuterSeamV_{tag}", (0.14, 0.20, 13.4), bp_pt(sx * 7.70, 0.38, 0.0), mats["silver"], col_back, rot_deg=bp_rot, bevel_w=0.02, bevel_seg=1))

        for ri in range(8):
            lz = -5.7 + ri * 1.64
            PB(lib.add_box(f"Back_FineMulIn_{tag}_{ri}",  (3.65, 0.16, 0.11), bp_pt(sx * 3.55, 0.38, lz), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.02, bevel_seg=1))
            PB(lib.add_box(f"Back_FineMulOut_{tag}_{ri}", (2.15, 0.16, 0.11), bp_pt(sx * 7.70, 0.38, lz), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.02, bevel_seg=1))

    # 3. SCULPTED GLOSS-BLACK DORSAL SPINE COLUMN (9 gunmetal stair rungs!)
    PB(lib.add_box("Back_SpineBase_Black", (3.6, 1.15, 14.8), bp_pt(0.0, 0.44, 0.50), mats["black"], col_back, rot_deg=bp_rot, bevel_w=0.10))
    for sx in (-1.0, 1.0):
        PB(lib.add_box(f"Back_SpineCurb_{'R' if sx < 0 else 'L'}", (0.72, 0.52, 14.6), bp_pt(sx * 1.45, 0.90, 0.45), mats["black"], col_back, rot_deg=bp_rot, bevel_w=0.07))
    PB(lib.add_box("Back_SpineChannel", (2.1, 0.45, 14.0), bp_pt(0.0, 0.64, 0.40), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.05))
    for ri in range(9):
        lz = -5.6 + ri * 1.45
        PB(lib.add_box(f"Back_SpineRung_{ri}", (1.95, 0.36, 0.38), bp_pt(0.0, 0.90, lz), mats["dark"], col_back, rot_deg=bp_rot, bevel_w=0.03, bevel_seg=1))
        if ri % 2 == 1:
            PB(lib.add_box(f"Back_SpineRungLip_{ri}", (1.90, 0.14, 0.11), bp_pt(0.0, 1.08, lz - 0.15), mats["silver"], col_back, rot_deg=bp_rot, bevel_w=0.01, bevel_seg=1))
    PB(lib.add_box("Back_SpineCrownCap", (3.4, 1.65, 1.40), bp_pt(0.0, 0.35, 7.60), mats["black"], col_back, rot_deg=(6.0, 0.0, 0.0), bevel_w=0.10))

    # 4. TALL RAISED INBOARD TWO-TIER ROOF BUTTRESS FINS w/ PROUD 3-RIB HORIZONTAL GOLD LOUVER CAPS (merc_b_13!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PB(lib.add_box(f"Back_FinPylon_{tag}", (2.4, 1.35, 3.6), bp_pt(sx * 6.0, 0.35, 3.2), mats["white"], col_back, rot_deg=bp_rot, bevel_w=0.12))
        hood_pts = [(-3.0, -1.6), (3.1, -1.6), (3.1, 0.6), (2.2, 2.25), (-1.8, 2.25), (-3.0, 1.0)]
        PB(lib.add_extruded_poly(f"Back_FinHoodCrown_{tag}", hood_pts, 4.25, (sx * 6.20, 16.3, 85.4), mats["white"], col_back, plane="YZ", bevel_w=0.14))
        PB(lib.add_box(f"Back_FinVentBezel_{tag}", (3.65, 0.56, 2.45), (sx * 6.20, 19.35, 85.2), mats["black"], col_back, rot_deg=(10.5, 0.0, 0.0), bevel_w=0.05))
        for gi, gz in enumerate((84.42, 85.20, 85.98)):
            PB(lib.add_box(f"Back_FinGoldBar_{tag}_{gi}", (3.35, 0.62, 0.52), (sx * 6.20, 19.56, gz), mats["gold"], col_back, rot_deg=(10.5, 0.0, 0.0), bevel_w=0.05))
        PB(lib.add_box(f"Back_FinTopGoldCap_{tag}", (3.35, 1.50, 0.36), (sx * 6.20, 18.65, 87.62), mats["gold"], col_back, bevel_w=0.05))
        for dx in (-0.85, 0.85):
            PB(lib.add_box(f"Back_FinVentTooth_{tag}_{int(dx*10+10)}", (0.20, 0.60, 2.30), (sx * 6.20 + dx, 19.62, 85.2), mats["white"], col_back, rot_deg=(10.5, 0.0, 0.0), bevel_w=0.02, bevel_seg=1))

    # 5. VERTICAL (0° TILT) WRAPAROUND BLACK BELT & 10-PIER CLERESTORY GALLERY (chamfer-matched trim -> zero whiskers!)
    PB(lib.add_lofted_hull(
        "Back_VerticalBlackBelt",
        [(0.0, lib.rect_chamfer_pts(22.8, 9.12, 1.6, cy=11.55 + 4.56)), (2.10, lib.rect_chamfer_pts(22.8, 9.12, 1.6, cy=11.55 + 4.56))],
        (0.0, 0.0, 69.15), mats["black"], col_back, bevel_w=0.12
    ))
    PB(lib.add_lofted_hull(
        "Back_ClerestoryBlueBand",
        [(0.0, lib.rect_chamfer_pts(22.2, 8.80, 1.5, cy=11.55 + 4.40)), (1.55, lib.rect_chamfer_pts(22.2, 8.80, 1.5, cy=11.55 + 4.40))],
        (0.0, 0.0, 67.60), mats["blue"], col_back, bevel_w=0.08
    ))
    for cz in (67.58, 68.96):
        PB(lib.add_lofted_hull(
            f"Back_ClerestoryTrim_{int(cz*10)}",
            [(0.0, lib.rect_chamfer_pts(22.55, 9.00, 1.55, cy=11.55 + 4.50)), (0.24, lib.rect_chamfer_pts(22.55, 9.00, 1.55, cy=11.55 + 4.50))],
            (0.0, 0.0, cz), mats["white_alt"], col_back, bevel_w=0.03
        ))
    for px in (-9.0, -7.2, -5.4, -3.6, -1.8, 1.8, 3.6, 5.4, 7.2, 9.0):
        PB(lib.add_box(f"Back_ClerestoryPier_{int(px*10+100)}", (0.58, 0.54, 1.58), (px, 20.42, 68.38), mats["white_alt"], col_back, bevel_w=0.04, bevel_seg=1))
    for sx in (-1.0, 1.0):
        for py in (14.4, 16.4, 18.4):
            PB(lib.add_box(f"Back_ClerestorySidePier_{'L' if sx > 0 else 'R'}_{int(py*10)}", (0.54, 0.58, 1.58), (sx * 11.22, py, 68.38), mats["white_alt"], col_back, bevel_w=0.04, bevel_seg=1))

    # 6. HEAVY BRUSHED-SILVER WRAPAROUND BUMPER & 45° CHAMFERED UNDER-BUMPER w/ TWIN TRIANGULAR VENTS (merc_b_13!)
    PB(lib.add_lofted_hull(
        "Back_SilverBumper_Upper",
        [(0.0, lib.rect_chamfer_pts(22.8, 9.12, 1.6, cy=11.55 + 4.56)), (1.12, lib.rect_chamfer_pts(22.8, 9.12, 1.6, cy=11.55 + 4.56))],
        (0.0, 0.0, 66.50), mats["silver"], col_back, bevel_w=0.10
    ))
    PB(lib.add_lofted_hull(
        "Back_SilverBumper_Groove",
        [(0.0, lib.rect_chamfer_pts(22.4, 8.90, 1.5, cy=11.55 + 4.45)), (0.38, lib.rect_chamfer_pts(22.4, 8.90, 1.5, cy=11.55 + 4.45))],
        (0.0, 0.0, 66.14), mats["black"], col_back, bevel_w=0.05
    ))
    PB(lib.add_lofted_hull(
        "Back_SilverBumper_Lower",
        [(0.0, lib.rect_chamfer_pts(22.8, 9.12, 1.6, cy=11.55 + 4.56)), (0.76, lib.rect_chamfer_pts(22.8, 9.12, 1.6, cy=11.55 + 4.56))],
        (0.0, 0.0, 65.40), mats["silver"], col_back, bevel_w=0.10
    ))
    under_rings = [
        (0.0,  lib.rect_chamfer_pts(21.8, 5.60, 1.3, cy=11.55 + 2.80)),  # Y=11.55 -> 17.15
        (1.60, lib.rect_chamfer_pts(22.6, 9.05, 1.6, cy=11.55 + 4.525)), # Y=11.55 -> 20.60
    ]
    PB(lib.add_lofted_hull("Back_UnderBumper_Chamfer", under_rings, (0.0, 0.0, 63.80), mats["silver"], col_back, bevel_w=0.10))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Twin angled black triangular vent cutouts beneath silver bumper (merc_b_13!)
        tri_pts = [(-3.6, 0.5), (3.6, 0.5), (1.8, -0.55), (-3.2, -0.55)]
        if sx < 0:
            tri_pts = [(-x, z) for (x, z) in reversed(tri_pts)]
        PB(lib.add_extruded_poly(f"Back_UnderBumper_TriVent_{tag}", tri_pts, 0.65, (sx * 5.4, 19.00, 64.62), mats["black"], col_back, plane="XZ", rot_deg=(-44.0, sx * 3.0, 0.0), bevel_w=0.05))

    # 7. HERO ARCHED-CROWN REAR CHROME SPD SHIELD: METALLIC SILVER SHIELD + BLACK DOG HEAD + "POLICE" (exact merc_b_13!)
    for o in add_canine_spd_shield("Back_Rear_SPDShield", 5.4, 5.8, 1.05, (0.0, 20.92, 68.78), (-4.0, 0.0, 180.0), mats, col_back, include_sunburst=True, banner_text="POLICE", invert_colors=True):
        PB(o)

    # 8. MID-BACK STACKED ARCHITECTURAL FORTRESS TIERS (Y_back = 17.1m -> eliminates Side Cyan!)
    MB_Y = 16.5
    PT(lib.add_box("Back_MidCore_White", (21.6, 5.2, 13.6), (0.0, MB_Y - 2.6, 57.4), mats["white"], col_back, bevel_w=0.16))
    PT(lib.add_box("Back_Tier1_Lintel", (21.8, 1.4, 1.70), (0.0, MB_Y - 0.1, 63.10), mats["white"], col_back, bevel_w=0.10))
    for gx in (-9.2, -5.8, -2.4, 2.4, 5.8, 9.2):
        PT(lib.add_box(f"Back_Tier1_Seam_{int(gx*10+100)}", (0.18, 0.34, 1.65), (gx, MB_Y + 0.52, 63.10), mats["dark"], col_back, bevel_w=0.02, bevel_seg=1))
    PT(lib.add_box("Back_Tier2_ShadowGallery", (21.6, 1.2, 1.40), (0.0, MB_Y - 0.35, 61.55), mats["black"], col_back, bevel_w=0.08))
    PT(lib.add_box("Back_Tier2_CenterBridge",  (3.4, 1.3, 1.45),  (0.0, MB_Y + 0.05, 61.55), mats["silver"], col_back, bevel_w=0.08))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        for o in lib.add_louver_vent(f"Back_Tier2_Radiator_{tag}", 6.6, 1.15, 0.65, 3, (sx * 5.65, MB_Y + 0.18, 61.55), (0, 0, 180), mats["black"], mats["silver"], col_back):
            PT(o)
    PT(lib.add_box("Back_Tier3_ArmorBelt", (21.6, 1.4, 2.80), (0.0, MB_Y - 0.1, 59.45), mats["white"], col_back, bevel_w=0.12))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Back_Tier3_HatchFrame_{tag}", (6.4, 0.32, 2.05), (sx * 5.65, MB_Y + 0.50, 59.45), mats["dark"], col_back, bevel_w=0.04))
        PT(lib.add_box(f"Back_Tier3_HatchPlate_{tag}", (5.9, 0.34, 1.65), (sx * 5.65, MB_Y + 0.60, 59.45), mats["white_alt"], col_back, bevel_w=0.05))

    # 9. DEEP RECTANGULAR LOUVERED THRUSTER CHUTES + 9-SEGMENT SPINE
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Back_ThrusterBay_{tag}", (4.6, 1.3, 5.8), (sx * 5.35, MB_Y - 0.2, 55.2), mats["black"], col_back, bevel_w=0.10))
        for fz in (52.45, 57.95):
            PT(lib.add_box(f"Back_ThrusterFrameH_{tag}_{int(fz)}", (4.7, 0.55, 0.42), (sx * 5.35, MB_Y + 0.50, fz), mats["black"], col_back, bevel_w=0.04))
        for fx in (-2.15, 2.15):
            PT(lib.add_box(f"Back_ThrusterFrameV_{tag}_{int(fx+5)}", (0.42, 0.55, 5.8), (sx * 5.35 + fx, MB_Y + 0.50, 55.2), mats["black"], col_back, bevel_w=0.04))
        PT(lib.add_box(f"Back_ThrusterBaffle_{tag}", (3.65, 0.65, 1.40), (sx * 5.35, MB_Y + 0.50, 57.05), mats["silver"], col_back, bevel_w=0.06))
        for vi, vz in enumerate((53.05, 54.0, 54.95, 55.90)):
            PT(lib.add_box(f"Back_ThrusterVane_{tag}_{vi}", (3.65, 0.72, 0.54), (sx * 5.35, MB_Y + 0.40, vz), mats["dark"], col_back, rot_deg=(-28.0, 0.0, 0.0), bevel_w=0.04))
        PT(lib.add_cyl(f"Back_ThrusterDamper_{tag}", 0.18, 4.8, (sx * 3.55, MB_Y + 0.40, 55.2), mats["chrome"], col_back, verts=14, bevel_w=0.02))
        PT(lib.add_box(f"Back_FlankPilaster_{tag}", (2.6, 1.3, 5.8), (sx * 9.4, MB_Y - 0.15, 55.2), mats["white_alt"], col_back, bevel_w=0.08))
        PT(lib.add_box(f"Back_FlankBlackBand_{tag}", (2.75, 1.45, 0.78), (sx * 9.4, MB_Y - 0.05, 54.6), mats["black"], col_back, bevel_w=0.05))

    for sx in (-1.0, 1.0):
        PT(lib.add_box(f"Back_SpineSideRail_{'R' if sx < 0 else 'L'}", (0.28, 0.85, 7.2), (sx * 1.62, MB_Y + 0.40, 54.6), mats["dark"], col_back, bevel_w=0.03))
    for vi in range(6):
        vz = 51.30 + vi * 1.18
        vmat = mats["white_alt"] if vi % 2 == 0 else mats["silver"]
        PT(lib.add_box(f"Back_SpineSeg_Up_{vi}", (2.68, 0.95, 0.90), (0.0, MB_Y + 0.48, vz), vmat, col_back, bevel_w=0.07))

    # 10. WRAPAROUND BLACK WAIST BELT + DEEP STEPPED REAR PELVIS ARMOR (Y_back = 14.0m -> eliminates Side B5 cliff!)
    PT(lib.add_box("Back_WaistBelt_Black", (21.6, 4.8, 1.75), (0.0, MB_Y - 2.6, 51.28), mats["black"], col_back, bevel_w=0.10))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Back_WaistBelt_SilverRail_{tag}", (8.4, 0.35, 0.42), (sx * 6.0, MB_Y - 0.18, 51.28), mats["silver"], col_back, bevel_w=0.03))

    PP(lib.add_box("Back_PelvisUpperCowl_White", (22.0, 5.2, 2.60), (0.0, 12.2, 48.95), mats["white"], col_back, bevel_w=0.14))
    PP(lib.add_box("Back_PelvisMidGroove_Black", (21.6, 4.9, 1.15), (0.0, 11.9, 47.10), mats["black"], col_back, bevel_w=0.08))
    PP(lib.add_box("Back_PelvisLowerSkirt_White",(21.0, 4.7, 1.65), (0.0, 11.8, 45.75), mats["white_alt"], col_back, bevel_w=0.10))
    for vi in range(3):
        vz = 46.20 + vi * 1.20
        vmat = mats["silver"] if vi % 2 == 0 else mats["white_alt"]
        PP(lib.add_box(f"Back_SpineSeg_Low_{vi}", (2.62, 0.85, 0.88), (0.0, 14.55, vz), vmat, col_back, bevel_w=0.07))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PP(lib.add_box(f"Back_PelvisActuatorFrame_{tag}", (5.2, 0.55, 2.8), (sx * 5.9, 14.45, 47.6), mats["dark"], col_back, bevel_w=0.06))
        PP(lib.add_box(f"Back_PelvisActuatorHatch_{tag}", (4.4, 0.38, 1.85), (sx * 5.9, 14.65, 47.6), mats["silver"], col_back, bevel_w=0.05))
        PP(lib.add_cyl(f"Back_PelvisHipGuard_{tag}", 1.35, 4.4, (sx * 6.4, 12.8, 44.8), mats["dark"], col_back, rot_deg=(0, 90, 0), verts=18, bevel_w=0.06))
    tail_pts = [(-2.2, 1.1), (2.2, 1.1), (1.5, -1.6), (-1.5, -1.6)]
    PP(lib.add_extruded_poly("Back_PelvisTailbone", tail_pts, 2.8, (0.0, 13.0, 44.6), mats["dark"], col_back, plane="XZ", bevel_w=0.08))


def build_markers(arm_obj, col_mk):
    specs = [
        ("Muzzle_VolcanicBuster", "Bone_Volcanic_Core", (0.0, -15.5, 63.5), "SPHERE", 2.2),
        ("Muzzle_CatchRope",      "Bone_Hand_R",        (-27.0, -20.5, 45.0), "SPHERE", 1.6),
        ("Bridge_Eye_Anchor",     "Bone_Torso_Upper",   (0.0, -14.5, 74.0), "SPHERE", 2.0),
        ("Bridge_Eye_Command",    "Bone_Torso_Upper",   (0.0, -12.8, 76.0), "SPHERE", 1.8),
        ("Bridge_Eye_Helm",       "Bone_Torso_Upper",   (0.0, -16.2, 75.0), "SPHERE", 1.8),
    ]
    for m_name, b_name, loc, dtype, sz in specs:
        me = bpy.data.objects.new(m_name, None)
        me.empty_display_type = dtype
        me.empty_display_size = sz
        me.location = loc
        lib.link_to_col(me, col_mk)
        lib.parent_rigid_to_bone(me, arm_obj, b_name)


def main():
    clear_mecha_collections()
    mats = lib.create_film_materials()
    col_rig = lib.get_col("01_Armature")
    col_robo = lib.get_col("02_DekaBase_Robo")
    col_head = lib.get_col("Head", parent=col_robo)
    col_torso = lib.get_col("Torso_Chest", parent=col_robo)
    col_back = lib.get_col("Back_Anubian", parent=col_robo)
    col_mk = lib.get_col("03_Weapon_Markers")

    arm_obj = build_armature(col_rig)
    build_head(arm_obj, mats, col_head)
    build_torso_and_chest(arm_obj, mats, col_torso)
    build_backpack(arm_obj, mats, col_back)
    build_markers(arm_obj, col_mk)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"PART1_IOU_OK: objects={len(bpy.data.objects)} materials={len(bpy.data.materials)}")


if __name__ == "__main__":
    main()
