class_name DekaMachineHangarSystem
extends Node3D
## S.P.D. 5-Bay Armored DekaMachine Launch Hangar + 3-State 5-Vehicle Gameplay System!
## Film-Accurate Tokusou Sentai Dekaranger Gameplay Loop:
##   STATE 1 — DOCKED_IN_HANGAR: All 5 wheeled DekaMachines parked neatly inside Bays 01..05 behind sealed blast doors.
##             (Cannot combine into 45m Dekaranger Robo while doors are closed — must open doors & roll out first!)
##   STATE 2 — SQUAD_5_VEHICLES: Open Hangar Doors 01..05 -> all 5 DekaMachines roll out onto the plaza on spinning
##             treaded rubber wheels (plus twin spinning VTOL rotors on PatGyror #02)! Drive PatStriker #01 directly
##             with #02..#05 autonomously following in V-formation, OR recall back inside Bays 01..05 & seal doors!
##   STATE 3 — COMBINED_ROBO_45M: Tokusou Gattai 3D combination of all 5 vehicles into playable 45.0m Dekaranger Robo
##             (and instant [C] split back into the 5 wheeled vehicles at any time!).

signal voice_line_triggered(speaker: String, text: String, dur: float)
signal state_changed(new_state: int, state_label: String)
signal launch_completed(auto_pilot_squad: bool)
signal gattai_completed(world_pos: Vector3, world_yaw: float, auto_pilot: bool)
signal split_completed(world_pos: Vector3, world_yaw: float, auto_pilot_squad: bool)
signal ground_quake_impulse(origin: Vector3, intensity: float)

enum State {
	DOCKED_IN_HANGAR,
	LAUNCHING,
	SQUAD_5_VEHICLES,
	COMBINING_GATTAI,
	COMBINED_ROBO_45M,
	SPLITTING,
	RECALLING_TO_HANGAR,
}

const GLB_HANGAR_PATH := "res://assets/models/spd_5bay_hangar.glb"
const GLB_VEHICLES_PATH := "res://assets/models/dekamachines_5squad.glb"

# East Compound Launch Wing directly beside DekaBase HQ (X=0, Z=+26), facing -Z onto Megalo Hub Plaza!
const HANGAR_WORLD_POS := Vector3(56.0, 0.0, 26.0)
const CONTROL_CONSOLE_WEST := Vector3(26.8, 0.0, 26.8)
const CONTROL_CONSOLE_FRONT := Vector3(31.2, 0.0, 9.5)

# Under rotate_y_180=true, Blender X=[-20.8, -10.4, 0, +10.4, +20.8] maps to Godot local X=[+20.8, +10.4, 0, -10.4, -20.8],
# reading cleanly left-to-right "01 | 02 | 03 | 04 | 05" when viewed from the front Hub Plaza!
const BAY_LOCAL_XS := [20.8, 10.4, 0.0, -10.4, -20.8]
const VEHICLE_NAMES := [
	"DM01_PatStriker",
	"DM02_PatGyror",
	"DM03_PatRailer",
	"DM04_PatArmor",
	"DM05_PatSignaler",
]
const VEHICLE_LABELS := [
	"#01 PATSTRIKER",
	"#02 PATGYROR",
	"#03 PATRAILER",
	"#04 PATARMOR",
	"#05 PATSIGNALER",
]
const WHEEL_RADII := [1.55, 0.85, 1.35, 1.45, 1.35]

# Deployed V-Formation offsets relative to Lead Vehicle DM01_PatStriker (local +X right, +Z rear)
const FORMATION_OFFSETS := [
	Vector3(0.0, 0.0, 0.0),
	Vector3(12.5, 0.0, 11.0),
	Vector3(-12.5, 0.0, 11.0),
	Vector3(23.5, 0.0, 22.0),
	Vector3(-23.5, 0.0, 22.0),
]

var state: int = State.DOCKED_IN_HANGAR
var is_piloted_squad := false
var is_first_person := false
var alert_active := false
var sfx: SpdSfxEngine = null

# Driving physics for Lead PatStriker #01 in State 2
var lead_speed_mps := 0.0
var lead_steer_rad := 0.0
var speed_kmh := 0.0
var cam_yaw := 0.0
var cam_pitch := deg_to_rad(14.0)
var cam_dist := 34.0

# Animation & state timers
var _state_t := 0.0
var _door_open_01: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _pending_combine_after_launch := false
var _pending_pilot_after_launch := false
var _pending_pilot_after_combine := false
var _pending_recall_after_split := false
var _combine_center := Vector3(56.0, 0.0, -24.0)
var _combine_yaw := 0.0
var _gattai_flash_played := false
var _gattai_lock_played := false
var _time := 0.0

# Scene nodes
var _hangar_root: Node3D
var _hangar_glb: Node3D
var _door_nodes: Array[Node3D] = []
var _door_base_y: Array[float] = []
var _door_colliders: Array[CollisionShape3D] = []
var _door_occluders: Array[OccluderInstance3D] = []
var _beacon_lights: Array[OmniLight3D] = []
var _console_labels: Array[Label3D] = []
var _console_positions: Array[Vector3] = []
var _console_ring_near := true
var _console_ring_mat: StandardMaterial3D
var _veh_meshes: Array[MeshInstance3D] = []
var _veh_shadow_proxies: Array[MeshInstance3D] = []
var _veh_moving_meshes: Array[MeshInstance3D] = []
var _veh_shadows_on := true
var _beacons_active_cache := false

var _squad_root: Node3D
var _vehicles: Array[Node3D] = []
var _veh_wheels: Array = []       # Array[Array[Node3D]]
var _veh_steers: Array = []       # Array[Array[Node3D]]
var _veh_rotors: Array[Node3D] = []
var _veh_prev_pos: Array[Vector3] = []
var _veh_start_pos: Array[Vector3] = []
var _veh_start_yaw: Array[float] = []
var _veh_recall_phase: Array[int] = [0, 0, 0, 0, 0]

# Cameras (Squad Chase 3P, Squad Hood 1P, Cinematic Gattai/Launch Cam)
var _cam_pivot: Node3D
var _cam_3p: Camera3D
var _cam_1p: Camera3D
var _cam_cinema: Camera3D

# Gattai Energy VFX
var _fx_root: Node3D
var _gattai_sphere: MeshInstance3D
var _gattai_ring: MeshInstance3D
var _gattai_light: OmniLight3D


func _ready() -> void:
	name = "DekaMachineHangarSystem"
	_build_hangar()
	_build_5_vehicles()
	_build_cameras()
	_build_gattai_vfx()
	_snap_docked_in_hangar(true)


