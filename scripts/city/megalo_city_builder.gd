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
const SH_BEAM   := preload("res://shaders/searchlight_beam.gdshader")
const SH_POOL   := preload("res://shaders/light_pool.gdshader")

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
var _water_mat: ShaderMaterial
var _lamp_glow_mat: StandardMaterial3D
var _vending_glow_mat: StandardMaterial3D
var _beacon_mat: StandardMaterial3D
var _patrol_sirens: Array[StandardMaterial3D] = []
var _bridge_light_mat: StandardMaterial3D
var _night_fx_root: Node3D
var _searchlights: Array[Node3D] = []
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
	_build_street_furniture_trees_and_traffic()
	_build_night_atmosphere_fx()
	_build_distant_horizon_mountains()
	# Release setup-only mesh dictionary references once all MultiMeshes are instantiated (reclaims setup refs cleanly!)
	_bldg_meshes.clear()
	_prop_meshes.clear()
	_terrain_meshes.clear()
	_shadow_proxy_cache.clear()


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
	for rm in _road_shader_mats:
		if rm != null:
			rm.set_shader_parameter("night_factor", _night_factor)
			rm.set_shader_parameter("sunset_factor", _sunset_factor)
	if _water_mat != null:
		_water_mat.set_shader_parameter("night_factor", _night_factor)
		_water_mat.set_shader_parameter("sunset_factor", _sunset_factor)
		_water_mat.set_shader_parameter("sun_dir", _sun_dir)
	if _lamp_glow_mat != null:
		_lamp_glow_mat.emission_energy_multiplier = lerpf(0.35, 5.8, lamp_fac)
	if _vending_glow_mat != null:
		_vending_glow_mat.emission_energy_multiplier = lerpf(0.85, 3.6, lamp_fac)
	if _bridge_light_mat != null:
		_bridge_light_mat.emission_energy_multiplier = lerpf(0.35, 4.8, lamp_fac)
	if _night_fx_root != null:
		_night_fx_root.visible = _night_factor > 0.28


func step_animation(delta: float) -> void:
	_time += delta
	for i in _patrol_sirens.size():
		var pulse := 1.4 + 2.8 * maxf(0.0, sin(_time * 7.5 + float(i) * PI))
		_patrol_sirens[i].emission_energy_multiplier = pulse
	if _beacon_mat != null:
		var bp := 1.6 + 4.8 * pow(0.5 + 0.5 * sin(_time * 2.4), 3.0)
		_beacon_mat.emission_energy_multiplier = bp
	if _night_fx_root != null and _night_fx_root.visible:
		for si in _searchlights.size():
			_searchlights[si].rotation.z = sin(_time * 0.55 + float(si) * 2.1) * 0.32


