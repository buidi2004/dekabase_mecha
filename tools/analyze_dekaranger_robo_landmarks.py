#!/usr/bin/env python3
"""Stage 1-2: Analyze `Delta Squad Megazord.obj` -> exact 45.0m 3D landmarks (`work/dekaranger_robo_landmarks.json`)
AND convert Legacy Wars Megazord textures into clean glTF 2.0 PBR (`Albedo + ORM + Normal + Tokusatsu Emissive`)!

Exact verified scale:
  - Raw head crown Z = 3.7747, raw sole Z_min = -0.0400 -> H_head = 3.8147u
  - Target head height = 45.000m -> scale = 11.79647 (PatArmor/PatSignaler shoulder crest = 45.67m!)
  - Ground sole locked to Z = 0.000m, X-centered, -Y forward (glTF export rotates to +Z -> Godot rotate_y_180 -> -Z!).
"""

import json
import os
import sys
import numpy as np

if "--textures-only" not in sys.argv:
    import bpy
    import bmesh
    from mathutils import Vector

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

ROOT = "/home/buidi/Documents/dekabase_mecha"
SRC_DIR = os.path.join(ROOT, "work", "src_dekaranger_robo")
SRC_OBJ = os.path.join(SRC_DIR, "Delta Squad Megazord.obj")
TEX_DIR = os.path.join(ROOT, "assets", "textures", "dekaranger_robo")
OUT_JSON = os.path.join(ROOT, "work", "dekaranger_robo_landmarks.json")
os.makedirs(TEX_DIR, exist_ok=True)