func _build_hangar() -> void:
	_hangar_root = Node3D.new()
	_hangar_root.name = "SPD_5Bay_Hangar"
	_hangar_root.position = HANGAR_WORLD_POS
	add_child(_hangar_root)

	_hangar_glb = GlbLoaderUtil.load_glb_scene(GLB_HANGAR_PATH, true)
	if _hangar_glb == null:
		push_error("DekaMachineHangarSystem: Failed to load %s" % GLB_HANGAR_PATH)
		return
	_hangar_glb.name = "SPD_5Bay_Hangar_GLB"
	_hangar_root.add_child(_hangar_glb)
	# Pass 18: Merge static Hangar shell into 1 SHADOWS_ONLY draw call + minimal static material batches while keeping all 5 animated doors live!
	GlbLoaderUtil.build_merged_shadow_proxy(_hangar_glb, ["HangarDoor_01", "HangarDoor_02", "HangarDoor_03", "HangarDoor_04", "HangarDoor_05"])
	GlbLoaderUtil.merge_static_meshes_by_material(_hangar_glb, PackedStringArray(["HangarDoor_01", "HangarDoor_02", "HangarDoor_03", "HangarDoor_04", "HangarDoor_05"]))

	# Find the 5 independently animated blast doors (`HangarDoor_01..05`)
	_door_nodes.clear()
	_door_base_y.clear()
	for i in range(5):
		var dname := "HangarDoor_0%d" % (i + 1)
		var dn := _find_node_recursive(_hangar_glb, dname)
		_door_nodes.append(dn)
		_door_base_y.append(dn.position.y if dn != null else 0.0)

	# Build clean Jolt StaticBody3D colliders for walls, piers, roof & 5 dynamic doors
	# (Leaves BOTH 3.6m x 3.2m West/East pedestrian airlocks & all 5 launch bays open!)
	var sb := StaticBody3D.new()
	sb.name = "Hangar_Shell_Colliders"
	sb.collision_layer = 1 | 16
	sb.collision_mask = 0
	_hangar_root.add_child(sb)

	var add_col_box := func(sz: Vector3, pos: Vector3) -> CollisionShape3D:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = sz
		cs.shape = bx
		cs.position = pos
		sb.add_child(cs)
		return cs

	# Rear wall (local +Z = +12.1m under rotate_y_180=true)
	add_col_box.call(Vector3(54.4, 12.2, 1.2), Vector3(0.0, 6.1, 12.1))
	# Roof deck + upper door housing
	add_col_box.call(Vector3(55.6, 2.0, 25.4), Vector3(0.0, 11.7, 0.5))
	# West (-26.6) & East (+26.6) side walls SPLIT cleanly around the 3.6m x 3.2m pedestrian doorways (local Z in [-2.8 .. +0.8]!)
	for wx in [-26.6, 26.6]:
		add_col_box.call(Vector3(1.2, 12.2, 8.8), Vector3(wx, 6.1, -7.2))
		add_col_box.call(Vector3(1.2, 12.2, 11.8), Vector3(wx, 6.1, 6.7))
		add_col_box.call(Vector3(1.2, 9.0, 3.8), Vector3(wx, 7.7, -1.0))
	# 6 Front portal piers separating Bays 01..05 (local Z = -11.5m)
	for px in [-26.0, -15.6, -5.2, 5.2, 15.6, 26.0]:
		add_col_box.call(Vector3(1.2, 10.6, 1.6), Vector3(px, 5.3, -11.5))

	# Pass 17 Embree Occlusion Culling: 4 solid BoxOccluder3D slabs hidden inside opaque Hangar walls/roof
	# (strictly clear of the 5 front launch bay openings and both 3.6m x 3.2m pedestrian doorways -> culls hidden park hills & East Harbor towers!)
	var occ_specs := [
		[Vector3(53.4, 11.4, 0.8),  Vector3(0.0, 6.1, 12.1)],   # Thick solid rear wall
		[Vector3(54.8, 1.2, 24.4),  Vector3(0.0, 11.7, 0.5)],   # Armored roof deck
		[Vector3(0.8, 11.4, 11.0),  Vector3(26.6, 6.1, 6.9)],   # East rear side wall (behind East airlock)
		[Vector3(0.8, 11.4, 11.0),  Vector3(-26.6, 6.1, 6.9)],  # West rear side wall (behind West airlock)
	]
	for oi in occ_specs.size():
		var oc := OccluderInstance3D.new()
		oc.name = "Hangar_Occ_%d" % oi
		var boc := BoxOccluder3D.new()
		boc.size = occ_specs[oi][0]
		oc.occluder = boc
		oc.position = occ_specs[oi][1]
		_hangar_root.add_child(oc)

	# 5 Dynamic Blast Door Colliders + 5 Dynamic Front-Door BoxOccluder3Ds (seals 54m x 12m front wall for Embree when closed!)
	_door_colliders.clear()
	_door_occluders.clear()
	for i in range(5):
		var dcs: CollisionShape3D = add_col_box.call(Vector3(9.2, 8.2, 0.6), Vector3(BAY_LOCAL_XS[i], 4.1, -11.5))
		dcs.name = "DoorCol_0%d" % (i + 1)
		_door_colliders.append(dcs)
		var doc := OccluderInstance3D.new()
		doc.name = "DoorOcc_0%d" % (i + 1)
		var dboc := BoxOccluder3D.new()
		# Strictly inset 0.65m BEHIND the visible front door shutters (Z=-11.5) so Embree NEVER occludes Bays 01..05 decals!
		dboc.size = Vector3(8.6, 7.6, 0.25)
		doc.occluder = dboc
		doc.position = Vector3(BAY_LOCAL_XS[i], 4.1, -10.85)
		_hangar_root.add_child(doc)
		_door_occluders.append(doc)

	# Scramble beacon lights above bays 01, 03, 05 (lightweight 3 OmniLights, hidden while idle!)
	_beacon_lights.clear()
	for bi in [0, 2, 4]:
		var bl := OmniLight3D.new()
		bl.position = Vector3(BAY_LOCAL_XS[bi], 9.6, -13.2)
		bl.light_color = Color(1.0, 0.16, 0.10)
		bl.light_energy = 0.0
		bl.omni_range = 24.0
		bl.shadow_enabled = false
		bl.visible = false
		_hangar_root.add_child(bl)
		_beacon_lights.append(bl)

	# Interactive Hangar Control Console Beacons (shared meshes/mats + shadowless pedestals + distance-culled Label3Ds!)
	_console_ring_mat = StandardMaterial3D.new()
	_console_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_console_ring_mat.albedo_color = Color(0.18, 0.88, 1.0, 0.85)
	_console_ring_mat.emission_enabled = true
	_console_ring_mat.emission = Color(0.18, 0.88, 1.0)
	_console_ring_mat.emission_energy_multiplier = 2.6
	_console_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var shared_ped_mesh := BoxMesh.new(); shared_ped_mesh.size = Vector3(1.3, 1.25, 0.75)
	var shared_ped_mat := StandardMaterial3D.new()
	shared_ped_mat.albedo_color = Color(0.14, 0.18, 0.25); shared_ped_mat.metallic = 0.72; shared_ped_mat.roughness = 0.34
	var shared_ring_mesh := TorusMesh.new(); shared_ring_mesh.inner_radius = 1.65; shared_ring_mesh.outer_radius = 1.90; shared_ring_mesh.rings = 24; shared_ring_mesh.ring_segments = 6
	_console_labels.clear()
	_console_positions.clear()

	for c_spec in [
		[CONTROL_CONSOLE_WEST, ">> KHO 5 XE DEKAMACHINE (LỐI CĂN CỨ) <<\n[E] MỞ CỬA KHO & PHÓNG 5 XE  ·  [C] HỢP THỂ 45M"],
		[CONTROL_CONSOLE_FRONT, ">> BẢNG ĐIỀU KHIỂN KHO 01–05 <<\n[5] MỞ/ĐÓNG CỬA KHO  ·  [C] HỢP THỂ  ·  [H] THU HỒI"],
	]:
		var cp: Vector3 = c_spec[0]
		var ped := MeshInstance3D.new()
		ped.mesh = shared_ped_mesh
		ped.position = cp + Vector3(0.0, 0.625, 0.0)
		ped.material_override = shared_ped_mat
		ped.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ped.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ped.visibility_range_end = 110.0
		add_child(ped)

		var ring := MeshInstance3D.new()
		ring.mesh = shared_ring_mesh
		ring.position = cp + Vector3(0.0, 0.08, 0.0)
		ring.material_override = _console_ring_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ring.visibility_range_end = 110.0
		add_child(ring)

		var lbl := Label3D.new()
		lbl.text = str(c_spec[1])
		lbl.position = cp + Vector3(0.0, 2.65, 0.0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font = GlbLoaderUtil.get_font(true)
		lbl.font_size = 34
		lbl.pixel_size = 0.0056
		lbl.modulate = Color(0.32, 0.94, 1.0)
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.02, 0.05, 0.10)
		lbl.visible = false
		add_child(lbl)
		_console_labels.append(lbl)
		_console_positions.append(cp)