func _find_meshes_recursive(node: Node, out: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out[mi.name] = mi.mesh.duplicate()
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
	for tk_pair in [["Prop_Tree_Broadleaf", "tree_foliage_broad.png"], ["Prop_Tree_Cypress", "tree_foliage_pine.png"]]:
		var tk: String = tk_pair[0]
		if _prop_meshes.has(tk):
			var tm: Mesh = _prop_meshes[tk]
			if tm.get_surface_count() >= 2:
				var ml := StandardMaterial3D.new()
				ml.albedo_texture = GlbLoaderUtil.load_runtime_texture(TEX_DIR + str(tk_pair[1]))
				ml.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				ml.alpha_scissor_threshold = 0.42
				ml.cull_mode = BaseMaterial3D.CULL_DISABLED
				ml.albedo_color = Color.WHITE
				ml.vertex_color_use_as_albedo = true
				ml.roughness = 0.84; ml.metallic = 0.0
				tm.surface_set_material(1, ml)
	for bk in ["Prop_HarborCrane", "Prop_MegaloTower", "Prop_RainbowBridge_Tower"]:
		if _prop_meshes.has(bk):
			var bm: Mesh = _prop_meshes[bk]
			var last_s := bm.get_surface_count() - 1
			if last_s >= 2:
				bm.surface_set_material(last_s, _beacon_mat)

	# Assign deep rugged PBR textures using native Blender metric UVs (3x fewer fragment taps than triplanar -> locked 60+ FPS!)
	var m_hill_grass := _mk_tex_mat("park_grass_albedo.png", "park_grass_normal.png", "", Vector3(1.1, 1.1, 1.0), 0.92, false)
	m_hill_grass.normal_scale = 1.18
	var m_ret_stone := _mk_tex_mat("stone_retaining_albedo.png", "stone_retaining_normal.png", "", Vector3(2.4, 2.4, 1.0), 0.90, false)
	m_ret_stone.normal_scale = 1.30
	var m_coping := _mk_tex_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "", Vector3(1.6, 1.6, 1.0), 0.86, false)
	var m_cliff_rock := _mk_tex_mat("cliff_rock_albedo.png", "cliff_rock_normal.png", "", Vector3(1.4, 1.4, 1.0), 0.92, false)
	m_cliff_rock.normal_scale = 1.25
	var m_mtn_ridge := _mk_tex_mat("cliff_rock_albedo.png", "cliff_rock_normal.png", "", Vector3(0.75, 0.75, 1.0), 0.96, false)
	m_mtn_ridge.albedo_color = Color(1.08, 1.24, 1.32)
	m_mtn_ridge.normal_scale = 0.70

	for hspec in HILL_SPECS:
		var hk: String = hspec[0]
		if _terrain_meshes.has(hk):
			var hm: Mesh = _terrain_meshes[hk]
			if hm.get_surface_count() >= 1: hm.surface_set_material(0, m_hill_grass)
			if hm.get_surface_count() >= 2: hm.surface_set_material(1, m_ret_stone)
			if hm.get_surface_count() >= 3: hm.surface_set_material(2, m_coping)
	for mk in ["Terrain_Mountain_RidgeA", "Terrain_Mountain_RidgeB"]:
		if _terrain_meshes.has(mk):
			(_terrain_meshes[mk] as Mesh).surface_set_material(0, m_mtn_ridge)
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
	var bas := Basis.looking_at(dir, up).scaled(Vector3(thick, thick, L))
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
	var urban_conc := _mk_ground_shader_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "plaza_concrete_orm.png", 0.042, Color(0.76, 0.78, 0.79))
	_add_box(geo, Vector3(1112.0, 6.0, 1068.0), Vector3(-304.0, -3.0, -346.0), urban_conc, true, 1, Vector3.ZERO, false)
	_add_box(geo, Vector3(710.0, 6.0, 26.0), Vector3(-505.0, -3.0, 192.0), urban_conc, true, 1, Vector3.ZERO, false)

	# East Industrial Harbor Container Quay Deck (1-pass World-XZ PBR shader + crane rails + safety berth stripe!)
	var quay_mat := _mk_ground_shader_mat("asphalt_albedo.png", "asphalt_normal.png", "asphalt_orm.png", 0.055, Color(0.88, 0.90, 0.92))
	_add_box(geo, Vector3(128.0, 6.0, 388.0), Vector3(268.0, -3.0, -156.0), quay_mat, true, 1, Vector3.ZERO, false)
	var m_rail := _mk_std(Color(0.32, 0.34, 0.37), 0.72, 0.38)
	var m_safe := _mk_std(Color(0.84, 0.64, 0.14), 0.05, 0.65)
	for rx in [311.5, 324.5]:
		_add_box(geo, Vector3(0.32, 0.08, 360.0), Vector3(rx, 0.04, -158.0), m_rail, false, 1, Vector3.ZERO, false)
	_add_box(geo, Vector3(0.55, 0.04, 382.0), Vector3(330.6, 0.02, -156.0), m_safe, false, 1, Vector3.ZERO, false)

	# 2. Concrete Coastal Seawall Coping Edges batched into 1 MultiMesh + 1 consolidated Layer-1 collider (0 wasted underwater shadow passes!)
	var seawall_mat := _mk_tex_mat("stone_retaining_albedo.png", "stone_retaining_normal.png", "", Vector3(0.22, 0.22, 0.22), 0.88, false)
	var sw_col := StaticBody3D.new(); sw_col.name = "CoastalSeawalls_L1"
	sw_col.collision_layer = 1; sw_col.collision_mask = 0; geo.add_child(sw_col)
	var sw_xfs: Array[Transform3D] = []
	for sw in [
		[Vector3(410.0, 2.8, 3.2), Vector3(42.0, -0.8, 188.5)],
		[Vector3(3.2, 2.8, 390.0), Vector3(332.5, -0.8, -156.0)],
		[Vector3(3.2, 2.8, 154.0), Vector3(252.5, -0.8, 114.0)],
		[Vector3(3.2, 2.8, 420.0), Vector3(252.5, -0.8, -560.0)],
	]:
		var sz: Vector3 = sw[0]; var sp: Vector3 = sw[1]
		sw_xfs.append(Transform3D(Basis.IDENTITY.scaled(sz), sp))
		var cs_sw := CollisionShape3D.new(); var bx_sw := BoxShape3D.new(); bx_sw.size = sz
		cs_sw.shape = bx_sw; cs_sw.position = sp; sw_col.add_child(cs_sw)
	_add_box_multimesh(geo, seawall_mat, sw_xfs, false)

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

	# 2B. Far-Shore Odaiba Reclaimed Landmass under Rainbow Bridge East End (780, 290) so bridge lands cleanly on real ground!
	var far_land := _mk_std(Color(0.46, 0.50, 0.52), 0.04, 0.90)
	_add_box(geo, Vector3(520.0, 6.0, 620.0), Vector3(990.0, -3.0, 340.0), far_land, false, 1, Vector3.ZERO, false)
	_add_box(geo, Vector3(4.0, 3.2, 620.0), Vector3(730.0, -0.6, 340.0), seawall_mat, false, 1, Vector3.ZERO, false)

	# 3. Sparkling Animated Megalo Bay Ocean Surface (Y = -2.4m, huge coastal horizon!)
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = SH_WATER
	_water_mat.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	_water_mat.set_shader_parameter("wave_lut", GlbLoaderUtil.get_wave_grad_lut_rgba8())
	_water_mat.set_shader_parameter("night_factor", _night_factor)
	var water_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(4600.0, 4600.0); pm.subdivide_width = 8; pm.subdivide_depth = 8
	water_mi.mesh = pm
	water_mi.position = Vector3(520.0, -2.4, 260.0)
	water_mi.material_override = _water_mat
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	geo.add_child(water_mi)


