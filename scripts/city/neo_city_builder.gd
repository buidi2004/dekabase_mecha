class_name NeoCityBuilder
extends Node3D
## Neo City 2099 — Switchable Cyberpunk Neo-Tokyo Metropolis for DekaBase Mecha (Godot 4.8 Vulkan · GTX 1650 4GB)
## Combines:
##   - Hero Downtown Blocks from `assets/models/city/neo_city_cybercore.glb` (CyberCity_2099_V2 cleaned of trees,
##     boosted Japanese neon signage + monorail loops + exact Layer-1 building colliders)
##   - 2km Towering Neo-Tokyo Skyline Ring instanced via GPU MultiMesh from `assets/models/city/neo_city_skyscrapers.glb`
##     (55m–300m East Asian night skyscrapers, strictly OPAQUE + bright window emission, ~4 draw calls!)
##   - Wet Rain-Slicked Cyber-Asphalt Deck with exact subterranean B1 Vault + 2 HQ shaft cutouts (`MECHA_PARK_POS = (0,0,26)`)
##     so DekaBase HQ, walkable B1 5-Vehicle Hangar (F1<->B1 stairs & elevator [0]), Crawler 5-bay launch, Robo 88.5m,
##     #02 PatGyror VTOL flight & 75m Giant Boss Daijinryuu all work 100% seamlessly!
##   - Grand 100m-Wide Central Neon Avenue + Overhead Cyber-Arches + Elevated Monorail Tracks + 64 Animated Flying
##     Cyber Hover-Traffic Neon Streams + Sweeping Cyan/Magenta Sky-Searchlights!

const GLB_SKYSCRAPERS := "res://assets/models/city/neo_city_skyscrapers.glb"
const GLB_CYBERCORE   := "res://assets/models/city/neo_city_cybercore.glb"
const GLB_KB3D_BLDGS  := "res://assets/models/city/kb3d_neocity_buildings.glb"
const GLB_KB3D_PROPS  := "res://assets/models/city/kb3d_neocity_props.glb"
const SH_GROUND       := preload("res://shaders/megalo_ground.gdshader")
const SH_BEAM         := preload("res://shaders/searchlight_beam.gdshader")
const TEX_CITY_DIR    := "res://assets/textures/city/"

const B1_VAULT_HOLE := [[-31.0, 31.0, -17.0, 41.0]]
const HQ_SHAFT_HOLES := [
	[-11.82, -7.38, 33.18, 37.62],  # Glass Turbolift Shaft
	[  4.98, 12.02, 30.18, 37.62],  # Grand Switchback Stairwell F1<->B1
]

var _city_active := true
var _all_static_bodies: Array[StaticBody3D] = []
var _hq_shaft_hatch_meshes: Array[MeshInstance3D] = []
var _hq_shaft_hatch_bodies: Array[StaticBody3D] = []
var _hq_shaft_hatches_closed := false
var _bounce_uplights_root: Node3D = null


func set_night_omni_lights_enabled(on: bool) -> void:
	if _bounce_uplights_root != null and _bounce_uplights_root.visible != on:
		_bounce_uplights_root.visible = on

var _traffic_excl_active := false
var _traffic_excl_center := Vector3.ZERO
var _traffic_excl_rad_sq := 75.0 * 75.0

const _BASIS_ROT90 := Basis(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0))
const _HIDE_XF := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -500.0, 0.0))

var _hover_mmi: MultiMeshInstance3D
var _hover_axis_z: PackedByteArray = PackedByteArray()
var _hover_dir: PackedFloat32Array = PackedFloat32Array()
var _hover_alt: PackedFloat32Array = PackedFloat32Array()
var _hover_lane: PackedFloat32Array = PackedFloat32Array()
var _hover_pos: PackedFloat32Array = PackedFloat32Array()
var _hover_spd: PackedFloat32Array = PackedFloat32Array()
var _monorail_trains: Array[Dictionary] = []
var _searchlights: Array[Node3D] = []
var _sl_phases: PackedFloat32Array = PackedFloat32Array()
var _holo_panels: Array[MeshInstance3D] = []
var _holo_base_y: PackedFloat32Array = PackedFloat32Array()
var _placed_tower_xzr: Array[Vector3] = []
var _time := 0.0
var _hover_accum_dt := 0.0


func build_neo_city() -> void:
	name = "NeoCity_2099_3D"
	_all_static_bodies.clear()
	_hq_shaft_hatch_meshes.clear()
	_hq_shaft_hatch_bodies.clear()
	_monorail_trains.clear()
	_searchlights.clear()
	_sl_phases.clear()
	_holo_panels.clear()
	_holo_base_y.clear()
	_placed_tower_xzr.clear()

	_build_wet_cyber_ground_and_hq_pad()
	_build_grand_neon_avenue_and_arches()
	_build_cybercore_downtown_blocks()
	_build_neo_skyscrapers_horizon_ring()
	_build_mid_ring_cyber_clusters()
	_build_horizon_skyline_wall()
	_build_flying_hover_traffic()
	_build_sky_searchlights_and_holo_gates()
	_build_avenue_neon_bounce_lights()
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
	_city_active = active
	visible = active
	for sb in _all_static_bodies:
		if is_instance_valid(sb):
			sb.collision_layer = int(sb.get_meta("orig_col_layer", 1)) if active else 0
	for i in _hq_shaft_hatch_bodies.size():
		var hb := _hq_shaft_hatch_bodies[i]
		if is_instance_valid(hb):
			hb.collision_layer = (1 if (_hq_shaft_hatches_closed and active) else 0)


func set_hq_shaft_hatches_closed(closed: bool) -> void:
	if closed == _hq_shaft_hatches_closed:
		return
	_hq_shaft_hatches_closed = closed
	for hm in _hq_shaft_hatch_meshes:
		if is_instance_valid(hm):
			hm.visible = closed
	for hb in _hq_shaft_hatch_bodies:
		if is_instance_valid(hb):
			hb.collision_layer = 1 if (closed and _city_active) else 0


func set_traffic_exclusion_zone(active: bool, center: Vector3 = Vector3.ZERO, radius_m: float = 82.0) -> void:
	_traffic_excl_active = active
	_traffic_excl_center = center
	_traffic_excl_rad_sq = radius_m * radius_m


func _mk_std(col: Color, met: float, rough: float, em: Color = Color.BLACK, em_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.metallic = met
	m.roughness = rough
	if em_e > 0.01:
		m.emission_enabled = true
		m.emission = em
		m.emission_energy_multiplier = em_e
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mk_wet_ground_mat(albedo_file: String, normal_file: String, orm_file: String, uv_scale: float, tint: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SH_GROUND
	sm.set_shader_parameter("tex_albedo", GlbLoaderUtil.load_runtime_texture(TEX_CITY_DIR + albedo_file))
	sm.set_shader_parameter("tex_normal", GlbLoaderUtil.load_runtime_texture(TEX_CITY_DIR + normal_file))
	sm.set_shader_parameter("tex_orm",    GlbLoaderUtil.load_runtime_texture(TEX_CITY_DIR + orm_file))
	sm.set_shader_parameter("albedo_tint", tint)
	sm.set_shader_parameter("uv_scale", uv_scale)
	return sm


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, with_col: bool = false, col_layer: int = 1, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = false) -> MeshInstance3D:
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
	_add_box_multimesh(parent, mat, xfs)


func _add_box_multimesh(parent: Node3D, mat: Material, xfs: Array[Transform3D], vis_end: float = 0.0) -> MultiMeshInstance3D:
	if xfs.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new(); bm.size = Vector3.ONE
	bm.material = mat
	mm.mesh = bm
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if vis_end > 1.0:
		mmi.visibility_range_end = vis_end
	parent.add_child(mmi)
	return mmi


func _build_wet_cyber_ground_and_hq_pad() -> void:
	var g := Node3D.new(); g.name = "NeoGround_And_HQPad"; add_child(g)
	# Rain-slicked obsidian cyber-asphalt spanning 2.96km x 2.44km with exact subterranean B1 cutout!
	var wet_asphalt := _mk_wet_ground_mat("asphalt_albedo.png", "asphalt_normal.png", "asphalt_orm.png", 0.055, Color(0.42, 0.46, 0.56))
	_add_slab_with_cutouts(g, -1480.0, 1480.0, -1480.0, 960.0, -6.0, 0.0, wet_asphalt, true, 1, B1_VAULT_HOLE)
	_add_slab_with_cutouts(g,  -31.0,  31.0,  -17.0,  41.0, -0.26, 0.0, wet_asphalt, true, 1, HQ_SHAFT_HOLES)

	# Clean outer perimeter invisible Layer-1 barrier walls at ±1460 / +940 / -1460
	var perim_col := StaticBody3D.new()
	perim_col.name = "NeoOuterPerimeter_L1"
	perim_col.collision_layer = 1; perim_col.collision_mask = 0
	g.add_child(perim_col)
	for pw in [
		[Vector3(4.0, 120.0, 2408.0), Vector3(-1460.0, 60.0, -260.0)],
		[Vector3(4.0, 120.0, 2408.0), Vector3( 1460.0, 60.0, -260.0)],
		[Vector3(2928.0, 120.0, 4.0), Vector3(0.0, 60.0, -1460.0)],
		[Vector3(2928.0, 120.0, 4.0), Vector3(0.0, 60.0,   940.0)],
	]:
		var cs_pw := CollisionShape3D.new(); var bx_pw := BoxShape3D.new(); bx_pw.size = pw[0]
		cs_pw.shape = bx_pw; cs_pw.position = pw[1]; perim_col.add_child(cs_pw)

	# Non-solid visual outer skirt / dusk apron extending to R=3400m (6800 x 6800m centered at Z=-260).
	# Strictly 4 wing slabs outside the solid deck so B1_VAULT_HOLE & inner deck suffer zero overlap/z-fighting!
	var skirt_mat := _mk_wet_ground_mat("asphalt_albedo.png", "asphalt_normal.png", "asphalt_orm.png", 0.055, Color(0.36, 0.40, 0.50))
	var skirt_y := -0.04
	var skirt_h := 0.04
	var skirt_xfs: Array[Transform3D] = [
		# West wing: X in [-3400, -1478], Z in [-3660, 3140]
		Transform3D(Basis.IDENTITY.scaled(Vector3(1922.0, skirt_h, 6800.0)), Vector3(-2439.0, skirt_y, -260.0)),
		# East wing: X in [1478, 3400], Z in [-3660, 3140]
		Transform3D(Basis.IDENTITY.scaled(Vector3(1922.0, skirt_h, 6800.0)), Vector3( 2439.0, skirt_y, -260.0)),
		# North wing: X in [-1478, 1478], Z in [-3660, -1478]
		Transform3D(Basis.IDENTITY.scaled(Vector3(2956.0, skirt_h, 2182.0)), Vector3(0.0, skirt_y, -2569.0)),
		# South wing: X in [-1478, 1478], Z in [958, 3140]
		Transform3D(Basis.IDENTITY.scaled(Vector3(2956.0, skirt_h, 2182.0)), Vector3(0.0, skirt_y,  2049.0)),
	]
	var skirt_mmi := _add_box_multimesh(g, skirt_mat, skirt_xfs, 0.0)
	if skirt_mmi != null:
		skirt_mmi.name = "NeoOuterSkirtApron_6800m"

	# Auto-sealing tarmac hatches over the 2 HQ vertical shafts (OPEN in HQ mode; CLOSED when Crawler/Robo departs!)
	for h in HQ_SHAFT_HOLES:
		var hw: float = float(h[1]) - float(h[0])
		var hd: float = float(h[3]) - float(h[2])
		var hx: float = 0.5 * (float(h[0]) + float(h[1]))
		var hz: float = 0.5 * (float(h[2]) + float(h[3]))
		var hm := _add_box(g, Vector3(hw, 0.28, hd), Vector3(hx, -0.115, hz), wet_asphalt, true, 1, Vector3.ZERO, false)
		hm.visible = false
		_hq_shaft_hatch_meshes.append(hm)
		for ch in hm.get_children():
			if ch is StaticBody3D:
				(ch as StaticBody3D).collision_layer = 0
				_hq_shaft_hatch_bodies.append(ch as StaticBody3D)

	# S.P.D. Neo-Command Launch Pad Plinth directly around DekaBase HQ (`MECHA_PARK_POS = (0,0,26)`)
	var pad_mat := _mk_std(Color(0.08, 0.10, 0.14), 0.55, 0.22)
	_add_slab_with_cutouts(g, -62.0, 62.0, -34.0, 64.0, -0.02, 0.022, pad_mat, false, 1, HQ_SHAFT_HOLES)

	# Glowing Cyber-Cyan & Hot-Magenta Launch Pad Perimeter Lines (batched in 2 MultiMeshes!)
	var mat_cyan := _mk_std(Color(0.08, 0.92, 1.0), 0.1, 0.2, Color(0.08, 0.92, 1.0), 3.4)
	var mat_mag  := _mk_std(Color(1.0, 0.14, 0.58), 0.1, 0.2, Color(1.0, 0.14, 0.58), 3.2)
	var cyan_xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY.scaled(Vector3(124.0, 0.04, 0.42)), Vector3(0.0, 0.03, -34.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(124.0, 0.04, 0.42)), Vector3(0.0, 0.03,  64.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.42, 0.04, 98.0)), Vector3(-62.0, 0.03, 15.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.42, 0.04, 98.0)), Vector3(+62.0, 0.03, 15.0)),
		# Front glass door cyber guide lane
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.18, 0.03, 15.0)), Vector3(-8.55, 0.03, -4.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.18, 0.03, 15.0)), Vector3(-6.70, 0.03, -4.0)),
	]
	var mag_xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY.scaled(Vector3(118.0, 0.03, 0.24)), Vector3(0.0, 0.03, -32.2)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(118.0, 0.03, 0.24)), Vector3(0.0, 0.03,  62.2)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.24, 0.03, 94.0)), Vector3(-60.2, 0.03, 15.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.24, 0.03, 94.0)), Vector3(+60.2, 0.03, 15.0)),
	]
	_add_box_multimesh(g, mat_cyan, cyan_xfs, 480.0)
	_add_box_multimesh(g, mat_mag,  mag_xfs,  480.0)


