#!/usr/bin/env python3
r"""Stage 3 — Forensic Chest v4 Elongated CAD + Sculpted Volcanic Buster Cannon Overhaul.

Calibrated strictly against:
  1) User-supplied 502k-tri 3D reference (`work/proxy_user_chest_new.glb`, `work/proxy_landmarks_user_new.json`)
  2) Ground-truth Bandai DX (`references/merc_a_05.jpg`, `references/extra_20/merc_b_11.jpg`) & TV Suit (`references/ref_suit_front.png`)

Key Quantitative Upgrades over Chest v3:
  - Chest Vertical Span (`Z`): `50.28..77.40 m` (27.12m, 30.2% H, H/W=1.01 squat!)
      -> **`46.80..79.10 m` (`32.30 m`, `36.0% H`, `H/W = 1.20` heroic elongated V-shield matching user GLB `36.5% / 1.17`!)**
      - Drops `-3.48 m` lower to cover the awkward bare white pelvis slab while maintaining `+3.75 m` forward clearance ahead of `Pelvis_Thighs`.
      - Rises `+1.70 m` taller at the upper wing peaks (`79.10 m`) to frame the collar & jaw heroically.
  - Chest Forward Depth (`-Y`): `Y_front = -14.67 m` (behind knee cannons `-14.88 m`!)
      -> **`Y_front = -17.32 m`** (`+7.42 m` / `8.3% H` proud of blue torso side wall, `+2.44 m` AHEAD of knee cannons `-14.88 m`,
      matching Bandai DX `7.5% H` overhang with a SOLID chamfered prow housing — ZERO Tripo hollow floating neck!).
  - Center Console Multi-Tier Relief:
      - Proud 4-Quad 16-Cup 24K Gold Emitter Bay enlarged to `4.50 m x 4.50 m` at `Z = 67.50 m`, `Y_front = -17.38 m` (flush-proud of wing bezel!).
      - Deeply recessed shadowed lower abdomen cavity (`Z = 51.0..64.8 m`) stepping back cleanly before the proud lower waist latch bar (`Z = 48.0..50.4 m`).
  - Volcanic Buster Chest Cannon (`Bone_Volcanic_Core` at `Z = 67.50 m`):
      - DELETED the clipping `16.5 x 16.5 m` flat grey slab (`Volcanic_InnerChamber_Back`).
      - Built a precision multi-tier octagonal/circular Plasma Reactor Cannon (`R_outer = 3.95 m`, ribbed chrome accelerator rings,
        8-vane dark-gold armor iris petals, deep concave glowing solar plasma core lens `R = 2.45 m`) cleanly aligned to `Z = 67.50 m`!
  - Preserves Head, Shoulders_Arms, Back_Anubian, Pelvis_Thighs, Legs_Knees_Feet, Crawler_Treads_Cannons 100% untouched!

Run:
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/overhaul_chest_v4.py
"""

import math
import os
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
TEX_DIR = os.path.join(ROOT, "assets", "textures")