func _build_hq_compound_plinth_and_parks() -> void:
	## Iconic 2004 Toei DekaBase HQ Plinth, Stepped Promenade, Viaduct Perimeter Railings,
	## Brick Planters & Landscaped Green Park Berms (tv_tokuonna_dekabase.jpg + crwl_033.jpg + uvfa_016.jpg!)
	var hq_ctx := Node3D.new(); hq_ctx.name = "DekaBase_HQ_Compound"; add_child(hq_ctx)

	# 1. Weathered Odaiba Architectural Grey Concrete Compound Deck (widened East to X=+89m for 5-Bay DekaMachine Launch Wing!)
	var plinth_mat := _mk_ground_shader_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "plaza_concrete_orm.png", 0.08, Color(0.68, 0.71, 0.74))
	_add_box(hq_ctx, Vector3(154.0, 0.14, 104.0), Vector3(13.0, -0.06, 14.5), plinth_mat, false, 1, Vector3.ZERO, false)

	# Subtle dark concrete apron slabs directly under DekaBase HQ paws + rear service deck
	var pad_dark := _mk_std(Color(0.32, 0.35, 0.38), 0.10, 0.82)
	_add_box(hq_ctx, Vector3(56.0, 0.04, 48.0), Vector3(0.0, 0.005, 25.5), pad_dark, false, 1, Vector3.ZERO, false)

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
	_add_chunked_multimesh(hq_ctx, "Prop_Fence_Viaduct", fence_xforms, [], 360.0, false, 340.0)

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
	var shrub_mesh := SphereMesh.new()
	shrub_mesh.radius = 1.0; shrub_mesh.height = 1.35; shrub_mesh.radial_segments = 6; shrub_mesh.rings = 3
	var m_shrub := _mk_tex_mat("park_grass_albedo.png", "park_grass_normal.png", "", Vector3(1.6, 1.6, 1.0), 0.90, false)
	m_shrub.albedo_color = Color(0.58, 0.72, 0.56)
	m_shrub.vertex_color_use_as_albedo = true
	shrub_mesh.material = m_shrub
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
	_add_box_multimesh(hq_ctx, brick_mat, planter_xfs, false, 180.0)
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
	_add_chunked_multimesh(hq_ctx, shrub_mesh, shrub_xfs, shrub_cols, 380.0, false, 320.0)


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
		var y_off := 0.042 if is_ns else 0.032
		if idx == 0: y_off = 0.048
		var bas := (Basis.IDENTITY if is_ns else Basis(Vector3.UP, PI * 0.5)).scaled(Vector3(w, 1.0, length))
		var xf := Transform3D(bas, Vector3(mid.x, y_off, mid.y))
		var cd := Color(w, length, 0.0, 0.0)
		if mode == 1: r1_xfs.append(xf); r1_cus.append(cd)
		else: r2_xfs.append(xf); r2_cus.append(cd)
		idx += 1

	var pm_unit1 := PlaneMesh.new(); pm_unit1.size = Vector2.ONE; pm_unit1.material = m_road_m1
	var pm_unit2 := PlaneMesh.new(); pm_unit2.size = Vector2.ONE; pm_unit2.material = m_road_m2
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
				int_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(nw + 1.0, 1.0, ew + 1.0)), Vector3(nx, 0.056, ez)))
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
			cw_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(42.0, 1.0, 5.0)), Vector3(0.0, 0.064, cz + dz)))
			cw_cus.append(Color(44.0, 5.2, 0.0, 0.0))
		for dx in [-26.2, 26.2]:
			cw_xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3(20.0, 1.0, 4.4)), Vector3(dx, 0.064, cz)))
			cw_cus.append(Color(20.0, 4.6, 0.0, 0.0))
	var pm_cw := PlaneMesh.new(); pm_cw.size = Vector2.ONE; pm_cw.material = m_road_m3
	_add_multimesh_custom(rd_root, pm_cw, cw_xfs, cw_cus, false, 480.0)


