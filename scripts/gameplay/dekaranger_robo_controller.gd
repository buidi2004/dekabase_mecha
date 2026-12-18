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

const GLB_PATH := "res://assets/models/dekaranger_robo.glb"
const SH_LASER_BEAM := preload("res://shaders/tokusatsu_laser_beam.gdshader")
const PARK_POS := Vector3(48.0, 0.0, -14.0)
const PARK_YAW := deg_to_rad(18.0)

var is_piloted := false
var combined_active := false
var ai_wingman_enabled := false
var is_first_person := false
var alert_active := false
var sfx: SpdSfxEngine = null

var hp := 6800.0
var max_hp := 6800.0
var justice_charge := 100.0 # 0..100 Ultimate Gauge (JUSTICE FLASH! ready >= 40%)
var speed_kmh := 0.0

var cam_yaw := 0.0
var cam_pitch := deg_to_rad(13.0)
var cam_dist := 78.0
var cam_left_shoulder := false
var shake_strength := 0.0

# Combat states & cooldowns
var _combo_idx := 0
var _combo_reset_t := 0.0
var _combat_anim_t := 0.0
var _cannon_cd := 0.0
var _kick_cd := 0.0
var _flash_cd := 0.0
var _guard_active := false
var _guard_press_t := -10.0
var _stagger_t := 0.0
var _knockdown_t := 0.0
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

# Wingman AI state
var _ai_think_t := 0.0
var _ai_strafe_dir := 1.0
var _cached_boss: TrainingDummy = null
var _knockback_vel := Vector3.ZERO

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
var _cam_3p: Camera3D
var _cam_1p: Camera3D
var _park_ring: MeshInstance3D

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


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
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
	GlbLoaderUtil.build_merged_shadow_proxy(_glb_inst)

	_anim = GlbLoaderUtil.find_animation_player(_glb_inst)
	_skel = GlbLoaderUtil.find_skeleton(_glb_inst)
	if _skel != null:
		_bone_sword = _skel.find_bone("Bone_Weapon_Sword")
		_bone_sword_tip = _skel.find_bone("Bone_Sword_Tip")
		_bone_muzzle = _skel.find_bone("Bone_Muzzle_Cannon")
		_bone_flash = _skel.find_bone("Bone_Flash_Chest")
		_bone_head = _skel.find_bone("Bone_Head")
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
	# Over-the-right-shoulder heroic 3P framing: Dekaranger Robo frames cleanly on left/lower-third while center crosshair has 100% clear sightline to Boss!
	_cam_pivot.position = Vector3(14.5, 32.5, 0.0)
	add_child(_cam_pivot)

	_cam_3p = Camera3D.new()
	_cam_3p.name = "DekaRobo_Cam3P"
	_cam_3p.fov = 56.0
	_cam_3p.near = 0.5
	_cam_3p.far = 3600.0
	_cam_pivot.add_child(_cam_3p)

	_cam_1p = Camera3D.new()
	_cam_1p.name = "DekaRobo_Cam1P_Cockpit"
	_cam_1p.fov = 68.0
	_cam_1p.near = 0.2
	_cam_1p.far = 3600.0
	_cam_1p.position = Vector3(0.0, 39.2, -3.2)
	add_child(_cam_1p)


func _build_park_beacon() -> void:
	_park_ring = MeshInstance3D.new()
	_park_ring.name = "DekaRobo_BoardRing"
	var tm := TorusMesh.new(); tm.inner_radius = 12.2; tm.outer_radius = 13.0; tm.rings = 32; tm.ring_segments = 6
	_park_ring.mesh = tm
	_park_ring.position = Vector3(0.0, 0.14, 0.0)
	_park_ring.material_override = _mk_em(Color(1.0, 0.30, 0.24, 0.72), 2.2, true)
	_park_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_park_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_park_ring)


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
	if not active:
		is_piloted = false
		ai_wingman_enabled = false
		velocity = Vector3.ZERO
		speed_kmh = 0.0
		if _park_ring != null:
			_park_ring.visible = false
	else:
		global_position = Vector3(world_pos.x, 0.0, world_pos.z)
		rotation.y = world_yaw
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
	if _park_ring != null:
		_park_ring.visible = (not active) and (not ai_wingman_enabled)
	if active:
		ai_wingman_enabled = false
		cam_yaw = rotation.y
		cam_pitch = deg_to_rad(13.0)
		_activate_camera()
	else:
		_guard_active = false
		if not ai_wingman_enabled:
			velocity = Vector3.ZERO
			speed_kmh = 0.0


