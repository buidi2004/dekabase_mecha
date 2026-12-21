class_name MegaloCityLayout
extends RefCounted
## Single Source of Truth for Tokusou Sentai Dekaranger — Megalo City (S.P.D. Earth Branch)
## Shared 1:1 between the 3D World Builder (MegaloCityBuilder), the Top-Right S.P.D. Vector Minimap,
## and the Full-Screen Interactive [M] S.P.D. Tactical Map (SpdTacticalMap)!

# World Map Bounds (meters) used for 2D Tactical Map & Minimap projection
const WORLD_MIN := Vector2(-1480.0, -1480.0)
const WORLD_MAX := Vector2( 1480.0,   960.0)
const CAMERA_FAR_WORLD := 5200.0
const FLIGHT_CEILING_Y := 340.0
const MEGALO_DRIVE_MIN := Vector2(-1360.0, -1380.0)
const MEGALO_DRIVE_MAX := Vector2( 1260.0,   720.0)
const NEO_DRIVE_MIN := Vector2(-1400.0, -1400.0)
const NEO_DRIVE_MAX := Vector2( 1400.0,   900.0)

# Solid surface causeway connecting East Harbor Quay to Odaiba (S12) across Tokyo Bay
const ODAIBA_CAUSEWAY_A := Vector2(326.0, -2.0)
const ODAIBA_CAUSEWAY_B := Vector2(742.0, 82.0)
const ODAIBA_CAUSEWAY_HALF_W := 18.0
const ODAIBA_RECT := Rect2(730.0, 30.0, 610.0, 730.0)

