class_name MegaloCityBuilder
extends Node3D
## Photorealistic, 60-FPS GPU-Instanced Megalo City 3D World Builder (Tokusou Sentai Dekaranger canon!)
## Uses Blender modular GLB kits (megalo_city_buildings.glb & megalo_city_props.glb) + 2K PBR textures +
## custom Tokusatsu shaders + Jolt Physics colliders (Layer 1 buildings/ground, Layer 16 human street props).

const GLB_BUILDINGS := "res://assets/models/city/megalo_city_buildings.glb"
const GLB_PROPS     := "res://assets/models/city/megalo_city_props.glb"
const GLB_TERRAIN   := "res://assets/models/city/megalo_city_terrain.glb"

const SH_BLDG   := preload("res://shaders/megalo_building.gdshader")
const SH_WATER  := preload("res://shaders/megalo_water.gdshader")
const SH_ROAD   := preload("res://shaders/megalo_road.gdshader")
const SH_GROUND := preload("res://shaders/megalo_ground.gdshader")
const SH_BEAM    := preload("res://shaders/searchlight_beam.gdshader")
const SH_POOL    := preload("res://shaders/light_pool.gdshader")
const SH_FOLIAGE := preload("res://shaders/megalo_foliage.gdshader")
const SH_HORIZON := preload("res://shaders/megalo_horizon_ridge.gdshader")

const TEX_DIR := "res://assets/textures/city/"

# Sculpted Park Hill specifications matching tools/build_megalo_terrain_and_details.py 1:1
# [mesh_name, center_x, center_z, w, d, base_h, peak_h, seed, rot_y]
const HILL_SPECS := [
	["Terrain_ParkHill_West",       -83.0, 15.0,  38.0, 102.0, 1.45, 6.2, 1.3, PI],
	["Terrain_ParkHill_East",       110.0, 15.0,  38.0, 102.0, 1.45, 5.8, 3.7, PI],
	["Terrain_ParkHill_South",        0.0, 83.0, 202.0,  34.0, 1.35, 5.4, 6.1, 0.0],
	["Terrain_ParkHill_Waterfront", 153.0, 13.0,  42.0,  92.0, 1.20, 4.8, 8.9, PI],
]

var _bldg_shader_mats: Array[ShaderMaterial] = []
var _road_shader_mats: Array[ShaderMaterial] = []
var _foliage_shader_mats: Array[ShaderMaterial] = []
var _horizon_ridge_mat: ShaderMaterial
var _rooftop_sign_mat: ShaderMaterial
var _far_shore_lit_mat: StandardMaterial3D
var _shuto_sign_mat: StandardMaterial3D
var _bridge_bead_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _lamp_glow_mat: StandardMaterial3D
var _vending_glow_mat: StandardMaterial3D
var _beacon_mat: StandardMaterial3D
var _patrol_sirens: Array[StandardMaterial3D] = []
var _bridge_light_mat: StandardMaterial3D
var _night_fx_root: Node3D
var _hq_pad_night_lights: Array[OmniLight3D] = []
var _searchlights: Array[Node3D] = []
var _beacon_halo_mmi: MultiMeshInstance3D
var _beacon_halo_mat: ShaderMaterial
var _traffic_cars_mmi: MultiMeshInstance3D
var _traffic_vans_mmi: MultiMeshInstance3D
var _traffic_shad_mmi: MultiMeshInstance3D
var _traffic_head_mmi: MultiMeshInstance3D
var _traffic_tail_mmi: MultiMeshInstance3D
var _traffic_head_mat: StandardMaterial3D
var _traffic_tail_mat: StandardMaterial3D
var _traffic_agents: Array[Dictionary] = []
var _traffic_accum_dt := 0.0
var _traffic_excl_active := false
var _traffic_excl_center := Vector3.ZERO
var _traffic_excl_rad_sq := 75.0 * 75.0
var _hq_shaft_hatch_meshes: Array[MeshInstance3D] = []
var _hq_shaft_hatch_bodies: Array[StaticBody3D] = []
var _hq_shaft_hatches_closed := false
var _city_active := true
var _all_static_bodies: Array[StaticBody3D] = []
var _bay_ferries_mmi: MultiMeshInstance3D
var _bay_ferry_phase := 0.0
var _FERRY_BAS_0 := Basis(Vector3.UP, deg_to_rad(82.0)).scaled(Vector3(0.55, 0.55, 0.55))
var _FERRY_BAS_1 := Basis(Vector3.UP, deg_to_rad(-98.0)).scaled(Vector3(0.48, 0.48, 0.48))
var _night_factor := 0.0
var _sunset_factor := 0.0
var _sun_dir := Vector3(-0.42, 0.64, -0.64)
var _time := 0.0

var building_parcels: Array[Dictionary] = []
var _bldg_meshes: Array[Mesh] = []
var _prop_meshes: Dictionary = {}
var _terrain_meshes: Dictionary = {}
var _shadow_proxy_cache: Dictionary = {}


func build_megalo_city() -> void:
	name = "MegaloCity_3D"
	_extract_glb_meshes()
	_build_land_seawalls_and_bay()
	_build_hq_compound_plinth_and_parks()
	_build_road_network_and_crosswalks()
	_build_shuto_expressway_viaduct()
	_build_rainbow_suspension_bridge()
	_build_harbor_port_and_containers()
	_build_megalo_city_buildings()
	_build_rooftop_clutter_and_signage()
	_build_street_furniture_trees_and_traffic()
	_build_living_animated_traffic()
	_build_night_atmosphere_fx()
	_build_distant_horizon_mountains()
	_build_outer_ring_landmarks()
	# Release setup-only mesh dictionary references once all MultiMeshes are instantiated (reclaims setup refs cleanly!)
	_bldg_meshes.clear()
	_prop_meshes.clear()
	_terrain_meshes.clear()
	_shadow_proxy_cache.clear()
	_all_static_bodies.clear()
	_cache_all_static_bodies(self)


func _cache_all_static_bodies(node: Node) -> void:
	for ch in node.get_children():
		if ch is StaticBody3D:
			var sb := ch as StaticBody3D
			if not _hq_shaft_hatch_bodies.has(sb):
				sb.set_meta("orig_col_layer", sb.collision_layer)
				_all_static_bodies.append(sb)
		_cache_all_static_bodies(ch)


func set_city_active(active: bool) -> void:
	## Cleanly isolate Megalo City visibility & ALL Jolt Layer-1/16 colliders when switching to Neo City 2099!
	_city_active = active
	visible = active
	for sb in _all_static_bodies:
		if is_instance_valid(sb):
			sb.collision_layer = int(sb.get_meta("orig_col_layer", 1)) if active else 0
	for hb in _hq_shaft_hatch_bodies:
		if is_instance_valid(hb):
			hb.collision_layer = 1 if (_hq_shaft_hatches_closed and active) else 0


var _frontage_night_lights: Array[OmniLight3D] = []
var _night_omnis_enabled := true


func set_night_omni_lights_enabled(on: bool) -> void:
	if on == _night_omnis_enabled:
		return
	_night_omnis_enabled = on
	for ol in _frontage_night_lights:
		if is_instance_valid(ol):
			ol.visible = on
	for hl in _hq_pad_night_lights:
		if is_instance_valid(hl):
			hl.visible = on and (not _hq_shaft_hatches_closed)


func set_night_factor(nf: float) -> void:
	set_lighting_state(nf, _sunset_factor, _sun_dir)


func set_lighting_state(nf: float, sf: float, sdir: Vector3) -> void:
	_night_factor = clampf(nf, 0.0, 1.0)
	_sunset_factor = clampf(sf, 0.0, 1.0)
	_sun_dir = sdir.normalized() if sdir.length() > 0.001 else Vector3(-0.42, 0.64, -0.64)
	var lamp_fac := maxf(_night_factor, _sunset_factor * 0.58)
	for sm in _bldg_shader_mats:
		if sm != null:
			sm.set_shader_parameter("night_factor", _night_factor)
			sm.set_shader_parameter("sunset_factor", _sunset_factor)
			sm.set_shader_parameter("sun_dir", _sun_dir)
	for rm in _road_shader_mats:
		if rm != null:
			rm.set_shader_parameter("night_factor", _night_factor)
			rm.set_shader_parameter("sunset_factor", _sunset_factor)
	for fm in _foliage_shader_mats:
		if fm != null:
			fm.set_shader_parameter("night_factor", _night_factor)
			fm.set_shader_parameter("sunset_factor", _sunset_factor)
			fm.set_shader_parameter("sun_dir", _sun_dir)
	if _horizon_ridge_mat != null:
		_horizon_ridge_mat.set_shader_parameter("night_factor", _night_factor)
		_horizon_ridge_mat.set_shader_parameter("sunset_factor", _sunset_factor)
	if _water_mat != null:
		_water_mat.set_shader_parameter("night_factor", _night_factor)
		_water_mat.set_shader_parameter("sunset_factor", _sunset_factor)
		_water_mat.set_shader_parameter("sun_dir", _sun_dir)
	if _lamp_glow_mat != null:
		_lamp_glow_mat.emission_energy_multiplier = lerpf(0.35, 6.2, lamp_fac)
	if _vending_glow_mat != null:
		_vending_glow_mat.emission_energy_multiplier = lerpf(0.85, 3.8, lamp_fac)
	if _bridge_light_mat != null:
		_bridge_light_mat.emission_energy_multiplier = lerpf(0.35, 5.4, lamp_fac)
	if _bridge_bead_mat != null:
		_bridge_bead_mat.emission_energy_multiplier = lerpf(0.20, 6.0, lamp_fac)
	if _rooftop_sign_mat != null:
		_rooftop_sign_mat.set_shader_parameter("glow_fac", lamp_fac)
	if _far_shore_lit_mat != null:
		_far_shore_lit_mat.emission_energy_multiplier = lerpf(0.0, 3.6, lamp_fac)
	if _shuto_sign_mat != null:
		_shuto_sign_mat.emission_energy_multiplier = lerpf(0.04, 1.45, lamp_fac)
	if _traffic_head_mmi != null:
		_traffic_head_mmi.visible = lamp_fac > 0.12
	if _traffic_tail_mmi != null:
		_traffic_tail_mmi.visible = lamp_fac > 0.12
	if _traffic_head_mat != null:
		_traffic_head_mat.emission_energy_multiplier = lerpf(1.2, 6.5, lamp_fac)
	if _traffic_tail_mat != null:
		_traffic_tail_mat.emission_energy_multiplier = lerpf(1.0, 5.5, lamp_fac)
	if _beacon_halo_mmi != null:
		_beacon_halo_mmi.visible = lamp_fac > 0.15
	if _night_fx_root != null:
		_night_fx_root.visible = _night_factor > 0.28


func step_animation(delta: float) -> void:
	_time += delta
	# Stagger beacons/searchlights (even frames) vs MultiMesh traffic transforms (odd frames) @ 30Hz -> flatter frame pacing!
	_traffic_accum_dt += delta
	var parity_odd := (Engine.get_process_frames() & 1) == 1
	if _traffic_accum_dt >= 0.033 and not parity_odd:
		var tdt := _traffic_accum_dt
		_traffic_accum_dt = 0.0
		for i in _patrol_sirens.size():
			var pulse := 1.4 + 2.8 * maxf(0.0, sin(_time * 7.5 + float(i) * PI))
			_patrol_sirens[i].emission_energy_multiplier = pulse
		var bp := 1.6 + 4.8 * pow(0.5 + 0.5 * sin(_time * 2.4), 3.0)
		if _beacon_mat != null:
			_beacon_mat.emission_energy_multiplier = bp
		if _beacon_halo_mat != null and _beacon_halo_mmi != null and _beacon_halo_mmi.visible:
			_beacon_halo_mat.set_shader_parameter("pulse", 0.55 + 0.45 * sin(_time * 2.4))
		if _night_fx_root != null and _night_fx_root.visible:
			for si in _searchlights.size():
				_searchlights[si].rotation.z = sin(_time * 0.55 + float(si) * 2.1) * 0.32
		set_meta("_pending_traffic_tdt", tdt)
	elif parity_odd:
		var p_tdt := float(get_meta("_pending_traffic_tdt", 0.0))
		if p_tdt > 0.0:
			set_meta("_pending_traffic_tdt", 0.0)
			_step_living_traffic(p_tdt)


func _find_meshes_recursive(node: Node, out: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			# Godot Mesh is RefCounted and survives scene root .free() -> avoids duplicating entire city VBO/IBOs!
			out[mi.name] = mi.mesh
	for ch in node.get_children():
		_find_meshes_recursive(ch, out)


func _extract_glb_meshes() -> void:
	var b_dict := {}
	var b_root := GlbLoaderUtil.load_glb_scene(GLB_BUILDINGS, false)
	if b_root != null:
		_find_meshes_recursive(b_root, b_dict)
		b_root.free()

	var p_root := GlbLoaderUtil.load_glb_scene(GLB_PROPS, false)
	if p_root != null:
		_find_meshes_recursive(p_root, _prop_meshes)
		p_root.free()

	var t_root := GlbLoaderUtil.load_glb_scene(GLB_TERRAIN, false)
	if t_root != null:
		_find_meshes_recursive(t_root, _terrain_meshes)
		t_root.free()

	# Shared glowing aviation beacon, streetlamp & Japanese vending-machine materials for 4-mode lighting reactivity
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(1.0, 0.16, 0.10)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.14, 0.08)
	_beacon_mat.emission_energy_multiplier = 4.5

	_lamp_glow_mat = StandardMaterial3D.new()
	_lamp_glow_mat.albedo_color = Color(1.0, 0.94, 0.80)
	_lamp_glow_mat.emission_enabled = true
	_lamp_glow_mat.emission = Color(1.0, 0.86, 0.58)
	_lamp_glow_mat.emission_energy_multiplier = 0.6

	_vending_glow_mat = StandardMaterial3D.new()
	_vending_glow_mat.albedo_color = Color(0.95, 0.98, 1.0)
	_vending_glow_mat.emission_enabled = true
	_vending_glow_mat.emission = Color(0.90, 0.95, 1.0)
	_vending_glow_mat.emission_energy_multiplier = 1.0
	_vending_glow_mat.roughness = 0.22

	# Assign custom real-world metric Megalo Building Shader to each of the 8 building archetypes!
	var bldg_defs := [
		["Bldg_CurvedRibbedTower",   "ribbed_curved",  17.2, 22.0, Color(1.0, 1.0, 1.0)],
		["Bldg_TealGlassTower",      "teal_glass",     13.8, 18.0, Color(1.0, 1.0, 1.0)],
		["Bldg_WhiteSlitSlab",       "white_concrete", 13.8, 18.6, Color(1.0, 1.0, 1.0)],
		["Bldg_BeigeBalconyMidrise", "beige_balcony",  13.6, 16.0, Color(1.0, 1.0, 1.0)],
		["Bldg_OliveApartments",     "olive_resid",    13.8, 16.0, Color(1.0, 1.0, 1.0)],
		["Bldg_SteppedHighrise",     "white_concrete", 14.0, 19.0, Color(0.92, 0.94, 0.96)],
		["Bldg_CorporateGlassTwin",  "dark_slate",     14.0, 18.6, Color(1.0, 1.0, 1.0)],
		["Bldg_HarborWarehouse",     "",                0.0,  0.0, Color(1.0, 1.0, 1.0)],
	]
	_bldg_meshes.clear()
	_bldg_shader_mats.clear()
	for bd in bldg_defs:
		var m_name: String = bd[0]
		var f_key: String = bd[1]
		var mesh: Mesh = b_dict.get(m_name, null)
		if mesh != null and f_key != "":
			var use_mob_bldg := OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile") or (RenderingServer.get_current_rendering_method() != "forward_plus")
			if use_mob_bldg:
				# Guaranteed 100%-compatible triplanar PBR StandardMaterial3D for Android ARM Mali-G77 / Adreno!
				var bm := StandardMaterial3D.new()
				bm.cull_mode = BaseMaterial3D.CULL_BACK
				bm.albedo_texture = GlbLoaderUtil.load_runtime_texture(TEX_DIR + "facade_%s_albedo.png" % f_key)
				bm.albedo_color = bd[4]
				bm.roughness = 0.52
				bm.metallic = 0.14
				bm.uv1_triplanar = true
				bm.uv1_scale = Vector3(1.0 / maxf(1.0, float(bd[3])), 1.0 / maxf(1.0, float(bd[2])), 1.0 / maxf(1.0, float(bd[3])))
				bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				mesh.surface_set_material(0, bm)
			else:
				var sm := ShaderMaterial.new()
				sm.shader = SH_BLDG
				sm.set_shader_parameter("tex_albedo", GlbLoaderUtil.load_runtime_texture(TEX_DIR + "facade_%s_albedo.png" % f_key))
				sm.set_shader_parameter("tex_mask",   GlbLoaderUtil.load_runtime_texture(TEX_DIR + "facade_%s_mask.png" % f_key))
				sm.set_shader_parameter("tex_emit",   GlbLoaderUtil.load_runtime_texture(TEX_DIR + "facade_%s_emit.png" % f_key))
				sm.set_shader_parameter("floors_tile_m", float(bd[2]))
				sm.set_shader_parameter("bays_tile_m",   float(bd[3]))
				sm.set_shader_parameter("tint_color",    bd[4])
				sm.set_shader_parameter("night_factor",  _night_factor)
				mesh.surface_set_material(0, sm)
				_bldg_shader_mats.append(sm)
			# Upgrade aviation beacon surface if present (surface 3)
			if mesh.get_surface_count() >= 4:
				mesh.surface_set_material(3, _beacon_mat)
		elif mesh != null and m_name == "Bldg_HarborWarehouse":
			# Weathered corrugated industrial steel material (planar UV -> 3x less texture bandwidth than triplanar!)
			var m_hw := _mk_tex_mat("harbor_steel_albedo.png", "harbor_steel_normal.png", "", Vector3(0.14, 0.14, 0.14), 0.72, false)
			m_hw.metallic = 0.28
			var m_hr := _mk_tex_mat("harbor_steel_albedo.png", "harbor_steel_normal.png", "", Vector3(0.16, 0.16, 0.16), 0.68, false)
			m_hr.albedo_color = Color(0.76, 0.80, 0.84); m_hr.metallic = 0.34
			mesh.surface_set_material(0, m_hw)
			if mesh.get_surface_count() >= 2:
				mesh.surface_set_material(1, m_hr)
		_bldg_meshes.append(mesh)

	# Upgrade streetlamp glow surface + enable vertex-color tinting on civilian cars & ALPHA-SCISSOR botanical leaf cards on trees!
	if _prop_meshes.has("Prop_Streetlamp_Gooseneck"):
		var lm: Mesh = _prop_meshes["Prop_Streetlamp_Gooseneck"]
		if lm.get_surface_count() >= 3:
			lm.surface_set_material(2, _lamp_glow_mat)
	if _prop_meshes.has("Prop_Civilian_Car"):
		var cm: Mesh = _prop_meshes["Prop_Civilian_Car"]
		var m_body := StandardMaterial3D.new()
		m_body.albedo_color = Color.WHITE
		m_body.vertex_color_use_as_albedo = true
		m_body.metallic = 0.45; m_body.roughness = 0.22; m_body.clearcoat_enabled = true; m_body.clearcoat = 0.65
		cm.surface_set_material(0, m_body)
	_foliage_shader_mats.clear()
	for tk_pair in [["Prop_Tree_Broadleaf", "tree_foliage_broad.png"], ["Prop_Tree_Cypress", "tree_foliage_pine.png"]]:
		var tk: String = tk_pair[0]
		if _prop_meshes.has(tk):
			var tm: Mesh = _prop_meshes[tk]
			if tm.get_surface_count() >= 2:
				var ml := ShaderMaterial.new()
				ml.shader = SH_FOLIAGE
				ml.set_shader_parameter("tex_leaf", GlbLoaderUtil.load_runtime_texture(TEX_DIR + str(tk_pair[1])))
				ml.set_shader_parameter("alpha_cutoff", 0.42)
				ml.set_shader_parameter("sway_amp", 0.048 if tk == "Prop_Tree_Broadleaf" else 0.028)
				ml.set_shader_parameter("sun_dir", _sun_dir)
				ml.set_shader_parameter("night_factor", _night_factor)
				ml.set_shader_parameter("sunset_factor", _sunset_factor)
				tm.surface_set_material(1, ml)
				_foliage_shader_mats.append(ml)
	for bk in ["Prop_HarborCrane", "Prop_MegaloTower", "Prop_RainbowBridge_Tower"]:
		if _prop_meshes.has(bk):
			var bm: Mesh = _prop_meshes[bk]
			var last_s := bm.get_surface_count() - 1
			if last_s >= 2:
				bm.surface_set_material(last_s, _beacon_mat)

	# Assign deep rugged PBR textures using native Blender metric UVs (3x fewer fragment taps than triplanar -> locked 60+ FPS!)
	var m_hill_grass := _mk_tex_mat("park_grass_albedo.png", "park_grass_normal.png", "", Vector3(1.1, 1.1, 1.0), 0.92, false)
	m_hill_grass.normal_scale = 0.72
	var m_ret_stone := _mk_tex_mat("stone_retaining_albedo.png", "stone_retaining_normal.png", "", Vector3(2.4, 2.4, 1.0), 0.90, false)
	m_ret_stone.normal_scale = 0.80
	var m_coping := _mk_tex_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "", Vector3(1.6, 1.6, 1.0), 0.86, false)
	var m_cliff_rock := _mk_tex_mat("cliff_rock_albedo.png", "cliff_rock_normal.png", "", Vector3(1.4, 1.4, 1.0), 0.92, false)
	m_cliff_rock.normal_scale = 0.75
	var horizon_sh := Shader.new()
	horizon_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
