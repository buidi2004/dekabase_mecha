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
const TRANSFORM_DIR_SCRIPT := preload("res://scripts/gameplay/dekabase_transform_director.gd")

enum Form { HQ, CRAWLER, ROBO }
enum CockpitCam { HELM_EYE, COMMAND_EP44 }

const FORM_SPECS := [
	{"name": "DEKABASE HQ (CĂN CỨ S.P.D.)", "short": "HQ 68m", "max_kmh": 0.0, "bridge_y": 48.0, "bridge_z": 0.0, "cam_dist": 132.0, "cam_ty": 34.0},
	{"name": "DEKABASE CRAWLER (PHÁO ĐÀI)", "short": "CRAWLER 120km/h", "max_kmh": 120.0, "bridge_y": 39.5, "bridge_z": -15.0, "cam_dist": 126.0, "cam_ty": 22.0},
	{"name": "DEKABASE ROBO (ROBOT 88.5M)", "short": "ROBO 88.5m", "max_kmh": 80.0, "bridge_y": 75.5, "bridge_z": -15.0, "cam_dist": 150.0, "cam_ty": 44.0},
]

var is_piloted := false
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
var _volcanic_power_scale := 1.0

# Active states
var _aegis_timer := 0.0          # HQ [Q] Aegis Dome Shield (6.0s)
var _guard_active := false       # Robo [Shift] Anubicium Guard
var _guard_press_time := -10.0   # For 0.45s Perfect Guard window!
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

# 12,600-ton Heavy Tokusatsu Physics & Monster Impact Reaction States!
var _knockback_vel := Vector3.ZERO
var _skid_spark_cd := 0.0
var _hit_stop_timer := 0.0
var _crouch_active := false
var _stagger_timer := 0.0
var _stagger_combo := 0
var _knockdown_timer := 0.0
var _knockdown_elapsed := 0.0
var _knockdown_slam_done := false
var _move_pitch_inertia := 0.0
var _turn_yaw_inertia := 0.0
var _prev_fwd_speed := 0.0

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
var _env_mesh_scuff: PlaneMesh
var _env_puffs: Array[Dictionary] = []
var _env_debris: Array[Dictionary] = []
var _env_scuffs: Array[Dictionary] = []
var _puff_free: Array[MeshInstance3D] = []
var _debris_free: Array[MeshInstance3D] = []
var _scuff_pool: Array[MeshInstance3D] = []
var _scuff_mats: Array[ShaderMaterial] = []
var _scuff_pool_idx := 0
var _shock_pool: Array[MeshInstance3D] = []
var _shock_mats: Array[ShaderMaterial] = []
var _shock_active: Array[Dictionary] = []
var _shock_pool_idx := 0

var cam_yaw := 0.0
var cam_pitch := -0.06
var cam_3p_dist := 148.0
var _cockpit_look_yaw := 0.0
var _cockpit_look_pitch := 0.0
var shake_strength := 0.0

var _exterior_root: Node3D
var _hq_group: Node3D
var _hq_node: Node3D
var _hq_mid_nose_mesh: Node3D
var _hq_dog_head_mesh: Node3D
var _crawler_group: Node3D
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

var _mat_bolt_cyan: Material
var _mat_bolt_emerald: Material
var _mat_bolt_gold: Material
var _mat_missile_red: StandardMaterial3D
var _mat_missile_plume: ShaderMaterial
var _mesh_bolt_sph: SphereMesh
var _mesh_emerald_beam: CylinderMesh
var _mesh_missile_cap: CapsuleMesh
var _mesh_pressure_disc: PlaneMesh
var _mesh_mach_cone: CylinderMesh
var _sh_pressure_disc: Shader
var _sh_mach_cone: Shader
var _active_missiles: Array[Dictionary] = []

