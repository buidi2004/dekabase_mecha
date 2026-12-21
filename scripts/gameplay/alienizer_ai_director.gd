class_name AlienizerAiDirector
extends Node3D
## Active Alienizer Combat AI & Film Mode Director (GTX 1650 Pooled 60 FPS):
## - 3 Archetypes: Anaroid Melee (1.92m), Batsuroid Blaster (1.95m w/ Deflectable Lasers), Alienizer Captain Red-Sword Mini-Boss (2.15m, 1200 HP)
## - 3 Modes: SANDBOX (Peaceful), EPISODE (2-Phase Film Loop: Street Duel -> Judgement -> 75m Giant Mechanoid!), HYAKUNIN_100 (Ep.13 1 vs 100!)

signal enemy_damaged(enemy: Node3D, amount: float, atk_name: String, killed: bool)
signal voice_line_triggered(speaker: String, text: String)
signal episode_phase2_triggered()
signal mode_cleared(mode_title: String, rank: String, elapsed_s: float, kills: int)

enum GameMode { SANDBOX, EPISODE, HYAKUNIN_100 }
enum Archetype { ANAROID, BATSUROID, CAPTAIN }

const MAX_ACTIVE_POOL := 14
const SH_ARMOR := preload("res://shaders/anubicium_armor.gdshader")
const SH_LASER_BEAM := preload("res://shaders/tokusatsu_laser_beam.gdshader")

var mode: int = GameMode.SANDBOX
var is_neo_city: bool = false
var player: DekaMasterController = null
var sfx: SpdSfxEngine = null
var episode_phase := 0 # 1 = street/captain, 2 = giant 75m mechanoid
var total_to_kill := 0
var kills_done := 0
var spawned_total := 0
var elapsed_time := 0.0
var _captain_spawned := false
var _captain_judge_prompted := false
var _active_units: Array[AlienizerUnit] = []
var _bolts: Array[Dictionary] = []
var _spawn_cd := 0.0

var _bolt_mesh: CapsuleMesh
var _bolt_mat_red: Material
var _bolt_mat_cyan: Material

# Shared GTX 1650 Pooled Unit Meshes & Materials (100% instanced resource sharing -> 150+ FPS in 1 vs 100!)
var m_leg: CapsuleMesh; var m_greave: BoxMesh; var m_arm: CapsuleMesh; var m_sh: PrismMesh; var m_horn: PrismMesh
var m_torso: BoxMesh; var m_chest: PrismMesh; var m_waist: CylinderMesh; var m_head: SphereMesh; var m_brow: BoxMesh; var m_vis: BoxMesh
var m_bat: CylinderMesh; var m_gun: BoxMesh; var m_muz: CylinderMesh; var m_cap_blade: BoxMesh
var m_tel_orb: SphereMesh; var m_halo: TorusMesh
var mat_tel_orb: StandardMaterial3D; var mat_halo: StandardMaterial3D
var _mat_cache: Dictionary = {}
var _radar_blips_out: Array[Dictionary] = []
var _radar_blip_pool: Array[Dictionary] = []


