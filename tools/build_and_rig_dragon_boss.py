#!/usr/bin/env python3
"""Production 82m Kaiju Boss Rig, 8 Tokusatsu NLA Animations, GLB Export & Cycles QA for Daijinryuu / Serpentera.

Pipeline:
  1. Opens `work/dragon_boss_src/source/GreatDragonGodDaijinryu.blend`
  2. Purges Prop mode, Rig controller wireframes, 20 sun lamps & clutter -> keeps pure Suit Armature + 4 Suit meshes
  3. Relinks & optimizes 2K packed Albedo (`Dazinryu.png`) + OpenGL Normal (`Daizinryuu_Normal_OpenGL.png`), polishes
     PBR metallic/roughness (`Daizinryuu`, `Gold`, `Silver`, glowing crimson `Eyes`, `Mesh`)
  4. Clears test pose, applies Mirror modifier cleanly (preserving mirrored `.L`/`.R` vertex weights!), removes
     non-glTF `Auto Smooth` Geometry Nodes modifier, joins into 1 clean 5-material skinned mesh `SM_Daijinryuu_Boss`,
     normalizes & limits weights to max 4 bone influences per vertex
  5. Scales cleanly to `82.0 m` Kaiju Boss height (`Z_min = 0.000 m`, facing `-Y` = `-Z` in Godot 4.8!)
     and adds `Bone_Muzzle_Fire` (child of `Head` inside open jaws) for exact volumetric fire-breath tracking
  6. Authors 8 weighty 30fps Tokusatsu Kaiju Boss NLA animations (Idle Breath, Walk Stomp, Roar Intro,
     Sweeping Fire Breath, Fireball Spit, Claw Slash, Hit Stagger, Death Collapse)
  7. Saves master `blender/boss_daijinryuu.blend`, exports baked-IK `assets/models/boss_daijinryuu.glb`,
     and renders 6-panel Cycles Rig/Animation QA sheet `renders/dragon_boss_qa/qa_dragon_rig_anims.png`!

Run:
  ~/.local/bin/blender --background --python-exit-code 1 --python tools/build_and_rig_dragon_boss.py
  python3 tools/build_and_rig_dragon_boss.py --stitch
"""

import math
import os
import subprocess
import sys

ROOT = "/home/buidi/Documents/dekabase_mecha"
SRC_BLEND = os.path.join(ROOT, "work", "dragon_boss_src", "source", "GreatDragonGodDaijinryu.blend")
TEX_ALB = os.path.join(ROOT, "work", "dragon_boss_src", "textures", "Dazinryu.png")
TEX_NRM = os.path.join(ROOT, "work", "dragon_boss_src", "textures", "Daizinryuu_Normal_OpenGL.png")
OUT_BLEND = os.path.join(ROOT, "blender", "boss_daijinryuu.blend")
OUT_GLB = os.path.join(ROOT, "assets", "models", "boss_daijinryuu.glb")
QA_DIR = os.path.join(ROOT, "renders", "dragon_boss_qa")
os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
os.makedirs(QA_DIR, exist_ok=True)

TARGET_HEIGHT_M = 82.0


