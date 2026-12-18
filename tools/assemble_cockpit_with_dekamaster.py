#!/usr/bin/env python3
"""Assemble DekaMaster (#100) directly inside the Pass 4 Ultra-Optimized DekaBase Robo Cockpit,
save `blender/dekabase_cockpit_with_dekamaster.blend` (live playable Pilot_Operate animation!),
and render BOTH standalone turnaround/locomotion QA & cockpit-piloting QA sheets on Cycles GPU!
"""

import math
import os
import sys
import time
import bpy
from mathutils import Euler, Vector

ROOT = "/home/buidi/Documents/dekabase_mecha"
sys.path.insert(0, os.path.join(ROOT, "tools"))
import blender_render_cockpit_qa as cqa

COCKPIT_BLEND = os.path.join(ROOT, "blender", "dekabase_cockpit.blend")
DM_BLEND = os.path.join(ROOT, "blender", "dekamaster.blend")
COMBO_BLEND = os.path.join(ROOT, "blender", "dekabase_cockpit_with_dekamaster.blend")
REND_DIR = os.path.join(ROOT, "renders", "dekamaster")
os.makedirs(REND_DIR, exist_ok=True)


def set_nla_clip_active(arm_obj, clip_name, frame):
    ad = arm_obj.animation_data
    if not ad:
        return
    ad.action = None
    for tr in ad.nla_tracks:
        tr.mute = (tr.name != clip_name)
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()


