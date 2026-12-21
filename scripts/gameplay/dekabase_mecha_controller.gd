class_name DekaBaseMechaController
extends CharacterBody3D
## Playable DekaBase 3-Form Giant Mecha (HQ 68m · Crawler 44x82m · Robo 88.5m)
## - Auto-LOD0/LOD1 switching for all 3 forms (GTX 1650 4GB optimized!)
## - Single unified UniversalWalkableBridge (0 duplicate cockpit GLB VRAM; walkable in ALL 3 forms at 48m/39.5m/75.5m!)
## - Distinct Tokusatsu combat kits per form:
##     [1] HQ: Flak Turret · [Q] Aegis Energy Dome Shield · [R] S.P.D. Fortress Overcharge (6-Salvo + Repair)
##     [2] Crawler: 4x4 Emerald Cannons · [Shift] Turbo Ram 165km/h · [Q] 8-Missile Homing Salvo · [R] 16-Barrel Emerald Barrage
##     [3] Robo: Mega Punch / Finger Cannon · [Q] 10-Pod Finger Missiles · [Shift] Anubicium Guard (+Perfect Guard) · [R] Volcanic Buster

signal voice_line_triggered(speaker: String, text: String)
signal mecha_damage_taken(dmg: float, label: String)
signal transform_ruby_flash(alpha: float)
signal transform_cinema_title(title_jp: String, subtitle_vn: String, accent: Color)
signal transform_finished(new_form: int)
signal ground_quake_impulse(origin: Vector3, intensity: float)
signal cinema_beat_triggered(wash_col: Color, wash_strength: float, sky_dim: float, hold_s: float, bloom_boost: float, letterbox: bool)

const GLB_HQ := "res://assets/models/dekabase_hq.glb"
const GLB_HQ_LOD1 := "res://assets/models/dekabase_hq_lod1.glb"
const GLB_CRAWLER := "res://assets/models/dekabase_crawler.glb"
const GLB_CRAWLER_LOD1 := "res://assets/models/dekabase_crawler_lod1.glb"
const GLB_ROBO := "res://assets/models/dekabase.glb"
const GLB_ROBO_LOD1 := "res://assets/models/dekabase_lod1.glb"
const SH_HEX_SHIELD := preload("res://shaders/energy_hex_shield.gdshader")
const SH_LASER_BEAM := preload("res://shaders/tokusatsu_laser_beam.gdshader")
const SH_DUST_CLOUD := preload("res://shaders/tokusatsu_dust_cloud.gdshader")
const SH_SPARK := preload("res://shaders/tokusatsu_spark.gdshader")
const SH_ASPHALT_SCUFF := preload("res://shaders/tokusatsu_asphalt_scuff.gdshader")
const SH_ARC_BOLT := preload("res://shaders/patstriker_arc_bolt.gdshader")
const TRANSFORM_DIR_SCRIPT := preload("res://scripts/gameplay/dekabase_transform_director.gd")

enum Form { HQ, CRAWLER, ROBO }
enum CockpitCam { HELM_EYE, COMMAND_EP44, TOEI_FRONT_EP44 }

const FORM_SPECS := [
	{"name": "DEKABASE HQ (CĂN CỨ S.P.D.)", "short": "HQ 68m", "max_kmh": 0.0, "bridge_y": 48.0, "bridge_z": 0.0, "cam_dist": 122.0, "cam_ty": 30.0},
	{"name": "DEKABASE CRAWLER (PHÁO ĐÀI)", "short": "CRAWLER 120km/h", "max_kmh": 120.0, "bridge_y": 39.5, "bridge_z": -15.0, "cam_dist": 108.0, "cam_ty": 19.0},
	{"name": "DEKABASE ROBO (ROBOT 88.5M)", "short": "ROBO 88.5m", "max_kmh": 58.0, "bridge_y": 75.5, "bridge_z": -15.0, "cam_dist": 126.0, "cam_ty": 39.0},
]

var is_piloted := false
var is_neo_city: bool = false
var pilot_role := "dekamaster"
var bridge_walk_active := false
var is_first_person := true
var cockpit_cam_mode: int = CockpitCam.HELM_EYE
var form: int = Form.HQ
var alert_active := false
var auto_turret_enabled := false
var recall_beacon_active := false
var sfx: SpdSfxEngine = null
var _is_transforming := false
var _transform_target_form: int = Form.HQ
var _transform_queue: Array[Dictionary] = []
var _transform_step_t := 0.0
var _transform_ring_cd := 0.0

# Autonomous AI Wingman / Co-op Tank Brain (88.5m DekaBase Robo!)
var unmanned_ai_enabled := false
var ai_wingman_enabled := false
var ai_ally_robo: Node3D = null
var _ai_think_t := 0.0
var _ai_strafe_dir := 1.0
var _ai_patrol_wp_idx := 0
var _ai_guard_t := 0.0
var _ai_guard_fresh := false
var _ai_mode_label := "TRỰC CHIẾN"
var _ai_label_hold_t := 0.0
var _ai_recent_skills: Array[String] = []
var _ai_last_skill := ""
var _ai_chain_t := 0.0
var _ai_react_t := -1.0
var _ai_react_missed := false
var _ai_seen_threat_state := -1
var _ai_dodge_t := 0.0
var _ai_dodge_dir := Vector3.ZERO
var _ai_spacing := "approach"
var _ai_spacing_t := 0.0

var hp := 12600.0
var max_hp := 12600.0
var volcanic_charge := 100.0 # 0..100 shared Ultimate Gauge (Volcanic / Emerald Barrage / Overcharge)
var speed_kmh := 0.0

# Form-specific abilities & cooldowns (Pass 9 balanced anti-spam cooldowns!)
var _cannon_cd := 0.0
var _q_cd := 0.0
var _ram_cd := 0.0
var _auto_turret_cd := 0.0
var _knee_cd := 0.0
var _shoulder_cd := 0.0
var _eye_cd := 0.0
var _catch_rope_cd := 0.0
var _stomp_cd := 0.0
var _roar_cd := 0.0
var _battle_ready_cd := 0.0
var _hammer_cd := 0.0
var _kick_cd := 0.0
var _bash_cd := 0.0
var _headbutt_cd := 0.0
var _brace_cd := 0.0
var _volcanic_power_scale := 1.0

# Active states
var _aegis_timer := 0.0          # HQ [Q] Aegis Dome Shield (6.0s)
var _guard_active := false       # Robo [RMB / Shift] Anubicium Guard
var _guard_press_time := -10.0   # For 0.48s Perfect Guard window!
var _shift_was_held := false     # Edge detector so [Shift+A/D] cannot reset Perfect Guard window
var _rmb_held := false           # Dedicated Right Mouse Button Guard/Bash/Turbo hold state
var _rmb_press_time := -10.0     # Tap (<0.28s) vs Hold (>0.28s) detector for Form 3 Robo RMB!
var _guard_blocked_this_hold := false
var _turbo_active := false       # Crawler [Shift] Turbo Ram 165 km/h
var _qa_hold_shift := false      # CLI QA helper to preview Shift Guard/Turbo without physical key hold
var _barrage_shots_left := 0     # Crawler [R] 16-Barrel Emerald Barrage
var _barrage_shot_timer := 0.0
var _volcanic_firing := false    # Robo [R] Volcanic Buster
var _volcanic_timer := 0.0
var _volcanic_beam_sfx_fired := false
var _volc_hatch_open_sfx_fired := false
var _volc_hatch_close_sfx_fired := false
var _alert_siren_cd := 0.0
var _brake_vent_cd := 0.0
var _knee_laser_timer := 0.0     # Robo [F] Twin Knee Brace Emerald Lasers
var _eye_laser_timer := 0.0      # Robo [T] Head Visor Ruby Scanning Laser
var _shoulder_laser_timer := 0.0 # Robo [U] Twin Shoulder Ruby-Beacon Plasma Cannons
var _catch_rope_timer := 0.0     # Robo [Shift+Q] S.P.D. Catch-Rope Arrest Tether
var _cached_boss: TrainingDummy = null
var _boss_miss_t := -10.0
var _melee_combo_idx := 0        # Alternates close-range [LMB]: MegaPunch -> Backhand -> Uppercut -> Breach Kick -> Double Hammer!
var _combat_anim_timer := 0.0    # Active combat animation lock duration
var _cur_robo_anim := &""
var _robo_anim_cache: Dictionary = {}
var _robo_anim_lod1_cache: Dictionary = {}
var _transform_timer := 0.0
var _robo_anim_cues: Dictionary = {}
var _prev_robo_anim_pos := -1.0
var _pending_mega_punch := false
var _pending_double_hammer := false
var _pending_finger_missile := false
var _pending_uppercut := false
var _pending_backhand := false
var _pending_stomp_quake := false
var _pending_power_roar := false
var _pending_shield_bash := false
var _pending_full_burst_missiles := false
var _pending_breach_kick := false
var _pending_headbutt := false
var _pending_catch_rope := false

var _time := 0.0
var _prewarm_frames := 2

# 12,600-ton Heavy Tokusatsu Physics, Anubicium Poise / Anti-Knockdown & Input Buffer States!
var _knockback_vel := Vector3.ZERO
var _skid_spark_cd := 0.0
var _hit_stop_timer := 0.0
var _crouch_active := false
var _stagger_timer := 0.0
var _stagger_combo := 0
var _knockdown_timer := 0.0
var _knockdown_elapsed := 0.0
var _knockdown_slam_done := false
var poise := 100.0
var max_poise := 100.0
var _poise_regen_delay := 0.0
var _knockdown_immunity_timer := 0.0
var _counter_buff_timer := 0.0
var _beam_counter_mult := 1.0
var _buffered_action := ""
var _buffered_timer := 0.0
var _volcanic_bridge_pulse_cd := 0.0
var _move_pitch_inertia := 0.0
var _move_roll_inertia := 0.0
var _turn_yaw_inertia := 0.0
var _turn_ang_vel := 0.0
var _momentum_vel := Vector2.ZERO
var _step_body_pitch := 0.0
var _step_body_pitch_vel := 0.0
var _step_body_roll := 0.0
var _step_body_roll_vel := 0.0
var _cam_3p_lag_dist := 0.0
var _cam_3p_lag_yaw := 0.0
var _cam_3p_bank_roll := 0.0
var _startup_groan_cd := 0.0
var _turn_groan_cd := 0.0
var _heavy_stop_cd := 0.0
var _was_moving := false
var _fp_stride_t := 0.0
var _fp_stride_side := 1.0
var _prev_fwd_speed := 0.0
var _qa_sim_throttle := 0.0
var _qa_sim_turn := 0.0
var _qa_sim_sprint := false
# Deep Giant-Robot Physics: Dynamic Form Collider, Ballistic Booster-Leap, Hydraulic Anchor Brake,
# 2nd-Order Vertical Chassis Suspension, Crawler Track Pitch/Roll & Solid Titan Collision Solver!
var _body_col: CollisionShape3D
var _vert_vel := 0.0
var _is_airborne := false
var _jump_cd := 0.0
var _air_peak_y := 0.0
var _anchor_brake_t := 0.0
var _wall_impact_cd := 0.0
var _titan_collide_cd := 0.0
var _chassis_heave_y := 0.0
var _chassis_heave_vel := 0.0
var _crawler_pitch := 0.0
var _crawler_pitch_vel := 0.0
var _crawler_roll := 0.0
var _crawler_roll_vel := 0.0
var _last_wall_impact_speed := 0.0
var _last_titan_sep_count := 0

# Procedural real-time Head Look (L/R + Up/Down) & Subtle Waist Twist!
var _proc_head_yaw := 0.0
var _proc_head_pitch := 0.0
var _proc_waist_yaw := 0.0
var _proc_waist_pitch := 0.0
var _robo_skel: Skeleton3D
var _b_waist := -1
var _b_neck := -1
var _b_head := -1
var _b_muzzle_volc := -1
var _b_muzzle_eye := -1
var _b_muzzle_knee_l := -1
var _b_muzzle_knee_r := -1
var _b_muzzle_hand_l := -1
var _b_muzzle_hand_r := -1
var _b_muzzle_sh_l := -1
var _b_muzzle_sh_r := -1
var _b_muzzle_catch_rope := -1
var _b_foot_l := -1
var _b_foot_r := -1

# 3D Damped Spring-Damper Seismic Camera Quake + Pooled Volumetric Dust / Steam / Asphalt Debris / Scuffs!
var _cam_quake_pos := Vector3.ZERO
var _cam_quake_vel := Vector3.ZERO
var _cam_quake_roll := 0.0
var _cam_quake_roll_vel := 0.0
var _crawler_dust_cd := 0.0
var _qa_freeze_env_vfx := false
var _qa_speed_kmh_override := -1.0
var _env_dust_mats: Array[ShaderMaterial] = []
var _env_steam_mats: Array[ShaderMaterial] = []
var _env_mesh_puff: SphereMesh
var _env_mesh_debris: BoxMesh
var _env_mat_debris: StandardMaterial3D
var _env_mesh_spark: BoxMesh
var _env_mat_spark: ShaderMaterial
var _env_mat_spark_flash: ShaderMaterial
var _env_mesh_scuff: Mesh
var _env_dust_list: Array[Dictionary] = []
var _env_steam_list: Array[Dictionary] = []
var _env_debris_chunks: Array[Dictionary] = []
var _env_sparks_list: Array[Dictionary] = []
var _env_spark_flashes: Array[Dictionary] = []
var _env_scuffs: Array[Dictionary] = []
var _env_pyro_list: Array[Dictionary] = []
var _env_soot_list: Array[Dictionary] = []
var _mm_env_dust: MultiMeshInstance3D
var _mm_env_steam: MultiMeshInstance3D
var _mm_env_debris: MultiMeshInstance3D
var _mm_env_sparks: MultiMeshInstance3D
var _mm_env_spark_flash: MultiMeshInstance3D
var _mm_env_pyro: MultiMeshInstance3D
var _mm_env_soot: MultiMeshInstance3D
var _scuff_pool: Array[MeshInstance3D] = []
var _scuff_mats: Array[ShaderMaterial] = []
var _scuff_pool_idx := 0
var _shock_pool: Array[MeshInstance3D] = []
var _mesh_transform_ring: TorusMesh = null
var _shock_mats: Array[ShaderMaterial] = []
var _shock_active: Array[Dictionary] = []
var _shock_pool_idx := 0

var cam_yaw := 0.0
var cam_pitch := deg_to_rad(7.0)
var cam_3p_dist := 126.0
var _cam_yaw_vis := 0.0
var _cam_pitch_vis := deg_to_rad(7.0)
var _cam_orbit_idle_t := 0.0
var _finisher_cam_blend := 0.0
var telephoto_lens: bool = false
var _decal_pool: Array[Decal] = []
var _decal_pool_idx := 0
var _decal_tex: ImageTexture = null
var _trail_mat: ShaderMaterial = null
var _trail_grad: Gradient = null
var _fx_bounce_lights: Array[Dictionary] = []
var _fx_bounce_idx := 0
var _cockpit_look_yaw := 0.0
var _cockpit_look_pitch := 0.0
var _cockpit_yaw_vis := 0.0
var _cockpit_pitch_vis := 0.0
var shake_strength := 0.0
var user_fov_offset := 0.0
var user_shake_scale := 1.0
var _shift_pulse_t := 0.0


func is_transforming() -> bool:
	return _is_transforming or is_film_transform_active()


func trigger_shift_skill_pulse(dur: float = 1.25) -> void:
	## Allows 1-click triggering of the Shift skill card (Anubicium Shield / HQ Repair / Crawler Turbo Ram)!
	_shift_pulse_t = maxf(_shift_pulse_t, dur)

var _exterior_root: Node3D
var _hq_group: Node3D
var _hq_node: Node3D
var _hq_hull_occluder: Node3D
var _hq_hull_occ_indoor_suppressed := false
var _hq_mid_nose_mesh: Node3D
var _hq_dog_head_mesh: Node3D
var _hq_side_upper_mesh: Node3D
var _hq_flank_l: Node3D
var _hq_flank_r: Node3D
var _hq_flank_l_z0 := 0.0
var _hq_flank_r_z0 := 0.0
var _hq_ext_col_static: StaticBody3D
var _hq_flank_col_l: AnimatableBody3D
var _hq_flank_col_r: AnimatableBody3D
var _hq_cavern: Node3D
var _hq_cavern_lights: Array[OmniLight3D] = []
var _hq_flank_open := 0.0
var _hq_upper_cutaway_active := false
var _crawler_group: Node3D
var _crwl_nose_canopy: Node3D
var _crwl_bay01_lift: Node3D
var _crwl_bay01_lift_y0 := 4.40
var _crwl_bay01_ramp: Node3D
var _crwl_bay01_ramp_z0 := 15.22
var _crwl_front_wing_l: Node3D
var _crwl_front_wing_r: Node3D
var _crwl_front_ramp_l: Node3D
var _crwl_front_ramp_r: Node3D
var _crwl_rear_door_l: Node3D
var _crwl_rear_door_r: Node3D
var _crwl_rear_ramp_l: Node3D
var _crwl_rear_ramp_r: Node3D
var _crwl_green_turret_l: Node3D
var _crwl_green_turret_r: Node3D
var _crwl_green_turret_head_l: Node3D
var _crwl_green_turret_head_r: Node3D
var _crwl_bay_lights: Array[OmniLight3D] = []
var _crwl_nose_open := -1.0
var _crwl_wings_open := -1.0
var _crwl_rear_open := -1.0
var _crwl_ramp_open := -1.0
var _crwl_turrets_open := -1.0
var _hq_flank_chase_cached := -2.0
var _robo_group: Node3D
var _robo_volc_core: Node3D
var _robo_anim: AnimationPlayer
var _robo_anim_lod1: AnimationPlayer

var hq_interior: HqWalkableInterior
var bridge: UniversalWalkableBridge
var transform_director: Node3D

# Shared VFX Meshes & Pooled Materials (GTX 1650 optimized!)
var _beam_core: MeshInstance3D
var _beam_outer: MeshInstance3D
var _beam_charge_orb: MeshInstance3D
var _beam_impact: MeshInstance3D
var _beam_impact_core: MeshInstance3D
var _beam_chest_light: OmniLight3D
var _beam_shock_rings: Array[MeshInstance3D] = []
# Real 2004 Toei TV Show VFX Additions (ep49/e_036 Volcanic 12-Ray Fan, crwl_021 Dorsal Cyan Beams, ep49/e_038 Armor Lightning, lfel_077 Anamorphic Siren Bars!)
var _beam_fan_rays: Array[MeshInstance3D] = []
var _beam_fan_offsets: Array[Vector3] = []
var _beam_fan_angles: Array[Vector2] = []
var _crawler_dorsal_beams: Array[MeshInstance3D] = []
var _crawler_dorsal_halos: Array[MeshInstance3D] = []
var _crawler_dorsal_rings: Array[MeshInstance3D] = []
var _crawler_dorsal_beam_t := 0.0
var _crawler_anamorphic_bars: Array[MeshInstance3D] = []
var _robo_shoulder_anamorphic: Array[MeshInstance3D] = []
var _robo_booster_plumes: Array[MeshInstance3D] = []
var _knuckle_charge_orbs: Array[MeshInstance3D] = []
var _knuckle_charge_t := 0.0
var _electric_arcs: Array[Dictionary] = []
var _volc_pyro_cd := 0.0
var _knee_beams: Array[MeshInstance3D] = []
var _knee_halos: Array[MeshInstance3D] = []
var _knee_muzzles: Array[MeshInstance3D] = []
var _knee_impacts: Array[MeshInstance3D] = []
var _shoulder_beams: Array[MeshInstance3D] = []
var _shoulder_halos: Array[MeshInstance3D] = []
var _shoulder_impacts: Array[MeshInstance3D] = []
var _shoulder_muzzles: Array[MeshInstance3D] = []
var _eye_beam: MeshInstance3D
var _eye_halo: MeshInstance3D
var _eye_muzzle: MeshInstance3D
var _eye_impact: MeshInstance3D
var _catch_rope_beam: MeshInstance3D
var _catch_rope_halo: MeshInstance3D
var _catch_rope_muzzle: MeshInstance3D
var _catch_rope_rings: Array[MeshInstance3D] = []
var _catch_rope_sparks: Array[MeshInstance3D] = []
var _last_bone_written: Dictionary = {}
var _last_bone_add: Dictionary = {}
var _aegis_dome: MeshInstance3D
var _aegis_mat: ShaderMaterial
var _guard_shield: MeshInstance3D
var _guard_mat: ShaderMaterial
var _crawler_flames: Array[MeshInstance3D] = []
var _crawler_turret_flares: Array[MeshInstance3D] = []
var _crawler_flare_timer := 0.0
var _recall_beacon: Node3D
var _recall_ring: MeshInstance3D
var env_night_factor := 0.0
var police_overdrive := false
var camera_indoors := false
var _police_rig_hq: SpdPoliceLightKit.PoliceLightRig = null
var _police_rig_crawler: SpdPoliceLightKit.PoliceLightRig = null
var _police_rig_robo: SpdPoliceLightKit.PoliceLightRig = null

var _mat_bolt_cyan: Material
var _mat_bolt_emerald: Material
var _mat_bolt_gold: Material
var _mat_missile_red: StandardMaterial3D
var _mat_missile_plume: ShaderMaterial
var _mesh_bolt_sph: SphereMesh
var _mesh_emerald_beam: CylinderMesh
var _mesh_missile_cap: CapsuleMesh
var _mesh_pressure_disc: Mesh
var _mesh_mach_cone: CylinderMesh
var _sh_pressure_disc: Shader
var _sh_mach_cone: Shader
var _active_missiles: Array[Dictionary] = []
var _pool_bolts: Array[MeshInstance3D] = []
var _active_bolts: Array[Dictionary] = []
var _pool_mflares: Array[MeshInstance3D] = []
var _active_mflares: Array[Dictionary] = []
var _pool_flak_puffs: Array[Dictionary] = []
var _pool_flak_cursor := 0
var _pool_mach_cones: Array[Dictionary] = []
var _pool_mach_cursor := 0
var _pool_missiles: Array[MeshInstance3D] = []
var _grp_dummies_cache: Array[Node] = []
var _grp_mechas_cache: Array[Node] = []
var _grp_enemies_cache: Array[Node] = []
var _grp_cache_t := -10.0
var _grp_enemies_t := -10.0

var _cam_3p_pivot: Node3D
var _cam_3p_arm: SpringArm3D
var _cam_3p: Camera3D


func _ready() -> void:
	add_to_group("giant_mechas")
	collision_layer = 8
	collision_mask = 1
	safe_margin = 0.08
	max_slides = 6
	floor_max_angle = deg_to_rad(35.0)
	wall_min_slide_angle = deg_to_rad(10.0)

	var col := CollisionShape3D.new()
	col.name = "DekaBase_FormCollider"
	add_child(col)
	_body_col = col
	_sync_form_collider()

	_init_shared_vfx_resources()
	_build_exterior_forms()
	_build_combat_vfx()
	_build_recall_beacon()
	GlbLoaderUtil.disable_gi_recursive(self)

	# Single Unified Walkable + Seated Bridge (replaces duplicate DualScale_CockpitRig & Docked_Cockpit_F5!)
	bridge = UniversalWalkableBridge.new()
	bridge.position = Vector3(0.0, 48.0, 0.0)
	bridge.sfx = sfx
	add_child(bridge)

	# Frame-by-Frame Toei Film 3-Form Mechanical Transformation Director (`dekabase_transform.glb`)
	transform_director = TRANSFORM_DIR_SCRIPT.new()
	transform_director.bridge = bridge
	transform_director.sfx = sfx
	transform_director.beat_callout.connect(func(sp: String, tx: String): voice_line_triggered.emit(sp, tx))
	transform_director.cinema_beat_title.connect(func(tj: String, sv: String, ac: Color): transform_cinema_title.emit(tj, sv, ac))
	transform_director.ruby_flash_changed.connect(func(a: float): transform_ruby_flash.emit(a))
	transform_director.sequence_finished.connect(_on_film_transform_finished)
	add_child(transform_director)

	_setup_cameras()
	for mi_ext in GlbLoaderUtil.find_all_meshes(_exterior_root):
		if mi_ext.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			mi_ext.layers |= 2
	for mi_tf in GlbLoaderUtil.find_all_meshes(transform_director):
		if mi_tf.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			mi_tf.layers |= 2
	set_form(Form.HQ, true)
	set_piloted(false)


func _sync_form_collider() -> void:
	## Morph Jolt Physics collider cleanly to exact canonical footprint of each of the 3 DekaBase forms:
	##   - HQ 68m: solid 44x66x40m fortress box (prevents clipping into plaza buildings & anchors walkable interior)
	##   - Crawler 82m: horizontal Z-axis Capsule (r=18.5m, h=76m) -> prevents 24m prow/tail building clipping & glides along walls!
	##   - Robo 88.5m: vertical Capsule (r=16.5m, h=86m) -> zero sharp box-corner snagging during 360-deg turns in Megalo avenues!
	if _body_col == null:
		return
	if form == Form.HQ:
		var bs := BoxShape3D.new()
		bs.size = Vector3(44.0, 66.0, 40.0)
		_body_col.shape = bs
		_body_col.position = Vector3(0.0, 33.0, 0.0)
		_body_col.rotation = Vector3.ZERO
	elif form == Form.CRAWLER:
		var cap := CapsuleShape3D.new()
		cap.radius = 18.5
		cap.height = 76.0
		_body_col.shape = cap
		_body_col.position = Vector3(0.0, 18.5, 0.0)
		_body_col.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	else:
		var cap_r := CapsuleShape3D.new()
		cap_r.radius = 16.5
		cap_r.height = 86.0
		_body_col.shape = cap_r
		_body_col.position = Vector3(0.0, 43.0, 0.0)
		_body_col.rotation = Vector3.ZERO


func get_titan_mass_tons() -> float:
	return 999999.0 if form == Form.HQ else 12600.0


func get_titan_collision_radius() -> float:
	if form == Form.HQ:
		return 24.0
	return 19.5 if form == Form.CRAWLER else 17.5


func is_titan_active() -> bool:
	return visible


func apply_giant_impulse(imp_vel: Vector3) -> void:
	if form == Form.HQ:
		return
	var flat := Vector3(imp_vel.x, 0.0, imp_vel.z)
	if flat.length_squared() < 0.001:
		return
	_knockback_vel += flat
	if _knockback_vel.length() > 36.0:
		_knockback_vel = _knockback_vel.normalized() * 36.0
	var local_imp := global_transform.basis.inverse() * flat
	_chassis_heave_vel -= clampf(flat.length() * 0.16, 0.8, 4.2)
	if form == Form.CRAWLER:
		_crawler_pitch_vel += clampf(local_imp.z * 0.75, -14.0, 14.0)
		_crawler_roll_vel -= clampf(local_imp.x * 0.85, -14.0, 14.0)
	else:
		_step_body_pitch_vel += clampf(local_imp.z * 0.65, -12.0, 12.0)
		_step_body_roll_vel -= clampf(local_imp.x * 0.75, -12.0, 12.0)


func trigger_mecha_space_action() -> bool:
	## [Space] Deep Giant-Robot Physics Action:
	##   - Robo 88.5m: 12,600-ton Hydraulic Booster-Leap + Seismic Crater Landing Slam Shockwave!
	##   - Crawler 82m: Hydraulic Anchor Emergency Brake (3.8x stopping force, -4.8 deg nose-dive, twin-track dust/sparks!)
	if _is_transforming or _knockdown_timer > 0.0 or _volcanic_firing:
		return false
	if form == Form.CRAWLER:
		if _anchor_brake_t > 0.25:
			return false
		_anchor_brake_t = 0.95
		_turbo_active = false
		var spd := _momentum_vel.length()
		var brake_int := clampf(spd / 24.0, 0.45, 1.55)
		_crawler_pitch_vel -= 26.0 * brake_int
		_chassis_heave_vel -= 4.8 * brake_int
		shake_strength = maxf(shake_strength, 0.42 * brake_int)
		if sfx:
			sfx.play_mecha_sfx("mecha_steam_vent", -1.5, 0.03, 0.78)
			sfx.play_mecha_sfx("transform_lock_clank", -2.5, 0.03, 0.74)
		for sx in [-18.5, 18.5]:
			var fp := global_position + global_transform.basis * Vector3(sx, 0.9, -22.0)
			_spawn_dust_debris_cluster(fp, 9, 8, spd > 14.0, brake_int, -global_transform.basis.z)
			_spawn_asphalt_scuff(fp, 1.35, true)
			_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(sx, 14.0, -14.0), global_transform.basis.x * signf(sx), 6)
		if bridge != null:
			bridge.apply_bridge_impulse(Vector3(0.0, -0.36 * brake_int, -0.44 * brake_int), Vector3(-16.0 * brake_int, 0.0, 0.0), false, 0.0)
		ground_quake_impulse.emit(global_position, 1.2 * brake_int)
		voice_line_triggered.emit("DEKABASE CRAWLER", "PHANH NEO THỦY LỰC KHẨN CẤP — HYDRAULIC ANCHOR BRAKE!!")
		return true
	if form == Form.ROBO:
		if _is_airborne or _jump_cd > 0.0 or _stagger_timer > 0.35 or is_bay_movement_locked():
			return false
		_crouch_active = false
		_guard_active = false
		_is_airborne = true
		_vert_vel = 22.0
		_air_peak_y = global_position.y
		_jump_cd = 2.6
		var fwd := -global_transform.basis.z
		if (is_piloted and Input.is_key_pressed(KEY_W)) or _qa_sim_throttle > 0.1 or ai_wingman_enabled:
			_momentum_vel += Vector2(fwd.x, fwd.z) * 6.5
		_chassis_heave_vel += 4.5
		_step_body_pitch_vel -= 10.5
		_cam_quake_vel += Vector3(0.0, -14.0, 0.0)
		shake_strength = maxf(shake_strength, 0.62)
		if sfx:
			sfx.play_mecha_sfx("mecha_hydraulic", -1.0, 0.03, 0.88)
			sfx.play_mecha_sfx("mecha_steam_vent", -1.5, 0.03, 0.80)
		_spawn_ground_shockwave(global_position + Vector3(0.0, 0.9, 0.0), Color(0.28, 0.92, 1.0), 4.2, 0.62)
		for sx in [-15.0, 15.0]:
			var fp := global_position + global_transform.basis * Vector3(sx, 0.9, 0.0)
			_spawn_dust_debris_cluster(fp, 8, 6, true, 1.25)
			_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(sx, 14.0, 4.0), Vector3(sx * 0.04, -0.8, 0.35).normalized(), 7)
		if bridge != null:
			bridge.apply_bridge_impulse(Vector3(0.0, 0.42, 0.18), Vector3(11.0, 0.0, 0.0), false, 0.0)
		ground_quake_impulse.emit(global_position, 1.35)
		voice_line_triggered.emit("DEKABASE ROBO (88.5M)", "ĐỘNG CƠ PHẢN LỰC 12.600 TẤN — BOOSTER LEAP!!")
		return true
	return false


func _on_robo_landing_slam(impact_speed: float) -> void:
	## 12,600-ton Seismic Crater Touchdown: vertical chassis spring compression, shockwave AoE shove & Boss stagger!
	var imp_n := clampf(impact_speed / 22.0, 0.65, 1.55)
	_chassis_heave_vel -= clampf(impact_speed * 0.46, 5.2, 12.5)
	_step_body_pitch_vel += 18.5 * imp_n
	_cam_quake_vel += Vector3(0.0, -26.0 * imp_n, 0.0)
	_cam_quake_roll_vel += randf_range(-12.0, 12.0) * imp_n
	shake_strength = maxf(shake_strength, 1.15 * imp_n)
	if _combat_anim_timer <= 0.15 and not _volcanic_firing and _knockdown_timer <= 0.0:
		_combat_anim_timer = 0.82
		_play_robo_anim("AN_DekaBase_Landing_Heavy", 0.08, 1.18, true)
	if sfx:
		sfx.play_mecha_sfx("explosion_giant", -0.5, 0.02, 0.86)
		sfx.play_mecha_sfx("mecha_step", 0.8, 0.02, 0.74)
		sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.04, 0.82)
	var gp := Vector3(global_position.x, 0.9, global_position.z)
	_spawn_ground_shockwave(gp, Color(1.0, 0.78, 0.28), 5.6 * imp_n, 0.74)
	_spawn_ground_shockwave(gp + Vector3(0.0, 0.3, 0.0), Color(0.76, 0.72, 0.66), 4.4 * imp_n, 0.65)
	_spawn_dust_debris_cluster(gp, 18, 16, true, 1.65 * imp_n)
	_spawn_toei_pyro_explosion(gp + Vector3(0.0, 2.5, 0.0), 1.15 * imp_n, true)
	_trigger_fx_bounce_light(gp + Vector3(0.0, 8.0, 0.0), Color(1.0, 0.72, 0.24), 22.0 * imp_n, 155.0, 1.85, true)
	SpdHubWorld.emit_downwash(Vector4(gp.x, gp.z, 1.0 / 96.0, clampf(3.8 * imp_n, 2.4, 5.2)))
	for sx in [-15.2, 15.2]:
		_spawn_asphalt_scuff(global_position + global_transform.basis * Vector3(sx, 0.08, 0.0), 1.48 * imp_n, true)
		_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(sx * 1.15, 24.0, -1.0), global_transform.basis.x * signf(sx), 8)
	if bridge != null:
		bridge.apply_bridge_impulse(Vector3(0.0, -0.92 * imp_n, 0.26), Vector3(-18.0 * imp_n, 0.0, randf_range(-6.0, 6.0)), true, 0.24)
	ground_quake_impulse.emit(gp, 2.2 * imp_n)
	# AoE Seismic Shockwave damages & physically shoves nearby Boss / Troopers (cached group arrays -> 0 scene tree scan!)
	_refresh_combat_target_groups()
	for grp_arr in [_grp_dummies_cache, _grp_enemies_cache]:
		for n in grp_arr:
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			if n.get("is_ko") == true or n.get("entity_enabled") == false:
				continue
			var rel := (n as Node3D).global_position - global_position
			rel.y = 0.0
			var d := rel.length()
			if d > 0.01 and d < 72.0:
				var rdir := rel / d
				var falloff := clampf(1.0 - (d / 72.0), 0.25, 1.0)
				var is_boss := (n is TrainingDummy and (n as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
				if n.has_method("apply_hit"):
					n.apply_hit((440.0 if is_boss else 180.0) * imp_n * falloff, (n as Node3D).global_position + Vector3(0.0, 26.0 if is_boss else 1.0, 0.0), rdir, "SEISMIC LANDING SLAM!!")
				if is_boss and n.has_method("apply_giant_impulse"):
					n.apply_giant_impulse(rdir * (24.0 * imp_n * falloff))
				elif not is_boss and n.has_method("apply_trample_launch"):
					n.apply_trample_launch(rdir * (18.0 * falloff) + Vector3(0.0, 8.5 * falloff, 0.0))


func _handle_wall_collisions(pre_vel: Vector3, _delta: float) -> void:
	## Real Skyscraper / Barrier Collision Physics: strip inward wall-glue momentum, apply steel rebound, sparks & cockpit throw!
	var cnt := get_slide_collision_count()
	if cnt <= 0:
		return
	var max_imp := 0.0
	var max_scrape := 0.0
	var best_n := Vector3.ZERO
	var best_pos := global_position
	for i in cnt:
		var col := get_slide_collision(i)
		if col == null:
			continue
		var n := col.get_normal()
		if absf(n.y) > 0.55:
			continue
		var n_xz := Vector2(n.x, n.z)
		if n_xz.length_squared() < 0.01:
			continue
		n_xz = n_xz.normalized()
		var vn := -(pre_vel.x * n_xz.x + pre_vel.z * n_xz.y)
		var tang := Vector2(-n_xz.y, n_xz.x)
		var vt := absf(pre_vel.x * tang.x + pre_vel.z * tang.y)
		# Strip inward component from persistent _momentum_vel so giant titan never glues into walls!
		var mom_in := _momentum_vel.dot(n_xz)
		if mom_in < 0.0:
			_momentum_vel -= n_xz * mom_in * (1.20 if vn > 5.0 else 1.02)
		var kb_in := _knockback_vel.x * n_xz.x + _knockback_vel.z * n_xz.y
		if kb_in < 0.0:
			_knockback_vel.x -= n_xz.x * kb_in * 1.18
			_knockback_vel.z -= n_xz.y * kb_in * 1.18
		if vn > max_imp:
			max_imp = vn
			best_n = Vector3(n_xz.x, 0.0, n_xz.y)
			best_pos = col.get_position()
		if vt > max_scrape:
			max_scrape = vt
			if max_imp <= 0.1:
				best_n = Vector3(n_xz.x, 0.0, n_xz.y)
				best_pos = col.get_position()
	if max_imp > 5.2 and _wall_impact_cd <= 0.0:
		_last_wall_impact_speed = max_imp
		_wall_impact_cd = 0.55
		var imp_s := clampf(max_imp / 22.0, 0.45, 1.50)
		shake_strength = maxf(shake_strength, 0.65 * imp_s)
		_chassis_heave_vel -= 3.8 * imp_s
		var l_n := global_transform.basis.inverse() * best_n
		if form == Form.CRAWLER:
			_crawler_pitch_vel += clampf(l_n.z * 16.0 * imp_s, -16.0, 16.0)
			_crawler_roll_vel -= clampf(l_n.x * 16.0 * imp_s, -16.0, 16.0)
		else:
			_step_body_pitch_vel += clampf(l_n.z * 15.0 * imp_s, -15.0, 15.0)
			_step_body_roll_vel -= clampf(l_n.x * 15.0 * imp_s, -15.0, 15.0)
		var hit_p := Vector3(best_pos.x, clampf(best_pos.y, 4.0, 32.0), best_pos.z)
		_spawn_dust_debris_cluster(hit_p, 10, 10, true, 1.15 * imp_s, best_n)
		_spawn_ground_shockwave(Vector3(best_pos.x, 0.9, best_pos.z), Color(1.0, 0.72, 0.28), 3.0 * imp_s, 0.50)
		if sfx:
			sfx.play_mecha_sfx("mecha_armor_hit", -1.2, 0.04, 0.80)
			if max_imp > 14.0:
				sfx.play_mecha_sfx("explosion_giant", -3.0, 0.03, 0.88)
		if bridge != null:
			bridge.apply_bridge_impulse(Vector3(l_n.x * 0.45 * imp_s, -0.32 * imp_s, l_n.z * 0.52 * imp_s), Vector3(l_n.z * 14.0 * imp_s, 0.0, -l_n.x * 14.0 * imp_s), false, 0.0)
		ground_quake_impulse.emit(hit_p, 1.2 * imp_s)
	elif max_scrape > 8.5 and _wall_impact_cd <= 0.0:
		_wall_impact_cd = 0.28
		var sp_p := Vector3(best_pos.x, clampf(best_pos.y, 3.0, 24.0), best_pos.z)
		_spawn_dust_debris_cluster(sp_p, 4, 3, true, 0.65, best_n)
		if sfx:
			sfx.play_mecha_sfx("transform_lock_clank", -7.0, 0.06, 1.12)


func _closest_hull_point_xz(other_pos: Vector3) -> Vector3:
	## Exact 2D stadium/capsule hull support point: Crawler uses its 48m local Z spine; Robo/HQ use center.
	if form != Form.CRAWLER:
		return Vector3(global_position.x, 0.0, global_position.z)
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return Vector3(global_position.x, 0.0, global_position.z)
	fwd = fwd.normalized()
	var rel := Vector3(other_pos.x - global_position.x, 0.0, other_pos.z - global_position.z)
	var proj := clampf(rel.dot(fwd), -23.0, 23.0)
	return Vector3(global_position.x, 0.0, global_position.z) + fwd * proj


func _refresh_combat_target_groups(force: bool = false) -> void:
	if force or _time - _grp_cache_t >= 0.75 or _grp_dummies_cache.is_empty():
		_grp_cache_t = _time
		_grp_dummies_cache = get_tree().get_nodes_in_group("training_dummies")
		_grp_mechas_cache = get_tree().get_nodes_in_group("giant_mechas")
	if force or _time - _grp_enemies_t >= 0.50:
		_grp_enemies_t = _time
		_grp_enemies_cache = get_tree().get_nodes_in_group("alienizer_enemies")


func _resolve_giant_body_collisions(_delta: float) -> void:
	## Solid Mass-Weighted Titan-vs-Boss, Titan-vs-Titan & Trooper Trample Solver (ZERO ghost phasing!).
	var my_mass := get_titan_mass_tons()
	var my_inv_m := 0.0 if form == Form.HQ else (1.0 / my_mass)
	var my_rad := get_titan_collision_radius()
	var my_vel := Vector3(_momentum_vel.x + _knockback_vel.x, 0.0, _momentum_vel.y + _knockback_vel.z)

	_refresh_combat_target_groups()

	# 1) Solid collisions against 82m Giant Boss Daijinryuu & Troopers
	for n in _grp_dummies_cache:
		if not is_instance_valid(n) or not (n is TrainingDummy):
			continue
		var d := n as TrainingDummy
		if not d.entity_enabled or d.is_ko:
			continue
		var hull_p := _closest_hull_point_xz(d.global_position)
		var delta_xz := Vector3(d.global_position.x - hull_p.x, 0.0, d.global_position.z - hull_p.z)
		var dist := delta_xz.length()
		if d.preset == TrainingDummy.Preset.ALIENIZER_TROOPER:
			# Trample tiny 1.8m Troopers cleanly out of giant footprints / tracks!
			var tramp_r := my_rad + 2.2
			if dist < tramp_r and form != Form.HQ and (speed_kmh > 6.0 or _is_airborne):
				var push_d := (delta_xz / maxf(dist, 0.01)) if dist > 0.05 else -global_transform.basis.z
				if d.has_method("apply_trample_launch"):
					d.apply_trample_launch(push_d * clampf(12.0 + speed_kmh * 0.14, 12.0, 26.0) + Vector3(0.0, 6.5, 0.0))
			continue
		# Giant Boss Daijinryuu (11,000 tons!)
		var other_rad: float = d.get_titan_collision_radius() if d.has_method("get_titan_collision_radius") else 18.0
		var min_sep := my_rad + other_rad
		if dist < min_sep:
			var n_dir := (delta_xz / dist) if dist > 0.01 else -global_transform.basis.z
			var pen := min_sep - dist
			var o_mass: float = d.get_titan_mass_tons() if d.has_method("get_titan_mass_tons") else 11000.0
			var o_inv_m := 1.0 / maxf(1.0, o_mass)
			var w_sum := maxf(0.000001, my_inv_m + o_inv_m)
			var w_me := my_inv_m / w_sum
			var w_ot := o_inv_m / w_sum
			if w_me > 0.0:
				global_position -= n_dir * (pen * w_me)
			d.global_position += n_dir * (pen * w_ot)
			var bp := MegaloCityLayout.clamp_boss_position(d.global_position, is_neo_city)
			d.global_position.x = bp.x
			d.global_position.z = bp.z
			_last_titan_sep_count += 1
			var o_vel := Vector3(d.velocity.x, 0.0, d.velocity.z)
			var rel_vn := (my_vel - o_vel).dot(n_dir)
			if rel_vn > 0.0:
				var j := 1.24 * rel_vn
				if w_me > 0.0:
					var mom_in := _momentum_vel.x * n_dir.x + _momentum_vel.y * n_dir.z
					if mom_in > 0.0:
						_momentum_vel.x -= n_dir.x * mom_in * (0.75 + 0.35 * w_me)
						_momentum_vel.y -= n_dir.z * mom_in * (0.75 + 0.35 * w_me)
					apply_giant_impulse(-n_dir * (j * w_me * 0.65))
				if d.has_method("apply_giant_impulse"):
					d.apply_giant_impulse(n_dir * (j * w_ot * 1.15 + 3.5))
				if rel_vn > 4.5 and _titan_collide_cd <= 0.0:
					_titan_collide_cd = 0.55
					var mid_p := hull_p + n_dir * my_rad + Vector3(0.0, 22.0, 0.0)
					_spawn_dust_debris_cluster(Vector3(mid_p.x, 1.2, mid_p.z), 10, 8, true, clampf(rel_vn / 18.0, 0.6, 1.4), -n_dir)
					_spawn_ground_shockwave(Vector3(mid_p.x, 0.9, mid_p.z), Color(1.0, 0.80, 0.30), 3.4, 0.52)
					shake_strength = maxf(shake_strength, clampf(rel_vn / 24.0, 0.32, 0.95))
					if sfx:
						sfx.play_mecha_sfx("mecha_armor_hit", -0.8, 0.03, 0.78)
						sfx.play_mecha_sfx("transform_lock_clank", -2.5, 0.03, 0.82)
					if bridge != null:
						var ln := global_transform.basis.inverse() * (-n_dir)
						bridge.apply_bridge_impulse(Vector3(ln.x * 0.42, -0.38, ln.z * 0.52), Vector3(ln.z * 14.0, 0.0, -ln.x * 14.0), false, 0.0)

	# 2) Solid Titan-vs-Titan collision against 45m Dekaranger Robo
	for m in _grp_mechas_cache:
		if m == self or not is_instance_valid(m) or not (m is Node3D):
			continue
		if m.has_method("is_titan_active") and not bool(m.is_titan_active()):
			continue
		var other := m as Node3D
		var hull_p := _closest_hull_point_xz(other.global_position)
		var delta_xz := Vector3(other.global_position.x - hull_p.x, 0.0, other.global_position.z - hull_p.z)
		var dist := delta_xz.length()
		var other_rad: float = float(other.get_titan_collision_radius()) if other.has_method("get_titan_collision_radius") else 11.5
		var min_sep := my_rad + other_rad
		if dist < min_sep:
			var n_dir := (delta_xz / dist) if dist > 0.01 else -global_transform.basis.z
			var pen := min_sep - dist
			var o_mass: float = float(other.get_titan_mass_tons()) if other.has_method("get_titan_mass_tons") else 4600.0
			var o_inv_m := 1.0 / maxf(1.0, o_mass)
			var w_sum := maxf(0.000001, my_inv_m + o_inv_m)
			var w_me := my_inv_m / w_sum
			var w_ot := o_inv_m / w_sum
			if w_me > 0.0:
				global_position -= n_dir * (pen * w_me)
			other.global_position += n_dir * (pen * w_ot)
			_last_titan_sep_count += 1
			var o_vel := Vector3.ZERO
			if other is CharacterBody3D:
				o_vel = Vector3((other as CharacterBody3D).velocity.x, 0.0, (other as CharacterBody3D).velocity.z)
			var rel_vn := (my_vel - o_vel).dot(n_dir)
			if rel_vn > 0.0:
				var j := 1.18 * rel_vn
				if w_me > 0.0:
					var mom_in := _momentum_vel.x * n_dir.x + _momentum_vel.y * n_dir.z
					if mom_in > 0.0:
						_momentum_vel.x -= n_dir.x * mom_in
						_momentum_vel.y -= n_dir.z * mom_in
					apply_giant_impulse(-n_dir * (j * w_me * 0.55))
				if other.has_method("apply_giant_impulse"):
					other.apply_giant_impulse(n_dir * (j * w_ot * 0.85))
				if rel_vn > 4.5 and _titan_collide_cd <= 0.0:
					_titan_collide_cd = 0.55
					if sfx:
						sfx.play_mecha_sfx("transform_lock_clank", -2.2, 0.03, 0.86)
					shake_strength = maxf(shake_strength, 0.28)


func _init_shared_vfx_resources() -> void:
	# Pass 9 Genuine HDR Optical Beam Materials (replaces clamped StandardMaterial3D UNSHADED plastic bolts!)
	_mat_bolt_cyan = _mk_laser_shader_mat(Color(0.92, 0.99, 1.0), Color(0.10, 0.86, 1.0), 22.0, 5.4, 14.0, 0.96, 3.0, 0.0)
	_mat_bolt_emerald = _mk_laser_shader_mat(Color(0.94, 1.0, 0.94), Color(0.08, 1.0, 0.44), 24.0, 5.8, 16.0, 0.98, 3.2, 0.0)
	_mat_bolt_gold = _mk_laser_shader_mat(Color(1.0, 0.98, 0.82), Color(1.0, 0.62, 0.08), 22.0, 5.4, 14.0, 0.96, 3.0, 0.0)
	_mat_missile_red = StandardMaterial3D.new()
	_mat_missile_red.albedo_color = Color(0.94, 0.22, 0.14); _mat_missile_red.metallic = 0.45; _mat_missile_red.roughness = 0.28
	_mat_missile_red.emission_enabled = true; _mat_missile_red.emission = Color(1.0, 0.32, 0.12); _mat_missile_red.emission_energy_multiplier = 2.6
	_mat_missile_plume = ShaderMaterial.new(); _mat_missile_plume.shader = SH_SPARK
	_mat_missile_plume.set_shader_parameter("core_color", Color(1.0, 0.99, 0.88, 1.0))
	_mat_missile_plume.set_shader_parameter("tail_color", Color(1.0, 0.44, 0.04, 1.0))
	_mat_missile_plume.set_shader_parameter("hdr_energy", 13.5)
	_mat_missile_plume.set_shader_parameter("radial_fresnel", 1.8)
	_mat_missile_plume.set_shader_parameter("fade_alpha", 1.0)

	_mesh_bolt_sph = SphereMesh.new(); _mesh_bolt_sph.radius = 2.4; _mesh_bolt_sph.height = 4.8; _mesh_bolt_sph.radial_segments = 16; _mesh_bolt_sph.rings = 8
	_mesh_emerald_beam = CylinderMesh.new(); _mesh_emerald_beam.top_radius = 1.25; _mesh_emerald_beam.bottom_radius = 1.65; _mesh_emerald_beam.height = 24.0; _mesh_emerald_beam.radial_segments = 16; _mesh_emerald_beam.rings = 1
	_mesh_missile_cap = CapsuleMesh.new(); _mesh_missile_cap.radius = 0.88; _mesh_missile_cap.height = 4.8; _mesh_missile_cap.radial_segments = 12; _mesh_missile_cap.rings = 4
	_mesh_pressure_disc = GlbLoaderUtil.get_tight_oct_plane_mesh(Vector2(22.0, 22.0), true)
	_mesh_mach_cone = CylinderMesh.new(); _mesh_mach_cone.top_radius = 1.2; _mesh_mach_cone.bottom_radius = 16.5; _mesh_mach_cone.height = 24.0; _mesh_mach_cone.radial_segments = 24; _mesh_mach_cone.rings = 1; _mesh_mach_cone.cap_top = false; _mesh_mach_cone.cap_bottom = false

	_sh_pressure_disc = Shader.new()
	_sh_pressure_disc.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform vec3 ring_col = vec3(1.0, 0.78, 0.24); uniform float alpha_mul = 1.0; void fragment() { float r = length(UV * 2.0 - vec2(1.0)); float band = exp(-pow((r - 0.74) / 0.12, 2.0)); float inner = exp(-pow((r - 0.45) / 0.16, 2.0)) * 0.32; float mask = smoothstep(1.0, 0.86, r); float a = clamp((band * 0.82 + inner) * mask * alpha_mul, 0.0, 1.0); vec3 col = mix(ring_col, vec3(1.0, 0.98, 0.90), clamp(band * 0.75, 0.0, 0.88)); ALBEDO = col * (4.2 + 3.8 * band); ALPHA = a; }"
	_sh_mach_cone = Shader.new()
	_sh_mach_cone.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform vec3 cone_col = vec3(1.0, 0.84, 0.36); uniform float alpha_mul = 1.0; void fragment() { float along = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.20, UV.y); float ring = exp(-pow((UV.y - 0.28) / 0.14, 2.0)); float stripe = 0.65 + 0.35 * sin(UV.x * 37.699 + TIME * 18.0); float a = clamp((along * 0.58 + ring * 0.52) * stripe * alpha_mul, 0.0, 0.92); vec3 col = mix(cone_col, vec3(1.0, 0.99, 0.94), clamp(ring * 0.85, 0.0, 0.9)); ALBEDO = col * (4.8 + 4.0 * ring); ALPHA = a; }"

	# Pre-allocated 12-Step Volumetric Cauliflower Dust & High-Contrast Pressurized Steam Pools + 3D Rubble + Feathered Scuffs
	_env_dust_mats.clear(); _env_steam_mats.clear()
	var _nlut := GlbLoaderUtil.get_noise_lut_rg8()
	for fi in range(12):
		var frac_f := float(fi) / 11.0
		var a_f := lerpf(0.72, 0.02, frac_f)
		var md := ShaderMaterial.new(); md.shader = SH_DUST_CLOUD
		md.set_shader_parameter("noise_lut", _nlut)
		md.set_shader_parameter("top_color", Color(0.74, 0.70, 0.63, a_f))
		md.set_shader_parameter("shadow_color", Color(0.24, 0.23, 0.21, a_f))
		md.set_shader_parameter("fade_alpha", 1.0)
		md.set_shader_parameter("soft_depth_m", 2.6)
		md.set_shader_parameter("noise_scale", 0.24)
		md.set_shader_parameter("billow_speed", 0.78)
		md.set_shader_parameter("seed_offset", float(fi) * 1.9)
		_env_dust_mats.append(md)
		var a_s := lerpf(0.96, 0.03, frac_f)
		var ms := ShaderMaterial.new(); ms.shader = SH_DUST_CLOUD
		ms.set_shader_parameter("noise_lut", _nlut)
		ms.set_shader_parameter("top_color", Color(1.0, 1.0, 1.0, a_s))
		ms.set_shader_parameter("shadow_color", Color(0.42, 0.52, 0.66, a_s))
		ms.set_shader_parameter("fade_alpha", 1.0)
		ms.set_shader_parameter("soft_depth_m", 1.5)
		ms.set_shader_parameter("noise_scale", 0.34)
		ms.set_shader_parameter("billow_speed", 1.45)
		ms.set_shader_parameter("seed_offset", float(fi) * 2.5)
		_env_steam_mats.append(ms)

	_env_mesh_puff = SphereMesh.new(); _env_mesh_puff.radius = 3.2; _env_mesh_puff.height = 6.4; _env_mesh_puff.radial_segments = 12; _env_mesh_puff.rings = 8
	_env_mesh_debris = BoxMesh.new(); _env_mesh_debris.size = Vector3(1.95, 1.05, 2.35)
	_env_mat_debris = StandardMaterial3D.new()
	_env_mat_debris.albedo_color = Color(0.46, 0.44, 0.40)
	_env_mat_debris.roughness = 0.88
	_env_mesh_spark = BoxMesh.new(); _env_mesh_spark.size = Vector3(0.72, 0.72, 10.5)
	_env_mat_spark = ShaderMaterial.new(); _env_mat_spark.shader = SH_SPARK
	_env_mat_spark.set_shader_parameter("core_color", Color(1.0, 0.94, 0.46, 1.0))
	_env_mat_spark.set_shader_parameter("tail_color", Color(1.0, 0.36, 0.02, 1.0))
	_env_mat_spark.set_shader_parameter("hdr_energy", 16.5)
	_env_mat_spark.set_shader_parameter("fade_alpha", 1.0)
	_env_mat_spark_flash = ShaderMaterial.new(); _env_mat_spark_flash.shader = SH_SPARK
	_env_mat_spark_flash.set_shader_parameter("core_color", Color(1.0, 0.96, 0.62, 1.0))
	_env_mat_spark_flash.set_shader_parameter("tail_color", Color(1.0, 0.40, 0.02, 1.0))
	_env_mat_spark_flash.set_shader_parameter("hdr_energy", 11.5)
	_env_mat_spark_flash.set_shader_parameter("radial_fresnel", 3.2)
	_env_mat_spark_flash.set_shader_parameter("fade_alpha", 1.0)
	_env_mesh_scuff = GlbLoaderUtil.get_tight_oct_plane_mesh(Vector2(20.0, 20.0), true)
	# Pre-allocate 16-slot Asphalt Scuff & 10-slot Ground/Air Shockwave ring pools (0 runtime ShaderMaterial.new()/add_child()/queue_free() spikes!)
	for _si in 16:
		var sm := MeshInstance3D.new()
		sm.mesh = _env_mesh_scuff
		var smat := ShaderMaterial.new()
		smat.shader = SH_ASPHALT_SCUFF
		smat.set_shader_parameter("noise_lut", _nlut)
		smat.set_shader_parameter("fade_alpha", 0.78)
		smat.set_shader_parameter("seed_offset", float(_si) * 6.37)
		sm.material_override = smat
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sm.top_level = true
		sm.visible = false
		add_child(sm)
		_scuff_pool.append(sm)
		_scuff_mats.append(smat)
	for _ri in 10:
		var rm := MeshInstance3D.new()
		rm.mesh = _mesh_pressure_disc
		var rmat := ShaderMaterial.new()
		rmat.shader = _sh_pressure_disc
		rmat.set_shader_parameter("ring_col", Vector3(1.0, 0.78, 0.24))
		rmat.set_shader_parameter("alpha_mul", 0.88)
		rm.material_override = rmat
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		rm.top_level = true
		rm.visible = false
		add_child(rm)
		_shock_pool.append(rm)
		_shock_mats.append(rmat)
	# Pooled Ground Fracture Decals (24-slot ring buffer, 0 runtime allocations) + Native Trail3D Missile Shader
	_init_decal_and_trail_pools()
	# 7 Zero-Alloc GPU MultiMesh VFX Pools: Dust (72), Steam (64), Rubble (68), Sparks (64), Flashes (16), Toei Napalm Pyro (48), Oily Diesel Soot (48)!
	_mm_env_dust = _make_env_multimesh(_env_mesh_puff, _env_dust_mats[0], 72, true)
	_mm_env_steam = _make_env_multimesh(_env_mesh_puff, _env_steam_mats[0], 64, true)
	_mm_env_debris = _make_env_multimesh(_env_mesh_debris, _env_mat_debris, 68, false)
	_mm_env_sparks = _make_env_multimesh(_env_mesh_spark, _env_mat_spark, 64, false)
	_mm_env_spark_flash = _make_env_multimesh(_mesh_bolt_sph, _env_mat_spark_flash, 16, false)
	var m_toei_pyro := ShaderMaterial.new(); m_toei_pyro.shader = SH_DUST_CLOUD
	m_toei_pyro.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	m_toei_pyro.set_shader_parameter("top_color", Color(1.0, 0.62, 0.16, 0.94))
	m_toei_pyro.set_shader_parameter("shadow_color", Color(0.46, 0.11, 0.02, 0.97))
	m_toei_pyro.set_shader_parameter("ember_color", Color(1.0, 0.88, 0.42, 1.0))
	m_toei_pyro.set_shader_parameter("ember_strength", 1.85)
	m_toei_pyro.set_shader_parameter("soft_depth_m", 3.0)
	m_toei_pyro.set_shader_parameter("noise_scale", 0.28)
	m_toei_pyro.set_shader_parameter("billow_speed", 1.85)
	_mm_env_pyro = _make_env_multimesh(_env_mesh_puff, m_toei_pyro, 48, true)
	var m_toei_soot := ShaderMaterial.new(); m_toei_soot.shader = SH_DUST_CLOUD
	m_toei_soot.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	m_toei_soot.set_shader_parameter("top_color", Color(0.18, 0.15, 0.13, 0.94))
	m_toei_soot.set_shader_parameter("shadow_color", Color(0.04, 0.03, 0.03, 0.97))
	m_toei_soot.set_shader_parameter("ember_color", Color(1.0, 0.36, 0.05, 1.0))
	m_toei_soot.set_shader_parameter("ember_strength", 0.45)
	m_toei_soot.set_shader_parameter("soft_depth_m", 3.6)
	m_toei_soot.set_shader_parameter("noise_scale", 0.18)
	m_toei_soot.set_shader_parameter("billow_speed", 1.15)
	_mm_env_soot = _make_env_multimesh(_env_mesh_puff, m_toei_soot, 48, true)


func _make_env_multimesh(mesh_res: Mesh, mat_res: Material, max_count: int, with_custom: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = with_custom
	mm.instance_count = max_count
	mm.visible_instance_count = 0
	mm.mesh = mesh_res
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat_res
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.top_level = true
	mmi.visible = false
	mmi.custom_aabb = AABB(Vector3(-900.0, -40.0, -900.0), Vector3(1800.0, 320.0, 1800.0))
	add_child(mmi)
	return mmi


func _mk_emit_mat(col: Color, em: Color, en: float, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = em
	m.emission_energy_multiplier = en
	return m


func _build_exterior_forms() -> void:
	_exterior_root = Node3D.new()
	_exterior_root.name = "MechaExteriorVisuals"
	add_child(_exterior_root)

	# 1. Form HQ (Single crisp LOD0 — removes redundant LOD1 GLB VRAM duplicate!)
	_hq_group = Node3D.new(); _hq_group.name = "Form_HQ_Group"
	_exterior_root.add_child(_hq_group)
	_hq_node = GlbLoaderUtil.load_glb_scene(GLB_HQ, true)
	if _hq_node != null:
		_hq_node.name = "Form_HQ_LOD0"
		_hq_group.add_child(_hq_node)
		_hq_mid_nose_mesh = _hq_node.find_child("AR_DekaBase_HQ_MidNoseAtrium_LOD0", true, false) as Node3D
		_hq_dog_head_mesh = _hq_node.find_child("AR_DekaBase_HQ_DogHeadRoof_LOD0", true, false) as Node3D
		_hq_side_upper_mesh = _split_hq_side_walls_upper(_hq_node)
		_hq_flank_l = _hq_node.find_child("AR_DekaBase_HQ_FlankSlide_L_LOD0", true, false) as Node3D
		_hq_flank_r = _hq_node.find_child("AR_DekaBase_HQ_FlankSlide_R_LOD0", true, false) as Node3D
		_hq_cavern = _hq_node.find_child("AR_DekaBase_HQ_LaunchCavern_LOD0", true, false) as Node3D
		if _hq_flank_l != null: _hq_flank_l_z0 = _hq_flank_l.position.z
		if _hq_flank_r != null: _hq_flank_r_z0 = _hq_flank_r.position.z
		if _hq_cavern != null:
			_hq_cavern.visible = false
			if _hq_cavern is GeometryInstance3D:
				(_hq_cavern as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hq_dyn_excl: Array[String] = [
			"AR_DekaBase_HQ_MidNoseAtrium_LOD0",
			"AR_DekaBase_HQ_DogHeadRoof_LOD0",
			"AR_DekaBase_HQ_SideWallsUpper_LOD0",
			"AR_DekaBase_HQ_FlankSlide_L_LOD0",
			"AR_DekaBase_HQ_FlankSlide_R_LOD0",
			"AR_DekaBase_HQ_LaunchCavern_LOD0",
		]
		# Pass 8/18: Collapse static HQ hull into 1 SHADOWS_ONLY draw + individual 1-draw shadow proxies on cutaway & sliding flanks!
		GlbLoaderUtil.build_merged_shadow_proxy(_hq_node, hq_dyn_excl)
		for dyn_m in [_hq_mid_nose_mesh, _hq_dog_head_mesh, _hq_side_upper_mesh, _hq_flank_l, _hq_flank_r]:
			if dyn_m != null:
				GlbLoaderUtil.build_merged_shadow_proxy(dyn_m)
		GlbLoaderUtil.merge_static_meshes_by_material(_hq_node, PackedStringArray(hq_dyn_excl))
		# Subtle warm-amber threshold fill (keeps deep pitch-black cavern shadow contrast while highlighting the 8 amber runway lights!)
		_hq_cavern_lights.clear()
		for sx_c in [-1.0, 1.0]:
			var clt := OmniLight3D.new()
			clt.position = Vector3(sx_c * 17.6, 1.5, -7.2)
			clt.light_color = Color(1.0, 0.56, 0.14)
			clt.light_energy = 0.0
			clt.omni_range = 16.0
			clt.shadow_enabled = false
			clt.visible = false
			_hq_group.add_child(clt)
			_hq_cavern_lights.append(clt)
		# Pass 10 Lossless HQ Solid-Hull Occluder: strictly inside Left & Right outer side-armor wings (|X| in [16.2..21.6] -> 0 overlap with F1..F5 interior walls!)
		var occ_v := PackedVector3Array()
		var occ_i := PackedInt32Array()
		for bspec in [
			[Vector3(-18.9, 12.0, 0.0), Vector3(5.4, 18.0, 17.0)],
			[Vector3( 18.9, 12.0, 0.0), Vector3(5.4, 18.0, 17.0)],
		]:
			var ctr: Vector3 = bspec[0]; var hsz: Vector3 = (bspec[1] as Vector3) * 0.5
			var bv := occ_v.size()
			for cv in [
				Vector3(-hsz.x,-hsz.y,-hsz.z), Vector3( hsz.x,-hsz.y,-hsz.z), Vector3( hsz.x, hsz.y,-hsz.z), Vector3(-hsz.x, hsz.y,-hsz.z),
				Vector3(-hsz.x,-hsz.y, hsz.z), Vector3( hsz.x,-hsz.y, hsz.z), Vector3( hsz.x, hsz.y, hsz.z), Vector3(-hsz.x, hsz.y, hsz.z),
			]:
				occ_v.append(ctr + cv)
			for ti in [0,2,1, 0,3,2, 4,5,6, 4,6,7, 0,4,7, 0,7,3, 1,2,6, 1,6,5, 3,7,6, 3,6,2, 0,1,5, 0,5,4]:
				occ_i.append(bv + ti)
		var hq_occ_res := ArrayOccluder3D.new()
		hq_occ_res.set_arrays(occ_v, occ_i)
		var hq_occ := OccluderInstance3D.new()
		hq_occ.name = "HQ_Hull_Occluder"
		hq_occ.occluder = hq_occ_res
		_hq_group.add_child(hq_occ)
		_hq_hull_occluder = hq_occ
		_build_hq_exterior_colliders()

	# 5-Floor Walkable HQ Interior (skip embedded F5 cockpit since UniversalWalkableBridge renders it cleanly -> -14.5k tris & -7 textures!)
	hq_interior = HqWalkableInterior.new()
	hq_interior.skip_embedded_cockpit = true
	add_child(hq_interior)

	# 2. Form Crawler (Single crisp articulated LOD0 with 13 film-accurate 5-Bay Clamshell pivots!)
	_crawler_group = Node3D.new(); _crawler_group.name = "Form_Crawler_Group"
	_exterior_root.add_child(_crawler_group)
	var cr_lod0 := GlbLoaderUtil.load_glb_scene(GLB_CRAWLER, true)
	if cr_lod0 != null:
		cr_lod0.name = "Form_Crawler_LOD0"
		_crawler_group.add_child(cr_lod0)
		_crwl_nose_canopy   = cr_lod0.find_child("CRWL_Pivot_NoseCanopy", true, false) as Node3D
		_crwl_bay01_lift    = cr_lod0.find_child("CRWL_Pivot_Bay01_Lift", true, false) as Node3D
		_crwl_bay01_ramp    = cr_lod0.find_child("CRWL_Pivot_Bay01_Ramp", true, false) as Node3D
		_crwl_front_wing_l  = cr_lod0.find_child("CRWL_Pivot_FrontWing_L", true, false) as Node3D
		_crwl_front_wing_r  = cr_lod0.find_child("CRWL_Pivot_FrontWing_R", true, false) as Node3D
		_crwl_front_ramp_l  = cr_lod0.find_child("CRWL_Pivot_FrontRamp_L", true, false) as Node3D
		_crwl_front_ramp_r  = cr_lod0.find_child("CRWL_Pivot_FrontRamp_R", true, false) as Node3D
		_crwl_rear_door_l   = cr_lod0.find_child("CRWL_Pivot_RearDoor_L", true, false) as Node3D
		_crwl_rear_door_r   = cr_lod0.find_child("CRWL_Pivot_RearDoor_R", true, false) as Node3D
		_crwl_rear_ramp_l   = cr_lod0.find_child("CRWL_Pivot_RearRamp_L", true, false) as Node3D
		_crwl_rear_ramp_r   = cr_lod0.find_child("CRWL_Pivot_RearRamp_R", true, false) as Node3D
		_crwl_green_turret_l = cr_lod0.find_child("CRWL_Pivot_GreenTurret_L", true, false) as Node3D
		_crwl_green_turret_r = cr_lod0.find_child("CRWL_Pivot_GreenTurret_R", true, false) as Node3D
		_crwl_green_turret_head_l = cr_lod0.find_child("CRWL_Pivot_GreenTurretHead_L", true, false) as Node3D
		_crwl_green_turret_head_r = cr_lod0.find_child("CRWL_Pivot_GreenTurretHead_R", true, false) as Node3D
		if _crwl_bay01_lift != null: _crwl_bay01_lift_y0 = _crwl_bay01_lift.position.y
		if _crwl_bay01_ramp != null: _crwl_bay01_ramp_z0 = _crwl_bay01_ramp.position.z
		var cr_piv_excl: Array[String] = [
			"CRWL_Pivot_NoseCanopy", "CRWL_Pivot_Bay01_Lift", "CRWL_Pivot_Bay01_Ramp",
			"CRWL_Pivot_FrontWing_L", "CRWL_Pivot_FrontWing_R", "CRWL_Pivot_FrontRamp_L", "CRWL_Pivot_FrontRamp_R",
			"CRWL_Pivot_RearDoor_L", "CRWL_Pivot_RearDoor_R", "CRWL_Pivot_RearRamp_L", "CRWL_Pivot_RearRamp_R",
			"CRWL_Pivot_GreenTurret_L", "CRWL_Pivot_GreenTurret_R",
			"CRWL_Pivot_GreenTurretHead_L", "CRWL_Pivot_GreenTurretHead_R",
		]
		# Static Crawler core -> 1 SHADOWS_ONLY draw call + minimal merged batches; major outer clamshells get 1-draw shadow proxies!
		# Small internal/ground-level ramps (`Bay01_Lift`, `FrontRamp_L/R`, `RearRamp_L/R`) stay shadowless & culled when sealed (-12 shadow_surfs)!
		GlbLoaderUtil.build_merged_shadow_proxy(cr_lod0, cr_piv_excl)
		for p_sh in [_crwl_nose_canopy, _crwl_front_wing_l, _crwl_front_wing_r, _crwl_rear_door_l, _crwl_rear_door_r, _crwl_green_turret_l, _crwl_green_turret_r, _crwl_bay01_ramp]:
			if p_sh != null:
				GlbLoaderUtil.build_merged_shadow_proxy(p_sh)
		for p_nosh in [_crwl_bay01_lift, _crwl_front_ramp_l, _crwl_front_ramp_r, _crwl_rear_ramp_l, _crwl_rear_ramp_r]:
			if p_nosh != null:
				for mi_ns in GlbLoaderUtil.find_all_meshes(p_nosh):
					mi_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Deepen Bay #02 crimson emitter using 1 hoisted shared material (enables Vulkan material batching!)
		var cm_bay2: StandardMaterial3D = null
		for mi_cr in GlbLoaderUtil.find_all_meshes(cr_lod0):
			if mi_cr.name.find("Bay02_Crimson") >= 0 or mi_cr.name.find("CrimsonGlow") >= 0:
				if cm_bay2 == null:
					cm_bay2 = StandardMaterial3D.new()
					cm_bay2.albedo_color = Color(0.28, 0.01, 0.01)
					cm_bay2.emission_enabled = true
					cm_bay2.emission = Color(1.0, 0.025, 0.01)
					cm_bay2.emission_energy_multiplier = 3.2
					cm_bay2.roughness = 0.45
				mi_cr.material_override = cm_bay2
		GlbLoaderUtil.merge_static_meshes_by_material(cr_lod0, PackedStringArray(cr_piv_excl))
		set_crawler_bays_open(0.0, 0.0, 0.0, 0.0, 0.0)
		# Crawler internal bay lights (Bay #01 warm under-canopy, Bay #05 white 6-lamp flood, Bay #02 deep blood-crimson VTOL alarm — strictly hidden when closed!)
		_crwl_bay_lights.clear()
		for bspec in [
			[Vector3(  0.0, 11.2, -26.0), Color(1.0, 0.92, 0.78), 30.0],
			[Vector3(-11.5,  9.2, -26.0), Color(0.95, 0.98, 1.0), 26.0],
			[Vector3(+12.4, 15.5, +21.5), Color(1.0, 0.03, 0.015), 34.0],
		]:
			var blt := OmniLight3D.new()
			blt.position = bspec[0]
			blt.light_color = bspec[1]
			blt.light_energy = 0.0
			blt.omni_range = float(bspec[2])
			blt.shadow_enabled = false
			blt.visible = false
			_crawler_group.add_child(blt)
			_crwl_bay_lights.append(blt)

	# 3. Form Robo — Optimized 23-Mesh Rigged LOD0 (removes duplicate 32-bone LOD1 skeleton CPU skinning & ~90MB VRAM!)
	_robo_group = Node3D.new(); _robo_group.name = "Form_Robo_Group"
	_exterior_root.add_child(_robo_group)
	var rb_lod0 := GlbLoaderUtil.load_glb_scene(GLB_ROBO, true)
	if rb_lod0 != null:
		rb_lod0.name = "Form_Robo_LOD0"
		_robo_group.add_child(rb_lod0)
		_robo_volc_core = rb_lod0.find_child("SM_Robo_Volcanic_Core_LOD0", true, false) as Node3D
		if _robo_volc_core != null:
			_robo_volc_core.visible = false
		# Pass 7 Hero Suit Proportion Polish: elevate DekaBase Robo head +1.35m proud above shoulder collar (`ref_suit_front.png`)!
		var rb_head := rb_lod0.find_child("SM_Robo_Robo_Head_LOD0", true, false) as Node3D
		if rb_head != null:
			rb_head.position.y += 1.35
		# NOTE: Keep single GPU-skinned MergedSkinnedRobo_0 casting shadows directly (a separate skinned shadow proxy duplicates 110k-vert compute skinning & Split-2 prims!).
		_robo_anim = GlbLoaderUtil.find_animation_player(rb_lod0)
		_robo_skel = GlbLoaderUtil.find_skeleton(rb_lod0)
		if _robo_skel != null:
			GlbLoaderUtil.merge_bone_attached_meshes_by_material(rb_lod0, _robo_skel, PackedStringArray(["SM_Robo_Volcanic_Core_LOD0"]))
			_b_waist = _robo_skel.find_bone("Bone_Waist")
			_b_neck = _robo_skel.find_bone("Bone_Neck")
			_b_head = _robo_skel.find_bone("Bone_Robo_Head")
			_b_muzzle_volc = _robo_skel.find_bone("Bone_Muzzle_Volcanic")
			_b_muzzle_eye = _robo_skel.find_bone("Bone_Muzzle_EyeLaser")
			_b_muzzle_knee_l = _robo_skel.find_bone("Bone_Muzzle_Knee_L")
			_b_muzzle_knee_r = _robo_skel.find_bone("Bone_Muzzle_Knee_R")
			_b_muzzle_hand_l = _robo_skel.find_bone("Bone_Muzzle_Hand_L")
			_b_muzzle_hand_r = _robo_skel.find_bone("Bone_Muzzle_Hand_R")
			_b_muzzle_sh_l = _robo_skel.find_bone("Bone_Muzzle_Shoulder_L")
			_b_muzzle_sh_r = _robo_skel.find_bone("Bone_Muzzle_Shoulder_R")
			_b_muzzle_catch_rope = _robo_skel.find_bone("Bone_Muzzle_CatchRope")
			_b_foot_l = _robo_skel.find_bone("Bone_Foot_L")
			_b_foot_r = _robo_skel.find_bone("Bone_Foot_R")
		if _robo_anim != null:
			for loop_clip in ["AN_DekaBase_Idle_Scan", "AN_DekaBase_Walk", "AN_DekaBase_Walk_Back", "AN_DekaBase_Sprint_Charge", "AN_DekaBase_Turn_L", "AN_DekaBase_Turn_R", "AN_DekaBase_Strafe_L", "AN_DekaBase_Strafe_R", "AN_DekaBase_Look_Sweep", "AN_DekaBase_Guard"]:
				var an := GlbLoaderUtil.resolve_anim_name(_robo_anim, loop_clip)
				if an != &"":
					GlbLoaderUtil.set_anim_loop(_robo_anim, an, true)
			_play_robo_anim("AN_DekaBase_Idle_Scan", 0.0)

	_build_mecha_police_lights()


func _mk_laser_shader_mat(core: Color, edge: Color, speed: float, energy: float, freq: float = 14.0, alpha_s: float = 0.94, sharpness: float = 3.0, braid: float = 0.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SH_LASER_BEAM
	sm.set_shader_parameter("core_color", core)
	sm.set_shader_parameter("edge_color", edge)
	sm.set_shader_parameter("scroll_speed", speed)
	sm.set_shader_parameter("energy", energy)
	sm.set_shader_parameter("stripe_freq", freq)
	sm.set_shader_parameter("alpha_scale", alpha_s)
	sm.set_shader_parameter("core_sharpness", sharpness)
	sm.set_shader_parameter("braid_mode", braid)
	return sm


func _clear_pending_combat_cues() -> void:
	_pending_mega_punch = false
	_pending_double_hammer = false
	_pending_finger_missile = false
	_pending_uppercut = false
	_pending_backhand = false
	_pending_stomp_quake = false
	_pending_power_roar = false
	_pending_shield_bash = false
	_pending_full_burst_missiles = false
	_pending_breach_kick = false
	_pending_headbutt = false
	_pending_catch_rope = false


func _abort_all_active_weapons_and_fx() -> void:
	var was_finisher := _volcanic_firing or _barrage_shots_left > 0
	_clear_pending_combat_cues()
	_volcanic_firing = false
	_volcanic_timer = 0.0
	_knee_laser_timer = 0.0
	_eye_laser_timer = 0.0
	_shoulder_laser_timer = 0.0
	_catch_rope_timer = 0.0
	_barrage_shots_left = 0
	_barrage_shot_timer = 0.0
	_knuckle_charge_t = 0.0
	_crawler_dorsal_beam_t = 0.0
	_crawler_flare_timer = 0.0
	_hit_stop_timer = 0.0
	_buffered_action = ""
	_buffered_timer = 0.0
	alert_active = (bridge != null and bridge.red_light_on)
	if _beam_core != null: _beam_core.visible = false
	if _beam_outer != null: _beam_outer.visible = false
	if _beam_charge_orb != null: _beam_charge_orb.visible = false
	if _beam_impact != null: _beam_impact.visible = false
	if _beam_impact_core != null: _beam_impact_core.visible = false
	if _beam_chest_light != null:
		_beam_chest_light.visible = false
		_beam_chest_light.light_energy = 0.0
	if _robo_volc_core != null: _robo_volc_core.visible = false
	for sr in _beam_shock_rings: sr.visible = false
	for fr in _beam_fan_rays: fr.visible = false
	for ki in _knee_beams.size():
		_knee_beams[ki].visible = false
		if ki < _knee_halos.size(): _knee_halos[ki].visible = false
		if ki < _knee_muzzles.size(): _knee_muzzles[ki].visible = false
		if ki < _knee_impacts.size(): _knee_impacts[ki].visible = false
	if _eye_beam != null: _eye_beam.visible = false
	if _eye_halo != null: _eye_halo.visible = false
	if _eye_muzzle != null: _eye_muzzle.visible = false
	if _eye_impact != null: _eye_impact.visible = false
	for si in _shoulder_beams.size():
		_shoulder_beams[si].visible = false
		if si < _shoulder_halos.size(): _shoulder_halos[si].visible = false
		if si < _shoulder_impacts.size(): _shoulder_impacts[si].visible = false
		if si < _shoulder_muzzles.size(): _shoulder_muzzles[si].visible = false
	if _catch_rope_beam != null: _catch_rope_beam.visible = false
	if _catch_rope_halo != null: _catch_rope_halo.visible = false
	if _catch_rope_muzzle != null: _catch_rope_muzzle.visible = false
	for cr in _catch_rope_rings: cr.visible = false
	for csp in _catch_rope_sparks: csp.visible = false
	for ko in _knuckle_charge_orbs: ko.visible = false
	for di in _crawler_dorsal_beams.size():
		_crawler_dorsal_beams[di].visible = false
		if di < _crawler_dorsal_halos.size(): _crawler_dorsal_halos[di].visible = false
		if di < _crawler_dorsal_rings.size(): _crawler_dorsal_rings[di].visible = false
	for tf in _crawler_turret_flares: tf.visible = false
	if bridge != null:
		bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.NORMAL)
		bridge.set_combat_focus_dark(false)
	if was_finisher:
		cinema_beat_triggered.emit(Color.BLACK, 0.0, 0.0, 0.0, 0.0, false)


func _deal_robo_melee_hit(range_m: float, cone_dot: float, base_dmg: float, atk_base: String, atk_counter: String, hit_y: float, push_dir: Vector3, boss_impulse: float, trooper_launch: float, stun_boss_s: float = 0.0, bounce_col: Color = Color(1.0, 0.72, 0.22), pull_inward: bool = false) -> Vector3:
	var fwd_flat := -global_transform.basis.z
	fwd_flat.y = 0.0
	if fwd_flat.length_squared() > 0.0001:
		fwd_flat = fwd_flat.normalized()
	else:
		fwd_flat = Vector3.FORWARD
	var cm := 1.0
	var consumed := false
	var primary_hit_p := global_position + fwd_flat * 30.0 + Vector3(0.0, hit_y, 0.0)
	var any_hit := false
	_refresh_combat_target_groups()
	for grp_arr in [_grp_dummies_cache, _grp_enemies_cache]:
		for node in grp_arr:
			if not is_instance_valid(node) or not (node is Node3D):
				continue
			if node.get("is_ko") == true or node.get("entity_enabled") == false:
				continue
			var n3 := node as Node3D
			var rel := n3.global_position - global_position
			var rel_flat := Vector3(rel.x, 0.0, rel.z)
			var dist := rel_flat.length()
			if dist > range_m:
				continue
			if cone_dot > -0.99 and dist > 32.0:
				var rdir_f := rel_flat / maxf(dist, 0.001)
				if rdir_f.dot(fwd_flat) < cone_dot:
					continue
			if not consumed:
				cm = _consume_counter_mult()
				consumed = true
			var is_giant := (node is TrainingDummy and (node as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
			var hit_p := n3.global_position + Vector3(0.0, hit_y if is_giant else 1.1, 0.0)
			var dir_eff := (global_position - n3.global_position) if pull_inward else push_dir
			dir_eff.y = 0.0
			dir_eff = dir_eff.normalized() if dir_eff.length_squared() > 0.001 else fwd_flat
			var dmg_eff := (base_dmg if is_giant else base_dmg * 0.45) * cm
			var lbl := atk_counter if cm > 1.01 else atk_base
			if node.has_method("apply_hit"):
				node.apply_hit(dmg_eff, hit_p, dir_eff, lbl)
			if is_giant:
				primary_hit_p = hit_p
				any_hit = true
				if boss_impulse != 0.0 and node.has_method("apply_giant_impulse"):
					node.apply_giant_impulse(dir_eff * boss_impulse)
				if stun_boss_s > 0.0 and node is TrainingDummy:
					var td := node as TrainingDummy
					if not td.is_ko and td.has_method("_enter_boss_state"):
						td._enter_boss_state(TrainingDummy.BossState.HIT_STAGGER, stun_boss_s)
			else:
				if not any_hit:
					primary_hit_p = hit_p
				any_hit = true
				if trooper_launch > 0.0 and node.has_method("apply_trample_launch"):
					var out_d := (rel_flat.normalized() if dist > 0.1 else fwd_flat)
					node.apply_trample_launch(out_d * trooper_launch + Vector3(0.0, trooper_launch * 0.48, 0.0))
	if any_hit:
		_trigger_fx_bounce_light(primary_hit_p, bounce_col, 24.0, 148.0, 0.36)
	return primary_hit_p


func _play_robo_anim(prefix: String, blend: float = 0.22, speed: float = 1.0, force_restart: bool = false) -> void:
	if _robo_anim == null:
		return
	var combat_need := (_combat_anim_timer > 0.0 or _volcanic_firing or _knockdown_timer > 0.0 or _stagger_timer > 0.0 or _catch_rope_timer > 0.0 or _knee_laser_timer > 0.0 or _shoulder_laser_timer > 0.0 or _eye_laser_timer > 0.0)
	var ext_vis := (_exterior_root == null or _exterior_root.visible)
	var can_anim := (_robo_group == null or _robo_group.visible) and (ext_vis or combat_need)
	if can_anim and not _robo_anim.active:
		_robo_anim.active = true
	var an: StringName = _robo_anim_cache.get(prefix, &"")
	if an == &"":
		an = GlbLoaderUtil.resolve_anim_name(_robo_anim, prefix)
		if an == &"":
			an = GlbLoaderUtil.resolve_anim_name(_robo_anim, "Pose_Robo")
		if an != &"":
			_robo_anim_cache[prefix] = an
	if an == &"":
		return
	if not force_restart and _cur_robo_anim == an and _robo_anim.is_playing():
		_robo_anim.speed_scale = speed
		return
	_cur_robo_anim = an
	_robo_anim_cues.clear()
	_prev_robo_anim_pos = -1.0
	_robo_anim.speed_scale = speed
	_robo_anim.play(an, blend)
	if force_restart:
		_robo_anim.seek(0.0, true)
	if _robo_anim_lod1 != null and ext_vis:
		var an1: StringName = _robo_anim_lod1_cache.get(prefix, &"")
		if an1 == &"":
			an1 = GlbLoaderUtil.resolve_anim_name(_robo_anim_lod1, prefix)
			if an1 != &"":
				_robo_anim_lod1_cache[prefix] = an1
		if an1 != &"":
			_robo_anim_lod1.speed_scale = speed
			_robo_anim_lod1.play(an1, blend)
			if force_restart:
				_robo_anim_lod1.seek(0.0, true)


func _robo_cue_once(cue_id: String, cur_t: float, at_s: float) -> bool:
	if cur_t >= at_s and not _robo_anim_cues.has(cue_id):
		_robo_anim_cues[cue_id] = true
		return true
	return false


func _robo_loop_crossed(prev_t: float, cur_t: float, at_s: float) -> bool:
	if prev_t < 0.0:
		return false
	if cur_t >= prev_t:
		return prev_t < at_s and cur_t >= at_s
	return prev_t < at_s or cur_t >= at_s


func _step_robo_anim_audio() -> void:
	if form != Form.ROBO or _robo_anim == null or _is_transforming:
		return
	var an := String(_cur_robo_anim)
	if an == "":
		return
	var t := _robo_anim.current_animation_position
	var prev_t := _prev_robo_anim_pos

	# 1) Locomotion Cycles — Frame-Locked to GLB Contact Keyframes (gated on grounded so mid-air skips footsteps while combat cues STILL execute!)
	var step_mom := clampf(0.84 + speed_kmh / 120.0, 0.86, 1.42)
	if not _is_airborne and an.begins_with("AN_DekaBase_Walk_Back"):
		if _robo_loop_crossed(prev_t, t, 0.72):
			if sfx:
				sfx.play_mecha_sfx("mecha_step", -0.5, 0.03, 0.80)
				sfx.play_mecha_sfx("transform_lock_clank", -9.5, 0.03, 0.76)
			_trigger_footstep_physics(1.0, 0.96 * step_mom, false, -2.0)
		if _robo_loop_crossed(prev_t, t, 1.48):
			if sfx:
				sfx.play_mecha_sfx("mecha_step", -0.5, 0.03, 0.84)
				sfx.play_mecha_sfx("transform_lock_clank", -9.5, 0.03, 0.78)
			_trigger_footstep_physics(-1.0, 0.96 * step_mom, false, -2.0)
	elif not _is_airborne and an.begins_with("AN_DekaBase_Walk"):
		# GLB measured: R-foot plant @ 0.40s, L-foot plant @ 1.20s!
		if _robo_loop_crossed(prev_t, t, 0.40):
			if sfx:
				sfx.play_mecha_sfx("mecha_step", 0.0, 0.03, 0.79)
				sfx.play_mecha_sfx("transform_lock_clank", -8.8, 0.03, 0.75)
			_trigger_footstep_physics(1.0, 1.12 * step_mom, false, -4.0)
		if _robo_loop_crossed(prev_t, t, 1.20):
			if sfx:
				sfx.play_mecha_sfx("mecha_step", 0.0, 0.03, 0.83)
				sfx.play_mecha_sfx("transform_lock_clank", -8.8, 0.03, 0.77)
			_trigger_footstep_physics(-1.0, 1.12 * step_mom, false, -4.0)
	elif not _is_airborne and an.begins_with("AN_DekaBase_Sprint_Charge"):
		if _robo_loop_crossed(prev_t, t, 0.28):
			if sfx:
				sfx.play_mecha_sfx("mecha_step", 0.8, 0.02, 0.73)
				sfx.play_mecha_sfx("transform_lock_clank", -7.5, 0.02, 0.72)
			_trigger_footstep_physics(1.0, 1.62, true, -5.0)
		if _robo_loop_crossed(prev_t, t, 0.88):
			if sfx:
				sfx.play_mecha_sfx("mecha_step", 0.8, 0.02, 0.77)
				sfx.play_mecha_sfx("transform_lock_clank", -7.5, 0.02, 0.74)
			_trigger_footstep_physics(-1.0, 1.62, true, -5.0)
	elif not _is_airborne and an.begins_with("AN_DekaBase_Strafe_"):
		if _robo_loop_crossed(prev_t, t, 0.60):
			if sfx: sfx.play_mecha_sfx("mecha_step", -1.2, 0.03, 0.83)
			_trigger_footstep_physics(-1.0 if an.ends_with("_L") else 1.0, 0.92, false, -2.0)
		if _robo_loop_crossed(prev_t, t, 1.08):
			if sfx: sfx.play_mecha_sfx("mecha_step", -1.4, 0.03, 0.87)
			_trigger_footstep_physics(1.0 if an.ends_with("_L") else -1.0, 0.86, false, -2.0)
	elif not _is_airborne and an.begins_with("AN_DekaBase_Turn_"):
		# GLB measured: pivot hydraulic @ 0.12s, Pelvis minY @ 0.60s, lower leg plant @ 0.98s!
		if _robo_loop_crossed(prev_t, t, 0.12):
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -4.2, 0.04, 0.80)
		if _robo_loop_crossed(prev_t, t, 0.60):
			if sfx: sfx.play_mecha_sfx("mecha_step", -1.8, 0.03, 0.82)
			_trigger_footstep_physics(-1.0, 0.84, false, 0.0)
		if _robo_loop_crossed(prev_t, t, 0.98):
			if sfx: sfx.play_mecha_sfx("mecha_step", -2.2, 0.03, 0.86)
			_trigger_footstep_physics(1.0, 0.78, false, 0.0)
	elif an.begins_with("AN_DekaBase_Look_Sweep"):
		if _robo_loop_crossed(prev_t, t, 1.00) or _robo_loop_crossed(prev_t, t, 2.15):
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -7.5, 0.04, 1.14)

	# 2) Combat & Physical Reaction One-Shot Cues — Exact GLB Bone Apex Synchronization!
	elif an.begins_with("AN_DekaBase_MegaPunch"):
		if _robo_cue_once("mega_punch_impact", t, 0.45):
			shake_strength = maxf(shake_strength, 0.68)
			if sfx: sfx.play_mecha_sfx("mecha_punch", 0.2, 0.03)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(-0.22, -0.18, 0.36), Vector3(6.5, -3.2, -9.5), false, 0.0)
			if _pending_mega_punch:
				_pending_mega_punch = false
				var hit_p := _deal_robo_melee_hit(98.0, 0.35, 420.0, "ANUBICIUM MEGA PUNCH!", "ANUBICIUM COUNTER MEGA PUNCH!!", 42.0, -global_transform.basis.z, 19.0, 20.0, 0.0, Color(1.0, 0.82, 0.24))
				_spawn_shockwave_ring(hit_p, Color(1.0, 0.86, 0.24))
				_spawn_toei_pyro_explosion(hit_p, 1.05, true)
	elif an.begins_with("AN_DekaBase_Double_Hammer"):
		if _robo_cue_once("double_hammer_slam", t, 0.72):
			shake_strength = maxf(shake_strength, 0.96)
			if sfx:
				sfx.play_mecha_sfx("mecha_punch", 0.5, 0.02, 0.85)
				sfx.play_mecha_sfx("explosion_giant", -1.5, 0.03)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.68, 0.28), Vector3(-16.0, 0.0, 5.5), false, 0.0)
			if _pending_double_hammer:
				_pending_double_hammer = false
				var impact_p := global_position - global_transform.basis.z * 26.0 + Vector3(0.0, 0.9, 0.0)
				_spawn_ground_shockwave(impact_p, Color(1.0, 0.78, 0.22), 3.4)
				_spawn_asphalt_scuff(impact_p, 1.55, false)
				_spawn_dust_debris_cluster(impact_p, 18, 16, true, 1.85)
				_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(-16.0, 28.0, -4.0), -global_transform.basis.x, 8)
				_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3( 16.0, 28.0, -4.0),  global_transform.basis.x, 8)
				var dh_hit := _deal_robo_melee_hit(108.0, 0.25, 640.0, "ANUBICIUM DOUBLE HAMMER!!", "COUNTER DOUBLE HAMMER!!", 38.0, -global_transform.basis.z, 28.0, 26.0, 1.15, Color(1.0, 0.68, 0.18))
				_spawn_toei_pyro_explosion(dh_hit, 1.25, true)
				_trigger_fx_bounce_light(impact_p + Vector3(0.0, 6.0, 0.0), Color(1.0, 0.74, 0.22), 24.0, 155.0, 0.44)
	elif an.begins_with("AN_DekaBase_KneeLaser"):
		if _robo_cue_once("knee_laser_fire", t, 0.22):
			shake_strength = maxf(shake_strength, 0.48)
			if sfx: sfx.play_mecha_sfx("mecha_knee_laser", -0.8, 0.02)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.20, 0.34), Vector3(8.0, 0.0, 0.0), false, 0.0)
		if _robo_cue_once("knee_laser_vent", t, 1.26):
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -6.5, 0.04, 1.08)
	elif an.begins_with("AN_DekaBase_Shoulder_Cannon"):
		if _robo_cue_once("shoulder_cannon_fire", t, 0.08):
			shake_strength = maxf(shake_strength, 0.56)
			if sfx:
				sfx.play_mecha_sfx("mecha_cannon", -1.0, 0.03)
				sfx.play_mecha_sfx("mecha_knee_laser", -2.0, 0.02, 0.92)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.24, 0.44), Vector3(11.0, 0.0, 0.0), false, 0.0)
		if _robo_cue_once("shoulder_cannon_vent", t, 1.32):
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -6.5, 0.04)
	elif an.begins_with("AN_DekaBase_FingerMissile"):
		if _robo_cue_once("finger_missile_launch", t, 0.28):
			shake_strength = maxf(shake_strength, 0.45)
			if sfx: sfx.play_mecha_sfx("mecha_missile", -1.0, 0.02)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.14, 0.24), Vector3(5.2, 0.0, 0.0), false, 0.0)
			if _pending_finger_missile:
				_pending_finger_missile = false
				_launch_homing_salvo(10, 85.0 * _consume_counter_mult(), "FINGER MISSILE BARRAGE!", 64.0, 24.0)
		if _robo_cue_once("finger_missile_retract", t, 1.15):
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -6.0, 0.04, 0.94)
	elif an.begins_with("AN_DekaBase_Landing_Heavy"):
		if _robo_cue_once("landing_standup", t, 0.68):
			if sfx:
				sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.03, 0.94)
				sfx.play_mecha_sfx("mecha_steam_vent", -4.5, 0.04)
	elif an.begins_with("AN_DekaBase_Knockdown_Back"):
		if _robo_cue_once("knockdown_pushup", t, 1.92):
			shake_strength = maxf(shake_strength, 0.35)
			if sfx:
				sfx.play_mecha_sfx("mecha_hydraulic", -1.5, 0.03, 0.84)
				sfx.play_mecha_sfx("mecha_steam_vent", -3.0, 0.04, 0.92)
		if _robo_cue_once("knockdown_standplant", t, 2.55):
			shake_strength = maxf(shake_strength, 0.42)
			if sfx:
				sfx.play_mecha_sfx("mecha_step", -0.5, 0.02, 0.88)
				sfx.play_mecha_sfx("transform_lock_clank", -3.5, 0.02)
			_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(0.84, 0.80, 0.72), 3.6)
	elif an.begins_with("AN_DekaBase_Hit_Stagger_Back"):
		if _robo_cue_once("stagger_brace", t, 1.02):
			if sfx: sfx.play_mecha_sfx("mecha_step", -4.5, 0.03, 0.96)
	elif an.begins_with("AN_DekaBase_Hero_Salute"):
		if _robo_cue_once("salute_lock", t, 0.55):
			if sfx: sfx.play_mecha_sfx("transform_lock_clank", -6.5, 0.02, 1.22)
		if _robo_cue_once("salute_lower", t, 2.05):
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -5.5, 0.03, 0.96)
	elif an.begins_with("AN_DekaBase_Crouch_Inspect"):
		if _robo_cue_once("crouch_lock", t, 0.65):
			if sfx:
				sfx.play_mecha_sfx("transform_lock_clank", -5.5, 0.02, 0.92)
				sfx.play_mecha_sfx("mecha_step", -6.5, 0.03, 0.92)
	elif an.begins_with("AN_DekaBase_LookUp_LeanBack"):
		if _robo_cue_once("lookup_recover", t, 1.58):
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -5.5, 0.03, 0.96)
	elif an.begins_with("AN_DekaBase_Uppercut_Sky"):
		if _robo_cue_once("uppercut_impact", t, 0.52):
			shake_strength = maxf(shake_strength, 0.78)
			if sfx: sfx.play_mecha_sfx("mecha_punch", 0.4, 0.02, 1.06)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.18, 0.30, 0.22), Vector3(12.0, 2.5, 8.5), false, 0.0)
			if _pending_uppercut:
				_pending_uppercut = false
				var up_p := global_position + global_transform.basis * Vector3(14.0, 1.1, -10.0)
				_spawn_ground_shockwave(up_p, Color(0.24, 0.94, 1.0), 4.6, 1.4)
				var uc_hit := _deal_robo_melee_hit(98.0, 0.35, 540.0, "ANUBICIUM SKY UPPERCUT!!", "COUNTER SKY UPPERCUT!!", 52.0, (-global_transform.basis.z + Vector3.UP * 0.6).normalized(), 22.0, 24.0, 0.90, Color(0.32, 0.94, 1.0))
				_spawn_shockwave_ring(uc_hit, Color(0.34, 0.94, 1.0))
				_spawn_toei_pyro_explosion(uc_hit, 1.05, true)
	elif an.begins_with("AN_DekaBase_Backhand_Sweep"):
		if _robo_cue_once("backhand_impact", t, 0.50):
			shake_strength = maxf(shake_strength, 0.68)
			if sfx: sfx.play_mecha_sfx("mecha_punch", 0.0, 0.03, 0.92)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.30, -0.12, 0.20), Vector3(4.5, 4.0, 11.0), false, 0.0)
			if _pending_backhand:
				_pending_backhand = false
				var bh_hit := _deal_robo_melee_hit(100.0, 0.10, 460.0, "ANUBICIUM BACKHAND SWEEP!!", "COUNTER BACKHAND SWEEP!!", 44.0, global_transform.basis.x, 20.0, 22.0, 0.0, Color(1.0, 0.80, 0.24))
				_spawn_shockwave_ring(bh_hit, Color(1.0, 0.82, 0.24))
				_spawn_toei_pyro_explosion(bh_hit, 0.95, true)
	elif an.begins_with("AN_DekaBase_Heavy_Stomp_Quake"):
		if _robo_cue_once("stomp_quake_impact", t, 0.92):
			shake_strength = maxf(shake_strength, 1.25)
			if sfx:
				sfx.play_mecha_sfx("explosion_giant", 0.6, 0.02, 0.78)
				sfx.play_mecha_sfx("mecha_step", 1.5, 0.02, 0.80)
			if _pending_stomp_quake:
				_pending_stomp_quake = false
				var stomp_p := global_position + global_transform.basis * Vector3(14.0, 1.0, -14.0)
				_spawn_ground_shockwave(stomp_p, Color(1.0, 0.62, 0.16), 6.8)
				_spawn_ground_shockwave(stomp_p + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.92, 0.42), 4.2)
				_trigger_footstep_physics(1.0, 2.2, true, -14.0)
				_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(15.0, 24.0, -6.0), global_transform.basis.x, 8)
				_trigger_fx_bounce_light(stomp_p + Vector3(0.0, 8.0, 0.0), Color(1.0, 0.66, 0.18), 26.0, 165.0, 0.46)
				_deal_robo_melee_hit(128.0, -1.0, 520.0, "SEISMIC STOMP QUAKE!!", "COUNTER SEISMIC STOMP!!", 14.0, -global_transform.basis.z, 26.0, 26.0, 1.30, Color(1.0, 0.68, 0.20))
	elif an.begins_with("AN_DekaBase_Power_Roar"):
		if _robo_cue_once("power_roar_apex", t, 0.78):
			shake_strength = maxf(shake_strength, 0.85)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.32, 0.25), Vector3(9.5, 0.0, 0.0), false, 0.0)
			if sfx:
				sfx.play_mecha_sfx("mecha_steam_vent", -0.5, 0.03)
				sfx.play_mecha_sfx("mecha_turbine_shift", -1.5, 0.02)
			if _pending_power_roar:
				_pending_power_roar = false
				_spawn_ground_shockwave(global_position + Vector3(0.0, 1.4, 0.0), Color(0.24, 0.92, 1.0), 6.4)
				_spawn_ground_shockwave(global_position + Vector3(0.0, 2.0, 0.0), Color(1.0, 0.84, 0.24), 4.6)
				_trigger_fx_bounce_light(global_position + Vector3(0.0, 48.0, -10.0), Color(0.26, 0.94, 1.0), 26.0, 165.0, 0.55)
				_deal_robo_melee_hit(92.0, -1.0, 160.0, "ANUBICIUM OVERDRIVE SHOCK!!", "ANUBICIUM OVERDRIVE SHOCK!!", 36.0, -global_transform.basis.z, 16.0, 18.0, 0.60, Color(0.24, 0.94, 1.0))
	elif an.begins_with("AN_DekaBase_Full_Burst_AllOut"):
		if _robo_cue_once("full_burst_salvo", t, 0.55):
			shake_strength = maxf(shake_strength, 0.92)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.45, 0.65), Vector3(16.0, 0.0, 0.0), false, 0.0)
			if sfx:
				sfx.play_mecha_sfx("mecha_knee_laser", -1.0, 0.02)
				sfx.play_mecha_sfx("mecha_cannon", -1.2, 0.03)
			if _pending_full_burst_missiles:
				_pending_full_burst_missiles = false
				if sfx: sfx.play_mecha_sfx("mecha_missile", -1.0, 0.02)
				_launch_homing_salvo(10, 115.0 * _beam_counter_mult, "FULL BURST FINGER MISSILE!", 54.0, 28.0)
	elif an.begins_with("AN_DekaBase_Shield_Bash"):
		if _robo_cue_once("shield_bash_impact", t, 0.48):
			shake_strength = maxf(shake_strength, 0.75)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(-0.24, -0.16, 0.40), Vector3(8.5, 0.0, -10.5), false, 0.0)
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", 0.2, 0.03)
				sfx.play_mecha_sfx("mecha_punch", -2.5, 0.03, 0.90)
			if _pending_shield_bash:
				_pending_shield_bash = false
				var sb_hit := _deal_robo_melee_hit(96.0, 0.35, 440.0, "ANUBICIUM SHIELD BASH!!", "COUNTER SHIELD BASH!!", 44.0, -global_transform.basis.z, 24.0, 22.0, 1.10, Color(0.32, 0.92, 1.0))
				_spawn_shockwave_ring(sb_hit, Color(0.32, 0.92, 1.0))
				_spawn_toei_pyro_explosion(sb_hit, 0.95, true)
	elif an.begins_with("AN_DekaBase_Knee_Drop_Brace"):
		if _robo_cue_once("knee_drop_plant", t, 0.48):
			shake_strength = maxf(shake_strength, 0.35)
			if sfx:
				sfx.play_mecha_sfx("mecha_step", -2.5, 0.03, 0.90)
				sfx.play_mecha_sfx("transform_lock_clank", -3.5, 0.02)
			_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(0.84, 0.80, 0.72), 3.4)
		if _robo_cue_once("knee_drop_rise", t, 1.48):
			if sfx:
				sfx.play_mecha_sfx("mecha_hydraulic", -4.5, 0.03, 0.96)
				sfx.play_mecha_sfx("mecha_steam_vent", -5.5, 0.04)
	elif an.begins_with("AN_DekaBase_Emergency_RollCall"):
		if _robo_cue_once("rollcall_lock", t, 1.10):
			if sfx:
				sfx.play_mecha_sfx("transform_lock_clank", -3.0, 0.02, 1.08)
				sfx.play_mecha_sfx("mecha_steam_vent", -4.0, 0.03)
		if _robo_cue_once("rollcall_recover", t, 2.18):
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -5.0, 0.03, 0.96)
	elif an.begins_with("AN_DekaBase_Brake_Skid_Stop"):
		if _robo_cue_once("brake_skid_dig", t, 0.24):
			shake_strength = maxf(shake_strength, 0.56)
			if sfx:
				sfx.play_mecha_sfx("mecha_steam_vent", -2.5, 0.03, 0.90)
				sfx.play_mecha_sfx("mecha_step", -1.0, 0.02, 0.86)
			_trigger_footstep_physics(-1.0, 1.35, true, -7.0)
			_trigger_footstep_physics( 1.0, 1.35, true, -7.0)
			_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(-16.0, 26.0, -4.0), -global_transform.basis.x, 7)
			_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3( 16.0, 26.0, -4.0),  global_transform.basis.x, 7)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.42, -0.52), Vector3(-24.0, 0.0, 0.0), false, 0.0)
	elif an.begins_with("AN_DekaBase_Knockdown_Side"):
		if _robo_cue_once("kd_side_slam", t, 1.08):
			shake_strength = maxf(shake_strength, 1.45)
			if sfx:
				sfx.play_mecha_sfx("explosion_giant", 0.5, 0.02, 0.84)
				sfx.play_mecha_sfx("transform_lock_clank", 0.0, 0.02, 0.82)
			var side_w := global_position + global_transform.basis * Vector3(22.0, 0.9, 14.0)
			_spawn_ground_shockwave(side_w, Color(0.96, 0.72, 0.36), 5.6)
			_spawn_ground_shockwave(side_w + global_transform.basis * Vector3(10.0, 0.2, 6.0), Color(0.82, 0.78, 0.72), 4.2)
			_spawn_dust_debris_cluster(side_w, 18, 16, true, 1.8)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.65, -0.85, 0.35), Vector3(-16.0, 0.0, -36.0), true, 0.45)
		if _robo_cue_once("kd_side_rise", t, 2.30):
			shake_strength = maxf(shake_strength, 0.40)
			if sfx:
				sfx.play_mecha_sfx("mecha_hydraulic", -1.5, 0.03, 0.86)
				sfx.play_mecha_sfx("mecha_step", -1.0, 0.02, 0.90)
			_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(0.84, 0.80, 0.72), 3.6)
	elif an.begins_with("AN_DekaBase_Guard_Impact"):
		if _robo_cue_once("guard_impact_lock", t, 0.18):
			shake_strength = maxf(shake_strength, 0.58)
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", 0.0, 0.02)
				sfx.play_mecha_sfx("mecha_steam_vent", -3.0, 0.04)
			_spawn_ground_shockwave(global_position + Vector3(0.0, 0.85, 0.0), Color(1.0, 0.86, 0.32), 4.0)
	elif an.begins_with("AN_DekaBase_Low_Sweep_Kick"):
		if _robo_cue_once("breach_kick_hit", t, 0.70):
			shake_strength = maxf(shake_strength, 0.86)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(-0.20, -0.32, 0.42), Vector3(10.5, -2.5, -11.0), false, 0.0)
			if sfx:
				sfx.play_mecha_sfx("mecha_punch", 0.5, 0.02, 0.82)
				sfx.play_mecha_sfx("mecha_step", 0.0, 0.02, 0.85)
			if _pending_breach_kick:
				_pending_breach_kick = false
				var kick_p := global_position - global_transform.basis.z * 26.0 + Vector3(0.0, 22.0, 0.0)
				_spawn_kick_mach_cone(kick_p, -global_transform.basis.z)
				_spawn_ground_shockwave(global_position - global_transform.basis.z * 20.0 + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.74, 0.24), 2.8)
				_spawn_dust_debris_cluster(global_position - global_transform.basis.z * 20.0 + Vector3(0.0, 0.9, 0.0), 12, 10, true, 1.35, -global_transform.basis.z)
				var bk_hit := _deal_robo_melee_hit(108.0, 0.30, 520.0, "ANUBICIUM BREACHING KICK!!", "COUNTER BREACHING KICK!!", 26.0, -global_transform.basis.z, 26.0, 24.0, 1.00, Color(1.0, 0.74, 0.24))
				_spawn_toei_pyro_explosion(bk_hit, 1.08, true)
	elif an.begins_with("AN_DekaBase_Head_Butt_Ram"):
		if _robo_cue_once("headbutt_hit", t, 0.66):
			shake_strength = maxf(shake_strength, 0.90)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.28, -0.52), Vector3(-14.5, 0.0, 0.0), false, 0.0)
			if sfx:
				sfx.play_mecha_sfx("mecha_armor_hit", 0.5, 0.02, 0.86)
				sfx.play_mecha_sfx("mecha_punch", 0.0, 0.02, 0.94)
			if _pending_headbutt:
				_pending_headbutt = false
				var hb_p := global_position - global_transform.basis.z * 26.0 + Vector3(0.0, 68.0, 0.0)
				_spawn_shockwave_ring(hb_p, Color(0.28, 0.94, 1.0))
				var hb_hit := _deal_robo_melee_hit(94.0, 0.40, 480.0, "ANUBIAN ARMORED HEADBUTT!!", "COUNTER ARMORED HEADBUTT!!", 56.0, -global_transform.basis.z, 22.0, 20.0, 1.40, Color(0.30, 0.94, 1.0))
				_spawn_toei_pyro_explosion(hb_hit, 1.02, true)
	elif an.begins_with("AN_DekaBase_Catch_Rope_Throw"):
		if _robo_cue_once("catch_rope_launch", t, 0.58):
			shake_strength = maxf(shake_strength, 0.36)
			if sfx:
				sfx.play_mecha_sfx("mecha_hydraulic", -1.5, 0.02, 1.18)
				sfx.play_mecha_sfx("transform_lock_clank", -2.5, 0.02, 1.24)
			if _pending_catch_rope:
				_pending_catch_rope = false
				var cr_hit := _deal_robo_melee_hit(185.0, 0.30, 380.0, "S.P.D. CATCH-ROPE ARREST!!", "COUNTER CATCH-ROPE ARREST!!", 42.0, -global_transform.basis.z, 26.0, 0.0, 2.20, Color(0.22, 0.96, 1.0), true)
				_spawn_shockwave_ring(cr_hit, Color(0.22, 0.96, 1.0))
				_spawn_electric_arcs_on_hull(cr_hit, 6, 16.0, 0.72, true)
		if _robo_cue_once("catch_rope_pull", t, 1.06):
			shake_strength = maxf(shake_strength, 0.45)
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -3.0, 0.04, 0.95)
			_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(0.24, 0.92, 1.0), 4.2)
			_trigger_fx_bounce_light(global_position + Vector3(0.0, 42.0, -18.0), Color(0.22, 0.94, 1.0), 18.0, 130.0, 0.34)
	elif an.begins_with("AN_DekaBase_Battle_Ready_Intro"):
		if _robo_cue_once("battle_ready_lock", t, 0.85):
			shake_strength = maxf(shake_strength, 0.38)
			if sfx:
				sfx.play_mecha_sfx("transform_lock_clank", -2.5, 0.02, 1.12)
				sfx.play_mecha_sfx("mecha_steam_vent", -3.5, 0.03)
			_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(1.0, 0.84, 0.24), 3.8)

	_prev_robo_anim_pos = t


func _get_bone_world_pos(bone_idx: int, fallback_local: Vector3) -> Vector3:
	if _robo_skel != null and bone_idx >= 0:
		return _robo_skel.global_transform * _robo_skel.get_bone_global_pose(bone_idx).origin
	return global_position + global_transform.basis * fallback_local


func _get_bone_world_dir(bone_idx: int, fallback_world_dir: Vector3) -> Vector3:
	if _robo_skel != null and bone_idx >= 0:
		var d: Vector3 = (_robo_skel.global_transform.basis * _robo_skel.get_bone_global_pose(bone_idx).basis.y)
		if d.length_squared() > 0.0001:
			return d.normalized()
	return fallback_world_dir.normalized()


func _build_combat_vfx() -> void:
	# 1. Robo [R] VOLCANIC BUSTER 60M-HP — Aperture-Matched 2004 Toei Blazing Solar Gold-Orange Optical Hyper-Beam!
	var m_core := _mk_laser_shader_mat(Color(1.0, 0.98, 0.76), Color(1.0, 0.54, 0.04), 17.0, 5.4, 22.0, 0.98, 4.2, 0.0)
	var m_out := _mk_laser_shader_mat(Color(1.0, 0.60, 0.05), Color(0.98, 0.14, 0.01), 13.0, 3.6, 15.0, 0.78, 1.9, 0.0)
	var m_orb := ShaderMaterial.new(); m_orb.shader = SH_SPARK
	m_orb.set_shader_parameter("core_color", Color(1.0, 0.98, 0.80, 1.0))
	m_orb.set_shader_parameter("tail_color", Color(1.0, 0.42, 0.02, 1.0))
	m_orb.set_shader_parameter("hdr_energy", 11.5)
	m_orb.set_shader_parameter("radial_fresnel", 2.6)
	m_orb.set_shader_parameter("fade_alpha", 1.0)
	var m_imp_core := ShaderMaterial.new(); m_imp_core.shader = SH_SPARK
	m_imp_core.set_shader_parameter("core_color", Color(1.0, 0.98, 0.84, 1.0))
	m_imp_core.set_shader_parameter("tail_color", Color(1.0, 0.36, 0.02, 1.0))
	m_imp_core.set_shader_parameter("hdr_energy", 13.0)
	m_imp_core.set_shader_parameter("radial_fresnel", 2.2)
	m_imp_core.set_shader_parameter("fade_alpha", 1.0)
	var m_imp_pyro := ShaderMaterial.new(); m_imp_pyro.shader = SH_DUST_CLOUD
	m_imp_pyro.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	m_imp_pyro.set_shader_parameter("top_color", Color(0.24, 0.20, 0.18, 0.92))
	m_imp_pyro.set_shader_parameter("shadow_color", Color(0.06, 0.05, 0.05, 0.95))
	m_imp_pyro.set_shader_parameter("ember_color", Color(1.0, 0.44, 0.06, 1.0))
	m_imp_pyro.set_shader_parameter("ember_strength", 2.4)
	m_imp_pyro.set_shader_parameter("soft_depth_m", 4.0)
	m_imp_pyro.set_shader_parameter("fade_alpha", 1.0)
	m_imp_pyro.set_shader_parameter("noise_scale", 0.13)
	m_imp_pyro.set_shader_parameter("billow_speed", 1.65)
	m_imp_pyro.set_shader_parameter("seed_offset", 3.1)

	# Aperture-matched radii: tight at chest cannon lip (R=1.55 / 3.10m inside 3.85m cannon), dramatic expansion downrange!
	var c1 := CylinderMesh.new(); c1.top_radius = 1.55; c1.bottom_radius = 2.65; c1.height = 1.0; c1.radial_segments = 24
	_beam_core = MeshInstance3D.new(); _beam_core.mesh = c1
	_beam_core.material_override = m_core; _beam_core.visible = false; _beam_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_core)

	var c2 := CylinderMesh.new(); c2.top_radius = 3.10; c2.bottom_radius = 5.65; c2.height = 1.0; c2.radial_segments = 24
	_beam_outer = MeshInstance3D.new(); _beam_outer.mesh = c2
	_beam_outer.material_override = m_out; _beam_outer.visible = false; _beam_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_outer)

	var orb_m := SphereMesh.new(); orb_m.radius = 2.85; orb_m.height = 5.70; orb_m.radial_segments = 24; orb_m.rings = 12
	_beam_charge_orb = MeshInstance3D.new(); _beam_charge_orb.mesh = orb_m
	_beam_charge_orb.material_override = m_orb; _beam_charge_orb.visible = false; _beam_charge_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_charge_orb)

	var imp_s := SphereMesh.new(); imp_s.radius = 22.0; imp_s.height = 44.0; imp_s.radial_segments = 18; imp_s.rings = 12
	_beam_impact = MeshInstance3D.new(); _beam_impact.mesh = imp_s
	_beam_impact.material_override = m_imp_pyro; _beam_impact.visible = false; _beam_impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_impact)

	var imp_c := SphereMesh.new(); imp_c.radius = 10.2; imp_c.height = 20.4; imp_c.radial_segments = 20; imp_c.rings = 10
	_beam_impact_core = MeshInstance3D.new(); _beam_impact_core.mesh = imp_c
	_beam_impact_core.material_override = m_imp_core; _beam_impact_core.visible = false; _beam_impact_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_impact_core)

	_beam_chest_light = OmniLight3D.new()
	_beam_chest_light.light_color = Color(1.0, 0.68, 0.16)
	_beam_chest_light.light_energy = 0.0
	_beam_chest_light.omni_range = 155.0
	_beam_chest_light.shadow_enabled = false
	_beam_chest_light.visible = false
	add_child(_beam_chest_light)

	# 5 Razor-Sharp HDR Tokusatsu Sonic Plasma Rings streaming along Volcanic Buster barrel (alternating Vivid Electric Cyan + Solar Gold!)
	var r_mesh := TorusMesh.new(); r_mesh.inner_radius = 3.45; r_mesh.outer_radius = 3.92; r_mesh.rings = 28; r_mesh.ring_segments = 12
	var r_mat_cyan := ShaderMaterial.new(); r_mat_cyan.shader = SH_SPARK
	r_mat_cyan.set_shader_parameter("core_color", Color(0.06, 0.90, 1.0, 1.0))
	r_mat_cyan.set_shader_parameter("tail_color", Color(0.01, 0.56, 1.0, 1.0))
	r_mat_cyan.set_shader_parameter("hdr_energy", 4.6)
	r_mat_cyan.set_shader_parameter("radial_fresnel", 1.3)
	r_mat_cyan.set_shader_parameter("fade_alpha", 0.86)
	var r_mat_gold := ShaderMaterial.new(); r_mat_gold.shader = SH_SPARK
	r_mat_gold.set_shader_parameter("core_color", Color(1.0, 0.96, 0.68, 1.0))
	r_mat_gold.set_shader_parameter("tail_color", Color(1.0, 0.38, 0.02, 1.0))
	r_mat_gold.set_shader_parameter("hdr_energy", 8.0)
	r_mat_gold.set_shader_parameter("radial_fresnel", 1.3)
	r_mat_gold.set_shader_parameter("fade_alpha", 0.85)
	for ri in 5:
		var sr := MeshInstance3D.new(); sr.mesh = r_mesh
		sr.material_override = r_mat_cyan if (ri % 2 == 0) else r_mat_gold
		sr.visible = false; sr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sr.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(sr)
		_beam_shock_rings.append(sr)

	# 1b. Robo [F] Twin Knee Brace Emerald Lasers (SH_SPARK Optical Muzzle Glints + SH_DUST_CLOUD Napalm Impact Pyro — 0 blunt balls!)
	var m_knee_core := _mk_laser_shader_mat(Color(0.96, 1.0, 0.96), Color(0.10, 1.0, 0.48), 18.0, 4.8, 22.0, 0.98, 3.6, 0.0)
	var m_knee_halo := _mk_laser_shader_mat(Color(0.42, 1.0, 0.68), Color(0.02, 0.88, 0.34), 14.0, 2.4, 14.0, 0.48, 1.8, 0.0)
	var m_kmuz := ShaderMaterial.new(); m_kmuz.shader = SH_SPARK
	m_kmuz.set_shader_parameter("core_color", Color(0.96, 1.0, 0.96, 1.0))
	m_kmuz.set_shader_parameter("tail_color", Color(0.08, 1.0, 0.46, 1.0))
	m_kmuz.set_shader_parameter("hdr_energy", 11.5); m_kmuz.set_shader_parameter("radial_fresnel", 2.4); m_kmuz.set_shader_parameter("fade_alpha", 1.0)
	var m_kimp := ShaderMaterial.new(); m_kimp.shader = SH_DUST_CLOUD
	m_kimp.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	m_kimp.set_shader_parameter("top_color", Color(0.24, 0.28, 0.25, 0.94))
	m_kimp.set_shader_parameter("shadow_color", Color(0.04, 0.05, 0.05, 0.96))
	m_kimp.set_shader_parameter("ember_color", Color(0.26, 1.0, 0.56, 1.0))
	m_kimp.set_shader_parameter("ember_strength", 3.4); m_kimp.set_shader_parameter("soft_depth_m", 2.4); m_kimp.set_shader_parameter("noise_scale", 0.64); m_kimp.set_shader_parameter("billow_speed", 2.4)
	var kc := CylinderMesh.new(); kc.top_radius = 0.95; kc.bottom_radius = 1.25; kc.height = 1.0; kc.radial_segments = 16
	var kh := CylinderMesh.new(); kh.top_radius = 1.85; kh.bottom_radius = 2.35; kh.height = 1.0; kh.radial_segments = 16
	var ks := SphereMesh.new(); ks.radius = 6.8; ks.height = 13.6; ks.radial_segments = 16; ks.rings = 8
	var ks_sub := SphereMesh.new(); ks_sub.radius = 5.2; ks_sub.height = 10.4; ks_sub.radial_segments = 14; ks_sub.rings = 8
	var k_fl_m := BoxMesh.new(); k_fl_m.size = Vector3(22.0, 1.1, 1.1)
	var km := SphereMesh.new(); km.radius = 2.8; km.height = 5.6; km.radial_segments = 16; km.rings = 8
	for _ki in 2:
		var kb := MeshInstance3D.new(); kb.mesh = kc
		kb.material_override = m_knee_core; kb.visible = false; kb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(kb); _knee_beams.append(kb)
		var khm := MeshInstance3D.new(); khm.mesh = kh
		khm.material_override = m_knee_halo; khm.visible = false; khm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(khm); _knee_halos.append(khm)
		var kmu := MeshInstance3D.new(); kmu.mesh = km
		kmu.material_override = m_kmuz; kmu.visible = false; kmu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(kmu); _knee_muzzles.append(kmu)
		var ki_sp := MeshInstance3D.new(); ki_sp.mesh = ks
		ki_sp.material_override = m_kimp; ki_sp.visible = false; ki_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for po in [Vector3(-4.2, 4.6, 2.2), Vector3(4.6, 3.2, -2.0), Vector3(0.8, -3.6, 3.5)]:
			var puff := MeshInstance3D.new(); puff.mesh = ks_sub; puff.position = po; puff.material_override = m_kimp
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ki_sp.add_child(puff)
		for fa in [0.0, 62.0]:
			var fl_k := MeshInstance3D.new(); fl_k.mesh = k_fl_m; fl_k.rotation_degrees = Vector3(0.0, 0.0, fa); fl_k.material_override = m_kmuz
			fl_k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ki_sp.add_child(fl_k)
		add_child(ki_sp); _knee_impacts.append(ki_sp)

	# 1c. Robo [T] Head Visor Ruby Scanning Precision Laser (Bold 35mm Anamorphic Horizontal Eye-Glint + Soot-Rimmed Pyro Cluster!)
	var m_eye := _mk_laser_shader_mat(Color(1.0, 0.94, 0.90), Color(1.0, 0.05, 0.08), 22.0, 5.4, 26.0, 0.98, 3.2, 0.0)
	var m_eye_halo := _mk_laser_shader_mat(Color(1.0, 0.24, 0.16), Color(0.96, 0.02, 0.04), 16.0, 2.8, 16.0, 0.58, 1.8, 0.0)
	var ec := CylinderMesh.new(); ec.top_radius = 0.68; ec.bottom_radius = 0.96; ec.height = 1.0; ec.radial_segments = 16
	var eh := CylinderMesh.new(); eh.top_radius = 1.40; eh.bottom_radius = 1.90; eh.height = 1.0; eh.radial_segments = 16
	_eye_beam = MeshInstance3D.new(); _eye_beam.mesh = ec
	_eye_beam.material_override = m_eye; _eye_beam.visible = false; _eye_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_eye_beam)
	_eye_halo = MeshInstance3D.new(); _eye_halo.mesh = eh
	_eye_halo.material_override = m_eye_halo; _eye_halo.visible = false; _eye_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_eye_halo)
	var m_eye_glint := ShaderMaterial.new(); m_eye_glint.shader = SH_SPARK
	m_eye_glint.set_shader_parameter("core_color", Color(1.0, 0.96, 0.92, 1.0))
	m_eye_glint.set_shader_parameter("tail_color", Color(1.0, 0.08, 0.08, 1.0))
	m_eye_glint.set_shader_parameter("hdr_energy", 16.5); m_eye_glint.set_shader_parameter("fade_alpha", 1.0)
	var em_s := BoxMesh.new(); em_s.size = Vector3(30.0, 1.45, 1.15)
	_eye_muzzle = MeshInstance3D.new(); _eye_muzzle.mesh = em_s
	_eye_muzzle.material_override = m_eye_glint
	_eye_muzzle.visible = false; _eye_muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var em_v := MeshInstance3D.new(); var em_vm := BoxMesh.new(); em_vm.size = Vector3(1.5, 11.5, 1.15)
	em_v.mesh = em_vm; em_v.material_override = m_eye_glint; em_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eye_muzzle.add_child(em_v)
	var em_z := MeshInstance3D.new(); var em_zm := BoxMesh.new(); em_zm.size = Vector3(1.15, 1.45, 28.0)
	em_z.mesh = em_zm; em_z.material_override = m_eye_glint; em_z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eye_muzzle.add_child(em_z)
	add_child(_eye_muzzle)
	var m_eimp := ShaderMaterial.new(); m_eimp.shader = SH_DUST_CLOUD
	m_eimp.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	m_eimp.set_shader_parameter("top_color", Color(0.28, 0.22, 0.18, 0.95))
	m_eimp.set_shader_parameter("shadow_color", Color(0.05, 0.04, 0.04, 0.97))
	m_eimp.set_shader_parameter("ember_color", Color(1.0, 0.34, 0.05, 1.0))
	m_eimp.set_shader_parameter("ember_strength", 3.6); m_eimp.set_shader_parameter("soft_depth_m", 2.4); m_eimp.set_shader_parameter("noise_scale", 0.66); m_eimp.set_shader_parameter("billow_speed", 2.5)
	var es := SphereMesh.new(); es.radius = 6.4; es.height = 12.8; es.radial_segments = 16; es.rings = 8
	_eye_impact = MeshInstance3D.new(); _eye_impact.mesh = es
	_eye_impact.material_override = m_eimp
	_eye_impact.visible = false; _eye_impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for po_e in [Vector3(-3.8, 4.4, 2.0), Vector3(4.2, 2.8, -1.8), Vector3(0.5, -3.2, 3.2)]:
		var pe := MeshInstance3D.new(); pe.mesh = ks_sub; pe.position = po_e; pe.material_override = m_eimp
		pe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _eye_impact.add_child(pe)
	for fa_e in [0.0, 58.0]:
		var fe := MeshInstance3D.new(); fe.mesh = k_fl_m; fe.rotation_degrees = Vector3(0.0, 0.0, fa_e); fe.material_override = m_eye_glint
		fe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _eye_impact.add_child(fe)
	add_child(_eye_impact)

	# 1d. Robo [U] Twin Shoulder Ruby-Beacon Plasma Cannons (Bold Anamorphic Muzzle Glints + Soot-Rimmed Napalm Pyro Cluster!)
	var m_sh_core := _mk_laser_shader_mat(Color(1.0, 0.72, 0.78), Color(1.0, 0.04, 0.14), 20.0, 5.6, 22.0, 0.98, 3.2, 0.0)
	var m_sh_halo := _mk_laser_shader_mat(Color(1.0, 0.08, 0.20), Color(0.92, 0.01, 0.08), 15.0, 3.2, 14.0, 0.64, 1.8, 0.0)
	var m_sh_muz := ShaderMaterial.new(); m_sh_muz.shader = SH_SPARK
	m_sh_muz.set_shader_parameter("core_color", Color(1.0, 0.94, 0.96, 1.0))
	m_sh_muz.set_shader_parameter("tail_color", Color(1.0, 0.06, 0.18, 1.0))
	m_sh_muz.set_shader_parameter("hdr_energy", 15.0); m_sh_muz.set_shader_parameter("radial_fresnel", 2.3); m_sh_muz.set_shader_parameter("fade_alpha", 1.0)
	var sc := CylinderMesh.new(); sc.top_radius = 1.15; sc.bottom_radius = 1.55; sc.height = 1.0; sc.radial_segments = 16
	var sh_m := CylinderMesh.new(); sh_m.top_radius = 2.15; sh_m.bottom_radius = 2.75; sh_m.height = 1.0; sh_m.radial_segments = 16
	var ss := SphereMesh.new(); ss.radius = 6.8; ss.height = 13.6; ss.radial_segments = 16; ss.rings = 8
	var sm := SphereMesh.new(); sm.radius = 3.2; sm.height = 6.4; sm.radial_segments = 16; sm.rings = 8
	var sm_ana := BoxMesh.new(); sm_ana.size = Vector3(1.1, 1.1, 18.0)
	var sm_ana_v := BoxMesh.new(); sm_ana_v.size = Vector3(1.1, 9.5, 1.1)
	for _si in 2:
		var sb := MeshInstance3D.new(); sb.mesh = sc
		sb.material_override = m_sh_core; sb.visible = false; sb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sb); _shoulder_beams.append(sb)
		var shb := MeshInstance3D.new(); shb.mesh = sh_m
		shb.material_override = m_sh_halo; shb.visible = false; shb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shb); _shoulder_halos.append(shb)
		var simp := MeshInstance3D.new(); simp.mesh = ss
		simp.material_override = m_eimp; simp.visible = false; simp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for po_s in [Vector3(-4.4, 4.8, 2.2), Vector3(4.6, 3.0, -2.0), Vector3(0.6, -3.5, 3.4)]:
			var ps := MeshInstance3D.new(); ps.mesh = ks_sub; ps.position = po_s; ps.material_override = m_eimp
			ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; simp.add_child(ps)
		for fa_s in [0.0, 56.0]:
			var fs := MeshInstance3D.new(); fs.mesh = k_fl_m; fs.rotation_degrees = Vector3(0.0, 0.0, fa_s); fs.material_override = m_sh_muz
			fs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; simp.add_child(fs)
		add_child(simp); _shoulder_impacts.append(simp)
		var smuz := MeshInstance3D.new(); smuz.mesh = sm
		smuz.material_override = m_sh_muz; smuz.visible = false; smuz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sa1 := MeshInstance3D.new(); sa1.mesh = sm_ana; sa1.material_override = m_sh_muz; sa1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; smuz.add_child(sa1)
		var sa2 := MeshInstance3D.new(); sa2.mesh = sm_ana_v; sa2.material_override = m_sh_muz; sa2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; smuz.add_child(sa2)
		add_child(smuz); _shoulder_muzzles.append(smuz)

	# 1e. Robo [Shift+Q] Thick Braided Electric-Cyan S.P.D. Catch-Rope Arrest Tether + Saturated Cuffs (preserves helical braid without white clip!)
	var m_rope := _mk_laser_shader_mat(Color(0.32, 0.94, 1.0), Color(0.02, 0.50, 1.0), 14.0, 2.6, 46.0, 0.96, 2.8, 1.0)
	var m_rope_halo := _mk_laser_shader_mat(Color(0.10, 0.78, 1.0), Color(0.02, 0.34, 0.96), 12.0, 1.5, 28.0, 0.42, 1.8, 1.0)
	var rc := CylinderMesh.new(); rc.top_radius = 0.88; rc.bottom_radius = 1.08; rc.height = 1.0; rc.radial_segments = 16
	var rch := CylinderMesh.new(); rch.top_radius = 1.65; rch.bottom_radius = 1.92; rch.height = 1.0; rch.radial_segments = 16
	_catch_rope_beam = MeshInstance3D.new(); _catch_rope_beam.mesh = rc
	_catch_rope_beam.material_override = m_rope; _catch_rope_beam.visible = false; _catch_rope_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_catch_rope_beam)
	_catch_rope_halo = MeshInstance3D.new(); _catch_rope_halo.mesh = rch
	_catch_rope_halo.material_override = m_rope_halo; _catch_rope_halo.visible = false; _catch_rope_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_catch_rope_halo)
	var m_rmuz := ShaderMaterial.new(); m_rmuz.shader = SH_SPARK
	m_rmuz.set_shader_parameter("core_color", Color(0.62, 0.96, 1.0, 1.0))
	m_rmuz.set_shader_parameter("tail_color", Color(0.06, 0.64, 1.0, 1.0))
	m_rmuz.set_shader_parameter("hdr_energy", 6.5); m_rmuz.set_shader_parameter("radial_fresnel", 2.4); m_rmuz.set_shader_parameter("fade_alpha", 0.90)
	var rm_s := SphereMesh.new(); rm_s.radius = 2.6; rm_s.height = 5.2; rm_s.radial_segments = 16; rm_s.rings = 8
	_catch_rope_muzzle = MeshInstance3D.new(); _catch_rope_muzzle.mesh = rm_s
	_catch_rope_muzzle.material_override = m_rmuz
	_catch_rope_muzzle.visible = false; _catch_rope_muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_catch_rope_muzzle)
	# 3 Thick Glowing Electric-Cyan & S.P.D. Gold Energy Arrest Cuffs wrapping tightly around Boss torso!
	var rt := TorusMesh.new(); rt.inner_radius = 14.2; rt.outer_radius = 16.4; rt.rings = 32; rt.ring_segments = 14
	var m_coil_gold := _mk_laser_shader_mat(Color(1.0, 0.84, 0.24), Color(0.96, 0.46, 0.04), 16.0, 2.7, 26.0, 0.94, 2.4, 1.0)
	var m_coil_cyan := _mk_laser_shader_mat(Color(0.36, 0.95, 1.0), Color(0.02, 0.56, 1.0), 18.0, 2.8, 26.0, 0.94, 2.4, 1.0)
	var sp_m := SphereMesh.new(); sp_m.radius = 4.6; sp_m.height = 9.2; sp_m.radial_segments = 14; sp_m.rings = 8
	for ci in 3:
		var cr := MeshInstance3D.new(); cr.mesh = rt
		cr.material_override = m_coil_cyan if (ci == 1) else m_coil_gold
		cr.visible = false; cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cr); _catch_rope_rings.append(cr)
		var csp := MeshInstance3D.new(); csp.mesh = sp_m
		csp.material_override = m_rmuz; csp.visible = false; csp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(csp); _catch_rope_sparks.append(csp)

	# 2. HQ [Q] Aegis Energy Dome Shield (Crystal-clear inner armor view + luminous cyan ground-contact rim!)
	var dome_m := SphereMesh.new(); dome_m.radius = 45.0; dome_m.height = 90.0; dome_m.radial_segments = 32; dome_m.rings = 18
	_aegis_mat = ShaderMaterial.new(); _aegis_mat.shader = SH_HEX_SHIELD
	_aegis_mat.set_shader_parameter("base_color", Color(0.10, 0.78, 1.0, 1.0))
	_aegis_mat.set_shader_parameter("rim_color", Color(0.75, 0.98, 1.0, 1.0))
	_aegis_mat.set_shader_parameter("hex_scale", 22.0)
	_aegis_mat.set_shader_parameter("base_alpha", 0.045)
	_aegis_mat.set_shader_parameter("rim_power", 2.4)
	_aegis_mat.set_shader_parameter("clip_below_y", 0.06)
	_aegis_mat.set_shader_parameter("ground_rim_y", 0.12)
	_aegis_dome = MeshInstance3D.new(); _aegis_dome.mesh = dome_m
	_aegis_dome.position = Vector3(0.0, 26.0, 0.0); _aegis_dome.material_override = _aegis_mat
	_aegis_dome.visible = false; _aegis_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aegis_dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_aegis_dome)

	# 3. Robo [RMB / Shift] Monumental Curved Oval Anubicium Aegis Barrier (clear of braced hands/forearms & knees, soft feathered energy rim!)
	var st_sh := SurfaceTool.new()
	st_sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sh_rings := 14; var sh_segs := 20; var sh_rad := 38.0
	for ri in sh_rings:
		var v0 := float(ri) / float(sh_rings); var v1 := float(ri + 1) / float(sh_rings)
		var ph0 := lerpf(-0.54, 0.54, v0); var ph1 := lerpf(-0.54, 0.54, v1)
		for si in sh_segs:
			var u0 := float(si) / float(sh_segs); var u1 := float(si + 1) / float(sh_segs)
			var th0 := lerpf(-0.68, 0.68, u0); var th1 := lerpf(-0.68, 0.68, u1)
			var p00 := Vector3(sin(th0) * cos(ph0), sin(ph0), -cos(th0) * cos(ph0)) * sh_rad
			var p10 := Vector3(sin(th1) * cos(ph0), sin(ph0), -cos(th1) * cos(ph0)) * sh_rad
			var p11 := Vector3(sin(th1) * cos(ph1), sin(ph1), -cos(th1) * cos(ph1)) * sh_rad
			var p01 := Vector3(sin(th0) * cos(ph1), sin(ph1), -cos(th0) * cos(ph1)) * sh_rad
			st_sh.set_uv(Vector2(u0, v0)); st_sh.add_vertex(p00)
			st_sh.set_uv(Vector2(u1, v0)); st_sh.add_vertex(p10)
			st_sh.set_uv(Vector2(u1, v1)); st_sh.add_vertex(p11)
			st_sh.set_uv(Vector2(u0, v0)); st_sh.add_vertex(p00)
			st_sh.set_uv(Vector2(u1, v1)); st_sh.add_vertex(p11)
			st_sh.set_uv(Vector2(u0, v1)); st_sh.add_vertex(p01)
	st_sh.generate_normals()
	_guard_mat = ShaderMaterial.new(); _guard_mat.shader = SH_HEX_SHIELD
	_guard_mat.set_shader_parameter("base_color", Color(1.0, 0.70, 0.12, 1.0))
	_guard_mat.set_shader_parameter("rim_color", Color(0.55, 0.96, 1.0, 1.0))
	_guard_mat.set_shader_parameter("hex_scale", 14.0)
	_guard_mat.set_shader_parameter("base_alpha", 0.06)
	_guard_mat.set_shader_parameter("rim_power", 2.8)
	_guard_mat.set_shader_parameter("uv_edge_fade", 0.24)
	_guard_shield = MeshInstance3D.new(); _guard_shield.mesh = st_sh.commit()
	_guard_shield.position = Vector3(0.0, 51.5, -5.0)
	_guard_shield.material_override = _guard_mat; _guard_shield.visible = false; _guard_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guard_shield.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_guard_shield)

	# 4. Crawler [Shift] Twin Rear Turbo Thruster Flames + 4x4 Emerald Turret Muzzle Flare Arrays!
	var f_mat := _mk_laser_shader_mat(Color(0.92, 1.0, 0.96), Color(0.08, 0.88, 0.54), 26.0, 2.8, 18.0, 0.72, 2.2, 0.0)
	var f_cone := CylinderMesh.new(); f_cone.top_radius = 0.2; f_cone.bottom_radius = 3.8; f_cone.height = 18.0
	for sx in [-12.5, 12.5]:
		var fl := MeshInstance3D.new(); fl.mesh = f_cone
		fl.position = Vector3(sx, 11.0, 46.0); fl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		fl.material_override = f_mat; fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(fl)
		_crawler_flames.append(fl)
		var tf := MeshInstance3D.new(); tf.mesh = km
		tf.position = Vector3(sx, 28.0, -18.5); tf.scale = Vector3(2.2, 1.8, 1.2)
		tf.material_override = m_kmuz; tf.visible = false; tf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tf.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(tf)
		_crawler_turret_flares.append(tf)

	# 5. REAL TOEI TV SHOW `ep49/e_036.jpg` VOLCANIC BUSTER 12-RAY GOLDEN RADIAL HYPER-BEAM FAN!
	var fan_m := CylinderMesh.new(); fan_m.top_radius = 0.56; fan_m.bottom_radius = 1.38; fan_m.height = 1.0; fan_m.radial_segments = 12
	var m_fan := _mk_laser_shader_mat(Color(1.0, 0.98, 0.86), Color(1.0, 0.56, 0.06), 20.0, 5.2, 24.0, 0.94, 3.0, 0.0)
	var fan_specs := [
		[Vector3(-7.5,  4.8, 0.0), Vector2(-11.5,  6.5)],
		[Vector3( 7.5,  4.8, 0.0), Vector2( 11.5,  6.5)],
		[Vector3(-9.5,  1.2, 0.0), Vector2(-14.5,  1.8)],
		[Vector3( 9.5,  1.2, 0.0), Vector2( 14.5,  1.8)],
		[Vector3(-7.8, -3.8, 0.0), Vector2(-11.0, -5.2)],
		[Vector3( 7.8, -3.8, 0.0), Vector2( 11.0, -5.2)],
		[Vector3(-3.8,  5.6, 0.0), Vector2( -5.2,  8.0)],
		[Vector3( 3.8,  5.6, 0.0), Vector2(  5.2,  8.0)],
		[Vector3(-4.2, -4.8, 0.0), Vector2( -5.5, -7.0)],
		[Vector3( 4.2, -4.8, 0.0), Vector2(  5.5, -7.0)],
		[Vector3(-11.0, -1.5, 0.0), Vector2(-16.5, -2.0)],
		[Vector3( 11.0, -1.5, 0.0), Vector2( 16.5, -2.0)],
	]
	for fs in fan_specs:
		var fr := MeshInstance3D.new(); fr.mesh = fan_m
		fr.material_override = m_fan; fr.visible = false
		fr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fr.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(fr)
		_beam_fan_rays.append(fr)
		_beam_fan_offsets.append(fs[0] as Vector3)
		_beam_fan_angles.append(fs[1] as Vector2)

	# 6. REAL TOEI TV SHOW `crwl_021.jpg` & `ep49/e_005.jpg` CRAWLER TWIN ELECTRIC-CYAN DORSAL BEAMS + COBALT ANAMORPHIC STREAKS!
	var m_cr_core := _mk_laser_shader_mat(Color(1.0, 1.0, 1.0), Color(0.28, 0.96, 1.0), 22.0, 5.4, 24.0, 0.98, 3.8, 0.0)
	var m_cr_halo := _mk_laser_shader_mat(Color(0.32, 0.95, 1.0), Color(0.02, 0.72, 0.96), 16.0, 2.8, 16.0, 0.56, 1.8, 0.0)
	var m_cr_ana := ShaderMaterial.new(); m_cr_ana.shader = SH_SPARK
	m_cr_ana.set_shader_parameter("core_color", Color(0.92, 0.99, 1.0, 1.0))
	m_cr_ana.set_shader_parameter("tail_color", Color(0.10, 0.34, 1.0, 1.0))
	m_cr_ana.set_shader_parameter("hdr_energy", 14.5); m_cr_ana.set_shader_parameter("fade_alpha", 0.92)
	var cr_c := CylinderMesh.new(); cr_c.top_radius = 1.65; cr_c.bottom_radius = 2.05; cr_c.height = 1.0; cr_c.radial_segments = 16
	var cr_h := CylinderMesh.new(); cr_h.top_radius = 3.10; cr_h.bottom_radius = 3.90; cr_h.height = 1.0; cr_h.radial_segments = 16
	var cr_r := TorusMesh.new(); cr_r.inner_radius = 3.2; cr_r.outer_radius = 4.6; cr_r.rings = 24; cr_r.ring_segments = 10
	var cr_ana_m := BoxMesh.new(); cr_ana_m.size = Vector3(24.0, 0.92, 0.75)
	for sx_d in [-11.5, 11.5]:
		var cb := MeshInstance3D.new(); cb.mesh = cr_c; cb.material_override = m_cr_core; cb.visible = false
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(cb); _crawler_dorsal_beams.append(cb)
		var ch := MeshInstance3D.new(); ch.mesh = cr_h; ch.material_override = m_cr_halo; ch.visible = false
		ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(ch); _crawler_dorsal_halos.append(ch)
		var crng := MeshInstance3D.new(); crng.mesh = cr_r; crng.material_override = r_mat_cyan; crng.visible = false
		crng.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; crng.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(crng); _crawler_dorsal_rings.append(crng)
		var ca := MeshInstance3D.new(); ca.mesh = cr_ana_m; ca.material_override = m_cr_ana; ca.visible = false
		ca.position = Vector3(signf(sx_d) * 14.5, 22.8, -28.0)
		ca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ca.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(ca); _crawler_anamorphic_bars.append(ca)

	# 7. REAL TOEI TV SHOW `ep49/e_020.jpg` & `lfel_077.jpg` HORIZONTAL CRIMSON ANAMORPHIC SHOULDER PATLAMP STREAKS!
	var m_pat_ana := ShaderMaterial.new(); m_pat_ana.shader = SH_SPARK
	m_pat_ana.set_shader_parameter("core_color", Color(1.0, 0.98, 0.98, 1.0))
	m_pat_ana.set_shader_parameter("tail_color", Color(1.0, 0.06, 0.14, 1.0))
	m_pat_ana.set_shader_parameter("hdr_energy", 5.0); m_pat_ana.set_shader_parameter("fade_alpha", 0.70)
	var pat_bar_m := BoxMesh.new(); pat_bar_m.size = Vector3(14.0, 0.45, 0.45)
	for sx_s in [-22.0, 22.0]:
		var pb := MeshInstance3D.new(); pb.mesh = pat_bar_m; pb.material_override = m_pat_ana; pb.visible = false
		pb.position = Vector3(sx_s, 77.6, -5.2)
		pb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(pb); _robo_shoulder_anamorphic.append(pb)

	# 8. REAL TOEI ROBO [SPACE] BOOSTER-LEAP TWIN DOWNWARD PLASMA PLUMES + FINGER-MISSILE SOLAR KNUCKLE AURAS (`q_tv_mini_03.jpg`)!
	var m_bp := _mk_laser_shader_mat(Color(1.0, 0.98, 0.88), Color(0.18, 0.86, 1.0), 22.0, 3.6, 20.0, 0.86, 2.4, 0.0)
	var bp_cone := CylinderMesh.new(); bp_cone.top_radius = 4.2; bp_cone.bottom_radius = 0.5; bp_cone.height = 18.0; bp_cone.radial_segments = 14
	for sx_b in [-14.2, 14.2]:
		var bp := MeshInstance3D.new(); bp.mesh = bp_cone; bp.material_override = m_bp; bp.visible = false
		bp.position = Vector3(sx_b, -7.5, 2.0)
		bp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(bp); _robo_booster_plumes.append(bp)
	var kn_m := SphereMesh.new(); kn_m.radius = 6.2; kn_m.height = 12.4; kn_m.radial_segments = 16; kn_m.rings = 10
	for _ki2 in 2:
		var ko := MeshInstance3D.new(); ko.mesh = kn_m; ko.material_override = m_orb; ko.visible = false
		ko.top_level = true; ko.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ko.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(ko); _knuckle_charge_orbs.append(ko)

	# 9. REAL TOEI `ep49/e_038.jpg` HIGH-VOLTAGE 3D ARMOR DAMAGE & OVERDRIVE ELECTRIC ARC POOL (10 pre-allocated cards, 0 allocs!)
	var arc_q := QuadMesh.new(); arc_q.size = Vector2(22.0, 6.4)
	for ai in 10:
		var am := ShaderMaterial.new(); am.shader = SH_ARC_BOLT
		am.set_shader_parameter("arc_core", Vector3(0.98, 1.0, 1.0))
		am.set_shader_parameter("arc_glow", Vector3(0.28, 0.58, 1.0))
		am.set_shader_parameter("intensity", 1.8)
		am.set_shader_parameter("seed", float(ai + 1) * 2.71)
		var ami := MeshInstance3D.new(); ami.mesh = arc_q; ami.material_override = am
		ami.visible = false; ami.top_level = true
		ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ami.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(ami)
		_electric_arcs.append({"node": ami, "mat": am, "t": 0.0, "dur": 0.0, "local_off": Vector3.ZERO})

	# 10. 2 Pooled Shadowless Dynamic Pyro & Muzzle Bounce OmniLights (~0.04ms when active, 0ms when idle -> lights up Tokyo skyscrapers & armor!)
	for _li in 2:
		var bl := OmniLight3D.new()
		bl.shadow_enabled = false
		bl.omni_attenuation = 1.45
		bl.omni_range = 145.0
		bl.light_energy = 0.0
		bl.top_level = true
		bl.visible = false
		add_child(bl)
		_fx_bounce_lights.append({"light": bl, "t": 0.0, "dur": 0.0, "base_e": 0.0, "bb": false})


func _build_recall_beacon() -> void:
	# Glowing Cyan Ground Boarding Beacon positioned 100% clear of Robo/Crawler giant legs on open boulevard!
	_recall_beacon = Node3D.new()
	_recall_beacon.name = "Mecha_Ground_Recall_Beacon"
	_recall_beacon.position = Vector3(-36.0, 0.05, -24.0)
	_recall_beacon.visible = false
	add_child(_recall_beacon)

	var m_cyan := _mk_emit_mat(Color(0.16, 0.88, 1.0), Color(0.14, 0.88, 1.0), 3.6)
	var t := TorusMesh.new(); t.inner_radius = 2.6; t.outer_radius = 3.0
	_recall_ring = MeshInstance3D.new(); _recall_ring.mesh = t
	_recall_ring.position = Vector3(0.0, 0.22, 0.0); _recall_ring.material_override = m_cyan
	_recall_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_recall_beacon.add_child(_recall_ring)

	var col_beam := CylinderMesh.new(); col_beam.top_radius = 0.55; col_beam.bottom_radius = 2.3; col_beam.height = 24.0
	var mb := MeshInstance3D.new(); mb.mesh = col_beam
	mb.position = Vector3(0.0, 12.0, 0.0)
	mb.material_override = _mk_emit_mat(Color(0.18, 0.86, 1.0), Color(0.16, 0.86, 1.0), 2.2, 0.18)
	mb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_recall_beacon.add_child(mb)

	# High-contrast dark-backed billboard plaque so CỔNG ĐÓN QUÂN S.P.D. reads razor-sharp from 10-35m!
	var bg := MeshInstance3D.new()
	var qb := QuadMesh.new(); qb.size = Vector2(5.4, 1.35)
	bg.mesh = qb; bg.position = Vector3(0.0, 4.3, 0.0)
	var m_bg := StandardMaterial3D.new()
	m_bg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_bg.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m_bg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_bg.albedo_color = Color(0.03, 0.07, 0.14, 0.88)
	bg.material_override = m_bg; bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_recall_beacon.add_child(bg)

	var lbl := Label3D.new()
	lbl.text = ">> CỔNG ĐÓN QUÂN S.P.D. <<\n[E] LÊN LẠI CẦU CHỈ HUY · [H] VỀ HQ"
	lbl.position = Vector3(0.0, 4.3, 0.06)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font = GlbLoaderUtil.get_font(true); lbl.font_size = 44; lbl.pixel_size = 0.0076
	lbl.modulate = Color(0.38, 0.96, 1.0); lbl.outline_size = 14; lbl.outline_modulate = Color(0.01, 0.03, 0.06)
	_recall_beacon.add_child(lbl)


func _setup_cameras() -> void:
	_cam_3p_pivot = Node3D.new(); _cam_3p_pivot.name = "Mecha_Pivot_3P"; _cam_3p_pivot.position = Vector3(0.0, 34.0, 0.0)
	add_child(_cam_3p_pivot)

	_cam_3p_arm = SpringArm3D.new()
	_cam_3p_arm.spring_length = cam_3p_dist; _cam_3p_arm.collision_mask = 1; _cam_3p_arm.margin = 3.5
	# Street-level heroic Toei miniature framing (35mm lens looking UP at 88.5m giant against turquoise sky!)
	_cam_3p_arm.position = Vector3(24.0, 0.0, 0.0)
	_cam_3p_pivot.add_child(_cam_3p_arm)

	_cam_3p = Camera3D.new(); _cam_3p.name = "Cam_Mecha_3P"; _cam_3p.fov = 48.0; _cam_3p.near = 0.5; _cam_3p.far = MegaloCityLayout.CAMERA_FAR_WORLD
	_cam_3p_arm.add_child(_cam_3p)


func _split_hq_side_walls_upper(hq_root: Node3D) -> MeshInstance3D:
	## Surgically separates the upper F4/F5 tapered curtain glass + white 45-deg K/Y truss (`Y > 38.0m, |X| < 16.65m`)
	## from `AR_DekaBase_HQ_SideWallsWings_LOD0` while keeping the lower Wing Pods, Treads & Red Patolamp Siren Bars
	## (`|X| >= 16.65m` or `Y <= 38.0m`) solidly visible below F4's panoramic glass balconies!
	var src := hq_root.find_child("AR_DekaBase_HQ_SideWallsWings_LOD0", true, false) as MeshInstance3D
	if src == null or src.mesh == null:
		return null
	var xf := Transform3D.IDENTITY
	var cur: Node = src
	while cur != null and cur != hq_root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	var mesh_lo := ArrayMesh.new()
	var mesh_hi := ArrayMesh.new()
	var hi_tris := 0
	for si in range(src.mesh.get_surface_count()):
		var arr := src.mesh.surface_get_arrays(si)
		if arr.is_empty():
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var mat := src.get_active_material(si)
		var has_nrm: bool = arr[Mesh.ARRAY_NORMAL] != null and (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == verts.size()
		var has_tan: bool = arr[Mesh.ARRAY_TANGENT] != null and (arr[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() == verts.size() * 4
		var has_uv: bool = arr[Mesh.ARRAY_TEX_UV] != null and (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == verts.size()
		var has_uv2: bool = arr[Mesh.ARRAY_TEX_UV2] != null and (arr[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).size() == verts.size()
		var has_col: bool = arr[Mesh.ARRAY_COLOR] != null and (arr[Mesh.ARRAY_COLOR] as PackedColorArray).size() == verts.size()
		var nrms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if has_nrm else PackedVector3Array()
		var tans: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if has_tan else PackedFloat32Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if has_uv else PackedVector2Array()
		var uv2s: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2] if has_uv2 else PackedVector2Array()
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if has_col else PackedColorArray()
		var idx_src: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n_idx := idx_src.size() if not idx_src.is_empty() else verts.size()
		var idx_lo := PackedInt32Array()
		var idx_hi := PackedInt32Array()
		var ti := 0
		while ti + 2 < n_idx:
			var i0 := idx_src[ti] if not idx_src.is_empty() else ti
			var i1 := idx_src[ti + 1] if not idx_src.is_empty() else (ti + 1)
			var i2 := idx_src[ti + 2] if not idx_src.is_empty() else (ti + 2)
			var p0 := xf * verts[i0]
			var p1 := xf * verts[i1]
			var p2 := xf * verts[i2]
			var max_y := maxf(p0.y, maxf(p1.y, p2.y))
			var cx := (p0.x + p1.x + p2.x) * (1.0 / 3.0)
			if max_y > 38.0 and absf(cx) < 16.65:
				idx_hi.append(i0); idx_hi.append(i1); idx_hi.append(i2)
				hi_tris += 1
			else:
				idx_lo.append(i0); idx_lo.append(i1); idx_lo.append(i2)
			ti += 3
		for pair in [[mesh_lo, idx_lo], [mesh_hi, idx_hi]]:
			var dst_m: ArrayMesh = pair[0]
			var dst_i: PackedInt32Array = pair[1]
			if dst_i.is_empty():
				continue
			var vmap: Dictionary = {}
			var nv := PackedVector3Array()
			var nn := PackedVector3Array()
			var nt := PackedFloat32Array()
			var nu := PackedVector2Array()
			var nu2 := PackedVector2Array()
			var nc := PackedColorArray()
			var ni := PackedInt32Array()
			ni.resize(dst_i.size())
			for k in range(dst_i.size()):
				var ov := dst_i[k]
				var mv: int = vmap.get(ov, -1)
				if mv < 0:
					mv = nv.size()
					vmap[ov] = mv
					nv.append(verts[ov])
					if has_nrm: nn.append(nrms[ov])
					if has_tan:
						var t4 := ov * 4
						nt.append(tans[t4]); nt.append(tans[t4 + 1]); nt.append(tans[t4 + 2]); nt.append(tans[t4 + 3])
					if has_uv: nu.append(uvs[ov])
					if has_uv2: nu2.append(uv2s[ov])
					if has_col: nc.append(cols[ov])
				ni[k] = mv
			var out_arr := []
			out_arr.resize(Mesh.ARRAY_MAX)
			out_arr[Mesh.ARRAY_VERTEX] = nv
			if has_nrm: out_arr[Mesh.ARRAY_NORMAL] = nn
			if has_tan: out_arr[Mesh.ARRAY_TANGENT] = nt
			if has_uv: out_arr[Mesh.ARRAY_TEX_UV] = nu
			if has_uv2: out_arr[Mesh.ARRAY_TEX_UV2] = nu2
			if has_col: out_arr[Mesh.ARRAY_COLOR] = nc
			out_arr[Mesh.ARRAY_INDEX] = ni
			dst_m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
			if mat != null:
				dst_m.surface_set_material(dst_m.get_surface_count() - 1, mat)
	if hi_tris <= 0 or mesh_hi.get_surface_count() == 0:
		return null
	src.mesh = mesh_lo
	var hi_mi := MeshInstance3D.new()
	hi_mi.name = "AR_DekaBase_HQ_SideWallsUpper_LOD0"
	hi_mi.mesh = mesh_hi
	hi_mi.transform = src.transform
	src.get_parent().add_child(hi_mi)
	return hi_mi


func set_hq_upper_cutaway(cutaway_on: bool) -> void:
	_hq_upper_cutaway_active = cutaway_on
	var show_upper := not cutaway_on
	if _hq_mid_nose_mesh != null:
		_hq_mid_nose_mesh.visible = show_upper
	if _hq_dog_head_mesh != null:
		_hq_dog_head_mesh.visible = show_upper
	if _hq_side_upper_mesh != null:
		_hq_side_upper_mesh.visible = show_upper
	if _hq_hull_occluder != null:
		_hq_hull_occluder.visible = show_upper and (_hq_flank_open <= 0.002) and (not _hq_hull_occ_indoor_suppressed)


func set_hq_hull_occluder_indoor_suppress(inside: bool) -> void:
	_hq_hull_occ_indoor_suppressed = inside
	if _hq_hull_occluder != null:
		_hq_hull_occluder.visible = (not _hq_upper_cutaway_active) and (_hq_flank_open <= 0.002) and (not _hq_hull_occ_indoor_suppressed)


func set_hq_flank_bay_open(ratio: float, chase_phase: float = -1.0) -> void:
	## Form 1 HQ Canonical Sliding Lower Flanks (`lfel_side_04..06`):
	## Slides Left & Right lower flank armor + diagonal S.P.D. + red turbines rearward +18.5m to open the glowing Launch Caverns!
	## Optional chase_phase in [0..1] animates the warm-amber sill glow sequentially along the 8 runway studs (outward on launch, inward on recall)!
	var r := clampf(ratio, 0.0, 1.0)
	var hq_vis_now := (_hq_group != null and _hq_group.visible)
	var lit_mismatch := (r > 0.02 and not _hq_cavern_lights.is_empty() and is_instance_valid(_hq_cavern_lights[0]) and _hq_cavern_lights[0].visible != hq_vis_now)
	if not lit_mismatch and absf(r - _hq_flank_open) < 0.0002 and absf(chase_phase - _hq_flank_chase_cached) < 0.002:
		return
	_hq_flank_open = r
	_hq_flank_chase_cached = chase_phase
	# 3-Stage Heavy Hydraulic Sliding Door Kinematics (`lfel_side_04..06`):
	#   Phase 1 (0.00..0.10): Hydraulic lock-pin release breakaway crack (0.0 -> 0.45m)
	#   Phase 2 (0.10..0.94): Heavy damped hydraulic glide rearward to 18.2m along twin chrome tracks & gear rack
	#   Phase 3 (0.94..1.00): Cushioned end-stop lock settle to 18.5m!
	var p1 := clampf(r / 0.10, 0.0, 1.0)
	var p2 := clampf((r - 0.10) / 0.84, 0.0, 1.0)
	var p3 := clampf((r - 0.94) / 0.06, 0.0, 1.0)
	var slide_m := (p1 * p1) * 0.45 + (p2 * p2 * (3.0 - 2.0 * p2)) * 17.75 + (p3 * (2.0 - p3)) * 0.30
	if _hq_flank_l != null:
		_hq_flank_l.position.z = _hq_flank_l_z0 - slide_m
	if _hq_flank_r != null:
		_hq_flank_r.position.z = _hq_flank_r_z0 - slide_m
	# Sync articulated Layer-1 exterior flank & armored tread colliders 1:1 with the +18.5m rearward slide!
	if _hq_flank_col_l != null:
		_hq_flank_col_l.position.z = slide_m
	if _hq_flank_col_r != null:
		_hq_flank_col_r.position.z = slide_m
	var cav_vis := (r > 0.002)
	if _hq_cavern != null and _hq_cavern.visible != cav_vis:
		_hq_cavern.visible = cav_vis
	var lit_on := (r > 0.02) and (_hq_group != null and _hq_group.visible)
	for ci in _hq_cavern_lights.size():
		var clt := _hq_cavern_lights[ci]
		if is_instance_valid(clt):
			if clt.visible != lit_on:
				clt.visible = lit_on
			if lit_on:
				if chase_phase >= 0.0:
					var ph := fposmod(chase_phase + float(ci) * 0.15, 1.0)
					clt.position.z = lerpf(-1.8, -13.0, ph)
					clt.light_energy = (1.35 + 1.15 * sin(ph * PI)) * r
				else:
					clt.position.z = -7.2
					clt.light_energy = 1.65 * r
	if _hq_hull_occluder != null:
		_hq_hull_occluder.visible = (not _hq_upper_cutaway_active) and (not cav_vis) and (not _hq_hull_occ_indoor_suppressed)
	if hq_interior != null and hq_interior.has_method("set_flank_occluders_enabled"):
		hq_interior.set_flank_occluders_enabled(not cav_vis)
	if hq_interior != null and hq_interior.has_method("set_b1_gantries_retract"):
		hq_interior.set_b1_gantries_retract(r)


func set_crawler_bays_open(nose_01: float, wings_01: float, rear_01: float, ramp_01: float, turrets_01: float = 0.0) -> void:
	## Form 2 Crawler Canonical 5-Bay Clamshell Articulation (`crwl_012`, `crwl_030..034`, `wc_009`):
	## Drives all 15 Blender hinge/slide pivots smoothly (including 2-pivot self-leveling Green Turret heads & stowed-ramp culling)!
	var n := clampf(nose_01, 0.0, 1.0)
	var w := clampf(wings_01, 0.0, 1.0)
	var re := clampf(rear_01, 0.0, 1.0)
	var rm := clampf(ramp_01, 0.0, 1.0)
	var tu := clampf(turrets_01, 0.0, 1.0)
	if absf(n - _crwl_nose_open) < 0.0002 and absf(w - _crwl_wings_open) < 0.0002 and absf(re - _crwl_rear_open) < 0.0002 and absf(rm - _crwl_ramp_open) < 0.0002 and absf(tu - _crwl_turrets_open) < 0.0002:
		return
	_crwl_nose_open = n
	_crwl_wings_open = w
	_crwl_rear_open = re
	_crwl_ramp_open = rm
	_crwl_turrets_open = tu

	var show_int_ramps := (n > 0.005 or w > 0.005 or re > 0.005 or rm > 0.005)
	for p_int in [_crwl_bay01_lift, _crwl_bay01_ramp, _crwl_front_ramp_l, _crwl_front_ramp_r, _crwl_rear_ramp_l, _crwl_rear_ramp_r]:
		if p_int != null and p_int.visible != show_int_ramps:
			p_int.visible = show_int_ramps

	if _crwl_nose_canopy != null:
		# Exact 92-deg horizontal armored garage roof overhang on twin black double-knuckle pantograph arms (`crwl_032` & `wc_028/032`!)
		_crwl_nose_canopy.rotation.x = -deg_to_rad(92.0) * _crwl_nose_open
	if _crwl_front_wing_l != null:
		# Film-canon 95-deg outward swing on 3 stacked vertical barrel hinges (`crwl_032`, `wc_030/032`, `deka_base_hd_00` — widens #04/#05 exit corridor w/ 0 self-clip!)
		_crwl_front_wing_l.rotation.y = +deg_to_rad(95.0) * _crwl_wings_open
	if _crwl_front_wing_r != null:
		_crwl_front_wing_r.rotation.y = -deg_to_rad(95.0) * _crwl_wings_open
	if _crwl_rear_door_l != null:
		_crwl_rear_door_l.rotation.y = +deg_to_rad(106.0) * _crwl_rear_open
	if _crwl_rear_door_r != null:
		_crwl_rear_door_r.rotation.y = -deg_to_rad(106.0) * _crwl_rear_open
	if _crwl_bay01_lift != null:
		# Exposed Twin-Column Slotted H-Beam Hydraulic Lift rises dramatically +0.68m up to exact Ramp '1' crest (Y=4.40m, `crwl_032`!)
		var lift_u := clampf(_crwl_nose_open * 1.35, 0.0, 1.0)
		var ease_l := lift_u * lift_u * (3.0 - 2.0 * lift_u)
		_crwl_bay01_lift.position.y = _crwl_bay01_lift_y0 - 0.68 * (1.0 - ease_l)
	if _crwl_bay01_ramp != null:
		# Two-stage viaduct deployment: slide straight forward out of Bay #01 first, then pitch +10.6 deg onto tarmac Y=0.0m!
		var slide_u := clampf(_crwl_ramp_open * 1.45, 0.0, 1.0)
		var pitch_u := clampf((_crwl_ramp_open - 0.35) / 0.65, 0.0, 1.0)
		var ease_s := slide_u * slide_u * (3.0 - 2.0 * slide_u)
		var ease_p := pitch_u * pitch_u * (3.0 - 2.0 * pitch_u)
		_crwl_bay01_ramp.position.z = _crwl_bay01_ramp_z0 + ease_s * 23.8
		_crwl_bay01_ramp.rotation.x = +deg_to_rad(10.6) * ease_p
	if _crwl_front_ramp_l != null:
		_crwl_front_ramp_l.rotation.x = +deg_to_rad(101.3) * _crwl_ramp_open
	if _crwl_front_ramp_r != null:
		_crwl_front_ramp_r.rotation.x = +deg_to_rad(101.3) * _crwl_ramp_open
	if _crwl_rear_ramp_l != null:
		_crwl_rear_ramp_l.rotation.z = -deg_to_rad(112.4) * _crwl_ramp_open
	if _crwl_rear_ramp_r != null:
		_crwl_rear_ramp_r.rotation.z = +deg_to_rad(90.0) * _crwl_ramp_open
	# 2-Pivot Self-Leveling Green 4x4 Turrets (`crwl_012.jpg`, `crwl_033.jpg`!): arms elevate steeply -34 deg (~66 deg total), child heads counter-rotate +34 deg to aim DEAD-LEVEL FORWARD!
	var tur_ang := deg_to_rad(34.0) * _crwl_turrets_open
	if _crwl_green_turret_l != null:
		_crwl_green_turret_l.rotation.x = -tur_ang
	if _crwl_green_turret_r != null:
		_crwl_green_turret_r.rotation.x = -tur_ang
	if _crwl_green_turret_head_l != null:
		_crwl_green_turret_head_l.rotation.x = +tur_ang
	if _crwl_green_turret_head_r != null:
		_crwl_green_turret_head_r.rotation.x = +tur_ang

	var any_open := (_crwl_nose_open > 0.02 or _crwl_wings_open > 0.02 or _crwl_rear_open > 0.02) and (_crawler_group != null and _crawler_group.visible)
	for bi in _crwl_bay_lights.size():
		var blt := _crwl_bay_lights[bi]
		if is_instance_valid(blt):
			if blt.visible != any_open:
				blt.visible = any_open
			if any_open:
				var en := 4.4 * _crwl_nose_open if bi == 0 else (4.2 * _crwl_wings_open if bi == 1 else 6.2 * _crwl_rear_open)
				blt.light_energy = en


func is_bay_movement_locked() -> bool:
	## Locks Crawler treads while clamshell hatches or steel viaduct ramps are deployed onto the asphalt!
	return form == Form.CRAWLER and (_crwl_nose_open > 0.01 or _crwl_wings_open > 0.01 or _crwl_rear_open > 0.01 or _crwl_ramp_open > 0.01)


func brake_to_halt_for_launch() -> void:
	## Film-accurate hydraulic brake stop (`crwl_009`) before deploying Crawler ramps & clamshell bays!
	if form == Form.CRAWLER:
		if speed_kmh > 4.0 and sfx != null:
			sfx.play_mecha_sfx("mecha_steam_vent", -2.8, 0.02, 0.88)
		_momentum_vel = Vector2.ZERO
		velocity = Vector3.ZERO
		_turn_ang_vel = 0.0
		speed_kmh = 0.0
		_turbo_active = false
		_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(-22.0, 5.0, -14.0), -global_transform.basis.x, 5)
		_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(+22.0, 5.0, -14.0),  global_transform.basis.x, 5)


func is_hq_flank_open() -> bool:
	return _hq_flank_open > 0.72


func are_crawler_bays_open() -> bool:
	return _crwl_nose_open > 0.72 and _crwl_wings_open > 0.72 and _crwl_rear_open > 0.72


func get_crawler_bay01_lift_offset() -> float:
	var lift_u := clampf(_crwl_nose_open * 1.35, 0.0, 1.0)
	var ease_l := lift_u * lift_u * (3.0 - 2.0 * lift_u)
	return -0.68 * (1.0 - ease_l)


func get_hq_b1_bay_local_pos(idx: int) -> Vector3:
	# TV-Canon `lfel_003.jpg` / `lfel_006.jpg` lineup: #05 Far-Left (+20.8) -> #04 -> #03 -> #02 -> #01 Foreground-Right (-20.8)!
	const B1_XS := [-20.8, -10.4, 0.0, +10.4, +20.8]
	return Vector3(B1_XS[clampi(idx, 0, 4)], -11.20, -6.0)


func get_crawler_bay_local_dock(idx: int) -> Vector3:
	match clampi(idx, 0, 4):
		0: return Vector3(  0.0, 4.42, -27.02) # #01 PatStriker — Center Elevated Bay #01 Lift
		1: return Vector3(+12.4, 5.18, +22.18) # #02 PatGyror   — Rear Starboard Bay #02 (VTOL)
		2: return Vector3(-12.4, 5.18, +22.18) # #03 PatRailer  — Rear Port Bay #03
		3: return Vector3(+11.5, 0.92, -26.62) # #04 PatArmor   — Front Starboard Bay #04
		4: return Vector3(-11.5, 0.92, -26.62) # #05 PatSignaler — Front Port Bay #05 (6 White Floodlights!)
	return Vector3.ZERO


func set_hq_enclosed_f3_cull(enclosed: bool) -> void:
	"""Pass 7 Zero-Visual-Loss Optimization: hide opaque outer HQ shell while inside windowless F3 DekaRoom!"""
	var tf_busy: bool = _is_transforming or (transform_director != null and (bool(transform_director.active) or bool(transform_director._qa_freeze_vfx) or bool(transform_director._qa_freeze_beat0)))
	if _hq_group != null and form == Form.HQ and not tf_busy:
		_hq_group.visible = not enclosed


func set_recall_beacon_visible(vis: bool) -> void:
	recall_beacon_active = vis
	if _recall_beacon != null:
		_recall_beacon.visible = vis


func get_airdrop_ground_world_pos() -> Vector3:
	return to_global(Vector3(-36.0, 0.08, -24.0))


func is_player_at_recall_beacon(player_global_pos: Vector3) -> bool:
	return recall_beacon_active and player_global_pos.distance_to(get_airdrop_ground_world_pos()) < 6.5


func set_bridge_walk_mode(walking: bool) -> void:
	bridge_walk_active = walking
	if walking:
		is_piloted = false
		speed_kmh = 0.0
		velocity = Vector3.ZERO
		_turbo_active = false
		_guard_active = false
		_rmb_held = false
	_sync_visuals_and_bridge()


func set_piloted(piloted: bool, keep_hq_form: bool = false) -> void:
	is_piloted = piloted
	if piloted:
		ai_wingman_enabled = false
		bridge_walk_active = false
		set_recall_beacon_visible(false)
		set_hq_upper_cutaway(false)
		if form == Form.HQ and not keep_hq_form:
			set_form(Form.ROBO, false)
		_apply_camera_mode()
	else:
		speed_kmh = 0.0
		velocity = Vector3.ZERO
		_momentum_vel = Vector2.ZERO
		_turn_ang_vel = 0.0
		_was_moving = false
		_fp_stride_t = 0.0
		_guard_active = false
		_turbo_active = false
		_shift_was_held = false
		_rmb_held = false
		_abort_all_active_weapons_and_fx()
		ai_wingman_enabled = unmanned_ai_enabled and (form == Form.ROBO)
		if ai_wingman_enabled:
			_ai_think_t = 0.15
		_sync_visuals_and_bridge()


func set_unmanned_ai(enabled: bool) -> void:
	unmanned_ai_enabled = enabled
	ai_wingman_enabled = enabled and (not is_piloted) and (form == Form.ROBO)
	if ai_wingman_enabled:
		_ai_think_t = 0.12
		_ai_mode_label = "CHIẾN ĐẤU YỂM TRỢ!"
	elif not enabled:
		_ai_guard_t = 0.0
		_ai_dodge_t = 0.0
		_ai_mode_label = "TRỰC CHIẾN"


func get_ai_mode_label() -> String:
	return _ai_mode_label


func _is_ctl() -> bool:
	return is_piloted or (ai_wingman_enabled and form == Form.ROBO)


func _build_hq_exterior_colliders() -> void:
	## 360-deg Layer-1 Exterior HQ 68m Fortress Hull + Articulated Sliding Flanks & Tread Fenders (active ONLY in Form.HQ!):
	## Eliminates walking through outer front paws, sliding flanks, red turbine shrouds & rear corners while
	## physically parting +18.5m rearward when the Launch Caverns open!
	if _hq_group == null:
		return
	_hq_ext_col_static = StaticBody3D.new()
	_hq_ext_col_static.name = "HQ_ExtHull_StaticCol"
	_hq_ext_col_static.collision_layer = 1
	_hq_ext_col_static.collision_mask = 0
	_hq_group.add_child(_hq_ext_col_static)
	var add_sb_box := func(parent_b: Node3D, nm: String, bx_c: float, by_c: float, bz_c: float, sz: Vector3) -> void:
		var cs := CollisionShape3D.new()
		cs.name = nm
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		cs.position = Vector3(-bx_c, bz_c, by_c) # Exact b2l(bx, by, bz) = (-bx, bz, by)
		parent_b.add_child(cs)
	# Full-height 360-deg front paw faces, canyon cheeks & rear monolith flush to visual hull (leaving all 3 ground doors 100% open!)
	add_sb_box.call(_hq_ext_col_static, "COL_ExtFrontPaw_R_Full",   -10.10, -22.75, 8.25, Vector3(15.50, 16.50, 1.70))
	add_sb_box.call(_hq_ext_col_static, "COL_ExtFrontPaw_L_In",     +3.82, -22.75, 8.25, Vector3(2.96,  16.50, 1.70))
	add_sb_box.call(_hq_ext_col_static, "COL_ExtFrontPaw_L_Out",   +13.90, -22.75, 8.25, Vector3(7.90,  16.50, 1.70))
	add_sb_box.call(_hq_ext_col_static, "COL_ExtCanyonCheek_R",     -2.66, -17.25, 8.25, Vector3(0.64,  16.50, 12.60))
	add_sb_box.call(_hq_ext_col_static, "COL_ExtCanyonCheek_L",     +2.66, -17.25, 8.25, Vector3(0.64,  16.50, 12.60))
	add_sb_box.call(_hq_ext_col_static, "COL_ExtRearMono_R_Full",   -10.10, +13.90, 8.25, Vector3(15.50, 16.50, 1.95))
	add_sb_box.call(_hq_ext_col_static, "COL_ExtRearMono_L_Full",   +10.10, +13.90, 8.25, Vector3(15.50, 16.50, 1.95))
	for sx in [-1.0, 1.0]:
		var tg := "L" if sx > 0.0 else "R"
		# Fixed outer front paw side cheek walls (X in [+-15.35..+-17.85], Y in [-23.60..-14.35])
		add_sb_box.call(_hq_ext_col_static, "COL_ExtPawSide_%s" % tg, sx * 16.60, -18.95, 8.25, Vector3(2.50, 16.50, 9.30))
		# Fixed front paw outer dark skirt/bumper ahead of the sliding flank seam (X in [+-17.50..+-22.50], Y in [-22.20..-14.40])
		add_sb_box.call(_hq_ext_col_static, "COL_ExtFrontSkirt_%s" % tg, sx * 20.00, -18.30, 3.80, Vector3(5.00, 7.60, 7.80))
		# Recessed Launch Cavern inner boundary walls aligned flush w/ visual HQ_Cavern_BackWall (`bx = +-12.10m` -> 5.4m true open recess!)
		add_sb_box.call(_hq_ext_col_static, "COL_ExtCavBack_%s" % tg, sx * 12.30, -0.50, 8.25, Vector3(0.46, 16.50, 25.60))
		add_sb_box.call(_hq_ext_col_static, "COL_ExtCavFront_%s" % tg, sx * 14.95, -13.35, 8.25, Vector3(5.60, 16.50, 0.56))
		add_sb_box.call(_hq_ext_col_static, "COL_ExtCavRear_%s" % tg, sx * 14.95, +12.30, 8.25, Vector3(5.60, 16.50, 0.56))
		# Rear outer monolith corner cap sealing visual rear wall (X=+-18.0, Y=+14.85) to rear flank seam
		add_sb_box.call(_hq_ext_col_static, "COL_ExtRearCorner_%s" % tg, sx * 16.70, +13.65, 8.25, Vector3(2.70, 16.50, 2.45))
		# Articulated Sliding Flank + Armored 3-Bay Tread Fender (`AnimatableBody3D`, slides +18.5m rearward on launch!)
		var ab := AnimatableBody3D.new()
		ab.name = "HQ_ExtFlankCol_%s" % tg
		ab.sync_to_physics = false
		ab.collision_layer = 1
		ab.collision_mask = 0
		_hq_group.add_child(ab)
		# Sliding lower outer white flank wall (X in [+-15.42..+-17.75], Y in [-14.38..+13.45] -> clears to Z=+4.12m when open!)
		add_sb_box.call(ab, "COL_SlideWall_%s" % tg, sx * 16.58, -0.46, 10.25, Vector3(2.36, 20.50, 27.90))
		# Sliding dark armored tread housing & 3-bay side fender strictly behind front seam (Y in [-14.35..+13.45] -> clears to Z=+4.15m with 0 invisible doorway wall!)
		add_sb_box.call(ab, "COL_SlideTread_%s" % tg, sx * 20.00, -0.45, 3.80, Vector3(5.00, 7.60, 27.80))
		if sx > 0.0:
			_hq_flank_col_l = ab
		else:
			_hq_flank_col_r = ab


func _set_hq_ext_colliders_active(on: bool) -> void:
	var lv := 1 if on else 0
	if _hq_ext_col_static != null:
		_hq_ext_col_static.collision_layer = lv
	if _hq_flank_col_l != null:
		_hq_flank_col_l.collision_layer = lv
	if _hq_flank_col_r != null:
		_hq_flank_col_r.collision_layer = lv


func _sync_visuals_and_bridge() -> void:
	var hq_walk_on := (not is_piloted) and (not _is_transforming) and (form == Form.HQ)
	if hq_interior:
		hq_interior.set_walkable_active(hq_walk_on)
	_set_hq_ext_colliders_active(hq_walk_on)
	var seated_1p := is_piloted and is_first_person
	if bridge != null:
		bridge.set_bridge_state(seated_1p, bridge_walk_active, form)
	# Hide giant exterior shell ONLY during 1P Seated Cockpit OR while walking inside Crawler/Robo bridge (so front window has 100% unobstructed city panorama!)
	var hide_ext := seated_1p or (bridge_walk_active and form != Form.HQ)
	if _exterior_root != null:
		_exterior_root.visible = not hide_ext
	var combat_busy := (_combat_anim_timer > 0.0 or _volcanic_firing or _knockdown_timer > 0.0 or _stagger_timer > 0.0 or _catch_rope_timer > 0.0 or _knee_laser_timer > 0.0 or _shoulder_laser_timer > 0.0 or _eye_laser_timer > 0.0)
	var want_robo_anim := (form == Form.ROBO) and (not _is_transforming) and (_robo_group != null and _robo_group.visible) and ((not hide_ext) or combat_busy)
	if _robo_anim != null:
		_robo_anim.active = want_robo_anim
	if _robo_anim_lod1 != null:
		_robo_anim_lod1.active = want_robo_anim and (not hide_ext)
	if not seated_1p and bridge != null:
		bridge.set_pilot_head_hidden(false)


func set_first_person(fp: bool) -> void:
	is_first_person = fp
	if is_piloted:
		_apply_camera_mode()


func toggle_cockpit_subcam() -> void:
	cockpit_cam_mode = (cockpit_cam_mode + 1) % 3
	if is_piloted and is_first_person:
		_apply_camera_mode()


func _apply_camera_mode() -> void:
	if not is_piloted:
		return
	_sync_visuals_and_bridge()
	if is_first_person and bridge != null:
		if cockpit_cam_mode == CockpitCam.HELM_EYE:
			bridge.cam_1p_helm.current = true
			bridge.set_pilot_head_hidden(true)
		elif cockpit_cam_mode == CockpitCam.COMMAND_EP44:
			bridge.cam_1p_cmd.current = true
			bridge.set_pilot_head_hidden(false)
		else:
			bridge.cam_toei_front.current = true
			bridge.set_pilot_head_hidden(false)
	else:
		_cam_3p.current = true


func set_form(new_form: int, instant: bool = false) -> void:
	var was_transforming := _is_transforming
	if was_transforming and transform_director != null:
		transform_director.cancel_sequence()
	var prev_form := form
	var tgt := clampi(new_form, Form.HQ, Form.ROBO)
	_guard_active = false
	_turbo_active = false
	_rmb_held = false
	if tgt != prev_form or instant:
		set_hq_flank_bay_open(0.0)
		set_crawler_bays_open(0.0, 0.0, 0.0, 0.0, 0.0)
	if tgt != prev_form:
		_abort_all_active_weapons_and_fx()
		_combat_anim_timer = 0.0
		_stagger_timer = 0.0
		_knockdown_timer = 0.0
	if tgt != Form.ROBO and _beam_chest_light != null:
		_beam_chest_light.light_energy = 0.0
		_beam_chest_light.visible = false
	if tgt == Form.HQ:
		for bl_s in _fx_bounce_lights:
			bl_s["dur"] = 0.0
			var bl_o := bl_s["light"] as OmniLight3D
			if bl_o != null:
				bl_o.light_energy = 0.0
				bl_o.visible = false
		if instant:
			_env_dust_list.clear()
			_env_steam_list.clear()
			if _mm_env_dust != null and _mm_env_dust.multimesh != null:
				_mm_env_dust.multimesh.visible_instance_count = 0
			if _mm_env_steam != null and _mm_env_steam.multimesh != null:
				_mm_env_steam.multimesh.visible_instance_count = 0

	if instant or prev_form == tgt or _robo_anim == null:
		_is_transforming = false
		_transform_queue.clear()
		_momentum_vel = Vector2.ZERO
		_turn_ang_vel = 0.0
		_fp_stride_t = 0.0
		_was_moving = false
		if transform_director != null:
			transform_director.cancel_sequence()
		transform_ruby_flash.emit(0.0)
		if bridge != null:
			bridge.rotation_degrees.x = 0.0
			bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.NORMAL)
		form = tgt
		_sync_form_collider()
		_is_airborne = false
		_vert_vel = 0.0
		_anchor_brake_t = 0.0
		global_position.y = 0.0
		if tgt != Form.ROBO:
			for fr_h in _beam_fan_rays: fr_h.visible = false
			for bp_h in _robo_booster_plumes: bp_h.visible = false
		if _hq_group: _hq_group.visible = (form == Form.HQ)
		if _crawler_group: _crawler_group.visible = (form == Form.CRAWLER)
		if _robo_group: _robo_group.visible = (form == Form.ROBO)
		if _robo_anim != null:
			if form == Form.ROBO:
				_robo_anim.active = true
				_play_robo_anim("AN_DekaBase_Idle_Scan", 0.0, 1.0, true)
			else:
				_robo_anim.pause()
				_robo_anim.active = false
		var spec: Dictionary = FORM_SPECS[form]
		if bridge != null:
			bridge.position = Vector3(0.0, float(spec["bridge_y"]), float(spec["bridge_z"]))
		_cam_3p_pivot.position = Vector3(0.0, float(spec["cam_ty"]), 0.0)
		cam_3p_dist = float(spec["cam_dist"])
		_sync_visuals_and_bridge()
		if was_transforming:
			if is_piloted:
				_apply_camera_mode()
			transform_finished.emit(form)
		return

	# Movie-Accurate Multi-Stage Frame-by-Frame Film Transformation Director (`dekabase_transform.glb`!)
	if transform_director != null and transform_director.has_rig():
		transform_director.sfx = sfx
		transform_director.bridge = bridge
		var from_cockpit := is_piloted or bridge_walk_active
		if transform_director.start_sequence(prev_form, tgt, from_cockpit, is_first_person):
			_is_transforming = true
			_transform_target_form = tgt
			form = tgt
			if hq_interior: hq_interior.set_walkable_active(false)
			_set_hq_ext_colliders_active(false)
			if _exterior_root != null: _exterior_root.visible = true
			if _hq_group: _hq_group.visible = false
			if _crawler_group: _crawler_group.visible = false
			if _robo_group: _robo_group.visible = false
			return

	# Fallback Legacy Multi-Stage Mechanical Sequencer
	_transform_target_form = tgt
	_transform_queue.clear()
	if prev_form == Form.HQ and tgt == Form.CRAWLER:
		_transform_queue.append({"clip": "Anim_Base_To_Crawler", "rev": false, "speed": 1.15})
	elif prev_form == Form.CRAWLER and tgt == Form.ROBO:
		_transform_queue.append({"clip": "Anim_Crawler_To_Robo", "rev": false, "speed": 1.15})
	elif prev_form == Form.HQ and tgt == Form.ROBO:
		_transform_queue.append({"clip": "Anim_Base_To_Crawler", "rev": false, "speed": 1.45})
		_transform_queue.append({"clip": "Anim_Crawler_To_Robo", "rev": false, "speed": 1.25})
	elif prev_form == Form.ROBO and tgt == Form.CRAWLER:
		_transform_queue.append({"clip": "Anim_Crawler_To_Robo", "rev": true, "speed": 1.25})
	elif prev_form == Form.CRAWLER and tgt == Form.HQ:
		_transform_queue.append({"clip": "Anim_Base_To_Crawler", "rev": true, "speed": 1.25})
	elif prev_form == Form.ROBO and tgt == Form.HQ:
		_transform_queue.append({"clip": "Anim_Crawler_To_Robo", "rev": true, "speed": 1.45})
		_transform_queue.append({"clip": "Anim_Base_To_Crawler", "rev": true, "speed": 1.35})

	form = tgt
	_is_transforming = true
	_transform_ring_cd = 0.0
	if hq_interior: hq_interior.set_walkable_active(false)
	_set_hq_ext_colliders_active(false)
	# Display the articulated 21-mesh transforming rig during the mechanical fold/unfold sequence!
	if _hq_group: _hq_group.visible = false
	if _crawler_group: _crawler_group.visible = false
	if _robo_group: _robo_group.visible = true
	var spec_t: Dictionary = FORM_SPECS[form]
	if bridge != null:
		bridge.position = Vector3(0.0, float(spec_t["bridge_y"]), float(spec_t["bridge_z"]))
	_cam_3p_pivot.position = Vector3(0.0, float(spec_t["cam_ty"]), 0.0)
	cam_3p_dist = float(spec_t["cam_dist"])
	shake_strength = 0.72
	_spawn_transform_ring(Color(0.20, 0.90, 1.0))
	if sfx:
		if tgt == Form.ROBO:
			sfx.play_voice("vo_dekabase_launch", 1.0, true)
			sfx.play_mecha_sfx("transform_crawler_robo", -0.5, 0.0)
		else:
			sfx.play_sfx("spd_siren", -3.0, 0.0)
			sfx.play_mecha_sfx("transform_base_crawler", -1.0, 0.0)
	_start_next_transform_step()
	var callout := "THU HỒI CĂN CỨ — DEKABASE HQ!!" if tgt == Form.HQ else ("BIẾN HÌNH PHÁO ĐÀI — DEKABASE CRAWLER!!" if tgt == Form.CRAWLER else "SIÊU ROBOT KHỔNG LỒ — DEKABASE ROBO!!")
	voice_line_triggered.emit("DEKABASE SYSTEM", "CHUYỂN DẠNG CƠ KHÍ: %s" % callout)


func _start_next_transform_step() -> void:
	if _transform_queue.is_empty():
		_finish_cinematic_transform()
		return
	var st: Dictionary = _transform_queue.pop_front()
	var aname := GlbLoaderUtil.resolve_anim_name(_robo_anim, str(st["clip"]))
	if aname == &"" or not _robo_anim.has_animation(aname):
		_finish_cinematic_transform()
		return
	var rev: bool = bool(st["rev"])
	var spd: float = float(st["speed"])
	var alen: float = _robo_anim.get_animation(aname).length
	_transform_step_t = (alen / maxf(0.2, spd)) + 0.05
	_robo_anim.active = true
	if _robo_anim_lod1: _robo_anim_lod1.active = true
	if rev:
		_robo_anim.play(aname, 0.06, -spd, true)
		if _robo_anim_lod1: _robo_anim_lod1.play(aname, 0.06, -spd, true)
	else:
		_robo_anim.play(aname, 0.06, spd, false)
		if _robo_anim_lod1: _robo_anim_lod1.play(aname, 0.06, spd, false)
	if sfx:
		var clip_s := str(st["clip"])
		if clip_s.find("Crawler_To_Robo") != -1:
			sfx.play_mecha_sfx("transform_crawler_robo", -1.5, 0.02)
		else:
			sfx.play_mecha_sfx("transform_base_crawler", -2.0, 0.02)
		sfx.play_mecha_sfx("mecha_hydraulic", -3.5, 0.04)
	_spawn_transform_ring(Color(1.0, 0.82, 0.22) if _transform_target_form == Form.ROBO else Color(0.20, 1.0, 0.62))


func _on_film_transform_finished(final_form: int) -> void:
	form = final_form
	_sync_form_collider()
	_is_airborne = false
	_vert_vel = 0.0
	_anchor_brake_t = 0.0
	global_position.y = 0.0
	_is_transforming = false
	_transform_queue.clear()
	if _hq_group: _hq_group.visible = (form == Form.HQ)
	if _crawler_group: _crawler_group.visible = (form == Form.CRAWLER)
	if _robo_group: _robo_group.visible = (form == Form.ROBO)
	if form == Form.ROBO and _robo_anim != null:
		_robo_anim.active = true
		_play_robo_anim("AN_DekaBase_Idle_Scan", 0.14)
	elif _robo_anim != null:
		_robo_anim.pause()
		_robo_anim.active = false
	var spec: Dictionary = FORM_SPECS[form]
	if bridge != null:
		bridge.position = Vector3(0.0, float(spec["bridge_y"]), float(spec["bridge_z"]))
		bridge.rotation_degrees.x = 0.0
		bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.NORMAL)
	_cam_3p_pivot.position = Vector3(0.0, float(spec["cam_ty"]), 0.0)
	cam_3p_dist = float(spec["cam_dist"])
	_sync_visuals_and_bridge()
	if is_piloted:
		_apply_camera_mode()
	transform_finished.emit(form)


func is_film_transform_active() -> bool:
	return _is_transforming and transform_director != null and bool(transform_director.active)


func skip_film_transform() -> void:
	if transform_director != null:
		transform_director.skip_to_end()


func toggle_film_transform_cam() -> String:
	return str(transform_director.toggle_camera_view()) if transform_director != null else ""


func toggle_film_transform_speed() -> String:
	return str(transform_director.toggle_speed_mode()) if transform_director != null else ""


func toggle_film_transform_pause() -> bool:
	return bool(transform_director.toggle_pause()) if transform_director != null else false


func is_film_transform_paused() -> bool:
	return transform_director != null and bool(transform_director.paused)


func is_film_transform_orbit_mode() -> bool:
	return transform_director != null and int(transform_director.cam_mode) == 2


func handle_film_transform_orbit(rel: Vector2) -> void:
	if transform_director != null:
		transform_director.handle_orbit_input(rel)


func handle_film_transform_zoom(dz: float) -> void:
	if transform_director != null:
		transform_director.handle_orbit_zoom(dz)


func handle_film_transform_pan_y(dy: float) -> void:
	if transform_director != null:
		transform_director.handle_orbit_pan_y(dy)


func step_film_transform_frames(delta_frames: int) -> String:
	return str(transform_director.step_frames(delta_frames)) if transform_director != null else ""


func scrub_film_transform_01(ratio_01: float) -> void:
	if transform_director != null:
		transform_director.scrub_stage_01(ratio_01)


func replay_film_transform() -> bool:
	return bool(transform_director.replay_current_sequence()) if transform_director != null else false


func get_film_transform_slate() -> String:
	return str(transform_director.get_hud_slate_text()) if transform_director != null else "2.35:1 · 30FPS"


func get_film_transform_progress() -> float:
	return float(transform_director.get_sequence_progress_01()) if transform_director != null else 0.0


func set_foot_commander_ref(cmd: Node3D) -> void:
	if transform_director != null:
		transform_director.foot_commander = cmd


func get_film_transform_labels() -> Array[String]:
	if transform_director == null:
		return ["Góc Đạo Diễn Toei", "1× Chuẩn Phim"]
	var cl: String = str(transform_director.get_hud_cam_label())
	var sl: String = str(transform_director.get_hud_speed_label())
	return [cl, sl]


func start_full_cinema_showcase() -> bool:
	## Launch the complete uncut Toei Theatrical Transformation (Beat 0 Cockpit -> HQ -> Crawler -> Mid-Cut Blackout -> Robo 88.5m!)
	if transform_director == null or not bool(transform_director.has_rig()):
		return false
	set_form(Form.HQ, true)
	transform_director.sfx = sfx
	transform_director.bridge = bridge
	if bool(transform_director.start_sequence(Form.HQ, Form.ROBO, true, false)):
		_is_transforming = true
		_transform_target_form = Form.ROBO
		form = Form.ROBO
		if hq_interior: hq_interior.set_walkable_active(false)
		_set_hq_ext_colliders_active(false)
		if _exterior_root != null: _exterior_root.visible = true
		if _hq_group: _hq_group.visible = false
		if _crawler_group: _crawler_group.visible = false
		if _robo_group: _robo_group.visible = false
		return true
	return false


func jump_film_transform_chapter(ch_idx: int) -> String:
	if transform_director != null:
		return str(transform_director.jump_to_chapter(ch_idx))
	return ""


func set_transform_qa_beat(beat_id: String) -> void:
	_prewarm_frames = 0
	_is_transforming = false
	_transform_queue.clear()
	if hq_interior: hq_interior.set_walkable_active(false)
	_set_hq_ext_colliders_active(false)
	if beat_id == "tf_hero_tiltup":
		if bridge != null: bridge.visible = false
		if transform_director != null:
			transform_director.clear_vfx()
			transform_director.active = false
			transform_director.visible = true
			transform_director._rig_node.visible = false
			transform_director._spawn_dust_burst(Vector3(0.0, 2.2, 0.0), 16, 26.0, 11.0)
			transform_director._spawn_dust_burst(Vector3(-18.0, 3.8, -26.0), 10, 18.0, 7.2)
			transform_director._spawn_dust_burst(Vector3( 18.0, 3.8, -26.0), 10, 18.0, 7.2)
			transform_director._spawn_debris_burst(Vector3(0.0, 2.5, -28.0), 22, 24.0)
			transform_director._step_puffs(0.28)
			transform_director._qa_freeze_vfx = true
			# Full completed heroic C8 `uvfa_030` frame showing raised +1.35m Anubian head + S.P.D shoulders + 24K gold chest + emerald knees + lower limestone dust!
			transform_director._step_hero_tiltup_camera(1.0)
			transform_director._cam_dir.current = true
		if _exterior_root != null: _exterior_root.visible = true
		if _hq_group: _hq_group.visible = false
		if _crawler_group: _crawler_group.visible = false
		if _robo_group: _robo_group.visible = true
		_play_robo_anim("AN_DekaBase_Idle_Scan", 0.0)
		return
	if _exterior_root != null: _exterior_root.visible = (beat_id != "tf_beat0_cockpit" and beat_id != "tf_cinema_mid_blackout" and beat_id != "tf_p6_bridge_surge")
	if _hq_group: _hq_group.visible = false
	if _crawler_group: _crawler_group.visible = false
	if _robo_group: _robo_group.visible = false
	if transform_director != null:
		transform_director.bridge = bridge
		transform_director.set_qa_beat(beat_id)


func _finish_cinematic_transform() -> void:
	_is_transforming = false
	_sync_form_collider()
	_is_airborne = false
	_vert_vel = 0.0
	_anchor_brake_t = 0.0
	global_position.y = 0.0
	_transform_queue.clear()
	if _hq_group: _hq_group.visible = (form == Form.HQ)
	if _crawler_group: _crawler_group.visible = (form == Form.CRAWLER)
	if _robo_group: _robo_group.visible = (form == Form.ROBO)
	if sfx:
		sfx.play_mecha_sfx("transform_lock_clank", -0.5, 0.02)
		sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.04)
	if form == Form.ROBO and _robo_anim != null:
		_combat_anim_timer = 1.55
		_play_robo_anim("AN_DekaBase_Landing_Heavy", 0.10, 1.0, true)
		shake_strength = maxf(shake_strength, 0.92)
		if sfx: sfx.play_mecha_sfx("mecha_step", 0.5, 0.02, 0.88)
		_spawn_ground_shockwave(global_position + Vector3(0.0, 1.0, 0.0), Color(0.88, 0.84, 0.74), 4.8)
	_sync_visuals_and_bridge()
	if is_piloted:
		_apply_camera_mode()
	_spawn_transform_ring(Color(0.28, 0.96, 1.0))
	voice_line_triggered.emit("DEKABASE SYSTEM", "Hoàn tất chuyển dạng: %s!" % FORM_SPECS[form]["name"])
	transform_finished.emit(form)


func set_transform_qa_pose(clip_name: String, progress_01: float) -> void:
	_is_transforming = false
	_transform_queue.clear()
	if _hq_group: _hq_group.visible = false
	if _crawler_group: _crawler_group.visible = false
	if _robo_group: _robo_group.visible = true
	if hq_interior: hq_interior.set_walkable_active(false)
	if _robo_anim != null:
		var aname := GlbLoaderUtil.resolve_anim_name(_robo_anim, clip_name)
		if aname != &"":
			_robo_anim.play(aname, 0.0)
			var alen := _robo_anim.get_animation(aname).length
			_robo_anim.seek(clampf(progress_01, 0.0, 1.0) * alen, true)
			_robo_anim.pause()
	_spawn_transform_ring(Color(0.22, 0.92, 1.0), true)


func _spawn_transform_ring(col: Color = Color(0.20, 0.90, 1.0), qa_hold: bool = false) -> void:
	if _mesh_transform_ring == null:
		_mesh_transform_ring = TorusMesh.new()
		_mesh_transform_ring.inner_radius = 23.0
		_mesh_transform_ring.outer_radius = 26.2
	var r := MeshInstance3D.new()
	r.mesh = _mesh_transform_ring; r.position = Vector3(0.0, 36.0 if qa_hold else 14.0, 0.0)
	var mat := _mk_emit_mat(col, col, 4.8, 0.85)
	r.material_override = mat; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(r)
	if qa_hold:
		r.scale = Vector3(1.25, 1.0, 1.25)
		return
	var tw := r.create_tween()
	tw.tween_property(r, "position:y", 78.0, 0.65)
	tw.parallel().tween_property(r, "scale", Vector3(1.50, 1.0, 1.50), 0.65)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.65)
	tw.tween_callback(r.queue_free)


func is_cockpit_red_light_on() -> bool:
	return alert_active or (bridge != null and bridge.red_light_on)


func toggle_cockpit_red_light() -> bool:
	var next_on := not is_cockpit_red_light_on()
	alert_active = next_on
	if bridge != null:
		bridge.set_red_light(next_on)
	if next_on:
		_alert_siren_cd = 8.0
		if sfx:
			sfx.play_sfx("spd_siren", -2.5, 0.0)
		voice_line_triggered.emit("ĐÈN ĐỎ BUỒNG LÁI DEKABASE [B / Z]", "Đèn Đỏ Báo Động Buồng Lái DekaBase: ĐÃ BẬT! (Bấm [B], [Z] hoặc nút ĐÈN ĐỎ để tắt)")
	else:
		_alert_siren_cd = 0.0
		if sfx:
			sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.92)
		voice_line_triggered.emit("ĐÈN ĐỎ BUỒNG LÁI DEKABASE [B / Z]", "Đèn Đỏ Buồng Lái DekaBase: ĐÃ TẮT — Trở về ánh sáng tuần tra tiêu chuẩn.")
	return next_on


func toggle_alert() -> void:
	alert_active = not alert_active
	if bridge != null:
		bridge.set_red_light(alert_active)
	if alert_active:
		_alert_siren_cd = 8.0
		if sfx:
			sfx.play_sfx("spd_siren", -1.5, 0.0)
			sfx.play_voice("vo_hq_evac_jp", 0.5, true)
		voice_line_triggered.emit("LOA PHÁT THANH S.P.D.", "CẢNH BÁO KHẨN CẤP! Toàn bộ nhân viên căn cứ lập tức sơ tán!")
	else:
		_alert_siren_cd = 0.0
		if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0)
		voice_line_triggered.emit("DEKABASE SYSTEM", "Đã tắt báo động — Trở về trạng thái tuần tra bình thường.")


func toggle_auto_turret() -> bool:
	auto_turret_enabled = not auto_turret_enabled
	if sfx: sfx.play_sfx("hq_console_beep", -4.0, 0.0)
	voice_line_triggered.emit("AI THÁP PHÁO S.P.D.", "Hệ thống Tháp Pháo Tự Động Yểm Trợ: %s!" % ("ĐÃ BẬT" if auto_turret_enabled else "ĐÃ TẮT"))
	return auto_turret_enabled


func _build_mecha_police_lights() -> void:
	## Deep Cinema-Grade S.P.D. Police Sirens, Rotating Volumetric Cones, Searchlights & Armor Rim Lights across ALL 3 Forms:
	##   1) Form HQ (68.0m): 6 Rooftop/Wing Patolamps + 2 Giant 8-Spoke Side Siren Wheels + 2 Sky Searchlights + Entry Doorway Patrol Strobes
	##   2) Form Crawler (81.8m): 4 Roof/Hood Patolamps + 2 Massive 64m Headlight Cones + Rear Tailbar Strobes + Emerald Turret Glows + Side Wheels
	##   3) Form Robo (88.5m, 100% Bone-Attached!): Ear-Pod Twin Giant Sirens + Ruby Visor Glints + Shoulder Blue/Red Patolamps + Chest Gold Reactor
	##      & Sweeping Searchlights + Emerald Knee Beacons + Ankle 8-Spoke Siren Wheels + Alternating Red/Blue Dynamic Armor OmniLights!

	# === FORM 1: DEKABASE HQ (68.0m) ===
	if _hq_group != null:
		_police_rig_hq = SpdPoliceLightKit.PoliceLightRig.new()
		_police_rig_hq.collect_ruby_dome_materials(_hq_group)
		var hq_fx := Node3D.new(); hq_fx.name = "HQ_PoliceLightingRig"
		_hq_group.add_child(hq_fx)
		# Front Brow Rooftop Twin Rotating Red/Blue Patolamps (exact CAD coords: (±7.2, 55.6, -3.4))
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3(-7.2, 55.6, -3.4), SpdPoliceLightKit.COL_POLICE_RED,  2.1, 34.0, 6.2,  4.8, 0.0, false, 1400.0, -5.0, 0.34, 6.8, true)
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3( 7.2, 55.6, -3.4), SpdPoliceLightKit.COL_POLICE_BLUE, 2.1, 34.0, 6.2, -4.8, 1.6, false, 1400.0, -5.0, 0.34, 6.8, true)
		# Rear Rooftop Twin Rotating Red/Blue Patolamps (exact CAD coords: (±8.2, 55.7, +11.2))
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3(-8.2, 55.7, 11.2), SpdPoliceLightKit.COL_POLICE_BLUE, 2.0, 28.0, 5.4, -5.2, 0.8, false, 1400.0, -4.0, 0.30, 5.8, true)
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3( 8.2, 55.7, 11.2), SpdPoliceLightKit.COL_POLICE_RED,  2.0, 28.0, 5.4,  5.2, 2.4, false, 1400.0, -4.0, 0.30, 5.8, true)
		# Giant Side-Wing Multi-Bulb Patolamp Bars (centered on exact ruby domes: (±21.1, 39.7, -10.6), matching physical crimson!)
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3(-21.1, 39.7, -10.6), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 26.0, 4.6,  5.6, 0.4, false, 1200.0, -6.0, 0.24, 5.2, true)
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3( 21.1, 39.7, -10.6), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 26.0, 4.6, -5.6, 2.0, false, 1200.0, -6.0, 0.24, 5.2, true)
		for bi in [-2.2, 0.0, 2.2]:
			_police_rig_hq.add_strobe_glint(hq_fx, Vector3(-21.2, 39.1, -10.6 + bi), SpdPoliceLightKit.COL_POLICE_RED, Vector2(4.4, 2.2), 3.6, 7.6, float(bi) * 0.14, 0, 1000.0)
			_police_rig_hq.add_strobe_glint(hq_fx, Vector3( 21.2, 39.1, -10.6 + bi), SpdPoliceLightKit.COL_POLICE_RED, Vector2(4.4, 2.2), 3.6, 7.6, 0.5 + float(bi) * 0.14, 0, 1000.0)
		# Giant 8-Spoke Side Siren Wheels (exact CAD coords: (±24.2, 12.4, +5.4)) + Red Asphalt Bounce Pools
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3(-24.2, 12.4, 5.4), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 24.0, 4.8,  6.2, 0.0, false, 1100.0, -8.0, 0.24, 4.8, true)
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3( 24.2, 12.4, 5.4), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 24.0, 4.8, -6.2, 1.5, false, 1100.0, -8.0, 0.24, 4.8, true)
		_police_rig_hq.add_ground_pool(hq_fx, Vector3(-26.5, 0.14, 5.4), SpdPoliceLightKit.COL_POLICE_RED, 16.5, 0.34, 7.2, 0.0, Color(0, 0, 0, 0), 800.0)
		_police_rig_hq.add_ground_pool(hq_fx, Vector3( 26.5, 0.14, 5.4), SpdPoliceLightKit.COL_POLICE_RED, 16.5, 0.34, 7.2, 0.5, Color(0, 0, 0, 0), 800.0)
		# Upper Brow-Ledge Outward Skyward S.P.D. Searchlights (never cross the front solar windows!)
		_police_rig_hq.add_searchlight_cone(hq_fx, Vector3(-9.4, 51.4, -18.2), Vector3(38.0,  26.0, 0.0), SpdPoliceLightKit.COL_SPD_CYAN,    62.0, 6.4, 0.16, 2.2, 12.0, 0.68, 0.0, 1400.0)
		_police_rig_hq.add_searchlight_cone(hq_fx, Vector3( 9.4, 51.4, -18.2), Vector3(38.0, -26.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 62.0, 6.4, 0.16, 2.2, 12.0, 0.68, 2.6, 1400.0)
		# Front Personnel Entry Station Doorway Police Lamps (welcomes DekaMaster at spawn!)
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3(-11.2, 4.4, -13.6), SpdPoliceLightKit.COL_POLICE_RED,  0.48, 8.5, 1.8,  7.2, 0.0, true, 320.0, -12.0, 0.28, 1.9, true)
		_police_rig_hq.add_rotating_beacon(hq_fx, Vector3( -4.2, 4.4, -13.6), SpdPoliceLightKit.COL_POLICE_BLUE, 0.48, 8.5, 1.8, -7.2, 1.5, true, 320.0, -12.0, 0.28, 1.9, true)
		_police_rig_hq.add_ground_pool(hq_fx, Vector3(-7.6, 0.10, -14.8), SpdPoliceLightKit.COL_POLICE_RED, 7.5, 0.26, 7.6, 0.0, SpdPoliceLightKit.COL_POLICE_BLUE, 280.0)
		# 2 Budgeted Dynamic Real OmniLights casting Red/Blue patrol bounce onto HQ facade & Hub Plaza
		_police_rig_hq.add_dynamic_omni(hq_fx, Vector3(-20.0, 44.0, -14.0), SpdPoliceLightKit.COL_POLICE_RED,  10.5, 78.0, 7.2, 0.0, SpdPoliceLightKit.COL_POLICE_BLUE)
		_police_rig_hq.add_dynamic_omni(hq_fx, Vector3( 20.0, 44.0, -14.0), SpdPoliceLightKit.COL_POLICE_BLUE, 10.5, 78.0, 7.2, 0.5, SpdPoliceLightKit.COL_POLICE_RED)

	# === FORM 2: DEKABASE CRAWLER (81.84m) ===
	if _crawler_group != null:
		_police_rig_crawler = SpdPoliceLightKit.PoliceLightRig.new()
		_police_rig_crawler.collect_ruby_dome_materials(_crawler_group)
		var cr_fx := Node3D.new(); cr_fx.name = "Crawler_PoliceLightingRig"
		_crawler_group.add_child(cr_fx)
		# DogHead Roof Wing Deck Patolamps (seated flush at Y=32.0m!) + Front Hood Brow Patolamps (flush at Y=29.2, Z=-23.4!)
		_police_rig_crawler.add_rotating_beacon(cr_fx, Vector3(-7.6, 32.0, -14.2), SpdPoliceLightKit.COL_POLICE_RED,  1.9, 34.0, 5.6,  5.6, 0.0, true, 1400.0, -4.0, 0.26, 5.6, true)
		_police_rig_crawler.add_rotating_beacon(cr_fx, Vector3( 7.6, 32.0, -14.2), SpdPoliceLightKit.COL_POLICE_BLUE, 1.9, 34.0, 5.6, -5.6, 1.5, true, 1400.0, -4.0, 0.26, 5.6, true)
		_police_rig_crawler.add_rotating_beacon(cr_fx, Vector3(-10.8, 29.2, -23.4), SpdPoliceLightKit.COL_POLICE_BLUE, 1.6, 26.0, 4.6, -6.4, 0.6, true, 1200.0, -6.0, 0.24, 4.8, true)
		_police_rig_crawler.add_rotating_beacon(cr_fx, Vector3( 10.8, 29.2, -23.4), SpdPoliceLightKit.COL_POLICE_RED,  1.6, 26.0, 4.6,  6.4, 2.1, true, 1200.0, -6.0, 0.24, 4.8, true)
		# Twin Massive 64m Crawler Headlight Searchlight Cones (-Z forward, translucent Tokusatsu shafts!)
		_police_rig_crawler.add_searchlight_cone(cr_fx, Vector3(-11.2, 10.6, -40.8), Vector3(-4.0,  2.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 64.0, 7.6, 0.19, 3.6, 4.0, 0.9, 0.0, 1400.0)
		_police_rig_crawler.add_searchlight_cone(cr_fx, Vector3( 11.2, 10.6, -40.8), Vector3(-4.0, -2.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 64.0, 7.6, 0.19, 3.6, 4.0, 0.9, 3.1, 1400.0)
		# Rear Tailbar Red/Blue High-Speed Strobe Lightbars + Emerald 4x4 Turret Laser Glows + Side Siren Wheels
		_police_rig_crawler.add_rotating_beacon(cr_fx, Vector3(-11.6, 28.2, 38.6), SpdPoliceLightKit.COL_POLICE_RED,  1.6, 26.0, 5.0,  6.4, 0.2, false, 1200.0, -5.0, 0.32, 6.2, true)
		_police_rig_crawler.add_rotating_beacon(cr_fx, Vector3( 11.6, 28.2, 38.6), SpdPoliceLightKit.COL_POLICE_BLUE, 1.6, 26.0, 5.0, -6.4, 1.8, false, 1200.0, -5.0, 0.32, 6.2, true)
		_police_rig_crawler.add_strobe_glint(cr_fx, Vector3(-10.8, 34.2, 18.0), SpdPoliceLightKit.COL_EMERALD_LAS, Vector2(6.5, 3.2), 4.6, 4.8, 0.0, 1, 1100.0)
		_police_rig_crawler.add_strobe_glint(cr_fx, Vector3( 10.8, 34.2, 18.0), SpdPoliceLightKit.COL_EMERALD_LAS, Vector2(6.5, 3.2), 4.6, 4.8, 1.5, 1, 1100.0)
		_police_rig_crawler.add_rotating_beacon(cr_fx, Vector3(-23.0, 12.2, 19.5), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 26.0, 5.2,  6.6, 0.0, false, 1100.0, -8.0, 0.34, 7.0, true)
		_police_rig_crawler.add_rotating_beacon(cr_fx, Vector3( 23.0, 12.2, 19.5), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 26.0, 5.2, -6.6, 1.5, false, 1100.0, -8.0, 0.34, 7.0, true)
		# Asphalt Headlight & Siren Bounce Pools
		_police_rig_crawler.add_ground_pool(cr_fx, Vector3(0.0, 0.14, -52.0), SpdPoliceLightKit.COL_XENON_WHITE, 26.0, 0.28, 2.0, 0.0, Color(0, 0, 0, 0), 800.0)
		_police_rig_crawler.add_ground_pool(cr_fx, Vector3(-24.0, 0.14, 18.0), SpdPoliceLightKit.COL_POLICE_RED, 16.0, 0.34, 7.2, 0.0, SpdPoliceLightKit.COL_POLICE_BLUE, 800.0)
		_police_rig_crawler.add_ground_pool(cr_fx, Vector3( 24.0, 0.14, 18.0), SpdPoliceLightKit.COL_POLICE_BLUE, 16.0, 0.34, 7.2, 0.5, SpdPoliceLightKit.COL_POLICE_RED, 800.0)
		# 2 Dynamic OmniLights + 1 Forward Headlight SpotLight (active ONLY in Crawler form — balanced so white nose stays crisp metallic white!)
		_police_rig_crawler.add_dynamic_omni(cr_fx, Vector3(-16.0, 34.0, -16.0), SpdPoliceLightKit.COL_POLICE_RED,  7.8, 72.0, 7.6, 0.0, SpdPoliceLightKit.COL_POLICE_BLUE)
		_police_rig_crawler.add_dynamic_omni(cr_fx, Vector3( 16.0, 34.0, -16.0), SpdPoliceLightKit.COL_POLICE_BLUE, 7.8, 72.0, 7.6, 0.5, SpdPoliceLightKit.COL_POLICE_RED)
		_police_rig_crawler.add_dynamic_spot(cr_fx, Vector3(0.0, 14.0, -40.0), Vector3(-10.0, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 12.0, 120.0, 42.0)

	# === FORM 3: DEKABASE ROBO (88.5m — 100% BONE-ATTACHED TO _robo_skel!) ===
	if _robo_group != null and _robo_skel != null:
		_police_rig_robo = SpdPoliceLightKit.PoliceLightRig.new()
		_police_rig_robo.collect_ruby_dome_materials(_robo_group)
		# 1) Head Ear-Pod Giant Blood-Ruby Rotating Police Sirens (exact GLB ear dome coords: (±7.80, 81.85, +2.44)) + Ruby Visor Eyes + Forehead Blue Beacon!
		var hd_anc := SpdPoliceLightKit.attach_bone_aligned(self, _robo_skel, "Bone_Robo_Head", Vector3(0.0, 80.15, 2.55))
		_police_rig_robo.add_rotating_beacon(hd_anc, Vector3(-7.80, 1.70, -0.10), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 14.0, 3.2,  6.2, 0.0, false, 1400.0, 14.0, 0.14, 2.6, false)
		_police_rig_robo.add_rotating_beacon(hd_anc, Vector3( 7.80, 1.70, -0.10), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 14.0, 3.2, -6.2, 1.6, false, 1400.0, 14.0, 0.14, 2.6, false)
		# Ruby Visor Eye Anamorphic Optical Glints (proud of visor Z=-4.75 -> world Z=-4.90!) + Forehead Crown S.P.D. Police Blue Beacon!
		_police_rig_robo.add_strobe_glint(hd_anc, Vector3(-1.90, 3.85, -7.45), SpdPoliceLightKit.COL_POLICE_RED,  Vector2(4.0, 1.35), 4.2, 3.4, 0.0, 1, 1100.0)
		_police_rig_robo.add_strobe_glint(hd_anc, Vector3( 1.90, 3.85, -7.45), SpdPoliceLightKit.COL_POLICE_RED,  Vector2(4.0, 1.35), 4.2, 3.4, 0.3, 1, 1100.0)
		_police_rig_robo.add_rotating_beacon(hd_anc, Vector3(0.0, 7.6, -4.6), SpdPoliceLightKit.COL_POLICE_BLUE, 1.15, 16.0, 3.4, 5.4, 0.8, true, 1300.0, 16.0, 0.16, 2.6, false)
		# 2) Twin Giant Shoulder Crest S.P.D. Rotating Police Patolamps (single upward +18° sky cone — NEVER shoots downward across open chest wings!)
		var sh_l := SpdPoliceLightKit.attach_bone_aligned(self, _robo_skel, "Bone_Shoulder_L", Vector3(-18.5, 78.2, 0.0))
		var sh_r := SpdPoliceLightKit.attach_bone_aligned(self, _robo_skel, "Bone_Shoulder_R", Vector3( 18.5, 78.2, 0.0))
		_police_rig_robo.add_rotating_beacon(sh_l, Vector3(-2.0, 4.4, -1.5), SpdPoliceLightKit.COL_POLICE_BLUE, 1.80, 16.0, 3.2, -5.8, 1.6, true, 1400.0, 18.0, 0.14, 2.4, false)
		_police_rig_robo.add_rotating_beacon(sh_r, Vector3( 2.0, 4.4, -1.5), SpdPoliceLightKit.COL_POLICE_RED,  1.80, 16.0, 3.2,  5.8, 0.0, true, 1400.0, 18.0, 0.14, 2.4, false)
		_police_rig_robo.add_strobe_glint(sh_l, Vector3(-4.2, 0.8, -6.9), SpdPoliceLightKit.COL_POLICE_BLUE, Vector2(3.6, 1.7), 3.6, 3.4, 0.5, 0, 1200.0)
		_police_rig_robo.add_strobe_glint(sh_r, Vector3( 4.2, 0.8, -6.9), SpdPoliceLightKit.COL_POLICE_RED,  Vector2(3.6, 1.7), 3.6, 3.4, 0.0, 0, 1200.0)
		# 3) Chest v7 Direct DX 24K Gold Reactor Core Accent (Y=60.88m) + Twin Sweeping S.P.D. Collar Searchlights (aligned to DX collar housings!)
		var ch_anc := SpdPoliceLightKit.attach_bone_aligned(self, _robo_skel, "Bone_Torso_Upper", Vector3(0.0, 60.88, 0.0))
		_police_rig_robo.add_strobe_glint(ch_anc, Vector3(0.0, 0.0, -20.45), SpdPoliceLightKit.COL_GOLD_REACTOR, Vector2(3.8, 1.8), 2.8, 1.30, 0.0, 1, 1200.0)
		_police_rig_robo.add_searchlight_cone(ch_anc, Vector3(-6.4, 14.9, -10.2), Vector3(-12.0, -8.0, 0.0), SpdPoliceLightKit.COL_SPD_CYAN,    50.0, 5.8, 0.16, 2.2, 16.0, 0.85, 0.0, 1300.0)
		_police_rig_robo.add_searchlight_cone(ch_anc, Vector3( 6.4, 14.9, -10.2), Vector3(-12.0,  8.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 50.0, 5.8, 0.16, 2.2, 16.0, 0.85, 2.8, 1300.0)
		# 4) Twin Emerald Knee Cannon Targeting Beacons (v6 direct DX knee pod front face: (±10.22, 26.78, -17.65)!)
		var kn_l := SpdPoliceLightKit.attach_bone_aligned(self, _robo_skel, "Bone_Knee_Cannon_L", Vector3(-10.22, 26.78, -17.65))
		var kn_r := SpdPoliceLightKit.attach_bone_aligned(self, _robo_skel, "Bone_Knee_Cannon_R", Vector3( 10.22, 26.78, -17.65))
		_police_rig_robo.add_strobe_glint(kn_l, Vector3(0.0, 0.0, -0.22), SpdPoliceLightKit.COL_EMERALD_LAS, Vector2(4.4, 2.4), 4.0, 4.6, 0.0, 1, 1100.0)
		_police_rig_robo.add_strobe_glint(kn_r, Vector3(0.0, 0.0, -0.22), SpdPoliceLightKit.COL_EMERALD_LAS, Vector2(4.4, 2.4), 4.0, 4.6, 1.5, 1, 1100.0)
		# 5) Twin Ankle 12-Tooth Ruby Siren Wheels (proud +0.30m outside DX wheel hub nut |X|=19.89 -> ±20.19, Y=6.43, Z=+1.16!) + Ground Pools!
		var ft_l := SpdPoliceLightKit.attach_bone_aligned(self, _robo_skel, "Bone_Leg_Lower_L", Vector3(-10.77, 6.43, 1.16))
		var ft_r := SpdPoliceLightKit.attach_bone_aligned(self, _robo_skel, "Bone_Leg_Lower_R", Vector3( 10.77, 6.43, 1.16))
		_police_rig_robo.add_rotating_beacon(ft_l, Vector3(-9.42, 0.0, 0.0), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 24.0, 5.2,  6.4, 0.0, false, 1100.0, -8.0, 0.34, 7.0, true)
		_police_rig_robo.add_rotating_beacon(ft_r, Vector3( 9.42, 0.0, 0.0), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 24.0, 5.2, -6.4, 1.5, false, 1100.0, -8.0, 0.34, 7.0, true)
		var rb_ground := Node3D.new(); rb_ground.name = "Robo_PoliceGroundPools"
		_robo_group.add_child(rb_ground)
		_police_rig_robo.add_ground_pool(rb_ground, Vector3(-10.8, 0.14, -4.0), SpdPoliceLightKit.COL_POLICE_RED,  18.0, 0.32, 7.2, 0.0, SpdPoliceLightKit.COL_POLICE_BLUE, 800.0)
		_police_rig_robo.add_ground_pool(rb_ground, Vector3( 10.8, 0.14, -4.0), SpdPoliceLightKit.COL_POLICE_BLUE, 18.0, 0.32, 7.2, 0.5, SpdPoliceLightKit.COL_POLICE_RED,  800.0)
		# 6) 2 Budgeted Dynamic Real OmniLights on Robo (tightened 52-56m cluster radii -> crisp armor rim without overlapping 160m skyline!)
		_police_rig_robo.add_dynamic_omni(hd_anc, Vector3(0.0, 4.0, -10.0), SpdPoliceLightKit.COL_POLICE_RED,  7.8, 52.0, 7.8, 0.0, SpdPoliceLightKit.COL_POLICE_BLUE)
		_police_rig_robo.add_dynamic_omni(ch_anc, Vector3(0.0, 6.0, -22.5), SpdPoliceLightKit.COL_POLICE_BLUE, 7.2, 56.0, 7.8, 0.5, SpdPoliceLightKit.COL_POLICE_RED)

	# Ensure inactive forms' real dynamic lights start disabled cleanly!
	if _police_rig_crawler != null: _police_rig_crawler.set_real_lights_enabled(false)
	if _police_rig_robo != null: _police_rig_robo.set_real_lights_enabled(false)


func _step_mecha_police_lights(delta: float) -> void:
	var ext_vis := (_exterior_root != null and _exterior_root.visible) and not _is_transforming
	var boost := (1.0 if (alert_active or police_overdrive) else 0.0) + (0.45 if (_volcanic_firing or _barrage_shots_left > 0 or _shoulder_laser_timer > 0.0) else 0.0)
	if _police_rig_hq != null:
		var hq_on := ext_vis and _hq_group != null and _hq_group.visible
		if hq_on:
			# Disable shadowless 78m exterior OmniLights while camera is indoors (F1..F5/Cockpit) -> 0.0% red/blue wall bleed!
			_police_rig_hq.step(delta, _time, boost, env_night_factor, not camera_indoors, true)
		else:
			_police_rig_hq.set_real_lights_enabled(false)
	if _police_rig_crawler != null:
		var cr_on := ext_vis and _crawler_group != null and _crawler_group.visible
		if cr_on:
			_police_rig_crawler.step(delta, _time, boost, env_night_factor, true, true)
		else:
			_police_rig_crawler.set_real_lights_enabled(false)
	if _police_rig_robo != null:
		var rb_on := ext_vis and _robo_group != null and _robo_group.visible
		if rb_on:
			_police_rig_robo.step(delta, _time, boost, env_night_factor, true, true)
		else:
			_police_rig_robo.set_real_lights_enabled(false)


var _freelook_override := false


func is_freelook_held() -> bool:
	return _freelook_override or Input.is_key_pressed(KEY_ALT)


func handle_mouse_motion(rel: Vector2) -> void:
	if not is_piloted:
		return
	_cam_orbit_idle_t = 0.0
	var alt_fl := is_freelook_held()
	if is_first_person:
		var lim_y := deg_to_rad(130.0) if alt_fl else 0.78
		var lim_p_lo := -0.82 if alt_fl else -0.42
		var lim_p_hi := 0.92 if alt_fl else 0.42
		_cockpit_look_yaw = clampf(_cockpit_look_yaw - rel.x * (0.0028 if alt_fl else 0.0022), -lim_y, lim_y)
		_cockpit_look_pitch = clampf(_cockpit_look_pitch - rel.y * (0.0024 if alt_fl else 0.0020), lim_p_lo, lim_p_hi)
	else:
		cam_yaw -= rel.x * (0.0034 if alt_fl else 0.0030)
		cam_pitch = clampf(cam_pitch - rel.y * (0.0028 if alt_fl else 0.0024), -1.08 if alt_fl else -0.82, 0.68 if alt_fl else 0.38)


func handle_zoom(delta_dist: float) -> void:
	if not is_piloted or is_first_person:
		return
	cam_3p_dist = clampf(cam_3p_dist + delta_dist * 12.0, 72.0, 340.0)


func _has_super_armor() -> bool:
	if form != Form.ROBO:
		return false
	if _volcanic_firing or _guard_active:
		return true
	if _combat_anim_timer > 0.0:
		var an := String(_cur_robo_anim)
		return (
			an.begins_with("AN_DekaBase_Double_Hammer")
			or an.begins_with("AN_DekaBase_Heavy_Stomp_Quake")
			or an.begins_with("AN_DekaBase_Power_Roar")
			or an.begins_with("AN_DekaBase_Shield_Bash")
			or an.begins_with("AN_DekaBase_Head_Butt_Ram")
			or an.begins_with("AN_DekaBase_Knee_Drop_Brace")
			or an.begins_with("AN_DekaBase_Full_Burst_AllOut")
			or an.begins_with("AN_DekaBase_VolcanicBuster")
			or an.begins_with("AN_DekaBase_Low_Sweep_Kick")
		)
	return false


func _consume_counter_mult() -> float:
	if _counter_buff_timer > 0.0:
		_counter_buff_timer = 0.0
		return 1.35
	return 1.0


func _buffer_combat_action(action_id: String) -> void:
	_buffered_action = action_id
	_buffered_timer = 0.26


func _flush_buffered_action() -> void:
	if _buffered_action == "" or _buffered_timer <= 0.0 or not is_piloted:
		return
	if _knockdown_timer > 0.0 or _volcanic_firing or _stagger_timer > 0.30:
		return
	var act := _buffered_action
	if act == "primary" and _cannon_cd > 0.0:
		return
	if act == "special_q" and _q_cd > 0.0:
		return
	if act == "knee_laser" and (_knee_laser_timer > 0.0 or _knee_cd > 0.05):
		return
	if act == "shoulder_cannon" and (_shoulder_laser_timer > 0.0 or _shoulder_cd > 0.05):
		return
	if act == "eye_laser" and (_eye_laser_timer > 0.0 or _eye_cd > 0.05):
		return
	if act == "double_hammer" and _hammer_cd > 0.05:
		return
	if act == "low_sweep_kick" and _kick_cd > 0.05:
		return
	if act == "heavy_stomp" and _stomp_cd > 0.05:
		return
	if act == "power_roar" and _roar_cd > 0.05:
		return
	if act == "catch_rope" and _catch_rope_cd > 0.05:
		return
	_buffered_action = ""
	_buffered_timer = 0.0
	match act:
		"primary": trigger_primary_fire()
		"special_q": trigger_form_special_q()
		"ultimate_r": trigger_form_ultimate_r()
		"knee_laser": trigger_robo_knee_laser()
		"shoulder_cannon": trigger_robo_shoulder_cannon()
		"eye_laser": trigger_robo_eye_laser()
		"double_hammer": trigger_robo_double_hammer()
		"low_sweep_kick": trigger_robo_low_sweep_kick()
		"heavy_stomp": trigger_robo_heavy_stomp_quake()
		"shield_bash": trigger_robo_shield_bash()
		"headbutt": trigger_robo_head_butt_ram()
		"power_roar": trigger_robo_power_roar()
		"full_burst": trigger_robo_full_burst_allout()
		"catch_rope": trigger_robo_catch_rope()


func set_rmb_held(held: bool) -> void:
	## Unified Right Mouse Button (RMB) combat skill across ALL 3 DekaBase forms (NEVER switches camera!):
	## - Form 3 ROBO (88.5M): Hold RMB = Anubicium Hex Shield Guard (<=0.48s = 0 DMG Perfect Guard);
	##   Quick Tap RMB (<=0.28s without blocking a hit) = Instant Armored Shield Bash counter-attack!
	## - Form 2 CRAWLER (82M): Hold RMB = Turbo Ram 165 km/h afterburner surge!
	## - Form 1 HQ (68M): Tap RMB = Aegis Dome Shield (or rapid Armor Repair pulse if Aegis cooling)!
	if not is_piloted or _is_transforming:
		_rmb_held = false
		return
	if held:
		_rmb_held = true
		_rmb_press_time = _time
		_guard_blocked_this_hold = false
		if form == Form.ROBO:
			set_guard_held(true, true)
		elif form == Form.CRAWLER:
			set_guard_held(true, true)
		elif form == Form.HQ:
			if _aegis_timer <= 0.0 and _q_cd <= 0.05:
				trigger_form_special_q()
			else:
				trigger_shift_skill_pulse(1.6)
	else:
		var was_held := _rmb_held
		var hold_dt := _time - _rmb_press_time
		_rmb_held = false
		if was_held and form == Form.ROBO and is_piloted and not _volcanic_firing and _knockdown_timer <= 0.0:
			if hold_dt <= 0.28 and not _guard_blocked_this_hold:
				if _bash_cd <= 0.05:
					set_guard_held(false, false)
					trigger_robo_shield_bash()
				else:
					# Shield Bash cooling down -> keep brief golden-cyan Anubicium Shield flash so tap always feels responsive!
					trigger_shift_skill_pulse(0.48)


func set_guard_held(held: bool, fresh_edge: bool = true) -> void:
	if not is_piloted:
		_guard_active = false
		_turbo_active = false
		return
	if form == Form.ROBO:
		var busy_uninterruptible := (_volcanic_firing or _knockdown_timer > 0.0 or _combat_anim_timer > 0.38 or _stagger_timer > 0.62)
		var want_guard := held and not busy_uninterruptible
		if want_guard and not _guard_active:
			# Responsive Guard-Cancel: cancel late stagger (>0.28s elapsed) or late recovery into instant Perfect Guard!
			if _stagger_timer > 0.0 and _stagger_timer <= 0.62:
				_stagger_timer = 0.0
				_combat_anim_timer = 0.0
				_clear_pending_combat_cues()
			elif _combat_anim_timer > 0.0 and _combat_anim_timer <= 0.38:
				_combat_anim_timer = 0.0
				_clear_pending_combat_cues()
			if fresh_edge:
				_guard_press_time = _time
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", -3.0, 0.02)
				sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.04)
		_guard_active = want_guard
		_turbo_active = false
	elif form == Form.CRAWLER:
		if held and not _turbo_active and sfx:
			sfx.play_mecha_sfx("mecha_turbine_shift", -2.0, 0.02)
		_turbo_active = held
		_guard_active = false
	else:
		_guard_active = false
		_turbo_active = false


func set_pilot_role(role: String) -> void:
	pilot_role = "dekared" if role == "dekared" else "dekamaster"
	if bridge != null:
		bridge.set_pilot_role(pilot_role)
	if transform_director != null:
		transform_director.pilot_role = pilot_role


func _pilot_speaker() -> String:
	return "DEKARED #01" if pilot_role == "dekared" else "DEKAMASTER #100"


func trigger_primary_fire() -> void:
	if not _is_ctl() or _is_transforming:
		return
	if _knockdown_timer > 0.0:
		return
	if _cannon_cd > 0.0 or _volcanic_firing or _stagger_timer > 0.30:
		if _cannon_cd <= 0.30 and not _volcanic_firing:
			_buffer_combat_action("primary")
		return
	var aim_dir := -global_transform.basis.z
	if is_first_person and bridge != null:
		aim_dir = -bridge.cam_1p_helm.global_transform.basis.z

	if form == Form.HQ:
		_cannon_cd = 0.38
		shake_strength = maxf(shake_strength, 0.22)
		if bridge != null:
			bridge.press_swp_button(0)
			bridge.apply_bridge_impulse(Vector3(0.0, -0.09, 0.16), Vector3(3.2, 0.0, 0.0), false, 0.0)
		if sfx: sfx.play_mecha_sfx("mecha_cannon", -2.5, 0.05)
		var boss_hq := _find_primary_boss()
		for sx in [-15.5, 15.5]:
			var sp := global_position + global_transform.basis * Vector3(sx, 44.0, -18.0)
			var fdir := ((boss_hq.global_position + Vector3(0.0, 44.0, 0.0)) - sp).normalized() if boss_hq != null else aim_dir
			_spawn_projectile(sp, fdir, 110.0, "HQ DEFENSE FLAK!", _mat_bolt_cyan, _mesh_emerald_beam, true, true)
		_trigger_fx_bounce_light(global_position + global_transform.basis * Vector3(0.0, 46.0, -22.0), Color(0.24, 0.94, 1.0), 18.0, 130.0, 0.32)
		volcanic_charge = minf(100.0, volcanic_charge + 12.0)

	elif form == Form.CRAWLER:
		# Twin 4x4 Emerald Heavy Turrets (4 parallel bright HDR emerald plasma beams + turret muzzle glow!)
		_cannon_cd = 0.42
		_crawler_flare_timer = 0.28
		shake_strength = maxf(shake_strength, 0.30)
		if bridge != null:
			bridge.press_swp_button(0)
			bridge.apply_bridge_impulse(Vector3(0.0, -0.14, 0.24), Vector3(5.4, 0.0, randf_range(-2.2, 2.2)), false, 0.0)
		if sfx: sfx.play_mecha_sfx("mecha_cannon", -1.5, 0.04)
		for sx in [-12.5, -8.5, 8.5, 12.5]:
			var sp := global_position + global_transform.basis * Vector3(sx, 27.5, -18.0)
			_spawn_projectile(sp, aim_dir, 75.0, "4×4 EMERALD CANNON!", _mat_bolt_emerald, _mesh_emerald_beam, true)
			_spawn_crawler_muzzle_puff(sp)
		_crawler_dorsal_beam_t = 0.34
		_trigger_fx_bounce_light(global_position + global_transform.basis * Vector3(0.0, 32.0, -22.0), Color(0.22, 0.96, 1.0), 22.0, 130.0, 0.36)
		volcanic_charge = minf(100.0, volcanic_charge + 14.0)

	else:
		# Form ROBO: Holding RMB + LMB executes instant Shield Counter Bash; otherwise Close-range 5-Hit Melee Combo or Long-range Finger Lasers!
		if _rmb_held and _bash_cd <= 0.05:
			set_guard_held(false, false)
			trigger_robo_shield_bash()
			return
		var boss := _find_primary_boss()
		var do_melee := (boss != null and global_position.distance_to(boss.global_position) < 95.0) and not Input.is_key_pressed(KEY_SHIFT)
		if do_melee:
			if boss != null and global_position.distance_to(boss.global_position) < 125.0:
				_face_boss_for_beam(58.0)
			_melee_combo_idx = (_melee_combo_idx + 1) % 5
			if _melee_combo_idx == 1:
				_clear_pending_combat_cues()
				_cannon_cd = 0.78
				_combat_anim_timer = 1.20
				_pending_mega_punch = true
				_play_robo_anim("AN_DekaBase_MegaPunch", 0.10, 1.0, true)
				shake_strength = maxf(shake_strength, 0.24)
				if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.03, 1.08)
				volcanic_charge = minf(100.0, volcanic_charge + 16.0)
				voice_line_triggered.emit(_pilot_speaker(), "Đòn 1/5: Cú Đấm Siêu Trọng 12.600 Tấn — ANUBICIUM MEGA PUNCH!!")
			elif _melee_combo_idx == 2:
				trigger_robo_backhand_sweep()
			elif _melee_combo_idx == 3:
				trigger_robo_uppercut_sky()
			elif _melee_combo_idx == 4:
				trigger_robo_low_sweep_kick(true)
			else:
				trigger_robo_double_hammer(true)
		else:
			_cannon_cd = 0.42
			shake_strength = maxf(shake_strength, 0.25)
			if bridge != null:
				bridge.press_swp_button(0)
				bridge.apply_bridge_impulse(Vector3(0.0, -0.10, 0.18), Vector3(3.6, 0.0, 0.0), false, 0.0)
			if sfx: sfx.play_mecha_sfx("mecha_cannon", -2.5, 0.05, 1.12)
			var hl := _get_bone_world_pos(_b_muzzle_hand_l, Vector3(-26.0, 50.0, -20.0))
			var hr := _get_bone_world_pos(_b_muzzle_hand_r, Vector3( 26.0, 50.0, -20.0))
			var dir_l := aim_dir
			var dir_r := aim_dir
			if boss != null:
				var aim_tgt := boss.global_position + Vector3(0.0, 44.0, 0.0)
				var to_l := aim_tgt - hl
				var to_r := aim_tgt - hr
				if to_l.length() < 600.0 and to_l.normalized().dot(aim_dir) > 0.62:
					dir_l = to_l.normalized()
				if to_r.length() < 600.0 and to_r.normalized().dot(aim_dir) > 0.62:
					dir_r = to_r.normalized()
			var cm := _consume_counter_mult()
			_spawn_projectile(hl, dir_l, 160.0 * cm, "FINGER PLASMA LASER!", _mat_bolt_gold, _mesh_emerald_beam, true)
			_spawn_projectile(hr, dir_r, 160.0 * cm, "FINGER PLASMA LASER!", _mat_bolt_gold, _mesh_emerald_beam, true)
			_trigger_fx_bounce_light((hl + hr) * 0.5, Color(1.0, 0.84, 0.26), 16.0, 120.0, 0.26)
			volcanic_charge = minf(100.0, volcanic_charge + 14.0)


func _face_boss_for_beam(max_angle_deg: float = 48.0) -> void:
	## Smoothly align Robo torso yaw toward Giant Boss within +/-48° so twin knee/shoulder/chest beams emerge strictly forward from front pods!
	var boss := _find_primary_boss()
	if boss == null:
		return
	var to_b := boss.global_position - global_position
	to_b.y = 0.0
	if to_b.length_squared() < 4.0:
		return
	var want_yaw := atan2(-to_b.x, -to_b.z)
	var diff := wrapf(want_yaw - rotation.y, -PI, PI)
	if absf(diff) <= deg_to_rad(max_angle_deg):
		rotation.y = want_yaw


func trigger_robo_double_hammer(from_combo: bool = false) -> void:
	## [H] hoặc Đòn 5/5 Combo [LMB]: Ep.15/49 Song Quyền Giáng Thiên 12.600 Tấn (Anubicium Double Hammer Smash!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30:
		_buffer_combat_action("double_hammer")
		return
	if not from_combo and _hammer_cd > 0.05:
		if _hammer_cd <= 0.26:
			_buffer_combat_action("double_hammer")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Song Quyền Double Hammer đang hồi (%.1fs)!" % _hammer_cd)
		return
	_clear_pending_combat_cues()
	_face_boss_for_beam(58.0)
	_hammer_cd = 4.0
	_crouch_active = false
	_cannon_cd = 1.15
	_combat_anim_timer = 1.55
	_pending_double_hammer = true
	_play_robo_anim("AN_DekaBase_Double_Hammer", 0.12, 1.0, true)
	shake_strength = maxf(shake_strength, 0.30)
	volcanic_charge = minf(100.0, volcanic_charge + 20.0)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 0.92)
		sfx.play_mecha_sfx("mecha_turbine_shift", -4.0, 0.02)
	voice_line_triggered.emit("DEKABASE ROBO", "Đòn 5/5: SONG QUYỀN GIÁNG THIÊN — ANUBICIUM DOUBLE HAMMER SMASH!! (SIÊU GIÁP)")


func trigger_robo_uppercut_sky() -> void:
	## Đòn 3/5 Combo [LMB]: Ep.14/24 Thăng Thiên Quyền Anubicium Uppercut!
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_clear_pending_combat_cues()
	_face_boss_for_beam(58.0)
	_crouch_active = false
	_cannon_cd = 0.92
	_combat_anim_timer = 1.48
	_pending_uppercut = true
	_play_robo_anim("AN_DekaBase_Uppercut_Sky", 0.10, 1.0, true)
	shake_strength = maxf(shake_strength, 0.24)
	volcanic_charge = minf(100.0, volcanic_charge + 18.0)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 0.96)
	voice_line_triggered.emit(_pilot_speaker(), "Đòn 3/5: THĂNG THIÊN QUYỀN — ANUBICIUM SKY UPPERCUT!!")


func trigger_robo_backhand_sweep() -> void:
	## Đòn 2/5 Combo [LMB]: Ep.15/49 Quét Ngang Phá Giáp 12.600 Tấn!
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_clear_pending_combat_cues()
	_face_boss_for_beam(58.0)
	_crouch_active = false
	_cannon_cd = 0.84
	_combat_anim_timer = 1.46
	_pending_backhand = true
	_play_robo_anim("AN_DekaBase_Backhand_Sweep", 0.10, 1.0, true)
	shake_strength = maxf(shake_strength, 0.22)
	volcanic_charge = minf(100.0, volcanic_charge + 16.0)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.03, 1.04)
	voice_line_triggered.emit("DEKABASE ROBO", "Đòn 2/5: QUÉT NGANG 12.600 TẤN — BACKHAND CLEAVE!!")


func trigger_robo_heavy_stomp_quake() -> void:
	## [Shift+F] Ep.15/44 Dậm Chân Chấn Động Địa Chấn 12.600 Tấn (Seismic Stomp Quake!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30:
		_buffer_combat_action("heavy_stomp")
		return
	if _stomp_cd > 0.05:
		if _stomp_cd <= 0.26:
			_buffer_combat_action("heavy_stomp")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Dậm Địa Chấn đang hồi (%.1fs)!" % _stomp_cd)
		return
	_clear_pending_combat_cues()
	_stomp_cd = 7.0
	_crouch_active = false
	_cannon_cd = 1.15
	_combat_anim_timer = 1.62
	_pending_stomp_quake = true
	_play_robo_anim("AN_DekaBase_Heavy_Stomp_Quake", 0.12, 1.0, true)
	shake_strength = maxf(shake_strength, 0.24)
	volcanic_charge = minf(100.0, volcanic_charge + 20.0)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -2.0, 0.03, 0.86)
	voice_line_triggered.emit("DEKABASE ROBO", "DẬM CHÂN ĐỊA CHẤN 12.600 TẤN — SEISMIC STOMP QUAKE!! (SIÊU GIÁP)")


func trigger_robo_power_roar() -> void:
	## [Shift+G] Ep.24/50 Quá Tải Lò Anubicium Power Overdrive Roar (+35% Charge + +60% Ổn Định + 8s Chống Ngã!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30:
		_buffer_combat_action("power_roar")
		return
	if _roar_cd > 0.05:
		if _roar_cd <= 0.26:
			_buffer_combat_action("power_roar")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Quá Tải Lò Power Roar đang hồi (%.1fs)!" % _roar_cd)
		return
	_clear_pending_combat_cues()
	_roar_cd = 14.0
	_crouch_active = false
	_combat_anim_timer = 1.95
	_pending_power_roar = true
	poise = minf(max_poise, poise + 60.0)
	_knockdown_immunity_timer = maxf(_knockdown_immunity_timer, 8.0)
	_play_robo_anim("AN_DekaBase_Power_Roar", 0.14, 1.0, true)
	_spawn_electric_arcs_on_hull(global_position + Vector3(0.0, 52.0, -8.0), 8, 22.0, 1.25, true)
	shake_strength = maxf(shake_strength, 0.30)
	volcanic_charge = minf(100.0, volcanic_charge + 35.0)
	if sfx:
		sfx.play_mecha_sfx("volcanic_buster_charge", -2.0, 0.03)
	voice_line_triggered.emit(_pilot_speaker(), "QUÁ TẢI LÒ PHẢN ỨNG ANUBICIUM — POWER OVERDRIVE ROAR!! (+35% CHARGE · +60% ỔN ĐỊNH · 8s CHỐNG NGÃ!)")


func trigger_robo_full_burst_allout(spawn_missiles: bool = true, qa_force: bool = false) -> void:
	## [Shift+R] Ep.49/50 FINALE ALL-OUT FULL BURST — Yêu cầu >= 80% Năng Lượng Tuyệt Chiêu!
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if not qa_force and volcanic_charge < 80.0:
		voice_line_triggered.emit("DEKABASE SYSTEM", "Ep.50 ALL-OUT FULL BURST cần tối thiểu 80%% Năng Lượng (hiện tại: %d%%)! Dùng [R] Volcanic Buster (>=40%%) hoặc [J] Judgement Time!" % int(volcanic_charge))
		return
	_clear_pending_combat_cues()
	_face_boss_for_beam(48.0)
	_crouch_active = false
	_beam_counter_mult = _consume_counter_mult()
	_volcanic_power_scale = 1.35 * _beam_counter_mult
	_volcanic_firing = true
	_volcanic_timer = 0.0
	_volcanic_beam_sfx_fired = false
	_volc_hatch_open_sfx_fired = false
	_volc_hatch_close_sfx_fired = false
	_pending_full_burst_missiles = spawn_missiles
	volcanic_charge = 0.0
	alert_active = true
	_shoulder_laser_timer = 2.40
	_knee_laser_timer = 2.40
	_eye_laser_timer = 2.40
	_combat_anim_timer = 2.65
	_play_robo_anim("AN_DekaBase_Full_Burst_AllOut", 0.14, 1.0, true)
	if bridge != null:
		bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.VOLCANIC_DARK)
		bridge.apply_bridge_impulse(Vector3(0.0, -0.35, 0.48), Vector3(12.0, 0.0, 0.0), false, 0.0)
	if sfx:
		sfx.play_voice("vo_volcanic_buster", 1.2, true)
		sfx.play_mecha_sfx("volcanic_buster_charge", 0.2, 0.0)
	cinema_beat_triggered.emit(Color(1.0, 0.56, 0.12), 0.28, 0.78, 2.75, 1.0, true)
	voice_line_triggered.emit(_pilot_speaker(), "EP.50 TỔNG LỰC TOÀN PHÁO — DEKABASE ROBO ALL-OUT FULL BURST!!")


func trigger_robo_emergency_rollcall() -> void:
	## [Shift+Y] Ep.14 Hô Danh Khởi Động Chuẩn Phim Tokusou Sentai Dekaranger!
	if not is_piloted or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_clear_pending_combat_cues()
	_crouch_active = false
	_combat_anim_timer = 2.42
	_play_robo_anim("AN_DekaBase_Emergency_RollCall", 0.16, 1.0, true)
	if sfx:
		sfx.play_voice("vo_dekabase_launch", 1.0, true)
		sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.04)
	voice_line_triggered.emit("S.P.D. EARTH BRANCH", "TOKUSOU SENTAI DEKARANGER — DEKABASE ROBO · EMERGENCY ROLL-CALL!!")


func trigger_robo_shield_bash() -> void:
	## [Shift+H] Húc Vai Giáp Phản Công (Armored Shield Bash — 3.2s CD!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30:
		_buffer_combat_action("shield_bash")
		return
	if _bash_cd > 0.05:
		if _bash_cd <= 0.26:
			_buffer_combat_action("shield_bash")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Húc Giáp Shield Bash đang hồi (%.1fs)!" % _bash_cd)
		return
	_clear_pending_combat_cues()
	_bash_cd = 3.2
	_face_boss_for_beam(58.0)
	_crouch_active = false
	_cannon_cd = 0.90
	_combat_anim_timer = 1.42
	_pending_shield_bash = true
	_play_robo_anim("AN_DekaBase_Shield_Bash", 0.10, 1.0, true)
	shake_strength = maxf(shake_strength, 0.24)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.05)
	voice_line_triggered.emit("DEKABASE ROBO", "HÚC GIÁP ANUBICIUM — COUNTER SHIELD BASH!! (SIÊU GIÁP)")


func trigger_robo_knee_drop_brace() -> void:
	## [Shift+Z] Hạ 1 Gối Bắn Tỉa Cố Định (Tactical One-Knee Siege Brace + +45% Ổn Định · 5s Chống Ngã · 8.0s CD!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _brace_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Hạ Gối Cố Định đang hồi (%.1fs)!" % _brace_cd)
		return
	_clear_pending_combat_cues()
	_brace_cd = 8.0
	_crouch_active = false
	_combat_anim_timer = 1.76
	poise = minf(max_poise, poise + 45.0)
	_knockdown_immunity_timer = maxf(_knockdown_immunity_timer, 5.0)
	_play_robo_anim("AN_DekaBase_Knee_Drop_Brace", 0.16, 1.0, true)
	if bridge != null:
		bridge.apply_bridge_impulse(Vector3(0.0, -0.28, 0.12), Vector3(-6.5, 0.0, 0.0), false, 0.0)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.03)
	voice_line_triggered.emit("DEKABASE ROBO", "HẠ GỐI CỐ ĐỊNH — TACTICAL SIEGE BRACE!! (+45% ỔN ĐỊNH · 5s CHỐNG NGÃ)")


func trigger_robo_low_sweep_kick(from_combo: bool = false) -> void:
	## [O] hoặc Đòn 4/5 Combo [LMB]: Ep.24/49 Cú Đá Phá Giáp 12.600 Tấn (Anubicium Breaching Front Kick!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30:
		_buffer_combat_action("low_sweep_kick")
		return
	if not from_combo and _kick_cd > 0.05:
		if _kick_cd <= 0.26:
			_buffer_combat_action("low_sweep_kick")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Đá Phá Giáp đang hồi (%.1fs)!" % _kick_cd)
		return
	_clear_pending_combat_cues()
	_face_boss_for_beam(58.0)
	_kick_cd = 3.5
	_crouch_active = false
	_cannon_cd = 0.96
	_combat_anim_timer = 1.66
	_pending_breach_kick = true
	_play_robo_anim("AN_DekaBase_Low_Sweep_Kick", 0.12, 1.0, true)
	shake_strength = maxf(shake_strength, 0.26)
	volcanic_charge = minf(100.0, volcanic_charge + 18.0)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 0.92)
	voice_line_triggered.emit("DEKABASE ROBO", "Đòn 4/5: ĐÁ PHÁ GIÁP 12.600 TẤN — ANUBICIUM BREACHING FRONT KICK!!")


func trigger_robo_head_butt_ram() -> void:
	## [Shift+T] Húc Đầu Giáp Anubian Phá Khóa Cận Chiến (Armored Headbutt Ram — 3.5s CD!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30:
		_buffer_combat_action("headbutt")
		return
	if _headbutt_cd > 0.05:
		if _headbutt_cd <= 0.26:
			_buffer_combat_action("headbutt")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Húc Đầu Giáp đang hồi (%.1fs)!" % _headbutt_cd)
		return
	_clear_pending_combat_cues()
	_headbutt_cd = 3.5
	_face_boss_for_beam(58.0)
	_crouch_active = false
	_cannon_cd = 0.90
	_combat_anim_timer = 1.48
	_pending_headbutt = true
	_play_robo_anim("AN_DekaBase_Head_Butt_Ram", 0.10, 1.0, true)
	shake_strength = maxf(shake_strength, 0.24)
	volcanic_charge = minf(100.0, volcanic_charge + 18.0)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.02)
	voice_line_triggered.emit(_pilot_speaker(), "HÚC ĐẦU GIÁP ANUBIAN — ARMORED HEADBUTT BREAKER!! (SIÊU GIÁP)")


func trigger_robo_catch_rope() -> void:
	## [Shift+Q] Ep.14/24 Quăng Dây Năng Lượng Khống Chế S.P.D. Catch-Rope Arrest Tether!
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _catch_rope_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Dây Cáp Catch-Rope đang hồi (%.1fs)!" % _catch_rope_cd)
		return
	_clear_pending_combat_cues()
	_face_boss_for_beam(48.0)
	_crouch_active = false
	_catch_rope_cd = 8.0
	_q_cd = 5.5
	_catch_rope_timer = 1.68
	_combat_anim_timer = 1.88
	_pending_catch_rope = true
	_play_robo_anim("AN_DekaBase_Catch_Rope_Throw", 0.12, 1.0, true)
	shake_strength = maxf(shake_strength, 0.22)
	volcanic_charge = minf(100.0, volcanic_charge + 20.0)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.10)
	voice_line_triggered.emit(_pilot_speaker(), "S.P.D. CATCH-ROPE!! Quăng dây năng lượng khống chế & kéo khóa Boss Rồng 82m!")


func trigger_robo_battle_ready_intro() -> void:
	## [Shift+U] Ep.14 Tư Thế Khai Chiến Nắm Đấm + Bật Đèn Vai S.P.D. (+20% Volcanic Charge · 12s CD!)
	if not is_piloted or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _battle_ready_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Khai Chiến Battle Ready đang hồi (%.1fs)!" % _battle_ready_cd)
		return
	_clear_pending_combat_cues()
	_battle_ready_cd = 12.0
	_crouch_active = false
	_combat_anim_timer = 2.14
	volcanic_charge = minf(100.0, volcanic_charge + 20.0)
	_play_robo_anim("AN_DekaBase_Battle_Ready_Intro", 0.16, 1.0, true)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.02)
		sfx.play_voice("vo_dekabase_launch", 0.4, true)
	voice_line_triggered.emit(_pilot_speaker(), "TOÀN HỆ THỐNG VÀO VỊ TRÍ CHIẾN ĐẤU — DEKABASE ROBO · BATTLE READY!!")


func trigger_robo_guard_impact(source_pos: Vector3, is_perfect: bool = false) -> void:
	## Tự động khi đỡ đòn Quái vật lúc giữ [Shift]: Nén gối thủy lực + trượt gót 3m hấp thụ chấn động + rung buồng lái chắc chắn!
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = maxf(_combat_anim_timer, 0.72 if is_perfect else 0.96)
	var g_push := (global_position - source_pos)
	g_push.y = 0.0
	_knockback_vel = (g_push.normalized() if g_push.length_squared() > 0.01 else global_transform.basis.z) * (9.5 if is_perfect else 15.5)
	_play_robo_anim("AN_DekaBase_Guard_Impact", 0.06, 1.12 if is_perfect else 1.0, true)
	if bridge != null:
		var br_sc := 0.72 if is_perfect else 1.0
		bridge.apply_bridge_impulse(
			Vector3(0.0, -0.34 * br_sc, 0.44 * br_sc),
			Vector3(11.5 * br_sc, 0.0, randf_range(-6.5, 6.5) * br_sc),
			true,
			0.0,
			true
		)
	_spawn_shockwave_ring(global_position + Vector3(0.0, 50.0, -22.0), Color(1.0, 0.88, 0.28))
	_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(1.0, 0.88, 0.34) if is_perfect else Color(0.45, 0.90, 1.0), 4.0)
	_trigger_fx_bounce_light(global_position + global_transform.basis * Vector3(0.0, 48.0, -22.0), Color(1.0, 0.88, 0.28) if is_perfect else Color(0.28, 0.88, 1.0), 22.0 if is_perfect else 16.0, 145.0, 0.36)


func trigger_robo_shoulder_cannon() -> void:
	## [U] Khai hỏa Song Pháo Vai Ruby Beacon (5.0s CD + Auto-Align Torso + Dual-Barrel Hitbox!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30 or _shoulder_laser_timer > 0.0:
		if _shoulder_laser_timer <= 0.26:
			_buffer_combat_action("shoulder_cannon")
		return
	if _shoulder_cd > 0.05:
		if _shoulder_cd <= 0.26:
			_buffer_combat_action("shoulder_cannon")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Song Pháo Vai Ruby đang hồi (%.1fs)!" % _shoulder_cd)
		return
	_clear_pending_combat_cues()
	_face_boss_for_beam(48.0)
	_beam_counter_mult = _consume_counter_mult()
	_shoulder_cd = 5.0
	_crouch_active = false
	_shoulder_laser_timer = 1.48
	_combat_anim_timer = 1.48
	_play_robo_anim("AN_DekaBase_Shoulder_Cannon", 0.12, 1.0, true)
	shake_strength = maxf(shake_strength, 0.24)
	volcanic_charge = minf(100.0, volcanic_charge + 18.0)
	if bridge != null:
		bridge.press_swp_button(1)
	if sfx:
		sfx.play_mecha_sfx("transform_lock_clank", -4.0, 0.02, 1.16)
	voice_line_triggered.emit("DEKABASE ROBO", "SHOULDER RUBY CANNON — Khai hỏa Song Pháo Đèn Còi Vai S.P.D.!!")


func trigger_robo_hero_salute() -> void:
	## [Y] hoặc tự động khi hạ Quái 75m: Tư thế Giơ Tay Chiến Thắng & Hô Danh S.P.D. (Ep. 14 / Ep. 44!)
	if not is_piloted or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_clear_pending_combat_cues()
	_crouch_active = false
	_combat_anim_timer = 2.30
	_play_robo_anim("AN_DekaBase_Hero_Salute", 0.18, 1.0, true)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -3.5, 0.03, 1.08)
		sfx.play_voice("vo_gotchu", 0.5, true)
	voice_line_triggered.emit(_pilot_speaker(), "NHIỆM VỤ HOÀN TẤT — ROGER!! DEKABASE ROBO · S.P.D. VICTORY SALUTE!!")


func trigger_robo_knee_laser() -> void:
	## [F] TV-Canonical Knee Brace Beam (4.5s CD + Auto-Align Torso + Dual-Barrel Hitbox!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30 or _knee_laser_timer > 0.0:
		if _knee_laser_timer <= 0.26:
			_buffer_combat_action("knee_laser")
		return
	if _knee_cd > 0.05:
		if _knee_cd <= 0.26:
			_buffer_combat_action("knee_laser")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Song Tia Laser Gối đang hồi (%.1fs)!" % _knee_cd)
		return
	_clear_pending_combat_cues()
	_face_boss_for_beam(48.0)
	_beam_counter_mult = _consume_counter_mult()
	_knee_cd = 4.5
	_knee_laser_timer = 1.45
	_combat_anim_timer = 1.45
	_play_robo_anim("AN_DekaBase_KneeLaser", 0.14, 1.0, true)
	shake_strength = maxf(shake_strength, 0.22)
	volcanic_charge = minf(100.0, volcanic_charge + 16.0)
	if bridge != null:
		bridge.press_swp_button(1)
		bridge.trigger_muzzle_flash(Color(0.20, 1.0, 0.50), 4.6)
	if sfx:
		sfx.play_voice("vo_knee_beam", 0.5, true)
		sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.06)
	voice_line_triggered.emit("DEKABASE ROBO", "KNEE BRACE BEAM — Khai hỏa song tia Laser Lục Bảo từ 2 đầu gối!!")


func trigger_robo_eye_laser() -> void:
	## [T] Anubian Head Visor Ruby Scanning Laser (3.5s CD + Anamorphic Eye Glint!)
	if not _is_ctl() or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30 or _eye_laser_timer > 0.0:
		if _eye_laser_timer <= 0.26:
			_buffer_combat_action("eye_laser")
		return
	if _eye_cd > 0.05:
		if _eye_cd <= 0.26:
			_buffer_combat_action("eye_laser")
		else:
			voice_line_triggered.emit("DEKABASE ROBO", "Laser Mắt Ruby đang hồi (%.1fs)!" % _eye_cd)
		return
	_face_boss_for_beam(48.0)
	_beam_counter_mult = _consume_counter_mult()
	_eye_cd = 3.5
	_eye_laser_timer = 1.15
	shake_strength = maxf(shake_strength, 0.32)
	if bridge != null:
		bridge.press_swp_button(2)
		bridge.trigger_muzzle_flash(Color(1.0, 0.18, 0.22), 4.2)
		bridge.apply_bridge_impulse(Vector3(0.0, -0.10, 0.20), Vector3(4.2, 0.0, 0.0), false, 0.0)
	volcanic_charge = minf(100.0, volcanic_charge + 12.0)
	if sfx: sfx.play_mecha_sfx("mecha_knee_laser", -2.0, 0.03, 1.24)
	voice_line_triggered.emit("DEKABASE ROBO", "ANUBIAN VISOR LASER — Bắn tia Laser Quét Đỏ từ mắt chỉ huy!!")


func trigger_robo_look_sweep() -> void:
	## [G] Heroic Head Left/Right + Up/Down + Subtle Waist Twist Articulation Showcase!
	if not is_piloted or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = 3.20
	_play_robo_anim("AN_DekaBase_Look_Sweep", 0.18, 1.0, true)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03)
	voice_line_triggered.emit("DEKABASE SYSTEM", "Kiểm tra khớp động toàn thân: Xoay đầu Trái/Phải · Ngước Lên/Xuống · Xoay Eo nhẹ!")


func trigger_robo_crouch_toggle() -> void:
	## [Z] Khom người xuống quan sát mặt phố / đồng đội (giữ vững tư thế khom tại Z=0.000m đến khi đi hoặc bấm lại [Z]!)
	if not is_piloted or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = not _crouch_active
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -2.0, 0.03, 0.92 if _crouch_active else 1.08)
		sfx.play_mecha_sfx("mecha_steam_vent", -2.5, 0.04)
	if _crouch_active:
		_combat_anim_timer = 0.94 # Play smoothly down to deep crouch apex (f28 = 0.93s), then hold cleanly!
		_play_robo_anim("AN_DekaBase_Crouch_Inspect", 0.22, 1.0, true)
		shake_strength = maxf(shake_strength, 0.22)
		voice_line_triggered.emit("DEKABASE ROBO", "Hạ trọng tâm — Khom người xuống quan sát chiến trường bên dưới!")
	else:
		_combat_anim_timer = 0.0
		_play_robo_anim("AN_DekaBase_Idle_Scan", 0.28, 1.0, true)
		voice_line_triggered.emit("DEKABASE ROBO", "Nâng thủy lực — Trở về tư thế chiến đấu thẳng đứng!")


func trigger_robo_lookup_lean() -> void:
	## [X] Ngã người về phía sau khi ngước nhìn lên trời (phát hiện phi thuyền / quái vật trên không!)
	if not is_piloted or _is_transforming or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = 1.90
	_play_robo_anim("AN_DekaBase_LookUp_LeanBack", 0.20, 1.0, true)
	shake_strength = maxf(shake_strength, 0.18)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.12)
	voice_line_triggered.emit("DEKABASE ROBO", "Phát hiện mục tiêu trên không — Ngã thân trên về sau ngước nhìn bám mục tiêu!")


func trigger_robo_hit_stagger(source_pos: Vector3, force_side: bool = false) -> void:
	## [Ctrl+Alt+J] hoặc khi Ổn Định Giáp giảm sâu trước đòn hạng nặng: Trụ chân trượt lùi nhanh (0.90s, cắt được bằng [Shift] Chắn Giáp sau 0.28s!)
	if form != Form.ROBO or _knockdown_timer > 0.0:
		return
	_clear_pending_combat_cues()
	_crouch_active = false
	_stagger_timer = 0.90
	_combat_anim_timer = maxf(_combat_anim_timer, 0.90)
	_hit_stop_timer = 0.038
	var push_dir := (global_position - source_pos)
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.01:
		push_dir = global_transform.basis.z
	else:
		push_dir = push_dir.normalized()
	var local_src := to_local(source_pos)
	var is_flank := force_side or (absf(local_src.x) > absf(local_src.z) * 1.15)
	_knockback_vel = push_dir * (20.0 if is_flank else 26.0)
	shake_strength = maxf(shake_strength, 0.78)
	alert_active = true
	if sfx:
		sfx.play_mecha_sfx("mecha_armor_hit", -0.5, 0.04)
		sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.05)
	_play_robo_anim("AN_DekaBase_Hit_Stagger_Side" if is_flank else "AN_DekaBase_Hit_Stagger_Back", 0.08, 1.18, true)
	_spawn_shockwave_ring(global_position + Vector3(0.0, 58.0, -14.0), Color(1.0, 0.45, 0.14))
	_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(0.95, 0.72, 0.36), 3.8)
	_spawn_dust_debris_cluster(global_position + Vector3(0.0, 0.8, 0.0), 12, 10, true, 1.25)
	if bridge != null:
		bridge.apply_bridge_impulse(Vector3(0.50 if is_flank else 0.0, -0.45, 0.52), Vector3(16.0, 0.0, -24.0 if is_flank else 11.0), true, 0.28)
	if is_flank:
		voice_line_triggered.emit("CẢNH BÁO GIÁP SƯỜN!", "Trúng đòn Đánh Ngang Sườn — DekaBase Robo trụ vững chân 12.600 tấn! (Nhấn [Shift] cắt phản chắn!)")
	else:
		voice_line_triggered.emit("CẢNH BÁO GIÁP NGỰC!", "Trúng đòn Quái vật — DekaBase Robo trượt phanh giữ thăng bằng! (Nhấn [Shift] cắt phản chắn!)")


func trigger_robo_knockdown(source_pos: Vector3, force_side: bool = false) -> void:
	## [Ctrl+Alt+K] hoặc khi cạn 0% Ổn Định trước siêu đòn không đỡ: Gượng dậy + Kích hoạt 18s Chống Ngã Con Quay!
	if form != Form.ROBO:
		return
	_crouch_active = false
	_abort_all_active_weapons_and_fx()
	_stagger_combo = 0
	poise = 0.0
	var local_src := to_local(source_pos)
	var is_side := force_side or (absf(local_src.x) > absf(local_src.z) * 1.15)
	_knockdown_timer = 3.10 if is_side else 3.25
	_knockdown_elapsed = 0.0
	_knockdown_slam_done = is_side # Side knockdown triggers its own exact side-crash cue in _step_robo_anim_audio!
	_combat_anim_timer = _knockdown_timer
	_hit_stop_timer = 0.065
	var push_dir := (global_position - source_pos)
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.01:
		push_dir = global_transform.basis.z
	else:
		push_dir = push_dir.normalized()
	_knockback_vel = push_dir * (38.0 if is_side else 46.0)
	shake_strength = maxf(shake_strength, 1.15)
	alert_active = true
	if sfx:
		sfx.play_mecha_sfx("mecha_armor_hit", 0.5, 0.02)
		sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.04)
	_play_robo_anim("AN_DekaBase_Knockdown_Side" if is_side else "AN_DekaBase_Knockdown_Back", 0.08, 1.0, true)
	if not is_side:
		_spawn_shockwave_ring(global_position + Vector3(0.0, 56.0, -14.0), Color(1.0, 0.24, 0.10))
	if is_side:
		voice_line_triggered.emit("DEKAMASTER #100", "ỔN ĐỊNH GIÁP VỠ 0%!! DekaBase Robo bị quật ngã sườn — Lăn vai gượng dậy & khóa Con Quay Chống Ngã!")
	else:
		voice_line_triggered.emit("DEKAMASTER #100", "ỔN ĐỊNH GIÁP VỠ 0%!! DekaBase Robo bị đánh ngã ngửa — Giữ vững khoang chỉ huy, gượng dậy ngay!!")


func trigger_form_special_q() -> void:
	if not _is_ctl() or _is_transforming or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _q_cd > 0.0 or _stagger_timer > 0.30:
		if _q_cd <= 0.28:
			_buffer_combat_action("special_q")
		return
	if form == Form.HQ:
		# [Q] HQ Aegis Energy Dome Shield (6.0s duration, 14s cooldown)
		_aegis_timer = 6.0
		_q_cd = 14.0
		shake_strength = maxf(shake_strength, 0.35)
		_trigger_fx_bounce_light(global_position + Vector3(0.0, 42.0, -18.0), Color(0.24, 0.92, 1.0), 22.0, 150.0, 0.48)
		if sfx: sfx.play_mecha_sfx("mecha_shield", -1.0, 0.02)
		voice_line_triggered.emit("DEKABASE HQ", "Kích hoạt Khiên Phản Lực AEGIS DOME (6 giây) — Chặn 90% hỏa lực đối phương!")
	elif form == Form.CRAWLER:
		# [Q] Crawler Fortress Homing Salvo (8 curved missiles!)
		_q_cd = 7.0
		shake_strength = maxf(shake_strength, 0.42)
		if sfx: sfx.play_mecha_sfx("mecha_missile", -1.5, 0.03)
		_launch_homing_salvo(8, 90.0, "FORTRESS HOMING MISSILE!", 28.0, 16.0)
		voice_line_triggered.emit("DEKABASE CRAWLER", "Khóa mục tiêu — Phóng 8 Tên Lửa Dẫn Đường Pháo Đài!!")
	else:
		# [Q] Robo Finger Missile 10-Pod Barrage (5 from Left Hand + 5 from Right Hand, synced w/ AN_DekaBase_FingerMissile!)
		_clear_pending_combat_cues()
		_q_cd = 8.0
		_combat_anim_timer = 1.35
		_pending_finger_missile = true
		_knuckle_charge_t = 0.85
		_play_robo_anim("AN_DekaBase_FingerMissile", 0.14, 1.0, true)
		shake_strength = maxf(shake_strength, 0.20)
		if sfx:
			sfx.play_voice("vo_finger_missile", 0.5, true)
			sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.05)
		voice_line_triggered.emit("DEKABASE ROBO", "FINGER MISSILE — Giơ hai tay phóng loạt 10 Tên Lửa Ngón Tay!!")


func trigger_form_ultimate_r() -> void:
	if not is_piloted or _is_transforming or _volcanic_firing or _barrage_shots_left > 0 or _knockdown_timer > 0.0:
		return
	if _stagger_timer > 0.30:
		_buffer_combat_action("ultimate_r")
		return
	if volcanic_charge < 40.0:
		voice_line_triggered.emit("DEKABASE SYSTEM", "Năng lượng Tuyệt Chiêu chưa đủ (<40%)! Bắn pháo, tới Lò F2 hoặc bấm [F1] để nạp nhanh.")
		return

	if form == Form.HQ:
		# [R] HQ S.P.D. Fortress Overcharge: 6-Shot Heavy Shoulder Salvo + +1500 HP Repair + Emergency Siren!
		volcanic_charge = 0.0
		alert_active = true
		hp = minf(max_hp, hp + 1500.0)
		shake_strength = 0.65
		if sfx:
			sfx.play_sfx("spd_siren", -2.0, 0.0)
			sfx.play_mecha_sfx("mecha_cannon", -0.5, 0.02)
		var aim_dir := -global_transform.basis.z
		var boss_hq := _find_primary_boss()
		for i in 6:
			var sx := -18.0 if (i % 2 == 0) else 18.0
			var sp := global_position + global_transform.basis * Vector3(sx, 48.0 + float(i / 2) * 3.0, -18.0)
			var fdir := ((boss_hq.global_position + Vector3(0.0, 44.0, 0.0)) - sp).normalized() if (boss_hq != null and global_position.distance_to(boss_hq.global_position) < 620.0) else aim_dir
			_spawn_projectile(sp, fdir, 150.0, "S.P.D. FORTRESS OVERCHARGE!", _mat_bolt_cyan, _mesh_emerald_beam, true)
		_trigger_fx_bounce_light(global_position + global_transform.basis * Vector3(0.0, 52.0, -24.0), Color(0.24, 0.94, 1.0), 26.0, 165.0, 0.45)
		voice_line_triggered.emit("DEKABASE HQ", "TỔNG ĐỘNG VIÊN S.P.D.! Khai hỏa 6 nòng pháo vai + Sửa chữa +1.500 HP Giáp Căn Cứ!")

	elif form == Form.CRAWLER:
		# [R] Crawler EMERALD FULL BARRAGE: 16 Rapid Alternating Emerald Plasma Blasts!
		volcanic_charge = 0.0
		alert_active = true
		_barrage_shots_left = 16
		_barrage_shot_timer = 0.0
		shake_strength = 0.72
		cinema_beat_triggered.emit(Color(0.22, 0.96, 1.0), 0.16, 0.52, 2.35, 0.85, true)
		if sfx: sfx.play_sfx("spd_siren", -2.5, 0.0)
		voice_line_triggered.emit("DEKABASE CRAWLER", "TOÀN HỎA LỰC PHÁO ĐÀI — 16 NÒNG LỤC BẢO EMERALD FULL BARRAGE!!")

	else:
		# [R] Robo VOLCANIC BUSTER (60 Million HP!)
		trigger_volcanic_buster()


func trigger_volcanic_buster() -> void:
	if not _is_ctl() or _is_transforming or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if volcanic_charge < 40.0:
		voice_line_triggered.emit("DEKABASE SYSTEM", "Năng lượng Volcanic Buster chưa đủ! Bắn pháo hoặc nhấn [F1] để nạp nhanh.")
		return
	if form != Form.ROBO:
		set_form(Form.ROBO, false)
		return

	_face_boss_for_beam(48.0)
	_beam_counter_mult = _consume_counter_mult()
	_volcanic_power_scale = lerpf(0.78, 1.25, clampf((volcanic_charge - 40.0) / 60.0, 0.0, 1.0)) * _beam_counter_mult
	_volcanic_firing = true
	_volcanic_timer = 0.0
	_volcanic_bridge_pulse_cd = 0.0
	_volcanic_beam_sfx_fired = false
	_volc_hatch_open_sfx_fired = false
	_volc_hatch_close_sfx_fired = false
	_combat_anim_timer = 2.95
	volcanic_charge = 0.0
	alert_active = true
	shake_strength = 0.85
	_play_robo_anim("AN_DekaBase_VolcanicBuster", 0.14, 0.82, true)
	if bridge != null:
		bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.VOLCANIC_DARK)
		bridge.apply_bridge_impulse(Vector3(0.0, -0.32, 0.42), Vector3(11.0, 0.0, 0.0), false, 0.0)
	if sfx:
		sfx.play_mecha_sfx("volcanic_buster_charge", -0.5, 0.0)
		sfx.play_voice("vo_volcanic_buster", 1.0, true)
	cinema_beat_triggered.emit(Color(1.0, 0.64, 0.14), 0.24, 0.74, 2.75, 0.95, true)
	voice_line_triggered.emit("DEKAMASTER #100", "MỞ GIÁP NGỰC! VOLCANIC BUSTER — 60 TRIỆU MÃ LỰC — KHAI HỎA!! (SIÊU GIÁP CHỐNG NGÃ)")


func take_mecha_damage(raw_dmg: float, source_pos: Vector3) -> Dictionary:
	## 12,600-ton Anubicium Fortress Stability / Poise & Anti-Knockdown System:
	## - Perfect Guard (<=0.48s): 0 HP, 0 Poise, +40% Stability, +25% Charge & +35% Counter Overdrive!
	## - Normal Guard ([Shift]): 82% HP Block, minimal poise chip, NEVER knocked down!
	## - Super-Armor (Volcanic/Full Burst/Heavy Smash/Roar/Stomp): -35% HP dmg, NEVER canceled or knocked down!
	## - Unguarded: Fire Breath (480) / routine hits cause Armored Flinch + 6-DOF bridge quake without flopping over;
	##   only sustained unguarded massive Boss blows draining 100% Stability (when Gyro Lock is off) can knock DekaBase Robo down!
	var final_dmg := raw_dmg
	var label := "TRÚNG ĐÒN PLASMA!"
	var is_perfect_guard := false
	var has_sa := _has_super_armor()

	if _aegis_timer > 0.0 and form == Form.HQ:
		final_dmg = raw_dmg * 0.10
		label = "KHIÊN AEGIS CHẶN 90%!"
		if sfx:
			sfx.play_mecha_sfx("mecha_shield", -0.5, 0.02)
			sfx.play_sfx("deflect", -1.0, 0.04)
		if bridge != null:
			bridge.apply_bridge_impulse(Vector3(0.0, -0.18, 0.24), Vector3(6.5, 0.0, randf_range(-4.5, 4.5)), false, 0.0)
		var sp := global_position + Vector3(0.0, 44.0, -24.0)
		_spawn_projectile(sp, (source_pos - sp).normalized(), 260.0, "AEGIS COUNTER-REFLECT!", _mat_bolt_cyan, _mesh_bolt_sph)
		voice_line_triggered.emit("KHIÊN AEGIS HQ", "Khiên năng lượng đã hấp thụ 90% tia plasma & phản đòn ngược lại Quái vật!")
	elif _guard_active and form == Form.ROBO:
		_guard_blocked_this_hold = true
		if (_time - _guard_press_time) <= 0.48:
			is_perfect_guard = true
			final_dmg = 0.0
			poise = minf(max_poise, poise + 40.0)
			volcanic_charge = minf(100.0, volcanic_charge + 25.0)
			_counter_buff_timer = 5.0
			_hit_stop_timer = 0.042
			label = "CHẮN HOÀN HẢO (+25% NĂNG LƯỢNG · +35% PHẢN CÔNG)!"
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", -0.5, 0.02)
				sfx.play_sfx("deflect", -0.5, 0.03)
			_spawn_shockwave_ring(global_position + Vector3(0.0, 48.0, -24.0), Color(1.0, 0.90, 0.28))
			voice_line_triggered.emit(_pilot_speaker(), "CHẮN GIÁP HOÀN HẢO (PERFECT GUARD)! Hấp thụ 100% · +25% Volcanic · Đòn kế tiếp +35% SÁT THƯƠNG!")
		else:
			final_dmg = raw_dmg * 0.18
			poise = maxf(18.0, poise - maxf(4.0, raw_dmg * 0.012))
			label = "GIÁP ANUBICIUM CHẶN 82%% (ỔN ĐỊNH %d%%)!" % int(poise)
			if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -2.5, 0.04)
	elif form == Form.ROBO and has_sa:
		final_dmg = raw_dmg * 0.65
		_poise_regen_delay = 2.0
		poise = maxf(14.0, poise - clampf(raw_dmg * 0.022, 6.0, 20.0))
		label = "SIÊU GIÁP ANUBICIUM · CHỐNG NGÃ (ỔN ĐỊNH %d%%)!" % int(poise)
		if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -2.0, 0.04)
		_spawn_shockwave_ring(global_position + Vector3(0.0, 56.0, -16.0), Color(0.28, 0.92, 1.0))
		if bridge != null:
			bridge.apply_bridge_impulse(Vector3(randf_range(-0.18, 0.18), -0.32, 0.36), Vector3(11.0, 0.0, randf_range(-10.0, 10.0)), false, 0.12)
	else:
		if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -1.5, 0.04)
		if form != Form.ROBO and bridge != null:
			bridge.apply_bridge_impulse(Vector3(randf_range(-0.22, 0.22), -0.36, 0.42), Vector3(13.0, 0.0, randf_range(-12.0, 12.0)), raw_dmg >= 550.0, 0.22 if raw_dmg >= 550.0 else 0.0)

	hp = maxf(500.0, hp - final_dmg) # Sandbox floor at 500 HP so player never hard-locks
	shake_strength = maxf(shake_strength, 0.65 if final_dmg > 240.0 else 0.26)
	# Real 2004 Toei `ep49/e_038.jpg` Hit Reaction: Torso Gasoline Pyro Fireball + Black Soot + Jagged Electric-Blue Lightning Arcs!
	if form != Form.HQ and raw_dmg >= 120.0:
		var hit_hull := global_position + Vector3(randf_range(-10.0, 10.0), 54.0 if form == Form.ROBO else 24.0, -14.0)
		_spawn_electric_arcs_on_hull(hit_hull, 6 if not is_perfect_guard else 8, 18.0, 0.72, is_perfect_guard)
		if not is_perfect_guard:
			_spawn_toei_pyro_explosion(hit_hull, clampf(raw_dmg / 380.0, 0.65, 1.45), true)

	# Real 12,600-ton Fortress Stability Reactions (Hạn chế ngã — ưu tiên trụ chân, rung buồng lái & phản đòn!)
	if form == Form.ROBO and _knockdown_timer <= 0.0:
		if _guard_active:
			trigger_robo_guard_impact(source_pos, is_perfect_guard)
		elif not has_sa:
			_poise_regen_delay = 2.6
			var poise_dmg := clampf(raw_dmg * 0.04, 4.0, 12.0) if raw_dmg < 300.0 else (22.0 if raw_dmg < 550.0 else (38.0 if raw_dmg < 750.0 else 50.0))
			poise = maxf(0.0, poise - poise_dmg)
			if poise <= 0.0 and _knockdown_immunity_timer <= 0.0 and raw_dmg >= 550.0:
				trigger_robo_knockdown(source_pos)
			elif poise <= 0.0:
				poise = 55.0
				trigger_robo_hit_stagger(source_pos)
				label = "CON QUAY CÂN BẰNG 12.600 TẤN GIỮ VỮNG — CHỐNG NGÃ!"
				voice_line_triggered.emit("HỆ THỐNG CÂN BẰNG", "Con quay 12.600 tấn đã khóa trụ chân — DekaBase Robo KHÔNG BỊ NGÃ!")
			elif poise <= 34.0 and raw_dmg >= 550.0:
				trigger_robo_hit_stagger(source_pos)
			else:
				# Heavy Armored Flinch ONLY: keeps player in full control while transmitting 12,600-ton impact into the Bridge!
				var push_f := (global_position - source_pos)
				push_f.y = 0.0
				var pdir := push_f.normalized() if push_f.length_squared() > 0.01 else global_transform.basis.z
				_knockback_vel = pdir * (11.0 if raw_dmg >= 450.0 else 5.5)
				_spawn_shockwave_ring(global_position + Vector3(0.0, 56.0, -14.0), Color(1.0, 0.56, 0.18))
				if bridge != null:
					var f_sc := clampf(raw_dmg / 520.0, 0.45, 1.15)
					bridge.apply_bridge_impulse(
						Vector3(randf_range(-0.24, 0.24) * f_sc, -0.34 * f_sc, 0.42 * f_sc),
						Vector3(12.5 * f_sc, 0.0, randf_range(-13.0, 13.0) * f_sc),
						raw_dmg >= 450.0,
						0.18 if raw_dmg >= 450.0 else 0.0
					)
				label = "GIÁP 12.600 TẤN CHỊU ĐÒN (ỔN ĐỊNH %d%%)!" % int(poise)
	mecha_damage_taken.emit(final_dmg, label)
	return {"damage": final_dmg, "label": label, "poise": poise, "knocked_down": _knockdown_timer > 0.0}


func _find_primary_boss() -> TrainingDummy:
	if is_instance_valid(_cached_boss) and _cached_boss.entity_enabled and not _cached_boss.is_ko:
		return _cached_boss
	_cached_boss = null
	if _time - _boss_miss_t < 0.5:
		return null
	if _time - _grp_cache_t >= 1.0 or _grp_dummies_cache.is_empty():
		_grp_cache_t = _time
		_grp_dummies_cache = get_tree().get_nodes_in_group("training_dummies")
	for node in _grp_dummies_cache:
		if is_instance_valid(node) and node is TrainingDummy:
			var td := node as TrainingDummy
			if td.entity_enabled and not td.is_ko and td.preset == TrainingDummy.Preset.GIANT_MECHANOID:
				_cached_boss = td
				return _cached_boss
	_boss_miss_t = _time
	return null


func _acquire_pool_bolt(par: Node, msh: Mesh, mat: Material) -> MeshInstance3D:
	if not _pool_bolts.is_empty():
		var b: MeshInstance3D = _pool_bolts.pop_back()
		if is_instance_valid(b):
			b.mesh = msh; b.material_override = mat; b.scale = Vector3.ONE; b.visible = true
			return b
	var nb := MeshInstance3D.new()
	nb.mesh = msh; nb.material_override = mat
	nb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	par.add_child(nb)
	return nb


func _release_pool_bolt(b: MeshInstance3D) -> void:
	if is_instance_valid(b):
		b.visible = false
		if _pool_bolts.size() < 24:
			_pool_bolts.append(b)
		else:
			b.queue_free()


func _spawn_pool_mflare(par: Node, pos: Vector3, s0: float, dur: float, qa_hold: bool = false) -> void:
	if qa_hold:
		var mf_qa := MeshInstance3D.new(); mf_qa.mesh = _mesh_bolt_sph; mf_qa.material_override = _mat_missile_plume
		mf_qa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mf_qa.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		par.add_child(mf_qa); mf_qa.global_position = pos; mf_qa.scale = Vector3.ONE * s0
		return
	var mf: MeshInstance3D = null
	if not _pool_mflares.is_empty():
		var cand: MeshInstance3D = _pool_mflares.pop_back()
		if is_instance_valid(cand):
			mf = cand
	if mf == null:
		mf = MeshInstance3D.new(); mf.mesh = _mesh_bolt_sph; mf.material_override = _mat_missile_plume
		mf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mf.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		par.add_child(mf)
	mf.global_position = pos; mf.scale = Vector3.ONE * s0; mf.visible = true
	_active_mflares.append({"node": mf, "t": 0.0, "dur": dur, "s0": s0})


func _acquire_pool_missile(par: Node) -> MeshInstance3D:
	if not _pool_missiles.is_empty():
		var ms: MeshInstance3D = _pool_missiles.pop_back()
		if is_instance_valid(ms):
			ms.visible = true
			var tr_p := ms.get_node_or_null("MissileTrail") as Trail3D
			if tr_p != null:
				tr_p.clear()
				tr_p.emitting = false
			return ms
	var ms := MeshInstance3D.new()
	ms.mesh = _mesh_missile_cap; ms.material_override = _mat_missile_red
	ms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ms.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var plume := MeshInstance3D.new()
	plume.mesh = _mesh_bolt_sph; plume.material_override = _mat_missile_plume
	plume.position = Vector3(0.0, -3.4, 0.0); plume.scale = Vector3(0.75, 1.95, 0.75)
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; plume.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ms.add_child(plume)
	if _trail_mat != null:
		var tr := Trail3D.new()
		tr.name = "MissileTrail"
		tr.position = Vector3(0.0, -3.8, 0.0)
		tr.width = 2.4
		tr.lifetime = 0.65
		tr.max_length = 68.0
		tr.min_section_length = 0.75
		tr.material = _trail_mat
		tr.color_gradient = _trail_grad
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tr.emitting = false
		ms.add_child(tr)
	par.add_child(ms)
	return ms


func _release_pool_missile(ms: MeshInstance3D) -> void:
	if is_instance_valid(ms):
		var tr := ms.get_node_or_null("MissileTrail") as Trail3D
		if tr != null:
			tr.emitting = false
			tr.clear()
		ms.visible = false
		if _pool_missiles.size() < 20:
			_pool_missiles.append(ms)
		else:
			ms.queue_free()


func _spawn_projectile(start_pos: Vector3, dir: Vector3, dmg: float, atk_name: String, mat: Material, msh: Mesh, align_cyl: bool = false, is_flak: bool = false) -> void:
	var par := get_parent()
	if par == null:
		return
	var bolt := _acquire_pool_bolt(par, msh, mat)
	bolt.global_position = start_pos
	var ndir := dir.normalized()
	if align_cyl:
		bolt.look_at(start_pos + ndir * 10.0, Vector3.UP)
		bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var end_pos := start_pos + ndir * 390.0
	var hit_target: Node3D = null
	var best_t := 390.0
	_refresh_combat_target_groups()
	for grp_arr in [_grp_dummies_cache, _grp_enemies_cache]:
		for node in grp_arr:
			if not (node is Node3D) or node.get("is_ko") == true or node.get("entity_enabled") == false:
				continue
			var is_giant := (node is TrainingDummy and (node as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
			var tgt_c := (node as Node3D).global_position + Vector3(0.0, 38.0 if is_giant else 1.2, 0.0)
			var rel := tgt_c - start_pos
			var proj := rel.dot(ndir)
			if proj > 5.0 and proj < best_t:
				var perp := (rel - ndir * proj).length()
				var rad := 28.0 if is_giant else 4.2
				if perp <= rad:
					best_t = proj; hit_target = node as Node3D; end_pos = start_pos + ndir * proj

	var flight_t := clampf(best_t / 340.0, 0.14, 0.85)
	_spawn_pool_mflare(par, start_pos, 1.85 if is_flak else 1.35, 0.16, false)
	_active_bolts.append({
		"node": bolt, "p0": start_pos, "p1": end_pos, "t": 0.0, "dur": flight_t,
		"hit_target": hit_target, "dmg": dmg, "atk": atk_name, "mat": mat, "ndir": ndir, "is_flak": is_flak
	})


func _ensure_flak_pool(par: Node) -> void:
	if not _pool_flak_puffs.is_empty():
		return
	for fi in 8:
		var pm := ShaderMaterial.new(); pm.shader = SH_DUST_CLOUD
		pm.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
		pm.set_shader_parameter("top_color", Color(0.28, 0.34, 0.42, 0.88))
		pm.set_shader_parameter("shadow_color", Color(0.06, 0.07, 0.09, 0.94))
		pm.set_shader_parameter("ember_color", Color(0.24, 0.92, 1.0, 1.0))
		pm.set_shader_parameter("ember_strength", 2.8); pm.set_shader_parameter("soft_depth_m", 2.2)
		pm.set_shader_parameter("noise_scale", 0.24); pm.set_shader_parameter("seed_offset", float(fi) * 5.7)
		var pmi := MeshInstance3D.new(); pmi.mesh = _env_mesh_puff; pmi.material_override = pm
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		pmi.visible = false
		par.add_child(pmi)
		_pool_flak_puffs.append({"mi": pmi, "mat": pm, "t": -1.0})


func _spawn_flak_airburst(pos: Vector3, qa_hold: bool = false) -> void:
	var par := get_parent()
	if par == null or _env_dust_mats.is_empty():
		return
	if qa_hold:
		var pm := ShaderMaterial.new(); pm.shader = SH_DUST_CLOUD
		pm.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
		pm.set_shader_parameter("top_color", Color(0.28, 0.34, 0.42, 0.88))
		pm.set_shader_parameter("shadow_color", Color(0.06, 0.07, 0.09, 0.94))
		pm.set_shader_parameter("ember_color", Color(0.24, 0.92, 1.0, 1.0))
		pm.set_shader_parameter("ember_strength", 2.8); pm.set_shader_parameter("soft_depth_m", 2.2)
		pm.set_shader_parameter("noise_scale", 0.24); pm.set_shader_parameter("seed_offset", randf_range(0.0, 40.0))
		var pmi := MeshInstance3D.new(); pmi.mesh = _env_mesh_puff; pmi.material_override = pm
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		par.add_child(pmi); pmi.global_position = pos; pmi.scale = Vector3.ONE * 2.8
		_spawn_pool_mflare(par, pos, 2.6, 0.22, true)
		return
	_ensure_flak_pool(par)
	var fp: Dictionary = _pool_flak_puffs[_pool_flak_cursor]
	_pool_flak_cursor = (_pool_flak_cursor + 1) % _pool_flak_puffs.size()
	var pmi: MeshInstance3D = fp["mi"]
	var pm: ShaderMaterial = fp["mat"]
	if is_instance_valid(pmi):
		pmi.global_position = pos; pmi.scale = Vector3.ONE * 2.8; pmi.visible = true
		pm.set_shader_parameter("fade_alpha", 1.0)
		fp["t"] = 0.0
	_spawn_pool_mflare(par, pos, 2.6, 0.22, false)


func _launch_homing_salvo(count: int, dmg_each: float, atk_name: String, launch_y: float, spread_x: float, qa_freeze_midflight: bool = false) -> void:
	## Pass 9 True Quadratic Bezier Homing Missiles with Curling White Toei Smoke Trails + Pooled HDR Exhaust Plumes (0 runtime GC!)
	var par := get_parent()
	if par == null:
		return
	var boss := _find_primary_boss()
	var tgt_pos := (boss.global_position + Vector3(0.0, 42.0, 0.0)) if boss != null else (global_position - global_transform.basis.z * 220.0 + Vector3(0.0, 36.0, 0.0))
	var hand_l := _get_bone_world_pos(_b_muzzle_hand_l, Vector3(-26.0, launch_y, -20.0))
	var hand_r := _get_bone_world_pos(_b_muzzle_hand_r, Vector3( 26.0, launch_y, -20.0))
	for i in count:
		var side := -1.0 if (i % 2 == 0) else 1.0
		var idx_f := float(i / 2)
		var start_p := (hand_l if side < 0.0 else hand_r) + global_transform.basis * Vector3(side * (idx_f * 1.4), (idx_f - 2.0) * 1.3, -2.0) if form == Form.ROBO else (global_position + global_transform.basis * Vector3(side * (spread_x * 0.65 + idx_f * 1.6), launch_y + idx_f * 1.2, -16.0))
		var apex_p := start_p.lerp(tgt_pos, 0.44) + global_transform.basis.x * (side * (24.0 + idx_f * 8.0)) + Vector3(0.0, 22.0 + idx_f * 6.5, 0.0)
		var end_off := Vector3(randf_range(-9.0, 9.0), randf_range(-10.0, 10.0), 0.0)
		var end_p := tgt_pos + end_off

		_spawn_pool_mflare(par, start_p, 1.35, 0.18, qa_freeze_midflight)

		var ms: MeshInstance3D = _acquire_pool_missile(par) if not qa_freeze_midflight else MeshInstance3D.new()
		if qa_freeze_midflight:
			ms.mesh = _mesh_missile_cap; ms.material_override = _mat_missile_red
			ms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ms.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			var plume := MeshInstance3D.new()
			plume.mesh = _mesh_bolt_sph; plume.material_override = _mat_missile_plume
			plume.position = Vector3(0.0, -3.4, 0.0); plume.scale = Vector3(0.75, 1.95, 0.75)
			plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; plume.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			ms.add_child(plume)
			par.add_child(ms)

		if qa_freeze_midflight:
			var u_now := clampf(0.28 + float(i % 5) * 0.11, 0.20, 0.78)
			var pos_now := _bezier2(start_p, apex_p, end_p, u_now)
			var tan_now := (_bezier2(start_p, apex_p, end_p, minf(0.99, u_now + 0.03)) - pos_now).normalized()
			ms.global_position = pos_now
			ms.look_at(pos_now + tan_now * 10.0, Vector3.UP); ms.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			var steps_s := 7
			for si in range(1, steps_s + 1):
				var us := u_now * (1.0 - float(si) / float(steps_s + 1))
				var sp_smoke := _bezier2(start_p, apex_p, end_p, us)
				_spawn_missile_smoke_puff(sp_smoke, lerpf(0.62, 1.55, float(si) / float(steps_s)), true)
		else:
			ms.global_position = start_p
			_active_missiles.append({
				"node": ms, "p0": start_p, "p1": apex_p, "p2": end_p, "end_off": end_off,
				"t": -float(i) * 0.045, "dur": 0.78, "smoke_cd": 0.0,
				"boss": boss, "dmg": dmg_each, "atk": atk_name, "idx": i
			})


func _bezier2(p0: Vector3, p1: Vector3, p2: Vector3, u: float) -> Vector3:
	var inv := 1.0 - u
	return p0 * (inv * inv) + p1 * (2.0 * inv * u) + p2 * (u * u)


func _spawn_missile_smoke_puff(pos_w: Vector3, sc: float, qa_hold: bool = false) -> void:
	var par := get_parent()
	if par == null or _env_steam_mats.is_empty():
		return
	if qa_hold:
		var mi := MeshInstance3D.new()
		mi.mesh = _env_mesh_puff
		mi.material_override = _env_steam_mats[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		par.add_child(mi)
		mi.global_position = pos_w
		mi.scale = Vector3.ONE * sc
		mi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		return
	if _env_steam_list.size() >= 64:
		return
	_env_steam_list.append({
		"pos": pos_w,
		"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
		"vel": Vector3(randf_range(-1.8, 1.8), randf_range(1.2, 3.0), randf_range(-1.8, 1.8)),
		"t": 0.0, "dur": 0.85, "s0": sc, "s1": sc * 2.1, "aspect": Vector3.ONE, "seed": randf_range(0.0, 24.0)
	})


func _step_active_missiles(dt: float) -> void:
	var i := _active_missiles.size() - 1
	while i >= 0:
		var m: Dictionary = _active_missiles[i]
		var ms := m["node"] as MeshInstance3D
		if not is_instance_valid(ms):
			_active_missiles.remove_at(i); i -= 1; continue
		m["t"] = float(m["t"]) + dt
		var t_cur := float(m["t"])
		if t_cur < 0.0:
			ms.visible = false; i -= 1; continue
		ms.visible = true
		var tr_m := ms.get_node_or_null("MissileTrail") as Trail3D
		if tr_m != null and not tr_m.emitting:
			tr_m.clear()
			tr_m.emitting = true
		var u := clampf(t_cur / maxf(0.1, float(m["dur"])), 0.0, 1.0)
		var p0: Vector3 = m["p0"]; var p1: Vector3 = m["p1"]
		var boss_trk: Node3D = m["boss"]
		var p2: Vector3 = m["p2"]
		if is_instance_valid(boss_trk) and boss_trk.get("is_ko") != true and boss_trk.get("entity_enabled") != false:
			var eoff: Vector3 = m.get("end_off", Vector3.ZERO)
			p2 = boss_trk.global_position + Vector3(0.0, 42.0, 0.0) + eoff
			m["p2"] = p2
		var pos_now := _bezier2(p0, p1, p2, u)
		var nxt := _bezier2(p0, p1, p2, minf(1.0, u + 0.04))
		ms.global_position = pos_now
		if (nxt - pos_now).length_squared() > 0.01:
			ms.look_at(nxt, Vector3.UP); ms.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		m["smoke_cd"] = float(m["smoke_cd"]) - dt
		if float(m["smoke_cd"]) <= 0.0 and u < 0.94:
			m["smoke_cd"] = 0.055
			_spawn_missile_smoke_puff(pos_now, 0.72)
		if u >= 1.0:
			var boss: Node3D = m["boss"]
			if int(m["idx"]) % 2 == 0:
				_spawn_toei_pyro_explosion(p2, 0.82, true)
			elif int(m["idx"]) == 5:
				_trigger_fx_bounce_light(p2, Color(1.0, 0.56, 0.14), 22.0, 84.0, 0.34)
			if is_instance_valid(boss) and boss.get("is_ko") != true and boss.get("entity_enabled") != false and boss.has_method("apply_hit"):
				if int(m["idx"]) % 3 == 0:
					_spawn_shockwave_ring(p2, Color(1.0, 0.52, 0.14))
				var mdir := (p2 - p0).normalized()
				if boss.apply_hit(float(m["dmg"]), p2, mdir, str(m["atk"])) and sfx != null:
					sfx.play_sfx("explosion", -4.5, 0.07, 1.04)
				if boss.has_method("apply_giant_impulse"):
					boss.apply_giant_impulse(mdir * 3.2)
			_release_pool_missile(ms)
			_active_missiles.remove_at(i)
		i -= 1
	var bi := _active_bolts.size() - 1
	while bi >= 0:
		var bd: Dictionary = _active_bolts[bi]
		var bolt: MeshInstance3D = bd["node"]
		if not is_instance_valid(bolt):
			_active_bolts.remove_at(bi); bi -= 1; continue
		var bt := float(bd["t"]) + dt
		bd["t"] = bt
		var frac := clampf(bt / maxf(0.05, float(bd["dur"])), 0.0, 1.0)
		var p1: Vector3 = bd["p1"]
		bolt.global_position = (bd["p0"] as Vector3).lerp(p1, frac)
		if frac >= 1.0:
			var ht: Node3D = bd["hit_target"]
			if is_instance_valid(ht) and ht.has_method("apply_hit"):
				var bmat: Material = bd["mat"]
				_spawn_shockwave_ring(p1, Color(1.0, 0.86, 0.34) if bmat == _mat_bolt_gold else (Color(0.24, 1.0, 0.56) if bmat == _mat_bolt_emerald else Color(0.28, 0.94, 1.0)))
				if bool(bd["is_flak"]):
					_spawn_flak_airburst(p1)
				if ht.apply_hit(float(bd["dmg"]), p1, bd["ndir"] as Vector3, str(bd["atk"])) and sfx != null:
					if ht is TrainingDummy and (ht as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID:
						sfx.play_sfx("explosion", -4.0, 0.06, 0.94)
						if ht.has_method("apply_giant_impulse"):
							ht.apply_giant_impulse((bd["ndir"] as Vector3) * 2.8)
					else:
						sfx.play_sfx("hit_spark", -4.0, 0.06)
			_release_pool_bolt(bolt)
			_active_bolts.remove_at(bi)
		bi -= 1
	var fi := _active_mflares.size() - 1
	while fi >= 0:
		var fd: Dictionary = _active_mflares[fi]
		var mf: MeshInstance3D = fd["node"]
		if not is_instance_valid(mf):
			_active_mflares.remove_at(fi); fi -= 1; continue
		var ft := float(fd["t"]) + dt
		fd["t"] = ft
		var frac := clampf(ft / maxf(0.04, float(fd["dur"])), 0.0, 1.0)
		if frac >= 1.0:
			mf.visible = false
			if _pool_mflares.size() < 24:
				_pool_mflares.append(mf)
			else:
				mf.queue_free()
			_active_mflares.remove_at(fi)
		else:
			mf.scale = Vector3.ONE * lerpf(float(fd["s0"]), 0.05, frac)
		fi -= 1
	for fp in _pool_flak_puffs:
		var ft2 := float(fp["t"])
		if ft2 < 0.0:
			continue
		ft2 += dt
		var pmi: MeshInstance3D = fp["mi"]
		if ft2 >= 0.48 or not is_instance_valid(pmi):
			fp["t"] = -1.0
			if is_instance_valid(pmi):
				pmi.visible = false
		else:
			fp["t"] = ft2
			var f := ft2 / 0.48
			pmi.scale = Vector3.ONE * lerpf(2.8, 4.6, 1.0 - (1.0 - f) * (1.0 - f))
			(fp["mat"] as ShaderMaterial).set_shader_parameter("fade_alpha", 1.0 - f)
	for mc_slot in _pool_mach_cones:
		var mct := float(mc_slot["t"])
		if mct < 0.0:
			continue
		mct += dt
		var mmi: MeshInstance3D = mc_slot["mi"]
		if mct >= 0.38 or not is_instance_valid(mmi):
			mc_slot["t"] = -1.0
			if is_instance_valid(mmi):
				mmi.visible = false
		else:
			mc_slot["t"] = mct
			var mf_p := mct / 0.38
			var ease_p := 1.0 - (1.0 - mf_p) * (1.0 - mf_p)
			mmi.scale = Vector3(lerpf(0.45, 1.55, ease_p), lerpf(0.45, 1.45, ease_p), lerpf(0.45, 1.55, ease_p))
			(mc_slot["mat"] as ShaderMaterial).set_shader_parameter("alpha_mul", lerpf(0.94, 0.0, mf_p))


func _spawn_kick_mach_cone(pos: Vector3, fwd_dir: Vector3, qa_hold: bool = false) -> void:
	## Directional White-Gold Mach Shock-Cone erupting from Robo's 12,600-ton Breaching Kick boot (zero-alloc 3-slot pool!)
	var par := get_parent()
	if par == null:
		return
	if _pool_mach_cones.is_empty():
		for _ci in range(3):
			var p_mc := MeshInstance3D.new()
			p_mc.mesh = _mesh_mach_cone
			var p_mat := ShaderMaterial.new(); p_mat.shader = _sh_mach_cone
			p_mat.set_shader_parameter("cone_col", Vector3(1.0, 0.84, 0.34))
			p_mat.set_shader_parameter("alpha_mul", 0.0)
			p_mc.material_override = p_mat
			p_mc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p_mc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			p_mc.visible = false
			par.add_child(p_mc)
			_pool_mach_cones.append({"mi": p_mc, "mat": p_mat, "t": -1.0})
	var slot: Dictionary = _pool_mach_cones[_pool_mach_cursor]
	_pool_mach_cursor = (_pool_mach_cursor + 1) % _pool_mach_cones.size()
	var mc: MeshInstance3D = slot["mi"]
	var mat: ShaderMaterial = slot["mat"]
	mat.set_shader_parameter("alpha_mul", 0.94)
	mc.visible = true
	var nd := fwd_dir.normalized()
	mc.global_position = pos + nd * 6.0
	mc.look_at(pos + nd * 40.0, Vector3.UP)
	mc.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	if qa_hold:
		mc.scale = Vector3(1.15, 1.15, 1.15)
		slot["t"] = -1.0
		return
	mc.scale = Vector3(0.45, 0.45, 0.45)
	slot["t"] = 0.0


func _spawn_ground_shockwave(pos: Vector3, col: Color, max_scale: float = 3.6, dur: float = 0.56, qa_hold: bool = false, alpha_a0: float = 0.88) -> void:
	## Pass 9 ZERO-DONUT Feathered Additive Fresnel Pressure-Wave Disc hugging the asphalt (zero-alloc pooled!)
	if _shock_pool.is_empty():
		return
	var slot := _shock_pool_idx
	_shock_pool_idx = (_shock_pool_idx + 1) % _shock_pool.size()
	var r := _shock_pool[slot]
	var mat := _shock_mats[slot]
	mat.set_shader_parameter("ring_col", Vector3(col.r, col.g, col.b))
	mat.set_shader_parameter("alpha_mul", alpha_a0)
	r.visible = true
	r.rotation = Vector3.ZERO
	r.global_position = Vector3(pos.x, maxf(0.18, pos.y), pos.z)
	if qa_hold:
		r.scale = Vector3(max_scale, 1.0, max_scale)
		for k in range(_shock_active.size() - 1, -1, -1):
			if _shock_active[k]["node"] == r:
				_shock_active.remove_at(k)
		return
	r.scale = Vector3(0.55, 1.0, 0.55)
	for sd in _shock_active:
		if sd["node"] == r:
			sd["t"] = 0.0; sd["dur"] = dur; sd["s0"] = 0.55; sd["s1"] = max_scale; sd["a0"] = alpha_a0
			return
	_shock_active.append({"node": r, "mat": mat, "t": 0.0, "dur": dur, "s0": 0.55, "s1": max_scale, "a0": alpha_a0})


func _spawn_shockwave_ring(pos: Vector3, col: Color) -> void:
	if _shock_pool.is_empty():
		return
	var slot := _shock_pool_idx
	_shock_pool_idx = (_shock_pool_idx + 1) % _shock_pool.size()
	var r := _shock_pool[slot]
	var mat := _shock_mats[slot]
	mat.set_shader_parameter("ring_col", Vector3(col.r, col.g, col.b))
	mat.set_shader_parameter("alpha_mul", 0.90)
	r.visible = true
	r.global_position = pos
	r.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	r.scale = Vector3(0.45, 1.0, 0.45)
	for sd in _shock_active:
		if sd["node"] == r:
			sd["t"] = 0.0; sd["dur"] = 0.36; sd["s0"] = 0.45; sd["s1"] = 2.4; sd["a0"] = 0.90
			return
	_shock_active.append({"node": r, "mat": mat, "t": 0.0, "dur": 0.36, "s0": 0.45, "s1": 2.4, "a0": 0.90})


func qa_spawn_hq_flak_showcase() -> void:
	## Deterministic live HQ Flak: 6 bold HDR cyan-white tracer bolts + twin shoulder turret muzzle bursts + 2 mid-air flak bursts!
	var par := get_parent()
	if par == null: return
	var bolt_m := CylinderMesh.new(); bolt_m.top_radius = 0.62; bolt_m.bottom_radius = 0.62; bolt_m.height = 16.5; bolt_m.radial_segments = 12
	var m_flak := _mk_laser_shader_mat(Color(0.95, 0.99, 1.0), Color(0.16, 0.90, 1.0), 18.0, 5.2, 18.0, 0.98, 2.2, 0.0)
	var boss := _find_primary_boss()
	for sx in [-20.0, 20.0]:
		var sp := global_position + global_transform.basis * Vector3(sx, 49.0, -21.0)
		var tgt := (boss.global_position + Vector3(sx * 1.1, 62.0, 12.0)) if boss != null else (sp - global_transform.basis.z * 140.0 + Vector3(0.0, 14.0, 0.0))
		var dir := (tgt - sp).normalized()
		var mf := MeshInstance3D.new(); mf.mesh = _mesh_bolt_sph; mf.material_override = _mat_missile_plume
		mf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		par.add_child(mf); mf.global_position = sp; mf.scale = Vector3.ONE * 3.4
		for f_u in [0.16, 0.34, 0.54]:
			var bp := sp.lerp(tgt, f_u) + Vector3(0.0, sin(f_u * PI) * 4.5, 0.0)
			var bolt := MeshInstance3D.new(); bolt.mesh = bolt_m; bolt.material_override = m_flak
			bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			par.add_child(bolt); bolt.global_position = bp
			bolt.look_at(bp + dir * 10.0, Vector3.UP); bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		_spawn_flak_airburst(sp.lerp(tgt, 0.44) + Vector3(0.0, 6.0, 0.0), true)


func qa_spawn_crawler_barrage_showcase() -> void:
	## Deterministic live Crawler 16-Barrel Emerald Streams + Glowing 4x4 Turrets + 8 Bezier Missiles w/ White Smoke!
	var par := get_parent()
	if par == null: return
	_crawler_flare_timer = 9.0
	var boss := _find_primary_boss()
	var tgt_c := (boss.global_position + Vector3(0.0, 40.0, 0.0)) if boss != null else (global_position - global_transform.basis.z * 150.0 + Vector3(0.0, 34.0, 0.0))
	for sx in [-14.2, -10.4, 10.4, 14.2]:
		var sp := global_position + global_transform.basis * Vector3(sx, 28.0, -18.5)
		var dir := (tgt_c + Vector3(sx * 0.35, 0.0, 0.0) - sp).normalized()
		for u_b in [0.18, 0.48, 0.78]:
			var bolt := MeshInstance3D.new(); bolt.mesh = _mesh_emerald_beam; bolt.material_override = _mat_bolt_emerald
			bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			par.add_child(bolt); bolt.global_position = sp.lerp(tgt_c, u_b)
			bolt.look_at(bolt.global_position + dir * 10.0, Vector3.UP); bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_launch_homing_salvo(8, 90.0, "FORTRESS HOMING MISSILE!", 28.0, 16.0, true)


func _compute_stride_pulse() -> float:
	## 12,600-ton Bipedal Gait Momentum Modulation (0.80 heavy shock-absorption dip at footplant -> 1.18 leg push-off surge, mean = 1.00!)
	if form != Form.ROBO:
		return 1.0
	if _robo_anim == null or not _robo_anim.active or not _robo_anim.is_playing():
		# Zero-GPU-cost 1P Cockpit virtual stride phase clock!
		if _fp_stride_t <= 0.001:
			return 1.0
		var s1p := sin(_fp_stride_t * PI)
		return 0.80 + 0.38 * (s1p * s1p)
	var an := String(_cur_robo_anim)
	var t := _robo_anim.current_animation_position
	var phase := -1.0
	if an.begins_with("AN_DekaBase_Walk_Back"):
		phase = (t - 0.72) * PI / 0.76
	elif an.begins_with("AN_DekaBase_Walk"):
		phase = (t - 0.40) * PI / 0.80
	elif an.begins_with("AN_DekaBase_Sprint_Charge"):
		phase = (t - 0.28) * PI / 0.60
	elif an.begins_with("AN_DekaBase_Strafe_"):
		phase = (t - 0.60) * PI / 0.48
	else:
		return 1.0
	# At footplant (phase = 0, PI, 2*PI): sin^2 = 0 -> 0.80 (heavy planting mass absorption!)
	# At mid-swing push-off (phase = PI/2): sin^2 = 1 -> 1.18 (massive hydraulic leg drive!)
	var swing := sin(phase)
	return 0.80 + 0.38 * (swing * swing)


func _step_1p_cockpit_footstep_clock(delta: float, fwd_speed: float, lat_speed: float, sprint_charging: bool) -> void:
	## Fires exact 12,600-ton footstep audio, 6-DOF bridge quake, and street shockwaves while in 1P Cockpit (0 hidden mesh skinning cost!)
	if form != Form.ROBO or _is_transforming or _volcanic_firing or _knockdown_timer > 0.0 or _stagger_timer > 0.0 or _crouch_active:
		return
	if _robo_anim != null and _robo_anim.active:
		_fp_stride_t = 0.0
		return
	var step_period := 0.0
	var base_int := 1.0
	var is_sprint := false
	var step_pitch := 0.80
	if absf(lat_speed) > 1.2 and absf(lat_speed) >= absf(fwd_speed):
		var sr := clampf((absf(lat_speed) * 3.6) / 48.9, 0.65, 1.15)
		step_period = 0.54 / sr
		base_int = 0.90
		step_pitch = 0.84
	elif sprint_charging and speed_kmh > 52.0:
		var sp_r := clampf(speed_kmh / 108.0, 0.70, 1.12)
		step_period = 0.60 / sp_r
		base_int = 1.62
		is_sprint = true
		step_pitch = 0.74
	elif speed_kmh > 3.6:
		var nat_kmh := 48.6 if fwd_speed < -0.8 else 54.0
		var wr := clampf(speed_kmh / nat_kmh, 0.62, 1.15)
		step_period = (0.76 if fwd_speed < -0.8 else 0.80) / wr
		base_int = (0.96 if fwd_speed < -0.8 else 1.12) * clampf(0.84 + speed_kmh / 120.0, 0.86, 1.42)
		step_pitch = 0.80
	elif absf(_turn_ang_vel) > 0.12:
		step_period = 0.62
		base_int = 0.82
		step_pitch = 0.83
	else:
		_fp_stride_t = 0.0
		return
	_fp_stride_t += delta / maxf(0.25, step_period)
	if _fp_stride_t >= 1.0:
		_fp_stride_t -= 1.0
		_fp_stride_side = -_fp_stride_side
		if sfx:
			sfx.play_mecha_sfx("mecha_step", 0.8 if is_sprint else 0.0, 0.03, step_pitch + (0.03 if _fp_stride_side < 0.0 else 0.0))
			sfx.play_mecha_sfx("transform_lock_clank", -7.5 if is_sprint else -8.8, 0.03, 0.74)
		_trigger_footstep_physics(_fp_stride_side, base_int, is_sprint, -5.0 if is_sprint else -4.0)


func _trigger_footstep_physics(side_sign: float, intensity: float = 1.0, with_sparks: bool = false, fwd_offset: float = -4.0) -> void:
	## Complete 12,600-ton 3D Footstep Physics: Tectonic Seismic Drop + Upper-Body Weight Compression + Dust/Debris/Steam + 6-DOF Bridge Quake!
	var b_idx := _b_foot_r if side_sign > 0.0 else _b_foot_l
	var foot_w := _get_bone_world_pos(b_idx, Vector3(side_sign * 15.2, 0.85, fwd_offset))
	foot_w.y = 0.85
	shake_strength = maxf(shake_strength, 0.30 * intensity)
	_cam_quake_vel += Vector3(side_sign * 4.0 * intensity, -18.5 * intensity, 0.0)
	_cam_quake_roll_vel += side_sign * 13.5 * intensity
	_step_body_pitch_vel += 13.5 * intensity
	_step_body_roll_vel += side_sign * 16.5 * intensity
	_chassis_heave_vel -= 3.4 * intensity
	if bridge != null:
		bridge.apply_bridge_impulse(
			Vector3(side_sign * 0.18 * intensity, -0.64 * intensity, 0.15 * intensity),
			Vector3(-8.4 * intensity, 0.0, side_sign * 17.8 * intensity),
			false,
			0.0
		)
	ground_quake_impulse.emit(foot_w, intensity * 1.15)
	_spawn_ground_shockwave(foot_w, Color(0.56, 0.52, 0.46) if with_sparks else Color(0.62, 0.59, 0.54), 2.1 + intensity * 0.95, 0.56, false, 0.34 if with_sparks else 0.46)
	var skid_dir := (global_transform.basis.z * 1.0) if with_sparks else Vector3.ZERO
	_spawn_dust_debris_cluster(foot_w, int(round(9.0 * intensity)), int(round(10.0 * intensity)), with_sparks, intensity, skid_dir)
	_spawn_asphalt_scuff(foot_w, 1.05 + intensity * 0.32, with_sparks)
	_spawn_fracture_decal(foot_w, intensity)
	RenderingServer.global_shader_parameter_set("spd_seismic_pulse", Vector4(foot_w.x, foot_w.y, foot_w.z, SpdHubWorld.current_sky_time))
	SpdHubWorld.emit_downwash(Vector4(foot_w.x, foot_w.z, 1.0 / 68.0, clampf(2.2 * intensity, 1.2, 3.6)))
	if intensity >= 1.04:
		var knee_w := to_global(Vector3(side_sign * 18.8, 24.5, -1.0))
		var vent_dir := (global_transform.basis.x * side_sign * 1.45 - global_transform.basis.z * 0.18 + Vector3(0.0, 0.22, 0.0)).normalized()
		_spawn_hydraulic_steam(knee_w, vent_dir, 10 if intensity >= 1.25 else 6)


func _spawn_dust_debris_cluster(center_w: Vector3, puff_count: int, debris_count: int, with_sparks: bool, intensity: float = 1.0, skid_dir_w: Vector3 = Vector3.ZERO) -> void:
	var par := get_parent()
	if par == null or _env_dust_mats.is_empty():
		return
	var pc := clampi(puff_count, 3, 24)
	var has_skid := skid_dir_w.length_squared() > 0.01
	var sk_n := skid_dir_w.normalized() if has_skid else Vector3.ZERO
	for i in pc:
		if _env_dust_list.size() >= 72:
			break
		var ang := float(i) * TAU / float(pc) + randf_range(-0.28, 0.28)
		var rad := randf_range(3.2, 10.5) * clampf(intensity, 0.75, 1.45)
		var p_w: Vector3
		if has_skid:
			# Directional billowing wake behind & flanking the skidding heels (keeps dark asphalt scuffs clearly readable!)
			var lat_n := Vector3(-sk_n.z, 0.0, sk_n.x)
			var side_fan := randf_range(-9.5, 9.5) * clampf(intensity, 0.8, 1.35)
			var back_trail := randf_range(2.5, 19.5) * clampf(intensity, 0.8, 1.4)
			p_w = Vector3(center_w.x, randf_range(1.4, 4.2), center_w.z) + sk_n * back_trail + lat_n * side_fan
		else:
			p_w = Vector3(center_w.x + cos(ang) * rad, randf_range(1.2, 3.6), center_w.z + sin(ang) * rad)
		var s0 := randf_range(0.88, 1.55) * clampf(intensity, 0.8, 1.35)
		var s1 := s0 * randf_range(2.1, 3.0)
		var vel := (sk_n * randf_range(18.0, 32.0) + Vector3(randf_range(-9.0, 9.0), randf_range(4.5, 10.5) * intensity, randf_range(-9.0, 9.0))) if has_skid else Vector3(cos(ang) * randf_range(8.0, 17.0) * intensity, randf_range(4.5, 10.0) * intensity, sin(ang) * randf_range(8.0, 17.0) * intensity)
		_env_dust_list.append({
			"pos": p_w,
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": vel, "t": 0.0, "dur": randf_range(1.25, 2.05), "s0": s0, "s1": s1,
			"aspect": Vector3(randf_range(0.9, 1.25), randf_range(0.75, 1.15), randf_range(0.9, 1.25)),
			"seed": randf_range(0.0, 24.0)
		})

	var dc := clampi(debris_count, 0, 20)
	for di in dc:
		if _env_debris_chunks.size() >= 68:
			break
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(16.0, 34.0) * clampf(intensity, 0.8, 1.55)
		var dpos := Vector3(center_w.x + cos(ang) * randf_range(5.5, 13.5), randf_range(1.0, 3.2), center_w.z + sin(ang) * randf_range(5.5, 13.5))
		var sc := randf_range(0.70, 1.45) * clampf(intensity, 0.85, 1.35)
		var dsc := Vector3(sc, sc * randf_range(0.50, 1.05), sc * randf_range(0.70, 1.35))
		_env_debris_chunks.append({
			"pos": dpos, "rot": Vector3.ZERO,
			"vel": Vector3(cos(ang) * spd, randf_range(17.0, 30.0) * intensity, sin(ang) * spd) + sk_n * (14.0 if has_skid else 0.0),
			"rot_v": Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
			"t": 0.0, "dur": randf_range(1.25, 1.85), "bounced": false, "base_s": dsc
		})

	if with_sparks:
		# Glowing golden-orange friction arc bursts right at the skidding heel-to-road contact seam (GPU MultiMesh pooled!)
		if _env_mat_spark_flash != null:
			for fi in 3:
				if _env_spark_flashes.size() >= 16:
					break
				var f_off := Vector3(randf_range(-5.5, 5.5), randf_range(1.2, 2.8), randf_range(-5.5, 5.5)) + sk_n * randf_range(-2.0, 6.0)
				var fs := Vector3.ONE * randf_range(1.5, 2.6)
				_env_spark_flashes.append({"pos": center_w + f_off, "vel": sk_n * 8.0, "t": 0.0, "dur": 0.45, "base_s": fs})
		for si in 28:
			if _env_sparks_list.size() >= 64:
				break
			var ang := float(si) * TAU / 28.0 + randf_range(-0.22, 0.22)
			var base_dir := (sk_n * 1.15 + Vector3(cos(ang) * 1.10, randf_range(0.38, 1.15), sin(ang) * 1.10)).normalized() if has_skid else Vector3(cos(ang), randf_range(0.35, 1.05), sin(ang)).normalized()
			var spos := Vector3(center_w.x + base_dir.x * randf_range(4.5, 10.5), randf_range(1.0, 4.4), center_w.z + base_dir.z * randf_range(4.5, 10.5))
			var sp_s := Vector3(randf_range(0.85, 1.45), randf_range(0.85, 1.45), randf_range(0.85, 1.65))
			_env_sparks_list.append({"pos": spos, "vel": base_dir * randf_range(20.0, 40.0), "t": 0.0, "dur": randf_range(0.55, 0.85), "base_s": sp_s})


func _spawn_hydraulic_steam(origin_w: Vector3, dir_w: Vector3, count: int = 10) -> void:
	if _mm_env_steam == null:
		return
	var nd := dir_w.normalized() if dir_w.length_squared() > 0.01 else Vector3.RIGHT
	for i in count:
		if _env_steam_list.size() >= 64:
			break
		var step_frac := float(i) / float(maxi(1, count - 1))
		var p_w := origin_w + nd * (step_frac * 13.5) + Vector3(randf_range(-1.2, 1.2), randf_range(-1.0, 1.0), randf_range(-1.2, 1.2))
		var s0 := lerpf(0.75, 1.45, step_frac)
		var vel := nd * randf_range(24.0, 42.0) + Vector3(randf_range(-3.5, 3.5), randf_range(3.0, 9.5), randf_range(-3.5, 3.5))
		_env_steam_list.append({
			"pos": p_w,
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": vel, "t": 0.0, "dur": randf_range(0.82, 1.22), "s0": s0, "s1": s0 * 2.8,
			"aspect": Vector3.ONE, "seed": randf_range(0.0, 24.0)
		})


func _spawn_asphalt_scuff(center_w: Vector3, sc: float = 1.0, elongated_skid: bool = false) -> void:
	if _scuff_pool.is_empty():
		return
	var slot := _scuff_pool_idx
	_scuff_pool_idx = (_scuff_pool_idx + 1) % _scuff_pool.size()
	var mi := _scuff_pool[slot]
	var mat := _scuff_mats[slot]
	mat.set_shader_parameter("fade_alpha", 0.94 if elongated_skid else 0.82)
	mat.set_shader_parameter("seed_offset", randf_range(0.0, 100.0))
	mi.visible = true
	mi.global_position = Vector3(center_w.x, 0.12, center_w.z) + (global_transform.basis.z * 8.5 if elongated_skid else Vector3.ZERO)
	mi.scale = Vector3(sc * (0.76 if elongated_skid else 1.0), 1.0, sc * (1.95 if elongated_skid else 1.08))
	mi.rotation = Vector3(0.0, rotation.y + (0.0 if elongated_skid else randf_range(-0.22, 0.22)), 0.0)
	for sd in _env_scuffs:
		if sd["node"] == mi:
			sd["t"] = 0.0; sd["dur"] = 11.5
			return
	_env_scuffs.append({"node": mi, "mat": mat, "t": 0.0, "dur": 11.5})


func _init_decal_and_trail_pools() -> void:
	var par: Node = get_parent() if get_parent() != null else self
	# Procedural radial ground crack + basalt scorch texture (128x128 RGBA8 generated once!)
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for py in 128:
		for px in 128:
			var dx := (float(px) - 63.5) / 60.0
			var dy := (float(py) - 63.5) / 60.0
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var rays_w := maxf(0.0, cos(ang * 9.0 + sin(r * 7.5) * 1.4))
			var rays := pow(rays_w, 14.0)
			var rays_edge := clampf(pow(rays_w, 5.5) - rays, 0.0, 1.0)
			var sub_r := pow(maxf(0.0, sin(ang * 15.0 - cos(r * 5.2) * 1.6)), 18.0) * 0.72
			var radial_env := clampf(1.0 - smoothstep(0.18, 0.96, r), 0.0, 1.0)
			var core_scorch := clampf(1.0 - smoothstep(0.0, 0.55, r), 0.0, 1.0) * 0.44
			var crack_hit := clampf((rays + sub_r) * radial_env, 0.0, 1.0)
			var dusty_edge := clampf(rays_edge * radial_env * 0.85, 0.0, 1.0)
			var alpha := clampf(crack_hit * 0.96 + dusty_edge * 0.58 + core_scorch, 0.0, 0.94) * (1.0 - smoothstep(0.84, 1.0, r))
			var shade := lerpf(lerpf(0.05, 0.38, dusty_edge), 0.025, crack_hit)
			img.set_pixel(px, py, Color(shade, shade * 0.96, shade * 0.90, alpha))
	_decal_tex = ImageTexture.create_from_image(img)
	_decal_pool.clear()
	for _di in 24:
		var dc := Decal.new()
		dc.texture_albedo = _decal_tex
		dc.size = Vector3(26.0, 3.2, 26.0)
		dc.albedo_mix = 0.85
		dc.normal_fade = 0.45
		dc.upper_fade = 0.85
		dc.lower_fade = 0.45
		dc.distance_fade_enabled = true
		dc.distance_fade_begin = 260.0
		dc.distance_fade_length = 60.0
		dc.cull_mask = 1
		dc.visible = false
		dc.top_level = true
		par.add_child(dc)
		_decal_pool.append(dc)
	var t_sh := Shader.new()
	t_sh.code = """shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
"""
	_trail_mat = ShaderMaterial.new()
	_trail_mat.shader = t_sh
	_trail_grad = Gradient.new()
	_trail_grad.set_color(0, Color(1.0, 0.78, 0.34, 0.95))
	_trail_grad.add_point(0.22, Color(0.95, 0.94, 0.90, 0.72))
	_trail_grad.set_color(1, Color(0.60, 0.64, 0.70, 0.0))


func _spawn_fracture_decal(center_w: Vector3, intensity: float = 1.0) -> void:
	if _decal_pool.is_empty():
		return
	var dc := _decal_pool[_decal_pool_idx]
	_decal_pool_idx = (_decal_pool_idx + 1) % _decal_pool.size()
	if not is_instance_valid(dc):
		return
	var sc := clampf(0.85 + intensity * 0.25, 0.85, 1.45)
	dc.size = Vector3(24.0 * sc, 3.2, 24.0 * sc)
	dc.global_position = Vector3(center_w.x, 0.15, center_w.z)
	dc.rotation = Vector3(0.0, randf_range(0.0, TAU), 0.0)
	dc.visible = true


func toggle_telephoto_lens() -> bool:
	telephoto_lens = not telephoto_lens
	return telephoto_lens


func get_lens_label() -> String:
	return "72MM TELE" if telephoto_lens else "28MM RỘNG"


func _step_env_puff_mm(list: Array[Dictionary], mmi: MultiMeshInstance3D, dt: float, rise_y: float) -> void:
	if mmi == null:
		return
	var mm := mmi.multimesh
	var w := 0
	for i in list.size():
		var p: Dictionary = list[i]
		var nt := float(p["t"]) + dt
		var dur := maxf(0.05, float(p["dur"]))
		if nt >= dur:
			continue
		p["t"] = nt
		var frac := nt / dur
		var vel: Vector3 = p["vel"]
		var pos: Vector3 = (p["pos"] as Vector3) + vel * dt * (1.0 - frac * 0.65)
		pos.y = maxf(0.7, pos.y + rise_y * dt)
		p["pos"] = pos
		var sc := lerpf(float(p["s0"]), float(p["s1"]), smoothstep(0.0, 1.0, frac))
		var rot: Vector3 = p["rot"]
		var asp: Vector3 = p["aspect"]
		mm.set_instance_transform(w, Transform3D(Basis.from_euler(rot).scaled(asp * sc), pos))
		mm.set_instance_custom_data(w, Color(maxf(0.02, 1.0 - frac), float(p["seed"]), 0.0, 0.0))
		if w != i:
			list[w] = p
		w += 1
	if w < list.size():
		list.resize(w)
	mm.visible_instance_count = w
	mmi.visible = (w > 0)


func _trigger_fx_bounce_light(pos_w: Vector3, col: Color, energy: float = 20.0, rng_m: float = 145.0, dur: float = 0.42, use_blackbody: bool = false) -> void:
	if _fx_bounce_lights.is_empty():
		return
	var slot: Dictionary = _fx_bounce_lights[_fx_bounce_idx]
	_fx_bounce_idx = (_fx_bounce_idx + 1) % _fx_bounce_lights.size()
	var bl := slot["light"] as OmniLight3D
	bl.global_position = pos_w
	bl.light_color = GlbLoaderUtil.kelvin_to_blackbody(6500.0) if use_blackbody else col
	bl.omni_range = minf(rng_m, 86.0)
	bl.light_energy = energy
	bl.visible = true
	slot["t"] = 0.0
	slot["dur"] = dur
	slot["base_e"] = energy
	slot["bb"] = use_blackbody


func _spawn_toei_pyro_explosion(center_w: Vector3, intensity: float = 1.0, with_sparks: bool = true) -> void:
	## Authentic 2004 Toei Practical Miniature Gasoline/Napalm Explosion (`ep49/e_039.jpg`, `lfel_034.jpg`):
	## Saturated yellow-tangerine fireballs chased by rising oily pitch-black diesel soot + titanium-white squib sparks + Planck Blackbody bounce light!
	var it := clampf(intensity, 0.45, 1.85)
	_trigger_fx_bounce_light(center_w + Vector3(0.0, 6.0, 0.0), Color(1.0, 0.52, 0.12), 13.5 * it, 82.0, 1.85, true)
	var p_cnt := clampi(int(round(6.0 * it)), 3, 12)
	for i in p_cnt:
		if _env_pyro_list.size() >= 48:
			break
		var ang := float(i) * TAU / float(p_cnt) + randf_range(-0.35, 0.35)
		var off := Vector3(cos(ang) * randf_range(1.5, 7.5) * it, randf_range(-1.5, 5.5) * it, sin(ang) * randf_range(1.5, 7.5) * it)
		var s0 := randf_range(1.1, 2.2) * it
		_env_pyro_list.append({
			"pos": center_w + off,
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": Vector3(cos(ang) * randf_range(4.0, 11.0), randf_range(5.5, 13.5), sin(ang) * randf_range(4.0, 11.0)) * it,
			"t": 0.0, "dur": randf_range(0.46, 0.78), "s0": s0, "s1": s0 * 2.35,
			"aspect": Vector3(1.0, randf_range(0.95, 1.25), 1.0), "seed": randf_range(0.0, 32.0)
		})
	var s_cnt := clampi(int(round(7.0 * it)), 4, 14)
	for j in s_cnt:
		if _env_soot_list.size() >= 48:
			break
		var ang_s := float(j) * TAU / float(s_cnt) + randf_range(-0.3, 0.3)
		var off_s := Vector3(cos(ang_s) * randf_range(2.2, 9.5) * it, randf_range(2.0, 9.0) * it, sin(ang_s) * randf_range(2.2, 9.5) * it)
		var s0_s := randf_range(1.6, 2.9) * it
		_env_soot_list.append({
			"pos": center_w + off_s,
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": Vector3(cos(ang_s) * randf_range(3.0, 9.0), randf_range(8.5, 16.5), sin(ang_s) * randf_range(3.0, 9.0)) * it,
			"t": 0.0, "dur": randf_range(1.35, 2.20), "s0": s0_s, "s1": s0_s * 2.6,
			"aspect": Vector3(1.05, randf_range(0.9, 1.25), 1.05), "seed": randf_range(0.0, 32.0)
		})
	if with_sparks:
		for si in clampi(int(round(16.0 * it)), 8, 26):
			if _env_sparks_list.size() >= 64:
				break
			var dir_sp := Vector3(randf_range(-1.0, 1.0), randf_range(0.15, 1.15), randf_range(-1.0, 1.0)).normalized()
			_env_sparks_list.append({
				"pos": center_w + dir_sp * randf_range(1.5, 5.5),
				"vel": dir_sp * randf_range(24.0, 52.0) * it,
				"t": 0.0, "dur": randf_range(0.45, 0.80),
				"base_s": Vector3(1.25, 1.25, 1.85) * clampf(it, 0.85, 1.45)
			})


func _spawn_crawler_muzzle_puff(pos_w: Vector3) -> void:
	## Authentic `crwl_019.jpg` billowing creamy-yellow/tangerine miniature muzzle puff!
	for _k in 2:
		if _env_pyro_list.size() >= 48:
			break
		_env_pyro_list.append({
			"pos": pos_w + Vector3(randf_range(-1.2, 1.2), randf_range(-0.8, 0.8), randf_range(-1.2, 1.2)),
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": -global_transform.basis.z * randf_range(8.0, 16.0) + Vector3(0.0, randf_range(2.5, 6.0), 0.0),
			"t": 0.0, "dur": 0.34, "s0": 0.85, "s1": 2.05, "aspect": Vector3.ONE, "seed": randf_range(0.0, 24.0)
		})


func _spawn_electric_arcs_on_hull(center_w: Vector3, count: int = 5, radius: float = 16.0, dur: float = 0.56, is_gold: bool = false) -> void:
	## Authentic `ep49/e_038.jpg` jagged high-voltage lightning bolts crawling over glossy Tokusatsu armor!
	var placed := 0
	for slot in _electric_arcs:
		if placed >= count:
			break
		var mi := slot["node"] as MeshInstance3D
		var mat := slot["mat"] as ShaderMaterial
		slot["t"] = 0.0
		slot["dur"] = dur * randf_range(0.75, 1.18)
		var l_off := global_transform.basis.inverse() * (center_w - global_position) + Vector3(randf_range(-radius, radius), randf_range(-radius * 0.65, radius * 0.65), randf_range(-radius * 0.45, radius * 0.45))
		slot["local_off"] = l_off
		mat.set_shader_parameter("arc_core", Vector3(1.0, 0.99, 0.86) if is_gold else Vector3(0.96, 0.99, 1.0))
		mat.set_shader_parameter("arc_glow", Vector3(1.0, 0.68, 0.12) if is_gold else Vector3(0.26, 0.62, 1.0))
		mat.set_shader_parameter("intensity", 3.2)
		mat.set_shader_parameter("seed", randf_range(1.0, 99.0))
		mi.visible = true
		mi.global_position = global_transform * l_off
		mi.rotation = Vector3(randf_range(-0.9, 0.9), randf_range(0.0, TAU), randf_range(-1.2, 1.2))
		mi.scale = Vector3.ONE * randf_range(0.85, 1.45)
		placed += 1


func _step_env_physics_vfx(dt: float) -> void:
	if _qa_freeze_env_vfx:
		return
	_step_env_puff_mm(_env_dust_list, _mm_env_dust, dt, 1.1)
	_step_env_puff_mm(_env_steam_list, _mm_env_steam, dt, 2.4)
	_step_env_puff_mm(_env_pyro_list, _mm_env_pyro, dt, 4.2)
	_step_env_puff_mm(_env_soot_list, _mm_env_soot, dt, 6.8)
	# Step 2-light Shadowless Dynamic Pyro & Muzzle Bounce Pool
	for bl_s in _fx_bounce_lights:
		var dur_b := float(bl_s["dur"])
		if dur_b <= 0.0:
			continue
		var nt_b := float(bl_s["t"]) + dt
		var bl_n := bl_s["light"] as OmniLight3D
		if nt_b >= dur_b:
			bl_s["dur"] = 0.0
			bl_n.light_energy = 0.0
			bl_n.visible = false
		else:
			bl_s["t"] = nt_b
			var u_b := nt_b / dur_b
			var r_b := 1.0 - u_b
			if bool(bl_s.get("bb", false)):
				var kelvin := lerpf(6500.0, 3000.0, u_b / 0.25) if u_b < 0.25 else lerpf(3000.0, 1500.0, (u_b - 0.25) / 0.75)
				bl_n.light_color = GlbLoaderUtil.kelvin_to_blackbody(kelvin)
				bl_n.light_energy = float(bl_s["base_e"]) * pow(r_b, 2.2) * (0.90 + 0.10 * sin(_time * 42.0))
			else:
				bl_n.light_energy = float(bl_s["base_e"]) * (r_b * r_b) * (0.86 + 0.14 * sin(_time * 48.0))
	# Step 3D High-Voltage Armor Electric Arcs (`ep49/e_038.jpg`)
	for slot in _electric_arcs:
		var dur := float(slot["dur"])
		if dur <= 0.0:
			continue
		var nt := float(slot["t"]) + dt
		var mi := slot["node"] as MeshInstance3D
		if nt >= dur:
			slot["dur"] = 0.0
			mi.visible = false
			continue
		slot["t"] = nt
		var frac := 1.0 - (nt / dur)
		mi.global_position = global_transform * (slot["local_off"] as Vector3)
		(slot["mat"] as ShaderMaterial).set_shader_parameter("intensity", frac * 2.4)
	# Step Robo Booster-Leap Plasma Cones, Knuckle Solar Charge Orbs & Horizontal Anamorphic Siren Bars
	var show_plumes := (form == Form.ROBO and _is_airborne and not _is_transforming)
	for bp in _robo_booster_plumes:
		bp.visible = show_plumes
		if show_plumes:
			var sc_p := 0.90 + 0.25 * sin(_time * 48.0)
			bp.scale = Vector3(sc_p, 0.85 + clampf(_vert_vel / 22.0, 0.0, 0.65) + 0.20 * cos(_time * 42.0), sc_p)
	if _knuckle_charge_t > 0.0:
		_knuckle_charge_t = maxf(0.0, _knuckle_charge_t - dt)
		var hl := _get_bone_world_pos(_b_muzzle_hand_l, Vector3(-24.0, 44.0, -18.0))
		var hr := _get_bone_world_pos(_b_muzzle_hand_r, Vector3( 24.0, 44.0, -18.0))
		for ki2 in _knuckle_charge_orbs.size():
			var ko := _knuckle_charge_orbs[ki2]
			ko.visible = (_knuckle_charge_t > 0.0 and form == Form.ROBO)
			if ko.visible:
				ko.global_position = hl if ki2 == 0 else hr
				var kf := sin(clampf(_knuckle_charge_t / 0.85, 0.0, 1.0) * PI)
				ko.scale = Vector3.ONE * (0.55 + kf * 1.15 + 0.14 * sin(_time * 46.0 + float(ki2)))
	elif _knuckle_charge_orbs.size() > 0 and _knuckle_charge_orbs[0].visible:
		for ko in _knuckle_charge_orbs:
			ko.visible = false
	var show_sh_ana := (form == Form.ROBO and not _is_transforming and not (is_piloted and is_first_person) and (alert_active or police_overdrive or env_night_factor > 0.35))
	for si_a in _robo_shoulder_anamorphic.size():
		var pb := _robo_shoulder_anamorphic[si_a]
		pb.visible = show_sh_ana
		if show_sh_ana:
			var pulse := 0.45 + 0.55 * maxf(0.0, sin(_time * 7.2 + float(si_a) * PI))
			pb.scale = Vector3(0.65 + pulse * 0.70, 0.70 + pulse * 0.55, 1.0)
	var show_cr_ana := (form == Form.CRAWLER and not _is_transforming and not (is_piloted and is_first_person) and (_turbo_active or _crawler_dorsal_beam_t > 0.0 or alert_active or police_overdrive or env_night_factor > 0.35))
	for ci_a in _crawler_anamorphic_bars.size():
		var ca := _crawler_anamorphic_bars[ci_a]
		ca.visible = show_cr_ana
		if show_cr_ana:
			var cp := 0.72 + 0.28 * sin(_time * 8.5)
			ca.scale = Vector3(0.85 + cp * 0.45, 0.85 + cp * 0.35, 1.0)
	# Step Crawler Twin Dorsal Electric-Cyan Plasma Beams (`crwl_021.jpg`!)
	if _crawler_dorsal_beam_t > 0.0:
		_crawler_dorsal_beam_t = maxf(0.0, _crawler_dorsal_beam_t - dt)
		var firing_cr := (_crawler_dorsal_beam_t > 0.0 and form == Form.CRAWLER and not _is_transforming)
		var fwd_cr := -global_transform.basis.z
		var boss_cr := _find_primary_boss()
		for di_c in 2:
			if firing_cr:
				var sx_c := -11.5 if di_c == 0 else 11.5
				var orig_c := global_position + global_transform.basis * Vector3(sx_c, 27.5, -19.0)
				var dir_c := fwd_cr
				if boss_cr != null:
					var to_bc := (boss_cr.global_position + Vector3(0.0, 32.0, 0.0)) - orig_c
					if to_bc.length() < 580.0 and to_bc.normalized().dot(fwd_cr) > 0.72:
						dir_c = to_bc.normalized()
				var len_c := _compute_volcanic_beam_len(orig_c, dir_c)
				_orient_beam_mesh(_crawler_dorsal_beams[di_c], orig_c, dir_c, len_c, 0.92 + 0.14 * sin(_time * 52.0))
				_orient_beam_mesh(_crawler_dorsal_halos[di_c], orig_c, dir_c, len_c, 0.95 + 0.16 * cos(_time * 44.0))
				var crng := _crawler_dorsal_rings[di_c]
				crng.visible = true
				crng.global_position = orig_c + dir_c * 2.5
				crng.look_at(orig_c + dir_c * 20.0, Vector3.UP)
				crng.rotate_object_local(Vector3.RIGHT, PI * 0.5)
				crng.scale = Vector3.ONE * (0.85 + 0.35 * sin(_time * 42.0))
			else:
				_crawler_dorsal_beams[di_c].visible = false
				_crawler_dorsal_halos[di_c].visible = false
				_crawler_dorsal_rings[di_c].visible = false
	elif _crawler_dorsal_beams.size() == 2 and _crawler_dorsal_beams[0].visible:
		for di_c in 2:
			_crawler_dorsal_beams[di_c].visible = false
			_crawler_dorsal_halos[di_c].visible = false
			_crawler_dorsal_rings[di_c].visible = false

	# O(N) GPU MultiMesh Concrete Rubble Physics (exact gravity, asphalt bounce, friction & tumble!)
	if _mm_env_debris != null:
		var dmm := _mm_env_debris.multimesh
		var dw := 0
		for di in _env_debris_chunks.size():
			var d: Dictionary = _env_debris_chunks[di]
			var nt := float(d["t"]) + dt
			var dur := maxf(0.05, float(d["dur"]))
			if nt >= dur:
				continue
			d["t"] = nt
			var frac := nt / dur
			var v := (d["vel"] as Vector3) + Vector3(0.0, -36.0 * dt, 0.0)
			var p := (d["pos"] as Vector3) + v * dt
			if p.y < 0.30 and v.y < 0.0:
				p.y = 0.30
				if not bool(d["bounced"]):
					d["bounced"] = true
					v.y = -v.y * 0.36; v.x *= 0.62; v.z *= 0.62
				else:
					v *= 0.25; v.y = 0.0
			var rot := (d["rot"] as Vector3) + (d["rot_v"] as Vector3) * dt
			d["pos"] = p; d["vel"] = v; d["rot"] = rot
			var sc_v: Vector3 = d["base_s"]
			if frac > 0.72:
				sc_v = sc_v * lerpf(1.0, 0.05, (frac - 0.72) / 0.28)
			dmm.set_instance_transform(dw, Transform3D(Basis.from_euler(rot).scaled(sc_v), p))
			if dw != di:
				_env_debris_chunks[dw] = d
			dw += 1
		if dw < _env_debris_chunks.size():
			_env_debris_chunks.resize(dw)
		dmm.visible_instance_count = dw
		_mm_env_debris.visible = (dw > 0)

	# O(N) GPU MultiMesh Friction Spark Streaks (1 draw call for up to 64 glowing streaks!)
	if _mm_env_sparks != null:
		var smm := _mm_env_sparks.multimesh
		var sw := 0
		for si_k in _env_sparks_list.size():
			var sd: Dictionary = _env_sparks_list[si_k]
			var nt := float(sd["t"]) + dt
			var dur := maxf(0.05, float(sd["dur"]))
			if nt >= dur:
				continue
			sd["t"] = nt
			var frac := nt / dur
			var v := (sd["vel"] as Vector3) + Vector3(0.0, -24.0 * dt, 0.0)
			var p := (sd["pos"] as Vector3) + v * dt
			sd["pos"] = p; sd["vel"] = v
			var b := Basis.IDENTITY
			if v.length_squared() > 0.1:
				var vn := v.normalized()
				b = Basis.looking_at(vn, Vector3.RIGHT if absf(vn.y) > 0.98 else Vector3.UP)
			var sc_s := (sd["base_s"] as Vector3) * lerpf(1.0, 0.22, frac)
			smm.set_instance_transform(sw, Transform3D(b.scaled(sc_s), p))
			if sw != si_k:
				_env_sparks_list[sw] = sd
			sw += 1
		if sw < _env_sparks_list.size():
			_env_sparks_list.resize(sw)
		smm.visible_instance_count = sw
		_mm_env_sparks.visible = (sw > 0)

	# O(N) GPU MultiMesh Heel-Contact Spark Flashes (1 draw call!)
	if _mm_env_spark_flash != null:
		var fmm := _mm_env_spark_flash.multimesh
		var fw := 0
		for fi_k in _env_spark_flashes.size():
			var fd: Dictionary = _env_spark_flashes[fi_k]
			var nt := float(fd["t"]) + dt
			var dur := maxf(0.05, float(fd["dur"]))
			if nt >= dur:
				continue
			fd["t"] = nt
			var frac := nt / dur
			var v := (fd["vel"] as Vector3) + Vector3(0.0, -24.0 * dt, 0.0)
			var p := (fd["pos"] as Vector3) + v * dt
			fd["pos"] = p; fd["vel"] = v
			var sc_f := (fd["base_s"] as Vector3) * lerpf(1.0, 0.22, frac)
			fmm.set_instance_transform(fw, Transform3D(Basis.IDENTITY.scaled(sc_f), p))
			if fw != fi_k:
				_env_spark_flashes[fw] = fd
			fw += 1
		if fw < _env_spark_flashes.size():
			_env_spark_flashes.resize(fw)
		fmm.visible_instance_count = fw
		_mm_env_spark_flash.visible = (fw > 0)

	var si := _env_scuffs.size() - 1
	while si >= 0:
		var s: Dictionary = _env_scuffs[si]
		s["t"] = float(s["t"]) + dt
		var mi := s["node"] as MeshInstance3D
		var frac := float(s["t"]) / maxf(0.1, float(s["dur"]))
		if frac >= 1.0 or not is_instance_valid(mi):
			if is_instance_valid(mi): mi.visible = false
			_env_scuffs.remove_at(si)
		else:
			var sm := s["mat"] as ShaderMaterial
			sm.set_shader_parameter("fade_alpha", lerpf(0.78, 0.0, smoothstep(0.45, 1.0, frac)))
		si -= 1

	var ri := _shock_active.size() - 1
	while ri >= 0:
		var sd: Dictionary = _shock_active[ri]
		sd["t"] = float(sd["t"]) + dt
		var rmi := sd["node"] as MeshInstance3D
		var rfrac := float(sd["t"]) / maxf(0.05, float(sd["dur"]))
		if rfrac >= 1.0 or not is_instance_valid(rmi):
			if is_instance_valid(rmi): rmi.visible = false
			_shock_active.remove_at(ri)
		else:
			var ease_u := 1.0 - pow(1.0 - rfrac, 2.0)
			var sc_r := lerpf(float(sd["s0"]), float(sd["s1"]), ease_u)
			rmi.scale = Vector3(sc_r, 1.0, sc_r)
			(sd["mat"] as ShaderMaterial).set_shader_parameter("alpha_mul", lerpf(float(sd["a0"]), 0.0, rfrac))
		ri -= 1


func qa_advance_env_vfx(sim_sec: float) -> void:
	## Deterministically advance spawned dust/debris/steam plumes for crisp QA capture, then freeze cleanly!
	_qa_freeze_env_vfx = false
	var steps := maxi(1, int(round(sim_sec / 0.04)))
	for _k in steps:
		_step_env_physics_vfx(0.04)
	_qa_freeze_env_vfx = true


func _sync_film_transform_visibility() -> void:
	if transform_director != null and transform_director.active:
		shake_strength = maxf(shake_strength, transform_director.get_current_shake())
		# On Toei `uvfa_026..027` Crimson Flash -> Dust Plume, reveal Hero Suit `dekabase.glb` cleanly!
		if transform_director.is_showing_hero_tiltup():
			if _exterior_root != null: _exterior_root.visible = true
			if _robo_group: _robo_group.visible = true
			if _hq_group: _hq_group.visible = false
			if _crawler_group: _crawler_group.visible = false
		elif transform_director.is_showing_cockpit_beat0():
			if _exterior_root != null: _exterior_root.visible = false
		else:
			if _exterior_root != null: _exterior_root.visible = not (not transform_director.cinematic_cam_enabled and is_piloted)


func _process(delta: float) -> void:
	# Full Render-Rate (120–167Hz) Film Transform Cinema + Async Background Preload -> 0.0% 60Hz camera judder & 0ms [F5] cold-start freeze!
	if transform_director != null:
		if not _is_transforming:
			transform_director.poll_background_preload(delta)
		if transform_director.active or _is_transforming:
			transform_director.step(minf(delta, 0.05))
			_sync_film_transform_visibility()


func _physics_process(delta: float) -> void:
	_time += delta
	_prewarm_frames = 0
	if _cannon_cd > 0.0: _cannon_cd = maxf(0.0, _cannon_cd - delta)
	if _q_cd > 0.0: _q_cd = maxf(0.0, _q_cd - delta)
	if _ram_cd > 0.0: _ram_cd = maxf(0.0, _ram_cd - delta)
	if _aegis_timer > 0.0: _aegis_timer = maxf(0.0, _aegis_timer - delta)
	if _brake_vent_cd > 0.0: _brake_vent_cd = maxf(0.0, _brake_vent_cd - delta)
	if _startup_groan_cd > 0.0: _startup_groan_cd = maxf(0.0, _startup_groan_cd - delta)
	if _turn_groan_cd > 0.0: _turn_groan_cd = maxf(0.0, _turn_groan_cd - delta)
	if _heavy_stop_cd > 0.0: _heavy_stop_cd = maxf(0.0, _heavy_stop_cd - delta)
	if _knee_cd > 0.0: _knee_cd = maxf(0.0, _knee_cd - delta)
	if _shoulder_cd > 0.0: _shoulder_cd = maxf(0.0, _shoulder_cd - delta)
	if _eye_cd > 0.0: _eye_cd = maxf(0.0, _eye_cd - delta)
	if _catch_rope_cd > 0.0: _catch_rope_cd = maxf(0.0, _catch_rope_cd - delta)
	if _stomp_cd > 0.0: _stomp_cd = maxf(0.0, _stomp_cd - delta)
	if _roar_cd > 0.0: _roar_cd = maxf(0.0, _roar_cd - delta)
	if _battle_ready_cd > 0.0: _battle_ready_cd = maxf(0.0, _battle_ready_cd - delta)
	if _hammer_cd > 0.0: _hammer_cd = maxf(0.0, _hammer_cd - delta)
	if _kick_cd > 0.0: _kick_cd = maxf(0.0, _kick_cd - delta)
	if _bash_cd > 0.0: _bash_cd = maxf(0.0, _bash_cd - delta)
	if _headbutt_cd > 0.0: _headbutt_cd = maxf(0.0, _headbutt_cd - delta)
	if _brace_cd > 0.0: _brace_cd = maxf(0.0, _brace_cd - delta)
	if _crawler_flare_timer > 0.0: _crawler_flare_timer = maxf(0.0, _crawler_flare_timer - delta)
	if _knockdown_immunity_timer > 0.0: _knockdown_immunity_timer = maxf(0.0, _knockdown_immunity_timer - delta)
	if _counter_buff_timer > 0.0: _counter_buff_timer = maxf(0.0, _counter_buff_timer - delta)
	if _buffered_timer > 0.0:
		_buffered_timer = maxf(0.0, _buffered_timer - delta)
		if _buffered_timer <= 0.0:
			_buffered_action = ""
	if _poise_regen_delay > 0.0:
		_poise_regen_delay = maxf(0.0, _poise_regen_delay - delta)
	elif poise < max_poise and _knockdown_timer <= 0.0:
		var regen_rate := 45.0 if form == Form.HQ else (38.0 if _guard_active else 28.0)
		poise = minf(max_poise, poise + regen_rate * delta)
	_step_active_missiles(delta)
	# Subtle periodic S.P.D. Bridge Emergency Klaxon while alert_active is ON!
	if alert_active and not _is_transforming and not _volcanic_firing:
		_alert_siren_cd -= delta
		if _alert_siren_cd <= 0.0:
			_alert_siren_cd = 7.8
			if sfx: sfx.play_sfx("spd_siren", -8.0, 0.0)
	else:
		_alert_siren_cd = minf(_alert_siren_cd, 2.5)
	# Live playback runs at native 120–167Hz in _process(); keep deterministic fallback when manual test scripts invoke _physics_process directly!
	if transform_director != null and not Engine.is_in_physics_frame():
		transform_director.step(delta)
	if _is_transforming:
		if transform_director != null and transform_director.active:
			_sync_film_transform_visibility()
		else:
			_transform_step_t -= delta
			_transform_ring_cd -= delta
			if _transform_ring_cd <= 0.0:
				_transform_ring_cd = 0.45
				_spawn_transform_ring(Color(0.22, 0.90, 1.0))
			if _transform_step_t <= 0.0:
				_start_next_transform_step()
	elif _transform_timer > 0.0:
		_transform_timer -= delta
		if _transform_timer <= 0.0 and _robo_anim != null and not _volcanic_firing:
			var pr := GlbLoaderUtil.resolve_anim_name(_robo_anim, "Pose_Robo")
			if pr != &"":
				_robo_anim.play(pr, 0.25)
				if _robo_anim_lod1: _robo_anim_lod1.play(pr, 0.25)

	# Update VFX domes/shields/flames/beacon
	if _aegis_dome != null:
		_aegis_dome.visible = (_aegis_timer > 0.0 and form == Form.HQ)
		if _aegis_dome.visible:
			_aegis_dome.rotation.y += delta * 0.35
	if _guard_shield != null:
		_guard_shield.visible = (_guard_active and form == Form.ROBO and (is_piloted or ai_wingman_enabled))
		if _guard_shield.visible:
			var is_pg := (_time - _guard_press_time) <= 0.48
			_guard_mat.set_shader_parameter("base_color", Color(1.0, 0.86, 0.22, 1.0) if is_pg else Color(0.22, 0.82, 1.0, 1.0))
	for fl in _crawler_flames:
		fl.visible = (_turbo_active and form == Form.CRAWLER and is_piloted)
		if fl.visible:
			fl.scale = Vector3(1.0, 0.85 + 0.35 * sin(_time * 42.0), 1.0)
	for tf in _crawler_turret_flares:
		tf.visible = ((_barrage_shots_left > 0 or _crawler_flare_timer > 0.0) and form == Form.CRAWLER)
		if tf.visible:
			var sc_f := 1.0 + 0.25 * sin(_time * 52.0)
			tf.scale = Vector3(2.2 * sc_f, 1.8 * sc_f, 1.2 * sc_f)
	if _recall_ring != null and recall_beacon_active:
		_recall_ring.rotation.y += delta * 1.1
		_recall_ring.position.y = 0.22 + sin(_time * 3.5) * 0.07

	_step_mecha_police_lights(delta)

	# AI Auto-Defense Turrets (fires even when DekaMaster leaves the Captain Chair or Air-Drops to the street!)
	if auto_turret_enabled:
		_auto_turret_cd -= delta
		if _auto_turret_cd <= 0.0:
			var boss := _find_primary_boss()
			if boss != null and global_position.distance_to(boss.global_position) < 680.0:
				_auto_turret_cd = 1.85
				var sp := global_position + Vector3(0.0, 44.0 if form != Form.CRAWLER else 28.0, -18.0)
				var dir := (boss.global_position + Vector3(0.0, 40.0, 0.0) - sp).normalized()
				var mat := _mat_bolt_emerald if form == Form.CRAWLER else _mat_bolt_cyan
				if sfx: sfx.play_mecha_sfx("mecha_cannon", -6.5, 0.06, 1.10)
				_spawn_projectile(sp, dir, 140.0, "AI AUTO-TURRET!", mat, _mesh_bolt_sph)

	# Crawler [R] 16-Barrel Emerald Full Barrage Sequencer
	if _barrage_shots_left > 0:
		_barrage_shot_timer -= delta
		if _barrage_shot_timer <= 0.0:
			_barrage_shot_timer = 0.14
			_barrage_shots_left -= 1
			var boss := _find_primary_boss()
			var sx := -11.5 if (_barrage_shots_left % 2 == 0) else 11.5
			var sy := 26.5 + float(_barrage_shots_left % 4) * 1.4
			var sp := global_position + global_transform.basis * Vector3(sx, sy, -18.0)
			var dir := (boss.global_position + Vector3(randf_range(-6.0, 6.0), 38.0 + randf_range(-6.0, 6.0), 0.0) - sp).normalized() if boss != null else -global_transform.basis.z
			_spawn_projectile(sp, dir, 110.0, "EMERALD 16-BARREL BARRAGE!", _mat_bolt_emerald, _mesh_emerald_beam, true)
			_spawn_crawler_muzzle_puff(sp)
			_crawler_dorsal_beam_t = 0.24
			if sfx and (_barrage_shots_left % 2 == 0): sfx.play_mecha_sfx("mecha_cannon", -2.5, 0.06)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(signf(sx) * 0.05, -0.09, 0.16), Vector3(3.8, 0.0, signf(sx) * 2.8), false, 0.0)
			shake_strength = maxf(shake_strength, 0.42)
			if _barrage_shots_left == 0:
				alert_active = (bridge != null and bridge.red_light_on)

	_step_env_physics_vfx(delta)

	var in_beat0: bool = (transform_director != null and (bool(transform_director.is_showing_cockpit_beat0()) or bool(transform_director._qa_freeze_beat0)))
	var helm_eye_live: bool = (bridge != null and bridge.cam_1p_helm != null and bridge.cam_1p_helm.current)
	if is_piloted and is_first_person and bridge != null:
		bridge.set_pilot_head_hidden(helm_eye_live and not in_beat0)

	if unmanned_ai_enabled and not is_piloted and form == Form.ROBO and not _is_transforming:
		ai_wingman_enabled = true
	var ai_driving := (not is_piloted) and ai_wingman_enabled and form == Form.ROBO and not _is_transforming
	if not is_piloted and not ai_driving:
		if _is_airborne:
			_vert_vel -= 32.0 * delta
			global_position.y += _vert_vel * delta
			if (is_on_floor() or global_position.y <= 0.18) and _vert_vel < 0.0:
				var imp_u := absf(_vert_vel)
				global_position.y = 0.0
				_is_airborne = false
				_vert_vel = 0.0
				_on_robo_landing_slam(imp_u)
		if form == Form.ROBO and not _is_transforming:
			_step_robo_anim_audio()
		return

	# Robo [R] Volcanic Buster Sequence (Bone-Tracked Sculpted Cannon Muzzle @ Z=67.5m + Boss-Chest Pitch Tracking!)
	if _volcanic_firing:
		_volcanic_timer += delta
		var muzzle_w := _get_bone_world_pos(_b_muzzle_volc, Vector3(0.0, 67.5, -18.9))
		var fwd_w := (-global_transform.basis.z).normalized()
		var td_b := _find_primary_boss()
		if td_b != null:
			var chest_pt := td_b.global_position + Vector3(0.0, 48.0, 0.0)
			var to_boss := chest_pt - muzzle_w
			var b_len := to_boss.length()
			if b_len > 25.0 and b_len < 620.0:
				var flat_b := Vector3(to_boss.x, 0.0, to_boss.z).normalized()
				if flat_b.dot(fwd_w) > 0.70:
					fwd_w = to_boss / b_len
		shake_strength = 0.55 if _volcanic_timer < 1.05 else 1.20
		if not _volc_hatch_open_sfx_fired and _volcanic_timer >= 0.74:
			_volc_hatch_open_sfx_fired = true
			if sfx: sfx.play_mecha_sfx("transform_lock_clank", -3.5, 0.02, 0.92)
		if _beam_charge_orb != null:
			_beam_charge_orb.visible = (_volcanic_timer >= 0.30 and _volcanic_timer <= 2.80)
			if _beam_charge_orb.visible:
				var ch_s := lerpf(0.30, 1.15, clampf((_volcanic_timer - 0.30) / 0.75, 0.0, 1.0)) if _volcanic_timer < 1.05 else (0.98 + 0.16 * sin(_time * 48.0))
				_beam_charge_orb.global_position = muzzle_w + fwd_w * 0.65
				_beam_charge_orb.scale = Vector3.ONE * ch_s
			if _beam_chest_light != null:
				_beam_chest_light.visible = true
				_beam_chest_light.global_position = muzzle_w + fwd_w * 3.0
				_beam_chest_light.light_energy = 10.5 if _volcanic_timer >= 1.05 else lerpf(1.5, 6.8, clampf((_volcanic_timer - 0.30) / 0.75, 0.0, 1.0))
		if _volcanic_timer >= 1.05 and _volcanic_timer <= 2.75:
			if not _volcanic_beam_sfx_fired:
				_volcanic_beam_sfx_fired = true
				# Newton's 3rd Law 60M-HP Volcanic Buster recoil kick + asphalt heel-dig scuffs!
				_knockback_vel += global_transform.basis.z * 11.5
				_step_body_pitch_vel -= 12.5
				_chassis_heave_vel -= 3.6
				_spawn_asphalt_scuff(global_position + global_transform.basis * Vector3(-15.0, 0.08, 2.0), 1.35, true)
				_spawn_asphalt_scuff(global_position + global_transform.basis * Vector3( 15.0, 0.08, 2.0), 1.35, true)
				if sfx: sfx.play_mecha_sfx("volcanic_buster_fire", 0.8, 0.0)
				if bridge != null:
					bridge.apply_bridge_impulse(Vector3(0.0, -0.42, 0.62), Vector3(16.5, 0.0, 0.0), false, 0.0)
			_volcanic_bridge_pulse_cd -= delta
			if _volcanic_bridge_pulse_cd <= 0.0 and bridge != null:
				_volcanic_bridge_pulse_cd = 0.16
				bridge.apply_bridge_impulse(
					Vector3(randf_range(-0.08, 0.08), -0.14, 0.22),
					Vector3(randf_range(3.5, 6.2), 0.0, randf_range(-3.6, 3.6)),
					false,
					0.0
				)
			if not _volc_hatch_close_sfx_fired and _volcanic_timer >= 2.42:
				_volc_hatch_close_sfx_fired = true
				if sfx:
					sfx.play_mecha_sfx("transform_lock_clank", -3.0, 0.02)
					sfx.play_mecha_sfx("mecha_steam_vent", -2.5, 0.04)
			var beam_len := _compute_volcanic_beam_len(muzzle_w, fwd_w)
			_orient_beam_mesh(_beam_core, muzzle_w, fwd_w, beam_len, 1.0 + 0.10 * sin(_time * 44.0))
			_orient_beam_mesh(_beam_outer, muzzle_w, fwd_w, beam_len, 1.04 + 0.14 * cos(_time * 36.0))
			# Real Toei `ep49/e_036.jpg` 12-Ray Golden Radial Hyper-Beam Fan + Crackling Chest Arcs + Napalm/Soot Target Column!
			var fan_basis := Basis.looking_at(fwd_w, Vector3.UP)
			for fi_v in _beam_fan_rays.size():
				var f_off := fan_basis * _beam_fan_offsets[fi_v]
				var f_ang := _beam_fan_angles[fi_v]
				var f_dir := (fan_basis * Basis(Vector3.UP, deg_to_rad(f_ang.x)) * Basis(Vector3.RIGHT, deg_to_rad(f_ang.y)) * Vector3.FORWARD).normalized()
				var f_len := minf(beam_len * 0.96, 220.0)
				_orient_beam_mesh(_beam_fan_rays[fi_v], muzzle_w + f_off, f_dir, f_len, 0.82 + 0.22 * sin(_time * 52.0 + float(fi_v) * 1.1))
			_volc_pyro_cd -= delta
			if _volc_pyro_cd <= 0.0:
				_volc_pyro_cd = 0.22
				_spawn_electric_arcs_on_hull(muzzle_w, 4, 14.0, 0.28, true)
				if beam_len < 600.0:
					_spawn_toei_pyro_explosion(muzzle_w + fwd_w * beam_len, 1.45, true)
			if _beam_impact != null:
				_beam_impact.visible = beam_len < 600.0
				_beam_impact.global_position = muzzle_w + fwd_w * beam_len
				_beam_impact.scale = Vector3.ONE * (0.95 + 0.22 * sin(_time * 38.0))
			if _beam_impact_core != null:
				_beam_impact_core.visible = beam_len < 600.0
				_beam_impact_core.global_position = muzzle_w + fwd_w * beam_len
				_beam_impact_core.scale = Vector3.ONE * (0.92 + 0.18 * cos(_time * 48.0))
			for ri in _beam_shock_rings.size():
				var sr := _beam_shock_rings[ri]
				sr.visible = true
				var phase := fmod(_time * 2.8 + float(ri) / float(maxi(1, _beam_shock_rings.size())), 1.0)
				sr.global_position = muzzle_w + fwd_w * (5.0 + phase * minf(beam_len - 5.0, 165.0))
				sr.look_at(sr.global_position + fwd_w * 10.0, Vector3.UP)
				sr.rotate_object_local(Vector3.RIGHT, PI * 0.5)
				sr.scale = Vector3.ONE * (0.54 + phase * 1.18)
			if int(_volcanic_timer * 6.0) != int((_volcanic_timer - delta) * 6.0):
				if bridge != null:
					bridge.trigger_muzzle_flash(Color(1.0, 0.62, 0.16), 5.6)
				_apply_beam_damage(muzzle_w, fwd_w, 480.0 * _volcanic_power_scale, 38.0, "VOLCANIC BUSTER 60M-HP!!")
				var boss_v := _find_primary_boss()
				if boss_v != null and boss_v.has_method("apply_giant_impulse") and global_position.distance_to(boss_v.global_position) < 620.0:
					boss_v.apply_giant_impulse(fwd_w * 5.2)
		elif _volcanic_timer > 2.75:
			_beam_core.visible = false; _beam_outer.visible = false
			if _beam_charge_orb != null: _beam_charge_orb.visible = false
			if _beam_impact != null: _beam_impact.visible = false
			if _beam_impact_core != null: _beam_impact_core.visible = false
			if _beam_chest_light != null: _beam_chest_light.visible = false; _beam_chest_light.light_energy = 0.0
			for sr in _beam_shock_rings: sr.visible = false
			for fr in _beam_fan_rays: fr.visible = false
			_volcanic_firing = false
			alert_active = (bridge != null and bridge.red_light_on)
			if sfx: sfx.play_sfx("hq_cockpit_chime", -4.5, 0.0)
			if bridge != null:
				bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.NORMAL)

	if _robo_volc_core != null and _robo_volc_core.visible != _volcanic_firing:
		_robo_volc_core.visible = _volcanic_firing

	# Robo [F] Twin Knee Brace Emerald Lasers (Front-Pod Offset + Converged Dual-Barrel Hitbox + Dynamic Bounce Light!)
	if _knee_laser_timer > 0.0:
		_knee_laser_timer = maxf(0.0, _knee_laser_timer - delta)
		var firing_k := (_knee_laser_timer > 0.12 and (_volcanic_firing or _knee_laser_timer < 1.28) and form == Form.ROBO)
		var fwd_k := -global_transform.basis.z
		var km_idxs := [_b_muzzle_knee_l, _b_muzzle_knee_r]
		var km_fall := [Vector3(-13.25, 33.51, -16.8), Vector3(13.25, 33.51, -16.8)]
		var boss_k := _find_primary_boss()
		var k_origs: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var k_dirs: Array[Vector3] = [fwd_k, fwd_k]
		var k_lens: Array[float] = [620.0, 620.0]
		for ki in 2:
			if firing_k:
				var orig_k := _get_bone_world_pos(km_idxs[ki], km_fall[ki]) + fwd_k * 2.4
				var dir_k := fwd_k
				if boss_k != null:
					var to_bk := (boss_k.global_position + Vector3(0.0, 38.0, 0.0)) - orig_k
					if to_bk.length() < 600.0 and to_bk.normalized().dot(fwd_k) > 0.72:
						dir_k = to_bk.normalized()
				var len_k := _compute_volcanic_beam_len(orig_k, dir_k)
				k_origs[ki] = orig_k
				k_dirs[ki] = dir_k
				k_lens[ki] = len_k
				_orient_beam_mesh(_knee_beams[ki], orig_k, dir_k, len_k, 1.0 + 0.12 * sin(_time * 48.0 + float(ki)))
				_orient_beam_mesh(_knee_halos[ki], orig_k, dir_k, len_k, 1.04 + 0.16 * cos(_time * 40.0 + float(ki)))
				_knee_muzzles[ki].visible = true
				_knee_muzzles[ki].global_position = orig_k
				_knee_muzzles[ki].scale = Vector3.ONE * (0.94 + 0.22 * sin(_time * 52.0 + float(ki)))
				_knee_impacts[ki].visible = len_k < 600.0
				_knee_impacts[ki].global_position = orig_k + dir_k * len_k
				_knee_impacts[ki].scale = Vector3.ONE * (0.92 + 0.18 * sin(_time * 42.0))
			else:
				_knee_beams[ki].visible = false
				_knee_halos[ki].visible = false
				_knee_muzzles[ki].visible = false
				_knee_impacts[ki].visible = false
		if firing_k and int(_knee_laser_timer * 7.0) != int((_knee_laser_timer + delta) * 7.0):
			if bridge != null:
				bridge.trigger_muzzle_flash(Color(0.18, 1.0, 0.52), 4.4)
			_trigger_fx_bounce_light((k_origs[0] + k_origs[1]) * 0.5 + fwd_k * 8.0, Color(0.16, 1.0, 0.52), 28.0, 160.0, 0.34)
			for ki in 2:
				_apply_beam_damage(k_origs[ki], k_dirs[ki], 115.0 * _beam_counter_mult, 26.0, "KNEE BRACE EMERALD BEAM!!")
				if k_lens[ki] < 600.0 and ki == 0:
					_spawn_toei_pyro_explosion(k_origs[ki] + k_dirs[ki] * k_lens[ki], 0.78, false)
			if boss_k != null and boss_k.has_method("apply_giant_impulse") and global_position.distance_to(boss_k.global_position) < 600.0:
				boss_k.apply_giant_impulse(k_dirs[0] * 3.0)
	elif _knee_muzzles.size() == 2 and _knee_muzzles[0].visible:
		for ki in 2:
			_knee_beams[ki].visible = false; _knee_halos[ki].visible = false; _knee_muzzles[ki].visible = false; _knee_impacts[ki].visible = false

	# Robo [T] Head Visor Ruby Scanning Precision Laser (35mm Anamorphic Eye-Glint + Dynamic Bounce Light!)
	if _eye_laser_timer > 0.0:
		_eye_laser_timer = maxf(0.0, _eye_laser_timer - delta)
		var firing_e := (_eye_laser_timer > 0.08 and form == Form.ROBO)
		if firing_e:
			var orig_e := _get_bone_world_pos(_b_muzzle_eye, Vector3(0.0, 82.6, -4.4))
			var fallback_e := (global_transform.basis * Basis.from_euler(Vector3(_proc_head_pitch, _proc_head_yaw + _proc_waist_yaw, 0.0)) * Vector3(0.0, 0.0, -1.0)).normalized()
			var dir_e := _get_bone_world_dir(_b_muzzle_eye, fallback_e)
			var boss_e := _find_primary_boss()
			if boss_e != null:
				var to_boss := (boss_e.global_position + Vector3(0.0, 50.0, 0.0)) - orig_e
				if to_boss.length() < 580.0 and to_boss.normalized().dot(-global_transform.basis.z) > 0.65:
					dir_e = to_boss.normalized()
			var len_e := _compute_volcanic_beam_len(orig_e, dir_e)
			_orient_beam_mesh(_eye_beam, orig_e, dir_e, len_e, 1.0 + 0.12 * sin(_time * 54.0))
			if _eye_halo != null:
				_orient_beam_mesh(_eye_halo, orig_e, dir_e, len_e, 1.06 + 0.16 * cos(_time * 42.0))
			if _eye_muzzle != null:
				_eye_muzzle.visible = true; _eye_muzzle.global_position = orig_e
				_eye_muzzle.rotation.y = rotation.y
				_eye_muzzle.scale = Vector3(1.0 + 0.18 * sin(_time * 58.0), 1.0, 1.0)
			_eye_impact.visible = len_e < 600.0
			_eye_impact.global_position = orig_e + dir_e * len_e
			_eye_impact.scale = Vector3.ONE * (0.95 + 0.18 * sin(_time * 46.0))
			if int(_eye_laser_timer * 8.0) != int((_eye_laser_timer + delta) * 8.0):
				_apply_beam_damage(orig_e, dir_e, 165.0 * _beam_counter_mult, 26.0, "ANUBIAN VISOR LASER!!")
				_trigger_fx_bounce_light(orig_e + dir_e * minf(len_e, 28.0), Color(1.0, 0.18, 0.22), 18.0, 135.0, 0.24)
				if boss_e != null and boss_e.has_method("apply_giant_impulse") and global_position.distance_to(boss_e.global_position) < 580.0:
					boss_e.apply_giant_impulse(dir_e * 2.4)
		else:
			_eye_beam.visible = false
			if _eye_halo != null: _eye_halo.visible = false
			if _eye_muzzle != null: _eye_muzzle.visible = false
			_eye_impact.visible = false
	elif _eye_halo != null and _eye_halo.visible:
		_eye_beam.visible = false; _eye_halo.visible = false
		if _eye_muzzle != null: _eye_muzzle.visible = false
		_eye_impact.visible = false

	# Robo [U] Twin Shoulder Ruby-Beacon Plasma Cannons (Converged Dual-Barrel Hitbox + Pyro Impacts + Bounce Light!)
	if _shoulder_laser_timer > 0.0:
		_shoulder_laser_timer = maxf(0.0, _shoulder_laser_timer - delta)
		var firing_s := (_shoulder_laser_timer > 0.08 and (_volcanic_firing or _shoulder_laser_timer < 1.40) and form == Form.ROBO)
		var fwd_s := -global_transform.basis.z
		var sm_idxs := [_b_muzzle_sh_l, _b_muzzle_sh_r]
		var sm_fall := [Vector3(-18.6, 75.8, -8.5), Vector3(18.6, 75.8, -8.5)]
		var boss_s := _find_primary_boss()
		var s_origs: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var s_dirs: Array[Vector3] = [fwd_s, fwd_s]
		var s_lens: Array[float] = [620.0, 620.0]
		for si in 2:
			if firing_s:
				var orig_s := _get_bone_world_pos(sm_idxs[si], sm_fall[si]) + fwd_s * 1.4
				var dir_s := fwd_s
				if boss_s != null:
					var to_bs := (boss_s.global_position + Vector3(0.0, 52.0, 0.0)) - orig_s
					if to_bs.length() < 600.0 and to_bs.normalized().dot(fwd_s) > 0.72:
						dir_s = to_bs.normalized()
				var len_s := _compute_volcanic_beam_len(orig_s, dir_s)
				s_origs[si] = orig_s
				s_dirs[si] = dir_s
				s_lens[si] = len_s
				_orient_beam_mesh(_shoulder_beams[si], orig_s, dir_s, len_s, 1.0 + 0.12 * sin(_time * 46.0 + float(si)))
				_orient_beam_mesh(_shoulder_halos[si], orig_s, dir_s, len_s, 1.05 + 0.16 * cos(_time * 38.0 + float(si)))
				_shoulder_impacts[si].visible = len_s < 600.0
				_shoulder_impacts[si].global_position = orig_s + dir_s * len_s
				_shoulder_impacts[si].scale = Vector3.ONE * (0.94 + 0.18 * sin(_time * 40.0))
				_shoulder_muzzles[si].visible = true
				_shoulder_muzzles[si].global_position = orig_s
				_shoulder_muzzles[si].scale = Vector3.ONE * (0.92 + 0.20 * sin(_time * 52.0 + float(si)))
			else:
				_shoulder_beams[si].visible = false
				_shoulder_halos[si].visible = false
				_shoulder_impacts[si].visible = false
				_shoulder_muzzles[si].visible = false
		if firing_s and int(_shoulder_laser_timer * 7.0) != int((_shoulder_laser_timer + delta) * 7.0):
			_trigger_fx_bounce_light((s_origs[0] + s_origs[1]) * 0.5 + fwd_s * 10.0, Color(1.0, 0.22, 0.18), 22.0, 150.0, 0.28)
			for si in 2:
				_apply_beam_damage(s_origs[si], s_dirs[si], 125.0 * _beam_counter_mult, 28.0, "SHOULDER RUBY CANNON!!")
				if s_lens[si] < 600.0 and si == 0:
					_spawn_toei_pyro_explosion(s_origs[si] + s_dirs[si] * s_lens[si], 0.85, false)
			if boss_s != null and boss_s.has_method("apply_giant_impulse") and global_position.distance_to(boss_s.global_position) < 600.0:
				boss_s.apply_giant_impulse(s_dirs[0] * 3.6)
	elif _shoulder_muzzles.size() == 2 and _shoulder_muzzles[0].visible:
		for si in 2:
			_shoulder_beams[si].visible = false
			_shoulder_halos[si].visible = false
			_shoulder_impacts[si].visible = false
			_shoulder_muzzles[si].visible = false

	# Robo [Shift+Q] Thick Braided HDR S.P.D. Catch-Rope Arrest Tether + 3 Energy Cuffs + Electric Arc Sparks!
	if _catch_rope_timer > 0.0:
		_catch_rope_timer = maxf(0.0, _catch_rope_timer - delta)
		var show_rope := (_catch_rope_timer > 0.14 and _catch_rope_timer < 1.38 and form == Form.ROBO)
		if show_rope and _catch_rope_beam != null:
			var orig_r := _get_bone_world_pos(_b_muzzle_catch_rope, Vector3(24.2, 50.4, -14.8))
			var boss_r := _find_primary_boss()
			var tgt_r := (boss_r.global_position + Vector3(0.0, 44.0, 0.0)) if (boss_r != null and global_position.distance_to(boss_r.global_position) < 185.0) else (orig_r - global_transform.basis.z * 96.0)
			var delta_r := tgt_r - orig_r
			var len_r := maxf(8.0, delta_r.length())
			_orient_beam_mesh(_catch_rope_beam, orig_r, delta_r.normalized(), len_r, 1.0 + 0.08 * sin(_time * 36.0))
			if _catch_rope_halo != null:
				_orient_beam_mesh(_catch_rope_halo, orig_r, delta_r.normalized(), len_r, 1.06 + 0.12 * cos(_time * 28.0))
			if _catch_rope_muzzle != null:
				_catch_rope_muzzle.visible = true; _catch_rope_muzzle.global_position = orig_r
			var coil_y := [-8.0, 0.0, 8.0]
			var coil_tilt := [deg_to_rad(14.0), deg_to_rad(-10.0), deg_to_rad(16.0)]
			for ci in _catch_rope_rings.size():
				var cr := _catch_rope_rings[ci]
				cr.visible = true
				cr.global_position = tgt_r + Vector3(0.0, coil_y[ci], 0.0)
				cr.rotation = Vector3(coil_tilt[ci], _time * (3.2 if ci % 2 == 0 else -3.8) + float(ci) * 1.1, deg_to_rad(-8.0 if ci == 1 else 10.0))
				cr.scale = Vector3.ONE * (1.02 + 0.06 * sin(_time * 24.0 + float(ci)))
				if ci < _catch_rope_sparks.size():
					var csp := _catch_rope_sparks[ci]
					csp.visible = true
					var s_ang := _time * 4.5 + float(ci) * 2.1
					csp.global_position = cr.global_position + Vector3(cos(s_ang) * 15.0, 0.0, sin(s_ang) * 15.0)
		elif _catch_rope_beam != null:
			_catch_rope_beam.visible = false
			if _catch_rope_halo != null: _catch_rope_halo.visible = false
			if _catch_rope_muzzle != null: _catch_rope_muzzle.visible = false
			for cr in _catch_rope_rings: cr.visible = false
			for csp in _catch_rope_sparks: csp.visible = false
	elif _catch_rope_beam != null and _catch_rope_beam.visible:
		_catch_rope_beam.visible = false
		if _catch_rope_halo != null: _catch_rope_halo.visible = false
		if _catch_rope_muzzle != null: _catch_rope_muzzle.visible = false
		for cr in _catch_rope_rings: cr.visible = false
		for csp in _catch_rope_sparks: csp.visible = false

	# Steering, Turbo Ram, 12,600-ton Inertia Physics & Knockback Skid!
	if _hit_stop_timer > 0.0:
		_hit_stop_timer = maxf(0.0, _hit_stop_timer - delta)
		shake_strength = maxf(shake_strength, 0.55)
		return

	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)
	if _knockdown_timer > 0.0:
		_knockdown_timer = maxf(0.0, _knockdown_timer - delta)
		_knockdown_elapsed += delta
		# Exact frame 32 (t=1.06s) 12,600-ton backpack ground-slam earthquake + street dust rings + tumbling debris + bridge jolt!
		if not _knockdown_slam_done and _knockdown_elapsed >= 1.04:
			_knockdown_slam_done = true
			shake_strength = maxf(shake_strength, 1.45)
			if sfx:
				sfx.play_mecha_sfx("explosion_giant", 0.5, 0.02, 0.85)
				sfx.play_mecha_sfx("transform_lock_clank", 0.0, 0.02, 0.82)
			var back_w := global_position + global_transform.basis.z * 22.0 + Vector3(0.0, 0.90, 0.0)
			_spawn_ground_shockwave(back_w, Color(0.96, 0.72, 0.36), 5.4)
			_spawn_ground_shockwave(back_w + global_transform.basis.z * 14.0, Color(0.82, 0.78, 0.72), 4.2)
			_spawn_dust_debris_cluster(back_w, 20, 16, true, 1.85)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.95, 0.75), Vector3(32.0, 0.0, 14.0), true, 0.55)
			ground_quake_impulse.emit(back_w, 2.4)
		if _knockdown_timer <= 0.0:
			alert_active = (bridge != null and bridge.red_light_on)
			poise = max_poise
			_knockdown_immunity_timer = 18.0
			if sfx: sfx.play_sfx("hq_cockpit_chime", -3.0, 0.0, 1.08)
			voice_line_triggered.emit("HỆ THỐNG CÂN BẰNG", "DekaBase Robo đã đứng vững — Kích hoạt Con Quay Chống Ngã (18 giây)!")

	_flush_buffered_action()

	if _shift_pulse_t > 0.0:
		_shift_pulse_t = maxf(0.0, _shift_pulse_t - delta)
	var shift_held := false
	var guard_input := false
	var guard_fresh := false
	var alt_held := false
	var throttle := 0.0
	var turn := 0.0
	var strafe := 0.0
	var move_locked := (_is_transforming or _knockdown_timer > 0.0 or _stagger_timer > 0.54 or _volcanic_firing or is_bay_movement_locked())
	if ai_driving:
		var ai_cmd := _step_dekabase_ai(delta, move_locked)
		throttle = ai_cmd.x
		turn = ai_cmd.y
		strafe = ai_cmd.z
		alt_held = ai_cmd.w > 0.5
		shift_held = _ai_guard_t > 0.0
		guard_input = shift_held
		guard_fresh = _ai_guard_fresh
		_ai_guard_fresh = false
		_shift_was_held = guard_input
		set_guard_held(guard_input and absf(strafe) < 0.05, guard_fresh)
	else:
		shift_held = _qa_hold_shift or _shift_pulse_t > 0.0 or SpdHud.is_key_down(KEY_SHIFT)
		guard_input = shift_held or _rmb_held
		guard_fresh = guard_input and not _shift_was_held
		_shift_was_held = guard_input
		alt_held = _qa_sim_sprint or SpdHud.is_key_down(KEY_CTRL)
		throttle = _qa_sim_throttle; turn = _qa_sim_turn; strafe = 0.0
		if not move_locked:
			var kw := SpdHud.is_key_down(KEY_W) or Input.is_key_pressed(KEY_UP)
			var ks := SpdHud.is_key_down(KEY_S) or Input.is_key_pressed(KEY_DOWN)
			var ka := SpdHud.is_key_down(KEY_A) or Input.is_key_pressed(KEY_LEFT)
			var kd := SpdHud.is_key_down(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
			if kw: throttle += 1.0
			if ks: throttle -= 1.0
			throttle = clampf(throttle, -1.0, 1.0)
			if form == Form.ROBO and shift_held and (ka or kd):
				if ka: strafe -= 1.0
				if kd: strafe += 1.0
			else:
				if ka: turn += 1.0
				if kd: turn -= 1.0
			turn = clampf(turn, -1.0, 1.0)
			if (absf(throttle) > 0.05 or absf(strafe) > 0.05 or absf(turn) > 0.05) and _crouch_active:
				_crouch_active = false
		set_guard_held(guard_input and (_rmb_held or absf(strafe) < 0.05), guard_fresh)

	var max_kmh := float(FORM_SPECS[form]["max_kmh"])
	var sprint_charging := (form == Form.ROBO and alt_held and throttle > 0.1 and not _guard_active)
	if form == Form.CRAWLER and _turbo_active:
		max_kmh = 165.0
	elif form == Form.ROBO and _guard_active:
		max_kmh = 22.0
	elif sprint_charging:
		max_kmh = 98.0
	elif form == Form.ROBO and throttle < -0.1:
		max_kmh = 40.0
	var max_mps := max_kmh / 3.6
	var is_operating := absf(throttle) > 0.05 or absf(turn) > 0.05 or absf(strafe) > 0.05 or absf(_turn_ang_vel) > 0.05 or _volcanic_firing or _barrage_shots_left > 0 or _cannon_cd > 0.0
	var fwd_accel := 0.0

	if form == Form.HQ:
		hp = minf(max_hp, hp + 95.0 * delta)
		volcanic_charge = minf(100.0, volcanic_charge + 20.0 * delta)
		velocity = Vector3.ZERO; speed_kmh = 0.0; _knockback_vel = Vector3.ZERO; _momentum_vel = Vector2.ZERO; _turn_ang_vel = 0.0; _was_moving = false
		_is_airborne = false; _vert_vel = 0.0; _anchor_brake_t = 0.0
		_chassis_heave_y = lerpf(_chassis_heave_y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_chassis_heave_vel = 0.0
		if _exterior_root != null:
			_exterior_root.position.y = _chassis_heave_y
		if _crawler_group != null:
			_crawler_group.rotation = Vector3.ZERO
	else:
		_jump_cd = maxf(0.0, _jump_cd - delta)
		_anchor_brake_t = maxf(0.0, _anchor_brake_t - delta)
		_wall_impact_cd = maxf(0.0, _wall_impact_cd - delta)
		_titan_collide_cd = maxf(0.0, _titan_collide_cd - delta)
		# 1) True 12,600-ton Rotational Moment of Inertia (Speed-Sensitive Crawler Steering & Weighted Hydraulic Torque Spool-Up!)
		var spd_ratio := clampf(_momentum_vel.length() / 42.0, 0.0, 1.0)
		var max_turn_rate := ((lerpf(0.60, 0.42, spd_ratio)) if form == Form.CRAWLER else (0.50 if sprint_charging else 0.66))
		var want_turn_vel := turn * max_turn_rate
		var turn_accel := (1.85 if absf(turn) > 0.05 else 2.65) if form == Form.CRAWLER else (2.15 if absf(turn) > 0.05 else 3.05)
		if absf(turn) > 0.1 and absf(_turn_ang_vel) < 0.08 and _turn_groan_cd <= 0.0:
			_turn_groan_cd = 0.95
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -4.2, 0.04, 0.78)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(turn * -0.05, -0.04, 0.0), Vector3(0.0, 0.0, turn * 4.5), false, 0.0)
		_turn_ang_vel = move_toward(_turn_ang_vel, want_turn_vel, turn_accel * delta)
		rotation.y += _turn_ang_vel * delta

		var fwd := -global_transform.basis.z
		var right_v := global_transform.basis.x
		# 2) Heavy Startup Hydraulic Actuator Groan & Chassis Launch Surge when awakening from standstill!
		var wants_move := absf(throttle) > 0.05 or absf(strafe) > 0.05
		if wants_move and not _was_moving and speed_kmh < 8.0 and _startup_groan_cd <= 0.0 and not _is_airborne:
			_startup_groan_cd = 1.15
			if sfx:
				sfx.play_mecha_sfx("mecha_hydraulic", -2.8, 0.03, 0.76)
				sfx.play_mecha_sfx("transform_lock_clank", -8.8, 0.03, 0.78)
			_step_body_pitch_vel -= 7.5 * signf(throttle if absf(throttle) > 0.05 else 1.0)
			if form == Form.CRAWLER:
				_crawler_pitch_vel += 9.5 * signf(throttle if absf(throttle) > 0.05 else 1.0)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.10, 0.12 * throttle), Vector3(4.2 * throttle, 0.0, 0.0), false, 0.0)
		_was_moving = wants_move

		# 3) Decoupled 12,600-ton Macro Inertia:
		#    - Crawler 82m: Non-Holonomic Tracked Traction (v_fwd) vs Heavy Lateral Tread Grip (v_lat) + Turbo Power-Drift & Anchor Brake!
		#    - Robo 88.5m: Bipedal Macro Momentum × Stride-Phase Gait Pulse + Airborne Momentum Conservation!
		var is_reverse_brake := (throttle * _prev_fwd_speed < -2.0)
		var base_vx := 0.0
		var base_vz := 0.0
		if form == Form.CRAWLER:
			var fwd_2 := Vector2(fwd.x, fwd.z)
			var right_2 := Vector2(right_v.x, right_v.z)
			var v_fwd := _momentum_vel.dot(fwd_2)
			var v_lat := _momentum_vel.dot(right_2)
			var want_fwd := 0.0 if _anchor_brake_t > 0.0 else (throttle * max_mps)
			var long_rate := 6.8 if _anchor_brake_t > 0.0 else (2.55 if _turbo_active else (2.60 if is_reverse_brake else (1.52 if wants_move else 1.55)))
			# High lateral tread grip (6.2/s) keeps Crawler locked on its tank tracks, relaxing to 2.7/s during 165 km/h Turbo power-drift!
			var lat_grip := 8.5 if _anchor_brake_t > 0.0 else (2.7 if (_turbo_active and absf(v_fwd) > 26.0) else 6.2)
			v_fwd = lerpf(v_fwd, want_fwd, clampf(delta * long_rate, 0.0, 1.0))
			v_lat = lerpf(v_lat, 0.0, clampf(delta * lat_grip, 0.0, 1.0))
			_momentum_vel = fwd_2 * v_fwd + right_2 * v_lat
			base_vx = _momentum_vel.x
			base_vz = _momentum_vel.y
		else:
			var tgt_vel := fwd * (throttle * max_mps) + right_v * (strafe * (32.0 / 3.6))
			var accel := 0.35 if _is_airborne else (2.65 if is_reverse_brake else (1.68 if sprint_charging else (1.24 if wants_move else 1.75)))
			_momentum_vel.x = lerpf(_momentum_vel.x, tgt_vel.x, clampf(delta * accel, 0.0, 1.0))
			_momentum_vel.y = lerpf(_momentum_vel.y, tgt_vel.z, clampf(delta * accel, 0.0, 1.0))
			var stride_pulse := _compute_stride_pulse() if (not _is_airborne and _momentum_vel.length() > 1.2) else 1.0
			var gait_mul := lerpf(1.0, stride_pulse, clampf(_momentum_vel.length() / 7.5, 0.0, 1.0))
			base_vx = _momentum_vel.x * gait_mul
			base_vz = _momentum_vel.y * gait_mul

		# Decay heavy steel-on-asphalt backward knockback skid with horizontal asphalt spark waves!
		if _knockback_vel.length() > 0.35:
			_knockback_vel *= exp(-delta * (1.2 if _is_airborne else 2.8))
			_skid_spark_cd -= delta
			if _skid_spark_cd <= 0.0 and form == Form.ROBO and not _is_airborne:
				_skid_spark_cd = 0.14
				if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -6.5, 0.06, 1.15)
				_spawn_ground_shockwave(global_position + Vector3(0.0, 0.85, 0.0), Color(1.0, 0.74, 0.28), 3.2)
		else:
			_knockback_vel = Vector3.ZERO

		var pre_vel := Vector3(base_vx + _knockback_vel.x, 0.0, base_vz + _knockback_vel.z)
		velocity.x = pre_vel.x
		velocity.z = pre_vel.z
		if _is_airborne:
			_vert_vel -= 32.0 * delta
			velocity.y = _vert_vel
		else:
			velocity.y = 0.0
		move_and_slide()
		_handle_wall_collisions(pre_vel, delta)
		if _is_airborne:
			_air_peak_y = maxf(_air_peak_y, global_position.y)
			if (is_on_floor() or global_position.y <= 0.18) and _vert_vel < 0.0:
				var imp_v := absf(_vert_vel)
				global_position.y = 0.0
				_is_airborne = false
				_vert_vel = 0.0
				_on_robo_landing_slam(imp_v)
		else:
			global_position.y = 0.0
		_resolve_giant_body_collisions(delta)
		var fwd_speed := _momentum_vel.dot(Vector2(fwd.x, fwd.z))
		var lat_speed := _momentum_vel.dot(Vector2(right_v.x, right_v.z))
		fwd_accel = clampf((fwd_speed - _prev_fwd_speed) / maxf(delta, 0.008), -28.0, 28.0)
		var prev_fwd := _prev_fwd_speed
		_prev_fwd_speed = fwd_speed
		# 4) Heavy 12,600-ton Heel-Dig Brake Skid & Settling Inertia when decelerating from Sprint or Walk!
		if form == Form.ROBO and fwd_accel < -8.2 and prev_fwd > 14.2 and _brake_vent_cd <= 0.0:
			_brake_vent_cd = 1.6
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -5.5, 0.04, 0.84)
			if throttle <= 0.05 and _combat_anim_timer <= 0.0 and _knockdown_timer <= 0.0 and _stagger_timer <= 0.0 and not _volcanic_firing:
				_combat_anim_timer = 1.28
				_play_robo_anim("AN_DekaBase_Brake_Skid_Stop", 0.12, 1.0, true)
		elif form == Form.ROBO and ((fwd_accel < -5.2 and prev_fwd > 7.5 and absf(throttle) < 0.05) or (is_reverse_brake and absf(prev_fwd) > 6.5)) and _heavy_stop_cd <= 0.0:
			_heavy_stop_cd = 1.25
			_step_body_pitch_vel += 14.5 * signf(prev_fwd)
			if sfx:
				sfx.play_mecha_sfx("mecha_steam_vent", -6.0, 0.04, 0.82)
				sfx.play_mecha_sfx("mecha_step", -1.8, 0.03, 0.78)
			_spawn_asphalt_scuff(global_position + global_transform.basis * Vector3(-15.0, 0.08, -3.0), 1.12, true)
			_spawn_asphalt_scuff(global_position + global_transform.basis * Vector3( 15.0, 0.08, -3.0), 1.12, true)
			_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(-18.0, 24.0, -2.0), -global_transform.basis.x, 5)
			_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3( 18.0, 24.0, -2.0),  global_transform.basis.x, 5)
			if bridge != null:
				bridge.apply_bridge_impulse(Vector3(0.0, -0.24, -0.32 * signf(prev_fwd)), Vector3(-14.5 * signf(prev_fwd), 0.0, 0.0), false, 0.0)
		_move_pitch_inertia = lerpf(_move_pitch_inertia, clampf(fwd_accel * 0.0085, deg_to_rad(-6.2), deg_to_rad(6.5)), clampf(delta * 4.2, 0.0, 1.0))
		_move_roll_inertia = lerpf(_move_roll_inertia, clampf(_turn_ang_vel * deg_to_rad(7.5) - lat_speed * deg_to_rad(0.45), deg_to_rad(-5.5), deg_to_rad(5.5)), clampf(delta * 4.2, 0.0, 1.0))
		_turn_yaw_inertia = lerpf(_turn_yaw_inertia, clampf(_turn_ang_vel * deg_to_rad(14.5), deg_to_rad(-9.5), deg_to_rad(9.5)), clampf(delta * 4.2, 0.0, 1.0))
		speed_kmh = _momentum_vel.length() * 3.6
		# Continuous Crawler twin-track volumetric dust wake + asphalt gravel + tread scuffs + bridge rumble!
		if form == Form.CRAWLER and speed_kmh > 14.0:
			_crawler_dust_cd -= delta
			if _crawler_dust_cd <= 0.0:
				_crawler_dust_cd = 0.14 if _turbo_active else 0.26
				var cr_int := 1.48 if _turbo_active else clampf(speed_kmh / 72.0, 0.58, 1.10)
				for sx in [-18.5, 18.5]:
					var tr_p := global_position + global_transform.basis * Vector3(sx, 0.9, 34.0)
					_spawn_dust_debris_cluster(tr_p, 4, 3 if _turbo_active else 1, _turbo_active, cr_int)
					_spawn_asphalt_scuff(tr_p, 0.85, true)
				if bridge != null:
					bridge.apply_bridge_impulse(Vector3(randf_range(-0.05, 0.05), -0.14 * cr_int, 0.0), Vector3(0.0, 0.0, randf_range(-2.8, 2.8) * cr_int), false, 0.0)
		if bridge != null and absf(fwd_accel) > 2.4:
			bridge.apply_bridge_impulse(Vector3.ZERO, Vector3(clampf(fwd_accel * 0.58, -10.5, 10.5) * delta * 8.0, 0.0, 0.0), false, 0.0)

		# Crawler Turbo Ram Impact check (with real 12,600t momentum exchange & Boss shove)!
		if form == Form.CRAWLER and speed_kmh > 105.0 and _ram_cd <= 0.0:
			var boss := _find_primary_boss()
			if boss != null and global_position.distance_to(boss.global_position) < 48.0:
				_ram_cd = 4.5
				shake_strength = 0.92
				_momentum_vel *= 0.45
				_crawler_pitch_vel += 14.0
				_chassis_heave_vel -= 4.5
				if sfx:
					sfx.play_mecha_sfx("explosion_giant", 0.2, 0.02)
					sfx.play_mecha_sfx("mecha_punch", 0.0, 0.03)
				boss.apply_hit(580.0, boss.global_position + Vector3(0.0, 26.0, 0.0), fwd, "CRAWLER TURBO RAM IMPACT!!")
				if boss.has_method("apply_giant_impulse"):
					boss.apply_giant_impulse(fwd * 28.0)
				_spawn_shockwave_ring(boss.global_position + Vector3(0.0, 22.0, 0.0), Color(0.20, 1.0, 0.56))
				voice_line_triggered.emit("DEKABASE CRAWLER", "TÔNG XUYÊN PHÁO ĐÀI 165 KM/H — CRAWLER TURBO RAM IMPACT!!")

		if _combat_anim_timer > 0.0:
			_combat_anim_timer = maxf(0.0, _combat_anim_timer - delta)

		if form == Form.ROBO:
			if _combat_anim_timer <= 0.0 and not _volcanic_firing and _transform_timer <= 0.0 and _knockdown_timer <= 0.0 and _stagger_timer <= 0.0:
				if _crouch_active:
					# Hold deep crouched pose cleanly at frame 28 (0.93s) without resetting to upright frame 0!
					if _robo_anim != null:
						var can := GlbLoaderUtil.resolve_anim_name(_robo_anim, "AN_DekaBase_Crouch_Inspect")
						if can != &"":
							if _cur_robo_anim != can:
								_cur_robo_anim = can
								_robo_anim.play(can, 0.12)
							_robo_anim.seek(0.93, true)
							_robo_anim.pause()
				elif _guard_active:
					_play_robo_anim("AN_DekaBase_Guard", 0.16, 1.0)
				elif absf(lat_speed) > 1.2 and absf(lat_speed) >= absf(fwd_speed):
					# Exact Blender STRIDE_METRICS calibrated Strafe (48.9 km/h natural -> zero foot skating!)
					var strafe_rate := clampf((absf(lat_speed) * 3.6) / 48.9, 0.65, 1.15)
					_play_robo_anim("AN_DekaBase_Strafe_L" if lat_speed < 0.0 else "AN_DekaBase_Strafe_R", 0.18, strafe_rate)
				elif sprint_charging and speed_kmh > 52.0:
					# Exact Blender STRIDE_METRICS calibrated Sprint Charge (108 km/h heavy cadence -> monumental stride!)
					var sprint_rate := clampf(speed_kmh / 108.0, 0.70, 1.12)
					_play_robo_anim("AN_DekaBase_Sprint_Charge", 0.20, sprint_rate)
				elif speed_kmh > 3.6:
					# Exact Blender STRIDE_METRICS calibrated Walk (54.0 km/h) & Walk_Back (48.6 km/h) -> ZERO fast-forward skating!
					var nat_kmh := 48.6 if fwd_speed < -0.8 else 54.0
					var walk_rate := clampf(speed_kmh / nat_kmh, 0.62, 1.15)
					_play_robo_anim("AN_DekaBase_Walk_Back" if fwd_speed < -0.8 else "AN_DekaBase_Walk", 0.24, walk_rate)
				elif absf(_turn_ang_vel) > 0.09 or absf(turn) > 0.1:
					var t_dir := _turn_ang_vel if absf(_turn_ang_vel) > 0.05 else turn
					var t_rate := clampf(absf(_turn_ang_vel) / 0.58, 0.68, 1.12)
					_play_robo_anim("AN_DekaBase_Turn_L" if t_dir > 0.0 else "AN_DekaBase_Turn_R", 0.22, t_rate)
				else:
					_play_robo_anim("AN_DekaBase_Idle_Scan", 0.30, 1.0)
			# Keep 1P Robo skeleton active during active combat/weapons so all 12 _pending_* cues & bone muzzles fire reliably, then sleep when idle!
			var combat_need_live := (_combat_anim_timer > 0.0 or _volcanic_firing or _knockdown_timer > 0.0 or _stagger_timer > 0.0 or _catch_rope_timer > 0.0 or _knee_laser_timer > 0.0 or _shoulder_laser_timer > 0.0 or _eye_laser_timer > 0.0)
			var ext_vis_live := (_exterior_root == null or _exterior_root.visible)
			if _robo_anim != null and not _is_transforming:
				_robo_anim.active = ext_vis_live or combat_need_live
			_step_robo_anim_audio()
			if not _is_airborne:
				_step_1p_cockpit_footstep_clock(delta, fwd_speed, lat_speed, sprint_charging)
			# 2nd-Order Spring-Damper 12,600-ton Vertical Chassis Suspension (k=34, c=6.8)!
			var s_dt := minf(delta, 0.033)
			_chassis_heave_vel += (-34.0 * _chassis_heave_y - 6.8 * _chassis_heave_vel) * s_dt
			_chassis_heave_y = clampf(_chassis_heave_y + _chassis_heave_vel * s_dt, -2.4, 1.1)
			_exterior_root.position.y = _chassis_heave_y
			if _crawler_group != null:
				_crawler_group.rotation = Vector3.ZERO
			_apply_procedural_head_waist_look(delta)
		else:
			# Crawler 82m Heavy Tracked Chassis Pitch/Roll & Vertical Suspension!
			var s_dt_c := minf(delta, 0.033)
			_chassis_heave_vel += (-32.0 * _chassis_heave_y - 6.6 * _chassis_heave_vel) * s_dt_c
			_chassis_heave_y = clampf(_chassis_heave_y + _chassis_heave_vel * s_dt_c, -1.6, 0.9)
			var tgt_cp := clampf(fwd_accel * 0.22 - (4.6 if _anchor_brake_t > 0.0 else 0.0), -5.8, 3.8)
			var tgt_cr := clampf(-_turn_ang_vel * (speed_kmh / 36.0) * 2.2 - lat_speed * 0.14, -4.5, 4.5)
			_crawler_pitch_vel += (-26.0 * (_crawler_pitch - tgt_cp) - 6.2 * _crawler_pitch_vel) * s_dt_c
			_crawler_pitch = clampf(_crawler_pitch + _crawler_pitch_vel * s_dt_c, -6.5, 4.8)
			_crawler_roll_vel += (-24.0 * (_crawler_roll - tgt_cr) - 5.8 * _crawler_roll_vel) * s_dt_c
			_crawler_roll = clampf(_crawler_roll + _crawler_roll_vel * s_dt_c, -5.5, 5.5)
			var road_vib := sin(_time * 18.0) * 0.10 * clampf(speed_kmh / 95.0, 0.0, 1.0)
			_exterior_root.position.y = _chassis_heave_y + road_vib
			if _crawler_group != null:
				_crawler_group.rotation = Vector3(deg_to_rad(_crawler_pitch), 0.0, deg_to_rad(_crawler_roll))
		volcanic_charge = minf(100.0, volcanic_charge + 6.5 * delta)

	if bridge != null:
		var heavy_firing := _volcanic_firing or _barrage_shots_left > 0 or _shoulder_laser_timer > 0.0 or _knee_laser_timer > 0.0 or _eye_laser_timer > 0.0
		var norm_turn := clampf(_turn_ang_vel / 0.62, -1.0, 1.0)
		bridge.step_locomotion_rumble(
			delta,
			speed_kmh,
			max_kmh,
			norm_turn,
			strafe,
			form == Form.CRAWLER,
			sprint_charging or _turbo_active,
			heavy_firing,
			throttle,
			fwd_accel
		)
		var p_act := "idle"
		if _stagger_timer > 0.0 or _knockdown_timer > 0.0 or shake_strength > 0.52:
			p_act = "impact"
		elif heavy_firing or _combat_anim_timer > 0.0:
			p_act = "fire"
		elif speed_kmh > 3.0 or absf(_turn_ang_vel) > 0.08 or absf(strafe) > 0.08:
			p_act = "steer"
		elif is_operating:
			p_act = "operate"
		var b_tel := _find_primary_boss()
		var b_dist := global_position.distance_to(b_tel.global_position) if b_tel != null else -1.0
		var tel_act := "VOLCANIC BUSTER!" if _volcanic_firing else ("CHẮN GIÁP ANUBICIUM" if _guard_active else ("SONG PHÁO VAI RUBY" if _shoulder_laser_timer > 0.0 else ("CẬN CHIẾN 12.600T" if _combat_anim_timer > 0.0 else ("BÁO ĐỘNG ĐỎ S.P.D." if (alert_active or is_cockpit_red_light_on()) else "TRỰC CHIẾN F5"))))
		bridge.set_combat_focus_dark(_volcanic_firing or _knee_laser_timer > 0.10 or _shoulder_laser_timer > 0.10 or _eye_laser_timer > 0.08)
		if _shoulder_laser_timer > 0.10 and int(_time * 8.0) != int((_time - delta) * 8.0):
			bridge.trigger_muzzle_flash(Color(1.0, 0.24, 0.22), 4.4)
		bridge.update_live_telemetry(hp, max_hp, volcanic_charge, b_dist, tel_act)
		bridge.update_pilot_anim(is_operating, is_first_person and cockpit_cam_mode == CockpitCam.HELM_EYE, p_act)
		bridge.step_bridge(delta, Vector3.ZERO, false, alert_active or _volcanic_firing or _barrage_shots_left > 0)

	# True Low-Frequency Tectonic Seismic Camera Quake (k=24/c=5.2 -> 12,600-ton Footstep Drop + Chase Mass-Lag + 6-DOF Cockpit Suspension!)
	shake_strength = maxf(0.0, shake_strength - delta * 1.35)
	var sdt := minf(delta, 0.033)
	_cam_quake_vel += (-24.0 * _cam_quake_pos - 5.2 * _cam_quake_vel) * sdt
	_cam_quake_pos = (_cam_quake_pos + _cam_quake_vel * sdt).clamp(Vector3(-3.0, -3.8, -2.0), Vector3(3.0, 2.6, 2.0))
	_cam_quake_roll_vel += (-22.0 * _cam_quake_roll - 4.8 * _cam_quake_roll_vel) * sdt
	_cam_quake_roll = clampf(_cam_quake_roll + _cam_quake_roll_vel * sdt, -4.2, 4.2)
	_step_body_pitch_vel += (-28.0 * _step_body_pitch - 5.6 * _step_body_pitch_vel) * sdt
	_step_body_pitch = clampf(_step_body_pitch + _step_body_pitch_vel * sdt, -4.8, 5.2)
	_step_body_roll_vel += (-24.0 * _step_body_roll - 5.0 * _step_body_roll_vel) * sdt
	_step_body_roll = clampf(_step_body_roll + _step_body_roll_vel * sdt, -4.6, 4.6)

	# Smart Driving Auto-Recenter & Silky Mouse Micro-Smoothing (Hold [Alt] unlocks 100% sovereign 360-deg Free-Look!)
	var fl_alt := is_freelook_held()
	if fl_alt:
		_cam_orbit_idle_t = 0.0
	else:
		_cam_orbit_idle_t += delta
		if is_first_person and (absf(_cockpit_look_yaw) > 0.78 or absf(_cockpit_look_pitch) > 0.42):
			var sm_ret_cp := 1.0 - exp(-9.5 * delta)
			_cockpit_look_yaw = lerpf(_cockpit_look_yaw, 0.0, sm_ret_cp)
			_cockpit_look_pitch = lerpf(_cockpit_look_pitch, 0.0, sm_ret_cp)
		if is_piloted and form != Form.HQ and _cam_orbit_idle_t > 1.45 and (absf(throttle) > 0.12 or absf(_turn_ang_vel) > 0.08):
			if is_first_person:
				_cockpit_look_yaw = lerpf(_cockpit_look_yaw, 0.0, clampf(delta * 2.2, 0.0, 1.0))
				_cockpit_look_pitch = lerpf(_cockpit_look_pitch, 0.0, clampf(delta * 2.2, 0.0, 1.0))
			else:
				cam_yaw = lerp_angle(cam_yaw, 0.0, clampf(delta * 1.85, 0.0, 1.0))
	if absf(wrapf(cam_yaw - _cam_yaw_vis, -PI, PI)) > 0.55 or absf(cam_pitch - _cam_pitch_vis) > 0.42:
		_cam_yaw_vis = cam_yaw
		_cam_pitch_vis = cam_pitch
	else:
		var sm_m := 1.0 - exp(-24.0 * delta)
		_cam_yaw_vis = lerp_angle(_cam_yaw_vis, cam_yaw, sm_m)
		_cam_pitch_vis = lerpf(_cam_pitch_vis, cam_pitch, sm_m)
	var sm_cp := 1.0 - exp(-22.0 * delta)
	_cockpit_yaw_vis = lerpf(_cockpit_yaw_vis, _cockpit_look_yaw, sm_cp)
	_cockpit_pitch_vis = lerpf(_cockpit_pitch_vis, _cockpit_look_pitch, sm_cp)

	var want_lag_dist := clampf(fwd_accel * 0.42, -4.2, 5.5) + (6.8 if (sprint_charging or _turbo_active) else clampf(speed_kmh * 0.035, 0.0, 4.5))
	_cam_3p_lag_dist = lerpf(_cam_3p_lag_dist, want_lag_dist, clampf(delta * 2.8, 0.0, 1.0))
	_cam_3p_lag_yaw = lerpf(_cam_3p_lag_yaw, clampf(-_turn_ang_vel * 0.095, -0.075, 0.075), clampf(delta * 3.4, 0.0, 1.0))
	_cam_3p_bank_roll = lerpf(_cam_3p_bank_roll, clampf(_turn_ang_vel * 2.4, -1.8, 1.8), clampf(delta * 3.6, 0.0, 1.0))

	var s_t := _time * 22.0
	var shk := Vector3(
		sin(s_t) * 0.65 + cos(s_t * 1.71) * 0.35,
		cos(s_t * 0.92) * 0.78 + sin(s_t * 2.13) * 0.22,
		0.0
	) * shake_strength
	# Dynamic Toei 35mm Finisher Hero Camera Whip (`ep49/e_036`, `crwl_021` — yields when player holds [Alt] Free-Look!):
	var want_fin_cam := (not is_first_person) and (not fl_alt) and ((_volcanic_firing and _volcanic_timer >= 0.48) or (_barrage_shots_left > 0 and form == Form.CRAWLER))
	_finisher_cam_blend = move_toward(_finisher_cam_blend, 1.0 if want_fin_cam else 0.0, delta * (3.6 if want_fin_cam else 2.2))
	var fc_e := _finisher_cam_blend * _finisher_cam_blend * (3.0 - 2.0 * _finisher_cam_blend)
	var fin_yaw_off := deg_to_rad(138.0) if _volcanic_firing else deg_to_rad(118.0)
	var fin_pitch := deg_to_rad(6.5) if _volcanic_firing else deg_to_rad(5.5)
	var fin_dist := 122.0 if _volcanic_firing else 96.0

	var target_dist := lerpf((cam_3p_dist + _cam_3p_lag_dist) * (1.56 if telephoto_lens else 1.0), fin_dist, fc_e)
	var target_yaw := lerp_angle(rotation.y + _cam_yaw_vis + _cam_3p_lag_yaw, rotation.y + fin_yaw_off, fc_e)
	var target_pitch := lerpf(_cam_pitch_vis, fin_pitch, fc_e)
	_cam_3p_arm.position.x = lerpf(24.0, 8.0, fc_e)
	_cam_3p_arm.position.y = lerpf(0.0, 14.0 if _volcanic_firing else 4.0, fc_e)
	_cam_3p_arm.spring_length = lerpf(_cam_3p_arm.spring_length, target_dist, clampf(delta * 5.8, 0.0, 1.0))
	_cam_3p_pivot.global_rotation = Vector3(target_pitch, target_yaw, deg_to_rad(_cam_quake_roll * 0.70 + _cam_3p_bank_roll))
	var crane_w_off := Vector3(sin(_time * TAU * 0.19) * 0.14, cos(_time * TAU * 0.24) * 0.18, 0.0) * (1.0 - fc_e) * user_shake_scale
	_cam_3p.position = (shk * 1.05 + _cam_quake_pos) * user_shake_scale + crane_w_off
	# Real 2004 Toei 35mm Monumental Lens (48 deg Wide or 26 deg 72mm Telephoto Compression!)
	var speed_fov_add := clampf((speed_kmh - 65.0) * 0.032, 0.0, 4.0) if form == Form.CRAWLER else 0.0
	var base_fov := (26.0 + user_fov_offset * 0.45) if telephoto_lens else (48.0 + user_fov_offset)
	var want_m_fov := base_fov + speed_fov_add + (4.0 if _turbo_active else (2.5 if _cur_robo_anim == &"AN_DekaBase_Sprint_Charge" else 0.0))
	if _volcanic_firing:
		want_m_fov = 41.5
	elif _barrage_shots_left > 0 and form == Form.CRAWLER:
		want_m_fov = 42.0
	_cam_3p.fov = lerpf(_cam_3p.fov, clampf(want_m_fov, 22.0, 78.0), clampf(delta * 5.5, 0.0, 1.0))
	if bridge != null and not _is_transforming:
		var bq_p := bridge.get_quake_cam_offset()
		var bq_r := bridge.get_quake_cam_rot_rad()
		var crwl_1p := (form == Form.CRAWLER and not bridge.is_using_battle_form2())
		var helm_pos := Vector3(0.0, 1.50, -0.32) if crwl_1p else Vector3(0.0, 1.50, -0.34)
		var helm_pitch := deg_to_rad(-22.5) if crwl_1p else deg_to_rad(-5.0)
		bridge.cam_1p_helm.position = helm_pos + shk * (0.022 * user_shake_scale) + bq_p
		bridge.cam_1p_helm.rotation = Vector3(helm_pitch + _cockpit_pitch_vis + bq_r.x, _cockpit_yaw_vis + bq_r.y, bq_r.z)
		bridge.cam_1p_cmd.position = Vector3(0.88, 1.48, 0.88) + shk * (0.020 * user_shake_scale) + bq_p * 0.90
		bridge.cam_1p_cmd.rotation = Vector3(deg_to_rad(-7.0) + _cockpit_pitch_vis * 0.35 + bq_r.x * 0.85, deg_to_rad(27.0) + _cockpit_yaw_vis * 0.35 + bq_r.y * 0.65, bq_r.z * 0.90)


func _orient_beam_mesh(mesh_node: MeshInstance3D, start_w: Vector3, dir_w: Vector3, length: float, rad_scale: float) -> void:
	if mesh_node == null:
		return
	var nd := dir_w.normalized()
	mesh_node.visible = true
	mesh_node.global_position = start_w + nd * (length * 0.5)
	var up_ref := Vector3.RIGHT if absf(nd.y) > 0.98 else Vector3.UP
	mesh_node.look_at(start_w + nd * (length + 10.0), up_ref)
	mesh_node.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mesh_node.scale = Vector3(rad_scale, length, rad_scale)


func _apply_bone_look_delta(bone_idx: int, add_q: Quaternion, key: String) -> void:
	if _robo_skel == null or bone_idx < 0:
		return
	var cur_q := _robo_skel.get_bone_pose_rotation(bone_idx)
	var base_q := cur_q
	if _last_bone_written.has(key) and cur_q.is_equal_approx(_last_bone_written[key] as Quaternion):
		base_q = cur_q * (_last_bone_add[key] as Quaternion).inverse()
	var new_q := (base_q * add_q).normalized()
	_robo_skel.set_bone_pose_rotation(bone_idx, new_q)
	_last_bone_written[key] = new_q
	_last_bone_add[key] = add_q


const _HEAD_LOOK_BLOCK_ANIMS := {
	&"AN_DekaBase_Look_Sweep": true, &"AN_DekaBase_Crouch_Inspect": true, &"AN_DekaBase_LookUp_LeanBack": true,
	&"AN_DekaBase_Hit_Stagger_Back": true, &"AN_DekaBase_Hit_Stagger_Side": true, &"AN_DekaBase_Knockdown_Back": true,
	&"AN_DekaBase_Double_Hammer": true, &"AN_DekaBase_Hero_Salute": true, &"AN_DekaBase_Landing_Heavy": true,
	&"AN_DekaBase_Shoulder_Cannon": true, &"AN_DekaBase_Uppercut_Sky": true, &"AN_DekaBase_Backhand_Sweep": true,
	&"AN_DekaBase_Full_Burst_AllOut": true, &"AN_DekaBase_Emergency_RollCall": true, &"AN_DekaBase_Shield_Bash": true,
	&"AN_DekaBase_Knee_Drop_Brace": true, &"AN_DekaBase_Power_Roar": true, &"AN_DekaBase_Heavy_Stomp_Quake": true,
	&"AN_DekaBase_Brake_Skid_Stop": true, &"AN_DekaBase_Knockdown_Side": true, &"AN_DekaBase_Guard_Impact": true,
	&"AN_DekaBase_Head_Butt_Ram": true, &"AN_DekaBase_Low_Sweep_Kick": true, &"AN_DekaBase_Catch_Rope_Throw": true,
	&"AN_DekaBase_Battle_Ready_Intro": true,
}

func _apply_procedural_head_waist_look(delta: float) -> void:
	## Smooth real-time Head L/R + Up/Down + Automatic Waist Lean-Back on Steep Look-Up & Stoop on Look-Down + Motion Inertia!
	if _robo_skel == null or _volcanic_firing or _knockdown_timer > 0.0 or _stagger_timer > 0.0 or _HEAD_LOOK_BLOCK_ANIMS.has(_cur_robo_anim):
		_last_bone_written.clear()
		_last_bone_add.clear()
		return
	var tgt_yaw := 0.0
	var tgt_pitch := 0.0
	if is_piloted:
		if is_first_person:
			tgt_yaw = _cockpit_look_yaw
			tgt_pitch = _cockpit_look_pitch
		else:
			tgt_yaw = wrapf(cam_yaw, -PI, PI)
			tgt_pitch = clampf(cam_pitch * 0.95, -0.42, 0.55)
	var head_y_lim := deg_to_rad(38.0)
	var waist_y_lim := deg_to_rad(18.0)
	var want_waist_y := clampf(tgt_yaw * 0.34 + _turn_yaw_inertia, -waist_y_lim, waist_y_lim)
	var want_head_y := clampf(tgt_yaw - want_waist_y, -head_y_lim, head_y_lim)
	# Automatic dramatic waist lean-back when looking steeply UP (+pitch) & forward stoop when looking steeply DOWN (-pitch)!
	var steep_lean := 0.0
	if tgt_pitch > deg_to_rad(10.0):
		steep_lean = clampf((tgt_pitch - deg_to_rad(10.0)) * 0.65, 0.0, deg_to_rad(16.0))
	elif tgt_pitch < deg_to_rad(-8.0):
		steep_lean = clampf((tgt_pitch + deg_to_rad(8.0)) * 0.72, deg_to_rad(-18.0), 0.0)
	var want_waist_p := clampf(tgt_pitch * 0.26 + steep_lean - _move_pitch_inertia, deg_to_rad(-18.0), deg_to_rad(16.0))
	var want_head_p := clampf(tgt_pitch - want_waist_p * 0.65, deg_to_rad(-16.0), deg_to_rad(24.0))

	_proc_waist_yaw = lerpf(_proc_waist_yaw, want_waist_y, clampf(delta * 4.5, 0.0, 1.0))
	_proc_waist_pitch = lerpf(_proc_waist_pitch, want_waist_p, clampf(delta * 4.5, 0.0, 1.0))
	_proc_head_yaw = lerpf(_proc_head_yaw, want_head_y, clampf(delta * 8.5, 0.0, 1.0))
	_proc_head_pitch = lerpf(_proc_head_pitch, want_head_p, clampf(delta * 8.5, 0.0, 1.0))

	# Zero-drift additive 3-axis 12,600-ton mass-lag pose rotation on vertical bones (glTF +Y up, +X left -> +Y yaw = LEFT, -X pitch = LOOK UP, +Z roll = BANK!)
	var tot_waist_p := clampf(_proc_waist_pitch + deg_to_rad(_step_body_pitch), deg_to_rad(-20.0), deg_to_rad(18.0))
	var tot_waist_r := clampf(_move_roll_inertia + deg_to_rad(_step_body_roll), deg_to_rad(-7.5), deg_to_rad(7.5))
	_apply_bone_look_delta(_b_waist, Quaternion(Vector3.UP, _proc_waist_yaw) * Quaternion(Vector3.RIGHT, -tot_waist_p) * Quaternion(Vector3.FORWARD, tot_waist_r), "waist")
	_apply_bone_look_delta(_b_neck, Quaternion(Vector3.UP, _proc_head_yaw * 0.28) * Quaternion(Vector3.RIGHT, -_proc_head_pitch * 0.34), "neck")
	_apply_bone_look_delta(_b_head, Quaternion(Vector3.UP, _proc_head_yaw * 0.72) * Quaternion(Vector3.RIGHT, -_proc_head_pitch * 0.66), "head")


func _compute_volcanic_beam_len(start_p: Vector3 = Vector3.ZERO, fwd: Vector3 = Vector3.ZERO) -> float:
	if start_p == Vector3.ZERO:
		start_p = global_position + Vector3(0.0, 63.5, 0.0)
	if fwd == Vector3.ZERO:
		fwd = -global_transform.basis.z
	var best := 620.0
	if _time - _grp_cache_t >= 1.0 or _grp_dummies_cache.is_empty():
		_grp_cache_t = _time
		_grp_dummies_cache = get_tree().get_nodes_in_group("training_dummies")
	for node in _grp_dummies_cache:
		if not is_instance_valid(node) or not (node is TrainingDummy) or (node as TrainingDummy).is_ko or not (node as TrainingDummy).entity_enabled:
			continue
		var d := node as TrainingDummy
		var tgt := d.global_position + Vector3(0.0, 42.0 if d.preset == TrainingDummy.Preset.GIANT_MECHANOID else 1.0, 0.0)
		var rel := tgt - start_p
		var proj := rel.dot(fwd)
		if proj > 16.0 and proj < best:
			var perp := (rel - fwd * proj).length()
			if perp < 42.0:
				best = maxf(18.0, proj - 14.0)
	return best


func _apply_beam_damage(start_p: Vector3, fwd: Vector3, dmg: float, radius: float, atk_name: String) -> void:
	_refresh_combat_target_groups()
	for grp_arr in [_grp_dummies_cache, _grp_enemies_cache]:
		for node in grp_arr:
			if not (node is Node3D) or node.get("is_ko") == true or node.get("entity_enabled") == false:
				continue
			var is_giant := (node is TrainingDummy and (node as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
			var tgt := (node as Node3D).global_position + Vector3(0.0, 38.0 if is_giant else 1.2, 0.0)
			var rel := tgt - start_p
			var proj := rel.dot(fwd)
			if proj > 5.0 and proj < 390.0:
				var perp := (rel - fwd * proj).length()
				if perp < (radius if is_giant else maxf(radius * 0.45, 8.0)):
					if node.has_method("apply_hit") and node.apply_hit(dmg, tgt, fwd, atk_name) and sfx != null:
						sfx.play_sfx("explosion", -5.5, 0.06, 0.90)


func get_active_camera() -> Camera3D:
	if not is_first_person or bridge == null:
		return _cam_3p
	if cockpit_cam_mode == CockpitCam.HELM_EYE:
		return bridge.cam_1p_helm
	if cockpit_cam_mode == CockpitCam.COMMAND_EP44:
		return bridge.cam_1p_cmd
	return bridge.cam_toei_front


func get_skill_bar_status() -> Dictionary:
	if form == Form.HQ:
		return {
			"accent": Color(0.24, 0.88, 1.0),
			"lmb": "PHÁO PHÒNG THỦ HQ",
			"q_name": "KHIÊN AEGIS",
			"q_cd": _q_cd, "q_active": _aegis_timer > 0.0, "q_active_t": _aegis_timer,
			"shift_name": "HỒI GIÁP TỰ ĐỘNG", "shift_active": true,
			"r_name": "TỔNG ĐỘNG VIÊN S.P.D.", "r_ready": volcanic_charge >= 40.0,
		}
	elif form == Form.CRAWLER:
		return {
			"accent": Color(0.22, 1.0, 0.56),
			"lmb": "PHÁO LỤC BẢO 4×4",
			"q_name": "8 TÊN LỬA DẪN ĐƯỜNG",
			"q_cd": _q_cd, "q_active": false,
			"shift_name": "TURBO RAM 165km/h", "shift_active": _turbo_active,
			"r_name": "EMERALD 16 NÒNG", "r_ready": volcanic_charge >= 40.0,
		}
	return {
		"accent": Color(1.0, 0.78, 0.22),
		"lmb": "COMBO 5 / PHÁO TAY",
		"q_name": "10 TÊN LỬA NGÓN TAY",
		"q_cd": _q_cd, "q_active": false,
		"f_cd": maxf(_knee_laser_timer, _knee_cd),
		"u_cd": maxf(_shoulder_laser_timer, _shoulder_cd),
		"t_cd": maxf(_eye_laser_timer, _eye_cd),
		"catch_rope_cd": _catch_rope_cd,
		"bash_cd": _bash_cd,
		"full_ready": volcanic_charge >= 80.0,
		"shift_name": "CHẮN GIÁP ANUBICIUM", "shift_active": _guard_active,
		"r_name": "VOLCANIC BUSTER", "r_ready": volcanic_charge >= 40.0,
	}


func get_hud_status() -> Dictionary:
	var spec: Dictionary = FORM_SPECS[form]
	return {
		"form": form,
		"form_name": spec["name"],
		"form_short": spec["short"],
		"hp": hp,
		"max_hp": max_hp,
		"poise": poise,
		"max_poise": max_poise,
		"kd_immunity_t": _knockdown_immunity_timer,
		"counter_buff_t": _counter_buff_timer,
		"super_armor": _has_super_armor(),
		"bridge_shake_lbl": bridge.get_bridge_shake_label() if bridge != null else "PHIM",
		"volcanic_charge": volcanic_charge,
		"speed_kmh": _qa_speed_kmh_override if _qa_speed_kmh_override >= 0.0 else speed_kmh,
		"is_first_person": is_first_person,
		"freelook_active": is_freelook_held(),
		"cockpit_cam": "MẮT LÁI (HELM)" if cockpit_cam_mode == CockpitCam.HELM_EYE else ("GHẾ CHỈ HUY (EP44)" if cockpit_cam_mode == CockpitCam.COMMAND_EP44 else "GÓC PHIM TOEI (EP44)"),
		"cockpit_cam_mode": cockpit_cam_mode,
		"alert_active": alert_active,
		"cockpit_red_light": is_cockpit_red_light_on(),
		"volcanic_firing": _volcanic_firing or _barrage_shots_left > 0,
		"pilot_clip": String(_cur_robo_anim) if (form == Form.ROBO and _cur_robo_anim != &"") else (bridge.pilot_cur_clip if bridge != null else "-"),
		"auto_turret": auto_turret_enabled,
		"ai_active": ai_wingman_enabled,
		"ai_mode_label": _ai_mode_label,
		"unmanned_ai_enabled": unmanned_ai_enabled,
		"in_cutin": (transform_director != null and (bool(transform_director.active) or bool(transform_director._qa_freeze_beat0))),
		"skills": get_skill_bar_status(),
	}


# ================= AUTONOMOUS 88.5M DEKABASE ROBO CO-OP AI BRAIN =================

const _AI_PATROL_ROUTE: Array[Vector3] = [
	Vector3(0.0, 0.0, -140.0),
	Vector3(0.0, 0.0, -280.0),
	Vector3(90.0, 0.0, -280.0),
	Vector3(90.0, 0.0, -140.0),
]

func _ai_find_target() -> Node3D:
	var b := _find_primary_boss()
	if b != null and is_instance_valid(b) and b.entity_enabled and not b.is_ko:
		return b
	return null


func _step_dekabase_ai(delta: float, move_locked: bool) -> Vector4:
	## Utility-scored 16-skill frontline tank AI for 88.5m DekaBase Robo:
	## - Returns Vector4(throttle, turn, strafe, sprint_01)
	## - Synergizes with 45m DekaRanger Robo (reacts to Gyro Wapper bind, protects low-HP ally, holds front tank lane!)
	if _ai_guard_t > 0.0:
		_ai_guard_t = maxf(0.0, _ai_guard_t - delta)
	if _ai_chain_t > 0.0:
		_ai_chain_t = maxf(0.0, _ai_chain_t - delta)
	if _ai_spacing_t > 0.0:
		_ai_spacing_t -= delta
	var _prev_label := _ai_mode_label
	var _hold_label := _ai_label_hold_t > 0.0
	if _ai_label_hold_t > 0.0:
		_ai_label_hold_t = maxf(0.0, _ai_label_hold_t - delta)
	_ai_think_t -= delta

	var tgt := _ai_find_target()
	# --- Peaceful Megalo patrol when no giant boss is active ---
	if tgt == null:
		if not _hold_label:
			_ai_mode_label = "TUẦN TRA PHÁO ĐÀI"
		if move_locked or _combat_anim_timer > 0.0 or _ai_guard_t > 0.0:
			return Vector4.ZERO
		var wp: Vector3 = _AI_PATROL_ROUTE[_ai_patrol_wp_idx % _AI_PATROL_ROUTE.size()]
		var to_wp := Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
		if to_wp.length() < 34.0:
			_ai_patrol_wp_idx = (_ai_patrol_wp_idx + 1) % _AI_PATROL_ROUTE.size()
			wp = _AI_PATROL_ROUTE[_ai_patrol_wp_idx]
			to_wp = Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
		var want_yaw_p := atan2(-to_wp.x, -to_wp.z)
		var dyaw_p := wrapf(want_yaw_p - rotation.y, -PI, PI)
		var turn_p := clampf(dyaw_p * 2.2, -1.0, 1.0)
		var thr_p := 0.72 if absf(dyaw_p) < 0.85 else 0.25
		return Vector4(thr_p, turn_p, 0.0, 0.0)

	# --- Tactical combat intercept & co-op tanking ---
	var to_t := tgt.global_position - global_position
	to_t.y = 0.0
	var dist := to_t.length()
	if dist < 1.0:
		return Vector4.ZERO
	var dir_to_tgt := to_t / dist
	var want_yaw := atan2(-dir_to_tgt.x, -dir_to_tgt.z)
	var dyaw := wrapf(want_yaw - rotation.y, -PI, PI)
	var turn_cmd := clampf(dyaw * 2.6, -1.0, 1.0)
	var facing := absf(dyaw)

	if not _hold_label:
		_ai_mode_label = "TANK TUYẾN ĐẦU!"
	if move_locked or _stagger_timer > 0.30 or _knockdown_timer > 0.0:
		return Vector4(0.0, turn_cmd * 0.4, 0.0, 0.0)

	# Read Boss state
	var bstate := -1
	var bprog := 0.0
	var t_hp_ratio := 1.0
	var boss_tgt_me := true
	var tgt_bs = tgt.get("boss_state")
	if tgt_bs != null:
		bstate = int(tgt_bs)
		var st_t = tgt.get("_state_timer")
		var st_d = tgt.get("_state_dur")
		if st_t != null and st_d != null and float(st_d) > 0.01:
			bprog = clampf(float(st_t) / float(st_d), 0.0, 1.0)
	var bt_hp = tgt.get("hp")
	var bt_mhp = tgt.get("max_hp")
	if bt_hp != null and bt_mhp != null and float(bt_mhp) > 0.0:
		t_hp_ratio = clampf(float(bt_hp) / float(bt_mhp), 0.0, 1.0)
	var boss_cur_tgt = tgt.get("target_mecha")
	if boss_cur_tgt != null:
		boss_tgt_me = (boss_cur_tgt == self)

	# Read Ally (45m DekaRanger Robo) synergy state!
	var ally_active := false
	var ally_bound := false
	var ally_low_hp := false
	var ally_sep := 999.0
	var ally_away_strafe := 0.0
	if is_instance_valid(ai_ally_robo) and ai_ally_robo.get("combined_active") == true:
		ally_active = true
		var wt = ai_ally_robo.get("_wapper_active_t")
		ally_bound = (wt != null and float(wt) > 0.2)
		var ahp = ai_ally_robo.get("hp")
		var amhp = ai_ally_robo.get("max_hp")
		if ahp != null and amhp != null and float(amhp) > 0.0:
			ally_low_hp = (float(ahp) / float(amhp)) < 0.42
		var to_a := ai_ally_robo.global_position - global_position
		to_a.y = 0.0
		ally_sep = to_a.length()
		if ally_sep < 46.0:
			var right_dir := global_transform.basis.x
			ally_away_strafe = -signf(right_dir.dot(to_a)) if absf(right_dir.dot(to_a)) > 0.2 else 1.0

	var is_attack_state := (bstate == 3 or bstate == 4 or bstate == 5)
	var threat_range := 250.0 if bstate == 3 else (225.0 if bstate == 4 else 142.0)
	var active_end := 0.79 if bstate == 3 else (0.46 if bstate == 4 else 0.42)
	var is_threat := is_attack_state and boss_tgt_me and bprog < active_end and dist < threat_range
	var is_punish := bstate == 6 or bstate == 1 or ally_bound or (is_attack_state and bprog >= active_end + 0.04)
	var is_staggered := bstate == 6 or ally_bound
	var hp_ratio := hp / maxf(1.0, max_hp)
	var poise_ratio := poise / maxf(1.0, max_poise)

	# --- Active defensive dodge/strafe ---
	if _ai_dodge_t > 0.0:
		_ai_dodge_t -= delta
		_ai_mode_label = "AI: ĐẢO SƯỜN NÉ!"
		_ai_label_hold_t = 0.25
		return Vector4(-0.25 if dist < 85.0 else 0.0, turn_cmd, _ai_strafe_dir, 0.0)

	# --- Reactive Anubicium Guard / Shield Bash / Siege Brace (human-like jitter!) ---
	if is_threat and not _is_airborne and _combat_anim_timer <= 0.15:
		if _ai_seen_threat_state != bstate:
			_ai_seen_threat_state = bstate
			_ai_react_t = randf_range(0.10, 0.34)
			_ai_react_missed = randf() < 0.14
		if _ai_react_t > 0.0:
			_ai_react_t -= delta
		elif not _ai_react_missed:
			_ai_react_missed = true
			if _bash_cd <= 0.05 and dist < 96.0 and bstate == 5 and randf() < 0.55:
				_ai_dkb_execute_skill("bash")
				return Vector4(0.0, turn_cmd, 0.0, 0.0)
			elif _brace_cd <= 0.05 and poise_ratio < 0.45 and bstate == 3:
				_ai_dkb_execute_skill("brace")
				return Vector4(0.0, turn_cmd, 0.0, 0.0)
			elif bstate == 4 and dist > 95.0 and randf() < 0.50:
				_ai_dodge_t = randf_range(0.55, 0.85)
				_ai_strafe_dir = -_ai_strafe_dir if randf() < 0.5 else _ai_strafe_dir
				return Vector4(0.0, turn_cmd, _ai_strafe_dir, 0.0)
			else:
				_ai_guard_t = randf_range(0.68, 1.12) if bstate == 3 else randf_range(0.52, 0.88)
				_ai_guard_fresh = true
				_ai_think_t = 0.38
				_ai_mode_label = "AI: CHẮN GIÁP ANUBICIUM"
				_ai_label_hold_t = 0.65
				return Vector4(0.0, turn_cmd, 0.0, 0.0)
	elif not is_attack_state:
		_ai_seen_threat_state = -1

	if _ai_guard_t > 0.0:
		return Vector4(0.0, turn_cmd, 0.0, 0.0)

	# --- Utility-scored 16-skill selection ---
	var can_chain := (_ai_chain_t > 0.0 and _combat_anim_timer > 0.0 and _combat_anim_timer <= 0.24)
	var want_decide := _ai_think_t <= 0.0 or can_chain or (is_punish and _ai_think_t < 0.45)
	if want_decide and not _is_airborne and (_combat_anim_timer <= 0.0 or can_chain) and facing < 0.92:
		var best := ""
		var best_s := 0.0
		var need_peel := ally_active and (ally_low_hp or not boss_tgt_me)
		var cands := {
			"primary": _ai_dkb_score_skill("primary", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _cannon_cd <= 0.05 else 0.0,
			"double_hammer": _ai_dkb_score_skill("double_hammer", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _hammer_cd <= 0.05 else 0.0,
			"kick": _ai_dkb_score_skill("kick", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _kick_cd <= 0.05 else 0.0,
			"bash": _ai_dkb_score_skill("bash", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _bash_cd <= 0.05 else 0.0,
			"headbutt": _ai_dkb_score_skill("headbutt", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _headbutt_cd <= 0.05 else 0.0,
			"stomp": _ai_dkb_score_skill("stomp", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _stomp_cd <= 0.05 else 0.0,
			"shoulder": _ai_dkb_score_skill("shoulder", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if (_shoulder_cd <= 0.05 and _shoulder_laser_timer <= 0.0) else 0.0,
			"knee": _ai_dkb_score_skill("knee", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if (_knee_cd <= 0.05 and _knee_laser_timer <= 0.0) else 0.0,
			"eye": _ai_dkb_score_skill("eye", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if (_eye_cd <= 0.05 and _eye_laser_timer <= 0.0) else 0.0,
			"missiles": _ai_dkb_score_skill("missiles", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _q_cd <= 0.05 else 0.0,
			"catch_rope": _ai_dkb_score_skill("catch_rope", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _catch_rope_cd <= 0.05 else 0.0,
			"power_roar": _ai_dkb_score_skill("power_roar", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _roar_cd <= 0.05 else 0.0,
			"brace": _ai_dkb_score_skill("brace", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if _brace_cd <= 0.05 else 0.0,
			"jump": _ai_dkb_score_skill("jump", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if (_jump_cd <= 0.05 and _combat_anim_timer <= 0.0) else 0.0,
			"volcanic": _ai_dkb_score_skill("volcanic", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if (volcanic_charge >= 40.0 and _combat_anim_timer <= 0.15) else 0.0,
			"full_burst": _ai_dkb_score_skill("full_burst", dist, facing, is_punish, is_staggered, is_threat, t_hp_ratio, hp_ratio, poise_ratio, need_peel) if (volcanic_charge >= 80.0 and _combat_anim_timer <= 0.15) else 0.0,
		}
		for k in cands.keys():
			var sc: float = cands[k]
			if sc <= 0.0:
				continue
			if can_chain:
				if _ai_last_skill == "primary" and (k == "kick" or k == "double_hammer" or k == "shoulder"):
					sc += 0.85
				elif _ai_last_skill == "catch_rope" and (k == "volcanic" or k == "full_burst" or k == "shoulder" or k == "double_hammer"):
					sc += 1.35
				elif _ai_last_skill == "stomp" and (k == "double_hammer" or k == "kick" or k == "eye"):
					sc += 0.90
				elif _ai_last_skill == "power_roar" and (k == "volcanic" or k == "full_burst" or k == "shoulder"):
					sc += 1.10
			var reps := _ai_recent_skills.count(k)
			if k != "primary":
				sc -= 0.58 * reps
			elif reps >= 3:
				sc -= 0.45
			sc += randf_range(0.0, 0.35)
			if sc > best_s:
				best_s = sc
				best = k
		if best != "" and best_s > 0.65:
			_ai_think_t = randf_range(0.45, 0.85) if not is_punish else randf_range(0.22, 0.42)
			_ai_dkb_execute_skill(best)
			if best == "jump":
				return Vector4(1.0, turn_cmd, 0.0, 1.0)
			return Vector4(0.0, turn_cmd * 0.5, 0.0, 0.0)
		elif _ai_think_t <= 0.0:
			_ai_think_t = randf_range(0.28, 0.52)

	if _combat_anim_timer > 0.0:
		if _ai_last_skill != "":
			_ai_mode_label = _prev_label
		return Vector4(0.0, turn_cmd * 0.35, 0.0, 0.0)

	# --- Spacing state machine (Frontline Anchor + Ally Separation!) ---
	if _ai_spacing_t <= 0.0:
		_ai_spacing_t = randf_range(1.4, 2.8)
		if randf() < 0.35:
			_ai_strafe_dir = -_ai_strafe_dir
		if dist > 155.0:
			_ai_spacing = "approach"
		elif dist > 90.0:
			_ai_spacing = "artillery" if randf() < 0.52 else "approach"
		else:
			_ai_spacing = "brawl"

	var strafe_out := ally_away_strafe if ally_sep < 46.0 else 0.0
	match _ai_spacing:
		"artillery":
			if not _hold_label:
				_ai_mode_label = "AI: PHÁO KÍCH TẦM TRUNG"
			var thr_a := 0.55 if dist > 125.0 else (-0.25 if dist < 88.0 else 0.0)
			if strafe_out == 0.0:
				strafe_out = _ai_strafe_dir * 0.55
			return Vector4(thr_a, turn_cmd, strafe_out, 0.0)
		"brawl":
			if not _hold_label:
				_ai_mode_label = "AI: ÁP SÁT CẬN CHIẾN"
			var thr_b := 0.65 if dist > 72.0 else (-0.25 if dist < 50.0 else 0.0)
			if strafe_out == 0.0:
				strafe_out = _ai_strafe_dir * 0.45
			return Vector4(thr_b, turn_cmd, strafe_out, 0.0)
		_:
			if not _hold_label:
				_ai_mode_label = "AI: TIẾN CÔNG" + (" (PHỐI HỢP!)" if ally_bound else "")
			var spr := 1.0 if dist > 185.0 and facing < 0.45 else 0.0
			return Vector4(1.0, turn_cmd, strafe_out, spr)


func _ai_dkb_score_skill(k: String, dist: float, facing: float, punish: bool, staggered: bool, threat: bool, t_hp: float, my_hp: float, my_poise: float, need_peel: bool) -> float:
	var s := 0.0
	match k:
		"primary":
			s = (1.05 if dist < 95.0 else 0.85) + (0.45 if punish else 0.0)
		"double_hammer":
			if dist > 98.0: return 0.0
			s = 1.15 + (0.95 if punish else 0.0) + (0.45 if staggered else 0.0)
		"kick":
			if dist > 96.0: return 0.0
			s = 0.98 + (0.55 if punish else 0.0)
		"bash":
			if dist > 96.0: return 0.0
			s = 0.88 + (0.85 if threat else 0.0) + (0.55 if need_peel else 0.0)
		"headbutt":
			if dist > 92.0: return 0.0
			s = 0.92 + (0.50 if punish else 0.0)
		"stomp":
			if dist > 125.0: return 0.0
			s = 0.85 + (0.75 if need_peel else 0.0) + (0.45 if dist < 85.0 else 0.0)
		"shoulder":
			if dist < 50.0 or dist > 380.0: return 0.0
			s = 1.08 + (0.55 if dist > 100.0 else 0.0) + (0.50 if punish else 0.0)
		"knee":
			if dist < 55.0 or dist > 380.0: return 0.0
			s = 1.02 + (0.45 if dist > 110.0 else 0.0) + (0.45 if punish else 0.0)
		"eye":
			if dist < 55.0 or dist > 420.0: return 0.0
			s = 0.95 + (0.50 if dist > 130.0 else 0.0)
		"missiles":
			if dist < 65.0 or dist > 360.0: return 0.0
			s = 0.96 + (0.60 if dist > 120.0 else 0.0) + (0.35 if need_peel else 0.0)
		"catch_rope":
			if dist < 45.0 or dist > 185.0 or staggered: return 0.0
			s = 1.12 + (0.80 if need_peel else 0.0) + (0.45 if threat else 0.0) + (0.35 if volcanic_charge >= 40.0 else 0.0)
		"power_roar":
			if volcanic_charge > 85.0 and my_poise > 0.7: return 0.0
			s = 0.55 + (1.05 if my_poise < 0.45 else 0.0) + (0.85 if volcanic_charge < 35.0 else 0.0) + (0.45 if my_hp < 0.5 else 0.0)
		"brace":
			if my_poise > 0.55 and not threat: return 0.0
			s = 0.45 + (1.10 if my_poise < 0.40 else 0.0) + (0.45 if threat else 0.0)
		"jump":
			if dist < 110.0 or dist > 235.0 or facing > 0.52: return 0.0
			s = 1.05 + (0.65 if punish else 0.0) - (0.80 if threat else 0.0)
		"volcanic":
			if dist > 420.0 or facing > 0.55: return 0.0
			if staggered or t_hp < 0.35:
				s = 2.35
			elif punish and volcanic_charge >= 65.0:
				s = 1.55
			elif volcanic_charge >= 90.0:
				s = 1.25
			else:
				return 0.0
		"full_burst":
			if dist > 420.0 or facing > 0.55: return 0.0
			if staggered or t_hp < 0.40:
				s = 2.65
			elif punish or need_peel:
				s = 1.85
			else:
				return 0.0
	if facing > 0.5 and k != "power_roar" and k != "brace" and k != "stomp":
		s -= facing * 0.65
	return s


func _ai_dkb_use_skill(k: String) -> void:
	_ai_last_skill = k
	_ai_label_hold_t = 1.05
	_ai_recent_skills.append(k)
	while _ai_recent_skills.size() > 6:
		_ai_recent_skills.pop_front()
	_ai_mode_label = "AI SKILL: " + {
		"primary": "COMBO/PHÁO NGÓN TAY", "double_hammer": "DOUBLE HAMMER", "kick": "ĐÁ PHÁ GIÁP",
		"bash": "SHIELD BASH", "headbutt": "HEADBUTT RAM", "stomp": "SEISMIC STOMP",
		"shoulder": "SHOULDER CANNON", "knee": "KNEE LASER", "eye": "VISOR LASER",
		"missiles": "10× FINGER MISSILES", "catch_rope": "S.P.D. CATCH-ROPE",
		"power_roar": "POWER ROAR", "brace": "SIEGE BRACE", "jump": "LEAP SLAM",
		"volcanic": "VOLCANIC BUSTER!!", "full_burst": "FULL BURST EP.50!!"}.get(k, k)


func _ai_dkb_execute_skill(k: String) -> void:
	_ai_chain_t = 0.0
	match k:
		"primary":
			trigger_primary_fire()
			_ai_dkb_use_skill(k)
			_ai_chain_t = 1.3
		"double_hammer":
			trigger_robo_double_hammer()
			_ai_dkb_use_skill(k)
			_ai_chain_t = 1.5
		"kick":
			trigger_robo_low_sweep_kick()
			_ai_dkb_use_skill(k)
			_ai_chain_t = 1.4
		"bash":
			trigger_robo_shield_bash()
			_ai_dkb_use_skill(k)
			_ai_chain_t = 1.3
		"headbutt":
			trigger_robo_head_butt_ram()
			_ai_dkb_use_skill(k)
			_ai_chain_t = 1.3
		"stomp":
			trigger_robo_heavy_stomp_quake()
			_ai_dkb_use_skill(k)
			_ai_chain_t = 1.5
		"shoulder":
			trigger_robo_shoulder_cannon()
			_ai_dkb_use_skill(k)
		"knee":
			trigger_robo_knee_laser()
			_ai_dkb_use_skill(k)
		"eye":
			trigger_robo_eye_laser()
			_ai_dkb_use_skill(k)
		"missiles":
			trigger_form_special_q()
			_ai_dkb_use_skill(k)
		"catch_rope":
			trigger_robo_catch_rope()
			_ai_dkb_use_skill(k)
			_ai_chain_t = 1.9
		"power_roar":
			trigger_robo_power_roar()
			_ai_dkb_use_skill(k)
			_ai_chain_t = 1.8
		"brace":
			trigger_robo_knee_drop_brace()
			_ai_dkb_use_skill(k)
		"jump":
			if trigger_mecha_space_action():
				_ai_dkb_use_skill(k)
		"volcanic":
			trigger_volcanic_buster()
			_ai_dkb_use_skill(k)
		"full_burst":
			trigger_robo_full_burst_allout(true, false)
			_ai_dkb_use_skill(k)