# 12 Official S.P.D. Megalo City Districts (with Fast-Travel drop coordinates for DekaMaster & Mecha!)
const DISTRICTS := [
	{
		"id": "S01", "code": "KHU 01", "name": "CĂN CỨ DEKABASE HQ",
		"sub": "Trụ sở Trái Đất S.P.D. · Quảng trường 68m",
		"pos": Vector3(0.0, 0.0, 26.0),
		"tp_foot": Vector3(-1.5, 0.05, -18.5),
		"tp_mecha": Vector3(0.0, 0.0, 26.0),
		"color": Color(0.24, 0.92, 1.0),
		"label_offset": Vector2(-156.0, 62.0),
	},
	{
		"id": "S02", "code": "KHU 02", "name": "ĐẠI LỘ MEGALO TRUNG TÂM",
		"sub": "Trục chiến trường 6 làn · Giao chiến Boss 75m",
		"pos": Vector3(0.0, 0.0, -210.0),
		"tp_foot": Vector3(-26.0, 0.05, -165.0),
		"tp_mecha": Vector3(0.0, 0.0, -130.0),
		"color": Color(1.0, 0.84, 0.24),
		"label_offset": Vector2(-128.0, -24.0),
	},
	{
		"id": "S03", "code": "KHU 03", "name": "KHU TÀI CHÍNH TÂY MEGALO",
		"sub": "Quận cao ốc Shinjuku-Odaiba · Đại lộ Tây",
		"pos": Vector3(-340.0, 0.0, -240.0),
		"tp_foot": Vector3(-220.0, 0.05, -155.0),
		"tp_mecha": Vector3(-220.0, 0.0, -155.0),
		"color": Color(0.62, 0.86, 1.0),
		"label_offset": Vector2(-145.0, -10.0),
	},
	{
		"id": "S04", "code": "KHU 04", "name": "CAO TỐC TRÊN CAO SHUTO",
		"sub": "Cầu vượt vành đai Tây-Bắc · Tuyến tuần tra DekaMachine",
		"pos": Vector3(-210.0, 0.0, -540.0),
		"tp_foot": Vector3(-165.0, 0.05, -485.0),
		"tp_mecha": Vector3(0.0, 0.0, -455.0),
		"color": Color(1.0, 0.72, 0.24),
		"label_offset": Vector2(-120.0, -40.0),
	},
	{
		"id": "S05", "code": "KHU 05", "name": "CẢNG CONTAINER ĐÔNG MEGALO",
		"sub": "Bến cảng công nghiệp · Cần cẩu giàn & Kho hàng",
		"pos": Vector3(268.0, 0.0, -190.0),
		"tp_foot": Vector3(208.0, 0.05, -155.0),
		"tp_mecha": Vector3(175.0, 0.0, -155.0),
		"color": Color(0.54, 0.88, 1.0),
		"label_offset": Vector2(122.0, -32.0),
	},
	{
		"id": "S06", "code": "KHU 06", "name": "VỊNH MEGALO & CẦU RAINBOW",
		"sub": "Bờ vịnh Tokyo-Megalo · Cầu dây văng 2 tháp 86m",
		"pos": Vector3(450.0, 0.0, 180.0),
		"tp_foot": Vector3(195.0, 0.05, 58.0),
		"tp_mecha": Vector3(145.0, 0.0, -52.0),
		"color": Color(0.32, 0.82, 1.0),
		"label_offset": Vector2(0.0, 72.0),
	},
	{
		"id": "S07", "code": "KHU 07", "name": "CÔNG VIÊN VEN VỊNH & BÃI TẬP",
		"sub": "Đồi cây S.P.D. · Khu huấn luyện Alienizer",
		"pos": Vector3(150.0, 0.0, 48.0),
		"tp_foot": Vector3(20.5, 0.05, -21.0),
		"tp_mecha": Vector3(0.0, 0.0, -52.0),
		"color": Color(0.28, 0.94, 0.62),
		"label_offset": Vector2(146.0, 48.0),
	},
	{
		"id": "S08", "code": "KHU 08", "name": "THÁP MEGALO & BẮC ĐÔ THỊ",
		"sub": "Tháp truyền hình 165m · Vành đai cao ốc phía Bắc",
		"pos": Vector3(0.0, 0.0, -640.0),
		"tp_foot": Vector3(0.0, 0.05, -495.0),
		"tp_mecha": Vector3(0.0, 0.0, -470.0),
		"color": Color(0.76, 0.90, 1.0),
		"label_offset": Vector2(122.0, 16.0),
	},
	{
		"id": "S09", "code": "KHU 09", "name": "ĐỒNG BẰNG VÀNH ĐAI BẮC",
		"sub": "Bãi chiến trường Titan mở rộng · Vành đai Bắc",
		"pos": Vector3(-360.0, 0.0, -1080.0),
		"tp_foot": Vector3(-340.0, 0.05, -1060.0),
		"tp_mecha": Vector3(-380.0, 0.0, -1080.0),
		"color": Color(0.98, 0.62, 0.24),
		"label_offset": Vector2(0.0, -42.0),
	},
	{
		"id": "S10", "code": "KHU 10", "name": "KHU CÔNG NGHIỆP TÂY",
		"sub": "Bãi thử nghiệm cơ giới · Phía Tây mở rộng",
		"pos": Vector3(-1080.0, 0.0, -400.0),
		"tp_foot": Vector3(-1040.0, 0.05, -400.0),
		"tp_mecha": Vector3(-1080.0, 0.0, -400.0),
		"color": Color(0.86, 0.72, 0.36),
		"label_offset": Vector2(0.0, 42.0),
	},
	{
		"id": "S11", "code": "KHU 11", "name": "CHÂN NÚI TÂY BẮC",
		"sub": "Đầu mối cao tốc vành đai Tây-Bắc",
		"pos": Vector3(-1020.0, 0.0, -1060.0),
		"tp_foot": Vector3(-990.0, 0.05, -1040.0),
		"tp_mecha": Vector3(-1020.0, 0.0, -1060.0),
		"color": Color(0.56, 0.88, 0.70),
		"label_offset": Vector2(18.0, -44.0),
	},
	{
		"id": "S12", "code": "KHU 12", "name": "BỜ ĐÔNG ODAIBA",
		"sub": "Bãi đấu bờ Đông Vịnh Tokyo · Đường dẫn qua vịnh",
		"pos": Vector3(960.0, 0.0, 320.0),
		"tp_foot": Vector3(930.0, 0.05, 320.0),
		"tp_mecha": Vector3(970.0, 0.0, 320.0),
		"color": Color(0.32, 0.74, 1.0),
		"label_offset": Vector2(0.0, 46.0),
	},
]

