class_name TrainingDummy
extends CharacterBody3D
## Interactive Alienizer Training Target (1.95m Anaroid Combat Dummy for DekaMaster & 82m Rigged Great Dragon God Daijinryuu Kaiju Boss for DekaBase Mecha).

signal damaged(dummy: TrainingDummy, amount: float, hit_pos: Vector3, attack_name: String, killed: bool)
signal boss_attack_warning(active: bool, time_left: float)
signal boss_fired_plasma(damage: float, origin: Vector3)
signal boss_stomp_quake(origin: Vector3, intensity: float)

enum Preset { ALIENIZER_TROOPER, GIANT_MECHANOID }
enum BossState { IDLE, ROAR_INTRO, WALK_STOMP, FIRE_BREATH, FIREBALL_SPIT, CLAW_SLASH, HIT_STAGGER, KO_COLLAPSE }

const GLB_DRAGON_BOSS := "res://assets/models/boss_daijinryuu.glb"
const SH_ARMOR        := preload("res://shaders/anubicium_armor.gdshader")
const SH_DRAGON_FIRE  := preload("res://shaders/tokusatsu_dragon_fire.gdshader")
const SH_DUST_CLOUD   := preload("res://shaders/tokusatsu_dust_cloud.gdshader")
const SH_SPARK        := preload("res://shaders/tokusatsu_spark.gdshader")
const SH_SCUFF        := preload("res://shaders/tokusatsu_asphalt_scuff.gdshader")

var preset: int = Preset.ALIENIZER_TROOPER
var display_name := "ALIENIZER ANAROID"
var max_hp := 300.0
var hp := 300.0
var spawn_pos := Vector3.ZERO
var is_ko := false
var judged_guilty := false
var entity_enabled := true
var combat_ai_enabled := false
var is_neo_city: bool = false
var target_mecha: Node3D = null

var _ai_attack_cd := 4.5
var _ai_charge_timer := 0.0
var _ai_laser_sight: MeshInstance3D
var _ai_laser_mat: StandardMaterial3D
var _respawn_timer := 0.0
var _flash_timer := 0.0
var _stagger_angle := 0.0
var _time := 0.0
var _last_popup_ms := -9999
var _popup_slot := 0

var _visual_root: Node3D
var _hp_label: Label3D
var _hp_bar_root: Node3D
var _hp_bar_fill: MeshInstance3D
var _hp_bar_mat: StandardMaterial3D
var _hp_bar_w := 1.0
var _body_meshes: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D
var _orig_mats: Array[Material] = []
var _judge_halo: Node3D = null

# === 82M RIGGED DAIJINRYUU DRAGON BOSS RIG, AI & 5-LAYER VOLUMETRIC FIRE BREATH ===
var _dragon_loaded := false
var _dragon_model: Node3D
var _dragon_skel: Skeleton3D
var _dragon_anim: AnimationPlayer
var _b_muzzle := -1
var _b_head := -1
var _b_foot_l := -1
var _b_foot_r := -1
var _muzzle_local_fwd := Vector3(0.0, 1.0, 0.0)
var _cur_anim_key := ""
var _qa_pose_locked := false

var boss_state: int = BossState.IDLE
var _state_timer := 0.0
var _state_dur := 0.0
var _fire_hit_stage := 0
var _fireball_launched := false
var _claw_hit_done := false
var _roar_intro_done := false
var _stagger_cd := 0.0
var _walk_phase_prev := 0.0
var _attack_cycle_idx := 0
# --- Smart utility-AI brain (boss vs Robo/Mecha) ---
var _recent_atks: Array[int] = []
var _combo_queue: Array[int] = []
var _feint_active := false
var _telegraph_delay := 0.0
var _walk_mode := 0 # 0 approach, 1 strafe, 2 back off
var _strafe_sign := 1.0
var _last_dmg_time := -99.0
var _tgt_atk_prev := false
var _punish_window := 0.0
var _enrage_roared := false
var _tgt_switch_t := 0.0

# Volumetric 3D Fire Breath & Pooled Pyro/Dust/Spark Nodes
var _fire_root: Node3D
var _fire_core_mi: MeshInstance3D
var _fire_outer_mi: MeshInstance3D
var _fire_core_mat: ShaderMaterial
var _fire_outer_mat: ShaderMaterial
var _fire_throat_mi: MeshInstance3D
var _fire_throat_mat: ShaderMaterial
var _fire_jaw_light: OmniLight3D
var _fire_impact_light: OmniLight3D
var _fire_active_amt := 0.0
var _fire_beam_len := 130.0
var _fire_puff_cd := 0.0

var _vfx_mesh_puff: SphereMesh
var _vfx_mesh_spark: CylinderMesh
var _vfx_mesh_scuff: QuadMesh
var _vfx_mat_pyro: ShaderMaterial
var _vfx_mat_dust: ShaderMaterial
var _vfx_mat_spark: ShaderMaterial
var _vfx_mat_scuff: ShaderMaterial
var _mm_pyro: MultiMeshInstance3D
var _mm_dust: MultiMeshInstance3D
var _mm_sparks: MultiMeshInstance3D
var _vfx_pyro_list: Array[Dictionary] = []
var _vfx_dust_list: Array[Dictionary] = []
var _vfx_sparks: Array[Dictionary] = []
var _vfx_scuffs: Array[Dictionary] = []
var _scuff_pool: Array[MeshInstance3D] = []
var _scuff_pool_idx := 0
var _dragon_anim_cache: Dictionary = {}
var _giant_knockback_vel := Vector3.ZERO
var _giant_shove_dust_cd := 0.0
var _trample_vy := 0.0


func configure(p_preset: int, p_pos: Vector3, p_name: String = "") -> void:
	preset = p_preset
	spawn_pos = p_pos
	position = p_pos
	if preset == Preset.ALIENIZER_TROOPER:
		max_hp = 300.0
		display_name = p_name if p_name != "" else "MỤC TIÊU ALIENIZER"
	else:
		max_hp = 5000.0
		display_name = p_name if p_name != "" else "ĐẠI THẦN LONG DAIJINRYUU (82M)"
	hp = max_hp


func _ready() -> void:
	add_to_group("training_dummies")
	collision_layer = 4
	collision_mask = 1
	if preset == Preset.GIANT_MECHANOID:
		safe_margin = 0.08
		max_slides = 6
		wall_min_slide_angle = deg_to_rad(10.0)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.albedo_color = Color(0.85, 0.42, 0.16)
	_flash_mat.emission_enabled = true
	_flash_mat.emission = Color(1.0, 0.38, 0.08)
	_flash_mat.emission_energy_multiplier = 1.6

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	if preset == Preset.ALIENIZER_TROOPER:
		_build_trooper_dummy()
	else:
		_build_giant_dragon_boss()

	_update_hp_label()


func _part_spec(mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material) -> Dictionary:
	var bas := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	return {"mesh": mesh, "xf": Transform3D(bas, pos), "mat": mat}


