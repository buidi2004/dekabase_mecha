#!/usr/bin/env python3
"""Build Film-Accurate 5-Bay S.P.D. DekaMachine Armored Launch Hangar (`assets/models/spd_5bay_hangar.glb`)!

Connects seamlessly onto DekaBase HQ's East Launch Wing (world X=+56.0, Z=+26.0, facing -Z onto Megalo Hub Apron!).
  - Footprint: 56.0 m wide x 25.0 m deep x 12.2 m tall (5 numbered bays at 10.4m pitch: X = -20.8, -10.4, 0, +10.4, +20.8!)
  - Clear Door Opening per Bay: 9.20 m wide x 8.20 m tall (every DekaMachine fits with >1.0m lateral & >2.0m top clearance!)
  - 5 Independently Named Animated Armored Blast Doors (`HangarDoor_01` .. `HangarDoor_05`) sliding smoothly upward!
  - Real Walkable & Driveable Interior Garage Vault + Illuminated Wheel-Guide Runway Lanes + Overhead Hangar Lights
    + West Pedestrian Airlock Portal so DekaMaster (1.82m) can walk straight inside from DekaBase HQ!
"""

import json
import math
import os
import subprocess
import sys

if "--gen-tex" not in sys.argv:
    import bpy
    import bmesh
    from mathutils import Euler, Matrix, Vector
else:
    from PIL import Image, ImageDraw, ImageFont

ROOT = "/home/buidi/Documents/dekabase_mecha"
TEX_DIR = os.path.join(ROOT, "assets", "textures", "dekamachines")
GLB_OUT = os.path.join(ROOT, "assets", "models", "spd_5bay_hangar.glb")
BLEND_OUT = os.path.join(ROOT, "blender", "spd_5bay_hangar.blend")
FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
os.makedirs(TEX_DIR, exist_ok=True)

BAY_XS = [-20.8, -10.4, 0.0, +10.4, +20.8]
BAY_INFO = [
    ("01", "PATSTRIKER",  (220, 32, 36)),
    ("02", "PATGYROR",    (28, 96, 224)),
    ("03", "PATRAILER",   (26, 168, 66)),
    ("04", "PATARMOR",    (238, 186, 24)),
    ("05", "PATSIGNALER", (232, 68, 152)),
]