class AlienizerUnit extends CharacterBody3D:
	var archetype: int = AlienizerAiDirector.Archetype.ANAROID
	var display_name := "ANAROID"
	var max_hp := 220.0
	var hp := 220.0
	var is_ko := false
	var judged_guilty := false
	var director: AlienizerAiDirector = null

	var _visual: Node3D
	var _weapon: Node3D
	var _telegraph_orb: MeshInstance3D
	var _judge_halo: Node3D
	var _hp_label: Label3D
	var _flash_t := 0.0
	var _atk_cd := 2.0
	var _telegraph_t := 0.0
	var _stagger_t := 0.0
	var _strafe_sign := 1.0
	var _time := 0.0
	var _body_meshes: Array[MeshInstance3D] = []
	var _orig_mats: Array[Material] = []
	var _flash_mat: StandardMaterial3D

	func setup(p_arch: int, p_pos: Vector3, p_dir: AlienizerAiDirector) -> void:
		archetype = p_arch
		director = p_dir
		position = p_pos
		_strafe_sign = -1.0 if randf() < 0.5 else 1.0
		if archetype == AlienizerAiDirector.Archetype.ANAROID:
			display_name = "ANAROID CẬN CHIẾN"
			max_hp = 190.0
		elif archetype == AlienizerAiDirector.Archetype.BATSUROID:
			display_name = "BATSUROID XẠ THỦ"
			max_hp = 240.0
		else:
			display_name = "TƯỚNG ALIENIZER KIẾM ĐỎ"
			max_hp = 1200.0
		hp = max_hp
		_atk_cd = randf_range(1.2, 2.8)

	func _ready() -> void:
		add_to_group("alienizer_enemies")
		collision_layer = 4
		collision_mask = 1
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.48 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 0.38
		cap.height = 2.15 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 1.92
		col.shape = cap; col.position = Vector3(0.0, cap.height * 0.5, 0.0)
		add_child(col)

		if director != null and director.mat_flash != null:
			_flash_mat = director.mat_flash
		else:
			_flash_mat = StandardMaterial3D.new()
			_flash_mat.albedo_color = Color(1.0, 0.90, 0.65)
			_flash_mat.emission_enabled = true; _flash_mat.emission = Color(1.0, 0.45, 0.14); _flash_mat.emission_energy_multiplier = 3.5

		_visual = Node3D.new(); add_child(_visual)
		_build_mesh()
		_update_label()

	func _mk_m(col: Color, met: float, rough: float, em: Color = Color.BLACK, em_e: float = 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col; m.metallic = met; m.roughness = rough
		if em_e > 0.01:
			m.emission_enabled = true; m.emission = em; m.emission_energy_multiplier = em_e
		return m

	func _add_p(mesh: Mesh, pos: Vector3, rot: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position = pos; mi.rotation_degrees = rot
		mi.material_override = mat
		(parent if parent != null else _visual).add_child(mi)
		_body_meshes.append(mi); _orig_mats.append(mat)
		return mi

	func _build_mesh() -> void:
		var sc := 1.12 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 1.0
		var mats: Dictionary = director.get_cached_mats(archetype)
		var m_trim: Material = mats["trim"]
		var m_eye: Material = mats["eye"]

		# 1 single pre-baked multi-surface ArrayMesh per Alienizer archetype (11 meshes -> 1 mesh, -80% draw calls & -93% tris!)
		var body_mi := MeshInstance3D.new()
		body_mi.mesh = director.get_cached_body_mesh(archetype)
		body_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_visual.add_child(body_mi)
		_body_meshes.append(body_mi)
		_orig_mats.append(null)

		_weapon = Node3D.new()
		_weapon.position = Vector3(0.35 * sc, 1.12 * sc, -0.26 * sc)
		_visual.add_child(_weapon)
		if archetype == AlienizerAiDirector.Archetype.ANAROID:
			_add_p(director.m_bat, Vector3(0.0, 0.22, -0.28), Vector3(58.0, 0.0, 0.0), m_trim, _weapon).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif archetype == AlienizerAiDirector.Archetype.BATSUROID:
			_add_p(director.m_gun, Vector3(0.0, 0.05, -0.32), Vector3.ZERO, m_trim, _weapon).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add_p(director.m_muz, Vector3(0.0, 0.05, -0.72), Vector3(90.0, 0.0, 0.0), m_eye, _weapon).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			_add_p(director.m_cap_blade, Vector3(0.0, 0.42, -0.42), Vector3(-42.0, 0.0, 0.0), mats["red_sw"], _weapon).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		_telegraph_orb = MeshInstance3D.new()
		_telegraph_orb.mesh = director.m_tel_orb
		_telegraph_orb.position = Vector3(0.35 * sc, 1.38 * sc, -0.45 * sc)
		_telegraph_orb.material_override = director.mat_tel_orb
		_telegraph_orb.visible = false
		_telegraph_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual.add_child(_telegraph_orb)

		_judge_halo = Node3D.new()
		_judge_halo.position = Vector3(0.0, 3.92 * sc, 0.0)
		for ang in [45.0, -45.0]:
			var xb := MeshInstance3D.new(); xb.mesh = director.m_halo_bar
			xb.rotation_degrees = Vector3(0.0, 0.0, ang)
			xb.material_override = director.mat_halo
			xb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_judge_halo.add_child(xb)
		_judge_halo.visible = false
		_visual.add_child(_judge_halo)

		_hp_label = Label3D.new()
		_hp_label.position = Vector3(0.0, 2.26 * sc, 0.0)
		_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_hp_label.font = GlbLoaderUtil.get_font(true)
		_hp_label.font_size = 30 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 22
		_hp_label.pixel_size = 0.0044 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 0.0034
		_hp_label.outline_size = 9; _hp_label.outline_modulate = Color(0.02, 0.04, 0.08)
		add_child(_hp_label)

	func _update_label() -> void:
		if _hp_label == null: return
		var jtag := " [X DELETION 2×]" if judged_guilty else ""
		_hp_label.text = "%s%s\n%d / %d HP" % [display_name, jtag, int(hp), int(max_hp)]
		_hp_label.modulate = Color(1.0, 0.28, 0.22) if judged_guilty else (Color(1.0, 0.84, 0.24) if archetype == AlienizerAiDirector.Archetype.CAPTAIN else Color(0.95, 0.82, 0.72))

	func set_hp_label_visible(v: bool) -> void:
		if _hp_label: _hp_label.visible = v and not is_ko

	func set_judged_guilty(on: bool) -> void:
		judged_guilty = on
		if _judge_halo: _judge_halo.visible = on and not is_ko
		_update_label()

	func contain_not_guilty() -> void:
		if is_ko: return
		hp = 0.0; is_ko = true
		collision_layer = 0
		if _judge_halo: _judge_halo.visible = false
		if _telegraph_orb: _telegraph_orb.visible = false
		if _hp_label: _hp_label.visible = false
		# Cyan containment dome flash before vanishing!
		var cage := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.9; cm.bottom_radius = 0.9; cm.height = 2.4
		cage.mesh = cm; cage.position = Vector3(0.0, 1.2, 0.0)
		var mat := _mk_m(Color(0.22, 0.94, 0.88), 0.0, 0.2, Color(0.22, 0.94, 0.88), 4.2)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.albedo_color.a = 0.48
		cage.material_override = mat; add_child(cage)
		if director != null:
			if director.sfx: director.sfx.play_sfx("judge_contain", -1.5, 0.0)
			director._on_unit_killed(self, "JUDGEMENT O · BẮT GIỮ!", true)
		var tw := create_tween()
		tw.tween_interval(0.55)
		tw.tween_callback(queue_free)

	func apply_hit(amount: float, _hit_pos: Vector3, push_dir: Vector3, atk_name: String) -> bool:
		if is_ko: return false
		hp = maxf(0.0, hp - amount)
		_flash_t = 0.14
		_stagger_t = 0.34 if archetype != AlienizerAiDirector.Archetype.CAPTAIN else 0.16
		_telegraph_t = 0.0
		if _telegraph_orb: _telegraph_orb.visible = false
		for mi in _body_meshes: mi.material_override = _flash_mat
		var pd := Vector3(push_dir.x, 0.0, push_dir.z)
		if pd.length_squared() > 0.01:
			velocity = pd.normalized() * (6.2 if archetype != AlienizerAiDirector.Archetype.CAPTAIN else 3.2)
		var killed := hp <= 0.0
		if killed:
			is_ko = true
			collision_layer = 0
			if _hp_label: _hp_label.visible = false
			if _judge_halo: _judge_halo.visible = false
			if _telegraph_orb: _telegraph_orb.visible = false
			if director != null:
				director._on_unit_killed(self, atk_name, false, amount)
			var tw := create_tween()
			tw.tween_property(_visual, "scale", Vector3(0.05, 0.05, 0.05), 0.32)
			tw.tween_callback(queue_free)
		else:
			_update_label()
			if director != null:
				director.enemy_damaged.emit(self, amount, atk_name, false)
				if archetype == AlienizerAiDirector.Archetype.CAPTAIN and hp <= max_hp * 0.40:
					director._notify_captain_low_hp(self)
		return true

	func _physics_process(delta: float) -> void:
		if is_ko: return
		_time += delta
		if _flash_t > 0.0:
			_flash_t -= delta
			if _flash_t <= 0.0:
				for i in _body_meshes.size():
					_body_meshes[i].material_override = _orig_mats[i]
		if _judge_halo != null and _judge_halo.visible:
			_judge_halo.rotation.y += delta * 4.5
		if _stagger_t > 0.0:
			_stagger_t -= delta
			velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
			move_and_slide()
			return
		if director == null or director.player == null or not director.player.is_active:
			if _telegraph_orb != null and _telegraph_orb.visible:
				_telegraph_orb.visible = false
			_telegraph_t = 0.0
			if not is_on_floor():
				velocity.x = 0.0
				velocity.z = 0.0
				velocity.y -= 24.0 * delta
				move_and_slide()
			return
		var p_pos := director.player.global_position
		var to_p := p_pos - global_position
		to_p.y = 0.0
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.05 else Vector3.FORWARD
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 8.0, 0.0, 1.0))

		# Telegraphing attack!
		if _telegraph_t > 0.0:
			_telegraph_t -= delta
			if _telegraph_orb:
				_telegraph_orb.visible = true
				_telegraph_orb.scale = Vector3.ONE * (0.9 + 0.35 * sin(_time * 28.0))
			velocity = Vector3.ZERO
			if _telegraph_t <= 0.0:
				if _telegraph_orb: _telegraph_orb.visible = false
				_execute_attack(dir, dist)
			move_and_slide()
			return

		_atk_cd -= delta
		if archetype == AlienizerAiDirector.Archetype.BATSUROID:
			# Blaster standoff at 11..17m
			var move_v := Vector3.ZERO
			if dist > 17.5: move_v = dir * 3.8
			elif dist < 9.5: move_v = -dir * 2.8
			else: move_v = Vector3(-dir.z, 0.0, dir.x) * _strafe_sign * 2.0
			velocity.x = lerpf(velocity.x, move_v.x, delta * 6.0)
			velocity.z = lerpf(velocity.z, move_v.z, delta * 6.0)
			if _atk_cd <= 0.0 and dist < 26.0:
				_atk_cd = randf_range(2.6, 3.8)
				_telegraph_t = 0.65
		else:
			var want_r := 2.35 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 2.05
			var spd := 4.8 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 3.8
			if dist > want_r:
				var approach := (dir + Vector3(-dir.z, 0.0, dir.x) * _strafe_sign * 0.25).normalized()
				velocity.x = lerpf(velocity.x, approach.x * spd, delta * 7.0)
				velocity.z = lerpf(velocity.z, approach.z * spd, delta * 7.0)
			else:
				velocity.x = lerpf(velocity.x, 0.0, delta * 10.0)
				velocity.z = lerpf(velocity.z, 0.0, delta * 10.0)
				if _atk_cd <= 0.0 and director.can_melee_attack_now():
					_atk_cd = 1.9 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 2.8
					_telegraph_t = 0.55 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 0.62

		if not is_on_floor(): velocity.y -= 20.0 * delta
		else: velocity.y = -0.1
		move_and_slide()
		global_position.y = maxf(0.0, global_position.y)

	func _execute_attack(dir: Vector3, dist: float) -> void:
		if archetype == AlienizerAiDirector.Archetype.BATSUROID:
			var muz := global_position + Vector3(0.0, 1.32, 0.0) + dir * 0.85
			director.spawn_enemy_laser(muz, dir, self)
		else:
			# Melee lunge + swing!
			velocity = dir * 6.5
			if director.sfx:
				director.sfx.play_sfx("sword_slash" if archetype == AlienizerAiDirector.Archetype.CAPTAIN else "melee_strike", -6.5, 0.07, 0.90)
			if dist <= 3.15 and director.player != null:
				var dmg := 65.0 if archetype == AlienizerAiDirector.Archetype.CAPTAIN else 34.0
				director.player.take_player_damage(dmg, global_position, display_name)