func _build_5_vehicles() -> void:
	_squad_root = Node3D.new()
	_squad_root.name = "DekaMachines_5Squad_Root"
	add_child(_squad_root)

	var glb_v := GlbLoaderUtil.load_glb_scene(GLB_VEHICLES_PATH, false)
	if glb_v == null:
		push_error("DekaMachineHangarSystem: Failed to load %s" % GLB_VEHICLES_PATH)
		return

	_vehicles.clear()
	_veh_wheels.clear()
	_veh_steers.clear()
	_veh_rotors.clear()
	_veh_meshes.clear()
	_veh_shadow_proxies.clear()
	_veh_moving_meshes.clear()
	_veh_prev_pos.clear()
	_veh_start_pos.clear()
	_veh_start_yaw.clear()

	for i in range(5):
		var vname: String = VEHICLE_NAMES[i]
		var src := _find_node_recursive(glb_v, vname)
		var holder := Node3D.new()
		holder.name = "Veh_%02d_%s" % [i + 1, vname]
		_squad_root.add_child(holder)

		var orient := Node3D.new()
		orient.name = "Orient180"
		orient.rotation.y = PI # Maps Blender -Y Forward -> Godot -Z Forward cleanly!
		holder.add_child(orient)

		if src != null:
			if src.get_parent() != null:
				src.get_parent().remove_child(src)
			_clear_owner_recursive(src)
			src.position = Vector3.ZERO
			src.rotation = Vector3.ZERO
			orient.add_child(src)

		var w_list: Array[Node3D] = []
		var s_list: Array[Node3D] = []
		var r_list: Array[Node3D] = []
		_collect_vehicle_parts(orient, w_list, s_list, r_list)
		_veh_rotors.append_array(r_list)

		# Collect moving part names (wheels/steers/rotors) so static chassis merges cleanly by material + 1-draw shadow proxy!
		var moving_names: Array[String] = []
		for mn in w_list:
			moving_names.append(mn.name)
		for mn in s_list:
			moving_names.append(mn.name)
		for mn in r_list:
			moving_names.append(mn.name)
		GlbLoaderUtil.merge_static_meshes_by_material(orient, PackedStringArray(moving_names))
		var sproxy := GlbLoaderUtil.build_merged_shadow_proxy(orient, moving_names)
		if sproxy != null:
			_veh_shadow_proxies.append(sproxy)
			var mv_seen := {}
			for mn_list in [w_list, s_list, r_list]:
				for mn in mn_list:
					for mmi in GlbLoaderUtil.find_all_meshes(mn):
						var iid := mmi.get_instance_id()
						if not mv_seen.has(iid):
							mv_seen[iid] = true
							_veh_moving_meshes.append(mmi)
		else:
			for mmi in GlbLoaderUtil.find_all_meshes(orient):
				_veh_moving_meshes.append(mmi)

		_vehicles.append(holder)
		_veh_wheels.append(w_list)
		_veh_steers.append(s_list)
		_veh_prev_pos.append(Vector3.ZERO)
		_veh_start_pos.append(Vector3.ZERO)
		_veh_start_yaw.append(0.0)

	glb_v.queue_free()
	var tot_w := 0
	for wl in _veh_wheels:
		tot_w += (wl as Array).size()
		# Crisp visibility range for small rotating wheels beyond 380m (begin=0, end=380 -> fixes inverted cull bounds!)
		for wn in (wl as Array):
			GlbLoaderUtil.apply_visibility_range(wn as Node, 0.0, 380.0)
	GlbLoaderUtil.disable_gi_recursive(self)
	print("DEKAMACHINE_5BAY_HANGAR_OK: bays=5 vehicles=%d wheels=%d rotors=%d" % [_vehicles.size(), tot_w, _veh_rotors.size()])


func _clear_owner_recursive(n: Node) -> void:
	n.owner = null
	for c in n.get_children():
		_clear_owner_recursive(c)


func _collect_vehicle_parts(n: Node, wheels: Array[Node3D], steers: Array[Node3D], rotors: Array[Node3D]) -> void:
	if n is MeshInstance3D:
		_veh_meshes.append(n as MeshInstance3D)
	if n is Node3D:
		var nm := n.name
		if nm.begins_with("Wheel_"):
			wheels.append(n as Node3D)
		elif nm.begins_with("Steer_"):
			steers.append(n as Node3D)
		elif nm.begins_with("Rotor_"):
			rotors.append(n as Node3D)
	for c in n.get_children():
		_collect_vehicle_parts(c, wheels, steers, rotors)


func _build_cameras() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "Squad_CamPivot"
	add_child(_cam_pivot)

	_cam_3p = Camera3D.new()
	_cam_3p.name = "Squad_Cam3P"
	_cam_3p.fov = 58.0
	_cam_3p.near = 0.4
	_cam_3p.far = 3600.0
	_cam_pivot.add_child(_cam_3p)

	_cam_1p = Camera3D.new()
	_cam_1p.name = "Squad_Cam1P_PatStriker"
	_cam_1p.fov = 68.0
	_cam_1p.near = 0.25
	_cam_1p.far = 3600.0
	add_child(_cam_1p)

	_cam_cinema = Camera3D.new()
	_cam_cinema.name = "Squad_CamCinema"
	_cam_cinema.fov = 54.0
	_cam_cinema.near = 0.4
	_cam_cinema.far = 3600.0
	add_child(_cam_cinema)


func _build_gattai_vfx() -> void:
	_fx_root = Node3D.new()
	_fx_root.name = "Gattai_VFX"
	_fx_root.visible = false
	add_child(_fx_root)

	_gattai_sphere = MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 24; sm.rings = 12
	_gattai_sphere.mesh = sm
	var mat_s := StandardMaterial3D.new()
	mat_s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_s.albedo_color = Color(1.0, 0.90, 0.36, 0.72)
	mat_s.emission_enabled = true; mat_s.emission = Color(1.0, 0.86, 0.24); mat_s.emission_energy_multiplier = 6.5
	mat_s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_s.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_gattai_sphere.material_override = mat_s
	_gattai_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_root.add_child(_gattai_sphere)

	_gattai_ring = MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.78; tm.outer_radius = 1.0; tm.rings = 32; tm.ring_segments = 8
	_gattai_ring.mesh = tm
	var mat_r := StandardMaterial3D.new()
	mat_r.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_r.albedo_color = Color(0.24, 0.92, 1.0, 0.85)
	mat_r.emission_enabled = true; mat_r.emission = Color(0.24, 0.92, 1.0); mat_r.emission_energy_multiplier = 5.2
	mat_r.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_r.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_r.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_gattai_ring.material_override = mat_r
	_gattai_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_root.add_child(_gattai_ring)

	_gattai_light = OmniLight3D.new()
	_gattai_light.light_color = Color(1.0, 0.84, 0.30)
	_gattai_light.light_energy = 0.0
	_gattai_light.visible = false
	_gattai_light.omni_range = 95.0
	_gattai_light.shadow_enabled = false
	_fx_root.add_child(_gattai_light)


func _find_node_recursive(n: Node, target: String) -> Node3D:
	if n is Node3D and n.name == target:
		return n as Node3D
	for c in n.get_children():
		var r := _find_node_recursive(c, target)
		if r != null:
			return r
	return null


func get_bay_park_world_pos(idx: int) -> Vector3:
	return HANGAR_WORLD_POS + Vector3(BAY_LOCAL_XS[idx], 0.0, 1.2)


func get_bay_apron_world_pos(idx: int) -> Vector3:
	return HANGAR_WORLD_POS + Vector3(BAY_LOCAL_XS[idx], 0.0, -34.0)


func get_deployed_formation_pos(idx: int, lead_pos: Vector3, lead_yaw: float) -> Vector3:
	var off: Vector3 = FORMATION_OFFSETS[idx].rotated(Vector3.UP, lead_yaw)
	return lead_pos + off


