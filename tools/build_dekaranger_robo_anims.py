#!/usr/bin/env python3
"""19 Tokusatsu 30fps Animations for Dekaranger Robo (Delta Squad Megazord — 45.0m, 25 Bones).

All animations are authored cleanly in Blender local bone coordinates with grounded feet (Z >= -0.08m),
weapon grip discipline, and dynamic Tokusatsu suit-actor weight & silhouette readability:
  - Locomotion (8): AN_DekaRobo_Idle_Ready, Walk, Walk_Back, Run_Dash, Strafe_L, Strafe_R, Turn_L, Turn_R
  - Combat (7):     AN_DekaRobo_Sword_Combo1, Sword_Combo2, Sword_Combo3_Cleave,
                    Signal_Cannon, Spin_Kick, PatArmor_Flash, Ultimate_JusticeFlash
  - Defense/FX (4): AN_DekaRobo_Guard, Hero_RollCall, Hit_Stagger, Knockdown_Recover
"""

import math
import bpy
from mathutils import Euler, Vector


def _reset(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
        pb.scale = Vector((1.0, 1.0, 1.0))


def _set_rot(pb, rx=0.0, ry=0.0, rz=0.0):
    pb.rotation_mode = "XYZ"
    pb.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ")


def _set_pelvis_world_delta(arm_obj, dx=0.0, dy=0.0, dz=0.0):
    pb = arm_obj.pose.bones["Bone_Pelvis"]
    m_inv = pb.bone.matrix_local.to_3x3().inverted()
    pb.location = m_inv @ Vector((dx, dy, dz))


def _key_all(arm_obj, frame):
    for pb in arm_obj.pose.bones:
        pb.keyframe_insert("rotation_euler", frame=frame)
        if pb.name in ("Bone_Pelvis", "Bone_Root", "Bone_Weapon_Sword", "Bone_Weapon_Blaster"):
            pb.keyframe_insert("location", frame=frame)


def _finalize_nla(arm_obj, name, frame_end, cyclic=False):
    act = arm_obj.animation_data.action
    act.name = name
    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"
    tr = arm_obj.animation_data.nla_tracks.new()
    tr.name = name
    st = tr.strips.new(name, 1, act)
    st.frame_end = frame_end
    tr.mute = True
    arm_obj.animation_data.action = None


_BODY_OBJ = None


def _ground_pelvis_auto(arm_obj, min_z_target=0.25):
    """Automatically adjust Bone_Pelvis Z using TRUE evaluated bottom mesh vertices so feet NEVER sink below Z=0!"""
    bpy.context.view_layer.update()
    if _BODY_OBJ is not None:
        deps = bpy.context.evaluated_depsgraph_get()
        ev = _BODY_OBJ.evaluated_get(deps)
        me = ev.to_mesh()
        mw = ev.matrix_world
        min_z = min((mw @ v.co).z for v in me.vertices)
        ev.to_mesh_clear()
    else:
        mw = arm_obj.matrix_world
        min_z = 999.0
        for bname in ("Bone_Foot_L", "Bone_Foot_R"):
            pb = arm_obj.pose.bones[bname]
            z_sole = min((mw @ pb.head).z - 3.55, (mw @ pb.tail).z - 1.48)
            if z_sole < min_z:
                min_z = z_sole
    dz = min_z_target - min_z
    pb = arm_obj.pose.bones["Bone_Pelvis"]
    m_inv = pb.bone.matrix_local.to_3x3().inverted()
    pb.location = pb.location + (m_inv @ Vector((0.0, 0.0, dz)))
    bpy.context.view_layer.update()


def _pose_hero_ready(arm_obj, breath=0.0):
    """Heroic S.P.D. Dekaranger Robo combat ready stance (sword poised low-outboard, blaster ready!)."""
    _reset(arm_obj)
    pb = arm_obj.pose.bones
    _set_rot(pb["Bone_Waist"], rx=3.0 + 1.2 * breath, ry=-4.0)
    _set_rot(pb["Bone_Torso"], rx=2.5 + 1.5 * breath, ry=-3.0)
    _set_rot(pb["Bone_Head"],  rx=-3.0 - 1.0 * breath, ry=6.0)
    # Right arm (PatArmor #04) holding 36m Judgment Sword angled heroically outward-forward (100% clear of shoulder!)
    _set_rot(pb["Bone_Shoulder_R"], rz=-6.0 - 1.0 * breath)
    _set_rot(pb["Bone_UpperArm_R"], rx=16.0 + 2.0 * breath, ry=14.0, rz=-28.0)
    _set_rot(pb["Bone_Forearm_R"],  rx=28.0 + 2.5 * breath, ry=-12.0)
    _set_rot(pb["Bone_Hand_R"],     rx=-16.0, ry=-8.0, rz=-18.0)
    # Left arm (PatSignaler #05) holding 12.6m Signal Cannon cleanly tucked low-ready along forearm (zero awkward twist!)
    _set_rot(pb["Bone_Shoulder_L"], rz=+4.0 + 1.0 * breath)
    _set_rot(pb["Bone_UpperArm_L"], rx=18.0 + 1.5 * breath, ry=0.0, rz=+12.0)
    _set_rot(pb["Bone_Forearm_L"],  rx=42.0 + 2.0 * breath, ry=0.0)
    _set_rot(pb["Bone_Hand_L"],     rx=+4.0)
    # Grounded athletic stance (slight knee flex + clean leg separation -> 0 inner-shin clipping!)
    _set_rot(pb["Bone_Leg_Upper_L"], rx=10.0, rz=+7.5)
    _set_rot(pb["Bone_Leg_Lower_L"], rx=-16.0)
    _set_rot(pb["Bone_Foot_L"],      rx=6.0)
    _set_rot(pb["Bone_Leg_Upper_R"], rx=6.0, rz=-7.5)
    _set_rot(pb["Bone_Leg_Lower_R"], rx=-12.0)
    _set_rot(pb["Bone_Foot_R"],      rx=6.0)
    _ground_pelvis_auto(arm_obj, 0.02)


def _pose_walk_phase(arm_obj, ph, direction=1.0, run=False, strafe=0.0):
    """Heavy mechanical Tokusatsu walk/run/strafe cycle with exact grounded foot stance."""
    _reset(arm_obj)
    pb = arm_obj.pose.bones
    s = math.sin(2.0 * math.pi * ph)
    c = math.cos(2.0 * math.pi * ph)
    s2 = math.sin(4.0 * math.pi * ph)

    amp_hip = (30.0 if run else 20.0) * direction
    amp_knee = 40.0 if run else 26.0
    lean = (11.0 if run else 5.0) * direction

    if abs(strafe) > 0.1:
        # Sideways mechanical sidestep
        _set_rot(pb["Bone_Waist"], rx=5.0, rz=-strafe * 5.0 * s)
        _set_rot(pb["Bone_Torso"], rx=4.0, ry=strafe * 6.0 * c)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=12.0 + 8.0 * max(0.0, s), rz=+8.0 + strafe * 14.0 * s)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-20.0 - 16.0 * max(0.0, s))
        _set_rot(pb["Bone_Foot_L"],      rx=8.0 + 6.0 * max(0.0, s))
        _set_rot(pb["Bone_Leg_Upper_R"], rx=12.0 + 8.0 * max(0.0, -s), rz=-8.0 + strafe * 14.0 * s)
        _set_rot(pb["Bone_Leg_Lower_R"], rx=-20.0 - 16.0 * max(0.0, -s))
        _set_rot(pb["Bone_Foot_R"],      rx=8.0 + 6.0 * max(0.0, -s))
    else:
        # Forward/Back/Run stride
        _set_rot(pb["Bone_Pelvis"], ry=-7.0 * s, rz=2.5 * s)
        _set_rot(pb["Bone_Waist"],  rx=lean * 0.5, ry=5.0 * s)
        _set_rot(pb["Bone_Torso"],  rx=lean * 0.5, ry=6.0 * s)
        _set_rot(pb["Bone_Head"],   rx=-lean * 0.6, ry=-5.0 * s)

        l_swing = max(0.0, s)
        r_swing = max(0.0, -s)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=amp_hip * s + (10.0 if run else 5.0), rz=+4.5)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-10.0 - amp_knee * l_swing)
        _set_rot(pb["Bone_Foot_L"],      rx=6.0 + 12.0 * l_swing - 8.0 * max(0.0, -c))

        _set_rot(pb["Bone_Leg_Upper_R"], rx=-amp_hip * s + (10.0 if run else 5.0), rz=-4.5)
        _set_rot(pb["Bone_Leg_Lower_R"], rx=-10.0 - amp_knee * r_swing)
        _set_rot(pb["Bone_Foot_R"],      rx=6.0 + 12.0 * r_swing - 8.0 * max(0.0, c))

    # Counter-swinging armored arms keeping Judgment Sword & Signal Cannon clear of legs!
    arm_amp = 24.0 if run else 14.0
    _set_rot(pb["Bone_UpperArm_R"], rx=16.0 - arm_amp * s * direction, rz=-16.0)
    _set_rot(pb["Bone_Forearm_R"],  rx=(48.0 if run else 30.0) + 8.0 * max(0.0, -s))
    _set_rot(pb["Bone_Hand_R"],     rx=-12.0)

    _set_rot(pb["Bone_UpperArm_L"], rx=20.0 + arm_amp * s * direction, rz=+16.0)
    _set_rot(pb["Bone_Forearm_L"],  rx=(52.0 if run else 34.0) + 8.0 * max(0.0, s))
    _set_rot(pb["Bone_Hand_L"],     rx=-10.0)

    _ground_pelvis_auto(arm_obj, 0.02 + (0.45 if run else 0.15) * max(0.0, s2))


