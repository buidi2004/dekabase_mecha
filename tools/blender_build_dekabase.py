#!/usr/bin/env python3
"""Script Blender Python (Blender 3.6 - 4.x) dựng sẵn mô hình Hard-Surface DekaBase 14 cụm Rigid-Body:
- 0% Weight Painting: gắn trực tiếp từng cụm khối giáp vát cạnh vào xương (Bone Parenting).
- Chuẩn tỷ lệ mét 1:1 (DekaBase 68m / Crawler 44x82m / Robo 88.5m).
- Tự nạp 3 ảnh Blueprint làm tham chiếu, gắn Bevel + Weighted Normal, tạo 7 khe vật liệu chuẩn Godot 4.8,
  gắn đầy đủ Marker nòng vũ khí (10 Finger Missiles, 2 Knee Beams, Catch Rope, Volcanic Buster, Bridge Eye),
  tạo sẵn 4 NLA Animation biến hình, lưu blender/dekabase_master.blend và xuất assets/models/dekabase.glb.

Cách chạy:
    blender --background --python tools/blender_build_dekabase.py
"""

import math
import os
import sys

try:
    import bpy
    from mathutils import Euler, Vector
except ImportError:
    print("[INFO] Script này chạy bên trong Blender: blender --background --python tools/blender_build_dekabase.py")
    sys.exit(0)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BP_DIR = os.path.join(ROOT, "blueprints")
BLEND_OUT = os.path.join(ROOT, "blender", "dekabase_master.blend")
GLB_OUT = os.path.join(ROOT, "assets", "models", "dekabase.glb")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"
    scene.render.fps = 30


def get_or_create_collection(name: str, parent=None):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(col)
    return col


