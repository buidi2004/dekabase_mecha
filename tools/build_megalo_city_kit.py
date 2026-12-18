#!/usr/bin/env python3
"""Build Modular Blender 3D Megalo City Architecture & Tokusatsu Street/Landmark Props Kit
for Godot 4.8 Forward+ (GPU MultiMeshInstance3D ready, exact real-world meter scale, Z=0 ground).

Exports two clean glTF 2.0 (.glb) kits into assets/models/city/:
  1. megalo_city_buildings.glb (8 iconic 2004 Toei Dekaranger Tokyo/Odaiba building archetypes):
       - Bldg_CurvedRibbedTower   (28x24x74m — iconic curved pale-grey tower behind HQ left!)
       - Bldg_TealGlassTower      (26x24x70m — chamfered steel-teal glass tower + white rooftop block!)
       - Bldg_WhiteSlitSlab       (30x18x52m — pale off-white recessed-slit slab on HQ right!)
       - Bldg_BeigeBalconyMidrise (24x18x28m — warm tan 8F Japanese office/balcony block!)
       - Bldg_OliveApartments     (24x16x18m — 5F weathered olive Japanese residential + water tower!)
       - Bldg_SteppedHighrise     (32x30x92m — Shinjuku/Odaiba stepped skyscraper + helipad + masts!)
       - Bldg_CorporateGlassTwin  (28x26x84m — tapered dark slate corporate glass tower + sky-notch!)
       - Bldg_HarborWarehouse     (38x22x13m — arched corrugated industrial waterfront warehouse!)
  2. megalo_city_props.glb (12 human- & landmark-scale Tokusatsu Japanese props):
       - Prop_Streetlamp_Gooseneck (7.2m curved silver cobra-head streetlamp)
       - Prop_Guardrail_WBeam      (4.0m galvanized Japanese W-beam steel guardrail)
       - Prop_Fence_Viaduct        (6.0m dark-steel HQ plinth perimeter fence — tv_tokuonna_dekabase.jpg!)
       - Prop_TrafficLight_JP      (6.4m cantilevered Japanese horizontal traffic signal)
       - Prop_UtilityPole_JP       (10.5m concrete Japanese utility pole + twin crossarms + drum)
       - Prop_RoadSign_JP          (3.6m circular red/white Japanese street sign)
       - Prop_SPD_PatrolCar        (4.5m contoured black/white Japanese S.P.D. police sedan + red siren!)
       - Prop_Civilian_Car         (4.35m contoured Japanese sedan/coupe for multi-color traffic)
       - Prop_Tree_Broadleaf       (9.5m organic multi-cluster broadleaf park tree)
       - Prop_Tree_Cypress         (10.5m tiered Japanese cypress/pine tree)
       - Prop_HarborCrane          (38.0m red-and-white lattice container gantry crane — ep49/e_002.jpg!)
       - Prop_MegaloTower          (165.0m iconic lattice Megalo/Tokyo communications spire!)
       - Prop_RainbowBridge_Tower  (86.0m white twin-pylon suspension bridge tower!)

Run headlessly:
    ~/.local/bin/blender --background --python-exit-code 1 --python tools/build_megalo_city_kit.py
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
OUT_DIR = os.path.join(ROOT, "assets", "models", "city")
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def mk_mat(name, rgba, metal=0.0, rough=0.75, emit_rgba=None, emit_str=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if emit_rgba and emit_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = emit_rgba
        bsdf.inputs["Emission Strength"].default_value = emit_str
    return m


def add_box(bm, cx, cy, cz, sx, sy, sz, mat_idx=0, rot_z=0.0, rot_x=0.0, rot_y=0.0):
    mat = (
        Matrix.Translation((cx, cy, cz))
        @ Matrix.Rotation(rot_z, 4, "Z")
        @ Matrix.Rotation(rot_y, 4, "Y")
        @ Matrix.Rotation(rot_x, 4, "X")
        @ Matrix.Diagonal((sx, sy, sz, 1.0))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_cyl(bm, cx, cy, cz, r1, r2, depth, segs=12, mat_idx=0, rot_x=0.0, rot_y=0.0, rot_z=0.0):
    mat = (
        Matrix.Translation((cx, cy, cz))
        @ Matrix.Rotation(rot_z, 4, "Z")
        @ Matrix.Rotation(rot_y, 4, "Y")
        @ Matrix.Rotation(rot_x, 4, "X")
    )
    ret = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=r1, radius2=r2, depth=depth, matrix=mat
    )
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_icosphere(bm, cx, cy, cz, rx, ry, rz, subdiv=2, mat_idx=0, seed_jitter=0.0):
    mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((rx, ry, rz, 1.0))
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0, matrix=mat)
    verts = set(ret["verts"])
    if seed_jitter > 0.0:
        for i, v in enumerate(ret["verts"]):
            ang = math.sin(v.co.x * 3.7 + v.co.y * 5.1 + v.co.z * 2.9 + i * 0.13)
            v.co += (v.co - Vector((cx, cy, cz))) * (ang * seed_jitter)
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_beam(bm, p0, p1, w, d, mat_idx=0):
    v0, v1 = Vector(p0), Vector(p1)
    dv = v1 - v0
    L = dv.length
    if L < 1e-4:
        return
    mid = (v0 + v1) * 0.5
    q = Vector((0, 0, 1)).rotation_difference(dv.normalized())
    mat = Matrix.Translation(mid) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((w, d, L, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(ret["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def finalize_mesh(name, bm, mats, smooth_mats=()):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Assign simple box-projected UVs in real meters (1 UV unit = 12m)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for lp in f.loops:
            co = lp.vert.co
            if az >= ax and az >= ay:
                lp[uv_layer].uv = (co.x / 12.0, co.y / 12.0)
            elif ax >= ay:
                lp[uv_layer].uv = (co.y / 12.0, co.z / 12.0)
            else:
                lp[uv_layer].uv = (co.x / 12.0, co.z / 12.0)
        f.smooth = f.material_index in smooth_mats

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def add_rooftop_greebles(bm, w, d, top_z, roof_mat, metal_mat, beacon_mat, with_helipad=False, with_water_tank=True, with_mast=True):
    """Authentic Japanese Tokyo/Odaiba rooftop mechanical detail (parapet, stair penthouse, HVAC, water tank, beacons)."""
    # Perimeter parapet wall (1.1m tall)
    pt = 0.65
    ph = 1.15
    add_box(bm, 0, -d * 0.5 + pt * 0.5, top_z + ph * 0.5, w, pt, ph, roof_mat)
    add_box(bm, 0,  d * 0.5 - pt * 0.5, top_z + ph * 0.5, w, pt, ph, roof_mat)
    add_box(bm, -w * 0.5 + pt * 0.5, 0, top_z + ph * 0.5, pt, d - 2 * pt, ph, roof_mat)
    add_box(bm,  w * 0.5 - pt * 0.5, 0, top_z + ph * 0.5, pt, d - 2 * pt, ph, roof_mat)

    # Elevator / stair core penthouse
    pw, pd, ph2 = w * 0.36, d * 0.34, 4.2
    px, py = -w * 0.16, d * 0.14
    add_box(bm, px, py, top_z + ph2 * 0.5, pw, pd, ph2, roof_mat)
    add_box(bm, px, py, top_z + ph2 + 0.18, pw + 0.5, pd + 0.5, 0.36, metal_mat)

    # Twin HVAC chiller boxes + curved "candy-cane" Japanese gooseneck sheet-metal exhaust hood (crwl_043, 048, 058!)
    add_box(bm, w * 0.22, d * 0.18, top_z + 1.15, w * 0.22, d * 0.16, 2.3, metal_mat)
    add_box(bm, w * 0.22, -d * 0.14, top_z + 0.90, w * 0.18, d * 0.14, 1.8, metal_mat)
    add_box(bm, 0.0, d * 0.18, top_z + 0.75, w * 0.34, 0.9, 0.9, metal_mat)
    # Iconic curved candy-cane gooseneck exhaust duct on roof
    gx, gy = w * 0.24, -d * 0.16
    add_cyl(bm, gx, gy, top_z + 2.5, 0.42, 0.42, 2.2, segs=8, mat_idx=metal_mat)
    add_cyl(bm, gx + 0.55, gy, top_z + 3.55, 0.40, 0.40, 1.2, segs=8, mat_idx=metal_mat, rot_y=math.pi * 0.5)
    add_cyl(bm, gx + 1.05, gy, top_z + 3.10, 0.44, 0.40, 0.9, segs=8, mat_idx=metal_mat)

    if with_water_tank:
        # Iconic Japanese OPEN X-BRACED steel truss water-tower frame holding pale FRP tank (crwl_063 & ep49/e_002!)
        tx, ty = -w * 0.26, -d * 0.22
        tw_h = 2.4
        for sx in (-1.1, 1.1):
            for sy in (-1.1, 1.1):
                add_beam(bm, (tx + sx, ty + sy, top_z), (tx + sx * 0.9, ty + sy * 0.9, top_z + tw_h), 0.16, 0.16, metal_mat)
        add_beam(bm, (tx - 1.1, ty - 1.1, top_z + 0.2), (tx + 1.0, ty - 1.0, top_z + tw_h - 0.1), 0.10, 0.10, metal_mat)
        add_beam(bm, (tx + 1.1, ty - 1.1, top_z + 0.2), (tx - 1.0, ty - 1.0, top_z + tw_h - 0.1), 0.10, 0.10, metal_mat)
        add_box(bm, tx, ty, top_z + tw_h + 0.12, 2.5, 2.5, 0.24, metal_mat)
        add_cyl(bm, tx, ty, top_z + tw_h + 1.55, 1.38, 1.38, 2.6, segs=12, mat_idx=roof_mat)

        # Minimal Japanese dark steel rooftop signboard truss frame (crwl_043 & crwl_045!)
        fx0, fx1 = -w * 0.34, w * 0.12
        fy = -d * 0.44
        add_beam(bm, (fx0, fy, top_z + 1.0), (fx0, fy, top_z + 5.2), 0.18, 0.18, metal_mat)
        add_beam(bm, (fx1, fy, top_z + 1.0), (fx1, fy, top_z + 5.2), 0.18, 0.18, metal_mat)
        add_beam(bm, (fx0, fy, top_z + 5.2), (fx1, fy, top_z + 5.2), 0.18, 0.18, metal_mat)
        add_beam(bm, (fx0, fy, top_z + 3.2), (fx1, fy, top_z + 3.2), 0.14, 0.14, metal_mat)
        add_beam(bm, (fx0, fy, top_z + 5.0), (fx0, fy + 2.4, top_z + 1.0), 0.14, 0.14, metal_mat)
        add_beam(bm, (fx1, fy, top_z + 5.0), (fx1, fy + 2.4, top_z + 1.0), 0.14, 0.14, metal_mat)

    if with_helipad:
        # Raised rooftop emergency helipad deck (very Tokyo high-rise!)
        add_box(bm, 0.0, -d * 0.06, top_z + 0.35, min(w, d) * 0.56, min(w, d) * 0.56, 0.45, metal_mat)

    if with_mast:
        # Steel communication antenna + glowing red aviation warning beacon
        mx, my = px - pw * 0.28, py + pd * 0.22
        add_cyl(bm, mx, my, top_z + ph2 + 4.5, 0.22, 0.08, 9.0, segs=6, mat_idx=metal_mat)
        add_icosphere(bm, mx, my, top_z + ph2 + 9.2, 0.42, 0.42, 0.42, subdiv=1, mat_idx=beacon_mat)
        # Corner aviation warning beacons on tall towers
        if top_z > 55.0:
            for sx in (-1.0, 1.0):
                for sy in (-1.0, 1.0):
                    add_icosphere(bm, sx * (w * 0.5 - 0.6), sy * (d * 0.5 - 0.6), top_z + ph + 0.55, 0.38, 0.38, 0.38, subdiv=1, mat_idx=beacon_mat)


def build_buildings_kit():
    reset_scene()
    # Placeholder semantic materials (overridden in Godot by custom photorealistic Megalo Building Shader!)
    m_white = mk_mat("Mat_Bldg_WhiteConcrete", (0.78, 0.80, 0.78, 1.0), 0.05, 0.82)
    m_beige = mk_mat("Mat_Bldg_BeigeBalcony", (0.72, 0.66, 0.58, 1.0), 0.05, 0.85)
    m_teal  = mk_mat("Mat_Bldg_TealGlass", (0.18, 0.28, 0.37, 1.0), 0.45, 0.18)
    m_rib   = mk_mat("Mat_Bldg_RibbedCurved", (0.74, 0.76, 0.75, 1.0), 0.08, 0.78)
    m_olive = mk_mat("Mat_Bldg_OliveResid", (0.54, 0.57, 0.52, 1.0), 0.04, 0.88)
    m_slate = mk_mat("Mat_Bldg_DarkSlate", (0.24, 0.29, 0.35, 1.0), 0.40, 0.24)
    m_roof  = mk_mat("Mat_Bldg_RoofConcrete", (0.46, 0.48, 0.47, 1.0), 0.05, 0.88)
    m_metal = mk_mat("Mat_Bldg_RoofMetal", (0.52, 0.56, 0.60, 1.0), 0.68, 0.38)
    m_beac  = mk_mat("Mat_Bldg_AviationRed", (1.0, 0.14, 0.10, 1.0), 0.1, 0.2, (1.0, 0.14, 0.10, 1.0), 6.0)
    m_ware  = mk_mat("Mat_Bldg_Warehouse", (0.28, 0.32, 0.36, 1.0), 0.35, 0.62)
    m_wroof = mk_mat("Mat_Bldg_WareRoof", (0.24, 0.27, 0.31, 1.0), 0.42, 0.58)

    # 1. Bldg_CurvedRibbedTower (28x24x74m — iconic curved pale-grey ribbed tower behind HQ left!)
    bm = bmesh.new()
    # Ground podium
    add_box(bm, 0, 0, 3.5, 29.0, 25.0, 7.0, 0)
    # Elliptical-faceted curved tower shaft (24 segs -> smooth curved architectural profile!)
    mat_ell = Matrix.Translation((0, 0, 7.0 + 67.0 * 0.5)) @ Matrix.Diagonal((1.0, 0.82, 1.0, 1.0))
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=24, radius1=14.0, radius2=13.6, depth=67.0, matrix=mat_ell)
    # Subtle horizontal setback collar near crown
    mat_cr = Matrix.Translation((0, 0, 75.5)) @ Matrix.Diagonal((1.0, 0.82, 1.0, 1.0))
    ret2 = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=24, radius1=11.4, radius2=11.4, depth=3.0, matrix=mat_cr)
    for f in bm.faces:
        f.material_index = 1 if abs(f.normal.z) > 0.7 else 0
    # Mechanical penthouse + mast on top
    add_box(bm, 0, 0, 78.6, 11.0, 8.5, 3.2, 1)
    add_cyl(bm, 3.0, 0, 84.0, 0.25, 0.08, 8.0, segs=6, mat_idx=2)
    add_icosphere(bm, 3.0, 0, 88.2, 0.42, 0.42, 0.42, subdiv=1, mat_idx=3)
    finalize_mesh("Bldg_CurvedRibbedTower", bm, [m_rib, m_roof, m_metal, m_beac], smooth_mats=(0,))

    # 2. Bldg_TealGlassTower (26x24x70m — chamfered teal-charcoal glass skyscraper + white mechanical roof block!)
    bm = bmesh.new()
    # Recessed lobby base + structural columns
    add_box(bm, 0, 0, 3.0, 24.4, 22.4, 6.0, 0)
    for sx in (-12.2, 0.0, 12.2):
        for sy in (-11.2, 11.2):
            add_box(bm, sx, sy, 3.0, 1.6, 1.6, 6.0, 1)
    # Main tower shaft with corner architectural fins
    add_box(bm, 0, 0, 6.0 + 32.0, 26.0, 24.0, 64.0, 0)
    for sx in (-13.1, 13.1):
        for sy in (-12.1, 12.1):
            add_box(bm, sx, sy, 38.0, 1.2, 1.2, 64.0, 2)
    # Signature white rooftop sign/mechanical housing block (lfel_014.jpg!)
    add_box(bm, 0, 0, 72.5, 19.0, 13.0, 5.0, 1)
    add_rooftop_greebles(bm, 26.0, 24.0, 70.0, 1, 2, 3, with_helipad=False, with_water_tank=False, with_mast=True)
    finalize_mesh("Bldg_TealGlassTower", bm, [m_teal, m_roof, m_metal, m_beac])

    # 3. Bldg_WhiteSlitSlab (30x18x52m — iconic pale off-white slab on HQ right with deep vertical ribs!)
    bm = bmesh.new()
    add_box(bm, 0, 0, 26.0, 30.0, 18.0, 52.0, 0)
    # Protruding vertical white architectural piers along front & back (matching tv_tokuonna_dekabase.jpg right!)
    for ix in range(-3, 4):
        px = ix * 4.6
        add_box(bm, px, -9.35, 26.0, 1.25, 0.85, 52.0, 0)
        add_box(bm, px,  9.35, 26.0, 1.25, 0.85, 52.0, 0)
    # Top overhanging cornice slab
    add_box(bm, 0, 0, 52.4, 31.0, 19.2, 0.9, 1)
    add_rooftop_greebles(bm, 30.0, 18.0, 52.8, 1, 2, 3, with_helipad=False, with_water_tank=True, with_mast=True)
    finalize_mesh("Bldg_WhiteSlitSlab", bm, [m_white, m_roof, m_metal, m_beac])

    # 4. Bldg_BeigeBalconyMidrise (24x18x28m — warm tan 8F Japanese office/apartment block!)
    bm = bmesh.new()
    # Ground floor shopfront awning + recess
    add_box(bm, 0, 0, 2.2, 23.2, 17.2, 4.4, 0)
    add_box(bm, 0, -9.2, 4.3, 24.2, 1.4, 0.4, 2)
    # Main 7 upper stories
    add_box(bm, 0, 0, 4.4 + 11.8, 24.0, 18.0, 23.6, 0)
    # Physical protruding balcony floor ledges every 3.4m
    for fl in range(1, 7):
        bz = 4.4 + fl * 3.4
        add_box(bm, 0, -9.35, bz, 23.6, 0.85, 0.38, 1)
        add_box(bm, 0,  9.35, bz, 23.6, 0.85, 0.38, 1)
    add_rooftop_greebles(bm, 24.0, 18.0, 28.0, 1, 2, 3, with_helipad=False, with_water_tank=True, with_mast=False)
    finalize_mesh("Bldg_BeigeBalconyMidrise", bm, [m_beige, m_roof, m_metal, m_beac])

    # 5. Bldg_OliveApartments (24x16x18m — 5F weathered olive Japanese residential + side stairwell!)
    bm = bmesh.new()
    add_box(bm, 0, 0, 9.0, 24.0, 16.0, 18.0, 0)
    # External Japanese concrete stairwell tower on side
    add_box(bm, 13.0, 0.0, 9.5, 2.4, 5.2, 19.0, 1)
    for fl in range(1, 5):
        bz = fl * 3.45
        add_box(bm, 0, -8.3, bz, 23.6, 0.72, 0.34, 1)
    add_rooftop_greebles(bm, 24.0, 16.0, 18.0, 1, 2, 3, with_helipad=False, with_water_tank=True, with_mast=False)
    finalize_mesh("Bldg_OliveApartments", bm, [m_olive, m_roof, m_metal, m_beac])

    # 6. Bldg_SteppedHighrise (32x30x92m — Shinjuku/Odaiba stepped skyscraper + helipad + twin masts!)
    bm = bmesh.new()
    # Broad podium (0..12m)
    add_box(bm, 0, 0, 6.0, 34.0, 32.0, 12.0, 0)
    # Lower shaft (12..62m)
    add_box(bm, 0, 0, 12.0 + 25.0, 30.0, 28.0, 50.0, 0)
    # Upper stepped setback crown (62..92m)
    add_box(bm, 0, 0, 62.0 + 15.0, 24.0, 22.0, 30.0, 0)
    # Corner concrete vertical ribs
    for sx in (-15.1, 15.1):
        for sy in (-14.1, 14.1):
            add_box(bm, sx, sy, 37.0, 1.5, 1.5, 50.0, 1)
    add_rooftop_greebles(bm, 24.0, 22.0, 92.0, 1, 2, 3, with_helipad=True, with_water_tank=False, with_mast=True)
    # Twin tall communication masts
    for sx in (-6.5, 6.5):
        add_cyl(bm, sx, 6.0, 102.0, 0.32, 0.08, 14.0, segs=6, mat_idx=2)
        add_icosphere(bm, sx, 6.0, 109.2, 0.45, 0.45, 0.45, subdiv=1, mat_idx=3)
    finalize_mesh("Bldg_SteppedHighrise", bm, [m_white, m_roof, m_metal, m_beac])

    # 7. Bldg_CorporateGlassTwin (28x26x84m — dark slate corporate glass tower with sky-lobby notch!)
    bm = bmesh.new()
    add_box(bm, 0, 0, 22.0, 28.0, 26.0, 44.0, 0)
    # Recessed dark structural sky-lobby belt (44..49m)
    add_box(bm, 0, 0, 46.5, 25.6, 23.6, 5.0, 2)
    # Upper glass block (49..84m)
    add_box(bm, 0, 0, 49.0 + 17.5, 28.0, 26.0, 35.0, 0)
    # Sloped crown fascia
    add_box(bm, 0, 0, 85.2, 26.0, 24.0, 2.4, 2)
    add_rooftop_greebles(bm, 26.0, 24.0, 86.4, 1, 2, 3, with_helipad=True, with_water_tank=False, with_mast=True)
    finalize_mesh("Bldg_CorporateGlassTwin", bm, [m_slate, m_roof, m_metal, m_beac])

    # 8. Bldg_HarborWarehouse (38x22x13m — gritty corrugated gabled industrial port shed, ZERO shiny capsule!)
    bm = bmesh.new()
    add_box(bm, 0, 0, 5.2, 38.0, 22.0, 10.4, 0)
    # Authentic pitched/gabled corrugated industrial roof (2 angled roof planes + ridge beam + skylights)
    add_box(bm, 0, -5.6, 12.1, 38.6, 11.8, 0.55, 1, rot_x= 0.28)
    add_box(bm, 0,  5.6, 12.1, 38.6, 11.8, 0.55, 1, rot_x=-0.28)
    add_box(bm, 0,  0.0, 13.7, 38.6,  1.2, 0.65, 2)
    # Gable end fill prisms & roof turbine vents
    add_box(bm, -18.7, 0.0, 11.4, 0.6, 17.5, 2.2, 0)
    add_box(bm,  18.7, 0.0, 11.4, 0.6, 17.5, 2.2, 0)
    for ix in (-12.0, -4.0, 4.0, 12.0):
        add_cyl(bm, ix, 0.0, 14.3, 0.65, 0.55, 0.9, segs=8, mat_idx=2)
        # Recessed industrial roll-up loading bay doors with dark framing
        add_box(bm, ix, -11.08, 2.6, 5.2, 0.35, 5.0, 2)
        add_box(bm, ix,  11.08, 2.6, 5.2, 0.35, 5.0, 2)
    finalize_mesh("Bldg_HarborWarehouse", bm, [m_ware, m_wroof, m_slate])

    out_glb = os.path.join(OUT_DIR, "megalo_city_buildings.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_glb, export_format="GLB", export_yup=True,
        export_materials="EXPORT", export_normals=True, export_texcoords=True,
    )
    print(f"Exported {out_glb} ({os.path.getsize(out_glb)//1024} KB)")


def build_props_kit():
    reset_scene()
    m_galv   = mk_mat("Mat_Prop_GalvanizedSteel", (0.68, 0.72, 0.75, 1.0), 0.76, 0.34)
    m_darkm  = mk_mat("Mat_Prop_DarkSteel", (0.20, 0.23, 0.27, 1.0), 0.65, 0.42)
    m_conc   = mk_mat("Mat_Prop_Concrete", (0.66, 0.67, 0.65, 1.0), 0.04, 0.88)
    m_lamp   = mk_mat("Mat_Prop_LampGlow", (1.0, 0.94, 0.80, 1.0), 0.05, 0.15, (1.0, 0.90, 0.68, 1.0), 3.6)
    m_red    = mk_mat("Mat_Prop_SignalRed", (0.28, 0.04, 0.04, 1.0), 0.15, 0.14) # Unlit glossy dark red lens!
    m_green  = mk_mat("Mat_Prop_SignalGreen", (0.08, 0.88, 0.60, 1.0), 0.10, 0.20, (0.08, 0.92, 0.62, 1.0), 2.2) # Active Japanese blue-green GO!
    m_amber  = mk_mat("Mat_Prop_SignalAmber", (0.26, 0.16, 0.03, 1.0), 0.15, 0.14) # Unlit glossy dark amber lens!
    m_siren_r = mk_mat("Mat_Prop_SirenRed", (0.86, 0.10, 0.08, 1.0), 0.20, 0.22, (1.0, 0.14, 0.08, 1.0), 2.8)
    m_white  = mk_mat("Mat_Prop_WhitePaint", (0.90, 0.92, 0.94, 1.0), 0.22, 0.26)
    m_black  = mk_mat("Mat_Prop_BlackPaint", (0.06, 0.08, 0.12, 1.0), 0.35, 0.24)
    m_glass  = mk_mat("Mat_Prop_CarGlass", (0.08, 0.15, 0.24, 1.0), 0.35, 0.08)
    m_tire   = mk_mat("Mat_Prop_RubberTire", (0.07, 0.07, 0.08, 1.0), 0.04, 0.86)
    m_gold   = mk_mat("Mat_Prop_SpdGold", (0.92, 0.74, 0.18, 1.0), 0.82, 0.22)
    m_bark   = mk_mat("Mat_Prop_TreeBark", (0.24, 0.18, 0.13, 1.0), 0.0, 0.92)
    m_leaf_a = mk_mat("Mat_Prop_LeafBroad", (0.15, 0.31, 0.15, 1.0), 0.0, 0.84)
    m_leaf_b = mk_mat("Mat_Prop_LeafPine", (0.11, 0.24, 0.14, 1.0), 0.0, 0.86)
    m_crane_r = mk_mat("Mat_Prop_CraneRed", (0.58, 0.075, 0.06, 1.0), 0.32, 0.44)
    m_crane_w = mk_mat("Mat_Prop_CraneWhite", (0.80, 0.82, 0.81, 1.0), 0.24, 0.44)
    m_car_body = mk_mat("Mat_Prop_CarBody", (0.85, 0.87, 0.90, 1.0), 0.48, 0.22)
    m_ship_hull = mk_mat("Mat_Prop_ShipHull", (0.10, 0.14, 0.20, 1.0), 0.35, 0.62)
    m_ship_boot = mk_mat("Mat_Prop_ShipBoot", (0.42, 0.09, 0.07, 1.0), 0.20, 0.66)

    # 1. Prop_Streetlamp_Gooseneck (9.6m tall slender Japanese cobra-head lamp — exact tv_tokuonna_dekabase.jpg scale!)
    bm = bmesh.new()
    add_cyl(bm, 0, 0, 0.25, 0.14, 0.11, 0.50, segs=8, mat_idx=1)
    add_cyl(bm, 0, 0, 4.55, 0.082, 0.055, 8.60, segs=8, mat_idx=0)
    # Slender curved cantilevered gooseneck arm pointing -Y
    pts = [(0, 0, 8.75), (0, -0.38, 9.32), (0, -1.12, 9.64), (0, -1.96, 9.60)]
    for i in range(len(pts) - 1):
        add_beam(bm, pts[i], pts[i + 1], 0.08, 0.08, 0)
    add_box(bm, 0, -2.18, 9.58, 0.32, 0.68, 0.14, 0)
    add_box(bm, 0, -2.20, 9.48, 0.26, 0.50, 0.05, 2)
    finalize_mesh("Prop_Streetlamp_Gooseneck", bm, [m_galv, m_darkm, m_lamp])

    # 2. Prop_Guardrail_WBeam (4.0m galvanized Japanese W-beam steel guardrail along X)
    bm = bmesh.new()
    for px in (-1.75, 0.0, 1.75):
        add_cyl(bm, px, 0, 0.42, 0.055, 0.055, 0.84, segs=6, mat_idx=0)
    # Ribbed W-beam rail profile
    add_box(bm, 0, -0.06, 0.68, 4.02, 0.06, 0.12, 0)
    add_box(bm, 0, -0.02, 0.57, 4.02, 0.06, 0.10, 0)
    add_box(bm, 0, -0.06, 0.46, 4.02, 0.06, 0.12, 0)
    add_box(bm, 0, -0.09, 0.74, 0.18, 0.04, 0.08, 1)
    finalize_mesh("Prop_Guardrail_WBeam", bm, [m_galv, m_amber])

    # 3. Prop_Fence_Viaduct (6.0m dark-steel HQ compound plinth railing along X — tv_tokuonna_dekabase.jpg!)
    bm = bmesh.new()
    # Low concrete curb base
    add_box(bm, 0, 0, 0.22, 6.02, 0.42, 0.44, 1)
    # Twin horizontal dark steel rails + vertical rhythmic stanchions
    add_box(bm, 0, 0, 1.38, 6.02, 0.09, 0.09, 0)
    add_box(bm, 0, 0, 0.96, 6.02, 0.07, 0.07, 0)
    add_box(bm, 0, 0, 0.62, 6.02, 0.06, 0.06, 0)
    for ix in range(-3, 4):
        px = ix * 0.96
        add_box(bm, px, 0, 0.92, 0.09, 0.10, 1.02, 0)
    finalize_mesh("Prop_Fence_Viaduct", bm, [m_darkm, m_conc])

    # 4. Prop_TrafficLight_JP (6.4m cantilevered Japanese horizontal signal!)
    bm = bmesh.new()
    add_cyl(bm, 0, 0, 3.2, 0.15, 0.11, 6.4, segs=8, mat_idx=0)
    add_beam(bm, (0, 0, 5.75), (-4.2, 0, 5.75), 0.12, 0.12, 0)
    add_beam(bm, (0, 0, 5.05), (-2.1, 0, 5.75), 0.08, 0.08, 0)
    # Horizontal 3-aspect Japanese signal head
    add_box(bm, -3.1, -0.14, 5.75, 1.55, 0.28, 0.48, 1)
    add_cyl(bm, -3.55, -0.30, 5.75, 0.15, 0.15, 0.08, segs=10, mat_idx=2, rot_x=math.pi * 0.5)
    add_cyl(bm, -3.10, -0.30, 5.75, 0.15, 0.15, 0.08, segs=10, mat_idx=3, rot_x=math.pi * 0.5)
    add_cyl(bm, -2.65, -0.30, 5.75, 0.15, 0.15, 0.08, segs=10, mat_idx=4, rot_x=math.pi * 0.5)
    # White Japanese street name plaque beneath signal
    add_box(bm, -1.65, -0.10, 5.38, 1.15, 0.06, 0.34, 5)
    finalize_mesh("Prop_TrafficLight_JP", bm, [m_galv, m_darkm, m_green, m_amber, m_red, m_white])

    # 5. Prop_UtilityPole_JP (10.5m concrete Japanese utility pole — crwl_058.jpg!)
    bm = bmesh.new()
    add_cyl(bm, 0, 0, 5.25, 0.19, 0.11, 10.5, segs=8, mat_idx=0)
    for hz in (8.6, 9.6):
        add_box(bm, 0, 0, hz, 2.2, 0.10, 0.10, 1)
        for ix in (-0.9, -0.45, 0.45, 0.9):
            add_cyl(bm, ix, 0, hz + 0.12, 0.06, 0.05, 0.18, segs=6, mat_idx=2)
    # Cylindrical pole-mounted step-down transformer drum
    add_cyl(bm, 0.42, 0, 7.6, 0.28, 0.28, 0.95, segs=10, mat_idx=1)
    finalize_mesh("Prop_UtilityPole_JP", bm, [m_conc, m_darkm, m_white])

    # 6. Prop_RoadSign_JP (4.0m stacked DUAL circular red-ring Japanese regulatory signs + white sub-plate — crwl_033.jpg!)
    bm = bmesh.new()
    add_cyl(bm, 0, 0, 2.00, 0.042, 0.038, 4.0, segs=6, mat_idx=0)
    for sz in (3.55, 2.78):
        add_cyl(bm, 0, -0.05, sz, 0.36, 0.36, 0.04, segs=16, mat_idx=1, rot_x=math.pi * 0.5)
        add_cyl(bm, 0, -0.07, sz, 0.27, 0.27, 0.03, segs=16, mat_idx=2, rot_x=math.pi * 0.5)
    add_box(bm, 0, -0.05, 2.22, 0.44, 0.04, 0.26, 2)
    finalize_mesh("Prop_RoadSign_JP", bm, [m_galv, m_crane_r, m_white])

    # 6B. Prop_ConvexMirror_JP (3.4m iconic Japanese orange-hooded convex corner traffic mirror カーブミラー — crwl_033.jpg!)
    m_orange = mk_mat("Mat_Prop_MirrorOrange", (0.90, 0.36, 0.04, 1.0), 0.12, 0.32)
    m_mirror = mk_mat("Mat_Prop_MirrorGlass", (0.86, 0.90, 0.92, 1.0), 0.94, 0.06)
    bm = bmesh.new()
    add_cyl(bm, 0, 0, 1.70, 0.045, 0.042, 3.4, segs=6, mat_idx=0)
    add_cyl(bm, 0, -0.08, 3.05, 0.44, 0.44, 0.14, segs=16, mat_idx=1, rot_x=math.pi * 0.5)
    add_cyl(bm, 0, -0.14, 3.05, 0.38, 0.38, 0.05, segs=16, mat_idx=2, rot_x=math.pi * 0.5)
    finalize_mesh("Prop_ConvexMirror_JP", bm, [m_galv, m_orange, m_mirror])

    # 7B. Prop_SPD_PoliceVan (4.8m white-over-black Japanese Keisatsucho/S.P.D. HiAce patrol van — tv_rc_mobile01.jpg!)
    bm = bmesh.new()
    add_box(bm, 0, 0, 0.50, 1.88, 4.72, 0.42, 1) # Lower black van body
    add_box(bm, 0, 0, 1.18, 1.86, 4.66, 0.98, 0) # Upper white van cab + cargo body
    add_box(bm, 0, -2.31, 1.24, 1.66, 0.12, 0.56, 2) # Front van windshield
    add_box(bm, 0, 0.10, 1.26, 1.90, 3.20, 0.48, 2) # Side cabin windows
    add_box(bm, 0, 0.0, 0.74, 1.90, 4.40, 0.08, 4)  # Gold S.P.D. belt stripe
    add_box(bm, 0, -1.15, 1.76, 1.12, 0.28, 0.18, 5) # Crimson roof Patolamp bar
    for sx in (-0.88, 0.88):
        for sy in (-1.42, 1.42):
            add_cyl(bm, sx, sy, 0.36, 0.36, 0.36, 0.24, segs=10, mat_idx=3, rot_y=math.pi * 0.5)
    finalize_mesh("Prop_SPD_PoliceVan", bm, [m_white, m_black, m_glass, m_tire, m_gold, m_siren_r])

    # 7. Prop_SPD_PatrolCar (4.5m contoured Japanese Keisatsucho/S.P.D. patrol sedan — tv_rc_mobile01.jpg!)
    bm = bmesh.new()
    # Lower black skirt + bumpers
    add_box(bm, 0, 0, 0.44, 1.84, 4.46, 0.34, 1)
    # Upper white body belt + hood + trunk
    add_box(bm, 0, 0.06, 0.72, 1.82, 4.32, 0.32, 0)
    add_box(bm, 0, -1.52, 0.66, 1.76, 1.15, 0.24, 0, rot_x=-0.10)
    # Contoured greenhouse cabin + angled windshield & rear window
    add_box(bm, 0, 0.22, 1.12, 1.54, 1.98, 0.52, 2)
    add_box(bm, 0, 0.24, 1.38, 1.48, 1.56, 0.12, 0)
    # Gold S.P.D. side stripe & hood emblem
    add_box(bm, 0, 0.02, 0.60, 1.86, 3.80, 0.07, 4)
    # Twin headlights & red taillights
    for sx in (-0.64, 0.64):
        add_box(bm, sx, -2.21, 0.66, 0.36, 0.08, 0.16, 6)
        add_box(bm, sx,  2.21, 0.68, 0.38, 0.08, 0.16, 5)
    # Iconic Japanese V-shaped crimson roof Patolamp siren bar
    add_box(bm, 0, 0.12, 1.50, 1.06, 0.26, 0.16, 5)
    add_box(bm, 0, 0.12, 1.49, 0.26, 0.28, 0.18, 0)
    # 4 Wheels
    for sx in (-0.86, 0.86):
        for sy in (-1.34, 1.34):
            add_cyl(bm, sx, sy, 0.34, 0.34, 0.34, 0.24, segs=12, mat_idx=3, rot_y=math.pi * 0.5)
            add_cyl(bm, sx * 1.02, sy, 0.34, 0.20, 0.20, 0.25, segs=10, mat_idx=7, rot_y=math.pi * 0.5)
    finalize_mesh("Prop_SPD_PatrolCar", bm, [m_white, m_black, m_glass, m_tire, m_gold, m_siren_r, m_lamp, m_galv])

    # 8. Prop_Civilian_Car (4.35m Japanese sedan/coupe — color-tinted per MultiMesh instance!)
    bm = bmesh.new()
    add_box(bm, 0, 0, 0.56, 1.78, 4.30, 0.52, 0)
    add_box(bm, 0, -1.46, 0.66, 1.72, 1.15, 0.22, 0, rot_x=-0.11)
    add_box(bm, 0, 0.26, 1.06, 1.48, 1.88, 0.50, 1)
    add_box(bm, 0, 0.28, 1.32, 1.42, 1.46, 0.10, 0)
    for sx in (-0.62, 0.62):
        add_box(bm, sx, -2.14, 0.62, 0.34, 0.08, 0.15, 4)
        add_box(bm, sx,  2.14, 0.64, 0.36, 0.08, 0.15, 3)
    for sx in (-0.84, 0.84):
        for sy in (-1.28, 1.28):
            add_cyl(bm, sx, sy, 0.32, 0.32, 0.32, 0.22, segs=10, mat_idx=2, rot_y=math.pi * 0.5)
    finalize_mesh("Prop_Civilian_Car", bm, [m_car_body, m_glass, m_tire, m_siren_r, m_lamp])

    # Helper: Add an alpha-cutout botanical foliage quad card with proper 0..1 UVs!
    def add_leaf_card(bm_t, cx, cy, cz, w, h, rot_z, rot_x, mat_idx=1):
        mat = (
            Matrix.Translation((cx, cy, cz))
            @ Matrix.Rotation(rot_z, 4, "Z")
            @ Matrix.Rotation(rot_x, 4, "X")
        )
        hw, hh = w * 0.5, h * 0.5
        v0 = bm_t.verts.new(mat @ Vector((-hw, 0.0, -hh)))
        v1 = bm_t.verts.new(mat @ Vector(( hw, 0.0, -hh)))
        v2 = bm_t.verts.new(mat @ Vector(( hw, 0.0,  hh)))
        v3 = bm_t.verts.new(mat @ Vector((-hw, 0.0,  hh)))
        f = bm_t.faces.new((v0, v1, v2, v3))
        f.material_index = mat_idx
        return f

    def finalize_foliage_mesh(name, bm_t, mats):
        uv_layer = bm_t.loops.layers.uv.verify()
        quad_uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        for f in bm_t.faces:
            if f.material_index == 1 and len(f.loops) == 4:
                for i, lp in enumerate(f.loops):
                    lp[uv_layer].uv = quad_uvs[i]
                f.smooth = True
            else:
                for lp in f.loops:
                    lp[uv_layer].uv = (lp.vert.co.x * 0.5, lp.vert.co.z * 0.5)
                f.smooth = True
        mesh = bpy.data.meshes.new(name)
        bm_t.to_mesh(mesh)
        bm_t.free()
        for m in mats:
            mesh.materials.append(m)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj

    # 9. Prop_Tree_Broadleaf (9.5m organic alpha-cutout botanical leaf-card Japanese park tree — ZERO polygon blobs!)
    bm = bmesh.new()
    add_cyl(bm, 0, 0, 2.3, 0.34, 0.16, 4.6, segs=7, mat_idx=0)
    add_beam(bm, (0, 0, 3.5), (1.3, 0.7, 5.5), 0.16, 0.16, 0)
    add_beam(bm, (0, 0, 3.6), (-1.2, -0.8, 5.6), 0.15, 0.15, 0)
    add_beam(bm, (0, 0, 3.8), (0.3, -1.2, 5.9), 0.14, 0.14, 0)
    # 18 intersecting angled leaf-cluster cards forming a rich, natural 3D volumetric Japanese canopy (~64 tris total!)
    clusters = [
        ( 0.0,  0.0, 6.8, 5.6, 5.2),
        ( 1.5,  0.8, 5.8, 4.4, 4.0),
        (-1.6,  0.7, 6.0, 4.5, 4.1),
        ( 0.5, -1.5, 5.7, 4.3, 3.9),
        (-0.9, -1.2, 6.3, 4.1, 3.8),
        ( 0.2,  1.5, 6.1, 4.2, 3.8),
        ( 0.0,  0.1, 8.2, 4.2, 3.4),
    ]
    for ci, (cx, cy, cz, cw, ch) in enumerate(clusters):
        base_a = ci * 0.95
        add_leaf_card(bm, cx, cy, cz, cw, ch, base_a, 0.24, 1)
        add_leaf_card(bm, cx, cy, cz, cw, ch, base_a + math.pi * 0.5, -0.22, 1)
        add_leaf_card(bm, cx, cy, cz + 0.35, cw * 0.92, cw * 0.92, base_a + 0.4, math.pi * 0.44, 1)
    finalize_foliage_mesh("Prop_Tree_Broadleaf", bm, [m_bark, m_leaf_a])

    # 10. Prop_Tree_Cypress (10.5m alpha-cutout Japanese pine/cypress — lightweight & lush!)
    bm = bmesh.new()
    add_cyl(bm, 0, 0, 2.2, 0.28, 0.12, 4.4, segs=6, mat_idx=0)
    for ti, (cz, cw, ch) in enumerate([(3.4, 4.6, 3.2), (5.2, 4.0, 3.1), (6.9, 3.2, 2.9), (8.4, 2.4, 2.5), (9.6, 1.5, 1.9)]):
        for k in range(3):
            ang = ti * 0.55 + k * (math.pi / 3.0)
            add_leaf_card(bm, 0.0, 0.0, cz, cw, ch, ang, 0.16, 1)
        add_leaf_card(bm, 0.0, 0.0, cz + 0.2, cw * 0.88, cw * 0.88, ti * 0.8, math.pi * 0.46, 1)
    finalize_foliage_mesh("Prop_Tree_Cypress", bm, [m_bark, m_leaf_b])

    # 11. Prop_HarborCrane (38m red-and-white Tokyo Bay container gantry crane — ep49/e_002.jpg!)
    bm = bmesh.new()
    # Twin A-frame legs (span X=±6.5, Y=±7.0)
    for sx in (-6.5, 6.5):
        add_beam(bm, (sx, -7.0, 0.0), (sx, -4.5, 26.0), 1.3, 1.3, 0)
        add_beam(bm, (sx,  7.0, 0.0), (sx,  4.5, 26.0), 1.3, 1.3, 0)
        add_beam(bm, (sx, -6.2, 9.0), (sx,  6.2, 9.0), 1.1, 1.1, 1)
        add_beam(bm, (sx, -5.2, 18.0), (sx, 5.2, 18.0), 1.0, 1.0, 0)
        add_beam(bm, (sx, -4.5, 26.0), (sx, 0.0, 38.0), 1.0, 1.0, 1)
        add_beam(bm, (sx,  4.5, 26.0), (sx, 0.0, 38.0), 1.0, 1.0, 1)
        # Diagonal brace
        add_beam(bm, (sx, -6.2, 9.0), (sx,  5.2, 18.0), 0.55, 0.55, 1)
    # Cross beams connecting twin portals
    for hz in (9.0, 26.0, 38.0):
        y_off = 0.0 if hz > 30.0 else 4.5
        add_box(bm, 0, -y_off, hz, 14.5, 1.2, 1.2, 0 if hz != 38.0 else 1)
        if y_off > 0.1:
            add_box(bm, 0, y_off, hz, 14.5, 1.2, 1.2, 0)
    # Cantilevered horizontal boom extending over water (-Y to -26m, +Y to +14m)
    for sx in (-4.8, 4.8):
        add_box(bm, sx, -6.0, 24.5, 1.2, 42.0, 1.4, 1)
        # Suspension stay cables from apex (Z=38) to boom tip!
        add_beam(bm, (sx, 0.0, 37.8), (sx, -24.0, 25.0), 0.30, 0.30, 2)
        add_beam(bm, (sx, 0.0, 37.8), (sx,  13.0, 25.0), 0.30, 0.30, 2)
    # Machinery house + operator trolley cabin
    add_box(bm, 0, 2.0, 27.6, 11.0, 7.5, 4.2, 1)
    add_box(bm, 0, -14.0, 22.8, 4.2, 4.6, 2.8, 0)
    add_icosphere(bm, 0, 0, 38.9, 0.55, 0.55, 0.55, subdiv=1, mat_idx=3)
    finalize_mesh("Prop_HarborCrane", bm, [m_crane_r, m_crane_w, m_darkm, m_siren_r])

    # 11B. Prop_CargoShip (96m moored Tokyo Bay container freighter docked alongside the East Gantry Cranes!)
    bm = bmesh.new()
    add_box(bm, 0, 0, 1.5, 17.5, 84.0, 3.2, 1)  # Crimson waterline boot-top
    add_box(bm, 0, 0, 5.2, 18.2, 88.0, 4.6, 0)  # Dark navy main hull
    add_box(bm, 0, -47.0, 5.0, 11.0, 10.0, 4.8, 0) # Tapered bow prow
    # Aft white bridge superstructure + dark bridge windows + funnel
    add_box(bm, 0, 33.0, 13.5, 15.2, 12.0, 12.2, 2)
    add_box(bm, 0, 26.8, 17.5, 15.6, 0.8, 2.2, 3)
    add_box(bm, 0, 38.5, 19.0, 4.2, 4.8, 6.2, 1)
    # Deck container cargo stacks (crimson & blue blocks)
    for sy in (-30.0, -16.0, -2.0, 12.0):
        add_box(bm, -4.4, sy, 10.2, 6.4, 12.2, 5.4, 1 if int(abs(sy)) % 4 == 0 else 4)
        add_box(bm,  4.4, sy, 11.4, 6.4, 12.2, 7.8, 4 if int(abs(sy)) % 4 == 0 else 1)
    finalize_mesh("Prop_CargoShip", bm, [m_ship_hull, m_ship_boot, m_white, m_glass, m_galv])

    # 12. Prop_MegaloTower (165m Tokyo/Megalo Communications Tower on northern skyline!)
    bm = bmesh.new()
    # 4 tapered lattice legs from base (±18m) -> mid deck (±7.5m, Z=68m) -> upper deck (±3.6m, Z=118m) -> spire (165m)
    tiers_t = [(0.0, 18.0), (26.0, 13.0), (68.0, 7.5), (118.0, 3.6)]
    for i in range(len(tiers_t) - 1):
        z0, r0 = tiers_t[i]
        z1, r1 = tiers_t[i + 1]
        mi = 0 if (i % 2 == 0) else 1
        for sx in (-1.0, 1.0):
            for sy in (-1.0, 1.0):
                add_beam(bm, (sx * r0, sy * r0, z0), (sx * r1, sy * r1, z1), 1.45 - i * 0.22, 1.45 - i * 0.22, mi)
        # Perimeter ring + X braces
        for side in range(4):
            a0 = [(r0, r0), (-r0, r0), (-r0, -r0), (r0, -r0)][side]
            b0 = [(-r0, r0), (-r0, -r0), (r0, -r0), (r0, r0)][side]
            a1 = [(r1, r1), (-r1, r1), (-r1, -r1), (r1, -r1)][side]
            b1 = [(-r1, r1), (-r1, -r1), (r1, -r1), (r1, r1)][side]
            add_beam(bm, (a0[0], a0[1], z0), (b1[0], b1[1], z1), 0.72, 0.72, mi)
            add_beam(bm, (b0[0], b0[1], z0), (a1[0], a1[1], z1), 0.72, 0.72, mi)
            add_beam(bm, (a1[0], a1[1], z1), (b1[0], b1[1], z1), 0.95, 0.95, mi)
    # Main observation deck (Z=68m) & Upper deck (Z=118m)
    add_box(bm, 0, 0, 68.0, 21.0, 21.0, 7.5, 1)
    add_box(bm, 0, 0, 68.0, 21.6, 21.6, 3.2, 2)
    add_box(bm, 0, 0, 118.0, 11.5, 11.5, 5.2, 0)
    add_box(bm, 0, 0, 118.0, 12.0, 12.0, 2.2, 2)
    # Tall spire antenna (118..165m) + aviation beacon
    add_cyl(bm, 0, 0, 141.5, 1.8, 0.25, 47.0, segs=8, mat_idx=1)
    add_icosphere(bm, 0, 0, 165.6, 1.0, 1.0, 1.0, subdiv=1, mat_idx=3)
    finalize_mesh("Prop_MegaloTower", bm, [m_crane_r, m_crane_w, m_glass, m_siren_r])

    # 13. Prop_RainbowBridge_Tower (86m Odaiba Rainbow Bridge style white twin-pylon suspension tower!)
    bm = bmesh.new()
    # Concrete caisson pier footing
    add_box(bm, 0, 0, 4.0, 16.0, 38.0, 8.0, 1)
    # Twin vertical white steel towers (Y = ±14.0m, Z = 8..86m)
    for sy in (-14.0, 14.0):
        add_box(bm, 0, sy, 47.0, 4.6, 5.2, 78.0, 0)
        add_icosphere(bm, 0, sy, 87.0, 0.75, 0.75, 0.75, subdiv=1, mat_idx=2)
    # Iconic Rainbow Bridge horizontal cross struts (lower roadway deck + mid + crown portal!)
    for hz, hh in [(22.0, 3.4), (54.0, 3.2), (82.0, 4.2)]:
        add_box(bm, 0, 0, hz, 3.8, 28.0, hh, 0)
    finalize_mesh("Prop_RainbowBridge_Tower", bm, [m_white, m_conc, m_siren_r])

    out_glb = os.path.join(OUT_DIR, "megalo_city_props.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_glb, export_format="GLB", export_yup=True,
        export_materials="EXPORT", export_normals=True, export_texcoords=True,
    )
    print(f"Exported {out_glb} ({os.path.getsize(out_glb)//1024} KB)")


def main():
    build_buildings_kit()
    build_props_kit()
    print("MEGALO CITY BLENDER KITS COMPLETE.")


if __name__ == "__main__":
    main()