func _attach_merged_body(merged: ArrayMesh, vis_end: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = merged
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if vis_end > 1.0:
		mi.visibility_range_end = vis_end
	_visual_root.add_child(mi)
	_body_meshes.append(mi)
	_orig_mats.append(null)


func _mk_mat(col: Color, met: float, rough: float, em_col: Color = Color.BLACK, em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = met
	m.roughness = rough
	if em_e > 0.01:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_e
	return m


func _mk_armor_mat(col: Color, met: float, rough: float, p_scale: float = 0.22, p_str: float = 0.14) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SH_ARMOR
	sm.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("metallic_val", met)
	sm.set_shader_parameter("roughness_val", rough)
	sm.set_shader_parameter("panel_scale", p_scale)
	sm.set_shader_parameter("panel_strength", p_str)
	sm.set_shader_parameter("grime_strength", 0.20)
	sm.set_shader_parameter("rim_strength", 0.16)
	return sm


func _build_trooper_dummy() -> void:
	var col_shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.44
	cap.height = 1.95
	col_shape.shape = cap
	col_shape.position = Vector3(0.0, 0.98, 0.0)
	add_child(col_shape)

	# Build 1 single 4-surface ArrayMesh for this Trooper Dummy (0 extra draw calls!)
	var m_dark := _mk_armor_mat(Color(0.11, 0.12, 0.16), 0.72, 0.36, 2.1, 0.14)
	var m_crim := _mk_armor_mat(Color(0.56, 0.09, 0.12), 0.52, 0.30, 2.2, 0.12)
	var m_silv := _mk_armor_mat(Color(0.66, 0.70, 0.76), 0.84, 0.26, 2.4, 0.10)
	var m_eye := _mk_mat(Color(1.0, 0.16, 0.08), 0.1, 0.18, Color(1.0, 0.14, 0.06), 4.6)
	var parts: Array = []
	var base := CylinderMesh.new(); base.top_radius = 0.42; base.bottom_radius = 0.48; base.height = 0.10; base.radial_segments = 20; base.rings = 1
	parts.append(_part_spec(base, Vector3(0.0, 0.05, 0.0), Vector3.ZERO, m_silv))
	var leg := CapsuleMesh.new(); leg.radius = 0.092; leg.height = 0.86; leg.radial_segments = 16; leg.rings = 6
	var greave := BoxMesh.new(); greave.size = Vector3(0.15, 0.38, 0.17)
	var arm := CapsuleMesh.new(); arm.radius = 0.072; arm.height = 0.68; arm.radial_segments = 16; arm.rings = 6
	var pauldron := PrismMesh.new(); pauldron.size = Vector3(0.26, 0.22, 0.28)
	for sx in [-1.0, 1.0]:
		parts.append(_part_spec(leg, Vector3(sx * 0.16, 0.50, 0.0), Vector3.ZERO, m_dark))
		parts.append(_part_spec(greave, Vector3(sx * 0.16, 0.34, -0.02), Vector3(-6.0, 0.0, 0.0), m_silv))
		parts.append(_part_spec(arm, Vector3(sx * 0.36, 1.24, -0.06), Vector3(14.0, 0.0, sx * 12.0), m_dark))
		parts.append(_part_spec(pauldron, Vector3(sx * 0.36, 1.54, 0.0), Vector3(0.0, 0.0, -sx * 24.0), m_crim))
	var waist := CylinderMesh.new(); waist.top_radius = 0.20; waist.bottom_radius = 0.17; waist.height = 0.28; waist.radial_segments = 12; waist.rings = 1
	parts.append(_part_spec(waist, Vector3(0.0, 1.04, 0.0), Vector3.ZERO, m_dark))
	var torso := BoxMesh.new(); torso.size = Vector3(0.46, 0.44, 0.28)
	parts.append(_part_spec(torso, Vector3(0.0, 1.34, 0.0), Vector3(-5.0, 0.0, 0.0), m_dark))
	var chest := BoxMesh.new(); chest.size = Vector3(0.44, 0.26, 0.32)
	parts.append(_part_spec(chest, Vector3(0.0, 1.40, -0.03), Vector3(-10.0, 0.0, 0.0), m_crim))
	var core := CylinderMesh.new(); core.top_radius = 0.068; core.bottom_radius = 0.082; core.height = 0.06; core.radial_segments = 16; core.rings = 1
	parts.append(_part_spec(core, Vector3(0.0, 1.40, -0.18), Vector3(90.0, 0.0, 0.0), m_eye))
	var head := SphereMesh.new(); head.radius = 0.145; head.height = 0.30; head.radial_segments = 16; head.rings = 8
	parts.append(_part_spec(head, Vector3(0.0, 1.74, 0.0), Vector3.ZERO, m_silv))
	var brow := BoxMesh.new(); brow.size = Vector3(0.28, 0.09, 0.24)
	parts.append(_part_spec(brow, Vector3(0.0, 1.82, -0.04), Vector3(12.0, 0.0, 0.0), m_dark))
	var visor := BoxMesh.new(); visor.size = Vector3(0.23, 0.052, 0.08)
	parts.append(_part_spec(visor, Vector3(0.0, 1.75, -0.13), Vector3.ZERO, m_eye))
	_attach_merged_body(GlbLoaderUtil.merge_primitives_by_material(parts), 135.0)
	_build_billboard_hp_bar(Vector3(0.0, 2.22, 0.0), 1.05, 0.11, 32, 0.0034, Color(0.92, 0.97, 1.0))


func _build_giant_dragon_boss() -> void:
	## Load 82m Rigged Great Dragon God Daijinryuu (Serpentera) Kaiju Boss with 8 Baked-IK Animations & 5-Layer Volumetric Fire Breath!
	var col_shape := CollisionShape3D.new()
	var box_col := BoxShape3D.new()
	box_col.size = Vector3(36.0, 82.0, 44.0)
	col_shape.shape = box_col
	col_shape.position = Vector3(0.0, 41.0, 0.0)
	add_child(col_shape)

	# Face +Z (toward DekaBase HQ/Robo down Megalo Central Boulevard) since Daijinryuu GLB faces -Z natively!
	rotation.y = PI

	_dragon_model = GlbLoaderUtil.load_glb_scene(GLB_DRAGON_BOSS, true)
	if _dragon_model != null:
		_dragon_model.name = "DaijinryuuRig"
		_visual_root.add_child(_dragon_model)
		# Populate _body_meshes + _orig_mats so >150m behind-camera shadow frustum guard genuinely culls 65K-tri dragon shadows!
		_body_meshes = GlbLoaderUtil.find_all_meshes(_dragon_model)
		_orig_mats.clear()
		for bmi in _body_meshes:
			_orig_mats.append(bmi.material_override)
		_dragon_loaded = true
		_dragon_skel = GlbLoaderUtil.find_skeleton(_dragon_model)
		_dragon_anim = GlbLoaderUtil.find_animation_player(_dragon_model)
		if _dragon_skel != null:
			_b_muzzle = _dragon_skel.find_bone("Bone_Muzzle_Fire")
			_b_head   = _dragon_skel.find_bone("Head")
			_b_foot_l = _dragon_skel.find_bone("Foot.L")
			_b_foot_r = _dragon_skel.find_bone("Foot.R")
			# Auto-calibrate exact rest forward axis of Bone_Muzzle_Fire in skeleton space (local -Z forward of dragon!)
			if _b_muzzle >= 0:
				var rest_b := _dragon_skel.get_bone_global_rest(_b_muzzle).basis
				var best_axis := Vector3(0.0, 1.0, 0.0)
				var best_dot := -2.0
				var cands: Array[Vector3] = [Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)]
				for cand: Vector3 in cands:
					var wv: Vector3 = (rest_b * cand).normalized()
					var d: float = wv.dot(Vector3(0.0, 0.0, -1.0))
					if d > best_dot:
						best_dot = d
						best_axis = cand
				_muzzle_local_fwd = best_axis
		if _dragon_anim != null:
			for loop_clip in ["AN_Dragon_Idle_Breath", "AN_Dragon_Walk_Stomp"]:
				var an := GlbLoaderUtil.resolve_anim_name(_dragon_anim, loop_clip)
				if an != &"":
					GlbLoaderUtil.set_anim_loop(_dragon_anim, an, true)
			_play_dragon_anim("AN_Dragon_Idle_Breath", 0.0)
	else:
		# Safe fallback silhouette if GLB missing
		var fb := BoxMesh.new(); fb.size = Vector3(26.0, 78.0, 26.0)
		_attach_merged_body(GlbLoaderUtil.merge_primitives_by_material([_part_spec(fb, Vector3(0, 39, 0), Vector3.ZERO, _mk_armor_mat(Color(0.08, 0.34, 0.24), 0.55, 0.32))]), 0.0)

	_build_billboard_hp_bar(Vector3(0.0, 86.0, 0.0), 16.0, 1.6, 54, 0.044, Color(1.0, 0.86, 0.24))
	_build_dragon_fire_and_vfx_assets()


func _build_dragon_fire_and_vfx_assets() -> void:
	## 5-Layer Tokusatsu Volumetric 3D Fire Breath + Jaw Furnace Glow + Dynamic Firelight + Pooled Pyro/Dust/Sparks!
	# 1) Boss Telegraph Warning Sightline (subtle glowing orange-crimson beam during 0.78s inhale charge)
	var lm := CylinderMesh.new(); lm.top_radius = 0.65; lm.bottom_radius = 0.65; lm.height = 1.0
	_ai_laser_mat = StandardMaterial3D.new()
	_ai_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ai_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ai_laser_mat.albedo_color = Color(1.0, 0.34, 0.08, 0.58)
	_ai_laser_sight = MeshInstance3D.new()
	_ai_laser_sight.mesh = lm; _ai_laser_sight.material_override = _ai_laser_mat
	_ai_laser_sight.visible = false; _ai_laser_sight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ai_laser_sight.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_ai_laser_sight)

	# Pass 9 Giant 16m Glowing Crimson 'X' Deletion Approved Reticle right above Daijinryuu's head (Y=78m, 100% in camera frustum!)
	_judge_halo = Node3D.new()
	_judge_halo.name = "BossJudgementHalo"
	_judge_halo.position = Vector3(0.0, 78.0, 8.0)
	var jm := ShaderMaterial.new(); jm.shader = SH_SPARK
	jm.set_shader_parameter("core_color", Color(1.0, 0.92, 0.86, 1.0))
	jm.set_shader_parameter("tail_color", Color(1.0, 0.10, 0.08, 1.0))
	jm.set_shader_parameter("hdr_energy", 11.5)
	jm.set_shader_parameter("fade_alpha", 1.0)
	var xb_m := BoxMesh.new(); xb_m.size = Vector3(2.8, 16.5, 1.6)
	for ang in [45.0, -45.0]:
		var xb := MeshInstance3D.new(); xb.mesh = xb_m
		xb.rotation_degrees = Vector3(0.0, 0.0, ang)
		xb.material_override = jm; xb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_judge_halo.add_child(xb)
	_judge_halo.visible = false
	add_child(_judge_halo)

	# 2) Roaring 3D Volumetric Dragon Fire Breath Torrent Assembly (tracked live to Bone_Muzzle_Fire!)
	_fire_root = Node3D.new()
	_fire_root.name = "DragonFireBreathVFX"
	_fire_root.visible = false
	add_child(_fire_root)

	# Inner incandescent furnace flame jet (UV.y=0 at jaw -> UV.y=1 at expanding tip via rotation.x = +PI/2!)
	var cm_in := CylinderMesh.new()
	cm_in.top_radius = 1.75; cm_in.bottom_radius = 10.5; cm_in.height = 1.0
	cm_in.radial_segments = 24; cm_in.rings = 18; cm_in.cap_top = false; cm_in.cap_bottom = false
	var _nlut := GlbLoaderUtil.get_noise_lut_rg8()
	_fire_core_mat = ShaderMaterial.new()
	_fire_core_mat.shader = SH_DRAGON_FIRE
	_fire_core_mat.set_shader_parameter("noise_lut", _nlut)
	_fire_core_mat.set_shader_parameter("core_color", Color(1.0, 0.99, 0.84, 1.0))
	_fire_core_mat.set_shader_parameter("mid_color",  Color(1.0, 0.54, 0.06, 1.0))
	_fire_core_mat.set_shader_parameter("tip_color",  Color(1.0, 0.16, 0.02, 1.0))
	_fire_core_mat.set_shader_parameter("hdr_energy", 10.6)
	_fire_core_mat.set_shader_parameter("flow_speed", 11.5)
	_fire_core_mat.set_shader_parameter("billow_amp", 0.42)
	_fire_core_mat.set_shader_parameter("fade_alpha", 0.0)
	_fire_core_mi = MeshInstance3D.new()
	_fire_core_mi.mesh = cm_in; _fire_core_mi.material_override = _fire_core_mat
	_fire_core_mi.rotation.x = PI * 0.5
	_fire_core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire_core_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fire_root.add_child(_fire_core_mi)

	# Outer billowing crimson-orange inferno mantle
	var cm_out := CylinderMesh.new()
	cm_out.top_radius = 2.4; cm_out.bottom_radius = 16.5; cm_out.height = 1.0
	cm_out.radial_segments = 24; cm_out.rings = 18; cm_out.cap_top = false; cm_out.cap_bottom = false
	_fire_outer_mat = ShaderMaterial.new()
	_fire_outer_mat.shader = SH_DRAGON_FIRE
	_fire_outer_mat.set_shader_parameter("noise_lut", _nlut)
	_fire_outer_mat.set_shader_parameter("core_color", Color(1.0, 0.72, 0.16, 1.0))
	_fire_outer_mat.set_shader_parameter("mid_color",  Color(1.0, 0.28, 0.02, 1.0))
	_fire_outer_mat.set_shader_parameter("tip_color",  Color(0.76, 0.05, 0.01, 1.0))
	_fire_outer_mat.set_shader_parameter("hdr_energy", 6.8)
	_fire_outer_mat.set_shader_parameter("flow_speed", 8.2)
	_fire_outer_mat.set_shader_parameter("billow_amp", 0.64)
	_fire_outer_mat.set_shader_parameter("fade_alpha", 0.0)
	_fire_outer_mi = MeshInstance3D.new()
	_fire_outer_mi.mesh = cm_out; _fire_outer_mi.material_override = _fire_outer_mat
	_fire_outer_mi.rotation.x = PI * 0.5
	_fire_outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire_outer_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fire_root.add_child(_fire_outer_mi)

	# Compact HDR Dragon Throat Furnace Glow nested cleanly INSIDE open 56° jaws (keeps fangs, snout & red eyes razor-crisp!)
	var sm_t := SphereMesh.new(); sm_t.radius = 1.85; sm_t.height = 3.7; sm_t.radial_segments = 16; sm_t.rings = 10
	_fire_throat_mat = ShaderMaterial.new()
	_fire_throat_mat.shader = SH_SPARK
	_fire_throat_mat.set_shader_parameter("core_color", Color(1.0, 0.99, 0.80, 1.0))
	_fire_throat_mat.set_shader_parameter("tail_color", Color(1.0, 0.36, 0.02, 1.0))
	_fire_throat_mat.set_shader_parameter("hdr_energy", 5.4)
	_fire_throat_mat.set_shader_parameter("radial_fresnel", 2.6)
	_fire_throat_mat.set_shader_parameter("fade_alpha", 0.0)
	_fire_throat_mi = MeshInstance3D.new()
	_fire_throat_mi.mesh = sm_t; _fire_throat_mi.material_override = _fire_throat_mat
	_fire_throat_mi.position = Vector3(0.0, 0.0, -2.6)
	_fire_throat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire_throat_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fire_root.add_child(_fire_throat_mi)

	# Blazing Dynamic Firelights (jaw furnace + impact zone)
	_fire_jaw_light = OmniLight3D.new()
	_fire_jaw_light.light_color = Color(1.0, 0.50, 0.12)
	_fire_jaw_light.light_energy = 0.0
	_fire_jaw_light.omni_range = 78.0
	_fire_jaw_light.omni_attenuation = 1.4
	_fire_jaw_light.shadow_enabled = false
	_fire_jaw_light.visible = false
	_fire_root.add_child(_fire_jaw_light)

	_fire_impact_light = OmniLight3D.new()
	_fire_impact_light.light_color = Color(1.0, 0.38, 0.08)
	_fire_impact_light.light_energy = 0.0
	_fire_impact_light.omni_range = 74.0
	_fire_impact_light.omni_attenuation = 1.5
	_fire_impact_light.shadow_enabled = false
	_fire_impact_light.visible = false
	_fire_root.add_child(_fire_impact_light)

	# 3) Shared Pooled Meshes & Shaders for Crisp Billowing Pyro Fire Clouds, Stomp Dust & Flying Embers
	_vfx_mesh_puff = SphereMesh.new()
	_vfx_mesh_puff.radius = 2.55; _vfx_mesh_puff.height = 5.1; _vfx_mesh_puff.radial_segments = 12; _vfx_mesh_puff.rings = 8
	_vfx_mesh_spark = CylinderMesh.new()
	_vfx_mesh_spark.top_radius = 0.14; _vfx_mesh_spark.bottom_radius = 0.34; _vfx_mesh_spark.height = 5.6; _vfx_mesh_spark.radial_segments = 6; _vfx_mesh_spark.rings = 1
	_vfx_mesh_scuff = QuadMesh.new()
	_vfx_mesh_scuff.size = Vector2(44.0, 46.0)

	_vfx_mat_pyro = ShaderMaterial.new()
	_vfx_mat_pyro.shader = SH_DUST_CLOUD
	_vfx_mat_pyro.set_shader_parameter("noise_lut", _nlut)
	_vfx_mat_pyro.set_shader_parameter("top_color", Color(0.96, 0.42, 0.06, 0.62))
	_vfx_mat_pyro.set_shader_parameter("shadow_color", Color(0.11, 0.08, 0.08, 0.68))
	_vfx_mat_pyro.set_shader_parameter("ember_color", Color(1.0, 0.60, 0.08, 1.0))
	_vfx_mat_pyro.set_shader_parameter("ember_strength", 2.6)
	_vfx_mat_pyro.set_shader_parameter("soft_depth_m", 3.0)
	_vfx_mat_pyro.set_shader_parameter("noise_scale", 0.25)
	_vfx_mat_pyro.set_shader_parameter("billow_speed", 1.60)

	_vfx_mat_dust = ShaderMaterial.new()
	_vfx_mat_dust.shader = SH_DUST_CLOUD
	_vfx_mat_dust.set_shader_parameter("noise_lut", _nlut)
	_vfx_mat_dust.set_shader_parameter("top_color", Color(0.90, 0.86, 0.78, 0.46))
	_vfx_mat_dust.set_shader_parameter("shadow_color", Color(0.32, 0.30, 0.28, 0.50))
	_vfx_mat_dust.set_shader_parameter("ember_strength", 0.0)
	_vfx_mat_dust.set_shader_parameter("soft_depth_m", 3.2)
	_vfx_mat_dust.set_shader_parameter("noise_scale", 0.22)
	_vfx_mat_dust.set_shader_parameter("billow_speed", 0.85)

	_vfx_mat_spark = ShaderMaterial.new()
	_vfx_mat_spark.shader = SH_SPARK
	_vfx_mat_spark.set_shader_parameter("core_color", Color(1.0, 0.99, 0.86, 1.0))
	_vfx_mat_spark.set_shader_parameter("tail_color", Color(1.0, 0.42, 0.04, 1.0))
	_vfx_mat_spark.set_shader_parameter("hdr_energy", 12.5)
	_vfx_mat_spark.set_shader_parameter("radial_fresnel", 0.0)

	_vfx_mat_scuff = ShaderMaterial.new()
	_vfx_mat_scuff.shader = SH_SCUFF
	_vfx_mat_scuff.set_shader_parameter("noise_lut", _nlut)
	_vfx_mat_scuff.set_shader_parameter("core_color", Color(0.02, 0.02, 0.025, 1.0))
	_vfx_mat_scuff.set_shader_parameter("dust_rim_color", Color(0.24, 0.22, 0.20, 1.0))
	_vfx_mat_scuff.set_shader_parameter("fade_alpha", 0.98)
	_vfx_mat_scuff.set_shader_parameter("seed_offset", 1.7)

	# 4) Zero-Alloc GPU MultiMesh VFX Pools (collapses Fire/Dust/Spark MeshInstances into 3 draw calls & 0 runtime add_child/queue_free!)
	_mm_pyro = _make_vfx_multimesh(_vfx_mesh_puff, _vfx_mat_pyro, 38)
	_mm_dust = _make_vfx_multimesh(_vfx_mesh_puff, _vfx_mat_dust, 28)
	_mm_sparks = _make_vfx_multimesh(_vfx_mesh_spark, _vfx_mat_spark, 56)
	for _si in 14:
		var sm := MeshInstance3D.new()
		sm.mesh = _vfx_mesh_scuff; sm.material_override = _vfx_mat_scuff
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sm.top_level = true
		sm.visible = false
		add_child(sm)
		_scuff_pool.append(sm)


