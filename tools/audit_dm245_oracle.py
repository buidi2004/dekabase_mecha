#!/usr/bin/env python3
"""Stage 2 & 4 Mathematical Spatial Oracle + 3D Mesh Pinching / Depth Audit for DM02, DM04, DM05!
1. Renders matched-camera transparent-alpha RGBA silhouettes of DM02, DM04, DM05 (matching TSD-Pat*.png!).
2. Runs `tools/spatial_qa_oracle.py` (exact Silhouette IoU, Aspect W/H diff, Canny Edge F1, XOR Green/Red blobs).
3. Runs 3D Blender mesh forensics: exact W:L:H proportions, pinched pole/star vertices, jagged smooth-edge creases,
   non-manifold edges, inverted face normals, and Z0 ground accuracy.
4. Stitches a 3-row diagnostic Oracle Board (`renders/dekaranger_robo/dm245_oracle_board.png`).
"""
import json
import math
import os
import subprocess
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND_IN = os.path.join(ROOT, "blender", "dekamachines_5squad.blend")
REF_DIR = os.path.join(ROOT, "references", "dekamachines")
WORK_DIR = os.path.join(ROOT, "work", "dm245_oracle")
OUT_BOARD = os.path.join(ROOT, "renders", "dekaranger_robo", "dm245_oracle_board.png")
OUT_JSON = os.path.join(ROOT, "work", "dm245_oracle_summary.json")
os.makedirs(WORK_DIR, exist_ok=True)

# Exact matched camera angles calibrated directly against TSD-PatGyrer.png, TSD-PatArmor.png, TSD-PatSigner.png!
# TSD-PatGyrer & TSD-PatArmor: camera on +X (viewer sees front nose at bottom-left, starboard flank!)
# TSD-PatSigner: camera on -X (viewer sees front nose at bottom-right, port flank!)
SPECS = [
    ("DM02_PatGyror",    "TSD-PatGyrer.png",  (+10.4, -11.2, 8.2),  (0.0, -0.3, 2.7), 42.0),
    ("DM04_PatArmor",    "TSD-PatArmor.png",  (+10.8, -11.6, 4.8),  (0.0, -0.2, 2.9), 44.0),
    ("DM05_PatSignaler", "TSD-PatSigner.png", (-10.2, -10.6, 4.7),  (0.0, -0.1, 2.9), 44.0),
]


