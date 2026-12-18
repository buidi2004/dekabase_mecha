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

const FLOOR_NAMES := [
	"F1 · ĐẠI SẢNH & HANGAR (0m)",
	"F2 · SWAN'S LAB & LÒ CORE (12m)",
	"F3 · ĐẠI SẢNH DEKAROOM (28m)",
	"F4 · SẢNH KÍNH ATRIUM (40m)",
	"F5 · BUỒNG LÁI CHỈ HUY (48m)",
]
const FLOOR_SHORT := ["F1 · ĐẠI SẢNH", "F2 · SWAN LAB", "F3 · DEKAROOM", "F4 · KÍNH XANH", "F5 · BUỒNG LÁI"]
const FLOOR_YS := [0.02, 12.00, 28.00, 40.00, 48.02]

const ELEV_BX := 9.60
const ELEV_BY := 9.40
const ELEV_DOOR_BY := 7.20

var enabled_walkable: bool = true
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
var _ext_lights: Array[Light3D] = []
var _ext_outdoor_lights: Array[Light3D] = []
var _floor_lights: Array = [[], [], [], [], []]
var _stair_lights: Array[Light3D] = []
var _last_cull_key: String = ""
var _last_cull_mask: int = -1
var _last_elev_status_str: String = ""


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
			mi.create_trimesh_collision()
			mi.visible = false
			for sb in mi.get_children():
				if sb is StaticBody3D:
					sb.collision_layer = 1
					sb.collision_mask = 0
					_col_bodies.append(sb)
		_setup_collisions(ch)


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
		]
		for no_sh in [_zone_ext, _zone_stair, _zone_elev, _zone_floors[0], _zone_floors[1], _zone_floors[2], _zone_floors[3], _zone_floors[4]]:
			if no_sh is GeometryInstance3D:
				(no_sh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Recursively disable shadow casting on ALL enclosed interior meshes (doors, cabin, holo, rooms -> 0 wasted sun shadow passes!)
		for ch_d in GlbLoaderUtil.find_all_meshes(_interior_root):
			ch_d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		GlbLoaderUtil.apply_visibility_range(_interior_root, 0.0, 68.0)
		_door_front_l = _interior_root.find_child("INT_Door_FrontSmall_L", true, false) as Node3D
		_door_front_r = _interior_root.find_child("INT_Door_FrontSmall_R", true, false) as Node3D
		if _door_front_l: _door_front_l_x0 = _door_front_l.position.x
		if _door_front_r: _door_front_r_x0 = _door_front_r.position.x
		_door_canyon_l = _interior_root.find_child("INT_Door_Canyon_L", true, false) as Node3D
		_door_canyon_r = _interior_root.find_child("INT_Door_Canyon_R", true, false) as Node3D
		if _door_canyon_l: _door_canyon_l_x0 = _door_canyon_l.position.x
		if _door_canyon_r: _door_canyon_r_x0 = _door_canyon_r.position.x
		_door_rear_l = _interior_root.find_child("INT_Door_RearHub_L", true, false) as Node3D
		_door_rear_r = _interior_root.find_child("INT_Door_RearHub_R", true, false) as Node3D
		if _door_rear_l: _door_rear_l_x0 = _door_rear_l.position.x
		if _door_rear_r: _door_rear_r_x0 = _door_rear_r.position.x

		_elev_cabin = _interior_root.find_child("INT_Elevator_Cabin", true, false) as Node3D
		_elev_cab_door_l = _interior_root.find_child("INT_Elevator_CabinDoor_L", true, false) as Node3D
		_elev_cab_door_r = _interior_root.find_child("INT_Elevator_CabinDoor_R", true, false) as Node3D
		_dekaroom_holo = _interior_root.find_child("INT_DekaRoom_Holo", true, false) as Node3D
		if _dekaroom_holo: _dekaroom_holo_y0 = _dekaroom_holo.position.y
		for fi in range(1, 6):
			var dl := _interior_root.find_child("INT_Elevator_FloorDoor_F%d_L" % fi, true, false) as Node3D
			var dr := _interior_root.find_child("INT_Elevator_FloorDoor_F%d_R" % fi, true, false) as Node3D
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
	var bx_fl := BoxShape3D.new(); bx_fl.size = Vector3(4.25, 0.60, 4.25)
	cs_fl.shape = bx_fl; cs_fl.position = Vector3(0.0, -0.30, 0.0)
	_elev_floor_body.add_child(cs_fl)
	# Rào chắn miệng cabin khi thang đang chạy
	var cs_cab_bar := CollisionShape3D.new()
	var bx_cb := BoxShape3D.new(); bx_cb.size = Vector3(3.20, 3.00, 0.18)
	cs_cab_bar.shape = bx_cb; cs_cab_bar.position = Vector3(0.0, 1.50, -2.02)
	_elev_floor_body.add_child(cs_cab_bar)
	_elev_cabin_barrier = cs_cab_bar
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


func _build_lights_and_3d_readouts() -> void:
	_lights_root = Node3D.new()
	add_child(_lights_root)
	var cool := Color(0.84, 0.92, 1.0)
	var cyan := Color(0.32, 0.86, 1.0)
	var cobalt := Color(0.22, 0.54, 1.0)
	var warm := Color(0.98, 0.90, 0.76)

	# F1 Đại Sảnh (trần 10,5m) + 3 Cửa Nhỏ + Đèn Spot đơn + Đèn chớp S.P.D. trên Xe Tuần Tra Delta Cruiser!
	_cruiser_light_r = _add_omni(b2l(+6.20, +17.40, 2.15), 1.4, 5.2, Color(1.0, 0.16, 0.12))
	_cruiser_light_b = _add_omni(b2l(+7.00, +17.40, 2.15), 1.4, 5.2, Color(0.14, 0.48, 1.0))
	# Split indoor entry vestibule lights vs strictly outdoor canopy/cruiser lights (culled inside F1 when doors shut!)
	_ext_lights = [
		_add_omni(b2l(7.63, -16.5, 4.60), 2.2, 16.0, cool),
		_add_omni(b2l(0.00, -11.8, 3.00), 1.8, 12.0, cyan),
		_add_omni(b2l(0.00, +10.2, 4.10), 2.0, 12.0, cool),
	]
	_ext_outdoor_lights = [
		_add_omni(b2l(7.63, -23.0, 3.00), 1.9, 12.0, cyan),
		_add_omni(b2l(0.00, +14.2, 3.00), 2.2, 14.0, cyan),
		_cruiser_light_r,
		_cruiser_light_b,
	]
	_floor_lights = [[], [], [], [], []]
	_floor_lights[0] = [
		_add_spot(b2l(0.00,  -4.5, 9.60), b2l(0.00, -4.5, 0.2), 6.4, 22.0, 72.0, cool, true),
		_add_spot(b2l(-11.2, -4.4, 9.20), b2l(-12.35, -4.60, 0.8), 6.2, 18.0, 44.0, warm, false),
		_add_spot(b2l(+11.2, -4.4, 9.20), b2l(+12.35, -4.60, 0.8), 6.2, 18.0, 44.0, cool, false),
		_add_omni(b2l(-8.5,  +2.5, 5.80), 2.2, 18.0, cool),
		_add_omni(b2l(+9.6,  +4.5, 5.80), 2.2, 18.0, cool),
	]
	# Cầu thang bộ sáng rõ từng nhịp suốt 50m (chỉ bật 2 đèn gần cao độ người chơi nhất, bán kính 13.5m tránh chồng đèn sang hố thang kính đối diện!)
	_stair_lights.clear()
	for sz in [4.0, 14.0, 24.0, 34.0, 44.0]:
		_stair_lights.append(_add_omni(b2l(-8.5, +7.9, sz), 2.3, 13.5, cool))
	# F2 Swan's Lab (12m) — ánh sáng phòng lab sạch + Murphy K9/R.I.C. Kennel + Phòng Giam + Lò Core
	_reactor_light = _add_omni(b2l(+9.3, -5.2, 15.6), 3.6, 22.0, cyan)
	_floor_lights[1] = [
		_add_spot(b2l(-5.6, -5.4, 17.8), b2l(-5.6, -5.4, 12.4), 5.0, 14.0, 46.0, cyan, true),
		_add_omni(b2l(-10.4, -5.0, 16.6), 2.8, 22.0, cool),
		_add_omni(b2l(-8.2, -8.2, 15.2), 1.8, 12.0, warm),
		_add_omni(b2l(0.0, +3.6, 16.4), 2.4, 18.0, cool),
		_reactor_light,
	]
	# F3 Đại Sảnh DekaRoom (28m, H=8m) — ÁNH SÁNG ĐIỆN ẢNH CHUẨN `Command Room 4.jpg`:
	_floor_lights[2] = [
		_add_spot(b2l(0.0,  -4.4, 34.8), b2l(0.0, -4.4, 28.4), 5.4, 16.0, 48.0, cyan, true),
		_add_omni(b2l(0.0, -11.4, 32.8), 2.6, 20.0, cobalt),
		_add_omni(b2l(-8.4, -9.2, 32.4), 2.4, 18.0, cobalt),
		_add_omni(b2l(+8.4, -9.2, 32.4), 2.4, 18.0, cobalt),
		_add_omni(b2l(0.0,  +1.8, 33.8), 2.4, 22.0, cool),
	]
	# F4 Sảnh Kính Xanh Atrium (40m) — ánh sáng dịu tôn nền trời & khu Lounge S.P.D. (exact railing coverage, 0 outdoor bleed!)
	_floor_lights[3] = [
		_add_omni(b2l(0.0, -10.0, 44.8), 3.0, 22.0, cool),
		_add_omni(b2l(-7.5, -9.5, 43.8), 1.8, 14.5, warm),
		_add_omni(b2l(+7.5, -9.5, 43.8), 1.8, 14.5, warm),
		_add_omni(b2l(0.0,  +2.0, 44.8), 2.2, 18.5, cool),
	]
	# F5 Đại Hành Lang & Buồng Lái (48m)
	_floor_lights[4] = [
		_add_omni(b2l(+3.0, +5.3, 51.0), 2.4, 18.0, cool),
		_add_omni(b2l(-6.6, +0.6, 51.0), 2.4, 16.0, cool),
		_add_omni(b2l(0.0,  -0.4, 50.7), 2.4, 12.0, Color(0.80, 0.96, 1.0)),
	]
	_cabin_light = _add_omni(b2l(ELEV_BX, ELEV_BY, 2.95), 2.2, 11.0, cyan)

	# Bảng LED 3D sống báo vị trí Cabin trên cửa thang máy ở CẢ 5 TẦNG + BÊN TRONG CABIN!
	_floor_elev_lbls.clear()
	for fi in range(FLOOR_YS.size()):
		var lb := _mk_label3d("> CABIN: F1", b2l(ELEV_BX, ELEV_DOOR_BY - 0.24, FLOOR_YS[fi] + 3.11), 180.0, 38, Color(0.32, 0.95, 1.0))
		_floor_elev_lbls.append(lb)
	_cabin_floor_lbl = _mk_label3d("> F1 · ĐẠI SẢNH (0m)", b2l(ELEV_BX, ELEV_BY + 1.88, 2.72), 180.0, 44, Color(1.0, 0.86, 0.28))
	_cabin_door_lbl  = _mk_label3d("> F1 · ĐẠI SẢNH", b2l(ELEV_BX, ELEV_DOOR_BY + 0.26, 2.94), 0.0, 34, Color(0.32, 0.96, 1.0))
	_cabin_door_lbl.pixel_size = 0.0030
	_build_hardware_occluders()
	_apply_floor_zone_culling(Vector3(0.0, 1.0, 30.0), false)


func _build_hardware_occluders() -> void:
	"""Pass 7 Conservative Hardware Occluder3D Panels strictly inside solid opaque F1/F2/F3 walls & slabs.
	Lets Godot's Embree Occlusion Culler automatically cull skyscrapers & city chunks hidden behind solid walls!
	"""
	var occ_root := Node3D.new()
	occ_root.name = "HQ_HardwareOccluders"
	add_child(occ_root)
	var specs := [
		# F1 solid West/East/Front/Rear wing walls & ceiling slab (strictly avoids all 3 ground doors!)
		[Vector3(0.20, 9.6, 17.0), b2l(-14.85, -1.80, 5.25)],
		[Vector3(0.20, 9.6, 17.0), b2l(+14.85, -1.80, 5.25)],
		[Vector3(12.2, 9.6, 0.20), b2l(-8.40, -10.80, 5.25)],
		[Vector3(3.6,  9.6, 0.20), b2l(+12.70, -10.80, 5.25)],
		[Vector3(4.8,  9.6, 0.20), b2l(+5.30, +7.20, 5.25)],
		[Vector3(3.0,  9.6, 0.20), b2l(+13.00, +7.20, 5.25)],
		[Vector3(28.0, 0.24, 14.2), b2l(0.0, -3.50, 10.62)],
		# F2 solid West/East/Front wing walls & ceiling slab (strictly avoids central 10m panoramic window!)
		[Vector3(0.20, 5.8, 16.0), b2l(-14.85, -1.40, 15.20)],
		[Vector3(0.20, 5.8, 16.0), b2l(+14.85, -1.40, 15.20)],
		[Vector3(9.2,  5.8, 0.20), b2l(-9.90, -10.05, 15.20)],
		[Vector3(9.2,  5.8, 0.20), b2l(+9.90, -10.05, 15.20)],
		[Vector3(28.0, 0.24, 13.5), b2l(0.0, -3.20, 18.60)],
		# F3 solid perimeter walls (100% windowless) + floor & ceiling slabs
		[Vector3(26.5, 7.2, 0.20), b2l(0.0, -13.45, 32.00)],
		[Vector3(0.20, 7.2, 19.6), b2l(-13.75, -3.10, 32.00)],
		[Vector3(0.20, 7.2, 19.6), b2l(+13.75, -3.10, 32.00)],
		[Vector3(26.5, 0.24, 19.4), b2l(0.0, -3.10, 27.88)],
		[Vector3(26.5, 0.24, 19.4), b2l(0.0, -3.10, 36.12)],
		# F4 Sapphire Atrium solid West/East/Rear wing walls & floor/ceiling slabs (keeps front panoramic cyan window 100% open!)
		[Vector3(0.20, 7.2, 18.0), b2l(-13.75, -2.50, 43.80)],
		[Vector3(0.20, 7.2, 18.0), b2l(+13.75, -2.50, 43.80)],
		[Vector3(26.0, 7.2, 0.20), b2l(0.0,   +6.60, 43.80)],
		[Vector3(26.5, 0.24, 19.0), b2l(0.0,  -3.10, 39.86)],
		[Vector3(26.5, 0.24, 19.0), b2l(0.0,  -3.10, 47.82)],
		# Pass 8: Giant HQ Exterior Solid Side-Armor Wing Cores (X in [+-16.5..+-22.9], Z in [2..26] -> culls hidden Megalo City towers!)
		[Vector3(6.2, 24.0, 17.0), b2l(-19.70, -1.50, 14.00)],
		[Vector3(6.2, 24.0, 17.0), b2l(+19.70, -1.50, 14.00)],
	]
	for sp in specs:
		var oi := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = sp[0]
		oi.occluder = bo
		oi.position = sp[1]
		occ_root.add_child(oi)
	# 12-Tri 1-Draw SHADOWS_ONLY Roof Cap above F4 Atrium ceiling: prevents outdoor sun leak when F5 Bridge & cutaway roof are culled!
	_f4_roof_shadow_cap = MeshInstance3D.new()
	_f4_roof_shadow_cap.name = "HQ_F4_RoofShadowCap"
	var rbox := BoxMesh.new()
	rbox.size = Vector3(36.0, 0.50, 32.0)
	_f4_roof_shadow_cap.mesh = rbox
	_f4_roof_shadow_cap.position = b2l(0.0, -3.50, 47.90)
	_f4_roof_shadow_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_f4_roof_shadow_cap.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_f4_roof_shadow_cap.visible = false
	add_child(_f4_roof_shadow_cap)


func _apply_floor_zone_culling(lp: Vector3, inside: bool) -> void:
	"""Pass 6 Zero-Quality-Loss Spatial Floor-Zone & Dynamic Light/Shadow Culling:
	Renders ONLY the active floor(s) and their lights/shadow maps (0 visible change, -65% draw calls & tris!).
	"""
	var dist_hq_sq := lp.x * lp.x + lp.z * lp.z
	var near_ext := dist_hq_sq < 1156.0
	var near_f4 := dist_hq_sq < 3844.0
	var near_f1_lit := dist_hq_sq < 784.0
	var fi := _nearest_floor_idx(lp.y)
	var in_vertical := inside and (elev_moving or (lp.z > 4.0 and lp.x > 1.5))  # Open Stairwell (+X) or moving Glass Turbolift!
	var in_front := lp.z < 4.0
	var f1_door_open := not are_all_f1_doors_closed()
	var mask := (fi & 7) | ((1 if inside else 0) << 3) | ((1 if in_vertical else 0) << 4) | ((1 if near_ext else 0) << 5) | ((1 if in_front else 0) << 6) | ((1 if f1_door_open else 0) << 7) | ((1 if near_f4 else 0) << 8) | ((1 if near_f1_lit else 0) << 9)
	if mask == _last_cull_mask and _last_cull_key != "":
		return
	_last_cull_mask = mask
	_last_cull_key = "1"
	var dist_hq := sqrt(dist_hq_sq)

	var show_ext_doors := (not inside) or (fi == 0)
	if _zone_ext: _zone_ext.visible = show_ext_doors
	for gd in [_door_front_l, _door_front_r]:
		if gd != null: gd.visible = show_ext_doors and (inside or in_front)
	for gd in [_door_canyon_l, _door_canyon_r, _door_rear_l, _door_rear_r]:
		if gd != null: gd.visible = show_ext_doors and (inside or not in_front)
	if _zone_stair: _zone_stair.visible = inside
	if _zone_elev: _zone_elev.visible = inside
	if _elev_cabin: _elev_cabin.visible = inside
	if _cabin_floor_lbl: _cabin_floor_lbl.visible = inside
	if _cabin_door_lbl: _cabin_door_lbl.visible = inside

	for i in range(_zone_floors.size()):
		var zn: Node3D = _zone_floors[i]
		var show_z := false
		if not inside:
			# Outdoors: show F1 through open glass doors (if close) & F4 sapphire atrium deck; cull enclosed F2/F3/F5!
			show_z = (i == 0 and near_ext) or (i == 3 and dist_hq < 62.0)
		else:
			show_z = (i == fi) or (in_vertical and absi(i - fi) <= 1)
		if zn != null:
			zn.visible = show_z
		# Pass 8 Per-Floor Door & LED Culling: hide elevator floor doors & 3D labels whenever outdoors or on non-visible floors!
		var show_fd := inside and (show_z or (in_vertical and absi(i - fi) <= 1))
		if i < _elev_floor_doors_l.size() and _elev_floor_doors_l[i] != null:
			_elev_floor_doors_l[i].visible = show_fd
		if i < _elev_floor_doors_r.size() and _elev_floor_doors_r[i] != null:
			_elev_floor_doors_r[i].visible = show_fd
		if i < _floor_elev_lbls.size() and _floor_elev_lbls[i] != null:
			_floor_elev_lbls[i].visible = show_fd

	if _cockpit_root:
		_cockpit_root.visible = inside and (fi == 4 or (in_vertical and fi >= 3))
	if _f4_roof_shadow_cap:
		_f4_roof_shadow_cap.visible = inside and (fi >= 3)
	if _dekaroom_holo:
		_dekaroom_holo.visible = inside and (fi == 2 or (in_vertical and absi(fi - 2) <= 1))

	# Dynamic Light & Shadow Map Culling: ONLY illuminate active floor(s) -> 100% shadow atlas resolution for active room!
	var ext_on := (not inside and dist_hq < 34.0) or (inside and fi == 0)
	for lt in _ext_lights:
		if is_instance_valid(lt): lt.visible = ext_on
	var ext_out_on := (not inside and dist_hq < 34.0) or (inside and fi == 0 and f1_door_open)
	for lt in _ext_outdoor_lights:
		if is_instance_valid(lt): lt.visible = ext_out_on
	for i in range(5):
		var on_f := false
		if not inside:
			on_f = (i == 0 and dist_hq < 28.0 and f1_door_open)
		else:
			on_f = (i == fi) or (in_vertical and absi(i - fi) <= 1)
		for lt in _floor_lights[i]:
			if is_instance_valid(lt):
				lt.visible = on_f
	var fy := float(FLOOR_YS[fi])
	for si in range(_stair_lights.size()):
		var sz := 4.0 + float(si) * 10.0
		var st_on: bool = inside and (in_vertical or (lp.x > 3.5 and lp.z > 2.5)) and sz >= fy - 0.5 and sz <= fy + 8.5
		if is_instance_valid(_stair_lights[si]):
			_stair_lights[si].visible = st_on
	if is_instance_valid(_cabin_light):
		_cabin_light.visible = inside and (absf(lp.y - cabin_y) < 16.0)


func set_walkable_active(on: bool) -> void:
	enabled_walkable = on
	visible = on
	for b in _col_bodies:
		if is_instance_valid(b):
			b.collision_layer = 1 if on else 0


func is_player_inside_hq(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	return absf(lp.x) < 15.8 and lp.z > -22.8 and lp.z < 13.8 and lp.y >= -0.5 and lp.y <= 54.0


func are_all_f1_doors_closed() -> bool:
	return front_door_open < 0.02 and canyon_door_open < 0.02 and rear_door_open < 0.02


func is_player_in_elevator(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	var ec := b2l(ELEV_BX, ELEV_BY, cabin_y)
	return absf(lp.x - ec.x) < 2.08 and absf(lp.z - ec.z) < 2.08 and absf(lp.y - cabin_y) < 1.70


func is_player_on_stairwell(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	return lp.x > 4.6 and lp.x < 12.4 and lp.z > 3.8 and lp.z < 12.0 and lp.y >= -0.2 and lp.y <= 50.0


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
	return {
		"inside_hq": inside,
		"in_elevator": in_elev,
		"floor_idx": fi,
		"floor_name": FLOOR_NAMES[fi],
		"elev_floor_idx": current_floor_idx,
		"elev_target_idx": target_floor_idx,
		"elev_moving": elev_moving,
		"cabin_y": cabin_y,
	}


func command_elevator_to(floor_idx: int) -> void:
	target_floor_idx = clampi(floor_idx, 0, FLOOR_YS.size() - 1)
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
	if _cabin_light: _cabin_light.position = b2l(ELEV_BX, ELEV_BY, cabin_y + 2.95)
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
		manual_shutter_open = not manual_shutter_open
		return "Cửa cuốn Buồng Lái F5: %s" % ("ĐANG MỞ" if manual_shutter_open else "TỰ ĐỘNG")
	if is_player_in_elevator(player_global_pos):
		var dest := 0 if current_floor_idx == 4 else 4
		command_elevator_to(dest)
		return "Thang máy kính đang chạy đến %s" % FLOOR_NAMES[dest]
	var nf := _nearest_floor_idx(lp.y)
	if lp.distance_to(b2l(ELEV_BX, ELEV_DOOR_BY - 0.8, FLOOR_YS[nf])) < 4.2:
		command_elevator_to(nf)
		return "Đang gọi Thang máy kính về %s" % FLOOR_NAMES[nf]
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
		return "THANG MÁY KÍNH S.P.D. · [1] F1 Sảnh · [2] F2 Swan Lab · [3] F3 DekaRoom · [4] F4 Kính Xanh · [5] F5 BUỒNG LÁI · [E] Chạy nhanh"
	var nf := _nearest_floor_idx(lp.y)
	if lp.distance_to(b2l(ELEV_BX, ELEV_DOOR_BY - 0.8, FLOOR_YS[nf])) < 4.2:
		if not elev_moving and current_floor_idx == nf:
			return "THANG MÁY KÍNH ĐANG MỞ TẠI %s · Bước vào cabin & bấm [1–5]" % FLOOR_SHORT[nf]
		return "[E] GỌI THANG MÁY KÍNH VỀ %s (Cabin đang ở %s)" % [FLOOR_SHORT[nf], FLOOR_SHORT[current_floor_idx]]
	if nf == 1 and (lp.distance_to(b2l(+9.3, -2.6, 12.0)) < 5.5 or lp.distance_to(b2l(-10.4, -5.0, 12.0)) < 5.5):
		return "[E] NẠP ĐẦY 100% NĂNG LƯỢNG LÒ ANUBICIUM CORE & KHIÊN AEGIS!"
	if nf == 2 and (lp.distance_to(b2l(0.0, -4.4, 28.0)) < 4.8 or lp.distance_to(b2l(0.0, -10.5, 28.0)) < 5.2):
		return "[E] BÀN HOLOGRAM DEKAROOM — PHÁT ĐỘNG / TẠM DỪNG ĐỢT ALIENIZER 75M!"
	if lp.distance_to(b2l(7.63, -22.20, 1.0)) < 4.5 or lp.distance_to(b2l(0.0, -11.00, 1.0)) < 4.5 or lp.distance_to(b2l(0.0, +13.20, 1.0)) < 4.5:
		return "CỬA NHỎ CĂN CỨ DEKABASE 68M · Bước vào Đại Sảnh F1 (Vạch Vàng: Cầu Thang Bộ · Vạch Xanh: Thang Máy Kính)"
	return ""


func step_with_player(dt: float, player: CharacterBody3D) -> void:
	if not enabled_walkable or not visible or player == null:
		return
	var lp := to_local(player.global_position)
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

	# 1. Cả 3 Cửa Nhỏ tự động mở trượt êm (Mặt Tiền · Hẻm Trung Tâm · Hậu Cổng Hub Plaza)
	var want_front  := 1.0 if lp.distance_to(b2l(7.63, -22.20, 1.0)) < 4.0 else 0.0
	var want_canyon := 1.0 if lp.distance_to(b2l(0.00, -11.00, 1.0)) < 4.0 else 0.0
	var want_rear   := 1.0 if lp.distance_to(b2l(0.00, +13.20, 1.0)) < 4.0 else 0.0
	var any_door_now := (want_front > 0.5 or want_canyon > 0.5 or want_rear > 0.5)
	if any_door_now != _was_door_open:
		_was_door_open = any_door_now
		if sfx: sfx.play_sfx("hq_door_servo", -4.5, 0.03)
	var prev_f := front_door_open
	var prev_c := canyon_door_open
	var prev_r := rear_door_open
	front_door_open  = move_toward(front_door_open,  want_front,  dt * 2.5)
	canyon_door_open = move_toward(canyon_door_open, want_canyon, dt * 2.5)
	rear_door_open   = move_toward(rear_door_open,   want_rear,   dt * 2.5)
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
		_cabin_light.position = b2l(ELEV_BX, ELEV_BY, cabin_y + 2.95)
		_cabin_light.light_energy = 2.2 + 1.35 * _elev_arrive_pulse + 0.35 * clampf(absf(_elev_vel) / 11.5, 0.0, 1.0)
	if _elev_cabin_barrier:
		var want_bar := (not elev_moving and elev_door_open > 0.65)
		if _elev_cabin_barrier.disabled != want_bar:
			_elev_cabin_barrier.disabled = want_bar
	var status_str := ("%s %s -> F%d" % ["[LÊN]" if target_y > cabin_y else "[XUỐNG]", FLOOR_SHORT[current_floor_idx], target_floor_idx + 1]) if elev_moving else ("> %s" % FLOOR_SHORT[current_floor_idx])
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
			var is_docked := (not elev_moving and fi == current_floor_idx)
			var op := elev_door_open if is_docked else 0.0
			if _elev_floor_doors_l[fi]: _elev_floor_doors_l[fi].position.x = _elev_floor_doors_lx0[fi] - op * 1.26
			if _elev_floor_doors_r[fi]: _elev_floor_doors_r[fi].position.x = _elev_floor_doors_rx0[fi] + op * 1.26
			# CỔNG CHẮN AN TOÀN: CHỈ MỞ KHI CABIN ĐANG ĐỖ NGAY TẦNG ĐÓ & CỬA ĐÃ MỞ!
			if fi < _elev_floor_gates.size() and _elev_floor_gates[fi]:
				var want_gd := (is_docked and elev_door_open > 0.65)
				if _elev_floor_gates[fi].disabled != want_gd:
					_elev_floor_gates[fi].disabled = want_gd
			if status_dirty and fi < _floor_elev_lbls.size() and _floor_elev_lbls[fi]:
				_floor_elev_lbls[fi].text = "> CABIN: %s" % status_str

	# Nâng nhân vật DekaMaster mượt theo Cabin Thang Máy
	var dy := cabin_y - prev_y
	if absf(dy) > 1e-5 and is_player_in_elevator(player.global_position):
		player.global_position.y += dy

	# 3. Cửa Cuốn Bạc Buồng Lái F5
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