func _make_vfx_multimesh(mesh_res: Mesh, mat_res: Material, max_count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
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
	var aabb_pad := 250.0
	var aabb_min := Vector3(MegaloCityLayout.WORLD_MIN.x - aabb_pad, -60.0, MegaloCityLayout.WORLD_MIN.y - aabb_pad)
	var aabb_sz := Vector3(
		(MegaloCityLayout.WORLD_MAX.x - MegaloCityLayout.WORLD_MIN.x) + aabb_pad * 2.0,
		480.0,
		(MegaloCityLayout.WORLD_MAX.y - MegaloCityLayout.WORLD_MIN.y) + aabb_pad * 2.0
	)
	mmi.custom_aabb = AABB(aabb_min, aabb_sz)
	add_child(mmi)
	return mmi


func _play_dragon_anim(prefix: String, blend: float = 0.22, speed: float = 1.0) -> void:
	if _dragon_anim == null or _qa_pose_locked:
		return
	var an: StringName = _dragon_anim_cache.get(prefix, &"")
	if an == &"":
		an = GlbLoaderUtil.resolve_anim_name(_dragon_anim, prefix)
		if an != &"":
			_dragon_anim_cache[prefix] = an
	if an == &"":
		return
	if _cur_anim_key != prefix or not _dragon_anim.is_playing():
		_cur_anim_key = prefix
		_dragon_anim.speed_scale = speed
		_dragon_anim.play(an, blend)
	else:
		_dragon_anim.speed_scale = speed


func _get_dragon_bone_world(b_idx: int, fallback_local: Vector3) -> Vector3:
	if _dragon_skel != null and b_idx >= 0:
		return (_dragon_skel.global_transform * _dragon_skel.get_bone_global_pose(b_idx)).origin
	return to_global(fallback_local)


func _get_dragon_muzzle_pose() -> Dictionary:
	## Returns live world origin & forward unit vector of Bone_Muzzle_Fire directly inside Daijinryuu's open roaring jaws!
	if _dragon_skel != null and _b_muzzle >= 0:
		var xf := _dragon_skel.global_transform * _dragon_skel.get_bone_global_pose(_b_muzzle)
		var fwd := (xf.basis * _muzzle_local_fwd).normalized()
		return {"origin": xf.origin, "dir": fwd}
	var o := to_global(Vector3(0.0, 62.0, -26.5))
	var d := (-global_transform.basis.z).normalized()
	return {"origin": o, "dir": d}


func _build_billboard_hp_bar(pos: Vector3, bar_w: float, bar_h: float, fsize: int, px_sz: float, txt_col: Color) -> void:
	_hp_bar_w = bar_w
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = pos
	add_child(_hp_bar_root)

	var bg := MeshInstance3D.new()
	var qb := QuadMesh.new(); qb.size = Vector2(bar_w + bar_h * 0.35, bar_h * 1.45)
	bg.mesh = qb
	var m_bg := StandardMaterial3D.new()
	m_bg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_bg.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m_bg.albedo_color = Color(0.04, 0.06, 0.11, 0.92)
	m_bg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_bg.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m_bg.render_priority = 0
	bg.material_override = m_bg
	bg.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(bg)

	_hp_bar_fill = MeshInstance3D.new()
	var qf := QuadMesh.new(); qf.size = Vector2(bar_w, bar_h)
	_hp_bar_fill.mesh = qf
	_hp_bar_fill.position = Vector3.ZERO
	_hp_bar_mat = StandardMaterial3D.new()
	_hp_bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_bar_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_mat.billboard_keep_scale = true
	_hp_bar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hp_bar_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_hp_bar_mat.render_priority = 1
	_hp_bar_mat.albedo_color = Color(0.18, 0.88, 0.56) if bar_w < 5.0 else Color(1.0, 0.72, 0.16)
	_hp_bar_fill.material_override = _hp_bar_mat
	_hp_bar_fill.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_hp_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_root.add_child(_hp_bar_fill)

	_hp_label = Label3D.new()
	_hp_label.position = Vector3(0.0, bar_h * 2.45, 0.0)
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.font = GlbLoaderUtil.get_font(true)
	_hp_label.font_size = fsize
	_hp_label.pixel_size = px_sz
	_hp_label.modulate = txt_col
	_hp_label.outline_size = 14 if bar_w < 5.0 else 20
	_hp_label.outline_modulate = Color(0.02, 0.03, 0.06)
	_hp_bar_root.add_child(_hp_label)


func get_titan_mass_tons() -> float:
	return 11000.0 if preset == Preset.GIANT_MECHANOID else 0.09


func get_titan_collision_radius() -> float:
	return 18.0 if preset == Preset.GIANT_MECHANOID else 0.65


func is_titan_active() -> bool:
	return entity_enabled and not is_ko and preset == Preset.GIANT_MECHANOID


func apply_giant_impulse(imp_vel: Vector3) -> void:
	## Physical 11,000-ton Kaiju Knockback & Recoil Slide from giant robot blows, Crawler Turbo Ram, Landing Slams & Titan Collisions!
	if not entity_enabled or is_ko or preset != Preset.GIANT_MECHANOID:
		return
	var flat := Vector3(imp_vel.x, 0.0, imp_vel.z)
	if flat.length_squared() < 0.001:
		return
	_giant_knockback_vel += flat
	if _giant_knockback_vel.length() > 36.0:
		_giant_knockback_vel = _giant_knockback_vel.normalized() * 36.0
	if _vfx_mesh_puff != null and flat.length() > 6.0 and _giant_shove_dust_cd <= 0.0:
		_giant_shove_dust_cd = 0.18
		_spawn_dragon_pyro_burst(global_position + Vector3(0.0, 12.0, 0.0), 3, 6, 0.55)


func apply_trample_launch(push_vel: Vector3) -> void:
	## Launch tiny 1.8m Alienizer Troopers cleanly out of giant robot footsteps & tracks!
	if not entity_enabled or is_ko or preset != Preset.ALIENIZER_TROOPER:
		return
	velocity.x = push_vel.x
	velocity.z = push_vel.z
	_trample_vy = maxf(_trample_vy, clampf(push_vel.y, 4.5, 11.5))
	_stagger_angle = deg_to_rad(28.0)
	_flash_timer = 0.14
	for mi in _body_meshes:
		mi.material_override = _flash_mat


func set_judged_guilty(on: bool) -> void:
	judged_guilty = on
	if _judge_halo != null:
		_judge_halo.visible = on and entity_enabled and not is_ko
	_update_hp_label()


func apply_hit(amount: float, hit_pos: Vector3, knock_dir: Vector3, attack_name: String) -> bool:
	if is_ko or not entity_enabled:
		return false
	var final_amt := amount * (2.0 if judged_guilty else 1.0)
	hp = maxf(0.0, hp - final_amt)
	if preset == Preset.ALIENIZER_TROOPER:
		_stagger_angle = deg_to_rad(22.0)
		_flash_timer = 0.12
		for mi in _body_meshes:
			mi.material_override = _flash_mat
	else:
		_flash_timer = 0.0
		_stagger_angle = 0.0
		# Heavy hits trigger real Daijinryuu rigged recoil animation (`AN_Dragon_Hit_Stagger`)!
		_last_dmg_time = _time
		if _dragon_loaded and final_amt >= 300.0 and _stagger_cd <= 0.0 and boss_state != BossState.KO_COLLAPSE and not _qa_pose_locked:
			_enter_boss_state(BossState.HIT_STAGGER, 1.15)
			_stagger_cd = 4.2

	var knock_speed := 6.5 if preset == Preset.ALIENIZER_TROOPER else 7.5
	var flat_dir := Vector3(knock_dir.x, 0.0, knock_dir.z)
	if flat_dir.length_squared() > 0.001:
		velocity = flat_dir.normalized() * knock_speed

	_spawn_damage_popup(final_amt, hit_pos, attack_name)
	_spawn_hit_spark(hit_pos)

	var killed := hp <= 0.01
	if killed:
		is_ko = true
		collision_layer = 0
		judged_guilty = false
		if _judge_halo != null: _judge_halo.visible = false
		_respawn_timer = 4.0 if preset == Preset.ALIENIZER_TROOPER else 7.5
		if preset == Preset.GIANT_MECHANOID and _dragon_loaded:
			_enter_boss_state(BossState.KO_COLLAPSE, 7.5)
			_spawn_dragon_pyro_burst(global_position + Vector3(0.0, 36.0, 0.0), 14, 22, 1.8)
			boss_stomp_quake.emit(global_position, 2.2)
		else:
			_visual_root.rotation_degrees.x = 78.0
	_update_hp_label()
	damaged.emit(self, final_amt, hit_pos, attack_name, killed)
	return true


func set_hp_label_visible(vis: bool) -> void:
	if _hp_bar_root != null:
		_hp_bar_root.visible = vis and entity_enabled


func set_entity_enabled(on: bool, enable_ai_on_enable: bool = false) -> void:
	## Cleanly enable/disable small Anaroids or 82m Daijinryuu Dragon Boss (0 CPU/Physics/DrawCalls when OFF!)
	entity_enabled = on
	visible = on
	collision_layer = 4 if on else 0
	set_physics_process(on)
	if _dragon_anim != null:
		_dragon_anim.active = on
	if not on:
		combat_ai_enabled = false
		_ai_charge_timer = 0.0
		_clear_transient_vfx()
		_set_fire_breath_visual(0.0, 0.0, Vector3.ZERO, Vector3.FORWARD)
		if _ai_laser_sight != null:
			_ai_laser_sight.visible = false
		if _hp_bar_root != null:
			_hp_bar_root.visible = false
		boss_attack_warning.emit(false, 0.0)
	else:
		respawn_now()
		if preset == Preset.GIANT_MECHANOID:
			combat_ai_enabled = enable_ai_on_enable
			_ai_attack_cd = 2.6
			_roar_intro_done = false
		if _hp_bar_root != null:
			_hp_bar_root.visible = true


func respawn() -> void:
	respawn_now()


func _clear_transient_vfx() -> void:
	for fb in _fireball_pool:
		fb["active"] = false
		var orb: Node3D = fb["orb"]
		if is_instance_valid(orb):
			orb.visible = false
		var fl: OmniLight3D = fb["light"]
		if is_instance_valid(fl):
			fl.visible = false
	for hs in _hit_spark_pool:
		hs["t"] = 0.0
		var mi: MeshInstance3D = hs["mi"]
		if is_instance_valid(mi):
			mi.visible = false
	_vfx_pyro_list.clear()
	_vfx_dust_list.clear()
	_vfx_sparks.clear()
	if _mm_pyro != null:
		_mm_pyro.multimesh.visible_instance_count = 0
		_mm_pyro.visible = false
	if _mm_dust != null:
		_mm_dust.multimesh.visible_instance_count = 0
		_mm_dust.visible = false
	if _mm_sparks != null:
		_mm_sparks.multimesh.visible_instance_count = 0
		_mm_sparks.visible = false


func respawn_now() -> void:
	is_ko = false
	collision_layer = 4 if entity_enabled else 0
	judged_guilty = false
	_clear_transient_vfx()
	if _judge_halo != null: _judge_halo.visible = false
	hp = max_hp
	_respawn_timer = 0.0
	_stagger_angle = 0.0
	_qa_pose_locked = false
	velocity = Vector3.ZERO
	_giant_knockback_vel = Vector3.ZERO
	_trample_vy = 0.0
	global_position = spawn_pos
	_visual_root.rotation = Vector3.ZERO
	_visual_root.position = Vector3.ZERO
	_visual_root.scale = Vector3.ONE
	if preset == Preset.GIANT_MECHANOID:
		rotation = Vector3(0.0, PI, 0.0)
		_roar_intro_done = false
		_ai_attack_cd = 2.6
		_enrage_roared = false
		_combo_queue.clear()
		_recent_atks.clear()
		_enter_boss_state(BossState.IDLE, 1.4)
		_set_fire_breath_visual(0.0, 0.0, Vector3.ZERO, Vector3.FORWARD)
	for i in _body_meshes.size():
		if i < _orig_mats.size():
			_body_meshes[i].material_override = _orig_mats[i]
	_update_hp_label()


func _update_hp_label() -> void:
	if _hp_label == null:
		return
	var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	if _hp_bar_fill != null:
		_hp_bar_fill.visible = ratio > 0.005
		_hp_bar_fill.scale = Vector3(maxf(0.001, ratio), 1.0, 1.0)
		if _hp_bar_mat != null:
			if preset == Preset.GIANT_MECHANOID:
				_hp_bar_mat.albedo_color = Color(1.0, 0.72, 0.16) if ratio > 0.35 else Color(1.0, 0.22, 0.16)
			else:
				_hp_bar_mat.albedo_color = Color(0.18, 0.88, 0.56) if ratio > 0.35 else Color(1.0, 0.32, 0.22)
	if is_ko:
		_hp_label.text = "%s · HẠ GỤC (%.1fs)" % [display_name, _respawn_timer]
		_hp_label.modulate = Color(1.0, 0.36, 0.28)
	else:
		var jtag := " [X DELETION 2×]" if judged_guilty else ""
		_hp_label.text = "%s%s · %d/%d" % [display_name, jtag, int(hp), int(max_hp)]
		_hp_label.modulate = Color(1.0, 0.28, 0.22) if judged_guilty else (Color(1.0, 0.86, 0.24) if preset == Preset.GIANT_MECHANOID else Color(0.92, 0.97, 1.0))


func _spawn_damage_popup(amount: float, hit_pos: Vector3, attack_name: String) -> void:
	var now_ms := Time.get_ticks_msec()
	if preset == Preset.GIANT_MECHANOID and (now_ms - _last_popup_ms) < 420:
		return
	_last_popup_ms = now_ms
	_popup_slot = (_popup_slot + 1) % 3
	var lbl := Label3D.new()
	lbl.text = ("-%d" % int(round(amount))) if preset == Preset.GIANT_MECHANOID else ("-%d\n%s" % [int(round(amount)), attack_name])
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font = GlbLoaderUtil.get_font(true)
	lbl.font_size = 44 if preset == Preset.ALIENIZER_TROOPER else 48
	lbl.pixel_size = 0.0055 if preset == Preset.ALIENIZER_TROOPER else 0.038
	lbl.modulate = Color(1.0, 0.86, 0.24) if amount >= 100.0 else Color(0.95, 0.98, 1.0)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.05, 0.02, 0.02)
	get_parent().add_child(lbl)
	var x_off := (float(_popup_slot) - 1.0) * (0.45 if preset == Preset.ALIENIZER_TROOPER else 26.0)
	if preset == Preset.GIANT_MECHANOID:
		lbl.global_position = global_position + Vector3(x_off, 102.0 + float(_popup_slot) * 6.0, 0.0)
	else:
		lbl.global_position = hit_pos + Vector3(x_off, 0.5, 0.0)
	var tw := lbl.create_tween()
	var rise := 1.1 if preset == Preset.ALIENIZER_TROOPER else 14.0
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + rise, 0.85).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.85).set_delay(0.25)
	tw.tween_callback(lbl.queue_free)


