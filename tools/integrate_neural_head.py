#!/usr/bin/env python3
"""Hybrid Neural-3D + 2K Analytical UV PBR Bake + Raycast-Seated Optics Head Fusion for DekaBase Robo.

Upgrades the Anubian Dog Police Head inside `blender/dekabase_master.blend` to film/Bandai museum fidelity:
1. Imports NVIDIA A10G ZeroGPU `tencent/Hunyuan3D-2` sculpted organic head (`anubian_head_hy2.glb`, 1.14M faces).
2. Normalizes to `[-1..1]`, trims rear deck nubs, cleanly bisects opaque neural siren cylinders (`|x| = 0.545`),
   mirror-symmetrizes `-X -> +X` for exact Bandai factory symmetry, decimates to ~28,000 smooth triangles,
   and applies gentle surface polishing (`SMOOTH`) to turn clay ripples into glossy injection-molded ABS.
3. Smart-UV unwraps & runs a 2-second Cycles CUDA 2048x2048 Object Position + Normal Bake (`margin=12 EXTEND`)
   followed by vectorized NumPy SDF factory paint masking -> ZERO jagged polygon boundaries!
   - Pearl White ceramic helmet, white canine cheeks, rear ear blades & lower jaw housing
   - Razor-sharp Gloss-Black canine hood, diagonal ear front split (`y < -0.16 + 0.50*z`), & circular siren collar
   - 4 signature black canine cheek cutouts (`▼ ▲ ▼ |`) + crisp panel seams (`merc_b_15.jpg`)
   - Sleek flush glowing 24K amber-gold canine brow eyes (zero protruding horns!)
   - Deep glossy dark ruby-orange curved Bandai chevron visor + brushed metallic silver lower rim & SWAT chin
   - Gleaming 24K metallic gold 3-toe jaw paws strictly masked onto the sculpted toes (zero cheek bleed!)
   - Packs glTF-native `BaseColor` + `ORM (Roughness/Metallic)` + `Emission` 2048x2048 PNGs into `.blend` & `.glb`.
4. Raycast-seats razor-sharp physical Blender hard-surface optics & decals dead-flush onto the sculpted shell:
   - 2-layer translucent ruby-vermilion fluted Patolamp sirens + Chrome flanges + Gloss-Black collar rings
   - Resized arched Chrome/Black `POLICE` forehead shield hugging the curved snout nose
   - Hard-surface white/silver SWAT Boom Mic on the left chin (`+X`, exact `merc_b_15.jpg` detail)
   - Crisp italic 3D `S.P.D` decals raycast-aligned flush onto both sloped white outer ear flanks
5. Parents everything rigidly to `Bone_Robo_Head` at exact 1:1 metric scale (`Z_top ~ 89.6m`).
"""

import math
import os
import sys
import numpy as np
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, "/home/buidi/Documents/dekabase_mecha/tools")
import blender_mecha_lib as lib
import build_dekabase_part1_rig_torso as p1

ROOT = "/home/buidi/Documents/dekabase_mecha"
BLEND = os.path.join(ROOT, "blender", "dekabase_master.blend")
NEURAL_HEAD_GLB = os.path.join(ROOT, "assets", "neural_parts", "anubian_head_hy2.glb")
TEX_DIR = os.path.join(ROOT, "assets", "textures")
os.makedirs(TEX_DIR, exist_ok=True)

ALBEDO_PNG = os.path.join(TEX_DIR, "anubian_head_albedo.png")
ORM_PNG    = os.path.join(TEX_DIR, "anubian_head_orm.png")
EMIT_PNG   = os.path.join(TEX_DIR, "anubian_head_emit.png")

TEX_RES = 2048

# Calibrated world alignment onto deepened Torso Roof Deck (Z_deck = 77.2..77.9m, Ear tips ~ 89.6m)
HEAD_SCALE = 9.05
HEAD_ORIGIN = Vector((0.0, 2.55, 83.45))


