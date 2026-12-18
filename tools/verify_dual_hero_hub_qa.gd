extends SceneTree
## Deep Dual-Hero Hub & HUD Verification Suite (DekaRed #01 & DekaMaster #100) — Live Godot 4.8 Vulkan

var _gm: GameManager
var _f := 0
var _fails: Array[String] = []
var _fps_samples: Array[float] = []
var _steady_fps_samples: Array[float] = []
const OUT_DIR := "work/hub_audit_after"


func _chk(ok: bool, msg: String) -> void:
	if ok:
		print("  [PASS] %s" % msg)
	else:
		print("  [FAIL] %s" % msg)
		_fails.append(msg)


func _save_shot(fname: String) -> void:
	var im := root.get_texture().get_image()
	if im != null:
		var p := "%s/%s" % [OUT_DIR, fname]
		var err := im.save_png(p)
		_chk(err == OK, "Saved screenshot %s (err=%d, %dx%d)" % [p, err, im.get_width(), im.get_height()])
	else:
		_chk(false, "Failed to grab viewport image for %s" % fname)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	_gm = packed.instantiate() as GameManager
	root.add_child(_gm)


func _process(dt: float) -> bool:
	_f += 1
	if _f > 20 and dt > 0.0001:
		_fps_samples.append(1.0 / dt)
	if _f >= 180 and _f <= 220 and dt > 0.0001:
		_steady_fps_samples.append(1.0 / dt)

	# ── PHASE 1: Initial Launch Role Hub — DekaMaster #100 ──
	if _f == 20:
		print("\n=== DUAL-HERO HUB & HUD QA VERIFICATION (DEKARED #01 + DEKAMASTER #100) ===")
		_chk(_gm._role_hub_active and _gm._role_hub_initial, "Phase 1: Boots directly into Role-Selection Hub")
		_chk(_gm.active_hero_role == "dekamaster", "Phase 1: Initial selected hero is DekaMaster #100")
		_chk(_gm.player.showcase_mode and _gm.player._anim != null and _gm.player._anim.active, "Phase 1: Showcase preview mode keeps 3D skeleton animation LIVE")
		_chk(_gm.player.weapon_drawn, "Phase 1: Hero holds signature weapon drawn in Role Hub")
		_chk(_gm.hud._panel_role_hub.visible and not _gm.hud._gameplay_hud_root.visible, "Phase 1: Role Hub visible & gameplay HUD root cleanly hidden")
		_chk(not _gm.hud._role_hub_btn_back.visible, "Phase 1: Mid-game Back button hidden on initial launch")
		_chk(_gm.world._showcase_rim_light != null and _gm.world._showcase_rim_light.visible, "Phase 1: Studio showcase rim light active in Role Hub")
		# Exercise live showcase buttons on DekaMaster
		for act in ["weapon", "weapon", "skill", "judgement", "ultimate", "rollcall", "orbit_toggle", "orbit_toggle", "toggle_light"]:
			_gm._on_role_hub_action(act)
		# Restore Day lighting & crisp combat idle for clean screenshot
		while _gm.world.light_mode != 0:
			_gm._on_role_hub_action("toggle_light")
		_gm.player.trigger_showcase_action("idle")
		_gm._role_orbit_yaw = 0.0
		_gm._role_preview_yaw = 0.0

	if _f == 32:
		_save_shot("01_role_hub_dekamaster.png")
		# ── PHASE 2: Switch to DekaRed #01 inside Role Hub ──
		_gm._preview_hero_role("dekared")

	if _f == 38:
		_chk(_gm.active_hero_role == "dekared" and _gm.player.is_dekared(), "Phase 2: Switched cleanly to DekaRed #01 inside Role Hub")
		_chk(_gm.mecha.pilot_role == "dekared", "Phase 2: Mecha pilot_role synced to DekaRed #01")
		_chk(_gm.world._arena_beacon_lbl != null and _gm.world._arena_beacon_lbl.text.find("D-MAGNUM") >= 0, "Phase 2: Hub Arena 3D beacon updated for DekaRed D-Magnum")
		for act in ["weapon", "weapon", "skill", "judgement", "ultimate"]:
			_gm._on_role_hub_action(act)
		_gm.player.trigger_showcase_action("idle")
		_gm._role_orbit_yaw = 0.0
		_gm._role_preview_yaw = 0.0

	if _f == 50:
		_save_shot("02_role_hub_dekared.png")
		# ── PHASE 3: Quick-Deploy DekaRed #01 to Hub Plaza (Sandbox) + 3P Combat/HUD ──
		_gm._confirm_hero_deploy_configured("dekared", "hub_plaza", "sandbox")

	if _f == 58:
		_chk(not _gm._role_hub_active and not _gm.player.showcase_mode and _gm.player.is_active, "Phase 3: Quick-Deploy closed Role Hub & activated DekaRed gameplay")
		_chk(_gm.hud._gameplay_hud_root.visible and not _gm.hud._panel_role_hub.visible, "Phase 3: Gameplay HUD root restored after deploy")
		_chk(not _gm.dekaranger_robo.visible, "Phase 3: Ghost 45m Dekaranger Robo stays hidden when not combined")
		_chk(not _gm.world._showcase_rim_light.visible, "Phase 3: Studio rim light cleanly turned off after deploy")
		# Test all DekaRed Gun-Fu combat skills (no runtime errors!)
		_gm.player.weapon_drawn = true
		_gm.player.vega_gauge = 100.0
		_gm.player.trigger_primary_attack()
		_gm.player.trigger_iaido_blink_slash()
		_gm.player.state = DekaMasterController.ActionState.IDLE
		_gm.player.trigger_rising_vega_fang()
		_gm.player.state = DekaMasterController.ActionState.IDLE
		_gm.player.trigger_spinning_back_slash()
		_gm.player.state = DekaMasterController.ActionState.IDLE
		_gm.player.trigger_cross_x_execution()
		_gm.player.state = DekaMasterController.ActionState.IDLE
		_gm.player.trigger_whirlwind()
		_gm.player.state = DekaMasterController.ActionState.IDLE
		_gm.player.trigger_vega_impulse()
		_gm.player.state = DekaMasterController.ActionState.IDLE
		_gm.player.weapon_drawn = true
		_gm.player.global_position = Vector3(-1.5, 0.05, -26.5)
		_gm.player.rotation.y = deg_to_rad(14.0)
		_gm.player.cam_yaw = deg_to_rad(188.0)
		_gm.player.cam_pitch = deg_to_rad(12.0)
		_gm.player.cam_dist = 3.85
		_gm.player.set_first_person(false)
		_gm.player.qa_freeze_pose("sword_idle_combat", 0.20, true)
		_gm.hud.clear_voice_line()

	if _f == 70:
		var st_dr := _gm.player.get_hud_status()
		_chk(str(st_dr.get("hero_role", "")) == "dekared", "Phase 3: DekaRed HUD status reports dekared role")
		_chk(_gm.hud._lbl_title.text.find("DEKARED") >= 0, "Phase 3: HUD top-left title updated to DEKARED #01")
		_save_shot("03_dekared_3p_hud.png")

		# ── PHASE 4: DekaRed #01 1P Visor Mode (Freed-Instance + Dual Akimbo Fix!) ──
		_gm.player.qa_pose_locked = false
		_gm.player.weapon_drawn = true
		_gm.player.rotation.y = PI
		_gm.player.cam_yaw = PI
		_gm.player.cam_pitch = deg_to_rad(3.0)
		_gm.player.set_first_person(true)
		_gm.hud.clear_voice_line()

	if _f == 82:
		_chk(_gm.player.is_first_person, "Phase 4: DekaRed entered 1P Visor cleanly")
		_chk(is_instance_valid(_gm.player._fp_license_root), "Phase 4: DekaRed 1P SP License (#01) exists & valid (0 freed-instance crash!)")
		_chk(is_instance_valid(_gm.player._fp_arm_l) and _gm.player._fp_arm_l.visible, "Phase 4: DekaRed 1P Left Akimbo Arm visible")
		_chk(is_instance_valid(_gm.player._fp_magnum_l) and _gm.player._fp_magnum_l.visible, "Phase 4: DekaRed 1P D-Magnum 02 (Left) visible")
		_chk(is_instance_valid(_gm.player._fp_arm_r) and _gm.player._fp_arm_r.visible, "Phase 4: DekaRed 1P Right Akimbo Arm visible")
		_chk(is_instance_valid(_gm.player._fp_sword_root) and _gm.player._fp_sword_root.visible, "Phase 4: DekaRed 1P D-Magnum 01 (Right) visible")
		_save_shot("04_dekared_1p_hud.png")

		# Test 1P SP License Judgement on DekaRed
		_gm.player.trigger_judgement_time()

	if _f == 88:
		_chk(is_instance_valid(_gm.player._fp_license_root) and _gm.player._fp_license_root.visible, "Phase 4: DekaRed 1P Judgement flips SP License #01 into view cleanly")
		_gm.player.state = DekaMasterController.ActionState.IDLE
		_gm.player.set_first_person(false)
		_gm._judge_active = false
		_gm.hud.update_judgement_overlay(false, false, false, "")
		# ── PHASE 5: HUD Modals ([F4] Controls Help + [M] Tactical Map + No Stuck Modals) ──
		_gm._on_qa_action("toggle_controls_help")

	if _f == 96:
		_chk(_gm.hud.is_controls_help_open() and not _gm.hud._gameplay_hud_root.visible, "Phase 5: [F4] Controls Help opens cleanly & hides gameplay HUD")
		_chk(_gm.hud._help_active_role == "dekared", "Phase 5: [F4] Controls Help auto-selects DEKARED #01 tab")
		_save_shot("05_help_dekared.png")
		_gm._on_qa_action("toggle_controls_help")
		_chk(not _gm.hud.is_controls_help_open() and _gm.hud._gameplay_hud_root.visible, "Phase 5: Closing [F4] restores gameplay HUD cleanly")
		_gm._toggle_tactical_map()

	if _f == 104:
		_chk(_gm.hud.is_tactical_map_open() and not _gm.hud._gameplay_hud_root.visible, "Phase 5: [M] Tactical Map opens cleanly & hides gameplay HUD")
		_chk(_gm.hud.tactical_map._canvas.hero_role == "dekared", "Phase 5: Tactical Map marker synced to DekaRed #01")
		_save_shot("06_map_dekared.png")
		# Cross-modal stress: open Role Hub while Map is open, then cancel
		_gm._open_role_select_hub(false)

	if _f == 110:
		_chk(_gm._role_hub_active and _gm.hud._role_hub_btn_back.visible, "Phase 6: Mid-game [F9] Role Hub opens cleanly & shows [ESC] Back button")
		_chk(not _gm.hud.is_tactical_map_open(), "Phase 6: Opening Role Hub auto-closed Tactical Map")
		_gm._close_role_select_hub(false)

	if _f == 116:
		_chk(not _gm._role_hub_active and _gm.hud._gameplay_hud_root.visible, "Phase 6: Cancelling mid-game Role Hub cleanly restores gameplay HUD (0 stuck modals)")
		# Test Quick-Deploy to Mecha Robo 88.5m, then mid-game [F9] cancel restores Mecha pilot cleanly
		_gm._open_role_select_hub(false)
		_gm._confirm_hero_deploy_configured("dekared", "mecha_robo", "sandbox")

	if _f == 124:
		_chk(_gm.in_mecha and _gm.mecha.form == DekaBaseMechaController.Form.ROBO, "Phase 6: Quick-Deploy 'mecha_robo' enters DekaBase Robo 88.5m cleanly")
		_chk(_gm.mecha._pilot_speaker() == "DEKARED #01", "Phase 6: DekaBase Robo speaker synced to DEKARED #01")
		_gm._open_role_select_hub(false)
		_gm._close_role_select_hub(false)

	if _f == 130:
		_chk(_gm.in_mecha and not _gm.dekaranger_robo.visible, "Phase 6: Cancelling [F9] from Mecha restores Mecha pilot & keeps ghost 45m Robo hidden")
		# Now switch mid-game to DekaMaster #100 via Quick-Deploy 'arena' + 'peaceful'
		_gm._open_role_select_hub(false)
		_gm._confirm_hero_deploy_configured("dekamaster", "arena", "peaceful")

	if _f == 138:
		_chk(_gm.active_hero_role == "dekamaster" and not _gm.in_mecha, "Phase 7: Mid-game switch to DekaMaster #100 -> Arena succeeded")
		_chk(not _gm.monsters_enabled and not _gm.giant_boss_enabled, "Phase 7: Quick-Deploy 'peaceful' mode disabled monsters & giant boss")
		_chk(_gm.mecha._pilot_speaker() == "DEKAMASTER #100", "Phase 7: Mecha speaker synced back to DEKAMASTER #100")
		_chk(_gm.world._arena_beacon_lbl != null and _gm.world._arena_beacon_lbl.text.find("D-SWORD VEGA") >= 0, "Phase 7: Hub Arena 3D beacon switched back to D-Sword Vega #100")
		# Restore sandbox targets & capture DekaMaster #100 3P HUD at Hub Plaza
		_gm.set_monsters_enabled(true, false)
		_gm.set_giant_boss_enabled(true, true, false)
		_gm.player.global_position = Vector3(-1.5, 0.05, -26.5)
		_gm.player.rotation.y = deg_to_rad(14.0)
		_gm.player.cam_yaw = deg_to_rad(188.0)
		_gm.player.cam_pitch = deg_to_rad(12.0)
		_gm.player.cam_dist = 3.85
		_gm.player.weapon_drawn = true
		_gm.player.set_first_person(false)
		_gm.player.qa_freeze_pose("sword_idle_combat", 0.20, true)
		_gm.hud.clear_voice_line()

	if _f == 150:
		_save_shot("07_dekamaster_3p_hud.png")
		# Capture DekaMaster #100 1P Visor
		_gm.player.qa_pose_locked = false
		_gm.player.weapon_drawn = true
		_gm.player.rotation.y = PI
		_gm.player.cam_yaw = PI
		_gm.player.cam_pitch = deg_to_rad(3.0)
		_gm.player.set_first_person(true)
		_gm.hud.clear_voice_line()

	if _f == 162:
		_chk(_gm.player.is_first_person and is_instance_valid(_gm.player._fp_license_root) and is_instance_valid(_gm.player._fp_sword_root) and _gm.player._fp_sword_root.visible, "Phase 7: DekaMaster #100 1P Visor & D-Sword Vega valid and visible")
		_save_shot("08_dekamaster_1p_hud.png")

		# ── PHASE 8: Rapid Role-Switch Stress Test (6 cycles including 1P/3P + Judgement) ──
		for i in 6:
			var r := "dekared" if (i % 2 == 0) else "dekamaster"
			_gm._apply_hero_role(r)
			_gm.player.weapon_drawn = true
			_gm.player.set_first_person(i % 3 == 0)
			_gm.player.trigger_primary_attack()
			_gm.player.state = DekaMasterController.ActionState.IDLE
		_gm.player.set_first_person(false)

	if _f == 172:
		_chk(is_instance_valid(_gm.player._fp_license_root) and is_instance_valid(_gm.player._fp_sword_root), "Phase 8: 6-cycle rapid role switch + 1P/3P stress test left 0 dangling nodes")
		# Position cleanly in Hub Plaza for 40-frame steady-state FPS benchmark (0 PNG saves / 0 role reloads!)
		_gm.player.global_position = Vector3(-1.5, 0.05, -26.5)
		_gm.player.rotation.y = deg_to_rad(14.0)
		_gm.player.cam_yaw = deg_to_rad(188.0)
		_gm.player.cam_pitch = deg_to_rad(12.0)
		_gm.player.cam_dist = 3.85

	if _f == 222:
		var avg_fps := 0.0
		for v in _fps_samples:
			avg_fps += v
		if not _fps_samples.is_empty():
			avg_fps /= float(_fps_samples.size())
		var steady_fps := 0.0
		for v in _steady_fps_samples:
			steady_fps += v
		if not _steady_fps_samples.is_empty():
			steady_fps /= float(_steady_fps_samples.size())
		var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
		print("  [PERF] Steady FPS=%.1f (41f) | Overall Avg FPS=%.1f | DrawCalls=%d | VRAM=%.1f MB" % [steady_fps, avg_fps, int(dc), vram_mb])
		print("\n=== DUAL-HERO HUB QA SUMMARY: %d FAILURES ===" % _fails.size())
		if _fails.is_empty():
			print("ALL_DUAL_HERO_HUB_QA_PASSED!")
		quit(0 if _fails.is_empty() else 1)
		return true
	return false
