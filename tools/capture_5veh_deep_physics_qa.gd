extends SceneTree
## Live Godot 4.8 Forward+ Vulkan 4-Angle Visual & Performance QA for Deep 5-Vehicle Simcade Physics:
##   1. #01 PatStriker Pacejka handbrake drift + Ackermann wheels + pooled rear tire smoke + grounded struts
##   2. #03 PatRailer 62t heavy air-brake nose-dive + 10/10 grounded strut tires + brake smoke
##   3. #02 PatGyror low-altitude (4.5m) VTOL ground-effect dust wash + +18 deg forward RotorPod thrust-vectoring
##   4. All 5 DekaMachines carving Megalo Grand Avenue + live FPS / DrawCalls / VRAM telemetry!

const OUT_DIR := "work/5veh_deep_physics_qa"

func _init() -> void:
	call_deferred("_run_qa")


func _save_shot(fname: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
		var p := ProjectSettings.globalize_path("res://%s/%s" % [OUT_DIR, fname])
		img.save_png(p)
		print("SAVED_QA_SHOT: %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _measure_fps(frames: int = 36) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	for _i in range(frames):
		await process_frame
	var dt_s := maxf(0.001, float(Time.get_ticks_usec() - t0) * 0.000001)
	var fps := float(frames) / dt_s
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var vram_mb := float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
	return {"fps": fps, "dc": dc, "vram": vram_mb}


func _run_qa() -> void:
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	var inst := packed.instantiate()
	root.add_child(inst)
	for _i in range(6):
		await process_frame

	var gm := inst as GameManager
	var hng := gm.dekamachine_hangar
	var world := gm.world
	if world.giant_boss != null:
		world.giant_boss.entity_enabled = false
		world.giant_boss.visible = false
	for d in world.dummies_foot:
		if is_instance_valid(d):
			d.entity_enabled = false
			d.visible = false
	if gm.hud != null:
		gm.hud.visible = false

	# Keep GameManager camera switching out of our way during scripted QA photography
	gm.set_process(false)
	gm.set_physics_process(false)
	# Deploy 5 vehicles cleanly on Megalo Grand Avenue (make root & hangar_root visible so vehicles AND tire smoke pool render!)
	hng.visible = true
	if hng._hangar_root != null:
		hng._hangar_root.visible = true
	hng.state = DekaMachineHangarSystem.State.SQUAD_5_VEHICLES
	hng._squad_root.visible = true
	hng._set_all_vehicles_visible(true)
	hng.formation_detached = true
	var qa_cam := Camera3D.new()
	qa_cam.fov = 48.0
	qa_cam.far = 2500.0
	inst.add_child(qa_cam)

	# === SHOT 1: #01 PATSTRIKER PACEJKA HANDBRAKE DRIFT + PERSISTENT SKIDMARKS + ACKERMANN + TIRE SMOKE + BRAKE LIGHTS ===
	for i in range(5):
		hng._vehicles[i].global_position = Vector3(-42.0 + float(i) * 18.0, 0.0, -90.0)
		hng._vehicles[i].rotation = Vector3.ZERO
	hng._vehicles[0].global_position = Vector3(0.0, 0.0, -145.0)
	hng._vehicles[0].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)
	hng.set_squad_piloted(true, false, 0)
	hng.police_overdrive = true
	hng.lead_speed_mps = 38.0
	hng._veh_prev_speed = 38.0
	hng._veh_vel[0] = Vector3(0.0, 0.0, -38.0)
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_A, true)
	SpdHud.set_vkey_held(KEY_SPACE, true)
	for _k in range(38):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	hng.set_physics_process(false)
	var v0 := hng._vehicles[0]
	var fwd0 := -v0.global_transform.basis.z
	var right0 := v0.global_transform.basis.x
	# Rear-3/4 angle showcases BOTH persistent black twin skidmarks curving behind rear tires, smoke, brake flare & Ackermann turn!
	qa_cam.global_position = v0.global_position - fwd0 * 14.5 - right0 * 10.5 + Vector3(0.0, 4.8, 0.0)
	qa_cam.look_at(v0.global_position + Vector3(0.0, 1.5, 0.0) + fwd0 * 1.0, Vector3.UP)
	qa_cam.make_current()
	var m1 := await _measure_fps(24)
	await _save_shot("01_patstriker_pacejka_drift.png")
	hng.set_physics_process(true)
	print("QA_SHOT_1 #01_DRIFT_SKID: slip=%.1fdeg G%d skids=%d smoke=%d brk=%.2f | FPS=%.1f DC=%d VRAM=%.1fMB" % [
		rad_to_deg(absf(hng._veh_slip_rad[0])), hng._veh_gear[0], hng._last_skidmark_count, hng._last_drift_smoke_count, hng._veh_brake_01[0], m1["fps"], m1["dc"], m1["vram"]
	])

	# === SHOT 2: #03 PATRAILER 62T EMERGENCY AIR-BRAKE NOSE DIVE + 10/10 GROUNDED STRUTS + BLAZING BRAKE LIGHTS ===
	hng.active_vehicle_idx = 2
	hng._vehicles[2].global_position = Vector3(0.0, 0.0, -170.0)
	hng._vehicles[2].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)
	hng.lead_steer_rad = 0.0
	hng.lead_speed_mps = 33.0
	hng._veh_prev_speed = 33.0
	hng._veh_vel[2] = Vector3(0.0, 0.0, -33.0)
	SpdHud.set_vkey_held(KEY_SPACE, true)
	for _k in range(18):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	hng.set_physics_process(false)
	var v2 := hng._vehicles[2]
	qa_cam.global_position = v2.global_position + Vector3(-14.2, 2.7, -10.5)
	qa_cam.look_at(v2.global_position + Vector3(0.0, 2.2, 0.5), Vector3.UP)
	qa_cam.make_current()
	var m2 := await _measure_fps(24)
	await _save_shot("02_patrailer_62t_brakedive.png")
	hng.set_physics_process(true)
	print("QA_SHOT_2 #03_BRAKEDIVE: wf=%.2f pitch=%.2fdeg strut=%.3fm | FPS=%.1f DC=%d VRAM=%.1fMB" % [
		hng._veh_weight_f[2], rad_to_deg(hng._veh_pitch[2]), hng._last_max_strut_travel_m, m2["fps"], m2["dc"], m2["vram"]
	])

	# === SHOT 3: #05 PATSIGNALER CURB ARTICULATION + WHITE REVERSE LAMPS + LIVE TRAFFIC SIGNAL ===
	hng.active_vehicle_idx = 4
	hng._vehicles[4].global_position = Vector3(21.2, 0.0, -162.0)
	hng._vehicles[4].rotation = Vector3.ZERO
	hng._reset_vehicle_suspension(-1)
	hng.lead_steer_rad = 0.0
	hng.lead_speed_mps = -8.0
	hng._veh_prev_speed = -8.0
	hng._veh_vel[4] = Vector3(0.0, 0.0, 8.0)
	SpdHud.set_vkey_held(KEY_S, true)
	for _k in range(20):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	hng.set_physics_process(false)
	var v5 := hng._vehicles[4]
	qa_cam.global_position = v5.global_position + Vector3(-10.5, 3.6, 12.2)
	qa_cam.look_at(v5.global_position + Vector3(0.0, 2.8, 0.0), Vector3.UP)
	qa_cam.make_current()
	var m3 := await _measure_fps(24)
	await _save_shot("03_patsignaler_curb_rev_signal.png")
	hng.set_physics_process(true)
	print("QA_SHOT_3 #05_CURB_REV: rev=%.2f bump=%.3fm | FPS=%.1f DC=%d VRAM=%.1fMB" % [
		hng._veh_rev_01[4], hng._last_road_bump_travel_m, m3["fps"], m3["dc"], m3["vram"]
	])

	# === SHOT 4: DRAMATIC NIGHT S.P.D. PATROL OVERDRIVE — ALL 5 VEHICLES RUBY PATOLAMPS + #04 FLOODLIGHTS + HEADLIGHTS ===
	if world.has_method("set_night_mode"):
		world.set_night_mode(true, true)
	hng.env_night_factor = 1.0
	hng.police_overdrive = true
	hng.alert_active = true
	hng.formation_detached = false
	for i in range(5):
		hng._vehicles[i].global_position = hng.get_deployed_formation_pos(i, Vector3(0.0, 0.0, -145.0), 0.0)
		hng._vehicles[i].rotation = Vector3.ZERO
		hng._veh_prev_pos[i] = hng._vehicles[i].global_position
	hng._reset_vehicle_suspension(-1)
	hng.set_squad_piloted(true, false, 0)
	hng.lead_speed_mps = 26.0
	hng._veh_prev_speed = 26.0
	for i in range(5):
		hng._veh_vel[i] = Vector3(0.0, 0.0, -26.0)
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_D, true)
	for _k in range(28):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	hng.set_physics_process(false)
	var c0 := hng._vehicles[0].global_position
	var fwd_c := -hng._vehicles[0].global_transform.basis.z
	var rgt_c := hng._vehicles[0].global_transform.basis.x
	qa_cam.global_position = c0 + fwd_c * 24.5 - rgt_c * 21.5 + Vector3(0.0, 12.8, 0.0)
	qa_cam.look_at(c0 - fwd_c * 10.5 + Vector3(0.0, 2.2, 0.0), Vector3.UP)
	qa_cam.make_current()
	var m4 := await _measure_fps(30)
	await _save_shot("04_5veh_night_patolamp_overdrive.png")
	print("QA_SHOT_4 NIGHT_5VEH: ruby_domes=%d | FPS=%.1f DC=%d VRAM=%.1fMB" % [hng._last_ruby_mats_collected, m4["fps"], m4["dc"], m4["vram"]])
	print("ALL_5VEH_DEEP_PHYSICS_VULKAN_QA_DONE!")
	quit(0)
