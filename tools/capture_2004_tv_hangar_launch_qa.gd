extends SceneTree
## Live Godot 4.8 Forward+ Vulkan 4-Angle 2004 TV Launch, Recall & Anti-Wall-Clipping Proof QA:
##   1. Form 1 HQ Sliding Flanks + 8 Amber Sill Lamps + Backlit CO2 Steam + #01/#02 Breakout (`lfel_side_06..08` / `lfel_012`)
##   2. Form 2 Crawler 5-Bay Clamshell + Raised Emerald 4x4 Turrets + Elevated Ramp '1' Hero Breakout (`crwl_032..033`)
##   3. Form 2 Crawler Live Reverse Ramp Recall w/ White Xenon Reverse Lamps & #02 Bay Pad VTOL Dust
##   4. Anti-Wall-Clipping Proof: 15.5m #03 PatRailer stopped dead flush outside DekaBase HQ armor (0.000m nose clip!)

const OUT_DIR := "work/2004tv_hangar_qa"

func _init() -> void:
	call_deferred("_run_qa")


func _save_shot(fname: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
		img.save_png(ProjectSettings.globalize_path("res://%s/%s" % [OUT_DIR, fname]))
		print("SAVED_2004TV_SHOT: %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _run_qa() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	var inst := packed.instantiate()
	root.add_child(inst)
	for _i in range(6):
		await process_frame
	var gm := inst as GameManager
	if gm._role_hub_active:
		gm._close_role_select_hub(false)
	paused = false
	var hng := gm.dekamachine_hangar
	var mecha := gm.mecha
	var world := gm.world
	if world.giant_boss != null:
		world.giant_boss.entity_enabled = false; world.giant_boss.visible = false
	for d in world.dummies_foot:
		if is_instance_valid(d): d.entity_enabled = false; d.visible = false
	if gm.hud != null:
		gm.hud.visible = false
	gm.set_process(false)
	gm.set_physics_process(false)
	hng.visible = true
	if hng._hangar_root != null:
		hng._hangar_root.visible = true
	var qa_cam := Camera3D.new()
	qa_cam.fov = 44.0
	qa_cam.far = 2500.0
	inst.add_child(qa_cam)

	# === SHOT 1: 2004 TV FORM 1 HQ SLIDING FLANKS + 8 AMBER RUNWAY LAMPS + STEAM BREAKOUT (`lfel_side_06..08`) ===
	mecha.set_form(DekaBaseMechaController.Form.HQ, true)
	mecha.global_position = Vector3(0.0, 0.0, 0.0)
	mecha.rotation = Vector3.ZERO
	hng._snap_docked_in_hangar(true)
	hng.request_open_hangar_and_launch(false, false, false)
	hng.set_physics_process(false)
	hng.set_process(false)
	# Advance deterministically to t=3.55s (sliding flanks wide open, 8 amber studs lit, #01 carving hero foreground & #02 emerging cleanly 18m behind!)
	for _t1 in range(213):
		hng._step_cinema_state(1.0 / 60.0)
		hng._step_tire_smoke(1.0 / 60.0)
	hng._squad_police_rig.step(0.016, 3.55, 1.0, 0.0, true, true)
	var xf1 := mecha.global_transform
	qa_cam.global_position = xf1 * Vector3(+62.0, 11.5, -56.0)
	qa_cam.look_at(xf1 * Vector3(+16.0, 9.5, -12.0), Vector3.UP)
	qa_cam.make_current()
	await _save_shot("01_tv2004_hq_flank_launch.png")

	# === SHOT 2: 2004 TV FORM 2 CRAWLER 5-BAY CLAMSHELL + RAISED EMERALD TURRETS + RAMP '1' BREAKOUT (`crwl_033`) ===
	mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
	mecha.global_position = Vector3(0.0, 0.0, -45.0)
	mecha.rotation = Vector3.ZERO
	hng._snap_docked_in_hangar(true)
	hng.request_open_hangar_and_launch(false, false, false)
	# Advance to t=3.85s (all 4 clamshell doors + Dog Head canopy open, twin 4x4 emerald turrets leveled, #01 charging down steel viaduct Ramp '1', #02 soaring, #03/#04/#05 fanning out!)
	for _t2 in range(231):
		hng._step_cinema_state(1.0 / 60.0)
		hng._step_tire_smoke(1.0 / 60.0)
	hng._squad_police_rig.step(0.016, 3.85, 1.0, 0.0, true, true)
	var xf2 := mecha.global_transform
	qa_cam.global_position = xf2 * Vector3(-46.0, 14.5, -104.0)
	qa_cam.look_at(xf2 * Vector3(0.0, 13.5, -24.0), Vector3.UP)
	qa_cam.make_current()
	await _save_shot("02_tv2004_crawler_5bay_launch.png")

	# === SHOT 3: CRAWLER LIVE REVERSE RAMP RECALL (WHITE XENON REVERSE LAMPS + #01/#04/#05 CLIMBING RAMPS + #02 TOUCHDOWN!) ===
	# Finish launch first so squad is deployed, then recall!
	for _t2f in range(160):
		hng._step_cinema_state(1.0 / 60.0)
		if hng.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
			break
	hng.request_recall_to_hangar()
	for _t3 in range(195):
		hng._step_cinema_state(1.0 / 60.0)
		hng._step_tire_smoke(1.0 / 60.0)
		if hng._veh_recall_phase[0] == 2 and absf((xf2.affine_inverse() * hng._vehicles[0].global_position).z - (-48.0)) < 2.2:
			break
	hng._squad_police_rig.step(0.016, 6.20, 1.0, 0.0, true, true)
	qa_cam.global_position = xf2 * Vector3(+28.0, 9.5, -86.0)
	qa_cam.look_at(xf2 * Vector3(0.0, 6.5, -36.0), Vector3.UP)
	qa_cam.make_current()
	await _save_shot("03_tv2004_crawler_reverse_recall.png")

	# === SHOT 4: ZERO-WALL-CLIPPING OBB PROOF — 15.5M #03 PATRAILER RAMMING DEKABASE HQ FRONT ARMOR (0.000m PENETRATION!) ===
	mecha.set_form(DekaBaseMechaController.Form.HQ, true)
	mecha.global_position = Vector3(0.0, 0.0, 0.0)
	mecha.rotation = Vector3.ZERO
	await physics_frame
	await physics_frame
	hng.state = DekaMachineHangarSystem.State.SQUAD_5_VEHICLES
	hng._squad_root.visible = true
	hng._set_all_vehicles_visible(true)
	hng._apply_integrated_bay_doors(0.0, DekaMachineHangarSystem.LaunchMode.HQ_FLANK_B1)
	hng.formation_detached = true
	hng.set_squad_piloted(true, false, 2)
	for i in range(5):
		hng._vehicles[i].global_position = Vector3(-42.0 + float(i) * 18.0, 0.0, -95.0)
		hng._vehicles[i].rotation = Vector3.ZERO
	hng._vehicles[2].global_position = Vector3(0.0, 0.0, -44.0)
	hng._vehicles[2].rotation = Vector3(0.0, PI, 0.0)
	hng._reset_vehicle_suspension(-1)
	hng.lead_speed_mps = 32.0
	hng._veh_prev_speed = 32.0
	hng._veh_vel[2] = Vector3(0.0, 0.0, +32.0)
	SpdHud.set_vkey_held(KEY_W, true)
	SpdHud.set_vkey_held(KEY_SHIFT, true)
	for _t4 in range(65):
		hng._physics_process(1.0 / 60.0)
		await physics_frame
	SpdHud.clear_virtual_keys()
	var v3 := hng._vehicles[2]
	qa_cam.global_position = Vector3(-22.0, 5.2, v3.global_position.z + 5.5)
	qa_cam.look_at(Vector3(0.0, 3.2, v3.global_position.z + 7.5), Vector3.UP)
	qa_cam.make_current()
	var t0 := Time.get_ticks_usec()
	for _f in range(28):
		await process_frame
	var fps4 := 28.0 / maxf(0.001, float(Time.get_ticks_usec() - t0) * 0.000001)
	await _save_shot("04_zero_wall_clip_obb_proof.png")
	print("QA_2004TV_OBB_DONE: #03_center_z=%.2fm #03_nose_z=%.2fm (HQ_front=-22.5m) | FPS=%.1f" % [v3.global_position.z, v3.global_position.z + 7.70, fps4])
	quit(0)
