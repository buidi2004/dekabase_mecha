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

var in_mecha := false
var in_dekaranger_robo := false
var in_5squad_drive := false
var in_bridge_walk := false
var _ai_pending_after_gattai := false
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
var _role_saved_in_bridge := false
var _role_saved_form := 0
var _role_saved_weapon_drawn := false
var _role_saved_fp := false

# Toei JUDGEMENT TIME! Galactic Court O/X Roulette state
var _judge_active := false
var _judge_spinning := false
var _judge_timer := 0.0
var _judge_tick_cd := 0.0
var _judge_show_x := true
var _judge_hold_t := 0.0
var _judge_target: Node3D = null
var _radar_blips: Array[Dictionary] = []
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
	add_child(dekamachine_hangar)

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
	dekaranger_robo.voice_line_triggered.connect(hud.show_voice_line)
	dekaranger_robo.mecha_damage_taken.connect(_on_mecha_damaged)
	dekaranger_robo.ground_quake_impulse.connect(_on_mecha_ground_quake)
	dekamachine_hangar.voice_line_triggered.connect(hud.show_voice_line)
	dekamachine_hangar.ground_quake_impulse.connect(_on_mecha_ground_quake)
	dekamachine_hangar.gattai_completed.connect(_on_dekamachine_gattai_completed)
	dekamachine_hangar.split_completed.connect(_on_dekamachine_split_completed)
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
	for d in world.dummies_foot:
		d.damaged.connect(_on_dummy_damaged)
	if world.giant_boss != null:
		world.giant_boss.target_mecha = mecha
		world.giant_boss.damaged.connect(_on_dummy_damaged)
		world.giant_boss.boss_attack_warning.connect(_on_boss_warning)
		world.giant_boss.boss_fired_plasma.connect(_on_boss_fired_plasma)
		world.giant_boss.boss_stomp_quake.connect(_on_boss_stomp_quake)

	_apply_mode(false, false, false)
	# Pass 17 Zero-Visual-Loss GI Probe Cleanup across all runtime procedural/VFX meshes (144 -> 0 stray GI lookups!)
	GlbLoaderUtil.disable_gi_recursive(self)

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
			hud.show_voice_line("CHỈ HUY DOGGIE KRUGER", "SWP34 KÍCH HOẠT! CẮM MASTER LICENSE — CHOUKYODAI KIDOU!! DEKABASE ROBO!!", 9.0)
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
		"hud_controls_help":
			_apply_mode(false, false, true)
			hud.set_controls_help_open(true, active_hero_role)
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
			player.global_position = Vector3(28.5, 0.05, 16.0)
			player.rotation.y = deg_to_rad(-42.0)
			_spawn_qa_camera(Vector3(36.0, 16.5, -24.0), Vector3(56.0, 6.8, 22.0), 50.0)
			hud.clear_voice_line()
		"hangar_5bay_open_launch":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(false, false, false)
			_apply_mode(false, false, true)
			dekamachine_hangar.snap_deployed_squad_qa(Vector3(56.0, 0.0, -24.0), 0.0, true)
			player.global_position = Vector3(30.0, 0.05, -8.0)
			_spawn_qa_camera(Vector3(24.0, 19.0, -48.0), Vector3(56.0, 5.5, 6.0), 52.0)
			hud.clear_voice_line()
		"squad_5vehicles_drive":
			set_monsters_enabled(false, false)
			set_giant_boss_enabled(true, false, false)
			dekamachine_hangar.snap_deployed_squad_qa(Vector3(18.0, 0.0, -88.0), deg_to_rad(-8.0), true)
			_enter_5squad_drive_immediate()
			dekamachine_hangar.cam_yaw = deg_to_rad(-28.0)
			dekamachine_hangar.cam_pitch = deg_to_rad(16.0)
			dekamachine_hangar.cam_dist = 36.0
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
	c.far = 3200.0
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
	in_mecha = pilot_mecha
	in_bridge_walk = (not pilot_mecha) and bridge_walk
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


func _enter_5squad_drive_immediate() -> void:
	if dekamachine_hangar == null or dekamachine_hangar.state != DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		return
	in_mecha = false
	in_bridge_walk = false
	in_dekaranger_robo = false
	in_5squad_drive = true
	player.set_active_mode(false)
	mecha.set_piloted(false)
	mecha.set_bridge_walk_mode(false)
	if dekaranger_robo != null:
		dekaranger_robo.set_piloted(false)
	dekamachine_hangar.set_squad_piloted(true)
	world.set_alert_level(1.0 if dekamachine_hangar.alert_active else 0.0)


func _exit_5squad_drive() -> void:
	if _transitioning or not in_5squad_drive or dekamachine_hangar == null:
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_door_servo", -4.5, 0.02)
	hud.flash_transition(func():
		var lp := dekamachine_hangar.get_lead_vehicle_pos()
		var ly := dekamachine_hangar.get_lead_vehicle_yaw()
		var exit_pos := lp + Vector3(-6.2, 0.05, 0.0).rotated(Vector3.UP, ly)
		exit_pos.y = 0.05
		_apply_mode(false, false, false)
		player.global_position = exit_pos
		player.rotation.y = ly
		player.cam_yaw = ly
		player.velocity = Vector3.ZERO
		hud.show_voice_line("ĐỘI 5 XE DEKAMACHINE", "Đã xuống xe PatStriker #01! Bấm [C] Hợp Thể 45m, [5] Thu hồi về Kho 01–05, hoặc [4] lên lái tiếp!", 4.0)
		_transitioning = false
	)


func _enter_dekaranger_robo_immediate() -> void:
	if dekaranger_robo == null or not dekaranger_robo.combined_active:
		return
	in_mecha = false
	in_bridge_walk = false
	in_5squad_drive = false
	if dekamachine_hangar != null:
		dekamachine_hangar.set_squad_piloted(false)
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
	if dekamachine_hangar.is_busy_transitioning():
		return
	# STRICT FILM RULE: Must open 5 Hangar Doors & launch 5 wheeled DekaMachines first before combining into 45m Robo!
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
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
		hud.show_voice_line("DEKARANGER ROBO (45M)", "Đang điều khiển Dekaranger Robo (45m)! [LMB] Kiếm 3 đòn · [Q] Signal Cannon · [R] JUSTICE FLASH! · [C] Tách 5 Xe · [H/5] Về Kho!", 4.4)
		return
	_transitioning = true
	if sfx:
		sfx.play_sfx("hq_cockpit_chime", -2.0, 0.0)
		sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.15)
	hud.flash_transition(func():
		_enter_dekaranger_robo_immediate()
		var spk := "DEKARED #01" if active_hero_role == "dekared" else "DEKAMASTER #100"
		hud.show_voice_line(spk, "ĐÃ VÀO BUỒNG LÁI DEKARANGER ROBO (45M)! [LMB] Kiếm Phán Quyết · [Q] Signal Cannon · [R] JUSTICE FLASH! · [C] Tách 5 Xe · [E/P] Xuống!", 4.8)
		_transitioning = false
	)