var _cam_3p_pivot: Node3D
var _cam_3p_arm: SpringArm3D
var _cam_3p: Camera3D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(34.0, 50.0, 34.0)
	col.shape = bs
	col.position = Vector3(0.0, 25.0, 0.0)
	add_child(col)

	_init_shared_vfx_resources()
	_build_exterior_forms()
	_build_combat_vfx()
	_build_recall_beacon()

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
	set_form(Form.HQ, true)
	set_piloted(false)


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
	_mesh_pressure_disc = PlaneMesh.new(); _mesh_pressure_disc.size = Vector2(22.0, 22.0)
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
		var a_f := lerpf(0.84, 0.02, frac_f)
		var md := ShaderMaterial.new(); md.shader = SH_DUST_CLOUD
		md.set_shader_parameter("noise_lut", _nlut)
		md.set_shader_parameter("top_color", Color(0.96, 0.91, 0.79, a_f))
		md.set_shader_parameter("shadow_color", Color(0.36, 0.33, 0.29, a_f))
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

	_env_mesh_puff = SphereMesh.new(); _env_mesh_puff.radius = 3.2; _env_mesh_puff.height = 6.4; _env_mesh_puff.radial_segments = 24; _env_mesh_puff.rings = 16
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
	_env_mesh_scuff = PlaneMesh.new(); _env_mesh_scuff.size = Vector2(20.0, 20.0)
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
		# Pass 8/18: Collapse non-cutaway HQ surfaces into 1 SHADOWS_ONLY draw + cutaway upper roof into 2 1-draw proxies (-36 outdoor shadow draws, 100% identical cutaway!)
		GlbLoaderUtil.build_merged_shadow_proxy(_hq_node, ["AR_DekaBase_HQ_MidNoseAtrium_LOD0", "AR_DekaBase_HQ_DogHeadRoof_LOD0"])
		if _hq_mid_nose_mesh != null:
			GlbLoaderUtil.build_merged_shadow_proxy(_hq_mid_nose_mesh)
		if _hq_dog_head_mesh != null:
			GlbLoaderUtil.build_merged_shadow_proxy(_hq_dog_head_mesh)
		GlbLoaderUtil.merge_static_meshes_by_material(_hq_node, PackedStringArray(["AR_DekaBase_HQ_MidNoseAtrium_LOD0", "AR_DekaBase_HQ_DogHeadRoof_LOD0"]))
		# Pass 10 Lossless HQ Solid-Hull Occluder: 3 strictly inset opaque boxes inside Left Leg, Right Leg & Rear Core (clear of canyon, F1 doors & F4 glass!)
		var occ_v := PackedVector3Array()
		var occ_i := PackedInt32Array()
		for bspec in [
			[Vector3(-18.2, 12.0, 0.5), Vector3(10.0, 19.5, 20.0)],
			[Vector3( 18.2, 12.0, 0.5), Vector3(10.0, 19.5, 20.0)],
			[Vector3(  0.0, 34.0, 8.0), Vector3(20.0, 10.5, 11.0)],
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

	# 5-Floor Walkable HQ Interior (skip embedded F5 cockpit since UniversalWalkableBridge renders it cleanly -> -14.5k tris & -7 textures!)
	hq_interior = HqWalkableInterior.new()
	hq_interior.skip_embedded_cockpit = true
	add_child(hq_interior)

	# 2. Form Crawler (Single crisp LOD0 — removes redundant LOD1 GLB VRAM duplicate!)
	_crawler_group = Node3D.new(); _crawler_group.name = "Form_Crawler_Group"
	_exterior_root.add_child(_crawler_group)
	var cr_lod0 := GlbLoaderUtil.load_glb_scene(GLB_CRAWLER, true)
	if cr_lod0 != null:
		cr_lod0.name = "Form_Crawler_LOD0"
		_crawler_group.add_child(cr_lod0)
		# Pass 18: 55 surfaces -> 1 SHADOWS_ONLY draw call per sun split (-108 shadow draws!)
		GlbLoaderUtil.build_merged_shadow_proxy(cr_lod0)
		GlbLoaderUtil.merge_static_meshes_by_material(cr_lod0)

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
		# Pass 18: 146 surfaces across 23 meshes -> 1 skinned SHADOWS_ONLY draw call per sun split (-290 shadow draws, 100% identical Robo LOD0!)
		GlbLoaderUtil.build_merged_shadow_proxy(rb_lod0, ["SM_Robo_Volcanic_Core_LOD0"])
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


func _play_robo_anim(prefix: String, blend: float = 0.22, speed: float = 1.0, force_restart: bool = false) -> void:
	if _robo_anim == null:
		return
	var can_anim := (_robo_group == null or _robo_group.visible) and (_exterior_root == null or _exterior_root.visible)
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
	if _robo_anim_lod1 != null:
		var an1: StringName = _robo_anim_lod1_cache.get(prefix, &"")
		if an1 == &"":
			an1 = GlbLoaderUtil.resolve_anim_name(_robo_anim_lod1, prefix)
			if an1 != &"":
				_robo_anim_lod1_cache[prefix] = an1
		if an1 != &"":
			_robo_anim_lod1.speed_scale = speed
			_robo_anim_lod1.play(an1, blend)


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

	# 1) Locomotion Cycles — Frame-Locked to GLB Contact Keyframes + 3D Dust, Debris, Scuffs & 6-DOF Cockpit Quake!
	if an.begins_with("AN_DekaBase_Walk_Back"):
		if _robo_loop_crossed(prev_t, t, 0.72):
			if sfx: sfx.play_mecha_sfx("mecha_step", -1.5, 0.03, 0.95)
			_trigger_footstep_physics(1.0, 0.85, false, -2.0)
		if _robo_loop_crossed(prev_t, t, 1.48):
			if sfx: sfx.play_mecha_sfx("mecha_step", -1.5, 0.03, 1.02)
			_trigger_footstep_physics(-1.0, 0.85, false, -2.0)
	elif an.begins_with("AN_DekaBase_Walk"):
		# GLB measured: R-foot plant @ 0.40s, L-foot plant @ 1.20s!
		if _robo_loop_crossed(prev_t, t, 0.40):
			if sfx: sfx.play_mecha_sfx("mecha_step", -1.5, 0.03, 0.96)
			_trigger_footstep_physics(1.0, 1.0, false, -4.0)
		if _robo_loop_crossed(prev_t, t, 1.20):
			if sfx: sfx.play_mecha_sfx("mecha_step", -1.5, 0.03, 1.03)
			_trigger_footstep_physics(-1.0, 1.0, false, -4.0)
	elif an.begins_with("AN_DekaBase_Sprint_Charge"):
		if _robo_loop_crossed(prev_t, t, 0.28):
			if sfx: sfx.play_mecha_sfx("mecha_step", -0.5, 0.03, 0.90)
			_trigger_footstep_physics(1.0, 1.48, true, -5.0)
		if _robo_loop_crossed(prev_t, t, 0.88):
			if sfx: sfx.play_mecha_sfx("mecha_step", -0.5, 0.03, 0.96)
			_trigger_footstep_physics(-1.0, 1.48, true, -5.0)
	elif an.begins_with("AN_DekaBase_Strafe_"):
		if _robo_loop_crossed(prev_t, t, 0.60):
			if sfx: sfx.play_mecha_sfx("mecha_step", -2.2, 0.03, 0.98)
			_trigger_footstep_physics(-1.0 if an.ends_with("_L") else 1.0, 0.78, false, -2.0)
		if _robo_loop_crossed(prev_t, t, 1.08):
			if sfx: sfx.play_mecha_sfx("mecha_step", -2.4, 0.03, 1.04)
			_trigger_footstep_physics(1.0 if an.ends_with("_L") else -1.0, 0.72, false, -2.0)
	elif an.begins_with("AN_DekaBase_Turn_"):
		# GLB measured: pivot hydraulic @ 0.12s, Pelvis minY @ 0.60s, lower leg plant @ 0.98s!
		if _robo_loop_crossed(prev_t, t, 0.12):
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -5.5, 0.05)
		if _robo_loop_crossed(prev_t, t, 0.60):
			if sfx: sfx.play_mecha_sfx("mecha_step", -3.2, 0.04, 0.98)
			_trigger_footstep_physics(-1.0, 0.68, false, 0.0)
		if _robo_loop_crossed(prev_t, t, 0.98):
			if sfx: sfx.play_mecha_sfx("mecha_step", -3.6, 0.04, 1.05)
			_trigger_footstep_physics(1.0, 0.62, false, 0.0)
	elif an.begins_with("AN_DekaBase_Look_Sweep"):
		if _robo_loop_crossed(prev_t, t, 1.00) or _robo_loop_crossed(prev_t, t, 2.15):
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -7.5, 0.04, 1.14)

	# 2) Combat & Physical Reaction One-Shot Cues — Exact GLB Bone Apex Synchronization!
	elif an.begins_with("AN_DekaBase_MegaPunch"):
		if _robo_cue_once("mega_punch_impact", t, 0.45):
			shake_strength = maxf(shake_strength, 0.68)
			if sfx: sfx.play_mecha_sfx("mecha_punch", 0.2, 0.03)
			if _pending_mega_punch:
				_pending_mega_punch = false
				var boss := _find_primary_boss()
				var hit_p := (boss.global_position + Vector3(0.0, 42.0, 0.0)) if (boss != null and global_position.distance_to(boss.global_position) < 92.0) else (global_position - global_transform.basis.z * 32.0 + Vector3(0.0, 46.0, 0.0))
				if boss != null and global_position.distance_to(boss.global_position) < 92.0:
					boss.apply_hit(420.0, hit_p, -global_transform.basis.z, "ANUBICIUM MEGA PUNCH!")
				_spawn_shockwave_ring(hit_p, Color(1.0, 0.86, 0.24))
	elif an.begins_with("AN_DekaBase_Double_Hammer"):
		if _robo_cue_once("double_hammer_slam", t, 0.72):
			shake_strength = maxf(shake_strength, 0.96)
			if sfx:
				sfx.play_mecha_sfx("mecha_punch", 0.5, 0.02, 0.85)
				sfx.play_mecha_sfx("explosion_giant", -1.5, 0.03)
			if _pending_double_hammer:
				_pending_double_hammer = false
				var impact_p := global_position - global_transform.basis.z * 26.0 + Vector3(0.0, 0.9, 0.0)
				_spawn_ground_shockwave(impact_p, Color(1.0, 0.78, 0.22), 3.4)
				_spawn_asphalt_scuff(impact_p, 1.55, false)
				_spawn_dust_debris_cluster(impact_p, 18, 16, true, 1.85)
				_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3(-16.0, 28.0, -4.0), -global_transform.basis.x, 8)
				_spawn_hydraulic_steam(global_position + global_transform.basis * Vector3( 16.0, 28.0, -4.0),  global_transform.basis.x, 8)
				var boss := _find_primary_boss()
				if boss != null and global_position.distance_to(boss.global_position) < 102.0:
					boss.apply_hit(640.0, boss.global_position + Vector3(0.0, 38.0, 0.0), -global_transform.basis.z, "ANUBICIUM DOUBLE HAMMER!!")
	elif an.begins_with("AN_DekaBase_KneeLaser"):
		if _robo_cue_once("knee_laser_fire", t, 0.22):
			shake_strength = maxf(shake_strength, 0.48)
			if sfx: sfx.play_mecha_sfx("mecha_knee_laser", -0.8, 0.02)
		if _robo_cue_once("knee_laser_vent", t, 1.26):
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -6.5, 0.04, 1.08)
	elif an.begins_with("AN_DekaBase_Shoulder_Cannon"):
		if _robo_cue_once("shoulder_cannon_fire", t, 0.08):
			shake_strength = maxf(shake_strength, 0.56)
			if sfx:
				sfx.play_mecha_sfx("mecha_cannon", -1.0, 0.03)
				sfx.play_mecha_sfx("mecha_knee_laser", -2.0, 0.02, 0.92)
		if _robo_cue_once("shoulder_cannon_vent", t, 1.32):
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -6.5, 0.04)
	elif an.begins_with("AN_DekaBase_FingerMissile"):
		if _robo_cue_once("finger_missile_launch", t, 0.28):
			shake_strength = maxf(shake_strength, 0.45)
			if sfx: sfx.play_mecha_sfx("mecha_missile", -1.0, 0.02)
			if _pending_finger_missile:
				_pending_finger_missile = false
				_launch_homing_salvo(10, 85.0, "FINGER MISSILE BARRAGE!", 64.0, 24.0)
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
			if _pending_uppercut:
				_pending_uppercut = false
				var up_p := global_position + global_transform.basis * Vector3(14.0, 1.1, -10.0)
				_spawn_ground_shockwave(up_p, Color(0.24, 0.94, 1.0), 4.6, 1.4)
				var boss := _find_primary_boss()
				if boss != null and global_position.distance_to(boss.global_position) < 92.0:
					boss.apply_hit(540.0, boss.global_position + Vector3(0.0, 52.0, 0.0), (-global_transform.basis.z + Vector3.UP * 0.6).normalized(), "ANUBICIUM SKY UPPERCUT!!")
	elif an.begins_with("AN_DekaBase_Backhand_Sweep"):
		if _robo_cue_once("backhand_impact", t, 0.50):
			shake_strength = maxf(shake_strength, 0.68)
			if sfx: sfx.play_mecha_sfx("mecha_punch", 0.0, 0.03, 0.92)
			if _pending_backhand:
				_pending_backhand = false
				var boss := _find_primary_boss()
				if boss != null and global_position.distance_to(boss.global_position) < 92.0:
					var hit_p := boss.global_position + Vector3(0.0, 44.0, 0.0)
					boss.apply_hit(460.0, hit_p, global_transform.basis.x, "ANUBICIUM BACKHAND SWEEP!!")
					_spawn_shockwave_ring(hit_p, Color(1.0, 0.82, 0.24))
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
				var boss := _find_primary_boss()
				if boss != null and global_position.distance_to(boss.global_position) < 120.0:
					boss.apply_hit(520.0, boss.global_position + Vector3(0.0, 14.0, 0.0), -global_transform.basis.z, "SEISMIC STOMP QUAKE!!")
	elif an.begins_with("AN_DekaBase_Power_Roar"):
		if _robo_cue_once("power_roar_apex", t, 0.78):
			shake_strength = maxf(shake_strength, 0.85)
			if sfx:
				sfx.play_mecha_sfx("mecha_steam_vent", -0.5, 0.03)
				sfx.play_mecha_sfx("mecha_turbine_shift", -1.5, 0.02)
			if _pending_power_roar:
				_pending_power_roar = false
				_spawn_ground_shockwave(global_position + Vector3(0.0, 1.4, 0.0), Color(0.24, 0.92, 1.0), 6.4)
				_spawn_ground_shockwave(global_position + Vector3(0.0, 2.0, 0.0), Color(1.0, 0.84, 0.24), 4.6)
	elif an.begins_with("AN_DekaBase_Full_Burst_AllOut"):
		if _robo_cue_once("full_burst_salvo", t, 0.55):
			shake_strength = maxf(shake_strength, 0.92)
			if sfx:
				sfx.play_mecha_sfx("mecha_knee_laser", -1.0, 0.02)
				sfx.play_mecha_sfx("mecha_cannon", -1.2, 0.03)
			if _pending_full_burst_missiles:
				_pending_full_burst_missiles = false
				if sfx: sfx.play_mecha_sfx("mecha_missile", -1.0, 0.02)
				_launch_homing_salvo(10, 115.0, "FULL BURST FINGER MISSILE!", 54.0, 28.0)
	elif an.begins_with("AN_DekaBase_Shield_Bash"):
		if _robo_cue_once("shield_bash_impact", t, 0.48):
			shake_strength = maxf(shake_strength, 0.75)
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", 0.2, 0.03)
				sfx.play_mecha_sfx("mecha_punch", -2.5, 0.03, 0.90)
			if _pending_shield_bash:
				_pending_shield_bash = false
				var boss := _find_primary_boss()
				if boss != null and global_position.distance_to(boss.global_position) < 88.0:
					var hit_p := boss.global_position + Vector3(0.0, 44.0, 0.0)
					boss.apply_hit(440.0, hit_p, -global_transform.basis.z, "ANUBICIUM SHIELD BASH!!")
					_spawn_shockwave_ring(hit_p, Color(0.32, 0.92, 1.0))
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
			if sfx:
				sfx.play_mecha_sfx("mecha_punch", 0.5, 0.02, 0.82)
				sfx.play_mecha_sfx("mecha_step", 0.0, 0.02, 0.85)
			if _pending_breach_kick:
				_pending_breach_kick = false
				var kick_p := global_position - global_transform.basis.z * 26.0 + Vector3(0.0, 22.0, 0.0)
				_spawn_kick_mach_cone(kick_p, -global_transform.basis.z)
				_spawn_ground_shockwave(global_position - global_transform.basis.z * 20.0 + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.74, 0.24), 2.8)
				_spawn_dust_debris_cluster(global_position - global_transform.basis.z * 20.0 + Vector3(0.0, 0.9, 0.0), 12, 10, true, 1.35, -global_transform.basis.z)
				var boss := _find_primary_boss()
				if boss != null and global_position.distance_to(boss.global_position) < 102.0:
					boss.apply_hit(520.0, boss.global_position + Vector3(0.0, 26.0, 0.0), -global_transform.basis.z, "ANUBICIUM BREACHING KICK!!")
	elif an.begins_with("AN_DekaBase_Head_Butt_Ram"):
		if _robo_cue_once("headbutt_hit", t, 0.66):
			shake_strength = maxf(shake_strength, 0.90)
			if sfx:
				sfx.play_mecha_sfx("mecha_armor_hit", 0.5, 0.02, 0.86)
				sfx.play_mecha_sfx("mecha_punch", 0.0, 0.02, 0.94)
			if _pending_headbutt:
				_pending_headbutt = false
				var hb_p := global_position - global_transform.basis.z * 26.0 + Vector3(0.0, 68.0, 0.0)
				_spawn_shockwave_ring(hb_p, Color(0.28, 0.94, 1.0))
				var boss := _find_primary_boss()
				if boss != null and global_position.distance_to(boss.global_position) < 88.0:
					boss.apply_hit(480.0, boss.global_position + Vector3(0.0, 56.0, 0.0), -global_transform.basis.z, "ANUBIAN ARMORED HEADBUTT!!")
	elif an.begins_with("AN_DekaBase_Catch_Rope_Throw"):
		if _robo_cue_once("catch_rope_launch", t, 0.58):
			shake_strength = maxf(shake_strength, 0.36)
			if sfx:
				sfx.play_mecha_sfx("mecha_hydraulic", -1.5, 0.02, 1.18)
				sfx.play_mecha_sfx("transform_lock_clank", -2.5, 0.02, 1.24)
			if _pending_catch_rope:
				_pending_catch_rope = false
				var boss := _find_primary_boss()
				if boss != null and global_position.distance_to(boss.global_position) < 165.0:
					boss.apply_hit(380.0, boss.global_position + Vector3(0.0, 42.0, 0.0), (global_position - boss.global_position).normalized(), "S.P.D. CATCH-ROPE ARREST!!")
		if _robo_cue_once("catch_rope_pull", t, 1.06):
			shake_strength = maxf(shake_strength, 0.45)
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -3.0, 0.04, 0.95)
			_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(0.24, 0.92, 1.0), 4.2)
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
	_beam_chest_light.omni_range = 68.0
	_beam_chest_light.shadow_enabled = false
	_beam_chest_light.visible = false
	add_child(_beam_chest_light)

	# 5 Razor-Sharp HDR Tokusatsu Sonic Plasma Rings streaming along Volcanic Buster barrel (alternating Vivid Electric Cyan + Solar Gold!)
	var r_mesh := TorusMesh.new(); r_mesh.inner_radius = 3.45; r_mesh.outer_radius = 3.92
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
		sr.visible = false; sr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	var m_sh_core := _mk_laser_shader_mat(Color(1.0, 0.86, 0.90), Color(1.0, 0.02, 0.14), 20.0, 4.8, 22.0, 0.98, 3.6, 0.0)
	var m_sh_halo := _mk_laser_shader_mat(Color(1.0, 0.10, 0.24), Color(0.92, 0.01, 0.10), 15.0, 2.6, 14.0, 0.60, 1.8, 0.0)
	var m_sh_muz := ShaderMaterial.new(); m_sh_muz.shader = SH_SPARK
	m_sh_muz.set_shader_parameter("core_color", Color(1.0, 0.94, 0.96, 1.0))
	m_sh_muz.set_shader_parameter("tail_color", Color(1.0, 0.06, 0.18, 1.0))
	m_sh_muz.set_shader_parameter("hdr_energy", 15.0); m_sh_muz.set_shader_parameter("radial_fresnel", 2.3); m_sh_muz.set_shader_parameter("fade_alpha", 1.0)
	var sc := CylinderMesh.new(); sc.top_radius = 0.78; sc.bottom_radius = 1.10; sc.height = 1.0; sc.radial_segments = 16
	var sh_m := CylinderMesh.new(); sh_m.top_radius = 1.48; sh_m.bottom_radius = 1.98; sh_m.height = 1.0; sh_m.radial_segments = 16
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

	# 1e. Robo [Shift+Q] Thick Braided HDR S.P.D. Catch-Rope Arrest Tether + Glowing Energy Arrest Cuffs + Electric Arc Sparks!
	var m_rope := _mk_laser_shader_mat(Color(1.0, 0.96, 0.54), Color(0.08, 0.90, 1.0), 16.0, 5.4, 42.0, 0.98, 2.2, 1.0)
	var m_rope_halo := _mk_laser_shader_mat(Color(0.32, 0.96, 1.0), Color(1.0, 0.72, 0.12), 14.0, 2.8, 26.0, 0.56, 1.6, 1.0)
	var rc := CylinderMesh.new(); rc.top_radius = 0.88; rc.bottom_radius = 1.08; rc.height = 1.0; rc.radial_segments = 16
	var rch := CylinderMesh.new(); rch.top_radius = 1.75; rch.bottom_radius = 2.05; rch.height = 1.0; rch.radial_segments = 16
	_catch_rope_beam = MeshInstance3D.new(); _catch_rope_beam.mesh = rc
	_catch_rope_beam.material_override = m_rope; _catch_rope_beam.visible = false; _catch_rope_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_catch_rope_beam)
	_catch_rope_halo = MeshInstance3D.new(); _catch_rope_halo.mesh = rch
	_catch_rope_halo.material_override = m_rope_halo; _catch_rope_halo.visible = false; _catch_rope_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_catch_rope_halo)
	var m_rmuz := ShaderMaterial.new(); m_rmuz.shader = SH_SPARK
	m_rmuz.set_shader_parameter("core_color", Color(1.0, 0.98, 0.84, 1.0))
	m_rmuz.set_shader_parameter("tail_color", Color(0.14, 0.92, 1.0, 1.0))
	m_rmuz.set_shader_parameter("hdr_energy", 12.0); m_rmuz.set_shader_parameter("radial_fresnel", 2.0); m_rmuz.set_shader_parameter("fade_alpha", 1.0)
	var rm_s := SphereMesh.new(); rm_s.radius = 3.2; rm_s.height = 6.4; rm_s.radial_segments = 16; rm_s.rings = 8
	_catch_rope_muzzle = MeshInstance3D.new(); _catch_rope_muzzle.mesh = rm_s
	_catch_rope_muzzle.material_override = m_rmuz
	_catch_rope_muzzle.visible = false; _catch_rope_muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_catch_rope_muzzle)
	# 3 Thick Glowing HDR Energy Arrest Cuffs wrapping tightly around Boss torso + electric discharge bursts!
	var rt := TorusMesh.new(); rt.inner_radius = 14.2; rt.outer_radius = 16.4; rt.rings = 32; rt.ring_segments = 14
	var m_coil_gold := _mk_laser_shader_mat(Color(1.0, 0.98, 0.72), Color(1.0, 0.66, 0.08), 18.0, 5.2, 24.0, 0.96, 2.2, 1.0)
	var m_coil_cyan := _mk_laser_shader_mat(Color(0.92, 0.99, 1.0), Color(0.08, 0.88, 1.0), 20.0, 5.4, 24.0, 0.96, 2.2, 1.0)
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

	# 3. Robo [Shift] Monumental 36m Curved Spherical-Cap Forearm Anubicium Aegis Barrier (replaces tiny flat postcard hex!)
	var st_sh := SurfaceTool.new()
	st_sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sh_rings := 14; var sh_segs := 20; var sh_rad := 34.0
	for ri in sh_rings:
		var v0 := float(ri) / float(sh_rings); var v1 := float(ri + 1) / float(sh_rings)
		var ph0 := lerpf(-0.62, 0.62, v0); var ph1 := lerpf(-0.62, 0.62, v1)
		for si in sh_segs:
			var u0 := float(si) / float(sh_segs); var u1 := float(si + 1) / float(sh_segs)
			var th0 := lerpf(-0.78, 0.78, u0); var th1 := lerpf(-0.78, 0.78, u1)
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
	_guard_shield = MeshInstance3D.new(); _guard_shield.mesh = st_sh.commit()
	_guard_shield.position = Vector3(0.0, 48.0, 6.0)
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
	_cam_3p_pivot = Node3D.new(); _cam_3p_pivot.name = "Mecha_Pivot_3P"; _cam_3p_pivot.position = Vector3(0.0, 44.0, 0.0)
	add_child(_cam_3p_pivot)

	_cam_3p_arm = SpringArm3D.new()
	_cam_3p_arm.spring_length = cam_3p_dist; _cam_3p_arm.collision_mask = 1; _cam_3p_arm.margin = 3.5
	_cam_3p_arm.position = Vector3(24.0, 10.0, 0.0)
	_cam_3p_pivot.add_child(_cam_3p_arm)

	_cam_3p = Camera3D.new(); _cam_3p.name = "Cam_Mecha_3P"; _cam_3p.fov = 56.0; _cam_3p.near = 0.5; _cam_3p.far = 2500.0
	_cam_3p_arm.add_child(_cam_3p)


