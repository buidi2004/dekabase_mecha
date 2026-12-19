extends SceneTree
## Pass 10 Live Vulkan Verification for Independent Monster [F7] vs Giant Robot 75m [F8] Toggles!

var _gm: Node
var _f := 0
var _fails: Array[String] = []


func _chk(ok: bool, msg: String) -> void:
	if ok:
		print("  [PASS] %s" % msg)
	else:
		print("  [FAIL] %s" % msg)
		_fails.append(msg)


func _setup_arena_and_boss_view() -> void:
	# Wide tactical camera looking from Arena straight past Anaroids down Megalo Boulevard toward 75m Giant Boss!
	_gm._apply_mode(false, false, false)
	var p: DekaMasterController = _gm.player
	p.global_position = SpdHubWorld.ARENA_CENTER + Vector3(-1.5, 0.05, 5.2)
	p.rotation.y = 0.0
	p.cam_yaw = deg_to_rad(14.0)
	p.cam_pitch = deg_to_rad(-8.0)
	p.cam_dist = 4.6
	p.set_first_person(false)


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	_gm = packed.instantiate()
	root.add_child(_gm)


func _process(_dt: float) -> bool:
	_f += 1
	if _f == 18:
		print("\n=== PASS 10 LIVE GAMEPLAY TOGGLE AUDIT ([F7] QUÁI vs [F8] BOSS 75M) ===")
		if _gm._role_hub_active:
			_gm._close_role_select_hub(false)
		_setup_arena_and_boss_view()
		_gm.set_monsters_enabled(true, false)
		_gm.set_giant_boss_enabled(true, true, false)
		_gm.hud.clear_voice_line()

	if _f == 30:
		# State 1: BOTH ON
		var tgts: Array = _gm.player._get_all_combat_targets()
		_chk(tgts.size() == 4, "State 1 (BOTH ON): 4 active combat targets (3 Anaroids + 1 Giant Boss 75m)")
		_chk(_gm.world.giant_boss.visible and _gm.world.giant_boss.collision_layer == 4, "State 1: Giant Boss 75m visible & collidable")
		_chk(_gm.hud._dock_btn_monsters.text == "[F7] QUÁI" and _gm.hud._dock_btn_boss.text == "[F8] BOSS", "State 1: Top HUD pills show BOTH ON")
		var im1 := root.get_texture().get_image()
		if im1: im1.save_png("work/p10_state1_both_on.png")

		# State 2: QUÁI OFF [F7], BOSS 75M ON [F8]
		_gm._on_qa_action("toggle_monsters")

	if _f == 44:
		var tgts2: Array = _gm.player._get_all_combat_targets()
		_chk(not _gm.monsters_enabled and _gm.giant_boss_enabled, "State 2: monsters_enabled=false, giant_boss_enabled=true")
		_chk(tgts2.size() == 1 and tgts2[0] == _gm.world.giant_boss, "State 2: All 3 Anaroids culled/disabled (only Giant Boss remains targetable)")
		_chk(not _gm.world.dummies_foot[0].visible and _gm.world.dummies_foot[0].collision_layer == 0, "State 2: Arena Anaroids hidden & collision_layer=0")
		_chk(_gm.mecha._find_primary_boss() == _gm.world.giant_boss, "State 2: Mecha still locks Giant Boss 75m cleanly")
		_chk(_gm.hud._dock_btn_monsters.text == "[F7] Q:0", "State 2: Top HUD pill updated to [F7] Q:0")
		var im2 := root.get_texture().get_image()
		if im2: im2.save_png("work/p10_state2_no_monsters.png")

		# State 3: QUÁI ON [F7], BOSS 75M OFF [F8]
		_gm._on_qa_action("toggle_monsters")
		_gm._on_qa_action("toggle_giant_boss")

	if _f == 58:
		var tgts3: Array = _gm.player._get_all_combat_targets()
		_chk(_gm.monsters_enabled and not _gm.giant_boss_enabled, "State 3: monsters_enabled=true, giant_boss_enabled=false")
		_chk(tgts3.size() == 3, "State 3: Only 3 Anaroids active (Giant Boss 75m cleanly removed!)")
		_chk(not _gm.world.giant_boss.visible and _gm.world.giant_boss.collision_layer == 0, "State 3: Giant Boss 75m hidden & collision_layer=0")
		_chk(_gm.mecha._find_primary_boss() == null, "State 3: Mecha _find_primary_boss() returns null (0 phantom shots!)")
		_chk(not _gm.hud._panel_boss_bar.visible, "State 3: Top Giant Boss Health Bar cleanly hidden")
		_chk(_gm.hud._dock_btn_boss.text == "[F8] B:0", "State 3: Top HUD pill updated to [F8] B:0")
		var im3 := root.get_texture().get_image()
		if im3: im3.save_png("work/p10_state3_no_boss.png")

		# State 4: PEACEFUL MODE (BOTH OFF) + verify F3 enclosed room roundtrip does NOT accidentally re-show disabled enemies!
		_gm._on_qa_action("peaceful_mode")
		_gm.world.set_enclosed_f3_mode(true, true)
		_gm.world.set_enclosed_f3_mode(false, false)

	if _f == 72:
		var tgts4: Array = _gm.player._get_all_combat_targets()
		_chk(tgts4.is_empty(), "State 4 (PEACEFUL): 0 active targets after F3 roundtrip")
		_chk(not _gm.world.dummies_foot[0].visible and not _gm.world.giant_boss.visible, "State 4: Disabled Quái & Boss STAY hidden after leaving F3 DekaRoom!")
		var im4 := root.get_texture().get_image()
		if im4: im4.save_png("work/p10_state4_peaceful.png")

		# State 5: Verify [F2] smart toggle ON -> OFF + auto-enables monsters
		_gm._on_qa_action("mode_episode")
		var ep_on: bool = (_gm.ai_director.mode == AlienizerAiDirector.GameMode.EPISODE and _gm.monsters_enabled)
		_gm._on_qa_action("mode_episode")
		var ep_off: bool = (_gm.ai_director.mode == AlienizerAiDirector.GameMode.SANDBOX)
		_chk(ep_on and ep_off, "State 5: [F2] Episode Mode smart-toggles ON (auto-enables monsters) and cleanly toggles OFF back to Sandbox")

		print("\n=== PASS 10 SUMMARY: %d FAILURES ===" % _fails.size())
		if _fails.is_empty():
			print("ALL_PASS10_TOGGLE_TESTS_PASSED!")
		quit(0 if _fails.is_empty() else 1)
		return true
	return false