func _build_shuto_expressway_viaduct() -> void:
	## GPU-Instanced Tokyo Shuto-Expressway Elevated Highway (116 individual nodes -> 6 MultiMesh draw calls!)
	var shuto := Node3D.new(); shuto.name = "ShutoExpressway_Viaduct"; add_child(shuto)
	var deck_h := 18.5
	var deck_w := 17.5
	var m_conc := _mk_std(Color(0.54, 0.56, 0.57), 0.04, 0.88)
	var m_wall := _mk_std(Color(0.68, 0.70, 0.71), 0.08, 0.80)
	var m_sign := _mk_std(Color(0.05, 0.36, 0.20), 0.12, 0.44)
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


func _build_rainbow_suspension_bridge() -> void:
	## Fully GPU-Instanced Odaiba Rainbow Bridge (149 individual nodes -> 6 GPU draw calls! Pixel-identical!)
	var br := Node3D.new(); br.name = "MegaloBay_RainbowBridge"; add_child(br)
	var a := MegaloCityLayout.BRIDGE_START
	var b := MegaloCityLayout.BRIDGE_END
	var dv := b - a; var L := dv.length(); var mid := (a + b) * 0.5; var yaw := atan2(dv.x, dv.y)

	var m_steel := _mk_std(Color(0.76, 0.78, 0.80), 0.34, 0.38)
	var m_conc  := _mk_std(Color(0.54, 0.56, 0.58), 0.05, 0.86)
	var m_cable := _mk_std(Color(0.42, 0.46, 0.52), 0.62, 0.32)
	var m_road  := _mk_road_shader_mat(2, 22.0, L)
	_bridge_light_mat = _mk_std(Color(0.95, 0.98, 1.0), 0.1, 0.2, Color(0.82, 0.94, 1.0), 0.4)

	# 1. Twin 86m White Suspension Pylons
	var tw_xforms: Array[Transform3D] = []
	for tp: Vector2 in MegaloCityLayout.BRIDGE_TOWERS:
		tw_xforms.append(Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), Vector3(tp.x, -2.5, tp.y)))
	_add_multimesh(br, "Prop_RainbowBridge_Tower", tw_xforms, [], false)

	# 2. Double-Deck Truss Span + Concrete Anchorages + West Sloped Ramp batched cleanly!
	var span := Node3D.new()
	span.position = Vector3(mid.x, 21.5, mid.y)
	span.rotation.y = yaw
	br.add_child(span)
	_add_box(span, Vector3(25.0, 4.2, L), Vector3(0.0, -2.1, 0.0), m_steel, false, 1, Vector3.ZERO, false)

	var conc_xfs: Array[Transform3D] = []
	for end_z in [-L * 0.5, L * 0.5]:
		conc_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(32.0, 26.0, 22.0)), Vector3(0.0, -12.0, end_z)))

	var ramp_len := 118.0
	var ramp_pitch := atan2(21.5, ramp_len)
	var ramp_z := -L * 0.5 - ramp_len * 0.5
	var ramp_rot := Basis(Vector3.RIGHT, -ramp_pitch)
	conc_xfs.append(Transform3D(ramp_rot.scaled(Vector3(22.5, 2.4, ramp_len)), Vector3(0.0, -11.4, ramp_z)))
	for rp_i in range(1, 4):
		var t := float(rp_i) / 4.0
		var ph := 21.5 * (1.0 - t)
		conc_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(16.0, ph, 3.2)), Vector3(0.0, -21.5 + ph * 0.5, -L * 0.5 - ramp_len * t)))
	_add_box_multimesh(span, m_conc, conc_xfs, false)

	# Both bridge road surfaces (main deck + sloped approach ramp) in 1 MultiMesh draw call!
	var br_road_xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY.scaled(Vector3(22.0, 1.0, L)), Vector3(0.0, 0.08, 0.0)),
		Transform3D(ramp_rot, Vector3(0.0, -11.4, ramp_z)) * Transform3D(Basis.IDENTITY.scaled(Vector3(20.5, 1.0, ramp_len)), Vector3(0.0, 1.24, 0.0)),
	]
	var br_road_cus: Array[Color] = [Color(22.0, L, 0.0, 0.0), Color(20.5, ramp_len, 0.0, 0.0)]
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