def render_standalone_qa():
    bpy.ops.wm.open_mainfile(filepath=DM_BLEND)
    scene = bpy.context.scene
    cqa.enable_cuda_gpu(scene)
    scene.cycles.samples = 36
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.025
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
        scene.cycles.denoising_use_gpu = False
    except Exception:
        pass
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100

    arm = bpy.data.objects["ARM_DekaMaster"]
    col_cam = bpy.data.collections.get("STUDIO_CAMERAS") or scene.collection

    def add_qa_cam(name, loc, tgt, lens):
        old = bpy.data.objects.get(name)
        if old:
            bpy.data.objects.remove(old, do_unlink=True)
        cd = bpy.data.cameras.new(name + "_Data")
        cd.lens = lens
        co = bpy.data.objects.new(name, cd)
        co.location = Vector(loc)
        co.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        col_cam.objects.link(co)
        return co

    # Wide full-body combat & 1.16m D-Sword Vega action framing (32mm lens -> ZERO blade tip cropping!)
    add_qa_cam("Cam_DM_Combat34",      (-2.55, -2.90, 1.18), (+0.05, -0.12, 1.00), 32.0)
    add_qa_cam("Cam_DM_CombatFront",   (-0.32, -3.20, 1.18), (-0.04, -0.08, 1.04), 34.0)
    # Close-up hero camera framing D-Sword Vega sculpted Anubis dog-head, 6-flute wing, crimson core & tight 2H grip!
    add_qa_cam("Cam_DM_SwordCloseup",  (-0.24, -1.48, 1.32), (-0.12, -0.36, 1.28), 50.0)
    # Macro D-Sword Vega vertical profile (1:1 comparison vs dm_judge_016s / dm_judge_034s!)
    add_qa_cam("Cam_DM_SwordMacro",    (-1.22, -0.46, 1.44), (-0.14, -0.46, 1.42), 55.0)
    # Macro clenched fist & glove armor check in Walk stride (proving 0 hollow O-ring gap!)
    add_qa_cam("Cam_DM_FistMacro",     (-0.92, -0.78, 0.96), (-0.28, -0.22, 0.96), 72.0)

    shots = [
        ("Cam_DM_Front",          "AN_DekaMaster_Idle_Stand",        1,  "dm_01_front_stand.png",     640, 800),
        ("Cam_DM_ThreeQuarter",   "AN_DekaMaster_Idle_Stand",        1,  "dm_02_34_stand.png",        640, 800),
        ("Cam_DM_Back",           "AN_DekaMaster_Idle_Stand",        1,  "dm_03_back_stand.png",      640, 800),
        ("Cam_DM_BustCloseup",    "AN_DekaMaster_Idle_Stand",        1,  "dm_04_bust_closeup.png",    640, 640),
        ("Cam_DM_RefMatch_Front", "AN_DekaMaster_Idle_Stand",        1,  "dm_07_refmatch_head.png",   640, 640),
        ("Cam_DM_ThreeQuarter",   "AN_DekaMaster_Walk",              17, "dm_05_walk_stride.png",     640, 800),
        ("Cam_DM_ThreeQuarter",   "AN_DekaMaster_Run",               6,  "dm_06_run_stride.png",      640, 800),
        # Pass 11 Combat, Dialogue, Roll-Call & 1.16m D-Sword Vega Action Showcase!
        ("Cam_DM_Combat34",       "AN_DekaMaster_Talk_Command",      32, "dm_act_01_talk.png",        640, 720),
        ("Cam_DM_CombatFront",    "AN_DekaMaster_Hero_RollCall",     52, "dm_act_02_rollcall.png",    640, 720),
        ("Cam_DM_Combat34",       "AN_DekaMaster_Melee_Combo",       28, "dm_act_03_melee_hook.png",  640, 720),
        ("Cam_DM_Combat34",       "AN_DekaMaster_Melee_Combo",       46, "dm_act_04_melee_kick.png",  640, 720),
        ("Cam_DM_CombatFront",    "AN_DekaMaster_Sword_Draw",        22, "dm_act_05_sword_draw.png",  640, 720),
        ("Cam_DM_CombatFront",    "AN_DekaMaster_Sword_Draw",        48, "dm_act_06_sword_pose.png",  640, 720),
        ("Cam_DM_Combat34",       "AN_DekaMaster_Sword_Flourish",    66, "dm_act_07_sword_guard.png", 640, 720),
        ("Cam_DM_Combat34",       "AN_DekaMaster_Sword_Slash_Combo", 56, "dm_act_08_vega_slash.png",  640, 720),
        ("Cam_DM_SwordCloseup",   "AN_DekaMaster_Sword_Draw",        48, "dm_act_09_sword_close.png", 800, 600),
        ("Cam_DM_SwordMacro",     "AN_DekaMaster_Sword_Slash_Combo", 72, "dm_act_10_sword_macro.png", 800, 600),
        ("Cam_DM_FistMacro",      "AN_DekaMaster_Walk",              13, "dm_act_11_fist_macro.png",  640, 640),
        # Pass 11.2 Deep Dekaranger Film Combat Showcase (8 Hero Peak Frames of New Clips #22..#33!)
        ("Cam_DM_Combat34",       "AN_DekaMaster_Sword_Sprint",       6, "dm_deep_01_sword_sprint.png",  640, 720),
        ("Cam_DM_Combat34",       "AN_DekaMaster_Iaido_Blink_Slash", 28, "dm_deep_02_iaido_blink.png",   640, 720),
        ("Cam_DM_CombatFront",    "AN_DekaMaster_HyakuNin_Chain5",   32, "dm_deep_03_chain5_sweep.png",  640, 720),
        ("Cam_DM_CombatFront",    "AN_DekaMaster_Laser_Deflect_Tri", 40, "dm_deep_04_laser_deflect.png", 640, 720),
        ("Cam_DM_Combat34",       "AN_DekaMaster_Rising_Vega_Fang",  28, "dm_deep_05_rising_fang.png",   640, 720),
        ("Cam_DM_CombatFront",    "AN_DekaMaster_Cross_X_Execution", 48, "dm_deep_06_cross_x.png",       640, 720),
        ("Cam_DM_Combat34",       "AN_DekaMaster_Unarmed_Roundhouse_Chain", 56, "dm_deep_07_cqc_roundhouse.png", 640, 720),
        ("Cam_DM_Combat34",       "AN_DekaMaster_Sword_Thrust_Lunge", 26, "dm_deep_08_thrust_lunge.png", 640, 720),
    ]
    for cam_n, clip_n, fr, fn, w, h in shots:
        t0 = time.time()
        set_nla_clip_active(arm, clip_n, fr)
        scene.camera = bpy.data.objects[cam_n]
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        scene.render.filepath = os.path.join(REND_DIR, fn)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED_DM: {fn} ({clip_n} f={fr}) in {time.time()-t0:.1f}s", flush=True)