varying vec3 v_wp;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 rock = texture(tex_albedo, v_wp.xz * 0.004).rgb;
	float elev = clamp((v_wp.y + 10.0) / 460.0, 0.0, 1.0);
	vec3 ridge_day = mix(vec3(0.18, 0.28, 0.42), vec3(0.32, 0.43, 0.56), rock.r * 0.65 + elev * 0.35);
	vec3 ridge_sun = mix(vec3(0.24, 0.14, 0.24), vec3(0.46, 0.24, 0.22), rock.r * 0.6 + elev * 0.4);
	vec3 ridge_ngt = mix(vec3(0.022, 0.032, 0.052), vec3(0.04, 0.055, 0.085), elev);
	vec3 base_c = mix(mix(ridge_day, ridge_sun, sunset_factor), ridge_ngt, night_factor);
	vec3 hor_col = mix(mix(vec3(0.56, 0.72, 0.85), vec3(0.86, 0.38, 0.16), sunset_factor), vec3(0.06, 0.068, 0.082), night_factor);
	float base_mist = 1.0 - smoothstep(-14.0, 88.0, v_wp.y);
	float mist_w = clamp(base_mist * 0.78 + mix(0.26, 0.50, night_factor), 0.0, 0.88);
	ALBEDO = mix(base_c, hor_col, mist_w);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	EMISSION = hor_col * (base_mist * 0.16) * (1.0 - night_factor * 0.35);
}
"""
	_horizon_ridge_mat = ShaderMaterial.new()
	_horizon_ridge_mat.shader = horizon_sh
	_horizon_ridge_mat.set_shader_parameter("tex_albedo", GlbLoaderUtil.load_runtime_texture(TEX_DIR + "cliff_rock_albedo.png"))
	_horizon_ridge_mat.set_shader_parameter("night_factor", _night_factor)
	_horizon_ridge_mat.set_shader_parameter("sunset_factor", _sunset_factor)

	for hspec in HILL_SPECS:
		var hk: String = hspec[0]
		if _terrain_meshes.has(hk):
			var hm: Mesh = _terrain_meshes[hk]
			if hm.get_surface_count() >= 1: hm.surface_set_material(0, m_hill_grass)
			if hm.get_surface_count() >= 2: hm.surface_set_material(1, m_ret_stone)
			if hm.get_surface_count() >= 3: hm.surface_set_material(2, m_coping)
	for mk in ["Terrain_Mountain_RidgeA", "Terrain_Mountain_RidgeB"]:
		if _terrain_meshes.has(mk):
			(_terrain_meshes[mk] as Mesh).surface_set_material(0, _horizon_ridge_mat)
	if _terrain_meshes.has("Prop_Tetrapod_Cluster"):
		var tm_tet: Mesh = _terrain_meshes["Prop_Tetrapod_Cluster"]
		if tm_tet.get_surface_count() >= 1: tm_tet.surface_set_material(0, m_coping)
		if tm_tet.get_surface_count() >= 2: tm_tet.surface_set_material(1, m_cliff_rock)
	if _terrain_meshes.has("Prop_Boulder_Rock"):
		(_terrain_meshes["Prop_Boulder_Rock"] as Mesh).surface_set_material(0, m_cliff_rock)
	for vk in ["Prop_JP_StreetMicroCluster", "Prop_BusShelter_JP"]:
		if _terrain_meshes.has(vk):
			var vm: Mesh = _terrain_meshes[vk]
			if vm.get_surface_count() >= 5:
				vm.surface_set_material(4, _vending_glow_mat)


func _sample_park_hill_y(wx: float, wz: float) -> float:
	## Exact analytical height match with tools/build_megalo_terrain_and_details.py build_sculpted_hill()
	## so every hillside tree & park boulder sits rooted cleanly in the undulating slope (ZERO floating!)
	for hspec in HILL_SPECS:
		var cx: float = float(hspec[1]); var cz: float = float(hspec[2])
		var w: float = float(hspec[3]);  var d: float = float(hspec[4])
		var lx := wx - cx; var lz := wz - cz
		if absf(lx) <= w * 0.5 + 0.25 and absf(lz) <= d * 0.5 + 0.25:
			var rot_y: float = float(hspec[8])
			var vx: float = -lx if rot_y > 1.5 else lx
			var vy: float =  lz if rot_y > 1.5 else -lz
			var base_h: float = float(hspec[5]); var peak_h: float = float(hspec[6]); var seed: float = float(hspec[7])
			var edge_dist := maxf(0.0, minf(w * 0.5 - absf(vx), d * 0.5 - absf(vy)))
			var dome := clampf(edge_dist / maxf(4.0, minf(w, d) * 0.28), 0.0, 1.0)
			var dome_s := dome * dome * (3.0 - 2.0 * dome)
			var hn := 0.48 * sin(vx * 0.085 + seed) * cos(vy * 0.072 - seed * 0.7) \
				+ 0.28 * sin((vx * 0.17 + vy * 0.11) + seed * 1.9) \
				+ 0.16 * cos((vx * 0.29 - vy * 0.24) + seed * 3.1) \
				+ 0.08 * sin(vx * 0.55 + vy * 0.48 + seed * 5.3)
			var undul := 0.52 + 0.48 * hn
			var micro := 0.28 * sin(vx * 0.42 + seed) * cos(vy * 0.38 - seed)
			return base_h + (peak_h - base_h) * dome_s * maxf(0.18, undul) + micro * dome_s
	return 0.0


func _mk_std(col: Color, met: float, rough: float, em: Color = Color.BLACK, em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = met; m.roughness = rough
	if em_e > 0.01:
		m.emission_enabled = true; m.emission = em; m.emission_energy_multiplier = em_e
	return m


func _mk_tex_mat(albedo_file: String, normal_file: String = "", orm_file: String = "", uv_scale: Vector3 = Vector3.ONE, rough: float = 0.82, triplanar: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = GlbLoaderUtil.load_runtime_texture(TEX_DIR + albedo_file)
	if normal_file != "":
		m.normal_enabled = true
		m.normal_texture = GlbLoaderUtil.load_runtime_texture(TEX_DIR + normal_file)
		m.normal_scale = 0.85
	if orm_file != "":
		var orm_t := GlbLoaderUtil.load_runtime_texture(TEX_DIR + orm_file)
		m.ao_enabled = true; m.ao_texture = orm_t; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = orm_t; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = 1.0
	else:
		m.roughness = rough
	m.uv1_triplanar = triplanar
	m.uv1_world_triplanar = triplanar
	m.uv1_scale = uv_scale
	return m


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, with_col: bool = false, col_layer: int = 1, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.position = pos; mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not cast_sh:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if with_col:
		var sb := StaticBody3D.new()
		sb.collision_layer = col_layer; sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = sz
		cs.shape = bs; sb.add_child(cs); mi.add_child(sb)
	return mi


func _add_slab_with_cutouts(parent: Node3D, x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float, mat: Material, with_col: bool, col_layer: int, cutouts: Array) -> void:
	## Exact non-overlapping 2D XZ rectangle subtractor: cuts clean subterranean shaft/vault holes with 0 seams!
	var rects: Array = [[x0, x1, z0, z1]]
	for h in cutouts:
		var hx0: float = float(h[0]); var hx1: float = float(h[1])
		var hz0: float = float(h[2]); var hz1: float = float(h[3])
		var next_rects: Array = []
		for r in rects:
			var rx0: float = float(r[0]); var rx1: float = float(r[1])
			var rz0: float = float(r[2]); var rz1: float = float(r[3])
			if hx1 <= rx0 or hx0 >= rx1 or hz1 <= rz0 or hz0 >= rz1:
				next_rects.append(r)
				continue
			var ix0 := maxf(rx0, hx0); var ix1 := minf(rx1, hx1)
			var iz0 := maxf(rz0, hz0); var iz1 := minf(rz1, hz1)
			if rz0 < iz0 - 0.002: next_rects.append([rx0, rx1, rz0, iz0])
			if iz1 < rz1 - 0.002: next_rects.append([rx0, rx1, iz1, rz1])
			if rx0 < ix0 - 0.002: next_rects.append([rx0, ix0, iz0, iz1])
			if ix1 < rx1 - 0.002: next_rects.append([ix1, rx1, iz0, iz1])
		rects = next_rects
	var h_y := maxf(0.01, y_top - y_bot)
	var cy := 0.5 * (y_bot + y_top)
	var xfs: Array[Transform3D] = []
	var sb: StaticBody3D = null
	if with_col:
		sb = StaticBody3D.new()
		sb.collision_layer = col_layer; sb.collision_mask = 0
		parent.add_child(sb)
	for r in rects:
		var w: float = float(r[1]) - float(r[0])
		var d: float = float(r[3]) - float(r[2])
		if w > 0.02 and d > 0.02:
			var cpos := Vector3(0.5 * (float(r[0]) + float(r[1])), cy, 0.5 * (float(r[2]) + float(r[3])))
			xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(w, h_y, d)), cpos))
			if sb != null:
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new(); bs.size = Vector3(w, h_y, d)
				cs.shape = bs; cs.position = cpos
				sb.add_child(cs)
	_add_box_multimesh(parent, mat, xfs, false)


func set_hq_shaft_hatches_closed(closed: bool) -> void:
	## Keep HQ vertical shafts OPEN in Form.HQ (so human players walk/ride straight down into B1 Vault);
	## seal flush with Layer-1 ground collider whenever DekaBase transforms into Crawler or Robo and leaves its pad!
	if closed == _hq_shaft_hatches_closed:
		return
	_hq_shaft_hatches_closed = closed
	for hm in _hq_shaft_hatch_meshes:
		if is_instance_valid(hm):
			hm.visible = closed
	for hb in _hq_shaft_hatch_bodies:
		if is_instance_valid(hb):
			hb.collision_layer = 1 if (closed and _city_active) else 0
	for hpl in _hq_pad_night_lights:
		if is_instance_valid(hpl):
			hpl.visible = (not closed) and _night_omnis_enabled


func _mk_ground_shader_mat(albedo_file: String, normal_file: String, orm_file: String, uv_scale: float, tint: Color = Color.WHITE) -> ShaderMaterial:
	## 1-pass World-XZ PBR ground shader: 3 texture fetches instead of 9 triplanar fetches -> 3x lower GPU bandwidth!
	var sm := ShaderMaterial.new()
	sm.shader = SH_GROUND
	sm.set_shader_parameter("tex_albedo", GlbLoaderUtil.load_runtime_texture(TEX_DIR + albedo_file))
	sm.set_shader_parameter("tex_normal", GlbLoaderUtil.load_runtime_texture(TEX_DIR + normal_file))
	sm.set_shader_parameter("tex_orm",    GlbLoaderUtil.load_runtime_texture(TEX_DIR + orm_file))
	sm.set_shader_parameter("albedo_tint", tint)
	sm.set_shader_parameter("uv_scale", uv_scale)
	return sm


func _add_multimesh_custom(parent: Node3D, mesh: Mesh, transforms: Array[Transform3D], custom_data: Array[Color], cast_sh: bool = false, vis_end: float = 0.0) -> MultiMeshInstance3D:
	if mesh == null or transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom_data.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_custom_data and i < custom_data.size():
			mm.set_instance_custom_data(i, custom_data[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not cast_sh:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 1.0:
		mmi.visibility_range_end = vis_end
	parent.add_child(mmi)
	return mmi


func _add_box_multimesh(parent: Node3D, mat: Material, transforms: Array[Transform3D], cast_sh: bool = false, vis_end: float = 0.0) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	bm.material = mat
	return _add_multimesh(parent, bm, transforms, [], cast_sh, vis_end)


func _cable_box_xform(p0: Vector3, p1: Vector3, thick: float) -> Transform3D:
	var dv := p1 - p0
	var L := dv.length()
	if L < 0.05:
		return Transform3D.IDENTITY
	var mid := (p0 + p1) * 0.5
	var dir := dv / L
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	var bas := Basis.looking_at(dir, up).scaled_local(Vector3(thick, thick, L))
	return Transform3D(bas, mid)


func _append_occluder_box(verts: PackedVector3Array, indices: PackedInt32Array, center: Vector3, sz: Vector3, rot_y: float) -> void:
	var base := verts.size()
	var hx := sz.x * 0.5; var hy := sz.y * 0.5; var hz := sz.z * 0.5
	var bas := Basis(Vector3.UP, rot_y)
	var corners := [
		Vector3(-hx, -hy, -hz), Vector3( hx, -hy, -hz), Vector3( hx,  hy, -hz), Vector3(-hx,  hy, -hz),
		Vector3(-hx, -hy,  hz), Vector3( hx, -hy,  hz), Vector3( hx,  hy,  hz), Vector3(-hx,  hy,  hz),
	]
	for c in corners:
		verts.append(center + bas * c)
	var tris := [
		0, 2, 1, 0, 3, 2, # -Z
		4, 5, 6, 4, 6, 7, # +Z
		0, 4, 7, 0, 7, 3, # -X
		1, 2, 6, 1, 6, 5, # +X
		3, 7, 6, 3, 6, 2, # +Y
		0, 1, 5, 0, 5, 4, # -Y
	]
	for t in tris:
		indices.append(base + int(t))


func _get_or_build_shadow_proxy(mesh: Mesh) -> ArrayMesh:
	## Zero-Visual-Loss 1-Surface MultiMesh Shadow Proxy:
	## Collapses multi-material opaque buildings (3-4 surfs) & street props (3-8 surfs) into 1 position-only
	## SHADOWS_ONLY surface (-100+ shadow draw calls/frame!). Automatically skips alpha-scissor/transparent meshes (trees!).
	if mesh == null or mesh.get_surface_count() <= 1:
		return null
	var rid_id := mesh.get_rid().get_id()
	if _shadow_proxy_cache.has(rid_id):
		return _shadow_proxy_cache[rid_id]
	var out_v := PackedVector3Array()
	var out_idx := PackedInt32Array()
	var sc := mesh.get_surface_count()
	for si in range(sc):
		if mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			_shadow_proxy_cache[rid_id] = null
			return null
		var mat := mesh.surface_get_material(si)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			_shadow_proxy_cache[rid_id] = null
			return null
		var arrs := mesh.surface_get_arrays(si)
		if arrs.is_empty() or arrs[Mesh.ARRAY_VERTEX] == null:
			continue
		var sv: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var nv := sv.size()
		if nv == 0:
			continue
		var base_v := out_v.size()
		out_v.append_array(sv)
		var sidx = arrs[Mesh.ARRAY_INDEX]
		if sidx is PackedInt32Array and (sidx as PackedInt32Array).size() > 0:
			var pidx := sidx as PackedInt32Array
			var tidx := PackedInt32Array(); tidx.resize(pidx.size())
			for i in pidx.size():
				tidx[i] = pidx[i] + base_v
			out_idx.append_array(tidx)
		else:
			var tidx := PackedInt32Array(); tidx.resize(nv)
			for i in nv:
				tidx[i] = base_v + i
			out_idx.append_array(tidx)
	if out_v.is_empty() or out_idx.is_empty():
		_shadow_proxy_cache[rid_id] = null
		return null
	var sh_am := ArrayMesh.new()
	var res := []; res.resize(Mesh.ARRAY_MAX)
	res[Mesh.ARRAY_VERTEX] = out_v
	res[Mesh.ARRAY_INDEX] = out_idx
	sh_am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, res)
	_shadow_proxy_cache[rid_id] = sh_am
	return sh_am


func _add_multimesh(parent: Node3D, mesh_name_or_mesh, transforms: Array[Transform3D], colors: Array[Color] = [], cast_sh: bool = true, vis_end: float = 0.0) -> MultiMeshInstance3D:
	var mesh: Mesh = mesh_name_or_mesh if (mesh_name_or_mesh is Mesh) else _prop_meshes.get(str(mesh_name_or_mesh), null)
	if mesh == null or transforms.is_empty():
		return null
	var sh_proxy: ArrayMesh = _get_or_build_shadow_proxy(mesh) if cast_sh else null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors and i < colors.size():
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if (not cast_sh) or (sh_proxy != null):
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 1.0:
		mmi.visibility_range_end = vis_end
	parent.add_child(mmi)
	if sh_proxy != null:
		var sh_mm := MultiMesh.new()
		sh_mm.transform_format = MultiMesh.TRANSFORM_3D
		sh_mm.use_colors = false
		sh_mm.mesh = sh_proxy
		sh_mm.instance_count = transforms.size()
		for i in transforms.size():
			sh_mm.set_instance_transform(i, transforms[i])
		var sh_mmi := MultiMeshInstance3D.new()
		sh_mmi.multimesh = sh_mm
		sh_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sh_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if vis_end > 1.0:
			sh_mmi.visibility_range_end = vis_end
		parent.add_child(sh_mmi)
	return mmi


func _add_chunked_multimesh(parent: Node3D, mesh_name_or_mesh, transforms: Array[Transform3D], colors: Array[Color] = [], cell_sz: float = 220.0, cast_sh: bool = true, vis_end: float = 0.0) -> void:
	## Spatial Grid Chunking: splits city-wide MultiMeshes into tight local AABB cells so Godot's frustum culler,
	## ArrayOccluder3D occlusion culler & visibility_range_end work per-neighborhood instead of per-1.8km city!
	var mesh: Mesh = mesh_name_or_mesh if (mesh_name_or_mesh is Mesh) else _prop_meshes.get(str(mesh_name_or_mesh), null)
	if mesh == null or transforms.is_empty():
		return
	# Never fragment small instance sets (<=16 props/buildings) into 1-3 instance micro-chunks, while keeping large city sets quadrant-chunked for frustum/Embree culling!
	if transforms.size() <= 16:
		_add_multimesh(parent, mesh, transforms, colors, cast_sh, vis_end)
		return
	var use_col := not colors.is_empty()
	var buckets_xf: Dictionary = {}
	var buckets_col: Dictionary = {}
	for i in transforms.size():
		var p := transforms[i].origin
		var key := Vector2i(int(floor(p.x / cell_sz)), int(floor(p.z / cell_sz)))
		if not buckets_xf.has(key):
			buckets_xf[key] = []
			if use_col:
				buckets_col[key] = []
		(buckets_xf[key] as Array).append(transforms[i])
		if use_col and i < colors.size():
			(buckets_col[key] as Array).append(colors[i])
	for key in buckets_xf.keys():
		var xfs: Array[Transform3D] = []
		for item in buckets_xf[key]:
			xfs.append(item)
		var cols: Array[Color] = []
		if use_col:
			for citem in buckets_col[key]:
				cols.append(citem)
		_add_multimesh(parent, mesh, xfs, cols, cast_sh, vis_end)


func _build_land_seawalls_and_bay() -> void:
	var geo := Node3D.new(); geo.name = "TerrainAndMegaloBay"; add_child(geo)

	# 1. Main Urban Land Mass (1-pass World-XZ PBR shader: 3x fewer texture taps vs triplanar!)
	#    Exact subterranean cutout around DekaBase B1 5-Vehicle Vault (`X in [-31..+31], Z in [-17..+41]`)
	#    + exact open vertical shaft holes for Glass Elevator & F1<->B1 Grand Staircase so 0 ground collider blocks descent!
	var urban_conc := _mk_ground_shader_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "plaza_concrete_orm.png", 0.042, Color(0.76, 0.78, 0.79))
	const B1_VAULT_HOLE := [[-31.0, 31.0, -17.0, 41.0]]
	const HQ_SHAFT_HOLES := [
		[-11.82, -7.38, 33.18, 37.62],  # Glass Turbolift Shaft (`MECHA_PARK_POS + b2l(+7.4..+11.8, +7.2..+11.6)`)
		[  4.98, 12.02, 30.18, 37.62],  # Grand Switchback Stairwell F1<->B1 (`MECHA_PARK_POS + b2l(-12.0..-5.0, +4.2..+11.6)`)
	]
	_add_slab_with_cutouts(geo, -1460.0, 252.0, -1460.0, 188.0, -6.0, 0.0, urban_conc, true, 1, B1_VAULT_HOLE)
	_add_slab_with_cutouts(geo,  -31.0,  31.0,  -17.0,  41.0, -0.26, 0.0, urban_conc, true, 1, HQ_SHAFT_HOLES)
	_add_box(geo, Vector3(1310.0, 6.0, 17.0), Vector3(-805.0, -3.0, 196.5), urban_conc, true, 1, Vector3.ZERO, false)

	# Auto-sealing flush tarmac hatches over the 2 HQ vertical shafts (OPEN/disabled in HQ mode; SEALED when DekaBase leaves as Crawler/Robo!)
	_hq_shaft_hatch_meshes.clear()
	_hq_shaft_hatch_bodies.clear()
	for h in HQ_SHAFT_HOLES:
		var hw: float = float(h[1]) - float(h[0])
		var hd: float = float(h[3]) - float(h[2])
		var hx: float = 0.5 * (float(h[0]) + float(h[1]))
		var hz: float = 0.5 * (float(h[2]) + float(h[3]))
		var hm := _add_box(geo, Vector3(hw, 0.28, hd), Vector3(hx, -0.115, hz), urban_conc, true, 1, Vector3.ZERO, false)
		hm.visible = false
		_hq_shaft_hatch_meshes.append(hm)
		for ch in hm.get_children():
			if ch is StaticBody3D:
				(ch as StaticBody3D).collision_layer = 0
				_hq_shaft_hatch_bodies.append(ch as StaticBody3D)

	# East Industrial Harbor Container Quay Deck (Y_top=+0.018 to avoid coplanar z-fighting with urban slab!)
	var quay_mat := _mk_ground_shader_mat("asphalt_albedo.png", "asphalt_normal.png", "asphalt_orm.png", 0.055, Color(0.88, 0.90, 0.92))
	_add_box(geo, Vector3(128.0, 6.0, 388.0), Vector3(268.0, -2.982, -156.0), quay_mat, true, 1, Vector3.ZERO, false)
	var m_rail := _mk_std(Color(0.32, 0.34, 0.37), 0.72, 0.38)
	var m_safe := _mk_std(Color(0.84, 0.64, 0.14), 0.05, 0.65)
	for rx in [311.5, 324.5]:
		_add_box(geo, Vector3(0.32, 0.08, 360.0), Vector3(rx, 0.058, -158.0), m_rail, false, 1, Vector3.ZERO, false)
	_add_box(geo, Vector3(0.55, 0.04, 382.0), Vector3(330.6, 0.038, -156.0), m_safe, false, 1, Vector3.ZERO, false)

	# 2. Concrete Coastal Seawall Coping Edges batched into 1 MultiMesh + 1 consolidated Layer-1 collider (0 wasted underwater shadow passes!)
	var seawall_mat := _mk_tex_mat("stone_retaining_albedo.png", "stone_retaining_normal.png", "", Vector3(0.22, 0.22, 0.22), 0.88, false)
	var sw_col := StaticBody3D.new(); sw_col.name = "CoastalSeawalls_L1"
	sw_col.collision_layer = 1; sw_col.collision_mask = 0; geo.add_child(sw_col)
	var sw_xfs: Array[Transform3D] = []
	for sw in [
		[Vector3(410.0, 2.8, 3.2), Vector3(42.0, -0.8, 188.5)],
		[Vector3(3.2, 2.8, 329.0), Vector3(332.5, -0.8, -186.5)], # East Harbor seawall north of causeway gap
		[Vector3(3.2, 2.8, 19.0),  Vector3(332.5, -0.8, 29.5)],   # East Harbor seawall south of causeway gap
		[Vector3(3.2, 2.8, 154.0), Vector3(252.5, -0.8, 114.0)],
		[Vector3(3.2, 2.8, 1110.0), Vector3(252.5, -0.8, -905.0)],
		[Vector3(3.2, 2.8, 28.0),  Vector3(730.5, -0.8, 44.0)],   # Odaiba west seawall north of causeway gap
		[Vector3(3.2, 2.8, 658.0), Vector3(730.5, -0.8, 431.0)],  # Odaiba west seawall south of causeway gap
	]:
		var sz: Vector3 = sw[0]; var sp: Vector3 = sw[1]
		sw_xfs.append(Transform3D(Basis.IDENTITY.scaled(sz), sp))
		var cs_sw := CollisionShape3D.new(); var bx_sw := BoxShape3D.new(); bx_sw.size = sz
		cs_sw.shape = bx_sw; cs_sw.position = sp; sw_col.add_child(cs_sw)
	_add_box_multimesh(geo, seawall_mat, sw_xfs, false)

	# Solid surface Odaiba causeway connecting East Harbor Quay to Odaiba (S12) clear of Rainbow Bridge & ships
	var cw_a := MegaloCityLayout.ODAIBA_CAUSEWAY_A
	var cw_b := MegaloCityLayout.ODAIBA_CAUSEWAY_B
	var cw_dv := cw_b - cw_a
	var cw_raw_len := cw_dv.length()
	var cw_len := cw_raw_len + 16.0
	var cw_w := MegaloCityLayout.ODAIBA_CAUSEWAY_HALF_W * 2.0
	var cw_mid := (cw_a + cw_b) * 0.5
	var cw_yaw := atan2(cw_dv.x, cw_dv.y)
	var cw_yaw_deg := rad_to_deg(cw_yaw)
	_add_box(geo, Vector3(cw_w, 6.0, cw_len), Vector3(cw_mid.x, -3.01, cw_mid.y), quay_mat, true, 1, Vector3(0.0, cw_yaw_deg, 0.0), false)
	var cw_road := MeshInstance3D.new()
	var cw_pm := PlaneMesh.new(); cw_pm.size = Vector2(cw_w - 4.0, cw_raw_len + 6.0)
	cw_pm.material = _mk_road_shader_mat(2, cw_w - 4.0, cw_raw_len + 6.0)
	cw_road.mesh = cw_pm
	cw_road.position = Vector3(cw_mid.x, 0.085, cw_mid.y)
	cw_road.rotation_degrees = Vector3(0.0, cw_yaw_deg, 0.0)
	cw_road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cw_road.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	geo.add_child(cw_road)
	var cw_bas := Basis(Vector3.UP, cw_yaw)
	var cw_curb_len := maxf(40.0, cw_raw_len - 20.0)
	var cw_curb_xfs: Array[Transform3D] = []
	var cw_cap_mat := _mk_std(Color(0.76, 0.78, 0.80), 0.14, 0.72)
	var cw_cap_xfs: Array[Transform3D] = []
	for side_s in [-1.0, 1.0]:
		var off_l := cw_bas * Vector3(side_s * (MegaloCityLayout.ODAIBA_CAUSEWAY_HALF_W - 0.65), 0.65, 0.0)
		var cpos := Vector3(cw_mid.x, 0.0, cw_mid.y) + off_l
		cw_curb_xfs.append(Transform3D(cw_bas.scaled_local(Vector3(1.2, 1.3, cw_curb_len)), cpos))
		cw_cap_xfs.append(Transform3D(cw_bas.scaled_local(Vector3(1.5, 0.28, cw_curb_len)), cpos + Vector3(0.0, 0.75, 0.0)))
		var cs_cw := CollisionShape3D.new(); var bx_cw := BoxShape3D.new(); bx_cw.size = Vector3(1.2, 2.2, cw_curb_len)
		cs_cw.shape = bx_cw; cs_cw.position = cpos + Vector3(0.0, 0.45, 0.0); cs_cw.rotation = Vector3(0.0, cw_yaw, 0.0)
		sw_col.add_child(cs_cw)
	_add_box_multimesh(geo, seawall_mat, cw_curb_xfs, false)
	_add_box_multimesh(geo, cw_cap_mat, cw_cap_xfs, false)

	# Rugged Japanese concrete coastal wave-breaker tetrapods & basalt shoreline rocks along Megalo Bay!
	var tet_mesh: Mesh = _terrain_meshes.get("Prop_Tetrapod_Cluster", null)
	if tet_mesh != null:
		var tet_xfs: Array[Transform3D] = []
		var trng := RandomNumberGenerator.new(); trng.seed = 4088
		var tx := -136.0
		while tx <= 182.0:
			var sc := trng.randf_range(0.95, 1.38)
			tet_xfs.append(Transform3D(Basis(Vector3.UP, trng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(tx, -2.15, 191.4)))
			tx += trng.randf_range(12.5, 17.0)
		var tz := 46.0
		while tz <= 165.0:
			var sc := trng.randf_range(0.95, 1.35)
			tet_xfs.append(Transform3D(Basis(Vector3.UP, trng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(255.6, -2.15, tz)))
			tz += trng.randf_range(13.0, 18.0)
		var tz2 := -362.0
		while tz2 >= -540.0:
			var sc := trng.randf_range(1.0, 1.42)
			tet_xfs.append(Transform3D(Basis(Vector3.UP, trng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(255.6, -2.15, tz2)))
			tz2 -= trng.randf_range(15.0, 21.0)
		# Prominent breakwater tetrapods along East Harbor South Spur & Rainbow Bridge West Shoreline!
		var tx_hb := 256.0
		while tx_hb <= 336.0:
			var sc := trng.randf_range(1.15, 1.55)
			tet_xfs.append(Transform3D(Basis(Vector3.UP, trng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(tx_hb, -1.95, 40.5)))
			tx_hb += trng.randf_range(10.0, 14.0)
		for tz_br in [-12.0, 2.0, 16.0, 28.0]:
			var sc := trng.randf_range(1.20, 1.60)
			tet_xfs.append(Transform3D(Basis(Vector3.UP, trng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(336.5, -1.95, float(tz_br))))
		_add_chunked_multimesh(geo, tet_mesh, tet_xfs, [], 460.0, false, 680.0)

	# 2B. Far-Shore Odaiba Reclaimed Landmass (SOLID Layer-1, driven by MegaloCityLayout.ODAIBA_RECT!) + Textured Urban Skyline & Ferris Wheel
	var od_r := MegaloCityLayout.ODAIBA_RECT
	var od_center := od_r.get_center()
	var far_land := _mk_ground_shader_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "plaza_concrete_orm.png", 0.036, Color(0.58, 0.63, 0.67))
	_add_box(geo, Vector3(od_r.size.x, 6.0, od_r.size.y), Vector3(od_center.x, -3.0, od_center.y), far_land, true, 1, Vector3.ZERO, false)
	var far_xfs: Array[Transform3D] = []
	var frng := RandomNumberGenerator.new(); frng.seed = 200488
	var od_slots := [
		Vector2(1265.0, 290.0), Vector2(1270.0, 355.0), Vector2(1268.0, 520.0), Vector2(1260.0, 595.0),
		Vector2(1205.0, 650.0), Vector2(1140.0, 655.0), Vector2(1065.0, 652.0), Vector2(990.0, 648.0),
		Vector2(910.0, 650.0), Vector2(835.0, 645.0), Vector2(1188.0, 118.0), Vector2(1110.0, 96.0),
		Vector2(1030.0, 92.0), Vector2(945.0, 96.0),
	]
	for op: Vector2 in od_slots:
		var sy_f := frng.randf_range(0.68, 1.38)
		var sx_f := frng.randf_range(0.92, 1.32)
		var sz_f := frng.randf_range(0.92, 1.28)
		var ry_f := float(frng.randi() % 4) * (PI * 0.5)
		far_xfs.append(Transform3D(Basis(Vector3.UP, ry_f).scaled(Vector3(sx_f, sy_f, sz_f)), Vector3(op.x, 0.0, op.y)))
	if _bldg_meshes.size() > 2 and _bldg_meshes[2] != null:
		_add_multimesh(geo, _bldg_meshes[2], far_xfs, [], false, 3200.0)
	# Iconic Odaiba Ferris Wheel Silhouette framing East side of S12 (with dark-steel A-frame legs!) + Glowing Far-Shore Night Waterfront Ribbon
	_far_shore_lit_mat = _mk_std(Color(0.95, 0.84, 0.58), 0.1, 0.35, Color(1.0, 0.78, 0.38), 0.0)
	var wheel_mesh := TorusMesh.new(); wheel_mesh.inner_radius = 44.0; wheel_mesh.outer_radius = 49.0; wheel_mesh.rings = 24; wheel_mesh.ring_segments = 6
	wheel_mesh.material = _far_shore_lit_mat
	var wheel_mi := MeshInstance3D.new(); wheel_mi.mesh = wheel_mesh
	wheel_mi.position = Vector3(1210.0, 58.0, 445.0); wheel_mi.rotation_degrees = Vector3(90.0, 28.0, 0.0)
	wheel_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wheel_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	geo.add_child(wheel_mi)
	var wheel_leg_mat := _mk_std(Color(0.24, 0.27, 0.32), 0.58, 0.44)
	var w_bas := Basis(Vector3.UP, deg_to_rad(28.0))
	var w_leg_xfs: Array[Transform3D] = [
		Transform3D(w_bas * Basis(Vector3.RIGHT, deg_to_rad(18.0)).scaled_local(Vector3(3.2, 62.0, 3.2)), Vector3(1210.0, 29.0, 445.0) + w_bas * Vector3(0.0, 0.0, -14.0)),
		Transform3D(w_bas * Basis(Vector3.RIGHT, deg_to_rad(-18.0)).scaled_local(Vector3(3.2, 62.0, 3.2)), Vector3(1210.0, 29.0, 445.0) + w_bas * Vector3(0.0, 0.0, 14.0)),
		Transform3D(w_bas.scaled_local(Vector3(24.0, 3.0, 40.0)), Vector3(1210.0, 1.5, 445.0)),
	]
	_add_box_multimesh(geo, wheel_leg_mat, w_leg_xfs, false)
	var shore_lit_xfs: Array[Transform3D] = []
	for si in range(28):
		var sz_l := 130.0 + float(si) * 21.0
		shore_lit_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.2, 4.5 + frng.randf_range(0.0, 14.0), 11.0)), Vector3(744.0 + frng.randf_range(0.0, 18.0), 9.0, sz_l)))
	_add_box_multimesh(geo, _far_shore_lit_mat, shore_lit_xfs, false)

	# 2C. Solid Continuous Concrete Seawall Parapet + Coping Cap Trim + Coastal Guardrail (H=5.0m above deck, drops to Y=-3.2m below sea!)
	var perim_wall_mat := _mk_tex_mat("stone_retaining_albedo.png", "stone_retaining_normal.png", "", Vector3(0.18, 0.18, 0.18), 0.88, false)
	perim_wall_mat.albedo_color = Color(0.54, 0.58, 0.62)
	var perim_cap_mat := _mk_std(Color(0.76, 0.79, 0.82), 0.10, 0.76)
	var perim_rail_mat := _mk_std(Color(0.20, 0.24, 0.29), 0.62, 0.42)
	var perim_col := StaticBody3D.new(); perim_col.name = "OuterPerimeterWalls_L1"
	perim_col.collision_layer = 1; perim_col.collision_mask = 0; geo.add_child(perim_col)
	var perim_xfs: Array[Transform3D] = []
	var cap_xfs: Array[Transform3D] = []
	var rail_xfs: Array[Transform3D] = []
	for pw in [
		[Vector3(4.5, 8.2, 1665.0), Vector3(-1458.0, 0.9, -627.5), Vector3(-1458.0, 11.0, -627.5), Vector3(4.5, 22.0, 1665.0)],
		[Vector3(1712.0, 8.2, 4.5), Vector3(-604.0, 0.9, -1458.0), Vector3(-604.0, 11.0, -1458.0), Vector3(1712.0, 22.0, 4.5)],
		[Vector3(1310.0, 8.2, 4.5), Vector3(-805.0, 0.9, 203.0),   Vector3(-805.0, 11.0, 203.0),   Vector3(1310.0, 22.0, 4.5)],
		[Vector3(4.5, 8.2, 1110.0), Vector3(250.5, 0.9, -905.0),   Vector3(250.5, 11.0, -905.0),   Vector3(4.5, 22.0, 1110.0)],
		[Vector3(4.5, 8.2, od_r.size.y), Vector3(od_r.end.x - 2.0, 0.9, od_center.y), Vector3(od_r.end.x - 2.0, 11.0, od_center.y), Vector3(4.5, 22.0, od_r.size.y)],
		[Vector3(od_r.size.x, 8.2, 4.5), Vector3(od_center.x, 0.9, od_r.end.y - 2.0), Vector3(od_center.x, 11.0, od_r.end.y - 2.0), Vector3(od_r.size.x, 22.0, 4.5)],
		[Vector3(od_r.size.x, 8.2, 4.5), Vector3(od_center.x, 0.9, od_r.position.y + 2.0), Vector3(od_center.x, 11.0, od_r.position.y + 2.0), Vector3(od_r.size.x, 22.0, 4.5)],
	]:
		var psz: Vector3 = pw[0]; var psp: Vector3 = pw[1]; var cp: Vector3 = pw[2]; var csz: Vector3 = pw[3]
		perim_xfs.append(Transform3D(Basis.IDENTITY.scaled(psz), psp))
		var cap_sz := Vector3(psz.x + 1.0, 0.72, psz.z + 1.0)
		cap_xfs.append(Transform3D(Basis.IDENTITY.scaled(cap_sz), Vector3(psp.x, 5.26, psp.z)))
		var is_ew_wall := psz.x > psz.z
		var rl_sz := Vector3(psz.x, 0.35, 0.55) if is_ew_wall else Vector3(0.55, 0.35, psz.z)
		rail_xfs.append(Transform3D(Basis.IDENTITY.scaled(rl_sz), Vector3(psp.x, 6.25, psp.z)))
		var cs_pw := CollisionShape3D.new(); var bx_pw := BoxShape3D.new(); bx_pw.size = csz
		cs_pw.shape = bx_pw; cs_pw.position = cp; perim_col.add_child(cs_pw)
	_add_box_multimesh(geo, perim_wall_mat, perim_xfs, false)
	_add_box_multimesh(geo, perim_cap_mat, cap_xfs, false)
	_add_box_multimesh(geo, perim_rail_mat, rail_xfs, false)

	# 3. Sparkling Animated Megalo Bay Ocean Surface (Y = -2.4m, huge coastal horizon!)
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = SH_WATER
	_water_mat.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	_water_mat.set_shader_parameter("wave_lut", GlbLoaderUtil.get_wave_grad_lut_rgba8())
	_water_mat.set_shader_parameter("night_factor", _night_factor)
	var water_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(7600.0, 7600.0); pm.subdivide_width = 8; pm.subdivide_depth = 8
	water_mi.mesh = pm
	water_mi.position = Vector3(200.0, -2.4, -100.0)
	water_mi.material_override = _water_mat
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	geo.add_child(water_mi)


func _build_hq_compound_plinth_and_parks() -> void:
	## Iconic 2004 Toei DekaBase HQ Plinth, Stepped Promenade, Viaduct Perimeter Railings,
	## Brick Planters & Landscaped Green Park Berms (tv_tokuonna_dekabase.jpg + crwl_033.jpg + uvfa_016.jpg!)
	var hq_ctx := Node3D.new(); hq_ctx.name = "DekaBase_HQ_Compound"; add_child(hq_ctx)

	# 1. Weathered Odaiba Architectural Grey Concrete Compound Deck (widened East to X=+89m for 5-Bay DekaMachine Launch Wing!)
	#    Cut out exact Elevator & F1<->B1 Stairwell openings so 0 outdoor concrete covers the subterranean staircase or elevator floor!
	const HQ_SHAFT_HOLES_P := [
		[-11.82, -7.38, 33.18, 37.62],
		[  4.98, 12.02, 30.18, 37.62],
	]
	var plinth_mat := _mk_ground_shader_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "plaza_concrete_orm.png", 0.08, Color(0.68, 0.71, 0.74))
	_add_slab_with_cutouts(hq_ctx, -64.0, 90.0, -37.5, 66.5, -0.13, 0.01, plinth_mat, false, 1, HQ_SHAFT_HOLES_P)

	# Subtle dark concrete apron slabs directly under DekaBase HQ paws + rear service deck
	var pad_dark := _mk_std(Color(0.32, 0.35, 0.38), 0.10, 0.82)
	_add_slab_with_cutouts(hq_ctx, -28.0, 28.0, 1.5, 49.5, -0.015, 0.025, pad_dark, false, 1, HQ_SHAFT_HOLES_P)

	# Crisp Japanese white runway & twin dark-steel guide-rail channels (tv_tokuonna_dekabase.jpg — NO neon cyan stripes!)
	var paint_white := _mk_std(Color(0.84, 0.86, 0.86), 0.04, 0.68)
	var paint_amber := _mk_std(Color(0.84, 0.66, 0.16), 0.06, 0.65)
	var guide_steel := _mk_std(Color(0.24, 0.27, 0.30), 0.62, 0.44)

	# Consolidated single Layer-16 StaticBody3D for all HQ compound low walls, aprons, gatehouses & planters (leaner Jolt broadphase!)
	var hq_col16 := StaticBody3D.new()
	hq_col16.name = "HQ_Compound_Colliders_L16"
	hq_col16.collision_layer = 16; hq_col16.collision_mask = 0
	hq_ctx.add_child(hq_col16)

	# Crawler Launch Track guide lines + expansion channels batched into GPU MultiMeshes (cast_shadow=OFF!)
	var white_xfs: Array[Transform3D] = []
	var amber_xfs: Array[Transform3D] = []
	for sx in [-18.5, -17.6, 17.6, 18.5]:
		var xf := Transform3D(Basis.IDENTITY.scaled(Vector3(0.34, 0.025, 42.0)), Vector3(sx, 0.014, -17.0))
		if absf(sx) > 18.0: amber_xfs.append(xf)
		else: white_xfs.append(xf)
	_add_box_multimesh(hq_ctx, paint_white, white_xfs, false, 360.0)
	_add_box_multimesh(hq_ctx, paint_amber, amber_xfs, false, 360.0)

	var steel_xfs: Array[Transform3D] = []
	for gz in [-35.8, -36.5]:
		steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(126.0, 0.03, 0.22)), Vector3(0.0, 0.016, gz)))
	_add_box_multimesh(hq_ctx, guide_steel, steel_xfs, false, 300.0)
	# Subtle pale architectural walkway strip leading to HQ Front Small Glass Door (-7.63, 0, +3.8)
	_add_box(hq_ctx, Vector3(1.85, 0.022, 14.8), Vector3(-7.63, 0.013, -4.0), _mk_std(Color(0.56, 0.60, 0.64), 0.08, 0.72), false, 1, Vector3.ZERO, false)

	# 1B. Grounded S.P.D. HQ Plaza Micro-Architecture (ra_04_Bike_Jeep_by_Base.jpg — breaks bare slab at eye level!)
	# Recessed dark-steel storm-drain trench grates, reflective perimeter bollards & 5-Bay launch threshold wheel-stops (3 MultiMeshes!)
	var drain_mat := _mk_std(Color(0.18, 0.20, 0.22), 0.68, 0.48)
	var drain_xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY.scaled(Vector3(144.0, 0.024, 0.55)), Vector3(12.0, 0.014, -34.2)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(56.0, 0.024, 0.50)), Vector3(56.0, 0.014, -12.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.48, 0.024, 34.0)), Vector3(-22.5, 0.014, -16.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.48, 0.024, 34.0)), Vector3( 22.5, 0.014, -16.0)),
	]
	_add_box_multimesh(hq_ctx, drain_mat, drain_xfs, false, 240.0)
	var bol_xfs: Array[Transform3D] = []
	var bol_cap_xfs: Array[Transform3D] = []
	for bx_b in [-36.0, -31.5, -27.0, -10.4, -4.8, 25.5, 86.5]:
		for bz_b in [-34.6, -24.0, -14.0]:
			if absf(bx_b + 7.6) < 3.6 and bz_b < -18.0:
				continue
			bol_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.22, 0.88, 0.22)), Vector3(bx_b, 0.44, bz_b)))
			bol_cap_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.24, 0.14, 0.24)), Vector3(bx_b, 0.72, bz_b)))
			var cs_bl := CollisionShape3D.new(); var bs_bl := BoxShape3D.new(); bs_bl.size = Vector3(0.28, 0.90, 0.28)
			cs_bl.shape = bs_bl; cs_bl.position = Vector3(bx_b, 0.45, bz_b); hq_col16.add_child(cs_bl)
	_add_box_multimesh(hq_ctx, guide_steel, bol_xfs, false, 180.0)
	_add_box_multimesh(hq_ctx, paint_amber, bol_cap_xfs, false, 180.0)
	# Tactical yellow-black bay guide bars & architectural concrete flank planters along East 5-Bay Launch Apron
	var bay_mark_xfs: Array[Transform3D] = []
	for bay_i in range(5):
		var b_x := 34.0 + float(bay_i) * 11.2
		bay_mark_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(6.8, 0.024, 0.45)), Vector3(b_x, 0.015, -32.8)))
		bay_mark_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.26, 0.024, 24.0)), Vector3(b_x - 4.8, 0.014, -20.5)))
	_add_box_multimesh(hq_ctx, paint_amber, bay_mark_xfs, false, 260.0)

	# 2. Iconic Stepped Concrete Promenade Edge along front of Compound (leaves East X=[+28..+84] open for 5-Bay DekaMachine Launch Gate!)
	var step_conc := _mk_std(Color(0.68, 0.70, 0.69), 0.04, 0.86)
	var step_xfs: Array[Transform3D] = []
	for side_x in [-44.5]:
		step_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(42.0, 0.34, 2.2)), Vector3(side_x, 0.17, -37.8)))
		step_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(42.0, 0.18, 1.4)), Vector3(side_x, 0.09, -39.4)))
		var cs_st := CollisionShape3D.new(); var bs_st := BoxShape3D.new(); bs_st.size = Vector3(42.0, 0.34, 2.2)
		cs_st.shape = bs_st; cs_st.position = Vector3(side_x, 0.17, -37.8); hq_col16.add_child(cs_st)
	_add_box_multimesh(hq_ctx, step_conc, step_xfs, false, 360.0)

	# 3. Continuous Dark-Steel Viaduct Perimeter Railings (leaves BOTH HQ Crawler Gate [-24..+24] & 5-Bay Hangar Launch Gate [+28..+84] open!)
	var fence_xforms: Array[Transform3D] = []
	# Continuous front viaduct parapet flanking the 44m Crawler Launch Gate + extending across frontage promenade!
	var fx := -114.0
	while fx <= 114.0:
		if absf(fx) >= 24.0 and not (fx > 27.0 and fx < 86.0):
			fence_xforms.append(Transform3D(Basis.IDENTITY, Vector3(fx, 0.0, -37.2)))
		fx += 6.0
	# Side compound railings flanking DekaBase HQ & East 5-Bay DekaMachine Launch Wing (X=+88.0!)
	for fz in [-30.0, -24.0, -18.0, -12.0, -6.0, 0.0, 6.0, 12.0, 18.0, 24.0, 30.0, 36.0, 42.0, 48.0, 54.0, 60.0]:
		fence_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-63.5, 0.0, fz)))
		fence_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3( 88.0, 0.0, fz)))
	# Bayside waterfront promenade railing along South Seawall (Z = +186.2)
	var bx := -144.0
	while bx <= 180.0:
		fence_xforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, 0.0, 186.2)))
		bx += 6.0
	_add_chunked_multimesh(hq_ctx, "Prop_Fence_Viaduct", fence_xforms, [], 560.0, false, 340.0)
	# Lightweight consolidated Layer-16 viaduct perimeter railing colliders (keeps BOTH Crawler Gate [-24..+24] & East Launch Gate [+27..+86] 100% open!)
	for rspec in [
		[Vector3(90.0, 1.25, 0.32), Vector3(-69.0, 0.625, -37.2)], # Front-West viaduct parapet (X in [-114..-24])
		[Vector3(28.0, 1.25, 0.32), Vector3(+100.0, 0.625, -37.2)], # Front-East viaduct parapet (X in [+86..+114])
		[Vector3(0.32, 1.25, 96.0), Vector3(-63.5, 0.625, +15.0)], # West compound perimeter fence
		[Vector3(0.32, 1.25, 96.0), Vector3(+88.0, 0.625, +15.0)], # East compound perimeter fence
	]:
		var cs_f := CollisionShape3D.new(); var bs_f := BoxShape3D.new(); bs_f.size = rspec[0]
		cs_f.shape = bs_f; cs_f.position = rspec[1]; hq_col16.add_child(cs_f)

	# 4. Sculpted Undulating 3D Japanese Park Hills with Interlocking Stone Retaining Walls & Access Stairs (crwl_034.jpg & uvfa_016.jpg!)
	var brick_mat := _mk_tex_mat("brick_planter_albedo.png", "brick_planter_normal.png", "", Vector3(0.32, 0.32, 0.32), 0.88)

	for hspec in HILL_SPECS:
		var hk: String = hspec[0]
		var hm: Mesh = _terrain_meshes.get(hk, null)
		if hm != null:
			var hi := MeshInstance3D.new()
			hi.name = hk
			hi.mesh = hm
			hi.position = Vector3(float(hspec[1]), 0.0, float(hspec[2]))
			hi.rotation.y = float(hspec[8])
			hi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hq_ctx.add_child(hi)
			# Layer 16 walkable trimesh so DekaMaster can climb the stairs & undulating hills while 88.5m Mecha walks freely!
			var sb := StaticBody3D.new(); sb.collision_layer = 16; sb.collision_mask = 0
			var cs := CollisionShape3D.new(); cs.shape = hm.create_trimesh_shape()
			sb.add_child(cs); hi.add_child(sb)

	# 4B. Natural Rugged Hillside Boulders embedded along sculpted hill slopes, ridges & front stair embankments!
	var bld_mesh: Mesh = _terrain_meshes.get("Prop_Boulder_Rock", null)
	if bld_mesh != null:
		var b_xfs: Array[Transform3D] = []
		var brng := RandomNumberGenerator.new(); brng.seed = 200455
		for hspec in HILL_SPECS:
			var cx: float = float(hspec[1]); var cz: float = float(hspec[2])
			var hw: float = float(hspec[3]) * 0.43; var hd: float = float(hspec[4]) * 0.43
			for _bi in range(14):
				var rk_x := cx + brng.randf_range(-hw, hw)
				var rk_z := cz + brng.randf_range(-hd, hd)
				var rk_y := _sample_park_hill_y(rk_x, rk_z) - 0.25
				var sc := Vector3(brng.randf_range(0.85, 2.05), brng.randf_range(0.65, 1.55), brng.randf_range(0.85, 1.95))
				b_xfs.append(Transform3D(Basis(Vector3.UP, brng.randf_range(0.0, TAU)).scaled(sc), Vector3(rk_x, rk_y, rk_z)))
		# Hero rock outcrops framing the front hillside slopes & access stair flanks visible from Frontage Road!
		for hero_rk in [
			Vector2(-75.5, -31.5), Vector2(-88.5, -31.0), Vector2(-71.0, -24.5), Vector2(-93.0, -22.0),
			Vector2(102.5, -31.5), Vector2(115.5, -31.0), Vector2( 98.0, -24.5), Vector2(147.0, -29.0),
		]:
			var hy := _sample_park_hill_y(hero_rk.x, hero_rk.y) - 0.22
			var sc_h := Vector3(brng.randf_range(1.2, 2.2), brng.randf_range(0.9, 1.6), brng.randf_range(1.1, 2.0))
			b_xfs.append(Transform3D(Basis(Vector3.UP, brng.randf_range(0.0, TAU)).scaled(sc_h), Vector3(hero_rk.x, hy, hero_rk.y)))
		_add_multimesh(hq_ctx, bld_mesh, b_xfs, [], false, 320.0)

	# 4C. Detailed S.P.D. Earth Branch Security Gatehouses (守衛室) batched into 1 MultiMesh + shared Layer-16 collider!
	var gate_mesh: Mesh = _terrain_meshes.get("Prop_SPD_Gatehouse", null)
	if gate_mesh != null:
		var gate_xfs: Array[Transform3D] = []
		for gcfg in [[Vector3(-29.5, 0.0, -33.2), PI], [Vector3(29.5, 0.0, -33.2), PI]]:
			var gp: Vector3 = gcfg[0]
			var gry: float = float(gcfg[1])
			gate_xfs.append(Transform3D(Basis(Vector3.UP, gry), gp))
			var gcs := CollisionShape3D.new(); var gbx := BoxShape3D.new(); gbx.size = Vector3(3.4, 3.2, 4.2)
			gcs.shape = gbx; gcs.position = gp + Vector3(0.0, 1.6, 0.0); hq_col16.add_child(gcs)
		_add_multimesh(hq_ctx, gate_mesh, gate_xfs, [], true, 340.0)

	# Iconic Brick Planter Boxes (1 MultiMesh + shared collider!) + Organic Multi-Lobe Sculpted Shrubs (1 MultiMesh!)
	var planter_cfgs := [
		Vector4(-32.0, -76.0, 14.0, 12.0), Vector4( 32.0, -76.0, 14.0, 12.0),
		Vector4(-32.0, -104.0, 10.0, 28.0), Vector4( 32.0, -104.0, 10.0, 28.0),
		Vector4(-32.0, -132.0, 10.0, 16.0), Vector4( 32.0, -132.0, 10.0, 16.0),
		Vector4(-50.0, -34.0, 16.0, 4.5), Vector4( 98.0, -34.0, 16.0, 4.5),
		Vector4(-36.0, -210.0, 10.0, 22.0), Vector4( 36.0, -210.0, 10.0, 22.0),
		Vector4(-36.0, -320.0, 10.0, 22.0), Vector4( 36.0, -320.0, 10.0, 22.0),
		Vector4(-36.0, -430.0, 10.0, 22.0), Vector4( 36.0, -430.0, 10.0, 22.0),
	]
	var shrub_mesh := _build_botanical_bush_mesh()
	var planter_xfs: Array[Transform3D] = []
	var shrub_xfs: Array[Transform3D] = []
	var shrub_cols: Array[Color] = []
	var srng := RandomNumberGenerator.new(); srng.seed = 3309
	var sh_tints := [Color(0.76, 0.88, 0.72), Color(0.88, 0.95, 0.78), Color(0.66, 0.78, 0.68), Color(0.94, 0.90, 0.74)]
	for pc in planter_cfgs:
		planter_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(pc.z, 0.72, pc.w)), Vector3(pc.x, 0.36, pc.y)))
		var pcs := CollisionShape3D.new(); var pbx := BoxShape3D.new(); pbx.size = Vector3(pc.z, 0.72, pc.w)
		pcs.shape = pbx; pcs.position = Vector3(pc.x, 0.36, pc.y); hq_col16.add_child(pcs)
		var nx_s := maxi(2, int(pc.z / 2.2))
		var nz_s := maxi(2, int(pc.w / 2.2))
		for ix in range(nx_s):
			for iz in range(nz_s):
				var sx_p: float = pc.x - pc.z * 0.40 + (float(ix) / maxf(1.0, float(nx_s - 1))) * pc.z * 0.80 + srng.randf_range(-0.35, 0.35)
				var sz_p: float = pc.y - pc.w * 0.40 + (float(iz) / maxf(1.0, float(nz_s - 1))) * pc.w * 0.80 + srng.randf_range(-0.35, 0.35)
				var sc_s := Vector3(srng.randf_range(1.1, 1.65), srng.randf_range(0.75, 1.25), srng.randf_range(1.1, 1.65))
				shrub_xfs.append(Transform3D(Basis(Vector3.UP, srng.randf_range(0.0, TAU)).scaled(sc_s), Vector3(sx_p, 0.88, sz_p)))
				shrub_cols.append(sh_tints[srng.randi() % sh_tints.size()])
	_add_box_multimesh(hq_ctx, brick_mat, planter_xfs, false, 0.0)
	# Scatter lush flowering/green hillside undergrowth bushes along the sculpted hills too!
	for hspec in HILL_SPECS:
		var cx: float = float(hspec[1]); var cz: float = float(hspec[2])
		var hw: float = float(hspec[3]) * 0.44; var hd: float = float(hspec[4]) * 0.44
		for _si in range(18):
			var ux := cx + srng.randf_range(-hw, hw)
			var uz := cz + srng.randf_range(-hd, hd)
			var uy := _sample_park_hill_y(ux, uz) + 0.12
			var sc_u := Vector3(srng.randf_range(1.0, 2.2), srng.randf_range(0.65, 1.35), srng.randf_range(1.0, 2.2))
			shrub_xfs.append(Transform3D(Basis(Vector3.UP, srng.randf_range(0.0, TAU)).scaled(sc_u), Vector3(ux, uy, uz)))
			shrub_cols.append(sh_tints[srng.randi() % sh_tints.size()])
	_add_chunked_multimesh(hq_ctx, shrub_mesh, shrub_xfs, shrub_cols, 580.0, false, 320.0)


func _mk_road_shader_mat(road_mode: int, w: float, l: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SH_ROAD
	sm.set_shader_parameter("tex_albedo", GlbLoaderUtil.load_runtime_texture(TEX_DIR + "asphalt_albedo.png"))
	sm.set_shader_parameter("tex_normal", GlbLoaderUtil.load_runtime_texture(TEX_DIR + "asphalt_normal.png"))
	sm.set_shader_parameter("tex_orm",    GlbLoaderUtil.load_runtime_texture(TEX_DIR + "asphalt_orm.png"))
	sm.set_shader_parameter("noise_lut",  GlbLoaderUtil.get_noise_lut_rg8())
	sm.set_shader_parameter("road_mode", road_mode)
	sm.set_shader_parameter("road_width", w)
	sm.set_shader_parameter("road_length", l)
	sm.set_shader_parameter("night_factor", _night_factor)
	_road_shader_mats.append(sm)
	return sm


func _build_road_network_and_crosswalks() -> void:
	## Fully GPU-Instanced Japanese Road Network: collapses 78 individual MeshInstance3D nodes & 17 ShaderMaterials
	## down to 5 MultiMesh draw calls & 4 shared ShaderMaterials (pixel-identical via INSTANCE_CUSTOM!)
	var rd_root := Node3D.new(); rd_root.name = "JapaneseRoadNetwork"; add_child(rd_root)

	var m_road_m0 := _mk_road_shader_mat(0, 48.0, 48.0)
	var m_road_m1 := _mk_road_shader_mat(1, 20.0, 200.0)
	var m_road_m2 := _mk_road_shader_mat(2, 24.0, 200.0)
	var m_road_m3 := _mk_road_shader_mat(3, 44.0, 5.2)

	var r1_xfs: Array[Transform3D] = []; var r1_cus: Array[Color] = []
	var r2_xfs: Array[Transform3D] = []; var r2_cus: Array[Color] = []
	var idx := 0
	for rd in MegaloCityLayout.ROADS:
		var a: Vector2 = rd["a"]; var b: Vector2 = rd["b"]
		var w: float = float(rd["w"]); var mode: int = int(rd["mode"])
		var dv := b - a; var length := dv.length(); var mid := (a + b) * 0.5
		var is_ns := absf(dv.x) < absf(dv.y)
		# Cleanly separated Y offsets eliminating coplanar z-fighting across 1.5km aerial views:
		# ground slab 0.00 | E-W avenues 0.08 | N-S / outer highways 0.105 (Central Blvd 0.115) | intersections 0.135 | markings 0.16
		var y_off := 0.105 if is_ns else 0.080
		if idx == 0: y_off = 0.115
		var bas := (Basis.IDENTITY if is_ns else Basis(Vector3.UP, PI * 0.5)).scaled_local(Vector3(w, 1.0, length))
		var xf := Transform3D(bas, Vector3(mid.x, y_off, mid.y))
		var cd := Color(w, length, 0.0, 0.0)
		if mode == 1: r1_xfs.append(xf); r1_cus.append(cd)
		else: r2_xfs.append(xf); r2_cus.append(cd)
		idx += 1

	var pm_unit1 := PlaneMesh.new(); pm_unit1.size = Vector2.ONE; pm_unit1.subdivide_depth = 4; pm_unit1.material = m_road_m1
	var pm_unit2 := PlaneMesh.new(); pm_unit2.size = Vector2.ONE; pm_unit2.subdivide_depth = 6; pm_unit2.material = m_road_m2
	_add_multimesh_custom(rd_root, pm_unit1, r1_xfs, r1_cus, false)
	_add_multimesh_custom(rd_root, pm_unit2, r2_xfs, r2_cus, false)

	# Auto-generated plain asphalt intersection pads batched into 1 single MultiMesh draw call!
	var ns_roads: Array[Dictionary] = []
	var ew_roads: Array[Dictionary] = []
	for rd in MegaloCityLayout.ROADS:
		var a: Vector2 = rd["a"]; var b: Vector2 = rd["b"]
		if absf(a.x - b.x) < 1.0: ns_roads.append(rd)
		else: ew_roads.append(rd)
	var int_xfs: Array[Transform3D] = []; var int_cus: Array[Color] = []
	for nr in ns_roads:
		var nx: float = (nr["a"] as Vector2).x
		var nz0: float = minf((nr["a"] as Vector2).y, (nr["b"] as Vector2).y) - 6.0
		var nz1: float = maxf((nr["a"] as Vector2).y, (nr["b"] as Vector2).y) + 6.0
		var nw: float = float(nr["w"])
		for er in ew_roads:
			var ez: float = (er["a"] as Vector2).y
			var ex0: float = minf((er["a"] as Vector2).x, (er["b"] as Vector2).x) - 6.0
			var ex1: float = maxf((er["a"] as Vector2).x, (er["b"] as Vector2).x) + 6.0
			var ew: float = float(er["w"])
			if nx >= ex0 and nx <= ex1 and ez >= nz0 and ez <= nz1:
				int_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(nw + 1.0, 1.0, ew + 1.0)), Vector3(nx, 0.135, ez)))
				int_cus.append(Color(nw + 1.0, ew + 1.0, 0.0, 0.0))
	var pm_int := PlaneMesh.new(); pm_int.size = Vector2.ONE; pm_int.material = m_road_m0
	_add_multimesh_custom(rd_root, pm_int, int_xfs, int_cus, false)

	# Crisp Raised Japanese Concrete Sidewalks (+0.20m curbs) using 1-pass World-XZ PBR shader -> 3x fewer taps!
	var curb_mat := _mk_ground_shader_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "plaza_concrete_orm.png", 0.12, Color(0.84, 0.86, 0.85))
	var curb_xfs: Array[Transform3D] = []
	for sx_side in [[-116.0, 178.0], [116.0, 178.0]]:
		var cx_s: float = float(sx_side[0]); var cw_s: float = float(sx_side[1])
		curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(cw_s, 0.20, 3.2)), Vector3(cx_s, 0.10, -38.6)))
		curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(cw_s, 0.20, 4.4)), Vector3(cx_s, 0.10, -66.2)))
	for seg_b in [[-74.0, -142.0], [-170.0, -252.0], [-280.0, -362.0], [-390.0, -472.0]]:
		var z0: float = float(seg_b[0]); var z1: float = float(seg_b[1])
		var mid_z := (z0 + z1) * 0.5; var len_z := absf(z1 - z0)
		for side_x in [-25.6, 25.6]:
			curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(4.2, 0.20, len_z)), Vector3(side_x, 0.10, mid_z)))
	_add_box_multimesh(rd_root, curb_mat, curb_xfs, false, 480.0)

	# Crisp Japanese WHITE Zebra Crosswalks batched into 1 single MultiMesh draw call!
	var cw_xfs: Array[Transform3D] = []; var cw_cus: Array[Color] = []
	for cz in [-52.0, -155.0, -265.0, -375.0, -485.0]:
		for dz in [-15.2, 15.2]:
			if cz == -52.0 and dz > 0.0:
				continue
			cw_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(42.0, 1.0, 5.0)), Vector3(0.0, 0.160, cz + dz)))
			cw_cus.append(Color(44.0, 5.2, 0.0, 0.0))
		for dx in [-26.2, 26.2]:
			cw_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5).scaled_local(Vector3(20.0, 1.0, 4.4)), Vector3(dx, 0.160, cz)))
			cw_cus.append(Color(20.0, 4.6, 0.0, 0.0))
	var pm_cw := PlaneMesh.new(); pm_cw.size = Vector2.ONE; pm_cw.material = m_road_m3
	_add_multimesh_custom(rd_root, pm_cw, cw_xfs, cw_cus, false, 480.0)


func _build_shuto_expressway_viaduct() -> void:
	## GPU-Instanced Tokyo Shuto-Expressway Elevated Highway (116 individual nodes -> 6 MultiMesh draw calls!)
	var shuto := Node3D.new(); shuto.name = "ShutoExpressway_Viaduct"; add_child(shuto)
	var deck_h := 18.5
	var deck_w := 17.5
	var m_conc := _mk_tex_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "", Vector3(0.10, 0.10, 0.10), 0.88, false)
	m_conc.albedo_color = Color(0.68, 0.70, 0.71)
	var m_wall := _mk_tex_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "", Vector3(0.14, 0.14, 0.14), 0.82, false)
	m_wall.albedo_color = Color(0.80, 0.82, 0.83)
	_shuto_sign_mat = _build_shuto_sign_material()
	var m_sign := _shuto_sign_mat
	var m_road := _mk_road_shader_mat(2, deck_w - 2.0, 100.0)
	var m_junc := _mk_road_shader_mat(0, deck_w, deck_w)

	var conc_near_xfs: Array[Transform3D] = []
	var conc_far_xfs: Array[Transform3D] = []
	var wall_xfs: Array[Transform3D] = []
	var sign_xfs: Array[Transform3D] = []
	var road_xfs: Array[Transform3D] = []; var road_cus: Array[Color] = []

	var pier_col := StaticBody3D.new()
	pier_col.name = "ShutoPiers_Colliders"
	pier_col.collision_layer = 1; pier_col.collision_mask = 0
	shuto.add_child(pier_col)

	var pts := MegaloCityLayout.SHUTO_VIADUCT
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		var dv := b - a; var L := dv.length(); var mid := (a + b) * 0.5
		var yaw := atan2(dv.x, dv.y)
		var seg_xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, deck_h, mid.y))
		var seg_near := Vector2(mid.x, mid.y + 100.0).length() < 340.0

		var deck_xf := seg_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(deck_w, 2.2, L + 1.2)), Vector3(0.0, -1.1, 0.0))
		if seg_near: conc_near_xfs.append(deck_xf)
		else: conc_far_xfs.append(deck_xf)

		for sx in [-1.0, 1.0]:
			wall_xfs.append(seg_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(0.75, 1.85, L - 0.8)), Vector3(sx * (deck_w * 0.5 - 0.35), 0.9, 0.0)))
		road_xfs.append(seg_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(deck_w - 1.6, 1.0, L + 1.0)), Vector3(0.0, 0.08, 0.0)))
		road_cus.append(Color(deck_w - 2.0, L, 0.0, 0.0))

		var n_piers := maxi(2, int(L / 52.0))
		for pi in range(n_piers):
			var t := (float(pi) + 0.5) / float(n_piers)
			var lz := (t - 0.5) * L
			var wp_pier := seg_xf * Vector3(0.0, -deck_h * 0.5 - 0.8, lz)
			var p_near := Vector2(wp_pier.x, wp_pier.z + 100.0).length() < 340.0
			var p_xf := seg_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(3.4, deck_h - 1.8, 3.0)), Vector3(0.0, -deck_h * 0.5 - 0.8, lz))
			var cap_xf := seg_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(13.5, 2.2, 3.4)), Vector3(0.0, -2.8, lz))
			if p_near:
				conc_near_xfs.append(p_xf); conc_near_xfs.append(cap_xf)
			else:
				conc_far_xfs.append(p_xf); conc_far_xfs.append(cap_xf)
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(3.4, deck_h - 1.8, 3.0)
			cs.shape = bx; cs.position = wp_pier; cs.rotation.y = yaw
			pier_col.add_child(cs)
			if pi % 3 == 1:
				for sx in [-8.4, 8.4]:
					wall_xfs.append(seg_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(0.45, 7.2, 0.45)), Vector3(sx, 3.6, lz)))
				wall_xfs.append(seg_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(17.2, 0.55, 0.45)), Vector3(0.0, 7.1, lz)))
				sign_xfs.append(seg_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(6.8, 2.4, 0.22)), Vector3(0.0, 6.2, lz - 0.25)))

	_add_box_multimesh(shuto, m_conc, conc_near_xfs, true)
	_add_box_multimesh(shuto, m_conc, conc_far_xfs, false)
	_add_box_multimesh(shuto, m_wall, wall_xfs, false)
	_add_box_multimesh(shuto, m_sign, sign_xfs, false)
	var pm_shuto := PlaneMesh.new(); pm_shuto.size = Vector2.ONE; pm_shuto.material = m_road
	_add_multimesh_custom(shuto, pm_shuto, road_xfs, road_cus, false)

	# Smooth octagonal joint deck pads batched into 2 tiny MultiMeshes!
	var cyl := CylinderMesh.new(); cyl.top_radius = deck_w * 0.52; cyl.bottom_radius = deck_w * 0.52; cyl.height = 2.15; cyl.radial_segments = 12; cyl.material = m_conc
	var cp := CylinderMesh.new(); cp.top_radius = deck_w * 0.48; cp.bottom_radius = deck_w * 0.48; cp.height = 0.08; cp.radial_segments = 12; cp.material = m_junc
	var j_xfs: Array[Transform3D] = []; var jc_xfs: Array[Transform3D] = []
	for ji in range(1, pts.size() - 1):
		var jp: Vector2 = pts[ji]
		j_xfs.append(Transform3D(Basis.IDENTITY, Vector3(jp.x, deck_h - 1.04, jp.y)))
		jc_xfs.append(Transform3D(Basis.IDENTITY, Vector3(jp.x, deck_h + 0.08, jp.y)))
	_add_multimesh(shuto, cyl, j_xfs, [], false)
	_add_multimesh(shuto, cp, jc_xfs, [], false)

	# Elevated Shuto Expressway Cobra Streetlamps along deck parapet (1 MultiMesh draw!)
	var sh_lamp_xfs: Array[Transform3D] = []
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		var dv := b - a; var L := dv.length(); var mid := (a + b) * 0.5
		var yaw := atan2(dv.x, dv.y)
		var seg_xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, deck_h, mid.y))
		var n_l := maxi(2, int(L / 46.0))
		for li in range(n_l):
			var lz := ((float(li) + 0.5) / float(n_l) - 0.5) * L
			sh_lamp_xfs.append(seg_xf * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-deck_w * 0.46, 0.5, lz)))
			sh_lamp_xfs.append(seg_xf * Transform3D(Basis(Vector3.UP,  PI * 0.5), Vector3( deck_w * 0.46, 0.5, lz)))
	_add_multimesh(shuto, "Prop_Streetlamp_Gooseneck", sh_lamp_xfs, [], false, 560.0)


func _build_rainbow_suspension_bridge() -> void:
	## Fully GPU-Instanced Odaiba Rainbow Bridge (149 individual nodes -> 6 GPU draw calls! Pixel-identical!)
	var br := Node3D.new(); br.name = "MegaloBay_RainbowBridge"; add_child(br)
	var a := MegaloCityLayout.BRIDGE_START
	var b := MegaloCityLayout.BRIDGE_END
	var dv := b - a; var L := dv.length(); var mid := (a + b) * 0.5; var yaw := atan2(dv.x, dv.y)

	var m_steel := _mk_std(Color(0.88, 0.90, 0.93), 0.28, 0.34)
	var m_conc  := _mk_std(Color(0.62, 0.65, 0.68), 0.06, 0.82)
	var m_cable := _mk_std(Color(0.56, 0.60, 0.66), 0.52, 0.32)
	var m_road  := _mk_road_shader_mat(2, 22.0, L)
	_bridge_light_mat = _mk_std(Color(0.95, 0.98, 1.0), 0.1, 0.2, Color(0.82, 0.94, 1.0), 0.4)

	# 1. Twin 86m White Suspension Pylons + always-visible red aircraft warning light beacons
	var tw_xforms: Array[Transform3D] = []
	var br_beacon_xfs: Array[Transform3D] = []
	var br_tw_bas := Basis(Vector3.UP, yaw + PI * 0.5)
	for tp: Vector2 in MegaloCityLayout.BRIDGE_TOWERS:
		tw_xforms.append(Transform3D(br_tw_bas, Vector3(tp.x, -2.5, tp.y)))
		var t_right := Basis(Vector3.UP, yaw) * Vector3(13.8, 0.0, 0.0)
		br_beacon_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.4, 3.4, 3.4)), Vector3(tp.x, 86.2, tp.y) + t_right))
		br_beacon_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.4, 3.4, 3.4)), Vector3(tp.x, 86.2, tp.y) - t_right))
	_add_multimesh(br, "Prop_RainbowBridge_Tower", tw_xforms, [], false)
	var br_bcn_mesh := SphereMesh.new(); br_bcn_mesh.radius = 0.5; br_bcn_mesh.height = 1.0; br_bcn_mesh.radial_segments = 8; br_bcn_mesh.rings = 4
	br_bcn_mesh.material = _beacon_mat
	_add_multimesh(br, br_bcn_mesh, br_beacon_xfs, [], false)

	# 2. Double-Deck White/Silver Truss Span + Concrete Anchorages + West & East Odaiba Sloped Approach Ramps!
	var span := Node3D.new()
	span.position = Vector3(mid.x, 21.5, mid.y)
	span.rotation.y = yaw
	br.add_child(span)
	_add_box(span, Vector3(26.0, 4.4, L), Vector3(0.0, -2.2, 0.0), m_steel, false, 1, Vector3.ZERO, false)
	# Crisp white/silver upper deck side girders for unmistakable aerial readability over Tokyo Bay
	_add_box_multimesh(span, m_steel, [
		Transform3D(Basis.IDENTITY.scaled(Vector3(1.1, 2.2, L)), Vector3(-12.6, 0.5, 0.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(1.1, 2.2, L)), Vector3( 12.6, 0.5, 0.0)),
	], false)

	var conc_xfs: Array[Transform3D] = []
	for end_z in [-L * 0.5, L * 0.5]:
		conc_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(32.0, 26.0, 22.0)), Vector3(0.0, -12.0, end_z)))

	var ramp_len := 118.0
	var ramp_pitch := atan2(21.5, ramp_len)
	var ramp_z := -L * 0.5 - ramp_len * 0.5
	var ramp_rot := Basis(Vector3.RIGHT, -ramp_pitch)
	conc_xfs.append(Transform3D(ramp_rot.scaled_local(Vector3(22.5, 2.4, ramp_len)), Vector3(0.0, -11.4, ramp_z)))
	for rp_i in range(1, 4):
		var t := float(rp_i) / 4.0
		var ph := 21.5 * (1.0 - t)
		conc_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(16.0, ph, 3.2)), Vector3(0.0, -21.5 + ph * 0.5, -L * 0.5 - ramp_len * t)))
	# East Odaiba approach ramp grounding BRIDGE_END solidly onto Odaiba landmass (clears S12 center (960, 320)!)
	var east_ramp_len := 86.0
	var east_pitch := atan2(21.5, east_ramp_len)
	var east_ramp_z := L * 0.5 + east_ramp_len * 0.5
	var east_ramp_rot := Basis(Vector3.RIGHT, east_pitch)
	conc_xfs.append(Transform3D(east_ramp_rot.scaled_local(Vector3(22.5, 2.4, east_ramp_len)), Vector3(0.0, -11.4, east_ramp_z)))
	for rp_e in range(1, 3):
		var te := float(rp_e) / 3.0
		var phe := 21.5 * (1.0 - te)
		conc_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(16.0, phe, 3.2)), Vector3(0.0, -21.5 + phe * 0.5, L * 0.5 + east_ramp_len * te)))
	_add_box_multimesh(span, m_conc, conc_xfs, false)

	# All three bridge road surfaces (main deck + west ramp + east Odaiba ramp) in 1 MultiMesh draw call!
	var br_road_xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY.scaled(Vector3(22.0, 1.0, L)), Vector3(0.0, 0.10, 0.0)),
		Transform3D(ramp_rot, Vector3(0.0, -11.4, ramp_z)) * Transform3D(Basis.IDENTITY.scaled(Vector3(20.5, 1.0, ramp_len)), Vector3(0.0, 1.24, 0.0)),
		Transform3D(east_ramp_rot, Vector3(0.0, -11.4, east_ramp_z)) * Transform3D(Basis.IDENTITY.scaled(Vector3(20.5, 1.0, east_ramp_len)), Vector3(0.0, 1.24, 0.0)),
	]
	var br_road_cus: Array[Color] = [Color(22.0, L, 0.0, 0.0), Color(20.5, ramp_len, 0.0, 0.0), Color(20.5, east_ramp_len, 0.0, 0.0)]
	var pm_br := PlaneMesh.new(); pm_br.size = Vector2.ONE; pm_br.material = m_road
	_add_multimesh_custom(span, pm_br, br_road_xfs, br_road_cus, false)

	var light_xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.45, 0.65, L)), Vector3(-12.6, 0.7, 0.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.45, 0.65, L)), Vector3( 12.6, 0.7, 0.0)),
	]
	_add_box_multimesh(span, _bridge_light_mat, light_xfs, false)

	# 3. ALL 136 Catenary Suspension Cables & Vertical Hangers collapsed into 1 SINGLE GPU MultiMesh draw call!
	var cable_xfs: Array[Transform3D] = []
	var t1_z := -L * 0.5 + a.distance_to(MegaloCityLayout.BRIDGE_TOWERS[0])
	var t2_z := -L * 0.5 + a.distance_to(MegaloCityLayout.BRIDGE_TOWERS[1])
	var crown_y := 60.2
	for side_x in [-13.8, 13.8]:
		var c_segs := 16
		for ci in range(c_segs):
			var u0 := float(ci) / float(c_segs); var u1 := float(ci + 1) / float(c_segs)
			var z0 := lerpf(t1_z, t2_z, u0); var z1 := lerpf(t1_z, t2_z, u1)
			var y0 := 4.5 + (crown_y - 4.5) * pow(2.0 * u0 - 1.0, 2.0)
			var y1 := 4.5 + (crown_y - 4.5) * pow(2.0 * u1 - 1.0, 2.0)
			cable_xfs.append(_cable_box_xform(Vector3(side_x, y0, z0), Vector3(side_x, y1, z1), 0.85))
			if ci > 0:
				cable_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.42, y0, 0.42)), Vector3(side_x, y0 * 0.5, z0)))
		for back_pair in [[t1_z, -L * 0.5], [t2_z, L * 0.5]]:
			var zb0: float = float(back_pair[0]); var zb1: float = float(back_pair[1])
			var b_segs := 10
			for bi in range(b_segs):
				var u0 := float(bi) / float(b_segs); var u1 := float(bi + 1) / float(b_segs)
				var z0 := lerpf(zb0, zb1, u0); var z1 := lerpf(zb0, zb1, u1)
				var y0 := 2.0 + (crown_y - 2.0) * pow(1.0 - u0, 1.55)
				var y1 := 2.0 + (crown_y - 2.0) * pow(1.0 - u1, 1.55)
				cable_xfs.append(_cable_box_xform(Vector3(side_x, y0, z0), Vector3(side_x, y1, z1), 0.82))
				if bi > 0 and bi < b_segs:
					cable_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.40, y0, 0.40)), Vector3(side_x, y0 * 0.5, z0)))
	_add_box_multimesh(span, m_cable, cable_xfs, false)

	# 4. Iconic Rainbow Bridge Illuminated Suspension Cable Beads & Pylon Uplight Strips (Night Odaiba landmark!)
	_bridge_bead_mat = _mk_std(Color(0.95, 0.98, 1.0), 0.1, 0.2, Color(0.86, 0.95, 1.0), 0.2)
	var bead_xfs: Array[Transform3D] = []
	for side_x in [-13.8, 13.8]:
		for ci in range(1, 16):
			var u0 := float(ci) / 16.0
			var z0 := lerpf(t1_z, t2_z, u0)
			var y0 := 4.8 + (crown_y - 4.5) * pow(2.0 * u0 - 1.0, 2.0)
			bead_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.15, 1.15, 1.15)), Vector3(side_x, y0, z0)))
	for tp_z in [t1_z, t2_z]:
		for sx in [-14.2, 14.2]:
			bead_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.1, 72.0, 1.1)), Vector3(sx, 26.0, tp_z)))
	_add_box_multimesh(span, _bridge_bead_mat, bead_xfs, false)


func _build_harbor_port_and_containers() -> void:
	## East Megalo Bay Industrial Port: Red/White Gantry Cranes (ep49/e_002.jpg!) + Stacked Shipping Containers + Megalo Tower!
	var port := Node3D.new(); port.name = "MegaloBay_HarborAndLandmarks"; add_child(port)

	# 1. 4 Towering 38m Red-and-White Harbor Gantry Cranes — FIXED +PI*0.5 so booms extend OUT OVER MEGALO BAY WATER!
	var crane_xforms: Array[Transform3D] = []
	for cz in [-295.0, -210.0, -125.0, -40.0]:
		crane_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(318.0, 0.0, cz)))
	_add_multimesh(port, "Prop_HarborCrane", crane_xforms, [], false)

	# 1B. 2 Moored Container Cargo Freighters docked under harbor gantry booms + 2 Gliding Tokyo Bay Ferries!
	var ship_xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(346.0, -2.4, -225.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(346.0, -2.4, -82.0)),
	]
	_add_multimesh(port, "Prop_CargoShip", ship_xfs, [], false)
	var ferry_xfs: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(72.0)).scaled(Vector3(0.55, 0.55, 0.55)), Vector3(440.0, -2.4, 245.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-108.0)).scaled(Vector3(0.48, 0.48, 0.48)), Vector3(120.0, -2.4, 295.0)),
	]
	_bay_ferries_mmi = _add_multimesh(port, "Prop_CargoShip", ferry_xfs, [], false)

	# 2. Dense Stacked Maritime ISO Shipping Containers (realistic weathered deep maritime palette!)
	var cont_mesh := BoxMesh.new(); cont_mesh.size = Vector3(12.2, 2.6, 2.5)
	var m_cont := StandardMaterial3D.new()
	m_cont.albedo_color = Color.WHITE; m_cont.vertex_color_use_as_albedo = true
	m_cont.metallic = 0.24; m_cont.roughness = 0.74
	cont_mesh.material = m_cont

	var palette := [
		Color(0.46, 0.10, 0.08), # Deep Maritime Rust Red
		Color(0.08, 0.19, 0.36), # Deep NYK/Maersk Navy
		Color(0.54, 0.24, 0.07), # Industrial Burnt Orange
		Color(0.09, 0.26, 0.18), # Evergreen Deep Forest
		Color(0.36, 0.38, 0.40), # Weathered Charcoal Steel
	]
	var rng := RandomNumberGenerator.new(); rng.seed = 9012
	var c_xforms: Array[Transform3D] = []
	var c_cols: Array[Color] = []
	for row_z in [-322.0, -296.0, -264.0, -238.0, -202.0, -174.0, -142.0, -112.0, -76.0, -44.0, -12.0]:
		for col_i in range(6):
			var cx := 274.0 + float(col_i) * 3.05
			var stacks := rng.randi_range(1, 3)
			for sy in range(stacks):
				c_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(cx, 1.3 + float(sy) * 2.62, row_z)))
				c_cols.append(palette[rng.randi() % palette.size()])
	_add_multimesh(port, cont_mesh, c_xforms, c_cols, false, 750.0)

	# 3. Landmark 165m Megalo Communications Tower on the Northern Horizon (X = 0, Z = -705)!
	var tower_xforms: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -705.0))]
	_add_multimesh(port, "Prop_MegaloTower", tower_xforms, [], false)


func _build_megalo_city_buildings() -> void:
	## Instantiates 270+ realistic Japanese Tokusatsu buildings across 8 archetypes in just 8 GPU draw calls!
	var city_root := Node3D.new(); city_root.name = "MegaloCity_Skyline"; add_child(city_root)
	building_parcels = MegaloCityLayout.generate_building_parcels()

	# Approximate base footprint & height per archetype for crisp Jolt Physics colliders
	var base_dims := [
		Vector3(28.0, 74.0, 24.0), # 0: CurvedRibbedTower
		Vector3(26.0, 70.0, 24.0), # 1: TealGlassTower
		Vector3(30.0, 52.0, 18.0), # 2: WhiteSlitSlab
		Vector3(24.0, 28.0, 18.0), # 3: BeigeBalconyMidrise
		Vector3(24.0, 18.0, 16.0), # 4: OliveApartments
		Vector3(32.0, 92.0, 30.0), # 5: SteppedHighrise
		Vector3(28.0, 84.0, 26.0), # 6: CorporateGlassTwin
		Vector3(38.0, 13.0, 22.0), # 7: HarborWarehouse
	]

	# Split into Near Shadow-Casting (<380m) vs Far Silhouette (cast_shadow=OFF) for 60 FPS on GTX 1650!
	var near_buckets: Array[Array] = []
	var far_buckets: Array[Array] = []
	for _i in range(8):
		near_buckets.append([])
		far_buckets.append([])

	var col_body := StaticBody3D.new()
	col_body.name = "CityBuildings_Colliders"
	col_body.collision_layer = 1; col_body.collision_mask = 0
	city_root.add_child(col_body)

	# Conservative merged ArrayOccluder3D across solid opaque towers -> hardware-accurate zero-quality-loss occlusion culling!
	var occ_verts := PackedVector3Array()
	var occ_indices := PackedInt32Array()

	for p in building_parcels:
		var bt: int = clampi(int(p["type"]), 0, 7)
		var pos: Vector3 = p["pos"]
		var sc: Vector3 = p["scale"]
		var ry: float = float(p["rot_y"])
		var xf := Transform3D(Basis(Vector3.UP, ry).scaled(sc), pos)
		var is_infill := bool(p.get("infill", false))
		var is_near := Vector2(pos.x, pos.z + 140.0).length() < (120.0 if is_infill else 235.0)
		if is_near: near_buckets[bt].append(xf)
		else: far_buckets[bt].append(xf)

		var bd: Vector3 = base_dims[bt]
		var csz := Vector3(bd.x * sc.x, bd.y * sc.y, bd.z * sc.z)
		if bool(p.get("col", false)):
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new(); bx.size = csz
			cs.shape = bx
			cs.position = Vector3(pos.x, csz.y * 0.5, pos.z)
			cs.rotation.y = ry
			col_body.add_child(cs)
		# Conservative inset occluder box (-2.6m horiz, -4.0m top) so roof corners/chamfers can NEVER be over-occluded!
		if bt != 7 and csz.x > 10.0 and csz.y > 22.0 and csz.z > 10.0:
			var osz := Vector3(csz.x - 2.6, csz.y - 4.0, csz.z - 2.6)
			_append_occluder_box(occ_verts, occ_indices, Vector3(pos.x, osz.y * 0.5, pos.z), osz, ry)

	# Conservative inset occluder cores inside the 4 solid park hill retaining bases too!
	for hspec in HILL_SPECS:
		var hw: float = float(hspec[3]) - 4.0
		var hd: float = float(hspec[4]) - 4.0
		var hh: float = maxf(1.2, float(hspec[5]) * 0.92)
		_append_occluder_box(occ_verts, occ_indices, Vector3(float(hspec[1]), hh * 0.5, float(hspec[2])), Vector3(hw, hh, hd), 0.0)

	if not occ_verts.is_empty():
		var occ_res := ArrayOccluder3D.new()
		occ_res.set_arrays(occ_verts, occ_indices)
		var occ_inst := OccluderInstance3D.new()
		occ_inst.name = "CitySkyline_Occluder"
		occ_inst.occluder = occ_res
		city_root.add_child(occ_inst)

	# Sweet-spot quadrant chunking (360m near / 560m far + <=16 unchunked): preserves 100% behind-camera frustum & Embree culling while cutting micro-chunk draw calls!
	for bt in range(8):
		if bt < _bldg_meshes.size() and _bldg_meshes[bt] != null:
			if not near_buckets[bt].is_empty():
				var xfs_n: Array[Transform3D] = []
				for item in near_buckets[bt]: xfs_n.append(item)
				_add_chunked_multimesh(city_root, _bldg_meshes[bt], xfs_n, [], 360.0, true)
			if not far_buckets[bt].is_empty():
				var xfs_f: Array[Transform3D] = []
				for item in far_buckets[bt]: xfs_f.append(item)
				_add_chunked_multimesh(city_root, _bldg_meshes[bt], xfs_f, [], 960.0, false)


func _build_street_furniture_trees_and_traffic() -> void:
	## Human-scale Tokusatsu scale props (4.5m cars, 7.2m gooseneck streetlamps, guardrails,
	## traffic signals, utility poles, road signs & 350+ Japanese park trees) via GPU MultiMesh!
	var props := Node3D.new(); props.name = "StreetFurnitureAndNature"; add_child(props)
	var rng := RandomNumberGenerator.new(); rng.seed = 2004100

	# 1. 7.2m Curved Japanese Gooseneck Cobra-Head Streetlamps — FIXED: ZERO lamps inside central roadway or cross intersections!
	var lamp_xfs: Array[Transform3D] = []
	var lx := -208.0
	while lx <= 172.0:
		var clear_road := absf(lx) >= 34.0 and absf(lx + 220.0) > 14.0 and absf(lx - 185.0) > 14.0
		if clear_road:
			lamp_xfs.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(lx, 0.0, -39.8)))
			lamp_xfs.append(Transform3D(Basis(Vector3.UP, PI),  Vector3(lx, 0.0, -64.8)))
		lx += 24.0
	# Clean hero streetlamps bracketing the Frontage Promenade cleanly outside the 65m Crawler 5-Bay Launch & Recall Apron!
	for h_lx in [-32.5, 32.5]:
		lamp_xfs.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(h_lx, 0.0, -39.8)))
		lamp_xfs.append(Transform3D(Basis(Vector3.UP, PI),  Vector3(h_lx, 0.0, -64.8)))
	# Along Central Megalo Combat Boulevard (both sides X = ±24.2 from Z=-78 to -520)
	var lz := -78.0
	while lz >= -520.0:
		if not (absf(lz + 155.0) < 16.0 or absf(lz + 265.0) < 16.0 or absf(lz + 375.0) < 16.0 or absf(lz + 485.0) < 16.0):
			lamp_xfs.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-24.2, 0.0, lz)))
			lamp_xfs.append(Transform3D(Basis(Vector3.UP,  PI * 0.5), Vector3( 24.2, 0.0, lz)))
		lz -= 26.0
	# Along Bayside Promenade behind HQ
	var bx := -140.0
	while bx <= 170.0:
		lamp_xfs.append(Transform3D(Basis(Vector3.UP, PI), Vector3(bx, 0.0, 174.0)))
		bx += 28.0
	_add_chunked_multimesh(props, "Prop_Streetlamp_Gooseneck", lamp_xfs, [], 680.0, false, 440.0)

	# 2. Galvanized Japanese W-Beam Guardrails (crwl_011.jpg, crwl_014.jpg, crwl_033.jpg!)
	var gr_xfs: Array[Transform3D] = []
	# Frontage road curbs
	var gx := -190.0
	while gx <= 190.0:
		if absf(gx) > 24.0:
			gr_xfs.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(gx, 0.0, -40.8)))
			gr_xfs.append(Transform3D(Basis(Vector3.UP, PI),  Vector3(gx, 0.0, -63.8)))
		gx += 4.2
	# Central Boulevard sides between intersections
	for seg_pair in [[-74.0, -140.0], [-172.0, -248.0], [-282.0, -358.0], [-392.0, -468.0]]:
		var gz := float(seg_pair[0])
		while gz >= float(seg_pair[1]):
			gr_xfs.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-23.6, 0.0, gz)))
			gr_xfs.append(Transform3D(Basis(Vector3.UP,  PI * 0.5), Vector3( 23.6, 0.0, gz)))
			gz -= 4.2
	_add_chunked_multimesh(props, "Prop_Guardrail_WBeam", gr_xfs, [], 680.0, false, 280.0)

	# 2B. Deep Japanese Street Micro-Details: Steel Pedestrian Overpasses (歩道橋), Bus Shelters, Vending Machines & Tubular Guard-Fences!
	var ov_mesh: Mesh = _terrain_meshes.get("Prop_Pedestrian_Overpass", null)
	if ov_mesh != null:
		var ov_xfs: Array[Transform3D] = [
			Transform3D(Basis(Vector3.UP,  PI * 0.5), Vector3(-116.0, 0.0,  -52.0)), # West Frontage Arterial overpass (stairs go -X!)
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3( 114.0, 0.0,  -52.0)), # East Frontage Arterial overpass (stairs go +X!)
			Transform3D(Basis.IDENTITY,               Vector3(-220.0, 0.0, -105.0)), # West Financial Ave overpass
			Transform3D(Basis.IDENTITY,               Vector3( 185.0, 0.0, -105.0)), # East Harbor Ave overpass
		]
		_add_multimesh(props, ov_mesh, ov_xfs, [], true, 520.0)

	var bus_mesh: Mesh = _terrain_meshes.get("Prop_BusShelter_JP", null)
	if bus_mesh != null:
		var bus_xfs: Array[Transform3D] = [
			Transform3D(Basis(Vector3.UP, 0.0),       Vector3(-54.0, 0.18, -66.8)),
			Transform3D(Basis(Vector3.UP, 0.0),       Vector3( 54.0, 0.18, -66.8)),
			Transform3D(Basis(Vector3.UP, PI),        Vector3(-73.5, 0.18, -38.4)),
			Transform3D(Basis(Vector3.UP, PI),        Vector3( 88.0, 0.18, -38.4)),
			Transform3D(Basis(Vector3.UP, PI * 0.5),  Vector3(-26.6, 0.18, -118.0)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3( 26.6, 0.18, -118.0)),
		]
		_add_multimesh(props, bus_mesh, bus_xfs, [], false, 240.0)

	var micro_mesh: Mesh = _terrain_meshes.get("Prop_JP_StreetMicroCluster", null)
	if micro_mesh != null:
		var micro_xfs: Array[Transform3D] = [
			Transform3D(Basis(Vector3.UP, PI),        Vector3(-66.5, 0.18, -37.8)),
			Transform3D(Basis(Vector3.UP, PI),        Vector3( 66.5, 0.18, -37.8)),
			Transform3D(Basis(Vector3.UP, 0.0),       Vector3(-44.0, 0.18, -67.6)),
			Transform3D(Basis(Vector3.UP, 0.0),       Vector3( 44.0, 0.18, -67.6)),
			Transform3D(Basis(Vector3.UP, 0.0),       Vector3(-96.0, 0.18, -67.6)),
			Transform3D(Basis(Vector3.UP, 0.0),       Vector3( 96.0, 0.18, -67.6)),
			Transform3D(Basis(Vector3.UP, PI * 0.5),  Vector3(-27.0, 0.18, -94.0)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3( 27.0, 0.18, -94.0)),
			Transform3D(Basis(Vector3.UP, PI * 0.5),  Vector3(-27.0, 0.18, -134.0)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3( 27.0, 0.18, -134.0)),
			Transform3D(Basis(Vector3.UP, PI * 0.5),  Vector3(-27.0, 0.18, -196.0)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3( 27.0, 0.18, -196.0)),
			Transform3D(Basis(Vector3.UP, PI * 0.5),  Vector3(-27.0, 0.18, -304.0)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3( 27.0, 0.18, -304.0)),
		]
		_add_multimesh(props, micro_mesh, micro_xfs, [], false, 175.0)

	var pf_mesh: Mesh = _terrain_meshes.get("Prop_Pedestrian_Fence_JP", null)
	if pf_mesh != null:
		var pf_xfs: Array[Transform3D] = []
		var pfx := -108.0
		while pfx <= 108.0:
			if absf(pfx) >= 34.0 and absf(pfx + 54.0) > 4.0 and absf(pfx - 54.0) > 4.0:
				pf_xfs.append(Transform3D(Basis.IDENTITY, Vector3(pfx, 0.18, -64.4)))
			pfx += 3.1
		var pfz := -74.0
		while pfz >= -142.0:
			if absf(pfz + 118.0) > 4.0:
				pf_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-24.0, 0.18, pfz)))
				pf_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3( 24.0, 0.18, pfz)))
			pfz -= 3.1
		_add_multimesh(props, pf_mesh, pf_xfs, [], false, 210.0)

	# 3. Japanese Cantilevered Horizontal Traffic Signals, Stacked Red-Ring Signs & Convex Traffic Mirrors (カーブミラー — crwl_033.jpg!)
	var tl_xfs: Array[Transform3D] = []
	var rs_xfs: Array[Transform3D] = []
	var cm_xfs: Array[Transform3D] = []
	for cz in [-52.0, -155.0, -265.0, -375.0, -485.0]:
		tl_xfs.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(24.5, 0.0, cz - 13.0)))
		tl_xfs.append(Transform3D(Basis(Vector3.UP, PI),  Vector3(-24.5, 0.0, cz + 13.0)))
		rs_xfs.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(-25.2, 0.0, cz - 15.5)))
		rs_xfs.append(Transform3D(Basis(Vector3.UP, PI),  Vector3( 25.2, 0.0, cz + 15.5)))
		cm_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(-35.0)), Vector3(25.6, 0.0, cz - 16.5)))
		cm_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(145.0)), Vector3(-25.6, 0.0, cz + 16.5)))
	_add_chunked_multimesh(props, "Prop_TrafficLight_JP", tl_xfs, [], 560.0, false, 420.0)
	_add_chunked_multimesh(props, "Prop_RoadSign_JP", rs_xfs, [], 560.0, false, 240.0)
	_add_chunked_multimesh(props, "Prop_ConvexMirror_JP", cm_xfs, [], 560.0, false, 220.0)

	# 4. Tighter Japanese Concrete Utility Poles (24m cadence) + 1 Single-Draw-Call Overhead Power Wire MultiMesh (crwl_058.jpg!)
	var up_xfs: Array[Transform3D] = []
	var wire_xfs: Array[Transform3D] = []
	# Along mid-boulevard past Z=-170 (authentic crwl_058 Japanese city street foreground!)
	for sx in [-27.2, 27.2]:
		var uz := -176.0
		while uz >= -464.0:
			if not (absf(uz + 265.0) < 16.0 or absf(uz + 375.0) < 16.0):
				up_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx, 0.0, uz)))
				if not (absf(uz - 24.0 + 265.0) < 16.0 or absf(uz - 24.0 + 375.0) < 16.0) and uz - 24.0 >= -464.0:
					for wy in [8.7, 9.7]:
						for wx_off in [-0.65, 0.65]:
							wire_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.055, 0.055, 24.0)), Vector3(sx + wx_off, wy, uz - 12.0)))
			uz -= 24.0
	for cx in [-206.0, -234.0, 171.0]:
		var uz := -480.0
		while uz <= 96.0:
			up_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(cx, 0.0, uz)))
			uz += 28.0
	for cz in [-142.0, -252.0, -362.0]:
		for ux in [-160.0, -120.0, -76.0, 76.0, 120.0, 160.0]:
			up_xfs.append(Transform3D(Basis.IDENTITY, Vector3(ux, 0.0, cz)))
	_add_chunked_multimesh(props, "Prop_UtilityPole_JP", up_xfs, [], 720.0, false, 300.0)
	var wire_m := BoxMesh.new(); wire_m.size = Vector3.ONE
	wire_m.material = _mk_std(Color(0.08, 0.09, 0.11), 0.1, 0.85)
	_add_multimesh(props, wire_m, wire_xfs, [], false, 190.0)

	# 5. Authentic Japanese Black/White S.P.D. Patrol Sedans merged into 1 single MultiMesh (GPU per-instance siren phase -> -32 draws!)
	var spd_car_cfgs := [
		[Vector3(-24.5, 0.0, -4.5),  deg_to_rad(-18.0)],
		[Vector3( 24.5, 0.0, -4.5),  deg_to_rad(162.0)],
		[Vector3(-34.0, 0.0, -28.0), deg_to_rad( 12.0)],
		[Vector3(-14.5, 0.0, -47.0), deg_to_rad( 90.0)],
		[Vector3( 36.0, 0.0, -56.5), deg_to_rad(-90.0)],
		[Vector3( 15.5, 0.0, -108.0), deg_to_rad(0.0)],
	]
	var spd_mesh: Mesh = _prop_meshes.get("Prop_SPD_PatrolCar", null)
	if spd_mesh != null:
		var car_col := StaticBody3D.new(); car_col.name = "SPD_PatrolCars_L16"
		car_col.collision_layer = 16; car_col.collision_mask = 0
		props.add_child(car_col)
		var m_single := spd_mesh.duplicate() as Mesh
		if m_single.get_surface_count() >= 6:
			var sh_siren := Shader.new()
			sh_siren.code = """
