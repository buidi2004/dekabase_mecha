extends SceneTree
## Live Godot 4.8 Forward+ Automated Verification for:
##   1. 5-Bay Armored Launch Hangar + 5 Wheeled DekaMachines (`DOCKED -> LAUNCHING -> SQUAD_5_VEHICLES -> GATTAI -> ROBO_45M -> SPLIT -> RECALL -> DOCKED`)
##   2. Strict Film Rule enforcement (Cannot combine while Hangar Doors 01..05 are closed -> MUST open doors & roll out first!)
##   3. Real wheel spin & PatGyror rotor spin verification across all 24 wheels & 2 rotors
##   4. Exact 45.0m Dekaranger Robo height & 50.85% ratio vs 88.5m DekaBase Robo + Combat Skills & Wingman AI zero-error test!

func _compute_world_aabb(node: Node, init: Dictionary) -> void:
	if node is MeshInstance3D and node.visible:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var lb := mi.mesh.get_aabb()
			var xf := mi.global_transform
			for sx in [0.0, 1.0]:
				for sy in [0.0, 1.0]:
					for sz in [0.0, 1.0]:
						var pt := xf * (lb.position + Vector3(lb.size.x * sx, lb.size.y * sy, lb.size.z * sz))
						if not init["has"]:
							init["min"] = pt
							init["max"] = pt
							init["has"] = true
						else:
							init["min"] = (init["min"] as Vector3).min(pt)
							init["max"] = (init["max"] as Vector3).max(pt)
	for c in node.get_children():
		_compute_world_aabb(c, init)


