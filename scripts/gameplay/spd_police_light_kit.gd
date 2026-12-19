class_name SpdPoliceLightKit
extends RefCounted
## Reusable Tokusatsu S.P.D. Police Lighting & Volumetric Beacon Factory (Godot 4.8 Forward+)
## Zero-allocation shared meshes, zero hard quad/cone edges, strict GTX 1650 shadowless/distance-culled budget!

const SH_STROBE := preload("res://shaders/tokusatsu_police_strobe.gdshader")
const SH_POOL   := preload("res://shaders/light_pool.gdshader")
const SH_RUBY   := preload("res://shaders/ruby_siren_dome.gdshader")

const COL_POLICE_RED   := Color(1.00, 0.08, 0.10, 1.0)
const COL_POLICE_BLUE  := Color(0.10, 0.52, 1.00, 1.0)
const COL_SPD_CYAN     := Color(0.18, 0.90, 1.00, 1.0)
const COL_XENON_WHITE  := Color(0.96, 0.98, 1.00, 1.0)
const COL_FLOOD_GOLD   := Color(1.00, 0.80, 0.42, 1.0)
const COL_AMBER_WARN   := Color(1.00, 0.62, 0.08, 1.0)
const COL_EMERALD_LAS  := Color(0.12, 1.00, 0.52, 1.0)
const COL_TRAFFIC_GRN  := Color(0.12, 1.00, 0.42, 1.0)
const COL_TRAFFIC_YEL  := Color(1.00, 0.84, 0.10, 1.0)
const COL_TRAFFIC_RED  := Color(1.00, 0.10, 0.12, 1.0)
const COL_GOLD_REACTOR := Color(1.00, 0.78, 0.22, 1.0)

static var _cone_mesh: ArrayMesh
static var _dual_cone_mesh: ArrayMesh
static var _flare_mesh: QuadMesh
static var _crossed_flare_mesh: ArrayMesh
static var _pool_mesh: QuadMesh
static var _dome_mesh: SphereMesh
static var _bar_mesh: BoxMesh
static var _cyl_lamp_mesh: CylinderMesh


static func _ensure_meshes() -> void:
	if _cone_mesh != null:
		return
	# Open tapered volumetric cone along -Z (origin r=0.14 -> tip Z=-1.0 r=1.0; UV.y = 0 at origin -> 1 at tip)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS := 12
	const RINGS := 3
	for ri in range(RINGS - 1):
		var v0 := float(ri) / float(RINGS - 1)
		var v1 := float(ri + 1) / float(RINGS - 1)
		var r0 := lerpf(0.14, 1.0, v0)
		var r1 := lerpf(0.14, 1.0, v1)
		var z0 := -v0
		var z1 := -v1
		for si in range(SEGS):
			var a0 := TAU * float(si) / float(SEGS)
			var a1 := TAU * float(si + 1) / float(SEGS)
			var u0 := float(si) / float(SEGS)
			var u1 := float(si + 1) / float(SEGS)
			var n0 := Vector3(cos(a0), sin(a0), 0.22).normalized()
			var n1 := Vector3(cos(a1), sin(a1), 0.22).normalized()
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var p10 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var p01 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	_cone_mesh = st.commit()

	# Dual opposite volumetric cones (0 deg + 180 deg) merged into ONE mesh -> cuts rotating beacon draw calls in half (100% identical visuals!)
	var st_dc := SurfaceTool.new()
	st_dc.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dir_sgn: float in [1.0, -1.0]:
		for ri in range(RINGS - 1):
			var v0 := float(ri) / float(RINGS - 1)
			var v1 := float(ri + 1) / float(RINGS - 1)
			var r0 := lerpf(0.14, 1.0, v0)
			var r1 := lerpf(0.14, 1.0, v1)
			var z0: float = -v0 * dir_sgn
			var z1: float = -v1 * dir_sgn
			for si in range(SEGS):
				var a0 := TAU * float(si) / float(SEGS)
				var a1 := TAU * float(si + 1) / float(SEGS)
				var u0 := float(si) / float(SEGS)
				var u1 := float(si + 1) / float(SEGS)
				var n0 := Vector3(cos(a0), sin(a0), 0.22 * dir_sgn).normalized()
				var n1 := Vector3(cos(a1), sin(a1), 0.22 * dir_sgn).normalized()
				var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
				var p10 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
				var p01 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
				var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
				if dir_sgn > 0.0:
					st_dc.set_normal(n0); st_dc.set_uv(Vector2(u0, v0)); st_dc.add_vertex(p00)
					st_dc.set_normal(n1); st_dc.set_uv(Vector2(u1, v0)); st_dc.add_vertex(p10)
					st_dc.set_normal(n1); st_dc.set_uv(Vector2(u1, v1)); st_dc.add_vertex(p11)
					st_dc.set_normal(n0); st_dc.set_uv(Vector2(u0, v0)); st_dc.add_vertex(p00)
					st_dc.set_normal(n1); st_dc.set_uv(Vector2(u1, v1)); st_dc.add_vertex(p11)
					st_dc.set_normal(n0); st_dc.set_uv(Vector2(u0, v1)); st_dc.add_vertex(p01)
				else:
					st_dc.set_normal(n0); st_dc.set_uv(Vector2(u0, v0)); st_dc.add_vertex(p00)
					st_dc.set_normal(n1); st_dc.set_uv(Vector2(u1, v1)); st_dc.add_vertex(p11)
					st_dc.set_normal(n1); st_dc.set_uv(Vector2(u1, v0)); st_dc.add_vertex(p10)
					st_dc.set_normal(n0); st_dc.set_uv(Vector2(u0, v0)); st_dc.add_vertex(p00)
					st_dc.set_normal(n0); st_dc.set_uv(Vector2(u0, v1)); st_dc.add_vertex(p01)
					st_dc.set_normal(n1); st_dc.set_uv(Vector2(u1, v1)); st_dc.add_vertex(p11)
	_dual_cone_mesh = st_dc.commit()

	_flare_mesh = QuadMesh.new()
	_flare_mesh.size = Vector2(1.0, 1.0)

	# Crossed 0-deg + 90-deg optical glint cards merged into ONE mesh -> -50% strobe/flare draw calls across the entire game!
	var st_cf := SurfaceTool.new()
	st_cf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for qrot: float in [0.0, PI * 0.5]:
		var c: float = cos(qrot); var s: float = sin(qrot)
		var qn := Vector3(s, 0.0, c)
		var v00 := Vector3(-0.5 * c, -0.5,  0.5 * s)
		var v10 := Vector3( 0.5 * c, -0.5, -0.5 * s)
		var v11 := Vector3( 0.5 * c,  0.5, -0.5 * s)
		var v01 := Vector3(-0.5 * c,  0.5,  0.5 * s)
		st_cf.set_normal(qn); st_cf.set_uv(Vector2(0.0, 1.0)); st_cf.add_vertex(v00)
		st_cf.set_normal(qn); st_cf.set_uv(Vector2(1.0, 1.0)); st_cf.add_vertex(v10)
		st_cf.set_normal(qn); st_cf.set_uv(Vector2(1.0, 0.0)); st_cf.add_vertex(v11)
		st_cf.set_normal(qn); st_cf.set_uv(Vector2(0.0, 1.0)); st_cf.add_vertex(v00)
		st_cf.set_normal(qn); st_cf.set_uv(Vector2(1.0, 0.0)); st_cf.add_vertex(v11)
		st_cf.set_normal(qn); st_cf.set_uv(Vector2(0.0, 0.0)); st_cf.add_vertex(v01)
	_crossed_flare_mesh = st_cf.commit()

	_pool_mesh = QuadMesh.new()
	_pool_mesh.size = Vector2(2.0, 2.0)
	_pool_mesh.orientation = PlaneMesh.FACE_Y

	_dome_mesh = SphereMesh.new()
	_dome_mesh.radius = 0.5
	_dome_mesh.height = 0.72
	_dome_mesh.radial_segments = 14
	_dome_mesh.rings = 7

	_bar_mesh = BoxMesh.new()
	_bar_mesh.size = Vector3(1.0, 1.0, 1.0)

	_cyl_lamp_mesh = CylinderMesh.new()
	_cyl_lamp_mesh.top_radius = 0.44
	_cyl_lamp_mesh.bottom_radius = 0.50
	_cyl_lamp_mesh.height = 0.62
	_cyl_lamp_mesh.radial_segments = 14
	_cyl_lamp_mesh.rings = 1


