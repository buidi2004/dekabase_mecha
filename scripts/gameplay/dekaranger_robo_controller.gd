class_name DekarangerRoboController
extends CharacterBody3D
## Playable & AI-Wingman 45.0m Dekaranger Robo (Delta Squad Megazord — 5 PatMachines Combiner)
## Canon 1:1 Scale vs DekaBase: 45.0m (50.85% of 88.5m DekaBase Robo · 66.2% of 68.0m DekaBase HQ!)
## Armed with 36.0m Judgment Sword (Right Hand) & 12.6m Signal Cannon (Left Hand)
## - Full Playable Mode ([4] / [E] near plaza / Top Dock): Agile 115 km/h Sprint, 3-Hit Sword Combo, Signal Cannon, Spin Kick, PatArmor Flash, Guard/Parry, JUSTICE FLASH!
## - Wingman AI Mode ([Shift+4]): Autonomous flanking & boss support alongside 88.5m DekaBase Robo / DekaMaster!

signal voice_line_triggered(speaker: String, text: String)
signal mecha_damage_taken(dmg: float, label: String)
signal ground_quake_impulse(origin: Vector3, intensity: float)
signal cinema_beat_triggered(wash_col: Color, wash_strength: float, sky_dim: float, hold_s: float, bloom_boost: float, letterbox: bool)

const GLB_PATH := "res://assets/models/dekaranger_robo.glb"
const SH_LASER_BEAM := preload("res://shaders/tokusatsu_laser_beam.gdshader")
const SH_DUST_CLOUD := preload("res://shaders/tokusatsu_dust_cloud.gdshader")
const SH_SPARK := preload("res://shaders/tokusatsu_spark.gdshader")
const SH_ARC_BOLT := preload("res://shaders/patstriker_arc_bolt.gdshader")
const PARK_POS := Vector3(48.0, 0.0, -14.0)
const PARK_YAW := deg_to_rad(18.0)
# Wide Megalo City boulevard circuit for peaceful Unmanned Patrol AI (clear of Bay & HQ!)
const AI_PATROL_ROUTE: Array[Vector3] = [
	Vector3(    0.0, 0.0,   -68.0),
	Vector3(    0.0, 0.0,  -365.0),
	Vector3(    0.0, 0.0, -1080.0),  # Megalo North outer plain
	Vector3( -620.0, 0.0, -1080.0),  # NW highway sweep
	Vector3(-1060.0, 0.0,  -760.0),  # West Industrial north
	Vector3(-1060.0, 0.0,  -260.0),  # West Industrial south
	Vector3( -210.0, 0.0,  -175.0),
	Vector3( -210.0, 0.0,   -62.0),
	Vector3(  175.0, 0.0,   -62.0),
	Vector3(  175.0, 0.0,  -250.0),
	Vector3(  680.0, 0.0,  -420.0),  # East central boulevard
	Vector3(  680.0, 0.0, -1080.0),  # NE outer plain return
]
const AI_PATROL_ROUTE_NEO: Array[Vector3] = [
	Vector3(   0.0, 0.0,  -180.0),   # Central Grand Avenue South
	Vector3(   0.0, 0.0,  -640.0),   # Central Grand Avenue North
	Vector3(-920.0, 0.0,  -640.0),   # West Grand Cross
	Vector3(-920.0, 0.0, -1120.0),   # NW Outer Ring
	Vector3(   0.0, 0.0, -1120.0),   # North Outer Ring
	Vector3( 920.0, 0.0, -1120.0),   # NE Outer Ring
	Vector3( 920.0, 0.0,  -640.0),   # East Grand Cross
	Vector3(   0.0, 0.0,  -640.0),   # Central Grand Avenue Hub
]

var is_piloted := false
var is_neo_city: bool = false
var combined_active := false
var ai_wingman_enabled := false
var unmanned_ai_enabled := false
var is_first_person := false
var alert_active := false
var sfx: SpdSfxEngine = null

var hp := 6800.0
var max_hp := 6800.0
var justice_charge := 100.0 # 0..100 Ultimate Gauge (JUSTICE FLASH! ready >= 40%)
var speed_kmh := 0.0

var cam_yaw := 0.0
# Low-angle 35mm Toei hero tilt (-6.5 deg negated -> +6.5 deg looking UP at 45m Megazord with full head-to-boot clearance!)
var cam_pitch := deg_to_rad(-6.5)
var cam_dist := 64.0
var _cam_yaw_vis := 0.0
var _cam_pitch_vis := deg_to_rad(-6.5)
var _cam_orbit_idle_t := 0.0
var _finisher_cam_blend := 0.0
var _hit_stop_t := 0.0
var _fx_bounce_lights: Array[Dictionary] = []
var _fx_bounce_idx := 0
var cam_left_shoulder := false
var shake_strength := 0.0
var user_fov_offset := 0.0
var user_shake_scale := 1.0
var _guard_pulse_t := 0.0


func pulse_guard_shield(dur: float = 1.25) -> void:
	_guard_pulse_t = maxf(_guard_pulse_t, dur)
# 4,600-ton Heavy Agile Titan Locomotion Inertia, Ballistic Thruster-Jump, Suspension & Seismic Camera!
var _turn_ang_vel := 0.0
var _step_side := 1.0
var _cam_drop_y := 0.0
var _cam_drop_vel := 0.0
var _cam_roll_deg := 0.0
var _cam_roll_vel := 0.0
var _prev_vel_world := Vector3.ZERO
var _momentum_vel := Vector2.ZERO
var _prev_fwd_speed := 0.0
var _vert_vel := 0.0
var _is_airborne := false
var _jump_cd := 0.0
var _air_peak_y := 0.0
var _brake_skid_cd := 0.0
var _wall_impact_cd := 0.0
var _titan_collide_cd := 0.0
var _chassis_heave_y := 0.0
var _chassis_heave_vel := 0.0
var _chassis_pitch := 0.0
var _chassis_pitch_vel := 0.0
var _chassis_roll := 0.0
var _chassis_roll_vel := 0.0
var _cam_lag_dist := 0.0
var _qa_sim_throttle := 0.0
var _qa_sim_turn := 0.0
var _qa_sim_sprint := false
var _last_wall_impact_speed := 0.0
var _last_titan_sep_count := 0
var _grp_dummies_cache: Array[Node] = []
var _grp_mechas_cache: Array[Node] = []
var _grp_cache_t := -10.0
var _grp_enemies_cache: Array[Node] = []
var _grp_enemies_t := -10.0
var _target_miss_t := -10.0

# Combat states & cooldowns
var _combo_idx := 0
var _combo_reset_t := 0.0
var _combat_anim_t := 0.0
var _cannon_cd := 0.0
var _kick_cd := 0.0
var _flash_cd := 0.0
var _wapper_cd := 0.0
var _barrier_cd := 0.0
var _wapper_active_t := 0.0
var _wapper_target: Node3D = null
var _stop_barrier_t := 0.0
var _wapper_root: Node3D = null
var _wapper_ring_a: MeshInstance3D = null
var _wapper_ring_b: MeshInstance3D = null
var _wapper_beam: MeshInstance3D = null
var _stop_dome: MeshInstance3D = null
var _guard_active := false
var _guard_press_t := -10.0
var _rmb_was_held := false
var _stagger_t := 0.0
var _knockdown_t := 0.0
var poise := 100.0
var max_poise := 100.0
var _poise_regen_delay := 0.0
var _knockdown_immunity_t := 0.0
var _ultimate_active := false
var _time := 0.0
var qa_pose_locked := false

# Frame-exact animation cue scheduler (locked to baked 30fps dekaranger_robo.glb timings!)
var _cur_anim := &""
var _anim_name_cache: Dictionary = {}
var _prev_anim_pos := -1.0
var _pending_sword_hit := 0 # 1/2/3 = combo hit, 4 = justice slash 1, 5 = justice slash 2
var _pending_sword_t := 0.0
var _pending_cannon_shots: Array[float] = []
var _pending_kick := false
var _pending_flash := false
var _pending_jf_charge := false
var _pending_jf_s1 := false
var _pending_jf_s2 := false
var _sword_trail_active := false
var _sword_trail_gold := false
var _prev_sword_tip := Vector3.ZERO
var _trail_cd := 0.0

# Wingman & Unmanned Auto-AI state
var _ai_think_t := 0.0
var _ai_strafe_dir := 1.0
var _ai_patrol_wp_idx := 0
var _ai_guard_t := 0.0
var _ai_turn_cmd := 0.0
var _ai_mode_label := "TRỰC CHIẾN"
# Utility tactical brain memory (autonomous wingman only)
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
var _ai_label_hold_t := 0.0
var ai_ally_mecha: Node3D = null
var _cached_boss: TrainingDummy = null
var _knockback_vel := Vector3.ZERO
var _ai_ray_query: PhysicsRayQueryParameters3D = null
var _ai_ray_excl: Array[RID] = []

# Scene & skeleton nodes
var _visual_root: Node3D
var _body_col: CollisionShape3D
var _glb_inst: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _bone_sword := -1
var _bone_sword_tip := -1
var _bone_muzzle := -1
var _bone_flash := -1
var _bone_head := -1

var _cam_pivot: Node3D
var _cam_arm: SpringArm3D
var _cam_3p: Camera3D
var _cam_1p: Camera3D
var cockpit: DekarangerRoboCockpit
var _body_mesh: MeshInstance3D
var _park_ring: MeshInstance3D
var env_night_factor := 0.0
var police_overdrive := false
var _police_rig: SpdPoliceLightKit.PoliceLightRig = null

# Pooled lightweight VFX resources
var _fx_root: Node3D
var _active_bolts: Array[Dictionary] = []
var _active_vfx: Array[Dictionary] = []
var _mesh_bolt: ArrayMesh
var _mesh_ring: TorusMesh
var _mesh_slash: BoxMesh
var _mesh_crescent: ArrayMesh
var _mesh_flash_sph: SphereMesh
var _mat_bolt_red: ShaderMaterial
var _mat_bolt_cyan: ShaderMaterial
var _mat_core_red: StandardMaterial3D
var _mat_core_cyan: StandardMaterial3D
var _mat_slash_cyan: StandardMaterial3D
var _mat_slash_gold: StandardMaterial3D
var _mat_flash_white: StandardMaterial3D
var _mat_beam_gold: ShaderMaterial
# Real 2004 Toei TV Show VFX Pools for Dekaranger Robo 45m:
#   - 6 Zero-Alloc GPU MultiMesh Pools (Fuller's Earth Dust, Dry-Ice CO2 Steam, Gasoline Pyro, Oily Black Soot, Titanium Squib Sparks, Rubble!)
#   - Twin Fluted Coral-Pink Vernier Thrusters (`crwl_040.jpg`), PatArmor Twin Blinding Searchlight Shafts (`lfel_012.jpg`),
#     Signal Cannon Magenta Bloom + Tri-Signal Bolts (`crwl_052.jpg`), Sword Cyan Energy Wave (`crwl_055.jpg`),
#     Chest Crimson Anamorphic Patlamp Bar (`lfel_077.jpg`) & High-Voltage Armor Electric Arcs (`ep49/e_038.jpg`)!
var _mat_bolt_yellow: ShaderMaterial
var _mat_core_yellow: StandardMaterial3D
var _mat_magenta_bloom: ShaderMaterial
var _mat_wave_cyan: ShaderMaterial
var _mat_flash_glint: ShaderMaterial
var _pool_vfx_trail: Array[MeshInstance3D] = []
var _pool_vfx_ring: Array[MeshInstance3D] = []
var _pool_vfx_crescent: Array[MeshInstance3D] = []
var _pool_vfx_sphere: Array[MeshInstance3D] = []
var _pool_bolts: Array[Dictionary] = []
var _mm_dust: MultiMeshInstance3D
var _mm_steam: MultiMeshInstance3D
var _mm_pyro: MultiMeshInstance3D
var _mm_soot: MultiMeshInstance3D
var _mm_sparks: MultiMeshInstance3D
var _mm_debris: MultiMeshInstance3D
var _dust_list: Array[Dictionary] = []
var _steam_list: Array[Dictionary] = []
var _pyro_list: Array[Dictionary] = []
var _soot_list: Array[Dictionary] = []
var _sparks_list: Array[Dictionary] = []
var _debris_list: Array[Dictionary] = []
var _thruster_cones: Array[MeshInstance3D] = []
var _patarmor_flood_cones: Array[MeshInstance3D] = []
var _patarmor_flood_bar: MeshInstance3D
var _patarmor_flood_t := 0.0
var _chest_anamorphic_bar: MeshInstance3D
var _electric_arcs: Array[Dictionary] = []
var _cannon_shot_seq := 0


func _ready() -> void:
	add_to_group("giant_mechas")
	collision_layer = 2
	collision_mask = 1
	safe_margin = 0.08
	max_slides = 6
	floor_max_angle = deg_to_rad(35.0)
	wall_min_slide_angle = deg_to_rad(10.0)
	position = PARK_POS
	rotation.y = PARK_YAW

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 9.5
	cap.height = 44.0
	col.shape = cap
	col.position = Vector3(0.0, 22.0, 0.0)
	add_child(col)
	_body_col = col

	_fx_root = Node3D.new()
	_fx_root.name = "DekaRobo_VfxRoot"
	_fx_root.top_level = true
	add_child(_fx_root)
	_init_vfx_pool()

	_visual_root = Node3D.new()
	_visual_root.name = "DekaRobo_45m_Visual"
	add_child(_visual_root)
	_load_model()
	_build_cameras()
	_build_park_beacon()

	_play_anim("AN_DekaRobo_Idle_Ready", 0.0, 1.0)
	set_piloted(false)
	set_combined_active(false, PARK_POS, PARK_YAW, false)


func _build_plasma_bolt_mesh() -> ArrayMesh:
	## Tapered Toei Tokusatsu Plasma Spear oriented along -Z (UV.y = 0..1 along length for Fresnel plasma shader!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS := 14
	const RINGS := 5
	var z_pts := [-7.5, -4.2, 0.0, 4.5, 7.5]
	var r_pts := [0.06, 1.15, 0.92, 0.48, 0.04]
	var v_pts := [0.02, 0.24, 0.52, 0.80, 0.98]
	for ri in range(RINGS - 1):
		for si in range(SEGS):
			var a0 := TAU * float(si) / float(SEGS)
			var a1 := TAU * float(si + 1) / float(SEGS)
			var u0 := float(si) / float(SEGS)
			var u1 := float(si + 1) / float(SEGS)
			var n0 := Vector3(cos(a0), sin(a0), 0.55).normalized()
			var n1 := Vector3(cos(a1), sin(a1), 0.55).normalized()
			var p00 := Vector3(n0.x * r_pts[ri], n0.y * r_pts[ri], z_pts[ri])
			var p10 := Vector3(n1.x * r_pts[ri], n1.y * r_pts[ri], z_pts[ri])
			var p01 := Vector3(n0.x * r_pts[ri + 1], n0.y * r_pts[ri + 1], z_pts[ri + 1])
			var p11 := Vector3(n1.x * r_pts[ri + 1], n1.y * r_pts[ri + 1], z_pts[ri + 1])
			st.set_normal(n0); st.set_uv(Vector2(u0, v_pts[ri])); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, v_pts[ri])); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u1, v_pts[ri + 1])); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v_pts[ri])); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, v_pts[ri + 1])); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v_pts[ri + 1])); st.add_vertex(p01)
	return st.commit()


func _build_crescent_slash_mesh() -> ArrayMesh:
	## Razor-tapered 3D Curved Tokusatsu Energy Crescent Blade (zero flat rectangular planks, silky Fresnel glow!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS := 18
	for i in range(SEGS):
		var t0 := float(i) / float(SEGS)
		var t1 := float(i + 1) / float(SEGS)
		var pts0 := _crescent_slice(t0)
		var pts1 := _crescent_slice(t1)
		# Two sloped ribbon halves (inner->ridge & ridge->outer) give rich 3D Fresnel core along the center spine!
		for h in 2:
			var a0: Vector3 = pts0[h]
			var b0: Vector3 = pts0[h + 1]
			var a1: Vector3 = pts1[h]
			var b1: Vector3 = pts1[h + 1]
			var na: Vector3 = pts0[h + 3]
			var nb: Vector3 = pts0[h + 4]
			var na1: Vector3 = pts1[h + 3]
			var nb1: Vector3 = pts1[h + 4]
			var ua := 0.0 if h == 0 else 0.5
			var ub := 0.5 if h == 0 else 1.0
			st.set_normal(na);  st.set_uv(Vector2(ua, t0)); st.add_vertex(a0)
			st.set_normal(nb);  st.set_uv(Vector2(ub, t0)); st.add_vertex(b0)
			st.set_normal(nb1); st.set_uv(Vector2(ub, t1)); st.add_vertex(b1)
			st.set_normal(na);  st.set_uv(Vector2(ua, t0)); st.add_vertex(a0)
			st.set_normal(nb1); st.set_uv(Vector2(ub, t1)); st.add_vertex(b1)
			st.set_normal(na1); st.set_uv(Vector2(ua, t1)); st.add_vertex(a1)
	return st.commit()


func _crescent_slice(t: float) -> Array:
	var ang := lerpf(deg_to_rad(-64.0), deg_to_rad(64.0), t)
	var taper := pow(sin(PI * t), 0.72)
	var r_in := 17.0
	var r_mid := r_in + 3.2 * taper
	var r_out := r_in + 7.2 * taper
	var x_in := sin(ang) * r_in;   var z_in := -(cos(ang) * r_in - r_in * 0.72)
	var x_mid := sin(ang) * r_mid; var z_mid := -(cos(ang) * r_mid - r_in * 0.72)
	var x_out := sin(ang) * r_out; var z_out := -(cos(ang) * r_out - r_in * 0.72)
	var ridge_y := 1.45 * taper
	var p_in := Vector3(x_in, 0.0, z_in)
	var p_mid := Vector3(x_mid, ridge_y, z_mid)
	var p_out := Vector3(x_out, 0.0, z_out)
	var n_in := Vector3(sin(ang) * 0.45, 0.55, 0.70).normalized()
	var n_mid := Vector3(0.0, 0.96, 0.28).normalized()
	var n_out := Vector3(sin(ang) * 0.50, 0.45, -0.74).normalized()
	return [p_in, p_mid, p_out, n_in, n_mid, n_out]


func _mk_plasma_mat(core: Color, edge: Color, en: float = 5.0, sharp: float = 2.6) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SH_LASER_BEAM
	sm.set_shader_parameter("core_color", core)
	sm.set_shader_parameter("edge_color", edge)
	sm.set_shader_parameter("energy", en)
	sm.set_shader_parameter("core_sharpness", sharp)
	sm.set_shader_parameter("scroll_speed", 16.0)
	sm.set_shader_parameter("alpha_scale", 0.96)
	return sm