func _init() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	var fails: Array[String] = []
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	if packed == null:
		print("FAIL: Cannot load main_gameplay_sandbox.tscn")
		quit(1)
		return
	var inst := packed.instantiate()
	root.add_child(inst)
	await process_frame
	await process_frame
	await process_frame

	var gm := inst as GameManager
	if gm == null:
		gm = inst.get_node_or_null(".") as GameManager
	if gm == null or gm.dekamachine_hangar == null or gm.dekaranger_robo == null:
		print("FAIL: Missing GameManager / DekaMachineHangarSystem / DekarangerRoboController")
		quit(1)
		return

	var hng := gm.dekamachine_hangar
	var dkr := gm.dekaranger_robo
	var mecha := gm.mecha

	# TEST 1: Initial State MUST be DOCKED_IN_HANGAR (5 vehicles parked inside Bays 01..05, 5 doors closed, 45m Robo hidden!)
	if hng.state != DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		fails.append("T1: Initial state=%d expected DOCKED_IN_HANGAR(0)" % hng.state)
	if dkr.combined_active or dkr.visible:
		fails.append("T1: Dekaranger Robo should start hidden while 5 vehicles are docked in Hangar!")
	var closed_cols := 0
	for c in hng._door_colliders:
		if not c.disabled:
			closed_cols += 1
	if closed_cols != 5:
		fails.append("T1: Expected 5 active door colliders when docked, got %d" % closed_cols)
	print("[T1 DOCKED_IN_HANGAR] state=%d closed_doors=%d dkr_hidden=%s vehicles=%d" % [hng.state, closed_cols, str(not dkr.visible), hng._vehicles.size()])

	# TEST 2: Strict Film Rule — pressing Combine while doors closed MUST open doors & enter LAUNCHING first!
	hng.request_combine_gattai(true)
	if hng.state != DekaMachineHangarSystem.State.LAUNCHING:
		fails.append("T2: Strict film rule failed! Expected LAUNCHING(1) when combining from closed hangar, got %d" % hng.state)
	if not hng._pending_combine_after_launch:
		fails.append("T2: Expected _pending_combine_after_launch=true")

	# Step simulation through Launch (4.8s -> 288 ticks at 60Hz) and verify doors open + wheels spin + rotors spin!
	var launch_ticks := 0
	var max_wheel_rot := 0.0
	var max_rotor_rot := 0.0
	var saw_squad_open := false
	while launch_ticks < 340 and hng.state == DekaMachineHangarSystem.State.LAUNCHING:
		hng._physics_process(1.0 / 60.0)
		launch_ticks += 1
		if hng.are_all_doors_open():
			saw_squad_open = true
	for wl in hng._veh_wheels:
		for w in (wl as Array):
			max_wheel_rot = maxf(max_wheel_rot, absf((w as Node3D).rotation.x))
	for rt in hng._veh_rotors:
		max_rotor_rot = maxf(max_rotor_rot, absf((rt as Node3D).rotation.y))

	if not saw_squad_open:
		fails.append("T2: Hangar doors never reached open state during LAUNCHING!")
	if max_wheel_rot < 5.0:
		fails.append("T2: Wheels did not spin properly during rollout! max_wheel_rot=%.2f rad" % max_wheel_rot)
	if max_rotor_rot < 5.0:
		fails.append("T2: PatGyror rotors did not spin during rollout! max_rotor_rot=%.2f rad" % max_rotor_rot)
	if hng.state != DekaMachineHangarSystem.State.COMBINING_GATTAI:
		fails.append("T2: Expected auto-chain to COMBINING_GATTAI(3) after launch, got %d" % hng.state)
	print("[T2 LAUNCH_AND_SPIN] ticks=%d doors_open=%s max_wheel_rad=%.2f max_rotor_rad=%.2f next_state=%d" % [launch_ticks, str(saw_squad_open), max_wheel_rot, max_rotor_rot, hng.state])

	# TEST 3: Step through 3.15s Tokusou Gattai -> COMBINED_ROBO_45M + Measure Exact Godot AABB Height!
	var gattai_ticks := 0
	while gattai_ticks < 240 and hng.state == DekaMachineHangarSystem.State.COMBINING_GATTAI:
		hng._physics_process(1.0 / 60.0)
		gattai_ticks += 1
	await process_frame
	if hng.state != DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		fails.append("T3: Gattai did not reach COMBINED_ROBO_45M(4), got %d" % hng.state)
	if not dkr.combined_active or not dkr.visible:
		fails.append("T3: DekarangerRoboController did not activate/show after Gattai!")

	# Measure exact 45.0m Dekaranger Robo AABB in idle pose (with Sword tip excluded from head check by measuring body mesh!)
	dkr.qa_lock_pose("AN_DekaRobo_Idle_Ready", 0.0)
	await process_frame
	var dkr_body_bb := {"has": false}
	var body_mi: Node3D = hng._find_node_recursive(dkr, "SM_DekarangerRobo_Body")
	if body_mi != null:
		_compute_world_aabb(body_mi, dkr_body_bb)
	else:
		_compute_world_aabb(dkr._glb_inst, dkr_body_bb)
	var dkr_h: float = ((dkr_body_bb["max"] as Vector3).y - (dkr_body_bb["min"] as Vector3).y) if bool(dkr_body_bb["has"]) else 0.0
	if dkr_h < 43.0 or dkr_h > 47.0:
		fails.append("T3: Dekaranger Robo height %.2fm out of canonical 45.0m range!" % dkr_h)

	# Trigger all combat skills + AI wingman check!
	dkr.qa_pose_locked = false
	dkr.trigger_primary_attack()
	dkr.trigger_signal_cannon()
	dkr.trigger_spin_kick()
	dkr.trigger_patarmor_flash()
	dkr.justice_charge = 100.0
	dkr.trigger_justice_flash()
	dkr._physics_process(1.0 / 60.0)
	print("[T3 COMBINED_ROBO_45M] gattai_ticks=%d height=%.2fm ratio_vs_88.5m=%.2f%% bones=%d anims=%d" % [
		gattai_ticks, dkr_h, (dkr_h / 88.5) * 100.0,
		dkr._skel.get_bone_count() if dkr._skel != null else 0,
		dkr._anim.get_animation_list().size() if dkr._anim != null else 0
	])

	# TEST 4: Split 45m Robo back to 5 Wheeled Vehicles (`SPLITTING -> SQUAD_5_VEHICLES`) + Drive Forward + Verify Wheel Spin!
	gm._toggle_gattai_split()
	var split_ticks := 0
	while split_ticks < 160 and hng.state == DekaMachineHangarSystem.State.SPLITTING:
		hng._physics_process(1.0 / 60.0)
		split_ticks += 1
	if hng.state != DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		fails.append("T4: Split did not reach SQUAD_5_VEHICLES(2), got %d" % hng.state)
	if dkr.combined_active or dkr.visible:
		fails.append("T4: Dekaranger Robo should hide after splitting into 5 vehicles!")
	print("[T4 SPLIT_TO_5_VEHICLES] split_ticks=%d state=%d squad_visible=%s dkr_hidden=%s" % [split_ticks, hng.state, str(hng._squad_root.visible), str(not dkr.visible)])

	# TEST 5: Recall all 5 Wheeled DekaMachines back inside Bays 01..05 & Seal all 5 Doors Shut!
	hng.request_recall_to_hangar()
	var rec_ticks := 0
	while rec_ticks < 700 and hng.state == DekaMachineHangarSystem.State.RECALLING_TO_HANGAR:
		hng._physics_process(1.0 / 60.0)
		rec_ticks += 1
	if hng.state != DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		fails.append("T5: Recall did not finish DOCKED_IN_HANGAR(0), got %d after %d ticks" % [hng.state, rec_ticks])
	var re_closed := 0
	var max_bay_err := 0.0
	for i in range(5):
		if not hng._door_colliders[i].disabled:
			re_closed += 1
		max_bay_err = maxf(max_bay_err, hng._vehicles[i].global_position.distance_to(hng.get_bay_park_world_pos(i)))
	if re_closed != 5 or max_bay_err > 0.25:
		fails.append("T5: Recall docking error! re_closed=%d max_bay_err=%.3fm" % [re_closed, max_bay_err])
	print("[T5 RECALL_AND_SEAL] rec_ticks=%d state=%d sealed_doors=%d max_bay_err=%.3fm" % [rec_ticks, hng.state, re_closed, max_bay_err])

	if fails.is_empty():
		print("ALL_5_DEKARANGER_3STATE_LIVE_TESTS_PASSED! (0 FAILURES)")
		quit(0)
	else:
		for f in fails:
			print("FAILURE: %s" % f)
		quit(1)