func set_hq_upper_cutaway(cutaway_on: bool) -> void:
	var show_upper := not cutaway_on
	if _hq_mid_nose_mesh != null:
		_hq_mid_nose_mesh.visible = show_upper
	if _hq_dog_head_mesh != null:
		_hq_dog_head_mesh.visible = show_upper
	var hq_occ := _hq_group.find_child("HQ_Hull_Occluder", false, false) as Node3D if _hq_group != null else null
	if hq_occ != null:
		hq_occ.visible = show_upper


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
	_sync_visuals_and_bridge()


func set_piloted(piloted: bool, keep_hq_form: bool = false) -> void:
	is_piloted = piloted
	if piloted:
		bridge_walk_active = false
		set_recall_beacon_visible(false)
		set_hq_upper_cutaway(false)
		if form == Form.HQ and not keep_hq_form:
			set_form(Form.ROBO, false)
		_apply_camera_mode()
	else:
		speed_kmh = 0.0
		velocity = Vector3.ZERO
		_guard_active = false
		_turbo_active = false
		_sync_visuals_and_bridge()


func _sync_visuals_and_bridge() -> void:
	if hq_interior:
		hq_interior.set_walkable_active((not is_piloted) and form == Form.HQ)
	var seated_1p := is_piloted and is_first_person
	if bridge != null:
		bridge.set_bridge_state(seated_1p, bridge_walk_active, form)
	# Hide giant exterior shell ONLY during 1P Seated Cockpit OR while walking inside Crawler/Robo bridge (so front window has 100% unobstructed city panorama!)
	var hide_ext := seated_1p or (bridge_walk_active and form != Form.HQ)
	if _exterior_root != null:
		_exterior_root.visible = not hide_ext
	var want_robo_anim := (form == Form.ROBO) and (not hide_ext) and (not _is_transforming) and (_robo_group != null and _robo_group.visible)
	if _robo_anim != null:
		_robo_anim.active = want_robo_anim
	if _robo_anim_lod1 != null:
		_robo_anim_lod1.active = want_robo_anim
	if not seated_1p and bridge != null:
		bridge.set_pilot_head_hidden(false)


func set_first_person(fp: bool) -> void:
	is_first_person = fp
	if is_piloted:
		_apply_camera_mode()


func toggle_cockpit_subcam() -> void:
	cockpit_cam_mode = CockpitCam.COMMAND_EP44 if cockpit_cam_mode == CockpitCam.HELM_EYE else CockpitCam.HELM_EYE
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
		else:
			bridge.cam_1p_cmd.current = true
			bridge.set_pilot_head_hidden(false)
	else:
		_cam_3p.current = true


func set_form(new_form: int, instant: bool = false) -> void:
	var prev_form := form
	var tgt := clampi(new_form, Form.HQ, Form.ROBO)
	_guard_active = false
	_turbo_active = false
	if tgt != Form.ROBO and _beam_chest_light != null:
		_beam_chest_light.light_energy = 0.0
		_beam_chest_light.visible = false

	if instant or prev_form == tgt or _robo_anim == null:
		_is_transforming = false
		_transform_queue.clear()
		if transform_director != null:
			transform_director.active = false
			transform_director.visible = false
			transform_director.clear_vfx()
		form = tgt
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
	_spawn_transform_ring(Color(0.28, 0.96, 1.0))
	voice_line_triggered.emit("DEKABASE SYSTEM", "Hoàn tất chuyển dạng: %s!" % FORM_SPECS[form]["name"])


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
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 23.0; tm.outer_radius = 26.2
	r.mesh = tm; r.position = Vector3(0.0, 36.0 if qa_hold else 14.0, 0.0)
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


func toggle_alert() -> void:
	alert_active = not alert_active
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


func handle_mouse_motion(rel: Vector2) -> void:
	if not is_piloted:
		return
	if is_first_person:
		_cockpit_look_yaw = clampf(_cockpit_look_yaw - rel.x * 0.0024, -0.78, 0.78)
		_cockpit_look_pitch = clampf(_cockpit_look_pitch - rel.y * 0.0022, -0.42, 0.42)
	else:
		cam_yaw -= rel.x * 0.0032
		cam_pitch = clampf(cam_pitch - rel.y * 0.0026, -0.82, 0.38)


func handle_zoom(delta_dist: float) -> void:
	if not is_piloted or is_first_person:
		return
	cam_3p_dist = clampf(cam_3p_dist + delta_dist * 12.0, 72.0, 240.0)


func set_guard_held(held: bool) -> void:
	if not is_piloted:
		_guard_active = false
		_turbo_active = false
		return
	if form == Form.ROBO:
		if held and not _guard_active:
			_guard_press_time = _time
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", -3.0, 0.02)
				sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.04)
		_guard_active = held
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
	if not is_piloted or _cannon_cd > 0.0 or _volcanic_firing:
		return
	var aim_dir := -global_transform.basis.z
	if is_first_person and bridge != null:
		aim_dir = -bridge.cam_1p_helm.global_transform.basis.z

	if form == Form.HQ:
		_cannon_cd = 0.38
		shake_strength = maxf(shake_strength, 0.22)
		if sfx: sfx.play_mecha_sfx("mecha_cannon", -2.5, 0.05)
		var boss_hq := _find_primary_boss()
		for sx in [-15.5, 15.5]:
			var sp := global_position + global_transform.basis * Vector3(sx, 44.0, -18.0)
			var fdir := ((boss_hq.global_position + Vector3(0.0, 44.0, 0.0)) - sp).normalized() if boss_hq != null else aim_dir
			_spawn_projectile(sp, fdir, 110.0, "HQ DEFENSE FLAK!", _mat_bolt_cyan, _mesh_emerald_beam, true, true)
		volcanic_charge = minf(100.0, volcanic_charge + 12.0)

	elif form == Form.CRAWLER:
		# Twin 4x4 Emerald Heavy Turrets (4 parallel bright HDR emerald plasma beams + turret muzzle glow!)
		_cannon_cd = 0.42
		_crawler_flare_timer = 0.28
		shake_strength = maxf(shake_strength, 0.30)
		if sfx: sfx.play_mecha_sfx("mecha_cannon", -1.5, 0.04)
		for sx in [-12.5, -8.5, 8.5, 12.5]:
			var sp := global_position + global_transform.basis * Vector3(sx, 27.5, -18.0)
			_spawn_projectile(sp, aim_dir, 75.0, "4×4 EMERALD CANNON!", _mat_bolt_emerald, _mesh_emerald_beam, true)
		volcanic_charge = minf(100.0, volcanic_charge + 14.0)

	else:
		# Form ROBO: Close-range 5-Hit Tokusatsu Melee Combo (Boss <95m OR anytime via [Shift+LMB]!) OR Long-range Finger Lasers!
		var boss := _find_primary_boss()
		var do_melee := (boss != null and global_position.distance_to(boss.global_position) < 95.0) or Input.is_key_pressed(KEY_SHIFT)
		if do_melee:
			_melee_combo_idx = (_melee_combo_idx + 1) % 5
			if _melee_combo_idx == 1:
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
			if sfx: sfx.play_mecha_sfx("mecha_cannon", -2.5, 0.05, 1.12)
			var hl := _get_bone_world_pos(_b_muzzle_hand_l, Vector3(-26.0, 50.0, -20.0))
			var hr := _get_bone_world_pos(_b_muzzle_hand_r, Vector3( 26.0, 50.0, -20.0))
			_spawn_projectile(hl, aim_dir, 160.0, "FINGER PLASMA LASER!", _mat_bolt_gold, _mesh_emerald_beam, true)
			_spawn_projectile(hr, aim_dir, 160.0, "FINGER PLASMA LASER!", _mat_bolt_gold, _mesh_emerald_beam, true)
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
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if not from_combo and _hammer_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Song Quyền Double Hammer đang hồi (%.1fs)!" % _hammer_cd)
		return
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
	voice_line_triggered.emit("DEKABASE ROBO", "Đòn 5/5: SONG QUYỀN GIÁNG THIÊN — ANUBICIUM DOUBLE HAMMER SMASH!!")


func trigger_robo_uppercut_sky() -> void:
	## Đòn 3/5 Combo [LMB]: Ep.14/24 Thăng Thiên Quyền Anubicium Uppercut!
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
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
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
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
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _stomp_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Dậm Địa Chấn đang hồi (%.1fs)!" % _stomp_cd)
		return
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
	voice_line_triggered.emit("DEKABASE ROBO", "DẬM CHÂN ĐỊA CHẤN 12.600 TẤN — SEISMIC STOMP QUAKE!!")


func trigger_robo_power_roar() -> void:
	## [Shift+G] Ep.24/50 Quá Tải Lò Anubicium Power Overdrive Roar (+35% Charge · 14s CD!)
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _roar_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Quá Tải Lò Power Roar đang hồi (%.1fs)!" % _roar_cd)
		return
	_roar_cd = 14.0
	_crouch_active = false
	_combat_anim_timer = 1.95
	_pending_power_roar = true
	_play_robo_anim("AN_DekaBase_Power_Roar", 0.14, 1.0, true)
	shake_strength = maxf(shake_strength, 0.30)
	volcanic_charge = minf(100.0, volcanic_charge + 35.0)
	if sfx:
		sfx.play_mecha_sfx("volcanic_buster_charge", -2.0, 0.03)
	voice_line_triggered.emit(_pilot_speaker(), "QUÁ TẢI LÒ PHẢN ỨNG ANUBICIUM — POWER OVERDRIVE ROAR!! (+35% CHARGE)")


func trigger_robo_full_burst_allout(spawn_missiles: bool = true, qa_force: bool = false) -> void:
	## [Shift+R] Ep.49/50 FINALE ALL-OUT FULL BURST — Yêu cầu >= 80% Năng Lượng Tuyệt Chiêu!
	if not is_piloted or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if not qa_force and volcanic_charge < 80.0:
		voice_line_triggered.emit("DEKABASE SYSTEM", "Ep.50 ALL-OUT FULL BURST cần tối thiểu 80%% Năng Lượng (hiện tại: %d%%)! Dùng [R] Volcanic Buster (>=40%%) hoặc [J] Judgement Time!" % int(volcanic_charge))
		return
	_face_boss_for_beam(48.0)
	_crouch_active = false
	_volcanic_power_scale = 1.35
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
		bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.BLACKOUT)
	if sfx:
		sfx.play_voice("vo_volcanic_buster", 1.2, true)
		sfx.play_mecha_sfx("volcanic_buster_charge", 0.2, 0.0)
	voice_line_triggered.emit(_pilot_speaker(), "EP.50 TỔNG LỰC TOÀN PHÁO — DEKABASE ROBO ALL-OUT FULL BURST!!")


func trigger_robo_emergency_rollcall() -> void:
	## [Shift+Y] Ep.14 Hô Danh Khởi Động Chuẩn Phim Tokusou Sentai Dekaranger!
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = 2.42
	_play_robo_anim("AN_DekaBase_Emergency_RollCall", 0.16, 1.0, true)
	if sfx:
		sfx.play_voice("vo_dekabase_launch", 1.0, true)
		sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.04)
	voice_line_triggered.emit("S.P.D. EARTH BRANCH", "TOKUSOU SENTAI DEKARANGER — DEKABASE ROBO · EMERGENCY ROLL-CALL!!")


func trigger_robo_shield_bash() -> void:
	## [Shift+H] Húc Vai Giáp Phản Công (Armored Shield Bash!)
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_cannon_cd = 0.90
	_combat_anim_timer = 1.42
	_pending_shield_bash = true
	_play_robo_anim("AN_DekaBase_Shield_Bash", 0.10, 1.0, true)
	shake_strength = maxf(shake_strength, 0.24)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.05)
	voice_line_triggered.emit("DEKABASE ROBO", "HÚC GIÁP ANUBICIUM — COUNTER SHIELD BASH!!")


func trigger_robo_knee_drop_brace() -> void:
	## [Shift+Z] Hạ 1 Gối Bắn Tỉa Cố Định (Tactical One-Knee Siege Brace!)
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = 1.76
	_play_robo_anim("AN_DekaBase_Knee_Drop_Brace", 0.16, 1.0, true)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.03)
	voice_line_triggered.emit("DEKABASE ROBO", "HẠ GỐI CỐ ĐỊNH — TACTICAL SIEGE BRACE!!")


