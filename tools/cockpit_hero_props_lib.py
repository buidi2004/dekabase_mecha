#!/usr/bin/env python3
"""Shared Museum-Grade PBR Material + Hero Prop CAD Library for BOTH DekaBase Bridge Forms:
  - Form 1A (`build_dekabase_cockpit_form1_hq.py`)
  - Form 2  (`build_dekabase_cockpit_part1_shell.py` & `part2_consoles.py`)

Provides:
  1. glTF 2.0 native ORM (R=AO, G=Roughness, B=Metallic) + Tangent-Space Normal Map PBR builder
     (properly wiring Blender 4.2 `glTF Material Output` Occlusion socket so `occlusionTexture`,
     `metallicRoughnessTexture`, AND `normalTexture` ALL export cleanly to Godot 4.8 Vulkan!)
  2. Hero Sculpted Captain's Chair (`~1,800 tris` smooth-shaded bucket bolsters, curved lumbar/headrest,
     sculpted silver spine, armrest helm pods w/ Form 2 ergonomic grips, pebbled stitched leather PBR!)
  3. Authentic `tn_02.jpg` Central Red-Ball `-SPD-` Activation Lever (recessed eggshell well w/ 45-deg
     hazard trim, machined aluminum collar, 5-tier sculpted pleated accordion rubber dust boot,
     matte charcoal equatorial shroud ring, glossy translucent ruby sphere — separate pivot node!)
  4. Authentic `ep49_110s.jpg` `SUPER MAGNETIC SYSTEM` + `rkyv_189s.jpg` `...LICENSE/IN` Macro Hardware
     (recessed translucent amber label windows, beveled milky-white pushbuttons, compact r=9.5mm chrome
     hex nuts + tall slender tapered Red/White/Red rubber bat paddles, faceted emerald jewel dome,
     CNC satin-silver chamfered octagonal License cradle w/ recessed vented emerald trough `|||||||||`,
     slotted pan screws, embossed silver `S.P.D` docked License + deep glossy translucent ruby dome LED,
     and guarded Crimson Red-Alert `[B]` Switch + Chrome U-Guard Rails + Flipping Chrome Toggle Arm!)
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

import blender_cockpit_lib as lib

ROOT = "/home/buidi/Documents/dekabase_mecha"
PBR_DIR = os.path.join(ROOT, "assets", "textures", "cockpit", "pbr_maps")
F1_TEX_DIR = os.path.join(ROOT, "assets", "textures", "cockpit_form1")
F2_TEX_DIR = os.path.join(ROOT, "assets", "textures", "cockpit")


def _ensure_gltf_ao_group():
    """Create or fetch Blender's official `glTF Material Output` node group for native glTF Occlusion export."""
    grp = bpy.data.node_groups.get("glTF Material Output")
    if grp is None:
        grp = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        if hasattr(grp, "interface"):
            grp.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        else:
            grp.inputs.new("NodeSocketFloat", "Occlusion")
    return grp