func _set_door_open(idx: int, ratio: float) -> void:
	var r := clampf(ratio, 0.0, 1.0)
	_door_open_01[idx] = r
	if idx < _door_nodes.size() and _door_nodes[idx] != null:
		# Smooth vertical slide UP +8.10m cleanly INSIDE the hollow armored attic door pocket!
		_door_nodes[idx].position.y = _door_base_y[idx] + r * 8.10
	if idx < _door_colliders.size() and _door_colliders[idx] != null:
		_door_colliders[idx].disabled = (r > 0.38)
	if idx < _door_occluders.size() and _door_occluders[idx] != null:
		_door_occluders[idx].visible = (r < 0.02)


func _set_vehicles_shadow_enabled(on: bool) -> void:
	if _veh_shadows_on == on:
		return
	_veh_shadows_on = on
	for sp in _veh_shadow_proxies:
		if is_instance_valid(sp):
			sp.visible = on
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in _veh_moving_meshes:
		if is_instance_valid(mi):
			mi.cast_shadow = mode


func _snap_docked_in_hangar(silent: bool = false) -> void:
	state = State.DOCKED_IN_HANGAR
	is_piloted_squad = false
	lead_speed_mps = 0.0
	speed_kmh = 0.0
	_pending_combine_after_launch = false
	_pending_pilot_after_launch = false
	_pending_recall_after_split = false
	_fx_root.visible = false
	_squad_root.visible = false # Doors 01..05 sealed shut -> auto-culls 5 hidden vehicles until player enters Hangar airlock or opens doors!
	for i in range(5):
		_set_door_open(i, 0.0)
		if i < _vehicles.size():
			var p := get_bay_park_world_pos(i)
			_vehicles[i].global_position = p
			_vehicles[i].rotation = Vector3.ZERO
			_vehicles[i].scale = Vector3.ONE
			_veh_prev_pos[i] = p
	if not silent:
		state_changed.emit(state, get_state_short_label())


func snap_deployed_squad_qa(lead_world_pos: Vector3 = Vector3(56.0, 0.0, -24.0), lead_yaw: float = 0.0, doors_open: bool = true) -> void:
	## Deterministic QA helper: places all 5 wheeled DekaMachines outside on open plaza with open doors!
	state = State.SQUAD_5_VEHICLES
	_squad_root.visible = true
	_fx_root.visible = false
	for i in range(5):
		_set_door_open(i, 1.0 if doors_open else 0.0)
		if i < _vehicles.size():
			var p := get_deployed_formation_pos(i, lead_world_pos, lead_yaw)
			_vehicles[i].global_position = p
			_vehicles[i].rotation = Vector3(0.0, lead_yaw, 0.0)
			_vehicles[i].scale = Vector3.ONE
			_veh_prev_pos[i] = p
	state_changed.emit(state, get_state_short_label())


func snap_combined_qa() -> void:
	## Deterministic QA helper: marks 5 vehicles cleanly combined into 45m Dekaranger Robo (doors open!)
	state = State.COMBINED_ROBO_45M
	is_piloted_squad = false
	_squad_root.visible = false
	_fx_root.visible = false
	for i in range(5):
		_set_door_open(i, 1.0)
	state_changed.emit(state, get_state_short_label())


func set_observer_world_pos(obs_pos: Vector3) -> void:
	## Pass 18 Zero-Visual-Loss Closed-Bay & Console Culling:
	## - Tight vault bounds (`Z > 14.3` behind blast doors at Z=14.5 + 4.5m airlock approaches) -> -164 draws on front apron!
	## - Disables CSM shadow casting on parked vehicles inside roofed vault (no sunlight enters!); auto re-enables outdoors!
	## - Distance-culls console Label3Ds beyond 24m.
	for ci in _console_labels.size():
		var show_c := obs_pos.distance_squared_to(_console_positions[ci]) < 576.0
		if _console_labels[ci].visible != show_c:
			_console_labels[ci].visible = show_c
	_console_ring_near = obs_pos.distance_squared_to(HANGAR_WORLD_POS) < 9000.0
	if _squad_root == null:
		return
	if state == State.DOCKED_IN_HANGAR:
		var inside_vault := (obs_pos.x > 29.0 and obs_pos.x < 83.0 and obs_pos.z > 14.3 and obs_pos.z < 38.5)
		var near_west_airlock := Vector2(obs_pos.x - 29.4, obs_pos.z - 25.0).length_squared() < 20.25
		var near_east_airlock := Vector2(obs_pos.x - 82.6, obs_pos.z - 25.0).length_squared() < 20.25
		var show_v := inside_vault or near_west_airlock or near_east_airlock
		if _squad_root.visible != show_v:
			_squad_root.visible = show_v
		_set_vehicles_shadow_enabled(false)
	elif state == State.COMBINED_ROBO_45M:
		if _squad_root.visible:
			_squad_root.visible = false
	else:
		if not _squad_root.visible:
			_squad_root.visible = true
		_set_vehicles_shadow_enabled(true)


func get_lead_vehicle_pos() -> Vector3:
	if not _vehicles.is_empty():
		return _vehicles[0].global_position
	return HANGAR_WORLD_POS + Vector3(0.0, 0.0, -24.0)


func get_lead_vehicle_yaw() -> float:
	if not _vehicles.is_empty():
		return _vehicles[0].rotation.y
	return 0.0


func get_vehicle_world_positions() -> Array[Vector3]:
	var res: Array[Vector3] = []
	for v in _vehicles:
		res.append(v.global_position)
	return res


func is_player_near_control_console(p: Vector3) -> bool:
	return p.distance_to(CONTROL_CONSOLE_WEST) < 4.5 or p.distance_to(CONTROL_CONSOLE_FRONT) < 4.8


func is_player_near_deployed_vehicle(p: Vector3) -> bool:
	if state != State.SQUAD_5_VEHICLES:
		return false
	for v in _vehicles:
		if Vector2(p.x - v.global_position.x, p.z - v.global_position.z).length() < 11.5:
			return true
	return false


func is_busy_transitioning() -> bool:
	return state == State.LAUNCHING or state == State.COMBINING_GATTAI or state == State.SPLITTING or state == State.RECALLING_TO_HANGAR


func are_all_doors_open() -> bool:
	for r in _door_open_01:
		if r < 0.85:
			return false
	return true


func get_state_short_label() -> String:
	match state:
		State.DOCKED_IN_HANGAR:    return "KHO 01–05 ĐÓNG"
		State.LAUNCHING:           return "ĐANG MỞ CỬA PHÓNG 5 XE"
		State.SQUAD_5_VEHICLES:    return "5 XE XUẤT KÍCH"
		State.COMBINING_GATTAI:    return "ĐANG HỢP THỂ GATTAI!"
		State.COMBINED_ROBO_45M:   return "ROBO 45M HỢP THỂ"
		State.SPLITTING:           return "ĐANG TÁCH 5 XE!"
		State.RECALLING_TO_HANGAR: return "THU HỒI VÀO KHO 01–05"
	return "S.P.D. HANGAR"