var _vfx_mesh_hit_sph: SphereMesh
var _boss_shadows_on: bool = true
var _hit_spark_pool: Array[Dictionary] = []
var _hit_spark_cursor := 0
var _fireball_pool: Array[Dictionary] = []
var _fireball_cursor := 0

func _ensure_hit_spark_pool() -> void:
	if not _hit_spark_pool.is_empty() or get_parent() == null:
		return
	if _vfx_mesh_hit_sph == null:
		_vfx_mesh_hit_sph = SphereMesh.new()
		_vfx_mesh_hit_sph.radius = 0.22
		_vfx_mesh_hit_sph.height = 0.44
		_vfx_mesh_hit_sph.radial_segments = 14
		_vfx_mesh_hit_sph.rings = 8
	for _i in 6:
		var mi := MeshInstance3D.new()
		mi.mesh = _vfx_mesh_hit_sph
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new(); m.shader = SH_SPARK
		m.set_shader_parameter("core_color", Color(0.95, 0.99, 1.0, 1.0))
		m.set_shader_parameter("tail_color", Color(0.22, 0.88, 1.0, 1.0))
		m.set_shader_parameter("hdr_energy", 9.5); m.set_shader_parameter("radial_fresnel", 2.4); m.set_shader_parameter("fade_alpha", 0.0)
		mi.material_override = m
		mi.visible = false
		get_parent().add_child(mi)
		_hit_spark_pool.append({"mi": mi, "mat": m, "t": 0.0})


func _spawn_hit_spark(hit_pos: Vector3) -> void:
	if preset == Preset.GIANT_MECHANOID and _vfx_mesh_puff != null:
		_spawn_dragon_pyro_burst(hit_pos, 4, 10, 0.62)
		return
	_ensure_hit_spark_pool()
	if _hit_spark_pool.is_empty():
		return
	var entry: Dictionary = _hit_spark_pool[_hit_spark_cursor]
	_hit_spark_cursor = (_hit_spark_cursor + 1) % _hit_spark_pool.size()
	var mi: MeshInstance3D = entry["mi"]
	var m: ShaderMaterial = entry["mat"]
	if not is_instance_valid(mi):
		return
	mi.global_position = hit_pos
	mi.scale = Vector3.ONE
	m.set_shader_parameter("fade_alpha", 1.0)
	mi.visible = true
	entry["t"] = 0.22


