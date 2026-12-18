#!/usr/bin/env python3
"""CAD-Precision Cross-Section Slicer + Geometry/Articulation Validator + 8-Zone Divided Photo-vs-3D Auditor.

Dual-runtime design:
- Inside Blender (`--blender-validate`, `--blender-zones`): runs exact bmesh/BVHTree CAD checks,
  dumps 8 geometric cross-section slice segment clouds to JSON, and renders 24 matched-camera Cycles GPU shots.
- Inside system Python3 (`--draw-cad`, `--stitch-zones`): renders color-coded CAD cross-section blueprints
  and stitches 8 divided Photo-vs-3D comparison plates (24 real-photo crop vs 3D render pairs!).
"""

import json
import math
import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
CAD_DIR = os.path.join(ROOT, "renders", "cad_audit")
ZONE_DIR = os.path.join(ROOT, "renders", "zone_compare")
REFS = os.path.join(ROOT, "references")
EXTRA = os.path.join(REFS, "extra_20")

os.makedirs(CAD_DIR, exist_ok=True)
os.makedirs(ZONE_DIR, exist_ok=True)

COL_PALETTE = {
    "Head": [255, 110, 110],
    "Torso_Chest": [255, 205, 70],
    "Back_Anubian": [90, 185, 255],
    "Shoulders_Arms": [110, 245, 155],
    "Pelvis_Thighs": [225, 150, 255],
    "Legs_Knees_Feet": [240, 245, 255],
    "Crawler_Treads_Cannons": [255, 145, 70],
}

SLICES_SPEC = [
    ("Z", 84.0, "Z = 84.0m  HEAD / SIRENS / BACKPACK TOP",   [-24, 24], [-14, 24]),
    ("Z", 74.5, "Z = 74.5m  SHOULDERS / CHEST / HINGES",     [-28, 28], [-18, 24]),
    ("Z", 62.5, "Z = 62.5m  TORSO K-TRUSS / ELBOWS / BACK",  [-30, 30], [-18, 22]),
    ("Z", 48.0, "Z = 48.0m  PELVIS / FOREARMS / DISCS",      [-36, 36], [-26, 20]),
    ("Z", 32.0, "Z = 32.0m  24-TUBE KNEES / SHINS / TREADS", [-32, 32], [-22, 24]),
    ("Z",  6.5, "Z =  6.5m  BOOTS / TOES / WHEEL-WELL",      [-32, 32], [-20, 24]),
    ("X",  0.0, "X =  0.0m  SAGITTAL CENTERLINE CUT",        [-24, 26], [-2,  92]),
    ("X", 17.6, "X = 17.6m  LEG / SHOULDER / ARM CUT",       [-26, 24], [-2,  92]),
]