func _build_harbor_port_and_containers() -> void:
	## East Megalo Bay Industrial Port: Red/White Gantry Cranes (ep49/e_002.jpg!) + Stacked Shipping Containers + Megalo Tower!
	var port := Node3D.new(); port.name = "MegaloBay_HarborAndLandmarks"; add_child(port)

	# 1. 4 Towering 38m Red-and-White Harbor Gantry Cranes — FIXED +PI*0.5 so booms extend OUT OVER MEGALO BAY WATER!
	var crane_xforms: Array[Transform3D] = []
	for cz in [-295.0, -210.0, -125.0, -40.0]:
		crane_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(318.0, 0.0, cz)))
	_add_multimesh(port, "Prop_HarborCrane", crane_xforms, [], false)

	# 1B. 2 Moored Container Cargo Freighters docked right under the harbor gantry booms!
	var ship_xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(346.0, -2.4, -225.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(346.0, -2.4, -82.0)),
	]
	_add_multimesh(port, "Prop_CargoShip", ship_xfs, [], false)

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
		var is_near := Vector2(pos.x, pos.z + 140.0).length() < 285.0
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

	# Optimal Embree-friendly spatial chunking (300m near / 500m far) balances draw calls vs hardware frustum/occlusion culling!
	for bt in range(8):
		if bt < _bldg_meshes.size() and _bldg_meshes[bt] != null:
			if not near_buckets[bt].is_empty():
				var xfs_n: Array[Transform3D] = []
				for item in near_buckets[bt]: xfs_n.append(item)
				_add_chunked_multimesh(city_root, _bldg_meshes[bt], xfs_n, [], 300.0, true)
			if not far_buckets[bt].is_empty():
				var xfs_f: Array[Transform3D] = []
				for item in far_buckets[bt]: xfs_f.append(item)
				_add_chunked_multimesh(city_root, _bldg_meshes[bt], xfs_f, [], 500.0, false)