static func _mk_strobe_mat(mode: int, col: Color, intensity: float, stretch: float = 2.6, edge_pow: float = 2.1) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH_STROBE
	m.set_shader_parameter("fx_mode", mode)
	m.set_shader_parameter("light_color", col)
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("streak_stretch", stretch)
	m.set_shader_parameter("cone_edge_pow", edge_pow)
	return m


static func _mk_dome_mat(col: Color, energy: float = 2.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.35)
	m.metallic = 0.12
	m.roughness = 0.08
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.05
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func _mk_pool_mat(col: Color, intensity: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH_POOL
	m.set_shader_parameter("pool_color", col)
	m.set_shader_parameter("intensity", intensity)
	return m


static func _prep_vfx_mi(mi: MeshInstance3D, vis_end: float = 900.0) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
	return mi


static func attach_bone_aligned(ctrl_root: Node3D, skel: Skeleton3D, bone_name: String, pos_in_ctrl: Vector3) -> Node3D:
	## Attaches a Node3D rigidly to `bone_name` whose rest-pose transform equals (Basis.IDENTITY, pos_in_ctrl) in ctrl_root space (-Z forward, +Y up)!
	## Eliminates Blender bone-roll & rotate_y_180 axis guesswork completely (0 per-frame polling!).
	if skel == null or ctrl_root == null:
		var fb := Node3D.new()
		fb.position = pos_in_ctrl
		if ctrl_root != null:
			ctrl_root.add_child(fb)
		return fb
	var bidx := skel.find_bone(bone_name)
	if bidx < 0:
		var fb2 := Node3D.new()
		fb2.position = pos_in_ctrl
		ctrl_root.add_child(fb2)
		return fb2
	var ba := BoneAttachment3D.new()
	ba.name = "PoliceAttach_" + bone_name
	ba.bone_name = bone_name
	skel.add_child(ba)
	var skel_in_ctrl := ctrl_root.global_transform.affine_inverse() * skel.global_transform
	var bone_rest_ctrl := skel_in_ctrl * skel.get_bone_global_rest(bidx)
	var anchor := Node3D.new()
	anchor.name = "AlignedAnchor_" + bone_name
	anchor.transform = bone_rest_ctrl.affine_inverse() * Transform3D(Basis.IDENTITY, pos_in_ctrl)
	ba.add_child(anchor)
	return anchor


class PoliceLightRig extends RefCounted:
	## Lightweight animated collection of rotating patolamps, strobes, sweeping beams, pools, traffic LEDs & real lights!
	var rotators: Array[Dictionary] = []     # {node, speed, base_pitch, mat_flare, mat_cone, mat_dome, base_f, base_c, base_d, phase, dual_color}
	var strobes: Array[Dictionary] = []      # {mat, base_i, freq, phase, pattern, col_a, col_b, dual}
	var sweepers: Array[Dictionary] = []     # {node, base_yaw, amp_rad, speed, phase, mat_cone, mat_flare, base_c, base_f}
	var pools: Array[Dictionary] = []        # {mat, base_i, phase, freq, col_a, col_b, dual}
	var traffic_sets: Array[Dictionary] = [] # {mats: [g, y, r], phase}
	var omni_lights: Array[Dictionary] = []  # {light, base_e, col_a, col_b, freq, phase, dual, veh_idx}
	var spot_lights: Array[Dictionary] = []  # {light, base_e, veh_idx, base_yaw}
	var brake_lamps: Array[Dictionary] = []  # {node, mat, base_run, base_brake, veh_idx}
	var brake_pools: Array[Dictionary] = []  # {node, mat, base_i, veh_idx}
	var reverse_lamps: Array[Dictionary] = [] # {node, mat, base_i, veh_idx}
	var ruby_mats: Array[ShaderMaterial] = []
	var ruby_std_mats: Array[StandardMaterial3D] = []
	var _last_ruby_rg := -1.0
	var _last_ruby_spd := -1.0
	var _active := true
	var _vol_fx_on := true
	var _day_glints_on := false
	var _day_patrol_cones_on := false
	var _veh_brake_01: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var _veh_rev_01: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var _veh_steer_rad: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var _veh_highbeam_01: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var _traffic_override_idx := -1
	var _traffic_override_flash := false
	var _active_light_veh_idx := -1
	var _squad_real_budget_mode := false

	func add_rotating_beacon(
		parent: Node3D,
		pos: Vector3,
		col: Color,
		dome_scale: float,
		cone_len: float,
		cone_rad: float,
		rot_speed: float = 5.4,
		phase: float = 0.0,
		add_physical_dome: bool = true,
		vis_end: float = 950.0,
		tilt_deg: float = -6.0,
		cone_alpha: float = 0.34,
		flare_scale: float = 2.6,
		dual_cones: bool = true
	) -> Node3D:
		SpdPoliceLightKit._ensure_meshes()
		var root := Node3D.new()
		root.position = pos
		parent.add_child(root)

		var dome_mat: StandardMaterial3D = null
		if add_physical_dome and dome_scale > 0.01:
			var dm := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
			dm.mesh = SpdPoliceLightKit._cyl_lamp_mesh
			dm.scale = Vector3(dome_scale, dome_scale * 0.92, dome_scale)
			dome_mat = SpdPoliceLightKit._mk_dome_mat(col, 2.8)
			dm.material_override = dome_mat
			root.add_child(dm)

		var spin := Node3D.new()
		spin.rotation.y = phase
		root.add_child(spin)

		var mat_cone: ShaderMaterial = null
		var cone_nodes: Array[Node3D] = []
		if cone_len > 0.1 and cone_rad > 0.05:
			mat_cone = SpdPoliceLightKit._mk_strobe_mat(1, col, cone_alpha, 2.0, 2.15)
			var cmi := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
			cmi.mesh = SpdPoliceLightKit._dual_cone_mesh if dual_cones else SpdPoliceLightKit._cone_mesh
			cmi.material_override = mat_cone
			cmi.scale = Vector3(cone_rad, cone_rad * 0.72, cone_len)
			cmi.rotation = Vector3(deg_to_rad(tilt_deg), 0.0, 0.0)
			spin.add_child(cmi)
			cone_nodes.append(cmi)

		var mat_flare: ShaderMaterial = null
		var flare_nodes: Array[Node3D] = []
		if flare_scale > 0.02:
			mat_flare = SpdPoliceLightKit._mk_strobe_mat(0, col, 2.65, 3.0, 2.0)
			# Single merged crossed optical glint card (1 draw instead of 2, identical 360-deg readability!)
			var fl := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
			fl.mesh = SpdPoliceLightKit._crossed_flare_mesh
			fl.material_override = mat_flare
			fl.scale = Vector3(flare_scale * 1.55, flare_scale * 0.85, flare_scale * 1.55)
			root.add_child(fl)
			flare_nodes.append(fl)

		rotators.append({
			"node": spin,
			"speed": rot_speed,
			"mat_flare": mat_flare,
			"mat_cone": mat_cone,
			"mat_dome": dome_mat,
			"cone_nodes": cone_nodes,
			"flare_nodes": flare_nodes,
			"base_f": 2.65,
			"base_c": cone_alpha,
			"base_d": 2.4,
			"phase": phase,
		})
		return root

	func add_strobe_glint(
		parent: Node3D,
		pos: Vector3,
		col_a: Color,
		size_xy: Vector2,
		hdr_energy: float = 3.8,
		freq: float = 7.5,
		phase: float = 0.0,
		pattern: int = 0,
		vis_end: float = 750.0,
		col_b: Color = Color(0, 0, 0, 0),
		rot_deg: Vector3 = Vector3.ZERO,
		crossed: bool = true
	) -> Node3D:
		SpdPoliceLightKit._ensure_meshes()
		var root := Node3D.new()
		root.position = pos
		root.rotation_degrees = rot_deg
		parent.add_child(root)

		var mat := SpdPoliceLightKit._mk_strobe_mat(0, col_a, hdr_energy, 3.0, 2.0)
		var mi := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
		mi.mesh = SpdPoliceLightKit._crossed_flare_mesh if crossed else SpdPoliceLightKit._flare_mesh
		mi.material_override = mat
		mi.scale = Vector3(size_xy.x, size_xy.y, size_xy.x if crossed else 1.0)
		root.add_child(mi)

		strobes.append({
			"node": root,
			"mat": mat,
			"base_i": hdr_energy,
			"freq": freq,
			"phase": phase,
			"pattern": pattern,
			"col_a": col_a,
			"col_b": col_b,
			"dual": (col_b.a > 0.1),
		})
		return root

	func add_searchlight_cone(
		parent: Node3D,
		pos: Vector3,
		rot_deg: Vector3,
		col: Color,
		cone_len: float,
		cone_rad: float,
		cone_intensity: float = 0.30,
		flare_size: float = 1.6,
		sweep_amp_deg: float = 0.0,
		sweep_speed: float = 1.2,
		sweep_phase: float = 0.0,
		vis_end: float = 950.0,
		veh_idx: int = -1,
		afs_steer: bool = false
	) -> Node3D:
		SpdPoliceLightKit._ensure_meshes()
		var pivot := Node3D.new()
		pivot.position = pos
		pivot.rotation_degrees = rot_deg
		parent.add_child(pivot)

		var mat_c := SpdPoliceLightKit._mk_strobe_mat(1, col, cone_intensity, 2.0, 2.25)
		var cmi := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
		cmi.mesh = SpdPoliceLightKit._cone_mesh
		cmi.material_override = mat_c
		cmi.scale = Vector3(cone_rad, cone_rad * 0.86, cone_len)
		pivot.add_child(cmi)

		var mat_f: ShaderMaterial = null
		var flare_node: MeshInstance3D = null
		if flare_size > 0.05:
			mat_f = SpdPoliceLightKit._mk_strobe_mat(0, col, 4.2, 2.4, 2.0)
			# Single merged crossed optical glint card (1 draw instead of 2 — -50% draws across all headlights/searchlights!)
			var fl := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
			fl.mesh = SpdPoliceLightKit._crossed_flare_mesh
			fl.material_override = mat_f
			fl.scale = Vector3(flare_size * 1.35, flare_size, flare_size * 1.35)
			pivot.add_child(fl)
			flare_node = fl

		sweepers.append({
			"node": pivot,
			"cone_node": cmi,
			"flare_node": flare_node,
			"base_yaw": pivot.rotation.y,
			"amp_rad": deg_to_rad(sweep_amp_deg),
			"speed": sweep_speed,
			"phase": sweep_phase,
			"mat_cone": mat_c,
			"mat_flare": mat_f,
			"base_c": cone_intensity,
			"base_f": 4.2,
			"veh_idx": veh_idx,
			"afs_steer": afs_steer,
		})
		return pivot


	func add_brake_lamp(
		parent: Node3D,
		pos: Vector3,
		size_xy: Vector2,
		veh_idx: int,
		run_energy: float = 1.25,
		brake_energy: float = 6.2,
		vis_end: float = 620.0
	) -> Node3D:
		## Physics-coupled automotive rear taillight/brake lamp: steady running glow while driving -> blazing HDR crimson flare under braking/drift!
		SpdPoliceLightKit._ensure_meshes()
		var root := Node3D.new()
		root.position = pos
		parent.add_child(root)
		var mat := SpdPoliceLightKit._mk_strobe_mat(0, SpdPoliceLightKit.COL_POLICE_RED, run_energy, 2.8, 2.0)
		var mi := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
		mi.mesh = SpdPoliceLightKit._crossed_flare_mesh
		mi.material_override = mat
		mi.scale = Vector3(size_xy.x, size_xy.y, size_xy.x * 0.65)
		root.add_child(mi)
		brake_lamps.append({
			"node": root,
			"mat": mat,
			"base_run": run_energy,
			"base_brake": brake_energy,
			"veh_idx": veh_idx,
		})
		return root


	func add_brake_pool(
		parent: Node3D,
		pos: Vector3,
		radius_m: float,
		veh_idx: int,
		intensity: float = 0.48,
		vis_end: float = 480.0
	) -> MeshInstance3D:
		## Crimson asphalt reflection pool behind rear bumper that activates ONLY when braking hard (0 idle GPU draws!)
		SpdPoliceLightKit._ensure_meshes()
		var mi := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
		mi.mesh = SpdPoliceLightKit._pool_mesh
		mi.position = pos
		mi.scale = Vector3(radius_m, 1.0, radius_m * 0.78)
		var mat := SpdPoliceLightKit._mk_pool_mat(SpdPoliceLightKit.COL_POLICE_RED, 0.0)
		mi.material_override = mat
		mi.visible = false
		parent.add_child(mi)
		brake_pools.append({"node": mi, "mat": mat, "base_i": intensity, "veh_idx": veh_idx})
		return mi


	func add_reverse_lamp(
		parent: Node3D,
		pos: Vector3,
		size_xy: Vector2,
		veh_idx: int,
		energy: float = 3.8,
		vis_end: float = 500.0
	) -> Node3D:
		## Crisp white xenon backup lamp that illuminates ONLY when reversing (0 idle GPU draws!)
		SpdPoliceLightKit._ensure_meshes()
		var root := Node3D.new()
		root.position = pos
		root.visible = false
		parent.add_child(root)
		var mat := SpdPoliceLightKit._mk_strobe_mat(0, SpdPoliceLightKit.COL_XENON_WHITE, energy, 2.2, 2.0)
		var mi := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
		mi.mesh = SpdPoliceLightKit._crossed_flare_mesh
		mi.material_override = mat
		mi.scale = Vector3(size_xy.x, size_xy.y, size_xy.x * 0.6)
		root.add_child(mi)
		reverse_lamps.append({"node": root, "mat": mat, "base_i": energy, "veh_idx": veh_idx})
		return root


	func set_vehicle_light_state(veh_idx: int, brake_01: float, rev_01: float, steer_rad: float, highbeam_01: float = 0.0) -> void:
		if veh_idx < 0 or veh_idx >= 5:
			return
		_veh_brake_01[veh_idx] = clampf(brake_01, 0.0, 1.0)
		_veh_rev_01[veh_idx] = clampf(rev_01, 0.0, 1.0)
		_veh_steer_rad[veh_idx] = clampf(steer_rad, -0.65, 0.65)
		_veh_highbeam_01[veh_idx] = clampf(highbeam_01, 0.0, 1.0)


	func set_traffic_signal_override(lamp_idx: int, flash_red: bool = false) -> void:
		## Overrides #05 PatSignaler 3-lamp Traffic Signal: 0=GREEN (drive), 1=YELLOW (corner/drift/rev), 2=RED (brake/STOP), -1=auto cycle
		_traffic_override_idx = lamp_idx
		_traffic_override_flash = flash_red


	func set_active_light_vehicle(veh_idx: int, use_squad_budget: bool = true) -> void:
		## Keeps strictly <=4 real shadowless lights across all 5 vehicles while guaranteeing the active piloted vehicle ALWAYS casts live headlights & ruby beacon!
		_active_light_veh_idx = veh_idx
		_squad_real_budget_mode = use_squad_budget

	func add_ground_pool(
		parent: Node3D,
		pos: Vector3,
		col_a: Color,
		radius_m: float,
		intensity: float = 0.34,
		freq: float = 6.5,
		phase: float = 0.0,
		col_b: Color = Color(0, 0, 0, 0),
		vis_end: float = 700.0
	) -> MeshInstance3D:
		SpdPoliceLightKit._ensure_meshes()
		var mi := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
		mi.mesh = SpdPoliceLightKit._pool_mesh
		mi.position = pos
		mi.scale = Vector3(radius_m, 1.0, radius_m)
		var mat := SpdPoliceLightKit._mk_pool_mat(col_a, intensity)
		mi.material_override = mat
		parent.add_child(mi)
		pools.append({
			"node": mi,
			"mat": mat,
			"base_i": intensity,
			"phase": phase,
			"freq": freq,
			"col_a": col_a,
			"col_b": col_b,
			"dual": (col_b.a > 0.1),
		})
		return mi

	func add_traffic_signal_trio(parent: Node3D, pos: Vector3, lamp_size: float, spacing: float, phase: float = 0.0, horizontal: bool = true, vis_end: float = 600.0) -> Node3D:
		SpdPoliceLightKit._ensure_meshes()
		var root := Node3D.new()
		root.position = pos
		parent.add_child(root)
		var cols := [SpdPoliceLightKit.COL_TRAFFIC_GRN, SpdPoliceLightKit.COL_TRAFFIC_YEL, SpdPoliceLightKit.COL_TRAFFIC_RED]
		var mats: Array[ShaderMaterial] = []
		for i in 3:
			var off := (float(i) - 1.0) * spacing
			var lpos := Vector3(off, 0.0, 0.0) if horizontal else Vector3(0.0, -off, 0.0)
			var mat := SpdPoliceLightKit._mk_strobe_mat(2, cols[i], 3.2, 2.0, 2.0)
			# Single double-sided quad per signal lamp (SH_STROBE has cull_disabled -> -50% draws, 0 Z-fighting!)
			var mi := SpdPoliceLightKit._prep_vfx_mi(MeshInstance3D.new(), vis_end)
			mi.mesh = SpdPoliceLightKit._flare_mesh
			mi.material_override = mat
			mi.position = lpos
			mi.scale = Vector3(lamp_size, lamp_size, 1.0)
			root.add_child(mi)
			mats.append(mat)
		traffic_sets.append({"mats": mats, "phase": phase})
		return root

	func add_dynamic_omni(
		parent: Node3D,
		pos: Vector3,
		col_a: Color,
		energy: float,
		range_m: float,
		freq: float = 6.8,
		phase: float = 0.0,
		col_b: Color = Color(0, 0, 0, 0),
		veh_idx: int = -1
	) -> OmniLight3D:
		var ol := OmniLight3D.new()
		ol.position = pos
		ol.light_color = col_a
		ol.light_energy = energy
		ol.omni_range = range_m
		ol.omni_attenuation = 1.45
		ol.shadow_enabled = false
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = maxf(60.0, range_m * 1.45)
		ol.distance_fade_length = 26.0
		parent.add_child(ol)
		omni_lights.append({
			"light": ol,
			"base_e": energy,
			"col_a": col_a,
			"col_b": col_b,
			"freq": freq,
			"phase": phase,
			"dual": (col_b.a > 0.1),
			"veh_idx": veh_idx,
		})
		return ol

	func add_dynamic_spot(
		parent: Node3D,
		pos: Vector3,
		rot_deg: Vector3,
		col: Color,
		energy: float,
		range_m: float,
		spot_angle_deg: float = 34.0,
		veh_idx: int = -1
	) -> SpotLight3D:
		var sl := SpotLight3D.new()
		sl.position = pos
		sl.rotation_degrees = rot_deg
		sl.light_color = col
		sl.light_energy = energy
		sl.spot_range = range_m
		sl.spot_angle = spot_angle_deg
		sl.spot_attenuation = 1.35
		sl.shadow_enabled = false
		sl.distance_fade_enabled = true
		sl.distance_fade_begin = maxf(65.0, range_m * 1.50)
		sl.distance_fade_length = 28.0
		parent.add_child(sl)
		spot_lights.append({"light": sl, "base_e": energy, "veh_idx": veh_idx, "base_yaw": sl.rotation.y})
		return sl

	func collect_ruby_dome_materials(root: Node) -> void:
		if root == null:
			return
		var seen := {}
		for mi in GlbLoaderUtil.find_all_meshes(root):
			if mi.mesh == null: continue
			for si in mi.mesh.get_surface_count():
				var m := mi.get_active_material(si)
				if m == null: continue
				var id := m.get_instance_id()
				if seen.has(id): continue
				if m is ShaderMaterial and (m as ShaderMaterial).shader == SpdPoliceLightKit.SH_RUBY:
					seen[id] = true
					ruby_mats.append(m as ShaderMaterial)
				elif m is StandardMaterial3D:
					var st := m as StandardMaterial3D
					var mn := st.resource_name
					var is_red_crystal := (mn.find("Crystal") >= 0 or mn.find("Siren") >= 0 or mn.find("Ruby") >= 0 or mn.find("Patolamp") >= 0) and (st.albedo_color.r > 0.35 and st.albedo_color.r > st.albedo_color.b * 1.8 and st.albedo_color.r > st.albedo_color.g * 1.5)
					if is_red_crystal:
						seen[id] = true
						st.emission_enabled = true
						st.emission = Color(1.0, 0.08, 0.06)
						ruby_std_mats.append(st)

	func set_real_lights_enabled(on: bool) -> void:
		if _active == on:
			return
		_active = on
		for od in omni_lights:
			var ol: OmniLight3D = od["light"]
			if is_instance_valid(ol):
				ol.visible = on
		for sd in spot_lights:
			var sl: SpotLight3D = sd["light"]
			if is_instance_valid(sl):
				sl.visible = on

	static func _police_double_flash(t: float, freq: float, phase: float) -> float:
		# Authentic Japanese Tokusatsu / S.P.D. twin-pulse police strobe curve (crisp double-blink per cycle!)
		var cyc := fposmod(t * freq * 0.22 + phase, 1.0)
		if cyc < 0.14:
			return 1.0
		elif cyc < 0.22:
			return 0.16
		elif cyc < 0.36:
			return 0.96
		elif cyc < 0.50:
			return 0.12
		return 0.08

	func _set_fx_tiers(vol_on: bool, glints_on: bool, day_cones_on: bool = false) -> void:
		if _vol_fx_on == vol_on and _day_glints_on == glints_on and _day_patrol_cones_on == day_cones_on:
			return
		_vol_fx_on = vol_on
		_day_glints_on = glints_on
		_day_patrol_cones_on = day_cones_on
		var cones_vis := vol_on or day_cones_on
		for rd in rotators:
			for cn in (rd.get("cone_nodes", []) as Array):
				if is_instance_valid(cn): (cn as Node3D).visible = cones_vis
			for fn in (rd.get("flare_nodes", []) as Array):
				if is_instance_valid(fn): (fn as Node3D).visible = glints_on
		for st in strobes:
			var sn: Node3D = st.get("node", null)
			if is_instance_valid(sn): sn.visible = glints_on
		for bl in brake_lamps:
			var bn: Node3D = bl.get("node", null)
			if is_instance_valid(bn): bn.visible = glints_on
		for sw in sweepers:
			var swn: Node3D = sw.get("node", null)
			var cn: Node3D = sw.get("cone_node", null)
			var fln: Node3D = sw.get("flare_node", null)
			if is_instance_valid(swn): swn.visible = glints_on
			if is_instance_valid(cn): cn.visible = cones_vis
			if is_instance_valid(fln): fln.visible = glints_on
		for pd in pools:
			var pn: Node3D = pd.get("node", null)
			if is_instance_valid(pn): pn.visible = cones_vis

	func step(delta: float, t: float, alert_boost: float = 0.0, night_fac: float = 0.0, real_lights_on: bool = true, day_patrol_glints: bool = false) -> void:
		# 3-Tier Film-True Budget:
		#   - Tier 1 (day_patrol_glints parked/B1): Crisp sunlit Koito ruby flares & spinning domes
		#   - Tier 2 (day_cones_on when actively patrolling/driving in daylight): Subtle spinning ruby cones + asphalt red wash + sweeping #04 floodlights!
		#   - Tier 3 (vol_on at Sunset/Night `night_fac >= 0.12` OR Alert/Overdrive `alert_boost >= 0.85`): Full beams, bright pools & budgeted <=4 real lights!
		var vol_on := (night_fac >= 0.12) or (alert_boost >= 0.85)
		var day_cones_on := (not vol_on) and day_patrol_glints and (alert_boost >= 0.45)
		var glints_on := vol_on or day_patrol_glints
		var cones_vis := vol_on or day_cones_on
		var eff_real_lights := real_lights_on and (vol_on or (_squad_real_budget_mode and _active_light_veh_idx >= 0 and alert_boost >= 0.45))
		if not _squad_real_budget_mode:
			set_real_lights_enabled(eff_real_lights)
		_set_fx_tiers(vol_on, glints_on, day_cones_on)
		var spd_mul := 1.0 + alert_boost * 0.85
		var amp_mul := minf(1.85, (1.0 + alert_boost * 0.42) * (1.0 + night_fac * 0.34))
		var cone_mul := minf(1.55, (1.0 + alert_boost * 0.30) * (1.0 + night_fac * 0.40)) * (0.42 if day_cones_on else 1.0)
		var pool_mul := minf(1.85, (1.0 + alert_boost * 0.42) * (1.0 + night_fac * 0.68)) * (0.45 if day_cones_on else 1.0)
		var day_glint_mul := 0.86 if (not vol_on and day_patrol_glints) else 1.0

		for rd in rotators:
			var nd: Node3D = rd["node"]
			# Always spin physical rotating reflector & dual cones whenever deployed (day OR night!)
			if glints_on and is_instance_valid(nd):
				nd.rotation.y = wrapf(nd.rotation.y + float(rd["speed"]) * spd_mul * delta, -PI, PI)
			# Authentic 2004 Japanese Koito parabolic rotating reflector flash curve (razor-sharp crimson flash peak, crisp dark trough!)
			var s_rot := 0.5 + 0.5 * sin(t * float(rd["speed"]) * 1.55 * spd_mul + float(rd["phase"]))
			var pulse := 0.18 + 0.82 * pow(s_rot, 3.8)
			if glints_on:
				var mf: ShaderMaterial = rd["mat_flare"]
				if mf != null:
					var nv_f := float(rd["base_f"]) * pulse * amp_mul * day_glint_mul
					if absf(nv_f - float(rd.get("_lf", -1.0))) > 0.015:
						rd["_lf"] = nv_f
						mf.set_shader_parameter("intensity", nv_f)
			if cones_vis:
				var mc: ShaderMaterial = rd["mat_cone"]
				if mc != null:
					var nv_c := float(rd["base_c"]) * (0.58 + 0.42 * pulse) * cone_mul
					if absf(nv_c - float(rd.get("_lc", -1.0))) > 0.015:
						rd["_lc"] = nv_c
						mc.set_shader_parameter("intensity", nv_c)
			var md: StandardMaterial3D = rd["mat_dome"]
			if md != null:
				var nv_d := (float(rd["base_d"]) * (0.55 + 0.78 * pulse) * amp_mul) if cones_vis else (0.95 * pulse if day_patrol_glints else 0.22)
				if absf(nv_d - float(rd.get("_ld", -1.0))) > 0.015:
					rd["_ld"] = nv_d
					md.emission_energy_multiplier = nv_d

		if glints_on:
			var st_day_mul := 0.55 if not vol_on else 1.0
			for st in strobes:
				var sm: ShaderMaterial = st["mat"]
				if sm == null: continue
				var freq := float(st["freq"]) * spd_mul
				var ph := float(st["phase"])
				var pat := int(st["pattern"])
				var lv := 1.0
				if pat == 0:
					lv = _police_double_flash(t, freq, ph)
				elif pat == 1:
					lv = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * freq + ph), 2.2)
				else:
					lv = 0.65 + 0.35 * sin(t * freq + ph)
				if bool(st["dual"]):
					var is_b := fposmod(t * freq * 0.22 + ph, 1.0) >= 0.50
					var cb_i := 1 if is_b else 0
					if int(st.get("_lcb", -1)) != cb_i:
						st["_lcb"] = cb_i
						sm.set_shader_parameter("light_color", st["col_b"] if is_b else st["col_a"])
					lv = _police_double_flash(t, freq, ph + (0.50 if is_b else 0.0))
				var nv_st := float(st["base_i"]) * lv * amp_mul * st_day_mul
				if absf(nv_st - float(st.get("_li", -1.0))) > 0.015:
					st["_li"] = nv_st
					sm.set_shader_parameter("intensity", nv_st)

			# Physics-Coupled Brake Taillights, Rear Crimson Brake Pools & White Xenon Reverse Lamps!
			for bl in brake_lamps:
				var vi: int = int(bl["veh_idx"])
				var brk: float = _veh_brake_01[vi] if (vi >= 0 and vi < 5) else 0.0
				var bm: ShaderMaterial = bl["mat"]
				if bm != null:
					var nv_b := lerpf(float(bl["base_run"]) * (0.72 if not vol_on else 1.15), float(bl["base_brake"]) * (1.0 + night_fac * 0.35), brk)
					if absf(nv_b - float(bl.get("_li", -1.0))) > 0.02:
						bl["_li"] = nv_b
						bm.set_shader_parameter("intensity", nv_b)
			for bp in brake_pools:
				var vi: int = int(bp["veh_idx"])
				var brk: float = _veh_brake_01[vi] if (vi >= 0 and vi < 5) else 0.0
				var bpn: Node3D = bp["node"]
				var show_bp := brk > 0.15
				if is_instance_valid(bpn):
					bpn.visible = show_bp
				if show_bp:
					var bpm: ShaderMaterial = bp["mat"]
					var nv_bp := float(bp["base_i"]) * brk * (0.65 + night_fac * 0.75)
					if bpm != null and absf(nv_bp - float(bp.get("_li", -1.0))) > 0.015:
						bp["_li"] = nv_bp
						bpm.set_shader_parameter("intensity", nv_bp)
			for rl in reverse_lamps:
				var vi: int = int(rl["veh_idx"])
				var rv: float = _veh_rev_01[vi] if (vi >= 0 and vi < 5) else 0.0
				var rln: Node3D = rl["node"]
				var show_rv := rv > 0.12
				if is_instance_valid(rln):
					rln.visible = show_rv
				if show_rv:
					var rlm: ShaderMaterial = rl["mat"]
					var nv_r := float(rl["base_i"]) * rv * (1.0 + night_fac * 0.35)
					if rlm != null and absf(nv_r - float(rl.get("_li", -1.0))) > 0.02:
						rl["_li"] = nv_r
						rlm.set_shader_parameter("intensity", nv_r)

			var sw_day_mul := (0.34 if not cones_vis else 0.58) if not vol_on else 1.0
			for sw in sweepers:
				var nd: Node3D = sw["node"]
				var amp := float(sw["amp_rad"])
				var vi: int = int(sw.get("veh_idx", -1))
				var hb := _veh_highbeam_01[vi] if (vi >= 0 and vi < 5) else 0.0
				var afs_yaw := (_veh_steer_rad[vi] * 0.42) if (bool(sw.get("afs_steer", false)) and vi >= 0 and vi < 5) else 0.0
				if is_instance_valid(nd):
					if amp > 0.001 and (cones_vis or day_patrol_glints):
						nd.rotation.y = float(sw["base_yaw"]) + sin(t * float(sw["speed"]) * spd_mul + float(sw["phase"])) * amp
					elif bool(sw.get("afs_steer", false)):
						nd.rotation.y = lerpf(nd.rotation.y, float(sw["base_yaw"]) + afs_yaw, minf(1.0, delta * 9.0))
				if cones_vis:
					var mc: ShaderMaterial = sw["mat_cone"]
					if mc != null:
						var nv_c := float(sw["base_c"]) * cone_mul * (1.0 + hb * 0.48)
						if absf(nv_c - float(sw.get("_lc", -1.0))) > 0.015:
							sw["_lc"] = nv_c
							mc.set_shader_parameter("intensity", nv_c)
				var mf: ShaderMaterial = sw["mat_flare"]
				if mf != null:
					var nv_f := float(sw["base_f"]) * (0.88 + 0.12 * sin(t * 9.0 + float(sw["phase"]))) * amp_mul * sw_day_mul * (1.0 + hb * 0.42)
					if absf(nv_f - float(sw.get("_lf", -1.0))) > 0.015:
						sw["_lf"] = nv_f
						mf.set_shader_parameter("intensity", nv_f)

		if cones_vis:
			for pd in pools:
				var pm: ShaderMaterial = pd["mat"]
				if pm == null: continue
				var lv := 0.32 + 0.68 * _police_double_flash(t, float(pd["freq"]) * spd_mul, float(pd["phase"]))
				if bool(pd["dual"]):
					var is_b := fposmod(t * float(pd["freq"]) * spd_mul * 0.22 + float(pd["phase"]), 1.0) >= 0.50
					var pcb_i := 1 if is_b else 0
					if int(pd.get("_lcb", -1)) != pcb_i:
						pd["_lcb"] = pcb_i
						pm.set_shader_parameter("pool_color", pd["col_b"] if is_b else pd["col_a"])
				var nv_p := clampf(float(pd["base_i"]) * lv * pool_mul, 0.0, 0.94)
				if absf(nv_p - float(pd.get("_li", -1.0))) > 0.015:
					pd["_li"] = nv_p
					pm.set_shader_parameter("intensity", nv_p)

		for ts in traffic_sets:
			var mats: Array = ts["mats"]
			var idx := _traffic_override_idx if _traffic_override_idx >= 0 else int(floor(fposmod(t * (0.9 + alert_boost * 1.6) + float(ts["phase"]), 3.0)))
			var flash_mul := (0.40 + 0.95 * _police_double_flash(t, 8.5, 0.0)) if (_traffic_override_idx == 2 and _traffic_override_flash) else 1.0
			var on_e := ((4.4 * amp_mul) if cones_vis else 2.25) * flash_mul
			var off_e := 0.30 if cones_vis else 0.16
			if int(ts.get("_lidx", -1)) != idx or absf(on_e - float(ts.get("_lon", -1.0))) > 0.025:
				ts["_lidx"] = idx
				ts["_lon"] = on_e
				for li in 3:
					(mats[li] as ShaderMaterial).set_shader_parameter("intensity", on_e if li == idx else off_e)

		if _squad_real_budget_mode:
			# Strictly budgeted real dynamic lights (<=4 active at once): active piloted vehicle gets BOTH real Headlight SpotLight3D + Ruby Patolamp OmniLight3D!
			var allow_any := eff_real_lights
			for od in omni_lights:
				var ol: OmniLight3D = od["light"]
				if not is_instance_valid(ol): continue
				var vi: int = int(od.get("veh_idx", -1))
				var want_on := allow_any and ((vi == _active_light_veh_idx) or (vol_on and (_active_light_veh_idx < 0 and (vi == 0 or vi == 4))))
				ol.visible = want_on
				if not want_on: continue
				var freq := float(od["freq"]) * spd_mul
				var ph := float(od["phase"])
				var lv := 0.22 + 0.78 * pow(0.5 + 0.5 * sin(t * freq + ph), 3.4)
				var nv_o := float(od["base_e"]) * lv * (1.0 + alert_boost * 0.85) * (0.48 + night_fac * 1.15)
				if absf(nv_o - float(od.get("_le", -1.0))) > 0.02:
					od["_le"] = nv_o
					ol.light_energy = nv_o
			for sd in spot_lights:
				var sl: SpotLight3D = sd["light"]
				if not is_instance_valid(sl): continue
				var vi: int = int(sd.get("veh_idx", -1))
				var want_on := allow_any and ((vi == _active_light_veh_idx) or (vol_on and (_active_light_veh_idx < 0 and (vi == 0 or vi == 3))))
				sl.visible = want_on
				if not want_on: continue
				var hb := _veh_highbeam_01[vi] if (vi >= 0 and vi < 5) else 0.0
				if vi >= 0 and vi < 5:
					sl.rotation.y = lerpf(sl.rotation.y, float(sd.get("base_yaw", 0.0)) + _veh_steer_rad[vi] * 0.36, minf(1.0, delta * 9.0))
				var nv_s := float(sd["base_e"]) * (1.0 + alert_boost * 0.35 + hb * 0.55) * (0.42 + night_fac * 1.25)
				if absf(nv_s - float(sd.get("_le", -1.0))) > 0.02:
					sd["_le"] = nv_s
					sl.light_energy = nv_s
		elif eff_real_lights:
			for od in omni_lights:
				var ol: OmniLight3D = od["light"]
				if not is_instance_valid(ol): continue
				var freq := float(od["freq"]) * spd_mul
				var ph := float(od["phase"])
				var nv_o := 0.0
				if bool(od["dual"]):
					var is_b := fposmod(t * freq * 0.22 + ph, 1.0) >= 0.50
					var ocb_i := 1 if is_b else 0
					if int(od.get("_lcb", -1)) != ocb_i:
						od["_lcb"] = ocb_i
						ol.light_color = od["col_b"] if is_b else od["col_a"]
					var lv := 0.25 + 0.75 * _police_double_flash(t, freq, ph + (0.50 if is_b else 0.0))
					nv_o = float(od["base_e"]) * lv * (1.0 + alert_boost * 0.85) * (1.0 + night_fac * 0.55)
				else:
					var lv := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * freq + ph), 1.8)
					nv_o = float(od["base_e"]) * lv * (1.0 + alert_boost * 0.85) * (1.0 + night_fac * 0.55)
				if absf(nv_o - float(od.get("_le", -1.0))) > 0.02:
					od["_le"] = nv_o
					ol.light_energy = nv_o
			for sd in spot_lights:
				var sl: SpotLight3D = sd["light"]
				if is_instance_valid(sl):
					var nv_s := float(sd["base_e"]) * (1.0 + alert_boost * 0.40) * (1.0 + night_fac * 0.65)
					if absf(nv_s - float(sd.get("_le", -1.0))) > 0.02:
						sd["_le"] = nv_s
						sl.light_energy = nv_s

		if not ruby_mats.is_empty() or not ruby_std_mats.is_empty():
			var rg := clampf((1.55 + 1.85 * pow(0.5 + 0.5 * sin(t * 6.8 * spd_mul), 2.4)) * (1.0 + alert_boost * 0.65 + night_fac * 0.35), 0.85, 5.8) if glints_on else 0.45
			var rspd := (6.8 * spd_mul) if glints_on else 0.0
			if absf(rg - _last_ruby_rg) > 0.025:
				_last_ruby_rg = rg
				for rm in ruby_mats:
					rm.set_shader_parameter("glow_energy", rg)
				var std_e := clampf(rg * 0.82, 0.25, 4.8)
				for sm_r in ruby_std_mats:
					sm_r.emission_energy_multiplier = std_e
			if absf(rspd - _last_ruby_spd) > 0.15:
				_last_ruby_spd = rspd
				for rm in ruby_mats:
					rm.set_shader_parameter("spin_speed", rspd)
