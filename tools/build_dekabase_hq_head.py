#!/usr/bin/env python3
"""
DEKABASE HQ — PASS 7 PHOTO-EXACT ANUBIAN DOG HEAD & ROOF COWLING MODULE
=======================================================================
Re-engineered 100% from 1080p online references (Wotafa 360-deg DX wh_04/08/13,
wb_05 & Toei Ep.49 60fps miniature tn_04/tb_04) fixing ALL 10 audited Pass 6 errors:
  1. TWO-TIER BLACK BRIDGE CANOPY: Raised gloss-black warship bridge dome tucked
     between the ears with 4-pane wrap-around glowing golden windows (tn_04/wh_08)
     + separate low flat-sloped black snout top hood (NO eyes on front snout!).
  2. BOLD TALL WHITE UPPER MUZZLE & STEPPED CHEEK-SHOULDER ARMOR occupying >50%
     of snout height + short horizontal black vent slot under ear base (wh_13).
  3. TRUE WHITE ARMOR ZIGZAG WARREN TRUSS (/\\/\\/\\) framing 6 alternating golden
     triangles (▲ ▼ ▲ ▼ ▲ ▼) on each side + 2 horizontally-louvered golden front
     grilles flanking a sharp thin black center parting seam (wh_08/wh_04).
  4. 100% FLUSH INVERTED-SHIELD BLACK CANINE NOSE-PAD inlaid seamlessly into the
     front white muzzle (ZERO protruding bumper or nostril cubes!).
  5. COMPACT SCULPTED WHITE LOWER JAW chamfering cleanly ~35 deg up/forward with
     crisp vertical black center split (NO bulky hanging black chin block!).
  6. AUTHENTIC SWEPT WHITE NECK COLLAR + TWIN HORIZONTAL WHITE FRONT HINGE BARRELS
     with sunken steel pins + SLOPED METALLIC COBALT-BLUE THROAT BLOCK w/ twin
     recessed vertical rectangles (wh_08/wh_04 exact — NO fake glass skylight!).
  7. COMPACT FLAT-CHAMFERED WHITE EARS hugging the bridge dome + outer trapezoidal
     panel relief + recessed metallic blue front slot w/ 6 fine dark louver slits.
  8. AUTHENTIC CURVED BLACK ROOF SHOULDER COWLINGS with twin flush crimson-red
     side trapezoid warning panels + twin slim top red slits (ZERO fake HVAC fans!).
  9. SLIM BEVELED WHITE REAR GANTRY BOOM (~2.35m tall) with dark 'S.P.D' side
     stencil, 2 rear corner black stripes, sculpted tapered forward-raked rear leg,
     white base hinge barrel & dual-lug black U-bracket w/ silver rear rivets (wb_05).
 10. COMPACT ATHLETIC HEAD PROPORTIONS (snout Y=-12.85m, exact 68.00m ear apex!).
"""
import math
import bpy
import bmesh
from mathutils import Vector

import blender_mecha_lib as lib
import build_dekabase_hq_part1_hull as part1


def _add_loft_3d(name, rings_3d, mat, col, bevel_w=0.05, bevel_seg=1, cap_ends=True, smooth=False):
    bm = bmesh.new()
    v_rings = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings_3d]
    n_pts = len(v_rings[0])
    for ri in range(len(v_rings) - 1):
        r0, r1 = v_rings[ri], v_rings[ri + 1]
        for i in range(n_pts):
            j = (i + 1) % n_pts
            f = bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            f.smooth = smooth
    if cap_ends:
        f0 = bm.faces.new(list(reversed(v_rings[0])))
        f1 = bm.faces.new(v_rings[-1])
        f0.smooth = smooth
        f1.smooth = smooth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    lib.link_to_col(obj, col)
    if bevel_w > 0.001:
        bev = obj.modifiers.new("Bevel", "BEVEL")
        bev.width = bevel_w
        bev.segments = bevel_seg
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(32.0)
        bev.harden_normals = False
    return obj


def _sym_ring_z(half_pts_xy, z):
    pts = [(x, y, z) for (x, y) in half_pts_xy]
    pts += [(-x, y, z) for (x, y) in reversed(half_pts_xy)]
    return pts


def _add_quad_slab(name, p0, p1, p2, p3, depth_vec, mat, col, bevel_w=0.0):
    obj = part1.add_quad_prism_uv(name, [p0, p1, p2, p3], depth_vec, mat, col)
    if bevel_w > 0.001:
        bev = obj.modifiers.new("Bevel", "BEVEL")
        bev.width = bevel_w
        bev.segments = 1
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(35.0)
    return obj


def _add_strut_bar(name, p_bot, p_top, w_tan, dir_tan, depth_vec, mat, col):
    """Build a crisp flush diagonal truss bar connecting p_bot -> p_top with tangent half-width w_tan."""
    hw = dir_tan * (w_tan * 0.5)
    v0 = p_bot - hw
    v1 = p_bot + hw
    v2 = p_top + hw
    v3 = p_top - hw
    return _add_quad_slab(name, v0, v1, v2, v3, depth_vec, mat, col, bevel_w=0.012)


