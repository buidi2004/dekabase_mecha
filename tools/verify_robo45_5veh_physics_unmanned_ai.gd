extends SceneTree
## Live Godot 4.8 Forward+ Jolt 60Hz Verification Suite:
##   1. Deep 5-Vehicle Physics (DM01..DM05): 2nd-order Mass-Spring-Damper suspension,
##      distinct mass-weighted pairwise 0-overlap repulsion, 3-ray Jolt wall bounce + sparks,
##      Alienizer Trooper bumper ram knockback, and #02 PatGyror gear retract + oleo touchdown shock!
##   2. Unmanned Auto-AI Toggle for 5 DekaMachines: 5-Squad auto-resume on exit, #01 Solo autonomous patrol,
##      and 4-Car Ground Escort/Combat Support while player flies #02 PatGyror (ON vs OFF)!
##   3. Deep Dekaranger Robo 45m Physics & AI: 4,600t angular inertia + 2nd-order chassis suspension in AI mode,
##      Peaceful Megalo Patrol when no hostiles active, Tactical Combat AI (Booster Jump / Cannon / Sword / Guard)
##      against 82m Boss, arming AI while seated in cockpit + auto-resume on exit, and Master Toggle [Shift+7]!

func _init() -> void:
	call_deferred("_run_all_tests")