def run_blender():
    import bpy
    from mathutils import Euler, Matrix, Quaternion, Vector

    bpy.ops.wm.open_mainfile(filepath=SRC_BLEND)
    scene = bpy.context.scene
    scene.render.fps = 30

    # 1. Keep ONLY the Suit Armature + 4 Suit Meshes (purge Prop, Rig* wireframes, 20 sun lamps, cameras)
    KEEP_NAMES = {"Daizinryu (Suit)_Armature", "Body", "Arms+Legs", "Filler", "FootFiller"}
    for o in list(bpy.data.objects):
        if o.name not in KEEP_NAMES:
            bpy.data.objects.remove(o, do_unlink=True)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)

    arm = bpy.data.objects["Daizinryu (Suit)_Armature"]
    arm.name = "ARM_Daijinryuu_Boss"
    arm.data.name = "ARM_Daijinryuu_Boss"

    # Zero ALL pose bones cleanly
    if arm.animation_data:
        arm.animation_data_clear()
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    # 2. Relink & Pack 2K-optimized Albedo & Normal maps cleanly + Polish Tokusatsu PBR materials
    for im in list(bpy.data.images):
        bpy.data.images.remove(im, do_unlink=True)

    img_alb = bpy.data.images.load(TEX_ALB, check_existing=False)
    img_alb.name = "Daijinryuu_Albedo.png"
    img_alb.colorspace_settings.name = "sRGB"
    img_alb.scale(2048, 2548)  # Crisp 2K keeping exact 4096:5096 aspect ratio, 4x lighter VRAM on GTX 1650!
    img_alb.pack()

    img_nrm = bpy.data.images.load(TEX_NRM, check_existing=False)
    img_nrm.name = "Daijinryuu_Normal.png"
    img_nrm.colorspace_settings.name = "Non-Color"
    img_nrm.scale(2048, 2048)
    img_nrm.pack()

    def build_clean_pbr(mat_name, metallic, roughness, use_normal=False, emit_col=None, emit_str=0.0):
        mat = bpy.data.materials.get(mat_name)
        if mat is None:
            mat = bpy.data.materials.new(mat_name)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if "Coat Weight" in bsdf.inputs and metallic > 0.2:
            bsdf.inputs["Coat Weight"].default_value = 0.28
            bsdf.inputs["Coat Roughness"].default_value = 0.14
        t_alb = nt.nodes.new("ShaderNodeTexImage")
        t_alb.image = img_alb
        nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
        if use_normal:
            t_nrm = nt.nodes.new("ShaderNodeTexImage")
            t_nrm.image = img_nrm
            nrm = nt.nodes.new("ShaderNodeNormalMap")
            nrm.inputs["Strength"].default_value = 0.85
            nt.links.new(t_nrm.outputs["Color"], nrm.inputs["Color"])
            nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])
        if emit_col is not None and emit_str > 0.01:
            bsdf.inputs["Emission Color"].default_value = (*emit_col, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emit_str
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        return mat

    build_clean_pbr("Daizinryuu", metallic=0.42, roughness=0.34, use_normal=True)
    build_clean_pbr("Gold",       metallic=0.92, roughness=0.22, use_normal=True)
    build_clean_pbr("Silver",     metallic=0.90, roughness=0.24, use_normal=True)
    build_clean_pbr("Eyes",       metallic=0.15, roughness=0.12, use_normal=False, emit_col=(1.0, 0.10, 0.02), emit_str=6.0)
    build_clean_pbr("Mesh",       metallic=0.18, roughness=0.58, use_normal=False)

    # 3. Apply ONLY Mirror modifier cleanly (preserving mirrored `.L`/`.R` vertex weights!), strip Auto Smooth GN, join!
    suit_meshes = [bpy.data.objects[nm] for nm in ("Body", "Arms+Legs", "Filler", "FootFiller") if nm in bpy.data.objects]
    for o in suit_meshes:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        # Remove Auto Smooth Geometry Nodes (not glTF-compatible; use crisp smooth shading + normal map!)
        for mod in list(o.modifiers):
            if mod.type == "NODES":
                o.modifiers.remove(mod)
        # Apply Mirror modifier (which sits BEFORE Armature, keeping Armature live and mirroring `.L` -> `.R` weights!)
        for mod in list(o.modifiers):
            if mod.type == "MIRROR":
                mod.use_mirror_vertex_groups = True
                bpy.ops.object.modifier_apply(modifier=mod.name)
        # Smooth shading cleanly
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
        o.data.update()

    # Join all 4 meshes into 1 clean hero skinned mesh `SM_Daijinryuu_Boss` (only 5 GPU draw calls!)
    bpy.ops.object.select_all(action="DESELECT")
    for o in suit_meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = suit_meshes[0]
    bpy.ops.object.join()
    hero_mesh = bpy.context.view_layer.objects.active
    hero_mesh.name = "SM_Daijinryuu_Boss"
    hero_mesh.data.name = "SM_Daijinryuu_Boss"

    # Limit bone influences to 4 per vertex & normalize (strict Godot 4 / glTF game-ready rigging standard!)
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()

    # 4. Measure native rest bounds -> Scale cleanly to 82.0 m grounded at Z=0.000 m!
    pts = [hero_mesh.matrix_world @ v.co for v in hero_mesh.data.vertices]
    z_min_raw = min(p.z for p in pts)
    z_max_raw = max(p.z for p in pts)
    raw_h = max(z_max_raw - z_min_raw, 1e-4)
    sc = TARGET_HEIGHT_M / raw_h

    # Scale Armature (and child mesh follows automatically, then apply scale cleanly to both!)
    bpy.ops.object.select_all(action="DESELECT")
    arm.location = (0.0, 0.0, -z_min_raw * sc)
    arm.scale = (sc, sc, sc)
    bpy.context.view_layer.update()

    # Apply transforms cleanly on Armature first, then Mesh (preserving exact skinning bind!)
    arm.select_set(True)
    hero_mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.context.view_layer.update()

    # 5. Add Dedicated `Bone_Muzzle_Fire` Socket inside the open dragon jaws (parent = `Head`, pointing straight `-Y`!)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    b_head = eb["Head"]
    b_ljaw = eb["LowerJaw"]
    b_ujaw = eb["UpperJaw"]
    # Midpoint right inside the front mouth throat between upper and lower jaws!
    muzzle_head = (b_ljaw.tail + b_ujaw.tail) * 0.5 + Vector((0.0, 1.2, 0.5))
    muzzle_tail = muzzle_head + Vector((0.0, -6.0, 0.0))
    bmf = eb.new("Bone_Muzzle_Fire")
    bmf.head = muzzle_head
    bmf.tail = muzzle_tail
    bmf.parent = b_head
    bmf.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()

    # Verify scaled rest bounds
    deps = bpy.context.evaluated_depsgraph_get()
    eo = hero_mesh.evaluated_get(deps)
    me_ev = eo.to_mesh()
    wpts = [hero_mesh.matrix_world @ v.co for v in me_ev.vertices]
    xs = [p.x for p in wpts]; ys = [p.y for p in wpts]; zs = [p.z for p in wpts]
    tris = sum(max(0, len(p.vertices) - 2) for p in hero_mesh.data.polygons)
    eo.to_mesh_clear()
    mf_w = arm.matrix_world @ arm.data.bones["Bone_Muzzle_Fire"].head_local
    print(f"[Daijinryuu Rig Ready] tris={tris} bones={len(arm.data.bones)} X=[{min(xs):.2f},{max(xs):.2f}] Y=[{min(ys):.2f},{max(ys):.2f}] Z=[{min(zs):.3f},{max(zs):.2f}] MuzzleFire=({mf_w.x:.2f},{mf_w.y:.2f},{mf_w.z:.2f})")

    # =========================================================================
    # 6. PRODUCTION WORLD-SPACE POSE HELPERS & 8 TOKUSATSU KAIJU BOSS ANIMATIONS
    # =========================================================================
    bone_rest_m3 = {b.name: b.matrix_local.to_3x3().copy() for b in arm.data.bones}
    bone_rest_inv = {k: m.inverted() for k, m in bone_rest_m3.items()}

    def world_rot_q(bname: str, deg_xyz):
        """Convert unambiguous WORLD-space Euler (wx, wy, wz) degrees into exact bone-local quaternion!
        World RHR convention (Dragon faces -Y, Left is +X, Up is +Z):
          +X = Pitch nose DOWN / LowerJaw OPEN DOWN
          -X = Pitch nose UP / Arch Back / UpperJaw OPEN UP
          +Y = Roll clockwise looking toward +Y (lean RIGHT)
          +Z = Yaw LEFT / -Z = Yaw RIGHT
        """
        rw = Euler((math.radians(deg_xyz[0]), math.radians(deg_xyz[1]), math.radians(deg_xyz[2])), "XYZ").to_matrix()
        ml = bone_rest_inv[bname] @ rw @ bone_rest_m3[bname]
        return ml.to_quaternion()

    def world_loc_v(bname: str, wxyz):
        """Convert WORLD-space delta translation (wx, wy, wz) meters into bone-local location!"""
        return bone_rest_inv[bname] @ Vector(wxyz)

    # All bones we keyframe across actions
    ANIM_BONES = [
        "Center2", "Add", "Upperbody", "Upperbody2", "Lowerbody",
        "Neck1", "Neck2", "Neck3", "Neck4", "Head", "LowerJaw", "UpperJaw",
        "Shoulder.L", "Arm.L", "Elbow.L", "Hand.L", "ShoulderArmor.L",
        "Shoulder.R", "Arm.R", "Elbow.R", "Hand.R", "ShoulderArmor.R",
        "FootIK.L", "KneeIK.L", "Foot.L", "FootIK.R", "KneeIK.R", "Foot.R",
    ] + [f"Tail{i}" for i in range(1, 13)] + [f"Whisker{i}.{s}" for s in ("L", "R") for i in range(1, 13)]

    def zero_pose():
        for pb in arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)

    def apply_pose_dict(pose_map):
        zero_pose()
        for bname, spec in pose_map.items():
            if bname not in arm.pose.bones:
                continue
            pb = arm.pose.bones[bname]
            wloc, wrot = spec
            if wloc is not None and (abs(wloc[0]) + abs(wloc[1]) + abs(wloc[2]) > 1e-6):
                pb.location = world_loc_v(bname, wloc)
            if wrot is not None and (abs(wrot[0]) + abs(wrot[1]) + abs(wrot[2]) > 1e-6):
                pb.rotation_quaternion = world_rot_q(bname, wrot)

    def add_tail_wave(pose_map, phase: float, amp_yaw: float = 8.5, amp_pitch: float = 1.4, base_pitch: float = 1.8, bias_yaw: float = 0.0, add_pitch_deg: float = 4.0):
        """Natural 12-bone travelling sinusoidal Tokusatsu Kaiju dragon tail wave with automatic floor-clearance pitch compensation!"""
        # Tail extends along +Y behind the dragon; negative Add X-pitch dips tail DOWN (-Z), so counter-pitch Tail1..3 UP (+X)!
        # Positive Add X-pitch (>14 deg) lifts tail UP, so relax Tail1..2 gently to drape along boulevard.
        comp_up = max(0.0, 5.0 - add_pitch_deg)
        comp_dn = max(0.0, add_pitch_deg - 16.0)
        for i in range(1, 13):
            t_idx = float(i - 1)
            fade = 0.45 + 0.55 * (t_idx / 11.0)
            wyaw = math.sin(phase - t_idx * 0.52) * amp_yaw * fade + bias_yaw * (0.6 if i <= 6 else 1.0)
            wpit = math.cos(phase * 0.5 - t_idx * 0.40) * amp_pitch * fade + (base_pitch if i <= 3 else base_pitch * 0.25)
            if i == 1:
                wpit += comp_up * 0.78 - comp_dn * 0.42
            elif i == 2:
                wpit += comp_up * 0.48 - comp_dn * 0.28
            elif i == 3:
                wpit += comp_up * 0.24 - comp_dn * 0.14
            pose_map[f"Tail{i}"] = (None, (wpit, 0.0, wyaw))

    def add_whisker_flow(pose_map, phase: float, blow_back: float = 0.0, amp: float = 5.5):
        """Flowing 12-segment dragon whiskers reacting to wind, breath, and fiery blast recoil!"""
        for s_i, s in enumerate(("L", "R")):
            sx = 1.0 if s == "L" else -1.0
            for i in range(1, 13):
                f = float(i) / 12.0
                wz = sx * (-blow_back * (0.35 + 0.65 * f) + math.sin(phase - i * 0.45 + s_i * 0.8) * amp * f)
                wx = math.cos(phase - i * 0.38) * (amp * 0.65) * f
                pose_map[f"Whisker{i}.{s}"] = (None, (wx, 0.0, wz))

    def set_arms_balanced(p, l_rot, r_rot, l_elb, r_elb, pauldron_roll=7.0):
        """Split shoulder/arm flare 30% onto Shoulder.L/R and 70% onto Arm.L/R, capping ShoulderArmor Y-roll <= ±13° (zero chest clipping / armpit stretch!)."""
        p["Shoulder.L"]      = (None, (l_rot[0] * 0.30, l_rot[1] * 0.30, l_rot[2] * 0.30))
        p["Arm.L"]           = (None, (l_rot[0] * 0.70, l_rot[1] * 0.70, l_rot[2] * 0.70))
        p["Elbow.L"]         = (None, l_elb)
        p["Shoulder.R"]      = (None, (r_rot[0] * 0.30, r_rot[1] * 0.30, r_rot[2] * 0.30))
        p["Arm.R"]           = (None, (r_rot[0] * 0.70, r_rot[1] * 0.70, r_rot[2] * 0.70))
        p["Elbow.R"]         = (None, r_elb)
        pr = max(-13.0, min(13.0, pauldron_roll))
        p["ShoulderArmor.L"] = (None, (0.0, -pr, 0.0))
        p["ShoulderArmor.R"] = (None, (0.0,  pr, 0.0))

    def make_stance_base():
        """Powerful wide-legged Daijinryuu Tokusatsu Kaiju battle stance (both feet locked flat at Z=0.00m with healthy knee bend!)."""
        p = {
            "Add":             ((0.0,  0.5, -1.8), ( 3.5, 0.0, 0.0)),
            "Upperbody":       (None, ( 3.0, 0.0, 0.0)),
            "Upperbody2":      (None, ( 3.5, 0.0, 0.0)),
            "FootIK.L":        (( 1.7,  0.8, 0.0), ( 0.0, 0.0,  10.0)),
            "FootIK.R":        ((-1.7,  0.8, 0.0), ( 0.0, 0.0, -10.0)),
            "KneeIK.L":        (( 2.8, -2.5, 0.0), None),
            "KneeIK.R":        ((-2.8, -2.5, 0.0), None),
            "LowerJaw":        (None, ( 8.0, 0.0, 0.0)),
        }
        set_arms_balanced(p, (12.0, -14.0, 8.0), (12.0, 14.0, -8.0), (-24.0, 0.0, -8.0), (-24.0, 0.0, 8.0), 6.0)
        return p

    def build_procedural_action(act_name: str, num_frames: int, frame_fn, is_loop: bool = True):
        act = bpy.data.actions.new(name=act_name)
        act.use_fake_user = True
        if arm.animation_data is None:
            arm.animation_data_create()
        arm.animation_data.action = act
        # Sample every 3 frames (10 keys/sec -> ultra-smooth Bezier spline + compact fcurves!)
        step = 3
        frames = list(range(1, num_frames, step))
        if frames[-1] != num_frames:
            frames.append(num_frames)
        for f in frames:
            u = float(f - 1) / float(max(1, num_frames - 1))
            if is_loop and f == num_frames:
                u = 0.0  # Exact seamless loop wrap!
            pmap = frame_fn(u)
            apply_pose_dict(pmap)
            for bn in ANIM_BONES:
                if bn not in arm.pose.bones:
                    continue
                pb = arm.pose.bones[bn]
                pb.keyframe_insert(data_path="location", frame=f)
                pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
        for fc in act.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
                kp.handle_left_type = "AUTO_CLAMPED"
                kp.handle_right_type = "AUTO_CLAMPED"
        trk = arm.animation_data.nla_tracks.new()
        trk.name = act_name
        strip = trk.strips.new(act_name, 1, act)
        strip.action_frame_start = 1
        strip.action_frame_end = num_frames
        trk.mute = True
        return act

    # --- 1) AN_Dragon_Idle_Breath (90f loop, 3.0s) ---
    def fn_idle(u):
        p = make_stance_base()
        ang = u * math.tau
        s1 = math.sin(ang)
        c1 = math.cos(ang)
        add_pit = 3.5 - s1 * 1.8
        p["Add"]        = ((0.0, 0.5, -1.8 + s1 * 0.65), (add_pit, 0.0, c1 * 2.0))
        p["Upperbody"]  = (None, (3.0 - s1 * 2.8, c1 * 1.4, c1 * 2.2))
        p["Upperbody2"] = (None, (3.5 - s1 * 3.0, 0.0, c1 * 2.6))
        p["Neck1"]      = (None, (-2.0 - s1 * 2.2, 0.0, math.sin(ang + 0.6) * 4.5))
        p["Neck2"]      = (None, (-1.5 - s1 * 2.0, 0.0, math.sin(ang + 0.9) * 5.0))
        p["Neck3"]      = (None, ( 1.5 + s1 * 1.6, 0.0, math.sin(ang + 1.2) * 4.5))
        p["Neck4"]      = (None, ( 1.5 + s1 * 1.6, 0.0, math.sin(ang + 1.3) * 4.0))
        p["Head"]       = (None, ( 2.5 + s1 * 2.0, 0.0, math.sin(ang + 1.4) * 5.0))
        p["LowerJaw"]   = (None, ( 9.0 + (0.5 + 0.5 * s1) * 7.0, 0.0, 0.0))
        p["UpperJaw"]   = (None, (-2.0 - (0.5 + 0.5 * s1) * 2.0, 0.0, 0.0))
        set_arms_balanced(
            p,
            (12.0 + s1 * 5.0, -14.0 - s1 * 4.0,  8.0),
            (12.0 + s1 * 5.0,  14.0 + s1 * 4.0, -8.0),
            (-24.0, 0.0, -8.0), (-24.0, 0.0, 8.0),
            pauldron_roll=6.0 + s1 * 3.5,
        )
        add_tail_wave(p, ang, amp_yaw=9.5, amp_pitch=1.2, base_pitch=2.0, add_pitch_deg=add_pit)
        add_whisker_flow(p, ang * 2.0, blow_back=3.0, amp=4.5)
        return p

    # --- 2) AN_Dragon_Walk_Stomp (48f loop, 1.6s — Heavy 82m Kaiju Stomping Stride, 0.00m Planted Foot + 10.5m Stomp Lift!) ---
    def fn_walk(u):
        p = make_stance_base()
        ang = u * math.tau
        # Left foot lifts emphatically in [0.0..0.48], slams at 0.48; Right foot lifts in [0.50..0.98], slams at 0.98
        l_raw = max(0.0, math.sin(ang))
        r_raw = max(0.0, -math.sin(ang))
        l_lift = (l_raw ** 0.80) if l_raw > 0.0 else 0.0
        r_lift = (r_raw ** 0.80) if r_raw > 0.0 else 0.0
        l_fwd = -math.cos(ang) * 5.0  # -Y is forward; ±5.0m keeps planted trailing leg 100% locked at Z=0.00m!
        r_fwd =  math.cos(ang) * 5.0
        # Hip drops cleanly during passing frames so planted stance foot stays glued at Z=0.00m (plantedFootMaxZ=+2.50m)!
        hip_drop = -3.8 + abs(math.sin(ang)) * 1.1
        hip_sway = -math.sin(ang) * 1.8
        hip_roll =  math.sin(ang) * 4.2
        add_pit  =  5.5 + abs(math.cos(ang)) * 2.0

        p["Add"]        = ((hip_sway, 0.4, hip_drop), (add_pit, hip_roll, -math.cos(ang) * 5.0))
        # Neutral-to-slight toe-up (-5 deg) stomp pitch so toes clear +10.5m cleanly above asphalt!
        p["FootIK.L"]   = (( 1.8, l_fwd, l_lift * 10.5), (-5.0 * l_lift, 0.0,  9.0))
        p["FootIK.R"]   = ((-1.8, r_fwd, r_lift * 10.5), (-5.0 * r_lift, 0.0, -9.0))
        p["KneeIK.L"]   = (( 2.9, l_fwd - 4.8, l_lift * 7.8), None)
        p["KneeIK.R"]   = ((-2.9, r_fwd - 4.8, r_lift * 7.8), None)
        p["Upperbody"]  = (None, ( 4.0, -hip_roll * 0.65,  math.cos(ang) * 5.8))
        p["Upperbody2"] = (None, ( 4.0, -hip_roll * 0.50,  math.cos(ang) * 4.8))
        # Smoothly distributed neck pitch (<= 4 deg/bone -> zero facet kinking!)
        p["Neck1"]      = (None, (-2.0 + math.sin(ang * 2.0) * 2.2, 0.0, -math.cos(ang) * 3.8))
        p["Neck2"]      = (None, (-2.0 + math.sin(ang * 2.0 - 0.5) * 2.2, 0.0, -math.cos(ang) * 3.5))
        p["Neck3"]      = (None, (-1.0, 0.0, -math.cos(ang) * 3.2))
        p["Neck4"]      = (None, ( 0.0, 0.0, -math.cos(ang) * 2.8))
        p["Head"]       = (None, ( 1.5 - math.sin(ang * 2.0) * 2.8, 0.0, -math.cos(ang) * 2.5))
        p["LowerJaw"]   = (None, (14.0 + abs(math.sin(ang)) * 8.0, 0.0, 0.0))
        set_arms_balanced(
            p,
            (14.0 - math.cos(ang) * 18.0, -16.0,  8.0),
            (14.0 + math.cos(ang) * 18.0,  16.0, -8.0),
            (-26.0 + math.cos(ang) * 10.0, 0.0, -6.0),
            (-26.0 - math.cos(ang) * 10.0, 0.0,  6.0),
            pauldron_roll=7.0 + abs(math.sin(ang)) * 4.0,
        )
        add_tail_wave(p, ang, amp_yaw=13.0, amp_pitch=1.6, base_pitch=2.5, add_pitch_deg=add_pit)
        add_whisker_flow(p, ang * 2.0, blow_back=6.0, amp=6.5)
        return p

    # --- 3) AN_Dragon_Roar_Intro (72f, 2.4s — Towering Skyward Daijinryuu Arrival Roar, Feet Locked Z=0.00m!) ---
    def fn_roar(u):
        p = make_stance_base()
        if u < 0.25:
            t = u / 0.25
            s = t * t * (3.0 - 2.0 * t)
            arch = 10.0 * s  # Crouch & coil inhaling!
            jaw = 6.0 * (1.0 - s)
            arm_fl = -6.0 * s
            hip_z = -1.8 - 3.0 * s
        elif u < 0.72:
            t = min(1.0, (u - 0.25) / 0.16)
            s = t * t * (3.0 - 2.0 * t)
            vib = math.sin(u * math.tau * 9.0) * 2.0
            arch = 10.0 * (1.0 - s) + (-16.0 + vib) * s  # Upper spine & neck rear skyward while hips stay firmly planted!
            jaw = 44.0 * s + vib
            arm_fl = 28.0 * s
            hip_z = -4.8 + 3.4 * s  # Peak hip_z = -1.4m (NEVER lifts feet or hyper-straightens knees!)
        else:
            t = (u - 0.72) / 0.28
            s = t * t * (3.0 - 2.0 * t)
            arch = -16.0 * (1.0 - s)
            jaw = 44.0 * (1.0 - s) + 8.0 * s
            arm_fl = 28.0 * (1.0 - s)
            hip_z = -1.4 * (1.0 - s) - 1.8 * s

        # Keep Add pitch gentle (-3..+7 deg) so legs stay bent ~14 deg & feet stay glued at Z=0.00m!
        add_pit = 3.5 + arch * 0.35
        p["Add"]        = ((0.0, 0.4, hip_z), (add_pit, 0.0, 0.0))
        p["FootIK.L"]   = (( 1.5, 0.6, 0.0), (0.0, 0.0,  9.0))
        p["FootIK.R"]   = ((-1.5, 0.6, 0.0), (0.0, 0.0, -9.0))
        p["KneeIK.L"]   = (( 2.6, -3.2, 0.0), None)
        p["KneeIK.R"]   = ((-2.6, -3.2, 0.0), None)
        p["Upperbody"]  = (None, (3.0 + arch * 0.62, 0.0, 0.0))
        p["Upperbody2"] = (None, (3.0 + arch * 0.65, 0.0, 0.0))
        p["Neck1"]      = (None, (arch * 0.56, 0.0, 0.0))
        p["Neck2"]      = (None, (arch * 0.54, 0.0, 0.0))
        p["Neck3"]      = (None, (arch * 0.48, 0.0, 0.0))
        p["Neck4"]      = (None, (arch * 0.42, 0.0, 0.0))
        p["Head"]       = (None, (arch * 0.36, 0.0, math.sin(u * math.tau * 3.0) * 5.0))
        p["LowerJaw"]   = (None, (max(4.0, jaw), 0.0, 0.0))
        p["UpperJaw"]   = (None, (-max(0.0, jaw * 0.28), 0.0, 0.0))
        set_arms_balanced(
            p,
            (10.0 - arm_fl * 0.65, -16.0 - arm_fl * 0.90,  14.0 + arm_fl * 0.45),
            (10.0 - arm_fl * 0.65,  16.0 + arm_fl * 0.90, -14.0 - arm_fl * 0.45),
            (-24.0 + arm_fl * 0.40, 0.0, -8.0),
            (-24.0 + arm_fl * 0.40, 0.0,  8.0),
            pauldron_roll=7.0 + arm_fl * 0.20,
        )
        add_tail_wave(p, u * math.tau * 2.0, amp_yaw=13.5, amp_pitch=1.6, base_pitch=3.2, add_pitch_deg=add_pit)
        add_whisker_flow(p, u * math.tau * 4.0, blow_back=12.0 if 0.25 <= u <= 0.72 else 3.0, amp=8.5)
        return p

    # --- 4) AN_Dragon_Fire_Breath (90f, 3.0s — SIGNATURE SWEEPING INFERNO DRAGON FIRE BREATH AT Z~60M!) ---
    def fn_fire_breath(u):
        p = make_stance_base()
        if u < 0.26:
            # Anticipation: coil neck & chest BACK inhaling fiery plasma charge!
            t = u / 0.26
            s = t * t * (3.0 - 2.0 * t)
            coil = s
            blast = 0.0
            sweep_yaw = 0.0
        elif u < 0.80:
            # Sustained Sweeping Inferno Blast: extend neck powerfully forward at Z~60m, 56° gaping jaws, sweep L -> R -> Center!
            t_in = min(1.0, (u - 0.26) / 0.08)
            s_in = t_in * t_in * (3.0 - 2.0 * t_in)
            coil = 1.0 - s_in
            blast = s_in
            sw_u = (u - 0.26) / 0.54
            sweep_yaw = math.sin(sw_u * math.tau) * 22.0  # Dramatic sweeping flame arc across opposing 88.5m Robo!
        else:
            t = (u - 0.80) / 0.20
            s = t * t * (3.0 - 2.0 * t)
            coil = 0.0
            blast = 1.0 - s
            sweep_yaw = 0.0

        vib = math.sin(u * math.tau * 12.0) * 1.4 * blast
        # Balanced commanding lean (~+20° torso total) counter-arched cleanly by Neck2..Head (-21° total)
        # -> Head stays towering at Z≈60–65m, Bone_Muzzle_Fire aims level-forward (Muzzle_dir.z ≈ -0.10..-0.18)!
        add_pit = 3.5 - coil * 6.5 + blast * 4.5
        p["Add"]        = ((0.0, 0.5 + coil * 2.2 - blast * 1.6, -1.8 - coil * 2.0 - blast * 1.2), (add_pit, 0.0, sweep_yaw * 0.22))
        p["Upperbody"]  = (None, (3.0 - coil * 7.5 + blast * 4.0, 0.0, sweep_yaw * 0.25))
        p["Upperbody2"] = (None, (3.5 - coil * 6.5 + blast * 4.0, 0.0, sweep_yaw * 0.26))
        p["Neck1"]      = (None, (-6.5 * coil + 3.0 * blast + vib * 0.4, 0.0, sweep_yaw * 0.26))
        p["Neck2"]      = (None, (-6.0 * coil - 3.5 * blast,             0.0, sweep_yaw * 0.26))
        p["Neck3"]      = (None, (-4.0 * coil - 6.0 * blast,             0.0, sweep_yaw * 0.24))
        p["Neck4"]      = (None, ( 2.5 * coil - 6.5 * blast,             0.0, sweep_yaw * 0.22))
        p["Head"]       = (None, ( 5.0 * coil - 6.5 * blast + vib * 0.5, 0.0, sweep_yaw * 0.24))
        # Gaping 56° roaring dragon furnace jaws during sustained fire torrent!
        p["LowerJaw"]   = (None, (8.0 + coil * 14.0 + blast * 36.0 + vib, 0.0, 0.0))
        p["UpperJaw"]   = (None, (-2.0 - blast * 14.0, 0.0, 0.0))
        # Arms braced back & flared wide against fire-breath recoil!
        set_arms_balanced(
            p,
            (12.0 + coil * 10.0 - blast * 20.0, -14.0 - blast * 22.0,  10.0 + blast * 12.0),
            (12.0 + coil * 10.0 - blast * 20.0,  14.0 + blast * 22.0, -10.0 - blast * 12.0),
            (-24.0 - coil * 12.0 + blast * 10.0, 0.0, -8.0),
            (-24.0 - coil * 12.0 + blast * 10.0, 0.0,  8.0),
            pauldron_roll=6.0 + blast * 6.5,
        )
        add_tail_wave(p, u * math.tau * 2.5, amp_yaw=11.0, amp_pitch=1.5, base_pitch=3.2, bias_yaw=-sweep_yaw * 0.14, add_pitch_deg=add_pit)
        add_whisker_flow(p, u * math.tau * 5.0, blow_back=20.0 * blast + 4.0, amp=8.0 * blast + 3.5)
        return p

    # --- 5) AN_Dragon_Fireball_Spit (48f, 1.6s — Explosive Magma Fireball Snap!) ---
    def fn_fireball(u):
        p = make_stance_base()
        if u < 0.36:
            s = (u / 0.36) ** 2
            coil, snap = s, 0.0
        elif u < 0.56:
            t = (u - 0.36) / 0.20
            s = math.sin(t * math.pi * 0.5)
            coil, snap = 1.0 - s, s
        else:
            t = (u - 0.56) / 0.44
            s = t * t * (3.0 - 2.0 * t)
            coil, snap = 0.0, 1.0 - s
        add_pit = 3.5 - coil * 7.0 + snap * 6.5
        p["Add"]        = ((0.0, 0.5 + coil * 2.0 - snap * 2.2, -1.8 - coil * 1.8), (add_pit, 0.0, 0.0))
        p["Upperbody"]  = (None, (3.0 - coil * 7.5 + snap * 6.0, 0.0, 0.0))
        p["Upperbody2"] = (None, (3.5 - coil * 6.0 + snap * 5.0, 0.0, 0.0))
        p["Neck1"]      = (None, (-8.0 * coil + 4.0 * snap, 0.0, 0.0))
        p["Neck2"]      = (None, (-7.0 * coil - 2.0 * snap, 0.0, 0.0))
        p["Neck3"]      = (None, (-4.0 * coil - 5.0 * snap, 0.0, 0.0))
        p["Neck4"]      = (None, ( 4.0 * coil - 6.0 * snap, 0.0, 0.0))
        p["Head"]       = (None, ( 6.0 * coil - 6.0 * snap, 0.0, 0.0))
        p["LowerJaw"]   = (None, ( 8.0 + coil * 10.0 + snap * 36.0, 0.0, 0.0))
        p["UpperJaw"]   = (None, (-2.0 - snap * 11.0, 0.0, 0.0))
        set_arms_balanced(
            p,
            (12.0 - snap * 20.0, -14.0 - snap * 16.0,  10.0),
            (12.0 - snap * 20.0,  14.0 + snap * 16.0, -10.0),
            (-24.0, 0.0, -8.0), (-24.0, 0.0, 8.0),
            pauldron_roll=6.0 + snap * 5.5,
        )
        add_tail_wave(p, u * math.tau * 1.5, amp_yaw=11.0, amp_pitch=1.5, base_pitch=3.0, add_pitch_deg=add_pit)
        add_whisker_flow(p, u * math.tau * 3.0, blow_back=16.0 * snap + 3.0, amp=6.5)
        return p

    # --- 6) AN_Dragon_Claw_Slash (54f, 1.8s — Heavy Right-Claw Sweep + Tail Whip!) ---
    def fn_claw(u):
        p = make_stance_base()
        if u < 0.35:
            s = (u / 0.35) ** 2
            tw = -26.0 * s
            arm_r = (-34.0 * s, 30.0 * s, -22.0 * s)
            arm_l = ( 18.0 * s, -14.0, 12.0)
            jaw = 12.0 + 14.0 * s
        elif u < 0.62:
            t = (u - 0.35) / 0.27
            s = t * t * (3.0 - 2.0 * t)
            tw = -26.0 + 62.0 * s
            arm_r = (-34.0 + 78.0 * s, 30.0 - 50.0 * s, -22.0 + 54.0 * s)
            arm_l = ( 18.0 - 26.0 * s, -20.0, 14.0)
            jaw = 26.0 + 14.0 * math.sin(t * math.pi)
        else:
            t = (u - 0.62) / 0.38
            s = t * t * (3.0 - 2.0 * t)
            tw = 36.0 * (1.0 - s)
            arm_r = (44.0 * (1.0 - s) + 12.0 * s, -20.0 * (1.0 - s) + 14.0 * s, 32.0 * (1.0 - s) - 8.0 * s)
            arm_l = (-8.0 * (1.0 - s) + 12.0 * s, -14.0, 8.0)
            jaw = 26.0 * (1.0 - s) + 8.0 * s
        add_pit = 5.5
        p["Add"]        = ((0.0, 0.5 - abs(tw) * 0.04, -2.0), (add_pit, 0.0, tw * 0.32))
        p["Upperbody"]  = (None, (4.5, 0.0, tw * 0.42))
        p["Upperbody2"] = (None, (4.0, 0.0, tw * 0.38))
        p["Neck1"]      = (None, ( 0.0, 0.0, -tw * 0.32))
        p["Neck2"]      = (None, (-1.0, 0.0, -tw * 0.28))
        p["Head"]       = (None, ( 1.0, 0.0, -tw * 0.32))
        p["LowerJaw"]   = (None, (jaw, 0.0, 0.0))
        set_arms_balanced(p, arm_l, arm_r, (-24.0, 0.0, -8.0), (-16.0, 0.0, 10.0), pauldron_roll=8.0)
        add_tail_wave(p, u * math.tau * 2.0, amp_yaw=13.0, amp_pitch=1.5, base_pitch=2.5, bias_yaw=-tw * 0.25, add_pitch_deg=add_pit)
        add_whisker_flow(p, u * math.tau * 3.0, blow_back=8.0, amp=6.5)
        return p

    # --- 7) AN_Dragon_Hit_Stagger (36f, 1.2s — Heavy Tokusatsu Impact Recoil, 0 Tail Clip!) ---
    def fn_stagger(u):
        p = make_stance_base()
        hit = math.sin(min(1.0, u / 0.30) * math.pi * 0.5) if u < 0.30 else max(0.0, 1.0 - ((u - 0.30) / 0.70) ** 1.4)
        add_pit = 3.5 - hit * 10.5
        p["Add"]        = ((0.0, 0.5 + hit * 3.8, -1.8 - hit * 2.6), (add_pit, hit * 4.5, hit * 7.5))
        p["Upperbody"]  = (None, (3.0 - hit * 12.0, hit * 3.5, hit * 9.0))
        p["Upperbody2"] = (None, (3.5 - hit * 11.0, 0.0, hit * 7.5))
        p["Neck1"]      = (None, (-hit * 10.0, 0.0, -hit * 5.5))
        p["Neck2"]      = (None, (-hit *  8.0, 0.0, -hit * 5.5))
        p["Neck3"]      = (None, (-hit *  6.0, 0.0, -hit * 4.5))
        p["Head"]       = (None, (-hit *  9.0, 0.0,  hit * 7.0))
        p["LowerJaw"]   = (None, (8.0 + hit * 32.0, 0.0, 0.0))
        set_arms_balanced(
            p,
            (12.0 - hit * 30.0, -14.0 - hit * 24.0,  8.0 + hit * 18.0),
            (12.0 - hit * 26.0,  14.0 + hit * 20.0, -8.0 - hit * 16.0),
            (-22.0, 0.0, -8.0), (-22.0, 0.0, 8.0),
            pauldron_roll=6.0 + hit * 6.0,
        )
        add_tail_wave(p, u * math.tau * 2.5, amp_yaw=14.0 * hit + 6.0, amp_pitch=1.5, base_pitch=3.5, add_pitch_deg=add_pit)
        add_whisker_flow(p, u * math.tau * 4.0, blow_back=14.0 * hit + 3.0, amp=9.0 * hit + 3.0)
        return p

    # --- 8) AN_Dragon_Death_Collapse (72f, 2.4s — Dramatic Grounded Tokusatsu Kaiju Slump-Collapse, 0.00m Floor / Clean Ankles!) ---
    def fn_death(u):
        p = make_stance_base()
        # Continuous smooth agony-recoil weight (reaches peak at u=0.30, eases seamlessly into deep hunched collapse!)
        if u < 0.30:
            s_hit = (u / 0.30) ** 1.4
            s_col = 0.0
        else:
            t = min(1.0, (u - 0.30) / 0.54)
            s_col = t * t * (3.0 - 2.0 * t)
            s_hit = 1.0 - s_col

        # Keep Add.z >= -9.8m (Phase 1 peak -3.8m -> Phase 2 peak -9.8m) so Tail1 ventral belly clears Z=0.00m
        # AND legs stay cleanly bent with natural <=48° ankle posture (zero horizontal-shin clipping!)
        add_pit = 3.5 - 10.5 * s_hit + 24.0 * s_col
        add_x   = 1.6 * s_col
        add_y   = 0.5 + 2.4 * s_hit - 4.2 * s_col
        add_z   = -1.8 - 2.0 * s_hit - 8.0 * s_col
        add_rl  = 4.0 * s_hit + 10.0 * s_col
        add_yw  = 5.5 * s_hit - 9.0 * s_col

        p["Add"]        = ((add_x, add_y, add_z), (add_pit, add_rl, add_yw))
        # Feet planted firmly & cleanly on asphalt (pitch=0 deg -> 0 toe clip, compact stride -> <=48° ankle bend!)
        p["FootIK.L"]   = (( 1.7 + 0.8 * s_col,  0.8 + 2.6 * s_col, 0.0), (0.0, 0.0,  11.0))
        p["FootIK.R"]   = ((-1.7 - 0.8 * s_col,  0.8 + 2.6 * s_col, 0.0), (0.0, 0.0, -11.0))
        p["KneeIK.L"]   = (( 2.8 + 1.2 * s_col, -2.5 - 3.6 * s_col, -1.5 * s_col), None)
        p["KneeIK.R"]   = ((-2.8 - 1.2 * s_col, -2.5 - 3.6 * s_col, -1.5 * s_col), None)

        # Deep dramatic kaiju forward collapse hunch across spine + long dragon neck slumping down-right!
        p["Upperbody"]  = (None, (3.0 - 11.0 * s_hit + 16.0 * s_col, 3.0 * s_hit + 6.0 * s_col, 4.5 * s_hit - 6.0 * s_col))
        p["Upperbody2"] = (None, (3.5 - 10.0 * s_hit + 14.0 * s_col, 0.0, 3.5 * s_hit - 5.5 * s_col))
        p["Neck1"]      = (None, (-9.0 * s_hit + 11.0 * s_col, 0.0, -7.5 * s_col))
        p["Neck2"]      = (None, (-8.0 * s_hit +  8.0 * s_col, 0.0, -7.5 * s_col))
        p["Neck3"]      = (None, (-4.0 * s_hit +  4.0 * s_col, 0.0, -6.5 * s_col))
        p["Neck4"]      = (None, (-2.0 * s_hit +  0.0 * s_col, 0.0, -5.5 * s_col))
        p["Head"]       = (None, (-9.0 * s_hit -  5.0 * s_col, 16.0 * s_col, -6.5 * s_col))
        p["LowerJaw"]   = (None, (8.0 + 36.0 * s_hit + 24.0 * s_col, 0.0, 0.0))
        p["UpperJaw"]   = (None, (-2.0 - 10.0 * s_hit - 4.0 * s_col, 0.0, 0.0))

        # Claws reel back in agony then hang limp & wide outward clear of the slumped head & knees!
        set_arms_balanced(
            p,
            (12.0 - 30.0 * s_hit + 18.0 * s_col, -14.0 - 24.0 * s_hit - 22.0 * s_col,  8.0 + 16.0 * s_hit + 10.0 * s_col),
            (12.0 - 30.0 * s_hit + 20.0 * s_col,  14.0 + 24.0 * s_hit + 24.0 * s_col, -8.0 - 16.0 * s_hit - 10.0 * s_col),
            (-24.0 - 8.0 * s_col, 0.0, -8.0),
            (-24.0 - 8.0 * s_col, 0.0,  8.0),
            pauldron_roll=6.0 + 5.5 * s_hit + 3.0 * s_col,
        )
        # Continuous floor-safe tail compensation (accounts for BOTH Add pitch AND Add.z hip drop across ALL 72 frames!)
        drop_comp = max(0.0, -add_z - 1.8) * 1.45
        pitch_comp = max(0.0, 5.0 - add_pit)
        for ti in range(1, 13):
            tf = float(ti - 1) / 11.0
            if ti == 1:
                tpit = 3.5 + pitch_comp * 0.85 + drop_comp * 0.65 - 1.5 * s_col
            elif ti == 2:
                tpit = 3.2 + pitch_comp * 0.55 + drop_comp * 0.45 + 1.5 * s_col
            elif ti == 3:
                tpit = 2.4 + pitch_comp * 0.30 + drop_comp * 0.25 + 1.0 * s_col
            elif ti <= 6:
                tpit = 0.8 - 1.2 * s_col
            else:
                tpit = 0.4 - 0.8 * s_col
            tyaw = math.sin(u * math.tau * 2.0 - ti * 0.50) * (12.0 * s_hit + 3.0 * (1.0 - s_col)) + (5.0 * math.sin(tf * math.pi) + 2.5) * s_col
            p[f"Tail{ti}"] = (None, (tpit, 0.0, tyaw))
        add_whisker_flow(p, u * math.tau * 2.0, blow_back=6.0, amp=4.0)
        return p

    anims = [
        ("AN_Dragon_Idle_Breath",    90, fn_idle,        True),
        ("AN_Dragon_Walk_Stomp",     48, fn_walk,        True),
        ("AN_Dragon_Roar_Intro",     72, fn_roar,        False),
        ("AN_Dragon_Fire_Breath",    90, fn_fire_breath, False),
        ("AN_Dragon_Fireball_Spit",  48, fn_fireball,    False),
        ("AN_Dragon_Claw_Slash",     54, fn_claw,        False),
        ("AN_Dragon_Hit_Stagger",    36, fn_stagger,     False),
        ("AN_Dragon_Death_Collapse", 72, fn_death,       False),
    ]
    for nm, nf, fn, is_lp in anims:
        build_procedural_action(nm, nf, fn, is_lp)
    arm.animation_data.action = None
    zero_pose()

    # 6b. Mathematical Full-Action Floor & Muzzle Audit (Across ALL 8 NLA Actions!)
    print("=== MATHEMATICAL RIG & FLOOR AUDIT (ALL 8 ACTIONS) ===")
    deps_audit = bpy.context.evaluated_depsgraph_get()
    for nm, nf, _, _ in anims:
        for trk in arm.animation_data.nla_tracks:
            trk.mute = True
        arm.animation_data.action = bpy.data.actions[nm]
        worst_z = 999.0
        worst_fr = 1
        max_z_all = -999.0
        max_foot_minz = -999.0
        sample_frames = sorted(set(list(range(1, nf + 1, 6)) + [1, nf // 2, nf]))
        for fr in sample_frames:
            scene.frame_set(fr)
            bpy.context.view_layer.update()
            ev = hero_mesh.evaluated_get(deps_audit)
            me = ev.to_mesh()
            zs = [(ev.matrix_world @ v.co).z for v in me.vertices]
            ev.to_mesh_clear()
            fz = min(zs)
            if fz < worst_z:
                worst_z = fz
                worst_fr = fr
            max_z_all = max(max_z_all, max(zs))
            # Check planted foot (min of Foot.L and Foot.R head/tail world Z)
            flz = min((arm.matrix_world @ arm.pose.bones["Foot.L"].head).z, (arm.matrix_world @ arm.pose.bones["Foot.L"].tail).z)
            frz = min((arm.matrix_world @ arm.pose.bones["Foot.R"].head).z, (arm.matrix_world @ arm.pose.bones["Foot.R"].tail).z)
            max_foot_minz = max(max_foot_minz, min(flz, frz))
        # Check muzzle aim at mid-frame for Fire Breath
        extra = ""
        if nm == "AN_Dragon_Fire_Breath":
            scene.frame_set(44)
            bpy.context.view_layer.update()
            pb_m = arm.pose.bones["Bone_Muzzle_Fire"]
            mh = arm.matrix_world @ pb_m.head
            mt = arm.matrix_world @ pb_m.tail
            md = (mt - mh).normalized()
            extra = f" | f44 Muzzle=({mh.x:+.1f},{mh.y:+.1f},{mh.z:+.1f}) dir=({md.x:+.2f},{md.y:+.2f},{md.z:+.2f})"
        print(f"  AUDIT {nm:25s}: worstZ={worst_z:+6.2f}m (@f{worst_fr:02d}) maxZ={max_z_all:5.2f}m plantedFootMaxZ={max_foot_minz:+5.2f}m{extra}")
    arm.animation_data.action = None
    zero_pose()
    scene.frame_set(1)
    bpy.context.view_layer.update()

    # Save clean master rig blend file
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"SAVED MASTER RIG: {OUT_BLEND} ({len(anims)} NLA animations)")

    # 7. Export Baked-IK Game-Ready GLB (`assets/models/boss_daijinryuu.glb`)!
    # Unmute ALL NLA tracks & force-sample IK constraints cleanly at 30fps for Godot 4.8!
    for trk in arm.animation_data.nla_tracks:
        trk.mute = False
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    hero_mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_materials="EXPORT",
        export_image_format="WEBP",
        export_image_quality=88,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_step=1,
        export_bake_animation=True,
        export_skins=True,
        export_all_influences=False,
        export_extras=False,
    )
    print(f"EXPORTED GLB: {OUT_GLB} ({os.path.getsize(OUT_GLB) / 1e6:.2f} MB)")

    # 8. Render 6-Panel Cycles Rig & Animation QA Sheet!
    scene.render.engine = "CYCLES"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    free_mib = 0
    try:
        out = subprocess.check_output(["nvidia-smi", "--query-gpu=memory.free", "--format=csv,noheader,nounits"], text=True).strip()
        free_mib = int(out.splitlines()[0].strip())
    except Exception:
        free_mib = 0
    cp = bpy.context.preferences.addons["cycles"].preferences
    if free_mib >= 1200:
        cp.compute_device_type = "CUDA"
        cp.get_devices()
        for d in cp.devices:
            d.use = (d.type == "CUDA")
        scene.cycles.device = "GPU"
        scene.cycles.samples = 28
    else:
        cp.compute_device_type = "NONE"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_use_gpu = False
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.view_settings.view_transform = "AgX"

    # Studio World + 3-Point Tokusatsu Kaiju Lighting + Ground Grid Plane
    scene.world = bpy.data.worlds.new("DragonQAWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.04, 0.06, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 0.65

    bpy.ops.mesh.primitive_plane_add(size=360.0, location=(0.0, 20.0, -0.02))
    gnd = bpy.context.active_object
    mg = bpy.data.materials.new("GroundQA")
    mg.use_nodes = True
    bsg = next(n for n in mg.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsg.inputs["Base Color"].default_value = (0.08, 0.09, 0.11, 1.0)
    bsg.inputs["Roughness"].default_value = 0.78
    gnd.data.materials.append(mg)

    def add_area(nm, pos, tgt, en, sz, col=(1, 1, 1)):
        ld = bpy.data.lights.new(nm, "AREA")
        ld.energy = en; ld.size = sz; ld.color = col
        lo = bpy.data.objects.new(nm, ld)
        scene.collection.objects.link(lo)
        lo.location = pos
        lo.rotation_euler = (Vector(tgt) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()

    add_area("Key",  ( 95, -125, 115), (0, 0, 42), 520000, 45, (1.0, 0.96, 0.90))
    add_area("Fill", (-110, -85,  65), (0, 0, 42), 220000, 55, (0.72, 0.86, 1.0))
    add_area("Rim",  (  10, 130, 105), (0, 15, 42), 340000, 50, (1.0, 0.72, 0.42))

    cam_d = bpy.data.cameras.new("QACam")
    cam_d.clip_start = 0.5; cam_d.clip_end = 1500.0
    cam = bpy.data.objects.new("QACam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    def eval_act(act_name, frame):
        for trk in arm.animation_data.nla_tracks:
            trk.mute = True
        arm.animation_data.action = bpy.data.actions.get(act_name) if act_name else None
        if act_name is None:
            zero_pose()
        scene.frame_set(frame)
        bpy.context.view_layer.update()

    shots = [
        ("dr_01_front34",    None,                       1,  Vector(( 74, -108, 52)), Vector((0,  4, 42)), 46),
        ("dr_02_side90",     None,                       1,  Vector((168,   28, 44)), Vector((0, 28, 38)), 42),
        ("dr_03_walk_stomp", "AN_Dragon_Walk_Stomp",    12,  Vector(( 88, -112, 42)), Vector((0,  4, 34)), 46),
        ("dr_04_fire_jaw",   "AN_Dragon_Fire_Breath",   44,  None,                    None,               52),
        ("dr_05_roar_intro", "AN_Dragon_Roar_Intro",    34,  Vector(( 82, -120, 47)), Vector((0,  0, 44)), 44),
        ("dr_06_death_ko",   "AN_Dragon_Death_Collapse",64,  Vector(( 98, -125, 52)), Vector((0, 10, 28)), 46),
    ]
    for tag, anm, fr, loc, tgt, lens in shots:
        eval_act(anm, fr)
        if loc is None:
            # Dynamically frame the roaring wide-open jaw, eyes, antlers & sweeping neck from hero front-3/4!
            hd_w = arm.matrix_world @ arm.pose.bones["Head"].head
            mz_w = arm.matrix_world @ arm.pose.bones["Bone_Muzzle_Fire"].head
            tgt = hd_w.lerp(mz_w, 0.45) + Vector((0.0, 0.0, -2.5))
            loc = tgt + Vector((44.0, -62.0, 6.0))
        cam.location = loc
        cam.rotation_euler = (tgt - loc).to_track_quat("-Z", "Y").to_euler()
        cam_d.lens = lens
        outp = os.path.join(QA_DIR, f"{tag}.png")
        scene.render.filepath = outp
        try:
            bpy.ops.render.render(write_still=True)
        except RuntimeError:
            scene.cycles.device = "CPU"
            scene.cycles.samples = 14
            bpy.ops.render.render(write_still=True)
        print("RENDERED:", outp)
    print("DRAGON_RIG_AND_CYCLES_QA_OK")


def stitch_qa():
    from PIL import Image, ImageDraw, ImageFont
    tiles = [
        ("dr_01_front34.png",    "1. DAIJINRYUU 82M · REST FRONT-3/4 (2K ALBEDO + NORMAL)"),
        ("dr_02_side90.png",     "2. FULL 133M SNOUT-TO-TAIL SIDE 90° (GROUNDED Z=0.0m)"),
        ("dr_03_walk_stomp.png", "3. AN_Dragon_Walk_Stomp · IK FOOT STOMP + TAIL WAVE"),
        ("dr_04_fire_jaw.png",   "4. AN_Dragon_Fire_Breath · 56° WIDE JAW + SWEPT NECK"),
        ("dr_05_roar_intro.png", "5. AN_Dragon_Roar_Intro · TOWERING SKYWARD ROAR"),
        ("dr_06_death_ko.png",   "6. AN_Dragon_Death_Collapse · KAIJU DEFEAT COLLAPSE"),
    ]
    W, H, HDR = 640, 640, 32
    sheet = Image.new("RGB", (W * 3, (H + HDR) * 2), (10, 14, 22))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 14)
    except Exception:
        font = ImageFont.load_default()
    for idx, (fn, lbl) in enumerate(tiles):
        r, c = divmod(idx, 3)
        x0, y0 = c * W, r * (H + HDR)
        draw.rectangle([x0, y0, x0 + W, y0 + HDR], fill=(16, 28, 48))
        draw.text((x0 + 10, y0 + 8), lbl, fill=(255, 214, 92), font=font)
        sheet.paste(Image.open(os.path.join(QA_DIR, fn)).convert("RGB"), (x0, y0 + HDR))
    out = os.path.join(QA_DIR, "qa_dragon_rig_anims.png")
    sheet.save(out)
    print(f"SAVED {out} ({os.path.getsize(out)} bytes, {sheet.size})")


if __name__ == "__main__":
    if "--stitch" in sys.argv:
        stitch_qa()
    else:
        run_blender()