func trigger_robo_low_sweep_kick(from_combo: bool = false) -> void:
	## [O] hoặc Đòn 4/5 Combo [LMB]: Ep.24/49 Cú Đá Phá Giáp 12.600 Tấn (Anubicium Breaching Front Kick!)
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if not from_combo and _kick_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Đá Phá Giáp đang hồi (%.1fs)!" % _kick_cd)
		return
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
	## [Shift+T] Húc Đầu Giáp Anubian Phá Khóa Cận Chiến (Armored Headbutt Ram!)
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_cannon_cd = 0.90
	_combat_anim_timer = 1.48
	_pending_headbutt = true
	_play_robo_anim("AN_DekaBase_Head_Butt_Ram", 0.10, 1.0, true)
	shake_strength = maxf(shake_strength, 0.24)
	volcanic_charge = minf(100.0, volcanic_charge + 18.0)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.02)
	voice_line_triggered.emit(_pilot_speaker(), "HÚC ĐẦU GIÁP ANUBIAN — ARMORED HEADBUTT BREAKER!!")


func trigger_robo_catch_rope() -> void:
	## [Shift+Q] Ep.14/24 Quăng Dây Năng Lượng Khống Chế S.P.D. Catch-Rope Arrest Tether!
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _catch_rope_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Dây Cáp Catch-Rope đang hồi (%.1fs)!" % _catch_rope_cd)
		return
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
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	if _battle_ready_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Khai Chiến Battle Ready đang hồi (%.1fs)!" % _battle_ready_cd)
		return
	_battle_ready_cd = 12.0
	_crouch_active = false
	_combat_anim_timer = 2.14
	volcanic_charge = minf(100.0, volcanic_charge + 20.0)
	_play_robo_anim("AN_DekaBase_Battle_Ready_Intro", 0.16, 1.0, true)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.02)
		sfx.play_voice("vo_dekabase_launch", 0.4, true)
	voice_line_triggered.emit(_pilot_speaker(), "TOÀN HỆ THỐNG VÀO VỊ TRÍ CHIẾN ĐẤU — DEKABASE ROBO · BATTLE READY!!")


func trigger_robo_guard_impact(source_pos: Vector3) -> void:
	## Tự động khi đỡ đòn Quái vật lúc giữ [Shift]: Nén gối thủy lực + trượt gót 3m hấp thụ chấn động!
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = maxf(_combat_anim_timer, 1.12)
	var g_push := (global_position - source_pos)
	g_push.y = 0.0
	_knockback_vel = (g_push.normalized() if g_push.length_squared() > 0.01 else global_transform.basis.z) * 18.0
	_play_robo_anim("AN_DekaBase_Guard_Impact", 0.06, 1.0, true)
	_spawn_shockwave_ring(global_position + Vector3(0.0, 50.0, -22.0), Color(1.0, 0.88, 0.28))
	_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(0.45, 0.90, 1.0), 4.0)


func trigger_robo_shoulder_cannon() -> void:
	## [U] Khai hỏa Song Pháo Vai Ruby Beacon (5.0s CD + Auto-Align Torso + Dual-Barrel Hitbox!)
	if not is_piloted or form != Form.ROBO or _volcanic_firing or _shoulder_laser_timer > 0.0 or _knockdown_timer > 0.0:
		return
	if _shoulder_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Song Pháo Vai Ruby đang hồi (%.1fs)!" % _shoulder_cd)
		return
	_face_boss_for_beam(48.0)
	_shoulder_cd = 5.0
	_crouch_active = false
	_shoulder_laser_timer = 1.48
	_combat_anim_timer = 1.48
	_play_robo_anim("AN_DekaBase_Shoulder_Cannon", 0.12, 1.0, true)
	shake_strength = maxf(shake_strength, 0.24)
	volcanic_charge = minf(100.0, volcanic_charge + 18.0)
	if sfx:
		sfx.play_mecha_sfx("transform_lock_clank", -4.0, 0.02, 1.16)
	voice_line_triggered.emit("DEKABASE ROBO", "SHOULDER RUBY CANNON — Khai hỏa Song Pháo Đèn Còi Vai S.P.D.!!")


func trigger_robo_hero_salute() -> void:
	## [Y] hoặc tự động khi hạ Quái 75m: Tư thế Giơ Tay Chiến Thắng & Hô Danh S.P.D. (Ep. 14 / Ep. 44!)
	if form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = 2.30
	_play_robo_anim("AN_DekaBase_Hero_Salute", 0.18, 1.0, true)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -3.5, 0.03, 1.08)
		sfx.play_voice("vo_gotchu", 0.5, true)
	voice_line_triggered.emit(_pilot_speaker(), "NHIỆM VỤ HOÀN TẤT — ROGER!! DEKABASE ROBO · S.P.D. VICTORY SALUTE!!")


func trigger_robo_knee_laser() -> void:
	## [F] TV-Canonical Knee Brace Beam (4.5s CD + Auto-Align Torso + Dual-Barrel Hitbox!)
	if not is_piloted or form != Form.ROBO or _volcanic_firing or _knee_laser_timer > 0.0:
		return
	if _knee_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Song Tia Laser Gối đang hồi (%.1fs)!" % _knee_cd)
		return
	_face_boss_for_beam(48.0)
	_knee_cd = 4.5
	_knee_laser_timer = 1.45
	_combat_anim_timer = 1.45
	_play_robo_anim("AN_DekaBase_KneeLaser", 0.14, 1.0, true)
	shake_strength = maxf(shake_strength, 0.22)
	volcanic_charge = minf(100.0, volcanic_charge + 16.0)
	if sfx:
		sfx.play_voice("vo_knee_beam", 0.5, true)
		sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.06)
	voice_line_triggered.emit("DEKABASE ROBO", "KNEE BRACE BEAM — Khai hỏa song tia Laser Lục Bảo từ 2 đầu gối!!")


func trigger_robo_eye_laser() -> void:
	## [T] Anubian Head Visor Ruby Scanning Laser (3.5s CD + Anamorphic Eye Glint!)
	if not is_piloted or form != Form.ROBO or _volcanic_firing or _eye_laser_timer > 0.0:
		return
	if _eye_cd > 0.05:
		voice_line_triggered.emit("DEKABASE ROBO", "Laser Mắt Ruby đang hồi (%.1fs)!" % _eye_cd)
		return
	_face_boss_for_beam(48.0)
	_eye_cd = 3.5
	_eye_laser_timer = 1.15
	shake_strength = maxf(shake_strength, 0.32)
	volcanic_charge = minf(100.0, volcanic_charge + 12.0)
	if sfx: sfx.play_mecha_sfx("mecha_knee_laser", -2.0, 0.03, 1.24)
	voice_line_triggered.emit("DEKABASE ROBO", "ANUBIAN VISOR LASER — Bắn tia Laser Quét Đỏ từ mắt chỉ huy!!")


func trigger_robo_look_sweep() -> void:
	## [G] Heroic Head Left/Right + Up/Down + Subtle Waist Twist Articulation Showcase!
	if not is_piloted or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = 3.20
	_play_robo_anim("AN_DekaBase_Look_Sweep", 0.18, 1.0, true)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03)
	voice_line_triggered.emit("DEKABASE SYSTEM", "Kiểm tra khớp động toàn thân: Xoay đầu Trái/Phải · Ngước Lên/Xuống · Xoay Eo nhẹ!")


func trigger_robo_crouch_toggle() -> void:
	## [Z] Khom người xuống quan sát mặt phố / đồng đội (giữ vững tư thế khom tại Z=0.000m đến khi đi hoặc bấm lại [Z]!)
	if not is_piloted or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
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
	if not is_piloted or form != Form.ROBO or _volcanic_firing or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_combat_anim_timer = 1.90
	_play_robo_anim("AN_DekaBase_LookUp_LeanBack", 0.20, 1.0, true)
	shake_strength = maxf(shake_strength, 0.18)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.12)
	voice_line_triggered.emit("DEKABASE ROBO", "Phát hiện mục tiêu trên không — Ngã thân trên về sau ngước nhìn bám mục tiêu!")


func trigger_robo_hit_stagger(source_pos: Vector3, force_side: bool = false) -> void:
	## [J] hoặc tự động khi Quái vật tấn công: Tự phân biệt hướng đòn Trực Diện (trượt lùi) vs Đánh Ngang Sườn (giật ngang)!
	if form != Form.ROBO or _knockdown_timer > 0.0:
		return
	_crouch_active = false
	_volcanic_firing = false
	_stagger_timer = 1.42
	_combat_anim_timer = maxf(_combat_anim_timer, 1.42)
	_hit_stop_timer = 0.045
	var push_dir := (global_position - source_pos)
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.01:
		push_dir = global_transform.basis.z
	else:
		push_dir = push_dir.normalized()
	var local_src := to_local(source_pos)
	var is_flank := force_side or (absf(local_src.x) > absf(local_src.z) * 1.15)
	_knockback_vel = push_dir * (26.0 if is_flank else 34.0)
	shake_strength = maxf(shake_strength, 0.88)
	alert_active = true
	if sfx:
		sfx.play_mecha_sfx("mecha_armor_hit", -0.5, 0.04)
		sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.05)
	_play_robo_anim("AN_DekaBase_Hit_Stagger_Side" if is_flank else "AN_DekaBase_Hit_Stagger_Back", 0.08, 1.0, true)
	_spawn_shockwave_ring(global_position + Vector3(0.0, 58.0, -14.0), Color(1.0, 0.45, 0.14))
	_spawn_ground_shockwave(global_position + Vector3(0.0, 0.90, 0.0), Color(0.95, 0.72, 0.36), 3.8)
	_spawn_dust_debris_cluster(global_position + Vector3(0.0, 0.8, 0.0), 12, 10, true, 1.25)
	if bridge != null:
		bridge.apply_bridge_impulse(Vector3(0.55 if is_flank else 0.0, -0.50, 0.60), Vector3(18.0, 0.0, -28.0 if is_flank else 12.0), true, 0.32)
	if is_flank:
		voice_line_triggered.emit("CẢNH BÁO GIÁP SƯỜN!", "Trúng đòn Đánh Ngang Sườn — DekaBase Robo trụ chân chống lực va đập!")
	else:
		voice_line_triggered.emit("CẢNH BÁO GIÁP NGỰC!", "Trúng đòn Quái vật — DekaBase Robo bị đẩy trượt lùi phanh ma sát trên đại lộ!")


func trigger_robo_knockdown(source_pos: Vector3, force_side: bool = false) -> void:
	## [K] (ngã ngửa) hoặc [Shift+K] / đòn sườn cực mạnh (ngã ngang sườn): Tự phân biệt hướng đòn + rung chấn + gượng đứng dậy!
	if form != Form.ROBO:
		return
	_crouch_active = false
	_volcanic_firing = false
	_stagger_combo = 0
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
		voice_line_triggered.emit("DEKAMASTER #100", "ĐÒN HÚC SƯỜN CỰC MẠNH!! DekaBase Robo bị quật ngã ngang sườn — Lăn vai gượng dậy ngay!!")
	else:
		voice_line_triggered.emit("DEKAMASTER #100", "ĐÒN TẤN CÔNG QUÁ MẠNH!! DekaBase Robo bị đánh ngã ngửa — Giữ vững khoang chỉ huy, gượng dậy ngay!!")


func trigger_form_special_q() -> void:
	if not is_piloted or _q_cd > 0.0 or _volcanic_firing:
		return
	if form == Form.HQ:
		# [Q] HQ Aegis Energy Dome Shield (6.0s duration, 14s cooldown)
		_aegis_timer = 6.0
		_q_cd = 14.0
		shake_strength = maxf(shake_strength, 0.35)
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
		_q_cd = 8.0
		_combat_anim_timer = 1.35
		_pending_finger_missile = true
		_play_robo_anim("AN_DekaBase_FingerMissile", 0.14, 1.0, true)
		shake_strength = maxf(shake_strength, 0.20)
		if sfx:
			sfx.play_voice("vo_finger_missile", 0.5, true)
			sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.05)
		voice_line_triggered.emit("DEKABASE ROBO", "FINGER MISSILE — Giơ hai tay phóng loạt 10 Tên Lửa Ngón Tay!!")


func trigger_form_ultimate_r() -> void:
	if not is_piloted or _volcanic_firing or _barrage_shots_left > 0:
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
		for i in 6:
			var sx := -18.0 if (i % 2 == 0) else 18.0
			var sp := global_position + global_transform.basis * Vector3(sx, 48.0 + float(i / 2) * 3.0, -18.0)
			_spawn_projectile(sp, aim_dir, 150.0, "S.P.D. FORTRESS OVERCHARGE!", _mat_bolt_cyan, _mesh_emerald_beam, true)
		voice_line_triggered.emit("DEKABASE HQ", "TỔNG ĐỘNG VIÊN S.P.D.! Khai hỏa 6 nòng pháo vai + Sửa chữa +1.500 HP Giáp Căn Cứ!")

	elif form == Form.CRAWLER:
		# [R] Crawler EMERALD FULL BARRAGE: 16 Rapid Alternating Emerald Plasma Blasts!
		volcanic_charge = 0.0
		alert_active = true
		_barrage_shots_left = 16
		_barrage_shot_timer = 0.0
		shake_strength = 0.72
		if sfx: sfx.play_sfx("spd_siren", -2.5, 0.0)
		voice_line_triggered.emit("DEKABASE CRAWLER", "TOÀN HỎA LỰC PHÁO ĐÀI — 16 NÒNG LỤC BẢO EMERALD FULL BARRAGE!!")

	else:
		# [R] Robo VOLCANIC BUSTER (60 Million HP!)
		trigger_volcanic_buster()