def run_blender():
    import bpy
    import bmesh
    from mathutils import Euler, Vector

    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import blender_mecha_lib as lib

    def rot_deg_from_mat(m):
        e = m.to_euler("XYZ")
        return (math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))

    def make_packed_pbr_mat(name, alb_path, orm_path, emit_path=None, norm_path=None, coat=0.0, coat_rough=0.10, emit_str=0.20, norm_str=0.85):
        mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.35
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        def load_pack(path, cs):
            base = os.path.basename(path)
            for im in list(bpy.data.images):
                if im.name == base or im.filepath == path:
                    bpy.data.images.remove(im)
            img = bpy.data.images.load(path, check_existing=False)
            img.name = base
            img.colorspace_settings.name = cs
            img.pack()
            return img

        t_alb = nt.nodes.new("ShaderNodeTexImage")
        t_alb.image = load_pack(alb_path, "sRGB")
        nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

        t_orm = nt.nodes.new("ShaderNodeTexImage")
        t_orm.image = load_pack(orm_path, "Non-Color")
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

        if emit_path and os.path.exists(emit_path):
            t_em = nt.nodes.new("ShaderNodeTexImage")
            t_em.image = load_pack(emit_path, "sRGB")
            nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit_str

        if norm_path and os.path.exists(norm_path):
            t_nrm = nt.nodes.new("ShaderNodeTexImage")
            t_nrm.image = load_pack(norm_path, "Non-Color")
            nrm_node = nt.nodes.new("ShaderNodeNormalMap")
            nrm_node.inputs["Strength"].default_value = norm_str
            nt.links.new(t_nrm.outputs["Color"], nrm_node.inputs["Color"])
            nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])
        return mat

    def make_planar_uv_poly(name, pts_2d, depth, loc, mat, col, plane="XZ", bevel_w=0.02, uv_scale_x=7.05, uv_scale_z=6.75, u_anchor=0.30, v_anchor=-15.55, sx=1.0):
        obj = lib.add_extruded_poly(name, pts_2d, depth, loc, mat, col, plane=plane, bevel_w=bevel_w, bevel_seg=1)
        me = obj.data
        uv_layer = me.uv_layers.active or me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            for li in poly.loop_indices:
                v = me.vertices[me.loops[li].vertex_index].co
                lx = v.x * sx
                if plane == "XZ":
                    uv_layer.data[li].uv = ((lx - u_anchor) / uv_scale_x, (v.z - v_anchor) / uv_scale_z)
                else:
                    uv_layer.data[li].uv = (lx / uv_scale_x + 0.5, v.y / uv_scale_z + 0.5)
        return obj

    def add_quadrant_4cup_plate(name, center_xyz, tile_size, cup_r, depth_in, back_thick, mat_gold, mat_cup_well, col, parent_fn):
        """Watertight perforated 24K square gold quadrant tile stamped with 2x2 OPEN concave hemispherical emitter bowls."""
        bm = bmesh.new()
        qcx, cy_front, qcz = center_xyz
        sub = tile_size * 0.5
        half = sub * 0.5
        segs = 24

        def square_ring_pts(cx, cz, h, n):
            pts = []
            for k in range(n):
                ang = (2.0 * math.pi * k) / n
                ca, sa = math.cos(ang), math.sin(ang)
                m = max(abs(ca), abs(sa))
                pts.append((cx + (ca / m) * h, cz + (sa / m) * h))
            return pts

        for ox in (-half, half):
            for oz in (-half, half):
                cx, cz = qcx + ox, qcz + oz
                sq_pts = square_ring_pts(cx, cz, half, segs)
                r_sq = [bm.verts.new((px, cy_front, pz)) for (px, pz) in sq_pts]
                y_back = cy_front + depth_in + back_thick
                r_bk = [bm.verts.new((px, y_back, pz)) for (px, pz) in sq_pts]

                bowl_specs = [
                    (cup_r,        0.005),
                    (cup_r * 0.90, depth_in * 0.24),
                    (cup_r * 0.70, depth_in * 0.56),
                    (cup_r * 0.42, depth_in * 0.84),
                ]
                bowl_rings = []
                for rad, dy in bowl_specs:
                    ring = []
                    for k in range(segs):
                        ang = (2.0 * math.pi * k) / segs
                        ring.append(bm.verts.new((cx + rad * math.cos(ang), cy_front + dy, cz + rad * math.sin(ang))))
                    bowl_rings.append(ring)

                for k in range(segs):
                    kn = (k + 1) % segs
                    bm.faces.new((r_sq[k], r_sq[kn], bowl_rings[0][kn], bowl_rings[0][k]))
                for bi in range(len(bowl_rings) - 1):
                    for k in range(segs):
                        kn = (k + 1) % segs
                        bm.faces.new((bowl_rings[bi][k], bowl_rings[bi][kn], bowl_rings[bi + 1][kn], bowl_rings[bi + 1][k]))
                v_ctr = bm.verts.new((cx, cy_front + depth_in, cz))
                for k in range(segs):
                    kn = (k + 1) % segs
                    bm.faces.new((bowl_rings[-1][k], bowl_rings[-1][kn], v_ctr))
                for k in range(segs):
                    kn = (k + 1) % segs
                    bm.faces.new((r_sq[kn], r_sq[k], r_bk[k], r_bk[kn]))
                bm.faces.new(list(reversed(r_bk)))

        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.002)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(name, me)
        col.objects.link(obj)
        obj.data.materials.append(mat_gold)
        obj.data.materials.append(mat_cup_well)
        for p in obj.data.polygons:
            if p.center.y > cy_front + depth_in * 0.30 and p.center.y < cy_front + depth_in + 0.01:
                p.material_index = 1
            p.use_smooth = (p.center.y > cy_front + 0.003)
        parent_fn(obj)
        return obj

    def add_recessed_screw_bore(name, cx, cy_front, cz, r_outer, mat_black, mat_screw, col, parent_fn):
        objs = []
        objs.append(parent_fn(lib.add_cyl(
            f"{name}_Well", r_outer, 0.22, (cx, cy_front + 0.04, cz),
            mat_black, col, rot_deg=(90, 0, 0), verts=20, bevel_w=0.03, hollow_r=r_outer * 0.72,
        )))
        objs.append(parent_fn(lib.add_cyl(
            f"{name}_Head", r_outer * 0.68, 0.14, (cx, cy_front + 0.08, cz),
            mat_screw, col, rot_deg=(90, 0, 0), verts=18, bevel_w=0.03,
        )))
        for stag, sx_w, sz_h in (("H", r_outer * 0.90, r_outer * 0.22), ("V", r_outer * 0.22, r_outer * 0.90)):
            objs.append(parent_fn(lib.add_box(
                f"{name}_Slot_{stag}", (sx_w, 0.09, sz_h), (cx, cy_front + 0.01, cz),
                mat_black, col, bevel_w=0.01, bevel_seg=1,
            )))
        return objs

    bpy.ops.wm.open_mainfile(filepath=BLEND)
    arm_obj = bpy.data.objects["Armature_DekaBase"]
    col_torso = bpy.data.collections["Torso_Chest"]

    mats = {
        "white": bpy.data.materials["Mat_Anubicium_White"],
        "white_alt": bpy.data.materials["Mat_Anubicium_WhitePanel"],
        "dark": bpy.data.materials["Mat_Anubicium_Dark"],
        "silver": bpy.data.materials["Mat_Anubicium_Silver"],
        "grid": bpy.data.materials.get("Mat_Chest_Grid"),
    }

    mats["piano_black"] = lib._make_pbr_mat(
        "Mat_PianoBlack_ABS", (0.004, 0.005, 0.008),
        metallic=0.08, roughness=0.14, coat=0.70, coat_rough=0.06,
        ao_dark=0.30, noise_scale=0.6, rough_var=0.02, bump_strength=0.004,
    )
    bsdf_pb = next((n for n in mats["piano_black"].node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_pb and "Specular IOR Level" in bsdf_pb.inputs:
        bsdf_pb.inputs["Specular IOR Level"].default_value = 0.34

    mats["vent_jet_black"] = lib._make_pbr_mat(
        "Mat_Chest_VentJetBlack", (0.002, 0.003, 0.005),
        metallic=0.02, roughness=0.58, coat=0.0, coat_rough=0.30,
        ao_dark=0.22, noise_scale=1.0, rough_var=0.015, bump_strength=0.002,
    )
    bsdf_vb = next((n for n in mats["vent_jet_black"].node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_vb and "Specular IOR Level" in bsdf_vb.inputs:
        bsdf_vb.inputs["Specular IOR Level"].default_value = 0.10

    mats["screw_gunmetal"] = lib._make_pbr_mat(
        "Mat_Chest_ScrewGunmetal", (0.055, 0.060, 0.072),
        metallic=0.78, roughness=0.30, coat=0.15, coat_rough=0.20,
        ao_dark=0.28, noise_scale=1.2, rough_var=0.02, bump_strength=0.003,
    )

    mats["pillar_chrome"] = lib._make_pbr_mat(
        "Mat_Chest_PillarChrome", (0.90, 0.93, 0.97),
        metallic=0.95, roughness=0.08, coat=0.45, coat_rough=0.04,
        emission_col=(0.82, 0.86, 0.92), emission_strength=0.06,
        ao_dark=0.12, noise_scale=1.0, rough_var=0.01, bump_strength=0.001,
    )

    mats["prism_crystal"] = lib._make_pbr_mat(
        "Mat_Prism_CrystalCyan", (0.06, 0.72, 0.94),
        metallic=0.0, roughness=0.02, coat=1.0, coat_rough=0.015,
        transmission=0.92, ior=1.49,
        emission_col=(0.0, 0.0, 0.0), emission_strength=0.0,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    bsdf_pc = next((n for n in mats["prism_crystal"].node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf_pc and "Alpha" in bsdf_pc.inputs:
        bsdf_pc.inputs["Alpha"].default_value = 0.34
    mats["prism_crystal"].blend_method = "BLEND"

    mats["prism_inner_teal"] = lib._make_pbr_mat(
        "Mat_Prism_InnerTeal", (0.004, 0.12, 0.22),
        metallic=0.55, roughness=0.20, coat=0.25, coat_rough=0.10,
        ao_dark=0.18, noise_scale=1.0, rough_var=0.01, bump_strength=0.001,
    )
    mats["prism_inner_mullion"] = lib._make_pbr_mat(
        "Mat_Prism_InnerMullion", (0.70, 0.95, 1.00),
        metallic=0.80, roughness=0.10, coat=0.45, coat_rough=0.05,
        emission_col=(0.55, 0.94, 1.00), emission_strength=0.85,
        ao_dark=0.02, noise_scale=1.0, rough_var=0.01, bump_strength=0.0,
    )

    mats["vac_gold_24k"] = lib._make_pbr_mat(
        "Mat_Chest_VacGold24K", (1.00, 0.80, 0.14),
        metallic=0.90, roughness=0.15, coat=0.42, coat_rough=0.06,
        emission_col=(1.00, 0.78, 0.12), emission_strength=0.20,
        ao_dark=0.08, noise_scale=1.0, rough_var=0.01, bump_strength=0.001,
    )
    mats["vac_gold_well"] = lib._make_pbr_mat(
        "Mat_Chest_VacGoldWell", (0.86, 0.56, 0.05),
        metallic=0.86, roughness=0.22, coat=0.22, coat_rough=0.12,
        emission_col=(0.82, 0.52, 0.04), emission_strength=0.10,
        ao_dark=0.22, noise_scale=1.0, rough_var=0.012, bump_strength=0.001,
    )

    # Radiant Solar Plasma Lens (Multi-layer recessed contrast: fiery amber outer ring + crisp pinpoint core — ZERO flat cream blowout!)
    mats["volc_plasma_outer"] = lib._make_pbr_mat(
        "Mat_Volcanic_PlasmaOuter", (0.98, 0.42, 0.03),
        metallic=0.22, roughness=0.14, coat=0.75, coat_rough=0.06,
        emission_col=(1.00, 0.38, 0.02), emission_strength=1.45,
        ao_dark=0.08, rough_var=0.0, bump_strength=0.0,
    )
    mats["volc_plasma_core"] = lib._make_pbr_mat(
        "Mat_Volcanic_PlasmaCore", (1.00, 0.90, 0.42),
        metallic=0.10, roughness=0.06, coat=0.85, coat_rough=0.04,
        emission_col=(1.00, 0.72, 0.12), emission_strength=3.35,
        ao_dark=0.0, rough_var=0.0, bump_strength=0.0,
    )
    mats["volc_accel_gold"] = lib._make_pbr_mat(
        "Mat_Volcanic_AccelGold", (0.96, 0.72, 0.12),
        metallic=0.92, roughness=0.18, coat=0.45, coat_rough=0.08,
        emission_col=(1.00, 0.56, 0.04), emission_strength=0.65,
        ao_dark=0.14, noise_scale=1.0, rough_var=0.01, bump_strength=0.002,
    )
    mats["satin_prow_black"] = lib._make_pbr_mat(
        "Mat_Prow_SatinBlack", (0.006, 0.007, 0.010),
        metallic=0.08, roughness=0.28, coat=0.35, coat_rough=0.18,
        ao_dark=0.30, noise_scale=0.8, rough_var=0.02, bump_strength=0.004,
    )

    mats["tab_crimson"] = lib._make_pbr_mat(
        "Mat_Tab_Crimson", (0.18, 0.002, 0.004),
        metallic=0.12, roughness=0.12, coat=0.72, coat_rough=0.05,
        transmission=0.22, ior=1.48, ao_dark=0.22, rough_var=0.015, bump_strength=0.002,
    )
    mats["side_blue"] = bpy.data.materials.get("Mat_SideWindow_RoyalBlue") or lib._make_pbr_mat(
        "Mat_SideWindow_RoyalBlue", (0.004, 0.052, 0.42),
        metallic=0.66, roughness=0.20, coat=0.28, coat_rough=0.12, ao_dark=0.22,
    )
    mats["side_blue_seam"] = bpy.data.materials.get("Mat_SideWindow_DeepNavySeam") or lib._make_pbr_mat(
        "Mat_SideWindow_DeepNavySeam", (0.002, 0.014, 0.12),
        metallic=0.34, roughness=0.22, coat=0.28, coat_rough=0.14, ao_dark=0.25,
    )
    mats["waist_cobalt"] = bpy.data.materials.get("Mat_Waist_DeepCobalt") or lib._make_pbr_mat(
        "Mat_Waist_DeepCobalt", (0.002, 0.025, 0.34),
        metallic=0.38, roughness=0.14, coat=0.35, coat_rough=0.12, ao_dark=0.20,
    )

    mat_gold_foil = make_packed_pbr_mat(
        "Mat_Chest_GoldFoil_2K",
        os.path.join(TEX_DIR, "chest_wing_gold_albedo.png"),
        os.path.join(TEX_DIR, "chest_wing_gold_orm.png"),
        emit_path=os.path.join(TEX_DIR, "chest_wing_gold_emit.png"),
        norm_path=os.path.join(TEX_DIR, "chest_wing_gold_normal.png"),
        coat=0.0, coat_rough=0.10, emit_str=0.07, norm_str=0.60,
    )

    removed = 0
    for obj in list(col_torso.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
        removed += 1
    print(f"[Chest v4 Elongated + Volcanic Cannon] Surgical rebuild: removed {removed} old Torso_Chest objects")

    # Ensure retractable 4-Quad Gold Bay bone exists so the 16-cup bay glides cleanly out of the firing port during Volcanic Buster!
    if "Bone_Chest_MidGold" not in arm_obj.data.bones:
        bpy.ops.object.select_all(action="DESELECT")
        arm_obj.select_set(True)
        bpy.context.view_layer.objects.active = arm_obj
        bpy.ops.object.mode_set(mode="EDIT")
        eb = arm_obj.data.edit_bones
        nb = eb.new("Bone_Chest_MidGold")
        nb.head = (0.0, -16.20, 67.50)
        nb.tail = (0.0, -17.50, 67.50)
        nb.parent = eb["Bone_Torso_Upper"]
        bpy.ops.object.mode_set(mode="OBJECT")
        bpy.context.view_layer.update()

    def PT(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Torso_Upper")
        return obj

    def PV(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Volcanic_Core")
        return obj

    def PM(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Chest_MidGold")
        return obj

    # Forward depth offset: pushes chest prow from Y_front=-14.67m -> -17.32m (+7.4m proud of blue wall, +2.44m ahead of knees!)
    DY = -2.65

    # =========================================================================
    # 1. CORE TORSO CHASSIS + SOLID CHAMFERED DX FORWARD PROW HOUSING (ZERO hollow floating neck!)
    # =========================================================================
    torso_rings = [
        (0.0,  lib.rect_chamfer_pts(21.0, 21.4, 1.4, cy=2.4)),
        (7.5,  lib.rect_chamfer_pts(22.6, 22.8, 1.5, cy=2.4)),
        (16.0, lib.rect_chamfer_pts(24.6, 24.0, 1.7, cy=2.2)),
        (25.0, lib.rect_chamfer_pts(25.4, 24.2, 1.7, cy=2.2)),
        (27.5, lib.rect_chamfer_pts(23.2, 22.4, 1.6, cy=2.2)),
    ]
    PT(lib.add_lofted_hull("Torso_Main_Chassis", torso_rings, (0.0, 0.0, 50.0), mats["white"], col_torso, bevel_w=0.22))

    # Solid mechanical forward chest housing bridging Y=-9.90 .. -14.10 cleanly (+0.15m clearance behind closed Wing WhiteBacking Y_back=-14.25!)
    prow_shroud_rings = [
        (0.0,  lib.rect_chamfer_pts(20.6, 3.8, 1.0, cy=-11.8)),   # Z=48.20 (front=-13.70, cleanly ahead of Pelvis Y=-8.85!)
        (3.8,  lib.rect_chamfer_pts(22.2, 4.4, 1.2, cy=-11.9)),   # Z=52.00 (front=-14.10)
        (15.0, lib.rect_chamfer_pts(23.6, 4.4, 1.3, cy=-11.9)),   # Z=63.20 (front=-14.10)
        (27.8, lib.rect_chamfer_pts(23.8, 4.4, 1.3, cy=-11.9)),   # Z=76.00 (front=-14.10)
        (30.0, lib.rect_chamfer_pts(21.4, 4.0, 1.2, cy=-11.8)),   # Z=78.20 (front=-13.80)
    ]
    PT(lib.add_lofted_hull("Torso_FrontProw_Shroud", prow_shroud_rings, (0.0, 0.0, 48.20), mats["white"], col_torso, bevel_w=0.18))
    # Armored satin-black side-flank structural ribs along thickened prow cheeks (LOW-2: satin roughness=0.28, zero mirror reflection!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Torso_ProwFlankTrim_{tag}",    (0.85, 4.2, 26.2), (sx * 12.15, -11.95, 63.40), mats["satin_prow_black"], col_torso, bevel_w=0.08))
        PT(lib.add_box(f"Torso_ProwFlankWhiteRib_{tag}",(0.95, 3.5, 2.2),  (sx * 12.22, -12.05, 65.05), mats["white"], col_torso, bevel_w=0.06))
        PT(lib.add_box(f"Torso_ProwFlankLowerRim_{tag}",(0.95, 3.3, 1.8),  (sx * 11.45, -11.95, 50.80), mats["white"], col_torso, bevel_w=0.06))

    # Top deck extended cleanly forward over prow housing (`Y_front ≈ -14.8`)
    PT(lib.add_box("Torso_TopDeck_Black", (19.6, 20.8, 1.40), (0.0, -0.6, 77.45), mats["piano_black"], col_torso, bevel_w=0.16))
    PT(lib.add_cyl("Torso_DeckNeckCollar", 5.35, 0.65, (0.0, 2.55, 78.20), mats["piano_black"], col_torso, verts=32, bevel_w=0.10, hollow_r=4.65))
    PT(lib.add_box("Torso_DeckCenterBridge", (5.8, 7.2, 0.55), (0.0, -7.0, 78.25), mats["piano_black"], col_torso, bevel_w=0.08))
    for gi in range(6):
        PT(lib.add_box(f"Torso_DeckCenterSlit_{gi}", (4.4, 0.30, 0.24), (0.0, -9.2 + gi * 0.62, 78.55), mats["dark"], col_torso, bevel_w=0.02, bevel_seg=1))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Torso_TopWhiteRim_{tag}", (2.8, 20.6, 1.30), (sx * 10.6, -0.4, 77.55), mats["white"], col_torso, bevel_w=0.16))
        PT(lib.add_box(f"Torso_DeckSideIsland_{tag}", (4.2, 14.8, 0.48), (sx * 7.4, -1.6, 78.28), mats["piano_black"], col_torso, bevel_w=0.08))
        for ri, ry in enumerate((-6.2, -3.2, -0.2)):
            PT(lib.add_box(f"Torso_DeckTechRib_{tag}_{ri}", (3.2, 0.42, 0.28), (sx * 7.4, ry, 78.60), mats["dark"], col_torso, bevel_w=0.03, bevel_seg=1))

        PT(lib.add_box(f"Torso_DeckFrontHingeBlock_{tag}", (2.35, 3.55, 2.75), (sx * 3.75, -12.45 + DY, 77.60), mats["piano_black"], col_torso, bevel_w=0.10))
        PT(lib.add_box(f"Torso_DeckFrontHingeRib_{tag}",   (1.95, 0.50, 0.36), (sx * 3.75, -14.12 + DY, 76.90), mats["piano_black"], col_torso, bevel_w=0.04))
        PT(lib.add_box(f"Torso_DeckFrontHingeTop_{tag}",   (2.10, 1.25, 0.46), (sx * 3.75, -13.35 + DY, 78.90), mats["dark"], col_torso, bevel_w=0.04))

        # Prominent rounded semicircular pearl-white hinge ears peeking cleanly above elevated inner wing shoulder (`Z=78.45`)!
        PT(lib.add_box(f"Torso_CollarWhiteShelf_{tag}",  (2.55, 2.65, 1.75), (sx * 5.45, -12.40 + DY, 77.10), mats["white"], col_torso, bevel_w=0.12))
        PT(lib.add_cyl(f"Torso_CollarHingeEar_{tag}",    0.92, 2.00, (sx * 5.45, -12.55 + DY, 78.85), mats["white"], col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.12))
        PT(lib.add_box(f"Torso_CollarHingeStem_{tag}",   (1.84, 1.95, 1.35), (sx * 5.45, -12.55 + DY, 78.15), mats["white"], col_torso, bevel_w=0.08))

    # Recessed Pearl-White Upper Bulkhead & Dark Cuirass Core cleanly behind Y=-14.10 (+0.15m clearance behind closed wings!)
    PT(lib.add_box("Torso_FrontWhiteFace",     (21.4, 2.2, 14.2), (0.0, -13.00, 71.20), mats["white"], col_torso, bevel_w=0.18))
    PT(lib.add_box("Torso_CuirassBridge_Core", (13.6, 2.2, 28.6), (0.0, -13.10, 62.60), mats["piano_black"], col_torso, bevel_w=0.18))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_WhiteRecessWall_{tag}",  (3.80, 2.15, 4.60), (sx * 4.70, -12.05 + DY, 75.15), mats["white"], col_torso, bevel_w=0.12))
        PT(lib.add_box(f"Chest_WhiteTrackBack_{tag}",   (2.20, 1.65, 12.2), (sx * 3.95, -12.25 + DY, 68.50), mats["white"], col_torso, bevel_w=0.10))
        PT(lib.add_box(f"Chest_PillarOuterSocket_{tag}",(0.62, 1.15, 4.65), (sx * 4.18, -13.38 + DY, 67.30), mats["white"], col_torso, bevel_w=0.06))
        PT(lib.add_box(f"Chest_PillarBotStep_{tag}",    (1.65, 1.10, 0.72), (sx * 3.70, -13.38 + DY, 64.95), mats["white_alt"], col_torso, bevel_w=0.05))

    # =========================================================================
    # 2. SIDE WALL `—<` K-TRUSS & LOWER SKIRT (100% preserved Bandai DX side accuracy!)
    # =========================================================================
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        side_tilt = sx * 5.8
        s_rot = (0.0, side_tilt, 0.0)
        s_rm = Euler((0.0, math.radians(side_tilt), 0.0), "XYZ").to_matrix()
        s_orig = Vector((sx * 12.15, 1.4, 66.8))
        def s_pt(lx, ly, lz):
            return tuple(s_orig + s_rm @ Vector((lx, ly, lz)))

        PT(lib.add_box(f"Torso_SideWall_Glass_{tag}", (1.3, 19.2, 18.8), s_pt(0.0, 0.0, 0.0), mats["side_blue"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        ch_rm = s_rm @ Euler((0.0, 0.0, math.radians(sx * -45.0)), "XYZ").to_matrix()
        ch_orig = Vector((sx * 11.45, -8.85, 66.8))
        PT(lib.add_box(f"Torso_SideFrontChamferGlass_{tag}", (0.85, 3.45, 18.6), tuple(ch_orig), mats["side_blue"], col_torso, rot_deg=rot_deg_from_mat(ch_rm), bevel_w=0.05))
        for vi, ly_v in enumerate((-6.8, -3.4, 0.0, 3.4, 6.8)):
            PT(lib.add_box(f"Torso_SideGlassVertRib_{tag}_{vi}", (0.08, 0.09, 18.2), s_pt(sx * 0.65, ly_v, 0.0), mats["side_blue_seam"], col_torso, rot_deg=s_rot, bevel_w=0.01, bevel_seg=1))
        for ci, c_off in enumerate((-0.95, 0.0, 0.95)):
            ch_p = ch_orig + ch_rm @ Vector((sx * 0.43, c_off, 0.0))
            PT(lib.add_box(f"Torso_SideChamferVertRib_{tag}_{ci}", (0.08, 0.08, 18.0), tuple(ch_p), mats["side_blue_seam"], col_torso, rot_deg=rot_deg_from_mat(ch_rm), bevel_w=0.01, bevel_seg=1))
        for fi in range(8):
            lz_f = -7.6 + fi * 2.18
            if abs(lz_f - (-1.75)) < 1.35:
                continue
            PT(lib.add_box(f"Torso_SideGlassFlute_{tag}_{fi}", (0.07, 18.6, 0.08), s_pt(sx * 0.65, 0.0, lz_f), mats["side_blue_seam"], col_torso, rot_deg=s_rot, bevel_w=0.01, bevel_seg=1))
            ch_fp = ch_orig + ch_rm @ Vector((sx * 0.43, 0.0, lz_f))
            PT(lib.add_box(f"Torso_SideChamferFlute_{tag}_{fi}", (0.07, 3.40, 0.08), tuple(ch_fp), mats["side_blue_seam"], col_torso, rot_deg=rot_deg_from_mat(ch_rm), bevel_w=0.01, bevel_seg=1))

        for lz, h_th in ((-9.25, 1.25), (9.25, 1.25)):
            PT(lib.add_box(f"Torso_SideKBeamH_{tag}_{int(lz*10+100)}", (1.68, 19.6, h_th), s_pt(sx * 0.14, 0.0, lz), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        PT(lib.add_box(f"Torso_SideKBeamH_{tag}_83", (1.76, 19.4, 2.15), s_pt(sx * 0.15, 0.0, -1.75), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        ch_mid_p = ch_orig + ch_rm @ Vector((sx * 0.16, 0.0, -1.75))
        PT(lib.add_box(f"Torso_SideChamferMidBar_{tag}", (1.15, 3.65, 2.15), tuple(ch_mid_p), mats["white"], col_torso, rot_deg=rot_deg_from_mat(ch_rm), bevel_w=0.06))
        PT(lib.add_box(f"Torso_SideBorderV_{tag}_17", (1.70, 1.30, 19.4), s_pt(sx * 0.12, 9.55, 0.0), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.05))
        tf_pts = [(-9.55, 9.25), (-6.05, 9.25), (-9.55, 5.75)]
        PT(lib.add_extruded_poly(f"Torso_SideTopFrontWedge_{tag}", tf_pts, 1.68, s_pt(sx * 0.14, 0.0, 0.0), mats["white"], col_torso, plane="YZ", rot_deg=s_rot, bevel_w=0.05))
        k_up_rm = s_rm @ Euler((math.radians(48.3), 0.0, 0.0), "XYZ").to_matrix()
        PT(lib.add_box(f"Torso_SideKStrut_Up_{tag}", (1.78, 14.8, 2.05), s_pt(sx * 0.16, 3.65, 3.70), mats["white"], col_torso, rot_deg=rot_deg_from_mat(k_up_rm), bevel_w=0.06))
        k_dn_rm = s_rm @ Euler((math.radians(-52.9), 0.0, 0.0), "XYZ").to_matrix()
        PT(lib.add_box(f"Torso_SideKStrut_Dn_{tag}", (1.78, 9.8, 2.05), s_pt(sx * 0.16, 1.60, -5.45), mats["white"], col_torso, rot_deg=rot_deg_from_mat(k_dn_rm), bevel_w=0.06))

        PT(lib.add_box(f"Torso_LowerSill_White_{tag}",    (1.56, 19.0, 1.65), (sx * 11.42, 1.4, 56.25), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        PT(lib.add_box(f"Torso_LowerGroove_Dark_{tag}",   (1.36, 18.6, 0.30), (sx * 11.24, 1.4, 55.25), mats["dark"], col_torso, rot_deg=s_rot, bevel_w=0.02))
        PT(lib.add_box(f"Torso_LowerChannel_White_{tag}", (1.46, 18.6, 1.65), (sx * 11.16, 1.4, 54.25), mats["white_alt"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        PT(lib.add_box(f"Torso_LowerSkirt_White_{tag}",   (1.54, 18.8, 1.75), (sx * 11.02, 1.4, 52.55), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        PT(lib.add_box(f"Torso_LowerPanelRib_{tag}",      (1.58, 0.24, 3.20), (sx * 11.12, 5.2, 53.60), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.03))
        PT(lib.add_box(f"Torso_LowerBand_Black_{tag}",    (1.38, 18.0, 1.15), (sx * 10.82, 1.4, 51.05), mats["piano_black"], col_torso, rot_deg=s_rot, bevel_w=0.06))

    # =========================================================================
    # 3. SCULPTED MULTI-TIER VOLCANIC BUSTER REACTOR CANNON (`Bone_Volcanic_Core` @ Z=67.50m!)
    #    - Strictly R_outer = 2.38m (D=4.76m): +0.18m clearance from flanking pillars (|X|=2.56m) AND +0.47m below louvers (Z=70.35m)!
    #    - Stowed at volc_y=-13.60m (front lip -14.88m, STRICTLY behind closed gold bay Y_back=-15.06m -> 0% closed leak!).
    #    - Telescopes ΔY=-3.75m out of the retracted gold-bay port to Y_lip=-18.63m with 8 PROUD chamfered iris vanes & recessed core!
    # =========================================================================
    volc_z = 67.50
    volc_y = -13.60
    # Outer beveled piano-black octagonal barrel collar (`R=2.38m`, `Y=[-14.60..-12.60]` stowed -> `[-18.35..-16.35]` open!)
    PV(lib.add_cyl("Volcanic_Barrel_OctShroud",    2.38, 2.00, (0.0, volc_y,        volc_z), mats["piano_black"], col_torso, rot_deg=(90, 0, 0), verts=8,  bevel_w=0.10, hollow_r=1.88))
    # Concentric machined titanium/silver accelerator muzzle ring (`R=2.00m`, `Y_front=volc_y-1.12`)
    PV(lib.add_cyl("Volcanic_Accel_OuterRing",     2.00, 1.50, (0.0, volc_y - 0.37, volc_z), mats["silver"],      col_torso, rot_deg=(90, 0, 0), verts=32, bevel_w=0.06, hollow_r=1.62))
    # Deep dark ribbed inner barrel throat wall (`R=1.66m`) creating real visual depth inside the cannon mouth!
    PV(lib.add_cyl("Volcanic_InnerThroat_Wall",    1.66, 1.20, (0.0, volc_y - 0.10, volc_z), mats["vent_jet_black"], col_torso, rot_deg=(90, 0, 0), verts=28, hollow_r=1.48))
    PV(lib.add_cyl("Volcanic_PlasmaLens_Back",     1.60, 0.36, (0.0, volc_y + 0.45, volc_z), mats["dark"],        col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.03))
    # Deep recessed fiery solar-amber outer plasma ring (`Y=volc_y-0.38`, emission=1.45 -> rich amber contrast, zero cream blowout!)
    PV(lib.add_cyl("Volcanic_PlasmaLens_Outer",    1.48, 0.34, (0.0, volc_y - 0.38, volc_z), mats["volc_plasma_outer"], col_torso, rot_deg=(90, 0, 0), verts=28, bevel_w=0.06))
    # Dark machined turbine crosshair & concentric ring hovering proud IN FRONT of the amber plasma lens (`Y=volc_y-0.64`)!
    PV(lib.add_cyl("Volcanic_Core_GridRing",       1.24, 0.14, (0.0, volc_y - 0.64, volc_z), mats["piano_black"], col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.02, hollow_r=0.98))
    for ci in range(4):
        cang = ci * 45.0
        PV(lib.add_box(f"Volcanic_Core_CrossStrut_{ci}", (2.92, 0.12, 0.16), (0.0, volc_y - 0.64, volc_z), mats["piano_black"], col_torso, rot_deg=(0, cang, 0), bevel_w=0.02, bevel_seg=1))
    # Pinpoint blazing incandescent inner solar bullseye core (`R=0.56m`, crisp hot center framed by dark turbine ring!)
    PV(lib.add_cyl("Volcanic_PlasmaLens_Bullseye", 0.56, 0.24, (0.0, volc_y - 0.58, volc_z), mats["volc_plasma_core"], col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.05))
    # 8 BOLD PROUD CHAMFERED IRIS VANES (`Y_front = volc_y - 1.28`, +0.16m AHEAD of chrome accel ring -> 100% readable Front & 3/4!)
    for vi in range(8):
        ang = (2.0 * math.pi * vi) / 8.0 + math.pi / 8.0
        vx = math.cos(ang) * 1.66
        vz = volc_z + math.sin(ang) * 1.66
        v_mat = mats["volc_accel_gold"] if (vi % 2 == 0) else mats["piano_black"]
        PV(lib.add_box(f"Volcanic_Iris_Vane_{vi}", (0.78, 0.44, 0.54), (vx, volc_y - 1.06, vz), v_mat, col_torso, rot_deg=(0, math.degrees(-ang), 0), bevel_w=0.04))

    # =========================================================================
    # 4. FORENSIC ELONGATED UPPER-CENTER CHEST CONSOLE (`Z = 65.2..77.55 m`, `DY = -2.65 m`)
    # =========================================================================
    # Split center black backing BELOW & ABOVE the open 4.8m Volcanic Cannon firing port (`Z=65.0..70.0m`) so port is a TRUE dark chamber!
    PT(lib.add_box("Chest_Center_BlackFrame_Low", (4.70, 2.30, 14.2), (0.0, -14.70, 57.90), mats["piano_black"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_Center_PortBackstop",   (5.10, 0.80, 5.40), (0.0, -12.35, 67.50), mats["vent_jet_black"], col_torso, bevel_w=0.06))
    # Dark side baffle seals bridging `|X|=2.20..2.62m` behind closed 4-quad gold bay (100% light-tight when closed!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_MidGold_SideBaffle_{tag}", (0.48, 2.80, 4.95), (sx * 2.40, -15.30, 67.50), mats["vent_jet_black"], col_torso, bevel_w=0.03))
    PT(lib.add_box("Chest_Prism_RearBulkhead",(4.65, 1.50, 3.85), (0.0, -11.30 + DY, 74.70), mats["piano_black"], col_torso, bevel_w=0.10))

    # 4a. OVERHANGING GLOSS-BLACK TRAPEZOIDAL TOP VISOR HOOD (trimmed -0.55m & set back 0.35m for crisp silver chin sightline!)
    hood_rings = [
        (0.0,  [(-2.46, -1.85), (2.46, -1.85), (2.56, 1.65), (-2.56, 1.65)]),
        (1.48, [(-2.64, -2.06), (2.64, -2.06), (2.70, 1.65), (-2.70, 1.65)]),
    ]
    PT(lib.add_lofted_hull("Chest_Prism_VisorHood", hood_rings, (0.0, -11.95 + DY, 76.02), mats["piano_black"], col_torso, bevel_w=0.12))

    # 4b. 2-TIER TRULY TRANSPARENT OCEAN-TEAL CRYSTAL BRIDGE CANOPY (`Z = 73.25..76.25`)
    PT(lib.add_box("Chest_Prism_InnerChamber",   (3.85, 0.70, 2.90), (0.0, -12.38 + DY, 74.75), mats["prism_inner_teal"], col_torso, bevel_w=0.04))
    PT(lib.add_box("Chest_Prism_InnerLowerSill", (3.55, 0.20, 0.15), (0.0, -13.68 + DY, 73.52), mats["prism_inner_mullion"], col_torso, bevel_w=0.02, bevel_seg=1))
    PT(lib.add_box("Chest_Prism_InnerMidSill",   (2.58, 0.20, 0.15), (0.0, -13.56 + DY, 74.46), mats["prism_inner_mullion"], col_torso, bevel_w=0.02, bevel_seg=1))
    PT(lib.add_box("Chest_Prism_InnerTopBar",    (2.08, 0.20, 0.15), (0.0, -13.12 + DY, 75.98), mats["prism_inner_mullion"], col_torso, bevel_w=0.02, bevel_seg=1))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_Prism_InnerDiag_{tag}",     (0.11, 0.16, 1.66), (sx * 1.18, -13.34 + DY, 75.22), mats["prism_inner_mullion"], col_torso, rot_deg=(16, sx * -10.0, 0), bevel_w=0.02, bevel_seg=1))
        PT(lib.add_box(f"Chest_Prism_InnerSkirtRib_{tag}", (0.11, 0.16, 1.16), (sx * 1.74, -13.58 + DY, 73.98), mats["prism_inner_mullion"], col_torso, rot_deg=(8, sx * -22.0, 0), bevel_w=0.02, bevel_seg=1))
    for mi, mx in enumerate((-0.60, 0.0, 0.60)):
        PT(lib.add_box(f"Chest_Prism_InnerMullion_{mi}", (0.10, 0.14, 1.46), (mx, -13.30 + DY, 75.22), mats["prism_inner_mullion"], col_torso, rot_deg=(16, 0, 0), bevel_w=0.015, bevel_seg=1))

    tier1_rings = [
        (0.00, [(-2.28, -1.58), (-1.66, -1.88), (1.66, -1.88), (2.28, -1.58), (2.26, 0.20), (-2.26, 0.20)]),
        (1.18, [(-2.08, -1.40), (-1.38, -1.75), (1.38, -1.75), (2.08, -1.40), (2.10, 0.20), (-2.10, 0.20)]),
    ]
    t1 = PT(lib.add_lofted_hull("Chest_Prism_LowerCrystal", tier1_rings, (0.0, -12.28 + DY, 73.25), mats["prism_crystal"], col_torso, bevel_w=0.03, bevel_seg=1))
    t1.visible_shadow = False
    t1.data.polygons.foreach_set("use_smooth", [False] * len(t1.data.polygons))
    t1.data.update()

    tier2_rings = [
        (0.00, [(-1.42, -1.65), (1.42, -1.65), (1.50, 0.20), (-1.50, 0.20)]),
        (1.86, [(-1.14, -1.18), (1.14, -1.18), (1.26, 0.20), (-1.26, 0.20)]),
    ]
    t2 = PT(lib.add_lofted_hull("Chest_Upper_BluePrism", tier2_rings, (0.0, -12.28 + DY, 74.40), mats["prism_crystal"], col_torso, bevel_w=0.03, bevel_seg=1))
    t2.visible_shadow = False
    t2.data.polygons.foreach_set("use_smooth", [False] * len(t2.data.polygons))
    t2.data.update()

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        cheek_rings = [
            (0.00, [(sx * 2.22, -1.44), (sx * 2.55, -1.30), (sx * 2.52, 0.65), (sx * 2.18, 0.65)]),
            (3.00, [(sx * 1.66, -0.84), (sx * 2.10, -0.76), (sx * 2.16, 0.65), (sx * 1.70, 0.65)]),
        ]
        if sx < 0:
            cheek_rings = [(z, list(reversed(pts))) for z, pts in cheek_rings]
        PT(lib.add_lofted_hull(f"Chest_Prism_BlackSideCheek_{tag}", cheek_rings, (0.0, -12.28 + DY, 73.20), mats["piano_black"], col_torso, bevel_w=0.05))

    # 4c. SQUAT BACKWARD-SLOPED CHAMFERED JET-BLACK LOUVERED VENT PROW (`Z = 70.35..73.25`, slope -6.15°)
    prow_rings = [
        (0.00, [(-2.30, -1.58), (-1.98, -1.94), (1.98, -1.94), (2.30, -1.58), (2.30, 0.60), (-2.30, 0.60)]),
        (2.90, [(-2.26, -1.34), (-1.90, -1.64), (1.90, -1.64), (2.26, -1.34), (2.28, 0.60), (-2.28, 0.60)]),
    ]
    PT(lib.add_lofted_hull("Chest_Vent_MainBlock", prow_rings, (0.0, -12.35 + DY, 70.35), mats["piano_black"], col_torso, bevel_w=0.08))
    PT(lib.add_box("Chest_Vent_CenterTick", (0.24, 0.14, 0.15), (0.0, -14.06 + DY, 72.88), mats["vent_jet_black"], col_torso, rot_deg=(-6.15, 0, 0), bevel_w=0.02, bevel_seg=1))
    trap_pts = [(-1.06, -0.72), (1.06, -0.72), (1.76, 0.72), (-1.76, 0.72)]
    PT(lib.add_extruded_poly("Chest_Vent_TrapPocket", trap_pts, 0.14, (0.0, -14.10 + DY, 71.78), mats["vent_jet_black"], col_torso, plane="XZ", rot_deg=(-6.15, 0, 0), bevel_w=0.025))
    for li in range(5):
        t = li / 4.0
        slat_w = 2.08 + t * 1.32
        slat_z = 71.18 + t * 1.18
        y_prow = (-14.29 + DY) + 0.1035 * (slat_z - 70.35)
        slat_y = y_prow - 0.08
        PT(lib.add_box(f"Chest_Vent_BlackSlat_{li}", (slat_w, 0.14, 0.10), (0.0, slat_y, slat_z), mats["piano_black"], col_torso, rot_deg=(-14, 0, 0), bevel_w=0.015, bevel_seg=1))

    # 4d. TWIN ROUNDED CYLINDRICAL HINGE PILLARS (`X=±3.28m`, flanking the enlarged 4.50m Gold Bay!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        px = sx * 3.28
        py = -13.68 + DY
        PT(lib.add_cyl(f"Chest_Pillar_WhiteUpper_{tag}", 0.66, 1.85, (px, py, 70.95), mats["white"], col_torso, verts=24, bevel_w=0.07))
        dome_rings = [
            (0.00, lib.rect_chamfer_pts(1.32, 1.32, 0.62)),
            (0.24, lib.rect_chamfer_pts(1.18, 1.18, 0.55)),
            (0.46, lib.rect_chamfer_pts(0.90, 0.90, 0.42)),
            (0.60, lib.rect_chamfer_pts(0.48, 0.48, 0.22)),
        ]
        PT(lib.add_lofted_hull(f"Chest_Pillar_WhiteDome_{tag}", dome_rings, (px, py, 71.85), mats["white"], col_torso, bevel_w=0.04, bevel_seg=2))
        PT(lib.add_box(f"Chest_Pillar_WhiteSeam_{tag}", (0.06, 0.07, 1.80), (px, py - 0.64, 70.95), mats["white_alt"], col_torso, bevel_w=0.01, bevel_seg=1))
        PT(lib.add_cyl(f"Chest_Pillar_BlackSleeve_{tag}", 0.72, 4.90, (px, py, 67.50), mats["piano_black"], col_torso, verts=24, bevel_w=0.08))
        PT(lib.add_box(f"Chest_Pillar_SlotFrame_{tag}", (0.50, 0.24, 2.50), (px, py - 0.63, 67.50), mats["vent_jet_black"], col_torso, bevel_w=0.03))
        PT(lib.add_cyl(f"Chest_Pillar_ChromeBar_{tag}", 0.15, 2.15, (px, py - 0.65, 67.50), mats["pillar_chrome"], col_torso, verts=16, bevel_w=0.02))
        PT(lib.add_cyl(f"Chest_Pillar_LowerStem_{tag}", 0.58, 2.05, (px, py, 64.00), mats["white"], col_torso, verts=20, bevel_w=0.06))
        PT(lib.add_cyl(f"Chest_Pillar_LowerChrome_{tag}", 0.17, 1.65, (px, py - 0.46, 64.05), mats["pillar_chrome"], col_torso, verts=14, bevel_w=0.02))

    # 4e. PROUD RETRACTABLE 1:1 SQUARE 2x2 RADIANT 24K MIRROR-GOLD EMITTER BAY (`4.50m x 4.50m` on `Bone_Chest_MidGold`!)
    #     Closes flush-proud at Y_front=-17.38m; retracts cleanly inward/downward on Volcanic Buster so circular cannon emerges cleanly!
    gold_z = 67.50
    gold_y_front = -17.24
    PM(lib.add_box("Chest_MidGold_Housing", (4.50, 1.85, 4.50), (0.0, gold_y_front + 1.25, gold_z), mats["piano_black"], col_torso, bevel_w=0.08))
    PM(lib.add_box("Chest_MidGold_CrossH",  (4.36, 0.66, 0.24), (0.0, gold_y_front + 0.19, gold_z), mats["piano_black"], col_torso, bevel_w=0.03))
    PM(lib.add_box("Chest_MidGold_CrossV",  (0.24, 0.66, 4.36), (0.0, gold_y_front + 0.19, gold_z), mats["piano_black"], col_torso, bevel_w=0.03))
    for bz in (-2.13, 2.13):
        PM(lib.add_box(f"Chest_MidGold_RimH_{int(bz+5)}", (4.50, 0.66, 0.24), (0.0, gold_y_front + 0.19, gold_z + bz), mats["piano_black"], col_torso, bevel_w=0.03))
    for bx in (-2.13, 2.13):
        PM(lib.add_box(f"Chest_MidGold_RimV_{int(bx+5)}", (0.24, 0.66, 4.50), (bx, gold_y_front + 0.19, gold_z), mats["piano_black"], col_torso, bevel_w=0.03))

    for qx_i, qx in enumerate((-1.06, 1.06)):
        for qz_i, qz in enumerate((-1.06, 1.06)):
            add_quadrant_4cup_plate(
                f"Chest_MidGold_QuadPlate_{qx_i}_{qz_i}",
                center_xyz=(qx, gold_y_front, gold_z + qz),
                tile_size=1.90, cup_r=0.40, depth_in=0.28, back_thick=0.10,
                mat_gold=mats["vac_gold_24k"], mat_cup_well=mats["vac_gold_well"],
                col=col_torso, parent_fn=PM,
            )

    # =========================================================================
    # 5. DEEPLY RECESSED LOWER ABDOMEN CAVITY & PROTRUDING LOWER WAIST LATCH BAR (`Z = 47.4..64.8m`)
    # =========================================================================
    # Steps sharply BACK (`~2.0m` behind the proud gold bay & waist latch bar) matching the user GLB's dramatic tiered relief!
    PT(lib.add_box("Chest_Ab_DeepBlackChamber", (18.8, 2.4, 13.6), (0.0, -11.55 + DY, 57.60), mats["piano_black"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_Ab_CenterSpineCore",  (4.40, 1.65, 5.20), (0.0, -12.15 + DY, 62.60), mats["piano_black"], col_torso, bevel_w=0.10))
    PT(lib.add_box("Chest_Ab_CenterInnerRecess",(3.30, 0.30, 3.20), (0.0, -12.90 + DY, 62.50), mats["vent_jet_black"], col_torso, bevel_w=0.04))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_Ab_GuideRailIn_{tag}",  (0.68, 1.45, 12.6), (sx * 4.25, -12.50 + DY, 57.40), mats["piano_black"], col_torso, bevel_w=0.06))
        PT(lib.add_box(f"Chest_Ab_GuideRailOut_{tag}", (0.68, 1.45, 12.6), (sx * 7.85, -12.50 + DY, 57.40), mats["piano_black"], col_torso, bevel_w=0.06))
        PT(lib.add_box(f"Chest_Ab_RedTab_{tag}",       (1.68, 0.72, 3.05), (sx * 6.05, -12.76 + DY, 60.20), mats["tab_crimson"], col_torso, rot_deg=(-10, 0, 0), bevel_w=0.08))
        for vi in range(5):
            PT(lib.add_box(f"Chest_Ab_IntakeRib_{tag}_{vi}", (2.55, 0.54, 0.32), (sx * 6.05, -12.62 + DY, 53.20 + vi * 0.85), mats["dark"], col_torso, rot_deg=(-16, 0, 0), bevel_w=0.02, bevel_seg=1))
        # Lower white apron cleanly framed behind the elongated L-feet (`Z = 47.4..52.0`, Y=-14.9 well ahead of Pelvis -8.85!)
        PT(lib.add_box(f"Chest_Ab_WhiteApron_{tag}", (8.2, 2.45, 4.70), (sx * 7.05, -12.25 + DY, 49.75), mats["white"], col_torso, bevel_w=0.14))

    PT(lib.add_box("Chest_Ab_CobaltFrame",     (4.85, 1.55, 3.65), (0.0, -12.82 + DY, 57.55), mats["piano_black"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_Ab_CobaltPrism",     (3.85, 1.08, 2.75), (0.0, -13.42 + DY, 57.55), mats["waist_cobalt"], col_torso, bevel_w=0.14, bevel_seg=3))
    PT(lib.add_box("Chest_Ab_LowerWaistBlock", (5.10, 1.65, 4.40), (0.0, -12.55 + DY, 53.40), mats["piano_black"], col_torso, bevel_w=0.10))
    # Protruding Lower Waist Latch Bar & Knuckles stepping boldly forward between the elongated L-feet (`Z = 48.0..50.5`, `Y_front = -17.42`)!
    PT(lib.add_box("Chest_Ab_WaistLatchBar",   (6.40, 2.65, 2.35), (0.0, -13.45 + DY, 49.25), mats["piano_black"], col_torso, bevel_w=0.14))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_cyl(f"Chest_Ab_WaistKnuckle_{tag}", 1.00, 2.25, (sx * 1.85, -14.52 + DY, 49.25), mats["piano_black"], col_torso, rot_deg=(0, 90, 0), verts=22, bevel_w=0.08))

    # =========================================================================
    # 6. ELONGATED HEROIC BANDAI DX SOLAR V-WING DOORS (`Z = 46.80..79.10 m`, `H = 32.30 m`, `H/W = 1.20`!)
    # =========================================================================
    wing_cz = 62.95
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        bname = f"Bone_Chest_Hatch_{tag}"
        def PW(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, bname)
            return obj

        # 16-VERTEX CCW RINGS centered at (sx * 8.65, y, 62.95):
        # - Vertical span: local Z ∈ [-16.15, +16.15] -> world Z ∈ [46.80, 79.10] (32.30 m = 36.0% H, H/W = 1.20!)
        # - Forward plane: Y_front = -17.28 m (+2.40 m ahead of knees, +7.38 m proud of blue torso side-wall!)
        outer_pts_L = [
            (-4.45, -16.15),  # 0: L-foot bottom-inner (`world Z=46.80` — covers bare pelvis cleanly!)
            ( 2.15, -16.15),  # 1: L-foot bottom-outer chamfer start
            ( 3.15, -14.90),  # 2: L-foot bottom-outer chamfer end
            ( 3.15,  -0.95),  # 3: elongated lower vertical rail outer top (`world Z=62.00`)
            ( 4.00,   1.75),  # 4: 46° flare elbow
            ( 4.00,   6.65),  # 5: mid-belly outer corner
            ( 2.55,  16.15),  # 6: outer-top peak (`world X=11.20, Z=79.10` — proud above torso deck!)
            ( 1.85,  16.15),  # 7: outer-top crown
            (-2.15,  15.50),  # 8: inner-top shoulder (`world X=6.50, Z=78.45`, cleanly below white ear 79.77!)
            (-2.55,  14.75),  # 9: inner-top corner chamfer
            (-2.55,   9.75),  # 10: inner rail above wing-ear transition
            (-2.55,   6.70),  # 11: inner rail below wing-ear transition (ZERO V-bite!)
            (-2.55,   0.25),  # 12: lower-inner upper bay wall
            (-0.20,   0.25),  # 13: U-bay inner corner
            (-0.20, -12.30),  # 14: elongated lower rail inner wall (`world Z=50.65`)
            (-4.45, -12.30),  # 15: L-foot top-inner corner
        ]
        inner_pts_L = [
            (-3.95, -15.60),  # 0
            ( 1.92, -15.60),  # 1
            ( 2.65, -14.68),  # 2
            ( 2.65,  -1.08),  # 3
            ( 3.50,   1.62),  # 4
            ( 3.50,   6.48),  # 5
            ( 2.10,  14.85),  # 6: crisp 1.30m upper black border for TopDimple
            ( 1.55,  14.85),  # 7
            (-1.55,  14.60),  # 8
            (-1.62,  14.10),  # 9
            (-1.62,   9.60),  # 10
            (-1.95,   6.70),  # 11
            (-1.95,   0.78),  # 12
            ( 0.30,   0.78),  # 13
            ( 0.30, -12.82),  # 14
            (-3.95, -12.82),  # 15
        ]
        assert len(outer_pts_L) == len(inner_pts_L) == 16
        for k in range(16):
            kn = (k + 1) % 16
            ax, az = outer_pts_L[k]; bx, bz = outer_pts_L[kn]
            cx, cz = inner_pts_L[kn]; dx, dz = inner_pts_L[k]
            area2 = (ax*bz - bx*az) + (bx*cz - cx*bz) + (cx*dz - dx*cz) + (dx*az - ax*dz)
            assert area2 > 0.05, f"BezelLip quad {k} degenerate/inverted (area2={area2:.4f})!"

        outer_pts = outer_pts_L if sx > 0 else [(-x, z) for (x, z) in reversed(outer_pts_L)]
        inner_pts = inner_pts_L if sx > 0 else [(-x, z) for (x, z) in reversed(inner_pts_L)]

        PW(lib.add_extruded_poly(f"Chest_Wing_WhiteBacking_{tag}", outer_pts, 1.40, (sx * 8.65, -12.35 + DY, wing_cz), mats["white"], col_torso, plane="XZ", bevel_w=0.14))
        PW(lib.add_extruded_poly(f"Chest_Wing_BlackFrame_{tag}",   outer_pts, 2.00, (sx * 8.65, -13.20 + DY, wing_cz), mats["piano_black"], col_torso, plane="XZ", bevel_w=0.15))

        bm_rim = bmesh.new()
        n_v = len(outer_pts)
        o_bk = [bm_rim.verts.new((px,  0.22, pz)) for (px, pz) in outer_pts]
        o_fr = [bm_rim.verts.new((px, -0.24, pz)) for (px, pz) in outer_pts]
        i_bk = [bm_rim.verts.new((px,  0.22, pz)) for (px, pz) in inner_pts]
        i_fr = [bm_rim.verts.new((px, -0.24, pz)) for (px, pz) in inner_pts]
        for k in range(n_v):
            kn = (k + 1) % n_v
            bm_rim.faces.new((o_fr[k], o_fr[kn], i_fr[kn], i_fr[k]))
            bm_rim.faces.new((o_bk[k], o_fr[k],  o_fr[kn], o_bk[kn]))
            bm_rim.faces.new((i_fr[k], i_fr[kn], i_bk[kn], i_bk[k]))
            bm_rim.faces.new((i_bk[k], i_bk[kn], o_bk[kn], o_bk[k]))
        bmesh.ops.recalc_face_normals(bm_rim, faces=bm_rim.faces)
        me_rim = bpy.data.meshes.new(f"Chest_Wing_BezelLip_{tag}")
        bm_rim.to_mesh(me_rim)
        bm_rim.free()
        ob_rim = bpy.data.objects.new(f"Chest_Wing_BezelLip_{tag}", me_rim)
        ob_rim.location = (sx * 8.65, -14.38 + DY, wing_cz)
        col_torso.objects.link(ob_rim)
        ob_rim.data.materials.append(mats["piano_black"])
        lib.apply_hard_surface_modifiers(ob_rim, bevel_w=0.05, bevel_seg=2, smooth=True)
        PW(ob_rim)

        PW(make_planar_uv_poly(
            f"Chest_Wing_GoldFoil_{tag}", inner_pts, 0.22, (sx * 8.65, -14.29 + DY, wing_cz),
            mat_gold_foil, col_torso, plane="XZ", bevel_w=0.02,
            uv_scale_x=7.05, uv_scale_z=6.75, u_anchor=0.30, v_anchor=-15.60, sx=sx,
        ))

        # Unified Y-joint molded lower-outer black rib
        PW(lib.add_box(f"Chest_Wing_MidCrossbar_{tag}", (3.55, 0.44, 0.50), (sx * 8.20, -14.40 + DY, 63.10), mats["piano_black"], col_torso, bevel_w=0.04))
        diag_rm = Euler((0.0, math.radians(sx * -33.5), 0.0), "XYZ").to_matrix()
        PW(lib.add_box(f"Chest_Wing_DiagRib_{tag}", (3.30, 0.44, 0.50), (sx * 11.15, -14.40 + DY, 64.05), mats["piano_black"], col_torso, rot_deg=rot_deg_from_mat(diag_rm), bevel_w=0.04))

        # Slim co-planar wing-ear bracket w/ upright horn tab & open white V-pocket (aligned to elevated pillar & wing!)
        ear_pts_L = [
            (-1.22, -2.25),
            ( 0.55, -2.25),
            ( 1.04, -1.55),
            ( 1.04,  0.50),
            ( 0.85,  0.50),
            (-0.42,  1.62),
            (-0.68,  1.78),
            (-0.68,  2.60),
            (-1.22,  2.60),
        ]
        ear_pts = ear_pts_L if sx > 0 else [(-x, z) for (x, z) in reversed(ear_pts_L)]
        PW(lib.add_extruded_poly(
            f"Chest_Wing_UpperEarHook_{tag}", ear_pts, 1.86,
            (sx * 5.10, -13.68 + DY, 71.85), mats["piano_black"], col_torso, plane="XZ", bevel_w=0.08,
        ))
        add_recessed_screw_bore(
            f"Chest_Wing_EarScrew_{tag}",
            cx=sx * 5.00, cy_front=-14.60 + DY, cz=71.50, r_outer=0.36,
            mat_black=mats["vent_jet_black"], mat_screw=mats["screw_gunmetal"],
            col=col_torso, parent_fn=PW,
        )
        add_recessed_screw_bore(
            f"Chest_Wing_TopDimple_{tag}",
            cx=sx * 9.85, cy_front=-14.60 + DY, cz=78.42, r_outer=0.27,
            mat_black=mats["vent_jet_black"], mat_screw=mats["screw_gunmetal"],
            col=col_torso, parent_fn=PW,
        )

        PW(lib.add_box(f"Chest_Wing_BottomTab_{tag}",      (2.20, 1.48, 0.58), (sx * 7.80, -13.85 + DY, 46.56), mats["piano_black"], col_torso, bevel_w=0.06))
        PW(lib.add_box(f"Chest_Wing_LowerClawArm_{tag}",   (5.15, 1.94, 1.48), (sx * 6.225, -13.65 + DY, 63.15), mats["piano_black"], col_torso, bevel_w=0.10))
        PW(lib.add_box(f"Chest_Wing_LowerClawElbow_{tag}", (1.15, 1.94, 1.32), (sx * 4.22, -13.65 + DY, 61.95), mats["piano_black"], col_torso, bevel_w=0.08))
        # Outer Door Hinges + Flush Mechanical Inner Hinge Rib Plate (MED-1: deleted buried 2.2m grey brick!)
        PW(lib.add_box(f"Chest_Wing_OuterHingeArm_{tag}",  (0.95, 2.5,  5.60), (sx * 12.50, -11.55 + DY, 67.20), mats["white"], col_torso, bevel_w=0.12))
        PW(lib.add_cyl(f"Chest_Wing_OuterHingePin_{tag}",  0.74,  6.00,        (sx * 12.72, -11.75 + DY, 67.20), mats["white"], col_torso, verts=20, bevel_w=0.06))
        PW(lib.add_box(f"Chest_Wing_LowerHingeArm_{tag}",  (1.05, 2.5,  2.40), (sx * 11.45, -11.45 + DY, 50.80), mats["white"], col_torso, bevel_w=0.10))
        PW(lib.add_box(f"Chest_Wing_BackRibPlate_{tag}",   (4.40, 0.22, 9.80), (sx * 8.95,  -14.22,      69.20), mats["satin_prow_black"], col_torso, bevel_w=0.04))
        for ri, rz in enumerate((65.6, 67.9, 70.2, 72.5)):
            PW(lib.add_box(f"Chest_Wing_BackRibBar_{tag}_{ri}", (3.80, 0.14, 0.34), (sx * 8.95, -14.12, rz), mats["silver"], col_torso, bevel_w=0.02, bevel_seg=1))

    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)

    objs = [o for o in col_torso.objects if o.type == "MESH"]
    tris = sum(sum(max(0, len(p.vertices) - 2) for p in o.data.polygons) for o in objs)
    xs, ys, zs = [], [], []
    for o in objs:
        for b in o.bound_box:
            w = o.matrix_world @ Vector(b)
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
    w_objs = [o for o in objs if o.name.startswith("Chest_Wing_BlackFrame_")]
    wxs, wys, wzs = [], [], []
    for o in w_objs:
        for b in o.bound_box:
            w = o.matrix_world @ Vector(b)
            wxs.append(w.x); wys.append(w.y); wzs.append(w.z)
    print(f"BUILT Torso_Chest v4: objs={len(objs)} tris={tris} X=[{min(xs):.2f},{max(xs):.2f}] Y=[{min(ys):.2f},{max(ys):.2f}] Z=[{min(zs):.2f},{max(zs):.2f}]")
    print(f"WINGS v4: W={max(wxs)-min(wxs):.2f}m H={max(wzs)-min(wzs):.2f}m H/W={(max(wzs)-min(wzs))/max(max(wxs)-min(wxs),1e-6):.3f} Z=[{min(wzs):.2f},{max(wzs):.2f}] Y_front={min(wys):.2f}")
    print("OVERHAUL_CHEST_V4_OK")


if __name__ == "__main__":
    run_blender()
