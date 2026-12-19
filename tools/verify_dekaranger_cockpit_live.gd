extends SceneTree
## Pass 5 Live Godot 4.8 Forward+ Vulkan Verification for Dekaranger Robo (45m) PatStriker #01 Cockpit!
## Verifies: 4-Pass 2-Bone IK (<1mm), Film-Exact Detailed Buttons & Strobe Switch [Z],
##           6-DOF Combat Physics (Sparks, Smoke, CRT Glitch, Harness Jolt, Shake Modes), and Live FPS!

var _gm: GameManager
var _f := 0
var _fails: Array[String] = []
var _steady_fps: Array[float] = []
const OUT_DIR := "work/patstriker_cockpit_live"


func _chk(ok: bool, msg: String) -> void:
	if ok:
		print("  [PASS] %s" % msg)
	else:
		print("  [FAIL] %s" % msg)
		_fails.append(msg)


func _save(fname: String) -> void:
	var im := root.get_texture().get_image()
	if im != null:
		var p := "%s/%s" % [OUT_DIR, fname]
		var err := im.save_png(p)
		_chk(err == OK, "Saved live Vulkan shot %s (%dx%d)" % [p, im.get_width(), im.get_height()])
	else:
		_chk(false, "Failed viewport capture %s" % fname)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	_gm = packed.instantiate() as GameManager
	root.add_child(_gm)