func _physics_process(delta: float) -> void:
	_time += delta
	if _stagger_cd > 0.0:
		_stagger_cd = maxf(0.0, _stagger_cd - delta)
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			for i in _body_meshes.size():
				if i < _orig_mats.size():
					_body_meshes[i].material_override = _orig_mats[i]

	if preset == Preset.GIANT_MECHANOID:
		_step_dragon_vfx_pools(delta)
	for hs in _hit_spark_pool:
		var rem: float = float(hs["t"])
		if rem > 0.0:
			rem -= delta
			hs["t"] = rem
			var mi: MeshInstance3D = hs["mi"]
			if not is_instance_valid(mi):
				continue
			if rem <= 0.0:
				mi.visible = false
			else:
				var f := 1.0 - clampf(rem / 0.22, 0.0, 1.0)
				mi.scale = Vector3.ONE * lerpf(1.0, 2.6, 1.0 - (1.0 - f) * (1.0 - f))
				(hs["mat"] as ShaderMaterial).set_shader_parameter("fade_alpha", 1.0 - f)
	for fb in _fireball_pool:
		if not bool(fb["active"]):
			continue
		var orb: Node3D = fb["orb"]
		if not is_instance_valid(orb):
			fb["active"] = false
			continue
		var nt: float = float(fb["t"]) + delta
		fb["t"] = nt
		var frac := clampf(nt / 0.62, 0.0, 1.0)
		orb.global_position = (fb["p0"] as Vector3).lerp(fb["p1"] as Vector3, frac)
		if frac >= 1.0:
			fb["active"] = false
			orb.visible = false
			(fb["light"] as OmniLight3D).visible = false
			var impact_p: Vector3 = fb["p1"] as Vector3
			_spawn_dragon_pyro_burst(impact_p, 8, 16, 1.35)
			if is_instance_valid(target_mecha):
				var t_flat := Vector2(target_mecha.global_position.x - impact_p.x, target_mecha.global_position.z - impact_p.z)
				if t_flat.length() <= 64.0:
					boss_fired_plasma.emit(850.0, fb["p0"] as Vector3)

	if is_ko:
		var prev_sec := ceili(_respawn_timer)
		_respawn_timer -= delta
		if _ai_laser_sight: _ai_laser_sight.visible = false
		_set_fire_breath_visual(0.0, 0.0, Vector3.ZERO, Vector3.FORWARD)
		if _ai_charge_timer > 0.0:
			_ai_charge_timer = 0.0
			boss_attack_warning.emit(false, 0.0)
		if ceili(_respawn_timer) != prev_sec:
			_update_hp_label()
		if _respawn_timer <= 0.0:
			respawn_now()
		return

	if preset == Preset.GIANT_MECHANOID:
		# Zero-Visual-Loss Shadow Frustum Guard: skip 65K-tri shadow pass when >150m behind active camera!
		var vp_cam := get_viewport().get_camera_3d()
		if vp_cam != null:
			var to_b := (global_position + Vector3(0.0, 35.0, 0.0)) - vp_cam.global_position
			var want_sh := true
			if to_b.length_squared() > 22500.0:
				var cam_fwd := -vp_cam.global_transform.basis.z
				want_sh = cam_fwd.dot(to_b.normalized()) > -0.25
			if want_sh != _boss_shadows_on:
				_boss_shadows_on = want_sh
				var sh_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if want_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for bmi in _body_meshes:
					if is_instance_valid(bmi):
						bmi.cast_shadow = sh_mode
		if _judge_halo != null and _judge_halo.visible:
			_judge_halo.rotation.y += delta * 2.2
		if not _qa_pose_locked:
			_step_dragon_boss_ai(delta)
		else:
			_refresh_locked_fire_breath(delta)
		var ai_vx := velocity.x
		var ai_vz := velocity.z
		if _giant_knockback_vel.length() > 0.25:
			_giant_knockback_vel *= exp(-delta * 2.5)
			_giant_shove_dust_cd -= delta
			if _giant_shove_dust_cd <= 0.0 and _vfx_mesh_puff != null:
				_giant_shove_dust_cd = 0.18
				_spawn_dragon_pyro_burst(global_position + Vector3(0.0, 4.5, 0.0), 2, 4, 0.45)
		else:
			_giant_knockback_vel = Vector3.ZERO
		velocity.x = ai_vx + _giant_knockback_vel.x
		velocity.z = ai_vz + _giant_knockback_vel.z
		velocity.y = 0.0
		if velocity.length_squared() > 0.0004:
			move_and_slide()
			global_position.y = spawn_pos.y
			# Keep 82m Daijinryuu cleanly inside Megalo/Neo Boss arena bounds (no clipping into skyscrapers!)
			var bp := MegaloCityLayout.clamp_boss_position(global_position, is_neo_city)
			global_position.x = bp.x
			global_position.z = bp.z
		if boss_state != BossState.WALK_STOMP:
			velocity.x = lerpf(ai_vx, 0.0, clampf(delta * 5.0, 0.0, 1.0))
			velocity.z = lerpf(ai_vz, 0.0, clampf(delta * 5.0, 0.0, 1.0))
		else:
			velocity.x = ai_vx
			velocity.z = ai_vz
		return

	# Trooper dummy: drift back to arena slot, trample arc & decay stagger
	var to_home := spawn_pos - global_position
	to_home.y = 0.0
	if to_home.length() > 0.35 and velocity.length() < 0.8 and _trample_vy == 0.0:
		velocity += to_home.normalized() * 1.8 * delta
	_stagger_angle = lerpf(_stagger_angle, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	_visual_root.rotation.x = _stagger_angle
	var tramp_air := (_trample_vy != 0.0 or global_position.y > spawn_pos.y + 0.02)
	velocity.x = lerpf(velocity.x, 0.0, clampf(delta * (1.8 if tramp_air else 6.5), 0.0, 1.0))
	velocity.z = lerpf(velocity.z, 0.0, clampf(delta * (1.8 if tramp_air else 6.5), 0.0, 1.0))
	if tramp_air:
		_trample_vy -= 24.0 * delta
		velocity.y = _trample_vy
	else:
		velocity.y = 0.0
	if velocity.length_squared() > 0.0004 or tramp_air:
		move_and_slide()
		if global_position.y <= spawn_pos.y + 0.02 and _trample_vy <= 0.0:
			global_position.y = spawn_pos.y
			_trample_vy = 0.0


func _enter_boss_state(new_st: int, dur: float) -> void:
	boss_state = new_st
	_state_timer = 0.0
	_state_dur = dur
	if new_st != BossState.WALK_STOMP:
		_walk_mode = 0
	if new_st == BossState.HIT_STAGGER or new_st == BossState.KO_COLLAPSE or new_st == BossState.ROAR_INTRO:
		# Interrupted: drop feint/queued combo so stale flags never leak into the next attack
		_feint_active = false
		_telegraph_delay = 0.0
		_combo_queue.clear()
	_fire_hit_stage = 0
	_fireball_launched = false
	_claw_hit_done = false
	if new_st != BossState.FIRE_BREATH:
		_set_fire_breath_visual(0.0, 0.0, Vector3.ZERO, Vector3.FORWARD)
		if _ai_laser_sight != null:
			_ai_laser_sight.visible = false
		if _ai_charge_timer > 0.0:
			_ai_charge_timer = 0.0
			boss_attack_warning.emit(false, 0.0)
	match new_st:
		BossState.IDLE:
			_play_dragon_anim("AN_Dragon_Idle_Breath", 0.28, 1.0)
		BossState.ROAR_INTRO:
			_play_dragon_anim("AN_Dragon_Roar_Intro", 0.22, 1.0)
			boss_stomp_quake.emit(global_position, 1.25)
		BossState.WALK_STOMP:
			_walk_phase_prev = 0.0
			_play_dragon_anim("AN_Dragon_Walk_Stomp", 0.24, 1.0)
		BossState.FIRE_BREATH:
			_play_dragon_anim("AN_Dragon_Fire_Breath", 0.18, 1.0)
			_ai_charge_timer = 0.78
			boss_attack_warning.emit(true, _ai_charge_timer)
		BossState.FIREBALL_SPIT:
			_play_dragon_anim("AN_Dragon_Fireball_Spit", 0.16, 1.0)
			_ai_charge_timer = 0.68
			boss_attack_warning.emit(true, _ai_charge_timer)
		BossState.CLAW_SLASH:
			_play_dragon_anim("AN_Dragon_Claw_Slash", 0.16, 1.0)
			_ai_charge_timer = 0.62
			boss_attack_warning.emit(true, _ai_charge_timer)
		BossState.HIT_STAGGER:
			_play_dragon_anim("AN_Dragon_Hit_Stagger", 0.10, 1.0)
		BossState.KO_COLLAPSE:
			_play_dragon_anim("AN_Dragon_Death_Collapse", 0.18, 1.0)


func _turn_toward_target(tgt_pos: Vector3, rate: float, delta: float) -> void:
	var flat := Vector3(tgt_pos.x - global_position.x, 0.0, tgt_pos.z - global_position.z)
	if flat.length_squared() < 1.0:
		return
	# Native forward is -Z, so yaw = atan2(-dx, -dz)
	var desired_yaw := atan2(-flat.x, -flat.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(delta * rate, 0.0, 1.0))


func _step_dragon_boss_ai(delta: float) -> void:
	## Full 82m Daijinryuu Kaiju Boss State Machine: Idle -> Roar Intro -> Stomp March -> Volumetric Fire Breath / Fireball Spit / Claw Slash!
	if not is_instance_valid(target_mecha):
		_play_dragon_anim("AN_Dragon_Idle_Breath", 0.30, 1.0)
		return
	# Smart dual-robot threat switching when BOTH 88.5m DekaBase Robo & 45m DekaRanger Robo are active!
	if combat_ai_enabled:
		_tgt_switch_t -= delta
		if _tgt_switch_t <= 0.0 and boss_state == BossState.IDLE:
			_tgt_switch_t = randf_range(4.2, 6.8)
			var ally: Node3D = null
			var a_r = target_mecha.get("ai_ally_robo")
			var a_m = target_mecha.get("ai_ally_mecha")
			if a_r is Node3D and is_instance_valid(a_r) and a_r.get("combined_active") == true and float(a_r.get("hp")) > 0.0:
				ally = a_r
			elif a_m is Node3D and is_instance_valid(a_m) and a_m.get("form") == 2 and float(a_m.get("hp")) > 0.0:
				ally = a_m
			if ally != null:
				var d_cur := Vector2(target_mecha.global_position.x - global_position.x, target_mecha.global_position.z - global_position.z).length()
				var d_alt := Vector2(ally.global_position.x - global_position.x, ally.global_position.z - global_position.z).length()
				# Favor closer active robot or switch threat for natural 2v1 tank/flank dance!
				if d_alt < d_cur * 0.82 or randf() < 0.42:
					target_mecha = ally
	var tgt_pos := target_mecha.global_position
	var to_tgt := Vector3(tgt_pos.x - global_position.x, 0.0, tgt_pos.z - global_position.z)
	var dist := to_tgt.length()

	if not combat_ai_enabled or dist > 1250.0:
		if boss_state != BossState.IDLE:
			_enter_boss_state(BossState.IDLE, 2.0)
		_turn_toward_target(tgt_pos, 0.75, delta)
		_play_dragon_anim("AN_Dragon_Idle_Breath", 0.30, 1.0)
		return

	_state_timer += delta
	match boss_state:
		BossState.IDLE:
			_turn_toward_target(tgt_pos, 1.8, delta)
			_ai_attack_cd -= delta
			if not _roar_intro_done and dist < 380.0:
				_roar_intro_done = true
				_enter_boss_state(BossState.ROAR_INTRO, 2.40)
				return
			_ai_attack_cd -= delta * (_enrage_mult() - 1.0) # faster cadence when enraged
			_update_target_read(delta)
			if _is_enraged() and not _enrage_roared and _state_timer > 0.3:
				_enrage_roared = true
				_ai_attack_cd = 0.4
				_enter_boss_state(BossState.ROAR_INTRO, 1.6)
				return
			if dist > 165.0 and _state_timer > 0.85 and _combo_queue.is_empty() and _punish_window <= 0.0:
				# Long range: either close distance or pressure with a fireball
				if _ai_attack_cd <= 0.0 and dist < 420.0 and _recent_penalty(BossState.FIREBALL_SPIT) < 0.5 and randf() < 0.4:
					_start_attack(BossState.FIREBALL_SPIT)
				else:
					_start_walk(0, clampf((dist - 125.0) / 17.0, 1.6, 4.6))
				return
			if _ai_attack_cd <= 0.0 or _punish_window > 0.0:
				if _telegraph_delay > 0.0:
					_telegraph_delay -= delta # delayed telegraph: hold menacingly
					return
				_choose_boss_action(dist)
			elif _state_timer > 1.1 and dist < 165.0 and randf() < delta * 0.55:
				# Don't stand still between attacks: strafe or back off
				if dist < 80.0 and randf() < 0.6:
					_start_walk(2, randf_range(1.0, 1.6))
				else:
					_strafe_sign = -_strafe_sign if randf() < 0.5 else _strafe_sign
					_start_walk(1, randf_range(1.2, 2.0))

		BossState.ROAR_INTRO:
			_turn_toward_target(tgt_pos, 1.4, delta)
			if _state_timer >= _state_dur:
				_ai_attack_cd = 1.4 / _enrage_mult()
				_walk_mode = 0
				_enter_boss_state(BossState.WALK_STOMP if dist > 155.0 else BossState.IDLE, 2.8)

		BossState.WALK_STOMP:
			_turn_toward_target(tgt_pos, 2.2, delta)
			var fwd := (-global_transform.basis.z).normalized()
			# Stride dynamically along boulevard; keep respectful 92m kaiju combat spacing!
			var move_v := fwd * (18.0 if dist > 105.0 else 0.0)
			if _walk_mode == 1:
				move_v = fwd.cross(Vector3.UP).normalized() * 13.0 * _strafe_sign
			elif _walk_mode == 2:
				move_v = -fwd * (11.0 if dist < 150.0 else 0.0)
			if _is_enraged():
				move_v *= 1.25
			velocity.x = lerpf(velocity.x, move_v.x, clampf(delta * 5.0, 0.0, 1.0))
			velocity.z = lerpf(velocity.z, move_v.z, clampf(delta * 5.0, 0.0, 1.0))
			# Sync real 3D Footstep Dust + Asphalt Crater + Ground Quake to AN_Dragon_Walk_Stomp (1.6s loop: slams at 0.48 & 0.98!)
			var phase := fposmod(_state_timer / 1.60, 1.0)
			if _walk_phase_prev < 0.48 and phase >= 0.48:
				_trigger_dragon_footstep(true, 1.15)
			elif _walk_phase_prev > 0.80 and phase < 0.25:
				_trigger_dragon_footstep(false, 1.15)
			_walk_phase_prev = phase
			_update_target_read(delta)
			if _walk_mode != 0 and (_state_timer >= _state_dur or _punish_window > 0.0):
				_ai_attack_cd = minf(_ai_attack_cd, 0.35)
				_enter_boss_state(BossState.IDLE, 0.6)
				if _punish_window > 0.0:
					_choose_boss_action(dist)
			elif _walk_mode == 0 and (dist <= 118.0 or _state_timer >= _state_dur):
				velocity = Vector3.ZERO
				_ai_attack_cd = 0.0
				_enter_boss_state(BossState.IDLE, 0.4)
				_choose_boss_action(dist)

		BossState.FIRE_BREATH:
			# Turn gently during inhale; lock sweeping arc during sustained fire torrent!
			if _state_timer < 0.78:
				_turn_toward_target(tgt_pos, 2.6 * _enrage_mult(), delta)
			var mp := _get_dragon_muzzle_pose()
			var origin: Vector3 = mp["origin"]
			var jaw_dir: Vector3 = mp["dir"]
			var aim_h := _get_target_aim_heights()
			var tgt_chest := tgt_pos + Vector3(0.0, aim_h.x, 0.0)
			var beam_len := _compute_clamped_fire_len(origin, tgt_chest, clampf(origin.distance_to(tgt_chest) + 14.0, 62.0, 195.0))
			if _state_timer < 0.78:
				# Charge inhale telegraph
				var ch_frac := clampf(_state_timer / 0.78, 0.0, 1.0)
				_ai_charge_timer = maxf(0.0, 0.78 - _state_timer)
				boss_attack_warning.emit(true, _ai_charge_timer)
				_set_fire_breath_visual(0.0, ch_frac, origin, jaw_dir, beam_len)
				if _ai_laser_sight != null:
					_ai_laser_sight.visible = true
					_ai_laser_sight.global_position = origin.lerp(tgt_chest, 0.5)
					_ai_laser_sight.look_at(tgt_chest, Vector3.UP)
					_ai_laser_sight.rotate_object_local(Vector3.RIGHT, PI * 0.5)
					var w := 0.9 + 0.55 * sin(_time * 34.0)
					_ai_laser_sight.scale = Vector3(w, origin.distance_to(tgt_chest), w)
			elif _state_timer < 2.42:
				# FULL SWEEPING VOLUMETRIC 3D INFERNO BREATH!!
				if _ai_laser_sight != null:
					_ai_laser_sight.visible = false
				if _ai_charge_timer > 0.0:
					_ai_charge_timer = 0.0
					boss_attack_warning.emit(false, 0.0)
				var env_in := clampf((_state_timer - 0.78) / 0.16, 0.0, 1.0)
				var env_out := clampf((2.42 - _state_timer) / 0.22, 0.0, 1.0)
				var fire_lvl := minf(env_in, env_out)
				# Blend slightly toward target elevation so sweeping breath scorches Robo cleanly!
				var to_chest_dir := (tgt_chest - origin).normalized()
				var aim_dir := Vector3(jaw_dir.x, lerpf(jaw_dir.y, to_chest_dir.y, 0.45), jaw_dir.z).normalized()
				_set_fire_breath_visual(fire_lvl, 1.0, origin, aim_dir, beam_len)
				_fire_puff_cd -= delta
				if _fire_puff_cd <= 0.0:
					_fire_puff_cd = 0.055
					_emit_fire_breath_stream_vfx(origin, aim_dir, beam_len)
				# Two sizzling damage pulses during the sweeping fire pass (requires frontal cone — flanking behind dodges!)
				var to_t_flat := Vector3(tgt_pos.x - global_position.x, 0.0, tgt_pos.z - global_position.z)
				var dragon_fwd := Vector3(-global_transform.basis.z.x, 0.0, -global_transform.basis.z.z).normalized()
				var in_fire_cone := (to_t_flat.length_squared() < 4.0) or (dragon_fwd.dot(to_t_flat.normalized()) > 0.35)
				if _fire_hit_stage == 0 and _state_timer >= 1.18:
					_fire_hit_stage = 1
					if dist < 245.0 and in_fire_cone:
						boss_fired_plasma.emit(480.0, origin)
						_spawn_dragon_pyro_burst(tgt_chest, 6, 12, 1.15)
				elif _fire_hit_stage == 1 and _state_timer >= 1.92:
					_fire_hit_stage = 2
					if dist < 245.0 and in_fire_cone:
						boss_fired_plasma.emit(480.0, origin)
						_spawn_dragon_pyro_burst(tgt_chest, 6, 12, 1.15)
			else:
				_set_fire_breath_visual(0.0, clampf((3.05 - _state_timer) / 0.63, 0.0, 1.0) * 0.4, origin, jaw_dir, beam_len)
			if _state_timer >= _state_dur:
				_finish_attack(4.2, 1.8)

		BossState.FIREBALL_SPIT:
			_turn_toward_target(tgt_pos, 3.0, delta)
			var mp2 := _get_dragon_muzzle_pose()
			var origin2: Vector3 = mp2["origin"]
			var tgt_c2 := tgt_pos + Vector3(0.0, _get_target_aim_heights().x, 0.0)
			if _feint_active and _state_timer >= 0.42:
				_do_feint_cancel()
				return
			if _state_timer < 0.70:
				_ai_charge_timer = maxf(0.0, 0.70 - _state_timer)
				boss_attack_warning.emit(true, _ai_charge_timer)
				_set_fire_breath_visual(0.0, clampf(_state_timer / 0.70, 0.0, 1.0), origin2, mp2["dir"], 60.0)
			elif not _fireball_launched:
				_fireball_launched = true
				_ai_charge_timer = 0.0
				boss_attack_warning.emit(false, 0.0)
				_set_fire_breath_visual(0.0, 0.0, origin2, mp2["dir"], 60.0)
				_fire_dragon_magma_fireball(origin2, tgt_c2)
			if _state_timer >= _state_dur:
				_finish_attack(4.4, 1.6)

		BossState.CLAW_SLASH:
			_turn_toward_target(tgt_pos, 3.2, delta)
			if _feint_active and _state_timer >= 0.38:
				_do_feint_cancel()
				return
			if _state_timer < 0.62:
				_ai_charge_timer = maxf(0.0, 0.62 - _state_timer)
				boss_attack_warning.emit(true, _ai_charge_timer)
			elif not _claw_hit_done:
				_claw_hit_done = true
				_ai_charge_timer = 0.0
				boss_attack_warning.emit(false, 0.0)
				var hit_pt := to_global(Vector3(-8.0, 36.0, -34.0))
				_spawn_dragon_pyro_burst(hit_pt, 6, 14, 1.2)
				boss_stomp_quake.emit(hit_pt, 1.45)
				if dist < 135.0:
					boss_fired_plasma.emit(680.0, hit_pt)
			if _state_timer >= _state_dur:
				_finish_attack(3.8, 1.4)

		BossState.HIT_STAGGER:
			if _state_timer >= _state_dur:
				_combo_queue.clear()
				_ai_attack_cd = 1.6 / _enrage_mult()
				_enter_boss_state(BossState.IDLE, 1.2)
				# Recover by creating space before re-engaging
				if dist < 110.0 and randf() < 0.55:
					_start_walk(2, 1.3)


# ================= SMART UTILITY-AI BRAIN =================
func _is_enraged() -> bool:
	return max_hp > 0.0 and hp / max_hp < 0.4


func _enrage_mult() -> float:
	return 1.45 if _is_enraged() else 1.0


func _target_airborne() -> bool:
	if not is_instance_valid(target_mecha):
		return false
	if target_mecha.get("_is_airborne") != null:
		return bool(target_mecha.get("_is_airborne"))
	return target_mecha.global_position.y > global_position.y + 6.0


func _target_attacking() -> bool:
	if not is_instance_valid(target_mecha):
		return false
	var cat = target_mecha.get("_combat_anim_t")
	if cat != null and float(cat) > 0.0:
		return true
	var crt = target_mecha.get("_combo_reset_t")
	return crt != null and float(crt) > 0.0


func _update_target_read(delta: float) -> void:
	## Detect target whiffs: it was attacking, stopped, and we were not hurt recently -> punish window
	_punish_window = maxf(0.0, _punish_window - delta)
	var atk := _target_attacking()
	if _tgt_atk_prev and not atk and _time - _last_dmg_time > 0.9:
		_punish_window = 0.9
	_tgt_atk_prev = atk


func _recent_penalty(st: int) -> float:
	var p := 0.0
	for i in _recent_atks.size():
		if _recent_atks[i] == st:
			p += 0.35 + 0.25 * float(i) / maxf(1.0, float(_recent_atks.size()))
	return p


func _score_attack(st: int, dist: float, facing: float) -> float:
	var guard := _is_target_guarding()
	var air := _target_airborne()
	var s := 0.0
	match st:
		BossState.CLAW_SLASH:
			if dist > 135.0:
				return -1.0
			s = 1.3 - dist / 160.0
			if guard: s += 0.45 # heavy claw breaks guard pressure
			if air: s -= 0.5
			if _punish_window > 0.0: s += 0.9
		BossState.FIRE_BREATH:
			if dist > 245.0:
				return -1.0
			s = 0.9 + (0.3 if dist > 90.0 else 0.0)
			if guard: s -= 0.6
			if air: s += 0.35 # sweeping torrent covers jump arc
			if facing < 0.3: s -= 0.4
			if _target_attacking(): s += 0.25
		BossState.FIREBALL_SPIT:
			s = 0.6 + clampf(dist / 300.0, 0.0, 0.8)
			if guard: s -= 0.3
			if air: s += 0.2
			if _punish_window > 0.0: s += 0.3
	s -= _recent_penalty(st)
	if _is_enraged(): s += 0.15
	return s + randf() * 0.35


func _choose_boss_action(dist: float) -> void:
	if not is_instance_valid(target_mecha):
		return
	if not _combo_queue.is_empty():
		var next_st: int = _combo_queue.pop_front()
		# Range-validate queued combo hits so Boss never slashes empty air if Robo dodged back!
		if next_st == BossState.CLAW_SLASH and dist > 135.0:
			if dist < 235.0:
				next_st = BossState.FIRE_BREATH
			elif dist < 420.0:
				next_st = BossState.FIREBALL_SPIT
			else:
				_combo_queue.clear()
				_start_walk(0, clampf((dist - 125.0) / 17.0, 1.4, 3.8))
				return
		elif next_st == BossState.FIRE_BREATH and dist > 245.0:
			next_st = BossState.FIREBALL_SPIT
		_start_attack(next_st)
		return
	var to_t := Vector3(target_mecha.global_position.x - global_position.x, 0.0, target_mecha.global_position.z - global_position.z)
	var fwd := Vector3(-global_transform.basis.z.x, 0.0, -global_transform.basis.z.z).normalized()
	var facing := fwd.dot(to_t.normalized()) if to_t.length_squared() > 1.0 else 1.0
	# Repositioning is also a scored option (never stand still)
	var best := -1
	var best_s := 0.15
	for st in [BossState.CLAW_SLASH, BossState.FIRE_BREATH, BossState.FIREBALL_SPIT]:
		var sc := _score_attack(st, dist, facing)
		if sc > best_s:
			best_s = sc
			best = st
	if best < 0 or (dist < 60.0 and _punish_window <= 0.0 and randf() < 0.35):
		_start_walk(2 if dist < 90.0 else 1, randf_range(1.0, 1.6))
		return
	# Build 2-3 hit combo strings (more often when enraged / punishing)
	# Note: use `.assign(...)` for typed Array[int] `_combo_queue` (bare literal throws GDScript runtime error!)
	var combo_ch := 0.3 + (0.25 if _is_enraged() else 0.0) + (0.2 if _punish_window > 0.0 else 0.0)
	if randf() < combo_ch:
		if best == BossState.CLAW_SLASH:
			if randf() < 0.5:
				_combo_queue.assign([BossState.FIREBALL_SPIT])
			else:
				_combo_queue.assign([BossState.FIRE_BREATH])
		elif best == BossState.FIREBALL_SPIT:
			if dist < 130.0:
				_combo_queue.assign([BossState.FIREBALL_SPIT, BossState.CLAW_SLASH])
			else:
				_combo_queue.assign([BossState.FIREBALL_SPIT])
		else:
			if dist < 120.0:
				_combo_queue.assign([BossState.CLAW_SLASH])
			else:
				_combo_queue.assign([BossState.FIREBALL_SPIT])
		if _is_enraged() and _combo_queue.size() < 2 and randf() < 0.5:
			_combo_queue.append(BossState.FIREBALL_SPIT)
	# Feints & delayed telegraphs keep the Robo guessing (not while punishing)
	_feint_active = false
	if _punish_window <= 0.0 and best != BossState.FIRE_BREATH and randf() < 0.15:
		_feint_active = true
	_start_attack(best)


func _start_attack(st: int) -> void:
	_punish_window = 0.0
	_recent_atks.push_front(st)
	if _recent_atks.size() > 4:
		_recent_atks.resize(4)
	_attack_cycle_idx += 1
	var feint := _feint_active
	match st:
		BossState.CLAW_SLASH:
			_enter_boss_state(BossState.CLAW_SLASH, 1.80)
		BossState.FIRE_BREATH:
			_enter_boss_state(BossState.FIRE_BREATH, 3.05)
		_:
			_enter_boss_state(BossState.FIREBALL_SPIT, 1.65)
	_feint_active = feint and st != BossState.FIRE_BREATH


func _start_walk(mode: int, dur: float) -> void:
	_walk_mode = mode
	_enter_boss_state(BossState.WALK_STOMP, dur)


func _do_feint_cancel() -> void:
	## Abort the wind-up (telegraph ends cleanly) then strike for real at a range-appropriate skill!
	var real_st := boss_state
	_feint_active = false
	var d := 999.0
	if is_instance_valid(target_mecha):
		d = Vector2(target_mecha.global_position.x - global_position.x, target_mecha.global_position.z - global_position.z).length()
	var follow := BossState.FIREBALL_SPIT
	if real_st == BossState.FIREBALL_SPIT:
		follow = BossState.CLAW_SLASH if d < 130.0 else (BossState.FIRE_BREATH if d < 235.0 else BossState.FIREBALL_SPIT)
	_combo_queue.push_front(follow)
	_ai_attack_cd = 0.0
	_enter_boss_state(BossState.IDLE, 0.5)
	_telegraph_delay = randf_range(0.25, 0.55)


func _finish_attack(base_cd: float, idle_dur: float) -> void:
	_feint_active = false
	if not _combo_queue.is_empty():
		_ai_attack_cd = 0.0
		_telegraph_delay = randf_range(0.05, 0.25) / _enrage_mult()
		_enter_boss_state(BossState.IDLE, 0.3)
		return
	_ai_attack_cd = base_cd * randf_range(0.7, 1.0) / _enrage_mult()
	# Occasionally delay the next telegraph to break rhythm
	_telegraph_delay = randf_range(0.3, 0.9) if randf() < 0.2 else 0.0
	_enter_boss_state(BossState.IDLE, idle_dur / _enrage_mult())


func _set_fire_breath_visual(fire_amt: float, throat_amt: float, origin: Vector3, dir_w: Vector3, beam_len: float = 135.0) -> void:
	if _fire_root == null:
		return
	_fire_active_amt = fire_amt
	_fire_beam_len = beam_len
	var show_any := (fire_amt > 0.01 or throat_amt > 0.01) and entity_enabled
	_fire_root.visible = show_any
	if not show_any:
		_fire_jaw_light.light_energy = 0.0
		_fire_jaw_light.visible = false
		_fire_impact_light.light_energy = 0.0
		_fire_impact_light.visible = false
		return
	var safe_dir := dir_w.normalized() if dir_w.length_squared() > 0.0001 else (-global_transform.basis.z).normalized()
	_fire_root.global_position = origin
	var up_v := Vector3.UP if absf(safe_dir.y) < 0.96 else Vector3.RIGHT
	_fire_root.look_at(origin + safe_dir * 20.0, up_v)

	# Align inner & outer roaring flame jets from Z=0 (jaws) out to Z=-beam_len (target!)
	var cur_len := maxf(12.0, beam_len * clampf(fire_amt * 1.35, 0.0, 1.0))
	_fire_core_mi.visible = fire_amt > 0.01
	_fire_outer_mi.visible = fire_amt > 0.01
	if fire_amt > 0.01:
		var wid := 0.72 + 0.34 * fire_amt + 0.06 * sin(_time * 36.0)
		_fire_core_mi.position = Vector3(0.0, 0.0, -cur_len * 0.5)
		_fire_core_mi.scale = Vector3(wid, cur_len, wid)
		_fire_outer_mi.position = Vector3(0.0, 0.0, -cur_len * 0.5)
		_fire_outer_mi.scale = Vector3(wid * 1.08, cur_len * 1.03, wid * 1.08)
		_fire_core_mat.set_shader_parameter("fade_alpha", fire_amt)
		_fire_outer_mat.set_shader_parameter("fade_alpha", fire_amt * 0.76)

	# Compact throat furnace soft-halo starburst nested inside open jaws (never hides snout/eyes!)
	_fire_throat_mi.visible = throat_amt > 0.01
	var th_sc := (0.60 + 0.48 * throat_amt + 0.14 * fire_amt) * (1.0 + 0.08 * sin(_time * 42.0))
	_fire_throat_mi.scale = Vector3.ONE * th_sc
	_fire_throat_mat.set_shader_parameter("fade_alpha", clampf(maxf(throat_amt, fire_amt) * 0.85, 0.0, 1.0))

	# Dynamic fiery illumination bathing dragon fangs & Megalo Boulevard!
	var flick := 0.88 + 0.18 * sin(_time * 46.0)
	var j_en := (5.0 * throat_amt + 12.5 * fire_amt) * flick
	_fire_jaw_light.light_energy = j_en
	_fire_jaw_light.visible = (j_en > 0.02)
	_fire_impact_light.position = Vector3(0.0, 0.0, -cur_len * 0.90)
	var i_en := 14.0 * fire_amt * flick
	_fire_impact_light.light_energy = i_en
	_fire_impact_light.visible = (i_en > 0.02)


func _get_target_aim_heights() -> Vector2:
	## Returns Vector2(chest_y, shield_fwd_dist) tuned for 45m Dekaranger Robo vs 88.5m DekaBase Robo!
	if is_instance_valid(target_mecha) and target_mecha is DekarangerRoboController:
		return Vector2(24.0, 18.0)
	return Vector2(44.0, 32.0)


func _is_target_guarding() -> bool:
	return is_instance_valid(target_mecha) and bool(target_mecha.get("_guard_active"))


func _compute_clamped_fire_len(origin: Vector3, fallback_tgt: Vector3, requested_len: float) -> float:
	## Stops roaring fire breath cleanly at Mecha's Kinetic Guard face (45m & 88.5m accurate — never pierces shield!)
	if _is_target_guarding():
		var ah := _get_target_aim_heights()
		var sh_pos: Vector3 = target_mecha.global_position - target_mecha.global_transform.basis.z * ah.y + Vector3(0.0, ah.x + 2.0, 0.0)
		return maxf(18.0, minf(requested_len, origin.distance_to(sh_pos)))
	return clampf(requested_len, 24.0, maxf(68.0, origin.distance_to(fallback_tgt) + 8.0))


func _emit_fire_breath_stream_vfx(origin: Vector3, aim_dir: Vector3, beam_len: float) -> void:
	if _mm_pyro == null:
		return
	var side_a := aim_dir.cross(Vector3.UP).normalized()
	if side_a.length_squared() < 0.01:
		side_a = Vector3.RIGHT
	var up_a := side_a.cross(aim_dir).normalized()
	var hit_shield := _is_target_guarding()
	# Spawn organic turbulent flame puffs cleanly into GPU MultiMesh pool (0 scene-tree allocs!)
	var fracs: Array[float] = [0.34, 0.66, 0.94]
	for frac: float in fracs:
		if _vfx_pyro_list.size() >= 38:
			break
		var spread: float = (2.2 + frac * 10.5)
		var off: Vector3 = side_a * randf_range(-spread, spread) + up_a * randf_range(-spread * 0.85, spread * 0.72)
		var pos_w := origin + aim_dir * (beam_len * frac) + off
		var s0: float = randf_range(0.65, 1.05) * (0.68 + frac * 0.90)
		var vel: Vector3
		if hit_shield and frac > 0.80:
			var rad_d: Vector3 = (side_a * randf_range(-1.0, 1.0) + up_a * randf_range(-0.75, 1.0)).normalized()
			vel = rad_d * randf_range(22.0, 42.0) - aim_dir * randf_range(6.0, 14.0)
		else:
			vel = aim_dir * randf_range(38.0, 68.0) * (1.0 - frac * 0.45) + Vector3(randf_range(-9.0, 9.0), randf_range(-4.5, 9.5), randf_range(-9.0, 9.0))
		_vfx_pyro_list.append({
			"pos": pos_w, "rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": vel, "age": 0.0, "life": randf_range(0.55, 1.05), "s0": s0, "s1": s0 * randf_range(1.75, 2.35),
		})

	for _k in 6:
		if _vfx_sparks.size() >= 56:
			break
		var d_along := randf_range(0.08, 0.98)
		var sp_off := side_a * randf_range(-8.5, 8.5) + up_a * randf_range(-7.5, 7.5)
		var spos := origin + aim_dir * (beam_len * d_along) + sp_off
		var sv: Vector3
		if hit_shield and d_along > 0.78:
			sv = (side_a * randf_range(-1.0, 1.0) + up_a * randf_range(-0.8, 1.0)).normalized() * randf_range(48.0, 92.0) - aim_dir * randf_range(14.0, 32.0)
		else:
			sv = aim_dir * randf_range(68.0, 128.0) + side_a * randf_range(-28.0, 28.0) + Vector3(0.0, randf_range(-12.0, 24.0), 0.0)
		_vfx_sparks.append({"pos": spos, "vel": sv, "age": 0.0, "life": randf_range(0.32, 0.68)})


func _trigger_dragon_footstep(is_left: bool, intensity: float = 1.15) -> void:
	## 82m Kaiju Dragon Footstep Slam: GPU-Pooled Volumetric Sunlit Dust Ring + Scorched Asphalt Crater + Megalo City Earthquake!
	var foot_w := _get_dragon_bone_world(_b_foot_l if is_left else _b_foot_r, Vector3(12.0 if is_left else -12.0, 0.5, 0.0))
	foot_w.y = 0.85
	boss_stomp_quake.emit(foot_w, intensity)
	if _mm_dust == null:
		return
	var pc := clampi(int(round(8.0 * intensity)), 6, 10)
	var fwd_b := (-global_transform.basis.z).normalized()
	var right_b := global_transform.basis.x.normalized()
	var crater_w := foot_w + fwd_b * 7.5
	var out_side := right_b * (-1.0 if is_left else 1.0)
	for i in pc:
		if _vfx_dust_list.size() >= 28:
			break
		var u_arc := float(i) / float(max(1, pc - 1))
		var theta := lerpf(-1.95, 1.95, u_arc) + randf_range(-0.14, 0.14)
		var dir_xz := (out_side * cos(theta) + fwd_b * sin(theta)).normalized()
		var rad := randf_range(6.8, 10.8) * clampf(intensity, 0.85, 1.12)
		var pos_w := Vector3(crater_w.x + dir_xz.x * rad, randf_range(0.65, 1.9), crater_w.z + dir_xz.z * rad)
		var s0 := randf_range(0.70, 1.10) * clampf(intensity, 0.85, 1.15)
		var vel := Vector3(dir_xz.x * randf_range(6.5, 12.0) * intensity, randf_range(1.6, 3.8) * intensity, dir_xz.z * randf_range(6.5, 12.0) * intensity)
		_vfx_dust_list.append({
			"pos": pos_w, "rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": vel, "age": 0.0, "life": randf_range(1.0, 1.65), "s0": s0, "s1": s0 * randf_range(1.55, 1.95),
		})

	# Pre-allocated Asphalt Crater Ring Buffer (0 add_child/queue_free!)
	if not _scuff_pool.is_empty():
		var sc := _scuff_pool[_scuff_pool_idx]
		_scuff_pool_idx = (_scuff_pool_idx + 1) % _scuff_pool.size()
		sc.visible = true
		sc.global_position = Vector3(crater_w.x, 0.28, crater_w.z)
		sc.rotation = Vector3(-PI * 0.5, rotation.y + randf_range(-0.2, 0.2), 0.0)
		sc.scale = Vector3.ONE * (1.12 + intensity * 0.16)
		var replaced := false
		for cd in _vfx_scuffs:
			if cd["node"] == sc:
				cd["age"] = 0.0; cd["life"] = 12.0; replaced = true; break
		if not replaced:
			_vfx_scuffs.append({"node": sc, "age": 0.0, "life": 12.0})


func _spawn_dragon_pyro_burst(center_w: Vector3, puff_n: int, spark_n: int, sc_mult: float = 1.0) -> void:
	if _mm_pyro == null:
		return
	for _i in puff_n:
		if _vfx_pyro_list.size() >= 38:
			break
		var off := Vector3(randf_range(-5.5, 5.5), randf_range(-4.0, 5.5), randf_range(-5.5, 5.5)) * sc_mult
		var s0 := randf_range(0.75, 1.30) * sc_mult
		var vel := off.normalized() * randf_range(8.0, 18.0) + Vector3(0.0, randf_range(6.0, 14.0), 0.0)
		_vfx_pyro_list.append({
			"pos": center_w + off, "rot": Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU)),
			"vel": vel, "age": 0.0, "life": randf_range(0.75, 1.35), "s0": s0, "s1": s0 * randf_range(1.65, 2.25),
		})

	for _k in spark_n:
		if _vfx_sparks.size() >= 56:
			break
		var spos := center_w + Vector3(randf_range(-6.0, 6.0), randf_range(-4.0, 6.0), randf_range(-6.0, 6.0)) * sc_mult
		var sv := Vector3(randf_range(-48.0, 48.0), randf_range(14.0, 56.0), randf_range(-48.0, 48.0)) * sc_mult
		_vfx_sparks.append({"pos": spos, "vel": sv, "age": 0.0, "life": randf_range(0.45, 0.85)})