def build_dog_head_and_roof_gantry(mats, col):
    # =========================================================================
    # 1. AUTHENTIC ROOF BASE & CURVED BLACK SHOULDER COWLINGS (wh_08 & wh_13!)
    # ZERO fake HVAC donuts or floating brick sirens!
    # =========================================================================
    deck_xy = lib.rect_chamfer_pts(22.0, 24.0, chamfer=2.2, cy=+4.4)
    lib.add_extruded_poly("HQ_Roof_BaseDeck", deck_xy, 1.50, (0.0, 0.0, 52.75), mats["black"], col, plane="XY", bevel_w=0.14, bevel_seg=2)
    # Clean raised white shoulder trim frame bordering the black roof deck (wh_13!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Roof_OuterWhiteTrim_{tag}", (1.35, 22.8, 1.25), (sx * 11.4, +4.4, 52.85), mats["white"], col, bevel_w=0.10, bevel_seg=2)

    # TWIN SCULPTED CURVED-CHAMFERED GLOSS-BLACK SHOULDER COWLINGS flanking the neck (wh_08 & wh_13 exact!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # 4-station longitudinal loft along Y (-5.4 -> -1.8 -> +7.6 -> +12.2m)
        # Cross-section at each Y: inner-bot, outer-bot, outer-mid, top-outer, top-inner, inner-top
        def cowl_sec(y, z_top, x_in=4.55, x_out=10.55, x_crest_out=7.65, x_crest_in=5.35):
            r = [
                (sx * x_in,        y, 53.30),
                (sx * x_out,       y, 53.30),
                (sx * (x_out - 0.55), y, 53.30 + (z_top - 53.30) * 0.42),
                (sx * x_crest_out, y, z_top),
                (sx * x_crest_in,  y, z_top),
                (sx * x_in,        y, z_top - 0.35),
            ]
            return list(reversed(r)) if sx < 0 else r

        cowl_rings = [
            cowl_sec(-5.6, 53.95, x_in=4.75, x_out=10.20, x_crest_out=7.90, x_crest_in=5.55),
            cowl_sec(-1.8, 55.45, x_in=4.55, x_out=10.55, x_crest_out=7.65, x_crest_in=5.35),
            cowl_sec(+7.4, 55.65, x_in=4.55, x_out=10.55, x_crest_out=7.65, x_crest_in=5.35),
            cowl_sec(+11.8, 54.05, x_in=4.75, x_out=10.20, x_crest_out=7.90, x_crest_in=5.55),
        ]
        _add_loft_3d(f"HQ_Roof_BlackCowling_{tag}", cowl_rings, mats["black"], col, bevel_w=0.14, bevel_seg=2)

        # TWIN FLUSH ANGLED CRIMSON-RED TRAPEZOID SIDE PANELS on sloped outer flank (wh_08 & wh_13 1:1!)
        # Exact sloped outer plane between (x=10.00, z=54.22) and (x=7.65, z=55.55) for Y in [-1.8 .. +7.2]
        def side_pt(y, u):
            x_b, z_b = 9.90, 53.95
            x_t, z_t = 8.05, 55.34
            return Vector((sx * (x_b + u * (x_t - x_b)), y, z_b + u * (z_t - z_b)))

        n_side = Vector((sx * 0.62, 0.0, 0.785)).normalized()
        trap_defs = [
            (0, (-1.6, 0.08), (+1.8, 0.08), (+1.8, 0.90), (-0.4, 0.90)),
            (1, (+2.4, 0.08), (+6.8, 0.08), (+5.5, 0.90), (+2.4, 0.90)),
        ]
        for ti, c0, c1, c2, c3 in trap_defs:
            pts = [side_pt(y, u) - n_side * 0.02 for (y, u) in (c0, c1, c2, c3)]
            if sx < 0:
                pts = list(reversed(pts))
            _add_quad_slab(f"HQ_Roof_SideRedTrap_{tag}_{ti}", *pts, n_side * 0.16, mats["roof_red"], col, bevel_w=0.03)

        # TWIN SLIM FLUSH TOP RED VENT STRIPS seated 100% continuously on crest & front slope (wh_08 & wh_13 1:1!)
        # Top crest long red bar (Y = -1.2 .. +6.2m, Z = 55.62m — completely flush, zero clipping!)
        lib.add_box(f"HQ_Roof_TopRedCrest_{tag}", (1.35, 4.60, 0.22), (sx * 6.50, +3.60, 55.66), mats["roof_red"], col, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"HQ_Roof_TopRedMid_{tag}",   (1.35, 2.20, 0.22), (sx * 6.50, -0.35, 55.54), mats["roof_red"], col, bevel_w=0.03, bevel_seg=1)
        # Front sloped red strip strictly along the planar front slope (Y = -4.8 .. -2.0m!)
        fr_pts = [
            Vector((sx * 5.82, -2.0, 55.44)),
            Vector((sx * 7.22, -2.0, 55.44)),
            Vector((sx * 7.36, -4.8, 54.34)),
            Vector((sx * 5.96, -4.8, 54.34)),
        ]
        if sx < 0:
            fr_pts = list(reversed(fr_pts))
        _add_quad_slab(f"HQ_Roof_TopRedFront_{tag}", *fr_pts, Vector((0.0, -0.05, 0.18)), mats["roof_red"], col, bevel_w=0.03)

    # =========================================================================
    # 2. METALLIC COBALT-BLUE SLOPED THROAT BLOCK, TWIN WHITE HORIZONTAL BARRELS
    #    WITH SUNKEN STEEL PINS, & SWEPT WHITE NECK COLLAR (wh_08 & wh_04 1:1!)
    # =========================================================================
    # Sloped Trapezoidal Metallic Cobalt-Blue Collar Block centered under throat (NO fake skylight!)
    blue_throat_rings = [
        _sym_ring_z([(3.25, -4.4), (2.75, -8.35)], 52.85),
        _sym_ring_z([(2.85, -4.4), (2.30, -7.55)], 55.20),
        _sym_ring_z([(2.45, -4.4), (1.95, -6.70)], 56.15),
    ]
    _add_loft_3d("HQ_Dog_BlueThroatBlock", blue_throat_rings, mats["blue"], col, bevel_w=0.08, bevel_seg=2)

    # Twin recessed vertical mechanical detail rectangles on front sloped blue face (wh_08 & wh_04 exact!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Dog_BlueThroatFrame_{tag}", (0.95, 0.26, 2.05), (sx * 0.72, -7.65, 54.45), mats["navy"], col, rot_deg=(-20.0, 0.0, 0.0), bevel_w=0.02, bevel_seg=1)
        lib.add_box(f"HQ_Dog_BlueThroatInset_{tag}", (0.62, 0.28, 1.65), (sx * 0.72, -7.68, 54.45), mats["blue"], col, rot_deg=(-20.0, 0.0, 0.0), bevel_w=0.02, bevel_seg=1)

    # TWIN ICONIC HORIZONTAL WHITE HINGE BARRELS WITH SUNKEN STEEL PINS FACING FORWARD (wh_08 & wh_04 1:1!!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Barrel axis points forward (-Y -> rot_x=90 deg!)
        lib.add_cyl(f"HQ_Dog_NeckBarrel_{tag}",    1.04, 3.60, (sx * 3.85, -4.35, 55.40), mats["white"],  col, rot_deg=(90.0, 0.0, 0.0), verts=24, bevel_w=0.08)
        lib.add_cyl(f"HQ_Dog_NeckBarrelRim_{tag}", 0.58, 0.24, (sx * 3.85, -6.12, 55.40), mats["dark"],   col, rot_deg=(90.0, 0.0, 0.0), verts=20, bevel_w=0.02)
        lib.add_cyl(f"HQ_Dog_NeckBarrelPin_{tag}", 0.44, 0.30, (sx * 3.85, -6.14, 55.40), mats["silver"], col, rot_deg=(90.0, 0.0, 0.0), verts=18, bevel_w=0.02)

    # SLEEK SWEPT WHITE TRAPEZOIDAL NECK COLLAR flowing seamlessly up into white dog cheeks (wh_13 exact!)
    neck_rings = [
        _sym_ring_z([(4.15, +4.4), (4.15, -2.6), (3.55, -5.0)], 54.90),
        _sym_ring_z([(4.02, +4.0), (3.98, -2.6), (3.35, -5.0)], 56.55),
        _sym_ring_z([(3.66, +3.3), (3.64, -2.8), (3.15, -5.1)], 57.65),
        _sym_ring_z([(3.52, +2.6), (3.62, -3.2), (3.30, -5.2)], 59.55),
    ]
    _add_loft_3d("HQ_Dog_NeckCollar", neck_rings, mats["white"], col, bevel_w=0.14, bevel_seg=2)

    # Narrow recessed dark mechanical throat between neck cheeks & under chin (wh_08 & wh_04!)
    lib.add_box("HQ_Dog_ThroatDarkCore", (2.55, 1.55, 3.10), (0.0, -5.30, 57.15), mats["black"], col, rot_deg=(-12.0, 0.0, 0.0), bevel_w=0.06, bevel_seg=1)

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # 3 crisp horizontal recessed vent grooves strictly along REAR HALF of swept neck flank (wh_08 & wh_13!)
        for vi in range(3):
            vy_len = 4.65 - vi * 0.25
            lib.add_box(f"HQ_Dog_NeckRearVent_{tag}_{vi}", (0.24, vy_len, 0.20), (sx * (4.06 - vi * 0.08), +1.75 + vi * 0.08, 55.70 + vi * 0.56), mats["dark"], col, bevel_w=0.02, bevel_seg=1)

    # =========================================================================
    # 3. COMPACT SCULPTED WHITE LOWER JAW + BOLD TALL WHITE UPPER MUZZLE & CHEEK
    #    (Compact snout Y=-12.85m, wh_08 / wh_13 / wh_04 1:1!)
    # =========================================================================
    # Shared canonical compact canine planform:
    # Back nape (+2.6) -> Ear temple (-3.2) -> Cheek elbow (-4.8) -> Snout side (-10.4) -> Front corner (-12.30) -> Front nose (-12.85)
    cheek_full = [(3.54, +2.6), (3.76, -3.2), (3.62, -4.8), (2.78, -10.4), (1.72, -12.32), (1.06, -12.85)]

    # 3A) COMPACT SCULPTED WHITE LOWER JAW (Z = 58.05 .. 59.32m — 35-deg sleek upward chin chamfer! wh_08 & wh_13!)
    jaw_white_rings = [
        _sym_ring_z([(2.92, -4.6), (2.22, -9.8),  (1.26, -11.65), (0.76, -12.12)], 58.05),
        _sym_ring_z([(3.36, -4.7), (2.56, -10.2), (1.54, -12.10), (0.94, -12.62)], 58.68),
        _sym_ring_z([(3.62, -4.8), (2.78, -10.4), (1.72, -12.32), (1.06, -12.85)], 59.32),
    ]
    _add_loft_3d("HQ_Dog_WhiteLowerJaw", jaw_white_rings, mats["white"], col, bevel_w=0.09, bevel_seg=2)
    # Subtle dark underside mechanical shadow panel tucked cleanly under chin (adds low-angle depth, zero bulge!)
    lib.add_box("HQ_Dog_JawUnderShadow", (2.10, 5.4, 0.20), (0.0, -7.8, 58.02), mats["black"], col, rot_deg=(-4.0, 0.0, 0.0), bevel_w=0.03, bevel_seg=1)

    # 3B) BOLD, TALL WHITE REAR CRANIUM & STEPPED CHEEK-SHOULDER BEHIND MUZZLE (Z = 59.26 .. 63.35m, wh_08 & wh_13!)
    rear_head_rings = [
        _sym_ring_z([(3.54, +2.6), (3.76, -3.2), (3.62, -4.8)], 59.26),
        _sym_ring_z([(3.52, +2.5), (3.74, -3.3), (3.60, -4.9)], 60.56),
        _sym_ring_z([(3.36, +2.2), (3.54, -3.5), (3.38, -5.2)], 62.10),
        _sym_ring_z([(2.88, +1.8), (3.04, -3.6), (2.82, -5.4)], 63.15),
        _sym_ring_z([(2.25, +1.5), (2.35, -3.6), (2.18, -5.0)], 63.85),
    ]
    _add_loft_3d("HQ_Dog_WhiteCranium", rear_head_rings, mats["white"], col, bevel_w=0.14, bevel_seg=2)

    # Iconic short horizontal black mechanical vent slot directly under each ear base (wh_13 exact!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Dog_EarBaseBlackSlot_{tag}", (0.20, 2.35, 0.30), (sx * 3.68, -1.60, 60.72), mats["black"], col, bevel_w=0.02, bevel_seg=1)

    # 3C) BOLD, TALL, STEPPED WHITE UPPER MUZZLE CARAPACE (Z = 60.48 .. 62.45m, >50% of snout height! wh_08 & wh_13!)
    # Notice the angular step-up cheek shoulder from Y=-4.8..-7.6m right below the raised bridge cockpit!
    upper_muzzle_rings = [
        # Lower edge right above zigzag golden tooth bay (Z = 60.48m)
        _sym_ring_z([(3.62, -4.6), (3.58, -5.2), (3.18, -8.2), (2.78, -10.4), (1.72, -12.32), (1.06, -12.85)], 60.48),
        # Crisp mid-muzzle subtle bevel step (Z = 61.22m, wh_08 exact!)
        _sym_ring_z([(3.56, -4.6), (3.50, -5.2), (3.08, -8.2), (2.68, -10.4), (1.66, -12.30), (1.02, -12.84)], 61.22),
        # Tall bold white top shoulder meeting flat black snout hood cleanly (Z = 62.08m at nose, stepping slightly up at rear!)
        [(3.32, -4.6, 62.55), (3.24, -5.2, 62.55), (2.82, -8.0, 62.25), (2.42, -10.4, 62.12), (1.50, -12.26, 62.04), (0.94, -12.80, 62.02),
         (-0.94, -12.80, 62.02), (-1.50, -12.26, 62.04), (-2.42, -10.4, 62.12), (-2.82, -8.0, 62.25), (-3.24, -5.2, 62.55), (-3.32, -4.6, 62.55)],
    ]
    _add_loft_3d("HQ_Dog_WhiteUpperMuzzle", upper_muzzle_rings, mats["white"], col, bevel_w=0.08, bevel_seg=2)

    # Signature angular raised white eyebrow/cheek step shoulder hugging the bridge dome flank (wh_08 & wh_13!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        step_rings = [
            [(sx * 2.90, -4.4, 61.85), (sx * 3.48, -4.4, 61.85), (sx * 3.12, -7.8, 61.60), (sx * 2.58, -7.8, 61.60)],
            [(sx * 2.55, -4.4, 62.88), (sx * 3.14, -4.4, 62.88), (sx * 2.74, -7.4, 62.38), (sx * 2.26, -7.4, 62.38)],
        ]
        if sx < 0:
            step_rings = [list(reversed(r)) for r in step_rings]
        _add_loft_3d(f"HQ_Dog_WhiteCheekStep_{tag}", step_rings, mats["white"], col, bevel_w=0.06, bevel_seg=1)

    # =========================================================================
    # 4. RECESSED GOLDEN-AMBER WINDOW CHANNEL + WHITE ZIGZAG WARREN TRUSS
    #    (6 ALTERNATING TRIANGLES ▲ ▼ ▲ ▼ ▲ ▼) + 2 FRONT LOUVERED GOLDEN GRILLES!
    #    Matches wh_08.jpg, wh_13.jpg, wh_04.jpg, tn_04.jpg 1:1!!
    # =========================================================================
    # Recessed luminous golden-amber glass bay inset -0.24m behind white muzzle & jaw lips
    gold_bay_half = [(3.36, -4.6), (3.34, -4.9), (2.54, -10.34), (1.48, -12.16), (0.86, -12.66)]
    _add_loft_3d("HQ_Dog_ToothGoldGlass", [_sym_ring_z(gold_bay_half, 59.26), _sym_ring_z(gold_bay_half, 60.54)], mats["gold_win"], col, bevel_w=0.0)

    # WHITE ARMOR ZIGZAG DIAGONAL TRUSS STRUTS (/ \ / \ / \) flush with outer white cheek surface!
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Continuous outer cheek curve from rear mouth (-4.95) to front corner (-12.22):
        # Segment 1 (-4.95 -> -10.38) & Segment 2 (-10.38 -> -12.22), parameterized uniformly by arc fraction u in [0, 1]!
        pt_s0 = Vector((sx * 3.59, -4.95, 0.0))
        pt_s1 = Vector((sx * 2.78, -10.38, 0.0))
        pt_s2 = Vector((sx * 1.72, -12.30, 0.0))
        l1 = (pt_s1 - pt_s0).length
        l2 = (pt_s2 - pt_s1).length
        ltot = l1 + l2

        def cheek_u(u):
            d = max(0.0, min(1.0, u)) * ltot
            if d <= l1:
                t = d / l1
                p = pt_s0.lerp(pt_s1, t)
                tdir = (pt_s1 - pt_s0).normalized()
            else:
                t = (d - l1) / l2
                p = pt_s1.lerp(pt_s2, t)
                tdir = (pt_s2 - pt_s1).normalized()
            nin = Vector((-sx * tdir.y, sx * tdir.x, 0.0))
            if nin.x * sx > 0:
                nin = -nin
            return p, tdir, nin

        z_bot, z_top = 59.28, 60.52
        # 6 crisp WHITE diagonal struts forming 6 alternating golden triangles (▲ ▼ ▲ ▼ ▲ ▼) matching wh_08 & wh_13!
        zigzag_pairs = [
            (0.01, 0.14),   # rear diagonal / -> small rear ▲
            (0.28, 0.14),   # \ -> ▼ #1
            (0.28, 0.44),   # / -> ▲ #2
            (0.60, 0.44),   # \ -> ▼ #3
            (0.60, 0.76),   # / -> ▲ #4
            (0.92, 0.76),   # \ -> ▼ #5
            (0.92, 0.99),   # front white corner diagonal closing cleanly before front grille!
        ]
        for zi, (ub, ut) in enumerate(zigzag_pairs):
            pb, tb, nb = cheek_u(ub)
            pt, tt, nt = cheek_u(ut)
            t_avg = (tb + tt).normalized()
            n_avg = (nb + nt).normalized()
            p_b3 = Vector((pb.x, pb.y, z_bot))
            p_t3 = Vector((pt.x, pt.y, z_top))
            hw = t_avg * 0.13
            # Quad vertices ordered cleanly outward -> extrude strictly inward into glass bay!
            v0, v1, v2, v3 = p_b3 - hw, p_b3 + hw, p_t3 + hw, p_t3 - hw
            if sx < 0:
                v0, v1, v2, v3 = v1, v0, v3, v2
            _add_quad_slab(f"HQ_Dog_WhiteZigZag_{tag}_{zi}", v0, v1, v2, v3, n_avg * 0.30, mats["white"], col, bevel_w=0.012)

        # Crisp WHITE vertical corner pillar separating the side zigzag from the front horizontal-louvered golden grille!
        pc, tc, nc = cheek_u(0.985)
        lib.add_box(f"HQ_Dog_FrontWhiteCorner_{tag}", (0.34, 0.34, 1.28), (pc.x - nc.x * 0.10, pc.y - nc.y * 0.10, 59.90), mats["white"], col, rot_deg=(0.0, 0.0, sx * -30.0), bevel_w=0.02, bevel_seg=1)

        # 2 fine horizontal louver groove bars running cleanly flush across EACH front golden grille window (wh_08 & wh_04!)
        for gi, gz in enumerate((59.66, 60.12)):
            # Straight front segment (X = 0.14 .. 0.88, Y = -12.68) + corner segment (0.88,-12.68 -> 1.48,-12.18)
            p_a = Vector((sx * 0.14, -12.71, gz))
            p_b = Vector((sx * 0.90, -12.71, gz))
            p_c = Vector((sx * 1.48, -12.21, gz))
            for si, (pa, pb) in enumerate(((p_a, p_b), (p_b, p_c))):
                gm = (pa + pb) * 0.5
                gd = pb - pa
                gang = math.degrees(math.atan2(gd.y, gd.x))
                lib.add_box(f"HQ_Dog_FrontGrilleBar_{tag}_{gi}_{si}", (gd.length + 0.04, 0.08, 0.065), tuple(gm), mats["dark"], col, rot_deg=(0.0, 0.0, gang), bevel_w=0.008, bevel_seg=1)

    # =========================================================================
    # 5. TWO-TIER BLACK BRIDGE CANOPY (RAISED 4-PANE GOLDEN WARSHIP COCKPIT DOME
    #    BETWEEN EARS + LOW FLAT BLACK SNOUT HOOD + FLUSH BLACK CANINE NOSE-PAD!)
    #    Matches wh_08.jpg, wh_13.jpg, wh_04.jpg, tn_04.jpg, omo_090.jpg 1:1!!
    # =========================================================================
    # TIER 1: LOW FLAT-SLOPED GLOSS-BLACK SNOUT TOP HOOD (Z = 62.02 .. 62.66m, Y = -7.2 .. -12.85m!)
    hood_rings = [
        _sym_ring_z([(2.82, -7.2), (2.42, -10.4), (1.50, -12.26), (0.94, -12.82)], 62.02),
        [(2.66, -7.2, 62.66), (2.18, -10.4, 62.38), (1.34, -12.20, 62.24), (0.82, -12.76, 62.20),
         (-0.82, -12.76, 62.20), (-1.34, -12.20, 62.24), (-2.18, -10.4, 62.38), (-2.66, -7.2, 62.66)],
    ]
    _add_loft_3d("HQ_Dog_BlackSnoutHood", hood_rings, mats["black"], col, bevel_w=0.07, bevel_seg=2)
    # Subtle thin centerline seam groove down the flat black snout hood (wh_08 & omo_090!)
    lib.add_box("HQ_Dog_HoodCenterRidge", (0.14, 5.2, 0.10), (0.0, -10.15, 62.42), mats["dark"], col, rot_deg=(5.0, 0.0, 0.0), bevel_w=0.01, bevel_seg=1)

    # 100% FLUSH INVERTED-SHIELD / PENTAGON BLACK CANINE NOSE-PAD + SHARP VERTICAL BLACK CENTER SEAM (wh_08 & wh_04!)
    # Built as a thin flush inlaid shield right on the front muzzle plane (Y = -12.85m — ZERO protruding bumper!)
    nose_shield_pts = [
        (-0.74, -12.86, 62.14),
        (+0.74, -12.86, 62.14),
        (+0.62, -12.89, 61.34),
        (0.00,  -12.90, 60.62),
        (-0.62, -12.89, 61.34),
    ]
    bm_n = bmesh.new()
    fv_n = [bm_n.verts.new(Vector(p)) for p in nose_shield_pts]
    bv_n = [bm_n.verts.new(Vector((p[0], p[1] + 0.36, p[2]))) for p in nose_shield_pts]
    bm_n.faces.new(fv_n)
    bm_n.faces.new(list(reversed(bv_n)))
    for i in range(5):
        j = (i + 1) % 5
        bm_n.faces.new((fv_n[i], fv_n[j], bv_n[j], bv_n[i]))
    bmesh.ops.recalc_face_normals(bm_n, faces=bm_n.faces)
    m_nose = bpy.data.meshes.new("HQ_Dog_FlushBlackNosePad")
    bm_n.to_mesh(m_nose)
    bm_n.free()
    o_nose = bpy.data.objects.new("HQ_Dog_FlushBlackNosePad", m_nose)
    o_nose.data.materials.append(mats["black"])
    lib.link_to_col(o_nose, col)
    bn = o_nose.modifiers.new("Bevel", "BEVEL")
    bn.width = 0.03
    bn.segments = 1

    # 100% FLUSH thin black vertical center philtrum & chin parting seam following exact chin chamfer (ZERO sticking down!)
    seam_rings = [
        [(-0.075, -12.06, 58.06), (+0.075, -12.06, 58.06), (+0.075, -12.18, 58.06), (-0.075, -12.18, 58.06)],
        [(-0.075, -12.50, 58.68), (+0.075, -12.50, 58.68), (+0.075, -12.66, 58.68), (-0.075, -12.66, 58.68)],
        [(-0.075, -12.66, 59.32), (+0.075, -12.66, 59.32), (+0.075, -12.88, 59.32), (-0.075, -12.88, 59.32)],
        [(-0.075, -12.66, 60.68), (+0.075, -12.66, 60.68), (+0.075, -12.89, 60.68), (-0.075, -12.89, 60.68)],
    ]
    _add_loft_3d("HQ_Dog_FrontCenterBlackSeam", seam_rings, mats["black"], col, bevel_w=0.01, bevel_seg=1)

    # TIER 2: SLEEK AERODYNAMIC RAISED GLOSS-BLACK WARSHIP BRIDGE COCKPIT DOME BETWEEN THE EARS (Z = 62.45 .. 64.45m, wh_08 & tn_04 1:1!)
    dome_rings = [
        _sym_ring_z([(2.18, -2.6), (2.22, -5.8), (1.86, -7.90), (1.16, -8.72)], 62.45),
        _sym_ring_z([(2.04, -2.8), (2.04, -5.7), (1.66, -7.70), (1.02, -8.48)], 62.88),
        _sym_ring_z([(1.64, -3.2), (1.62, -5.4), (1.20, -6.82), (0.72, -7.32)], 63.92),
        _sym_ring_z([(1.12, -3.6), (1.10, -5.2), (0.80, -6.18), (0.44, -6.52)], 64.45),
    ]
    _add_loft_3d("HQ_Dog_BridgeCockpitDome", dome_rings, mats["black"], col, bevel_w=0.08, bevel_seg=2)

    # 4-PANE WRAP-AROUND GLOWING GOLDEN BRIDGE WINDOWS INLAID FLUSH ON SLEEK COCKPIT DOME (wh_08, wh_13 & tn_04 1:1!!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # A) Front panoramic windshield pane (between Z=62.88 and Z=63.92)
        fa0 = Vector((sx * 0.14, -8.48, 62.88))
        fa1 = Vector((sx * 1.02, -8.48, 62.88))
        fb0 = Vector((sx * 0.12, -7.32, 63.92))
        fb1 = Vector((sx * 0.72, -7.32, 63.92))

        def fwin(s, u):
            return (1.0 - u) * ((1.0 - s) * fa0 + s * fa1) + u * ((1.0 - s) * fb0 + s * fb1)

        nf = (fwin(0.5, 0.9) - fwin(0.5, 0.1)).cross(fwin(0.8, 0.5) - fwin(0.2, 0.5)).normalized()
        if nf.y > 0:
            nf = -nf
        f_uv = [(0.06, 0.10), (0.94, 0.10), (0.92, 0.88), (0.06, 0.88)]
        f_pts = [fwin(s, u) - nf * 0.03 for (s, u) in f_uv]
        if sx < 0:
            f_pts = list(reversed(f_pts))
        _add_quad_slab(f"HQ_Dog_BridgeWinFront_{tag}", *f_pts, nf * 0.11, mats["gold_win"], col, bevel_w=0.01)

        # B) Angled side-corner wrap window pane
        ca0 = Vector((sx * 1.02, -8.48, 62.88))
        ca1 = Vector((sx * 1.66, -7.70, 62.88))
        cb0 = Vector((sx * 0.72, -7.32, 63.92))
        cb1 = Vector((sx * 1.20, -6.82, 63.92))

        def cwin(s, u):
            return (1.0 - u) * ((1.0 - s) * ca0 + s * ca1) + u * ((1.0 - s) * cb0 + s * cb1)

        nc = (cwin(0.5, 0.9) - cwin(0.5, 0.1)).cross(cwin(0.8, 0.5) - cwin(0.2, 0.5)).normalized()
        if nc.x * sx < 0:
            nc = -nc
        c_uv = [(0.08, 0.10), (0.92, 0.10), (0.90, 0.88), (0.10, 0.88)]
        c_pts = [cwin(s, u) - nc * 0.03 for (s, u) in c_uv]
        if sx < 0:
            c_pts = list(reversed(c_pts))
        _add_quad_slab(f"HQ_Dog_BridgeWinCorner_{tag}", *c_pts, nc * 0.11, mats["gold_win"], col, bevel_w=0.01)

        # C) Side rear bridge window pane visible in exact Side view (wh_13.jpg!!)
        sa0 = Vector((sx * 1.66, -7.70, 62.88))
        sa1 = Vector((sx * 2.04, -5.70, 62.88))
        sb0 = Vector((sx * 1.20, -6.82, 63.92))
        sb1 = Vector((sx * 1.62, -5.40, 63.92))

        def swin(s, u):
            return (1.0 - u) * ((1.0 - s) * sa0 + s * sa1) + u * ((1.0 - s) * sb0 + s * sb1)

        ns = (swin(0.5, 0.9) - swin(0.5, 0.1)).cross(swin(0.8, 0.5) - swin(0.2, 0.5)).normalized()
        if ns.x * sx < 0:
            ns = -ns
        s_uv = [(0.10, 0.12), (0.86, 0.12), (0.84, 0.86), (0.10, 0.86)]
        s_pts = [swin(s, u) - ns * 0.03 for (s, u) in s_uv]
        if sx < 0:
            s_pts = list(reversed(s_pts))
        _add_quad_slab(f"HQ_Dog_BridgeWinSide_{tag}", *s_pts, ns * 0.11, mats["gold_win"], col, bevel_w=0.01)

    # =========================================================================
    # 6. COMPACT FLAT-CHAMFERED WHITE EARS WITH RECESSED RIBBED BLUE FRONT SLOTS
    #    (Z = 61.9 .. 68.00m exact, wh_08 / wh_13 / wh_04 1:1!)
    # =========================================================================
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Compact, stockier 4-station loft with CLEAN FLAT-CHAMFERED BLUNT TIP (NOT needle pointy!)
        ear_stations = [
            (61.90, 1.56, 2.94, -5.75, -0.95),
            (63.95, 1.66, 2.84, -5.45, -1.65),
            (66.20, 1.78, 2.66, -4.92, -2.55),
            (68.00, 1.88, 2.48, -4.35, -3.28),   # Clean flat-chamfered blunt tip peaking at EXACT 68.00m!
        ]
        ear_rings = []
        for (ez, xin, xout, yf, yb) in ear_stations:
            r = [
                (sx * (xin + 0.05), yf, ez),
                (sx * (xout - 0.05), yf, ez),
                (sx * xout, yf * 0.52 + yb * 0.48, ez),
                (sx * (xout - 0.08), yb, ez),
                (sx * (xin + 0.08), yb, ez),
                (sx * xin, yf * 0.52 + yb * 0.48, ez),
            ]
            if sx < 0:
                r = list(reversed(r))
            ear_rings.append(r)
        _add_loft_3d(f"HQ_Dog_EarBlade_{tag}", ear_rings, mats["white"], col, bevel_w=0.07, bevel_seg=2)

        # Subtle molded white trapezoidal relief panel on outer ear flank (wh_08 & wh_13!)
        op_rings = [
            [(sx * 2.86, -4.95, 62.65), (sx * 2.98, -4.95, 62.65), (sx * 2.98, -2.15, 62.65), (sx * 2.86, -2.15, 62.65)],
            [(sx * 2.60, -4.55, 66.25), (sx * 2.70, -4.55, 66.25), (sx * 2.70, -3.05, 66.25), (sx * 2.60, -3.05, 66.25)],
        ]
        if sx < 0:
            op_rings = [list(reversed(r)) for r in op_rings]
        _add_loft_3d(f"HQ_Dog_EarOuterPanel_{tag}", op_rings, mats["white_alt"], col, bevel_w=0.03, bevel_seg=1)

        # RECESSED METALLIC COBALT-BLUE VERTICAL FRONT SLOT + 6 FINE DARK-NAVY HORIZONTAL LOUVER SLITS (wh_08 & wh_04!)
        cav_stations = [
            (62.45, 1.76, 2.72, -5.72),
            (65.10, 1.88, 2.58, -5.22),
            (67.45, 2.00, 2.40, -4.56),
        ]
        cav_rings = []
        for (cz, xin, xout, yf) in cav_stations:
            r = [(sx * xin, yf - 0.06, cz), (sx * xout, yf - 0.06, cz), (sx * xout, yf + 0.30, cz), (sx * xin, yf + 0.30, cz)]
            if sx < 0:
                r = list(reversed(r))
            cav_rings.append(r)
        _add_loft_3d(f"HQ_Dog_EarBlueSlot_{tag}", cav_rings, mats["blue"], col, bevel_w=0.02, bevel_seg=1)

        # Crisp white U-frame outer/inner front ear lips
        for rtag, xi0, xo0, xi1, xo1 in (("In", 1.56, 1.78, 1.88, 2.02), ("Out", 2.70, 2.92, 2.38, 2.52)):
            rim_rings = []
            for (cz, f, yf) in ((62.35, 0.0, -5.76), (65.00, 0.5, -5.26), (67.55, 1.0, -4.52)):
                xi = xi0 + f * (xi1 - xi0)
                xo = xo0 + f * (xo1 - xo0)
                r = [(sx * xi, yf - 0.16, cz), (sx * xo, yf - 0.16, cz), (sx * xo, yf + 0.16, cz), (sx * xi, yf + 0.16, cz)]
                if sx < 0:
                    r = list(reversed(r))
                rim_rings.append(r)
            _add_loft_3d(f"HQ_Dog_EarFrontLip_{rtag}_{tag}", rim_rings, mats["white"], col, bevel_w=0.02, bevel_seg=1)

        # 6 crisp fine dark-navy horizontal acoustic vent slits etched across the blue channel (wh_08 exact!)
        for li in range(6):
            f = (li + 0.5) / 6.0
            lz = 62.65 + f * 4.55
            ly = -5.74 + f * 1.08
            lx0 = 1.78 + f * 0.22
            lx1 = 2.70 - f * 0.30
            lib.add_box(f"HQ_Dog_EarBlueSlit_{tag}_{li}", (lx1 - lx0, 0.12, 0.10), (sx * 0.5 * (lx0 + lx1), ly, lz), mats["navy"], col, rot_deg=(13.5, 0.0, 0.0), bevel_w=0.01, bevel_seg=1)

    # =========================================================================
    # 7. SLIM BEVELED REAR GANTRY BOOM w/ 'S.P.D' STENCIL, TAPERED FORWARD-RAKED
    #    REAR SUPPORT LEG, WHITE BASE HINGE & DUAL-LUG BLACK U-BRACKET (wh_13 & wb_05!)
    # =========================================================================
    # Slim sleek horizontal boom (~2.35m tall, Z=62.55..64.95m, Y=+0.4..+15.6m!)
    boom_yz = [(+0.4, 62.55), (+14.6, 62.55), (+15.75, 63.15), (+15.75, 64.75), (+14.85, 65.15), (+0.4, 64.75)]
    lib.add_extruded_poly("HQ_Roof_RearBoomArm", boom_yz, 3.05, (0.0, 0.0, 0.0), mats["white"], col, plane="YZ", bevel_w=0.14, bevel_seg=2)

    # Flush-sloped top chamfered ridge along the slim boom (wh_13!)
    bspine_rings = [
        [(-1.05, +1.0, 64.72), (+1.05, +1.0, 64.72), (+1.05, +14.6, 65.10), (-1.05, +14.6, 65.10)],
        [(-0.78, +1.4, 64.98), (+0.78, +1.4, 64.98), (+0.78, +14.4, 65.34), (-0.78, +14.4, 65.34)],
    ]
    _add_loft_3d("HQ_Roof_BoomTopRidge", bspine_rings, mats["white_alt"], col, bevel_w=0.05, bevel_seg=1)

    # Crisp dark 'S.P.D' flat zero-shadow decal flush on BOTH outer flanks of slim rear boom (wh_08 & wh_13 1:1!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Roof_BoomSeam_{tag}", (0.10, 11.4, 0.10), (sx * 1.53, +7.8, 63.02), mats["white_alt"], col, bevel_w=0.01, bevel_seg=1)
        # Single-sided zero-thickness flat UV decal (ZERO grey backing shadow rectangle!)
        decal_obj = part1.add_uv_panel(
            f"HQ_Roof_BoomSPD_{tag}", 4.6, 1.15,
            (sx * 1.545, +9.2, 63.88), (0.0, 0.0, sx * 90.0),
            mats["boom_spd"], col, uv_scale=(1.0, 1.0), thickness=0.0,
        )
        decal_obj.visible_shadow = False

    # 2 CRISP BOLD HORIZONTAL BLACK STRIPES ON ANGLED REAR-TOP ELBOW CAP + VERTICAL CENTER SPLIT (wh_13 & wb_05 1:1!)
    for bi, bz in enumerate((64.52, 63.78)):
        lib.add_box(f"HQ_Roof_BoomRearStripe_{bi}", (2.90, 0.28, 0.34), (0.0, +15.82, bz), mats["black"], col, bevel_w=0.02, bevel_seg=1)
    lib.add_box("HQ_Roof_BoomRearSplit", (0.22, 0.30, 2.30), (0.0, +15.84, 64.12), mats["black"], col, bevel_w=0.015, bevel_seg=1)

    # SCULPTED TAPERED FORWARD-RAKED WHITE REAR SUPPORT LEG (NO big round black elbow drum! wh_13 & wb_05!)
    leg_rings = [
        _sym_ring_z([(1.48, +14.65), (1.48, +12.35)], 54.90),
        _sym_ring_z([(1.85, +15.05), (1.85, +12.35)], 58.60),
        _sym_ring_z([(1.62, +15.55), (1.62, +12.55)], 62.95),
    ]
    _add_loft_3d("HQ_Roof_RearSupportLeg", leg_rings, mats["white"], col, bevel_w=0.14, bevel_seg=2)
    lib.add_box("HQ_Roof_RearLegCenterSeam", (0.20, 0.22, 7.60), (0.0, +15.10, 59.0), mats["black"], col, rot_deg=(4.5, 0.0, 0.0), bevel_w=0.015, bevel_seg=1)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Roof_RearLegPocket_{tag}", (0.18, 0.95, 4.6), (sx * 1.76, +13.70, 58.8), mats["white_alt"], col, bevel_w=0.03, bevel_seg=1)

    # WHITE HORIZONTAL CYLINDRICAL BASE HINGE PIN CRADLED INSIDE BOLD DUAL-LUG BLACK U-BRACKET (wb_05 & wh_13 1:1!!)
    lib.add_cyl("HQ_Roof_RearWhiteHingeBarrel", 0.90, 3.25, (0.0, +13.60, 54.85), mats["white"], col, rot_deg=(0.0, 90.0, 0.0), verts=22, bevel_w=0.06)
    lib.add_box("HQ_Roof_RearBaseBlock",        (5.60, 3.80, 2.70), (0.0, +13.85, 53.65), mats["black"], col, bevel_w=0.12, bevel_seg=2)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Roof_RearBlackLug_{tag}",  (1.18, 2.85, 2.95), (sx * 2.22, +13.95, 55.25), mats["black"], col, bevel_w=0.10, bevel_seg=2)
        lib.add_cyl(f"HQ_Roof_RearLugCap_{tag}",    0.92, 1.20,         (sx * 2.22, +13.95, 56.10), mats["black"], col, rot_deg=(0.0, 90.0, 0.0), verts=20, bevel_w=0.06)
        lib.add_cyl(f"HQ_Roof_RearBaseRivet_{tag}", 0.58, 0.42,         (sx * 2.22, +15.32, 55.75), mats["silver"], col, rot_deg=(90.0, 0.0, 0.0), verts=20, bevel_w=0.03)