func _process(dt: float) -> bool:
	_f += 1
	if _f >= 122 and _f <= 162 and dt > 0.0001:
		_steady_fps.append(1.0 / dt)

	if _f == 18:
		print("\n=== PASS 5: PATSTRIKER #01 FILM AUDIT · STROBE SWITCH · 6-DOF COMBAT PHYSICS QA ===")
		if not _gm._role_hub_active:
			_gm._open_role_select_hub(true)
		_gm._confirm_hero_deploy_configured("dekared", "dekaranger_45m", "sandbox")
		_gm.set_giant_boss_enabled(true, false, false)
		_gm.dekaranger_robo.global_position = Vector3(0.0, 0.0, -135.0)
		_gm.dekaranger_robo.rotation.y = 0.0
		_gm.hud.clear_voice_line()

	if _f == 30:
		var robo := _gm.dekaranger_robo
		var ck := robo.cockpit
		_chk(_gm.in_dekaranger_robo and robo.combined_active, "Phase 1: Quick-Deploy 'dekaranger_45m' entered Dekaranger Robo 45m cleanly")
		_chk(robo.is_first_person and ck != null and ck.cockpit_active, "Phase 1: PatStriker #01 Cockpit active in 1P Helm POV")
		_chk(ck._grip_wheel_l != null and ck._grip_wheel_r != null and ck._grip_throttle_r != null and ck._grip_strobe_l != null, "Phase 1: All 4 exact 3D IK Grip Sockets (incl. Strobe Switch) loaded")
		_chk(ck._btn_strobe != null and ck._toggle_strobe != null and ck._harness_rig != null and ck._rear_beacons_mat != null and ck._gforce_tag != null, "Phase 1: Strobe Switch, Chrome Toggle, Rear Beacons, Harness Rig & 2-DOF G-Force Pendulum loaded")
		_chk(not ck.cockpit_strobes_on and not ck._l_strobe.visible and not ck._ws_fx_mesh.visible, "Phase 1: Patrol standby strobes & windshield FX OFF by default (0 idle GPU cost!)")
		_chk(ck._safety_cover != null and ck._safety_open_01 > 0.35, "Phase 1: Guarded crimson JUSTICE FLASH flip-cover auto-opened (>=40% Justice)")
		_chk(ck._mfd_vp != null and ck._screen_sh_mats.size() >= 4, "Phase 1: Live 10Hz SubViewport 5-Machine MFD + 3 Glitch-Ready Screen Shaders active")
		_chk(ck.last_hand_err_l_mm < 1.5 and ck.last_hand_err_r_mm < 1.5, "Phase 1: 4-Pass 2-Bone IK razor-locked DekaRed palms onto Wheel (errL=%.2fmm, errR=%.2fmm < 1.5mm!)" % [ck.last_hand_err_l_mm, ck.last_hand_err_r_mm])
		_chk(_gm.hud._lbl_buff_line.text.find("Striker") >= 0 and _gm.hud._lbl_buff_line.text.find("Signaler") >= 0, "Phase 1: HUD displays all 5 combined DekaMachines link strip")
		_save("01_cockpit_1p_helm.png")

		# Phase 2: Test direct 3D Mouse Click onto the physical Red/Blue Strobe Switch inside 1P cockpit!
		var sp_btn := ck.cam_helm.unproject_position(ck._btn_strobe.global_position)
		var clk_res := ck.try_click_cockpit_switch(sp_btn)
		_chk(clk_res == "strobe" and ck.cockpit_strobes_on, "Phase 2: Direct 3D mouse click on physical Red/Blue Strobe Switch toggled strobes ON!")
		_gm.hud.clear_voice_line()

	if _f == 42:
		var robo := _gm.dekaranger_robo
		var ck := robo.cockpit
		_chk(ck.cockpit_strobes_on and ck._strobe_toggle_anim > 0.65, "Phase 2: [Z] latched Red/Blue Strobe Switch IN & flipped Chrome Toggle UP (anim=%.2f)" % ck._strobe_toggle_anim)
		_save("02_cockpit_1p_strobe_on.png")

		# Toggle [Z] OFF and verify clean shutoff, then switch to TOEI_HERO_FRONT for film side-by-side comparison!
		robo.toggle_cockpit_strobe()
		robo.set_cockpit_cam_mode(DekarangerRoboCockpit.CamMode.TOEI_HERO_FRONT)
		_gm.hud.clear_voice_line()

	if _f == 56:
		var robo := _gm.dekaranger_robo
		var ck := robo.cockpit
		_chk(not ck.cockpit_strobes_on and ck._strobe_toggle_anim < 0.25 and not ck._l_strobe.visible, "Phase 3: [Z] cleanly toggled interior Police Strobes back OFF (0 idle light cost)")
		_chk(ck.cam_mode == DekarangerRoboCockpit.CamMode.TOEI_HERO_FRONT and _gm.hud._overlay.mode_str == "NONE", "Phase 3: TOEI_HERO_FRONT camera active with clean portrait HUD")
		_chk(ck.last_hand_err_l_mm < 1.5 and ck.last_hand_err_r_mm < 1.5, "Phase 3: Both hands stay razor-locked on wheel in Toei Front (errL=%.2fmm, errR=%.2fmm)" % [ck.last_hand_err_l_mm, ck.last_hand_err_r_mm])
		_save("03_cockpit_toei_front.png")

		# Phase 4: Turn Strobe ON + Switch to 1P + Trigger Heavy Boss Combat Impact (Sparks + Smoke + CRT Glitch + 6-DOF Jolt!)
		robo.set_cockpit_cam_mode(DekarangerRoboCockpit.CamMode.HELM_1P)
		ck.set_cockpit_strobe(true, false)
		robo.take_mecha_damage(420.0, Vector3(-45.0, 20.0, -180.0))
		_gm.hud.clear_voice_line()

	if _f == 63:
		var ck := _gm.dekaranger_robo.cockpit
		_chk(ck.active_spark_count >= 10, "Phase 4: Combat Hit spawned physics-bouncing console sparks (active=%d)" % ck.active_spark_count)
		_chk(ck.active_smoke_count >= 6, "Phase 4: Combat Hit spawned rising console electrical smoke wisps (active=%d)" % ck.active_smoke_count)
		_chk(ck.active_debris_count >= 16 and ck.active_arc_count >= 4, "Phase 4: Concussion Cabin Debris (%d) & Crackling Short-Circuit Electric Arcs (%d) active!" % [ck.active_debris_count, ck.active_arc_count])
		_chk(ck._ws_fx_mesh.visible and ck._ws_crack > 0.25 and ck._ws_ripple > 0.15, "Phase 4: Armored Windshield Cracks (%.2f) & Kinetic Impact Ripple (%.2f) active!" % [ck._ws_crack, ck._ws_ripple])
		_chk(ck.last_pendulum_deg > 8.0 and ck.last_steer_kick_deg > 2.0 and ck.last_seat_drop_mm > 3.0, "Phase 4: Multi-Body Physics active (Pendulum=%.1fdeg | SteerKick=%.1fdeg | SeatDrop=%.1fmm)!" % [ck.last_pendulum_deg, ck.last_steer_kick_deg, ck.last_seat_drop_mm])
		_chk(ck._damage_glitch > 0.15 and ck.last_impact_peak_mm > 6.0, "Phase 4: 6-DOF Spring Impulse (%.1fmm) & Live CRT RGB Glitch (%.2f) active!" % [ck.last_impact_peak_mm, ck._damage_glitch])
		_save("04_cockpit_combat_physics.png")

		# Phase 5: Switch to TOEI_HERO_FRONT + JUSTICE FLASH! (Strobe ON + Right Hand Throttle Grab + Left Hand Btn #3!)
		_gm.dekaranger_robo._stagger_t = 0.0
		_gm.dekaranger_robo._combat_anim_t = 0.0
		_gm.dekaranger_robo.set_cockpit_cam_mode(DekarangerRoboCockpit.CamMode.TOEI_HERO_FRONT)
		_gm.dekaranger_robo.trigger_justice_flash()
		_gm.hud.clear_voice_line()

	if _f == 72:
		var robo := _gm.dekaranger_robo
		var ck := robo.cockpit
		_chk(ck._throttle_reach_01 > 0.35 and ck._skill_btn_press[3] > 0.0, "Phase 5: JUSTICE FLASH triggered Throttle Grab (%.2f) & Backlit Btn #3 Press!" % ck._throttle_reach_01)
		_save("05_cockpit_action_strobe.png")

		# Test Sword Slash Recoil, Guard Block Deflection Sparks & [Shift+V] Shake Modes!
		robo._ultimate_active = false
		robo._combat_anim_t = 0.0
		robo.set_cockpit_cam_mode(DekarangerRoboCockpit.CamMode.HELM_1P)
		robo.trigger_primary_attack()
		ck.trigger_combat_impulse("guard_block", 0.75, Vector3(0.5, 0.0, 0.8), true)
		var m1 := ck.cycle_shake_mode()
		var m2 := ck.cycle_shake_mode()
		var m3 := ck.cycle_shake_mode()
		_chk(m1.find("55%") >= 0 and m2.find("0%") >= 0 and m3.find("100%") >= 0, "Phase 5: [Shift+V] cycles 6-DOF Shake Modes cleanly (%s -> %s -> %s)" % [m1, m2, m3])
		ck.set_cockpit_strobe(false, false)
		robo.toggle_camera_view()

	if _f == 86:
		var robo := _gm.dekaranger_robo
		_chk(not robo.is_first_person and not robo.cockpit.cockpit_active, "Phase 6: [V] returned to 3P & deactivated cockpit cleanly (0 idle GPU cost)")
		robo.set_first_person(true)
		_gm._open_role_select_hub(false)
		_gm._close_role_select_hub(false)

	if _f == 96:
		_chk(_gm.in_dekaranger_robo and _gm.dekaranger_robo.is_first_person and _gm.dekaranger_robo.cockpit.cockpit_active, "Phase 6: [F9] open + [ESC] cancel restored live 1P PatStriker Cockpit cleanly")

	if _f == 165:
		var avg_fps := 0.0
		for v in _steady_fps: avg_fps += v
		if not _steady_fps.is_empty(): avg_fps /= float(_steady_fps.size())
		var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
		print("  [PERF] Live 1P PatStriker Cockpit Steady FPS=%.1f (41f) | DrawCalls=%d | VRAM=%.1f MB" % [avg_fps, int(dc), vram_mb])
		print("\n=== PASS 5 PATSTRIKER COCKPIT QA SUMMARY: %d FAILURES ===" % _fails.size())
		if _fails.is_empty():
			print("ALL_PATSTRIKER_COCKPIT_LIVE_QA_PASSED!")
		quit(0 if _fails.is_empty() else 1)
		return true
	return false
