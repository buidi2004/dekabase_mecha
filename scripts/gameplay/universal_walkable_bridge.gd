class_name UniversalWalkableBridge
extends Node3D
## Pass 8 — Film-Exact Toei 2004 DekaBase F5 Command Bridge (`rkyv_wide_135s`, `rkyv_wide_183s`, `ep49_110s`, `crwl_10s`, `rkyv_189s`, `crwl_80s`)!
## Upgrades:
##   1) Unobstructed Panoramic Front Windshield + Recessed Sloped 10Hz Live SubViewport `D.B.D.S.` Desk Display (`crwl_10s.jpg`)!
##   2) 3 Film Cameras cycled via [C]: `MẮT LÁI (1P HELM)` · `VAI CHỈ HUY (OVER-SHOULDER)` · `GÓC PHIM TOEI EP44 (CHÍNH DIỆN S.P.D)`!
##   3) Film-Exact SWP34 Tactical Desk Hardware: 3 Recessed Backlit White Buttons + 3 Crimson/White-Tipped Chrome Toggles (`ep49_110s`),
##      Chamfered `...LICENSE/IN` Cradle (`rkyv_189s`), `tn_02` Red-Ball Launch Stick, Guarded Red-Alert Switch [B] + Chrome Toggle Arm,
##      Dual Ergonomic `crwl_80s` Command Joysticks & Bright Film-Accurate Warship Ceiling Lighting + 4 Vivid Glitch-Ready Overhead CRTs!
##   4) 4-Pass Fixed-Point Analytic 2-Bone IK (`_BridgeFullBodyIKModifier`) for BOTH DekaMaster #100 & DekaRed #01 (<0.3mm hand lock)!
##   5) Full Pass 7 Zero-GC Multi-Body Combat Physics: 28 Physics-Bouncing Sparks, 10 Rising Volumetric Smoke Wisps,
##      24 Concussion Cabin Debris Motes, 6 Short-Circuit Electric Arc Bolts, Armored Windshield Cracks/Ripple/Plasma Arcs/Streaks,
##      Hydraulic Chair Compression, Exterior Battle Flash Bounce & Live CRT RGB Glitch!

const GLB_COCKPIT := "res://assets/models/dekabase_cockpit.glb"
const GLB_COCKPIT_FORM1 := "res://assets/models/dekabase_cockpit_form1_hq.glb"
const GLB_DEKAMASTER := "res://assets/models/dekamaster.glb"
const GLB_DEKARED := "res://assets/models/dekared.glb"
const SH_SPARK := preload("res://shaders/tokusatsu_spark.gdshader")
const SH_SCREEN := preload("res://shaders/patstriker_cockpit_screen.gdshader")
const SH_SMOKE := preload("res://shaders/patstriker_console_smoke.gdshader")
const SH_WINDSHIELD_FX := preload("res://shaders/patstriker_windshield_fx.gdshader")
const SH_ARC_BOLT := preload("res://shaders/patstriker_arc_bolt.gdshader")

var pilot_role := "dekamaster"

var seated_mode := false
var walk_mode := false
var current_form := 0 # 0=HQ, 1=CRAWLER, 2=ROBO
var manual_shutter_open := false
var cockpit_door_open := 0.0
var alert_active := false
var red_light_on := false
var sfx: SpdSfxEngine = null
var _was_shutter_open := false

# Station cooldowns (seconds)
var cd_overdrive := 0.0
var cd_repair := 0.0

var cockpit_inst: Node3D
var rolling_door: Node3D
var rear_pedestals_node: Node3D
var wing_consoles_node: Node3D
var cockpit_form1_inst: Node3D
var form1_door: Node3D
var form1_crawler_console: Node3D
var form1_dbds_screen: MeshInstance3D
var crawler_roller: Node3D
var crawler_stick: Node3D
var _f1_crawler_y0: float = 0.0
var _f1_dbds_y0: float = 0.0
var _f1_roller_y0: float = 0.0
var _f1_stick_y0: float = 0.0
var _crawler_console_frac: float = 0.0
var cockpit_form_override: int = -1 # -1=Auto by form (HQ/Crawler->1A, Robo->2), 0=Force 1A, 1=Force 2
var team_stations_deployed: bool = true # Form 2: false=2A Solo Bare Deck (rkyv_wide_135s), true=2B 6-Station Team Bridge (rkyv_wide_183s)
var _team_deploy_frac: float = 1.0
var _was_team_locked: bool = true
var manual_volcanic_dark: bool = false
var _crawler_roller_spin: float = 0.0
var _crawler_stick_pitch: float = 0.0
var _crawler_stick_roll: float = 0.0
var pilot_dm_inst: Node3D
var pilot_anim: AnimationPlayer
var pilot_skel: Skeleton3D
var pilot_head_idx := -1
var _ik_mod: _BridgeFullBodyIKModifier
var pilot_clip_idle: StringName = &""
var pilot_clip_oper: StringName = &""
var pilot_clip_steer: StringName = &""
var pilot_clip_launch: StringName = &""
var pilot_clip_fire: StringName = &""
var pilot_clip_brace: StringName = &""
var pilot_cur_clip := ""
var _pilot_override_t := 0.0

var cam_1p_helm: Camera3D
var cam_1p_cmd: Camera3D
var cam_toei_front: Camera3D
var cam_action_cutin: Camera3D
var _cutin_dof_attr: CameraAttributesPractical

# Film-Accurate Bridge Lighting & SWP34 Props (`tn_02`, `crwl_10s`, `ep49_110s`, `rkyv_189s`, `crwl_80s`, `uvfa_022..023`, `ep16_49s`)
enum BridgeLightMode { NORMAL, ALERT, BLACKOUT, SURGE, VOLCANIC_DARK }
var light_mode: int = BridgeLightMode.NORMAL
var _l_key_spot: SpotLight3D
var _l_main: OmniLight3D
var _l_rim: OmniLight3D
var _l_rear_fill: OmniLight3D
var _l_front_desk: OmniLight3D
var _l_surge: OmniLight3D
var _l_battle_flash: OmniLight3D
var _l_volc_crest_rim: SpotLight3D
var _f1_canopy_glass_pane: MeshInstance3D
# Zero-VRAM Studio Ambient State read by GameManager -> SpdHubWorld (replaces moving ReflectionProbe!)
var studio_amb_col := Color(0.32, 0.34, 0.32)
var studio_amb_energy := 0.62
var studio_kill_sky_refl := false
var _f2_beacons_root: Node3D
var _launch_stick_piv: Node3D
var _launch_stick_angle := 0.0
var _launch_stick_target := 0.0
var _f2_launch_stick: Node3D
var _f1_launch_stick: Node3D
var _f2_swp_btns: Array[Node3D] = []
var _f1_swp_btns: Array[Node3D] = []
var _f2_swp_btn_y0: Array[float] = []
var _f1_swp_btn_y0: Array[float] = []
var _f2_swp_togs: Array[Node3D] = []
var _f1_swp_togs: Array[Node3D] = []
var _f2_alert_btn: Node3D
var _f1_alert_btn: Node3D
var _f2_alert_btn_y0 := 0.0
var _f1_alert_btn_y0 := 0.0
var _f2_alert_tog: Node3D
var _f1_alert_tog: Node3D
var _cmd_stick_r_piv: Node3D
var _cmd_stick_l_piv: Node3D
var _cmd_sticks_root: Node3D
var _grip_helm_l: Node3D
var _grip_stick_r: Node3D
var _grip_f1_desk_l: Node3D
var _grip_f1_desk_r: Node3D
var _grip_f1_roller_l: Node3D
var _grip_f1_stick_r: Node3D
var _grip_f1_lever_r: Node3D
var _grip_red_sw_l: Node3D
var _lever_grip_active := false
var _license_led_mat: StandardMaterial3D
var _swp_btn_nodes: Array[Node3D] = []
var _swp_btn_base_y: Array[float] = []
var _swp_btn_press: Array[float] = [0.0, 0.0, 0.0]
var _swp_btn_mats: Array[StandardMaterial3D] = []
var _swp_toggle_pivs: Array[Node3D] = []
var _swp_green_led_mat: StandardMaterial3D

# Live 10Hz SubViewport `D.B.D.S.` Sloped Desk Display (`crwl_10s.jpg`) + Glitch-Ready Shaders!
var _dbds_vp: SubViewport
var _dbds_canvas: _DbdsTacticalCanvas
var _dbds_mount: Node3D
var _form2_desk_fascia: Node3D
var _combat_focus_dark := false
var _dbds_sh_mat: ShaderMaterial
var _dbds_accum := 0.0
var _dbds_dirty := true
var _dbds_pending_disable := false
var _dbds_last_sig := ""
var _dbds_headline := ""
var _dbds_subline := ""
var _crt_sh_mats: Array[ShaderMaterial] = []
var _activation_flash_t := 0.0

var _lights_root: Node3D
var _alert_lights: Array[OmniLight3D] = []
var _red_lamp_mats: Array[StandardMaterial3D] = []
var _red_switch_node: Node3D
var _red_switch_base_y := 0.0
var _red_switch_mat: StandardMaterial3D
var _red_toggle_piv: Node3D
var _red_toggle_anim := 0.0
var _switch_reach_timer := 0.0
var _switch_reach_01 := 0.0
var _switch_reach_right := false
var _switch_target_node: Node3D = null

var _cockpit_emit_mats: Array[Dictionary] = []
var _cockpit_base_mats: Array[Dictionary] = []
var _blackout_tint: MeshInstance3D
var _blackout_tint_mat: StandardMaterial3D
var _last_emit_key := ""
var _cur_m_ceil := 0.46
var _cur_m_frieze := 0.42
var _cur_m_rooms := 0.82
var _cur_m_cons := 0.80
var _cur_m_led := 0.90
var _cur_alb_tint := Color(0.84, 0.86, 0.82, 1.0)
var _cur_frieze_warm := 0.0
var _cur_dark_sil := 0.0
var _cur_blackout_alpha := 0.0
var _cur_blackout_col := Color(0.010, 0.018, 0.048, 1.0)
var _cur_l_main_col := Color(0.92, 0.96, 0.94)
var _cur_l_rim_col := Color(0.86, 0.95, 0.94)
var _cur_l_spot_col := Color(0.95, 0.98, 0.96)
var _light_settled := false
var _pilot_neck_idx := -2
var _pilot_head_hidden_cached := -1
var _last_crt_sig := ""
var _last_alert_steady := -1
var _force_instant_light := false
var _walk_colliders: Array[StaticBody3D] = []
var _dais_colliders: Array[StaticBody3D] = []
var _team_station_colliders: Array[StaticBody3D] = []
var _form1_colliders: Array[StaticBody3D] = []
var _airlock_barrier: StaticBody3D
var _airlock_col_shape: CollisionShape3D
var _time := 0.0
var _last_step_frame := -1

# Multi-Body 12,600-Ton 6-DOF Combat Physics Engine (Zero-GC Pools!)
var bridge_shake_mode: int = 0 # 0 = PHIM (1.0x), 1 = VỪA (0.60x), 2 = TẮT (0.0x)
var bridge_shake_scale: float = 1.0
var user_fov_offset: float = 0.0
var _quake_pos := Vector3.ZERO
var _quake_vel := Vector3.ZERO
var _quake_rot_deg := Vector3.ZERO
var _quake_rot_vel := Vector3.ZERO
var _pilot_jolt_rot := Vector3.ZERO
var _pilot_jolt_vel := Vector3.ZERO
var _seat_heave := 0.0
var _seat_vel := 0.0
var _fov_kick := 0.0
var _fov_vel := 0.0
var _loco_pos := Vector3.ZERO
var _loco_rot_deg := Vector3.ZERO
var _loco_stick_deg := 0.0
var _loco_steer_deg := 0.0
var _power_flicker_t := 0.0
var _damage_glitch := 0.0
var _spark_light: OmniLight3D

# Armored Bridge Panoramic Windshield FX (`SH_WINDSHIELD_FX` — 0 idle GPU cost!)
var _ws_fx_mesh: MeshInstance3D
var _ws_fx_mat: ShaderMaterial
var _ws_crack := 0.0
var _ws_ripple := 0.0
var _ws_arc := 0.0
var _ws_streak := 0.0
var _ws_impact_uv := Vector2(0.32, 0.44)
var _ws_arc_col := Color(0.28, 0.88, 1.0)

# Zero-GC Pre-Allocated Pyrotechnic & Debris Pools (28 Sparks, 10 Smoke, 24 Debris, 6 Electric Arcs!)
var _sparks: Array[Dictionary] = []
var _mesh_cspark: BoxMesh
var _mat_cspark: ShaderMaterial
var _mat_cspark_guard: ShaderMaterial
var _smoke_puffs: Array[Dictionary] = []
var _mesh_smoke: QuadMesh
var _debris: Array[Dictionary] = []
var _mesh_debris: BoxMesh
var _mat_debris: StandardMaterial3D
var _arc_bolts: Array[Dictionary] = []
var _mesh_arc: QuadMesh
var _qa_freeze_sparks := false

# Live Telemetry Cache & Diagnostics
var _tel_hp := 12600.0
var _tel_max_hp := 12600.0
var _tel_volcanic := 100.0
var _tel_speed := 0.0
var _tel_gforce := 1.0
var _tel_boss_dist := -1.0
var _tel_action := "TRỰC CHIẾN CHỈ HUY"
var last_hand_err_l_mm := 0.0
var last_hand_err_r_mm := 0.0
var last_seat_drop_mm := 0.0
var active_spark_count := 0
var active_smoke_count := 0
var active_debris_count := 0
var active_arc_count := 0


# =============================================================================
# 1. 4-PASS ANALYTIC 2-BONE IK FOR SEATED DEKAMASTER #100 & DEKARED #01
# =============================================================================
class _BridgeFullBodyIKModifier extends SkeletonModifier3D:
	var owner_bridge: UniversalWalkableBridge
	var ik_weight := 1.0
	var steer_rad := 0.0
	var throttle_in := 0.0
	var switch_reach_01 := 0.0
	var switch_reach_right := false
	var switch_target_node: Node3D = null
	var jolt_rot := Vector3.ZERO

	var b_spine2 := -1; var b_chest := -1; var b_head := -1
	var b_lu := -1; var b_ll := -1; var b_lh := -1
	var b_ru := -1; var b_rl := -1; var b_rh := -1
	var l_fingers: Array[int] = []
	var r_fingers: Array[int] = []
	var b_l_idx: Array[int] = []

	func bind_bones(sk: Skeleton3D) -> void:
		if sk == null:
			return
		b_spine2 = sk.find_bone("spine_02")
		b_chest = sk.find_bone("chest")
		b_head = sk.find_bone("head")
		b_lu = sk.find_bone("L_arm_upper"); b_ll = sk.find_bone("L_arm_lower"); b_lh = sk.find_bone("L_hand")
		b_ru = sk.find_bone("R_arm_upper"); b_rl = sk.find_bone("R_arm_lower"); b_rh = sk.find_bone("R_hand")
		l_fingers.clear(); r_fingers.clear(); b_l_idx.clear()
		for grp in ["index", "middle", "ring", "pinky"]:
			for seg in ["01", "02", "03"]:
				var li := sk.find_bone("L_%s_%s" % [grp, seg])
				var ri := sk.find_bone("R_%s_%s" % [grp, seg])
				if li >= 0:
					l_fingers.append(li)
					if grp == "index":
						b_l_idx.append(li)
				if ri >= 0:
					r_fingers.append(ri)

	func _solve_2bone_arm(sk: Skeleton3D, idx_u: int, idx_l: int, idx_h: int, target_sk: Vector3, pole_sk: Vector3, is_left: bool, grip_w: float, hand_offset_len: float = 0.052) -> float:
		if idx_u < 0 or idx_l < 0 or idx_h < 0 or grip_w <= 0.005:
			return 0.0
		var gp_u := sk.get_bone_global_pose(idx_u)
		var gp_l := sk.get_bone_global_pose(idx_l)
		var gp_h := sk.get_bone_global_pose(idx_h)
		var p_a := gp_u.origin; var p_b := gp_l.origin; var p_c := gp_h.origin
		var L1 := p_a.distance_to(p_b)
		var L2 := p_b.distance_to(p_c)
		if L1 < 0.05 or L2 < 0.05:
			return 0.0

		var pv := pole_sk - p_a
		var p_b_new := p_b; var p_c_new := p_c
		var new_l := Vector3(0.0, 0.0, -1.0)
		var est_dir := (target_sk - p_a).normalized() if (target_sk - p_a).length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
		for _it in 4:
			var wrist_tgt := target_sk - est_dir * hand_offset_len
			var v_ac := wrist_tgt - p_a
			var d := clampf(v_ac.length(), absf(L1 - L2) + 0.015, (L1 + L2) * 0.994)
			var dir := v_ac.normalized()
			var cos_a := clampf((L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d), -1.0, 1.0)
			var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
			var bend := pv - dir * pv.dot(dir)
			bend = bend.normalized() if bend.length_squared() > 0.0001 else Vector3(-1.0 if is_left else 1.0, -0.6, 0.3).normalized()
			p_b_new = p_a + dir * (L1 * cos_a) + bend * (L1 * sin_a)
			p_c_new = p_a + dir * d
			new_l = (p_c_new - p_b_new).normalized()
			est_dir = new_l

		var old_u := (p_b - p_a).normalized()
		var new_u := (p_b_new - p_a).normalized()
		var rot_u := Basis(Quaternion(old_u, new_u))
		var new_bu := (rot_u * gp_u.basis).orthonormalized()
		var gp_l_after_u_b := (rot_u * gp_l.basis).orthonormalized()
		var p_c_after_u := p_b_new + rot_u * (p_c - p_b)
		var old_l := (p_c_after_u - p_b_new).normalized()
		var rot_l := Basis(Quaternion(old_l, new_l))
		var new_bl := (rot_l * gp_l_after_u_b).orthonormalized()
		var hand_b_follow := (rot_l * rot_u * gp_h.basis).orthonormalized()
		var palm_roll := Basis(new_l, deg_to_rad(-28.0 if not is_left else 28.0))
		if not owner_bridge.is_using_battle_form2() and owner_bridge._crawler_console_frac < 0.05 and not owner_bridge._lever_grip_active and switch_reach_01 < 0.05 and (l_fingers.size() > 0 or r_fingers.size() > 0):
			# Pronate palms cleanly flat-downward onto the Form 1A HQ console desk (zero edge-on floating!)
			palm_roll = Basis(new_l, deg_to_rad(-65.0 if not is_left else +65.0))
		var new_bh := (palm_roll * hand_b_follow).orthonormalized()

		sk.set_bone_global_pose(idx_u, Transform3D(gp_u.basis.orthonormalized().slerp(new_bu, grip_w), p_a))
		sk.set_bone_global_pose(idx_l, Transform3D(gp_l.basis.orthonormalized().slerp(new_bl, grip_w), p_b.lerp(p_b_new, grip_w)))
		sk.set_bone_global_pose(idx_h, Transform3D(gp_h.basis.orthonormalized().slerp(new_bh, grip_w), p_c.lerp(p_c_new, grip_w)))
		return (p_c.lerp(p_c_new, grip_w) + new_l * hand_offset_len).distance_to(target_sk) * 1000.0

	func _process_modification_with_delta(_delta: float) -> void:
		if owner_bridge == null or not owner_bridge.seated_mode:
			return
		var sk := get_skeleton()
		if sk == null:
			return
		var is_f1_hq_desk_pose := (not owner_bridge.is_using_battle_form2() and owner_bridge._crawler_console_frac < 0.05 and not owner_bridge._lever_grip_active and switch_reach_01 < 0.05 and (l_fingers.size() > 0 or r_fingers.size() > 0))
		var hq_lean := 1.0 if is_f1_hq_desk_pose else 0.0
		var lever_lean := 1.0 if owner_bridge._lever_grip_active else 0.0
		if b_spine2 >= 0 and (jolt_rot.length_squared() > 0.00001 or lever_lean > 0.01 or hq_lean > 0.01):
			var sp2_add := jolt_rot * 0.45 + Vector3(deg_to_rad(12.0) * lever_lean + deg_to_rad(2.5) * hq_lean, 0.0, 0.0)
			sk.set_bone_pose_rotation(b_spine2, sk.get_bone_pose_rotation(b_spine2) * Quaternion.from_euler(sp2_add))
		if b_chest >= 0:
			var lp := clampf(-throttle_in * 0.045 + jolt_rot.x * 0.60 + deg_to_rad(14.0) * lever_lean + deg_to_rad(4.0) * hq_lean, -0.22, 0.38)
			var ly := clampf(steer_rad * 0.08 + jolt_rot.y * 0.50 - deg_to_rad(6.0) * lever_lean, -0.22, 0.22)
			var lr := clampf(-steer_rad * 0.10 + jolt_rot.z * 0.65, -0.24, 0.24)
			sk.set_bone_pose_rotation(b_chest, sk.get_bone_pose_rotation(b_chest) * Quaternion.from_euler(Vector3(lp, ly, lr)))
		if b_head >= 0:
			var gx := clampf(switch_reach_01 * 0.14 + jolt_rot.x * 0.80 - deg_to_rad(15.0) * hq_lean, -0.35, 0.30)
			var gy := clampf(steer_rad * 0.22 + switch_reach_01 * 0.18 + jolt_rot.y * 0.75, -0.40, 0.40)
			var gz := clampf(-steer_rad * 0.06 + jolt_rot.z * 0.85, -0.28, 0.28)
			sk.set_bone_pose_rotation(b_head, sk.get_bone_pose_rotation(b_head) * Quaternion.from_euler(Vector3(gx, gy, gz)))

		var w := clampf(ik_weight, 0.0, 1.0)
		if w <= 0.01 or owner_bridge._grip_helm_l == null or owner_bridge._grip_stick_r == null:
			return
		var inv_sk := sk.global_transform.affine_inverse()
		var tgt_l_w := owner_bridge._grip_helm_l.global_position
		var tgt_r_w := owner_bridge._grip_stick_r.global_position
		if not owner_bridge.is_using_battle_form2():
			# Form 1A HQ (frac=0): composed desk-edge rest (ZERO floating handlebar arms!)
			# Form 1A Crawler (frac=1): smooth blend to chrome roller throttle (L) & organic HOTAS cobra grip (R)!
			if owner_bridge._grip_f1_desk_l != null and owner_bridge._grip_f1_desk_r != null:
				tgt_l_w = owner_bridge._grip_f1_desk_l.global_position
				tgt_r_w = owner_bridge._grip_f1_desk_r.global_position
			if owner_bridge._crawler_console_frac > 0.01 and owner_bridge._grip_f1_roller_l != null and owner_bridge._grip_f1_stick_r != null:
				var f1_w := smoothstep(0.0, 1.0, owner_bridge._crawler_console_frac)
				tgt_l_w = tgt_l_w.lerp(owner_bridge._grip_f1_roller_l.global_position, f1_w)
				tgt_r_w = tgt_r_w.lerp(owner_bridge._grip_f1_stick_r.global_position, f1_w)
		if owner_bridge._lever_grip_active and owner_bridge._grip_f1_lever_r != null and is_instance_valid(owner_bridge._grip_f1_lever_r):
			tgt_r_w = owner_bridge._grip_f1_lever_r.global_position
		if switch_reach_01 > 0.01 and switch_target_node != null and is_instance_valid(switch_target_node):
			if switch_reach_right:
				tgt_r_w = tgt_r_w.lerp(switch_target_node.global_position + Vector3(0.0, 0.024, 0.0), clampf(switch_reach_01, 0.0, 1.0))
			else:
				tgt_l_w = tgt_l_w.lerp(switch_target_node.global_position + Vector3(0.0, 0.024, 0.0), clampf(switch_reach_01, 0.0, 1.0))
		var sh_l := sk.get_bone_global_pose(b_lu).origin
		var sh_r := sk.get_bone_global_pose(b_ru).origin
		var pole_l := sh_l + Vector3(+0.34, -0.40, -0.22)
		var pole_r := sh_r + (Vector3(-0.36, -0.44, -0.08) if owner_bridge._lever_grip_active else Vector3(-0.34, -0.40, -0.22))
		var is_f1_hq_desk := (not owner_bridge.is_using_battle_form2() and owner_bridge._crawler_console_frac < 0.05 and not owner_bridge._lever_grip_active and switch_reach_01 < 0.05)
		var hand_off_l := 0.062 if (is_f1_hq_desk and l_fingers.size() > 0) else 0.052
		var hand_off_r := 0.062 if (is_f1_hq_desk and r_fingers.size() > 0) else 0.052
		owner_bridge.last_hand_err_l_mm = _solve_2bone_arm(sk, b_lu, b_ll, b_lh, inv_sk * tgt_l_w, pole_l, true, w, hand_off_l)
		owner_bridge.last_hand_err_r_mm = _solve_2bone_arm(sk, b_ru, b_rl, b_rh, inv_sk * tgt_r_w, pole_r, false, w, hand_off_r)

		# Verified inward curl signs on 54-bone DekaMaster rig: L_index=-Z inward, R_index=+Z inward!
		# Keep desk-rest fingers only gently relaxed (Pilot_Operate already bakes 18/22/14 deg natural curl).
		var curl_l := -deg_to_rad(2.0 if is_f1_hq_desk else 5.0) * (1.0 - switch_reach_01) * w
		var curl_r := +deg_to_rad(2.0 if is_f1_hq_desk else 5.0) * w
		for fi in l_fingers:
			var ang := (+deg_to_rad(18.0) * switch_reach_01) if (b_l_idx.has(fi) and switch_reach_01 > 0.25) else curl_l
			sk.set_bone_pose_rotation(fi, sk.get_bone_pose_rotation(fi) * Quaternion.from_euler(Vector3(0.0, 0.0, ang)))
		for fi in r_fingers:
			sk.set_bone_pose_rotation(fi, sk.get_bone_pose_rotation(fi) * Quaternion.from_euler(Vector3(0.0, 0.0, curl_r)))


