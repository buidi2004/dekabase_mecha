extends SceneTree
## Live Godot 4.8 Forward+ Automated Verification for Film-Accurate DekaBase Integrated 5-Vehicle Housing:
##   1. Form 1 HQ Sliding-Flank + B1 Vaulted Hangar (`DOCKED -> HQ LAUNCHING -> GATTAI 45M -> SPLIT -> HQ FLANK RECALL & SEAL`)
##   2. Form 2 Crawler 5-Bay Clamshell + 13 Pivots + PatGyror Folding Rotor Launch & Live Recall (`CRAWLER LAUNCHING -> SQUAD -> CRAWLER RECALL & SEAL`)
##   3. Strict Film Rule enforcement (Cannot combine while sealed -> MUST open HQ flanks / Crawler clamshells first!)
##   4. Real wheel spin, PatGyror rotor spin & fold/unfold (84->0->84 deg), Sub-Level B1 Glass Turbolift stop, & 45.0m Dekaranger Robo AABB!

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
	if gm == null or gm.dekamachine_hangar == null or gm.dekaranger_robo == null or gm.mecha == null:
		print("FAIL: Missing GameManager / DekaMachineHangarSystem / DekarangerRoboController / Mecha")
		quit(1)
		return

	var hng := gm.dekamachine_hangar
	var dkr := gm.dekaranger_robo
	var mecha := gm.mecha

	# TEST 1: Initial State MUST be DOCKED_IN_HANGAR inside HQ (flanks closed, cavern hidden, 0 detached East shed, 13 Crawler pivots bound!)
	if hng.state != DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		fails.append("T1: Initial state=%d expected DOCKED_IN_HANGAR(0)" % hng.state)
	if dkr.combined_active or dkr.visible:
		fails.append("T1: Dekaranger Robo should start hidden while 5 vehicles are docked!")
	if mecha._hq_flank_l == null or mecha._hq_flank_r == null or mecha._hq_cavern == null:
		fails.append("T1: HQ sliding flanks / cavern nodes missing in dekabase_hq.glb!")
	if mecha._hq_flank_open > 0.001 or (mecha._hq_cavern != null and mecha._hq_cavern.visible):
		fails.append("T1: HQ flank or cavern should be sealed/hidden at startup!")
	var crwl_pivs_ok := (
		mecha._crwl_nose_canopy != null and mecha._crwl_bay01_lift != null and mecha._crwl_bay01_ramp != null
		and mecha._crwl_front_wing_l != null and mecha._crwl_front_wing_r != null
		and mecha._crwl_front_ramp_l != null and mecha._crwl_front_ramp_r != null
		and mecha._crwl_rear_door_l != null and mecha._crwl_rear_door_r != null
		and mecha._crwl_rear_ramp_l != null and mecha._crwl_rear_ramp_r != null
		and mecha._crwl_green_turret_l != null and mecha._crwl_green_turret_r != null
		and mecha._crwl_green_turret_head_l != null and mecha._crwl_green_turret_head_r != null
	)
	if not crwl_pivs_ok:
		fails.append("T1: One or more of the 15 CRWL_Pivot_* nodes missing in dekabase_crawler.glb!")
	if hng._patgyror_pod_l == null or hng._patgyror_pod_r == null:
		fails.append("T1: PatGyror folding RotorPod_L/R missing in dekamachines_5squad.glb!")
	if mecha.hq_interior == null or mecha.hq_interior._b1_gantries.size() != 5 or mecha.hq_interior._zone_floors.size() < 6:
		fails.append("T1: Sub-Level B1 Vault zone or 5 retracting gantries missing in dekabase_hq_interior.glb!")
	print("[T1 INTEGRATED_BINDINGS] state=%d hq_flanks=OK crwl_13pivots=%s b1_gantries=%d vehicles=%d" % [
		hng.state, str(crwl_pivs_ok), mecha.hq_interior._b1_gantries.size(), hng._vehicles.size()
	])

	# TEST 2: Form 1 HQ Sliding-Flank + B1 Vault Strict-Film-Rule Launch -> Auto-Chain Gattai + Zero-Overlap & B1-Player Continuity!
	# Put player inside B1 Vault (-11.2m) to verify launching from B1 never culls outer HQ during Beat 2-3!
	gm.player.global_position = mecha.hq_interior.get_b1_vault_world_pos()
	hng.request_combine_gattai(true)
	if hng.state != DekaMachineHangarSystem.State.LAUNCHING or hng.launch_mode != DekaMachineHangarSystem.LaunchMode.HQ_FLANK_B1:
		fails.append("T2: Expected LAUNCHING in HQ_FLANK_B1 mode, got state=%d mode=%d" % [hng.state, hng.launch_mode])
	var launch_ticks := 0
	var max_wheel_rot := 0.0
	var max_rotor_rot := 0.0
	var saw_hq_flank_open := false
	var saw_b1_gantry_retract := false
	var saw_b1_ext_hq_vis := false
	var min_hq_ground_sep := 999.0
	while launch_ticks < 420 and hng.state == DekaMachineHangarSystem.State.LAUNCHING:
		hng._physics_process(1.0 / 60.0)
		if launch_ticks % 12 == 0:
			gm._physics_process(1.0 / 60.0)
		launch_ticks += 1
		if mecha.is_hq_flank_open():
			saw_hq_flank_open = true
			if mecha._hq_group != null and mecha._hq_group.visible:
				saw_b1_ext_hq_vis = true
		if mecha.hq_interior._b1_gantry_retract > 0.75:
			saw_b1_gantry_retract = true
		# Measure pairwise separation among visible ground vehicles once rolling outside HQ!
		if hng._state_t > 2.60:
			for a in range(5):
				if not hng._vehicles[a].visible or hng._vehicles[a].global_position.y > 3.0:
					continue
				for b in range(a + 1, 5):
					if not hng._vehicles[b].visible or hng._vehicles[b].global_position.y > 3.0:
						continue
					var d_ab := hng._vehicles[a].global_position.distance_to(hng._vehicles[b].global_position)
					min_hq_ground_sep = minf(min_hq_ground_sep, d_ab)
	for wl in hng._veh_wheels:
		for w in (wl as Array):
			max_wheel_rot = maxf(max_wheel_rot, absf((w as Node3D).rotation.x))
	for rt in hng._veh_rotors:
		max_rotor_rot = maxf(max_rotor_rot, absf((rt as Node3D).rotation.y))
	if not saw_hq_flank_open or not saw_b1_gantry_retract or not saw_b1_ext_hq_vis:
		fails.append("T2: HQ flank (%s), B1 gantries (%s), or B1->Ext HQ vis (%s) failed!" % [str(saw_hq_flank_open), str(saw_b1_gantry_retract), str(saw_b1_ext_hq_vis)])
	if min_hq_ground_sep < 7.5:
		fails.append("T2: Ground vehicles overlapped during HQ flank launch! min_sep=%.2fm" % min_hq_ground_sep)
	if max_wheel_rot < 5.0 or max_rotor_rot < 5.0:
		fails.append("T2: Wheels/rotors did not spin! wheel=%.2f rotor=%.2f" % [max_wheel_rot, max_rotor_rot])
	if hng.state != DekaMachineHangarSystem.State.COMBINING_GATTAI:
		fails.append("T2: Expected auto-chain to COMBINING_GATTAI(3), got %d" % hng.state)
	print("[T2 HQ_FLANK_B1_LAUNCH] ticks=%d flank_open=%s gantries=%s b1_ext_hq=%s min_sep=%.1fm wheel=%.1f rotor=%.1f" % [
		launch_ticks, str(saw_hq_flank_open), str(saw_b1_gantry_retract), str(saw_b1_ext_hq_vis), min_hq_ground_sep, max_wheel_rot, max_rotor_rot
	])

	# TEST 3: Gattai -> 45.0m Dekaranger Robo + Split -> HQ Queued Recall FROM BEHIND HQ (verifies Hull Avoidance + Door-Open Gate + 0 Overlap)!
	var gattai_ticks := 0
	while gattai_ticks < 240 and hng.state == DekaMachineHangarSystem.State.COMBINING_GATTAI:
		hng._physics_process(1.0 / 60.0)
		gattai_ticks += 1
	await process_frame
	if hng.state != DekaMachineHangarSystem.State.COMBINED_ROBO_45M or not dkr.combined_active:
		fails.append("T3: Gattai failed! state=%d combined=%s" % [hng.state, str(dkr.combined_active)])
	dkr.qa_lock_pose("AN_DekaRobo_Idle_Ready", 0.0)
	await process_frame
	var dkr_bb := {"has": false}
	var body_mi := hng._find_node_recursive(dkr, "SM_DekarangerRobo_Body")
	_compute_world_aabb(body_mi if body_mi != null else dkr._glb_inst, dkr_bb)
	var dkr_h: float = ((dkr_bb["max"] as Vector3).y - (dkr_bb["min"] as Vector3).y) if bool(dkr_bb["has"]) else 0.0
	if dkr_h < 43.0 or dkr_h > 47.0:
		fails.append("T3: Dekaranger Robo height %.2fm out of 45m spec!" % dkr_h)

	gm._toggle_gattai_split()
	var split_ticks := 0
	while split_ticks < 160 and hng.state == DekaMachineHangarSystem.State.SPLITTING:
		hng._physics_process(1.0 / 60.0)
		split_ticks += 1
	# Place 5 vehicles BEHIND HQ (Z=+72..+84) & opposite sides to stress-test perimeter routing + door-open gate!
	var hq_xf := mecha.global_transform
	var hq_inv := hq_xf.affine_inverse()
	var behind_hq := [Vector3(-18, 0, +48), Vector3(+16, 8, +52), Vector3(+18, 0, +48), Vector3(-24, 0, +58), Vector3(+24, 0, +58)]
	for i in range(5):
		hng._vehicles[i].global_position = hq_xf * (behind_hq[i] as Vector3)
	hng.request_recall_to_hangar()
	var rec_ticks := 0
	var hq_hull_pen := false
	var hq_early_door_entry := false
	while rec_ticks < 900 and hng.state == DekaMachineHangarSystem.State.RECALLING_TO_HANGAR:
		hng._physics_process(1.0 / 60.0)
		rec_ticks += 1
		for i in [0, 2, 3, 4]:
			if not hng._vehicles[i].visible:
				continue
			var lp := hq_inv * hng._vehicles[i].global_position
			if hng._veh_recall_phase[i] == 0 and absf(lp.x) < 24.0 and lp.z > -20.0 and lp.z < +18.0:
				hq_hull_pen = true
			if hng._veh_recall_phase[i] == 1 and absf(lp.x) < 20.0 and mecha._hq_flank_open < 0.88:
				hq_early_door_entry = true
	if hng.state != DekaMachineHangarSystem.State.DOCKED_IN_HANGAR or mecha._hq_flank_open > 0.005 or hq_hull_pen or hq_early_door_entry:
		fails.append("T3: HQ Behind-Base Recall failed! state=%d flank=%.3f hull_pen=%s early_entry=%s" % [hng.state, mecha._hq_flank_open, str(hq_hull_pen), str(hq_early_door_entry)])
	print("[T3 GATTAI_SPLIT_HQ_RECALL] dkr_h=%.2fm split=%d rec_behind=%d flank_sealed=%.4f hull_pen=%s door_gate_ok=%s" % [
		dkr_h, split_ticks, rec_ticks, mecha._hq_flank_open, str(hq_hull_pen), str(not hq_early_door_entry)
	])

	# TEST 4: Form 2 Crawler 5-Bay Clamshell Launch (moving Crawler auto-brake + bay lock + 2-axle ramps + 2-track roll + Wing-Safe #03 + PatGyror fold->unfold!)
	mecha.global_position = Vector3(-18.0, 0.0, -42.0)
	mecha.rotation.y = deg_to_rad(22.0)
	mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
	mecha.speed_kmh = 88.0
	mecha._momentum_vel = Vector2(0.0, -24.0)
	hng.request_open_hangar_and_launch(false, false, false)
	if mecha.speed_kmh > 0.5:
		fails.append("T4: Crawler did not auto-brake to halt on launch! speed=%.1f" % mecha.speed_kmh)
	if hng.state != DekaMachineHangarSystem.State.LAUNCHING or hng.launch_mode != DekaMachineHangarSystem.LaunchMode.CRAWLER_5BAY:
		fails.append("T4: Expected CRAWLER_5BAY launch mode! state=%d mode=%d" % [hng.state, hng.launch_mode])
	var saw_crwl_open := false
	var saw_bay_lock := false
	var saw_rotor_folded := false
	var saw_rotor_unfolded := false
	var min_p1_pitch := 0.0
	var min_p3_pitch := 0.0
	var min_p4_pitch := 0.0
	var min_x3_wing_clear := 0.0
	var turret_level_ok := false
	var crwl_inv := mecha.global_transform.affine_inverse()
	var crwl_ticks := 0
	while crwl_ticks < 440 and hng.state == DekaMachineHangarSystem.State.LAUNCHING:
		hng._physics_process(1.0 / 60.0)
		crwl_ticks += 1
		if mecha.are_crawler_bays_open():
			saw_crwl_open = true
			if mecha._crwl_green_turret_l != null and mecha._crwl_green_turret_head_l != null:
				var net_tur_x := absf(mecha._crwl_green_turret_l.rotation.x + mecha._crwl_green_turret_head_l.rotation.x)
				if absf(mecha._crwl_green_turret_l.rotation.x) > 0.45 and net_tur_x < 0.01:
					turret_level_ok = true
		if mecha.is_bay_movement_locked():
			saw_bay_lock = true
		if hng._patgyror_fold_01 > 0.85:
			saw_rotor_folded = true
		if saw_rotor_folded and hng._patgyror_fold_01 < 0.05:
			saw_rotor_unfolded = true
		min_p1_pitch = minf(min_p1_pitch, hng._vehicles[0].rotation.x)
		min_p3_pitch = minf(min_p3_pitch, hng._vehicles[2].rotation.x)
		min_p4_pitch = minf(min_p4_pitch, hng._vehicles[3].rotation.x)
		var l3 := crwl_inv * hng._vehicles[2].global_position
		if l3.z > -32.0 and l3.z < +4.0:
			min_x3_wing_clear = minf(min_x3_wing_clear, l3.x)
	if hng.state != DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		fails.append("T4: Crawler launch did not reach SQUAD_5_VEHICLES, got %d" % hng.state)
	if not saw_crwl_open or not saw_bay_lock or not saw_rotor_folded or not saw_rotor_unfolded or not turret_level_ok:
		fails.append("T4: Crawler articulation check failed! open=%s lock=%s folded=%s unfolded=%s turret_lvl=%s" % [str(saw_crwl_open), str(saw_bay_lock), str(saw_rotor_folded), str(saw_rotor_unfolded), str(turret_level_ok)])
	if min_p1_pitch > -0.14 or min_p3_pitch > -0.14 or min_p4_pitch > -0.08 or min_x3_wing_clear > -42.0:
		fails.append("T4: Ramp kinematics/wing clearance failed! p1_pitch=%.2f p3_pitch=%.2f p4_pitch=%.2f x3_wing=%.1fm" % [min_p1_pitch, min_p3_pitch, min_p4_pitch, min_x3_wing_clear])
	if mecha._crwl_nose_open > 0.02 or mecha.is_bay_movement_locked():
		fails.append("T4: Crawler clamshell doors did not auto-seal/unlock! nose=%.3f locked=%s" % [mecha._crwl_nose_open, str(mecha.is_bay_movement_locked())])
	print("[T4 CRAWLER_5BAY_CLAMSHELL_LAUNCH] ticks=%d lock=%s tur_lvl=%s p1=%.1fdeg p3_fwd=%.1fdeg p4=%.1fdeg x3_clear=%.1fm sealed=%.4f" % [
		crwl_ticks, str(saw_bay_lock), str(turret_level_ok), rad_to_deg(min_p1_pitch), rad_to_deg(min_p3_pitch), rad_to_deg(min_p4_pitch), min_x3_wing_clear, mecha._crwl_nose_open
	])

	# TEST 5: Crawler Live Recall FROM BEHIND ROTATED CRAWLER (Door-Open Gate + Hull-Safe Perimeter + Exact Reverse Ramp Climb + Pad Rotor Fold + 0.000m Dock!)
	var crwl_xf := mecha.global_transform
	var behind_crwl := [Vector3(-14, 0, +64), Vector3(-22, 16, +68), Vector3(+20, 0, +66), Vector3(-28, 0, +74), Vector3(+28, 0, +74)]
	for i in range(5):
		hng._vehicles[i].global_position = crwl_xf * (behind_crwl[i] as Vector3)
	hng.request_recall_to_hangar()
	var crec_ticks := 0
	var crwl_hull_pen := false
	var crwl_early_ramp := false
	var saw_rev_p1_pitch := false
	var saw_rev_p3_roll := false
	while crec_ticks < 1050 and hng.state == DekaMachineHangarSystem.State.RECALLING_TO_HANGAR:
		hng._physics_process(1.0 / 60.0)
		crec_ticks += 1
		for i in [0, 2, 3, 4]:
			var lp := crwl_inv * hng._vehicles[i].global_position
			if hng._veh_recall_phase[i] == 0 and absf(lp.x) < 24.0 and lp.z > -38.0 and lp.z < +38.0:
				crwl_hull_pen = true
			if hng._veh_recall_phase[i] == 2 and hng._crwl_bay_open_cached < 0.90:
				crwl_early_ramp = true
		if hng._veh_recall_phase[0] == 2 and hng._vehicles[0].rotation.x < -0.14:
			saw_rev_p1_pitch = true
		if hng._veh_recall_phase[2] == 2 and hng._vehicles[2].rotation.x < -0.12:
			saw_rev_p3_roll = true
	var max_crwl_err := 0.0
	for i in range(5):
		max_crwl_err = maxf(max_crwl_err, hng._vehicles[i].global_position.distance_to(hng.get_bay_park_world_pos(i)))
	if hng.state != DekaMachineHangarSystem.State.DOCKED_IN_HANGAR or mecha._crwl_nose_open > 0.005 or max_crwl_err > 0.28 or hng._patgyror_fold_01 < 0.95 or crwl_hull_pen or crwl_early_ramp or not saw_rev_p1_pitch or not saw_rev_p3_roll:
		fails.append("T5: Crawler Behind-Base Recall failed! state=%d nose=%.3f err=%.3fm fold=%.2f pen=%s early=%s revP1=%s revP3=%s" % [
			hng.state, mecha._crwl_nose_open, max_crwl_err, hng._patgyror_fold_01, str(crwl_hull_pen), str(crwl_early_ramp), str(saw_rev_p1_pitch), str(saw_rev_p3_roll)
		])
	print("[T5 CRAWLER_LIVE_RECALL_SEAL] ticks=%d nose=%.4f err=%.3fm fold=%.2f pen=%s gate=%s revP1=%s revP3=%s" % [
		crec_ticks, mecha._crwl_nose_open, max_crwl_err, hng._patgyror_fold_01, str(crwl_hull_pen), str(not crwl_early_ramp), str(saw_rev_p1_pitch), str(saw_rev_p3_roll)
	])

	# TEST 6: Autonomous 5-Vehicle Self-Driving Patrol + Tactical Combat Support AI + Form 3 Robo Aux Flank Scramble!
	gm.set_monsters_enabled(false, false)
	gm.set_giant_boss_enabled(false, false, false)
	mecha.global_position = Vector3(0.0, 0.0, -90.0)
	mecha.rotation.y = 0.0
	mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
	gm._toggle_5squad_autodrive()
	if mecha.form != DekaBaseMechaController.Form.ROBO:
		fails.append("T6: Triggering AI 5X while in DekaBase Robo should keep Form 3 ROBO intact!")
	if hng.launch_mode != DekaMachineHangarSystem.LaunchMode.ROBO_AUX_FLANK:
		fails.append("T6: Expected ROBO_AUX_FLANK launch mode while in Robo 88.5m, got %d" % hng.launch_mode)
	var aux_ticks := 0
	while aux_ticks < 200 and hng.state == DekaMachineHangarSystem.State.LAUNCHING:
		hng._physics_process(1.0 / 60.0)
		aux_ticks += 1
	if hng.state != DekaMachineHangarSystem.State.SQUAD_5_VEHICLES or not hng.auto_drive_ai_enabled:
		fails.append("T6: AI 5X did not auto-engage after Robo Aux scramble! state=%d ai=%s" % [hng.state, str(hng.auto_drive_ai_enabled)])
	var p0_lead := hng.get_lead_vehicle_pos()
	for _pt in range(180): # 3.0s autonomous boulevard patrol!
		hng._physics_process(1.0 / 60.0)
	var patrol_dist := p0_lead.distance_to(hng.get_lead_vehicle_pos())
	var gyror_alt := hng._vehicles[1].global_position.y
	if patrol_dist < 30.0 or gyror_alt < 12.0:
		fails.append("T6: Autonomous Patrol under-performed! dist=%.1fm gyror_alt=%.1fm" % [patrol_dist, gyror_alt])

	# Turn on 82m Giant Boss Daijinryuu and verify autonomous flanking + real support fire damage!
	gm.set_giant_boss_enabled(true, false, false)
	var boss_hp_before := gm.world.giant_boss.hp
	hng._ai_target_scan_t = 0.0
	for _ct in range(260): # 4.3s autonomous combat intercept & support volley!
		hng._physics_process(1.0 / 60.0)
	var boss_hp_after := gm.world.giant_boss.hp
	if not hng._ai_combat_active or boss_hp_after >= boss_hp_before:
		fails.append("T6: Autonomous Combat Support failed! active=%s hp=%.1f->%.1f" % [str(hng._ai_combat_active), boss_hp_before, boss_hp_after])
	print("[T6 AUTODRIVE_5VEH_AI] robo_form_kept=%s aux_ticks=%d patrol_dist=%.1fm gyror_alt=%.1fm boss_dmg=%.1f hud_btn=%s" % [
		str(mecha.form == DekaBaseMechaController.Form.ROBO), aux_ticks, patrol_dist, gyror_alt,
		boss_hp_before - boss_hp_after, str(gm.hud._dock_btn_squad_ai != null)
	])

	if fails.is_empty():
		print("ALL_6_DEKARANGER_3STATE_AND_AI5X_LIVE_TESTS_PASSED! (0 FAILURES)")
		quit(0)
	else:
		for f in fails:
			print("FAILURE: %s" % f)
		quit(1)
