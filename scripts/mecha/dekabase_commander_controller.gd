extends Node3D
class_name DekaBaseCommanderController
## Pass 2 — Bộ Điều Khiển Nhập Vai DekaMaster (1,80 m) cho `dekabase_viewer.tscn`:
## Tái sử dụng 100% logic Nội Thất Đại Sảnh 5 Tầng + 3 Cửa Nhỏ + Cầu Thang Mở 3,1m + Thang Máy Kính 4,0m
## có 5 Cổng Chắn An Toàn chống rơi hố & Màn Hình Báo Tầng 3D (`HqWalkableInterior`)!

const GLB_DEKAMASTER_PATH := "res://assets/models/dekamaster.glb"

var active: bool = false
var first_person: bool = false
var seated_in_cockpit: bool = false
var sfx: SpdSfxEngine = null
var _sit_timer: float = 0.0
var _prev_move_anim_pos: float = -1.0
var _prev_move_anim_name: String = ""
var _was_on_floor: bool = true
var _last_air_vy: float = 0.0
var _cam_land_dip: float = 0.0

var hq_interior: HqWalkableInterior
var _player: CharacterBody3D
var _dm_visual: Node3D
var _dm_anim: AnimationPlayer
var _cur_anim: String = ""
var _cam_pivot: Node3D
var _spring_arm: SpringArm3D
var _walk_cam: Camera3D
var _yaw: float = 0.0
var _pitch: float = -0.10
var _dragging: bool = false
var _context_hint: String = ""


static func b2g(bx: float, by: float, bz: float) -> Vector3:
	return Vector3(-bx, bz, by)


func _ready() -> void:
	name = "DekaBase_CommanderSystem"
	hq_interior = HqWalkableInterior.new()
	hq_interior.sfx = sfx
	add_child(hq_interior)
	_build_dekamaster_player()
	set_hq_interior_visible(false)
	set_walk_mode(false)