func _ensure_fireball_pool() -> void:
	if not _fireball_pool.is_empty() or get_parent() == null:
		return
	var sp := SphereMesh.new(); sp.radius = 5.4; sp.height = 10.8; sp.radial_segments = 16; sp.rings = 10
	var sp2 := SphereMesh.new(); sp2.radius = 7.4; sp2.height = 14.8; sp2.radial_segments = 14; sp2.rings = 8
	# Dedicated always-visible fireball core material (never zeroed by breath-idle _fire_throat_mat fade_alpha=0.0!)
	var fb_core_mat := ShaderMaterial.new()
	fb_core_mat.shader = SH_SPARK
	fb_core_mat.set_shader_parameter("core_color", Color(1.0, 0.99, 0.80, 1.0))
	fb_core_mat.set_shader_parameter("tail_color", Color(1.0, 0.36, 0.02, 1.0))
	fb_core_mat.set_shader_parameter("hdr_energy", 5.8)
	fb_core_mat.set_shader_parameter("radial_fresnel", 2.4)
	fb_core_mat.set_shader_parameter("fade_alpha", 1.0)
	for _i in 3:
		var orb := Node3D.new()
		orb.visible = false
		get_parent().add_child(orb)
		var core_mi := MeshInstance3D.new()
		core_mi.mesh = sp; core_mi.material_override = fb_core_mat
		core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		orb.add_child(core_mi)
		var pyro_mi := MeshInstance3D.new()
		pyro_mi.mesh = sp2; pyro_mi.material_override = _vfx_mat_pyro
		pyro_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pyro_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		orb.add_child(pyro_mi)
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.48, 0.10); fl.light_energy = 11.0; fl.omni_range = 48.0; fl.shadow_enabled = false
		fl.visible = false
		orb.add_child(fl)
		_fireball_pool.append({"orb": orb, "light": fl, "active": false, "t": 0.0, "p0": Vector3.ZERO, "p1": Vector3.ZERO})