def _load_img(path: str, colorspace: str = "sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.reload()
    except Exception:
        pass
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    try:
        img.pack()
    except Exception:
        pass
    return img


def make_tiled_pbr_mat(
    name: str,
    prefix: str,
    tint_rgb=(1.0, 1.0, 1.0),
    uv_scale: float = 1.0,
    normal_str: float = 0.85,
    coat: float = 0.0,
    coat_rough: float = 0.16,
    rough_mult: float = 1.0,
    met_mult: float = 1.0,
):
    """Create a glTF 2.0 native PBR material backed by 512x512 seamless Albedo + ORM + Normal maps."""
    old = bpy.data.materials.get(name)
    if old:
        bpy.data.materials.remove(old, do_unlink=True)
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (640, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (260, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # UV Mapping for world-scale texel control (baked into glTF KHR_texture_transform cleanly!)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-860, 0)
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.location = (-660, 0)
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    # 1. Albedo (tint-multiplied cleanly -> exports BaseColorTexture + BaseColorFactor in glTF 2.0!)
    t_alb = nt.nodes.new("ShaderNodeTexImage")
    t_alb.image = _load_img(os.path.join(PBR_DIR, f"{prefix}_albedo.png"), "sRGB")
    t_alb.extension = "REPEAT"
    t_alb.location = (-380, 260)
    nt.links.new(mp.outputs["Vector"], t_alb.inputs["Vector"])

    if tint_rgb != (1.0, 1.0, 1.0):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.location = (-60, 240)
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["B"].default_value = (*tint_rgb, 1.0)
        nt.links.new(t_alb.outputs["Color"], mix.inputs["A"])
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    # 2. ORM (R=AO -> glTF Material Output, G=Roughness, B=Metallic) — direct zero-rebake native glTF fast-path!
    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = _load_img(os.path.join(PBR_DIR, f"{prefix}_orm.png"), "Non-Color")
    t_orm.extension = "REPEAT"
    t_orm.location = (-380, -20)
    nt.links.new(mp.outputs["Vector"], t_orm.inputs["Vector"])

    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (-100, -20)
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    ao_node = nt.nodes.new("ShaderNodeGroup")
    ao_node.node_tree = _ensure_gltf_ao_group()
    ao_node.location = (260, -260)
    nt.links.new(sep.outputs["Red"], ao_node.inputs["Occlusion"])

    # 3. Tangent-Space Normal Map
    t_nrm = nt.nodes.new("ShaderNodeTexImage")
    t_nrm.image = _load_img(os.path.join(PBR_DIR, f"{prefix}_normal.png"), "Non-Color")
    t_nrm.extension = "REPEAT"
    t_nrm.location = (-380, -320)
    nt.links.new(mp.outputs["Vector"], t_nrm.inputs["Vector"])

    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.location = (-40, -320)
    nmap.inputs["Strength"].default_value = normal_str
    nt.links.new(t_nrm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough

    return m


def make_full_img_pbr_mat(
    name: str,
    albedo_path: str,
    orm_path: str = None,
    normal_path: str = None,
    emit_path: str = None,
    metallic: float = 0.12,
    roughness: float = 0.34,
    coat: float = 0.18,
    coat_rough: float = 0.12,
    emit_str: float = 0.0,
    normal_str: float = 0.90,
    use_alpha: bool = False,
    repeat: bool = False,
):
    """Create a glTF-native Hero Graphic Material with optional paired ORM, Normal, and Emissive maps."""
    old = bpy.data.materials.get(name)
    if old:
        bpy.data.materials.remove(old, do_unlink=True)
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (640, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (260, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    ext = "REPEAT" if repeat else "EXTEND"
    t_alb = nt.nodes.new("ShaderNodeTexImage")
    t_alb.image = _load_img(albedo_path, "sRGB")
    t_alb.extension = ext
    t_alb.location = (-340, 260)
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    if use_alpha:
        nt.links.new(t_alb.outputs["Alpha"], bsdf.inputs["Alpha"])
        if hasattr(m, "blend_method"):
            m.blend_method = "BLEND"

    if orm_path and os.path.exists(orm_path):
        t_orm = nt.nodes.new("ShaderNodeTexImage")
        t_orm.image = _load_img(orm_path, "Non-Color")
        t_orm.extension = ext
        t_orm.location = (-340, 0)
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        sep.location = (-60, 0)
        nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
        ao_node = nt.nodes.new("ShaderNodeGroup")
        ao_node.node_tree = _ensure_gltf_ao_group()
        ao_node.location = (260, -240)
        nt.links.new(sep.outputs["Red"], ao_node.inputs["Occlusion"])
    else:
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness

    if normal_path and os.path.exists(normal_path):
        t_nrm = nt.nodes.new("ShaderNodeTexImage")
        t_nrm.image = _load_img(normal_path, "Non-Color")
        t_nrm.extension = ext
        t_nrm.location = (-340, -260)
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-60, -260)
        nmap.inputs["Strength"].default_value = normal_str
        nt.links.new(t_nrm.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough

    if emit_str > 0.0:
        if emit_path and os.path.exists(emit_path):
            t_em = nt.nodes.new("ShaderNodeTexImage")
            t_em.image = _load_img(emit_path, "sRGB")
            t_em.extension = ext
            t_em.location = (-340, -520)
            nt.links.new(t_em.outputs["Color"], bsdf.inputs["Emission Color"])
        else:
            nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_str

    return m


def _make_empty(name, pos, rot_deg, col):
    emp = bpy.data.objects.new(name, None)
    emp.location = Vector(pos)
    emp.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    lib.link_to_col(emp, col)
    return emp


def _add_lathe_revolve(name, profile_rz, pos, mat, col, segs=24, rot_deg=(0.0, 0.0, 0.0), smooth=True):
    """Build a crisp manifold revolved solid (for pleated accordion boots, sculpted domes, collars, knobs)."""
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        if r <= 1e-5:
            v_c = bm.verts.new((0.0, 0.0, z))
            rings.append([v_c])
        else:
            ring = []
            for k in range(segs):
                a = 2.0 * math.pi * k / segs
                ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
            rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 1 and len(r1) > 1:
            for k in range(segs):
                bm.faces.new((r0[0], r1[(k + 1) % segs], r1[k]))
        elif len(r0) > 1 and len(r1) == 1:
            for k in range(segs):
                bm.faces.new((r0[k], r0[(k + 1) % segs], r1[0]))
        elif len(r0) > 1 and len(r1) > 1:
            for k in range(segs):
                kn = (k + 1) % segs
                bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    lib._assign_box_uvs(bm, scale=2.5)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(pos)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    lib.link_to_col(obj, col)
    lib.apply_hs(obj, bevel_w=0.0, seg=1, smooth=smooth)
    return obj


def _add_contoured_cushion(name, sx, sy, sz, pos, mat, col, rot_deg=(0.0, 0.0, 0.0), subsurf_lv=2, dome_y=0.024):
    """Build a soft sculpted automotive bucket-seat cushion (replaces boxy Minecraft slabs!)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=2, use_grid_fill=True)
    for v in bm.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        # Soft pillow crown & contoured ergonomic tapering
        r2 = (x * 2.0) ** 2 + (z * 2.0) ** 2
        pillow = max(0.0, 1.0 - r2 * 0.36)
        v.co.x = x * sx * (0.94 + 0.06 * pillow)
        v.co.y = y * sy - (dome_y * pillow if y < 0 else -dome_y * 0.35 * pillow)
        v.co.z = z * sz * (0.95 + 0.05 * pillow)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    lib._assign_box_uvs(bm, scale=2.2)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(pos)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    lib.link_to_col(obj, col)
    for p in obj.data.polygons:
        p.use_smooth = True
    if subsurf_lv > 0:
        ss = obj.modifiers.new("Subsurf", "SUBSURF")
        ss.levels = subsurf_lv
        ss.render_levels = subsurf_lv
    return obj


# =============================================================================
# 1. HERO SCULPTED CAPTAIN'S CHAIR (~1,800 tris, pebbled leather Normal+ORM!)
# =============================================================================
def build_hero_captain_chair(prefix: str, mats: dict, col, base_pos=(0.0, -0.22, 0.02), include_arm_grips=True):
    """Build an automotive/Tokusatsu sculpted racing-bucket Captain's Chair (`ep49_34s`, `ep44_30s`, `rkyv_wide_135s`).
    Requires mats keys: `leather`, `wall_dark`, `wall_light`, `chrome`, `console_body`, `black_matte`, `led_red`.
    """
    chair_root = _make_empty(f"{prefix}_CaptainChair_Root", base_pos, (0.0, 0.0, 0.0), col)

    def C(obj):
        obj.parent = chair_root
        return obj

    # Stepped brushed-gunmetal swivel pedestal base + hydraulic chrome column + collar flange
    C(_add_lathe_revolve(
        f"{prefix}_BasePedestal",
        [(0.0, 0.0), (0.37, 0.0), (0.37, 0.025), (0.33, 0.055), (0.24, 0.072), (0.12, 0.088), (0.095, 0.12), (0.0, 0.12)],
        (0.0, 0.0, 0.0), mats["wall_dark"], col, segs=28,
    ))
    C(lib.add_cyl(f"{prefix}_SwivelCol", 0.082, 0.30, (0.0, 0.0, 0.23), mats["chrome"], col, verts=22, bevel_w=0.004, seg=1))
    C(lib.add_cyl(f"{prefix}_SwivelBoot", 0.105, 0.055, (0.0, 0.0, 0.365), mats["wall_dark"], col, verts=22, bevel_w=0.005, seg=1))

    # Molded structural under-seat pan + contoured sculpted bucket seat cushion + angled thigh bolsters
    C(lib.add_box(f"{prefix}_SeatPan", (0.58, 0.54, 0.055), (0.0, -0.02, 0.405), mats["wall_dark"], col, bevel_w=0.014, seg=2))
    C(_add_contoured_cushion(f"{prefix}_SeatCushion", 0.50, 0.48, 0.105, (0.0, -0.04, 0.472), mats["leather"], col, subsurf_lv=1, dome_y=0.014))
    # Front rolled thigh bolster lip
    C(_add_contoured_cushion(f"{prefix}_ThighFront", 0.46, 0.12, 0.095, (0.0, -0.25, 0.468), mats["leather"], col, subsurf_lv=1, dome_y=0.012))
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        C(_add_contoured_cushion(f"{prefix}_ThighBolster_{tag}", 0.125, 0.48, 0.135, (sx * 0.255, -0.03, 0.505), mats["leather"], col, rot_deg=(0.0, -sx * 16.0, 0.0), subsurf_lv=1, dome_y=0.016))

    # Sculpted Reclined Bucket Backrest (3 segmented horizontal contoured leather pads + tapered wrap wings + curved silver spine!)
    back_piv = _make_empty(f"{prefix}_BackPivot", (0.0, 0.20, 0.475), (-8.5, 0.0, 0.0), col)
    back_piv.parent = chair_root

    def B(obj):
        obj.parent = back_piv
        return obj

    # Tapered fiberglass/steel rear bucket shell (slightly curved wider shoulders tapering to waist)
    shell_xz = [(-0.26, 0.02), (+0.26, 0.02), (+0.30, 0.44), (+0.27, 0.72), (+0.19, 0.80), (-0.19, 0.80), (-0.27, 0.72), (-0.30, 0.44)]
    B(lib.add_prism_extrude(f"{prefix}_BackShell", shell_xz, 0.068, "Y", (0.0, 0.062, 0.0), mats["wall_dark"], col, bevel_w=0.018, seg=2))
    # Brushed anodized silver central spine rib with machined relief notches
    B(lib.add_box(f"{prefix}_BackSpine", (0.145, 0.048, 0.72), (0.0, 0.098, 0.40), mats["wall_light"], col, bevel_w=0.012, seg=2))
    B(lib.add_box(f"{prefix}_BackSpineInlay", (0.065, 0.022, 0.60), (0.0, 0.122, 0.40), mats["chrome"], col, bevel_w=0.005, seg=1))

    # 3 Soft Contoured Quilted Leather Backrest Cushions (Lower lumbar / Mid thoracic / Upper shoulder!)
    B(_add_contoured_cushion(f"{prefix}_PadLumbar",   0.42, 0.095, 0.23, (0.0, -0.006, 0.16), mats["leather"], col, subsurf_lv=1, dome_y=0.022))
    B(_add_contoured_cushion(f"{prefix}_PadMidBack",  0.44, 0.090, 0.23, (0.0, -0.008, 0.39), mats["leather"], col, subsurf_lv=1, dome_y=0.020))
    B(_add_contoured_cushion(f"{prefix}_PadShoulder", 0.46, 0.090, 0.20, (0.0, -0.006, 0.61), mats["leather"], col, subsurf_lv=1, dome_y=0.018))

    # Curved Racing Side Wings wrapping commander's torso
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        B(_add_contoured_cushion(f"{prefix}_SideWing_{tag}", 0.125, 0.185, 0.66, (sx * 0.265, -0.036, 0.39), mats["leather"], col, rot_deg=(0.0, 0.0, -sx * 20.0), subsurf_lv=1, dome_y=0.018))

    # Chrome Twin Headrest Stalks + Contoured Sculpted Leather Headrest Pillow
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        B(lib.add_cyl(f"{prefix}_HeadStalk_{tag}", 0.014, 0.11, (sx * 0.075, 0.022, 0.76), mats["chrome"], col, verts=12, bevel_w=0.002, seg=1))
    B(_add_contoured_cushion(f"{prefix}_HeadrestPad", 0.36, 0.125, 0.195, (0.0, -0.018, 0.855), mats["leather"], col, subsurf_lv=1, dome_y=0.022))
    B(lib.add_box(f"{prefix}_HeadrestShell", (0.34, 0.048, 0.155), (0.0, 0.045, 0.855), mats["wall_light"], col, bevel_w=0.014, seg=2))

    # Sculpted Armrests + Compact Integrated Commander Control Grips (cleanly reachable in Form 2 without touching console labels!)
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        C(lib.add_box(f"{prefix}_ArmSupport_{tag}", (0.055, 0.11, 0.27), (sx * 0.325, 0.06, 0.545), mats["wall_dark"], col, bevel_w=0.008, seg=1))
        C(_add_contoured_cushion(f"{prefix}_ArmPad_{tag}", 0.115, 0.48, 0.070, (sx * 0.335, -0.06, 0.705), mats["leather"], col, subsurf_lv=1, dome_y=0.010))
        if include_arm_grips:
            C(lib.add_box(f"{prefix}_ArmPod_{tag}", (0.12, 0.14, 0.075), (sx * 0.335, -0.32, 0.708), mats["console_body"], col, bevel_w=0.010, seg=2))
            C(lib.add_cyl(f"{prefix}_ArmGripCollar_{tag}", 0.032, 0.018, (sx * 0.335, -0.35, 0.752), mats["chrome"], col, verts=16, bevel_w=0.003, seg=1))
            C(lib.add_cyl(f"{prefix}_ArmGripShaft_{tag}", 0.011, 0.075, (sx * 0.335, -0.355, 0.785), mats["chrome"], col, rot_deg=(-18.0, sx * 10.0, 0.0), verts=12, bevel_w=0.002, seg=1))
            C(lib.add_cyl(f"{prefix}_ArmGripHandle_{tag}", 0.020, 0.088, (sx * 0.34, -0.372, 0.835), mats["black_matte"], col, rot_deg=(-18.0, sx * 10.0, 0.0), verts=14, bevel_w=0.004, seg=1))
            C(lib.add_cyl(f"{prefix}_ArmGripCap_{tag}", 0.012, 0.014, (sx * 0.342, -0.386, 0.880), mats["led_red"] if sx < 0 else mats["chrome"], col, rot_deg=(-18.0, sx * 10.0, 0.0), verts=12, bevel_w=0.002, seg=1))

    return chair_root


# =============================================================================
# 2. AUTHENTIC `tn_02.jpg` CENTRAL RED-BALL `-SPD-` ACTIVATION LEVER
#    Recessed eggshell well w/ hazard stripe + machined aluminum bezel collar
#    + 5-tier sculpted matte-black pleated accordion rubber boot
#    + matte charcoal equatorial shroud ring + glossy translucent ruby ball!
# =============================================================================
def build_hero_tn02_lever(prefix: str, mats: dict, col_static, col_stick, deck_parent, pos_local=(0.0, +0.02, 0.006)):
    """Build `tn_02.jpg` central Red-Ball `-SPD-` lever. Returns world pivot Vector for separate GLB node export!"""
    well_root = _make_empty(f"{prefix}_TN02_WellRoot", pos_local, (0.0, 0.0, 0.0), col_static)
    well_root.parent = deck_parent

    # Recessed eggshell-white graphic plate (`tex_f1_tn02_lever_deck.png` + ORM + Normal)
    w_frame = lib.add_box(f"{prefix}_TN02_WellRim", (0.26, 0.28, 0.018), (0.0, 0.0, 0.006), mats["wall_light"], col_static, bevel_w=0.004, seg=1)
    w_frame.parent = well_root
    w_plate = lib.add_uv_quad(f"{prefix}_TN02_DeckGfx", 0.24, 0.26, (0.0, 0.0, 0.016), mats["tex_tn02_deck"], col_static, normal_dir="+Z")
    w_plate.parent = well_root

    # Machined brushed-aluminum circular base collar ring (`tn_02.jpg`)
    col_ring = _add_lathe_revolve(
        f"{prefix}_TN02_AlumCollar",
        [(0.044, 0.014), (0.064, 0.014), (0.064, 0.024), (0.056, 0.032), (0.042, 0.032), (0.042, 0.018)],
        (0.0, +0.014, 0.0), mats["chrome"], col_static, segs=24,
    )
    col_ring.parent = well_root

    # 5-Tier Sculpted Matte-Black Accordion-Pleated Rubber Dust Boot (`tn_02.jpg` — authentic stepped pleats!)
    pleat_prof = [
        (0.044, 0.026),
        (0.047, 0.033), (0.034, 0.040),
        (0.043, 0.047), (0.030, 0.054),
        (0.038, 0.061), (0.026, 0.068),
        (0.033, 0.075), (0.022, 0.082),
        (0.026, 0.088), (0.016, 0.095),
    ]
    boot = _add_lathe_revolve(f"{prefix}_TN02_AccordionBoot", pleat_prof, (0.0, +0.014, 0.0), mats["rubber_boot"], col_static, segs=24)
    boot.parent = well_root

    # Animated Pivot for the Lever Shaft + Charcoal Equatorial Shroud Collar + Translucent Ruby Ball!
    stick_piv = _make_empty(f"{prefix}_TN02_StickPivot", (0.0, +0.014, 0.042), (0.0, 0.0, 0.0), col_stick)
    stick_piv.parent = well_root

    shaft = lib.add_cyl(f"{prefix}_TN02_Shaft", 0.010, 0.110, (0.0, 0.0, 0.068), mats["chrome"], col_stick, verts=16, bevel_w=0.001, seg=1)
    shaft.parent = stick_piv

    # Glossy translucent ruby-crimson sphere (`r = 0.032m`, dedicated non-atlas translucent ruby acrylic!)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=18, radius=0.032)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    lib._assign_box_uvs(bm, scale=4.0)
    sm = bpy.data.meshes.new(f"{prefix}_TN02_RubyBall_Mesh")
    bm.to_mesh(sm)
    bm.free()
    ball = bpy.data.objects.new(f"{prefix}_TN02_RubyBall", sm)
    ball.location = Vector((0.0, 0.0, 0.128))
    ball.data.materials.append(mats["ruby_ball"])
    lib.link_to_col(ball, col_stick)
    for p in ball.data.polygons:
        p.use_smooth = True
    ball.parent = stick_piv

    # Signature `tn_02.jpg` Thick Matte Charcoal-Gunmetal Equatorial Shroud Collar encircling the ruby sphere!
    shroud = _add_lathe_revolve(
        f"{prefix}_TN02_BallShroud",
        [(0.030, -0.012), (0.0385, -0.010), (0.040, 0.0), (0.0385, 0.010), (0.030, 0.012), (0.029, 0.0)],
        (0.0, 0.0, 0.128), mats["black_matte"], col_stick, segs=28,
    )
    shroud.parent = stick_piv

    bpy.context.view_layer.update()
    return stick_piv.matrix_world.translation.copy()


# =============================================================================
# 3. HERO MACRO `ep49_110s.jpg` (`SUPER MAGNETIC SYSTEM`) + `rkyv_189s.jpg` (`...LICENSE/IN`)
#    + Guarded Crimson Red-Alert `[B]` Switch — EXPORTED WITH ANIMATABLE NODE PIVOTS!
# =============================================================================
def build_hero_super_magnetic_and_license(
    prefix: str,
    mats: dict,
    col_static,
    anim_cols: dict,
    deck_parent,
):
    """Build museum-grade `ep49_110s` & `rkyv_189s` hardware onto deck_parent.
    anim_cols keys: 'btn_0', 'btn_1', 'btn_2', 'tog_0', 'tog_1', 'tog_2', 'alert_btn', 'alert_tog'.
    Returns dict of world pivot Vectors keyed identically to anim_cols.
    """
    pivots = {}

    # --- A) LEFT HALF (+X = +0.58, +0.42, +0.26): `ep49_110s.jpg` SUPER MAGNETIC SYSTEM ---
    for bi, bx in enumerate((+0.58, +0.42, +0.26)):
        # Row 1: Slim ~3.5:1 nearly-flush translucent smoked-amber indicator lens (`ep49_110s.jpg` — NOT chunky salmon brick!)
        af = lib.add_box(f"{prefix}_SWP_AmbFrame_{bi}", (0.086, 0.028, 0.004), (bx, -0.138, 0.0075), mats["black_matte"], col_static, bevel_w=0.001, seg=1)
        af.parent = deck_parent
        ag = lib.add_box(f"{prefix}_SWP_AmbGlass_{bi}", (0.078, 0.020, 0.0035), (bx, -0.138, 0.0085), mats["amber_window"], col_static, bevel_w=0.0008, seg=1)
        ag.parent = deck_parent

        # Row 2: Deep matte charcoal-black collar + Beveled Milky-White Pushbutton (separate animated node!)
        bz = lib.add_box(f"{prefix}_SWP_BtnCollar_{bi}", (0.072, 0.072, 0.015), (bx, -0.010, 0.012), mats["black_matte"], col_static, bevel_w=0.003, seg=1)
        bz.parent = deck_parent
        b_col = anim_cols[f"btn_{bi}"]
        b_piv = _make_empty(f"{prefix}_SWP_BtnPiv_{bi}", (bx, -0.010, 0.021), (0.0, 0.0, 0.0), b_col)
        b_piv.parent = deck_parent
        bcap = lib.add_box(f"{prefix}_SWP_BtnCap_{bi}", (0.054, 0.054, 0.017), (0.0, 0.0, 0.0), mats["led_button_white"], b_col, bevel_w=0.005, seg=2)
        bcap.parent = b_piv
        pivots[f"btn_{bi}"] = b_piv

    # Row 3: 3 MATCHING Chunky Tapered Flat-Bat Toggle Switches (Red · White · Red — clean symmetric X-axis pitch!)
    toggle_specs = [
        (0, "RedA",   +0.58, +0.12, mats["toggle_red"],   -17.0),
        (1, "WhiteA", +0.42, +0.12, mats["toggle_white"], +17.0),
        (2, "RedB",   +0.26, +0.12, mats["toggle_red"],   -17.0),
    ]
    for bi, tname, tx, ty, bat_mat, ang_x in toggle_specs:
        nut = lib.add_cyl(f"{prefix}_SWP_HexNut_{tname}", 0.012, 0.007, (tx, ty, 0.009), mats["chrome"], col_static, verts=6, bevel_w=0.0012, seg=1)
        nut.parent = deck_parent
        bush = lib.add_cyl(f"{prefix}_SWP_Bushing_{tname}", 0.0075, 0.011, (tx, ty, 0.015), mats["chrome"], col_static, verts=14, bevel_w=0.001, seg=1)
        bush.parent = deck_parent

        t_col = anim_cols[f"tog_{bi}"]
        t_piv = _make_empty(f"{prefix}_SWP_TogPiv_{tname}", (tx, ty, 0.019), (ang_x, 0.0, 0.0), t_col)
        t_piv.parent = deck_parent
        stalk = lib.add_cyl(f"{prefix}_SWP_Stalk_{tname}", 0.0042, 0.016, (0.0, 0.0, 0.008), mats["chrome"], t_col, verts=12, bevel_w=0.0005, seg=1)
        stalk.parent = t_piv
        # Unified sleek flat-bat paddle handle (authentic ep49_110s flat bat profile across ALL 3 switches!)
        paddle = lib.add_cyl(
            f"{prefix}_SWP_Bat_{tname}", 0.0068, 0.052, (0.0, 0.0, 0.042),
            bat_mat, t_col, verts=16, bevel_w=0.0028, r_top=0.0122, scale_xyz=(0.56, 1.32, 1.0), seg=2,
        )
        paddle.parent = t_piv
        pivots[f"tog_{bi}"] = t_piv

    # Bold 3D-beveled golden-yellow caution triangle (`ep49_110s.jpg`) w/ crisp black warning frame + 3D metallic silver directional triangle!
    tri_bg = [(-0.028, +0.024), (+0.028, +0.024), (0.0, -0.029)]
    tri_fg = [(-0.023, +0.019), (+0.023, +0.019), (0.0, -0.024)]
    ytri_bg = lib.add_prism_extrude(f"{prefix}_SWP_YelTriBorder", tri_bg, 0.005, "Z", (+0.165, +0.118, 0.0085), mats["black_matte"], col_static, bevel_w=0.001, seg=1)
    ytri_bg.parent = deck_parent
    ytri = lib.add_prism_extrude(f"{prefix}_SWP_YelTri", tri_fg, 0.007, "Z", (+0.165, +0.118, 0.011), mats["yellow_caution"], col_static, bevel_w=0.0018, seg=1)
    ytri.parent = deck_parent
    # Crisp 3D beveled metallic silver directional triangle at lower-right of `SUPER MAGNETIC SYSTEM` (`ep49_110s.jpg`)!
    stri_pts = [(-0.020, +0.016), (+0.020, +0.016), (0.0, -0.019)]
    stri = lib.add_prism_extrude(f"{prefix}_SWP_SilverTri", stri_pts, 0.005, "Z", (+0.148, +0.252, 0.0085), mats["plaque_white"], col_static, bevel_w=0.0012, seg=1)
    stri.parent = deck_parent
    jewel_bz = _add_lathe_revolve(
        f"{prefix}_SWP_GreenJewelBezel",
        [(0.014, 0.006), (0.028, 0.006), (0.024, 0.015), (0.018, 0.019), (0.014, 0.017)],
        (+0.72, -0.22, 0.0), mats["chrome"], col_static, segs=22,
    )
    jewel_bz.parent = deck_parent
    jewel_dome = _add_lathe_revolve(
        f"{prefix}_SWP_GreenJewelDome",
        [(0.0155, 0.012), (0.0155, 0.018), (0.0135, 0.024), (0.009, 0.0285), (0.0, 0.030)],
        (+0.72, -0.22, 0.0), mats.get("emerald_glass", mats["led_button_green"]), col_static, segs=22,
    )
    jewel_dome.parent = deck_parent

    # --- B) RIGHT HALF (-X = -0.44): `rkyv_189s.jpg` CNC SATIN-SILVER OCTAGONAL `...LICENSE/IN` DOCK ---
    lv_frame = lib.add_box(f"{prefix}_Lic_VentFrame", (0.50, 0.044, 0.012), (-0.43, -0.195, 0.008), mats["wall_dark"], col_static, bevel_w=0.002, seg=1)
    lv_frame.parent = deck_parent
    lv_glow = lib.add_box(f"{prefix}_Lic_VentEmerald", (0.47, 0.024, 0.005), (-0.43, -0.195, 0.009), mats.get("emerald_glass", mats["led_button_green"]), col_static, bevel_w=0.001, seg=1)
    lv_glow.parent = deck_parent
    for vi in range(11):
        vx = -0.64 + vi * 0.042
        rib = lib.add_box(f"{prefix}_Lic_VentRib_{vi}", (0.012, 0.034, 0.009), (vx, -0.195, 0.0125), mats["wall_dark"], col_static, bevel_w=0.001, seg=1)
        rib.parent = deck_parent

    # 2. CNC Satin-Silver Chamfered Octagonal Housing w/ Stepped Side Ribs (`rkyv_189s.jpg`!)
    #    MIRRORED EXACT TO FILM: Wide curved glowing Ruby LED dome wraps LEFT end (`-0.336`, closest to joystick!),
    #    Jet-Black Docked SP License + High-Contrast Brushed-Chrome 3D `S.P.D` sits center-right (`-0.468`)!
    oct_out = [(-0.195, -0.092), (-0.148, -0.128), (+0.148, -0.128), (+0.195, -0.092),
               (+0.195, +0.092), (+0.148, +0.128), (-0.148, +0.128), (-0.195, +0.092)]
    oct_top = [(x * 0.90, y * 0.88) for x, y in oct_out]
    for o in (
        lib.add_prism_extrude(f"{prefix}_Lic_OctBase", oct_out, 0.024, "Z", (-0.44, +0.008, 0.016), mats["wall_light"], col_static, bevel_w=0.005, seg=2),
        lib.add_prism_extrude(f"{prefix}_Lic_OctStep", oct_top, 0.020, "Z", (-0.44, +0.008, 0.036), mats["chrome"], col_static, bevel_w=0.005, seg=2),
        lib.add_box(f"{prefix}_Lic_RecessWell", (0.290, 0.175, 0.014), (-0.440, +0.008, 0.045), mats["rubber_boot"], col_static, bevel_w=0.003, seg=1),
        # Sleek Jet-Black Docked SP License Body w/ Brushed Silver Trim & Deep Semi-Gloss Obsidian Faceplate (`rkyv_189s.jpg`!)
        lib.add_box(f"{prefix}_Lic_SPBody", (0.215, 0.145, 0.022), (-0.470, +0.008, 0.055), mats["black_matte"], col_static, bevel_w=0.005, seg=2),
        lib.add_box(f"{prefix}_Lic_SPBevelFrame", (0.184, 0.124, 0.007), (-0.478, +0.008, 0.067), mats["chrome"], col_static, bevel_w=0.002, seg=1),
        lib.add_box(f"{prefix}_Lic_SPDarkInner", (0.158, 0.100, 0.009), (-0.478, +0.008, 0.072), mats["black_matte"], col_static, bevel_w=0.001, seg=1),
        lib.add_box(f"{prefix}_Lic_SPHingeBar", (0.018, 0.136, 0.013), (-0.572, +0.008, 0.064), mats["chrome"], col_static, bevel_w=0.002, seg=1),
    ):
        o.parent = deck_parent
    # Crisp HIGH-CONTRAST brushed-chrome 3D `S.P.D` strictly centered inside obsidian face (`rkyv_189s.jpg` -> ZERO right-rim clip!)
    lic_txt = lib.add_3d_text(
        f"{prefix}_Lic_SPDLogo", "S.P.D",
        (-0.481, +0.008, 0.079),
        mats["chrome"], col_static,
        size=0.049, extrude=0.005, bevel_depth=0.0010,
        rot_deg=(0.0, 0.0, 180.0), space_char=0.98, scale_x=1.00,
    )
    lic_txt.parent = deck_parent
    # Authentic `rkyv_189s.jpg` 3D beveled crimson warning triangle cleanly clear of bottom-right screw!
    rtri_pts = [(-0.016, +0.014), (+0.016, +0.014), (0.0, -0.017)]
    rtri = lib.add_prism_extrude(f"{prefix}_Lic_RedTri", rtri_pts, 0.005, "Z", (-0.678, +0.208, 0.009), mats["toggle_red"], col_static, bevel_w=0.0012, seg=1)
    rtri.parent = deck_parent

    for s_tag, sy in (("F", -0.114), ("R", +0.130)):
        for ri in range(3):
            rib_o = lib.add_box(f"{prefix}_Lic_OctRib_{s_tag}_{ri}", (0.055, 0.012, 0.014), (-0.52 + ri * 0.08, sy, 0.024), mats["wall_dark"], col_static, bevel_w=0.002, seg=1)
            rib_o.parent = deck_parent

    # INTEGRATED Curved Glowing Ruby Dome LED cleanly on the LEFT end (`-0.336`, closest to joystick — exact `rkyv_189s.jpg`!)
    ruby_bz = lib.add_box(f"{prefix}_Lic_RubyBezel", (0.044, 0.096, 0.014), (-0.336, +0.008, 0.050), mats["chrome"], col_static, bevel_w=0.003, seg=1)
    ruby_bz.parent = deck_parent
    ruby_lens = _add_lathe_revolve(
        f"{prefix}_Lic_RubyDomeLED",
        [(0.016, 0.0), (0.016, 0.007), (0.014, 0.013), (0.009, 0.017), (0.0, 0.0185)],
        (-0.336, +0.008, 0.054), mats["ruby_ball"], col_static, segs=22,
    )
    ruby_lens.scale = Vector((0.92, 2.05, 1.0))
    ruby_lens.parent = deck_parent

    # Slotted Chrome Pan-Head Screws strictly INSIDE the crimson pinstripe border (ZERO crowd on red triangle!)
    for sx in (-0.130, -0.735):
        for sy in (-0.236, +0.236):
            sc = _add_lathe_revolve(
                f"{prefix}_Lic_Screw_{sx:+.2f}_{sy:+.2f}",
                [(0.008, 0.004), (0.008, 0.007), (0.0055, 0.0095), (0.0, 0.0102)],
                (sx, sy, 0.0), mats["chrome"], col_static, segs=14,
            )
            sc.parent = deck_parent

    # --- C) GUARDED CRIMSON RED-ALERT `[B]` SWITCH + CHROME U-GUARD RAILS + FLIPPING CHROME TOGGLE ARM ---
    # Placed cleanly in the upper-center technical bay (`X=0.0, Y=-0.22`) -> ZERO overlap with red border or `S.P.D. AUTH` text!
    ra_base = lib.add_box(f"{prefix}_RedAlert_Base", (0.145, 0.088, 0.014), (0.00, -0.225, 0.010), mats["wall_dark"], col_static, bevel_w=0.003, seg=1)
    ra_base.parent = deck_parent
    for gx in (-0.048, +0.008):
        ug = lib.add_cyl(f"{prefix}_RedAlert_Guard_{gx:+.3f}", 0.0035, 0.068, (gx, -0.225, 0.030), mats["chrome"], col_static, rot_deg=(90.0, 0.0, 0.0), verts=10, bevel_w=0.0005, seg=1)
        ug.parent = deck_parent

    ab_col = anim_cols["alert_btn"]
    ab_piv = _make_empty(f"{prefix}_RedAlert_BtnPiv", (-0.020, -0.225, 0.022), (0.0, 0.0, 0.0), ab_col)
    ab_piv.parent = deck_parent
    ab_cap = lib.add_box(f"{prefix}_RedAlert_BtnCap", (0.044, 0.048, 0.016), (0.0, 0.0, 0.0), mats["ruby_ball"], ab_col, bevel_w=0.004, seg=2)
    ab_cap.parent = ab_piv
    pivots["alert_btn"] = ab_piv

    at_col = anim_cols["alert_tog"]
    at_nut = lib.add_cyl(f"{prefix}_RedAlert_TogNut", 0.0085, 0.006, (+0.042, -0.225, 0.018), mats["chrome"], col_static, verts=6, bevel_w=0.001, seg=1)
    at_nut.parent = deck_parent
    at_piv = _make_empty(f"{prefix}_RedAlert_TogPiv", (+0.042, -0.225, 0.022), (-24.0, 0.0, 0.0), at_col)
    at_piv.parent = deck_parent
    at_rod = lib.add_cyl(f"{prefix}_RedAlert_TogRod", 0.0032, 0.024, (0.0, 0.0, 0.012), mats["chrome"], at_col, verts=10, bevel_w=0.0005, seg=1)
    at_rod.parent = at_piv
    at_tip = _add_lathe_revolve(f"{prefix}_RedAlert_TogTip", [(0.0, 0.020), (0.0062, 0.026), (0.0072, 0.042), (0.0, 0.046)], (0.0, 0.0, 0.0), mats["ruby_ball"], at_col, segs=12)
    at_tip.parent = at_piv
    pivots["alert_tog"] = at_piv

    bpy.context.view_layer.update()
    world_pivots = {k: emp.matrix_world.translation.copy() for k, emp in pivots.items()}
    return world_pivots