func _init_vfx_pool() -> void:
	_mesh_bolt = _build_plasma_bolt_mesh()
	_mesh_crescent = _build_crescent_slash_mesh()
	_mesh_ring = TorusMesh.new(); _mesh_ring.inner_radius = 0.76; _mesh_ring.outer_radius = 1.0; _mesh_ring.rings = 24; _mesh_ring.ring_segments = 8
	_mesh_slash = BoxMesh.new(); _mesh_slash.size = Vector3(0.7, 1.4, 1.0)
	_mesh_flash_sph = SphereMesh.new(); _mesh_flash_sph.radius = 1.0; _mesh_flash_sph.height = 2.0; _mesh_flash_sph.radial_segments = 18; _mesh_flash_sph.rings = 10

	_mat_bolt_red = _mk_plasma_mat(Color(1.0, 0.96, 0.86), Color(1.0, 0.16, 0.10), 5.6, 2.2)
	_mat_bolt_cyan = _mk_plasma_mat(Color(0.92, 1.0, 1.0), Color(0.14, 0.88, 1.0), 5.2, 2.2)
	_mat_core_red = _mk_em(Color(1.0, 0.92, 0.78, 0.96), 7.8, true)
	_mat_core_cyan = _mk_em(Color(0.86, 0.98, 1.0, 0.96), 7.2, true)
	_mat_beam_gold = _mk_plasma_mat(Color(1.0, 0.99, 0.86), Color(1.0, 0.62, 0.08), 5.6, 2.2)
	_mat_slash_cyan = _mk_em(Color(0.28, 0.94, 1.0, 0.85), 4.2, true)
	_mat_slash_gold = _mk_em(Color(1.0, 0.88, 0.22, 0.92), 6.2, true)
	_mat_flash_white = _mk_em(Color(0.86, 0.96, 1.0, 0.62), 4.8, true)
	_mat_bolt_yellow = _mk_plasma_mat(Color(1.0, 0.99, 0.86), Color(1.0, 0.78, 0.08), 5.8, 2.2)
	_mat_core_yellow = _mk_em(Color(1.0, 0.96, 0.76, 0.98), 8.2, true)
	_mat_wave_cyan = _mk_plasma_mat(Color(1.0, 1.0, 1.0), Color(0.24, 0.94, 1.0), 7.4, 2.0)
	_mat_magenta_bloom = ShaderMaterial.new(); _mat_magenta_bloom.shader = SH_SPARK
	_mat_magenta_bloom.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0, 1.0))
	_mat_magenta_bloom.set_shader_parameter("tail_color", Color(1.0, 0.28, 0.85, 1.0))
	_mat_magenta_bloom.set_shader_parameter("hdr_energy", 14.0)
	_mat_magenta_bloom.set_shader_parameter("radial_fresnel", 2.0)
	_mat_magenta_bloom.set_shader_parameter("fade_alpha", 1.0)
	_mat_flash_glint = ShaderMaterial.new(); _mat_flash_glint.shader = SH_SPARK
	_mat_flash_glint.set_shader_parameter("core_color", Color(1.0, 1.0, 0.98, 1.0))
	_mat_flash_glint.set_shader_parameter("tail_color", Color(1.0, 0.96, 0.72, 1.0))
	_mat_flash_glint.set_shader_parameter("hdr_energy", 8.2)
	_mat_flash_glint.set_shader_parameter("radial_fresnel", 3.2)
	_mat_flash_glint.set_shader_parameter("fade_alpha", 0.68)

	# Zero-Allocation Combat VFX Node Pools (eliminates mid-battle MeshInstance3D.new()/ShaderMaterial.new()/queue_free() spikes!)
	for _ti in 24:
		var tr_m := MeshInstance3D.new()
		tr_m.mesh = _mesh_slash; tr_m.material_override = _mat_slash_cyan
		tr_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tr_m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; tr_m.visible = false
		_fx_root.add_child(tr_m); _pool_vfx_trail.append(tr_m)
	for _ri in 12:
		var rg_m := MeshInstance3D.new()
		rg_m.mesh = _mesh_ring; rg_m.material_override = _mat_slash_cyan
		rg_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rg_m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; rg_m.visible = false
		_fx_root.add_child(rg_m); _pool_vfx_ring.append(rg_m)
	for _ci in 8:
		var cr_m := MeshInstance3D.new()
		cr_m.mesh = _mesh_crescent; cr_m.material_override = _mat_beam_gold
		cr_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cr_m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; cr_m.visible = false
		_fx_root.add_child(cr_m); _pool_vfx_crescent.append(cr_m)
	for _si in 10:
		var sp_n := MeshInstance3D.new()
		sp_n.mesh = _mesh_flash_sph; sp_n.material_override = _mat_flash_glint
		sp_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sp_n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; sp_n.visible = false
		_fx_root.add_child(sp_n); _pool_vfx_sphere.append(sp_n)
	for _bi in 10:
		var b_root := Node3D.new()
		b_root.visible = false
		_fx_root.add_child(b_root)
		var b_sheath := MeshInstance3D.new()
		b_sheath.mesh = _mesh_bolt; b_sheath.material_override = _mat_bolt_red
		b_sheath.scale = Vector3(1.95, 1.95, 1.85)
		b_sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b_sheath.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		b_root.add_child(b_sheath)
		var b_core := MeshInstance3D.new()
		b_core.mesh = _mesh_bolt; b_core.material_override = _mat_core_red
		b_core.scale = Vector3(0.90, 0.90, 1.45)
		b_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b_core.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		b_root.add_child(b_core)
		_pool_bolts.append({"root": b_root, "sheath": b_sheath, "core": b_core})

	# 6 Zero-Alloc GPU MultiMesh Practical Tokusatsu VFX Pools (Dust, CO2 Steam, Napalm Pyro, Black Diesel Soot, Titanium Sparks, Concrete Rubble!)
	var puff_m := SphereMesh.new(); puff_m.radius = 2.6; puff_m.height = 5.2; puff_m.radial_segments = 12; puff_m.rings = 7
	var nl := GlbLoaderUtil.get_noise_lut_rg8()
	var m_dust := ShaderMaterial.new(); m_dust.shader = SH_DUST_CLOUD
	m_dust.set_shader_parameter("noise_lut", nl); m_dust.set_shader_parameter("top_color", Color(0.82, 0.78, 0.68, 0.82))
	m_dust.set_shader_parameter("shadow_color", Color(0.30, 0.28, 0.24, 0.86)); m_dust.set_shader_parameter("soft_depth_m", 2.8)
	m_dust.set_shader_parameter("noise_scale", 0.24); m_dust.set_shader_parameter("billow_speed", 0.85)
	_mm_dust = _mk_mm(puff_m, m_dust, 48, true)

	var m_steam := ShaderMaterial.new(); m_steam.shader = SH_DUST_CLOUD
	m_steam.set_shader_parameter("noise_lut", nl); m_steam.set_shader_parameter("top_color", Color(0.90, 0.94, 0.96, 0.82))
	m_steam.set_shader_parameter("shadow_color", Color(0.52, 0.58, 0.62, 0.84)); m_steam.set_shader_parameter("soft_depth_m", 2.6)
	m_steam.set_shader_parameter("noise_scale", 0.22); m_steam.set_shader_parameter("billow_speed", 1.15)
	_mm_steam = _mk_mm(puff_m, m_steam, 40, true)

	var m_pyro := ShaderMaterial.new(); m_pyro.shader = SH_DUST_CLOUD
	m_pyro.set_shader_parameter("noise_lut", nl); m_pyro.set_shader_parameter("top_color", Color(1.0, 0.62, 0.16, 0.95))
	m_pyro.set_shader_parameter("shadow_color", Color(0.46, 0.11, 0.02, 0.97)); m_pyro.set_shader_parameter("ember_color", Color(1.0, 0.88, 0.42, 1.0))
	m_pyro.set_shader_parameter("ember_strength", 1.85); m_pyro.set_shader_parameter("soft_depth_m", 2.8)
	m_pyro.set_shader_parameter("noise_scale", 0.30); m_pyro.set_shader_parameter("billow_speed", 1.9)
	_mm_pyro = _mk_mm(puff_m, m_pyro, 44, true)

	var m_soot := ShaderMaterial.new(); m_soot.shader = SH_DUST_CLOUD
	m_soot.set_shader_parameter("noise_lut", nl); m_soot.set_shader_parameter("top_color", Color(0.18, 0.15, 0.13, 0.94))
	m_soot.set_shader_parameter("shadow_color", Color(0.04, 0.03, 0.03, 0.97)); m_soot.set_shader_parameter("ember_color", Color(1.0, 0.34, 0.05, 1.0))
	m_soot.set_shader_parameter("ember_strength", 0.42); m_soot.set_shader_parameter("soft_depth_m", 3.2)
	m_soot.set_shader_parameter("noise_scale", 0.19); m_soot.set_shader_parameter("billow_speed", 1.15)
	_mm_soot = _mk_mm(puff_m, m_soot, 44, true)

	var sp_m := BoxMesh.new(); sp_m.size = Vector3(0.45, 0.45, 4.8)
	var m_sp := ShaderMaterial.new(); m_sp.shader = SH_SPARK
	m_sp.set_shader_parameter("core_color", Color(1.0, 0.99, 0.92, 1.0))
	m_sp.set_shader_parameter("tail_color", Color(1.0, 0.58, 0.10, 1.0))
	m_sp.set_shader_parameter("hdr_energy", 13.5); m_sp.set_shader_parameter("fade_alpha", 1.0)
	_mm_sparks = _mk_mm(sp_m, m_sp, 64, false)

	var deb_m := BoxMesh.new(); deb_m.size = Vector3(1.15, 0.85, 1.25)
	var m_deb := StandardMaterial3D.new(); m_deb.albedo_color = Color(0.28, 0.27, 0.25); m_deb.roughness = 0.92
	_mm_debris = _mk_mm(deb_m, m_deb, 40, false)

	# Real Toei `crwl_040.jpg` Twin Fluted Pale-Pink/White -> Coral-Crimson Vernier Thruster Cones!
	var m_thr := _mk_plasma_mat(Color(1.0, 0.88, 0.90), Color(1.0, 0.22, 0.34), 6.5, 2.2)
	var thr_c := CylinderMesh.new(); thr_c.top_radius = 2.4; thr_c.bottom_radius = 0.35; thr_c.height = 12.5; thr_c.radial_segments = 14
	for sx_t in [-5.8, 5.8]:
		var tc := MeshInstance3D.new(); tc.mesh = thr_c; tc.material_override = m_thr; tc.visible = false
		tc.position = Vector3(sx_t, 15.0, 7.2); tc.rotation_degrees = Vector3(24.0, 0.0, 0.0)
		tc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(tc); _thruster_cones.append(tc)

	# Real Toei `lfel_012.jpg` PatArmor Twin Feathered Volumetric Floodlight Searchlight Shafts (open-ended cylinder -> ZERO circular white cap blob!)
	var m_fl := _mk_plasma_mat(Color(1.0, 1.0, 0.96), Color(1.0, 0.95, 0.68), 2.6, 2.8)
	m_fl.set_shader_parameter("alpha_scale", 0.28)
	var fl_c := CylinderMesh.new()
	fl_c.top_radius = 1.1; fl_c.bottom_radius = 8.2; fl_c.height = 68.0; fl_c.radial_segments = 18
	fl_c.cap_top = false; fl_c.cap_bottom = false
	for sx_f in [-4.0, 4.0]:
		var fc := MeshInstance3D.new(); fc.mesh = fl_c; fc.material_override = m_fl; fc.visible = false
		fc.position = Vector3(sx_f, 34.5, -42.0); fc.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		fc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; fc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(fc); _patarmor_flood_cones.append(fc)
	var m_fbar := ShaderMaterial.new(); m_fbar.shader = SH_SPARK
	m_fbar.set_shader_parameter("core_color", Color(1.0, 1.0, 0.98, 1.0))
	m_fbar.set_shader_parameter("tail_color", Color(1.0, 0.96, 0.72, 1.0))
	m_fbar.set_shader_parameter("hdr_energy", 15.5); m_fbar.set_shader_parameter("fade_alpha", 1.0)
	var fbm := BoxMesh.new(); fbm.size = Vector3(46.0, 1.15, 0.80)
	_patarmor_flood_bar = MeshInstance3D.new(); _patarmor_flood_bar.mesh = fbm; _patarmor_flood_bar.material_override = m_fbar
	_patarmor_flood_bar.position = Vector3(0.0, 34.5, -9.2); _patarmor_flood_bar.visible = false
	_patarmor_flood_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _patarmor_flood_bar.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_patarmor_flood_bar)

	# Real Toei `ep49/e_038.jpg` High-Voltage 3D Armor Electric Arc Pool (10 pre-allocated cards, 0 allocs!)
	var arc_q := QuadMesh.new(); arc_q.size = Vector2(14.0, 4.2)
	for ai in 10:
		var am := ShaderMaterial.new(); am.shader = SH_ARC_BOLT
		am.set_shader_parameter("arc_core", Vector3(0.98, 1.0, 1.0))
		am.set_shader_parameter("arc_glow", Vector3(0.28, 0.58, 1.0))
		am.set_shader_parameter("intensity", 2.0); am.set_shader_parameter("seed", float(ai + 1) * 3.17)
		var ami := MeshInstance3D.new(); ami.mesh = arc_q; ami.material_override = am
		ami.visible = false; ami.top_level = true
		ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ami.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(ami)
		_electric_arcs.append({"node": ami, "mat": am, "t": 0.0, "dur": 0.0, "local_off": Vector3.ZERO})

	# 2 Pooled Shadowless Dynamic Pyro, Magenta Signal Cannon & PatArmor Bounce OmniLights!
	for _li in 2:
		var bl := OmniLight3D.new()
		bl.shadow_enabled = false
		bl.omni_attenuation = 1.45
		bl.omni_range = 125.0
		bl.light_energy = 0.0
		bl.top_level = true
		bl.visible = false
		add_child(bl)
		_fx_bounce_lights.append({"light": bl, "t": 0.0, "dur": 0.0, "base_e": 0.0, "bb": false})

	# Pre-Allocated Zero-Alloc VFX for [G] GYRO WAPPER (#02 Left Leg) & [U] PATSIGNALER STOP BARRIER (#05 Left Arm)!
	_wapper_root = Node3D.new()
	_wapper_root.top_level = true
	_wapper_root.visible = false
	add_child(_wapper_root)
	var wr_m := TorusMesh.new(); wr_m.inner_radius = 0.85; wr_m.outer_radius = 1.0; wr_m.rings = 28; wr_m.ring_segments = 10
	var wr_gold := _mk_em(Color(1.0, 0.84, 0.22, 0.92), 6.0, true)
	var wr_cyan := _mk_em(Color(0.22, 0.94, 1.0, 0.92), 5.8, true)
	_wapper_ring_a = MeshInstance3D.new(); _wapper_ring_a.mesh = wr_m; _wapper_ring_a.material_override = wr_gold
	_wapper_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _wapper_ring_a.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_wapper_root.add_child(_wapper_ring_a)
	_wapper_ring_b = MeshInstance3D.new(); _wapper_ring_b.mesh = wr_m; _wapper_ring_b.material_override = wr_cyan
	_wapper_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _wapper_ring_b.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_wapper_root.add_child(_wapper_ring_b)
	var wb_c := CylinderMesh.new(); wb_c.top_radius = 0.72; wb_c.bottom_radius = 1.05; wb_c.height = 1.0; wb_c.radial_segments = 12
	_wapper_beam = MeshInstance3D.new(); _wapper_beam.mesh = wb_c; _wapper_beam.material_override = wr_cyan
	_wapper_beam.top_level = true; _wapper_beam.visible = false
	_wapper_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _wapper_beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_wapper_beam)

	var sd_sh := Shader.new()
	sd_sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 shield_col : source_color = vec3(1.0, 0.26, 0.56);