func _toggle_5bay_hangar() -> void:
	if dekamachine_hangar == null or dekamachine_hangar.is_busy_transitioning():
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		dekamachine_hangar.request_open_hangar_and_launch(true, false, false)
	elif dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		if in_5squad_drive:
			var lp := dekamachine_hangar.get_lead_vehicle_pos()
			_apply_mode(false, false, true)
			player.global_position = Vector3(28.0, 0.05, 16.0) if lp.distance_to(DekaMachineHangarSystem.HANGAR_WORLD_POS) < 80.0 else (lp + Vector3(-8.0, 0.05, 0.0))
		dekamachine_hangar.request_recall_to_hangar()
	elif dekamachine_hangar.state == DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		var rpos := dekaranger_robo.global_position
		var ryaw := dekaranger_robo.rotation.y
		if in_dekaranger_robo:
			_apply_mode(false, false, true)
			player.global_position = Vector3(28.0, 0.05, 16.0)
		dekaranger_robo.set_combined_active(false)
		dekamachine_hangar.request_split_from_robo(rpos, ryaw, false, true)


func _toggle_gattai_split() -> void:
	if dekamachine_hangar == null or dekamachine_hangar.is_busy_transitioning():
		return
	if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR:
		# Strict Film Rule: opens 5 Hangar Doors & rolls 5 vehicles out FIRST, then chains straight into 3D Tokusou Gattai!
		dekamachine_hangar.request_combine_gattai(true)
	elif dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		dekamachine_hangar.request_combine_gattai(true)
	elif dekamachine_hangar.state == DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		var was_piloting := in_dekaranger_robo
		var rpos := dekaranger_robo.global_position
		var ryaw := dekaranger_robo.rotation.y
		if in_dekaranger_robo:
			in_dekaranger_robo = false
			dekaranger_robo.set_piloted(false)
		dekaranger_robo.set_combined_active(false)
		dekamachine_hangar.request_split_from_robo(rpos, ryaw, was_piloting, false)


func _on_dekamachine_gattai_completed(world_pos: Vector3, world_yaw: float, auto_pilot: bool) -> void:
	if dekaranger_robo == null:
		return
	dekaranger_robo.set_combined_active(true, world_pos, world_yaw, true)
	if _ai_pending_after_gattai:
		_ai_pending_after_gattai = false
		dekaranger_robo.set_wingman_ai(true)
		_restore_active_camera_after_hangar()
		hud.show_voice_line("DEKARANGER ROBO 45M · AI ĐỒNG MINH!", "Hợp thể hoàn tất! Dekaranger Robo 45m đã xuất kích bọc sườn bằng Signal Cannon & Kiếm Phán Quyết!", 4.5)
	elif auto_pilot:
		_enter_dekaranger_robo_immediate()
		hud.show_voice_line("DEKARANGER ROBO 45M · HỢP THỂ HOÀN TẤT!", "TOKUSOU GATTAI THÀNH CÔNG! [LMB] Kiếm 36m · [Q] Signal Cannon · [R] JUSTICE FLASH! · [C] Tách 5 Xe · [H/5] Về Kho!", 4.8)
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
		_restore_active_camera_after_hangar()


func _on_dekamachine_split_completed(_world_pos: Vector3, _world_yaw: float, auto_pilot_squad: bool) -> void:
	if auto_pilot_squad:
		_enter_5squad_drive_immediate()
		hud.show_voice_line("ĐỘI HÌNH 5 XE DEKAMACHINE", "Đã tách thành 5 xe bánh lăn! [WASD+Shift] Lái PatStriker #01 + 4 Xe · [C] Hợp Thể 45m · [5/H] Thu Hồi Về Kho 01–05!", 4.6)
	else:
		_restore_active_camera_after_hangar()


func _restore_active_camera_after_hangar() -> void:
	if in_dekaranger_robo and dekaranger_robo != null:
		dekaranger_robo.set_piloted(true)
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
		hud.show_voice_line("DEKARANGER ROBO (45M)", "Đã rời buồng lái Dekaranger Robo! Bấm [4] để lái lại, hoặc [Shift+4] bật AI Đồng Minh 45m chiến đấu cùng DekaBase!", 4.0)
		_transitioning = false
	)


func _toggle_dekaranger_wingman() -> void:
	if dekaranger_robo == null:
		return
	if in_dekaranger_robo:
		hud.show_voice_line("DEKARANGER ROBO (45M)", "Hãy bấm [E/P] rời buồng lái hoặc [1/2/3] sang DekaBase trước khi bật AI Đồng Minh [Shift+4]!", 3.2)
		return
	if dekamachine_hangar != null and dekamachine_hangar.state != DekaMachineHangarSystem.State.COMBINED_ROBO_45M:
		_ai_pending_after_gattai = true
		dekamachine_hangar.request_combine_gattai(false)
		return
	var want_ai := not dekaranger_robo.ai_wingman_enabled
	dekaranger_robo.set_wingman_ai(want_ai)
	if sfx:
		sfx.play_sfx("hq_radar_ping" if want_ai else "hq_console_beep", -2.5, 0.0, 1.12 if want_ai else 0.90)
	hud.show_voice_line("AI ĐỒNG MINH 45M [Shift+4]", "Dekaranger Robo (45m) AI Đồng Minh: %s! %s" % [
		"ĐÃ XUẤT KÍCH!" if want_ai else "ĐÃ TẮT (Trực chiến)",
		"Đang tự động bọc sườn yểm trợ bằng Signal Cannon & Kiếm Phán Quyết!" if want_ai else "Đã chuyển về chế độ chờ tại vị trí."
	], 4.2)


func _stand_up_from_chair() -> void:
	if _transitioning or not in_mecha:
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
	if _transitioning or in_mecha:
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
	if _transitioning:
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
	if _transitioning:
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
		hud.show_voice_line("CẢNH BÁO RADAR S.P.D.", "Đại Thần Long Daijinryuu 82m đã nổi giận & chuẩn bị PHUN LỬA! Canh tia cảnh báo bật [Q] Khiên HQ hoặc [Shift] Chắn Giáp Robo!", 4.5)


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


func set_giant_boss_enabled(on: bool, enable_ai: bool = true, announce: bool = true) -> void:
	"""Pass 10 Gameplay Control: Independently toggle the 75m Giant Mechanoid Robot Boss."""
	giant_boss_enabled = on
	if world != null:
		world.set_giant_boss_enabled(on, enable_ai)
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
	if in_mecha or in_dekaranger_robo:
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
	if new_form == DekaBaseMechaController.Form.HQ:
		hud.show_voice_line("CĂN CỨ DEKABASE HQ", "Đã thu hồi hoàn tất Dạng 1 HQ (68m) — Toàn bộ Nội thất 5 Tầng & Cửa Nhỏ mặt đất đã mở lại!", 3.8)


func _request_form_switch(target_form: int) -> void:
	if _transitioning or mecha == null or mecha.is_film_transform_active():
		return
	var tgt := clampi(target_form, DekaBaseMechaController.Form.HQ, DekaBaseMechaController.Form.ROBO)
	if in_dekaranger_robo:
		_apply_mode(true, false, tgt == DekaBaseMechaController.Form.HQ)
		if tgt != mecha.form:
			mecha.set_form(tgt, false)
		return
	if tgt == mecha.form:
		return
	if not in_mecha and not in_bridge_walk:
		# Commander triggers transformation remotely from outside HQ on foot!
		if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_inside_hq(player.global_position):
			player.global_position = Vector3(-7.63, 0.05, -24.0)
			player.velocity = Vector3.ZERO
		if tgt != DekaBaseMechaController.Form.HQ and player.global_position.distance_to(mecha.global_position) < 46.0:
			player.global_position = Vector3(-7.63, 0.05, -24.0)
			player.rotation.y = PI; player.cam_yaw = PI; player.cam_pitch = deg_to_rad(22.0)
			player.velocity = Vector3.ZERO
		player.trigger_emergency_henshin()
	mecha.set_form(tgt, false)