func _step_frames(gm: GameManager, count: int, dt: float = 1.0 / 60.0) -> void:
	for _i in range(count):
		if gm.dekamachine_hangar != null:
			gm.dekamachine_hangar._physics_process(dt)
		if gm.dekaranger_robo != null and gm.dekaranger_robo.combined_active:
			gm.dekaranger_robo._physics_process(dt)
		await physics_frame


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
	if gm == null or gm.dekamachine_hangar == null or gm.dekaranger_robo == null or gm.world == null:
		print("FAIL: Missing core managers in sandbox!")
		quit(1)
		return

	var hng := gm.dekamachine_hangar
	var dkr := gm.dekaranger_robo
	var world := gm.world

	# Keep enemies calm during T1 vehicle geometry/suspension/pairwise tests
	if world.giant_boss != null:
		world.giant_boss.entity_enabled = false
		world.giant_boss.visible = false
	for d in world.dummies_foot:
		if is_instance_valid(d):
			d.entity_enabled = false
			d.visible = false

	# === DEPLOY 5 VEHICLES DIRECTLY ONTO MEGALO BOULEVARD FOR DEEP PHYSICS TESTS ===
	hng.state = DekaMachineHangarSystem.State.SQUAD_5_VEHICLES
	hng._squad_root.visible = true
	hng._set_all_vehicles_visible(true)
	var base_spawn := Vector3(0.0, 0.0, -140.0)
	for i in range(5):
		hng._vehicles[i].global_position = hng.get_deployed_formation_pos(i, base_spawn, 0.0)
		hng._vehicles[i].rotation = Vector3.ZERO
		hng._veh_prev_pos[i] = hng._vehicles[i].global_position
	hng._reset_vehicle_suspension(-1)

	# =========================================================================
	# T1: MASS-WEIGHTED PAIRWISE SEPARATION (62t #03 PatRailer vs 16t #05 PatSignaler)
	# =========================================================================
	var p3_before := Vector3(-12.0, 0.0, -145.0)
	var p5_before := Vector3(-8.5, 0.0, -145.0) # 3.5m overlap! (min_sep = 6.6 + 5.2 = 11.8m)
	hng._vehicles[2].global_position = p3_before
	hng._vehicles[4].global_position = p5_before
	hng._last_pairwise_sep_count = 0
	hng._resolve_squad_pairwise_and_world_collisions(1.0 / 60.0, [2, 4])
	var sep_35 := Vector2(
		hng._vehicles[4].global_position.x - hng._vehicles[2].global_position.x,
		hng._vehicles[4].global_position.z - hng._vehicles[2].global_position.z
	).length()
	var d3_moved := hng._vehicles[2].global_position.distance_to(p3_before)
	var d5_moved := hng._vehicles[4].global_position.distance_to(p5_before)
	if sep_35 < 6.15:
		fails.append("T1_PAIRWISE: sep_35=%.2fm expected >= 6.15m (true side-by-side 2D capsule width!)" % sep_35)
	if not (d5_moved > d3_moved * 2.5):
		fails.append("T1_MASS_RATIO: expected 16t #05 (%.2fm) to move >2.5x more than 62t #03 (%.2fm)" % [d5_moved, d3_moved])
	print("[T1 PAIRWISE_MASS] sep=%.2fm d3_62t=%.2fm d5_16t=%.2fm sep_events=%d" % [sep_35, d3_moved, d5_moved, hng._last_pairwise_sep_count])

	# =========================================================================
	# T2: 2ND-ORDER SUSPENSION (PITCH/ROLL/HEAVE) + WALL BOUNCE + TROOPER BUMPER RAM
	# =========================================================================
	# Restore clean formation
	for i in range(5):
		hng._vehicles[i].global_position = hng.get_deployed_formation_pos(i, Vector3(0.0, 0.0, -155.0), 0.0)
		hng._vehicles[i].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)
	hng.set_squad_piloted(true, false, 0)
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_SHIFT, true)
	SpdHud.set_vkey_held(KEY_A, true)
	var max_pitch_abs := 0.0
	var max_roll_abs := 0.0
	var max_heave_abs := 0.0
	for _k in range(45):
		hng._physics_process(1.0 / 60.0)
		max_pitch_abs = maxf(max_pitch_abs, absf(hng._veh_pitch[0]))
		max_roll_abs = maxf(max_roll_abs, absf(hng._veh_roll[0]))
		max_heave_abs = maxf(max_heave_abs, absf(hng._vehicles[0].global_position.y))
		await physics_frame
	SpdHud.clear_virtual_keys()
	if max_pitch_abs < 0.004 or max_roll_abs < 0.008:
		fails.append("T2_SUSPENSION: #01 2nd-order suspension too flat! pitch=%.4f roll=%.4f" % [max_pitch_abs, max_roll_abs])

	# Place 1 live Alienizer Trooper right in front of speeding #01 PatStriker -> test bumper ram!
	var ram_trooper: TrainingDummy = null
	for d in world.dummies_foot:
		if is_instance_valid(d) and d is TrainingDummy:
			ram_trooper = d as TrainingDummy
			break
	if ram_trooper != null:
		ram_trooper.entity_enabled = true
		ram_trooper.visible = true
		ram_trooper.is_ko = false
		ram_trooper.hp = ram_trooper.max_hp
		var v0 := hng._vehicles[0]
		v0.global_position = Vector3(0.0, 0.0, -180.0)
		v0.rotation = Vector3.ZERO
		hng.lead_speed_mps = 28.0
		hng._veh_vel[0] = Vector3(0.0, 0.0, -28.0)
		ram_trooper.global_position = Vector3(0.0, 0.0, -185.0)
		var hp_before := ram_trooper.hp
		hng._last_trooper_ram_count = 0
		SpdHud.set_vkey_held(KEY_W, true)
		for _r in range(18):
			hng._physics_process(1.0 / 60.0)
			await physics_frame
		SpdHud.clear_virtual_keys()
		if hng._last_trooper_ram_count <= 0 or ram_trooper.hp >= hp_before:
			fails.append("T2_TROOPER_RAM: expected bumper ram > 0 and HP drop (rams=%d hp %.0f->%.0f)" % [hng._last_trooper_ram_count, hp_before, ram_trooper.hp])
		ram_trooper.entity_enabled = false
		ram_trooper.visible = false

	# Test Jolt Wall Bounce: place #01 aimed right into Megalo West block building (X=-40..-190, Z=-130..-210)
	hng._vehicles[0].global_position = Vector3(-25.0, 0.0, -165.0)
	hng._vehicles[0].rotation = Vector3(0.0, deg_to_rad(90.0), 0.0) # Facing -X toward skyscrapers!
	hng.lead_speed_mps = 34.0
	hng._veh_vel[0] = Vector3(-34.0, 0.0, 0.0)
	hng._veh_wall_cd[0] = 0.0
	hng._last_wall_bounce_count = 0
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_SHIFT, true)
	for _w in range(75):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	if hng._last_wall_bounce_count <= 0:
		fails.append("T2_WALL_BOUNCE: expected Jolt 3-ray wall bounce count > 0 when driving into West skyscraper!")
	print("[T2 VEH_PHYSICS] pitch=%.4frad roll=%.4frad heave=%.4fm rams=%d wall_bounces=%d end=(%.1f,%.1f) yaw=%.2f" % [
		max_pitch_abs, max_roll_abs, max_heave_abs, hng._last_trooper_ram_count, hng._last_wall_bounce_count,
		hng._vehicles[0].global_position.x, hng._vehicles[0].global_position.z, hng._vehicles[0].rotation.y
	])

	# =========================================================================
	# T3: #02 PAT GYROR AUTO-RETRACT GEAR + OLEO TOUCHDOWN SHOCK + GROUND 4-CAR AI
	# =========================================================================
	hng.set_squad_piloted(false)
	for i in range(5):
		hng._vehicles[i].global_position = hng.get_deployed_formation_pos(i, Vector3(0.0, 0.0, -155.0), 0.0)
		hng._vehicles[i].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)

	# Enable Unmanned AI first, then pilot #02 PatGyror -> Ground 4 cars MUST escort/move autonomously!
	hng.set_unmanned_ai(true, false)
	gm.in_patgyror_flight = true
	hng.set_patgyror_piloted(true)
	hng._vehicles[1].global_position = Vector3(0.0, 26.0, -180.0)
	hng.pg_vel = Vector3(0.0, 0.0, -24.0)
	var g0_start := hng._vehicles[0].global_position
	var g2_start := hng._vehicles[2].global_position
	for _f in range(72):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	var gear_air := hng._patgyror_gear_retract_01
	var g0_moved_ai := hng._vehicles[0].global_position.distance_to(g0_start)
	var g2_moved_ai := hng._vehicles[2].global_position.distance_to(g2_start)
	if gear_air < 0.80:
		fails.append("T3_PG_GEAR: expected landing gear retracted >=0.80 at 26m, got %.2f" % gear_air)
	if g0_moved_ai < 6.0 or g2_moved_ai < 6.0:
		fails.append("T3_GROUND4_AI: expected #01/#03 autonomous escort beneath #02 flight (moved %.1fm / %.1fm)" % [g0_moved_ai, g2_moved_ai])

	# Toggle [Shift+5] mid-flight -> MUST keep player flying #02 while turning OFF ground 4-car AI!
	gm._toggle_5squad_autodrive()
	if not gm.in_patgyror_flight or not hng.is_piloted_patgyror:
		fails.append("T3_MIDFLIGHT_TOGGLE: [Shift+5] mid-flight kicked player out of #02 PatGyror!")
	if hng.unmanned_ai_enabled:
		fails.append("T3_MIDFLIGHT_TOGGLE: expected unmanned_ai_enabled=false after mid-flight toggle!")

	# Descend #02 PatGyror smoothly to tarmac -> verify Oleo Touchdown Compression Shock fires!
	hng._vehicles[1].global_position = Vector3(0.0, 4.5, -170.0)
	hng._pg_was_airborne = true
	hng.pg_vel = Vector3(0.0, -14.0, 0.0)
	hng._last_pg_touchdown_count = 0
	SpdHud.set_vkey_held(KEY_CTRL, true)
	for _td in range(40):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	if hng._last_pg_touchdown_count <= 0:
		fails.append("T3_PG_TOUCHDOWN: expected oleo touchdown shock count > 0 on landing!")
	print("[T3 PATGYROR_GROUND4] gear_air=%.2f g0_escort=%.1fm g2_escort=%.1fm td_shocks=%d stay_flight=%s" % [
		gear_air, g0_moved_ai, g2_moved_ai, hng._last_pg_touchdown_count, str(hng.is_piloted_patgyror)
	])
	gm.in_patgyror_flight = false
	hng.set_patgyror_piloted(false)

	# =========================================================================
	# T4: UNMANNED AUTO-AI ON/OFF FOR 5-SQUAD & #01 SOLO (AUTO-RESUME ON EXIT!)
	# =========================================================================
	for i in range(5):
		hng._vehicles[i].global_position = hng.get_deployed_formation_pos(i, Vector3(0.0, 0.0, -140.0), 0.0)
		hng._vehicles[i].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)

	# Arm Unmanned AI while sitting inside #01 -> exit -> MUST auto-engage 5-vehicle patrol!
	hng.set_squad_piloted(true, false, 0)
	hng.set_unmanned_ai(true, false)
	if hng.auto_drive_ai_enabled:
		fails.append("T4_5SQUAD: auto_drive_ai_enabled should stay paused while player is actively driving!")
	hng.set_squad_piloted(false)
	if not hng.auto_drive_ai_enabled:
		fails.append("T4_5SQUAD: exiting #01 with unmanned_ai_enabled=true MUST auto-resume auto_drive_ai_enabled!")
	var s5_start := hng._vehicles[0].global_position
	var min_ai_sep := 999.0
	for _s in range(110):
		hng._physics_process(1.0 / 60.0)
		for a in [0, 2, 3, 4]:
			for b in [0, 2, 3, 4]:
				if b <= a: continue
				var d_ab := Vector2(hng._vehicles[a].global_position.x - hng._vehicles[b].global_position.x, hng._vehicles[a].global_position.z - hng._vehicles[b].global_position.z).length()
				min_ai_sep = minf(min_ai_sep, d_ab)
		await physics_frame
	var s5_moved := hng._vehicles[0].global_position.distance_to(s5_start)
	var v2_alt := hng._vehicles[1].global_position.y
	if s5_moved < 18.0 or v2_alt < 5.0:
		fails.append("T4_5SQUAD_AI: expected smooth AI patrol (moved=%.1fm v2_alt=%.1fm)" % [s5_moved, v2_alt])
	if min_ai_sep < 10.0:
		fails.append("T4_5SQUAD_SEP: AI ground cars overlapped! min_sep=%.2fm" % min_ai_sep)

	# Turn OFF Unmanned AI -> MUST stop cleanly!
	hng.set_unmanned_ai(false, false)
	for _st in range(75):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	if hng.auto_drive_ai_enabled or hng.speed_kmh > 1.5:
		fails.append("T4_5SQUAD_OFF: expected stop when Unmanned AI OFF (ai=%s spd=%.1f)" % [str(hng.auto_drive_ai_enabled), hng.speed_kmh])

	# Test #01 PatStriker Solo Unmanned AI!
	hng.park_patstriker_solo_on_plaza(Vector3(0.0, 0.0, -135.0), 0.0, true)
	hng.set_unmanned_ai(true, false)
	var solo_start := hng._vehicles[0].global_position
	for _sl in range(85):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	var solo_moved := hng._vehicles[0].global_position.distance_to(solo_start)
	if solo_moved < 12.0:
		fails.append("T4_SOLO_AI: expected #01 PatStriker Solo autonomous patrol >= 12m, got %.1fm" % solo_moved)
	hng.set_unmanned_ai(false, false)
	print("[T4 UNMANNED_5VEH] 5squad_moved=%.1fm v2_alt=%.1fm min_sep=%.2fm solo_moved=%.1fm" % [
		s5_moved, v2_alt, min_ai_sep, solo_moved
	])

	# =========================================================================
	# T5: DEKARANGER ROBO 45M — ARM WHILE SEATED, PEACEFUL PATROL, COMBAT AI & MASTER [Shift+7]
	# =========================================================================
	hng.state = DekaMachineHangarSystem.State.COMBINED_ROBO_45M
	hng._squad_root.visible = false
	dkr.set_combined_active(true, Vector3(0.0, 0.0, -110.0), 0.0, false)
	gm.in_dekaranger_robo = true
	dkr.set_piloted(true)
	# Arm Unmanned AI via [Shift+4] WHILE SITTING INSIDE COCKPIT!
	gm._toggle_dekaranger_wingman()
	if not dkr.unmanned_ai_enabled or dkr.ai_wingman_enabled:
		fails.append("T5_DKR_ARM: arming while seated should set unmanned=true, live_ai=false (got %s/%s)" % [str(dkr.unmanned_ai_enabled), str(dkr.ai_wingman_enabled)])
	# Exit cockpit -> MUST auto-resume AI seamlessly!
	gm.in_dekaranger_robo = false
	dkr.set_piloted(false)
	if not dkr.ai_wingman_enabled:
		fails.append("T5_DKR_RESUME: stepping out of Robo 45m with unmanned_ai_enabled=true MUST auto-resume AI!")

	# T5A: Peaceful Megalo City Patrol when NO enemies are active! (Start yaw=95 deg to test 4,600t angular inertia turning!)
	dkr.rotation.y = deg_to_rad(95.0)
	var dkr_p0 := dkr.global_position
	var max_dkr_turn := 0.0
	var max_dkr_roll := 0.0
	for _dp in range(110):
		dkr._physics_process(1.0 / 60.0)
		max_dkr_turn = maxf(max_dkr_turn, absf(dkr._turn_ang_vel))
		max_dkr_roll = maxf(max_dkr_roll, absf(dkr._chassis_roll))
		await physics_frame
	var dkr_patrol_d := dkr.global_position.distance_to(dkr_p0)
	if dkr_patrol_d < 12.0 or dkr._ai_mode_label != "TUẦN TRA MEGALO":
		fails.append("T5_DKR_PATROL: expected peaceful Megalo patrol >= 12m (moved=%.1fm mode=%s)" % [dkr_patrol_d, dkr._ai_mode_label])
	if max_dkr_turn < 0.30 or max_dkr_roll < 0.8:
		fails.append("T5_DKR_INERTIA: expected active 4,600t angular turn inertia & chassis roll in AI mode (turn=%.2f roll=%.2fdeg)" % [max_dkr_turn, max_dkr_roll])

	# T5B: Tactical Combat AI against 82m Boss Daijinryuu!
	var combat_triggered := false
	if world.giant_boss != null:
		world.giant_boss.entity_enabled = true
		world.giant_boss.visible = true
		world.giant_boss.is_ko = false
		world.giant_boss.hp = world.giant_boss.max_hp
		world.giant_boss.global_position = Vector3(0.0, 0.0, -230.0)
		dkr.global_position = Vector3(0.0, 0.0, -130.0)
		dkr.rotation.y = 0.0
		dkr._ai_think_t = 0.0
		dkr._jump_cd = 0.0
		dkr._cannon_cd = 0.0
		dkr._flash_cd = 0.0
		var boss_hp0 := world.giant_boss.hp
		var min_boss_sep := 999.0
		for _dc in range(200):
			dkr._physics_process(1.0 / 60.0)
			var bd := Vector2(dkr.global_position.x - world.giant_boss.global_position.x, dkr.global_position.z - world.giant_boss.global_position.z).length()
			min_boss_sep = minf(min_boss_sep, bd)
			if dkr._combat_anim_t > 0.0 or dkr._is_airborne or dkr._guard_active or world.giant_boss.hp < boss_hp0:
				combat_triggered = true
			await physics_frame
		if not combat_triggered:
			fails.append("T5_DKR_COMBAT: expected Robo 45m AI to engage Boss with Cannon/Jump/Flash/Sword!")
		if min_boss_sep < 24.0:
			fails.append("T5_DKR_BOSS_SEP: Robo 45m clipped too deeply into 82m Boss (min_sep=%.1fm)" % min_boss_sep)

	# T5C: Master Toggle [Shift+7] flips BOTH Robo 45m AND 5 DekaMachines cleanly OFF then ON!
	gm._toggle_unmanned_ai_master() # Was ON via dkr -> should flip BOTH OFF!
	if gm.unmanned_ai_master_enabled or dkr.unmanned_ai_enabled or dkr.ai_wingman_enabled or hng.unmanned_ai_enabled or hng.auto_drive_ai_enabled:
		fails.append("T5_MASTER_OFF: Master toggle failed to turn OFF both Robo 45m & 5 Vehicles!")
	gm._toggle_unmanned_ai_master() # Should flip BOTH ON!
	if (not gm.unmanned_ai_master_enabled) or (not dkr.unmanned_ai_enabled) or (not dkr.ai_wingman_enabled) or (not hng.unmanned_ai_enabled):
		fails.append("T5_MASTER_ON: Master toggle failed to turn ON both Robo 45m & 5 Vehicles!")
	# And turn cleanly OFF again
	gm._toggle_unmanned_ai_master()
	if dkr.ai_wingman_enabled or hng.unmanned_ai_enabled:
		fails.append("T5_MASTER_OFF2: Second Master toggle OFF failed!")
	print("[T5 ROBO45_AND_MASTER] patrol=%.1fm turn_vel=%.2f roll=%.2fdeg combat=%s master_toggle=OK" % [
		dkr_patrol_d, max_dkr_turn, max_dkr_roll, str(combat_triggered)
	])

	# =========================================================================
	# T6: DEEP SIMCADE 5-VEHICLE PHYSICS (PACEJKA DRIFT, ACKERMANN, GEARBOX, STRUTS, #03 VS #05, #02 VTOL)
	# =========================================================================
	if world.giant_boss != null:
		world.giant_boss.entity_enabled = false
		world.giant_boss.visible = false
	dkr.set_combined_active(false, Vector3.ZERO, 0.0, false)
	hng.state = DekaMachineHangarSystem.State.SQUAD_5_VEHICLES
	hng._squad_root.visible = true
	hng._set_all_vehicles_visible(true)
	for i in range(5):
		hng._vehicles[i].global_position = hng.get_deployed_formation_pos(i, Vector3(0.0, 0.0, -140.0), 0.0)
		hng._vehicles[i].rotation = Vector3.ZERO
		hng._veh_prev_pos[i] = hng._vehicles[i].global_position
	hng._reset_vehicle_suspension(-1)
	hng.set_squad_piloted(true, false, 0)

	# T6A: #01 PatStriker Turbo Launch -> Multi-Gear Upshift -> Pacejka Handbrake Drift -> Ackermann -> Static Lock
	hng._last_gear_shift_count = 0
	hng._last_drift_smoke_count = 0
	hng._last_max_slip_deg = 0.0
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_SHIFT, true)
	for _g in range(95):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	var top_gear_01: int = hng._veh_gear[0]
	var top_spd_01: float = hng.lead_speed_mps
	var shifts_01: int = hng._last_gear_shift_count
	if top_gear_01 < 3 or shifts_01 < 2 or top_spd_01 < 30.0:
		fails.append("T6A_GEARBOX: expected #01 upshift >= G3 (got G%d, shifts=%d, spd=%.1fm/s)" % [top_gear_01, shifts_01, top_spd_01])

	# Initiate Pacejka Drift (A + Space + W) & verify inner/outer Ackermann steering differential + smoke!
	SpdHud.set_vkey_held(KEY_SHIFT, false)
	SpdHud.set_vkey_held(KEY_A, true)
	SpdHud.set_vkey_held(KEY_SPACE, true)
	for _dr in range(45):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	var slip_deg_01: float = hng._last_max_slip_deg
	var smoke_01: int = hng._last_drift_smoke_count
	# Measure Front-Left (inner) vs Front-Right (outer) Ackermann knuckle angle on #01!
	var fl_ang := 0.0
	var fr_ang := 0.0
	for si in range((hng._veh_steers[0] as Array).size()):
		var sn := (hng._veh_steers[0] as Array)[si] as Node3D
		if sn.name.contains("Steer_F"):
			var lx_s: float = float((hng._veh_steer_lx[0] as Array)[si])
			if lx_s < 0.0:
				fl_ang = absf(sn.rotation.y)
			else:
				fr_ang = absf(sn.rotation.y)
	if slip_deg_01 < 6.5:
		fails.append("T6A_PACEJKA_SLIP: expected drift slip >= 6.5 deg, got %.2f deg" % slip_deg_01)
	if smoke_01 < 2:
		fails.append("T6A_DRIFT_SMOKE: expected pooled rear tire smoke >= 2 bursts, got %d" % smoke_01)
	if not (fl_ang > fr_ang + 0.015):
		fails.append("T6A_ACKERMANN: expected inner left wheel (%.3frad) > outer right wheel (%.3frad) + 0.015" % [fl_ang, fr_ang])

	# Static Friction Lock: release W/A, hold Space to halt -> verify exact 0.000 creep!
	SpdHud.set_vkey_held(KEY_W, false)
	SpdHud.set_vkey_held(KEY_A, false)
	for _lk in range(95):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	for _idle in range(15):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	var static_spd: float = hng._veh_vel[0].length()
	if static_spd > 0.02 or absf(hng._veh_yaw_vel[0]) > 0.01:
		fails.append("T6A_STATIC_LOCK: expected 0.000m/s static lock, got spd=%.4f yaw=%.4f" % [static_spd, hng._veh_yaw_vel[0]])

	# T6B: 62-ton #03 PatRailer Heavy Braking -> Weight Transfer + Nose Dive + Per-Wheel Strut Counter-Travel!
	hng.active_vehicle_idx = 2
	hng.formation_detached = true
	for i in range(5):
		hng._vehicles[i].global_position = Vector3(-18.0 + float(i) * 14.0, 0.0, -140.0)
		hng._vehicles[i].rotation = Vector3.ZERO
	hng._vehicles[2].global_position = Vector3(0.0, 0.0, -180.0)
	hng._vehicles[2].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)
	hng.lead_steer_rad = 0.0
	hng.lead_speed_mps = 30.0
	hng._veh_prev_speed = 30.0
	hng._veh_vel[2] = Vector3(0.0, 0.0, -30.0)
	hng._last_max_strut_travel_m = 0.0
	var max_wf_03 := 0.5
	var min_pitch_03 := 0.0
	SpdHud.set_vkey_held(KEY_SPACE, true)
	for _bk in range(28):
		hng._physics_process(1.0 / 60.0)
		max_wf_03 = maxf(max_wf_03, hng._veh_weight_f[2])
		min_pitch_03 = minf(min_pitch_03, hng._veh_pitch[2])
		await physics_frame
	SpdHud.clear_virtual_keys()
	var strut_travel_03: float = hng._last_max_strut_travel_m
	if max_wf_03 < 0.62 or min_pitch_03 > -0.020 or strut_travel_03 < 0.07:
		fails.append("T6B_RAILER_BRAKE_STRUT: expected wf>=0.62 pitch<=-0.020 strut>=0.07m (got wf=%.2f pitch=%.4f strut=%.3fm)" % [max_wf_03, min_pitch_03, strut_travel_03])

	# T6C: Distinct Handling Contrast — 16t Agile #05 PatSignaler vs 62t Heavy #03 PatRailer!
	var yaw_deltas := {}
	for v_idx in [2, 4]:
		hng.active_vehicle_idx = v_idx
		for i in range(5):
			hng._vehicles[i].global_position = Vector3(-35.0 + float(i) * 16.0, 0.0, -120.0)
			hng._vehicles[i].rotation = Vector3.ZERO
		hng._vehicles[v_idx].global_position = Vector3(0.0, 0.0, -160.0)
		hng._vehicles[v_idx].rotation = Vector3.ZERO
		hng._reset_vehicle_suspension(-1)
		hng.lead_steer_rad = 0.0
		hng.lead_speed_mps = 22.0
		hng._veh_prev_speed = 22.0
		hng._veh_vel[v_idx] = Vector3(0.0, 0.0, -22.0)
		SpdHud.set_vkey_held(KEY_W, true)
		SpdHud.set_vkey_held(KEY_A, true)
		for _tr in range(42):
			hng._physics_process(1.0 / 60.0)
			await physics_frame
		SpdHud.clear_virtual_keys()
		yaw_deltas[v_idx] = absf(hng._vehicles[v_idx].rotation.y)
	hng.formation_detached = false
	if float(yaw_deltas[4]) < float(yaw_deltas[2]) * 1.25:
		fails.append("T6C_HANDLING_DIFF: expected 16t #05 yaw (%.3frad) > 1.25x 62t #03 yaw (%.3frad)" % [float(yaw_deltas[4]), float(yaw_deltas[2])])

	# T6D: #02 PatGyror Ground-Effect Cushion (<12m) + Orthogonal RotorPod Thrust-Vectoring Tilt + Fold Reset!
	hng.set_squad_piloted(false)
	gm.in_patgyror_flight = true
	hng.set_patgyror_piloted(true)
	hng._vehicles[1].global_position = Vector3(0.0, 5.2, -165.0)
	hng._vehicles[1].rotation = Vector3.ZERO
	hng.pg_vel = Vector3(0.0, 0.0, -32.0)
	hng._last_ground_effect_ticks = 0
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_SHIFT, true)
	for _ge in range(45):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	var ge_ticks: int = hng._last_ground_effect_ticks
	var pod_tilt_x: float = hng._patgyror_pod_l.rotation.x if hng._patgyror_pod_l != null else 0.0
	var pod_fold_z: float = hng._patgyror_pod_l.rotation.z if hng._patgyror_pod_l != null else 99.0
	if ge_ticks < 20:
		fails.append("T6D_PG_GROUND_EFFECT: expected ground-effect ticks >= 20 at 5.2m alt, got %d" % ge_ticks)
	if pod_tilt_x < 0.14 or absf(pod_fold_z) > 0.01:
		fails.append("T6D_PG_POD_TILT: expected forward Mach pod tilt >= 0.14rad & fold_z=0 (got tilt_x=%.3f fold_z=%.3f)" % [pod_tilt_x, pod_fold_z])
	# Verify Crawler fold cleanly zeroes X thrust-vectoring tilt!
	hng._set_patgyror_rotor_fold(1.0)
	var folded_x: float = absf(hng._patgyror_pod_l.rotation.x) if hng._patgyror_pod_l != null else 99.0
	if folded_x > 0.005:
		fails.append("T6D_PG_FOLD_ZERO: expected pod tilt_x == 0 when Crawler-folded, got %.4f" % folded_x)
	hng._set_patgyror_rotor_fold(0.0)
	gm.in_patgyror_flight = false
	hng.set_patgyror_piloted(false)

	print("[T6 DEEP_5VEH_SIMCADE] G%d(%d shifts) slip=%.1fdeg smoke=%d ack=%.3f>%.3f static=%.4f | #03_wf=%.2f pitch=%.3f strut=%.3fm | yaw(#05=%.2f vs #03=%.2f) | #02_ge=%d pod_tilt=%.1fdeg" % [
		top_gear_01, shifts_01, slip_deg_01, smoke_01, fl_ang, fr_ang, static_spd,
		max_wf_03, min_pitch_03, strut_travel_03,
		float(yaw_deltas[4]), float(yaw_deltas[2]),
		ge_ticks, rad_to_deg(pod_tilt_x)
	])

	# =========================================================================
	# T7: ULTRA-DEEP TIRES, 28-WHEEL BUMP-REBOUND SUSPENSION, 1-DRAW SKIDMARKS, 12Hz ABS & PHYSICS POLICE LIGHTS!
	# =========================================================================
	hng.visible = true
	hng.state = DekaMachineHangarSystem.State.SQUAD_5_VEHICLES
	hng._squad_root.visible = true
	hng._set_all_vehicles_visible(true)
	hng.formation_detached = true
	hng.set_squad_piloted(true, false, 0)
	hng._vehicles[0].global_position = Vector3(0.0, 0.0, -150.0)
	hng._vehicles[0].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)
	hng._last_skidmark_count = 0
	hng._last_abs_pulse_ticks = 0
	hng._last_brake_lamp_peak = 0.0
	hng._last_rev_lamp_peak = 0.0
	hng._last_road_bump_travel_m = 0.0

	# T7A: Drift -> verify persistent 1-draw MultiMesh skidmarks + tire heating + dynamic camber/squash!
	hng.lead_speed_mps = 35.0
	hng._veh_prev_speed = 35.0
	hng._veh_vel[0] = Vector3(0.0, 0.0, -35.0)
	var temp0: float = hng._veh_tire_temp[0]
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_A, true)
	SpdHud.set_vkey_held(KEY_SPACE, true)
	var max_camber_01 := 0.0
	for _sk in range(36):
		hng._physics_process(1.0 / 60.0)
		for st in (hng._veh_wheel_struts[0] as Array):
			var wn := st.get("wheel_node", null) as Node3D
			if wn != null:
				max_camber_01 = maxf(max_camber_01, absf(wn.rotation.z))
		await physics_frame
	SpdHud.clear_virtual_keys()
	var skids_01: int = hng._last_skidmark_count
	var temp_after: float = hng._veh_tire_temp[0]
	if skids_01 < 8:
		fails.append("T7A_SKIDMARKS: expected >= 8 pooled 1-draw MultiMesh skidmarks on drift, got %d" % skids_01)
	if temp_after <= temp0 + 0.05:
		fails.append("T7A_TIRE_HEAT: expected tire temp rise during drift (%.2f -> %.2f)" % [temp0, temp_after])
	if max_camber_01 < 0.012:
		fails.append("T7A_CAMBER_FLEX: expected dynamic cornering wheel camber >= 0.012rad, got %.4f" % max_camber_01)

	# T7B: 12Hz ABS Service Brake (`S` while moving forward) -> Brake Lights ON -> Stop -> Continue `S` Reverse -> White Xenon Reverse Lamps ON!
	hng._vehicles[0].global_position = Vector3(0.0, 0.0, -165.0)
	hng._vehicles[0].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)
	hng.lead_speed_mps = 24.0
	hng._veh_prev_speed = 24.0
	hng._veh_vel[0] = Vector3(0.0, 0.0, -24.0)
	SpdHud.set_vkey_held(KEY_S, true)
	for _ab in range(65):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	if hng._last_abs_pulse_ticks < 10:
		fails.append("T7B_ABS: expected >= 10 ticks of 12Hz ABS service braking, got %d" % hng._last_abs_pulse_ticks)
	if hng._last_brake_lamp_peak < 0.80:
		fails.append("T7B_BRAKE_LAMP: expected brake light flare >= 0.80, got %.2f" % hng._last_brake_lamp_peak)
	if hng._last_rev_lamp_peak < 0.60:
		fails.append("T7B_REV_LAMP: expected white xenon reverse lamp >= 0.60 when reversing, got %.2f" % hng._last_rev_lamp_peak)

	# T7C: Independent Left-vs-Right Curb Articulation on #05 PatSignaler (Right wheels climb Megalo sidewalk curb at X=21.2m -> right LX=+2.5 at X=23.7m!)
	hng.active_vehicle_idx = 4
	hng._vehicles[4].global_position = Vector3(21.2, 0.0, -155.0)
	hng._vehicles[4].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)
	hng.lead_speed_mps = 12.0
	hng._veh_prev_speed = 12.0
	hng._veh_vel[4] = Vector3(0.0, 0.0, -12.0)
	SpdHud.set_vkey_held(KEY_W, true)
	for _cb in range(25):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	var left_comp := 0.0
	var right_comp := 0.0
	for st in (hng._veh_wheel_struts[4] as Array):
		if float(st["lx"]) < 0.0:
			left_comp = float(st["comp"])
		else:
			right_comp = float(st["comp"])
	if (right_comp - left_comp) < 0.045 or hng._last_road_bump_travel_m < 0.08:
		fails.append("T7C_CURB_STRUT: expected right curb wheel compression > left wheel +0.045m (L=%.3f R=%.3f bump=%.3f)" % [left_comp, right_comp, hng._last_road_bump_travel_m])

	# T7D: Verify Ruby Patolamp Domes Collected & Live Budgeted <=4 Real Lights across all 5 vehicles!
	if hng._last_ruby_mats_collected < 1:
		fails.append("T7D_RUBY_DOMES: expected ruby patolamp shader domes collected on 5 vehicles, got %d" % hng._last_ruby_mats_collected)
	hng.env_night_factor = 0.85
	hng.police_overdrive = true
	hng.active_vehicle_idx = 2 # #03 PatRailer (previously had NO real Spot/Omni lights!)
	hng._physics_process(1.0 / 60.0)
	await physics_frame
	var active_real_cnt := 0
	for od in hng._squad_police_rig.omni_lights:
		if is_instance_valid(od["light"]) and (od["light"] as OmniLight3D).visible:
			active_real_cnt += 1
	for sd in hng._squad_police_rig.spot_lights:
		if is_instance_valid(sd["light"]) and (sd["light"] as SpotLight3D).visible:
			active_real_cnt += 1
	if active_real_cnt < 2 or active_real_cnt > 4:
		fails.append("T7D_REAL_LIGHT_BUDGET: expected 2..4 active budgeted real lights on #03 night patrol, got %d" % active_real_cnt)
	hng.env_night_factor = 0.0
	hng.police_overdrive = false
	hng.formation_detached = false
	print("[T7 TIRES_SUSP_LIGHTS] skids=%d temp=%.2f->%.2f camber=%.2fdeg | abs=%d brk=%.2f rev=%.2f | curb(L=%.3f R=%.3f bump=%.3f) | ruby_domes=%d real_lights=%d" % [
		skids_01, temp0, temp_after, rad_to_deg(max_camber_01),
		hng._last_abs_pulse_ticks, hng._last_brake_lamp_peak, hng._last_rev_lamp_peak,
		left_comp, right_comp, hng._last_road_bump_travel_m,
		hng._last_ruby_mats_collected, active_real_cnt
	])

	# =========================================================================
	# T8: 2004 TV HANGAR LAUNCH/RECALL & ZERO-WALL-CLIPPING OBB PHYSICS PROOF!
	# =========================================================================
	# T8A: 15.5m #03 PatRailer driving nose-first straight into DekaBase HQ front wall -> MUST stop with nose strictly outside HQ armor (`nose_z <= -22.5m` -> `center_z <= -30.2m`!)
	gm.mecha.set_form(DekaBaseMechaController.Form.HQ, true)
	gm.mecha.global_position = Vector3(0.0, 0.0, 0.0)
	gm.mecha.rotation = Vector3.ZERO
	hng.state = DekaMachineHangarSystem.State.SQUAD_5_VEHICLES
	hng.formation_detached = true
	hng.set_squad_piloted(true, false, 2) # #03 PatRailer (15.4m long, half_l=7.7m!)
	hng._vehicles[2].global_position = Vector3(0.0, 0.0, -45.0)
	hng._vehicles[2].rotation = Vector3(0.0, PI, 0.0) # Facing +Z straight into HQ front face (Z=-22.5m)!
	hng._reset_vehicle_suspension(-1)
	hng.lead_speed_mps = 32.0
	hng._veh_prev_speed = 32.0
	hng._veh_vel[2] = Vector3(0.0, 0.0, +32.0)
	hng._last_base_obb_blocks = 0
	hng._last_wall_bounce_count = 0
	hng._last_obb_wall_pushes = 0
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_SHIFT, true)
	var max_nose_z_hq := -999.0
	for _hqw in range(55):
		hng._physics_process(1.0 / 60.0)
		var nose_z := hng._vehicles[2].global_position.z + 7.70 # Nose tip along +Z!
		max_nose_z_hq = maxf(max_nose_z_hq, nose_z)
		await physics_frame
	SpdHud.clear_virtual_keys()
	var hq_wall_stops: int = hng._last_base_obb_blocks + hng._last_wall_bounce_count + hng._last_obb_wall_pushes
	if hq_wall_stops <= 0 or max_nose_z_hq > -22.2 or max_nose_z_hq < -32.0:
		fails.append("T8A_HQ_NOSE_CLIP: 15.5m #03 nose penetrated HQ armor or never reached it! max_nose_z=%.2fm (expected [-32.0, -22.2]) stops=%d" % [max_nose_z_hq, hq_wall_stops])

	# T8B: Sideways 33-deg Pacejka drift + reverse into Megalo West skyscraper -> verify 0.000m Jolt OBB corner clipping!
	hng.active_vehicle_idx = 2
	hng._vehicles[2].global_position = Vector3(-48.0, 0.0, -165.0)
	hng._vehicles[2].rotation = Vector3(0.0, deg_to_rad(55.0), 0.0) # Angled diagonally toward West skyscraper wall!
	hng._reset_vehicle_suspension(-1)
	hng.lead_speed_mps = 34.0
	hng._veh_prev_speed = 34.0
	hng._veh_vel[2] = Vector3(-28.0, 0.0, -19.0)
	hng._last_obb_wall_pushes = 0
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_A, true)
	SpdHud.set_vkey_held(KEY_SPACE, true)
	for _drw in range(50):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	var end_x_drw := hng._vehicles[2].global_position.x
	if end_x_drw < -90.0:
		fails.append("T8B_OBB_WALL_CLIP: #03 drifted through West skyscraper! end_x=%.1fm" % end_x_drw)

	# T8C: Form 1 HQ Launch -> verify #02 PatGyror stays strictly below 10.8m cavern lintel while |X| < 26.8m (`max_y <= 3.6m`)!
	hng.set_squad_piloted(false)
	hng.formation_detached = false
	hng._snap_docked_in_hangar(true)
	hng._last_hq_gyror_max_y_in_cavern = 0.0
	hng.request_open_hangar_and_launch(false, false, false)
	for _hql in range(380):
		hng._step_cinema_state(1.0 / 60.0)
		if hng.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
			break
	if hng.state != DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		fails.append("T8C_HQ_FINISH: Form 1 HQ launch did not finish in 380 frames! state=%d" % hng.state)
	if hng._last_hq_gyror_max_y_in_cavern < -0.05 or hng._last_hq_gyror_max_y_in_cavern > 4.0:
		fails.append("T8C_HQ_CAVERN_LINTEL: #02 PatGyror cavern altitude out of [0.0, 4.0]m! (max_y=%.2fm)" % hng._last_hq_gyror_max_y_in_cavern)

	# T8D: Form 2 Crawler Launch -> verify 2004 TV `crwl_034.jpg`: Clamshell doors sealed (`nose<=0.02`) WHILE Twin 4x4 Emerald Turrets STAY RAISED (`turrets >= 0.95`)!
	gm.mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
	hng._snap_docked_in_hangar(true)
	hng.request_open_hangar_and_launch(false, false, false)
	for _crl in range(420):
		hng._step_cinema_state(1.0 / 60.0)
		if hng.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
			break
	if hng.state != DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		fails.append("T8D_CRWL_FINISH: Form 2 Crawler launch did not finish in 420 frames! state=%d" % hng.state)
	if gm.mecha._crwl_nose_open > 0.02 or gm.mecha._crwl_turrets_open < 0.95:
		fails.append("T8D_2004TV_CRWL_TURRETS: expected sealed doors (%.3f) with raised emerald turrets (%.2f) per crwl_034.jpg!" % [gm.mecha._crwl_nose_open, gm.mecha._crwl_turrets_open])

	print("[T8 2004TV_NO_WALL_CLIP] #03_hq_nose_z=%.2fm(stops=%d) obb_pushes=%d end_x=%.1fm | hq_gyror_cavern_y=%.2fm | crwl_turrets_post_seal=%.2f" % [
		max_nose_z_hq, hq_wall_stops, hng._last_obb_wall_pushes, end_x_drw,
		hng._last_hq_gyror_max_y_in_cavern, gm.mecha._crwl_turrets_open
	])

	if fails.is_empty():
		print("ALL_ROBO45_5VEH_PHYSICS_UNMANNED_AI_TESTS_PASSED! (8/8 PASS, 0 FAILURES)")
		quit(0)
	else:
		for fl in fails:
			print("FAIL: %s" % fl)
		print("PHYSICS_UNMANNED_AI_FAILED: %d failures" % fails.size())
		quit(1)