ZONES_SPEC = [
    ("zone_01_head", "ZONE 1: ANUBIAN HEAD, VISOR, JAW PODS & SIRENS", [
        ("Head Front vs TV Suit",   os.path.join(REFS, "ref_suit_front.png"), [0.22, 0.00, 0.78, 0.26], [0.0, -32.0, 84.8], [0.0, 2.0, 84.5], 66.0),
        ("Head 3/4 vs merc_b_15",   os.path.join(EXTRA, "merc_b_15.jpg"),     [0.10, 0.05, 0.90, 0.85], [15.0, -25.0, 85.8], [0.0, 2.0, 84.5], 66.0),
        ("Head Side vs TV Side",    os.path.join(REFS, "ref_suit_side_l.png"),[0.15, 0.00, 0.85, 0.26], [-32.0, 2.5, 84.8], [0.0, 2.5, 84.5], 66.0),
    ]),
    ("zone_02_chest", "ZONE 2: V-WING HONEYCOMB CHEST, BLUE PRISM, HINGES & ROOF DECK", [
        ("Chest Front vs TV Suit",  os.path.join(REFS, "ref_suit_front.png"), [0.14, 0.14, 0.86, 0.56], [0.0, -56.0, 65.0], [0.0, -8.0, 64.5], 55.0),
        ("Chest 3/4 vs merc_c_01",  os.path.join(EXTRA, "merc_c_01.jpg"),     [0.20, 0.08, 0.85, 0.62], [28.0, -48.0, 68.0], [0.0, -6.0, 65.0], 54.0),
        ("Roof Deck vs merc_b_15",  os.path.join(EXTRA, "merc_b_15.jpg"),     [0.05, 0.35, 0.95, 0.98], [18.0, -28.0, 102.0], [0.0, 2.0, 77.5], 55.0),
    ]),
    ("zone_03_shoulders_arms", "ZONE 3: TRAPEZOIDAL SHOULDERS, RUBY BEACON, HINGE BARREL & K-TRUSS", [
        ("Shoulder Front vs TV",    os.path.join(REFS, "ref_suit_front.png"), [0.02, 0.12, 0.50, 0.52], [-18.0, -50.0, 70.0], [-16.0, -2.0, 69.5], 54.0),
        ("Shoulder Side vs merc12", os.path.join(EXTRA, "merc_b_12.jpg"),     [0.16, 0.10, 0.86, 0.62], [-62.0, 0.0, 68.0], [-14.0, 0.0, 67.5], 54.0),
        ("Shoulder 3/4 vs merc_c1", os.path.join(EXTRA, "merc_c_01.jpg"),     [0.05, 0.12, 0.60, 0.60], [-42.0, -38.0, 72.0], [-18.0, -2.0, 70.0], 52.0),
    ]),
    ("zone_04_forearms_hands", "ZONE 4: WHITE FOREARMS, HUGE RUBY DISCS & 5-FINGER HANDS", [
        ("Arm Front vs TV Suit",    os.path.join(REFS, "ref_suit_front.png"), [0.00, 0.28, 0.42, 0.62], [-25.0, -54.0, 52.0], [-24.0, -8.0, 50.0], 54.0),
        ("Arm Side vs TV Side",     os.path.join(REFS, "ref_suit_side_l.png"),[0.28, 0.28, 0.98, 0.62], [-64.0, -10.0, 50.0], [-24.0, -10.0, 49.0], 54.0),
        ("Disc & Hand vs merc_b12", os.path.join(EXTRA, "merc_b_12.jpg"),     [0.32, 0.28, 0.94, 0.66], [-48.0, -38.0, 52.0], [-25.0, -10.0, 49.0], 52.0),
    ]),
    ("zone_05_knees_front_legs", "ZONE 5: PELVIS, PURE WHITE THIGHS, 24-TUBE KNEES & GOLD SHIN BAYS", [
        ("Legs Front vs TV Suit",   os.path.join(REFS, "ref_suit_front.png"), [0.06, 0.46, 0.94, 0.99], [0.0, -78.0, 23.0], [0.0, -2.0, 22.5], 50.0),
        ("Knees 3/4 vs merc_c_01",  os.path.join(EXTRA, "merc_c_01.jpg"),     [0.12, 0.42, 0.88, 0.98], [34.0, -68.0, 26.0], [0.0, -4.0, 24.0], 50.0),
        ("Knee Side vs TV Side",    os.path.join(REFS, "ref_suit_side_l.png"),[0.10, 0.46, 0.92, 0.78], [-66.0, -2.0, 34.0], [-15.0, -2.0, 33.5], 56.0),
    ]),
    ("zone_06_outer_shin_boots", "ZONE 6: OUTER SHIN WINDOW, SPD, WHEEL-WELL, LATCH ARM & RUBY TOES", [
        ("Shin Side vs TV Side",    os.path.join(REFS, "ref_suit_side_l.png"),[0.08, 0.50, 0.92, 0.99], [-74.0, 2.0, 20.5], [-15.0, 2.0, 20.5], 50.0),
        ("Shin Side vs merc_b_12",  os.path.join(EXTRA, "merc_b_12.jpg"),     [0.14, 0.46, 0.88, 0.98], [-68.0, -14.0, 18.0], [-16.0, 2.0, 17.5], 50.0),
        ("Boot & Toe 3/4 vs TV",    os.path.join(REFS, "ref_suit_front.png"), [0.05, 0.74, 0.55, 1.00], [-36.0, -44.0, 11.0], [-17.8, -5.0, 8.0], 54.0),
    ]),
    ("zone_07_backpack_upper", "ZONE 7: BACKPACK SKYLIGHT, ROOF TOWERS, 10-PIER CLERESTORY & SPD SHIELD", [
        ("Back Upper vs TV Back",   os.path.join(REFS, "ref_suit_back.png"),  [0.06, 0.00, 0.94, 0.50], [0.0, 68.0, 71.0], [0.0, 14.0, 71.0], 54.0),
        ("Back 3/4 vs merc_b_13",   os.path.join(EXTRA, "merc_b_13.jpg"),     [0.10, 0.04, 0.90, 0.58], [-42.0, 58.0, 72.0], [0.0, 12.0, 70.0], 52.0),
        ("Back Side vs TV Side",    os.path.join(REFS, "ref_suit_side_l.png"),[0.02, 0.02, 0.65, 0.52], [-64.0, 10.0, 70.0], [0.0, 10.0, 70.0], 54.0),
    ]),
    ("zone_08_lower_back_soles", "ZONE 8: MID-BACK THRUSTERS, REAR CALF TREADS, ROLLER HUBS & SOLES", [
        ("Legs Back vs TV Back",    os.path.join(REFS, "ref_suit_back.png"),  [0.06, 0.46, 0.94, 0.94], [0.0, 78.0, 23.0], [0.0, 4.0, 22.5], 50.0),
        ("Lower Back vs merc_b_13", os.path.join(EXTRA, "merc_b_13.jpg"),     [0.12, 0.40, 0.88, 0.96], [-36.0, 68.0, 32.0], [0.0, 6.0, 30.0], 50.0),
        ("Sole Under vs merc_b_09", os.path.join(EXTRA, "merc_b_09.jpg"),     [0.12, 0.12, 0.88, 0.88], [-34.0, -22.0, -28.0], [-17.8, 1.5, 1.0], 50.0),
    ]),
]