func trigger_volcanic_buster() -> void:
	if not is_piloted or _volcanic_firing:
		return
	if form != Form.ROBO:
		set_form(Form.ROBO, false)
	if volcanic_charge < 40.0:
		voice_line_triggered.emit("DEKABASE SYSTEM", "Năng lượng Volcanic Buster chưa đủ! Bắn pháo hoặc nhấn [F1] để nạp nhanh.")
		return

	_face_boss_for_beam(48.0)
	_volcanic_power_scale = lerpf(0.78, 1.25, clampf((volcanic_charge - 40.0) / 60.0, 0.0, 1.0))
	_volcanic_firing = true
	_volcanic_timer = 0.0
	_volcanic_beam_sfx_fired = false
	_volc_hatch_open_sfx_fired = false
	_volc_hatch_close_sfx_fired = false
	_combat_anim_timer = 2.95
	volcanic_charge = 0.0
	alert_active = true
	shake_strength = 0.85
	_play_robo_anim("AN_DekaBase_VolcanicBuster", 0.14, 0.82, true)
	if bridge != null:
		bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.BLACKOUT)
	if sfx:
		sfx.play_mecha_sfx("volcanic_buster_charge", -0.5, 0.0)
		sfx.play_voice("vo_volcanic_buster", 1.0, true)
	voice_line_triggered.emit("DEKAMASTER #100", "MỞ GIÁP NGỰC! VOLCANIC BUSTER — 60 TRIỆU MÃ LỰC — KHAI HỎA!!")


func take_mecha_damage(raw_dmg: float, source_pos: Vector3) -> Dictionary:
	var final_dmg := raw_dmg
	var label := "TRÚNG ĐÒN PLASMA!"
	if _aegis_timer > 0.0 and form == Form.HQ:
		final_dmg = raw_dmg * 0.10
		label = "KHIÊN AEGIS CHẶN 90%!"
		if sfx:
			sfx.play_mecha_sfx("mecha_shield", -0.5, 0.02)
			sfx.play_sfx("deflect", -1.0, 0.04)
		# Reflect cyan counter-bolt right back at boss!
		var sp := global_position + Vector3(0.0, 44.0, -24.0)
		_spawn_projectile(sp, (source_pos - sp).normalized(), 260.0, "AEGIS COUNTER-REFLECT!", _mat_bolt_cyan, _mesh_bolt_sph)
		voice_line_triggered.emit("KHIÊN AEGIS HQ", "Khiên năng lượng đã hấp thụ 90% tia plasma & phản đòn ngược lại Quái vật!")
	elif _guard_active and form == Form.ROBO:
		if (_time - _guard_press_time) <= 0.48:
			final_dmg = 0.0
			volcanic_charge = minf(100.0, volcanic_charge + 25.0)
			label = "CHẮN HOÀN HẢO (+25% VEGA/VOLCANIC)!"
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", -0.5, 0.02)
				sfx.play_sfx("deflect", -0.5, 0.03)
			_spawn_shockwave_ring(global_position + Vector3(0.0, 48.0, -24.0), Color(1.0, 0.90, 0.28))
			voice_line_triggered.emit("DEKAMASTER #100", "CHẮN GIÁP HOÀN HẢO (PERFECT GUARD)! Hấp thụ 100% đòn & nạp +25% Volcanic Buster!")
		else:
			final_dmg = raw_dmg * 0.25
			label = "GIÁP ANUBICIUM CHẶN 75%!"
			if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -2.5, 0.04)
	else:
		if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -1.5, 0.04)
	hp = maxf(500.0, hp - final_dmg) # Sandbox floor at 500 HP so player never hard-locks
	shake_strength = maxf(shake_strength, 0.65 if final_dmg > 200.0 else 0.25)
	# Real 12,600-ton Tokusatsu Monster Attack Physics Reactions (Guard Impact Recoil / Knockback Skid / Heavy Fall-Back!)
	if form == Form.ROBO:
		if _guard_active:
			trigger_robo_guard_impact(source_pos)
		elif final_dmg >= 340.0 or _stagger_combo >= 2:
			trigger_robo_knockdown(source_pos)
		elif final_dmg >= 60.0:
			_stagger_combo += 1
			trigger_robo_hit_stagger(source_pos)
	mecha_damage_taken.emit(final_dmg, label)
	return {"damage": final_dmg, "label": label}


func _find_primary_boss() -> TrainingDummy:
	if is_instance_valid(_cached_boss) and _cached_boss.entity_enabled and not _cached_boss.is_ko:
		return _cached_boss
	_cached_boss = null
	for node in get_tree().get_nodes_in_group("training_dummies"):
		if node is TrainingDummy:
			var td := node as TrainingDummy
			if td.entity_enabled and not td.is_ko and td.preset == TrainingDummy.Preset.GIANT_MECHANOID:
				_cached_boss = td
				return _cached_boss
	return null


func _spawn_projectile(start_pos: Vector3, dir: Vector3, dmg: float, atk_name: String, mat: Material, msh: Mesh, align_cyl: bool = false, is_flak: bool = false) -> void:
	var par := get_parent()
	if par == null:
		return
	var bolt := MeshInstance3D.new()
	bolt.mesh = msh
	bolt.material_override = mat
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(bolt)
	bolt.global_position = start_pos
	var ndir := dir.normalized()
	if align_cyl:
		bolt.look_at(start_pos + ndir * 10.0, Vector3.UP)
		bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var end_pos := start_pos + ndir * 390.0
	var hit_target: Node3D = null
	var best_t := 390.0
	for grp in ["training_dummies", "alienizer_enemies"]:
		for node in get_tree().get_nodes_in_group(grp):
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
	# Crisp HDR SH_SPARK muzzle flare on every cannon / flak / finger-laser shot!
	var mf := MeshInstance3D.new(); mf.mesh = _mesh_bolt_sph; mf.material_override = _mat_missile_plume
	mf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(mf); mf.global_position = start_pos; mf.scale = Vector3.ONE * (1.85 if is_flak else 1.35)
	var mtw := mf.create_tween()
	mtw.tween_property(mf, "scale", Vector3.ONE * 0.05, 0.16)
	mtw.tween_callback(mf.queue_free)

	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", end_pos, flight_t)
	tw.tween_callback(func():
		if is_instance_valid(hit_target) and hit_target.has_method("apply_hit"):
			_spawn_shockwave_ring(end_pos, Color(1.0, 0.86, 0.34) if mat == _mat_bolt_gold else (Color(0.24, 1.0, 0.56) if mat == _mat_bolt_emerald else Color(0.28, 0.94, 1.0)))
			if is_flak:
				_spawn_flak_airburst(end_pos)
			if hit_target.apply_hit(dmg, end_pos, ndir, atk_name) and sfx != null:
				if hit_target is TrainingDummy and (hit_target as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID:
					sfx.play_sfx("explosion", -4.0, 0.06, 0.94)
				else:
					sfx.play_sfx("hit_spark", -4.0, 0.06)
		bolt.queue_free()
	)


func _spawn_flak_airburst(pos: Vector3, qa_hold: bool = false) -> void:
	var par := get_parent()
	if par == null or _env_dust_mats.is_empty():
		return
	var pm := ShaderMaterial.new(); pm.shader = SH_DUST_CLOUD
	pm.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	pm.set_shader_parameter("top_color", Color(0.28, 0.34, 0.42, 0.88))
	pm.set_shader_parameter("shadow_color", Color(0.06, 0.07, 0.09, 0.94))
	pm.set_shader_parameter("ember_color", Color(0.24, 0.92, 1.0, 1.0))
	pm.set_shader_parameter("ember_strength", 2.8); pm.set_shader_parameter("soft_depth_m", 2.2)
	pm.set_shader_parameter("noise_scale", 0.24); pm.set_shader_parameter("seed_offset", randf_range(0.0, 40.0))
	var pmi := MeshInstance3D.new(); pmi.mesh = _env_mesh_puff; pmi.material_override = pm
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(pmi); pmi.global_position = pos; pmi.scale = Vector3.ONE * 2.8
	var fl := MeshInstance3D.new(); fl.mesh = _mesh_bolt_sph; fl.material_override = _mat_missile_plume
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(fl); fl.global_position = pos; fl.scale = Vector3.ONE * 2.6
	if qa_hold:
		return
	var tw := pmi.create_tween()
	tw.tween_property(pmi, "scale", Vector3.ONE * 4.6, 0.48).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: pm.set_shader_parameter("fade_alpha", v), 1.0, 0.0, 0.48)
	tw.tween_callback(pmi.queue_free)
	var twf := fl.create_tween()
	twf.tween_property(fl, "scale", Vector3.ONE * 0.1, 0.22)
	twf.tween_callback(fl.queue_free)


func _launch_homing_salvo(count: int, dmg_each: float, atk_name: String, launch_y: float, spread_x: float, qa_freeze_midflight: bool = false) -> void:
	## Pass 9 True Quadratic Bezier Homing Missiles with Curling White Toei Smoke Trails + HDR Exhaust Plumes + Muzzle Blasts!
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
		var end_p := tgt_pos + Vector3(randf_range(-9.0, 9.0), randf_range(-10.0, 10.0), 0.0)

		# Finger / Turret Muzzle Ignition Flash!
		var mf := MeshInstance3D.new(); mf.mesh = _mesh_bolt_sph; mf.material_override = _mat_missile_plume
		mf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		par.add_child(mf); mf.global_position = start_p; mf.scale = Vector3.ONE * 1.35
		if not qa_freeze_midflight:
			var mtw := mf.create_tween()
			mtw.tween_property(mf, "scale", Vector3.ONE * 0.05, 0.18)
			mtw.tween_callback(mf.queue_free)

		var ms := MeshInstance3D.new()
		ms.mesh = _mesh_missile_cap; ms.material_override = _mat_missile_red
		ms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plume := MeshInstance3D.new()
		plume.mesh = _mesh_bolt_sph; plume.material_override = _mat_missile_plume
		plume.position = Vector3(0.0, -3.4, 0.0); plume.scale = Vector3(0.75, 1.95, 0.75)
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ms.add_child(plume)
		par.add_child(ms)

		if qa_freeze_midflight:
			var u_now := clampf(0.28 + float(i % 5) * 0.11, 0.20, 0.78)
			var pos_now := _bezier2(start_p, apex_p, end_p, u_now)
			var tan_now := (_bezier2(start_p, apex_p, end_p, minf(0.99, u_now + 0.03)) - pos_now).normalized()
			ms.global_position = pos_now
			ms.look_at(pos_now + tan_now * 10.0, Vector3.UP); ms.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			# Populate crisp curling white Tokusatsu rocket smoke ribbon along Bezier curve behind each missile!
			var steps_s := 7
			for si in range(1, steps_s + 1):
				var us := u_now * (1.0 - float(si) / float(steps_s + 1))
				var sp_smoke := _bezier2(start_p, apex_p, end_p, us)
				_spawn_missile_smoke_puff(sp_smoke, lerpf(0.62, 1.55, float(si) / float(steps_s)), true)
		else:
			ms.global_position = start_p
			_active_missiles.append({
				"node": ms, "p0": start_p, "p1": apex_p, "p2": end_p,
				"t": -float(i) * 0.045, "dur": 0.78, "smoke_cd": 0.0,
				"boss": boss, "dmg": dmg_each, "atk": atk_name, "idx": i
			})


func _bezier2(p0: Vector3, p1: Vector3, p2: Vector3, u: float) -> Vector3:
	var inv := 1.0 - u
	return p0 * (inv * inv) + p1 * (2.0 * inv * u) + p2 * (u * u)


