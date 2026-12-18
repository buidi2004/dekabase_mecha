class_name DekaMasterController
extends CharacterBody3D
## Playable DekaMaster (#100) Combat 2.0 Character Controller — Pass 11.0 (41 Bones, D-Sword Vega, Master License, 21 Film NLA Clips).
## Includes: [J] Judgement Time!, [X] Vega Impulse (8m x 32m Crescent Wave + Slow-Mo), [RMB] Sword Deflect & Laser Bounce,
## [Alt/Ctrl] Phantom Dash + 3 Afterimages, [F] 360° Hyaku-nin Giri Whirlwind, [Space+LMB] Air Helm Breaker, [K] Emergency Face On!, [Z] Lock-On.

signal state_changed(info: Dictionary)
signal voice_line_triggered(speaker: String, text: String)
signal judgement_started(target: Node3D)
signal vega_impulse_fired(origin: Vector3, dir: Vector3)
signal laser_deflected(origin: Vector3, dir: Vector3)
signal player_damaged(dmg: float, hp_now: float)

const GLB_DEKAMASTER := "res://assets/models/dekamaster.glb"
const GLB_DEKARED := "res://assets/models/dekared.glb"
const SH_SPARK := preload("res://shaders/tokusatsu_spark.gdshader")
const _WINS_MELEE := [
	[0.32, 0.48, 42.0, "LEFT JAB!", 2.25],
	[0.84, 1.04, 62.0, "POWER CROSS HOOK!", 2.35],
	[1.64, 1.84, 98.0, "HIGH THRUST KICK!", 2.55],
]
const _WINS_MAGNUM := [
	[0.20, 0.36, true,  78.0, "D-MAGNUM 01 SHOT!"],
	[0.64, 0.84, false, 84.0, "D-MAGNUM 02 CROSS-SHOT!"],
	[1.04, 1.24, true, 145.0, "TWIN AKIMBO BURST!!"],
]
const _WINS_SWORD := [
	[0.29, 0.50, 85.0, "KESAGIRI SLASH!", 3.35],
	[1.00, 1.22, 105.0, "REVERSE RIPOSTE!", 3.45],
	[1.64, 1.92, 190.0, "VEGA SLASH!!", 3.85],
]
const _WINS_WHIRL_DR := [[0.25, 0.55, 110.0, "GUN-KATA 360°!"], [0.78, 1.15, 130.0, "THẬP BÁT LIÊN XẠ!"]]
const _WINS_WHIRL_DM := [[0.25, 0.55, 110.0, "HYAKU-NIN GIRI 360°!"], [0.78, 1.15, 130.0, "BÁCH NHÂN TRẢM QUÉT!"]]
const _WINS_CHAIN5 := [
	[0.42, 0.65, 90.0, "KESAGIRI!", 3.5], [0.95, 1.20, 100.0, "REVERSE RISING!", 3.5],
	[1.50, 1.78, 110.0, "LOW SWEEP!", 3.7], [2.30, 2.58, 165.0, "ARMOR BREAKER!", 3.8],
	[2.72, 3.00, 195.0, "HEART THRUST!!", 4.1],
]
const _CHAIN5_ANGLES := [-34.0, 28.0, 4.0, 88.0, 0.0]
const _WINS_CROSS_X := [[0.48, 0.72, 130.0, "CROSS-X SLASH 1!", 3.8], [1.45, 1.75, 220.0, "CROSS-X EXECUTION!!", 4.1]]
const _WINS_ROUNDHOUSE := [[0.68, 0.92, 65.0, "SPINNING ELBOW!", 2.4], [1.20, 1.48, 80.0, "FLYING KNEE!", 2.4], [1.88, 2.08, 130.0, "HIGH ROUNDHOUSE!!", 2.75]]

const SH_DUST_CLOUD := preload("res://shaders/tokusatsu_dust_cloud.gdshader")
const SH_ASPHALT_SCUFF := preload("res://shaders/tokusatsu_asphalt_scuff.gdshader")
const SH_LASER_BEAM := preload("res://shaders/tokusatsu_laser_beam.gdshader")

var hero_role := "dekamaster" # "dekamaster" (#100) | "dekared" (#01)

enum ActionState {
	IDLE, MOVE, TALK, ROLLCALL, MELEE,
	SWORD_DRAW, SWORD_FLOURISH, SWORD_SLASH,
	EMERGENCY_HENSHIN, JUDGEMENT_TIME, VEGA_IMPULSE,
	WHIRLWIND, GUARD_PARRY, PHANTOM_DASH, AIR_HELMBREAKER,
	VICTORY_SHEATH, HIT_STAGGER,
	# Pass 11.2 Deep Dekaranger Film Combat States!
	IAIDO_BLINK, HYAKUNIN_CHAIN5, LASER_DEFLECT_TRI,
	RISING_FANG, SPIN_BACK_SLASH, CROSS_X_EXEC,
	TACTICAL_DODGE, UNARMED_ROUNDHOUSE, SWORD_THRUST, PARRY_RIPOSTE
}

var is_active := true
var showcase_mode := false
var is_first_person := false
var weapon_drawn := false
var state: int = ActionState.IDLE
var hp := 1000.0
var max_hp := 1000.0
var vega_gauge := 55.0 # 0..100
var sfx: SpdSfxEngine = null

var walk_speed := 4.2
var run_speed := 8.2
var jump_speed := 7.8
var gravity := 22.0
var camera_env_mode := 0 # 0=OUTDOOR, 1=INDOOR_HQ, 2=ELEVATOR
var on_hq_metal_floor := false
var _prev_move_anim_pos := -1.0
var _prev_move_anim_name := ""
var _prev_horiz_spd := 0.0
var _was_on_floor := true
var _last_air_vy := 0.0
var floor_surface := "asphalt"
var _cam_land_dip := 0.0
var _impact_flash_light: OmniLight3D = null
var _impact_flash_t := 0.0
var _impact_flash_max_e := 4.5

var cam_yaw := 0.0
var cam_pitch := -0.14
var cam_dist := 3.7
var cam_dist_target := 3.7
var shake_strength := 0.0

# Combat 2.0 Cooldowns, Buffs & Counters
var guard_held := false
var _guard_press_time := -10.0
var _time := 0.0
var _hitstop_timer := 0.0
var _slowmo_timer := 0.0
var _iframe_timer := 0.0
var _speed_buff_timer := 0.0
var _dash_cd := 0.0
var _whirlwind_cd := 0.0
var _henshin_cd := 0.0
var _judgement_cd := 0.0
var _iaido_cd := 0.0
var _rising_cd := 0.0
var _spin_back_cd := 0.0
var _cross_x_cd := 0.0
var _dodge_cd := 0.0
var _dash_dir := Vector3.ZERO
var _dash_ghost_cd := 0.0
var _helm_slammed := false
var _vega_wave_fired := false
var deflected_count := 0
var lock_target: Node3D = null
var _lock_marker: MeshInstance3D

var _model_root: Node3D
var _3p_meshes: Array[MeshInstance3D] = []
var _3p_shadow_proxy: MeshInstance3D = null
var _vfx_mesh_tracer_cyl: CylinderMesh = null
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _head_bone_idx := -1
var _weapon_lock_mod: SkeletonModifier3D = null
var _clips: Dictionary = {}
var _current_clip := ""

# Pre-cached shared VFX meshes & shaders (0 runtime Shader.new / Mesh allocations mid-fight!)
var _vfx_mesh_crescent: ArrayMesh
var _vfx_mesh_whirl_arc: ArrayMesh
var _vfx_mesh_pressure_disc: PlaneMesh
var _vfx_mesh_scuff_plane: PlaneMesh
var _vfx_mesh_pyro_sph: SphereMesh
var _vfx_mesh_spark_ray: BoxMesh
var _vfx_mesh_spark_flare: PlaneMesh
var _vfx_mesh_spark_core: SphereMesh
var _vfx_mesh_afterimage_rib: ArrayMesh
var _vfx_mesh_plunge_blade: ArrayMesh
var _sh_vega_cyan: Shader
var _sh_vega_gold: Shader
var _sh_vega_crim: Shader
var _sh_whirlwind_sweep: Shader
var _sh_pressure_disc: Shader
var _sh_dash_wisp: Shader
var _sh_slash_arc: Shader

var _spring_pivot: Node3D
var _spring_arm: SpringArm3D
var _cam_3p: Camera3D
var _cam_1p: Camera3D
var _head_attach: BoneAttachment3D
var _sword_attach: BoneAttachment3D
var _hand_r_attach: BoneAttachment3D
var _hand_l_attach: BoneAttachment3D
var _foot_r_attach: BoneAttachment3D
var _license_attach: BoneAttachment3D
var _license_aura: Node3D = null

var _slash_vfx: MeshInstance3D
var _slash_mat: ShaderMaterial
var _slash_tween: Tween = null
var _slash_vfx_b: MeshInstance3D
var _slash_mat_b: ShaderMaterial
var _slash_tween_b: Tween = null
var _fp_viewmodel: Node3D
var _fp_magnum_l: Node3D = null
var _fp_license_root: Node3D = null


class _DekaMasterWeaponLockModifier extends SkeletonModifier3D:
	## Post-animation procedural limb polish + 0.000mm sword/license bone lock!
	## 1) Turn banking + spine/head look-lead (into turns & lock-on targets)
	## 2) Dynamic mid-air jump tuck + landing knee-cushion absorption spring
	## 3) Rigid post-skinning weapon_sword & weapon_license lock (0.000m detachment!)
	var ctrl: DekaMasterController = null
	var sw_idx := -1
	var rh_idx := -1
	var lh_idx := -1
	var sh_idx := -1
	var mag_r_idx := -1
	var mag_l_idx := -1
	var hol_r_idx := -1
	var hol_l_idx := -1
	var lic_idx := -1
	var is_dekared := false
	var pel_idx := -1
	var sp2_idx := -1
	var ch_idx := -1
	var nk_idx := -1
	var hd_idx := -1
	var llu_idx := -1
	var lll_idx := -1
	var rlu_idx := -1
	var rll_idx := -1
	var sw_in_rh: Transform3D = Transform3D(
		Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0)),
		Vector3(-0.022, 0.070, -0.010)
	)
	var mag_r_in_rh: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-0.022, 0.056, -0.016))
	var mag_l_in_lh: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.022, 0.056, -0.016))
	var lic_in_pel: Transform3D = Transform3D.IDENTITY
	var has_lic_ref := false

	func _add_local_rot(sk: Skeleton3D, idx: int, euler_deg: Vector3) -> void:
		if idx < 0 or euler_deg.length_squared() < 1e-4:
			return
		var q_cur := sk.get_bone_pose_rotation(idx)
		var q_add := Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
		sk.set_bone_pose_rotation(idx, (q_cur * q_add).normalized())

	func _process_modification_with_delta(_delta: float) -> void:
		if ctrl == null or (not ctrl.is_active and not ctrl.showcase_mode):
			return
		var sk := get_skeleton()
		if sk == null:
			return
		if not is_dekared and (sw_idx < 0 or rh_idx < 0 or sh_idx < 0):
			return
		if is_dekared and (mag_r_idx < 0 or mag_l_idx < 0 or rh_idx < 0 or lh_idx < 0):
			return
		# Never override cockpit piloting clips (sword stays docked at Captain Chair rack)
		if ctrl._current_clip.contains("Pilot") or ctrl._current_clip.contains("Sit"):
			return

		var st := ctrl.state
		var is_locomotion := (st == DekaMasterController.ActionState.IDLE or st == DekaMasterController.ActionState.MOVE)

		# 1. Procedural Turn Banking, Head/Torso Look-Lead, Mid-Air Jump Tuck & Landing Knee-Cushion!
		if is_locomotion and ctrl.is_active and not ctrl.qa_pose_locked:
			var bank := ctrl._proc_turn_bank # -1..+1
			var head_lead := ctrl._proc_head_yaw_deg # -22..+22 deg
			var air_w := ctrl._proc_air_blend # 0..1
			var land_w := ctrl._proc_land_cushion # 0..1

			if absf(bank) > 0.01:
				_add_local_rot(sk, pel_idx, Vector3(0.0, 0.0, bank * 4.2))
				_add_local_rot(sk, sp2_idx, Vector3(0.0, bank * 3.5, bank * 2.2))
				_add_local_rot(sk, ch_idx, Vector3(0.0, bank * 4.8, 0.0))

			if absf(head_lead) > 0.2:
				_add_local_rot(sk, nk_idx, Vector3(0.0, head_lead * 0.35, 0.0))
				_add_local_rot(sk, hd_idx, Vector3(0.0, head_lead * 0.65, 0.0))

			# Smooth airborne athletic Tokusatsu jump/fall leg tuck (eliminates flat walking legs in mid-air!)
			if air_w > 0.01:
				var rise_k := clampf((ctrl.velocity.y + 3.0) / 10.0, 0.0, 1.0)
				var l_hip := lerpf(-12.0, -32.0, rise_k) * air_w
				var l_kn := lerpf(24.0, 52.0, rise_k) * air_w
				var r_hip := lerpf(-16.0, -14.0, rise_k) * air_w
				var r_kn := lerpf(32.0, 30.0, rise_k) * air_w
				_add_local_rot(sk, llu_idx, Vector3(l_hip, 0.0, 0.0))
				_add_local_rot(sk, lll_idx, Vector3(l_kn, 0.0, 0.0))
				_add_local_rot(sk, rlu_idx, Vector3(r_hip, 0.0, 0.0))
				_add_local_rot(sk, rll_idx, Vector3(r_kn, 0.0, 0.0))
				_add_local_rot(sk, ch_idx, Vector3(lerpf(6.0, -4.0, rise_k) * air_w, 0.0, 0.0))

			# Damped physical touchdown knee-cushion compression
			if land_w > 0.01 and pel_idx >= 0:
				var p_pos := sk.get_bone_pose_position(pel_idx)
				sk.set_bone_pose_position(pel_idx, p_pos + Vector3(0.0, -0.075 * land_w, 0.0))
				_add_local_rot(sk, llu_idx, Vector3(-16.0 * land_w, 0.0, 0.0))
				_add_local_rot(sk, lll_idx, Vector3(30.0 * land_w, 0.0, 0.0))
				_add_local_rot(sk, rlu_idx, Vector3(-16.0 * land_w, 0.0, 0.0))
				_add_local_rot(sk, rll_idx, Vector3(30.0 * land_w, 0.0, 0.0))
				_add_local_rot(sk, ch_idx, Vector3(8.0 * land_w, 0.0, 0.0))

		# 2. Rigid Post-Skinning Weapon & License Bone Lock (computed AFTER procedural body pose -> guaranteed 0.000mm!)
		var t := ctrl._get_action_anim_time()
		var lock_mode := 0 # 0=FREE(baked handoff), 1=HAND, 2=SHEATH
		if st == DekaMasterController.ActionState.SWORD_DRAW:
			if t < 0.44:
				lock_mode = 2
			elif t >= 0.72:
				lock_mode = 1
		elif st == DekaMasterController.ActionState.IAIDO_BLINK:
			if t < 0.50:
				lock_mode = 2
			elif t >= 0.72:
				lock_mode = 1
		elif st == DekaMasterController.ActionState.VICTORY_SHEATH:
			if t < 0.68:
				lock_mode = 1
			elif t >= 1.38:
				lock_mode = 2
		elif ctrl.weapon_drawn:
			lock_mode = 1
		else:
			lock_mode = 2

		if is_dekared:
			# Dual D-Magnum 01 (R) & D-Magnum 02 (L) rigid post-skinning lock (0.000mm detachment!)
			var d_mode := 0
			if st == DekaMasterController.ActionState.SWORD_DRAW:
				d_mode = 2 if t < 0.36 else (1 if t >= 0.56 else 0)
			elif st == DekaMasterController.ActionState.VICTORY_SHEATH:
				d_mode = 1 if t < 0.48 else (2 if t >= 0.84 else 0)
			elif ctrl.weapon_drawn:
				d_mode = 1
			else:
				d_mode = 2
			if d_mode == 1:
				sk.set_bone_global_pose(mag_r_idx, sk.get_bone_global_pose(rh_idx) * mag_r_in_rh)
				# During Hybrid Magnum ultimate, allow baked L-gun combine under R-gun barrel!
				if st != DekaMasterController.ActionState.VEGA_IMPULSE:
					sk.set_bone_global_pose(mag_l_idx, sk.get_bone_global_pose(lh_idx) * mag_l_in_lh)
			elif d_mode == 2:
				if hol_r_idx >= 0: sk.set_bone_global_pose(mag_r_idx, sk.get_bone_global_pose(hol_r_idx))
				if hol_l_idx >= 0: sk.set_bone_global_pose(mag_l_idx, sk.get_bone_global_pose(hol_l_idx))
		else:
			if lock_mode == 1:
				sk.set_bone_global_pose(sw_idx, sk.get_bone_global_pose(rh_idx) * sw_in_rh)
			elif lock_mode == 2:
				sk.set_bone_global_pose(sw_idx, sk.get_bone_global_pose(sh_idx))

		# Lock Master License cleanly in belt holster whenever not actively presenting Judgement / Henshin
		if has_lic_ref and lic_idx >= 0 and pel_idx >= 0:
			if st != DekaMasterController.ActionState.JUDGEMENT_TIME and st != DekaMasterController.ActionState.EMERGENCY_HENSHIN:
				sk.set_bone_global_pose(lic_idx, sk.get_bone_global_pose(pel_idx) * lic_in_pel)
var _proc_turn_bank := 0.0
var _proc_head_yaw_deg := 0.0
var _proc_air_blend := 0.0
var _proc_land_cushion := 0.0
var _prev_body_yaw := 0.0
var _fp_arm_r: Node3D
var _fp_arm_l: Node3D
var _fp_sword_root: Node3D
var _fp_sway_t := 0.0

var _action_timer := 0.0
var _action_duration := 0.0
var _action_cues: Dictionary = {}
var _hit_windows_fired: Array[bool] = []
var _combo_step_label := ""
var _sword_combo_idx := 0
var _melee_combo_idx := 0
var qa_pose_locked := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.45
	floor_stop_on_slope = true

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.82
	col.shape = cap
	col.position = Vector3(0.0, 0.91, 0.0)
	add_child(col)

	_load_character_glb()
	_setup_cameras()
	_setup_fp_viewmodel()
	_setup_vfx_cache()
	_setup_slash_vfx()
	_setup_lock_marker()
	_play_clip("idle", 0.0)


func is_dekared() -> bool:
	return hero_role == "dekared"


func set_hero_role(role: String) -> void:
	var target_role := "dekared" if role == "dekared" else "dekamaster"
	if target_role == hero_role and _model_root != null:
		return
	var was_showcase := showcase_mode
	hero_role = target_role
	qa_pose_locked = false
	weapon_drawn = false
	guard_held = false
	lock_target = null
	if _lock_marker != null and is_instance_valid(_lock_marker):
		_lock_marker.visible = false
	if _slash_vfx != null and is_instance_valid(_slash_vfx):
		_slash_vfx.visible = false
	if _slash_vfx_b != null and is_instance_valid(_slash_vfx_b):
		_slash_vfx_b.visible = false
	if _slowmo_timer > 0.0:
		_slowmo_timer = 0.0
		Engine.time_scale = 1.0
	_hitstop_timer = 0.0
	state = ActionState.IDLE
	_action_timer = 0.0
	_action_duration = 0.0
	_action_cues.clear()
	_current_clip = ""
	_clips.clear()
	_3p_meshes.clear()
	_3p_shadow_proxy = null
	if _model_root != null and is_instance_valid(_model_root):
		_model_root.queue_free()
		_model_root = null
	_skel = null
	_anim = null
	_weapon_lock_mod = null
	_head_attach = null
	_sword_attach = null
	_hand_r_attach = null
	_hand_l_attach = null
	_foot_r_attach = null
	_license_attach = null
	_license_aura = null
	if _fp_viewmodel != null and is_instance_valid(_fp_viewmodel):
		_fp_viewmodel.queue_free()
	_fp_viewmodel = null
	_fp_arm_r = null
	_fp_arm_l = null
	_fp_sword_root = null
	_fp_magnum_l = null
	_fp_license_root = null
	_load_character_glb()
	_setup_fp_viewmodel()
	if was_showcase:
		showcase_mode = true
		visible = true
		set_physics_process(true)
		if _anim != null:
			_anim.active = true
		_play_clip("idle", 0.0, true)
	else:
		_apply_camera_mode()
		_play_clip("idle", 0.0, true)