func _on_boss_warning(active: bool, time_left: float) -> void:
	if active:
		if _boss_warning_text == "" and sfx:
			sfx.play_mecha_sfx("boss_charge", -1.5, 0.0)
			sfx.play_sfx("hq_radar_ping", -3.0, 0.0)
		_boss_warning_text = "! CẢNH BÁO: RỒNG THẦN DAIJINRYUU 82M SẮP PHUN LỬA (%.1fs)! [Q] KHIÊN HQ · [Shift] CHẮN GIÁP ROBO · NÉ! !" % time_left
	else:
		_boss_warning_text = ""


func _on_boss_fired_plasma(dmg: float, origin: Vector3) -> void:
	if sfx: sfx.play_mecha_sfx("mecha_cannon", -2.5, 0.04, 0.85)
	if in_dekaranger_robo and dekaranger_robo != null:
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


func _on_mecha_damaged(dmg: float, label: String) -> void:
	if dmg <= 1.0:
		hud.register_hit(0.0, label, false)
		hud.flash_screen_feedback(Color(1.0, 0.86, 0.22), 0.34)
		hud.trigger_hitmarker(true)
	else:
		hud.flash_screen_feedback(Color(1.0, 0.18, 0.12), clampf(dmg / 900.0, 0.18, 0.42))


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
	hud.set_tactical_map_open(false)
	if sfx: sfx.play_sfx("hq_console_beep", -3.0, 0.0)
	var dst_name := "TỌA ĐỘ (%d, %d)" % [int(world_pos.x), int(world_pos.z)]
	var tp_pos := world_pos
	for d in MegaloCityLayout.DISTRICTS:
		if str(d["id"]) == district_id:
			dst_name = str(d["name"])
			tp_pos = d["tp_mecha"] if in_mecha else d["tp_foot"]
			break
	if MegaloCityLayout.is_in_bay(tp_pos.x, tp_pos.z):
		hud.show_voice_line("BẢN ĐỒ S.P.D.", "Điểm chọn nằm ngoài mặt nước Vịnh Megalo — hãy chọn khu vực đất liền hoặc 1 trong 8 Khu vực!", 3.2)
		return
	hud.flash_transition(func():
		if in_dekaranger_robo and dekaranger_robo != null:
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
		hud.show_voice_line("ĐIỀU ĐỘNG MEGALO CITY", "Đã triển khai tới %s!" % dst_name, 3.6)
	)


func _on_qa_action(aid: String) -> void:
	match aid:
		"form_switch_0":
			_request_form_switch(DekaBaseMechaController.Form.HQ)
		"form_switch_1":
			_request_form_switch(DekaBaseMechaController.Form.CRAWLER)
		"form_switch_2":
			_request_form_switch(DekaBaseMechaController.Form.ROBO)
		"pilot_dekaranger_45m":
			_enter_dekaranger_robo()
		"toggle_5bay_hangar":
			_toggle_5bay_hangar()
		"toggle_gattai_split":
			_toggle_gattai_split()
		"toggle_dekaranger_ai":
			_toggle_dekaranger_wingman()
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
			if in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.trigger_rollcall()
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
			if mecha != null and mecha.is_film_transform_active():
				var cf := hud.toggle_cinema_clean_hud()
				if cf:
					hud.clear_voice_line()
				else:
					hud.show_voice_line("CHẾ ĐỘ RẠP CHIẾU 2.35:1", "Đã hiện lại thanh điều khiển Phim Toei ([H] ẩn/hiện · [1–6] nhảy cảnh DVD)!", 2.4)
		"tf_skip":
			if mecha != null and mecha.is_film_transform_active():
				mecha.skip_film_transform()
		"mode_episode":
			hud.hide_episode_clear()
			if ai_director != null and ai_director.mode == AlienizerAiDirector.GameMode.EPISODE:
				ai_director.start_sandbox()
				if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.90)
				hud.show_voice_line("TẬP PHIM DEKARANGER", "Đã TẮT chế độ Tập Phim & trở về Tự Do Sandbox! ([F7] Quái · [F8] Boss 75m)", 3.2)
			else:
				if not monsters_enabled: set_monsters_enabled(true, false)
				if in_mecha or in_bridge_walk: _apply_mode(false, false, false)
				player.global_position = Vector3(-6.0, 0.05, -18.0)
				player.rotation.y = 0.0; player.cam_yaw = 0.0
				ai_director.start_episode_mode(Vector3(0.0, 0.05, -26.0))
		"mode_hyakunin":
			hud.hide_episode_clear()
			if ai_director != null and ai_director.mode == AlienizerAiDirector.GameMode.HYAKUNIN_100:
				ai_director.start_sandbox()
				if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.90)
				hud.show_voice_line("BÁCH NHÂN TRẢM 1 VS 100", "Đã TẮT chế độ 1 vs 100 & trở về Tự Do Sandbox!", 3.2)
			else:
				if not monsters_enabled: set_monsters_enabled(true, false)
				if in_mecha or in_bridge_walk: _apply_mode(false, false, false)
				player.global_position = Vector3(0.0, 0.05, -24.0)
				player.rotation.y = 0.0; player.cam_yaw = 0.0
				ai_director.start_hyakunin_100_mode(Vector3(0.0, 0.05, -24.0))
		"toggle_monsters":
			set_monsters_enabled(not monsters_enabled, true)
		"toggle_giant_boss":
			set_giant_boss_enabled(not giant_boss_enabled, true, true)
		"peaceful_mode":
			set_peaceful_mode()
		"mode_sandbox":
			hud.hide_episode_clear()
			ai_director.start_sandbox()
			hud.show_voice_line("S.P.D. SANDBOX", "Đã trở về Chế Độ Tự Do Sandbox! Bấm [F7] Bật/Tắt Quái · [F8] Bật/Tắt Boss 75m · [1/2/3] Đổi Dạng!", 3.8)
		"trigger_judgement":
			if not in_mecha: player.trigger_judgement_time()
		"trigger_vega":
			if not in_mecha: player.trigger_vega_impulse()
		"skill_foot_lmb":
			if not in_mecha: player.trigger_primary_attack()
		"skill_foot_rmb":
			if not in_mecha: player.trigger_secondary_flourish()
		"skill_foot_f":
			if not in_mecha: player.trigger_whirlwind()
		"skill_foot_k":
			if not in_mecha: player.trigger_emergency_henshin()
		"skill_mecha_lmb":
			if in_mecha: mecha.trigger_primary_fire()
		"skill_mecha_q":
			if in_mecha: mecha.trigger_form_special_q()
		"skill_mecha_f":
			if in_mecha: mecha.trigger_robo_knee_laser()
		"skill_mecha_u":
			if in_mecha: mecha.trigger_robo_shoulder_cannon()
		"skill_mecha_t":
			if in_mecha: mecha.trigger_robo_eye_laser()
		"skill_mecha_r":
			if in_mecha: mecha.trigger_form_ultimate_r()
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
		"toggle_alert_siren":
			if in_5squad_drive and dekamachine_hangar != null:
				dekamachine_hangar.alert_active = not dekamachine_hangar.alert_active
				world.set_alert_level(1.0 if dekamachine_hangar.alert_active else 0.0)
				if sfx and dekamachine_hangar.alert_active: sfx.play_sfx("spd_siren", -2.0, 0.0)
			elif in_dekaranger_robo and dekaranger_robo != null:
				dekaranger_robo.alert_active = not dekaranger_robo.alert_active
				world.set_alert_level(1.0 if dekaranger_robo.alert_active else 0.0)
				if sfx and dekaranger_robo.alert_active: sfx.play_sfx("spd_siren", -2.0, 0.0)
			elif mecha != null:
				mecha.toggle_alert()
				world.set_alert_level(1.0 if mecha.alert_active else 0.0)
		"toggle_day_night":
			_toggle_day_night()
		"toggle_film_grade":
			if world != null:
				var fg_on := world.toggle_film_grade()
				hud.show_voice_line("BỘ LỌC PHIM 35MM TOEI", "Chỉnh màu Kodak 2004 + Quầng Đỏ Quang Học: %s!" % ("ĐÃ BẬT" if fg_on else "ĐÃ TẮT (Nguyên bản)"), 2.8)
		"toggle_bridge_walk":
			if in_5squad_drive: _exit_5squad_drive()
			elif in_dekaranger_robo: _exit_dekaranger_robo()
			elif in_mecha: _stand_up_from_chair()
			else: _sit_down_in_chair(true)
		"toggle_pilot":
			if in_5squad_drive: _exit_5squad_drive()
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
			if in_mecha: _apply_mode(false, false, true)
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			player.global_position = mecha.hq_interior.get_f4_atrium_world_pos()
			player.rotation.y = 0.0; player.cam_yaw = 0.0
			hud.show_voice_line("TẦNG F4 ATRIUM (40M)", "Sảnh Kính Xanh F4 nhìn thẳng ra Quảng trường Hub & Đại lộ Thành phố!")
		"teleport_f5":
			mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, true, true)
			hud.show_voice_line("TẦNG F5 BUỒNG LÁI (48M)", "Đang đứng trong Buồng Lái F5! Bấm [E] cạnh Ghế Chỉ Huy hoặc Bệ #1–#3!")
		"teleport_arena":
			if in_mecha or in_bridge_walk or in_dekaranger_robo or in_5squad_drive:
				_apply_mode(false, false, false)
			player.global_position = SpdHubWorld.ARENA_CENTER + Vector3(0.0, 0.05, 3.0)
			player.rotation.y = 0.0; player.cam_yaw = 0.0
			if active_hero_role == "dekared":
				hud.show_voice_line("BÃI TẬP ALIENIZER · #01", "Sẵn sàng thử [Q] Song Súng D-Magnum, [LMB] Akimbo 44m, [F] Gun-Kata 360° & [X] Hybrid Magnum!")
			else:
				hud.show_voice_line("BÃI TẬP ALIENIZER · #100", "Sẵn sàng thử [Q] D-Sword Vega, [LMB] 4 Chuỗi Liên Kiếm & [RMB] Phản Đạn Laze!")
		"toggle_cam":
			if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.toggle_camera_view()
			elif in_dekaranger_robo and dekaranger_robo != null: dekaranger_robo.toggle_camera_view()
			elif in_mecha: mecha.set_first_person(not mecha.is_first_person)
			else: player.set_first_person(not player.is_first_person)
		"toggle_cockpit_cam":
			if in_mecha: mecha.set_first_person(true); mecha.toggle_cockpit_subcam()
		"fill_energy":
			player.vega_gauge = 100.0; mecha.volcanic_charge = 100.0; mecha.hp = mecha.max_hp
			if dekaranger_robo != null: dekaranger_robo.justice_charge = 100.0; dekaranger_robo.hp = dekaranger_robo.max_hp
			hud.show_voice_line("QA SYSTEM", "Đã nạp đầy 100% Năng lượng Tuyệt Chiêu & Giáp S.P.D.!")
		"respawn_dummies":
			world.respawn_all_targets()
			hud.show_voice_line("QA SYSTEM", "Đã hồi sinh toàn bộ mục tiêu tập & Quái vật khổng lồ 75m!")