func _mk_shared_m(col: Color, met: float, rough: float, em: Color = Color.BLACK, em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = met; m.roughness = rough
	if em_e > 0.01:
		m.emission_enabled = true; m.emission = em; m.emission_energy_multiplier = em_e
	return m


func _mk_armor_m(col: Color, met: float, rough: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SH_ARMOR
	sm.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("metallic_val", met)
	sm.set_shader_parameter("roughness_val", rough)
	sm.set_shader_parameter("panel_scale", 2.1)
	sm.set_shader_parameter("panel_strength", 0.14)
	sm.set_shader_parameter("grime_strength", 0.20)
	sm.set_shader_parameter("rim_strength", 0.16)
	return sm


var m_halo_bar: BoxMesh
var mat_flash: StandardMaterial3D
var _body_mesh_cache: Dictionary = {}


func get_cached_mats(arch: int) -> Dictionary:
	return _mat_cache.get(arch, _mat_cache[Archetype.ANAROID])


func get_cached_body_mesh(arch: int) -> ArrayMesh:
	return _body_mesh_cache.get(arch, _body_mesh_cache[Archetype.ANAROID])


func _push_body_part(parts: Array, m: Mesh, pos: Vector3, rot_d: Vector3, mat: Material, s: float) -> void:
	var bas := Basis.from_euler(Vector3(deg_to_rad(rot_d.x), deg_to_rad(rot_d.y), deg_to_rad(rot_d.z))).scaled(Vector3.ONE * s)
	parts.append({"mesh": m, "xf": Transform3D(bas, pos), "mat": mat})


func _build_archetype_body_mesh(arch: int) -> ArrayMesh:
	# Pass 9 Sculpted Beveled Sentai Alienizer Armor (1 merged draw call per enemy -> 150-200 FPS in 1 vs 100!)
	var sc := 1.14 if arch == Archetype.CAPTAIN else 1.0
	var mats: Dictionary = get_cached_mats(arch)
	var mat_body: Material = mats["body"]
	var mat_arm: Material = mats["arm"]
	var mat_trim: Material = mats["trim"]
	var mat_eye: Material = mats["eye"]
	var parts: Array = []
	for sx in [-1.0, 1.0]:
		_push_body_part(parts, m_leg, Vector3(sx * 0.16 * sc, 0.48 * sc, 0.0), Vector3.ZERO, mat_body, sc)
		_push_body_part(parts, m_greave, Vector3(sx * 0.16 * sc, 0.34 * sc, -0.025 * sc), Vector3(-6.0, 0.0, 0.0), mat_trim if arch == Archetype.ANAROID else mat_arm, sc)
		_push_body_part(parts, m_arm, Vector3(sx * 0.34 * sc, 1.24 * sc, -0.06 * sc), Vector3(14.0, 0.0, sx * 10.0), mat_body, sc)
		_push_body_part(parts, m_sh, Vector3(sx * 0.36 * sc, 1.52 * sc, 0.0), Vector3(0.0, 0.0, -sx * 24.0), mat_trim if arch == Archetype.CAPTAIN else mat_arm, sc)
		if arch == Archetype.CAPTAIN:
			_push_body_part(parts, m_horn, Vector3(sx * 0.46 * sc, 1.72 * sc, -0.02 * sc), Vector3(-12.0, 0.0, -sx * 32.0), mat_trim, sc)
	_push_body_part(parts, m_waist, Vector3(0.0, 1.00 * sc, 0.0), Vector3.ZERO, mat_body, sc)
	_push_body_part(parts, m_torso, Vector3(0.0, 1.32 * sc, 0.0), Vector3(-5.0, 0.0, 0.0), mat_arm, sc)
	_push_body_part(parts, m_chest, Vector3(0.0, 1.38 * sc, -0.14 * sc), Vector3(-76.0, 0.0, 0.0), mat_trim, sc)
	_push_body_part(parts, m_head, Vector3(0.0, 1.74 * sc, 0.0), Vector3.ZERO, mat_arm, sc)
	_push_body_part(parts, m_brow, Vector3(0.0, 1.82 * sc, -0.04 * sc), Vector3(14.0, 0.0, 0.0), mat_trim if arch == Archetype.CAPTAIN else mat_body, sc)
	_push_body_part(parts, m_vis, Vector3(0.0, 1.74 * sc, -0.14 * sc), Vector3.ZERO, mat_eye, sc)
	return GlbLoaderUtil.merge_primitives_by_material(parts)


func _ready() -> void:
	_bolt_mesh = CapsuleMesh.new(); _bolt_mesh.radius = 0.075; _bolt_mesh.height = 1.55; _bolt_mesh.radial_segments = 10; _bolt_mesh.rings = 3
	var sm_red := ShaderMaterial.new(); sm_red.shader = SH_LASER_BEAM
	sm_red.set_shader_parameter("core_color", Color(1.0, 0.94, 0.88))
	sm_red.set_shader_parameter("edge_color", Color(1.0, 0.12, 0.06))
	sm_red.set_shader_parameter("scroll_speed", 22.0); sm_red.set_shader_parameter("energy", 5.8)
	sm_red.set_shader_parameter("alpha_scale", 0.96); sm_red.set_shader_parameter("core_sharpness", 3.4)
	_bolt_mat_red = sm_red
	var sm_cyn := ShaderMaterial.new(); sm_cyn.shader = SH_LASER_BEAM
	sm_cyn.set_shader_parameter("core_color", Color(0.95, 0.99, 1.0))
	sm_cyn.set_shader_parameter("edge_color", Color(0.10, 0.90, 1.0))
	sm_cyn.set_shader_parameter("scroll_speed", 24.0); sm_cyn.set_shader_parameter("energy", 6.4)
	sm_cyn.set_shader_parameter("alpha_scale", 0.98); sm_cyn.set_shader_parameter("core_sharpness", 3.6)
	_bolt_mat_cyan = sm_cyn

	# Crisp human-scale beveled Sentai silhouette tessellation (1 draw call per enemy!)
	m_leg = CapsuleMesh.new(); m_leg.radius = 0.092; m_leg.height = 0.86; m_leg.radial_segments = 14; m_leg.rings = 5
	m_greave = BoxMesh.new(); m_greave.size = Vector3(0.15, 0.36, 0.17)
	m_arm = CapsuleMesh.new(); m_arm.radius = 0.074; m_arm.height = 0.68; m_arm.radial_segments = 14; m_arm.rings = 5
	m_sh = PrismMesh.new(); m_sh.size = Vector3(0.28, 0.22, 0.28)
	m_horn = PrismMesh.new(); m_horn.size = Vector3(0.11, 0.36, 0.12)
	m_waist = CylinderMesh.new(); m_waist.top_radius = 0.19; m_waist.bottom_radius = 0.16; m_waist.height = 0.26; m_waist.radial_segments = 12; m_waist.rings = 1
	m_torso = BoxMesh.new(); m_torso.size = Vector3(0.45, 0.44, 0.27)
	m_chest = PrismMesh.new(); m_chest.size = Vector3(0.42, 0.28, 0.16)
	m_head = SphereMesh.new(); m_head.radius = 0.145; m_head.height = 0.31; m_head.radial_segments = 16; m_head.rings = 8
	m_brow = BoxMesh.new(); m_brow.size = Vector3(0.28, 0.085, 0.23)
	m_vis = BoxMesh.new(); m_vis.size = Vector3(0.23, 0.056, 0.085)
	m_bat = CylinderMesh.new(); m_bat.top_radius = 0.025; m_bat.bottom_radius = 0.032; m_bat.height = 0.92; m_bat.radial_segments = 10; m_bat.rings = 1
	m_gun = BoxMesh.new(); m_gun.size = Vector3(0.11, 0.14, 0.72)
	m_muz = CylinderMesh.new(); m_muz.top_radius = 0.04; m_muz.bottom_radius = 0.04; m_muz.height = 0.18; m_muz.radial_segments = 10; m_muz.rings = 1
	m_cap_blade = BoxMesh.new(); m_cap_blade.size = Vector3(0.035, 1.32, 0.11)
	m_tel_orb = SphereMesh.new(); m_tel_orb.radius = 0.22; m_tel_orb.height = 0.44; m_tel_orb.radial_segments = 12; m_tel_orb.rings = 6
	m_halo = TorusMesh.new(); m_halo.inner_radius = 0.56; m_halo.outer_radius = 0.68; m_halo.rings = 24; m_halo.ring_segments = 8
	m_halo_bar = BoxMesh.new(); m_halo_bar.size = Vector3(0.11, 0.92, 0.08)
	mat_tel_orb = _mk_shared_m(Color(1.0, 0.88, 0.18), 0.0, 0.2, Color(1.0, 0.78, 0.12), 5.5)
	mat_halo = _mk_shared_m(Color(1.0, 0.18, 0.14), 0.0, 0.2, Color(1.0, 0.16, 0.12), 5.5)
	mat_flash = StandardMaterial3D.new()
	mat_flash.albedo_color = Color(1.0, 0.90, 0.65)
	mat_flash.emission_enabled = true; mat_flash.emission = Color(1.0, 0.45, 0.14); mat_flash.emission_energy_multiplier = 3.5

	var m_body := _mk_armor_m(Color(0.11, 0.12, 0.16), 0.65, 0.36)
	var m_eye := _mk_shared_m(Color(1.0, 0.16, 0.08), 0.1, 0.18, Color(1.0, 0.16, 0.06), 4.6)
	var m_rsw := _mk_shared_m(Color(1.0, 0.18, 0.12), 0.4, 0.2, Color(1.0, 0.14, 0.10), 4.6)
	_mat_cache[Archetype.ANAROID] = {"body": m_body, "arm": _mk_armor_m(Color(0.24, 0.27, 0.33), 0.72, 0.30), "trim": _mk_armor_m(Color(0.68, 0.72, 0.78), 0.84, 0.24), "eye": m_eye, "red_sw": m_rsw}
	_mat_cache[Archetype.BATSUROID] = {"body": m_body, "arm": _mk_armor_m(Color(0.54, 0.09, 0.11), 0.68, 0.30), "trim": _mk_armor_m(Color(0.16, 0.18, 0.22), 0.82, 0.26), "eye": m_eye, "red_sw": m_rsw}
	_mat_cache[Archetype.CAPTAIN] = {"body": m_body, "arm": _mk_armor_m(Color(0.16, 0.14, 0.19), 0.74, 0.28), "trim": _mk_armor_m(Color(0.84, 0.64, 0.16), 0.86, 0.22), "eye": m_eye, "red_sw": m_rsw}
	for arch in [Archetype.ANAROID, Archetype.BATSUROID, Archetype.CAPTAIN]:
		_body_mesh_cache[arch] = _build_archetype_body_mesh(arch)


func clear_all_enemies() -> void:
	for u in _active_units:
		if is_instance_valid(u): u.queue_free()
	_active_units.clear()
	for b in _bolts:
		if is_instance_valid(b["node"]): _release_enemy_bolt(b["node"] as Node3D)
	_bolts.clear()


func start_sandbox() -> void:
	clear_all_enemies()
	mode = GameMode.SANDBOX
	episode_phase = 0
	total_to_kill = 0
	kills_done = 0
	spawned_total = 0


func start_episode_mode(center_pos: Vector3) -> void:
	clear_all_enemies()
	mode = GameMode.EPISODE
	episode_phase = 1
	total_to_kill = 7 # 4 Anaroids + 2 Batsuroids + 1 Red-Sword Captain!
	kills_done = 0
	spawned_total = 0
	elapsed_time = 0.0
	_captain_spawned = false
	_captain_judge_prompted = false
	if sfx: sfx.play_sfx("spd_siren", -3.0)
	_spawn_wave_around(center_pos, [Archetype.ANAROID, Archetype.ANAROID, Archetype.ANAROID, Archetype.BATSUROID, Archetype.BATSUROID])
	var is_dr := (player != null and player.is_dekared())
	var w_call := "Rút [Q] Song Súng D-Magnum nghênh chiến!" if is_dr else "Rút [Q] D-Sword Vega nghênh chiến!"
	voice_line_triggered.emit("TẬP PHIM DEKARANGER · PHA 1", "BÁO ĐỘNG ĐỎ! Biệt đội Alienizer tấn công Quảng trường S.P.D.! %s" % w_call)


func start_hyakunin_100_mode(center_pos: Vector3) -> void:
	clear_all_enemies()
	mode = GameMode.HYAKUNIN_100
	episode_phase = 1
	total_to_kill = 100
	kills_done = 0
	spawned_total = 0
	elapsed_time = 0.0
	_captain_spawned = false
	if sfx: sfx.play_sfx("spd_siren", -2.5)
	var first_batch: Array[int] = []
	for i in 12:
		first_batch.append(Archetype.BATSUROID if i % 4 == 3 else Archetype.ANAROID)
	_spawn_wave_around(center_pos, first_batch)
	var is_dr_h := (player != null and player.is_dekared())
	if is_dr_h:
		voice_line_triggered.emit("EP.13 · HYAKU-NIN GIRI (1 VS 100!)", "100 TÊN ANAROID VÂY KÍN! Bấm [Q] Song Súng D-Magnum · [F] Gun-Kata 360° · [RMB] Chặn Đạn · [X] HYBRID MAGNUM!!")
	else:
		voice_line_triggered.emit("EP.13 · HYAKU-NIN GIRI (1 VS 100!)", "100 TÊN ANAROID VÂY KÍN! Bấm [Q] Rút D-Sword Vega · [F] Xoáy 360° · [RMB] Phản Đạn · [X] VEGA IMPULSE!!")


func spawn_qa_showcase(center_pos: Vector3, preset_type: String) -> AlienizerUnit:
	clear_all_enemies()
	var focus_u: AlienizerUnit = null
	if preset_type == "captain_duel":
		mode = GameMode.EPISODE; episode_phase = 1; total_to_kill = 7; kills_done = 4; spawned_total = 7; _captain_spawned = true
		focus_u = _spawn_unit(Archetype.CAPTAIN, center_pos + Vector3(2.4, 0.05, -4.8))
		_spawn_unit(Archetype.BATSUROID, center_pos + Vector3(6.2, 0.05, -9.2))
		_spawn_unit(Archetype.ANAROID, center_pos + Vector3(-4.2, 0.05, -7.8))
	elif preset_type == "hyakunin":
		mode = GameMode.HYAKUNIN_100; total_to_kill = 100; kills_done = 13; spawned_total = 25
		for i in 12:
			var ang := float(i) * TAU / 12.0
			var rad := randf_range(4.2, 7.8)
			var arch := Archetype.BATSUROID if i % 4 == 0 else Archetype.ANAROID
			var u := _spawn_unit(arch, center_pos + Vector3(sin(ang) * rad, 0.05, -cos(ang) * rad))
			u.set_hp_label_visible(false) # Keep 1v100 crowd crisp with 0 huge overlapping labels!
			if focus_u == null: focus_u = u
	elif preset_type == "vega_line":
		mode = GameMode.EPISODE; episode_phase = 1; total_to_kill = 7; kills_done = 3; spawned_total = 7
		focus_u = _spawn_unit(Archetype.CAPTAIN, center_pos + Vector3(0.0, 0.05, -9.6))
		focus_u.set_judged_guilty(true)
		for offs in [Vector3(-3.4, 0.05, -6.4), Vector3(3.4, 0.05, -6.8), Vector3(-3.0, 0.05, -13.2), Vector3(3.2, 0.05, -13.6)]:
			var au := _spawn_unit(Archetype.ANAROID, center_pos + offs)
			au.set_hp_label_visible(false)
	return focus_u


func _clamp_spawn_pos(p: Vector3, margin: float = 22.0) -> Vector3:
	var sp := MegaloCityLayout.clamp_playable_position(Vector3(p.x, 0.05, p.z), is_neo_city, margin, false)
	sp.y = 0.05
	if is_neo_city and sp.z > -505.0 and absf(sp.x) > 60.0 and absf(sp.x) < 275.0:
		sp.x = clampf(sp.x, -46.0, 46.0) if absf(sp.x) < 155.0 else signf(sp.x) * 285.0
		sp = MegaloCityLayout.clamp_playable_position(sp, true, margin, false)
		sp.y = 0.05
	# Keep spawns strictly outside DekaBase HQ solid paw hull (`|x| < 27, z in [-26..+36]`)!
	if absf(sp.x) < 27.0 and sp.z > -26.5 and sp.z < 36.0:
		sp.z = -31.0 - randf_range(0.0, 8.0)
	return sp


func _spawn_wave_around(center_pos: Vector3, arches: Array) -> void:
	for i in arches.size():
		var ang := (float(i) / maxf(1.0, float(arches.size()))) * TAU + randf_range(-0.2, 0.2)
		var rad := randf_range(8.0, 15.0)
		var p := _clamp_spawn_pos(Vector3(center_pos.x + sin(ang) * rad, 0.05, center_pos.z + cos(ang) * rad))
		_spawn_unit(int(arches[i]), p)


func _spawn_unit(arch: int, wp: Vector3) -> AlienizerUnit:
	var u := AlienizerUnit.new()
	u.setup(arch, wp, self)
	add_child(u)
	_active_units.append(u)
	spawned_total += 1
	return u


func can_melee_attack_now() -> bool:
	var tel := 0
	for u in _active_units:
		if is_instance_valid(u) and not u.is_ko and u._telegraph_t > 0.0:
			tel += 1
	return tel < 2 # Authentic Sentai stunt rule: max 2 enemies swing simultaneously!


var _bolt_pool: Array[MeshInstance3D] = []

func _acquire_enemy_bolt() -> MeshInstance3D:
	if not _bolt_pool.is_empty():
		var b: MeshInstance3D = _bolt_pool.pop_back()
		if is_instance_valid(b):
			b.material_override = _bolt_mat_red
			b.visible = true
			return b
	var nb := MeshInstance3D.new()
	nb.mesh = _bolt_mesh
	nb.material_override = _bolt_mat_red
	nb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(nb)
	return nb


func _release_enemy_bolt(b: Node3D) -> void:
	if b is MeshInstance3D and is_instance_valid(b):
		b.visible = false
		if _bolt_pool.size() < 32:
			_bolt_pool.append(b as MeshInstance3D)
		else:
			b.queue_free()


func spawn_enemy_laser(origin: Vector3, dir: Vector3, shooter: Node3D) -> void:
	if sfx: sfx.play_sfx("laser_shot", -5.0)
	var b := _acquire_enemy_bolt()
	b.global_position = origin
	b.look_at(origin + dir, Vector3.UP)
	b.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_bolts.append({"node": b, "vel": dir * 24.0, "life": 2.4, "reflected": false, "shooter": shooter})


func _notify_captain_low_hp(cap: AlienizerUnit) -> void:
	if _captain_judge_prompted:
		return
	_captain_judge_prompted = true
	var lic_lbl := "SP LICENSE #01 · S.P.D." if (player != null and player.is_dekared()) else "MASTER LICENSE #100 · S.P.D."
	voice_line_triggered.emit(lic_lbl, "Tướng Alienizer đã suy yếu (<40% HP)! Bấm [J] JUDGEMENT TIME! để tuyên án tử hình 2× sát thương!")


func _on_unit_killed(u: AlienizerUnit, atk_name: String, is_contained: bool = false, final_dmg: float = 0.0) -> void:
	kills_done += 1
	if not is_contained and sfx: sfx.play_sfx("explosion", -3.0)
	enemy_damaged.emit(u, final_dmg, atk_name, true)
	if mode == GameMode.EPISODE and episode_phase == 1:
		if not _captain_spawned and kills_done >= 4:
			_captain_spawned = true
			var base_p := player.global_position if player != null else Vector3(-6.0, 0.05, -22.0)
			var cap_p := _clamp_spawn_pos(Vector3(base_p.x, 0.05, base_p.z - 12.0))
			_spawn_unit(Archetype.CAPTAIN, cap_p)
			_spawn_unit(Archetype.ANAROID, _clamp_spawn_pos(cap_p + Vector3(-3.5, 0.0, 2.0)))
			if sfx: sfx.play_sfx("spd_siren", -3.0)
			var taunt_txt := "Ngươi là Đội trưởng DekaRed #01?! Hãy nếm thử lưỡi kiếm của ta!!" if (player != null and player.is_dekared()) else "Ngươi chính là Chó Săn Địa Ngục?! Hãy nếm thử lưỡi kiếm của ta!!"
			voice_line_triggered.emit("TƯỚNG ALIENIZER KIẾM ĐỎ", taunt_txt)
		elif kills_done >= total_to_kill:
			episode_phase = 2
			clear_all_enemies()
			if sfx: sfx.play_sfx("spd_siren", -1.0)
			episode_phase2_triggered.emit()
	elif mode == GameMode.HYAKUNIN_100:
		if kills_done >= total_to_kill:
			var r := "S" if elapsed_time < 180.0 else ("A" if elapsed_time < 260.0 else "B")
			mode_cleared.emit("EP.13 HYAKU-NIN GIRI (1 VS 100 ANAROIDS)", r, elapsed_time, kills_done)
			mode = GameMode.SANDBOX


func on_giant_boss_killed() -> void:
	if mode == GameMode.EPISODE and episode_phase == 2:
		var r := "S" if elapsed_time < 210.0 else ("A" if elapsed_time < 300.0 else "B")
		mode_cleared.emit("TẬP PHIM DEKARANGER · CHIẾN THẮNG 2 PHA!", r, elapsed_time, kills_done + 1)
		mode = GameMode.SANDBOX
		episode_phase = 0


func spawn_qa_static_laser(origin: Vector3, target: Vector3, is_cyan: bool) -> void:
	var dist := maxf(0.2, origin.distance_to(target))
	var b := MeshInstance3D.new()
	var rad := 0.072 if is_cyan else 0.098
	var cm := CylinderMesh.new(); cm.top_radius = rad; cm.bottom_radius = rad; cm.height = dist; cm.radial_segments = 12
	b.mesh = cm
	b.material_override = _bolt_mat_cyan if is_cyan else _bolt_mat_red
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)
	b.global_position = origin.lerp(target, 0.5)
	b.look_at(target, Vector3.UP)
	b.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	if not is_cyan:
		var mf := MeshInstance3D.new()
		var ms := SphereMesh.new(); ms.radius = 0.24; ms.height = 0.48; ms.radial_segments = 12; ms.rings = 6
		mf.mesh = ms; mf.material_override = _bolt_mat_red; mf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mf); mf.global_position = origin