func _load_character_glb() -> void:
	var glb_path := GLB_DEKARED if is_dekared() else GLB_DEKAMASTER
	_model_root = GlbLoaderUtil.load_glb_scene(glb_path, true)
	if _model_root == null:
		push_error("DekaMasterController: Cannot load %s" % glb_path)
		return
	_model_root.name = "DekaRed_Visual" if is_dekared() else "DekaMaster_Visual"
	add_child(_model_root)

	_anim = GlbLoaderUtil.find_animation_player(_model_root)
	_skel = GlbLoaderUtil.find_skeleton(_model_root)

	var map_defs: Dictionary
	if is_dekared():
		map_defs = {
			"idle": ["AN_DekaRed_Idle_Stand", true],
			"walk": ["AN_DekaRed_Walk", true],
			"run": ["AN_DekaRed_Run", true],
			"talk": ["AN_DekaRed_Talk_Command", false],
			"rollcall": ["AN_DekaRed_Hero_RollCall", false],
			"sit": ["AN_DekaRed_Pilot_Idle", false],
			"pilot_idle": ["AN_DekaRed_Pilot_Idle", true],
			"pilot_operate": ["AN_DekaRed_Pilot_Operate", true],
			"melee": ["AN_DekaRed_Melee_Combo", false],
			"sword_draw": ["AN_DekaRed_Gun_Draw", false],
			"sword_flourish": ["AN_DekaRed_Gun_Guard_Aim", false],
			"sword_slash": ["AN_DekaRed_Gun_Shoot_Combo", false],
			"emergency_henshin": ["AN_DekaRed_Emergency_Henshin", false],
			"judgement_time": ["AN_DekaRed_Judgement_Time", false],
			"vega_impulse": ["AN_DekaRed_Hybrid_Magnum", false],
			"whirlwind": ["AN_DekaRed_Gun_Kata_360", false],
			"guard_parry": ["AN_DekaRed_Gun_Guard_Aim", true],
			"phantom_dash": ["AN_DekaRed_Phantom_Dash", false],
			"air_helmbreaker": ["AN_DekaRed_Air_Dropshot", false],
			"victory_sheath": ["AN_DekaRed_Victory_Holster", false],
			"hit_stagger": ["AN_DekaRed_Hit_Stagger", false],
			"sword_idle_combat": ["AN_DekaRed_Gun_Idle", true],
			"sword_walk": ["AN_DekaRed_Gun_Walk", true],
			"sword_sprint": ["AN_DekaRed_Gun_Sprint", true],
			"iaido_blink": ["AN_DekaRed_Gun_Draw", false],
			"hyakunin_chain5": ["AN_DekaRed_Gun_Shoot_Combo", false],
			"laser_deflect_tri": ["AN_DekaRed_Gun_Guard_Aim", false],
			"rising_fang": ["AN_DekaRed_Gun_Shoot_Combo", false],
			"spin_back_slash": ["AN_DekaRed_Gun_Kata_360", false],
			"cross_x_exec": ["AN_DekaRed_Gun_Shoot_Combo", false],
			"tactical_dodge": ["AN_DekaRed_Tactical_Dodge", false],
			"unarmed_roundhouse": ["AN_DekaRed_Melee_Combo", false],
			"sword_thrust": ["AN_DekaRed_Gun_Shoot_Combo", false],
			"parry_riposte": ["AN_DekaRed_Gun_Shoot_Combo", false],
			"pilot_steer": ["AN_DekaRed_Pilot_Steer_Drive", true],
			"pilot_launch": ["AN_DekaRed_Pilot_Transform_Launch", false],
			"pilot_fire": ["AN_DekaRed_Pilot_Fire_Volcanic", true],
			"pilot_brace": ["AN_DekaRed_Pilot_Brace_Impact", false],
		}
	else:
		map_defs = {
			"idle": ["AN_DekaMaster_Idle_Stand", true],
			"walk": ["AN_DekaMaster_Walk", true],
			"run": ["AN_DekaMaster_Run", true],
			"talk": ["AN_DekaMaster_Talk_Command", false],
			"rollcall": ["AN_DekaMaster_Hero_RollCall", false],
			"sit": ["AN_DekaMaster_Sit_Transition", false],
			"pilot_idle": ["AN_DekaMaster_Pilot_Idle", true],
			"pilot_operate": ["AN_DekaMaster_Pilot_Operate", true],
			"melee": ["AN_DekaMaster_Melee_Combo", false],
			"sword_draw": ["AN_DekaMaster_Sword_Draw", false],
			"sword_flourish": ["AN_DekaMaster_Sword_Flourish", false],
			"sword_slash": ["AN_DekaMaster_Sword_Slash_Combo", false],
			"emergency_henshin": ["AN_DekaMaster_Emergency_Henshin", false],
			"judgement_time": ["AN_DekaMaster_Judgement_Time", false],
			"vega_impulse": ["AN_DekaMaster_Vega_Impulse", false],
			"whirlwind": ["AN_DekaMaster_HyakuNin_Whirlwind", false],
			"guard_parry": ["AN_DekaMaster_Sword_Guard_Parry", true],
			"phantom_dash": ["AN_DekaMaster_Phantom_Dash", false],
			"air_helmbreaker": ["AN_DekaMaster_Air_HelmBreaker", false],
			"victory_sheath": ["AN_DekaMaster_Victory_Sheath", false],
			"hit_stagger": ["AN_DekaMaster_Hit_Stagger", false],
			"sword_idle_combat": ["AN_DekaMaster_Sword_Idle_Combat", true],
			"sword_walk": ["AN_DekaMaster_Sword_Walk", true],
			"sword_sprint": ["AN_DekaMaster_Sword_Sprint", true],
			"iaido_blink": ["AN_DekaMaster_Iaido_Blink_Slash", false],
			"hyakunin_chain5": ["AN_DekaMaster_HyakuNin_Chain5", false],
			"laser_deflect_tri": ["AN_DekaMaster_Laser_Deflect_Tri", false],
			"rising_fang": ["AN_DekaMaster_Rising_Vega_Fang", false],
			"spin_back_slash": ["AN_DekaMaster_Spinning_Back_Slash", false],
			"cross_x_exec": ["AN_DekaMaster_Cross_X_Execution", false],
			"tactical_dodge": ["AN_DekaMaster_Tactical_Dodge_Roll", false],
			"unarmed_roundhouse": ["AN_DekaMaster_Unarmed_Roundhouse_Chain", false],
			"sword_thrust": ["AN_DekaMaster_Sword_Thrust_Lunge", false],
			"parry_riposte": ["AN_DekaMaster_Parry_Riposte_Counter", false],
			"pilot_steer": ["AN_DekaMaster_Pilot_Steer_Drive", true],
			"pilot_launch": ["AN_DekaMaster_Pilot_Transform_Launch", false],
			"pilot_fire": ["AN_DekaMaster_Pilot_Fire_Volcanic", true],
			"pilot_brace": ["AN_DekaMaster_Pilot_Brace_Impact", false],
		}
	for k in map_defs.keys():
		var info: Array = map_defs[k]
		var resolved := GlbLoaderUtil.resolve_anim_name(_anim, info[0])
		_clips[k] = resolved
		GlbLoaderUtil.set_anim_loop(_anim, resolved, info[1])

	_3p_meshes = GlbLoaderUtil.find_all_meshes(_model_root)
	_3p_shadow_proxy = GlbLoaderUtil.build_merged_shadow_proxy(_model_root)

	if _skel != null:
		_head_bone_idx = _skel.find_bone("head")
		_head_attach = _mk_bone_attach("head")
		_sword_attach = _mk_bone_attach("weapon_magnum_R" if is_dekared() else "weapon_sword")
		_hand_r_attach = _mk_bone_attach("R_hand")
		_hand_l_attach = _mk_bone_attach("weapon_magnum_L" if is_dekared() else "L_hand")
		_foot_r_attach = _mk_bone_attach("R_foot")
		if _skel.find_bone("weapon_license") >= 0:
			_license_attach = _mk_bone_attach("weapon_license")
			_build_license_holo_aura()
		_setup_weapon_bone_lock()

	print("%s_CONTROLLER_OK: clips=%d head_bone=%d meshes=%d" % ["DEKARED" if is_dekared() else "DEKAMASTER", _clips.size(), _head_bone_idx, _3p_meshes.size()])


func _setup_weapon_bone_lock() -> void:
	if _skel == null:
		return
	var mod := _DekaMasterWeaponLockModifier.new()
	mod.name = "DekaMasterWeaponLock"
	mod.ctrl = self
	mod.is_dekared = is_dekared()
	mod.sw_idx = _skel.find_bone("weapon_sword")
	mod.rh_idx = _skel.find_bone("R_hand")
	mod.lh_idx = _skel.find_bone("L_hand")
	mod.sh_idx = _skel.find_bone("weapon_sheath")
	mod.mag_r_idx = _skel.find_bone("weapon_magnum_R")
	mod.mag_l_idx = _skel.find_bone("weapon_magnum_L")
	mod.hol_r_idx = _skel.find_bone("weapon_holster_R")
	mod.hol_l_idx = _skel.find_bone("weapon_holster_L")
	mod.lic_idx = _skel.find_bone("weapon_license")
	mod.pel_idx = _skel.find_bone("pelvis")
	mod.sp2_idx = _skel.find_bone("spine_02")
	mod.ch_idx = _skel.find_bone("chest")
	mod.nk_idx = _skel.find_bone("neck")
	mod.hd_idx = _skel.find_bone("head")
	mod.llu_idx = _skel.find_bone("L_leg_upper")
	mod.lll_idx = _skel.find_bone("L_leg_lower")
	mod.rlu_idx = _skel.find_bone("R_leg_upper")
	mod.rll_idx = _skel.find_bone("R_leg_lower")

	# Auto-calibrate exact weapon-in-hand & license-in-pelvis transforms directly from GLB keyframes!
	if _anim != null:
		var sw_idle_an: StringName = _clips.get("sword_idle_combat", &"")
		if sw_idle_an != &"" and _anim.has_animation(sw_idle_an):
			_anim.play(sw_idle_an, 0.0, 0.0)
			_anim.seek(0.0, true)
			_anim.advance(0.0)
			if not mod.is_dekared and mod.sw_idx >= 0 and mod.rh_idx >= 0:
				mod.sw_in_rh = _skel.get_bone_global_pose(mod.rh_idx).affine_inverse() * _skel.get_bone_global_pose(mod.sw_idx)
			elif mod.is_dekared and mod.mag_r_idx >= 0 and mod.mag_l_idx >= 0 and mod.rh_idx >= 0 and mod.lh_idx >= 0:
				mod.mag_r_in_rh = _skel.get_bone_global_pose(mod.rh_idx).affine_inverse() * _skel.get_bone_global_pose(mod.mag_r_idx)
				mod.mag_l_in_lh = _skel.get_bone_global_pose(mod.lh_idx).affine_inverse() * _skel.get_bone_global_pose(mod.mag_l_idx)
		var idle_an: StringName = _clips.get("idle", &"")
		if idle_an != &"" and _anim.has_animation(idle_an) and mod.lic_idx >= 0 and mod.pel_idx >= 0:
			_anim.play(idle_an, 0.0, 0.0)
			_anim.seek(0.0, true)
			_anim.advance(0.0)
			mod.lic_in_pel = _skel.get_bone_global_pose(mod.pel_idx).affine_inverse() * _skel.get_bone_global_pose(mod.lic_idx)
			mod.has_lic_ref = true
		_anim.stop()

	_skel.add_child(mod)
	_weapon_lock_mod = mod


func _mk_bone_attach(bname: String) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.name = "Attach_" + bname
	ba.bone_name = bname
	_skel.add_child(ba)
	return ba


func _setup_cameras() -> void:
	_spring_pivot = Node3D.new()
	_spring_pivot.name = "SpringPivot_3P"
	_spring_pivot.position = Vector3(0.0, 1.48, 0.0)
	add_child(_spring_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = cam_dist
	_spring_arm.collision_mask = 1
	_spring_arm.margin = 0.25
	_spring_arm.position = Vector3(0.32, 0.0, 0.0)
	_spring_pivot.add_child(_spring_arm)

	_cam_3p = Camera3D.new()
	_cam_3p.name = "Cam_DekaMaster_3P"
	_cam_3p.fov = 62.0
	_cam_3p.near = 0.08
	_cam_3p.far = 1600.0
	_spring_arm.add_child(_cam_3p)

	_cam_1p = Camera3D.new()
	_cam_1p.name = "Cam_DekaMaster_1P"
	_cam_1p.position = Vector3(0.0, 1.64, -0.04)
	_cam_1p.fov = 82.0
	_cam_1p.near = 0.03
	_cam_1p.far = 1600.0
	add_child(_cam_1p)


func _setup_fp_viewmodel() -> void:
	_fp_viewmodel = Node3D.new()
	_fp_viewmodel.name = "FP_Viewmodel"
	_fp_viewmodel.visible = false
	_cam_1p.add_child(_fp_viewmodel)

	if is_dekared():
		# DekaRed (#01) 1P Viewmodel: Crimson/Black sleeves, white S.P.D. gloves, Dual D-Magnum 01 (R) & D-Magnum 02 (L)!
		var m_red := StandardMaterial3D.new(); m_red.albedo_color = Color(0.84, 0.09, 0.08); m_red.roughness = 0.40
		var m_blk := StandardMaterial3D.new(); m_blk.albedo_color = Color(0.09, 0.10, 0.12); m_blk.roughness = 0.45
		var m_wht := StandardMaterial3D.new(); m_wht.albedo_color = Color(0.90, 0.91, 0.93); m_wht.roughness = 0.28
		var m_slv := StandardMaterial3D.new(); m_slv.albedo_color = Color(0.86, 0.89, 0.93); m_slv.metallic = 0.90; m_slv.roughness = 0.18
		var m_cyn := StandardMaterial3D.new(); m_cyn.albedo_color = Color(0.18, 0.86, 1.0); m_cyn.emission_enabled = true; m_cyn.emission = Color(0.18, 0.86, 1.0); m_cyn.emission_energy_multiplier = 2.4
		_fp_arm_r = Node3D.new(); _fp_arm_r.position = Vector3(0.28, -0.25, -0.43); _fp_viewmodel.add_child(_fp_arm_r)
		_add_fp_mesh(_fp_arm_r, _mk_cyl(0.038, 0.046, 0.30), Vector3(0.0, 0.0, 0.15), Vector3(90, 0, 0), m_red)
		_add_fp_mesh(_fp_arm_r, _mk_cyl(0.039, 0.041, 0.055), Vector3(0.0, 0.0, -0.01), Vector3(90, 0, 0), m_wht)
		_build_contoured_fp_fist(_fp_arm_r, 1.0, m_wht, m_slv)

		_fp_arm_l = Node3D.new(); _fp_arm_l.position = Vector3(-0.28, -0.25, -0.43); _fp_viewmodel.add_child(_fp_arm_l)
		_add_fp_mesh(_fp_arm_l, _mk_cyl(0.038, 0.046, 0.30), Vector3(0.0, 0.0, 0.15), Vector3(90, 0, 0), m_blk)
		_add_fp_mesh(_fp_arm_l, _mk_cyl(0.039, 0.041, 0.055), Vector3(0.0, 0.0, -0.01), Vector3(90, 0, 0), m_wht)
		_build_contoured_fp_fist(_fp_arm_l, -1.0, m_wht, m_slv)

		# Right 1P D-Magnum 01 (Silver/White/Red long barrel)
		_fp_sword_root = Node3D.new(); _fp_sword_root.position = Vector3(-0.01, 0.04, -0.13); _fp_arm_r.add_child(_fp_sword_root)
		_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.028, 0.088, 0.042)), Vector3(0.0, -0.03, 0.03), Vector3(14, 0, 0), m_blk)
		_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.034, 0.068, 0.25)), Vector3(0.0, 0.035, -0.06), Vector3.ZERO, m_slv)
		_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.038, 0.028, 0.22)), Vector3(0.0, 0.012, -0.07), Vector3.ZERO, m_red)
		_add_fp_mesh(_fp_sword_root, _mk_cyl(0.013, 0.013, 0.06), Vector3(0.0, 0.045, -0.20), Vector3(90, 0, 0), m_cyn)

		# Left 1P D-Magnum 02 (Crimson/Black tactical auto-pistol)
		_fp_magnum_l = Node3D.new(); _fp_magnum_l.position = Vector3(0.01, 0.04, -0.13); _fp_arm_l.add_child(_fp_magnum_l)
		_add_fp_mesh(_fp_magnum_l, _mk_box(Vector3(0.028, 0.085, 0.040)), Vector3(0.0, -0.03, 0.03), Vector3(14, 0, 0), m_blk)
		_add_fp_mesh(_fp_magnum_l, _mk_box(Vector3(0.034, 0.064, 0.22)), Vector3(0.0, 0.032, -0.05), Vector3.ZERO, m_red)
		_add_fp_mesh(_fp_magnum_l, _mk_box(Vector3(0.036, 0.024, 0.19)), Vector3(0.0, 0.055, -0.05), Vector3.ZERO, m_blk)
		_add_fp_mesh(_fp_magnum_l, _mk_cyl(0.012, 0.012, 0.05), Vector3(0.0, 0.038, -0.17), Vector3(90, 0, 0), m_slv)

		# First-Person Flip-Open S.P.D. #01 SP License on Left Hand (Judgement Time & Emergency Face On!)
		_fp_license_root = Node3D.new()
		_fp_license_root.name = "FP_SPLicense_01"
		_fp_license_root.position = Vector3(0.015, 0.055, -0.105)
		_fp_license_root.rotation_degrees = Vector3(-12.0, -10.0, 6.0)
		_fp_license_root.visible = false
		_fp_arm_l.add_child(_fp_license_root)
		var m_lic_o_r := StandardMaterial3D.new(); m_lic_o_r.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m_lic_o_r.albedo_color = Color(0.18, 0.94, 1.0)
		var m_lic_x_r := StandardMaterial3D.new(); m_lic_x_r.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m_lic_x_r.albedo_color = Color(1.0, 0.20, 0.16)
		var m_gold_r := StandardMaterial3D.new(); m_gold_r.albedo_color = Color(0.95, 0.78, 0.22); m_gold_r.metallic = 0.92; m_gold_r.roughness = 0.20
		_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.068, 0.095, 0.014)), Vector3.ZERO, Vector3.ZERO, m_red)
		_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.072, 0.098, 0.008)), Vector3(0.0, 0.0, -0.004), Vector3.ZERO, m_slv)
		_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.068, 0.088, 0.010)), Vector3(0.0, 0.086, -0.022), Vector3(-28.0, 0.0, 0.0), m_blk)
		_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.024, 0.032, 0.004)), Vector3(-0.016, 0.088, -0.016), Vector3(-28.0, 0.0, 0.0), m_lic_o_r)
		_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.024, 0.032, 0.004)), Vector3( 0.016, 0.088, -0.016), Vector3(-28.0, 0.0, 0.0), m_lic_x_r)
		_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.044, 0.036, 0.005)), Vector3(0.0, 0.008, 0.009), Vector3.ZERO, m_gold_r)
		return

	var m_blue := StandardMaterial3D.new()
	m_blue.albedo_color = Color(0.45, 0.62, 0.76); m_blue.metallic = 0.80; m_blue.roughness = 0.24
	var m_crim := StandardMaterial3D.new()
	m_crim.albedo_color = Color(0.74, 0.08, 0.11); m_crim.metallic = 0.38; m_crim.roughness = 0.19
	var m_glov := StandardMaterial3D.new()
	m_glov.albedo_color = Color(0.10, 0.11, 0.13); m_glov.metallic = 0.08; m_glov.roughness = 0.42
	var m_silv := StandardMaterial3D.new()
	m_silv.albedo_color = Color(0.88, 0.90, 0.93); m_silv.metallic = 0.97; m_silv.roughness = 0.14
	var m_blade := StandardMaterial3D.new()
	m_blade.albedo_color = Color(0.51, 0.56, 0.69); m_blade.metallic = 0.92; m_blade.roughness = 0.20
	var m_dark := StandardMaterial3D.new()
	m_dark.albedo_color = Color(0.24, 0.26, 0.30); m_dark.metallic = 0.88; m_dark.roughness = 0.28

	_fp_arm_r = Node3D.new()
	_fp_arm_r.position = Vector3(0.30, -0.27, -0.44)
	_fp_arm_r.rotation_degrees = Vector3(12.0, -14.0, 8.0)
	_fp_viewmodel.add_child(_fp_arm_r)
	_add_fp_mesh(_fp_arm_r, _mk_cyl(0.039, 0.048, 0.30), Vector3(0.0, 0.0, 0.15), Vector3(90, 0, 0), m_blue)
	_add_fp_mesh(_fp_arm_r, _mk_cyl(0.039, 0.041, 0.055), Vector3(0.0, 0.0, -0.01), Vector3(90, 0, 0), m_crim)
	_build_contoured_fp_fist(_fp_arm_r, 1.0, m_glov, m_silv)

	_fp_arm_l = Node3D.new()
	_fp_arm_l.position = Vector3(-0.34, -0.36, -0.46)
	_fp_arm_l.rotation_degrees = Vector3(14.0, 18.0, -10.0)
	_fp_viewmodel.add_child(_fp_arm_l)
	_add_fp_mesh(_fp_arm_l, _mk_cyl(0.039, 0.048, 0.30), Vector3(0.0, 0.0, 0.15), Vector3(90, 0, 0), m_blue)
	_add_fp_mesh(_fp_arm_l, _mk_cyl(0.039, 0.041, 0.055), Vector3(0.0, 0.0, -0.01), Vector3(90, 0, 0), m_crim)
	_build_contoured_fp_fist(_fp_arm_l, -1.0, m_glov, m_silv)

	# Pass 11.1 Photo-Exact First-Person D-Sword Vega (slate-blue-steel blade & pommel, 75% ruby-crimson spear frame + mirror-chrome fuller, roaring open-jaw Anubis head + crimson trigger!)
	_fp_sword_root = Node3D.new()
	_fp_sword_root.position = Vector3(-0.02, 0.02, -0.10)
	_fp_sword_root.rotation_degrees = Vector3(-22.0, 12.0, 16.0)
	_fp_arm_r.add_child(_fp_sword_root)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.028, 0.25, 0.041)), Vector3(0.0, -0.01, 0.0), Vector3.ZERO, m_glov)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.030, 0.21, 0.016)), Vector3(0.0, -0.01, 0.0), Vector3.ZERO, m_silv)
	_add_fp_mesh(_fp_sword_root, _mk_cyl(0.016, 0.009, 0.055), Vector3(0.0, -0.165, 0.0), Vector3.ZERO, m_blade)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.008, 0.034, 0.032)), Vector3(0.0, 0.082, 0.036), Vector3(-28.0, 0.0, 0.0), m_crim)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.012, 0.095, 0.024)), Vector3(0.0, 0.165, -0.028), Vector3.ZERO, m_glov)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.024, 0.145, 0.042)), Vector3(0.0, 0.205, 0.0), Vector3.ZERO, m_crim)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.038, 0.092, 0.072)), Vector3(0.0, 0.160, 0.012), Vector3(12.0, 0.0, 0.0), m_silv)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.028, 0.155, 0.046)), Vector3(0.0, 0.262, 0.042), Vector3(-8.0, 0.0, 0.0), m_silv)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.036, 0.008, 0.058)), Vector3(0.0, 0.205, 0.036), Vector3(-22.0, 0.0, 0.0), m_dark)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.016, 0.145, 0.070)), Vector3(0.0, 0.105, 0.086), Vector3(24.0, 0.0, 0.0), m_silv)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.018, 0.140, 0.036)), Vector3(0.0, 0.228, -0.048), Vector3(-22.0, 0.0, 0.0), m_silv)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.010, 0.76, 0.052)), Vector3(0.0, 0.58, 0.0), Vector3.ZERO, m_blade)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.017, 0.50, 0.029)), Vector3(0.0, 0.51, 0.0), Vector3.ZERO, m_crim)
	_add_fp_mesh(_fp_sword_root, _mk_box(Vector3(0.018, 0.46, 0.010)), Vector3(0.0, 0.50, 0.0), Vector3.ZERO, m_silv)

	# Pass 9 First-Person Flip-Open Master License on Left Hand (visible during [J] Judgement Time! & [K] Emergency Face On!)
	_fp_license_root = Node3D.new()
	_fp_license_root.name = "FP_MasterLicense"
	_fp_license_root.position = Vector3(0.015, 0.055, -0.105)
	_fp_license_root.rotation_degrees = Vector3(-12.0, -10.0, 6.0)
	_fp_license_root.visible = false
	_fp_arm_l.add_child(_fp_license_root)
	var m_lic_o := StandardMaterial3D.new(); m_lic_o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m_lic_o.albedo_color = Color(0.18, 0.94, 1.0)
	var m_lic_x := StandardMaterial3D.new(); m_lic_x.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m_lic_x.albedo_color = Color(1.0, 0.20, 0.16)
	var m_gold := StandardMaterial3D.new(); m_gold.albedo_color = Color(0.92, 0.74, 0.22); m_gold.metallic = 0.92; m_gold.roughness = 0.20
	_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.068, 0.095, 0.014)), Vector3.ZERO, Vector3.ZERO, m_dark)
	_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.072, 0.098, 0.008)), Vector3(0.0, 0.0, -0.004), Vector3.ZERO, m_silv)
	# Open upper lid with S.P.D. Anubian gold emblem & glowing O/X judgement court screens!
	_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.068, 0.088, 0.010)), Vector3(0.0, 0.086, -0.022), Vector3(-28.0, 0.0, 0.0), m_dark)
	_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.024, 0.032, 0.004)), Vector3(-0.016, 0.088, -0.016), Vector3(-28.0, 0.0, 0.0), m_lic_o)
	_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.024, 0.032, 0.004)), Vector3( 0.016, 0.088, -0.016), Vector3(-28.0, 0.0, 0.0), m_lic_x)
	_add_fp_mesh(_fp_license_root, _mk_box(Vector3(0.044, 0.036, 0.005)), Vector3(0.0, 0.008, 0.009), Vector3.ZERO, m_gold)


func _build_contoured_fp_fist(parent: Node3D, sx: float, m_glov: Material, m_silv: Material) -> void:
	# Anatomically cascading 1P glove fingers (curved knuckle arch + progressive length/curl stagger, ultra-low tris!)
	var palm := CapsuleMesh.new(); palm.radius = 0.039; palm.height = 0.104; palm.radial_segments = 14; palm.rings = 4
	_add_fp_mesh(parent, palm, Vector3(0.0, 0.004, -0.072), Vector3(90, 0, 0), m_glov)
	var kn_plate := BoxMesh.new(); kn_plate.size = Vector3(0.013, 0.005, 0.014)
	# (lateral_offset_from_thumb, length_scale, curl_pitch_deg, arch_y, z_drop)
	var f_specs := [
		[-0.028 * sx, 0.96, 20.0, 0.002,  0.000], # Index
		[-0.009 * sx, 1.00, 25.0, 0.005, -0.003], # Middle (knuckle arch apex)
		[+0.010 * sx, 0.95, 31.0, 0.002,  0.000], # Ring
		[+0.028 * sx, 0.80, 38.0,-0.003, +0.006], # Pinky (curled deepest & slightly set back)
	]
	for fs in f_specs:
		var fg := CapsuleMesh.new(); fg.radius = 0.0125; fg.height = 0.068 * fs[1]; fg.radial_segments = 10; fg.rings = 3
		_add_fp_mesh(parent, fg, Vector3(fs[0], -0.008 + fs[3], -0.112 + fs[4]), Vector3(fs[2], 0.0, 0.0), m_glov)
		_add_fp_mesh(parent, kn_plate, Vector3(fs[0], 0.032 + fs[3], -0.100 + fs[4]), Vector3(8.0, 0.0, 0.0), m_silv)
	var th := CapsuleMesh.new(); th.radius = 0.0145; th.height = 0.072; th.radial_segments = 10; th.rings = 3
	_add_fp_mesh(parent, th, Vector3(-sx * 0.035, 0.016, -0.092), Vector3(64.0, sx * 42.0, 0.0), m_glov)