# =============================================================================
# 2. LIVE 10HZ SUBVIEWPORT `D.B.D.S.` TACTICAL DESK SCREEN (`crwl_10s.jpg`)
# =============================================================================
class _DbdsTacticalCanvas extends Control:
	var form_idx := 2
	var hp := 12600.0
	var max_hp := 12600.0
	var volcanic := 100.0
	var speed_kmh := 0.0
	var g_force := 1.0
	var boss_dist := -1.0
	var red_on := false
	var headline := ""
	var subline := ""
	var action_txt := "TRỰC CHIẾN CHỈ HUY"
	var t_anim := 0.0

	func _draw() -> void:
		var W := size.x; var H := size.y
		var fnt := GlbLoaderUtil.get_font(true)
		var bg := Color(0.14, 0.025, 0.035) if red_on else Color(0.018, 0.068, 0.135)
		var acc := Color(1.0, 0.26, 0.20) if red_on else Color(0.28, 0.90, 1.0)
		draw_rect(Rect2(0, 0, W, H), bg)
		draw_rect(Rect2(4, 4, W - 8, H - 8), acc, false, 4.0)

		# Bold High-Contrast Header Bar (`crwl_10s.jpg` 1P readable!)
		draw_rect(Rect2(10, 10, W - 20, 44), Color(0.28, 0.04, 0.06) if red_on else Color(0.05, 0.18, 0.34))
		var title := headline if headline != "" else ("D.B.D.S.  //  RED ALERT" if red_on else "D.B.D.S.  //  DEKABASE")
		draw_string(fnt, Vector2(20, 41), title.left(26), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.90, 0.30))
		var st_c := (Color(1.0, 0.16, 0.16) if (int(t_anim * 7.0) % 2 == 0) else Color(0.55, 0.08, 0.10)) if red_on else Color(0.12, 0.48, 0.64)
		draw_rect(Rect2(W - 146, 15, 130, 34), st_c)
		draw_string(fnt, Vector2(W - 134, 39), "ALERT ON" if red_on else "SYSTEM OK", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1))

		# Center Iconic `crwl_10s.jpg` Bold Cobalt-Blue Triangular `D.B.D.S.` Shield + 6-Spoke Star Reactor Core!
		var sy_sc := H / 256.0
		var cx := W * 0.50; var cy := H * 0.56
		var tri_pts := PackedVector2Array([
			Vector2(cx - 28.0, cy - 68.0 * sy_sc), Vector2(cx + 28.0, cy - 68.0 * sy_sc),
			Vector2(cx + 96.0, cy + 54.0 * sy_sc), Vector2(cx + 80.0, cy + 72.0 * sy_sc),
			Vector2(cx - 80.0, cy + 72.0 * sy_sc), Vector2(cx - 96.0, cy + 54.0 * sy_sc),
		])
		draw_colored_polygon(tri_pts, Color(0.32, 0.04, 0.06, 0.90) if red_on else Color(0.05, 0.28, 0.60, 0.92))
		draw_polyline(tri_pts + PackedVector2Array([tri_pts[0]]), Color(0.62, 0.92, 1.0) if not red_on else Color(1.0, 0.42, 0.30), 4.0)
		var core_y := cy - 14.0 * sy_sc
		var hex_pts := PackedVector2Array()
		for k in 6:
			var a := deg_to_rad(-90.0 + float(k) * 60.0)
			hex_pts.append(Vector2(cx + cos(a) * 42.0, core_y + sin(a) * 42.0))
		draw_colored_polygon(hex_pts, Color(0.12, 0.48, 0.86, 0.90) if not red_on else Color(0.48, 0.08, 0.10, 0.90))
		draw_polyline(hex_pts + PackedVector2Array([hex_pts[0]]), Color(0.88, 0.98, 1.0), 3.0)
		for k in 6:
			var a := t_anim * 1.1 + float(k) * (TAU / 6.0)
			draw_line(Vector2(cx, core_y), Vector2(cx + cos(a) * 36.0, core_y + sin(a) * 36.0), Color(0.95, 0.99, 1.0, 0.92), 3.0)
		draw_circle(Vector2(cx, core_y), 10.5, Color(1.0, 0.90, 0.30) if volcanic >= 40.0 else Color(0.78, 0.96, 1.0))
		draw_string(fnt, Vector2(cx - 64, cy + 44 * sy_sc), "D.B.D.S.", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.98, 1.0, 1.0))
		var fm_txt: String = ["HQ 68M", "CRAWLER", "ROBO 88M"][clampi(form_idx, 0, 2)]
		draw_string(fnt, Vector2(cx - 56, cy + 66 * sy_sc), fm_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, acc)

		# Left Bold Telemetry Column (ARMOR + VOLCANIC)
		var hp_r := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		var col_h := H - 76.0
		draw_rect(Rect2(12, 62, 182, col_h), Color(0.035, 0.09, 0.17, 0.92))
		draw_rect(Rect2(12, 62, 182, col_h), acc, false, 2.5)
		draw_string(fnt, Vector2(22, 94), "ARMOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, acc)
		draw_string(fnt, Vector2(22, 128), "%d%%" % int(round(hp_r * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.32, 0.98, 0.62) if hp_r > 0.35 else Color(1.0, 0.26, 0.22))
		draw_rect(Rect2(22, 142, 162, 22), Color(0.02, 0.04, 0.08))
		draw_rect(Rect2(22, 142, 162.0 * hp_r, 22), Color(0.22, 0.94, 0.56) if hp_r > 0.35 else Color(1.0, 0.24, 0.20))

		var vr := clampf(volcanic / 100.0, 0.0, 1.0)
		draw_string(fnt, Vector2(22, 208), "VOLCANIC", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.86, 0.26))
		draw_string(fnt, Vector2(22, 240), "%d%%" % int(volcanic), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.62, 0.22))
		draw_rect(Rect2(22, 254, 162, 22), Color(0.02, 0.04, 0.08))
		draw_rect(Rect2(22, 254, 162.0 * vr, 22), Color(1.0, 0.40, 0.16) if volcanic >= 40.0 else Color(0.95, 0.72, 0.18))
		draw_string(fnt, Vector2(22, 324), "MAG-LOCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.76, 0.92, 1.0))
		draw_string(fnt, Vector2(22, 356), "LICENSE OK", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.38, 1.0, 0.68))
		if subline != "":
			draw_string(fnt, Vector2(22, H - 24), subline.left(14), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.90, 0.42))

		# Right Bold Telemetry Column (SPEED + G-FORCE + 5-RANGER SYNC LEDs)
		draw_rect(Rect2(W - 194, 62, 182, col_h), Color(0.035, 0.09, 0.17, 0.92))
		draw_rect(Rect2(W - 194, 62, 182, col_h), acc, false, 2.5)
		draw_string(fnt, Vector2(W - 182, 94), "SPEED", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, acc)
		draw_string(fnt, Vector2(W - 182, 132), "%d KM/H" % int(speed_kmh), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.40, 0.96, 1.0))
		draw_string(fnt, Vector2(W - 182, 184), "G-LOAD", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.76, 0.92, 1.0))
		draw_string(fnt, Vector2(W - 182, 220), "%.1f G" % g_force, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.78, 0.24) if g_force > 1.6 else Color(0.50, 0.98, 0.82))
		var btxt := "BOSS %dm" % int(boss_dist) if boss_dist > 0.0 else "SECTOR OK"
		draw_string(fnt, Vector2(W - 182, 274), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.42, 0.28) if boss_dist > 0.0 else Color(0.42, 0.98, 0.64))
		draw_string(fnt, Vector2(W - 182, H - 86), "SQUAD 1-5", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.84, 0.94, 1.0))
		# Signature `crwl_10s.jpg` 5-Dekaranger Color LED Cluster (Red · Blue · Green · Yellow · Pink)!
		var r_cols := [Color(0.98, 0.16, 0.16), Color(0.16, 0.56, 1.0), Color(0.18, 0.92, 0.38), Color(1.0, 0.86, 0.16), Color(1.0, 0.36, 0.72)]
		for ri in 5:
			var rx := W - 170.0 + float(ri) * 33.0
			var ry := H - 46.0
			var pulse_on := (volcanic >= float(ri + 1) * 18.0) or (int(t_anim * 5.0 + float(ri)) % 2 == 0)
			draw_circle(Vector2(rx, ry), 12.5, Color(0.06, 0.10, 0.16))
			draw_circle(Vector2(rx, ry), 9.5, r_cols[ri] if pulse_on else r_cols[ri].darkened(0.55))


static func b2l(bx: float, by: float, bz: float) -> Vector3:
	return Vector3(-bx, bz, by)


func _ready() -> void:
	name = "UniversalWalkableBridge"
	_build_cockpit_shell()
	_build_chair_sword_dock()
	_build_film_activation_props()
	_build_seated_pilot()
	_build_lights()
	_build_pyrotechnic_pools()
	_build_cameras()
	_build_walk_colliders()
	_build_bridge_occluders()
	GlbLoaderUtil.disable_gi_recursive(self)
	set_bridge_state(false, false, 0)


func _build_cockpit_shell() -> void:
	# 1. FORM 2 — Toei DekaBase Robo Battle Cockpit (6-Station 2B <-> Solo Bare Deck 2A!)
	cockpit_inst = GlbLoaderUtil.load_glb_scene(GLB_COCKPIT, true)
	if cockpit_inst != null:
		cockpit_inst.name = "Cockpit_Form2_RoboBattle"
		add_child(cockpit_inst)
		rolling_door = cockpit_inst.find_child("SM_Cockpit_RollingDoor", true, false) as Node3D
		rear_pedestals_node = cockpit_inst.find_child("SM_Cockpit_RearPedestals", true, false) as Node3D
		wing_consoles_node = cockpit_inst.find_child("SM_Cockpit_WingConsoles", true, false) as Node3D
		_hide_cockpit_glass(cockpit_inst)
		GlbLoaderUtil.merge_static_meshes_by_material(cockpit_inst, PackedStringArray([
			"SM_Cockpit_RollingDoor", "SM_Cockpit_RearPedestals", "SM_Cockpit_WingConsoles",
			"SM_Cockpit_OverheadCRTs", "SM_Cockpit_LaunchStick",
			"SM_Cockpit_SWP_Btn_0", "SM_Cockpit_SWP_Btn_1", "SM_Cockpit_SWP_Btn_2",
			"SM_Cockpit_SWP_Toggle_0", "SM_Cockpit_SWP_Toggle_1", "SM_Cockpit_SWP_Toggle_2",
			"SM_Cockpit_RedAlert_Btn", "SM_Cockpit_RedAlert_Toggle",
		]))
		_f2_launch_stick = cockpit_inst.find_child("SM_Cockpit_LaunchStick", true, false) as Node3D
		_f2_swp_btns.clear(); _f2_swp_btn_y0.clear(); _f2_swp_togs.clear()
		for bi in 3:
			var bn := cockpit_inst.find_child("SM_Cockpit_SWP_Btn_%d" % bi, true, false) as Node3D
			var tn := cockpit_inst.find_child("SM_Cockpit_SWP_Toggle_%d" % bi, true, false) as Node3D
			_f2_swp_btns.append(bn)
			_f2_swp_btn_y0.append(bn.position.y if bn != null else 0.0)
			_f2_swp_togs.append(tn)
		_f2_alert_btn = cockpit_inst.find_child("SM_Cockpit_RedAlert_Btn", true, false) as Node3D
		_f2_alert_btn_y0 = _f2_alert_btn.position.y if _f2_alert_btn != null else 0.0
		_f2_alert_tog = cockpit_inst.find_child("SM_Cockpit_RedAlert_Toggle", true, false) as Node3D
		for cm in GlbLoaderUtil.find_all_meshes(cockpit_inst):
			# Enable real-time contact shadows from our overhead studio SpotLight3D (only active when inside Bridge -> 0ms in 3P!)
			var no_sh := cm.name.find("ViewportGlass") >= 0 or cm.name.find("HUD_Reticle") >= 0 or cm.name.find("OverheadCRTs") >= 0 or cm.name.find("SWP_Btn") >= 0 or cm.name.find("SWP_Toggle") >= 0 or cm.name.find("RedAlert_") >= 0
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if no_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Collapse all static multi-material cockpit shell surfaces into 1 position-only SHADOWS_ONLY draw call (-60+ SpotLight + Sun shadow draws, 100% pixel-identical shadows!)
		GlbLoaderUtil.build_merged_shadow_proxy(cockpit_inst, [
			"SM_Cockpit_RollingDoor", "SM_Cockpit_RearPedestals", "SM_Cockpit_WingConsoles",
			"SM_Cockpit_OverheadCRTs", "SM_Cockpit_LaunchStick",
			"SM_Cockpit_SWP_Btn_0", "SM_Cockpit_SWP_Btn_1", "SM_Cockpit_SWP_Btn_2",
			"SM_Cockpit_SWP_Toggle_0", "SM_Cockpit_SWP_Toggle_1", "SM_Cockpit_SWP_Toggle_2",
			"SM_Cockpit_RedAlert_Btn", "SM_Cockpit_RedAlert_Toggle",
		])
		_collect_cockpit_emissives(cockpit_inst)
		GlbLoaderUtil.apply_visibility_range(cockpit_inst, 0.0, 42.0)

	# 2. FORM 1A — Authentic Toei Japanese DekaRoom HQ & Retractable D.B.D.S. Crawler Command Bridge (`tn_01`, `ep49_34s`, `crwl_80s`!)
	cockpit_form1_inst = GlbLoaderUtil.load_glb_scene(GLB_COCKPIT_FORM1, true)
	if cockpit_form1_inst != null:
		cockpit_form1_inst.name = "Cockpit_Form1A_DekaRoomHQ"
		add_child(cockpit_form1_inst)
		_hide_cockpit_glass(cockpit_form1_inst)
		form1_door = cockpit_form1_inst.find_child("SM_Form1_RollingDoor", true, false) as Node3D
		form1_crawler_console = cockpit_form1_inst.find_child("SM_Form1_CrawlerConsole", true, false) as Node3D
		form1_dbds_screen = cockpit_form1_inst.find_child("SM_Form1_DBDS_Screen", true, false) as MeshInstance3D
		crawler_roller = cockpit_form1_inst.find_child("SM_Form1_CrawlerRoller", true, false) as Node3D
		crawler_stick = cockpit_form1_inst.find_child("SM_Form1_CrawlerStick", true, false) as Node3D
		GlbLoaderUtil.merge_static_meshes_by_material(cockpit_form1_inst, PackedStringArray([
			"SM_Form1_RollingDoor", "SM_Form1_CaptainChair",
			"SM_Form1_CrawlerConsole", "SM_Form1_DBDS_Screen",
			"SM_Form1_CrawlerRoller", "SM_Form1_CrawlerStick",
			"SM_Form1_LaunchStick",
			"SM_Form1_SWP_Btn_0", "SM_Form1_SWP_Btn_1", "SM_Form1_SWP_Btn_2",
			"SM_Form1_SWP_Toggle_0", "SM_Form1_SWP_Toggle_1", "SM_Form1_SWP_Toggle_2",
			"SM_Form1_RedAlert_Btn", "SM_Form1_RedAlert_Toggle",
		]))
		_f1_crawler_y0 = form1_crawler_console.position.y if form1_crawler_console != null else 0.0
		_f1_dbds_y0 = form1_dbds_screen.position.y if form1_dbds_screen != null else 0.0
		_f1_roller_y0 = crawler_roller.position.y if crawler_roller != null else 0.0
		_f1_stick_y0 = crawler_stick.position.y if crawler_stick != null else 0.0
		if form1_crawler_console != null:
			_grip_f1_roller_l = Node3D.new()
			_grip_f1_roller_l.name = "Grip_Form1_Roller_L"
			# Seated on pilot-side rear lip behind chrome roller (-Z glTF = toward pilot) so 48-seg chrome drum + all 7 yellow hex keys shine 100% unobstructed!
			_grip_f1_roller_l.position = (crawler_roller.position + Vector3(0.0, 0.012, -0.064)) if crawler_roller != null else Vector3(+0.522, 1.024, +0.742)
			form1_crawler_console.add_child(_grip_f1_roller_l)
		if crawler_stick != null:
			_grip_f1_stick_r = Node3D.new()
			_grip_f1_stick_r.name = "Grip_Form1_Stick_R"
			# Lower-mid ergonomic palm wrap cleanly BELOW cobra head & translucent chartreuse trigger fin (0 finger-through-fin clip!)
			_grip_f1_stick_r.position = Vector3(0.0, 0.072, -0.018)
			crawler_stick.add_child(_grip_f1_stick_r)
		# Composed Form 1A HQ flush-desk rest grip targets (hands clear beveled lip Z=-0.88, rest gently ON white console top Y~0.985-1.000!)
		_grip_f1_desk_l = Node3D.new(); _grip_f1_desk_l.name = "Grip_Form1_DeskRest_L"; _grip_f1_desk_l.position = Vector3(-0.30, 1.016, -0.895)
		add_child(_grip_f1_desk_l)
		_grip_f1_desk_r = Node3D.new(); _grip_f1_desk_r.name = "Grip_Form1_DeskRest_R"; _grip_f1_desk_r.position = Vector3(+0.30, 1.016, -0.895)
		add_child(_grip_f1_desk_r)
		_f1_launch_stick = cockpit_form1_inst.find_child("SM_Form1_LaunchStick", true, false) as Node3D
		if _f1_launch_stick != null:
			_grip_f1_lever_r = Node3D.new()
			_grip_f1_lever_r.name = "Grip_Form1_RedBallLever_R"
			_grip_f1_lever_r.position = Vector3(0.0, 0.145, 0.0)
			_f1_launch_stick.add_child(_grip_f1_lever_r)
		_f1_swp_btns.clear(); _f1_swp_btn_y0.clear(); _f1_swp_togs.clear()
		for bi in 3:
			var bn1 := cockpit_form1_inst.find_child("SM_Form1_SWP_Btn_%d" % bi, true, false) as Node3D
			var tn1 := cockpit_form1_inst.find_child("SM_Form1_SWP_Toggle_%d" % bi, true, false) as Node3D
			_f1_swp_btns.append(bn1)
			_f1_swp_btn_y0.append(bn1.position.y if bn1 != null else 0.0)
			_f1_swp_togs.append(tn1)
		_f1_alert_btn = cockpit_form1_inst.find_child("SM_Form1_RedAlert_Btn", true, false) as Node3D
		_f1_alert_btn_y0 = _f1_alert_btn.position.y if _f1_alert_btn != null else 0.0
		_f1_alert_tog = cockpit_form1_inst.find_child("SM_Form1_RedAlert_Toggle", true, false) as Node3D
		for cm1 in GlbLoaderUtil.find_all_meshes(cockpit_form1_inst):
			var no_sh1 := cm1.name.find("ViewportGlass") >= 0 or cm1.name.find("DBDS_Screen") >= 0 or cm1.name.find("SWP_Btn") >= 0 or cm1.name.find("SWP_Toggle") >= 0 or cm1.name.find("RedAlert_") >= 0
			cm1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if no_sh1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Collapse all static multi-material Form 1A cockpit shell surfaces into 1 position-only SHADOWS_ONLY draw call (-80+ SpotLight + Sun shadow draws, 100% pixel-identical shadows!)
		GlbLoaderUtil.build_merged_shadow_proxy(cockpit_form1_inst, [
			"SM_Form1_RollingDoor", "SM_Form1_CaptainChair",
			"SM_Form1_CrawlerConsole", "SM_Form1_DBDS_Screen",
			"SM_Form1_CrawlerRoller", "SM_Form1_CrawlerStick",
			"SM_Form1_LaunchStick",
			"SM_Form1_SWP_Btn_0", "SM_Form1_SWP_Btn_1", "SM_Form1_SWP_Btn_2",
			"SM_Form1_SWP_Toggle_0", "SM_Form1_SWP_Toggle_1", "SM_Form1_SWP_Toggle_2",
			"SM_Form1_RedAlert_Btn", "SM_Form1_RedAlert_Toggle",
		])
		_collect_cockpit_emissives(cockpit_form1_inst)
		GlbLoaderUtil.apply_visibility_range(cockpit_form1_inst, 0.0, 42.0)

	_blackout_tint = MeshInstance3D.new()
	var bt_q := QuadMesh.new(); bt_q.size = Vector2(7.0, 3.0)
	_blackout_tint.mesh = bt_q
	_blackout_tint.position = b2l(0.0, -3.05, 1.62)
	_blackout_tint_mat = StandardMaterial3D.new()
	_blackout_tint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blackout_tint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blackout_tint_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_blackout_tint_mat.albedo_color = Color(0.012, 0.038, 0.12, 0.86)
	_blackout_tint.material_override = _blackout_tint_mat
	_blackout_tint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blackout_tint.visible = false
	add_child(_blackout_tint)

	# Solid 12-tri SHADOWS_ONLY Roof Sun-Cap above cockpit ceiling: 100% eliminates diagonal outdoor sun-shadow stripes across windshield header!
	var sun_cap := MeshInstance3D.new()
	sun_cap.name = "Bridge_RoofSunCap"
	var sc_b := BoxMesh.new(); sc_b.size = Vector3(7.90, 0.18, 7.10)
	sun_cap.mesh = sc_b
	sun_cap.position = b2l(0.0, 0.0, 3.38)
	sun_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	sun_cap.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(sun_cap)

	# Subtle Form 1A Armored Command Windshield Tinted Glass Pane (unshaded cool-cyan film tint -> ZERO white omni reflection orbs in daytime sky!)
	_f1_canopy_glass_pane = MeshInstance3D.new()
	_f1_canopy_glass_pane.name = "Form1A_ArmoredWindshieldGlass"
	var fg_q := QuadMesh.new(); fg_q.size = Vector2(4.74, 1.74)
	_f1_canopy_glass_pane.mesh = fg_q
	_f1_canopy_glass_pane.position = b2l(0.0, -3.22, 1.87)
	var fg_m := StandardMaterial3D.new()
	fg_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fg_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fg_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	fg_m.albedo_color = Color(0.18, 0.36, 0.56, 0.055)
	_f1_canopy_glass_pane.material_override = fg_m
	_f1_canopy_glass_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_f1_canopy_glass_pane.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_f1_canopy_glass_pane)