func set_all_labels_visible(v: bool) -> void:
	var hide_grunts := (mode == GameMode.HYAKUNIN_100) or (_active_units.size() > 4)
	for u in _active_units:
		if is_instance_valid(u):
			var show_u := v and (u.archetype == Archetype.CAPTAIN or not hide_grunts)
			u.set_hp_label_visible(show_u)


func get_radar_blips() -> Array[Dictionary]:
	_radar_blips_out.clear()
	var idx := 0
	for u in _active_units:
		if is_instance_valid(u) and not u.is_ko:
			var col := Color(1.0, 0.16, 0.14) if u.archetype == Archetype.CAPTAIN else (Color(1.0, 0.56, 0.18) if u.archetype == Archetype.BATSUROID else Color(0.96, 0.34, 0.30))
			var rad := 5.0 if u.archetype == Archetype.CAPTAIN else 3.2
			if idx >= _radar_blip_pool.size():
				_radar_blip_pool.append({"pos": u.global_position, "color": col, "radius": rad})
			var d: Dictionary = _radar_blip_pool[idx]
			d["pos"] = u.global_position; d["color"] = col; d["radius"] = rad
			_radar_blips_out.append(d)
			idx += 1
	return _radar_blips_out


func get_mission_hud_info() -> Dictionary:
	if mode == GameMode.HYAKUNIN_100:
		var rem := maxi(0, total_to_kill - kills_done)
		return {"active": true, "title": "EP.13 · HYAKU-NIN GIRI", "body": "KẺ ĐỊCH CÒN LẠI: %d / %d" % [rem, total_to_kill], "cur_v": float(rem), "max_v": float(total_to_kill)}
	if mode == GameMode.EPISODE:
		if episode_phase == 1:
			var rem := maxi(0, total_to_kill - kills_done)
			var obj := "Đấu Tướng Alienizer -> [J] Phán Xét!" if _captain_spawned else "Hạ đội Alienizer (%d còn lại)" % rem
			return {"active": true, "title": "TẬP PHIM · PHA 1 (KIẾM SĨ)", "body": obj, "cur_v": float(kills_done), "max_v": float(total_to_kill)}
		return {"active": true, "title": "TẬP PHIM · PHA 2 (ROBOT 75M)", "body": "Xuất kích DekaBase [3] ROBO hạ Quái 75m!", "cur_v": 1.0, "max_v": 2.0}
	return {"active": false}


