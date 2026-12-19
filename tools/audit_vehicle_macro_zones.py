#!/usr/bin/env python3
"""Per-Vehicle 6-Zone Zoomed Macro + Wireframe Topology + Spatial Oracle Forensic Audit Tool!
Inspects ONE vehicle at a time down to individual layers, carved panel seams, transparent crystal
siren internals, wheel arches, and triangle/quad topology against zoomed 3K Toei studio references!

Usage:
  blender --background --python tools/audit_vehicle_macro_zones.py -- --blend <file.blend> --vehicle DM04_PatArmor --ref TSD-PatArmor.png
"""

import json
import math
import os
import subprocess
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
REF_DIR = os.path.join(ROOT, "references", "dekamachines")
OUT_DIR = os.path.join(ROOT, "renders", "dekaranger_robo", "pro_macro_qa")
WORK_DIR = os.path.join(ROOT, "work", "pro_macro_tmp")
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(WORK_DIR, exist_ok=True)

# Exact per-vehicle camera presets for 6 zoomed forensic macro zones + matched 3/4 silhouette!
# Tuple: (zone_label, cam_offset_xyz, target_offset_xyz, lens_mm)
VEHICLE_ZONES = {
    "DM04_PatArmor": {
        "ref": "TSD-PatArmor.png",
        "matched": ((+10.8, -11.6, 4.8), (0.0, -0.2, 3.0), 44.0),
        "zones": [
            ("1_FRONT_34_HERO",      (+10.4, -11.2, 4.7), (0.0, -0.1, 3.0), 44.0),
            ("2_NOSE_C_JAW_LAMPS",   (+3.2,  -10.2, 2.3), (0.4, -4.6, 1.9), 58.0),
            ("3_CAB_VISOR_SIDE4",    (+7.4,  -4.6,  5.3), (0.5, +0.2, 4.7), 56.0),
            ("4_ROOF_DRUMS_BEACONS", (+6.8,  -4.8,  7.4), (0.6, +2.0, 5.4), 56.0),
            ("5_SPONSON_WHEEL_MACRO",(+8.4,  -1.8,  1.8), (2.4, -1.6, 1.7), 54.0),
            ("6_REAR_34_TAILS",      (+9.4,  +10.8, 5.4), (0.0, +1.0, 3.3), 45.0),
        ],
    },
    "DM05_PatSignaler": {
        "ref": "TSD-PatSigner.png",
        "matched": ((-11.6, -13.4, 6.2), (0.0, -0.05, 2.95), 55.0),
        "zones": [
            ("1_FRONT_34_HERO",      (-9.8,  -10.2, 4.6), (0.0, -0.1, 3.0), 44.0),
            ("2_NOSE_CRESCENT_BELT", (-3.2,  -9.6,  2.5), (-0.2,-3.8, 2.1), 58.0),
            ("3_GREENHOUSE_SHIELD",  (-5.6,  -7.8,  5.5), (0.0, -1.5, 4.3), 56.0),
            ("4_CRYSTAL_SIREN_ARCH", (-6.2,  -3.6,  7.2), (0.0, +0.6, 5.6), 58.0),
            ("5_BALLOON_TIRE_DOOR5", (-8.6,  -0.6,  2.0), (-2.0,-0.4, 2.0), 54.0),
            ("6_REAR_34_SPOILER",    (-8.8,  +9.8,  5.2), (0.0, +0.6, 3.4), 45.0),
        ],
    },
    "DM02_PatGyror": {
        "ref": "TSD-PatGyrer.png",
        "matched": ((+10.4, -11.2, 8.2), (0.0, -0.3, 2.7), 42.0),
        "zones": [
            ("1_FRONT_34_HERO",      (+10.4, -11.2, 8.2), (0.0, -0.3, 2.7), 42.0),
            ("2_NOSE_VISOR_GEAR",    (+4.8,  -10.6, 2.8), (0.0, -4.4, 2.2), 56.0),
            ("3_CANOPY_PYLON_SHIELD",(+6.8,  -5.4,  4.8), (0.6, -2.2, 3.5), 56.0),
            ("4_VTOL_DRUM_INTAKE",   (+8.2,  -7.0,  5.2), (2.2, -0.4, 3.1), 54.0),
            ("5_CRYSTAL_SIREN_VTAIL",(+6.6,  +6.8,  7.2), (0.0, +2.4, 4.6), 54.0),
            ("6_REAR_34_THRUSTERS",  (+9.2,  +10.8, 5.4), (0.0, +1.2, 3.2), 45.0),
        ],
    },
    "DM03_PatRailer": {
        "ref": "TSD-PatTrailer.png",
        "matched": ((+14.2, -14.8, 5.8), (0.0, +0.4, 3.1), 44.0),
        "zones": [
            ("1_FRONT_34_HERO",      (+14.2, -14.8, 5.8), (0.0, +0.4, 3.1), 44.0),
            ("2_CAB_GRILLE_6LAMPS",  (+5.2,  -14.6, 2.6), (0.0, -7.2, 2.2), 54.0),
            ("3_CAB_WINDSHIELD_ROOF",(+7.2,  -10.2, 5.6), (0.0, -5.6, 4.0), 54.0),
            ("4_TRAILER_BAYS_SHIELD",(+10.8, -0.8,  4.4), (+2.6,+1.8, 3.8), 54.0),
            ("5_10WHEELS_HUBCAPS",   (+10.6, -3.0,  1.6), (+2.4,-0.8, 1.3), 56.0),
            ("6_REAR_34_SIREN_DOORS",(+11.2, +14.8, 6.2), (0.0, +4.0, 3.6), 45.0),
        ],
    },
    "DM01_PatStriker": {
        "ref": "TSD-PatStriker.png",
        "matched": ((+11.2, -12.4, 8.2), (0.0, -0.2, 2.1), 44.0),
        "zones": [
            ("1_FRONT_34_HERO",      (+11.2, -12.4, 7.6), (0.0, -0.2, 2.1), 44.0),
            ("2_NOSE_7SLOT_LAMPS",   (+4.4,  -11.8, 2.4), (0.0, -5.8, 1.5), 56.0),
            ("3_CANOPY_SHIELD_SIREN",(+6.4,  -6.2,  5.2), (0.0, -0.2, 3.2), 56.0),
            ("4_FENDER_6WHEELS",     (+9.8,  -3.2,  1.8), (+2.4,-2.0, 1.4), 54.0),
            ("5_REAR_WING_HAUNCH",   (+8.2,  +7.8,  4.4), (0.0, +3.6, 2.6), 54.0),
            ("6_REAR_34_DIFFUSER",   (+9.6,  +11.6, 4.6), (0.0, +1.8, 2.1), 45.0),
        ],
    },
}


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = {"blend": os.path.join(ROOT, "blender", "dekamachines_5squad.blend"), "vehicle": "DM04_PatArmor"}
    for i in range(len(argv) - 1):
        if argv[i] == "--blend":
            out["blend"] = argv[i + 1]
        elif argv[i] == "--vehicle":
            out["vehicle"] = argv[i + 1]
    return out