func _classify_emissive_role(mat_name: String) -> String:
	var ln := mat_name.to_lower()
	if ln.find("circuitglow") >= 0 or ln.find("circuit") >= 0:
		return "circuit_frieze"
	if ln.find("screens_room") >= 0 or ln.find("rearstatusbar") >= 0 or ln.find("hexwindow") >= 0 or ln.find("dbds") >= 0 or ln.find("overheadcrt") >= 0 or ln.find("sideradar") >= 0:
		return "room_screens"
	if ln.find("opt_led") >= 0 or ln.find("led_ceil") >= 0:
		return "ceiling_led"
	if ln.find("opt_emerald") >= 0 or ln.find("opt_amber") >= 0 or ln.find("opt_ruby") >= 0 or ln.find("led_scale") >= 0 or ln.find("amber_window") >= 0 or ln.find("license") >= 0:
		return "console_led"
	return "console_screens"


func _collect_cockpit_emissives(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.get_active_material(si)
				if sm is StandardMaterial3D:
					var st := sm as StandardMaterial3D
					var st_ln := st.resource_name.to_lower()
					var is_crest := st_ln.find("policecrest") >= 0
					if is_crest:
						# Matte brushed pewter crest: ZERO omni specular dot at x=50%, y=41% in Shots 1 & 6!
						st.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
						st.metallic_specular = 0.0
						st.clearcoat_enabled = false
						st.roughness = maxf(st.roughness, 0.72)
					elif st_ln.find("sideradar") >= 0 or st_ln.find("hexwindow") >= 0:
						# Anti-glare matte tactical screens: ZERO circular omni orb over PATROL UNITS 01-05!
						st.metallic_specular = 0.06
						st.clearcoat_enabled = false
						st.roughness = maxf(st.roughness, 0.50)
					if st.emission_enabled and st.emission_energy_multiplier > 0.05:
						var dup_seen := false
						for ex in _cockpit_emit_mats:
							if ex.get("mat") == st:
								dup_seen = true
								break
						if not dup_seen:
							_cockpit_emit_mats.append({
								"mat": st,
								"base": st.emission_energy_multiplier,
								"base_col": st.emission,
								"base_alb": st.albedo_color,
								"role": _classify_emissive_role(st.resource_name),
							})
					else:
						var b_dup := false
						for bex in _cockpit_base_mats:
							if bex.get("mat") == st:
								b_dup = true
								break
						if not b_dup:
							_cockpit_base_mats.append({
								"mat": st,
								"base_alb": st.albedo_color,
								"is_crest": is_crest,
							})
				elif sm is ShaderMaterial:
					var shm := sm as ShaderMaterial
					var em_v = shm.get_shader_parameter("emit_mult")
					if em_v != null and float(em_v) > 0.05:
						_cockpit_emit_mats.append({"smat": shm, "base": float(em_v), "role": "room_screens"})
	for c in node.get_children():
		_collect_cockpit_emissives(c)


func _hide_pilot_sword(node: Node) -> void:
	if node is MeshInstance3D and (node.name.find("DSword") >= 0 or node.name.find("Sword") >= 0 or node.name.find("DMagnum") >= 0 or node.name.find("SPLicense") >= 0):
		(node as MeshInstance3D).visible = false
	for c in node.get_children():
		_hide_pilot_sword(c)


func _hide_cockpit_glass(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name.find("ViewportGlass") >= 0 or mi.name.find("Glass") >= 0 or mi.name.find("HUD_Reticle") >= 0:
			mi.visible = false
	for c in node.get_children():
		_hide_cockpit_glass(c)


func _build_chair_sword_dock() -> void:
	var m_dock := StandardMaterial3D.new()
	m_dock.albedo_color = Color(0.22, 0.25, 0.30); m_dock.metallic = 0.88; m_dock.roughness = 0.26
	var parts: Array = []
	for item in [
		[Vector3(0.36, 0.034, 0.044), b2l(+0.41, -0.02, 0.45), -10.0],
		[Vector3(0.36, 0.032, 0.040), b2l(+0.41, +0.02, 0.61), -12.0],
		[Vector3(0.034, 0.34, 0.034), b2l(+0.56, -0.01, 0.42), 0.0],
		[Vector3(0.085, 0.032, 0.085), b2l(+0.55, -0.11, 0.19), 0.0],
	]:
		var bm := BoxMesh.new(); bm.size = item[0]
		parts.append({"mesh": bm, "xf": Transform3D(Basis(Vector3.UP, deg_to_rad(float(item[2]))), item[1] as Vector3), "mat": m_dock})
	var dock := MeshInstance3D.new()
	dock.name = "SM_Chair_SwordDock_Unified"
	dock.mesh = GlbLoaderUtil.merge_primitives_by_material(parts)
	dock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dock.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(dock)


func set_pilot_role(role: String) -> void:
	var target_role := "dekared" if role == "dekared" else "dekamaster"
	if target_role == pilot_role and pilot_dm_inst != null:
		return
	pilot_role = target_role
	var was_vis := pilot_dm_inst.visible if (pilot_dm_inst != null and is_instance_valid(pilot_dm_inst)) else false
	if pilot_dm_inst != null and is_instance_valid(pilot_dm_inst):
		pilot_dm_inst.queue_free()
		pilot_dm_inst = null
	pilot_anim = null; pilot_skel = null; _ik_mod = null
	pilot_head_idx = -1; _pilot_neck_idx = -2; _pilot_head_hidden_cached = -1
	pilot_cur_clip = ""; _pilot_override_t = 0.0
	_build_seated_pilot()
	if pilot_dm_inst != null:
		pilot_dm_inst.visible = was_vis
	if pilot_anim != null:
		pilot_anim.active = was_vis


func _build_seated_pilot() -> void:
	var is_red := (pilot_role == "dekared")
	pilot_dm_inst = GlbLoaderUtil.load_glb_scene(GLB_DEKARED if is_red else GLB_DEKAMASTER, true)
	if pilot_dm_inst != null:
		pilot_dm_inst.name = "Seated_DekaRed_Pilot" if is_red else "Seated_DekaMaster_Pilot"
		pilot_dm_inst.position = Vector3(0.0, 0.02, -0.22)
		add_child(pilot_dm_inst)
		_hide_pilot_sword(pilot_dm_inst)
		GlbLoaderUtil.apply_visibility_range(pilot_dm_inst, 0.0, 42.0)
		pilot_anim = GlbLoaderUtil.find_animation_player(pilot_dm_inst)
		pilot_skel = GlbLoaderUtil.find_skeleton(pilot_dm_inst)
		if pilot_skel != null:
			pilot_head_idx = pilot_skel.find_bone("head")
			_ik_mod = _BridgeFullBodyIKModifier.new()
			_ik_mod.name = "BridgeFullBodyIK"
			_ik_mod.owner_bridge = self
			pilot_skel.add_child(_ik_mod)
			_ik_mod.bind_bones(pilot_skel)
		var pfx := "AN_DekaRed_" if is_red else "AN_DekaMaster_"
		pilot_clip_idle = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Idle")
		pilot_clip_oper = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Operate")
		pilot_clip_steer = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Steer_Drive")
		pilot_clip_launch = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Transform_Launch")
		pilot_clip_fire = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Fire_Volcanic")
		pilot_clip_brace = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Brace_Impact")
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_idle, true)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_oper, true)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_steer, true)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_launch, false)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_fire, true)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_brace, false)
		if pilot_clip_idle != &"":
			pilot_anim.play(pilot_clip_idle)
			pilot_cur_clip = str(pilot_clip_idle)
		pilot_anim.active = false


func _mk_mi(mesh: Mesh, pos: Vector3, mat: Material, parent: Node, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.position = pos; mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi


func _build_film_activation_props() -> void:
	## Detail #3 Film-Exact Macro Hardware Binding (ZERO duplicate procedural boxes!):
	##  - BOTH Form 2 (`dekabase_cockpit.glb`) AND Form 1A (`dekabase_cockpit_form1_hq.glb`) natively contain the
	##    museum-grade Blender-sculpted `tn_02` Red-Ball Lever (5-tier rubber boot), `ep49_110s` `SUPER MAGNETIC SYSTEM`
	##    (3 milky pushbuttons + 3 Red/White/Red bat paddles + emerald jewel), `rkyv_189s` octagonal silver `...LICENSE/IN`
	##    cradle w/ embossed docked SP License, and guarded Crimson Red-Alert `[B]` Switch + Chrome U-Guards!
	##  - Here we bind directly to those real GLB hero sub-meshes, add ONLY the ergonomic pilot-edge joysticks (`Z=-0.82`)
	##    + twin overhead domed ruby warning beacons + live 10Hz `crwl_10s.jpg` `D.B.D.S.` SubViewport display!
	var desk_center := b2l(0.0, -1.16, 1.03)
	var props := Node3D.new()
	props.name = "Film_Activation_Props"
	props.position = desk_center
	add_child(props)

	var m_chr := StandardMaterial3D.new(); m_chr.albedo_color = Color(0.86, 0.90, 0.94); m_chr.metallic = 0.92; m_chr.roughness = 0.14
	var m_gun := StandardMaterial3D.new(); m_gun.albedo_color = Color(0.16, 0.19, 0.24); m_gun.metallic = 0.72; m_gun.roughness = 0.32
	var m_blk := StandardMaterial3D.new(); m_blk.albedo_color = Color(0.06, 0.07, 0.09); m_blk.roughness = 0.48
	var m_crim := StandardMaterial3D.new(); m_crim.albedo_color = Color(0.86, 0.08, 0.09); m_crim.metallic = 0.22; m_crim.roughness = 0.24

	# Bind primary animation & QA pointers straight to Form 2's sculpted Blender hero nodes!
	_launch_stick_piv = _f2_launch_stick if _f2_launch_stick != null else Node3D.new()
	_swp_btn_nodes.clear(); _swp_btn_base_y.clear(); _swp_btn_mats.clear(); _swp_toggle_pivs.clear()
	for bi in 3:
		var bn: Node3D = _f2_swp_btns[bi] if bi < _f2_swp_btns.size() else null
		var tn: Node3D = _f2_swp_togs[bi] if bi < _f2_swp_togs.size() else null
		if bn != null:
			_swp_btn_nodes.append(bn)
			_swp_btn_base_y.append(_f2_swp_btn_y0[bi])
			var bmat := StandardMaterial3D.new()
			# Authentic `ep49_110s.jpg` warm milky-ivory translucent acrylic caps (NOT icy cyan neon!)
			bmat.albedo_color = Color(0.95, 0.94, 0.89); bmat.roughness = 0.22; bmat.metallic = 0.04
			bmat.clearcoat_enabled = true; bmat.clearcoat = 0.55; bmat.clearcoat_roughness = 0.14
			bmat.emission_enabled = true; bmat.emission = Color(1.0, 0.96, 0.86); bmat.emission_energy_multiplier = 0.22
			_swp_btn_mats.append(bmat)
			if bn is MeshInstance3D:
				(bn as MeshInstance3D).material_override = bmat
			if bi < _f1_swp_btns.size() and _f1_swp_btns[bi] is MeshInstance3D:
				(_f1_swp_btns[bi] as MeshInstance3D).material_override = bmat
		if tn != null:
			_swp_toggle_pivs.append(tn)

	_red_switch_node = _f2_alert_btn
	_red_switch_base_y = _f2_alert_btn_y0
	_red_toggle_piv = _f2_alert_tog
	if _red_switch_node != null:
		_red_switch_mat = StandardMaterial3D.new()
		_red_switch_mat.albedo_color = Color(0.92, 0.10, 0.08); _red_switch_mat.roughness = 0.14
		_red_switch_mat.emission_enabled = true; _red_switch_mat.emission = Color(1.0, 0.12, 0.08); _red_switch_mat.emission_energy_multiplier = 0.55
		if _red_switch_node is MeshInstance3D:
			(_red_switch_node as MeshInstance3D).material_override = _red_switch_mat
		if _f1_alert_btn is MeshInstance3D:
			(_f1_alert_btn as MeshInstance3D).material_override = _red_switch_mat
	_grip_red_sw_l = Node3D.new()
	_grip_red_sw_l.position = Vector3(+0.02, 0.055, -0.31) if _f2_alert_btn == null else (to_local(_f2_alert_btn.global_position) - desk_center + Vector3(0.0, 0.02, 0.0))
	props.add_child(_grip_red_sw_l)

	# Dual Wide-Spread Pilot-Edge Command Joysticks (Form 2 seated IK at X=±0.38 -> 76cm wide so red `100` chest stays 100% unobstructed; 0.517m reach -> <0.3mm IK for DekaMaster & DekaRed!)
	_cmd_sticks_root = Node3D.new()
	_cmd_sticks_root.name = "Form2_Pilot_Command_Sticks"
	props.add_child(_cmd_sticks_root)
	var m_pod := CylinderMesh.new(); m_pod.top_radius = 0.042; m_pod.bottom_radius = 0.052; m_pod.height = 0.036; m_pod.radial_segments = 20
	var m_grip := CylinderMesh.new(); m_grip.top_radius = 0.019; m_grip.bottom_radius = 0.023; m_grip.height = 0.092; m_grip.radial_segments = 16
	var m_cap := SphereMesh.new(); m_cap.radius = 0.020; m_cap.height = 0.030; m_cap.radial_segments = 16; m_cap.rings = 8
	_mk_mi(m_pod, Vector3(+0.38, -0.010, +0.36), m_blk, _cmd_sticks_root)
	_cmd_stick_r_piv = Node3D.new(); _cmd_stick_r_piv.position = Vector3(+0.38, -0.002, +0.36)
	_cmd_sticks_root.add_child(_cmd_stick_r_piv)
	_mk_mi(m_grip, Vector3(0.0, 0.046, 0.0), m_blk, _cmd_stick_r_piv, Vector3(-10.0, 0.0, 0.0))
	_mk_mi(m_cap, Vector3(0.0, 0.094, -0.008), m_crim, _cmd_stick_r_piv)
	_grip_stick_r = Node3D.new(); _grip_stick_r.name = "Grip_Bridge_Stick_R"; _grip_stick_r.position = Vector3(0.0, 0.072, -0.006)
	_cmd_stick_r_piv.add_child(_grip_stick_r)

	_mk_mi(m_pod, Vector3(-0.38, -0.010, +0.36), m_blk, _cmd_sticks_root)
	_cmd_stick_l_piv = Node3D.new(); _cmd_stick_l_piv.position = Vector3(-0.38, -0.002, +0.36)
	_cmd_sticks_root.add_child(_cmd_stick_l_piv)
	_mk_mi(m_grip, Vector3(0.0, 0.044, 0.0), m_blk, _cmd_stick_l_piv, Vector3(-10.0, 0.0, 0.0))
	_mk_mi(m_cap, Vector3(0.0, 0.090, -0.008), m_gun, _cmd_stick_l_piv)
	_grip_helm_l = Node3D.new(); _grip_helm_l.name = "Grip_Bridge_Helm_L"; _grip_helm_l.position = Vector3(0.0, 0.070, -0.006)
	_cmd_stick_l_piv.add_child(_grip_helm_l)

	# Twin Overhead Domed Ruby Rotary Warning Beacons (Form 2 Battle Bridge ONLY — hidden in Form 1A HQ DekaRoom!)
	_f2_beacons_root = Node3D.new()
	_f2_beacons_root.name = "Form2_OverheadRubyBeacons"
	add_child(_f2_beacons_root)
	_red_lamp_mats.clear()
	for sx_b in [-2.20, 2.20]:
		var b_anc := Node3D.new()
		b_anc.position = b2l(sx_b, -2.55, 2.52)
		_f2_beacons_root.add_child(b_anc)
		var cbm := CylinderMesh.new(); cbm.top_radius = 0.14; cbm.bottom_radius = 0.16; cbm.height = 0.08; cbm.radial_segments = 20
		_mk_mi(cbm, Vector3(0.0, 0.04, 0.0), m_blk, b_anc)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.80, 0.05, 0.05); rmat.metallic = 0.10; rmat.roughness = 0.08
		rmat.clearcoat_enabled = true; rmat.clearcoat = 0.95; rmat.clearcoat_roughness = 0.04
		rmat.emission_enabled = true; rmat.emission = Color(1.0, 0.10, 0.06); rmat.emission_energy_multiplier = 0.08
		_red_lamp_mats.append(rmat)
		var dm := CylinderMesh.new(); dm.top_radius = 0.105; dm.bottom_radius = 0.125; dm.height = 0.14; dm.radial_segments = 24
		_mk_mi(dm, Vector3(0.0, -0.05, 0.0), rmat, b_anc)
		var cap_s := SphereMesh.new(); cap_s.radius = 0.105; cap_s.height = 0.11; cap_s.radial_segments = 24; cap_s.rings = 10
		_mk_mi(cap_s, Vector3(0.0, -0.12, 0.0), rmat, b_anc)

	# 3. LIVE 10HZ `D.B.D.S.` SUBVIEWPORT MAPPED DIRECTLY ONTO NATIVE `SM_Form1_DBDS_Screen` (ZERO FLOATING DUPLICATE SLAB!)
	_dbds_vp = SubViewport.new()
	_dbds_vp.name = "Bridge_DBDS_SubViewport"
	_dbds_vp.size = Vector2i(640, 448)
	_dbds_vp.transparent_bg = false
	_dbds_vp.disable_3d = true
	_dbds_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_dbds_vp)
	_dbds_canvas = _DbdsTacticalCanvas.new()
	_dbds_canvas.size = Vector2(640, 448)
	_dbds_vp.add_child(_dbds_canvas)

	_dbds_sh_mat = ShaderMaterial.new()
	_dbds_sh_mat.shader = SH_SCREEN
	_dbds_sh_mat.set_shader_parameter("base_tex", _dbds_vp.get_texture())
	_dbds_sh_mat.set_shader_parameter("screen_mode", 2)
	_dbds_sh_mat.set_shader_parameter("emit_boost", 1.38)
	_dbds_sh_mat.set_shader_parameter("scanline_strength", 0.11)
	_dbds_sh_mat.set_shader_parameter("damage_glitch", 0.0)
	_dbds_sh_mat.set_shader_parameter("brownout_dim", 0.0)
	_cockpit_emit_mats.append({"smat": _dbds_sh_mat, "param": "emit_boost", "base": 1.38, "role": "room_screens"})

	_dbds_mount = Node3D.new()
	_dbds_mount.name = "DBDS_DeskMonitor"
	add_child(_dbds_mount)
	if form1_dbds_screen != null and form1_dbds_screen.mesh != null and form1_dbds_screen.mesh.get_surface_count() > 0:
		# Bind live 10Hz SubViewport shader directly to Blender-sculpted recessed CRT surface (0mm gap, 0% glare washout!)
		form1_dbds_screen.set_surface_override_material(0, _dbds_sh_mat)
		_dbds_mount.visible = false
	else:
		_dbds_mount.position = b2l(0.0, -1.737, 1.052)
		_dbds_mount.rotation_degrees = Vector3(-58.0, 0.0, 0.0)
		var db_q := QuadMesh.new(); db_q.size = Vector2(0.46, 0.32)
		_mk_mi(db_q, Vector3(0.0, 0.0, 0.002), _dbds_sh_mat, _dbds_mount)

	_build_form2_desk_fascia_and_wings(m_chr, m_gun, m_blk, m_crim)
	_build_overhead_crt_bank()


