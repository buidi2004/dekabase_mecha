#!/usr/bin/env python3
"""Stage 4 Deep Visual QA Suite:
  1. Renders 6 high-detail close-up views for EACH of the 5 vehicles (30 studio frames total):
     - Front 3/4 Matched Hero (matched to Toei TSD cutout camera angle!)
     - Front Straight-On (grilles, headlights, wheel alignment & camber)
     - Side Profile (wheelbase, wheel arches, fenders, silhouette)
     - Rear 3/4 (tailgate, diffuser, thrusters, rear lights, caps)
     - Top-Down (overall symmetry, roof sirens, rotors, decals)
     - Low-Angle Wheel & Undercarriage Macro (tire contact Z=0.000m, rims, suspension, brake calipers!)
  2. Stitches:
     - 5 individual 6-angle close-up sheets (`renders/dekaranger_robo/qa_dm01_patstriker.png`..`qa_dm05_patsignaler.png`)
     - 1 Master 5-row Side-by-Side `OFFICIAL TOEI PHOTO vs OUR 3D FRONT 3/4 vs SIDE vs REAR 3/4` board
       (`renders/dekaranger_robo/film_vs_3d_5dekamachines_qa.png`)!
"""
import json
import math
import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND_IN = os.path.join(ROOT, "blender", "dekamachines_5squad.blend")
REF_DIR = os.path.join(ROOT, "references", "dekamachines")
OUT_DIR = os.path.join(ROOT, "renders", "dekaranger_robo")
TMP_DIR = os.path.join(ROOT, "work", "tmp_dm5_deep_qa")
META_JSON = os.path.join(TMP_DIR, "meta.json")
os.makedirs(TMP_DIR, exist_ok=True)
os.makedirs(OUT_DIR, exist_ok=True)

VEH_SPECS = [
    ("DM01_PatStriker",  "qa_dm01_patstriker.png",  "TSD-PatStriker.png",  (-12.5, -13.5, 6.2)),
    ("DM02_PatGyror",    "qa_dm02_patgyror.png",    "TSD-PatGyrer.png",    (-12.5, -13.8, 6.6)),
    ("DM03_PatRailer",   "qa_dm03_patrailer.png",   "TSD-PatTrailer.png",  (-13.5, -14.2, 6.0)),
    ("DM04_PatArmor",    "qa_dm04_patarmor.png",    "TSD-PatArmor.png",    (-11.8, -13.2, 5.8)),
    ("DM05_PatSignaler", "qa_dm05_patsignaler.png", "TSD-PatSigner.png",   (+11.2, -12.0, 5.5)),
]

if "--stitch" not in sys.argv:
    import bpy
    from mathutils import Vector
else:
    from PIL import Image, ImageDraw, ImageFont


def look_at(cam_obj, pos, target):
    cam_obj.location = Vector(pos)
    direction = Vector(target) - Vector(pos)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def render_all():
    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = 560
    sc.render.resolution_y = 380
    sc.render.image_settings.file_format = "PNG"

    sc.world = bpy.data.worlds.new("StudioQAWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.14, 0.17, 0.22, 1.0)
        bg.inputs[1].default_value = 1.35

    # Studio tarmac floor at exact Z=0.000m
    bpy.ops.mesh.primitive_plane_add(size=140.0, location=(0.0, 0.0, 0.0))
    gnd = bpy.context.active_object
    gnd.name = "_QA_StudioFloor"
    gm = bpy.data.materials.new("_QA_Tarmac")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.11, 0.13, 0.16, 1.0)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.65
    gnd.data.materials.append(gm)

    # 3-Point Tokusatsu Studio Lighting (Key + Fill + Rear Rim so REAR faces shine cleanly too!)
    for nm, rot, en in [("KeySun", (44, 0, -34), 3.4), ("FillSun", (48, 0, 142), 2.2), ("RimSun", (35, 0, 180), 1.6)]:
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy = en
        lo = bpy.data.objects.new(nm, ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)
        sc.collection.objects.link(lo)

    cam_d = bpy.data.cameras.new("StudioCam")
    cam_d.lens = 46.0
    cam_o = bpy.data.objects.new("StudioCam", cam_d)
    sc.collection.objects.link(cam_o)
    sc.camera = cam_o

    def set_tree_hide(root, hide):
        root.hide_render = hide
        for c in root.children:
            set_tree_hide(c, hide)

    meta = {"vehicles": []}
    for vn, out_fn, ref_fn, hero_off in VEH_SPECS:
        vroot = bpy.data.objects[vn]
        for vn2, _, _, _ in VEH_SPECS:
            set_tree_hide(bpy.data.objects[vn2], vn2 != vn)
        cx = vroot.location.x
        views = [
            ("FRONT 3/4 (MATCHED)", hero_off,              (0.0, -0.4, 2.3), 46.0),
            ("FRONT STRAIGHT",      (0.0, -17.5, 3.0),     (0.0, -0.8, 2.3), 48.0),
            ("SIDE PROFILE",        (+23.5, 0.0, 2.9),     (0.0,  0.0, 2.3), 46.0),
            ("REAR 3/4",            (+12.8, +15.0, 6.2),   (0.0, +0.4, 2.3), 46.0),
            ("TOP-DOWN",            (0.0, -0.8, 35.5),     (0.0,  0.0, 1.5), 42.0),
            ("LOW WHEEL MACRO",     (-9.4, -7.8, 1.40),    (-1.4, -2.5, 1.40), 54.0),
        ]
        vmap = {}
        for vlabel, off, tgt_off, lens in views:
            cam_d.lens = lens
            look_at(cam_o, (cx + off[0], off[1], off[2]), (cx + tgt_off[0], tgt_off[1], tgt_off[2]))
            slug = vlabel.lower().replace(" ", "_").replace("/", "").replace("(", "").replace(")", "")
            p_out = os.path.join(TMP_DIR, f"{vn}_{slug}.png")
            sc.render.filepath = p_out
            bpy.ops.render.render(write_still=True)
            vmap[vlabel] = p_out
        meta["vehicles"].append({"name": vn, "out_fn": out_fn, "ref_fn": ref_fn, "views": [v[0] for v in views], "imgs": vmap})

    with open(META_JSON, "w") as f:
        json.dump(meta, f, indent=2)
    print("RENDERED_30_DEEP_QA_VIEWS_OK")