func _build_grand_neon_avenue_and_arches() -> void:
	## 100m-Wide Central Neo-Tokyo Cyberpunk Boulevard (`X in [-50..+50], Z in [-34..-580]`)
	## + Raised Textured Sidewalks & Stepped Monorail Plinths + Animated Dual Neon Monorail Trains
	## + Open-Sky Cantilevered Cyber-Pylons (ZERO obstruction for 88.5m Robo & 82m Boss!) + Distant Y=116m Megagate Arch!
	var av := Node3D.new(); av.name = "NeoGrandAvenue_And_Monorail"; add_child(av)
	var mat_steel   := _mk_std(Color(0.14, 0.17, 0.23), 0.68, 0.38)
	var mat_plinth  := _mk_std(Color(0.25, 0.28, 0.35), 0.18, 0.68)
	var mat_walk    := _mk_wet_ground_mat("plaza_concrete_albedo.png", "plaza_concrete_normal.png", "plaza_concrete_orm.png", 0.08, Color(0.28, 0.31, 0.38))
	var mat_xwalk   := _mk_std(Color(0.58, 0.74, 0.86), 0.05, 0.42, Color(0.40, 0.78, 0.94), 0.38)
	var mat_cyan    := _mk_std(Color(0.10, 0.90, 1.00), 0.10, 0.22, Color(0.10, 0.90, 1.00), 2.05)
	var mat_mag     := _mk_std(Color(1.00, 0.16, 0.58), 0.10, 0.22, Color(1.00, 0.16, 0.58), 1.95)
	var mat_amber   := _mk_std(Color(1.00, 0.70, 0.18), 0.10, 0.22, Color(1.00, 0.70, 0.18), 1.85)

	# Raised Textured Concrete Sidewalk Decks flanking the PBR wet-asphalt Grand Boulevard (grounds piers, lamps & curbs!)
	for sx: float in [-1.0, +1.0]:
		_add_box(av, Vector3(20.0, 0.30, 560.0), Vector3(sx * 56.0, 0.15, -314.0), mat_walk, true, 1, Vector3.ZERO, false)

	var steel_xfs: Array[Transform3D] = []
	var plinth_xfs: Array[Transform3D] = []
	var xwalk_xfs: Array[Transform3D] = []
	var cyan_xfs: Array[Transform3D] = []
	var mag_xfs: Array[Transform3D] = []
	var amb_xfs: Array[Transform3D] = []

	# Sleek neon road curbs & lane strips (cleanly elevated at Y=0.025 over real PBR wet asphalt!)
	for sx: float in [-46.0, -22.0, +22.0, +46.0]:
		var arr := cyan_xfs if absf(sx) > 30.0 else mag_xfs
		arr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.32, 0.035, 560.0)), Vector3(sx, 0.022, -316.0)))
	for di in range(28):
		var dz := -48.0 - float(di) * 20.0
		amb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.34, 0.035, 8.2)), Vector3(0.0, 0.022, dz)))
	# Realistic wet-painted crosswalk stripes (non-glaring, human-proportioned!)
	for cwz: float in [-66.0, -148.0, -278.0, -326.0]:
		for ci in range(-10, 11):
			xwalk_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.82, 0.022, 3.2)), Vector3(float(ci) * 3.8, 0.015, cwz)))

	# Elevated Dual-Flank Monorail Viaduct Beams, Stepped Concrete Base Plinths & Support Piers (`X = ±58m, Y = 22m`) + Layer-1 Colliders!
	var pier_col := StaticBody3D.new()
	pier_col.name = "NeoMonorail_PierColliders_L1"
	pier_col.collision_layer = 1; pier_col.collision_mask = 0
	av.add_child(pier_col)
	for sx: float in [-1.0, +1.0]:
		var mx: float = sx * 58.0
		steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(5.6, 2.8, 600.0)), Vector3(mx, 22.0, -334.0)))
		cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.24, 0.34, 600.0)), Vector3(mx - sx * 2.84, 22.4, -334.0)))
		mag_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.24, 0.34, 600.0)), Vector3(mx - sx * 2.84, 21.3, -334.0)))
		for pi in range(11):
			var pz := -46.0 - float(pi) * 56.0
			# Grounded stepped concrete plinth sitting cleanly on the Y=0.30m raised sidewalk!
			plinth_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(4.8, 1.35, 5.2)), Vector3(mx, 0.92, pz)))
			steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.2, 20.4, 3.6)), Vector3(mx, 11.4, pz)))
			cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.42, 0.34, 3.82)), Vector3(mx, 2.2, pz)))
			cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.42, 0.34, 3.82)), Vector3(mx, 18.0, pz)))
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new(); bx.size = Vector3(4.6, 21.5, 5.0)
			cs.shape = bx; cs.position = Vector3(mx, 10.75, pz)
			pier_col.add_child(cs)

	# Monumental Open-Sky Cantilevered Cyber-Pylons along X=±58m (central 90m sky corridor 100% UNOBSTRUCTED for 88.5m Robo & 82m Boss!)
	for az: float in [-74.0, -186.0, -298.0, -410.0]:
		for sx: float in [-1.0, +1.0]:
			var px: float = sx * 58.0
			steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.8, 40.0, 3.0)), Vector3(px, 43.0, az)))
			# Inward cantilevered neon-trimmed blade stopping at X=±45m (never slices Robo/Boss!)
			steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(14.0, 2.2, 2.8)), Vector3(sx * 51.5, 62.0, az)))
			cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(13.6, 0.28, 0.32)), Vector3(sx * 51.5, 60.8, az + 1.5)))
			mag_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(13.6, 0.28, 0.32)), Vector3(sx * 51.5, 63.2, az + 1.5)))
			cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.30, 36.0, 0.32)), Vector3(px - sx * 1.48, 43.0, az + 1.5)))

	# Single Iconic High-Altitude Neo-Tokyo Megagate Arch at Y=116m (clears 88.5m Robo & 82m Boss by +28m; crisp non-fusing neon spacing!)
	var gate_z := -492.0
	steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(120.0, 3.8, 4.2)), Vector3(0.0, 116.0, gate_z)))
	steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.8, 94.0, 4.2)), Vector3(-58.0, 69.0, gate_z)))
	steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.8, 94.0, 4.2)), Vector3(+58.0, 69.0, gate_z)))
	cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(114.0, 0.28, 0.36)), Vector3(0.0, 113.8, gate_z + 2.2)))
	mag_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(114.0, 0.28, 0.36)), Vector3(0.0, 118.2, gate_z + 2.2)))

	# Cyber Streetlamp Poles anchored on raised sidewalks (`X = ±48m`, every 36m)
	for sx: float in [-1.0, +1.0]:
		for li in range(15):
			var lz := -42.0 - float(li) * 36.0
			plinth_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.1, 0.55, 1.1)), Vector3(sx * 48.5, 0.55, lz)))
			steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.42, 11.0, 0.42)), Vector3(sx * 48.5, 6.0, lz)))
			steel_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.8, 0.34, 0.38)), Vector3(sx * 46.7, 11.4, lz)))
			var larr := cyan_xfs if (li % 2 == 0) else mag_xfs
			larr.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.8, 0.22, 0.48)), Vector3(sx * 46.1, 11.15, lz)))

	_add_box_multimesh(av, mat_steel,  steel_xfs,  760.0)
	_add_box_multimesh(av, mat_plinth, plinth_xfs, 620.0)
	_add_box_multimesh(av, mat_xwalk,  xwalk_xfs,  420.0)
	_add_box_multimesh(av, mat_cyan,   cyan_xfs,   720.0)
	_add_box_multimesh(av, mat_mag,    mag_xfs,    720.0)
	_add_box_multimesh(av, mat_amber,  amb_xfs,    580.0)

	# Bold continuous outer expressways (Z=-1420, Z=-720, Z=-1100, X=±920, X=±1260 + Central Ave north ext).
	# Wide dark-glass asphalt decks + raised steel curb shoulders + thick unbroken glowing side rails (zero stippling/z-fight!).
	var out_road_mat := _mk_std(Color(0.085, 0.108, 0.160), 0.50, 0.24)
	var out_curb_mat := _mk_std(Color(0.115, 0.138, 0.195), 0.62, 0.34)
	var out_cyan_mat := _mk_std(Color(0.10, 0.88, 1.00), 0.10, 0.22, Color(0.10, 0.88, 1.00), 1.65)
	var out_mag_mat  := _mk_std(Color(1.00, 0.18, 0.60), 0.10, 0.22, Color(1.00, 0.18, 0.60), 1.55)
	var out_amb_mat  := _mk_std(Color(1.00, 0.72, 0.22), 0.10, 0.22, Color(1.00, 0.72, 0.22), 1.45)
	var out_lane_mat := _mk_std(Color(0.58, 0.72, 0.86), 0.12, 0.32, Color(0.46, 0.68, 0.88), 0.52)

	var out_road_xfs: Array[Transform3D] = []
	var out_curb_xfs: Array[Transform3D] = []
	var out_cyan_xfs: Array[Transform3D] = []
	var out_mag_xfs: Array[Transform3D] = []
	var out_amb_xfs: Array[Transform3D] = []
	var out_lane_xfs: Array[Transform3D] = []

	# Helper splits a 1D road range around intersection gaps so glowing curbs/rails never cross intersections!
	var split_spans := func(a0: float, a1: float, gaps: Array) -> Array:
		var spans: Array = [[a0, a1]]
		for gp in gaps:
			var g0: float = float(gp[0])
			var g1: float = float(gp[1])
			var next_s: Array = []
			for sp in spans:
				var s0: float = float(sp[0])
				var s1: float = float(sp[1])
				if g1 <= s0 or g0 >= s1:
					next_s.append(sp)
				else:
					if s0 < g0 - 0.5:
						next_s.append([s0, g0])
					if g1 < s1 - 0.5:
						next_s.append([g1, s1])
			spans = next_s
		return spans

	var ew_gaps := [
		[-1289.0, -1231.0], [-949.0, -891.0], [-50.0, 50.0], [891.0, 949.0], [1231.0, 1289.0],
	]
	var ns_gaps := [
		[-1449.0, -1391.0], [-1131.0, -1069.0], [-751.0, -689.0],
	]

	# 1. Central Grand Avenue north extension (Z=-596 -> -1448, width 96m, Y_top=0.085m)
	out_road_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(96.0, 0.095, 852.0)), Vector3(0.0, 0.0375, -1022.0)))
	for seg_z in split_spans.call(-1448.0, -596.0, ns_gaps):
		var z0: float = float(seg_z[0]); var z1: float = float(seg_z[1])
		var slen: float = z1 - z0; var zc: float = 0.5 * (z0 + z1)
		for sx: float in [-48.2, 48.2]:
			out_curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.8, 0.72, slen)), Vector3(sx, 0.42, zc)))
			out_cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.35, 0.44, slen)), Vector3(sx, 1.00, zc)))
		for sx: float in [-23.0, 23.0]:
			out_lane_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.05, 0.04, slen)), Vector3(sx, 0.105, zc)))
		out_amb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.25, 0.06, slen)), Vector3(0.0, 0.115, zc)))
		# Shoulder-mounted cyber-light pylons every ~180m along straight segments (non-colliding, outside travel lanes!)
		var py_z := z0 + 60.0
		while py_z <= z1 - 60.0:
			for sx: float in [-50.2, 50.2]:
				out_curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.4, 15.0, 1.4)), Vector3(sx, 7.5, py_z)))
				out_cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.2, 0.55, 1.1)), Vector3(sx - signf(sx) * 1.4, 14.8, py_z)))
			py_z += 180.0

	# 2. East-West outer cross & north perimeter expressways (Z=-720, -1100 width 60m; Z=-1420 width 56m; Y_top=0.065m)
	for rspec in [[-720.0, 60.0, false], [-1100.0, 60.0, false], [-1420.0, 56.0, true]]:
		var rz: float = float(rspec[0]); var rw: float = float(rspec[1]); var is_north_rim: bool = bool(rspec[2])
		var half_w: float = rw * 0.5
		out_road_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2900.0, 0.075, rw)), Vector3(0.0, 0.0275, rz)))
		if is_north_rim:
			# Continuous northern outer rim wall along Z=-1448.5
			out_curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2900.0, 0.78, 2.8)), Vector3(0.0, 0.45, rz - half_w - 0.6)))
			out_cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2900.0, 0.48, 1.40)), Vector3(0.0, 1.08, rz - half_w - 0.6)))
		for seg_x in split_spans.call(-1450.0, 1450.0, ew_gaps):
			var x0: float = float(seg_x[0]); var x1: float = float(seg_x[1])
			var slen: float = x1 - x0; var xc: float = 0.5 * (x0 + x1)
			if not is_north_rim:
				out_curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(slen, 0.72, 2.4)), Vector3(xc, 0.42, rz - half_w - 0.4)))
				out_cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(slen, 0.44, 1.30)), Vector3(xc, 1.00, rz - half_w - 0.4)))
			out_curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(slen, 0.72, 2.4)), Vector3(xc, 0.42, rz + half_w + 0.4)))
			out_cyan_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(slen, 0.44, 1.30)), Vector3(xc, 1.00, rz + half_w + 0.4)))
			for lz_off: float in [-half_w * 0.48, half_w * 0.48]:
				out_lane_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(slen, 0.04, 0.92)), Vector3(xc, 0.085, rz + lz_off)))
			out_amb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(slen, 0.06, 1.15)), Vector3(xc, 0.095, rz)))
			# Sparse shoulder light pylons framing expressways cleanly
			var py_x := x0 + 95.0
			while py_x <= x1 - 95.0:
				for sz_sign: float in [-1.0, 1.0]:
					var pz_py: float = rz + sz_sign * (half_w + 2.2)
					out_curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.3, 14.5, 1.3)), Vector3(py_x, 7.25, pz_py)))
					out_amb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.1, 0.50, 3.0)), Vector3(py_x, 14.3, pz_py - sz_sign * 1.3)))
				py_x += 220.0

	# 3. North-South outer ring expressways (X=±920, ±1260, width 56m, Z in [-1448, 920], Y_top=0.045m)
	for rx: float in [-1260.0, -920.0, 920.0, 1260.0]:
		out_road_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(56.0, 0.055, 2368.0)), Vector3(rx, 0.0175, -264.0)))
		for seg_z in split_spans.call(-1448.0, 920.0, ns_gaps):
			var z0: float = float(seg_z[0]); var z1: float = float(seg_z[1])
			var slen: float = z1 - z0; var zc: float = 0.5 * (z0 + z1)
			for sx_off: float in [-28.4, 28.4]:
				out_curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.4, 0.72, slen)), Vector3(rx + sx_off, 0.40, zc)))
				out_mag_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.30, 0.44, slen)), Vector3(rx + sx_off, 0.98, zc)))
			for lx_off: float in [-13.5, 13.5]:
				out_lane_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.92, 0.04, slen)), Vector3(rx + lx_off, 0.065, zc)))
			out_amb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.15, 0.06, slen)), Vector3(rx, 0.075, zc)))
			var py_z := z0 + 110.0
			while py_z <= z1 - 110.0:
				for sx_sign: float in [-1.0, 1.0]:
					var px_py: float = rx + sx_sign * 30.2
					out_curb_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.3, 14.5, 1.3)), Vector3(px_py, 7.25, py_z)))
					out_mag_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(3.0, 0.50, 1.1)), Vector3(px_py - sx_sign * 1.3, 14.3, py_z)))
				py_z += 240.0

	_add_box_multimesh(av, out_road_mat, out_road_xfs, 0.0)
	_add_box_multimesh(av, out_curb_mat, out_curb_xfs, 0.0)
	_add_box_multimesh(av, out_cyan_mat, out_cyan_xfs, 0.0)
	_add_box_multimesh(av, out_mag_mat,  out_mag_xfs,  0.0)
	_add_box_multimesh(av, out_amb_mat,  out_amb_xfs,  0.0)
	_add_box_multimesh(av, out_lane_mat, out_lane_xfs, 0.0)

	# 2 Animated 3-Car Cyberpunk Neon Monorail Trains gliding along BOTH X=±58m viaduct tracks at Y=24.9m!
	var mat_train_body := _mk_std(Color(0.11, 0.14, 0.20), 0.78, 0.24)
	var mat_train_win  := _mk_std(Color(0.25, 0.94, 1.00), 0.05, 0.14, Color(0.25, 0.94, 1.00), 2.4)
	var mat_train_tail := _mk_std(Color(1.00, 0.18, 0.54), 0.05, 0.14, Color(1.00, 0.18, 0.54), 2.8)
	var train_specs := [
		[-58.0, -142.0, -1.0, 26.0, mat_cyan, mat_train_tail],
		[+58.0, -188.0, +1.0, 28.0, mat_mag,  mat_train_win],
	]
	for ti in train_specs.size():
		var tsp: Array = train_specs[ti]
		var tr := MeshInstance3D.new()
		tr.name = "NeoMonorail_Train_%d" % ti
		tr.position = Vector3(float(tsp[0]), 24.9, float(tsp[1]))
		var parts: Array = []
		var b_body := BoxMesh.new(); b_body.size = Vector3(3.4, 3.1, 13.0)
		var b_win  := BoxMesh.new(); b_win.size  = Vector3(3.52, 0.72, 11.4)
		var b_trim := BoxMesh.new(); b_trim.size = Vector3(3.52, 0.24, 12.6)
		var b_head := BoxMesh.new(); b_head.size = Vector3(2.8, 0.55, 0.35)
		var b_tail := BoxMesh.new(); b_tail.size = Vector3(2.8, 0.45, 0.35)
		for ci in range(-1, 2):
			var cz := float(ci) * 14.2
			parts.append({"mesh": b_body, "mat": mat_train_body, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, cz))})
			parts.append({"mesh": b_win,  "mat": mat_train_win,  "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, cz))})
			parts.append({"mesh": b_trim, "mat": tsp[4],         "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, -0.78, cz))})
		var fz := 21.0 * float(tsp[2])
		parts.append({"mesh": b_head, "mat": mat_train_win, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, -0.25, fz))})
		parts.append({"mesh": b_tail, "mat": tsp[5],        "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, -0.25, -fz))})
		tr.mesh = GlbLoaderUtil.merge_primitives_by_material(parts)
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tr.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		av.add_child(tr)
		_monorail_trains.append({"node": tr, "z": float(tsp[1]), "dir": float(tsp[2]), "spd": float(tsp[3])})


func _build_cybercore_downtown_blocks() -> void:
	## Hero Neo-Tokyo Downtown Blocks: prefers user's KitBash3D Mini Kit: Neo City (`kb3d_neocity_buildings.glb`)
	## with instanced GPU MultiMesh + exact Layer-1 colliders + street-level kiosks (`kb3d_neocity_props.glb`).
	## Falls back to `neo_city_cybercore.glb` if the KitBash3D GLB is absent.
	if _try_build_kb3d_neocity_district():
		return
	if not ResourceLoader.exists(GLB_CYBERCORE) and not FileAccess.file_exists(GLB_CYBERCORE) and not FileAccess.file_exists(ProjectSettings.globalize_path(GLB_CYBERCORE)):
		return
	var proto := GlbLoaderUtil.load_glb_scene(GLB_CYBERCORE, false)
	if proto == null:
		return
	var proto_meshes: Array[Dictionary] = []
	for pmi in GlbLoaderUtil.find_all_meshes(proto):
		if pmi.mesh != null:
			proto_meshes.append({"mesh": pmi.mesh, "xf": pmi.transform})
	proto.queue_free()
	if proto_meshes.is_empty():
		return

	var core_root := Node3D.new(); core_root.name = "NeoCity_CyberCore_Downtown"; add_child(core_root)
	var col_body := StaticBody3D.new()
	col_body.name = "NeoCyberCore_BlockColliders_L1"
	col_body.collision_layer = 1; col_body.collision_mask = 0
	core_root.add_child(col_body)

	# Orient the trimmed towering Japanese neon wall (`+X` edge cleanly capped <= +83.2m — 0 sidewalk/monorail intrusion!) INWARD on BOTH flanks!
	# At X = ±152.5m, inner neon tower face sits cleanly at X = ±69.3m (3.3m BEHIND the ±66m sidewalk outer curb & 11.3m clear of ±58m Monorail!)
	var block_specs := [
		[Vector3(-152.5, 0.0, -145.0),   0.0, Vector3(1.0, 1.14, 1.0), Vector3(-164.5, 54.0, -145.0), Vector3(190.0, 108.0, 196.0)],  # West Downtown Core
		[Vector3(+152.5, 0.0, -195.0), 180.0, Vector3(1.0, 1.16, 1.0), Vector3(+164.5, 55.0, -195.0), Vector3(190.0, 110.0, 196.0)],  # East Downtown Core
		[Vector3(-152.5, 0.0, -345.0),   0.0, Vector3(1.0, 1.24, 1.0), Vector3(-164.5, 59.0, -345.0), Vector3(190.0, 118.0, 196.0)],  # North-West Cyber Spire
		[Vector3(+152.5, 0.0, -395.0), 180.0, Vector3(1.0, 1.20, 1.0), Vector3(+164.5, 57.0, -395.0), Vector3(190.0, 114.0, 196.0)],  # North-East Cyber Spire
	]
	# Wave 9 Zero-Visual-Loss Instancing: batch all 4 CyberCore downtown blocks into 1 MultiMesh (-117 draw calls!)
	# + add conservative low-podium inset BoxOccluder3D cores to cull unseen horizon towers behind solid downtown bases!
	var block_xfs: Array[Transform3D] = []
	for bi in block_specs.size():
		var sp: Array = block_specs[bi]
		var b_bas := Basis(Vector3.UP, deg_to_rad(float(sp[1]))).scaled_local(sp[2] as Vector3)
		block_xfs.append(Transform3D(b_bas, sp[0] as Vector3))
		# Crisp perimeter block collider (inner edge at X=±65m — strictly clear of Monorail X=±58m & Grand Avenue X in [-50..+50]!)
		var cpos: Vector3 = sp[3]
		var csz: Vector3 = sp[4]
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new(); bx.size = csz
		cs.shape = bx; cs.position = cpos
		col_body.add_child(cs)
		var oi := OccluderInstance3D.new()
		oi.name = "CyberCore_PodiumOcc_%d" % bi
		var bo := BoxOccluder3D.new()
		bo.size = Vector3(csz.x * 0.52, 26.0, csz.z * 0.56)
		oi.occluder = bo
		oi.position = Vector3(cpos.x, 13.0, cpos.z)
		core_root.add_child(oi)
	for pmi_idx in proto_meshes.size():
		var pm: Dictionary = proto_meshes[pmi_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pm["mesh"]
		mm.instance_count = block_xfs.size()
		var local_xf: Transform3D = pm["xf"]
		for bi in block_xfs.size():
			mm.set_instance_transform(bi, block_xfs[bi] * local_xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "CyberCore_Blocks_MM_%02d" % pmi_idx
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		core_root.add_child(mmi)


func _try_build_kb3d_neocity_district() -> bool:
	var has_glb := ResourceLoader.exists(GLB_KB3D_BLDGS) or FileAccess.file_exists(GLB_KB3D_BLDGS) or FileAccess.file_exists(ProjectSettings.globalize_path(GLB_KB3D_BLDGS))
	if not has_glb:
		return false
	var proto := GlbLoaderUtil.load_glb_scene(GLB_KB3D_BLDGS, false)
	if proto == null:
		return false

	var mesh_map: Dictionary = {}
	var aabb_map: Dictionary = {}
	for pmi in GlbLoaderUtil.find_all_meshes(proto):
		if pmi.mesh == null:
			continue
		var key: String = pmi.name
		mesh_map[key] = {"mesh": pmi.mesh, "xf": pmi.transform}
		aabb_map[key] = pmi.mesh.get_aabb()
	proto.queue_free()
	if mesh_map.is_empty():
		return false

	var root := Node3D.new()
	root.name = "NeoCity_KB3D_Downtown"
	add_child(root)

	var col_body := StaticBody3D.new()
	col_body.name = "NeoKB3D_BlockColliders_L1"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	root.add_child(col_body)

	# [mesh_key, position, yaw_deg, uniform_scale]
	# Strictly clear of Grand Avenue X in [-50..+50], Monorail X=±58m, sidewalk X=±66m, and HQ pad Z in [-42..+60]!
	var placements: Array = [
		# --- West Frontage Row (facing East onto Grand Neon Avenue) ---
		["KB3D_BldgMD_A", Vector3(-92.0,  0.0,  -56.0),  90.0, 1.15],
		["KB3D_BldgLG_C", Vector3(-106.0, 0.0, -108.0),  90.0, 1.00],
		["KB3D_BldgMD_C", Vector3(-100.0, 0.0, -178.0),  90.0, 1.05],
		["KB3D_BldgLG_A", Vector3(-124.0, 0.0, -258.0),  90.0, 1.05],
		["KB3D_BldgLG_B", Vector3(-116.0, 0.0, -352.0),  90.0, 1.00],
		["KB3D_BldgMD_B", Vector3(-96.0,  0.0, -432.0),  90.0, 1.15],
		["KB3D_BldgLG_C", Vector3(-108.0, 0.0, -500.0),  90.0, 0.92],
		# --- East Frontage Row (facing West onto Grand Neon Avenue) ---
		["KB3D_BldgMD_A", Vector3( 92.0,  0.0,  -56.0), -90.0, 1.15],
		["KB3D_BldgLG_C", Vector3( 106.0, 0.0, -108.0), -90.0, 1.00],
		["KB3D_BldgMD_C", Vector3( 100.0, 0.0, -178.0), -90.0, 1.05],
		["KB3D_BldgLG_A", Vector3( 124.0, 0.0, -258.0), -90.0, 1.05],
		["KB3D_BldgLG_B", Vector3( 116.0, 0.0, -352.0), -90.0, 1.00],
		["KB3D_BldgMD_B", Vector3( 96.0,  0.0, -432.0), -90.0, 1.15],
		["KB3D_BldgLG_C", Vector3( 108.0, 0.0, -500.0), -90.0, 0.92],
		# --- Secondary Mid-Depth Skyline Flanks (rich layered KitBash3D silhouette) ---
		["KB3D_BldgLG_B", Vector3(-210.0, 0.0, -135.0), 180.0, 1.05],
		["KB3D_BldgMD_C", Vector3(-205.0, 0.0, -230.0),  90.0, 1.12],
		["KB3D_BldgLG_A", Vector3(-225.0, 0.0, -330.0),   0.0, 1.00],
		["KB3D_BldgLG_C", Vector3(-210.0, 0.0, -445.0),  90.0, 1.10],
		["KB3D_BldgLG_B", Vector3( 210.0, 0.0, -135.0),   0.0, 1.05],
		["KB3D_BldgMD_C", Vector3( 205.0, 0.0, -230.0), -90.0, 1.12],
		["KB3D_BldgLG_A", Vector3( 225.0, 0.0, -330.0), 180.0, 1.00],
		["KB3D_BldgLG_C", Vector3( 210.0, 0.0, -445.0), -90.0, 1.10],
		# --- Far North Avenue Terminator (dramatic skyscraper backdrop behind Boss Arena) ---
		["KB3D_BldgLG_B", Vector3(-165.0, 0.0, -610.0),   0.0, 1.15],
		["KB3D_BldgLG_B", Vector3( 165.0, 0.0, -610.0), 180.0, 1.15],
		["KB3D_BldgLG_C", Vector3( -78.0, 0.0, -645.0),   0.0, 1.12],
		["KB3D_BldgLG_C", Vector3(  78.0, 0.0, -645.0), 180.0, 1.12],
	]

	var xfs_by_key: Dictionary = {}
	for k in mesh_map.keys():
		xfs_by_key[k] = []

	for i in placements.size():
		var sp: Array = placements[i]
		var key: String = str(sp[0])
		if not mesh_map.has(key):
			continue
		var pos: Vector3 = sp[1]
		var yaw_rad := deg_to_rad(float(sp[2]))
		var sc: float = float(sp[3])
		var bas := Basis(Vector3.UP, yaw_rad).scaled_local(Vector3(sc, sc, sc))
		var local_xf: Transform3D = mesh_map[key]["xf"]
		(xfs_by_key[key] as Array).append(Transform3D(bas, pos) * local_xf)

		var aabb: AABB = aabb_map[key]
		var bsz := aabb.size * sc
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = bsz
		cs.shape = bx
		cs.transform = Transform3D(Basis(Vector3.UP, yaw_rad), pos + Vector3(0.0, bsz.y * 0.5, 0.0))
		col_body.add_child(cs)

		var oi := OccluderInstance3D.new()
		oi.name = "KB3D_Occ_%02d" % i
		var bo := BoxOccluder3D.new()
		bo.size = Vector3(bsz.x * 0.62, minf(bsz.y * 0.72, 42.0), bsz.z * 0.62)
		oi.occluder = bo
		oi.transform = Transform3D(Basis(Vector3.UP, yaw_rad), pos + Vector3(0.0, bo.size.y * 0.5, 0.0))
		root.add_child(oi)

	for key in mesh_map.keys():
		var arr: Array = xfs_by_key[key]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_map[key]["mesh"]
		mm.instance_count = arr.size()
		for bi in arr.size():
			mm.set_instance_transform(bi, arr[bi])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "KB3D_%s_MM" % key
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(mmi)

	_try_build_kb3d_street_props(root)
	return true


func _try_build_kb3d_street_props(parent_root: Node3D) -> void:
	var has_props := ResourceLoader.exists(GLB_KB3D_PROPS) or FileAccess.file_exists(GLB_KB3D_PROPS) or FileAccess.file_exists(ProjectSettings.globalize_path(GLB_KB3D_PROPS))
	if not has_props:
		return
	var pscene := GlbLoaderUtil.load_glb_scene(GLB_KB3D_PROPS, false)
	if pscene == null:
		return
	var pmap: Dictionary = {}
	for pmi in GlbLoaderUtil.find_all_meshes(pscene):
		if pmi.mesh != null:
			pmap[pmi.name] = {"mesh": pmi.mesh, "xf": pmi.transform}
	pscene.queue_free()
	if pmap.is_empty():
		return

	var xfs_by_key: Dictionary = {}
	for k in pmap.keys():
		xfs_by_key[k] = []
	var prop_z_slots := [-74.0, -96.0, -132.0, -158.0, -206.0, -238.0, -296.0, -328.0, -384.0]
	var prop_names := ["KB3D_PropSM_A", "KB3D_PropSM_B", "KB3D_PropSM_C"]
	for zi in prop_z_slots.size():
		var pz: float = prop_z_slots[zi]
		for side_sign: float in [-1.0, 1.0]:
			var pname: String = prop_names[(zi + (0 if side_sign < 0.0 else 1)) % prop_names.size()]
			if not pmap.has(pname):
				continue
			var px: float = side_sign * 63.8
			var yaw_rad := deg_to_rad(90.0 if side_sign < 0.0 else -90.0)
			var local_xf: Transform3D = pmap[pname]["xf"]
			(xfs_by_key[pname] as Array).append(Transform3D(Basis(Vector3.UP, yaw_rad), Vector3(px, 0.0, pz)) * local_xf)

	for key in pmap.keys():
		var arr: Array = xfs_by_key[key]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pmap[key]["mesh"]
		mm.instance_count = arr.size()
		for bi in arr.size():
			mm.set_instance_transform(bi, arr[bi])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "KB3D_Street_%s_MM" % key
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		parent_root.add_child(mmi)


func _build_neo_skyscrapers_horizon_ring() -> void:
	## 2km Towering Neo-Tokyo Skyscraper Horizon Ring instanced via GPU MultiMesh from `neo_city_skyscrapers.glb`!
	## 90+ towering 75m–320m East Asian night skyscrapers at ~4–8 draw calls total!
	if not ResourceLoader.exists(GLB_SKYSCRAPERS) and not FileAccess.file_exists(GLB_SKYSCRAPERS) and not FileAccess.file_exists(ProjectSettings.globalize_path(GLB_SKYSCRAPERS)):
		return
	var sky_root := Node3D.new(); sky_root.name = "NeoCity_SkyscraperRing"; add_child(sky_root)
	var src := GlbLoaderUtil.load_glb_scene(GLB_SKYSCRAPERS, false)
	if src == null:
		return

	var tower_meshes: Array[Mesh] = []
	var tower_sizes: Array[Vector3] = []
	for mi in GlbLoaderUtil.find_all_meshes(src):
		if mi.mesh != null:
			var aabb := mi.mesh.get_aabb()
			# Keep clean individual skyscrapers (skip any wide multi-tower flare cluster > 150m!)
			if aabb.size.x < 150.0 and aabb.size.z < 150.0 and aabb.size.y > 45.0:
				tower_meshes.append(mi.mesh)
				tower_sizes.append(aabb.size)
	src.queue_free()
	if tower_meshes.is_empty():
		return

	var per_mesh_xfs: Array = []
	for _i in tower_meshes.size():
		per_mesh_xfs.append([])

	var rng := RandomNumberGenerator.new()
	rng.seed = 209901
	var occ_verts := PackedVector3Array()
	var occ_indices := PackedInt32Array()

	# Filter mid-short tower indices (<=195m) so Ring 1 matches ~1.0x CyberCore scale (~115m) with crisp proportions!
	var inner_tower_ids: Array[int] = []
	for ti in tower_sizes.size():
		if (tower_sizes[ti] as Vector3).y <= 195.0:
			inner_tower_ids.append(ti)
	if inner_tower_ids.is_empty():
		for ti in tower_sizes.size():
			inner_tower_ids.append(ti)

	# Batched cyan/amber/slate neon podium bases so ZERO outer tower sits naked or shows lone green base underglow!
	var pod_slate_xfs: Array[Transform3D] = []
	var pod_plinth_xfs: Array[Transform3D] = []
	var pod_cyan_xfs: Array[Transform3D] = []
	var pod_amb_xfs: Array[Transform3D] = []
	var add_tower_podium := func(px: float, pz: float, yaw: float, foot_w: float, foot_d: float, pod_h: float, use_amber_top: bool) -> void:
		var pw: float = foot_w * 1.14 + 5.0
		var pd: float = foot_d * 1.14 + 5.0
		var tw: float = pw + 7.0
		var td: float = pd + 7.0
		var r_bas := Basis(Vector3.UP, yaw)
		pod_plinth_xfs.append(Transform3D(r_bas.scaled_local(Vector3(tw, 2.8, td)), Vector3(px, 1.4, pz)))
		pod_slate_xfs.append(Transform3D(r_bas.scaled_local(Vector3(pw, pod_h, pd)), Vector3(px, pod_h * 0.5, pz)))
		var top_arr := pod_amb_xfs if use_amber_top else pod_cyan_xfs
		var bot_arr := pod_cyan_xfs if use_amber_top else pod_amb_xfs
		top_arr.append(Transform3D(r_bas.scaled_local(Vector3(pw + 0.9, 0.72, pd + 0.9)), Vector3(px, pod_h - 0.85, pz)))
		bot_arr.append(Transform3D(r_bas.scaled_local(Vector3(tw + 0.7, 0.45, td + 0.7)), Vector3(px, 2.55, pz)))

	# Clear >=150m avenue-edge check relative to all expressways & CyberCore/HQ bounds
	var clears_outer_avenues := func(px: float, pz: float, half_r: float) -> bool:
		var margin: float = 75.0 + half_r
		if absf(px) < margin and (pz < -540.0 or pz > 40.0):
			return false
		if absf(pz + 720.0) < margin or absf(pz + 1100.0) < margin or absf(pz + 1420.0) < margin:
			return false
		if absf(absf(px) - 920.0) < margin or absf(absf(px) - 1260.0) < margin:
			return false
		return true

	# Ring 1: Inner Skyline Corridor framing Neo-Avenue & South/North horizon (R ~ 335..445m, 0.78x..1.18x of 115m core!)
	for ai in range(38):
		var ang := (float(ai) / 38.0) * TAU + rng.randf_range(-0.04, 0.04)
		var rad := rng.randf_range(335.0, 445.0)
		var px := cos(ang) * rad
		var pz := -180.0 + sin(ang) * rad
		# Keep HQ front approach, North Grand Avenue & the 4 CyberCore downtown blocks 100% free of grazing/overlap!
		if absf(px) < 98.0 and pz > -565.0 and pz < 105.0:
			continue
		if absf(px) > 55.0 and absf(px) < 358.0 and pz < -48.0 and pz > -590.0:
			continue
		var midx: int = inner_tower_ids[rng.randi() % inner_tower_ids.size()]
		var tsz: Vector3 = tower_sizes[midx]
		var target_h := rng.randf_range(88.0, 136.0)
		var sy := clampf(target_h / maxf(tsz.y, 1.0), 0.55, 1.25)
		var sxz := rng.randf_range(0.82, 1.10)
		var yaw := float(rng.randi() % 4) * (PI * 0.5)
		var bas := Basis(Vector3.UP, yaw).scaled_local(Vector3(sxz, sy, sxz))
		var foot_w: float = tsz.x * sxz
		var foot_d: float = tsz.z * sxz
		var pod_r: float = maxf(foot_w, foot_d) * 0.57 + 6.0
		if not clears_outer_avenues.call(px, pz, pod_r):
			continue
		(per_mesh_xfs[midx] as Array).append(Transform3D(bas, Vector3(px, 0.0, pz)))
		add_tower_podium.call(px, pz, yaw, foot_w, foot_d, rng.randf_range(8.5, 11.5), (ai % 3 == 0))
		_placed_tower_xzr.append(Vector3(px, pz, pod_r))
		var ow := foot_w * 0.58
		var oh := tsz.y * sy * 0.62
		var od := foot_d * 0.58
		if ow > 14.0 and oh > 40.0 and od > 14.0:
			_append_occ_box(occ_verts, occ_indices, Vector3(px, oh * 0.5, pz), Vector3(ow, oh, od), yaw)

	# Ring 2: Mid-Outer Skyline Transition (R ~ 500..940m, smooth 0.97x..1.41x gradient vs 115m core, >=150m avenue lanes!)
	for bi in range(86):
		var ang := (float(bi) / 86.0) * TAU + rng.randf_range(-0.025, 0.025)
		var rad := rng.randf_range(500.0, 940.0)
		var px := cos(ang) * rad
		var pz := -200.0 + sin(ang) * rad
		if absf(px) > 1365.0 or pz < -1340.0 or pz > 835.0:
			continue
		if absf(px) < 335.0 and pz > -565.0 and pz < 95.0:
			continue
		var midx := rng.randi() % tower_meshes.size()
		var tsz: Vector3 = tower_sizes[midx]
		var target_h := rng.randf_range(112.0, 162.0)
		var sy := clampf(target_h / maxf(tsz.y, 1.0), 0.50, 1.38)
		var sxz := rng.randf_range(0.84, 1.15)
		var yaw := float(rng.randi() % 4) * (PI * 0.5)
		var foot_w: float = tsz.x * sxz
		var foot_d: float = tsz.z * sxz
		var pod_r: float = maxf(foot_w, foot_d) * 0.57 + 6.0
		if not clears_outer_avenues.call(px, pz, pod_r):
			continue
		var too_close := false
		for tp in _placed_tower_xzr:
			if Vector2(px - tp.x, pz - tp.y).length() < (tp.z + pod_r) * 0.82:
				too_close = true
				break
		if too_close:
			continue
		var bas := Basis(Vector3.UP, yaw).scaled_local(Vector3(sxz, sy, sxz))
		(per_mesh_xfs[midx] as Array).append(Transform3D(bas, Vector3(px, 0.0, pz)))
		add_tower_podium.call(px, pz, yaw, foot_w, foot_d, rng.randf_range(10.0, 13.5), (bi % 2 == 0))
		_placed_tower_xzr.append(Vector3(px, pz, pod_r))

	# Ring 3: Cohesive Outer Skyline Ring (R ~ 1120..1400m, smooth 1.20x..1.63x gradient, NO 3-5x lonely slabs!)
	for ci in range(64):
		var ang := (float(ci) / 64.0) * TAU + rng.randf_range(-0.022, 0.022)
		var rad := rng.randf_range(1120.0, 1400.0)
		var px := cos(ang) * rad
		var pz := -240.0 + sin(ang) * rad
		if absf(px) > 1385.0 or pz < -1345.0 or pz > 835.0:
			continue
		var midx := rng.randi() % tower_meshes.size()
		var tsz: Vector3 = tower_sizes[midx]
		var target_h := rng.randf_range(138.0, 188.0)
		var sy := clampf(target_h / maxf(tsz.y, 1.0), 0.56, 1.42)
		var sxz := rng.randf_range(0.88, 1.22)
		var yaw := float(rng.randi() % 4) * (PI * 0.5)
		var foot_w: float = tsz.x * sxz
		var foot_d: float = tsz.z * sxz
		var pod_r: float = maxf(foot_w, foot_d) * 0.57 + 6.0
		if not clears_outer_avenues.call(px, pz, pod_r):
			continue
		var too_close := false
		for tp in _placed_tower_xzr:
			if Vector2(px - tp.x, pz - tp.y).length() < (tp.z + pod_r) * 0.78:
				too_close = true
				break
		if too_close:
			continue
		var bas := Basis(Vector3.UP, yaw).scaled_local(Vector3(sxz, sy, sxz))
		(per_mesh_xfs[midx] as Array).append(Transform3D(bas, Vector3(px, 0.0, pz)))
		add_tower_podium.call(px, pz, yaw, foot_w, foot_d, rng.randf_range(11.5, 15.5), (ci % 2 == 1))
		_placed_tower_xzr.append(Vector3(px, pz, pod_r))

	# Ground ALL outer skyscrapers with matching slate/cyan/amber neon podiums (eliminates naked lone green underglow!)
	var pod_slate_mat  := _mk_std(Color(0.055, 0.068, 0.105), 0.42, 0.36)
	var pod_plinth_mat := _mk_std(Color(0.085, 0.102, 0.148), 0.28, 0.52)
	var pod_cyan_mat   := _mk_std(Color(0.10, 0.88, 1.00), 0.10, 0.22, Color(0.10, 0.88, 1.00), 1.65)
	var pod_amb_mat    := _mk_std(Color(1.00, 0.72, 0.22), 0.10, 0.22, Color(1.00, 0.72, 0.22), 1.50)
	_add_box_multimesh(sky_root, pod_plinth_mat, pod_plinth_xfs, 0.0)
	_add_box_multimesh(sky_root, pod_slate_mat,  pod_slate_xfs,  0.0)
	_add_box_multimesh(sky_root, pod_cyan_mat,   pod_cyan_xfs,   0.0)
	_add_box_multimesh(sky_root, pod_amb_mat,    pod_amb_xfs,    0.0)

	# Wave 9 Zero-Visual-Loss Quadrant-Merged SkyscraperRing:
	# All 19 tower prototypes share ONLY 2 unique materials! Merging by 4 spatial quadrants (`NW/NE/SW/SE`)
	# drops 19 unchunked 360-deg MultiMeshes -> 4 frustum+Embree-cullable static chunks (2-4 draws visible, -60% sky tris)!
	var quad_names := ["NW", "NE", "SW", "SE"]
	var quad_items: Array = [[], [], [], []]
	for mi in tower_meshes.size():
		var arr: Array = per_mesh_xfs[mi]
		var tm: Mesh = tower_meshes[mi]
		for k in arr.size():
			var xf: Transform3D = arr[k]
			var qidx := (0 if xf.origin.x < 0.0 else 1) + (0 if xf.origin.z < -190.0 else 2)
			(quad_items[qidx] as Array).append({"mesh": tm, "xf": xf})
	for qi in 4:
		var qarr: Array = quad_items[qi]
		if qarr.is_empty():
			continue
		var qm := MeshInstance3D.new()
		qm.name = "NeoSkyline_Quad_%s" % quad_names[qi]
		qm.mesh = GlbLoaderUtil.merge_placed_meshes_by_material(qarr)
		qm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		qm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sky_root.add_child(qm)
	if not occ_verts.is_empty():
		var occ_res := ArrayOccluder3D.new()
		occ_res.set_arrays(occ_verts, occ_indices)
		var occ_inst := OccluderInstance3D.new()
		occ_inst.name = "NeoSkyline_Ring1_Occluder"
		occ_inst.occluder = occ_res
		sky_root.add_child(occ_inst)


func _append_occ_box(verts: PackedVector3Array, indices: PackedInt32Array, center: Vector3, sz: Vector3, rot_y: float) -> void:
	var base := verts.size()
	var hx := sz.x * 0.5; var hy := sz.y * 0.5; var hz := sz.z * 0.5
	var bas := Basis(Vector3.UP, rot_y)
	verts.append(center + bas * Vector3(-hx, -hy, -hz))
	verts.append(center + bas * Vector3( hx, -hy, -hz))
	verts.append(center + bas * Vector3( hx,  hy, -hz))
	verts.append(center + bas * Vector3(-hx,  hy, -hz))
	verts.append(center + bas * Vector3(-hx, -hy,  hz))
	verts.append(center + bas * Vector3( hx, -hy,  hz))
	verts.append(center + bas * Vector3( hx,  hy,  hz))
	verts.append(center + bas * Vector3(-hx,  hy,  hz))
	for t: int in [0, 2, 1, 0, 3, 2, 4, 5, 6, 4, 6, 7, 0, 4, 7, 0, 7, 3, 1, 2, 6, 1, 6, 5, 3, 7, 6, 3, 6, 2, 0, 1, 5, 0, 5, 4]:
		indices.append(base + t)


func _build_mid_ring_cyber_clusters() -> void:
	## Mid-ring (R=460..1080m) mid-rise cyberpunk podiums & glowing stepped tower clusters in 5 MultiMeshes.
	## Keeps >=150m wall-to-wall clear avenues around X=0, Z=-720/-1100/-1420, X=±920/±1260 so robots & 5 vehicles roam freely!
	var mr := Node3D.new(); mr.name = "NeoCity_MidRing_CyberClusters"; add_child(mr)
	var mat_slate := _mk_std(Color(0.055, 0.068, 0.105), 0.38, 0.36)
	var mat_glass := _mk_std(Color(0.075, 0.105, 0.165), 0.62, 0.24, Color(0.05, 0.16, 0.28), 0.38)
	var mat_cyan  := _mk_std(Color(0.10, 0.88, 1.00), 0.10, 0.22, Color(0.10, 0.88, 1.00), 1.80)
	var mat_mag   := _mk_std(Color(1.00, 0.20, 0.62), 0.10, 0.22, Color(1.00, 0.20, 0.62), 1.65)
	var mat_amb   := _mk_std(Color(1.00, 0.72, 0.22), 0.10, 0.22, Color(1.00, 0.72, 0.22), 1.55)

	var slate_xfs: Array[Transform3D] = []
	var glass_xfs: Array[Transform3D] = []
	var cyan_xfs: Array[Transform3D]  = []
	var mag_xfs: Array[Transform3D]   = []
	var amb_xfs: Array[Transform3D]   = []

	var trim_palettes := [cyan_xfs, mag_xfs, amb_xfs]
	var rng := RandomNumberGenerator.new()
	rng.seed = 209944

	# Urban-block grid aligned cleanly to keep wide >=162m wall-to-wall clear avenues (max podium half-extent <=34m!)
	var gx_list: Array[float] = [-1090.0, -765.0, -645.0, -525.0, -405.0, -285.0, -165.0, 165.0, 285.0, 405.0, 525.0, 645.0, 765.0, 1090.0]
	var gz_list: Array[float] = [-1280.0, -934.0, -830.0, -578.0, -454.0, -330.0, -206.0, -82.0, 48.0, 178.0, 308.0, 438.0, 568.0, 698.0, 818.0]

	for gx_base: float in gx_list:
		for gz_base: float in gz_list:
			var px: float = gx_base + rng.randf_range(-8.0, 8.0)
			var pz: float = gz_base + rng.randf_range(-8.0, 8.0)
			var rad: float = Vector2(px, pz + 220.0).length()
			if rad < 460.0 or rad > 1080.0:
				continue
			if absf(px) > 1385.0 or pz < -1385.0 or pz > 855.0:
				continue
			# Protect inner CyberCore & HQ plaza approach
			if absf(px) < 330.0 and pz > -565.0 and pz < 130.0:
				continue
			# Enforce >=150m wall-to-wall clear avenues (center clearance >= 75 + 34 + 6 = 115m!)
			if absf(px) < 115.0 or absf(absf(px) - 920.0) < 115.0 or absf(absf(px) - 1260.0) < 115.0:
				continue
			if absf(pz + 720.0) < 110.0 or absf(pz + 1100.0) < 110.0 or absf(pz + 1420.0) < 110.0:
				continue
			# Avoid intersecting existing Ring 1/2/3 skyscrapers
			var hit_tower := false
			for tp in _placed_tower_xzr:
				if Vector2(px - tp.x, pz - tp.y).length() < tp.z + 32.0:
					hit_tower = true
					break
			if hit_tower:
				continue

			var r_t: float = clampf((rad - 460.0) / 620.0, 0.0, 1.0)
			var yaw: float = float(rng.randi() % 4) * (PI * 0.5)
			var r_bas := Basis(Vector3.UP, yaw)
			var pw: float = rng.randf_range(48.0, 66.0)
			var pd: float = rng.randf_range(48.0, 66.0)
			var ph: float = rng.randf_range(9.5, 16.0)
			var center := Vector3(px, 0.0, pz)

			# Broad dark-slate podium + glowing perimeter roofline trim band
			slate_xfs.append(Transform3D(r_bas.scaled_local(Vector3(pw, ph, pd)), center + Vector3(0.0, ph * 0.5, 0.0)))
			var pod_trim_arr: Array = trim_palettes[rng.randi() % 3]
			pod_trim_arr.append(Transform3D(r_bas.scaled_local(Vector3(pw + 0.85, 0.72, pd + 0.85)), center + Vector3(0.0, ph - 1.0, 0.0)))
			if ph > 12.5:
				var mid_trim_arr: Array = trim_palettes[rng.randi() % 3]
				mid_trim_arr.append(Transform3D(r_bas.scaled_local(Vector3(pw + 0.75, 0.45, pd + 0.75)), center + Vector3(0.0, ph * 0.48, 0.0)))

			# 2 to 3 stepped mid-rise glowing towers seated cleanly atop the podium (natural height gradient!)
			var t_count: int = 3 if rng.randf() < 0.48 else 2
			var offsets: Array[Vector3] = [
				Vector3(-pw * 0.22, 0.0, -pd * 0.18),
				Vector3( pw * 0.22, 0.0,  pd * 0.18),
				Vector3( pw * 0.20, 0.0, -pd * 0.22),
			]
			for ti in t_count:
				var is_main: bool = (ti == 0)
				var tw: float = rng.randf_range(17.0, 27.0) if is_main else rng.randf_range(12.5, 20.5)
				var td: float = rng.randf_range(17.0, 27.0) if is_main else rng.randf_range(12.5, 20.5)
				var h_min: float = lerpf(28.0, 44.0, r_t) if is_main else lerpf(16.0, 28.0, r_t)
				var h_max: float = lerpf(58.0, 82.0, r_t) if is_main else lerpf(36.0, 56.0, r_t)
				var th: float = rng.randf_range(h_min, h_max)
				var t_local: Vector3 = offsets[ti] + Vector3(rng.randf_range(-2.0, 2.0), 0.0, rng.randf_range(-2.0, 2.0))
				var t_pos: Vector3 = center + r_bas * t_local
				var t_y0: float = ph - 0.6
				var body_arr: Array = glass_xfs if (is_main or (ti == 2 and rng.randf() < 0.5)) else slate_xfs
				body_arr.append(Transform3D(r_bas.scaled_local(Vector3(tw, th, td)), t_pos + Vector3(0.0, t_y0 + th * 0.5, 0.0)))

				# Horizontal glowing neon window trim bands + crown frame
				var band_arr: Array = trim_palettes[rng.randi() % 3]
				var crown_arr: Array = trim_palettes[(rng.randi() + 1) % 3] if is_main else band_arr
				var n_bands: int = clampi(int(th / 14.0), 2, 5)
				for bi in range(n_bands):
					var by: float = t_y0 + (float(bi + 1) / float(n_bands + 1)) * th
					band_arr.append(Transform3D(r_bas.scaled_local(Vector3(tw + 0.65, 0.56, td + 0.65)), t_pos + Vector3(0.0, by, 0.0)))
				crown_arr.append(Transform3D(r_bas.scaled_local(Vector3(tw + 0.78, 0.68, td + 0.78)), t_pos + Vector3(0.0, t_y0 + th - 0.85, 0.0)))

				# Subtle mechanical rooftop setback cap on main tower
				if is_main:
					var cap_h: float = rng.randf_range(4.0, 7.5)
					slate_xfs.append(Transform3D(r_bas.scaled_local(Vector3(tw * 0.58, cap_h, td * 0.58)), t_pos + Vector3(0.0, t_y0 + th + cap_h * 0.5 - 0.2, 0.0)))

	_add_box_multimesh(mr, mat_slate, slate_xfs, 0.0)
	_add_box_multimesh(mr, mat_glass, glass_xfs, 0.0)
	_add_box_multimesh(mr, mat_cyan,  cyan_xfs,  0.0)
	_add_box_multimesh(mr, mat_mag,   mag_xfs,   0.0)
	_add_box_multimesh(mr, mat_amb,   amb_xfs,   0.0)


func _build_horizon_skyline_wall() -> void:
	## Continuous 360-degree soft silhouette skyline wall (R=1650..2150m, cast_shadow=false) eliminating abrupt horizon edges!
	var hw := Node3D.new(); hw.name = "NeoCity_HorizonSkylineWall"; add_child(hw)
	var mat_sil_near := _mk_std(Color(0.038, 0.044, 0.082), 0.18, 0.82, Color(0.048, 0.042, 0.098), 0.30)
	var mat_sil_far  := _mk_std(Color(0.032, 0.030, 0.068), 0.12, 0.88, Color(0.044, 0.032, 0.088), 0.26)
	var mat_hz_cyan  := _mk_std(Color(0.12, 0.72, 0.90), 0.10, 0.35, Color(0.12, 0.72, 0.90), 0.72)
	var mat_hz_mag   := _mk_std(Color(0.84, 0.24, 0.60), 0.10, 0.35, Color(0.84, 0.24, 0.60), 0.62)
	var mat_hz_amb   := _mk_std(Color(0.90, 0.62, 0.26), 0.10, 0.35, Color(0.90, 0.62, 0.26), 0.60)

	var near_xfs: Array[Transform3D] = []
	var far_xfs: Array[Transform3D]  = []
	var cyan_xfs: Array[Transform3D] = []
	var mag_xfs: Array[Transform3D]  = []
	var amb_xfs: Array[Transform3D]  = []
	var glow_lists := [cyan_xfs, mag_xfs, amb_xfs]
	var hz_center := Vector3(0.0, 0.0, -240.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 209988

	# Inner terraced glow-rim urban blocks (R=1650..1760m)
	for i in range(72):
		var ang: float = (float(i) / 72.0) * TAU + rng.randf_range(-0.02, 0.02)
		var rad: float = rng.randf_range(1650.0, 1760.0)
		var w: float = rng.randf_range(95.0, 145.0)
		var d: float = rng.randf_range(44.0, 68.0)
		var h: float = rng.randf_range(38.0, 92.0)
		var yaw: float = atan2(cos(ang), sin(ang))
		var r_bas := Basis(Vector3.UP, yaw)
		var pos := hz_center + Vector3(cos(ang) * rad, h * 0.5 - 1.0, sin(ang) * rad)
		near_xfs.append(Transform3D(r_bas.scaled_local(Vector3(w, h, d)), pos))
		if rng.randf() < 0.72:
			var g_arr: Array = glow_lists[rng.randi() % 3]
			g_arr.append(Transform3D(r_bas.scaled_local(Vector3(w * 0.88, 1.8, d + 1.4)), Vector3(pos.x, h * rng.randf_range(0.45, 0.86), pos.z)))

	# Middle continuous overlapping skyline curtain (R=1780..1920m, ZERO 360-deg gaps!)
	for j in range(108):
		var ang: float = (float(j) / 108.0) * TAU + rng.randf_range(-0.012, 0.012)
		var rad: float = rng.randf_range(1780.0, 1920.0)
		var w: float = rng.randf_range(120.0, 172.0)
		var d: float = rng.randf_range(50.0, 76.0)
		var h: float = rng.randf_range(58.0, 148.0)
		var yaw: float = atan2(cos(ang), sin(ang))
		var r_bas := Basis(Vector3.UP, yaw)
		var pos := hz_center + Vector3(cos(ang) * rad, h * 0.5 - 1.0, sin(ang) * rad)
		near_xfs.append(Transform3D(r_bas.scaled_local(Vector3(w, h, d)), pos))
		if rng.randf() < 0.65:
			var g_arr: Array = glow_lists[rng.randi() % 3]
			g_arr.append(Transform3D(r_bas.scaled_local(Vector3(w * 0.82, 2.2, d + 1.6)), Vector3(pos.x, h * rng.randf_range(0.55, 0.90), pos.z)))

	# Outer distant megastructure silhouettes dissolving into dusk fog (R=1960..2150m)
	for k in range(96):
		var ang: float = (float(k) / 96.0) * TAU + rng.randf_range(-0.018, 0.018)
		var rad: float = rng.randf_range(1960.0, 2150.0)
		var w: float = rng.randf_range(76.0, 134.0)
		var d: float = rng.randf_range(46.0, 72.0)
		var h: float = rng.randf_range(108.0, 212.0)
		var yaw: float = atan2(cos(ang), sin(ang))
		var r_bas := Basis(Vector3.UP, yaw)
		var pos := hz_center + Vector3(cos(ang) * rad, h * 0.5 - 1.0, sin(ang) * rad)
		far_xfs.append(Transform3D(r_bas.scaled_local(Vector3(w, h, d)), pos))

	_add_box_multimesh(hw, mat_sil_near, near_xfs, 0.0)
	_add_box_multimesh(hw, mat_sil_far,  far_xfs,  0.0)
	_add_box_multimesh(hw, mat_hz_cyan,  cyan_xfs, 0.0)
	_add_box_multimesh(hw, mat_hz_mag,   mag_xfs,  0.0)
	_add_box_multimesh(hw, mat_hz_amb,   amb_xfs,  0.0)


func _build_flying_hover_traffic() -> void:
	## 64 Sleek Horizontal Cyberpunk Sky-Highway Light Ribbons distributed cleanly across decoupled aerial lanes & tiers!
	var bm := BoxMesh.new(); bm.size = Vector3(0.18, 0.14, 6.8)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	bm.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	mm.instance_count = 64

	var rng := RandomNumberGenerator.new()
	rng.seed = 209977
	var tiers := [32.0, 56.0, 82.0]
	var lane_x_pos := [20.0, 32.0, 44.0]
	var lane_z_cross := [-96.0, -218.0, -346.0, -468.0]
	_hover_axis_z.resize(64); _hover_dir.resize(64); _hover_alt.resize(64)
	_hover_lane.resize(64); _hover_pos.resize(64); _hover_spd.resize(64)
	for i in 64:
		var axis_z := (i % 4 != 0)
		var dir := 1.0 if (i % 2 == 0) else -1.0
		var alt: float = float(tiers[(i / 3) % tiers.size()]) + (0.0 if dir > 0.0 else 4.0) + rng.randf_range(-2.2, 2.2)
		var lane := (float(lane_x_pos[i % lane_x_pos.size()]) * dir + rng.randf_range(-3.2, 3.2)) if axis_z else (float(lane_z_cross[(i / 4) % lane_z_cross.size()]) + rng.randf_range(-6.0, 6.0))
		var base_slot := -520.0 + (float(i) / 64.0) * 560.0 if axis_z else -380.0 + (float(i) / 64.0) * 760.0
		var pos_a := base_slot + rng.randf_range(-14.0, 14.0)
		var spd := rng.randf_range(42.0, 72.0)
		var col := Color(0.22, 1.95, 2.30) if dir > 0.0 else Color(2.30, 0.28, 1.18)
		if i % 9 == 0:
			col = Color(2.15, 1.42, 0.26)
		mm.set_instance_color(i, col)
		_hover_axis_z[i] = 1 if axis_z else 0
		_hover_dir[i] = dir; _hover_alt[i] = alt; _hover_lane[i] = lane; _hover_pos[i] = pos_a; _hover_spd[i] = spd

	_hover_mmi = MultiMeshInstance3D.new()
	_hover_mmi.name = "NeoCity_FlyingHoverTraffic"
	_hover_mmi.multimesh = mm
	_hover_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hover_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_hover_mmi)
	_update_hover_traffic(0.016)


func _build_sky_searchlights_and_holo_gates() -> void:
	## 6 Sweeping Cyberpunk Cyan/Magenta Sky-Searchlight Beams + Angled Framed Hologram Billboards (shared meshes/materials!)
	var fx := Node3D.new(); fx.name = "NeoCity_SkyBeams_And_Holos"; add_child(fx)
	var shared_cone := CylinderMesh.new()
	shared_cone.top_radius = 13.5; shared_cone.bottom_radius = 1.6; shared_cone.height = 210.0; shared_cone.radial_segments = 12
	var sm_beam_cyan := ShaderMaterial.new(); sm_beam_cyan.shader = SH_BEAM
	sm_beam_cyan.set_shader_parameter("beam_color", Color(0.12, 0.92, 1.0)); sm_beam_cyan.set_shader_parameter("intensity", 0.27)
	var sm_beam_mag := ShaderMaterial.new(); sm_beam_mag.shader = SH_BEAM
	sm_beam_mag.set_shader_parameter("beam_color", Color(1.00, 0.16, 0.62)); sm_beam_mag.set_shader_parameter("intensity", 0.27)

	var beam_specs := [
		[Vector3(-72.0, 42.0, -90.0),  true,  0.0],
		[Vector3(+72.0, 42.0, -90.0),  false, 1.4],
		[Vector3(-82.0, 56.0, -245.0), false, 2.5],
		[Vector3(+82.0, 56.0, -245.0), true,  3.7],
		[Vector3(-90.0, 62.0, -415.0), true,  0.8],
		[Vector3(+90.0, 62.0, -415.0), false, 4.6],
	]
	for bsp in beam_specs:
		var piv := Node3D.new()
		piv.position = bsp[0]
		var mi := MeshInstance3D.new()
		mi.mesh = shared_cone
		mi.position = Vector3(0.0, 105.0, 0.0)
		mi.material_override = sm_beam_cyan if bool(bsp[1]) else sm_beam_mag
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		piv.add_child(mi)
		fx.add_child(piv)
		_searchlights.append(piv)
		_sl_phases.append(float(bsp[2]))

	# Angled Framed Cyber Hologram Billboards sharing 1 BoxMesh + 2 backing mats + 2 merged frame ArrayMeshes!
	var col_cyan := Color(0.10, 0.94, 1.0)
	var col_mag  := Color(1.00, 0.16, 0.62)
	var mat_frame := _mk_std(Color(0.08, 0.10, 0.15), 0.75, 0.28)
	var shared_qbox := BoxMesh.new(); shared_qbox.size = Vector3(24.0, 12.0, 0.18)
	var hp_mat_cyan := _mk_std(Color(0.025, 0.055, 0.105), 0.15, 0.22, col_cyan, 0.36, 0.74)
	var hp_mat_mag  := _mk_std(Color(0.025, 0.055, 0.105), 0.15, 0.22, col_mag,  0.36, 0.74)
	var b_hrail := BoxMesh.new(); b_hrail.size = Vector3(24.6, 0.38, 0.36)
	var b_hside := BoxMesh.new(); b_hside.size = Vector3(0.42, 12.6, 0.34)
	var mat_edge_cyan := _mk_std(col_cyan, 0.1, 0.2, col_cyan, 2.2)
	var mat_edge_mag  := _mk_std(col_mag,  0.1, 0.2, col_mag,  2.2)
	var frame_mesh_cyan := GlbLoaderUtil.merge_primitives_by_material([
		{"mesh": b_hrail, "mat": mat_edge_cyan, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, +6.15, 0.0))},
		{"mesh": b_hrail, "mat": mat_edge_cyan, "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, -6.15, 0.0))},
		{"mesh": b_hside, "mat": mat_frame,     "xf": Transform3D(Basis.IDENTITY, Vector3(-12.2, 0.0, 0.0))},
		{"mesh": b_hside, "mat": mat_frame,     "xf": Transform3D(Basis.IDENTITY, Vector3(+12.2, 0.0, 0.0))},
	])
	var frame_mesh_mag := GlbLoaderUtil.merge_primitives_by_material([
		{"mesh": b_hrail, "mat": mat_edge_mag,  "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, +6.15, 0.0))},
		{"mesh": b_hrail, "mat": mat_edge_mag,  "xf": Transform3D(Basis.IDENTITY, Vector3(0.0, -6.15, 0.0))},
		{"mesh": b_hside, "mat": mat_frame,     "xf": Transform3D(Basis.IDENTITY, Vector3(-12.2, 0.0, 0.0))},
		{"mesh": b_hside, "mat": mat_frame,     "xf": Transform3D(Basis.IDENTITY, Vector3(+12.2, 0.0, 0.0))},
	])
	var holo_specs := [
		[Vector3(-50.0, 34.0, -118.0), Vector3(0.0,  50.0, 0.0), "NEO CITY\n2099",      true],
		[Vector3(+50.0, 34.0, -118.0), Vector3(0.0, -50.0, 0.0), "電脳都市\nS.P.D.",     false],
		[Vector3(-50.0, 38.0, -236.0), Vector3(0.0,  50.0, 0.0), "CYBER\nSECTOR 09",    false],
		[Vector3(+50.0, 38.0, -236.0), Vector3(0.0, -50.0, 0.0), "MEGALO\nNET 2099",    true],
	]
	for hs in holo_specs:
		var is_c: bool = bool(hs[3])
		var hc := col_cyan if is_c else col_mag
		var hp := MeshInstance3D.new()
		hp.mesh = shared_qbox
		hp.position = hs[0]
		hp.rotation_degrees = hs[1]
		hp.material_override = hp_mat_cyan if is_c else hp_mat_mag
		hp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		fx.add_child(hp)
		_holo_panels.append(hp)
		_holo_base_y.append((hs[0] as Vector3).y)
		var fmi := MeshInstance3D.new()
		fmi.mesh = frame_mesh_cyan if is_c else frame_mesh_mag
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		hp.add_child(fmi)
		for side_sign: float in [+1.0, -1.0]:
			var lb := Label3D.new()
			lb.text = str(hs[2])
			lb.position = Vector3(0.0, 0.0, side_sign * 0.16)
			if side_sign < 0.0:
				lb.rotation_degrees.y = 180.0
			lb.font = GlbLoaderUtil.get_font(true)
			lb.font_size = 104
			lb.pixel_size = 0.034
			lb.modulate = Color(1.0, 1.0, 1.0, 0.96)
			lb.outline_size = 18
			lb.outline_modulate = hc
			lb.double_sided = false
			hp.add_child(lb)


func _build_avenue_neon_bounce_lights() -> void:
	## 4 Zero-Shadow Wide-Range Cyberpunk Neon Bounce Uplights illuminating 88.5m Robo, 82m Giant Boss & DekaMaster (~0.1ms GPU!)
	var lroot := Node3D.new(); lroot.name = "NeoCity_BounceUplights"; add_child(lroot)
	_bounce_uplights_root = lroot
	var specs := [
		[Vector3(0.0, 32.0, -82.0),  Color(0.28, 0.88, 1.00), 2.2, 145.0],
		[Vector3(0.0, 42.0, -190.0), Color(1.00, 0.34, 0.72), 2.4, 155.0],
		[Vector3(0.0, 48.0, -285.0), Color(0.36, 0.86, 1.00), 3.0, 170.0], # Upper cyan rim illumination for 82m Giant Boss Daijinryuu!
		[Vector3(0.0, 14.0, -276.0), Color(0.92, 0.38, 0.84), 2.2, 105.0], # Lower street-level neon bounce lighting Boss legs cleanly!
	]
	for sp in specs:
		var ol := OmniLight3D.new()
		ol.position = sp[0]
		ol.light_color = sp[1]
		ol.light_energy = float(sp[2])
		ol.omni_range = float(sp[3])
		ol.omni_attenuation = 1.15
		ol.shadow_enabled = false
		lroot.add_child(ol)


func _update_hover_traffic(dt: float) -> void:
	if _hover_mmi == null or _hover_mmi.multimesh == null:
		return
	var mm := _hover_mmi.multimesh
	var n := _hover_pos.size()
	for i in n:
		var p: float = _hover_pos[i] + _hover_dir[i] * _hover_spd[i] * dt
		if _hover_axis_z[i] != 0:
			if p > 90.0: p = -540.0
			elif p < -540.0: p = 90.0
			_hover_pos[i] = p
			var wpos := Vector3(_hover_lane[i], _hover_alt[i], p)
			if _traffic_excl_active and wpos.distance_squared_to(_traffic_excl_center) < _traffic_excl_rad_sq:
				mm.set_instance_transform(i, _HIDE_XF)
			else:
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, wpos))
		else:
			if p > 420.0: p = -420.0
			elif p < -420.0: p = 420.0
			_hover_pos[i] = p
			var wpos_x := Vector3(p, _hover_alt[i], _hover_lane[i])
			if _traffic_excl_active and wpos_x.distance_squared_to(_traffic_excl_center) < _traffic_excl_rad_sq:
				mm.set_instance_transform(i, _HIDE_XF)
			else:
				mm.set_instance_transform(i, Transform3D(_BASIS_ROT90, wpos_x))


func step_animation(delta: float) -> void:
	if not visible or not _city_active:
		return
	_time += delta
	_hover_accum_dt += delta
	if _hover_accum_dt >= 0.025:
		_update_hover_traffic(_hover_accum_dt)
		_hover_accum_dt = 0.0
	for tr_info in _monorail_trains:
		var tr_n: Node3D = tr_info["node"]
		if is_instance_valid(tr_n):
			var nz: float = float(tr_info["z"]) + float(tr_info["dir"]) * float(tr_info["spd"]) * delta
			if nz > -45.0: nz = -595.0
			elif nz < -595.0: nz = -45.0
			tr_info["z"] = nz
			tr_n.position.z = nz
	for si in _searchlights.size():
		var sl := _searchlights[si]
		if is_instance_valid(sl):
			var ph := _sl_phases[si]
			sl.rotation_degrees.z = sin(_time * 0.42 + ph) * 24.0
			sl.rotation_degrees.x = cos(_time * 0.31 + ph) * 16.0
	for hi in _holo_panels.size():
		var hp := _holo_panels[hi]
		if is_instance_valid(hp):
			hp.position.y = _holo_base_y[hi] + sin(_time * 1.4 + float(hi) * 1.1) * 0.55