func _build_form2_desk_fascia_and_wings(_m_chr: StandardMaterial3D, _m_gun: StandardMaterial3D, _m_blk: StandardMaterial3D, _m_crim: StandardMaterial3D) -> void:
	## Form 2 `dekabase_cockpit.glb` now natively embeds BOTH the high beveled 3D Eurostile `"S.P.D"` desk banner
	## (`Z=0.625` right beneath slim dark metallic brow) AND the 26° upward-flared backlit side cheek wings!
	## Zero extra procedural BoxMesh draw calls!
	_form2_desk_fascia = Node3D.new()
	_form2_desk_fascia.name = "Form2_Film_Backlit_SideWings"
	add_child(_form2_desk_fascia)


func _build_overhead_crt_bank() -> void:
	## Detail #4: Upgrade Form 2's real Blender-sculpted 4 overhead wedge CRT pods (`SM_Cockpit_OverheadCRTs`,
	## featuring Rear-Right Glowing Emerald Ring 'O' + waveform bars!) with live `SH_SCREEN` scanline & RGB damage-glitch shader!
	_crt_sh_mats.clear()
	if cockpit_inst == null:
		return
	var crt_mi := cockpit_inst.find_child("SM_Cockpit_OverheadCRTs", true, false) as MeshInstance3D
	if crt_mi == null or crt_mi.mesh == null:
		return
	for si in crt_mi.mesh.get_surface_count():
		var src_mat := crt_mi.get_active_material(si)
		if src_mat is StandardMaterial3D:
			var sm := src_mat as StandardMaterial3D
			var tex: Texture2D = sm.emission_texture if sm.emission_texture != null else sm.albedo_texture
			if tex != null:
				var shm := ShaderMaterial.new()
				shm.shader = SH_SCREEN
				shm.set_shader_parameter("base_tex", tex)
				shm.set_shader_parameter("screen_mode", 2)
				shm.set_shader_parameter("emit_boost", 1.35)
				shm.set_shader_parameter("scanline_strength", 0.14)
				shm.set_shader_parameter("damage_glitch", 0.0)
				shm.set_shader_parameter("brownout_dim", 0.0)
				crt_mi.set_surface_override_material(si, shm)
				_crt_sh_mats.append(shm)
				_cockpit_emit_mats.append({"smat": shm, "param": "emit_boost", "base": 1.35, "role": "room_screens"})


func press_swp_button(idx: int) -> void:
	if idx < 0 or idx >= _swp_btn_press.size():
		return
	_swp_btn_press[idx] = 1.0
	var active_btns := _f2_swp_btns if is_using_battle_form2() else _f1_swp_btns
	if idx < active_btns.size() and active_btns[idx] != null:
		_switch_target_node = active_btns[idx]
		_switch_reach_right = false
		_switch_reach_timer = 0.38
	elif idx < _swp_btn_nodes.size():
		_switch_target_node = _swp_btn_nodes[idx]
		_switch_reach_right = false
		_switch_reach_timer = 0.38
	_dbds_dirty = true


func trigger_launch_activation(headline: String, subline: String, dur: float = 1.65) -> void:
	_activation_flash_t = dur
	_launch_stick_target = -28.0
	_dbds_headline = headline
	_dbds_subline = subline
	_dbds_dirty = true
	for bi in 3:
		_swp_btn_press[bi] = 1.0
	if sfx:
		sfx.play_sfx("hq_radar_ping", -2.5, 0.0)
		sfx.play_mecha_sfx("transform_lock_clank", -3.0, 0.02, 1.10)
	var l_clip := pilot_clip_launch if pilot_clip_launch != &"" else pilot_clip_oper
	if pilot_anim != null and l_clip != &"":
		pilot_cur_clip = str(l_clip)
		_pilot_override_t = maxf(dur, 1.85)
		pilot_anim.play(l_clip, 0.08, 1.15)


func play_pilot_impact_brace() -> void:
	if pilot_anim != null and pilot_clip_brace != &"":
		pilot_cur_clip = str(pilot_clip_brace)
		_pilot_override_t = 1.10
		pilot_anim.play(pilot_clip_brace, 0.06, 1.15)


func qa_freeze_pilot_launch(t_sec: float = 1.13) -> void:
	var l_clip := pilot_clip_launch if pilot_clip_launch != &"" else pilot_clip_oper
	if pilot_anim != null and l_clip != &"":
		pilot_cur_clip = str(l_clip)
		_pilot_override_t = 99.0
		pilot_anim.play(l_clip, 0.0)
		pilot_anim.seek(t_sec, true)
		pilot_anim.pause()


func qa_reset_bridge_state() -> void:
	## Cleanly clears any transient alert/activation/launch-freeze state between QA presets (0 cross-shot leaks!).
	_activation_flash_t = 0.0
	red_light_on = false
	alert_active = false
	manual_volcanic_dark = false
	_combat_focus_dark = false
	_pilot_override_t = 0.0
	_lever_grip_active = false
	_launch_stick_target = 0.0
	_launch_stick_angle = 0.0
	_switch_reach_timer = 0.0
	_switch_reach_01 = 0.0
	_switch_target_node = null
	_qa_freeze_sparks = false
	_dbds_headline = ""
	_dbds_subline = ""
	_dbds_dirty = true
	if pilot_anim != null and pilot_clip_idle != &"":
		pilot_anim.active = seated_mode
		pilot_anim.play(pilot_clip_idle, 0.0)
		pilot_anim.seek(0.15, true)
		pilot_cur_clip = str(pilot_clip_idle)
	if _ik_mod != null:
		_ik_mod.ik_weight = 1.0


func qa_pose_lever_grip() -> void:
	## Authentic `tn_02.jpg` Beat 0 pose: DekaMaster leaning forward w/ right hand locked <0.5mm around the angled `-28 deg` Red-Ball `-SPD-` lever!
	_pilot_override_t = 0.0
	_lever_grip_active = true
	_launch_stick_target = -28.0
	_launch_stick_angle = -28.0
	if _f1_launch_stick != null:
		_f1_launch_stick.rotation_degrees.x = -28.0
	if _f2_launch_stick != null:
		_f2_launch_stick.rotation_degrees.x = -28.0
	if pilot_anim != null and pilot_clip_idle != &"":
		pilot_anim.active = true
		pilot_anim.play(pilot_clip_idle, 0.0)
		pilot_anim.seek(0.10, true)
		pilot_cur_clip = str(pilot_clip_idle)
	if _ik_mod != null:
		_ik_mod.ik_weight = 1.0


func set_bridge_light_mode(mode: int) -> void:
	var prev_mode := light_mode
	light_mode = mode
	if mode == BridgeLightMode.SURGE and prev_mode != BridgeLightMode.SURGE and sfx:
		sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0, 1.08)
	_dbds_dirty = true


func set_combat_focus_dark(active: bool) -> void:
	_combat_focus_dark = active


func trigger_muzzle_flash(col: Color, energy: float = 4.2) -> void:
	if _l_battle_flash != null:
		_l_battle_flash.light_color = col
		# Keep cinematic muzzle glint crisp & localized so VOLCANIC_DARK obsidian room never washes out!
		var capped := clampf(energy * 0.34, 0.35, 1.45)
		_l_battle_flash.light_energy = maxf(_l_battle_flash.light_energy, capped)
		_l_battle_flash.visible = true


func set_red_light(on: bool) -> void:
	red_light_on = on
	if not on and light_mode == BridgeLightMode.ALERT:
		light_mode = BridgeLightMode.NORMAL
	if _grip_red_sw_l != null:
		_switch_target_node = _grip_red_sw_l
		_switch_reach_right = true
		_switch_reach_timer = 0.44
	_dbds_dirty = true


func toggle_red_light() -> bool:
	set_red_light(not red_light_on)
	return red_light_on


func try_click_red_light_switch(screen_pos: Vector2, active_cam: Camera3D) -> bool:
	var sw_node: Node3D = (_f2_alert_btn if is_using_battle_form2() else _f1_alert_btn)
	if sw_node == null:
		sw_node = _red_switch_node
	if sw_node == null or active_cam == null or not active_cam.current:
		return false
	var ro := active_cam.project_ray_origin(screen_pos)
	var rd := active_cam.project_ray_normal(screen_pos)
	var c := sw_node.global_position
	var t := (c - ro).dot(rd)
	if t > 0.05 and t < 4.5 and (ro + rd * t).distance_to(c) <= 0.14:
		return true
	return false


func set_bridge_light_mode_instant(mode: int) -> void:
	if mode != BridgeLightMode.ALERT:
		_activation_flash_t = 0.0
		red_light_on = false
		alert_active = false
	set_bridge_light_mode(mode)
	_crawler_console_frac = 1.0 if ((not is_using_battle_form2()) and current_form == 1) else 0.0
	_apply_crawler_console_visual()
	_force_instant_light = true
	_light_settled = false
	_last_step_frame = -1
	step_bridge(1.0, Vector3.ZERO, false, mode == BridgeLightMode.ALERT)
	_force_instant_light = false


func _build_lights() -> void:
	## 2004 Toei Studio Film-Grade Lighting Architecture (0 MB extra VRAM, 110+ FPS on GTX 1650!):
	##  1. Sealed Interior Ambient via SpdHubWorld.set_cockpit_studio_ambient() blocks 100% midday sky bleed with 0 cubemap cost!
	##  2. Overhead Fluorescent Softbox SpotLight3D (`shadow_enabled=true`, soft blur 2.4) casts crisp under-brow `S.P.D` & forearm shadows!
	##  3. Warm-Neutral 2004 Battleship Steel-Sage Studio Fills + Rear POLICE Key + Raised Front Captain & `S.P.D` Bevel Key!
	_lights_root = Node3D.new()
	_lights_root.name = "BridgeLights"
	add_child(_lights_root)

	_l_key_spot = SpotLight3D.new()
	_l_key_spot.name = "Bridge_OverheadSoftboxKey"
	# Placed strictly 30cm BELOW Form 1A ceiling waffle-grid beams (Z=2.98m) -> 0% diagonal shadow striping across windshield header!
	_l_key_spot.position = Vector3(0.0, 2.68, -0.52)
	_l_key_spot.light_color = Color(0.99, 0.98, 0.94)
	_l_key_spot.light_energy = 2.75
	_l_key_spot.spot_range = 6.4
	_l_key_spot.spot_angle = 78.0
	_l_key_spot.spot_attenuation = 0.62
	_l_key_spot.shadow_enabled = true
	_l_key_spot.shadow_blur = 2.4
	_l_key_spot.shadow_bias = 0.018
	_l_key_spot.shadow_normal_bias = 1.2
	_lights_root.add_child(_l_key_spot)
	_l_key_spot.transform = Transform3D(
		Basis.looking_at((Vector3(0.0, 0.65, -0.78) - _l_key_spot.position).normalized(), Vector3.FORWARD),
		_l_key_spot.position
	)

	_l_main = OmniLight3D.new()
	_l_main.position = Vector3(-0.30, 2.48, 0.15)
	_l_main.light_color = Color(0.98, 0.97, 0.93)
	_l_main.light_energy = 1.18
	_l_main.omni_range = 7.4
	_l_main.shadow_enabled = false
	_lights_root.add_child(_l_main)

	_l_rim = OmniLight3D.new()
	# Positioned low (`Y=1.56`) + specular=0 in VOLCANIC_DARK so ZERO orange bounce hits top ceiling louvers!
	_l_rim.position = Vector3(1.22, 1.56, 0.95)
	_l_rim.light_color = Color(0.95, 0.96, 0.94)
	_l_rim.light_energy = 0.72
	_l_rim.omni_range = 5.2
	_l_rim.shadow_enabled = false
	_lights_root.add_child(_l_rim)

	# Rear Warship Key offset cleanly to X=-1.45 (eliminates circular white specular hotspot on POLICE crest!)
	_l_rear_fill = OmniLight3D.new()
	_l_rear_fill.position = Vector3(-1.45, 2.52, 1.15)
	_l_rear_fill.light_color = Color(0.99, 0.98, 0.94)
	_l_rear_fill.light_energy = 0.92
	_l_rear_fill.omni_range = 6.2
	_l_rear_fill.shadow_enabled = false
	_lights_root.add_child(_l_rear_fill)

	# Subtle Tight Cool Rim Grazing ONLY the Silver POLICE Hound Crest during VOLCANIC_DARK (`ep16_49s` / `ep44_118s`!)
	_l_volc_crest_rim = SpotLight3D.new()
	_l_volc_crest_rim.name = "Bridge_VolcanicCrestRim"
	_l_volc_crest_rim.position = b2l(0.0, +1.65, 2.72)
	_l_volc_crest_rim.light_color = Color(0.76, 0.88, 1.0)
	_l_volc_crest_rim.light_energy = 0.0
	_l_volc_crest_rim.spot_range = 2.6
	_l_volc_crest_rim.spot_angle = 28.0
	_l_volc_crest_rim.spot_attenuation = 1.35
	_l_volc_crest_rim.shadow_enabled = false
	_l_volc_crest_rim.visible = false
	_lights_root.add_child(_l_volc_crest_rim)
	_l_volc_crest_rim.transform = Transform3D(
		Basis.looking_at((b2l(0.0, +3.12, 2.18) - _l_volc_crest_rim.position).normalized(), Vector3.UP),
		_l_volc_crest_rim.position
	)

	# Raised Front Studio Key catching DekaMaster's silver visor/"100" chest & beveled 3D `S.P.D` letters while preserving under-brow shadow!
	_l_front_desk = OmniLight3D.new()
	_l_front_desk.position = Vector3(0.0, 1.42, -2.05)
	_l_front_desk.light_color = Color(0.97, 0.97, 0.94)
	_l_front_desk.light_energy = 0.56
	_l_front_desk.omni_range = 4.4
	_l_front_desk.shadow_enabled = false
	_lights_root.add_child(_l_front_desk)

	_l_surge = OmniLight3D.new()
	_l_surge.position = Vector3(0.0, 2.55, -0.85)
	_l_surge.light_color = Color(0.88, 0.98, 1.0)
	_l_surge.light_energy = 0.0
	_l_surge.omni_range = 14.0
	_l_surge.shadow_enabled = false
	_l_surge.visible = false
	_lights_root.add_child(_l_surge)

	for sx in [-1.95, 1.95]:
		var l_red := OmniLight3D.new()
		l_red.position = Vector3(sx, 2.25, -1.55)
		l_red.light_color = Color(1.0, 0.10, 0.08)
		l_red.light_energy = 0.0
		l_red.omni_range = 12.5
		l_red.shadow_enabled = false
		l_red.visible = false
		_lights_root.add_child(l_red)
		_alert_lights.append(l_red)

	_spark_light = OmniLight3D.new()
	_spark_light.position = Vector3(0.0, 1.55, -1.15)
	_spark_light.light_color = Color(1.0, 0.78, 0.28)
	_spark_light.light_energy = 0.0
	_spark_light.omni_range = 7.5
	_spark_light.shadow_enabled = false
	_spark_light.visible = false
	_lights_root.add_child(_spark_light)

	_l_battle_flash = OmniLight3D.new()
	_l_battle_flash.position = Vector3(0.0, 1.75, -3.10)
	_l_battle_flash.light_color = Color(1.0, 0.62, 0.18)
	_l_battle_flash.light_energy = 0.0
	_l_battle_flash.omni_range = 8.5
	_l_battle_flash.shadow_enabled = false
	_l_battle_flash.visible = false
	_lights_root.add_child(_l_battle_flash)