func _mk_box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = sz; return b


func _mk_cyl(r1: float, r2: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r1; c.bottom_radius = r2; c.height = h; c.radial_segments = 14; c.rings = 1; return c


func _build_license_holo_aura() -> void:
	if _license_attach == null:
		return
	_license_aura = Node3D.new()
	_license_aura.name = "MasterLicenseHoloAura"
	_license_aura.visible = false
	_license_attach.add_child(_license_aura)
	var m_glint := ShaderMaterial.new(); m_glint.shader = SH_SPARK
	m_glint.set_shader_parameter("core_color", Color(0.92, 0.98, 1.0, 1.0))
	m_glint.set_shader_parameter("tail_color", Color(0.16, 0.86, 1.0, 1.0))
	m_glint.set_shader_parameter("hdr_energy", 2.4)
	m_glint.set_shader_parameter("radial_fresnel", 3.2)
	m_glint.set_shader_parameter("fade_alpha", 0.22)
	var orb := MeshInstance3D.new()
	var sp := SphereMesh.new(); sp.radius = 0.036; sp.height = 0.072; sp.radial_segments = 12; sp.rings = 6
	orb.mesh = sp; orb.position = Vector3(0.0, 0.04, 0.03)
	orb.material_override = m_glint; orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_license_aura.add_child(orb)
	var m_red := ShaderMaterial.new(); m_red.shader = SH_SPARK
	m_red.set_shader_parameter("core_color", Color(1.0, 0.88, 0.78, 1.0))
	m_red.set_shader_parameter("tail_color", Color(1.0, 0.14, 0.10, 1.0))
	m_red.set_shader_parameter("hdr_energy", 3.8)
	m_red.set_shader_parameter("fade_alpha", 0.48)
	var streak := MeshInstance3D.new()
	var sq := BoxMesh.new(); sq.size = Vector3(0.15, 0.008, 0.008)
	streak.mesh = sq; streak.position = Vector3(0.0, 0.045, 0.035)
	streak.material_override = m_red; streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_license_aura.add_child(streak)
	var lgt := OmniLight3D.new()
	lgt.light_color = Color(0.32, 0.92, 1.0); lgt.light_energy = 0.45; lgt.omni_range = 1.25; lgt.shadow_enabled = false
	lgt.position = Vector3(0.0, 0.05, 0.06)
	_license_aura.add_child(lgt)


func _setup_vfx_cache() -> void:
	# Pre-build ALL combat VFX geometry & compile ALL optical shaders ONCE -> 0ms shader hitch mid-fight!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 28
	for i in segs:
		var a0 := lerpf(-1.22, 1.22, float(i) / segs)
		var a1 := lerpf(-1.22, 1.22, float(i + 1) / segs)
		var w0 := 0.38 + 1.85 * pow(cos(a0 * 0.80), 1.45)
		var w1 := 0.38 + 1.85 * pow(cos(a1 * 0.80), 1.45)
		var r_out := 4.5
		var p0 := Vector3(sin(a0) * (r_out - w0), 0.0, -cos(a0) * (r_out - w0) + 3.2)
		var p1 := Vector3(sin(a0) * r_out, 0.0, -cos(a0) * r_out + 3.2)
		var p2 := Vector3(sin(a1) * r_out, 0.0, -cos(a1) * r_out + 3.2)
		var p3 := Vector3(sin(a1) * (r_out - w1), 0.0, -cos(a1) * (r_out - w1) + 3.2)
		st.set_uv(Vector2(float(i) / segs, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(float(i) / segs, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(float(i + 1) / segs, 1.0)); st.add_vertex(p2)
		st.set_uv(Vector2(float(i) / segs, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(float(i + 1) / segs, 1.0)); st.add_vertex(p2)
		st.set_uv(Vector2(float(i + 1) / segs, 0.0)); st.add_vertex(p3)
	st.generate_normals()
	_vfx_mesh_crescent = st.commit()

	# Pass 9 Tapered 265-deg Comet-Tail 3D Optical Blade-Sweep Ribbon for [F] Hyaku-nin Giri (crisp trailing slash gap!)
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w_segs := 36
	for i in w_segs:
		var u0 := float(i) / float(w_segs)
		var u1 := float(i + 1) / float(w_segs)
		var a0 := u0 * TAU * 0.74
		var a1 := u1 * TAU * 0.74
		var w0 := lerpf(0.03, 0.42, pow(u0, 1.15)) * (1.0 - smoothstep(0.92, 1.0, u0) * 0.60)
		var w1 := lerpf(0.03, 0.42, pow(u1, 1.15)) * (1.0 - smoothstep(0.92, 1.0, u1) * 0.60)
		var y0 := sin(a0) * 0.10 + (u0 - 0.5) * 0.12
		var y1 := sin(a1) * 0.10 + (u1 - 0.5) * 0.12
		var r_out := 1.0
		var r_in0 := r_out - w0
		var r_in1 := r_out - w1
		var p0 := Vector3(sin(a0) * r_in0, y0 - 0.04, -cos(a0) * r_in0)
		var p1 := Vector3(sin(a0) * r_out, y0 + 0.05, -cos(a0) * r_out)
		var p2 := Vector3(sin(a1) * r_out, y1 + 0.05, -cos(a1) * r_out)
		var p3 := Vector3(sin(a1) * r_in1, y1 - 0.04, -cos(a1) * r_in1)
		st_w.set_uv(Vector2(u0, 0.0)); st_w.add_vertex(p0)
		st_w.set_uv(Vector2(u0, 1.0)); st_w.add_vertex(p1)
		st_w.set_uv(Vector2(u1, 1.0)); st_w.add_vertex(p2)
		st_w.set_uv(Vector2(u0, 0.0)); st_w.add_vertex(p0)
		st_w.set_uv(Vector2(u1, 1.0)); st_w.add_vertex(p2)
		st_w.set_uv(Vector2(u1, 0.0)); st_w.add_vertex(p3)
		# Vertical outer-lip fin for unmistakable 3D volume from low camera angles!
		var q0 := Vector3(sin(a0) * r_out, y0 - 0.06, -cos(a0) * r_out)
		var q1 := Vector3(sin(a0) * r_out, y0 + 0.12, -cos(a0) * r_out)
		var q2 := Vector3(sin(a1) * r_out, y1 + 0.12, -cos(a1) * r_out)
		var q3 := Vector3(sin(a1) * r_out, y1 - 0.06, -cos(a1) * r_out)
		st_w.set_uv(Vector2(u0, 0.35)); st_w.add_vertex(q0)
		st_w.set_uv(Vector2(u0, 1.0));  st_w.add_vertex(q1)
		st_w.set_uv(Vector2(u1, 1.0));  st_w.add_vertex(q2)
		st_w.set_uv(Vector2(u0, 0.35)); st_w.add_vertex(q0)
		st_w.set_uv(Vector2(u1, 1.0));  st_w.add_vertex(q2)
		st_w.set_uv(Vector2(u1, 0.35)); st_w.add_vertex(q3)
	st_w.generate_normals()
	_vfx_mesh_whirl_arc = st_w.commit()

	# Curved Shunpo speed-wisp ribbon & vertical Air Helm Breaker plunge blade!
	var st_d := SurfaceTool.new()
	st_d.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var u0 := float(i) / 12.0; var u1 := float(i + 1) / 12.0
		var z0 := lerpf(-0.10, 0.85, u0); var z1 := lerpf(-0.10, 0.85, u1)
		var hw0 := lerpf(0.055, 0.008, u0); var hw1 := lerpf(0.055, 0.008, u1)
		var c0 := sin(u0 * PI) * 0.05; var c1 := sin(u1 * PI) * 0.05
		st_d.set_uv(Vector2(0.0, u0)); st_d.add_vertex(Vector3(c0 - hw0, -hw0, z0))
		st_d.set_uv(Vector2(1.0, u0)); st_d.add_vertex(Vector3(c0 + hw0,  hw0, z0))
		st_d.set_uv(Vector2(1.0, u1)); st_d.add_vertex(Vector3(c1 + hw1,  hw1, z1))
		st_d.set_uv(Vector2(0.0, u0)); st_d.add_vertex(Vector3(c0 - hw0, -hw0, z0))
		st_d.set_uv(Vector2(1.0, u1)); st_d.add_vertex(Vector3(c1 + hw1,  hw1, z1))
		st_d.set_uv(Vector2(0.0, u1)); st_d.add_vertex(Vector3(c1 - hw1, -hw1, z1))
	st_d.generate_normals()
	_vfx_mesh_afterimage_rib = st_d.commit()

	var st_p := SurfaceTool.new()
	st_p.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var u0 := float(i) / 16.0; var u1 := float(i + 1) / 16.0
		var y0 := lerpf(0.05, 3.25, u0); var y1 := lerpf(0.05, 3.25, u1)
		var z0 := -sin(u0 * PI) * 0.95 - 0.55; var z1 := -sin(u1 * PI) * 0.95 - 0.55
		var w0 := lerpf(0.18, 0.58, sin(u0 * PI)); var w1 := lerpf(0.18, 0.58, sin(u1 * PI))
		st_p.set_uv(Vector2(u0, 0.0)); st_p.add_vertex(Vector3(0.0, y0, z0 + w0))
		st_p.set_uv(Vector2(u0, 1.0)); st_p.add_vertex(Vector3(0.0, y0, z0 - w0))
		st_p.set_uv(Vector2(u1, 1.0)); st_p.add_vertex(Vector3(0.0, y1, z1 - w1))
		st_p.set_uv(Vector2(u0, 0.0)); st_p.add_vertex(Vector3(0.0, y0, z0 + w0))
		st_p.set_uv(Vector2(u1, 1.0)); st_p.add_vertex(Vector3(0.0, y1, z1 - w1))
		st_p.set_uv(Vector2(u1, 0.0)); st_p.add_vertex(Vector3(0.0, y1, z1 + w1))
	st_p.generate_normals()
	_vfx_mesh_plunge_blade = st_p.commit()

	_vfx_mesh_pressure_disc = PlaneMesh.new(); _vfx_mesh_pressure_disc.size = Vector2(2.2, 2.2)
	_vfx_mesh_scuff_plane = PlaneMesh.new(); _vfx_mesh_scuff_plane.size = Vector2(3.6, 3.6)
	_vfx_mesh_pyro_sph = SphereMesh.new(); _vfx_mesh_pyro_sph.radius = 1.45; _vfx_mesh_pyro_sph.height = 2.9; _vfx_mesh_pyro_sph.radial_segments = 14; _vfx_mesh_pyro_sph.rings = 8
	_vfx_mesh_spark_ray = BoxMesh.new(); _vfx_mesh_spark_ray.size = Vector3(0.016, 0.68, 0.016)
	_vfx_mesh_spark_flare = PlaneMesh.new(); _vfx_mesh_spark_flare.size = Vector2(1.45, 0.14)
	_vfx_mesh_spark_core = SphereMesh.new(); _vfx_mesh_spark_core.radius = 0.12; _vfx_mesh_spark_core.height = 0.24; _vfx_mesh_spark_core.radial_segments = 12; _vfx_mesh_spark_core.rings = 6

	# Pre-compiled Pass 9 Optical Shaders (0 Shader.new during combat!)
	_sh_vega_cyan = Shader.new()
	_sh_vega_cyan.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform float alpha_mul = 1.0; void fragment() { float edge = pow(clamp(UV.y, 0.0, 1.0), 1.8); float hot = pow(clamp(UV.y, 0.0, 1.0), 5.6); float tip = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265); vec3 col = mix(vec3(0.06, 0.72, 1.0), vec3(0.95, 0.99, 1.0), hot); ALBEDO = col * (3.0 + 5.2 * hot); ALPHA = clamp(edge * pow(tip, 0.55) * 0.94 * alpha_mul, 0.0, 1.0); }"
	_sh_vega_gold = Shader.new()
	_sh_vega_gold.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform float alpha_mul = 1.0; void fragment() { float edge = pow(clamp(UV.y, 0.0, 1.0), 1.9); float tip = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265); vec3 col = mix(vec3(1.0, 0.52, 0.02), vec3(1.0, 0.84, 0.14), edge); ALBEDO = col * (3.6 + 3.4 * edge); ALPHA = clamp(edge * pow(tip, 0.55) * 0.94 * alpha_mul, 0.0, 1.0); }"
	_sh_vega_crim = Shader.new()
	_sh_vega_crim.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform float alpha_mul = 1.0; void fragment() { float edge = pow(clamp(UV.y, 0.0, 1.0), 2.1); float tip = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265); vec3 col = mix(vec3(0.95, 0.04, 0.03), vec3(1.0, 0.22, 0.06), edge); ALBEDO = col * (4.2 + 4.4 * edge); ALPHA = clamp(edge * pow(tip, 0.55) * 0.95 * alpha_mul, 0.0, 1.0); }"
	_sh_whirlwind_sweep = Shader.new()
	_sh_whirlwind_sweep.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform vec3 sweep_col = vec3(0.20, 0.92, 1.0); uniform float alpha_mul = 1.0; uniform float hdr_e = 6.2; void fragment() { float comet = pow(clamp(UV.x, 0.0, 1.0), 1.90) * (1.0 - smoothstep(0.92, 1.0, UV.x)); float lead = smoothstep(0.68, 0.96, UV.x); float edge = pow(clamp(UV.y, 0.0, 1.0), 1.8); float blade = pow(clamp(UV.y, 0.0, 1.0), 5.2); vec3 col = mix(sweep_col, vec3(1.0, 0.99, 0.94), clamp(blade * 1.15 + lead * 0.55, 0.0, 0.94)); float a = clamp(comet * edge * alpha_mul, 0.0, 1.0); ALBEDO = col * hdr_e * (0.48 + 1.05 * blade); ALPHA = a; }"
	_sh_pressure_disc = Shader.new()
	_sh_pressure_disc.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform vec3 ring_col = vec3(1.0, 0.78, 0.24); uniform float alpha_mul = 1.0; void fragment() { float r = length(UV * 2.0 - vec2(1.0)); float band = exp(-pow((r - 0.78) / 0.095, 2.0)); float inner = exp(-pow(r / 0.36, 2.0)) * 0.06; float mask = smoothstep(1.0, 0.88, r); float a = clamp((band * 0.78 + inner) * mask * alpha_mul, 0.0, 1.0); vec3 col = mix(ring_col, vec3(1.0, 0.98, 0.90), clamp(band * 0.72, 0.0, 0.85)); ALBEDO = col * (4.2 + 3.0 * band); ALPHA = a; }"
	_sh_dash_wisp = Shader.new()
	_sh_dash_wisp.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform vec3 wisp_col = vec3(0.24, 0.90, 1.0); uniform float alpha_mul = 1.0; void fragment() { float along = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.12, UV.y); float across = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265); float a = clamp(along * pow(across, 1.3) * 0.78 * alpha_mul, 0.0, 1.0); ALBEDO = mix(wisp_col, vec3(0.95, 0.99, 1.0), pow(across, 3.0)) * 4.2; ALPHA = a; }"


func _add_fp_mesh(parent: Node3D, m: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m; mi.position = pos; mi.rotation_degrees = rot_deg
	mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)


func _setup_slash_vfx() -> void:
	# Pass 9 Dual Curved 3D Volumetric Slash Ribbons (horizontal sweep + curved vertical camber fin -> NEVER looks like a flat 1D pink stick from side angles, AND enables true intersecting 3D Cross-X!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 26
	var r_in := 0.86; var r_out := 2.28
	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := lerpf(-1.38, 1.38, u0)
		var a1 := lerpf(-1.38, 1.38, u1)
		var bow0 := sin(u0 * PI) * 0.22
		var bow1 := sin(u1 * PI) * 0.22
		var p0 := Vector3(sin(a0) * r_in, -0.05, -cos(a0) * r_in)
		var p1 := Vector3(sin(a0) * r_out, bow0, -cos(a0) * r_out)
		var p2 := Vector3(sin(a1) * r_out, bow1, -cos(a1) * r_out)
		var p3 := Vector3(sin(a1) * r_in, -0.05, -cos(a1) * r_in)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p2)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p2)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p3)
		# Orthogonal 3D plasma crest so side/low angles see full curved blade energy volume!
		var q0 := Vector3(sin(a0) * (r_out - 0.12), bow0 - 0.16, -cos(a0) * (r_out - 0.12))
		var q1 := Vector3(sin(a0) * r_out,          bow0 + 0.16, -cos(a0) * r_out)
		var q2 := Vector3(sin(a1) * r_out,          bow1 + 0.16, -cos(a1) * r_out)
		var q3 := Vector3(sin(a1) * (r_out - 0.12), bow1 - 0.16, -cos(a1) * (r_out - 0.12))
		st.set_uv(Vector2(u0, 0.42)); st.add_vertex(q0)
		st.set_uv(Vector2(u0, 1.0));  st.add_vertex(q1)
		st.set_uv(Vector2(u1, 1.0));  st.add_vertex(q2)
		st.set_uv(Vector2(u0, 0.42)); st.add_vertex(q0)
		st.set_uv(Vector2(u1, 1.0));  st.add_vertex(q2)
		st.set_uv(Vector2(u1, 0.42)); st.add_vertex(q3)
	st.generate_normals()
	var slash_mesh := st.commit()

	_sh_slash_arc = Shader.new()
	_sh_slash_arc.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 slash_color = vec3(0.24, 0.90, 1.0);