func set_wingman_ai(enabled: bool) -> void:
	if is_piloted and enabled:
		return
	ai_wingman_enabled = enabled
	if _park_ring != null:
		_park_ring.visible = (not is_piloted) and (not ai_wingman_enabled)
	if not enabled:
		velocity = Vector3.ZERO
		speed_kmh = 0.0
		if _combat_anim_t <= 0.0:
			_play_anim("AN_DekaRobo_Idle_Ready", 0.2)


func recall_to_plaza() -> void:
	global_position = PARK_POS
	rotation.y = PARK_YAW
	velocity = Vector3.ZERO
	_knockback_vel = Vector3.ZERO
	speed_kmh = 0.0
	_combat_anim_t = 0.0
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


func _spawn_plasma_bolt_node(pos: Vector3, dir: Vector3, is_red: bool) -> Node3D:
	## 2-Layer Toei Tokusatsu Plasma Bolt (white-hot all-angle core + Fresnel plasma sheath) -> 100% visible from rear, side & front!
	var root := Node3D.new()
	_fx_root.add_child(root)
	root.global_position = pos
	if dir.length_squared() > 0.001:
		root.look_at(pos + dir * 10.0, Vector3.FORWARD if absf(dir.y) > 0.99 else Vector3.UP)

	var sheath := MeshInstance3D.new()
	sheath.mesh = _mesh_bolt
	sheath.material_override = _mat_bolt_red if is_red else _mat_bolt_cyan
	sheath.scale = Vector3(1.95, 1.95, 1.85)
	sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheath.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	root.add_child(sheath)

	var core := MeshInstance3D.new()
	core.mesh = _mesh_bolt
	core.material_override = _mat_core_red if is_red else _mat_core_cyan
	core.scale = Vector3(0.90, 0.90, 1.45)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	root.add_child(core)
	return root


func _spawn_muzzle_flash(muz: Vector3, dir: Vector3, is_red: bool) -> void:
	## Bright 2-layer additive Tokusatsu muzzle starburst + expanding plasma shock ring at Signal Cannon tip!
	var core := MeshInstance3D.new()
	core.mesh = _mesh_flash_sph
	core.material_override = _mat_core_red if is_red else _mat_core_cyan
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fx_root.add_child(core)
	core.global_position = muz + dir * 1.5
	core.scale = Vector3(2.4, 2.4, 3.8)
	_active_vfx.append({"node": core, "life": 0.14, "max_life": 0.14, "kind": "flash_dome", "max_r": 4.2})

	var halo := MeshInstance3D.new()
	halo.mesh = _mesh_flash_sph
	halo.material_override = _mat_bolt_red if is_red else _mat_bolt_cyan
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fx_root.add_child(halo)
	halo.global_position = muz + dir * 1.5
	halo.scale = Vector3(4.6, 4.6, 5.2)
	_active_vfx.append({"node": halo, "life": 0.18, "max_life": 0.18, "kind": "flash_dome", "max_r": 7.5})

	_spawn_ground_ring(muz + dir * 2.2, Color(1.0, 0.36, 0.14) if is_red else Color(0.20, 0.88, 1.0), 8.5)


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
		_spawn_muzzle_flash(muz, dir, true)
		for bi in 3:
			_spawn_plasma_bolt_node(muz + dir * (16.0 + float(bi) * 26.0), dir, (bi % 2 == 0))


func toggle_camera_view() -> bool:
	is_first_person = not is_first_person
	if is_piloted:
		_activate_camera()
	return is_first_person


func _activate_camera() -> void:
	if _cam_1p != null: _cam_1p.current = is_first_person
	if _cam_3p != null: _cam_3p.current = not is_first_person


func get_active_camera() -> Camera3D:
	return _cam_1p if is_first_person else _cam_3p


func is_player_at_boarding_ring(player_pos: Vector3) -> bool:
	if not combined_active or is_piloted:
		return false
	return Vector2(player_pos.x - global_position.x, player_pos.z - global_position.z).length() < 15.5


func handle_mouse_look(rel: Vector2) -> void:
	if not is_piloted:
		return
	cam_yaw -= rel.x * 0.0028
	cam_pitch = clampf(cam_pitch - rel.y * 0.0024, deg_to_rad(-18.0), deg_to_rad(46.0))