func _build_pyrotechnic_pools() -> void:
	## Zero-GC Pre-Allocated Multi-Body Bridge Combat Physics Pools (28 Sparks, 10 Smoke, 24 Debris, 6 Arcs, Windshield FX!)
	_mesh_cspark = BoxMesh.new(); _mesh_cspark.size = Vector3(0.0055, 0.0055, 0.135)
	_mat_cspark = ShaderMaterial.new(); _mat_cspark.shader = SH_SPARK
	_mat_cspark.set_shader_parameter("core_color", Color(1.0, 0.99, 0.90, 1.0))
	_mat_cspark.set_shader_parameter("tail_color", Color(1.0, 0.48, 0.06, 1.0))
	_mat_cspark.set_shader_parameter("hdr_energy", 8.2)
	_mat_cspark.set_shader_parameter("fade_alpha", 0.98)

	_mat_cspark_guard = ShaderMaterial.new(); _mat_cspark_guard.shader = SH_SPARK
	_mat_cspark_guard.set_shader_parameter("core_color", Color(0.92, 1.0, 1.0, 1.0))
	_mat_cspark_guard.set_shader_parameter("tail_color", Color(0.22, 0.84, 1.0, 1.0))
	_mat_cspark_guard.set_shader_parameter("hdr_energy", 7.4)
	_mat_cspark_guard.set_shader_parameter("fade_alpha", 0.96)

	for i in 28:
		var mi := _mk_mi(_mesh_cspark, Vector3.ZERO, _mat_cspark, self)
		mi.visible = false
		_sparks.append({"node": mi, "vel": Vector3.ZERO, "life": 0.0, "max_life": 0.55})

	_mesh_smoke = QuadMesh.new(); _mesh_smoke.size = Vector2(0.46, 0.46)
	for i in 10:
		var sm_m := ShaderMaterial.new(); sm_m.shader = SH_SMOKE
		sm_m.set_shader_parameter("smoke_color", Color(0.70, 0.76, 0.84, 0.48))
		sm_m.set_shader_parameter("fade", 0.0)
		var smi := _mk_mi(_mesh_smoke, Vector3.ZERO, sm_m, self)
		smi.visible = false
		_smoke_puffs.append({"node": smi, "mat": sm_m, "vel": Vector3.ZERO, "life": 0.0, "max_life": 1.6, "scale0": 0.55})

	_mesh_debris = BoxMesh.new(); _mesh_debris.size = Vector3(0.018, 0.010, 0.020)
	_mat_debris = StandardMaterial3D.new()
	_mat_debris.albedo_color = Color(0.84, 0.90, 0.98); _mat_debris.metallic = 0.65; _mat_debris.roughness = 0.25
	_mat_debris.emission_enabled = true; _mat_debris.emission = Color(0.95, 0.74, 0.42); _mat_debris.emission_energy_multiplier = 0.85
	for i in 24:
		var dmi := _mk_mi(_mesh_debris, Vector3.ZERO, _mat_debris, self)
		dmi.visible = false
		_debris.append({"node": dmi, "vel": Vector3.ZERO, "spin": Vector3.ZERO, "life": 0.0, "max_life": 1.4})

	_mesh_arc = QuadMesh.new(); _mesh_arc.size = Vector2(0.55, 0.18)
	var arc_anchors := [
		[Vector3(-0.68, 1.12, -1.16), Vector3(0.0, deg_to_rad(22.0), deg_to_rad(-14.0))],
		[Vector3(+0.68, 1.12, -1.16), Vector3(0.0, deg_to_rad(-22.0), deg_to_rad(14.0))],
		[Vector3(0.0, 1.24, -1.36),   Vector3(deg_to_rad(-12.0), 0.0, deg_to_rad(8.0))],
		[Vector3(-1.35, 1.05, -0.92), Vector3(deg_to_rad(14.0), deg_to_rad(36.0), deg_to_rad(-10.0))],
		[Vector3(+1.35, 1.05, -0.92), Vector3(deg_to_rad(14.0), deg_to_rad(-36.0), deg_to_rad(10.0))],
		[Vector3(+0.38, 1.14, -1.06), Vector3(deg_to_rad(-10.0), deg_to_rad(-14.0), deg_to_rad(-20.0))],
	]
	for i in arc_anchors.size():
		var am := ShaderMaterial.new(); am.shader = SH_ARC_BOLT
		am.set_shader_parameter("seed", float(i + 1) * 1.91)
		am.set_shader_parameter("intensity", 0.0)
		var ami := _mk_mi(_mesh_arc, arc_anchors[i][0], am, self)
		ami.rotation = arc_anchors[i][1]
		ami.visible = false
		_arc_bolts.append({"node": ami, "mat": am, "life": 0.0, "max_life": 1.0})

	# Armored Panoramic Bridge Windshield Physics FX Quad (0 idle GPU cost!)
	_ws_fx_mat = ShaderMaterial.new(); _ws_fx_mat.shader = SH_WINDSHIELD_FX
	var wq := QuadMesh.new(); wq.size = Vector2(5.40, 2.35)
	_ws_fx_mesh = _mk_mi(wq, b2l(0.0, -2.92, 1.68), _ws_fx_mat, self)
	_ws_fx_mesh.name = "Bridge_WindshieldFX"
	_ws_fx_mesh.visible = false


func set_bridge_shake_mode(mode_idx: int) -> String:
	bridge_shake_mode = clampi(mode_idx, 0, 2)
	if bridge_shake_mode == 0:
		bridge_shake_scale = 1.0
	elif bridge_shake_mode == 1:
		bridge_shake_scale = 0.58
	else:
		bridge_shake_scale = 0.0
		_quake_pos = Vector3.ZERO; _quake_vel = Vector3.ZERO
		_quake_rot_deg = Vector3.ZERO; _quake_rot_vel = Vector3.ZERO
		_loco_pos = Vector3.ZERO; _loco_rot_deg = Vector3.ZERO
	return get_bridge_shake_label()


func cycle_bridge_shake_mode() -> String:
	return set_bridge_shake_mode((bridge_shake_mode + 1) % 3)


func get_bridge_shake_label() -> String:
	if bridge_shake_mode == 0: return "PHIM"
	if bridge_shake_mode == 1: return "VỪA"
	return "TẮT"


func apply_bridge_impulse(pos_imp: Vector3, rot_imp_deg: Vector3, spark_burst: bool = false, power_dip: float = 0.0, guarded: bool = false) -> void:
	## Inject true 6-DOF 12,600-ton seismic shock + pilot/chair compression + windshield cracks/ripple + sparks/smoke/arcs/debris!
	if bridge_shake_scale > 0.001:
		_quake_vel += pos_imp * bridge_shake_scale
		_quake_rot_vel += rot_imp_deg * bridge_shake_scale
		_pilot_jolt_vel += Vector3(deg_to_rad(rot_imp_deg.x * 0.14), deg_to_rad(rot_imp_deg.y * 0.12), deg_to_rad(rot_imp_deg.z * 0.16)) * bridge_shake_scale
		_seat_vel -= clampf(absf(pos_imp.y) * 0.48 + pos_imp.length() * 0.18, 0.06, 0.42) * bridge_shake_scale
		_fov_vel += (-18.0 if spark_burst else 12.0) * clampf(pos_imp.length(), 0.25, 1.4) * bridge_shake_scale
	if power_dip > 0.01:
		_power_flicker_t = maxf(_power_flicker_t, power_dip)
		_damage_glitch = maxf(_damage_glitch, clampf(0.45 + power_dip, 0.45, 1.0))
	if spark_burst and (seated_mode or walk_mode):
		var impact_side := clampf(0.5 - signf(pos_imp.x) * 0.26, 0.16, 0.84)
		_ws_impact_uv = Vector2(impact_side, randf_range(0.36, 0.56))
		_ws_ripple = 1.0
		if guarded:
			_ws_arc = maxf(_ws_arc, 0.80)
			_ws_arc_col = Color(0.28, 0.90, 1.0)
			_trigger_battle_flash(Color(0.32, 0.92, 1.0), 4.0)
			_spawn_cockpit_sparks(16, true, false)
			_spawn_cabin_debris(12, 0.95)
		else:
			_ws_crack = minf(1.0, _ws_crack + 0.42)
			_ws_arc = maxf(_ws_arc, 0.72)
			_ws_arc_col = Color(1.0, 0.42, 0.18)
			_damage_glitch = maxf(_damage_glitch, 0.85)
			_trigger_battle_flash(Color(1.0, 0.46, 0.14), 5.0)
			_spawn_cockpit_sparks(28, false, true)
			_spawn_cabin_debris(24, 1.35)
			_spawn_console_arcs(1.25)
	elif pos_imp.length() > 0.35 and (seated_mode or walk_mode):
		# Heavy weapon fire / Volcanic Buster / Giant Footstep exterior flash & dust blast!
		_trigger_battle_flash(Color(1.0, 0.68, 0.20), 3.2)
		_spawn_cabin_debris(8, 0.75)


func _trigger_battle_flash(col: Color, energy: float) -> void:
	if _l_battle_flash != null:
		_l_battle_flash.light_color = col
		_l_battle_flash.light_energy = maxf(_l_battle_flash.light_energy, energy)
		_l_battle_flash.visible = true


func _spawn_cockpit_sparks(count: int = 24, is_guard: bool = false, with_smoke: bool = true) -> void:
	var origins := [Vector3(-0.88, 1.06, -1.06), Vector3(0.86, 1.06, -1.06), Vector3(-0.56, 1.04, -1.18), Vector3(0.58, 1.04, -1.18)]
	var orig: Vector3 = origins[randi() % origins.size()]
	var mat_use := _mat_cspark_guard if is_guard else _mat_cspark
	var spawned := 0
	for sp in _sparks:
		if spawned >= count:
			break
		var mi: MeshInstance3D = sp["node"]
		mi.material_override = mat_use
		var o: Vector3 = origins[spawned % origins.size()]
		mi.position = o + Vector3(randf_range(-0.12, 0.12), randf_range(0.0, 0.06), randf_range(-0.08, 0.08))
		sp["vel"] = Vector3(randf_range(-2.4, 2.4), randf_range(1.6, 3.8), randf_range(-1.4, 2.2))
		sp["life"] = randf_range(0.36, 0.72)
		sp["max_life"] = sp["life"]
		mi.visible = true
		spawned += 1
	if with_smoke:
		for pf in _smoke_puffs:
			var smi: MeshInstance3D = pf["node"]
			smi.position = orig + Vector3(randf_range(-0.22, 0.22), randf_range(0.04, 0.14), randf_range(-0.14, 0.14))
			pf["vel"] = Vector3(randf_range(-0.24, 0.24), randf_range(0.36, 0.72), randf_range(-0.18, 0.22))
			pf["life"] = randf_range(1.15, 1.85)
			pf["max_life"] = pf["life"]
			pf["scale0"] = randf_range(0.55, 0.90)
			smi.scale = Vector3.ONE * float(pf["scale0"])
			smi.visible = true
	if _spark_light != null:
		_spark_light.light_color = Color(0.42, 0.92, 1.0) if is_guard else Color(1.0, 0.72, 0.22)
		_spark_light.light_energy = 5.8
		_spark_light.visible = true


func _spawn_cabin_debris(cnt: int, power: float) -> void:
	var spawned := 0
	for db in _debris:
		if spawned >= cnt:
			break
		var dmi: MeshInstance3D = db["node"]
		dmi.position = Vector3(randf_range(-1.25, 1.25), randf_range(0.85, 1.45), randf_range(-1.45, -0.35))
		db["vel"] = Vector3(randf_range(-1.5, 1.5), randf_range(0.6, 2.4), randf_range(-1.1, 1.3)) * power
		db["spin"] = Vector3(randf_range(-12.0, 12.0), randf_range(-14.0, 14.0), randf_range(-12.0, 12.0))
		db["life"] = randf_range(0.90, 1.60)
		db["max_life"] = db["life"]
		dmi.scale = Vector3.ONE * randf_range(0.6, 1.3)
		dmi.visible = true
		spawned += 1


func _spawn_console_arcs(dur: float) -> void:
	for ab in _arc_bolts:
		ab["life"] = dur * randf_range(0.68, 1.05)
		ab["max_life"] = ab["life"]
		(ab["node"] as MeshInstance3D).visible = true


func qa_freeze_quake_sparks() -> void:
	_qa_freeze_sparks = true
	_quake_pos = Vector3(0.045, -0.085, 0.03)
	_quake_rot_deg = Vector3(-3.2, 0.6, 4.8)
	_damage_glitch = 0.78
	_ws_crack = 0.75
	_ws_ripple = 0.72
	play_pilot_impact_brace()
	if pilot_anim != null and pilot_clip_brace != &"":
		pilot_anim.seek(0.28, true)
		pilot_anim.pause()
	_spawn_cockpit_sparks(28, false, true)
	_spawn_cabin_debris(20, 1.2)
	_spawn_console_arcs(1.2)


func step_locomotion_rumble(dt: float, speed_kmh: float, max_kmh: float, turn_input: float, strafe_input: float, is_crawler: bool, is_sprinting: bool, is_firing_heavy: bool, throttle_input: float = 0.0, fwd_accel: float = 0.0) -> void:
	if _qa_freeze_sparks:
		return
	var sdt := minf(dt, 0.05)
	_loco_stick_deg = lerpf(_loco_stick_deg, clampf(throttle_input * -16.0, -18.0, 16.0), clampf(sdt * 7.5, 0.0, 1.0))
	_loco_steer_deg = lerpf(_loco_steer_deg, clampf(turn_input * 20.0, -22.0, 22.0), clampf(sdt * 8.0, 0.0, 1.0))
	# Animate Form 1A tactile Crawler `D.B.D.S.` Left Silver Roller Throttle + Right Pistol-Grip Stick (`crwl_80s.jpg`)!
	var roller_rate := (throttle_input * (5.2 if is_sprinting else 3.0)) if is_crawler else (throttle_input * 1.6)
	_crawler_roller_spin = wrapf(_crawler_roller_spin + sdt * roller_rate, -TAU, TAU)
	_crawler_stick_pitch = lerpf(_crawler_stick_pitch, clampf(-throttle_input * 15.0, -17.0, 14.0), clampf(sdt * 8.0, 0.0, 1.0))
	_crawler_stick_roll = lerpf(_crawler_stick_roll, clampf(turn_input * 20.0, -22.0, 22.0), clampf(sdt * 8.0, 0.0, 1.0))
	_tel_speed = speed_kmh
	_tel_gforce = clampf(1.0 + absf(fwd_accel) * 0.14 + absf(turn_input) * (speed_kmh / 70.0) + _quake_vel.length() * 0.75, 1.0, 9.9)
	_ws_streak = lerpf(_ws_streak, clampf((speed_kmh - 62.0) / 42.0, 0.0, 1.0) if is_sprinting else 0.0, clampf(sdt * 6.0, 0.0, 1.0))
	if is_firing_heavy:
		_ws_arc = maxf(_ws_arc, 0.78)
		_ws_arc_col = Color(1.0, 0.72, 0.20)
	if bridge_shake_scale <= 0.001:
		_loco_pos = Vector3.ZERO; _loco_rot_deg = Vector3.ZERO
		return
	var spd_ratio := clampf(speed_kmh / maxf(18.0, max_kmh), 0.0, 1.45)
	var accel_pitch := clampf(-fwd_accel * 0.16, -2.4, 2.8)
	var tgt_pos := Vector3(0.0, 0.0, clampf(fwd_accel * 0.0022, -0.028, 0.024))
	var tgt_rot := Vector3(accel_pitch, 0.0, 0.0)
	if is_crawler:
		if spd_ratio > 0.03:
			var boost_m := 1.52 if is_sprinting else 1.0
			var tread_f := 16.0 if is_sprinting else 10.2
			tgt_pos += Vector3((sin(_time * tread_f) * 0.62 + cos(_time * tread_f * 1.73) * 0.38) * 0.017 * spd_ratio * boost_m, (cos(_time * tread_f * 1.24) * 0.70 + sin(_time * tread_f * 2.15) * 0.30) * 0.022 * spd_ratio * boost_m, -0.010 * throttle_input * spd_ratio)
			tgt_rot += Vector3(clampf(-throttle_input * 0.95 * spd_ratio, -1.45, 1.45) + sin(_time * tread_f * 0.92) * 0.52 * spd_ratio * boost_m, 0.0, clampf(turn_input * 2.35 * (0.45 + 0.55 * spd_ratio), -2.9, 2.9) + cos(_time * tread_f * 1.11) * 0.68 * spd_ratio * boost_m)
	else:
		if spd_ratio > 0.03:
			var spr_m := 1.48 if is_sprinting else 1.0
			var stride_w := 5.25 if is_sprinting else 3.92
			var vib_w := 18.5 if is_sprinting else 12.2
			tgt_pos += Vector3(sin(_time * stride_w) * 0.032 * spd_ratio * spr_m, absf(sin(_time * stride_w)) * -0.030 * spd_ratio * spr_m + sin(_time * vib_w) * 0.007 * spd_ratio * spr_m, -0.012 * throttle_input * spd_ratio)
			tgt_rot += Vector3(clampf(-throttle_input * 1.10 * spd_ratio, -1.65, 1.65) + cos(_time * stride_w * 2.0) * 0.64 * spd_ratio * spr_m, sin(_time * stride_w) * 0.45 * spd_ratio, clampf((turn_input * 2.15 - strafe_input * 1.75), -2.8, 2.8) + sin(_time * stride_w) * 1.15 * spd_ratio * spr_m)
		elif absf(turn_input) > 0.04:
			tgt_pos += Vector3(sin(_time * 11.5) * 0.006, cos(_time * 8.2) * 0.007, 0.0)
			tgt_rot += Vector3(0.0, 0.0, clampf(turn_input * 1.75, -2.0, 2.0) + sin(_time * 10.0) * 0.34)
	if is_firing_heavy:
		tgt_pos += Vector3(sin(_time * 34.0) * 0.012, cos(_time * 29.0) * 0.014, 0.018)
		tgt_rot += Vector3(0.95 + sin(_time * 31.0) * 0.62, cos(_time * 26.0) * 0.30, sin(_time * 23.0) * 0.70)
	var blend := clampf(sdt * 7.2, 0.0, 1.0)
	_loco_pos = _loco_pos.lerp(tgt_pos, blend)
	_loco_rot_deg = _loco_rot_deg.lerp(tgt_rot, blend)


func get_quake_cam_offset() -> Vector3:
	return (_quake_pos + _loco_pos * bridge_shake_scale).clamp(Vector3(-0.15, -0.19, -0.15), Vector3(0.15, 0.15, 0.15))


func get_quake_cam_rot_rad() -> Vector3:
	var r := (_quake_rot_deg + _loco_rot_deg * bridge_shake_scale).clamp(Vector3(-6.5, -3.5, -7.5), Vector3(6.5, 3.5, 7.5))
	return Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))


func get_bridge_rumble_magnitude() -> float:
	if bridge_shake_scale <= 0.001:
		return 0.0
	return clampf(maxf((_quake_pos + _loco_pos * bridge_shake_scale).length() * 6.5, _quake_vel.length() * 0.45), 0.0, 1.0)


func _build_cameras() -> void:
	cam_1p_helm = Camera3D.new()
	cam_1p_helm.name = "Cam_Cockpit_1P_Helm"
	cam_1p_helm.position = Vector3(0.0, 1.50, -0.34)
	cam_1p_helm.rotation_degrees = Vector3(-5.0, 0.0, 0.0)
	cam_1p_helm.fov = 76.0
	cam_1p_helm.near = 0.08
	cam_1p_helm.far = MegaloCityLayout.CAMERA_FAR_WORLD
	add_child(cam_1p_helm)

	cam_1p_cmd = Camera3D.new()
	cam_1p_cmd.name = "Cam_Cockpit_1P_Command"
	cam_1p_cmd.position = Vector3(0.88, 1.48, 0.88)
	cam_1p_cmd.rotation_degrees = Vector3(-7.0, 27.0, 0.0)
	cam_1p_cmd.fov = 66.0
	cam_1p_cmd.near = 0.06
	cam_1p_cmd.far = MegaloCityLayout.CAMERA_FAR_WORLD
	add_child(cam_1p_cmd)

	# 3rd Film Camera: Exact Blender-Calibrated `Cam_FilmMatch_SymFront` (`DekaBaseRobo_Cockpit.png` / `uvfa_101s.jpg` -> FULL built-in 3D Eurostile S.P.D + Pedestals 2/3/4/5 + POLICE Crest + 4 CRTs + 'H' Skylights!)
	cam_toei_front = Camera3D.new()
	cam_toei_front.name = "Cam_Cockpit_ToeiFront_Ep44"
	cam_toei_front.position = Vector3(0.0, 1.18, -3.08)
	cam_toei_front.fov = 60.0
	cam_toei_front.near = 0.06
	cam_toei_front.far = 80.0
	add_child(cam_toei_front)
	cam_toei_front.transform = Transform3D(
		Basis.looking_at((Vector3(0.0, 0.90, +1.70) - cam_toei_front.position).normalized(), Vector3.UP),
		cam_toei_front.position
	)

	cam_action_cutin = Camera3D.new()
	cam_action_cutin.name = "Cam_Cockpit_ActionCutIn"
	cam_action_cutin.fov = 56.0
	cam_action_cutin.near = 0.05
	cam_action_cutin.far = MegaloCityLayout.CAMERA_FAR_WORLD
	_cutin_dof_attr = CameraAttributesPractical.new()
	_cutin_dof_attr.dof_blur_far_enabled = false
	_cutin_dof_attr.dof_blur_near_enabled = false
	_cutin_dof_attr.dof_blur_amount = 0.08
	cam_action_cutin.attributes = _cutin_dof_attr
	add_child(cam_action_cutin)
	aim_action_cutin_local(Vector3(1.08, 1.56, 0.35), Vector3(-0.04, 1.12, -1.16))