shader_type spatial;
uniform vec3 siren_alb : source_color = vec3(1.0, 0.14, 0.12);
uniform vec3 siren_emit : source_color = vec3(1.0, 0.16, 0.10);
varying float v_phase;
void vertex() { v_phase = INSTANCE_CUSTOM.r; }
void fragment() {
	float pulse = 1.4 + 2.8 * max(0.0, sin(TIME * 7.5 + v_phase * 3.14159265));
	ALBEDO = siren_alb;
	METALLIC = 0.12;
	ROUGHNESS = 0.18;
	EMISSION = siren_emit * pulse;
}
"""
			var sm_s := ShaderMaterial.new()
			sm_s.shader = sh_siren
			m_single.surface_set_material(5, sm_s)
		var mm_spd := MultiMesh.new()
		mm_spd.transform_format = MultiMesh.TRANSFORM_3D
		mm_spd.use_custom_data = true
		mm_spd.mesh = m_single
		mm_spd.instance_count = spd_car_cfgs.size()
		for i in spd_car_cfgs.size():
			var cpos: Vector3 = spd_car_cfgs[i][0]
			var croy: float = float(spd_car_cfgs[i][1])
			if cpos.z < -68.0: cpos.y = 0.118
			elif cpos.z < -40.0: cpos.y = 0.085
			else: cpos.y = 0.025
			mm_spd.set_instance_transform(i, Transform3D(Basis(Vector3.UP, croy), cpos))
			mm_spd.set_instance_custom_data(i, Color(float(i % 2), 0.0, 0.0, 0.0))
			var cs := CollisionShape3D.new(); var car_box := BoxShape3D.new(); car_box.size = Vector3(1.9, 1.45, 4.5)
			cs.shape = car_box; cs.position = cpos + Vector3(0.0, 0.72, 0.0); cs.rotation.y = croy
			car_col.add_child(cs)
		var mmi_spd := MultiMeshInstance3D.new()
		mmi_spd.multimesh = mm_spd
		mmi_spd.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi_spd.visibility_range_end = 360.0
		var sh_spd: ArrayMesh = _get_or_build_shadow_proxy(m_single)
		if sh_spd != null:
			mmi_spd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sh_mm_spd := MultiMesh.new()
			sh_mm_spd.transform_format = MultiMesh.TRANSFORM_3D
			sh_mm_spd.use_colors = false
			sh_mm_spd.mesh = sh_spd
			sh_mm_spd.instance_count = spd_car_cfgs.size()
			for i in spd_car_cfgs.size():
				sh_mm_spd.set_instance_transform(i, mm_spd.get_instance_transform(i))
			var sh_mmi_spd := MultiMeshInstance3D.new()
			sh_mmi_spd.multimesh = sh_mm_spd
			sh_mmi_spd.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			sh_mmi_spd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			sh_mmi_spd.visibility_range_end = 360.0
			props.add_child(sh_mmi_spd)
		props.add_child(mmi_spd)

	# 5B. Iconic White-over-Black Japanese S.P.D. Police Vans (tv_rc_mobile01.jpg!)
	var van_xfs: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(86.0)),  Vector3(-34.0, 0.0, -47.2)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-16.0)), Vector3( 32.0, 0.0, -14.0)),
	]
	_add_multimesh(props, "Prop_SPD_PoliceVan", van_xfs, [], true, 340.0)

	# 6. Multi-Color Japanese Civilian Traffic Cars + Grounded Contact Shadow Cards (eliminates floating cars 100%!)
	var car_palette := [
		Color(0.84, 0.86, 0.88), # Silver coupe (NSX style from crwl_033.jpg!)
		Color(0.76, 0.12, 0.12), # Red sports car (crwl_033.jpg!)
		Color(0.92, 0.93, 0.91), # Pearl white kei van
		Color(0.14, 0.22, 0.34), # Dark navy minivan
		Color(0.94, 0.78, 0.14), # Iconic Tokyo Yellow Taxi!
		Color(0.54, 0.52, 0.47), # Champagne beige sedan
		Color(0.18, 0.26, 0.20), # Dark green compact
	]
	var civ_xfs: Array[Transform3D] = []
	var civ_cols: Array[Color] = []
	var shad_xfs: Array[Transform3D] = []
	for scfg in spd_car_cfgs:
		var sp_c: Vector3 = scfg[0]
		var sy_sh := 0.132 if sp_c.z < -68.0 else (0.100 if sp_c.z < -40.0 else 0.040)
		shad_xfs.append(Transform3D(Basis(Vector3.UP, float(scfg[1])).scaled(Vector3(2.35, 1.0, 5.1)), Vector3(sp_c.x, sy_sh, sp_c.z)))
	for vx_f in van_xfs:
		var vy_sh := 0.100 if vx_f.origin.z < -40.0 else 0.040
		shad_xfs.append(Transform3D(vx_f.basis.scaled(Vector3(2.6, 1.0, 5.6)), Vector3(vx_f.origin.x, vy_sh, vx_f.origin.z)))
	# Parked/curbside Japanese vehicles along cross avenues & side streets (outer boulevard lanes now carry LIVING animated traffic!)
	for cx in [-156.0, -118.0, -82.0, 64.0, 108.0, 148.0]:
		var lane_z := -148.5 if rng.randf() < 0.5 else -161.5
		var dir_y := -PI * 0.5 if lane_z < -155.0 else PI * 0.5
		civ_xfs.append(Transform3D(Basis(Vector3.UP, dir_y), Vector3(cx, 0.084, lane_z)))
		civ_cols.append(car_palette[rng.randi() % car_palette.size()])
		shad_xfs.append(Transform3D(Basis(Vector3.UP, dir_y).scaled(Vector3(2.35, 1.0, 5.0)), Vector3(cx, 0.098, lane_z)))
	for cz in [-92.0, -134.0, -198.0, -238.0, -312.0, -346.0, -418.0]:
		var lx_c := -21.2 if rng.randf() < 0.5 else 21.2
		var ry_c := 0.0 if lx_c > 0.0 else PI
		civ_xfs.append(Transform3D(Basis(Vector3.UP, ry_c), Vector3(lx_c, 0.118, cz)))
		civ_cols.append(car_palette[rng.randi() % car_palette.size()])
		shad_xfs.append(Transform3D(Basis(Vector3.UP, ry_c).scaled(Vector3(2.35, 1.0, 5.0)), Vector3(lx_c, 0.132, cz)))
	_add_chunked_multimesh(props, "Prop_Civilian_Car", civ_xfs, civ_cols, 680.0, false, 340.0)
	_add_multimesh(props, _build_car_contact_shadow_mesh(), shad_xfs, [], false, 340.0)

	# 7. 360+ Organic Broadleaf & Cypress Park Trees framing DekaBase HQ & Megalo Avenues (crwl_033.jpg & uvfa_016.jpg!)
	var broad_xfs: Array[Transform3D] = []
	var broad_cols: Array[Color] = []
	var cyp_xfs: Array[Transform3D] = []
	var cyp_cols: Array[Color] = []

	# Authentic natural deep-green linear tinting for alpha-cutout botanical foliage cards (ZERO pale mint plastic!)
	var leaf_greens := [
		Color(0.78, 0.86, 0.74),
		Color(0.88, 0.94, 0.80),
		Color(0.70, 0.80, 0.70),
		Color(0.92, 0.90, 0.74),
		Color(0.74, 0.84, 0.78),
	]
	# Populate all 4 sculpted uneven S.P.D. Park Hills densely — sampling exact hill height so ZERO trunks float!
	for pr: Rect2 in MegaloCityLayout.PARK_ZONES:
		var count := int((pr.size.x * pr.size.y) / 92.0)
		for _ti in range(count):
			var tx := rng.randf_range(pr.position.x + 3.2, pr.end.x - 3.2)
			var tz := rng.randf_range(pr.position.y + 3.2, pr.end.y - 3.2)
			if tx > -60.0 and tx < 91.0 and tz > -38.0 and tz < 66.0:
				continue
			var hill_y := _sample_park_hill_y(tx, tz)
			var sc := rng.randf_range(0.80, 1.38)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(tx, maxf(0.15, hill_y - 0.38), tz))
			var col: Color = leaf_greens[rng.randi() % leaf_greens.size()]
			if rng.randf() < 0.66:
				broad_xfs.append(xf); broad_cols.append(col)
			else:
				cyp_xfs.append(xf); cyp_cols.append(col * Color(0.86, 0.92, 0.94))

	# Street-side Boulevard Trees widened to X=±35.5 so 88.5m Robo's foot NEVER clips a tree!
	var st_z := -74.0
	while st_z >= -520.0:
		if not (absf(st_z + 155.0) < 16.0 or absf(st_z + 265.0) < 16.0 or absf(st_z + 375.0) < 16.0 or absf(st_z + 485.0) < 16.0):
			for sx in [-35.5, 35.5]:
				var sc := rng.randf_range(0.72, 1.05)
				broad_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(sx, 0.0, st_z)))
				broad_cols.append(leaf_greens[rng.randi() % leaf_greens.size()])
		st_z -= 22.0
	var st_x := -185.0
	while st_x <= 185.0:
		if absf(st_x) > 36.0:
			var sc := rng.randf_range(0.72, 1.08)
			broad_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(st_x, 0.0, -70.5)))
			broad_cols.append(leaf_greens[rng.randi() % leaf_greens.size()])
		st_x += 24.0

	# Split Alpha-Scissor Trees into Near Shadow-Casters (<145m around HQ/Boulevard foreground) vs Far Non-Shadow (>=145m) -> slashes shadow alpha-test overdraw by >75% with 0 foreground loss!
	var broad_n_xfs: Array[Transform3D] = []; var broad_n_cols: Array[Color] = []
	var broad_f_xfs: Array[Transform3D] = []; var broad_f_cols: Array[Color] = []
	for bi in broad_xfs.size():
		var bp := broad_xfs[bi].origin
		if Vector2(bp.x, bp.z + 25.0).length() < 145.0:
			broad_n_xfs.append(broad_xfs[bi]); broad_n_cols.append(broad_cols[bi])
		else:
			broad_f_xfs.append(broad_xfs[bi]); broad_f_cols.append(broad_cols[bi])
	var cyp_n_xfs: Array[Transform3D] = []; var cyp_n_cols: Array[Color] = []
	var cyp_f_xfs: Array[Transform3D] = []; var cyp_f_cols: Array[Color] = []
	for ci in cyp_xfs.size():
		var cp := cyp_xfs[ci].origin
		if Vector2(cp.x, cp.z + 25.0).length() < 145.0:
			cyp_n_xfs.append(cyp_xfs[ci]); cyp_n_cols.append(cyp_cols[ci])
		else:
			cyp_f_xfs.append(cyp_xfs[ci]); cyp_f_cols.append(cyp_cols[ci])
	# Single shadow-casting near MultiMesh per species avoids +19 shadow-pass MultiMesh batches (+47 draws) while keeping near trees within 145m!
	_add_chunked_multimesh(props, "Prop_Tree_Broadleaf", broad_n_xfs, broad_n_cols, 700.0, true, 540.0)
	_add_chunked_multimesh(props, "Prop_Tree_Broadleaf", broad_f_xfs, broad_f_cols, 700.0, false, 540.0)
	_add_chunked_multimesh(props, "Prop_Tree_Cypress",   cyp_n_xfs,   cyp_n_cols,   700.0, true, 540.0)
	_add_chunked_multimesh(props, "Prop_Tree_Cypress",   cyp_f_xfs,   cyp_f_cols,   700.0, false, 540.0)


func _build_night_atmosphere_fx() -> void:
	## Dramatic Tokusatsu Night Alert FX (q_spd_base_04.jpg + ep49/e_002.jpg):
	## - Warm sodium streetlamp asphalt light pools along HQ Frontage & Central Boulevard
	## - 2 Iconic sweeping S.P.D. volumetric searchlight cones rising from DekaBase HQ compound
	## - Practical HQ crimson shoulder siren + blue atrium facade uplights!
	_night_fx_root = Node3D.new()
	_night_fx_root.name = "NightAlert_FX"
	_night_fx_root.visible = false
	add_child(_night_fx_root)

	# 1. Soft Radial-Falloff Warm Sodium Streetlamp Asphalt Pools (ZERO hard disc edges — 1 draw call!)
	var pool_mesh := PlaneMesh.new(); pool_mesh.size = Vector2(15.5, 15.5)
	var pool_mat := ShaderMaterial.new(); pool_mat.shader = SH_POOL
	pool_mesh.material = pool_mat

	var pool_xfs: Array[Transform3D] = []
	for px in [-96.0, -72.0, -48.0, -25.5, 25.5, 48.0, 72.0, 96.0]:
		pool_xfs.append(Transform3D(Basis.IDENTITY, Vector3(px, 0.175, -42.5)))
		pool_xfs.append(Transform3D(Basis.IDENTITY, Vector3(px, 0.175, -62.5)))
	for pz in [-84.0, -110.0, -136.0, -184.0, -210.0, -236.0, -292.0, -318.0]:
		pool_xfs.append(Transform3D(Basis.IDENTITY, Vector3(-22.5, 0.175, pz)))
		pool_xfs.append(Transform3D(Basis.IDENTITY, Vector3( 22.5, 0.175, pz)))
	_add_multimesh(_night_fx_root, pool_mesh, pool_xfs, [], false, 420.0)

	# 2. 4 Warm Sodium OmniLights with distance_fade & tight cluster overlap illuminating Frontage Road cleanly at night!
	_frontage_night_lights.clear()
	for lp in [Vector3(-25.5, 9.0, -42.0), Vector3(25.5, 9.0, -42.0), Vector3(-52.0, 9.0, -52.0), Vector3(52.0, 9.0, -52.0)]:
		var ol := OmniLight3D.new()
		ol.position = lp; ol.light_color = Color(1.0, 0.76, 0.40); ol.light_energy = 4.6; ol.omni_range = 28.0; ol.shadow_enabled = false
		ol.distance_fade_enabled = true; ol.distance_fade_begin = 190.0; ol.distance_fade_length = 45.0
		_night_fx_root.add_child(ol)
		_frontage_night_lights.append(ol)

	# 3. Practical DekaBase HQ Crimson Sirens + Red Side Turbines + Subtle Interior Atrium Glow (q_spd_base_04.jpg!)
	for sp in [
		[Vector3(-24.0, 40.5, 22.0), Color(1.0, 0.15, 0.11), 15.0, 40.0],
		[Vector3( 24.0, 40.5, 22.0), Color(1.0, 0.15, 0.11), 15.0, 40.0],
		[Vector3(-23.0, 12.0, 32.0), Color(1.0, 0.14, 0.10), 11.0, 26.0],
		[Vector3( 23.0, 12.0, 32.0), Color(1.0, 0.14, 0.10), 11.0, 26.0],
		[Vector3(  0.0, 42.0,  2.0), Color(0.32, 0.76, 1.0),  4.2, 34.0],
		[Vector3(  0.0, 15.0, -1.0), Color(0.95, 0.88, 0.76), 5.2, 28.0],
	]:
		var hl := OmniLight3D.new()
		hl.position = sp[0]; hl.light_color = sp[1]; hl.light_energy = float(sp[2]); hl.omni_range = float(sp[3]); hl.shadow_enabled = false
		hl.distance_fade_enabled = true; hl.distance_fade_begin = 260.0; hl.distance_fade_length = 55.0
		hl.visible = not _hq_shaft_hatches_closed
		_night_fx_root.add_child(hl)
		_hq_pad_night_lights.append(hl)

	# 4. 2 Silky Volumetric Fresnel-Faded Tokusatsu Searchlight Beams (q_spd_base_04.jpg — ZERO hard cylinder edges!)
	var beam_m := CylinderMesh.new(); beam_m.top_radius = 9.5; beam_m.bottom_radius = 0.85; beam_m.height = 148.0; beam_m.radial_segments = 24; beam_m.cap_top = false; beam_m.cap_bottom = false
	var beam_mat := ShaderMaterial.new(); beam_mat.shader = SH_BEAM
	beam_mat.set_shader_parameter("beam_color", Color(0.74, 0.88, 1.0))
	beam_mat.set_shader_parameter("intensity", 0.155)
	_searchlights.clear()
	for sx in [-42.0, 42.0]:
		var piv := Node3D.new()
		piv.position = Vector3(sx, 0.5, 42.0)
		piv.rotation_degrees = Vector3(-16.0, 0.0, sx * 0.52)
		_night_fx_root.add_child(piv)
		var bm := MeshInstance3D.new(); bm.mesh = beam_m; bm.position = Vector3(0.0, 74.0, 0.0)
		bm.material_override = beam_mat; bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(bm)
		_searchlights.append(piv)

	# 5. Pinpoint Warm-Amber Tokyo Bay Horizon Sodium Lights Ribbon (16-tri spheres -> -73% tris!)
	var dot_m := SphereMesh.new(); dot_m.radius = 0.85; dot_m.height = 1.7; dot_m.radial_segments = 4; dot_m.rings = 2
	dot_m.material = _mk_std(Color(1.0, 0.76, 0.34), 0.0, 0.2, Color(1.0, 0.72, 0.28), 6.0)
	var dot_xfs: Array[Transform3D] = []
	var hrng := RandomNumberGenerator.new(); hrng.seed = 4950
	for _di in range(95):
		var hx := hrng.randf_range(-520.0, 520.0)
		var hz := hrng.randf_range(180.0, 200.0) if hrng.randf() < 0.5 else hrng.randf_range(-540.0, -490.0)
		dot_xfs.append(Transform3D(Basis.IDENTITY, Vector3(hx, hrng.randf_range(4.0, 16.0), hz)))
	_add_multimesh(_night_fx_root, dot_m, dot_xfs, [], false, 950.0)


func _build_distant_horizon_mountains() -> void:
	## Continuous overlapping 360-deg volcanic/coastal mountain ring (R=2650..2920m, H=260..580m, skirt below y=-18m, 1 draw call!)
	var rim := Node3D.new(); rim.name = "DistantCoastalHorizon"; add_child(rim)
	var m_a: Mesh = _terrain_meshes.get("Terrain_Mountain_RidgeA", null)
	var m_b: Mesh = _terrain_meshes.get("Terrain_Mountain_RidgeB", null)
	var rng := RandomNumberGenerator.new(); rng.seed = 7712

	var items: Array = []
	var seg_count := 36
	for i in range(seg_count):
		var ang := (float(i) / float(seg_count)) * TAU
		var r := rng.randf_range(2650.0, 2920.0)
		var px := cos(ang) * r
		var pz := sin(ang) * r - 180.0
		var is_a := (i % 2 == 0)
		var src_m: Mesh = m_a if is_a else m_b
		if src_m == null:
			continue
		# Broad overlapping spans (1380..1980m wide across ~486m spacing -> zero gaps or slivers!)
		var sx := rng.randf_range(3.25, 4.35)
		var sz := rng.randf_range(3.40, 4.80)
		# Varied coastal ridge heights strictly in 260..580m (RidgeA ~130m local, RidgeB ~108m local)
		var sy := rng.randf_range(2.20, 4.30) if is_a else rng.randf_range(2.45, 4.80)
		if px > 700.0 and pz > 60.0:
			sy = maxf(2.05 if is_a else 2.42, sy * 0.68)
		var yaw := atan2(px, pz)
		# Base skirts sink deeply below ocean (-2.4m) down to y=-38..-60m (never float!)
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sz)), Vector3(px, -22.0, pz))
		items.append({"mesh": src_m, "xf": xf})
	if not items.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "HorizonMountainRing_Merged"
		mi.mesh = GlbLoaderUtil.merge_placed_meshes_by_material(items)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		rim.add_child(mi)


func _build_outer_ring_landmarks() -> void:
	## Textured S09/S10/S11/S12 perimeter landmarks + coastal turf verges in EXACTLY 5 MultiMeshes (cast_shadow=false, wide >=140m combat lanes!)
	var out_root := Node3D.new(); out_root.name = "OuterRingLandmarks"; add_child(out_root)
	var wh_col := StaticBody3D.new(); wh_col.name = "OuterWarehouses_L1"
	wh_col.collision_layer = 1; wh_col.collision_mask = 0; out_root.add_child(wh_col)

	# MM #1: Real corrugated-steel Harbor Warehouses (_bldg_meshes[7], base 38x13x22m) framing outer industrial rims
	var wh_base_sz := Vector3(38.0, 13.0, 22.0)
	var wh_specs := [
		# North Outer Rim behind S09 (wide open plain clear south of Z=-1280!)
		[Vector3(-560.0, 0.0, -1360.0), Vector3(1.95, 1.85, 1.55), 0.0],
		[Vector3(-240.0, 0.0, -1368.0), Vector3(1.80, 1.70, 1.45), 0.0],
		[Vector3( 118.0, 0.0, -1355.0), Vector3(1.65, 2.05, 1.60), 0.0],
		[Vector3( 148.0, 0.0,  -920.0), Vector3(1.55, 1.75, 1.70), PI * 0.5],
		# West Industrial Rim framing S10
		[Vector3(-1355.0, 0.0, -640.0), Vector3(2.05, 1.75, 1.75), PI * 0.5],
		[Vector3(-1355.0, 0.0, -280.0), Vector3(1.90, 1.55, 1.65), PI * 0.5],
		[Vector3(-1340.0, 0.0,   38.0), Vector3(1.75, 1.80, 1.80), PI * 0.5],
		# NW Outer Rim framing S11
		[Vector3(-1355.0, 0.0, -1180.0), Vector3(1.85, 2.05, 1.75), PI * 0.5],
		[Vector3(-1180.0, 0.0, -1368.0), Vector3(2.05, 1.75, 1.65), 0.0],
		# Odaiba East & SW perimeter framing S12 (leaves S12 center (960, 320) completely open!)
		[Vector3(1235.0, 0.0, 195.0), Vector3(1.65, 1.95, 1.60), PI * 0.5],
		[Vector3( 792.0, 0.0, 540.0), Vector3(1.42, 1.65, 1.45), 0.0],
	]
	var wh_xfs: Array[Transform3D] = []
	for ws in wh_specs:
		var wp: Vector3 = ws[0]; var wsc: Vector3 = ws[1]; var wry: float = float(ws[2])
		wh_xfs.append(Transform3D(Basis(Vector3.UP, wry).scaled(wsc), wp))
		var csz := Vector3(wh_base_sz.x * wsc.x, wh_base_sz.y * wsc.y, wh_base_sz.z * wsc.z)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = csz
		cs.shape = bs; cs.position = Vector3(wp.x, csz.y * 0.5, wp.z); cs.rotation.y = wry; wh_col.add_child(cs)
	if _bldg_meshes.size() > 7 and _bldg_meshes[7] != null:
		_add_multimesh(out_root, _bldg_meshes[7], wh_xfs, [], false, 2800.0)

	# MM #2: Dark-slate Corporate Glass Towers (_bldg_meshes[6], base 28x84x26m) stepping down the outer skyline with emissive night windows
	var tw_base_sz := Vector3(28.0, 84.0, 26.0)
	var tw_specs := [
		[Vector3( -410.0, 0.0, -1388.0), Vector3(1.22, 0.68, 1.15), 0.0],
		[Vector3( -110.0, 0.0, -1392.0), Vector3(1.28, 0.84, 1.20), PI * 0.5],
		[Vector3(  196.0, 0.0, -1388.0), Vector3(1.18, 0.64, 1.15), 0.0],
		[Vector3(-1386.0, 0.0, -1330.0), Vector3(1.18, 0.58, 1.18), 0.0],
		[Vector3(-1392.0, 0.0, -1040.0), Vector3(1.24, 0.72, 1.18), PI * 0.5],
		[Vector3(-1392.0, 0.0,  -760.0), Vector3(1.20, 0.62, 1.16), PI * 0.5],
		[Vector3(-1390.0, 0.0,  -145.0), Vector3(1.15, 0.54, 1.15), 0.0],
	]
	var tw_xfs: Array[Transform3D] = []
	for ts in tw_specs:
		var tp: Vector3 = ts[0]; var tsc: Vector3 = ts[1]; var try_y: float = float(ts[2])
		tw_xfs.append(Transform3D(Basis(Vector3.UP, try_y).scaled(tsc), tp))
		var tcsz := Vector3(tw_base_sz.x * tsc.x, tw_base_sz.y * tsc.y, tw_base_sz.z * tsc.z)
		var tcs := CollisionShape3D.new(); var tbs := BoxShape3D.new(); tbs.size = tcsz
		tcs.shape = tbs; tcs.position = Vector3(tp.x, tcsz.y * 0.5, tp.z); tcs.rotation.y = try_y; wh_col.add_child(tcs)
	if _bldg_meshes.size() > 6 and _bldg_meshes[6] != null:
		_add_multimesh(out_root, _bldg_meshes[6], tw_xfs, [], false, 3000.0)

	# MM #3: Textured Industrial LNG / Fuel Storage Tanks (corrugated steel PBR + concrete plinth + domed slate roof + trim ring!)
	var m_tank := _mk_tex_mat("harbor_steel_albedo.png", "harbor_steel_normal.png", "", Vector3(0.08, 0.08, 0.08), 0.54, true)
	m_tank.metallic = 0.44; m_tank.vertex_color_use_as_albedo = true
	var t_plinth := CylinderMesh.new(); t_plinth.top_radius = 13.4; t_plinth.bottom_radius = 13.8; t_plinth.height = 2.0; t_plinth.radial_segments = 14
	var t_body   := CylinderMesh.new(); t_body.top_radius   = 12.0; t_body.bottom_radius   = 12.0; t_body.height   = 22.0; t_body.radial_segments = 14
	var t_band   := CylinderMesh.new(); t_band.top_radius   = 12.3; t_band.bottom_radius   = 12.3; t_band.height   = 1.6;  t_band.radial_segments = 14
	var t_dome   := CylinderMesh.new(); t_dome.top_radius   = 2.2;  t_dome.bottom_radius   = 12.4; t_dome.height   = 4.8;  t_dome.radial_segments = 14
	var t_vent   := CylinderMesh.new(); t_vent.top_radius   = 1.3;  t_vent.bottom_radius   = 1.6;  t_vent.height   = 2.2;  t_vent.radial_segments = 8
	var tank_mesh := _merge_vcol_parts([
		[t_plinth, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0)),  Color(0.32, 0.35, 0.38)],
		[t_body,   Transform3D(Basis.IDENTITY, Vector3(0.0, 13.0, 0.0)), Color(0.56, 0.62, 0.68)],
		[t_band,   Transform3D(Basis.IDENTITY, Vector3(0.0, 18.8, 0.0)), Color(0.20, 0.30, 0.42)],
		[t_dome,   Transform3D(Basis.IDENTITY, Vector3(0.0, 26.4, 0.0)), Color(0.36, 0.40, 0.46)],
		[t_vent,   Transform3D(Basis.IDENTITY, Vector3(0.0, 29.5, 0.0)), Color(0.68, 0.22, 0.16)],
	], m_tank)
	var silo_xfs: Array[Transform3D] = []; var silo_cols: Array[Color] = []
	for sp in [
		[Vector3(-1325.0, 0.0,  -495.0), Vector3(1.00, 1.00, 1.00), Color(0.92, 0.94, 0.96)],
		[Vector3(-1325.0, 0.0,  -445.0), Vector3(0.88, 0.90, 0.88), Color(0.84, 0.88, 0.92)],
		[Vector3(-1325.0, 0.0,  -895.0), Vector3(1.12, 1.12, 1.12), Color(0.90, 0.88, 0.84)],
		[Vector3(-1325.0, 0.0,  -948.0), Vector3(0.96, 1.05, 0.96), Color(0.78, 0.84, 0.90)],
		[Vector3( -855.0, 0.0, -1345.0), Vector3(1.08, 1.00, 1.08), Color(0.92, 0.94, 0.96)],
		[Vector3( -805.0, 0.0, -1345.0), Vector3(0.94, 1.22, 0.94), Color(0.80, 0.85, 0.90)],
		[Vector3( -905.0, 0.0, -1345.0), Vector3(0.86, 0.92, 0.86), Color(0.88, 0.86, 0.82)],
		[Vector3( 1255.0, 0.0,    95.0), Vector3(1.00, 0.95, 1.00), Color(0.90, 0.92, 0.94)],
	]:
		var s_pos: Vector3 = sp[0]; var s_sc: Vector3 = sp[1]
		silo_xfs.append(Transform3D(Basis.IDENTITY.scaled(s_sc), s_pos))
		silo_cols.append(sp[2])
		var cs_s := CollisionShape3D.new(); var cyl_s := CylinderShape3D.new()
		cyl_s.radius = 12.6 * s_sc.x; cyl_s.height = 28.0 * s_sc.y
		cs_s.shape = cyl_s; cs_s.position = Vector3(s_pos.x, 14.0 * s_sc.y, s_pos.z); wh_col.add_child(cs_s)
	_add_multimesh(out_root, tank_mesh, silo_xfs, silo_cols, false, 2800.0)

	# MM #4: Sleek Dark-Steel Twin-Arm Highway & Coastal Seawall Light Poles (replaces awkward white pillar + green paddles!)
	var m_pole := _mk_std(Color.WHITE, 0.56, 0.42); m_pole.vertex_color_use_as_albedo = true
	var p_base := CylinderMesh.new(); p_base.top_radius = 0.65; p_base.bottom_radius = 0.78; p_base.height = 1.6; p_base.radial_segments = 8
	var p_mast := CylinderMesh.new(); p_mast.top_radius = 0.22; p_mast.bottom_radius = 0.38; p_mast.height = 16.5; p_mast.radial_segments = 8
	var p_arm  := BoxMesh.new(); p_arm.size = Vector3(6.8, 0.36, 0.42)
	var p_head := BoxMesh.new(); p_head.size = Vector3(1.5, 0.38, 0.88)
	var p_lens := BoxMesh.new(); p_lens.size = Vector3(1.2, 0.16, 0.66)
	var pole_body := _merge_vcol_parts([
		[p_base, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0)),   Color(0.42, 0.45, 0.48)],
		[p_mast, Transform3D(Basis.IDENTITY, Vector3(0.0, 9.8, 0.0)),   Color(0.20, 0.23, 0.27)],
		[p_arm,  Transform3D(Basis.IDENTITY, Vector3(0.0, 18.0, 0.0)),  Color(0.24, 0.27, 0.32)],
		[p_head, Transform3D(Basis.IDENTITY, Vector3(-3.0, 18.05, 0.0)), Color(0.16, 0.18, 0.22)],
		[p_head, Transform3D(Basis.IDENTITY, Vector3( 3.0, 18.05, 0.0)), Color(0.16, 0.18, 0.22)],
	], m_pole)
	var pole_lamps := _merge_vcol_parts([
		[p_lens, Transform3D(Basis.IDENTITY, Vector3(-3.0, 17.82, 0.0)), Color(1.0, 0.90, 0.68)],
		[p_lens, Transform3D(Basis.IDENTITY, Vector3( 3.0, 17.82, 0.0)), Color(1.0, 0.90, 0.68)],
	], _lamp_glow_mat)
	var pole_mesh := GlbLoaderUtil.merge_primitives_by_material([
		{"mesh": pole_body,  "xf": Transform3D.IDENTITY, "mat": m_pole},
		{"mesh": pole_lamps, "xf": Transform3D.IDENTITY, "mat": _lamp_glow_mat},
	])
	var pole_xfs: Array[Transform3D] = []
	for px in [-1200.0, -900.0, -600.0, -300.0, 100.0]:
		pole_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(px, 0.0, -1098.0)))
	for px2 in [-960.0, -640.0, -320.0, -60.0]:
		pole_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(px2, 0.0, -1276.0)))
	for pz in [-1200.0, -920.0, -640.0, -360.0, -80.0, 80.0]:
		pole_xfs.append(Transform3D(Basis.IDENTITY, Vector3(-1077.0, 0.0, pz)))
	for sx_sw in [-1320.0, -1040.0, -760.0, -480.0, -200.0, 80.0]:
		pole_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx_sw, 0.0, -1448.0)))
	for sz_sw in [-1320.0, -1040.0, -760.0, -480.0, -200.0, 80.0]:
		pole_xfs.append(Transform3D(Basis.IDENTITY, Vector3(-1448.0, 0.0, sz_sw)))
	for oz in [160.0, 320.0, 480.0]:
		pole_xfs.append(Transform3D(Basis.IDENTITY, Vector3(1148.0, 0.0, oz)))
	_add_multimesh(out_root, pole_mesh, pole_xfs, [], false, 2400.0)

	# MM #5: Textured World-XZ Outer Turf / Parkland Greenbelt Strips (breaks barren flat white concrete grid, zero overlap with roads!)
	var turf_sh := Shader.new()
	turf_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 v_wp;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 wuv = v_wp.xz * 0.036;
	vec3 g = texture(tex_albedo, wuv).rgb;
	vec3 n = texture(tex_normal, wuv).rgb;
	float macro = 0.5 + 0.5 * sin(v_wp.x * 0.018 + 0.7) * cos(v_wp.z * 0.015 - 0.4);
	float mow = 0.5 + 0.5 * sin((v_wp.x + v_wp.z * 0.25) * 0.14);
	vec3 col = g * mix(vec3(0.54, 0.68, 0.48), vec3(0.70, 0.80, 0.56), macro * 0.75 + mow * 0.25);
	ALBEDO = col;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
"""
	var turf_mat := ShaderMaterial.new(); turf_mat.shader = turf_sh
	turf_mat.set_shader_parameter("tex_albedo", GlbLoaderUtil.load_runtime_texture(TEX_DIR + "park_grass_albedo.png"))
	turf_mat.set_shader_parameter("tex_normal", GlbLoaderUtil.load_runtime_texture(TEX_DIR + "park_grass_normal.png"))
	var turf_pm := PlaneMesh.new(); turf_pm.size = Vector2.ONE; turf_pm.material = turf_mat
	var turf_rects := [
		Rect2(-1452.0, -1452.0, 1696.0, 176.0), # North coastal greenbelt behind industrial rim
		Rect2(-1452.0, -1274.0,  372.0, 1470.0), # West coastal greenbelt along west seawall
		Rect2(-1042.0, -1244.0,  286.0, 146.0), # NW park strip beside S11
		Rect2( -724.0, -1244.0,  700.0, 146.0), # North-center turf block
		Rect2(   24.0, -1244.0,  220.0, 146.0), # NE outer corner
		Rect2(-1042.0, -1060.0,  286.0, 282.0), # West-mid upper
		Rect2(-1042.0,  -742.0,  286.0, 324.0), # West-mid flanking S10
		Rect2(-1042.0,  -382.0,  286.0, 312.0), # West-lower flanking S10
		Rect2(-1042.0,   -34.0,  286.0, 230.0), # SW park field
		Rect2( -724.0, -1060.0,  314.0, 282.0), # S09 west flank
		Rect2( -380.0, -1060.0,  144.0, 282.0), # S09 central-west strip
		Rect2( -204.0, -1060.0,  178.0, 282.0), # S09 central-east strip
		Rect2(   26.0, -1060.0,  144.0, 282.0), # S09 east strip
		Rect2(  202.0, -1094.0,   42.0, 316.0), # East seawall verge
		Rect2( -724.0,  -742.0,  142.0, 324.0), # West inner-ring verge
		Rect2( -724.0,  -382.0,  142.0, 312.0), # West inner-ring verge
		Rect2( -724.0,   -34.0,  142.0, 214.0), # SW inner-ring verge
		Rect2( 1165.0,    40.0,  165.0, 708.0), # Odaiba east skyline greenbelt
		Rect2(  742.0,   560.0,  423.0, 188.0), # Odaiba south parkland verge
	]
	var turf_xfs: Array[Transform3D] = []
	for tr: Rect2 in turf_rects:
		var tc := tr.get_center()
		turf_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(tr.size.x, 1.0, tr.size.y)), Vector3(tc.x, 0.025, tc.y)))
	_add_multimesh(out_root, turf_pm, turf_xfs, [], false, 3200.0)


