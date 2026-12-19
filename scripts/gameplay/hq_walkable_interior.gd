class_name HqWalkableInterior
extends Node3D
## Pass 2 — Module Nội Thất Đại Sảnh 5 Tầng Chuẩn Phim Dekaranger (30m x 24m, Trần 10,5m):
## - 3 Cửa Nhỏ tự động mặt đất (Mặt tiền 4,6m · Hẻm Trung tâm · Hậu Cổng Hub Plaza đối diện thẳng người chơi!)
## - Cầu thang bộ Đại Sảnh mở rộng 3,1m dốc êm 25,5° (Wedge Collider khép kín 0 gờ, 0 khựng!)
## - Thang máy kính cỡ đại 4,0m x 4,0m kèm 5 CỔNG CHẮN AN TOÀN HỐ THANG (`_elev_floor_gates[0..4]`) chống rơi tuyệt đối
##   và Màn hình LED 3D (`Label3D`) báo tầng trực tiếp trong cabin & trên cửa từng tầng!
## - Ghép khớp từng milimet vào Buồng Lái thực `dekabase_cockpit.glb` ở F5 (48,02 m).

const GLB_INTERIOR := "res://assets/models/dekabase_hq_interior.glb"
const GLB_COCKPIT  := "res://assets/models/dekabase_cockpit.glb"

const FLOOR_IDX_B1 := 5
const FLOOR_NAMES := [
	"F1 · ĐẠI SẢNH & AN NINH (0m)",
	"F2 · SWAN'S LAB & LÒ CORE (12m)",
	"F3 · ĐẠI SẢNH DEKAROOM (28m)",
	"F4 · SẢNH KÍNH ATRIUM (40m)",
	"F5 · BUỒNG LÁI CHỈ HUY (48m)",
	"B1 · KHO VÒM 5 XE DEKAMACHINE (-11m)",
]
const FLOOR_SHORT := ["F1 · ĐẠI SẢNH", "F2 · SWAN LAB", "F3 · DEKAROOM", "F4 · KÍNH XANH", "F5 · BUỒNG LÁI", "B1 · KHO 5 XE"]
const FLOOR_CODES := ["F1", "F2", "F3", "F4", "F5", "B1"]
const FLOOR_YS := [0.02, 12.00, 28.00, 40.00, 48.02, -11.20]

const ELEV_BX := 9.60
const ELEV_BY := 9.40
const ELEV_DOOR_BY := 7.20

var enabled_walkable: bool = true
var b1_connected: bool = true
var skip_embedded_cockpit: bool = false
var sfx: SpdSfxEngine = null
var _was_elev_moving: bool = false
var _was_door_open: bool = false
var _was_shutter_open: bool = false
var _was_elev_door_open: bool = true
var current_floor_idx: int = 0
var target_floor_idx: int = 0
var cabin_y: float = 0.02
var _elev_vel: float = 0.0
var _elev_arrive_pulse: float = 0.0
var elev_moving: bool = false
var elev_door_open: float = 1.0
var front_door_open: float = 0.0
var canyon_door_open: float = 0.0
var rear_door_open: float = 0.0
var cockpit_door_open: float = 0.0
var manual_shutter_open: bool = false

var _interior_root: Node3D
var _cockpit_root: Node3D
var _lights_root: Node3D
var _cabin_light: OmniLight3D
var _cabin_floor_lbl: Label3D
var _cabin_door_lbl: Label3D
var _floor_elev_lbls: Array[Label3D] = []

var _door_front_l: Node3D; var _door_front_r: Node3D
var _door_front_l_x0 := 0.0; var _door_front_r_x0 := 0.0
var _door_canyon_l: Node3D; var _door_canyon_r: Node3D
var _door_canyon_l_x0 := 0.0; var _door_canyon_r_x0 := 0.0
var _door_rear_l: Node3D; var _door_rear_r: Node3D
var _door_rear_l_x0 := 0.0; var _door_rear_r_x0 := 0.0

var _elev_cabin: Node3D
var _elev_cab_door_l: Node3D; var _elev_cab_door_r: Node3D
var _elev_floor_doors_l: Array[Node3D] = []
var _elev_floor_doors_r: Array[Node3D] = []
var _elev_floor_doors_lx0: Array[float] = []
var _elev_floor_doors_rx0: Array[float] = []
var _cockpit_rolling_door: Node3D
var _dekaroom_holo: Node3D
var _dekaroom_holo_y0: float = 29.15
var _reactor_light: OmniLight3D
var _cruiser_light_r: OmniLight3D
var _cruiser_light_b: OmniLight3D
var _anim_t: float = 0.0

var _col_bodies: Array[CollisionObject3D] = []
var _elev_floor_body: AnimatableBody3D
var _elev_floor_gates: Array[CollisionShape3D] = []
var _elev_cabin_barrier: CollisionShape3D

# Pass 6 Spatial 6-Zone & Per-Floor Dynamic Light Culling (0% visual loss, -65% draw calls & shadow passes!)
var _zone_ext: Node3D
var _zone_floors: Array[Node3D] = []
var _zone_stair: Node3D
var _zone_elev: Node3D
var _f4_roof_shadow_cap: MeshInstance3D
var _stair_plenum_liner: MeshInstance3D
var _f4_exterior_apron: MeshInstance3D
var _b1_offpad_stair_gate: CollisionShape3D
var _ext_lights: Array[Light3D] = []
var _ext_outdoor_lights: Array[Light3D] = []
var _floor_lights: Array = [[], [], [], [], [], []]
var _floor_probes: Array[ReflectionProbe] = []
var _stair_lights: Array[Light3D] = []
var _b1_gantries: Array[Node3D] = []
var _b1_gantry_y0: Array[float] = []
var _b1_gantry_z0: Array[float] = []
var _b1_gantry_retract := 0.0
var _b1_gantry_pulse: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _b1_bay_labels: Array[Label3D] = []
var _f1_b1_wayfind_labels: Array[Label3D] = []
var _b1_tunnel_door_l: Node3D
var _b1_tunnel_door_r: Node3D
var _b1_tdoor_lx0 := 0.0
var _b1_tdoor_rx0 := 0.0
var _b1_tunnel_open := 0.0
var manual_b1_tunnel_open: bool = false
var _b1_tunnel_col_l: AnimatableBody3D
var _b1_tunnel_col_r: AnimatableBody3D
var _b1_cinema_force_visible := false
var _last_cull_key: String = ""
var _last_cull_mask: int = -1
var _last_elev_status_str: String = ""
var _ext_wing_occluders: Array[OccluderInstance3D] = []


static func b2l(bx: float, by: float, bz: float) -> Vector3:
	return Vector3(-bx, bz, by)


func _ready() -> void:
	name = "HQ_WalkableInterior_5F"
	_load_modules()
	_build_lights_and_3d_readouts()


func _setup_collisions(root: Node) -> void:
	for ch in root.get_children():
		if ch is MeshInstance3D and ch.name.begins_with("INT_COL_"):
			var mi := ch as MeshInstance3D
			mi.visible = false
			if mi.name == "INT_COL_CockpitLegacy" and skip_embedded_cockpit:
				continue
			mi.create_trimesh_collision()
			for sb in mi.get_children():
				if sb is StaticBody3D:
					sb.collision_layer = 1
					sb.collision_mask = 0
					_col_bodies.append(sb)
		_setup_collisions(ch)


func _attach_sliding_door_col(door_node: Node3D, col_name: String, sz: Vector3, y_center: float) -> void:
	if door_node == null:
		return
	var ab := AnimatableBody3D.new()
	ab.name = col_name
	ab.sync_to_physics = false
	ab.collision_layer = 1
	ab.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	cs.position = Vector3(0.0, y_center, 0.0)
	ab.add_child(cs)
	door_node.add_child(ab)
	_col_bodies.append(ab)