func _build_street_furniture_trees_and_traffic() -> void:
	## Human-scale Tokusatsu scale props (4.5m cars, 7.2m gooseneck streetlamps, guardrails,
	## traffic signals, utility poles, road signs & 350+ Japanese park trees) via GPU MultiMesh!
	var props := Node3D.new(); props.name = "StreetFurnitureAndNature"; add_child(props)
	var rng := RandomNumberGenerator.new(); rng.seed = 2004100

	# 1. 7.2m Curved Japanese Gooseneck Cobra-Head Streetlamps — FIXED: ZERO lamps inside central roadway or cross intersections!
	var lamp_xfs: Array[Transform3D] = []
	var lx := -208.0
	while lx <= 172.0:
		var clear_road := absf(lx) >= 26.5 and absf(lx + 220.0) > 14.0 and absf(lx - 185.0) > 14.0
		if clear_road:
			lamp_xfs.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(lx, 0.0, -39.8)))
			lamp_xfs.append(Transform3D(Basis(Vector3.UP, PI),  Vector3(lx, 0.0, -64.8)))
		lx += 24.0
	# Clean hero streetlamps bracketing the Frontage Promenade right outside the 48m Crawler gate (tv_tokuonna_dekabase.jpg!)
	for h_lx in [-25.5, 25.5]:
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
	_add_chunked_multimesh(props, "Prop_Streetlamp_Gooseneck", lamp_xfs, [], 360.0, false, 440.0)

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
	_add_chunked_multimesh(props, "Prop_Guardrail_WBeam", gr_xfs, [], 340.0, false, 280.0)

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
		_add_chunked_multimesh(props, pf_mesh, pf_xfs, [], 220.0, false, 210.0)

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
	_add_chunked_multimesh(props, "Prop_TrafficLight_JP", tl_xfs, [], 340.0, false, 420.0)
	_add_chunked_multimesh(props, "Prop_RoadSign_JP", rs_xfs, [], 340.0, false, 240.0)
	_add_chunked_multimesh(props, "Prop_ConvexMirror_JP", cm_xfs, [], 340.0, false, 220.0)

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
	_add_chunked_multimesh(props, "Prop_UtilityPole_JP", up_xfs, [], 580.0, false, 300.0)
	var wire_m := BoxMesh.new(); wire_m.size = Vector3.ONE
	wire_m.material = _mk_std(Color(0.08, 0.09, 0.11), 0.1, 0.85)
	_add_chunked_multimesh(props, wire_m, wire_xfs, [], 220.0, false, 190.0)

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
			mm_spd.set_instance_transform(i, Transform3D(Basis(Vector3.UP, croy), cpos))
			mm_spd.set_instance_custom_data(i, Color(float(i % 2), 0.0, 0.0, 0.0))
			var cs := CollisionShape3D.new(); var car_box := BoxShape3D.new(); car_box.size = Vector3(1.9, 1.45, 4.5)
			cs.shape = car_box; cs.position = cpos + Vector3(0.0, 0.72, 0.0); cs.rotation.y = croy
			car_col.add_child(cs)
		var mmi_spd := MultiMeshInstance3D.new()
		mmi_spd.multimesh = mm_spd
		mmi_spd.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi_spd.visibility_range_end = 360.0
		props.add_child(mmi_spd)

	# 5B. Iconic White-over-Black Japanese S.P.D. Police Vans (tv_rc_mobile01.jpg!)
	var van_xfs: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(86.0)),  Vector3(-34.0, 0.0, -47.2)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-16.0)), Vector3( 32.0, 0.0, -14.0)),
	]
	_add_multimesh(props, "Prop_SPD_PoliceVan", van_xfs, [], true, 340.0)

	# 6. Multi-Color Japanese Civilian Traffic Cars along Frontage Arterial & Megalo Boulevard (crwl_033.jpg!)
	var car_palette := [
		Color(0.84, 0.86, 0.88), # Silver coupe (NSX style from crwl_033.jpg!)
		Color(0.76, 0.12, 0.12), # Red sports car (crwl_033.jpg!)
		Color(0.92, 0.93, 0.91), # Pearl white kei van
		Color(0.14, 0.22, 0.34), # Dark navy minivan
		Color(0.54, 0.52, 0.47), # Champagne beige sedan
		Color(0.18, 0.26, 0.20), # Dark green compact
	]
	var civ_xfs: Array[Transform3D] = []
	var civ_cols: Array[Color] = []
	# Along Frontage Waterfront Arterial (East-West lanes)
	for cx in [-132.0, -96.0, -64.0, -42.0, 12.0, 48.0, 86.0, 134.0]:
		var lane_z := -46.8 if rng.randf() < 0.5 else -57.2
		var dir_y := -PI * 0.5 if lane_z < -52.0 else PI * 0.5
		civ_xfs.append(Transform3D(Basis(Vector3.UP, dir_y), Vector3(cx, 0.04, lane_z)))
		civ_cols.append(car_palette[rng.randi() % car_palette.size()])
	# Along Central Megalo Boulevard outer lanes (leaving central Mecha fight lane wide open!)
	for cz in [-86.0, -118.0, -182.0, -214.0, -242.0, -328.0, -356.0, -412.0, -448.0]:
		var lx_c := -16.5 if rng.randf() < 0.5 else 16.5
		var ry_c := 0.0 if lx_c > 0.0 else PI
		civ_xfs.append(Transform3D(Basis(Vector3.UP, ry_c), Vector3(lx_c, 0.05, cz)))
		civ_cols.append(car_palette[rng.randi() % car_palette.size()])
	_add_chunked_multimesh(props, "Prop_Civilian_Car", civ_xfs, civ_cols, 320.0, false, 340.0)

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
	_add_chunked_multimesh(props, "Prop_Tree_Broadleaf", broad_n_xfs, broad_n_cols, 280.0, true, 540.0)
	_add_chunked_multimesh(props, "Prop_Tree_Broadleaf", broad_f_xfs, broad_f_cols, 500.0, false, 540.0)
	_add_chunked_multimesh(props, "Prop_Tree_Cypress",   cyp_n_xfs,   cyp_n_cols,   280.0, true, 540.0)
	_add_chunked_multimesh(props, "Prop_Tree_Cypress",   cyp_f_xfs,   cyp_f_cols,   500.0, false, 540.0)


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
		pool_xfs.append(Transform3D(Basis.IDENTITY, Vector3(px, 0.10, -42.5)))
		pool_xfs.append(Transform3D(Basis.IDENTITY, Vector3(px, 0.10, -62.5)))
	for pz in [-84.0, -110.0, -136.0, -184.0, -210.0, -236.0, -292.0, -318.0]:
		pool_xfs.append(Transform3D(Basis.IDENTITY, Vector3(-22.5, 0.10, pz)))
		pool_xfs.append(Transform3D(Basis.IDENTITY, Vector3( 22.5, 0.10, pz)))
	_add_multimesh(_night_fx_root, pool_mesh, pool_xfs, [], false, 420.0)

	# 2. 4 Warm Sodium OmniLights with distance_fade & tight cluster overlap illuminating Frontage Road cleanly at night!
	for lp in [Vector3(-25.5, 9.0, -42.0), Vector3(25.5, 9.0, -42.0), Vector3(-52.0, 9.0, -52.0), Vector3(52.0, 9.0, -52.0)]:
		var ol := OmniLight3D.new()
		ol.position = lp; ol.light_color = Color(1.0, 0.76, 0.40); ol.light_energy = 4.6; ol.omni_range = 28.0; ol.shadow_enabled = false
		ol.distance_fade_enabled = true; ol.distance_fade_begin = 190.0; ol.distance_fade_length = 45.0
		_night_fx_root.add_child(ol)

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
		_night_fx_root.add_child(hl)

	# 4. 2 Silky Volumetric Fresnel-Faded Tokusatsu Searchlight Beams (q_spd_base_04.jpg — ZERO hard cylinder edges!)
	var beam_m := CylinderMesh.new(); beam_m.top_radius = 9.5; beam_m.bottom_radius = 0.85; beam_m.height = 148.0; beam_m.radial_segments = 24; beam_m.cap_top = false; beam_m.cap_bottom = false
	var beam_mat := ShaderMaterial.new(); beam_mat.shader = SH_BEAM
	beam_mat.set_shader_parameter("beam_color", Color(0.80, 0.90, 1.0))
	beam_mat.set_shader_parameter("intensity", 0.24)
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
	## Sculpted Multi-Ridge Kanagawa / Boso / Tokyo-Bay Coastal Mountain Ranges (replaces primitive horizon cones!)
	var rim := Node3D.new(); rim.name = "DistantCoastalHorizon"; add_child(rim)
	var m_a: Mesh = _terrain_meshes.get("Terrain_Mountain_RidgeA", null)
	var m_b: Mesh = _terrain_meshes.get("Terrain_Mountain_RidgeB", null)
	var rng := RandomNumberGenerator.new(); rng.seed = 7712

	var xfs_a: Array[Transform3D] = []
	var xfs_b: Array[Transform3D] = []
	for i in range(18):
		var ang := (float(i) / 18.0) * TAU
		var r := rng.randf_range(1240.0, 1480.0)
		var px := cos(ang) * r
		var pz := sin(ang) * r - 180.0
		var sy := rng.randf_range(0.78, 1.35)
		var sx := rng.randf_range(0.95, 1.45)
		# Keep open sea view lower across Megalo Bay South-East so horizon ocean stays expansive!
		if px > 320.0 and pz > 120.0:
			sy *= 0.42
		# Tangential orientation wrapping smoothly around the horizon ring!
		var yaw := atan2(px, pz)
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, 1.1)), Vector3(px, 0.0, pz))
		if i % 2 == 0: xfs_a.append(xf)
		else: xfs_b.append(xf)
	if m_a != null: _add_multimesh(rim, m_a, xfs_a, [], false)
	if m_b != null: _add_multimesh(rim, m_b, xfs_b, [], false)