def link_to_col(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def make_material(name: str, base_col, metallic=0.25, roughness=0.35, emission_col=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_col, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission_col is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission_col, 1.0)
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (*emission_col, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_materials():
    return {
        "white": make_material("Mat_Anubicium_White", (0.92, 0.94, 0.98), metallic=0.26, roughness=0.26),
        "blue": make_material("Mat_Anubicium_Blue", (0.07, 0.27, 0.72), metallic=0.46, roughness=0.24),
        "dark": make_material("Mat_Anubicium_Dark", (0.11, 0.13, 0.18), metallic=0.68, roughness=0.40),
        "silver": make_material("Mat_Anubicium_Silver", (0.73, 0.78, 0.85), metallic=0.82, roughness=0.23),
        "glass": make_material("Mat_Glass_Blue", (0.07, 0.56, 0.90), metallic=0.18, roughness=0.06, emission_col=(0.12, 0.68, 1.0), emission_strength=0.55),
        "siren": make_material("Mat_Siren_Red", (0.98, 0.12, 0.12), metallic=0.12, roughness=0.14, emission_col=(1.0, 0.16, 0.12), emission_strength=4.5),
        "grid": make_material("Mat_Chest_Grid", (0.05, 0.09, 0.14), metallic=0.30, roughness=0.22, emission_col=(0.98, 0.76, 0.18), emission_strength=2.6),
        "spd": make_material("Mat_Decal_SPD", (0.98, 0.78, 0.16), metallic=0.65, roughness=0.22, emission_col=(0.98, 0.76, 0.16), emission_strength=0.45),
    }


def load_blueprints(col_bp):
    specs = [
        ("BP_Ref_HQ_Front", "blueprint_dekabase_hq.png", (0.0, 28.0, 34.0), (math.radians(90), 0.0, 0.0), 182.0),
        ("BP_Ref_Crawler_Side", "blueprint_crawler.png", (-26.0, 0.0, 22.0), (math.radians(90), 0.0, math.radians(90)), 148.0),
        ("BP_Ref_Robo_Front", "blueprint_robo.png", (0.0, 48.0, 44.25), (math.radians(90), 0.0, 0.0), 219.0),
    ]
    for name, fname, loc, rot, disp_size in specs:
        p = os.path.join(BP_DIR, fname)
        if not os.path.exists(p):
            continue
        emp = bpy.data.objects.new(name, None)
        emp.empty_display_type = "IMAGE"
        emp.empty_display_size = disp_size
        emp.location = loc
        emp.rotation_euler = rot
        emp.use_empty_image_alpha = True
        emp.color = (1.0, 1.0, 1.0, 0.45)
        emp.hide_render = True
        img = bpy.data.images.load(p, check_existing=True)
        emp.data = img
        link_to_col(emp, col_bp)


def add_beveled_box(name, size_xyz, local_pos, mat, col, bevel_w=0.32, rot_deg=(0.0, 0.0, 0.0)):
    """Tạo khối hộp Hard-Surface vát cạnh sắc nét (Bevel + Weighted Normal), sẵn sàng sửa tiếp trong Blender."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.0))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size_xyz[0], size_xyz[1], size_xyz[2])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.location = local_pos
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)

    bev = obj.modifiers.new(name="Bevel_HS", type="BEVEL")
    bev.width = min(bevel_w, min(size_xyz) * 0.18)
    bev.segments = 2
    bev.limit_method = "ANGLE"
    bev.angle_limit = math.radians(30.0)

    wn = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    wn.keep_sharp = True

    link_to_col(obj, col)
    return obj


def add_cylinder_part(name, radius, depth, local_pos, mat, col, rot_deg=(0.0, 0.0, 0.0), verts=18):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=(0.0, 0.0, 0.0))
    obj = bpy.context.active_object
    obj.name = name
    obj.location = local_pos
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    bev = obj.modifiers.new(name="Bevel_HS", type="BEVEL")
    bev.width = min(0.18, radius * 0.14)
    bev.segments = 2
    bev.limit_method = "ANGLE"
    bev.angle_limit = math.radians(35.0)
    link_to_col(obj, col)
    return obj


def parent_rigid_to_bone(obj, arm_obj, bone_name: str):
    """Gắn cứng tuyệt đối vào xương bằng Bone Parenting (0% Weight Painting, không rách lưới khi gập 90°)."""
    obj.parent = arm_obj
    obj.parent_type = "BONE"
    obj.parent_bone = bone_name
    # Đưa ma trận parent inverse về đơn vị để local_pos tính trực tiếp từ đầu xương (tail -> chuyển về head)
    eb = arm_obj.data.bones[bone_name]
    obj.matrix_parent_inverse = (arm_obj.matrix_world @ eb.matrix_local).inverted()


def build_armature(col_rig):
    """Dựng cây xương Armature_DekaBase 14 cụm (Hệ tọa độ Blender: X=Phải, Y=Sau/+Back, Z=Lên/+Up; mặt trước là -Y)."""
    arm_data = bpy.data.armatures.new("Armature_DekaBase_Data")
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new("Armature_DekaBase", arm_data)
    link_to_col(arm_obj, col_rig)

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def mk(name, head, tail, parent_name=None):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.use_connect = False
        if parent_name:
            b.parent = eb[parent_name]
        return b

    # Mặc định ở Rest Pose = DekaBase Robo (88.5m đứng thẳng chuẩn tỷ lệ, dễ dựng giáp & biến sang Crawler/Base!)
    mk("Bone_Root", (0, 0, 0), (0, 0, 4))
    mk("Bone_Pelvis", (0, 0, 44.0), (0, 0, 50.0), "Bone_Root")
    mk("Bone_Torso_Upper", (0, 0, 50.0), (0, 0, 76.0), "Bone_Pelvis")
    mk("Bone_Anubian_Crest", (0, 11.0, 52.0), (0, 15.0, 58.0), "Bone_Torso_Upper")
    mk("Bone_Robo_Head", (0, 0, 76.0), (0, 0, 88.5), "Bone_Torso_Upper")
    mk("Bone_Volcanic_Core", (0, -10.0, 63.0), (0, -14.0, 63.0), "Bone_Torso_Upper")
    mk("Bone_Chest_Hatch_L", (-11.0, -11.2, 63.0), (-11.0, -15.0, 63.0), "Bone_Torso_Upper")
    mk("Bone_Chest_Hatch_R", (11.0, -11.2, 63.0), (11.0, -15.0, 63.0), "Bone_Torso_Upper")

    for tag, sx in (("L", -1.0), ("R", 1.0)):
        mk(f"Bone_Shoulder_{tag}", (sx * 16.5, 0, 70.0), (sx * 21.5, 0, 70.0), "Bone_Torso_Upper")
        mk(f"Bone_UpperArm_{tag}", (sx * 17.2, 0, 62.0), (sx * 17.2, 0, 49.0), f"Bone_Shoulder_{tag}")
        mk(f"Bone_Forearm_{tag}", (sx * 17.2, 0, 49.0), (sx * 17.2, 0, 34.0), f"Bone_UpperArm_{tag}")
        mk(f"Bone_Hand_{tag}", (sx * 17.2, 0, 34.0), (sx * 17.2, 0, 27.0), f"Bone_Forearm_{tag}")

        mk(f"Bone_Leg_Upper_{tag}", (sx * 9.0, 0, 42.0), (sx * 9.0, 0, 26.0), "Bone_Pelvis")
        mk(f"Bone_Leg_Lower_{tag}", (sx * 9.0, 0, 26.0), (sx * 9.0, 0, 0.0), f"Bone_Leg_Upper_{tag}")
        mk(f"Bone_Knee_Cannon_{tag}", (sx * 16.5, -2.0, 25.0), (sx * 16.5, -14.0, 25.0), f"Bone_Leg_Lower_{tag}")

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def build_modules(arm_obj, mats, col_mod, col_mk):
    """Dựng 14 cụm Hard-Surface chuẩn tỷ lệ mét & gắn Bone Parenting."""

    def place(obj, bone_name):
        parent_rigid_to_bone(obj, arm_obj, bone_name)
        return obj

    # 1) Khung hông Pelvis (26 x 20 x 10m)
    place(add_beveled_box("Pelvis_MainBlock", (26.0, 20.0, 10.0), (0, 0, 45.0), mats["dark"], col_mod, 0.45), "Bone_Pelvis")
    place(add_beveled_box("Pelvis_CenterBuckle", (8.5, 22.0, 8.2), (0, -0.8, 45.0), mats["spd"], col_mod, 0.30), "Bone_Pelvis")

    # 2) Thân ngực Torso_Upper + 2 mảng kính xanh nghiêng lưng (hợp kim Anubicium Trắng/Xanh)
    place(add_beveled_box("Torso_MainHull", (25.5, 21.0, 26.0), (0, 0.5, 63.0), mats["white"], col_mod, 0.55), "Bone_Torso_Upper")
    place(add_beveled_box("Torso_BackArmor", (24.0, 6.0, 24.0), (0, 12.0, 62.5), mats["white"], col_mod, 0.45), "Bone_Torso_Upper")
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        # 2 mảng kính xanh dương nghiêng lớn (khi gập Crawler tạo 2 vách kính sườn, khi đứng Base làm nóc kính!)
        place(add_beveled_box(f"Torso_GlassWing_{tag}", (8.6, 3.2, 18.5), (sx * 6.8, 13.8, 66.0), mats["glass"], col_mod, 0.25, (14.0, sx * 8.0, 0.0)), "Bone_Torso_Upper")

    # 3) Cụm lưới đen-xanh/vàng Volcanic Buster & 2 cánh giáp ngực đóng/mở bản lề
    place(add_beveled_box("Chest_Volcanic_Frame", (19.0, 2.4, 18.0), (0, -10.2, 63.0), mats["dark"], col_mod, 0.25), "Bone_Volcanic_Core")
    place(add_beveled_box("Chest_Volcanic_Grid", (17.2, 1.4, 16.0), (0, -11.0, 63.0), mats["grid"], col_mod, 0.15), "Bone_Volcanic_Core")
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        # Cánh giáp ngực đặt gốc tại bản lề ngoài (X = ±11m) để xoay mở ±105° lộ lưới!
        place(add_beveled_box(f"Chest_Hatch_Armor_{tag}", (9.8, 2.2, 18.5), (sx * 5.2, -11.8, 63.0), mats["blue"], col_mod, 0.30), f"Bone_Chest_Hatch_{tag}")
        place(add_beveled_box(f"Chest_Hatch_Trim_{tag}", (8.6, 1.0, 3.0), (sx * 5.2, -12.8, 70.0), mats["white"], col_mod, 0.15), f"Bone_Chest_Hatch_{tag}")

    # 4) Biểu tượng Đầu chó Anubian (mặt tiền Base / tháp chỉ huy trên đỉnh Crawler)
    place(add_beveled_box("Anubian_HeadBase", (10.5, 6.5, 9.5), (0, 14.5, 53.0), mats["blue"], col_mod, 0.40), "Bone_Anubian_Crest")
    place(add_beveled_box("Anubian_Snout", (4.6, 5.0, 4.0), (0, 17.5, 50.5), mats["white"], col_mod, 0.25), "Bone_Anubian_Crest")
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        place(add_beveled_box(f"Anubian_Ear_{tag}", (2.4, 2.2, 6.8), (sx * 4.2, 14.8, 59.8), mats["blue"], col_mod, 0.18, (0.0, sx * 12.0, 0.0)), "Bone_Anubian_Crest")
        place(add_beveled_box(f"Anubian_Eye_{tag}", (2.8, 1.2, 1.4), (sx * 2.5, 17.4, 54.0), mats["spd"], col_mod, 0.10), "Bone_Anubian_Crest")

    # 5) Đầu Cảnh Sát Chống Bạo Động (Mũ trắng + Mái che + Visor xanh + Mặt nạ bạc + Cằm đỏ + 2 Đèn còi Patolamp bọc bạc, đỉnh 88.5m!)
    place(add_beveled_box("RoboHead_Helmet", (10.6, 11.4, 9.8), (0, 0.2, 81.8), mats["white"], col_mod, 0.45), "Bone_Robo_Head")
    place(add_beveled_box("RoboHead_Brow", (10.8, 3.8, 2.2), (0, -4.6, 84.8), mats["white"], col_mod, 0.25, (8.0, 0.0, 0.0)), "Bone_Robo_Head")
    place(add_beveled_box("RoboHead_CrestTop", (5.6, 11.2, 2.6), (0, 0.2, 87.2), mats["blue"], col_mod, 0.25), "Bone_Robo_Head")
    place(add_beveled_box("RoboHead_ForeheadBadge", (2.4, 1.4, 2.5), (0, -5.8, 85.7), mats["spd"], col_mod, 0.12), "Bone_Robo_Head")
    place(add_beveled_box("RoboHead_Visor", (8.8, 1.6, 3.2), (0, -5.5, 81.9), mats["glass"], col_mod, 0.18), "Bone_Robo_Head")
    place(add_beveled_box("RoboHead_MaskSilver", (5.8, 2.0, 3.2), (0, -5.1, 78.8), mats["silver"], col_mod, 0.18), "Bone_Robo_Head")
    place(add_beveled_box("RoboHead_ChinRed", (2.8, 1.6, 1.3), (0, -5.3, 77.2), mats["siren"], col_mod, 0.12), "Bone_Robo_Head")
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        place(add_beveled_box(f"RoboHead_EarBracket_{tag}", (1.6, 4.6, 5.2), (sx * 5.9, -0.2, 82.0), mats["dark"], col_mod, 0.16), "Bone_Robo_Head")
        place(add_cylinder_part(f"RoboHead_SirenDome_{tag}", 1.35, 5.0, (sx * 6.75, -0.4, 82.0), mats["siren"], col_mod), "Bone_Robo_Head")
        place(add_cylinder_part(f"RoboHead_SirenCapTop_{tag}", 1.48, 0.65, (sx * 6.75, -0.4, 84.7), mats["silver"], col_mod), "Bone_Robo_Head")
        place(add_cylinder_part(f"RoboHead_SirenCapBot_{tag}", 1.48, 0.65, (sx * 6.75, -0.4, 79.3), mats["silver"], col_mod), "Bone_Robo_Head")

    # 6) Hai Vai chữ SPD, Tay chống bạo động & Bàn tay 5 nòng Finger Missiles
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        place(add_beveled_box(f"Shoulder_Armor_{tag}", (10.5, 15.0, 15.5), (sx * 17.2, 0.0, 70.0), mats["blue"], col_mod, 0.45), f"Bone_Shoulder_{tag}")
        place(add_beveled_box(f"Shoulder_SPD_Plate_{tag}", (1.2, 9.5, 5.2), (sx * 22.3, 0.0, 70.5), mats["spd"], col_mod, 0.12), f"Bone_Shoulder_{tag}")
        place(add_beveled_box(f"UpperArm_{tag}", (7.2, 8.4, 13.5), (sx * 17.2, 0.0, 55.5), mats["dark"], col_mod, 0.30), f"Bone_UpperArm_{tag}")
        place(add_beveled_box(f"Forearm_Armor_{tag}", (8.6, 9.8, 15.2), (sx * 17.2, -0.4, 41.5), mats["white"], col_mod, 0.35), f"Bone_Forearm_{tag}")
        place(add_beveled_box(f"Forearm_Shield_{tag}", (1.8, 8.2, 12.0), (sx * 21.6, -0.4, 41.5), mats["blue"], col_mod, 0.22), f"Bone_Forearm_{tag}")
        place(add_beveled_box(f"Hand_Palm_{tag}", (6.8, 7.2, 6.4), (sx * 17.2, -0.4, 30.8), mats["dark"], col_mod, 0.25), f"Bone_Hand_{tag}")
        # 5 nòng Finger Missiles + 5 Marker3D nòng bắn
        for fi in range(5):
            fx = sx * 17.2 + (fi - 2.0) * 1.25
            place(add_cylinder_part(f"Finger_Tube_{tag}{fi + 1}", 0.46, 3.2, (fx, -1.8, 26.8), mats["white"], col_mod), f"Bone_Hand_{tag}")
            mk_e = bpy.data.objects.new(f"Muzzle_Finger_{tag}{fi + 1}", None)
            mk_e.empty_display_type = "PLAIN_AXES"
            mk_e.empty_display_size = 1.5
            mk_e.location = (fx, -1.8, 25.0)
            link_to_col(mk_e, col_mk)
            parent_rigid_to_bone(mk_e, arm_obj, f"Bone_Hand_{tag}")

    # 7) Đôi Chân Trụ Hộp + Cửa Hầm Phóng + Bánh Xích Crawler + Pháo Knee Brace Beams
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        place(add_beveled_box(f"Leg_Thigh_{tag}", (13.4, 17.0, 17.5), (sx * 9.0, 0.0, 34.0), mats["white"], col_mod, 0.45), f"Bone_Leg_Upper_{tag}")
        place(add_beveled_box(f"Leg_Pillar_Lower_{tag}", (15.0, 23.0, 26.0), (sx * 9.0, 0.0, 13.0), mats["white"], col_mod, 0.55), f"Bone_Leg_Lower_{tag}")
        place(add_beveled_box(f"Leg_Front_Blue_{tag}", (12.0, 2.2, 13.5), (sx * 9.0, -11.4, 17.5), mats["blue"], col_mod, 0.25), f"Bone_Leg_Lower_{tag}")
        place(add_beveled_box(f"Leg_LaunchDoor_{tag}", (9.8, 1.8, 10.5), (sx * 9.0, -11.5, 5.5), mats["dark"], col_mod, 0.20), f"Bone_Leg_Lower_{tag}")
        # Cụm bánh xích & 5 trục bánh lăn gắn phía sau ống chân (lộ xuống đất khi biến sang Crawler!)
        place(add_beveled_box(f"Crawler_TreadHousing_{tag}", (11.2, 5.6, 23.5), (sx * 9.0, 11.4, 13.0), mats["dark"], col_mod, 0.30), f"Bone_Leg_Lower_{tag}")
        for wi in range(5):
            wz = 3.2 + wi * 4.8
            place(add_cylinder_part(f"Crawler_Wheel_{tag}{wi + 1}", 2.0, 11.8, (sx * 9.0, 13.2, wz), mats["dark"], col_mod, (0.0, 90.0, 0.0)), f"Bone_Leg_Lower_{tag}")
        # Cụm pháo nòng đôi Crawler Beam / Knee Brace Beam gắn ngoài 2 bên đầu gối
        place(add_beveled_box(f"KneeCannon_Pod_{tag}", (5.2, 12.8, 7.6), (sx * 17.4, -1.0, 25.0), mats["dark"], col_mod, 0.30), f"Bone_Knee_Cannon_{tag}")
        place(add_beveled_box(f"KneeCannon_Armor_{tag}", (5.6, 8.2, 4.4), (sx * 17.4, -0.6, 25.0), mats["blue"], col_mod, 0.22), f"Bone_Knee_Cannon_{tag}")
        for bi, bz in enumerate((-1.45, 1.45)):
            place(add_cylinder_part(f"KneeCannon_Barrel_{tag}{bi + 1}", 0.92, 12.4, (sx * 17.4, -10.6, 25.0 + bz), mats["silver"], col_mod, (90.0, 0.0, 0.0)), f"Bone_Knee_Cannon_{tag}")
        mk_kb = bpy.data.objects.new(f"Muzzle_KneeBeam_{tag}", None)
        mk_kb.empty_display_type = "ARROWS"
        mk_kb.empty_display_size = 2.5
        mk_kb.location = (sx * 17.4, -16.8, 25.0)
        link_to_col(mk_kb, col_mk)
        parent_rigid_to_bone(mk_kb, arm_obj, f"Bone_Knee_Cannon_{tag}")

    # Marker Volcanic Buster, Catch Rope & 2 Góc Nhìn Phòng Chỉ Huy (Command Overlook + Main Helm)
    for m_name, b_name, loc in [
        ("Muzzle_VolcanicBuster", "Bone_Volcanic_Core", (0.0, -13.0, 63.0)),
        ("Muzzle_CatchRope", "Bone_Hand_R", (17.2, -5.0, 30.0)),
        ("Bridge_Eye_Anchor", "Bone_Torso_Upper", (0.0, -16.0, 74.0)),
        ("Bridge_Eye_Command", "Bone_Torso_Upper", (0.0, -14.0, 76.3)),
        ("Bridge_Eye_Helm", "Bone_Torso_Upper", (0.0, -17.9, 75.7)),
    ]:
        me = bpy.data.objects.new(m_name, None)
        me.empty_display_type = "SPHERE"
        me.empty_display_size = 2.0
        me.location = loc
        link_to_col(me, col_mk)
        parent_rigid_to_bone(me, arm_obj, b_name)


def key_pose(arm_obj, frame: int, pose_map: dict):
    """Ghi keyframe vị trí & góc xoay Euler cho các xương trong Pose Mode."""
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        loc, rot_deg = pose_map.get(pb.name, ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
        pb.location = loc
        pb.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        pb.keyframe_insert(data_path="location", frame=frame)
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)


def build_animations(arm_obj):
    """Tạo sẵn 4 NLA Animation Track chuẩn cho Godot 4.8: Pose_Base, Base->Crawler, Crawler->Robo, Volcanic_Open."""
    pose_robo = {
        "Bone_Chest_Hatch_L": ((0, 0, 0), (0, 0, -100)),
        "Bone_Chest_Hatch_R": ((0, 0, 0), (0, 0, 100)),
    }
    pose_robo_closed = {}
    pose_base = {
        "Bone_Pelvis": ((0, 0, -18.0), (0, 0, 0)),
        "Bone_Torso_Upper": ((0, 0, -6.0), (0, 0, 0)),
        "Bone_Robo_Head": ((0, 0, -11.0), (0, 0, 0)),
        "Bone_Shoulder_L": ((4.5, 0, -8.0), (0, 0, 0)),
        "Bone_Shoulder_R": ((-4.5, 0, -8.0), (0, 0, 0)),
        "Bone_UpperArm_L": ((0, 0, 10.0), (0, 0, 0)),
        "Bone_UpperArm_R": ((0, 0, 10.0), (0, 0, 0)),
        "Bone_Leg_Upper_L": ((0, 0, 16.0), (0, 0, 0)),
        "Bone_Leg_Upper_R": ((0, 0, 16.0), (0, 0, 0)),
        "Bone_Knee_Cannon_L": ((0, 10.0, 6.0), (0, 0, 0)),
        "Bone_Knee_Cannon_R": ((0, 10.0, 6.0), (0, 0, 0)),
    }
    pose_crawler = {
        "Bone_Pelvis": ((0, 10.0, -24.0), (0, 0, 0)),
        "Bone_Torso_Upper": ((0, -16.0, -4.0), (-90.0, 0, 0)),
        "Bone_Anubian_Crest": ((0, 0, 4.0), (90.0, 0, 0)),
        "Bone_Robo_Head": ((0, 0, -11.0), (0, 0, 0)),
        "Bone_Shoulder_L": ((4.5, 0, -6.0), (0, 0, 0)),
        "Bone_Shoulder_R": ((-4.5, 0, -6.0), (0, 0, 0)),
        "Bone_Leg_Upper_L": ((0, 18.0, 10.0), (90.0, 0, 0)),
        "Bone_Leg_Upper_R": ((0, 18.0, 10.0), (90.0, 0, 0)),
        "Bone_Knee_Cannon_L": ((0, 2.0, -10.0), (-90.0, 0, 0)),
        "Bone_Knee_Cannon_R": ((0, 2.0, -10.0), (-90.0, 0, 0)),
    }

    arm_obj.animation_data_create()
    tracks_spec = [
        ("Pose_Base", [(1, pose_base), (10, pose_base)]),
        ("Anim_Base_To_Crawler", [(1, pose_base), (45, pose_crawler)]),
        ("Anim_Crawler_To_Robo", [(1, pose_crawler), (45, pose_robo_closed), (65, pose_robo)]),
        ("Anim_Volcanic_Open", [(1, pose_robo_closed), (24, pose_robo)]),
    ]
    for track_name, keyframes in tracks_spec:
        act = bpy.data.actions.new(name=track_name)
        arm_obj.animation_data.action = act
        for frame, pmap in keyframes:
            key_pose(arm_obj, frame, pmap)
        trk = arm_obj.animation_data.nla_tracks.new()
        trk.name = track_name
        trk.strips.new(track_name, 1, act)
    arm_obj.animation_data.action = None


def main():
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)
    clear_scene()
    col_bp = get_or_create_collection("00_Blueprints")
    col_rig = get_or_create_collection("01_Armature")
    col_mod = get_or_create_collection("02_DekaBase_Modules")
    col_mk = get_or_create_collection("03_Weapon_Markers")

    mats = create_materials()
    load_blueprints(col_bp)
    arm_obj = build_armature(col_rig)
    build_modules(arm_obj, mats, col_mod, col_mk)
    build_animations(arm_obj)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"[OK] Đã lưu Blender Master: {BLEND_OUT}")

    # Chọn Armature + Modules + Weapon Markers (bỏ qua Blueprint Image Empties khi xuất GLB!)
    bpy.ops.object.select_all(action="DESELECT")
    for col in (col_rig, col_mod, col_mk):
        for o in col.objects:
            o.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_materials="EXPORT",
    )
    print(f"[OK] Đã xuất glTF 2.0 (.glb) chuẩn Godot 4.8: {GLB_OUT}")


if __name__ == "__main__":
    main()