func aim_action_cutin_local(local_pos: Vector3, local_target: Vector3, fov_deg: float = 56.0, roll_deg: float = 0.0, macro_dof: bool = false) -> void:
	if cam_action_cutin == null:
		return
	cam_action_cutin.fov = fov_deg
	cam_action_cutin.position = local_pos
	if _cutin_dof_attr != null:
		_cutin_dof_attr.dof_blur_far_enabled = macro_dof
		if macro_dof:
			var f_d := local_pos.distance_to(local_target)
			_cutin_dof_attr.dof_blur_far_distance = f_d + 0.55
			_cutin_dof_attr.dof_blur_far_transition = 1.65
			_cutin_dof_attr.dof_blur_amount = 0.085
	if is_inside_tree():
		cam_action_cutin.look_at(to_global(local_target), Vector3.UP)
	else:
		cam_action_cutin.transform = Transform3D(Basis.looking_at((local_target - local_pos).normalized(), Vector3.UP), local_pos)
	if absf(roll_deg) > 0.01:
		cam_action_cutin.rotate_object_local(Vector3.FORWARD, deg_to_rad(roll_deg))


func _add_col_box(pos: Vector3, sz: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1; sb.collision_mask = 0; sb.position = pos
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new(); bx.size = sz
	cs.shape = bx
	sb.add_child(cs); add_child(sb)
	_walk_colliders.append(sb)
	return sb


func _build_walk_colliders() -> void:
	# Shared structural envelope colliders (identical 0.000m footprint for BOTH Form 1A & Form 2, including solid ceiling!)
	_add_col_box(b2l(0.0, 0.0, -0.08), Vector3(7.30, 0.20, 6.50))
	_add_col_box(b2l(0.0, 0.0, 3.30), Vector3(7.40, 0.24, 6.60))
	_add_col_box(b2l(0.0, -3.28, 1.65), Vector3(7.40, 3.30, 0.26))
	_add_col_box(b2l(0.0, +3.28, 1.65), Vector3(7.40, 3.30, 0.26))
	_add_col_box(b2l(+3.68, 0.0, 1.65), Vector3(0.26, 3.30, 6.60))
	_add_col_box(b2l(-3.68, -1.85, 1.65), Vector3(0.26, 3.30, 2.74))
	_add_col_box(b2l(-3.68, +2.09, 1.65), Vector3(0.26, 3.30, 2.26))
	_add_col_box(b2l(0.0, -1.26, 0.545), Vector3(2.15, 1.05, 0.72))
	_add_col_box(b2l(0.00, -0.22, 0.64), Vector3(0.76, 1.24, 0.72))

	# Form 2 ONLY: Smooth 20-deg Sloped Ramp + Flush Rear Dais Top (0 harsh vertical step bump; disabled cleanly in Form 1A flat office floor!)
	var ramp_sb := StaticBody3D.new()
	ramp_sb.name = "BridgeDaisRamp_Form2"
	ramp_sb.collision_layer = 1
	ramp_sb.collision_mask = 0
	var ramp_cs := CollisionShape3D.new()
	var ramp_cv := ConvexPolygonShape3D.new()
	ramp_cv.points = PackedVector3Array([
		b2l(-3.58, +0.56, 0.00), b2l(+3.58, +0.56, 0.00),
		b2l(-3.58, +1.26, 0.00), b2l(+3.58, +1.26, 0.00),
		b2l(-3.58, +0.56, 0.02), b2l(+3.58, +0.56, 0.02),
		b2l(-3.58, +1.26, 0.24), b2l(+3.58, +1.26, 0.24),
	])
	ramp_cs.shape = ramp_cv
	ramp_sb.add_child(ramp_cs)
	add_child(ramp_sb)
	_dais_colliders.append(ramp_sb)
	var dais_top_sb := _add_col_box(b2l(0.0, +2.24, 0.13), Vector3(7.20, 0.22, 2.04))
	_walk_colliders.erase(dais_top_sb)
	_dais_colliders.append(dais_top_sb)

	# Form 2B ONLY: 5 Team Stations (#1 Red, #2 Blue, #3 Green, #4 Yellow, #5 Pink) — disabled in Form 2A Solo Bare Deck!
	for tspec in [
		[b2l(0.00, +1.36, 0.96), Vector3(0.68, 1.44, 0.60)],
		[b2l(-1.46, +0.86, 0.96), Vector3(0.68, 1.44, 0.60)],
		[b2l(+1.46, +0.86, 0.96), Vector3(0.68, 1.44, 0.60)],
		[b2l(-1.94, -0.86, 0.57), Vector3(1.45, 1.08, 0.64)],
		[b2l(+1.94, -0.86, 0.57), Vector3(1.45, 1.08, 0.64)],
	]:
		var tsb := _add_col_box(tspec[0], tspec[1])
		_walk_colliders.erase(tsb)
		_team_station_colliders.append(tsb)

	# Form 1A ONLY: Waist-High Rear Status Bar Credenza (`Y=+2.56`) + Exact Hex Briefing Table (`Y=-2.24, H=0.54`) + All 3 Swivel Chairs (`tn_01.jpg`!)
	for f1spec in [
		[b2l( 0.00, +2.56, 0.74), Vector3(4.80, 1.46, 0.64)],
		[b2l( 0.00, -2.24, 0.27), Vector3(1.24, 0.54, 1.12)],
		[b2l(-1.08, -2.16, 0.33), Vector3(0.46, 0.66, 0.46)],
		[b2l(+1.08, -2.16, 0.33), Vector3(0.46, 0.66, 0.46)],
		[b2l( 0.00, -2.96, 0.33), Vector3(0.46, 0.66, 0.46)],
	]:
		var fsb := _add_col_box(f1spec[0], f1spec[1])
		_walk_colliders.erase(fsb)
		_form1_colliders.append(fsb)


func _build_bridge_occluders() -> void:
	## Zero-Visual-Loss Hardware Occluders strictly inside solid steel cockpit shell (both Form 1A & Form 2):
	## Leaves front panoramic viewport (`X in [-2.42..+2.42], Z in [0.96..2.78]`) & left rolling doorway 100% open!
	var occ_root := Node3D.new()
	occ_root.name = "Bridge_HardwareOccluders"
	add_child(occ_root)
	for sp in [
		[Vector3(7.20, 3.10, 0.18), b2l( 0.00, +3.30, 1.65)], # Solid rear wall
		[Vector3(0.18, 3.10, 6.20), b2l(+3.70,  0.00, 1.65)], # Solid right wall
		[Vector3(0.18, 3.10, 2.45), b2l(-3.70, -1.92, 1.65)], # Solid left-front wall (front of door)
		[Vector3(0.18, 3.10, 2.00), b2l(-3.70, +2.15, 1.65)], # Solid left-rear wall (rear of door)
		[Vector3(0.18, 1.00, 1.60), b2l(-3.70, +0.24, 2.68)], # Solid header above left rolling door
		[Vector3(7.20, 0.16, 6.20), b2l( 0.00,  0.00, -0.09)], # Solid floor slab
		[Vector3(7.20, 0.16, 6.20), b2l( 0.00,  0.00, 3.27)], # Solid ceiling slab
		[Vector3(7.20, 0.90, 0.18), b2l( 0.00, -3.28, 0.46)], # Solid front lower apron below windshield!
		[Vector3(7.20, 0.44, 0.18), b2l( 0.00, -3.28, 3.04)], # Solid front upper header above windshield!
		[Vector3(1.16, 1.80, 0.18), b2l(-3.04, -3.28, 1.87)], # Solid front-left cheek pier!
		[Vector3(1.16, 1.80, 0.18), b2l(+3.04, -3.28, 1.87)], # Solid front-right cheek pier!
	]:
		var oi := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new(); bo.size = sp[0]
		oi.occluder = bo; oi.position = sp[1]
		occ_root.add_child(oi)

	_airlock_barrier = StaticBody3D.new()
	_airlock_barrier.collision_layer = 1; _airlock_barrier.collision_mask = 0
	_airlock_barrier.position = b2l(-3.68, +0.24, 1.40)
	_airlock_col_shape = CollisionShape3D.new()
	var abx := BoxShape3D.new(); abx.size = Vector3(0.26, 2.80, 1.68)
	_airlock_col_shape.shape = abx
	_airlock_barrier.add_child(_airlock_col_shape)
	add_child(_airlock_barrier)


func is_using_battle_form2() -> bool:
	if cockpit_form_override == 0:
		return false
	if cockpit_form_override == 1:
		return true
	return current_form == 2


func get_cockpit_form_label() -> String:
	if is_using_battle_form2():
		return "DẠNG 2B · BUỒNG LÁI ROBO 6 TRẠM" if team_stations_deployed else "DẠNG 2A · BUỒNG LÁI ROBO ĐƠN CHỈ HUY (SÀN TRỐNG)"
	return "DẠNG 1A · TRẠM CHỈ HUY DEKAROOM HQ & BÀN LÁI CRAWLER D.B.D.S."


func set_team_stations_deployed(deployed: bool, instant: bool = false) -> void:
	var changed := (team_stations_deployed != deployed)
	team_stations_deployed = deployed
	if instant:
		_team_deploy_frac = 1.0 if deployed else 0.0
		_apply_team_stations_visual()
	elif changed and sfx != null and (seated_mode or walk_mode):
		sfx.play_mecha_sfx("transform_lock_clank", -3.0, 0.03, 1.08 if deployed else 0.92)
	_sync_cockpit_form_and_colliders()


func toggle_team_stations_mode() -> String:
	if not is_using_battle_form2():
		cockpit_form_override = 1
	set_team_stations_deployed(not team_stations_deployed, false)
	return get_cockpit_form_label()


func toggle_volcanic_dark_mode() -> String:
	manual_volcanic_dark = not manual_volcanic_dark
	_last_emit_key = ""
	if sfx != null:
		sfx.play_sfx("hq_console_beep", -2.5, 0.0, 0.88 if manual_volcanic_dark else 1.12)
	return "TỐI CHIẾN ĐẤU VOLCANIC (ep16_49s · Tắt đèn H · Giữ sáng mạch cam & 4 CRT)" if manual_volcanic_dark else "SÁNG TUẦN TRA (PATROL BRIGHT)"


func cycle_cockpit_form_override() -> String:
	if cockpit_form_override == -1:
		cockpit_form_override = 0
	elif cockpit_form_override == 0:
		cockpit_form_override = 1
	else:
		cockpit_form_override = -1
	_sync_cockpit_form_and_colliders()
	_last_emit_key = ""
	if sfx != null:
		sfx.play_sfx("hq_cockpit_chime", -3.0, 0.0, 1.06)
	var mode_tag := "TỰ ĐỘNG CHUẨN PHIM" if cockpit_form_override == -1 else ("KHÓA DẠNG 1A" if cockpit_form_override == 0 else "KHÓA DẠNG 2")
	return "%s ➔ %s" % [mode_tag, get_cockpit_form_label()]


func _apply_team_stations_visual() -> void:
	# Staggered hydraulic cubic-eased lift: Rear Pedestals (#1-#3) lead, Wing Consoles (#4-#5) trail smoothly by 0.14!
	var p_lin := clampf(_team_deploy_frac / 0.86, 0.0, 1.0)
	var w_lin := clampf((_team_deploy_frac - 0.14) / 0.86, 0.0, 1.0)
	var p_ease := 1.0 - pow(1.0 - p_lin, 3.0)
	var w_ease := 1.0 - pow(1.0 - w_lin, 3.0)
	if rear_pedestals_node != null:
		rear_pedestals_node.visible = p_lin > 0.015
		rear_pedestals_node.position.y = lerpf(-1.75, 0.0, p_ease)
	if wing_consoles_node != null:
		wing_consoles_node.visible = w_lin > 0.015
		wing_consoles_node.position.y = lerpf(-1.75, 0.0, w_ease)


func _apply_crawler_console_visual() -> void:
	# Smooth hydraulic stow/deploy of Form 1A Crawler `D.B.D.S.` Hood, Roller & Cobra Stick:
	#   frac=0.0 -> Form 1A HQ (`tn_01.jpg`: 100% pure flush S.P.D Commander Desk!)
	#   frac=1.0 -> Form 1A Crawler (`crwl_10s.jpg` / `crwl_80s.jpg`: raised pearl-white D.B.D.S. Helm!)
	var show_c := _crawler_console_frac > 0.015
	var c_ease := 1.0 - pow(1.0 - clampf(_crawler_console_frac, 0.0, 1.0), 3.0)
	var dy := lerpf(-0.62, 0.0, c_ease)
	if form1_crawler_console != null:
		form1_crawler_console.visible = show_c
		form1_crawler_console.position.y = _f1_crawler_y0 + dy
	if form1_dbds_screen != null:
		form1_dbds_screen.visible = show_c
		form1_dbds_screen.position.y = _f1_dbds_y0 + dy
	if crawler_roller != null:
		crawler_roller.visible = show_c
		crawler_roller.position.y = _f1_roller_y0 + dy
	if crawler_stick != null:
		crawler_stick.visible = show_c
		crawler_stick.position.y = _f1_stick_y0 + dy


func _sync_cockpit_form_and_colliders() -> void:
	var use_f2 := is_using_battle_form2()
	if cockpit_inst != null:
		cockpit_inst.visible = use_f2
	if cockpit_form1_inst != null:
		cockpit_form1_inst.visible = not use_f2
	if _f2_beacons_root != null:
		_f2_beacons_root.visible = use_f2
	if _f1_canopy_glass_pane != null:
		_f1_canopy_glass_pane.visible = not use_f2
	if _dbds_mount != null:
		# Fallback quad only if native `SM_Form1_DBDS_Screen` is absent; otherwise native recessed CRT handles it with 0 overlap!
		_dbds_mount.visible = (not use_f2) and (form1_dbds_screen == null) and (_crawler_console_frac > 0.015)
	_apply_crawler_console_visual()
	if _form2_desk_fascia != null:
		_form2_desk_fascia.visible = use_f2
	if _cmd_sticks_root != null:
		_cmd_sticks_root.visible = use_f2
	_light_settled = false
	var col_on := walk_mode or (current_form == 0 and not seated_mode)
	for sb in _walk_colliders:
		if is_instance_valid(sb):
			sb.collision_layer = 1 if col_on else 0
	for dsb in _dais_colliders:
		if is_instance_valid(dsb):
			dsb.collision_layer = 1 if (col_on and use_f2) else 0
	for tsb in _team_station_colliders:
		if is_instance_valid(tsb):
			tsb.collision_layer = 1 if (col_on and use_f2 and team_stations_deployed) else 0
	for fsb in _form1_colliders:
		if is_instance_valid(fsb):
			fsb.collision_layer = 1 if (col_on and not use_f2) else 0
	if _airlock_col_shape != null:
		var airlock_open := (not col_on) or (current_form == 0 and cockpit_door_open >= 0.55)
		_airlock_col_shape.disabled = airlock_open
		_airlock_barrier.collision_layer = 0 if airlock_open else 1


func set_bridge_state(p_seated: bool, p_walk: bool, p_form: int) -> void:
	seated_mode = p_seated
	walk_mode = p_walk
	current_form = p_form
	var show_cockpit := p_seated or p_walk or (p_form == 0)
	visible = show_cockpit
	if pilot_dm_inst != null:
		pilot_dm_inst.visible = p_seated
	if pilot_anim != null:
		pilot_anim.active = p_seated
	if _lights_root != null:
		_lights_root.visible = p_seated or p_walk or (p_form == 0 and cockpit_door_open > 0.02)
	var show_dbds := (p_seated or p_walk) and is_visible_in_tree()
	if show_dbds and _dbds_vp != null:
		_dbds_dirty = true
		_dbds_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_dbds_pending_disable = true
	elif _dbds_vp != null:
		_dbds_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_dbds_pending_disable = false
	_sync_cockpit_form_and_colliders()


func set_subviewport_active(on: bool) -> void:
	if _dbds_vp == null:
		return
	if not on:
		_dbds_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_dbds_pending_disable = false
	elif _dbds_dirty:
		_dbds_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_dbds_pending_disable = true


func set_pilot_head_hidden(hidden: bool) -> void:
	if pilot_skel == null or pilot_head_idx < 0:
		return
	var h_i := 1 if hidden else 0
	if h_i == _pilot_head_hidden_cached:
		return
	_pilot_head_hidden_cached = h_i
	var sc := Vector3(0.001, 0.001, 0.001) if hidden else Vector3.ONE
	pilot_skel.set_bone_pose_scale(pilot_head_idx, sc)
	if _pilot_neck_idx == -2:
		_pilot_neck_idx = pilot_skel.find_bone("neck")
	if _pilot_neck_idx >= 0:
		pilot_skel.set_bone_pose_scale(_pilot_neck_idx, sc)


func update_pilot_anim(is_operating: bool, is_helm_1p: bool, pilot_action: String = "auto") -> void:
	if pilot_anim == null or _pilot_override_t > 0.0:
		return
	var want_clip := pilot_clip_idle
	match pilot_action:
		"fire": want_clip = pilot_clip_fire if pilot_clip_fire != &"" else pilot_clip_oper
		"impact": want_clip = pilot_clip_brace if pilot_clip_brace != &"" else pilot_clip_idle
		"steer": want_clip = pilot_clip_steer if pilot_clip_steer != &"" else pilot_clip_oper
		"operate": want_clip = pilot_clip_oper if pilot_clip_oper != &"" else pilot_clip_idle
		"idle": want_clip = pilot_clip_idle
		_: want_clip = pilot_clip_oper if (is_operating or is_helm_1p) else pilot_clip_idle
	if want_clip != &"" and pilot_cur_clip != str(want_clip):
		pilot_cur_clip = str(want_clip)
		pilot_anim.play(want_clip, 0.18)


func update_live_telemetry(hp_v: float, max_hp_v: float, volc_v: float, boss_d: float, act_lbl: String) -> void:
	_tel_hp = hp_v; _tel_max_hp = max_hp_v; _tel_volcanic = volc_v; _tel_boss_dist = boss_d; _tel_action = act_lbl


func get_chair_stand_world_pos() -> Vector3:
	return to_global(b2l(-0.52, +0.42, 0.28))


func is_player_inside_bridge(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	return absf(lp.x) <= 3.72 and absf(lp.z) <= 3.32 and lp.y >= -0.35 and lp.y <= 3.45


func get_bridge_hud_info(auto_turret_on: bool) -> Dictionary:
	return {"in_bridge": walk_mode, "form": current_form, "alt_m": global_position.y, "auto_turret": auto_turret_on, "cd_overdrive": cd_overdrive, "cd_repair": cd_repair}


func try_interact(player_global_pos: Vector3) -> String:
	var lp := to_local(player_global_pos)
	if lp.distance_to(b2l(0.00, -0.22, 0.20)) < 2.25: return "SIT_CHAIR"
	if is_using_battle_form2() and team_stations_deployed:
		if lp.distance_to(b2l(0.00, +1.36, 0.26)) < 1.85:
			if cd_overdrive > 0.0: return "COOLDOWN_OVERDRIVE"
			cd_overdrive = 12.0; return "BRIDGE_OVERDRIVE"
		if lp.distance_to(b2l(-1.46, +0.86, 0.26)) < 1.85: return "BRIDGE_AUTOTURRET"
		if lp.distance_to(b2l(+1.46, +0.86, 0.26)) < 1.85:
			if cd_repair > 0.0: return "COOLDOWN_REPAIR"
			cd_repair = 15.0; return "BRIDGE_REPAIR"
	elif (not is_using_battle_form2()) and lp.distance_to(b2l(0.00, +2.10, 0.20)) < 2.05:
		return "FORM1_TACTICAL_SCAN"
	if lp.distance_to(b2l(-3.55, +0.24, 0.20)) < 2.15:
		if current_form == 0:
			manual_shutter_open = not manual_shutter_open
			return "TOGGLE_SHUTTER"
		return "AIRDROP_GROUND"
	return ""


func get_context_prompt(player_global_pos: Vector3, auto_turret_on: bool) -> String:
	var lp := to_local(player_global_pos)
	if lp.distance_to(b2l(0.00, -0.22, 0.20)) < 2.25:
		return "[E] NGỒI LẠI GHẾ CHỈ HUY TRƯỞNG!  ([\\] Đổi Dạng 1A/2 · [[] 2A/2B · []] Đèn Volcanic)"
	if is_using_battle_form2() and team_stations_deployed:
		if lp.distance_to(b2l(0.00, +1.36, 0.26)) < 1.85:
			return "BỆ #1 ĐỎ · Đang hồi nạp quá tải (%.0fs)..." % cd_overdrive if cd_overdrive > 0.0 else "[E] BỆ #1 ĐỎ · NẠP QUÁ TẢI +40% NĂNG LƯỢNG TUYỆT CHIÊU!"
		if lp.distance_to(b2l(-1.46, +0.86, 0.26)) < 1.85:
			return "[E] BỆ #2 XANH · AI THÁP PHÁO TỰ ĐỘNG YỂM TRỢ (%s)" % ("ĐANG BẬT" if auto_turret_on else "ĐANG TẮT")
		if lp.distance_to(b2l(+1.46, +0.86, 0.26)) < 1.85:
			return "BỆ #3 LỤC · Đang hồi sửa chữa giáp (%.0fs)..." % cd_repair if cd_repair > 0.0 else "[E] BỆ #3 LỤC · SỬA CHỮA GIÁP ANUBICIUM (+2.200 HP)!"
	elif is_using_battle_form2() and (not team_stations_deployed) and lp.distance_to(b2l(0.00, +1.36, 0.26)) < 2.05:
		return "SÀN HẬU ĐƠN CHỈ HUY (2A · rkyv_wide_135s) · Bấm [[] triển khai 5 Bệ Đồng Đội (2B)!"
	elif (not is_using_battle_form2()) and lp.distance_to(b2l(0.00, +2.10, 0.20)) < 2.05:
		return "[E] BẢNG TRẠNG THÁI DEKAROOM (2 SAO · 5 VẠCH ĐỎ) · QUÉT RADAR MEGALO CITY & SẠC +30% NĂNG LƯỢNG!"
	if lp.distance_to(b2l(-3.55, +0.24, 0.20)) < 2.15:
		return "CỬA CUỐN BUỒNG LÁI F5 · Bước ra Hành lang F5 hoặc bấm [E]" if current_form == 0 else "[E] CỬA ĐỔ BỘ S.P.D. · NHẢY DÙ XUỐNG MẶT ĐẤT CẠNH CHÂN ROBOT!"
	return ""


func step_bridge(dt: float, player_global_pos: Vector3, has_player_walking: bool, alert_on: bool) -> void:
	var pf := Engine.get_physics_frames()
	if pf == _last_step_frame:
		return
	_last_step_frame = pf
	var sdt := minf(dt, 0.05)
	_time += sdt
	alert_active = alert_on
	if cd_overdrive > 0.0: cd_overdrive = maxf(0.0, cd_overdrive - sdt)
	if cd_repair > 0.0: cd_repair = maxf(0.0, cd_repair - sdt)
	if _pilot_override_t > 0.0: _pilot_override_t = maxf(0.0, _pilot_override_t - sdt)
	if not is_visible_in_tree() and active_spark_count == 0:
		if pilot_anim != null and pilot_anim.active:
			pilot_anim.active = false
		if _activation_flash_t > 0.0:
			_activation_flash_t = maxf(0.0, _activation_flash_t - sdt)
		return
	if pilot_anim != null:
		var want_pa := seated_mode and pilot_dm_inst != null and pilot_dm_inst.visible
		if pilot_anim.active != want_pa:
			pilot_anim.active = want_pa

	# 1. Animate SWP34 Buttons, Red-Tipped Toggles, Dual Command Sticks, Launch Lever & Guarded Red-Alert Switch [B]!
	if _activation_flash_t > 0.0:
		_activation_flash_t = maxf(0.0, _activation_flash_t - sdt)
		if _activation_flash_t <= 0.0:
			_launch_stick_target = 0.0; _dbds_headline = ""; _dbds_subline = ""; _dbds_dirty = true
	var stick_goal := _launch_stick_target if (_activation_flash_t > 0.0 or _lever_grip_active) else _loco_stick_deg
	_launch_stick_angle = move_toward(_launch_stick_angle, stick_goal, sdt * 115.0)
	if _f2_launch_stick != null:
		_f2_launch_stick.rotation_degrees.x = _launch_stick_angle
	if _f1_launch_stick != null:
		_f1_launch_stick.rotation_degrees.x = _launch_stick_angle
	if _cmd_stick_r_piv != null:
		_cmd_stick_r_piv.rotation_degrees = Vector3(_loco_stick_deg * 0.9, 0.0, -_loco_steer_deg * 0.8)
	if _cmd_stick_l_piv != null:
		_cmd_stick_l_piv.rotation_degrees = Vector3(_loco_stick_deg * 0.55, 0.0, -_loco_steer_deg * 0.5)

	for bi in 3:
		if _swp_btn_press[bi] > 0.0:
			_swp_btn_press[bi] = maxf(0.0, _swp_btn_press[bi] - sdt * 3.5)
		if bi < _f2_swp_btns.size() and _f2_swp_btns[bi] != null:
			_f2_swp_btns[bi].position.y = _f2_swp_btn_y0[bi] - 0.008 * _swp_btn_press[bi]
		if bi < _f1_swp_btns.size() and _f1_swp_btns[bi] != null:
			_f1_swp_btns[bi].position.y = _f1_swp_btn_y0[bi] - 0.008 * _swp_btn_press[bi]
		var pulse := (0.22 + 2.6 * _swp_btn_press[bi]) if _activation_flash_t <= 0.0 else (0.30 + 2.8 * maxf(0.0, sin(_time * 16.0 - float(bi) * 1.4)))
		if bi < _swp_btn_mats.size():
			_swp_btn_mats[bi].emission_energy_multiplier = pulse
		var tg_t := (26.0 if (_activation_flash_t > 0.0 or alert_on) else (-24.0 if bi != 1 else 24.0))
		if bi < _f2_swp_togs.size() and _f2_swp_togs[bi] != null:
			_f2_swp_togs[bi].rotation_degrees.x = lerpf(_f2_swp_togs[bi].rotation_degrees.x, tg_t, clampf(sdt * 12.0, 0.0, 1.0))
		if bi < _f1_swp_togs.size() and _f1_swp_togs[bi] != null:
			_f1_swp_togs[bi].rotation_degrees.x = lerpf(_f1_swp_togs[bi].rotation_degrees.x, tg_t, clampf(sdt * 12.0, 0.0, 1.0))

	if _swp_green_led_mat != null:
		_swp_green_led_mat.emission_energy_multiplier = 7.5 if _activation_flash_t > 0.0 else 1.5
	if _license_led_mat != null:
		_license_led_mat.emission_energy_multiplier = 6.2 if _activation_flash_t > 0.0 else (1.4 + 0.5 * sin(_time * 4.0))

	# Smooth hydraulic deploy/retract for Form 2 Team Stations (2A Solo Bare Deck <-> 2B Full 6-Station Bridge!)
	var tgt_dep := 1.0 if team_stations_deployed else 0.0
	if absf(_team_deploy_frac - tgt_dep) > 0.001:
		_team_deploy_frac = move_toward(_team_deploy_frac, tgt_dep, sdt * 2.15)
		_apply_team_stations_visual()
		if team_stations_deployed and not _was_team_locked and _team_deploy_frac >= 0.985:
			_was_team_locked = true
			if seated_mode or walk_mode:
				apply_bridge_impulse(Vector3(0.0, -0.055, 0.0), Vector3(0.32, 0.0, 0.0), false, 0.0, false)
		elif not team_stations_deployed:
			_was_team_locked = false
	# Smooth hydraulic deploy/retract for Form 1A Crawler `D.B.D.S.` Console (HQ=0.0 flush desk <-> Crawler=1.0 raised helm!)
	var tgt_crwl := 1.0 if ((not is_using_battle_form2()) and current_form == 1) else 0.0
	if absf(_crawler_console_frac - tgt_crwl) > 0.001:
		_crawler_console_frac = move_toward(_crawler_console_frac, tgt_crwl, sdt * 4.2)
		_apply_crawler_console_visual()
	# Live tactile animation for Form 1A Crawler Roller Throttle & Right Pistol-Grip Stick (`crwl_80s.jpg`)!
	if crawler_roller != null and cockpit_form1_inst != null and cockpit_form1_inst.visible and _crawler_console_frac > 0.015:
		crawler_roller.rotation.x = _crawler_roller_spin
	if crawler_stick != null and cockpit_form1_inst != null and cockpit_form1_inst.visible and _crawler_console_frac > 0.015:
		crawler_stick.rotation_degrees = Vector3(_crawler_stick_pitch, 0.0, _crawler_stick_roll)

	var eff_mode := light_mode
	if eff_mode == BridgeLightMode.NORMAL and (manual_volcanic_dark or _combat_focus_dark):
		eff_mode = BridgeLightMode.VOLCANIC_DARK
	var red_active := (red_light_on or alert_on or light_mode == BridgeLightMode.ALERT) and (eff_mode != BridgeLightMode.BLACKOUT) and (eff_mode != BridgeLightMode.VOLCANIC_DARK)
	_red_toggle_anim = lerpf(_red_toggle_anim, 1.0 if red_active else 0.0, clampf(sdt * 14.0, 0.0, 1.0))
	if _f2_alert_btn != null:
		_f2_alert_btn.position.y = _f2_alert_btn_y0 - 0.008 * _red_toggle_anim
	if _f1_alert_btn != null:
		_f1_alert_btn.position.y = _f1_alert_btn_y0 - 0.008 * _red_toggle_anim
	if _f2_alert_tog != null:
		_f2_alert_tog.rotation_degrees.x = lerpf(-32.0, +32.0, _red_toggle_anim)
	if _f1_alert_tog != null:
		_f1_alert_tog.rotation_degrees.x = lerpf(-32.0, +32.0, _red_toggle_anim)

	# 2. Silky Continuous Exponential-Damped Warship Lighting (`NORMAL`, `ALERT`, `BLACKOUT`, `SURGE`, `VOLCANIC_DARK`)
	if eff_mode == BridgeLightMode.NORMAL and (red_active or _activation_flash_t > 0.0):
		eff_mode = BridgeLightMode.ALERT
	var is_f2 := is_using_battle_form2()
	var is_2a_solo := is_f2 and (not team_stations_deployed)
	# Authentic 2004 Toei Blu-ray Master Calibration (Pass 2 Neutral Gunmetal Restraint!):
	# - Form 1A (`tn_01`/`crwl_80s`): matte cool-neutral steel walls (S~0.24) + darker 1P studio contrast (NO daylight wash, NO neon blue walls!)
	# - Form 2B (`DekaBaseRobo_Cockpit.png`): clean 5800K neutral battleship gunmetal (`S~0.20, B-R~0.00`) + crisp icy-white runes!
	var tgt_m_ceil := 0.50 if is_f2 else 0.44
	var tgt_m_frieze := 0.62 if is_f2 else 0.64
	var tgt_m_rooms := 0.92 if is_f2 else 0.94
	var tgt_m_cons := 0.88 if is_f2 else 0.98
	var tgt_m_led := 0.96
	var tgt_warm_frieze := 0.0
	var tgt_dark_sil := 0.0
	var tgt_bo_alpha := 0.0
	var tgt_bo_col := Color(0.010, 0.018, 0.048, 1.0)
	var tgt_alb := Color(0.68, 0.70, 0.69, 1.0) if is_2a_solo else (Color(0.86, 0.87, 0.85, 1.0) if is_f2 else Color(0.84, 0.86, 0.85, 1.0))
	var want_spot := 1.85 if is_2a_solo else (2.28 if is_f2 else 2.45)
	var want_front := 0.42 if is_2a_solo else (0.46 if is_f2 else 0.38)
	var spot_col := Color(0.92, 0.96, 0.95) if is_2a_solo else (Color(0.98, 0.98, 0.96) if is_f2 else Color(0.94, 0.97, 1.00))
	var amb_col := Color(0.24, 0.29, 0.32) if is_2a_solo else (Color(0.25, 0.27, 0.26) if is_f2 else Color(0.16, 0.22, 0.28))
	var amb_en := 0.56 if is_2a_solo else (0.42 if is_f2 else 0.24)
	var kill_refl := false
	var tgt_l_main_c := Color(0.90, 0.95, 0.98) if not is_f2 else (Color(0.88, 0.94, 0.96) if is_2a_solo else Color(0.96, 0.97, 0.95))
	var tgt_l_rim_c := Color(0.62, 0.84, 0.96) if not is_f2 else (Color(0.82, 0.90, 0.94) if is_2a_solo else Color(0.92, 0.94, 0.92))
	var tgt_e_main := 0.72 if not is_f2 else (1.05 if is_2a_solo else 1.18)
	var tgt_e_rim := 0.46 if not is_f2 else (0.76 if is_2a_solo else 0.56)
	var tgt_e_rear := 0.0 # Consolidated into _l_main + studio_amb_energy (-1 overlapping OmniLight, +30 FPS in F5 Bridge!)
	var tgt_e_surge := 0.0
	var want_volc_crest := 0.0

	match eff_mode:
		BridgeLightMode.BLACKOUT:
			tgt_m_ceil = 0.02; tgt_m_frieze = 0.06; tgt_m_rooms = 0.14; tgt_m_cons = 0.08; tgt_m_led = 0.42
			tgt_dark_sil = 1.0; tgt_bo_alpha = 0.86; tgt_bo_col = Color(0.012, 0.038, 0.12, 1.0)
			tgt_alb = Color(0.12, 0.16, 0.28, 1.0)
			want_spot = 0.22; want_front = 0.06; spot_col = Color(0.18, 0.44, 1.0)
			amb_col = Color(0.015, 0.042, 0.11); amb_en = 0.34; kill_refl = true
			tgt_l_main_c = Color(0.10, 0.34, 0.98); tgt_l_rim_c = Color(0.18, 0.56, 1.0)
			tgt_e_main = 0.35; tgt_e_rim = 0.68; tgt_e_rear = 0.18; tgt_e_surge = 0.0
		BridgeLightMode.VOLCANIC_DARK:
			# Exact `ep16_49s.jpg` / `ep16_59s.jpg` / `ep44_118s.jpg`: Overhead 'H' skylights OFF,
			# pitch-obsidian cabin silhouette (>50:1 contrast), warm peach-ivory `\___/` + `SPD` frieze BLAZING,
			# 4 CRTs BRIGHT, subtle coral-amber silhouette rim on DekaMaster & cool silver rim on POLICE crest!
			tgt_m_ceil = 0.04; tgt_m_frieze = 2.35; tgt_m_rooms = 1.72; tgt_m_cons = 0.28; tgt_m_led = 1.02
			tgt_warm_frieze = 1.0; tgt_dark_sil = 1.0; tgt_bo_alpha = 0.82; tgt_bo_col = Color(0.008, 0.012, 0.024, 1.0)
			tgt_alb = Color(0.10, 0.11, 0.14, 1.0)
			want_spot = 0.0; want_front = 0.18; spot_col = Color(0.95, 0.60, 0.38)
			amb_col = Color(0.012, 0.016, 0.024); amb_en = 0.16; kill_refl = true
			tgt_l_main_c = Color(0.14, 0.24, 0.42); tgt_l_rim_c = Color(1.0, 0.48, 0.28)
			tgt_e_main = 0.0; tgt_e_rim = 0.34; tgt_e_rear = 0.0; tgt_e_surge = 0.0; want_volc_crest = 0.58
		BridgeLightMode.SURGE:
			tgt_m_ceil = 1.15; tgt_m_frieze = 1.18; tgt_m_rooms = 1.18; tgt_m_cons = 1.18; tgt_m_led = 1.32
			tgt_alb = Color(0.90, 0.96, 0.98, 1.0)
			want_spot = 3.6; want_front = 0.82; spot_col = Color(0.82, 0.98, 1.0)
			amb_col = Color(0.42, 0.54, 0.58); amb_en = 0.95
			tgt_l_main_c = Color(0.76, 0.96, 0.98); tgt_l_rim_c = Color(0.45, 0.88, 0.95)
			tgt_e_main = 2.2; tgt_e_rim = 1.6; tgt_e_rear = 1.5; tgt_e_surge = 2.0
		BridgeLightMode.ALERT:
			# Authentic `ep44_30s`/`ep44_122s`/`crwl_3s` Crimson Chiaroscuro Alert:
			# Retains crisp cool-steel base ambient (#5A7783) & clean neutral hero top key UNDERNEATH directional crimson strobes (ZERO muddy red soup!)
			tgt_m_ceil = 0.28; tgt_m_frieze = 0.50; tgt_m_rooms = 0.94; tgt_m_cons = 0.80; tgt_m_led = 1.28
			tgt_alb = Color(0.86, 0.85, 0.88, 1.0)
			want_spot = 1.95; want_front = 0.38; spot_col = Color(0.95, 0.92, 0.94)
			amb_col = Color(0.16, 0.20, 0.24); amb_en = 0.38
			tgt_l_main_c = Color(0.74, 0.84, 0.94); tgt_l_rim_c = Color(1.00, 0.14, 0.18)
			tgt_e_main = 0.68; tgt_e_rim = 1.28; tgt_e_rear = 0.52; tgt_e_surge = 0.0
		_:
			if is_2a_solo:
				tgt_m_ceil = 0.16; tgt_m_frieze = 0.24; tgt_m_rooms = 0.82; tgt_m_cons = 0.68; tgt_m_led = 0.90

	var emit_key := "%d_%d_%d_%d" % [eff_mode, 1 if is_f2 else 0, 1 if is_2a_solo else 0, 1 if _power_flicker_t > 0.0 else 0]
	if emit_key != _last_emit_key:
		_last_emit_key = emit_key
		_light_settled = false

	var l_blend := 1.0 if (_force_instant_light or eff_mode == BridgeLightMode.SURGE) else (1.0 - exp(-sdt * 9.5))
	studio_amb_col = studio_amb_col.lerp(amb_col, l_blend)
	studio_amb_energy = lerpf(studio_amb_energy, amb_en, l_blend)
	studio_kill_sky_refl = kill_refl
	if (not _light_settled or _force_instant_light) and _l_main != null and _l_rim != null and _l_surge != null:
		_cur_l_main_col = _cur_l_main_col.lerp(tgt_l_main_c, l_blend)
		_cur_l_rim_col = _cur_l_rim_col.lerp(tgt_l_rim_c, l_blend)
		_cur_l_spot_col = _cur_l_spot_col.lerp(spot_col, l_blend)
		_l_main.light_color = _cur_l_main_col
		_l_rim.light_color = _cur_l_rim_col
		_l_main.light_energy = lerpf(_l_main.light_energy, tgt_e_main, l_blend)
		_l_main.visible = (_l_main.light_energy > 0.02)
		_l_rim.light_energy = lerpf(_l_rim.light_energy, tgt_e_rim, l_blend)
		_l_rim.visible = (_l_rim.light_energy > 0.02)
		var dark_no_spec := (eff_mode == BridgeLightMode.VOLCANIC_DARK or eff_mode == BridgeLightMode.BLACKOUT)
		_l_main.light_specular = 0.0 if dark_no_spec else 1.0
		_l_rim.light_specular = 0.0 if dark_no_spec else 1.0
		if _l_rear_fill != null:
			_l_rear_fill.light_energy = lerpf(_l_rear_fill.light_energy, tgt_e_rear, l_blend)
			_l_rear_fill.visible = (_l_rear_fill.light_energy > 0.02)
			_l_rear_fill.light_specular = 0.0 if dark_no_spec else 1.0
		_l_surge.light_color = Color(0.78, 0.96, 1.0)
		_l_surge.light_energy = lerpf(_l_surge.light_energy, tgt_e_surge, l_blend)
		_l_surge.visible = (_l_surge.light_energy > 0.015)
		if _l_key_spot != null:
			_l_key_spot.light_color = _cur_l_spot_col
			_l_key_spot.light_energy = lerpf(_l_key_spot.light_energy, want_spot, l_blend)
			_l_key_spot.visible = (_l_key_spot.light_energy > 0.02)
		if _l_front_desk != null:
			_l_front_desk.light_color = Color(0.96, 0.56, 0.36) if eff_mode == BridgeLightMode.VOLCANIC_DARK else (Color(0.92, 0.96, 1.0) if not is_f2 else Color(0.90, 0.97, 0.97))
			_l_front_desk.light_energy = lerpf(_l_front_desk.light_energy, want_front, l_blend)
			_l_front_desk.visible = (_l_front_desk.light_energy > 0.02)
		if _l_volc_crest_rim != null:
			_l_volc_crest_rim.light_energy = lerpf(_l_volc_crest_rim.light_energy, want_volc_crest, l_blend)
			_l_volc_crest_rim.visible = (_l_volc_crest_rim.light_energy > 0.02)

	if not _light_settled or _power_flicker_t > 0.0:
		var flick := 1.0
		if _power_flicker_t > 0.0:
			_power_flicker_t = maxf(0.0, _power_flicker_t - sdt)
			flick = 0.46 + 0.54 * absf(sin(_time * 48.0))
		_cur_m_ceil = lerpf(_cur_m_ceil, tgt_m_ceil, l_blend)
		_cur_m_frieze = lerpf(_cur_m_frieze, tgt_m_frieze, l_blend)
		_cur_m_rooms = lerpf(_cur_m_rooms, tgt_m_rooms, l_blend)
		_cur_m_cons = lerpf(_cur_m_cons, tgt_m_cons, l_blend)
		_cur_m_led = lerpf(_cur_m_led, tgt_m_led, l_blend)
		_cur_alb_tint = _cur_alb_tint.lerp(tgt_alb, l_blend)
		_cur_frieze_warm = lerpf(_cur_frieze_warm, tgt_warm_frieze, l_blend)
		_cur_dark_sil = lerpf(_cur_dark_sil, tgt_dark_sil, l_blend)
		_cur_blackout_alpha = lerpf(_cur_blackout_alpha, tgt_bo_alpha, l_blend)
		_cur_blackout_col = _cur_blackout_col.lerp(tgt_bo_col, l_blend)
		for bm_d in _cockpit_base_mats:
			var bst := bm_d["mat"] as StandardMaterial3D
			var bc := bm_d["base_alb"] as Color
			if bm_d.get("is_crest", false):
				var c_tint := _cur_alb_tint.lerp(Color(0.38, 0.44, 0.50, 1.0), _cur_dark_sil)
				bst.albedo_color = Color(bc.r * c_tint.r, bc.g * c_tint.g, bc.b * c_tint.b, bc.a)
				var want_ce := (0.28 * _cur_dark_sil) if (eff_mode == BridgeLightMode.VOLCANIC_DARK and is_f2) else 0.0
				bst.emission_enabled = (want_ce > 0.005)
				if bst.emission_enabled:
					bst.emission_texture = bst.albedo_texture
					bst.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					bst.emission = Color(0.56, 0.68, 0.80)
					bst.emission_energy_multiplier = want_ce
			else:
				bst.albedo_color = Color(bc.r * _cur_alb_tint.r, bc.g * _cur_alb_tint.g, bc.b * _cur_alb_tint.b, bc.a)
		for em_d in _cockpit_emit_mats:
			var role := str(em_d.get("role", "console_screens"))
			var r_mult := _cur_m_cons
			if role == "ceiling_led": r_mult = _cur_m_ceil
			elif role == "circuit_frieze": r_mult = _cur_m_frieze
			elif role == "room_screens": r_mult = _cur_m_rooms
			elif role == "console_led": r_mult = _cur_m_led
			if em_d.has("mat"):
				var st := em_d["mat"] as StandardMaterial3D
				st.emission_energy_multiplier = float(em_d["base"]) * r_mult * flick
				if role == "ceiling_led":
					var b_alb := em_d.get("base_alb", Color.WHITE) as Color
					st.albedo_color = b_alb.lerp(Color(0.04, 0.05, 0.07, b_alb.a), _cur_dark_sil)
				elif role == "circuit_frieze":
					# Normal Patrol: crisp icy-white #EEF7F7 (zero yellow cast!). Volcanic Dark: warm coral-peach #FF8852 rolling to pale peach-ivory #D4A088 under AgX!
					var icy_base := Color(0.92, 0.99, 1.00)
					st.emission = icy_base.lerp(Color(1.00, 0.56, 0.36), _cur_frieze_warm)
			elif em_d.has("smat"):
				var p_name := str(em_d.get("param", "emit_mult"))
				(em_d["smat"] as ShaderMaterial).set_shader_parameter(p_name, float(em_d["base"]) * r_mult * flick)
		var err_sum := absf(_cur_m_ceil - tgt_m_ceil) + absf(_cur_m_frieze - tgt_m_frieze) + absf(_cur_frieze_warm - tgt_warm_frieze) + absf(_cur_dark_sil - tgt_dark_sil) + absf(_cur_blackout_alpha - tgt_bo_alpha) + absf(_cur_alb_tint.r - tgt_alb.r) + absf(_cur_alb_tint.g - tgt_alb.g) + absf(_cur_alb_tint.b - tgt_alb.b)
		if err_sum < 0.004 and _power_flicker_t <= 0.0:
			_light_settled = true

	# 3. Multi-Body 6-DOF Damped Spring Physics + Hydraulic Seat Compression + 4-Pass 2-Bone IK!
	if not _qa_freeze_sparks:
		_quake_vel += (-36.0 * _quake_pos - 6.0 * _quake_vel) * sdt
		_quake_pos = (_quake_pos + _quake_vel * sdt).clamp(Vector3(-0.15, -0.19, -0.15), Vector3(0.15, 0.15, 0.15))
		_quake_rot_vel += (-30.0 * _quake_rot_deg - 5.4 * _quake_rot_vel) * sdt
		_quake_rot_deg = (_quake_rot_deg + _quake_rot_vel * sdt).clamp(Vector3(-6.5, -3.5, -7.5), Vector3(6.5, 3.5, 7.5))
		_pilot_jolt_vel += (-94.0 * _pilot_jolt_rot - 8.8 * _pilot_jolt_vel) * sdt
		_pilot_jolt_rot = (_pilot_jolt_rot + _pilot_jolt_vel * sdt).clamp(Vector3(-0.32, -0.32, -0.34), Vector3(0.32, 0.32, 0.34))
		_seat_vel += (-110.0 * _seat_heave - 10.0 * _seat_vel) * sdt
		_seat_heave = clampf(_seat_heave + _seat_vel * sdt, -0.028, 0.016)
		last_seat_drop_mm = maxf(last_seat_drop_mm * maxf(0.0, 1.0 - sdt * 1.4), absf(_seat_heave) * 1000.0)
		_fov_vel += (-105.0 * _fov_kick - 11.5 * _fov_vel) * sdt
		_fov_kick = clampf(_fov_kick + _fov_vel * sdt, -5.0, 6.5)

	if _switch_reach_timer > 0.0:
		_switch_reach_timer = maxf(0.0, _switch_reach_timer - sdt)
	_switch_reach_01 = lerpf(_switch_reach_01, 1.0 if _switch_reach_timer > 0.08 else 0.0, clampf(sdt * 12.0, 0.0, 1.0))

	if pilot_dm_inst != null and seated_mode:
		var tot_p := _quake_pos + _loco_pos * bridge_shake_scale
		var tot_r := _quake_rot_deg + _loco_rot_deg * bridge_shake_scale
		var seat_y_boost := 0.075 if pilot_role == "dekared" else 0.0
		var seat_z_base := -0.38 if _lever_grip_active else -0.22
		pilot_dm_inst.position = Vector3(0.0, 0.02 + seat_y_boost + _seat_heave, seat_z_base) + tot_p * Vector3(0.28, 0.38, 0.30)
		pilot_dm_inst.rotation_degrees = Vector3(tot_r.x * 0.45, 180.0, tot_r.z * 0.55)
		if _ik_mod != null:
			var baked_override := (_pilot_override_t > 0.0)
			_ik_mod.ik_weight = lerpf(_ik_mod.ik_weight, 0.0 if baked_override else 1.0, clampf(sdt * 10.0, 0.0, 1.0))
			_ik_mod.steer_rad = deg_to_rad(_loco_steer_deg)
			_ik_mod.throttle_in = clampf(-_loco_stick_deg / 16.0, -1.0, 1.0)
			_ik_mod.switch_reach_01 = _switch_reach_01
			_ik_mod.switch_reach_right = _switch_reach_right
			_ik_mod.switch_target_node = _switch_target_node
			_ik_mod.jolt_rot = _pilot_jolt_rot

	if cam_1p_helm != null:
		var base_1p_fov := (78.0 if ((not is_using_battle_form2()) and current_form == 1) else 76.0) + user_fov_offset
		cam_1p_helm.fov = clampf(base_1p_fov + _fov_kick, 62.0, 96.0)
	if cam_toei_front != null:
		var q_off := get_quake_cam_offset()
		cam_toei_front.position = Vector3(0.0, 1.18, -3.08) + q_off * 0.45
		cam_toei_front.fov = clampf(60.0 + user_fov_offset * 0.55 + _fov_kick * 0.45, 50.0, 76.0)

	# 4. Live 10Hz `D.B.D.S.` Desk Display + All 4 Overhead CRTs RGB Glitch!
	if not _qa_freeze_sparks:
		_damage_glitch = maxf(0.0, _damage_glitch - sdt * 1.8)
	var bdim := (0.65 if _power_flicker_t > 0.0 else 0.0)
	var br_odd := (Engine.get_process_frames() & 1) == 1
	var crt_sig := "%d_%d_%d_%d" % [1 if red_active else 0, 1 if eff_mode == BridgeLightMode.SURGE else 0, int(round(_damage_glitch * 50.0)), int(round(bdim * 20.0))]
	if not br_odd and crt_sig != _last_crt_sig:
		_last_crt_sig = crt_sig
		if _dbds_sh_mat != null:
			_dbds_sh_mat.set_shader_parameter("alert_lvl", 1.0 if red_active else 0.0)
			_dbds_sh_mat.set_shader_parameter("power_surge", 1.0 if eff_mode == BridgeLightMode.SURGE else 0.0)
			_dbds_sh_mat.set_shader_parameter("damage_glitch", _damage_glitch)
			_dbds_sh_mat.set_shader_parameter("brownout_dim", bdim)
		for cm in _crt_sh_mats:
			cm.set_shader_parameter("damage_glitch", _damage_glitch)
			cm.set_shader_parameter("brownout_dim", bdim)
			cm.set_shader_parameter("alert_lvl", 1.0 if red_active else 0.0)

	if _dbds_vp != null and _dbds_pending_disable:
		_dbds_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_dbds_pending_disable = false
	_dbds_accum += sdt
	var dbds_visible_now := is_visible_in_tree() and (seated_mode or walk_mode) and not (cam_toei_front != null and cam_toei_front.current)
	if br_odd and _dbds_vp != null and _dbds_canvas != null and dbds_visible_now and (_dbds_dirty or _dbds_accum >= 0.14):
		var d_sig := "%d|%d|%d|%d|%d|%d|%s|%s|%s" % [
			current_form, int(_tel_hp), int(_tel_volcanic), int(_tel_speed), int(_tel_boss_dist),
			1 if red_active else 0, _dbds_headline, _dbds_subline, _tel_action
		]
		if _dbds_dirty or d_sig != _dbds_last_sig or (red_active and _dbds_accum >= 0.35):
			_dbds_accum = 0.0; _dbds_dirty = false; _dbds_last_sig = d_sig
			_dbds_canvas.form_idx = current_form
			_dbds_canvas.hp = _tel_hp; _dbds_canvas.max_hp = _tel_max_hp
			_dbds_canvas.volcanic = _tel_volcanic; _dbds_canvas.speed_kmh = _tel_speed
			_dbds_canvas.g_force = _tel_gforce; _dbds_canvas.boss_dist = _tel_boss_dist
			_dbds_canvas.red_on = red_active; _dbds_canvas.headline = _dbds_headline; _dbds_canvas.subline = _dbds_subline
			_dbds_canvas.action_txt = _tel_action; _dbds_canvas.t_anim = _time
			_dbds_canvas.queue_redraw()
			_dbds_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			_dbds_pending_disable = true

	# 5. Zero-GC Pyrotechnic Pools (28 Bouncing Sparks, 10 Smoke, 24 Debris, 6 Arcs) + Armored Windshield FX!
	var sp_cnt := 0
	for sp in _sparks:
		var lf := float(sp["life"])
		if lf <= 0.0: continue
		if not _qa_freeze_sparks:
			lf -= sdt; sp["life"] = lf
		var mi: MeshInstance3D = sp["node"]
		if lf <= 0.0: mi.visible = false
		else:
			sp_cnt += 1
			if not _qa_freeze_sparks:
				var v: Vector3 = sp["vel"]; v.y -= 10.4 * sdt
				var np := mi.position + v * sdt
				if np.y < 1.02 and absf(np.x) < 1.15 and np.z < -0.75 and v.y < 0.0:
					np.y = 1.02; v.y = -v.y * 0.46; v.x *= 0.78; v.z *= 0.78
				elif np.y < 0.05 and v.y < 0.0:
					np.y = 0.05; v.y = -v.y * 0.40; v.x *= 0.74; v.z *= 0.74
				sp["vel"] = v; mi.position = np
				if v.length_squared() > 0.02:
					var vn := v.normalized()
					mi.basis = Basis.looking_at(vn, Vector3.RIGHT if absf(vn.y) > 0.98 else Vector3.UP)
	active_spark_count = sp_cnt

	var sm_cnt := 0
	for sm_pf in _smoke_puffs:
		var lf := float(sm_pf["life"])
		if lf <= 0.0: continue
		if not _qa_freeze_sparks: lf -= sdt; sm_pf["life"] = lf
		var smi: MeshInstance3D = sm_pf["node"]
		if lf <= 0.0: smi.visible = false
		else:
			sm_cnt += 1
			var ratio := clampf(lf / maxf(0.1, float(sm_pf["max_life"])), 0.0, 1.0)
			if not _qa_freeze_sparks: smi.position += (sm_pf["vel"] as Vector3) * sdt
			smi.scale = Vector3.ONE * lerpf(float(sm_pf["scale0"]) * 2.2, float(sm_pf["scale0"]), ratio)
			(sm_pf["mat"] as ShaderMaterial).set_shader_parameter("fade", smoothstep(0.0, 0.25, ratio) * smoothstep(1.0, 0.78, ratio))
	active_smoke_count = sm_cnt

	var db_cnt := 0
	for db in _debris:
		var lf := float(db["life"])
		if lf <= 0.0: continue
		if not _qa_freeze_sparks: lf -= sdt; db["life"] = lf
		var dmi: MeshInstance3D = db["node"]
		if lf <= 0.0: dmi.visible = false
		else:
			db_cnt += 1
			if not _qa_freeze_sparks:
				var v: Vector3 = db["vel"]; v.y -= 2.4 * sdt; v *= exp(-sdt * 1.7)
				db["vel"] = v; dmi.position += v * sdt; dmi.rotation += (db["spin"] as Vector3) * sdt
	active_debris_count = db_cnt

	var arc_cnt := 0
	for ab in _arc_bolts:
		var lf := float(ab["life"])
		if lf <= 0.0: continue
		if not _qa_freeze_sparks: lf -= sdt; ab["life"] = lf
		var ami: MeshInstance3D = ab["node"]
		if lf <= 0.0: ami.visible = false
		else:
			arc_cnt += 1
			var pulse := clampf(lf / maxf(0.1, float(ab["max_life"])), 0.0, 1.0)
			var snap := 1.0 if sin(_time * 48.0 + float(arc_cnt) * 2.3) > -0.25 else 0.15
			(ab["mat"] as ShaderMaterial).set_shader_parameter("intensity", pulse * snap * 1.35)
	active_arc_count = arc_cnt

	if _spark_light != null:
		_spark_light.light_energy = lerpf(_spark_light.light_energy, 0.0, clampf(sdt * 10.0, 0.0, 1.0)) if sp_cnt == 0 else maxf(1.8, _spark_light.light_energy - sdt * 4.0)
		_spark_light.visible = (_spark_light.light_energy > 0.04)
	if _l_battle_flash != null and _l_battle_flash.visible:
		_l_battle_flash.light_energy = maxf(0.0, _l_battle_flash.light_energy - sdt * 14.0)
		if _l_battle_flash.light_energy <= 0.04:
			_l_battle_flash.visible = false

	# Armored Panoramic Windshield FX (auto-hides when idle -> 0.00ms GPU cost!)
	var low_hp_cr := clampf((0.68 - _tel_hp / maxf(1.0, _tel_max_hp)) * 1.3, 0.0, 0.85)
	if not _qa_freeze_sparks:
		_ws_crack = maxf(low_hp_cr, maxf(0.0, _ws_crack - sdt * 0.09))
		_ws_ripple = maxf(0.0, _ws_ripple - sdt * 2.1)
		_ws_arc = maxf(0.0, _ws_arc - sdt * 2.4)
	if _ws_fx_mesh != null and _ws_fx_mat != null:
		var show_ws := (seated_mode or walk_mode) and (not (cam_toei_front != null and cam_toei_front.current)) and (_ws_crack > 0.01 or _ws_ripple > 0.01 or _ws_arc > 0.01 or _ws_streak > 0.01)
		_ws_fx_mesh.visible = show_ws
		if show_ws:
			_ws_fx_mat.set_shader_parameter("crack_lvl", _ws_crack)
			_ws_fx_mat.set_shader_parameter("impact_ripple", _ws_ripple)
			_ws_fx_mat.set_shader_parameter("impact_uv", _ws_impact_uv)
			_ws_fx_mat.set_shader_parameter("energy_arc", _ws_arc)
			_ws_fx_mat.set_shader_parameter("speed_streak", _ws_streak)
			_ws_fx_mat.set_shader_parameter("arc_color", _ws_arc_col)

	if _blackout_tint != null:
		var show_dark_curtain := _cur_blackout_alpha > 0.015
		_blackout_tint.visible = show_dark_curtain
		if show_dark_curtain and _blackout_tint_mat != null:
			_blackout_tint_mat.albedo_color = Color(_cur_blackout_col.r, _cur_blackout_col.g, _cur_blackout_col.b, _cur_blackout_alpha)

	var is_alert_pulsing := (eff_mode != BridgeLightMode.BLACKOUT and eff_mode != BridgeLightMode.VOLCANIC_DARK) and (red_active or eff_mode == BridgeLightMode.ALERT)
	var steady_mode := 2 if is_alert_pulsing else (1 if (eff_mode == BridgeLightMode.BLACKOUT or eff_mode == BridgeLightMode.VOLCANIC_DARK) else 0)
	if is_alert_pulsing or steady_mode != _last_alert_steady:
		_last_alert_steady = steady_mode
		for i in _alert_lights.size():
			if steady_mode == 1:
				_alert_lights[i].light_energy = 0.0; _alert_lights[i].visible = false
				if i < _red_lamp_mats.size(): _red_lamp_mats[i].emission_energy_multiplier = 0.04
			elif is_alert_pulsing:
				var pulse_r := 0.5 + 0.5 * sin(_time * 8.5 + float(i) * PI)
				_alert_lights[i].light_energy = 1.45 + 1.95 * pulse_r; _alert_lights[i].visible = true
				if i < _red_lamp_mats.size(): _red_lamp_mats[i].emission_energy_multiplier = 2.4 + 6.5 * pulse_r
			else:
				_alert_lights[i].light_energy = 0.0; _alert_lights[i].visible = false
				if i < _red_lamp_mats.size(): _red_lamp_mats[i].emission_energy_multiplier = 0.08
		if _red_switch_mat != null:
			_red_switch_mat.emission_energy_multiplier = (3.8 + 1.4 * sin(_time * 8.5)) if red_active else 0.65

	# 6. Rolling Airlock Door (syncs BOTH Form 2 silver slats, Form 1A DekaRoom door & physical Jolt barrier!)
	var want_sh := 0.0
	if current_form == 0:
		var near_door := has_player_walking and to_local(player_global_pos).distance_to(b2l(-3.75, +0.24, 0.90)) < 3.60
		want_sh = 1.0 if (manual_shutter_open or near_door) else 0.0
	var sh_open_now := want_sh > 0.5
	if sh_open_now != _was_shutter_open:
		_was_shutter_open = sh_open_now
		if sfx and (has_player_walking or seated_mode):
			sfx.play_sfx("hq_shutter_roll", -3.5, 0.03)
	cockpit_door_open = move_toward(cockpit_door_open, want_sh, sdt * 3.6)
	if _lights_root != null and current_form == 0:
		var want_br_lt := seated_mode or walk_mode or cockpit_door_open > 0.02
		if _lights_root.visible != want_br_lt:
			_lights_root.visible = want_br_lt
	var sy := lerpf(1.0, 0.06, cockpit_door_open)
	if rolling_door != null:
		rolling_door.scale.y = sy
		rolling_door.position.y = (1.0 - sy) * 2.06
	if form1_door != null:
		form1_door.scale.y = sy
		form1_door.position.y = (1.0 - sy) * 2.06
	if _airlock_col_shape != null:
		var col_on_now := walk_mode or (current_form == 0 and not seated_mode)
		var want_airlock_dis := (not col_on_now) or (current_form == 0 and cockpit_door_open >= 0.42)
		if _airlock_col_shape.disabled != want_airlock_dis:
			_airlock_col_shape.disabled = want_airlock_dis
			_airlock_barrier.collision_layer = 0 if want_airlock_dis else 1