func request_open_hangar_and_launch(auto_pilot_squad: bool = false, auto_combine: bool = false, auto_pilot_robo: bool = false) -> bool:
	## Step 1 -> Step 2: Opens all 5 armored blast doors (`01..05`) & rolls out the 5 wheeled DekaMachines onto the plaza!
	if state == State.LAUNCHING:
		_pending_combine_after_launch = _pending_combine_after_launch or auto_combine
		_pending_pilot_after_combine = _pending_pilot_after_combine or auto_pilot_robo
		return true
	if state == State.SQUAD_5_VEHICLES:
		if auto_combine:
			return request_combine_gattai(auto_pilot_robo)
		return true
	if state == State.COMBINED_ROBO_45M:
		return false
	if state != State.DOCKED_IN_HANGAR:
		return false

	state = State.LAUNCHING
	_state_t = 0.0
	_pending_pilot_after_launch = auto_pilot_squad
	_pending_combine_after_launch = auto_combine
	_pending_pilot_after_combine = auto_pilot_robo
	_squad_root.visible = true
	for i in range(5):
		_veh_start_pos[i] = _vehicles[i].global_position
		_veh_start_yaw[i] = _vehicles[i].rotation.y
		_veh_prev_pos[i] = _vehicles[i].global_position

	if sfx != null:
		sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.0, 0.92)
		sfx.play_sfx("spd_siren", -3.0, 0.0)
	voice_line_triggered.emit(
		"KHO CĂN CỨ DEKAMACHINE 01–05",
		"MỞ CỬA THÉP KHO CĂN CỨ 01–05! PHÓNG 5 XE DEKAMACHINE RA ĐƯỜNG BĂNG!" + (" (Tự động Hợp Thể 45m sau khi xuất kích!)" if auto_combine else " Bấm [4] Lái Đội 5 Xe hoặc [C] Hợp Thể Dekaranger Robo 45m!"),
		4.6
	)
	state_changed.emit(state, get_state_short_label())
	return true


func request_combine_gattai(auto_pilot_robo: bool = true) -> bool:
	## Step 2 -> Step 3: Film-Accurate Gattai! STRICT RULE: If doors are closed (DOCKED_IN_HANGAR),
	## MUST open the 5 Hangar Doors & launch the 5 vehicles outside FIRST before combining!
	if state == State.DOCKED_IN_HANGAR:
		voice_line_triggered.emit(
			"QUY TRÌNH HỢP THỂ S.P.D.",
			"5 Xe DekaMachine đang khóa trong Kho 01–05! Đang MỞ CỬA KHO & phóng 5 xe ra sân trước khi Hợp Thể Dekaranger Robo 45m!",
			4.4
		)
		return request_open_hangar_and_launch(false, true, auto_pilot_robo)
	if state == State.LAUNCHING:
		_pending_combine_after_launch = true
		_pending_pilot_after_combine = auto_pilot_robo
		return true
	if state != State.SQUAD_5_VEHICLES:
		return false

	state = State.COMBINING_GATTAI
	_state_t = 0.0
	is_piloted_squad = false
	_pending_pilot_after_combine = auto_pilot_robo
	_gattai_flash_played = false
	_gattai_lock_played = false

	_combine_center = get_lead_vehicle_pos()
	_combine_center.y = 0.0
	_combine_yaw = get_lead_vehicle_yaw()
	for i in range(5):
		_veh_start_pos[i] = _vehicles[i].global_position
		_veh_start_yaw[i] = _vehicles[i].rotation.y
		_veh_prev_pos[i] = _vehicles[i].global_position

	_fx_root.visible = true
	_fx_root.global_position = _combine_center + Vector3(0.0, 22.0, 0.0)
	_gattai_sphere.scale = Vector3.ONE * 0.5
	_gattai_ring.position = Vector3(0.0, -21.5, 0.0)
	_gattai_ring.scale = Vector3.ONE * 2.0
	_gattai_light.light_energy = 2.0
	_gattai_light.visible = true

	if sfx != null:
		sfx.play_mecha_sfx("mecha_hydraulic", -1.5, 0.0, 1.05)
		sfx.play_sfx("hq_cockpit_chime", -1.0, 0.0)
	voice_line_triggered.emit(
		"TOKUSOU GATTAI!! (HỢP THỂ 5 XE)",
		"ĐỘI HÌNH 5 DEKAMACHINE HỢP THỂ!! #01 PATSTRIKER · #02 PATGYROR · #03 PATRAILER · #04 PATARMOR · #05 PATSIGNALER → DEKARANGER ROBO 45M!!",
		4.5
	)
	state_changed.emit(state, get_state_short_label())
	return true


func request_split_from_robo(robo_world_pos: Vector3, robo_world_yaw: float, auto_pilot_squad: bool = true, recall_after: bool = false) -> bool:
	## Step 3 -> Step 2: Splits 45.0m Dekaranger Robo back into the 5 wheeled DekaMachines in V-formation!
	if state != State.COMBINED_ROBO_45M:
		return false
	state = State.SPLITTING
	_state_t = 0.0
	_combine_center = Vector3(robo_world_pos.x, 0.0, robo_world_pos.z)
	_combine_yaw = robo_world_yaw
	_pending_pilot_after_launch = auto_pilot_squad and (not recall_after)
	_pending_recall_after_split = recall_after

	_squad_root.visible = true
	_fx_root.visible = true
	_fx_root.global_position = _combine_center + Vector3(0.0, 20.0, 0.0)
	# Start vehicles at their combined component heights before landing smoothly onto wheels!
	var split_starts := [
		Vector3(0.0, 28.0, 0.0),
		Vector3(6.5, 9.0, 0.0),
		Vector3(-6.5, 9.0, 0.0),
		Vector3(12.5, 34.0, 0.0),
		Vector3(-12.5, 34.0, 0.0),
	]
	for i in range(5):
		var sp: Vector3 = _combine_center + split_starts[i].rotated(Vector3.UP, _combine_yaw)
		_vehicles[i].global_position = sp
		_vehicles[i].rotation = Vector3(0.0, _combine_yaw, 0.0)
		_veh_start_pos[i] = sp
		_veh_prev_pos[i] = sp

	if sfx != null:
		sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.0, 1.08)
		sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.0, 1.15)
	voice_line_triggered.emit(
		"TÁCH HỢP THỂ (DEKAMACHINE SEPARATION)",
		"Đang tách Dekaranger Robo 45m về đội hình 5 xe bánh lăn DekaMachine!" + (" (Tự động chạy về Kho 01–05 & đóng cửa!)" if recall_after else " Bấm [WASD] lái đội 5 xe, [H] Thu hồi về Kho, hoặc [C] Hợp thể lại!"),
		4.2
	)
	state_changed.emit(state, get_state_short_label())
	return true


func request_recall_to_hangar() -> bool:
	## Step 2 -> Step 1: Drives all 5 wheeled DekaMachines cleanly back into Bays 01..05 & seals all 5 blast doors shut!
	if state == State.DOCKED_IN_HANGAR:
		voice_line_triggered.emit("KHO CĂN CỨ 01–05", "Cả 5 xe DekaMachine đã nằm gọn bên trong Kho Căn Cứ (cửa đóng kín)! Bấm [5] để Mở Cửa & Xuất Kích!", 3.2)
		return false
	if state != State.SQUAD_5_VEHICLES:
		return false

	state = State.RECALLING_TO_HANGAR
	_state_t = 0.0
	is_piloted_squad = false
	lead_speed_mps = 0.0
	speed_kmh = 0.0
	for i in range(5):
		_veh_recall_phase[i] = 0
		_veh_prev_pos[i] = _vehicles[i].global_position

	if sfx != null:
		sfx.play_sfx("hq_radar_ping", -2.5, 0.0, 1.05)
		sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.0, 0.88)
	voice_line_triggered.emit(
		"THU HỒI KHO CĂN CỨ 01–05",
		"5 Xe DekaMachine đang lăn bánh quay về đúng 5 khoang Bay 01–05 và đóng kín cửa thép bảo vệ!",
		4.2
	)
	state_changed.emit(state, get_state_short_label())
	return true


func set_squad_piloted(active: bool) -> void:
	is_piloted_squad = active and (state == State.SQUAD_5_VEHICLES)
	if is_piloted_squad:
		cam_yaw = get_lead_vehicle_yaw()
		_activate_camera()


func toggle_camera_view() -> void:
	is_first_person = not is_first_person
	if is_piloted_squad:
		_activate_camera()


func _activate_camera() -> void:
	if is_busy_transitioning():
		_cam_cinema.make_current()
	elif is_piloted_squad:
		if is_first_person:
			_cam_1p.make_current()
		else:
			_cam_3p.make_current()