def convert_textures():
    """Convert Legacy Wars Megazord & Sword/Blaster textures -> clean glTF 2.0 PBR + Tokusatsu Emissive."""
    print("=== Stage 2: Converting Dekaranger Robo Textures -> glTF 2.0 PBR + Emissive ===")

    def proc_pair(prefix_src, prefix_out, size_d, size_orm, is_body=True):
        im_d = Image.open(os.path.join(SRC_DIR, f"{prefix_src}_D.png")).convert("RGB")
        im_n = Image.open(os.path.join(SRC_DIR, f"{prefix_src}_N.png")).convert("RGB")
        im_s = Image.open(os.path.join(SRC_DIR, f"{prefix_src}_S.png")).convert("RGB")

        # 1. Albedo (preserves 100% authentic Legacy Wars colors + crisp edge clarity!)
        alb = im_d.resize((size_d, size_d), Image.Resampling.LANCZOS).filter(
            ImageFilter.UnsharpMask(radius=1.0, percent=38, threshold=3)
        )
        p_alb = os.path.join(TEX_DIR, f"{prefix_out}_alb.png")
        alb.save(p_alb, optimize=True)

        # 2. Normal Map (verified OpenGL +Y up from raking render -> unit-vector re-normalized!)
        nrm_up = np.asarray(im_n.resize((size_d, size_d), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
        nx = nrm_up[:, :, 0] * 2.0 - 1.0
        ny = nrm_up[:, :, 1] * 2.0 - 1.0
        nz = np.maximum(0.08, nrm_up[:, :, 2] * 2.0 - 1.0)
        nlen = np.sqrt(nx * nx + ny * ny + nz * nz)
        nx /= nlen; ny /= nlen; nz /= nlen
        slope = np.sqrt(nx * nx + ny * ny)
        p_nrm = os.path.join(TEX_DIR, f"{prefix_out}_nrm.png")
        Image.fromarray(
            np.clip(np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], axis=2) * 255.0, 0, 255).astype(np.uint8)
        ).save(p_nrm, optimize=True)

        # 3. ORM Map from Legacy Wars _S (R=Glossiness, B=Metallic) + slope micro-AO
        s_arr = np.asarray(im_s.resize((size_orm, size_orm), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
        slope_s = np.asarray(
            Image.fromarray(np.clip(slope * 255.0, 0, 255).astype(np.uint8)).resize((size_orm, size_orm), Image.Resampling.BILINEAR),
            dtype=np.float32,
        ) / 255.0

        # Smooth glossy die-cast / automotive mecha finish: Roughness [0.16..0.54], Metallic [0.05..0.92]
        gloss = np.clip((s_arr[:, :, 0] - 0.14) / 0.80, 0.0, 1.0)
        rough = np.clip(0.54 - 0.38 * gloss, 0.16, 0.56)
        metal = np.clip((s_arr[:, :, 2] - 0.22) / 0.72, 0.04, 0.92)
        ao = np.clip(1.0 - 0.18 * np.clip(slope_s, 0.0, 0.80), 0.80, 1.0)

        p_orm = os.path.join(TEX_DIR, f"{prefix_out}_orm.png")
        Image.fromarray(np.clip(np.stack([ao, rough, metal], axis=2) * 255.0, 0, 255).astype(np.uint8)).save(p_orm, optimize=True)

        # 4. Crisp Tokusatsu Emissive Mask (visor cyan-blue, siren red/blue lights, yellow headlights & Signal Cannon traffic lamps!)
        alb_s = np.asarray(alb.resize((512, 512), Image.Resampling.BILINEAR), dtype=np.float32) / 255.0
        s_512 = np.asarray(im_s.resize((512, 512), Image.Resampling.BICUBIC), dtype=np.float32) / 255.0
        r_c, g_c, b_c = alb_s[:, :, 0], alb_s[:, :, 1], alb_s[:, :, 2]
        if is_body:
            # Cyan visor eyes (high blue+green, low red) + bright glossy ruby sirens + bright yellow spotlights
            is_visor = np.clip((b_c - r_c - 0.18) / 0.22, 0.0, 1.0) * np.clip((g_c - 0.35) / 0.35, 0.0, 1.0)
            is_ruby_siren = np.clip((r_c - np.maximum(g_c, b_c) - 0.32) / 0.28, 0.0, 1.0) * np.clip((s_512[:, :, 0] - 0.42) / 0.28, 0.0, 1.0)
            is_amber_lamp = np.clip((np.minimum(r_c, g_c) - b_c - 0.30) / 0.28, 0.0, 1.0) * np.clip((s_512[:, :, 0] - 0.52) / 0.25, 0.0, 1.0)
            em_r = np.clip(is_visor * 0.18 + is_ruby_siren * 1.00 + is_amber_lamp * 1.00, 0.0, 1.0)
            em_g = np.clip(is_visor * 0.88 + is_ruby_siren * 0.08 + is_amber_lamp * 0.86, 0.0, 1.0)
            em_b = np.clip(is_visor * 1.00 + is_ruby_siren * 0.06 + is_amber_lamp * 0.20, 0.0, 1.0)
        else:
            # Weapon emissive: Signal Cannon red/yellow/green traffic lights (`_S.G` + saturated colored lamps!)
            em_s = np.clip((s_512[:, :, 1] - 0.05) / 0.35, 0.0, 1.0)
            is_lamp = np.clip((np.max(alb_s, axis=2) - np.min(alb_s, axis=2) - 0.32) / 0.25, 0.0, 1.0)
            mask = np.clip(em_s + is_lamp * 0.75, 0.0, 1.0)
            em_r = np.clip(r_c * mask * 1.35, 0.0, 1.0)
            em_g = np.clip(g_c * mask * 1.35, 0.0, 1.0)
            em_b = np.clip(b_c * mask * 1.35, 0.0, 1.0)
        em_arr = np.stack([em_r, em_g, em_b], axis=2)
        p_em = os.path.join(TEX_DIR, f"{prefix_out}_emit.png")
        Image.fromarray(np.clip(em_arr * 255.0, 0, 255).astype(np.uint8)).save(p_em, optimize=True)

        print(
            f"  [{prefix_out}] ALB={os.path.getsize(p_alb)/1024:.0f}KB | NRM={os.path.getsize(p_nrm)/1024:.0f}KB | "
            f"ORM={os.path.getsize(p_orm)/1024:.0f}KB | EMIT={os.path.getsize(p_em)/1024:.0f}KB (lit={(em_arr.max(axis=2)>0.15).sum()}px)"
        )

    proc_pair("Mgzd_S13_T1_deltasquadmegazord", "dekarobo_body", 1024, 1024, is_body=True)
    proc_pair("Mgzd_S13_T1_deltasquadmegazord_sword", "dekarobo_weapon", 512, 512, is_body=False)


def analyze_landmarks():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=SRC_OBJ)
    bpy.context.view_layer.update()

    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    body = next(o for o in objs if "blaster" not in o.name and "sword" not in o.name)
    sword = next(o for o in objs if "sword" in o.name)
    blaster = next(o for o in objs if "blaster" in o.name)

    bpts = [body.matrix_world @ v.co for v in body.data.vertices]
    zmin = min(p.z for p in bpts)
    head_pts = [p for p in bpts if abs(p.x) < 0.45 and p.z > 3.2]
    h_head = max(p.z for p in head_pts) - zmin
    sc = 45.0 / h_head
    # Center X using symmetric torso core (|x| < 0.85, z in 1.8..3.4) so asymmetric shoulder pods don't skew spine X!
    core_pts = [p for p in bpts if abs(p.x) < 0.85 and 1.8 <= p.z <= 3.4]
    cx = 0.5 * (min(p.x for p in core_pts) + max(p.x for p in core_pts))
    cy = 0.5 * (min(p.y for p in core_pts) + max(p.y for p in core_pts))

    def to_45m(obj):
        return [Vector(((p.x - cx) * sc, (p.y - cy) * sc, (p.z - zmin) * sc)) for p in (obj.matrix_world @ v.co for v in obj.data.vertices)]

    bp = to_45m(body)
    sp = to_45m(sword)
    gp = to_45m(blaster)

    def bbox(pts):
        xs = [p.x for p in pts]; ys = [p.y for p in pts]; zs = [p.z for p in pts]
        return {
            "x": [round(min(xs), 3), round(max(xs), 3)],
            "y": [round(min(ys), 3), round(max(ys), 3)],
            "z": [round(min(zs), 3), round(max(zs), 3)],
            "size": [round(max(xs) - min(xs), 3), round(max(ys) - min(ys), 3), round(max(zs) - min(zs), 3)],
            "center": [round(0.5 * (min(xs) + max(xs)), 3), round(0.5 * (min(ys) + max(ys)), 3), round(0.5 * (min(zs) + max(zs)), 3)],
        }

    # Scan anatomical bands at exact 45.0m scale!
    def slice_stat(pts, z0, z1, x0=-99, x1=99):
        sub = [p for p in pts if z0 <= p.z <= z1 and x0 <= p.x <= x1]
        return bbox(sub) if sub else None

    # Measure Left (+X, PatSignaler #05 arm / PatGyror #02 leg) & Right (-X, PatArmor #04 arm / PatRailer #03 leg)
    landmarks = {
        "scale_factor": round(sc, 6),
        "raw_zmin": round(zmin, 6),
        "raw_core_cx": round(cx, 6),
        "raw_core_cy": round(cy, 6),
        "body_bbox_45m": bbox(bp),
        "sword_bbox_45m": bbox(sp),
        "blaster_bbox_45m": bbox(gp),
        "bands": {
            "foot_L":    slice_stat(bp, 0.0, 4.5, +0.5, +12.0),
            "foot_R":    slice_stat(bp, 0.0, 4.5, -12.0, -0.5),
            "ankle_L":   slice_stat(bp, 4.0, 6.5, +0.5, +12.0),
            "knee_L":    slice_stat(bp, 14.0, 17.5, +0.5, +12.0),
            "thigh_L":   slice_stat(bp, 18.0, 22.0, +0.5, +12.0),
            "pelvis":    slice_stat(bp, 21.5, 25.5, -9.0, +9.0),
            "waist":     slice_stat(bp, 25.5, 29.0, -7.5, +7.5),
            "chest":     slice_stat(bp, 29.5, 39.5, -9.5, +9.5),
            "neck":      slice_stat(bp, 39.0, 41.2, -3.5, +3.5),
            "head":      slice_stat(bp, 40.5, 45.2, -5.0, +5.0),
            "sh_L":      slice_stat(bp, 32.0, 44.0, +7.5, +18.0),
            "sh_R":      slice_stat(bp, 32.0, 44.0, -18.0, -7.5),
            "elbow_L":   slice_stat(bp, 24.5, 29.5, +8.5, +18.0),
            "elbow_R":   slice_stat(bp, 24.5, 29.5, -18.0, -8.5),
            "hand_L":    slice_stat(bp, 18.5, 24.5, +9.5, +18.0),
            "hand_R":    slice_stat(bp, 18.5, 24.5, -18.0, -9.5),
        },
        "sword_handle_z": slice_stat(sp, 11.5, 20.0),
        "sword_guard_z":  slice_stat(sp, 20.0, 26.0),
        "sword_blade_z":  slice_stat(sp, 26.0, 48.5),
    }

    with open(OUT_JSON, "w", encoding="utf-8") as f:
        json.dump(landmarks, f, indent=2)
    print(f"SAVED_DEKAROBO_LANDMARKS -> {OUT_JSON}")
    print(json.dumps({
        "body_size": landmarks["body_bbox_45m"]["size"],
        "body_z": landmarks["body_bbox_45m"]["z"],
        "sword_size": landmarks["sword_bbox_45m"]["size"],
        "sword_center": landmarks["sword_bbox_45m"]["center"],
        "blaster_size": landmarks["blaster_bbox_45m"]["size"],
        "blaster_center": landmarks["blaster_bbox_45m"]["center"],
        "hand_L": landmarks["bands"]["hand_L"]["center"] if landmarks["bands"]["hand_L"] else None,
        "hand_R": landmarks["bands"]["hand_R"]["center"] if landmarks["bands"]["hand_R"] else None,
        "knee_L": landmarks["bands"]["knee_L"]["center"] if landmarks["bands"]["knee_L"] else None,
        "pelvis": landmarks["bands"]["pelvis"]["center"] if landmarks["bands"]["pelvis"] else None,
        "head": landmarks["bands"]["head"]["z"] if landmarks["bands"]["head"] else None,
    }, indent=2))


if __name__ == "__main__":
    if "--textures-only" in sys.argv:
        convert_textures()
    else:
        analyze_landmarks()
        if HAS_PIL:
            convert_textures()
        else:
            import subprocess
            subprocess.run(["python3", __file__, "--textures-only"], check=True)