func _build_botanical_bush_mesh() -> ArrayMesh:
	## Organic 3-plane crossed Japanese foliage shrub cluster (replaces faceted 6-seg SphereMesh — 1 MultiMesh draw!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ai in range(3):
		var ang := float(ai) * (PI / 3.0)
		var ca := cos(ang); var sa := sin(ang)
		var p0 := Vector3(-1.05 * ca, -0.15, -1.05 * sa)
		var p1 := Vector3( 1.05 * ca, -0.15,  1.05 * sa)
		var p2 := Vector3( 1.05 * ca,  1.35,  1.05 * sa)
		var p3 := Vector3(-1.05 * ca,  1.35, -1.05 * sa)
		var n := Vector3(-sa, 0.35, ca).normalized()
		st.set_color(Color.WHITE); st.set_normal(n)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p3)
	var mesh := st.commit()
	var sm := ShaderMaterial.new()
	sm.shader = SH_FOLIAGE
	sm.set_shader_parameter("tex_leaf", GlbLoaderUtil.load_runtime_texture(TEX_DIR + "tree_foliage_broad.png"))
	sm.set_shader_parameter("alpha_cutoff", 0.40)
	sm.set_shader_parameter("sway_amp", 0.022)
	sm.set_shader_parameter("sun_dir", _sun_dir)
	sm.set_shader_parameter("night_factor", _night_factor)
	sm.set_shader_parameter("sunset_factor", _sunset_factor)
	mesh.surface_set_material(0, sm)
	_foliage_shader_mats.append(sm)
	return mesh


