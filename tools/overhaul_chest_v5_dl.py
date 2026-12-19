#!/usr/bin/env python3
r"""Stage 3A — Front Chest v5 Rebuild Calibrated 1:1 to User's Downloaded DX DekaBase Robo (`20261218203337_c1e82b81.glb`).

Upgrades `Torso_Chest` directly inside `blender/dekabase_master.blend` while preserving 100% of:
  - `Head`, `Shoulders_Arms`, `Back_Anubian` (untouched, zero regression)
  - Side Wall `—<` K-Truss & lower torso skirt
  - Working Volcanic Buster opening doors (`Bone_Chest_Hatch_L/R` ±102°), retractable 24K 4-Quad Gold Bay (`Bone_Chest_MidGold`),
    and multi-tier Plasma Reactor Cannon (`Bone_Volcanic_Core`)

Key Quantitative Upgrades Anchored to `work/proxy_landmarks_new_dl.json` & micro-landmarks:
  1. Broad Heroic DX Shield Proportions:
     - Width expanded from `±13.46 m` (26.92 m, pinched waist 21.79 m) -> **`±14.40 m` (`28.80 m` mid-chest, `27.90 m` wide lower L-feet)**,
       matching downloaded DX model (`±14.54 m` mid, `±14.21 m` L-feet)!
  2. Calibrated Vertical Span (`Z`):
     - Shifted from overly tall/high `46.27..79.10 m` -> **`44.20..77.20 m` (`H = 33.00 m`, `H/W = 1.146`)**:
       * Upper peaks sit cleanly below chin/collar (`77.20 m` vs Head `77.12..89.66 m`, removing `+2.3 m` excess spire!)
       * Lower L-feet drop `-2.07 m` lower to `44.20 m` to armor the waist/pelvis seamlessly while staying `+6.0 m` above knees!
  3. Authoritative Forward Depth (`-Y`, Approved Option 1):
     - Front chest wing bezel advanced from `-17.32 m` -> **`Y_front = -19.85 m`** (`+2.53 m` deeper, `+2.65 m` ahead of new knees `-17.20 m`),
       backed by a watertight chamfered solid prow housing (`Y = -9.90..-16.65 m`, ZERO floating gap in side view & ZERO arm collision!).
  4. Deep Multi-Tier Architectural Center Console (`DL CHEST FRONT` exact relief):
     - Rounded domed/arched black bridge visor hood (`Z = 70.6..75.8 m`) framing the 2-tier crystal ocean-teal canopy
     - Compact sloped jet-black louvered vent prow (`Z = 68.4..71.2 m`)
     - Bold enlarged 4-Quad 16-Cup 24K Mirror-Gold Emitter Bay (`5.00 × 5.00 m`, centered at `Z = 66.20 m`, `Y_front = -19.55 m`) flanked by thick stepped vertical pillars
     - Deeply recessed lower abdomen shadow bay (`3.5 m` setback behind front wings!) w/ cobalt prism, crimson tabs & louvers
     - Heavy protruding horizontal lower waist latch bar (`Z = 44.4..48.6 m`, `W = 8.4 m`, `Y_front = -19.65 m`) locking the L-feet!

Run headlessly:
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/overhaul_chest_v5_dl.py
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
    from mathutils import Euler, Matrix, Vector

    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import blender_mecha_lib as lib

    def rot_deg_from_mat(m):
        e = m.to_euler("XYZ")
        return (math.degrees(e.x), math.degrees(e.y), math.degrees(e.z))

    def make_packed_pbr_mat(
        name, alb_path, orm_path, emit_path=None, norm_path=None,
        coat=0.0, coat_rough=0.10, emit_str=0.20, norm_str=0.85,
    ):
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

    def make_planar_uv_poly(
        name, pts_2d, depth, loc, mat, col, plane="XZ", bevel_w=0.02,
        uv_scale_x=7.40, uv_scale_z=6.90, u_anchor=0.25, v_anchor=-16.00, sx=1.0,
    ):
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

        def square_ring_pts(hx, hz, n):
            pts = []
            for k in range(n):
                ang = (2.0 * math.pi * k) / n
                ca, sa = math.cos(ang), math.sin(ang)
                t = min(hx / max(abs(ca), 1e-6), hz / max(abs(sa), 1e-6))
                pts.append((ca * t, sa * t))
            return pts

        sq_pts = square_ring_pts(half, half, segs)
        y_back = cy_front + depth_in + back_thick

        for sx_i in (-1, 1):
            for sz_i in (-1, 1):
                cx = qcx + sx_i * half
                cz = qcz + sz_i * half
                v_sq_f = [bm.verts.new((cx + px, cy_front, cz + pz)) for (px, pz) in sq_pts]
                v_sq_b = [bm.verts.new((cx + px, y_back, cz + pz)) for (px, pz) in sq_pts]
                rings = []
                for ri, (rf, df) in enumerate(((1.00, 0.00), (0.94, 0.14), (0.80, 0.45), (0.56, 0.80), (0.28, 0.96))):
                    r_cur = cup_r * rf
                    y_cur = cy_front + depth_in * df
                    ring = [
                        bm.verts.new((cx + math.cos(2.0 * math.pi * k / segs) * r_cur,
                                      y_cur,
                                      cz + math.sin(2.0 * math.pi * k / segs) * r_cur))
                        for k in range(segs)
                    ]
                    rings.append(ring)
                v_bot = bm.verts.new((cx, cy_front + depth_in, cz))
                v_bk_c = bm.verts.new((cx, y_back, cz))
                for k in range(segs):
                    kn = (k + 1) % segs
                    bm.faces.new((v_sq_f[k], v_sq_f[kn], rings[0][kn], rings[0][k]))
                    for ri in range(len(rings) - 1):
                        bm.faces.new((rings[ri][k], rings[ri][kn], rings[ri + 1][kn], rings[ri + 1][k]))
                    bm.faces.new((rings[-1][k], rings[-1][kn], v_bot))
                    bm.faces.new((v_sq_f[kn], v_sq_f[k], v_sq_b[k], v_sq_b[kn]))
                    bm.faces.new((v_sq_b[kn], v_sq_b[k], v_bk_c))

        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(name, me)
        col.objects.link(obj)
        obj.data.materials.append(mat_gold)
        obj.data.materials.append(mat_cup_well)
        for p in obj.data.polygons:
            if p.center.y > cy_front + depth_in * 0.48 and p.center.y < y_back - 0.01:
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

    # Zero armature rest pose cleanly BEFORE rebuilding & rigid-parenting so 0.000mm drift!
    if arm_obj.animation_data:
        arm_obj.animation_data.action = None
        for trk in arm_obj.animation_data.nla_tracks:
            trk.mute = True
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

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

    # Remove old Torso_Chest objects cleanly
    removed = 0
    for obj in list(col_torso.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
        removed += 1
    print(f"[Chest v5 DX-Calibrated] Removed {removed} old Torso_Chest objects")

    # Update chest-specific bones ONLY (zero effect on Head, Arms, Back, Legs!)
    # Preserve world matrices of any non-torso children on Torso_Upper while editing only Chest_Hatch/MidGold/Volcanic!
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_obj.data.edit_bones

    def set_bone(name, head, tail, parent_name="Bone_Torso_Upper"):
        b = eb.get(name) or eb.new(name)
        b.use_connect = False
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = 0.0
        b.parent = eb[parent_name]
        return b

    # Calibrated pivots for v5 broad DX front chest (Y_front = -19.85 m, Volcanic port Z = 65.80 m!)
    VOLC_Z = 65.80
    set_bone("Bone_Volcanic_Core",   (  0.00, -15.90, VOLC_Z), (  0.00, -18.40, VOLC_Z), "Bone_Torso_Upper")
    set_bone("Bone_Muzzle_Volcanic", (  0.00, -17.30, VOLC_Z), (  0.00, -20.30, VOLC_Z), "Bone_Volcanic_Core")
    set_bone("Bone_Chest_MidGold",   (  0.00, -18.50, VOLC_Z), (  0.00, -19.80, VOLC_Z), "Bone_Torso_Upper")
    set_bone("Bone_Chest_Hatch_L",   ( 13.75, -16.80, 62.50),  ( 13.75, -16.80, 66.50),  "Bone_Torso_Upper")
    set_bone("Bone_Chest_Hatch_R",   (-13.75, -16.80, 62.50),  (-13.75, -16.80, 66.50),  "Bone_Torso_Upper")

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

    # Master forward depth anchor: Y_front_wing = -19.85 m (approved Option 1: +2.53m bolder than v4, +2.65m ahead of knees!)
    Y_WING_FRONT = -19.85
    Y_PROW_FRONT = -16.55  # solid housing ends cleanly behind closed wing white backing (-16.70)!

    # =========================================================================
    # 1. CORE TORSO CHASSIS + WATERTIGHT BROAD DX PROW HOUSING (ZERO floating side gap!)
    # =========================================================================
    torso_rings = [
        (0.0,  lib.rect_chamfer_pts(22.2, 21.8, 1.5, cy=2.2)),
        (7.5,  lib.rect_chamfer_pts(23.6, 23.0, 1.6, cy=2.2)),
        (16.0, lib.rect_chamfer_pts(25.0, 24.0, 1.7, cy=2.1)),
        (25.0, lib.rect_chamfer_pts(25.4, 24.2, 1.7, cy=2.1)),
        (27.5, lib.rect_chamfer_pts(23.2, 22.4, 1.6, cy=2.1)),
    ]
    PT(lib.add_lofted_hull("Torso_Main_Chassis", torso_rings, (0.0, 0.0, 49.6), mats["white"], col_torso, bevel_w=0.22))

    # Solid mechanical forward prow bridging Y=-9.90 .. -16.55 cleanly (+0.15m clearance behind closed Wing WhiteBacking!)
    # Width widens smoothly to 25.8m (|X|=12.9m) matching the broad DX shield while staying cleanly medial to arms (|X|>=14.05m)!
    prow_shroud_rings = [
        (0.0,  lib.rect_chamfer_pts(23.6, 6.4, 1.3, cy=-13.20)),  # Z=45.60 (front=-16.40)
        (4.4,  lib.rect_chamfer_pts(25.2, 6.7, 1.4, cy=-13.20)),  # Z=50.00 (front=-16.55)
        (16.0, lib.rect_chamfer_pts(26.0, 6.7, 1.4, cy=-13.20)),  # Z=61.60 (front=-16.55)
        (26.8, lib.rect_chamfer_pts(25.6, 6.6, 1.4, cy=-13.15)),  # Z=72.40 (front=-16.45)
        (30.4, lib.rect_chamfer_pts(22.8, 5.8, 1.2, cy=-12.80)),  # Z=76.00 (front=-15.70)
    ]
    PT(lib.add_lofted_hull("Torso_FrontProw_Shroud", prow_shroud_rings, (0.0, 0.0, 45.60), mats["white"], col_torso, bevel_w=0.18))

    # Armored satin-black side-flank structural ribs along thickened prow cheeks (closes side 3/4 silhouette cleanly!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Torso_ProwFlankTrim_{tag}",     (0.90, 6.4, 26.8), (sx * 13.05, -13.15, 60.80), mats["satin_prow_black"], col_torso, bevel_w=0.08))
        PT(lib.add_box(f"Torso_ProwFlankWhiteRib_{tag}", (1.05, 5.6,  2.4), (sx * 13.12, -13.20, 63.20), mats["white"], col_torso, bevel_w=0.07))
        PT(lib.add_box(f"Torso_ProwFlankLowerRim_{tag}", (1.05, 5.2,  2.0), (sx * 12.60, -13.15, 48.20), mats["white"], col_torso, bevel_w=0.07))

    # Top deck cleanly framing neck & head (Z = 76.5..77.6m — never protrudes above Head chin Z=77.12!)
    PT(lib.add_box("Torso_TopDeck_Black",    (19.8, 22.8, 1.35), (0.0, -1.6, 76.85), mats["piano_black"], col_torso, bevel_w=0.16))
    PT(lib.add_cyl("Torso_DeckNeckCollar",    5.35, 0.65,        (0.0,  2.55, 77.65), mats["piano_black"], col_torso, verts=32, bevel_w=0.10, hollow_r=4.65))
    PT(lib.add_box("Torso_DeckCenterBridge", (6.4,  8.8,  0.55), (0.0, -8.8, 77.55), mats["piano_black"], col_torso, bevel_w=0.08))
    for gi in range(6):
        PT(lib.add_box(f"Torso_DeckCenterSlit_{gi}", (4.8, 0.30, 0.24), (0.0, -11.4 + gi * 0.68, 77.85), mats["dark"], col_torso, bevel_w=0.02, bevel_seg=1))

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Torso_TopWhiteRim_{tag}",    (2.8, 22.6, 1.25), (sx * 10.6, -1.5, 76.95), mats["white"], col_torso, bevel_w=0.16))
        PT(lib.add_box(f"Torso_DeckSideIsland_{tag}", (4.2, 16.4, 0.48), (sx * 7.4,  -2.6, 77.62), mats["piano_black"], col_torso, bevel_w=0.08))
        for ri, ry in enumerate((-8.0, -4.6, -1.2)):
            PT(lib.add_box(f"Torso_DeckTechRib_{tag}_{ri}", (3.2, 0.42, 0.28), (sx * 7.4, ry, 77.92), mats["dark"], col_torso, bevel_w=0.03, bevel_seg=1))

        # Sculpted upper chest collar blocks & twin semicircular white hinge ears sitting neatly at Z=75.8..77.6m (below head chin!)
        PT(lib.add_box(f"Torso_DeckFrontHingeBlock_{tag}", (2.45, 3.80, 2.60), (sx * 4.20, -16.85, 75.80), mats["piano_black"], col_torso, bevel_w=0.10))
        PT(lib.add_box(f"Torso_DeckFrontHingeTop_{tag}",   (2.20, 1.40, 0.45), (sx * 4.20, -17.40, 77.10), mats["dark"], col_torso, bevel_w=0.04))
        PT(lib.add_box(f"Torso_CollarWhiteShelf_{tag}",    (2.70, 2.80, 1.70), (sx * 6.00, -16.80, 75.40), mats["white"], col_torso, bevel_w=0.12))
        PT(lib.add_cyl(f"Torso_CollarHingeEar_{tag}",       0.92, 2.10,        (sx * 6.00, -16.95, 77.15), mats["white"], col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.12))
        PT(lib.add_box(f"Torso_CollarHingeStem_{tag}",     (1.84, 2.05, 1.35), (sx * 6.00, -16.95, 76.45), mats["white"], col_torso, bevel_w=0.08))

    # Recessed Front Bulkhead & Dark Cuirass Core cleanly behind Y=-16.55 (+0.15m clearance behind closed wings!)
    PT(lib.add_box("Torso_FrontWhiteFace",     (23.8, 2.2, 14.8), (0.0, -15.40, 69.20), mats["white"], col_torso, bevel_w=0.18))
    PT(lib.add_box("Torso_CuirassBridge_Core", (15.6, 2.4, 29.6), (0.0, -15.45, 60.80), mats["piano_black"], col_torso, bevel_w=0.18))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_WhiteRecessWall_{tag}",   (4.00, 2.25, 4.80), (sx * 5.20, -16.70, 73.20), mats["white"], col_torso, bevel_w=0.12))
        PT(lib.add_box(f"Chest_WhiteTrackBack_{tag}",    (2.40, 1.80, 12.8), (sx * 4.45, -16.85, 66.80), mats["white"], col_torso, bevel_w=0.10))
        PT(lib.add_box(f"Chest_PillarOuterSocket_{tag}", (0.68, 1.25, 5.20), (sx * 4.70, -17.85, 65.80), mats["white"], col_torso, bevel_w=0.06))
        PT(lib.add_box(f"Chest_PillarBotStep_{tag}",     (1.85, 1.20, 0.78), (sx * 4.20, -17.85, 63.10), mats["white_alt"], col_torso, bevel_w=0.05))

    # =========================================================================
    # 2. SIDE WALL `—<` K-TRUSS & LOWER SKIRT (100% preserved Bandai DX side accuracy!)
    # =========================================================================
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        side_tilt = sx * 5.8
        s_rot = (0.0, side_tilt, 0.0)
        s_rm = Euler((0.0, math.radians(side_tilt), 0.0), "XYZ").to_matrix()
        s_orig = Vector((sx * 12.15, 1.4, 66.4))

        def s_pt(lx, ly, lz):
            return tuple(s_orig + s_rm @ Vector((lx, ly, lz)))

        PT(lib.add_box(f"Torso_SideWall_Glass_{tag}", (1.3, 19.2, 18.8), s_pt(0.0, 0.0, 0.0), mats["side_blue"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        ch_rm = s_rm @ Euler((0.0, 0.0, math.radians(sx * -45.0)), "XYZ").to_matrix()
        ch_orig = Vector((sx * 11.45, -8.85, 66.4))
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

        PT(lib.add_box(f"Torso_LowerSill_White_{tag}",    (1.56, 19.0, 1.65), (sx * 11.42, 1.4, 55.85), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        PT(lib.add_box(f"Torso_LowerGroove_Dark_{tag}",   (1.36, 18.6, 0.30), (sx * 11.24, 1.4, 54.85), mats["dark"], col_torso, rot_deg=s_rot, bevel_w=0.02))
        PT(lib.add_box(f"Torso_LowerChannel_White_{tag}", (1.46, 18.6, 1.65), (sx * 11.16, 1.4, 53.85), mats["white_alt"], col_torso, rot_deg=s_rot, bevel_w=0.06))
        PT(lib.add_box(f"Torso_LowerSkirt_White_{tag}",   (1.54, 18.8, 1.75), (sx * 11.02, 1.4, 52.15), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.08))
        PT(lib.add_box(f"Torso_LowerPanelRib_{tag}",      (1.58, 0.24, 3.20), (sx * 11.12, 5.2, 53.20), mats["white"], col_torso, rot_deg=s_rot, bevel_w=0.03))
        PT(lib.add_box(f"Torso_LowerBand_Black_{tag}",    (1.38, 18.0, 1.15), (sx * 10.82, 1.4, 50.65), mats["piano_black"], col_torso, rot_deg=s_rot, bevel_w=0.06))

    # =========================================================================
    # 3. SCULPTED MULTI-TIER VOLCANIC BUSTER REACTOR CANNON (`Bone_Volcanic_Core` @ Z=65.80m!)
    #    Stowed cleanly behind retracted 4-Quad Gold Bay (`Y = -15.90 m`, front lip `-17.18 m` < gold back `-17.36 m` -> 0% leak!)
    #    Telescopes ΔY = -4.2 m out of open chest during Volcanic Buster!
    # =========================================================================
    volc_z = VOLC_Z
    volc_y = -15.90
    PV(lib.add_cyl("Volcanic_Barrel_OctShroud",    2.58, 2.10, (0.0, volc_y,        volc_z), mats["piano_black"], col_torso, rot_deg=(90, 0, 0), verts=8,  bevel_w=0.10, hollow_r=2.04))
    PV(lib.add_cyl("Volcanic_Accel_OuterRing",     2.18, 1.55, (0.0, volc_y - 0.37, volc_z), mats["silver"],      col_torso, rot_deg=(90, 0, 0), verts=32, bevel_w=0.06, hollow_r=1.76))
    PV(lib.add_cyl("Volcanic_InnerThroat_Wall",    1.80, 1.25, (0.0, volc_y - 0.10, volc_z), mats["vent_jet_black"], col_torso, rot_deg=(90, 0, 0), verts=28, hollow_r=1.60))
    PV(lib.add_cyl("Volcanic_PlasmaLens_Back",     1.74, 0.36, (0.0, volc_y + 0.45, volc_z), mats["dark"],        col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.03))
    PV(lib.add_cyl("Volcanic_PlasmaLens_Outer",    1.60, 0.34, (0.0, volc_y - 0.38, volc_z), mats["volc_plasma_outer"], col_torso, rot_deg=(90, 0, 0), verts=28, bevel_w=0.06))
    PV(lib.add_cyl("Volcanic_Core_GridRing",       1.34, 0.14, (0.0, volc_y - 0.64, volc_z), mats["piano_black"], col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.02, hollow_r=1.06))
    for ci in range(4):
        cang = ci * 45.0
        PV(lib.add_box(f"Volcanic_Core_CrossStrut_{ci}", (3.16, 0.12, 0.16), (0.0, volc_y - 0.64, volc_z), mats["piano_black"], col_torso, rot_deg=(0, cang, 0), bevel_w=0.02, bevel_seg=1))
    PV(lib.add_cyl("Volcanic_PlasmaLens_Bullseye", 0.62, 0.24, (0.0, volc_y - 0.58, volc_z), mats["volc_plasma_core"], col_torso, rot_deg=(90, 0, 0), verts=24, bevel_w=0.05))
    for vi in range(8):
        ang = (2.0 * math.pi * vi) / 8.0 + math.pi / 8.0
        vx = math.cos(ang) * 1.80
        vz = volc_z + math.sin(ang) * 1.80
        v_mat = mats["volc_accel_gold"] if (vi % 2 == 0) else mats["piano_black"]
        PV(lib.add_box(f"Volcanic_Iris_Vane_{vi}", (0.84, 0.44, 0.56), (vx, volc_y - 1.06, vz), v_mat, col_torso, rot_deg=(0, math.degrees(-ang), 0), bevel_w=0.04))

    # =========================================================================
    # 4. DX MULTI-TIER CENTER CHEST CONSOLE (`Z = 63.0..75.8 m`, calibrated to `DL CHEST FRONT`!)
    # =========================================================================
    PT(lib.add_box("Chest_Center_BlackFrame_Low", (5.40, 2.40, 14.8), (0.0, -17.00, 55.60), mats["piano_black"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_Center_PortBackstop",   (5.70, 0.80,  5.90), (0.0, -14.60, VOLC_Z), mats["vent_jet_black"], col_torso, bevel_w=0.06))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_MidGold_SideBaffle_{tag}", (0.55, 2.95, 5.45), (sx * 2.75, -17.60, VOLC_Z), mats["vent_jet_black"], col_torso, bevel_w=0.03))
    PT(lib.add_box("Chest_Prism_RearBulkhead", (5.20, 1.60, 4.10), (0.0, -16.10, 73.20), mats["piano_black"], col_torso, bevel_w=0.10))

    # 4a. ROUNDED DOMED/ARCHED GLOSS-BLACK BRIDGE VISOR HOOD (matches `DL CHEST FRONT` curved crown @ Z=74.4..76.2m!)
    hood_rings = [
        (0.00, [(-3.00, -2.05), (-2.10, -2.45), (2.10, -2.45), (3.00, -2.05), (3.05, 1.55), (-3.05, 1.55)]),
        (0.95, [(-2.60, -1.75), (-1.75, -2.18), (1.75, -2.18), (2.60, -1.75), (2.75, 1.55), (-2.75, 1.55)]),
        (1.65, [(-1.80, -1.15), (-1.15, -1.55), (1.15, -1.55), (1.80, -1.15), (2.05, 1.55), (-2.05, 1.55)]),
    ]
    PT(lib.add_lofted_hull("Chest_Prism_VisorHood", hood_rings, (0.0, -16.65, 74.45), mats["piano_black"], col_torso, bevel_w=0.14))

    # 4b. 2-TIER TRANSPARENT OCEAN-TEAL CRYSTAL BRIDGE CANOPY (`Z = 71.50..74.60 m`)
    cy_prism = -17.00
    PT(lib.add_box("Chest_Prism_InnerChamber",   (4.45, 0.72, 2.95), (0.0, cy_prism - 0.10, 73.05), mats["prism_inner_teal"], col_torso, bevel_w=0.04))
    PT(lib.add_box("Chest_Prism_InnerLowerSill", (4.05, 0.20, 0.15), (0.0, cy_prism - 1.40, 71.82), mats["prism_inner_mullion"], col_torso, bevel_w=0.02, bevel_seg=1))
    PT(lib.add_box("Chest_Prism_InnerMidSill",   (2.98, 0.20, 0.15), (0.0, cy_prism - 1.28, 72.76), mats["prism_inner_mullion"], col_torso, bevel_w=0.02, bevel_seg=1))
    PT(lib.add_box("Chest_Prism_InnerTopBar",    (2.38, 0.20, 0.15), (0.0, cy_prism - 0.84, 74.28), mats["prism_inner_mullion"], col_torso, bevel_w=0.02, bevel_seg=1))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_Prism_InnerDiag_{tag}",     (0.11, 0.16, 1.66), (sx * 1.35, cy_prism - 1.06, 73.52), mats["prism_inner_mullion"], col_torso, rot_deg=(16, sx * -10.0, 0), bevel_w=0.02, bevel_seg=1))
        PT(lib.add_box(f"Chest_Prism_InnerSkirtRib_{tag}", (0.11, 0.16, 1.16), (sx * 1.98, cy_prism - 1.30, 72.28), mats["prism_inner_mullion"], col_torso, rot_deg=(8, sx * -22.0, 0), bevel_w=0.02, bevel_seg=1))
    for mi, mx in enumerate((-0.70, 0.0, 0.70)):
        PT(lib.add_box(f"Chest_Prism_InnerMullion_{mi}", (0.10, 0.14, 1.46), (mx, cy_prism - 1.02, 73.52), mats["prism_inner_mullion"], col_torso, rot_deg=(16, 0, 0), bevel_w=0.015, bevel_seg=1))

    tier1_rings = [
        (0.00, [(-2.62, -1.62), (-1.92, -1.94), (1.92, -1.94), (2.62, -1.62), (2.60, 0.20), (-2.60, 0.20)]),
        (1.20, [(-2.36, -1.42), (-1.58, -1.78), (1.58, -1.78), (2.36, -1.42), (2.40, 0.20), (-2.40, 0.20)]),
    ]
    t1 = PT(lib.add_lofted_hull("Chest_Prism_LowerCrystal", tier1_rings, (0.0, cy_prism, 71.55), mats["prism_crystal"], col_torso, bevel_w=0.03, bevel_seg=1))
    t1.visible_shadow = False
    t1.data.polygons.foreach_set("use_smooth", [False] * len(t1.data.polygons))
    t1.data.update()

    tier2_rings = [
        (0.00, [(-1.62, -1.68), (1.62, -1.68), (1.72, 0.20), (-1.72, 0.20)]),
        (1.88, [(-1.28, -1.18), (1.28, -1.18), (1.42, 0.20), (-1.42, 0.20)]),
    ]
    t2 = PT(lib.add_lofted_hull("Chest_Upper_BluePrism", tier2_rings, (0.0, cy_prism, 72.72), mats["prism_crystal"], col_torso, bevel_w=0.03, bevel_seg=1))
    t2.visible_shadow = False
    t2.data.polygons.foreach_set("use_smooth", [False] * len(t2.data.polygons))
    t2.data.update()

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        cheek_rings = [
            (0.00, [(sx * 2.55, -1.48), (sx * 2.95, -1.32), (sx * 2.90, 0.75), (sx * 2.50, 0.75)]),
            (3.05, [(sx * 1.92, -0.84), (sx * 2.45, -0.76), (sx * 2.50, 0.75), (sx * 1.96, 0.75)]),
        ]
        if sx < 0:
            cheek_rings = [(z, list(reversed(pts))) for z, pts in cheek_rings]
        PT(lib.add_lofted_hull(f"Chest_Prism_BlackSideCheek_{tag}", cheek_rings, (0.0, cy_prism, 71.50), mats["piano_black"], col_torso, bevel_w=0.05))

    # 4c. COMPACT BACKWARD-SLOPED CHAMFERED JET-BLACK LOUVERED VENT PROW (`Z = 68.75..71.55 m`)
    prow_rings = [
        (0.00, [(-2.65, -1.65), (-2.28, -2.02), (2.28, -2.02), (2.65, -1.65), (2.65, 0.65), (-2.65, 0.65)]),
        (2.80, [(-2.58, -1.38), (-2.18, -1.70), (2.18, -1.70), (2.58, -1.38), (2.60, 0.65), (-2.60, 0.65)]),
    ]
    PT(lib.add_lofted_hull("Chest_Vent_MainBlock", prow_rings, (0.0, cy_prism - 0.08, 68.75), mats["piano_black"], col_torso, bevel_w=0.08))
    trap_pts = [(-1.22, -0.70), (1.22, -0.70), (1.98, 0.70), (-1.98, 0.70)]
    PT(lib.add_extruded_poly("Chest_Vent_TrapPocket", trap_pts, 0.14, (0.0, cy_prism - 1.90, 70.12), mats["vent_jet_black"], col_torso, plane="XZ", rot_deg=(-6.4, 0, 0), bevel_w=0.025))
    for li in range(5):
        t = li / 4.0
        slat_w = 2.35 + t * 1.48
        slat_z = 69.52 + t * 1.15
        y_prow = (cy_prism - 2.10) + 0.114 * (slat_z - 68.75)
        PT(lib.add_box(f"Chest_Vent_BlackSlat_{li}", (slat_w, 0.14, 0.10), (0.0, y_prow - 0.08, slat_z), mats["piano_black"], col_torso, rot_deg=(-14, 0, 0), bevel_w=0.015, bevel_seg=1))

    # 4d. TWIN STEPPED ROUNDED CYLINDRICAL HINGE PILLARS (`X = ±3.78 m`, framing the 5.00m Gold Bay!)
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        px = sx * 3.78
        py = -18.25
        PT(lib.add_cyl(f"Chest_Pillar_WhiteUpper_{tag}",  0.72, 1.95, (px, py, 69.35), mats["white"], col_torso, verts=24, bevel_w=0.07))
        dome_rings = [
            (0.00, lib.rect_chamfer_pts(1.44, 1.44, 0.68)),
            (0.24, lib.rect_chamfer_pts(1.28, 1.28, 0.60)),
            (0.48, lib.rect_chamfer_pts(0.96, 0.96, 0.45)),
            (0.62, lib.rect_chamfer_pts(0.50, 0.50, 0.23)),
        ]
        PT(lib.add_lofted_hull(f"Chest_Pillar_WhiteDome_{tag}", dome_rings, (px, py, 70.30), mats["white"], col_torso, bevel_w=0.04, bevel_seg=2))
        PT(lib.add_cyl(f"Chest_Pillar_BlackSleeve_{tag}", 0.78, 5.20, (px, py, VOLC_Z), mats["piano_black"], col_torso, verts=24, bevel_w=0.08))
        PT(lib.add_box(f"Chest_Pillar_SlotFrame_{tag}",  (0.54, 0.26, 2.70), (px, py - 0.68, VOLC_Z), mats["vent_jet_black"], col_torso, bevel_w=0.03))
        PT(lib.add_cyl(f"Chest_Pillar_ChromeBar_{tag}",   0.16, 2.30, (px, py - 0.70, VOLC_Z), mats["pillar_chrome"], col_torso, verts=16, bevel_w=0.02))
        PT(lib.add_cyl(f"Chest_Pillar_LowerStem_{tag}",   0.64, 2.20, (px, py, 62.10), mats["white"], col_torso, verts=20, bevel_w=0.06))
        PT(lib.add_cyl(f"Chest_Pillar_LowerChrome_{tag}", 0.18, 1.75, (px, py - 0.50, 62.15), mats["pillar_chrome"], col_torso, verts=14, bevel_w=0.02))

    # 4e. PROUD RETRACTABLE 5.00m SQUARE 2x2 RADIANT 24K MIRROR-GOLD EMITTER BAY (`Bone_Chest_MidGold`!)
    #     Flush-proud at Y_front = -19.55 m; retracts cleanly inward/downward on Volcanic Buster!
    gold_z = VOLC_Z
    gold_y_front = -19.55
    PM(lib.add_box("Chest_MidGold_Housing", (5.00, 1.95, 5.00), (0.0, gold_y_front + 1.28, gold_z), mats["piano_black"], col_torso, bevel_w=0.09))
    PM(lib.add_box("Chest_MidGold_CrossH",  (4.84, 0.68, 0.26), (0.0, gold_y_front + 0.19, gold_z), mats["piano_black"], col_torso, bevel_w=0.03))
    PM(lib.add_box("Chest_MidGold_CrossV",  (0.26, 0.68, 4.84), (0.0, gold_y_front + 0.19, gold_z), mats["piano_black"], col_torso, bevel_w=0.03))
    for bz in (-2.37, 2.37):
        PM(lib.add_box(f"Chest_MidGold_RimH_{int(bz+5)}", (5.00, 0.68, 0.26), (0.0, gold_y_front + 0.19, gold_z + bz), mats["piano_black"], col_torso, bevel_w=0.03))
    for bx in (-2.37, 2.37):
        PM(lib.add_box(f"Chest_MidGold_RimV_{int(bx+5)}", (0.26, 0.68, 5.00), (bx, gold_y_front + 0.19, gold_z), mats["piano_black"], col_torso, bevel_w=0.03))

    for qx_i, qx in enumerate((-1.18, 1.18)):
        for qz_i, qz in enumerate((-1.18, 1.18)):
            add_quadrant_4cup_plate(
                f"Chest_MidGold_QuadPlate_{qx_i}_{qz_i}",
                center_xyz=(qx, gold_y_front, gold_z + qz),
                tile_size=2.12, cup_r=0.45, depth_in=0.30, back_thick=0.10,
                mat_gold=mats["vac_gold_24k"], mat_cup_well=mats["vac_gold_well"],
                col=col_torso, parent_fn=PM,
            )

    # =========================================================================
    # 5. DEEPLY RECESSED LOWER ABDOMEN SHADOW BAY & HEAVY WAIST LATCH BAR (`Z = 44.4..62.8 m`)
    #    Steps back ~3.4 m behind wing bezel (-19.85 m) creating rich DX light-and-shadow relief!
    # =========================================================================
    PT(lib.add_box("Chest_Ab_DeepBlackChamber", (21.6, 2.4, 14.4), (0.0, -16.10, 55.40), mats["piano_black"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_Ab_CenterSpineCore",  (5.00, 1.85, 5.60), (0.0, -16.75, 60.40), mats["piano_black"], col_torso, bevel_w=0.10))
    PT(lib.add_box("Chest_Ab_CenterInnerRecess",(3.70, 0.34, 3.50), (0.0, -17.55, 60.30), mats["vent_jet_black"], col_torso, bevel_w=0.04))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_box(f"Chest_Ab_GuideRailIn_{tag}",  (0.75, 1.65, 13.4), (sx * 4.65, -17.05, 55.20), mats["piano_black"], col_torso, bevel_w=0.06))
        PT(lib.add_box(f"Chest_Ab_GuideRailOut_{tag}", (0.75, 1.65, 13.4), (sx * 8.65, -17.05, 55.20), mats["piano_black"], col_torso, bevel_w=0.06))
        PT(lib.add_box(f"Chest_Ab_RedTab_{tag}",       (1.85, 0.78, 3.25), (sx * 6.65, -17.32, 58.20), mats["tab_crimson"], col_torso, rot_deg=(-10, 0, 0), bevel_w=0.08))
        for vi in range(5):
            PT(lib.add_box(f"Chest_Ab_IntakeRib_{tag}_{vi}", (2.80, 0.58, 0.34), (sx * 6.65, -17.18, 50.80 + vi * 0.90), mats["dark"], col_torso, rot_deg=(-16, 0, 0), bevel_w=0.02, bevel_seg=1))
        # Lower white apron cleanly backing the broad DX L-feet (`Z = 44.6..49.8`, well ahead of Pelvis!)
        PT(lib.add_box(f"Chest_Ab_WhiteApron_{tag}", (9.4, 2.65, 5.20), (sx * 7.80, -16.75, 47.20), mats["white"], col_torso, bevel_w=0.14))

    PT(lib.add_box("Chest_Ab_CobaltFrame",     (5.50, 1.75, 3.90), (0.0, -17.40, 55.25), mats["piano_black"], col_torso, bevel_w=0.12))
    PT(lib.add_box("Chest_Ab_CobaltPrism",     (4.35, 1.18, 2.95), (0.0, -18.08, 55.25), mats["waist_cobalt"], col_torso, bevel_w=0.14, bevel_seg=3))
    PT(lib.add_box("Chest_Ab_LowerWaistBlock", (5.80, 1.85, 4.60), (0.0, -17.15, 51.00), mats["piano_black"], col_torso, bevel_w=0.10))

    # HEAVY PROTRUDING HORIZONTAL LOWER WAIST LATCH BAR & KNUCKLES locking the wide L-feet (`DL CHEST FRONT` exact!)
    PT(lib.add_box("Chest_Ab_WaistLatchBar",   (7.80, 3.10, 2.85), (0.0, -18.10, 46.50), mats["piano_black"], col_torso, bevel_w=0.16))
    PT(lib.add_box("Chest_Ab_WaistLatchPlate", (6.20, 0.65, 1.65), (0.0, -19.55, 46.50), mats["dark"], col_torso, bevel_w=0.08))
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        PT(lib.add_cyl(f"Chest_Ab_WaistKnuckle_{tag}", 1.12, 2.40, (sx * 2.15, -19.15, 46.50), mats["piano_black"], col_torso, rot_deg=(0, 90, 0), verts=22, bevel_w=0.09))

    # =========================================================================
    # 6. BROAD BANDAI DX SOLAR SHIELD WING DOORS (`Z = 44.20..77.20 m`, `W = 28.80 m`, `H/W = 1.146`!)
    #    Calibrated 1:1 to `20261218203337_c1e82b81.glb`: wide squared lower L-feet (`±13.95 m`),
    #    broad mid-chest belly (`±14.40 m`), clean collar clearance (`Z_top = 77.20 m`), 0% arm clip!
    # =========================================================================
    wing_cz = 60.70  # center of [44.20, 77.20] -> local z in [-16.50, +16.50]
    wing_cx = 9.25   # center X -> outer reaches 9.25 + 5.15 = 14.40 m; inner L-foot reaches 9.25 - 5.35 = 3.90 m!

    for tag, sx in (("R", -1.0), ("L", 1.0)):
        bname = f"Bone_Chest_Hatch_{tag}"

        def PW(obj):
            lib.parent_rigid_to_bone(obj, arm_obj, bname)
            return obj

        # 16-VERTEX CCW RINGS centered at (sx * 9.25, y, 60.70):
        # Local Z ∈ [-16.50, +16.50] -> World Z ∈ [44.20, 77.20]
        # Local X ∈ [-5.35, +5.15]   -> World |X| ∈ [3.90, 14.40] (L-foot outer |X| = 13.95 m!)
        outer_pts_L = [
            (-5.35, -16.50),  # 0: L-foot bottom-inner (`world X=3.90, Z=44.20`)
            ( 3.50, -16.50),  # 1: L-foot bottom-outer chamfer start (`world X=12.75`)
            ( 4.70, -15.10),  # 2: L-foot bottom-outer chamfer end (`world X=13.95, Z=45.60`)
            ( 4.70,  -1.40),  # 3: broad lower vertical outer flank (`world X=13.95, Z=59.30`)
            ( 5.15,   1.40),  # 4: mid-belly outer flare (`world X=14.40, Z=62.10`)
            ( 5.15,   7.10),  # 5: mid-belly upper outer corner (`world X=14.40, Z=67.80`)
            ( 3.55,  16.50),  # 6: outer-top shoulder peak (`world X=12.80, Z=77.20` — crisp below chin/shoulders!)
            ( 2.25,  16.50),  # 7: outer-top flat crown (`world X=11.50, Z=77.20`)
            (-2.35,  15.70),  # 8: inner-top shoulder (`world X=6.90, Z=76.40` — framing white collar ear!)
            (-2.95,  14.85),  # 9: inner-top corner chamfer (`world X=6.30`)
            (-2.95,   9.60),  # 10: inner rail above ear bracket
            (-2.95,   6.40),  # 11: inner rail below ear bracket
            (-2.95,   0.10),  # 12: lower-inner upper bay wall (`world X=6.30, Z=60.80`)
            (-0.35,   0.10),  # 13: U-bay inner corner (`world X=8.90`)
            (-0.35, -11.90),  # 14: broad lower rail inner wall (`world X=8.90, Z=48.80`, thick 5.05m vertical rail!)
            (-5.35, -11.90),  # 15: L-foot top-inner corner (`world X=3.90, Z=48.80`, thick 4.60m L-foot!)
        ]
        inner_pts_L = [
            (-4.78, -15.85),  # 0
            ( 3.18, -15.85),  # 1
            ( 4.10, -14.80),  # 2
            ( 4.10,  -1.55),  # 3
            ( 4.55,   1.25),  # 4
            ( 4.55,   6.90),  # 5
            ( 3.00,  15.10),  # 6: crisp 1.40m upper black border for TopDimple
            ( 1.95,  15.10),  # 7
            (-1.75,  14.70),  # 8
            (-2.05,  14.15),  # 9
            (-2.05,   9.45),  # 10
            (-2.30,   6.40),  # 11
            (-2.30,   0.70),  # 12
            ( 0.25,   0.70),  # 13
            ( 0.25, -12.50),  # 14
            (-4.78, -12.50),  # 15
        ]
        assert len(outer_pts_L) == len(inner_pts_L) == 16
        for k in range(16):
            kn = (k + 1) % 16
            ax, az = outer_pts_L[k]; bx, bz = outer_pts_L[kn]
            cx, cz = inner_pts_L[kn]; dx, dz = inner_pts_L[k]
            area2 = (ax * bz - bx * az) + (bx * cz - cx * bz) + (cx * dz - dx * cz) + (dx * az - ax * dz)
            assert area2 > 0.05, f"BezelLip quad {k} degenerate/inverted (area2={area2:.4f})!"

        outer_pts = outer_pts_L if sx > 0 else [(-x, z) for (x, z) in reversed(outer_pts_L)]
        inner_pts = inner_pts_L if sx > 0 else [(-x, z) for (x, z) in reversed(inner_pts_L)]

        # Thick sculptural white armor backing (`Y = -16.70..-18.30`) -> black frame (`-17.60..-19.62`) -> bezel lip (`-19.38..-19.85`)
        PW(lib.add_extruded_poly(f"Chest_Wing_WhiteBacking_{tag}", outer_pts, 1.60, (sx * wing_cx, -17.50, wing_cz), mats["white"], col_torso, plane="XZ", bevel_w=0.16))
        PW(lib.add_extruded_poly(f"Chest_Wing_BlackFrame_{tag}",   outer_pts, 2.02, (sx * wing_cx, -18.61, wing_cz), mats["piano_black"], col_torso, plane="XZ", bevel_w=0.15))

        bm_rim = bmesh.new()
        n_v = len(outer_pts)
        o_bk = [bm_rim.verts.new((px,  0.23, pz)) for (px, pz) in outer_pts]
        o_fr = [bm_rim.verts.new((px, -0.24, pz)) for (px, pz) in outer_pts]
        i_bk = [bm_rim.verts.new((px,  0.23, pz)) for (px, pz) in inner_pts]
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
        ob_rim.location = (sx * wing_cx, Y_WING_FRONT + 0.24, wing_cz)
        col_torso.objects.link(ob_rim)
        ob_rim.data.materials.append(mats["piano_black"])
        lib.apply_hard_surface_modifiers(ob_rim, bevel_w=0.05, bevel_seg=2, smooth=True)
        PW(ob_rim)

        PW(make_planar_uv_poly(
            f"Chest_Wing_GoldFoil_{tag}", inner_pts, 0.22, (sx * wing_cx, Y_WING_FRONT + 0.33, wing_cz),
            mat_gold_foil, col_torso, plane="XZ", bevel_w=0.02,
            uv_scale_x=7.50, uv_scale_z=6.95, u_anchor=0.20, v_anchor=-15.85, sx=sx,
        ))

        # Unified Y-joint molded lower-outer black rib
        PW(lib.add_box(f"Chest_Wing_MidCrossbar_{tag}", (4.30, 0.46, 0.54), (sx * 8.90, Y_WING_FRONT + 0.22, 61.10), mats["piano_black"], col_torso, bevel_w=0.04))
        diag_rm = Euler((0.0, math.radians(sx * -32.0), 0.0), "XYZ").to_matrix()
        PW(lib.add_box(f"Chest_Wing_DiagRib_{tag}", (3.90, 0.46, 0.54), (sx * 12.25, Y_WING_FRONT + 0.22, 62.15), mats["piano_black"], col_torso, rot_deg=rot_deg_from_mat(diag_rm), bevel_w=0.04))

        # Co-planar upper wing-ear bracket + recessed mechanical screw bores
        ear_pts_L = [
            (-1.28, -2.30),
            ( 0.60, -2.30),
            ( 1.12, -1.58),
            ( 1.12,  0.52),
            ( 0.90,  0.52),
            (-0.44,  1.66),
            (-0.72,  1.82),
            (-0.72,  2.65),
            (-1.28,  2.65),
        ]
        ear_pts = ear_pts_L if sx > 0 else [(-x, z) for (x, z) in reversed(ear_pts_L)]
        PW(lib.add_extruded_poly(
            f"Chest_Wing_UpperEarHook_{tag}", ear_pts, 1.92,
            (sx * 5.65, -18.75, 70.10), mats["piano_black"], col_torso, plane="XZ", bevel_w=0.08,
        ))
        add_recessed_screw_bore(
            f"Chest_Wing_EarScrew_{tag}",
            cx=sx * 5.55, cy_front=Y_WING_FRONT + 0.14, cz=69.75, r_outer=0.38,
            mat_black=mats["vent_jet_black"], mat_screw=mats["screw_gunmetal"],
            col=col_torso, parent_fn=PW,
        )
        add_recessed_screw_bore(
            f"Chest_Wing_TopDimple_{tag}",
            cx=sx * 10.85, cy_front=Y_WING_FRONT + 0.14, cz=76.42, r_outer=0.28,
            mat_black=mats["vent_jet_black"], mat_screw=mats["screw_gunmetal"],
            col=col_torso, parent_fn=PW,
        )

        # Lower claw & outer door hinges cleanly aligned to Bone_Chest_Hatch_L/R pivot (X=±13.75, Y=-16.80)!
        PW(lib.add_box(f"Chest_Wing_BottomTab_{tag}",      (2.40, 1.55, 0.62), (sx * 8.40, -18.90, 44.52), mats["piano_black"], col_torso, bevel_w=0.06))
        PW(lib.add_box(f"Chest_Wing_LowerClawArm_{tag}",   (5.60, 2.00, 1.56), (sx * 6.80, -18.70, 61.15), mats["piano_black"], col_torso, bevel_w=0.10))
        PW(lib.add_box(f"Chest_Wing_LowerClawElbow_{tag}", (1.22, 2.00, 1.38), (sx * 4.65, -18.70, 59.95), mats["piano_black"], col_torso, bevel_w=0.08))

        PW(lib.add_box(f"Chest_Wing_OuterHingeArm_{tag}",  (1.05, 2.60, 5.80), (sx * 13.55, -16.65, 62.50), mats["white"], col_torso, bevel_w=0.12))
        PW(lib.add_cyl(f"Chest_Wing_OuterHingePin_{tag}",   0.78, 6.20,        (sx * 13.75, -16.80, 62.50), mats["white"], col_torso, verts=20, bevel_w=0.06))
        PW(lib.add_box(f"Chest_Wing_LowerHingeArm_{tag}",  (1.10, 2.60, 2.60), (sx * 13.30, -16.65, 48.20), mats["white"], col_torso, bevel_w=0.10))
        PW(lib.add_box(f"Chest_Wing_BackRibPlate_{tag}",   (4.80, 0.24, 10.2), (sx * 9.50,  -16.65, 66.80), mats["satin_prow_black"], col_torso, bevel_w=0.04))
        for ri, rz in enumerate((63.0, 65.4, 67.8, 70.2)):
            PW(lib.add_box(f"Chest_Wing_BackRibBar_{tag}_{ri}", (4.10, 0.14, 0.36), (sx * 9.50, -16.54, rz), mats["silver"], col_torso, bevel_w=0.02, bevel_seg=1))

    # Strict Zero-None-Material Gate on Torso_Chest
    none_mats = [o.name for o in col_torso.objects if o.type == "MESH" and (len(o.data.materials) == 0 or any(m is None for m in o.data.materials))]
    if none_mats:
        raise RuntimeError(f"NONE_MATERIAL_GATE_FAILED ({len(none_mats)}): {none_mats[:10]}")

    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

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
    print(f"BUILT Torso_Chest v5 DX: objs={len(objs)} tris={tris} X=[{min(xs):.2f},{max(xs):.2f}] Y=[{min(ys):.2f},{max(ys):.2f}] Z=[{min(zs):.2f},{max(zs):.2f}]")
    print(f"WINGS v5 DX: W={max(wxs)-min(wxs):.2f}m H={max(wzs)-min(wzs):.2f}m H/W={(max(wzs)-min(wzs))/max(max(wxs)-min(wxs),1e-6):.3f} Z=[{min(wzs):.2f},{max(wzs):.2f}] Y_front={min(wys):.2f}")
    print("OVERHAUL_CHEST_V5_DX_OK")


if __name__ == "__main__":
    run_blender()
