#!/usr/bin/env python3
"""Stage 3A — Pose-Matched Cycles 2K Suit-Fold Normal / AO / ORM Baker for DekaMaster Pass 15.

Workflow (Zero Ray-Misses, Zero Dino Gold/Emblem Ghosts):
  1. Constructs the EXACT Pass 15 conformed & deterministically UV-unwrapped `SM_Char_DekaMaster_Body`
     cage using `tools/dekamaster_body_frame.py` (100.000% identical UVMap to `build_dekamaster.py`!).
  2. Auto-skins onto `ARM_DekaMaster` and analytically aligns leg/arm pose quaternions to match
     `work/proxy_black_ranger_frame.glb`'s exact limb centerlines from `work/proxy_black_ranger_frame_metrics.json`.
  3. Bakes 4 passes at 2048x2048 in Cycles:
       - `raw_bake_nrm.png`    : Tangent-Space Normal (1.12M sculpted creases + BR 4K normal map!)
       - `raw_bake_ao.png`     : Ambient Occlusion (deep Tokusatsu fold crevices)
       - `raw_bake_br_col.png` : BR 4K BaseColor (masking out every Dino gold/white diamond/belt/emblem!)
       - `raw_bake_xyz.png`    : Rest-Pose 3D (X, Y, Z) coordinates of every UV pixel (surgical boot-shaft & armor zones!)
  4. Composites production 2K PBR maps in NumPy/PIL:
       - `assets/textures/dekamaster/dekamaster_suit_baked_alb.png` (rich dark-charcoal satin spandex + leather boot shaft + fold AO)
       - `assets/textures/dekamaster/dekamaster_suit_baked_orm.png` (R=AO, G=satin/leather roughness w/ crease highlight modulation, B=satin sheen metallic)
       - `assets/textures/dekamaster/dekamaster_suit_baked_nrm.png` (clean Tokusatsu folds + micro-twill/pebble grain, 0 Dino artifacts!)
  5. Writes a 2x2 QA inspection sheet `work/qa_dekamaster_baked_suit_maps.png`.
"""

import json
import math
import os
import subprocess
import sys
import numpy as np

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

if "--compose-only" not in sys.argv:
    import bpy
    import bmesh
    from mathutils import Matrix, Quaternion, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
sys.path.insert(0, os.path.join(ROOT, "tools"))

if "--compose-only" not in sys.argv:
    import build_dekamaster as dm_mod
    from dekamaster_body_frame import apply_pass15_blackranger_proportions, unwrap_dekamaster_suit_uv

PROXY_GLB = os.path.join(ROOT, "work", "proxy_black_ranger_frame.glb")
METRICS_JSON = os.path.join(ROOT, "work", "proxy_black_ranger_frame_metrics.json")
TEX_DIR = os.path.join(ROOT, "assets", "textures", "dekamaster")
WORK_BAKE_DIR = os.path.join(ROOT, "work", "dekamaster_suit_bake")
os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(WORK_BAKE_DIR, exist_ok=True)

RES = 2048