func handle_mouse_zoom(delta_dist: float) -> void:
	if not is_piloted or is_first_person:
		return
	cam_dist = clampf(cam_dist + delta_dist, 46.0, 145.0)


# ==============================================================================
# TOKUSATSU COMBAT MOVESET (Judgment Sword 3-Hit, Signal Cannon, Spin Kick, PatArmor Flash, JUSTICE FLASH!)
# ==============================================================================
func trigger_primary_attack() -> void:
	if _combat_anim_t > 0.18 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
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


func trigger_signal_cannon() -> void:
	if _cannon_cd > 0.0 or _combat_anim_t > 0.25 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_cannon_cd = 2.8
	_combat_anim_t = 1.25
	_guard_active = false
	_pending_cannon_shots = [0.33, 0.60, 0.87]
	_play_anim("AN_DekaRobo_Signal_Cannon", 0.10, 1.05, true)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.16)
	if is_piloted:
		voice_line_triggered.emit("DEKARANGER ROBO (45M)", "SIGNAL CANNON — KHAI HỎA 3 PHÁT PHÁO TÍN HIỆU!!")


func trigger_spin_kick() -> void:
	if _kick_cd > 0.0 or _combat_anim_t > 0.25 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_kick_cd = 3.6
	_combat_anim_t = 1.18
	_guard_active = false
	_pending_kick = true
	_play_anim("AN_DekaRobo_Spin_Kick", 0.10, 1.05, true)
	if sfx: sfx.play_mecha_sfx("mecha_turbine_shift", -3.5, 0.04, 1.22)


func trigger_patarmor_flash() -> void:
	if _flash_cd > 0.0 or _combat_anim_t > 0.25 or _stagger_t > 0.0 or _knockdown_t > 0.0 or _ultimate_active:
		return
	_flash_cd = 6.5
	_combat_anim_t = 1.25
	_guard_active = false
	_pending_flash = true
	_play_anim("AN_DekaRobo_PatArmor_Flash", 0.10, 1.0, true)
	if sfx: sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.03, 1.25)
	if is_piloted:
		voice_line_triggered.emit("DEKARANGER ROBO (45M)", "PATARMOR FLASH! CHỚP ĐÈN PHA LÀM CHOÁNG QUÁI VẬT!!")


func trigger_justice_flash() -> void:
	if _ultimate_active or _stagger_t > 0.0 or _knockdown_t > 0.0:
		return
	if justice_charge < 40.0:
		if is_piloted:
			voice_line_triggered.emit("DEKARANGER ROBO (45M)", "Chưa đủ năng lượng JUSTICE FLASH! (%d%% / 40%%)" % int(justice_charge))
		return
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
	voice_line_triggered.emit("DEKARANGER ROBO (45M)", "JUDGEMENT SWORD — JUSTICE FLASH!! CHÉM CHỮ X THI HÀNH CÔNG LÝ!!")


func trigger_rollcall() -> void:
	if _combat_anim_t > 0.2 or _ultimate_active:
		return
	_combat_anim_t = 2.15
	_play_anim("AN_DekaRobo_Hero_RollCall", 0.14, 1.0, true)
	if sfx:
		sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.02, 1.12)
		sfx.play_sfx("sword_draw", -2.5, 0.03, 0.75)
	voice_line_triggered.emit("DEKARANGER ROBO (45M)", "HỢP THỂ 5 CHIẾN XA PATMACHINES! DEKARANGER ROBO 45M SẴN SÀNG TÁC CHIẾN!!")


func trigger_hit_stagger(source_pos: Vector3) -> void:
	_stagger_t = 0.85
	_combat_anim_t = 0.85
	_ultimate_active = false
	var push := (global_position - source_pos)
	push.y = 0.0
	if push.length_squared() < 0.01: push = global_transform.basis.z
	_knockback_vel = push.normalized() * 14.0
	_play_anim("AN_DekaRobo_Hit_Stagger", 0.08, 1.0, true)
	if sfx: sfx.play_mecha_sfx("mecha_armor_hit", -1.5, 0.04, 1.12)