uniform float pulse = 1.0;
void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = pow(1.0 - ndv, 2.0);
	float hex = 0.55 + 0.45 * sin(UV.x * 42.0) * sin(UV.y * 28.0);
	ALBEDO = shield_col * (2.8 + 3.4 * fres) * pulse;
	ALPHA = clamp((0.14 + 0.74 * fres) * (0.75 + 0.25 * hex), 0.0, 0.90);
}
"""
	var sd_mat := ShaderMaterial.new(); sd_mat.shader = sd_sh
	var sd_mesh := SphereMesh.new(); sd_mesh.radius = 28.0; sd_mesh.height = 50.0; sd_mesh.radial_segments = 24; sd_mesh.rings = 14
	_stop_dome = MeshInstance3D.new(); _stop_dome.mesh = sd_mesh; _stop_dome.material_override = sd_mat
	_stop_dome.position = Vector3(0.0, 23.0, 0.0); _stop_dome.visible = false
	_stop_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _stop_dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_stop_dome)


func _mk_mm(mesh_res: Mesh, mat_res: Material, max_cnt: int, with_custom: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = with_custom
	mm.instance_count = max_cnt
	mm.visible_instance_count = 0
	mm.mesh = mesh_res
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat_res
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.top_level = true
	mmi.visible = false
	mmi.custom_aabb = AABB(Vector3(-900.0, -40.0, -900.0), Vector3(1800.0, 300.0, 1800.0))
	add_child(mmi)
	return mmi


func _mk_em(col: Color, energy: float, trans: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = Color(col.r, col.g, col.b)
	m.emission_energy_multiplier = energy
	if trans:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


func _load_model() -> void:
	_glb_inst = GlbLoaderUtil.load_glb_scene(GLB_PATH, true)
	if _glb_inst == null:
		push_error("DekarangerRoboController: Failed to load %s" % GLB_PATH)
		return
	_glb_inst.name = "DekarangerRobo_GLB"
	_visual_root.add_child(_glb_inst)
	GlbLoaderUtil.build_merged_shadow_proxy(_glb_inst)
	_body_mesh = _glb_inst.find_child("SM_DekarangerRobo_Body", true, false) as MeshInstance3D

	_anim = GlbLoaderUtil.find_animation_player(_glb_inst)
	_skel = GlbLoaderUtil.find_skeleton(_glb_inst)
	if _skel != null:
		_bone_sword = _skel.find_bone("Bone_Weapon_Sword")
		_bone_sword_tip = _skel.find_bone("Bone_Sword_Tip")
		_bone_muzzle = _skel.find_bone("Bone_Muzzle_Cannon")
		_bone_flash = _skel.find_bone("Bone_Flash_Chest")
		_bone_head = _skel.find_bone("Bone_Head")
		_build_dekarobo_police_lights()
	if _anim != null:
		for loop_nm in [
			"AN_DekaRobo_Idle_Ready", "AN_DekaRobo_Walk", "AN_DekaRobo_Walk_Back",
			"AN_DekaRobo_Run_Dash", "AN_DekaRobo_Strafe_L", "AN_DekaRobo_Strafe_R",
			"AN_DekaRobo_Turn_L", "AN_DekaRobo_Turn_R", "AN_DekaRobo_Guard"
		]:
			GlbLoaderUtil.set_anim_loop(_anim, GlbLoaderUtil.resolve_anim_name(_anim, loop_nm), true)
	print("DEKARANGER_ROBO_45M_OK: bones=%d anims=%d" % [
		_skel.get_bone_count() if _skel != null else 0,
		_anim.get_animation_list().size() if _anim != null else 0
	])


func _build_cameras() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "DekaRobo_CamPivot"
	# Low-angle street-level 35mm Toei hero framing (looking UP at 45m Dekaranger Robo so it towers against the sky!)
	_cam_pivot.position = Vector3(13.5, 19.5, 0.0)
	add_child(_cam_pivot)

	# Building-Safe SpringArm3D so 45m Megazord 3P camera NEVER clips inside Tokyo skyscrapers!
	_cam_arm = SpringArm3D.new()
	_cam_arm.name = "DekaRobo_CamArm"
	_cam_arm.position = Vector3(0.0, 0.0, 0.0)
	_cam_arm.collision_mask = 1
	_cam_arm.margin = 2.4
	_cam_arm.spring_length = cam_dist
	_cam_pivot.add_child(_cam_arm)

	_cam_3p = Camera3D.new()
	_cam_3p.name = "DekaRobo_Cam3P"
	_cam_3p.fov = 46.0
	_cam_3p.near = 0.5
	_cam_3p.far = MegaloCityLayout.CAMERA_FAR_WORLD
	_cam_arm.add_child(_cam_3p)

	cockpit = DekarangerRoboCockpit.new()
	cockpit.name = "PatStrikerCockpit_45m"
	# Mounted forward at PatStriker upper-chest/brow (45m scale) -> unobstructed panoramic windshield + live Judgment Sword & Signal Cannon visible outside!
	cockpit.position = Vector3(0.0, 38.2, -9.2)
	add_child(cockpit)
	_cam_1p = cockpit.cam_helm


func _build_park_beacon() -> void:
	_park_ring = MeshInstance3D.new()
	_park_ring.name = "DekaRobo_BoardRing"
	var tm := TorusMesh.new(); tm.inner_radius = 12.55; tm.outer_radius = 12.80; tm.rings = 48; tm.ring_segments = 8
	_park_ring.mesh = tm
	_park_ring.position = Vector3(0.0, 0.08, 0.0)
	_park_ring.material_override = _mk_em(Color(1.0, 0.78, 0.24, 0.52), 1.4, true)
	_park_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_park_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_park_ring)


func _build_dekarobo_police_lights() -> void:
	## Deep Bone-Attached Tokusatsu Police Lighting Rig for 45.0m Dekaranger Robo:
	##   - Helmet Cyan Visor Glint + Crown Red/Blue Rotating Beacon
	##   - PatArmor Twin Sweeping Chest Floodlight Searchlight Cones + Chest S.P.D. Badge Pulse
	##   - Left/Right Shoulder Rotating Red & Blue Patolamps (24m cones)
	##   - PatSignaler Forearm Animated Traffic-Signal LED Trio (Green -> Yellow -> Red)
	##   - Judgement Sword Optical Energy Edge + Ground Police Light Pools + 1 Budgeted Dynamic Red/Blue OmniLight!
	if _skel == null:
		return
	_police_rig = SpdPoliceLightKit.PoliceLightRig.new()
	# 1. Head Visor Film-Canonical Warm Lime-Chartreuse Eye Glow (`lfel_077.jpg`, `crwl_056.jpg`: #DEFF38!) + Crown Rotating Red Siren
	var hd_anc := SpdPoliceLightKit.attach_bone_aligned(self, _skel, "Bone_Head", Vector3(0.0, 41.2, -0.6))
	_police_rig.add_strobe_glint(hd_anc, Vector3(0.0, 0.35, -3.05), Color(0.87, 1.0, 0.22, 1.0), Vector2(2.6, 0.85), 3.0, 3.8, 0.0, 1, 900.0)
	_police_rig.add_rotating_beacon(hd_anc, Vector3(0.0, 4.1, -0.4), SpdPoliceLightKit.COL_POLICE_RED, 0.95, 22.0, 3.6, 6.2, 0.0, true, 1000.0, -4.0, 0.24, 3.4, true)
	# 2. Chest PatArmor Twin Sweeping Floodlight Searchlight Cones + Horizontal Crimson Anamorphic Patlamp Streak (`lfel_077.jpg`!)
	var tr_anc := SpdPoliceLightKit.attach_bone_aligned(self, _skel, "Bone_Torso", Vector3(0.0, 35.0, -0.5))
	var m_ch_ana := ShaderMaterial.new(); m_ch_ana.shader = SH_SPARK
	m_ch_ana.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0, 1.0))
	m_ch_ana.set_shader_parameter("tail_color", Color(1.0, 0.06, 0.14, 1.0))
	m_ch_ana.set_shader_parameter("hdr_energy", 14.5); m_ch_ana.set_shader_parameter("fade_alpha", 0.92)
	var ch_bm := BoxMesh.new(); ch_bm.size = Vector3(26.0, 0.85, 0.65)
	_chest_anamorphic_bar = MeshInstance3D.new(); _chest_anamorphic_bar.mesh = ch_bm; _chest_anamorphic_bar.material_override = m_ch_ana
	_chest_anamorphic_bar.position = Vector3(0.0, 1.4, -7.8); _chest_anamorphic_bar.visible = false
	_chest_anamorphic_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _chest_anamorphic_bar.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	tr_anc.add_child(_chest_anamorphic_bar)
	_police_rig.add_searchlight_cone(tr_anc, Vector3(-3.6, 0.2, -7.15), Vector3(-7.0, -8.0, 0.0), SpdPoliceLightKit.COL_FLOOD_GOLD, 36.0, 3.5, 0.15, 1.7, 14.0, 1.05, 0.0, 1100.0)
	_police_rig.add_searchlight_cone(tr_anc, Vector3( 3.6, 0.2, -7.15), Vector3(-7.0,  8.0, 0.0), SpdPoliceLightKit.COL_FLOOD_GOLD, 36.0, 3.5, 0.15, 1.7, 14.0, 1.05, 2.5, 1100.0)
	_police_rig.add_strobe_glint(tr_anc, Vector3(0.0, 0.0, -7.45), SpdPoliceLightKit.COL_GOLD_REACTOR, Vector2(4.6, 2.2), 3.0, 4.2, 0.0, 1, 950.0, SpdPoliceLightKit.COL_SPD_CYAN)
	# 3. Left & Right Shoulder Top Rotating Police Patolamps (seated 100% flush on shoulder peak domes X=-8.2/Y=43.8 & X=+8.1/Y=45.5!)
	var sh_l := SpdPoliceLightKit.attach_bone_aligned(self, _skel, "Bone_Shoulder_L", Vector3(-8.2, 43.6, -0.7))
	var sh_r := SpdPoliceLightKit.attach_bone_aligned(self, _skel, "Bone_Shoulder_R", Vector3( 8.1, 45.3, -0.6))
	_police_rig.add_rotating_beacon(sh_l, Vector3(0.0, 0.2, 0.0), SpdPoliceLightKit.COL_POLICE_BLUE, 1.20, 26.0, 4.4, -6.4, 1.5, true, 1100.0, -5.0, 0.26, 4.2, true)
	_police_rig.add_rotating_beacon(sh_r, Vector3(0.0, 0.2, 0.0), SpdPoliceLightKit.COL_POLICE_RED,  1.20, 26.0, 4.4,  6.4, 0.0, true, 1100.0, -5.0, 0.26, 4.2, true)
	# 4. PatSignaler LEFT Forearm (`Bone_Forearm_L` = #05 PatSignaler!) Animated 3-Lamp Traffic Signal LEDs (Green -> Yellow -> Red!)
	var fa_l := SpdPoliceLightKit.attach_bone_aligned(self, _skel, "Bone_Forearm_L", Vector3(-11.4, 28.0, -0.6))
	_police_rig.add_traffic_signal_trio(fa_l, Vector3(-2.6, -1.2, -2.6), 1.05, 1.0, 0.4, false, 800.0)
	# 5. Judgement Sword Optical Energy Glint (rotated 90° X so 11.5m plasma runs ALONG the -Z blade!)
	if _bone_sword >= 0:
		var sw_anc := SpdPoliceLightKit.attach_bone_aligned(self, _skel, "Bone_Weapon_Sword", Vector3(11.2, 20.6, -12.0))
		_police_rig.add_strobe_glint(sw_anc, Vector3(0.0, 0.0, 0.0), SpdPoliceLightKit.COL_SPD_CYAN, Vector2(2.2, 11.5), 2.8, 5.2, 0.0, 1, 900.0, SpdPoliceLightKit.COL_GOLD_REACTOR, Vector3(90.0, 0.0, 0.0))
	# 6. Ground Red/Blue Asphalt Bounce Pools + Dynamic Red/Blue Police Light + Cool Urban Lower Hero Fill (keeps all 5 combined vehicles crisp at night!)
	var gr := Node3D.new(); gr.name = "DekaRobo_PoliceGroundFX"; _visual_root.add_child(gr)
	_police_rig.add_ground_pool(gr, Vector3(-5.8, 0.14, -2.0), SpdPoliceLightKit.COL_POLICE_BLUE, 12.5, 0.30, 7.8, 0.5, SpdPoliceLightKit.COL_POLICE_RED, 650.0)
	_police_rig.add_ground_pool(gr, Vector3( 5.8, 0.14, -2.0), SpdPoliceLightKit.COL_POLICE_RED,  12.5, 0.30, 7.8, 0.0, SpdPoliceLightKit.COL_POLICE_BLUE, 650.0)
	_police_rig.add_dynamic_omni(tr_anc, Vector3(0.0, 4.0, -10.0), SpdPoliceLightKit.COL_POLICE_RED, 7.2, 54.0, 7.8, 0.0, SpdPoliceLightKit.COL_POLICE_BLUE)
	_police_rig.add_dynamic_omni(gr, Vector3(0.0, 18.0, -17.5), Color(0.58, 0.78, 1.0), 4.6, 52.0, 1.2, 0.0)
	_police_rig.set_real_lights_enabled(false)


func _bone_world_pos(bidx: int, fallback_local: Vector3) -> Vector3:
	if _skel != null and bidx >= 0:
		return _skel.global_transform * _skel.get_bone_global_pose(bidx).origin
	return global_transform * fallback_local


func _play_anim(prefix: String, blend: float = 0.14, speed: float = 1.0, force_restart: bool = false) -> void:
	if _anim == null:
		return
	var an: StringName = _anim_name_cache.get(prefix, &"")
	if an == &"":
		an = GlbLoaderUtil.resolve_anim_name(_anim, prefix)
		if an != &"":
			_anim_name_cache[prefix] = an
	if an == &"":
		return
	if not force_restart and _cur_anim == an and _anim.is_playing():
		_anim.speed_scale = speed
		return
	_cur_anim = an
	_prev_anim_pos = -1.0
	_anim.speed_scale = speed
	_anim.play(an, blend)
	if force_restart:
		_anim.seek(0.0, true)


func _clear_pending_combat_cues() -> void:
	_pending_sword_hit = 0
	_pending_cannon_shots.clear()
	_pending_kick = false
	_pending_flash = false
	_pending_jf_charge = false
	_pending_jf_s1 = false
	_pending_jf_s2 = false
	_sword_trail_active = false
	_patarmor_flood_t = 0.0
	for fc in _patarmor_flood_cones:
		fc.visible = false
	if _patarmor_flood_bar != null:
		_patarmor_flood_bar.visible = false


func _reset_transient_physics_and_vfx() -> void:
	_is_airborne = false
	_vert_vel = 0.0
	_jump_cd = 0.0
	_knockback_vel = Vector3.ZERO
	for tc in _thruster_cones:
		if is_instance_valid(tc):
			tc.visible = false
	for b in _active_bolts:
		var nd: Node3D = b.get("node", null)
		if is_instance_valid(nd):
			nd.visible = false
			var rig_back = b.get("rig", null)
			if rig_back is Dictionary and _pool_bolts.size() < 12:
				_pool_bolts.append(rig_back)
			else:
				nd.queue_free()
	_active_bolts.clear()
	for v in _active_vfx:
		var nd: MeshInstance3D = v.get("node", null)
		if is_instance_valid(nd):
			_release_vfx_mi(nd, str(v.get("kind", "")))
	_active_vfx.clear()


func set_combined_active(active: bool, world_pos: Vector3 = PARK_POS, world_yaw: float = PARK_YAW, play_rollcall: bool = false) -> void:
	combined_active = active
	visible = active
	set_physics_process(active)
	if _anim != null:
		_anim.active = active
	if _fx_root != null:
		_fx_root.visible = active
	if _body_col != null:
		_body_col.disabled = not active
	_reset_transient_physics_and_vfx()
	if not active:
		_clear_pending_combat_cues()
		_hit_stop_t = 0.0
		_ultimate_active = false
		_combat_anim_t = 0.0
		_stagger_t = 0.0
		_knockdown_t = 0.0
		if _police_rig != null:
			_police_rig.set_real_lights_enabled(false)
		is_piloted = false
		ai_wingman_enabled = false
		velocity = Vector3.ZERO
		speed_kmh = 0.0
		if cockpit != null:
			cockpit.set_cockpit_active(false)
		_sync_body_shadow_mode()
		if _park_ring != null:
			_park_ring.visible = false
	else:
		_clear_pending_combat_cues()
		qa_pose_locked = false
		_hit_stop_t = 0.0
		_stagger_t = 0.0
		_knockdown_t = 0.0
		_guard_active = false
		_rmb_was_held = false
		_momentum_vel = Vector2.ZERO
		_turn_ang_vel = 0.0
		_ai_guard_t = 0.0
		_ai_turn_cmd = 0.0
		global_position = Vector3(world_pos.x, 0.0, world_pos.z)
		rotation.y = world_yaw
		_ai_patrol_wp_idx = _find_nearest_ai_patrol_wp(global_position)
		velocity = Vector3.ZERO
		_knockback_vel = Vector3.ZERO
		_combat_anim_t = 0.0
		_ultimate_active = false
		if _park_ring != null:
			_park_ring.visible = (not is_piloted) and (not ai_wingman_enabled)
		if play_rollcall:
			trigger_rollcall()
		elif not qa_pose_locked:
			_play_anim("AN_DekaRobo_Idle_Ready", 0.08)


func set_piloted(active: bool) -> void:
	is_piloted = active
	if active:
		# Player takes manual control without erasing the persistent `unmanned_ai_enabled` toggle!
		ai_wingman_enabled = false
		_ai_guard_t = 0.0
		_ai_turn_cmd = 0.0
		cam_yaw = rotation.y
		cam_pitch = deg_to_rad(-6.5)
		_rmb_was_held = false
		_activate_camera()
	else:
		_guard_active = false
		_rmb_was_held = false
		_ai_guard_t = 0.0
		if cockpit != null:
			cockpit.set_cockpit_active(false)
		_sync_body_shadow_mode()
		# Seamlessly auto-resume Unmanned AI when stepping out if `unmanned_ai_enabled` is ON!
		ai_wingman_enabled = combined_active and unmanned_ai_enabled
		if ai_wingman_enabled:
			_ai_patrol_wp_idx = _find_nearest_ai_patrol_wp(global_position)
			_ai_think_t = 0.15
		else:
			velocity = Vector3.ZERO
			_momentum_vel = Vector2.ZERO
			_turn_ang_vel = 0.0
			_ai_turn_cmd = 0.0
			speed_kmh = 0.0
			if _combat_anim_t <= 0.0 and combined_active:
				_play_anim("AN_DekaRobo_Idle_Ready", 0.18)
	if _park_ring != null:
		_park_ring.visible = combined_active and (not active) and (not ai_wingman_enabled)


func set_wingman_ai(enabled: bool) -> void:
	unmanned_ai_enabled = enabled
	if is_piloted:
		# Armed/disarmed persistently while piloted — engages cleanly the moment player steps out!
		ai_wingman_enabled = false
		return
	ai_wingman_enabled = enabled and combined_active
	if _park_ring != null:
		_park_ring.visible = combined_active and (not is_piloted) and (not ai_wingman_enabled)
	if ai_wingman_enabled:
		_ai_patrol_wp_idx = _find_nearest_ai_patrol_wp(global_position)
		_ai_think_t = 0.12
	else:
		_ai_guard_t = 0.0
		_guard_active = false
		_ai_turn_cmd = 0.0
		_turn_ang_vel = 0.0
		_momentum_vel = Vector2.ZERO
		velocity = Vector3.ZERO
		speed_kmh = 0.0
		_ai_mode_label = "TRỰC CHIẾN"
		if _combat_anim_t <= 0.0 and combined_active:
			_play_anim("AN_DekaRobo_Idle_Ready", 0.2)


func set_unmanned_ai(enabled: bool) -> void:
	set_wingman_ai(enabled)


func is_ai_active() -> bool:
	return combined_active and (not is_piloted) and ai_wingman_enabled


func recall_to_plaza() -> void:
	_clear_pending_combat_cues()
	global_position = PARK_POS
	rotation.y = PARK_YAW
	velocity = Vector3.ZERO
	_knockback_vel = Vector3.ZERO
	speed_kmh = 0.0
	_combat_anim_t = 0.0
	_stagger_t = 0.0
	_knockdown_t = 0.0
	_ultimate_active = false
	qa_pose_locked = false
	_play_anim("AN_DekaRobo_Idle_Ready", 0.15)


func qa_lock_pose(prefix: String, seek_t: float) -> void:
	## Deterministic zero-blend pose lock for automated CLI Vulkan QA shots.
	qa_pose_locked = true
	if _anim == null:
		return
	var an := GlbLoaderUtil.resolve_anim_name(_anim, prefix)
	if an != &"":
		_cur_anim = an
		_anim.stop(true)
		_anim.play(an, 0.0)
		_anim.seek(seek_t, true)
		_anim.advance(0.0)
		_anim.speed_scale = 0.0
		if _skel != null:
			_skel.force_update_all_bone_transforms()


func _acquire_vfx_mi(pool: Array[MeshInstance3D], mesh_res: Mesh, mat_res: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = null
	if not pool.is_empty():
		var cand: MeshInstance3D = pool.pop_back()
		if is_instance_valid(cand):
			mi = cand
	if mi == null:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_fx_root.add_child(mi)
	mi.mesh = mesh_res
	mi.material_override = mat_res
	mi.rotation = Vector3.ZERO
	mi.scale = Vector3.ONE
	mi.visible = true
	return mi


func _release_vfx_mi(nd: MeshInstance3D, kind: String) -> void:
	if not is_instance_valid(nd):
		return
	nd.visible = false
	match kind:
		"trail":
			if _pool_vfx_trail.size() < 28: _pool_vfx_trail.append(nd)
			else: nd.queue_free()
		"ring":
			if _pool_vfx_ring.size() < 16: _pool_vfx_ring.append(nd)
			else: nd.queue_free()
		"slash_x":
			if _pool_vfx_crescent.size() < 10: _pool_vfx_crescent.append(nd)
			else: nd.queue_free()
		"flash_dome":
			if _pool_vfx_sphere.size() < 14: _pool_vfx_sphere.append(nd)
			else: nd.queue_free()
		_:
			nd.queue_free()


func _refresh_target_groups(force: bool = false) -> void:
	var now_s := float(Time.get_ticks_msec()) * 0.001
	if force or (now_s - _grp_cache_t >= 0.65) or _grp_dummies_cache.is_empty():
		_grp_cache_t = now_s
		_grp_dummies_cache = get_tree().get_nodes_in_group("training_dummies")
		_grp_mechas_cache = get_tree().get_nodes_in_group("giant_mechas")
	if force or (now_s - _grp_enemies_t >= 0.45):
		_grp_enemies_t = now_s
		_grp_enemies_cache = get_tree().get_nodes_in_group("alienizer_enemies")


func _spawn_plasma_bolt_node(pos: Vector3, dir: Vector3, color_idx: int = 0) -> Dictionary:
	## Zero-Alloc Pooled 2-Layer Toei Tokusatsu Tri-Signal Plasma Bolt (0=Red, 1=Amber-Yellow, 2=Cyan-Blue)!
	var rig: Dictionary = {}
	while not _pool_bolts.is_empty():
		var cand: Dictionary = _pool_bolts.pop_back()
		if is_instance_valid(cand.get("root")):
			rig = cand
			break
	if rig.is_empty():
		var root := Node3D.new()
		_fx_root.add_child(root)
		var sheath := MeshInstance3D.new()
		sheath.mesh = _mesh_bolt
		sheath.scale = Vector3(1.95, 1.95, 1.85)
		sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheath.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(sheath)
		var core := MeshInstance3D.new()
		core.mesh = _mesh_bolt
		core.scale = Vector3(0.90, 0.90, 1.45)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(core)
		rig = {"root": root, "sheath": sheath, "core": core}
	var r_node: Node3D = rig["root"]
	(rig["sheath"] as MeshInstance3D).material_override = _mat_bolt_red if color_idx == 0 else (_mat_bolt_yellow if color_idx == 1 else _mat_bolt_cyan)
	(rig["core"] as MeshInstance3D).material_override = _mat_core_red if color_idx == 0 else (_mat_core_yellow if color_idx == 1 else _mat_core_cyan)
	r_node.global_position = pos
	if dir.length_squared() > 0.001:
		r_node.look_at(pos + dir * 10.0, Vector3.FORWARD if absf(dir.y) > 0.99 else Vector3.UP)
	r_node.visible = true
	return rig


func _spawn_muzzle_flash(muz: Vector3, dir: Vector3, color_idx: int = 0) -> void:
	## Zero-Alloc Pooled Signal Cannon Muzzle Blast: Overexposed Pure-White Core + Hot Magenta-Pink Plasma Bloom!
	var core := _acquire_vfx_mi(_pool_vfx_sphere, _mesh_flash_sph, _mat_core_red if color_idx == 0 else (_mat_core_yellow if color_idx == 1 else _mat_core_cyan))
	core.global_position = muz + dir * 1.5
	core.scale = Vector3(2.8, 2.8, 4.2)
	_active_vfx.append({"node": core, "life": 0.16, "max_life": 0.16, "kind": "flash_dome", "max_r": 5.0})

	var halo := _acquire_vfx_mi(_pool_vfx_sphere, _mesh_flash_sph, _mat_magenta_bloom)
	halo.global_position = muz + dir * 1.8
	halo.scale = Vector3(5.6, 5.6, 6.2)
	_active_vfx.append({"node": halo, "life": 0.22, "max_life": 0.22, "kind": "flash_dome", "max_r": 9.8})

	var rcol := Color(1.0, 0.30, 0.72) if color_idx == 0 else (Color(1.0, 0.84, 0.18) if color_idx == 1 else Color(0.20, 0.90, 1.0))
	_spawn_ground_ring(muz + dir * 2.4, rcol, 9.5)
	_spawn_toei_pyro_explosion(muz + dir * 2.0, 0.45, false)
	_trigger_fx_bounce_light(muz + dir * 3.0, Color(1.0, 0.30, 0.84), 22.0, 115.0, 0.34)
	if is_piloted:
		cinema_beat_triggered.emit(Color(1.0, 0.32, 0.84), 0.18, 0.26, 0.34, 0.75, false)


func qa_spawn_action_vfx(kind: String) -> void:
	if kind == "justice_x":
		_ultimate_active = true
		_spawn_x_justice_slash()
		_spawn_ground_ring(global_position + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.86, 0.24), 24.0)
	elif kind == "signal_cannon":
		var muz := _bone_world_pos(_bone_muzzle, Vector3(-11.8, 42.2, -23.8))
		# Guard against Frame-0 rest pose fallback: posed horizontal Signal Cannon muzzle sits at ~Y=42m in front of left shoulder
		if muz.y < 28.0:
			muz = global_transform * Vector3(-11.8, 41.5, -24.0)
		var fwd := -global_transform.basis.z
		var tgt := _find_primary_target()
		var dir := fwd
		if tgt != null:
			var aim_p := tgt.global_position + Vector3(0.0, 38.0, 0.0)
			var to_t := (aim_p - muz).normalized()
			if to_t.dot(fwd) > 0.35:
				dir = to_t
		_spawn_muzzle_flash(muz, dir, 0)
		for bi in 3:
			_spawn_plasma_bolt_node(muz + dir * (16.0 + float(bi) * 26.0), dir, bi % 3)


func _sync_body_shadow_mode() -> void:
	if _body_mesh != null and is_instance_valid(_body_mesh):
		var hide_torso := is_piloted and is_first_person
		# Keep source body shadow OFF so GlbLoaderUtil's 1-draw MergedShadowProxy stays the sole shadow caster (zero double-draw!)
		_body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body_mesh.visible = not hide_torso


func set_first_person(fp: bool) -> void:
	is_first_person = fp
	if is_piloted:
		_activate_camera()
		if sfx != null:
			sfx.play_sfx("hq_console_beep", -4.5, 0.0, 1.18 if fp else 0.92)
		if fp and cockpit != null:
			voice_line_triggered.emit("DEKARED #01 · BUỒNG LÁI PATSTRIKER", "Siêu Nhân Đỏ #01 điều khiển 5 Xe Hợp Thể (%s)! Bấm [C] đổi 3 Góc Buồng Lái · [Shift+C] Tách 5 Xe · [V] 3P!" % cockpit.get_cam_mode_label())


func toggle_camera_view() -> bool:
	set_first_person(not is_first_person)
	return is_first_person


func set_cockpit_cam_mode(mode: int) -> void:
	if cockpit == null:
		return
	cockpit.set_cam_mode(mode)
	if is_piloted and is_first_person:
		_activate_camera()


func toggle_cockpit_subcam() -> String:
	if cockpit == null:
		return ""
	cockpit.toggle_cam_mode()
	if is_piloted and is_first_person:
		_activate_camera()
	var lbl := cockpit.get_cam_mode_label()
	if sfx != null:
		sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.12)
	voice_line_triggered.emit("BUỒNG LÁI PATSTRIKER #01", "Đã chuyển góc camera: %s! ([C] Đổi 3 Góc · [Z] Đèn Chớp · [V] 3P · [Shift+C] Tách 5 Xe)" % lbl)
	return lbl


func is_cockpit_red_light_on() -> bool:
	return alert_active or (cockpit != null and cockpit.cockpit_strobes_on)


func toggle_cockpit_red_light() -> bool:
	return toggle_cockpit_strobe()


func toggle_cockpit_strobe() -> bool:
	var next_on := not is_cockpit_red_light_on()
	alert_active = next_on
	if cockpit != null:
		cockpit.set_cockpit_strobe(next_on, true)
	if sfx != null:
		sfx.play_sfx("spd_siren" if next_on else "hq_console_beep", -4.0 if next_on else -3.5, 0.0, 1.12 if next_on else 0.92)
	voice_line_triggered.emit(
		"ĐÈN ĐỎ BUỒNG LÁI PATSTRIKER 45M [B / Z]",
		"Đèn Đỏ & Đèn Chớp Cảnh Sát Buồng Lái Dekaranger Robo 45M: %s! (Bấm [B], [Z] hoặc nút ĐÈN ĐỎ)" % ("ĐÃ BẬT (BÁO ĐỘNG ĐỎ)" if next_on else "ĐÃ TẮT (ÁNH SÁNG TUẦN TRA)")
	)
	return next_on


func _activate_camera() -> void:
	var fp_on := is_piloted and is_first_person and cockpit != null
	if cockpit != null:
		cockpit.set_cockpit_active(fp_on)
	_sync_body_shadow_mode()
	if fp_on:
		var ac := cockpit.get_active_camera()
		_cam_1p = ac
		if _cam_3p != null: _cam_3p.current = false
		if ac != null: ac.current = true
	else:
		if cockpit != null:
			if cockpit.cam_helm != null: cockpit.cam_helm.current = false
			if cockpit.cam_shoulder != null: cockpit.cam_shoulder.current = false
			if cockpit.cam_toei_front != null: cockpit.cam_toei_front.current = false
		if _cam_3p != null: _cam_3p.current = true


func get_active_camera() -> Camera3D:
	if is_first_person and cockpit != null:
		return cockpit.get_active_camera()
	return _cam_3p


func is_player_at_boarding_ring(player_pos: Vector3) -> bool:
	if not combined_active or is_piloted:
		return false
	return Vector2(player_pos.x - global_position.x, player_pos.z - global_position.z).length() < 15.5


var _freelook_override := false


func is_freelook_held() -> bool:
	return _freelook_override or Input.is_key_pressed(KEY_ALT)


func handle_mouse_look(rel: Vector2) -> void:
	if not is_piloted:
		return
	_cam_orbit_idle_t = 0.0
	var alt_fl := is_freelook_held()
	if is_first_person and cockpit != null:
		cockpit.handle_mouse_look(rel, alt_fl)
		return
	cam_yaw -= rel.x * (0.0032 if alt_fl else 0.0026)
	cam_pitch = clampf(cam_pitch - rel.y * (0.0026 if alt_fl else 0.0022), deg_to_rad(-38.0 if alt_fl else -18.0), deg_to_rad(64.0 if alt_fl else 46.0))


func handle_mouse_zoom(delta_dist: float) -> void:
	if not is_piloted or is_first_person:
		return
	cam_dist = clampf(cam_dist + delta_dist, 46.0, 220.0)


func get_titan_mass_tons() -> float:
	return 4600.0


func get_titan_collision_radius() -> float:
	return 11.5


func is_titan_active() -> bool:
	return combined_active and visible


func apply_giant_impulse(imp_vel: Vector3) -> void:
	var flat := Vector3(imp_vel.x, 0.0, imp_vel.z)
	if flat.length_squared() < 0.001:
		return
	_knockback_vel += flat
	if _knockback_vel.length() > 42.0:
		_knockback_vel = _knockback_vel.normalized() * 42.0
	var local_imp := global_transform.basis.inverse() * flat
	_chassis_heave_vel -= clampf(flat.length() * 0.14, 0.6, 3.8)
	_chassis_pitch_vel += clampf(local_imp.z * 0.72, -14.0, 14.0)
	_chassis_roll_vel -= clampf(local_imp.x * 0.85, -14.0, 14.0)


func trigger_booster_jump() -> bool:
	## [Space] PatStriker / PatGyro Agile Vernier Thruster-Jump (4,600 tons · ~12.3m apex + Seismic Landing Slam Shockwave!)
	if not combined_active or _is_airborne or _jump_cd > 0.0 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return false
	_guard_active = false
	_is_airborne = true
	_vert_vel = 29.0
	_air_peak_y = global_position.y
	_jump_cd = 1.9
	var fwd := -global_transform.basis.z
	if Input.is_key_pressed(KEY_W) or _qa_sim_throttle > 0.1:
		_momentum_vel += Vector2(fwd.x, fwd.z) * 8.5
	_chassis_heave_vel += 5.2
	_chassis_pitch_vel -= 12.0
	_cam_drop_vel -= 7.5
	shake_strength = maxf(shake_strength, 0.44)
	_spawn_ground_ring(global_position + Vector3(0.0, 0.35, 0.0), Color(0.28, 0.94, 1.0), 22.0)
	_spawn_ground_ring(global_position + Vector3(0.0, 0.55, 0.0), Color(1.0, 0.76, 0.24), 15.0)
	_spawn_co2_steam_plume(global_position + Vector3(0.0, 1.4, 0.0), Vector3.UP, 14)
	_spawn_footstep_dust_debris(global_position + Vector3(0.0, 0.8, 0.0), 1.35, true)
	if sfx:
		sfx.play_mecha_sfx("mecha_turbine_shift", -1.5, 0.03, 1.18)
		sfx.play_mecha_sfx("mecha_steam_vent", -2.5, 0.03, 1.06)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_combat_impulse("footstep_r", 0.85)
	ground_quake_impulse.emit(global_position, 0.95)
	SpdHubWorld.emit_downwash(Vector4(global_position.x, global_position.z, 1.0 / 62.0, 2.6))
	if is_piloted:
		voice_line_triggered.emit("DEKARED #01 · DEKARANGER ROBO (45M)", "ĐỘNG CƠ PHẢN LỰC PATGYRO — VERNIER BOOSTER JUMP!!")
	return true


func _on_landing_slam(impact_speed: float) -> void:
	## 4,600-ton Megazord Touchdown Slam: hydraulic leg spring compression, AoE stagger shockwave & Boss shove!
	var imp_n := clampf(impact_speed / 28.0, 0.65, 1.45)
	_chassis_heave_vel -= clampf(impact_speed * 0.36, 4.2, 10.5)
	_chassis_pitch_vel += 17.5 * imp_n
	_cam_drop_vel -= 13.5 * imp_n
	_cam_roll_vel += randf_range(-10.0, 10.0) * imp_n
	shake_strength = maxf(shake_strength, 0.88 * imp_n)
	if sfx:
		sfx.play_mecha_sfx("mecha_step", 0.4, 0.02, 0.82)
		sfx.play_mecha_sfx("explosion_giant", -2.5, 0.03, 1.08)
	_spawn_ground_ring(global_position + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.82, 0.26), 28.0 * imp_n)
	_spawn_ground_ring(global_position + Vector3(0.0, 0.55, 0.0), Color(0.32, 0.92, 1.0), 19.0 * imp_n)
	_spawn_footstep_dust_debris(global_position + Vector3(0.0, 0.8, 0.0), 1.75 * imp_n, true)
	_spawn_co2_steam_plume(global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP, 12)
	_trigger_fx_bounce_light(global_position + Vector3(0.0, 6.0, 0.0), Color(1.0, 0.78, 0.28), 18.0 * imp_n, 125.0, 1.65, true)
	SpdHubWorld.emit_downwash(Vector4(global_position.x, global_position.z, 1.0 / 74.0, clampf(3.2 * imp_n, 2.0, 4.4)))
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_combat_impulse("knockdown", 0.72 * imp_n)
	ground_quake_impulse.emit(global_position, 1.45 * imp_n)
	# AoE Touchdown Shockwave damages & shoves nearby Boss/Troopers (cached group arrays -> 0 scene tree scan!)
	_refresh_target_groups()
	for grp_arr in [_grp_dummies_cache, _grp_enemies_cache]:
		for n in grp_arr:
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			if n.get("is_ko") == true or n.get("entity_enabled") == false:
				continue
			var rel := (n as Node3D).global_position - global_position
			rel.y = 0.0
			var d := rel.length()
			if d > 0.01 and d < 52.0:
				var rdir := rel / d
				var falloff := clampf(1.0 - (d / 52.0), 0.25, 1.0)
				var is_boss := (n is TrainingDummy and (n as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
				if n.has_method("apply_hit"):
					n.apply_hit((280.0 if is_boss else 140.0) * imp_n * falloff, (n as Node3D).global_position + Vector3(0.0, 22.0 if is_boss else 1.0, 0.0), rdir, "DEKARANGER LANDING SLAM!!")
				if is_boss and n.has_method("apply_giant_impulse"):
					n.apply_giant_impulse(rdir * (16.0 * imp_n * falloff))
				elif not is_boss and n.has_method("apply_trample_launch"):
					n.apply_trample_launch(rdir * (15.0 * falloff) + Vector3(0.0, 7.5 * falloff, 0.0))


func _handle_wall_collisions(pre_vel: Vector3) -> void:
	## Skyscraper / Wall Impact Physics: cancel inward momentum cleanly (no wall-glue!), elastic steel bounce, sparks & cockpit jolt!
	var cnt := get_slide_collision_count()
	if cnt <= 0:
		return
	var max_imp := 0.0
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
		var mom_in := _momentum_vel.dot(n_xz)
		if mom_in < 0.0:
			_momentum_vel -= n_xz * mom_in * (1.22 if vn > 5.0 else 1.02)
		var kb_in := _knockback_vel.x * n_xz.x + _knockback_vel.z * n_xz.y
		if kb_in < 0.0:
			_knockback_vel.x -= n_xz.x * kb_in * 1.18
			_knockback_vel.z -= n_xz.y * kb_in * 1.18
		if vn > max_imp:
			max_imp = vn
			best_n = Vector3(n_xz.x, 0.0, n_xz.y)
			best_pos = col.get_position()
	if max_imp > 5.5 and _wall_impact_cd <= 0.0:
		_last_wall_impact_speed = max_imp
		_wall_impact_cd = 0.50
		var imp_s := clampf(max_imp / 22.0, 0.45, 1.45)
		shake_strength = maxf(shake_strength, 0.52 * imp_s)
		_chassis_heave_vel -= 3.2 * imp_s
		var l_n := global_transform.basis.inverse() * best_n
		_chassis_pitch_vel += clampf(l_n.z * 14.0 * imp_s, -14.0, 14.0)
		_chassis_roll_vel -= clampf(l_n.x * 14.0 * imp_s, -14.0, 14.0)
		_spawn_ground_ring(Vector3(best_pos.x, clampf(best_pos.y, 2.0, 22.0), best_pos.z), Color(1.0, 0.68, 0.24), 14.0 * imp_s)
		if sfx:
			sfx.play_mecha_sfx("mecha_armor_hit", -1.8, 0.04, 1.06)
		if cockpit != null and is_piloted and is_first_person:
			cockpit.trigger_combat_impulse("guard_block", 0.68 * imp_s, l_n, false)
		ground_quake_impulse.emit(best_pos, 0.82 * imp_s)


func _resolve_giant_body_collisions() -> void:
	## Solid Mass-Weighted Titan-vs-Boss (4,600t vs 11,000t), Titan-vs-DekaBase (4,600t vs 12,600t/HQ) & Trooper Trample!
	var my_mass := get_titan_mass_tons()
	var my_inv_m := 1.0 / my_mass
	var my_rad := get_titan_collision_radius()
	var my_vel := Vector3(_momentum_vel.x + _knockback_vel.x, 0.0, _momentum_vel.y + _knockback_vel.z)

	var now_s := float(Time.get_ticks_msec()) * 0.001
	if now_s - _grp_cache_t >= 1.0 or (_grp_dummies_cache.is_empty() and _grp_mechas_cache.is_empty()):
		_grp_cache_t = now_s
		_grp_dummies_cache = get_tree().get_nodes_in_group("training_dummies")
		_grp_mechas_cache = get_tree().get_nodes_in_group("giant_mechas")

	# 1) Solid collisions against 82m Boss Daijinryuu & Troopers
	for n in _grp_dummies_cache:
		if not is_instance_valid(n) or not (n is TrainingDummy):
			continue
		var d := n as TrainingDummy
		if not d.entity_enabled or d.is_ko:
			continue
		var delta_xz := Vector3(d.global_position.x - global_position.x, 0.0, d.global_position.z - global_position.z)
		var dist := delta_xz.length()
		if d.preset == TrainingDummy.Preset.ALIENIZER_TROOPER:
			if dist < (my_rad + 1.8) and (speed_kmh > 6.0 or _is_airborne):
				var push_d := (delta_xz / maxf(dist, 0.01)) if dist > 0.05 else -global_transform.basis.z
				if d.has_method("apply_trample_launch"):
					d.apply_trample_launch(push_d * clampf(11.0 + speed_kmh * 0.14, 11.0, 24.0) + Vector3(0.0, 6.0, 0.0))
			continue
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
			global_position -= n_dir * (pen * w_me)
			d.global_position += n_dir * (pen * w_ot)
			var bp := MegaloCityLayout.clamp_boss_position(d.global_position, is_neo_city)
			d.global_position.x = bp.x
			d.global_position.z = bp.z
			_last_titan_sep_count += 1
			var o_vel := Vector3(d.velocity.x, 0.0, d.velocity.z)
			var rel_vn := (my_vel - o_vel).dot(n_dir)
			if rel_vn > 0.0:
				var j := 1.22 * rel_vn
				var mom_in := _momentum_vel.x * n_dir.x + _momentum_vel.y * n_dir.z
				if mom_in > 0.0:
					_momentum_vel.x -= n_dir.x * mom_in * (0.80 + 0.25 * w_me)
					_momentum_vel.y -= n_dir.z * mom_in * (0.80 + 0.25 * w_me)
				apply_giant_impulse(-n_dir * (j * w_me * 0.72))
				if d.has_method("apply_giant_impulse"):
					d.apply_giant_impulse(n_dir * (j * w_ot * 1.15 + 2.5))
				if rel_vn > 4.5 and _titan_collide_cd <= 0.0:
					_titan_collide_cd = 0.50
					var mid_p := global_position + n_dir * my_rad + Vector3(0.0, 16.0, 0.0)
					_spawn_ground_ring(Vector3(mid_p.x, 0.4, mid_p.z), Color(1.0, 0.78, 0.28), 16.0)
					shake_strength = maxf(shake_strength, clampf(rel_vn / 24.0, 0.28, 0.85))
					if sfx:
						sfx.play_mecha_sfx("mecha_armor_hit", -1.4, 0.04, 1.04)
					if cockpit != null and is_piloted and is_first_person:
						var ln := global_transform.basis.inverse() * (-n_dir)
						cockpit.trigger_combat_impulse("guard_block", 0.75, ln, false)

	# 2) Solid Titan-vs-Titan collision against 88.5m DekaBase (HQ immovable / Crawler 82m capsule / Robo 88.5m!)
	for m in _grp_mechas_cache:
		if m == self or not is_instance_valid(m) or not (m is Node3D):
			continue
		if m.has_method("is_titan_active") and not bool(m.is_titan_active()):
			continue
		var other := m as Node3D
		var hull_p: Vector3 = other.call("_closest_hull_point_xz", global_position) if other.has_method("_closest_hull_point_xz") else Vector3(other.global_position.x, 0.0, other.global_position.z)
		var delta_xz := Vector3(hull_p.x - global_position.x, 0.0, hull_p.z - global_position.z)
		var dist := delta_xz.length()
		var other_rad: float = float(other.get_titan_collision_radius()) if other.has_method("get_titan_collision_radius") else 17.5
		var min_sep := my_rad + other_rad
		if dist < min_sep:
			var n_dir := (delta_xz / dist) if dist > 0.01 else -global_transform.basis.z
			var pen := min_sep - dist
			var o_mass: float = float(other.get_titan_mass_tons()) if other.has_method("get_titan_mass_tons") else 12600.0
			var o_inv_m := 0.0 if o_mass >= 500000.0 else (1.0 / maxf(1.0, o_mass))
			var w_sum := maxf(0.000001, my_inv_m + o_inv_m)
			var w_me := my_inv_m / w_sum
			var w_ot := o_inv_m / w_sum
			global_position -= n_dir * (pen * w_me)
			if w_ot > 0.0:
				other.global_position += n_dir * (pen * w_ot)
			_last_titan_sep_count += 1
			var o_vel := Vector3.ZERO
			if other is CharacterBody3D:
				o_vel = Vector3((other as CharacterBody3D).velocity.x, 0.0, (other as CharacterBody3D).velocity.z)
			var rel_vn := (my_vel - o_vel).dot(n_dir)
			if rel_vn > 0.0:
				var j := 1.18 * rel_vn
				var mom_in := _momentum_vel.x * n_dir.x + _momentum_vel.y * n_dir.z
				if mom_in > 0.0:
					_momentum_vel.x -= n_dir.x * mom_in
					_momentum_vel.y -= n_dir.z * mom_in
				apply_giant_impulse(-n_dir * (j * w_me * 0.65))
				if w_ot > 0.0 and other.has_method("apply_giant_impulse"):
					other.apply_giant_impulse(n_dir * (j * w_ot * 0.65))
				if rel_vn > 4.5 and _titan_collide_cd <= 0.0:
					_titan_collide_cd = 0.50
					if sfx:
						sfx.play_mecha_sfx("transform_lock_clank", -2.5, 0.04, 1.04)
					shake_strength = maxf(shake_strength, 0.30)


# ==============================================================================
# TOKUSATSU COMBAT MOVESET (Judgment Sword 3-Hit, Signal Cannon, Spin Kick, PatArmor Flash, JUSTICE FLASH!)
# ==============================================================================
func trigger_primary_attack() -> void:
	if _combat_anim_t > 0.18 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_clear_pending_combat_cues()
	_guard_active = false
	_combo_idx = (_combo_idx % 3) + 1
	_combo_reset_t = 2.0
	match _combo_idx:
		1:
			_combat_anim_t = 0.92
			_pending_sword_hit = 1
			_pending_sword_t = 0.43
			_play_anim("AN_DekaRobo_Sword_Combo1", 0.10, 1.05, true)
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -4.5, 0.04, 1.12)
		2:
			_combat_anim_t = 0.98
			_pending_sword_hit = 2
			_pending_sword_t = 0.47
			_play_anim("AN_DekaRobo_Sword_Combo2", 0.10, 1.05, true)
			if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -4.5, 0.04, 1.18)
		3:
			_combat_anim_t = 1.32
			_pending_sword_hit = 3
			_pending_sword_t = 0.67
			_play_anim("AN_DekaRobo_Sword_Combo3_Cleave", 0.10, 1.02, true)
			if sfx: sfx.play_mecha_sfx("mecha_turbine_shift", -3.0, 0.03, 1.15)
	_sword_trail_active = true
	_sword_trail_gold = (_combo_idx == 3)
	_prev_sword_tip = _bone_world_pos(_bone_sword_tip, Vector3(-11.0, 22.0, -24.0))
	# Forward combat lunge momentum proportional to slash weight!
	var lunge_fwd := -global_transform.basis.z
	_knockback_vel += lunge_fwd * (9.0 if _combo_idx < 3 else 13.5)
	_chassis_pitch_vel += 9.5 if _combo_idx < 3 else 14.0
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_pilot_action("sword_%d" % _combo_idx)


func trigger_signal_cannon() -> void:
	if _cannon_cd > 0.0 or _combat_anim_t > 0.25 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_clear_pending_combat_cues()
	_cannon_cd = 2.8
	_combat_anim_t = 1.25
	_guard_active = false
	_pending_cannon_shots = [0.33, 0.60, 0.87]
	_play_anim("AN_DekaRobo_Signal_Cannon", 0.10, 1.05, true)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.16)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_pilot_action("cannon")
	if is_piloted:
		voice_line_triggered.emit("DEKARED #01 · DEKARANGER ROBO (45M)", "SIGNAL CANNON — KHAI HỎA 3 PHÁT PHÁO TÍN HIỆU!!")


func trigger_spin_kick() -> void:
	if _kick_cd > 0.0 or _combat_anim_t > 0.25 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_clear_pending_combat_cues()
	_kick_cd = 3.6
	_combat_anim_t = 1.18
	_guard_active = false
	_pending_kick = true
	_play_anim("AN_DekaRobo_Spin_Kick", 0.10, 1.05, true)
	_knockback_vel += (-global_transform.basis.z) * 14.0
	_chassis_heave_vel += 3.2
	if sfx: sfx.play_mecha_sfx("mecha_turbine_shift", -3.5, 0.04, 1.22)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_pilot_action("kick")


func trigger_patarmor_flash() -> void:
	if _flash_cd > 0.0 or _combat_anim_t > 0.25 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_clear_pending_combat_cues()
	_flash_cd = 6.5
	_combat_anim_t = 1.25
	_guard_active = false
	_pending_flash = true
	_play_anim("AN_DekaRobo_PatArmor_Flash", 0.10, 1.0, true)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.03, 1.25)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_pilot_action("flash")
	if is_piloted:
		voice_line_triggered.emit("DEKARED #01 · DEKARANGER ROBO (45M)", "PATARMOR FLASH! CHỚP ĐÈN PHA LÀM CHOÁNG QUÁI VẬT!!")


func trigger_gyro_wapper() -> void:
	## [G] Canon #02 PatGyror Left-Leg Limb Skill: GYRO WAPPER Giant Energy Handcuffs Binding & Staggering Boss!
	if _wapper_cd > 0.0 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_wapper_cd = 7.5
	_wapper_active_t = 3.8
	_guard_active = false
	var tgt := _find_primary_target()
	_wapper_target = tgt
	var fwd := -global_transform.basis.z
	var aim_p := global_position + fwd * 95.0 + Vector3(0.0, 26.0, 0.0)
	if tgt != null and is_instance_valid(tgt) and tgt.get("is_ko") != true:
		var is_big: bool = (tgt is TrainingDummy and (tgt as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
		aim_p = tgt.global_position + Vector3(0.0, 36.0 if is_big else 2.0, 0.0)
		var dir := (aim_p - global_position).normalized()
		if tgt.has_method("apply_hit"):
			tgt.apply_hit(260.0, aim_p, dir, "DEKARANGER 45M · GYRO WAPPER (#02)!")
		_spawn_ground_ring(tgt.global_position + Vector3(0.0, 2.5, 0.0), Color(0.24, 0.94, 1.0), 26.0)
	justice_charge = minf(100.0, justice_charge + 15.0)
	_trigger_fx_bounce_light(aim_p, Color(0.24, 0.94, 1.0), 20.0, 120.0, 0.48)
	if sfx:
		sfx.play_mecha_sfx("mecha_knee_laser", -1.5, 0.0, 1.12)
		sfx.play_mecha_sfx("transform_lock_clank", -1.0, 0.0, 1.05)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_pilot_action("flash")
	if is_piloted:
		voice_line_triggered.emit("DEKABLUE #02 · GYRO WAPPER (45M)!", "CHÂN TRÁI #02 KHAI HỎA CÒNG ÁNH SÁNG GYRO WAPPER!! KHÓA CHẶT BOSS 3.8S! (+15% JUSTICE)")


func trigger_stop_barrier_blast() -> void:
	## [U] Canon #05 PatSignaler Left-Arm Limb Skill: STOP Energy Barrier Dome (-70% DMG 3.2s) + Crimson-Gold Counter Wave!
	if _barrier_cd > 0.0 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_barrier_cd = 8.5
	_stop_barrier_t = 3.2
	_guard_active = false
	justice_charge = minf(100.0, justice_charge + 15.0)
	var hits := _deal_melee_arc(280.0, 76.0, "DEKARANGER 45M · PATSIGNALER STOP BARRIER BLAST (#05)!", 0.65, -0.25)
	_spawn_sword_energy_wave(true)
	_spawn_ground_ring(global_position + Vector3(0.0, 4.0, 0.0), Color(1.0, 0.28, 0.58), 32.0)
	_trigger_fx_bounce_light(global_position + Vector3(0.0, 24.0, -14.0), Color(1.0, 0.30, 0.62), 22.0, 130.0, 0.52)
	shake_strength = maxf(shake_strength, 0.38 if hits > 0 else 0.22)
	if sfx:
		sfx.play_mecha_sfx("mecha_shield", -1.0, 0.0, 1.14)
		sfx.play_mecha_sfx("mecha_cannon", -2.2, 0.04, 1.18)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_pilot_action("cannon")
	if is_piloted:
		voice_line_triggered.emit("DEKAPINK #05 · STOP BARRIER BLAST (45M)!", "TAY TRÁI #05 DỰNG KHIÊN STOP GIẢM 70% SÁT THƯƠNG 3.2S + PHÓNG SÓNG PHẢN CÔNG 280 DMG!!")


func _step_limb_special_vfx(delta: float) -> void:
	if _wapper_active_t > 0.0:
		_wapper_active_t = maxf(0.0, _wapper_active_t - delta)
		var tgt_p := global_position + (-global_transform.basis.z) * 85.0 + Vector3(0.0, 26.0, 0.0)
		var is_big := true
		if is_instance_valid(_wapper_target) and _wapper_target.get("is_ko") != true:
			is_big = (_wapper_target is TrainingDummy and (_wapper_target as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
			tgt_p = _wapper_target.global_position + Vector3(0.0, 36.0 if is_big else 2.0, 0.0)
			if _wapper_target is CharacterBody3D:
				(_wapper_target as CharacterBody3D).velocity *= maxf(0.0, 1.0 - delta * 6.5)
		if _wapper_root != null:
			_wapper_root.visible = (_wapper_active_t > 0.02)
			_wapper_root.global_position = tgt_p
			var rad := 23.0 if is_big else 3.2
			_wapper_ring_a.scale = Vector3.ONE * rad
			_wapper_ring_b.scale = Vector3.ONE * (rad * 0.90)
			_wapper_ring_a.rotation = Vector3(deg_to_rad(24.0), _time * 4.2, deg_to_rad(14.0))
			_wapper_ring_b.rotation = Vector3(deg_to_rad(-24.0), -_time * 4.8, deg_to_rad(-18.0))
		if _wapper_beam != null:
			if _wapper_active_t > 2.4:
				var p0 := global_transform * Vector3(-9.5, 18.0, -6.5)
				var diff := tgt_p - p0
				var dist := diff.length()
				if dist > 0.5:
					_wapper_beam.visible = true
					_wapper_beam.global_position = (p0 + tgt_p) * 0.5
					var dir := diff / dist
					_wapper_beam.look_at(_wapper_beam.global_position + dir, Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT)
					_wapper_beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
					_wapper_beam.scale = Vector3(1.25, dist, 1.25)
			else:
				_wapper_beam.visible = false
	else:
		if _wapper_root != null: _wapper_root.visible = false
		if _wapper_beam != null: _wapper_beam.visible = false

	if _stop_barrier_t > 0.0:
		_stop_barrier_t = maxf(0.0, _stop_barrier_t - delta)
		if _stop_dome != null:
			_stop_dome.visible = (_stop_barrier_t > 0.02) and not (is_piloted and is_first_person)
			if _stop_dome.visible:
				_stop_dome.rotation.y += delta * 2.1
				var sdm := _stop_dome.material_override as ShaderMaterial
				if sdm != null:
					sdm.set_shader_parameter("pulse", 1.12 + 0.35 * sin(_time * 16.0))
	elif _stop_dome != null:
		_stop_dome.visible = false


func trigger_justice_flash() -> void:
	if _ultimate_active or _stagger_t > 0.0 or _knockdown_t > 0.0:
		return
	if justice_charge < 40.0:
		if is_piloted:
			voice_line_triggered.emit("DEKARANGER ROBO (45M)", "Chưa đủ năng lượng JUSTICE FLASH! (%d%% / 40%%)" % int(justice_charge))
		return
	_clear_pending_combat_cues()
	justice_charge = maxf(0.0, justice_charge - 60.0)
	_ultimate_active = true
	_guard_active = false
	_combat_anim_t = 2.38
	_pending_jf_charge = true
	_pending_jf_s1 = true
	_pending_jf_s2 = true
	_sword_trail_active = true
	_sword_trail_gold = true
	_prev_sword_tip = _bone_world_pos(_bone_sword_tip, Vector3(-11.0, 24.0, -24.0))
	shake_strength = 0.55
	_play_anim("AN_DekaRobo_Ultimate_JusticeFlash", 0.12, 1.0, true)
	if sfx:
		sfx.play_mecha_sfx("volcanic_buster_charge", -2.0, 0.0, 1.18)
		sfx.play_sfx("sword_draw", -1.5, 0.0, 0.72)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_pilot_action("ultimate")
	if is_piloted:
		cinema_beat_triggered.emit(Color(0.24, 0.92, 1.0), 0.22, 0.74, 2.35, 0.95, true)
		voice_line_triggered.emit("DEKARED #01 · DEKARANGER ROBO (45M)", "JUDGEMENT SWORD — JUSTICE FLASH!! 5 CHIẾN XA PATMACHINES THI HÀNH CÔNG LÝ!!")


func trigger_rollcall() -> void:
	if _combat_anim_t > 0.2 or _ultimate_active:
		return
	_clear_pending_combat_cues()
	_combat_anim_t = 2.00
	justice_charge = minf(100.0, justice_charge + 15.0)
	_play_anim("AN_DekaRobo_Hero_RollCall", 0.14, 1.0, true)
	# Real Toei `lfel_075.jpg` Heroic Dry-Ice CO2 Ground Mist Roll around legs!
	_spawn_co2_steam_plume(global_position + Vector3(0.0, 2.2, 0.0), Vector3.UP, 18)
	_trigger_fx_bounce_light(global_position + Vector3(0.0, 22.0, -14.0), Color(0.28, 0.90, 1.0), 16.0, 110.0, 0.48)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.02, 1.12)
		sfx.play_sfx("sword_draw", -2.5, 0.03, 0.75)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_pilot_action("rollcall")
	if is_piloted:
		voice_line_triggered.emit("DEKARED #01 · DEKARANGER ROBO (45M)", "HỢP THỂ 5 XE: PAT STRIKER · PAT GYROR · PAT RAILER · PAT ARMOR · PAT SIGNALER! (+15% JUSTICE)")


func trigger_hit_stagger(source_pos: Vector3) -> void:
	_clear_pending_combat_cues()
	_stagger_t = 0.85
	_combat_anim_t = 0.85
	_ultimate_active = false
	var push := (global_position - source_pos)
	push.y = 0.0
	if push.length_squared() < 0.01: push = global_transform.basis.z
	_knockback_vel = push.normalized() * 14.0
	_play_anim("AN_DekaRobo_Hit_Stagger", 0.08, 1.0, true)
	if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -1.5, 0.04, 1.12)
	if cockpit != null and is_piloted and is_first_person:
		var ldir := global_transform.basis.inverse() * push.normalized()
		cockpit.trigger_combat_impulse("boss_hit", 0.92, ldir, false)


func trigger_knockdown(source_pos: Vector3) -> void:
	_clear_pending_combat_cues()
	_knockdown_t = 2.00
	_combat_anim_t = 2.00
	_ultimate_active = false
	poise = max_poise
	_knockdown_immunity_t = 14.0
	var push := (global_position - source_pos)
	push.y = 0.0
	if push.length_squared() < 0.01: push = global_transform.basis.z
	_knockback_vel = push.normalized() * 20.0
	_play_anim("AN_DekaRobo_Knockdown_Recover", 0.08, 1.0, true)
	if sfx:
		sfx.play_mecha_sfx("mecha_armor_hit", -0.5, 0.03, 1.05)
		sfx.play_mecha_sfx("mecha_step", -1.0, 0.04, 1.14)
	if cockpit != null and is_piloted and is_first_person:
		var ldir := global_transform.basis.inverse() * push.normalized()
		cockpit.trigger_combat_impulse("knockdown", 1.25, ldir, false)


func take_mecha_damage(raw_dmg: float, source_pos: Vector3) -> Dictionary:
	var final_dmg := raw_dmg
	var label := "DEKARANGER ROBO TRÚNG ĐÒN!"
	if _guard_active:
		if (_time - _guard_press_t) <= 0.48:
			final_dmg = 0.0
			poise = minf(max_poise, poise + 38.0)
			justice_charge = minf(100.0, justice_charge + 25.0)
			label = "PHẢN CHẮN HOÀN HẢO (+25% JUSTICE)!"
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", -0.5, 0.02, 1.15)
				sfx.play_sfx("deflect", -0.5, 0.03, 0.90)
			_spawn_ground_ring(global_position + Vector3(0.0, 22.0, 0.0), Color(1.0, 0.90, 0.25), 18.0)
			_trigger_fx_bounce_light(global_position + Vector3(0.0, 22.0, -10.0), Color(1.0, 0.90, 0.25), 22.0, 120.0, 0.34)
		else:
			final_dmg = raw_dmg * 0.20
			poise = maxf(18.0, poise - maxf(4.0, raw_dmg * 0.014))
			label = "GIÁP PATMACHINES CHẶN 80%!"
			if sfx: sfx.play_mecha_sfx("mecha_shield", -2.5, 0.04, 1.12)
			_trigger_fx_bounce_light(global_position + Vector3(0.0, 22.0, -10.0), Color(0.28, 0.88, 1.0), 14.0, 105.0, 0.28)
	elif _stop_barrier_t > 0.0:
		final_dmg = raw_dmg * 0.30
		poise = maxf(24.0, poise - maxf(3.0, raw_dmg * 0.012))
		label = "MÀN CHẮN PATSIGNALER STOP (-70% DMG)!"
		if sfx: sfx.play_mecha_sfx("mecha_shield", -2.0, 0.04, 1.15)
		_spawn_ground_ring(global_position + Vector3(0.0, 22.0, 0.0), Color(1.0, 0.32, 0.64), 22.0)
	elif _ultimate_active:
		final_dmg = raw_dmg * 0.65
		poise = maxf(15.0, poise - clampf(raw_dmg * 0.024, 6.0, 20.0))
		label = "SIÊU GIÁP JUSTICE FLASH · CHỐNG NGÃ!"
		if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -2.0, 0.04, 1.12)
	else:
		_poise_regen_delay = 2.6
		var poise_dmg := 12.0 if raw_dmg < 300.0 else (26.0 if raw_dmg < 550.0 else (44.0 if raw_dmg < 750.0 else 58.0))
		poise = maxf(0.0, poise - poise_dmg)
		if poise <= 0.0 and _knockdown_immunity_t <= 0.0 and raw_dmg >= 550.0:
			trigger_knockdown(source_pos)
		elif poise <= 0.0:
			poise = 52.0
			trigger_hit_stagger(source_pos)
			label = "CON QUAY CÂN BẰNG GIỮ VỮNG · CHỐNG NGÃ!"
		elif poise <= 36.0 and raw_dmg >= 550.0:
			trigger_hit_stagger(source_pos)
		else:
			var push_f := (global_position - source_pos)
			push_f.y = 0.0
			if push_f.length_squared() > 0.01:
				_knockback_vel = push_f.normalized() * 8.0
			if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -1.8, 0.04, 1.10)
			label = "GIÁP PATMACHINES CHỊU ĐÒN (ỔN ĐỊNH %d%%)!" % int(poise)
	hp = maxf(400.0, hp - final_dmg)
	shake_strength = maxf(shake_strength, 0.55 if final_dmg > 150.0 else 0.22)
	# Real 2004 Toei `ep49/e_038.jpg` Hit Reaction: Practical Torso Pyro Fireball + Oily Black Soot + Jagged Electric-Blue Lightning Arcs!
	if raw_dmg >= 100.0:
		var hit_hull := global_position + Vector3(randf_range(-5.5, 5.5), 26.5, -7.5)
		var is_pg := _guard_active and ((_time - _guard_press_t) <= 0.48)
		_spawn_electric_arcs_on_hull(hit_hull, 6 if not is_pg else 8, 11.5, 0.68, is_pg)
		if not is_pg:
			_spawn_toei_pyro_explosion(hit_hull, clampf(raw_dmg / 320.0, 0.60, 1.35), true)
	if cockpit != null and is_piloted and is_first_person:
		var push_v := (global_position - source_pos)
		push_v.y = 0.0
		var ldir := global_transform.basis.inverse() * (push_v.normalized() if push_v.length_squared() > 0.01 else global_transform.basis.z)
		if _guard_active:
			var is_parry := (_time - _guard_press_t) <= 0.48
			cockpit.trigger_combat_impulse("perfect_parry" if is_parry else "guard_block", 0.65 if is_parry else 0.78, ldir, true)
		else:
			cockpit.trigger_combat_impulse("boss_hit", clampf(raw_dmg / 420.0, 0.45, 1.25), ldir, false)
	mecha_damage_taken.emit(final_dmg, label)
	return {"damage": final_dmg, "label": label}


func _find_primary_target() -> Node3D:
	if is_instance_valid(_cached_boss) and _cached_boss.entity_enabled and not _cached_boss.is_ko:
		return _cached_boss
	_cached_boss = null
	var now_s := float(Time.get_ticks_msec()) * 0.001
	if now_s - _target_miss_t < 0.35:
		return null
	if now_s - _grp_cache_t >= 1.0 or _grp_dummies_cache.is_empty():
		_grp_cache_t = now_s
		_grp_dummies_cache = get_tree().get_nodes_in_group("training_dummies")
		_grp_mechas_cache = get_tree().get_nodes_in_group("giant_mechas")
	if now_s - _grp_enemies_t >= 0.75:
		_grp_enemies_t = now_s
		_grp_enemies_cache = get_tree().get_nodes_in_group("alienizer_enemies")
	var best_other: Node3D = null
	var best_d := 420.0
	for arr in [_grp_dummies_cache, _grp_enemies_cache]:
		for n in arr:
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			if n.get("is_ko") == true or n.get("entity_enabled") == false:
				continue
			if n is TrainingDummy and (n as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID:
				_cached_boss = n as TrainingDummy
				return n as Node3D
			var d := global_position.distance_to((n as Node3D).global_position)
			if d < best_d:
				best_d = d
				best_other = n as Node3D
	if best_other == null:
		_target_miss_t = now_s
	return best_other


func _deal_melee_arc(dmg: float, reach: float, atk_name: String, stun_s: float = 0.0, cone_dot: float = 0.25) -> int:
	var hits := 0
	var fwd := -global_transform.basis.z
	var fwd_flat := Vector3(fwd.x, 0.0, fwd.z)
	fwd_flat = fwd_flat.normalized() if fwd_flat.length_squared() > 0.0001 else Vector3.FORWARD
	var center := global_position + fwd_flat * (reach * 0.45) + Vector3(0.0, 22.0, 0.0)
	_refresh_target_groups()
	for grp_arr in [_grp_dummies_cache, _grp_enemies_cache]:
		for n in grp_arr:
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			if n.get("is_ko") == true or n.get("entity_enabled") == false:
				continue
			var np: Vector3 = (n as Node3D).global_position
			var rel_xz := Vector3(np.x - global_position.x, 0.0, np.z - global_position.z)
			var d_xz := rel_xz.length()
			if d_xz > reach:
				continue
			if cone_dot > -0.99 and d_xz > 22.0:
				if (rel_xz / maxf(d_xz, 0.001)).dot(fwd_flat) < cone_dot:
					continue
			var is_giant := (n is TrainingDummy and (n as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
			var hit_p := np + Vector3(0.0, 24.0 if is_giant else 1.1, 0.0)
			if n.has_method("apply_hit"):
				n.apply_hit(dmg, hit_p, fwd_flat, atk_name)
				hits += 1
			elif n.has_method("take_damage"):
				n.take_damage(dmg, fwd_flat, atk_name)
				hits += 1
			if is_giant and n.has_method("apply_giant_impulse"):
				n.apply_giant_impulse(fwd_flat * clampf(dmg * 0.042, 10.0, 28.0))
			elif not is_giant and n.has_method("apply_trample_launch"):
				n.apply_trample_launch(fwd_flat * 18.0 + Vector3(0.0, 7.5, 0.0))
			if stun_s > 0.0 and is_giant and n is TrainingDummy:
				var td := n as TrainingDummy
				if not td.is_ko:
					td._ai_attack_cd = maxf(td._ai_attack_cd, stun_s + 1.5)
					td._ai_charge_timer = 0.0
					if td.has_method("_enter_boss_state"):
						td._enter_boss_state(TrainingDummy.BossState.HIT_STAGGER, stun_s)
	if hits > 0:
		justice_charge = minf(100.0, justice_charge + (14.0 if not _ultimate_active else 0.0))
		shake_strength = maxf(shake_strength, 0.48)
		ground_quake_impulse.emit(center, 0.85)
		_spawn_ground_ring(Vector3(center.x, 0.35, center.z), Color(1.0, 0.86, 0.24) if _ultimate_active else Color(0.28, 0.94, 1.0), 22.0)
		_spawn_toei_pyro_explosion(center, 1.25 if _ultimate_active else 0.88, true)
	return hits


func _fire_signal_cannon_bolt() -> void:
	var muz := _bone_world_pos(_bone_muzzle, Vector3(11.0, 24.5, -12.0))
	var fwd := -global_transform.basis.z
	var tgt := _find_primary_target()
	var dir := fwd
	if tgt != null and global_position.distance_to(tgt.global_position) < 340.0:
		var aim_p := tgt.global_position + Vector3(0.0, 32.0 if (tgt is TrainingDummy and (tgt as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID) else 1.2, 0.0)
		var to_v := aim_p - muz
		var to_flat := Vector3(to_v.x, 0.0, to_v.z)
		if to_flat.length_squared() > 0.01 and to_flat.normalized().dot(fwd) > 0.35:
			dir = to_v.normalized()
	var sig_col := _cannon_shot_seq % 3 # Real TV Show Tri-Signal Cannon: 0=Red -> 1=Yellow -> 2=Cyan-Blue!
	_cannon_shot_seq += 1
	var bolt_rig := _spawn_plasma_bolt_node(muz + dir * 4.5, dir, sig_col)
	_spawn_muzzle_flash(muz, dir, sig_col)
	_active_bolts.append({"node": bolt_rig["root"], "rig": bolt_rig, "dir": dir, "speed": 265.0, "life": 1.8, "dmg": 165.0})
	if sfx:
		sfx.play_mecha_sfx("mecha_cannon", -2.0, 0.05, 1.22 if sig_col == 0 else (1.15 if sig_col == 1 else 1.08))
	# Newton's 3rd Law Signal Cannon plasma recoil pushback + chassis tilt!
	_knockback_vel += global_transform.basis.z * 6.8
	_chassis_pitch_vel -= 8.5
	_chassis_heave_vel -= 2.0
	shake_strength = maxf(shake_strength, 0.24)
	if cockpit != null and is_piloted and is_first_person:
		cockpit.trigger_combat_impulse("cannon_shot", 0.58)


var _ring_mat_cache: Dictionary = {}

func _spawn_ground_ring(pos: Vector3, col: Color, max_r: float = 16.0) -> void:
	var ckey := col.to_rgba32()
	var mat: StandardMaterial3D = _ring_mat_cache.get(ckey, null)
	if mat == null:
		mat = _mk_em(Color(col.r, col.g, col.b, 0.85), 3.6, true)
		_ring_mat_cache[ckey] = mat
	var mi := _acquire_vfx_mi(_pool_vfx_ring, _mesh_ring, mat)
	mi.global_position = pos
	mi.scale = Vector3(2.5, 0.28, 2.5)
	_active_vfx.append({"node": mi, "life": 0.45, "max_life": 0.45, "kind": "ring", "max_r": max_r})


func _spawn_x_justice_slash() -> void:
	## Zero-Alloc Pooled Curved Plasma Crescent X-Slash + Central Impact Starburst!
	var fwd := -global_transform.basis.z
	var center := global_position + fwd * 30.0 + Vector3(0.0, 24.0, 0.0)
	for ang_d in [-40.0, 40.0]:
		var arc := _acquire_vfx_mi(_pool_vfx_crescent, _mesh_crescent, _mat_beam_gold)
		arc.global_position = center
		arc.rotation = Vector3(0.0, rotation.y, 0.0)
		arc.rotate_object_local(Vector3.FORWARD, deg_to_rad(ang_d))
		arc.scale = Vector3(1.18, 1.18, 1.18)
		_active_vfx.append({"node": arc, "life": 0.65, "max_life": 0.65, "kind": "slash_x", "fwd": fwd})
	var core_f := _acquire_vfx_mi(_pool_vfx_sphere, _mesh_flash_sph, _mat_beam_gold)
	core_f.global_position = center + fwd * 4.5
	core_f.scale = Vector3(4.2, 4.2, 4.2)
	_active_vfx.append({"node": core_f, "life": 0.42, "max_life": 0.42, "kind": "flash_dome", "max_r": 12.0})


func _spawn_flash_dome() -> void:
	## Zero-Alloc PatArmor Flash: Twin Volumetric Floodlight Shafts + Precompiled Chest Fresnel Glint (0 runtime shader compile!)
	_patarmor_flood_t = 1.15
	var origin := _bone_world_pos(_bone_flash, Vector3(0.0, 34.0, -8.5))
	var sp := _acquire_vfx_mi(_pool_vfx_sphere, _mesh_flash_sph, _mat_flash_glint)
	sp.global_position = origin
	sp.scale = Vector3.ONE * 1.8
	_active_vfx.append({"node": sp, "life": 0.20, "max_life": 0.20, "kind": "flash_dome", "max_r": 5.2})
	_spawn_co2_steam_plume(global_position + (-global_transform.basis.z) * 14.0 + Vector3(0.0, 6.0, 0.0), -global_transform.basis.z, 12)
	_trigger_fx_bounce_light(origin + (-global_transform.basis.z) * 18.0, Color(1.0, 0.98, 0.82), 24.0, 140.0, 0.95)
	if is_piloted:
		cinema_beat_triggered.emit(Color(1.0, 0.98, 0.84), 0.18, 0.34, 0.95, 0.85, false)


func _spawn_sword_energy_wave(is_gold: bool = false) -> void:
	## Zero-Alloc Pooled Judgement Sword Flying Diagonal Plasma Slash Wave!
	var fwd := -global_transform.basis.z
	var center := global_position + fwd * 22.0 + Vector3(0.0, 24.0, 0.0)
	var arc := _acquire_vfx_mi(_pool_vfx_crescent, _mesh_crescent, _mat_beam_gold if is_gold else _mat_wave_cyan)
	arc.global_position = center
	arc.rotation = Vector3(0.0, rotation.y, 0.0)
	arc.rotate_object_local(Vector3.FORWARD, deg_to_rad(-36.0 if not is_gold else 36.0))
	arc.scale = Vector3(1.55, 1.55, 1.55)
	_active_vfx.append({"node": arc, "life": 0.62, "max_life": 0.62, "kind": "slash_x", "fwd": fwd * 1.35})
	_spawn_electric_arcs_on_hull(_bone_world_pos(_bone_sword_tip, Vector3(10.0, 24.0, -20.0)), 4, 8.0, 0.42, is_gold)


func _spawn_footstep_dust_debris(center_w: Vector3, intensity: float = 1.0, with_sparks: bool = false) -> void:
	var it := clampf(intensity, 0.55, 1.75)
	var pc := clampi(int(round(7.0 * it)), 4, 14)
	for i in pc:
		if _dust_list.size() >= 48:
			break
		var ang := float(i) * TAU / float(pc) + randf_range(-0.3, 0.3)
		var rad := randf_range(2.2, 6.8) * it
		var s0 := randf_range(0.70, 1.25) * it
		_dust_list.append({
			"pos": Vector3(center_w.x + cos(ang) * rad, randf_range(0.9, 2.5), center_w.z + sin(ang) * rad),
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": Vector3(cos(ang) * randf_range(6.0, 14.0), randf_range(3.5, 8.5), sin(ang) * randf_range(6.0, 14.0)) * it,
			"t": 0.0, "dur": randf_range(1.05, 1.75), "s0": s0, "s1": s0 * 2.4,
			"aspect": Vector3(1.05, 0.88, 1.05), "seed": randf_range(0.0, 28.0)
		})
	for _di in clampi(int(round(6.0 * it)), 3, 12):
		if _debris_list.size() >= 40:
			break
		var a2 := randf_range(0.0, TAU)
		var spd := randf_range(10.0, 24.0) * it
		_debris_list.append({
			"pos": Vector3(center_w.x + cos(a2) * randf_range(2.5, 7.5), randf_range(0.8, 2.0), center_w.z + sin(a2) * randf_range(2.5, 7.5)),
			"rot": Vector3.ZERO,
			"vel": Vector3(cos(a2) * spd, randf_range(12.0, 22.0) * it, sin(a2) * spd),
			"rot_v": Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
			"t": 0.0, "dur": randf_range(1.10, 1.65), "bounced": false, "base_s": Vector3.ONE * randf_range(0.55, 1.15)
		})
	if with_sparks:
		for _si in clampi(int(round(14.0 * it)), 8, 22):
			if _sparks_list.size() >= 64:
				break
			var d_sp := Vector3(randf_range(-1.0, 1.0), randf_range(0.25, 1.1), randf_range(-1.0, 1.0)).normalized()
			_sparks_list.append({
				"pos": center_w + d_sp * randf_range(1.5, 4.5),
				"vel": d_sp * randf_range(18.0, 38.0) * it,
				"t": 0.0, "dur": randf_range(0.42, 0.74), "base_s": Vector3(0.95, 0.95, 1.45)
			})


func _spawn_co2_steam_plume(center_w: Vector3, dir_w: Vector3, count: int = 12) -> void:
	## Real Toei `lfel_075.jpg` Practical Dry-Ice CO2 Mist Cloud rolling around legs!
	var nd := dir_w.normalized() if dir_w.length_squared() > 0.01 else Vector3.UP
	for i in count:
		if _steam_list.size() >= 40:
			break
		var ang := float(i) * TAU / float(maxi(1, count)) + randf_range(-0.3, 0.3)
		var rad := randf_range(2.5, 9.5)
		var s0 := randf_range(0.95, 1.65)
		_steam_list.append({
			"pos": center_w + Vector3(cos(ang) * rad, randf_range(0.4, 3.0), sin(ang) * rad),
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": nd * randf_range(4.0, 11.0) + Vector3(cos(ang) * randf_range(5.0, 12.0), randf_range(1.5, 4.5), sin(ang) * randf_range(5.0, 12.0)),
			"t": 0.0, "dur": randf_range(1.15, 1.85), "s0": s0, "s1": s0 * 2.55,
			"aspect": Vector3(1.15, 0.85, 1.15), "seed": randf_range(0.0, 28.0)
		})


func _trigger_fx_bounce_light(pos_w: Vector3, col: Color, energy: float = 20.0, rng_m: float = 125.0, dur: float = 0.42, use_blackbody: bool = false) -> void:
	if _fx_bounce_lights.is_empty():
		return
	var slot: Dictionary = _fx_bounce_lights[_fx_bounce_idx]
	_fx_bounce_idx = (_fx_bounce_idx + 1) % _fx_bounce_lights.size()
	var bl := slot["light"] as OmniLight3D
	bl.global_position = pos_w
	bl.light_color = GlbLoaderUtil.kelvin_to_blackbody(6500.0) if use_blackbody else col
	bl.omni_range = rng_m
	bl.light_energy = energy
	bl.visible = true
	slot["t"] = 0.0
	slot["dur"] = dur
	slot["base_e"] = energy
	slot["bb"] = use_blackbody


func _spawn_toei_pyro_explosion(center_w: Vector3, intensity: float = 1.0, with_sparks: bool = true) -> void:
	## Authentic 2004 Toei Miniature Gasoline Pyro + Pitch-Black Oily Diesel Soot (`ep49/e_039.jpg`) + Titanium Squib Sparks (`lfel_034.jpg`) + Planck Blackbody Bounce Light!
	var it := clampf(intensity, 0.40, 1.75)
	_trigger_fx_bounce_light(center_w + Vector3(0.0, 5.0, 0.0), Color(1.0, 0.54, 0.14), 12.5 * it, 130.0, 1.85, true)
	var p_cnt := clampi(int(round(6.0 * it)), 3, 10)
	for i in p_cnt:
		if _pyro_list.size() >= 44:
			break
		var ang := float(i) * TAU / float(p_cnt) + randf_range(-0.35, 0.35)
		var s0 := randf_range(0.95, 1.85) * it
		_pyro_list.append({
			"pos": center_w + Vector3(cos(ang) * randf_range(1.2, 5.5) * it, randf_range(-1.2, 4.2) * it, sin(ang) * randf_range(1.2, 5.5) * it),
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": Vector3(cos(ang) * randf_range(3.5, 9.5), randf_range(4.5, 11.0), sin(ang) * randf_range(3.5, 9.5)) * it,
			"t": 0.0, "dur": randf_range(0.42, 0.72), "s0": s0, "s1": s0 * 2.25,
			"aspect": Vector3(1.0, 1.12, 1.0), "seed": randf_range(0.0, 32.0)
		})
	for j in clampi(int(round(6.0 * it)), 3, 12):
		if _soot_list.size() >= 44:
			break
		var ang_s := float(j) * TAU / 6.0 + randf_range(-0.3, 0.3)
		var s0_s := randf_range(1.3, 2.4) * it
		_soot_list.append({
			"pos": center_w + Vector3(cos(ang_s) * randf_range(1.8, 7.5) * it, randf_range(1.5, 7.0) * it, sin(ang_s) * randf_range(1.8, 7.5) * it),
			"rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": Vector3(cos(ang_s) * randf_range(2.5, 7.5), randf_range(7.0, 14.0), sin(ang_s) * randf_range(2.5, 7.5)) * it,
			"t": 0.0, "dur": randf_range(1.20, 1.95), "s0": s0_s, "s1": s0_s * 2.45,
			"aspect": Vector3(1.05, 1.10, 1.05), "seed": randf_range(0.0, 32.0)
		})
	if with_sparks:
		for _si in clampi(int(round(16.0 * it)), 8, 24):
			if _sparks_list.size() >= 64:
				break
			var ds := Vector3(randf_range(-1.0, 1.0), randf_range(0.15, 1.15), randf_range(-1.0, 1.0)).normalized()
			_sparks_list.append({
				"pos": center_w + ds * randf_range(1.2, 4.2),
				"vel": ds * randf_range(22.0, 46.0) * it,
				"t": 0.0, "dur": randf_range(0.42, 0.76), "base_s": Vector3(1.0, 1.0, 1.55) * clampf(it, 0.8, 1.35)
			})


func _spawn_electric_arcs_on_hull(center_w: Vector3, count: int = 5, radius: float = 11.0, dur: float = 0.54, is_gold: bool = false) -> void:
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
		mat.set_shader_parameter("arc_glow", Vector3(1.0, 0.68, 0.12) if is_gold else Vector3(0.26, 0.56, 1.0))
		mat.set_shader_parameter("intensity", 2.3)
		mat.set_shader_parameter("seed", randf_range(1.0, 99.0))
		mi.visible = true
		mi.global_position = global_transform * l_off
		mi.rotation = Vector3(randf_range(-0.9, 0.9), randf_range(0.0, TAU), randf_range(-1.2, 1.2))
		mi.scale = Vector3.ONE * randf_range(0.85, 1.38)
		placed += 1


func _step_puff_mm(list: Array[Dictionary], mmi: MultiMeshInstance3D, dt: float, rise_y: float) -> void:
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
		var pos: Vector3 = (p["pos"] as Vector3) + (p["vel"] as Vector3) * dt * (1.0 - frac * 0.62)
		pos.y = maxf(0.65, pos.y + rise_y * dt)
		p["pos"] = pos
		var sc := lerpf(float(p["s0"]), float(p["s1"]), smoothstep(0.0, 1.0, frac))
		mm.set_instance_transform(w, Transform3D(Basis.from_euler(p["rot"] as Vector3).scaled((p["aspect"] as Vector3) * sc), pos))
		mm.set_instance_custom_data(w, Color(maxf(0.02, 1.0 - frac), float(p["seed"]), 0.0, 0.0))
		if w != i:
			list[w] = p
		w += 1
	if w < list.size():
		list.resize(w)
	mm.visible_instance_count = w
	mmi.visible = (w > 0)


func _step_practical_vfx(dt: float) -> void:
	_step_puff_mm(_dust_list, _mm_dust, dt, 1.0)
	_step_puff_mm(_steam_list, _mm_steam, dt, 2.2)
	_step_puff_mm(_pyro_list, _mm_pyro, dt, 3.8)
	_step_puff_mm(_soot_list, _mm_soot, dt, 6.2)
	for bl_s in _fx_bounce_lights:
		var dur_b := float(bl_s["dur"])
		if dur_b <= 0.0: continue
		var nt_b := float(bl_s["t"]) + dt
		var bl_n := bl_s["light"] as OmniLight3D
		if nt_b >= dur_b:
			bl_s["dur"] = 0.0; bl_n.light_energy = 0.0; bl_n.visible = false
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
	if _mm_debris != null:
		var dmm := _mm_debris.multimesh
		var dw := 0
		for di in _debris_list.size():
			var d: Dictionary = _debris_list[di]
			var nt := float(d["t"]) + dt
			var dur := maxf(0.05, float(d["dur"]))
			if nt >= dur: continue
			d["t"] = nt
			var v := (d["vel"] as Vector3) + Vector3(0.0, -34.0 * dt, 0.0)
			var p := (d["pos"] as Vector3) + v * dt
			if p.y < 0.25 and v.y < 0.0:
				p.y = 0.25
				if not bool(d["bounced"]):
					d["bounced"] = true; v.y = -v.y * 0.36; v.x *= 0.62; v.z *= 0.62
				else:
					v *= 0.25; v.y = 0.0
			var rot := (d["rot"] as Vector3) + (d["rot_v"] as Vector3) * dt
			d["pos"] = p; d["vel"] = v; d["rot"] = rot
			dmm.set_instance_transform(dw, Transform3D(Basis.from_euler(rot).scaled((d["base_s"] as Vector3) * (1.0 - (nt / dur) * 0.45)), p))
			if dw != di: _debris_list[dw] = d
			dw += 1
		if dw < _debris_list.size(): _debris_list.resize(dw)
		dmm.visible_instance_count = dw; _mm_debris.visible = (dw > 0)
	if _mm_sparks != null:
		var smm := _mm_sparks.multimesh
		var sw := 0
		for si in _sparks_list.size():
			var sp: Dictionary = _sparks_list[si]
			var nt := float(sp["t"]) + dt
			var dur := maxf(0.05, float(sp["dur"]))
			if nt >= dur: continue
			sp["t"] = nt
			var frac := nt / dur
			var v := (sp["vel"] as Vector3) + Vector3(0.0, -30.0 * dt, 0.0)
			var p := (sp["pos"] as Vector3) + v * dt
			if p.y < 0.2 and v.y < 0.0:
				p.y = 0.2; v.y = -v.y * 0.42
			sp["pos"] = p; sp["vel"] = v
			var vn := v.normalized() if v.length_squared() > 0.05 else Vector3.UP
			var bas := Basis.looking_at(vn, Vector3.RIGHT if absf(vn.y) > 0.96 else Vector3.UP)
			var sc_s: Vector3 = (sp["base_s"] as Vector3) * Vector3(1.0 - frac * 0.65, 1.0 - frac * 0.65, clampf(v.length() / 22.0, 0.5, 1.8) * (1.0 - frac * 0.5))
			smm.set_instance_transform(sw, Transform3D(bas.scaled(sc_s), p))
			if sw != si: _sparks_list[sw] = sp
			sw += 1
		if sw < _sparks_list.size(): _sparks_list.resize(sw)
		smm.visible_instance_count = sw; _mm_sparks.visible = (sw > 0)
	# Step High-Voltage Electric Arcs, Coral-Pink Vernier Thrusters, PatArmor Floodlight Shafts & Chest Anamorphic Streak!
	for slot in _electric_arcs:
		var dur := float(slot["dur"])
		if dur <= 0.0: continue
		var nt := float(slot["t"]) + dt
		var mi := slot["node"] as MeshInstance3D
		if nt >= dur:
			slot["dur"] = 0.0; mi.visible = false; continue
		slot["t"] = nt
		mi.global_position = global_transform * (slot["local_off"] as Vector3)
		(slot["mat"] as ShaderMaterial).set_shader_parameter("intensity", (1.0 - nt / dur) * 2.4)
	var show_thr := combined_active and (_is_airborne or speed_kmh > 78.0 or String(_cur_anim) == "AN_DekaRobo_Spin_Kick")
	for tc in _thruster_cones:
		tc.visible = show_thr
		if show_thr:
			var sc_t := 0.88 + 0.24 * sin(_time * 52.0)
			tc.scale = Vector3(sc_t, 1.15 if _is_airborne else 0.78, sc_t)
	if _patarmor_flood_t > 0.0:
		_patarmor_flood_t = maxf(0.0, _patarmor_flood_t - dt)
		var f_on := _patarmor_flood_t > 0.0
		var ff := sin(clampf(_patarmor_flood_t / 1.15, 0.0, 1.0) * PI)
		for fc in _patarmor_flood_cones:
			fc.visible = f_on
			if f_on:
				fc.scale = Vector3(0.65 + ff * 0.55, 1.0, 0.65 + ff * 0.55)
		if _patarmor_flood_bar != null:
			_patarmor_flood_bar.visible = f_on
			if f_on:
				_patarmor_flood_bar.scale = Vector3(0.6 + ff * 0.9, 0.7 + ff * 0.7, 1.0)
	elif _patarmor_flood_cones.size() > 0 and _patarmor_flood_cones[0].visible:
		for fc in _patarmor_flood_cones: fc.visible = false
		if _patarmor_flood_bar != null: _patarmor_flood_bar.visible = false
	if _chest_anamorphic_bar != null:
		var show_bar := combined_active and not (is_piloted and is_first_person) and (alert_active or police_overdrive or _ultimate_active or env_night_factor > 0.35 or String(_cur_anim) == "AN_DekaRobo_Hero_RollCall")
		_chest_anamorphic_bar.visible = show_bar
		if show_bar:
			var bp := 0.45 + 0.55 * maxf(0.0, sin(_time * 8.4))
			_chest_anamorphic_bar.scale = Vector3(0.65 + bp * 0.75, 0.72 + bp * 0.65, 1.0)


func _step_anim_cues(delta: float) -> void:
	if _anim == null or not _anim.is_playing():
		return
	var pos := _anim.current_animation_position
	var an := String(_cur_anim)

	# Footstep cadence synced to baked keyframe timestamps (4,600-ton weighty Sentai mecha thud + camera seismic drop!)
	if an == "AN_DekaRobo_Walk" or an == "AN_DekaRobo_Walk_Back" or an == "AN_DekaRobo_Run_Dash" or an.begins_with("AN_DekaRobo_Strafe_"):
		var steps := [0.02, 0.42] if an == "AN_DekaRobo_Run_Dash" else ([0.53, 0.82] if an.begins_with("AN_DekaRobo_Strafe_") else [0.02, 0.62])
		for st in steps:
			if not _is_airborne and _prev_anim_pos >= 0.0 and ((_prev_anim_pos < st and pos >= st) or (pos < _prev_anim_pos and st <= pos)):
				_step_side = -_step_side
				var st_int := 1.25 if an == "AN_DekaRobo_Run_Dash" else 0.90
				if sfx:
					sfx.play_mecha_sfx("mecha_step", (-2.5 if an == "AN_DekaRobo_Run_Dash" else -3.8) if is_piloted else -9.5, 0.04, 0.90 if an == "AN_DekaRobo_Run_Dash" else 0.96)
				_spawn_ground_ring(global_position + Vector3(0.0, 0.25, 0.0), Color(0.68, 0.86, 1.0), 10.5 * st_int)
				_spawn_footstep_dust_debris(global_position + global_transform.basis * Vector3(_step_side * 5.2, 0.5, 0.0), st_int, an == "AN_DekaRobo_Run_Dash")
				_chassis_heave_vel -= 2.8 * st_int
				_chassis_roll_vel += _step_side * 9.5 * st_int
				if is_piloted:
					shake_strength = maxf(shake_strength, 0.16 * st_int)
					_cam_drop_vel -= 6.8 * st_int
					_cam_roll_vel += _step_side * 6.5 * st_int
					ground_quake_impulse.emit(global_position, 0.42 * st_int)
					if cockpit != null and is_first_person:
						cockpit.trigger_combat_impulse("footstep_l" if _step_side < 0.0 else "footstep_r", 0.52 * st_int)

	# Sword combo impact cue (strictly gated on active Sword_Combo clip so stagger/idle NEVER fires phantom hits!)
	if _pending_sword_hit > 0 and an.begins_with("AN_DekaRobo_Sword_Combo") and pos >= _pending_sword_t:
		var idx := _pending_sword_hit
		_pending_sword_hit = 0
		var dmg := 260.0 if idx == 1 else (310.0 if idx == 2 else 460.0)
		var nm := "JUDGEMENT SWORD SLASH #%d!" % idx if idx < 3 else "JUDGEMENT SWORD HEAVY CLEAVE!!"
		if sfx:
			sfx.play_mecha_sfx("sword_slash_heavy", -1.5, 0.04, 0.72 if idx < 3 else 0.62)
			if idx == 3: sfx.play_mecha_sfx("explosion_giant", -3.0, 0.04, 1.12)
		if idx == 3:
			_spawn_sword_energy_wave(false)
		_trigger_fx_bounce_light(global_position + (-global_transform.basis.z) * 22.0 + Vector3(0.0, 22.0, 0.0), Color(1.0, 0.84, 0.24) if idx == 3 else Color(0.26, 0.94, 1.0), 20.0 if idx == 3 else 14.0, 125.0, 0.32)
		_deal_melee_arc(dmg, 68.0, nm, 0.0, 0.25)

	# Signal Cannon 3-shot recoil bursts (strictly gated on Signal_Cannon clip!)
	if not _pending_cannon_shots.is_empty() and an == "AN_DekaRobo_Signal_Cannon":
		var nxt := _pending_cannon_shots[0]
		if pos >= nxt:
			_pending_cannon_shots.remove_at(0)
			_fire_signal_cannon_bolt()

	# Spin Kick 360° impact (strictly gated on Spin_Kick clip!)
	if _pending_kick and an == "AN_DekaRobo_Spin_Kick" and pos >= 0.50:
		_pending_kick = false
		if sfx:
			sfx.play_mecha_sfx("mecha_punch", -1.0, 0.04, 1.16)
			sfx.play_mecha_sfx("explosion_giant", -4.5, 0.04, 1.18)
		_trigger_fx_bounce_light(global_position + Vector3(0.0, 18.0, 0.0), Color(1.0, 0.68, 0.20), 18.0, 120.0, 0.34)
		_deal_melee_arc(340.0, 58.0, "DEKARANGER SPIN KICK!", 1.0, -1.0)

	# PatArmor Flash stun dome (strictly gated on PatArmor_Flash clip + forward floodlight cone!)
	if _pending_flash and an == "AN_DekaRobo_PatArmor_Flash" and pos >= 0.50:
		_pending_flash = false
		if sfx: sfx.play_mecha_sfx("mecha_knee_laser", -1.5, 0.02, 1.24)
		_spawn_flash_dome()
		_deal_melee_arc(210.0, 115.0, "PATARMOR FLASH STUN!", 2.5, 0.20)

	# Ultimate JUSTICE FLASH! cues (strictly gated on Ultimate_JusticeFlash clip!)
	if _pending_jf_charge and an == "AN_DekaRobo_Ultimate_JusticeFlash" and pos >= 0.45:
		_pending_jf_charge = false
		var tip := _bone_world_pos(_bone_sword_tip, Vector3(-11.0, 42.0, -6.0))
		_spawn_ground_ring(tip, Color(1.0, 0.88, 0.20), 20.0)
		_spawn_electric_arcs_on_hull(tip, 6, 9.5, 0.75, true)
		_trigger_fx_bounce_light(tip, Color(1.0, 0.88, 0.24), 24.0, 140.0, 0.44)
	if _pending_jf_s1 and an == "AN_DekaRobo_Ultimate_JusticeFlash" and pos >= 1.07:
		_pending_jf_s1 = false
		if sfx:
			sfx.play_mecha_sfx("sword_slash_heavy", 0.0, 0.02, 0.58)
			sfx.play_mecha_sfx("explosion_giant", -1.5, 0.03, 1.06)
		_spawn_sword_energy_wave(false)
		_trigger_fx_bounce_light(global_position + (-global_transform.basis.z) * 26.0 + Vector3(0.0, 24.0, 0.0), Color(0.28, 0.94, 1.0), 24.0, 140.0, 0.36)
		_deal_melee_arc(680.0, 92.0, "JUSTICE FLASH · X-SLASH 1!!", 0.8, 0.20)
	if _pending_jf_s2 and an == "AN_DekaRobo_Ultimate_JusticeFlash" and pos >= 1.47:
		_pending_jf_s2 = false
		if sfx:
			sfx.play_mecha_sfx("sword_slash_heavy", 0.5, 0.02, 0.54)
			sfx.play_mecha_sfx("explosion_giant", 0.0, 0.02, 0.96)
		_spawn_x_justice_slash()
		_spawn_sword_energy_wave(true)
		_trigger_fx_bounce_light(global_position + (-global_transform.basis.z) * 28.0 + Vector3(0.0, 24.0, 0.0), Color(0.28, 0.94, 1.0), 28.0, 145.0, 0.55)
		_hit_stop_t = 0.075
		_deal_melee_arc(760.0, 98.0, "JUDGEMENT SWORD: JUSTICE FLASH FINISHER!!", 2.0, 0.20)

	# Live glowing Sword Tip Ribbon Trail while slashing!
	if _sword_trail_active:
		if _combat_anim_t <= 0.20:
			_sword_trail_active = false
		else:
			_trail_cd -= delta
			if _trail_cd <= 0.0:
				_trail_cd = 0.035
				var tip_now := _bone_world_pos(_bone_sword_tip, Vector3(-11.0, 22.0, -24.0))
				var seg := tip_now - _prev_sword_tip
				if seg.length() > 1.2 and seg.length() < 45.0:
					var tr := _acquire_vfx_mi(_pool_vfx_trail, _mesh_slash, _mat_slash_gold if _sword_trail_gold else _mat_slash_cyan)
					tr.global_position = _prev_sword_tip.lerp(tip_now, 0.5)
					tr.scale = Vector3(1.8 if _sword_trail_gold else 1.1, 1.8 if _sword_trail_gold else 1.1, seg.length())
					var dn := seg.normalized()
					tr.look_at(tip_now + dn, Vector3.FORWARD if absf(dn.y) > 0.99 else Vector3.UP)
					_active_vfx.append({"node": tr, "life": 0.26, "max_life": 0.26, "kind": "trail"})
				_prev_sword_tip = tip_now

	_prev_anim_pos = pos


func _step_vfx_and_bolts(delta: float) -> void:
	if not _active_bolts.is_empty():
		_refresh_target_groups()
	for i in range(_active_bolts.size() - 1, -1, -1):
		var b: Dictionary = _active_bolts[i]
		var nd: Node3D = b["node"]
		b["life"] = float(b["life"]) - delta
		var prev_p := nd.global_position
		var step_v: Vector3 = (b["dir"] as Vector3) * float(b["speed"]) * delta
		var next_p := prev_p + step_v
		nd.global_position = next_p
		var step_len_sq := maxf(step_v.length_squared(), 0.0001)
		var hit := false
		for grp_nodes in [_grp_dummies_cache, _grp_enemies_cache]:
			for en in grp_nodes:
				if not is_instance_valid(en) or not (en is Node3D): continue
				if en.get("is_ko") == true or en.get("entity_enabled") == false: continue
				var is_big: bool = (en is TrainingDummy and (en as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
				var center: Vector3 = (en as Node3D).global_position + Vector3(0.0, 32.0 if is_big else 1.1, 0.0)
				# Continuous segment-to-point sweep so 265 m/s bolts NEVER tunnel past 1.8m troopers!
				var u_seg := clampf((center - prev_p).dot(step_v) / step_len_sq, 0.0, 1.0)
				var closest_p := prev_p + step_v * u_seg
				if closest_p.distance_to(center) < (24.0 if is_big else 3.8):
					if en.has_method("apply_hit"):
						en.apply_hit(float(b["dmg"]), closest_p, b["dir"], "SIGNAL CANNON!")
					elif en.has_method("take_damage"):
						en.take_damage(float(b["dmg"]), b["dir"], "SIGNAL CANNON!")
					if is_big and en.has_method("apply_giant_impulse"):
						en.apply_giant_impulse((b["dir"] as Vector3) * 4.5)
					elif not is_big and en.has_method("apply_trample_launch"):
						en.apply_trample_launch((b["dir"] as Vector3) * 14.0 + Vector3(0.0, 6.0, 0.0))
					if sfx: sfx.play_sfx("explosion", -4.5, 0.06, 1.05)
					_spawn_ground_ring(closest_p, Color(1.0, 0.45, 0.16), 12.0)
					_spawn_toei_pyro_explosion(closest_p, 0.78, true)
					_trigger_fx_bounce_light(closest_p, Color(1.0, 0.56, 0.18), 18.0, 115.0, 0.28)
					justice_charge = minf(100.0, justice_charge + 6.0)
					hit = true
					break
			if hit: break
		if hit or float(b["life"]) <= 0.0:
			nd.visible = false
			var rig_back = b.get("rig", null)
			if rig_back is Dictionary and _pool_bolts.size() < 12:
				_pool_bolts.append(rig_back)
			else:
				nd.queue_free()
			_active_bolts.remove_at(i)

	for i in range(_active_vfx.size() - 1, -1, -1):
		var v: Dictionary = _active_vfx[i]
		var nd: MeshInstance3D = v["node"]
		v["life"] = float(v["life"]) - delta
		var kind: String = v["kind"]
		if float(v["life"]) <= 0.0 or not is_instance_valid(nd):
			_release_vfx_mi(nd, kind)
			_active_vfx.remove_at(i)
			continue
		var r := clampf(float(v["life"]) / float(v["max_life"]), 0.0, 1.0)
		if kind == "ring":
			var sc := lerpf(float(v["max_r"]), 2.5, r)
			nd.scale = Vector3(sc, 0.25 * r, sc)
		elif kind == "flash_dome":
			var sc := lerpf(float(v["max_r"]), 4.0, r)
			nd.scale = Vector3.ONE * sc
		elif kind == "slash_x":
			nd.global_position += (v["fwd"] as Vector3) * 42.0 * delta
			nd.scale = Vector3(1.0 + (1.0 - r) * 0.65, r, 1.0)
		elif kind == "trail":
			nd.scale.x *= 0.92
			nd.scale.y *= 0.92


func _find_nearest_ai_patrol_wp(p: Vector3) -> int:
	var route: Array[Vector3] = AI_PATROL_ROUTE_NEO if is_neo_city else AI_PATROL_ROUTE
	var best_i := 0
	var best_d2 := 1e18
	for i in route.size():
		var d2 := p.distance_squared_to(route[i])
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
	return (best_i + 1) % route.size()


func _compute_ai_obstacle_avoidance(desire_dir: Vector3) -> Vector3:
	## 3-Ray Jolt Skyscraper Whisker Avoidance + Dynamic DekaBase HQ/Crawler/Robo Hull Clearance!
	var d_xz := Vector3(desire_dir.x, 0.0, desire_dir.z)
	if d_xz.length_squared() < 0.0001:
		return Vector3.ZERO
	d_xz = d_xz.normalized()
	var steer := d_xz

	# 1) 3-Ray Jolt Layer-1 Whiskers at chest height (Y=14m): Center (36m), Left +32 deg (30m), Right -32 deg (30m)
	if get_world_3d() != null:
		var dss := get_world_3d().direct_space_state
		var origin := Vector3(global_position.x, 14.0, global_position.z)
		if _ai_ray_query == null:
			_ai_ray_query = PhysicsRayQueryParameters3D.new()
			_ai_ray_query.collision_mask = 1
		if _ai_ray_excl.is_empty():
			_ai_ray_excl = [get_rid()]
			_ai_ray_query.exclude = _ai_ray_excl
		_ai_ray_query.from = origin
		_ai_ray_query.to = origin + d_xz * 36.0
		var hit_c := dss.intersect_ray(_ai_ray_query)
		var left_dir := d_xz.rotated(Vector3.UP, deg_to_rad(32.0))
		var right_dir := d_xz.rotated(Vector3.UP, deg_to_rad(-32.0))
		_ai_ray_query.to = origin + left_dir * 30.0
		var hit_l := dss.intersect_ray(_ai_ray_query)
		_ai_ray_query.to = origin + right_dir * 30.0
		var hit_r := dss.intersect_ray(_ai_ray_query)

		if not hit_c.is_empty():
			var hn: Vector3 = hit_c["normal"]
			hn.y = 0.0
			if hn.length_squared() > 0.01:
				steer += hn.normalized() * 1.35
			if hit_l.is_empty() and not hit_r.is_empty():
				steer += left_dir * 1.15
			elif hit_r.is_empty() and not hit_l.is_empty():
				steer += right_dir * 1.15
			else:
				steer += (left_dir if _ai_strafe_dir > 0.0 else right_dir) * 0.95
		if not hit_l.is_empty():
			var dl := origin.distance_to(hit_l["position"] as Vector3)
			steer += right_dir * clampf((30.0 - dl) / 18.0, 0.2, 1.1)
		if not hit_r.is_empty():
			var dr := origin.distance_to(hit_r["position"] as Vector3)
			steer += left_dir * clampf((30.0 - dr) / 18.0, 0.2, 1.1)

	# 2) Respectful clearance around DekaBase HQ/Crawler/Robo so Robo 45m never scrapes its mothership!
	_refresh_target_groups()
	for m in _grp_mechas_cache:
		if not is_instance_valid(m) or m == self or not (m is Node3D):
			continue
		var away := global_position - (m as Node3D).global_position
		away.y = 0.0
		var md := away.length()
		if md > 0.1 and md < 56.0:
			steer += (away / md) * clampf((56.0 - md) / 22.0, 0.25, 1.65)

	# 3) Stay clear of Megalo Harbor Bay water edge
	var next_probe := global_position + steer.normalized() * 24.0
	if not is_neo_city and MegaloCityLayout.is_in_bay(next_probe.x, next_probe.z):
		steer += Vector3(0.0, 0.0, -1.6)

	steer.y = 0.0
	return steer.normalized() if steer.length_squared() > 0.001 else d_xz


func _step_wingman_ai(delta: float) -> Vector3:
	## Deep Autonomous 45m Dekaranger Robo AI:
	## - Uses true 4,600-ton angular inertia (`_turn_ang_vel`) + 3-ray skyscraper avoidance!
	## - Combat Mode: Reactive Guard vs Boss attacks, Vernier Booster Jump Slam gap-closer, PatArmor Flash, Signal Cannon, 3-Hit Sword Combo, Spin Kick & Justice Flash!
	## - Patrol Mode (when no hostiles active): Smoothly patrols Megalo City boulevards instead of freezing!
	if _ai_guard_t > 0.0:
		_ai_guard_t = maxf(0.0, _ai_guard_t - delta)
	_guard_active = (_ai_guard_t > 0.0 and _combat_anim_t <= 0.0 and _stagger_t <= 0.0 and _knockdown_t <= 0.0 and not _is_airborne)

	var tgt := _find_primary_target()
	_ai_think_t -= delta

	# === PEACEFUL MEGALO CITY PATROL MODE (when enemies/boss disabled or defeated!) ===
	if tgt == null:
		_ai_mode_label = "TUẦN TRA MEGALO"
		if _combat_anim_t > 0.0 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _guard_active:
			_ai_turn_cmd = 0.0
			_turn_ang_vel = move_toward(_turn_ang_vel, 0.0, 4.2 * delta)
			rotation.y += _turn_ang_vel * delta
			return Vector3.ZERO
		var route: Array[Vector3] = AI_PATROL_ROUTE_NEO if is_neo_city else AI_PATROL_ROUTE
		var wp: Vector3 = route[_ai_patrol_wp_idx % route.size()]
		var to_wp := Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
		if to_wp.length() < 24.0:
			_ai_patrol_wp_idx = (_ai_patrol_wp_idx + 1) % route.size()
			wp = route[_ai_patrol_wp_idx]
			to_wp = Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
		var move_dir := _compute_ai_obstacle_avoidance(to_wp)
		var want_yaw := atan2(-move_dir.x, -move_dir.z)
		var dyaw := wrapf(want_yaw - rotation.y, -PI, PI)
		_ai_turn_cmd = clampf(dyaw * 1.9, -1.0, 1.0)
		var turn_rate_p := 3.2 if absf(_ai_turn_cmd) > 0.08 else 4.2
		_turn_ang_vel = move_toward(_turn_ang_vel, _ai_turn_cmd * 1.05, turn_rate_p * delta)
		rotation.y += _turn_ang_vel * delta
		var speed_scale_p := lerpf(1.0, 0.35, clampf(absf(dyaw) / 1.25, 0.0, 1.0))
		return move_dir * (18.5 * speed_scale_p)

	# === TACTICAL COMBAT INTERCEPT & SUPPORT MODE ===
	# Note: keep _ai_last_skill visible on HUD via _ai_label_hold_t!
	var _prev_label := _ai_mode_label
	var _hold_label := _ai_label_hold_t > 0.0
	if _ai_label_hold_t > 0.0:
		_ai_label_hold_t = maxf(0.0, _ai_label_hold_t - delta)
	_ai_mode_label = _prev_label if _hold_label else "CHIẾN ĐẤU YỂM TRỢ!"
	var to_t := tgt.global_position - global_position
	to_t.y = 0.0
	var dist := to_t.length()
	if dist < 0.5:
		_ai_turn_cmd = 0.0
		return Vector3.ZERO
	var dir_to_tgt := to_t / dist
	var move_dir_c := _compute_ai_obstacle_avoidance(dir_to_tgt) if dist > 58.0 else dir_to_tgt
	var aim_dir := dir_to_tgt if (dist < 145.0 or _combat_anim_t > 0.0) else move_dir_c
	var want_yaw_c := atan2(-aim_dir.x, -aim_dir.z)
	var dyaw_c := wrapf(want_yaw_c - rotation.y, -PI, PI)
	_ai_turn_cmd = clampf(dyaw_c * 2.1, -1.0, 1.0)
	_turn_ang_vel = move_toward(_turn_ang_vel, _ai_turn_cmd * 1.18, 3.8 * delta)
	rotation.y += _turn_ang_vel * delta

	if _ai_chain_t > 0.0:
		_ai_chain_t = maxf(0.0, _ai_chain_t - delta)
	if _ai_spacing_t > 0.0:
		_ai_spacing_t -= delta
	var can_chain := (_ai_chain_t > 0.0 and _combat_anim_t > 0.0 and _combat_anim_t <= 0.22 and not _ultimate_active)
	if (_combat_anim_t > 0.0 and not can_chain) or _stagger_t > 0.0 or _knockdown_t > 0.0 or _guard_active:
		if _combat_anim_t > 0.0 and _ai_last_skill != "":
			_ai_mode_label = _prev_label
		return Vector3.ZERO

	# --- Read target state (boss telegraph / attack / recovery / stagger) ---
	var bstate := -1
	var bprog := 0.0
	var tgt_hp_ratio := 1.0
	var tgt_boss_state = tgt.get("boss_state")
	if tgt_boss_state != null:
		bstate = int(tgt_boss_state)
		var st_t = tgt.get("_state_timer")
		var st_d = tgt.get("_state_dur")
		if st_t != null and st_d != null and float(st_d) > 0.01:
			bprog = clampf(float(st_t) / float(st_d), 0.0, 1.0)
	var t_hp = tgt.get("hp")
	var t_mhp = tgt.get("max_hp")
	if t_hp != null and t_mhp != null and float(t_mhp) > 0.0:
		tgt_hp_ratio = clampf(float(t_hp) / float(t_mhp), 0.0, 1.0)
	var is_attack_state := (bstate == 3 or bstate == 4 or bstate == 5)
	# Match actual giant boss hit ranges: Fire Breath 245m, Fireball 225m+, Claw Slash 135m
	var threat_range := 250.0 if bstate == 3 else (225.0 if bstate == 4 else 142.0)
	# Match actual attack impact/end timings so Robo doesn't drop guard into the 2nd Fire Breath pulse!
	var active_end := 0.79 if bstate == 3 else (0.46 if bstate == 4 else 0.42)
	var boss_cur_tgt = tgt.get("target_mecha")
	var boss_on_me: bool = (boss_cur_tgt == null or boss_cur_tgt == self)
	# Co-op synergy with 88.5m DekaBase Robo (Catch-Rope tether / Volcanic Buster lane!)
	var ally_bound := false
	var ally_beaming := false
	var ally_sep := 999.0
	var ally_push := Vector3.ZERO
	if is_instance_valid(ai_ally_mecha) and ai_ally_mecha.get("form") == 2:
		var crt = ai_ally_mecha.get("_catch_rope_timer")
		ally_bound = (crt != null and float(crt) > 0.2)
		var vf = ai_ally_mecha.get("_volcanic_firing")
		ally_beaming = (vf != null and bool(vf))
		var to_a := global_position - ai_ally_mecha.global_position
		to_a.y = 0.0
		ally_sep = to_a.length()
		if ally_sep < 42.0 and ally_sep > 0.1:
			ally_push = (to_a / ally_sep) * 0.85
	var is_threat: bool = is_attack_state and boss_on_me and bprog < active_end and dist < threat_range
	var is_punish := bstate == 6 or bstate == 1 or ally_bound or ally_beaming or (is_attack_state and bprog >= active_end + 0.04)
	var is_staggered := bstate == 6 or ally_bound
	var hp_ratio := hp / maxf(1.0, max_hp)
	var poise_ratio := poise / maxf(1.0, max_poise)
	var facing := absf(dyaw_c)

	# --- Active dodge/backstep ---
	if _ai_dodge_t > 0.0:
		_ai_dodge_t -= delta
		_ai_mode_label = "AI: NÉ TRÁNH!"
		_ai_label_hold_t = 0.25
		return _compute_ai_obstacle_avoidance(_ai_dodge_dir) * 26.0

	# --- Defensive reaction with human-like jitter (not perfect) ---
	if is_threat and not _is_airborne:
		if _ai_seen_threat_state != bstate:
			_ai_seen_threat_state = bstate
			_ai_react_t = randf_range(0.10, 0.36) + (0.10 if poise_ratio > 0.75 else 0.0)
			_ai_react_missed = randf() < 0.14
		if _ai_react_t > 0.0:
			_ai_react_t -= delta
		elif not _ai_react_missed:
			_ai_react_missed = true # one reaction per telegraph
			var side_d := Vector3(-dir_to_tgt.z, 0.0, dir_to_tgt.x) * _ai_strafe_dir
			if _barrier_cd <= 0.0 and dist < 78.0 and (bstate == 3 or bstate == 5 or hp_ratio < 0.65 or poise_ratio < 0.50):
				_ai_use_skill("barrier")
				trigger_stop_barrier_blast()
				return Vector3.ZERO
			elif _wapper_cd <= 0.0 and dist < 160.0 and bstate != 4 and randf() < 0.38:
				_ai_use_skill("wapper")
				trigger_gyro_wapper()
				return Vector3.ZERO
			elif bstate == 4 or (bstate == 3 and (dist > 70.0 or randf() < 0.60)) or poise_ratio < 0.4:
				_ai_dodge_dir = (side_d * 0.85 - dir_to_tgt * (0.55 if dist < 65.0 else 0.12)).normalized()
				_ai_dodge_t = randf_range(0.45, 0.72)
				_ai_mode_label = "AI: NÉ TRÁNH!"
				_ai_label_hold_t = 0.45
				return _ai_dodge_dir * 26.0
			else:
				_ai_guard_t = randf_range(0.65, 1.05) if bstate == 3 else randf_range(0.55, 0.85)
				_guard_active = true
				_guard_press_t = _time
				_ai_think_t = 0.38
				_ai_mode_label = "AI: THỦ (GUARD)"
				_ai_label_hold_t = 0.55
				return Vector3.ZERO
	elif not is_attack_state:
		_ai_seen_threat_state = -1

	# --- Utility-scored skill selection ---
	var want_decide := _ai_think_t <= 0.0 or can_chain or (is_punish and _ai_think_t < 0.5)
	if want_decide and not _is_airborne and facing < 0.9:
		var best := ""
		var best_s := 0.0
		var allow_sword := _combat_anim_t <= 0.18
		var cands := {
			"sword": _ai_score_skill("sword", dist, facing, is_punish, is_staggered, is_threat, tgt_hp_ratio, hp_ratio) if allow_sword else 0.0,
			"kick": _ai_score_skill("kick", dist, facing, is_punish, is_staggered, is_threat, tgt_hp_ratio, hp_ratio) if _kick_cd <= 0.0 else 0.0,
			"flash": _ai_score_skill("flash", dist, facing, is_punish, is_staggered, is_threat, tgt_hp_ratio, hp_ratio) if _flash_cd <= 0.0 else 0.0,
			"cannon": _ai_score_skill("cannon", dist, facing, is_punish, is_staggered, is_threat, tgt_hp_ratio, hp_ratio) if _cannon_cd <= 0.0 else 0.0,
			"jump": _ai_score_skill("jump", dist, facing, is_punish, is_staggered, is_threat, tgt_hp_ratio, hp_ratio) if (_jump_cd <= 0.0 and _combat_anim_t <= 0.0) else 0.0,
			"wapper": _ai_score_skill("wapper", dist, facing, is_punish, is_staggered, is_threat, tgt_hp_ratio, hp_ratio) if _wapper_cd <= 0.0 else 0.0,
			"barrier": _ai_score_skill("barrier", dist, facing, is_punish, is_staggered, is_threat, tgt_hp_ratio, hp_ratio) if _barrier_cd <= 0.0 else 0.0,
			"justice": _ai_score_skill("justice", dist, facing, is_punish, is_staggered, is_threat, tgt_hp_ratio, hp_ratio) if (justice_charge >= 40.0 and _combat_anim_t <= 0.18) else 0.0,
		}
		for k in cands.keys():
			var sc: float = cands[k]
			if sc <= 0.0:
				continue
			# Combo chain bonus: sword -> kick -> flash -> (wapper) -> justice
			if can_chain:
				if _ai_last_skill == "sword" and (k == "kick" or (k == "sword" and _combo_idx < 3)):
					sc += 0.9
				elif _ai_last_skill == "kick" and k == "flash":
					sc += 1.0
				elif _ai_last_skill == "flash" and (k == "justice" or k == "wapper"):
					sc += 0.85
				elif not (k == "sword" or k == "kick" or k == "flash" or k == "justice"):
					sc *= 0.3
			# Recent-skill repetition penalty memory
			var reps := _ai_recent_skills.count(k)
			if k != "sword":
				sc -= 0.55 * reps
			elif reps >= 3 and not can_chain:
				sc -= 0.4
			sc += randf_range(0.0, 0.35) # personality jitter
			if sc > best_s:
				best_s = sc
				best = k
		if best != "" and best_s > 0.6:
			_ai_think_t = randf_range(0.50, 0.95) if not is_punish else randf_range(0.24, 0.48)
			var vel_out := _ai_execute_skill(best)
			if best != "jump" or vel_out != Vector3.ZERO:
				return vel_out
		elif _ai_think_t <= 0.0:
			_ai_think_t = randf_range(0.28, 0.55)

	if _combat_anim_t > 0.0:
		return Vector3.ZERO

	# --- Spacing state machine ---
	if _ai_spacing_t <= 0.0:
		_ai_spacing_t = randf_range(1.2, 2.6)
		if randf() < 0.35:
			_ai_strafe_dir = -_ai_strafe_dir
		if poise_ratio < 0.35 or (hp_ratio < 0.25 and not is_punish):
			_ai_spacing = "retreat"
		elif is_punish or dist > 120.0:
			_ai_spacing = "approach"
		elif dist > 62.0:
			_ai_spacing = "poke" if randf() < 0.55 else "approach"
		else:
			_ai_spacing = "circle"
	if is_punish and _ai_spacing != "retreat":
		_ai_spacing = "approach"
	var side := Vector3(-dir_to_tgt.z, 0.0, dir_to_tgt.x) * _ai_strafe_dir
	# Keep flanking off 88.5m DekaBase Robo's front Volcanic Buster line!
	if ally_beaming or ally_sep < 42.0:
		var flank_d := (side + ally_push).normalized()
		if not _hold_label:
			_ai_mode_label = "AI: BỌC SƯỜN PHỐI HỢP!"
		return _compute_ai_obstacle_avoidance(flank_d) * 19.5
	match _ai_spacing:
		"retreat":
			if not _hold_label:
				_ai_mode_label = "AI: LÙI GIỮ KHOẢNG CÁCH"
			if dist > 115.0:
				return _compute_ai_obstacle_avoidance(side) * 9.0
			return _compute_ai_obstacle_avoidance((-dir_to_tgt + side * 0.5).normalized()) * 15.0
		"poke":
			if not _hold_label:
				_ai_mode_label = "AI: GIỮ TẦM TRUNG"
			if dist < 70.0:
				return _compute_ai_obstacle_avoidance((-dir_to_tgt * 0.6 + side).normalized()) * 12.0
			if dist > 105.0:
				return move_dir_c * 18.0
			return _compute_ai_obstacle_avoidance(side) * 13.0
		"circle":
			if not _hold_label:
				_ai_mode_label = "AI: VÒNG SƯỜN"
			var radial := dir_to_tgt * (0.4 if dist > 48.0 else -0.3)
			return _compute_ai_obstacle_avoidance((side + radial).normalized()) * 12.5
		_:
			if not _hold_label:
				_ai_mode_label = "AI: TIẾP CẬN" + (" (TRỪNG PHẠT!)" if is_punish else "")
			if dist > 50.0:
				return move_dir_c * (28.5 if dist > 108.0 else 21.0)
			return _compute_ai_obstacle_avoidance(side) * 11.5


func _ai_score_skill(k: String, dist: float, facing: float, punish: bool, staggered: bool, threat: bool, t_hp: float, my_hp: float) -> float:
	## Utility score for each wingman skill (0 = unusable).
	var s := 0.0
	match k:
		"sword":
			if dist > 62.0: return 0.0
			s = 1.0 + (0.8 if punish else 0.0) - (0.6 if threat else 0.0)
		"kick":
			if dist > 58.0: return 0.0
			s = 0.95 + (0.9 if punish else 0.0) - (0.4 if threat else 0.0)
		"flash":
			if dist > 88.0: return 0.0
			s = 0.9 + (0.6 if threat else 0.0) + (0.5 if dist > 50.0 else 0.0)
		"cannon":
			if dist < 50.0 or dist > 225.0: return 0.0
			s = 0.8 + (0.6 if dist > 90.0 else 0.0) + (0.4 if punish else 0.0)
		"jump":
			if dist < 72.0 or dist > 155.0 or facing > 0.55: return 0.0
			s = 1.15 + (0.8 if punish else 0.0) - (0.9 if threat else 0.0)
		"wapper":
			if dist > 165.0 or staggered: return 0.0
			s = 0.78 + (0.9 if threat else 0.0) + (0.45 if justice_charge >= 25.0 and justice_charge < 45.0 else 0.0) + (0.4 if t_hp < 0.4 else 0.0)
		"barrier":
			if dist > 78.0: return 0.0
			s = 0.35 + (1.1 if my_hp < 0.45 else 0.0) + (0.65 if threat else 0.0) + (0.35 if justice_charge >= 25.0 and justice_charge < 45.0 else 0.0)
		"justice":
			# Real X-Slash reach is 92m / 98m!
			if dist > 92.0: return 0.0
			# Save ultimate for staggered/low-hp targets (or overflowing gauge)
			if staggered or t_hp < 0.3:
				s = 2.4
			elif punish and justice_charge >= 85.0:
				s = 1.4
			elif justice_charge >= 100.0 and t_hp < 0.65:
				s = 1.05
			else:
				return 0.0
	if facing > 0.5 and k != "barrier":
		s -= facing * 0.6
	return s


func _ai_use_skill(k: String) -> void:
	_ai_last_skill = k
	_ai_label_hold_t = 0.95
	_ai_recent_skills.append(k)
	while _ai_recent_skills.size() > 5:
		_ai_recent_skills.pop_front()
	_ai_mode_label = "AI SKILL: " + {
		"sword": "KIẾM COMBO %d" % ((_combo_idx % 3) + 1), "kick": "SPIN KICK", "flash": "PATARMOR FLASH",
		"cannon": "SIGNAL CANNON", "jump": "BOOSTER JUMP SLAM", "wapper": "GYRO WAPPER",
		"barrier": "STOP BARRIER", "justice": "JUSTICE FLASH!!"}.get(k, k)


func _ai_execute_skill(k: String) -> Vector3:
	_ai_chain_t = 0.0
	match k:
		"sword":
			trigger_primary_attack()
			_ai_use_skill(k)
			_ai_chain_t = 1.4
		"kick":
			trigger_spin_kick()
			_ai_use_skill(k)
			_ai_chain_t = 1.4
		"flash":
			trigger_patarmor_flash()
			_ai_use_skill(k)
			_ai_chain_t = 1.5
		"cannon":
			trigger_signal_cannon()
			_ai_use_skill(k)
		"wapper":
			trigger_gyro_wapper()
			_ai_use_skill(k)
		"barrier":
			trigger_stop_barrier_blast()
			_ai_use_skill(k)
		"justice":
			trigger_justice_flash()
			_ai_use_skill(k)
		"jump":
			if trigger_booster_jump():
				_ai_use_skill(k)
				var fwd_j := -global_transform.basis.z
				_momentum_vel += Vector2(fwd_j.x, fwd_j.z) * 16.5
				return fwd_j * 28.0
	return Vector3.ZERO


func _physics_process(delta: float) -> void:
	if not combined_active:
		return
	if _hit_stop_t > 0.0:
		_hit_stop_t = maxf(0.0, _hit_stop_t - delta)
		if _anim != null:
			_anim.speed_scale = 0.0
		shake_strength = maxf(shake_strength, 0.62)
		if _hit_stop_t <= 0.0 and _anim != null and not qa_pose_locked:
			_anim.speed_scale = 1.0
		return
	_time += delta
	_cannon_cd = maxf(0.0, _cannon_cd - delta)
	_kick_cd = maxf(0.0, _kick_cd - delta)
	_flash_cd = maxf(0.0, _flash_cd - delta)
	_wapper_cd = maxf(0.0, _wapper_cd - delta)
	_barrier_cd = maxf(0.0, _barrier_cd - delta)
	_step_limb_special_vfx(delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)
	_brake_skid_cd = maxf(0.0, _brake_skid_cd - delta)
	_wall_impact_cd = maxf(0.0, _wall_impact_cd - delta)
	_titan_collide_cd = maxf(0.0, _titan_collide_cd - delta)
	_stagger_t = maxf(0.0, _stagger_t - delta)
	_knockdown_t = maxf(0.0, _knockdown_t - delta)
	if _knockdown_immunity_t > 0.0:
		_knockdown_immunity_t = maxf(0.0, _knockdown_immunity_t - delta)
	if _poise_regen_delay > 0.0:
		_poise_regen_delay = maxf(0.0, _poise_regen_delay - delta)
	elif poise < max_poise and _knockdown_t <= 0.0:
		poise = minf(max_poise, poise + (34.0 if _guard_active else 24.0) * delta)
	if _combat_anim_t > 0.0:
		_combat_anim_t = maxf(0.0, _combat_anim_t - delta)
		if _combat_anim_t <= 0.0:
			_ultimate_active = false
	if _combo_reset_t > 0.0:
		_combo_reset_t -= delta
		if _combo_reset_t <= 0.0:
			_combo_idx = 0
	justice_charge = minf(100.0, justice_charge + 3.2 * delta)
	shake_strength = maxf(0.0, shake_strength - delta * 1.45)

	var throttle := _qa_sim_throttle
	var strafe := 0.0
	var turn := _qa_sim_turn
	var sprinting := _qa_sim_sprint
	var desire_vel := Vector3.ZERO
	var stride_m := 1.0

	if is_piloted:
		if _stagger_t <= 0.0 and _knockdown_t <= 0.0 and not _ultimate_active:
			if _guard_pulse_t > 0.0:
				_guard_pulse_t = maxf(0.0, _guard_pulse_t - delta)
			var want_g := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _guard_pulse_t > 0.0
			var rmb_fresh := want_g and not _rmb_was_held
			_rmb_was_held = want_g
			if want_g and not _guard_active and _combat_anim_t <= 0.30:
				if _combat_anim_t > 0.0:
					_combat_anim_t = 0.0
					_clear_pending_combat_cues()
				if rmb_fresh:
					_guard_press_t = _time
			_guard_active = want_g and _combat_anim_t <= 0.0

			# Instant rollcall cancel on WASD/Arrow press so Dekaranger Robo (5-unit Robo!) moves immediately after Gattai!
			var key_w := SpdHud.is_key_down(KEY_W) or Input.is_key_pressed(KEY_UP)
			var key_s := SpdHud.is_key_down(KEY_S) or Input.is_key_pressed(KEY_DOWN)
			var key_a := SpdHud.is_key_down(KEY_A) or Input.is_key_pressed(KEY_LEFT)
			var key_d := SpdHud.is_key_down(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
			if (key_w or key_s or key_a or key_d) and _combat_anim_t > 0.0 and String(_cur_anim) == "AN_DekaRobo_Hero_RollCall":
				_combat_anim_t = 0.0
			if not _guard_active and _combat_anim_t <= 0.15:
				if key_w: throttle += 1.0
				if key_s: throttle -= 1.0
				throttle = clampf(throttle, -1.0, 1.0)
				var shift_held := _qa_sim_sprint or SpdHud.is_key_down(KEY_SHIFT)
				sprinting = shift_held and throttle > 0.1
				# Steering works smoothly during Sprint (W+Shift+A/D); Shift+A/D without W/S performs agile combat sidestep strafe!
				var want_strafe := shift_held and absf(throttle) <= 0.1
				if key_a:
					if want_strafe: strafe -= 1.0
					else: turn += 1.0
				if key_d:
					if want_strafe: strafe += 1.0
					else: turn -= 1.0
				turn = clampf(turn, -1.0, 1.0)
		else:
			_rmb_was_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			_guard_active = false
		# 4,600-ton rotational torque inertia (weighted Sentai titan turning!)
		var want_turn_v := turn * (0.96 if sprinting else 1.15)
		var turn_rate_a := 3.2 if absf(turn) > 0.05 else 4.4
		_turn_ang_vel = move_toward(_turn_ang_vel, want_turn_v, turn_rate_a * delta)
		rotation.y += _turn_ang_vel * delta
		var fwd := -global_transform.basis.z
		var right_v := global_transform.basis.x
		var max_mps := (104.0 / 3.6) if sprinting else (68.0 / 3.6)
		if not _is_airborne and _anim != null and _anim.is_playing():
			var can_s := String(_cur_anim)
			if can_s == "AN_DekaRobo_Walk" or can_s == "AN_DekaRobo_Walk_Back":
				stride_m = 0.89 + 0.22 * absf(sin(_anim.current_animation_position * PI / 0.60))
			elif can_s == "AN_DekaRobo_Run_Dash":
				stride_m = 0.88 + 0.24 * absf(sin(_anim.current_animation_position * PI / 0.40))
		desire_vel = fwd * (throttle * max_mps) + right_v * (strafe * 14.5)
	elif ai_wingman_enabled:
		desire_vel = _step_wingman_ai(delta)
		turn = _ai_turn_cmd
		sprinting = desire_vel.length() > 24.0
		if not _is_airborne and _anim != null and _anim.is_playing():
			var can_ai := String(_cur_anim)
			if can_ai == "AN_DekaRobo_Walk" or can_ai == "AN_DekaRobo_Walk_Back":
				stride_m = 0.89 + 0.22 * absf(sin(_anim.current_animation_position * PI / 0.60))
			elif can_ai == "AN_DekaRobo_Run_Dash":
				stride_m = 0.88 + 0.24 * absf(sin(_anim.current_animation_position * PI / 0.40))
	else:
		_turn_ang_vel = move_toward(_turn_ang_vel, 0.0, 4.4 * delta)

	if _knockback_vel.length() > 0.35:
		_knockback_vel *= exp(-delta * (1.4 if _is_airborne else 3.4))
	else:
		_knockback_vel = Vector3.ZERO

	var fwd_now := -global_transform.basis.z
	var right_now := global_transform.basis.x
	var fwd_accel := 0.0
	var moving := is_piloted or ai_wingman_enabled or _knockback_vel.length() > 0.35 or _momentum_vel.length() > 0.15 or _is_airborne
	if moving:
		var is_rev_brake := (throttle * _prev_fwd_speed < -2.0)
		var m_accel := 0.55 if _is_airborne else (3.55 if is_rev_brake else (2.75 if sprinting else (2.15 if (absf(throttle) > 0.05 or absf(strafe) > 0.05) else 2.65)))
		_momentum_vel.x = lerpf(_momentum_vel.x, desire_vel.x, clampf(delta * m_accel, 0.0, 1.0))
		_momentum_vel.y = lerpf(_momentum_vel.y, desire_vel.z, clampf(delta * m_accel, 0.0, 1.0))
		var gait_mul := lerpf(1.0, stride_m, clampf(_momentum_vel.length() / 8.0, 0.0, 1.0))
		var pre_vel := Vector3(_momentum_vel.x * gait_mul + _knockback_vel.x, 0.0, _momentum_vel.y * gait_mul + _knockback_vel.z)
		velocity.x = pre_vel.x
		velocity.z = pre_vel.z
		if _is_airborne:
			_vert_vel -= 34.0 * delta
			velocity.y = _vert_vel
		else:
			velocity.y = 0.0
		if velocity.length_squared() > 0.01 or _is_airborne:
			move_and_slide()
			_handle_wall_collisions(pre_vel)
		if _is_airborne:
			_air_peak_y = maxf(_air_peak_y, global_position.y)
			if (is_on_floor() or global_position.y <= 0.18) and _vert_vel < 0.0:
				var imp_v := absf(_vert_vel)
				global_position.y = 0.0
				_is_airborne = false
				_vert_vel = 0.0
				_on_landing_slam(imp_v)
		else:
			global_position.y = 0.0
		_resolve_giant_body_collisions()
		var cur_fwd_spd := _momentum_vel.dot(Vector2(fwd_now.x, fwd_now.z))
		fwd_accel = clampf((cur_fwd_spd - _prev_fwd_speed) / maxf(delta, 0.008), -32.0, 32.0)
		if not _is_airborne and fwd_accel < -11.0 and _prev_fwd_speed > 15.5 and _brake_skid_cd <= 0.0:
			_brake_skid_cd = 1.1
			_chassis_pitch_vel += 16.5
			_chassis_heave_vel -= 3.2
			_spawn_ground_ring(global_position + Vector3(0.0, 0.28, 0.0), Color(0.86, 0.82, 0.74), 14.5)
			if sfx: sfx.play_mecha_sfx("mecha_steam_vent", -4.5, 0.04, 1.04)
		_prev_fwd_speed = cur_fwd_spd
		speed_kmh = _momentum_vel.length() * 3.6
	else:
		_momentum_vel = Vector2.ZERO
		_prev_fwd_speed = 0.0
		speed_kmh = 0.0

	# 2nd-Order Spring-Damper 4,600-ton Chassis Suspension on _visual_root (disabled when qa_pose_locked!)
	if _visual_root != null:
		if qa_pose_locked:
			_visual_root.position.y = 0.0
			_visual_root.rotation = Vector3.ZERO
		else:
			var sdt_s := minf(delta, 0.033)
			var lat_spd := _momentum_vel.dot(Vector2(right_now.x, right_now.z))
			var tgt_p := clampf(-fwd_accel * 0.16, -4.5, 4.5)
			var tgt_r := clampf(_turn_ang_vel * 3.2 - lat_spd * 0.14, -4.2, 4.2)
			_chassis_heave_vel += (-42.0 * _chassis_heave_y - 7.6 * _chassis_heave_vel) * sdt_s
			_chassis_heave_y = clampf(_chassis_heave_y + _chassis_heave_vel * sdt_s, -1.8, 0.9)
			_chassis_pitch_vel += (-32.0 * (_chassis_pitch - tgt_p) - 6.4 * _chassis_pitch_vel) * sdt_s
			_chassis_pitch = clampf(_chassis_pitch + _chassis_pitch_vel * sdt_s, -6.5, 6.5)
			_chassis_roll_vel += (-30.0 * (_chassis_roll - tgt_r) - 6.2 * _chassis_roll_vel) * sdt_s
			_chassis_roll = clampf(_chassis_roll + _chassis_roll_vel * sdt_s, -6.0, 6.0)
			_visual_root.position.y = _chassis_heave_y
			_visual_root.rotation = Vector3(deg_to_rad(_chassis_pitch), 0.0, deg_to_rad(_chassis_roll))

	# Locomotion animation state machine
	if not qa_pose_locked and _combat_anim_t <= 0.0 and _stagger_t <= 0.0 and _knockdown_t <= 0.0 and not _ultimate_active:
		var fwd_v := -global_transform.basis.z
		var right_v := global_transform.basis.x
		var f_spd := Vector2(velocity.x, velocity.z).dot(Vector2(fwd_v.x, fwd_v.z))
		var l_spd := Vector2(velocity.x, velocity.z).dot(Vector2(right_v.x, right_v.z))
		if _guard_active:
			_play_anim("AN_DekaRobo_Guard", 0.12, 1.0)
		elif absf(l_spd) > 2.5 and absf(l_spd) >= absf(f_spd):
			_play_anim("AN_DekaRobo_Strafe_R" if l_spd > 0.0 else "AN_DekaRobo_Strafe_L", 0.14, 1.05)
		elif f_spd > 23.0:
			_play_anim("AN_DekaRobo_Run_Dash", 0.12, clampf(f_spd / 26.0, 0.9, 1.25))
		elif f_spd > 1.8:
			_play_anim("AN_DekaRobo_Walk", 0.14, clampf(f_spd / 14.0, 0.75, 1.3))
		elif f_spd < -1.8:
			_play_anim("AN_DekaRobo_Walk_Back", 0.14, clampf(-f_spd / 12.0, 0.75, 1.2))
		elif absf(turn) > 0.1:
			_play_anim("AN_DekaRobo_Turn_L" if turn > 0.0 else "AN_DekaRobo_Turn_R", 0.14, 1.1)
		else:
			_play_anim("AN_DekaRobo_Idle_Ready", 0.18, 1.0)

	if not qa_pose_locked:
		_step_anim_cues(delta)
		_step_vfx_and_bolts(delta)
		_step_practical_vfx(delta)

	if _police_rig != null and combined_active:
		var pboost := (1.0 if (alert_active or police_overdrive or _ultimate_active) else 0.0)
		_police_rig.step(delta, _time, pboost, env_night_factor, visible and not (is_piloted and is_first_person), true)

	if is_piloted:
		var sdt_d := minf(delta, 0.033)
		_cam_drop_vel += (-32.0 * _cam_drop_y - 6.0 * _cam_drop_vel) * sdt_d
		_cam_drop_y = clampf(_cam_drop_y + _cam_drop_vel * sdt_d, -1.6, 1.2)
		_cam_roll_vel += (-28.0 * _cam_roll_deg - 5.4 * _cam_roll_vel) * sdt_d
		_cam_roll_deg = clampf(_cam_roll_deg + _cam_roll_vel * sdt_d, -2.8, 2.8)
		# Smooth multi-harmonic low-frequency cinema quake (replaces jittery white-noise randf_range!)
		var s_t := _time * 24.0
		var sh := Vector3(
			sin(s_t) * 0.65 + cos(s_t * 1.73) * 0.35,
			cos(s_t * 0.91) * 0.78 + sin(s_t * 2.11) * 0.22,
			0.0
		) * (shake_strength * 0.88 * user_shake_scale)
		if is_first_person:
			if cockpit != null:
				cockpit.set_freelook_held(is_freelook_held())
				var acc_w := (velocity - _prev_vel_world) / maxf(delta, 0.004)
				var acc_l := global_transform.basis.inverse() * acc_w
				var bt := _find_primary_target()
				var b_d := global_position.distance_to(bt.global_position) if bt != null else -1.0
				var act_s := "JUSTICE FLASH!!" if _ultimate_active else ("SIGNAL CANNON!" if String(_cur_anim).find("Signal_Cannon") >= 0 else ("KIẾM PHÁN QUYẾT" if String(_cur_anim).find("Sword_") >= 0 else ("PATARMOR FLASH" if String(_cur_anim).find("PatArmor") >= 0 else ("CHẮN GIÁP" if _guard_active else "TRỰC CHIẾN 5 XE"))))
				cockpit.step_cockpit(delta, throttle, turn, sprinting, _combat_anim_t > 0.0, _ultimate_active, alert_active, hp, max_hp, justice_charge, speed_kmh, b_d, act_s, acc_l, _turn_ang_vel)
		else:
			var alt_fl_45 := is_freelook_held()
			if alt_fl_45:
				_cam_orbit_idle_t = 0.0
			else:
				_cam_orbit_idle_t += delta
			# Smooth behind-mecha follow-yaw when walking/turning without mouse drag (paused when qa_pose_locked or Hold-Alt Free-Look!)
			if not qa_pose_locked and not alt_fl_45 and _cam_orbit_idle_t > 1.15 and (absf(throttle) > 0.1 or absf(_turn_ang_vel) > 0.08):
				cam_yaw = lerp_angle(cam_yaw, rotation.y, clampf(delta * 2.25, 0.0, 1.0))
			if qa_pose_locked or absf(wrapf(cam_yaw - _cam_yaw_vis, -PI, PI)) > 0.55 or absf(cam_pitch - _cam_pitch_vis) > 0.42:
				_cam_yaw_vis = cam_yaw
				_cam_pitch_vis = cam_pitch
			else:
				var sm_r := 1.0 - exp(-24.0 * delta)
				_cam_yaw_vis = lerp_angle(_cam_yaw_vis, cam_yaw, sm_r)
				_cam_pitch_vis = lerpf(_cam_pitch_vis, cam_pitch, sm_r)

			var want_fin_45 := (not qa_pose_locked) and (not alt_fl_45) and _ultimate_active
			_finisher_cam_blend = 0.0 if qa_pose_locked else move_toward(_finisher_cam_blend, 1.0 if want_fin_45 else 0.0, delta * (3.8 if want_fin_45 else 2.2))
			var f45 := _finisher_cam_blend * _finisher_cam_blend * (3.0 - 2.0 * _finisher_cam_blend)
			var want_left := cam_left_shoulder or String(_cur_anim).find("Signal_Cannon") >= 0
			var base_piv := Vector3(-15.5, 23.0, 0.0) if want_left else Vector3(13.5, 22.0, 0.0)
			var target_piv := base_piv.lerp(Vector3(2.0, 25.0, 0.0), f45)
			_cam_pivot.position = target_piv if qa_pose_locked else _cam_pivot.position.lerp(target_piv, clampf(delta * 7.0, 0.0, 1.0))
			var yaw_rel := lerp_angle(_cam_yaw_vis - rotation.y, deg_to_rad(136.0), f45)
			var pitch_use := lerpf(_cam_pitch_vis, deg_to_rad(-7.5), f45)
			_cam_pivot.rotation = Vector3(-pitch_use, yaw_rel, deg_to_rad(_cam_roll_deg * 0.45 + _turn_ang_vel * 1.1))
			var want_lag := 0.0 if qa_pose_locked else (clampf(fwd_accel * 0.24, -3.5, 4.5) + (3.6 if sprinting else 0.0) + (2.8 if _is_airborne else 0.0))
			_cam_lag_dist = 0.0 if qa_pose_locked else lerpf(_cam_lag_dist, want_lag, clampf(delta * 3.6, 0.0, 1.0))
			if _cam_arm != null:
				_cam_arm.spring_length = lerpf(cam_dist + _cam_lag_dist, 56.0, f45)
			_cam_3p.position = Vector3(0.0, _cam_drop_y, 0.0) + sh
			# Real 2004 Toei 35mm Monumental Lens (46 deg base; tightens to 39 deg on Justice Flash & 41 deg on Signal Cannon!)
			var want_fov := 46.0 + (0.0 if qa_pose_locked else (user_fov_offset + (-7.0 if _ultimate_active else (-5.0 if String(_cur_anim).find("Signal_Cannon") >= 0 else (3.5 if sprinting else (3.0 if _is_airborne else 0.0))))))
			_cam_3p.fov = 46.0 if qa_pose_locked else lerpf(_cam_3p.fov, clampf(want_fov, 34.0, 74.0), clampf(delta * 5.0, 0.0, 1.0))
			var aim_fwd := -_cam_pivot.global_transform.basis.z
			_cam_3p.look_at(_cam_pivot.global_position + aim_fwd * 45.0, Vector3.UP)
		_prev_vel_world = velocity


func get_hud_status() -> Dictionary:
	return {
		"form": 3, # Dedicated Form 3 = Dekaranger Robo 45m!
		"form_name": "DEKARANGER ROBO (DELTA SQUAD 45M)",
		"form_short": "DEKARANGER 45M",
		"hp": hp,
		"max_hp": max_hp,
		"volcanic_charge": justice_charge,
		"speed_kmh": speed_kmh,
		"is_first_person": is_first_person,
		"freelook_active": is_freelook_held(),
		"cockpit_cam": cockpit.get_cam_mode_label() if cockpit != null else "MẮT LÁI PATSTRIKER #01 (1P)",
		"cockpit_cam_mode": cockpit.cam_mode if cockpit != null else 0,
		"pilot_name": "DEKARED #01 (SIÊU NHÂN ĐỎ · PATSTRIKER)",
		"alert_active": alert_active,
		"cockpit_red_light": is_cockpit_red_light_on(),
		"volcanic_firing": _ultimate_active,
		"pilot_clip": String(_cur_anim),
		"auto_turret": ai_wingman_enabled,
		"unmanned_ai_enabled": unmanned_ai_enabled,
		"ai_mode_label": _ai_mode_label,
		"wapper_t": _wapper_active_t,
		"stop_barrier_t": _stop_barrier_t,
		"in_cutin": false,
		"skills": {
			"accent": Color(1.0, 0.34, 0.24),
			"lmb": "KIẾM PHÁN QUYẾT 3 ĐÒN",
			"q_name": "SIGNAL CANNON",
			"q_cd": _cannon_cd, "q_active": false,
			"f_cd": _kick_cd,
			"g_cd": _wapper_cd,
			"u_cd": _barrier_cd,
			"u_active": (_stop_barrier_t > 0.0),
			"u_active_t": _stop_barrier_t,
			"t_cd": _flash_cd,
			"shift_name": "CHẮN GIÁP / PHẢN ĐÒN", "shift_active": _guard_active,
			"r_name": "JUSTICE FLASH!", "r_ready": justice_charge >= 40.0,
		},
	}
