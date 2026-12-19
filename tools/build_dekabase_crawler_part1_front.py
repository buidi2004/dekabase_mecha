#!/usr/bin/env python3
"""Build Articulated DekaBase Crawler (Form 2 · Mobile Fortress, 44.0 m H x 81.7 m L x 51.56 m W 1:1) — PART 1:
Reuses 100% of our Pass 7 CAD modules from DekaBase HQ while adding film-accurate Toei 5-Bay Clamshell Articulation
(`crwl_030..034`, `wc_009`):
  * 02_CRWL_FrontTorso (static core):
      - Upper sloped sapphire atrium, spine ladder, brow turrets, side K/Y-truss walls & upper rear bulkhead
      - Hollow ribbed Bay #01 (Center Elevated PatStriker), Bay #04 (Starboard PatArmor), Bay #05 (Port PatSignaler)
      - Bay #05 & Bay #04 canonical row of 6 bright white overhead bay ceiling floodlights (`crwl_033`)!
  * Articulated Front Pivots (sealed 100% flush at rot=0, offset=0 -> identical Pass 7 closed silhouette!):
      - CRWL_Pivot_NoseCanopy   : Front center silver apron + clerestory + Chrome S.P.D. Shield swinging UP -86 deg (`crwl_032`)
      - CRWL_Pivot_Bay01_Lift   : Heavy twin-column hydraulic elevator platform inside Bay #01
      - CRWL_Pivot_Bay01_Ramp   : 24m steel truss girder viaduct embossed '1' (`tex_crwl_ramp1.png`, stowed inside Bay #01)
      - CRWL_Pivot_FrontWing_L/R: Full cantilevered S.P.D wing pods + under-wing treads + nose chamfer corners swinging OUT +-82 deg
      - CRWL_Pivot_FrontRamp_L/R: Fold-down armored front bay threshold ramps bridging Z=0.90m onto tarmac Z=0.00m
  * 04_CRWL_DogHead_Roof        : Photo-exact Pass 7 Anubian Dog Head peaking at EXACT Z = 44.000m!

Run headlessly:
    blender --background --python tools/build_dekabase_crawler_part1_front.py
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
import build_dekabase_hq_part2_details_scene as part2_hq
import build_dekabase_hq_head as head_mod

importlib.reload(lib)
importlib.reload(part1)
importlib.reload(part2_hq)
importlib.reload(head_mod)

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND_PATH = os.path.join(ROOT, "blender", "dekabase_crawler.blend")
USER_REF_GLB = os.path.join(ROOT, "references", "crawler", "user_crawler_ref.glb")
TEX_DIR = os.path.join(ROOT, "textures")


def generate_ramp1_texture():
    """Generate crisp 1024x2048 metallic steel girder ramp deck embossed with giant '1' & chevron stripes (crwl_032/033)."""
    os.makedirs(TEX_DIR, exist_ok=True)
    out_path = os.path.join(TEX_DIR, "tex_crwl_ramp1.png")
    try:
        from PIL import Image, ImageDraw, ImageFont
        W, H = 1024, 2048
        img = Image.new("RGB", (W, H), (36, 40, 46))
        d = ImageDraw.Draw(img)

        # Recessed steel cross-girder panel seams every 128px
        for y in range(0, H, 128):
            d.rectangle([48, y, W - 48, y + 6], fill=(20, 23, 28))
            d.rectangle([48, y + 6, W - 48, y + 10], fill=(64, 70, 80))

        # Side yellow-black hazard runway warning stripes
        for y in range(0, H, 96):
            d.rectangle([16, y, 68, y + 48], fill=(235, 178, 22))
            d.rectangle([16, y + 48, 68, y + 96], fill=(24, 26, 30))
            d.rectangle([W - 68, y, W - 16, y + 48], fill=(235, 178, 22))
            d.rectangle([W - 68, y + 48, W - 16, y + 96], fill=(24, 26, 30))

        # Twin central launch guide rail strips
        d.rectangle([220, 0, 256, H], fill=(125, 134, 148))
        d.rectangle([W - 256, 0, W - 220, H], fill=(125, 134, 148))

        # Bold forward directional launch chevrons
        for cy in (300, 620, 1540, 1800):
            pts = [(W // 2, cy - 80), (W // 2 + 190, cy + 40), (W // 2 + 190, cy + 95),
                   (W // 2, cy - 25), (W // 2 - 190, cy + 95), (W // 2 - 190, cy + 40)]
            d.polygon(pts, fill=(224, 172, 28))

        # Giant bold iconic '1' bay stencil in center of ramp (crwl_032 / crwl_033!)
        d.rectangle([280, 820, W - 280, 1360], fill=(28, 32, 38), outline=(215, 222, 232), width=10)
        # Geometric vector block '1' (100% font-independent razor crispness!)
        cx = W // 2
        d.polygon([
            (cx - 88, 940), (cx + 12, 875), (cx + 68, 875), (cx + 68, 1255),
            (cx + 145, 1255), (cx + 145, 1315), (cx - 125, 1315), (cx - 125, 1255),
            (cx - 28, 1255), (cx - 28, 965), (cx - 88, 1005),
        ], fill=(238, 242, 248))

        img.save(out_path)
    except Exception as e:
        print(f"[WARN] PIL ramp1 texture fallback: {e}")
    return out_path


def create_crawler_materials():
    mats = part1.create_hq_materials()
    mats["green_beam"] = lib._make_pbr_mat(
        "Mat_Crawler_GreenBeam", (0.015, 0.78, 0.18),
        metallic=0.18, roughness=0.06, coat=1.0, coat_rough=0.02,
        emission_col=(0.03, 0.98, 0.24), emission_strength=0.95,
        ao_dark=0.14, rough_var=0.01, bump_strength=0.004,
    )
    mats["green_back"] = lib._make_pbr_mat(
        "Mat_Crawler_GreenReflector", (0.01, 0.22, 0.08),
        metallic=0.65, roughness=0.14, coat=0.90, coat_rough=0.04,
        emission_col=(0.02, 0.40, 0.14), emission_strength=0.22,
        ao_dark=0.25, rough_var=0.02, bump_strength=0.006,
    )
    # Bright white overhead bay ceiling floodlights (Bay #05 horizontal 6-lamp brow strip per crwl_033!)
    mats["bay_flood_white"] = lib._make_pbr_mat(
        "Mat_Crawler_BayFloodWhite", (0.98, 0.99, 1.0),
        metallic=0.05, roughness=0.10, coat=0.5,
        emission_col=(1.0, 0.98, 0.94), emission_strength=6.0,
        ao_dark=0.04, rough_var=0.01, bump_strength=0.0,
    )
    # Crimson ceiling alarm wash bars (Bay #02 PatGyror VTOL launch per crwl_031!)
    mats["bay_alarm_red"] = lib._make_pbr_mat(
        "Mat_Crawler_BayAlarmRed", (0.95, 0.06, 0.04),
        metallic=0.08, roughness=0.12, coat=0.6,
        emission_col=(1.0, 0.10, 0.05), emission_strength=3.2,
        ao_dark=0.05, rough_var=0.01, bump_strength=0.0,
    )
    # Caution yellow/amber bay rail trim
    mats["bay_caution_yellow"] = lib._make_pbr_mat(
        "Mat_Crawler_CautionYellow", (0.92, 0.68, 0.06),
        metallic=0.15, roughness=0.32, coat=0.25,
        emission_col=(1.0, 0.72, 0.10), emission_strength=0.28,
        ao_dark=0.18, rough_var=0.04, bump_strength=0.005,
    )
    # Bay #01 steel girder viaduct ramp deck embossed '1'
    ramp_tex = generate_ramp1_texture()
    mat_r1 = bpy.data.materials.new("Mat_Crawler_Ramp1Deck")
    mat_r1.use_nodes = True
    nt = mat_r1.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = 0.52
    bsdf.inputs["Roughness"].default_value = 0.36
    if os.path.exists(ramp_tex):
        ti = nt.nodes.new("ShaderNodeTexImage")
        ti.image = bpy.data.images.load(ramp_tex, check_existing=True)
        nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    mats["ramp_1_decal"] = mat_r1

    for m in mats.values():
        m.use_fake_user = True
    return mats


def make_pivot(name, loc, col):
    piv = bpy.data.objects.new(name, None)
    piv.empty_display_type = "ARROWS"
    piv.empty_display_size = 2.5
    piv.location = Vector(loc)
    col.objects.link(piv)
    return piv


def parent_keep_world(objs, parent_obj):
    """Parent objects to parent_obj while preserving their exact world-space position & orientation."""
    bpy.context.view_layer.update()
    inv_p = parent_obj.matrix_world.inverted()
    for o in objs:
        w = o.matrix_world.copy()
        o.parent = parent_obj
        o.matrix_parent_inverse.identity()
        o.matrix_basis = inv_p @ w


def import_user_ref_ghost(col_ref):
    if not os.path.exists(USER_REF_GLB):
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=USER_REF_GLB)
    added = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in added if o.type == "MESH"]
    for o in added:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        col_ref.objects.link(o)
    if not meshes:
        return
    bpy.context.view_layer.update()
    xs, ys, zs = [], [], []
    for m in meshes:
        for c in m.bound_box:
            w = m.matrix_world @ Vector(c)
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
    h_raw = max(zs) - min(zs)
    if h_raw < 1e-4:
        return
    scale = 44.0 / h_raw
    piv = bpy.data.objects.new("Ref_Upload_Crawler_Root", None)
    col_ref.objects.link(piv)
    for o in added:
        if o.parent is None:
            o.parent = piv
    piv.scale = (scale, scale, scale)
    piv.rotation_euler = (0.0, 0.0, math.radians(-90.0))
    bpy.context.view_layer.update()
    xs2, ys2, zs2 = [], [], []
    for m in meshes:
        for c in m.bound_box:
            w = m.matrix_world @ Vector(c)
            xs2.append(w.x); ys2.append(w.y); zs2.append(w.z)
    piv.location = Vector((-0.5 * (min(xs2) + max(xs2)), -0.5 * (min(ys2) + max(ys2)), -min(zs2)))
    for o in added + [piv]:
        o.hide_render = True
        o.hide_viewport = True


def translate_objects(objs, delta: Vector):
    for o in objs:
        o.location = Vector(o.location) + delta


def build_front_upper_rear_bulkhead(mats, col):
    """Upper rear mechanical wall & white cap of front torso (before dZ=-24m drop)."""
    lib.add_box("HQ_Rear_UpperBlackWall", (29.8, 1.2, 12.8), (0.0, +18.7, 40.4), mats["black"], col, bevel_w=0.16, bevel_seg=2)
    cap_rings = [
        (0.0, [(-14.9, +17.2), (+14.9, +17.2), (+14.9, +19.2), (-14.9, +19.2)]),
        (5.2, [(-13.2, +16.8), (+13.2, +16.8), (+13.2, +18.6), (-13.2, +18.6)]),
    ]
    lib.add_lofted_hull("HQ_Rear_UpperWhiteCap", cap_rings, (0.0, 0.0, 46.8), mats["white"], col, bevel_w=0.18, bevel_seg=2)
    lib.add_box("HQ_Rear_CenterDockFrame", (8.0, 0.72, 7.2), (0.0, +19.22, 40.4), mats["dark"], col, bevel_w=0.10, bevel_seg=2)
    lib.add_box("HQ_Rear_CenterDockDoor",  (6.2, 0.55, 5.4), (0.0, +19.38, 40.4), mats["black"], col, bevel_w=0.08, bevel_seg=1)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"HQ_Rear_VentBay_{tag}", (8.4, 0.65, 8.2), (sx * 9.5, +19.18, 40.4), mats["dark"], col, bevel_w=0.08, bevel_seg=1)
        for ci, ox in enumerate((-1.95, +1.95)):
            for ri, oz in enumerate((-1.85, +1.85)):
                lib.add_cyl(
                    f"HQ_Rear_ThrusterRing_{tag}_{ci}_{ri}", 1.40, 0.72,
                    (sx * (9.5 + ox), +19.38, 40.4 + oz), mats["black"], col,
                    rot_deg=(90.0, 0.0, 0.0), verts=22, bevel_w=0.06, hollow_r=0.88,
                )
    lib.add_box("HQ_Rear_MidBridgeCore", (29.2, 4.0, 9.6), (0.0, +15.8, 29.2), mats["dark"], col, bevel_w=0.14, bevel_seg=1)


def _add_chamfer_corner_slab(name, sx, z0, z1, x_in, x_out, y_front, y_back, cham_f, mat, col, bevel_w=0.12):
    """Exact chamfered front-outer nose apron shoulder matching Pass 7 nose_ring outer edge (X=sx*[x_in..x_out])."""
    pts = [
        (sx * x_in, y_front),
        (sx * (x_out - cham_f), y_front),
        (sx * x_out, y_front + cham_f),
        (sx * x_out, y_back),
        (sx * (x_out - 1.15), y_back),
        (sx * (x_out - 1.15), y_front + cham_f + 0.55),
        (sx * (x_out - cham_f - 0.55), y_front + 1.15),
        (sx * x_in, y_front + 1.15),
    ]
    if sx < 0:
        pts = list(reversed(pts))
    hz = 0.5 * (z1 - z0)
    zc = 0.5 * (z0 + z1)
    return lib.add_extruded_poly(name, pts, z1 - z0, (0.0, 0.0, zc), mat, col, plane="XY", bevel_w=bevel_w, bevel_seg=1)


def build_articulated_front_bays_and_pivots(mats, col_front, col_wings, col_pivots):
    """Replace the solid lower nose apron (Z=1.2..15.05m post-drop) with:
      1) CRWL_Pivot_NoseCanopy   : Center front nose visor (X in [-10.0, +10.0]) + Chrome S.P.D. Shield swinging UP!
      2) CRWL_Pivot_FrontWing_L/R: Wing pods + outer chamfer nose shoulders (|X| in [10.0, 16.0]) swinging OUT +-82 deg!
      3) Static Hollow Ribbed Bay #01 (Center), Bay #04 (Right), Bay #05 (Left w/ 6 white ceiling floodlights)!
      4) CRWL_Pivot_Bay01_Lift, CRWL_Pivot_Bay01_Ramp (24m '1' girder viaduct), CRWL_Pivot_FrontRamp_L/R!
    """
    # Remove the unsplit Pass-7 lower nose apron rings so bays #01, #04, #05 open cleanly!
    remove_prefixes = (
        "HQ_Mid_CantileverNeck", "HQ_Mid_Belly",
        "HQ_Nose_BottomSilverLip", "HQ_Nose_BottomIntake_",
        "HQ_Nose_LowerBlackBand", "HQ_Nose_SilverRibbonLow",
        "HQ_Nose_SilverGroove", "HQ_Nose_SilverRibbonUp",
        "HQ_Nose_ClerestoryBlack", "HQ_Clerestory_",
    )
    for o in list(col_front.objects):
        if any(o.name.startswith(p) for p in remove_prefixes):
            bpy.data.objects.remove(o, do_unlink=True)

    # Save existing Hero S.P.D. Shield objects (already dropped by -24m -> Z=11.25m, Y=-23.18..-23.70m!)
    shield_objs = [o for o in col_front.objects if o.name.startswith("HQ_Nose_SPDShield_")]

    # =========================================================================
    # 1. CRWL_Pivot_NoseCanopy (Top horizontal hinge at (0.0, -22.85, 15.05))
    #    Center face X in [-10.0, +10.0], Z in [3.4, 15.05] -> swings UP -86 deg!
    # =========================================================================
    piv_nose = make_pivot("CRWL_Pivot_NoseCanopy", (0.0, -22.85, 15.05), col_pivots)
    nose_parts = []
    # Exact Pass-7 multi-tiered brushed silver & black horizontal apron fascia bands across X in [-10.0, +10.0]
    band_specs = [
        ("CRWL_NoseCanopy_BottomLip",   20.0, 1.35, 1.72, -21.82,  4.25, mats["silver_arch"], 0.14),
        ("CRWL_NoseCanopy_LowerBlack",  19.8, 1.15, 2.35, -21.32,  6.25, mats["black"],       0.10),
        ("CRWL_NoseCanopy_SilverLow",   20.0, 1.50, 2.04, -22.15,  8.40, mats["silver_arch"], 0.14),
        ("CRWL_NoseCanopy_Groove",      19.8, 1.25, 0.50, -21.98,  9.62, mats["dark"],        0.04),
        ("CRWL_NoseCanopy_SilverUp",    20.0, 1.50, 2.02, -22.15, 10.85, mats["silver_arch"], 0.14),
        ("CRWL_NoseCanopy_Clerestory",  20.0, 1.48, 3.25, -22.11, 13.45, mats["black"],       0.12),
    ]
    for nm, wx, dy, hz, yc, zc, mat, bw in band_specs:
        nose_parts.append(lib.add_box(nm, (wx, dy, hz), (0.0, yc, zc), mat, col_pivots, bevel_w=bw, bevel_seg=1))
    # Thickened monumental armored inner hood valance + 4 waffle panel pockets + TWIN BLACK DOUBLE-KNUCKLE PANTOGRAPH HINGE ARMS & CROSSBAR (`crwl_032`, `wc_028/029/032`!)
    nose_parts.append(lib.add_box("CRWL_NoseCanopy_InnerBack",   (19.4, 1.65, 11.4), (0.0, -20.55, 9.25), mats["dark"], col_pivots, bevel_w=0.08, bevel_seg=1))
    nose_parts.append(lib.add_box("CRWL_NoseCanopy_BottomVal",   (19.6, 2.35,  1.25),(0.0, -20.50, 4.10), mats["silver_arch"], col_pivots, bevel_w=0.06, bevel_seg=1))
    # Horizontal mid-waffle stiffening beam + 4 recessed structural pockets + twin chrome lower locking latch hooks (`wc_029/032`!)
    nose_parts.append(lib.add_box("CRWL_NoseCanopy_InnerMidH",   (18.8, 0.58, 0.65), (0.0, -19.65, 9.25), mats["silver_arch"], col_pivots, bevel_w=0.04, bevel_seg=1))
    nose_parts.append(lib.add_box("CRWL_NoseCanopy_HingeCrossbar",(15.2, 1.15, 1.05),(0.0, -20.45, 14.45), mats["black"], col_pivots, bevel_w=0.06, bevel_seg=1))
    for tag_n, sx_n in (("R", -1.0), ("L", 1.0)):
        nose_parts.append(lib.add_box(f"CRWL_NoseCanopy_SideVal_{tag_n}", (0.65, 2.55, 11.2), (sx_n * 9.55, -20.65, 9.25), mats["silver_arch"], col_pivots, bevel_w=0.06, bevel_seg=1))
        # Iconic Twin Heavy Black Double-Knuckle Articulated Pantograph Hinge Arms bridging lifted roof cleanly to brow (`wc_028/029/032`!)
        nose_parts.append(lib.add_box(f"CRWL_NoseCanopy_PantoArm_{tag_n}",  (1.18, 3.60, 2.85), (sx_n * 6.80, -20.95, 14.15), mats["black"],  col_pivots, bevel_w=0.08, bevel_seg=1))
        nose_parts.append(lib.add_box(f"CRWL_NoseCanopy_PantoStrut_{tag_n}",(0.86, 4.20, 0.85), (sx_n * 6.80, -19.95, 12.60), mats["dark"],   col_pivots, rot_deg=(+24.0, 0.0, 0.0), bevel_w=0.05, bevel_seg=1))
        nose_parts.append(lib.add_cyl(f"CRWL_NoseCanopy_HingePinA_{tag_n}", 0.52, 1.56, (sx_n * 6.80, -22.25, 14.95), mats["chrome"], col_pivots, rot_deg=(0.0, 90.0, 0.0), verts=16, bevel_w=0.04))
        nose_parts.append(lib.add_cyl(f"CRWL_NoseCanopy_HingePinB_{tag_n}", 0.42, 1.42, (sx_n * 6.80, -19.65, 13.40), mats["chrome"], col_pivots, rot_deg=(0.0, 90.0, 0.0), verts=14, bevel_w=0.03))
        # Twin Lower Mechanical Locking Latch Hooks & Upper Canopy Lift Strut Anchors
        nose_parts.append(lib.add_box(f"CRWL_NoseCanopy_LockLug_{tag_n}",   (0.75, 0.95, 0.85), (sx_n * 5.60, -19.55, 4.45), mats["chrome"], col_pivots, bevel_w=0.04, bevel_seg=1))
        # Static fixed brow clevis hinge housing mounted to Bay #01 ceiling header (zero protrusion when closed!)
        lib.add_box(f"CRWL_Bay01_FixedHingeClevis_{tag_n}", (1.55, 2.25, 1.45), (sx_n * 6.80, -21.15, 15.05), mats["black"], col_front, bevel_w=0.06, bevel_seg=1)
        # Telescoping chrome hydraulic canopy lift cylinder mounted inside Bay #01 upper corners
        lib.add_cyl(f"CRWL_Bay01_CanopyHydrCyl_{tag_n}", 0.30, 3.8, (sx_n * 5.95, -18.8, 12.6), mats["dark"],   col_front, rot_deg=(+32.0, 0.0, 0.0), verts=14, bevel_w=0.03)
        lib.add_cyl(f"CRWL_Bay01_CanopyHydrRod_{tag_n}", 0.18, 2.8, (sx_n * 5.95, -19.9, 14.2), mats["chrome"], col_front, rot_deg=(+32.0, 0.0, 0.0), verts=12)
    for rx in (-6.5, -2.2, +2.2, +6.5):
        nose_parts.append(lib.add_box(f"CRWL_NoseCanopy_InnerRib_{int(rx*10)}", (0.48, 0.65, 10.8), (rx, -19.68, 9.25), mats["silver_arch"], col_pivots, bevel_w=0.03, bevel_seg=1))
    # Twin recessed intake slots & clerestory front windows + mullions on center visor
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        nose_parts.append(lib.add_box(f"CRWL_NoseCanopy_Intake_{tag}", (5.2, 0.40, 0.72), (sx * 6.4, -22.46, 4.25), mats["black"], col_pivots, bevel_w=0.04, bevel_seg=1))
        nose_parts.append(part1.add_uv_panel(
            f"CRWL_NoseCanopy_ClerGlass_{tag}", 6.4, 2.25,
            (sx * 6.5, -22.90, 13.45), (0.0, 0.0, 0.0),
            mats["clerestory_glass"], col_pivots, uv_scale=(0.8, 1.0), thickness=0.10,
        ))
        for mi in range(4):
            mx = sx * (3.9 + mi * 1.65)
            nose_parts.append(lib.add_box(f"CRWL_NoseCanopy_Mullion_{tag}_{mi}", (0.18, 0.24, 2.45), (mx, -22.96, 13.45), mats["silver_arch"], col_pivots, bevel_w=0.02, bevel_seg=1))
    # Move existing Chrome S.P.D. Shield onto CRWL_Pivot_NoseCanopy!
    for so in shield_objs:
        col_front.objects.unlink(so)
        col_pivots.objects.link(so)
        nose_parts.append(so)
    parent_keep_world(nose_parts, piv_nose)

    # =========================================================================
    # 2. CRWL_Pivot_FrontWing_L / R (Rear outer vertical hinge at (sx*23.6, +1.8, 0.0))
    #    Carries full Wing Pod + Under-Wing Treads + Outer Chamfer Nose Shoulder!
    # =========================================================================
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        piv_wing = make_pivot(f"CRWL_Pivot_FrontWing_{tag}", (sx * 23.6, +1.8, 0.0), col_pivots)
        w_parts = []
        # Gather all Wing Pod objects belonging to this side — REMOVE bulky inward-protruding HQ_Wing_MountYoke (`|X|=14.7`) that buried inner door ribs!
        for o in list(col_wings.objects):
            if o.name.endswith(f"_{tag}") or f"_{tag}_" in o.name:
                if o.name.startswith("HQ_Wing_MountYoke_"):
                    bpy.data.objects.remove(o, do_unlink=True)
                    continue
                col_wings.objects.unlink(o)
                col_pivots.objects.link(o)
                w_parts.append(o)
        # Add exact matching chamfered front-outer nose apron shoulder (|X| in [10.0..16.0], Y in [-22.9..-13.5])!
        shoulder_bands = [
            ("BottomLip",   3.40,  5.12, 15.7, -22.50, 4.2, mats["silver_arch"]),
            ("LowerBlack",  5.10,  7.45, 15.3, -21.90, 4.0, mats["black"]),
            ("SilverLow",   7.40,  9.44, 16.0, -22.90, 4.4, mats["silver_arch"]),
            ("Groove",      9.40,  9.90, 15.7, -22.60, 4.2, mats["dark"]),
            ("SilverUp",    9.85, 11.88, 16.0, -22.90, 4.4, mats["silver_arch"]),
            ("Clerestory", 11.85, 15.08, 15.9, -22.85, 4.4, mats["black"]),
        ]
        for bnm, z0, z1, xout, yfr, ch, mat in shoulder_bands:
            w_parts.append(_add_chamfer_corner_slab(
                f"CRWL_FrontShoulder_{bnm}_{tag}", sx, z0, z1, 10.0, xout, yfr, -11.5, ch, mat, col_pivots, bevel_w=0.10
            ))
        # Outer front clerestory extension + 45-deg chamfer clerestory glass!
        w_parts.append(part1.add_uv_panel(
            f"CRWL_FrontShoulder_ChamGlass_{tag}", 4.6, 2.25,
            (sx * 13.78, -20.78, 13.45), (0.0, 0.0, sx * 45.0),
            mats["clerestory_glass"], col_pivots, uv_scale=(1.0, 1.0), thickness=0.10,
        ))
        # PROUD PALE-SILVER RIBBED INNER WING ARMOR + 45-deg K-BRACE + CORRUGATED MICRO-SLATS + SIGNATURE CIRCULAR 4-LUG ROTARY HUB (`crwl_032`, `wc_029/031/032` 1:1!)
        # Mounted cleanly at |X|=16.25..15.75 (0 occlusion from WingPod & 0.30m clear of Bay #04/#05 vehicles!)
        w_parts.append(lib.add_box(f"CRWL_FrontWing_InnerLiner_{tag}", (0.65, 18.6, 10.6), (sx * 16.65, -9.8, 6.2), mats["dark"], col_pivots, bevel_w=0.06, bevel_seg=1))
        for wri, wry in enumerate((-17.6, -13.0, -8.4, -3.8, +0.4)):
            w_parts.append(lib.add_box(f"CRWL_FrontWing_InnerRibV_{tag}_{wri}", (0.42, 0.62, 10.2), (sx * 16.18, wry, 6.2), mats["silver_arch"], col_pivots, bevel_w=0.04, bevel_seg=1))
        for wrz in (2.0, 6.2, 10.4):
            w_parts.append(lib.add_box(f"CRWL_FrontWing_InnerRibH_{tag}_{int(wrz)}", (0.42, 18.2, 0.58), (sx * 16.18, -9.8, wrz), mats["silver_arch"], col_pivots, bevel_w=0.04, bevel_seg=1))
        # 45-deg Diagonal K-Brace Steel Truss Strut across upper inner door quadrant (`wc_031`!)
        w_parts.append(lib.add_box(f"CRWL_FrontWing_InnerKBrace_{tag}", (0.48, 8.6, 0.64), (sx * 16.05, -10.4, 8.2), mats["silver_arch"], col_pivots, rot_deg=(+38.0, 0.0, 0.0), bevel_w=0.04, bevel_seg=1))
        # Recessed vertical corrugated micro-slat wall ribs between bay uprights (`crwl_032`!)
        for csi in range(7):
            csy = -12.0 + csi * 1.12
            w_parts.append(lib.add_box(f"CRWL_FrontWing_CorrugSlat_{tag}_{csi}", (0.28, 0.28, 3.5), (sx * 16.22, csy, 4.1), mats["white_alt"], col_pivots, bevel_w=0.02, bevel_seg=1))
        # SIGNATURE LOWER-CORNER CIRCULAR MECHANICAL ROTARY HUB (`R=1.75m`) WITH 4 RADIAL BOLT LUGS (`crwl_032` & `wc_029/031/032`!)
        hub_y, hub_z = -15.2, 3.95
        w_parts.append(lib.add_cyl(f"CRWL_FrontWing_RotHubOuter_{tag}", 1.75, 0.48, (sx * 16.08, hub_y, hub_z), mats["silver_arch"], col_pivots, rot_deg=(0.0, 90.0, 0.0), verts=24, bevel_w=0.06))
        w_parts.append(lib.add_cyl(f"CRWL_FrontWing_RotHubCore_{tag}",  1.02, 0.58, (sx * 15.96, hub_y, hub_z), mats["dark"],        col_pivots, rot_deg=(0.0, 90.0, 0.0), verts=20, bevel_w=0.04))
        w_parts.append(lib.add_cyl(f"CRWL_FrontWing_RotHubPin_{tag}",   0.48, 0.68, (sx * 15.88, hub_y, hub_z), mats["chrome"],      col_pivots, rot_deg=(0.0, 90.0, 0.0), verts=16, bevel_w=0.03))
        for lug_i in range(4):
            la = math.radians(lug_i * 90.0 + 45.0)
            w_parts.append(lib.add_box(f"CRWL_FrontWing_RotHubLug_{tag}_{lug_i}", (0.52, 0.58, 0.58), (sx * 15.98, hub_y + math.cos(la) * 1.56, hub_z + math.sin(la) * 1.56), mats["black"], col_pivots, rot_deg=(math.degrees(la), 0.0, 0.0), bevel_w=0.03, bevel_seg=1))
        # Upper Leading-Edge Mechanical Locking Latch Hook + Caution Stripe!
        w_parts.append(lib.add_box(f"CRWL_FrontWing_LockHook_{tag}", (0.76, 1.15, 0.88), (sx * 15.72, -18.8, 10.6), mats["chrome"], col_pivots, bevel_w=0.04, bevel_seg=1))
        w_parts.append(lib.add_box(f"CRWL_FrontWing_InnerCaution_{tag}", (0.44, 18.0, 0.44), (sx * 16.12, -9.8, 1.35), mats["bay_caution_yellow"], col_pivots, bevel_w=0.02, bevel_seg=1))
        # 3 Stacked Heavy Vertical Cylindrical Barrel Hinge Knuckles + Chrome Pins at Rear Outer Hinge Axis `(sx*23.6, +1.8)`!
        for hzi, hz_k in enumerate((2.6, 6.2, 9.8)):
            w_parts.append(lib.add_cyl(f"CRWL_FrontWing_HingeDrum_{tag}_{hzi}", 0.56, 1.55, (sx * 23.45, +1.8, hz_k), mats["dark"],   col_pivots, verts=18, bevel_w=0.05))
            w_parts.append(lib.add_cyl(f"CRWL_FrontWing_HingePin_{tag}_{hzi}",  0.30, 1.95, (sx * 23.45, +1.8, hz_k), mats["chrome"], col_pivots, verts=14, bevel_w=0.03))
            # Matching static hinge clevis anchored on rear fixed flank apron
            lib.add_box(f"CRWL_FrontWing_StaticClevis_{tag}_{hzi}", (1.15, 1.25, 1.10), (sx * 22.80, +2.65, hz_k), mats["silver_arch"], col_front, bevel_w=0.05, bevel_seg=1)
        parent_keep_world(w_parts, piv_wing)

    # =========================================================================
    # 3. STATIC HOLLOW RIBBED FRONT BAYS (#01 Center, #04 Right, #05 Left)
    #    Zero obstruction across X in [-21..+21], Z in [0.9..14.8] when doors open!
    # =========================================================================
    # Rear fixed side flank apron walls behind the swinging front wings (Y = +1.8..+19.2, Z = 3.4..15.05)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"CRWL_FrontRearApron_Low_{tag}",  (1.2, 17.4, 8.5), (sx * 15.3, +10.5, 7.65), mats["silver_arch"], col_front, bevel_w=0.10, bevel_seg=1)
        lib.add_box(f"CRWL_FrontRearApron_Top_{tag}",  (1.2, 17.4, 3.2), (sx * 15.3, +10.5, 13.45), mats["black"], col_front, bevel_w=0.10, bevel_seg=1)
        # Open Heavy Steel H-Frame Truss Stanchions separating Bay #01 (|X|<=6.0) from Ground Bays #04/#05 (`crwl_032.jpg` 1:1 — zero solid opaque wall hiding lift & #04/#05!)
        lib.add_box(f"CRWL_Bay01_TopRail_{tag}", (0.85, 31.0, 1.35), (sx * 6.45, -4.5, 14.10), mats["dark"], col_front, bevel_w=0.06, bevel_seg=1)
        lib.add_box(f"CRWL_Bay01_MidRail_{tag}", (0.72, 30.6, 0.65), (sx * 6.45, -4.5,  4.35), mats["silver_arch"], col_front, bevel_w=0.04, bevel_seg=1)
        for ri, ry in enumerate((-18.2, -11.5, -4.5, +2.5, +8.8)):
            lib.add_box(f"CRWL_Bay01_HPost_{tag}_{ri}", (0.78, 0.88, 13.2), (sx * 6.45, ry, 8.30), mats["silver_arch"], col_front, bevel_w=0.05, bevel_seg=1)
            if ri < 4:
                lib.add_box(f"CRWL_Bay01_HBrace_{tag}_{ri}", (0.42, 6.2, 0.44), (sx * 6.45, ry + 3.4, 9.2), mats["dark"], col_front, rot_deg=(+38.0, 0.0, 0.0), bevel_w=0.03, bevel_seg=1)
        # Rear armored backstop wall of Bays #04 & #05 (Y = +2.2)
        lib.add_box(f"CRWL_BaySide_BackWall_{tag}", (9.8, 1.0, 11.4), (sx * 11.5, +2.2, 6.60), mats["black"], col_front, bevel_w=0.08, bevel_seg=1)
        # Ribbed bay ceiling slab above Bays #04 & #05 (Z = 11.8..12.6, cleanly under sloped atrium!)
        lib.add_box(f"CRWL_BaySide_Ceiling_{tag}", (9.8, 22.0, 0.85), (sx * 11.5, -9.2, 12.10), mats["dark"], col_front, bevel_w=0.06, bevel_seg=1)
        # Smooth armored bay deck floor + vehicle docking cradle guide tracks, wheel chocks & angled rear blast deflector for Bays #04 & #05!
        lib.add_box(f"CRWL_BaySide_Floor_{tag}", (9.6, 22.8, 0.50), (sx * 11.5, -9.4, 0.65), mats["dark"], col_front, bevel_w=0.05, bevel_seg=1)
        lib.add_box(f"CRWL_BaySide_RailIn_{tag}",  (0.36, 20.4, 0.16), (sx * 8.6,  -9.8, 0.96), mats["bay_caution_yellow"], col_front, bevel_w=0.02, bevel_seg=1)
        lib.add_box(f"CRWL_BaySide_RailOut_{tag}", (0.36, 20.4, 0.16), (sx * 14.4, -9.8, 0.96), mats["bay_caution_yellow"], col_front, bevel_w=0.02, bevel_seg=1)
        # Hydraulic front wheel-chock stops & angled rear exhaust blast deflector inside Bays #04/#05
        for c_off in (-2.4, +2.4):
            lib.add_box(f"CRWL_BaySide_Chock_{tag}_{int(c_off*10)}", (0.72, 0.58, 0.32), (sx * 11.5 + c_off, -17.2, 1.06), mats["silver_arch"], col_front, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"CRWL_BaySide_BlastDef_{tag}", (5.6, 0.32, 2.2), (sx * 11.5, +0.8, 1.85), mats["silver_arch"], col_front, rot_deg=(+38.0, 0.0, 0.0), bevel_w=0.04, bevel_seg=1)
        # CANONICAL HORIZONTAL FRONT BROW ROW OF 6 COMPACT CIRCULAR WHITE PIN-SPOT LAMPS (`crwl_033.jpg` 1:1!)
        lib.add_box(f"CRWL_BaySide_BrowBar_{tag}", (9.4, 1.15, 0.88), (sx * 11.5, -19.55, 11.48), mats["black"], col_front, bevel_w=0.05, bevel_seg=1)
        for li in range(6):
            lx = sx * (7.65 + li * 1.48)
            lib.add_cyl(f"CRWL_BaySide_SpotCan_{tag}_{li}",  0.42, 0.62, (lx, -20.02, 11.40), mats["dark"],            col_front, rot_deg=(76.0, 0.0, 0.0), verts=14, bevel_w=0.03)
            lib.add_cyl(f"CRWL_BaySide_SpotLens_{tag}_{li}", 0.30, 0.16, (lx, -20.28, 11.32), mats["bay_flood_white"], col_front, rot_deg=(76.0, 0.0, 0.0), verts=14)
        # Subtle recessed ceiling light bars deeper inside Bays #04/#05
        for ci, cy in enumerate((-14.5, -9.5, -4.5)):
            lib.add_box(f"CRWL_BaySide_CeilStrip_{tag}_{ci}", (4.2, 0.65, 0.16), (sx * 11.5, cy, 11.62), mats["bay_flood_white"], col_front, bevel_w=0.02, bevel_seg=1)

    # Bay #01 Center Garage Interior Back Wall + Crimson Alarm Backlight + OPEN EXPOSED TWIN-COLUMN SLOTTED H-BEAM HYDRAULIC LIFT TOWER (`crwl_032` 1:1!)
    lib.add_box("CRWL_Bay01_BackBulkhead", (12.6, 1.2, 13.4), (0.0, +11.6, 8.30), mats["black"], col_front, bevel_w=0.08, bevel_seg=1)
    lib.add_box("CRWL_Bay01_CrimsonBack",  (11.4, 0.28, 6.8), (0.0, +10.82, 9.60), mats["bay_alarm_red"], col_front, bevel_w=0.04, bevel_seg=1)
    for csx in (-5.75, +5.75):
        lib.add_box(f"CRWL_Bay01_CrimsonSide_{int(csx*10)}", (0.22, 16.0, 1.15), (csx, -4.5, 13.65), mats["bay_alarm_red"], col_front, bevel_w=0.03, bevel_seg=1)
    lib.add_box("CRWL_Bay01_CeilingDeck",  (12.6, 33.2, 0.75), (0.0, -4.8, 14.85), mats["dark"], col_front, bevel_w=0.06, bevel_seg=1)
    # Low armored base plinth (replaces opaque subfloor wall -> exposes iconic twin slotted H-beam elevator columns under Bay #01!)
    lib.add_box("CRWL_Bay01_BasePlinth",   (12.4, 32.0, 0.90), (0.0, -4.8, 0.55), mats["black"], col_front, bevel_w=0.06, bevel_seg=1)
    # Twin-Column Slotted H-Beam Hydraulic Lift Tower (`crwl_032` dead center beneath #01 PatStriker!)
    for col_y in (-16.2, -5.2):
        for hsx in (-2.55, +2.55):
            # H-beam front/rear flanges + central web + chrome guide channel
            lib.add_box(f"CRWL_Bay01_HColFlangeF_{int(col_y)}_{int(hsx*10)}", (1.15, 0.24, 3.40), (hsx, col_y - 0.52, 2.55), mats["silver_arch"], col_front, bevel_w=0.03, bevel_seg=1)
            lib.add_box(f"CRWL_Bay01_HColFlangeR_{int(col_y)}_{int(hsx*10)}", (1.15, 0.24, 3.40), (hsx, col_y + 0.52, 2.55), mats["silver_arch"], col_front, bevel_w=0.03, bevel_seg=1)
            lib.add_box(f"CRWL_Bay01_HColWeb_{int(col_y)}_{int(hsx*10)}",     (0.36, 0.92, 3.40), (hsx, col_y,        2.55), mats["dark"],        col_front, bevel_w=0.02, bevel_seg=1)
        # Cross-brace girder joining left/right H-columns + central heavy hydraulic cylinder jacket
        lib.add_box(f"CRWL_Bay01_HColCross_{int(col_y)}", (5.4, 0.55, 0.52), (0.0, col_y, 2.25), mats["silver_arch"], col_front, bevel_w=0.03, bevel_seg=1)
        lib.add_cyl(f"CRWL_Bay01_LiftJacket_{int(col_y)}", 0.95, 2.60, (0.0, col_y, 2.15), mats["dark"], col_front, verts=18, bevel_w=0.05)
    for ci, cy in enumerate((-18.5, -12.5, -6.5, -0.5, +5.5)):
        lib.add_box(f"CRWL_Bay01_CeilRib_{ci}", (12.0, 0.65, 0.55), (0.0, cy, 14.32), mats["silver_arch"], col_front, bevel_w=0.03, bevel_seg=1)
        lib.add_box(f"CRWL_Bay01_CeilLight_{ci}", (7.6, 0.55, 0.18), (0.0, cy + 2.4, 14.42), mats["bay_flood_white"], col_front, bevel_w=0.02, bevel_seg=1)

    # =========================================================================
    # 4. CRWL_Pivot_Bay01_Lift (Cantilevered White/Steel Hydraulic Tray Deck + Chrome Twin Rams + Wheel Chocks, Z_top = 4.40m)
    # =========================================================================
    piv_lift = make_pivot("CRWL_Pivot_Bay01_Lift", (0.0, -9.8, 4.40), col_pivots)
    lift_parts = [
        lib.add_box("CRWL_Bay01_LiftDeck",    (10.2, 19.2, 0.64), (0.0, -9.8, 4.08), mats["white_alt"], col_pivots, bevel_w=0.08, bevel_seg=1),
        lib.add_box("CRWL_Bay01_LiftTopMat",  ( 9.2, 18.6, 0.12), (0.0, -9.8, 4.38), mats["dark"],      col_pivots, bevel_w=0.02, bevel_seg=1),
        lib.add_box("CRWL_Bay01_LiftRail_L",  (0.45, 18.6, 0.26), (+4.55, -9.8, 4.52), mats["bay_caution_yellow"], col_pivots, bevel_w=0.03, bevel_seg=1),
        lib.add_box("CRWL_Bay01_LiftRail_R",  (0.45, 18.6, 0.26), (-4.55, -9.8, 4.52), mats["bay_caution_yellow"], col_pivots, bevel_w=0.03, bevel_seg=1),
        lib.add_box("CRWL_Bay01_LiftChock_L", (0.82, 0.65, 0.36), (+2.55, -17.4, 4.58), mats["silver_arch"], col_pivots, bevel_w=0.03, bevel_seg=1),
        lib.add_box("CRWL_Bay01_LiftChock_R", (0.82, 0.65, 0.36), (-2.55, -17.4, 4.58), mats["silver_arch"], col_pivots, bevel_w=0.03, bevel_seg=1),
        lib.add_cyl("CRWL_Bay01_LiftHydr_F",  0.66, 2.8, (0.0, -16.2, 2.65), mats["chrome"], col_pivots, verts=18, bevel_w=0.04),
        lib.add_cyl("CRWL_Bay01_LiftHydr_R",  0.66, 2.8, (0.0,  -5.2, 2.65), mats["chrome"], col_pivots, verts=18, bevel_w=0.04),
    ]
    parent_keep_world(lift_parts, piv_lift)

    # =========================================================================
    # 5. CRWL_Pivot_Bay01_Ramp (24m OPEN WARREN-TRUSS STEEL VIADUCT EMBOSSED '1' + UNDER-RAMP SUPPORT STANCHIONS!)
    #    Stowed pivot at (0.0, +2.0, 4.40) -> mesh spans Y in [-22.0 .. +2.0] (0 closed protrusion!).
    # =========================================================================
    piv_ramp1 = make_pivot("CRWL_Pivot_Bay01_Ramp", (0.0, +2.0, 4.40), col_pivots)
    r1_parts = []
    r1_parts.append(lib.add_box("CRWL_Ramp1_DeckBase", (8.6, 24.0, 0.56), (0.0, -10.0, 4.10), mats["dark"], col_pivots, bevel_w=0.06, bevel_seg=1))
    r1_top = part1.add_uv_panel(
        "CRWL_Ramp1_DeckTopUV", 8.2, 23.6,
        (0.0, -10.0, 4.41), (-90.0, 0.0, 0.0),
        mats["ramp_1_decal"], col_pivots, uv_scale=(1.0, 1.0), thickness=0.04,
    )
    r1_parts.append(r1_top)
    # Open 3D Steel Warren-Truss Side Girders (upper & lower box chords + 10 diagonal lattice web struts per side per `crwl_032`/`033`!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        r1_parts.append(lib.add_box(f"CRWL_Ramp1_ChordTop_{tag}", (0.58, 24.0, 0.30), (sx * 4.42, -10.0, 4.74), mats["silver_arch"], col_pivots, bevel_w=0.04, bevel_seg=1))
        r1_parts.append(lib.add_box(f"CRWL_Ramp1_ChordBot_{tag}", (0.58, 24.0, 0.30), (sx * 4.42, -10.0, 3.68), mats["silver_arch"], col_pivots, bevel_w=0.04, bevel_seg=1))
        r1_parts.append(lib.add_box(f"CRWL_Ramp1_SideStripe_{tag}", (0.64, 23.4, 0.18), (sx * 4.42, -10.0, 4.86), mats["bay_caution_yellow"], col_pivots, bevel_w=0.02, bevel_seg=1))
        for wi in range(10):
            wy = -20.8 + wi * 2.38
            w_ang = +32.0 if (wi % 2 == 0) else -32.0
            r1_parts.append(lib.add_box(f"CRWL_Ramp1_TrussDiag_{tag}_{wi}", (0.42, 1.95, 0.24), (sx * 4.42, wy, 4.21), mats["dark"], col_pivots, rot_deg=(w_ang, 0.0, 0.0), bevel_w=0.02, bevel_seg=1))
        # Under-ramp steel roller guide bogies & deployable mid-span stabilizer stanchion shoes (`crwl_033`!)
        for rby in (-18.0, -9.5, -1.0):
            r1_parts.append(lib.add_cyl(f"CRWL_Ramp1_Roller_{tag}_{int(rby)}", 0.28, 0.64, (sx * 4.42, rby, 3.44), mats["chrome"], col_pivots, rot_deg=(0.0, 90.0, 0.0), verts=12))
        r1_parts.append(lib.add_box(f"CRWL_Ramp1_MidStanchion_{tag}", (0.55, 0.65, 1.85), (sx * 3.85, -11.8, 2.80), mats["silver_arch"], col_pivots, bevel_w=0.04, bevel_seg=1))
    r1_parts.append(lib.add_box("CRWL_Ramp1_FrontLip", (8.8, 0.85, 0.34), (0.0, -21.85, 4.22), mats["silver_arch"], col_pivots, rot_deg=(-18.0, 0.0, 0.0), bevel_w=0.04, bevel_seg=1))
    parent_keep_world(r1_parts, piv_ramp1)

    # =========================================================================
    # 6. CRWL_Pivot_FrontRamp_L / R (Articulated Fold-Down Threshold Ramps w/ 3 Barrel Hinges, Traction Ribs & Stay-Arms!)
    # =========================================================================
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        piv_fr = make_pivot(f"CRWL_Pivot_FrontRamp_{tag}", (sx * 11.5, -20.6, 0.90), col_pivots)
        fr_parts = [
            lib.add_box(f"CRWL_FrontRamp_Slab_{tag}",  (7.8, 0.34, 4.60), (sx * 11.5, -20.6, 3.20), mats["dark"], col_pivots, bevel_w=0.04, bevel_seg=1),
            lib.add_box(f"CRWL_FrontRamp_TrimL_{tag}", (0.38, 0.42, 4.45), (sx * 11.5 - 3.65, -20.6, 3.20), mats["bay_caution_yellow"], col_pivots, bevel_w=0.02, bevel_seg=1),
            lib.add_box(f"CRWL_FrontRamp_TrimR_{tag}", (0.38, 0.42, 4.45), (sx * 11.5 + 3.65, -20.6, 3.20), mats["bay_caution_yellow"], col_pivots, bevel_w=0.02, bevel_seg=1),
            lib.add_box(f"CRWL_FrontRamp_TipLip_{tag}",(7.9, 0.40, 0.38), (sx * 11.5, -20.6, 5.45), mats["silver_arch"], col_pivots, bevel_w=0.03, bevel_seg=1),
        ]
        # 3 Heavy Bottom Cylindrical Barrel Hinge Knuckles + 4 Surface Steel Traction Ribs + Twin Hydraulic Stay-Arms!
        for hx_off in (-2.8, 0.0, +2.8):
            fr_parts.append(lib.add_cyl(f"CRWL_FrontRamp_Hinge_{tag}_{int(hx_off*10)}", 0.28, 0.95, (sx * 11.5 + hx_off, -20.6, 0.92), mats["chrome"], col_pivots, rot_deg=(0.0, 90.0, 0.0), verts=14, bevel_w=0.03))
        for trz in (1.75, 2.65, 3.55, 4.45):
            fr_parts.append(lib.add_box(f"CRWL_FrontRamp_Rib_{tag}_{int(trz*10)}", (7.0, 0.44, 0.14), (sx * 11.5, -20.6, trz), mats["silver_arch"], col_pivots, bevel_w=0.02, bevel_seg=1))
        for sax in (-3.95, +3.95):
            fr_parts.append(lib.add_cyl(f"CRWL_FrontRamp_StayArm_{tag}_{int(sax*10)}", 0.14, 2.8, (sx * 11.5 + sax, -20.3, 2.35), mats["chrome"], col_pivots, rot_deg=(-12.0, 0.0, 0.0), verts=10))
        parent_keep_world(fr_parts, piv_fr)


def main():
    part1.reset_scene()
    mats = create_crawler_materials()

    col_ref = lib.get_col("00_Ref_Upload_Crawler")
    import_user_ref_ghost(col_ref)

    col_root = lib.get_col("01_DekaBase_Crawler")
    col_front = lib.get_col("02_CRWL_FrontTorso", parent=col_root)
    col_wings = lib.get_col("03_CRWL_FrontWingTreads", parent=col_root)
    col_head = lib.get_col("04_CRWL_DogHead_Roof", parent=col_root)
    col_pivots = lib.get_col("04B_CRWL_ArticulatedPivots", parent=col_root)

    # 1) Build exact Pass 7 Upper Torso, Side Walls, Wing Pods & Photo-Exact Dog Head
    part1.build_mid_nose_and_sloped_atrium(mats, col_front)
    build_front_upper_rear_bulkhead(mats, col_front)

    col_tmp = lib.get_col("_tmp_side_wings")
    part2_hq.build_side_walls_and_wing_pods(mats, col_tmp)
    for o in list(col_tmp.objects):
        col_tmp.objects.unlink(o)
        if o.name.startswith("HQ_Wing_"):
            col_wings.objects.link(o)
        else:
            col_front.objects.link(o)
    bpy.data.collections.remove(col_tmp)

    head_mod.build_dog_head_and_roof_gantry(mats, col_head)

    # 2) Transform Pass 7 Upper Torso + Dog Head down by dZ = -24.00m -> exact 44.000m apex!
    torso_drop = Vector((0.0, 0.0, -24.00))
    translate_objects(list(col_front.objects) + list(col_head.objects), torso_drop)

    # 3) Drop Front Wing Pods straight down onto Z = 0.000m & slide forward (-4.6m)
    bpy.context.view_layer.update()
    wing_objs = list(col_wings.objects)
    wing_min_z = min((o.matrix_world @ Vector(c)).z for o in wing_objs if o.type == "MESH" for c in o.bound_box)
    translate_objects(wing_objs, Vector((0.0, -4.60, -wing_min_z)))

    # 4) Grounded Front Armored Under-Belly Skid Chassis (Z = 0.000 .. 1.65m)
    lib.add_box("CRWL_Front_UnderChassis", (30.4, 34.0, 1.50), (0.0, -2.0, 0.95), mats["dark"], col_front, bevel_w=0.14, bevel_seg=2)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"CRWL_Front_SkidRunner_{tag}", (4.6, 30.0, 0.72), (sx * 10.6, -4.5, 0.36), mats["rubber"], col_front, bevel_w=0.12, bevel_seg=2)
        lib.add_box(f"CRWL_Front_WingMudguard_{tag}", (1.6, 17.8, 1.80), (sx * 16.9, -9.2, 1.15), mats["black"], col_wings, bevel_w=0.10, bevel_seg=1)

    # 5) Split lower front apron & wire articulated front bay pivots + hollow bays #01, #04, #05!
    build_articulated_front_bays_and_pivots(mats, col_front, col_wings, col_pivots)

    # Ensure all textures packed and save master .blend
    bpy.ops.file.pack_all()
    os.makedirs(os.path.dirname(BLEND_PATH), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)

    bpy.context.view_layer.update()
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and not o.hide_render]
    xs, ys, zs = [], [], []
    for o in meshes:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
    piv_names = [o.name for o in col_pivots.objects if o.type == "EMPTY"]
    print(f"CRAWLER_PART1_OK: {BLEND_PATH} | meshes={len(meshes)} | front_pivots={len(piv_names)}: {piv_names}")
    print(f"  X=[{min(xs):.2f}, {max(xs):.2f}] (W={max(xs)-min(xs):.2f}m)")
    print(f"  Y=[{min(ys):.2f}, {max(ys):.2f}] (D={max(ys)-min(ys):.2f}m)")
    print(f"  Z=[{min(zs):.3f}, {max(zs):.3f}] (H={max(zs)-min(zs):.3f}m)")


if __name__ == "__main__":
    main()
