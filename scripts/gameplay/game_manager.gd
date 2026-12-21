class_name GameManager
extends Node3D
## Master Coordinator for Unified DekaMaster (#100) + 5-Floor HQ + Universal Walkable Bridge (ALL 3 Forms) + 3-Form DekaBase Mecha & Boss AI!

var world: SpdHubWorld
var player: DekaMasterController
var mecha: DekaBaseMechaController
var dekaranger_robo: DekarangerRoboController
var dekamachine_hangar: DekaMachineHangarSystem
var hud: SpdHud
var sfx: SpdSfxEngine
var ai_director: AlienizerAiDirector
var settings_mgr: SpdSettingsManager = SpdSettingsManager.new()

var in_mecha := false
var in_dekaranger_robo := false
var in_5squad_drive := false
var in_patgyror_flight := false
var police_lights_overdrive := false
var in_bridge_walk := false
var _ai_pending_after_gattai := false
var _pending_split_1p_cockpit := false
var unmanned_ai_master_enabled := false
var mouse_captured := false
var monsters_enabled := true
var giant_boss_enabled := true
var _transitioning := false
var _was_inside_hq := false
var _boss_warning_text := ""

# Pre-Game S.P.D. Role-Selection Hub state (DekaMaster #100 / DekaRed #01 — both command full DekaBase HQ/Crawler/Robo!)
var active_hero_role := "dekamaster"
var _role_hub_active := false
var _role_hub_initial := false
var _role_preview_yaw := 0.0
var _role_orbit_yaw := 0.0
var _role_orbit_pitch := 0.06
var _role_orbit_dist := 3.45
var _role_auto_orbit := true
var _role_dragging := false
var _role_cam: Camera3D
var _role_saved_pos := Vector3.ZERO
var _role_saved_rot_y := PI
var _role_saved_in_mecha := false
var _role_saved_in_dekaranger := false
var _role_saved_in_5squad := false
var _role_saved_in_patgyror := false
var _role_saved_in_bridge := false
var _role_saved_form := 0
var _role_saved_weapon_drawn := false
var _role_saved_fp := false
var _role_saved_patstriker_1p := false
var _role_saved_hero_role := "dekamaster"
var _role_saved_mecha_fp := false
var _role_saved_dkr_fp := false
var _role_saved_active_veh_idx := 0
var _role_saved_boss_ai := false

# Toei JUDGEMENT TIME! Galactic Court O/X Roulette state
var _judge_active := false
var _judge_spinning := false
var _judge_timer := 0.0
var _judge_tick_cd := 0.0
var _judge_show_x := true
var _judge_hold_t := 0.0
var _judge_target: Node3D = null
var _radar_blips: Array[Dictionary] = []
var _radar_blip_accum := 1.0
var _near_trooper_cached := false
var _boss_dist_cached := -1.0
var _blip_boarding: Dictionary = {"pos": SpdHubWorld.BOARDING_PAD_POS, "color": Color(0.18, 0.88, 1.0), "radius": 4.5}
var _blip_terminal: Dictionary = {"pos": SpdHubWorld.TERMINAL_POS, "color": Color(1.0, 0.86, 0.24), "radius": 4.0}
var _blip_hangar: Dictionary = {"pos": DekaMachineHangarSystem.HANGAR_WORLD_POS, "color": Color(1.0, 0.84, 0.24), "radius": 5.0}
var _blip_dkr_robo: Dictionary = {"pos": Vector3.ZERO, "color": Color(1.0, 0.36, 0.24), "radius": 5.2}
var _blip_recall: Dictionary = {"pos": Vector3.ZERO, "color": Color(0.22, 1.0, 0.72), "radius": 5.5}
var _blip_boss: Dictionary = {"pos": Vector3.ZERO, "color": Color(1.0, 0.18, 0.18), "radius": 6.0}
var _blip_dyn_pool: Array[Dictionary] = []
var _boss_info_dict: Dictionary = {}
var _last_dummy_lbl_vis: int = -1
var _last_boss_lbl_vis: int = -1
var _last_ai_lbl_vis: int = -1
var _last_beacon_hide: int = -1
var _last_beacon_pos: Vector3 = Vector3(1e9, 1e9, 1e9)

# CLI automated QA verification support (`--shot=path.png --preset=... --frames=36`)
var _cli_shot_path := ""
var _cli_preset := ""
var _cli_frames := 30
var _cli_novsync := false
var _frame_count := 0
var _bench_t0_us := 0


func _ready() -> void:
	_parse_cli_args()

	sfx = SpdSfxEngine.new()
	sfx.name = "SpdSfxEngine"
	add_child(sfx)

	world = SpdHubWorld.new()
	world.name = "SpdHubWorld"
	add_child(world)

	mecha = DekaBaseMechaController.new()
	mecha.name = "DekaBaseMecha"
	mecha.position = SpdHubWorld.MECHA_PARK_POS
	mecha.sfx = sfx
	add_child(mecha)
	if mecha.hq_interior != null:
		mecha.hq_interior.sfx = sfx
	if mecha.bridge != null:
		mecha.bridge.sfx = sfx

	dekaranger_robo = DekarangerRoboController.new()
	dekaranger_robo.name = "DekarangerRobo45m"
	dekaranger_robo.sfx = sfx
	add_child(dekaranger_robo)

	dekamachine_hangar = DekaMachineHangarSystem.new()
	dekamachine_hangar.name = "DekaMachineHangarSystem"
	dekamachine_hangar.sfx = sfx
	dekamachine_hangar.mecha = mecha
	add_child(dekamachine_hangar)
	dekamachine_hangar.patstriker_cockpit = dekaranger_robo.cockpit
	dekamachine_hangar.patstriker_cockpit_home = dekaranger_robo

	player = DekaMasterController.new()
	player.name = "DekaMasterPlayer"
	player.position = SpdHubWorld.PLAYER_SPAWN_POS
	player.rotation.y = PI
	player.sfx = sfx
	add_child(player)
	player.cam_yaw = PI
	player.cam_pitch = deg_to_rad(13.5)

	ai_director = AlienizerAiDirector.new()
	ai_director.name = "AlienizerAiDirector"
	ai_director.player = player
	ai_director.sfx = sfx
	add_child(ai_director)

	hud = SpdHud.new()
	hud.name = "SpdHud"
	add_child(hud)

	# Connect gameplay signals (Combat 2.0, Judgement Time, 3-Form Transform, Alienizer AI, Boss Reactive AI, Bridge, QA)
	player.voice_line_triggered.connect(hud.show_voice_line)
	player.judgement_started.connect(_on_judgement_started)
	player.player_damaged.connect(func(_d: float, _hp: float) -> void:
		hud.flash_screen_feedback(Color(1.0, 0.14, 0.12), 0.34)
	)
	player.laser_deflected.connect(func(_o: Vector3, _dir: Vector3) -> void:
		hud.flash_screen_feedback(Color(0.24, 0.94, 1.0), 0.28)
		hud.trigger_hitmarker(true)
	)
	mecha.voice_line_triggered.connect(hud.show_voice_line)
	mecha.mecha_damage_taken.connect(_on_mecha_damaged)
	mecha.transform_ruby_flash.connect(hud.set_ruby_flash)
	mecha.transform_cinema_title.connect(hud.show_cinema_beat_title)
	mecha.transform_finished.connect(_on_transform_finished)
	mecha.ground_quake_impulse.connect(_on_mecha_ground_quake)
	if mecha.has_signal("cinema_beat_triggered"):
		mecha.connect("cinema_beat_triggered", _on_cinema_beat)
	dekaranger_robo.voice_line_triggered.connect(hud.show_voice_line)
	dekaranger_robo.mecha_damage_taken.connect(_on_mecha_damaged)
	dekaranger_robo.ground_quake_impulse.connect(_on_mecha_ground_quake)
	if dekaranger_robo.has_signal("cinema_beat_triggered"):
		dekaranger_robo.connect("cinema_beat_triggered", _on_cinema_beat)
	dekamachine_hangar.voice_line_triggered.connect(hud.show_voice_line)
	dekamachine_hangar.ground_quake_impulse.connect(_on_mecha_ground_quake)
	dekamachine_hangar.gattai_completed.connect(_on_dekamachine_gattai_completed)
	dekamachine_hangar.split_completed.connect(_on_dekamachine_split_completed)
	dekamachine_hangar.patgyror_flight_ready.connect(_on_patgyror_flight_ready)
	dekamachine_hangar.launch_completed.connect(_on_dekamachine_launch_completed)
	dekamachine_hangar.state_changed.connect(_on_dekamachine_state_changed)
	ai_director.voice_line_triggered.connect(hud.show_voice_line)
	ai_director.enemy_damaged.connect(_on_alienizer_damaged)
	ai_director.episode_phase2_triggered.connect(_on_episode_phase2)
	ai_director.mode_cleared.connect(_on_mode_cleared)
	hud.qa_action_requested.connect(_on_qa_action)
	hud.cinema_scrub_requested.connect(func(r: float): if mecha != null and mecha.is_film_transform_active(): mecha.scrub_film_transform_01(r))
	hud.map_teleport_requested.connect(_on_map_teleport)
	hud.day_night_toggle_requested.connect(_toggle_day_night)
	hud.role_preview_selected.connect(_preview_hero_role)
	hud.role_deploy_configured.connect(_confirm_hero_deploy_configured)
	hud.role_hub_action_requested.connect(_on_role_hub_action)
	hud.setting_changed.connect(_on_setting_changed)
	hud.settings_preset_requested.connect(_on_settings_preset_requested)
	hud.settings_reset_requested.connect(_on_settings_reset_requested)
	hud.mobile_camera_dragged.connect(_on_mobile_camera_dragged)
	hud.mobile_guard_changed.connect(_on_mobile_guard_changed)
	hud.mobile_pinch_zoomed.connect(_on_mobile_pinch_zoomed)
	for d in world.dummies_foot:
		d.damaged.connect(_on_dummy_damaged)
	if mecha != null and dekaranger_robo != null:
		mecha.ai_ally_robo = dekaranger_robo
		dekaranger_robo.ai_ally_mecha = mecha
	if world.giant_boss != null:
		world.giant_boss.target_mecha = mecha
		world.giant_boss.damaged.connect(_on_dummy_damaged)
		world.giant_boss.boss_attack_warning.connect(_on_boss_warning)
		world.giant_boss.boss_fired_plasma.connect(_on_boss_fired_plasma)
		world.giant_boss.boss_stomp_quake.connect(_on_boss_stomp_quake)
	_sync_city_mode_flags(world != null and world.is_neo_city_active())

	_apply_mode(false, false, false)
	settings_mgr.load_from_disk()
	_apply_all_user_settings(_cli_shot_path == "" and _cli_preset == "")
	# Pass 17 Zero-Visual-Loss GI Probe Cleanup + v1.5 Vulkan PSO Pipeline Pre-Warming (0 combat/hangar compilation hitches!)
	GlbLoaderUtil.disable_gi_recursive(self)
	var pso_mats := GlbLoaderUtil.collect_unique_shader_materials(self, 12)
	GlbLoaderUtil.prewarm_vulkan_pso(self, pso_mats)

	if _cli_preset != "":
		_apply_cli_preset(_cli_preset)
	else:
		_open_role_select_hub(true)


func _parse_cli_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() < 2:
			continue
		match kv[0]:
			"shot": _cli_shot_path = kv[1]
			"preset": _cli_preset = kv[1]
			"frames": _cli_frames = maxi(10, int(kv[1]))
			"novsync": _cli_novsync = (kv[1] == "1" or kv[1] == "true")
	if _cli_novsync:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _apply_cli_preset(preset: String) -> void:
	match preset:
		"foot3p", "hq_hub_front":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-1.5, 0.05, -26.5)
			player.rotation.y = PI; player.set_first_person(false)
			player.cam_yaw = deg_to_rad(178.0); player.cam_pitch = deg_to_rad(17.5); player.cam_dist = 4.9
		"hq_rear_gate":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = mecha.hq_interior.get_rear_hub_door_world_pos() + Vector3(0.0, 0.0, 3.2)
			player.rotation.y = 0.0; player.set_first_person(false)
			player.cam_yaw = 0.0; player.cam_pitch = deg_to_rad(-4.0); player.cam_dist = 4.4
			mecha.hq_interior.rear_door_open = 0.85
			hud.clear_voice_line()
		"hq_f1_lobby":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = mecha.hq_interior.get_f1_lobby_world_pos()
			player.rotation.y = PI; player.set_first_person(false)
			player.cam_yaw = deg_to_rad(174.0); player.cam_pitch = deg_to_rad(-6.0)
			hud.clear_voice_line()
		"hq_f3_elevator":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			mecha.hq_interior.snap_elevator_to_floor(2)
			player.global_position = mecha.hq_interior.get_elevator_world_pos(2)
			player.velocity = Vector3.ZERO
			player.rotation.y = 0.0; player.set_first_person(false)
			player.cam_yaw = deg_to_rad(-16.0); player.cam_pitch = deg_to_rad(-4.0)
			hud.clear_voice_line()
		"hq_f4_atrium":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = mecha.hq_interior.get_f4_atrium_world_pos()
			player.rotation.y = 0.0; player.set_first_person(false)
			player.cam_yaw = deg_to_rad(10.0); player.cam_pitch = deg_to_rad(-15.5)
			hud.clear_voice_line()
		"hq_f5_cockpit_walk":
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, true, true)
			mecha.bridge.manual_shutter_open = true; mecha.bridge.cockpit_door_open = 1.0
			player.global_position = mecha.bridge.get_chair_stand_world_pos()
			player.rotation.y = deg_to_rad(16.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(14.0); player.cam_pitch = deg_to_rad(-10.0)
			hud.clear_voice_line()

		# === 6 NEW V2 SPECIALIZED 3-FORM GAMEPLAY + UNIVERSAL BRIDGE QA PRESETS ===
		"v2_hq_aegis_shield":
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(true, false, true)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -165.0)
				world.giant_boss.force_telegraph_for_qa()
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(32.0); mecha.cam_pitch = deg_to_rad(-10.0); mecha.cam_3p_dist = 134.0
			mecha.trigger_form_special_q() # Ground-rimmed translucent Aegis Hex Dome!
			mecha.qa_spawn_hq_flak_showcase() # HDR cyan flak tracers + twin shoulder muzzle glints + airbursts!
			hud.clear_voice_line()
		"v2_crawler_emerald_barrage":
			mecha.global_position = Vector3(0.0, 0.0, -95.0)
			mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -218.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 11.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(46.0); mecha.cam_pitch = deg_to_rad(-11.0); mecha.cam_3p_dist = 122.0
			mecha.volcanic_charge = 100.0
			mecha.velocity = Vector3(0.0, 0.0, -42.0) # Show live high-speed 150km/h Turbo velocity!
			mecha._qa_hold_shift = true # Show Crawler Turbo Flames!
			mecha._turbo_active = true
			mecha.qa_spawn_crawler_barrage_showcase() # Glowing 4x4 turrets + 16-barrel lasers + 8 curving smoke-trailed missiles!
			hud.clear_voice_line()
		"v2_crawler_bridge_walk":
			# DekaMaster stands up from Captain Chair INSIDE Crawler Bridge at 39.5m out on the 1.2km avenue!
			mecha.global_position = Vector3(0.0, 0.0, -135.0)
			mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			mecha.auto_turret_enabled = true
			_apply_mode(false, true, false)
			player.global_position = mecha.bridge.get_chair_stand_world_pos()
			player.rotation.y = deg_to_rad(10.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(10.0); player.cam_pitch = deg_to_rad(-9.0)
			hud.clear_voice_line()
		"v2_robo_bridge_walk":
			# DekaMaster stands up from Captain Chair INSIDE 88.5m Robo Bridge at 75.5m holding D-Sword Vega in crisp 90-deg Hero Guard!
			mecha.global_position = Vector3(0.0, 0.0, -155.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			mecha.auto_turret_enabled = true
			_apply_mode(false, true, false)
			player.global_position = mecha.bridge.get_chair_stand_world_pos()
			player.rotation.y = deg_to_rad(10.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(10.0); player.cam_pitch = deg_to_rad(-7.5)
			player.set_drawn_sword_guard_pose()
			hud.clear_voice_line()
		"v2_robo_finger_guard":
			# Pass 9: Curved 34m Spherical-Cap Forearm Hex Aegis Shield + 10 Bezier-Curved Smoke-Trailed Finger Missiles vs 82m Dragon Boss!
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -210.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 12.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha._qa_hold_shift = true
			mecha.set_guard_held(true)
			_qa_lock_robo_pose("AN_DekaBase_Guard_Impact", 0.44)
			mecha._launch_homing_salvo(10, 85.0, "FINGER MISSILE BARRAGE!", 64.0, 26.0, true)
			_spawn_qa_camera(Vector3(78.0, 48.0, -154.0), Vector3(0.0, 46.0, -148.0), 60.0)
			hud.clear_voice_line()
		"v2_ground_airdrop":
			# DekaMaster Air-Dropped onto open street holding D-Sword Vega in 90-deg Guard right next to Recall Beacon & towering 88.5m Robo!
			mecha.global_position = Vector3(0.0, 0.0, -120.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			mecha.auto_turret_enabled = true
			_apply_mode(false, false, false)
			mecha.set_recall_beacon_visible(true)
			player.global_position = mecha.get_airdrop_ground_world_pos() + Vector3(-5.0, 0.0, -3.5)
			player.rotation.y = deg_to_rad(-124.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(-124.0); player.cam_pitch = deg_to_rad(17.5); player.cam_dist = 4.9
			player.set_drawn_sword_guard_pose()
			hud.clear_voice_line()

		"mecha3p_volcanic":
			mecha.global_position = Vector3(0.0, 0.0, -110.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(52.0); mecha.cam_pitch = deg_to_rad(-10.0); mecha.cam_3p_dist = 158.0
			mecha.volcanic_charge = 100.0
			mecha.trigger_volcanic_buster()
			mecha._volcanic_timer = 1.55
			_qa_lock_robo_pose("AN_DekaBase_VolcanicBuster", 1.38)
			hud.clear_voice_line()
		"hub_robo_knee_laser":
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -208.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 11.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha.trigger_robo_knee_laser()
			mecha._knee_laser_timer = 1.15
			_qa_lock_robo_pose("AN_DekaBase_KneeLaser", 0.65)
			_spawn_qa_camera(Vector3(80.0, 38.0, -154.0), Vector3(0.0, 34.0, -152.0), 62.0)
			hud.clear_voice_line()
		"hub_robo_eye_laser":
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -208.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 11.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha.trigger_robo_eye_laser()
			mecha._eye_laser_timer = 0.98
			_qa_lock_robo_pose("AN_DekaBase_Idle_Scan", 0.10)
			_spawn_qa_camera(Vector3(78.0, 62.0, -154.0), Vector3(0.0, 58.0, -152.0), 60.0)
			hud.clear_voice_line()

		# === 7 MEGALO CITY FILM-ACCURATE MAP & TACTICAL MAP QA PRESETS ===
		"map_tv_establish":
			# Exact 2004 Toei tv_tokuonna_dekabase.jpg establishing angle: low-angle promenade + viaduct fence + 7m lamps + BOTH left & right Tokyo towers!
			_apply_mode(false, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_spawn_qa_camera(Vector3(-76.0, 6.4, -76.0), Vector3(4.0, 30.0, 26.0), 38.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)
		"map_crwl_tjunction":
			# Exact crwl_033.jpg T-junction approach view: white Japanese lane lines, brick planters, lush botanical trees, cars, skyline & DekaBase HQ!
			_apply_mode(false, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_spawn_qa_camera(Vector3(-5.0, 12.0, -126.0), Vector3(0.0, 20.0, 22.0), 46.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)
		"map_aerial_city":
			# High panoramic Tokyo/Odaiba Megalo City aerial view showing HQ, Boulevard, 380+ Towers, Shuto Viaduct, Harbor, Cargo Ships & Rainbow Bridge!
			_apply_mode(false, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_spawn_qa_camera(Vector3(-255.0, 185.0, -335.0), Vector3(65.0, 12.0, -15.0), 52.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)
		"map_street_scale":
			# Human 1.85m DekaMaster standing right on Frontage Arterial curb beside 4.5m S.P.D. Patrol Car, S.P.D. Van, 9.6m Streetlamp, Guardrail & 68m HQ!
			_apply_mode(false, false, true)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-21.0, 0.05, -43.5)
			player.rotation.y = deg_to_rad(-148.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(-152.0); player.cam_pitch = deg_to_rad(5.5); player.cam_dist = 7.2
			hud.clear_voice_line()
		"map_night_alert":
			# Dramatic Tokyo Bay Night Alert (ep49/e_002.jpg + q_spd_base_04.jpg): lit skyscrapers, HQ crimson sirens, searchlights, sodium street pools & Rainbow Bridge!
			_apply_mode(false, false, true)
			world.set_night_mode(true, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_spawn_qa_camera(Vector3(-84.0, 22.0, -96.0), Vector3(6.0, 30.0, 24.0), 46.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)
		"map_harbor_bridge":
			# Coastal Megalo Bay view across East Container Harbor, outward-pointing cranes, moored cargo ships, ribbed warehouses, deep blue bay & Rainbow Bridge!
			_apply_mode(false, false, true)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_spawn_qa_camera(Vector3(195.0, 62.0, -195.0), Vector3(450.0, 20.0, 95.0), 50.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)
		"map_tactical_ui":
			# Full-Screen Interactive [M] S.P.D. Megalo City Tactical Map open cleanly over gameplay!
			_apply_mode(false, false, true)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			hud.set_tactical_map_open(true)
			hud.clear_voice_line()
		"map_sunset_golden":
			# Iconic Tokusatsu Golden-Hour Sunset (100% unobstructed!) over DekaBase HQ, Sculpted Hills, Molten-Gold Megalo Bay & Rainbow Bridge!
			_apply_mode(false, false, true)
			world.set_light_mode(SpdHubWorld.LightMode.SUNSET, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_spawn_qa_camera(Vector3(-44.0, 32.0, -108.0), Vector3(88.0, 16.0, 52.0), 54.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)
		"map_terrain_detail":
			# Hero closeup showing Sculpted Uneven Park Hill, Japanese Stone Retaining Wall, Access Stairs, Exposed Boulders, Lush Shrubs, Bus Shelter, Vending Machines, Pedestrian Fence & Overpass!
			_apply_mode(false, false, true)
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_spawn_qa_camera(Vector3(-54.0, 6.2, -57.0), Vector3(-84.0, 3.8, -26.0), 52.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)

		# === 6 NEW V3 FILM EXPANSION QA PRESETS (HQ-Door Spawn + 3-Form Transform + Judgement + Vega Impulse + 1v100 + Deflect + Episode Clear!) ===
		"v3_spawn_transform":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_pose("Anim_Crawler_To_Robo", 0.48)
			player.global_position = Vector3(-7.63, 0.05, -42.0)
			player.rotation.y = deg_to_rad(152.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(172.0); player.cam_pitch = deg_to_rad(27.0); player.cam_dist = 6.2
			player.qa_freeze_pose("sword_flourish", 2.15, true)
			hud.show_voice_line("DEKABASE SYSTEM", "CHUYỂN DẠNG CƠ KHÍ: CĂN CỨ HQ -> CRAWLER -> SIÊU ROBOT DEKABASE ROBO!!", 9.0)
		"v3_judgement_time":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-6.0, 0.05, -24.0)
			player.rotation.y = deg_to_rad(-24.0); player.set_first_person(false)
			var cap := ai_director.spawn_qa_showcase(player.global_position, "captain_duel")
			if cap != null:
				cap.set_judged_guilty(true)
				cap.set_physics_process(false)
			player.qa_freeze_pose("judgement_time", 1.45, false)
			if player._license_aura != null:
				player._license_aura.visible = true
			_judge_active = false
			_spawn_qa_camera(player.global_position + Vector3(-2.55, 1.54, -0.55), player.global_position + Vector3(0.85, 1.34, -2.25), 54.0)
			hud.update_judgement_overlay(true, false, true, "X  DELETION APPROVED!!  (PHÊ CHUẨN XÓA SỔ · 2× DMG · [X] VEGA IMPULSE!)")
			hud.clear_voice_line()
		"v3_vega_impulse":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-4.0, 0.05, -22.0)
			player.rotation.y = 0.0; player.set_first_person(false)
			var cap_v := ai_director.spawn_qa_showcase(player.global_position, "vega_line")
			for u in ai_director._active_units:
				if is_instance_valid(u): u.set_physics_process(false)
			if cap_v != null: cap_v.set_judged_guilty(true)
			player.vega_gauge = 100.0
			player.qa_freeze_pose("vega_impulse", 1.32, true)
			player._fire_vega_impulse_wave(true)
			player.cam_yaw = deg_to_rad(28.0); player.cam_pitch = deg_to_rad(-14.0); player.cam_dist = 5.4
			hud.show_voice_line("DEKAMASTER #100", "NHẤT ĐAO TẤT SÁT — VEGA IMPULSE!!", 9.0)
		"v3_hyakunin_100":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(0.0, 0.05, -26.0)
			player.rotation.y = deg_to_rad(-28.0); player.set_first_person(false)
			ai_director.spawn_qa_showcase(player.global_position, "hyakunin")
			var sp_idx := 0
			for u in ai_director._active_units:
				if is_instance_valid(u):
					u.set_physics_process(false)
					if sp_idx < 4 and u.global_position.distance_to(player.global_position) < 8.5:
						player._spawn_spark_burst(u.global_position + Vector3(0.0, 1.18, 0.0), Color(1.0, 0.86, 0.24) if sp_idx % 2 == 0 else Color(0.28, 0.94, 1.0), 1.38, true)
						sp_idx += 1
			player.qa_freeze_pose("whirlwind", 0.34, true)
			player._spawn_ring_vfx(player.global_position + Vector3(0.0, 1.15, 0.0), Color(0.20, 0.92, 1.0), 4.5, 4.0, true)
			player.cam_yaw = deg_to_rad(24.0); player.cam_pitch = deg_to_rad(-22.0); player.cam_dist = 6.2
			hud.clear_voice_line()
		"v3_deflect_captain":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-4.0, 0.05, -24.0)
			player.rotation.y = deg_to_rad(-18.0); player.set_first_person(false)
			var cap2 := ai_director.spawn_qa_showcase(player.global_position, "captain_duel")
			for u in ai_director._active_units:
				if is_instance_valid(u): u.set_physics_process(false)
			player.lock_target = cap2
			player.deflected_count = 3
			player.qa_freeze_pose("guard_parry", 0.48, true)
			var blade_pt := player.global_position + Vector3(0.18, 1.24, -0.72)
			player._spawn_spark_burst(blade_pt, Color(1.0, 0.88, 0.22), 1.35, true)
			# Distinct V-angle incoming crimson laser vs deflected cyan optical bolt off D-Sword Vega!
			ai_director.spawn_qa_static_laser(player.global_position + Vector3(6.2, 1.32, -9.2), blade_pt, false)
			ai_director.spawn_qa_static_laser(blade_pt, player.global_position + Vector3(0.6, 2.05, -8.4), true)
			player.cam_yaw = deg_to_rad(-24.0); player.cam_pitch = deg_to_rad(-9.0); player.cam_dist = 4.3
			hud.show_voice_line("PHẢN ĐẠN D-SWORD VEGA!", "BẬT NGƯỢC TIA LAZE BATSUROID! (+18%% Vega Gauge · Tổng phản đạn: %d)" % player.deflected_count, 9.0)
		"dm_slash_arc":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-4.0, 0.05, -24.0)
			player.rotation.y = 0.0; player.set_first_person(false)
			var cap_sx := ai_director.spawn_qa_showcase(player.global_position, "captain_duel")
			for u in ai_director._active_units:
				if is_instance_valid(u): u.set_physics_process(false)
			if cap_sx != null:
				cap_sx.global_position = player.global_position + Vector3(0.15, 0.0, -2.55)
				cap_sx.look_at(player.global_position, Vector3.UP)
				cap_sx.set_judged_guilty(true)
			player.lock_target = cap_sx
			player.vega_gauge = 85.0
			player.qa_freeze_pose("cross_x_exec", 0.78, true)
			player.qa_show_cross_x_vfx()
			player._spawn_spark_burst(player.global_position + Vector3(0.08, 1.28, -2.18), Color(1.0, 0.88, 0.26), 1.40, true)
			player.cam_yaw = deg_to_rad(-34.0); player.cam_pitch = deg_to_rad(-11.0); player.cam_dist = 4.2
			hud.show_voice_line("DEKAMASTER #100", "THẬP TỰ PHÁN QUYẾT — CROSS-X EXECUTION!!", 9.0)
		"dm_helm_dash":
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-2.0, 0.05, -25.0)
			player.rotation.y = deg_to_rad(-18.0); player.set_first_person(false)
			ai_director.spawn_qa_showcase(player.global_position, "hyakunin")
			for u in ai_director._active_units:
				if is_instance_valid(u): u.set_physics_process(false)
			player.vega_gauge = 68.0
			player.qa_freeze_pose("air_helmbreaker", 0.85, true)
			player._fire_helm_breaker_slam(true)
			player._spawn_phantom_afterimage(0.65, true)
			player._spawn_phantom_afterimage(1.35, true)
			player._spawn_phantom_afterimage(2.05, true)
			player.cam_yaw = deg_to_rad(-34.0); player.cam_pitch = deg_to_rad(-18.0); player.cam_dist = 5.4
			hud.show_voice_line("DEKAMASTER #100", "AIR HELM BREAKER + PHANTOM SHUNPO DASH!!", 9.0)
		"v3_episode_clear":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			player.global_position = Vector3(-9.5, 0.05, -52.0)
			player.rotation.y = deg_to_rad(158.0); player.set_first_person(false)
			player.qa_freeze_pose("victory_sheath", 0.25, true)
			player.cam_yaw = deg_to_rad(174.0); player.cam_pitch = deg_to_rad(25.0); player.cam_dist = 5.4
			hud.max_combo_session = 42
			hud.show_episode_clear("TẬP PHIM DEKARANGER · CHIẾN THẮNG 2 PHA!", "S", 148.0, 8, 6)
			hud.clear_voice_line()

		# === 6 NEW V4 FILM-ACCURATE 3-FORM TRANSFORMATION QA PRESETS (`dekabase_transform.glb` + Cockpit Cut-In!) ===
		"v4_tf_beat0_cockpit":
			_apply_mode(true, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_beat0_cockpit")
			hud.show_voice_line("CHỈ HUY DOGGIE KRUGER", "SUPER MAGNETIC KÍCH HOẠT! CẮM MASTER LICENSE — CHOUKYODAI KIDOU!! DEKABASE ROBO!!", 9.0)
		"v4_tf_hq_descent":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_hq_descent")
			hud.show_voice_line("DEKABASE SYSTEM", "NHỊP 2–3 HQ -> CRAWLER: XÌ HƠI NGANG HÔNG · HẠ THÂN TRÊN -24M TRÊN TAY ĐÒN CHÉO!", 9.0)
		"v4_tf_crawler_turrets":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_crawler_turrets")
			hud.show_voice_line("DEKABASE CRAWLER", "NHỊP 5–6: XÍCH TRƯỚC ĐẬP MẶT ĐƯỜNG + NÂNG PHÁO LỤC BẢO 4×4 (+70°) — PHÁO ĐÀI 81,8M!", 9.0)
		"v4_tf_forearm_swing":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_forearm_swing")
			hud.show_voice_line("DEKABASE SYSTEM", "NHỊP 1 CRAWLER -> ROBO (uvfa_008): VUNG CẲNG TAY + BÁNH CÒI ĐỎ +135° LẮP HỐC VAI!", 9.0)
		"v4_tf_robo_standup_visor":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_robo_standup_visor")
			hud.show_voice_line("DEKABASE SYSTEM", "NHỊP 3–5 (uvfa_019–025): ĐỨNG DẬY 90° · CỬA BƯỚM NGỰC VÀNG 180° · XOAY MŨ 180° KÍNH ĐỎ RUBY!", 9.0)
		"v4_tf_hero_tiltup":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_hero_tiltup")
			hud.show_voice_line("DEKABASE ROBO 88.5M", "ALL IS SETTLED. ALL SET UP!! — CÚ LIA ANH HÙNG 88,5M (uvfa_028–030)!", 9.0)
		"v5_cinema_wing_slam":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_cinema_wing_slam")
			hud.set_cinema_mode(true, "Góc Đạo Diễn Toei", "1× Chuẩn Phim", false, 0.42)
			hud.show_cinema_beat_title("DEKABASE CRAWLER · IMPACT!", "ĐẬP 2 XÍCH TRƯỚC 12.600 TẤN & SÓNG ĐỊA CHẤN MẶT ĐƯỜNG", Color(1.0, 0.80, 0.24))
			hud.show_voice_line("DEKABASE SYSTEM", "RẦM!! 2 CỤM XÍCH VAI TRƯỚC ĐẬP XUỐNG ĐẠI LỘ — BỤI ĐƯỜNG PHỐ BÙNG LÊN!", 9.0)
		"v5_cinema_mid_blackout":
			_apply_mode(true, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_cinema_mid_blackout")
			hud.set_cinema_mode(true, "Góc Đạo Diễn Toei", "0.5× Slow-Mo Phim", false, 0.68)
			hud.show_cinema_beat_title("POWER REROUTING · CHEST LOCK", "TÁI PHÂN BỔ NĂNG LƯỢNG · MỞ CỬA BƯỚM NGỰC VÀNG 180°", Color(0.32, 0.90, 1.0))
			hud.show_voice_line("BUỒNG LÁI CHỈ HUY", "uvfa_022: TẮT ĐÈN TÁI PHÂN BỔ NĂNG LƯỢNG BUỒNG LÁI — ĐỨNG DẬY 90°!", 9.0)
		"v5_cinema_head_imax":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_cinema_head_imax")
			hud.set_cinema_mode(true, "Xoay 360°", "0.5× Slow-Mo", true, 0.88, "SHOT C7 · uvfa_025 | F196/210 · 30FPS")
			hud.show_cinema_beat_title("HEAD LOCK · RUBY VISOR ONLINE!", "XOAY ĐẦU CHÓ 180° · HÁ HÀM BẠC · BẬT SÁNG KÍNH MẮT ĐỎ RUBY!", Color(1.0, 0.24, 0.22))
			hud.show_voice_line("DEKABASE ROBO 88.5M", "uvfa_025–026: CẬN CẢNH IMAX — KÍNH MẮT ĐỎ RUBY CRIMSON BÙNG SÁNG!", 9.0)
		"v6_p6_siren_wheel":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_p6_siren_wheel")
			hud.set_cinema_mode(true, "Đạo Diễn Toei", "1× Chuẩn Phim", false, 0.08, "SHOT B1 · crwl_008 | F012/180 · 30FPS")
			hud.show_cinema_beat_title("D.B.D.S.  ·  HQ ➔ CRAWLER", "BÁNH CÒI ĐỎ 8 CHẤU QUAY · 3 ĐÈN STROBE NỘI ĐỎ KHỞI ĐỘNG!", Color(1.0, 0.34, 0.24))
			hud.show_voice_line("DEKABASE SYSTEM", "crwl_008: BÁNH CÒI ĐỎ 8 CHẤU QUAY RỰC — KHỞI ĐỘNG HỆ THỐNG TÁCH THÂN TRÊN!", 9.0)
		"v6_p6_wormseye_boom":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_p6_wormseye_boom")
			hud.set_cinema_mode(true, "Đạo Diễn Toei", "0.5× Slow-Mo", false, 0.48, "SHOT B3 · crwl_010 | F088/180 · 30FPS")
			hud.show_cinema_beat_title("CRAWLER DESCENT  ·  crwl_010", "GÓC RỘNG 26MM NHÌN NGƯỢC DƯỚI MŨI BẠC · TAY ĐÒN CHÉO & XÍCH BỤNG!", Color(0.28, 0.92, 1.0))
			hud.show_voice_line("DEKABASE SYSTEM", "crwl_010: THÂN TRÊN TRƯỢT HẠ -24M TRÊN TAY ĐÒN CHÉO TITAN & XÍCH BỤNG ĐEN!", 9.0)
		"v6_p6_bridge_surge":
			_apply_mode(true, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_p6_bridge_surge")
			hud.set_cinema_mode(true, "Đạo Diễn Toei", "1× Chuẩn Phim", false, 0.74, "SHOT C6 · uvfa_023 SURGE | 2.35:1")
			hud.show_cinema_beat_title("POWER SURGE!!  ·  uvfa_023", "BÙNG SÁNG TOÀN BUỒNG LÁI — SẴN SÀNG KÍCH HOẠT KÍNH MẮT RUBY!", Color(0.55, 0.98, 1.0))
			hud.show_voice_line("CHỈ HUY DOGGIE KRUGER", "uvfa_023: NĂNG LƯỢNG 100% — TOÀN BỘ ĐÈN PHA BUỒNG LÁI BÙNG SÁNG!!", 9.0)
		"v6_p6_eye_glint":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_p6_eye_glint")
			hud.set_cinema_mode(true, "Xoay 360°", "0.25× Siêu Chậm", true, 0.92, "SHOT C7 · uvfa_026 | F198/210 · 30FPS")
			hud.show_cinema_beat_title("ROBO HEAD LOCK  ·  RUBY EYE-GLINT!!", "uvfa_026 · TIA CHỚP NGANG ANAMORPHIC KÍNH MẮT ĐỎ RUBY!", Color(1.0, 0.22, 0.20))
			hud.show_voice_line("DEKABASE ROBO 88.5M", "uvfa_026: KÍNH MẮT ĐỎ RUBY BÙNG SÁNG QUANG HỌC ANAMORPHIC — CHỚP VÀO DÁNG ANH HÙNG!", 9.0)

		# === PASS 7 CINEMA REALISM & PRACTICAL MINIATURE 6-VIEW VERIFICATION PRESETS ===
		"v7_p1_siren_fiberglass":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_p6_siren_wheel")
			world.set_cinema_backdrop_clean(true)
			hud.set_cinema_mode(true, "Đạo Diễn Toei", "1× Chuẩn Phim", false, 0.08, "PASS 7 · B1 crwl_008 | FIBREGLASS + RUBY DOME")
			hud.show_cinema_beat_title("D.B.D.S.  ·  STUDIO MINIATURE PBR", "SƠN SẦN FIBERGLASS + CHỤP CÒI RUBY POLYCARBONATE + AgX 35MM", Color(1.0, 0.34, 0.24))
			hud.clear_voice_line()
		"v7_p2_smoke_clean":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_cinema_wing_slam")
			world.set_cinema_backdrop_clean(true)
			hud.set_cinema_mode(true, "Đạo Diễn Toei", "1× Chuẩn Phim", false, 0.46, "PASS 7 · B4 crwl_011 | DEPTH-FADED SMOKE · 0 PHOTOBOMB")
			hud.show_cinema_beat_title("WING TREAD IMPACT!!  ·  crwl_011", "KHÓI BỤI MỊN TỰ ĐỔ BÓNG & SẠCH 100% HẬU CẢNH ĐIỆN ẢNH!", Color(1.0, 0.80, 0.24))
			hud.clear_voice_line()
		"v7_p3_bridge_crt":
			_apply_mode(true, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_p6_bridge_surge")
			world.set_cinema_backdrop_clean(true)
			hud.set_cinema_mode(true, "Đạo Diễn Toei", "1× Chuẩn Phim", false, 0.74, "PASS 7 · C6 uvfa_023 | TEAL SURGE + 4 CRT TRẦN")
			hud.show_cinema_beat_title("POWER SURGE!!  ·  uvfa_023", "ÁNH SÁNG TÀU CHIẾN XANH NGỌC + 4 MÀN HÌNH CRT TREO TRẦN!", Color(0.55, 0.98, 1.0))
			hud.clear_voice_line()
		"v7_p4_hero_gold_head":
			_apply_mode(false, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_transform_qa_beat("tf_hero_tiltup")
			world.set_cinema_backdrop_clean(true)
			hud.set_cinema_mode(true, "Đạo Diễn Toei", "1× Chuẩn Phim", false, 0.96, "PASS 7 · C8 uvfa_030 | 24K GOLD + ĐẦU CHÓ CAO HƠN +1.35M")
			hud.show_cinema_beat_title("DEKABASE ROBO 88.5M  ·  ALL SET UP!!", "NGỰC VÀNG 24K ĐỒNG NHẤT + ĐẦU CHÓ NHÔ CAO + MÂY ODAIBA!", Color(1.0, 0.84, 0.26))
			hud.clear_voice_line()
		"v7_p5_combat_pyro":
			mecha.global_position = Vector3(0.0, 0.0, -110.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(52.0); mecha.cam_pitch = deg_to_rad(-10.0); mecha.cam_3p_dist = 158.0
			mecha.volcanic_charge = 100.0
			mecha.trigger_volcanic_buster()
			mecha._volcanic_timer = 1.55
			_qa_lock_robo_pose("AN_DekaBase_VolcanicBuster", 1.38)
			hud.clear_voice_line()
		"v7_p6_megalo_crwl33":
			_apply_mode(false, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			world.set_cinema_backdrop_clean(true)
			_spawn_qa_camera(Vector3(-5.0, 12.0, -126.0), Vector3(0.0, 20.0, 22.0), 46.0)
			hud.visible = false

		# === 4 LIVE HUB GAMEPLAY ROBO FILM ACTIONS & COMBAT QA PRESETS ===
		"hub_robo_shoulder_laser":
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -208.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 11.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha.trigger_robo_shoulder_cannon()
			mecha._shoulder_laser_timer = 1.18
			_qa_lock_robo_pose("AN_DekaBase_Shoulder_Cannon", 0.56)
			_spawn_qa_camera(Vector3(80.0, 50.0, -154.0), Vector3(0.0, 48.0, -152.0), 62.0)
			hud.clear_voice_line()
		"hub_robo_double_hammer":
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -178.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 14.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha.trigger_robo_double_hammer()
			mecha._pending_double_hammer = false
			_qa_lock_robo_pose("AN_DekaBase_Double_Hammer", 0.62) # Dynamic mid-crash twin-fist overhead hammer slam!
			var dh_p := mecha.global_position - mecha.global_transform.basis.z * 24.0 + Vector3(0.0, 0.25, 0.0)
			mecha._spawn_asphalt_scuff(dh_p, 1.95, false)
			mecha._spawn_dust_debris_cluster(dh_p, 22, 18, true, 1.85)
			mecha._spawn_hydraulic_steam(mecha.to_global(Vector3(-16.0, 26.0, -6.0)), Vector3(-0.7, 0.5, -0.4).normalized(), 8)
			mecha._spawn_ground_shockwave(dh_p + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.78, 0.24), 4.4, 2.2, true)
			mecha.qa_advance_env_vfx(0.22)
			_spawn_qa_camera(Vector3(74.0, 38.0, -148.0), Vector3(0.0, 36.0, -138.0), 58.0)
			hud.clear_voice_line()
		"hub_robo_hero_salute":
			mecha.global_position = Vector3(0.0, 0.0, -105.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(208.0); mecha.cam_pitch = deg_to_rad(-9.0); mecha.cam_3p_dist = 136.0
			mecha.trigger_robo_hero_salute()
			_qa_lock_robo_pose("AN_DekaBase_Hero_Salute", 0.92) # Zero-blend lock at proud skyward S.P.D. fist salute!
			hud.clear_voice_line()
		"hub_robo_boss_stagger":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(30.0); mecha.cam_pitch = deg_to_rad(-13.0); mecha.cam_3p_dist = 122.0
			mecha.trigger_robo_hit_stagger(mecha.global_position + Vector3(-85.0, 0.0, -20.0), true)
			mecha._spawn_ground_shockwave(mecha.global_position + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.74, 0.28), 5.6, 2.6)
			mecha._spawn_ground_shockwave(mecha.global_position + Vector3(0.0, 1.5, 0.0), Color(0.95, 0.88, 0.62), 3.6, 2.6)
			if world.giant_boss != null: world.giant_boss.force_telegraph_for_qa()
			hud.clear_voice_line()

		# === 4 NEW DEEP FILM EXPANSION HUB COMBAT PRESETS (EP.14/15/24/50 ALL-OUT FULL BURST!) ===
		"hub_robo_full_burst":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(124.0); mecha.cam_pitch = deg_to_rad(-10.0); mecha.cam_3p_dist = 158.0
			mecha.volcanic_charge = 100.0
			mecha.trigger_robo_full_burst_allout(false) # Crisp 5-beam simultaneous showcase cleanly separated in side-3/4 view!
			mecha._volcanic_timer = 1.48
			mecha._shoulder_laser_timer = 1.60
			mecha._knee_laser_timer = 1.60
			_qa_lock_robo_pose("AN_DekaBase_Full_Burst_AllOut", 1.32) # Zero-blend lock with chest doors ±88° wide open & arms flared!
			hud.clear_voice_line()
		"hub_robo_uppercut_sky":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(206.0); mecha.cam_pitch = deg_to_rad(-11.0); mecha.cam_3p_dist = 142.0
			mecha.trigger_robo_uppercut_sky()
			_qa_lock_robo_pose("AN_DekaBase_Uppercut_Sky", 0.78) # Zero-blend lock at exact f24 skyward right-fist uppercut!
			hud.clear_voice_line()
		"hub_robo_heavy_stomp":
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -184.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 14.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha.trigger_robo_heavy_stomp_quake()
			_qa_lock_robo_pose("AN_DekaBase_Heavy_Stomp_Quake", 0.84) # Exact f25 heavy boot crash into asphalt!
			var st_p := mecha.global_position + mecha.global_transform.basis * Vector3(14.0, 0.2, -12.0)
			mecha._trigger_footstep_physics(1.0, 2.2, true, -12.0)
			mecha._spawn_ground_shockwave(st_p + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.68, 0.22), 5.4, 2.2, true)
			mecha.qa_advance_env_vfx(0.24)
			_spawn_qa_camera(Vector3(76.0, 34.0, -148.0), Vector3(0.0, 32.0, -134.0), 58.0)
			hud.clear_voice_line()
		"hub_robo_power_roar":
			mecha.global_position = Vector3(0.0, 0.0, -106.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(154.0); mecha.cam_pitch = deg_to_rad(-11.0); mecha.cam_3p_dist = 138.0
			mecha.trigger_robo_power_roar()
			_qa_lock_robo_pose("AN_DekaBase_Power_Roar", 1.00) # Zero-blend lock at exact f30 skyward overdrive roar + wide flared arms!
			mecha._spawn_ground_shockwave(mecha.global_position + Vector3(0.0, 1.2, 0.0), Color(0.24, 0.92, 1.0), 5.6, 2.2)
			mecha._spawn_ground_shockwave(mecha.global_position + Vector3(0.0, 1.7, 0.0), Color(1.0, 0.84, 0.24), 4.0, 2.2)
			hud.clear_voice_line()
		# === 4 NEW DEEP PHYSICS V2 LIVE HUB PRESETS (43-ANIMATIONS + LIVE CATCH-ROPE TETHER!) ===
		"hub_robo_catch_rope":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -204.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 14.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha.trigger_robo_catch_rope()
			mecha._catch_rope_timer = 1.15
			_qa_lock_robo_pose("AN_DekaBase_Catch_Rope_Throw", 0.68)
			_spawn_qa_camera(Vector3(78.0, 46.0, -154.0), Vector3(0.0, 44.0, -156.0), 60.0)
			hud.clear_voice_line()
		"hub_robo_breach_kick":
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -176.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 14.0 / 30.0, false, false, 180.0, 120.0)
			mecha.set_first_person(false)
			mecha.trigger_robo_low_sweep_kick()
			mecha._pending_breach_kick = false
			_qa_lock_robo_pose("AN_DekaBase_Low_Sweep_Kick", 0.78)
			var bk_p := mecha.global_position - mecha.global_transform.basis.z * 22.0 + Vector3(0.0, 14.0, 0.0)
			mecha._spawn_kick_mach_cone(bk_p, -mecha.global_transform.basis.z, true)
			mecha._spawn_dust_debris_cluster(Vector3(0.0, 0.2, -126.0), 16, 14, true, 1.55)
			mecha._spawn_ground_shockwave(Vector3(0.0, 0.45, -126.0), Color(0.28, 0.94, 1.0), 4.0, 2.2, true)
			mecha.qa_advance_env_vfx(0.22)
			_spawn_qa_camera(Vector3(74.0, 34.0, -148.0), Vector3(0.0, 32.0, -136.0), 58.0)
			hud.clear_voice_line()
		"hub_robo_guard_impact":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(148.0); mecha.cam_pitch = deg_to_rad(-10.0); mecha.cam_3p_dist = 136.0
			mecha._qa_hold_shift = true
			mecha.set_guard_held(true)
			mecha.trigger_robo_guard_impact(mecha.global_position - mecha.global_transform.basis.z * 85.0)
			_qa_lock_robo_pose("AN_DekaBase_Guard_Impact", 0.44)
			hud.clear_voice_line()
		"hub_robo_knockdown_side":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(152.0); mecha.cam_pitch = deg_to_rad(-24.0); mecha.cam_3p_dist = 148.0
			mecha.trigger_robo_knockdown(mecha.global_position + Vector3(-85.0, 0.0, -10.0), true)
			_qa_lock_robo_pose("AN_DekaBase_Knockdown_Side", 1.38)
			var kds_p := mecha.global_position + mecha.global_transform.basis * Vector3(26.0, 1.15, 6.0)
			mecha._spawn_ground_shockwave(kds_p, Color(0.96, 0.72, 0.36), 5.8, 2.6)
			mecha._spawn_ground_shockwave(kds_p + Vector3(0.0, 0.35, 0.0), Color(0.84, 0.80, 0.72), 4.0, 2.6)
			hud.clear_voice_line()
		# === 4 NEW 3D QUAKE + VOLUMETRIC DUST/DEBRIS + 6-DOF BRIDGE + PRO F5 CINEMA QA PRESETS ===
		"qa_robo_walk_dust_quake":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(138.0); mecha.cam_pitch = deg_to_rad(-14.0); mecha.cam_3p_dist = 136.0
			mecha._qa_speed_kmh_override = 38.0
			_qa_lock_robo_pose("AN_DekaBase_Walk", 0.40)
			mecha._trigger_footstep_physics(1.0, 1.45, false, -4.0)
			mecha._spawn_hydraulic_steam(mecha.to_global(Vector3(-16.5, 24.5, -3.0)), (-mecha.global_transform.basis.x + mecha.global_transform.basis.z * 0.25 + Vector3(0.0, 0.28, 0.0)).normalized(), 9)
			mecha.qa_advance_env_vfx(0.28)
			hud.clear_voice_line()
		"qa_robo_brake_skid_dust":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(142.0); mecha.cam_pitch = deg_to_rad(-14.0); mecha.cam_3p_dist = 142.0
			mecha._qa_speed_kmh_override = 78.0
			_qa_lock_robo_pose("AN_DekaBase_Brake_Skid_Stop", 0.50)
			mecha._trigger_footstep_physics(-1.0, 1.45, true, -7.0)
			mecha._trigger_footstep_physics( 1.0, 1.45, true, -7.0)
			mecha.qa_advance_env_vfx(0.24)
			hud.clear_voice_line()
		"qa_bridge_1p_quake_sparks":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.alert_active = true
			mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.COMMAND_EP44
			mecha.set_first_person(true)
			if mecha.bridge != null:
				mecha.bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.ALERT)
				mecha.bridge.qa_freeze_quake_sparks()
			hud.clear_voice_line()
		"qa_cinema_f5_toei_pro":
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			_apply_mode(true, false, true)
			mecha.set_first_person(false)
			mecha.set_transform_qa_beat("tf_hero_tiltup")
			hud.show_cinema_beat_title("ALL IS SETTLED. ALL SET UP!!  ·  uvfa_027", "88,5M DEKABASE ROBO XUẤT HIỆN GIỮA CỘT KHÓI BỤI THÀNH PHỐ!", Color(1.0, 0.86, 0.26))
			hud.set_cinema_mode(true, "Đạo Diễn Toei", "1× Chuẩn Phim", false, 0.88, "SHOT C8A · uvfa_027 HERO REVEAL  |  00:18:14 · 2.35:1 · 30FPS")
			hud.clear_voice_line()
		# === 4 CHEST v4 ELONGATED + VOLCANIC BUSTER LASER v2 LIVE VULKAN QA PRESETS ===
		"qa_chest_v4_front34":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(154.0); mecha.cam_pitch = deg_to_rad(-8.0); mecha.cam_3p_dist = 114.0
			_qa_lock_robo_pose("Pose_Robo", 0.0)
			hud.clear_voice_line()
		"qa_chest_v4_side90":
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(90.0); mecha.cam_pitch = deg_to_rad(-4.0); mecha.cam_3p_dist = 132.0
			_qa_lock_robo_pose("Pose_Robo", 0.0)
			hud.clear_voice_line()
		"qa_chest_v4_volcanic":
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -208.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 11.0 / 30.0, false, false, 180.0, 120.0)
				world.giant_boss._spawn_dragon_pyro_burst(Vector3(-4.0, 48.0, -192.0), 4, 16, 0.60)
				for _k in 2:
					world.giant_boss._step_dragon_vfx_pools(0.05)
			mecha.set_first_person(false)
			mecha.volcanic_charge = 100.0
			mecha.trigger_volcanic_buster()
			mecha._volcanic_timer = 1.50
			_qa_lock_robo_pose("AN_DekaBase_VolcanicBuster", 38.0 / 30.0)
			_spawn_qa_camera(Vector3(82.0, 46.0, -155.0), Vector3(0.0, 44.0, -152.0), 62.0)
			hud.clear_voice_line()
		"qa_chest_v4_full_burst":
			mecha.global_position = Vector3(0.0, 0.0, -104.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -208.0)
				world.giant_boss.set_judged_guilty(true)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 11.0 / 30.0, false, false, 180.0, 120.0)
				world.giant_boss._spawn_dragon_pyro_burst(Vector3(-4.0, 46.0, -192.0), 5, 18, 0.65)
				for _k in 2:
					world.giant_boss._step_dragon_vfx_pools(0.05)
			mecha.set_first_person(false)
			mecha.volcanic_charge = 100.0
			mecha.trigger_robo_full_burst_allout(false, true)
			mecha._volcanic_timer = 1.48
			mecha._shoulder_laser_timer = 1.60
			mecha._knee_laser_timer = 1.60
			_qa_lock_robo_pose("AN_DekaBase_Full_Burst_AllOut", 38.0 / 30.0)
			_spawn_qa_camera(Vector3(86.0, 48.0, -155.0), Vector3(0.0, 46.0, -154.0), 64.0)
			hud.clear_voice_line()
		# === 4 RIGGED 82M DAIJINRYUU DRAGON BOSS + VOLUMETRIC FIRE BREATH LIVE VULKAN QA PRESETS ===
		"qa_dragon_idle_roar":
			_apply_mode(false, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -245.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Roar_Intro", 34.0 / 30.0, false, false, 180.0, 120.0)
			_spawn_qa_camera(Vector3(38.0, 29.0, -138.0), Vector3(0.0, 44.0, -245.0), 53.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)
		"qa_dragon_walk_stomp":
			_apply_mode(false, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -245.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Walk_Stomp", 12.0 / 30.0, false, true, 180.0, 120.0)
			# Camera inside clear 114m Megalo Central Boulevard corridor with generous antler headroom & clear ground crater view!
			_spawn_qa_camera(Vector3(38.0, 24.0, -142.0), Vector3(0.0, 40.0, -245.0), 54.0)
			hud.visible = false
			world.set_hub_beacons_visible(false)
		"qa_dragon_fire_breath_vs_robo":
			# Staged right across the 100% building-free East Front Arena Pocket + Cross Ave 1 intersection (Z=-82 vs Z=-164)!
			mecha.global_position = Vector3(0.0, 0.0, -82.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			mecha.set_first_person(false)
			mecha._qa_hold_shift = true
			mecha.set_guard_held(true)
			_qa_lock_robo_pose("AN_DekaBase_Guard_Impact", 0.44)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -164.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Fire_Breath", 42.0 / 30.0, true, false, 180.0, 120.0)
			# 100% building-free sightlines from head to feet to tail; feet sit 13% clear ABOVE bottom skill bar!
			_spawn_qa_camera(Vector3(116.0, 48.0, -118.0), Vector3(0.0, 38.0, -123.0), 64.0)
			hud.clear_voice_line()
		"qa_robo_volcanic_vs_dragon":
			mecha.global_position = Vector3(0.0, 0.0, -82.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			mecha.set_first_person(false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -164.0)
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 11.0 / 30.0, false, false, 180.0, 120.0)
			mecha.volcanic_charge = 100.0
			mecha.trigger_volcanic_buster()
			mecha._volcanic_timer = 1.50
			_qa_lock_robo_pose("AN_DekaBase_VolcanicBuster", 38.0 / 30.0)
			if world.giant_boss != null:
				world.giant_boss._spawn_dragon_pyro_burst(Vector3(0.0, 48.0, -156.0), 4, 16, 0.56)
				for _k in 2:
					world.giant_boss._step_dragon_vfx_pools(0.05)
			# Same 100% building-free East Pocket camera eye (X=116 < 118) as Panel 3, pitched +4m up & +2m south to clear top-left HUD!
			_spawn_qa_camera(Vector3(116.0, 48.0, -118.0), Vector3(0.0, 43.0, -119.0), 65.0)
			hud.clear_voice_line()
		"hud_controls_help_overview":
			_apply_mode(false, false, true)
			hud.set_controls_help_open(true, active_hero_role)
			hud._set_help_tab("overview")
			hud.clear_voice_line()
		"hud_controls_help":
			_apply_mode(false, false, true)
			hud.set_controls_help_open(true, active_hero_role)
			hud.clear_voice_line()
		"hud_fleet_bar":
			_apply_mode(false, false, false)
			hud.toggle_fleet_bar()
			_set_mouse_capture(false)
			hud.clear_voice_line()
		"hud_ops_drawer":
			_apply_mode(false, false, false)
			hud.toggle_ops_drawer_public()
			_set_mouse_capture(false)
			hud.clear_voice_line()
		"hud_controls_help_dekared":
			_apply_hero_role("dekared")
			_apply_mode(false, false, true)
			hud.set_controls_help_open(true, "dekared")
			hud.clear_voice_line()
		# === DEKARED (#01) + DEKAMASTER (#100) + PRE-GAME ROLE-SELECTION HUB QA PRESETS ===
		"role_select_hub":
			_apply_hero_role("dekared")
			_open_role_select_hub(true)
			player.qa_freeze_pose("sword_idle_combat", 0.20, true)
			hud.clear_voice_line()
		"role_select_hub_dekamaster":
			_apply_hero_role("dekamaster")
			_open_role_select_hub(true)
			player.qa_freeze_pose("sword_idle_combat", 0.20, true)
			hud.clear_voice_line()
		"dekared_foot3p":
			_apply_hero_role("dekared")
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-1.5, 0.05, -26.5)
			player.rotation.y = deg_to_rad(14.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(188.0); player.cam_pitch = deg_to_rad(12.0); player.cam_dist = 3.85
			player.qa_freeze_pose("sword_idle_combat", 0.20, true)
			hud.clear_voice_line()
		"dekared_foot1p":
			_apply_hero_role("dekared")
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-1.5, 0.05, -26.5)
			player.rotation.y = PI; player.cam_yaw = PI; player.cam_pitch = deg_to_rad(4.0)
			player.weapon_drawn = true
			player.set_first_person(true)
			hud.clear_voice_line()
		"dekamaster_foot1p":
			_apply_hero_role("dekamaster")
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = Vector3(-1.5, 0.05, -26.5)
			player.rotation.y = PI; player.cam_yaw = PI; player.cam_pitch = deg_to_rad(4.0)
			player.weapon_drawn = true
			player.set_first_person(true)
			hud.clear_voice_line()
		"dekared_hybrid_magnum":
			_apply_hero_role("dekared")
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = SpdHubWorld.ARENA_CENTER + Vector3(0.0, 0.05, 5.5)
			player.rotation.y = 0.0; player.set_first_person(false)
			player.cam_yaw = deg_to_rad(-28.0); player.cam_pitch = deg_to_rad(10.0); player.cam_dist = 4.6
			player.vega_gauge = 100.0
			player.qa_freeze_pose("vega_impulse", 0.85, true)
			player._fire_hybrid_magnum_beam(true)
			hud.clear_voice_line()
		"dekared_gun_kata":
			_apply_hero_role("dekared")
			_apply_mode(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = SpdHubWorld.ARENA_CENTER + Vector3(0.0, 0.05, 4.5)
			player.rotation.y = deg_to_rad(25.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(148.0); player.cam_pitch = deg_to_rad(15.0); player.cam_dist = 4.5
			player.qa_freeze_pose("whirlwind", 0.55, true)
			player._fire_gun_kata_radial_burst(12, 15.0, 3.0)
			hud.clear_voice_line()
		"dekared_cockpit":
			_apply_hero_role("dekared")
			mecha.global_position = Vector3(0.0, 0.0, -108.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.cockpit_cam_mode = DekaBaseMechaController.CockpitCam.COMMAND_EP44
			mecha.set_first_person(true)
			hud.clear_voice_line()
		"hangar_5bay_docked":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			_apply_mode(false, false, true)
			player.global_position = Vector3(24.5, 0.05, 8.0)
			player.rotation.y = deg_to_rad(-28.0)
			_spawn_qa_camera(Vector3(56.0, 18.0, -28.0), Vector3(0.0, 20.0, 24.0), 48.0)
			hud.clear_voice_line()
		"hangar_5bay_open_launch", "hq_flank_launch_open":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if mecha.hq_interior != null:
				mecha.hq_interior.set_b1_cinema_visible(false)
			mecha.set_hq_enclosed_f3_cull(false)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_hq_flank_launch_qa()
			player.global_position = Vector3(84.0, 0.05, -42.0)
			_spawn_qa_camera(Vector3(92.0, 22.0, -45.0), Vector3(16.0, 22.0, 12.0), 54.0)
			hud.clear_voice_line()
		"hq_b1_vault_hangar":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			mecha.set_hq_flank_bay_open(0.0)
			mecha.hq_interior.set_b1_gantries_retract(0.0)
			if mecha.hq_interior.has_method("set_b1_tunnel_doors_open"):
				mecha.hq_interior.set_b1_tunnel_doors_open(0.18)
			dekamachine_hangar._snap_docked_in_hangar(true)
			mecha.hq_interior.snap_elevator_to_floor(HqWalkableInterior.FLOOR_IDX_B1)
			mecha.hq_interior.set_b1_cinema_visible(true)
			world.set_enclosed_f3_mode(true, true, false, false, true)
			player.global_position = mecha.hq_interior.get_b1_vault_world_pos()
			player.rotation.y = 0.0
			dekamachine_hangar.set_observer_world_pos(player.global_position)
			# Canonical `lfel_003.jpg` hero sweep: Crimson #01 PatStriker foreground-RIGHT (-20.8) sweeping left across #02..#05 (+20.8) w/ X-Truss Towers, Centered Boarding Chutes & S.P.D. Crest!
			_spawn_qa_camera(mecha.to_global(Vector3(-25.5, -6.4, -22.2)), mecha.to_global(Vector3(+4.0, -7.8, -1.5)), 58.0)
			hud.clear_voice_line()
		"hq_b1_tunnel_doors_qa":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			mecha.set_hq_flank_bay_open(0.0)
			mecha.hq_interior.set_b1_gantries_retract(0.0)
			if mecha.hq_interior.has_method("set_b1_tunnel_doors_open"):
				mecha.hq_interior.set_b1_tunnel_doors_open(0.28)
			dekamachine_hangar._snap_docked_in_hangar(true)
			mecha.hq_interior.snap_elevator_to_floor(HqWalkableInterior.FLOOR_IDX_B1)
			mecha.hq_interior.set_b1_cinema_visible(true)
			world.set_enclosed_f3_mode(true, true, false, false, true)
			player.global_position = mecha.hq_interior.get_b1_vault_world_pos()
			player.rotation.y = 0.0
			dekamachine_hangar.set_observer_world_pos(player.global_position)
			# Forward B1 inspection: bi-parting corrugated tunnel blast doors, centered white boarding pods, wheel chocks & blast deflectors!
			_spawn_qa_camera(mecha.to_global(Vector3(+24.0, -5.8, +8.0)), mecha.to_global(Vector3(-4.0, -7.2, -23.5)), 58.0)
			hud.clear_voice_line()
		"b1_walkin_foot_qa":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, false)
			dekamachine_hangar._snap_docked_in_hangar(true)
			mecha.hq_interior.snap_elevator_to_floor(HqWalkableInterior.FLOOR_IDX_B1)
			mecha.hq_interior.set_b1_cinema_visible(false)
			player.set_first_person(false)
			# Live third-person human ranger standing right on B1 rear concourse between Stairs, Elevator & the 5 solid DekaMachines!
			player.global_position = mecha.to_global(Vector3(-8.5, -11.15, +3.6))
			player.rotation.y = deg_to_rad(-22.0)
			player.cam_yaw = deg_to_rad(-28.0); player.cam_pitch = deg_to_rad(10.0); player.cam_dist = 5.4
			dekamachine_hangar.set_observer_world_pos(player.global_position, player.global_position)
			hud.clear_voice_line()
		"f1_to_b1_stairs_qa":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, false)
			dekamachine_hangar._snap_docked_in_hangar(true)
			mecha.hq_interior.snap_elevator_to_floor(0)
			mecha.hq_interior.set_b1_cinema_visible(false)
			player.set_first_person(false)
			# Live third-person ranger standing left of the F1 Stairwell landing so BOTH the crisp 'B1' banner & bright amber descending steps are 100% unobstructed!
			player.global_position = mecha.to_global(Vector3(+8.8, 0.06, +3.6))
			player.rotation.y = deg_to_rad(158.0); player.cam_yaw = deg_to_rad(164.0); player.cam_pitch = deg_to_rad(20.0); player.cam_dist = 4.4
			dekamachine_hangar.set_observer_world_pos(player.global_position, player.global_position)
			hud.clear_voice_line()
		"neo_city_hero_avenue":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			world.set_city_map(SpdHubWorld.CityMap.NEO_CITY_2099, true)
			_sync_city_mode_flags(true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			player.global_position = Vector3(-7.63, 0.05, -3.6)
			_spawn_qa_camera(Vector3(-22.0, 22.0, -56.0), Vector3(0.0, 32.0, -265.0), 58.0)
			hud.clear_voice_line()
		"neo_city_robo_battle":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			world.set_city_map(SpdHubWorld.CityMap.NEO_CITY_2099, true)
			_sync_city_mode_flags(true)
			mecha.global_position = Vector3(-30.0, 0.0, -148.0)
			mecha.rotation.y = deg_to_rad(-14.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(22.0); mecha.cam_pitch = deg_to_rad(-8.5); mecha.cam_3p_dist = 148.0
			hud.clear_voice_line()
		"neo_city_foot_street":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_city_map(SpdHubWorld.CityMap.NEO_CITY_2099, true)
			_sync_city_mode_flags(true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, false)
			player.set_first_person(false)
			player.global_position = Vector3(-12.0, 0.05, -88.0)
			player.rotation.y = 0.0; player.cam_yaw = deg_to_rad(-8.0); player.cam_pitch = deg_to_rad(5.0); player.cam_dist = 5.4
			hud.clear_voice_line()
		"map_expanded_overview":
			world.set_city_map(SpdHubWorld.CityMap.MEGALO_CITY, true)
			_sync_city_mode_flags(false)
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			player.global_position = Vector3(-7.63, 0.05, -3.6)
			_spawn_qa_camera(Vector3(-420.0, 420.0, 320.0), Vector3(-340.0, 20.0, -680.0), 62.0)
			hud.clear_voice_line()
		"map_robots_outer_plain":
			world.set_city_map(SpdHubWorld.CityMap.MEGALO_CITY, true)
			_sync_city_mode_flags(false)
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			if dekamachine_hangar != null:
				dekamachine_hangar.snap_combined_qa()
			mecha.global_position = Vector3(-380.0, 0.0, -1040.0)
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_qa_lock_robo_pose("AN_DekaBase_Idle_Scan", 0.4)
			if dekaranger_robo != null:
				dekaranger_robo.set_combined_active(true, Vector3(-280.0, 0.0, -1040.0), 0.0, false)
				dekaranger_robo.qa_lock_pose("AN_DekaRobo_Idle_Ready", 0.3)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(-28.0); mecha.cam_pitch = deg_to_rad(-11.0); mecha.cam_3p_dist = 235.0
			hud.clear_voice_line()
		"map_neo_expanded":
			world.set_city_map(SpdHubWorld.CityMap.NEO_CITY_2099, true)
			_sync_city_mode_flags(true)
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			player.global_position = Vector3(-7.63, 0.05, -3.6)
			_spawn_qa_camera(Vector3(-560.0, 440.0, 420.0), Vector3(-120.0, 20.0, -640.0), 64.0)
			hud.clear_voice_line()
		"hq_flank_door_macro":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if mecha.hq_interior != null:
				mecha.hq_interior.set_b1_cinema_visible(false)
			mecha.set_hq_enclosed_f3_cull(false)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_hq_flank_launch_qa()
			player.global_position = Vector3(84.0, 0.05, -42.0)
			# Tight macro inspection on opened HQ Sliding Flank Portal: deep 5.4m ribbed cavern, twin chrome rails + gear rack, 4 lock pins, roller bogies & 8 sequential amber sill studs!
			_spawn_qa_camera(mecha.to_global(Vector3(+44.0, 9.5, -24.0)), mecha.to_global(Vector3(+16.0, 7.5, -5.0)), 44.0)
			hud.clear_voice_line()
		"crawler_door_joints_macro":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			if mecha.hq_interior != null:
				mecha.hq_interior.set_b1_cinema_visible(false)
			mecha.set_hq_enclosed_f3_cull(false)
			mecha.global_position = Vector3(0.0, 0.0, 18.0)
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_crawler_clamshell_launch_qa("under_canopy")
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, mecha.global_position, 92.0)
			player.global_position = Vector3(48.0, 0.05, -72.0)
			# Tight mechanical close-up of Nose Canopy twin black pantograph arms, Open H-beam lift tower, Warren-truss '1' viaduct & FrontWing circular 4-lug hub + 45-deg K-brace!
			_spawn_qa_camera(mecha.to_global(Vector3(-19.5, 8.2, -55.5)), mecha.to_global(Vector3(+5.5, 7.2, -21.5)), 46.0)
			hud.clear_voice_line()
		"crawler_5bay_under_canopy":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			if mecha.hq_interior != null:
				mecha.hq_interior.set_b1_cinema_visible(false)
			mecha.set_hq_enclosed_f3_cull(false)
			# Place Crawler squarely on DekaBase's own 120m x 100m clean concrete Launch Apron (ZERO streetlamps/planters/crosswalks!)
			mecha.global_position = Vector3(0.0, 0.0, 18.0)
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_crawler_clamshell_launch_qa("under_canopy")
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, mecha.global_position, 92.0)
			player.global_position = Vector3(38.0, 0.05, -62.0)
			_spawn_qa_camera(mecha.to_global(Vector3(0.0, 5.2, -75.0)), mecha.to_global(Vector3(0.0, 6.2, -28.0)), 56.0)
			hud.clear_voice_line()
		"crawler_5bay_clamshell_open":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			if mecha.hq_interior != null:
				mecha.hq_interior.set_b1_cinema_visible(false)
			mecha.set_hq_enclosed_f3_cull(false)
			# Place Crawler squarely on DekaBase's own 120m x 100m clean concrete Launch Apron (ZERO planters/bushes/poles!)
			mecha.global_position = Vector3(0.0, 0.0, 18.0)
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_crawler_clamshell_launch_qa("hero_all5")
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, mecha.global_position, 92.0)
			player.global_position = Vector3(48.0, 0.05, -72.0)
			# High near-symmetric 3/4 view exposing ALL 5 vehicles + BOTH Twin Green 4x4 Turrets bracketing Dog Head + #02 PatGyror soaring over Dog Head!
			_spawn_qa_camera(mecha.to_global(Vector3(-6.0, 42.0, -118.0)), mecha.to_global(Vector3(-4.0, 16.5, -20.0)), 54.0)
			hud.clear_voice_line()
		"squad_5vehicles_drive":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			dekamachine_hangar.snap_deployed_squad_qa(Vector3(0.0, 0.0, -96.0), 0.0, true)
			_enter_5squad_drive_immediate()
			dekamachine_hangar.cam_yaw = deg_to_rad(-24.0)
			dekamachine_hangar.cam_pitch = deg_to_rad(16.0)
			dekamachine_hangar.cam_dist = 38.0
			hud.clear_voice_line()
		"squad_5veh_lights_night_front":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(true, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(true)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(-8.0, 12.5, -109.0), Vector3(0.0, 3.0, -68.0), 48.0)
			hud.clear_voice_line()
		"squad_5veh_lights_night_rear":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(true, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(true)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(10.0, 12.0, -32.0), Vector3(0.0, 3.0, -68.0), 48.0)
			hud.clear_voice_line()
		"squad_5veh_lights_day":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(false)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(-8.0, 12.5, -109.0), Vector3(0.0, 3.0, -68.0), 48.0)
			hud.clear_voice_line()
		"dm02_patgyror_hero_qa":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(false)
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, Vector3(-12.5, 0.0, -68.0), 42.0)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(-23.0, 6.2, -80.2), Vector3(-12.5, 2.9, -68.0), 38.0)
			hud.clear_voice_line()
		"dm04_patarmor_hero_day":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(false)
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, Vector3(12.5, 0.0, -68.0), 42.0)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(3.8, 5.1, -79.8), Vector3(12.5, 3.0, -68.0), 38.0)
			hud.clear_voice_line()
		"dm04_patarmor_rear_day":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(false)
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, Vector3(12.5, 0.0, -68.0), 42.0)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(4.2, 5.3, -57.2), Vector3(12.5, 3.1, -68.0), 38.0)
			hud.clear_voice_line()
		"dm04_patarmor_night_lights":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(true, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(true)
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, Vector3(12.5, 0.0, -68.0), 42.0)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(3.4, 5.4, -80.4), Vector3(12.5, 3.1, -68.0), 40.0)
			hud.clear_voice_line()
		"dm05_patsignaler_hero_day":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(false)
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, Vector3(25.0, 0.0, -70.0), 42.0)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(15.2, 5.0, -80.4), Vector3(25.0, 3.0, -70.0), 38.0)
			hud.clear_voice_line()
		"dm05_patsignaler_rear_day":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(false)
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, Vector3(25.0, 0.0, -70.0), 42.0)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(16.2, 5.2, -59.8), Vector3(25.0, 3.1, -70.0), 38.0)
			hud.clear_voice_line()
		"dm05_patsignaler_night_lights":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			world.set_night_mode(true, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_5veh_lights_showcase_qa(true)
			if world != null and world.megalo_city != null:
				world.megalo_city.set_traffic_exclusion_zone(true, Vector3(25.0, 0.0, -70.0), 42.0)
			player.global_position = Vector3(58.0, 0.05, -20.0)
			_spawn_qa_camera(Vector3(14.8, 5.4, -81.0), Vector3(25.0, 3.1, -70.0), 40.0)
			hud.clear_voice_line()
		"patgyror_flight_combat":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			var bpos_pg := Vector3(0.0, 0.0, -210.0)
			if world != null and is_instance_valid(world.giant_boss):
				world.giant_boss.global_position = bpos_pg
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 10.0 / 30.0, false, false, 180.0, 120.0)
			_enter_patgyror_flight_immediate()
			dekamachine_hangar.snap_patgyror_flight_qa(false, bpos_pg)
			in_patgyror_flight = true
			hud.clear_voice_line()
		"patgyror_flight_1p":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			var bpos_pg1 := Vector3(0.0, 0.0, -210.0)
			if world != null and is_instance_valid(world.giant_boss):
				world.giant_boss.global_position = bpos_pg1
				world.giant_boss.qa_set_dragon_showcase("AN_Dragon_Hit_Stagger", 10.0 / 30.0, false, false, 180.0, 120.0)
			_enter_patgyror_flight_immediate()
			dekamachine_hangar.snap_patgyror_flight_qa(true, bpos_pg1)
			in_patgyror_flight = true
			hud.clear_voice_line()
		"squad_5veh_autodrive":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_autodrive_squad_qa()
			# Pre-fire a couple of live S.P.D. support energy bolts streaking toward 82m Boss Daijinryuu for crisp combat read!
			if world != null and is_instance_valid(world.giant_boss):
				dekamachine_hangar._ai_cached_target = world.giant_boss
				dekamachine_hangar._ai_cached_target_giant = true
				dekamachine_hangar._ai_combat_active = true
				dekamachine_hangar._ai_mode_label = "YỂM TRỢ CHIẾN ĐẤU!"
				var b_aim := world.giant_boss.global_position + Vector3(0.0, 34.0, 0.0)
				dekamachine_hangar._spawn_ai_support_bolt(0, dekamachine_hangar._vehicles[0].global_position + Vector3(0.0, 4.8, -14.0), b_aim)
				dekamachine_hangar._spawn_ai_support_bolt(1, dekamachine_hangar._vehicles[1].global_position + Vector3(0.0, 1.5, -14.0), b_aim)
				dekamachine_hangar._spawn_ai_support_bolt(2, dekamachine_hangar._vehicles[2].global_position + Vector3(0.0, 4.8, -14.0), b_aim)
			player.global_position = Vector3(-52.0, 0.05, -62.0)
			_spawn_qa_camera(Vector3(-48.0, 27.0, -68.0), Vector3(2.0, 12.0, -138.0), 54.0)
			hud.clear_voice_line()
		"dekaranger_scale_45m_88m":
			dekamachine_hangar.snap_combined_qa()
			# Camera at -Z looking +Z -> +X is SCREEN LEFT (88.5m DekaBase Robo), -X is SCREEN RIGHT (45.0m Dekaranger Robo)!
			mecha.global_position = Vector3(28.0, 0.0, -95.0)
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_qa_lock_robo_pose("AN_DekaBase_Idle_Scan", 0.4)
			dekaranger_robo.set_combined_active(true, Vector3(-26.0, 0.0, -95.0), 0.0, false)
			dekaranger_robo.qa_lock_pose("AN_DekaRobo_Idle_Ready", 0.3)
			_apply_mode(false, false, false)
			player.global_position = Vector3(0.0, 0.05, -135.0)
			player.rotation.y = 0.0
			_spawn_qa_camera(Vector3(0.0, 38.0, -225.0), Vector3(0.0, 38.0, -95.0), 46.0)
			hud.clear_voice_line()
		"dekaranger_sword_combat":
			dekamachine_hangar.snap_combined_qa()
			set_giant_boss_enabled(true, false, false)
			dekaranger_robo.set_combined_active(true, Vector3(-4.0, 0.0, -122.0), 0.0, false)
			_enter_dekaranger_robo_immediate()
			dekaranger_robo.cam_yaw = deg_to_rad(10.0)
			dekaranger_robo.cam_pitch = deg_to_rad(10.0)
			dekaranger_robo.cam_dist = 82.0
			dekaranger_robo.qa_lock_pose("AN_DekaRobo_Ultimate_JusticeFlash", 1.47)
			dekaranger_robo.qa_spawn_action_vfx("justice_x")
			hud.clear_voice_line()
		"dekaranger_signal_cannon":
			dekamachine_hangar.snap_combined_qa()
			set_giant_boss_enabled(true, false, false)
			# Over-LEFT-shoulder framing: Dekaranger Robo on lower-right, extended Left-Arm Signal Cannon barrel + blazing muzzle flash + 3 red/cyan/red plasma spears streaking unobstructed straight into 82m Boss!
			dekaranger_robo.set_combined_active(true, Vector3(14.0, 0.0, -120.0), deg_to_rad(8.0), false)
			_enter_dekaranger_robo_immediate()
			dekaranger_robo.cam_left_shoulder = true
			dekaranger_robo.cam_yaw = deg_to_rad(14.0)
			dekaranger_robo.cam_pitch = deg_to_rad(10.0)
			dekaranger_robo.cam_dist = 82.0
			dekaranger_robo.qa_lock_pose("AN_DekaRobo_Signal_Cannon", 0.60)
			dekaranger_robo.qa_spawn_action_vfx("signal_cannon")
			hud.clear_voice_line()
		"dekaranger_cockpit_1p":
			_apply_hero_role("dekared")
			dekamachine_hangar.snap_combined_qa()
			set_giant_boss_enabled(true, false, false)
			dekaranger_robo.set_combined_active(true, Vector3(0.0, 0.0, -116.0), 0.0, false)
			_enter_dekaranger_robo_immediate()
			dekaranger_robo.set_cockpit_cam_mode(DekarangerRoboCockpit.CamMode.HELM_1P)
			dekaranger_robo.set_first_person(true)
			hud.clear_voice_line()
		"dekaranger_cockpit_shoulder":
			_apply_hero_role("dekared")
			dekamachine_hangar.snap_combined_qa()
			set_giant_boss_enabled(true, false, false)
			dekaranger_robo.set_combined_active(true, Vector3(0.0, 0.0, -116.0), 0.0, false)
			_enter_dekaranger_robo_immediate()
			dekaranger_robo.set_cockpit_cam_mode(DekarangerRoboCockpit.CamMode.OVER_SHOULDER)
			dekaranger_robo.set_first_person(true)
			hud.clear_voice_line()
		"dekaranger_cockpit_toei":
			_apply_hero_role("dekared")
			dekamachine_hangar.snap_combined_qa()
			set_giant_boss_enabled(true, false, false)
			dekaranger_robo.set_combined_active(true, Vector3(0.0, 0.0, -116.0), 0.0, false)
			_enter_dekaranger_robo_immediate()
			dekaranger_robo.set_cockpit_cam_mode(DekarangerRoboCockpit.CamMode.TOEI_HERO_FRONT)
			dekaranger_robo.set_first_person(true)
			hud.clear_voice_line()
		"dekaranger_wingman_ai":
			dekamachine_hangar.snap_combined_qa()
			set_giant_boss_enabled(true, true, false)
			# Open center-asphalt corridor (zero park trees!): 88.5m DekaBase Robo (left) + 45.0m Dekaranger Robo Wingman AI (right) firing live Signal Cannon volley at 82m Boss!
			mecha.global_position = Vector3(-14.0, 0.0, -104.0)
			mecha.rotation.y = 0.0
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(-8.0)
			mecha.cam_pitch = deg_to_rad(16.0)
			mecha.handle_zoom(2.2)
			dekaranger_robo.set_combined_active(true, Vector3(22.0, 0.0, -124.0), deg_to_rad(10.0), false)
			dekaranger_robo.set_wingman_ai(true)
			dekaranger_robo.qa_lock_pose("AN_DekaRobo_Signal_Cannon", 0.60)
			dekaranger_robo.qa_spawn_action_vfx("signal_cannon")
			hud.clear_voice_line()
		"c2f_form1_hq_wide":
			# 1. Form 1A Japanese DekaRoom HQ (`tn_01` / `ep49_34s` wide front shot: table + chairs + S.P.D desk + DekaMaster + rear bar + POLICE crest!)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(true, false, true)
			mecha.bridge.qa_reset_bridge_state()
			mecha.bridge.cockpit_form_override = -1
			mecha.bridge.set_bridge_state(true, false, 0)
			mecha.bridge.set_pilot_head_hidden(false)
			mecha.bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.NORMAL)
			mecha.bridge.aim_action_cutin_local(Vector3(0.0, 1.22, -3.12), Vector3(0.0, 1.12, +1.55), 68.0, 0.0)
			mecha.bridge.cam_action_cutin.current = true
			hud.clear_voice_line()
		"c2f_form1_crawler_1p":
			# 2. Form 1A Crawler `D.B.D.S.` 1P Helm (`crwl_10s` / `crwl_80s` roller + 7 hex keys + cobra grip + live D.B.D.S. + Megalo vista!)
			mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			_apply_mode(true, false, false)
			mecha.bridge.qa_reset_bridge_state()
			mecha.bridge.cockpit_form_override = -1
			mecha.bridge.set_bridge_state(true, false, 1)
			mecha.bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.NORMAL)
			mecha.bridge.step_locomotion_rumble(0.05, 140.0, 180.0, 0.45, 0.0, true, true, false, 0.7, 0.8)
			mecha.bridge.cam_1p_helm.fov = 78.0
			mecha.bridge.cam_1p_helm.position = Vector3(0.0, 1.50, -0.32)
			mecha.bridge.cam_1p_helm.rotation_degrees = Vector3(-22.5, 0.0, 0.0)
			mecha.bridge.cam_1p_helm.current = true
			mecha.bridge.set_pilot_head_hidden(true)
			hud.clear_voice_line()
		"c2f_form1_beat0_launch":
			# 3. Form 1A Beat 0 Transform Activation (`tn_02` + `ep44_30s` front-3/4 Crimson Alert hero shot, hand locked on Red-Ball `-SPD-` lever!)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(true, false, true)
			mecha.bridge.qa_reset_bridge_state()
			mecha.bridge.cockpit_form_override = -1
			mecha.bridge.set_bridge_state(true, false, 0)
			mecha.bridge.set_pilot_head_hidden(false)
			mecha.bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.ALERT)
			mecha.bridge.qa_pose_lever_grip()
			mecha.bridge.aim_action_cutin_local(Vector3(+0.92, 1.38, -2.02), Vector3(-0.04, 1.22, -0.35), 48.0, 0.0)
			mecha.bridge.cam_action_cutin.current = true
			hud.clear_voice_line()
		"c2f_form2a_solo_bare":
			# 4. Form 2A Robo Solo Bare Deck (`rkyv_wide_135s` — ALL 5 team pedestals retracted, cool-teal standby, clean desk-rest pose!)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.bridge.qa_reset_bridge_state()
			mecha.bridge.cockpit_form_override = -1
			mecha.bridge.set_team_stations_deployed(false, true)
			mecha.bridge.set_bridge_state(true, false, 2)
			mecha.bridge.set_pilot_head_hidden(false)
			mecha.bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.NORMAL)
			mecha.bridge.aim_action_cutin_local(Vector3(-1.82, 1.42, -2.55), Vector3(0.28, 1.32, 1.45), 66.0, 0.0)
			mecha.bridge.cam_action_cutin.current = true
			hud.clear_voice_line()
		"c2f_form2b_team_patrol":
			# 5. Form 2B Robo Full 6-Station Team Bridge Patrol Bright (`rkyv_wide_183s` / `uvfa_101s` — neutral steel-sage lighting, full #5 numeral!)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.bridge.qa_reset_bridge_state()
			mecha.bridge.cockpit_form_override = -1
			mecha.bridge.set_team_stations_deployed(true, true)
			mecha.bridge.set_bridge_state(true, false, 2)
			mecha.bridge.set_pilot_head_hidden(false)
			mecha.bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.NORMAL)
			mecha.bridge.aim_action_cutin_local(Vector3(-2.12, 1.42, -3.02), Vector3(0.24, 1.08, 1.35), 68.0, 0.0)
			mecha.bridge.cam_action_cutin.current = true
			hud.clear_voice_line()
		"c2f_form2b_volcanic_dark":
			# 6. Form 2B Robo VOLCANIC_DARK (`ep16_49s` / `ep16_59s` — dead-center symmetrical 4 CRTs, 'H' OFF, warm peach-apricot '\___/' blazing!)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			mecha.bridge.qa_reset_bridge_state()
			mecha.bridge.cockpit_form_override = -1
			mecha.bridge.manual_volcanic_dark = true
			mecha.bridge.set_team_stations_deployed(true, true)
			mecha.bridge.set_bridge_state(true, false, 2)
			mecha.bridge.set_pilot_head_hidden(false)
			mecha.bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.VOLCANIC_DARK)
			mecha.bridge.aim_action_cutin_local(Vector3(0.0, 1.28, -2.96), Vector3(0.0, 1.62, 2.00), 68.0, 0.0)
			mecha.bridge.cam_action_cutin.current = true
			hud.clear_voice_line()
		"cinema_day_street":
			# 1. Cinema Daytime Street-Level Hero + Upgraded HQ Plaza + Grounded Traffic + Backlit Foliage + Odaiba Clouds!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			world.set_cinema_backdrop_clean(false)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, false)
			player.global_position = Vector3(-16.0, 0.05, -24.0)
			player.rotation.y = deg_to_rad(-16.0); player.set_first_person(false)
			player.cam_yaw = deg_to_rad(-16.0); player.cam_pitch = deg_to_rad(4.0); player.cam_dist = 4.6
			player._cam_3p.make_current()
			player.set_drawn_sword_guard_pose()
			hud.clear_voice_line()
		"cinema_day_skyline":
			# 2. Cinema Daytime Wide 88.5m Robo + Rooftop Clutter + Low-Rise Infill + Analytic Curtain Glass + Height Haze!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			mecha.global_position = Vector3(0.0, 0.0, -118.0)
			mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			set_giant_boss_enabled(true, false, false)
			if world.giant_boss != null:
				world.giant_boss.global_position = Vector3(0.0, 0.0, -265.0)
			mecha.set_first_person(false)
			mecha.cam_yaw = deg_to_rad(32.0); mecha.cam_pitch = deg_to_rad(-6.5); mecha.cam_3p_dist = 136.0
			hud.clear_voice_line()
		"cinema_sunset_bay":
			# 3. 100% Unobstructed Golden Sunset Odaiba Waterfront: Sparkling Tokyo Bay + Foam + Parabolic Rainbow Bridge + Odaiba Far-Shore + Ferris Wheel + Crawler!
			world.set_light_mode(SpdHubWorld.LightMode.SUNSET, true)
			mecha.global_position = Vector3(238.0, 0.0, 118.0)
			mecha.rotation.y = deg_to_rad(-118.0)
			mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			_apply_mode(true, false, false)
			mecha.set_first_person(false)
			_spawn_qa_camera(Vector3(172.0, 26.0, 174.0), Vector3(448.0, 20.0, 162.0), 58.0)
			hud.clear_voice_line()
		"cinema_night_alert":
			# 4. Tokyo Bay Night Alert: Whole-Floor Lit Office Bands, Colored Neon Rooftop Signs, Pulsing Red Halos, Moving Car Headlights/Taillights & Lit Rainbow Bridge!
			world.set_light_mode(SpdHubWorld.LightMode.NIGHT, true)
			mecha.global_position = Vector3(0.0, 0.0, 26.0)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(true, false, true)
			mecha.alert_active = true
			mecha.set_first_person(false)
			_spawn_qa_camera(Vector3(-82.0, 34.0, -96.0), Vector3(14.0, 28.0, -245.0), 58.0)
			hud.clear_voice_line()
		"cinema_1p_cockpit":
			# 5. 1P Form 1A Crawler Cockpit Windshield Vista looking down Living Megalo Central Blvd!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			mecha.global_position = Vector3(0.0, 0.0, -48.0)
			mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			_apply_mode(true, false, false)
			mecha.bridge.cockpit_form_override = -1
			mecha.bridge.manual_volcanic_dark = false
			mecha.bridge.set_bridge_state(true, false, 1)
			mecha.bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.NORMAL)
			mecha.bridge.cam_1p_helm.position = Vector3(0.0, 1.62, -0.18)
			mecha.bridge.cam_1p_helm.look_at(mecha.bridge.to_global(Vector3(0.0, 1.18, -1.60)), Vector3.UP)
			mecha.bridge.cam_1p_helm.current = true
			mecha.bridge.set_pilot_head_hidden(true)
			hud.clear_voice_line()
		"cinema_squad_control":
			# 6. 5 DekaMachines Dynamic High-Speed Boulevard Action + Shuto Expressway + Control Physics Telemetry Self-Test!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if dekamachine_hangar != null:
				dekamachine_hangar.state = DekaMachineHangarSystem.State.SQUAD_5_VEHICLES
				dekamachine_hangar._squad_root.visible = true
				dekamachine_hangar.is_piloted_squad = true
				dekamachine_hangar.is_first_person = false
				dekamachine_hangar.lead_speed_mps = 34.0
				dekamachine_hangar.speed_kmh = 122.4
				dekamachine_hangar.lead_steer_rad = 0.22
				if dekamachine_hangar._vehicles.size() >= 5:
					var lp := Vector3(-4.0, 0.0, -136.0)
					dekamachine_hangar._vehicles[0].global_position = lp
					dekamachine_hangar._vehicles[0].rotation.y = deg_to_rad(6.0)
					for vi in range(1, 5):
						dekamachine_hangar._vehicles[vi].global_position = dekamachine_hangar.get_deployed_formation_pos(vi, lp, deg_to_rad(6.0))
						dekamachine_hangar._vehicles[vi].rotation.y = deg_to_rad(6.0)
				in_5squad_drive = true
				in_mecha = false
				dekamachine_hangar._cam_3p.make_current()
			print("CONTROLS_SELFTEST: foot_coyote=%s mecha_recenter=%s dekarobo_harmonic=%s squad_orbit_hold=%s" % [
				str(player.get("_coyote_timer") != null),
				str(mecha.get("_cam_orbit_idle_t") != null),
				str(dekaranger_robo.get("_cam_orbit_idle_t") != null),
				str(dekamachine_hangar.get("_mouse_orbit_hold_t") != null),
			])
			hud.clear_voice_line()
		"patstriker01_near_prompt":
			# QA 1: DekaRed #01 standing beside parked #01 PatStriker on HQ Plaza -> glowing boarding ring + clickable [E] button!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			_apply_hero_role("dekared")
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, false)
			if dekamachine_hangar != null:
				dekamachine_hangar.park_patstriker_solo_on_plaza()
			player.global_position = Vector3(-7.6, 0.05, -20.5)
			player.rotation.y = deg_to_rad(-82.0)
			player.set_first_person(false)
			player.cam_yaw = deg_to_rad(-62.0)
			player.cam_pitch = deg_to_rad(10.0)
			player.cam_dist = 7.4
			player._cam_3p.make_current()
			hud.clear_voice_line()
		"patstriker01_cockpit_1p":
			# QA 2: DekaRed #01 seated inside EXISTING PatStriker Cockpit (HELM_1P) driving #01 Solo down Megalo Central Blvd!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			_apply_hero_role("dekared")
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if dekamachine_hangar != null:
				dekamachine_hangar.park_patstriker_solo_on_plaza(Vector3(0.0, 0.0, -96.0), 0.0, true)
				_enter_5squad_drive_immediate(true)
				dekamachine_hangar.lead_speed_mps = 33.0
				dekamachine_hangar.speed_kmh = 118.8
				dekamachine_hangar.lead_steer_rad = 0.08
				dekamachine_hangar.alert_active = true
				if dekamachine_hangar.patstriker_cockpit != null:
					dekamachine_hangar.patstriker_cockpit.set_cam_mode(DekarangerRoboCockpit.CamMode.HELM_1P)
					dekamachine_hangar.patstriker_cockpit.set_cockpit_strobe(true, false)
					dekamachine_hangar.patstriker_cockpit.snap_to_driving_grip()
					dekamachine_hangar.patstriker_cockpit.step_cockpit(0.05, 0.88, -0.18, true, false, false, true, 6800.0, 6800.0, 100.0, 118.8, 291.0, "TUẦN TRA MEGALO", Vector3(0.15, 0.0, 0.35), 0.14)
					dekamachine_hangar._activate_camera()
			hud.clear_voice_line()
		"patstriker01_cockpit_toei":
			# QA 3: TOEI_HERO_FRONT reverse hero shot of DekaRed #01 gripping the steering wheel inside #01 PatStriker!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			_apply_hero_role("dekared")
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if dekamachine_hangar != null:
				dekamachine_hangar.park_patstriker_solo_on_plaza(Vector3(0.0, 0.0, -96.0), 0.0, true)
				_enter_5squad_drive_immediate(true)
				dekamachine_hangar.lead_speed_mps = 35.0
				dekamachine_hangar.speed_kmh = 126.0
				dekamachine_hangar.alert_active = true
				if dekamachine_hangar.patstriker_cockpit != null:
					dekamachine_hangar.patstriker_cockpit.set_cam_mode(DekarangerRoboCockpit.CamMode.TOEI_HERO_FRONT)
					dekamachine_hangar.patstriker_cockpit.set_cockpit_strobe(true, false)
					dekamachine_hangar.patstriker_cockpit.snap_to_driving_grip()
					dekamachine_hangar.patstriker_cockpit.step_cockpit(0.05, 0.92, 0.16, true, false, false, true, 6800.0, 6800.0, 100.0, 126.0, 291.0, "TURBO 155KM/H!", Vector3(-0.12, 0.0, 0.4), -0.10)
					dekamachine_hangar._activate_camera()
			hud.clear_voice_line()
		"patstriker01_grip_closeup":
			# QA 3B: Macro close-up of DekaRed's white-gloved hands, fingers & thumbs wrapping the 9-and-3 steering wheel bolsters!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			_apply_hero_role("dekared")
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if dekamachine_hangar != null:
				dekamachine_hangar.park_patstriker_solo_on_plaza(Vector3(0.0, 0.0, -96.0), 0.0, true)
				_enter_5squad_drive_immediate(true)
				dekamachine_hangar.lead_speed_mps = 24.0
				dekamachine_hangar.speed_kmh = 86.4
				dekamachine_hangar.alert_active = false
				if dekamachine_hangar.patstriker_cockpit != null:
					var ck := dekamachine_hangar.patstriker_cockpit
					ck.set_cam_mode(DekarangerRoboCockpit.CamMode.OVER_SHOULDER)
					ck.set_cockpit_strobe(false, false)
					ck.snap_to_driving_grip()
					ck.step_cockpit(0.05, 0.65, -0.20, false, false, false, false, 6800.0, 6800.0, 100.0, 86.4, -1.0, "TUẦN TRA MEGALO", Vector3.ZERO, 0.0)
					# Attach macro QA camera DIRECTLY to PatStriker cockpit so it moves 1:1 with the car!
					var mc := Camera3D.new()
					mc.name = "QA_GripMacroCam"
					mc.fov = 44.0
					mc.near = 0.03
					mc.far = 200.0
					ck.add_child(mc)
					mc.position = DekarangerRoboCockpit.b2l(-0.26, -0.14, 1.24)
					mc.look_at(ck._sw_piv.global_position + Vector3(0.0, 0.02, 0.0), Vector3.UP)
					mc.current = true
					if hud != null: hud.set_reticle_visible(false)
			hud.clear_voice_line()
		"patstriker01_drive_3p":
			# QA 4: 3P Chase Camera driving Solo #01 PatStriker down Megalo Central Blvd!
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			_apply_hero_role("dekared")
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if dekamachine_hangar != null:
				dekamachine_hangar.park_patstriker_solo_on_plaza(Vector3(0.0, 0.0, -96.0), 0.0, true)
				_enter_5squad_drive_immediate(false)
				dekamachine_hangar.is_first_person = false
				dekamachine_hangar._sync_patstriker_cockpit_mount()
				dekamachine_hangar.lead_speed_mps = 34.5
				dekamachine_hangar.speed_kmh = 124.2
				dekamachine_hangar.alert_active = true
				dekamachine_hangar.cam_yaw = deg_to_rad(14.0)
				dekamachine_hangar.cam_pitch = deg_to_rad(11.0)
				dekamachine_hangar.cam_dist = 20.5
				dekamachine_hangar._activate_camera()
			hud.clear_voice_line()
		"qa_settings_menu":
			world.set_light_mode(SpdHubWorld.LightMode.DAY, true)
			_apply_hero_role("dekamaster")
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, false, true)
			hud.set_settings_open(true, settings_mgr.to_dict(), "graphics")
			hud.clear_voice_line()
		_:
			push_error("UNKNOWN CLI PRESET: " + preset)


func _qa_lock_robo_pose(prefix: String, seek_t: float) -> void:
	## Zero-blend deterministic pose lock for CLI QA presets (cancels active crossfade so seek_t renders at 100% weight!)
	if mecha == null or mecha._robo_anim == null:
		return
	var an := GlbLoaderUtil.resolve_anim_name(mecha._robo_anim, prefix)
	if an != &"":
		mecha._robo_anim.stop(true)
		mecha._robo_anim.play(an, 0.0)
		mecha._robo_anim.seek(seek_t, true)
		mecha._robo_anim.advance(0.0)
		mecha._robo_anim.speed_scale = 0.0


func _spawn_qa_camera(pos: Vector3, target: Vector3, fov_deg: float) -> void:
	if hud != null:
		hud.set_reticle_visible(false)
	var c := Camera3D.new()
	c.name = "QA_City_Cam"
	c.fov = fov_deg
	c.near = 0.5
	c.far = MegaloCityLayout.CAMERA_FAR_WORLD
	add_child(c)
	c.global_position = pos
	c.look_at(target, Vector3.UP)
	c.current = true


func _apply_mode(pilot_mecha: bool, bridge_walk: bool, keep_hq_form: bool) -> void:
	if in_dekaranger_robo and dekaranger_robo != null:
		in_dekaranger_robo = false
		dekaranger_robo.set_piloted(false)
		if world != null and world.giant_boss != null:
			world.giant_boss.target_mecha = mecha
	if in_5squad_drive and dekamachine_hangar != null:
		in_5squad_drive = false
		dekamachine_hangar.set_squad_piloted(false)
	if in_patgyror_flight and dekamachine_hangar != null:
		in_patgyror_flight = false
		dekamachine_hangar.set_patgyror_piloted(false)
	in_mecha = pilot_mecha
	in_bridge_walk = (not pilot_mecha) and bridge_walk
	if player != null and player.has_method("set_elevator_ride_state"):
		player.set_elevator_ride_state(false, 0.0, 0.0)
	player.set_active_mode(not pilot_mecha)
	if pilot_mecha:
		mecha.set_piloted(true, keep_hq_form)
	else:
		mecha.set_piloted(false)
		mecha.set_bridge_walk_mode(in_bridge_walk)
		if in_bridge_walk and mecha.bridge != null:
			player.global_position = mecha.bridge.get_chair_stand_world_pos()
			player.rotation.y = mecha.rotation.y + deg_to_rad(14.0)
			player.cam_yaw = mecha.rotation.y + deg_to_rad(14.0)
			player.cam_pitch = deg_to_rad(-9.0)
			player.velocity = Vector3.ZERO
	world.set_alert_level(1.0 if mecha.alert_active else 0.0)


func _enter_5squad_drive_immediate(start_in_cockpit_1p: bool = false, veh_idx: int = -1) -> void:
	if dekamachine_hangar == null:
		return
	if dekamachine_hangar.state != DekaMachineHangarSystem.State.SQUAD_5_VEHICLES and dekamachine_hangar.state != DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO:
		return
	in_mecha = false
	in_bridge_walk = false
	in_dekaranger_robo = false
	in_patgyror_flight = false
	in_5squad_drive = true
	if player != null and player.has_method("set_elevator_ride_state"):
		player.set_elevator_ride_state(false, 0.0, 0.0)
	player.set_active_mode(false)
	mecha.set_piloted(false)
	mecha.set_bridge_walk_mode(false)
	if dekaranger_robo != null:
		dekaranger_robo.set_piloted(false)
	dekamachine_hangar.set_patgyror_piloted(false)
	dekamachine_hangar.set_squad_piloted(true, start_in_cockpit_1p, veh_idx)
	world.set_alert_level(1.0 if dekamachine_hangar.alert_active else 0.0)


func _enter_vehicle_by_index(veh_idx: int, start_in_cockpit_1p: bool = false) -> void:
	## Direct universal boarding/switching for ALL 5 DekaMachines (#01 PatStriker, #02 PatGyror, #03 PatRailer, #04 PatArmor, #05 PatSignaler)!
	if _transitioning or dekamachine_hangar == null or dekamachine_hangar.is_busy_transitioning() or (mecha != null and mecha.is_film_transform_active()):
		return
	var idx := clampi(veh_idx, 0, 4)
	if idx == 1:
		_enter_patgyror_flight()
		return
	if idx == 0 and not in_5squad_drive and not in_patgyror_flight:
		_enter_patstriker_01_drive(start_in_cockpit_1p)
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.COMBINED_ROBO_45M and dekaranger_robo != null:
		var rpos := dekaranger_robo.global_position
		var ryaw := dekaranger_robo.rotation.y
		if in_dekaranger_robo:
			in_dekaranger_robo = false
			dekaranger_robo.set_piloted(false)
		dekaranger_robo.set_combined_active(false)
		dekamachine_hangar.request_split_and_pilot_vehicle(idx, rpos, ryaw)
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		dekamachine_hangar.request_launch_and_pilot_vehicle(idx)
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO and idx != 0:
		dekamachine_hangar.promote_solo_to_5squad(idx)
	if in_5squad_drive and dekamachine_hangar.active_vehicle_idx == idx:
		var sp_same: Dictionary = DekaMachineHangarSystem.VEHICLE_SPECS[idx]
		hud.show_voice_line("%s · %s" % [str(sp_same["short"]), str(sp_same["pilot"])], "Đang lái %s! [LMB] %s · [Q] %s · [F] %s · [T] %s · [R] %s · [X] Tách Đội · [6/7/8/9/0] Đổi 5 Xe!" % [str(sp_same["short"]), str(sp_same["weapon"]), str(sp_same["special"]), str(sp_same["f_name"]), str(sp_same["t_name"]), str(sp_same["r_name"])], 4.8)
		return
	if in_5squad_drive or in_patgyror_flight:
		# Instant zero-delay switch across all 5 vehicles when already inside the 5-vehicle squad!
		if sfx:
			sfx.play_sfx("hq_cockpit_chime", -2.2, 0.0, 1.04 + float(idx) * 0.04)
		_enter_5squad_drive_immediate(start_in_cockpit_1p and idx == 0, idx)
		var sp_fast: Dictionary = DekaMachineHangarSystem.VEHICLE_SPECS[idx]
		hud.show_voice_line(
			"%s · %s" % [str(sp_fast["short"]), str(sp_fast["pilot"])],
			"Đã chuyển sang %s! [LMB] %s · [Q] %s · [F] %s · [T] %s · [R] %s · [X] Tách/Gom Đội · [6–0] Đổi 5 Xe!" % [
				str(sp_fast["short"]), str(sp_fast["weapon"]), str(sp_fast["special"]),
				str(sp_fast["f_name"]), str(sp_fast["t_name"]), str(sp_fast["r_name"])
			],
			4.6
		)
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_cockpit_chime", -2.2, 0.0, 1.04 + float(idx) * 0.04)
	hud.flash_transition(func():
		_enter_5squad_drive_immediate(start_in_cockpit_1p and idx == 0, idx)
		var sp_v: Dictionary = DekaMachineHangarSystem.VEHICLE_SPECS[idx]
		hud.show_voice_line(
			"%s · %s XUẤT KÍCH!" % [str(sp_v["short"]), str(sp_v["pilot"])],
			"Đã vào lái %s! [LMB] %s · [Q] %s · [F] %s · [T] %s · [R] %s · [X] Tách/Gom Đội · [6/7/8/9/0] Đổi 5 Xe!" % [
				str(sp_v["short"]), str(sp_v["weapon"]), str(sp_v["special"]),
				str(sp_v["f_name"]), str(sp_v["t_name"]), str(sp_v["r_name"])
			],
			5.4
		)
		_transitioning = false
	)


func _trigger_dual_mecha_sync() -> void:
	## [Shift+R] DUAL-MECHA CO-OP SYNC FINISHER: Coordinates 88.5m DekaBase Robo (Volcanic Buster) + 45m Dekaranger Robo (Justice Flash)!
	var dkr_ready := (dekaranger_robo != null and dekaranger_robo.combined_active)
	if not dkr_ready:
		if in_mecha and mecha != null:
			mecha.trigger_robo_full_burst_allout()
		elif in_dekaranger_robo and dekaranger_robo != null:
			dekaranger_robo.trigger_justice_flash()
		return
	if in_dekaranger_robo:
		dekaranger_robo.justice_charge = maxf(dekaranger_robo.justice_charge, 45.0)
		dekaranger_robo.trigger_justice_flash()
		if mecha != null:
			var was_mp := mecha.is_piloted
			mecha.is_piloted = true
			mecha.volcanic_charge = maxf(mecha.volcanic_charge, 60.0)
			mecha.trigger_form_ultimate_r()
			mecha.is_piloted = was_mp
	elif in_mecha:
		if mecha.form == DekaBaseMechaController.Form.ROBO and mecha.volcanic_charge >= 80.0:
			mecha.trigger_robo_full_burst_allout()
		else:
			mecha.volcanic_charge = maxf(mecha.volcanic_charge, 45.0)
			mecha.trigger_form_ultimate_r()
		dekaranger_robo.justice_charge = maxf(dekaranger_robo.justice_charge, 60.0)
		dekaranger_robo.trigger_justice_flash()
	else:
		return
	if sfx:
		sfx.play_sfx("spd_siren", -1.5, 0.0, 1.15)
	hud.show_voice_line(
		"SONG HỢP KÍCH 2 SIÊU ROBOT S.P.D. [SHIFT+R]!!",
		"DEKABASE ROBO 88.5M (VOLCANIC BUSTER) × DEKARANGER ROBO 45M (JUSTICE FLASH) — KHAI HỎA ĐỒNG BỘ CÔNG LÝ!!",
		5.2
	)


func _shutdown_5squad_and_45m() -> void:
	## [Shift+H] / Fleet Bar `[Shift+H] TẮT 5X`: cleanly turns off AI 5X & AI 45M, splits/docks all 5 vehicles back inside DekaBase B1 Hangar!
	if _transitioning or dekamachine_hangar == null or dekamachine_hangar.is_busy_transitioning() or (mecha != null and mecha.is_transforming()):
		return
	if in_5squad_drive or in_patgyror_flight or in_dekaranger_robo:
		_apply_mode(false, false, true)
		player.global_position = SpdHubWorld.PLAYER_SPAWN_POS
		player.rotation.y = 0.0; player.cam_yaw = 0.0
	unmanned_ai_master_enabled = false
	if dekaranger_robo != null:
		dekaranger_robo.set_wingman_ai(false)
		if dekaranger_robo.combined_active:
			dekaranger_robo.set_combined_active(false)
	dekamachine_hangar.set_unmanned_ai(false)
	dekamachine_hangar.auto_drive_ai_enabled = false
	dekamachine_hangar.formation_detached = false
	dekamachine_hangar.set_squad_piloted(false)
	dekamachine_hangar.set_patgyror_piloted(false)
	dekamachine_hangar._snap_docked_in_hangar(false)
	if sfx:
		sfx.play_sfx("hq_door_servo", -2.5, 0.02, 0.92)
	hud.show_voice_line("KHO 5 XE DEKAMACHINE [SHIFT+H]", "Đã tắt AI & thu hồi gọn toàn bộ 5 xe DekaMachine + Robo 45M về Hầm B1 DekaBase HQ!", 4.2)


func _enter_patstriker_01_drive(start_in_cockpit_1p: bool = true) -> void:
	## Boards #01 PatStriker directly into the existing film-accurate PatStriker Cockpit (1P) & lets DekaRed drive immediately!
	if _transitioning or dekamachine_hangar == null or dekamachine_hangar.is_busy_transitioning() or (mecha != null and mecha.is_transforming()):
		return
	if in_5squad_drive:
		if dekamachine_hangar.active_vehicle_idx != 0:
			_enter_5squad_drive_immediate(start_in_cockpit_1p, 0)
		elif start_in_cockpit_1p and not dekamachine_hangar.is_in_patstriker_cockpit_1p():
			dekamachine_hangar.toggle_camera_view()
		hud.show_voice_line("DEKARED #01 · BUỒNG LÁI PATSTRIKER #01", "Đang ngồi Buồng Lái Xe #01! [WASD] Chạy ngay · [Shift] Turbo 155km/h · [Space] Drift · [LMB] Song Pháo Mũi · [C] 3 Góc Buồng Lái · [V] 1P/3P · [Z/B] Đèn Chớp · [E] Xuống Xe!", 4.8)
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.COMBINED_ROBO_45M and dekaranger_robo != null:
		var rpos := dekaranger_robo.global_position
		var ryaw := dekaranger_robo.rotation.y
		if in_dekaranger_robo:
			in_dekaranger_robo = false
			dekaranger_robo.set_piloted(false)
		dekaranger_robo.set_combined_active(false)
		_pending_split_1p_cockpit = start_in_cockpit_1p
		dekamachine_hangar._pending_pilot_vehicle_idx = 0
		_set_mouse_capture(false)
		dekamachine_hangar.request_split_from_robo(rpos, ryaw, true, false)
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_cockpit_chime", -1.8, 0.0, 1.12)
		sfx.play_mecha_sfx("tf_ignition_boom", -5.5, 0.06, 1.16)
	hud.flash_transition(func():
		if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
			dekamachine_hangar.park_patstriker_solo_on_plaza(DekaMachineHangarSystem.PATSTRIKER_PLAZA_PARK_POS, 0.0, false)
		_enter_5squad_drive_immediate(start_in_cockpit_1p, 0)
		var is_solo_car := (dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO)
		hud.show_voice_line(
			"DEKARED #01 · LÊN XE PATSTRIKER #01!",
			"Đã vào Buồng Lái Xe Số 1 (%s)! [WASD] Lái ngay · [Shift] Turbo 155km/h · [Space] Drift · [LMB] Song Pháo · [C] Đổi 3 Góc Buồng Lái · [V] 1P/3P · [Z/B] Đèn Còi · [E] Xuống Xe!" % ("Chế Độ Solo" if is_solo_car else "Dẫn Đội 5 Xe"),
			5.6
		)
		_transitioning = false
	)


func _enter_patgyror_flight_immediate() -> void:
	if dekamachine_hangar == null:
		return
	in_mecha = false
	in_bridge_walk = false
	in_dekaranger_robo = false
	in_5squad_drive = false
	in_patgyror_flight = true
	if player != null and player.has_method("set_elevator_ride_state"):
		player.set_elevator_ride_state(false, 0.0, 0.0)
	player.set_active_mode(false)
	mecha.set_piloted(false)
	mecha.set_bridge_walk_mode(false)
	if dekaranger_robo != null:
		dekaranger_robo.set_piloted(false)
	dekamachine_hangar.set_squad_piloted(false)
	dekamachine_hangar.set_patgyror_piloted(true)
	world.set_alert_level(1.0 if dekamachine_hangar.alert_active else 0.0)


func _enter_patgyror_flight() -> void:
	## Hotkey [7] & Dock Button `[7] BAY #02`: Launches/splits/promotes if needed, then enters Playable #02 Pat Gyror VTOL Free-Flight & Aerial Combat!
	if _transitioning or dekamachine_hangar == null or dekamachine_hangar.is_busy_transitioning() or (mecha != null and mecha.is_film_transform_active()):
		return
	if in_patgyror_flight:
		hud.show_voice_line("DEKABLUE #02 · PAT GYROR VTOL", "Đang bay chiến đấu cơ #02 Pat Gyror! [WASD+Space/Ctrl] Bay 6-DOF · [Shift] Mach 295km/h · [LMB] Vulcan · [RMB] Khiên Phản Đòn · [Q] 6 Tên Lửa · [F] Còng Gyro Wapper · [X] Lộn 360° · [T] Đèn Quét · [R] GYRO STORM!", 4.8)
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		_set_mouse_capture(false)
		dekamachine_hangar.request_launch_and_pilot_patgyror()
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO:
		dekamachine_hangar.promote_solo_to_5squad(1)
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.COMBINED_ROBO_45M and dekaranger_robo != null:
		var rpos := dekaranger_robo.global_position
		var ryaw := dekaranger_robo.rotation.y
		if in_dekaranger_robo:
			in_dekaranger_robo = false
			dekaranger_robo.set_piloted(false)
		dekaranger_robo.set_combined_active(false)
		_set_mouse_capture(false)
		dekamachine_hangar.request_split_and_pilot_patgyror(rpos, ryaw)
		return
	if in_5squad_drive:
		if sfx:
			sfx.play_sfx("hq_cockpit_chime", -2.2, 0.0, 1.15)
		_enter_patgyror_flight_immediate()
		hud.show_voice_line("DEKABLUE #02 · PAT GYROR CẤT CÁNH!", "Đã chuyển sang máy bay #02 Pat Gyror! [Space/Ctrl] Lên/Xuống · [Shift] Mach 295km/h · [LMB/RMB/Q/F/X/T/R] 7 Chiêu Không Chiến · [Shift+X] Tách Đội!", 5.2)
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_cockpit_chime", -2.2, 0.0, 1.15)
	hud.flash_transition(func():
		_enter_patgyror_flight_immediate()
		hud.show_voice_line("DEKABLUE #02 · PAT GYROR CẤT CÁNH!", "Đã vào buồng lái máy bay #02 Pat Gyror! [Space/Ctrl] Lên/Xuống · [Shift] Mach 295km/h · [LMB] Vulcan · [RMB] Khiên Phản Đòn · [Q] 6 Tên Lửa · [F] Gyro Wapper · [X] Barrel Roll · [Shift+X] Tách Đội · [T] Đèn Quét · [R] GYRO STORM!", 5.6)
		_transitioning = false
	)


func _on_patgyror_flight_ready() -> void:
	_enter_patgyror_flight_immediate()
	hud.show_voice_line("DEKABLUE #02 · PAT GYROR CẤT CÁNH!", "5 Xe đã xuất kích! Đang điều khiển máy bay #02 Pat Gyror VTOL! [Space/Ctrl] Độ Cao · [Shift] Mach · [LMB/RMB/Q/F/X/T/R] 7 Chiêu Không Chiến!", 5.2)


func _exit_patgyror_flight() -> void:
	if _transitioning or not in_patgyror_flight or dekamachine_hangar == null:
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_door_servo", -4.2, 0.02)
	hud.flash_transition(func():
		var pp := dekamachine_hangar.get_patgyror_pos()
		var py := dekamachine_hangar.get_patgyror_yaw()
		var drop_p := Vector3(pp.x, 0.05, pp.z) + Vector3(-6.0, 0.0, 0.0).rotated(Vector3.UP, py)
		drop_p.y = 0.05
		_apply_mode(false, false, false)
		player.global_position = drop_p
		player.rotation.y = py
		player.cam_yaw = py
		player.velocity = Vector3.ZERO
		if dekamachine_hangar.auto_drive_ai_enabled:
			hud.show_voice_line("#02 PAT GYROR · AI TRỐNG LÁI TỰ ĐỘNG!", "Đã rời buồng lái #02 Pat Gyror — AI Trống Lái đang BẬT nên cả 5 xe tự động tuần tra & yểm trợ! ([Shift+7] để tắt/bật)", 4.6)
		else:
			hud.show_voice_line("#02 PAT GYROR VTOL", "Đã hạ cánh & rời buồng lái #02 Pat Gyror! Bấm [7] bay tiếp, [6] lái Đội 5 Xe, [Shift+7] bật AI Trống Lái hoặc [5] Thu hồi Kho!", 4.2)
		_transitioning = false
	)


func _exit_5squad_drive() -> void:
	if _transitioning or not in_5squad_drive or dekamachine_hangar == null:
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_door_servo", -4.5, 0.02)
	hud.flash_transition(func():
		var was_solo := (dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO)
		var lp := dekamachine_hangar.get_lead_vehicle_pos()
		var ly := dekamachine_hangar.get_lead_vehicle_yaw()
		var exit_pos := lp + Vector3(-5.8, 0.05, 0.0).rotated(Vector3.UP, ly)
		exit_pos.y = 0.05
		_apply_mode(false, false, false)
		player.global_position = exit_pos
		player.rotation.y = ly
		player.cam_yaw = ly
		player.velocity = Vector3.ZERO
		if dekamachine_hangar.auto_drive_ai_enabled:
			hud.show_voice_line("AI TRỐNG LÁI · TỰ ĐỘNG ĐIỀU KHIỂN!", "Đã xuống xe — AI Trống Lái đang BẬT nên %s tự động tuần tra & yểm trợ hỏa lực! ([Shift+7] để tắt/bật)" % ("#01 PatStriker" if was_solo else "Đội 5 Xe DekaMachine"), 4.6)
		elif was_solo:
			hud.show_voice_line("XE #01 PATSTRIKER · ĐÃ XUỐNG XE", "Đã rời Buồng Lái PatStriker #01! Tiến lại gần bấm [E] (hoặc [6]) lên lái tiếp, [Shift+7] bật AI Trống Lái, [5] Phóng cả 5 Xe!", 4.4)
		else:
			hud.show_voice_line("ĐỘI 5 XE DEKAMACHINE", "Đã xuống xe PatStriker #01! Bấm [E/6] lên lại Buồng Lái, [Shift+7] bật AI Trống Lái, [Backspace] Hợp Thể 45m, hoặc [5] Thu hồi Kho!", 4.2)
		_transitioning = false
	)


func _enter_dekaranger_robo_immediate() -> void:
	if dekaranger_robo == null or not dekaranger_robo.combined_active:
		return
	in_mecha = false
	in_bridge_walk = false
	in_5squad_drive = false
	in_patgyror_flight = false
	if dekamachine_hangar != null:
		dekamachine_hangar.set_squad_piloted(false)
		dekamachine_hangar.set_patgyror_piloted(false)
	in_dekaranger_robo = true
	player.set_active_mode(false)
	mecha.set_piloted(false)
	mecha.set_bridge_walk_mode(false)
	dekaranger_robo.set_piloted(true)
	if world != null and world.giant_boss != null:
		world.giant_boss.target_mecha = dekaranger_robo
	world.set_alert_level(1.0 if dekaranger_robo.alert_active else 0.0)


func _enter_dekaranger_robo() -> void:
	if _transitioning or dekaranger_robo == null or dekamachine_hangar == null:
		return
	if dekamachine_hangar.is_busy_transitioning() or (mecha != null and mecha.is_film_transform_active()):
		return
	# STRICT FILM RULE: Must open 5 Hangar Doors & launch 5 wheeled DekaMachines first before combining into 45m Robo!
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR or dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO:
		if in_5squad_drive:
			in_5squad_drive = false
			dekamachine_hangar.set_squad_piloted(false)
		_set_mouse_capture(false)
		dekamachine_hangar.request_open_hangar_and_launch(true, false, false)
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		if in_5squad_drive:
			_toggle_gattai_split()
		else:
			_transitioning = true
			if sfx:
				sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0)
			hud.flash_transition(func():
				_enter_5squad_drive_immediate()
				hud.show_voice_line("PATSTRIKER #01 + ĐỘI 5 XE", "Đang lái Đội 5 Xe DekaMachine! [WASD+Shift] Lái 148km/h · [C] HỢP THỂ 45M (GATTAI!) · [5/H] Thu hồi về Kho 01–05!", 4.8)
				_transitioning = false
			)
		return
	if in_dekaranger_robo:
		hud.show_voice_line("DEKARED #01 · DEKARANGER ROBO (45M)", "Siêu Nhân Đỏ #01 đang lái Dekaranger Robo (45m)! [V] Buồng Lái PatStriker 1P/3P · [C] Đổi 3 Góc Buồng Lái · [LMB] Kiếm · [Q] Pháo · [R] JUSTICE FLASH!", 4.6)
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_cockpit_chime", -2.0, 0.0)
		sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.15)
	hud.flash_transition(func():
		_enter_dekaranger_robo_immediate()
		hud.show_voice_line("DEKARED #01 · BUỒNG LÁI PATSTRIKER", "Siêu Nhân Đỏ #01 đã vào Buồng Lái Dekaranger Robo (45M · 5 Xe Hợp Thể)! [V] Vào/Ra Buồng Lái 1P · [C] Đổi 3 Góc Buồng Lái · [R] JUSTICE FLASH!", 5.2)
		_transitioning = false
	)


func _toggle_5squad_autodrive() -> void:
	## Clickable HUD Button `[Shift+5] AI 5X` & Hotkey `[Shift+5]`:
	## Toggles Deep Autonomous 5-Vehicle Self-Driving Boulevard Patrol + Tactical Combat Support AI (also works mid-flight in #02 PatGyror!).
	if dekamachine_hangar == null:
		return
	if in_patgyror_flight and dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		var want_g4 := not dekamachine_hangar.unmanned_ai_enabled
		dekamachine_hangar.set_unmanned_ai(want_g4, false)
		if sfx:
			sfx.play_sfx("hq_radar_ping" if want_g4 else "hq_console_beep", -2.5, 0.0, 1.12 if want_g4 else 0.90)
		hud.show_voice_line("AI 4 XE MẶT ĐẤT [Shift+5]", "Đội 4 Xe #01/#03/#04/#05 yểm trợ dưới mặt đất: %s! (Bạn vẫn tiếp tục lái #02 Pat Gyror tự do!)" % ("ĐÃ BẬT TỰ LÁI & KHAI HỎA!" if want_g4 else "ĐÃ TẮT (Đậu chờ)"), 4.2)
		return
	if dekamachine_hangar.auto_drive_ai_enabled or dekamachine_hangar._pending_autodrive_after_launch or dekamachine_hangar._pending_autodrive_after_split:
		dekamachine_hangar.set_auto_drive_ai(false)
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		var rpos := dekaranger_robo.global_position
		var ryaw := dekaranger_robo.rotation.y
		if in_dekaranger_robo:
			_apply_mode(false, false, false)
			player.global_position = rpos + Vector3(-16.0, 0.05, 8.0)
		dekaranger_robo.set_combined_active(false)
		dekamachine_hangar.request_split_from_robo(rpos, ryaw, false, false, true)
		return
	if in_5squad_drive:
		var lp := dekamachine_hangar.get_lead_vehicle_pos()
		var ly := dekamachine_hangar.get_lead_vehicle_yaw()
		_apply_mode(false, false, false)
		var out_p := lp + Vector3(-9.5, 0.05, 4.0).rotated(Vector3.UP, ly)
		out_p.y = 0.05
		player.global_position = out_p
		player.rotation.y = ly
		player.cam_yaw = ly
	var keep_robo := (mecha != null and mecha.form == DekaBaseMechaController.Form.ROBO)
	dekamachine_hangar.set_auto_drive_ai(true, keep_robo)


func _toggle_unmanned_ai_master() -> void:
	## Master Toggle `[Shift+7]` / HUD `[Shift+7] TỰ LÁI`:
	## Arms/Disarms Autonomous AI when nobody is piloting BOTH Dekaranger Robo 45M AND all 5 DekaMachines (#01..#05)!
	var currently_on := unmanned_ai_master_enabled or (dekaranger_robo != null and dekaranger_robo.unmanned_ai_enabled) or (mecha != null and mecha.unmanned_ai_enabled) or (dekamachine_hangar != null and dekamachine_hangar.unmanned_ai_enabled)
	var want := not currently_on
	unmanned_ai_master_enabled = want
	if mecha != null:
		mecha.set_unmanned_ai(want)
	if dekaranger_robo != null:
		dekaranger_robo.set_unmanned_ai(want)
	if dekamachine_hangar != null:
		dekamachine_hangar.set_unmanned_ai(want, false)
	if sfx:
		sfx.play_sfx("hq_radar_ping" if want else "hq_console_beep", -2.2, 0.0, 1.15 if want else 0.88)
	if want:
		hud.show_voice_line(
			"AI TỰ ĐỘNG KHI TRỐNG LÁI [Shift+7] · ĐÃ BẬT!",
			"DekaBase Robo 88.5M, DekaRanger Robo 45M & 5 Xe DekaMachine sẽ TỰ ĐỘNG phối hợp đánh Boss & tuần tra Megalo City mỗi khi không có người lái!",
			5.2
		)
	else:
		hud.show_voice_line(
			"AI TỰ ĐỘNG KHI TRỐNG LÁI [Shift+7] · ĐÃ TẮT!",
			"DekaBase Robo 88.5M, DekaRanger Robo 45M & 5 Xe DekaMachine đã tắt tự lái — khi trống lái sẽ dừng an toàn tại chỗ!",
			4.4
		)


func _handle_b1_bay_interact() -> bool:
	if dekamachine_hangar == null or player == null:
		return false
	var b1_bay := dekamachine_hangar.get_b1_nearest_bay_info(player.global_position)
	if b1_bay.is_empty():
		return false
	var bidx := int(b1_bay["bay_idx"])
	if bidx == 0:
		if not bool(b1_bay["parked_in_b1"]):
			dekamachine_hangar.recall_patstriker_solo_to_b1()
			hud.show_voice_line("KHOANG 01 · PATSTRIKER #01", "Đã đưa #01 PatStriker về Khoang 01 B1 — Cả 5 xe DekaMachine đã tụ hội đầy đủ! Bấm [E] lên lái hoặc [5] Xuất Kích 5 Xe!", 4.8)
		elif Input.is_key_pressed(KEY_SHIFT):
			_toggle_5bay_hangar()
		else:
			_enter_patstriker_01_drive(true)
	elif bidx == 1:
		_enter_patgyror_flight()
	else:
		if Input.is_key_pressed(KEY_SHIFT):
			var info := dekamachine_hangar.inspect_b1_bay_vehicle(bidx)
			hud.show_voice_line(str(info["title"]), str(info["body"]), 5.0)
		else:
			_enter_vehicle_by_index(bidx, false)
	return true


func _toggle_5bay_hangar() -> void:
	if dekamachine_hangar == null or dekamachine_hangar.is_busy_transitioning() or (mecha != null and mecha.is_film_transform_active()):
		return
	dekamachine_hangar.visible = true
	dekamachine_hangar.set_physics_process(true)
	# Reconcile any state desync if Dekaranger Robo 45M is visibly active on the plaza!
	if dekaranger_robo != null and dekaranger_robo.combined_active and dekamachine_hangar.state != DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		dekamachine_hangar.snap_combined_qa()
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR or dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO:
		if in_5squad_drive:
			in_5squad_drive = false
			dekamachine_hangar.set_squad_piloted(false)
		var keep_robo := (in_mecha and mecha != null and mecha.form == DekaBaseMechaController.Form.ROBO)
		_set_mouse_capture(false)
		dekamachine_hangar.request_open_hangar_and_launch(not keep_robo, false, false, keep_robo)
	elif dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		dekamachine_hangar.formation_detached = false
		dekamachine_hangar.auto_drive_ai_enabled = false
		if in_5squad_drive or in_patgyror_flight:
			var lp := dekamachine_hangar.get_patgyror_pos() if in_patgyror_flight else dekamachine_hangar.get_lead_vehicle_pos()
			_apply_mode(false, false, true)
			var base_p := mecha.global_position if mecha != null else DekaMachineHangarSystem.HANGAR_WORLD_POS
			player.global_position = Vector3(28.0, 0.05, 16.0) if lp.distance_to(base_p) < 85.0 else Vector3(lp.x - 8.0, 0.05, lp.z)
		_set_mouse_capture(false)
		dekamachine_hangar.request_recall_to_hangar()
	elif dekamachine_hangar.state == DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		var rpos := dekaranger_robo.global_position
		var ryaw := dekaranger_robo.rotation.y
		_ai_pending_after_gattai = false
		dekaranger_robo.set_wingman_ai(false)
		if in_dekaranger_robo:
			_apply_mode(false, false, true)
			player.global_position = Vector3(28.0, 0.05, 16.0)
		dekaranger_robo.set_combined_active(false)
		_set_mouse_capture(false)
		dekamachine_hangar.request_split_from_robo(rpos, ryaw, false, true)


func _toggle_gattai_split() -> void:
	if dekamachine_hangar == null or dekamachine_hangar.is_busy_transitioning() or (mecha != null and mecha.is_film_transform_active()):
		return
	dekamachine_hangar.visible = true
	dekamachine_hangar.set_physics_process(true)
	# Reconcile any state desync if Dekaranger Robo 45M is visibly active on the plaza!
	if dekaranger_robo != null and dekaranger_robo.combined_active and dekamachine_hangar.state != DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		dekamachine_hangar.snap_combined_qa()
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR or dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO:
		if in_5squad_drive:
			in_5squad_drive = false
			dekamachine_hangar.set_squad_piloted(false)
		# Strict Film Rule: opens 5 Hangar Doors & rolls 5 vehicles out FIRST, then chains straight into 3D Tokusou Gattai!
		_set_mouse_capture(false)
		dekamachine_hangar.request_combine_gattai(true)
	elif dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		_set_mouse_capture(false)
		dekamachine_hangar.request_combine_gattai(true)
	elif dekamachine_hangar.state == DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		var was_piloting := in_dekaranger_robo
		var rpos := dekaranger_robo.global_position
		var ryaw := dekaranger_robo.rotation.y
		_ai_pending_after_gattai = false
		dekaranger_robo.set_wingman_ai(false)
		if in_dekaranger_robo:
			in_dekaranger_robo = false
			dekaranger_robo.set_piloted(false)
		elif player != null and player.global_position.distance_to(Vector3(rpos.x, player.global_position.y, rpos.z)) < 18.0:
			# Keep on-foot hero cleanly outside #01 PatStriker's landing hull so hero is never trapped inside a split vehicle!
			var side_safe := Vector3(-22.0, 0.0, -8.0).rotated(Vector3.UP, ryaw)
			player.global_position = Vector3(rpos.x + side_safe.x, maxf(0.05, player.global_position.y), rpos.z + side_safe.z)
		dekaranger_robo.set_combined_active(false)
		dekamachine_hangar._pending_pilot_vehicle_idx = 0
		_set_mouse_capture(false)
		dekamachine_hangar.request_split_from_robo(rpos, ryaw, was_piloting, false)


func _on_dekamachine_gattai_completed(world_pos: Vector3, world_yaw: float, auto_pilot: bool) -> void:
	if dekaranger_robo == null:
		return
	dekaranger_robo.set_combined_active(true, world_pos, world_yaw, true)
	if _ai_pending_after_gattai or ((not auto_pilot) and (dekaranger_robo.unmanned_ai_enabled or unmanned_ai_master_enabled)):
		_ai_pending_after_gattai = false
		dekaranger_robo.set_wingman_ai(true)
		_restore_active_camera_after_hangar()
		hud.show_voice_line("DEKARANGER ROBO 45M · AI ĐỒNG MINH!", "Hợp thể hoàn tất! Dekaranger Robo 45m đã tự động kích hoạt AI tuần tra & bọc sườn chiến đấu!", 4.5)
	elif auto_pilot:
		_enter_dekaranger_robo_immediate()
		hud.show_voice_line("DEKARED #01 · HỢP THỂ 5 XE HOÀN TẤT!", "TOKUSOU GATTAI! 5 Xe Pat Striker · Pat Gyror · Pat Railer · Pat Armor · Pat Signaler! Bấm [V] vào Buồng Lái Siêu Nhân Đỏ #01 · [C] Đổi 3 Góc Buồng Lái · [R] JUSTICE FLASH!", 5.4)
	else:
		_restore_active_camera_after_hangar()


func _on_dekamachine_launch_completed(auto_pilot_squad: bool) -> void:
	if auto_pilot_squad:
		_enter_5squad_drive_immediate()
	else:
		_restore_active_camera_after_hangar()


func _on_dekamachine_state_changed(new_state: int, _lbl: String) -> void:
	if new_state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		in_5squad_drive = false
		in_patgyror_flight = false
		_restore_active_camera_after_hangar()


func _on_dekamachine_split_completed(_world_pos: Vector3, _world_yaw: float, auto_pilot_squad: bool) -> void:
	var want_1p := _pending_split_1p_cockpit
	_pending_split_1p_cockpit = false
	if auto_pilot_squad:
		_enter_5squad_drive_immediate(want_1p)
		hud.show_voice_line("ĐỘI HÌNH 5 XE DEKAMACHINE", "Đã tách thành 5 xe bánh lăn! [WASD+Shift] Lái #01–#05 · [6–0] Đổi 5 Xe · [Backspace / C] Hợp Thể 45m · [5 / H] Thu Hồi Về Kho!", 4.6)
	else:
		_restore_active_camera_after_hangar()


func _restore_active_camera_after_hangar() -> void:
	if in_dekaranger_robo and dekaranger_robo != null:
		dekaranger_robo.set_piloted(true)
	elif in_patgyror_flight and dekamachine_hangar != null:
		dekamachine_hangar.set_patgyror_piloted(true)
	elif in_5squad_drive and dekamachine_hangar != null:
		dekamachine_hangar.set_squad_piloted(true)
	elif in_mecha and mecha != null:
		mecha.set_piloted(true, mecha.form == DekaBaseMechaController.Form.HQ)
	elif player != null:
		player.set_active_mode(true)


func _exit_dekaranger_robo() -> void:
	if _transitioning or not in_dekaranger_robo or dekaranger_robo == null:
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_door_servo", -4.5, 0.02)
	hud.flash_transition(func():
		var exit_pos := dekaranger_robo.global_position + dekaranger_robo.global_transform.basis.x * -13.5 - dekaranger_robo.global_transform.basis.z * 8.0
		exit_pos.y = 0.05
		_apply_mode(false, false, false)
		player.global_position = exit_pos
		player.rotation.y = dekaranger_robo.rotation.y
		player.cam_yaw = dekaranger_robo.rotation.y
		player.velocity = Vector3.ZERO
		if dekaranger_robo.ai_wingman_enabled:
			hud.show_voice_line("DEKARANGER ROBO 45M · AI TRỐNG LÁI!", "Đã rời buồng lái — AI Trống Lái đang BẬT nên Dekaranger Robo 45m tự động tuần tra & chiến đấu! ([Shift+4]/[Shift+7] để tắt)", 4.6)
		else:
			hud.show_voice_line("DEKARANGER ROBO (45M)", "Đã rời buồng lái Dekaranger Robo! Bấm [4] lái lại, [Shift+4] AI 45M hoặc [Shift+7] AI Trống Lái tự động!", 4.0)
		_transitioning = false
	)


func _toggle_dekabase_88m_ai() -> void:
	if _transitioning or mecha == null:
		return
	if mecha.is_film_transform_active() or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
		return
	var want_ai := not (mecha.ai_wingman_enabled or mecha.unmanned_ai_enabled)
	mecha.set_unmanned_ai(want_ai)
	if hud != null and hud.has_method("set_dekabase_ai_indicator"):
		hud.set_dekabase_ai_indicator(want_ai)
	if sfx:
		sfx.play_sfx("hq_radar_ping" if want_ai else "hq_console_beep", -2.5, 0.0, 1.08 if want_ai else 0.90)
	if in_mecha and mecha.form == DekaBaseMechaController.Form.ROBO:
		hud.show_voice_line("AI TRỐNG LÁI ROBO 88M [Shift+3]", "AI Tự Đánh khi rời buồng lái Robo 88.5M: %s! %s" % [
			"ĐÃ BẬT SẴN!" if want_ai else "ĐÃ TẮT!",
			"Ngay khi bạn bấm [E/P] rời ghế, DekaBase Robo 88.5m sẽ tự động tuần tra & chiến đấu!" if want_ai else "Khi rời ghế, Robo 88.5m sẽ đứng chờ tại chỗ."
		], 4.2)
	elif want_ai and mecha.form != DekaBaseMechaController.Form.ROBO:
		hud.show_voice_line("AI ĐỒNG MINH 88M [Shift+3]", "Đã BẬT AI 88M! Đang biến hình DekaBase Robo 88.5m để tự động chiến đấu yểm trợ...", 4.2)
		_request_form_switch(DekaBaseMechaController.Form.ROBO)
	else:
		hud.show_voice_line("AI ĐỒNG MINH 88M [Shift+3]", "DekaBase Robo (88.5m) AI Tự Đánh: %s! %s" % [
			"ĐÃ XUẤT KÍCH!" if want_ai else "ĐÃ TẮT (Trực chiến)",
			"Đang tự động tuần tra & yểm trợ bằng Volcanic Buster, Anubicium Shield & Cận chiến!" if want_ai else "Đã chuyển về chế độ đứng chờ tại vị trí."
		], 4.2)


func _toggle_dekaranger_wingman() -> void:
	if _transitioning or dekaranger_robo == null:
		return
	if (mecha != null and mecha.is_film_transform_active()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
		return
	if in_dekaranger_robo:
		# Allow arming/disarming Unmanned Auto-AI while sitting inside the cockpit (activates seamlessly on exit!)
		var want_arm := not dekaranger_robo.unmanned_ai_enabled
		dekaranger_robo.set_unmanned_ai(want_arm)
		if sfx:
			sfx.play_sfx("hq_radar_ping" if want_arm else "hq_console_beep", -2.5, 0.0, 1.12 if want_arm else 0.90)
		hud.show_voice_line("AI TRỐNG LÁI ROBO 45M [Shift+4]", "AI Tự Lái khi rời buồng lái Robo 45M: %s! %s" % [
			"ĐÃ BẬT SẴN!" if want_arm else "ĐÃ TẮT!",
			"Ngay khi bạn bấm [E/P] rời ghế, Robo 45m sẽ tự động tuần tra & chiến đấu!" if want_arm else "Khi rời ghế, Robo 45m sẽ dừng trực chiến tại chỗ."
		], 4.2)
		return
	if dekamachine_hangar != null and dekamachine_hangar.state != DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		if dekaranger_robo.unmanned_ai_enabled:
			dekaranger_robo.set_unmanned_ai(false)
			if sfx: sfx.play_sfx("hq_console_beep", -2.5, 0.0, 0.90)
			hud.show_voice_line("AI ĐỒNG MINH 45M [Shift+4]", "Đã TẮT AI Trống Lái cho Dekaranger Robo 45M!", 3.4)
			return
		if in_5squad_drive or in_patgyror_flight:
			var out_p := dekamachine_hangar.get_patgyror_pos() if in_patgyror_flight else dekamachine_hangar.get_lead_vehicle_pos()
			_apply_mode(false, false, false)
			if player != null:
				player.global_position = Vector3(out_p.x - 10.0, 0.05, out_p.z + 6.0)
				player.velocity = Vector3.ZERO
		_ai_pending_after_gattai = true
		dekamachine_hangar.request_combine_gattai(false)
		return
	var want_ai := not (dekaranger_robo.ai_wingman_enabled or dekaranger_robo.unmanned_ai_enabled)
	dekaranger_robo.set_wingman_ai(want_ai)
	if sfx:
		sfx.play_sfx("hq_radar_ping" if want_ai else "hq_console_beep", -2.5, 0.0, 1.12 if want_ai else 0.90)
	hud.show_voice_line("AI ĐỒNG MINH 45M [Shift+4]", "Dekaranger Robo (45m) AI Đồng Minh & Trống Lái: %s! %s" % [
		"ĐÃ XUẤT KÍCH!" if want_ai else "ĐÃ TẮT (Trực chiến)",
		"Đang tự động tuần tra Megalo & yểm trợ bằng Signal Cannon, Kiếm Phán Quyết & Booster Slam!" if want_ai else "Đã chuyển về chế độ dừng chờ tại vị trí."
	], 4.2)


func _stand_up_from_chair() -> void:
	if _transitioning or not in_mecha or (mecha != null and mecha.is_transforming()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_radar_ping", -3.0, 0.0)
		sfx.play_sfx("hq_door_servo", -6.0, 0.03)
	hud.flash_transition(func():
		_apply_mode(false, true, mecha.form == DekaBaseMechaController.Form.HQ)
		var f_alt := "F5 HQ (48m)" if mecha.form == DekaBaseMechaController.Form.HQ else ("Crawler (39,5m)" if mecha.form == DekaBaseMechaController.Form.CRAWLER else "DekaBase Robo (75,5m)")
		var exit_tip := "Bước qua Cửa Cuốn bạc xuống Thang Máy Kính F1!" if mecha.form == DekaBaseMechaController.Form.HQ else "Đi tới Cửa Cuốn bạc bấm [E] để Đổ Bộ Mặt Đất hoặc tương tác Bệ #1–#3!"
		hud.show_voice_line("CẦU CHỈ HUY %s" % f_alt, "Chỉ huy đã rời ghế đi bộ trên Buồng Lái! Chế độ Tự Lái Ổn Định đang bật. %s" % exit_tip, 4.8)
		_transitioning = false
	)


func _sit_down_in_chair(keep_current_form: bool = true) -> void:
	if _transitioning or in_mecha or (mecha != null and mecha.is_transforming()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_radar_ping", -2.5, 0.0)
		sfx.play_sfx("hq_cockpit_chime", -3.0, 0.0)
		sfx.play_mecha_sfx("mecha_hydraulic", -5.5, 0.03, 1.08)
	hud.flash_transition(func():
		_apply_mode(true, false, keep_current_form)
		var spec: Dictionary = DekaBaseMechaController.FORM_SPECS[mecha.form]
		var spk := "DEKARED #01" if active_hero_role == "dekared" else "DEKAMASTER #100"
		hud.show_voice_line(spk, "Đã ngồi Ghế Chỉ Huy — Tiếp quản %s! [1/2/3] Đổi Dạng · [LMB/Q/Shift/R] Kỹ năng riêng · [E] Rời ghế!" % spec["short"], 4.2)
		_transitioning = false
	)


func _airdrop_to_street() -> void:
	if _transitioning or (mecha != null and mecha.is_transforming()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
		return
	_transitioning = true
	if sfx: sfx.play_sfx("hq_airdrop_chute", -1.5, 0.0)
	hud.flash_transition(func():
		_apply_mode(false, false, false)
		mecha.set_recall_beacon_visible(true)
		player.global_position = mecha.get_airdrop_ground_world_pos()
		player.rotation.y = mecha.rotation.y
		player.cam_yaw = mecha.rotation.y
		player.velocity = Vector3.ZERO
		if sfx: sfx.play_sfx("dm_land", -2.5, 0.03)
		var w_hint := "[Q] Rút Song Súng D-Magnum chiến đấu" if active_hero_role == "dekared" else "[Q] Rút D-Sword Vega chiến đấu"
		hud.show_voice_line("ĐỔ BỘ S.P.D.", "Đã đổ bộ xuống mặt đường cạnh chân %s! %s · Đứng vào Vòng Cyan bấm [E] quay lại Cầu Chỉ Huy hoặc [H] thu hồi về HQ!" % [DekaBaseMechaController.FORM_SPECS[mecha.form]["short"], w_hint], 5.2)
		_transitioning = false
	)


func _recall_mecha_to_hq_hub() -> void:
	if _transitioning or (mecha != null and mecha.is_transforming()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0)
		sfx.play_mecha_sfx("mecha_steam_vent", -2.5, 0.03)
		sfx.play_mecha_sfx("transform_lock_clank", -2.0, 0.02)
	hud.flash_transition(func():
		mecha.global_position = SpdHubWorld.MECHA_PARK_POS
		mecha.rotation = Vector3.ZERO
		mecha.set_form(DekaBaseMechaController.Form.HQ, true)
		mecha.set_recall_beacon_visible(false)
		_apply_mode(false, false, true)
		player.global_position = mecha.hq_interior.get_rear_hub_door_world_pos()
		player.rotation.y = 0.0; player.cam_yaw = 0.0
		hud.show_voice_line("CĂN CỨ DEKABASE HQ", "Đã thu hồi DekaBase về Quảng trường Hub S.P.D. — Bước thẳng vào Hậu Cổng F1 (Thang bộ / Thang máy lên F5)!", 4.2)
		_transitioning = false
	)


func _on_dummy_damaged(dummy: TrainingDummy, amount: float, _hit_pos: Vector3, atk_name: String, killed: bool) -> void:
	hud.register_hit(amount, atk_name, killed)
	if killed and dummy.preset == TrainingDummy.Preset.GIANT_MECHANOID:
		if sfx:
			sfx.play_mecha_sfx("explosion_giant", 0.8, 0.02)
		if in_mecha and mecha.form == DekaBaseMechaController.Form.ROBO:
			mecha.trigger_robo_hero_salute()
		elif in_dekaranger_robo and dekaranger_robo != null:
			dekaranger_robo.trigger_rollcall()
		elif sfx:
			sfx.play_voice("vo_gotchu", 0.8, true)
		if ai_director != null:
			ai_director.on_giant_boss_killed()
	# Auto-activate reactive Dragon Boss AI once player engages the 82m Daijinryuu!
	if dummy.preset == TrainingDummy.Preset.GIANT_MECHANOID and not dummy.combat_ai_enabled and _cli_preset == "":
		dummy.combat_ai_enabled = true
		if sfx: sfx.play_sfx("spd_siren", -2.0, 0.0)
		var g_hint := "giữ [RMB] Chắn Phản Đòn Dekaranger Robo 45m!" if in_dekaranger_robo else "bật [Q] Khiên HQ hoặc giữ [Shift] Chắn Giáp DekaBase Robo!"
		hud.show_voice_line("CẢNH BÁO RADAR S.P.D.", "Đại Thần Long Daijinryuu 82m đã nổi giận & chuẩn bị PHUN LỬA! Canh tia cảnh báo %s" % g_hint, 4.5)


func _on_alienizer_damaged(_u: Node3D, amount: float, atk_name: String, killed: bool) -> void:
	hud.register_hit(amount, atk_name, killed)


func _on_judgement_started(tgt: Node3D) -> void:
	_judge_active = true
	_judge_spinning = true
	_judge_timer = 0.0
	_judge_tick_cd = 0.0
	_judge_show_x = true
	_judge_hold_t = 0.0
	_judge_target = tgt
	hud.update_judgement_overlay(true, true, true, "ĐANG KẾT NỐI TÒA ÁN TỐI CAO VŨ TRỤ... (O / X)")


func _on_episode_phase2() -> void:
	set_giant_boss_enabled(true, true, false)
	mecha.alert_active = true
	world.set_alert_level(1.0)
	if sfx:
		sfx.play_sfx("spd_siren", -1.5, 0.0)
		sfx.play_voice("vo_hq_evac_en", 0.5, true)
	hud.show_voice_line("! PHA 2 TẬP PHIM DEKARANGER !", "QUÁI VẬT ĐÃ HÓA KHỔNG LỒ 75M NGOÀI ĐẠI LỘ! Vào Cửa Nhỏ HQ lên Buồng Lái F5 hoặc bấm [P] + [3] ROBO dứt điểm bằng VOLCANIC BUSTER!", 6.5)


func set_monsters_enabled(on: bool, announce: bool = true) -> void:
	"""Pass 10 Gameplay Control: Independently toggle ALL small Alienizer monsters (Arena Anaroids + Active Waves)."""
	monsters_enabled = on
	if world != null:
		world.set_monsters_enabled(on)
	if not on:
		hud.hide_episode_clear()
		if ai_director != null and ai_director.mode != AlienizerAiDirector.GameMode.SANDBOX:
			if ai_director.mode == AlienizerAiDirector.GameMode.HYAKUNIN_100 or ai_director.episode_phase < 2:
				ai_director.start_sandbox()
			else:
				ai_director.clear_all_enemies()
		if player != null and is_instance_valid(player.lock_target) and player.lock_target != world.giant_boss:
			player.lock_target = null
		if sfx and announce:
			sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.88)
	else:
		if sfx and announce:
			sfx.play_sfx("hq_radar_ping", -3.0, 0.0, 1.08)
	if announce:
		hud.show_voice_line("ĐIỀU KHIỂN QUÁI ALIENIZER [F7]", "Quái Alienizer bộ chiến: %s! %s" % [
			"ĐÃ BẬT" if on else "ĐÃ TẮT (Hòa bình)",
			"Đội Anaroid đã xuất hiện tại Bãi Tập · Bấm [F2] Tập Phim hoặc [F3] 1 vs 100 để mở đợt lớn!" if on else "Đã dọn sạch toàn bộ quái nhỏ & tia laze để khám phá tự do!"
		], 3.8)


func _sync_city_mode_flags(is_neo: bool) -> void:
	if dekamachine_hangar != null:
		dekamachine_hangar.is_neo_city_active = is_neo
	if mecha != null:
		mecha.is_neo_city = is_neo
	if dekaranger_robo != null:
		dekaranger_robo.is_neo_city = is_neo
	if ai_director != null:
		ai_director.is_neo_city = is_neo
	if world != null and is_instance_valid(world.giant_boss):
		world.giant_boss.is_neo_city = is_neo


func _clamp_actor_for_city(pos: Vector3, is_neo: bool, margin: float = 16.0, allow_bay: bool = false) -> Vector3:
	var out := MegaloCityLayout.clamp_playable_position(pos, is_neo, margin, allow_bay)
	if is_neo and out.z > -505.0 and absf(out.x) > 60.0 and absf(out.x) < 275.0:
		out.x = clampf(out.x, -46.0, 46.0) if absf(out.x) < 155.0 else signf(out.x) * 285.0
		out = MegaloCityLayout.clamp_playable_position(out, true, margin, allow_bay)
	return out


func set_giant_boss_enabled(on: bool, enable_ai: bool = true, announce: bool = true) -> void:
	"""Pass 10 Gameplay Control: Independently toggle the 75m Giant Mechanoid Robot Boss."""
	giant_boss_enabled = on
	if world != null:
		world.set_giant_boss_enabled(on, enable_ai)
	_sync_city_mode_flags(world != null and world.is_neo_city_active())
	if not on:
		_boss_warning_text = ""
		if ai_director != null and ai_director.mode == AlienizerAiDirector.GameMode.EPISODE and ai_director.episode_phase == 2:
			ai_director.start_sandbox()
		if mecha != null:
			mecha._cached_boss = null
			if mecha.alert_active:
				mecha.alert_active = false
				world.set_alert_level(0.0)
		if player != null and player.lock_target == world.giant_boss:
			player.lock_target = null
		if sfx and announce:
			sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.84)
	else:
		if sfx and announce:
			sfx.play_sfx("spd_siren", -2.5, 0.0)
	if announce:
		hud.show_voice_line("ĐIỀU KHIỂN BOSS RỒNG 82M [F8]", "Đại Thần Long Daijinryuu (82m): %s! %s" % [
			"ĐÃ XUẤT HIỆN" if on else "ĐÃ TẮT (An toàn)",
			"Quái Boss Rồng 82m (di chuyển dậm đất + phun lửa 3D) đã xuất hiện ngoài Đại lộ! Bấm [P] + [3] xuất kích!" if on else "Đã thu hồi Đại Thần Long Daijinryuu khỏi Đại lộ Megalo City!"
		], 4.0)


func set_peaceful_mode() -> void:
	set_monsters_enabled(false, false)
	set_giant_boss_enabled(false, false, false)
	if sfx:
		sfx.play_sfx("hq_cockpit_chime", -4.5, 0.0, 0.96)
	hud.show_voice_line("CHẾ ĐỘ HÒA BÌNH S.P.D.", "Đã TẮT toàn bộ Quái Alienizer & Robot Khổng Lồ 75m! Bấm [F7] bật Quái hoặc [F8] bật Boss 75m bất cứ lúc nào!", 4.2)


func _on_mode_cleared(mode_title: String, rank: String, elapsed_s: float, kills: int) -> void:
	if in_mecha or in_bridge_walk or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight:
		_apply_mode(false, false, false)
	player.trigger_victory_sheath()
	if sfx: sfx.play_sfx("dr_henshin" if active_hero_role == "dekared" else "henshin", -1.0)
	hud.show_episode_clear(mode_title, rank, elapsed_s, kills, player.deflected_count, active_hero_role)
	_set_mouse_capture(false)


func _on_transform_finished(new_form: int) -> void:
	hud.set_cinema_mode(false)
	hud.set_transform_director_bar(false)
	hud.set_ruby_flash(0.0)
	if not in_mecha and player != null:
		player.set_active_mode(true)
		if in_bridge_walk and mecha != null and mecha.bridge != null:
			player.global_position = mecha.bridge.get_chair_stand_world_pos()
			player.velocity = Vector3.ZERO
	if new_form == DekaBaseMechaController.Form.HQ:
		hud.show_voice_line("CĂN CỨ DEKABASE HQ", "Đã thu hồi hoàn tất Dạng 1 HQ (68m) — Toàn bộ Nội thất 5 Tầng & Cửa Nhỏ mặt đất đã mở lại!", 3.8)


func _reset_mecha_to_hq_park() -> void:
	if mecha == null:
		return
	mecha.global_position = SpdHubWorld.MECHA_PARK_POS
	mecha.rotation = Vector3.ZERO
	mecha.velocity = Vector3.ZERO
	mecha.set_form(DekaBaseMechaController.Form.HQ, true)
	mecha.set_recall_beacon_visible(false)


func _request_form_switch(target_form: int) -> void:
	if _transitioning or mecha == null or mecha.is_transforming():
		return
	if dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning():
		return
	var tgt := clampi(target_form, DekaBaseMechaController.Form.HQ, DekaBaseMechaController.Form.ROBO)
	if in_dekaranger_robo or in_patgyror_flight or in_5squad_drive:
		# Pass keep_hq_form=true so entering DekaBase doesn't do an unwanted HQ->ROBO step before switching to CRAWLER!
		_apply_mode(true, false, true)
		if tgt != mecha.form:
			_set_mouse_capture(false)
			mecha.set_form(tgt, false)
		return
	if tgt == mecha.form:
		return
	if not in_mecha and not in_bridge_walk:
		# Commander triggers transformation remotely from outside HQ on foot (relative to mecha's live world position!)
		var safe_standoff := mecha.to_global(Vector3(-7.63, 0.05, -50.0))
		safe_standoff.y = 0.05
		if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_inside_hq(player.global_position):
			player.global_position = safe_standoff
			player.velocity = Vector3.ZERO
		if tgt != DekaBaseMechaController.Form.HQ and player.global_position.distance_to(mecha.global_position) < 46.0:
			player.global_position = safe_standoff
			player.rotation.y = mecha.rotation.y + PI; player.cam_yaw = mecha.rotation.y + PI; player.cam_pitch = deg_to_rad(22.0)
			player.velocity = Vector3.ZERO
		player.trigger_emergency_henshin()
	elif in_bridge_walk and player != null:
		# Hide & freeze walking commander while bridge seated pilot performs Beat 0/4 cutscene (prevents duplicate commander!)
		player.set_active_mode(false)
	_set_mouse_capture(false)
	mecha.set_form(tgt, false)
	if in_bridge_walk and player != null and mecha.bridge != null:
		player.global_position = mecha.bridge.get_chair_stand_world_pos()
		player.velocity = Vector3.ZERO


func _on_boss_warning(active: bool, time_left: float) -> void:
	if active:
		if _boss_warning_text == "" and sfx:
			sfx.play_mecha_sfx("boss_charge", -1.5, 0.0)
			sfx.play_sfx("hq_radar_ping", -3.0, 0.0)
		if in_dekaranger_robo:
			_boss_warning_text = "! CẢNH BÁO: RỒNG THẦN DAIJINRYUU 82M SẮP PHUN LỬA (%.1fs)! GIỮ [RMB] CHẮN GIÁP 45M · [T] FLASH CẮT ĐÒN! !" % time_left
		else:
			_boss_warning_text = "! CẢNH BÁO: RỒNG THẦN DAIJINRYUU 82M SẮP PHUN LỬA (%.1fs)! [Q] KHIÊN HQ · [Shift] CHẮN GIÁP ROBO · NÉ! !" % time_left
	else:
		_boss_warning_text = ""


func _on_boss_fired_plasma(dmg: float, origin: Vector3) -> void:
	if sfx: sfx.play_mecha_sfx("mecha_cannon", -2.5, 0.04, 0.85)
	if in_patgyror_flight and dekamachine_hangar != null:
		dekamachine_hangar.take_patgyror_damage(dmg, origin)
	elif in_5squad_drive and dekamachine_hangar != null:
		dekamachine_hangar.take_squad_damage(dmg, origin)
	elif (in_dekaranger_robo or (world != null and world.giant_boss != null and world.giant_boss.target_mecha == dekaranger_robo)) and dekaranger_robo != null and dekaranger_robo.combined_active:
		dekaranger_robo.take_mecha_damage(dmg, origin)
	else:
		mecha.take_mecha_damage(dmg, origin)


func _on_boss_stomp_quake(origin: Vector3, intensity: float) -> void:
	## Distance-attenuated 82m Kaiju Dragon earthquake felt across Megalo Boulevard & inside DekaBase 6-DOF Bridge!
	if sfx:
		sfx.play_mecha_sfx("mecha_step", -3.5, 0.08, 0.72)
	if player != null and not in_mecha:
		var dist_p := player.global_position.distance_to(origin)
		if dist_p < 220.0:
			var att_p := pow(1.0 - clampf(dist_p / 220.0, 0.0, 1.0), 1.35)
			player.shake_strength = maxf(player.shake_strength, 0.62 * intensity * att_p)
	if mecha != null:
		var dist_m := mecha.global_position.distance_to(origin)
		if dist_m < 280.0:
			var att_m := pow(1.0 - clampf(dist_m / 280.0, 0.0, 1.0), 1.35)
			mecha.shake_strength = maxf(mecha.shake_strength, 0.34 * intensity * att_m)
			if mecha.bridge != null:
				mecha.bridge.apply_bridge_impulse(
					Vector3(0.0, -0.36 * intensity * att_m, 0.14 * intensity * att_m),
					Vector3(-5.2 * intensity * att_m, 0.0, randf_range(-6.0, 6.0) * intensity * att_m),
					false,
					0.0
				)
	if dekaranger_robo != null and dekaranger_robo.combined_active:
		var dist_dr := dekaranger_robo.global_position.distance_to(origin)
		if dist_dr < 240.0:
			var att_dr := pow(1.0 - clampf(dist_dr / 240.0, 0.0, 1.0), 1.35)
			dekaranger_robo.shake_strength = maxf(dekaranger_robo.shake_strength, 0.38 * intensity * att_dr)
			if dekaranger_robo.cockpit != null and in_dekaranger_robo and dekaranger_robo.is_first_person:
				dekaranger_robo.cockpit.trigger_combat_impulse("footstep_l", 0.55 * intensity * att_dr)


func _on_cinema_beat(wash_col: Color, wash_strength: float, sky_dim: float, hold_s: float, bloom_boost: float, letterbox: bool) -> void:
	if world != null and world.has_method("trigger_cinema_beat"):
		world.trigger_cinema_beat(wash_col, wash_strength, sky_dim, hold_s, bloom_boost)
	if hud != null and hud.has_method("trigger_action_cinema_bars"):
		if hold_s <= 0.0:
			hud.trigger_action_cinema_bars(0.0)
		elif letterbox:
			hud.trigger_action_cinema_bars(hold_s)


func _on_mecha_damaged(dmg: float, label: String) -> void:
	if dmg <= 1.0:
		hud.register_hit(0.0, label, false)
		hud.flash_screen_feedback(Color(1.0, 0.86, 0.22), 0.34)
		hud.trigger_hitmarker(true)
	elif label.find("SIÊU GIÁP") >= 0 or label.find("CHỐNG NGÃ") >= 0:
		hud.register_hit(dmg, label, false)
		hud.flash_screen_feedback(Color(0.24, 0.88, 1.0), 0.24)
	else:
		hud.flash_screen_feedback(Color(1.0, 0.18, 0.12), clampf(dmg / 900.0, 0.16, 0.38))


func _on_mecha_ground_quake(origin: Vector3, intensity: float) -> void:
	## Distance-attenuated 12,600-ton street earthquake felt by DekaMaster when standing near a moving/stomping DekaBase!
	if not in_mecha and player != null:
		var dist := player.global_position.distance_to(origin)
		if dist < 170.0:
			var atten := pow(1.0 - clampf(dist / 170.0, 0.0, 1.0), 1.45)
			player.shake_strength = maxf(player.shake_strength, 0.55 * intensity * atten)


func _toggle_day_night() -> void:
	var lbl := world.cycle_light_mode()
	hud.show_voice_line("ÁNH SÁNG MEGALO CITY", "Đã chuyển sang chế độ: %s! (Bấm [L] hoặc [Shift+N] đổi chu kỳ 24H)" % lbl, 3.6)


func _toggle_tactical_map() -> void:
	var open := not hud.is_tactical_map_open()
	hud.set_tactical_map_open(open)
	if sfx: sfx.play_sfx("hq_radar_ping", -4.0, 0.0, 1.10 if open else 0.90)
	if open:
		_set_mouse_capture(false)


func _on_map_teleport(district_id: String, world_pos: Vector3) -> void:
	if _transitioning:
		return
	hud.set_tactical_map_open(false)
	if sfx: sfx.play_sfx("hq_console_beep", -3.0, 0.0)
	var dst_name := "TỌA ĐỘ (%d, %d)" % [int(world_pos.x), int(world_pos.z)]
	var tp_pos := world_pos
	var is_neo := (world != null and world.is_neo_city_active())
	if district_id == "BOSS_82M":
		dst_name = "CHIẾN TRƯỜNG BOSS RỒNG 82M"
		if world != null and is_instance_valid(world.giant_boss):
			if not giant_boss_enabled:
				set_giant_boss_enabled(true, true, false)
			tp_pos = world.giant_boss.global_position + Vector3(0.0, 0.0, 115.0)
		else:
			tp_pos = SpdHubWorld.GIANT_BOSS_POS + Vector3(0.0, 0.0, 115.0)
	else:
		for d in MegaloCityLayout.DISTRICTS:
			if str(d["id"]) == district_id:
				dst_name = str(d["name"])
				tp_pos = d["tp_mecha"] if (in_mecha or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight) else d["tp_foot"]
				break
	if not is_neo and not in_patgyror_flight and MegaloCityLayout.is_in_bay(tp_pos.x, tp_pos.z):
		hud.show_voice_line("BẢN ĐỒ S.P.D.", "Điểm chọn nằm ngoài mặt nước Vịnh Megalo — hãy chọn đất liền, các Khu vực, hoặc dùng #02 Pat Gyror bay qua Vịnh!", 3.6)
		return
	tp_pos = _clamp_actor_for_city(tp_pos, is_neo, 18.0, in_patgyror_flight)
	if district_id == "BOSS_82M" and world != null and is_instance_valid(world.giant_boss):
		var bp := MegaloCityLayout.clamp_boss_position(world.giant_boss.global_position, is_neo)
		world.giant_boss.global_position.x = bp.x
		world.giant_boss.global_position.z = bp.z
		tp_pos = _clamp_actor_for_city(world.giant_boss.global_position + Vector3(0.0, 0.0, 115.0), is_neo, 18.0, in_patgyror_flight)
	_transitioning = true
	hud.flash_transition(func():
		if in_patgyror_flight and dekamachine_hangar != null and dekamachine_hangar._vehicles.size() >= 2:
			var v2: Node3D = dekamachine_hangar._vehicles[1]
			v2.global_position = Vector3(tp_pos.x, maxf(24.0, v2.global_position.y), tp_pos.z)
			dekamachine_hangar.pg_vel = Vector3.ZERO
		elif in_5squad_drive and dekamachine_hangar != null and not dekamachine_hangar._vehicles.is_empty():
			dekamachine_hangar.teleport_squad_to(tp_pos)
		elif in_dekaranger_robo and dekaranger_robo != null:
			dekaranger_robo.global_position = Vector3(tp_pos.x, 0.0, tp_pos.z)
			dekaranger_robo.velocity = Vector3.ZERO
		elif in_mecha:
			if district_id == "S01":
				mecha.global_position = SpdHubWorld.MECHA_PARK_POS
				mecha.rotation = Vector3.ZERO
			else:
				if mecha.form == DekaBaseMechaController.Form.HQ:
					mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
				mecha.global_position = Vector3(tp_pos.x, 0.0, tp_pos.z)
				mecha.velocity = Vector3.ZERO
		else:
			if in_bridge_walk:
				_apply_mode(false, false, false)
			player.global_position = Vector3(tp_pos.x, 0.08, tp_pos.z)
			player.velocity = Vector3.ZERO
		hud.show_voice_line("ĐIỀU ĐỘNG %s" % ("NEO CITY 2099" if is_neo else "MEGALO CITY"), "Đã triển khai tới %s!" % dst_name, 3.6)
		_transitioning = false
	)


func _on_qa_action(aid: String) -> void:
	if _role_hub_active:
		const ROLE_HUB_SAFE_ACTIONS := [
			"toggle_settings", "test_audio_sfx", "toggle_day_night", "toggle_city_map",
			"toggle_monsters", "toggle_giant_boss", "toggle_film_grade", "toggle_controls_help",
			"open_role_hub", "toggle_bgm", "toggle_auto_24h",
		]
		if not ROLE_HUB_SAFE_ACTIONS.has(aid):
			if hud != null:
				hud.show_voice_line("TRUNG TÂM CHỌN NHÂN VẬT", "Bấm nút XUẤT KÍCH trước khi kích hoạt lệnh tác chiến / phương tiện!", 2.8)
			return
	match aid:
		"form_switch_0":
			_request_form_switch(DekaBaseMechaController.Form.HQ)
		"form_switch_1":
			_request_form_switch(DekaBaseMechaController.Form.CRAWLER)
		"form_switch_2":
			_request_form_switch(DekaBaseMechaController.Form.ROBO)
		"pilot_dekaranger_45m":
			_enter_dekaranger_robo()
		"pilot_patgyror_02":
			_enter_patgyror_flight()
		"board_patstriker_01":
			_enter_patstriker_01_drive(true)
		"b1_bay_interact":
			_handle_b1_bay_interact()
		"teleport_b1":
			if _transitioning or (mecha != null and mecha.is_film_transform_active()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
				return
			if in_mecha or in_bridge_walk or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight:
				_apply_mode(false, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation = Vector3.ZERO
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			mecha.set_recall_beacon_visible(false)
			if dekamachine_hangar != null and dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO:
				dekamachine_hangar.recall_patstriker_solo_to_b1()
			if mecha.hq_interior != null:
				mecha.hq_interior.snap_elevator_to_floor(HqWalkableInterior.FLOOR_IDX_B1)
				player.global_position = mecha.hq_interior.get_b1_concourse_world_pos()
			player.velocity = Vector3.ZERO
			player.rotation.y = 0.0; player.cam_yaw = 0.0; player.cam_pitch = -0.06; player.cam_dist = 4.4
			player.set_first_person(false)
			if dekamachine_hangar != null:
				dekamachine_hangar.set_observer_world_pos(player.global_position, player.global_position)
			hud.show_voice_line("TẦNG HẦM B1 · KHO 5 XE (-11M)", "Chào mừng tới Hầm Ngầm B1! Đi lại gần từng xe #01–#05 bấm [E] kiểm tra / lái / cất cánh · [Giữ Alt] xoay camera 360° · [5] Phóng 5 Xe!", 5.2)
		"skill_car_lmb":
			if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_patstriker_nose_blaster()
		"skill_car_q":
			if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_active_vehicle_special_q()
		"skill_car_f":
			if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_ground_skill_f()
		"skill_car_t":
			if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_ground_skill_t()
		"skill_car_r":
			if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_ground_ultimate_r()
		"toggle_formation_detached", "toggle_5squad_detach":
			if dekamachine_hangar != null: dekamachine_hangar.toggle_formation_detached()
		"shutdown_5squad_and_45m":
			_shutdown_5squad_and_45m()
		"toggle_move_pad":
			if hud != null: hud.toggle_move_pad()
		"toggle_fleet_bar":
			if hud != null: hud.toggle_fleet_bar()
		"virtual_q_tap":
			if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_missiles()
			elif in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_active_vehicle_special_q()
			elif in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_signal_cannon()
			elif in_mecha and mecha != null: mecha.trigger_form_special_q()
			elif player != null: player.trigger_toggle_sword()
		"virtual_e_tap":
			var ev_ve := InputEventKey.new()
			ev_ve.keycode = KEY_E
			ev_ve.pressed = true
			_unhandled_input(ev_ve)
		"virtual_space_tap":
			if in_mecha and mecha != null: mecha.trigger_mecha_space_action()
			elif in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_booster_jump()
			elif not in_5squad_drive and not in_patgyror_flight and player != null: player.trigger_jump()
		"cycle_ground_vehicle":
			if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.cycle_ground_vehicle()
		"select_vehicle_0", "pilot_vehicle_0":
			_enter_vehicle_by_index(0, true)
		"select_vehicle_1", "pilot_vehicle_1":
			_enter_vehicle_by_index(1, false)
		"select_vehicle_2", "pilot_vehicle_2":
			_enter_vehicle_by_index(2, false)
		"select_vehicle_3", "pilot_vehicle_3":
			_enter_vehicle_by_index(3, false)
		"select_vehicle_4", "pilot_vehicle_4":
			_enter_vehicle_by_index(4, false)
		"skill_mecha_jump":
			if in_mecha and mecha != null: mecha.trigger_mecha_space_action()
			elif in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_booster_jump()
		"skill_pg_lmb":
			if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_vulcan()
		"skill_pg_q":
			if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_missiles()
		"skill_pg_f":
			if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_wapper()
		"skill_pg_alt":
			if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_barrel_roll()
		"skill_pg_t":
			if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_searchlight_mark()
		"skill_pg_r":
			if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_gyro_storm()
		"toggle_5bay_hangar":
			_toggle_5bay_hangar()
		"toggle_5squad_autodrive":
			_toggle_5squad_autodrive()
		"toggle_gattai_split":
			_toggle_gattai_split()
		"toggle_dekabase_ai":
			_toggle_dekabase_88m_ai()
		"toggle_dekaranger_ai":
			_toggle_dekaranger_wingman()
		"toggle_unmanned_ai_master":
			_toggle_unmanned_ai_master()
		"skill_dkr_lmb":
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_primary_attack()
		"skill_dkr_q":
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_signal_cannon()
		"skill_dkr_f":
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_spin_kick()
		"skill_dkr_t":
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_patarmor_flash()
		"skill_dkr_r":
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_justice_flash()
		"skill_dkr_g":
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_gyro_wapper()
		"skill_dkr_u":
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_stop_barrier_blast()
		"skill_dkr_y":
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_rollcall()
		"skill_dual_sync":
			_trigger_dual_mecha_sync()
		"cinema_full_showcase":
			_start_full_cinema_showcase()
		"tf_toggle_cam":
			if mecha != null and mecha.is_film_transform_active():
				var cl: String = mecha.toggle_film_transform_cam()
				hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "Đã chuyển sang: %s!" % cl, 2.2)
		"tf_toggle_speed":
			if mecha != null and mecha.is_film_transform_active():
				var sl: String = mecha.toggle_film_transform_speed()
				hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "Tốc độ biến hình: %s!" % sl, 2.2)
		"tf_toggle_pause":
			if mecha != null and mecha.is_film_transform_active():
				var ps: bool = mecha.toggle_film_transform_pause()
				hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "|| Đã tạm dừng! Bấm [, / .] tua ±1 khung hình, [C] Xoay 360° hoặc [P] tiếp tục." if ps else "> Tiếp tục phát hoạt ảnh biến hình!", 2.4)
		"tf_step_prev":
			if mecha != null and mecha.is_film_transform_active():
				var slt: String = mecha.step_film_transform_frames(-1)
				hud.show_voice_line("TUA KHUNG HÌNH (-1F)", slt, 1.6)
		"tf_step_next":
			if mecha != null and mecha.is_film_transform_active():
				var slt: String = mecha.step_film_transform_frames(1)
				hud.show_voice_line("TUA KHUNG HÌNH (+1F)", slt, 1.6)
		"tf_replay":
			if mecha != null and mecha.is_film_transform_active():
				mecha.replay_film_transform()
				hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "Đã phát lại từ đầu chuỗi biến hình chuẩn phim!", 2.2)
		"tf_clean_film":
			if (mecha != null and mecha.is_film_transform_active()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
				var cf := hud.toggle_cinema_clean_hud()
				if cf:
					hud.clear_voice_line()
				else:
					hud.show_voice_line("CHẾ ĐỘ RẠP CHIẾU 2.35:1", "Đã hiện lại thanh điều khiển Phim Toei ([H] ẩn/hiện)!", 2.4)
		"tf_skip":
			if mecha != null and mecha.is_film_transform_active():
				mecha.skip_film_transform()
			elif dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning():
				dekamachine_hangar.skip_active_cinema()
		"mode_episode":
			if _transitioning or (mecha != null and mecha.is_transforming()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
				return
			hud.hide_episode_clear()
			if ai_director != null and ai_director.mode == AlienizerAiDirector.GameMode.EPISODE:
				ai_director.start_sandbox()
				if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.90)
				hud.show_voice_line("TẬP PHIM DEKARANGER", "Đã TẮT chế độ Tập Phim & trở về Tự Do Sandbox! ([F7] Quái · [F8] Boss 75m)", 3.2)
			else:
				if not monsters_enabled: set_monsters_enabled(true, false)
				if in_mecha or in_bridge_walk or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight: _apply_mode(false, false, false)
				player.global_position = Vector3(-6.0, 0.05, -18.0)
				player.velocity = Vector3.ZERO
				player.rotation.y = 0.0; player.cam_yaw = 0.0
				ai_director.start_episode_mode(Vector3(0.0, 0.05, -26.0))
		"mode_hyakunin":
			if _transitioning or (mecha != null and mecha.is_transforming()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
				return
			hud.hide_episode_clear()
			if ai_director != null and ai_director.mode == AlienizerAiDirector.GameMode.HYAKUNIN_100:
				ai_director.start_sandbox()
				if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.90)
				hud.show_voice_line("BÁCH NHÂN TRẢM 1 VS 100", "Đã TẮT chế độ 1 vs 100 & trở về Tự Do Sandbox!", 3.2)
			else:
				if not monsters_enabled: set_monsters_enabled(true, false)
				if in_mecha or in_bridge_walk or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight: _apply_mode(false, false, false)
				player.global_position = Vector3(0.0, 0.05, -24.0)
				player.velocity = Vector3.ZERO
				player.rotation.y = 0.0; player.cam_yaw = 0.0
				ai_director.start_hyakunin_100_mode(Vector3(0.0, 0.05, -24.0))
		"toggle_monsters":
			set_monsters_enabled(not monsters_enabled, true)
			if _role_hub_active: _sync_role_hub_toolbar()
		"toggle_giant_boss":
			set_giant_boss_enabled(not giant_boss_enabled, true, true)
			if _role_hub_active: _sync_role_hub_toolbar()
		"toggle_city_map":
			if world != null:
				var cmap := world.toggle_city_map()
				var neo_now := world.is_neo_city_active()
				_sync_city_mode_flags(neo_now)
				# Clamp outdoor actors into the active city's expanded playable/boss bounds (avoiding Neo central tower faces when z > -505!)
				if not _role_hub_active:
					if player != null and (mecha == null or mecha.hq_interior == null or not mecha.hq_interior.is_player_inside_hq(player.global_position)):
						var pp := _clamp_actor_for_city(player.global_position, neo_now, 16.0, in_patgyror_flight)
						if absf(pp.x - player.global_position.x) > 0.01 or absf(pp.z - player.global_position.z) > 0.01:
							player.global_position.x = pp.x
							player.global_position.z = pp.z
							player.velocity = Vector3.ZERO
					if mecha != null:
						var mp := _clamp_actor_for_city(mecha.global_position, neo_now, 24.0, false)
						if absf(mp.x - mecha.global_position.x) > 0.01 or absf(mp.z - mecha.global_position.z) > 0.01:
							mecha.global_position.x = mp.x
							mecha.global_position.z = mp.z
							mecha.velocity = Vector3.ZERO
					if dekaranger_robo != null and dekaranger_robo.combined_active:
						var rp := _clamp_actor_for_city(dekaranger_robo.global_position, neo_now, 20.0, false)
						if absf(rp.x - dekaranger_robo.global_position.x) > 0.01 or absf(rp.z - dekaranger_robo.global_position.z) > 0.01:
							dekaranger_robo.global_position.x = rp.x
							dekaranger_robo.global_position.z = rp.z
							dekaranger_robo.velocity = Vector3.ZERO
					if is_instance_valid(world.giant_boss):
						var bp := MegaloCityLayout.clamp_boss_position(world.giant_boss.global_position, neo_now)
						if absf(bp.x - world.giant_boss.global_position.x) > 0.01 or absf(bp.z - world.giant_boss.global_position.z) > 0.01:
							world.giant_boss.global_position.x = bp.x
							world.giant_boss.global_position.z = bp.z
							world.giant_boss.velocity = Vector3.ZERO
				if _role_hub_active: _sync_role_hub_toolbar()
				if sfx: sfx.play_sfx("hq_cockpit_chime", -3.0, 0.0, 1.12 if neo_now else 0.94)
				hud.show_voice_line("CHUYỂN BẢN ĐỒ [F11]", "Đã chuyển sang %s! (Toàn bộ DekaBase, Hầm B1, 5 Xe & Boss 75m sẵn sàng!)" % ("NEO CITY 2099 · ĐÊM CYBERPUNK" if cmap == "NEO CITY 2099" else "MEGALO CITY · VỊNH ODAIBA"), 3.8)
		"peaceful_mode":
			set_peaceful_mode()
		"mode_sandbox":
			hud.hide_episode_clear()
			ai_director.start_sandbox()
			hud.show_voice_line("S.P.D. SANDBOX", "Đã trở về Chế Độ Tự Do Sandbox! Bấm [F7] Bật/Tắt Quái · [F8] Bật/Tắt Boss 75m · [1/2/3] Đổi Dạng!", 3.8)
		"trigger_judgement":
			if in_dekaranger_robo:
				if not _judge_active and world != null and world.giant_boss != null and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
					if sfx: sfx.play_voice("vo_judgement", 0.5, true)
					_on_judgement_started(world.giant_boss)
					hud.show_voice_line("DEKARANGER ROBO (45M)", "JUDGEMENT TIME!! Kết nối Tòa Án Vũ Trụ xét xử Đại Thần Long 82m!", 3.8)
				elif not _judge_active:
					hud.show_voice_line("DEKARANGER ROBO (45M)", "Chưa có Boss Khổng Lồ — bấm [F8] để triệu hồi Boss 82m!", 3.0)
			elif in_mecha:
				if not _judge_active and world != null and world.giant_boss != null and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
					if sfx: sfx.play_voice("vo_judgement", 0.5, true)
					_on_judgement_started(world.giant_boss)
					hud.show_voice_line("CẦU CHỈ HUY S.P.D.", "JUDGEMENT TIME!! Xét xử Đại Thần Long Daijinryuu 82m! (X = 2× DMG + 100% VOLCANIC!)", 4.2)
				elif not _judge_active:
					hud.show_voice_line("CẦU CHỈ HUY S.P.D.", "Chưa có Boss Khổng Lồ đang hoạt động — bấm [F8] để triệu hồi Boss 82m!", 3.0)
			else:
				player.trigger_judgement_time()
		"toggle_weapon":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight:
				player.trigger_toggle_sword()
		"trigger_vega":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_vega_impulse()
		"skill_foot_lmb":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_primary_attack()
		"skill_foot_rmb":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_secondary_flourish()
		"skill_foot_f":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_whirlwind()
		"skill_foot_k":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_emergency_henshin()
		"skill_foot_u":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_iaido_blink_slash()
		"skill_foot_r":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_rising_vega_fang()
		"skill_foot_b":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_spinning_back_slash()
		"skill_foot_n":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_cross_x_execution()
		"skill_foot_g":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_rollcall()
		"skill_foot_t":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_talk_command()
		"skill_foot_lock":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.toggle_lock_on()
		"skill_foot_dash":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_phantom_dash()
		"skill_foot_dodge":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_tactical_dodge()
		"skill_mecha_lmb":
			if in_mecha: mecha.trigger_primary_fire()
		"skill_mecha_q":
			if in_mecha: mecha.trigger_form_special_q()
		"skill_mecha_catch_rope":
			if in_mecha: mecha.trigger_robo_catch_rope()
		"skill_mecha_f":
			if in_mecha: mecha.trigger_robo_knee_laser()
		"skill_mecha_stomp":
			if in_mecha: mecha.trigger_robo_heavy_stomp_quake()
		"skill_mecha_u":
			if in_mecha: mecha.trigger_robo_shoulder_cannon()
		"skill_mecha_intro":
			if in_mecha: mecha.trigger_robo_battle_ready_intro()
		"skill_mecha_t":
			if in_mecha: mecha.trigger_robo_eye_laser()
		"skill_mecha_headbutt":
			if in_mecha: mecha.trigger_robo_head_butt_ram()
		"skill_mecha_r":
			if in_mecha: mecha.trigger_form_ultimate_r()
		"skill_mecha_full_burst":
			if in_mecha: mecha.trigger_robo_full_burst_allout()
		"skill_mecha_kick":
			if in_mecha and mecha.form == DekaBaseMechaController.Form.ROBO: mecha.trigger_robo_low_sweep_kick()
		"skill_mecha_hammer":
			if in_mecha and mecha.form == DekaBaseMechaController.Form.ROBO: mecha.trigger_robo_double_hammer()
		"skill_mecha_roar":
			if in_mecha: mecha.trigger_robo_power_roar()
		"skill_mecha_shield_bash":
			if in_mecha: mecha.trigger_robo_shield_bash()
		"skill_mecha_knee_drop":
			if in_mecha: mecha.trigger_robo_knee_drop_brace()
		"skill_mecha_salute":
			if in_mecha: mecha.trigger_robo_emergency_rollcall()
		"toggle_auto_24h":
			if world != null:
				var auto_on := world.toggle_auto_24h()
				hud.show_voice_line("CHU KỲ 24H MEGALO CITY [Shift+N]", "Chu kỳ Mặt Trời Ngày-Hoàng Hôn-Đêm Tự Động: %s!" % ("ĐANG CHẠY" if auto_on else "ĐÃ TẮT"), 3.4)
		"hq_floor_b1", "hq_floor_1", "hq_floor_2", "hq_floor_3", "hq_floor_4", "hq_floor_5":
			if _transitioning or (mecha != null and mecha.is_film_transform_active()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
				return
			if mecha != null and mecha.hq_interior != null and mecha.form == DekaBaseMechaController.Form.HQ:
				var fidx := HqWalkableInterior.FLOOR_IDX_B1 if aid == "hq_floor_b1" else (int(aid.right(1)) - 1)
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(fidx)
					hud.show_voice_line("THANG MÁY KÍNH HQ", "Đang di chuyển tới tầng %s!" % ("Hầm B1 (-11m)" if fidx == HqWalkableInterior.FLOOR_IDX_B1 else "F%d" % (fidx + 1)), 2.6)
				elif fidx == HqWalkableInterior.FLOOR_IDX_B1:
					_on_qa_action("teleport_b1")
				elif fidx == 3:
					_on_qa_action("teleport_f4")
				elif fidx == 4:
					_on_qa_action("teleport_f5")
				else:
					if in_mecha or in_bridge_walk or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight:
						_apply_mode(false, false, true)
					_reset_mecha_to_hq_park()
					mecha.hq_interior.snap_elevator_to_floor(fidx)
					player.global_position = mecha.hq_interior.get_f1_lobby_world_pos() if fidx == 0 else mecha.hq_interior.to_global(Vector3(0.0, 12.05 if fidx == 1 else 28.05, -0.5))
					player.velocity = Vector3.ZERO
					hud.show_voice_line("NỘI THẤT HQ", "Đã chuyển nhanh tới Tầng F%d!" % (fidx + 1), 2.4)
		"hq_interact":
			var ev_e := InputEventKey.new()
			ev_e.keycode = KEY_E
			ev_e.pressed = true
			_unhandled_input(ev_e)
		"toggle_map":
			_toggle_tactical_map()
		"toggle_controls_help":
			var open_h := not hud.is_controls_help_open()
			hud.set_controls_help_open(open_h, active_hero_role)
			if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.12 if open_h else 0.92)
			if open_h: _set_mouse_capture(false)
		"toggle_qa_panel":
			hud.toggle_qa_panel()
			if hud._panel_qa.visible: _set_mouse_capture(false)
		"open_role_hub":
			if not _role_hub_active:
				_open_role_select_hub(false)
		"role_preview_weapon":
			if _role_hub_active and player != null:
				player.trigger_showcase_action("weapon")
		"role_preview_rollcall":
			if _role_hub_active and player != null:
				player.trigger_showcase_action("rollcall")
		"toggle_bgm":
			if sfx:
				var on_bgm := sfx.toggle_bgm_enabled()
				hud.show_voice_line("NHẠC NỀN OST DEKARANGER", "Nhạc nền OST chuẩn phim: %s ([F6] Bật/Tắt)" % ("ĐÃ BẬT" if on_bgm else "ĐÃ TẮT"), 2.5)
		"toggle_alert_siren", "toggle_cockpit_red_light":
			if in_5squad_drive and dekamachine_hangar != null:
				var car_st := dekamachine_hangar.toggle_patstriker_cockpit_strobe()
				world.set_alert_level(1.0 if car_st else 0.0)
				hud.show_voice_line("PATSTRIKER #01 · ĐÈN CHỚP & CÒI [Z/B]", "Đèn chớp cảnh sát & còi S.P.D. Xe #01: %s!" % ("ĐÃ BẬT" if car_st else "ĐÃ TẮT"), 2.6)
			elif in_patgyror_flight and dekamachine_hangar != null:
				dekamachine_hangar.alert_active = not dekamachine_hangar.alert_active
				world.set_alert_level(1.0 if dekamachine_hangar.alert_active else 0.0)
				if sfx: sfx.play_sfx("spd_siren" if dekamachine_hangar.alert_active else "hq_console_beep", -2.5, 0.0)
			elif in_dekaranger_robo and dekaranger_robo != null:
				var dr_on := dekaranger_robo.toggle_cockpit_red_light()
				world.set_alert_level(1.0 if dr_on else 0.0)
			elif mecha != null:
				var db_on := mecha.toggle_cockpit_red_light()
				world.set_alert_level(1.0 if db_on else 0.0)
		"toggle_day_night":
			_toggle_day_night()
		"toggle_film_grade":
			if world != null:
				var fg_on := world.toggle_film_grade()
				hud.show_voice_line("BỘ LỌC PHIM 35MM TOEI", "Chỉnh màu Kodak 2004 + Viền Thấu Kính: %s!" % ("ĐÃ BẬT" if fg_on else "ĐÃ TẮT"), 2.8)
		"cycle_weather":
			if world != null:
				var wlbl := world.cycle_weather_mode()
				if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.06)
				hud.show_voice_line("THỜI TIẾT MEGALO CITY [Shift+L]", "Trạng thái thời tiết toàn cầu: %s!" % wlbl, 2.8)
		"toggle_telephoto_lens":
			if mecha != null:
				var ton: bool = mecha.toggle_telephoto_lens()
				if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.18 if ton else 0.94)
				hud.show_voice_line("ỐNG KÍNH MECHA 3P [Shift+C]", "Đã chuyển sang ống kính %s!" % mecha.get_lens_label(), 2.8)
		"toggle_compositor_optics":
			if settings_mgr != null:
				settings_mgr.compositor_optics = not settings_mgr.compositor_optics
				_apply_all_user_settings(false, true)
				settings_mgr.save_to_disk()
				hud.show_voice_line("QUANG HỌC 35MM HDR", "Halation + Độ Sâu IMAX + Motion Blur: %s!" % ("ĐÃ BẬT" if settings_mgr.compositor_optics else "ĐÃ TẮT"), 2.8)
		"toggle_bridge_walk":
			if in_patgyror_flight: _exit_patgyror_flight()
			elif in_5squad_drive: _exit_5squad_drive()
			elif in_dekaranger_robo: _exit_dekaranger_robo()
			elif in_mecha: _stand_up_from_chair()
			else: _sit_down_in_chair(true)
		"cycle_cockpit_form":
			if mecha != null and mecha.bridge != null:
				var lbl_fm: String = str(mecha.bridge.cycle_cockpit_form_override())
				hud.show_voice_line("2 DẠNG BUỒNG LÁI [ \\ ]", lbl_fm, 3.8)
		"toggle_team_stations":
			if mecha != null and mecha.bridge != null:
				var lbl_st: String = str(mecha.bridge.toggle_team_stations_mode())
				hud.show_voice_line("CHẾ ĐỘ SÀN BUỒNG LÁI [ [ ]", "Đã chuyển bố trí Buồng Lái: %s!" % lbl_st, 3.8)
		"toggle_volcanic_dark":
			if in_dekaranger_robo and dekaranger_robo != null and dekaranger_robo.cockpit != null:
				var lbl_drd: String = str(dekaranger_robo.cockpit.toggle_battle_dark_mode())
				if sfx: sfx.play_sfx("hq_console_beep", -3.0, 0.0, 0.88 if dekaranger_robo.cockpit.manual_battle_dark else 1.12)
				hud.show_voice_line("ĐÈN CHIẾU BUỒNG LÁI ROBO 45M [ ] ]", "Chế Độ Đèn Chiếu Buồng Lái 45M: %s!" % lbl_drd, 3.6)
			elif in_5squad_drive and dekamachine_hangar != null and dekamachine_hangar.patstriker_cockpit != null:
				var lbl_car: String = str(dekamachine_hangar.patstriker_cockpit.toggle_battle_dark_mode())
				if sfx: sfx.play_sfx("hq_console_beep", -3.0, 0.0, 0.88 if dekamachine_hangar.patstriker_cockpit.manual_battle_dark else 1.12)
				hud.show_voice_line("ĐÈN CHIẾU BUỒNG LÁI XE #01 [ ] ]", "Chế Độ Đèn Chiếu Buồng Lái #01: %s!" % lbl_car, 3.6)
			elif mecha != null and mecha.bridge != null:
				var lbl_vd: String = str(mecha.bridge.toggle_volcanic_dark_mode())
				hud.show_voice_line("ĐÈN CHIẾU BUỒNG LÁI DEKABASE [ ] ]", "Chế Độ Đèn Buồng Lái DekaBase: %s!" % lbl_vd, 3.8)
		"toggle_police_overdrive":
			police_lights_overdrive = not police_lights_overdrive
			if sfx:
				sfx.play_sfx("spd_siren" if police_lights_overdrive else "hq_console_beep", -2.5, 0.0)
			if world != null:
				world.set_alert_level(1.0 if police_lights_overdrive else (1.0 if (mecha != null and mecha.alert_active) else 0.0))
			if hud != null:
				hud.show_voice_line("ĐÈN CẢNH SÁT S.P.D. [I]", "Đèn Còi Cảnh Sát Toàn Đội Hình: %s!" % ("TRUY ĐUỔI CỰC ĐẠI (OVERDRIVE)!" if police_lights_overdrive else "TUẦN TRA TIÊU CHUẨN"), 3.4)
		"cycle_bridge_shake":
			var next_sh_i := (settings_mgr.shake_intensity + 2) % 3 if settings_mgr != null else 0 # Cycles 2(PHIM)->1(VỪA)->0(TẮT)->2
			if settings_mgr != null:
				settings_mgr.shake_intensity = next_sh_i
				_apply_all_user_settings(false, false)
				settings_mgr.save_to_disk()
			var lbl_sh := "PHIM (100%)" if next_sh_i == 2 else ("VỪA (50%)" if next_sh_i == 1 else "TẮT (0%)")
			if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.15)
			hud.show_voice_line("RUNG CAMERA & BUỒNG LÁI 6-DOF [Shift+V]", "Cường độ Rung Toàn Hệ Thống: %s!" % lbl_sh, 3.0)
		"toggle_pilot":
			if in_patgyror_flight: _exit_patgyror_flight()
			elif in_5squad_drive: _exit_5squad_drive()
			elif in_dekaranger_robo: _exit_dekaranger_robo()
			elif in_mecha: _stand_up_from_chair()
			else: _sit_down_in_chair(false)
		"toggle_boss_ai":
			if not giant_boss_enabled:
				set_giant_boss_enabled(true, true, true)
			elif world.giant_boss != null:
				world.giant_boss.combat_ai_enabled = not world.giant_boss.combat_ai_enabled
				hud.show_voice_line("HỆ THỐNG AI BOSS", "AI Quái vật 75m phản công: %s!" % ("ĐÃ BẬT" if world.giant_boss.combat_ai_enabled else "ĐÃ TẮT (An toàn)"))
		"toggle_autoturret":
			mecha.toggle_auto_turret()
		"airdrop_or_recall":
			if in_bridge_walk and mecha.form != DekaBaseMechaController.Form.HQ:
				_airdrop_to_street()
			else:
				_recall_mecha_to_hq_hub()
		"teleport_hq_door":
			_recall_mecha_to_hq_hub()
		"teleport_f4":
			if _transitioning or (mecha != null and mecha.is_film_transform_active()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
				return
			if in_mecha or in_bridge_walk or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight:
				_apply_mode(false, false, true)
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation = Vector3.ZERO
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			mecha.set_recall_beacon_visible(false)
			player.global_position = mecha.hq_interior.get_f4_atrium_world_pos()
			player.velocity = Vector3.ZERO
			player.rotation.y = 0.0; player.cam_yaw = 0.0
			hud.show_voice_line("TẦNG F4 ATRIUM (40M)", "Sảnh Kính Xanh F4 nhìn thẳng ra Quảng trường Hub & Đại lộ Thành phố!")
		"teleport_f5":
			if _transitioning or (mecha != null and mecha.is_transforming()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
				return
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation = Vector3.ZERO
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			mecha.set_recall_beacon_visible(false)
			_apply_mode(false, true, true)
			hud.show_voice_line("TẦNG F5 BUỒNG LÁI (48M)", "Đang đứng trong Buồng Lái F5! Bấm [E] cạnh Ghế Chỉ Huy hoặc Bệ #1–#3!")
		"teleport_arena":
			if _transitioning or (mecha != null and mecha.is_transforming()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
				return
			if in_mecha or in_bridge_walk or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight:
				_apply_mode(false, false, false)
			player.global_position = SpdHubWorld.ARENA_CENTER + Vector3(0.0, 0.05, 3.0)
			player.velocity = Vector3.ZERO
			player.rotation.y = 0.0; player.cam_yaw = 0.0
			if active_hero_role == "dekared":
				hud.show_voice_line("BÃI TẬP ALIENIZER · #01", "Sẵn sàng thử [Q] Song Súng D-Magnum, [LMB] Akimbo 44m, [F] Gun-Kata 360° & [X] Hybrid Magnum!")
			else:
				hud.show_voice_line("BÃI TẬP ALIENIZER · #100", "Sẵn sàng thử [Q] D-Sword Vega, [LMB] 4 Chuỗi Liên Kiếm & [RMB] Phản Đạn Laze!")
		"toggle_cam":
			if (in_5squad_drive or in_patgyror_flight) and dekamachine_hangar != null: dekamachine_hangar.toggle_camera_view()
			elif in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.toggle_camera_view()
			elif in_mecha: mecha.set_first_person(not mecha.is_first_person)
			else: player.set_first_person(not player.is_first_person)
		"toggle_cockpit_cam":
			if in_5squad_drive and dekamachine_hangar != null:
				if not dekamachine_hangar.is_in_patstriker_cockpit_1p():
					dekamachine_hangar.toggle_camera_view()
				else:
					dekamachine_hangar.toggle_patstriker_cockpit_subcam()
			elif in_dekaranger_robo and dekaranger_robo != null:
				if not dekaranger_robo.is_first_person:
					dekaranger_robo.set_first_person(true)
				else:
					dekaranger_robo.toggle_cockpit_subcam()
			elif in_mecha:
				if not mecha.is_first_person:
					mecha.set_first_person(true)
				else:
					mecha.toggle_cockpit_subcam()
		"fill_energy":
			player.hp = player.max_hp; player.vega_gauge = 100.0; mecha.volcanic_charge = 100.0; mecha.hp = mecha.max_hp; mecha.poise = mecha.max_poise
			if dekaranger_robo != null: dekaranger_robo.justice_charge = 100.0; dekaranger_robo.hp = dekaranger_robo.max_hp; dekaranger_robo.poise = dekaranger_robo.max_poise
			if dekamachine_hangar != null:
				dekamachine_hangar.pg_gauge = 100.0; dekamachine_hangar.pg_hp = dekamachine_hangar.pg_max_hp
				dekamachine_hangar.sq_gauge = 100.0; dekamachine_hangar.sq_hp = dekamachine_hangar.sq_max_hp
			hud.show_voice_line("QA SYSTEM", "Đã nạp đầy 100% Năng lượng Tuyệt Chiêu, Ổn Định & Giáp S.P.D.!")
		"respawn_dummies", "respawn_targets":
			world.respawn_all_targets()
			hud.show_voice_line("QA SYSTEM", "Đã hồi sinh toàn bộ mục tiêu tập & Quái vật khổng lồ 75m!")
		"toggle_settings":
			var open_s := not hud.is_settings_open()
			hud.set_settings_open(open_s, settings_mgr.to_dict())
			if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.14 if open_s else 0.90)
			if open_s: _set_mouse_capture(false)
		"test_audio_sfx":
			if sfx != null:
				sfx.play_sfx("spd_siren", -3.0, 0.0, 1.05)
				sfx.play_voice("vo_judgement", 0.0, true)
		"skill_foot_q":
			if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight:
				player.trigger_toggle_sword()
		"skill_pg_rmb_pulse":
			if in_patgyror_flight and dekamachine_hangar != null:
				dekamachine_hangar.pulse_patgyror_shield(1.6)
		"skill_dkr_rmb_pulse":
			if in_dekaranger_robo and dekaranger_robo != null:
				dekaranger_robo.pulse_guard_shield(1.5)
		"skill_mecha_shift_pulse":
			if in_mecha and mecha != null:
				mecha.trigger_shift_skill_pulse(1.6)
		"skill_car_turbo_pulse":
			if in_5squad_drive and dekamachine_hangar != null:
				dekamachine_hangar.pulse_car_turbo_surge(2.4)


func _apply_all_user_settings(allow_window_change: bool = true, refresh_ui: bool = true) -> void:
	if settings_mgr == null:
		return
	var allow_win := allow_window_change and (_cli_shot_path == "" and _cli_preset == "")
	settings_mgr.apply_display_and_engine(get_viewport(), allow_win)
	if _cli_novsync:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if world != null:
		world.apply_graphics_settings(
			settings_mgr.shadow_quality,
			settings_mgr.ssao_enabled,
			settings_mgr.glow_enabled,
			settings_mgr.fog_enabled,
			settings_mgr.film_grade_35mm,
			settings_mgr.compositor_optics
		)
	if sfx != null:
		sfx.apply_audio_settings(
			settings_mgr.vol_master,
			settings_mgr.vol_bgm,
			settings_mgr.vol_sfx,
			settings_mgr.vol_mecha,
			settings_mgr.vol_voice,
			settings_mgr.vol_ambience,
			settings_mgr.mute_all
		)
	var sh_sc := settings_mgr.get_shake_scale()
	var ck_shake_idx := 2 - clampi(settings_mgr.shake_intensity, 0, 2) # 0=FILM_100, 1=MEDIUM_55, 2=OFF_0
	if player != null:
		player.user_fov_offset = settings_mgr.fov_offset
		player.user_shake_scale = sh_sc
	if mecha != null:
		mecha.user_fov_offset = settings_mgr.fov_offset
		mecha.user_shake_scale = sh_sc
		if mecha.bridge != null:
			mecha.bridge.set_bridge_shake_mode(ck_shake_idx)
			mecha.bridge.user_fov_offset = settings_mgr.fov_offset
	if dekaranger_robo != null:
		dekaranger_robo.user_fov_offset = settings_mgr.fov_offset
		dekaranger_robo.user_shake_scale = sh_sc
		if dekaranger_robo.cockpit != null:
			dekaranger_robo.cockpit.shake_mode = ck_shake_idx
	if dekamachine_hangar != null:
		dekamachine_hangar.user_fov_offset = settings_mgr.fov_offset
		dekamachine_hangar.user_shake_scale = sh_sc
		dekamachine_hangar.user_cinema_bars_enabled = settings_mgr.cinema_bars_enabled
		if dekamachine_hangar.patstriker_cockpit != null:
			dekamachine_hangar.patstriker_cockpit.shake_mode = ck_shake_idx
	if hud != null:
		hud.set_fps_counter_visible(settings_mgr.show_fps_counter)
		hud.set_action_cinema_bars_enabled(settings_mgr.cinema_bars_enabled)
		if refresh_ui and hud.is_settings_open() and hud.settings_modal != null:
			hud.settings_modal.refresh_values(settings_mgr.to_dict())


func _on_setting_changed(key: String, val: Variant) -> void:
	if settings_mgr == null:
		return
	if key == "_save_only":
		settings_mgr.save_to_disk()
		return
	match key:
		"render_scale": settings_mgr.render_scale = clampf(float(val), 0.70, 1.0)
		"window_mode": settings_mgr.window_mode = clampi(int(val), 0, 2)
		"vsync_enabled": settings_mgr.vsync_enabled = bool(val)
		"fps_cap": settings_mgr.fps_cap = int(val)
		"shadow_quality": settings_mgr.shadow_quality = clampi(int(val), 0, 3)
		"ssao_enabled": settings_mgr.ssao_enabled = bool(val)
		"glow_enabled": settings_mgr.glow_enabled = bool(val)
		"fog_enabled": settings_mgr.fog_enabled = bool(val)
		"film_grade_35mm": settings_mgr.film_grade_35mm = bool(val)
		"compositor_optics": settings_mgr.compositor_optics = bool(val)
		"show_fps_counter": settings_mgr.show_fps_counter = bool(val)
		"vol_master": settings_mgr.vol_master = clampf(float(val), 0.0, 1.0)
		"vol_bgm": settings_mgr.vol_bgm = clampf(float(val), 0.0, 1.0)
		"vol_sfx": settings_mgr.vol_sfx = clampf(float(val), 0.0, 1.0)
		"vol_mecha": settings_mgr.vol_mecha = clampf(float(val), 0.0, 1.0)
		"vol_voice": settings_mgr.vol_voice = clampf(float(val), 0.0, 1.0)
		"vol_ambience": settings_mgr.vol_ambience = clampf(float(val), 0.0, 1.0)
		"mute_all": settings_mgr.mute_all = bool(val)
		"mouse_sensitivity": settings_mgr.mouse_sensitivity = clampf(float(val), 0.30, 2.50)
		"invert_y": settings_mgr.invert_y = bool(val)
		"fov_offset": settings_mgr.fov_offset = clampf(float(val), -10.0, 15.0)
		"shake_intensity": settings_mgr.shake_intensity = clampi(int(val), 0, 2)
		"cinema_bars_enabled": settings_mgr.cinema_bars_enabled = bool(val)
		_: return
	var is_slider := key.begins_with("vol_") or key == "mouse_sensitivity" or key == "fov_offset"
	_apply_all_user_settings(not is_slider, not is_slider)
	if not is_slider:
		settings_mgr.save_to_disk()
		if sfx != null:
			sfx.play_sfx("hq_console_beep", -6.5, 0.0, 1.12)


func _on_settings_preset_requested(preset_idx: int) -> void:
	if settings_mgr == null:
		return
	settings_mgr.apply_graphics_preset(preset_idx)
	_apply_all_user_settings(true)
	settings_mgr.save_to_disk()
	if sfx != null:
		sfx.play_sfx("hq_cockpit_chime", -4.5, 0.0, 1.08)


func _on_settings_reset_requested() -> void:
	if settings_mgr == null:
		return
	settings_mgr.reset_defaults()
	_apply_all_user_settings(true)
	settings_mgr.save_to_disk()
	if sfx != null:
		sfx.play_sfx("hq_cockpit_chime", -4.0, 0.0, 0.96)


func _start_full_cinema_showcase() -> void:
	if _transitioning or mecha == null or mecha.is_film_transform_active():
		return
	if dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning():
		return
	if hud.is_tactical_map_open(): hud.set_tactical_map_open(false)
	if hud.is_controls_help_open(): hud.set_controls_help_open(false)
	if hud.is_settings_open(): hud.set_settings_open(false)
	if not in_mecha:
		_apply_mode(true, false, false)
	mecha.set_first_person(false)
	_set_mouse_capture(false)
	mecha.start_full_cinema_showcase()


func _set_mouse_capture(captured: bool) -> void:
	if captured and hud != null and hud.is_mobile_ui_active():
		return
	mouse_captured = captured
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)
	if not captured:
		if player != null:
			player.set_guard_held(false)
		if dekamachine_hangar != null:
			dekamachine_hangar.set_patgyror_shield_held(false)


func _on_mobile_camera_dragged(relative: Vector2) -> void:
	if _role_hub_active:
		if _role_auto_orbit:
			_role_auto_orbit = false
			_sync_role_hub_toolbar()
		_role_orbit_yaw -= relative.x * 0.0085
		_role_orbit_pitch = clampf(_role_orbit_pitch + relative.y * 0.0045, -0.18, 0.36)
		return
	if mecha != null and mecha.is_film_transform_active():
		if mecha.is_film_transform_orbit_mode():
			mecha.handle_film_transform_orbit(relative)
		return
	var look_rel := relative * (settings_mgr.mouse_sensitivity if settings_mgr != null else 1.0)
	if settings_mgr != null and settings_mgr.invert_y:
		look_rel.y = -look_rel.y
	if (in_5squad_drive or in_patgyror_flight) and dekamachine_hangar != null:
		dekamachine_hangar.handle_mouse_look(look_rel)
	elif in_dekaranger_robo and dekaranger_robo != null:
		dekaranger_robo.handle_mouse_look(look_rel)
	elif in_mecha and mecha != null:
		mecha.handle_mouse_motion(look_rel)
	elif player != null:
		player.handle_mouse_motion(look_rel)


func _on_mobile_guard_changed(held: bool) -> void:
	if in_patgyror_flight and dekamachine_hangar != null:
		dekamachine_hangar.set_patgyror_shield_held(held)
	elif in_dekaranger_robo or in_5squad_drive:
		SpdHud.set_vkey_held(KEY_SHIFT, held)
	elif in_mecha and mecha != null:
		mecha.set_rmb_held(held)
	elif player != null:
		if held and not player.weapon_drawn:
			player.trigger_secondary_flourish()
		else:
			player.set_guard_held(held)


func _on_mobile_pinch_zoomed(delta: float) -> void:
	if _role_hub_active:
		_role_orbit_dist = clampf(_role_orbit_dist + delta * 0.25, 2.25, 4.95)
		return
	if (in_5squad_drive or in_patgyror_flight) and dekamachine_hangar != null:
		dekamachine_hangar.handle_mouse_zoom(delta)
	elif in_dekaranger_robo and dekaranger_robo != null:
		dekaranger_robo.handle_mouse_zoom(delta * 4.0)
	elif in_mecha and mecha != null:
		mecha.handle_zoom(delta * 0.5)
	elif player != null:
		player.handle_zoom(delta * 0.4)


func _apply_hero_role(role_id: String) -> void:
	active_hero_role = "dekared" if role_id == "dekared" else "dekamaster"
	if player != null:
		player.set_hero_role(active_hero_role)
	if mecha != null:
		mecha.set_pilot_role(active_hero_role)
	if world != null:
		world.set_hero_role(active_hero_role)
	if hud != null:
		hud.reset_role_visual_state(active_hero_role)


func _get_light_short_label() -> String:
	if world == null:
		return "NGÀY"
	var l_raw := world.get_light_mode_label()
	return "ĐÊM" if l_raw.find("ĐÊM") >= 0 else ("HOÀNG HÔN" if l_raw.find("HOÀNG") >= 0 else ("24H" if l_raw.find("24H") >= 0 else "NGÀY"))


func _sync_role_hub_toolbar() -> void:
	if hud == null:
		return
	var bgm_now: bool = (sfx != null and sfx.bgm_enabled)
	var neo_now: bool = (world != null and world.is_neo_city_active())
	hud.update_role_hub_toolbar(_get_light_short_label(), bgm_now, _role_auto_orbit, neo_now, monsters_enabled, giant_boss_enabled)


func _open_role_select_hub(initial_launch: bool) -> void:
	if _role_hub_active or _transitioning:
		return
	if mecha != null and mecha.is_film_transform_active():
		return
	if dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning():
		return
	_role_hub_active = true
	_role_hub_initial = initial_launch
	_role_preview_yaw = 0.0
	_role_orbit_yaw = 0.0
	_role_orbit_pitch = 0.06
	_role_orbit_dist = 3.45
	_role_auto_orbit = true
	_role_dragging = false
	_role_saved_in_mecha = in_mecha
	_role_saved_in_dekaranger = in_dekaranger_robo
	_role_saved_in_5squad = in_5squad_drive
	_role_saved_in_patgyror = in_patgyror_flight
	_role_saved_in_bridge = in_bridge_walk
	_role_saved_form = mecha.form if mecha != null else 0
	_role_saved_pos = player.global_position if player != null else SpdHubWorld.PLAYER_SPAWN_POS
	_role_saved_rot_y = player.rotation.y if player != null else PI
	_role_saved_weapon_drawn = player.weapon_drawn if player != null else false
	_role_saved_fp = player.is_first_person if player != null else false
	_role_saved_patstriker_1p = in_5squad_drive and dekamachine_hangar != null and dekamachine_hangar.is_in_patstriker_cockpit_1p()
	_role_saved_hero_role = active_hero_role
	_role_saved_mecha_fp = mecha.is_first_person if mecha != null else false
	_role_saved_dkr_fp = dekaranger_robo.is_first_person if dekaranger_robo != null else false
	_role_saved_active_veh_idx = dekamachine_hangar.active_vehicle_idx if dekamachine_hangar != null else 0
	_role_saved_boss_ai = (world != null and is_instance_valid(world.giant_boss) and world.giant_boss.combat_ai_enabled)
	if world != null and is_instance_valid(world.giant_boss):
		world.giant_boss.combat_ai_enabled = false
	_set_mouse_capture(false)
	if hud != null:
		hud.clear_voice_line()
		if hud.is_tactical_map_open(): hud.set_tactical_map_open(false)
		if hud.is_controls_help_open(): hud.set_controls_help_open(false)
		if hud.is_settings_open(): hud.set_settings_open(false)
		hud.hide_episode_clear()
		if ai_director != null and ai_director.mode == AlienizerAiDirector.GameMode.EPISODE:
			hud.set_role_deploy_mode("episode")
		elif ai_director != null and ai_director.mode == AlienizerAiDirector.GameMode.HYAKUNIN_100:
			hud.set_role_deploy_mode("hyakunin")
		elif not monsters_enabled and not giant_boss_enabled:
			hud.set_role_deploy_mode("peaceful")
		else:
			hud.set_role_deploy_mode("sandbox")
		hud.set_role_hub_visible(true, active_hero_role, not initial_launch)
		_sync_role_hub_toolbar()
	if mecha != null:
		mecha.set_piloted(false)
		mecha.set_bridge_walk_mode(false)
		if initial_launch:
			mecha.global_position = SpdHubWorld.MECHA_PARK_POS
			mecha.rotation = Vector3.ZERO
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
	if dekaranger_robo != null:
		dekaranger_robo.set_piloted(false)
		dekaranger_robo.visible = false
	if dekamachine_hangar != null:
		if in_5squad_drive or in_patgyror_flight:
			dekamachine_hangar.set_squad_piloted(false)
			dekamachine_hangar.set_patgyror_piloted(false)
		dekamachine_hangar.visible = false
		dekamachine_hangar.set_physics_process(false)
	if player != null:
		player.set_first_person(false)
		player.global_position = Vector3(0.0, 0.05, -28.0)
		player.rotation = Vector3(0.0, deg_to_rad(10.0), 0.0)
		player.velocity = Vector3.ZERO
		player.set_showcase_preview_mode(true)
	if world != null and player != null:
		world.set_enclosed_f3_mode(false)
		world.set_cockpit_studio_ambient(false)
		if mecha != null and mecha.has_method("set_hq_enclosed_f3_cull"):
			mecha.set_hq_enclosed_f3_cull(false)
		world.set_role_showcase_lighting(true, active_hero_role, player.global_position)
		world.set_cinema_backdrop_clean(true)
		for d in world.dummies_foot:
			if is_instance_valid(d): d.set_hp_label_visible(false)
		if is_instance_valid(world.giant_boss):
			world.giant_boss.set_hp_label_visible(false)
	if _role_cam == null:
		_role_cam = Camera3D.new()
		_role_cam.name = "RoleSelectShowcaseCam"
		_role_cam.fov = 45.0
		_role_cam.near = 0.1
		_role_cam.far = MegaloCityLayout.CAMERA_FAR_WORLD
		add_child(_role_cam)
	_update_role_hub_camera(0.0)
	_role_cam.current = true


func _update_role_hub_camera(delta: float) -> void:
	if _role_cam == null or player == null:
		return
	if _role_auto_orbit and not _role_dragging:
		_role_preview_yaw += delta * 0.42
	var sway := sin(_role_preview_yaw) * deg_to_rad(15.0) if _role_auto_orbit else 0.0
	var ang := _role_orbit_yaw + sway
	var p := player.global_position
	var horiz := cos(_role_orbit_pitch) * _role_orbit_dist
	var cam_y := 1.08 + sin(_role_orbit_pitch) * _role_orbit_dist
	var cam_pos := p + Vector3(sin(ang) * horiz, clampf(cam_y, 0.45, 2.65), -cos(ang) * horiz)
	_role_cam.global_position = cam_pos
	_role_cam.look_at(p + Vector3(0.0, 0.90, 0.0), Vector3.UP)


func _preview_hero_role(role_id: String) -> void:
	_apply_hero_role(role_id)
	if hud != null:
		hud.set_role_hub_selection(active_hero_role)
	if player != null:
		player.global_position = Vector3(0.0, 0.05, -28.0)
		player.rotation = Vector3(0.0, deg_to_rad(10.0), 0.0)
		if not player.showcase_mode:
			player.set_showcase_preview_mode(true)
		player.trigger_showcase_action("rollcall")
	if world != null and player != null:
		world.set_role_showcase_lighting(true, active_hero_role, player.global_position)
	if sfx != null:
		sfx.play_sfx("dr_holster_draw" if active_hero_role == "dekared" else "sword_draw", -3.0, 0.0, 1.0)


func _on_role_hub_action(action_id: String) -> void:
	if not _role_hub_active:
		return
	match action_id:
		"weapon", "rollcall", "skill", "judgement", "ultimate":
			if player != null:
				player.trigger_showcase_action(action_id)
		"orbit_toggle":
			_role_auto_orbit = not _role_auto_orbit
			if _role_auto_orbit:
				_role_orbit_yaw = 0.0
				_role_orbit_pitch = 0.06
				_role_orbit_dist = 3.45
			_sync_role_hub_toolbar()
			if sfx != null:
				sfx.play_sfx("hq_console_beep", -5.0, 0.0, 1.15 if _role_auto_orbit else 0.92)
		"toggle_light":
			if world != null:
				world.cycle_light_mode()
			_sync_role_hub_toolbar()
			if sfx != null:
				sfx.play_sfx("hq_console_beep", -4.5, 0.0, 1.08)
		"toggle_bgm":
			if sfx != null:
				sfx.toggle_bgm_enabled()
			_sync_role_hub_toolbar()
		"toggle_city":
			if world != null:
				world.toggle_city_map()
				_sync_city_mode_flags(world.is_neo_city_active())
				if sfx: sfx.play_sfx("hq_cockpit_chime", -3.5, 0.0, 1.12 if world.is_neo_city_active() else 0.94)
			_sync_role_hub_toolbar()
		"toggle_monsters":
			set_monsters_enabled(not monsters_enabled, false)
			if sfx != null:
				sfx.play_sfx("hq_radar_ping" if monsters_enabled else "hq_console_beep", -4.5, 0.0, 1.10 if monsters_enabled else 0.88)
			_sync_role_hub_toolbar()
		"toggle_boss":
			set_giant_boss_enabled(not giant_boss_enabled, false, false)
			_role_saved_boss_ai = giant_boss_enabled
			if world != null and is_instance_valid(world.giant_boss):
				world.giant_boss.set_hp_label_visible(false)
			if sfx != null:
				sfx.play_sfx("hq_radar_ping" if giant_boss_enabled else "hq_console_beep", -4.5, 0.0, 1.10 if giant_boss_enabled else 0.88)
			_sync_role_hub_toolbar()
		"open_help":
			if hud != null:
				hud.set_controls_help_open(not hud.is_controls_help_open(), active_hero_role)
		"open_settings":
			if hud != null:
				hud.set_settings_open(not hud.is_settings_open(), settings_mgr.to_dict())
				if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.12)
		"close_cancel":
			if not _role_hub_initial:
				_close_role_select_hub(false)


func _confirm_hero_deploy(role_id: String) -> void:
	var sp := hud.get_role_deploy_spawn() if hud != null else "hub_plaza"
	var md := hud.get_role_deploy_mode() if hud != null else "sandbox"
	_confirm_hero_deploy_configured(role_id, sp, md)


func _confirm_hero_deploy_configured(role_id: String, spawn_preset: String, mode_preset: String) -> void:
	_apply_hero_role(role_id)
	_close_role_select_hub(true, spawn_preset, mode_preset)


func _restore_role_saved_gameplay_state() -> void:
	if _role_saved_in_patgyror and dekamachine_hangar != null and dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		_enter_patgyror_flight_immediate()
	elif _role_saved_in_5squad and dekamachine_hangar != null and (dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES or dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO):
		_enter_5squad_drive_immediate(_role_saved_patstriker_1p, _role_saved_active_veh_idx)
	elif _role_saved_in_dekaranger and dekaranger_robo != null and dekaranger_robo.combined_active:
		_enter_dekaranger_robo_immediate()
		dekaranger_robo.set_first_person(_role_saved_dkr_fp)
	else:
		_apply_mode(_role_saved_in_mecha, _role_saved_in_bridge, true)
		if _role_saved_in_mecha and mecha != null:
			mecha.set_first_person(_role_saved_mecha_fp)
		elif not _role_saved_in_mecha and not _role_saved_in_bridge and player != null:
			player.global_position = _role_saved_pos
			player.rotation.y = _role_saved_rot_y
			player.cam_yaw = _role_saved_rot_y
			player.weapon_drawn = _role_saved_weapon_drawn
			player.set_first_person(_role_saved_fp)


func _close_role_select_hub(deploy_confirmed: bool, spawn_preset: String = "", mode_preset: String = "") -> void:
	if not _role_hub_active:
		return
	_role_hub_active = false
	_role_dragging = false
	if dekamachine_hangar != null:
		dekamachine_hangar.visible = true
		dekamachine_hangar.set_physics_process(true)
	if hud != null:
		hud.set_role_hub_visible(false)
	if _role_cam != null:
		_role_cam.current = false
	if player != null:
		player.set_showcase_preview_mode(false)
		player.qa_pose_locked = false
	if world != null:
		world.set_role_showcase_lighting(false, active_hero_role, Vector3.ZERO)
		world.set_cinema_backdrop_clean(false)
		if is_instance_valid(world.giant_boss):
			world.giant_boss.combat_ai_enabled = _role_saved_boss_ai and giant_boss_enabled
	_last_dummy_lbl_vis = -1
	_last_boss_lbl_vis = -1
	_last_ai_lbl_vis = -1
	if dekaranger_robo != null:
		dekaranger_robo.visible = dekaranger_robo.combined_active

	if not deploy_confirmed:
		if active_hero_role != _role_saved_hero_role:
			_apply_hero_role(_role_saved_hero_role)
		_restore_role_saved_gameplay_state()
		return

	var sp := spawn_preset if spawn_preset != "" else ("hub_plaza" if _role_hub_initial else "keep_pos")
	if _role_hub_initial and sp == "keep_pos":
		sp = "hub_plaza"
	var md := mode_preset if mode_preset != "" else "sandbox"

	match sp:
		"keep_pos":
			_restore_role_saved_gameplay_state()
		"hq_f1":
			_apply_mode(false, false, true)
			_reset_mecha_to_hq_park()
			if mecha != null and mecha.hq_interior != null and player != null:
				player.global_position = mecha.hq_interior.get_f1_lobby_world_pos()
				player.rotation.y = 0.0; player.cam_yaw = 0.0; player.cam_pitch = deg_to_rad(8.0)
				player.velocity = Vector3.ZERO
				player.set_first_person(false)
		"hq_b1":
			_apply_mode(false, false, true)
			_reset_mecha_to_hq_park()
			if dekamachine_hangar != null and dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO:
				dekamachine_hangar.recall_patstriker_solo_to_b1()
			if mecha != null and mecha.hq_interior != null and player != null:
				mecha.hq_interior.snap_elevator_to_floor(HqWalkableInterior.FLOOR_IDX_B1)
				player.global_position = mecha.hq_interior.get_b1_concourse_world_pos()
				player.rotation.y = 0.0; player.cam_yaw = 0.0; player.cam_pitch = -0.06; player.cam_dist = 4.4
				player.velocity = Vector3.ZERO
				player.set_first_person(false)
			if dekamachine_hangar != null and player != null:
				dekamachine_hangar.set_observer_world_pos(player.global_position, player.global_position)
		"hq_f5":
			_reset_mecha_to_hq_park()
			_apply_mode(false, true, true)
			if player != null:
				player.set_first_person(false)
		"arena":
			_apply_mode(false, false, false)
			_reset_mecha_to_hq_park()
			if player != null:
				player.global_position = SpdHubWorld.ARENA_CENTER + Vector3(0.0, 0.05, 4.0)
				player.rotation.y = 0.0; player.cam_yaw = 0.0; player.cam_pitch = deg_to_rad(11.0)
				player.velocity = Vector3.ZERO
				player.weapon_drawn = true
				player.set_first_person(false)
		"mecha_crawler":
			if mecha != null:
				mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)
			_apply_mode(true, false, false)
			if mecha != null:
				mecha.set_first_person(false)
		"mecha_robo":
			if mecha != null:
				mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			if mecha != null:
				mecha.set_first_person(false)
		"dekaranger_45m":
			if dekamachine_hangar != null:
				dekamachine_hangar.snap_combined_qa()
			if dekaranger_robo != null:
				dekaranger_robo.qa_pose_locked = false
				dekaranger_robo.set_combined_active(true, Vector3(0.0, 0.0, -102.0), 0.0, false)
				_enter_dekaranger_robo_immediate()
				dekaranger_robo.set_cockpit_cam_mode(DekarangerRoboCockpit.CamMode.HELM_1P)
				dekaranger_robo.set_first_person(true)
		"patstriker_01":
			_apply_mode(false, false, false)
			_enter_patstriker_01_drive(true)
		"patgyror_02":
			_apply_mode(false, false, false)
			_enter_patgyror_flight()
		"squad_5x":
			_apply_mode(false, false, false)
			if dekaranger_robo != null and dekaranger_robo.combined_active:
				dekaranger_robo.set_combined_active(false)
			if dekamachine_hangar != null:
				dekamachine_hangar.deploy_5squad_instant_plaza(0, false)
				_enter_5squad_drive_immediate(false, 0)
				hud.show_voice_line("ĐỘI 5 XE DEKAMACHINE (#01–#05)", "Đã xuất kích trọn bộ 5 Xe! [6/7/8/9/0] Đổi lái từng xe #01–#05 · [X] Tách Đội · [Backspace] Hợp Thể 45M · [Shift+5] AI 5 Xe · [Shift+H] Tắt!", 5.6)
		_:
			_apply_mode(false, false, false)
			_reset_mecha_to_hq_park()
			if player != null:
				player.global_position = SpdHubWorld.PLAYER_SPAWN_POS
				player.rotation.y = PI
				player.cam_yaw = PI
				player.cam_pitch = deg_to_rad(13.5)
				player.velocity = Vector3.ZERO
				player.set_first_person(false)

	if active_hero_role == "dekared" and (sp == "hub_plaza" or sp == "arena") and dekamachine_hangar != null and dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		dekamachine_hangar.park_patstriker_solo_on_plaza()

	var started_mission := false
	match md:
		"peaceful":
			if ai_director != null and ai_director.mode != AlienizerAiDirector.GameMode.SANDBOX:
				ai_director.start_sandbox()
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
		"episode":
			if not monsters_enabled:
				set_monsters_enabled(true, false)
			if ai_director != null:
				hud.hide_episode_clear()
				ai_director.start_episode_mode(Vector3(0.0, 0.05, -26.0))
				started_mission = true
		"hyakunin":
			if not monsters_enabled:
				set_monsters_enabled(true, false)
			if ai_director != null:
				hud.hide_episode_clear()
				ai_director.start_hyakunin_100_mode(Vector3(0.0, 0.05, -24.0))
				started_mission = true
		_:
			if ai_director != null and ai_director.mode != AlienizerAiDirector.GameMode.SANDBOX:
				ai_director.start_sandbox()
			if not monsters_enabled:
				set_monsters_enabled(true, false)

	if sfx != null:
		sfx.play_sfx("dr_henshin" if active_hero_role == "dekared" else "henshin", -1.5, 0.0)
	if not started_mission and hud != null:
		var h_tag := "DEKARED #01" if active_hero_role == "dekared" else "DEKAMASTER #100"
		match sp:
			"dekaranger_45m":
				hud.show_voice_line("%s · DEKARANGER ROBO (45M)" % h_tag, "Đã vào Buồng Lái Robo 5 Xe! [WASD] Di chuyển · [Shift] Chạy / Lướt · [Space] Nhảy phản lực · [LMB] Kiếm · [RMB] Chắn · [Q] Pháo · [G/U/T] Chiêu #02/#04/#05 · [R / Shift+R] JUSTICE / HỢP KÍCH · [Backspace] Tách 5 Xe!", 7.2)
			"mecha_crawler":
				hud.show_voice_line("%s · DEKABASE CRAWLER (DẠNG 2)" % h_tag, "Đã tiếp quản pháo đài di động DekaBase Crawler! [WASD+Shift] Lái 128km/h · [LMB] Song Pháo · [Q] Tên Lửa · [R] Đại Pháo Beam · [3] Biến Hình Robo 88.5M!", 6.4)
			"mecha_robo":
				hud.show_voice_line("%s · DEKABASE ROBO (88.5M)" % h_tag, "Đã tiếp quản Siêu Robot 88.5m DekaBase Robo! [LMB] Đấm / Pháo Tay · [RMB] Giữ Khiên Anubicium / Nhấp Húc Giáp · [Q/F/U/T] Vũ Khí · [R] VOLCANIC BUSTER · [V] 1P/3P · [C] 3 Góc Lái!", 6.4)
			"hq_b1":
				hud.show_voice_line("TẦNG HẦM B1 · KHO 5 XE (-11M)", "Chào mừng tới Hầm Ngầm B1! Tiến gần xe #01–#05 bấm [E] lái / cất cánh · [5] Phóng 5 Xe · [6/7/8/9/0] Đổi 5 Xe · [F9] Hub!", 5.6)
			"hq_f1":
				hud.show_voice_line("SẢNH AN NINH F1 · DEKABASE HQ", "Đang ở Sảnh Chính F1 DekaBase! Đi Thang Máy Kính bên phải lên B1 / F2–F5, hoặc ra Cổng Trước tới Quảng Trường Hub!", 5.2)
			"hq_f5":
				hud.show_voice_line("BUỒNG LÁI CHỈ HUY F5 (48M)", "Đang đứng trong Buồng Lái F5! Tới Ghế Chỉ Huy bấm [E] ngồi lái, hoặc tương tác Bệ #1 Đỏ · #2 Lam · #3 Lục!", 5.2)
			"squad_5x", "patstriker_01", "patgyror_02":
				pass
			_:
				if active_hero_role == "dekared":
					hud.show_voice_line("S.P.D. #01 · DEKARED", "1! Hitotsu! DekaRed xuất kích! Xe #01 PatStriker đang đậu ngay trước sân — tiến lại gần bấm [E] (hoặc [6]) để lên ngồi Buồng Lái & chạy ngay! · [Q] D-Magnum · [F9] Hub!", 7.2)
				else:
					hud.show_voice_line("S.P.D. #100 · DEKAMASTER", "Chỉ huy DekaMaster xuất kích! [Q] D-Sword Vega · [LMB/RMB] 4 Chuỗi Kiếm & Phản Đạn · [X] Vega Impulse · [1/2/3] 3 Dạng DekaBase · [6–0] 5 Xe · [F9] Hub!", 6.8)


func _handle_bridge_interaction(res: String) -> void:
	match res:
		"SIT_CHAIR":
			_sit_down_in_chair(true)
		"BRIDGE_OVERDRIVE":
			mecha.volcanic_charge = minf(100.0, mecha.volcanic_charge + 40.0)
			if sfx: sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0)
			hud.show_voice_line("BỆ #1 ĐỎ · QUÁ TẢI", "Đã bơm +40%% Năng lượng Tuyệt Chiêu (Hiện tại: %d%%)!" % int(mecha.volcanic_charge), 3.2)
		"COOLDOWN_OVERDRIVE":
			hud.show_voice_line("BỆ #1 ĐỎ", "Lò quá tải đang hồi chiêu!", 2.0)
		"BRIDGE_AUTOTURRET":
			mecha.toggle_auto_turret()
		"BRIDGE_REPAIR":
			mecha.hp = minf(mecha.max_hp, mecha.hp + 2200.0)
			mecha.poise = mecha.max_poise
			mecha.alert_active = false
			if sfx: sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0, 1.12)
			hud.show_voice_line("BỆ #3 LỤC · SỬA GIÁP", "Đã sửa chữa +2.200 HP & hồi 100%% Ổn Định Giáp Anubicium (%d/%d HP)!" % [int(mecha.hp), int(mecha.max_hp)], 3.4)
		"COOLDOWN_REPAIR":
			hud.show_voice_line("BỆ #3 LỤC", "Hệ thống sửa chữa giáp đang hồi chiêu!", 2.0)
		"FORM1_TACTICAL_SCAN":
			mecha.volcanic_charge = minf(100.0, mecha.volcanic_charge + 30.0)
			if sfx: sfx.play_sfx("hq_radar_ping", -2.0, 0.0)
			hud.show_voice_line("TRẠM CHỈ HUY DEKAROOM (1A)", "Quét Radar Lục Giác Megalo City hoàn tất! Nạp +30%% Năng lượng D.B.D.S. (%d%%)!" % int(mecha.volcanic_charge), 3.4)
		"TOGGLE_SHUTTER":
			hud.show_voice_line("CỬA CUỐN BUỒNG LÁI F5", "Cửa cuốn bạc: %s" % ("ĐANG MỞ" if mecha.bridge.manual_shutter_open else "TỰ ĐỘNG"), 2.4)
		"AIRDROP_GROUND":
			_airdrop_to_street()


func _unhandled_input(event: InputEvent) -> void:
	if _cli_shot_path != "":
		return
	if hud != null and hud.is_settings_open():
		if event is InputEventKey and event.pressed and not event.echo:
			var sk_k := (event as InputEventKey).keycode
			if sk_k == KEY_ESCAPE or (sk_k == KEY_F12 and Input.is_key_pressed(KEY_SHIFT)):
				hud.set_settings_open(false)
				if settings_mgr != null:
					settings_mgr.save_to_disk()
			elif sk_k == KEY_F4:
				hud.set_controls_help_open(true, active_hero_role)
		return
	if hud != null and hud.is_controls_help_open():
		if event is InputEventKey and event.pressed and not event.echo:
			var hk := (event as InputEventKey).keycode
			if hk == KEY_F4 or hk == KEY_ESCAPE:
				hud.set_controls_help_open(false)
		return
	if hud != null and hud.is_qa_panel_open():
		if event is InputEventKey and event.pressed and not event.echo:
			var qk := (event as InputEventKey).keycode
			if qk == KEY_F1 or qk == KEY_ESCAPE:
				hud.set_qa_panel_open(false)
		return
	if _role_hub_active:
		if event is InputEventMouseButton:
			var rmb := event as InputEventMouseButton
			if rmb.button_index == MOUSE_BUTTON_LEFT or rmb.button_index == MOUSE_BUTTON_RIGHT:
				_role_dragging = rmb.pressed
				if rmb.pressed and _role_auto_orbit:
					_role_auto_orbit = false
					_sync_role_hub_toolbar()
			elif rmb.pressed and rmb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_role_orbit_dist = clampf(_role_orbit_dist - 0.25, 2.25, 4.95)
			elif rmb.pressed and rmb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_role_orbit_dist = clampf(_role_orbit_dist + 0.25, 2.25, 4.95)
		elif event is InputEventMouseMotion and _role_dragging:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				_role_dragging = false
				return
			var rmm := event as InputEventMouseMotion
			_role_orbit_yaw -= rmm.relative.x * 0.0085
			_role_orbit_pitch = clampf(_role_orbit_pitch + rmm.relative.y * 0.0045, -0.18, 0.36)
		elif event is InputEventKey and event.pressed and not event.echo:
			var rk := (event as InputEventKey).keycode
			if rk == KEY_1 or rk == KEY_LEFT:
				_preview_hero_role("dekamaster")
			elif rk == KEY_2 or rk == KEY_RIGHT:
				_preview_hero_role("dekared")
			elif rk == KEY_ENTER or rk == KEY_KP_ENTER or rk == KEY_SPACE:
				_confirm_hero_deploy(active_hero_role)
			elif rk == KEY_Q:
				_on_role_hub_action("weapon")
			elif rk == KEY_G:
				_on_role_hub_action("rollcall")
			elif rk == KEY_F:
				_on_role_hub_action("skill")
			elif rk == KEY_J:
				_on_role_hub_action("judgement")
			elif rk == KEY_X:
				_on_role_hub_action("ultimate")
			elif rk == KEY_R:
				_on_role_hub_action("orbit_toggle")
			elif rk == KEY_L:
				_on_role_hub_action("toggle_light")
			elif rk == KEY_F6:
				_on_role_hub_action("toggle_bgm")
			elif rk == KEY_F7:
				_on_role_hub_action("toggle_monsters")
			elif rk == KEY_F8:
				_on_role_hub_action("toggle_boss")
			elif rk == KEY_F11:
				_on_role_hub_action("toggle_city")
			elif rk == KEY_F4:
				_on_role_hub_action("open_help")
			elif (rk == KEY_ESCAPE or rk == KEY_F9) and not _role_hub_initial:
				_close_role_select_hub(false)
		return
	if hud != null and hud.is_tactical_map_open():
		if event is InputEventKey and event.pressed and not event.echo:
			var mk := (event as InputEventKey).keycode
			if mk == KEY_M or mk == KEY_ESCAPE:
				hud.set_tactical_map_open(false)
			elif mk == KEY_N or mk == KEY_L:
				_toggle_day_night()
			elif mk == KEY_F11:
				_on_qa_action("toggle_city_map")
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if (mecha != null and mecha.is_film_transform_active()) or (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning()):
			if mecha != null and mecha.is_film_transform_active() and mb.pressed and mecha.is_film_transform_orbit_mode():
				if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					mecha.handle_film_transform_zoom(-9.0)
				elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					mecha.handle_film_transform_zoom(9.0)
			return
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				if (in_5squad_drive or in_patgyror_flight) and dekamachine_hangar != null: dekamachine_hangar.handle_mouse_zoom(-1.0)
				elif in_dekaranger_robo: dekaranger_robo.handle_mouse_zoom(-5.5)
				elif in_mecha: mecha.handle_zoom(-0.6)
				else: player.handle_zoom(-0.45)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if (in_5squad_drive or in_patgyror_flight) and dekamachine_hangar != null: dekamachine_hangar.handle_mouse_zoom(1.0)
				elif in_dekaranger_robo: dekaranger_robo.handle_mouse_zoom(5.5)
				elif in_mecha: mecha.handle_zoom(0.6)
				else: player.handle_zoom(0.45)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if not mouse_captured:
					if in_5squad_drive and dekamachine_hangar != null and dekamachine_hangar.is_in_patstriker_cockpit_1p():
						var hit_car_sw := dekamachine_hangar.patstriker_cockpit.try_click_cockpit_switch(mb.position)
						if hit_car_sw != "":
							match hit_car_sw:
								"strobe":
									# try_click_cockpit_switch already toggled cockpit_strobes_on — sync alert & SFX without double-toggling!
									var cst := dekamachine_hangar.patstriker_cockpit.cockpit_strobes_on
									dekamachine_hangar.alert_active = cst
									world.set_alert_level(1.0 if cst else 0.0)
									if sfx: sfx.play_sfx("spd_siren" if cst else "hq_console_beep", -4.0 if cst else -3.5, 0.0, 1.15 if cst else 0.92)
									hud.show_voice_line("BUỒNG LÁI PATSTRIKER #01 [Z/B]", "Đèn Chớp & Còi Cảnh Sát Xe #01: %s!" % ("ĐÃ BẬT" if cst else "ĐÃ TẮT"), 2.6)
								"siren":
									var cst_s := dekamachine_hangar.toggle_patstriker_cockpit_strobe()
									world.set_alert_level(1.0 if cst_s else 0.0)
									hud.show_voice_line("BUỒNG LÁI PATSTRIKER #01 [Z/B]", "Đèn Chớp & Còi Cảnh Sát Xe #01: %s!" % ("ĐÃ BẬT" if cst_s else "ĐÃ TẮT"), 2.6)
								"cannon", "kick", "flash", "ultimate":
									dekamachine_hangar.trigger_patstriker_nose_blaster()
								"cam":
									dekamachine_hangar.toggle_patstriker_cockpit_subcam()
							return
					if in_dekaranger_robo and dekaranger_robo != null and dekaranger_robo.is_first_person and dekaranger_robo.cockpit != null:
						var hit_sw := dekaranger_robo.cockpit.try_click_cockpit_switch(mb.position)
						if hit_sw != "":
							match hit_sw:
								"strobe":
									var st_on := dekaranger_robo.cockpit.cockpit_strobes_on
									dekaranger_robo.alert_active = st_on
									world.set_alert_level(1.0 if st_on else 0.0)
									if sfx: sfx.play_sfx("spd_siren" if st_on else "hq_console_beep", -4.5 if st_on else -3.5, 0.0, 1.15 if st_on else 0.92)
									hud.show_voice_line("ĐÈN ĐỎ BUỒNG LÁI 45M [B / Z]", "Công tắc Đèn Đỏ PatStriker: %s!" % ("ĐÃ BẬT" if st_on else "ĐÃ TẮT"), 2.8)
								"cannon": dekaranger_robo.trigger_signal_cannon()
								"kick": dekaranger_robo.trigger_spin_kick()
								"flash": dekaranger_robo.trigger_patarmor_flash()
								"ultimate": dekaranger_robo.trigger_justice_flash()
								"siren":
									var dr_s := dekaranger_robo.toggle_cockpit_red_light()
									world.set_alert_level(1.0 if dr_s else 0.0)
								"cam": dekaranger_robo.toggle_cockpit_subcam()
							return
					if mecha != null and mecha.bridge != null and ((in_mecha and mecha.is_first_person) or in_bridge_walk or mecha.bridge.is_player_inside_bridge(player.global_position)):
						var sw_cam := mecha.get_active_camera() if in_mecha else player.get_active_camera()
						if sw_cam != null and mecha.bridge.try_click_red_light_switch(mb.position, sw_cam):
							var db_r := mecha.toggle_cockpit_red_light()
							world.set_alert_level(1.0 if db_r else 0.0)
							return
					_set_mouse_capture(true)
					if not (mecha != null and mecha.is_film_transform_active()) and not in_patgyror_flight and not in_5squad_drive and not in_dekaranger_robo and not in_mecha:
						player.trigger_primary_attack()
				elif mecha != null and mecha.is_film_transform_active():
					return
				elif in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_vulcan()
				elif in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_patstriker_nose_blaster()
				elif in_dekaranger_robo: dekaranger_robo.trigger_primary_attack()
				elif in_mecha: mecha.trigger_primary_fire()
				else: player.trigger_primary_attack()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				if in_patgyror_flight and dekamachine_hangar != null:
					dekamachine_hangar.set_patgyror_shield_held(true)
				elif in_dekaranger_robo or in_5squad_drive:
					pass # Held Guard polled in DekarangerRoboController; prevent leaking on-foot sword guard while driving 5-Squad!
				elif in_mecha and mecha != null:
					# Dedicated Mecha RMB Combat Skill (Form 3 Robo: Hold Anubicium Shield / Tap Shield Bash; Crawler: Turbo Ram; HQ: Aegis/Repair) — NEVER switches camera! ([C] switches cockpit camera!)
					mecha.set_rmb_held(true)
				elif not in_mecha:
					if player.weapon_drawn: player.set_guard_held(true)
					else: player.trigger_secondary_flourish()
			elif mb.button_index == MOUSE_BUTTON_MIDDLE:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.toggle_lock_on()
		else:
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				if in_patgyror_flight and dekamachine_hangar != null:
					dekamachine_hangar.set_patgyror_shield_held(false)
				elif in_mecha and mecha != null:
					mecha.set_rmb_held(false)
				elif not in_mecha and not in_dekaranger_robo and not in_5squad_drive:
					player.set_guard_held(false)

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mecha != null and mecha.is_film_transform_active():
			if mecha.is_film_transform_orbit_mode() and (mouse_captured or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
				mecha.handle_film_transform_orbit(mm.relative)
			return
		if mouse_captured:
			var look_rel := mm.relative * (settings_mgr.mouse_sensitivity if settings_mgr != null else 1.0)
			if settings_mgr != null and settings_mgr.invert_y:
				look_rel.y = -look_rel.y
			if (in_5squad_drive or in_patgyror_flight) and dekamachine_hangar != null: dekamachine_hangar.handle_mouse_look(look_rel)
			elif in_dekaranger_robo: dekaranger_robo.handle_mouse_look(look_rel)
			elif in_mecha: mecha.handle_mouse_motion(look_rel)
			else: player.handle_mouse_motion(look_rel)

	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		# Responsive Film Transformation & 5-Vehicle Launch/Recall Cinema Controls (`[Space]` Skip, `[H]` Clean 2.35:1!)
		if dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning():
			if k == KEY_SPACE:
				dekamachine_hangar.skip_active_cinema()
				return
			elif k == KEY_H:
				var cln_h := hud.toggle_cinema_clean_hud()
				if cln_h:
					hud.clear_voice_line()
				return
			elif k != KEY_ESCAPE and k != KEY_TAB and k != KEY_F1:
				return
		if mecha != null and mecha.is_film_transform_active():
			if k == KEY_SPACE:
				mecha.skip_film_transform()
				return
			elif k == KEY_C:
				var cl: String = mecha.toggle_film_transform_cam()
				hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "Đã chuyển sang: %s!" % cl, 2.2)
				return
			elif k == KEY_V:
				var sl: String = mecha.toggle_film_transform_speed()
				hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "Tốc độ biến hình: %s!" % sl, 2.2)
				return
			elif k == KEY_P:
				var ps: bool = mecha.toggle_film_transform_pause()
				hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "|| Đã tạm dừng! Bấm [, / .] tua ±1 khung hình, [C] Xoay 360° hoặc [P] tiếp tục." if ps else "> Tiếp tục phát hoạt ảnh biến hình!", 2.4)
				return
			elif k == KEY_COMMA or k == KEY_LEFT:
				var df := -5 if Input.is_key_pressed(KEY_SHIFT) else -1
				var slt: String = mecha.step_film_transform_frames(df)
				hud.show_voice_line("TUA KHUNG HÌNH (%dF)" % df, slt, 1.6)
				return
			elif k == KEY_PERIOD or k == KEY_RIGHT:
				var df := 5 if Input.is_key_pressed(KEY_SHIFT) else 1
				var slt: String = mecha.step_film_transform_frames(df)
				hud.show_voice_line("TUA KHUNG HÌNH (+%dF)" % df, slt, 1.6)
				return
			elif k == KEY_R:
				mecha.replay_film_transform()
				hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "Đã phát lại từ đầu chuỗi biến hình chuẩn phim!", 2.2)
				return
			elif k == KEY_H:
				var cln := hud.toggle_cinema_clean_hud()
				if not cln:
					hud.show_voice_line("ĐẠO DIỄN BIẾN HÌNH", "Đã hiện lại thanh điều khiển Cinema [H]!", 1.8)
				return
			elif k >= KEY_1 and k <= KEY_6:
				var ch_lbl := mecha.jump_film_transform_chapter(int(k - KEY_1) + 1)
				if ch_lbl != "":
					hud.show_voice_line("NHẢY CẢNH DVD PHIM TOEI", "Đang phát: %s" % ch_lbl, 2.0)
				return
			elif k == KEY_W and mecha.is_film_transform_orbit_mode():
				mecha.handle_film_transform_pan_y(4.5)
				return
			elif k == KEY_S and mecha.is_film_transform_orbit_mode():
				mecha.handle_film_transform_pan_y(-4.5)
				return
			elif k != KEY_ESCAPE and k != KEY_TAB and k != KEY_F1:
				return
		match k:
			KEY_F5:
				_start_full_cinema_showcase()
				return
			KEY_ESCAPE:
				if hud != null and hud.is_episode_clear_open():
					hud.hide_episode_clear()
					_on_qa_action("mode_sandbox")
				elif hud != null and hud._panel_qa != null and hud._panel_qa.visible:
					hud.toggle_qa_panel()
				else:
					_on_qa_action("toggle_settings")
			KEY_TAB:
				if hud != null and hud.is_episode_clear_open():
					_set_mouse_capture(false)
				else:
					_set_mouse_capture(not mouse_captured)
			KEY_QUOTELEFT:
				if hud != null:
					var ops_on := hud.toggle_ops_drawer_public()
					if ops_on: _set_mouse_capture(false)
			KEY_F1:
				hud.toggle_qa_panel()
				if hud._panel_qa.visible: _set_mouse_capture(false)
			KEY_F4:
				_on_qa_action("toggle_controls_help")
			KEY_V:
				if Input.is_key_pressed(KEY_SHIFT) and (in_mecha or in_dekaranger_robo or (in_5squad_drive and dekamachine_hangar != null and dekamachine_hangar.is_in_patstriker_cockpit_1p())):
					_on_qa_action("cycle_bridge_shake")
				elif (in_5squad_drive or in_patgyror_flight) and dekamachine_hangar != null:
					dekamachine_hangar.toggle_camera_view()
				elif in_dekaranger_robo:
					dekaranger_robo.toggle_camera_view()
				elif in_mecha:
					mecha.set_first_person(not mecha.is_first_person)
				else: player.set_first_person(not player.is_first_person)
			KEY_C:
				if in_dekaranger_robo and dekaranger_robo != null:
					if Input.is_key_pressed(KEY_SHIFT):
						_toggle_gattai_split()
					elif not dekaranger_robo.is_first_person:
						dekaranger_robo.set_first_person(true)
					else:
						dekaranger_robo.toggle_cockpit_subcam()
				elif in_5squad_drive and dekamachine_hangar != null:
					if dekamachine_hangar.is_in_patstriker_cockpit_1p() and not Input.is_key_pressed(KEY_SHIFT):
						dekamachine_hangar.toggle_patstriker_cockpit_subcam()
					else:
						_toggle_gattai_split()
				elif in_patgyror_flight:
					_toggle_gattai_split()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT) and not mecha.is_first_person:
						_on_qa_action("toggle_telephoto_lens")
					elif not mecha.is_first_person:
						mecha.set_first_person(true)
					else:
						mecha.toggle_cockpit_subcam()
				elif dekaranger_robo != null and dekaranger_robo.combined_active and (dekaranger_robo.is_player_at_boarding_ring(player.global_position) or player.global_position.distance_to(dekaranger_robo.global_position) < 55.0):
					_toggle_gattai_split()
				elif mecha != null and mecha.hq_interior != null and mecha.hq_interior.is_player_in_b1_vault(player.global_position):
					_toggle_gattai_split()
				elif dekamachine_hangar != null and (dekamachine_hangar.is_player_near_control_console(player.global_position) or dekamachine_hangar.is_player_near_deployed_vehicle(player.global_position)):
					_toggle_gattai_split()
				else:
					player.trigger_tactical_dodge()
			KEY_U:
				if in_dekaranger_robo and dekaranger_robo != null:
					dekaranger_robo.trigger_stop_barrier_blast()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_battle_ready_intro()
					else: mecha.trigger_robo_shoulder_cannon()
				elif not in_5squad_drive and not in_patgyror_flight:
					player.trigger_iaido_blink_slash()
			KEY_R:
				if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_gyro_storm()
				elif in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_ground_ultimate_r()
				elif in_dekaranger_robo:
					if Input.is_key_pressed(KEY_SHIFT): _trigger_dual_mecha_sync()
					else: dekaranger_robo.trigger_justice_flash()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT):
						if dekaranger_robo != null and dekaranger_robo.combined_active:
							_trigger_dual_mecha_sync()
						else:
							mecha.trigger_robo_full_burst_allout()
					else: mecha.trigger_form_ultimate_r()
				else:
					player.trigger_rising_vega_fang() # Pass 9: auto-draws sword cleanly; [F10] respawns dummies!
			KEY_B:
				if in_5squad_drive and dekamachine_hangar != null:
					if dekamachine_hangar.is_in_patstriker_cockpit_1p():
						dekamachine_hangar.patstriker_cockpit.press_skill_button(4)
					var car_b := dekamachine_hangar.toggle_patstriker_cockpit_strobe()
					world.set_alert_level(1.0 if car_b else 0.0)
					hud.show_voice_line("PATSTRIKER #01 · ĐÈN CHỚP & CÒI [Z/B]", "Đèn cảnh sát & còi S.P.D. Xe #01: %s!" % ("ĐÃ BẬT" if car_b else "ĐÃ TẮT"), 2.6)
				elif in_patgyror_flight and dekamachine_hangar != null:
					dekamachine_hangar.alert_active = not dekamachine_hangar.alert_active
					world.set_alert_level(1.0 if dekamachine_hangar.alert_active else 0.0)
					if sfx: sfx.play_sfx("spd_siren" if dekamachine_hangar.alert_active else "hq_console_beep", -2.5, 0.0)
				elif in_dekaranger_robo and dekaranger_robo != null:
					if dekaranger_robo.is_first_person and dekaranger_robo.cockpit != null:
						dekaranger_robo.cockpit.press_skill_button(4)
					var dr_b := dekaranger_robo.toggle_cockpit_red_light()
					world.set_alert_level(1.0 if dr_b else 0.0)
				elif in_mecha or in_bridge_walk or (mecha != null and mecha.bridge != null and mecha.bridge.is_player_inside_bridge(player.global_position)):
					var db_b := mecha.toggle_cockpit_red_light()
					world.set_alert_level(1.0 if db_b else 0.0)
				else: player.trigger_spinning_back_slash()
			KEY_L:
				if Input.is_key_pressed(KEY_SHIFT):
					_on_qa_action("cycle_weather")
				else:
					_toggle_day_night()
			KEY_I:
				police_lights_overdrive = not police_lights_overdrive
				if sfx:
					sfx.play_sfx("spd_siren" if police_lights_overdrive else "hq_console_beep", -2.5, 0.0)
				if world != null:
					world.set_alert_level(1.0 if police_lights_overdrive else (1.0 if (mecha != null and mecha.alert_active) else 0.0))
				if hud != null:
					hud.show_voice_line("ĐÈN CẢNH SÁT S.P.D. [I]", "Chế Độ Đèn Còi Cảnh Sát Toàn Đội Hình (DekaMaster · DekaBase · 5 Xe Deka · Dekaranger Robo): %s!" % ("TRUY ĐUỔI CỰC ĐẠI (OVERDRIVE)!" if police_lights_overdrive else "TUẦN TRA TIÊU CHUẨN"), 3.6)
			KEY_N:
				if Input.is_key_pressed(KEY_SHIFT):
					var auto_on := world.toggle_auto_24h()
					hud.show_voice_line("CHU KỲ 24H MEGALO CITY", "Chu kỳ Mặt Trời Ngày-Hoàng Hôn-Đêm Tự Động: %s!" % ("ĐANG CHẠY" if auto_on else "ĐÃ TẮT"), 3.4)
				elif (not in_mecha) and (not in_dekaranger_robo) and (not in_5squad_drive) and (not in_patgyror_flight):
					player.trigger_cross_x_execution() # Pass 9: auto-draws sword cleanly; [L] toggles Day/Night!
				else:
					_toggle_day_night()
			KEY_SPACE:
				if in_patgyror_flight:
					pass # Held VTOL Climb polled continuously in DekaMachineHangarSystem._step_patgyror_flight
				elif in_mecha and mecha != null:
					mecha.trigger_mecha_space_action()
				elif in_dekaranger_robo and dekaranger_robo != null:
					dekaranger_robo.trigger_booster_jump()
				elif not in_5squad_drive:
					player.trigger_jump()
			KEY_P:
				if in_patgyror_flight: _exit_patgyror_flight()
				elif in_5squad_drive: _exit_5squad_drive()
				elif in_dekaranger_robo: _exit_dekaranger_robo()
				elif in_mecha: _stand_up_from_chair()
				else: _sit_down_in_chair(false)
			KEY_Q:
				if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_missiles()
				elif in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_active_vehicle_special_q()
				elif in_dekaranger_robo: dekaranger_robo.trigger_signal_cannon()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_catch_rope()
					else: mecha.trigger_form_special_q()
				else: player.trigger_toggle_sword()
			KEY_O:
				if in_mecha and mecha.form == DekaBaseMechaController.Form.ROBO:
					mecha.trigger_robo_low_sweep_kick()
				elif not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight:
					_toggle_5bay_hangar()
			KEY_E:
				if in_patgyror_flight:
					_exit_patgyror_flight()
					return
				if in_5squad_drive:
					_exit_5squad_drive()
					return
				if in_dekaranger_robo:
					_exit_dekaranger_robo()
					return
				if in_mecha:
					# UNIVERSAL LEAVE CHAIR IN ALL 3 FORMS (HQ 48m · Crawler 39.5m · Robo 75.5m!)
					_stand_up_from_chair()
					return
				if dekaranger_robo != null and dekaranger_robo.is_player_at_boarding_ring(player.global_position):
					_enter_dekaranger_robo()
					return
				if dekamachine_hangar != null and dekamachine_hangar.is_player_near_patstriker_01(player.global_position):
					_enter_patstriker_01_drive(true)
					return
				if dekamachine_hangar != null and dekamachine_hangar.is_player_near_control_console(player.global_position):
					_toggle_5bay_hangar()
					return
				if dekamachine_hangar != null:
					var near_vi := dekamachine_hangar.get_nearest_deployed_vehicle_idx(player.global_position)
					if near_vi >= 0:
						_enter_vehicle_by_index(near_vi, near_vi == 0)
						return
				# 1. Bridge stations (Captain Chair, #1 Red, #2 Blue, #3 Green, Rolling Door / Air-Drop!)
				if mecha.bridge != null and mecha.bridge.is_player_inside_bridge(player.global_position):
					var bres := mecha.bridge.try_interact(player.global_position)
					if bres != "":
						_handle_bridge_interaction(bres)
						return
				# 2. Street Recall Beacon next to Crawler/Robo foot -> Return to Walkable Bridge!
				if mecha.is_player_at_recall_beacon(player.global_position):
					_transitioning = true
					hud.flash_transition(func():
						mecha.set_recall_beacon_visible(false)
						_apply_mode(false, true, false)
						hud.show_voice_line("CẦU CHỈ HUY", "Đã quay lại Cầu Chỉ Huy! Đứng cạnh Ghế Chỉ Huy bấm [E] để ngồi lái tiếp!", 3.6)
						_transitioning = false
					)
					return
				# 3. 6-Floor HQ Interior (B1 5-Vehicle Bays, Elevator, F2 Reactor Boost, F3 DekaRoom Raid!)
				if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_inside_hq(player.global_position):
					if mecha.hq_interior.is_player_in_b1_vault(player.global_position) and not mecha.hq_interior.is_player_in_elevator(player.global_position) and _handle_b1_bay_interact():
						return
					var int_res := mecha.hq_interior.try_interact(player.global_position)
					if int_res == "B1_HANGAR_LAUNCH":
						_toggle_5bay_hangar()
					elif int_res == "F2_REACTOR_BOOST":
						mecha.volcanic_charge = 100.0; mecha._q_cd = 0.0
						if sfx: sfx.play_sfx("hq_cockpit_chime", -2.0, 0.0)
						hud.show_voice_line("LÒ PHẢN ỨNG F2", "Đã nạp đầy 100% Năng lượng Tuyệt Chiêu & hồi ngay Khiên Aegis!", 4.0)
					elif int_res == "F3_RAID_TOGGLE":
						var want_raid := not (monsters_enabled and giant_boss_enabled and world.giant_boss != null and world.giant_boss.combat_ai_enabled)
						set_monsters_enabled(want_raid, false)
						set_giant_boss_enabled(want_raid, want_raid, false)
						if sfx: sfx.play_sfx("spd_siren" if want_raid else "hq_console_beep", -2.5, 0.0)
						hud.show_voice_line("PHÒNG HỌP DEKAROOM F3", "ĐỢT ĐÁNH CHẶN ALIENIZER & BOSS 75M: %s! ([F7] Quái · [F8] Robot Khổng Lồ)" % ("ĐÃ PHÁT ĐỘNG!" if want_raid else "ĐÃ TẮT HÒA BÌNH"), 4.6)
					elif int_res == "BOARD_COCKPIT":
						_sit_down_in_chair(false)
					elif int_res == "TOGGLE_BRIDGE_SHUTTER":
						if mecha.bridge != null:
							mecha.bridge.manual_shutter_open = not mecha.bridge.manual_shutter_open
							hud.show_voice_line("CỬA CUỐN BUỒNG LÁI F5", "Cửa cuốn bạc: %s" % ("ĐANG MỞ" if mecha.bridge.manual_shutter_open else "TỰ ĐỘNG"), 2.4)
					elif int_res != "":
						hud.show_voice_line("CĂN CỨ DEKABASE HQ", int_res, 3.2)
					else:
						hud.show_voice_line("CĂN CỨ DEKABASE HQ", "Đi tới Thang Máy Kính (phải), Lò Phản Ứng F2, Bàn DekaRoom F3, hoặc Buồng Lái F5 để tương tác [E]!", 2.8)
					return
				# 4. Outdoor Hub Stations
				if player.global_position.distance_to(SpdHubWorld.TERMINAL_POS) < 4.8:
					player.trigger_talk_command()
					set_giant_boss_enabled(true, true, false)
					set_monsters_enabled(true, false)
					hud.show_voice_line("BÀN ĐIỀU LỆNH S.P.D.", "Đã triệu hồi & bật AI Robot Khổng Lồ 75m + Quái Alienizer ngoài Đại lộ! ([F7] Quái · [F8] Boss 75m)")
				elif player.global_position.distance_to(SpdHubWorld.BOARDING_PAD_POS) < 5.2:
					_sit_down_in_chair(false)
				else:
					hud.show_voice_line("S.P.D. HUB", "Đi vào Cửa Nhỏ HQ, đứng lên Cổng Khởi Hành [E], hoặc bấm [P] để vào nhanh Buồng Lái!", 3.0)
			KEY_H:
				if Input.is_key_pressed(KEY_SHIFT) and not (in_mecha and mecha != null and mecha.form == DekaBaseMechaController.Form.ROBO):
					_shutdown_5squad_and_45m()
				elif in_5squad_drive and dekamachine_hangar != null and dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO:
					var lp_h := dekamachine_hangar.get_lead_vehicle_pos()
					_apply_mode(false, false, true)
					player.global_position = SpdHubWorld.PLAYER_SPAWN_POS if lp_h.distance_to(SpdHubWorld.MECHA_PARK_POS) < 85.0 else Vector3(lp_h.x - 6.0, 0.05, lp_h.z)
					dekamachine_hangar.request_recall_to_hangar()
				elif in_5squad_drive or in_patgyror_flight:
					_toggle_5bay_hangar()
				elif in_dekaranger_robo:
					_toggle_5bay_hangar()
				elif in_mecha:
					if mecha.form == DekaBaseMechaController.Form.ROBO:
						if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_shield_bash()
						else: mecha.trigger_robo_double_hammer()
				elif dekamachine_hangar != null and dekamachine_hangar.state != DekaMachineHangarSystem.State.DOCKED_IN_HANGAR and (mecha == null or (mecha.form == DekaBaseMechaController.Form.HQ and mecha.global_position.distance_to(SpdHubWorld.MECHA_PARK_POS) < 28.0)):
					_toggle_5bay_hangar()
				else: _recall_mecha_to_hq_hub()
			KEY_Y:
				if in_dekaranger_robo: dekaranger_robo.trigger_rollcall()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_emergency_rollcall()
					else: mecha.trigger_robo_hero_salute()
			KEY_F:
				if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_wapper()
				elif in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_ground_skill_f()
				elif in_dekaranger_robo: dekaranger_robo.trigger_spin_kick()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_heavy_stomp_quake()
					else: mecha.trigger_robo_knee_laser()
				else: player.trigger_whirlwind()
			KEY_J:
				if in_dekaranger_robo:
					if Input.is_key_pressed(KEY_CTRL) and Input.is_key_pressed(KEY_ALT):
						dekaranger_robo.trigger_hit_stagger(dekaranger_robo.global_position - dekaranger_robo.global_transform.basis.z * 60.0)
					elif _judge_active:
						return
					elif world != null and world.giant_boss != null and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
						if sfx: sfx.play_voice("vo_judgement", 0.5, true)
						_on_judgement_started(world.giant_boss)
						hud.show_voice_line("DEKARANGER ROBO (45M)", "JUDGEMENT TIME!! Kết nối Tòa Án Vũ Trụ xét xử Đại Thần Long 82m!", 3.8)
					else:
						hud.show_voice_line("DEKARANGER ROBO (45M)", "Chưa có Boss Khổng Lồ đang hoạt động — bấm [F8] để triệu hồi Boss 82m!", 3.0)
				elif in_mecha:
					if Input.is_key_pressed(KEY_CTRL) and Input.is_key_pressed(KEY_ALT):
						mecha.trigger_robo_hit_stagger(mecha.global_position - mecha.global_transform.basis.z * 85.0, Input.is_key_pressed(KEY_SHIFT))
					elif _judge_active:
						return
					elif world != null and world.giant_boss != null and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
						if sfx: sfx.play_voice("vo_judgement", 0.5, true)
						_on_judgement_started(world.giant_boss)
						hud.show_voice_line("CẦU CHỈ HUY S.P.D.", "JUDGEMENT TIME!! Xét xử Đại Thần Long Daijinryuu 82m! (X = 2× DMG + 100% VOLCANIC!)", 4.2)
					else:
						hud.show_voice_line("CẦU CHỈ HUY S.P.D.", "Chưa có Boss Khổng Lồ đang hoạt động — bấm [F8] để triệu hồi Boss 82m!", 3.0)
				elif in_5squad_drive or in_patgyror_flight:
					if not _judge_active and world != null and world.giant_boss != null and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
						if sfx: sfx.play_voice("vo_judgement", 0.5, true)
						_on_judgement_started(world.giant_boss)
						hud.show_voice_line("ĐỘI XE DEKAMACHINE", "JUDGEMENT TIME!! Kết nối Tòa Án Vũ Trụ xét xử Đại Thần Long 82m!", 3.8)
				else: player.trigger_judgement_time()
			KEY_X:
				if in_patgyror_flight and dekamachine_hangar != null:
					if Input.is_key_pressed(KEY_SHIFT):
						dekamachine_hangar.toggle_formation_detached()
					else:
						dekamachine_hangar.trigger_patgyror_barrel_roll()
				elif in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.toggle_formation_detached()
				elif in_dekaranger_robo: dekaranger_robo.trigger_justice_flash()
				elif in_mecha: mecha.trigger_robo_lookup_lean()
				else: player.trigger_vega_impulse()
			KEY_K:
				if in_dekaranger_robo:
					if Input.is_key_pressed(KEY_CTRL) and Input.is_key_pressed(KEY_ALT):
						dekaranger_robo.trigger_knockdown(dekaranger_robo.global_position - dekaranger_robo.global_transform.basis.z * 60.0)
				elif in_mecha:
					if Input.is_key_pressed(KEY_CTRL) and Input.is_key_pressed(KEY_ALT):
						mecha.trigger_robo_knockdown(mecha.global_position - mecha.global_transform.basis.z * 85.0, Input.is_key_pressed(KEY_SHIFT))
				elif not in_5squad_drive and not in_patgyror_flight: player.trigger_emergency_henshin()
			KEY_ALT:
				pass # Dedicated Hold-[Alt] 360° Free-Look Camera across on-foot, HQ/B1, DekaBase, Dekaranger 45M, 5-Squad & PatGyror!
			KEY_CTRL:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight: player.trigger_phantom_dash()
			KEY_Z:
				if in_5squad_drive and dekamachine_hangar != null:
					var car_z := dekamachine_hangar.toggle_patstriker_cockpit_strobe()
					world.set_alert_level(1.0 if car_z else 0.0)
					hud.show_voice_line("BUỒNG LÁI PATSTRIKER #01 [Z/B]", "Đèn Chớp Cảnh Sát Xe #01: %s!" % ("ĐÃ BẬT" if car_z else "ĐÃ TẮT"), 2.6)
				elif in_patgyror_flight and dekamachine_hangar != null:
					dekamachine_hangar.alert_active = not dekamachine_hangar.alert_active
					world.set_alert_level(1.0 if dekamachine_hangar.alert_active else 0.0)
					if sfx: sfx.play_sfx("spd_siren" if dekamachine_hangar.alert_active else "hq_console_beep", -2.5, 0.0)
					hud.show_voice_line("PAT GYROR #02 · ĐÈN CHỚP & CÒI [Z/B]", "Đèn cảnh sát & còi S.P.D. Máy Bay #02: %s!" % ("ĐÃ BẬT" if dekamachine_hangar.alert_active else "ĐÃ TẮT"), 2.6)
				elif in_mecha and Input.is_key_pressed(KEY_SHIFT):
					mecha.trigger_robo_knee_drop_brace()
				elif in_dekaranger_robo and dekaranger_robo != null:
					var dr_z := dekaranger_robo.toggle_cockpit_red_light()
					world.set_alert_level(1.0 if dr_z else 0.0)
				elif (in_mecha and mecha.is_first_person) or in_bridge_walk or (mecha != null and mecha.bridge != null and mecha.bridge.is_player_inside_bridge(player.global_position)):
					var db_z := mecha.toggle_cockpit_red_light()
					world.set_alert_level(1.0 if db_z else 0.0)
				elif in_mecha:
					mecha.trigger_robo_crouch_toggle()
				else: player.toggle_lock_on()
			KEY_F2:
				_on_qa_action("mode_episode")
			KEY_F3:
				_on_qa_action("mode_hyakunin")
			KEY_F6:
				if sfx:
					var on_bgm := sfx.toggle_bgm_enabled()
					hud.show_voice_line("NHẠC NỀN OST DEKARANGER", "Nhạc nền OST chuẩn phim: %s ([F6] Bật/Tắt)" % ("ĐÃ BẬT" if on_bgm else "ĐÃ TẮT"), 2.5)
			KEY_F7:
				_on_qa_action("toggle_monsters")
			KEY_F8:
				_on_qa_action("toggle_giant_boss")
			KEY_F9:
				_open_role_select_hub(false)
			KEY_F10:
				world.respawn_all_targets()
				hud.show_voice_line("S.P.D. HUB", "Đã đặt lại toàn bộ các mục tiêu tập luyện! [F10]", 2.8)
			KEY_F11:
				_on_qa_action("toggle_city_map")
			KEY_F12:
				if Input.is_key_pressed(KEY_SHIFT):
					_on_qa_action("toggle_settings")
				elif hud != null:
					var mp_on := hud.toggle_move_pad()
					if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.12 if mp_on else 0.90)
					hud.show_voice_line("CỤM NÚT DI CHUYỂN [F12]", "Cụm Nút Di Chuyển Bấm Chuột (W/A/S/D · Shift · Space · Ctrl · Q · E): %s!" % ("ĐÃ HIỆN" if mp_on else "ĐÃ ẨN"), 2.6)
			KEY_BACKSPACE:
				_toggle_gattai_split()
			KEY_T:
				if in_patgyror_flight and dekamachine_hangar != null: dekamachine_hangar.trigger_patgyror_searchlight_mark()
				elif in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.trigger_ground_skill_t()
				elif in_dekaranger_robo: dekaranger_robo.trigger_patarmor_flash()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_head_butt_ram()
					else: mecha.trigger_robo_eye_laser()
				else: player.trigger_talk_command()
			KEY_G:
				if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_gyro_wapper()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_power_roar()
					else: mecha.trigger_robo_look_sweep()
				elif not in_5squad_drive and not in_patgyror_flight:
					player.trigger_rollcall()
			KEY_0:
				if Input.is_key_pressed(KEY_SHIFT):
					_on_qa_action("teleport_b1")
				elif in_5squad_drive or in_patgyror_flight:
					_enter_vehicle_by_index(4, false)
				elif not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null:
					if mecha.hq_interior.is_player_in_elevator(player.global_position) or mecha.hq_interior.is_player_at_open_elevator_door(player.global_position):
						if not mecha.hq_interior.b1_connected:
							mecha.hq_interior.command_elevator_to(0)
							hud.show_voice_line("THANG MÁY KÍNH", "Hầm B1 chỉ kết nối tại Bãi Đáp S.P.D.! Bấm [Shift+0] dịch chuyển nhanh xuống Hầm 5 Xe hoặc [H] đưa HQ về bãi đáp.", 4.2)
						else:
							mecha.hq_interior.command_elevator_to(HqWalkableInterior.FLOOR_IDX_B1)
							hud.show_voice_line("THANG MÁY KÍNH", "Đang hạ xuống Tầng Hầm B1 · Kho Vòm 5 Xe DekaMachine (-11m)!", 3.0)
					elif mecha.hq_interior.is_player_inside_hq(player.global_position):
						var nf0: int = int(mecha.hq_interior.get_floor_hud_info(player.global_position).get("floor_idx", 0))
						if not mecha.hq_interior.elev_moving and mecha.hq_interior.current_floor_idx == nf0:
							hud.show_voice_line("KHO HẦM B1 (-11m)", "Thang máy đang mở tại %s! Bước vào thang bấm [E / 0], đi Cầu Thang Bộ rẽ phải, hoặc bấm [Shift+0] xuống thẳng Hầm B1!" % HqWalkableInterior.FLOOR_CODES[nf0], 4.2)
						else:
							mecha.hq_interior.command_elevator_to(nf0)
							hud.show_voice_line("KHO HẦM B1 (-11m)", "Đã gọi Thang Máy về tầng này! Bước vào bấm [E / 0], đi Cầu Thang Bộ rẽ phải, hoặc bấm [Shift+0] để xuống thẳng Hầm B1!", 4.2)
					else:
						_enter_vehicle_by_index(4, false)
				else:
					_enter_vehicle_by_index(4, false)
			KEY_1:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(0); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển đến F1 · Sảnh An Ninh (0m)", 2.5)
				else:
					_request_form_switch(DekaBaseMechaController.Form.HQ)
			KEY_2:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(1); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển đến F2 · Kho Kỹ Thuật (12m)", 2.5)
				else:
					_request_form_switch(DekaBaseMechaController.Form.CRAWLER)
			KEY_3:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(2); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển đến F3 · Phòng Họp DekaRoom (28m)", 2.5)
				elif Input.is_key_pressed(KEY_SHIFT):
					_toggle_dekabase_88m_ai()
				else:
					_request_form_switch(DekaBaseMechaController.Form.ROBO)
			KEY_4:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(3); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển đến F4 · Sảnh Kính Xanh Atrium (40m)", 2.5)
				elif Input.is_key_pressed(KEY_SHIFT):
					_toggle_dekaranger_wingman()
				else:
					_enter_dekaranger_robo()
			KEY_5:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and not in_patgyror_flight and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(4); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển lên F5 · Buồng Lái Chỉ Huy (48m)!", 3.0)
				elif Input.is_key_pressed(KEY_SHIFT):
					_toggle_5squad_autodrive()
				else:
					_toggle_5bay_hangar()
			KEY_6:
				if in_5squad_drive and dekamachine_hangar != null and Input.is_key_pressed(KEY_SHIFT):
					dekamachine_hangar.cycle_ground_vehicle()
				else:
					_enter_vehicle_by_index(0, true)
			KEY_7:
				if Input.is_key_pressed(KEY_SHIFT):
					_toggle_unmanned_ai_master()
				else:
					_enter_patgyror_flight()
			KEY_8:
				_enter_vehicle_by_index(2, false)
			KEY_9:
				_enter_vehicle_by_index(3, false)
			KEY_M:
				_toggle_tactical_map()
			KEY_BRACKETLEFT:
				if mecha != null and mecha.bridge != null and (in_mecha or in_bridge_walk or mecha.bridge.is_player_inside_bridge(player.global_position)):
					var lbl_st: String = str(mecha.bridge.toggle_team_stations_mode())
					hud.show_voice_line("CHẾ ĐỘ SÀN BUỒNG LÁI [ [ ]", "Đã chuyển bố trí Buồng Lái: %s!" % lbl_st, 3.8)
			KEY_BRACKETRIGHT:
				if in_dekaranger_robo or in_5squad_drive or in_mecha or in_bridge_walk or (mecha != null and mecha.bridge != null and mecha.bridge.is_player_inside_bridge(player.global_position)):
					_on_qa_action("toggle_volcanic_dark")
			KEY_BACKSLASH:
				if mecha != null and mecha.bridge != null and (in_mecha or in_bridge_walk or mecha.bridge.is_player_inside_bridge(player.global_position)):
					var lbl_fm: String = str(mecha.bridge.cycle_cockpit_form_override())
					hud.show_voice_line("2 DẠNG BUỒNG LÁI [ \\ ]", lbl_fm, 3.8)


func _physics_process(delta: float) -> void:
	if _role_hub_active:
		return
	if not in_mecha and mecha != null:
		if in_bridge_walk and player != null and mecha.bridge != null and (mecha._is_transforming or mecha.is_film_transform_active()):
			player.global_position = mecha.bridge.get_chair_stand_world_pos()
			player.velocity = Vector3.ZERO
		if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.enabled_walkable:
			if not mecha.hq_interior.visible and (not in_bridge_walk or (mecha.bridge != null and (mecha.bridge.cockpit_door_open > 0.005 or not mecha.bridge.is_player_inside_bridge(player.global_position)))):
				var hq_lp_p := mecha.hq_interior.to_local(player.global_position)
				if hq_lp_p.length_squared() < 7744.0 or mecha.hq_interior.is_player_inside_hq(player.global_position):
					mecha.hq_interior.visible = true
			mecha.hq_interior.step_with_player(delta, player)
		if mecha.bridge != null and mecha.bridge.visible:
			mecha.bridge.step_bridge(delta, player.global_position, true, mecha.alert_active)
			if in_bridge_walk and player != null:
				var br_mag := mecha.bridge.get_bridge_rumble_magnitude()
				if br_mag > 0.04:
					player.shake_strength = maxf(player.shake_strength, br_mag * 0.42)


func _process(delta: float) -> void:
	if _role_hub_active:
		_update_role_hub_camera(delta)
		if _cli_shot_path != "":
			_frame_count += 1
			if _frame_count >= _cli_frames:
				var img_r := get_viewport().get_texture().get_image()
				var err_r := img_r.save_png(_cli_shot_path)
				print("CLI_SHOT_SAVED: %s (err=%d, preset=%s, role_hub=true)" % [_cli_shot_path, err_r, _cli_preset])
				get_tree().quit(0)
		return

	if mecha != null and mecha.is_film_transform_active():
		if mouse_captured:
			_set_mouse_capture(false)
		var lbs := mecha.get_film_transform_labels()
		hud.set_cinema_mode(true, lbs[0], lbs[1], mecha.is_film_transform_paused(), mecha.get_film_transform_progress(), mecha.get_film_transform_slate())
	elif dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning() and _cli_shot_path == "":
		if mouse_captured:
			_set_mouse_capture(false)
		var hci := dekamachine_hangar.get_cinema_hud_info()
		if bool(hci.get("active", false)):
			hud.set_hangar_cinema_mode(true, str(hci["title"]), str(hci["sub"]), float(hci["prog"]), str(hci["slate"]), hci["accent"] as Color)
		else:
			hud.set_cinema_mode(false)
	elif hud != null and not _cli_preset.begins_with("v5_cinema_") and not _cli_preset.begins_with("v6_p6_") and not _cli_preset.begins_with("v7_p1") and not _cli_preset.begins_with("v7_p2") and not _cli_preset.begins_with("v7_p3") and not _cli_preset.begins_with("v7_p4") and _cli_preset != "qa_cinema_f5_toei_pro":
		hud.set_cinema_mode(false)
		hud.set_transform_director_bar(false)

	# Step Toei JUDGEMENT TIME! Galactic Court O/X Roulette!
	if _judge_active:
		if _judge_spinning:
			_judge_timer += delta
			_judge_tick_cd -= delta
			if _judge_tick_cd <= 0.0:
				_judge_tick_cd = 0.11
				_judge_show_x = not _judge_show_x
				if sfx: sfx.play_sfx("judge_tick_x" if _judge_show_x else "judge_tick_o", -4.0)
				hud.update_judgement_overlay(true, true, _judge_show_x, "ĐANG XÉT XỬ TỘI DANH TẠI TÒA ÁN VŨ TRỤ... (O / X)")
			if _judge_timer >= 1.75:
				_judge_spinning = false
				_judge_hold_t = 1.85
				var is_minor: bool = is_instance_valid(_judge_target) and (_judge_target.get("archetype") == AlienizerAiDirector.Archetype.ANAROID)
				var guilty: bool = (not is_minor) or (randf() < 0.80)
				if sfx:
					sfx.play_sfx("judge_guilty" if guilty else "judge_innocent", -1.0, 0.0)
					if guilty:
						sfx.play_voice("vo_dr_delete_approved" if active_hero_role == "dekared" else "vo_delete_approved", 0.5, false)
				if guilty:
					player.vega_gauge = 100.0
					if is_instance_valid(_judge_target) and _judge_target.has_method("set_judged_guilty"):
						_judge_target.set_judged_guilty(true)
					var judged_giant := (world != null and _judge_target == world.giant_boss)
					if in_patgyror_flight or in_5squad_drive:
						if dekamachine_hangar != null:
							dekamachine_hangar.pg_gauge = 100.0
							dekamachine_hangar.sq_gauge = 100.0
						if in_patgyror_flight:
							hud.update_judgement_overlay(true, false, true, "X  DELETION APPROVED!!  (2× DMG · 100%% GYRO GAUGE · BẤM [R] GYRO STORM!!)")
							hud.show_voice_line("DEKABLUE #02 · PAT GYROR", "PHÊ CHUẨN XÓA SỔ! 100%% Năng Lượng — khai hỏa [R] GYRO STORM!!", 4.4)
						else:
							hud.update_judgement_overlay(true, false, true, "X  DELETION APPROVED!!  (2× DMG · 100%% SQUAD GAUGE · BẤM [R] ĐỘI HÌNH TỔNG LỰC!!)")
							hud.show_voice_line("ĐỘI HÌNH 5 XE DEKAMACHINE", "PHÊ CHUẨN XÓA SỔ! 100%% Năng Lượng — bấm ngay [R] kích hoạt Tuyệt Chiêu 5 Xe!!", 4.4)
					elif judged_giant or in_mecha or in_dekaranger_robo:
						mecha.volcanic_charge = 100.0
						if dekaranger_robo != null:
							dekaranger_robo.justice_charge = 100.0
						if in_dekaranger_robo:
							hud.update_judgement_overlay(true, false, true, "X  DELETION APPROVED!!  (BOSS 2× DMG · 100%% JUSTICE · [R / X] JUSTICE FLASH!!)")
							hud.show_voice_line("DEKARED #01 · DEKARANGER ROBO (45M)", "PHÊ CHUẨN XÓA SỔ ĐẠI THẦN LONG! 100%% JUSTICE — bấm ngay [R] hoặc [X] trảm JUSTICE FLASH!!", 4.6)
						else:
							hud.update_judgement_overlay(true, false, true, "X  DELETION APPROVED!!  (BOSS 2× DMG · 100%% CHARGE · [R] VOLCANIC / [Shift+R] FULL BURST!)")
							hud.show_voice_line("CẦU CHỈ HUY S.P.D.", "PHÊ CHUẨN XÓA SỔ ĐẠI THẦN LONG! Toàn pháo 100%% — khai hỏa [R] VOLCANIC BUSTER hoặc [Shift+R] FULL BURST!!", 4.6)
					else:
						var j_spk := "DEKARED #01" if active_hero_role == "dekared" else "DEKAMASTER #100"
						var j_ult := "HYBRID MAGNUM" if active_hero_role == "dekared" else "VEGA IMPULSE"
						hud.update_judgement_overlay(true, false, true, "X  DELETION APPROVED!!  (PHÊ CHUẨN XÓA SỔ · 2× DMG · BẤM [X] %s!)" % j_ult)
						hud.show_voice_line(j_spk, "XÓA SỔ ĐƯỢC PHÊ CHUẨN! Bấm ngay [X] để phóng %s kết liễu!!" % j_ult, 4.2)
				else:
					if is_instance_valid(_judge_target) and _judge_target.has_method("contain_not_guilty"):
						_judge_target.contain_not_guilty()
					var j_spk2 := "DEKARED #01" if active_hero_role == "dekared" else "DEKAMASTER #100"
					hud.update_judgement_overlay(true, false, false, "O  NOT GUILTY / CONTAINMENT!  (ĐÃ KHỐNG CHẾ BẮT GIỮ!)")
					hud.show_voice_line(j_spk2, "Phán quyết Vô Tội — Khống chế bắt sống an toàn!", 3.2)
		else:
			_judge_hold_t -= delta
			if _judge_hold_t <= 0.0:
				_judge_active = false
				hud.update_judgement_overlay(false, false, true, "")

	var any_mecha := in_mecha or in_dekaranger_robo or in_5squad_drive or in_patgyror_flight
	var hng_cinema_hide_player := (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning() and dekamachine_hangar.launch_mode != DekaMachineHangarSystem.LaunchMode.ROBO_AUX_FLANK)
	var tf_bridge_hide_player := (in_bridge_walk and mecha != null and mecha.is_film_transform_active())
	if player != null and not any_mecha and not _role_hub_active and _cli_shot_path == "":
		var want_p_vis := (not hng_cinema_hide_player) and (not tf_bridge_hide_player)
		if player.visible != want_p_vis:
			player.visible = want_p_vis
	if dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning() and _cli_shot_path == "":
		var keep_robo_cam := in_mecha and dekamachine_hangar.launch_mode == DekaMachineHangarSystem.LaunchMode.ROBO_AUX_FLANK
		if not keep_robo_cam:
			var c_cam := dekamachine_hangar.get_active_camera()
			if c_cam != null and not c_cam.current:
				c_cam.make_current()
	# Match _radar 12 Hz redraw cadence (0.083s) instead of rebuilding blip lists at 167+ Hz!
	_radar_blip_accum += delta
	if _radar_blip_accum >= 0.083 or _cli_shot_path != "":
		_radar_blip_accum = 0.0
		_radar_blips.clear()
		_radar_blips.append(_blip_boarding)
		_radar_blips.append(_blip_terminal)
		_radar_blips.append(_blip_hangar)
		var dyn_idx := 0
		if dekamachine_hangar != null and dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
			for vp in dekamachine_hangar.get_vehicle_world_positions():
				if dyn_idx >= _blip_dyn_pool.size():
					_blip_dyn_pool.append({"pos": vp, "color": Color(0.28, 0.94, 1.0), "radius": 3.4})
				var bd: Dictionary = _blip_dyn_pool[dyn_idx]
				bd["pos"] = vp; bd["color"] = Color(0.28, 0.94, 1.0); bd["radius"] = 3.4
				_radar_blips.append(bd)
				dyn_idx += 1
		if dekaranger_robo != null and dekaranger_robo.combined_active and not in_dekaranger_robo:
			_blip_dkr_robo["pos"] = dekaranger_robo.global_position
			_radar_blips.append(_blip_dkr_robo)
		if ai_director != null and ai_director.mode != AlienizerAiDirector.GameMode.SANDBOX:
			_radar_blips.append_array(ai_director.get_radar_blips())
		if mecha.recall_beacon_active:
			_blip_recall["pos"] = mecha.get_airdrop_ground_world_pos()
			_radar_blips.append(_blip_recall)
		var near_t := false
		var engage_r2 := 1936.0 if (active_hero_role == "dekared" and player.weapon_drawn) else 11.56
		for d in world.dummies_foot:
			if is_instance_valid(d) and d.entity_enabled and not d.is_ko:
				if dyn_idx >= _blip_dyn_pool.size():
					_blip_dyn_pool.append({"pos": d.global_position, "color": Color(1.0, 0.52, 0.18), "radius": 3.5})
				var td: Dictionary = _blip_dyn_pool[dyn_idx]
				td["pos"] = d.global_position; td["color"] = Color(1.0, 0.52, 0.18); td["radius"] = 3.5
				_radar_blips.append(td)
				dyn_idx += 1
				if not any_mecha and player.global_position.distance_squared_to(d.global_position) < engage_r2:
					near_t = true
		if not any_mecha and not near_t and ai_director != null:
			for u in ai_director._active_units:
				if is_instance_valid(u) and not u.is_ko and player.global_position.distance_squared_to(u.global_position) < engage_r2:
					near_t = true
					break
		_near_trooper_cached = near_t
		var b_dist := -1.0
		if is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
			_blip_boss["pos"] = world.giant_boss.global_position
			_radar_blips.append(_blip_boss)
			var ref_p := dekaranger_robo.global_position if in_dekaranger_robo else (mecha.global_position if (in_mecha or in_bridge_walk) else player.global_position)
			b_dist = ref_p.distance_to(world.giant_boss.global_position)
		_boss_dist_cached = b_dist
	var near_trooper := _near_trooper_cached
	var boss_dist := _boss_dist_cached
	var blips := _radar_blips

	var hq_info := {}
	var bridge_info := {}
	var inside_hq_now := false
	var inside_bridge_now := false
	var upper_cutaway := false
	if not any_mecha and mecha != null:
		if mecha.bridge != null:
			if in_bridge_walk and absf(mecha.bridge.to_local(player.global_position).y) > 4.5:
				var in_hq_walk_ok: bool = (mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_inside_hq(player.global_position))
				if in_hq_walk_ok:
					in_bridge_walk = false
					mecha.set_bridge_walk_mode(false)
					mecha.hq_interior.visible = true
					mecha.hq_interior.force_refresh_culling(player.global_position)
				else:
					player.global_position = mecha.bridge.get_chair_stand_world_pos()
					player.velocity = Vector3.ZERO
			inside_bridge_now = mecha.bridge.is_player_inside_bridge(player.global_position)
			if mecha.form == DekaBaseMechaController.Form.HQ and not _transitioning and not mecha._is_transforming and not mecha.is_film_transform_active():
				if in_bridge_walk and not inside_bridge_now:
					in_bridge_walk = false
					mecha.set_bridge_walk_mode(false)
					if mecha.hq_interior != null:
						mecha.hq_interior.visible = true
						mecha.hq_interior.force_refresh_culling(player.global_position)
				elif not in_bridge_walk and inside_bridge_now and mecha.bridge.visible:
					in_bridge_walk = true
					mecha.set_bridge_walk_mode(true)
			if in_bridge_walk or (mecha.form == DekaBaseMechaController.Form.HQ and inside_bridge_now):
				bridge_info = mecha.bridge.get_bridge_hud_info(mecha.auto_turret_enabled)
				bridge_info["in_bridge"] = inside_bridge_now or in_bridge_walk
		if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null:
			hq_info = mecha.hq_interior.get_floor_hud_info(player.global_position)
			inside_hq_now = bool(hq_info.get("inside_hq", false))
			var fl_idx: int = int(hq_info.get("floor_idx", 0))
			upper_cutaway = inside_hq_now and (fl_idx == 3 or fl_idx == 4)
			if bool(hq_info.get("in_elevator", false)):
				player.set_camera_context(2)
			elif inside_hq_now and fl_idx == HqWalkableInterior.FLOOR_IDX_B1 and not mecha.hq_interior.is_player_on_stairwell(player.global_position):
				player.set_camera_context(3)
			elif inside_hq_now or inside_bridge_now:
				player.set_camera_context(1)
			else:
				player.set_camera_context(0)
		elif in_bridge_walk or inside_bridge_now:
			player.set_camera_context(1)
		else:
			player.set_camera_context(0)

	var obs_cam_cur := get_viewport().get_camera_3d()
	var obs_world_p := obs_cam_cur.global_position if obs_cam_cur != null else player.global_position
	var cam_inside_hq := false
	var cam_inside_bridge := false
	var b1_cinema_on: bool = (mecha != null and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior._b1_cinema_force_visible)
	var hng_cinema_outdoors: bool = (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning() and not b1_cinema_on)
	# Sync HQ Interior visibility BEFORE evaluating upper_cutaway so MidNose/DogHead can NEVER be cut away while hq_interior is hidden!
	if mecha != null and mecha.hq_interior != null and mecha.form == DekaBaseMechaController.Form.HQ:
		var f5_door_open := (mecha.bridge != null and mecha.bridge.cockpit_door_open > 0.005)
		if mecha.bridge != null:
			mecha.hq_interior.cockpit_door_open = mecha.bridge.cockpit_door_open
		var near_f5_exit := (mecha.bridge != null and inside_bridge_now and mecha.bridge.to_local(player.global_position).x > 1.8)
		var hq_lp := mecha.hq_interior.to_local(player.global_position)
		var cam_hq_lp := mecha.hq_interior.to_local(obs_world_p)
		var near_hq_ext := (hq_lp.x * hq_lp.x + hq_lp.z * hq_lp.z < 7744.0) or (cam_hq_lp.x * cam_hq_lp.x + cam_hq_lp.z * cam_hq_lp.z < 7744.0)
		var near_f1_entry := (not any_mecha) and (not inside_bridge_now) and (not mecha.hq_interior.are_all_f1_doors_closed() or near_hq_ext)
		var show_in_hq := inside_hq_now and ((not inside_bridge_now) or f5_door_open or near_f5_exit)
		var want_hq_int := b1_cinema_on or ((not hng_cinema_outdoors) and (show_in_hq or near_f1_entry))
		if mecha.hq_interior.visible != want_hq_int:
			mecha.hq_interior.visible = want_hq_int
			if want_hq_int:
				mecha.hq_interior.force_refresh_culling(player.global_position)
	if mecha != null:
		if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null:
			cam_inside_hq = mecha.hq_interior.is_camera_inside_hq(obs_world_p) if upper_cutaway else mecha.hq_interior.is_player_inside_hq(obs_world_p)
		if mecha.bridge != null and mecha.bridge.visible:
			cam_inside_bridge = mecha.bridge.is_player_inside_bridge(obs_world_p)
		# Never cut away HQ upper nose/DogHead when camera is outdoors OR when hq_interior is hidden outside F5 Bridge!
		var hq_int_vis_ok: bool = (mecha.hq_interior != null and mecha.hq_interior.visible) or inside_bridge_now
		mecha.set_hq_upper_cutaway(upper_cutaway and hq_int_vis_ok and (cam_inside_hq or inside_bridge_now))
		if mecha.has_method("set_hq_hull_occluder_indoor_suppress"):
			mecha.set_hq_hull_occluder_indoor_suppress(inside_hq_now or cam_inside_hq or inside_bridge_now or cam_inside_bridge)
		mecha.camera_indoors = cam_inside_hq or cam_inside_bridge or (in_mecha and mecha.is_first_person) or in_bridge_walk

	if world != null and world._showcase_rim_light != null and world._showcase_rim_light.visible:
		world._showcase_rim_light.visible = false
	var in_patstriker_1p: bool = (in_dekaranger_robo and dekaranger_robo != null and dekaranger_robo.is_first_person and dekaranger_robo.cockpit != null and dekaranger_robo.cockpit.cockpit_active) or (in_5squad_drive and dekamachine_hangar != null and dekamachine_hangar.is_in_patstriker_cockpit_1p())
	world.set_indoor_ssr(cam_inside_hq or cam_inside_bridge or in_bridge_walk or in_patstriker_1p)
	var nf_cur: float = maxf(world._night_blend, world._sunset_blend * 0.68) if world != null else 0.0
	var any_alert: bool = police_lights_overdrive or (mecha != null and mecha.alert_active) or (dekamachine_hangar != null and dekamachine_hangar.alert_active) or (dekaranger_robo != null and dekaranger_robo.alert_active)
	if player != null:
		player.env_night_factor = nf_cur
		player.police_alert_boost = 1.0 if any_alert else 0.0
		player.is_indoors = inside_hq_now or inside_bridge_now or in_bridge_walk
	if mecha != null:
		mecha.env_night_factor = nf_cur
		mecha.police_overdrive = police_lights_overdrive
	if dekamachine_hangar != null:
		dekamachine_hangar.env_night_factor = nf_cur
		dekamachine_hangar.police_overdrive = police_lights_overdrive
	if dekaranger_robo != null:
		dekaranger_robo.env_night_factor = nf_cur
		dekaranger_robo.police_overdrive = police_lights_overdrive
	# Pass 7/8 Zero-Quality-Loss Enclosed-Room (B1 Vault, F1 Closed-Doors Lobby & F3 DekaRoom), Tight-Indoor-Sun & Far-Bridge Culling:
	# CRITICAL CONTINUITY: When Launch/Recall cinema camera is filming HQ/Crawler outdoors (even if player pressed [E] inside B1!),
	# NEVER cull the outer HQ shell or Megalo City skyline! Conversely, during B1 Beat-1 cinema, cleanly apply B1 enclosed culling!
	if hng_cinema_outdoors:
		hq_info = {}
		bridge_info = {}
	var py_cur := player.global_position.y
	var hq_lp_cur := mecha.hq_interior.to_local(player.global_position) if (mecha != null and mecha.hq_interior != null) else Vector3(0.0, 0.0, 999.0)
	var f1_near_glass_door := (hq_lp_cur.z < -10.2) or (hq_lp_cur.z > 6.4) or (absf(hq_lp_cur.x) < 5.5 and hq_lp_cur.z < -5.8)
	var in_hq_vert_shaft := inside_hq_now and mecha != null and mecha.hq_interior != null and (mecha.hq_interior.is_player_on_stairwell(player.global_position) or mecha.hq_interior.is_player_in_elevator(player.global_position))
	var enclosed_b1 := b1_cinema_on or ((not hng_cinema_outdoors) and inside_hq_now and py_cur < -2.40)
	var enclosed_f1 := (not hng_cinema_outdoors) and (not b1_cinema_on) and inside_hq_now and (not f1_near_glass_door) and py_cur >= -2.40 and py_cur < 9.5 and mecha != null and mecha.hq_interior != null and mecha.hq_interior.are_all_f1_doors_closed()
	# Windowless F3 DekaRoom ONLY inside the F3 room hall (NEVER while in glass Stairwell or glass Turbolift -> 0 outdoor void leak!)
	var enclosed_f3 := (not hng_cinema_outdoors) and (not b1_cinema_on) and inside_hq_now and (not in_hq_vert_shaft) and hq_lp_cur.z < 3.6 and py_cur >= 27.2 and py_cur <= 35.8
	var enclosed_outdoor_cull := enclosed_f1 or enclosed_f3 or enclosed_b1
	var tight_sun := (not hng_cinema_outdoors) and (b1_cinema_on or in_bridge_walk or (in_mecha and mecha != null and mecha.is_first_person) or (inside_hq_now and (py_cur < 38.0 or py_cur >= 47.0)))
	if world != null and mecha != null:
		var crwl_excl := (mecha.form == DekaBaseMechaController.Form.CRAWLER) and mecha.is_bay_movement_locked()
		var sq_excl := (dekamachine_hangar != null and dekamachine_hangar.state != DekaMachineHangarSystem.State.DOCKED_IN_HANGAR and dekamachine_hangar.state != DekaMachineHangarSystem.State.COMBINED_ROBO_45M)
		if crwl_excl:
			world.set_active_city_traffic_exclusion(true, mecha.global_position, 92.0)
		elif sq_excl:
			var sq_ctr := dekamachine_hangar.get_lead_vehicle_pos()
			world.set_active_city_traffic_exclusion(true, sq_ctr, 64.0)
		else:
			world.set_active_city_traffic_exclusion(false, mecha.global_position, 92.0)
		var hq_at_home_pad := (mecha.form == DekaBaseMechaController.Form.HQ) and (mecha.global_position.distance_squared_to(SpdHubWorld.MECHA_PARK_POS) < 144.0)
		world.set_active_city_shaft_hatches_closed(not hq_at_home_pad)
		if mecha.hq_interior != null:
			mecha.hq_interior.b1_connected = hq_at_home_pad
	world.set_enclosed_f3_mode(enclosed_f3 or enclosed_b1, tight_sun, enclosed_f1, any_mecha, enclosed_b1)
	var hq_fl_amb := -1
	if b1_cinema_on or enclosed_b1:
		hq_fl_amb = HqWalkableInterior.FLOOR_IDX_B1
	elif inside_hq_now and not hng_cinema_outdoors:
		hq_fl_amb = int(hq_info.get("floor_idx", -1))
	world.set_hq_floor_studio_ambient(hq_fl_amb)
	var in_bridge_1p: bool = (mecha != null and mecha.bridge != null and (in_bridge_walk or cam_inside_bridge or (in_mecha and mecha.is_first_person)))
	if in_bridge_1p:
		world.set_cockpit_studio_ambient(true, mecha.bridge.studio_amb_col, mecha.bridge.studio_amb_energy, 0.62, mecha.bridge.studio_kill_sky_refl)
	elif in_patstriker_1p:
		var ps_ck := dekamachine_hangar.patstriker_cockpit if (in_5squad_drive and dekamachine_hangar != null and dekamachine_hangar.patstriker_cockpit != null) else dekaranger_robo.cockpit
		world.set_cockpit_studio_ambient(true, ps_ck.studio_amb_col, ps_ck.studio_amb_energy, 0.38, false)
	else:
		world.set_cockpit_studio_ambient(false)
	if world != null:
		var in_dark_or_b1 := enclosed_b1 or (nf_cur > 0.35)
		var cam_indoor_now := cam_inside_hq or cam_inside_bridge or in_bridge_walk or in_patstriker_1p or enclosed_b1 or enclosed_f1 or enclosed_f3
		world.update_hero_rim_and_optics(obs_cam_cur, cam_indoor_now, in_dark_or_b1, in_patstriker_1p or in_bridge_1p, delta)
		var iris_z := 1 if enclosed_b1 else (2 if (inside_hq_now or inside_bridge_now) else 0)
		world.update_iris_adaptation_zone(iris_z)
	if mecha != null and mecha.has_method("set_hq_enclosed_f3_cull"):
		# Never hide outer HQ building shell on F1 (visible through Front/Canyon/Rear glass doors!); only cull on windowless F3 & subterranean B1!
		mecha.set_hq_enclosed_f3_cull(enclosed_f3 or enclosed_b1)
	# Hide outdoor floating enemy HP labels & Hub kiosks while walking indoors OR during cinematic transformation/cut-in OR Crawler/Robo deploy!
	var in_tf_cutin: bool = (mecha != null and mecha.transform_director != null and (bool(mecha.transform_director.active) or bool(mecha.transform_director._qa_freeze_beat0)))
	var clean_cinema_scene: bool = in_tf_cutin or _cli_preset.begins_with("v5_cinema_") or _cli_preset.begins_with("v6_p6_") or _cli_preset.begins_with("v7_p1") or _cli_preset.begins_with("v7_p2") or _cli_preset.begins_with("v7_p3") or _cli_preset.begins_with("v7_p4") or _cli_preset == "v7_p6_megalo_crwl33"
	var hide_hub_kiosks: bool = clean_cinema_scene or enclosed_b1 or enclosed_f3 or (mecha != null and mecha.form != DekaBaseMechaController.Form.HQ)
	world.set_cinema_backdrop_clean(clean_cinema_scene)
	if world._hub_stations_root != null:
		world._hub_stations_root.visible = not hide_hub_kiosks
	if dekaranger_robo != null:
		var want_dkr := dekaranger_robo.combined_active and not (enclosed_outdoor_cull or clean_cinema_scene)
		if dekaranger_robo.visible != want_dkr:
			dekaranger_robo.visible = want_dkr
		if dekaranger_robo._anim != null and dekaranger_robo._anim.active != want_dkr:
			dekaranger_robo._anim.active = want_dkr
	if mecha != null:
		_blip_hangar["pos"] = mecha.global_position
	if dekamachine_hangar != null:
		var want_hng := enclosed_b1 or b1_cinema_on or hng_cinema_outdoors or (inside_hq_now and mecha != null and mecha.hq_interior != null and mecha.hq_interior.is_player_approaching_b1(player.global_position)) or not (enclosed_outdoor_cull or clean_cinema_scene)
		if dekamachine_hangar.visible != want_hng:
			dekamachine_hangar.visible = want_hng
		dekamachine_hangar.set_observer_world_pos(obs_world_p, player.global_position)
	if mecha != null and mecha.bridge != null and mecha.form == DekaBaseMechaController.Form.HQ and not in_tf_cutin:
		var on_f4_vert := inside_hq_now and py_cur >= 40.5 and mecha.hq_interior != null and (mecha.hq_interior.is_player_on_stairwell(player.global_position) or mecha.hq_interior.is_player_in_elevator(player.global_position))
		var near_f5_bridge := in_mecha or in_bridge_walk or (inside_hq_now and (py_cur >= 45.5 or on_f4_vert))
		if mecha.bridge.visible != near_f5_bridge:
			mecha.bridge.visible = near_f5_bridge
		if not near_f5_bridge and mecha.bridge.has_method("set_subviewport_active"):
			mecha.bridge.set_subviewport_active(false)
	var show_enemy_labels := hud.visible and not (inside_hq_now or in_bridge_walk or in_tf_cutin)
	var dummy_lbl_v := 1 if (show_enemy_labels and (ai_director == null or ai_director.mode == AlienizerAiDirector.GameMode.SANDBOX)) else 0
	if dummy_lbl_v != _last_dummy_lbl_vis:
		_last_dummy_lbl_vis = dummy_lbl_v
		for d in world.dummies_foot:
			if is_instance_valid(d): d.set_hp_label_visible(dummy_lbl_v == 1)
	if is_instance_valid(world.giant_boss):
		var fp_m := (in_mecha and mecha.is_first_person) or (in_dekaranger_robo and dekaranger_robo != null and dekaranger_robo.is_first_person)
		# Hide redundant 3D overhead HP bar when piloting Mecha (crisp 2D Top-Center Boss Bar already displays Daijinryuu's HP!)
		var boss_lbl_v := 1 if (show_enemy_labels and not any_mecha and not fp_m and _cli_preset == "" and boss_dist > 0.0 and boss_dist < 140.0) else 0
		if boss_lbl_v != _last_boss_lbl_vis:
			_last_boss_lbl_vis = boss_lbl_v
			world.giant_boss.set_hp_label_visible(boss_lbl_v == 1)
	if ai_director != null:
		var ai_lbl_v := 1 if show_enemy_labels else 0
		if ai_lbl_v != _last_ai_lbl_vis:
			_last_ai_lbl_vis = ai_lbl_v
			ai_director.set_all_labels_visible(show_enemy_labels)
	var beacon_hide := (not hud.visible) or any_mecha or inside_hq_now or (ai_director != null and ai_director.mode != AlienizerAiDirector.GameMode.SANDBOX) or _cli_preset.begins_with("v3_")
	var beacon_hide_i := 1 if beacon_hide else 0
	if beacon_hide_i != _last_beacon_hide or (not beacon_hide and player.global_position.distance_squared_to(_last_beacon_pos) > 0.0625):
		_last_beacon_hide = beacon_hide_i
		_last_beacon_pos = player.global_position
		world.update_beacon_proximity(player.global_position, beacon_hide)

	var hng_busy: bool = (dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning())
	if inside_hq_now and not _was_inside_hq and _cli_preset == "" and not in_bridge_walk and not hng_busy:
		hud.show_voice_line("CĂN CỨ DEKABASE HQ", "Đã vào Nội thất 6 Tầng (B1–F5)! Trái: Cầu thang 12 nhịp · Phải: Thang máy kính ([0] xuống B1 Kho 5 Xe) · F2: Nạp Lò · F3: Đợt Quái · F5: Buồng Lái!", 3.8)
	_was_inside_hq = inside_hq_now

	var prompt := ""
	var prompt_btn_lbl := ""
	var prompt_action := ""
	if not any_mecha and not hng_busy:
		var br_prompt := mecha.bridge.get_context_prompt(player.global_position, mecha.auto_turret_enabled) if (mecha.bridge != null and (inside_bridge_now or in_bridge_walk)) else ""
		var hq_prompt := mecha.hq_interior.get_context_prompt(player.global_position) if (mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null) else ""
		var b1_bay_info := dekamachine_hangar.get_b1_nearest_bay_info(player.global_position) if (dekamachine_hangar != null and inside_hq_now and mecha.hq_interior != null and mecha.hq_interior.is_player_in_b1_vault(player.global_position) and not mecha.hq_interior.is_player_in_elevator(player.global_position)) else {}
		if br_prompt != "":
			prompt = br_prompt
		elif not b1_bay_info.is_empty():
			var b_idx := int(b1_bay_info["bay_idx"])
			if b_idx == 0 and not bool(b1_bay_info["parked_in_b1"]):
				prompt = "[E] TRIỆU HỒI #01 PATSTRIKER TỪ QUẢNG TRƯỜNG VỀ KHOANG 01 (ĐỦ 5 XE B1!) · [5] PHÓNG 5 XE"
				prompt_btn_lbl = "ĐƯA #01 VỀ B1 [E]"
				prompt_action = "b1_bay_interact"
			elif b_idx == 0:
				prompt = "[E] LÊN & LÁI #01 PATSTRIKER (DEKARED) · [5] MỞ VỎ HÔNG PHÓNG 5 XE · [C] HỢP THỂ 45M · [Giữ Alt] Cam 360°"
				prompt_btn_lbl = "LÁI #01 [E]"
				prompt_action = "b1_bay_interact"
			elif b_idx == 1:
				prompt = "[E / 6] CẤT CÁNH TRỰC TIẾP #02 PAT GYROR (VTOL!) · [5] PHÓNG 5 XE · [C] HỢP THỂ 45M · [Giữ Alt] Cam 360°"
				prompt_btn_lbl = "BAY #02 [E]"
				prompt_action = "b1_bay_interact"
			else:
				prompt = "[E] XUẤT KÍCH & LÁI TRỰC TIẾP %s (%s) · [Shift+E] Kiểm Tra Đèn · [5] Phóng 5 Xe · [C] Hợp Thể 45M" % [str(b1_bay_info["unit"]), str(b1_bay_info["pilot"])]
				prompt_btn_lbl = "LÁI %s [E]" % str(b1_bay_info["unit"]).substr(0, 3)
				prompt_action = "b1_bay_interact"
		elif dekaranger_robo != null and dekaranger_robo.is_player_at_boarding_ring(player.global_position):
			prompt = "[E] LÁI DEKARANGER ROBO (45M) · [C / Backspace] TÁCH 5 XE · [5] THU HỒI KHO · [Shift+4] AI ĐỒNG MINH"
			prompt_btn_lbl = "TÁCH 5 XE [C]"
			prompt_action = "toggle_gattai_split"
		elif dekamachine_hangar != null and dekamachine_hangar.is_player_near_patstriker_01(player.global_position):
			prompt = "[E] LÊN XE SỐ 1 — PATSTRIKER #01 (NGỒI BUỒNG LÁI & CHẠY NGAY!)"
			prompt_btn_lbl = "LÊN XE #01 [E]"
			prompt_action = "board_patstriker_01"
		elif dekamachine_hangar != null and dekamachine_hangar.is_player_near_control_console(player.global_position):
			prompt = "[E / 5] %s · [C] HỢP THỂ 45M (GATTAI!)" % ("MỞ VỎ HÔNG DEKABASE & PHÓNG 5 XE TỪ HẦM B1" if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR else "THU HỒI 5 XE VÀO HẦM B1 & ĐÓNG VỎ HÔNG")
		elif dekamachine_hangar != null and dekamachine_hangar.is_player_near_deployed_vehicle(player.global_position):
			var nvi := dekamachine_hangar.get_nearest_deployed_vehicle_idx(player.global_position)
			var nsp: Dictionary = DekaMachineHangarSystem.VEHICLE_SPECS[clampi(nvi, 0, 4)]
			prompt = "[E] LÊN LÁI %s (%s) · [6/7/8/9/0] ĐỔI 5 XE · [C] HỢP THỂ 45M · [5] THU HỒI KHO" % [str(nsp["short"]), str(nsp["pilot"])]
			prompt_btn_lbl = "LÁI #%s [E]" % str(nsp["code"])
			prompt_action = "select_vehicle_%d" % clampi(nvi, 0, 4)
		elif mecha.is_player_at_recall_beacon(player.global_position):
			prompt = "[E] QUAY LẠI CẦU CHỈ HUY %s · [H] THU HỒI VỀ HQ HUB" % DekaBaseMechaController.FORM_SPECS[mecha.form]["short"]
		elif hq_prompt != "":
			prompt = hq_prompt
		elif player.global_position.distance_to(SpdHubWorld.BOARDING_PAD_POS) < 4.5:
			prompt = "[E] LÊN BUỒNG LÁI DEKABASE ROBO (1P / 3P) · [4] DEKARANGER 45M · [H] CỬA NHỎ HQ"
		elif player.global_position.distance_to(SpdHubWorld.TERMINAL_POS) < 4.5:
			prompt = "[E] RA LỆNH & BẬT AI QUÁI VẬT BOSS RỒNG 82M"
		elif player.global_position.distance_to(SpdHubWorld.ARENA_CENTER) < 8.0:
			prompt = "[Q] RÚT SONG SÚNG D-MAGNUM · [LMB] XẠ KÍCH · [F] GUN-KATA 360°" if active_hero_role == "dekared" else "[Q] RÚT D-SWORD VEGA · [LMB] ĐÁNH/CHÉM COMBO · [RMB] MÚA KIẾM THỦ"

	var p_pos := dekamachine_hangar.get_patgyror_pos() if in_patgyror_flight else (dekamachine_hangar.get_lead_vehicle_pos() if in_5squad_drive else (dekaranger_robo.global_position if in_dekaranger_robo else (mecha.global_position if in_mecha else player.global_position)))
	var p_yaw := dekamachine_hangar.get_patgyror_yaw() if in_patgyror_flight else (dekamachine_hangar.get_lead_vehicle_yaw() if in_5squad_drive else (dekaranger_robo.rotation.y if in_dekaranger_robo else (mecha.rotation.y if in_mecha else (player.cam_yaw if player.is_first_person else player.rotation.y))))
	var status := dekamachine_hangar.get_hud_status() if (in_5squad_drive or in_patgyror_flight) else (dekaranger_robo.get_hud_status() if in_dekaranger_robo else (mecha.get_hud_status() if in_mecha else player.get_hud_status()))
	var boss_info: Dictionary = _boss_info_dict
	if is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled:
		boss_info["alive"] = not world.giant_boss.is_ko
		boss_info["hp"] = world.giant_boss.hp
		boss_info["max_hp"] = world.giant_boss.max_hp
		boss_info["dist"] = boss_dist
		boss_info["ai_enabled"] = world.giant_boss.combat_ai_enabled
		boss_info["name"] = world.giant_boss.display_name
	else:
		if not boss_info.is_empty():
			boss_info.clear()
	hud.set_prompt_action(prompt_btn_lbl, prompt_action)
	hud.update_hud(any_mecha, status, prompt, p_pos, p_yaw, blips, near_trooper, boss_dist, hq_info, bridge_info, _boss_warning_text, boss_info, mouse_captured)
	# Project 3P Mecha FCS Target-Lock Reticle onto 82m Boss chest, OR On-Foot Target-Lock pip onto locked Alienizer!
	var lock_sp := Vector2(-1.0, -1.0)
	if any_mecha and is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
		if obs_cam_cur != null:
			var aim_w := world.giant_boss.global_position + Vector3(0.0, 44.0, 0.0)
			if not obs_cam_cur.is_position_behind(aim_w):
				var vp_sz := get_viewport().get_visible_rect().size
				var sp := obs_cam_cur.unproject_position(aim_w)
				if sp.x > vp_sz.x * 0.22 and sp.x < vp_sz.x * 0.78 and sp.y > vp_sz.y * 0.16 and sp.y < vp_sz.y * 0.72:
					lock_sp = sp
	elif not any_mecha and player != null and is_instance_valid(player.lock_target) and player.lock_target.get("is_ko") != true:
		if obs_cam_cur != null:
			var aim_f := player.lock_target.global_position + Vector3(0.0, 1.35, 0.0)
			if not obs_cam_cur.is_position_behind(aim_f):
				var vp_sz2 := get_viewport().get_visible_rect().size
				var sp2 := obs_cam_cur.unproject_position(aim_f)
				if sp2.x > 40.0 and sp2.x < vp_sz2.x - 40.0 and sp2.y > 40.0 and sp2.y < vp_sz2.y - 40.0:
					lock_sp = sp2
	hud.set_mecha_lock_screen_pos(lock_sp)
	var bgm_now: bool = (sfx != null and sfx.bgm_enabled)
	var l_raw := world.get_light_mode_label()
	var l_short := "ĐÊM" if l_raw.find("ĐÊM") >= 0 else ("HOÀNG HÔN" if l_raw.find("HOÀNG") >= 0 else ("24H" if l_raw.find("24H") >= 0 else "NGÀY"))
	var active_fm := 5 if in_patgyror_flight else (4 if in_5squad_drive else (3 if in_dekaranger_robo else mecha.form))
	var alert_any := (dekamachine_hangar != null and dekamachine_hangar.alert_active) if (in_5squad_drive or in_patgyror_flight) else ((dekaranger_robo != null and dekaranger_robo.alert_active) if in_dekaranger_robo else mecha.alert_active)
	var cockpit_red_now := (dekamachine_hangar != null and (dekamachine_hangar.alert_active or (dekamachine_hangar.is_in_patstriker_cockpit_1p() and dekamachine_hangar.patstriker_cockpit.cockpit_strobes_on))) if in_5squad_drive else ((dekaranger_robo != null and dekaranger_robo.is_cockpit_red_light_on()) if in_dekaranger_robo else (mecha != null and mecha.is_cockpit_red_light_on()))
	var dkr_ai_now := (dekaranger_robo != null and dekaranger_robo.ai_wingman_enabled)
	var dkr_unmanned_now := (dekaranger_robo != null and dekaranger_robo.unmanned_ai_enabled)
	var hng_st := dekamachine_hangar.state if dekamachine_hangar != null else 0
	var squad_ai_now := (dekamachine_hangar != null and dekamachine_hangar.is_unmanned_ai_active())
	var squad_unmanned_now := (dekamachine_hangar != null and dekamachine_hangar.unmanned_ai_enabled)
	var unmanned_any_now := unmanned_ai_master_enabled or dkr_unmanned_now or squad_unmanned_now
	var cockpit_dark_now: bool = bool(dekaranger_robo != null and dekaranger_robo.cockpit != null and dekaranger_robo.cockpit.manual_battle_dark) if in_dekaranger_robo else (bool(dekamachine_hangar != null and dekamachine_hangar.patstriker_cockpit != null and dekamachine_hangar.patstriker_cockpit.manual_battle_dark) if in_5squad_drive else bool(mecha != null and mecha.bridge != null and mecha.bridge.manual_volcanic_dark))
	var bridge_form2: bool = (mecha != null and mecha.bridge != null and mecha.bridge.is_using_battle_form2())
	var bridge_6st: bool = (mecha != null and mecha.bridge != null and mecha.bridge.team_stations_deployed)
	var is_fp_now: bool = bool(dekamachine_hangar != null and dekamachine_hangar.is_first_person) if (in_5squad_drive or in_patgyror_flight) else (bool(dekaranger_robo != null and dekaranger_robo.is_first_person) if in_dekaranger_robo else (bool(mecha.is_first_person) if in_mecha else bool(player.is_first_person)))
	var cockpit_ui := {
		"cockpit_dark": cockpit_dark_now,
		"bridge_form2": bridge_form2,
		"team_6": bridge_6st,
		"police_od": police_lights_overdrive,
		"is_fp": is_fp_now,
		"inside_hq": inside_hq_now,
		"auto_24h": (l_raw.find("24H") >= 0),
		"film_grade": (world != null and bool(world.get("film_grade_enabled"))),
		"auto_turret": (mecha != null and bool(mecha.get("auto_turret_enabled"))),
		"active_veh_idx": (1 if in_patgyror_flight else (dekamachine_hangar.active_vehicle_idx if (in_5squad_drive and dekamachine_hangar != null) else -1)),
		"squad_detached": (dekamachine_hangar != null and dekamachine_hangar.formation_detached),
		"unmanned_ai": unmanned_any_now,
		"dkr_unmanned_ai": dkr_unmanned_now,
		"squad_unmanned_ai": squad_unmanned_now,
		"weather_short": ("MƯA" if (world != null and world.weather_mode == 2) else ("ƯỚT" if (world != null and world.weather_mode == 1) else "NẮNG")),
		"telephoto_lens": (mecha != null and mecha.telephoto_lens),
	}
	hud.update_dock_and_mission(active_fm, ai_director.mode if ai_director != null else 0, ai_director.get_mission_hud_info() if ai_director != null else {}, any_mecha, bgm_now, l_short, alert_any, monsters_enabled, giant_boss_enabled, active_hero_role, dkr_ai_now, hng_st, squad_ai_now, cockpit_red_now, in_bridge_walk or inside_bridge_now, world != null and world.is_neo_city_active(), cockpit_ui)

	if hud.tactical_map != null and hud.tactical_map.visible:
		var m_acc := float(get_meta("_tmap_acc", 0.1)) + delta
		if m_acc >= 0.083:
			set_meta("_tmap_acc", 0.0)
			var t_list: Array[Vector3] = []
			for d in world.dummies_foot:
				if is_instance_valid(d) and d.entity_enabled and not d.is_ko:
					t_list.append(d.global_position)
			var b_alive := is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled and not world.giant_boss.is_ko
			var b_pos := world.giant_boss.global_position if b_alive else SpdHubWorld.GIANT_BOSS_POS
			var parcels: Array[Dictionary] = []
			if world.megalo_city != null and not world.is_neo_city_active():
				parcels = world.megalo_city.building_parcels
			var dkr_act := (dekaranger_robo != null and dekaranger_robo.combined_active)
			var dkr_p := dekaranger_robo.global_position if dkr_act else Vector3.ZERO
			var sq_pos: Array[Vector3] = []
			if dekamachine_hangar != null and (dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES or dekamachine_hangar.state == DekaMachineHangarSystem.State.PATSTRIKER_01_SOLO):
				sq_pos = dekamachine_hangar.get_vehicle_world_positions()
			hud.tactical_map.update_map_data(p_pos, p_yaw, mecha.global_position, mecha.form, b_pos, b_alive, t_list, parcels, mecha.alert_active or _boss_warning_text != "", world.is_night_mode, world.get_light_mode_label(), active_hero_role, world != null and world.is_neo_city_active(), dkr_p, dkr_act, sq_pos)
		else:
			set_meta("_tmap_acc", m_acc)

	if sfx != null and mecha != null:
		var indoor_now := inside_hq_now or inside_bridge_now or in_bridge_walk
		var ac_zone := 0
		if in_mecha or inside_bridge_now or in_bridge_walk:
			ac_zone = 2
		elif inside_hq_now and mecha.hq_interior != null:
			ac_zone = mecha.hq_interior.get_acoustic_zone(player.global_position)
		sfx.set_acoustic_zone(ac_zone, delta)
		if player != null:
			player.on_hq_metal_floor = indoor_now
			if inside_hq_now and mecha.hq_interior != null:
				player.floor_surface = mecha.hq_interior.get_surface_type(player.global_position)
			elif inside_bridge_now or in_bridge_walk:
				player.floor_surface = "hq_metal"
			else:
				player.floor_surface = "asphalt"
		var r_prox := mecha.hq_interior.get_reactor_proximity(player.global_position) if (inside_hq_now and mecha.hq_interior != null) else 0.0
		var pg_spd_audio := dekamachine_hangar.speed_kmh if (in_patgyror_flight and dekamachine_hangar != null) else -1.0
		sfx.update_mecha_physics(
			delta,
			mecha.form,
			in_mecha,
			mecha.speed_kmh,
			(dekamachine_hangar.pg_mach_active if in_patgyror_flight and dekamachine_hangar != null else mecha._turbo_active),
			indoor_now,
			r_prox,
			pg_spd_audio
		)
		var boss_active := is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled and not world.giant_boss.is_ko and world.giant_boss.combat_ai_enabled
		var want_bgm := "patrol_hq"
		if in_dekaranger_robo or in_patgyror_flight or (in_mecha and mecha.form != DekaBaseMechaController.Form.HQ) or boss_active or (ai_director != null and ai_director.episode_phase == 2):
			want_bgm = "mecha_boss"
		elif (ai_director != null and ai_director.mode != AlienizerAiDirector.GameMode.SANDBOX) or (monsters_enabled and not any_mecha and not inside_hq_now and not in_bridge_walk and player.weapon_drawn):
			want_bgm = "foot_battle"
		sfx.set_bgm_state(want_bgm)

	# v1.5 Analytical Capsule Contact Shadows (`spd_capsule_hero`/`spd_capsule_sec`) & Aerodynamic Downwash Exponential Decay
	if world != null:
		var cap_hero := Vector4(0.0, -999.0, 0.0, 0.0)
		var cap_sec := Vector4(0.0, -999.0, 0.0, 0.0)
		if (in_patgyror_flight or in_5squad_drive) and dekamachine_hangar != null:
			var hp_v: Vector3 = dekamachine_hangar.get_patgyror_pos() if in_patgyror_flight else dekamachine_hangar.get_lead_vehicle_pos()
			cap_hero = Vector4(hp_v.x, hp_v.y, hp_v.z, 2.8 if in_patgyror_flight else 2.4)
		elif in_dekaranger_robo and dekaranger_robo != null:
			cap_hero = Vector4(dekaranger_robo.global_position.x, dekaranger_robo.global_position.y, dekaranger_robo.global_position.z, 11.5)
		elif in_mecha and mecha != null and mecha.form != DekaBaseMechaController.Form.HQ:
			cap_hero = Vector4(mecha.global_position.x, mecha.global_position.y, mecha.global_position.z, 26.0 if mecha.form == DekaBaseMechaController.Form.CRAWLER else 18.0)
		elif player != null and not inside_hq_now and not inside_bridge_now and not in_bridge_walk:
			cap_hero = Vector4(player.global_position.x, player.global_position.y, player.global_position.z, 0.72)
		if is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled and not world.giant_boss.is_ko and world.giant_boss.visible:
			cap_sec = Vector4(world.giant_boss.global_position.x, world.giant_boss.global_position.y, world.giant_boss.global_position.z, 14.0)
		elif dekaranger_robo != null and dekaranger_robo.combined_active and dekaranger_robo.visible and not in_dekaranger_robo:
			cap_sec = Vector4(dekaranger_robo.global_position.x, dekaranger_robo.global_position.y, dekaranger_robo.global_position.z, 11.5)
		elif mecha != null and mecha.visible and mecha.form != DekaBaseMechaController.Form.HQ and not in_mecha:
			cap_sec = Vector4(mecha.global_position.x, mecha.global_position.y, mecha.global_position.z, 26.0 if mecha.form == DekaBaseMechaController.Form.CRAWLER else 18.0)
		RenderingServer.global_shader_parameter_set(&"spd_capsule_hero", cap_hero)
		RenderingServer.global_shader_parameter_set(&"spd_capsule_sec", cap_sec)
	if SpdHubWorld.current_downwash.w > 0.004:
		var dw_v: Vector4 = SpdHubWorld.current_downwash
		dw_v.w *= exp(-delta * 2.8)
		if dw_v.w <= 0.004:
			dw_v.w = 0.0
		SpdHubWorld.emit_downwash(dw_v)

	if _cli_shot_path != "":
		_frame_count += 1
		if _frame_count == 25:
			_bench_t0_us = Time.get_ticks_usec()
		if _frame_count >= _cli_frames:
			# Compute steady-state FPS BEFORE PNG GPU readback & CPU compression so disk I/O never skews frame-time!
			var avg_fps := float(Engine.get_frames_per_second())
			if _bench_t0_us > 0 and _cli_frames > 25:
				var dt_s := maxf(0.001, float(Time.get_ticks_usec() - _bench_t0_us) / 1000000.0)
				avg_fps = float(_cli_frames - 25) / dt_s
			var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var vram_mb := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0)
			if sfx != null:
				print("AUDIO_STATS: %s" % JSON.stringify(sfx.get_audio_stats()))
			var img := get_viewport().get_texture().get_image()
			var err := img.save_png(_cli_shot_path)
			print("CLI_SHOT_SAVED: %s (err=%d, preset=%s, fps=%.1f, ms=%.2f, draws=%d, prims=%d, vram=%.1fMB)" % [
				_cli_shot_path, err, _cli_preset, avg_fps, 1000.0 / maxf(1.0, avg_fps), draws, prims, vram_mb
			])
			get_tree().quit(0)