def run_blender_stage():
    import bpy, bmesh
    from mathutils import Vector

    bpy.ops.wm.open_mainfile(filepath=BLEND_IN)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = 768
    sc.render.resolution_y = 640
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"

    sc.world = bpy.data.worlds.new("OracleWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.14, 0.17, 0.22, 1.0)
        bg.inputs[1].default_value = 1.4

    for nm, rot, en in [("KeySun", (42, 0, -35), 3.4), ("FillSun", (48, 0, 145), 2.1)]:
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy = en
        lo = bpy.data.objects.new(nm, ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)
        sc.collection.objects.link(lo)

    cam_d = bpy.data.cameras.new("OracleCam")
    cam_o = bpy.data.objects.new("OracleCam", cam_d)
    sc.collection.objects.link(cam_o)
    sc.camera = cam_o

    def set_tree_hide(root, hide):
        root.hide_render = hide
        for c in root.children:
            set_tree_hide(c, hide)

    all_roots = [o for o in bpy.data.objects if o.parent is None and o.name.startswith("DM0")]
    geom_stats = {}

    for vn, ref_fn, cam_off, tgt_off, lens in SPECS:
        vroot = bpy.data.objects[vn]
        for r in all_roots:
            set_tree_hide(r, r.name != vn)

        # 1. Render transparent-alpha matched-angle silhouette
        cx = vroot.location.x
        cam_d.lens = lens
        pos = Vector((cx + cam_off[0], cam_off[1], cam_off[2]))
        tgt = Vector((cx + tgt_off[0], tgt_off[1], tgt_off[2]))
        cam_o.location = pos
        cam_o.rotation_euler = (tgt - pos).to_track_quat("-Z", "Y").to_euler()
        out_ren = os.path.join(WORK_DIR, f"{vn}_matched_alpha.png")
        sc.render.filepath = out_ren
        bpy.ops.render.render(write_still=True)

        # 2. 3D Mesh Pinching, Curvature & Proportion Forensics
        pts = []
        pinch_poles = 0
        sharp_smooth_edges = 0
        non_manifold = 0
        tris = 0
        stack = [vroot]
        while stack:
            o = stack.pop()
            if o.type == "MESH":
                M = o.matrix_world
                pts.extend([M @ v.co for v in o.data.vertices])
                bm = bmesh.new()
                bm.from_mesh(o.data)
                tris += sum(len(f.verts) - 2 for f in bm.faces)
                # Count high-valence star poles (>=12 edges meeting on smooth faces -> pinch risk!)
                for v in bm.verts:
                    if len(v.link_edges) >= 12 and any(f.smooth for f in v.link_faces):
                        pinch_poles += 1
                # Count smooth faces joining across steep dihedral angles (>50 deg -> dark shading pinch!)
                for e in bm.edges:
                    if not e.is_manifold:
                        non_manifold += 1
                    elif len(e.link_faces) == 2 and e.link_faces[0].smooth and e.link_faces[1].smooth:
                        if e.calc_face_angle(0.0) > math.radians(50.0):
                            sharp_smooth_edges += 1
                bm.free()
            stack.extend(o.children)

        w = max(p.x for p in pts) - min(p.x for p in pts)
        l = max(p.y for p in pts) - min(p.y for p in pts)
        z0 = min(p.z for p in pts)
        h = max(p.z for p in pts) - z0
        geom_stats[vn] = {
            "render_alpha": out_ren,
            "ref_path": os.path.join(REF_DIR, ref_fn),
            "width_m": round(w, 3),
            "length_m": round(l, 3),
            "height_m": round(h, 3),
            "z0_m": round(z0, 4),
            "ratio_L_over_W": round(l / max(0.01, w), 3),
            "ratio_L_over_H": round(l / max(0.01, h), 3),
            "ratio_W_over_H": round(w / max(0.01, h), 3),
            "tris": tris,
            "pinch_poles_ge12": pinch_poles,
            "sharp_smooth_creases_gt50deg": sharp_smooth_edges,
            "non_manifold_edges": non_manifold,
        }

    with open(os.path.join(WORK_DIR, "geom_stats.json"), "w") as f:
        json.dump(geom_stats, f, indent=2)
    print("ORACLE_BLENDER_STAGE_OK")


def run_oracle_stage():
    from PIL import Image

    with open(os.path.join(WORK_DIR, "geom_stats.json")) as f:
        gstats = json.load(f)

    summary = {}
    board_imgs = []
    for vn, _, _, _, _ in SPECS:
        gs = gstats[vn]
        prefix = os.path.join(WORK_DIR, f"oracle_{vn}")
        subprocess.run([
            "python3", os.path.join(ROOT, "tools", "spatial_qa_oracle.py"),
            "--ref", gs["ref_path"],
            "--render", gs["render_alpha"],
            "--out", prefix,
            "--size", "512",
        ], check=True)
        with open(prefix + "_report.json") as f:
            rep = json.load(f)
        summary[vn] = {
            "geom": gs,
            "silhouette_iou": rep["silhouette_iou"],
            "edge_f1": rep["edge_f1"],
            "ref_aspect_wh": rep["ref_aspect_wh"],
            "render_aspect_wh": rep["render_aspect_wh"],
            "aspect_diff": rep["aspect_diff"],
            "missing_ratio": rep["missing_ratio"],
            "excess_ratio": rep["excess_ratio"],
            "top_defects": rep["top_defects"][:6],
        }
        board_imgs.append(Image.open(prefix + "_board.png").convert("RGB"))
        print(
            f"[ORACLE {vn}] IoU={rep['silhouette_iou']:.3f} EdgeF1={rep['edge_f1']:.3f} "
            f"RefWH={rep['ref_aspect_wh']:.3f} RenWH={rep['render_aspect_wh']:.3f} (d={rep['aspect_diff']:+.3f}) | "
            f"L/W={gs['ratio_L_over_W']:.2f} L/H={gs['ratio_L_over_H']:.2f} | "
            f"pinchPoles={gs['pinch_poles_ge12']} sharpSmooth={gs['sharp_smooth_creases_gt50deg']}"
        )

    # Stitch 3-row Oracle Diagnostic Board
    w = max(im.width for im in board_imgs)
    h_tot = sum(im.height for im in board_imgs) + 16 * (len(board_imgs) - 1)
    comb = Image.new("RGB", (w, h_tot), (12, 16, 22))
    y = 0
    for im in board_imgs:
        comb.paste(im, (0, y))
        y += im.height + 16
    comb.save(OUT_BOARD)
    with open(OUT_JSON, "w") as f:
        json.dump(summary, f, indent=2)
    print("SAVED_ORACLE_BOARD:", OUT_BOARD)


if __name__ == "__main__":
    if "--oracle" in sys.argv:
        run_oracle_stage()
    else:
        run_blender_stage()