uniform float sweep = 0.0;
uniform float alpha_mult = 1.0;
uniform float intensity = 5.4;
void fragment() {
	float head = smoothstep(sweep - 0.72, sweep, UV.x) * (1.0 - smoothstep(sweep, sweep + 0.16, UV.x));
	float radial = smoothstep(0.0, 0.24, UV.y) * smoothstep(1.0, 0.70, UV.y);
	float core = pow(clamp(UV.y, 0.0, 1.0), 3.0) * head;
	float edge_fade = smoothstep(0.0, 0.09, UV.x) * smoothstep(1.0, 0.88, UV.x);
	float a = clamp((head * radial * 0.90 + core * 0.85) * edge_fade * alpha_mult, 0.0, 1.0);
	vec3 col = mix(slash_color, vec3(1.0, 0.98, 0.92), clamp(core * 1.25, 0.0, 0.90));
	ALBEDO = col * intensity * (0.45 + 0.95 * core);
	ALPHA = a;
}
"""
	_slash_vfx = MeshInstance3D.new(); _slash_vfx.name = "SlashArcVFX_A"; _slash_vfx.mesh = slash_mesh
	_slash_mat = ShaderMaterial.new(); _slash_mat.shader = _sh_slash_arc
	_slash_vfx.material_override = _slash_mat; _slash_vfx.visible = false
	_slash_vfx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_slash_vfx)

	_slash_vfx_b = MeshInstance3D.new(); _slash_vfx_b.name = "SlashArcVFX_B"; _slash_vfx_b.mesh = slash_mesh
	_slash_mat_b = ShaderMaterial.new(); _slash_mat_b.shader = _sh_slash_arc
	_slash_vfx_b.material_override = _slash_mat_b; _slash_vfx_b.visible = false
	_slash_vfx_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_slash_vfx_b)

	# Reusable 0-allocation dynamic impact flash light (illuminates armor & steel walls on sword clashes/deflects!)
	_impact_flash_light = OmniLight3D.new()
	_impact_flash_light.name = "CombatImpactFlash"
	_impact_flash_light.omni_range = 6.5
	_impact_flash_light.omni_attenuation = 1.4
	_impact_flash_light.shadow_enabled = false
	_impact_flash_light.light_energy = 0.0
	_impact_flash_light.visible = false
	add_child(_impact_flash_light)


func _setup_lock_marker() -> void:
	_lock_marker = MeshInstance3D.new()
	_lock_marker.name = "LockOnDiamond"
	var tm := TorusMesh.new(); tm.inner_radius = 0.24; tm.outer_radius = 0.30; tm.rings = 4; tm.ring_segments = 4
	_lock_marker.mesh = tm
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(1.0, 0.84, 0.16)
	lm.emission_enabled = true; lm.emission = Color(1.0, 0.84, 0.16); lm.emission_energy_multiplier = 4.0
	lm.no_depth_test = true
	_lock_marker.material_override = lm
	_lock_marker.visible = false
	_lock_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lock_marker)


func set_active_mode(active: bool) -> void:
	showcase_mode = false
	is_active = active
	visible = active
	set_physics_process(active)
	if _anim != null:
		_anim.active = active
	if active:
		_apply_camera_mode()
	else:
		velocity = Vector3.ZERO
		guard_held = false
		state = ActionState.IDLE
		if _slowmo_timer > 0.0:
			_slowmo_timer = 0.0
			Engine.time_scale = 1.0
		_hitstop_timer = 0.0
		if _slash_vfx != null and is_instance_valid(_slash_vfx): _slash_vfx.visible = false
		if _slash_vfx_b != null and is_instance_valid(_slash_vfx_b): _slash_vfx_b.visible = false
		if _license_aura != null and is_instance_valid(_license_aura): _license_aura.visible = false
		if _lock_marker != null and is_instance_valid(_lock_marker): _lock_marker.visible = false


func set_showcase_preview_mode(enabled: bool) -> void:
	## Live Role-Selection Hub Turntable Mode: animations, rigid weapon-in-hand bone locks & preview actions run smoothly with 0 movement/combat collision!
	showcase_mode = enabled
	if enabled:
		is_active = false
		qa_pose_locked = false
		visible = true
		velocity = Vector3.ZERO
		guard_held = false
		if _slowmo_timer > 0.0:
			_slowmo_timer = 0.0
			Engine.time_scale = 1.0
		_hitstop_timer = 0.0
		_set_3p_meshes_shadow_only(false)
		_set_head_hidden(false)
		if _fp_viewmodel != null and is_instance_valid(_fp_viewmodel):
			_fp_viewmodel.visible = false
		if _lock_marker != null and is_instance_valid(_lock_marker):
			_lock_marker.visible = false
		set_physics_process(true)
		if _anim != null:
			_anim.active = true
			_anim.speed_scale = 1.0
		weapon_drawn = true
		state = ActionState.IDLE
		_play_clip("sword_idle_combat", 0.0, true)
	else:
		if _license_aura != null and is_instance_valid(_license_aura):
			_license_aura.visible = false


func trigger_showcase_action(kind: String) -> void:
	## Plays authentic live animations + film SFX/VFX inside the S.P.D. Role-Selection Hub without modifying gameplay state!
	if not showcase_mode or _anim == null:
		return
	qa_pose_locked = false
	_anim.active = true
	_anim.speed_scale = 1.0
	match kind:
		"idle":
			weapon_drawn = true
			state = ActionState.IDLE
			_play_clip("sword_idle_combat", 0.14, true)
		"weapon":
			if not weapon_drawn:
				weapon_drawn = true
				if sfx:
					sfx.play_sfx("dr_holster_draw" if is_dekared() else "sword_draw", -2.0, 0.02)
					sfx.play_voice("vo_dr_magnum_draw" if is_dekared() else "vo_dsword_vega", -0.5, false)
				_enter_action(ActionState.SWORD_DRAW, "sword_draw", 1.15 if is_dekared() else 1.57, "DRAW_PREVIEW")
			else:
				weapon_drawn = false
				if sfx:
					sfx.play_sfx("dr_gun_spin" if is_dekared() else "sword_sheath", -2.5, 0.02)
				_enter_action(ActionState.VICTORY_SHEATH, "victory_sheath", 1.38 if is_dekared() else 1.83, "SHEATH_PREVIEW")
		"rollcall":
			weapon_drawn = true
			if sfx:
				sfx.play_voice("vo_dr_rollcall" if is_dekared() else "vo_rollcall", 0.6, true)
			_enter_action(ActionState.ROLLCALL, "rollcall", 2.47, "ROLLCALL_PREVIEW")
		"skill":
			weapon_drawn = true
			if sfx:
				sfx.play_voice("vo_dr_effort" if is_dekared() else "vo_dm_effort", -0.8, false)
				sfx.play_sfx("dr_magnum_rapid" if is_dekared() else "sword_slash_heavy", -1.5, 0.02)
			_enter_action(ActionState.WHIRLWIND, "whirlwind", 1.77, "SKILL_PREVIEW")
			_spawn_ring_vfx(global_position + Vector3(0.0, 1.18, 0.0), Color(1.0, 0.24, 0.16) if is_dekared() else Color(0.20, 0.92, 1.0), 3.6, 0.48)
		"judgement":
			weapon_drawn = false
			if sfx:
				sfx.play_sfx("dr_license_flip" if is_dekared() else "judge_open", -1.8, 0.0)
				sfx.play_voice("vo_dr_judgement" if is_dekared() else "vo_judgement", 0.5, true)
			_enter_action(ActionState.JUDGEMENT_TIME, "judgement_time", 2.50, "JUDGEMENT_PREVIEW")
		"ultimate":
			weapon_drawn = true
			if sfx:
				sfx.play_sfx("dr_hybrid_combine" if is_dekared() else "vega_impulse", -1.0, 0.0)
				sfx.play_voice("vo_dr_hybrid" if is_dekared() else "vo_vega_slash", 0.6, true)
			_enter_action(ActionState.VEGA_IMPULSE, "vega_impulse", 2.77, "ULT_PREVIEW")
			_spawn_ring_vfx(global_position + Vector3(0.0, 1.15, 0.0), Color(1.0, 0.24, 0.14) if is_dekared() else Color(0.22, 0.90, 1.0), 3.4, 0.55)


func set_first_person(fp: bool) -> void:
	is_first_person = fp
	if is_active:
		_apply_camera_mode()


func _apply_camera_mode() -> void:
	if not is_active:
		return
	if is_first_person:
		_cam_1p.current = true
		_set_3p_meshes_shadow_only(true)
		_set_head_hidden(true)
		if _fp_viewmodel: _fp_viewmodel.visible = true
	else:
		_cam_3p.current = true
		_set_3p_meshes_shadow_only(false)
		_set_head_hidden(false)
		if _fp_viewmodel: _fp_viewmodel.visible = false


func _set_3p_meshes_shadow_only(shadow_only: bool) -> void:
	if _3p_shadow_proxy != null and is_instance_valid(_3p_shadow_proxy):
		for mi in _3p_meshes:
			if is_instance_valid(mi):
				mi.visible = not shadow_only
		return
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for mi in _3p_meshes:
		if is_instance_valid(mi):
			mi.cast_shadow = mode


func _set_head_hidden(hidden: bool) -> void:
	if _skel == null or _head_bone_idx < 0:
		return
	_skel.set_bone_pose_scale(_head_bone_idx, Vector3(0.001, 0.001, 0.001) if hidden else Vector3.ONE)


func set_camera_context(env_mode: int) -> void:
	camera_env_mode = env_mode


func trigger_jump() -> void:
	if not is_active or _is_busy_combat():
		return
	if is_on_floor():
		velocity.y = jump_speed
		if sfx: sfx.play_sfx("phantom_dash", -9.5, 0.05, 1.24)


func get_active_camera() -> Camera3D:
	return _cam_1p if is_first_person else _cam_3p


func handle_mouse_motion(rel: Vector2) -> void:
	if not is_active:
		return
	cam_yaw -= rel.x * 0.0032
	cam_pitch = clampf(cam_pitch - rel.y * 0.0028, -1.02 if is_first_person else -0.95, 0.92 if is_first_person else 0.72)


func handle_zoom(delta_dist: float) -> void:
	if not is_active or is_first_person:
		return
	cam_dist = clampf(cam_dist + delta_dist, 2.3, 6.8)


func _get_all_combat_targets() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for grp in ["alienizer_enemies", "training_dummies"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is Node3D and is_instance_valid(n):
				if n.get("is_ko") == true or n.get("entity_enabled") == false:
					continue
				out.append(n as Node3D)
	return out


func find_nearest_enemy(max_range: float = 28.0) -> Node3D:
	if is_instance_valid(lock_target) and lock_target.get("is_ko") != true and lock_target.get("entity_enabled") != false:
		if global_position.distance_to(lock_target.global_position) <= max_range:
			return lock_target
	var best: Node3D = null
	var best_d := max_range
	for t in _get_all_combat_targets():
		var d := global_position.distance_to(t.global_position)
		if d < best_d:
			best_d = d
			best = t
	return best


func _face_node_if_valid(tgt: Node3D) -> void:
	if tgt == null or not is_instance_valid(tgt):
		return
	var dir := tgt.global_position - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.04:
		rotation.y = atan2(-dir.x, -dir.z)


func toggle_lock_on() -> void:
	if not is_active:
		return
	if is_instance_valid(lock_target):
		lock_target = null
		if _lock_marker: _lock_marker.visible = false
		voice_line_triggered.emit("VISOR S.P.D.", "Đã hủy khóa mục tiêu.")
		return
	var best := find_nearest_enemy(44.0 if is_dekared() else 32.0)
	if best != null:
		lock_target = best
		if sfx: sfx.play_sfx("hq_console_beep", -6.0, 0.02, 1.32)
		voice_line_triggered.emit("VISOR S.P.D.", "KHÓA MỤC TIÊU: %s!" % str(best.get("display_name") if best.get("display_name") != null else "ALIENIZER"))
	else:
		voice_line_triggered.emit("VISOR S.P.D.", "Không có kẻ địch trong tầm quét 32m.")


func trigger_toggle_sword() -> void:
	if not is_active or _is_busy_combat():
		return
	if is_dekared():
		if not weapon_drawn:
			weapon_drawn = true
			if sfx:
				sfx.play_sfx("dr_holster_draw", -1.2, 0.03, 1.00)
				sfx.play_voice("vo_dr_magnum_draw", -0.5, false)
			_enter_action(ActionState.SWORD_DRAW, "sword_draw", 1.15, "SONG SÚNG D-MAGNUM 01 & 02!")
			voice_line_triggered.emit("DEKARED #01", "D-Magnum 01 & 02! Lên nòng sẵn sàng xuất kích!!")
		else:
			weapon_drawn = false
			if sfx: sfx.play_sfx("dr_gun_spin", -2.5, 0.03, 1.04)
			_enter_action(ActionState.VICTORY_SHEATH, "victory_sheath", 1.38, "THU SÚNG D-MAGNUM")
			voice_line_triggered.emit("DEKARED #01", "Xoay súng thu về bao hông! Roger!")
		return
	if not weapon_drawn:
		weapon_drawn = true
		if sfx:
			sfx.play_voice("vo_dsword_vega", -0.5, false)
		_enter_action(ActionState.SWORD_DRAW, "sword_draw", 1.57, "D-SWORD VEGA!")
		voice_line_triggered.emit("DEKAMASTER #100", "D-Sword Vega! Sẵn sàng nghênh chiến!")
	else:
		weapon_drawn = false
		_enter_action(ActionState.VICTORY_SHEATH, "victory_sheath", 1.83, "THU KIẾM D-SWORD VEGA")
		voice_line_triggered.emit("DEKAMASTER #100", "Thu kiếm về ngàm từ tính hông trái.")


func set_drawn_sword_guard_pose() -> void:
	weapon_drawn = true
	state = ActionState.IDLE
	if _clips.get("sword_idle_combat", &"") != &"":
		_play_clip("sword_idle_combat", 0.14)
		return
	var fl_name: StringName = _clips.get("sword_flourish", &"")
	if _anim != null and fl_name != &"":
		_anim.play(fl_name, 0.0)
		_anim.seek(2.2, true)
		_anim.pause()
		_current_clip = str(fl_name) + " (Guard)"


func qa_freeze_pose(clip_key: String, seek_s: float, drawn: bool) -> void:
	qa_pose_locked = true
	weapon_drawn = drawn
	velocity = Vector3.ZERO
	var aname: StringName = _clips.get(clip_key, &"")
	if _anim != null and aname != &"" and _anim.has_animation(aname):
		_anim.play(aname, 0.0)
		_anim.seek(seek_s, true)
		_anim.pause()
		_current_clip = str(aname)
	if _license_aura != null:
		_license_aura.visible = (clip_key == "judgement_time" or clip_key == "emergency_henshin")


func set_guard_held(held: bool) -> void:
	if not is_active:
		guard_held = false
		return
	if held and not weapon_drawn:
		weapon_drawn = true
	if held and not guard_held:
		_guard_press_time = _time
		if sfx:
			if is_dekared(): sfx.play_sfx("dr_slide_click", -3.0, 0.04, 1.04)
			else: sfx.play_sfx("sword_sheath", -6.5, 0.04, 1.26)
	guard_held = held
	if held and not _is_busy_combat():
		state = ActionState.GUARD_PARRY
		_play_clip("guard_parry", 0.08)
	elif not held and state == ActionState.GUARD_PARRY:
		state = ActionState.IDLE
		set_drawn_sword_guard_pose()


func trigger_primary_attack() -> void:
	if not is_active or _is_busy_combat():
		return
	guard_held = false
	# Aerial Helm Breaker when jumping!
	if not is_on_floor():
		weapon_drawn = true
		_helm_slammed = false
		if sfx: sfx.play_sfx("phantom_dash", -4.0, 0.04, 1.12)
		if is_dekared():
			_enter_action(ActionState.AIR_HELMBREAKER, "air_helmbreaker", 1.20, "AIR DROP-SHOT!!")
			_fire_magnum_shot(true, 95.0, "AIR D-MAGNUM 01!")
			_fire_magnum_shot(false, 95.0, "AIR D-MAGNUM 02!")
		else:
			_enter_action(ActionState.AIR_HELMBREAKER, "air_helmbreaker", 1.30, "AIR HELM BREAKER!!")
		velocity.y = minf(velocity.y, -11.5)
		return
	_face_node_if_valid(find_nearest_enemy(36.0 if (is_dekared() and weapon_drawn) else 5.5))
	if weapon_drawn:
		if is_dekared():
			_enter_action(ActionState.SWORD_SLASH, "sword_slash", 1.58, "SONG SÚNG D-MAGNUM GUN-FU!")
			_hit_windows_fired = [false, false, false]
			return
		var step := _sword_combo_idx % 4
		_sword_combo_idx += 1
		match step:
			0:
				_enter_action(ActionState.SWORD_SLASH, "sword_slash", 2.15, "VEGA SLASH COMBO!")
				_hit_windows_fired = [false, false, false]
			1:
				_enter_action(ActionState.HYAKUNIN_CHAIN5, "hyakunin_chain5", 3.10, "BÁCH NHÂN TRẢM 5 LIÊN KIẾM!")
				_hit_windows_fired = [false, false, false, false, false]
			2:
				_enter_action(ActionState.CROSS_X_EXEC, "cross_x_exec", 2.10, "THẬP TỰ PHÁN QUYẾT (CROSS-X)!")
				_hit_windows_fired = [false, false]
			_:
				if sfx: sfx.play_sfx("phantom_dash", -6.5, 0.04, 1.16)
				_enter_action(ActionState.SWORD_THRUST, "sword_thrust", 1.38, "ĐỘT KÍCH XUYÊN TÂM!")
				_hit_windows_fired = [false]
	else:
		var mstep := _melee_combo_idx % 2
		_melee_combo_idx += 1
		if mstep == 0:
			_enter_action(ActionState.MELEE, "melee", 1.95, "CẬN CHIẾN 3 ĐÒN!")
			_hit_windows_fired = [false, false, false]
		else:
			_enter_action(ActionState.UNARMED_ROUNDHOUSE, "unarmed_roundhouse", 2.30, "LIÊN HOÀN QUYỀN CƯỚC JUUKUNDOU!" if is_dekared() else "LIÊN HOÀN QUYỀN CƯỚC CHÓ SĂN!")
			_hit_windows_fired = [false, false, false]


func trigger_iaido_blink_slash() -> void:
	if not is_active or _is_busy_combat(): return
	if _iaido_cd > 0.05:
		voice_line_triggered.emit("D-MAGNUM 01 & 02" if is_dekared() else "D-SWORD VEGA", "%s đang hồi (%.1fs)!" % ["Quick-Draw Snap Shot" if is_dekared() else "Nhất Kích Cư Hợp Trảm", _iaido_cd])
		return
	_iaido_cd = 5.0
	weapon_drawn = true
	_face_node_if_valid(find_nearest_enemy(40.0 if is_dekared() else 8.0))
	if is_dekared():
		if sfx:
			sfx.play_sfx("dr_holster_draw", -1.5, 0.02, 1.08)
			sfx.play_sfx("phantom_dash", -4.5, 0.03, 1.08)
		_enter_action(ActionState.IAIDO_BLINK, "iaido_blink", 1.15, "QUICK-DRAW SNAP SHOT!!")
		_hit_windows_fired = [false]
		voice_line_triggered.emit("DEKARED #01", "Juukundou Quick-Draw! Rút súng tức thời bắn đôi chí mạng!!")
		return
	if sfx:
		sfx.play_sfx("sword_sheath", -6.5, 0.02, 1.18)
		sfx.play_sfx("phantom_dash", -4.5, 0.03)
	_enter_action(ActionState.IAIDO_BLINK, "iaido_blink", 1.60, "NHẤT KÍCH CƯ HỢP TRẢM!")
	_hit_windows_fired = [false]
	voice_line_triggered.emit("DEKAMASTER #100", "Nhất Kích Cư Hợp Trảm — Rút kiếm chớp nhoáng!")


func trigger_rising_vega_fang() -> void:
	if not is_active or _is_busy_combat(): return
	if _rising_cd > 0.05:
		voice_line_triggered.emit("D-MAGNUM 01 & 02" if is_dekared() else "D-SWORD VEGA", "%s đang hồi (%.1fs)!" % ["Akimbo Rapid Burst" if is_dekared() else "Thượng Trảm Vega Fang", _rising_cd])
		return
	_rising_cd = 4.5
	weapon_drawn = true
	_face_node_if_valid(find_nearest_enemy(40.0 if is_dekared() else 6.0))
	if is_dekared():
		if sfx: sfx.play_sfx("dr_magnum_rapid", -1.2, 0.03, 1.04)
		_enter_action(ActionState.RISING_FANG, "rising_fang", 1.35, "AKIMBO RAPID BURST!!")
		_hit_windows_fired = [false]
		voice_line_triggered.emit("DEKARED #01", "D-Magnum Akimbo Rapid Burst — Liên xạ phá giáp!!")
		return
	if sfx: sfx.play_sfx("phantom_dash", -6.5, 0.04, 1.08)
	_enter_action(ActionState.RISING_FANG, "rising_fang", 1.48, "THƯỢNG TRẢM VEGA FANG!")
	_hit_windows_fired = [false]
	voice_line_triggered.emit("DEKAMASTER #100", "Thượng Trảm Vega Fang — Hất tung địch!")


func trigger_spinning_back_slash() -> void:
	if not is_active or _is_busy_combat(): return
	if _spin_back_cd > 0.05:
		voice_line_triggered.emit("D-MAGNUM 01 & 02" if is_dekared() else "D-SWORD VEGA", "%s đang hồi (%.1fs)!" % ["Back-Spin Gun Sweep" if is_dekared() else "Hồi Toàn Bối Trảm", _spin_back_cd])
		return
	_spin_back_cd = 4.0
	weapon_drawn = true
	if is_dekared():
		if sfx: sfx.play_sfx("dr_gun_spin", -2.2, 0.03, 1.06)
		_enter_action(ActionState.SPIN_BACK_SLASH, "spin_back_slash", 1.48, "BACK-SPIN GUN SWEEP 360°!")
		_hit_windows_fired = [false]
		voice_line_triggered.emit("DEKARED #01", "Xoay ngược 360° quét đạn D-Magnum!!")
		return
	if sfx: sfx.play_sfx("phantom_dash", -6.0, 0.04)
	_enter_action(ActionState.SPIN_BACK_SLASH, "spin_back_slash", 1.54, "HỒI TOÀN BỐI TRẢM 360°!")
	_hit_windows_fired = [false]


func trigger_cross_x_execution() -> void:
	if not is_active or _is_busy_combat(): return
	if _cross_x_cd > 0.05:
		voice_line_triggered.emit("D-MAGNUM 01 & 02" if is_dekared() else "D-SWORD VEGA", "%s đang hồi (%.1fs)!" % ["Cross-Fire Magnum X" if is_dekared() else "Thập Tự Phán Quyết Cross-X", _cross_x_cd])
		return
	_cross_x_cd = 6.5
	weapon_drawn = true
	_face_node_if_valid(find_nearest_enemy(42.0 if is_dekared() else 6.5))
	if is_dekared():
		if sfx: sfx.play_voice("vo_dr_effort", -1.2, false)
		_enter_action(ActionState.CROSS_X_EXEC, "cross_x_exec", 1.58, "CROSS-FIRE MAGNUM X!!")
		_hit_windows_fired = [false, false]
		voice_line_triggered.emit("DEKARED #01", "Song Súng Giao Hỏa — CROSS-FIRE MAGNUM X!!")
		return
	if sfx:
		sfx.play_voice("vo_dm_effort", -1.5, false)
	_enter_action(ActionState.CROSS_X_EXEC, "cross_x_exec", 2.12, "THẬP TỰ PHÁN QUYẾT — CROSS-X!!")
	_hit_windows_fired = [false, false]
	voice_line_triggered.emit("DEKAMASTER #100", "Thập Tự Phán Quyết — Chém chữ X kết liễu!")


func trigger_tactical_dodge() -> void:
	if not is_active or _dodge_cd > 0.05:
		return
	if _is_busy_combat() and not _can_dodge_cancel():
		return
	_dodge_cd = 2.0
	_iframe_timer = 0.48
	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): inp.y -= 1.0
	if Input.is_key_pressed(KEY_S): inp.y += 1.0
	if Input.is_key_pressed(KEY_A): inp.x -= 1.0
	if Input.is_key_pressed(KEY_D): inp.x += 1.0
	if inp.length_squared() > 0.01:
		var cb := Basis(Vector3.UP, cam_yaw)
		_dash_dir = (cb * Vector3(inp.x, 0.0, inp.y)).normalized()
	else:
		_dash_dir = -global_transform.basis.x
	if sfx: sfx.play_sfx("phantom_dash", -3.0)
	_spawn_phantom_afterimage(0.35)
	_enter_action(ActionState.TACTICAL_DODGE, "tactical_dodge", 1.04, "LÁCH BƯỚC NÉ ĐÒN!")


func _can_dodge_cancel() -> bool:
	if state in [ActionState.JUDGEMENT_TIME, ActionState.VEGA_IMPULSE, ActionState.EMERGENCY_HENSHIN, ActionState.TACTICAL_DODGE, ActionState.PHANTOM_DASH]:
		return false
	return _action_duration > 0.1 and (_action_timer / _action_duration) >= 0.56


func trigger_secondary_flourish() -> void:
	if not is_active or _is_busy_combat():
		return
	var was_drawn := weapon_drawn
	weapon_drawn = true
	if sfx:
		if not was_drawn:
			sfx.play_sfx("dr_holster_draw" if is_dekared() else "sword_draw", -2.0)
		else:
			sfx.play_sfx("dr_gun_spin" if is_dekared() else "phantom_dash", -4.5 if is_dekared() else -7.0, 0.04, 1.04 if is_dekared() else 1.12)
	if is_dekared():
		_enter_action(ActionState.SWORD_FLOURISH, "sword_flourish", 1.65, "SONG SÚNG D-MAGNUM GUARD!")
		voice_line_triggered.emit("DEKARED #01", "D-Magnum Gun-Fu — Ngắm bắn sẵn sàng!!")
		return
	_enter_action(ActionState.SWORD_FLOURISH, "sword_flourish", 2.50, "HYAKU-NIN GIRI GUARD!")
	voice_line_triggered.emit("DEKAMASTER #100", "Bách Nhân Trảm — Tư thế thủ 90°!")


func trigger_whirlwind() -> void:
	if not is_active or _is_busy_combat():
		return
	if _whirlwind_cd > 0.05:
		voice_line_triggered.emit("D-MAGNUM 01 & 02" if is_dekared() else "D-SWORD VEGA", "%s đang hồi (%.1fs)!" % ["Gun-Kata 360°" if is_dekared() else "Bách Nhân Trảm 360°", _whirlwind_cd])
		return
	weapon_drawn = true
	_whirlwind_cd = 4.2
	if sfx:
		sfx.play_voice("vo_dr_effort" if is_dekared() else "vo_dm_effort", -0.8, false)
		if is_dekared(): sfx.play_sfx("dr_gun_spin", -2.5, 0.03, 1.06)
	if is_dekared():
		_enter_action(ActionState.WHIRLWIND, "whirlwind", 1.77, "GUN-KATA 360° — THẬP BÁT LIÊN XẠ!!")
		_hit_windows_fired = [false, false]
		_spawn_ring_vfx(global_position + Vector3(0.0, 1.18, 0.0), Color(1.0, 0.24, 0.16), 5.6, 0.44)
		voice_line_triggered.emit("DEKARED #01", "JU-HATSU-REN! XOAY SÚNG GUN-KATA 360° QUÉT SẠCH!!")
		return
	_enter_action(ActionState.WHIRLWIND, "whirlwind", 1.77, "HYAKU-NIN GIRI 360°!!")
	_hit_windows_fired = [false, false]
	_spawn_ring_vfx(global_position + Vector3(0.0, 1.15, 0.0), Color(0.18, 0.90, 1.0), 4.6, 0.42)
	voice_line_triggered.emit("DEKAMASTER #100", "BÁCH NHÂN TRẢM — QUÉT KIẾM 360°!!")


func trigger_phantom_dash() -> void:
	if not is_active or _dash_cd > 0.05:
		return
	if state in [ActionState.JUDGEMENT_TIME, ActionState.VEGA_IMPULSE, ActionState.EMERGENCY_HENSHIN]:
		return
	_dash_cd = 1.45
	_iframe_timer = 0.36
	_dash_ghost_cd = 0.0
	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): inp.y -= 1.0
	if Input.is_key_pressed(KEY_S): inp.y += 1.0
	if Input.is_key_pressed(KEY_A): inp.x -= 1.0
	if Input.is_key_pressed(KEY_D): inp.x += 1.0
	if inp.length_squared() > 0.01:
		var cb := Basis(Vector3.UP, cam_yaw)
		_dash_dir = (cb * Vector3(inp.x, 0.0, inp.y)).normalized()
		rotation.y = atan2(-_dash_dir.x, -_dash_dir.z)
	else:
		_dash_dir = -global_transform.basis.z
	if sfx:
		sfx.play_sfx("phantom_dash", -2.5)
		if is_dekared(): sfx.play_sfx("dr_boot_skid", -4.5, 0.04, 1.06)
	_enter_action(ActionState.PHANTOM_DASH, "phantom_dash", 0.56, "PHANTOM DASH!")


func trigger_emergency_henshin() -> void:
	if not is_active or _is_busy_combat():
		return
	if _henshin_cd > 0.05:
		voice_line_triggered.emit("SP LICENSE #01" if is_dekared() else "MASTER LICENSE #100", "Emergency Face On đang hồi (%.1fs)!" % _henshin_cd)
		return
	_henshin_cd = 16.0
	weapon_drawn = false
	hp = minf(max_hp, hp + 320.0)
	vega_gauge = minf(100.0, vega_gauge + 30.0)
	_speed_buff_timer = 9.0
	if sfx:
		sfx.play_voice("vo_dr_emergency" if is_dekared() else "vo_emergency_henshin", 0.5, true)
	_enter_action(ActionState.EMERGENCY_HENSHIN, "emergency_henshin", 2.23, "EMERGENCY! FACE ON!")
	_spawn_ring_vfx(global_position + Vector3(0.0, 1.15, 0.0), Color(1.0, 0.22, 0.16) if is_dekared() else Color(0.24, 0.86, 1.0), 3.4, 0.65)
	_spawn_ring_vfx(global_position + Vector3(0.0, 1.45, 0.0), Color(1.0, 0.82, 0.22), 2.8, 0.55)
	if is_dekared():
		voice_line_triggered.emit("DEKARED #01", "EMERGENCY! DEKARANGER — FACE ON!! (+320 HP · +22% TỐC ĐỘ GUN-FU!)")
	else:
		voice_line_triggered.emit("DEKAMASTER #100", "EMERGENCY! DEKAMASTER — FACE ON!! (+320 HP · +22% TỐC ĐỘ KIẾM!)")


func trigger_judgement_time(explicit_target: Node3D = null, force_qa: bool = false) -> void:
	if not is_active:
		return
	if not force_qa and (_is_busy_combat() or _judgement_cd > 0.05):
		return
	_judgement_cd = 6.0
	weapon_drawn = false
	var tgt := explicit_target if explicit_target != null else find_nearest_enemy(36.0)
	_face_node_if_valid(tgt)
	if sfx:
		sfx.play_voice("vo_dr_judgement" if is_dekared() else "vo_judgement", 0.5, true)
	_enter_action(ActionState.JUDGEMENT_TIME, "judgement_time", 2.50, "JUDGEMENT TIME!!")
	judgement_started.emit(tgt)
	voice_line_triggered.emit("DEKARED #01" if is_dekared() else "DEKAMASTER #100", "JUDGEMENT TIME!! Tòa Án Vũ Trụ — Đang xét xử tội danh Alienizer!!")


func trigger_vega_impulse(force_qa: bool = false) -> void:
	if not is_active:
		return
	if not force_qa and _is_busy_combat():
		return
	if not force_qa and vega_gauge < 70.0:
		var w_lbl := "HYBRID MAGNUM" if is_dekared() else "D-SWORD VEGA"
		var u_lbl := "HYBRID MAGNUM FIRE BURST!" if is_dekared() else "VEGA IMPULSE!"
		voice_line_triggered.emit(w_lbl, "Cần ít nhất 70%% Gauge (hoặc [J] JUDGEMENT TIME!) để phóng %s (Hiện tại: %d%%)" % [u_lbl, int(vega_gauge)])
		return
	vega_gauge = 0.0 if not force_qa else 100.0
	weapon_drawn = true
	_vega_wave_fired = false
	_face_node_if_valid(find_nearest_enemy(40.0))
	if sfx:
		if is_dekared():
			sfx.play_sfx("dr_hybrid_combine", -0.5, 0.0)
		else:
			sfx.play_sfx("vega_impulse", -0.5, 0.0)
	_enter_action(ActionState.VEGA_IMPULSE, "vega_impulse", 2.77, "HYBRID MAGNUM!!" if is_dekared() else "VEGA IMPULSE!!")
	_spawn_ring_vfx(global_position + Vector3(0.0, 1.15, 0.0), Color(1.0, 0.24, 0.14) if is_dekared() else Color(0.22, 0.90, 1.0), 3.6, 0.55)
	if is_dekared():
		voice_line_triggered.emit("DEKARED #01", "HỢP NHẤT SONG SÚNG — HYBRID MAGNUM: MOONLIGHT FIRE BURST!!")
	else:
		voice_line_triggered.emit("DEKAMASTER #100", "NHẤT ĐAO TẤT SÁT — VEGA IMPULSE!!")


func trigger_victory_sheath() -> void:
	if not is_active:
		return
	weapon_drawn = false
	if sfx:
		sfx.play_voice("vo_dr_victory" if is_dekared() else "vo_victory_complete", 0.5, true)
	_enter_action(ActionState.VICTORY_SHEATH, "victory_sheath", 1.83, "HOÀN THÀNH PHÁN XÉT!")
	if is_dekared():
		voice_line_triggered.emit("DEKARED #01", "Roger! Đã hoàn thành nhiệm vụ xóa sổ — Rực lửa S.P.D. #01!!")
	else:
		voice_line_triggered.emit("DEKAMASTER #100", "Bấy nhiêu đó vẫn còn quá ít đối với Chó Săn Địa Ngục!")


func trigger_talk_command() -> void:
	if not is_active or _is_busy_combat():
		return
	if sfx: sfx.play_voice("vo_dr_command" if is_dekared() else "vo_command", 0.5, true)
	_enter_action(ActionState.TALK, "talk", 3.00, "RA LỆNH CHỈ HUY")
	if is_dekared():
		voice_line_triggered.emit("BANBAN AKAZA · DEKARED #01", "Tiến lên nào! Toàn bộ hệ thống Căn Cứ DekaBase sẵn sàng xuất kích — Roger!!")
	else:
		voice_line_triggered.emit("CHỈ HUY DOGGIE KRUGER", "Toàn đơn vị S.P.D. vào vị trí! Chuẩn bị xuất kích DekaBase Robo!")


func trigger_rollcall() -> void:
	if not is_active or _is_busy_combat():
		return
	vega_gauge = minf(100.0, vega_gauge + 35.0)
	if sfx:
		sfx.play_voice("vo_dr_rollcall" if is_dekared() else "vo_rollcall", 1.0, true)
	_enter_action(ActionState.ROLLCALL, "rollcall", 2.47, "ROLL-CALL #01!" if is_dekared() else "ROLL-CALL #100!")
	if is_dekared():
		voice_line_triggered.emit("DEKARED #01", "MỘT! Căm ghét tội ác tàn bạo — DEKARED!! (Hitotsu! Hidoi akuji wo nikumi!)")
	else:
		voice_line_triggered.emit("DEKAMASTER #100", "Chó săn Địa Ngục — DekaMaster!! (Jigoku no Banken!)")


func try_deflect_incoming_laser(bolt_pos: Vector3, attacker: Node3D) -> bool:
	if not is_active or not weapon_drawn:
		return false
	var is_guarding := guard_held or state == ActionState.GUARD_PARRY or state == ActionState.SWORD_FLOURISH
	if not is_guarding:
		return false
	var to_atk := bolt_pos - global_position
	to_atk.y = 0.0
	var fwd := -global_transform.basis.z
	if to_atk.length_squared() > 0.01 and fwd.dot(to_atk.normalized()) < -0.25:
		return false
	deflected_count += 1
	vega_gauge = minf(100.0, vega_gauge + 18.0)
	shake_strength = maxf(shake_strength, 0.22)
	if sfx:
		if is_dekared(): sfx.play_sfx("dr_magnum_01", -1.5, 0.03, 1.08)
		else: sfx.play_sfx("deflect", -1.0)
	if not _is_busy_combat():
		_enter_action(ActionState.LASER_DEFLECT_TRI, "laser_deflect_tri", 1.15, "CHẶN ĐẠN D-MAGNUM!" if is_dekared() else "TAM LIÊN PHẢN ĐẠN LAZE!")
	var deflect_origin := global_position + Vector3(0.0, 1.25, 0.0) + fwd * 0.65
	_spawn_spark_burst(deflect_origin, Color(1.0, 0.34, 0.20) if is_dekared() else Color(1.0, 0.88, 0.22), 1.45)
	_spawn_ring_vfx(deflect_origin, Color(1.0, 0.28, 0.18) if is_dekared() else Color(0.24, 0.92, 1.0), 1.5, 0.25)
	var ret_dir := ((attacker.global_position + Vector3(0.0, 1.2, 0.0)) - deflect_origin).normalized() if (attacker != null and is_instance_valid(attacker)) else fwd
	laser_deflected.emit(deflect_origin, ret_dir)
	if is_dekared():
		voice_line_triggered.emit("CHẶN ĐẠN D-MAGNUM #01!", "BẮN CHẶN & PHẢN TIA LAZE! (+18%% Hybrid Gauge · Tổng chặn: %d)" % deflected_count)
	else:
		voice_line_triggered.emit("PHẢN ĐẠN D-SWORD VEGA!", "BẬT NGƯỢC TIA LAZE! (+18%% Vega Gauge · Tổng phản đạn: %d)" % deflected_count)
	return true


func take_player_damage(dmg: float, from_pos: Vector3, label: String = "ĐÒN ALIENIZER") -> void:
	if not is_active or _iframe_timer > 0.0:
		return
	var is_guarding := guard_held or state == ActionState.GUARD_PARRY
	if is_guarding:
		var is_perfect := (_time - _guard_press_time) <= 0.38
		if sfx:
			if is_dekared(): sfx.play_sfx("dr_slide_click", -2.0, 0.03, 1.12)
			else: sfx.play_sfx("deflect", -1.5)
		_spawn_spark_burst(global_position + Vector3(0.0, 1.2, 0.0) - global_transform.basis.z * 0.5, Color(1.0, 0.34, 0.20) if is_dekared() else Color(1.0, 0.85, 0.20), 1.3)
		vega_gauge = minf(100.0, vega_gauge + (22.0 if is_perfect else 10.0))
		if is_perfect:
			deflected_count += 1
			_face_node_if_valid_pos(from_pos)
			_enter_action(ActionState.PARRY_RIPOSTE, "parry_riposte", 1.25 if is_dekared() else 1.68, "XẠ KÍCH PHẢN ĐÒN TỨC THÌ!" if is_dekared() else "GẠT ĐÒN PHẢN TRẢM TỨC THÌ!")
			_hit_windows_fired = [false]
			if is_dekared():
				voice_line_triggered.emit("PHẢN ĐÒN HOÀN HẢO #01!", "Né & bắn phản đòn %s bằng Song Súng D-Magnum! (+22%% Hybrid!)" % label)
			else:
				voice_line_triggered.emit("PHẢN ĐÒN HOÀN HẢO!", "Gạt đòn %s & phản trảm tức thì bằng D-Sword Vega! (+22%% Vega!)" % label)
			return
		dmg *= 0.15
	hp = maxf(80.0, hp - dmg) # Never soft-lock player in sandbox/episode; keep fighting spirit alive!
	shake_strength = maxf(shake_strength, 0.24)
	if sfx: sfx.play_sfx("hit_spark", -3.0)
	player_damaged.emit(dmg, hp)
	if not is_guarding and not _is_busy_combat() and dmg >= 35.0:
		_face_node_if_valid_pos(from_pos)
		if sfx: sfx.play_voice("vo_dr_effort" if is_dekared() else "vo_dm_effort", -1.5, false)
		_enter_action(ActionState.HIT_STAGGER, "hit_stagger", 0.52, "TRÚNG ĐÒN!")


func _face_node_if_valid_pos(p: Vector3) -> void:
	var d := p - global_position; d.y = 0.0
	if d.length_squared() > 0.04:
		rotation.y = atan2(-d.x, -d.z)


func _is_busy_combat() -> bool:
	return state in [
		ActionState.MELEE, ActionState.SWORD_DRAW, ActionState.SWORD_FLOURISH, ActionState.SWORD_SLASH,
		ActionState.ROLLCALL, ActionState.EMERGENCY_HENSHIN, ActionState.JUDGEMENT_TIME,
		ActionState.VEGA_IMPULSE, ActionState.WHIRLWIND, ActionState.PHANTOM_DASH,
		ActionState.AIR_HELMBREAKER, ActionState.VICTORY_SHEATH, ActionState.HIT_STAGGER,
		ActionState.IAIDO_BLINK, ActionState.HYAKUNIN_CHAIN5, ActionState.LASER_DEFLECT_TRI,
		ActionState.RISING_FANG, ActionState.SPIN_BACK_SLASH, ActionState.CROSS_X_EXEC,
		ActionState.TACTICAL_DODGE, ActionState.UNARMED_ROUNDHOUSE, ActionState.SWORD_THRUST, ActionState.PARRY_RIPOSTE
	]


func _enter_action(new_state: int, clip_key: String, dur: float, label: String) -> void:
	state = new_state
	_action_timer = 0.0
	_action_cues.clear()
	_combo_step_label = label
	_play_clip(clip_key, 0.10, true)
	# Sync action duration directly to real GLB animation length so clips never truncate early or freeze!
	var real_dur := dur
	var aname: StringName = _clips.get(clip_key, &"")
	if _anim != null and aname != &"" and _anim.has_animation(aname):
		var clip_len := _anim.get_animation(aname).length
		if clip_len > 0.12:
			real_dur = maxf(clip_len - 0.03, 0.12)
	_action_duration = real_dur


func _get_action_anim_time() -> float:
	if _anim != null and _anim.current_animation != &"":
		return _anim.current_animation_position
	return _action_timer


func _act_cue_once(cue_id: String, at_s: float) -> bool:
	if _get_action_anim_time() >= at_s and not _action_cues.has(cue_id):
		_action_cues[cue_id] = true
		return true
	return false


func _play_clip(key: String, blend: float = 0.14, force_restart: bool = false) -> void:
	if _anim == null:
		return
	var aname: StringName = _clips.get(key, &"")
	if aname == &"" or not _anim.has_animation(aname):
		return
	if not force_restart and _current_clip == str(aname) and _anim.is_playing():
		return
	_current_clip = str(aname)
	_anim.speed_scale = 1.22 if _speed_buff_timer > 0.0 else 1.0
	_anim.play(aname, blend)


func _physics_process(delta: float) -> void:
	if showcase_mode:
		_time += delta
		if _license_aura != null and is_instance_valid(_license_aura):
			_license_aura.visible = (state == ActionState.JUDGEMENT_TIME or state == ActionState.EMERGENCY_HENSHIN)
		if not qa_pose_locked and _is_busy_combat():
			_action_timer += delta
			if _action_timer >= _action_duration:
				state = ActionState.IDLE
				if weapon_drawn:
					_play_clip("sword_idle_combat", 0.18)
				else:
					_play_clip("idle", 0.18)
		return
	if not is_active:
		return
	_time += delta
	if qa_pose_locked:
		if is_instance_valid(lock_target) and lock_target.get("is_ko") != true:
			_lock_marker.visible = true
			_lock_marker.global_position = lock_target.global_position + Vector3(0.0, 2.55, 0.0)
			_lock_marker.rotation.y += delta * 4.0
		_update_cameras(delta)
		return
	if _iframe_timer > 0.0: _iframe_timer = maxf(0.0, _iframe_timer - delta)
	if _speed_buff_timer > 0.0: _speed_buff_timer = maxf(0.0, _speed_buff_timer - delta)
	if _dash_cd > 0.0: _dash_cd = maxf(0.0, _dash_cd - delta)
	if _whirlwind_cd > 0.0: _whirlwind_cd = maxf(0.0, _whirlwind_cd - delta)
	if _henshin_cd > 0.0: _henshin_cd = maxf(0.0, _henshin_cd - delta)
	if _judgement_cd > 0.0: _judgement_cd = maxf(0.0, _judgement_cd - delta)
	if _iaido_cd > 0.0: _iaido_cd = maxf(0.0, _iaido_cd - delta)
	if _rising_cd > 0.0: _rising_cd = maxf(0.0, _rising_cd - delta)
	if _spin_back_cd > 0.0: _spin_back_cd = maxf(0.0, _spin_back_cd - delta)
	if _cross_x_cd > 0.0: _cross_x_cd = maxf(0.0, _cross_x_cd - delta)
	if _dodge_cd > 0.0: _dodge_cd = maxf(0.0, _dodge_cd - delta)
	if _license_aura != null and is_instance_valid(_license_aura):
		_license_aura.visible = (state == ActionState.JUDGEMENT_TIME or state == ActionState.EMERGENCY_HENSHIN)

	# Cinematic Vega Impulse Slow-Mo decay (restores 1.0 smoothly!)
	if _slowmo_timer > 0.0:
		_slowmo_timer -= delta / maxf(0.15, Engine.time_scale)
		if _slowmo_timer <= 0.0:
			Engine.time_scale = 1.0

	# Crisp 45ms Hitstop freeze-frame feel!
	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		if _anim != null: _anim.speed_scale = 0.05
		_update_cameras(delta)
		return
	elif _anim != null:
		_anim.speed_scale = 1.22 if _speed_buff_timer > 0.0 else 1.0

	if is_first_person:
		_set_head_hidden(true)

	# Update Lock-On diamond marker
	if is_instance_valid(lock_target) and lock_target.get("is_ko") != true and lock_target.get("entity_enabled") != false and global_position.distance_to(lock_target.global_position) <= 36.0:
		_lock_marker.visible = true
		_lock_marker.global_position = lock_target.global_position + Vector3(0.0, 2.35 + sin(_time * 6.0) * 0.10, 0.0)
		_lock_marker.rotation.y += delta * 4.5
	else:
		lock_target = null
		if _lock_marker: _lock_marker.visible = false

	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S): input_vec.y += 1.0
	if Input.is_key_pressed(KEY_A): input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D): input_vec.x += 1.0
	var sprinting := Input.is_key_pressed(KEY_SHIFT) and not guard_held

	if state == ActionState.TALK and input_vec.length() > 0.1:
		state = ActionState.MOVE

	if _is_busy_combat() or state == ActionState.TALK:
		var anim_spd := 1.22 if _speed_buff_timer > 0.0 else 1.0
		_action_timer += delta * anim_spd
		_process_combat_hitboxes(delta)

		var forward := -global_transform.basis.z
		if state == ActionState.PHANTOM_DASH:
			var spd_d := 16.5 if _action_timer < 0.38 else 4.2
			velocity.x = _dash_dir.x * spd_d
			velocity.z = _dash_dir.z * spd_d
			_dash_ghost_cd -= delta
			if _dash_ghost_cd <= 0.0 and _action_timer < 0.40:
				_dash_ghost_cd = 0.10
				_spawn_phantom_afterimage()
		elif state == ActionState.TACTICAL_DODGE:
			var dodge_spd := 9.2 if _action_timer < 0.44 else 1.6
			velocity.x = lerpf(velocity.x, _dash_dir.x * dodge_spd, clampf(delta * 14.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, _dash_dir.z * dodge_spd, clampf(delta * 14.0, 0.0, 1.0))
		elif state == ActionState.IAIDO_BLINK:
			var blink_spd := 15.5 if (_action_timer >= 0.46 and _action_timer < 0.88) else 0.0
			velocity.x = lerpf(velocity.x, forward.x * blink_spd, clampf(delta * 16.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, forward.z * blink_spd, clampf(delta * 16.0, 0.0, 1.0))
			if _action_timer >= 0.48 and _action_timer < 0.86:
				_dash_ghost_cd -= delta
				if _dash_ghost_cd <= 0.0:
					_dash_ghost_cd = 0.12
					_spawn_phantom_afterimage(0.35)
		elif state == ActionState.WHIRLWIND or state == ActionState.SPIN_BACK_SLASH:
			var spin_move := Vector3.ZERO
			if input_vec.length_squared() > 0.01:
				var cb := Basis(Vector3.UP, cam_yaw)
				spin_move = (cb * Vector3(input_vec.x, 0.0, input_vec.y)).normalized() * 3.8
			velocity.x = lerpf(velocity.x, spin_move.x, clampf(delta * 10.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, spin_move.z, clampf(delta * 10.0, 0.0, 1.0))
		elif state == ActionState.AIR_HELMBREAKER:
			velocity.x = forward.x * 4.2
			velocity.z = forward.z * 4.2
			if is_on_floor() and not _helm_slammed:
				_helm_slammed = true
				_fire_helm_breaker_slam()
		else:
			var lunge_spd := 0.0
			if state == ActionState.MELEE and ((_action_timer > 0.15 and _action_timer < 0.44) or (_action_timer > 0.72 and _action_timer < 1.08)):
				lunge_spd = 2.8
			elif state == ActionState.UNARMED_ROUNDHOUSE and ((_action_timer > 0.55 and _action_timer < 0.90) or (_action_timer > 1.15 and _action_timer < 1.95)):
				lunge_spd = 3.2
			elif state == ActionState.SWORD_SLASH and (_action_timer > 0.25 and _action_timer < 1.90):
				lunge_spd = 3.2
			elif state == ActionState.HYAKUNIN_CHAIN5 and (_action_timer > 0.30 and _action_timer < 2.85):
				lunge_spd = 3.4
			elif state == ActionState.CROSS_X_EXEC and ((_action_timer > 0.32 and _action_timer < 0.78) or (_action_timer > 1.25 and _action_timer < 1.78)):
				lunge_spd = 4.2
			elif state == ActionState.RISING_FANG and (_action_timer > 0.34 and _action_timer < 0.84):
				lunge_spd = 5.2
			elif state == ActionState.SWORD_THRUST and (_action_timer > 0.36 and _action_timer < 0.86):
				lunge_spd = 7.8
			elif state == ActionState.PARRY_RIPOSTE and (_action_timer > 0.65 and _action_timer < 1.15):
				lunge_spd = 4.6
			elif state == ActionState.VEGA_IMPULSE and (_action_timer > 0.85 and _action_timer < 1.42):
				lunge_spd = 4.6
			velocity.x = lerpf(velocity.x, forward.x * lunge_spd, clampf(delta * 10.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, forward.z * lunge_spd, clampf(delta * 10.0, 0.0, 1.0))

		# Responsive recovery-frame move cancel (>84% of non-ultimate actions) so combat flows smoothly!
		var move_cancel_ok := input_vec.length_squared() > 0.01 and _action_duration > 0.2 and (_action_timer / _action_duration) >= 0.84 and not (state in [ActionState.JUDGEMENT_TIME, ActionState.VEGA_IMPULSE, ActionState.EMERGENCY_HENSHIN, ActionState.SWORD_DRAW, ActionState.VICTORY_SHEATH])
		if _action_timer >= _action_duration or move_cancel_ok:
			state = ActionState.IDLE
			if guard_held and weapon_drawn:
				state = ActionState.GUARD_PARRY
				_play_clip("guard_parry", 0.10)
			elif weapon_drawn:
				set_drawn_sword_guard_pose()
			else:
				_play_clip("idle", 0.16)
	elif state == ActionState.GUARD_PARRY and guard_held:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		if is_instance_valid(lock_target):
			_face_node_if_valid(lock_target)
		elif is_first_person:
			rotation.y = lerp_angle(rotation.y, cam_yaw, clampf(delta * 16.0, 0.0, 1.0))
	else:
		var move_dir := Vector3.ZERO
		if input_vec.length_squared() > 0.01:
			input_vec = input_vec.normalized()
			var cam_basis := Basis(Vector3.UP, cam_yaw)
			move_dir = (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

		var mult := 1.22 if _speed_buff_timer > 0.0 else 1.0
		var spd := (run_speed if sprinting else walk_speed) * mult
		if move_dir.length_squared() > 0.01:
			state = ActionState.MOVE
			velocity.x = lerpf(velocity.x, move_dir.x * spd, clampf(delta * 12.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, move_dir.z * spd, clampf(delta * 12.0, 0.0, 1.0))
			if is_first_person:
				rotation.y = lerp_angle(rotation.y, cam_yaw, clampf(delta * 18.0, 0.0, 1.0))
			else:
				var tgt_yaw := atan2(-move_dir.x, -move_dir.z)
				rotation.y = lerp_angle(rotation.y, tgt_yaw, clampf(delta * 12.0, 0.0, 1.0))
			if weapon_drawn:
				if sprinting and _clips.get("sword_sprint", &"") != &"":
					_play_clip("sword_sprint", 0.12)
				elif _clips.get("sword_walk", &"") != &"":
					_play_clip("sword_walk", 0.12)
				else:
					_play_clip("run" if sprinting else "walk", 0.12)
			else:
				_play_clip("run" if sprinting else "walk", 0.12)
		else:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
			if is_first_person:
				rotation.y = lerp_angle(rotation.y, cam_yaw, clampf(delta * 18.0, 0.0, 1.0))
			if state != ActionState.IDLE:
				state = ActionState.IDLE
				if not weapon_drawn:
					_play_clip("idle", 0.16)
				else:
					set_drawn_sword_guard_pose()

	if not is_on_floor():
		velocity.y -= gravity * delta
		_last_air_vy = minf(_last_air_vy, velocity.y)
	elif velocity.y < 0.0:
		velocity.y = -0.1

	move_and_slide()
	var on_fl_now := is_on_floor()
	if on_fl_now and not _was_on_floor and _last_air_vy < -3.2:
		var impact_01 := clampf((absf(_last_air_vy) - 3.2) / 9.0, 0.0, 1.0)
		_cam_land_dip = minf(_cam_land_dip, -lerpf(0.055, 0.165, impact_01))
		_proc_land_cushion = maxf(_proc_land_cushion, lerpf(0.45, 1.0, impact_01))
		shake_strength = maxf(shake_strength, lerpf(0.04, 0.14, impact_01))
		var dust_col := Color(0.45, 0.86, 1.0) if (floor_surface != "asphalt") else Color(0.76, 0.72, 0.65)
		_spawn_ring_vfx(global_position + Vector3(0.0, 0.08, 0.0), dust_col, lerpf(0.95, 1.85, impact_01), 0.28)
		if sfx:
			var land_db := clampf(-12.0 + absf(_last_air_vy) * 0.55, -11.0, -3.5)
			var land_p := 1.24 if floor_surface == "stair_grate" else (1.14 if floor_surface != "asphalt" else 0.94)
			if is_dekared():
				sfx.play_sfx("dr_land", land_db + 0.5, 0.04, land_p + 0.04)
			else:
				sfx.play_sfx("dm_land", land_db, 0.04, land_p)
		_last_air_vy = 0.0
	elif on_fl_now:
		_last_air_vy = 0.0

	# Update procedural secondary limb/body dynamics (turn bank, head look-lead, airborne tuck, landing cushion & velocity-matched gait!)
	var horiz_spd_now := Vector2(velocity.x, velocity.z).length()
	var yaw_vel := wrapf(rotation.y - _prev_body_yaw, -PI, PI) / maxf(delta, 0.001)
	_prev_body_yaw = rotation.y
	var bank_tgt := clampf(yaw_vel * 0.14, -1.0, 1.0) * clampf(horiz_spd_now / 4.5, 0.0, 1.0)
	_proc_turn_bank = lerpf(_proc_turn_bank, bank_tgt, clampf(delta * 9.0, 0.0, 1.0))

	var head_tgt := clampf(yaw_vel * 3.2, -16.0, 16.0)
	if is_instance_valid(lock_target) and lock_target.get("is_ko") != true:
		var to_lk := lock_target.global_position - global_position
		to_lk.y = 0.0
		if to_lk.length_squared() > 0.25:
			var lk_yaw := atan2(-to_lk.x, -to_lk.z)
			head_tgt = clampf(rad_to_deg(wrapf(lk_yaw - rotation.y, -PI, PI)), -24.0, 24.0)
	_proc_head_yaw_deg = lerpf(_proc_head_yaw_deg, head_tgt, clampf(delta * 10.0, 0.0, 1.0))

	var air_tgt := 1.0 if (not on_fl_now and state != ActionState.AIR_HELMBREAKER) else 0.0
	_proc_air_blend = lerpf(_proc_air_blend, air_tgt, clampf(delta * 12.0, 0.0, 1.0))
	_proc_land_cushion = lerpf(_proc_land_cushion, 0.0, clampf(delta * 10.5, 0.0, 1.0))

	# Velocity-matched gait playback speed (eliminates foot skating during acceleration/deceleration & slopes!)
	if on_fl_now and state == ActionState.MOVE and _anim != null and _hitstop_timer <= 0.0:
		var ref_spd := run_speed if sprinting else walk_speed
		var buff_m := 1.22 if _speed_buff_timer > 0.0 else 1.0
		_anim.speed_scale = clampf(horiz_spd_now / maxf(0.5, ref_spd), 0.72, 1.38) * buff_m
	_was_on_floor = on_fl_now

	# Pass 9 Frame-Exact DekaMaster Armored Boot Footsteps locked directly to Blender-measured L_foot / R_foot contact curves!
	# Measured from blender/dekamaster.blend: Walk(L=0.156,R=0.812), Run(L=0.300,R=0.800), SwordSprint(L=0.300,R=0.850)
	var horiz_spd := Vector2(velocity.x, velocity.z).length()
	if on_fl_now and state == ActionState.MOVE and horiz_spd > 1.0 and _anim != null and _anim.is_playing():
		var cur_an := String(_anim.current_animation)
		var clip_len := maxf(_anim.current_animation_length, 0.10)
		var norm_t := clampf(_anim.current_animation_position / clip_len, 0.0, 1.0)
		if cur_an != _prev_move_anim_name:
			_prev_move_anim_name = cur_an
			_prev_move_anim_pos = norm_t
		else:
			var pt := _prev_move_anim_pos
			var is_spr := horiz_spd > 5.8
			var ph_l := 0.300 if (cur_an.find("Run") >= 0 or cur_an.find("Sprint") >= 0) else 0.156
			var ph_r := 0.850 if cur_an.find("Sprint") >= 0 else (0.800 if cur_an.find("Run") >= 0 else 0.812)
			var crossed_l := (pt < ph_l and norm_t >= ph_l) if norm_t >= pt else (pt < ph_l or norm_t >= ph_l)
			var crossed_r := (pt < ph_r and norm_t >= ph_r) if norm_t >= pt else (pt < ph_r or norm_t >= ph_r)
			if (crossed_r or crossed_l) and sfx:
				var surf := floor_surface if floor_surface != "" else ("hq_metal" if (on_hq_metal_floor or camera_env_mode >= 1) else "asphalt")
				sfx.play_footstep_surface(surf, is_spr, crossed_r, is_dekared())
			_prev_move_anim_pos = norm_t
	else:
		# Physical hard-brake boot skid when DekaRed halts abruptly from a high-speed sprint!
		if is_dekared() and on_fl_now and _prev_horiz_spd > 5.8 and horiz_spd < 1.8 and state == ActionState.IDLE and sfx:
			sfx.play_sfx("dr_boot_skid", -6.5, 0.05, 1.12 if floor_surface != "asphalt" else 0.98)
		_prev_move_anim_pos = -1.0
		_prev_move_anim_name = ""
	_prev_horiz_spd = horiz_spd

	if _impact_flash_t > 0.0 and _impact_flash_light != null:
		_impact_flash_t = maxf(0.0, _impact_flash_t - delta)
		_impact_flash_light.light_energy = _impact_flash_max_e * (_impact_flash_t / 0.085)
		if _impact_flash_t <= 0.0:
			_impact_flash_light.visible = false

	_update_cameras(delta)


func _process_combat_hitboxes(_delta: float) -> void:
	var t := _get_action_anim_time()

	# Non-hitbox keyframe audio cues — 100% locked to GLB bone curves!
	if state == ActionState.SWORD_DRAW:
		if _act_cue_once("sword_draw_clear", 0.48):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_slide_click", -2.5, 0.03, 1.06)
				else: sfx.play_sfx("sword_draw", -1.5, 0.02)
	elif state == ActionState.VICTORY_SHEATH:
		if _act_cue_once("sheath_flourish", 0.65 if is_dekared() else 0.85):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_gun_spin", -3.5, 0.03, 1.02)
				else: sfx.play_sfx("phantom_dash", -8.0, 0.03, 1.24)
		if _act_cue_once("sheath_lock", 1.02 if is_dekared() else 1.15):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_holster_sheath", -1.8, 0.02)
				else: sfx.play_sfx("sword_sheath", -1.5, 0.02)
	elif state == ActionState.EMERGENCY_HENSHIN:
		if _act_cue_once("henshin_lid_flash", 0.28):
			if sfx:
				if is_dekared():
					sfx.play_sfx("dr_license_flip", -1.5, 0.0)
					sfx.play_sfx("dr_henshin", -0.8, 0.0)
				else:
					sfx.play_sfx("judge_open", -3.5, 0.0)
					sfx.play_sfx("henshin", -1.0, 0.0)
	elif state == ActionState.JUDGEMENT_TIME:
		if _act_cue_once("judge_lid_scan", 0.26):
			if sfx:
				sfx.play_sfx("dr_license_flip" if is_dekared() else "judge_open", -1.5, 0.0)
				sfx.play_sfx("judge_start", -3.0, 0.0)
	elif state == ActionState.SWORD_FLOURISH:
		if _act_cue_once("flourish_spin", 1.35):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_gun_spin", -3.0, 0.03, 1.05)
				else: sfx.play_sfx("sword_slash", -4.0, 0.03, 1.12)
		if _act_cue_once("flourish_guard_snap", 2.05):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_slide_click", -4.0, 0.02, 1.02)
				else: sfx.play_sfx("sword_sheath", -7.5, 0.02, 1.24)
	elif state == ActionState.ROLLCALL:
		if _act_cue_once("rollcall_pose", 0.85):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_gun_spin", -4.0, 0.02, 1.04)
				else: sfx.play_sfx("sword_draw", -5.5, 0.0)
	elif state == ActionState.TACTICAL_DODGE:
		if _act_cue_once("dodge_plant", 0.76):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_boot_skid", -5.5, 0.04, 1.10 if on_hq_metal_floor else 0.96)
				else: sfx.play_sfx("dm_land", -8.5, 0.04, 1.12 if on_hq_metal_floor else 0.94)
	elif state == ActionState.PHANTOM_DASH:
		if _act_cue_once("dash_stop", 0.46):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_boot_skid", -6.5, 0.04, 1.12 if on_hq_metal_floor else 0.98)
				else: sfx.play_sfx("dm_land", -10.5, 0.04, 1.14 if on_hq_metal_floor else 0.96)
	elif state == ActionState.LASER_DEFLECT_TRI:
		if not is_dekared():
			if _act_cue_once("deflect_sweep_2", 0.36):
				if sfx: sfx.play_sfx("sword_slash", -6.5, 0.03, 1.18)
			if _act_cue_once("deflect_sweep_3", 0.74):
				if sfx: sfx.play_sfx("sword_slash", -6.5, 0.03, 1.24)
	elif state == ActionState.AIR_HELMBREAKER:
		if _act_cue_once("helm_cleave", 0.30):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_magnum_rapid", -2.2, 0.03, 1.08)
				else: sfx.play_sfx("sword_slash_heavy", -1.5, 0.03)
	elif state == ActionState.MELEE:
		# Blender-measured hand/foot velocity peaks: 0.37s (9.0m/s), 0.87s (5.6m/s), 1.70s (5.0m/s)
		for i in _WINS_MELEE.size():
			var w: Array = _WINS_MELEE[i]
			if i < _hit_windows_fired.size() and not _hit_windows_fired[i] and t >= w[0] and t <= w[1]:
				_hit_windows_fired[i] = true
				if sfx: sfx.play_sfx("melee_strike", -2.5)
				_check_strike_cone(w[4], w[2], w[3], false)
	elif state == ActionState.SWORD_SLASH:
		if is_dekared():
			# Dual D-Magnum 01 (R) -> D-Magnum 02 (L) -> Twin Akimbo Rapid Plasma Shots!
			for i in _WINS_MAGNUM.size():
				var w: Array = _WINS_MAGNUM[i]
				if i < _hit_windows_fired.size() and not _hit_windows_fired[i] and t >= w[0] and t <= w[1]:
					_hit_windows_fired[i] = true
					_fire_magnum_shot(w[2], w[3], w[4])
					if i == 2:
						_fire_magnum_shot(false, 85.0, "TWIN AKIMBO LEFT!")
		else:
			# Blender-measured weapon_sword velocity peaks: 0.30s (9.9m/s), 1.03s (5.9m/s), 1.67s (7.0m/s)
			for i in _WINS_SWORD.size():
				var w: Array = _WINS_SWORD[i]
				if i < _hit_windows_fired.size() and not _hit_windows_fired[i] and t >= w[0] and t <= w[1]:
					_hit_windows_fired[i] = true
					if sfx:
						sfx.play_sfx("sword_slash_heavy" if i == 2 else "sword_slash", -2.0)
						if i == 2: sfx.play_voice("vo_dm_effort", -2.0, false)
					_trigger_slash_arc(i == 2, -32.0 if i == 0 else (24.0 if i == 1 else 86.0))
					_check_strike_cone(w[4], w[2], w[3], true)
	elif state == ActionState.WHIRLWIND:
		var wins := _WINS_WHIRL_DR if is_dekared() else _WINS_WHIRL_DM
		for i in wins.size():
			var w: Array = wins[i]
			if i < _hit_windows_fired.size() and not _hit_windows_fired[i] and t >= w[0] and t <= w[1]:
				_hit_windows_fired[i] = true
				if is_dekared():
					if sfx:
						if i == 0: sfx.play_sfx("dr_magnum_rapid", -1.5, 0.03, 1.00)
						else: sfx.play_sfx("dr_magnum_02", -1.2, 0.04, 1.04)
					_spawn_ring_vfx(global_position + Vector3(0.0, 1.18, 0.0), Color(1.0, 0.24, 0.16) if i == 0 else Color(1.0, 0.78, 0.18), 7.8, 0.36)
					_fire_gun_kata_radial_burst(6, float(i) * 30.0)
					_check_strike_360(9.2, w[2], w[3])
				else:
					if sfx: sfx.play_sfx("sword_slash_heavy", -1.0 if i == 0 else -1.2, 0.04, 1.00 if i == 0 else 1.08)
					_spawn_ring_vfx(global_position + Vector3(0.0, 1.15, 0.0), Color(1.0, 0.24, 0.18) if i == 1 else Color(0.20, 0.90, 1.0), 4.8, 0.35)
					_check_strike_360(4.8, w[2], w[3])
		if _act_cue_once("whirlwind_flourish", 1.32):
			if sfx:
				if is_dekared(): sfx.play_sfx("dr_slide_click", -3.5, 0.03, 1.04)
				else: sfx.play_sfx("sword_slash", -5.5, 0.03, 1.15)
	elif state == ActionState.VEGA_IMPULSE:
		if is_dekared() and _act_cue_once("hybrid_charge_cue", 0.40):
			if sfx: sfx.play_sfx("dr_hybrid_charge", -1.2, 0.0)
		if _act_cue_once("vega_callout", 0.52 if is_dekared() else 0.58):
			if sfx: sfx.play_voice("vo_dr_hybrid" if is_dekared() else "vo_vega_slash", 0.8, true)
		if not _vega_wave_fired and t >= 1.05:
			_vega_wave_fired = true
			if is_dekared():
				_fire_hybrid_magnum_beam(false)
			else:
				_fire_vega_impulse_wave(false)
	elif state == ActionState.HYAKUNIN_CHAIN5:
		for i in _WINS_CHAIN5.size():
			var w: Array = _WINS_CHAIN5[i]
			if i < _hit_windows_fired.size() and not _hit_windows_fired[i] and t >= w[0] and t <= w[1]:
				_hit_windows_fired[i] = true
				if sfx:
					sfx.play_sfx("sword_slash_heavy" if i >= 3 else "sword_slash", -1.8)
					if i == 4: sfx.play_voice("vo_dm_effort", -1.8, false)
				_trigger_slash_arc(i >= 3, _CHAIN5_ANGLES[i])
				_check_strike_cone(w[4], w[2], w[3], true)
	elif state == ActionState.CROSS_X_EXEC:
		if is_dekared():
			var xwins := [[0.26, 0.50, 125.0, "CROSS-FIRE D-MAGNUM 01!"], [0.84, 1.12, 185.0, "CROSS-FIRE MAGNUM X!!"]]
			for i in xwins.size():
				var w: Array = xwins[i]
				if i < _hit_windows_fired.size() and not _hit_windows_fired[i] and t >= w[0] and t <= w[1]:
					_hit_windows_fired[i] = true
					_fire_magnum_shot(true, w[2], w[3])
					_fire_magnum_shot(false, w[2] * 0.85, w[3])
		else:
			for i in _WINS_CROSS_X.size():
				var w: Array = _WINS_CROSS_X[i]
				if i < _hit_windows_fired.size() and not _hit_windows_fired[i] and t >= w[0] and t <= w[1]:
					_hit_windows_fired[i] = true
					if sfx: sfx.play_sfx("sword_slash_heavy", -1.2, 0.03, 1.04 if i == 0 else 0.94)
					if i == 0:
						_trigger_slash_arc(false, -46.0, 0, 0.42)
					else:
						_trigger_slash_arc(false, -46.0, 0, 0.36)
						_trigger_slash_arc(true, 46.0, 1, 0.36)
						_spawn_spark_burst(global_position + Vector3(0.0, 1.24, 0.0) - global_transform.basis.z * 1.45, Color(1.0, 0.84, 0.24), 1.35)
					_check_strike_cone(w[4], w[2], w[3], true)
	elif state in [ActionState.IAIDO_BLINK, ActionState.RISING_FANG, ActionState.SWORD_THRUST, ActionState.PARRY_RIPOSTE]:
		if is_dekared():
			var t_hit_dr := 0.32 if state == ActionState.IAIDO_BLINK else (0.28 if state == ActionState.RISING_FANG else 0.30)
			if _hit_windows_fired.size() > 0 and not _hit_windows_fired[0] and t >= t_hit_dr:
				_hit_windows_fired[0] = true
				_fire_magnum_shot(true, 150.0, _combo_step_label)
				_fire_magnum_shot(false, 130.0, _combo_step_label)
		else:
			# Blender-measured blade apexes: Iaido=0.77s(10.0m/s), RisingFang=0.70s(5.2m/s)
			var t_hit := 0.77 if state == ActionState.IAIDO_BLINK else (0.70 if state == ActionState.RISING_FANG else (0.66 if state == ActionState.SWORD_THRUST else 0.82))
			if _hit_windows_fired.size() > 0 and not _hit_windows_fired[0] and t >= t_hit:
				_hit_windows_fired[0] = true
				if sfx:
					sfx.play_sfx("sword_slash_heavy", -0.8 if state == ActionState.IAIDO_BLINK else -1.0, 0.03, 1.10 if state == ActionState.SWORD_THRUST else 1.0)
					if state in [ActionState.IAIDO_BLINK, ActionState.RISING_FANG, ActionState.PARRY_RIPOSTE]:
						sfx.play_voice("vo_dm_effort", -1.5, false)
				var roll_a := 8.0 if state == ActionState.IAIDO_BLINK else (84.0 if state == ActionState.RISING_FANG else (0.0 if state == ActionState.SWORD_THRUST else -36.0))
				_trigger_slash_arc(true, roll_a)
				_check_strike_cone(4.2, 185.0, _combo_step_label, true)
	elif state == ActionState.SPIN_BACK_SLASH:
		if _hit_windows_fired.size() > 0 and not _hit_windows_fired[0] and t >= (0.42 if is_dekared() else 0.78):
			_hit_windows_fired[0] = true
			if is_dekared():
				if sfx: sfx.play_sfx("dr_magnum_rapid", -1.2, 0.03, 1.04)
				_spawn_ring_vfx(global_position + Vector3(0.0, 1.18, 0.0), Color(1.0, 0.30, 0.18), 6.8, 0.36)
				_fire_gun_kata_radial_burst(8, 22.5)
				_check_strike_360(7.8, 155.0, "BACK-SPIN GUN SWEEP 360°!")
			else:
				if sfx: sfx.play_sfx("sword_slash_heavy", -1.2, 0.03)
				_spawn_ring_vfx(global_position + Vector3(0.0, 1.15, 0.0), Color(0.24, 0.92, 1.0), 4.4, 0.35)
				_check_strike_360(4.4, 155.0, "HỒI TOÀN BỐI TRẢM!")
	elif state == ActionState.UNARMED_ROUNDHOUSE:
		for i in _WINS_ROUNDHOUSE.size():
			var w: Array = _WINS_ROUNDHOUSE[i]
			if i < _hit_windows_fired.size() and not _hit_windows_fired[i] and t >= w[0] and t <= w[1]:
				_hit_windows_fired[i] = true
				if sfx: sfx.play_sfx("melee_strike", -2.0)
				_check_strike_cone(w[4], w[2], w[3], false)


func _fire_helm_breaker_slam(qa_hold: bool = false) -> void:
	shake_strength = maxf(shake_strength, 0.38)
	_cam_land_dip = -0.18
	var slam_p := global_position - global_transform.basis.z * 0.95 + Vector3(0.0, 0.08, 0.0)
	_trigger_impact_flash(slam_p + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.82, 0.22), 5.5)
	if not qa_hold and sfx:
		sfx.play_sfx("dr_magnum_02" if is_dekared() else "explosion", -2.2 if is_dekared() else -3.0)
		sfx.play_sfx("dr_land" if is_dekared() else "dm_land", -4.0, 0.04, 1.12 if on_hq_metal_floor else 0.94)
	# Vertical crimson-gold aerial plunge blade streak + feathered ground shockwave + asphalt crack + limestone dust!
	var pl := MeshInstance3D.new()
	pl.mesh = _vfx_mesh_plunge_blade
	var pl_m := ShaderMaterial.new(); pl_m.shader = _sh_vega_gold
	pl_m.set_shader_parameter("alpha_mul", 0.98)
	pl.material_override = pl_m; pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(pl)
	pl.global_position = global_position + Vector3(0.0, 0.18, 0.0)
	pl.rotation.y = rotation.y
	pl.scale = Vector3(1.22, 1.48, 1.22)
	var pl_c := MeshInstance3D.new()
	pl_c.mesh = _vfx_mesh_plunge_blade
	var pl_cm := ShaderMaterial.new(); pl_cm.shader = _sh_vega_crim
	pl_cm.set_shader_parameter("alpha_mul", 0.96)
	pl_c.material_override = pl_cm; pl_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pl_c.position = Vector3(0.0, 0.05, 0.18); pl_c.scale = Vector3(0.95, 1.04, 0.95)
	pl.add_child(pl_c)
	if not qa_hold:
		var ptw := pl.create_tween()
		ptw.tween_method(func(v: float) -> void: pl_m.set_shader_parameter("alpha_mul", v), 1.0, 0.0, 0.34)
		ptw.parallel().tween_method(func(v: float) -> void: pl_cm.set_shader_parameter("alpha_mul", v), 0.96, 0.0, 0.34)
		ptw.tween_callback(pl.queue_free)
	_spawn_ring_vfx(slam_p, Color(1.0, 0.78, 0.20), 4.6, 0.45, qa_hold)
	_spawn_spark_burst(slam_p + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.86, 0.28), 1.30, qa_hold)
	if not qa_hold:
		_check_strike_360(4.6, 210.0, "AIR HELM BREAKER!!")


func _fire_vega_impulse_wave(qa_freeze: bool = false) -> void:
	var fwd := -global_transform.basis.z
	var start_p := global_position + Vector3(0.0, 1.25, 0.0) + fwd * 1.1
	shake_strength = maxf(shake_strength, 0.58)
	if not qa_freeze:
		Engine.time_scale = 0.35
		_slowmo_timer = 0.45
	if sfx:
		sfx.play_sfx("vega_wave_rip", 0.0, 0.0)
		sfx.play_sfx("explosion_giant", -1.5, 0.03)
	vega_impulse_fired.emit(start_p, fwd)

	# Pass 9 Zero-Stutter Pre-Cached 3-Tier Glowing 8m-Wide Cyan + Solar-Gold + Crimson Crescent Energy Wave!
	var wave := Node3D.new()
	wave.name = "VegaImpulseWave"
	get_parent().add_child(wave)
	wave.global_position = start_p
	wave.rotation.y = rotation.y

	var crescent := MeshInstance3D.new()
	crescent.mesh = _vfx_mesh_crescent
	var wm := ShaderMaterial.new(); wm.shader = _sh_vega_cyan
	crescent.material_override = wm
	crescent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.add_child(crescent)

	for y_tilt in [-0.20, 0.20]:
		var rib := MeshInstance3D.new()
		rib.mesh = crescent.mesh
		rib.position = Vector3(0.0, y_tilt, 0.14)
		rib.rotation_degrees = Vector3(y_tilt * 36.0, 0.0, 0.0)
		rib.scale = Vector3(0.95, 1.0, 0.88)
		rib.material_override = wm
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wave.add_child(rib)

	# Spatially staggered 3-Tier Toei Crescent: Leading Electric Cyan -> Mid 24K Solar Gold (+0.42m) -> Trailing Deep Crimson (+0.98m)!
	crescent.position = Vector3(0.0, 0.0, -0.22); crescent.scale = Vector3(1.02, 1.0, 0.72)
	var gold_m := ShaderMaterial.new(); gold_m.shader = _sh_vega_gold
	var core_g := MeshInstance3D.new()
	core_g.mesh = crescent.mesh; core_g.scale = Vector3(1.06, 1.0, 0.84); core_g.position = Vector3(0.0, 0.08, 0.42)
	core_g.material_override = gold_m; core_g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.add_child(core_g)

	var cm := ShaderMaterial.new(); cm.shader = _sh_vega_crim
	var core := MeshInstance3D.new()
	core.mesh = crescent.mesh; core.scale = Vector3(1.12, 1.0, 0.92); core.position = Vector3(0.0, 0.14, 0.98)
	core.material_override = cm; core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.add_child(core)

	# Practical Tokusatsu Napalm Pyro Burst positioned cleanly BEHIND/DOWNRANGE of crescent (never occludes leading blade!)
	var pyro_offs := [Vector3(-1.8, 0.45, 5.6), Vector3(1.6, 0.65, 9.2), Vector3(-0.6, 0.85, 13.0)]
	var _nlut := GlbLoaderUtil.get_noise_lut_rg8()
	for pi in 3:
		var pm := ShaderMaterial.new(); pm.shader = SH_DUST_CLOUD
		pm.set_shader_parameter("noise_lut", _nlut)
		pm.set_shader_parameter("top_color", Color(0.42, 0.30, 0.22, 0.90))
		pm.set_shader_parameter("shadow_color", Color(0.09, 0.07, 0.06, 0.90))
		pm.set_shader_parameter("ember_color", Color(1.0, 0.44, 0.05, 1.0))
		pm.set_shader_parameter("ember_strength", 2.5)
		pm.set_shader_parameter("soft_depth_m", 1.2)
		pm.set_shader_parameter("noise_scale", 0.72)
		pm.set_shader_parameter("seed_offset", float(pi) * 3.1)
		pm.set_shader_parameter("fade_alpha", 1.0)
		var pmi := MeshInstance3D.new(); pmi.mesh = _vfx_mesh_pyro_sph; pmi.material_override = pm
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		get_parent().add_child(pmi)
		var off_v: Vector3 = pyro_offs[pi]
		pmi.global_position = start_p + fwd * off_v.z + global_transform.basis.x * off_v.x + Vector3(0.0, off_v.y, 0.0)
		if not qa_freeze:
			var ptw := pmi.create_tween()
			ptw.tween_property(pmi, "scale", Vector3.ONE * 2.2, 0.75)
			ptw.parallel().tween_method(func(v: float) -> void: pm.set_shader_parameter("fade_alpha", v), 1.0, 0.0, 0.75)
			ptw.tween_callback(pmi.queue_free)

	# Apply slicing 8m x 32m damage across all enemies in corridor!
	for t in _get_all_combat_targets():
		var rel := t.global_position - global_position
		var proj := rel.dot(fwd)
		if proj > -1.0 and proj <= 34.0:
			var perp := Vector3(rel.x, 0.0, rel.z) - fwd * proj
			if perp.length() <= 4.8:
				var dmg := 1300.0 if t.get("judged_guilty") == true else 650.0
				var hp_pos := t.global_position + Vector3(0.0, 1.25, 0.0)
				if not qa_freeze and t.has_method("apply_hit"):
					t.apply_hit(dmg, hp_pos, fwd, "VEGA IMPULSE — DELETION!!")
				_spawn_spark_burst(hp_pos, Color(1.0, 0.62, 0.18), 1.45)

	if qa_freeze:
		wave.global_position = start_p + fwd * 3.8
		wave.scale = Vector3(1.18, 1.18, 1.18)
		return

	var tw := wave.create_tween()
	tw.tween_property(wave, "global_position", start_p + fwd * 32.0, 0.62)
	tw.parallel().tween_property(wave, "scale", Vector3(1.55, 1.1, 1.35), 0.62)
	tw.parallel().tween_method(func(v: float) -> void:
		wm.set_shader_parameter("alpha_mul", v)
		gold_m.set_shader_parameter("alpha_mul", v)
		cm.set_shader_parameter("alpha_mul", v)
	, 1.0, 0.0, 0.62)
	tw.tween_callback(wave.queue_free)


func _spawn_magnum_tracer(from_pos: Vector3, to_pos: Vector3, col: Color, radius: float = 0.042, life: float = 0.14) -> void:
	if get_parent() == null:
		return
	if _vfx_mesh_tracer_cyl == null:
		_vfx_mesh_tracer_cyl = CylinderMesh.new()
		_vfx_mesh_tracer_cyl.top_radius = 1.0; _vfx_mesh_tracer_cyl.bottom_radius = 1.15; _vfx_mesh_tracer_cyl.height = 1.0; _vfx_mesh_tracer_cyl.radial_segments = 8
	var diff := to_pos - from_pos
	var dist := maxf(0.4, diff.length())
	var beam := MeshInstance3D.new()
	beam.mesh = _vfx_mesh_tracer_cyl
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = col
	bm.emission_enabled = true; bm.emission = col; bm.emission_energy_multiplier = 5.0
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	get_parent().add_child(beam)
	beam.global_position = from_pos.lerp(to_pos, 0.5)
	var up_v := diff.normalized()
	var ref_x := Vector3.RIGHT if absf(up_v.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var bx := ref_x.cross(up_v).normalized()
	var bz := bx.cross(up_v).normalized()
	beam.global_basis = Basis(bx, up_v, bz).scaled(Vector3(radius, dist, radius))
	var tw := beam.create_tween()
	tw.tween_property(bm, "albedo_color:a", 0.0, life)
	tw.tween_callback(beam.queue_free)


func _fire_magnum_shot(is_right: bool, dmg: float, atk_name: String) -> void:
	var fwd := -global_transform.basis.z
	var side_x := global_transform.basis.x * (0.28 if is_right else -0.28)
	var muzzle := global_position + Vector3(0.0, 1.28, 0.0) + fwd * 0.62 + side_x
	if is_right and _sword_attach != null and is_instance_valid(_sword_attach):
		muzzle = _sword_attach.global_position + fwd * 0.24
	elif not is_right and _hand_l_attach != null and is_instance_valid(_hand_l_attach):
		muzzle = _hand_l_attach.global_position + fwd * 0.22

	var col := Color(0.22, 0.88, 1.0) if is_right else Color(1.0, 0.28, 0.16)
	if sfx: sfx.play_sfx("dr_magnum_01" if is_right else "dr_magnum_02", -1.4 if is_right else -1.1, 0.035, 1.00)
	shake_strength = maxf(shake_strength, 0.08)
	_trigger_impact_flash(muzzle, col, 3.8)

	var best_t: Node3D = null
	var best_dist := 44.0
	var aim_dir := fwd
	if is_instance_valid(lock_target) and lock_target.get("is_ko") != true:
		var lt_d := (lock_target.global_position + Vector3(0.0, 1.2, 0.0)) - muzzle
		if lt_d.length() <= 46.0:
			aim_dir = lt_d.normalized()
	for t in _get_all_combat_targets():
		var tp := t.global_position + Vector3(0.0, 1.22, 0.0)
		var rel := tp - muzzle
		var d := rel.length()
		if d <= best_dist and d > 0.3 and aim_dir.dot(rel.normalized()) > 0.72:
			best_dist = d
			best_t = t

	var hit_end := muzzle + aim_dir * 38.0
	if best_t != null:
		hit_end = best_t.global_position + Vector3(0.0, 1.22, 0.0)
		var final_dmg := dmg * (2.0 if best_t.get("judged_guilty") == true else 1.0)
		if best_t.has_method("apply_hit") and best_t.apply_hit(final_dmg, hit_end, aim_dir, atk_name):
			vega_gauge = minf(100.0, vega_gauge + 14.0)
			_spawn_spark_burst(hit_end, col, 1.15)
			if sfx: sfx.play_sfx("hit_spark", -2.5)
	_spawn_magnum_tracer(muzzle, hit_end, col, 0.044, 0.15)


func _fire_gun_kata_radial_burst(count: int, yaw_off_deg: float, dur: float = 0.22) -> void:
	var origin := global_position + Vector3(0.0, 1.22, 0.0)
	for k in count:
		var ang := deg_to_rad(yaw_off_deg + float(k) * (360.0 / float(count)))
		var dir := Vector3(sin(ang), 0.0, -cos(ang))
		var col := Color(0.24, 0.90, 1.0) if (k % 2 == 0) else Color(1.0, 0.24, 0.16)
		_spawn_magnum_tracer(origin + dir * 0.55, origin + dir * 11.5, col, 0.052, dur)


func _fire_hybrid_magnum_beam(qa_freeze: bool = false) -> void:
	## DekaRed (#01) Ultimate Finisher: Combined D-Magnum 01+02 HYBRID MAGNUM Crimson-Gold Plasma Cannon!
	var fwd := -global_transform.basis.z
	var start_p := global_position + Vector3(0.0, 1.26, 0.0) + fwd * 0.85
	var beam_len := 36.0
	shake_strength = maxf(shake_strength, 0.62)
	if not qa_freeze:
		Engine.time_scale = 0.38
		_slowmo_timer = 0.42
	if sfx:
		sfx.play_sfx("dr_hybrid_fire", 0.0, 0.0)
		sfx.play_sfx("explosion_giant", -4.5, 0.03, 1.08)
	vega_impulse_fired.emit(start_p, fwd)

	var cannon := Node3D.new()
	cannon.name = "HybridMagnumBeam"
	get_parent().add_child(cannon)
	cannon.global_position = start_p
	cannon.rotation.y = rotation.y

	# 3-layer volumetric plasma cannon (white-hot core + blazing gold mid + crimson outer aura!)
	var layers := [
		[0.24, Color(1.0, 0.98, 0.90, 0.95), 7.5],
		[0.52, Color(1.0, 0.68, 0.12, 0.85), 5.2],
		[0.95, Color(1.0, 0.14, 0.10, 0.72), 4.0],
	]
	var mats_b: Array[StandardMaterial3D] = []
	for lay in layers:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = lay[0] * 1.25; cm.bottom_radius = lay[0] * 0.65; cm.height = beam_len; cm.radial_segments = 16
		mi.mesh = cm
		mi.position = Vector3(0.0, 0.0, -beam_len * 0.5)
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		bm.albedo_color = lay[1]
		bm.emission_enabled = true; bm.emission = Color(lay[1].r, lay[1].g, lay[1].b); bm.emission_energy_multiplier = lay[2]
		mi.material_override = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cannon.add_child(mi)
		mats_b.append(bm)

	# Practical Tokusatsu Pyro Burst along beam line! (Reuse pre-allocated _vfx_mesh_pyro_sph & SH_DUST_CLOUD + LUT!)
	var _nlut_p := GlbLoaderUtil.get_noise_lut_rg8()
	for pi in 3:
		var pm := ShaderMaterial.new(); pm.shader = SH_DUST_CLOUD
		pm.set_shader_parameter("noise_lut", _nlut_p)
		pm.set_shader_parameter("top_color", Color(0.45, 0.28, 0.20, 0.90))
		pm.set_shader_parameter("shadow_color", Color(0.10, 0.06, 0.05, 0.90))
		pm.set_shader_parameter("ember_color", Color(1.0, 0.36, 0.05, 1.0))
		pm.set_shader_parameter("ember_strength", 2.8)
		pm.set_shader_parameter("soft_depth_m", 1.2)
		pm.set_shader_parameter("noise_scale", 0.72)
		pm.set_shader_parameter("seed_offset", float(pi) * 2.7)
		pm.set_shader_parameter("fade_alpha", 1.0)
		var pmi := MeshInstance3D.new(); pmi.mesh = _vfx_mesh_pyro_sph; pmi.material_override = pm
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		get_parent().add_child(pmi)
		pmi.global_position = start_p + fwd * (4.0 + float(pi) * 4.2) + Vector3(randf_range(-1.2, 1.2), 0.35 + float(pi) * 0.2, randf_range(-0.5, 0.5))
		if not qa_freeze:
			var ptw := pmi.create_tween()
			ptw.tween_property(pmi, "scale", Vector3.ONE * 2.3, 0.75)
			ptw.parallel().tween_method(func(v: float) -> void: pm.set_shader_parameter("fade_alpha", v), 1.0, 0.0, 0.75)
			ptw.tween_callback(pmi.queue_free)

	for t in _get_all_combat_targets():
		var rel := t.global_position - start_p
		var proj := Vector3(rel.x, 0.0, rel.z).dot(fwd)
		if proj > -1.0 and proj <= beam_len + 2.0:
			var perp := Vector3(rel.x, 0.0, rel.z) - fwd * proj
			if perp.length() <= 4.6:
				var dmg := 1350.0 if t.get("judged_guilty") == true else 680.0
				var hp_pos := t.global_position + Vector3(0.0, 1.25, 0.0)
				if not qa_freeze and t.has_method("apply_hit"):
					t.apply_hit(dmg, hp_pos, fwd, "HYBRID MAGNUM — DELETION!!")
				_spawn_spark_burst(hp_pos, Color(1.0, 0.42, 0.14), 1.55)

	if qa_freeze:
		return

	var tw := cannon.create_tween()
	tw.tween_property(cannon, "scale", Vector3(1.45, 1.45, 1.05), 0.55)
	for bm in mats_b:
		tw.parallel().tween_property(bm, "albedo_color:a", 0.0, 0.58)
	tw.tween_callback(cannon.queue_free)


func _check_strike_cone(reach: float, dmg: float, atk_name: String, is_sword: bool) -> void:
	var fwd := -global_transform.basis.z
	var origin := global_position + Vector3(0.0, 1.15, 0.0)
	var landed := false
	for t in _get_all_combat_targets():
		var to_t := (t.global_position + Vector3(0.0, 1.0, 0.0)) - origin
		var horiz := Vector3(to_t.x, 0.0, to_t.z)
		var dist := horiz.length()
		var is_giant: bool = t.has_method("is_giant_target") and bool(t.is_giant_target())
		if not is_giant and t is TrainingDummy:
			is_giant = (t as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID
		var eff_reach := reach + (16.0 if is_giant else 0.0)
		if dist <= eff_reach:
			var dot_f := fwd.dot(horiz.normalized()) if dist > 0.05 else 1.0
			if dot_f > 0.10:
				var hit_p := t.global_position + Vector3(0.0, 12.0 if is_giant else 1.25, 0.0)
				var final_dmg := dmg * (2.0 if t.get("judged_guilty") == true else 1.0)
				if t.has_method("apply_hit") and t.apply_hit(final_dmg, hit_p, fwd, atk_name):
					landed = true
					vega_gauge = minf(100.0, vega_gauge + (16.0 if is_sword else 10.0))
					shake_strength = maxf(shake_strength, 0.20 if final_dmg >= 150.0 else 0.09)
					_spawn_spark_burst(hit_p, Color(1.0, 0.85, 0.24) if is_sword else Color(0.45, 0.90, 1.0), 1.0)
					_trigger_impact_flash(hit_p, Color(1.0, 0.86, 0.30) if is_sword else Color(0.32, 0.90, 1.0), 5.0 if final_dmg >= 150.0 else 3.2)
	if landed:
		# Scaled impact hitstop: 35ms light, 55ms heavy, 82ms finisher!
		_hitstop_timer = 0.082 if dmg >= 180.0 else (0.055 if dmg >= 120.0 else 0.036)
		if sfx: sfx.play_sfx("hit_heavy" if dmg >= 140.0 else "hit_spark", -2.0)


func _check_strike_360(radius: float, dmg: float, atk_name: String) -> void:
	var landed := false
	for t in _get_all_combat_targets():
		var rel := t.global_position - global_position
		var horiz := Vector3(rel.x, 0.0, rel.z)
		if horiz.length() <= radius:
			var push_d := horiz.normalized() if horiz.length() > 0.05 else -global_transform.basis.z
			var hit_p := t.global_position + Vector3(0.0, 1.25, 0.0)
			var final_dmg := dmg * (2.0 if t.get("judged_guilty") == true else 1.0)
			if t.has_method("apply_hit") and t.apply_hit(final_dmg, hit_p, push_d, atk_name):
				landed = true
				vega_gauge = minf(100.0, vega_gauge + 12.0)
				_spawn_spark_burst(hit_p, Color(0.28, 0.92, 1.0), 1.2)
	if landed:
		_hitstop_timer = 0.068
		shake_strength = maxf(shake_strength, 0.24)
		_trigger_impact_flash(global_position + Vector3(0.0, 1.25, 0.0), Color(0.28, 0.94, 1.0), 4.8)
		if sfx: sfx.play_sfx("hit_heavy", -1.5)


func _trigger_impact_flash(world_pos: Vector3, col: Color, max_energy: float = 4.5) -> void:
	if _impact_flash_light == null:
		return
	_impact_flash_light.global_position = world_pos
	_impact_flash_light.light_color = col
	_impact_flash_max_e = max_energy
	_impact_flash_light.light_energy = max_energy
	_impact_flash_light.visible = true
	_impact_flash_t = 0.085


func _trigger_slash_arc(is_finisher: bool, roll_deg: float = -999.0, slot: int = 0, dur: float = 0.26) -> void:
	var vfx := _slash_vfx_b if slot == 1 else _slash_vfx
	var mat := _slash_mat_b if slot == 1 else _slash_mat
	if vfx == null or mat == null:
		return
	if slot == 1:
		if _slash_tween_b != null and _slash_tween_b.is_valid(): _slash_tween_b.kill()
	else:
		if _slash_tween != null and _slash_tween.is_valid(): _slash_tween.kill()
	vfx.visible = true
	vfx.position = Vector3(0.0, 1.22, -0.35)
	var use_roll := roll_deg if roll_deg > -900.0 else (86.0 if is_finisher else randf_range(-28.0, 28.0))
	vfx.rotation_degrees = Vector3(-12.0 if slot == 0 else 12.0, 0.0, use_roll)
	vfx.scale = Vector3.ONE * (1.32 if is_finisher else 1.08)
	var c := Vector3(1.0, 0.22, 0.14) if is_finisher else Vector3(0.18, 0.90, 1.0)
	mat.set_shader_parameter("slash_color", c)
	mat.set_shader_parameter("intensity", 6.4 if is_finisher else 5.2)
	mat.set_shader_parameter("sweep", 0.05)
	mat.set_shader_parameter("alpha_mult", 1.0)
	var tw := vfx.create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("sweep", v), 0.05, 1.12, dur * 0.82).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(a: float): mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, dur).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(vfx, "scale", Vector3.ONE * (1.58 if is_finisher else 1.28), dur)
	tw.tween_callback(func(): vfx.visible = false)
	if slot == 1: _slash_tween_b = tw
	else: _slash_tween = tw


func qa_show_cross_x_vfx() -> void:
	## Deterministic dual-arc 3D Cross-X plasma showcase for QA capture (both diagonals glowing symmetrically as a crisp X!)
	if _slash_tween != null and _slash_tween.is_valid(): _slash_tween.kill()
	if _slash_tween_b != null and _slash_tween_b.is_valid(): _slash_tween_b.kill()
	var specs := [
		[_slash_vfx, _slash_mat, Vector3(-16.0, -18.0, -45.0), Vector3(0.18, 0.90, 1.0), 6.8],
		[_slash_vfx_b, _slash_mat_b, Vector3(16.0, 22.0, 46.0), Vector3(1.0, 0.24, 0.14), 7.6],
	]
	for sp in specs:
		var m_node: MeshInstance3D = sp[0]
		var m_mat: ShaderMaterial = sp[1]
		if m_node == null or m_mat == null: continue
		m_node.visible = true
		m_node.position = Vector3(0.0, 1.30, -0.68)
		m_node.rotation_degrees = sp[2]
		m_node.scale = Vector3.ONE * 1.54
		m_mat.set_shader_parameter("slash_color", sp[3])
		m_mat.set_shader_parameter("intensity", sp[4])
		m_mat.set_shader_parameter("sweep", 0.72)
		m_mat.set_shader_parameter("alpha_mult", 1.0)
	# Crisp symmetrical plasma X intersection cross right across the Captain's chest so BOTH diagonals pop from every angle!
	var par := get_parent()
	if par != null:
		var x_root := Node3D.new()
		par.add_child(x_root)
		x_root.global_position = global_position - global_transform.basis.z * 2.10 + Vector3(0.06, 1.32, 0.0)
		x_root.rotation.y = rotation.y + deg_to_rad(-24.0)
		for xi in 2:
			var bm := BoxMesh.new(); bm.size = Vector3(2.45, 0.11, 0.04)
			var xm := ShaderMaterial.new(); xm.shader = SH_SPARK
			xm.set_shader_parameter("core_color", Color(1.0, 0.98, 0.90, 1.0))
			xm.set_shader_parameter("tail_color", Color(1.0, 0.18, 0.10, 1.0) if xi == 0 else Color(0.18, 0.92, 1.0, 1.0))
			xm.set_shader_parameter("hdr_energy", 9.0); xm.set_shader_parameter("fade_alpha", 0.95)
			var xb := MeshInstance3D.new(); xb.mesh = bm
			xb.rotation_degrees = Vector3(0.0, 0.0, 44.0 if xi == 0 else -44.0)
			xb.material_override = xm; xb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			x_root.add_child(xb)


func _spawn_ring_vfx(world_pos: Vector3, col: Color, max_r: float, dur: float, qa_hold: bool = false) -> void:
	# Pass 9 ZERO-DONUT Optical VFX: ground impacts spawn Feathered Fresnel Pressure Wave + Asphalt Crack + Limestone Dust;
	# blade sweeps spawn Tapered 330° Additive Optical Blade Ribbon at sword height!
	var par := get_parent()
	if par == null:
		return
	if world_pos.y < 0.45:
		var disc := MeshInstance3D.new()
		disc.mesh = _vfx_mesh_pressure_disc
		var dm := ShaderMaterial.new(); dm.shader = _sh_pressure_disc
		dm.set_shader_parameter("ring_col", Vector3(col.r, col.g, col.b))
		dm.set_shader_parameter("alpha_mul", 0.92)
		disc.material_override = dm; disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		par.add_child(disc)
		disc.global_position = Vector3(world_pos.x, 0.10, world_pos.z)
		# Cracked asphalt decal + 4 soft limestone dust plumes for true grounded weight!
		var sc := MeshInstance3D.new()
		sc.mesh = _vfx_mesh_scuff_plane
		var sm := ShaderMaterial.new(); sm.shader = SH_ASPHALT_SCUFF
		sm.set_shader_parameter("fade_alpha", 0.96); sm.set_shader_parameter("seed_offset", randf_range(0.0, 50.0))
		sc.material_override = sm; sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		par.add_child(sc)
		sc.global_position = Vector3(world_pos.x, 0.06, world_pos.z)
		sc.scale = Vector3.ONE * clampf(max_r * 0.44, 0.95, 2.2)
		for di in 4:
			var ang := float(di) * TAU / 4.0 + 0.35
			var dp := MeshInstance3D.new(); dp.mesh = _vfx_mesh_pyro_sph
			var dpm := ShaderMaterial.new(); dpm.shader = SH_DUST_CLOUD
			dpm.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
			dpm.set_shader_parameter("top_color", Color(0.94, 0.88, 0.76, 0.78))
			dpm.set_shader_parameter("shadow_color", Color(0.32, 0.29, 0.26, 0.78))
			dpm.set_shader_parameter("ember_color", Color(1.0, 0.56, 0.14, 1.0))
			dpm.set_shader_parameter("ember_strength", 0.75)
			dpm.set_shader_parameter("soft_depth_m", 0.9)
			dpm.set_shader_parameter("noise_scale", 0.92)
			dpm.set_shader_parameter("seed_offset", float(di) * 2.1)
			dpm.set_shader_parameter("fade_alpha", 1.0)
			dp.material_override = dpm; dp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			par.add_child(dp)
			dp.global_position = Vector3(world_pos.x + cos(ang) * max_r * 0.38, 0.48, world_pos.z + sin(ang) * max_r * 0.38)
			dp.scale = Vector3.ONE * 0.62
			if not qa_hold:
				var dtw := dp.create_tween()
				dtw.tween_property(dp, "scale", Vector3.ONE * 1.45, 0.65).set_ease(Tween.EASE_OUT)
				dtw.parallel().tween_property(dp, "global_position:y", 1.15, 0.65)
				dtw.parallel().tween_method(func(v: float) -> void: dpm.set_shader_parameter("fade_alpha", v), 1.0, 0.0, 0.65)
				dtw.tween_callback(dp.queue_free)
		if qa_hold:
			disc.scale = Vector3(max_r * 0.92, 1.0, max_r * 0.92)
			return
		var tw := disc.create_tween()
		tw.tween_property(disc, "scale", Vector3(max_r * 1.15, 1.0, max_r * 1.15), dur).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(func(v: float) -> void: dm.set_shader_parameter("alpha_mul", v), 0.92, 0.0, dur)
		tw.tween_callback(disc.queue_free)
		var stw := sc.create_tween()
		stw.tween_method(func(v: float) -> void: sm.set_shader_parameter("fade_alpha", v), 0.96, 0.0, 4.5).set_delay(1.8)
		stw.tween_callback(sc.queue_free)
		return

	# High-altitude / Sword-height Tapered 330° Optical Plasma Blade Sweep Ribbon (2 counter-tilted ribbons!)
	var sweep_root := Node3D.new()
	par.add_child(sweep_root)
	sweep_root.global_position = world_pos
	sweep_root.rotation.y = rotation.y
	var sw_mats: Array[ShaderMaterial] = []
	for li in 2:
		var r := MeshInstance3D.new()
		r.mesh = _vfx_mesh_whirl_arc
		var sm := ShaderMaterial.new(); sm.shader = _sh_whirlwind_sweep
		var use_c := col if li == 0 else Color(1.0, 0.28, 0.16).lerp(col, 0.45)
		sm.set_shader_parameter("sweep_col", Vector3(use_c.r, use_c.g, use_c.b))
		sm.set_shader_parameter("alpha_mul", 0.96 if li == 0 else 0.72)
		sm.set_shader_parameter("hdr_e", 6.8 if li == 0 else 5.2)
		r.material_override = sm; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.rotation_degrees = Vector3(7.0 if li == 0 else -11.0, float(li) * 32.0, -5.0 if li == 0 else 8.0)
		r.position.y = 0.0 if li == 0 else 0.18
		r.scale = Vector3.ONE * (1.0 if li == 0 else 0.82)
		sweep_root.add_child(r)
		sw_mats.append(sm)
	if qa_hold:
		sweep_root.scale = Vector3(max_r * 0.86, 1.0, max_r * 0.86)
		return
	sweep_root.scale = Vector3(max_r * 0.42, 1.0, max_r * 0.42)
	var tw2 := sweep_root.create_tween()
	tw2.tween_property(sweep_root, "scale", Vector3(max_r, 1.15, max_r), dur).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(sweep_root, "rotation:y", rotation.y + TAU * 0.85, dur)
	for sm in sw_mats:
		var sm_ref: ShaderMaterial = sm
		tw2.parallel().tween_method(func(v: float) -> void: sm_ref.set_shader_parameter("alpha_mul", v), 0.96, 0.0, dur)
	tw2.tween_callback(sweep_root.queue_free)


func _spawn_spark_burst(world_pos: Vector3, col: Color, sc: float, qa_hold: bool = false) -> void:
	# Pass 9 35mm Anamorphic Optical Spark Glint + HDR Plasma Needles via SH_SPARK (0 flat chunky BoxMesh starbursts!)
	var par := get_parent()
	if par == null:
		return
	var root := Node3D.new()
	par.add_child(root)
	root.global_position = world_pos
	root.scale = Vector3.ONE * sc
	var m_ray := ShaderMaterial.new(); m_ray.shader = SH_SPARK
	m_ray.set_shader_parameter("core_color", Color(1.0, 0.99, 0.92, 1.0))
	m_ray.set_shader_parameter("tail_color", Color(col.r, col.g, col.b, 1.0))
	m_ray.set_shader_parameter("hdr_energy", 13.5)
	m_ray.set_shader_parameter("fade_alpha", 1.0)
	for rot_v in [Vector3(0, 0, 26), Vector3(0, 0, -52), Vector3(42, 34, 68), Vector3(-38, 22, -20), Vector3(68, -28, 14), Vector3(-24, -46, 82)]:
		var mi := MeshInstance3D.new(); mi.mesh = _vfx_mesh_spark_ray
		mi.rotation_degrees = rot_v; mi.material_override = m_ray
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var m_core := ShaderMaterial.new(); m_core.shader = SH_SPARK
	m_core.set_shader_parameter("core_color", Color(1.0, 0.99, 0.94, 1.0))
	m_core.set_shader_parameter("tail_color", Color(col.r, col.g, col.b, 1.0))
	m_core.set_shader_parameter("hdr_energy", 12.0)
	m_core.set_shader_parameter("radial_fresnel", 2.4)
	m_core.set_shader_parameter("fade_alpha", 1.0)
	var core := MeshInstance3D.new()
	core.mesh = _vfx_mesh_spark_core; core.material_override = m_core
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	# Stretched horizontal 35mm anamorphic lens flare streak!
	var flare := MeshInstance3D.new()
	flare.mesh = _vfx_mesh_spark_flare; flare.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	flare.material_override = m_ray; flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flare)
	if qa_hold:
		return
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE * (1.75 * sc), 0.18).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void:
		m_ray.set_shader_parameter("fade_alpha", v)
		m_core.set_shader_parameter("fade_alpha", v)
	, 1.0, 0.0, 0.18)
	tw.tween_callback(root.queue_free)


func _spawn_phantom_afterimage(back_offset: float = 0.45, qa_hold: bool = false) -> void:
	# Pass 9 Tapered Feathered Shunpo Optical Speed-Ribbons curving around torso & shoulders (0 flat cyan bricks!)
	var par := get_parent()
	if par == null:
		return
	var trail := Node3D.new()
	par.add_child(trail)
	trail.global_position = global_position + global_transform.basis.z * back_offset
	trail.rotation.y = rotation.y
	var mat := ShaderMaterial.new(); mat.shader = _sh_dash_wisp
	mat.set_shader_parameter("wisp_col", Vector3(1.0, 0.28, 0.16) if is_dekared() else Vector3(0.24, 0.90, 1.0))
	mat.set_shader_parameter("alpha_mul", 0.92)
	for spec in [
		[Vector3(-0.28, 1.46, 0.08), Vector3(0.0, -6.0, 18.0), Vector3(1.1, 1.1, 1.35)],
		[Vector3( 0.28, 1.42, 0.12), Vector3(0.0,  6.0,-18.0), Vector3(1.1, 1.1, 1.35)],
		[Vector3(-0.20, 1.02, 0.18), Vector3(0.0, -4.0, 10.0), Vector3(0.95, 0.95, 1.15)],
		[Vector3( 0.20, 0.96, 0.14), Vector3(0.0,  4.0,-10.0), Vector3(0.95, 0.95, 1.15)],
		[Vector3( 0.00, 1.62, 0.04), Vector3(4.0,  0.0,  0.0), Vector3(0.85, 0.85, 1.25)],
	]:
		var mi := MeshInstance3D.new(); mi.mesh = _vfx_mesh_afterimage_rib
		mi.position = spec[0]; mi.rotation_degrees = spec[1]; mi.scale = spec[2]
		mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.add_child(mi)
	if qa_hold:
		return
	var tw := trail.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("alpha_mul", v), 0.92, 0.0, 0.26)
	tw.tween_callback(trail.queue_free)


func _update_cameras(delta: float) -> void:
	shake_strength = maxf(0.0, shake_strength - delta * 2.1)
	_cam_land_dip = lerpf(_cam_land_dip, 0.0, clampf(delta * 11.0, 0.0, 1.0))
	# Pass 9 Harmonic Damped Camera Shake (smooth multi-frequency cinema recoil instead of raw white noise!)
	var shk_t := _time * 38.0
	var shake_off := Vector3(
		sin(shk_t) * 0.72 + cos(shk_t * 1.63) * 0.28,
		cos(shk_t * 1.18) * 0.68 + sin(shk_t * 2.05) * 0.32,
		0.0
	) * shake_strength * 0.12
	shake_off.y += _cam_land_dip

	# Dynamic Speed & Combat FOV Punch (subtle +4-6 deg adrenaline rush during Phantom Dash / Sprint / Vega Slash!)
	var hspd_c := Vector2(velocity.x, velocity.z).length()
	var want_fov := 72.0
	if state == ActionState.PHANTOM_DASH or state == ActionState.IAIDO_BLINK:
		want_fov = 78.5
	elif state == ActionState.VEGA_IMPULSE or state == ActionState.CROSS_X_EXEC:
		want_fov = 76.0
	elif hspd_c > 5.8:
		want_fov = 75.0
	if _cam_3p != null:
		_cam_3p.fov = lerpf(_cam_3p.fov, want_fov, clampf(delta * 8.0, 0.0, 1.0))
	if _cam_1p != null:
		_cam_1p.fov = lerpf(_cam_1p.fov, want_fov + 2.0, clampf(delta * 8.0, 0.0, 1.0))

	var base_dist := cam_dist + (0.75 if (weapon_drawn or state == ActionState.SWORD_SLASH) else 0.0)
	var want_dist := base_dist
	var want_sh_x := 0.32
	if camera_env_mode == 1:
		want_dist = minf(base_dist, 2.15)
		want_sh_x = 0.20
		_spring_arm.margin = 0.14
	elif camera_env_mode == 2:
		want_dist = minf(base_dist, 1.42)
		want_sh_x = 0.08
		_spring_arm.margin = 0.08
	else:
		_spring_arm.margin = 0.24
	cam_dist_target = lerpf(cam_dist_target, want_dist, clampf(delta * 8.0, 0.0, 1.0))
	_spring_arm.spring_length = cam_dist_target
	_spring_arm.position.x = lerpf(_spring_arm.position.x, want_sh_x, clampf(delta * 8.0, 0.0, 1.0))
	_spring_pivot.global_rotation = Vector3(cam_pitch, cam_yaw, 0.0)
	_cam_3p.position = shake_off

	_cam_1p.position = Vector3(0.0, 1.64, -0.04) + shake_off * 0.4
	_cam_1p.global_rotation = Vector3(cam_pitch, cam_yaw, 0.0)
	if is_first_person and _fp_viewmodel != null and is_instance_valid(_fp_viewmodel):
		_fp_sway_t += delta * (7.5 if Vector2(velocity.x, velocity.z).length() > 0.5 else 1.8)
		var bob := sin(_fp_sway_t) * (0.016 if Vector2(velocity.x, velocity.z).length() > 0.5 else 0.005)
		if _fp_sword_root != null and is_instance_valid(_fp_sword_root):
			_fp_sword_root.visible = weapon_drawn
		if _fp_magnum_l != null and is_instance_valid(_fp_magnum_l):
			_fp_magnum_l.visible = weapon_drawn
		var show_fp_lic := (state == ActionState.JUDGEMENT_TIME or state == ActionState.EMERGENCY_HENSHIN)
		if _fp_license_root != null and is_instance_valid(_fp_license_root):
			_fp_license_root.visible = show_fp_lic
		if show_fp_lic:
			var u_lic := clampf(_action_timer / maxf(0.1, _action_duration), 0.0, 1.0)
			var present := sin(clampf(u_lic * 1.45, 0.0, 1.0) * PI * 0.5)
			_fp_arm_l.visible = true
			_fp_arm_l.position = Vector3(-0.14, -0.14 + present * 0.12, -0.34 - present * 0.10)
			_fp_arm_l.rotation_degrees = Vector3(8.0, 12.0, -8.0)
			_fp_arm_r.position = Vector3(0.32, -0.30, -0.44)
			_fp_arm_r.rotation_degrees = Vector3(14.0, -16.0, 10.0)
		elif is_dekared() and weapon_drawn:
			# Dedicated 1P Dual-Akimbo D-Magnum 01 (R) & D-Magnum 02 (L) Viewmodel Choreography!
			_fp_arm_l.visible = true
			_fp_sword_root.rotation_degrees = Vector3.ZERO
			if _fp_magnum_l != null and is_instance_valid(_fp_magnum_l):
				_fp_magnum_l.rotation_degrees = Vector3.ZERO
			if state == ActionState.VEGA_IMPULSE:
				# Hybrid Magnum: converge left barrel crisply underneath right D-Magnum 01 at center-right!
				var conv := smoothstep(0.12, 0.55, clampf(_action_timer / maxf(0.1, _action_duration), 0.0, 1.0))
				var rec := maxf(0.0, sin(clampf((_action_timer - 1.05) * 9.0, 0.0, PI))) * 0.10
				_fp_arm_r.position = Vector3(lerpf(0.26, 0.06, conv), lerpf(-0.22, -0.15, conv), -0.42 + rec)
				_fp_arm_r.rotation_degrees = Vector3(rec * 45.0, lerpf(-6.0, 0.0, conv), 0.0)
				_fp_arm_l.position = Vector3(lerpf(-0.26, 0.04, conv), lerpf(-0.22, -0.20, conv), -0.40 + rec)
				_fp_arm_l.rotation_degrees = Vector3(rec * 45.0, lerpf(6.0, 0.0, conv), 0.0)
			elif state == ActionState.GUARD_PARRY or state == ActionState.LASER_DEFLECT_TRI or state == ActionState.SWORD_FLOURISH:
				_fp_arm_r.position = Vector3(0.17, -0.18 + bob * 0.4, -0.40)
				_fp_arm_r.rotation_degrees = Vector3(2.0, 8.0, -10.0)
				_fp_arm_l.position = Vector3(-0.17, -0.18 - bob * 0.4, -0.40)
				_fp_arm_l.rotation_degrees = Vector3(2.0, -8.0, 10.0)
			elif state in [ActionState.SWORD_SLASH, ActionState.IAIDO_BLINK, ActionState.RISING_FANG, ActionState.CROSS_X_EXEC, ActionState.PARRY_RIPOSTE, ActionState.AIR_HELMBREAKER]:
				var alt := sin(_action_timer * 13.5)
				var kick_r := maxf(0.0, alt)
				var kick_l := maxf(0.0, -alt)
				_fp_arm_r.position = Vector3(0.24, -0.21 + kick_r * 0.03, -0.43 + kick_r * 0.08)
				_fp_arm_r.rotation_degrees = Vector3(kick_r * 16.0, -4.0, 4.0)
				_fp_arm_l.position = Vector3(-0.24, -0.21 + kick_l * 0.03, -0.43 + kick_l * 0.08)
				_fp_arm_l.rotation_degrees = Vector3(kick_l * 16.0, 4.0, -4.0)
			elif state == ActionState.WHIRLWIND or state == ActionState.SPIN_BACK_SLASH:
				var sp := sin(_action_timer * 10.5)
				_fp_arm_r.position = Vector3(0.28 + sp * 0.05, -0.21, -0.42)
				_fp_arm_r.rotation_degrees = Vector3(8.0, -18.0 + sp * 20.0, 12.0)
				_fp_arm_l.position = Vector3(-0.28 + sp * 0.05, -0.21, -0.42)
				_fp_arm_l.rotation_degrees = Vector3(8.0, 18.0 + sp * 20.0, -12.0)
			else:
				_fp_arm_r.position = Vector3(0.26, -0.23 + bob, -0.43)
				_fp_arm_r.rotation_degrees = Vector3(4.0, -5.0, 2.0)
				_fp_arm_l.position = Vector3(-0.26, -0.23 - bob, -0.43)
				_fp_arm_l.rotation_degrees = Vector3(4.0, 5.0, -2.0)
		elif state == ActionState.GUARD_PARRY or state == ActionState.LASER_DEFLECT_TRI:
			var df := sin(_action_timer * 14.0) * 18.0 if state == ActionState.LASER_DEFLECT_TRI else 0.0
			_fp_arm_r.position = Vector3(0.06, -0.18, -0.38)
			_fp_arm_r.rotation_degrees = Vector3(8.0 + df * 0.4, 32.0 + df, -48.0 - df * 0.5)
			_fp_sword_root.rotation_degrees = Vector3(-18.0, 22.0, 42.0)
			_fp_arm_l.visible = false
		elif state == ActionState.SWORD_FLOURISH or state == ActionState.SWORD_DRAW or state == ActionState.VICTORY_SHEATH:
			var sw := sin(_action_timer * 5.2)
			_fp_arm_r.position = Vector3(0.24 + sw * 0.06, -0.24 + bob, -0.42)
			_fp_arm_r.rotation_degrees = Vector3(16.0 + sw * 14.0, -8.0 + sw * 24.0, 6.0)
			_fp_sword_root.rotation_degrees = Vector3(-14.0, 22.0, 14.0)
			_fp_arm_l.visible = false
		elif state == ActionState.SWORD_THRUST:
			var thrust := maxf(0.0, sin(clampf(_action_timer / maxf(0.1, _action_duration), 0.0, 1.0) * PI))
			_fp_arm_r.position = Vector3(0.22 - thrust * 0.14, -0.22, -0.42 - thrust * 0.32)
			_fp_arm_r.rotation_degrees = Vector3(-18.0 * thrust, -10.0, 8.0)
			_fp_sword_root.rotation_degrees = Vector3(-68.0 * thrust - 16.0, 12.0, 8.0)
			_fp_arm_l.visible = false
		elif state == ActionState.RISING_FANG:
			var u := clampf(_action_timer / maxf(0.1, _action_duration), 0.0, 1.0)
			var rise := sin(u * PI)
			_fp_arm_r.position = Vector3(0.20 - rise * 0.16, -0.36 + rise * 0.34, -0.44)
			_fp_arm_r.rotation_degrees = Vector3(-28.0 + rise * 68.0, -14.0 + rise * 26.0, 14.0)
			_fp_sword_root.rotation_degrees = Vector3(-22.0, 16.0, 18.0)
			_fp_arm_l.visible = false
		elif state == ActionState.AIR_HELMBREAKER:
			var u_hb := clampf(_action_timer / maxf(0.1, _action_duration), 0.0, 1.0)
			var plunge := smoothstep(0.25, 0.72, u_hb)
			_fp_arm_r.position = Vector3(0.08, 0.10 - plunge * 0.44, -0.40 - plunge * 0.12)
			_fp_arm_r.rotation_degrees = Vector3(48.0 - plunge * 110.0, -6.0, 4.0)
			_fp_sword_root.rotation_degrees = Vector3(-12.0 - plunge * 48.0, 10.0, 6.0)
			_fp_arm_l.visible = false
		elif state == ActionState.CROSS_X_EXEC:
			var cx_phase := sin(_action_timer * 6.8)
			_fp_arm_r.position = Vector3(0.16 * cx_phase, -0.20 + absf(cx_phase) * 0.08, -0.44)
			_fp_arm_r.rotation_degrees = Vector3(18.0, -34.0 * cx_phase, 44.0 * cx_phase)
			_fp_sword_root.rotation_degrees = Vector3(-26.0, 18.0, 32.0 * signf(cx_phase))
			_fp_arm_l.visible = false
		elif state in [ActionState.SWORD_SLASH, ActionState.VEGA_IMPULSE, ActionState.WHIRLWIND, ActionState.IAIDO_BLINK, ActionState.HYAKUNIN_CHAIN5, ActionState.SPIN_BACK_SLASH, ActionState.PARRY_RIPOSTE]:
			var ang := sin(_action_timer * 8.2) * 52.0
			_fp_arm_r.position = Vector3(0.12 - sin(_action_timer * 5.6) * 0.20, -0.22, -0.44)
			_fp_arm_r.rotation_degrees = Vector3(12.0 + ang * 0.45, -18.0 + ang, 12.0 + ang * 0.55)
			_fp_sword_root.rotation_degrees = Vector3(-28.0, 16.0, 22.0)
			_fp_arm_l.visible = false
		elif state == ActionState.MELEE or state == ActionState.UNARMED_ROUNDHOUSE:
			var punch := sin(_action_timer * 9.5)
			_fp_arm_r.position = Vector3(0.26, -0.24, -0.44 - maxf(0.0, punch) * 0.24)
			_fp_arm_l.visible = true
			_fp_arm_l.position = Vector3(-0.26, -0.24, -0.44 - maxf(0.0, -punch) * 0.24)
		elif state == ActionState.TACTICAL_DODGE or state == ActionState.PHANTOM_DASH:
			_fp_arm_r.position = Vector3(0.32, -0.32, -0.40)
			_fp_arm_r.rotation_degrees = Vector3(6.0, -24.0, 22.0)
			_fp_sword_root.rotation_degrees = Vector3(-24.0, 16.0, 24.0)
			_fp_arm_l.visible = not weapon_drawn
			_fp_arm_l.position = Vector3(-0.34, -0.36, -0.44)
		else:
			if weapon_drawn:
				_fp_arm_r.position = Vector3(0.28, -0.25 + bob, -0.43)
				_fp_arm_r.rotation_degrees = Vector3(14.0, -12.0, 8.0)
				_fp_sword_root.rotation_degrees = Vector3(-16.0, 18.0, 16.0)
				_fp_arm_l.visible = false
			else:
				_fp_arm_r.position = Vector3(0.24, -0.20 + bob, -0.39)
				_fp_arm_r.rotation_degrees = Vector3(18.0, -16.0, 12.0)
				_fp_arm_l.visible = true
				_fp_arm_l.position = Vector3(-0.26, -0.23 - bob, -0.41)
				_fp_arm_l.rotation_degrees = Vector3(20.0, 18.0, -14.0)


func get_foot_skill_bar_status() -> Dictionary:
	if is_dekared():
		return {
			"accent": Color(1.0, 0.42, 0.34),
			"lmb": "SONG SÚNG" if weapon_drawn else "COMBO 3 ĐÒN",
			"rmb": "NGẮM PHẢN ĐẠN" if weapon_drawn else "RÚT D-MAGNUM",
			"f_name": "GUN-KATA 360°",
			"x_name": "HYBRID MAGNUM",
			"f_cd": _whirlwind_cd,
			"j_cd": _judgement_cd,
			"k_cd": _henshin_cd,
			"dash_cd": _dash_cd,
			"iaido_cd": _iaido_cd,
			"rising_cd": _rising_cd,
			"spin_back_cd": _spin_back_cd,
			"cross_x_cd": _cross_x_cd,
			"dodge_cd": _dodge_cd,
			"speed_buff_t": _speed_buff_timer,
			"x_ready": vega_gauge >= 70.0,
			"guard_active": guard_held or state == ActionState.GUARD_PARRY,
			"buff_active": _speed_buff_timer > 0.0,
		}
	return {
		"accent": Color(0.24, 0.90, 1.0),
		"lmb": "VEGA SLASH" if weapon_drawn else "COMBO 3 ĐÒN",
		"rmb": "PHẢN ĐẠN LAZE" if weapon_drawn else "MÚA KIẾM THỦ",
		"f_name": "XOAY 360°",
		"x_name": "VEGA IMPULSE",
		"f_cd": _whirlwind_cd,
		"j_cd": _judgement_cd,
		"k_cd": _henshin_cd,
		"dash_cd": _dash_cd,
		"iaido_cd": _iaido_cd,
		"rising_cd": _rising_cd,
		"spin_back_cd": _spin_back_cd,
		"cross_x_cd": _cross_x_cd,
		"dodge_cd": _dodge_cd,
		"speed_buff_t": _speed_buff_timer,
		"x_ready": vega_gauge >= 70.0,
		"guard_active": guard_held or state == ActionState.GUARD_PARRY,
		"buff_active": _speed_buff_timer > 0.0,
	}


func get_hud_status() -> Dictionary:
	var lk_nm := ""
	var lk_dist := -1.0
	if is_instance_valid(lock_target) and lock_target.get("is_ko") != true:
		lk_nm = str(lock_target.get("display_name") if lock_target.get("display_name") != null else "ALIENIZER")
		lk_dist = global_position.distance_to(lock_target.global_position)
	return {
		"hero_role": hero_role,
		"badge": "01" if is_dekared() else "100",
		"hero_title": "S.P.D. #01  ·  DEKARED" if is_dekared() else "S.P.D. #100  ·  DEKAMASTER",
		"weapon_name": ("SONG SÚNG D-MAGNUM 01 & 02" if weapon_drawn else "TAY KHÔNG (CẬN CHIẾN)") if is_dekared() else ("D-SWORD VEGA" if weapon_drawn else "TAY KHÔNG (CẬN CHIẾN)"),
		"gauge_name": "HYBRID GAUGE" if is_dekared() else "VEGA GAUGE",
		"ult_name": "HYBRID MAGNUM" if is_dekared() else "VEGA IMPULSE",
		"hp": hp,
		"max_hp": max_hp,
		"vega_gauge": vega_gauge,
		"weapon_drawn": weapon_drawn,
		"state_name": ActionState.keys()[state],
		"clip_name": _current_clip,
		"is_first_person": is_first_person,
		"speed_mps": Vector2(velocity.x, velocity.z).length(),
		"deflected": deflected_count,
		"lock_name": lk_nm,
		"lock_dist": lk_dist,
		"foot_skills": get_foot_skill_bar_status(),
	}