# Major Roads (each entry: start Vector2(x,z), end Vector2(x,z), width_m, mode: 1=2-lane, 2=4/6-lane)
const ROADS := [
	# 1. Central Megalo Mecha Combat Boulevard (straight out from DekaBase HQ T-junction!)
	{"a": Vector2(0.0, -40.0),    "b": Vector2(0.0, -680.0),    "w": 46.0, "mode": 2, "name": "Megalo Central Blvd"},
	# 2. Frontage Waterfront Arterial running East-West right in front of DekaBase HQ (connects cleanly to Harbor Service Rd!)
	{"a": Vector2(-680.0, -52.0), "b": Vector2(268.0, -52.0),   "w": 24.0, "mode": 2, "name": "Waterfront Arterial"},
	# 3. East-West Cross Avenues forming real Tokyo city blocks
	{"a": Vector2(-660.0, -155.0),"b": Vector2(268.0, -155.0),  "w": 20.0, "mode": 1, "name": "Cross Ave 1"},
	{"a": Vector2(-660.0, -265.0),"b": Vector2(268.0, -265.0),  "w": 20.0, "mode": 1, "name": "Cross Ave 2"},
	{"a": Vector2(-660.0, -375.0),"b": Vector2(230.0, -375.0),  "w": 20.0, "mode": 1, "name": "Cross Ave 3"},
	{"a": Vector2(-660.0, -485.0),"b": Vector2(230.0, -485.0),  "w": 22.0, "mode": 2, "name": "Cross Ave 4"},
	{"a": Vector2(-620.0, -615.0),"b": Vector2(230.0, -615.0),  "w": 22.0, "mode": 1, "name": "North Ring Ave"},
	# 4. North-South Parallel City Avenues (West Financial, East Harbor & Quay Service Road)
	{"a": Vector2(-220.0, -1080.0),"b": Vector2(-220.0, 168.0),  "w": 22.0, "mode": 2, "name": "West Financial Ave"},
	{"a": Vector2(-395.0, -1080.0),"b": Vector2(-395.0, 168.0),  "w": 20.0, "mode": 1, "name": "West Shinjuku Ave"},
	{"a": Vector2(-565.0, -760.0), "b": Vector2(-565.0, 168.0),  "w": 18.0, "mode": 1, "name": "Outer West St"},
	{"a": Vector2(185.0, -1080.0), "b": Vector2(185.0, 152.0),   "w": 22.0, "mode": 2, "name": "East Harbor Ave"},
	{"a": Vector2(262.0, -342.0),  "b": Vector2(262.0,  26.0),   "w": 16.0, "mode": 1, "name": "Harbor Quay Service Rd"},
	# 5. South Compound Service Ring behind DekaBase HQ (uvfa_018.jpg!)
	{"a": Vector2(-220.0, 164.0),  "b": Vector2(185.0, 164.0),   "w": 16.0, "mode": 1, "name": "HQ Bayside Promenade"},
	# 6. Outer Ring Highways connecting S09 (North Plain), S10 (West Yard), S11 (NW Foothills) — clears Megalo Tower at (0, -705)!
	# Every outer road endpoint stays >= 200m inside the solid urban slab (Z >= -1260 vs slab -1460, X >= -1260 vs slab -1460).
	{"a": Vector2(0.0, -760.0),      "b": Vector2(0.0, -1260.0),   "w": 40.0, "mode": 2, "name": "North Outer Central Ave"},
	{"a": Vector2(-1060.0, -1260.0), "b": Vector2(0.0, -1260.0),   "w": 26.0, "mode": 2, "name": "North Coastal Loop Hwy"},
	{"a": Vector2(-1260.0, -1080.0), "b": Vector2(200.0, -1080.0), "w": 30.0, "mode": 2, "name": "Outer North Ring Hwy"},
	{"a": Vector2(-1260.0, -760.0),  "b": Vector2(200.0, -760.0),  "w": 26.0, "mode": 2, "name": "Mid-Outer Ring Hwy"},
	{"a": Vector2(-1060.0, -1260.0), "b": Vector2(-1060.0, 120.0), "w": 28.0, "mode": 2, "name": "West Outer Industrial Hwy"},
	{"a": Vector2(-740.0, -1260.0),  "b": Vector2(-740.0, 120.0),  "w": 24.0, "mode": 2, "name": "West Ring Connector Ave"},
	{"a": Vector2(-1260.0, -400.0),  "b": Vector2(-565.0, -400.0), "w": 24.0, "mode": 2, "name": "West Industrial Access Rd"},
	{"a": Vector2(-1260.0, -52.0),   "b": Vector2(-680.0, -52.0),  "w": 24.0, "mode": 2, "name": "Waterfront Arterial West"},
]