func _build_dekamaster_player() -> void:
	_player = CharacterBody3D.new()
	_player.name = "Commander_DekaMaster"
	_player.collision_layer = 2
	_player.collision_mask = 1
	_player.floor_max_angle = deg_to_rad(48.0)
	_player.floor_snap_length = 0.45
	_player.wall_min_slide_angle = deg_to_rad(10.0)
	add_child(_player)

	var col_s := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28; cap.height = 1.76
	col_s.shape = cap; col_s.position = Vector3(0.0, 0.88, 0.0)
	_player.add_child(col_s)

	_dm_visual = Node3D.new()
	_dm_visual.name = "DekaMaster_Visual"
	_player.add_child(_dm_visual)

	var dm_glb := GlbLoaderUtil.load_glb_scene(GLB_DEKAMASTER_PATH, true)
	if dm_glb != null:
		_dm_visual.add_child(dm_glb)
		_dm_anim = GlbLoaderUtil.find_animation_player(dm_glb)
		if _dm_anim != null:
			for an in _dm_anim.get_animation_list():
				var a := _dm_anim.get_animation(an)
				if a and (an.contains("Idle") or an.contains("Walk") or an.contains("Run") or an.contains("Pilot_")):
					a.loop_mode = Animation.LOOP_LINEAR
		print("DEKAMASTER_PLAYER_GLB_OK: %s (anims=%s)" % [GLB_DEKAMASTER_PATH, _dm_anim.get_animation_list() if _dm_anim else []])

	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0.0, 1.56, 0.0)
	_player.add_child(_cam_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = 3.20
	_spring_arm.margin = 0.22
	_spring_arm.collision_mask = 1
	_spring_arm.add_excluded_object(_player.get_rid())
	_cam_pivot.add_child(_spring_arm)

	_walk_cam = Camera3D.new()
	_walk_cam.fov = 66.0; _walk_cam.near = 0.08; _walk_cam.far = MegaloCityLayout.CAMERA_FAR_WORLD
	_spring_arm.add_child(_walk_cam)
	reset_spawn_outside()


func reset_spawn_outside() -> void:
	seated_in_cockpit = false
	first_person = false
	if hq_interior: hq_interior.manual_shutter_open = false
	_player.global_position = b2g(7.63, -27.20, 0.02)
	_player.velocity = Vector3.ZERO
	_yaw = PI; _pitch = -0.05
	_dm_visual.rotation.y = _yaw
	_play_anim("AN_DekaMaster_Idle_Stand")


func set_hq_interior_visible(vis: bool) -> void:
	if hq_interior:
		hq_interior.set_walkable_active(vis)


func set_walk_mode(on: bool) -> void:
	active = on
	if _player:
		_player.visible = on
		_player.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on:
		set_hq_interior_visible(true)
		if _walk_cam: _walk_cam.current = true
		if _dm_visual: _dm_visual.visible = not first_person
	else:
		_dragging = false


func get_walk_camera() -> Camera3D:
	return _walk_cam


func is_on_upper_observation_floor() -> bool:
	return _player != null and _player.global_position.y >= 38.5


func get_hud_status_text() -> String:
	var fl := _detect_player_floor_label()
	var mode_s := "NGỒI BUỒNG LÁI" if seated_in_cockpit else ("GÓC NHÌN 1P" if first_person else "GÓC NHÌN 3P")
	var tgt_code: String = HqWalkableInterior.FLOOR_CODES[clampi(hq_interior.target_floor_idx, 0, HqWalkableInterior.FLOOR_CODES.size() - 1)]
	var cur_code: String = HqWalkableInterior.FLOOR_CODES[clampi(hq_interior.current_floor_idx, 0, HqWalkableInterior.FLOOR_CODES.size() - 1)]
	var elev_s := "CHẠY -> %s" % tgt_code if hq_interior.elev_moving else ("ĐỖ TẠI %s" % cur_code)
	return "DEKAMASTER (1,80m) · %s · Cao độ: %.1fm · %s · Thang máy: %s" % [fl, _player.global_position.y, mode_s, elev_s]


func get_context_hint() -> String:
	return _context_hint


func _detect_player_floor_label() -> String:
	var py := _player.global_position.y
	var pz := _player.global_position.z
	if py < -4.0: return "B1 · HẦM XE NGẦM 5 DEKAMACHINE"
	if py < 2.0 and (pz < -22.2 or pz > 13.4): return "QUẢNG TRƯỜNG NGOÀI TRỜI"
	if py >= 47.0:
		if absf(_player.global_position.x) < 3.6 and absf(pz) < 3.2: return "F5 · BUỒNG LÁI CHỈ HUY (COCKPIT)"
		return "F5 · ĐẠI HÀNH LANG BUỒNG LÁI"
	if py >= 39.0: return "F4 · SẢNH KÍNH XANH ATRIUM"
	if py >= 27.0: return "F3 · ĐẠI SẢNH DEKAROOM"
	if py >= 11.0: return "F2 · SWAN'S LAB & LÒ PHẢN ỨNG"
	if py >= 2.2:  return "CẦU THANG ĐẠI SẢNH / THANG MÁY"
	return "F1 · ĐẠI SẢNH & HANGAR DEKAMACHINE"


func _play_anim(aname: String) -> void:
	if _dm_anim == null or _cur_anim == aname:
		return
	if _dm_anim.has_animation(aname):
		_dm_anim.play(aname, 0.14)
		_cur_anim = aname


func teleport_to_checkpoint(cp: String) -> void:
	set_walk_mode(true)
	seated_in_cockpit = false
	first_person = false
	_player.velocity = Vector3.ZERO
	match cp:
		"ext_door":
			_player.global_position = b2g(7.63, -26.5, 0.02)
			_yaw = PI; _pitch = 0.04; hq_interior.front_door_open = 0.90
		"rear_door":
			_player.global_position = b2g(0.0, +17.5, 0.02)
			_yaw = 0.0; _pitch = 0.04; hq_interior.rear_door_open = 0.90
		"corridor":
			_player.global_position = b2g(7.63, -19.8, 0.02)
			_yaw = PI; _pitch = -0.02
		"f1_lobby":
			_player.global_position = b2g(0.0, -7.8, 0.02)
			_yaw = PI; _pitch = -0.02
		"f1_hangar":
			_player.global_position = b2g(-6.2, +0.4, 0.02)
			_yaw = -0.82; _pitch = 0.02
		"f2_swanlab":
			_player.global_position = b2g(-2.8, -3.2, 12.02)
			_yaw = -0.82; _pitch = -0.04
		"f2_detention":
			_player.global_position = b2g(0.0, +0.2, 12.02)
			_yaw = PI; _pitch = -0.02
		"f3_mezzanine":
			_player.global_position = b2g(-12.25, -3.9, 32.18)
			_yaw = 0.24; _pitch = -0.10
		"f3_lockers":
			_player.global_position = b2g(0.0, +0.6, 28.02)
			_yaw = PI; _pitch = -0.03
		"f4_lounge":
			_player.global_position = b2g(+4.2, -6.2, 40.02)
			_yaw = 1.12; _pitch = -0.06
		"stairs":
			_player.global_position = b2g(-10.2, +7.2, 12.66)
			_yaw = PI + 0.12; _pitch = -0.05
		"elevator":
			hq_interior.cabin_y = 28.00; hq_interior.current_floor_idx = 2; hq_interior.target_floor_idx = 2
			hq_interior.elev_moving = false; hq_interior.elev_door_open = 1.0
			_player.global_position = b2g(9.60, 9.25, 28.02)
			_yaw = 0.18; _pitch = -0.05
		"f3_dekaroom":
			_player.global_position = b2g(0.0, +1.5, 28.02)
			_yaw = 0.0; _pitch = -0.04
		"f4_atrium":
			_player.global_position = b2g(0.0, -9.5, 40.02)
			_yaw = 0.0; _pitch = -0.05
		"f5_cockpit":
			hq_interior.manual_shutter_open = true; hq_interior.cockpit_door_open = 1.0
			_player.global_position = b2g(-5.40, +0.24, 48.04)
			_yaw = PI * 0.5; _pitch = -0.06
		"seated":
			hq_interior.manual_shutter_open = true; hq_interior.cockpit_door_open = 1.0
			_enter_captain_chair()
			_yaw = 0.28; _pitch = -0.10
	_dm_visual.rotation.y = _yaw
	hq_interior.step_with_player(0.016, _player)
	_update_camera_transform()


func _enter_captain_chair() -> void:
	seated_in_cockpit = true
	_sit_timer = 0.0
	_player.velocity = Vector3.ZERO
	_player.global_position = b2g(0.0, -0.22, 48.02)
	_dm_visual.rotation.y = 0.0
	_yaw = 0.0; _pitch = -0.04
	_play_anim("AN_DekaMaster_Pilot_Operate")
	if sfx:
		sfx.play_sfx("hq_radar_ping", -2.5, 0.0)
		sfx.play_sfx("hq_cockpit_chime", -3.0, 0.0)


func _exit_captain_chair() -> void:
	seated_in_cockpit = false
	_player.global_position = b2g(-1.25, +0.24, 48.04)
	_play_anim("AN_DekaMaster_Idle_Stand")
	if sfx:
		sfx.play_sfx("hq_radar_ping", -3.5, 0.0)
		sfx.play_sfx("hq_door_servo", -6.0, 0.03)


func handle_input(e: InputEvent) -> bool:
	if not active:
		return false
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed; return true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed and not first_person:
			_spring_arm.spring_length = clampf(_spring_arm.spring_length - 0.35, 1.4, 5.5); return true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed and not first_person:
			_spring_arm.spring_length = clampf(_spring_arm.spring_length + 0.35, 1.4, 5.5); return true
	elif e is InputEventMouseMotion and _dragging:
		var mm := e as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.0055
		_pitch = clampf(_pitch - mm.relative.y * 0.0045, -0.82, 0.72)
		return true
	elif e is InputEventKey and e.pressed and not e.echo:
		var kc := (e as InputEventKey).keycode
		if kc == KEY_T:
			first_person = not first_person
			if _dm_visual: _dm_visual.visible = not first_person
			return true
		if kc == KEY_E:
			if seated_in_cockpit:
				_exit_captain_chair(); return true
			var res := hq_interior.try_interact(_player.global_position)
			if res == "BOARD_COCKPIT":
				_enter_captain_chair()
			return true
		if hq_interior.is_player_in_elevator(_player.global_position):
			var idx := -1
			match kc:
				KEY_0: idx = HqWalkableInterior.FLOOR_IDX_B1
				KEY_1: idx = 0
				KEY_2: idx = 1
				KEY_3: idx = 2
				KEY_4: idx = 3
				KEY_5: idx = 4
			if idx >= 0:
				hq_interior.command_elevator_to(idx); return true
	return false


func _physics_process(dt: float) -> void:
	if not active or _player == null or hq_interior == null:
		return

	hq_interior.step_with_player(dt, _player)

	if seated_in_cockpit:
		_sit_timer += dt
		_play_anim("AN_DekaMaster_Pilot_Operate")
		_context_hint = "ĐANG NGỒI GHẾ CHỈ HUY TRƯỞNG · [T] Đổi 1P/3P · [E] Đứng dậy · [P] Thoát nhập vai"
		_update_camera_transform()
		return

	var in_x := (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var in_z := (1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var rgt := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var move_dir := (rgt * in_x - fwd * in_z)
	var running := Input.is_key_pressed(KEY_SHIFT)
	var max_spd := 6.2 if running else 3.0

	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
		_player.velocity.x = lerpf(_player.velocity.x, move_dir.x * max_spd, clampf(dt * 12.0, 0.0, 1.0))
		_player.velocity.z = lerpf(_player.velocity.z, move_dir.z * max_spd, clampf(dt * 12.0, 0.0, 1.0))
		_dm_visual.rotation.y = lerp_angle(_dm_visual.rotation.y, atan2(-move_dir.x, -move_dir.z), clampf(dt * 12.0, 0.0, 1.0))
		_play_anim("AN_DekaMaster_Run" if running else "AN_DekaMaster_Walk")
	else:
		_player.velocity.x = move_toward(_player.velocity.x, 0.0, dt * 16.0)
		_player.velocity.z = move_toward(_player.velocity.z, 0.0, dt * 16.0)
		_play_anim("AN_DekaMaster_Idle_Stand")

	if not _player.is_on_floor():
		_player.velocity.y -= 18.0 * dt
		_last_air_vy = minf(_last_air_vy, _player.velocity.y)
	else:
		if Input.is_key_pressed(KEY_SPACE):
			_player.velocity.y = 5.4
			if sfx: sfx.play_sfx("phantom_dash", -9.5, 0.05, 1.24)
		elif _player.velocity.y < 0.0:
			_player.velocity.y = -0.2

	_player.move_and_slide()
	var on_fl := _player.is_on_floor()
	var surf := hq_interior.get_surface_type(_player.global_position)
	if on_fl and not _was_on_floor and _last_air_vy < -3.0:
		var imp := clampf((absf(_last_air_vy) - 3.0) / 8.5, 0.0, 1.0)
		_cam_land_dip = -lerpf(0.05, 0.14, imp)
		if sfx:
			var lp := 1.24 if surf == "stair_grate" else (1.14 if surf != "asphalt" else 0.94)
			sfx.play_sfx("dm_land", clampf(-11.5 + absf(_last_air_vy) * 0.52, -10.5, -4.0), 0.04, lp)
		_last_air_vy = 0.0
	elif on_fl:
		_last_air_vy = 0.0
	_was_on_floor = on_fl
	_cam_land_dip = lerpf(_cam_land_dip, 0.0, clampf(dt * 11.0, 0.0, 1.0))
	var hspd := Vector2(_player.velocity.x, _player.velocity.z).length()
	if on_fl and hspd > 0.9 and _dm_anim != null and _dm_anim.is_playing() and _cur_anim in ["AN_DekaMaster_Walk", "AN_DekaMaster_Run"]:
		var clip_len := maxf(_dm_anim.current_animation_length, 0.10)
		var norm_t := clampf(_dm_anim.current_animation_position / clip_len, 0.0, 1.0)
		if _cur_anim != _prev_move_anim_name:
			_prev_move_anim_name = _cur_anim
			_prev_move_anim_pos = norm_t
		else:
			var pt := _prev_move_anim_pos
			# Pass 9 Blender-measured contact phases: Walk(L=0.156,R=0.812), Run(L=0.300,R=0.800)
			var ph_l := 0.300 if _cur_anim == "AN_DekaMaster_Run" else 0.156
			var ph_r := 0.800 if _cur_anim == "AN_DekaMaster_Run" else 0.812
			var crossed_l := (pt < ph_l and norm_t >= ph_l) if norm_t >= pt else (pt < ph_l or norm_t >= ph_l)
			var crossed_r := (pt < ph_r and norm_t >= ph_r) if norm_t >= pt else (pt < ph_r or norm_t >= ph_r)
			if (crossed_r or crossed_l) and sfx:
				sfx.play_footstep_surface(surf, running, crossed_r)
			_prev_move_anim_pos = norm_t
	else:
		_prev_move_anim_pos = -1.0
		_prev_move_anim_name = ""
	var in_hq_fp := hq_interior.is_player_inside_hq(_player.global_position)
	if in_hq_fp:
		if _player.global_position.y < -13.0:
			_player.global_position.y = -11.15; _player.velocity.y = 0.0
	elif _player.global_position.y < -0.5:
		_player.global_position.y = 0.05; _player.velocity.y = 0.0

	var ctx := hq_interior.get_context_prompt(_player.global_position)
	_context_hint = ctx if ctx != "" else "WASD: Đi · Shift: Chạy · Space: Nhảy · Chuột: Xoay/Zoom · [E]: Tương tác · [0/1-5]: Tầng B1/F1-F5 · [T]: 1P/3P · [P]: Thoát"
	_update_camera_transform()


func _update_camera_transform() -> void:
	if _cam_pivot == null or _spring_arm == null or _walk_cam == null:
		return
	if first_person:
		_cam_pivot.position = Vector3(0.0, (1.38 if seated_in_cockpit else 1.66) + _cam_land_dip, 0.0)
		_spring_arm.spring_length = 0.0
		_cam_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	else:
		var in_elev := hq_interior != null and hq_interior.is_player_in_elevator(_player.global_position)
		var on_mezz := absf(_player.global_position.x) > 10.6 and _player.global_position.y > 30.5 and _player.global_position.y < 36.0
		_cam_pivot.position = Vector3(0.28, 1.48, 0.0) if seated_in_cockpit else Vector3(0.0, 1.56 + _cam_land_dip, 0.0)
		if seated_in_cockpit:
			_spring_arm.spring_length = 1.48
		elif in_elev or on_mezz:
			_spring_arm.spring_length = 1.58
		elif _spring_arm.spring_length < 1.8:
			_spring_arm.spring_length = 3.10
		_cam_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
