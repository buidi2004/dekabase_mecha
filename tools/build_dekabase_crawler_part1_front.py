#!/usr/bin/env python3
"""Build DekaBase Crawler (Form 2 · Mobile Fortress, 44.0 m H x ~81.2 m L x 51.56 m W 1:1) — PART 1:
Reuses 100% of our Pass 7 CAD modules from DekaBase HQ to assemble the Front Half of Crawler:
  * 00_Ref_Upload_Crawler : User's uploaded 3D clay GLB aligned (-90 deg Z, nose -Y, H=44.0m, hidden from render)
  * 02_CRWL_FrontTorso    : Pass 7 Nose Apron, Arched Chrome S.P.D. Shield, Sloped Pyramidal Sapphire Atrium,
                            Central Spine Ladder, Brow Prow Turrets, Side K/Y-Truss Walls & Upper Rear Bulkhead
                            dropped cleanly by dZ = -24.00m onto a grounded armored front skid chassis!
  * 03_CRWL_FrontWingTreads: Pass 7 Cantilevered S.P.D Wing Pods dropped straight down onto Z = 0.000m so
                             their authentic under-wing black caterpillar treads + 4 road wheels form the
                             Front Crawler Treads (wc_side34_1080p.jpg & merc_b_06/07/08 1:1!).
  * 04_CRWL_DogHead_Roof  : Pass 7 Photo-Exact Anubian Dog Head, Curved Black Roof Cowlings w/ Red Panels,
                            Slim Beveled S.P.D Rear Boom & Black Dual-Lug Hinge peaking at EXACT Z = 44.000m!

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


def create_crawler_materials():
    mats = part1.create_hq_materials()
    # Rich saturated emerald-green 4x4 optical beam cannon lens matrix (pops crisply in Day AND Night!)
    mats["green_beam"] = lib._make_pbr_mat(
        "Mat_Crawler_GreenBeam", (0.015, 0.78, 0.18),
        metallic=0.18, roughness=0.06, coat=1.0, coat_rough=0.02,
        emission_col=(0.03, 0.98, 0.24), emission_strength=0.95,
        ao_dark=0.14, rough_var=0.01, bump_strength=0.004,
    )
    # Deep glossy emerald reflector cavity behind the 4x4 lens grid
    mats["green_back"] = lib._make_pbr_mat(
        "Mat_Crawler_GreenReflector", (0.01, 0.22, 0.08),
        metallic=0.65, roughness=0.14, coat=0.90, coat_rough=0.04,
        emission_col=(0.02, 0.40, 0.14), emission_strength=0.22,
        ao_dark=0.25, rough_var=0.02, bump_strength=0.006,
    )
    for m in mats.values():
        m.use_fake_user = True
    return mats


def import_user_ref_ghost(col_ref):
    """Import user's uploaded Crawler GLB rotated to -Y forward, scaled to H=44.0m, centered & hidden from render."""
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
    # Compute world bounds of uploaded GLB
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
    cx = 0.5 * (min(xs) + max(xs))
    cy = 0.5 * (min(ys) + max(ys))
    zmin = min(zs)
    # Create clean parent empty aligned to -Y forward (uploaded nose was +X -> rot Z = -90 deg!)
    piv = bpy.data.objects.new("Ref_Upload_Crawler_Root", None)
    col_ref.objects.link(piv)
    for o in added:
        if o.parent is None:
            o.parent = piv
    piv.scale = (scale, scale, scale)
    piv.rotation_euler = (0.0, 0.0, math.radians(-90.0))
    bpy.context.view_layer.update()
    # Re-center X, Y and ground Z=0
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


def main():
    part1.reset_scene()
    mats = create_crawler_materials()

    col_ref = lib.get_col("00_Ref_Upload_Crawler")
    import_user_ref_ghost(col_ref)

    col_root = lib.get_col("01_DekaBase_Crawler")
    col_front = lib.get_col("02_CRWL_FrontTorso", parent=col_root)
    col_wings = lib.get_col("03_CRWL_FrontWingTreads", parent=col_root)
    col_head = lib.get_col("04_CRWL_DogHead_Roof", parent=col_root)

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

    # 3) Drop Front Wing Pods straight down onto Z = 0.000m & slide forward (-4.6m) matching merc_b_06/07/08 & wc_side34_1080p!
    bpy.context.view_layer.update()
    wing_objs = list(col_wings.objects)
    wing_min_z = min((o.matrix_world @ Vector(c)).z for o in wing_objs if o.type == "MESH" for c in o.bound_box)
    translate_objects(wing_objs, Vector((0.0, -4.60, -wing_min_z)))

    # 4) Grounded Front Armored Under-Belly Skid Chassis & Recessed Hidden Nose Crawler Runners (Z = 0.000 .. 1.6m!)
    lib.add_box("CRWL_Front_UnderChassis", (30.4, 34.0, 1.50), (0.0, -2.0, 0.95), mats["dark"], col_front, bevel_w=0.14, bevel_seg=2)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        lib.add_box(f"CRWL_Front_SkidRunner_{tag}", (4.6, 30.0, 0.72), (sx * 10.6, -4.5, 0.36), mats["rubber"], col_front, bevel_w=0.12, bevel_seg=2)
        lib.add_box(f"CRWL_Front_WingMudguard_{tag}", (1.6, 17.8, 1.80), (sx * 16.9, -9.2, 1.15), mats["black"], col_wings, bevel_w=0.10, bevel_seg=1)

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
    print(f"CRAWLER_PART1_OK: {BLEND_PATH} | meshes={len(meshes)}")
    print(f"  X=[{min(xs):.2f}, {max(xs):.2f}] (W={max(xs)-min(xs):.2f}m)")
    print(f"  Y=[{min(ys):.2f}, {max(ys):.2f}] (D={max(ys)-min(ys):.2f}m)")
    print(f"  Z=[{min(zs):.3f}, {max(zs):.3f}] (H={max(zs)-min(zs):.3f}m)")


if __name__ == "__main__":
    main()