func _acquire_env_mesh(free_list: Array[MeshInstance3D], mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = null
	while not free_list.is_empty():
		var cand: MeshInstance3D = free_list.pop_back()
		if is_instance_valid(cand):
			mi = cand
			break
	if mi == null:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.top_level = true
		add_child(mi)
	mi.mesh = mesh
	mi.material_override = mat
	mi.basis = Basis.IDENTITY
	mi.visible = true
	return mi


func _spawn_missile_smoke_puff(pos_w: Vector3, sc: float, qa_hold: bool = false) -> void:
	var par := get_parent()
	if par == null or _env_steam_mats.is_empty():
		return
	if not qa_hold and _env_puffs.size() >= 120:
		return
	var mi: MeshInstance3D
	if qa_hold:
		mi = MeshInstance3D.new()
		mi.mesh = _env_mesh_puff
		mi.material_override = _env_steam_mats[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		par.add_child(mi)
	else:
		mi = _acquire_env_mesh(_puff_free, _env_mesh_puff, _env_steam_mats[1])
	mi.global_position = pos_w
	mi.scale = Vector3.ONE * sc
	mi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
	if not qa_hold:
		_env_puffs.append({"node": mi, "vel": Vector3(randf_range(-1.8, 1.8), randf_range(1.2, 3.0), randf_range(-1.8, 1.8)), "t": 0.0, "dur": 0.85, "s0": sc, "s1": sc * 2.1, "is_steam": true})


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
		var u := clampf(t_cur / maxf(0.1, float(m["dur"])), 0.0, 1.0)
		var p0: Vector3 = m["p0"]; var p1: Vector3 = m["p1"]; var p2: Vector3 = m["p2"]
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
			if is_instance_valid(boss) and boss.get("is_ko") != true and boss.has_method("apply_hit"):
				if int(m["idx"]) % 3 == 0:
					_spawn_shockwave_ring(p2, Color(1.0, 0.52, 0.14))
				if boss.apply_hit(float(m["dmg"]), p2, (p2 - p0).normalized(), str(m["atk"])) and sfx != null:
					sfx.play_sfx("explosion", -4.5, 0.07, 1.04)
			ms.queue_free()
			_active_missiles.remove_at(i)
		i -= 1


func _spawn_kick_mach_cone(pos: Vector3, fwd_dir: Vector3, qa_hold: bool = false) -> void:
	## Directional White-Gold Mach Shock-Cone erupting from Robo's 12,600-ton Breaching Kick boot!
	var par := get_parent()
	if par == null:
		return
	var mc := MeshInstance3D.new()
	mc.mesh = _mesh_mach_cone
	var mat := ShaderMaterial.new(); mat.shader = _sh_mach_cone
	mat.set_shader_parameter("cone_col", Vector3(1.0, 0.84, 0.34))
	mat.set_shader_parameter("alpha_mul", 0.94)
	mc.material_override = mat; mc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(mc)
	var nd := fwd_dir.normalized()
	mc.global_position = pos + nd * 6.0
	mc.look_at(pos + nd * 40.0, Vector3.UP)
	mc.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	if qa_hold:
		mc.scale = Vector3(1.15, 1.15, 1.15)
		return
	mc.scale = Vector3(0.45, 0.45, 0.45)
	var tw := mc.create_tween()
	tw.tween_property(mc, "scale", Vector3(1.55, 1.45, 1.55), 0.38).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: mat.set_shader_parameter("alpha_mul", v), 0.94, 0.0, 0.38)
	tw.tween_callback(mc.queue_free)


func _spawn_ground_shockwave(pos: Vector3, col: Color, max_scale: float = 3.6, dur: float = 0.56, qa_hold: bool = false) -> void:
	## Pass 9 ZERO-DONUT Feathered Additive Fresnel Pressure-Wave Disc hugging the asphalt (zero-alloc pooled!)
	if _shock_pool.is_empty():
		return
	var slot := _shock_pool_idx
	_shock_pool_idx = (_shock_pool_idx + 1) % _shock_pool.size()
	var r := _shock_pool[slot]
	var mat := _shock_mats[slot]
	mat.set_shader_parameter("ring_col", Vector3(col.r, col.g, col.b))
	mat.set_shader_parameter("alpha_mul", 0.88)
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
			sd["t"] = 0.0; sd["dur"] = dur; sd["s0"] = 0.55; sd["s1"] = max_scale; sd["a0"] = 0.88
			return
	_shock_active.append({"node": r, "mat": mat, "t": 0.0, "dur": dur, "s0": 0.55, "s1": max_scale, "a0": 0.88})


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


func _trigger_footstep_physics(side_sign: float, intensity: float = 1.0, with_sparks: bool = false, fwd_offset: float = -4.0) -> void:
	## Complete 12,600-ton 3D Footstep Physics: Volumetric Sunlit Dust + Tumbling Asphalt Debris + Tread Scuff + 6-DOF Bridge & 3P Quake!
	var b_idx := _b_foot_r if side_sign > 0.0 else _b_foot_l
	var foot_w := _get_bone_world_pos(b_idx, Vector3(side_sign * 15.2, 0.85, fwd_offset))
	foot_w.y = 0.85
	shake_strength = maxf(shake_strength, 0.24 * intensity)
	_cam_quake_vel += Vector3(side_sign * 3.2 * intensity, -14.5 * intensity, 0.0)
	_cam_quake_roll_vel += side_sign * 11.5 * intensity
	if bridge != null:
		bridge.apply_bridge_impulse(
			Vector3(side_sign * 0.14 * intensity, -0.52 * intensity, 0.12 * intensity),
			Vector3(-6.5 * intensity, 0.0, side_sign * 14.5 * intensity),
			false,
			0.0
		)
	ground_quake_impulse.emit(foot_w, intensity)
	_spawn_ground_shockwave(foot_w, Color(0.92, 0.84, 0.68) if with_sparks else Color(0.84, 0.80, 0.72), 2.8 + intensity * 1.4, 0.62)
	var skid_dir := (global_transform.basis.z * 1.0) if with_sparks else Vector3.ZERO
	_spawn_dust_debris_cluster(foot_w, int(round(9.0 * intensity)), int(round(10.0 * intensity)), with_sparks, intensity, skid_dir)
	_spawn_asphalt_scuff(foot_w, 0.90 + intensity * 0.28, with_sparks)
	if intensity >= 1.25:
		var knee_w := to_global(Vector3(side_sign * 18.8, 24.5, -1.0))
		var vent_dir := (global_transform.basis.x * side_sign * 1.45 - global_transform.basis.z * 0.18 + Vector3(0.0, 0.22, 0.0)).normalized()
		_spawn_hydraulic_steam(knee_w, vent_dir, 10)


func _spawn_dust_debris_cluster(center_w: Vector3, puff_count: int, debris_count: int, with_sparks: bool, intensity: float = 1.0, skid_dir_w: Vector3 = Vector3.ZERO) -> void:
	var par := get_parent()
	if par == null or _env_dust_mats.is_empty():
		return
	var pc := clampi(puff_count, 3, 24)
	var has_skid := skid_dir_w.length_squared() > 0.01
	var sk_n := skid_dir_w.normalized() if has_skid else Vector3.ZERO
	for i in pc:
		if _env_puffs.size() >= 96:
			break
		var ang := float(i) * TAU / float(pc) + randf_range(-0.28, 0.28)
		var rad := randf_range(3.2, 11.0) * clampf(intensity, 0.75, 1.55)
		var mi := _acquire_env_mesh(_puff_free, _env_mesh_puff, _env_dust_mats[0])
		var trail_off := sk_n * randf_range(0.0, 14.0) if has_skid else Vector3.ZERO
		mi.global_position = Vector3(center_w.x + cos(ang) * rad, randf_range(1.2, 3.6), center_w.z + sin(ang) * rad) + trail_off
		var s0 := randf_range(0.90, 1.65) * clampf(intensity, 0.8, 1.45)
		var s1 := s0 * randf_range(2.2, 3.2)
		mi.scale = Vector3(s0 * randf_range(0.9, 1.25), s0 * randf_range(0.75, 1.15), s0 * randf_range(0.9, 1.25))
		mi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		var vel := Vector3(cos(ang) * randf_range(8.0, 18.0) * intensity, randf_range(4.5, 10.5) * intensity, sin(ang) * randf_range(8.0, 18.0) * intensity) + sk_n * (22.0 if has_skid else 0.0)
		_env_puffs.append({"node": mi, "vel": vel, "t": 0.0, "dur": randf_range(1.25, 2.05), "s0": s0, "s1": s1, "is_steam": false})

	var dc := clampi(debris_count, 0, 20)
	for di in dc:
		if _env_debris.size() >= 68:
			break
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(16.0, 34.0) * clampf(intensity, 0.8, 1.55)
		var mi := _acquire_env_mesh(_debris_free, _env_mesh_debris, _env_mat_debris)
		mi.global_position = Vector3(center_w.x + cos(ang) * randf_range(5.5, 13.5), randf_range(1.0, 3.2), center_w.z + sin(ang) * randf_range(5.5, 13.5))
		var sc := randf_range(0.70, 1.45) * clampf(intensity, 0.85, 1.35)
		mi.scale = Vector3(sc, sc * randf_range(0.50, 1.05), sc * randf_range(0.70, 1.35))
		_env_debris.append({
			"node": mi,
			"vel": Vector3(cos(ang) * spd, randf_range(17.0, 30.0) * intensity, sin(ang) * spd) + sk_n * (14.0 if has_skid else 0.0),
			"rot_v": Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
			"t": 0.0, "dur": randf_range(1.25, 1.85), "is_spark": false, "bounced": false, "base_s": mi.scale
		})

	if with_sparks:
		# Glowing golden-orange friction arc bursts right at the skidding heel-to-road contact seam!
		if _env_mat_spark_flash != null:
			for fi in 3:
				if _env_debris.size() >= 120:
					break
				var f_mi := _acquire_env_mesh(_debris_free, _mesh_bolt_sph, _env_mat_spark_flash)
				var f_off := Vector3(randf_range(-5.5, 5.5), randf_range(1.2, 2.8), randf_range(-5.5, 5.5)) + sk_n * randf_range(-2.0, 6.0)
				f_mi.global_position = center_w + f_off
				var fs := Vector3.ONE * randf_range(1.5, 2.6)
				f_mi.scale = fs
				_env_debris.append({"node": f_mi, "vel": sk_n * 8.0, "rot_v": Vector3.ZERO, "t": 0.0, "dur": 0.45, "is_spark": true, "bounced": true, "base_s": fs})
		for si in 28:
			if _env_debris.size() >= 120:
				break
			var ang := float(si) * TAU / 28.0 + randf_range(-0.22, 0.22)
			var base_dir := (sk_n * 1.15 + Vector3(cos(ang) * 1.10, randf_range(0.38, 1.15), sin(ang) * 1.10)).normalized() if has_skid else Vector3(cos(ang), randf_range(0.35, 1.05), sin(ang)).normalized()
			var mi := _acquire_env_mesh(_debris_free, _env_mesh_spark, _env_mat_spark)
			mi.global_position = Vector3(center_w.x + base_dir.x * randf_range(4.5, 10.5), randf_range(1.0, 4.4), center_w.z + base_dir.z * randf_range(4.5, 10.5))
			mi.basis = Basis.looking_at(base_dir, Vector3.UP)
			var sp_s := Vector3(randf_range(0.85, 1.45), randf_range(0.85, 1.45), randf_range(0.85, 1.65))
			mi.scale = sp_s
			_env_debris.append({"node": mi, "vel": base_dir * randf_range(20.0, 40.0), "rot_v": Vector3.ZERO, "t": 0.0, "dur": randf_range(0.55, 0.85), "is_spark": true, "bounced": true, "base_s": sp_s})


func _spawn_hydraulic_steam(origin_w: Vector3, dir_w: Vector3, count: int = 10) -> void:
	var par := get_parent()
	if par == null or _env_steam_mats.is_empty():
		return
	var nd := dir_w.normalized() if dir_w.length_squared() > 0.01 else Vector3.RIGHT
	for i in count:
		if _env_puffs.size() >= 96:
			break
		var step_frac := float(i) / float(maxi(1, count - 1))
		var mi := _acquire_env_mesh(_puff_free, _env_mesh_puff, _env_steam_mats[0])
		mi.global_position = origin_w + nd * (step_frac * 13.5) + Vector3(randf_range(-1.2, 1.2), randf_range(-1.0, 1.0), randf_range(-1.2, 1.2))
		var s0 := lerpf(0.75, 1.45, step_frac)
		mi.scale = Vector3.ONE * s0
		mi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		var vel := nd * randf_range(24.0, 42.0) + Vector3(randf_range(-3.5, 3.5), randf_range(3.0, 9.5), randf_range(-3.5, 3.5))
		_env_puffs.append({"node": mi, "vel": vel, "t": 0.0, "dur": randf_range(0.82, 1.22), "s0": s0, "s1": s0 * 2.8, "is_steam": true})


func _spawn_asphalt_scuff(center_w: Vector3, sc: float = 1.0, elongated_skid: bool = false) -> void:
	if _scuff_pool.is_empty():
		return
	var slot := _scuff_pool_idx
	_scuff_pool_idx = (_scuff_pool_idx + 1) % _scuff_pool.size()
	var mi := _scuff_pool[slot]
	var mat := _scuff_mats[slot]
	mat.set_shader_parameter("fade_alpha", 0.78)
	mat.set_shader_parameter("seed_offset", randf_range(0.0, 100.0))
	mi.visible = true
	mi.global_position = Vector3(center_w.x, 0.08, center_w.z) + (global_transform.basis.z * 5.5 if elongated_skid else Vector3.ZERO)
	mi.scale = Vector3(sc * (0.72 if elongated_skid else 1.0), 1.0, sc * (1.75 if elongated_skid else 1.08))
	mi.rotation = Vector3(0.0, rotation.y + (0.0 if elongated_skid else randf_range(-0.22, 0.22)), 0.0)
	for sd in _env_scuffs:
		if sd["node"] == mi:
			sd["t"] = 0.0; sd["dur"] = 11.5
			return
	_env_scuffs.append({"node": mi, "mat": mat, "t": 0.0, "dur": 11.5})


func _step_env_physics_vfx(dt: float) -> void:
	if _qa_freeze_env_vfx:
		return
	var pi := _env_puffs.size() - 1
	while pi >= 0:
		var p: Dictionary = _env_puffs[pi]
		p["t"] = float(p["t"]) + dt
		var mi := p["node"] as MeshInstance3D
		var frac := float(p["t"]) / maxf(0.05, float(p["dur"]))
		if frac >= 1.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.visible = false
				_puff_free.append(mi)
			_env_puffs.remove_at(pi)
		else:
			var vel := p["vel"] as Vector3
			mi.global_position += vel * dt * (1.0 - frac * 0.65)
			mi.global_position.y = maxf(0.7, mi.global_position.y + (2.4 if bool(p["is_steam"]) else 1.1) * dt)
			mi.scale = Vector3.ONE * lerpf(float(p["s0"]), float(p["s1"]), smoothstep(0.0, 1.0, frac))
			var idx := clampi(int(frac * 11.0), 0, 11)
			mi.material_override = _env_steam_mats[idx] if bool(p["is_steam"]) else _env_dust_mats[idx]
		pi -= 1

	var di := _env_debris.size() - 1
	while di >= 0:
		var d: Dictionary = _env_debris[di]
		d["t"] = float(d["t"]) + dt
		var mi := d["node"] as MeshInstance3D
		var frac := float(d["t"]) / maxf(0.05, float(d["dur"]))
		if frac >= 1.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.visible = false
				_debris_free.append(mi)
			_env_debris.remove_at(di)
		else:
			var v := (d["vel"] as Vector3) + Vector3(0.0, (-24.0 if bool(d["is_spark"]) else -36.0) * dt, 0.0)
			mi.global_position += v * dt
			if not bool(d["is_spark"]) and mi.global_position.y < 0.30 and v.y < 0.0:
				mi.global_position.y = 0.30
				if not bool(d["bounced"]):
					d["bounced"] = true
					v.y = -v.y * 0.36; v.x *= 0.62; v.z *= 0.62
				else:
					v *= 0.25; v.y = 0.0
			d["vel"] = v
			if bool(d["is_spark"]):
				if v.length_squared() > 0.1:
					var vn := v.normalized()
					mi.basis = Basis.looking_at(vn, Vector3.RIGHT if absf(vn.y) > 0.98 else Vector3.UP)
				mi.scale = (d["base_s"] as Vector3) * lerpf(1.0, 0.22, frac)
			else:
				mi.rotation += (d["rot_v"] as Vector3) * dt
				if frac > 0.72:
					mi.scale = (d["base_s"] as Vector3) * lerpf(1.0, 0.05, (frac - 0.72) / 0.28)
		di -= 1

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


func _physics_process(delta: float) -> void:
	_time += delta
	# 2-frame silent Vulkan pipeline pre-warm for dekabase_transform.glb -> ZERO 180ms shader stutter on first transform!
	if _prewarm_frames > 0 and transform_director != null and not _is_transforming and not bool(transform_director._qa_freeze_vfx) and not bool(transform_director._qa_freeze_beat0):
		_prewarm_frames -= 1
		if _prewarm_frames == 1:
			transform_director.scale = Vector3(0.0001, 0.0001, 0.0001)
			transform_director.visible = true
		elif _prewarm_frames == 0:
			transform_director.visible = false
			transform_director.scale = Vector3.ONE
	if _cannon_cd > 0.0: _cannon_cd = maxf(0.0, _cannon_cd - delta)
	if _q_cd > 0.0: _q_cd = maxf(0.0, _q_cd - delta)
	if _ram_cd > 0.0: _ram_cd = maxf(0.0, _ram_cd - delta)
	if _aegis_timer > 0.0: _aegis_timer = maxf(0.0, _aegis_timer - delta)
	if _brake_vent_cd > 0.0: _brake_vent_cd = maxf(0.0, _brake_vent_cd - delta)
	if _knee_cd > 0.0: _knee_cd = maxf(0.0, _knee_cd - delta)
	if _shoulder_cd > 0.0: _shoulder_cd = maxf(0.0, _shoulder_cd - delta)
	if _eye_cd > 0.0: _eye_cd = maxf(0.0, _eye_cd - delta)
	if _catch_rope_cd > 0.0: _catch_rope_cd = maxf(0.0, _catch_rope_cd - delta)
	if _stomp_cd > 0.0: _stomp_cd = maxf(0.0, _stomp_cd - delta)
	if _roar_cd > 0.0: _roar_cd = maxf(0.0, _roar_cd - delta)
	if _battle_ready_cd > 0.0: _battle_ready_cd = maxf(0.0, _battle_ready_cd - delta)
	if _hammer_cd > 0.0: _hammer_cd = maxf(0.0, _hammer_cd - delta)
	if _kick_cd > 0.0: _kick_cd = maxf(0.0, _kick_cd - delta)
	if _crawler_flare_timer > 0.0: _crawler_flare_timer = maxf(0.0, _crawler_flare_timer - delta)
	_step_active_missiles(delta)
	# Subtle periodic S.P.D. Bridge Emergency Klaxon while alert_active is ON!
	if alert_active and not _is_transforming and not _volcanic_firing:
		_alert_siren_cd -= delta
		if _alert_siren_cd <= 0.0:
			_alert_siren_cd = 7.8
			if sfx: sfx.play_sfx("spd_siren", -8.0, 0.0)
	else:
		_alert_siren_cd = minf(_alert_siren_cd, 2.5)
	if transform_director != null:
		transform_director.step(delta)
	if _is_transforming:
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
		_guard_shield.visible = (_guard_active and form == Form.ROBO and is_piloted)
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

	# AI Auto-Defense Turrets (fires even when DekaMaster leaves the Captain Chair or Air-Drops to the street!)
	if auto_turret_enabled:
		_auto_turret_cd -= delta
		if _auto_turret_cd <= 0.0:
			var boss := _find_primary_boss()
			if boss != null and global_position.distance_to(boss.global_position) < 420.0:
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
			if sfx and (_barrage_shots_left % 2 == 0): sfx.play_mecha_sfx("mecha_cannon", -2.5, 0.06)
			shake_strength = maxf(shake_strength, 0.42)
			if _barrage_shots_left == 0:
				alert_active = false

	var in_beat0: bool = (transform_director != null and (bool(transform_director.is_showing_cockpit_beat0()) or bool(transform_director._qa_freeze_beat0)))
	if is_piloted and is_first_person and cockpit_cam_mode == CockpitCam.HELM_EYE and bridge != null:
		bridge.set_pilot_head_hidden(not in_beat0)

	if not is_piloted:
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
			if b_len > 25.0 and b_len < 380.0:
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
				if sfx: sfx.play_mecha_sfx("volcanic_buster_fire", 0.8, 0.0)
			if not _volc_hatch_close_sfx_fired and _volcanic_timer >= 2.42:
				_volc_hatch_close_sfx_fired = true
				if sfx:
					sfx.play_mecha_sfx("transform_lock_clank", -3.0, 0.02)
					sfx.play_mecha_sfx("mecha_steam_vent", -2.5, 0.04)
			var beam_len := _compute_volcanic_beam_len(muzzle_w, fwd_w)
			_orient_beam_mesh(_beam_core, muzzle_w, fwd_w, beam_len, 1.0 + 0.10 * sin(_time * 44.0))
			_orient_beam_mesh(_beam_outer, muzzle_w, fwd_w, beam_len, 1.04 + 0.14 * cos(_time * 36.0))
			if _beam_impact != null:
				_beam_impact.visible = beam_len < 360.0
				_beam_impact.global_position = muzzle_w + fwd_w * beam_len
				_beam_impact.scale = Vector3.ONE * (0.95 + 0.22 * sin(_time * 38.0))
			if _beam_impact_core != null:
				_beam_impact_core.visible = beam_len < 360.0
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
				_apply_beam_damage(muzzle_w, fwd_w, 480.0 * _volcanic_power_scale, 38.0, "VOLCANIC BUSTER 60M-HP!!")
		elif _volcanic_timer > 2.75:
			_beam_core.visible = false; _beam_outer.visible = false
			if _beam_charge_orb != null: _beam_charge_orb.visible = false
			if _beam_impact != null: _beam_impact.visible = false
			if _beam_impact_core != null: _beam_impact_core.visible = false
			if _beam_chest_light != null: _beam_chest_light.visible = false; _beam_chest_light.light_energy = 0.0
			for sr in _beam_shock_rings: sr.visible = false
			_volcanic_firing = false; alert_active = false
			if sfx: sfx.play_sfx("hq_cockpit_chime", -4.5, 0.0)
			if bridge != null:
				bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.NORMAL)

	if _robo_volc_core != null and _robo_volc_core.visible != _volcanic_firing:
		_robo_volc_core.visible = _volcanic_firing

	# Robo [F] Twin Knee Brace Emerald Lasers (Front-Pod Offset + Dual-Barrel Hitbox + Volumetric Pyro Impacts!)
	if _knee_laser_timer > 0.0:
		_knee_laser_timer = maxf(0.0, _knee_laser_timer - delta)
		var firing_k := (_knee_laser_timer > 0.12 and (_volcanic_firing or _knee_laser_timer < 1.28) and form == Form.ROBO)
		var fwd_k := -global_transform.basis.z
		var km_idxs := [_b_muzzle_knee_l, _b_muzzle_knee_r]
		var km_fall := [Vector3(-13.25, 33.51, -16.8), Vector3(13.25, 33.51, -16.8)]
		var boss_k := _find_primary_boss()
		for ki in 2:
			if firing_k:
				var orig_k := _get_bone_world_pos(km_idxs[ki], km_fall[ki]) + fwd_k * 2.4
				var dir_k := fwd_k
				if boss_k != null:
					var to_bk := (boss_k.global_position + Vector3(0.0, 38.0, 0.0)) - orig_k
					if to_bk.length() < 360.0 and to_bk.normalized().dot(fwd_k) > 0.72:
						dir_k = to_bk.normalized()
				var len_k := _compute_volcanic_beam_len(orig_k, dir_k)
				_orient_beam_mesh(_knee_beams[ki], orig_k, dir_k, len_k, 1.0 + 0.12 * sin(_time * 48.0 + float(ki)))
				_orient_beam_mesh(_knee_halos[ki], orig_k, dir_k, len_k, 1.04 + 0.16 * cos(_time * 40.0 + float(ki)))
				_knee_muzzles[ki].visible = true
				_knee_muzzles[ki].global_position = orig_k
				_knee_muzzles[ki].scale = Vector3.ONE * (0.94 + 0.22 * sin(_time * 52.0 + float(ki)))
				_knee_impacts[ki].visible = len_k < 360.0
				_knee_impacts[ki].global_position = orig_k + dir_k * len_k
				_knee_impacts[ki].scale = Vector3.ONE * (0.92 + 0.18 * sin(_time * 42.0))
			else:
				_knee_beams[ki].visible = false
				_knee_halos[ki].visible = false
				_knee_muzzles[ki].visible = false
				_knee_impacts[ki].visible = false
		if firing_k and int(_knee_laser_timer * 7.0) != int((_knee_laser_timer + delta) * 7.0):
			for ki in 2:
				var o_hit := _get_bone_world_pos(km_idxs[ki], km_fall[ki]) + fwd_k * 2.4
				_apply_beam_damage(o_hit, fwd_k, 115.0, 26.0, "KNEE BRACE EMERALD BEAM!!")
	elif _knee_muzzles.size() == 2 and _knee_muzzles[0].visible:
		for ki in 2:
			_knee_beams[ki].visible = false; _knee_halos[ki].visible = false; _knee_muzzles[ki].visible = false; _knee_impacts[ki].visible = false

	# Robo [T] Head Visor Ruby Scanning Precision Laser (35mm Anamorphic Eye-Glint + Volumetric Pyro!)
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
				if to_boss.length() < 340.0 and to_boss.normalized().dot(-global_transform.basis.z) > 0.65:
					dir_e = to_boss.normalized()
			var len_e := _compute_volcanic_beam_len(orig_e, dir_e)
			_orient_beam_mesh(_eye_beam, orig_e, dir_e, len_e, 1.0 + 0.12 * sin(_time * 54.0))
			if _eye_halo != null:
				_orient_beam_mesh(_eye_halo, orig_e, dir_e, len_e, 1.06 + 0.16 * cos(_time * 42.0))
			if _eye_muzzle != null:
				_eye_muzzle.visible = true; _eye_muzzle.global_position = orig_e
				_eye_muzzle.rotation.y = rotation.y
				_eye_muzzle.scale = Vector3(1.0 + 0.18 * sin(_time * 58.0), 1.0, 1.0)
			_eye_impact.visible = len_e < 360.0
			_eye_impact.global_position = orig_e + dir_e * len_e
			_eye_impact.scale = Vector3.ONE * (0.95 + 0.18 * sin(_time * 46.0))
			if int(_eye_laser_timer * 8.0) != int((_eye_laser_timer + delta) * 8.0):
				_apply_beam_damage(orig_e, dir_e, 165.0, 26.0, "ANUBIAN VISOR LASER!!")
		else:
			_eye_beam.visible = false
			if _eye_halo != null: _eye_halo.visible = false
			if _eye_muzzle != null: _eye_muzzle.visible = false
			_eye_impact.visible = false
	elif _eye_halo != null and _eye_halo.visible:
		_eye_beam.visible = false; _eye_halo.visible = false
		if _eye_muzzle != null: _eye_muzzle.visible = false
		_eye_impact.visible = false

	# Robo [U] Twin Shoulder Ruby-Beacon Plasma Cannons (Dual-Barrel Hitbox + Target Convergence + Pyro Impacts!)
	if _shoulder_laser_timer > 0.0:
		_shoulder_laser_timer = maxf(0.0, _shoulder_laser_timer - delta)
		var firing_s := (_shoulder_laser_timer > 0.08 and (_volcanic_firing or _shoulder_laser_timer < 1.40) and form == Form.ROBO)
		var fwd_s := -global_transform.basis.z
		var sm_idxs := [_b_muzzle_sh_l, _b_muzzle_sh_r]
		var sm_fall := [Vector3(-18.6, 75.8, -8.5), Vector3(18.6, 75.8, -8.5)]
		var boss_s := _find_primary_boss()
		for si in 2:
			if firing_s:
				var orig_s := _get_bone_world_pos(sm_idxs[si], sm_fall[si]) + fwd_s * 1.4
				var dir_s := fwd_s
				if boss_s != null:
					var to_bs := (boss_s.global_position + Vector3(0.0, 52.0, 0.0)) - orig_s
					if to_bs.length() < 360.0 and to_bs.normalized().dot(fwd_s) > 0.72:
						dir_s = to_bs.normalized()
				var len_s := _compute_volcanic_beam_len(orig_s, dir_s)
				_orient_beam_mesh(_shoulder_beams[si], orig_s, dir_s, len_s, 1.0 + 0.12 * sin(_time * 46.0 + float(si)))
				_orient_beam_mesh(_shoulder_halos[si], orig_s, dir_s, len_s, 1.05 + 0.16 * cos(_time * 38.0 + float(si)))
				_shoulder_impacts[si].visible = len_s < 360.0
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
			for si in 2:
				var os_hit := _get_bone_world_pos(sm_idxs[si], sm_fall[si]) + fwd_s * 1.4
				_apply_beam_damage(os_hit, fwd_s, 125.0, 28.0, "SHOULDER RUBY CANNON!!")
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
			var tgt_r := (boss_r.global_position + Vector3(0.0, 44.0, 0.0)) if (boss_r != null and global_position.distance_to(boss_r.global_position) < 210.0) else (orig_r - global_transform.basis.z * 96.0)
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

	_step_env_physics_vfx(delta)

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
			alert_active = false

	var shift_held := _qa_hold_shift or Input.is_key_pressed(KEY_SHIFT)
	var alt_held := Input.is_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_CTRL)
	var throttle := 0.0; var turn := 0.0; var strafe := 0.0
	var move_locked := (_knockdown_timer > 0.0 or _stagger_timer > 0.45 or _volcanic_firing)
	if not move_locked:
		if Input.is_key_pressed(KEY_W): throttle += 1.0
		if Input.is_key_pressed(KEY_S): throttle -= 1.0
		if form == Form.ROBO and shift_held and (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_D)):
			if Input.is_key_pressed(KEY_A): strafe -= 1.0
			if Input.is_key_pressed(KEY_D): strafe += 1.0
		else:
			if Input.is_key_pressed(KEY_A): turn += 1.0
			if Input.is_key_pressed(KEY_D): turn -= 1.0
		if (absf(throttle) > 0.05 or absf(strafe) > 0.05) and _crouch_active:
			_crouch_active = false
	set_guard_held(shift_held and absf(strafe) < 0.05)

	var max_kmh := float(FORM_SPECS[form]["max_kmh"])
	var sprint_charging := (form == Form.ROBO and alt_held and throttle > 0.1 and not _guard_active)
	if form == Form.CRAWLER and _turbo_active:
		max_kmh = 165.0
	elif form == Form.ROBO and _guard_active:
		max_kmh = 26.0
	elif sprint_charging:
		max_kmh = 104.0
	var max_mps := max_kmh / 3.6
	var is_operating := absf(throttle) > 0.05 or absf(turn) > 0.05 or absf(strafe) > 0.05 or _volcanic_firing or _barrage_shots_left > 0 or _cannon_cd > 0.0

	if form == Form.HQ:
		hp = minf(max_hp, hp + 95.0 * delta)
		volcanic_charge = minf(100.0, volcanic_charge + 20.0 * delta)
		velocity = Vector3.ZERO; speed_kmh = 0.0; _knockback_vel = Vector3.ZERO
	else:
		var turn_rate := 0.78 if form == Form.CRAWLER else 0.90
		rotation.y += turn * turn_rate * delta
		var fwd := -global_transform.basis.z
		var right_v := global_transform.basis.x
		var tgt_vel := fwd * (throttle * max_mps) + right_v * (strafe * (36.0 / 3.6))
		var accel := (4.8 if _turbo_active else 2.6) if form == Form.CRAWLER else (3.4 if sprint_charging else (2.5 if (absf(throttle) > 0.05 or absf(strafe) > 0.05) else 3.6))
		var base_vx := lerpf(velocity.x - _knockback_vel.x, tgt_vel.x, clampf(delta * accel, 0.0, 1.0))
		var base_vz := lerpf(velocity.z - _knockback_vel.z, tgt_vel.z, clampf(delta * accel, 0.0, 1.0))

		# Decay heavy steel-on-asphalt backward knockback skid with horizontal asphalt spark waves!
		if _knockback_vel.length() > 0.35:
			_knockback_vel *= exp(-delta * 2.8)
			_skid_spark_cd -= delta
			if _skid_spark_cd <= 0.0 and form == Form.ROBO:
				_skid_spark_cd = 0.14
				if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -6.5, 0.06, 1.15)
				_spawn_ground_shockwave(global_position + Vector3(0.0, 0.85, 0.0), Color(1.0, 0.74, 0.28), 3.2)
		else:
			_knockback_vel = Vector3.ZERO

		velocity.x = base_vx + _knockback_vel.x
		velocity.z = base_vz + _knockback_vel.z
		velocity.y = 0.0
		move_and_slide()
		global_position.y = 0.0
		var fwd_speed := Vector2(base_vx, base_vz).dot(Vector2(fwd.x, fwd.z))
		var lat_speed := Vector2(base_vx, base_vz).dot(Vector2(right_v.x, right_v.z))
		var fwd_accel := clampf((fwd_speed - _prev_fwd_speed) / maxf(delta, 0.008), -22.0, 22.0)
		var prev_fwd := _prev_fwd_speed
		_prev_fwd_speed = fwd_speed
		# Heavy 12,600-ton emergency heel-dig brake skid when stopping hard from high speed!
		if form == Form.ROBO and fwd_accel < -11.5 and _brake_vent_cd <= 0.0:
			_brake_vent_cd = 1.6
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -7.0, 0.05, 0.92)
			if prev_fwd > 13.5 and throttle <= 0.05 and _combat_anim_timer <= 0.0 and _knockdown_timer <= 0.0 and _stagger_timer <= 0.0 and not _volcanic_firing:
				_combat_anim_timer = 1.28
				_play_robo_anim("AN_DekaBase_Brake_Skid_Stop", 0.12, 1.0, true)
		_move_pitch_inertia = lerpf(_move_pitch_inertia, clampf(fwd_accel * 0.0038, deg_to_rad(-4.0), deg_to_rad(4.0)), clampf(delta * 5.0, 0.0, 1.0))
		_turn_yaw_inertia = lerpf(_turn_yaw_inertia, clampf(turn * deg_to_rad(7.0), deg_to_rad(-7.0), deg_to_rad(7.0)), clampf(delta * 5.0, 0.0, 1.0))
		speed_kmh = Vector2(base_vx, base_vz).length() * 3.6
		# Continuous Crawler twin-track volumetric dust wake + asphalt gravel + bridge rumble!
		if form == Form.CRAWLER and speed_kmh > 16.0:
			_crawler_dust_cd -= delta
			if _crawler_dust_cd <= 0.0:
				_crawler_dust_cd = 0.14 if _turbo_active else 0.28
				var cr_int := 1.45 if _turbo_active else clampf(speed_kmh / 75.0, 0.55, 1.05)
				for sx in [-18.5, 18.5]:
					var tr_p := global_position + global_transform.basis * Vector3(sx, 0.9, 34.0)
					_spawn_dust_debris_cluster(tr_p, 4, 3 if _turbo_active else 1, _turbo_active, cr_int)
				if bridge != null:
					bridge.apply_bridge_impulse(Vector3(randf_range(-0.04, 0.04), -0.10 * cr_int, 0.0), Vector3(0.0, 0.0, randf_range(-2.2, 2.2) * cr_int), false, 0.0)
		if bridge != null and absf(fwd_accel) > 3.5:
			bridge.apply_bridge_impulse(Vector3.ZERO, Vector3(clampf(fwd_accel * 0.42, -8.0, 8.0) * delta * 8.0, 0.0, 0.0), false, 0.0)

		# Crawler Turbo Ram Impact check!
		if form == Form.CRAWLER and speed_kmh > 105.0 and _ram_cd <= 0.0:
			var boss := _find_primary_boss()
			if boss != null and global_position.distance_to(boss.global_position) < 42.0:
				_ram_cd = 4.5
				shake_strength = 0.88
				if sfx:
					sfx.play_mecha_sfx("explosion_giant", 0.2, 0.02)
					sfx.play_mecha_sfx("mecha_punch", 0.0, 0.03)
				boss.apply_hit(580.0, boss.global_position + Vector3(0.0, 26.0, 0.0), fwd, "CRAWLER TURBO RAM IMPACT!!")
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
					var strafe_rate := clampf((absf(lat_speed) * 3.6) / 48.9, 0.72, 1.35)
					_play_robo_anim("AN_DekaBase_Strafe_L" if lat_speed < 0.0 else "AN_DekaBase_Strafe_R", 0.18, strafe_rate)
				elif sprint_charging and speed_kmh > 60.0:
					# Exact Blender STRIDE_METRICS calibrated Sprint Charge (120.8 km/h natural -> zero foot skating!)
					var sprint_rate := clampf(speed_kmh / 120.8, 0.72, 1.35)
					_play_robo_anim("AN_DekaBase_Sprint_Charge", 0.18, sprint_rate)
				elif speed_kmh > 4.5:
					# Exact Blender STRIDE_METRICS calibrated Walk (54.0 km/h) & Walk_Back (48.6 km/h) -> ZERO FOOT SKATING!
					var nat_kmh := 48.6 if fwd_speed < -0.8 else 54.0
					var walk_rate := clampf(speed_kmh / nat_kmh, 0.65, 1.45)
					_play_robo_anim("AN_DekaBase_Walk_Back" if fwd_speed < -0.8 else "AN_DekaBase_Walk", 0.22, walk_rate)
				elif absf(turn) > 0.1:
					_play_robo_anim("AN_DekaBase_Turn_L" if turn > 0.0 else "AN_DekaBase_Turn_R", 0.20, 1.0)
				else:
					_play_robo_anim("AN_DekaBase_Idle_Scan", 0.28, 1.0)
			_step_robo_anim_audio()
			_exterior_root.position.y = lerpf(_exterior_root.position.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			_apply_procedural_head_waist_look(delta)
		else:
			_exterior_root.position.y = lerpf(_exterior_root.position.y, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		volcanic_charge = minf(100.0, volcanic_charge + 6.5 * delta)

	if bridge != null:
		var p_act := "idle"
		if _stagger_timer > 0.0 or _knockdown_timer > 0.0 or shake_strength > 0.45:
			p_act = "impact"
		elif _volcanic_firing or _barrage_shots_left > 0 or _shoulder_laser_timer > 0.0 or _combat_anim_timer > 0.0:
			p_act = "fire"
		elif speed_kmh > 3.0 or absf(turn) > 0.08:
			p_act = "steer"
		elif is_operating:
			p_act = "operate"
		bridge.update_pilot_anim(is_operating, is_first_person and cockpit_cam_mode == CockpitCam.HELM_EYE, p_act)
		bridge.step_bridge(delta, Vector3.ZERO, false, alert_active or _volcanic_firing or _barrage_shots_left > 0)

	# True 3D Damped Spring-Damper Seismic Camera Quake (Weighty 12,600-ton Footstep Drop + Roll Punch + 6-DOF Cockpit Suspension!)
	shake_strength = maxf(0.0, shake_strength - delta * 1.45)
	var sdt := minf(delta, 0.033)
	_cam_quake_vel += (-48.0 * _cam_quake_pos - 7.8 * _cam_quake_vel) * sdt
	_cam_quake_pos = (_cam_quake_pos + _cam_quake_vel * sdt).clamp(Vector3(-2.6, -3.2, -1.8), Vector3(2.6, 2.4, 1.8))
	_cam_quake_roll_vel += (-44.0 * _cam_quake_roll - 7.2 * _cam_quake_roll_vel) * sdt
	_cam_quake_roll = clampf(_cam_quake_roll + _cam_quake_roll_vel * sdt, -3.8, 3.8)
	var s_t := _time * 24.0
	var shk := Vector3(
		sin(s_t) * 0.65 + cos(s_t * 1.71) * 0.35,
		cos(s_t * 0.92) * 0.78 + sin(s_t * 2.13) * 0.22,
		0.0
	) * shake_strength
	_cam_3p_arm.spring_length = lerpf(_cam_3p_arm.spring_length, cam_3p_dist, clampf(delta * 6.0, 0.0, 1.0))
	_cam_3p_pivot.global_rotation = Vector3(cam_pitch, rotation.y + cam_yaw, deg_to_rad(_cam_quake_roll * 0.65))
	_cam_3p.position = shk * 1.05 + _cam_quake_pos
	var want_m_fov := 68.0 + (5.5 if _turbo_active else (4.0 if _volcanic_firing else (3.5 if _cur_robo_anim == &"AN_DekaBase_Sprint_Charge" else 0.0)))
	_cam_3p.fov = lerpf(_cam_3p.fov, want_m_fov, clampf(delta * 5.5, 0.0, 1.0))
	if bridge != null:
		var bq_p := bridge.get_quake_cam_offset()
		var bq_r := bridge.get_quake_cam_rot_rad()
		bridge.cam_1p_helm.position = Vector3(0.0, 1.46, -0.34) + shk * 0.022 + bq_p
		bridge.cam_1p_helm.rotation = Vector3(deg_to_rad(-2.5) + _cockpit_look_pitch + bq_r.x, _cockpit_look_yaw + bq_r.y, bq_r.z)
		bridge.cam_1p_cmd.position = Vector3(0.88, 1.48, 0.88) + shk * 0.020 + bq_p * 0.90
		bridge.cam_1p_cmd.rotation = Vector3(deg_to_rad(-7.0) + _cockpit_look_pitch * 0.35 + bq_r.x * 0.85, deg_to_rad(27.0) + _cockpit_look_yaw * 0.35 + bq_r.y * 0.65, bq_r.z * 0.90)


func _orient_beam_mesh(mesh_node: MeshInstance3D, start_w: Vector3, dir_w: Vector3, length: float, rad_scale: float) -> void:
	if mesh_node == null:
		return
	var nd := dir_w.normalized()
	mesh_node.visible = true
	mesh_node.global_position = start_w + nd * (length * 0.5)
	mesh_node.look_at(start_w + nd * (length + 10.0), Vector3.UP)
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

	# Zero-drift additive pose rotation on vertical bones (glTF +Y up, +X left -> +Y yaw = LEFT, -X pitch = LOOK UP!)
	_apply_bone_look_delta(_b_waist, Quaternion(Vector3.UP, _proc_waist_yaw) * Quaternion(Vector3.RIGHT, -_proc_waist_pitch), "waist")
	_apply_bone_look_delta(_b_neck, Quaternion(Vector3.UP, _proc_head_yaw * 0.28) * Quaternion(Vector3.RIGHT, -_proc_head_pitch * 0.34), "neck")
	_apply_bone_look_delta(_b_head, Quaternion(Vector3.UP, _proc_head_yaw * 0.72) * Quaternion(Vector3.RIGHT, -_proc_head_pitch * 0.66), "head")


func _compute_volcanic_beam_len(start_p: Vector3 = Vector3.ZERO, fwd: Vector3 = Vector3.ZERO) -> float:
	if start_p == Vector3.ZERO:
		start_p = global_position + Vector3(0.0, 63.5, 0.0)
	if fwd == Vector3.ZERO:
		fwd = -global_transform.basis.z
	var best := 370.0
	for node in get_tree().get_nodes_in_group("training_dummies"):
		if not (node is TrainingDummy) or (node as TrainingDummy).is_ko:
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
	for grp in ["training_dummies", "alienizer_enemies"]:
		for node in get_tree().get_nodes_in_group(grp):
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
	return bridge.cam_1p_helm if cockpit_cam_mode == CockpitCam.HELM_EYE else bridge.cam_1p_cmd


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
		"volcanic_charge": volcanic_charge,
		"speed_kmh": _qa_speed_kmh_override if _qa_speed_kmh_override >= 0.0 else speed_kmh,
		"is_first_person": is_first_person,
		"cockpit_cam": "MẮT LÁI (HELM)" if cockpit_cam_mode == CockpitCam.HELM_EYE else "GHẾ CHỈ HUY (EP44)",
		"alert_active": alert_active,
		"volcanic_firing": _volcanic_firing or _barrage_shots_left > 0,
		"pilot_clip": String(_cur_robo_anim) if (form == Form.ROBO and _cur_robo_anim != &"") else (bridge.pilot_cur_clip if bridge != null else "-"),
		"auto_turret": auto_turret_enabled,
		"in_cutin": (transform_director != null and (bool(transform_director.active) or bool(transform_director._qa_freeze_beat0))),
		"skills": get_skill_bar_status(),
	}