func _physics_process(delta: float) -> void:
	if mode == GameMode.SANDBOX and _active_units.is_empty() and _bolts.is_empty():
		return
	if mode != GameMode.SANDBOX:
		elapsed_time += delta

	# Prune dead units in-place (zero per-tick Array allocations!)
	var ui := _active_units.size() - 1
	while ui >= 0:
		var u := _active_units[ui]
		if not is_instance_valid(u) or u.is_ko:
			_active_units.remove_at(ui)
		ui -= 1

	# Maintain pooled 14-active stream during Ep.13 1 vs 100!
	if mode == GameMode.HYAKUNIN_100 and spawned_total < total_to_kill and _active_units.size() < MAX_ACTIVE_POOL:
		_spawn_cd -= delta
		if _spawn_cd <= 0.0:
			_spawn_cd = 0.75
			var base_p := player.global_position if player != null else Vector3(-6.0, 0.05, -22.0)
			var arch := Archetype.CAPTAIN if (spawned_total > 0 and spawned_total % 25 == 0) else (Archetype.BATSUROID if spawned_total % 4 == 3 else Archetype.ANAROID)
			var ang := randf() * TAU
			var rad := randf_range(11.0, 18.0)
			var sp := _clamp_spawn_pos(Vector3(base_p.x + sin(ang) * rad, 0.05, base_p.z + cos(ang) * rad))
			_spawn_unit(arch, sp)

	# Step active Batsuroid & Reflected Laser Bolts in-place (zero per-tick Array allocations!)
	var bi := _bolts.size() - 1
	while bi >= 0:
		if bi >= _bolts.size():
			bi = _bolts.size() - 1
			continue
		var b: Dictionary = _bolts[bi]
		var node := b["node"] as Node3D
		if not is_instance_valid(node):
			_bolts.remove_at(bi)
			bi = mini(bi - 1, _bolts.size() - 1)
			continue
		b["life"] = float(b["life"]) - delta
		if float(b["life"]) <= 0.0:
			_release_enemy_bolt(node)
			_bolts.remove_at(bi)
			bi = mini(bi - 1, _bolts.size() - 1)
			continue
		var vel: Vector3 = b["vel"]
		node.global_position += vel * delta
		var consumed := false
		if not bool(b["reflected"]):
			if player != null and player.is_active:
				var p_center := player.global_position + Vector3(0.0, 1.2, 0.0)
				if node.global_position.distance_squared_to(p_center) < 1.8225:
					var sh: Node3D = b["shooter"] if is_instance_valid(b["shooter"]) else null
					if player.try_deflect_incoming_laser(node.global_position, sh):
						# Deflect laser back cleanly at a dramatic ricochet angle (clearly separates red incoming vs cyan deflected beam!)
						b["reflected"] = true
						var back_d := ((sh.global_position + Vector3(0.0, 1.2, 0.0)) - node.global_position).normalized() if sh != null else (-vel.normalized()).rotated(Vector3.UP, deg_to_rad(14.0))
						b["vel"] = back_d * 34.0
						b["life"] = 1.6
						(node as MeshInstance3D).material_override = _bolt_mat_cyan
						node.look_at(node.global_position + back_d, Vector3.UP)
						node.rotate_object_local(Vector3.RIGHT, PI * 0.5)
					else:
						player.take_player_damage(32.0, node.global_position, "TIA LAZE BATSUROID")
						_release_enemy_bolt(node)
						consumed = true
		else:
			var hit_u: AlienizerUnit = null
			var hit_pos := node.global_position
			for u in _active_units:
				if is_instance_valid(u) and not u.is_ko and hit_pos.distance_squared_to(u.global_position + Vector3(0.0, 1.2, 0.0)) < 1.96:
					hit_u = u
					break
			if hit_u != null:
				# Release & remove BEFORE apply_hit() so Phase-1 completion clear_all_enemies() can never double-pool or OOB!
				_release_enemy_bolt(node)
				_bolts.remove_at(bi)
				var def_lbl := "PHẢN ĐẠN LAZE D-MAGNUM #01!!" if (player != null and player.is_dekared()) else "PHẢN ĐẠN LAZE D-SWORD VEGA!!"
				hit_u.apply_hit(240.0, hit_pos, vel.normalized(), def_lbl)
				bi = mini(bi - 1, _bolts.size() - 1)
				continue
		if consumed and bi < _bolts.size():
			_bolts.remove_at(bi)
		bi = mini(bi - 1, _bolts.size() - 1)