def build_all_dekarobo_animations(arm_obj, body_obj=None):
    global _BODY_OBJ
    _BODY_OBJ = body_obj
    arm_obj.animation_data_create()
    pb = arm_obj.pose.bones

    # 1. AN_DekaRobo_Idle_Ready (61f loop)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Idle_Ready")
    for f in range(1, 62, 6):
        ph = (f - 1) / 60.0
        _pose_hero_ready(arm_obj, breath=math.sin(2.0 * math.pi * ph))
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Idle_Ready", 61)

    # 2. AN_DekaRobo_Walk (37f heavy 45m mecha stride)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Walk")
    for k in range(13):
        _pose_walk_phase(arm_obj, k / 12.0, direction=+1.0, run=False)
        _key_all(arm_obj, 1 + k * 3)
    _finalize_nla(arm_obj, "AN_DekaRobo_Walk", 37)

    # 3. AN_DekaRobo_Walk_Back (37f)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Walk_Back")
    for k in range(13):
        _pose_walk_phase(arm_obj, k / 12.0, direction=-1.0, run=False)
        _key_all(arm_obj, 1 + k * 3)
    _finalize_nla(arm_obj, "AN_DekaRobo_Walk_Back", 37)

    # 4. AN_DekaRobo_Run_Dash (25f agile 115km/h turbo dash)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Run_Dash")
    for k in range(13):
        _pose_walk_phase(arm_obj, k / 12.0, direction=+1.0, run=True)
        _key_all(arm_obj, 1 + k * 2)
    _finalize_nla(arm_obj, "AN_DekaRobo_Run_Dash", 25)

    # 5 & 6. AN_DekaRobo_Strafe_L / Strafe_R (25f)
    for nm, st in (("AN_DekaRobo_Strafe_L", +1.0), ("AN_DekaRobo_Strafe_R", -1.0)):
        arm_obj.animation_data.action = bpy.data.actions.new(nm)
        for k in range(9):
            _pose_walk_phase(arm_obj, k / 8.0, strafe=st)
            _key_all(arm_obj, 1 + k * 3)
        _finalize_nla(arm_obj, nm, 25)

    # 7 & 8. AN_DekaRobo_Turn_L / Turn_R (25f)
    for nm, sg in (("AN_DekaRobo_Turn_L", +1.0), ("AN_DekaRobo_Turn_R", -1.0)):
        arm_obj.animation_data.action = bpy.data.actions.new(nm)
        for f, tw, step in [(1, 0.0, 0.0), (8, sg * 12.0, 1.0), (16, sg * 6.0, -0.5), (25, 0.0, 0.0)]:
            _pose_hero_ready(arm_obj, 0.0)
            _set_rot(pb["Bone_Torso"], rx=4.0, ry=tw)
            _set_rot(pb["Bone_Head"],  rx=-2.0, ry=tw * 0.8)
            _set_rot(pb["Bone_Leg_Upper_L"], rx=12.0 + 10.0 * max(0.0, step), rz=+6.0)
            _set_rot(pb["Bone_Leg_Lower_L"], rx=-18.0 - 14.0 * max(0.0, step))
            _ground_pelvis_auto(arm_obj, 0.02)
            _key_all(arm_obj, f)
        _finalize_nla(arm_obj, nm, 25)

    # 9. AN_DekaRobo_Sword_Combo1 (32f — Diagonal Right-to-Left Judgment Sword Slash!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Sword_Combo1")
    c1_keys = [
        # f, torso_y, torso_x, uaR(rx,ry,rz), faR(rx), hR(rx,ry,rz), uaL(rx,rz), leg_lunge
        (1,   -4.0,  3.0, (18,  10, -16), 34, (-12,  0, -6), (22, 14), 0.0),
        (9,  -36.0,  6.0, (98, -22, -48), 22, (-22, 12, -18),(12, 24), 0.3),  # Windup high right!
        (16, +34.0, 14.0, (56, +42, +18), 16, (-36, -15,+22),(8,  32), 1.0),  # Slash impact across!
        (22, +42.0, 12.0, (34, +48, +26), 24, (-28, -12,+18),(14, 28), 0.8),  # Follow-through!
        (32,  -4.0,  3.0, (18,  10, -16), 34, (-12,  0, -6), (22, 14), 0.0),
    ]
    for f, ty, tx, uaR, faR, hR, uaL, lng in c1_keys:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Waist"], rx=tx * 0.4, ry=ty * 0.45)
        _set_rot(pb["Bone_Torso"], rx=tx * 0.6, ry=ty * 0.55)
        _set_rot(pb["Bone_Head"],  rx=-tx * 0.4, ry=-ty * 0.55)
        _set_rot(pb["Bone_UpperArm_R"], *uaR)
        _set_rot(pb["Bone_Forearm_R"],  rx=faR)
        _set_rot(pb["Bone_Hand_R"],     *hR)
        _set_rot(pb["Bone_UpperArm_L"], rx=uaL[0], ry=0.0, rz=uaL[1] * 0.65)
        _set_rot(pb["Bone_Forearm_L"],  rx=34.0, ry=0.0)
        _set_rot(pb["Bone_Hand_L"],     rx=0.0)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=12.0 + 18.0 * lng, rz=+7.0)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-18.0 - 22.0 * lng)
        _set_rot(pb["Bone_Leg_Upper_R"], rx=6.0 - 14.0 * lng, rz=-7.0)
        _set_rot(pb["Bone_Leg_Lower_R"], rx=-12.0 - 8.0 * lng)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Sword_Combo1", 32)

    # 10. AN_DekaRobo_Sword_Combo2 (32f — Rising Reverse Backhand Judgment Uppercut!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Sword_Combo2")
    c2_keys = [
        (1,  +30.0, 10.0, (32, +40, +20), 26, (-26, 0, +16), 0.5),
        (9,  +44.0, 16.0, (18, +52, +28), 36, (-14, 0, +24), 0.7),  # Low coil left!
        (17, -34.0, -6.0, (118,-26, -34), 14, (-44, 0, -22), 1.0),  # Explosive upward rip!
        (23, -38.0, -4.0, (124,-30, -38), 18, (-36, 0, -18), 0.6),
        (32,  -4.0,  3.0, (18,  10, -16), 34, (-12, 0, -6),  0.0),
    ]
    for f, ty, tx, uaR, faR, hR, lng in c2_keys:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Waist"], rx=tx * 0.4, ry=ty * 0.45)
        _set_rot(pb["Bone_Torso"], rx=tx * 0.6, ry=ty * 0.55)
        _set_rot(pb["Bone_Head"],  rx=-tx * 0.4, ry=-ty * 0.50)
        _set_rot(pb["Bone_UpperArm_R"], *uaR)
        _set_rot(pb["Bone_Forearm_R"],  rx=faR)
        _set_rot(pb["Bone_Hand_R"],     *hR)
        _set_rot(pb["Bone_UpperArm_L"], rx=16.0, rz=+28.0)
        _set_rot(pb["Bone_Leg_Upper_R"], rx=10.0 + 18.0 * lng, rz=-7.0)
        _set_rot(pb["Bone_Leg_Lower_R"], rx=-16.0 - 20.0 * lng)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Sword_Combo2", 32)

    # 11. AN_DekaRobo_Sword_Combo3_Cleave (42f — Overhead 36m Judgment Armor-Break Cleave!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Sword_Combo3_Cleave")
    c3_keys = [
        (1,   0.0,  3.0, (18, 10, -16), 34, -12, 0.0),
        (12, -16.0,-10.0,(148,-10,-20), 22, -26, 0.2),  # High overhead raise!
        (22, +14.0, 22.0,(38, +14, -8), 12, -52, 1.0),  # Massive vertical cleave down!
        (30, +16.0, 20.0,(28, +16, -8), 16, -48, 0.9),  # Impact hold!
        (42,  -4.0,  3.0,(18, 10, -16), 34, -12, 0.0),
    ]
    for f, ty, tx, uaR, faR, hRx, lng in c3_keys:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Waist"], rx=tx * 0.45, ry=ty * 0.4)
        _set_rot(pb["Bone_Torso"], rx=tx * 0.55, ry=ty * 0.6)
        _set_rot(pb["Bone_Head"],  rx=-tx * 0.5, ry=-ty * 0.4)
        _set_rot(pb["Bone_UpperArm_R"], *uaR)
        _set_rot(pb["Bone_Forearm_R"],  rx=faR)
        _set_rot(pb["Bone_Hand_R"],     rx=hRx)
        _set_rot(pb["Bone_UpperArm_L"], rx=14.0 + 30.0 * (1.0 - lng), rz=+24.0)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=14.0 + 20.0 * lng, rz=+8.0)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-20.0 - 26.0 * lng)
        _set_rot(pb["Bone_Leg_Upper_R"], rx=6.0 - 16.0 * lng, rz=-8.0)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Sword_Combo3_Cleave", 42)

    # 12. AN_DekaRobo_Signal_Cannon (36f — Aim Left Signal Cannon DEAD HORIZONTAL + 3-Round Recoil Burst!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Signal_Cannon")
    sc_keys = [
        (1,  -4.0, 18.0, 42.0, 0.0),
        (8, +14.0, 82.0,  8.0, 0.0),  # Arm extended horizontal (82+8=90deg) -> Cannon aimed dead level straight forward (-Y)!
        (11,+12.0, 88.0, 12.0, 1.0),  # Shot 1 crisp muzzle recoil!
        (15,+14.0, 82.0,  8.0, 0.0),
        (18,+12.0, 88.0, 12.0, 1.0),  # Shot 2 crisp muzzle recoil!
        (22,+14.0, 82.0,  8.0, 0.0),
        (25,+11.0, 90.0, 14.0, 1.2),  # Shot 3 heavy recoil!
        (36, -4.0, 18.0, 42.0, 0.0),
    ]
    for f, ty, uaL_x, faL_x, rec in sc_keys:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Torso"], rx=2.0 - 3.0 * rec, ry=ty)
        _set_rot(pb["Bone_Head"],  rx=-2.0, ry=-ty * 0.75)
        _set_rot(pb["Bone_Shoulder_L"], rx=-3.0 * rec, rz=+4.0)
        _set_rot(pb["Bone_UpperArm_L"], rx=uaL_x, ry=0.0, rz=+4.0)
        _set_rot(pb["Bone_Forearm_L"],  rx=faL_x, ry=0.0)
        _set_rot(pb["Bone_Hand_L"],     rx=-2.0 + 6.0 * rec)
        _set_rot(pb["Bone_UpperArm_R"], rx=12.0, rz=-24.0)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Signal_Cannon", 36)

    # 13. AN_DekaRobo_Spin_Kick (34f — High-Impact Martial Roundhouse / Spin Kick, dense keyframes -> 0 floor dip!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Spin_Kick")
    sk_keys = [
        (1,    0.0,  0.0,  6.0, -12.0,  0.0),
        (4,  -18.0,  5.0, 28.0, -42.0,  0.1),
        (8,  -38.0, 10.0, 48.0, -68.0,  0.2),  # Chamber right knee high!
        (12,  +8.0, -4.0, 68.0, -38.0,  0.65),
        (16, +48.0,-16.0, 86.0, -10.0,  1.0),  # Full horizontal roundhouse extension!
        (22, +36.0,-10.0, 62.0, -45.0,  0.5),  # Snap retract!
        (28, +16.0, -4.0, 28.0, -28.0,  0.2),
        (34,   0.0,  0.0,  6.0, -12.0,  0.0),
    ]
    for f, pyaw, plean, r_hip, r_kn, ext in sk_keys:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Pelvis"], rx=plean, ry=pyaw, rz=-16.0 * ext)
        _set_rot(pb["Bone_Torso"],  rx=8.0 * ext, ry=-pyaw * 0.45, rz=+12.0 * ext)
        _set_rot(pb["Bone_Head"],   ry=-pyaw * 0.55)
        _set_rot(pb["Bone_Leg_Upper_R"], rx=r_hip, rz=-18.0 * ext)
        _set_rot(pb["Bone_Leg_Lower_R"], rx=r_kn)
        _set_rot(pb["Bone_Foot_R"],      rx=-18.0 * ext)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=12.0, rz=+8.0)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-18.0)
        _set_rot(pb["Bone_UpperArm_R"],  rx=24.0, rz=-34.0)
        _set_rot(pb["Bone_UpperArm_L"],  rx=28.0, rz=+34.0)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Spin_Kick", 34)

    # 14. AN_DekaRobo_PatArmor_Flash (36f — Flare Chest/Shoulder Floodlights Stun!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_PatArmor_Flash")
    for f, flare in [(1, 0.0), (10, 0.4), (16, 1.0), (26, 1.0), (36, 0.0)]:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Waist"],      rx=-10.0 * flare)
        _set_rot(pb["Bone_Torso"],      rx=-12.0 * flare)
        _set_rot(pb["Bone_Head"],       rx=+10.0 * flare)
        _set_rot(pb["Bone_Shoulder_R"], rz=-12.0 * flare)
        _set_rot(pb["Bone_Shoulder_L"], rz=+12.0 * flare)
        _set_rot(pb["Bone_UpperArm_R"], rx=16.0 - 24.0 * flare, rz=-16.0 - 34.0 * flare)
        _set_rot(pb["Bone_UpperArm_L"], rx=22.0 - 24.0 * flare, rz=+14.0 + 34.0 * flare)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=16.0 * flare + 8.0, rz=+9.0)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-24.0 * flare - 12.0)
        _set_rot(pb["Bone_Leg_Upper_R"], rx=16.0 * flare + 8.0, rz=-9.0)
        _set_rot(pb["Bone_Leg_Lower_R"], rx=-24.0 * flare - 12.0)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_PatArmor_Flash", 36)

    # 15. AN_DekaRobo_Ultimate_JusticeFlash (60f — Charge Golden Judgment Sword + Giant X-Slash Finisher!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Ultimate_JusticeFlash")
    jf_keys = [
        (1,   -4.0,  3.0, (18,  10, -16), 34, (-12, 0, -6),  (22, 14), 0.0),
        (12,  -6.0, -8.0, (142,  0, -14), 10, (-18, 0,  0),  (32, 26), 0.2),  # Skyward Sword Charge!
        (22, -44.0,  6.0, (108,-26, -54), 16, (-26, 0,-22),  (16, 30), 0.5),  # X-Slash 1 windup!
        (30, +42.0, 16.0, (48, +46, +22), 14, (-40, 0,+24),  (12, 34), 1.0),  # X-Slash 1 diagonal!
        (38, +44.0, 14.0, (24, +54, +28), 28, (-18, 0,+26),  (16, 32), 0.9),  # Reverse coil!
        (46, -42.0, 18.0, (92, -32, -40), 12, (-46, 0,-26),  (20, 36), 1.0),  # X-Slash 2 finishing cross!
        (60,  -4.0,  3.0, (18,  10, -16), 34, (-12, 0, -6),  (22, 14), 0.0),
    ]
    for f, ty, tx, uaR, faR, hR, uaL, lng in jf_keys:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Waist"], rx=tx * 0.45, ry=ty * 0.45)
        _set_rot(pb["Bone_Torso"], rx=tx * 0.55, ry=ty * 0.55)
        _set_rot(pb["Bone_Head"],  rx=-tx * 0.4, ry=-ty * 0.50)
        _set_rot(pb["Bone_UpperArm_R"], *uaR)
        _set_rot(pb["Bone_Forearm_R"],  rx=faR)
        _set_rot(pb["Bone_Hand_R"],     *hR)
        _set_rot(pb["Bone_UpperArm_L"], rx=uaL[0], ry=0.0, rz=uaL[1] * 0.65)
        _set_rot(pb["Bone_Forearm_L"],  rx=34.0, ry=0.0)
        _set_rot(pb["Bone_Hand_L"],     rx=0.0)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=14.0 + 20.0 * lng, rz=+8.0)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-20.0 - 24.0 * lng)
        _set_rot(pb["Bone_Leg_Upper_R"], rx=6.0 - 12.0 * lng, rz=-8.0)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Ultimate_JusticeFlash", 60)

    # 16. AN_DekaRobo_Guard (24f — Cross-Blade + Left Armored Forearm Shield Guard!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Guard")
    for f, g in [(1, 0.0), (7, 1.0), (18, 1.0), (24, 0.0)]:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Torso"],      rx=8.0 * g, ry=-18.0 * g)
        _set_rot(pb["Bone_Head"],       rx=-4.0 * g, ry=+16.0 * g)
        _set_rot(pb["Bone_UpperArm_R"], rx=18.0 + 54.0 * g, ry=10.0 + 28.0 * g, rz=-16.0 + 24.0 * g)
        _set_rot(pb["Bone_Forearm_R"],  rx=34.0 + 44.0 * g)
        _set_rot(pb["Bone_UpperArm_L"], rx=22.0 + 46.0 * g, ry=-8.0 - 26.0 * g, rz=+14.0 - 12.0 * g)
        _set_rot(pb["Bone_Forearm_L"],  rx=38.0 + 42.0 * g)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=16.0 * g + 8.0, rz=+8.0)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-26.0 * g - 12.0)
        _set_rot(pb["Bone_Leg_Upper_R"], rx=12.0 * g + 6.0, rz=-8.0)
        _set_rot(pb["Bone_Leg_Lower_R"], rx=-22.0 * g - 10.0)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Guard", 24)

    # 17. AN_DekaRobo_Hero_RollCall (48f — "Tokusou Gattai! Dekaranger Robo!" Salute!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Hero_RollCall")
    for f, k in [(1, 0.0), (14, 1.0), (34, 1.0), (48, 0.0)]:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Torso"],      rx=-6.0 * k, ry=-14.0 * k)
        _set_rot(pb["Bone_Head"],       rx=-4.0 * k, ry=+12.0 * k)
        _set_rot(pb["Bone_UpperArm_R"], rx=18.0 + 92.0 * k, ry=-10.0 * k, rz=-16.0 - 24.0 * k)
        _set_rot(pb["Bone_Forearm_R"],  rx=34.0 - 20.0 * k)
        _set_rot(pb["Bone_UpperArm_L"], rx=22.0 + 52.0 * k, rz=+14.0 + 18.0 * k)
        _set_rot(pb["Bone_Forearm_L"],  rx=38.0 - 22.0 * k)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Hero_RollCall", 48)

    # 18. AN_DekaRobo_Hit_Stagger (24f — Heavy Impact Recoil!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Hit_Stagger")
    for f, h in [(1, 0.0), (7, 1.0), (15, 0.5), (24, 0.0)]:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Waist"], rx=-14.0 * h, ry=+14.0 * h)
        _set_rot(pb["Bone_Torso"], rx=-16.0 * h, ry=+12.0 * h)
        _set_rot(pb["Bone_Head"],  rx=-18.0 * h)
        _set_rot(pb["Bone_UpperArm_R"], rx=18.0 - 24.0 * h, rz=-16.0 - 22.0 * h)
        _set_rot(pb["Bone_UpperArm_L"], rx=22.0 - 20.0 * h, rz=+14.0 + 22.0 * h)
        _ground_pelvis_auto(arm_obj, 0.02)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Hit_Stagger", 24)

    # 19. AN_DekaRobo_Knockdown_Recover (48f — Deep One-Knee Drop & Heroic Stand-Up, dense keyframes -> 0 floor dip!)
    arm_obj.animation_data.action = bpy.data.actions.new("AN_DekaRobo_Knockdown_Recover")
    for f, d in [(1, 0.0), (5, 0.45), (9, 0.85), (12, 1.0), (20, 1.0), (26, 1.0), (32, 0.72), (38, 0.36), (43, 0.14), (48, 0.0)]:
        _pose_hero_ready(arm_obj, 0.0)
        _set_rot(pb["Bone_Waist"], rx=18.0 * d)
        _set_rot(pb["Bone_Torso"], rx=16.0 * d)
        _set_rot(pb["Bone_Head"],  rx=-20.0 * d)
        _set_rot(pb["Bone_Leg_Upper_L"], rx=10.0 + 58.0 * d, rz=+8.0)
        _set_rot(pb["Bone_Leg_Lower_L"], rx=-16.0 - 68.0 * d)
        _set_rot(pb["Bone_Foot_L"],      rx=6.0 + 18.0 * d)
        _set_rot(pb["Bone_Leg_Upper_R"], rx=6.0 + 16.0 * d, rz=-8.0)
        _set_rot(pb["Bone_Leg_Lower_R"], rx=-12.0 - 78.0 * d)
        _set_rot(pb["Bone_Foot_R"],      rx=6.0 + 48.0 * d)
        _set_rot(pb["Bone_UpperArm_R"],  rx=18.0 + 24.0 * d, rz=-24.0)
        _set_rot(pb["Bone_UpperArm_L"],  rx=22.0 + 26.0 * d, rz=+22.0)
        _ground_pelvis_auto(arm_obj, 0.28)
        _key_all(arm_obj, f)
    _finalize_nla(arm_obj, "AN_DekaRobo_Knockdown_Recover", 48)

    print(f"BUILT_DEKAROBO_ANIMATIONS: {len(arm_obj.animation_data.nla_tracks)} clips")