func get_active_camera() -> Camera3D:
	if is_busy_transitioning():
		return _cam_cinema
	return _cam_1p if is_first_person else _cam_3p


func handle_mouse_look(rel: Vector2) -> void:
	if not is_piloted_squad:
		return
	cam_yaw -= rel.x * 0.0030
	cam_pitch = clampf(cam_pitch - rel.y * 0.0024, deg_to_rad(-6.0), deg_to_rad(42.0))


func handle_mouse_zoom(step: float) -> void:
	if not is_piloted_squad:
		return
	cam_dist = clampf(cam_dist + step * 3.5, 18.0, 68.0)


func _spin_vehicle_wheels_and_rotors(idx: int, delta: float, steer_angle: float = 0.0, rotor_boost: float = 1.0) -> void:
	if idx >= _vehicles.size():
		return
	var v := _vehicles[idx]
	var dp := v.global_position - _veh_prev_pos[idx]
	_veh_prev_pos[idx] = v.global_position
	var fwd := -v.global_transform.basis.z
	var signed_dist := Vector2(dp.x, dp.z).dot(Vector2(fwd.x, fwd.z))
	var r: float = maxf(0.5, WHEEL_RADII[idx])
	var d_theta := signed_dist / r

	var w_list: Array = _veh_wheels[idx]
	for w in w_list:
		# Under Orient180 (rotation.y = PI), Blender +X axle is inverted -> +d_theta rolls forward cleanly!
		(w as Node3D).rotation.x += d_theta

	var s_list: Array = _veh_steers[idx]
	for s in s_list:
		(s as Node3D).rotation.y = lerpf((s as Node3D).rotation.y, steer_angle, minf(1.0, delta * 9.0))

	if idx == 1: # DM02_PatGyror twin counter-rotating VTOL rotors!
		var spin_spd := (14.5 if state != State.DOCKED_IN_HANGAR else 0.0) * rotor_boost
		for ri in _veh_rotors.size():
			var sgn := 1.0 if (ri % 2 == 0) else -1.0
			_veh_rotors[ri].rotation.y += sgn * spin_spd * delta


func _physics_process(delta: float) -> void:
	_time += delta
	# Pulse scramble beacons during active launch/recall or alert
	var beacon_on := (state == State.LAUNCHING or state == State.RECALLING_TO_HANGAR or alert_active)
	if beacon_on or _beacons_active_cache:
		_beacons_active_cache = beacon_on
		var b_en := (3.5 + 3.0 * sin(_time * 12.0)) if beacon_on else 0.0
		for bl in _beacon_lights:
			if bl.visible != beacon_on:
				bl.visible = beacon_on
			if beacon_on:
				bl.light_energy = b_en

	if _console_ring_near and _console_ring_mat != null:
		_console_ring_mat.emission_energy_multiplier = 2.0 + 0.85 * sin(_time * 4.2)

	if state == State.DOCKED_IN_HANGAR or state == State.COMBINED_ROBO_45M:
		speed_kmh = 0.0
		return

	match state:
		State.LAUNCHING:
			_step_launching(delta)
		State.SQUAD_5_VEHICLES:
			_step_squad_driving(delta)
		State.COMBINING_GATTAI:
			_step_combining_gattai(delta)
		State.SPLITTING:
			_step_splitting(delta)
		State.RECALLING_TO_HANGAR:
			_step_recalling(delta)


func _step_launching(delta: float) -> void:
	_state_t += delta
	# Phase 1: Staggered armored blast door lift (0.0 .. 1.9s)
	for i in range(5):
		var dt_i := clampf((_state_t - float(i) * 0.14) / 1.25, 0.0, 1.0)
		var smooth_d := dt_i * dt_i * (3.0 - 2.0 * dt_i)
		_set_door_open(i, smooth_d)

	# Phase 2: 5 DekaMachines roll smoothly out of Bays 01..05 onto the launch plaza in V-formation!
	var deploy_lead := HANGAR_WORLD_POS + Vector3(0.0, 0.0, -52.0) # World (56, 0, -26) — wide-open East Hub Apron!
	var all_done := true
	for i in range(5):
		var start_t := 1.15 + float(i) * 0.16
		var move_u := clampf((_state_t - start_t) / 2.75, 0.0, 1.0)
		if move_u < 1.0:
			all_done = false
		var ease_u := move_u * move_u * (3.0 - 2.0 * move_u)
		var p_bay := get_bay_park_world_pos(i)
		var p_apron := HANGAR_WORLD_POS + Vector3(BAY_LOCAL_XS[i], 0.0, -20.0)
		var p_dst := get_deployed_formation_pos(i, deploy_lead, 0.0)
		# Smooth quadratic Bezier from bay -> straight out through door opening -> V-formation!
		var p_cur: Vector3
		if ease_u < 0.55:
			p_cur = p_bay.lerp(p_apron, ease_u / 0.55)
		else:
			var u2 := (ease_u - 0.55) / 0.45
			var s2 := u2 * u2 * (3.0 - 2.0 * u2)
			p_cur = p_apron.lerp(p_dst, s2)
		var prev := _vehicles[i].global_position
		_vehicles[i].global_position = p_cur
		var d2 := Vector2(p_cur.x - prev.x, p_cur.z - prev.z)
		var steer_a := 0.0
		if d2.length() > 0.02:
			var tgt_yaw := atan2(-d2.x, -d2.y)
			var dyaw := wrapf(tgt_yaw - _vehicles[i].rotation.y, -PI, PI)
			steer_a = clampf(dyaw * 2.2, -0.45, 0.45)
			_vehicles[i].rotation.y = lerp_angle(_vehicles[i].rotation.y, tgt_yaw, minf(1.0, delta * 7.0))
		else:
			_vehicles[i].rotation.y = lerp_angle(_vehicles[i].rotation.y, 0.0, minf(1.0, delta * 6.0))
		_spin_vehicle_wheels_and_rotors(i, delta, steer_a, 1.2)

	# Cinematic sweeping launch camera watching all 5 bays open & vehicles roll out!
	var cam_u := clampf(_state_t / 4.4, 0.0, 1.0)
	var cam_p := HANGAR_WORLD_POS + Vector3(lerpf(-36.0, 32.0, cam_u), lerpf(14.5, 22.0, cam_u), lerpf(-44.0, -68.0, cam_u))
	_cam_cinema.global_position = cam_p
	_cam_cinema.look_at(HANGAR_WORLD_POS + Vector3(0.0, 5.5, lerpf(-6.0, -28.0, cam_u)), Vector3.UP)

	if all_done and _state_t >= 4.55:
		for i in range(5):
			_vehicles[i].rotation.y = 0.0
		state = State.SQUAD_5_VEHICLES
		state_changed.emit(state, get_state_short_label())
		if _pending_combine_after_launch:
			var want_pilot_r := _pending_pilot_after_combine
			_pending_combine_after_launch = false
			request_combine_gattai(want_pilot_r)
		else:
			var want_pilot_s := _pending_pilot_after_launch
			_pending_pilot_after_launch = false
			launch_completed.emit(want_pilot_s)
			voice_line_triggered.emit(
				"ĐỘI HÌNH 5 DEKAMACHINE ĐÃ XUẤT KÍCH!",
				"5 Xe bánh lăn đã ra khỏi Kho Căn Cứ! Bấm [WASD+Shift] lái PatStriker #01 cùng 4 xe hộ tống · [C] HỢP THỂ 45M · [H] Thu hồi về Kho!",
				4.8
			)