# Elevated Shuto-Megalo Expressway Viaduct polyline (Y = 18.5m deck height!)
const SHUTO_VIADUCT := [
	Vector2(-180.0, 136.0),
	Vector2(-180.0, -475.0),
	Vector2(-145.0, -545.0),
	Vector2(-85.0,  -578.0),
	Vector2(155.0,  -578.0),
	Vector2(215.0,  -530.0),
	Vector2(245.0,  -455.0),
]

# Megalo Bay Coastline Polygon (shifted South to Z=+188 behind HQ so TV-canon Tokyo skyline frames HQ on BOTH flanks!)
const BAY_POLYGON := [
	Vector2(252.0, -1480.0),
	Vector2(1480.0, -1480.0),
	Vector2(1480.0,  960.0),
	Vector2(-1480.0, 960.0),
	Vector2(-1480.0, 195.0),
	Vector2(-240.0,  195.0),
	Vector2(-150.0,  188.0),
	Vector2(185.0,   188.0),
	Vector2(246.0,    92.0),
	Vector2(252.0,  -340.0),
]

# Rainbow Bay Suspension Bridge span (Odaiba-style twin pylon bridge over Megalo Bay!)
const BRIDGE_START := Vector2(242.0, 8.0)
const BRIDGE_END   := Vector2(780.0, 290.0)
const BRIDGE_TOWERS := [Vector2(405.0, 93.0), Vector2(615.0, 203.0)]

# Iconic S.P.D. Park Berms & Green Zones (x0, z0, x1, z1)
const PARK_ZONES := [
	Rect2(-102.0, -36.0,  38.0, 102.0), # West HQ landscaped tree berm (crwl_034.jpg!)
	Rect2(  64.0, -36.0,  38.0, 102.0), # East HQ landscaped tree berm
	Rect2(-102.0,  66.0, 204.0,  34.0), # South rear HQ tree belt (uvfa_016.jpg!)
	Rect2( 126.0, -34.0,  42.0,  94.0), # East Bayside Waterfront Pocket Park
]

# Harbor Container Quay Deck (East industrial waterfront)
const HARBOR_QUAY := Rect2(204.0, -350.0, 128.0, 388.0)


static func get_drive_bounds(is_neo: bool) -> Rect2:
	return Rect2(NEO_DRIVE_MIN, NEO_DRIVE_MAX - NEO_DRIVE_MIN) if is_neo else Rect2(MEGALO_DRIVE_MIN, MEGALO_DRIVE_MAX - MEGALO_DRIVE_MIN)


static func get_boss_bounds(is_neo: bool) -> Rect2:
	return Rect2(-980.0, -1280.0, 1960.0, 1224.0) if is_neo else Rect2(-740.0, -1240.0, 965.0, 1184.0)


static func clamp_playable_position(pos: Vector3, is_neo: bool, margin: float = 16.0, allow_bay: bool = false) -> Vector3:
	var b := get_drive_bounds(is_neo)
	var m := maxf(0.0, margin)
	var x_min := b.position.x + m
	var x_max := b.end.x - m
	var z_min := b.position.y + m
	var z_max := b.end.y - m
	var out := Vector3(clampf(pos.x, x_min, x_max), minf(pos.y, FLIGHT_CEILING_Y), clampf(pos.z, z_min, z_max))
	if not is_neo and not allow_bay and is_in_bay(out.x, out.z):
		var inset := minf(m * 0.25, 6.0)
		if out.x >= 540.0 and out.z >= 10.0:
			out.x = clampf(out.x, 736.0 + inset, minf(x_max, 1334.0 - inset))
			out.z = clampf(out.z, 36.0 + inset, minf(z_max, 754.0 - inset))
		else:
			if out.x > 246.0:
				var land_x := 326.0 if (out.z >= -350.0 and out.z <= 38.0) else 244.0
				out.x = minf(out.x, land_x - inset)
			if out.z > 184.0 and out.x > -150.0:
				out.z = minf(out.z, 184.0 - inset)
			elif out.z > 191.0:
				out.z = minf(out.z, 191.0 - inset)
			if out.x > 188.0 and out.z > 94.0 and (out.x - 188.0) + (out.z - 94.0) > 80.0:
				out.x = minf(out.x, 188.0 + maxf(0.0, 80.0 - (out.z - 94.0)))
	return out