def run():
    import bpy, bmesh
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    args = parse_args()
    vn = args["vehicle"]
    spec = VEHICLE_ZONES[vn]
    bpy.ops.wm.open_mainfile(filepath=args["blend"])

    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = 900
    sc.render.resolution_y = 660
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.08

    # Studio 3-point lighting with crisp specular reflections + raking bevel highlight!
    sc.world = bpy.data.worlds.new("MacroStudioWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.14, 0.16, 0.21, 1.0)
        bg.inputs[1].default_value = 0.95

    for o in list(bpy.data.objects):
        if o.type in ("LIGHT", "CAMERA") or o.name.startswith("_StudioFloor"):
            bpy.data.objects.remove(o, do_unlink=True)

    for nm, lt, pos, rot, en, sz, col_rgb in [
        ("KeySun",  "SUN",  (0, 0, 15),    (46, 8, -32),  3.4, 0.0, (1.00, 0.98, 0.94)),
        ("FillArea","AREA", (-14, -12, 8), (62, 0, -48),  900, 9.0, (0.86, 0.93, 1.00)),
        ("RimArea", "AREA", (0, +16, 9),   (56, 0, 180), 1200, 10.0,(0.96, 0.98, 1.00)),
    ]:
        ld = bpy.data.lights.new(nm, lt)
        ld.energy = en
        ld.color = col_rgb
        if lt == "AREA":
            ld.size = sz
        lo = bpy.data.objects.new(nm, ld)
        lo.location = Vector(pos)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)
        sc.collection.objects.link(lo)

    # Isolate target vehicle
    vroot = bpy.data.objects[vn]
    cx = vroot.location.x
    for o in bpy.data.objects:
        if o.parent is None and o.name.startswith("DM0"):
            hide = (o.name != vn)
            q = [o]
            while q:
                c = q.pop()
                c.hide_render = hide
                q.extend(c.children)

    # Studio dark-slate reflective floor at Z = -0.008
    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(cx, 0.0, -0.008))
    fl = bpy.context.active_object
    fl.name = "_StudioFloor"
    fm = bpy.data.materials.new("_StudioFloorMat")
    fm.use_nodes = True
    bsdf = fm.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.11, 0.125, 0.15, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.32
    fl.data.materials.append(fm)

    cam_d = bpy.data.cameras.new("MacroCam")
    cam_o = bpy.data.objects.new("MacroCam", cam_d)
    sc.collection.objects.link(cam_o)
    sc.camera = cam_o

    # 1. Transparent alpha matched-angle shot for Spatial QA Oracle
    fl.hide_render = True
    sc.render.film_transparent = True
    sc.render.image_settings.color_mode = "RGBA"
    m_pos, m_tgt, m_lens = spec["matched"]
    cam_d.lens = m_lens
    p0 = Vector((cx + m_pos[0], m_pos[1], m_pos[2]))
    t0 = Vector((cx + m_tgt[0], m_tgt[1], m_tgt[2]))
    cam_o.location = p0
    cam_o.rotation_euler = (t0 - p0).to_track_quat("-Z", "Y").to_euler()
    alpha_path = os.path.join(WORK_DIR, f"{vn}_matched_alpha.png")
    sc.render.filepath = alpha_path
    bpy.ops.render.render(write_still=True)

    # 2. Render 6 zoomed close-up studio macro shots
    fl.hide_render = False
    sc.render.film_transparent = False
    sc.render.image_settings.color_mode = "RGB"
    shot_paths = []
    for zname, c_off, t_off, lens in spec["zones"]:
        cam_d.lens = lens
        pos = Vector((cx + c_off[0], c_off[1], c_off[2]))
        tgt = Vector((cx + t_off[0], t_off[1], t_off[2]))
        cam_o.location = pos
        cam_o.rotation_euler = (tgt - pos).to_track_quat("-Z", "Y").to_euler()
        sp = os.path.join(WORK_DIR, f"{vn}_{zname}.png")
        sc.render.filepath = sp
        bpy.ops.render.render(write_still=True)
        shot_paths.append((zname, sp))

    # 3. Deep Per-Triangle, Quad-Ratio, Pinch-Pole, SharpSmooth & BVH Forensics!
    pts, static_objs, wheel_objs, rotor_objs = [], [], [], []
    tris = quads = ngons = zero_tris = pinch_poles = sharp_smooth = 0
    mats_used = set()
    q = [vroot]
    while q:
        o = q.pop()
        if o.type == "MESH":
            M = o.matrix_world
            pts.extend([M @ v.co for v in o.data.vertices])
            for m in o.data.materials:
                if m:
                    mats_used.add(m.name)
            if o.name.startswith("Wheel_"):
                wheel_objs.append(o)
            elif o.name.startswith("Rotor_"):
                rotor_objs.append(o)
            elif not o.name.startswith("Afterburner_"):
                static_objs.append(o)
            bm = bmesh.new()
            bm.from_mesh(o.data)
            for f in bm.faces:
                nv = len(f.verts)
                tris += nv - 2
                if nv == 4:
                    quads += 1
                elif nv > 4:
                    ngons += 1
                if f.calc_area() < 1e-7:
                    zero_tris += 1
            for v in bm.verts:
                if len(v.link_edges) >= 12 and any(f.smooth for f in v.link_faces):
                    pinch_poles += 1
            for e in bm.edges:
                if len(e.link_faces) == 2 and e.link_faces[0].smooth and e.link_faces[1].smooth:
                    if e.calc_face_angle(0.0) > math.radians(50.0):
                        sharp_smooth += 1
            bm.free()
        q.extend(o.children)

    def mk_bvh(objs):
        bm = bmesh.new()
        for o in objs:
            t = bmesh.new(); t.from_mesh(o.data)
            bmesh.ops.transform(t, matrix=o.matrix_world, verts=t.verts[:])
            me = bpy.data.meshes.new("_b"); t.to_mesh(me); t.free()
            bm.from_mesh(me); bpy.data.meshes.remove(me)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bvh = BVHTree.FromBMesh(bm); bm.free(); return bvh

    sb = mk_bvh(static_objs)
    bvh_w = {w.name: len(sb.overlap(mk_bvh([w]))) for w in sorted(wheel_objs, key=lambda x: x.name)}
    bvh_r = {r.name: len(sb.overlap(mk_bvh([r]))) for r in sorted(rotor_objs, key=lambda x: x.name)}

    w = max(p.x for p in pts) - min(p.x for p in pts)
    l = max(p.y for p in pts) - min(p.y for p in pts)
    z0 = min(p.z for p in pts)
    h = max(p.z for p in pts) - z0

    # Run Spatial QA Oracle on matched silhouette
    oracle_pref = os.path.join(WORK_DIR, f"{vn}_oracle")
    ref_path = os.path.join(REF_DIR, spec["ref"])
    subprocess.run([
        "python3", os.path.join(ROOT, "tools", "spatial_qa_oracle.py"),
        "--ref", ref_path, "--render", alpha_path, "--out", oracle_pref, "--size", "512",
    ], check=True)
    with open(oracle_pref + "_report.json") as f:
        orep = json.load(f)

    report = {
        "vehicle": vn,
        "dims_m": [round(w, 3), round(l, 3), round(h, 3)],
        "z0_m": round(z0, 4),
        "tris": tris,
        "quads": quads,
        "ngons": ngons,
        "zero_area_faces": zero_tris,
        "pinch_poles": pinch_poles,
        "sharp_smooth_gt50": sharp_smooth,
        "materials": sorted(mats_used),
        "bvh_wheels": bvh_w,
        "bvh_rotors": bvh_r,
        "oracle_iou": orep["silhouette_iou"],
        "oracle_edge_f1": orep["edge_f1"],
        "oracle_aspect_diff": orep["aspect_diff"],
    }
    rep_path = os.path.join(OUT_DIR, f"{vn}_pro_report.json")
    with open(rep_path, "w") as f:
        json.dump(report, f, indent=2)

    # Stitch 2x4 Master Forensic Board: Row 0 = Ref + Matched 3D + Oracle XOR + Oracle Edge; Rows 1-2 = 6 Zoomed Macro Zones!
    out_png = os.path.join(OUT_DIR, f"{vn}_pro_6zone_qa.png")
    stitch_py = f"""
from PIL import Image, ImageDraw
ref_im = Image.open({ref_path!r}).convert("RGB")
ob_im  = Image.open({oracle_pref + '_board.png'!r}).convert("RGB")
shots  = {shot_paths!r}
tw, th = 900, 660
sheet = Image.new("RGB", (tw * 3, th * 3 + 80), (12, 16, 22))
dr = ImageDraw.Draw(sheet)
hdr = "{vn} PRO 3D 6-ZONE MACRO QA | {w:.2f}W x {l:.2f}L x {h:.2f}H m | Z0={z0:+.4f} | tris={tris} | pinch={pinch_poles} | sharp={sharp_smooth} | IoU={orep['silhouette_iou']:.3f} | mats={len(mats_used)}"
dr.rectangle([0, 0, tw * 3, 76], fill=(18, 24, 34))
dr.text((24, 24), hdr, fill=(252, 214, 72))
# Top row: Official 3K Studio Prop (left) + Oracle 4-panel strip scaled across right 2/3!
ref_r = ref_im.copy(); ref_r.thumbnail((tw - 20, th - 20))
sheet.paste(ref_r, ((tw - ref_r.width)//2, 80 + (th - ref_r.height)//2))
dr.rectangle([10, 90, 320, 122], fill=(8,12,18)); dr.text((18, 98), "OFFICIAL 3K TOEI STUDIO PROP", fill=(100, 235, 160))
ob_r = ob_im.resize((tw * 2 - 20, int(ob_im.height * (tw * 2 - 20) / ob_im.width)))
if ob_r.height > th - 20:
    ob_r = ob_im.resize((int(ob_im.width * (th - 20) / ob_im.height), th - 20))
sheet.paste(ob_r, (tw + (tw * 2 - ob_r.width)//2, 80 + (th - ob_r.height)//2))
# Rows 1-2: 6 zoomed close-up macro zones
for idx, (zn, sp) in enumerate(shots):
    col_i, row_i = idx % 3, 1 + idx // 3
    px, py = col_i * tw, 80 + row_i * th
    im = Image.open(sp).convert("RGB").resize((tw, th))
    sheet.paste(im, (px, py))
    dr.rectangle([px + 10, py + 10, px + 340, py + 42], fill=(8, 12, 18))
    dr.text((px + 18, py + 18), zn, fill=(250, 210, 72))
sheet.save({out_png!r})
print("SAVED_PRO_6ZONE_QA ->", {out_png!r})
"""
    subprocess.run(["python3", "-c", stitch_py], check=True)
    print(f"PRO_AUDIT_OK {vn}: dims={report['dims_m']} Z0={z0:+.4f} tris={tris} quads={quads} ngons={ngons} pinch={pinch_poles} sharp={sharp_smooth} IoU={orep['silhouette_iou']:.3f} BVH_W={bvh_w} BVH_R={bvh_r}")


if __name__ == "__main__":
    run()