func _step_squad_driving(delta: float) -> void:
	if _vehicles.is_empty():
		return
	var lead := _vehicles[0]
	if is_piloted_squad:
		var throttle := 0.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): throttle += 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): throttle -= 1.0
		var steer_in := 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): steer_in += 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): steer_in -= 1.0
		var turbo := Input.is_key_pressed(KEY_SHIFT)
		var brake := Input.is_key_pressed(KEY_SPACE)

		var max_spd := 41.0 if turbo else 26.0 # ~148 km/h turbo / ~94 km/h patrol!
		var tgt_spd := 0.0 if brake else (throttle * max_spd)
		var accel := 34.0 if brake else (22.0 if absf(throttle) > 0.1 else 14.0)
		lead_speed_mps = move_toward(lead_speed_mps, tgt_spd, accel * delta)
		lead_steer_rad = lerpf(lead_steer_rad, steer_in * 0.46, minf(1.0, delta * 9.5))

		if absf(lead_speed_mps) > 0.3:
			var turn_dir := 1.0 if lead_speed_mps >= 0.0 else -1.0
			var spd_factor := clampf(absf(lead_speed_mps) / 14.0, 0.35, 1.15)
			lead.rotation.y += lead_steer_rad * 2.15 * spd_factor * turn_dir * delta

		var fwd := -lead.global_transform.basis.z
		var next_p := lead.global_position + fwd * (lead_speed_mps * delta)
		# Keep safely inside Megalo City driveable world bounds and outside DekaBase HQ footprint!
		next_p.x = clampf(next_p.x, -560.0, 240.0)
		next_p.z = clampf(next_p.z, -620.0, 140.0)
		next_p.y = 0.0
		# Soft push outside DekaBase HQ solid base (X in [-27, +27], Z in [+2, +49])
		if absf(next_p.x) < 28.0 and next_p.z > 1.0 and next_p.z < 50.0:
			next_p = lead.global_position
			lead_speed_mps *= 0.2
		lead.global_position = next_p
		speed_kmh = absf(lead_speed_mps) * 3.6
		_spin_vehicle_wheels_and_rotors(0, delta, lead_steer_rad, 1.0)

		# Update Squad Cameras smoothly
		cam_yaw = lerp_angle(cam_yaw, lead.rotation.y, minf(1.0, delta * 3.4))
		var pivot_t := lead.global_position + Vector3(0.0, 6.0, 0.0)
		_cam_pivot.global_position = _cam_pivot.global_position.lerp(pivot_t, minf(1.0, delta * 10.0)) if _cam_pivot.global_position.length() > 0.1 else pivot_t
		var c_off := Vector3(0.0, sin(cam_pitch) * cam_dist, cos(cam_pitch) * cam_dist).rotated(Vector3.UP, cam_yaw)
		_cam_3p.global_position = _cam_pivot.global_position + c_off
		_cam_3p.look_at(_cam_pivot.global_position + fwd * 8.0, Vector3.UP)

		_cam_1p.global_position = lead.global_position + Vector3(0.0, 4.35, 0.0) + fwd * 2.2
		_cam_1p.rotation = Vector3(deg_to_rad(-3.0), lead.rotation.y, 0.0)
	else:
		lead_speed_mps = move_toward(lead_speed_mps, 0.0, 20.0 * delta)
		speed_kmh = absf(lead_speed_mps) * 3.6
		_spin_vehicle_wheels_and_rotors(0, delta, 0.0, 0.6)

	# Escort Vehicles #02..#05 autonomously follow PatStriker #01 in crisp V-Formation on real spinning wheels!
	for i in range(1, 5):
		var v := _vehicles[i]
		var tgt_p := get_deployed_formation_pos(i, lead.global_position, lead.rotation.y)
		var to_t := Vector2(tgt_p.x - v.global_position.x, tgt_p.z - v.global_position.z)
		var dist := to_t.length()
		var steer_a := 0.0
		if dist > 0.45:
			var step_spd := clampf(dist * 2.6 + absf(lead_speed_mps) * 0.72, 6.0, 46.0)
			var move_d := minf(dist, step_spd * delta)
			var dir2 := to_t / dist
			v.global_position.x += dir2.x * move_d
			v.global_position.z += dir2.y * move_d
			var tgt_yaw := atan2(-dir2.x, -dir2.y) if dist > 2.2 else lead.rotation.y
			var dyaw := wrapf(tgt_yaw - v.rotation.y, -PI, PI)
			steer_a = clampf(dyaw * 2.0, -0.42, 0.42)
			v.rotation.y = lerp_angle(v.rotation.y, tgt_yaw, minf(1.0, delta * 6.5))
		else:
			v.rotation.y = lerp_angle(v.rotation.y, lead.rotation.y, minf(1.0, delta * 5.0))
		# DM02 PatGyror rises gracefully into low VTOL ground-effect hover at high speed, settles onto wheels when stopped!
		if i == 1:
			var want_y := (1.15 + 0.18 * sin(_time * 4.0)) if speed_kmh > 38.0 else 0.0
			v.global_position.y = lerpf(v.global_position.y, want_y, minf(1.0, delta * 4.5))
		else:
			v.global_position.y = 0.0
		_spin_vehicle_wheels_and_rotors(i, delta, steer_a, 1.35 if speed_kmh > 38.0 else 0.75)


func _step_combining_gattai(delta: float) -> void:
	_state_t += delta
	var u := clampf(_state_t / 3.15, 0.0, 1.0)

	# Canonical 5-Component Gattai target positions (Toei exact mapping!)
	# 0=PatStriker(Torso/Head), 1=PatGyror(Left Leg), 2=PatRailer(Right Leg), 3=PatArmor(Right Arm), 4=PatSignaler(Left Arm)
	var gattai_local := [
		Vector3(0.0, 29.5, 0.0),
		Vector3(5.2, 9.5, 0.0),
		Vector3(-5.2, 9.5, 0.0),
		Vector3(-12.5, 34.0, 0.0),
		Vector3(12.5, 34.0, 0.0),
	]
	var gattai_rot_deg := [
		Vector3(72.0, 0.0, 0.0),
		Vector3(90.0, 0.0, 0.0),
		Vector3(90.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 78.0),
		Vector3(0.0, 0.0, -78.0),
	]

	for i in range(5):
		var v := _vehicles[i]
		if u < 0.38:
			# Phase 1: High-speed wheel convergence toward assembly point!
			var p1 := u / 0.38
			var e1 := p1 * p1 * (3.0 - 2.0 * p1)
			var mid_off: Vector3 = (FORMATION_OFFSETS[i] as Vector3) * 0.38
			var p_mid: Vector3 = _combine_center + mid_off.rotated(Vector3.UP, _combine_yaw)
			v.global_position = _veh_start_pos[i].lerp(p_mid, e1)
			v.rotation = Vector3(0.0, lerp_angle(_veh_start_yaw[i], _combine_yaw, e1), 0.0)
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.8)
		else:
			# Phase 2: Rocket leap & mechanical lock into Dekaranger Robo silhouette!
			var p2 := clampf((u - 0.38) / 0.44, 0.0, 1.0)
			var e2 := p2 * p2 * (3.0 - 2.0 * p2)
			var mid_off: Vector3 = (FORMATION_OFFSETS[i] as Vector3) * 0.38
			var p_mid: Vector3 = _combine_center + mid_off.rotated(Vector3.UP, _combine_yaw)
			var p_lock: Vector3 = _combine_center + (gattai_local[i] as Vector3).rotated(Vector3.UP, _combine_yaw)
			var pos_i: Vector3 = p_mid.lerp(p_lock, e2)
			pos_i.y += sin(p2 * PI) * 8.0
			v.global_position = pos_i
			var rd: Vector3 = (gattai_rot_deg[i] as Vector3) * e2
			v.rotation = Vector3(deg_to_rad(rd.x), _combine_yaw + deg_to_rad(rd.y), deg_to_rad(rd.z))
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 2.2)

	if u >= 0.72 and not _gattai_lock_played:
		_gattai_lock_played = true
		if sfx != null:
			sfx.play_mecha_sfx("mecha_step", 0.5, 0.0, 0.85)
		ground_quake_impulse.emit(_combine_center, 0.75)

	# Golden Tokusatsu Gattai Flash Burst at climax (0.78..1.0)!
	_gattai_ring.scale = Vector3.ONE * (4.0 + u * 26.0)
	_gattai_ring.rotation.y += delta * 4.5
	if u >= 0.78:
		var fu := (u - 0.78) / 0.22
		if not _gattai_flash_played:
			_gattai_flash_played = true
			if sfx != null:
				sfx.play_mecha_sfx("explosion_giant", -3.0, 0.0, 1.25)
			ground_quake_impulse.emit(_combine_center, 1.0)
		var sc := lerpf(4.0, 32.0, sin(fu * PI))
		_gattai_sphere.scale = Vector3.ONE * maxf(0.5, sc)
		_gattai_light.light_energy = 14.0 * sin(fu * PI)
		_gattai_light.visible = (_gattai_light.light_energy > 0.01)
	else:
		_gattai_sphere.scale = Vector3.ONE * (1.2 + u * 6.5)
		_gattai_light.light_energy = 2.0 + u * 5.0
		_gattai_light.visible = true

	# Sweeping heroic low-angle Tokusatsu Gattai camera!
	var ang := _combine_yaw + lerpf(-0.95, 0.55, u)
	var dist_c := lerpf(62.0, 74.0, u)
	_cam_cinema.global_position = _combine_center + Vector3(sin(ang) * dist_c, lerpf(14.0, 28.0, u), cos(ang) * dist_c)
	_cam_cinema.look_at(_combine_center + Vector3(0.0, lerpf(12.0, 26.0, u), 0.0), Vector3.UP)

	if u >= 1.0:
		state = State.COMBINED_ROBO_45M
		_squad_root.visible = false
		_fx_root.visible = false
		_gattai_light.light_energy = 0.0
		_gattai_light.visible = false
		for i in range(5):
			_vehicles[i].rotation = Vector3.ZERO
		state_changed.emit(state, get_state_short_label())
		gattai_completed.emit(_combine_center, _combine_yaw, _pending_pilot_after_combine)