func _fire_dragon_magma_fireball(origin: Vector3, tgt: Vector3) -> void:
	if not entity_enabled or get_parent() == null:
		return
	_ensure_fireball_pool()
	if _fireball_pool.is_empty():
		return
	var fb: Dictionary = _fireball_pool[_fireball_cursor]
	_fireball_cursor = (_fireball_cursor + 1) % _fireball_pool.size()
	var orb: Node3D = fb["orb"]
	if not is_instance_valid(orb):
		return
	orb.global_position = origin
	orb.visible = true
	(fb["light"] as OmniLight3D).visible = true
	fb["active"] = true
	fb["t"] = 0.0
	fb["p0"] = origin
	fb["p1"] = tgt
	_spawn_dragon_pyro_burst(origin, 4, 8, 0.9)


func _step_puff_multimesh(list: Array[Dictionary], mmi: MultiMeshInstance3D, delta: float) -> void:
	if mmi == null:
		return
	var mm := mmi.multimesh
	var write_idx := 0
	for i in list.size():
		var d: Dictionary = list[i]
		var age := float(d["age"]) + delta
		var life := float(d["life"])
		if age >= life:
			continue
		d["age"] = age
		var frac := age / life
		var v: Vector3 = d["vel"]
		var p: Vector3 = (d["pos"] as Vector3) + v * delta
		d["pos"] = p
		d["vel"] = v * maxf(0.0, 1.0 - delta * 1.9) + Vector3(0.0, 5.5 * delta, 0.0)
		var rot: Vector3 = d["rot"]
		rot.y += delta * 0.75
		d["rot"] = rot
		var sc := lerpf(float(d["s0"]), float(d["s1"]), sqrt(frac)) * (1.0 - 0.35 * maxf(0.0, frac - 0.65) / 0.35)
		mm.set_instance_transform(write_idx, Transform3D(Basis.from_euler(rot).scaled(Vector3.ONE * sc), p))
		if write_idx != i:
			list[write_idx] = d
		write_idx += 1
	if write_idx < list.size():
		list.resize(write_idx)
	mm.visible_instance_count = write_idx
	mmi.visible = (write_idx > 0) and visible


