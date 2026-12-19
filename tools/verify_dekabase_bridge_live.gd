extends SceneTree

const OUT_DIR := "/home/buidi/Documents/dekabase_mecha/work/bridge_film_audit"

var _pass_cnt := 0
var _fail_cnt := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass_cnt += 1
		print("  [PASS] %s" % msg)
	else:
		_fail_cnt += 1
		printerr("  [FAIL] %s" % msg)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _save_shot(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + fname)
		print("  [SHOT] Saved %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _measure_ik_err_mm(bridge: UniversalWalkableBridge) -> Vector2:
	if bridge == null or bridge.pilot_skel == null or bridge.get("_ik_mod") == null:
		return Vector2(999.0, 999.0)
	if bridge.last_hand_err_r_mm <= 0.0 and bridge.last_hand_err_l_mm <= 0.0:
		return Vector2(999.0, 999.0)
	return Vector2(bridge.last_hand_err_r_mm, bridge.last_hand_err_l_mm)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_qa")


func _run_qa() -> void:
	print("=== DEKABASE BRIDGE F5 PASS 8 — LIVE VULKAN & FILM-EXACT QA ===")
	var main_scn: PackedScene = load("res://scenes/main_gameplay_sandbox.tscn")
	var main_inst := main_scn.instantiate()
	root.add_child(main_inst)
	await _wait_frames(18)

	var gm: Node = main_inst if main_inst.has_method("_confirm_hero_deploy") else main_inst.find_child("GameManager", true, false)
	if gm == null:
		for c in main_inst.get_children():
			if c.has_method("_confirm_hero_deploy"):
				gm = c
				break
	_check(gm != null, "GameManager found in main_gameplay_sandbox.tscn")
	if gm == null:
		quit(1)
		return

	# 1. Deploy DekaMaster #100 -> Sit in Bridge F5 -> DekaBase Robo 88.5m (instant)
	gm.call("_confirm_hero_deploy", "dekamaster")
	await _wait_frames(14)
	var mecha: DekaBaseMechaController = gm.get("mecha")
	_check(mecha != null and mecha.bridge != null, "DekaBaseMechaController & UniversalWalkableBridge ready")
	if mecha == null or mecha.bridge == null:
		quit(1)
		return
	var bridge: UniversalWalkableBridge = mecha.bridge
	var hud: SpdHud = gm.get("hud")

	gm.call("_sit_down_in_chair", false)
	var wait_t := 0
	while bool(gm.get("_transitioning")) and wait_t < 180:
		await process_frame
		wait_t += 1
	await _wait_frames(8)
	mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
	mecha.set_first_person(true)
	mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.HELM_EYE
	mecha.call("_apply_camera_mode")
	await _wait_frames(16)

	# 2. Verify Film Hardware & Transform Director Compatibility
	_check(bridge.cam_1p_helm != null and bridge.cam_1p_cmd != null and bridge.cam_toei_front != null, "All 3 Bridge cameras created (HELM_EYE, COMMAND_EP44, TOEI_FRONT_EP44)")
	_check(bridge.get("_dbds_vp") != null and bridge.get("_dbds_sh_mat") != null and bridge.get("_launch_stick_piv") != null and (bridge.get("_swp_btn_mats") as Array).size() == 3, "Transform Director Beat0 compatibility (Live 10Hz DBDS, Launch Lever, 3x SWP34 buttons)")
	_check((bridge.get("_swp_toggle_pivs") as Array).size() == 3, "3x Film ep49_110s angled chrome toggles present")
	_check(bridge.get("_red_toggle_piv") != null and bridge.get("_red_switch_node") != null, "Guarded Red-Alert [B] switch + chrome toggle arm present")
	_check(bridge.get("_ws_fx_mesh") != null and not (bridge.get("_ws_fx_mesh") as MeshInstance3D).visible, "Armored Bridge Windshield FX auto-hidden when idle (0.00ms GPU cost)")
	_check(bridge.get("_form2_desk_fascia") != null and (bridge.get("_form2_desk_fascia") as Node3D).visible, "Form 2 3D metallic S.P.D desk fascia + 26deg backlit side wings present & visible")
	_check(bridge.has_method("set_combat_focus_dark") and bridge.has_method("trigger_muzzle_flash"), "Ep.16/44 VOLCANIC_DARK combat focus & muzzle bounce flash API ready")

	# 3. Verify DekaMaster #100 4-Pass 2-Bone IK (<1.5 mm) — wait on fixed 60Hz physics_frame for 2.6s Pilot_Transform_Launch override to finish + 0.45s IK blend!
	var ov_w := 0
	while float(bridge.get("_pilot_override_t")) > 0.0 and ov_w < 360:
		await physics_frame
		ov_w += 1
	bridge.step_locomotion_rumble(0.016, 42.0, 58.0, 0.65, 0.0, false, false, false, 0.55, 2.0)
	await create_timer(0.45).timeout
	await _wait_frames(8)
	var dm_err := _measure_ik_err_mm(bridge)
	print("  [IK] DekaMaster #100 Hand Errors: R=%.2f mm, L=%.2f mm" % [dm_err.x, dm_err.y])
	_check(dm_err.x < 1.5 and dm_err.y < 1.5, "DekaMaster #100 4-Pass 2-Bone IK locked (<1.5 mm: R=%.2fmm L=%.2fmm)" % [dm_err.x, dm_err.y])

	# Test SWP34 button press animation
	bridge.press_swp_button(0)
	await _wait_frames(4)
	_check(float(bridge.get("_switch_reach_timer")) > 0.0, "SWP34 button press triggers mechanical depression + IK reach")
	await _wait_frames(22)

	# 4. Shot 01: 1P HELM_EYE (Unobstructed panoramic windshield + sleek live 10Hz D.B.D.S. desk monitor)
	bridge.set_red_light(false)
	mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.HELM_EYE
	mecha.call("_apply_camera_mode")
	await _wait_frames(12)
	_check(bridge.cam_1p_helm.current, "HELM_EYE camera active")
	await _save_shot("01_bridge_1p_helm.png")

	# 5. Shot 02: Cycle [C] -> COMMAND_EP44 (Over-shoulder)
	mecha.toggle_cockpit_subcam()
	await _wait_frames(10)
	_check(mecha.cockpit_cam_mode == DekaBaseMechaController.CockpitCam.COMMAND_EP44 and bridge.cam_1p_cmd.current, "[C] switches cleanly to COMMAND_EP44")
	await _save_shot("02_bridge_over_shoulder.png")

	# 6. Shot 03: Cycle [C] -> TOEI_FRONT_EP44 (Film Front Portrait vs rkyv_wide_135s.jpg!)
	mecha.toggle_cockpit_subcam()
	await _wait_frames(12)
	_check(mecha.cockpit_cam_mode == DekaBaseMechaController.CockpitCam.TOEI_FRONT_EP44 and bridge.cam_toei_front.current, "[C] switches cleanly to TOEI_FRONT_EP44")
	var ov: Object = hud.get("_overlay") if hud != null else null
	_check(ov != null and str(ov.get("mode_str")) == "NONE", "HUD crosshair auto-hidden in TOEI_FRONT_EP44 film portrait")
	await _save_shot("03_bridge_toei_front.png")

	# 6B. Shot 07: Ep.16/44 VOLCANIC_DARK Combat Focus + Fiery Muzzle Flash via REAL Knee Brace Beam (`ep16_19s.jpg` / `ep16_49s.jpg`)!
	mecha.trigger_robo_knee_laser()
	await _wait_frames(12)
	_check(bool(bridge.get("_combat_focus_dark")), "Ep.16/44 VOLCANIC_DARK combat focus auto-activates during real beam firing")
	await _save_shot("07_bridge_volcanic_dark.png")
	mecha.set("_knee_laser_timer", 0.0)
	mecha.set("_combat_anim_timer", 0.0)
	await _wait_frames(4)

	# 6C. Shot 08: Form 1A Crawler `crwl_10s.jpg` Live Triangular `D.B.D.S.` + 5-Ranger LEDs!
	mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
	mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.HELM_EYE
	mecha.call("_apply_camera_mode")
	await _wait_frames(12)
	_check(not (bridge.get("_form2_desk_fascia") as Node3D).visible, "Form 2 S.P.D fascia auto-hides cleanly in Form 1A Crawler")
	await _save_shot("08_bridge_crawler_dbds.png")
	mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
	mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.TOEI_FRONT_EP44
	mecha.call("_apply_camera_mode")
	await _wait_frames(8)

	# Verify 3rd [C] wraps cleanly back to HELM_EYE
	mecha.toggle_cockpit_subcam()
	await _wait_frames(6)
	_check(mecha.cockpit_cam_mode == DekaBaseMechaController.CockpitCam.HELM_EYE and bridge.cam_1p_helm.current, "[C] wraps cleanly back to HELM_EYE")

	# 7. Shot 04: Walkable Wide Bridge Interior (Matching rkyv_wide_183s.jpg vantage!)
	var wide_cam := Camera3D.new()
	wide_cam.name = "QA_WideBridgeCam"
	wide_cam.fov = 66.0
	wide_cam.position = Vector3(2.85, 2.08, -2.55)
	bridge.add_child(wide_cam)
	wide_cam.look_at(bridge.to_global(Vector3(-0.35, 1.32, 1.65)), Vector3.UP)
	bridge.set_pilot_head_hidden(false)
	wide_cam.current = true
	await _wait_frames(10)
	await _save_shot("04_bridge_walk_wide.png")
	# Detail #3 Macro Close-Up: SWP34 Switches + Red-Ball Lever + Octagonal Silver ...LICENSE/IN Cradle!
	wide_cam.fov = 42.0
	wide_cam.position = Vector3(0.0, 1.62, -0.62)
	wide_cam.look_at(bridge.to_global(Vector3(0.0, 1.02, -1.24)), Vector3.UP)
	await _wait_frames(8)
	await _save_shot("09_desk_macro_closeup.png")
	wide_cam.queue_free()

	# 8. Shot 05: Heavy Boss Combat Physics + Red Alert [B] + 28 Sparks + 10 Smoke + 24 Debris + 6 Arcs + Windshield FX!
	mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.HELM_EYE
	mecha.call("_apply_camera_mode")
	bridge.set_red_light(true)
	await _wait_frames(8)
	_check(bridge.red_light_on and float(bridge.get("_red_toggle_anim")) > 0.45, "[B] Red-Alert switch activates ruby beacons + flips chrome toggle arm")
	bridge.apply_bridge_impulse(Vector3(0.16, -0.52, 0.58), Vector3(18.0, 0.0, 14.0), true, 0.45, false)
	await _wait_frames(5)
	bridge.set("_qa_freeze_sparks", true)
	await _wait_frames(4)
	_check(bridge.active_spark_count >= 14, "Multi-body bouncing sparks erupted (%d active)" % bridge.active_spark_count)
	_check(bridge.active_smoke_count >= 4, "Volumetric console smoke plumes erupted (%d active)" % bridge.active_smoke_count)
	_check(bridge.active_debris_count >= 12, "Concussion cabin debris motes erupted (%d active)" % bridge.active_debris_count)
	_check(bridge.active_arc_count >= 3, "Short-circuit electric arcs crackling (%d active)" % bridge.active_arc_count)
	_check((bridge.get("_ws_fx_mesh") as MeshInstance3D).visible and float(bridge.get("_ws_crack")) > 0.10, "Armored Panoramic Windshield cracks + ripple active on hit")
	_check(float(bridge.get("_damage_glitch")) > 0.20, "CRT & D.B.D.S. RGB scanline damage glitch active (%.2f)" % float(bridge.get("_damage_glitch")))
	_check(bridge.last_seat_drop_mm >= 1.0, "Hydraulic seat compression reacted (%.2f mm)" % bridge.last_seat_drop_mm)
	await _save_shot("05_bridge_combat_physics.png")

	# 9. Test Guard Deflection (Cyan-gold shield sparks & kinetic ripple)
	bridge.set("_qa_freeze_sparks", false)
	bridge.apply_bridge_impulse(Vector3(0.0, -0.30, 0.40), Vector3(10.0, 0.0, 6.0), true, 0.0, true)
	await _wait_frames(4)
	var arc_col: Color = bridge.get("_ws_arc_col")
	_check(arc_col.b > 0.80 and float(bridge.get("_ws_ripple")) > 0.25, "Anubicium Shield Guard triggers cyan-gold kinetic deflection ripple")

	# 10. Switch Pilot to DekaRed #01 inside DekaBase Bridge -> Verify 4-Pass 2-Bone IK (<1.5 mm) + Shot 06!
	bridge.set_red_light(false)
	bridge.set("_switch_reach_timer", 0.0)
	bridge.set("_switch_reach_01", 0.0)
	bridge.set("_pilot_override_t", 0.0)
	bridge.set_pilot_role("dekared")
	mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.TOEI_FRONT_EP44
	mecha.call("_apply_camera_mode")
	await _wait_frames(30)
	var dr_err := _measure_ik_err_mm(bridge)
	print("  [IK] DekaRed #01 Hand Errors in DekaBase Bridge: R=%.2f mm, L=%.2f mm" % [dr_err.x, dr_err.y])
	_check(dr_err.x < 1.5 and dr_err.y < 1.5, "DekaRed #01 4-Pass 2-Bone IK locked in Bridge (<1.5 mm: R=%.2fmm L=%.2fmm)" % [dr_err.x, dr_err.y])
	await _save_shot("06_bridge_dekared_front.png")

	# 11. Steady-state FPS & Resource Check in 1P HELM_EYE (uncapped GPU throughput)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	bridge.set_pilot_role("dekamaster")
	mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.HELM_EYE
	mecha.call("_apply_camera_mode")
	await _wait_frames(30)
	var t0 := Time.get_ticks_usec()
	for _f in range(60):
		await process_frame
	var dt_s := float(Time.get_ticks_usec() - t0) / 1000000.0
	var avg_fps := 60.0 / maxf(0.001, dt_s)
	var draw_calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	print("  [PERF] Steady 1P HELM: %.1f FPS | %d DrawCalls | %.1f MB VRAM" % [avg_fps, int(draw_calls), vram_mb])
	_check(avg_fps >= 60.0, "Live Godot 4.8 Vulkan steady FPS >= 60 (%.1f FPS)" % avg_fps)

	print("=== BRIDGE PASS 8 QA SUMMARY: %d PASS | %d FAIL ===" % [_pass_cnt, _fail_cnt])
	quit(0 if _fail_cnt == 0 else 1)