static func clamp_boss_position(pos: Vector3, is_neo: bool, margin: float = 0.0) -> Vector3:
	var b := get_boss_bounds(is_neo)
	var m := maxf(0.0, margin)
	var x := clampf(pos.x, b.position.x + m, b.end.x - m)
	var z := clampf(pos.z, b.position.y + m, b.end.y - m)
	if is_neo and absf(x) > 60.0 and absf(x) < 275.0 and z > -505.0:
		x = clampf(x, -46.0, 46.0) if absf(x) < 155.0 else (signf(x) * 285.0)
	return Vector3(x, pos.y, z)


static func is_in_odaiba(x: float, z: float) -> bool:
	return ODAIBA_RECT.has_point(Vector2(x, z))


static func is_on_odaiba_causeway(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	var ab := ODAIBA_CAUSEWAY_B - ODAIBA_CAUSEWAY_A
	var t := clampf((p - ODAIBA_CAUSEWAY_A).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(ODAIBA_CAUSEWAY_A + ab * t) <= ODAIBA_CAUSEWAY_HALF_W


static func is_in_bay(x: float, z: float) -> bool:
	if is_in_odaiba(x, z) or is_on_odaiba_causeway(x, z):
		return false
	if z > 188.0:
		if x > -150.0:
			return true
		return z > 195.0
	if x > 250.0:
		if z >= -350.0 and z <= 38.0 and x <= 332.0:
			return false
		return true
	if x > 188.0 and z > 94.0:
		return (x - 188.0) + (z - 94.0) > 84.0
	return false


static func is_on_road_or_corridor(x: float, z: float, pad: float = 11.0) -> bool:
	# 1. Clear DekaBase HQ Compound & Front Plaza
	if x > -68.0 - pad and x < 68.0 + pad and z > -40.0 - pad and z < 70.0 + pad:
		return true
	# 2. Clear 116m wide Central Mecha Combat Boulevard corridor (allows dense urban flanks while keeping Robo 3P clear!)
	if absf(x) < (46.0 + pad) and z < -32.0 and z > -555.0:
		return true
	# 3. Keep 3P Mecha orbit camera pocket clear on East flank of front arena (X=+68..+116, Z=-125..-65)
	if x > 62.0 and x < 118.0 and z > -135.0 and z < -62.0:
		return true
	# 4. Clear Park zones immediately around HQ
	for r: Rect2 in PARK_ZONES:
		if r.grow(pad * 0.35).has_point(Vector2(x, z)):
			return true
	# 5. Check all road corridors
	for rd in ROADS:
		var a: Vector2 = rd["a"]
		var b: Vector2 = rd["b"]
		var hw: float = float(rd["w"]) * 0.5 + pad
		if absf(a.x - b.x) < 1.0:
			var zmin := minf(a.y, b.y) - pad
			var zmax := maxf(a.y, b.y) + pad
			if absf(x - a.x) < hw and z >= zmin and z <= zmax:
				return true
		else:
			var xmin := minf(a.x, b.x) - pad
			var xmax := maxf(a.x, b.x) + pad
			if absf(z - a.y) < hw and x >= xmin and x <= xmax:
				return true
	# 6. Clear Shuto Expressway viaduct piers corridor
	if absf(x + 180.0) < (12.0 + pad * 0.5) and z > -550.0 and z < 140.0:
		return true
	if absf(z + 578.0) < (13.0 + pad * 0.5) and x > -150.0 and x < 210.0:
		return true
	return false


static func generate_building_parcels() -> Array[Dictionary]:
	## Deterministically generates ~270 film-accurate Megalo City buildings:
	## 1. Hand-placed Hero Show-Canon Neighbors around DekaBase HQ (exact tv_tokuonna_dekabase.jpg & crwl_033.jpg!)
	## 2. Dense 4-12F Japanese mid-rise blocks + 18-30F skyscraper skyline clusters across all city wards
	## 3. East Harbor Industrial Warehouses
	## Archetype IDs:
	##   0 = Bldg_CurvedRibbedTower   (28x24x74m)
	##   1 = Bldg_TealGlassTower      (26x24x70m)
	##   2 = Bldg_WhiteSlitSlab       (30x18x52m)
	##   3 = Bldg_BeigeBalconyMidrise (24x18x28m)
	##   4 = Bldg_OliveApartments     (24x16x18m)
	##   5 = Bldg_SteppedHighrise     (32x30x92m)
	##   6 = Bldg_CorporateGlassTwin  (28x26x84m)
	##   7 = Bldg_HarborWarehouse     (38x22x13m)
	var list: Array[Dictionary] = []

	# === A. HERO SHOW-CANON NEIGHBORS IMMEDIATELY FRAMING DEKABASE HQ (EXACT tv_tokuonna_dekabase.jpg & crwl_033.jpg!) ===
	var hero_specs := [
		# 1. Viewer-LEFT behind HQ (+X sightline from front-3/4 cam at (-76, 6.4, -76)):
		#    Curved Ribbed Pale-Grey Tower hugging HQ's left shoulder + Dark Teal Glass Tower + Beige/White mid-rises!
		{"type": 0, "pos": Vector3(  88.0, 0.0,  68.0), "scale": Vector3(1.04, 0.96, 1.04), "rot_y": 0.25,     "col": true},
		{"type": 1, "pos": Vector3( 138.0, 0.0,  42.0), "scale": Vector3(1.02, 0.94, 1.00), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3( 148.0, 0.0,  -6.0), "scale": Vector3(1.12, 0.96, 1.08), "rot_y": PI * 0.5, "col": true},
		{"type": 2, "pos": Vector3( 108.0, 0.0, 114.0), "scale": Vector3(0.98, 0.86, 1.00), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3( 152.0, 0.0,  86.0), "scale": Vector3(1.10, 1.05, 1.08), "rot_y": PI * 0.5, "col": true},
		{"type": 4, "pos": Vector3( 148.0, 0.0, 128.0), "scale": Vector3(1.12, 1.20, 1.05), "rot_y": 0.0,      "col": true},

		# 2. Viewer-RIGHT behind HQ's glowing red turbine (exact sightline Z=+104..+145, X=-72..+54!):
		#    14F Pale Off-White Recessed-Slit Slab + Dark Slate Office Tower + Warm Tan 7F Concrete Foreground Block!
		{"type": 2, "pos": Vector3(  -6.0, 0.0, 128.0), "scale": Vector3(1.05, 0.98, 1.00), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3( -38.0, 0.0, 108.0), "scale": Vector3(1.04, 0.88, 1.02), "rot_y": 0.0,      "col": true},
		{"type": 6, "pos": Vector3( -54.0, 0.0, 144.0), "scale": Vector3(0.95, 0.80, 0.94), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3(  44.0, 0.0, 130.0), "scale": Vector3(1.14, 1.12, 1.10), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3(-102.0, 0.0, 122.0), "scale": Vector3(1.12, 1.05, 1.10), "rot_y": PI * 0.5, "col": true},
		{"type": 2, "pos": Vector3(-118.0, 0.0,  72.0), "scale": Vector3(1.00, 0.96, 1.00), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3(-126.0, 0.0,  22.0), "scale": Vector3(1.08, 0.96, 1.10), "rot_y": PI * 0.5, "col": true},
		{"type": 4, "pos": Vector3(-126.0, 0.0, -18.0), "scale": Vector3(1.05, 1.10, 1.05), "rot_y": 0.0,      "col": true},

		# 3. Front Boulevard Gateway Towers (set back to X=±122 on front arena so 3P Mecha orbit camera NEVER clips!)
		{"type": 2, "pos": Vector3(-106.0, 0.0, -98.0), "scale": Vector3(1.04, 1.04, 1.02), "rot_y": PI * 0.5, "col": true},
		{"type": 1, "pos": Vector3( 134.0, 0.0,-102.0), "scale": Vector3(1.02, 1.04, 1.02), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3(-144.0, 0.0,-102.0), "scale": Vector3(1.15, 1.22, 1.10), "rot_y": 0.0,      "col": true},
		{"type": 0, "pos": Vector3( 138.0, 0.0,-142.0), "scale": Vector3(0.96, 0.94, 0.96), "rot_y": -0.3,     "col": true},

		# 4. Mid-Boulevard Framing Skyscrapers (framing the 75m Mechanoid Boss arena at Z=-295!)
		{"type": 5, "pos": Vector3(-104.0, 0.0,-206.0), "scale": Vector3(1.00, 0.98, 1.00), "rot_y": 0.0,      "col": true},
		{"type": 6, "pos": Vector3( 116.0, 0.0,-208.0), "scale": Vector3(1.02, 1.02, 1.02), "rot_y": PI * 0.5, "col": true},
		{"type": 1, "pos": Vector3(-102.0, 0.0,-318.0), "scale": Vector3(1.05, 1.12, 1.05), "rot_y": 0.0,      "col": true},
		{"type": 5, "pos": Vector3( 112.0, 0.0,-322.0), "scale": Vector3(1.02, 1.05, 1.02), "rot_y": PI,       "col": true},
		{"type": 0, "pos": Vector3(-104.0, 0.0,-430.0), "scale": Vector3(1.04, 1.06, 1.04), "rot_y": 0.4,      "col": true},
		{"type": 2, "pos": Vector3( 106.0, 0.0,-430.0), "scale": Vector3(1.08, 1.24, 1.08), "rot_y": PI * 0.5, "col": true},
		{"type": 6, "pos": Vector3(-144.0, 0.0,-212.0), "scale": Vector3(0.98, 0.88, 0.98), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3( 148.0, 0.0,-210.0), "scale": Vector3(1.10, 1.26, 1.12), "rot_y": 0.0,      "col": true},
		{"type": 2, "pos": Vector3(-144.0, 0.0,-322.0), "scale": Vector3(1.04, 1.15, 1.02), "rot_y": PI * 0.5, "col": true},
		{"type": 0, "pos": Vector3( 148.0, 0.0,-320.0), "scale": Vector3(0.95, 0.95, 0.95), "rot_y": 0.0,      "col": true},
		{"type": 3, "pos": Vector3(-144.0, 0.0,-432.0), "scale": Vector3(1.12, 1.18, 1.10), "rot_y": 0.0,      "col": true},
		{"type": 1, "pos": Vector3( 148.0, 0.0,-430.0), "scale": Vector3(1.00, 1.08, 1.00), "rot_y": 0.0,      "col": true},

		# 5. Northern Skyline Anchor Backdrop behind Boss & Megalo Tower (Z = -525..-685)
		{"type": 5, "pos": Vector3(-78.0,  0.0,-540.0), "scale": Vector3(1.08, 1.12, 1.08), "rot_y": 0.0,      "col": true},
		{"type": 6, "pos": Vector3( 78.0,  0.0,-540.0), "scale": Vector3(1.06, 1.16, 1.06), "rot_y": PI * 0.5, "col": true},
		{"type": 0, "pos": Vector3(-132.0, 0.0,-645.0), "scale": Vector3(1.12, 1.18, 1.12), "rot_y": 0.1,      "col": false},
		{"type": 5, "pos": Vector3( 130.0, 0.0,-650.0), "scale": Vector3(1.14, 1.24, 1.14), "rot_y": PI,       "col": false},
		{"type": 1, "pos": Vector3(-56.0,  0.0,-665.0), "scale": Vector3(1.10, 1.20, 1.10), "rot_y": 0.0,      "col": false},
		{"type": 6, "pos": Vector3( 58.0,  0.0,-665.0), "scale": Vector3(1.10, 1.14, 1.10), "rot_y": PI * 0.5, "col": false},
	]
	for hs in hero_specs:
		list.append(hs)

	# === B. MID-BOULEVARD TOKYO URBAN CANYON STREET-WALL BLOCKS (crwl_058.jpg — closes bare gap past Z=-175 while leaving 80m combat width!) ===
	var canyon_zs := [-188.0, -228.0, -298.0, -338.0, -408.0, -448.0]
	var canyon_lt: Array[int] = [2, 3, 2, 4, 3, 2]
	var canyon_rt: Array[int] = [3, 2, 4, 2, 2, 3]
	for ci in canyon_zs.size():
		var cz: float = float(canyon_zs[ci])
		var lt: int = canyon_lt[ci]
		var rt: int = canyon_rt[ci]
		list.append({"type": lt, "pos": Vector3(-62.0, 0.0, cz), "scale": Vector3(0.94, 0.62 if lt == 2 else 0.92, 0.94), "rot_y": PI * 0.5, "col": true})
		list.append({"type": rt, "pos": Vector3( 62.0, 0.0, cz), "scale": Vector3(0.94, 0.60 if rt == 2 else 0.95, 0.94), "rot_y": -PI * 0.5, "col": true})

	# === C. EAST HARBOR INDUSTRIAL WAREHOUSES (adjacent to Container Quay) ===
	for wz in [-315.0, -248.0, -188.0, -112.0, -14.0]:
		list.append({
			"type": 7, "pos": Vector3(230.0, 0.0, wz),
			"scale": Vector3(1.0, 1.0, 1.0), "rot_y": PI * 0.5, "col": true,
		})

	# === D. DENSE TOKYO/MEGALO CITY URBAN BLOCK GRID (Film-measured ratios: ~44% Chalky White / 24% Beige / 15% Olive / 17% Dark Glass & Curved!) ===
	var rng := RandomNumberGenerator.new()
	rng.seed = 20040215

	var gx := -640.0
	while gx <= 230.0:
		var gz := -695.0
		while gz <= 152.0:
			var px := gx + rng.randf_range(-4.0, 4.0)
			var pz := gz + rng.randf_range(-4.0, 4.0)
			if not is_in_bay(px, pz) and not is_on_road_or_corridor(px, pz, 10.5):
				var too_close := false
				for ex in list:
					var ep: Vector3 = ex["pos"]
					if Vector2(px - ep.x, pz - ep.z).length() < 26.5:
						too_close = true
						break
				if not too_close:
					var dist_center := Vector2(px, pz + 240.0).length()
					var roll := rng.randf()
					var btype := 2
					var sy := 1.0
					if px < -230.0 and pz < -80.0 and pz > -470.0 and roll < 0.36:
						btype = [5, 1, 6, 0, 2][rng.randi() % 5]
						sy = rng.randf_range(0.76, 1.18)
					elif pz < -510.0 and roll < 0.44:
						btype = [5, 6, 1, 2, 0][rng.randi() % 5]
						sy = rng.randf_range(0.74, 1.18)
					elif roll < 0.44:
						btype = 2 # ~44% Iconic chalky off-white Japanese punched-window concrete!
						sy = rng.randf_range(0.46, 0.96)
					elif roll < 0.68:
						btype = 3 # ~24% Warm putty-beige Japanese balcony blocks!
						sy = rng.randf_range(0.76, 1.24)
					elif roll < 0.83:
						btype = 4 # ~15% Weathered olive-khaki Showa residential!
						sy = rng.randf_range(0.80, 1.32)
					elif roll < 0.93:
						btype = 1 # Dark teal-navy glass curtain towers
						sy = rng.randf_range(0.56, 1.02)
					else:
						btype = [0, 6][rng.randi() % 2]
						sy = rng.randf_range(0.56, 0.96)

					var sx := rng.randf_range(0.82, 1.12)
					var sz := rng.randf_range(0.82, 1.12)
					var ry := float(rng.randi() % 4) * (PI * 0.5)
					var need_col := dist_center < 460.0
					list.append({
						"type": btype,
						"pos": Vector3(px, 0.0, pz),
						"scale": Vector3(sx, sy, sz),
						"rot_y": ry,
						"col": need_col,
					})
			gz += 31.0
		gx += 31.0

	# === E. LOW-RISE TOKYO URBAN INFILL TIER (2F-5F shops/apartments closing sterile chessboard gaps between towers!) ===
	var ix := -540.0
	while ix <= 210.0:
		var iz := -580.0
		while iz <= 145.0:
			var px := ix + rng.randf_range(-4.5, 4.5)
			var pz := iz + rng.randf_range(-4.5, 4.5)
			if not is_in_bay(px, pz) and not is_on_road_or_corridor(px, pz, 8.5):
				var too_close := false
				for ex in list:
					var ep: Vector3 = ex["pos"]
					if Vector2(px - ep.x, pz - ep.z).length() < 18.2:
						too_close = true
						break
				if not too_close:
					var bt_in: int = [3, 4, 2][rng.randi() % 3]
					var sy_in := rng.randf_range(0.32, 0.56) if bt_in == 2 else (rng.randf_range(0.42, 0.72) if bt_in == 3 else rng.randf_range(0.55, 0.88))
					list.append({
						"type": bt_in,
						"pos": Vector3(px, 0.0, pz),
						"scale": Vector3(rng.randf_range(0.56, 0.72), sy_in, rng.randf_range(0.56, 0.72)),
						"rot_y": float(rng.randi() % 4) * (PI * 0.5),
						"col": false,
						"infill": true,
					})
			iz += 24.0
		ix += 24.0

	return list