func _build_car_contact_shadow_mesh() -> PlaneMesh:
	## Soft radial AO contact-shadow card placed Y=+0.068m beneath cars (0.00ms shadow-map cost, eliminates floating cars!)
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float box_d = max(abs(p.x) * 0.96, abs(p.y) * 0.94);
	float oval_d = length(p * vec2(1.05, 0.98));
	float d = mix(box_d, oval_d, 0.55);
	float a = smoothstep(1.0, 0.25, d) * 0.84;
	ALBEDO = vec3(0.012, 0.016, 0.022);
	ALPHA = a;
}
"""
	var sm := ShaderMaterial.new(); sm.shader = sh
	pm.material = sm
	return pm


func _build_shuto_sign_material() -> StandardMaterial3D:
	## Crisp runtime Japanese Shuto Expressway green gantry highway shield (湾岸線 / MEGALO / S.P.D. HQ!)
	var img := Image.create(256, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.34, 0.18, 1.0))
	for y in range(96):
		for x in range(256):
			var border := x < 5 or x >= 251 or y < 5 or y >= 91
			if border:
				img.set_pixel(x, y, Color(0.92, 0.95, 0.93, 1.0))
			elif y >= 54 and y <= 58 and x > 14 and x < 242:
				img.set_pixel(x, y, Color(0.92, 0.95, 0.93, 1.0))
			elif x >= 126 and x <= 130 and y > 12 and y < 52:
				img.set_pixel(x, y, Color(0.92, 0.95, 0.93, 1.0))
			elif (y >= 20 and y <= 40) and ((x >= 22 and x <= 114 and ((x - 22) % 14 < 8)) or (x >= 140 and x <= 232 and ((x - 140) % 14 < 8))):
				img.set_pixel(x, y, Color(0.94, 0.97, 0.95, 1.0))
			elif y >= 66 and y <= 82 and (absi(x - 68) <= (82 - y) / 2 or absi(x - 188) <= (82 - y) / 2):
				img.set_pixel(x, y, Color(0.98, 0.99, 0.96, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.emission_enabled = true; mat.emission_texture = tex; mat.emission_energy_multiplier = 0.08
	mat.roughness = 0.38; mat.metallic = 0.08
	return mat


func _merge_vcol_parts(parts: Array, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		var m: Mesh = p[0]
		var xf: Transform3D = p[1]
		var col: Color = p[2]
		var arrs := m.surface_get_arrays(0)
		var vs: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arrs[Mesh.ARRAY_NORMAL] if arrs[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var idxs = arrs[Mesh.ARRAY_INDEX]
		var nmat := xf.basis.inverse().transposed()
		if idxs is PackedInt32Array and (idxs as PackedInt32Array).size() > 0:
			for ii in (idxs as PackedInt32Array):
				st.set_color(col)
				if ii < ns.size():
					st.set_normal((nmat * ns[ii]).normalized())
				st.add_vertex(xf * vs[ii])
		else:
			for vi in vs.size():
				st.set_color(col)
				if vi < ns.size():
					st.set_normal((nmat * ns[vi]).normalized())
				st.add_vertex(xf * vs[vi])
	var am := st.commit()
	am.surface_set_material(0, mat)
	return am


func _build_rooftop_clutter_and_signage() -> void:
	## Rank #3 & #5b: Breaks EVERY flat procedural roof with Japanese penthouses, HVAC ducts, water tanks,
	## telecom antennas + pulsing red aviation beacons, corporate neon roof signboards & 3 harbor construction cranes!
	var rt := Node3D.new(); rt.name = "RooftopSilhouettesAndBeacons"; add_child(rt)
	var base_dims := [
		Vector3(28.0, 74.0, 24.0), Vector3(26.0, 70.0, 24.0), Vector3(30.0, 52.0, 18.0), Vector3(24.0, 28.0, 18.0),
		Vector3(24.0, 18.0, 16.0), Vector3(32.0, 92.0, 30.0), Vector3(28.0, 84.0, 26.0), Vector3(38.0, 13.0, 22.0),
	]
	var rng := RandomNumberGenerator.new(); rng.seed = 200477

	# 1. Merged Japanese Rooftop Mechanical Penthouse + Chiller + Water Tank Cluster (SINGLE vertex-colored surface!)
	var m_rt_vcol := _mk_std(Color.WHITE, 0.24, 0.64)
	m_rt_vcol.vertex_color_use_as_albedo = true
	var b1 := BoxMesh.new(); b1.size = Vector3(6.8, 3.6, 5.6)
	var b2 := BoxMesh.new(); b2.size = Vector3(3.8, 1.8, 2.4)
	var b3 := BoxMesh.new(); b3.size = Vector3(2.6, 1.6, 4.2)
	var cy := CylinderMesh.new(); cy.top_radius = 1.45; cy.bottom_radius = 1.45; cy.height = 3.2; cy.radial_segments = 8
	var st_leg := BoxMesh.new(); st_leg.size = Vector3(2.2, 2.2, 2.2)
	var hvac_mesh := _merge_vcol_parts([
		[b1,     Transform3D(Basis.IDENTITY, Vector3(-1.8, 1.8, -0.8)), Color(0.56, 0.58, 0.60)],
		[b2,     Transform3D(Basis.IDENTITY, Vector3( 3.6, 0.9,  1.2)), Color(0.70, 0.73, 0.75)],
		[b3,     Transform3D(Basis.IDENTITY, Vector3(-1.6, 4.1, -0.6)), Color(0.70, 0.73, 0.75)],
		[st_leg, Transform3D(Basis.IDENTITY, Vector3( 3.8, 1.1, -2.6)), Color(0.56, 0.58, 0.60)],
		[cy,     Transform3D(Basis.IDENTITY, Vector3( 3.8, 3.6, -2.6)), Color(0.84, 0.86, 0.85)],
	], m_rt_vcol)

	# 2. Slender Red/White Telecom Lattice Mast + Red Aviation Beacon (2 surfaces instead of 3!)
	var m_mast_vcol := _mk_std(Color.WHITE, 0.42, 0.42)
	m_mast_vcol.vertex_color_use_as_albedo = true
	var mast_base := CylinderMesh.new(); mast_base.top_radius = 0.22; mast_base.bottom_radius = 0.72; mast_base.height = 11.0; mast_base.radial_segments = 6
	var mast_tip  := CylinderMesh.new(); mast_tip.top_radius = 0.08; mast_tip.bottom_radius = 0.22; mast_tip.height = 6.5; mast_tip.radial_segments = 6
	var mast_lamp := SphereMesh.new(); mast_lamp.radius = 0.52; mast_lamp.height = 1.04; mast_lamp.radial_segments = 6; mast_lamp.rings = 3
	var mast_body := _merge_vcol_parts([
		[mast_base, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.5, 0.0)),  Color(0.80, 0.82, 0.84)],
		[mast_tip,  Transform3D(Basis.IDENTITY, Vector3(0.0, 14.0, 0.0)), Color(0.82, 0.16, 0.14)],
	], m_mast_vcol)
	var mast_mesh := GlbLoaderUtil.merge_primitives_by_material([
		{"mesh": mast_body, "xf": Transform3D.IDENTITY, "mat": m_mast_vcol},
		{"mesh": mast_lamp, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 17.4, 0.0)), "mat": _beacon_mat},
	])

	# 3. Japanese Rooftop Commercial Neon / Corporate Signboards (vivid per-instance colored neon panel stripes at Night!)
	var sign_sh := Shader.new()
	sign_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
uniform float glow_fac : hint_range(0.0, 1.0) = 0.0;
varying vec3 v_col;
void vertex() { v_col = COLOR.rgb; }
void fragment() {
	float border = max(smoothstep(0.45, 0.49, abs(UV.x - 0.5)), smoothstep(0.41, 0.48, abs(UV.y - 0.5)));
	float row_gap = smoothstep(0.44, 0.50, abs(UV.y - 0.5)) * 0.0 + (1.0 - smoothstep(0.03, 0.06, abs(UV.y - 0.5)));
	float glyph = step(0.30, fract(UV.x * 8.5 + floor(UV.y * 2.0) * 0.37)) * smoothstep(0.16, 0.22, UV.y) * smoothstep(0.84, 0.78, UV.y) * (1.0 - row_gap);
	vec3 panel = mix(v_col * 0.48, mix(v_col, vec3(0.96, 0.98, 1.0), 0.42), glyph * 0.90);
	panel = mix(panel, vec3(0.10, 0.12, 0.16), border);
	ALBEDO = panel;
	ROUGHNESS = mix(0.28, 0.58, border);
	METALLIC = mix(0.14, 0.68, border);
	// Saturated Tokyo neon emission capped below AgX #FFFFFF clip (vivid cyan/crimson/amber/royal blue at Night!)
	EMISSION = mix(v_col * 0.55, mix(v_col, vec3(1.0, 0.97, 0.92), 0.30), glyph) * (1.0 - border) * mix(0.03, 1.62, glow_fac);
}
"""
	_rooftop_sign_mat = ShaderMaterial.new()
	_rooftop_sign_mat.shader = sign_sh
	_rooftop_sign_mat.set_shader_parameter("glow_fac", maxf(_night_factor, _sunset_factor * 0.58))
	var sign_box := BoxMesh.new(); sign_box.size = Vector3(14.8, 4.4, 0.85); sign_box.material = _rooftop_sign_mat
	var sign_pal := [
		Color(0.08, 0.56, 0.98), # Odaiba Corporate Cyan
		Color(0.94, 0.16, 0.18), # Tokyo Crimson Brand
		Color(0.98, 0.66, 0.10), # Warm Amber Signage
		Color(0.10, 0.74, 0.46), # Showa Emerald Bank
		Color(0.14, 0.36, 0.96), # S.P.D. Royal Cobalt Blue (never blows to pure white!)
	]

	var hvac_xfs: Array[Transform3D] = []
	var hvac_infill_xfs: Array[Transform3D] = []
	var mast_xfs: Array[Transform3D] = []
	var sign_xfs: Array[Transform3D] = []; var sign_cols: Array[Color] = []
	var halo_xfs: Array[Transform3D] = []; var halo_cols: Array[Color] = []

	for p in building_parcels:
		var bt: int = clampi(int(p["type"]), 0, 7)
		if bt == 7:
			continue
		var pos: Vector3 = p["pos"]
		var sc: Vector3 = p["scale"]
		var ry: float = float(p["rot_y"])
		var bd: Vector3 = base_dims[bt]
		var top_y := bd.y * sc.y
		var is_infill := bool(p.get("infill", false))
		var bas := Basis(Vector3.UP, ry)

		if rng.randf() < (0.55 if is_infill else 0.88):
			var h_sc := rng.randf_range(0.68, 1.05) if is_infill else rng.randf_range(0.92, 1.38)
			var off := bas * Vector3(rng.randf_range(-2.2, 2.2), 0.0, rng.randf_range(-1.8, 1.8))
			var hxf := Transform3D(Basis(Vector3.UP, ry + float(rng.randi() % 4) * PI * 0.5).scaled(Vector3.ONE * h_sc), Vector3(pos.x + off.x, top_y - 0.15, pos.z + off.z))
			if is_infill:
				hvac_infill_xfs.append(hxf)
			else:
				hvac_xfs.append(hxf)
		if not is_infill and top_y > 46.0 and rng.randf() < 0.72:
			var m_sc := rng.randf_range(0.85, 1.32)
			var m_off := bas * Vector3(rng.randf_range(-3.0, 3.0), 0.0, rng.randf_range(-2.5, 2.5))
			var mp := Vector3(pos.x + m_off.x, top_y - 0.2, pos.z + m_off.z)
			mast_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * m_sc), mp))
			halo_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 5.2), mp + Vector3(0.0, 17.4 * m_sc, 0.0)))
			halo_cols.append(Color(1.0, 0.12, 0.08))
		if not is_infill and top_y >= 22.0 and top_y <= 82.0 and rng.randf() < 0.44:
			var s_off := bas * Vector3(0.0, 2.4, -bd.z * sc.z * 0.40)
			sign_xfs.append(Transform3D(bas.scaled(Vector3(rng.randf_range(0.95, 1.38), rng.randf_range(0.95, 1.22), 1.0)), Vector3(pos.x, top_y, pos.z) + s_off))
			sign_cols.append(sign_pal[rng.randi() % sign_pal.size()])

	# Add pulsing red aviation halo atop the 165m Megalo Tower & Rainbow Bridge twin pylons!
	halo_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 8.5), Vector3(0.0, 165.5, -705.0)))
	halo_cols.append(Color(1.0, 0.12, 0.08))
	for tp: Vector2 in MegaloCityLayout.BRIDGE_TOWERS:
		halo_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 6.5), Vector3(tp.x, 86.0, tp.y)))
		halo_cols.append(Color(1.0, 0.16, 0.10))

	_add_chunked_multimesh(rt, hvac_mesh, hvac_xfs, [], 720.0, false, 560.0)
	_add_chunked_multimesh(rt, hvac_mesh, hvac_infill_xfs, [], 640.0, false, 280.0)
	_add_chunked_multimesh(rt, mast_mesh, mast_xfs, [], 740.0, false, 780.0)
	_add_chunked_multimesh(rt, sign_box,  sign_xfs, sign_cols, 720.0, false, 640.0)

	# 4. 3 Iconic Red/White Construction Tower Cranes (ep49/e_002.jpg) — mathematically anchored into exact building roof heights (1 draw!)
	var cr_mast := BoxMesh.new(); cr_mast.size = Vector3(2.4, 34.0, 2.4)
	var cr_jib  := BoxMesh.new(); cr_jib.size  = Vector3(28.0, 1.9, 1.8)
	var cr_cab  := BoxMesh.new(); cr_cab.size  = Vector3(3.4, 3.0, 3.0)
	var crane_mesh := _merge_vcol_parts([
		[cr_mast, Transform3D(Basis.IDENTITY, Vector3(0.0, 17.0, 0.0)), Color(0.82, 0.16, 0.14)],
		[cr_jib,  Transform3D(Basis.IDENTITY, Vector3(8.5, 34.2, 0.0)), Color(0.80, 0.82, 0.84)],
		[cr_cab,  Transform3D(Basis.IDENTITY, Vector3(-1.2, 32.0, 0.0)), Color(0.82, 0.16, 0.14)],
	], m_mast_vcol)
	var crane_targets := [
		[Vector2(-144.0, -322.0), deg_to_rad(32.0)],
		[Vector2( 148.0, -210.0), deg_to_rad(-48.0)],
		[Vector2(-104.0, -430.0), deg_to_rad(118.0)],
	]
	var tc_xfs: Array[Transform3D] = []
	for ct in crane_targets:
		var txy: Vector2 = ct[0]
		var best_y := -1.0
		for p in building_parcels:
			var bp: Vector3 = p["pos"]
			if Vector2(bp.x - txy.x, bp.z - txy.y).length() < 6.0:
				var pbt: int = clampi(int(p["type"]), 0, 7)
				var psc: Vector3 = p["scale"]
				best_y = (base_dims[pbt] as Vector3).y * psc.y - 1.2
				break
		if best_y > 10.0:
			tc_xfs.append(Transform3D(Basis(Vector3.UP, float(ct[1])), Vector3(txy.x, best_y, txy.y)))
	_add_multimesh(rt, crane_mesh, tc_xfs, [], false, 760.0)

	# 5. 1-Draw-Call Additive Billboard Aviation Beacon Halos (visible Dusk/Night -> crisp Tokyo night beacons!)
	var h_quad := QuadMesh.new(); h_quad.size = Vector2.ONE
	var h_sh := Shader.new()
	h_sh.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform float pulse = 1.0;