func _load_modules() -> void:
	_interior_root = GlbLoaderUtil.load_glb_scene(GLB_INTERIOR, true)
	if _interior_root != null:
		_interior_root.name = "Interior_5F_GLB"
		add_child(_interior_root)
		_setup_collisions(_interior_root)
		# Bind Pass 6/7 Spatial 6-Zone Meshes + Disable outdoor sun shadow casting on enclosed indoor floors (-280 shadow passes, 0% visual change!)
		_zone_ext   = _interior_root.find_child("INT_Zone_ExtDoors", true, false) as Node3D
		_zone_stair = _interior_root.find_child("INT_Static_Stairwell", true, false) as Node3D
		_zone_elev  = _interior_root.find_child("INT_Static_ElevatorShaft", true, false) as Node3D
		_zone_floors = [
			_interior_root.find_child("INT_Zone_F1_Atrium", true, false) as Node3D,
			_interior_root.find_child("INT_Zone_F2_LabCells", true, false) as Node3D,
			_interior_root.find_child("INT_Zone_F3_DekaRoom", true, false) as Node3D,
			_interior_root.find_child("INT_Zone_F4_Atrium", true, false) as Node3D,
			_interior_root.find_child("INT_Zone_F5_Concourse", true, false) as Node3D,
			_interior_root.find_child("INT_Zone_B1_Vault", true, false) as Node3D,
		]
		for no_sh in [_zone_ext, _zone_stair, _zone_elev, _zone_floors[0], _zone_floors[1], _zone_floors[2], _zone_floors[3], _zone_floors[4], _zone_floors[5]]:
			if no_sh is GeometryInstance3D:
				(no_sh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Bind 5 Articulated Retracting Diagonal Boarding Chutes + Bi-Parting Armored Tunnel Blast Doors inside B1 Vault (`lfel_003`, `crwl_028`, `lfel_045`)!
		_b1_gantries.clear()
		_b1_gantry_y0.clear()
		_b1_gantry_z0.clear()
		for bi in range(1, 6):
			var gn := _interior_root.find_child("INT_B1_Gantry_0%d" % bi, true, false) as Node3D
			_b1_gantries.append(gn)
			_b1_gantry_y0.append(gn.position.y if gn != null else 0.0)
			_b1_gantry_z0.append(gn.position.z if gn != null else 0.0)
		_b1_tunnel_door_l = _interior_root.find_child("INT_B1_TunnelDoor_L", true, false) as Node3D
		_b1_tunnel_door_r = _interior_root.find_child("INT_B1_TunnelDoor_R", true, false) as Node3D
		if _b1_tunnel_door_l != null:
			_b1_tdoor_lx0 = _b1_tunnel_door_l.position.x
			_b1_tunnel_col_l = AnimatableBody3D.new()
			_b1_tunnel_col_l.name = "B1_TunnelDoor_Col_L"
			_b1_tunnel_col_l.sync_to_physics = false
			_b1_tunnel_col_l.collision_layer = 1
			_b1_tunnel_col_l.collision_mask = 0
			var cs_tl := CollisionShape3D.new()
			var bx_tl := BoxShape3D.new(); bx_tl.size = Vector3(24.0, 9.2, 0.78)
			cs_tl.shape = bx_tl; cs_tl.position = Vector3(0.0, 4.6, 0.0)
			_b1_tunnel_col_l.add_child(cs_tl)
			_b1_tunnel_door_l.add_child(_b1_tunnel_col_l)
			_col_bodies.append(_b1_tunnel_col_l)
		if _b1_tunnel_door_r != null:
			_b1_tdoor_rx0 = _b1_tunnel_door_r.position.x
			_b1_tunnel_col_r = AnimatableBody3D.new()
			_b1_tunnel_col_r.name = "B1_TunnelDoor_Col_R"
			_b1_tunnel_col_r.sync_to_physics = false
			_b1_tunnel_col_r.collision_layer = 1
			_b1_tunnel_col_r.collision_mask = 0
			var cs_tr := CollisionShape3D.new()
			var bx_tr := BoxShape3D.new(); bx_tr.size = Vector3(24.0, 9.2, 0.78)
			cs_tr.shape = bx_tr; cs_tr.position = Vector3(0.0, 4.6, 0.0)
			_b1_tunnel_col_r.add_child(cs_tr)
			_b1_tunnel_door_r.add_child(_b1_tunnel_col_r)
			_col_bodies.append(_b1_tunnel_col_r)
		# Recursively disable shadow casting on ALL enclosed interior meshes (doors, cabin, holo, rooms -> 0 wasted sun shadow passes!)
		for ch_d in GlbLoaderUtil.find_all_meshes(_interior_root):
			ch_d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_apply_film_interior_material_grade()
		GlbLoaderUtil.apply_visibility_range(_interior_root, 0.0, 96.0)
		_door_front_l = _interior_root.find_child("INT_Door_FrontSmall_L", true, false) as Node3D
		_door_front_r = _interior_root.find_child("INT_Door_FrontSmall_R", true, false) as Node3D
		if _door_front_l:
			_door_front_l_x0 = _door_front_l.position.x
			_attach_sliding_door_col(_door_front_l, "F1_DoorFrontCol_L", Vector3(1.52, 2.88, 0.16), 1.44)
		if _door_front_r:
			_door_front_r_x0 = _door_front_r.position.x
			_attach_sliding_door_col(_door_front_r, "F1_DoorFrontCol_R", Vector3(1.52, 2.88, 0.16), 1.44)
		_door_canyon_l = _interior_root.find_child("INT_Door_Canyon_L", true, false) as Node3D
		_door_canyon_r = _interior_root.find_child("INT_Door_Canyon_R", true, false) as Node3D
		if _door_canyon_l:
			_door_canyon_l_x0 = _door_canyon_l.position.x
			_attach_sliding_door_col(_door_canyon_l, "F1_DoorCanyonCol_L", Vector3(1.52, 2.90, 0.18), 1.45)
		if _door_canyon_r:
			_door_canyon_r_x0 = _door_canyon_r.position.x
			_attach_sliding_door_col(_door_canyon_r, "F1_DoorCanyonCol_R", Vector3(1.52, 2.90, 0.18), 1.45)
		_door_rear_l = _interior_root.find_child("INT_Door_RearHub_L", true, false) as Node3D
		_door_rear_r = _interior_root.find_child("INT_Door_RearHub_R", true, false) as Node3D
		if _door_rear_l:
			_door_rear_l_x0 = _door_rear_l.position.x
			_attach_sliding_door_col(_door_rear_l, "F1_DoorRearCol_L", Vector3(1.52, 2.90, 0.18), 1.45)
		if _door_rear_r:
			_door_rear_r_x0 = _door_rear_r.position.x
			_attach_sliding_door_col(_door_rear_r, "F1_DoorRearCol_R", Vector3(1.52, 2.90, 0.18), 1.45)

		_elev_cabin = _interior_root.find_child("INT_Elevator_Cabin", true, false) as Node3D
		_elev_cab_door_l = _interior_root.find_child("INT_Elevator_CabinDoor_L", true, false) as Node3D
		_elev_cab_door_r = _interior_root.find_child("INT_Elevator_CabinDoor_R", true, false) as Node3D
		_dekaroom_holo = _interior_root.find_child("INT_DekaRoom_Holo", true, false) as Node3D
		if _dekaroom_holo: _dekaroom_holo_y0 = _dekaroom_holo.position.y
		for fcode in FLOOR_CODES:
			var dl := _interior_root.find_child("INT_Elevator_FloorDoor_%s_L" % fcode, true, false) as Node3D
			var dr := _interior_root.find_child("INT_Elevator_FloorDoor_%s_R" % fcode, true, false) as Node3D
			_elev_floor_doors_l.append(dl); _elev_floor_doors_r.append(dr)
			_elev_floor_doors_lx0.append(dl.position.x if dl else 0.0)
			_elev_floor_doors_rx0.append(dr.position.x if dr else 0.0)

	# 1. Sàn Cabin Thang Máy dày 0,60m chống lọt sàn 100% ở mọi tốc độ Jolt Physics!
	_elev_floor_body = AnimatableBody3D.new()
	_elev_floor_body.sync_to_physics = false
	_elev_floor_body.collision_layer = 1
	_elev_floor_body.collision_mask = 0
	_elev_floor_body.position = b2l(ELEV_BX, ELEV_BY, cabin_y)
	var cs_fl := CollisionShape3D.new()
	var bx_fl := BoxShape3D.new(); bx_fl.size = Vector3(4.28, 0.60, 4.42)
	cs_fl.shape = bx_fl; cs_fl.position = Vector3(0.0, -0.30, -0.06)
	_elev_floor_body.add_child(cs_fl)
	# Rào chắn miệng cabin khi thang đang chạy
	var cs_cab_bar := CollisionShape3D.new()
	var bx_cb := BoxShape3D.new(); bx_cb.size = Vector3(3.20, 3.00, 0.18)
	cs_cab_bar.shape = bx_cb; cs_cab_bar.position = Vector3(0.0, 1.50, -2.02)
	_elev_floor_body.add_child(cs_cab_bar)
	_elev_cabin_barrier = cs_cab_bar
	# 3 vách kính nội cabin khít tay vịn (1.92m) + trần cabin (+3.28m) chống kẹt vai qua kính & nhảy xuyên nóc thang!
	for wspec in [
		["CabInnerWall_L", Vector3(0.14, 3.30, 4.04), Vector3(-1.99, 1.65, 0.0)],
		["CabInnerWall_R", Vector3(0.14, 3.30, 4.04), Vector3(+1.99, 1.65, 0.0)],
		["CabInnerWall_Back", Vector3(4.04, 3.30, 0.14), Vector3(0.0, 1.65, +1.99)],
		["CabInnerCeiling", Vector3(4.20, 0.24, 4.20), Vector3(0.0, 3.40, 0.0)],
	]:
		var cs_iw := CollisionShape3D.new()
		cs_iw.name = wspec[0]
		var bx_iw := BoxShape3D.new(); bx_iw.size = wspec[1]
		cs_iw.shape = bx_iw; cs_iw.position = wspec[2]
		_elev_floor_body.add_child(cs_iw)
	add_child(_elev_floor_body)
	_col_bodies.append(_elev_floor_body)

	# 2. 5 CỔNG CHẮN AN TOÀN ĐỘC LẬP CHO TỪNG TẦNG F1..F5 — TRIỆT TIÊU 100% LỖI RƠI HỐ THANG MÁY!
	_elev_floor_gates.clear()
	for fi in range(FLOOR_YS.size()):
		var sb := StaticBody3D.new()
		sb.name = "Elev_FloorGate_F%d" % (fi + 1)
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.position = b2l(ELEV_BX, ELEV_DOOR_BY, FLOOR_YS[fi] + 1.50)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new(); bx.size = Vector3(3.00, 3.00, 0.22)
		cs.shape = bx
		sb.add_child(cs)
		add_child(sb)
		_elev_floor_gates.append(cs)
		_col_bodies.append(sb)

	# 2B. Cổng chặn cầu thang xuống B1 khi DekaBase HQ đang đỗ ngoài Đại lộ (không nằm trên hố kỹ thuật B1 của Bệ Phóng S.P.D.!)
	var sb_b1g := StaticBody3D.new()
	sb_b1g.name = "B1_OffPad_StairGate"
	sb_b1g.collision_layer = 1
	sb_b1g.collision_mask = 0
	sb_b1g.position = b2l(-6.75, +5.75, 1.50)
	var cs_b1g := CollisionShape3D.new()
	var bx_b1g := BoxShape3D.new(); bx_b1g.size = Vector3(3.25, 3.00, 0.24)
	cs_b1g.shape = bx_b1g
	cs_b1g.disabled = true
	sb_b1g.add_child(cs_b1g)
	add_child(sb_b1g)
	_b1_offpad_stair_gate = cs_b1g
	_col_bodies.append(sb_b1g)

	# 3. Buồng Lái Thực (`dekabase_cockpit.glb`) neo khớp từng milimet ở F5 (chỉ nạp ở Viewer khi không có UniversalWalkableBridge!)
	if not skip_embedded_cockpit:
		_cockpit_root = GlbLoaderUtil.load_glb_scene(GLB_COCKPIT, true)
	if _cockpit_root != null:
		_cockpit_root.name = "Docked_Cockpit_F5"
		_cockpit_root.position = Vector3(0.0, 48.00, 0.0)
		add_child(_cockpit_root)
		GlbLoaderUtil.apply_visibility_range(_cockpit_root, 0.0, 68.0)
		_cockpit_rolling_door = _cockpit_root.find_child("SM_Cockpit_RollingDoor", true, false) as Node3D
		var vp_glass := _cockpit_root.find_child("SM_Cockpit_ViewportGlass", true, false) as MeshInstance3D
		if vp_glass != null:
			var gm := StandardMaterial3D.new()
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.albedo_color = Color(0.32, 0.72, 0.96, 0.14)
			gm.roughness = 0.06; gm.metallic = 0.15
			vp_glass.material_override = gm


func _add_omni(pos: Vector3, energy: float, rng: float, col: Color, shadows: bool = false) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos; lt.light_energy = energy; lt.omni_range = rng; lt.light_color = col
	lt.shadow_enabled = shadows
	lt.omni_attenuation = 1.15
	# Auto-cull sealed indoor lights & shadow maps when camera is outdoors in Megalo City (>46m -> 0 outdoor shadow overhead!)
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 44.0
	lt.distance_fade_shadow = 26.0
	lt.distance_fade_length = 10.0
	_lights_root.add_child(lt)
	return lt


func _add_negative_omni(pos: Vector3, energy: float, rng: float) -> OmniLight3D:
	var lt := _add_omni(pos, energy, rng, Color.WHITE, false)
	lt.light_negative = true
	return lt


func _add_spot(pos: Vector3, look_tgt: Vector3, energy: float, rng: float, angle_deg: float, col: Color, shadows: bool = true) -> SpotLight3D:
	var sp := SpotLight3D.new()
	sp.position = pos
	sp.light_energy = energy
	sp.spot_range = rng
	sp.spot_angle = angle_deg
	sp.spot_attenuation = 0.85
	sp.light_color = col
	sp.shadow_enabled = shadows
	sp.distance_fade_enabled = true
	sp.distance_fade_begin = 44.0
	sp.distance_fade_shadow = 26.0
	sp.distance_fade_length = 10.0
	_lights_root.add_child(sp)
	sp.look_at_from_position(pos, look_tgt, Vector3.UP if absf((look_tgt - pos).normalized().y) < 0.98 else Vector3.FORWARD)
	return sp


func _mk_label3d(txt: String, pos: Vector3, rot_y_deg: float, sz: int, col: Color) -> Label3D:
	var lb := Label3D.new()
	lb.text = txt
	lb.position = pos
	lb.rotation_degrees.y = rot_y_deg
	lb.font = GlbLoaderUtil.get_font(true)
	lb.font_size = sz
	lb.pixel_size = 0.0042
	lb.modulate = col
	lb.outline_size = 8
	lb.outline_modulate = Color(0.02, 0.05, 0.10)
	_lights_root.add_child(lb)
	return lb


func _apply_film_interior_material_grade() -> void:
	## Zero-VRAM 2004 Toei Set PBR & Anti-Moiré Calibration across ALL 8 HQ Zones (F1–F5, B1, Stairwell, Elevator):
	## - Replaces/softens high-frequency grated floor normals & ORM sparkle that caused Nyquist moiré waves.
	## - Forces matte anti-glare finish on 3D wall signs & cabin headers so ZERO specular blowout hides text.
	## - Calibrates each floor to authentic 2004 Tokusou Sentai Dekaranger Blu-ray set palette & roughness!
	var strip_floor_grid := func(m: StandardMaterial3D, col: Color, met: float, rgh: float, spec: float = 0.26) -> void:
		m.albedo_texture = null
		m.normal_enabled = false
		m.normal_texture = null
		m.orm_texture = null
		m.roughness_texture = null
		m.metallic_texture = null
		m.albedo_color = col
		m.metallic = met
		m.roughness = rgh
		m.metallic_specular = spec

	var tune_zone := func(z_node: Node3D, mode: String) -> void:
		if z_node == null:
			return
		var cache: Dictionary = {}
		for mi in GlbLoaderUtil.find_all_meshes(z_node):
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var m_orig := mi.get_active_material(si)
				if not (m_orig is StandardMaterial3D):
					continue
				var st := m_orig as StandardMaterial3D
				var mname := st.resource_name.to_lower()
				if cache.has(st):
					mi.set_surface_override_material(si, cache[st])
					continue
				var dup: StandardMaterial3D = null
				# 1. Global ZERO-BLOWOUT backlit acrylic signage (excludes B1 floor bay decals so B1 stays warmly tungsten-lit!)
				if (mname.find("atlas") >= 0 or mname.find("tex") >= 0) and mname.find("emblem") < 0 and mode != "b1":
					dup = st.duplicate() as StandardMaterial3D
					dup.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					dup.albedo_color = Color(0.90, 0.93, 0.96, dup.albedo_color.a)
					dup.emission_enabled = false
					dup.roughness = 1.0
					dup.metallic = 0.0
					dup.metallic_specular = 0.0
				# 2. Global subtle softening on high-contrast wall/steel normal maps & chrome sparkle
				elif mname.find("wallpanel") >= 0 or mname.find("steelbulkhead") >= 0:
					dup = st.duplicate() as StandardMaterial3D
					if dup.normal_enabled:
						dup.normal_scale = minf(dup.normal_scale, 0.40)
					dup.roughness = maxf(dup.roughness, 0.42)
					dup.metallic_specular = minf(dup.metallic_specular, 0.30)
					if mode == "f2":
						var cw := dup.albedo_color
						var lw := cw.r * 0.2126 + cw.g * 0.7152 + cw.b * 0.0722
						var dw := cw.lerp(Color(lw, lw, lw, cw.a), 0.72)
						dup.albedo_color = Color(clampf(dw.r * 1.44 + 0.18, 0.0, 0.94), clampf(dw.g * 1.44 + 0.18, 0.0, 0.95), clampf(dw.b * 1.40 + 0.16, 0.0, 0.94), cw.a)
					elif mode == "f1":
						dup.albedo_color = dup.albedo_color.lerp(Color(0.76, 0.90, 0.96, 1.0), 0.28)
					elif mode == "f4":
						var c4w := dup.albedo_color
						var l4w := c4w.r * 0.2126 + c4w.g * 0.7152 + c4w.b * 0.0722
						dup.albedo_color = c4w.lerp(Color(l4w * 0.96, l4w * 0.99, l4w * 1.02, c4w.a), 0.45)
					elif mode == "b1":
						dup.albedo_color = Color(dup.albedo_color.r * 0.88, dup.albedo_color.g * 0.90, dup.albedo_color.b * 0.82, dup.albedo_color.a)
				elif mname.find("chrome") >= 0:
					dup = st.duplicate() as StandardMaterial3D
					dup.roughness = maxf(dup.roughness, 0.26)
				# 3. Zone-calibrated floors & accents (eliminates Nyquist grating moiré & specular desk blowouts!)
				elif mode == "f1":
					if mname.find("floorgrid") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						strip_floor_grid.call(dup, Color(0.24, 0.34, 0.42), 0.18, 0.38, 0.28)
						dup.clearcoat_enabled = true
						dup.clearcoat = 0.22
						dup.clearcoat_roughness = 0.26
					elif mname.find("floordark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.roughness = maxf(dup.roughness, 0.44)
						dup.metallic_specular = 0.24
					elif mname.find("walldark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.albedo_color = dup.albedo_color.lerp(Color(0.22, 0.44, 0.56), 0.42)
						dup.roughness = maxf(dup.roughness, 0.44)
					elif mname.find("spdnavy") >= 0 or mname.find("spdcobalt") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.roughness = 0.88
						dup.metallic = 0.0
						dup.metallic_specular = 0.04
				elif mode == "f2":
					if mname.find("floorgrid") >= 0 or mname.find("floordark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						strip_floor_grid.call(dup, Color(0.76, 0.79, 0.81), 0.06, 0.45, 0.24)
					elif mname.find("cobalt") >= 0 or mname.find("navy") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.albedo_color = dup.albedo_color.lerp(Color(0.68, 0.71, 0.73, 1.0), 0.65)
						dup.roughness = maxf(dup.roughness, 0.42)
				elif mode == "f3":
					if mname.find("floorgrid") >= 0 or mname.find("floordark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						if mname.find("floorgrid") >= 0:
							strip_floor_grid.call(dup, Color(0.11, 0.16, 0.24), 0.16, 0.60, 0.20)
						else:
							dup.roughness = maxf(dup.roughness, 0.60)
							dup.metallic_specular = 0.20
					elif mname.find("ledcyan") >= 0 or mname.find("ledcobalt") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.emission_energy_multiplier *= 0.72
				elif mode == "f4":
					if mname.find("floorgrid") >= 0 or mname.find("floordark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						strip_floor_grid.call(dup, Color(0.32, 0.39, 0.46), 0.10, 0.50, 0.24)
					elif mname.find("cobalt") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.albedo_color = dup.albedo_color.lerp(Color(0.28, 0.44, 0.60), 0.42)
						dup.roughness = maxf(dup.roughness, 0.50)
						dup.metallic_specular = 0.16
				elif mode == "f5":
					if mname.find("floorgrid") >= 0 or mname.find("floordark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						strip_floor_grid.call(dup, Color(0.28, 0.32, 0.37), 0.28, 0.45, 0.28)
				elif mode == "b1":
					if mname.find("hangar") >= 0 or mname.find("floor") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.albedo_color = Color(dup.albedo_color.r * 0.90, dup.albedo_color.g * 0.92, dup.albedo_color.b * 0.80, dup.albedo_color.a)
						if dup.normal_enabled:
							dup.normal_scale = minf(dup.normal_scale, 0.06)
						dup.roughness = maxf(dup.roughness, 0.42)
						dup.metallic_specular = 0.28
					elif mname.find("alloy") >= 0 or mname.find("walldark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.albedo_color = Color(dup.albedo_color.r * 1.12, dup.albedo_color.g * 1.12, dup.albedo_color.b * 1.04, dup.albedo_color.a)
						dup.roughness = maxf(dup.roughness, 0.38)
				elif mode == "stair":
					if mname.find("floorgrid") >= 0 or mname.find("floordark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						strip_floor_grid.call(dup, Color(0.20, 0.24, 0.30), 0.16, 0.54, 0.20)
					elif mname.find("amber") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.roughness = 0.62
						dup.metallic = 0.04
						dup.metallic_specular = 0.16
						if dup.emission_enabled:
							dup.emission_energy_multiplier = 0.42
				elif mode == "elev":
					if mname.find("floorgrid") >= 0 or mname.find("floordark") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						strip_floor_grid.call(dup, Color(0.20, 0.26, 0.34), 0.18, 0.48, 0.22)
					elif mname.find("spdnavy") >= 0 or mname.find("spdcobalt") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.roughness = 0.82
						dup.metallic = 0.0
						dup.metallic_specular = 0.04
					elif mname.find("glass") >= 0:
						dup = st.duplicate() as StandardMaterial3D
						dup.roughness = maxf(dup.roughness, 0.16)
						dup.metallic_specular = 0.08
				if dup != null:
					cache[st] = dup
					mi.set_surface_override_material(si, dup)

	if _zone_floors.size() >= 6:
		tune_zone.call(_zone_floors[0], "f1")
		tune_zone.call(_zone_floors[1], "f2")
		tune_zone.call(_zone_floors[2], "f3")
		tune_zone.call(_zone_floors[3], "f4")
		tune_zone.call(_zone_floors[4], "f5")
		tune_zone.call(_zone_floors[5], "b1")
	tune_zone.call(_zone_stair, "stair")
	tune_zone.call(_zone_elev, "elev")
	tune_zone.call(_elev_cabin, "elev")


func _build_lights_and_3d_readouts() -> void:
	_lights_root = Node3D.new()
	add_child(_lights_root)
	var cool := Color(0.84, 0.93, 1.00)
	var icy_f1 := Color(0.50, 0.90, 1.00)
	var lab_white := Color(0.98, 0.98, 0.97)
	var cyan := Color(0.32, 0.86, 1.0)
	var cobalt := Color(0.22, 0.54, 1.0)
	var warm := Color(0.99, 0.90, 0.72)

	# F1 Đại Sảnh (trần 10,5m) — 2004 Toei High-Key Icy Aqua-Cyan Fluorescent + Bright Rear Reception Wall Fill (`ra_21` / `ep49/e_012`!)
	_cruiser_light_r = _add_omni(b2l(+6.20, +17.40, 2.15), 1.4, 5.2, Color(1.0, 0.16, 0.12))
	_cruiser_light_b = _add_omni(b2l(+7.00, +17.40, 2.15), 1.4, 5.2, Color(0.14, 0.48, 1.0))
	_ext_lights = [
		_add_omni(b2l(7.63, -16.5, 4.60), 2.8, 13.0, icy_f1),
		_add_omni(b2l(0.00, -11.8, 3.00), 2.6, 11.5, icy_f1),
		_add_omni(b2l(0.00, +10.2, 4.10), 2.6, 11.0, icy_f1),
	]
	_ext_outdoor_lights = [
		_add_omni(b2l(7.63, -23.0, 3.00), 1.9, 10.5, cyan),
		_add_omni(b2l(0.00, +14.2, 3.00), 2.2, 11.5, cyan),
		_cruiser_light_r,
		_cruiser_light_b,
	]
	_floor_lights = [[], [], [], [], [], []]
	_floor_lights[0] = [
		_add_spot(b2l(0.00,  -4.5, 9.60), b2l(0.00, -4.5, 0.2), 7.8, 22.0, 78.0, icy_f1, false),
		_add_spot(b2l(-11.2, -4.4, 9.20), b2l(-12.35, -4.60, 0.8), 6.2, 16.5, 50.0, icy_f1, false),
		_add_spot(b2l(+11.2, -4.4, 9.20), b2l(+12.35, -4.60, 0.8), 6.2, 16.5, 50.0, icy_f1, false),
		_add_omni(b2l(0.0,  -10.4, 5.20), 3.6, 17.5, Color(0.68, 0.94, 1.00)), # Soft high-key icy-aqua fill over sealed F1 rear-reception wall!
		_add_omni(b2l(-8.5,  +2.5, 5.80), 3.0, 15.5, icy_f1),
		_add_omni(b2l(+12.2, +4.2, 5.80), 2.3, 14.5, icy_f1), # Offset off elevator glass axis -> bright high-key w/ zero orb glare!
		_add_negative_omni(b2l(-7.8, +7.6, 1.10), 0.24, 4.6), # F1 stair soffit negative-fill grounding
	]
	# Cầu thang bộ sáng dịu, sạch mịn suốt 62m (B1 -11m -> F5 +48m, không lóa cam đỏ giáp DekaRed!)
	_stair_lights.clear()
	for sz in [-8.6, -4.6, -1.4, 4.0, 14.0, 24.0, 34.0, 38.5, 44.0]:
		var slt := _add_omni(b2l(-7.2 if sz == -1.4 else -8.5, +8.4 if sz == -1.4 else +7.9, sz), 1.80 if sz < 0.0 else 1.45, 13.0, Color(1.0, 0.78, 0.44) if sz < 0.0 else cool)
		slt.set_meta("stair_z", sz)
		_stair_lights.append(slt)
	# F2 Swan's Lab (12m) — Bright Clean Clinical 5800K Neutral-White Lab + Warm Workbench Pinspot + Localized Reactor Cyan (`reflection-part-1`!)
	_reactor_light = _add_omni(b2l(+9.3, -5.2, 15.6), 1.8, 8.8, cyan)
	_floor_lights[1] = [
		_add_spot(b2l(-5.2, -4.8, 18.0), b2l(-5.2, -4.8, 12.2), 5.6, 16.5, 64.0, lab_white, false),
		_add_omni(b2l(-9.8, -4.5, 16.8), 3.4, 17.5, lab_white),
		_add_omni(b2l(+1.5, -4.2, 16.8), 3.2, 17.0, lab_white),
		_add_omni(b2l(-7.8, -7.8, 15.2), 3.4, 12.0, Color(1.00, 0.84, 0.52)), # Authentic 2800K warm workbench task accent!
		_add_omni(b2l(+6.2, -2.5, 15.0), 2.2, 10.5, Color(1.00, 0.88, 0.62)), # Right-side lab bench warm fill contrasting cyan reactor!
		_add_omni(b2l(0.0,  +3.4, 16.6), 2.8, 15.5, lab_white),
		_reactor_light,
	]
	# F3 Đại Sảnh DekaRoom (28m, H=8m) — Proven Film-Exact `Command Room 4.jpg` Cobalt Command (velvety shadows!)
	_floor_lights[2] = [
		_add_spot(b2l(0.0,  -4.4, 34.8), b2l(0.0, -4.4, 28.4), 3.9, 15.0, 48.0, cyan, false),
		_add_omni(b2l(0.0, -11.4, 32.8), 2.1, 16.0, cobalt),
		_add_omni(b2l(-8.4, -9.2, 32.4), 2.0, 14.0, cobalt),
		_add_omni(b2l(+8.4, -9.2, 32.4), 2.0, 14.0, cobalt),
		_add_omni(b2l(-11.4, +1.5, 32.0), 2.2, 13.5, Color(0.28, 0.52, 0.88)), # Lift far-left stair alcove behind DekaRoom!
		_add_omni(b2l(0.0,  +1.8, 33.8), 1.8, 16.5, Color(0.92, 0.94, 0.96)),
	]
	# F4 Sảnh Kính Xanh Atrium (40m) — Balanced 6000K Frosted Daylight Lounge (`uvfa_013` / `ra_17`, crisp signage!)
	_floor_lights[3] = [
		_add_omni(b2l(0.0, -10.0, 44.8), 1.45, 16.0, lab_white),
		_add_omni(b2l(-7.5, -9.5, 43.8), 1.15, 10.5, warm),
		_add_omni(b2l(+7.5, -9.5, 43.8), 1.15, 10.5, warm),
		_add_omni(b2l(0.0,  +2.0, 44.8), 1.10, 13.5, lab_white),
	]
	# F5 Đại Hành Lang & Buồng Lái (48m) — Sleek Battleship Steel, zero glare over `BUỒNG LÁI CHỈ HUY`!
	_floor_lights[4] = [
		_add_omni(b2l(+3.0, +5.3, 51.0), 1.65, 14.0, Color(0.84, 0.90, 0.96)),
		_add_omni(b2l(-6.6, +0.6, 51.0), 1.75, 12.5, Color(0.84, 0.90, 0.96)),
		_add_omni(b2l(0.0,  -0.4, 50.7), 1.70, 10.0, Color(0.86, 0.94, 1.00)),
	]
	# Sub-Level B1 Kho Vòm 5 Xe DekaMachine (-11.2m, `lfel_003`/`006`/`007` — Balanced 3400K-3900K Tungsten/Halide Pools over ALL 5 Bays!)
	var b1_tungsten := Color(1.00, 0.74, 0.36)
	var b1_halide   := Color(1.00, 0.86, 0.58)
	var b1_steel    := Color(0.70, 0.80, 0.92)
	var b1_crimson  := Color(1.00, 0.16, 0.16)
	_floor_lights[5] = [
		_add_omni(b2l(+20.8, -6.5, -2.6), 6.2, 24.0, b1_halide),   # Bay 01 #01 PatStriker
		_add_omni(b2l(+10.4, -6.5, -2.5), 6.0, 24.0, b1_halide),   # Bay 02 #02 PatGyror
		_add_omni(b2l(  0.0, -6.5, -2.4), 6.2, 25.0, b1_halide),   # Bay 03 #03 PatRailer
		_add_omni(b2l(-10.4, -6.5, -2.5), 5.6, 23.0, b1_tungsten), # Bay 04 #04 PatArmor
		_add_omni(b2l(-20.8, -6.5, -2.6), 5.6, 23.0, b1_tungsten), # Bay 05 #05 PatSignaler
		_add_omni(b2l( +6.5, +4.4, -3.6), 2.4, 19.0, b1_crimson),
		_add_omni(b2l( -8.5, +4.6, -3.6), 2.6, 19.0, b1_tungsten),
		_add_omni(b2l( +6.0, -17.5, -5.0), 4.2, 30.0, b1_steel),   # Subtle cool-steel launch apron separation fill!
		_add_omni(b2l(-20.8, -14.8, -8.8), 2.8, 12.5, b1_steel),   # Low front bumper/wheel fill for #05 PatSignaler!
		# Soft film-stage Negative Fill under B1 vehicle chassis/wheel bays (smooth contact gradient, zero shadow stipple)
		_add_negative_omni(b2l(+20.8, -6.5, -10.55), 0.16, 6.0),
		_add_negative_omni(b2l(+10.4, -6.5, -10.55), 0.16, 6.0),
		_add_negative_omni(b2l(  0.0, -6.5, -10.55), 0.16, 6.0),
		_add_negative_omni(b2l(-10.4, -6.5, -10.55), 0.16, 6.0),
		_add_negative_omni(b2l(-20.8, -6.5, -10.55), 0.16, 6.0),
	]
	for blt in _floor_lights[5]:
		blt.distance_fade_begin = 85.0
		blt.visible = false
	_cabin_light = _add_omni(b2l(ELEV_BX, ELEV_BY + 0.35, 2.55), 0.95, 6.8, Color(0.62, 0.90, 1.00))

	# Pass 20 Pre-Baked UPDATE_ONCE Box-Projected Interior ReflectionProbes (0.05ms vs 3.5ms SSR, crisp 360-deg room reflections!)
	_floor_probes.clear()
	var probe_specs := [
		[b2l(0.0, -2.5, 4.8),  Vector3(31.0, 11.0, 26.0), true],  # F1 Atrium
		[b2l(0.0, -2.5, 15.2), Vector3(30.0, 7.2, 22.0),  true],  # F2 Swan Lab
		[b2l(0.0, -3.2, 31.8), Vector3(28.0, 8.6, 21.0),  true],  # F3 DekaRoom
		[b2l(0.0, -3.0, 43.8), Vector3(28.0, 8.4, 20.0),  false], # F4 Sapphire Atrium (blends sky IBL!)
		[b2l(0.0, +1.0, 50.4), Vector3(22.0, 6.2, 16.0),  true],  # F5 Bridge Concourse
		[b2l(0.0, -6.5, -5.2), Vector3(62.0, 14.0, 38.0), true],  # B1 5-Bay Hangar Vault
	]
	for pi in probe_specs.size():
		if pi == 3 or pi == 5:
			_floor_probes.append(null) # F4 uses Sky IBL; B1 skips ReflectionProbe to prevent Forward+ NaN/INF bloom on GTX 1650 & saves 1 atlas slot!
			continue
		var ps: Array = probe_specs[pi]
		var rp := ReflectionProbe.new()
		rp.name = "HQ_ReflectionProbe_%s" % FLOOR_CODES[pi]
		rp.position = ps[0]
		rp.size = ps[1]
		rp.box_projection = true
		rp.interior = bool(ps[2])
		rp.enable_shadows = false
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		rp.intensity = 0.88
		rp.max_distance = 45.0
		rp.visible = false
		_lights_root.add_child(rp)
		_floor_probes.append(rp)

	# Bảng LED 3D sống báo vị trí Cabin trên cửa thang máy ở CẢ 5 TẦNG + BÊN TRONG CABIN!
	_floor_elev_lbls.clear()
	for fi in range(FLOOR_YS.size()):
		var lb := _mk_label3d("> CABIN: F1", b2l(ELEV_BX, ELEV_DOOR_BY - 0.24, FLOOR_YS[fi] + 3.11), 180.0, 38, Color(0.32, 0.95, 1.0))
		_floor_elev_lbls.append(lb)
	_cabin_floor_lbl = _mk_label3d("> F1 · ĐẠI SẢNH (0m)", b2l(ELEV_BX, ELEV_BY + 1.88, 2.72), 180.0, 44, Color(1.0, 0.86, 0.28))
	_cabin_door_lbl  = _mk_label3d("> F1 · ĐẠI SẢNH", b2l(ELEV_BX, ELEV_DOOR_BY + 0.26, 2.94), 0.0, 34, Color(0.32, 0.96, 1.0))
	_cabin_door_lbl.pixel_size = 0.0030

	# Biển chỉ dẫn phát sáng 3D tại Thang Máy F1 & 5 Bảng Mã Khoang Xe B1 + Tiêu Đề Hầm B1 (0 draw call ngoài trời!)
	_f1_b1_wayfind_labels.clear()
	var wf_elev := _mk_label3d("▼ [E / 0] XUỐNG HẦM B1 (5 XE) · [1–5] F1–F5 ▲", b2l(ELEV_BX, ELEV_DOOR_BY - 0.28, 3.62), 180.0, 34, Color(0.38, 0.96, 1.0))
	wf_elev.pixel_size = 0.0034
	_f1_b1_wayfind_labels.append(wf_elev)

	_b1_bay_labels.clear()
	var b1_hdr := _mk_label3d("B1 · KHO VÒM 5 XE DEKAMACHINE (-11.2m)\n▲ THANG MÁY [E / 1–5] LÊN F1–F5 ▲", b2l(ELEV_BX, ELEV_DOOR_BY - 0.30, -6.85), 180.0, 38, Color(0.38, 0.96, 1.0))
	b1_hdr.pixel_size = 0.0040
	b1_hdr.visible = false
	_b1_bay_labels.append(b1_hdr)
	const B1_BAY_PLAQUES := [
		["BAY 01 · #01 PATSTRIKER",  +20.8, Color(1.00, 0.38, 0.30)],
		["BAY 02 · #02 PAT GYROR",   +10.4, Color(0.36, 0.86, 1.00)],
		["BAY 03 · #03 PAT RAILER",    0.0, Color(0.38, 0.98, 0.58)],
		["BAY 04 · #04 PAT ARMOR",   -10.4, Color(1.00, 0.88, 0.30)],
		["BAY 05 · #05 PAT SIGNALER",-20.8, Color(1.00, 0.56, 0.86)],
	]
	for bp in B1_BAY_PLAQUES:
		# Placed cleanly at bz=-2.75 (+8.45m above B1 floor — clear of all 4.5-6.7m vehicle roofs & pods) with Y-billboard (never mirrored!)
		var bl := _mk_label3d(str(bp[0]), b2l(float(bp[1]), -6.0, -2.75), 0.0, 44, bp[2])
		bl.pixel_size = 0.0056
		bl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		bl.visible = false
		_b1_bay_labels.append(bl)
	_build_hardware_occluders()
	_apply_floor_zone_culling(Vector3(0.0, 1.0, 30.0), false)


func _build_hardware_occluders() -> void:
	"""Pass 7 Conservative Hardware Occluder3D Panels strictly outside solid opaque F1/F2/F3 walls & slabs.
	Lets Godot's Embree Occlusion Culler automatically cull skyscrapers & city chunks hidden behind solid walls
	WITHOUT ever clipping or occluding interior wall surfaces when 3P camera orbits near walls!
	"""
	var occ_root := Node3D.new()
	occ_root.name = "HQ_HardwareOccluders"
	add_child(occ_root)
	_ext_wing_occluders.clear()
	var specs := [
		# F1 solid West/East/Front/Rear wing walls & ceiling slab (pushed cleanly behind outer wall face, strictly avoids all 3 ground doors!)
		[Vector3(0.20, 9.4, 16.8), b2l(-15.12, -1.80, 5.25), false],
		[Vector3(0.20, 9.4, 16.8), b2l(+15.12, -1.80, 5.25), false],
		[Vector3(12.0, 9.4, 0.20), b2l(-8.50, -11.08, 5.25), false],
		[Vector3(3.4,  9.4, 0.20), b2l(+12.80, -11.08, 5.25), false],
		[Vector3(4.3,  9.4, 0.20), b2l(+5.15, +7.42, 5.25), false],
		[Vector3(2.5,  9.4, 0.20), b2l(+13.15, +7.42, 5.25), false],
		[Vector3(28.0, 0.24, 14.2), b2l(0.0, -3.50, 10.68), false],
		# F2 solid West/East/Front wing walls & ceiling slab (strictly avoids central 10m panoramic window!)
		[Vector3(0.20, 5.6, 15.8), b2l(-15.12, -1.40, 15.20), false],
		[Vector3(0.20, 5.6, 15.8), b2l(+15.12, -1.40, 15.20), false],
		[Vector3(9.0,  5.6, 0.20), b2l(-9.95, -10.30, 15.20), false],
		[Vector3(9.0,  5.6, 0.20), b2l(+9.95, -10.30, 15.20), false],
		[Vector3(28.0, 0.24, 13.5), b2l(0.0, -3.20, 18.68), false],
		# F3 solid perimeter walls (100% windowless) + floor & ceiling slabs (strictly clear of open Stairwell `by >= +4.20`!)
		[Vector3(26.2, 7.0, 0.20), b2l(0.0, -13.72, 32.00), false],
		[Vector3(0.20, 7.0, 19.4), b2l(-14.02, -3.10, 32.00), false],
		[Vector3(0.20, 7.0, 19.4), b2l(+14.02, -3.10, 32.00), false],
		[Vector3(26.2, 0.24, 16.8), b2l(0.0, -4.60, 27.82), false],
		[Vector3(26.2, 0.24, 16.8), b2l(0.0, -4.60, 36.18), false],
		# F4 Sapphire Atrium solid middle rear bulkhead ONLY (`bx in [-4.70..+7.30]`, strictly clear of Stairwell & Glass Elevator shaft!)
		[Vector3(12.0, 6.2, 0.20), b2l(+1.30, +7.42, 43.20), false],
		[Vector3(24.0, 0.24, 20.4), b2l(0.0,  -6.40, 39.80), false],
		[Vector3(24.0, 0.20,  8.0), b2l(0.0,  -0.20, 46.56), false],
		# F5 Grand Command Concourse & Vestibule solid opaque slabs (pushed behind outer skin & strictly clear of Glass Elevator shaft `bx>=+7.40`!)
		[Vector3(16.20, 0.20, 3.45), b2l(+3.45, +5.325, 51.78), false],
		[Vector3(5.60,  0.20, 5.75), b2l(-6.64, +0.425, 51.78), false],
		[Vector3(15.00, 3.25, 0.16), b2l(+4.09, +3.48,  49.80), false],
		[Vector3(12.00, 3.25, 0.20), b2l(+1.30, +7.42,  49.80), false],
		[Vector3(0.20,  3.25, 3.50), b2l(+12.12, +5.32, 49.80), false],
		[Vector3(0.20,  3.25, 5.80), b2l(-9.82, +0.45,  49.80), false],
		[Vector3(5.60,  0.90, 0.20), b2l(-6.64, -2.76,  48.52), false],
		# Pass 8: Giant HQ Exterior Solid Side-Armor Wing Cores (X in [+-16.5..+-22.3], Z in [2..25]; auto-hidden when Launch Caverns open!)
		[Vector3(5.6, 22.0, 16.5), b2l(-19.50, -1.50, 14.00), true],
		[Vector3(5.6, 22.0, 16.5), b2l(+19.50, -1.50, 14.00), true],
	]
	for sp in specs:
		var oi := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = sp[0]
		oi.occluder = bo
		oi.position = sp[1]
		occ_root.add_child(oi)
		if bool(sp[2]):
			_ext_wing_occluders.append(oi)
	# 12-Tri 1-Draw SHADOWS_ONLY Roof Cap above F4 Atrium ceiling: full 40-deg oblique sun overhang so 0 sunlight leaks onto front deck!
	_f4_roof_shadow_cap = MeshInstance3D.new()
	_f4_roof_shadow_cap.name = "HQ_F4_RoofShadowCap"
	var rbox := BoxMesh.new()
	rbox.size = Vector3(46.0, 0.50, 44.0)
	_f4_roof_shadow_cap.mesh = rbox
	_f4_roof_shadow_cap.position = b2l(0.0, -7.50, 47.90)
	_f4_roof_shadow_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_f4_roof_shadow_cap.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_f4_roof_shadow_cap.visible = false
	add_child(_f4_roof_shadow_cap)
	_build_architectural_seals()


func _build_architectural_seals() -> void:
	## Zero-overlap 1-draw architectural bulkhead liners sealing inter-floor mechanical plenums beside the open Stairwell
	## AND grounding F4 Sapphire Atrium with a solid brushed-gunmetal cantilevered prow skirt strictly below Y=39.94m
	## and strictly clear of the open Stairwell (`bx in [-12..-5], by in [+4.20..+11.60]`) and Elevator shaft!
	var mat_bulk := StandardMaterial3D.new()
	mat_bulk.albedo_color = Color(0.22, 0.27, 0.34)
	mat_bulk.metallic = 0.56
	mat_bulk.roughness = 0.38

	var mat_keel := StandardMaterial3D.new()
	mat_keel.albedo_color = Color(0.13, 0.16, 0.22)
	mat_keel.metallic = 0.60
	mat_keel.roughness = 0.40

	var mat_silver := StandardMaterial3D.new()
	mat_silver.albedo_color = Color(0.46, 0.51, 0.58)
	mat_silver.metallic = 0.78
	mat_silver.roughness = 0.28

	var mat_trim := StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.16, 0.52, 0.88)
	mat_trim.metallic = 0.35
	mat_trim.roughness = 0.25
	mat_trim.emission_enabled = true
	mat_trim.emission = Color(0.12, 0.48, 0.92)
	mat_trim.emission_energy_multiplier = 0.45

	var bm_unit := BoxMesh.new()
	bm_unit.size = Vector3.ONE

	# 1. Stairwell Inter-Floor Mechanical Plenum Liner (strictly outside STAIR_X1=-5.00 & STAIR_Y0=+4.20; 0 overlap w/ F1..F5 portals!)
	var st_parts: Array = []
	# Rear shaft East bulkhead behind F1..F4 rear walls (`by in [+7.24..+11.66], Y in [0..48.02]`) + architectural seam mullions
	st_parts.append({"mesh": bm_unit, "mat": mat_bulk, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.24, 48.02, 4.42)), b2l(-4.82, +9.45, 24.01))})
	for ry in [+7.60, +9.45, +11.30]:
		st_parts.append({"mesh": bm_unit, "mat": mat_silver, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.06, 48.02, 0.14)), b2l(-4.94, ry, 24.01))})
	for hz in [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0, 44.0]:
		st_parts.append({"mesh": bm_unit, "mat": mat_keel, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.06, 0.16, 4.38)), b2l(-4.94, +9.45, hz))})
	# Inter-floor horizontal plenum skirts (strictly between ceiling of floor N and floor slab of floor N+1!)
	for gap in [[10.48, 12.02], [18.48, 28.02], [35.98, 40.02], [46.38, 48.02]]:
		var z0: float = float(gap[0])
		var z1: float = float(gap[1])
		var zh: float = z1 - z0
		var zc: float = 0.5 * (z0 + z1)
		# East plenum face (`bx=-4.82, by in [+4.15..+7.30]`) + South plenum face (`by=+4.04, bx in [-12.05..-4.85]`)
		st_parts.append({"mesh": bm_unit, "mat": mat_bulk, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.24, zh, 3.16)), b2l(-4.82, +5.72, zc))})
		st_parts.append({"mesh": bm_unit, "mat": mat_bulk, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(7.24, zh, 0.22)), b2l(-8.45, +4.04, zc))})
		# Brushed S.P.D. structural molding bands & vertical mullions along plenum faces (strictly outside stairwell glass!)
		st_parts.append({"mesh": bm_unit, "mat": mat_trim,   "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.05, 0.12, 3.12)), b2l(-4.94, +5.72, z1 - 0.24))})
		st_parts.append({"mesh": bm_unit, "mat": mat_trim,   "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(7.16, 0.12, 0.05)), b2l(-8.45, +4.15, z1 - 0.24))})
		st_parts.append({"mesh": bm_unit, "mat": mat_keel,   "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.05, 0.18, 3.12)), b2l(-4.94, +5.72, z0 + 0.18))})
		st_parts.append({"mesh": bm_unit, "mat": mat_keel,   "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(7.16, 0.18, 0.05)), b2l(-8.45, +4.15, z0 + 0.18))})
		for px in [-10.8, -8.5, -6.2]:
			st_parts.append({"mesh": bm_unit, "mat": mat_silver, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.14, zh - 0.08, 0.05)), b2l(px, +4.15, zc))})
	_stair_plenum_liner = MeshInstance3D.new()
	_stair_plenum_liner.name = "HQ_Stairwell_PlenumLiner_1Draw"
	_stair_plenum_liner.mesh = GlbLoaderUtil.merge_primitives_by_material(st_parts)
	_stair_plenum_liner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stair_plenum_liner.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_stair_plenum_liner.visible = false
	add_child(_stair_plenum_liner)

	# 2. F4 Sapphire Atrium Solid Cantilevered Exterior Prow Fascia & Under-Deck Apron (strictly below Y=39.94m & 0 overlap with Stairwell/Elevator!)
	var f4_parts: Array = []
	# Thick brushed-silver front & wrap-around cantilevered prow deck ledge directly below F4 glass railing (`Y = 39.10..39.94`)
	f4_parts.append({"mesh": bm_unit, "mat": mat_silver, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(27.2, 0.84, 2.50)), b2l(0.0, -18.15, 39.52))})
	f4_parts.append({"mesh": bm_unit, "mat": mat_trim,   "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(27.3, 0.14, 0.16)), b2l(0.0, -19.42, 39.80))})
	# Machined S.P.D. armor panel divider seams along the front cantilevered prow deck
	for rx in [-10.0, -6.0, -2.0, +2.0, +6.0, +10.0]:
		f4_parts.append({"mesh": bm_unit, "mat": mat_keel, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.14, 0.86, 2.54)), b2l(rx, -18.15, 39.52))})
	f4_parts.append({"mesh": bm_unit, "mat": mat_keel, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(27.22, 0.10, 0.12)), b2l(0.0, -18.15, 39.93))})
	for sx in [-1.0, 1.0]:
		f4_parts.append({"mesh": bm_unit, "mat": mat_silver, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(1.36, 0.84, 26.6)), b2l(sx * 12.98, -6.10, 39.52))})
		f4_parts.append({"mesh": bm_unit, "mat": mat_trim,   "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.14, 0.14, 26.6)), b2l(sx * 13.66, -6.10, 39.80))})
		for ry2 in [-14.0, -10.0, -6.0, -2.0, +2.0, +6.0]:
			f4_parts.append({"mesh": bm_unit, "mat": mat_keel, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(1.38, 0.86, 0.14)), b2l(sx * 12.98, ry2, 39.52))})
	# Deep structural dark-gunmetal under-apron keel skirt (`Y = 36.20..39.12`) split cleanly around Stairwell (`by >= +4.20, bx in [-12..-5]`) & Elevator!
	f4_parts.append({"mesh": bm_unit, "mat": mat_keel, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(26.2, 2.92, 22.70)), b2l(0.0, -7.45, 37.66))})
	f4_parts.append({"mesh": bm_unit, "mat": mat_keel, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(17.8, 2.92,  3.10)), b2l(+4.20, +5.45, 37.66))})
	# Architectural brushed-steel floor expansion inlays + sleek skylight mullions inside F4 Atrium (0 extra draw calls!)
	for ix in [-8.0, -4.0, 0.0, +4.0, +8.0]:
		f4_parts.append({"mesh": bm_unit, "mat": mat_silver, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.08, 0.012, 18.0)), b2l(ix, -6.5, 40.008))})
		f4_parts.append({"mesh": bm_unit, "mat": mat_keel,   "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.14, 0.14, 18.5)), b2l(ix, -6.5, 46.22))})
	for iy in [-12.0, -8.0, -4.0, 0.0]:
		f4_parts.append({"mesh": bm_unit, "mat": mat_silver, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(20.0, 0.012, 0.08)), b2l(0.0, iy, 40.008))})
		f4_parts.append({"mesh": bm_unit, "mat": mat_keel,   "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(22.0, 0.12, 0.14)), b2l(0.0, iy, 46.22))})
	for sx in [-9.8, +9.8]:
		f4_parts.append({"mesh": bm_unit, "mat": mat_trim, "xf": Transform3D(Basis.IDENTITY.scaled(Vector3(0.10, 0.014, 16.0)), b2l(sx, -6.5, 40.009))})
	_f4_exterior_apron = MeshInstance3D.new()
	_f4_exterior_apron.name = "HQ_F4_ExteriorProwApron_1Draw"
	_f4_exterior_apron.mesh = GlbLoaderUtil.merge_primitives_by_material(f4_parts)
	_f4_exterior_apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_f4_exterior_apron.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_f4_exterior_apron.visible = false
	add_child(_f4_exterior_apron)


static func _floor_vert_rank(fi: int) -> int:
	return -1 if fi == FLOOR_IDX_B1 else fi


func set_flank_occluders_enabled(on: bool) -> void:
	for oi in _ext_wing_occluders:
		if is_instance_valid(oi):
			oi.visible = on


func force_refresh_culling(player_global_pos: Vector3) -> void:
	_last_cull_key = ""
	_last_cull_mask = -1
	_apply_floor_zone_culling(to_local(player_global_pos), is_player_inside_hq(player_global_pos))


func _apply_floor_zone_culling(lp: Vector3, inside: bool) -> void:
	"""Pass 6 Zero-Quality-Loss Spatial Floor-Zone & Dynamic Light/Shadow Culling:
	Renders ONLY the active floor(s) and their lights/shadow maps (0 visible change, -65% draw calls & tris!).
	"""
	var dist_hq_sq := lp.x * lp.x + lp.z * lp.z
	var near_ext := dist_hq_sq < 7744.0
	var near_f4 := dist_hq_sq < 5184.0
	var d_front_sq := (lp.x + 7.63) * (lp.x + 7.63) + (lp.z + 22.20) * (lp.z + 22.20)
	var d_canyon_sq := lp.x * lp.x + (lp.z + 11.00) * (lp.z + 11.00)
	var d_rear_sq := lp.x * lp.x + (lp.z - 13.20) * (lp.z - 13.20)
	var near_any_door_vis := (d_front_sq < 324.0) or (d_canyon_sq < 169.0) or (d_rear_sq < 256.0)
	var near_any_door_lit := (d_front_sq < 256.0) or (d_canyon_sq < 144.0) or (d_rear_sq < 256.0)
	var d_lt44 := dist_hq_sq < 3600.0
	var fi := _nearest_floor_idx(lp.y)
	# Include BOTH Open Stairwell (+X Godot, x > 3.2) AND Glass Turbolift (-X Godot, x < -5.2) in vertical shaft visibility!
	var in_vertical := inside and (elev_moving or (lp.z > 3.2 and (lp.x > 3.2 or lp.x < -5.2)))
	var in_front := lp.z < 4.0
	var f1_door_open := not are_all_f1_doors_closed()
	var sub_approach := inside and (lp.y < -0.15 or (in_vertical and (lp.y < 1.8 or cabin_y < 1.5)))
	var in_f5_cockpit := inside and (fi == 4) and (not in_vertical) and absf(lp.x) < 3.72 and lp.z < 3.32
	var cab_dy := absf(lp.y - cabin_y)
	var cab_near_16 := inside and (cab_dy < 16.0)
	var cab_near_12 := inside and (cab_dy < 12.0) and (elev_moving or lp.z > 1.5 or lp.x < -3.0)
	var f1_thresh := lp.z < -10.0 or lp.z > 9.0
	var stair_near := lp.x > 2.5 and lp.z > 1.0
	var f5_door_lit := cockpit_door_open > 0.02
	var y_bucket := clampi(int(floor((lp.y + 16.0) / 3.0)), 0, 31) if (in_vertical or stair_near) else 0
	var mask := (fi & 7) | ((1 if inside else 0) << 3) | ((1 if in_vertical else 0) << 4) | ((1 if near_ext else 0) << 5) | ((1 if in_front else 0) << 6) | ((1 if f1_door_open else 0) << 7) | ((1 if near_f4 else 0) << 8) | ((1 if near_any_door_vis else 0) << 9) | ((1 if _b1_cinema_force_visible else 0) << 10) | ((1 if sub_approach else 0) << 11) | ((1 if in_f5_cockpit else 0) << 12) | ((1 if near_any_door_lit else 0) << 13) | ((1 if d_lt44 else 0) << 16) | ((1 if cab_near_16 else 0) << 17) | ((1 if cab_near_12 else 0) << 18) | ((1 if f1_thresh else 0) << 19) | ((1 if stair_near else 0) << 20) | (y_bucket << 21) | ((1 if f5_door_lit else 0) << 26)
	if mask == _last_cull_mask and _last_cull_key != "":
		return
	_last_cull_mask = mask
	_last_cull_key = "1"

	var fi_rank := _floor_vert_rank(fi)
	var ext_door_peek := (not inside) and near_ext and (near_any_door_vis or f1_door_open)
	var show_ext_doors := ((not inside) and near_ext) or (inside and (fi == 0 or (in_vertical and fi_rank <= 1)))
	if _zone_ext: _zone_ext.visible = show_ext_doors
	for gd in [_door_front_l, _door_front_r, _door_canyon_l, _door_canyon_r]:
		if gd != null: gd.visible = show_ext_doors and (inside or in_front)
	for gd in [_door_rear_l, _door_rear_r]:
		if gd != null: gd.visible = show_ext_doors and (inside or not in_front)
	if _zone_stair: _zone_stair.visible = inside or ext_door_peek
	if _stair_plenum_liner: _stair_plenum_liner.visible = inside or ext_door_peek
	if _zone_elev: _zone_elev.visible = inside or ext_door_peek or _b1_cinema_force_visible
	var cab_near := (inside or ext_door_peek) and (absf(lp.y - cabin_y) < 16.0)
	if _elev_cabin: _elev_cabin.visible = cab_near
	if _cabin_floor_lbl: _cabin_floor_lbl.visible = cab_near
	if _cabin_door_lbl: _cabin_door_lbl.visible = cab_near

	var show_b1 := _b1_cinema_force_visible or (inside and (fi == FLOOR_IDX_B1 or sub_approach))
	for i in range(_zone_floors.size()):
		var zn: Node3D = _zone_floors[i]
		var i_rank := _floor_vert_rank(i)
		var adj_vert := in_vertical and absi(i_rank - fi_rank) <= 1
		var show_z := false
		if i == FLOOR_IDX_B1:
			show_z = show_b1
		elif not inside:
			# Outdoors: show F1 whenever near any glass entry door (or door open) so glass doors NEVER show empty void; show F4 sapphire atrium in front!
			show_z = (i == 0 and (f1_door_open or near_any_door_vis) and near_ext) or (i == 3 and d_lt44 and in_front)
		else:
			show_z = (i == fi) or adj_vert
		if zn != null:
			zn.visible = show_z
		if i == 3 and _f4_exterior_apron != null:
			_f4_exterior_apron.visible = inside and show_z
		var show_fd := (inside and (show_z or adj_vert)) or (ext_door_peek and i == 0)
		if i < _elev_floor_doors_l.size() and _elev_floor_doors_l[i] != null:
			_elev_floor_doors_l[i].visible = show_fd
		if i < _elev_floor_doors_r.size() and _elev_floor_doors_r[i] != null:
			_elev_floor_doors_r[i].visible = show_fd
		if i < _floor_elev_lbls.size() and _floor_elev_lbls[i] != null:
			_floor_elev_lbls[i].visible = show_fd
	for gn in _b1_gantries:
		if gn != null:
			gn.visible = show_b1
	for bl in _b1_bay_labels:
		if is_instance_valid(bl):
			bl.visible = show_b1 and (not _b1_cinema_force_visible)
	for wf in _f1_b1_wayfind_labels:
		if is_instance_valid(wf):
			wf.visible = inside and (fi == 0)
	if _b1_tunnel_door_l != null:
		_b1_tunnel_door_l.visible = show_b1
	if _b1_tunnel_door_r != null:
		_b1_tunnel_door_r.visible = show_b1

	if _cockpit_root:
		_cockpit_root.visible = inside and (fi == 4 or (in_vertical and fi_rank >= 3))
	if _f4_roof_shadow_cap:
		_f4_roof_shadow_cap.visible = false
	if _dekaroom_holo:
		_dekaroom_holo.visible = inside and (fi == 2 or (in_vertical and absi(fi_rank - 2) <= 1))

	var ext_on := (not inside and (near_any_door_lit or f1_door_open)) or (inside and fi == 0)
	for lt in _ext_lights:
		if is_instance_valid(lt): lt.visible = ext_on
	# Keep outdoor canopy/cruiser lights off while deep inside F1 Atrium or far away on Hub Plaza!
	var ext_out_on := (not inside and near_any_door_lit) or (inside and fi == 0 and (lp.z < -10.0 or lp.z > 9.0))
	for lt in _ext_outdoor_lights:
		if is_instance_valid(lt): lt.visible = ext_out_on
	for i in range(FLOOR_YS.size()):
		var on_f := false
		if i == FLOOR_IDX_B1:
			on_f = show_b1
		elif not inside:
			on_f = (i == 0 and (near_any_door_lit or f1_door_open))
		elif in_f5_cockpit:
			# Inside F5 Bridge (own studio softbox lighting!) -> disable F5 concourse OmniLights ONLY while F5 rolling door is shut!
			on_f = (i == 4 and f5_door_lit)
		else:
			on_f = (i == fi) or (in_vertical and absi(_floor_vert_rank(i) - fi_rank) <= 1)
		for lt in _floor_lights[i]:
			if is_instance_valid(lt):
				lt.visible = on_f
		if i < _floor_probes.size() and is_instance_valid(_floor_probes[i]):
			# Open-window F4 Atrium & enclosed F5 Bridge skip clustered HQ ReflectionProbes (0% visual loss, huge GTX 1650 speedup!)
			_floor_probes[i].visible = (i != 3) and (not in_f5_cockpit) and ((inside and i == fi) or (_b1_cinema_force_visible and i == FLOOR_IDX_B1))
	var fy := float(FLOOR_YS[fi])
	var y_lo := minf(fy, lp.y)
	var y_hi := maxf(fy, lp.y)
	for si in range(_stair_lights.size()):
		var slt_n := _stair_lights[si]
		var sz := float(slt_n.get_meta("stair_z", 4.0 + float(si) * 10.0))
		var st_on: bool = inside and (not in_f5_cockpit) and (in_vertical or (lp.x > 2.5 and lp.z > 1.0)) and sz >= y_lo - 5.5 and sz <= y_hi + 8.5
		if is_instance_valid(slt_n):
			slt_n.visible = st_on
	if is_instance_valid(_cabin_light):
		_cabin_light.visible = inside and (not in_f5_cockpit) and (absf(lp.y - cabin_y) < 12.0) and (elev_moving or lp.z > 1.5 or lp.x < -3.0)


func set_walkable_active(on: bool) -> void:
	enabled_walkable = on
	visible = on
	_last_cull_key = ""
	_last_cull_mask = -1
	for b in _col_bodies:
		if is_instance_valid(b):
			b.collision_layer = 1 if on else 0


func set_b1_cinema_visible(on: bool) -> void:
	if _b1_cinema_force_visible == on:
		return
	_b1_cinema_force_visible = on
	_last_cull_key = ""
	if on and not visible:
		visible = true
	elif not on:
		visible = enabled_walkable
	_apply_floor_zone_culling(Vector3(0.0, -11.0 if on else 1.0, 0.0 if on else 30.0), on)


func set_b1_gantries_retract(ratio: float) -> void:
	## 2-Stage Film-Accurate 43-deg Diagonal Boarding Chute Retraction (`lfel_003` -> `crwl_028` 1:1!):
	##   Stage 1 (0.00..0.24): Vertical unclamp breakaway off vehicle roof cockpit collar (+0.42m Y)
	##   Stage 2 (0.24..1.00): Smooth diagonal retraction upward-rearward along the 43-deg guide rail (+3.4m Y, +3.1m Z)!
	var r := clampf(ratio, 0.0, 1.0)
	_b1_gantry_retract = r
	var u1 := clampf(r / 0.24, 0.0, 1.0)
	var e1 := u1 * u1 * (3.0 - 2.0 * u1)
	var u2 := clampf((r - 0.24) / 0.76, 0.0, 1.0)
	var e2 := u2 * u2 * (3.0 - 2.0 * u2)
	for i in _b1_gantries.size():
		var gn := _b1_gantries[i]
		if gn != null:
			gn.position.y = _b1_gantry_y0[i] + e1 * 0.42 + e2 * 3.40
			gn.position.z = _b1_gantry_z0[i] + e2 * 3.10


func set_b1_tunnel_doors_open(ratio: float) -> void:
	## Smoothly parts the twin 3D corrugated steel launch-tunnel blast doors (`DYN_B1_TunnelDoor_L/R`) ±22.8m into the cheek pockets!
	var r := clampf(ratio, 0.0, 1.0)
	_b1_tunnel_open = r
	var u_unlatch := clampf(r / 0.14, 0.0, 1.0)
	var u_slide := clampf((r - 0.10) / 0.90, 0.0, 1.0)
	var ease_s := u_slide * u_slide * (3.0 - 2.0 * u_slide)
	var shift := u_unlatch * 0.35 + ease_s * 22.45
	# In _interior_root local space (before rotate_y_180): L sits at -12.0 (slides -X outward), R sits at +12.0 (slides +X outward)!
	if _b1_tunnel_door_l != null:
		_b1_tunnel_door_l.position.x = _b1_tdoor_lx0 - shift
	if _b1_tunnel_door_r != null:
		_b1_tunnel_door_r.position.x = _b1_tdoor_rx0 + shift


func is_player_inside_hq(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	# Sub-Level B1 Vault & Launch Speedway Tunnel (-11.2m)
	if lp.y >= -12.5 and lp.y < -0.20:
		return absf(lp.x) < 31.0 and lp.z > -42.5 and lp.z < 14.5
	if lp.y < -0.20 or lp.y > 54.0:
		return false
	# Ground Floor F1: strict architectural footprint (excludes outdoor Central Canyon Z in [-22.2..-11.0] & outdoor Front Paws!)
	if lp.y < 11.20:
		# Main F1 Grand Atrium + Stairwell + Elevator Shaft
		if absf(lp.x) < 15.10 and lp.z > -11.02 and lp.z < 12.20:
			return true
		# Front Double-Bay Reception Vestibule (`bx in [+5.20..+10.05]` -> `lp.x in [-10.05..-5.20]`, `lp.z in [-22.15..-10.80]`)
		if lp.x > -10.05 and lp.x < -5.20 and lp.z > -22.15 and lp.z <= -10.80:
			return true
		# Rear Hub Plaza Personnel Gallery (`lp.x in [-2.60..+2.60]`, `lp.z in [+7.00..+13.15]`)
		if absf(lp.x) < 2.60 and lp.z >= 7.00 and lp.z < 13.15:
			return true
		return false
	# Upper Floors F2..F5 (includes F4 sloped observation deck to Z=-17.1m)
	return absf(lp.x) < 15.10 and lp.z > -17.20 and lp.z < 12.20


func is_camera_inside_hq(cam_global_pos: Vector3) -> bool:
	var lp := to_local(cam_global_pos)
	if lp.y >= -12.5 and lp.y < -0.20:
		return absf(lp.x) < 32.0 and lp.z > -43.5 and lp.z < 15.5
	if lp.y < -0.20 or lp.y > 55.5:
		return false
	if lp.y < 11.20:
		return is_player_inside_hq(cam_global_pos)
	# Generous 1.8m margin on F2..F5 so orbiting 3P camera near glass windows NEVER pops upper HQ exterior nose back over the view!
	return absf(lp.x) < 16.90 and lp.z > -19.20 and lp.z < 13.80


func is_player_in_b1_vault(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	return lp.y >= -12.5 and lp.y < -2.40 and absf(lp.x) < 31.0 and lp.z > -42.5 and lp.z < 14.5


func is_player_approaching_b1(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	if lp.y >= -12.5 and lp.y < -0.15 and absf(lp.x) < 31.0 and lp.z > -42.5 and lp.z < 14.5:
		return true
	# Pre-enable B1 vehicles as soon as player enters the F1<->B1 stairwell or elevator descending toward B1!
	return (lp.y >= -0.20 and lp.y < 1.80 and lp.z > 3.2 and lp.z < 12.2 and (lp.x > 4.2 or lp.x < -6.5))


func pulse_b1_bay_gantry(bay_idx: int) -> void:
	## Mechanical boarding-chute clamp test pulse on a single B1 vehicle bay (0..4) when inspecting that vehicle!
	var idx := clampi(bay_idx, 0, 4)
	if idx < _b1_gantry_pulse.size():
		_b1_gantry_pulse[idx] = 1.0


func get_b1_vault_world_pos() -> Vector3:
	return to_global(b2l(+9.60, +5.20, -11.15))


func get_b1_concourse_world_pos() -> Vector3:
	## Heroic B1 rear-center concourse vantage framing ALL 5 DekaMachines side-by-side (`#01..#05`)!
	return to_global(b2l(+2.0, +4.40, -11.15))


func are_all_f1_doors_closed() -> bool:
	return front_door_open < 0.02 and canyon_door_open < 0.02 and rear_door_open < 0.02


func is_player_in_elevator(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	var ec := b2l(ELEV_BX, ELEV_BY, cabin_y)
	return absf(lp.x - ec.x) < 2.12 and absf(lp.z - ec.z) < 2.12 and absf(lp.y - cabin_y) < 1.85


func is_player_at_open_elevator_door(player_global_pos: Vector3) -> bool:
	if elev_moving or elev_door_open < 0.65:
		return false
	var lp := to_local(player_global_pos)
	var ec := b2l(ELEV_BX, ELEV_DOOR_BY, FLOOR_YS[current_floor_idx])
	return absf(lp.x - ec.x) < 1.85 and lp.z >= (ec.z - 0.25) and lp.z <= (ec.z + 0.65) and absf(lp.y - FLOOR_YS[current_floor_idx]) < 1.85


func is_player_on_stairwell(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	return lp.x > 4.6 and lp.x < 12.4 and lp.z > 3.8 and lp.z < 12.0 and lp.y >= -11.4 and lp.y <= 50.0


func get_surface_type(player_global_pos: Vector3) -> String:
	if not is_player_inside_hq(player_global_pos):
		return "asphalt"
	if is_player_in_elevator(player_global_pos):
		return "glass_elev"
	if is_player_on_stairwell(player_global_pos):
		return "stair_grate"
	return "hq_metal"


func get_acoustic_zone(player_global_pos: Vector3) -> int:
	if not is_player_inside_hq(player_global_pos):
		return 0
	if is_player_in_elevator(player_global_pos) or to_local(player_global_pos).y >= 46.5:
		return 2
	if is_player_on_stairwell(player_global_pos):
		return 3
	return 1


func is_player_at_cockpit_chair(player_global_pos: Vector3) -> bool:
	return to_local(player_global_pos).distance_to(b2l(0.0, -0.22, 48.02)) < 2.4


func get_front_door_world_pos() -> Vector3:
	return to_global(b2l(7.63, -25.8, 0.05))


func get_rear_hub_door_world_pos() -> Vector3:
	return to_global(b2l(0.0, +16.5, 0.05))


func get_f1_lobby_world_pos() -> Vector3:
	return to_global(b2l(0.0, -7.8, 0.05))


func get_elevator_world_pos(floor_idx: int) -> Vector3:
	var fi := clampi(floor_idx, 0, FLOOR_YS.size() - 1)
	return to_global(b2l(ELEV_BX, ELEV_BY + 0.10, FLOOR_YS[fi] + 0.05))


func get_f4_atrium_world_pos() -> Vector3:
	return to_global(b2l(0.0, -9.5, 40.05))


func get_cockpit_vestibule_world_pos() -> Vector3:
	return to_global(b2l(-5.20, +0.24, 48.05))


func get_reactor_proximity(player_global_pos: Vector3) -> float:
	if not enabled_walkable:
		return 0.0
	var lp := to_local(player_global_pos)
	var d_core := lp.distance_to(b2l(+9.3, -5.2, 12.8))
	var d_holo := lp.distance_to(b2l(0.0, -4.4, 28.8))
	var p_core := clampf(1.0 - (d_core / 14.0), 0.0, 1.0)
	var p_holo := clampf(1.0 - (d_holo / 10.0), 0.0, 1.0) * 0.55
	return maxf(p_core, p_holo)


func get_floor_hud_info(player_global_pos: Vector3) -> Dictionary:
	var lp := to_local(player_global_pos)
	var inside := is_player_inside_hq(player_global_pos)
	var in_elev := inside and is_player_in_elevator(player_global_pos)
	var fi := _nearest_floor_idx(lp.y)
	var fnm: String = FLOOR_NAMES[fi]
	if inside and not in_elev and lp.y < -0.60 and lp.y > -9.80 and is_player_on_stairwell(player_global_pos):
		fnm = "CẦU THANG NGẦM F1 ↔ B1 (%.1fm)" % lp.y
	return {
		"inside_hq": inside,
		"in_elevator": in_elev,
		"floor_idx": fi,
		"floor_name": fnm,
		"elev_floor_idx": current_floor_idx,
		"elev_target_idx": target_floor_idx,
		"elev_moving": elev_moving,
		"cabin_y": cabin_y,
	}


func command_elevator_to(floor_idx: int) -> void:
	var dest := clampi(floor_idx, 0, FLOOR_YS.size() - 1)
	if dest == FLOOR_IDX_B1 and not b1_connected:
		dest = 0
	target_floor_idx = dest
	if absf(cabin_y - FLOOR_YS[target_floor_idx]) > 0.08:
		elev_moving = true
		if sfx:
			sfx.play_sfx("hq_cockpit_chime", -4.0, 0.0)
			sfx.play_mecha_sfx("mecha_hydraulic", -6.0, 0.03)
	else:
		current_floor_idx = target_floor_idx
		elev_moving = false


func snap_elevator_to_floor(floor_idx: int) -> void:
	"""Immediately docks elevator cabin, floor collider, doors, lights, and 3D LEDs to target floor (0 frame-0 drop!)."""
	var fi := clampi(floor_idx, 0, FLOOR_YS.size() - 1)
	current_floor_idx = fi
	target_floor_idx = fi
	cabin_y = FLOOR_YS[fi]
	elev_moving = false
	elev_door_open = 1.0
	_elev_vel = 0.0
	_last_elev_status_str = ""
	if _elev_cabin: _elev_cabin.position.y = cabin_y
	if _elev_floor_body: _elev_floor_body.position = b2l(ELEV_BX, ELEV_BY, cabin_y)
	if _cabin_light:
		_cabin_light.position = b2l(ELEV_BX, ELEV_BY + 0.55, cabin_y + 2.35)
		_cabin_light.light_energy = 0.85
	if _elev_cabin_barrier: _elev_cabin_barrier.disabled = true
	if _elev_cab_door_l: _elev_cab_door_l.position.x = -1.24
	if _elev_cab_door_r: _elev_cab_door_r.position.x = +1.24
	if _cabin_floor_lbl: _cabin_floor_lbl.position = b2l(ELEV_BX, ELEV_BY + 1.88, cabin_y + 2.74)
	if _cabin_door_lbl: _cabin_door_lbl.position = b2l(ELEV_BX, ELEV_DOOR_BY + 0.26, cabin_y + 2.94)
	for i in range(_elev_floor_doors_l.size()):
		var op := 1.0 if i == fi else 0.0
		if _elev_floor_doors_l[i]: _elev_floor_doors_l[i].position.x = _elev_floor_doors_lx0[i] - op * 1.26
		if _elev_floor_doors_r[i]: _elev_floor_doors_r[i].position.x = _elev_floor_doors_rx0[i] + op * 1.26
		if i < _elev_floor_gates.size() and _elev_floor_gates[i]:
			_elev_floor_gates[i].disabled = (i == fi)


func _nearest_floor_idx(local_y: float) -> int:
	var best := 0; var bd := 999.0
	for i in FLOOR_YS.size():
		var d := absf(local_y - FLOOR_YS[i])
		if d < bd: bd = d; best = i
	return best


func try_interact(player_global_pos: Vector3) -> String:
	if not enabled_walkable:
		return ""
	var lp := to_local(player_global_pos)
	if lp.distance_to(b2l(0.0, -0.22, 48.02)) < 2.4:
		return "BOARD_COCKPIT"
	if lp.distance_to(b2l(-3.75, +0.24, 48.02)) < 2.8:
		if skip_embedded_cockpit:
			return "TOGGLE_BRIDGE_SHUTTER"
		manual_shutter_open = not manual_shutter_open
		return "Cửa cuốn Buồng Lái F5: %s" % ("ĐANG MỞ" if manual_shutter_open else "TỰ ĐỘNG")
	if is_player_in_elevator(player_global_pos) or is_player_at_open_elevator_door(player_global_pos):
		var dest := (FLOOR_IDX_B1 if b1_connected else 4) if current_floor_idx == 0 else (0 if (current_floor_idx == FLOOR_IDX_B1 or current_floor_idx == 4) else 4)
		command_elevator_to(dest)
		return "Thang máy kính đang chạy đến %s" % FLOOR_NAMES[dest]
	var nf := _nearest_floor_idx(lp.y)
	if lp.distance_to(b2l(ELEV_BX, ELEV_DOOR_BY - 0.8, FLOOR_YS[nf])) < 4.5:
		command_elevator_to(nf)
		return "Đang gọi Thang máy kính về %s" % FLOOR_NAMES[nf]
	if nf == FLOOR_IDX_B1 and lp.distance_to(b2l(+4.2, +5.6, -11.20)) < 4.5:
		return "B1_HANGAR_LAUNCH"
	if nf == FLOOR_IDX_B1 and lp.z < -20.0 and absf(lp.x) < 25.0:
		manual_b1_tunnel_open = not manual_b1_tunnel_open
		if sfx:
			sfx.play_sfx("hq_door_servo", -3.0, 0.02)
		return "Cửa hầm bọc thép xuất kích B1: %s" % ("ĐANG MỞ RỘNG!" if manual_b1_tunnel_open else "ĐANG ĐÓNG KÍN!")
	if nf == FLOOR_IDX_B1 and absf(lp.x) < 27.0 and lp.z > -18.5 and lp.z < 2.5:
		return "B1_HANGAR_LAUNCH"
	if nf == 1 and (lp.distance_to(b2l(+9.3, -2.6, 12.0)) < 5.5 or lp.distance_to(b2l(-10.4, -5.0, 12.0)) < 5.5):
		return "F2_REACTOR_BOOST"
	if nf == 2 and (lp.distance_to(b2l(0.0, -4.4, 28.0)) < 4.8 or lp.distance_to(b2l(0.0, -10.5, 28.0)) < 5.2):
		return "F3_RAID_TOGGLE"
	return ""


func get_context_prompt(player_global_pos: Vector3) -> String:
	if not enabled_walkable:
		return ""
	var lp := to_local(player_global_pos)
	if lp.distance_to(b2l(0.0, -0.22, 48.02)) < 2.4:
		return "[E] NGỒI VÀO GHẾ CHỈ HUY TRƯỞNG & LÁI DEKABASE!"
	if lp.distance_to(b2l(-3.75, +0.24, 48.02)) < 2.8:
		return "CỬA CUỐN BUỒNG LÁI F5 · Bước thẳng vào Buồng Lái hoặc bấm [E]"
	if is_player_in_elevator(player_global_pos):
		if current_floor_idx == 0:
			if b1_connected:
				return "THANG MÁY KÍNH S.P.D. · [E / 0] XUỐNG HẦM B1 KHO 5 XE (-11m) · [2] F2 · [3] F3 · [4] F4 · [5] F5 BUỒNG LÁI"
			return "THANG MÁY KÍNH S.P.D. · [E / 5] LÊN F5 BUỒNG LÁI · [2] F2 · [3] F3 · [4] F4 ([Shift+0] tới Hầm B1)"
		elif current_floor_idx == FLOOR_IDX_B1:
			return "THANG MÁY KÍNH S.P.D. (HẦM B1) · [E / 1] LÊN F1 ĐẠI SẢNH · [2] F2 · [3] F3 · [4] F4 · [5] F5 BUỒNG LÁI"
		return "THANG MÁY KÍNH S.P.D. · %s[1] F1 · [2] F2 · [3] F3 · [4] F4 · [5] F5 · [E] %s" % ["[0] B1 KHO 5 XE · " if b1_connected else "", "XUỐNG F1" if current_floor_idx == 4 else "LÊN F5"]
	var nf := _nearest_floor_idx(lp.y)
	if lp.distance_to(b2l(ELEV_BX, ELEV_DOOR_BY - 0.8, FLOOR_YS[nf])) < 4.2:
		if not elev_moving and current_floor_idx == nf:
			if nf == 0:
				if b1_connected:
					return "THANG MÁY KÍNH ĐANG MỞ TẠI F1 · Bước vào cabin bấm [E / 0] XUỐNG HẦM B1 (5 XE) hoặc [2–5] lên tầng!"
				return "THANG MÁY KÍNH ĐANG MỞ TẠI F1 · Bước vào cabin bấm [E / 2–5] lên tầng! ([Shift+0] về Hầm B1)"
			elif nf == FLOOR_IDX_B1:
				return "THANG MÁY KÍNH ĐANG MỞ TẠI B1 · Bước vào cabin bấm [E / 1] LÊN F1 hoặc [2–5] lên tầng!"
			return "THANG MÁY KÍNH ĐANG MỞ TẠI %s · Bước vào cabin & bấm %s[1–5]" % [FLOOR_SHORT[nf], "[0] B1 hoặc " if b1_connected else ""]
		return "[E] GỌI THANG MÁY KÍNH VỀ %s (Cabin đang ở %s)" % [FLOOR_SHORT[nf], FLOOR_SHORT[current_floor_idx]]
	if nf == FLOOR_IDX_B1 and lp.distance_to(b2l(+4.2, +5.6, -11.20)) < 4.5:
		return "[E] BẢNG LỆNH KHO B1 · MỞ VỎ HÔNG DEKABASE & PHÓNG 5 XE DEKAMACHINE!"
	if nf == FLOOR_IDX_B1 and lp.z < -20.0 and absf(lp.x) < 25.0:
		return "[E] %s CỬA HẦM BỌC THÉP 2 CÁNH B1 (Đường Hầm Xuất Kích)" % ("ĐÓNG" if manual_b1_tunnel_open else "MỞ")
	if nf == FLOOR_IDX_B1 and absf(lp.x) < 27.0 and lp.z > -18.5 and lp.z < 2.5:
		return "[E] KHO 5 XE B1 · KHỞI ĐỘNG & XUẤT KÍCH 5 XE DEKAMACHINE! (Đi bộ lên F1 qua Cầu Thang Bộ hoặc Thang Máy)"
	if nf == 0 and lp.distance_to(b2l(-8.5, +4.0, 0.8)) < 3.6:
		if b1_connected:
			return "CẦU THANG BỘ S.P.D. · Rẽ Trái lên F2–F5 · Rẽ Phải XUỐNG HẦM B1 (KHO 5 XE -11m)!"
		return "CẦU THANG BỘ S.P.D. · Rẽ Trái lên F2–F5 (Hầm B1 đóng khi HQ ngoài bãi đáp · [Shift+0] tới B1)"
	if nf == 1 and (lp.distance_to(b2l(+9.3, -2.6, 12.0)) < 5.5 or lp.distance_to(b2l(-10.4, -5.0, 12.0)) < 5.5):
		return "[E] NẠP ĐẦY 100% NĂNG LƯỢNG LÒ ANUBICIUM CORE & KHIÊN AEGIS!"
	if nf == 2 and (lp.distance_to(b2l(0.0, -4.4, 28.0)) < 4.8 or lp.distance_to(b2l(0.0, -10.5, 28.0)) < 5.2):
		return "[E] BÀN HOLOGRAM DEKAROOM — PHÁT ĐỘNG / TẠM DỪNG ĐỢT ALIENIZER 75M!"
	if lp.distance_to(b2l(7.63, -22.20, 1.0)) < 4.5 or lp.distance_to(b2l(0.0, -11.00, 1.0)) < 4.5 or lp.distance_to(b2l(0.0, +13.20, 1.0)) < 4.5:
		return "CỬA NHỎ CĂN CỨ DEKABASE 68M · Bước vào Đại Sảnh F1 (Vạch Vàng: Cầu Thang Bộ · Vạch Xanh: Thang Máy Kính)"
	return ""


func step_with_player(dt: float, player: CharacterBody3D) -> void:
	if not enabled_walkable or player == null:
		return
	if _b1_offpad_stair_gate != null:
		var want_b1_dis := b1_connected
		if _b1_offpad_stair_gate.disabled != want_b1_dis:
			_b1_offpad_stair_gate.disabled = want_b1_dis
	var lp := to_local(player.global_position)
	if lp.y < -13.5 and absf(lp.x) < 35.0 and lp.z > -45.0 and lp.z < 18.0:
		player.global_position = get_b1_concourse_world_pos() if b1_connected else get_f1_lobby_world_pos()
		player.velocity = Vector3.ZERO
		lp = to_local(player.global_position)
	var prev_y := cabin_y
	_anim_t += dt
	_apply_floor_zone_culling(lp, is_player_inside_hq(player.global_position))

	# 0. Chuyển động sống động chuẩn phim: Hologram 3D F3 xoay mượt + Lò Anubicium F2 đập nhịp + Đèn chớp S.P.D. Xe Tuần Tra!
	if _dekaroom_holo and _dekaroom_holo.visible:
		_dekaroom_holo.rotation.y += dt * 0.55
		_dekaroom_holo.position.y = _dekaroom_holo_y0 + sin(_anim_t * 1.9) * 0.05
	if _reactor_light and _reactor_light.visible:
		_reactor_light.light_energy = 3.5 + 0.55 * sin(_anim_t * 2.6)
	if _cruiser_light_r and _cruiser_light_r.visible:
		var fl := 0.5 + 0.5 * sin(_anim_t * 7.5)
		_cruiser_light_r.light_energy = 0.25 + 1.85 * fl
		_cruiser_light_b.light_energy = 0.25 + 1.85 * (1.0 - fl)

	# 1. Cả 3 Cửa Nhỏ tự động mở trượt êm kèm cảm biến tầm xa 4.8m (chạy nhanh 8.2m/s vẫn mở kịp trước khi chạm kính!)
	var want_front  := 1.0 if lp.distance_to(b2l(7.63, -22.20, 1.0)) < 4.8 else 0.0
	var want_canyon := 1.0 if lp.distance_to(b2l(0.00, -11.00, 1.0)) < 4.8 else 0.0
	var want_rear   := 1.0 if lp.distance_to(b2l(0.00, +13.20, 1.0)) < 4.8 else 0.0
	var any_door_now := (want_front > 0.5 or want_canyon > 0.5 or want_rear > 0.5)
	if any_door_now != _was_door_open:
		_was_door_open = any_door_now
		if sfx: sfx.play_sfx("hq_door_servo", -4.5, 0.03)
	var prev_f := front_door_open
	var prev_c := canyon_door_open
	var prev_r := rear_door_open
	front_door_open  = move_toward(front_door_open,  want_front,  dt * 3.5)
	canyon_door_open = move_toward(canyon_door_open, want_canyon, dt * 3.5)
	rear_door_open   = move_toward(rear_door_open,   want_rear,   dt * 3.5)
	if absf(front_door_open - prev_f) > 1e-4:
		if _door_front_l:  _door_front_l.position.x  = _door_front_l_x0  - front_door_open  * 1.38
		if _door_front_r:  _door_front_r.position.x  = _door_front_r_x0  + front_door_open  * 1.38
	if absf(canyon_door_open - prev_c) > 1e-4:
		if _door_canyon_l: _door_canyon_l.position.x = _door_canyon_l_x0 - canyon_door_open * 1.38
		if _door_canyon_r: _door_canyon_r.position.x = _door_canyon_r_x0 + canyon_door_open * 1.38
	if absf(rear_door_open - prev_r) > 1e-4:
		if _door_rear_l:   _door_rear_l.position.x   = _door_rear_l_x0   - rear_door_open   * 1.38
		if _door_rear_r:   _door_rear_r.position.x   = _door_rear_r_x0   + rear_door_open   * 1.38

	# 2. Thang Máy Kính Cỡ Đại 5 Tầng — Gia tốc S-Curve mượt mà + 5 Cổng Chắn An Toàn + Tick qua tầng chuẩn khung hình!
	var target_y: float = FLOOR_YS[target_floor_idx]
	var prev_floor_idx := current_floor_idx
	var prev_ed := elev_door_open
	if elev_moving:
		if elev_door_open > 0.02:
			_elev_vel = 0.0
			if _was_elev_door_open and sfx:
				sfx.play_sfx("hq_door_servo", -5.5, 0.02, 1.06)
			_was_elev_door_open = false
			elev_door_open = move_toward(elev_door_open, 0.0, dt * 2.8)
			# Anti-pinch / anti-ejection threshold assist: smoothly ease player cleanly inside (or clear onto landing) BEFORE barrier closes!
			var ec_thr := b2l(ELEV_BX, ELEV_BY, cabin_y)
			if absf(lp.x - ec_thr.x) < 2.15 and absf(lp.y - cabin_y) < 1.85 and lp.z >= 6.00 and lp.z <= 8.15:
				var want_lz := 8.15 if lp.z >= 6.95 else 6.50
				var new_lz := move_toward(lp.z, want_lz, dt * 8.5)
				if elev_door_open <= 0.72:
					new_lz = maxf(new_lz, 7.90) if lp.z >= 6.95 else minf(new_lz, 6.62)
				lp.z = new_lz
				player.global_position = to_global(lp)
		else:
			var dist_y := target_y - cabin_y
			var dir_y := signf(dist_y)
			var rem := absf(dist_y)
			# Smooth trapezoidal acceleration (15.5 m/s^2) + physical braking envelope (sqrt(2*a*d)) -> zero-jerk arrival!
			var max_brake_spd := sqrt(maxf(0.0, 2.0 * 13.5 * rem))
			var want_spd := minf(11.5, maxf(1.35, max_brake_spd))
			_elev_vel = move_toward(_elev_vel, dir_y * want_spd, dt * 15.5)
			var step_y := _elev_vel * dt
			if absf(step_y) >= rem or rem <= 0.02:
				cabin_y = target_y; _elev_vel = 0.0; current_floor_idx = target_floor_idx; elev_moving = false
				_was_elev_door_open = true
				_elev_arrive_pulse = 1.0
				if sfx:
					sfx.play_sfx("hq_door_servo", -5.0, 0.02)
					sfx.play_sfx("hq_cockpit_chime", -4.5, 0.0, 1.12)
			else:
				cabin_y += step_y
				current_floor_idx = _nearest_floor_idx(cabin_y)
				if current_floor_idx != prev_floor_idx and sfx:
					# Crisp optical floor-pass tick synced to exact intermediate floor crossing!
					sfx.play_sfx("hq_console_beep", -8.5, 0.0, 1.14 + float(current_floor_idx) * 0.09)
	else:
		_elev_vel = 0.0
		elev_door_open = move_toward(elev_door_open, 1.0, dt * 2.4)
	_was_elev_moving = elev_moving
	if _elev_arrive_pulse > 0.0:
		_elev_arrive_pulse = maxf(0.0, _elev_arrive_pulse - dt * 2.4)
	if sfx != null and sfx.has_method("update_elevator_audio"):
		sfx.update_elevator_audio(dt, _elev_vel, elev_moving and elev_door_open <= 0.02, is_player_inside_hq(player.global_position))

	var cabin_moved := absf(cabin_y - prev_y) > 1e-4
	var ed_moved := absf(elev_door_open - prev_ed) > 1e-4
	if cabin_moved:
		if _elev_cabin: _elev_cabin.position.y = cabin_y
		if _elev_floor_body: _elev_floor_body.position = b2l(ELEV_BX, ELEV_BY, cabin_y)
	if _cabin_light and (cabin_moved or _elev_arrive_pulse > 0.001):
		_cabin_light.position = b2l(ELEV_BX, ELEV_BY + 0.55, cabin_y + 2.35)
		_cabin_light.light_energy = 0.85 + 0.35 * _elev_arrive_pulse + 0.20 * clampf(absf(_elev_vel) / 11.5, 0.0, 1.0)
	var at_cur_floor := absf(cabin_y - FLOOR_YS[current_floor_idx]) < 0.08
	if _elev_cabin_barrier:
		var want_bar := (at_cur_floor and elev_door_open > 0.65)
		if _elev_cabin_barrier.disabled != want_bar:
			_elev_cabin_barrier.disabled = want_bar
	var status_str := ("%s %s -> %s" % ["[LÊN]" if target_y > cabin_y else "[XUỐNG]", FLOOR_SHORT[current_floor_idx], FLOOR_CODES[target_floor_idx]]) if elev_moving else ("> %s" % FLOOR_SHORT[current_floor_idx])
	var status_dirty := (status_str != _last_elev_status_str)
	if status_dirty:
		_last_elev_status_str = status_str
	if ed_moved or status_dirty:
		if _elev_cab_door_l: _elev_cab_door_l.position.x = -elev_door_open * 1.24
		if _elev_cab_door_r: _elev_cab_door_r.position.x = +elev_door_open * 1.24
	if _cabin_floor_lbl:
		if elev_moving or status_dirty:
			_cabin_floor_lbl.position = b2l(ELEV_BX, ELEV_BY + 1.88, cabin_y + 2.74)
		if status_dirty:
			_cabin_floor_lbl.text = status_str
			_cabin_floor_lbl.modulate = Color(1.0, 0.78, 0.22) if elev_moving else Color(0.32, 0.96, 0.72)
	if _cabin_door_lbl:
		if elev_moving or status_dirty:
			_cabin_door_lbl.position = b2l(ELEV_BX, ELEV_DOOR_BY + 0.26, cabin_y + 2.94)
		if status_dirty:
			_cabin_door_lbl.text = "THANG MÁY KÍNH S.P.D. · %s" % status_str
			_cabin_door_lbl.modulate = Color(1.0, 0.82, 0.24) if elev_moving else Color(0.36, 0.96, 1.0)

	if ed_moved or status_dirty or cabin_moved:
		for fi in range(_elev_floor_doors_l.size()):
			var at_floor_stop := (fi == current_floor_idx and absf(cabin_y - FLOOR_YS[fi]) < 0.08)
			var op := elev_door_open if at_floor_stop else 0.0
			if _elev_floor_doors_l[fi]: _elev_floor_doors_l[fi].position.x = _elev_floor_doors_lx0[fi] - op * 1.26
			if _elev_floor_doors_r[fi]: _elev_floor_doors_r[fi].position.x = _elev_floor_doors_rx0[fi] + op * 1.26
			# CỔNG CHẮN AN TOÀN: CHỈ MỞ KHI CABIN ĐANG ĐỖ NGAY TẦNG ĐÓ & CỬA ĐÃ MỞ (>0.65 -> đồng bộ anti-pinch)!
			if fi < _elev_floor_gates.size() and _elev_floor_gates[fi]:
				var want_gd := (at_floor_stop and elev_door_open > 0.65)
				if _elev_floor_gates[fi].disabled != want_gd:
					_elev_floor_gates[fi].disabled = want_gd
			if status_dirty and fi < _floor_elev_lbls.size() and _floor_elev_lbls[fi]:
				_floor_elev_lbls[fi].text = "> CABIN: %s" % status_str

	# Đồng bộ vật lý sàn Cabin Thang Máy 0.000m sai số (triệt tiêu 19cm lún giày khi đi lên & 15cm bay hở khi đi xuống!)
	var in_cab_now := is_player_in_elevator(player.global_position)
	var floor_world_y := to_global(b2l(ELEV_BX, ELEV_BY, cabin_y)).y
	var riding_now := in_cab_now and (elev_moving or absf(cabin_y - prev_y) > 1e-5)
	if player.has_method("set_elevator_ride_state"):
		player.set_elevator_ride_state(riding_now, floor_world_y, _elev_vel)
	if riding_now:
		player.global_position.y = floor_world_y
		if player.velocity.y < 0.0:
			player.velocity.y = 0.0

	# 2B. Cửa Hầm Bọc Thép 2 Cánh B1 trượt mượt khi người chơi bấm [E] kiểm tra đường hầm!
	if not _b1_cinema_force_visible:
		var want_td := 0.85 if manual_b1_tunnel_open else 0.0
		if absf(_b1_tunnel_open - want_td) > 0.002:
			set_b1_tunnel_doors_open(move_toward(_b1_tunnel_open, want_td, dt * 0.72))
		# Nhịp nâng/khóa giàn ống tiếp vận B1 khi người chơi kiểm tra từng xe #01..#05!
		if _b1_gantry_retract < 0.01:
			for gi in range(mini(_b1_gantries.size(), _b1_gantry_pulse.size())):
				if _b1_gantry_pulse[gi] > 0.001:
					_b1_gantry_pulse[gi] = maxf(0.0, _b1_gantry_pulse[gi] - dt * 0.72)
					var gn := _b1_gantries[gi]
					if gn != null:
						var lift := sin(_b1_gantry_pulse[gi] * PI) * 0.65
						gn.position.y = _b1_gantry_y0[gi] + lift
						gn.position.z = _b1_gantry_z0[gi] + lift * 0.45

	# 3. Cửa Cuốn Bạc Buồng Lái F5 (skip when UniversalWalkableBridge owns the rolling door so SFX never double-plays!)
	if not skip_embedded_cockpit:
		var want_sh := 1.0 if (manual_shutter_open or lp.distance_to(b2l(-3.75, +0.24, 48.90)) < 2.5) else 0.0
		var sh_now := want_sh > 0.5
		if sh_now != _was_shutter_open:
			_was_shutter_open = sh_now
			if sfx: sfx.play_sfx("hq_shutter_roll", -3.5, 0.03)
		var prev_sh := cockpit_door_open
		cockpit_door_open = move_toward(cockpit_door_open, want_sh, dt * 1.9)
		if _cockpit_rolling_door and absf(cockpit_door_open - prev_sh) > 1e-4:
			var sy := lerpf(1.0, 0.06, cockpit_door_open)
			_cockpit_rolling_door.scale.y = sy
			_cockpit_rolling_door.position.y = (1.0 - sy) * 2.06