func trigger_knockdown(source_pos: Vector3) -> void:
	_knockdown_t = 2.15
	_combat_anim_t = 2.15
	_ultimate_active = false
	var push := (global_position - source_pos)
	push.y = 0.0
	if push.length_squared() < 0.01: push = global_transform.basis.z
	_knockback_vel = push.normalized() * 20.0
	_play_anim("AN_DekaRobo_Knockdown_Recover", 0.08, 1.0, true)
	if sfx:
		sfx.play_mecha_sfx("mecha_armor_hit", -0.5, 0.03, 1.05)
		sfx.play_mecha_sfx("mecha_step", -1.0, 0.04, 1.14)


func take_mecha_damage(raw_dmg: float, source_pos: Vector3) -> Dictionary:
	var final_dmg := raw_dmg
	var label := "DEKARANGER ROBO TRÚNG ĐÒN!"
	if _guard_active:
		if (_time - _guard_press_t) <= 0.45:
			final_dmg = 0.0
			justice_charge = minf(100.0, justice_charge + 25.0)
			label = "PHẢN CHẮN HOÀN HẢO (+25% JUSTICE)!"
			if sfx:
				sfx.play_mecha_sfx("mecha_shield", -0.5, 0.02, 1.15)
				sfx.play_sfx("deflect", -0.5, 0.03, 0.90)
			_spawn_ground_ring(global_position + Vector3(0.0, 22.0, 0.0), Color(1.0, 0.90, 0.25), 18.0)
		else:
			final_dmg = raw_dmg * 0.25
			label = "GIÁP PATMACHINES CHẶN 75%!"
			if sfx: sfx.play_mecha_sfx("mecha_shield", -2.5, 0.04, 1.12)
	else:
		if final_dmg >= 300.0:
			trigger_knockdown(source_pos)
		elif final_dmg >= 80.0:
			trigger_hit_stagger(source_pos)
	hp = maxf(400.0, hp - final_dmg)
	shake_strength = maxf(shake_strength, 0.55 if final_dmg > 150.0 else 0.22)
	mecha_damage_taken.emit(final_dmg, label)
	return {"damage": final_dmg, "label": label}


func _find_primary_target() -> Node3D:
	if is_instance_valid(_cached_boss) and _cached_boss.entity_enabled and not _cached_boss.is_ko:
		return _cached_boss
	_cached_boss = null
	var best_other: Node3D = null
	var best_d := 420.0
	for n in get_tree().get_nodes_in_group("training_dummies"):
		if n is TrainingDummy and n.entity_enabled and not n.is_ko:
			if n.preset == TrainingDummy.Preset.GIANT_MECHANOID:
				_cached_boss = n
				return n
			var d := global_position.distance_to(n.global_position)
			if d < best_d:
				best_d = d
				best_other = n
	return best_other


func _deal_melee_arc(dmg: float, reach: float, atk_name: String, stun_s: float = 0.0) -> int:
	var hits := 0
	var fwd := -global_transform.basis.z
	var center := global_position + fwd * (reach * 0.45) + Vector3(0.0, 22.0, 0.0)
	for grp in ["training_dummies", "alienizer_enemies"]:
		for n in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			if n.get("is_ko") == true or n.get("entity_enabled") == false:
				continue
			var np: Vector3 = (n as Node3D).global_position
			var d_xz := Vector2(np.x - global_position.x, np.z - global_position.z).length()
			if d_xz <= reach:
				if n.has_method("apply_hit"):
					n.apply_hit(dmg, np + Vector3(0.0, 18.0, 0.0), fwd, atk_name)
					hits += 1
				elif n.has_method("take_damage"):
					n.take_damage(dmg, fwd, atk_name)
					hits += 1
				if stun_s > 0.0 and n is TrainingDummy:
					(n as TrainingDummy)._ai_attack_cd = maxf((n as TrainingDummy)._ai_attack_cd, stun_s + 1.5)
					(n as TrainingDummy)._ai_charge_timer = 0.0
	if hits > 0:
		justice_charge = minf(100.0, justice_charge + (14.0 if not _ultimate_active else 0.0))
		shake_strength = maxf(shake_strength, 0.48)
		ground_quake_impulse.emit(center, 0.85)
		_spawn_ground_ring(Vector3(center.x, 0.35, center.z), Color(1.0, 0.86, 0.24) if _ultimate_active else Color(0.28, 0.94, 1.0), 22.0)
	return hits