varying vec3 v_col;
void vertex() {
	v_col = COLOR.rgb;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz),0,0,0), vec4(0,length(MODEL_MATRIX[1].xyz),0,0), vec4(0,0,length(MODEL_MATRIX[2].xyz),0), vec4(0,0,0,1));
}
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r2 = dot(p, p);
	float glow = exp(-r2 * 6.5) * 1.35 + exp(-r2 * 1.9) * 0.45;
	float a = clamp(glow * smoothstep(1.0, 0.2, length(p)) * pulse, 0.0, 1.0);
	ALBEDO = mix(v_col, vec3(1.0, 0.92, 0.85), clamp(exp(-r2 * 14.0), 0.0, 0.85)) * (2.6 * pulse);
	ALPHA = a;
}
"""
	_beacon_halo_mat = ShaderMaterial.new(); _beacon_halo_mat.shader = h_sh
	h_quad.material = _beacon_halo_mat
	_beacon_halo_mmi = _add_multimesh(rt, h_quad, halo_xfs, halo_cols, false, 1200.0)
	if _beacon_halo_mmi != null:
		_beacon_halo_mmi.visible = false


func _build_living_animated_traffic() -> void:
	## Rank #6 + #9: 46 Living Animated Japanese Vehicles (Sedans, Tokyo Yellow Taxis & White HiAce Vans)
	## smoothly gliding along Waterfront Arterial, Boulevard outer lanes, Shuto Expressway & Rainbow Bridge
	## with synchronized Grounded AO Shadows + Night Headlight/Taillight Ribbons (~0.04ms CPU @ 30Hz!)
	var tr_root := Node3D.new(); tr_root.name = "LivingMegaloTraffic"; add_child(tr_root)
	var car_mesh: Mesh = _prop_meshes.get("Prop_Civilian_Car", null)
	if car_mesh == null:
		return

	# Sculpted Multi-Part Japanese HiAce / Commercial Delivery Van (dark front/side/rear glass, bumpers, grille, lights & 4 real wheels!)
	var m_van_body := StandardMaterial3D.new()
	m_van_body.albedo_color = Color.WHITE; m_van_body.vertex_color_use_as_albedo = true
	m_van_body.metallic = 0.22; m_van_body.roughness = 0.30; m_van_body.clearcoat_enabled = true; m_van_body.clearcoat = 0.50
	var m_van_win  := _mk_std(Color(0.025, 0.042, 0.068), 0.12, 0.22)
	var m_van_trim := _mk_std(Color(0.11, 0.12, 0.14), 0.18, 0.72)
	var m_van_whl  := _mk_std(Color(0.05, 0.055, 0.06), 0.08, 0.86)
	var m_van_hl   := _mk_std(Color(0.95, 0.94, 0.86), 0.15, 0.18)
	var m_van_tl   := _mk_std(Color(0.76, 0.10, 0.08), 0.15, 0.22)
	var vb_lo := BoxMesh.new(); vb_lo.size = Vector3(1.86, 0.86, 4.66)
	var vb_hi := BoxMesh.new(); vb_hi.size = Vector3(1.78, 0.82, 4.38)
	var vw_front := BoxMesh.new(); vw_front.size = Vector3(1.66, 0.58, 0.12)
	var vw_side  := BoxMesh.new(); vw_side.size  = Vector3(1.84, 0.52, 2.35)
	var vw_rear  := BoxMesh.new(); vw_rear.size  = Vector3(1.52, 0.52, 0.10)
	var v_bump   := BoxMesh.new(); v_bump.size   = Vector3(1.92, 0.30, 0.24)
	var v_grille := BoxMesh.new(); v_grille.size = Vector3(1.05, 0.28, 0.10)
	var v_ac     := BoxMesh.new(); v_ac.size     = Vector3(0.92, 0.16, 1.15)
	var v_lamp   := BoxMesh.new(); v_lamp.size   = Vector3(0.36, 0.18, 0.10)
	var v_tire   := CylinderMesh.new(); v_tire.top_radius = 0.36; v_tire.bottom_radius = 0.36; v_tire.height = 0.26; v_tire.radial_segments = 10
	var tire_rot := Basis(Vector3.FORWARD, PI * 0.5)
	var van_mesh := GlbLoaderUtil.merge_primitives_by_material([
		{"mesh": vb_lo,    "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.74, 0.0)), "mat": m_van_body},
		{"mesh": vb_hi,    "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.54, 0.08)), "mat": m_van_body},
		{"mesh": vw_front, "xf": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(14.0)), Vector3(0.0, 1.54, -2.14)), "mat": m_van_win},
		{"mesh": vw_side,  "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.54, -0.78)), "mat": m_van_win},
		{"mesh": vw_rear,  "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.56,  2.26)), "mat": m_van_win},
		{"mesh": v_bump,   "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, -2.30)), "mat": m_van_trim},
		{"mesh": v_bump,   "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42,  2.30)), "mat": m_van_trim},
		{"mesh": v_grille, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.84, -2.32)), "mat": m_van_trim},
		{"mesh": v_ac,     "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 2.02,  0.35)), "mat": m_van_trim},
		{"mesh": v_lamp,   "xf": Transform3D(Basis.IDENTITY, Vector3(-0.68, 0.84, -2.32)), "mat": m_van_hl},
		{"mesh": v_lamp,   "xf": Transform3D(Basis.IDENTITY, Vector3( 0.68, 0.84, -2.32)), "mat": m_van_hl},
		{"mesh": v_lamp,   "xf": Transform3D(Basis.IDENTITY, Vector3(-0.72, 0.86,  2.32)), "mat": m_van_tl},
		{"mesh": v_lamp,   "xf": Transform3D(Basis.IDENTITY, Vector3( 0.72, 0.86,  2.32)), "mat": m_van_tl},
		{"mesh": v_tire,   "xf": Transform3D(tire_rot, Vector3(-0.86, 0.36, -1.42)), "mat": m_van_whl},
		{"mesh": v_tire,   "xf": Transform3D(tire_rot, Vector3( 0.86, 0.36, -1.42)), "mat": m_van_whl},
		{"mesh": v_tire,   "xf": Transform3D(tire_rot, Vector3(-0.86, 0.36,  1.42)), "mat": m_van_whl},
		{"mesh": v_tire,   "xf": Transform3D(tire_rot, Vector3( 0.86, 0.36,  1.42)), "mat": m_van_whl},
	])

	var rng := RandomNumberGenerator.new(); rng.seed = 200499
	var car_pal := [
		Color(0.86, 0.88, 0.90), Color(0.95, 0.78, 0.14), Color(0.78, 0.14, 0.12),
		Color(0.14, 0.22, 0.36), Color(0.93, 0.94, 0.92), Color(0.24, 0.28, 0.32),
	]
	var van_pal := [Color(0.94, 0.95, 0.94), Color(0.84, 0.87, 0.90), Color(0.92, 0.86, 0.72), Color(0.22, 0.46, 0.74)]

	# Define 8 smooth straight traffic tracks: Waterfront Arterial (2), Boulevard outer lanes (2), Shuto Expressway (2), Rainbow Bridge (2)
	var br_a := MegaloCityLayout.BRIDGE_START; var br_b := MegaloCityLayout.BRIDGE_END
	var br_dir := (br_b - br_a).normalized()
	var br_r := Vector2(-br_dir.y, br_dir.x)
	var tracks := [
		{"a": Vector3(-205.0, 0.085, -46.8), "b": Vector3(205.0, 0.085, -46.8), "spd": 14.5, "n": 7, "elev": false},
		{"a": Vector3( 205.0, 0.085, -57.2), "b": Vector3(-205.0, 0.085, -57.2), "spd": 15.2, "n": 7, "elev": false},
		{"a": Vector3( 17.8, 0.120, -74.0),  "b": Vector3( 17.8, 0.120, -540.0), "spd": 16.5, "n": 7, "elev": false},
		{"a": Vector3(-17.8, 0.120, -540.0), "b": Vector3(-17.8, 0.120, -74.0),  "spd": 16.0, "n": 7, "elev": false},
		{"a": Vector3(-184.2, 18.60, 120.0), "b": Vector3(-184.2, 18.60, -470.0), "spd": 24.0, "n": 6, "elev": true},
		{"a": Vector3(-175.8, 18.60, -470.0),"b": Vector3(-175.8, 18.60, 120.0),  "spd": 23.0, "n": 5, "elev": true},
		{"a": Vector3(br_a.x + br_r.x * 4.5, 21.62, br_a.y + br_r.y * 4.5), "b": Vector3(br_b.x + br_r.x * 4.5, 21.62, br_b.y + br_r.y * 4.5), "spd": 22.0, "n": 4, "elev": true},
		{"a": Vector3(br_b.x - br_r.x * 4.5, 21.62, br_b.y - br_r.y * 4.5), "b": Vector3(br_a.x - br_r.x * 4.5, 21.62, br_a.y - br_r.y * 4.5), "spd": 21.0, "n": 3, "elev": true},
	]

	_traffic_agents.clear()
	var car_xfs: Array[Transform3D] = []; var car_cols: Array[Color] = []
	var van_xfs: Array[Transform3D] = []; var van_cols: Array[Color] = []
	var sh_xfs: Array[Transform3D] = []
	var hl_xfs: Array[Transform3D] = []; var tl_xfs: Array[Transform3D] = []

	for tr in tracks:
		var a: Vector3 = tr["a"]; var b: Vector3 = tr["b"]
		var dv := b - a; var L := dv.length()
		var yaw := atan2(-dv.x, -dv.z)
		var n_cnt: int = int(tr["n"])
		for ci in range(n_cnt):
			var u := fposmod((float(ci) + rng.randf_range(0.08, 0.72)) / float(n_cnt), 1.0)
			var is_van := (rng.randf() < 0.28)
			var pos := a.lerp(b, u)
			var bas := Basis(Vector3.UP, yaw)
			var xf := Transform3D(bas, pos)
			var slot := 0
			if is_van:
				slot = van_xfs.size()
				van_xfs.append(xf); van_cols.append(van_pal[rng.randi() % van_pal.size()])
			else:
				slot = car_xfs.size()
				car_xfs.append(xf); car_cols.append(car_pal[rng.randi() % car_pal.size()])
			var sh_idx := sh_xfs.size()
			var bas_sh := bas.scaled(Vector3(2.35, 1.0, 5.1))
			var bas_hl := bas.scaled(Vector3(1.55, 0.34, 0.45))
			var bas_tl := bas.scaled(Vector3(1.55, 0.32, 0.40))
			sh_xfs.append(Transform3D(bas_sh, pos + Vector3(0.0, 0.03, 0.0)))
			var fwd := -bas.z
			var hl_off := fwd * 2.38 + Vector3(0.0, 0.74, 0.0)
			var tl_off := -fwd * 2.38 + Vector3(0.0, 0.78, 0.0)
			hl_xfs.append(Transform3D(bas_hl, pos + hl_off))
			tl_xfs.append(Transform3D(bas_tl, pos + tl_off))
			_traffic_agents.append({
				"a": a, "b": b, "u": u, "du": float(tr["spd"]) / maxf(10.0, L) * rng.randf_range(0.88, 1.14),
				"bas": bas, "bas_sh": bas_sh, "bas_hl": bas_hl, "bas_tl": bas_tl,
				"hl_off": hl_off, "tl_off": tl_off, "is_van": is_van, "slot": slot, "sh_idx": sh_idx,
			})

	_traffic_cars_mmi = _add_multimesh(tr_root, car_mesh, car_xfs, car_cols, false, 680.0)
	_traffic_vans_mmi = _add_multimesh(tr_root, van_mesh, van_xfs, van_cols, false, 680.0)
	_traffic_shad_mmi = _add_multimesh(tr_root, _build_car_contact_shadow_mesh(), sh_xfs, [], false, 420.0)

	_traffic_head_mat = _mk_std(Color(1.0, 0.96, 0.84), 0.0, 0.2, Color(1.0, 0.95, 0.80), 4.5)
	_traffic_tail_mat = _mk_std(Color(1.0, 0.14, 0.10), 0.0, 0.2, Color(1.0, 0.12, 0.08), 4.2)
	_traffic_head_mmi = _add_box_multimesh(tr_root, _traffic_head_mat, hl_xfs, false, 880.0)
	_traffic_tail_mmi = _add_box_multimesh(tr_root, _traffic_tail_mat, tl_xfs, false, 880.0)
	if _traffic_head_mmi != null: _traffic_head_mmi.visible = false
	if _traffic_tail_mmi != null: _traffic_tail_mmi.visible = false


func set_traffic_exclusion_zone(active: bool, center: Vector3 = Vector3.ZERO, radius_m: float = 82.0) -> void:
	## Keeps ambient Megalo City traffic cars/vans strictly clear of DekaBase Crawler's deployed 5-bay launch ramps!
	var new_rad_sq := radius_m * radius_m
	if active == _traffic_excl_active and (not active or (center.distance_squared_to(_traffic_excl_center) < 0.25 and absf(new_rad_sq - _traffic_excl_rad_sq) < 1.0)):
		return
	_traffic_excl_active = active
	_traffic_excl_center = center
	_traffic_excl_rad_sq = new_rad_sq
	if active:
		_step_living_traffic(0.0)


func _step_living_traffic(dt: float) -> void:
	if _traffic_agents.is_empty():
		return
	var mm_c: MultiMesh = _traffic_cars_mmi.multimesh if _traffic_cars_mmi != null else null
	var mm_v: MultiMesh = _traffic_vans_mmi.multimesh if _traffic_vans_mmi != null else null
	var mm_s: MultiMesh = _traffic_shad_mmi.multimesh if _traffic_shad_mmi != null else null
	var mm_h: MultiMesh = _traffic_head_mmi.multimesh if (_traffic_head_mmi != null and _traffic_head_mmi.visible) else null
	var mm_t: MultiMesh = _traffic_tail_mmi.multimesh if (_traffic_tail_mmi != null and _traffic_tail_mmi.visible) else null
	var hide_xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -50.0, 0.0))
	for ag in _traffic_agents:
		var u: float = fposmod(float(ag["u"]) + float(ag["du"]) * dt, 1.0)
		ag["u"] = u
		var pos: Vector3 = (ag["a"] as Vector3).lerp(ag["b"] as Vector3, u)
		var bas: Basis = ag["bas"]
		var blocked := _traffic_excl_active and (Vector2(pos.x - _traffic_excl_center.x, pos.z - _traffic_excl_center.z).length_squared() < _traffic_excl_rad_sq)
		var xf := hide_xf if blocked else Transform3D(bas, pos)
		var slot: int = int(ag["slot"])
		if bool(ag["is_van"]):
			if mm_v != null: mm_v.set_instance_transform(slot, xf)
		else:
			if mm_c != null: mm_c.set_instance_transform(slot, xf)
		var sh_i: int = int(ag["sh_idx"])
		if mm_s != null:
			mm_s.set_instance_transform(sh_i, hide_xf if blocked else Transform3D(ag["bas_sh"] as Basis, pos + Vector3(0.0, 0.03, 0.0)))
		if mm_h != null or mm_t != null:
			if mm_h != null: mm_h.set_instance_transform(sh_i, hide_xf if blocked else Transform3D(ag["bas_hl"] as Basis, pos + (ag["hl_off"] as Vector3)))
			if mm_t != null: mm_t.set_instance_transform(sh_i, hide_xf if blocked else Transform3D(ag["bas_tl"] as Basis, pos + (ag["tl_off"] as Vector3)))
	# Gentle gliding Tokyo Bay commuter ferries crossing the open coastal bay!
	if _bay_ferries_mmi != null and _bay_ferries_mmi.multimesh != null:
		_bay_ferry_phase = fposmod(_bay_ferry_phase + dt * 0.012, 1.0)
		var fmm := _bay_ferries_mmi.multimesh
		var p0 := Vector3(580.0, -2.4, 240.0).lerp(Vector3(-120.0, -2.4, 340.0), _bay_ferry_phase)
		var p1 := Vector3(-80.0, -2.4, 390.0).lerp(Vector3(620.0, -2.4, 290.0), fposmod(_bay_ferry_phase + 0.45, 1.0))
		fmm.set_instance_transform(0, Transform3D(_FERRY_BAS_0, p0))
		fmm.set_instance_transform(1, Transform3D(_FERRY_BAS_1, p1))