def blender_validate_and_slice():
    import bpy, bmesh
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    bpy.ops.wm.open_mainfile(filepath=BLEND)

    def rec(col):
        out = list(col.objects)
        for c in col.children:
            out.extend(rec(c))
        return out
    objs = [o for o in rec(bpy.data.collections["02_DekaBase_Robo"]) if o.type == "MESH"]

    min_x = min_y = min_z = 1e9
    max_x = max_y = max_z = -1e9
    zero_area = []
    lr_map = {}

    for o in objs:
        mw = o.matrix_world
        for c in o.bound_box:
            w = mw @ Vector(c)
            min_x, max_x = min(min_x, w.x), max(max_x, w.x)
            min_y, max_y = min(min_y, w.y), max(max_y, w.y)
            min_z, max_z = min(min_z, w.z), max(max_z, w.z)
        if o.name.endswith("_L") or "_L_" in o.name:
            k = o.name.replace("_L_", "_X_")
            if k.endswith("_L"):
                k = k[:-2] + "_X"
            lr_map.setdefault(k, {})["L"] = o
        elif o.name.endswith("_R") or "_R_" in o.name:
            k = o.name.replace("_R_", "_X_")
            if k.endswith("_R"):
                k = k[:-2] + "_X"
            lr_map.setdefault(k, {})["R"] = o

        bm = bmesh.new()
        bm.from_mesh(o.data)
        zf = sum(1 for f in bm.faces if f.calc_area() < 1e-6)
        bm.free()
        if zf > 0:
            zero_area.append([o.name, zf])

    max_sym_err = 0.0
    sym_issues = []
    paired_cnt = 0
    for k, pair in lr_map.items():
        if "L" in pair and "R" in pair:
            paired_cnt += 1
            ol, or_ = pair["L"], pair["R"]
            cl = sum((ol.matrix_world @ Vector(c) for c in ol.bound_box), Vector()) / 8.0
            cr = sum((or_.matrix_world @ Vector(c) for c in or_.bound_box), Vector()) / 8.0
            err = abs(cl.x + cr.x) + abs(cl.y - cr.y) + abs(cl.z - cr.z)
            max_sym_err = max(max_sym_err, err)
            if err > 0.05:
                sym_issues.append([round(err, 4), k])

    deps = bpy.context.evaluated_depsgraph_get()
    def obj_bvh(name):
        o = bpy.data.objects.get(name)
        if not o:
            return None
        eo = o.evaluated_get(deps)
        bm = bmesh.new()
        bm.from_object(eo, deps)
        bm.transform(eo.matrix_world)
        bvh = BVHTree.FromBMesh(bm)
        bm.free()
        return bvh

    clearance_checks = {}
    for a, b in [
        ("Torso_SideWall_Glass_L", "UpperArm_BlackCore_L"),
        ("Torso_SideKStrut_Dn_L", "UpperArm_BlackCore_L"),
        ("UpperArm_BlackCore_L", "Forearm_UpperWhiteCuff_L"),
        ("Shoulder_MainHull_L", "Torso_Main_Chassis"),
        ("Chest_Wing_BlackFrame_L", "Shoulder_MainHull_L"),
        ("Shin_SideLatchArm_L", "Shin_SideMicroLouver_L_0"),
        ("Forearm_CuffBlackBand_L", "Forearm_RearTread_L"),
        ("Back_FinPylon_L", "Back_FinGoldBar_L_0"),
    ]:
        ba, bb = obj_bvh(a), obj_bvh(b)
        if ba and bb:
            clearance_checks[f"{a} vs {b}"] = len(ba.overlap(bb))

    # Dump 8 geometric cross-section slices
    mesh_tris = []
    for o in objs:
        cname = o.users_collection[0].name if o.users_collection else ""
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        me.calc_loop_triangles()
        mw = eo.matrix_world
        verts = [mw @ v.co for v in me.vertices]
        tris = [(verts[lt.vertices[0]], verts[lt.vertices[1]], verts[lt.vertices[2]]) for lt in me.loop_triangles]
        eo.to_mesh_clear()
        mesh_tris.append((cname, tris))

    slices_out = []
    for ax, val, title, ur, vr in SLICES_SPEC:
        ai = {"X": 0, "Y": 1, "Z": 2}[ax]
        segs = []
        for cname, tris in mesh_tris:
            for a, b, c in tris:
                da, db, dc = a[ai] - val, b[ai] - val, c[ai] - val
                if (da > 0 and db > 0 and dc > 0) or (da < 0 and db < 0 and dc < 0):
                    continue
                pts = []
                for p0, d0, p1, d1 in ((a, da, b, db), (b, db, c, dc), (c, dc, a, da)):
                    if (d0 <= 0 < d1) or (d1 <= 0 < d0):
                        t = d0 / (d0 - d1)
                        p = p0.lerp(p1, t)
                        pts.append([round(p.x, 3), round(p.y, 3)] if ax == "Z" else [round(p.y, 3), round(p.z, 3)])
                if len(pts) == 2:
                    segs.append([cname, pts[0][0], pts[0][1], pts[1][0], pts[1][1]])
        slices_out.append({"axis": ax, "val": val, "title": title, "ur": ur, "vr": vr, "segs": segs})

    with open(os.path.join(CAD_DIR, "cad_slices.json"), "w") as f:
        json.dump(slices_out, f)

    report = {
        "total_meshes": len(objs),
        "bbox_m": {
            "X": [round(min_x, 3), round(max_x, 3), round(max_x - min_x, 3)],
            "Y": [round(min_y, 3), round(max_y, 3), round(max_y - min_y, 3)],
            "Z": [round(min_z, 3), round(max_z, 3), round(max_z - min_z, 3)],
        },
        "ground_error_m": round(abs(min_z), 4),
        "height_vs_88_5m_pct": round(abs((max_z - min_z) - 88.5) / 88.5 * 100.0, 2),
        "lr_pairs_checked": paired_cnt,
        "max_lr_symmetry_err_m": round(max_sym_err, 4),
        "lr_symmetry_issues": sym_issues[:10],
        "zero_area_face_meshes": zero_area,
        "bvh_overlap_tri_pairs": clearance_checks,
    }
    with open(os.path.join(CAD_DIR, "cad_validation_report.json"), "w") as f:
        json.dump(report, f, indent=2)
    print("CAD_VALIDATION:", json.dumps(report, indent=2))
    print("CAD_SLICES_JSON_OK")