def stitch():
    with open(META_JSON, "r") as f:
        meta = json.load(f)
    with open(os.path.join(ROOT, "work", "dekamachines_5sep_audit.json"), "r") as f:
        audit = json.load(f)
    try:
        ft = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 21)
        fl = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 14)
    except Exception:
        ft = fl = ImageFont.load_default()

    # 1. Stitch 5 Individual 6-Angle Deep Inspection Sheets (3x2 grid @ 560x380 each -> 1712x876!)
    W, H, pad, hdr, bar = 560, 380, 10, 48, 26
    for v in meta["vehicles"]:
        vn = v["name"]
        ai = audit["vehicles"][vn]
        sheet = Image.new("RGB", (3*W + 4*pad, hdr + 2*(H+bar) + 3*pad), (10, 14, 22))
        dr = ImageDraw.Draw(sheet)
        dr.text((pad, 12), f"{vn} — 6-ANGLE DEEP AUDIT ({ai['width_m']}W x {ai['length_m']}L x {ai['height_m']}H m | {ai['tris']} tris | {len(ai['materials'])} mats | Z0={ai['z_min']})", fill=(96, 246, 255), font=ft)
        for idx, vl in enumerate(v["views"]):
            c, r = idx % 3, idx // 3
            x = pad + c*(W+pad); y = hdr + pad + r*(H+bar+pad)
            dr.rectangle([x, y, x+W, y+bar], fill=(20, 28, 42))
            dr.text((x+8, y+5), vl, fill=(255, 226, 98), font=fl)
            sheet.paste(Image.open(v["imgs"][vl]).convert("RGB"), (x, y+bar))
        out_p = os.path.join(OUT_DIR, v["out_fn"])
        sheet.save(out_p)
        print("SAVED_SINGLE_QA:", out_p)

    # 2. Stitch Master 5-Row Side-by-Side `OFFICIAL TOEI PHOTO vs 3D FRONT 3/4 vs SIDE vs REAR 3/4` Board!
    CW, CH = 460, 312
    board = Image.new("RGB", (4*CW + 5*pad, hdr + 5*(CH+bar) + 6*pad), (10, 14, 22))
    dr = ImageDraw.Draw(board)
    dr.text((pad, 12), "DEEP AUDIT — OFFICIAL TOEI DEKARANGER STUDIO PHOTOS vs OUR 5 SEPARATED & REBUILT 3D DEKAMACHINES", fill=(96, 246, 255), font=ft)
    for r, v in enumerate(meta["vehicles"]):
        vn = v["name"]
        ai = audit["vehicles"][vn]
        cols_data = [
            (f"TOEI OFFICIAL REF · {v['ref_fn']}", os.path.join(REF_DIR, v["ref_fn"]), True),
            (f"3D FRONT 3/4 · {vn} ({ai['tris']} tris)", v["imgs"]["FRONT 3/4 (MATCHED)"], False),
            (f"3D SIDE PROFILE ({ai['width_m']}x{ai['length_m']}x{ai['height_m']}m)", v["imgs"]["SIDE PROFILE"], False),
            (f"3D REAR 3/4 · CAPS & LIGHTS", v["imgs"]["REAR 3/4"], False),
        ]
        for c, (label, path, is_ref) in enumerate(cols_data):
            x = pad + c*(CW+pad); y = hdr + pad + r*(CH+bar+pad)
            dr.rectangle([x, y, x+CW, y+bar], fill=(28, 22, 38) if is_ref else (18, 28, 42))
            dr.text((x+8, y+5), label, fill=(255, 210, 90) if is_ref else (110, 248, 200), font=fl)
            im = Image.open(path).convert("RGB")
            im.thumbnail((CW, CH), Image.Resampling.LANCZOS)
            tile = Image.new("RGB", (CW, CH), (8, 10, 14) if is_ref else (18, 22, 30))
            tile.paste(im, ((CW - im.width)//2, (CH - im.height)//2))
            board.paste(tile, (x, y+bar))
    out_master = os.path.join(OUT_DIR, "film_vs_3d_5dekamachines_qa.png")
    board.save(out_master)
    print("SAVED_MASTER_COMPARISON:", out_master)


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch()
    else:
        render_all()