func _step_dragon_vfx_pools(delta: float) -> void:
	_step_puff_multimesh(_vfx_pyro_list, _mm_pyro, delta)
	_step_puff_multimesh(_vfx_dust_list, _mm_dust, delta)

	if _mm_sparks != null:
		var smm := _mm_sparks.multimesh
		var s_write := 0
		for j in _vfx_sparks.size():
			var sd: Dictionary = _vfx_sparks[j]
			var sage := float(sd["age"]) + delta
			var slife := float(sd["life"])
			if sage >= slife:
				continue
			sd["age"] = sage
			var sv: Vector3 = sd["vel"]
			var sp: Vector3 = (sd["pos"] as Vector3) + sv * delta
			sv.y -= 32.0 * delta
			sd["pos"] = sp
			sd["vel"] = sv
			var b := Basis.IDENTITY
			if sv.length_squared() > 0.2:
				var vn := sv.normalized()
				var up_s := Vector3.UP if absf(vn.y) < 0.94 else Vector3.RIGHT
				b = Basis.looking_at(vn, up_s) * Basis(Vector3.RIGHT, PI * 0.5)
			smm.set_instance_transform(s_write, Transform3D(b, sp))
			if s_write != j:
				_vfx_sparks[s_write] = sd
			s_write += 1
		if s_write < _vfx_sparks.size():
			_vfx_sparks.resize(s_write)
		smm.visible_instance_count = s_write
		_mm_sparks.visible = (s_write > 0) and visible

	var k := _vfx_scuffs.size() - 1
	while k >= 0:
		var cd: Dictionary = _vfx_scuffs[k]
		cd["age"] = float(cd["age"]) + delta
		var cmi: MeshInstance3D = cd["node"]
		if not is_instance_valid(cmi) or float(cd["age"]) >= float(cd["life"]):
			if is_instance_valid(cmi):
				cmi.visible = false
			_vfx_scuffs.remove_at(k)
		k -= 1


func _refresh_locked_fire_breath(delta: float) -> void:
	if _fire_active_amt > 0.01:
		var mp := _get_dragon_muzzle_pose()
		var origin: Vector3 = mp["origin"]
		var aim_dir: Vector3 = mp["dir"]
		var clamped_len := _fire_beam_len
		if is_instance_valid(target_mecha):
			var ah_l := _get_target_aim_heights()
			var tgt_pt := (target_mecha.global_position - target_mecha.global_transform.basis.z * ah_l.y + Vector3(0.0, ah_l.x + 2.0, 0.0)) if _is_target_guarding() else (target_mecha.global_position + Vector3(0.0, ah_l.x, 0.0))
			aim_dir = aim_dir.lerp((tgt_pt - origin).normalized(), 0.78).normalized()
			clamped_len = _compute_clamped_fire_len(origin, tgt_pt, _fire_beam_len)
		_set_fire_breath_visual(_fire_active_amt, 1.0, origin, aim_dir, clamped_len)
		_fire_puff_cd -= delta
		if _fire_puff_cd <= 0.0:
			_fire_puff_cd = 0.06
			_emit_fire_breath_stream_vfx(origin, aim_dir, clamped_len)


func force_telegraph_for_qa() -> void:
	combat_ai_enabled = true
	_ai_attack_cd = 0.0
	if _dragon_loaded:
		_enter_boss_state(BossState.FIRE_BREATH, 3.05)
		_state_timer = 0.28
		_ai_charge_timer = 0.50
	else:
		_ai_charge_timer = 1.2


func qa_set_dragon_showcase(anim_prefix: String, seek_s: float, with_fire: bool, with_stomp_dust: bool, yaw_deg: float = 180.0, beam_len: float = 135.0) -> void:
	## Deterministic zero-blend QA showcase pose & VFX lock for live Godot 4.8 Vulkan verification!
	_qa_pose_locked = true
	combat_ai_enabled = false
	rotation = Vector3(0.0, deg_to_rad(yaw_deg), 0.0)
	if _dragon_anim != null:
		var an := GlbLoaderUtil.resolve_anim_name(_dragon_anim, anim_prefix)
		if an != &"":
			_dragon_anim.stop(true)
			_dragon_anim.play(an, 0.0)
			_dragon_anim.seek(seek_s, true)
			_dragon_anim.advance(0.0)
			_dragon_anim.speed_scale = 0.0
	if with_fire:
		var mp := _get_dragon_muzzle_pose()
		var origin: Vector3 = mp["origin"]
		var aim_dir: Vector3 = mp["dir"]
		var clamped_len := beam_len
		if is_instance_valid(target_mecha):
			var ah_l := _get_target_aim_heights()
			var tgt_pt := (target_mecha.global_position - target_mecha.global_transform.basis.z * ah_l.y + Vector3(0.0, ah_l.x + 2.0, 0.0)) if _is_target_guarding() else (target_mecha.global_position + Vector3(0.0, ah_l.x, 0.0))
			aim_dir = aim_dir.lerp((tgt_pt - origin).normalized(), 0.78).normalized()
			clamped_len = _compute_clamped_fire_len(origin, tgt_pt, beam_len)
		_set_fire_breath_visual(1.0, 1.0, origin, aim_dir, clamped_len)
		# Pre-populate roaring stream clouds & sparks so single-frame Vulkan capture looks alive!
		for _step in 5:
			_emit_fire_breath_stream_vfx(origin, aim_dir, clamped_len)
			_step_dragon_vfx_pools(0.06)
	else:
		_set_fire_breath_visual(0.0, 0.0, Vector3.ZERO, Vector3.FORWARD)
	if with_stomp_dust:
		# Spawn hollow dust collar & dark asphalt crater cleanly around the planted RIGHT stomp foot while left claw is lifted 10.5m!
		_trigger_dragon_footstep(false, 1.25)
		for _s in 3:
			_step_dragon_vfx_pools(0.06)