def blender_render_zones():
    import bpy
    from mathutils import Vector

    bpy.ops.wm.open_mainfile(filepath=BLEND)
    cp = bpy.context.preferences.addons["cycles"].preferences
    cp.compute_device_type = "CUDA"
    cp.get_devices()
    for d in cp.devices:
        d.use = (d.type == "CUDA")
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "GPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 480
    scene.render.resolution_y = 480
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.use_nodes = False

    col_studio = bpy.data.collections.get("04_Studio_Cameras_Lights") or scene.collection
    cdata = bpy.data.cameras.new("Cam_Zone_Data")
    cdata.type = "PERSP"
    cdata.clip_start = 0.2
    cdata.clip_end = 4000.0
    cobj = bpy.data.objects.new("Cam_Zone", cdata)
    col_studio.objects.link(cobj)
    scene.camera = cobj

    fl = bpy.data.objects.get("Studio_Hangar_Floor")
    for zkey, _, pairs in ZONES_SPEC:
        for pidx, (plabel, _, _, loc, tgt, lens) in enumerate(pairs):
            if fl:
                fl.hide_render = ("Sole Under" in plabel)
            cdata.lens = lens
            cobj.location = loc
            cobj.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
            ren_p = os.path.join(ZONE_DIR, f"{zkey}_{pidx}.png")
            scene.render.filepath = ren_p
            bpy.ops.render.render(write_still=True)
            print(f"ZONE_REN_OK: {zkey}_{pidx}.png")
    if fl:
        fl.hide_render = False
    print("ALL_24_ZONE_RENDERS_OK")