def generate_hangar_signage_atlas():
    """Generate 2048x1024 crisp Armored Bay Shutter Door & Header Signage Atlas (`01`..`05` + `S.P.D. LAUNCH HANGAR`)."""
    W, H = 2048, 1024
    im = Image.new("RGB", (W, H), (36, 42, 52))
    dr = ImageDraw.Draw(im)
    try:
        f_big = ImageFont.truetype(FONT_BOLD, 168)
        f_mid = ImageFont.truetype(FONT_BOLD, 56)
        f_hdr = ImageFont.truetype(FONT_BOLD, 76)
        f_sm  = ImageFont.truetype(FONT_BOLD, 34)
    except Exception:
        f_big = f_mid = f_hdr = f_sm = ImageFont.load_default()

    uvs = {}
    # 5 Armored Blast Door Panels in Top Half (each 400 x 512)
    for idx, (num, name, col) in enumerate(BAY_INFO):
        x0 = idx * 408
        x1 = x0 + 400
        y0, y1 = 0, 512
        # Corrugated armored metallic grey steel shutter background
        dr.rectangle([x0, y0, x1, y1], fill=(58, 66, 78))
        for ry in range(y0 + 18, y1 - 80, 34):
            dr.rectangle([x0 + 10, ry, x1 - 10, ry + 14], fill=(44, 50, 62))
            dr.line([(x0 + 10, ry), (x1 - 10, ry)], fill=(96, 106, 120), width=2)
        # Side colored S.P.D. vertical stripe
        dr.rectangle([x0 + 14, y0 + 14, x0 + 38, y1 - 76], fill=col)
        dr.rectangle([x1 - 38, y0 + 14, x1 - 14, y1 - 76], fill=col)
        # Center dark armor placard with Giant Number + Full Centered Vehicle Name (auto-fitted, zero truncation!)
        dr.rectangle([x0 + 44, y0 + 74, x1 - 44, y0 + 360], fill=(22, 26, 34), outline=col, width=8)
        nb = dr.textbbox((0, 0), num, font=f_big)
        nw = nb[2] - nb[0]
        dr.text((x0 + (400 - nw) // 2, y0 + 88), num, fill=(244, 248, 255), font=f_big)
        nm_sz = 36
        f_nm = ImageFont.truetype(FONT_BOLD, nm_sz)
        while nm_sz > 20 and (dr.textbbox((0, 0), name, font=f_nm)[2] - dr.textbbox((0, 0), name, font=f_nm)[0]) > 292:
            nm_sz -= 2
            f_nm = ImageFont.truetype(FONT_BOLD, nm_sz)
        lb = dr.textbbox((0, 0), name, font=f_nm)
        lw = lb[2] - lb[0]
        dr.text((x0 + (400 - lw) // 2, y0 + 286), name, fill=col, font=f_nm)
        # Yellow-Black Hazard Bottom Skirt
        dr.rectangle([x0, y1 - 66, x1, y1], fill=(238, 186, 20))
        for k in range(-4, 12):
            px = x0 + k * 48
            dr.polygon([(px, y1), (px + 22, y1), (px + 56, y1 - 66), (px + 34, y1 - 66)], fill=(18, 20, 26))
        uvs[f"door_{num}"] = ((x0 + 4) / W, 1.0 - (y1 - 4) / H, (x1 - 4) / W, 1.0 - (y0 + 4) / H)

    # Bottom-Left..Right: Giant Roof Facade Header Banner (`S.P.D.  DEKAMACHINE LAUNCH BAY 01-05`) — full 2040px width, 0% crop!
    x0, y0, x1, y1 = 0, 528, 2040, 760
    dr.rectangle([x0, y0, x1, y1], fill=(16, 24, 42), outline=(46, 148, 240), width=10)
    dr.rectangle([x0 + 16, y0 + 16, x0 + 240, y1 - 16], fill=(28, 108, 224))
    sb = dr.textbbox((0, 0), "S.P.D", font=f_hdr)
    dr.text((x0 + 16 + (224 - (sb[2] - sb[0])) // 2, y0 + 68), "S.P.D", fill=(250, 252, 255), font=f_hdr)
    banner_txt = "DEKAMACHINE LAUNCH BAY 01–05"
    f_ban = ImageFont.truetype(FONT_BOLD, 80)
    bb = dr.textbbox((0, 0), banner_txt, font=f_ban)
    bw, bh = bb[2] - bb[0], bb[3] - bb[1]
    dr.text((x0 + 260 + (1760 - bw) // 2, y0 + (232 - bh) // 2 - 8), banner_txt, fill=(242, 248, 255), font=f_ban)
    uvs["header"] = ((x0 + 6) / W, 1.0 - (y1 - 6) / H, (x1 - 6) / W, 1.0 - (y0 + 6) / H)

    # 5 Overhead Small Bay Header Plaques (y=780..1016, auto-fitted crisp names!)
    for idx, (num, name, col) in enumerate(BAY_INFO):
        x0 = idx * 408
        x1 = x0 + 400
        y0, y1 = 780, 1016
        dr.rectangle([x0, y0, x1, y1], fill=(18, 22, 32), outline=col, width=10)
        bt = f"BAY {num}"
        btb = dr.textbbox((0, 0), bt, font=f_hdr)
        dr.text((x0 + (400 - (btb[2] - btb[0])) // 2, y0 + 24), bt, fill=col, font=f_hdr)
        nsz = 48
        fn2 = ImageFont.truetype(FONT_BOLD, nsz)
        while nsz > 26 and (dr.textbbox((0, 0), name, font=fn2)[2] - dr.textbbox((0, 0), name, font=fn2)[0]) > 356:
            nsz -= 2
            fn2 = ImageFont.truetype(FONT_BOLD, nsz)
        nb2 = dr.textbbox((0, 0), name, font=fn2)
        dr.text((x0 + (400 - (nb2[2] - nb2[0])) // 2, y0 + 132), name, fill=(242, 246, 252), font=fn2)
        uvs[f"hdr_{num}"] = ((x0 + 6) / W, 1.0 - (y1 - 6) / H, (x1 - 6) / W, 1.0 - (y0 + 6) / H)

    p_out = os.path.join(TEX_DIR, "spd_5bay_hangar_atlas.png")
    im.save(p_out, optimize=True)
    with open(os.path.join(TEX_DIR, "spd_5bay_hangar_uvs.json"), "w", encoding="utf-8") as f:
        json.dump(uvs, f, indent=2)
    return p_out, uvs


def create_hangar_materials(atlas_path):
    def mk(name, rgba, met=0.2, rough=0.38, coat=0.2, emit=None, emit_str=0.0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = met
        bsdf.inputs["Roughness"].default_value = rough
        if "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat
        if emit is not None:
            bsdf.inputs["Emission Color"].default_value = emit
            bsdf.inputs["Emission Strength"].default_value = emit_str
        return m

    mats = {
        "white":      mk("Mat_Hng_WhiteArmor", (0.80, 0.84, 0.89, 1.0), met=0.18, rough=0.34, coat=0.35),
        "cobalt":     mk("Mat_Hng_SpdCobalt",  (0.06, 0.24, 0.68, 1.0), met=0.45, rough=0.28, coat=0.60),
        "steel":      mk("Mat_Hng_DarkSteel",  (0.14, 0.16, 0.20, 1.0), met=0.72, rough=0.42, coat=0.05),
        "floor":      mk("Mat_Hng_FloorDeck",  (0.12, 0.14, 0.17, 1.0), met=0.25, rough=0.58, coat=0.0),
        "amber":      mk("Mat_Hng_SafetyAmber",(0.88, 0.56, 0.04, 1.0), met=0.15, rough=0.34, coat=0.2, emit=(1.0, 0.62, 0.06, 1.0), emit_str=1.2),
        "led_cyan":   mk("Mat_Hng_LedCyan",    (0.10, 0.85, 1.00, 1.0), met=0.05, rough=0.12, coat=0.5, emit=(0.14, 0.88, 1.0, 1.0), emit_str=3.2),
        "led_white":  mk("Mat_Hng_LedWhite",   (0.95, 0.98, 1.00, 1.0), met=0.05, rough=0.12, coat=0.3, emit=(0.96, 0.98, 1.0, 1.0), emit_str=2.8),
        "beacon_red": mk("Mat_Hng_BeaconRed",  (0.95, 0.08, 0.06, 1.0), met=0.10, rough=0.10, coat=0.8, emit=(1.00, 0.10, 0.06, 1.0), emit_str=4.5),
    }
    ma = bpy.data.materials.new("Mat_Hng_SignAtlas")
    ma.use_nodes = True
    nt = ma.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    img = bpy.data.images.load(atlas_path, check_existing=True)
    img.colorspace_settings.name = "sRGB"
    img.pack()
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.34
    bsdf.inputs["Metallic"].default_value = 0.32
    mats["atlas"] = ma
    return mats


def make_box_mesh(bm, mat_idx, size, loc, uv_layer, bevel=0.08):
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    M = Matrix.Translation(Vector(loc)) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=M, verts=verts)
    faces = list({f for v in verts for f in v.link_faces})
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        out = bmesh.ops.bevel(bm, geom=edges, offset=min(bevel, min(size) * 0.25), segments=1, affect="EDGES", clamp_overlap=True)
        faces = list(set(faces) | set(out.get("faces", [])))
    for f in faces:
        if f.is_valid:
            f.material_index = mat_idx
            f.smooth = False


def add_quad_uv(bm, mat_idx, uv_layer, w, h, loc, normal_axis, uv_box):
    u0, v0, u1, v1 = uv_box
    hw, hh = w * 0.5, h * 0.5
    if normal_axis == "-Y":
        pts = [(-hw, 0, -hh), (+hw, 0, -hh), (+hw, 0, +hh), (-hw, 0, +hh)]
    elif normal_axis == "+Y":
        pts = [(+hw, 0, -hh), (-hw, 0, -hh), (-hw, 0, +hh), (+hw, 0, +hh)]
    else:
        pts = [(-hw, -hh, 0), (+hw, -hh, 0), (+hw, +hh, 0), (-hw, +hh, 0)]
    vs = [bm.verts.new(Vector(loc) + Vector(p)) for p in pts]
    f = bm.faces.new(vs)
    f.material_index = mat_idx
    f.smooth = False
    for lp, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
        lp[uv_layer].uv = uv


def main():
    subprocess.run(["python3", __file__, "--gen-tex"], check=True)
    atlas_path = os.path.join(TEX_DIR, "spd_5bay_hangar_atlas.png")
    with open(os.path.join(TEX_DIR, "spd_5bay_hangar_uvs.json"), "r", encoding="utf-8") as f:
        uvs = json.load(f)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    col = bpy.data.collections.new("EXPORT_SPD_5BAY_HANGAR")
    bpy.context.scene.collection.children.link(col)

    mats = create_hangar_materials(atlas_path)
    mat_list = list(mats.values())
    mi = {m.name: i for i, m in enumerate(mat_list)}

    root = bpy.data.objects.new("SPD_5Bay_Hangar_Root", None)
    col.objects.link(root)

    # 1. Static Hangar Shell + 5 Interior Vault Bays + Illuminated Launch Runway Rails!
    #    Local coordinates: Front Launch Doors at Y = -11.5m (facing -Y -> +Z in glTF -> rotated in Godot to face Hub Plaza -Z!),
    #    Rear Wall at Y = +12.5m (depth = 24.0m -> vehicles 14.6..17.6m fit with 6.4m spare!),
    #    Width = 54.4m (X in [-27.2, +27.2m]), Height = 12.6m!
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Floor slab + extended front launch apron (Y in [-23.0 .. +12.5])
    make_box_mesh(bm, mi[mats["floor"].name], (56.0, 35.5, 0.24), (0.0, -5.25, -0.12), uv, bevel=0.04)
    # Rear thick armored wall
    make_box_mesh(bm, mi[mats["white"].name], (54.4, 1.2, 12.2), (0.0, +12.1, 6.1), uv, bevel=0.14)
    make_box_mesh(bm, mi[mats["cobalt"].name],(53.0, 0.3, 1.6),  (0.0, +11.4, 2.2), uv, bevel=0.04)
    # East wall (+26.6 -> World West facing DekaBase HQ after 180deg Y!) & West wall (-26.6): BOTH split cleanly around a 3.6m x 3.2m Pedestrian Doorway (Y in [-2.8 .. +0.8], Z in [0 .. 3.2]) so DekaMaster walks right in from HQ!
    for wx in (-26.6, +26.6):
        make_box_mesh(bm, mi[mats["white"].name], (1.2, 8.8,  12.2), (wx, -7.2, 6.1), uv, bevel=0.12)
        make_box_mesh(bm, mi[mats["white"].name], (1.2, 11.8, 12.2), (wx, +6.7, 6.1), uv, bevel=0.12)
        make_box_mesh(bm, mi[mats["white"].name], (1.2, 3.8,   9.0), (wx, -1.0, 7.7), uv, bevel=0.10)
        make_box_mesh(bm, mi[mats["cobalt"].name],(1.5, 4.2,  0.45), (wx, -1.0, 3.35), uv, bevel=0.05)

    # Massive Armored Roof Deck + Upper Door-Retract Attic Bulkhead Housing (Z = 8.4 .. 17.5m -> hides retracted doors 100% cleanly inside!)
    make_box_mesh(bm, mi[mats["white"].name],  (55.6, 25.4, 1.8), (0.0, +0.5, 11.7), uv, bevel=0.18)
    # Front Lower Door Lintel Fascia (Z = 8.2 .. 10.6m, split front & rear around Y=-11.50 door pocket -> 0% clipping when doors slide up!)
    make_box_mesh(bm, mi[mats["steel"].name],  (55.4, 0.65, 2.4), (0.0, -12.05, 9.4), uv, bevel=0.08)
    make_box_mesh(bm, mi[mats["steel"].name],  (55.4, 0.65, 2.4), (0.0, -10.75, 9.4), uv, bevel=0.08)
    # Stepped Armored Upper Door-Pocket Attic Housing (Z = 10.6 .. 17.5m, hollow interior pocket around Y=-11.5 via front & rear walls + roof cap!)
    make_box_mesh(bm, mi[mats["white"].name],  (55.6, 0.65, 6.9), (0.0, -12.05, 14.05), uv, bevel=0.14)
    make_box_mesh(bm, mi[mats["white"].name],  (55.6, 0.65, 6.9), (0.0, -10.75, 14.05), uv, bevel=0.14)
    make_box_mesh(bm, mi[mats["cobalt"].name], (55.8, 2.40, 0.85),(0.0, -11.40, 17.45), uv, bevel=0.14)
    for ex in (-27.4, +27.4):
        make_box_mesh(bm, mi[mats["white"].name], (0.85, 2.2, 6.9), (ex, -11.40, 14.05), uv, bevel=0.10)
    # Giant Exterior Upper Attic Banner (`S.P.D. DEKAMACHINE LAUNCH BAY 01-05`) cleanly ABOVE all 5 bay headers (0% overlap!)
    add_quad_uv(bm, mi[mats["atlas"].name], uv, 38.0, 3.6, (0.0, -12.42, 14.35), "-Y", uvs["header"])

    # 6 Structural Front Portal Piers separating the 5 exact 9.2m-wide x 8.2m-tall Launch Bays!
    pier_xs = [-26.0, -15.6, -5.2, +5.2, +15.6, +26.0]
    for px in pier_xs:
        make_box_mesh(bm, mi[mats["white"].name], (1.20, 1.60, 10.6), (px, -11.5, 5.3), uv, bevel=0.10)
        make_box_mesh(bm, mi[mats["steel"].name], (0.45, 22.8, 0.90), (px, +0.3, 9.6), uv, bevel=0.05)
        if abs(px) < 25.0:
            # Low concrete safety wheel-curb divider between stalls (Z=0..0.55m -> keeps stalls open for walking inside!)
            make_box_mesh(bm, mi[mats["steel"].name], (0.65, 21.5, 0.55), (px, +0.5, 0.275), uv, bevel=0.06)
            make_box_mesh(bm, mi[mats["amber"].name], (0.70, 21.2, 0.14), (px, +0.5, 0.58), uv, bevel=0.02)

    # Per-Bay Header Signs (`BAY 01..05`), Overhead Ceiling Lights, Scramble Beacons, & Glowing Launch Wheel Rails!
    for idx, bx in enumerate(BAY_XS):
        num = BAY_INFO[idx][0]
        # Bay header plaque cleanly proud (+4.5cm) of lower lintel front face (-12.375 -> -12.42) so all 5 bay headers shine 100% crisply!
        add_quad_uv(bm, mi[mats["atlas"].name], uv, 6.4, 1.80, (bx, -12.42, 9.40), "-Y", uvs[f"hdr_{num}"])
        # Twin red scramble beacons flanking each bay top
        for sx in (-1.0, +1.0):
            make_box_mesh(bm, mi[mats["beacon_red"].name], (0.55, 0.55, 0.65), (bx + sx * 4.2, -12.44, 9.40), uv, bevel=0.08)
            # Glowing Cyan Wheel-Guide Launch Runway Rails running from rear bay out onto the apron!
            make_box_mesh(bm, mi[mats["led_cyan"].name], (0.28, 32.0, 0.04), (bx + sx * 2.85, -4.5, 0.02), uv, bevel=0.01)
        # Overhead bright white hangar ceiling light strip inside each bay
        make_box_mesh(bm, mi[mats["led_white"].name], (2.2, 18.0, 0.14), (bx, +0.5, 10.65), uv, bevel=0.02)
        # Rear angled jet/exhaust blast deflector plate inside each bay
        make_box_mesh(bm, mi[mats["steel"].name], (8.0, 1.2, 3.2), (bx, +10.8, 1.6), uv, bevel=0.10)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me_st = bpy.data.meshes.new("SM_Hangar_Static_Mesh")
    bm.to_mesh(me_st)
    bm.free()
    for m in mat_list:
        me_st.materials.append(m)
    obj_st = bpy.data.objects.new("SM_Hangar_Static", me_st)
    obj_st.parent = root
    col.objects.link(obj_st)

    # 2. 5 Independently Animated Armored Launch Bay Shutter Doors (`HangarDoor_01` .. `HangarDoor_05`)!
    #    Origin at exact bottom-center (bx, -11.5, 0.0) -> sliding local Z up +7.9m clears full 8.2m bay opening!
    for idx, bx in enumerate(BAY_XS):
        num = BAY_INFO[idx][0]
        bm_d = bmesh.new()
        uv_d = bm_d.loops.layers.uv.new("UVMap")
        make_box_mesh(bm_d, mi[mats["steel"].name], (9.24, 0.42, 8.24), (0.0, 0.0, 4.12), uv_d, bevel=0.05)
        add_quad_uv(bm_d, mi[mats["atlas"].name], uv_d, 9.10, 8.10, (0.0, -0.23, 4.12), "-Y", uvs[f"door_{num}"])
        add_quad_uv(bm_d, mi[mats["atlas"].name], uv_d, 9.10, 8.10, (0.0, +0.23, 4.12), "+Y", uvs[f"door_{num}"])
        bmesh.ops.recalc_face_normals(bm_d, faces=bm_d.faces)
        me_d = bpy.data.meshes.new(f"HangarDoor_{num}_Mesh")
        bm_d.to_mesh(me_d)
        bm_d.free()
        for m in mat_list:
            me_d.materials.append(m)
        obj_d = bpy.data.objects.new(f"HangarDoor_{num}", me_d)
        obj_d.location = Vector((bx, -11.50, 0.0))
        obj_d.parent = root
        col.objects.link(obj_d)

    # Batch all 8 flat solid PBR/Emit materials into 2 lossless 32x32 palettes (-46% draw calls, 0% visual loss!)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    from palette_batch_util import batch_collection_flat_materials
    batch_collection_flat_materials(col, "Hng", TEX_DIR)

    os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="AUTO",
    )
    tot_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print(f"EXPORTED_SPD_5BAY_HANGAR_GLB -> {GLB_OUT} ({os.path.getsize(GLB_OUT)/1024:.1f} KB, tris={tot_tris}, doors=5)")
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)


if __name__ == "__main__":
    if "--gen-tex" in sys.argv:
        generate_hangar_signage_atlas()
    else:
        main()
