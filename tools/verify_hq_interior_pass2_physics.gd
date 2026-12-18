extends SceneTree
## Automated Live Jolt 60Hz Physics Verification for DekaBase HQ Interior Pass 2:
## 1. Continuous switchback staircase climb F1 (0.02m) -> F2 (12.00m) via real move_and_slide()
## 2. Anti-shaft-fall test against all 4 closed floor gates (F1..F4) while cabin is parked at F5
## 3. Full elevator ride F1 -> F5 + walk along F5 Concourse through Rolling Door to Captain Chair
## 4. Walk through all 3 small doors (Front Storefront, Canyon Airlock, Rear Hub Gate) into F1

const HQ_INTERIOR_SCRIPT := preload("res://scripts/gameplay/hq_walkable_interior.gd")

var _root: Node3D
var _hq: HqWalkableInterior
var _player: CharacterBody3D
var _failures: Array[String] = []


static func b2l(bx: float, by: float, bz: float) -> Vector3:
	return Vector3(-bx, bz, by)


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "PhysicsVerifyRoot"
	root.add_child(_root)

	_hq = HQ_INTERIOR_SCRIPT.new()
	_root.add_child(_hq)

	_player = CharacterBody3D.new()
	_player.collision_layer = 2
	_player.collision_mask = 1
	_player.floor_max_angle = deg_to_rad(48.0)
	_player.floor_snap_length = 0.45
	_player.wall_min_slide_angle = deg_to_rad(10.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.76
	cs.shape = cap
	cs.position = Vector3(0.0, 0.88, 0.0)
	_player.add_child(cs)
	_root.add_child(_player)

	call_deferred("_run_all_tests")


func _step_physics(frames: int, target_vel_xz: Vector2 = Vector2.ZERO) -> Dictionary:
	var dt := 1.0 / 60.0
	var on_floor_frames := 0
	var min_y := 9999.0
	var max_y := -9999.0
	for _i in range(frames):
		await physics_frame
		_hq.step_with_player(dt, _player)
		if not _player.is_on_floor():
			_player.velocity.y -= 18.0 * dt
		else:
			_player.velocity.y = maxf(_player.velocity.y, -0.5)
		_player.velocity.x = target_vel_xz.x
		_player.velocity.z = target_vel_xz.y
		_player.move_and_slide()
		if _player.is_on_floor():
			on_floor_frames += 1
		min_y = minf(min_y, _player.global_position.y)
		max_y = maxf(max_y, _player.global_position.y)
	return {"on_floor": on_floor_frames, "frames": frames, "min_y": min_y, "max_y": max_y}


func _walk_to_bl(bx: float, by: float, speed: float = 5.4, max_frames: int = 240, tol: float = 0.38) -> Dictionary:
	var dt := 1.0 / 60.0
	var tgt := b2l(bx, by, 0.0)
	var on_floor_frames := 0
	var used := 0
	var max_drop := 0.0
	var prev_y := _player.global_position.y
	for i in range(max_frames):
		await physics_frame
		used = i + 1
		_hq.step_with_player(dt, _player)
		var dx := tgt.x - _player.global_position.x
		var dz := tgt.z - _player.global_position.z
		var dist := sqrt(dx * dx + dz * dz)
		if dist <= tol:
			_player.velocity.x = 0.0
			_player.velocity.z = 0.0
			_player.move_and_slide()
			return {"reached": true, "frames": used, "on_floor": on_floor_frames, "max_drop": max_drop, "dist": dist, "y": _player.global_position.y}
		var vx := (dx / dist) * speed
		var vz := (dz / dist) * speed
		_player.velocity.x = vx
		_player.velocity.z = vz
		if not _player.is_on_floor():
			_player.velocity.y -= 18.0 * dt
		else:
			_player.velocity.y = -0.35
		_player.move_and_slide()
		if _player.is_on_floor():
			on_floor_frames += 1
		var cur_y := _player.global_position.y
		if prev_y - cur_y > max_drop:
			max_drop = prev_y - cur_y
		prev_y = cur_y
	var rem := Vector2(tgt.x - _player.global_position.x, tgt.z - _player.global_position.z).length()
	return {"reached": false, "frames": used, "on_floor": on_floor_frames, "max_drop": max_drop, "dist": rem, "y": _player.global_position.y}


func _assert_ok(cond: bool, msg: String) -> void:
	if cond:
		print("  [PASS] %s" % msg)
	else:
		print("  [FAIL] %s" % msg)
		_failures.append(msg)


func _run_all_tests() -> void:
	await physics_frame
	await physics_frame
	print("=== DEKABASE HQ PASS 2 LIVE JOLT 60HZ PHYSICS AUDIT ===")

	# ---------------------------------------------------------
	# TEST 1: FULL 12-LOOP CONTINUOUS SWITCHBACK STAIRCASE CLIMB F1 (0.02m) -> F5 (48.02m) — ALL 24 FLIGHTS!!
	# ---------------------------------------------------------
	print("\n[TEST 1] FULL 12-Loop Switchback Staircase Climb (F1 0.02m -> F5 48.02m, 24 flights!)")
	_player.global_position = b2l(-10.25, 4.90, 0.06)
	_player.velocity = Vector3.ZERO
	await _step_physics(8)

	var total_frames := 0
	var total_floor := 0
	var worst_drop := 0.0
	var stair_ok := true
	for loop_idx in range(12):
		var wps := [
			[-10.25, 10.80, "Loop %d West flight up" % loop_idx],
			[-6.75,  10.80, "Loop %d North landing U-turn" % loop_idx],
			[-6.75,   5.00, "Loop %d East flight up" % loop_idx],
		]
		if loop_idx < 11:
			wps.append([-10.25, 5.00, "Loop %d South landing U-turn" % loop_idx])
		for wp in wps:
			var r := await _walk_to_bl(wp[0], wp[1], 6.4, 220, 0.44)
			total_frames += int(r["frames"])
			total_floor += int(r["on_floor"])
			worst_drop = maxf(worst_drop, float(r["max_drop"]))
			if not bool(r["reached"]):
				stair_ok = false
				print("    Stuck on %s: pos=%s dist=%.2f" % [wp[2], _player.global_position, r["dist"]])
				break
		if not stair_ok:
			break
		if loop_idx in [2, 6, 9, 11]:
			print("    Checkpoint Loop %2d: y=%.3fm (expected %.2fm)" % [loop_idx, _player.global_position.y, 48.02 if loop_idx == 11 else (loop_idx + 1) * 4.0])

	var floor_ratio := float(total_floor) / maxf(1.0, float(total_frames))
	_assert_ok(stair_ok, "Completed ALL 12 switchback loops (24 flights!) F1->F5 without sticking ONCE")
	_assert_ok(absf(_player.global_position.y - 48.02) < 0.25, "Reached F5 exact top landing elevation y=%.3fm (target 48.02m)" % _player.global_position.y)
	_assert_ok(worst_drop < 0.09, "Zero stair/landing step-drop glitches across all 24 flights (max single-frame drop=%.4fm)" % worst_drop)
	_assert_ok(floor_ratio > 0.90, "Continuous grounded contact on wedge ramps (on_floor=%.1f%%)" % (floor_ratio * 100.0))

	# ---------------------------------------------------------
	# TEST 2: 5 Independent Elevator Floor Safety Gates (Anti-Shaft-Fall)
	# ---------------------------------------------------------
	print("\n[TEST 2] Anti-Shaft-Fall Safety Gates (Cabin docked at F5; ramming F1..F4 doors)")
	_hq.current_floor_idx = 4
	_hq.target_floor_idx = 4
	_hq.cabin_y = HqWalkableInterior.FLOOR_YS[4]
	_hq.elev_moving = false
	_hq.elev_door_open = 1.0
	await _step_physics(6)

	for fi in range(4):
		var fz: float = HqWalkableInterior.FLOOR_YS[fi]
		_player.global_position = b2l(HqWalkableInterior.ELEV_BX, 6.20, fz + 0.05)
		_player.velocity = Vector3.ZERO
		# Ram full speed straight into +Y_b (+Z in Godot local) toward shaft center (Y_b=9.40) for 1.2s!
		var ram := await _step_physics(72, Vector2(0.0, 8.0))
		var lp := _hq.to_local(_player.global_position)
		var stayed_out := lp.z < 7.22
		var no_fall := absf(float(ram["min_y"]) - fz) < 0.22
		_assert_ok(stayed_out and no_fall, "Elev_FloorGate_F%d blocked full-speed shaft rush (maxZ=%.2f < 7.22, minY=%.2f vs floor %.2f)" % [fi + 1, lp.z, ram["min_y"], fz])

	# ---------------------------------------------------------
	# TEST 3: Full Glass Elevator Ride F1 -> F5 + Walk to F5 Captain Chair
	# ---------------------------------------------------------
	print("\n[TEST 3] Glass Elevator Ride F1 -> F5 + Walk along F5 Concourse to Captain Chair")
	_hq.current_floor_idx = 0
	_hq.target_floor_idx = 0
	_hq.cabin_y = HqWalkableInterior.FLOOR_YS[0]
	_hq.elev_moving = false
	_hq.elev_door_open = 1.0
	_player.global_position = b2l(HqWalkableInterior.ELEV_BX, 6.00, 0.05)
	_player.velocity = Vector3.ZERO
	await _step_physics(6)

	var enter_cab := await _walk_to_bl(HqWalkableInterior.ELEV_BX, HqWalkableInterior.ELEV_BY, 4.8, 160, 0.40)
	_assert_ok(bool(enter_cab["reached"]) and _hq.is_player_in_elevator(_player.global_position), "Walked through open F1 elevator gate into cabin (pos=%s)" % _player.global_position)

	_hq.command_elevator_to(4)
	var barrier_locked_while_moving := false
	var ride_frames := 0
	for _f in range(600):
		await physics_frame
		ride_frames += 1
		_hq.step_with_player(1.0 / 60.0, _player)
		_player.velocity = Vector3(0.0, -0.5, 0.0)
		_player.move_and_slide()
		if _hq.elev_moving and _hq.cabin_y > 5.0 and _hq.cabin_y < 43.0:
			if not _hq._elev_cabin_barrier.disabled:
				barrier_locked_while_moving = true
		if not _hq.elev_moving and _hq.current_floor_idx == 4 and _hq.elev_door_open > 0.90:
			break
	_assert_ok(barrier_locked_while_moving, "Cabin mouth barrier locked during high-speed ascent")
	_assert_ok(absf(_player.global_position.y - 48.02) < 0.20, "Elevator carried player cleanly to F5 (y=%.3fm in %d frames)" % [_player.global_position.y, ride_frames])

	# Walk from F5 Elevator -> F5 Concourse -> Vestibule -> through Rolling Door -> Captain Chair!
	var f5_path := [
		[9.60, 5.30, "Exit F5 Elevator into Concourse"],
		[-6.60, 5.30, "Walk F5 Grand Concourse West"],
		[-6.60, 0.24, "Turn into F5 Cockpit Vestibule"],
		[-2.40, 0.24, "Pass through F5 Rolling Door into Cockpit"],
		[0.00, -0.22, "Reach Captain Chair"],
	]
	var f5_ok := true
	for seg in f5_path:
		var r5 := await _walk_to_bl(seg[0], seg[1], 5.0, 260, 0.48)
		if not bool(r5["reached"]):
			f5_ok = false
			print("    F5 path blocked at %s: pos=%s dist=%.2f" % [seg[2], _player.global_position, r5["dist"]])
			break
	_assert_ok(f5_ok and _hq.is_player_at_cockpit_chair(_player.global_position), "Walked uninterrupted from F5 Elevator -> Rolling Door -> Captain Chair (pos=%s)" % _player.global_position)

	# ---------------------------------------------------------
	# TEST 4: Walk Through ALL 3 Small Ground Doors into F1 Grand Atrium
	# ---------------------------------------------------------
	print("\n[TEST 4] Walk Through All 3 Small Ground Doors (Front, Canyon, Rear Hub)")
	var door_tests := [
		["Front Storefront Door", [7.63, -24.8], [7.63, -18.5]],
		["Canyon Airlock Door",   [0.00, -13.2], [0.00,  -8.2]],
		["Rear Hub Plaza Gate",   [0.00, +15.8], [0.00,  +9.8]],
	]
	for dt_item in door_tests:
		var s: Array = dt_item[1]
		var e: Array = dt_item[2]
		_player.global_position = b2l(s[0], s[1], 0.05)
		_player.velocity = Vector3.ZERO
		await _step_physics(4)
		var dr := await _walk_to_bl(e[0], e[1], 4.8, 180, 0.45)
		_assert_ok(bool(dr["reached"]) and absf(float(dr["y"]) - 0.02) < 0.22, "%s pass-through clean (y=%.3fm)" % [dt_item[0], dr["y"]])

	# ---------------------------------------------------------
	# TEST 5: F3 DekaRoom Walkable Mezzanine Steel Staircase Climb (28.00m -> 32.15m)
	# ---------------------------------------------------------
	print("\n[TEST 5] F3 DekaRoom Mezzanine Catwalk Stair Climb (28.00m -> 32.15m)")
	_player.global_position = b2l(-12.55, +3.65, 28.05)
	_player.velocity = Vector3.ZERO
	await _step_physics(6)
	var m_up := await _walk_to_bl(-12.55, -5.80, 5.2, 260, 0.45)
	_assert_ok(bool(m_up["reached"]) and absf(float(m_up["y"]) - 32.15) < 0.25, "Climbed F3 Mezzanine steel staircase cleanly onto Catwalk Balcony (pos=%s, y=%.3fm vs 32.15m)" % [_player.global_position, m_up["y"]])

	print("\n=== SUMMARY: %d FAILURES ===" % _failures.size())
	if _failures.size() > 0:
		for f in _failures:
			print("  FAILED: %s" % f)
		quit(1)
	else:
		print("ALL_JOLT_PHYSICS_TESTS_PASSED!")
		quit(0)