func _start_full_cinema_showcase() -> void:
	if _transitioning or mecha == null or mecha.is_film_transform_active():
		return
	if hud.is_tactical_map_open(): hud.set_tactical_map_open(false)
	if hud.is_controls_help_open(): hud.set_controls_help_open(false)
	if not in_mecha:
		_apply_mode(true, false, false)
	mecha.set_first_person(false)
	_set_mouse_capture(false)
	mecha.start_full_cinema_showcase()


func _set_mouse_capture(captured: bool) -> void:
	mouse_captured = captured
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)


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
	hud.update_role_hub_toolbar(_get_light_short_label(), bgm_now, _role_auto_orbit)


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
	_role_saved_in_bridge = in_bridge_walk
	_role_saved_form = mecha.form if mecha != null else 0
	_role_saved_pos = player.global_position if player != null else SpdHubWorld.PLAYER_SPAWN_POS
	_role_saved_rot_y = player.rotation.y if player != null else PI
	_role_saved_weapon_drawn = player.weapon_drawn if player != null else false
	_role_saved_fp = player.is_first_person if player != null else false
	_set_mouse_capture(false)
	if hud != null:
		hud.clear_voice_line()
		if hud.is_tactical_map_open(): hud.set_tactical_map_open(false)
		if hud.is_controls_help_open(): hud.set_controls_help_open(false)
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
	if dekamachine_hangar != null and in_5squad_drive:
		dekamachine_hangar.set_squad_piloted(false)
	if player != null:
		player.set_first_person(false)
		player.global_position = Vector3(0.0, 0.05, -28.0)
		player.rotation = Vector3(0.0, deg_to_rad(10.0), 0.0)
		player.velocity = Vector3.ZERO
		player.set_showcase_preview_mode(true)
	if world != null and player != null:
		world.set_role_showcase_lighting(true, active_hero_role, player.global_position)
	if _role_cam == null:
		_role_cam = Camera3D.new()
		_role_cam.name = "RoleSelectShowcaseCam"
		_role_cam.fov = 45.0
		_role_cam.near = 0.1
		_role_cam.far = 1600.0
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
	if _role_saved_in_5squad and dekamachine_hangar != null and dekamachine_hangar.state == DekaMachineHangarSystem.State.SQUAD_5_VEHICLES:
		_enter_5squad_drive_immediate()
	elif _role_saved_in_dekaranger and dekaranger_robo != null and dekaranger_robo.combined_active:
		_enter_dekaranger_robo_immediate()
	else:
		_apply_mode(_role_saved_in_mecha, _role_saved_in_bridge, true)
		if not _role_saved_in_mecha and not _role_saved_in_bridge and player != null:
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
	_last_dummy_lbl_vis = -1
	_last_boss_lbl_vis = -1
	_last_ai_lbl_vis = -1
	if dekaranger_robo != null:
		dekaranger_robo.visible = dekaranger_robo.combined_active

	if not deploy_confirmed:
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
			if mecha != null:
				mecha.set_form(DekaBaseMechaController.Form.HQ, true)
				if mecha.hq_interior != null and player != null:
					player.global_position = mecha.hq_interior.get_f1_lobby_world_pos()
					player.rotation.y = 0.0; player.cam_yaw = 0.0; player.cam_pitch = deg_to_rad(8.0)
					player.set_first_person(false)
		"hq_f5":
			if mecha != null:
				mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			_apply_mode(false, true, true)
			if player != null:
				player.set_first_person(false)
		"arena":
			_apply_mode(false, false, false)
			if mecha != null:
				mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if player != null:
				player.global_position = SpdHubWorld.ARENA_CENTER + Vector3(0.0, 0.05, 4.0)
				player.rotation.y = 0.0; player.cam_yaw = 0.0; player.cam_pitch = deg_to_rad(11.0)
				player.weapon_drawn = true
				player.set_first_person(false)
		"mecha_robo":
			if mecha != null:
				mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
			_apply_mode(true, false, false)
			if mecha != null:
				mecha.set_first_person(false)
		_:
			_apply_mode(false, false, false)
			if mecha != null:
				mecha.set_form(DekaBaseMechaController.Form.HQ, true)
			if player != null:
				player.global_position = SpdHubWorld.PLAYER_SPAWN_POS
				player.rotation.y = PI
				player.cam_yaw = PI
				player.cam_pitch = deg_to_rad(13.5)
				player.set_first_person(false)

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
		if active_hero_role == "dekared":
			hud.show_voice_line("S.P.D. #01 · DEKARED", "1! Hitotsu! DekaRed xuất kích! [Q] Song Súng D-Magnum · [F/U/R/B/N] Gun-Fu · [X] Hybrid Magnum · [V] 1P Visor · [F9] Hub Đổi Nhân Vật!", 6.8)
		else:
			hud.show_voice_line("S.P.D. #100 · DEKAMASTER", "Chỉ huy DekaMaster xuất kích! [Q] D-Sword Vega · [LMB/RMB] 4 Chuỗi Kiếm & Phản Đạn · [X] Vega Impulse · [1/2/3] 3 Dạng DekaBase · [F9] Hub!", 6.8)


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
			mecha.alert_active = false
			if sfx: sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0, 1.12)
			hud.show_voice_line("BỆ #3 LỤC · SỬA GIÁP", "Đã sửa chữa +2.200 HP Giáp Anubicium (%d/%d HP)!" % [int(mecha.hp), int(mecha.max_hp)], 3.4)
		"COOLDOWN_REPAIR":
			hud.show_voice_line("BỆ #3 LỤC", "Hệ thống sửa chữa giáp đang hồi chiêu!", 2.0)
		"TOGGLE_SHUTTER":
			hud.show_voice_line("CỬA CUỐN BUỒNG LÁI F5", "Cửa cuốn bạc: %s" % ("ĐANG MỞ" if mecha.bridge.manual_shutter_open else "TỰ ĐỘNG"), 2.4)
		"AIRDROP_GROUND":
			_airdrop_to_street()