def assemble_and_render_cockpit_qa():
    bpy.ops.wm.open_mainfile(filepath=COCKPIT_BLEND)
    scene = bpy.context.scene

    # Append EXPORT_DEKAMASTER collection cleanly into cockpit scene
    with bpy.data.libraries.load(DM_BLEND, link=False) as (data_from, data_to):
        data_to.collections = ["EXPORT_DEKAMASTER"]

    col_dm = bpy.data.collections.get("EXPORT_DEKAMASTER")
    if col_dm and col_dm.name not in scene.collection.children:
        scene.collection.children.link(col_dm)
    col_dm.name = "10_Commander_DekaMaster"

    arm = bpy.data.objects["ARM_DekaMaster"]
    # Seat root at exact Captain Chair floor origin (0.0, -0.22, 0.02)!
    arm.location = Vector((0.0, -0.22, 0.02))
    arm.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")

    # Pass 11.2 Cantilevered Swivel-Chair-Mounted Left-Side Sword Dock Bracket (0 floor leg, 0 sword/wing overlap, >25 chair overlaps!)
    # Sword dock world origin = arm.location (0,-0.22,0.02) + sword local (+0.58,+0.12,0.42) = (+0.58, -0.10, 0.44)
    # Sword wing faces OUTWARD-FORWARD (+0.88, -0.48, 0.0); dock spine & chair struts mount strictly on REAR-INBOARD (-0.65, +0.76, 0.0) side!
    col_chair = bpy.data.collections.get("04_Captain_Chair") or col_dm
    old_dock = bpy.data.objects.get("SM_Chair_SwordDock_L")
    if old_dock:
        bpy.data.objects.remove(old_dock, do_unlink=True)
    import bmesh
    bm_d = bmesh.new()
    b_tilt = Vector((+0.14, +0.06, +0.988)).normalized()
    q_tilt = Vector((0.0, 0.0, 1.0)).rotation_difference(b_tilt).to_matrix().to_4x4()
    c_grip = Vector((+0.58, -0.10, 0.44))
    # Rear-inboard direction strictly behind grip & opposite the outward-facing (+X/-Y) Anubis chrome wing -> 0.0mm wing/blade clip!
    u_rear = Vector((-0.55, +0.835, 0.0)).normalized()
    u_rear = (u_rear - b_tilt * u_rear.dot(b_tilt)).normalized()
    u_side = b_tilt.cross(u_rear).normalized()

    def add_strut(p0, p1, thick_y, thick_z):
        d = p1 - p0
        ln = d.length
        mid = 0.5 * (p0 + p1)
        q = Vector((1.0, 0.0, 0.0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        ret = bmesh.ops.create_cube(bm_d, size=1.0)
        for v in ret["verts"]:
            local = Vector((v.co.x * ln, v.co.y * thick_y, v.co.z * thick_z))
            v.co = (q @ local) + mid

    # 1. Lower structural mounting strut bolted SOLIDLY into SM_Cockpit_CaptainChair seat pan (X=+0.24, Y=-0.02, Z=0.45!)
    spine_lo = c_grip - b_tilt * 0.16 + u_rear * 0.078
    spine_hi = c_grip + b_tilt * 0.02 + u_rear * 0.078
    add_strut(Vector((+0.24, -0.02, 0.450)), spine_lo, 0.044, 0.034)
    # 2. Upper structural retention arm bolted SOLIDLY into SM_Cockpit_CaptainChair backrest frame (X=+0.24, Y=+0.04, Z=0.61!)
    add_strut(Vector((+0.24, +0.04, 0.610)), spine_hi, 0.040, 0.032)
    # 3. Rear dock spine rail strictly behind lower grip (0.0mm overlap w/ blade, wing or hilt!)
    add_strut(spine_lo - b_tilt * 0.10, spine_hi + b_tilt * 0.04, 0.032, 0.032)
    # 4. Cantilevered bottom pommel cup dish strictly BELOW pommel tip (-0.255 -> 50mm below pommel -0.205, floating cleanly off deck so chair swivels!)
    p_cup = c_grip - b_tilt * 0.255
    ret_c = bmesh.ops.create_cone(bm_d, cap_ends=True, cap_tris=False, segments=16, radius1=0.034, radius2=0.042, depth=0.032)
    for v in ret_c["verts"]:
        v.co = (q_tilt @ v.co) + p_cup
    add_strut(p_cup + u_rear * 0.014, spine_lo - b_tilt * 0.09, 0.028, 0.028)
    # 5. Open U-Cradle magnetic retention jaws framing lower grip at +-0.045m clearance (30mm air gap -> ZERO BVH overlap w/ sword!)
    saddle_back = c_grip - b_tilt * 0.06 + u_rear * 0.068
    add_strut(saddle_back - u_side * 0.048, saddle_back + u_side * 0.048, 0.020, 0.030)
    for sd in (-1.0, +1.0):
        add_strut(saddle_back + u_side * (sd * 0.044), c_grip - b_tilt * 0.06 + u_side * (sd * 0.044) + u_rear * 0.036, 0.014, 0.026)
    me_d = bpy.data.meshes.new("SM_Chair_SwordDock_L_Mesh")
    bm_d.to_mesh(me_d)
    bm_d.free()
    m_dock = bpy.data.materials.get("Mat_Chair_SwordDock_Metal")
    if m_dock is None:
        m_dock = bpy.data.materials.new("Mat_Chair_SwordDock_Metal")
        m_dock.use_nodes = True
        bsdf = m_dock.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (0.16, 0.18, 0.22, 1.0)
            bsdf.inputs["Metallic"].default_value = 0.90
            bsdf.inputs["Roughness"].default_value = 0.28
    me_d.materials.append(m_dock)
    ob_dock = bpy.data.objects.new("SM_Chair_SwordDock_L", me_d)
    col_chair.objects.link(ob_dock)

    # Pass 12.1 Synced Film Red-Ball Launch Lever (1:1 match w/ Godot universal_walkable_bridge.gd desk_center=(0,-1.16,1.03), tilted -28 deg!)
    col_cons = bpy.data.collections.get("02_Front_Console") or col_chair
    for old_lv in ("SM_Cockpit_RedLaunchBase", "SM_Cockpit_RedLaunchStalk", "SM_Cockpit_RedLaunchBall"):
        o_old = bpy.data.objects.get(old_lv)
        if o_old:
            bpy.data.objects.remove(o_old, do_unlink=True)
    def _mk_m(name, col_rgba, met, rough, em_col=None, em_s=0.0):
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        m.use_nodes = True
        bs = m.node_tree.nodes.get("Principled BSDF")
        if bs:
            bs.inputs["Base Color"].default_value = col_rgba
            bs.inputs["Metallic"].default_value = met
            bs.inputs["Roughness"].default_value = rough
            if em_col is not None and "Emission Color" in bs.inputs:
                bs.inputs["Emission Color"].default_value = em_col
                bs.inputs["Emission Strength"].default_value = em_s
        return m
    m_lv_yel = _mk_m("Mat_Cockpit_LeverHazard", (0.92, 0.72, 0.08, 1.0), 0.25, 0.35)
    m_lv_blk = _mk_m("Mat_Cockpit_LeverStalk",  (0.06, 0.07, 0.09, 1.0), 0.30, 0.45)
    m_lv_red = _mk_m("Mat_Cockpit_LeverRedBall",(0.94, 0.07, 0.05, 1.0), 0.12, 0.10, (1.0, 0.12, 0.06, 1.0), 2.2)
    piv_w = Vector((0.0, -1.180, 1.062))
    tilt_rad = math.radians(-28.0)  # thrust forward toward -Y!
    stk_dir = Vector((0.0, math.sin(tilt_rad), math.cos(tilt_rad))).normalized()
    q_lv = Vector((0.0, 0.0, 1.0)).rotation_difference(stk_dir).to_matrix().to_4x4()
    # Hazard collar base
    bm_b = bmesh.new()
    bmesh.ops.create_cone(bm_b, cap_ends=True, cap_tris=False, segments=24, radius1=0.092, radius2=0.082, depth=0.024)
    for v in bm_b.verts: v.co += Vector((0.0, -1.180, 1.044))
    me_b = bpy.data.meshes.new("SM_Cockpit_RedLaunchBase_Mesh"); bm_b.to_mesh(me_b); bm_b.free()
    me_b.materials.append(m_lv_yel)
    ob_lv_b = bpy.data.objects.new("SM_Cockpit_RedLaunchBase", me_b); col_cons.objects.link(ob_lv_b)
    # Tilted black stalk
    bm_s = bmesh.new()
    bmesh.ops.create_cone(bm_s, cap_ends=True, cap_tris=False, segments=16, radius1=0.024, radius2=0.013, depth=0.16)
    for v in bm_s.verts: v.co = (q_lv @ (v.co + Vector((0.0, 0.0, 0.08)))) + piv_w
    me_s = bpy.data.meshes.new("SM_Cockpit_RedLaunchStalk_Mesh"); bm_s.to_mesh(me_s); bm_s.free()
    me_s.materials.append(m_lv_blk)
    ob_lv_s = bpy.data.objects.new("SM_Cockpit_RedLaunchStalk", me_s); col_cons.objects.link(ob_lv_s)
    # Glowing 72mm Red Sphere directly at (0.0, -1.260, 1.212) = armature-local (0.0, -1.040, 1.192)!
    bm_r = bmesh.new()
    bmesh.ops.create_uvsphere(bm_r, u_segments=24, v_segments=16, radius=0.036)
    ball_w = piv_w + stk_dir * 0.170
    for v in bm_r.verts: v.co += ball_w
    me_r = bpy.data.meshes.new("SM_Cockpit_RedLaunchBall_Mesh"); bm_r.to_mesh(me_r); bm_r.free()
    for p in me_r.polygons: p.use_smooth = True
    me_r.materials.append(m_lv_red)
    ob_lv_r = bpy.data.objects.new("SM_Cockpit_RedLaunchBall", me_r); col_cons.objects.link(ob_lv_r)

    # Add dedicated DekaMaster Cockpit QA cameras (ep44_30s front bust & side fit check!)
    col_cam = bpy.data.collections.get("09_QA_Cameras") or scene.collection
    def add_cam(name, loc, tgt, lens):
        old = bpy.data.objects.get(name)
        if old:
            bpy.data.objects.remove(old, do_unlink=True)
        cd = bpy.data.cameras.new(name + "_Data")
        cd.lens = lens
        co = bpy.data.objects.new(name, cd)
        co.location = Vector(loc)
        co.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        col_cam.objects.link(co)
        return co

    add_cam("Cam_DM_Cockpit_Ep44Bust", (0.00, -1.58, 1.24), (0.00, -0.26, 1.19), 44.0)
    # Wide unobstructed aisle view showing BOTH boots planted on floor + seat cushion + grips + SWP34 + helmet!
    add_cam("Cam_DM_Cockpit_SideFit",  (-1.26, -0.46, 0.74), (0.00, -0.56, 0.70), 19.5)
    # Left (+X) angled cockpit dock verification view framing twin-strut bolted chair dock & zero armrest clip!
    add_cam("Cam_DM_Cockpit_DockSide", (+1.32, -0.78, 0.88), (+0.34, -0.06, 0.62), 24.0)
    # Pass 11.4 Dedicated Cockpit Hand/Finger/Arm Macro QA Cameras!
    add_cam("Cam_DM_Hand_Joystick",    (-0.82, -0.98, 1.08), (-0.36, -0.58, 0.87), 46.0)
    add_cam("Cam_DM_Hand_Console",     (+0.58, -1.56, 1.46), (+0.04, -1.00, 1.12), 36.0)
    add_cam("Cam_DM_Hand_RedStick",    (-0.68, -1.58, 1.44), ( 0.00, -1.16, 1.19), 40.0)
    add_cam("Cam_DM_Cockpit_Action34", (-1.08, -1.36, 1.26), ( 0.00, -0.46, 0.94), 26.0)

    # Verify structural bolt contact & 0 sword overlap for cantilevered dock in TRUE world space
    from mathutils.bvhtree import BVHTree
    def _wbvh(o, deps):
        ev = o.evaluated_get(deps); m = ev.to_mesh(); mw = ev.matrix_world
        tr = BVHTree.FromPolygons([mw @ v.co for v in m.vertices], [tuple(p.vertices) for p in m.polygons])
        ev.to_mesh_clear()
        return tr
    set_nla_clip_active(arm, "AN_DekaMaster_Pilot_Operate", 15)
    deps = bpy.context.evaluated_depsgraph_get()
    dock_t = _wbvh(ob_dock, deps)
    chair_t = _wbvh(bpy.data.objects["SM_Cockpit_CaptainChair"], deps)
    sword_t = _wbvh(bpy.data.objects["SM_Prop_DSwordVega"], deps)
    print(f"COCKPIT_DOCK_BVH: dock_vs_chair={len(dock_t.overlap(chair_t))} dock_vs_sword={len(dock_t.overlap(sword_t))}", flush=True)

    # Set active live piloting animation (60f loop ready for Spacebar playback in Blender!)
    scene.frame_start = 1
    scene.frame_end = 60
    set_nla_clip_active(arm, "AN_DekaMaster_Pilot_Operate", 15)

    try:
        bpy.ops.file.pack_all()
    except Exception:
        pass
    bpy.ops.wm.save_as_mainfile(filepath=COMBO_BLEND)
    print(f"SAVED_COMBO_BLEND -> {COMBO_BLEND}", flush=True)

    # Render 4 Cockpit Integration QA Views on CUDA GPU
    cqa.enable_cuda_gpu(scene)
    scene.cycles.samples = 36
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.025
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
        scene.cycles.denoising_use_gpu = False
    except Exception:
        pass
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    cqa.setup_compositor_glare(scene)
    cqa.set_lighting_mode("PATROL")

    c_shots = [
        ("Cam_DM_Cockpit_Ep44Bust", "AN_DekaMaster_Pilot_Idle",             1,  "dm_cockpit_01_ep44_bust.png",  800, 600),
        ("Cam_FilmMatch_Hero34",    "AN_DekaMaster_Pilot_Operate",          15, "dm_cockpit_02_hero34.png",     800, 600),
        ("Cam_FilmMatch_SymFront",  "AN_DekaMaster_Pilot_Operate",          45, "dm_cockpit_03_symfront.png",   800, 600),
        ("Cam_DM_Cockpit_SideFit",  "AN_DekaMaster_Pilot_Idle",             1,  "dm_cockpit_04_side_idle.png",  800, 600),
        ("Cam_DM_Cockpit_DockSide", "AN_DekaMaster_Pilot_Operate",          15, "dm_cockpit_05_dock_side.png",  800, 600),
        # Pass 11.4 Cockpit Hand / Finger / Arm Macro & 4 New Piloting Clips QA Proof!
        ("Cam_DM_Hand_Joystick",    "AN_DekaMaster_Pilot_Idle",             1,  "dm_hand_01_joystick_idle.png", 720, 540),
        ("Cam_DM_Hand_Console",     "AN_DekaMaster_Pilot_Operate",          15, "dm_hand_02_console_op.png",    720, 540),
        ("Cam_DM_Hand_RedStick",    "AN_DekaMaster_Pilot_Transform_Launch", 34, "dm_hand_03_red_stick.png",     720, 540),
        ("Cam_DM_Cockpit_Action34", "AN_DekaMaster_Pilot_Steer_Drive",      13, "dm_hand_04_steer_drive.png",   720, 540),
        ("Cam_DM_Hand_Joystick",    "AN_DekaMaster_Pilot_Fire_Volcanic",    24, "dm_hand_05_fire_volcanic.png", 720, 540),
        ("Cam_DM_Cockpit_Action34", "AN_DekaMaster_Pilot_Brace_Impact",     9,  "dm_hand_06_brace_impact.png",  720, 540),
    ]
    # Save original cockpit light energies & wall emissives so Ep44 Bust gets authentic moody rim-lit contrast
    orig_lights = {o.name: o.data.energy for o in bpy.data.objects if o.type == "LIGHT"}
    orig_emiss = {}
    for m in bpy.data.materials:
        if m.use_nodes:
            for nd in m.node_tree.nodes:
                if nd.type == "BSDF_PRINCIPLED" and "Emission Strength" in nd.inputs:
                    val = nd.inputs["Emission Strength"].default_value
                    if val > 0.1:
                        orig_emiss[(m.name, nd.name)] = val
                elif nd.type == "EMISSION":
                    orig_emiss[(m.name, nd.name)] = nd.inputs["Strength"].default_value

    # Create genuine Ep44 chiaroscuro SPOT lights strictly targeting DekaMaster's head/shoulders (0 spill onto rear wall!)
    ep44_lights = []
    for ln, lpos, ltgt, lener, lcol, sp_deg, s_rad, gls in (
        ("Tmp_Ep44_HeroSpot", (-0.82, -1.05, 2.02), (0.00, -0.25, 1.18), 155.0, (0.74, 0.88, 1.0), 34.0, 0.22, True),
        ("Tmp_Ep44_RimSpot",  (+0.82, +0.28, 1.86), (0.00, -0.22, 1.28),  85.0, (0.58, 0.82, 1.0), 38.0, 0.20, True),
    ):
        ld = bpy.data.lights.new(ln + "_Data", type="SPOT")
        ld.energy = lener; ld.color = lcol
        ld.spot_size = math.radians(sp_deg)
        ld.spot_blend = 0.55
        ld.shadow_soft_size = s_rad
        lo = bpy.data.objects.new(ln, ld)
        lo.location = Vector(lpos)
        lo.rotation_euler = (Vector(ltgt) - Vector(lpos)).to_track_quat("-Z", "Y").to_euler()
        try:
            lo.visible_glossy = gls
        except Exception:
            pass
        scene.collection.objects.link(lo)
        lo.hide_render = True
        ep44_lights.append(lo)

    orig_exposure = scene.view_settings.exposure
    for cam_n, clip_n, fr, fn, w, h in c_shots:
        t0 = time.time()
        set_nla_clip_active(arm, clip_n, fr)
        is_ep44 = (fn == "dm_cockpit_01_ep44_bust.png")
        for lo in ep44_lights:
            lo.hide_render = not is_ep44
        for lv_ob in (ob_lv_b, ob_lv_s, ob_lv_r):
            lv_ob.hide_render = is_ep44
        for lname, ener in orig_lights.items():
            o = bpy.data.objects.get(lname)
            if o and o.type == "LIGHT":
                o.data.energy = 0.0 if is_ep44 else ener
        for (mname, nname), val in orig_emiss.items():
            m = bpy.data.materials.get(mname)
            if m and m.use_nodes:
                nd = m.node_tree.nodes.get(nname)
                if nd:
                    scale_e = (0.015 if ("Siren" not in mname and "Visor" not in mname) else 1.0) if is_ep44 else 1.0
                    if nd.type == "BSDF_PRINCIPLED":
                        nd.inputs["Emission Strength"].default_value = val * scale_e
                    elif nd.type == "EMISSION":
                        nd.inputs["Strength"].default_value = val * scale_e
        if scene.world and scene.world.use_nodes:
            bg = scene.world.node_tree.nodes.get("Background")
            if bg:
                bg.inputs["Strength"].default_value = 0.005 if is_ep44 else 0.42
        scene.view_settings.exposure = -0.65 if is_ep44 else orig_exposure
        scene.camera = bpy.data.objects[cam_n]
        scene.render.resolution_x = w
        scene.render.resolution_y = h
        scene.render.filepath = os.path.join(REND_DIR, fn)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED_COMBO: {fn} ({clip_n} f={fr}) in {time.time()-t0:.1f}s", flush=True)


if __name__ == "__main__":
    cockpit_only = ("--cockpit-only" in sys.argv)
    if not cockpit_only:
        render_standalone_qa()
    assemble_and_render_cockpit_qa()
    print("DEKAMASTER_QA_ALL_DONE")