func _fire_signal_cannon_bolt() -> void:
	var muz := _bone_world_pos(_bone_muzzle, Vector3(11.0, 24.5, -12.0))
	var fwd := -global_transform.basis.z
	var tgt := _find_primary_target()
	var dir := fwd
	if tgt != null and global_position.distance_to(tgt.global_position) < 340.0:
		var aim_p := tgt.global_position + Vector3(0.0, 32.0 if (tgt is TrainingDummy and (tgt as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID) else 1.2, 0.0)
		var to_t := (aim_p - muz).normalized()
		if to_t.dot(fwd) > 0.35:
			dir = to_t
	var is_red := (_pending_cannon_shots.size() % 2 == 0)
	var bolt := _spawn_plasma_bolt_node(muz + dir * 4.5, dir, is_red)
	_spawn_muzzle_flash(muz, dir, is_red)
	_active_bolts.append({"node": bolt, "dir": dir, "speed": 265.0, "life": 1.8, "dmg": 165.0})
	if sfx:
		sfx.play_mecha_sfx("mecha_cannon", -2.0, 0.05, 1.22 if is_red else 1.10)
	shake_strength = maxf(shake_strength, 0.24)


var _ring_mat_cache: Dictionary = {}

func _spawn_ground_ring(pos: Vector3, col: Color, max_r: float = 16.0) -> void:
	var ckey := col.to_rgba32()
	var mat: StandardMaterial3D = _ring_mat_cache.get(ckey, null)
	if mat == null:
		mat = _mk_em(Color(col.r, col.g, col.b, 0.85), 3.6, true)
		_ring_mat_cache[ckey] = mat
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_ring
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fx_root.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(2.5, 0.28, 2.5)
	_active_vfx.append({"node": mi, "life": 0.45, "max_life": 0.45, "kind": "ring", "max_r": max_r})


func _spawn_x_justice_slash() -> void:
	## Authentic Toei Tokusatsu Curved Plasma Crescent X-Slash + Central Impact Starburst right ahead of the Judgment Sword!
	var fwd := -global_transform.basis.z
	var center := global_position + fwd * 30.0 + Vector3(0.0, 24.0, 0.0)
	for ang_d in [-40.0, 40.0]:
		var arc := MeshInstance3D.new()
		arc.mesh = _mesh_crescent
		arc.material_override = _mat_beam_gold
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_fx_root.add_child(arc)
		arc.global_position = center
		arc.rotation.y = rotation.y
		arc.rotate_object_local(Vector3.FORWARD, deg_to_rad(ang_d))
		arc.scale = Vector3(1.18, 1.18, 1.18)
		_active_vfx.append({"node": arc, "life": 0.65, "max_life": 0.65, "kind": "slash_x", "fwd": fwd})
	# Central white-gold plasma intersection starburst flare!
	var core_f := MeshInstance3D.new()
	core_f.mesh = _mesh_flash_sph
	core_f.material_override = _mat_beam_gold
	core_f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core_f.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fx_root.add_child(core_f)
	core_f.global_position = center + fwd * 4.5
	core_f.scale = Vector3(4.2, 4.2, 4.2)
	_active_vfx.append({"node": core_f, "life": 0.42, "max_life": 0.42, "kind": "flash_dome", "max_r": 12.0})


func _spawn_flash_dome() -> void:
	var origin := _bone_world_pos(_bone_flash, Vector3(0.0, 34.0, -7.0))
	var sp := MeshInstance3D.new()
	sp.mesh = _mesh_flash_sph
	sp.material_override = _mat_flash_white
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fx_root.add_child(sp)
	sp.global_position = origin
	sp.scale = Vector3.ONE * 4.0
	_active_vfx.append({"node": sp, "life": 0.55, "max_life": 0.55, "kind": "flash_dome", "max_r": 46.0})


func _step_anim_cues(delta: float) -> void:
	if _anim == null or not _anim.is_playing():
		return
	var pos := _anim.current_animation_position
	var an := String(_cur_anim)

	# Footstep cadence synced to baked keyframe timestamps!
	if an == "AN_DekaRobo_Walk" or an == "AN_DekaRobo_Walk_Back" or an == "AN_DekaRobo_Run_Dash" or an.begins_with("AN_DekaRobo_Strafe_"):
		var steps := [0.02, 0.42] if an == "AN_DekaRobo_Run_Dash" else ([0.53, 0.82] if an.begins_with("AN_DekaRobo_Strafe_") else [0.02, 0.62])
		for st in steps:
			if _prev_anim_pos >= 0.0 and ((_prev_anim_pos < st and pos >= st) or (pos < _prev_anim_pos and st <= pos)):
				if sfx:
					sfx.play_mecha_sfx("mecha_step", -5.5 if is_piloted else -10.5, 0.05, 1.18)
				_spawn_ground_ring(global_position + Vector3(0.0, 0.25, 0.0), Color(0.55, 0.82, 1.0), 8.5)
				if is_piloted:
					ground_quake_impulse.emit(global_position, 0.22)

	# Sword combo impact cue
	if _pending_sword_hit > 0 and pos >= _pending_sword_t:
		var idx := _pending_sword_hit
		_pending_sword_hit = 0
		var dmg := 260.0 if idx == 1 else (310.0 if idx == 2 else 460.0)
		var nm := "JUDGEMENT SWORD SLASH #%d!" % idx if idx < 3 else "JUDGEMENT SWORD HEAVY CLEAVE!!"
		if sfx:
			sfx.play_mecha_sfx("sword_slash_heavy", -1.5, 0.04, 0.72 if idx < 3 else 0.62)
			if idx == 3: sfx.play_mecha_sfx("explosion_giant", -3.0, 0.04, 1.12)
		_deal_melee_arc(dmg, 68.0, nm)

	# Signal Cannon 3-shot recoil bursts
	if not _pending_cannon_shots.is_empty():
		var nxt := _pending_cannon_shots[0]
		if pos >= nxt:
			_pending_cannon_shots.remove_at(0)
			_fire_signal_cannon_bolt()

	# Spin Kick impact
	if _pending_kick and pos >= 0.50:
		_pending_kick = false
		if sfx:
			sfx.play_mecha_sfx("mecha_punch", -1.0, 0.04, 1.16)
			sfx.play_mecha_sfx("explosion_giant", -4.5, 0.04, 1.18)
		_deal_melee_arc(340.0, 58.0, "DEKARANGER SPIN KICK!", 1.0)

	# PatArmor Flash stun dome
	if _pending_flash and pos >= 0.50:
		_pending_flash = false
		if sfx: sfx.play_mecha_sfx("mecha_knee_laser", -1.5, 0.02, 1.24)
		_spawn_flash_dome()
		_deal_melee_arc(210.0, 115.0, "PATARMOR FLASH STUN!", 2.5)

	# Ultimate JUSTICE FLASH! cues (Charge @ 0.45s, Slash 1 @ 1.07s, X-Slash 2 @ 1.47s!)
	if _pending_jf_charge and pos >= 0.45:
		_pending_jf_charge = false
		var tip := _bone_world_pos(_bone_sword_tip, Vector3(-11.0, 42.0, -6.0))
		_spawn_ground_ring(tip, Color(1.0, 0.88, 0.20), 20.0)
	if _pending_jf_s1 and pos >= 1.07:
		_pending_jf_s1 = false
		if sfx:
			sfx.play_mecha_sfx("sword_slash_heavy", 0.0, 0.02, 0.58)
			sfx.play_mecha_sfx("explosion_giant", -1.5, 0.03, 1.06)
		_deal_melee_arc(680.0, 92.0, "JUSTICE FLASH · X-SLASH 1!!")
	if _pending_jf_s2 and pos >= 1.47:
		_pending_jf_s2 = false
		if sfx:
			sfx.play_mecha_sfx("sword_slash_heavy", 0.5, 0.02, 0.54)
			sfx.play_mecha_sfx("explosion_giant", 0.0, 0.02, 0.96)
		_spawn_x_justice_slash()
		_deal_melee_arc(760.0, 98.0, "JUDGEMENT SWORD: JUSTICE FLASH FINISHER!!", 2.0)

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
					var tr := MeshInstance3D.new()
					tr.mesh = _mesh_slash
					tr.material_override = _mat_slash_gold if _sword_trail_gold else _mat_slash_cyan
					tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					tr.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
					_fx_root.add_child(tr)
					tr.global_position = _prev_sword_tip.lerp(tip_now, 0.5)
					tr.scale = Vector3(1.8 if _sword_trail_gold else 1.1, 1.8 if _sword_trail_gold else 1.1, seg.length())
					var dn := seg.normalized()
					tr.look_at(tip_now + dn, Vector3.FORWARD if absf(dn.y) > 0.99 else Vector3.UP)
					_active_vfx.append({"node": tr, "life": 0.26, "max_life": 0.26, "kind": "trail"})
				_prev_sword_tip = tip_now

	_prev_anim_pos = pos


func _step_vfx_and_bolts(delta: float) -> void:
	var dummies: Array[Node] = []
	var enemies: Array[Node] = []
	if not _active_bolts.is_empty():
		dummies = get_tree().get_nodes_in_group("training_dummies")
		enemies = get_tree().get_nodes_in_group("alienizer_enemies")
	for i in range(_active_bolts.size() - 1, -1, -1):
		var b: Dictionary = _active_bolts[i]
		var nd: Node3D = b["node"]
		b["life"] = float(b["life"]) - delta
		var step_v: Vector3 = (b["dir"] as Vector3) * float(b["speed"]) * delta
		nd.global_position += step_v
		var hit := false
		for grp_nodes in [dummies, enemies]:
			for en in grp_nodes:
				if not is_instance_valid(en) or not (en is Node3D): continue
				if en.get("is_ko") == true or en.get("entity_enabled") == false: continue
				var is_big: bool = (en is TrainingDummy and (en as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
				var center: Vector3 = (en as Node3D).global_position + Vector3(0.0, 32.0 if is_big else 1.1, 0.0)
				if nd.global_position.distance_to(center) < (24.0 if is_big else 3.2):
					if en.has_method("apply_hit"):
						en.apply_hit(float(b["dmg"]), nd.global_position, b["dir"], "SIGNAL CANNON!")
					elif en.has_method("take_damage"):
						en.take_damage(float(b["dmg"]), b["dir"], "SIGNAL CANNON!")
					if sfx: sfx.play_sfx("explosion", -4.5, 0.06, 1.05)
					_spawn_ground_ring(nd.global_position, Color(1.0, 0.45, 0.16), 12.0)
					justice_charge = minf(100.0, justice_charge + 6.0)
					hit = true
					break
			if hit: break
		if hit or float(b["life"]) <= 0.0:
			nd.queue_free()
			_active_bolts.remove_at(i)

	for i in range(_active_vfx.size() - 1, -1, -1):
		var v: Dictionary = _active_vfx[i]
		var nd: MeshInstance3D = v["node"]
		v["life"] = float(v["life"]) - delta
		if float(v["life"]) <= 0.0 or not is_instance_valid(nd):
			if is_instance_valid(nd): nd.queue_free()
			_active_vfx.remove_at(i)
			continue
		var r := clampf(float(v["life"]) / float(v["max_life"]), 0.0, 1.0)
		var kind: String = v["kind"]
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


func _step_wingman_ai(delta: float) -> Vector3:
	var tgt := _find_primary_target()
	if tgt == null:
		return Vector3.ZERO
	_ai_think_t -= delta
	var to_t := tgt.global_position - global_position
	to_t.y = 0.0
	var dist := to_t.length()
	if dist < 0.5:
		return Vector3.ZERO
	var dir := to_t / dist
	var want_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, want_yaw, clampf(delta * 3.2, 0.0, 1.0))

	if _combat_anim_t > 0.0 or _stagger_t > 0.0 or _knockdown_t > 0.0:
		return Vector3.ZERO

	# Flanking + autonomous combo / Signal Cannon / Justice Flash support!
	if _ai_think_t <= 0.0:
		_ai_think_t = randf_range(0.85, 1.55)
		if randf() < 0.35:
			_ai_strafe_dir = -_ai_strafe_dir
		if dist < 64.0:
			if justice_charge >= 75.0:
				trigger_justice_flash()
			elif randf() < 0.28 and _kick_cd <= 0.0:
				trigger_spin_kick()
			else:
				trigger_primary_attack()
			return Vector3.ZERO
		elif dist < 210.0 and _cannon_cd <= 0.0 and randf() < 0.65:
			trigger_signal_cannon()
			return Vector3.ZERO

	if dist > 56.0:
		return dir * (28.0 if dist > 110.0 else 19.0)
	var side := Vector3(-dir.z, 0.0, dir.x) * _ai_strafe_dir
	return side * 10.0


func _physics_process(delta: float) -> void:
	if not combined_active:
		return
	_time += delta
	_cannon_cd = maxf(0.0, _cannon_cd - delta)
	_kick_cd = maxf(0.0, _kick_cd - delta)
	_flash_cd = maxf(0.0, _flash_cd - delta)
	_stagger_t = maxf(0.0, _stagger_t - delta)
	_knockdown_t = maxf(0.0, _knockdown_t - delta)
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

	var throttle := 0.0
	var strafe := 0.0
	var turn := 0.0
	var sprinting := false
	var desire_vel := Vector3.ZERO

	if is_piloted:
		if _stagger_t <= 0.0 and _knockdown_t <= 0.0 and not _ultimate_active:
			var want_g := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			if want_g and not _guard_active:
				_guard_press_t = _time
			_guard_active = want_g and _combat_anim_t <= 0.0

			if not _guard_active and _combat_anim_t <= 0.15:
				if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): throttle += 1.0
				if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): throttle -= 1.0
				sprinting = Input.is_key_pressed(KEY_SHIFT) and throttle > 0.1
				if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
					if Input.is_key_pressed(KEY_SHIFT): strafe -= 1.0
					else: turn += 1.0
				if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
					if Input.is_key_pressed(KEY_SHIFT): strafe += 1.0
					else: turn -= 1.0
		rotation.y += turn * 1.45 * delta
		var fwd := -global_transform.basis.z
		var right_v := global_transform.basis.x
		var max_mps := (115.0 / 3.6) if sprinting else (78.0 / 3.6)
		desire_vel = fwd * (throttle * max_mps) + right_v * (strafe * 16.0)
	elif ai_wingman_enabled:
		desire_vel = _step_wingman_ai(delta)

	if _knockback_vel.length() > 0.35:
		_knockback_vel *= exp(-delta * 3.4)
	else:
		_knockback_vel = Vector3.ZERO

	var moving := is_piloted or ai_wingman_enabled or _knockback_vel.length() > 0.35
	if moving:
		var base_vx := lerpf(velocity.x - _knockback_vel.x, desire_vel.x, clampf(delta * 4.2, 0.0, 1.0))
		var base_vz := lerpf(velocity.z - _knockback_vel.z, desire_vel.z, clampf(delta * 4.2, 0.0, 1.0))
		velocity = Vector3(base_vx + _knockback_vel.x, 0.0, base_vz + _knockback_vel.z)
		if velocity.length_squared() > 0.01:
			move_and_slide()
			global_position.y = 0.0
		speed_kmh = Vector2(base_vx, base_vz).length() * 3.6
	else:
		speed_kmh = 0.0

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

	if is_piloted:
		var sh := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * (shake_strength * 0.85)
		if is_first_person:
			_cam_1p.position = Vector3(0.0, 39.2, -3.2) + sh * 0.25
			_cam_1p.rotation = Vector3(clampf(-cam_pitch * 0.45, -0.35, 0.35), 0.0, 0.0)
		else:
			var want_left := cam_left_shoulder or String(_cur_anim).find("Signal_Cannon") >= 0
			var target_piv := Vector3(-17.5, 36.5, 0.0) if want_left else Vector3(14.5, 33.5, 0.0)
			_cam_pivot.position = target_piv if qa_pose_locked else _cam_pivot.position.lerp(target_piv, clampf(delta * 7.0, 0.0, 1.0))
			var yaw_rel := cam_yaw - rotation.y
			_cam_pivot.rotation = Vector3(-cam_pitch, yaw_rel, 0.0)
			_cam_3p.position = Vector3(0.0, 3.5, cam_dist) + sh
			var aim_fwd := -_cam_pivot.global_transform.basis.z
			_cam_3p.look_at(_cam_pivot.global_position + aim_fwd * 45.0, Vector3.UP)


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
		"cockpit_cam": "BUỒNG LÁI PATSTRIKER 1P",
		"alert_active": alert_active,
		"volcanic_firing": _ultimate_active,
		"pilot_clip": String(_cur_anim),
		"auto_turret": ai_wingman_enabled,
		"in_cutin": false,
		"skills": {
			"accent": Color(1.0, 0.34, 0.24),
			"lmb": "KIẾM PHÁN QUYẾT 3 ĐÒN",
			"q_name": "SIGNAL CANNON",
			"q_cd": _cannon_cd, "q_active": false,
			"f_cd": _kick_cd,
			"t_cd": _flash_cd,
			"shift_name": "CHẮN GIÁP / PHẢN ĐÒN", "shift_active": _guard_active,
			"r_name": "JUSTICE FLASH!", "r_ready": justice_charge >= 40.0,
		},
	}