func _unhandled_input(event: InputEvent) -> void:
	if _cli_shot_path != "":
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
		return
	if hud != null and hud.is_controls_help_open():
		if event is InputEventKey and event.pressed and not event.echo:
			var hk := (event as InputEventKey).keycode
			if hk == KEY_F4 or hk == KEY_ESCAPE:
				hud.set_controls_help_open(false)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mecha != null and mecha.is_film_transform_active():
			if mb.pressed and mecha.is_film_transform_orbit_mode():
				if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					mecha.handle_film_transform_zoom(-9.0)
				elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					mecha.handle_film_transform_zoom(9.0)
			return
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.handle_mouse_zoom(-1.0)
				elif in_dekaranger_robo: dekaranger_robo.handle_mouse_zoom(-5.5)
				elif in_mecha: mecha.handle_zoom(-0.6)
				else: player.handle_zoom(-0.45)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.handle_mouse_zoom(1.0)
				elif in_dekaranger_robo: dekaranger_robo.handle_mouse_zoom(5.5)
				elif in_mecha: mecha.handle_zoom(0.6)
				else: player.handle_zoom(0.45)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if not mouse_captured: _set_mouse_capture(true)
				elif in_5squad_drive: pass
				elif in_dekaranger_robo: dekaranger_robo.trigger_primary_attack()
				elif in_mecha: mecha.trigger_primary_fire()
				else: player.trigger_primary_attack()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				if in_dekaranger_robo:
					pass # Held Guard / Perfect Parry polled continuously in DekarangerRoboController
				elif not in_mecha:
					if player.weapon_drawn: player.set_guard_held(true)
					else: player.trigger_secondary_flourish()
				else: mecha.toggle_cockpit_subcam()
			elif mb.button_index == MOUSE_BUTTON_MIDDLE:
				if not in_mecha and not in_dekaranger_robo: player.toggle_lock_on()
		else:
			if mb.button_index == MOUSE_BUTTON_RIGHT and not in_mecha and not in_dekaranger_robo:
				player.set_guard_held(false)

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mecha != null and mecha.is_film_transform_active():
			if mecha.is_film_transform_orbit_mode() and (mouse_captured or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
				mecha.handle_film_transform_orbit(mm.relative)
			return
		if mouse_captured:
			if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.handle_mouse_look(mm.relative)
			elif in_dekaranger_robo: dekaranger_robo.handle_mouse_look(mm.relative)
			elif in_mecha: mecha.handle_mouse_motion(mm.relative)
			else: player.handle_mouse_motion(mm.relative)

	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		# Responsive Film Transformation Director Controls (`[Space]` Skip, `[C]` Cinema/1P/360°, `[V]` 0.5x/1x/2x, `[P]` Pause!)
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
		match k:
			KEY_F5:
				_start_full_cinema_showcase()
				return
			KEY_ESCAPE, KEY_TAB:
				if k == KEY_ESCAPE and hud != null and hud.is_episode_clear_open():
					hud.hide_episode_clear()
					_on_qa_action("mode_sandbox")
				else:
					_set_mouse_capture(not mouse_captured)
			KEY_F1:
				hud.toggle_qa_panel()
				if hud._panel_qa.visible: _set_mouse_capture(false)
			KEY_F4:
				_on_qa_action("toggle_controls_help")
			KEY_V:
				if in_5squad_drive and dekamachine_hangar != null: dekamachine_hangar.toggle_camera_view()
				elif in_dekaranger_robo: dekaranger_robo.toggle_camera_view()
				elif in_mecha: mecha.set_first_person(not mecha.is_first_person)
				else: player.set_first_person(not player.is_first_person)
			KEY_C:
				if in_5squad_drive or in_dekaranger_robo:
					_toggle_gattai_split()
				elif in_mecha:
					mecha.set_first_person(true); mecha.toggle_cockpit_subcam()
				elif dekamachine_hangar != null and (dekamachine_hangar.is_player_near_control_console(player.global_position) or dekamachine_hangar.is_player_near_deployed_vehicle(player.global_position)):
					_toggle_gattai_split()
				else:
					player.trigger_tactical_dodge()
			KEY_U:
				if in_dekaranger_robo: pass
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_battle_ready_intro()
					else: mecha.trigger_robo_shoulder_cannon()
				else: player.trigger_iaido_blink_slash()
			KEY_R:
				if in_dekaranger_robo: dekaranger_robo.trigger_justice_flash()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_full_burst_allout()
					else: mecha.trigger_form_ultimate_r()
				elif not in_5squad_drive:
					player.trigger_rising_vega_fang() # Pass 9: auto-draws sword cleanly; [F10] respawns dummies!
			KEY_B:
				if in_5squad_drive and dekamachine_hangar != null:
					dekamachine_hangar.alert_active = not dekamachine_hangar.alert_active
					world.set_alert_level(1.0 if dekamachine_hangar.alert_active else 0.0)
					if sfx and dekamachine_hangar.alert_active: sfx.play_sfx("spd_siren", -2.0, 0.0)
				elif in_dekaranger_robo:
					dekaranger_robo.alert_active = not dekaranger_robo.alert_active
					world.set_alert_level(1.0 if dekaranger_robo.alert_active else 0.0)
					if sfx and dekaranger_robo.alert_active: sfx.play_sfx("spd_siren", -2.0, 0.0)
				elif in_mecha: mecha.toggle_alert(); world.set_alert_level(1.0 if mecha.alert_active else 0.0)
				else: player.trigger_spinning_back_slash()
			KEY_L:
				_toggle_day_night()
			KEY_N:
				if Input.is_key_pressed(KEY_SHIFT):
					var auto_on := world.toggle_auto_24h()
					hud.show_voice_line("CHU KỲ 24H MEGALO CITY", "Chu kỳ Mặt Trời Ngày-Hoàng Hôn-Đêm Tự Động: %s!" % ("ĐANG CHẠY" if auto_on else "ĐÃ TẮT"), 3.4)
				elif (not in_mecha) and (not in_dekaranger_robo) and (not in_5squad_drive):
					player.trigger_cross_x_execution() # Pass 9: auto-draws sword cleanly; [L] toggles Day/Night!
				else:
					_toggle_day_night()
			KEY_SPACE:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive: player.trigger_jump()
			KEY_P:
				if in_5squad_drive: _exit_5squad_drive()
				elif in_dekaranger_robo: _exit_dekaranger_robo()
				elif in_mecha: _stand_up_from_chair()
				else: _sit_down_in_chair(false)
			KEY_Q:
				if in_5squad_drive: pass
				elif in_dekaranger_robo: dekaranger_robo.trigger_signal_cannon()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_catch_rope()
					else: mecha.trigger_form_special_q()
				else: player.trigger_toggle_sword()
			KEY_O:
				if in_mecha: mecha.trigger_robo_low_sweep_kick()
				else: _toggle_5bay_hangar()
			KEY_E:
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
				if dekamachine_hangar != null and dekamachine_hangar.is_player_near_control_console(player.global_position):
					_toggle_5bay_hangar()
					return
				if dekamachine_hangar != null and dekamachine_hangar.is_player_near_deployed_vehicle(player.global_position):
					_enter_dekaranger_robo()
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
				# 3. 5-Floor HQ Interior (Elevator, F2 Reactor Boost, F3 DekaRoom Raid!)
				if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_inside_hq(player.global_position):
					var int_res := mecha.hq_interior.try_interact(player.global_position)
					if int_res == "F2_REACTOR_BOOST":
						mecha.volcanic_charge = 100.0; mecha._q_cd = 0.0
						if sfx: sfx.play_sfx("hq_cockpit_chime", -2.0, 0.0)
						hud.show_voice_line("LÒ PHẢN ỨNG F2", "Đã nạp đầy 100% Năng lượng Tuyệt Chiêu & hồi ngay Khiên Aegis!", 4.0)
					elif int_res == "F3_RAID_TOGGLE":
						var want_raid := not (monsters_enabled and giant_boss_enabled and world.giant_boss != null and world.giant_boss.combat_ai_enabled)
						set_monsters_enabled(want_raid, false)
						set_giant_boss_enabled(want_raid, want_raid, false)
						if sfx: sfx.play_sfx("spd_siren" if want_raid else "hq_console_beep", -2.5, 0.0)
						hud.show_voice_line("PHÒNG HỌP DEKAROOM F3", "ĐỢT ĐÁNH CHẶN ALIENIZER & BOSS 75M: %s! ([F7] Quái · [F8] Robot Khổng Lồ)" % ("ĐÃ PHÁT ĐỘNG!" if want_raid else "ĐÃ TẮT HÒA BÌNH"), 4.6)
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
				if in_5squad_drive or in_dekaranger_robo:
					_toggle_5bay_hangar()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_shield_bash()
					else: mecha.trigger_robo_double_hammer()
				else: _recall_mecha_to_hq_hub()
			KEY_Y:
				if in_dekaranger_robo: dekaranger_robo.trigger_rollcall()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_emergency_rollcall()
					else: mecha.trigger_robo_hero_salute()
			KEY_F:
				if in_dekaranger_robo: dekaranger_robo.trigger_spin_kick()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_heavy_stomp_quake()
					else: mecha.trigger_robo_knee_laser()
				else: player.trigger_whirlwind()
			KEY_J:
				if in_dekaranger_robo:
					if Input.is_key_pressed(KEY_ALT):
						dekaranger_robo.trigger_hit_stagger(dekaranger_robo.global_position - dekaranger_robo.global_transform.basis.z * 60.0)
					elif world != null and world.giant_boss != null and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
						if sfx: sfx.play_voice("vo_judgement", 0.5, true)
						_on_judgement_started(world.giant_boss)
						hud.show_voice_line("DEKARANGER ROBO (45M)", "JUDGEMENT TIME!! Kết nối Tòa Án Vũ Trụ xét xử Đại Thần Long 82m!", 3.8)
				elif in_mecha:
					if Input.is_key_pressed(KEY_ALT):
						mecha.trigger_robo_hit_stagger(mecha.global_position - mecha.global_transform.basis.z * 85.0, Input.is_key_pressed(KEY_SHIFT))
					elif world != null and world.giant_boss != null and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
						if sfx: sfx.play_voice("vo_judgement", 0.5, true)
						_on_judgement_started(world.giant_boss)
						hud.show_voice_line("CẦU CHỈ HUY S.P.D.", "JUDGEMENT TIME!! Xét xử Đại Thần Long Daijinryuu 82m! (X = 2× DMG + 100% VOLCANIC!)", 4.2)
					else:
						hud.show_voice_line("CẦU CHỈ HUY S.P.D.", "Chưa có Boss Khổng Lồ đang hoạt động — bấm [F8] để triệu hồi Boss 82m!", 3.0)
				else: player.trigger_judgement_time()
			KEY_X:
				if in_dekaranger_robo: dekaranger_robo.trigger_justice_flash()
				elif in_mecha: mecha.trigger_robo_lookup_lean()
				else: player.trigger_vega_impulse()
			KEY_K:
				if in_dekaranger_robo: dekaranger_robo.trigger_knockdown(dekaranger_robo.global_position - dekaranger_robo.global_transform.basis.z * 60.0)
				elif in_mecha: mecha.trigger_robo_knockdown(mecha.global_position - mecha.global_transform.basis.z * 85.0, Input.is_key_pressed(KEY_SHIFT))
				else: player.trigger_emergency_henshin()
			KEY_ALT, KEY_CTRL:
				if not in_mecha and not in_dekaranger_robo: player.trigger_phantom_dash()
			KEY_Z:
				if in_dekaranger_robo: pass
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_knee_drop_brace()
					else: mecha.trigger_robo_crouch_toggle()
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
			KEY_T:
				if in_dekaranger_robo: dekaranger_robo.trigger_patarmor_flash()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_head_butt_ram()
					else: mecha.trigger_robo_eye_laser()
				else: player.trigger_talk_command()
			KEY_G:
				if in_dekaranger_robo: dekaranger_robo.trigger_rollcall()
				elif in_mecha:
					if Input.is_key_pressed(KEY_SHIFT): mecha.trigger_robo_power_roar()
					else: mecha.trigger_robo_look_sweep()
				else: player.trigger_rollcall()
			KEY_1:
				if not in_mecha and not in_dekaranger_robo and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(0); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển đến F1 · Sảnh An Ninh (0m)", 2.5)
				else:
					_request_form_switch(DekaBaseMechaController.Form.HQ)
			KEY_2:
				if not in_mecha and not in_dekaranger_robo and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(1); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển đến F2 · Kho Kỹ Thuật (12m)", 2.5)
				else:
					_request_form_switch(DekaBaseMechaController.Form.CRAWLER)
			KEY_3:
				if not in_mecha and not in_dekaranger_robo and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(2); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển đến F3 · Phòng Họp DekaRoom (28m)", 2.5)
				else:
					_request_form_switch(DekaBaseMechaController.Form.ROBO)
			KEY_4:
				if not in_mecha and not in_dekaranger_robo and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(3); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển đến F4 · Sảnh Kính Xanh Atrium (40m)", 2.5)
				elif Input.is_key_pressed(KEY_SHIFT):
					_toggle_dekaranger_wingman()
				else:
					_enter_dekaranger_robo()
			KEY_5:
				if not in_mecha and not in_dekaranger_robo and not in_5squad_drive and mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.is_player_in_elevator(player.global_position):
					mecha.hq_interior.command_elevator_to(4); hud.show_voice_line("THANG MÁY KÍNH", "Đang di chuyển lên F5 · Buồng Lái Chỉ Huy (48m)!", 3.0)
				else:
					_toggle_5bay_hangar()
			KEY_M:
				_toggle_tactical_map()


func _physics_process(delta: float) -> void:
	if _role_hub_active:
		return
	if not in_mecha and mecha != null:
		if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null and mecha.hq_interior.visible:
			mecha.hq_interior.step_with_player(delta, player)
		if mecha.bridge != null and mecha.bridge.visible:
			mecha.bridge.step_bridge(delta, player.global_position, true, mecha.alert_active)


func _process(delta: float) -> void:
	if _role_hub_active:
		_update_role_hub_camera(delta)
		if world != null:
			world.set_cinema_backdrop_clean(true)
			for d in world.dummies_foot:
				if is_instance_valid(d): d.set_hp_label_visible(false)
			if is_instance_valid(world.giant_boss):
				world.giant_boss.set_hp_label_visible(false)
		if _cli_shot_path != "":
			_frame_count += 1
			if _frame_count >= _cli_frames:
				var img_r := get_viewport().get_texture().get_image()
				var err_r := img_r.save_png(_cli_shot_path)
				print("CLI_SHOT_SAVED: %s (err=%d, preset=%s, role_hub=true)" % [_cli_shot_path, err_r, _cli_preset])
				get_tree().quit(0)
		return

	if mecha != null and mecha.is_film_transform_active():
		var lbs := mecha.get_film_transform_labels()
		hud.set_cinema_mode(true, lbs[0], lbs[1], mecha.is_film_transform_paused(), mecha.get_film_transform_progress(), mecha.get_film_transform_slate())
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
					if judged_giant or in_mecha or in_dekaranger_robo:
						mecha.volcanic_charge = 100.0
						if dekaranger_robo != null:
							dekaranger_robo.justice_charge = 100.0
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
	var any_mecha := in_mecha or in_dekaranger_robo or in_5squad_drive
	if dekamachine_hangar != null and dekamachine_hangar.is_busy_transitioning() and _cli_shot_path == "":
		var c_cam := dekamachine_hangar.get_active_camera()
		if c_cam != null and not c_cam.current:
			c_cam.make_current()
	var near_trooper := false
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
				near_trooper = true
	if not any_mecha and not near_trooper and ai_director != null:
		for u in ai_director._active_units:
			if is_instance_valid(u) and not u.is_ko and player.global_position.distance_squared_to(u.global_position) < engage_r2:
				near_trooper = true
				break
	var boss_dist := -1.0
	if is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled and not world.giant_boss.is_ko:
		_blip_boss["pos"] = world.giant_boss.global_position
		_radar_blips.append(_blip_boss)
		var ref_p := dekaranger_robo.global_position if in_dekaranger_robo else (mecha.global_position if (in_mecha or in_bridge_walk) else player.global_position)
		boss_dist = ref_p.distance_to(world.giant_boss.global_position)
	var blips := _radar_blips

	var hq_info := {}
	var bridge_info := {}
	var inside_hq_now := false
	var inside_bridge_now := false
	var upper_cutaway := false
	if not any_mecha and mecha != null:
		if mecha.bridge != null:
			inside_bridge_now = mecha.bridge.is_player_inside_bridge(player.global_position)
			if in_bridge_walk or (mecha.form == DekaBaseMechaController.Form.HQ and inside_bridge_now):
				bridge_info = mecha.bridge.get_bridge_hud_info(mecha.auto_turret_enabled)
				bridge_info["in_bridge"] = inside_bridge_now or in_bridge_walk
		if mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null:
			hq_info = mecha.hq_interior.get_floor_hud_info(player.global_position)
			inside_hq_now = bool(hq_info.get("inside_hq", false))
			var fl_idx: int = int(hq_info.get("floor_idx", 0))
			upper_cutaway = inside_hq_now and fl_idx >= 3
			if bool(hq_info.get("in_elevator", false)):
				player.set_camera_context(2)
			elif inside_hq_now or inside_bridge_now:
				player.set_camera_context(1)
			else:
				player.set_camera_context(0)
		elif in_bridge_walk or inside_bridge_now:
			player.set_camera_context(1)
		else:
			player.set_camera_context(0)
		mecha.set_hq_upper_cutaway(upper_cutaway)

	world.set_indoor_ssr(inside_hq_now or inside_bridge_now or in_bridge_walk)
	# Pass 7/8 Zero-Quality-Loss Enclosed-Room (F1 Closed-Doors Lobby & F3 DekaRoom), Tight-Indoor-Sun & Far-Bridge Culling (preserves F2 10m panoramic window!):
	var py_cur := player.global_position.y
	var enclosed_f1 := inside_hq_now and py_cur < 9.5 and mecha != null and mecha.hq_interior != null and mecha.hq_interior.are_all_f1_doors_closed()
	var enclosed_f3 := inside_hq_now and py_cur > 24.5 and py_cur < 37.5
	var enclosed_outdoor_cull := enclosed_f1 or enclosed_f3
	var tight_sun := inside_hq_now and (py_cur < 38.0 or py_cur >= 47.0)
	world.set_enclosed_f3_mode(enclosed_f3, tight_sun, enclosed_f1, any_mecha)
	if mecha != null and mecha.has_method("set_hq_enclosed_f3_cull"):
		mecha.set_hq_enclosed_f3_cull(enclosed_f3)
	# Hide outdoor floating enemy HP labels & Hub kiosks while walking indoors OR during cinematic transformation/cut-in OR clean cinema QA shots!
	var in_tf_cutin: bool = (mecha != null and mecha.transform_director != null and (bool(mecha.transform_director.active) or bool(mecha.transform_director._qa_freeze_beat0)))
	var clean_cinema_scene: bool = in_tf_cutin or _cli_preset.begins_with("v5_cinema_") or _cli_preset.begins_with("v6_p6_") or _cli_preset.begins_with("v7_p1") or _cli_preset.begins_with("v7_p2") or _cli_preset.begins_with("v7_p3") or _cli_preset.begins_with("v7_p4") or _cli_preset == "v7_p6_megalo_crwl33"
	world.set_cinema_backdrop_clean(clean_cinema_scene)
	if dekaranger_robo != null:
		var want_dkr := dekaranger_robo.combined_active and not (enclosed_outdoor_cull or clean_cinema_scene)
		if dekaranger_robo.visible != want_dkr:
			dekaranger_robo.visible = want_dkr
		if dekaranger_robo._anim != null and dekaranger_robo._anim.active != want_dkr:
			dekaranger_robo._anim.active = want_dkr
	var obs_cam_cur := get_viewport().get_camera_3d()
	var obs_world_p := obs_cam_cur.global_position if obs_cam_cur != null else player.global_position
	if dekamachine_hangar != null:
		var want_hng := not (enclosed_outdoor_cull or clean_cinema_scene)
		if dekamachine_hangar.visible != want_hng:
			dekamachine_hangar.visible = want_hng
		dekamachine_hangar.set_observer_world_pos(obs_world_p)
	# Pass 17 Smart HQ Interior Culling: hide 35 indoor HQ lights & 125 indoor surfaces when outdoors far from HQ (>75m) or piloting Crawler/Robo/5-Squad/45m Robo!
	if mecha != null and mecha.hq_interior != null and mecha.form == DekaBaseMechaController.Form.HQ:
		var want_hq_int := inside_hq_now or ((not in_dekaranger_robo) and (not in_5squad_drive) and obs_world_p.distance_squared_to(SpdHubWorld.MECHA_PARK_POS) < 5776.0)
		if mecha.hq_interior.visible != want_hq_int:
			mecha.hq_interior.visible = want_hq_int
	if mecha != null and mecha.bridge != null and mecha.form == DekaBaseMechaController.Form.HQ and not in_tf_cutin:
		var on_f4_vert := inside_hq_now and py_cur >= 40.5 and mecha.hq_interior != null and (mecha.hq_interior.is_player_on_stairwell(player.global_position) or mecha.hq_interior.is_player_in_elevator(player.global_position))
		var near_f5_bridge := in_mecha or in_bridge_walk or (inside_hq_now and (py_cur >= 45.5 or on_f4_vert))
		if mecha.bridge.visible != near_f5_bridge:
			mecha.bridge.visible = near_f5_bridge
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

	if inside_hq_now and not _was_inside_hq and _cli_preset == "" and not in_bridge_walk:
		hud.show_voice_line("CĂN CỨ DEKABASE HQ", "Đã vào Nội thất 5 Tầng! Trái: Cầu thang 12 nhịp · Phải: Thang máy kính · F2: Nạp Lò · F3: Phát động Đợt Quái · F5: Buồng Lái!", 3.8)
	_was_inside_hq = inside_hq_now

	var prompt := ""
	if not any_mecha:
		var br_prompt := mecha.bridge.get_context_prompt(player.global_position, mecha.auto_turret_enabled) if (mecha.bridge != null and (inside_bridge_now or in_bridge_walk)) else ""
		var hq_prompt := mecha.hq_interior.get_context_prompt(player.global_position) if (mecha.form == DekaBaseMechaController.Form.HQ and mecha.hq_interior != null) else ""
		if br_prompt != "":
			prompt = br_prompt
		elif dekaranger_robo != null and dekaranger_robo.is_player_at_boarding_ring(player.global_position):
			prompt = "[E] LÁI DEKARANGER ROBO (45M) · [C] TÁCH 5 XE · [Shift+4] BẬT AI ĐỒNG MINH"
		elif dekamachine_hangar != null and dekamachine_hangar.is_player_near_control_console(player.global_position):
			prompt = "[E / 5] %s · [C] HỢP THỂ 45M (GATTAI!)" % ("MỞ 5 CỬA KHO BAY 01–05 & PHÓNG 5 XE" if dekamachine_hangar.state == DekaMachineHangarSystem.State.DOCKED_IN_HANGAR else "THU HỒI 5 XE VỀ KHO & ĐÓNG CỬA")
		elif dekamachine_hangar != null and dekamachine_hangar.is_player_near_deployed_vehicle(player.global_position):
			prompt = "[E / 4] LÁI ĐỘI 5 XE DEKAMACHINE (PATSTRIKER #01) · [C] HỢP THỂ 45M · [5] THU HỒI KHO"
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

	var p_pos := dekamachine_hangar.get_lead_vehicle_pos() if in_5squad_drive else (dekaranger_robo.global_position if in_dekaranger_robo else (mecha.global_position if in_mecha else player.global_position))
	var p_yaw := dekamachine_hangar.get_lead_vehicle_yaw() if in_5squad_drive else (dekaranger_robo.rotation.y if in_dekaranger_robo else (mecha.rotation.y if in_mecha else (player.cam_yaw if player.is_first_person else player.rotation.y)))
	var status := dekamachine_hangar.get_hud_status() if in_5squad_drive else (dekaranger_robo.get_hud_status() if in_dekaranger_robo else (mecha.get_hud_status() if in_mecha else player.get_hud_status()))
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
	var active_fm := 4 if in_5squad_drive else (3 if in_dekaranger_robo else mecha.form)
	var alert_any := (dekamachine_hangar != null and dekamachine_hangar.alert_active) if in_5squad_drive else ((dekaranger_robo != null and dekaranger_robo.alert_active) if in_dekaranger_robo else mecha.alert_active)
	var dkr_ai_now := (dekaranger_robo != null and dekaranger_robo.ai_wingman_enabled)
	var hng_st := dekamachine_hangar.state if dekamachine_hangar != null else 0
	hud.update_dock_and_mission(active_fm, ai_director.mode if ai_director != null else 0, ai_director.get_mission_hud_info() if ai_director != null else {}, any_mecha, bgm_now, l_short, alert_any, monsters_enabled, giant_boss_enabled, active_hero_role, dkr_ai_now, hng_st)

	if hud.tactical_map != null and hud.tactical_map.visible:
		var t_list: Array[Vector3] = []
		for d in world.dummies_foot:
			if is_instance_valid(d) and d.entity_enabled and not d.is_ko:
				t_list.append(d.global_position)
		var b_alive := is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled and not world.giant_boss.is_ko
		var b_pos := world.giant_boss.global_position if b_alive else SpdHubWorld.GIANT_BOSS_POS
		var parcels: Array[Dictionary] = world.megalo_city.building_parcels if world.megalo_city != null else []
		hud.tactical_map.update_map_data(p_pos, p_yaw, mecha.global_position, mecha.form, b_pos, b_alive, t_list, parcels, mecha.alert_active or _boss_warning_text != "", world.is_night_mode, world.get_light_mode_label(), active_hero_role)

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
		sfx.update_mecha_physics(
			delta,
			mecha.form,
			in_mecha,
			mecha.speed_kmh,
			mecha._turbo_active,
			indoor_now,
			r_prox
		)
		var boss_active := is_instance_valid(world.giant_boss) and world.giant_boss.entity_enabled and not world.giant_boss.is_ko and world.giant_boss.combat_ai_enabled
		var want_bgm := "patrol_hq"
		if in_dekaranger_robo or (in_mecha and mecha.form != DekaBaseMechaController.Form.HQ) or boss_active or (ai_director != null and ai_director.episode_phase == 2):
			want_bgm = "mecha_boss"
		elif (ai_director != null and ai_director.mode != AlienizerAiDirector.GameMode.SANDBOX) or (monsters_enabled and not any_mecha and not inside_hq_now and not in_bridge_walk and player.weapon_drawn):
			want_bgm = "foot_battle"
		sfx.set_bgm_state(want_bgm)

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