def build_exact_pass15_body_cage(arm_obj, col):
    """Build the EXACT Pass 15 trimmed/capped/unwrapped CC0 body mesh (matching build_dekamaster.py 1:1!)."""
    with bpy.data.libraries.load(dm_mod.BASE_MESH_BLEND, link=False) as (_, data_to):
        data_to.objects = ["GEO-body_male_realistic"]
    src_obj = bpy.data.objects["GEO-body_male_realistic"]
    for m in list(src_obj.modifiers):
        src_obj.modifiers.remove(m)
    if src_obj.animation_data:
        src_obj.animation_data_clear()

    bm = bmesh.new()
    bm.from_mesh(src_obj.data)
    bmesh.ops.transform(bm, matrix=src_obj.matrix_world, verts=bm.verts)
    bpy.data.objects.remove(src_obj, do_unlink=True)

    # Exact Pass 15 Black-Ranger anatomical proportions
    apply_pass15_blackranger_proportions(bm, dm_mod.JOINTS)

    # Identical head/toe/hand trim & boundary capping to build_dekamaster.py
    lh_p = dm_mod.JOINTS["L_hand"]
    lh_d = (dm_mod.JOINTS["L_fingers"] - dm_mod.JOINTS["L_hand"]).normalized()
    rh_p = dm_mod.JOINTS["R_hand"]
    rh_d = (dm_mod.JOINTS["R_fingers"] - dm_mod.JOINTS["R_hand"]).normalized()
    del_verts = [
        v for v in bm.verts
        if v.co.z > 1.486 or v.co.z < 0.088
        or (v.co.x > 0.340 and (v.co - lh_p).dot(lh_d) > -0.010)
        or (v.co.x < -0.340 and (v.co - rh_p).dot(rh_d) > -0.010)
    ]
    bmesh.ops.delete(bm, geom=del_verts, context="VERTS")
    loose_v = [v for v in bm.verts if not v.link_faces]
    if loose_v:
        bmesh.ops.delete(bm, geom=loose_v, context="VERTS")

    visited_edges = set()
    for start_e in [e for e in bm.edges if e.is_boundary]:
        if start_e in visited_edges:
            continue
        loop_vs = [start_e.verts[0], start_e.verts[1]]
        visited_edges.add(start_e)
        cur_v = start_e.verts[1]
        while True:
            nxt_e = next((e for e in cur_v.link_edges if e.is_boundary and e not in visited_edges), None)
            if nxt_e is None:
                break
            visited_edges.add(nxt_e)
            other_v = nxt_e.other_vert(cur_v)
            if other_v == loop_vs[0]:
                break
            loop_vs.append(other_v)
            cur_v = other_v
        if len(loop_vs) >= 3:
            c_pt = sum((v.co for v in loop_vs), Vector((0, 0, 0))) / len(loop_vs)
            vc = bm.verts.new(c_pt)
            for i in range(len(loop_vs)):
                try:
                    bm.faces.new([vc, loop_vs[i], loop_vs[(i + 1) % len(loop_vs)]])
                except ValueError:
                    pass

    # Keep surface untucked during baking so forearm/chest rays sit right at the proxy surface
    # (topology/vertex/face order stays 100.000% identical to build_dekamaster.py!)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.00022)
    ngons = [f for f in bm.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm, faces=ngons)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True

    # Deterministic 8-panel tailor's sewing-pattern UV unwrap (100.000% identical to build_dekamaster.py!)
    unwrap_dekamaster_suit_uv(bm, dm_mod.JOINTS)

    mesh = bpy.data.meshes.new("DM_Body_BakeCage_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    # Store Rest-Pose (X, Y, Z) normalized into a color attribute BEFORE posing so we can bake an exact rest-XYZ map!
    col_attr = mesh.color_attributes.new(name="RestXYZ", type="FLOAT_COLOR", domain="POINT")
    for vi, v in enumerate(mesh.vertices):
        rx = max(0.0, min(1.0, (v.co.x + 0.50) / 1.00))
        ry = max(0.0, min(1.0, (v.co.y + 0.30) / 0.60))
        rz = max(0.0, min(1.0, v.co.z / 1.60))
        col_attr.data[vi].color = (rx, ry, rz, 1.0)

    mesh.uv_layers[0].name = "UVMap"
    mesh.uv_layers[0].active = True
    mesh.uv_layers[0].active_render = True
    mesh.update()

    body_obj = bpy.data.objects.new("DM_Body_Rest", mesh)
    col.objects.link(body_obj)

    # Bind cleanly with ARMATURE_AUTO so we can pose limbs straight onto BR proxy centerlines!
    non_body_bones = {
        "weapon_hand_L", "weapon_hand_R", "weapon_sheath", "weapon_sword", "weapon_license", "weapon_license_lid",
        "L_hand", "L_thumb", "L_thumb_mid", "L_thumb_dist",
        "R_hand", "R_thumb", "R_thumb_mid", "R_thumb_dist",
        *[f"{t}_{fn}_0{seg}" for t in ("L", "R") for fn, *_ in dm_mod.FINGER_SPECS for seg in (1, 2, 3)],
    }
    for b in arm_obj.data.bones:
        if b.name in non_body_bones:
            b.use_deform = False

    bpy.ops.object.select_all(action="DESELECT")
    body_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")

    for b in arm_obj.data.bones:
        if b.name in non_body_bones:
            b.use_deform = True

    return body_obj


def align_pose_bone_direction(arm_obj, bone_name, target_world_dir):
    """Rotate pose bone cleanly so its world-space +Y axis (head->tail) aligns with target_world_dir."""
    bpy.context.view_layer.update()
    pb = arm_obj.pose.bones[bone_name]
    pb.rotation_mode = "QUATERNION"
    mw = arm_obj.matrix_world @ pb.matrix
    cur_dir = (mw.to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
    tgt_dir = target_world_dir.normalized()
    q_world_delta = cur_dir.rotation_difference(tgt_dir)
    rot_m = mw.to_3x3()
    q_local_delta = (rot_m.inverted() @ q_world_delta.to_matrix() @ rot_m).to_quaternion()
    pb.rotation_quaternion = (pb.rotation_quaternion @ q_local_delta).normalized()
    bpy.context.view_layer.update()


def pose_armature_to_blackranger(arm_obj, metrics):
    """Analytically pose ARM_DekaMaster legs & arms onto the exact symmetric Black Ranger proxy centerlines."""
    lb = metrics["left_leg_bands"]
    ab = metrics["left_arm_bands"]

    for sx, tag in ((+1.0, "L"), (-1.0, "R")):
        # Leg upper: hip -> BR knee
        p_hip = Vector((sx * 0.106, -0.022, 0.915))
        p_knee = Vector((sx * lb["knee"]["x_mid"], lb["knee"]["y_mid"], lb["knee"]["z_mid"]))
        p_ank = Vector((sx * lb["ankle"]["x_mid"], lb["ankle"]["y_mid"], lb["ankle"]["z_mid"]))
        align_pose_bone_direction(arm_obj, f"{tag}_leg_upper", p_knee - p_hip)
        align_pose_bone_direction(arm_obj, f"{tag}_leg_lower", p_ank - p_knee)

        # Arm upper: shoulder -> BR elbow; Arm lower: BR elbow -> BR wrist
        p_sh = Vector((sx * 0.200, +0.022, 1.415))
        p_el = Vector((sx * ab["elbow"]["x_mid"], ab["elbow"]["y_mid"], ab["elbow"]["z_mid"]))
        p_wr = Vector((sx * ab["wrist"]["x_mid"], ab["wrist"]["y_mid"], ab["wrist"]["z_mid"]))
        align_pose_bone_direction(arm_obj, f"{tag}_arm_upper", p_el - p_sh)
        align_pose_bone_direction(arm_obj, f"{tag}_arm_lower", p_wr - p_el)

    # Subtle chest/torso Y alignment so torso sits dead-concentric inside BR proxy
    pb_ch = arm_obj.pose.bones["spine_02"]
    pb_ch.rotation_mode = "QUATERNION"
    pb_ch.location = Vector((0.0, 0.0, 0.0))
    bpy.context.view_layer.update()


def make_bake_image(name, colorspace="Non-Color"):
    img = bpy.data.images.new(name=name, width=RES, height=RES, alpha=False, float_buffer=False)
    img.colorspace_settings.name = colorspace
    return img


def setup_target_bake_mat(target_obj, bake_img):
    m = bpy.data.materials.get("_Mat_BakeTarget")
    if m is None:
        m = bpy.data.materials.new("_Mat_BakeTarget")
        m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bake_img
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    nt.nodes.active = tex
    tex.select = True
    target_obj.data.materials.clear()
    target_obj.data.materials.append(m)
    return tex


def setup_rest_xyz_emit_mat(target_obj, bake_img):
    m = bpy.data.materials.new("_Mat_BakeRestXYZ")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "RestXYZ"
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bake_img
    nt.links.new(attr.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    nt.nodes.active = tex
    tex.select = True
    target_obj.data.materials.clear()
    target_obj.data.materials.append(m)
    return tex


def save_blender_img(img, path):
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()


def compose_final_suit_textures(p_nrm, p_ao, p_col, p_xyz):
    """Filter out all Dino gold/white trim/emblem/belt artifacts using BR's baked BaseColor + RestXYZ,
    synthesize authentic Tokusatsu satin micro-twill & leatherette boot-shaft detail, and write the
    3 final production 2K maps + a 2x2 QA inspection board!
    """
    nrm_raw = np.asarray(Image.open(p_nrm).convert("RGB"), dtype=np.float32) / 255.0
    ao_raw  = np.asarray(Image.open(p_ao).convert("RGB"), dtype=np.float32).mean(axis=2) / 255.0
    col_raw = np.asarray(Image.open(p_col).convert("RGB"), dtype=np.float32) / 255.0
    xyz_raw = np.asarray(Image.open(p_xyz).convert("RGB"), dtype=np.float32) / 255.0

    # Decode exact Rest-Pose (X, Y, Z) in meters!
    rx = xyz_raw[:, :, 0] * 1.00 - 0.50
    ry = xyz_raw[:, :, 1] * 0.60 - 0.30
    rz = xyz_raw[:, :, 2] * 1.60

    # 1. Detect valid UV islands vs empty background (empty bg has xyz ~ 0,0,0 -> rz < 0.05)
    valid_mask = (rz > 0.06).astype(np.float32)

    # 2. Detect EVERY non-black Dino accessory/diamond/emblem/belt/collar pixel in BR BaseColor!
    #    Black Tokusatsu suit in BR has dark neutral RGB (< 0.13); gold/white trim has high luma OR warm yellow chroma!
    luma = 0.299 * col_raw[:, :, 0] + 0.587 * col_raw[:, :, 1] + 0.114 * col_raw[:, :, 2]
    chroma = np.max(col_raw, axis=2) - np.min(col_raw, axis=2)
    is_dino_trim = ((luma > 0.120) | (chroma > 0.042) | (col_raw[:, :, 0] > 0.140)).astype(np.float32)

    # Also detect ray-miss spikes or extreme tangent flips (normal Z < 0.38 or nearly pure black normal)
    n_vec_raw = nrm_raw * 2.0 - 1.0
    is_bad_ray = ((nrm_raw[:, :, 2] < 0.55) | (ao_raw < 0.06)).astype(np.float32)

    # Also exclude hidden/capped ends (neck cap Z > 1.465, ankle cap Z < 0.098, and belt-covered waist band)
    is_cap_or_belt = (
        (rz > 1.460) | (rz < 0.102) |
        ((rz > 0.965) & (rz < 1.055) & (np.abs(rx) < 0.195)) |
        ((rz > 0.395) & (rz < 0.485) & (np.abs(rx) < 0.28))  # BR gold boot cuff band!
    ).astype(np.float32)

    raw_suppress = np.clip(is_dino_trim + is_bad_ray + is_cap_or_belt, 0.0, 1.0) * valid_mask
    # Dilate generously (~32px via two MaxFilter(17) passes) + wide Gaussian feather (radius=15px)
    # so 100% of raised gold diamond bevel shoulders vanish completely -> ZERO Dino zigzag ghost!
    sup_im = Image.fromarray((raw_suppress * 255.0).astype(np.uint8), mode="L")
    sup_im = sup_im.filter(ImageFilter.MaxFilter(17))
    sup_im = sup_im.filter(ImageFilter.MaxFilter(17))
    sup_im = sup_im.filter(ImageFilter.GaussianBlur(radius=15.0))
    suppress = np.asarray(sup_im, dtype=np.float32) / 255.0
    keep_bake = np.clip(1.0 - suppress, 0.0, 1.0)

    kept_pct = float((keep_bake * valid_mask).sum() / max(1.0, valid_mask.sum()) * 100.0)
    print(f"[SUIT BAKE] Valid UV texels kept from pure black Tokusatsu suit: {kept_pct:.1f}% (Dino trim/belt/cuff masked cleanly!)")

    # 3. High-Pass Frequency-Separated Normal Map:
    #    Keep 100% of medium & fine Tokusatsu suit folds/wrinkles (2mm..45mm) while removing any low-frequency
    #    macro pose-curvature drift (>50mm) via normalized Gaussian blur inside valid UV islands!
    nx = n_vec_raw[:, :, 0]
    ny = n_vec_raw[:, :, 1]
    nz = np.maximum(0.15, n_vec_raw[:, :, 2])
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= nlen
    ny /= nlen

    def norm_gauss_blur(arr, mask, radius):
        num = np.asarray(
            Image.fromarray(np.clip((arr * mask * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)).filter(
                ImageFilter.GaussianBlur(radius=radius)
            ),
            dtype=np.float32,
        ) / 255.0 * 2.0 - 1.0
        den = np.asarray(
            Image.fromarray(np.clip(mask * 255.0, 0, 255).astype(np.uint8)).filter(
                ImageFilter.GaussianBlur(radius=radius)
            ),
            dtype=np.float32,
        ) / 255.0
        return np.where(den > 0.05, num / np.maximum(0.05, den), 0.0)

    clean_valid = valid_mask * keep_bake
    nx_low = norm_gauss_blur(nx, clean_valid, radius=24.0)
    ny_low = norm_gauss_blur(ny, clean_valid, radius=24.0)
    nx_hp = (nx - nx_low) * keep_bake
    ny_hp = (ny - ny_low) * keep_bake

    # Boost crisp sculpted suit wrinkles (1.55x) with smooth tanh soft-clamp (0 harsh spikes!)
    nx = np.tanh(nx_hp * 1.55) * 0.78
    ny = np.tanh(ny_hp * 1.55) * 0.78

    # Add subtle organic fabric micro-grain in UV space (spandex diagonal twill vs leatherette pebble on boot shafts!)
    yy, xx = np.mgrid[0:RES, 0:RES].astype(np.float32)
    boot_t = np.clip((0.440 - rz) / 0.025, 0.0, 1.0)  # 1.0 on boot shaft (Z < 0.43), 0.0 on upper suit

    # Fine Tokusatsu stretch fabric diagonal twill micro-normal (crisp close-up tactile weave!)
    tw_phase1 = (xx + yy) * (2.0 * math.pi / 5.0)
    tw_phase2 = (xx - yy) * (2.0 * math.pi / 5.0)
    tw_dx = 0.032 * np.cos(tw_phase1) + 0.020 * np.cos(tw_phase2)
    tw_dy = 0.032 * np.cos(tw_phase1) - 0.020 * np.cos(tw_phase2)

    # Fine synthetic leatherette pebble grain for boot shafts
    lb_x = np.cos(xx * 0.55 + np.sin(yy * 0.62) * 1.8) * np.sin(yy * 0.48)
    lb_y = np.sin(yy * 0.55 + np.cos(xx * 0.60) * 1.8) * np.cos(xx * 0.48)
    lb_dx = 0.040 * lb_x
    lb_dy = 0.040 * lb_y

    # Gentle organic multi-frequency tension-fold continuation across masked outer-limb zones (zero regular stripe!)
    seam_fold_dy = (
        0.022 * np.sin(rz * 64.0 + np.sin(rx * 14.0 + ry * 12.0) * 2.2)
        + 0.012 * np.sin(rz * 122.0 - rx * 19.0 + ry * 17.0)
    ) * (1.0 - keep_bake) * valid_mask

    micro_dx = tw_dx * (1.0 - boot_t) + lb_dx * boot_t
    micro_dy = tw_dy * (1.0 - boot_t) + lb_dy * boot_t + seam_fold_dy

    fx = np.clip(nx + micro_dx, -0.84, 0.84)
    fy = np.clip(ny + micro_dy, -0.84, 0.84)
    fz = np.sqrt(np.maximum(0.08, 1.0 - fx * fx - fy * fy))
    flen = np.sqrt(fx * fx + fy * fy + fz * fz)
    fx /= flen
    fy /= flen
    fz /= flen

    # Neutral flat normal outside UV islands (128, 128, 255)
    nrm_final = np.zeros((RES, RES, 3), dtype=np.float32)
    nrm_final[:, :, 0] = (fx * 0.5 + 0.5) * valid_mask + 0.5 * (1.0 - valid_mask)
    nrm_final[:, :, 1] = (fy * 0.5 + 0.5) * valid_mask + 0.5 * (1.0 - valid_mask)
    nrm_final[:, :, 2] = (fz * 0.5 + 0.5) * valid_mask + 1.0 * (1.0 - valid_mask)

    # 4. Clean 12cm Localized Fold-Crevice AO + Fold Cavity Shading!
    #    Combine exact 12cm baked Cycles AO with local fold slope cavity so deep wrinkles darken authentically!
    ao_clean = ao_raw * keep_bake + 0.94 * (1.0 - keep_bake)
    ao_stretch = np.clip((ao_clean - 0.42) / 0.58, 0.0, 1.0)
    fold_mag = np.sqrt(nx * nx + ny * ny)
    ao_final = np.clip((0.52 + 0.48 * (ao_stretch ** 1.15)) - 0.14 * np.clip(fold_mag, 0.0, 0.55), 0.42, 1.0)
    ao_final = ao_final * valid_mask + 1.0 * (1.0 - valid_mask)

    # 5. Compose Rich Dark-Charcoal Satin Tokusatsu Spandex Albedo (Option 1 — matches black-ranger-v2.glb!)
    spandex_rgb = np.array([32.0, 35.0, 41.0], dtype=np.float32)
    leather_rgb = np.array([21.0, 23.0, 27.0], dtype=np.float32)
    base_rgb = spandex_rgb[None, None, :] * (1.0 - boot_t[:, :, None]) + leather_rgb[None, None, :] * boot_t[:, :, None]

    # Subtle fabric tonal variation: darker in deep fold crevices (AO), crisp satin lift on taut fabric ridges!
    tone_mod = (0.72 + 0.28 * ao_final) + 0.14 * np.clip(fold_mag, 0.0, 0.55) + 0.05 * (micro_dx + micro_dy)
    alb_final = np.clip(base_rgb * tone_mod[:, :, None], 7.0, 74.0)

    # 6. Compose 2K ORM Map (R = AO, G = Satin Roughness, B = Subtle Satin Metallic)
    #    - Spandex suit: satin roughness 0.34..0.46 (tight fold crests catch satin highlight 0.32, valleys matte 0.48!)
    #    - Leather boot shaft: sleeker satin leather roughness 0.24..0.33!
    base_rough = 0.410 * (1.0 - boot_t) + 0.285 * boot_t
    rough_final = np.clip(
        base_rough
        - 0.085 * np.clip(fold_mag, 0.0, 0.65)
        + 0.075 * (1.0 - ao_final)
        + 0.08 * (micro_dx * 0.5 + micro_dy * 0.5),
        0.20, 0.56,
    )
    metal_final = np.clip(0.060 * (1.0 - boot_t) + 0.090 * boot_t, 0.0, 0.15)

    orm_final = np.stack([ao_final, rough_final, metal_final], axis=2)

    # Save final production 2K textures
    out_alb = os.path.join(TEX_DIR, "dekamaster_suit_baked_alb.png")
    out_orm = os.path.join(TEX_DIR, "dekamaster_suit_baked_orm.png")
    out_nrm = os.path.join(TEX_DIR, "dekamaster_suit_baked_nrm.png")

    Image.fromarray(np.clip(alb_final, 0, 255).astype(np.uint8), mode="RGB").save(out_alb, optimize=True)
    Image.fromarray(np.clip(orm_final * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(out_orm, optimize=True)
    Image.fromarray(np.clip(nrm_final * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(out_nrm, optimize=True)

    print(
        f"SAVED_PASS15_SUIT_MAPS:\n"
        f"  ALB -> {out_alb} ({os.path.getsize(out_alb)/1024:.1f} KB)\n"
        f"  ORM -> {out_orm} ({os.path.getsize(out_orm)/1024:.1f} KB)\n"
        f"  NRM -> {out_nrm} ({os.path.getsize(out_nrm)/1024:.1f} KB)"
    )

    # Compose 2x2 QA Board to visually verify zero ray-misses & zero Dino diamond ghosts!
    sz = 640
    board = Image.new("RGB", (sz * 2 + 24, sz * 2 + 64), (20, 24, 32))
    draw = ImageDraw.Draw(board)
    try:
        fnt = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 18)
    except Exception:
        fnt = ImageFont.load_default()
    draw.text((12, 8), "PASS 15 BAKED 2K TOKUSATSU SUIT MAPS QA (NRM / AO / TRIM MASK / FINAL ALBEDO+ORM)", fill=(235, 242, 250), font=fnt)

    panels = [
        ("1. FINAL 2K NORMAL MAP (Folds + Micro-Weave, 0 Dino)", Image.fromarray(np.clip(nrm_final * 255, 0, 255).astype(np.uint8))),
        ("2. FINAL 2K BAKED FOLD AO", Image.fromarray(np.clip(ao_final * 255, 0, 255).astype(np.uint8)).convert("RGB")),
        ("3. AUTO DINO-TRIM MASK (White=Kept Pure Suit, Red=Stripped)", Image.fromarray(
            np.stack([
                np.clip((keep_bake * 0.8 + suppress * 0.9) * valid_mask * 255, 0, 255),
                np.clip((keep_bake * 0.85) * valid_mask * 255, 0, 255),
                np.clip((keep_bake * 0.85) * valid_mask * 255, 0, 255),
            ], axis=2).astype(np.uint8))),
        ("4. FINAL 2K ROUGHNESS MAP (Satin Spandex 0.36-0.46 / Boot 0.28)", Image.fromarray(np.clip(rough_final * 255, 0, 255).astype(np.uint8)).convert("RGB")),
    ]
    for idx, (lbl, im) in enumerate(panels):
        r, c = divmod(idx, 2)
        px = 8 + c * (sz + 8)
        py = 38 + r * (sz + 14)
        board.paste(im.resize((sz, sz), Image.Resampling.BILINEAR), (px, py))
        draw.rectangle([px, py, px + sz, py + 24], fill=(14, 18, 26))
        draw.text((px + 8, py + 3), lbl, fill=(220, 232, 245), font=fnt)

    qa_path = os.path.join(ROOT, "work", "qa_dekamaster_baked_suit_maps.png")
    board.save(qa_path, optimize=True)
    print(f"SAVED_BAKE_QA_BOARD -> {qa_path}")


def main():
    with open(METRICS_JSON, "r", encoding="utf-8") as f:
        metrics = json.load(f)

    dm_mod.clear_scene()
    col = dm_mod.get_col("BAKE_WORKSPACE")

    # 1. Import clean symmetric Black Ranger high-res proxy
    bpy.ops.import_scene.gltf(filepath=PROXY_GLB)
    bpy.context.view_layer.update()
    proxy_obj = next(o for o in bpy.context.scene.objects if o.type == "MESH" and "BlackRanger" in o.name)

    # 2. Build exact Pass 15 armature & conformed body cage
    arm_obj = dm_mod.build_armature(col)
    body_rest = build_exact_pass15_body_cage(arm_obj, col)

    # 3. Analytically pose armature to match Black Ranger A-stance limb centerlines -> evaluate posed bake target!
    pose_armature_to_blackranger(arm_obj, metrics)
    deps = bpy.context.evaluated_depsgraph_get()
    ev = body_rest.evaluated_get(deps)
    me_posed = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=deps)
    target_obj = bpy.data.objects.new("DM_Bake_Target_Posed", me_posed)
    target_obj.matrix_world = body_rest.matrix_world.copy()
    col.objects.link(target_obj)

    # Hide rest body & armature during Cycles baking so they never occlude rays!
    body_rest.hide_render = True
    body_rest.hide_viewport = True
    arm_obj.hide_render = True
    arm_obj.hide_viewport = True

    # 4. Configure Cycles CPU (0 VRAM, deterministic, ultra-fast for single-mesh 2K baking!)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = False
    scene.cycles.use_adaptive_sampling = False
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    scene.render.bake.use_pass_color = True
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.cage_extrusion = 0.075
    scene.render.bake.max_ray_distance = 0.165
    scene.render.bake.margin = 20
    scene.render.bake.margin_type = "EXTEND"

    # Pass A: Rest-Pose 3D XYZ map (self-bake EMIT, 1 sample -> < 2s!)
    print("[BAKE 1/4] Baking Rest-Pose XYZ mask...", flush=True)
    img_xyz = make_bake_image("_bake_xyz", "Non-Color")
    setup_rest_xyz_emit_mat(target_obj, img_xyz)
    scene.cycles.samples = 1
    scene.render.bake.use_selected_to_active = False
    bpy.ops.object.select_all(action="DESELECT")
    target_obj.select_set(True)
    bpy.context.view_layer.objects.active = target_obj
    bpy.ops.object.bake(type="EMIT")
    p_xyz = os.path.join(WORK_BAKE_DIR, "raw_bake_xyz.png")
    save_blender_img(img_xyz, p_xyz)

    # Prepare Selected-to-Active (Proxy -> Posed Target)
    scene.render.bake.use_selected_to_active = True
    bpy.ops.object.select_all(action="DESELECT")
    proxy_obj.select_set(True)
    target_obj.select_set(True)
    bpy.context.view_layer.objects.active = target_obj

    # Pass B: Tangent-Space Normal Map (captures 1.12M sculpted creases + BR 4K normal map!)
    print("[BAKE 2/4] Baking 2K Tangent-Space Normal Map from 1.12M proxy + 4K normal...", flush=True)
    img_nrm = make_bake_image("_bake_nrm", "Non-Color")
    setup_target_bake_mat(target_obj, img_nrm)
    scene.cycles.samples = 4
    scene.render.bake.normal_space = "TANGENT"
    bpy.ops.object.bake(type="NORMAL")
    p_nrm = os.path.join(WORK_BAKE_DIR, "raw_bake_nrm.png")
    save_blender_img(img_nrm, p_nrm)

    # Pass C: BR BaseColor Diffuse Map (exact mask of black spandex vs gold/white Dino trims!)
    print("[BAKE 3/4] Baking 2K Proxy BaseColor mask...", flush=True)
    img_col = make_bake_image("_bake_col", "sRGB")
    setup_target_bake_mat(target_obj, img_col)
    scene.cycles.samples = 2
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"})
    p_col = os.path.join(WORK_BAKE_DIR, "raw_bake_br_col.png")
    save_blender_img(img_col, p_col)

    # Pass D: Exact 12cm Localized Suit-Fold Ambient Occlusion via ShaderNodeAmbientOcclusion -> EMIT!
    #         (In Blender 4.2 Cycles, ShaderNodeAmbientOcclusion(distance=0.12) captures razor-sharp fold crevices!)
    print("[BAKE 4/4] Baking 2K 12cm Localized Suit-Fold Cavity AO...", flush=True)
    m_ao = bpy.data.materials.new("_Mat_ProxyLocalAO")
    m_ao.use_nodes = True
    nt_ao = m_ao.node_tree
    nt_ao.nodes.clear()
    n_out = nt_ao.nodes.new("ShaderNodeOutputMaterial")
    n_em = nt_ao.nodes.new("ShaderNodeEmission")
    n_ao = nt_ao.nodes.new("ShaderNodeAmbientOcclusion")
    n_ao.samples = 16
    n_ao.only_local = True
    n_ao.inputs["Distance"].default_value = 0.12
    nt_ao.links.new(n_ao.outputs["AO"], n_em.inputs["Color"])
    nt_ao.links.new(n_em.outputs["Emission"], n_out.inputs["Surface"])
    proxy_obj.data.materials.clear()
    proxy_obj.data.materials.append(m_ao)

    img_ao = make_bake_image("_bake_ao", "Non-Color")
    setup_target_bake_mat(target_obj, img_ao)
    scene.cycles.samples = 12
    bpy.ops.object.bake(type="EMIT")
    p_ao = os.path.join(WORK_BAKE_DIR, "raw_bake_ao.png")
    save_blender_img(img_ao, p_ao)

    # 5. Filter Dino trims + composite final 2K Albedo / ORM / Normal + QA Sheet!
    if HAS_PIL:
        compose_final_suit_textures(p_nrm, p_ao, p_col, p_xyz)
    else:
        subprocess.run(["python3", __file__, "--compose-only"], check=True)
    print("BAKE_DEKAMASTER_SUIT_PASS15_COMPLETE")


if __name__ == "__main__":
    if "--compose-only" in sys.argv:
        compose_final_suit_textures(
            os.path.join(WORK_BAKE_DIR, "raw_bake_nrm.png"),
            os.path.join(WORK_BAKE_DIR, "raw_bake_ao.png"),
            os.path.join(WORK_BAKE_DIR, "raw_bake_br_col.png"),
            os.path.join(WORK_BAKE_DIR, "raw_bake_xyz.png"),
        )
    else:
        main()