func _step_splitting(delta: float) -> void:
	_state_t += delta
	var u := clampf(_state_t / 1.55, 0.0, 1.0)
	var eu := u * u * (3.0 - 2.0 * u)

	for i in range(5):
		var dst := get_deployed_formation_pos(i, _combine_center, _combine_yaw)
		var p := _veh_start_pos[i].lerp(dst, eu)
		p.y = maxf(0.0, p.y)
		_vehicles[i].global_position = p
		_vehicles[i].rotation = Vector3(0.0, _combine_yaw, 0.0)
		_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.5)

	_gattai_sphere.scale = Vector3.ONE * maxf(0.2, 24.0 * (1.0 - eu))
	_gattai_ring.scale = Vector3.ONE * (22.0 * (1.0 - eu) + 2.0)
	_gattai_light.light_energy = 8.0 * (1.0 - eu)
	_gattai_light.visible = (_gattai_light.light_energy > 0.01)

	var ang := _combine_yaw + lerpf(0.35, -0.35, u)
	_cam_cinema.global_position = _combine_center + Vector3(sin(ang) * 58.0, lerpf(24.0, 16.0, eu), cos(ang) * 58.0)
	_cam_cinema.look_at(_combine_center + Vector3(0.0, 4.0, 0.0), Vector3.UP)

	if u >= 1.0:
		_fx_root.visible = false
		_gattai_light.light_energy = 0.0
		_gattai_light.visible = false
		state = State.SQUAD_5_VEHICLES
		state_changed.emit(state, get_state_short_label())
		if _pending_recall_after_split:
			_pending_recall_after_split = false
			request_recall_to_hangar()
		else:
			var want_p := _pending_pilot_after_launch
			_pending_pilot_after_launch = false
			split_completed.emit(_combine_center, _combine_yaw, want_p)


func _step_recalling(delta: float) -> void:
	_state_t += delta
	# Ensure all 5 blast doors are fully open while vehicles return!
	var all_parked := true
	for i in range(5):
		if _veh_recall_phase[i] < 2:
			_set_door_open(i, minf(1.0, _door_open_01[i] + delta * 1.4))
			all_parked = false
			var v := _vehicles[i]
			v.global_position.y = lerpf(v.global_position.y, 0.0, minf(1.0, delta * 6.0))
			var wp := get_bay_apron_world_pos(i) if _veh_recall_phase[i] == 0 else get_bay_park_world_pos(i)
			var to_w := Vector2(wp.x - v.global_position.x, wp.z - v.global_position.z)
			var dist := to_w.length()
			if dist < 1.25:
				if _veh_recall_phase[i] == 0:
					_veh_recall_phase[i] = 1
				else:
					v.global_position = get_bay_park_world_pos(i)
					v.rotation = Vector3.ZERO
					_veh_recall_phase[i] = 2
			else:
				var spd := 38.0 if _veh_recall_phase[i] == 0 else 22.0
				var step_d := minf(dist, spd * delta)
				var d2 := to_w / dist
				v.global_position.x += d2.x * step_d
				v.global_position.z += d2.y * step_d
				# Phase 0 drives nose-first to apron staging lane; Phase 1 reverses smoothly into bay so nose stays pointed -Z ready for next launch!
				var tgt_yaw := atan2(-d2.x, -d2.y) if _veh_recall_phase[i] == 0 else 0.0
				var dyaw := wrapf(tgt_yaw - v.rotation.y, -PI, PI)
				v.rotation.y = lerp_angle(v.rotation.y, tgt_yaw, minf(1.0, delta * 6.5))
				_spin_vehicle_wheels_and_rotors(i, delta, clampf(dyaw * 1.8, -0.4, 0.4), 0.9)
		else:
			_vehicles[i].rotation.y = lerp_angle(_vehicles[i].rotation.y, 0.0, minf(1.0, delta * 8.0))
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 0.25)

	# Keep cinema cam focused cleanly on Hangar apron during recall
	_cam_cinema.global_position = HANGAR_WORLD_POS + Vector3(-28.0, 19.0, -56.0)
	_cam_cinema.look_at(HANGAR_WORLD_POS + Vector3(0.0, 5.0, -6.0), Vector3.UP)

	if all_parked:
		# Close all 5 armored blast doors cleanly once every vehicle is inside Bays 01..05!
		var all_closed := true
		for i in range(5):
			if _door_open_01[i] > 0.001:
				all_closed = false
				_set_door_open(i, maxf(0.0, _door_open_01[i] - delta * 0.95))
		if all_closed:
			if sfx != null:
				sfx.play_mecha_sfx("mecha_step", -3.0, 0.0, 0.78)
			_snap_docked_in_hangar(false)
			voice_line_triggered.emit(
				"KHO CĂN CỨ 01–05 ĐÃ KHÓA AN TOÀN!",
				"Cả 5 xe DekaMachine đã vào đúng khoang Bay 01–05 và đóng kín cửa thép! Bấm [5] Mở Cửa & Xuất Kích bất cứ lúc nào!",
				4.2
			)


func get_hud_status() -> Dictionary:
	return {
		"form": 4,
		"form_short": "5 XE DEKAMACHINE",
		"cockpit_cam": "PATSTRIKER #01",
		"is_dekaranger": true,
		"is_5squad": true,
		"is_first_person": is_first_person,
		"hp": 6800.0,
		"max_hp": 6800.0,
		"volcanic_charge": 100.0,
		"volcanic_firing": false,
		"speed_kmh": speed_kmh,
		"pilot_clip": "Đội Hình 5 Xe Bánh Lăn" if speed_kmh > 2.0 else "Đội 5 Xe Sẵn Sàng Hợp Thể",
		"alert_active": alert_active,
		"state_label": get_state_short_label(),
		"skills": {
			"accent": Color(0.24, 0.90, 1.0),
			"c_ready": (state == State.SQUAD_5_VEHICLES),
			"h_ready": (state == State.SQUAD_5_VEHICLES),
			"alert_on": alert_active,
		},
	}