def draw_cad_slices_pil():
    from PIL import Image, ImageDraw
    with open(os.path.join(CAD_DIR, "cad_slices.json")) as f:
        slices = json.load(f)

    cw, ch = 460, 420
    cols, rows = 4, 2
    board = Image.new("RGB", (cols * cw + 24, rows * (ch + 32) + 64), (11, 14, 20))
    bdraw = ImageDraw.Draw(board)
    bdraw.text((16, 10), "DEKABASE ROBO — CAD GEOMETRIC CROSS-SECTION SLICES (6 HORIZONTAL Z-CUTS + 2 VERTICAL X-CUTS)", fill=(255, 225, 110))
    lx = 16
    for k, col in COL_PALETTE.items():
        bdraw.rectangle([lx, 34, lx + 14, 48], fill=tuple(col))
        bdraw.text((lx + 18, 34), k, fill=(215, 225, 240))
        lx += 165

    for idx, sl in enumerate(slices):
        ax, u0, u1, v0, v1 = sl["axis"], sl["ur"][0], sl["ur"][1], sl["vr"][0], sl["vr"][1]
        segs = sl["segs"]
        im = Image.new("RGB", (cw, ch), (16, 20, 28))
        dr = ImageDraw.Draw(im)
        scale = min((cw - 40) / (u1 - u0), (ch - 40) / (v1 - v0))
        uc, vc = (u0 + u1) * 0.5, (v0 + v1) * 0.5
        def to_px(u, v):
            px = cw * 0.5 + (u - uc) * scale
            py = ch * 0.5 - (v - vc) * scale if ax == "X" else ch * 0.5 + (v - vc) * scale
            return (px, py)
        for gu in range(int(u0 // 5) * 5, int(u1) + 1, 5):
            dr.line([to_px(gu, v0), to_px(gu, v1)], fill=(36, 48, 66) if gu == 0 else (24, 30, 42), width=2 if gu == 0 else 1)
        for gv in range(int(v0 // 5) * 5, int(v1) + 1, 5):
            dr.line([to_px(u0, gv), to_px(u1, gv)], fill=(36, 48, 66) if gv == 0 else (24, 30, 42), width=2 if gv == 0 else 1)
        for cname, x0, y0, x1, y1 in segs:
            col = tuple(COL_PALETTE.get(cname, [200, 200, 200]))
            dr.line([to_px(x0, y0), to_px(x1, y1)], fill=col, width=2)
        r, c = divmod(idx, cols)
        bx = 12 + c * cw
        by = 60 + r * (ch + 32)
        bdraw.text((bx + 8, by + 6), f"{sl['title']} ({len(segs)} segs)", fill=(135, 240, 255))
        board.paste(im, (bx, by + 26))

    out_p = os.path.join(CAD_DIR, "cad_cross_sections.png")
    board.save(out_p)
    print(f"CAD_SLICES_PNG_OK: {out_p}")


def stitch_zones_pil():
    from PIL import Image, ImageDraw
    box_sz = 460
    for zkey, ztitle, pairs in ZONES_SPEC:
        row_imgs = []
        for pidx, (plabel, ref_p, crop_box, _, _, _) in enumerate(pairs):
            ren_p = os.path.join(ZONE_DIR, f"{zkey}_{pidx}.png")
            rim = Image.open(ref_p).convert("RGB")
            rw, rh = rim.size
            l, t, r, b = crop_box
            rcrop = rim.crop((int(l * rw), int(t * rh), int(r * rw), int(b * rh)))
            rcrop.thumbnail((box_sz, box_sz), Image.LANCZOS)
            r_box = Image.new("RGB", (box_sz, box_sz), (18, 22, 30))
            r_box.paste(rcrop, ((box_sz - rcrop.width) // 2, (box_sz - rcrop.height) // 2))
            nim = Image.open(ren_p).convert("RGB").resize((box_sz, box_sz), Image.LANCZOS)

            pair_im = Image.new("RGB", (box_sz * 2 + 8, box_sz + 28), (14, 17, 24))
            pdr = ImageDraw.Draw(pair_im)
            pdr.text((6, 6), f"REF: {plabel}", fill=(255, 220, 115))
            pdr.text((box_sz + 14, 6), "3D CYCLES MASTER", fill=(120, 255, 175))
            pair_im.paste(r_box, (0, 26))
            pair_im.paste(nim, (box_sz + 8, 26))
            row_imgs.append(pair_im)

        pw, ph = row_imgs[0].width, row_imgs[0].height
        sheet = Image.new("RGB", (pw + 24, len(row_imgs) * (ph + 12) + 46), (10, 12, 18))
        sdr = ImageDraw.Draw(sheet)
        sdr.text((12, 10), ztitle, fill=(135, 235, 255))
        cy = 40
        for ri in row_imgs:
            sheet.paste(ri, (12, cy))
            cy += ph + 12
        out_p = os.path.join(ZONE_DIR, f"{zkey}.png")
        sheet.save(out_p)
        print(f"ZONE_PLATE_OK: {out_p}")


if __name__ == "__main__":
    args = set(sys.argv[1:])
    if "--blender-validate" in args:
        blender_validate_and_slice()
    if "--blender-zones" in args:
        blender_render_zones()
    if "--draw-cad" in args:
        draw_cad_slices_pil()
    if "--stitch-zones" in args:
        stitch_zones_pil()