def to_world(xn, yn, zn):
    return (
        HEAD_ORIGIN.x + xn * HEAD_SCALE,
        HEAD_ORIGIN.y + yn * HEAD_SCALE,
        HEAD_ORIGIN.z + zn * HEAD_SCALE,
    )


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def bake_3d_pass(obj, mode: str, res: int = TEX_RES) -> np.ndarray:
    """Bake object-space Position or Normal (remapped [-1..1] -> [0..1]) via 1-sample Cycles CUDA EMIT bake."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    cp = bpy.context.preferences.addons["cycles"].preferences
    cp.compute_device_type = "CUDA"
    cp.get_devices()
    for d in cp.devices:
        d.use = (d.type == "CUDA")
    scene.cycles.device = "GPU"
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False

    img_name = f"_TmpBake_{mode}"
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name], do_unlink=True)
    img = bpy.data.images.new(img_name, width=res, height=res, alpha=True, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"

    mat_name = f"_TmpMatBake_{mode}"
    if mat_name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[mat_name], do_unlink=True)
    mat = bpy.data.materials.new(mat_name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    vscale = nt.nodes.new("ShaderNodeVectorMath")
    vscale.operation = "SCALE"
    vscale.inputs["Scale"].default_value = 0.5
    vadd = nt.nodes.new("ShaderNodeVectorMath")
    vadd.operation = "ADD"
    vadd.inputs[1].default_value = (0.5, 0.5, 0.5)

    if mode == "POS":
        tc = nt.nodes.new("ShaderNodeTexCoord")
        nt.links.new(tc.outputs["Object"], vscale.inputs[0])
    else:
        geom = nt.nodes.new("ShaderNodeNewGeometry")
        nt.links.new(geom.outputs["Normal"], vscale.inputs[0])

    nt.links.new(vscale.outputs["Vector"], vadd.inputs[0])
    nt.links.new(vadd.outputs["Vector"], emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])

    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = img
    nt.nodes.active = tex_node

    obj.data.materials.clear()
    obj.data.materials.append(mat)

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    bpy.ops.object.bake(
        type="EMIT",
        margin=14,
        margin_type="EXTEND",
        use_clear=True,
    )

    arr = np.empty(res * res * 4, dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((res, res, 4))
    vec = arr[:, :, :3] * 2.0 - 1.0
    alpha = arr[:, :, 3]

    bpy.data.materials.remove(mat, do_unlink=True)
    bpy.data.images.remove(img, do_unlink=True)
    return vec, alpha


def save_rgba_png(path: str, rgb: np.ndarray, is_srgb: bool = True):
    """Save float32 (H, W, 3) linear array to 8-bit PNG via Blender image API (zero PIL dependency)."""
    h, w, _ = rgb.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    tmp_name = f"_SaveTmp_{os.path.basename(path)}"
    if tmp_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[tmp_name], do_unlink=True)
    im = bpy.data.images.new(tmp_name, width=w, height=h, alpha=False, float_buffer=False)
    im.colorspace_settings.name = "sRGB" if is_srgb else "Non-Color"
    # Note: Blender Image.pixels stores linear floats for sRGB images when saving PNG!
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im, do_unlink=True)


def paint_head_textures_2k(pos: np.ndarray, nrm: np.ndarray, alpha: np.ndarray):
    """Vectorized 2048x2048 factory-masked Tokusatsu PBR texture synthesis in normalized [-1..1] head space."""
    x = pos[:, :, 0]
    y = pos[:, :, 1]
    z = pos[:, :, 2]
    ax = np.abs(x)
    nx = nrm[:, :, 0]
    ny = nrm[:, :, 1]
    nz = nrm[:, :, 2]

    h, w = x.shape
    # Base Layer: Pearl Ceramic White Armor (matches Mat_Anubicium_White)
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    albedo[:, :] = (0.89, 0.91, 0.94)
    rough = np.full((h, w), 0.22, dtype=np.float32)
    metal = np.full((h, w), 0.10, dtype=np.float32)
    emit  = np.zeros((h, w, 3), dtype=np.float32)

    def blend(mask, col, r=None, m=None, e=None):
        msk = np.clip(mask, 0.0, 1.0).astype(np.float32)
        msk3 = msk[:, :, None]
        albedo[:] = albedo * (1.0 - msk3) + np.array(col, dtype=np.float32) * msk3
        if r is not None:
            rough[:] = rough * (1.0 - msk) + r * msk
        if m is not None:
            metal[:] = metal * (1.0 - msk) + m * msk
        if e is not None:
            emit[:] = emit * (1.0 - msk3) + np.array(e, dtype=np.float32) * msk3

    COL_BLACK  = (0.008, 0.010, 0.015)
    COL_DARK   = (0.045, 0.052, 0.068)
    COL_SILVER = (0.72,  0.76,  0.82)
    COL_GOLD   = (0.95,  0.56,  0.018)
    COL_VISOR  = (0.46,  0.036, 0.004)
    COL_VEMIT  = (0.72,  0.058, 0.004)
    COL_EYECOL = (1.00,  0.70,  0.025)
    COL_EYEEM  = (1.00,  0.64,  0.020)

    # 1. Lower neck turntable underside -> Gloss Black
    m_neck = smoothstep(-0.525, -0.545, z)
    blend(m_neck, COL_BLACK, r=0.20, m=0.14)

    # 2. Gloss-Black Upper Canine Hood & Sweeping Diagonal Front Ear Blades (razor-sharp Bandai masking!)
    # Preserves the white curved eyebrow arch wrapping cleanly over the snout POLICE shield (y < -0.58)
    z_hood = 0.172 + 0.042 * np.clip((-y - 0.52) / 0.22, 0.0, 1.0)
    # Clean diagonal split along tall ears: front ~45% Gloss Black, rear ~55% gleaming Pearl White (merc_b_15.jpg!)
    y_ear_split = -0.145 + 0.48 * z
    m_hood_ear = smoothstep(z_hood - 0.004, z_hood + 0.004, z) * smoothstep(y_ear_split + 0.005, y_ear_split - 0.005, y)
    # Also keep inner central top brow crest glossy black back to y=0.06
    m_crest = smoothstep(0.22, 0.23, z) * smoothstep(0.18, 0.16, ax) * smoothstep(0.08, 0.05, y)
    m_black_top = np.maximum(m_hood_ear, m_crest)
    blend(m_black_top, COL_BLACK, r=0.14, m=0.16)

    # 2b. Subtle gunmetal horizontal gill ribs inside the front ear blade recesses (merc_b_15.jpg!)
    m_ear_front = smoothstep(0.28, 0.30, z) * smoothstep(0.62, 0.60, z) * smoothstep(0.14, 0.17, ax) * smoothstep(0.36, 0.33, ax) * smoothstep(-0.20, -0.45, ny)
    rib_wave = np.clip((np.sin((z - 0.30) * (2.0 * math.pi / 0.068)) - 0.65) * 4.5, 0.0, 1.0)
    blend(m_ear_front * rib_wave, (0.14, 0.16, 0.20), r=0.26, m=0.65)

    # 3. Circular Gloss-Black Siren Mounting Collar behind the Chrome Flange (clean circle, ZERO jagged triangles!)
    dist_siren = np.hypot(y - 0.012, z - (-0.326))
    m_siren_collar = smoothstep(0.34, 0.37, ax) * smoothstep(0.335, 0.315, dist_siren)
    blend(m_siren_collar, COL_BLACK, r=0.16, m=0.16)

    # 4. Crisp Black Visor Cavity Frame & Under-Snout Shadow Overhang
    m_visor_cav = (
        smoothstep(0.34, 0.32, ax)
        * smoothstep(-0.30, -0.34, y)
        * smoothstep(-0.355, -0.335, z)
        * smoothstep(-0.072, -0.092, z)
    )
    blend(m_visor_cav, COL_BLACK, r=0.15, m=0.16)

    # 5. Deep Glossy Dark Ruby-Orange Bandai Optical Visor (curved chevron, flush inside sculpted cavity!)
    z_vtop = -0.142 - 0.048 * np.exp(-((ax / 0.085) ** 2))
    z_vbot = -0.292 - 0.024 * np.exp(-((ax / 0.140) ** 2))
    m_visor = (
        smoothstep(0.290, 0.272, ax)
        * smoothstep(-0.445, -0.475, y)
        * smoothstep(-0.08, -0.28, ny)
        * smoothstep(z_vbot - 0.005, z_vbot + 0.005, z)
        * smoothstep(z_vtop + 0.005, z_vtop - 0.005, z)
    )
    blend(m_visor, COL_VISOR, r=0.04, m=0.28, e=COL_VEMIT)

    # 5b. Crisp Metallic Silver Lower Visor Cheek Rim (right under the ruby chevron visor!)
    m_vrim = (
        smoothstep(0.285, 0.268, ax)
        * smoothstep(-0.43, -0.46, y)
        * smoothstep(z_vbot - 0.036, z_vbot - 0.028, z)
        * smoothstep(z_vbot + 0.002, z_vbot - 0.004, z)
    )
    blend(m_vrim, COL_SILVER, r=0.18, m=0.88, e=(0.0, 0.0, 0.0))

    # 6. Brushed Metallic Silver SWAT Chin / Mouth Guard (strictly central jaw bay)
    m_chin = (
        smoothstep(0.148, 0.134, ax)
        * smoothstep(-0.32, -0.36, y)
        * smoothstep(-0.525, -0.505, z)
        * smoothstep(-0.312, -0.328, z)
    )
    blend(m_chin, COL_SILVER, r=0.20, m=0.88, e=(0.0, 0.0, 0.0))

    # 7. Twin Gleaming 24K Metallic Gold 3-Toe Jaw Paws (strictly on the sculpted front paw toes!)
    m_gold_paw = (
        smoothstep(0.140, 0.155, ax)
        * smoothstep(0.355, 0.335, ax)
        * smoothstep(-0.455, -0.485, y)
        * smoothstep(-0.535, -0.515, z)
        * smoothstep(-0.375, -0.392, z)
    )
    blend(m_gold_paw, COL_GOLD, r=0.14, m=0.92, e=(0.0, 0.0, 0.0))
    # Subtle dark crevices separating the 3 golden paw claws (merc_b_15.jpg!)
    toe_sep = np.maximum(
        np.exp(-(((ax - 0.210) / 0.0065) ** 2)),
        np.exp(-(((ax - 0.275) / 0.0065) ** 2)),
    )
    blend(m_gold_paw * toe_sep * 0.85, COL_DARK, r=0.35, m=0.60)

    # 8. Sleek Flush Glowing 24K Amber-Gold Canine Brow Eyes (hugging the slanted black canine brow!)
    # Smooth tapered almond SDF in (y, z) on the forward-slanted brow wall (0.14 < ax < 0.34)
    y_e = (y - (-0.365)) / 0.115
    z_center_eye = 0.220 + 0.14 * (y - (-0.38))
    half_h_eye = 0.026 * np.sqrt(np.clip(1.0 - y_e * y_e, 0.0, 1.0))
    eye_dist = np.abs(z - z_center_eye) - half_h_eye
    m_dog_eye = (
        smoothstep(0.004, -0.004, eye_dist)
        * smoothstep(0.125, 0.150, ax)
        * smoothstep(0.355, 0.330, ax)
        * smoothstep(-0.22, -0.25, y)
        * smoothstep(-0.51, -0.47, y)
        * smoothstep(-0.15, -0.40, ny)
    )
    blend(m_dog_eye, COL_EYECOL, r=0.06, m=0.45, e=COL_EYEEM)

    # 9. Signature White Cheek Cutouts: 3 Alternating Black Triangles (▼ ▲ ▼) + Vertical Nose Slit (|) (merc_b_15.jpg!)
    cheek_gate = (
        smoothstep(0.22, 0.26, ax)
        * smoothstep(0.32, 0.55, np.abs(nx))
        * smoothstep(-0.020, 0.000, z)
        * smoothstep(0.150, 0.135, z)
    )
    z0_t, z1_t = 0.012, 0.082
    t_norm = (z - z0_t) / (z1_t - z0_t)  # 0 at bottom, 1 at top

    def tri_mask(y_center, half_w, point_down=True):
        w_at_z = half_w * (t_norm if point_down else (1.0 - t_norm))
        in_z = smoothstep(z0_t - 0.003, z0_t + 0.003, z) * smoothstep(z1_t + 0.003, z1_t - 0.003, z)
        in_y = smoothstep(w_at_z + 0.0035, w_at_z - 0.0035, np.abs(y - y_center))
        return in_z * in_y

    # From rear to nose along the white cheek: ▼ (rear), ▲ (mid), ▼ (front), | (slit beside shield)
    m_tri1 = tri_mask(-0.225, 0.036, point_down=True)
    m_tri2 = tri_mask(-0.310, 0.035, point_down=False)
    m_tri3 = tri_mask(-0.395, 0.036, point_down=True)
    m_slit = (
        smoothstep(0.014, 0.010, np.abs(y - (-0.480)))
        * smoothstep(z0_t - 0.004, z0_t + 0.003, z)
        * smoothstep(z1_t + 0.004, z1_t - 0.003, z)
    )
    m_cheek_vents = cheek_gate * np.maximum.reduce([m_tri1, m_tri2, m_tri3, m_slit])
    blend(m_cheek_vents, COL_BLACK, r=0.22, m=0.20, e=(0.0, 0.0, 0.0))

    # 9b. Crisp thin black mechanical panel seam below white cheek band & along brow step
    m_brow_seam = smoothstep(0.008, 0.003, np.abs(z - z_hood)) * smoothstep(y_ear_split + 0.02, y_ear_split - 0.02, y)
    blend(m_brow_seam * 0.85, COL_DARK, r=0.30, m=0.25)

    # 10. Rear Nape Dark Mechanical Vent
    m_rear_vent = (
        smoothstep(0.22, 0.19, ax)
        * smoothstep(0.48, 0.52, y)
        * smoothstep(-0.36, -0.33, z)
        * smoothstep(-0.04, -0.07, z)
    )
    blend(m_rear_vent, COL_DARK, r=0.34, m=0.72)

    # Save 3 glTF-native 2048x2048 PBR PNG maps!
    save_rgba_png(ALBEDO_PNG, albedo, is_srgb=True)
    orm = np.stack([np.ones_like(rough), rough, metal], axis=-1)
    save_rgba_png(ORM_PNG, orm, is_srgb=False)
    save_rgba_png(EMIT_PNG, emit, is_srgb=True)
    print(f"PAINTED_2K_TEXTURES: {ALBEDO_PNG}, {ORM_PNG}, {EMIT_PNG}")


def build_baked_head_material():
    """Create glTF 2.0 + Cycles native PBR material wired cleanly to the 2048x2048 packed PNG maps."""
    name = "Mat_Anubian_Head_BakedPBR"
    if name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[name], do_unlink=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (260, 0)
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.52
        bsdf.inputs["Coat Roughness"].default_value = 0.09
    bsdf.inputs["Emission Strength"].default_value = 1.0
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    def load_img(path, cs):
        bname = os.path.basename(path)
        for existing in list(bpy.data.images):
            if existing.name == bname or existing.filepath == path:
                bpy.data.images.remove(existing, do_unlink=True)
        im = bpy.data.images.load(path)
        im.colorspace_settings.name = cs
        im.pack()
        return im

    im_alb  = load_img(ALBEDO_PNG, "sRGB")
    im_orm  = load_img(ORM_PNG, "Non-Color")
    im_emit = load_img(EMIT_PNG, "sRGB")

    t_alb = nt.nodes.new("ShaderNodeTexImage")
    t_alb.image = im_alb
    t_alb.location = (-280, 260)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = im_orm
    t_orm.location = (-280, 0)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (20, 0)
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    t_em = nt.nodes.new("ShaderNodeTexImage")
    t_em.image = im_emit
    t_em.location = (-280, -260)
    nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])

    return mat


def tune_siren_materials_vermilion(mats):
    """Tune translucent Patolamps slightly richer fiery ruby-vermilion matching merc_b_15.jpg."""
    siren = mats["siren"]
    if siren and siren.use_nodes:
        bsdf = next((n for n in siren.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.66, 0.018, 0.002, 1.0)
            bsdf.inputs["Emission Color"].default_value = (0.95, 0.042, 0.003, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 0.12
            for n in siren.node_tree.nodes:
                if n.type == "MIX" and n.data_type == "RGBA":
                    n.inputs["A"].default_value = (0.55, 0.012, 0.001, 1.0)
                    n.inputs["B"].default_value = (0.66, 0.018, 0.002, 1.0)
    core = mats["siren_core"]
    if core and core.use_nodes:
        bsdf = next((n for n in core.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (1.0, 0.08, 0.005, 1.0)
            bsdf.inputs["Emission Color"].default_value = (1.0, 0.075, 0.004, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 3.2


def integrate_neural_head():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    arm_obj = bpy.data.objects["Armature_DekaBase"]
    col_head = bpy.data.collections["Head"]

    mats = {
        "white": bpy.data.materials["Mat_Anubicium_White"],
        "white_alt": bpy.data.materials["Mat_Anubicium_WhitePanel"],
        "black": bpy.data.materials["Mat_Anubicium_Black"],
        "dark": bpy.data.materials["Mat_Anubicium_Dark"],
        "silver": bpy.data.materials["Mat_Anubicium_Silver"],
        "chrome": bpy.data.materials["Mat_Chrome_Hydraulic"],
        "siren": bpy.data.materials["Mat_Siren_Red"],
        "siren_core": bpy.data.materials["Mat_Siren_Core"],
        "gold": bpy.data.materials["Mat_Gold_Metallic"],
        "eyes": bpy.data.materials.get("Mat_Eyes_Glow") or bpy.data.materials["Mat_Siren_Core"],
        "dog_eyes": bpy.data.materials.get("Mat_Dog_Eyes_Gold") or bpy.data.materials["Mat_Gold_Metallic"],
        "spd": bpy.data.materials["Mat_Decal_SPD"],
        "visor": bpy.data.materials.get("Mat_Visor_DarkGlass") or bpy.data.materials["Mat_Anubicium_Black"],
    }
    tune_siren_materials_vermilion(mats)

    # 1. Remove old Head meshes cleanly
    for obj in list(col_head.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me, do_unlink=True)

    # 2. Import Hunyuan3D-2 sculpted head GLB
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=NEURAL_HEAD_GLB)
    imported = [o for o in bpy.data.objects if o not in before]
    mesh_objs = [o for o in imported if o.type == "MESH"]
    for o in imported:
        if o not in mesh_objs:
            bpy.data.objects.remove(o, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    for m in mesh_objs:
        m.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    head_obj = bpy.context.view_layer.objects.active
    head_obj.name = "Head_Anubian_NeuralSculpt"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    lib.link_to_col(head_obj, col_head)

    # 3. Normalize to [-1..1], trim rear deck nubs, bisect side sirens, & mirror-symmetrize (-X -> +X)!
    bm = bmesh.new()
    bm.from_mesh(head_obj.data)
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    center = Vector(((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, (min(zs) + max(zs)) * 0.5))
    norm_s = 2.0 / max(max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs))
    for v in bm.verts:
        v.co = (v.co - center) * norm_s

    # Trim stray lower-rear deck nubs
    stray_verts = [v for v in bm.verts if (v.co.y > 0.32 and v.co.z < -0.28 and abs(v.co.x) > 0.40)]
    if stray_verts:
        bmesh.ops.delete(bm, geom=stray_verts, context="VERTS")

    # Bisect off BOTH opaque neural side siren stubs at |x| = 0.545
    for sgn in (1.0, -1.0):
        geom_all = list(bm.verts) + list(bm.edges) + list(bm.faces)
        bmesh.ops.bisect_plane(
            bm, geom=geom_all, dist=1e-4,
            plane_co=(sgn * 0.545, 0.0, 0.0),
            plane_no=(sgn, 0.0, 0.0),
            clear_outer=True, clear_inner=False,
        )

    # Mirror-symmetrize clean -X half onto +X so ears, brow, cheeks & gold paws are 100.0% factory symmetric!
    geom_all = list(bm.verts) + list(bm.edges) + list(bm.faces)
    bmesh.ops.symmetrize(bm, input=geom_all, direction="-X", dist=1e-4)

    open_edges = [e for e in bm.edges if len(e.link_faces) == 1]
    if open_edges:
        bmesh.ops.holes_fill(bm, edges=open_edges, sides=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(head_obj.data)
    bm.free()
    head_obj.data.update()

    # 4. Decimate cleanly to ~28,000 faces & apply gentle Smooth polish to eliminate clay waviness!
    cur_polys = len(head_obj.data.polygons)
    if cur_polys > 29000:
        dec = head_obj.modifiers.new("Decimate_GameReady", "DECIMATE")
        dec.ratio = 28000.0 / cur_polys
        dec.use_collapse_triangulate = False
        bpy.ops.object.modifier_apply(modifier="Decimate_GameReady")

    sm = head_obj.modifiers.new("Smooth_ABS", "SMOOTH")
    sm.factor = 0.50
    sm.iterations = 5
    bpy.ops.object.modifier_apply(modifier="Smooth_ABS")

    head_obj.data.polygons.foreach_set("use_smooth", [True] * len(head_obj.data.polygons))
    head_obj.data.update()

    # 5. Clean Smart UV Project in normalized space -> Bake 2K Position & Normal -> Paint 2K Factory PBR Maps!
    bpy.ops.object.select_all(action="DESELECT")
    head_obj.select_set(True)
    bpy.context.view_layer.objects.active = head_obj
    if not head_obj.data.uv_layers:
        head_obj.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(58.0), island_margin=0.008, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    pos_map, alpha_map = bake_3d_pass(head_obj, "POS", res=TEX_RES)
    nrm_map, _         = bake_3d_pass(head_obj, "NRM", res=TEX_RES)
    valid = alpha_map > 0.5
    print(f"BAKED_2K_VALID_PIXELS: {int(valid.sum())}/{TEX_RES*TEX_RES} | X=[{pos_map[valid,0].min():.2f}..{pos_map[valid,0].max():.2f}] Y=[{pos_map[valid,1].min():.2f}..{pos_map[valid,1].max():.2f}] Z=[{pos_map[valid,2].min():.2f}..{pos_map[valid,2].max():.2f}]")

    paint_head_textures_2k(pos_map, nrm_map, alpha_map)
    baked_mat = build_baked_head_material()
    head_obj.data.materials.clear()
    head_obj.data.materials.append(baked_mat)

    # 6. Probe exact normalized surface hits via ray_cast BEFORE world scaling for dead-flush physical overlays!
    hit_snout, loc_snout, nrm_snout, _ = head_obj.ray_cast(Vector((0.0, -2.0, 0.082)), Vector((0.0, 1.0, 0.0)))
    hit_ear_l, loc_ear_l, nrm_ear_l, _ = head_obj.ray_cast(Vector((2.0, 0.13, 0.19)), Vector((-1.0, 0.0, 0.0)))
    print(f"RAYCAST_SNOUT: hit={hit_snout} loc={tuple(round(v,3) for v in loc_snout)} nrm={tuple(round(v,2) for v in nrm_snout)}")
    print(f"RAYCAST_EAR_L: hit={hit_ear_l} loc={tuple(round(v,3) for v in loc_ear_l)} nrm={tuple(round(v,2) for v in nrm_ear_l)}")

    # 7. Transform sculpted head into exact 1:1 world coordinates!
    bm = bmesh.new()
    bm.from_mesh(head_obj.data)
    for v in bm.verts:
        v.co = Vector(to_world(v.co.x, v.co.y, v.co.z))
    bm.to_mesh(head_obj.data)
    bm.free()
    head_obj.data.polygons.foreach_set("use_smooth", [True] * len(head_obj.data.polygons))
    head_obj.data.update()
    wn = head_obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    wn.keep_sharp = True
    wn.weight = 65

    def P(obj):
        lib.parent_rigid_to_bone(obj, arm_obj, "Bone_Robo_Head")
        return obj

    P(head_obj)

    # 8. RAYCAST-SEATED PHYSICAL BLENDER HARD-SURFACE OPTICS & DECALS!
    # 8a. Mechanical Neck Turntable seated cleanly on black torso roof deck
    P(lib.add_cyl("Head_Neck_Turntable", 4.6, 0.95, (0.0, HEAD_ORIGIN.y, 77.60), mats["dark"], col_head, verts=28, bevel_w=0.08))

    # 8b. 2-Layer Translucent Ruby-Vermilion Fluted Side Patolamp Sirens + Chrome Retaining Flanges + Gloss-Black Collar
    siren_y = HEAD_ORIGIN.y + 0.012 * HEAD_SCALE
    siren_z = HEAD_ORIGIN.z - 0.326 * HEAD_SCALE
    for tag, sx in (("R", -1.0), ("L", 1.0)):
        # Crisp glossy black cylindrical socket ring bridging smoothly into the sculpted cheek!
        P(lib.add_cyl(f"Head_Siren_BlackSocket_{tag}",  2.72, 0.90, (sx * 4.70, siren_y, siren_z), mats["black"], col_head, rot_deg=(0, 90, 0), verts=36, bevel_w=0.14))
        P(lib.add_cyl(f"Head_Siren_SilverFlange_{tag}", 2.54, 0.92, (sx * 5.20, siren_y, siren_z), mats["chrome"], col_head, rot_deg=(0, 90, 0), verts=36, bevel_w=0.10))
        P(lib.add_cyl(f"Head_Siren_ChromeCore_{tag}",   1.65, 2.30, (sx * 6.35, siren_y, siren_z), mats["chrome"], col_head, rot_deg=(0, 90, 0), verts=24, bevel_w=0.06, r_top=1.18))
        P(lib.add_cyl(f"Head_Siren_Filament_{tag}",     0.98, 2.35, (sx * 6.62, siren_y - 0.22, siren_z), mats["siren_core"], col_head, rot_deg=(0, 90, 0), verts=18, bevel_w=0.04))
        P(lib.add_cyl(f"Head_Siren_RubyMain_{tag}",     2.52, 3.05, (sx * 6.92, siren_y, siren_z), mats["siren"], col_head, rot_deg=(0, 90, 0), verts=40, bevel_w=0.24))
        P(lib.add_cyl(f"Head_Siren_RubyDomeCap_{tag}",  2.44 if sx > 0 else 1.88, 0.90, (sx * 8.64, siren_y, siren_z), mats["siren"], col_head, rot_deg=(0, 90, 0), verts=40, bevel_w=0.26, r_top=1.88 if sx > 0 else 2.44))
        for rx in (6.05, 6.75, 7.45):
            P(lib.add_cyl(f"Head_Siren_FluteRing_{tag}_{int(rx*10)}", 2.40, 0.14, (sx * rx, siren_y, siren_z), mats["dark"], col_head, rot_deg=(0, 90, 0), verts=32, bevel_w=0.02, hollow_r=2.26))

        # 8c. Raycast-Aligned Crisp Italic "S.P.D" Decal on BOTH Sloped White Outer Ear Flanks (merc_b_15.jpg!)
        if hit_ear_l:
            ex = sx * (loc_ear_l.x + 0.012)
            ey = loc_ear_l.y
            ez = loc_ear_l.z
            # Surface normal of outer ear points (+sx*nx, ny, nz) -> align text local +Z along normal, +X toward rear/front!
            ear_n = Vector((sx * nrm_ear_l.x, nrm_ear_l.y, nrm_ear_l.z)).normalized()
            # Text reads left-to-right when viewed from outside: +X_txt along (0, sx, 0) projected onto tangent plane
            tx = Vector((0.0, sx, 0.0))
            tx = (tx - ear_n * tx.dot(ear_n)).normalized()
            ty = ear_n.cross(tx).normalized()
            ear_rot = Matrix((tx, ty, ear_n)).transposed()
            P(lib.add_3d_text(
                f"Head_EarPod_SPD_{tag}", "S.P.D", 0.68, 0.08,
                to_world(ex, ey, ez), p1.rot_deg_from_mat(ear_rot),
                mats["spd"], col_head, shear=0.18
            ))

    # 8d. Raycast-Seated Resized Arched Chrome/Black "POLICE" Forehead Shield hugging the curved snout nose!
    snout_y = (loc_snout.y - 0.014) if hit_snout else -0.742
    for o in p1.add_canine_spd_shield(
        "Head_Forehead_SPDShield", 2.08, 2.22, 0.34,
        to_world(0.0, snout_y, 0.080), (10.0, 0.0, 0.0),
        mats, col_head, include_sunburst=False, banner_text="POLICE", flip_dog=True
    ):
        P(o)

    # 8e. Crisp Hard-Surface White/Silver SWAT Boom Microphone on Robot's Left Chin (+X, merc_b_15.jpg!)
    P(lib.add_cyl("Head_BoomMic_Socket", 0.38, 0.50, to_world(0.24, -0.49, -0.425), mats["white"], col_head, rot_deg=(0, 90, 0), verts=18, bevel_w=0.04))
    P(lib.add_cyl("Head_BoomMic_Arm",    0.18, 1.85, to_world(0.145, -0.535, -0.435), mats["white"], col_head, rot_deg=(0, 90, 14), verts=16, bevel_w=0.03))
    P(lib.add_cyl("Head_BoomMic_Tip",    0.29, 0.72, to_world(0.045, -0.555, -0.440), mats["white_alt"], col_head, rot_deg=(0, 90, 6), verts=20, bevel_w=0.06))
    P(lib.add_cyl("Head_BoomMic_Grill",  0.22, 0.14, to_world(0.005, -0.560, -0.440), mats["dark"], col_head, rot_deg=(0, 90, 6), verts=18, bevel_w=0.02))

    # Reset Cycles bake flags back to clean GPU rendering defaults before saving
    bpy.context.scene.cycles.samples = 48
    bpy.context.scene.cycles.use_denoising = True
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print(f"HYBRID_NEURAL_HEAD_2K_OK: sculpt_polys={len(head_obj.data.polygons)} total_objects={len(bpy.data.objects)}")


if __name__ == "__main__":
    integrate_neural_head()
