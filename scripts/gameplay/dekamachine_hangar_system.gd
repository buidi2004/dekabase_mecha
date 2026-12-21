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
signal patgyror_flight_ready()
signal ground_quake_impulse(origin: Vector3, intensity: float)

enum State {
	DOCKED_IN_HANGAR,
	LAUNCHING,
	SQUAD_5_VEHICLES,
	COMBINING_GATTAI,
	COMBINED_ROBO_45M,
	SPLITTING,
	RECALLING_TO_HANGAR,
	PATSTRIKER_01_SOLO,
}

const GLB_VEHICLES_PATH := "res://assets/models/dekamachines_5squad.glb"
const PATSTRIKER_PLAZA_PARK_POS := Vector3(-2.0, 0.0, -20.0)

# Canonical Film-Accurate Housing: ALL 5 DekaMachines live INSIDE DekaBase itself (NO detached East shed!)
#   - Form 1 HQ     : Sub-Level B1 Vaulted Steel Hangar (-11.2m) launching through HQ's Sliding Lower Flanks (`lfel_side_04..06`, `lfel_003..009`)
#   - Form 2 Crawler: 5 Internal Clamshell Garages (#01 Nose Canopy + '1' Girder Ramp, #02 Rear-R VTOL, #03 Rear-L, #04/#05 Front Wings, `crwl_030..034`)
const HANGAR_WORLD_POS := Vector3(0.0, 0.0, 26.0)
const CONTROL_CONSOLE_FLANK := Vector3(24.5, 0.0, 1.5) # Parked cleanly beside Starboard Front Paw glass corner (>19m clear of Z=+21.0 flank launch runway!)

enum LaunchMode {
	HQ_FLANK_B1,
	CRAWLER_5BAY,
	ROBO_AUX_FLANK,
}

# Canonical Megalo City Wide-Boulevard Autonomous Patrol Circuit (strictly on MegaloCityLayout.ROADS, clear of Bay & HQ!)
const AI_PATROL_ROUTE: Array[Vector3] = [
	Vector3(    0.0, 0.0,   -52.0),  # HQ Front Waterfront Arterial
	Vector3(    0.0, 0.0,  -155.0),  # Megalo Central Blvd South
	Vector3(    0.0, 0.0,  -375.0),  # Megalo Central Blvd North
	Vector3(    0.0, 0.0, -1080.0),  # North Outer Plain Boulevard
	Vector3( -620.0, 0.0, -1080.0),  # NW Outer Highway
	Vector3(-1060.0, 0.0,  -760.0),  # West Industrial North
	Vector3(-1060.0, 0.0,  -260.0),  # West Industrial South
	Vector3( -220.0, 0.0,  -375.0),  # West Financial North Intersection
	Vector3( -220.0, 0.0,  -155.0),  # West Financial Mid
	Vector3( -220.0, 0.0,   -52.0),  # West Waterfront Arterial
	Vector3(    0.0, 0.0,   -52.0),  # Return across HQ Front Plaza
	Vector3(  185.0, 0.0,   -52.0),  # East Harbor South
	Vector3(  185.0, 0.0,  -265.0),  # East Harbor Mid
	Vector3(  185.0, 0.0,  -375.0),  # East Harbor North
	Vector3(  680.0, 0.0,  -420.0),  # East Central Boulevard
	Vector3(  680.0, 0.0, -1080.0),  # NE Outer Plain Return
]

# B1 Vault bay X spacing in Godot local space under rotate_y_180=true (TV-Canon `lfel_003.jpg`: #05 L -> #01 R!)
const BAY_LOCAL_XS := [-20.8, -10.4, 0.0, +10.4, +20.8]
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
const VEHICLE_SPECS := [
	{
		"code": "01", "short": "#01 PATSTRIKER", "pilot": "DEKARED #01",
		"max_patrol": 28.0, "max_turbo": 44.5, "accel": 25.0, "cam_h": 5.8, "cam_1p_y": 4.15, "cam_1p_z": 1.40,
		"muzzle_x": 2.05, "muzzle_y": 1.65, "muzzle_z": -5.65, "fire_cd": 0.22,
		"weapon": "SONG PHÁO MŨI #01", "weapon_desc": "Song pháo plasma đỏ mũi xe",
		"special": "STRIKER RAIL 4×", "special_desc": "4 tia đại bác truy kích xa", "q_max": 3.5,
		"f_name": "TURBO RAM SÓNG", "f_desc": "Húc xung kích hất tung địch", "f_max": 5.2,
		"t_name": "KHÓA ĐUỔI +25%", "t_desc": "Quét radar +25% DMG 8s", "t_max": 7.5,
		"r_name": "ĐỘI HÌNH 5 XE XẢ!", "r_desc": "5 xe xả loạt 15 tia pháo!",
		"accent": Color(1.0, 0.28, 0.24),
	},
	{
		"code": "02", "short": "#02 PAT GYROR", "pilot": "DEKABLUE #02",
		"max_patrol": 46.0, "max_turbo": 82.0, "accel": 28.0, "cam_h": 2.5, "cam_1p_y": 4.42, "cam_1p_z": -2.50,
		"muzzle_x": 2.20, "muzzle_y": 1.40, "muzzle_z": -5.20, "fire_cd": 0.16,
		"weapon": "GYRO VULCAN", "weapon_desc": "Song pháo không chiến 6-DOF",
		"special": "6 PAT-MISSILE", "special_desc": "6 tên lửa cong tự tìm địch", "q_max": 4.6,
		"f_name": "GYRO WAPPER", "f_desc": "Còng S.P.D. khóa & phá Boss", "f_max": 7.5,
		"t_name": "ĐÈN PHA QUÉT", "t_desc": "Choáng & đánh dấu +35% DMG", "t_max": 8.0,
		"r_name": "GYRO STORM!", "r_desc": "3× Rotor · Beam · 12 Tên lửa",
		"accent": Color(0.24, 0.72, 1.0),
	},
	{
		"code": "03", "short": "#03 PATRAILER", "pilot": "DEKAGREEN #03",
		"max_patrol": 24.5, "max_turbo": 37.5, "accel": 21.0, "cam_h": 6.4, "cam_1p_y": 4.85, "cam_1p_z": 1.95,
		"muzzle_x": 2.35, "muzzle_y": 2.25, "muzzle_z": -6.40, "fire_cd": 0.28,
		"weapon": "SONG PHÁO GIÁP 6×6", "weapon_desc": "Đại bác bọc thép (-25% DMG)",
		"special": "6 ĐẠN CONTAINER", "special_desc": "6 đạn pháo từ khoang xe #03", "q_max": 4.5,
		"f_name": "HÚC ĐỊA CHẤN BỌC THÉP", "f_desc": "Húc 240 DMG địa chấn phá Boss", "f_max": 6.0,
		"t_name": "SỬA GIÁP DÃ CHIẾN", "t_desc": "Hồi +1400 Giáp & +25% NL", "t_max": 9.5,
		"r_name": "CONTAINER OVERDRIVE!", "r_desc": "10 đạn hạng nặng +1800 giáp!",
		"accent": Color(0.22, 0.90, 0.44),
	},
	{
		"code": "04", "short": "#04 PATARMOR", "pilot": "DEKAYELLOW #04",
		"max_patrol": 26.2, "max_turbo": 40.5, "accel": 23.5, "cam_h": 6.2, "cam_1p_y": 4.70, "cam_1p_z": 1.65,
		"muzzle_x": 2.25, "muzzle_y": 2.40, "muzzle_z": -5.40, "fire_cd": 0.24,
		"weapon": "SONG PHÁO SWAT VÀNG", "weapon_desc": "Tia xung vàng chiến thuật #04",
		"special": "PATARMOR FLASH 120M", "special_desc": "Đèn pha 120m choáng cắt Boss", "q_max": 5.2,
		"f_name": "SOI ĐIỂM YẾU +35%", "f_desc": "Đèn pha soi +35% DMG 8s", "f_max": 7.0,
		"t_name": "KHIÊN GIÁP SWAT", "t_desc": "Khiên SWAT -70% DMG 4.5s", "t_max": 8.5,
		"r_name": "SOLAR FLOODLIGHT NOVA!", "r_desc": "Chớp pha chói + 8 pháo vàng!",
		"accent": Color(1.0, 0.84, 0.22),
	},
	{
		"code": "05", "short": "#05 PATSIGNALER", "pilot": "DEKAPINK #05",
		"max_patrol": 27.2, "max_turbo": 42.5, "accel": 24.5, "cam_h": 6.0, "cam_1p_y": 4.65, "cam_1p_z": 1.55,
		"muzzle_x": 2.10, "muzzle_y": 2.35, "muzzle_z": -5.30, "fire_cd": 0.18,
		"weapon": "XUNG PHÁO TÍN HIỆU", "weapon_desc": "Xung tín hiệu liên thanh #05",
		"special": "CÒNG STOP BEAM", "special_desc": "Vòng STOP khóa & choáng Boss", "q_max": 6.2,
		"f_name": "SÓNG CÒI SONIC 360°", "f_desc": "Xung còi hất văng & bứt tốc", "f_max": 5.0,
		"t_name": "KHIÊN TÍN HIỆU STOP", "t_desc": "Màn chắn STOP -70% DMG 4.5s", "t_max": 8.5,
		"r_name": "JUDGEMENT SIGNAL LASER!", "r_desc": "Pháo GUILTY 2× DMG + 8 tia!",
		"accent": Color(1.0, 0.44, 0.76),
	},
]
const GROUND_CYCLE := [0, 2, 3, 4]
const WHEEL_RADII := [1.14, 0.58, 1.08, 1.24, 1.60]
# Exact CAD Oriented 3D Solid Hull Dimensions (W, H, L in meters) for Zero-Wall-Clipping Jolt Shape Depenetration & Minkowski DekaBase OBB Clearance!
const VEH_HULL_BOXES := [
	Vector3(7.40, 3.20, 11.60), # #01 PatStriker (half_w=3.70, half_l=5.80)
	Vector3(6.40, 3.60, 11.60), # #02 PatGyror   (half_w=3.20, half_l=5.80)
	Vector3(6.60, 5.20, 15.40), # #03 PatRailer  (half_w=3.30, half_l=7.70)
	Vector3(7.40, 5.00, 13.00), # #04 PatArmor   (half_w=3.70, half_l=6.50)
	Vector3(6.40, 5.00, 12.60), # #05 PatSignaler(half_w=3.20, half_l=6.30)
]

# Distinct Per-Vehicle 2nd-Order Suspension, Mass, Cornering Grip & Collision Radii (DM01..DM05):
#   #01 PatStriker (18t): stiff sport 6-wheel coilover + 4-wheel Ackermann steer
#   #02 PatGyror   (24t): VTOL ground-effect hover cushion + oleo touchdown struts
#   #03 PatRailer  (62t): heavy 10-wheel air-ride semi-truck (deep inertia & brake dive)
#   #04 PatArmor   (38t): armored SWAT 4x4 medium-stiff dampers
#   #05 PatSignaler(16t): agile lightweight balloon-tire lively rebound
const VEH_PHYS := [
	{"mass_t": 18.0, "rad": 5.4, "k_heave": 52.0, "d_heave": 10.5, "k_pitch": 38.0, "d_pitch": 8.2, "k_roll": 42.0, "d_roll": 8.8, "pitch_g": 0.0028, "roll_g": 0.0052, "steer_max": 0.48, "yaw_rate": 2.35, "grip": 8.6, "drift_grip": 2.3, "ripple": 0.022, "wheelbase": 9.0,  "track_w": 5.2, "cg_h": 1.35, "pacejka_b": 8.8, "pacejka_c": 1.45, "pacejka_d": 1.18, "drift_d": 0.44, "yaw_inert": 1.00, "aero_drag": 0.0020, "downforce": 0.00022, "gears": 6},
	{"mass_t": 24.0, "rad": 5.6, "k_heave": 36.0, "d_heave": 7.4,  "k_pitch": 28.0, "d_pitch": 6.5, "k_roll": 30.0, "d_roll": 6.8, "pitch_g": 0.0030, "roll_g": 0.0062, "steer_max": 0.44, "yaw_rate": 2.15, "grip": 6.5, "drift_grip": 3.0, "ripple": 0.016, "wheelbase": 8.4,  "track_w": 5.4, "cg_h": 1.75, "pacejka_b": 7.4, "pacejka_c": 1.38, "pacejka_d": 1.00, "drift_d": 0.50, "yaw_inert": 1.25, "aero_drag": 0.0018, "downforce": 0.00014, "gears": 5},
	{"mass_t": 62.0, "rad": 6.6, "k_heave": 26.0, "d_heave": 6.8,  "k_pitch": 22.0, "d_pitch": 6.2, "k_roll": 24.0, "d_roll": 6.5, "pitch_g": 0.0044, "roll_g": 0.0050, "steer_max": 0.36, "yaw_rate": 1.68, "grip": 5.6, "drift_grip": 2.8, "ripple": 0.014, "wheelbase": 12.6, "track_w": 5.6, "cg_h": 2.35, "pacejka_b": 6.4, "pacejka_c": 1.32, "pacejka_d": 0.92, "drift_d": 0.54, "yaw_inert": 2.25, "aero_drag": 0.0032, "downforce": 0.00008, "gears": 8},
	{"mass_t": 38.0, "rad": 5.8, "k_heave": 34.0, "d_heave": 7.8,  "k_pitch": 29.0, "d_pitch": 7.0, "k_roll": 31.0, "d_roll": 7.2, "pitch_g": 0.0036, "roll_g": 0.0058, "steer_max": 0.42, "yaw_rate": 1.92, "grip": 6.8, "drift_grip": 2.7, "ripple": 0.020, "wheelbase": 9.6,  "track_w": 5.8, "cg_h": 2.10, "pacejka_b": 7.5, "pacejka_c": 1.38, "pacejka_d": 1.04, "drift_d": 0.48, "yaw_inert": 1.58, "aero_drag": 0.0028, "downforce": 0.00010, "gears": 6},
	{"mass_t": 16.0, "rad": 5.2, "k_heave": 29.0, "d_heave": 5.8,  "k_pitch": 26.0, "d_pitch": 5.6, "k_roll": 26.0, "d_roll": 5.8, "pitch_g": 0.0042, "roll_g": 0.0072, "steer_max": 0.50, "yaw_rate": 2.48, "grip": 7.4, "drift_grip": 2.2, "ripple": 0.032, "wheelbase": 7.8,  "track_w": 5.0, "cg_h": 1.65, "pacejka_b": 8.4, "pacejka_c": 1.44, "pacejka_d": 1.12, "drift_d": 0.38, "yaw_inert": 0.84, "aero_drag": 0.0022, "downforce": 0.00012, "gears": 6},
]

# Deployed V-Formation offsets relative to Lead Vehicle DM01_PatStriker (local +X right, +Z rear — sits cleanly inside 46m Megalo Blvd with >5.4m curb/guardrail/signal clearance & >=3.85m pairwise capsule gaps!)
const FORMATION_OFFSETS := [
	Vector3(0.0, 0.0, 0.0),
	Vector3(9.0, 0.0, 12.5),
	Vector3(-9.0, 0.0, 12.5),
	Vector3(14.8, 0.0, 26.5),
	Vector3(-14.8, 0.0, 26.5),
]

var state: int = State.DOCKED_IN_HANGAR
var launch_mode: int = LaunchMode.HQ_FLANK_B1
var mecha: DekaBaseMechaController = null
var is_piloted_squad := false
var is_piloted_patgyror := false
var active_vehicle_idx: int = 0
var formation_detached := false
var _pending_pilot_vehicle_idx: int = 0
var _veh_special_cd: float = 0.0
var sq_hp := 6800.0
var sq_max_hp := 6800.0
var sq_gauge := 65.0
var _sq_f_cd := 0.0
var _sq_t_cd := 0.0
var _sq_r_cd := 0.0
var _sq_shield_t := 0.0
var _sq_mark_t := 0.0
var _sq_mark_target: Node3D = null
var _sq_ram_t := 0.0
var _sq_clip_label := ""
var _wapper_source_veh_idx := 1
var _searchlight_source_veh_idx := 1
var is_neo_city_active := false
var auto_drive_ai_enabled := false
var unmanned_ai_enabled := false
var is_first_person := false
var alert_active := false
var police_overdrive := false
var env_night_factor := 0.0
var sfx: SpdSfxEngine = null
var _squad_police_rig: SpdPoliceLightKit.PoliceLightRig = null

# Driving physics for Lead PatStriker #01 in State 2
var lead_speed_mps := 0.0
var lead_steer_rad := 0.0
var speed_kmh := 0.0
var cam_yaw := 0.0
var cam_pitch := deg_to_rad(14.0)
var cam_dist := 34.0
var _cam_yaw_vis := 0.0
var _cam_pitch_vis := deg_to_rad(14.0)
var _mouse_orbit_hold_t := 0.0
var _drift_slip_rad := 0.0

# Deep 5-Vehicle 2nd-Order Spring-Damper Suspension, Velocity Inertia & Collision Telemetry
var _veh_vel: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _veh_prev_fwd_spd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_prev_yaw_arr: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_heave_y: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_heave_vel: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_pitch: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_pitch_vel: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_roll: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_roll_vel: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_wall_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_ram_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _pg_was_airborne := false
var _pg_last_vy := 0.0
var _pg_detach_vy := 0.0
var _veh_steer_cur: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _phys_col_cache_t := -10.0
var _phys_dummies_cache: Array[Node] = []
var _phys_mechas_cache: Array[Node] = []
var _last_wall_bounce_count := 0
var _last_trooper_ram_count := 0
var _last_pairwise_sep_count := 0
var _last_pg_touchdown_count := 0

# Deep Simcade Pacejka Tire Dynamics, Weight Transfer, Automatic Gearbox, Per-Wheel Struts & Pooled Tire Smoke (DM01..DM05)
var _veh_yaw_vel: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_slip_rad: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_lat_g: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_lon_g: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_weight_f: Array[float] = [0.5, 0.5, 0.5, 0.5, 0.5]
var _veh_gear: Array[int] = [1, 1, 1, 1, 1]
var _veh_rpm_01: Array[float] = [0.22, 0.22, 0.22, 0.22, 0.22]
var _veh_shift_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_smoke_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_drift_sfx_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_brake_sfx_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_wheel_struts: Array = [] # Per-vehicle Array[Dictionary{node, rest_y, lx, lz, y_scale}]
var _veh_steer_lx: Array = []     # Per-vehicle Array[float] (holder local X for exact Ackermann inner/outer angle)
var _veh_wheel_is_rear: Array = [] # Per-vehicle Array[bool] (holder local Z > 0.25 -> rear axle)
var _veh_rear_contact: Array[Vector2] = [Vector2(2.6, 4.4), Vector2(2.7, 4.2), Vector2(2.8, 6.2), Vector2(2.9, 4.8), Vector2(2.5, 3.8)]
var _tire_smoke_pool: Array[Dictionary] = []
var _tire_smoke_active := false
var _tire_smoke_cursor := 0
var _pg_pod_tilt_x := 0.0
var _pg_ge_dust_cd := 0.0
var _last_drift_smoke_count := 0
var _last_gear_shift_count := 0
var _last_ground_effect_ticks := 0
var _last_max_slip_deg := 0.0
var _last_max_strut_travel_m := 0.0
# Ultra-Deep Tire/Suspension/Lighting State: 28-wheel independent bump-rebound, tire heat, 12Hz ABS, 1-draw MultiMesh skidmarks & live brake/reverse lights!
var _veh_brake_01: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_rev_01: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _veh_tire_temp: Array[float] = [0.18, 0.10, 0.18, 0.18, 0.18]
var _veh_abs_active: Array[bool] = [false, false, false, false, false]
var _veh_skid_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _skid_mmi: MultiMeshInstance3D = null
var _skid_mm: MultiMesh = null
var _skid_slots: Array[Dictionary] = []
var _skid_cursor := 0
var _skid_active := false
var _last_skidmark_count := 0
var _last_road_bump_travel_m := 0.0
var _last_abs_pulse_ticks := 0
var _last_brake_lamp_peak := 0.0
var _last_rev_lamp_peak := 0.0
var _last_ruby_mats_collected := 0
# Cached Zero-Alloc Jolt 3D Oriented Box Shapes for 0.000m Wall/Building/DekaBase Anti-Clipping!
var _veh_hull_shapes: Array[BoxShape3D] = []
var _veh_shape_query: PhysicsShapeQueryParameters3D = null
var _last_obb_wall_pushes := 0
var _last_base_obb_blocks := 0
var _last_recall_wall_avoids := 0
var _last_hq_gyror_max_y_in_cavern := 0.0

# Animation & state timers
var _state_t := 0.0
var _door_open_01: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _pending_combine_after_launch := false
var _pending_pilot_after_launch := false
var _pending_pilot_patgyror_after_launch := false
var _pending_pilot_patgyror_after_split := false
var _pending_pilot_after_combine := false
var _pending_recall_after_split := false
var _pending_autodrive_after_launch := false
var _pending_autodrive_after_split := false
const SH_CINEMA_DUST := preload("res://shaders/tokusatsu_dust_cloud.gdshader")
const SH_CINEMA_SPARK := preload("res://shaders/tokusatsu_spark.gdshader")

var _hq_launch_quake_emitted := false
var _hq_launch_seal_clanked := false
var _crwl_launch_seal_clanked := false
var _cinema_cues: Dictionary = {}
var _cinema_title := "DEKAMACHINE LAUNCH!!"
var _cinema_sub := "5 XE DEKAMACHINE XUẤT KÍCH CHUẨN PHIM TOEI"
var _cinema_slate := "2.35:1 · TOEI FILM"
var _cinema_prog_01 := 0.0
var _cinema_accent := Color(1.0, 0.84, 0.24)
var _c_quake_pos := Vector3.ZERO
var _c_quake_vel := Vector3.ZERO
var _c_quake_roll := 0.0
var _c_quake_roll_vel := 0.0
var _c_shake := 0.0
var _cam_cinema_dof: CameraAttributesPractical
var _cinema_spark_pool: Array[Dictionary] = []
var _cinema_sparks_active := false
var _cinema_vfx_prewarm_frames := 2
var user_fov_offset := 0.0
var user_shake_scale := 1.0
var user_cinema_bars_enabled := true
var _pg_shield_pulse_t := 0.0
var _car_turbo_pulse_t := 0.0


func pulse_patgyror_shield(dur: float = 1.25) -> void:
	if not is_piloted_patgyror:
		return
	_pg_shield_pulse_t = maxf(_pg_shield_pulse_t, dur)
	set_patgyror_shield_held(true)


func pulse_car_turbo_surge(dur: float = 1.6) -> void:
	if not is_piloted_squad:
		return
	_car_turbo_pulse_t = maxf(_car_turbo_pulse_t, dur)
	if sfx != null:
		sfx.play_mecha_sfx("mecha_turbine_shift", -3.0, 0.0, 1.18)
var _combine_center := Vector3(56.0, 0.0, -24.0)
var _combine_yaw := 0.0
var _gattai_flash_played := false
var _gattai_lock_played := false
var _time := 0.0

# Autonomous 5-Vehicle Self-Driving Patrol & Tactical Combat Support AI state
var _ai_wp_idx := 0
var _ai_mode_label := "TUẦN TRA ĐẠI LỘ"
var _ai_combat_active := false
var _ai_orbit_ang := 0.0
var _ai_fire_cds: Array[float] = [0.65, 0.95, 1.35, 1.75, 2.15]
var _ai_target_scan_t := 0.0
var _ai_cached_target: Node3D = null
var _ai_cached_target_giant := false
var _ai_bolts_root: Node3D = null
var _ai_bolt_pool: Array[Dictionary] = []
var _ai_ring_pool: Array[Dictionary] = []
var _ai_bolt_mats: Array[Material] = []

# Scene nodes (integrated directly inside DekaBase HQ & Crawler — zero detached shed!)
var _hangar_root: Node3D
var _console_labels: Array[Label3D] = []
var _console_positions: Array[Vector3] = []
var _console_ring_near := true
var _console_ring_mat: StandardMaterial3D
var _veh_meshes: Array[MeshInstance3D] = []
var _veh_shadow_proxies: Array[MeshInstance3D] = []
var _veh_moving_meshes: Array[MeshInstance3D] = []
var _veh_b1_cols: Array[StaticBody3D] = []
var _veh_b1_col_mask := -1
var _veh_col_rids_cache: Array[RID] = []
var _ray_query: PhysicsRayQueryParameters3D = null
var _b1_inspect_bay_idx := -1
var _b1_inspect_flash_t := 0.0
var _veh_shadows_on := true
var _patgyror_pod_l: Node3D = null
var _patgyror_pod_r: Node3D = null
var _patgyror_gears: Array[Node3D] = []
var _patgyror_gear_rest_y: Array[float] = []
var _patgyror_afterburners: Array[Node3D] = []
var _patgyror_police_fx: Node3D = null
var _patgyror_fold_01 := 0.0
var _patgyror_gear_retract_01 := 0.0

# Playable #02 Pat Gyror VTOL Free-Flight & Deep Aerial Combat State
var pg_hp := 4800.0
var pg_max_hp := 4800.0
var pg_gauge := 55.0
var pg_altitude_m := 0.0
var pg_vel := Vector3.ZERO
var pg_fwd_speed_mps := 0.0
var pg_roll_rad := 0.0
var pg_pitch_rad := 0.0
var pg_mach_active := false
var _pg_vulcan_cd := 0.0
var _pg_vulcan_side := 0
var _pg_q_cd := 0.0
var _pg_f_cd := 0.0
var _pg_alt_cd := 0.0
var _pg_t_cd := 0.0
var _pg_shield_held := false
var _pg_shield_press_t := 0.0
var _pg_shield_counter_cd := 0.0
var _pg_iframe_t := 0.0
var _pg_roll_anim_t := 0.0
var _pg_roll_dir := 1.0
var _pg_mark_t := 0.0
var _pg_mark_target: Node3D = null
var _pg_wapper_t := 0.0
var _pg_wapper_target: Node3D = null
var _pg_wapper_is_giant := false
var _pg_storm_t := 0.0
var _pg_storm_missile_t := 0.0
var _pg_flash_beam_t := 0.0
var _pg_target_scan_t := 0.0
var _pg_lock_target: Node3D = null
var _pg_lock_is_giant := false
var _pg_clip_label := "Tuần Tra Không Trung VTOL"
var _pg_out_of_combat_t := 0.0

# Pre-Allocated Zero-Alloc Aerial Combat VFX Pool for #02 Pat Gyror
var _pg_vfx_root: Node3D = null
var _pg_vulcan_pool: Array[Dictionary] = []
var _pg_missile_pool: Array[Dictionary] = []
var _pg_shield_dome: MeshInstance3D = null
var _pg_wapper_root: Node3D = null
var _pg_wapper_ring_a: MeshInstance3D = null
var _pg_wapper_ring_b: MeshInstance3D = null
var _pg_wapper_beam: MeshInstance3D = null
var _pg_storm_beam_l: MeshInstance3D = null
var _pg_storm_beam_r: MeshInstance3D = null
var _pg_searchlight_beam: MeshInstance3D = null
var _pg_wing_trail_l: MeshInstance3D = null
var _pg_wing_trail_r: MeshInstance3D = null
var _vtol_flare_disc: MeshInstance3D = null
var _vtol_flare_light: OmniLight3D = null
var _hq_amber_sill_root: Node3D = null
var _hq_amber_stud_mats: Array[StandardMaterial3D] = []
var _steam_puffs: Array[MeshInstance3D] = []
var _crwl_launch_origin := Vector3(0.0, 0.0, 26.0)
var _crwl_launch_yaw := 0.0
var _crwl_bay_open_cached := 0.0
var _hq_flank_open_cached := 0.0
var _b1_walk_visible := false
var _qa_pose_frozen := false

var _squad_root: Node3D
var _vehicles: Array[Node3D] = []
var _veh_wheels: Array = []       # Array[Array[Node3D]]
var _veh_steers: Array = []       # Array[Array[Node3D]]
var _veh_rotors: Array[Node3D] = []
var _veh_prev_pos: Array[Vector3] = []
var _veh_start_pos: Array[Vector3] = []
var _veh_split_dst: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _veh_start_yaw: Array[float] = []
var _veh_recall_phase: Array[int] = [0, 0, 0, 0, 0]
var _veh_prev_speed: float = 0.0
var _observer_world_pos: Vector3 = Vector3.ZERO
var _cinema_cam_last_slate: String = ""
var _cinema_cam_smooth_pos: Vector3 = Vector3.ZERO
var _cinema_cam_smooth_tgt: Vector3 = Vector3.ZERO
var _cinema_cam_smooth_fov: float = 40.0
var _cinema_cam_inited: bool = false
var _crwl_touchdown_puffed: Array[bool] = [false, false, false, false, false]
var _hq_launch_dust_t: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _crwl_recall_gyror_step: int = 0
var _near_base_dock_hint: bool = false

# Shared Existing PatStriker #01 Cockpit (`DekarangerRoboCockpit` — Zero Extra VRAM!) + Boarding Ring + Twin Blasters!
var patstriker_cockpit: DekarangerRoboCockpit = null
var patstriker_cockpit_home: Node3D = null
var patstriker_cockpit_home_pos := Vector3(0.0, 38.2, -9.2)
var _cockpit_mounted_on_car := false
var _v1_board_ring: MeshInstance3D = null
var _v1_board_ring_mat: StandardMaterial3D = null
var _v1_board_lbl: Label3D = null
var _v1_blaster_cd := 0.0
var _v1_blaster_side := 0
var _v1_prev_yaw := 0.0
var _v1_was_drifting := false
var _v1_orient_node: Node3D = null
var _v1_fx_node: Node3D = null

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
	_build_ai_support_vfx()
	_build_patgyror_combat_vfx()
	_snap_docked_in_hangar(true)


func _build_hangar() -> void:
	## Film-Accurate Integrated Launch Console & Pooled Steam/VTOL FX — NO detached East shed (`spd_5bay_hangar.glb` removed)!
	_hangar_root = Node3D.new()
	_hangar_root.name = "DekaBase_IntegratedLaunchFX"
	add_child(_hangar_root)

	# Compact Exterior Flank Scramble Pedestal beside DekaBase HQ's Starboard Sliding Flank Portal (`lfel_side_06`)
	_console_ring_mat = StandardMaterial3D.new()
	_console_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_console_ring_mat.albedo_color = Color(0.18, 0.88, 1.0, 0.85)
	_console_ring_mat.emission_enabled = true
	_console_ring_mat.emission = Color(0.18, 0.88, 1.0)
	_console_ring_mat.emission_energy_multiplier = 2.6
	_console_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var shared_ped_mesh := BoxMesh.new(); shared_ped_mesh.size = Vector3(1.25, 1.25, 0.72)
	var shared_ped_mat := StandardMaterial3D.new()
	shared_ped_mat.albedo_color = Color(0.14, 0.18, 0.25); shared_ped_mat.metallic = 0.72; shared_ped_mat.roughness = 0.34
	var shared_ring_mesh := TorusMesh.new(); shared_ring_mesh.inner_radius = 1.55; shared_ring_mesh.outer_radius = 1.80; shared_ring_mesh.rings = 24; shared_ring_mesh.ring_segments = 6
	_console_labels.clear()
	_console_positions.clear()

	var cp := CONTROL_CONSOLE_FLANK
	var ped := MeshInstance3D.new()
	ped.mesh = shared_ped_mesh
	ped.position = cp + Vector3(0.0, 0.625, 0.0)
	ped.material_override = shared_ped_mat
	ped.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ped.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ped.visibility_range_end = 95.0
	_hangar_root.add_child(ped)

	var ring := MeshInstance3D.new()
	ring.mesh = shared_ring_mesh
	ring.position = cp + Vector3(0.0, 0.08, 0.0)
	ring.material_override = _console_ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ring.visibility_range_end = 95.0
	_hangar_root.add_child(ring)

	var lbl := Label3D.new()
	lbl.text = ">> CỬA HÔNG DEKABASE (KHO 5 XE B1 / CRAWLER) <<\n[E / 5] MỞ CỬA & PHÓNG 5 XE  ·  [C] HỢP THỂ 45M"
	lbl.position = cp + Vector3(0.0, 2.55, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font = GlbLoaderUtil.get_font(true)
	lbl.font_size = 32
	lbl.pixel_size = 0.0054
	lbl.modulate = Color(0.32, 0.94, 1.0)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.02, 0.05, 0.10)
	lbl.visible = false
	_hangar_root.add_child(lbl)
	_console_labels.append(lbl)
	_console_positions.append(cp)

	# Subtle High-Contrast Theatrical Steam & Asphalt Dust Wisps (`SH_DUST_CLOUD` — crisp cinema contrast, ZERO milky veil!)
	_steam_puffs.clear()
	var sm_puff := SphereMesh.new(); sm_puff.radius = 1.45; sm_puff.height = 1.15; sm_puff.radial_segments = 18; sm_puff.rings = 10
	var nlut := GlbLoaderUtil.get_noise_lut_rg8()
	for si in range(8):
		var sp := MeshInstance3D.new()
		sp.mesh = sm_puff
		var md := ShaderMaterial.new()
		md.shader = SH_CINEMA_DUST
		md.set_shader_parameter("noise_lut", nlut)
		if si < 2:
			md.set_shader_parameter("top_color", Color(0.90, 0.95, 1.00, 0.14))
			md.set_shader_parameter("shadow_color", Color(0.46, 0.58, 0.72, 0.10))
			md.set_shader_parameter("soft_depth_m", 1.8)
			md.set_shader_parameter("noise_scale", 0.42)
			md.set_shader_parameter("billow_speed", 1.65)
		else:
			md.set_shader_parameter("top_color", Color(0.84, 0.90, 0.96, 0.11))
			md.set_shader_parameter("shadow_color", Color(0.38, 0.46, 0.56, 0.08))
			md.set_shader_parameter("soft_depth_m", 2.2)
			md.set_shader_parameter("noise_scale", 0.30)
			md.set_shader_parameter("billow_speed", 1.15)
		md.set_shader_parameter("ember_strength", 0.0)
		md.set_shader_parameter("fade_alpha", 1.0)
		md.set_shader_parameter("seed_offset", float(si) * 1.9)
		sp.material_override = md
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sp.visible = false
		_hangar_root.add_child(sp)
		_steam_puffs.append(sp)

	# Pre-allocated 12-slot crisp Toei pyrotechnic golden-orange ramp-lip micro-sparks (`SH_SPARK`, zero chunky white sticks!)
	_cinema_spark_pool.clear()
	var m_spk := BoxMesh.new(); m_spk.size = Vector3(0.045, 0.045, 0.58)
	var mat_spk := ShaderMaterial.new(); mat_spk.shader = SH_CINEMA_SPARK
	mat_spk.set_shader_parameter("core_color", Color(1.0, 0.84, 0.34, 1.0))
	mat_spk.set_shader_parameter("tail_color", Color(1.0, 0.28, 0.02, 1.0))
	mat_spk.set_shader_parameter("hdr_energy", 7.8)
	mat_spk.set_shader_parameter("fade_alpha", 1.0)
	for _ki in range(12):
		var smi := MeshInstance3D.new()
		smi.mesh = m_spk; smi.material_override = mat_spk
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		smi.visible = false
		_hangar_root.add_child(smi)
		_cinema_spark_pool.append({"node": smi, "vel": Vector3.ZERO, "t": 0.0, "dur": 0.35, "active": false})

	var sh_soft := Shader.new()
	sh_soft.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec3 core_col : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 edge_col : source_color = vec3(1.0, 0.72, 0.30);
uniform float energy = 1.6;
uniform float alpha_mul = 0.24;
uniform float power = 2.4;
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float f = pow(ndv, power);
	vec3 col = mix(edge_col, core_col, pow(ndv, power * 1.4));
	ALBEDO = col * energy;
	ALPHA = clamp(f * alpha_mul, 0.0, 1.0);
}
"""

	# Pooled PatGyror Soft Fresnel Cyan VTOL Repulsor Glow (`crwl_031` — feathered edges, compact under-belly bloom, ZERO cyan pancake!)
	_vtol_flare_disc = MeshInstance3D.new()
	var vd_m := SphereMesh.new(); vd_m.radius = 2.05; vd_m.height = 1.35; vd_m.radial_segments = 22; vd_m.rings = 12
	_vtol_flare_disc.mesh = vd_m
	var mat_vf := ShaderMaterial.new()
	mat_vf.shader = sh_soft
	mat_vf.set_shader_parameter("core_col", Vector3(0.95, 1.0, 1.0))
	mat_vf.set_shader_parameter("edge_col", Vector3(0.10, 0.84, 1.0))
	mat_vf.set_shader_parameter("energy", 6.4)
	mat_vf.set_shader_parameter("alpha_mul", 0.88)
	mat_vf.set_shader_parameter("power", 2.6)
	_vtol_flare_disc.material_override = mat_vf
	_vtol_flare_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vtol_flare_disc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_vtol_flare_disc.visible = false
	_hangar_root.add_child(_vtol_flare_disc)

	# 8x2 Film-Authentic Sequential-Chase Warm-Amber Runway Threshold Sill Lamps (`lfel_side_05..06.jpg`) along HQ's opened cavern sill (0 idle draws!)
	_hq_amber_sill_root = Node3D.new()
	_hq_amber_sill_root.name = "HQ_Cavern_AmberSillLamps"
	_hq_amber_sill_root.visible = false
	_hangar_root.add_child(_hq_amber_sill_root)
	_hq_amber_stud_mats.clear()
	var amb_mesh := BoxMesh.new(); amb_mesh.size = Vector3(0.76, 0.54, 0.64)
	for ai in range(8):
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = Color(1.0, 0.72, 0.16)
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.56, 0.06)
		sm.emission_energy_multiplier = 7.6
		_hq_amber_stud_mats.append(sm)
	for sx_a in [-1.0, 1.0]:
		for ai in range(8):
			var al := MeshInstance3D.new()
			al.mesh = amb_mesh
			al.material_override = _hq_amber_stud_mats[ai]
			al.position = Vector3(sx_a * 17.56, 0.52, -12.5 + float(ai) * 1.32)
			al.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			al.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			_hq_amber_sill_root.add_child(al)
		var sill_lt := OmniLight3D.new()
		sill_lt.position = Vector3(sx_a * 18.6, 1.8, -7.8)
		sill_lt.light_color = Color(1.0, 0.54, 0.08)
		sill_lt.light_energy = 3.2
		sill_lt.omni_range = 18.0
		sill_lt.shadow_enabled = false
		_hq_amber_sill_root.add_child(sill_lt)

	_vtol_flare_light = OmniLight3D.new()
	_vtol_flare_light.light_color = Color(0.24, 0.92, 1.0)
	_vtol_flare_light.light_energy = 0.0
	_vtol_flare_light.omni_range = 42.0
	_vtol_flare_light.shadow_enabled = false
	_vtol_flare_light.visible = false
	_hangar_root.add_child(_vtol_flare_light)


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
	_veh_wheel_struts.clear()
	_veh_steer_lx.clear()
	_veh_wheel_is_rear.clear()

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
		var p_list: Array[Node3D] = []
		var g_list: Array[Node3D] = []
		var ab_list: Array[Node3D] = []
		_collect_vehicle_parts(orient, w_list, s_list, r_list, p_list, g_list, ab_list)
		_veh_rotors.append_array(r_list)
		if i == 1:
			_patgyror_gears.clear()
			_patgyror_gear_rest_y.clear()
			_patgyror_afterburners.clear()
			for pn in p_list:
				if pn.name == "RotorPod_L":
					_patgyror_pod_l = pn
				elif pn.name == "RotorPod_R":
					_patgyror_pod_r = pn
			for gn in g_list:
				_patgyror_gears.append(gn)
				_patgyror_gear_rest_y.append(gn.position.y)
			for abn in ab_list:
				abn.visible = false
				_patgyror_afterburners.append(abn)

		# Collect moving part names (wheels/steers/rotors/folding rotor pods/retractable gear/afterburners) so static chassis merges cleanly + 1-draw shadow proxy!
		var moving_names: Array[String] = []
		for mn in w_list:
			moving_names.append(mn.name)
		for mn in s_list:
			moving_names.append(mn.name)
		for mn in r_list:
			moving_names.append(mn.name)
		for mn in p_list:
			moving_names.append(mn.name)
		for mn in g_list:
			moving_names.append(mn.name)
		for mn in ab_list:
			moving_names.append(mn.name)
		GlbLoaderUtil.merge_static_meshes_by_material(orient, PackedStringArray(moving_names))
		var sproxy := GlbLoaderUtil.build_merged_shadow_proxy(orient, moving_names)
		if sproxy != null:
			_veh_shadow_proxies.append(sproxy)
			# Zero-Loss Shadow Budget: 5 crisp 1-draw chassis shadow proxies + 2 PatGyror RotorPods cast shadows (7 total vs 39!);
			# disable redundant CSM shadow draws on the 28 small rotating tires, thin rotor blades, micro gimmicks & emissive afterburners (-128 shadow draws/frame!)
			for mn_list in [w_list, s_list, r_list, g_list, ab_list]:
				for mn in mn_list:
					for mmi in GlbLoaderUtil.find_all_meshes(mn):
						mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mv_seen := {}
			for mn in p_list:
				for mmi in GlbLoaderUtil.find_all_meshes(mn):
					var iid := mmi.get_instance_id()
					if not mv_seen.has(iid):
						mv_seen[iid] = true
						_veh_moving_meshes.append(mmi)
		else:
			for mn_list in [w_list, s_list, r_list, g_list, ab_list]:
				for mn in mn_list:
					for mmi in GlbLoaderUtil.find_all_meshes(mn):
						mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for mmi in GlbLoaderUtil.find_all_meshes(orient):
				_veh_moving_meshes.append(mmi)

		_vehicles.append(holder)
		_veh_wheels.append(w_list)
		_veh_steers.append(s_list)
		_veh_prev_pos.append(Vector3.ZERO)
		_veh_start_pos.append(Vector3.ZERO)
		_veh_start_yaw.append(0.0)

		# Cache per-wheel vertical suspension struts, Ackermann steering X coordinates & rear axle contact anchors!
		var steer_lx_i: Array[float] = []
		for sn in s_list:
			steer_lx_i.append(_get_pos_in_holder(sn, holder).x)
		_veh_steer_lx.append(steer_lx_i)

		var w_is_rear_i: Array[bool] = []
		var struts_i: Array[Dictionary] = []
		var strut_seen := {}
		var rear_max_z := -999.0
		var rear_hx_sum := 0.0
		var rear_hx_cnt := 0
		for wn in w_list:
			var wp_h := _get_pos_in_holder(wn, holder)
			w_is_rear_i.append(wp_h.z > 0.25)
			if wp_h.z > rear_max_z - 0.65:
				if wp_h.z > rear_max_z + 0.65:
					rear_max_z = wp_h.z
					rear_hx_sum = absf(wp_h.x)
					rear_hx_cnt = 1
				else:
					rear_max_z = maxf(rear_max_z, wp_h.z)
					rear_hx_sum += absf(wp_h.x)
					rear_hx_cnt += 1
			var par := wn.get_parent()
			var target_strut: Node3D = (par as Node3D) if (par is Node3D and par.name.begins_with("Steer_")) else wn
			var sid := target_strut.get_instance_id()
			if not strut_seen.has(sid):
				strut_seen[sid] = true
				var sp_h := _get_pos_in_holder(target_strut, holder)
				var y_sc := _get_parent_y_scale_in_holder(target_strut, holder)
				struts_i.append({
					"node": target_strut,
					"wheel_node": wn,
					"rest_y": target_strut.position.y,
					"rest_scale": wn.scale,
					"lx": sp_h.x,
					"lz": sp_h.z,
					"y_scale": y_sc,
					"comp": 0.0,
					"vel": 0.0,
					"road_y": 0.0,
				})
		_veh_wheel_is_rear.append(w_is_rear_i)
		_veh_wheel_struts.append(struts_i)
		if rear_hx_cnt > 0 and rear_max_z > 0.5:
			_veh_rear_contact[i] = Vector2(clampf(rear_hx_sum / float(rear_hx_cnt), 1.6, 4.0), clampf(rear_max_z, 2.2, 7.6))

		# 2-Tier Accurate B1 Walkable Room Physics Collider per docked vehicle:
		# Lower hull tier (Y in [0..2.38m]) matches real wheel/chassis width -> >=1.59m clear walkable aisles beside ALL 5 vehicles & trusses!
		# Upper wing/superstructure tier (Y >= 2.42m) preserves full wide PatStriker/PatGyror wing silhouette against jump-clipping!
		const B1_LOWER_SIZES := [
			Vector3(6.10, 2.38, 11.74), # #01 PatStriker lower chassis
			Vector3(6.40, 2.38, 11.80), # #02 PatGyror lower fuselage + low wing clearance (1.54m clean aisle!)
			Vector3(6.20, 2.38, 15.55), # #03 PatRailer lower tractor-trailer hull
			Vector3(6.30, 2.38, 13.16), # #04 PatArmor lower wheel base
			Vector3(6.00, 2.38, 12.96), # #05 PatSignaler lower chassis
		]
		const B1_UPPER_SIZES := [
			Vector3(8.10, 2.04, 8.20),  # #01 PatStriker upper rear wings/fins
			Vector3(8.20, 3.24, 11.40), # #02 PatGyror upper twin ducted rotor pods
			Vector3(6.82, 4.10, 15.40), # #03 PatRailer upper armored container
			Vector3(7.56, 4.12, 13.00), # #04 PatArmor upper armored shoulders
			Vector3(6.56, 4.14, 12.80), # #05 PatSignaler upper turret
		]
		var b1_sb := StaticBody3D.new()
		b1_sb.name = "VehB1Col_%d" % i
		b1_sb.collision_layer = 0
		b1_sb.collision_mask = 0
		var b1_cs_lo := CollisionShape3D.new()
		b1_cs_lo.name = "HullLower"
		var b1_bx_lo := BoxShape3D.new()
		var lo_sz: Vector3 = B1_LOWER_SIZES[i]
		b1_bx_lo.size = lo_sz
		b1_cs_lo.shape = b1_bx_lo
		b1_cs_lo.position = Vector3(0.0, lo_sz.y * 0.5, 0.0)
		b1_sb.add_child(b1_cs_lo)
		var b1_cs_hi := CollisionShape3D.new()
		b1_cs_hi.name = "HullUpper"
		var b1_bx_hi := BoxShape3D.new()
		var hi_sz: Vector3 = B1_UPPER_SIZES[i]
		b1_bx_hi.size = hi_sz
		b1_cs_hi.shape = b1_bx_hi
		b1_cs_hi.position = Vector3(0.0, lo_sz.y + 0.04 + hi_sz.y * 0.5, 0.0)
		b1_sb.add_child(b1_cs_hi)
		holder.add_child(b1_sb)
		_veh_b1_cols.append(b1_sb)

	glb_v.queue_free()
	var tot_w := 0
	for wl in _veh_wheels:
		tot_w += (wl as Array).size()
		# Crisp visibility range for small rotating wheels beyond 380m (begin=0, end=380 -> fixes inverted cull bounds!)
		for wn in (wl as Array):
			GlbLoaderUtil.apply_visibility_range(wn as Node, 0.0, 380.0)
	_build_tire_smoke_pool()
	_build_tire_skidmark_multimesh()
	_build_vehicle_jolt_hull_shapes()
	GlbLoaderUtil.disable_gi_recursive(self)
	_build_5_vehicle_police_lights()
	print("DEKAMACHINE_5BAY_HANGAR_OK: bays=5 vehicles=%d wheels=%d rotors=%d struts=%d ruby_domes=%d" % [_vehicles.size(), tot_w, _veh_rotors.size(), _count_total_wheel_struts(), _last_ruby_mats_collected])


func _build_5_vehicle_police_lights() -> void:
	## 100% 2004 *Tokusou Sentai Dekaranger* Film-Accurate Separated 5-Vehicle Lighting System:
	##   - ALL 5 Patolamps strictly Japanese PURE TRANSLUCENT RUBY RED (`#D81018`, ZERO fake US red/blue strobes!)
	##   - Millimeter-synced (`0.00m` offset) to live Pass 2/3/5 CAD meshes (Blender (bx,by,bz) -> Godot (-bx,bz,+by))
	##   - Optimized draw budget (-13 fake nodes, merged crossed flares, single double-sided traffic trio, 2-Tier Day/Night!)
	if _vehicles.size() < 5:
		return
	_squad_police_rig = SpdPoliceLightKit.PoliceLightRig.new()

	# --- #01 DM01_PatStriker (Red 6-Wheel Lead Supercar — Downloaded Hard-Surface 3D + 2K Bake, 8.14W x 11.74L x 4.43H m!) ---
	var v1 := _vehicles[0]
	_v1_orient_node = v1.get_node_or_null("Orient180") as Node3D
	var fx1 := Node3D.new(); fx1.name = "PatStriker_PoliceFX"; v1.add_child(fx1)
	_v1_fx_node = fx1
	# Glowing Crimson-Gold S.P.D. Proximity Boarding Ring around #01 PatStriker (visible when parked on street/plaza!)
	_v1_board_ring_mat = StandardMaterial3D.new()
	_v1_board_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_v1_board_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_v1_board_ring_mat.albedo_color = Color(1.0, 0.24, 0.20, 0.62)
	_v1_board_ring_mat.emission_enabled = true
	_v1_board_ring_mat.emission = Color(1.0, 0.36, 0.22)
	_v1_board_ring_mat.emission_energy_multiplier = 2.0
	var br_tor := TorusMesh.new()
	br_tor.inner_radius = 6.2
	br_tor.outer_radius = 6.65
	br_tor.rings = 36
	br_tor.ring_segments = 10
	_v1_board_ring = MeshInstance3D.new()
	_v1_board_ring.name = "PatStriker01_BoardRing"
	_v1_board_ring.mesh = br_tor
	_v1_board_ring.material_override = _v1_board_ring_mat
	_v1_board_ring.position = Vector3(0.0, 0.09, 0.0)
	_v1_board_ring.scale = Vector3(0.82, 1.0, 1.34)
	_v1_board_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_v1_board_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_v1_board_ring.visible = false
	v1.add_child(_v1_board_ring)
	_v1_board_lbl = Label3D.new()
	_v1_board_lbl.name = "PatStriker01_BoardLabel"
	_v1_board_lbl.text = ">> XE #01 PATSTRIKER · S.P.D. <<\n[E] LÊN XE & NGỒI BUỒNG LÁI THỰC"
	_v1_board_lbl.position = Vector3(0.0, 6.25, 0.0)
	_v1_board_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_v1_board_lbl.no_depth_test = true
	_v1_board_lbl.font = GlbLoaderUtil.get_font(true)
	_v1_board_lbl.font_size = 44
	_v1_board_lbl.pixel_size = 0.0056
	_v1_board_lbl.modulate = Color(1.0, 0.88, 0.36)
	_v1_board_lbl.outline_size = 14
	_v1_board_lbl.outline_modulate = Color(0.18, 0.02, 0.02)
	_v1_board_lbl.visible = false
	v1.add_child(_v1_board_lbl)
	# Twin Massive Low-Slung Crimson Prismatic Roof Patolamps (exact leveled coords: `(±1.52, 4.12, +2.05)` — PURE RUBY RED!)
	_squad_police_rig.add_rotating_beacon(fx1, Vector3( 1.52, 4.12,  2.05), SpdPoliceLightKit.COL_POLICE_RED,  0.0, 22.0, 3.8,  6.8, 0.0, false, 750.0, -6.0, 0.30, 2.55, true)
	_squad_police_rig.add_rotating_beacon(fx1, Vector3(-1.52, 4.12,  2.05), SpdPoliceLightKit.COL_POLICE_RED,  0.0, 22.0, 3.8, -6.8, 1.5, false, 750.0, -6.0, 0.30, 2.55, true)
	# Twin Top-Fender Swept Triangular Xenon Headlights (`(±2.32, 2.32, -4.05)`, AFS cornering steer!)
	_squad_police_rig.add_searchlight_cone(fx1, Vector3(-2.32, 2.32, -4.05), Vector3(-2.8, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 34.0, 3.0, 0.18, 0.88, 0.0, 1.0, 0.0, 750.0, 0, true)
	_squad_police_rig.add_searchlight_cone(fx1, Vector3( 2.32, 2.32, -4.05), Vector3(-2.8, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 34.0, 3.0, 0.18, 0.88, 0.0, 1.0, 0.0, 750.0, 0, true)
	# Physics-Coupled Rear Crimson Brake Taillights + Crimson Brake Asphalt Pool + White Xenon Reverse Lamps + Twin Stern Cyan Boost Nozzles!
	_squad_police_rig.add_brake_lamp(fx1, Vector3(-1.82, 2.42, 5.86), Vector2(1.85, 0.72), 0, 1.25, 6.4)
	_squad_police_rig.add_brake_lamp(fx1, Vector3( 1.82, 2.42, 5.86), Vector2(1.85, 0.72), 0, 1.25, 6.4)
	_squad_police_rig.add_brake_pool(fx1, Vector3(0.0, 0.15, 7.6), 7.8, 0, 0.52)
	_squad_police_rig.add_reverse_lamp(fx1, Vector3(-1.28, 2.18, 5.88), Vector2(1.05, 0.48), 0, 4.0)
	_squad_police_rig.add_reverse_lamp(fx1, Vector3( 1.28, 2.18, 5.88), Vector2(1.05, 0.48), 0, 4.0)
	_squad_police_rig.add_strobe_glint(fx1, Vector3(-1.00, 1.70,  5.88), SpdPoliceLightKit.COL_SPD_CYAN,    Vector2(1.45, 0.95), 3.1, 4.8, 0.0, 2, 540.0)
	_squad_police_rig.add_strobe_glint(fx1, Vector3( 1.00, 1.70,  5.88), SpdPoliceLightKit.COL_SPD_CYAN,    Vector2(1.45, 0.95), 3.1, 4.8, 1.2, 2, 540.0)
	# Pure Crimson Japanese Patolamp Ground Pool & Budgeted Real Dynamic OmniLight + AFS Forward Xenon Headlight SpotLight!
	_squad_police_rig.add_ground_pool(fx1, Vector3(0.0, 0.14, 0.4), SpdPoliceLightKit.COL_POLICE_RED, 11.2, 0.36, 7.2, 0.0, Color(0, 0, 0, 0), 550.0)
	_squad_police_rig.add_dynamic_omni(fx1, Vector3(0.0, 5.15, 2.05), SpdPoliceLightKit.COL_POLICE_RED, 5.2, 42.0, 7.2, 0.0, Color(0, 0, 0, 0), 0)
	_squad_police_rig.add_dynamic_spot(fx1, Vector3(0.0, 2.32, -4.45), Vector3(-9.0, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 8.8, 68.0, 40.0, 0)

	# --- #02 DM02_PatGyror (Blue Twin-VTOL Police Gyro — `TSD-PatGyrer.png` / `dekarangerrobo_deka-ar-patgyrer1.jpg`) ---
	var v2 := _vehicles[1]
	var fx2 := Node3D.new(); fx2.name = "PatGyror_PoliceFX"; v2.add_child(fx2)
	_patgyror_police_fx = fx2
	# Jewel-Cut Translucent Deep-Ruby Dorsal Patolamp Spine (exact Pass 7 CAD: `(0.0, 5.38, +1.55)` & `(0.0, 5.75, +3.55)` — PURE RUBY RED!)
	_squad_police_rig.add_rotating_beacon(fx2, Vector3( 0.00, 5.38,  1.55), SpdPoliceLightKit.COL_POLICE_RED,  0.0, 22.0, 3.8,  6.8, 0.3, false, 750.0, -7.0, 0.30, 2.3, true)
	_squad_police_rig.add_rotating_beacon(fx2, Vector3( 0.00, 5.75,  3.55), SpdPoliceLightKit.COL_POLICE_RED,  0.0, 22.0, 3.8, -6.8, 1.8, false, 750.0, -7.0, 0.30, 2.3, true)
	# Single Central Cylindrical Nose-Gear Xenon Searchlight (`(0.0, 0.94, -5.50)`) + Real Aerial Searchlight SpotLight + Dorsal Ruby Omni!
	_squad_police_rig.add_searchlight_cone(fx2, Vector3( 0.00, 0.94, -5.50), Vector3(-3.5, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 38.0, 3.2, 0.19, 1.85, 0.0, 1.0, 0.0, 750.0, 1, false)
	_squad_police_rig.add_dynamic_omni(fx2, Vector3(0.0, 6.20, 2.40), SpdPoliceLightKit.COL_POLICE_RED, 5.0, 40.0, 7.0, 0.3, Color(0, 0, 0, 0), 1)
	_squad_police_rig.add_dynamic_spot(fx2, Vector3(0.0, 1.05, -5.65), Vector3(-16.0, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 9.5, 84.0, 34.0, 1)
	# Underside 6-Port Warm Pale-Gold VTOL Hover Cavity Glow (exact Pass 7 tighter rotor hub: `(±2.06, 2.06, +1.05)`!)
	_squad_police_rig.add_strobe_glint(fx2, Vector3(-2.06, 2.06,  1.05), SpdPoliceLightKit.COL_FLOOD_GOLD,  Vector2(2.10, 0.95), 2.4, 4.4, 0.0, 2, 560.0)
	_squad_police_rig.add_strobe_glint(fx2, Vector3( 2.06, 2.06,  1.05), SpdPoliceLightKit.COL_FLOOD_GOLD,  Vector2(2.10, 0.95), 2.4, 4.4, 1.4, 2, 560.0)
	# Rear Ruby Tailbar (`(0.0, 3.44, +5.40)`) + Twin Stern Jet Exhaust Ports (`(±0.58, 2.74, +5.54)`)
	_squad_police_rig.add_brake_lamp(fx2, Vector3(0.00, 3.44, 5.40), Vector2(1.65, 0.62), 1, 1.35, 5.8)
	_squad_police_rig.add_strobe_glint(fx2, Vector3(-0.58, 2.74,  5.54), SpdPoliceLightKit.COL_SPD_CYAN,    Vector2(1.35, 0.95), 3.0, 5.8, 0.0, 2, 540.0)
	_squad_police_rig.add_strobe_glint(fx2, Vector3( 0.58, 2.74,  5.54), SpdPoliceLightKit.COL_SPD_CYAN,    Vector2(1.35, 0.95), 3.0, 5.8, 1.1, 2, 540.0)
	# Note: NO ground_pool disc on airborne VTOL #02 PatGyror (prevents floating disc while soaring at Y=22..41m!)

	# --- #03 DM03_PatRailer (Green 10-Wheeled Heavy Semi — Uploaded Hard-Surface 3D + 2K Bake, 6.81W x 15.52L x 6.54H m!) ---
	var v3 := _vehicles[2]
	var fx3 := Node3D.new(); fx3.name = "PatRailer_PoliceFX"; v3.add_child(fx3)
	# T-Shaped Rear-Roof Ruby Patolamp Block (exact calibrated coords: `(±1.05, 6.25, +6.60)` + forward ruby spine `(0.0, 6.10, +4.45)`!)
	_squad_police_rig.add_rotating_beacon(fx3, Vector3(-1.05, 6.25,  6.60), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 22.0, 3.8,  6.2, 0.0, false, 750.0, -6.0, 0.30, 2.3, true)
	_squad_police_rig.add_rotating_beacon(fx3, Vector3( 1.05, 6.25,  6.60), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 22.0, 3.8, -6.2, 1.5, false, 750.0, -6.0, 0.30, 2.3, true)
	_squad_police_rig.add_strobe_glint(fx3, Vector3(0.0, 6.10,  4.45), SpdPoliceLightKit.COL_POLICE_RED, Vector2(2.4, 1.0), 3.4, 6.2, 0.7, 1, 660.0)
	# 6 Protruding Under-Bumper Chrome Projector Headlights (`2×3` banks — exact calibrated coords: `(±0.92, 0.96, -7.56)`, AFS cornering!)
	_squad_police_rig.add_searchlight_cone(fx3, Vector3(-0.92, 0.96, -7.56), Vector3(-2.0, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 34.0, 2.8, 0.17, 1.45, 0.0, 1.0, 0.0, 700.0, 2, true)
	_squad_police_rig.add_searchlight_cone(fx3, Vector3( 0.92, 0.96, -7.56), Vector3(-2.0, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 34.0, 2.8, 0.17, 1.45, 0.0, 1.0, 0.0, 700.0, 2, true)
	# Physics-Coupled Heavy Trailer Crimson Brake Lamps + Brake Pool + White Reverse Lamps + Budgeted Real Lights!
	_squad_police_rig.add_brake_lamp(fx3, Vector3(-1.42, 2.04, 7.76), Vector2(1.95, 0.85), 2, 1.30, 6.6)
	_squad_police_rig.add_brake_lamp(fx3, Vector3( 1.42, 2.04, 7.76), Vector2(1.95, 0.85), 2, 1.30, 6.6)
	_squad_police_rig.add_brake_pool(fx3, Vector3(0.0, 0.15, 9.5), 8.6, 2, 0.54)
	_squad_police_rig.add_reverse_lamp(fx3, Vector3(-0.78, 1.85, 7.78), Vector2(1.10, 0.52), 2, 4.2)
	_squad_police_rig.add_reverse_lamp(fx3, Vector3( 0.78, 1.85, 7.78), Vector2(1.10, 0.52), 2, 4.2)
	_squad_police_rig.add_ground_pool(fx3, Vector3(0.0, 0.14, 2.4), SpdPoliceLightKit.COL_POLICE_RED, 11.2, 0.34, 6.8, 0.5, Color(0, 0, 0, 0), 550.0)
	_squad_police_rig.add_dynamic_omni(fx3, Vector3(0.0, 6.85, 6.40), SpdPoliceLightKit.COL_POLICE_RED, 5.2, 42.0, 6.5, 0.5, Color(0, 0, 0, 0), 2)
	_squad_police_rig.add_dynamic_spot(fx3, Vector3(0.0, 1.35, -7.65), Vector3(-7.5, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 8.6, 66.0, 42.0, 2)

	# --- #04 DM04_PatArmor (Canonical User Sculpt + 2K Bake — 7.57W x 13.17L x 6.56H m / HERO 6-LOUVER FLOODLIGHT UNIT!) ---
	var v4 := _vehicles[3]
	var fx4 := Node3D.new(); fx4.name = "PatArmor_PoliceFX"; v4.add_child(fx4)
	# HERO TWIN 6-LOUVER PARABOLIC GOLDEN FLOODLIGHT DRUMS (exact canonical coords: `(±1.88, 4.78, +2.55)`!) sweeping 48m warm tungsten beams!
	_squad_police_rig.add_searchlight_cone(fx4, Vector3(-1.88, 4.78,  2.55), Vector3(-4.5, -5.0, 0.0), SpdPoliceLightKit.COL_FLOOD_GOLD, 50.0, 5.0, 0.24, 2.55, 14.0, 1.15, 0.0, 850.0, 3, false)
	_squad_police_rig.add_searchlight_cone(fx4, Vector3( 1.88, 4.78,  2.55), Vector3(-4.5,  5.0, 0.0), SpdPoliceLightKit.COL_FLOOD_GOLD, 50.0, 5.0, 0.24, 2.55, 14.0, 1.15, 2.4, 850.0, 3, false)
	_squad_police_rig.add_dynamic_spot(fx4, Vector3(0.0, 4.78, 2.45), Vector3(-10.5, 0.0, 0.0), SpdPoliceLightKit.COL_FLOOD_GOLD, 8.8, 78.0, 28.0, 3)
	# 4 Round Chrome Headlamps inside Carved C-Jaw Pockets (`2×2` warm halogen — exact canonical coords: `(±2.26, 1.56, -5.15)`, AFS cornering!)
	_squad_police_rig.add_searchlight_cone(fx4, Vector3(-2.26, 1.56, -5.15), Vector3(-2.5, 0.0, 0.0), SpdPoliceLightKit.COL_FLOOD_GOLD, 28.0, 2.6, 0.16, 1.55, 0.0, 1.0, 0.0, 700.0, 3, true)
	_squad_police_rig.add_searchlight_cone(fx4, Vector3( 2.26, 1.56, -5.15), Vector3(-2.5, 0.0, 0.0), SpdPoliceLightKit.COL_FLOOD_GOLD, 28.0, 2.6, 0.16, 1.55, 0.0, 1.0, 0.0, 700.0, 3, true)
	# Twin Tall Chunky Translucent Crystal Ruby Cab-Roof Pyramid Beacons (exact canonical coords: `(±0.77, 5.55, -1.08)` — PURE RUBY RED!)
	_squad_police_rig.add_rotating_beacon(fx4, Vector3(-0.77, 5.55, -1.08), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 22.0, 3.8,  6.8, 0.0, false, 750.0, -5.0, 0.30, 2.2, true)
	_squad_police_rig.add_rotating_beacon(fx4, Vector3( 0.77, 5.55, -1.08), SpdPoliceLightKit.COL_POLICE_RED, 0.0, 22.0, 3.8, -6.8, 1.6, false, 750.0, -5.0, 0.30, 2.2, true)
	_squad_police_rig.add_dynamic_omni(fx4, Vector3(0.0, 6.25, -1.08), SpdPoliceLightKit.COL_POLICE_RED, 5.0, 40.0, 6.8, 0.4, Color(0, 0, 0, 0), 3)
	# Physics-Coupled Recessed Rear Crimson Brake Taillights + Brake Pool + White Reverse Lamps + Warm Golden Asphalt Pool!
	_squad_police_rig.add_brake_lamp(fx4, Vector3(-2.08, 2.46, 6.52), Vector2(1.90, 0.88), 3, 1.25, 6.4)
	_squad_police_rig.add_brake_lamp(fx4, Vector3( 2.08, 2.46, 6.52), Vector2(1.90, 0.88), 3, 1.25, 6.4)
	_squad_police_rig.add_brake_pool(fx4, Vector3(0.0, 0.15, 8.2), 8.2, 3, 0.50)
	_squad_police_rig.add_reverse_lamp(fx4, Vector3(-1.15, 2.18, 6.55), Vector2(1.05, 0.50), 3, 4.0)
	_squad_police_rig.add_reverse_lamp(fx4, Vector3( 1.15, 2.18, 6.55), Vector2(1.05, 0.50), 3, 4.0)
	_squad_police_rig.add_ground_pool(fx4, Vector3(0.0, 0.14, -4.5), SpdPoliceLightKit.COL_FLOOD_GOLD, 12.2, 0.36, 3.0, 0.0, Color(0, 0, 0, 0), 600.0)

	# --- #05 DM05_PatSignaler (Canonical User Sculpt + 2K Bake — 6.57W x 12.96L x 6.58H m / TRAFFIC SIGNAL UNIT!) ---
	var v5 := _vehicles[4]
	var fx5 := Node3D.new(); fx5.name = "PatSignaler_PoliceFX"; v5.add_child(fx5)
	# Overhanging Jewel-Crimson Stadium Roof Dome (exact canonical coords: `(±0.88, 5.12, -1.90)` — PURE RUBY RED!)
	_squad_police_rig.add_rotating_beacon(fx5, Vector3( 0.88, 5.12, -1.90), SpdPoliceLightKit.COL_POLICE_RED,  0.0, 22.0, 3.8,  6.6, 0.0, false, 750.0, -6.0, 0.30, 2.25, true)
	_squad_police_rig.add_rotating_beacon(fx5, Vector3(-0.88, 5.12, -1.90), SpdPoliceLightKit.COL_POLICE_RED,  0.0, 22.0, 3.8, -6.6, 1.5, false, 750.0, -6.0, 0.30, 2.25, true)
	# ICONIC COMPACT CENTERED 3-LAMP TRAFFIC-SIGNAL C-ARCH CROSSBAR (physics-coupled Green/Yellow/STOP Red!)
	_squad_police_rig.add_traffic_signal_trio(fx5, Vector3(0.0, 6.35, 5.99), 0.22, 0.48, 0.0, true, 700.0)
	# 4 Sleek Recessed Crescent Cheek Xenon Headlamps (exact canonical coords: `(±1.14, 2.58, -5.85)`, AFS cornering!)
	_squad_police_rig.add_searchlight_cone(fx5, Vector3(-1.14, 2.58, -5.85), Vector3(-2.5, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 30.0, 2.6, 0.15, 1.45, 0.0, 1.0, 0.0, 700.0, 4, true)
	_squad_police_rig.add_searchlight_cone(fx5, Vector3( 1.14, 2.58, -5.85), Vector3(-2.5, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 30.0, 2.6, 0.15, 1.45, 0.0, 1.0, 0.0, 700.0, 4, true)
	# Physics-Coupled Flush Rear Crimson Brake Taillights + Brake Pool + White Reverse Lamps!
	_squad_police_rig.add_brake_lamp(fx5, Vector3(-1.38, 2.61, 4.52), Vector2(1.60, 0.70), 4, 1.25, 6.4)
	_squad_police_rig.add_brake_lamp(fx5, Vector3( 1.38, 2.61, 4.52), Vector2(1.60, 0.70), 4, 1.25, 6.4)
	_squad_police_rig.add_brake_pool(fx5, Vector3(0.0, 0.15, 6.4), 7.6, 4, 0.50)
	_squad_police_rig.add_reverse_lamp(fx5, Vector3(-0.72, 2.40, 4.55), Vector2(0.95, 0.45), 4, 3.8)
	_squad_police_rig.add_reverse_lamp(fx5, Vector3( 0.72, 2.40, 4.55), Vector2(0.95, 0.45), 4, 3.8)
	# Pure Crimson Japanese Patolamp Ground Pool & Real Dynamic OmniLight + Forward Headlight SpotLight!
	_squad_police_rig.add_ground_pool(fx5, Vector3(0.0, 0.14, -1.0), SpdPoliceLightKit.COL_POLICE_RED, 10.6, 0.34, 7.2, 0.5, Color(0, 0, 0, 0), 550.0)
	_squad_police_rig.add_dynamic_omni(fx5, Vector3(0.0, 5.80, -1.90), SpdPoliceLightKit.COL_POLICE_RED, 5.0, 40.0, 7.2, 0.5, Color(0, 0, 0, 0), 4)
	_squad_police_rig.add_dynamic_spot(fx5, Vector3(0.0, 2.58, -5.95), Vector3(-8.5, 0.0, 0.0), SpdPoliceLightKit.COL_XENON_WHITE, 8.2, 62.0, 38.0, 4)

	# Collect ALL physical fluted blood-ruby patolamp glass dome shaders across all 5 vehicles so their internal Koito parabolic mirrors spin & flash live!
	_squad_police_rig.collect_ruby_dome_materials(_squad_root)
	_last_ruby_mats_collected = _squad_police_rig.ruby_mats.size() + _squad_police_rig.ruby_std_mats.size()
	_squad_police_rig.set_active_light_vehicle(0, true)
	# Keep real dynamic vehicle lights off while parked behind closed hangar doors!
	_squad_police_rig.set_real_lights_enabled(false)


func _clear_owner_recursive(n: Node) -> void:
	n.owner = null
	for c in n.get_children():
		_clear_owner_recursive(c)


func _collect_vehicle_parts(n: Node, wheels: Array[Node3D], steers: Array[Node3D], rotors: Array[Node3D], pods: Array[Node3D], gears: Array[Node3D] = [], afterburners: Array[Node3D] = []) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		_veh_meshes.append(mi)
		if mi.name.contains("Decals") or mi.name.contains("CrystalFX"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is Node3D:
		var nm := n.name
		if nm.begins_with("Wheel_"):
			wheels.append(n as Node3D)
		elif nm.begins_with("Steer_"):
			steers.append(n as Node3D)
		elif nm.begins_with("RotorPod_"):
			pods.append(n as Node3D)
		elif nm.begins_with("Rotor_"):
			rotors.append(n as Node3D)
		elif nm.begins_with("LandingGear_") and not nm.ends_with("_Strut") and not nm.ends_with("_Leg"):
			gears.append(n as Node3D)
		elif nm.begins_with("Afterburner_"):
			afterburners.append(n as Node3D)
	for c in n.get_children():
		_collect_vehicle_parts(c, wheels, steers, rotors, pods, gears, afterburners)


func _set_patgyror_gear_retract(retract_01: float) -> void:
	## Smoothly retracts/deploys #02 Pat Gyror retractable 4-wheel aviation landing gear (`0.0`=extended Z0=0, `1.0`=tucked cleanly inside belly!)
	var r := clampf(retract_01, 0.0, 1.0)
	_patgyror_gear_retract_01 = r
	for gi in _patgyror_gears.size():
		var gn := _patgyror_gears[gi]
		if not is_instance_valid(gn):
			continue
		var rest_y: float = _patgyror_gear_rest_y[gi]
		gn.position.y = rest_y + r * 0.96
		var sy := maxf(0.06, 1.0 - r * 0.94)
		gn.scale = Vector3(1.0 - r * 0.25, sy, 1.0 - r * 0.25)
		gn.visible = (r < 0.94)


func _update_patgyror_afterburners(thrust_01: float, mach_on: bool) -> void:
	var show_ab := (thrust_01 > 0.08 or mach_on) and state != State.DOCKED_IN_HANGAR and state != State.COMBINED_ROBO_45M
	for ab in _patgyror_afterburners:
		if not is_instance_valid(ab):
			continue
		ab.visible = show_ab
		if show_ab:
			var flicker := 0.88 + 0.18 * sin(_time * 42.0)
			var rad_s := (1.05 + (0.48 if mach_on else 0.0)) * flicker
			var len_s := (1.2 + thrust_01 * 3.8 + (3.6 if mach_on else 0.0)) * flicker
			ab.scale = Vector3(rad_s, rad_s, len_s)


func _set_patgyror_rotor_fold(fold_01: float) -> void:
	## Folds DM02_PatGyror twin blue ducted VTOL rotor pods straight vertical (+-90 deg) for Crawler Bay #02 (`crwl_031`, `wc_009`)!
	var f := clampf(fold_01, 0.0, 1.0)
	_patgyror_fold_01 = f
	var tilt_eff := _pg_pod_tilt_x * (1.0 - f)
	if f >= 0.02:
		_pg_pod_tilt_x = tilt_eff
	if _patgyror_pod_l != null:
		_patgyror_pod_l.rotation.z = -deg_to_rad(90.0) * f
		_patgyror_pod_l.rotation.x = tilt_eff
	if _patgyror_pod_r != null:
		_patgyror_pod_r.rotation.z = +deg_to_rad(90.0) * f
		_patgyror_pod_r.rotation.x = tilt_eff


func _set_patgyror_pod_tilt(tilt_rad: float) -> void:
	## Orthogonal X-axis thrust-vectoring pitch tilt for #02 PatGyror twin ducted VTOL pods (forward on Mach dash, rear on air-brake; auto-zeroed when folded/docked!).
	var t := clampf(tilt_rad, deg_to_rad(-16.0), deg_to_rad(20.0)) * (1.0 - _patgyror_fold_01)
	_pg_pod_tilt_x = t
	if _patgyror_pod_l != null and is_instance_valid(_patgyror_pod_l):
		_patgyror_pod_l.rotation.x = t
	if _patgyror_pod_r != null and is_instance_valid(_patgyror_pod_r):
		_patgyror_pod_r.rotation.x = t


func _get_pos_in_holder(n: Node3D, holder: Node3D) -> Vector3:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != holder:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf.origin


func _get_parent_y_scale_in_holder(n: Node3D, holder: Node3D) -> float:
	var sy := 1.0
	var cur: Node = n.get_parent()
	while cur != null and cur != holder:
		if cur is Node3D:
			sy *= (cur as Node3D).scale.y
		cur = cur.get_parent()
	return maxf(0.01, absf(sy))


func _count_total_wheel_struts() -> int:
	var total := 0
	for sl in _veh_wheel_struts:
		total += (sl as Array).size()
	return total


func _build_tire_smoke_pool() -> void:
	## Zero-Alloc 24-Puff Pooled Tire Drift Smoke / Brake Dust / VTOL Ground-Effect Wash (`SH_CINEMA_DUST`, 0 idle draws!)
	_tire_smoke_pool.clear()
	_tire_smoke_active = false
	_tire_smoke_cursor = 0
	if _hangar_root == null:
		return
	var mesh_ts := SphereMesh.new()
	mesh_ts.radius = 0.96
	mesh_ts.height = 1.62
	mesh_ts.radial_segments = 14
	mesh_ts.rings = 7
	var nlut := GlbLoaderUtil.get_noise_lut_rg8()
	for pi in range(24):
		var mi := MeshInstance3D.new()
		mi.name = "TireSmokePuff_%02d" % pi
		mi.mesh = mesh_ts
		var md := ShaderMaterial.new()
		md.shader = SH_CINEMA_DUST
		md.set_shader_parameter("noise_lut", nlut)
		md.set_shader_parameter("top_color", Color(0.96, 0.98, 1.0, 0.56))
		md.set_shader_parameter("shadow_color", Color(0.52, 0.57, 0.66, 0.46))
		md.set_shader_parameter("soft_depth_m", 0.55)
		md.set_shader_parameter("noise_scale", 0.56)
		md.set_shader_parameter("billow_speed", 1.75)
		md.set_shader_parameter("ember_strength", 0.0)
		md.set_shader_parameter("fade_alpha", 0.0)
		md.set_shader_parameter("seed_offset", float(pi) * 1.37)
		mi.material_override = md
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visible = false
		_hangar_root.add_child(mi)
		_tire_smoke_pool.append({
			"node": mi,
			"mat": md,
			"pos": Vector3.ZERO,
			"vel": Vector3.ZERO,
			"t": 0.0,
			"dur": 0.95,
			"sc0": 0.85,
			"sc1": 2.95,
			"alpha": 1.0,
			"active": false,
		})


func _spawn_tire_smoke_puff(world_pos: Vector3, vel: Vector3, is_vtol_dust: bool = false, scale_mul: float = 1.0) -> void:
	if _tire_smoke_pool.is_empty():
		return
	var slot: Dictionary = _tire_smoke_pool[_tire_smoke_cursor]
	_tire_smoke_cursor = (_tire_smoke_cursor + 1) % _tire_smoke_pool.size()
	var mi := slot["node"] as MeshInstance3D
	var md := slot["mat"] as ShaderMaterial
	if mi == null or md == null or not is_instance_valid(mi):
		return
	if is_vtol_dust:
		md.set_shader_parameter("top_color", Color(0.94, 0.91, 0.84, 0.52))
		md.set_shader_parameter("shadow_color", Color(0.46, 0.44, 0.41, 0.42))
		md.set_shader_parameter("soft_depth_m", 0.52)
		slot["dur"] = 0.78
		slot["sc0"] = 0.95 * scale_mul
		slot["sc1"] = 2.95 * scale_mul
		slot["alpha"] = 0.86
	else:
		md.set_shader_parameter("top_color", Color(0.96, 0.98, 1.0, 0.56))
		md.set_shader_parameter("shadow_color", Color(0.50, 0.56, 0.66, 0.46))
		md.set_shader_parameter("soft_depth_m", 0.55)
		slot["dur"] = 0.92
		slot["sc0"] = 0.76 * scale_mul
		slot["sc1"] = 2.55 * scale_mul
		slot["alpha"] = 0.90
	slot["pos"] = world_pos
	slot["vel"] = vel
	slot["t"] = 0.0
	slot["active"] = true
	mi.global_position = world_pos
	mi.rotation.y = randf_range(0.0, TAU)
	mi.scale = Vector3.ONE * float(slot["sc0"])
	md.set_shader_parameter("fade_alpha", 0.55)
	mi.visible = true
	_tire_smoke_active = true


func _step_tire_smoke(delta: float) -> void:
	if not _tire_smoke_active:
		return
	var any_live := false
	for slot in _tire_smoke_pool:
		if not bool(slot["active"]):
			continue
		var nt := float(slot["t"]) + delta
		var dur := maxf(0.1, float(slot["dur"]))
		var mi := slot["node"] as MeshInstance3D
		var md := slot["mat"] as ShaderMaterial
		if nt >= dur or mi == null or not is_instance_valid(mi):
			slot["active"] = false
			if mi != null and is_instance_valid(mi):
				mi.visible = false
			continue
		any_live = true
		slot["t"] = nt
		var u := nt / dur
		var vel: Vector3 = slot["vel"]
		vel.x *= maxf(0.0, 1.0 - delta * 2.4)
		vel.z *= maxf(0.0, 1.0 - delta * 2.4)
		vel.y = lerpf(vel.y, 1.65, minf(1.0, delta * 2.4))
		var pos: Vector3 = slot["pos"] + vel * delta
		pos.y = maxf(0.45, pos.y)
		slot["pos"] = pos
		slot["vel"] = vel
		mi.global_position = pos
		var sc := lerpf(float(slot["sc0"]), float(slot["sc1"]), 1.0 - pow(1.0 - u, 2.0))
		mi.scale = Vector3(sc, sc * lerpf(0.76, 1.08, u), sc)
		if md != null:
			var a := clampf(minf(1.0, u * 5.0) * pow(1.0 - u, 1.15) * float(slot["alpha"]), 0.0, 1.0)
			md.set_shader_parameter("fade_alpha", a)
	_tire_smoke_active = any_live


func _build_tire_skidmark_multimesh() -> void:
	## Single-Draw-Call GPU MultiMesh Asphalt Tire Skidmarks (160 persistent ribbed rubber strips, 0 idle draws!)
	_skid_slots.clear()
	_skid_cursor = 0
	_skid_active = false
	if _hangar_root == null:
		return
	var qm := QuadMesh.new()
	qm.size = Vector2(1.02, 2.45)
	qm.orientation = PlaneMesh.FACE_Y
	var sh_skid := Shader.new()
	sh_skid.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, shadows_disabled;
void fragment() {
	float groove = 0.72 + 0.28 * cos(UV.x * 18.85);
	float edge_x = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float edge_y = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.84, UV.y);
	ALBEDO = COLOR.rgb * groove;
	ALPHA = clamp(COLOR.a * edge_x * edge_y * groove, 0.0, 0.82);
}
"""
	var mat_skid := ShaderMaterial.new()
	mat_skid.shader = sh_skid
	_skid_mm = MultiMesh.new()
	_skid_mm.transform_format = MultiMesh.TRANSFORM_3D
	_skid_mm.use_colors = true
	_skid_mm.mesh = qm
	_skid_mm.instance_count = 160
	var zero_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -120.0, 0.0))
	for si in range(160):
		_skid_mm.set_instance_transform(si, zero_xf)
		_skid_mm.set_instance_color(si, Color(0.03, 0.03, 0.035, 0.0))
		_skid_slots.append({"xf": zero_xf, "age": 99.0, "dur": 14.0, "alpha": 0.0, "active": false})
	_skid_mmi = MultiMeshInstance3D.new()
	_skid_mmi.name = "TireSkidmarks_1Draw_MultiMesh"
	_skid_mmi.multimesh = _skid_mm
	_skid_mmi.material_override = mat_skid
	_skid_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skid_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_skid_mmi.visibility_range_end = 420.0
	_skid_mmi.visible = false
	_hangar_root.add_child(_skid_mmi)


func _spawn_skidmark_strip(world_pos: Vector3, heading_yaw: float, width_mul: float = 1.0, len_mul: float = 1.0, darkness_alpha: float = 0.68) -> void:
	if _skid_mm == null or _skid_mmi == null or _skid_slots.is_empty():
		return
	var idx := _skid_cursor
	_skid_cursor = (_skid_cursor + 1) % _skid_slots.size()
	var b := Basis(Vector3.UP, heading_yaw).scaled(Vector3(width_mul, 1.0, len_mul))
	var xf := Transform3D(b, Vector3(world_pos.x, 0.048, world_pos.z))
	var slot: Dictionary = _skid_slots[idx]
	slot["xf"] = xf
	slot["age"] = 0.0
	slot["dur"] = 14.0
	slot["alpha"] = clampf(darkness_alpha, 0.15, 0.85)
	slot["active"] = true
	_skid_mm.set_instance_transform(idx, xf)
	_skid_mm.set_instance_color(idx, Color(0.035, 0.035, 0.04, float(slot["alpha"])))
	_skid_mmi.visible = true
	_skid_active = true
	_last_skidmark_count += 1


func _step_tire_skidmarks(delta: float) -> void:
	if not _skid_active or _skid_mm == null or _skid_mmi == null:
		return
	var any_live := false
	var zero_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -120.0, 0.0))
	for si in range(_skid_slots.size()):
		var slot: Dictionary = _skid_slots[si]
		if not bool(slot["active"]):
			continue
		var age := float(slot["age"]) + delta
		var dur := float(slot["dur"])
		if age >= dur:
			slot["active"] = false
			_skid_mm.set_instance_transform(si, zero_xf)
			_skid_mm.set_instance_color(si, Color(0.03, 0.03, 0.035, 0.0))
			continue
		any_live = true
		slot["age"] = age
		if age > dur * 0.60:
			var fade := clampf(1.0 - (age - dur * 0.60) / (dur * 0.40), 0.0, 1.0)
			_skid_mm.set_instance_color(si, Color(0.035, 0.035, 0.04, float(slot["alpha"]) * fade))
	_skid_active = any_live
	if not any_live:
		_skid_mmi.visible = false


func _build_vehicle_jolt_hull_shapes() -> void:
	## Pre-allocates 5 exact CAD BoxShape3D hull colliders + 1 reusable PhysicsShapeQueryParameters3D (0 allocs/frame!) for 0.000m wall anti-clipping!
	_veh_hull_shapes.clear()
	for i in range(5):
		var bx := BoxShape3D.new()
		bx.size = VEH_HULL_BOXES[i] as Vector3
		_veh_hull_shapes.append(bx)
	_veh_shape_query = PhysicsShapeQueryParameters3D.new()
	_veh_shape_query.collision_mask = 1
	_veh_shape_query.collide_with_bodies = true
	_veh_shape_query.collide_with_areas = false


func _resolve_city_wall_box_only(idx: int, pos: Vector3, yaw: float) -> Dictionary:
	## 3-Pass Native Jolt 3D Oriented Solid-Hull Depenetration against Layer-1 Megalo City buildings/walls/pillars (0.000m corner clipping at ANY yaw/drift/reverse!)
	var out := Vector3(pos.x, 0.0, pos.z)
	var hit := false
	var hit_n := Vector3.ZERO
	var hit_pt := out
	if _veh_shape_query == null or _veh_hull_shapes.is_empty() or get_world_3d() == null:
		return {"pos": out, "hit": false, "normal": Vector3.ZERO, "point": out}
	var vi := clampi(idx, 0, 4)
	var dss := get_world_3d().direct_space_state
	var excl: Array[RID] = []
	for bc in _veh_b1_cols:
		if is_instance_valid(bc):
			excl.append(bc.get_rid())
	_veh_shape_query.shape = _veh_hull_shapes[vi]
	_veh_shape_query.exclude = excl
	var box_y := (VEH_HULL_BOXES[vi] as Vector3).y * 0.5 + 0.52 # Strictly above flat Y=0 tarmac so road plane never triggers!
	var b_rot := Basis(Vector3.UP, yaw)
	for _iter in range(3):
		_veh_shape_query.transform = Transform3D(b_rot, Vector3(out.x, box_y, out.z))
		var rest := dss.get_rest_info(_veh_shape_query)
		if rest.is_empty():
			break
		var rn: Vector3 = rest["normal"]
		if absf(rn.y) > 0.65:
			break # Ignore ground/ramp horizontal surfaces
		var hn2 := Vector3(rn.x, 0.0, rn.z)
		if hn2.length_squared() < 0.001:
			break
		hn2 = hn2.normalized()
		var hp: Vector3 = rest["point"]
		var pen_est := 0.28
		var to_c := Vector3(out.x - hp.x, 0.0, out.z - hp.z)
		var half_box: Vector3 = (VEH_HULL_BOXES[vi] as Vector3) * 0.5
		var fwd_v := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var rgt_v := Vector3(cos(yaw), 0.0, -sin(yaw))
		var proj_r := half_box.x * absf(rgt_v.dot(hn2)) + half_box.z * absf(fwd_v.dot(hn2))
		var cur_clear := to_c.dot(hn2)
		if cur_clear < proj_r:
			pen_est = clampf((proj_r - cur_clear) + 0.10, 0.12, 3.2)
		out.x += hn2.x * pen_est
		out.z += hn2.z * pen_est
		hit = true
		hit_n = hn2
		hit_pt = hp
		_last_obb_wall_pushes += 1
	return {"pos": out, "hit": hit, "normal": hit_n, "point": hit_pt}


func _sample_road_micro_bump(wx: float, wz: float, speed_mps: float) -> float:
	## Deterministic spatial Megalo City asphalt road profile: expansion joints (14m), crosswalk rumble strips & sidewalk curb step-up!
	var joint := pow(maxf(0.0, cos(wz * (PI / 14.0))), 14.0) * 0.038
	var cross_rumble := 0.0
	if fposmod(absf(wz), 70.0) < 6.5 and speed_mps > 2.5:
		cross_rumble = sin(wz * 5.2) * 0.022
	var crown := sin(wx * 0.22 + wz * 0.16) * 0.016
	var curb := 0.0
	if not is_neo_city_active:
		var ax := absf(wx)
		if ax > 22.8 and ax < 31.0:
			curb = _smoothstep01((ax - 22.8) / 0.85) * 0.135
	return joint + cross_rumble + crown + curb


func get_active_vehicle_telemetry() -> Dictionary:
	var idx := 1 if is_piloted_patgyror else clampi(active_vehicle_idx, 0, 4)
	return {
		"idx": idx,
		"gear": _veh_gear[idx],
		"rpm_01": _veh_rpm_01[idx],
		"slip_deg": rad_to_deg(_veh_slip_rad[idx]),
		"lat_g": _veh_lat_g[idx],
		"lon_g": _veh_lon_g[idx],
		"weight_f": _veh_weight_f[idx],
		"yaw_vel": _veh_yaw_vel[idx],
		"tire_temp": _veh_tire_temp[idx],
		"abs_on": _veh_abs_active[idx],
		"brake_01": _veh_brake_01[idx],
		"rev_01": _veh_rev_01[idx],
		"pod_tilt_deg": rad_to_deg(_pg_pod_tilt_x),
	}


func _set_vtol_flare(active: bool, world_pos: Vector3 = Vector3.ZERO, intensity: float = 0.0) -> void:
	if _vtol_flare_disc != null:
		_vtol_flare_disc.visible = active and intensity > 0.02
		if _vtol_flare_disc.visible:
			_vtol_flare_disc.global_position = world_pos
			var sc := 0.58 + intensity * 0.78
			_vtol_flare_disc.scale = Vector3(sc, sc * 0.72, sc)
	if _vtol_flare_light != null:
		_vtol_flare_light.visible = active and intensity > 0.02
		if _vtol_flare_light.visible:
			_vtol_flare_light.global_position = world_pos + Vector3(0.0, 1.0, 0.0)
			_vtol_flare_light.light_energy = 10.0 * intensity


func _set_hq_steam_puffs(active: bool, strength: float = 0.0) -> void:
	var base_xf := _get_base_transform()
	for i in mini(2, _steam_puffs.size()):
		var sp := _steam_puffs[i]
		if sp == null:
			continue
		sp.visible = active and strength > 0.02
		if sp.visible:
			var sx := 1.0 if i == 0 else -1.0
			# Keep subtle seam steam strictly at rear sliding gap (`z=+4.4`) so pitch-black cavern & all 8 amber studs stay razor-crisp (`lfel_side_06`)!
			var drift := fposmod(_time * 1.15 + float(i) * 0.45, 1.0)
			sp.global_position = base_xf * Vector3(sx * (19.4 + drift * 1.8), 1.8 + drift * 1.2, +4.4 - drift * 1.2)
			var sc := 0.42 + strength * 0.44 + drift * 0.14
			sp.scale = Vector3(sc * 0.75, sc * 0.52, sc * 0.92)
			var sm := sp.material_override as ShaderMaterial
			if sm != null:
				sm.set_shader_parameter("fade_alpha", clampf(strength * 0.38 * (1.0 - drift * 0.45), 0.0, 0.40))
	if not active:
		for j in range(2, _steam_puffs.size()):
			if _steam_puffs[j] != null:
				_steam_puffs[j].visible = false


func _set_aux_mist_puff(slot: int, active: bool, world_pos: Vector3 = Vector3.ZERO, strength: float = 0.0, stretch: Vector3 = Vector3(1.0, 0.55, 1.0)) -> void:
	if slot < 0 or slot >= _steam_puffs.size():
		return
	var sp := _steam_puffs[slot]
	if sp == null:
		return
	sp.visible = active and strength > 0.02
	if sp.visible:
		sp.global_position = world_pos
		var sc := 0.72 + strength * 1.15
		sp.scale = stretch * sc
		var sm := sp.material_override as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("fade_alpha", clampf(strength, 0.0, 1.0))


func _spawn_cinema_sparks(world_pos: Vector3, count: int = 6) -> void:
	var spawned := 0
	for e in _cinema_spark_pool:
		if not bool(e["active"]):
			var mi := e["node"] as MeshInstance3D
			mi.global_position = world_pos + Vector3(randf_range(-1.4, 1.4), 0.28, randf_range(-1.4, 1.4))
			var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.28, 0.95), randf_range(-1.0, 1.0)).normalized()
			if dir.length_squared() > 0.01:
				mi.basis = Basis.looking_at(dir, Vector3.UP)
			mi.scale = Vector3.ONE
			mi.visible = true
			e["vel"] = dir * randf_range(12.0, 24.0)
			e["t"] = 0.0
			e["dur"] = randf_range(0.26, 0.42)
			e["active"] = true
			_cinema_sparks_active = true
			spawned += 1
			if spawned >= count:
				break


func _step_cinema_sparks(dt: float) -> void:
	if not _cinema_sparks_active:
		return
	var any_alive := false
	for e in _cinema_spark_pool:
		if not bool(e["active"]):
			continue
		var nt := float(e["t"]) + dt
		var dur := float(e["dur"])
		var mi := e["node"] as MeshInstance3D
		if nt >= dur:
			e["active"] = false
			mi.visible = false
		else:
			e["t"] = nt
			var frac := nt / dur
			var vel: Vector3 = (e["vel"] as Vector3) + Vector3(0.0, -28.0 * dt, 0.0)
			e["vel"] = vel
			mi.global_position += vel * dt
			if mi.global_position.y < 0.12:
				mi.global_position.y = 0.12
				vel.y = absf(vel.y) * 0.35
				e["vel"] = vel
			mi.scale = Vector3.ONE * lerpf(1.0, 0.14, frac)
			any_alive = true
	_cinema_sparks_active = any_alive


func _clear_cinema_sparks() -> void:
	_cinema_sparks_active = false
	for e in _cinema_spark_pool:
		e["active"] = false
		var mi := e["node"] as MeshInstance3D
		if is_instance_valid(mi):
			mi.visible = false


func _cue_cinema_once(key: String, cond: bool) -> bool:
	if cond and not _cinema_cues.has(key):
		_cinema_cues[key] = true
		return true
	return false


func _trigger_cinema_trauma(imp_y: float, imp_roll: float, shake_a: float = 0.45) -> void:
	_c_quake_vel += Vector3(randf_range(-1.2, 1.2) * absf(imp_y) * 0.16, -absf(imp_y), 0.0)
	_c_quake_roll_vel += imp_roll
	_c_shake = maxf(_c_shake, shake_a)


func _step_cinema_spring(dt: float) -> void:
	var sdt := minf(dt, 0.033)
	_c_shake = maxf(0.0, _c_shake - sdt * 1.95)
	_c_quake_vel += (-54.0 * _c_quake_pos - 8.4 * _c_quake_vel) * sdt
	_c_quake_pos = (_c_quake_pos + _c_quake_vel * sdt).clamp(Vector3(-1.4, -1.8, -1.0), Vector3(1.4, 1.4, 1.0))
	_c_quake_roll_vel += (-48.0 * _c_quake_roll - 7.8 * _c_quake_roll_vel) * sdt
	_c_quake_roll = clampf(_c_quake_roll + _c_quake_roll_vel * sdt, -3.2, 3.2)


func _aim_cinema_world(world_pos: Vector3, world_target: Vector3, fov_deg: float, tele_dof: bool = false) -> void:
	if _cam_cinema == null:
		return
	var safe_p := _safe_cinema_pos(world_pos, world_target)
	# Frame-rate-independent cinema glide smoothing inside each shot; crisp instantaneous cut on Toei slate change!
	var cut_changed := (not _cinema_cam_inited) or (_cinema_slate != _cinema_cam_last_slate) or (_cinema_cam_smooth_pos.distance_squared_to(safe_p) > 2500.0)
	if cut_changed:
		_cinema_cam_last_slate = _cinema_slate
		_cinema_cam_smooth_pos = safe_p
		_cinema_cam_smooth_tgt = world_target
		_cinema_cam_smooth_fov = fov_deg
		_cinema_cam_inited = true
	else:
		var dt_c := clampf(get_process_delta_time(), 0.004, 0.05)
		var sm_c := 1.0 - exp(-14.0 * dt_c)
		_cinema_cam_smooth_pos = _cinema_cam_smooth_pos.lerp(safe_p, sm_c)
		_cinema_cam_smooth_tgt = _cinema_cam_smooth_tgt.lerp(world_target, sm_c)
		_cinema_cam_smooth_fov = lerpf(_cinema_cam_smooth_fov, fov_deg, sm_c)
	var j := _c_quake_pos * user_shake_scale
	if _c_shake > 0.015:
		j += Vector3(sin(_time * 29.0), cos(_time * 35.0), sin(_time * 23.0)) * _c_shake * 0.42 * user_shake_scale
	_cam_cinema.fov = _cinema_cam_smooth_fov
	_cam_cinema.global_position = _cinema_cam_smooth_pos + j
	if _cam_cinema_dof != null:
		_cam_cinema_dof.dof_blur_far_enabled = tele_dof
		if tele_dof:
			var f_dist := _cinema_cam_smooth_pos.distance_to(_cinema_cam_smooth_tgt)
			_cam_cinema_dof.dof_blur_far_distance = f_dist + 26.0
			_cam_cinema_dof.dof_blur_far_transition = 42.0
			_cam_cinema_dof.dof_blur_amount = 0.065
	if _cam_cinema.global_position.distance_squared_to(_cinema_cam_smooth_tgt) > 0.01:
		_cam_cinema.look_at(_cinema_cam_smooth_tgt, Vector3.UP)
	if absf(_c_quake_roll) > 0.02 and user_shake_scale > 0.01:
		_cam_cinema.rotate_object_local(Vector3.FORWARD, deg_to_rad(_c_quake_roll * 0.48 * user_shake_scale))


func get_cinema_hud_info() -> Dictionary:
	return {
		"active": user_cinema_bars_enabled and is_busy_transitioning() and launch_mode != LaunchMode.ROBO_AUX_FLANK,
		"title": _cinema_title,
		"sub": _cinema_sub,
		"slate": _cinema_slate,
		"prog": _cinema_prog_01,
		"accent": _cinema_accent,
	}


func skip_active_cinema() -> bool:
	## Instant clean skip (`[Space]`) during Launch / Recall cinema while leaving base doors 100% sealed & vehicles cleanly placed!
	if not is_busy_transitioning():
		return false
	var byaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else _crwl_launch_yaw
	if state == State.LAUNCHING:
		var xf := _get_base_transform()
		var deploy_lead := xf * Vector3(0.0, 0.0, -98.0 if launch_mode == LaunchMode.CRAWLER_5BAY else -66.0)
		for i in range(5):
			var p := _clamp_safe_ground(get_deployed_formation_pos(i, deploy_lead, byaw), deploy_lead)
			if i == 1 and _pending_autodrive_after_launch:
				p.y = 24.0
			_vehicles[i].global_position = p
			_vehicles[i].rotation = Vector3(0.0, byaw, 0.0)
			_veh_prev_pos[i] = p
		_clear_cinema_sparks()
		_finish_launch_sequence(byaw)
		return true
	elif state == State.RECALLING_TO_HANGAR:
		_clear_cinema_sparks()
		_snap_docked_in_hangar(false)
		return true
	elif state == State.COMBINING_GATTAI:
		_state_t = 9.9
		_step_combining_gattai(0.016)
		return true
	elif state == State.SPLITTING:
		if _pending_recall_after_split:
			_pending_recall_after_split = false
			_clear_cinema_sparks()
			_snap_docked_in_hangar(false)
			return true
		_state_t = 9.9
		_step_splitting(0.016)
		return true
	return false


static func _heavy_mech_ease(x: float) -> float:
	## 4-Phase Heavy Tokusatsu Hydraulic Envelope: high-inertia breakaway -> steady cruise -> slight mechanical lock settle!
	var c := clampf(x, 0.0, 1.0)
	if c <= 0.0: return 0.0
	if c >= 1.0: return 1.0
	var core := c * c * c * (c * (c * 6.0 - 15.0) + 10.0) # Quintic smootherstep (heavy start, authoritative glide)
	var recoil := 0.012 * sin((c - 0.86) / 0.14 * PI) * (1.0 - c) if c > 0.86 else 0.0
	return clampf(core + recoil, 0.0, 1.0)


static func _punchy_launch_ease(x: float) -> float:
	## Asymmetric Automotive Surge Curve: punchy acceleration -> fast momentum -> crisp late braking settle!
	var c := clampf(x, 0.0, 1.0)
	var a := pow(c, 1.48)
	return clampf(a / (a + pow(1.0 - c, 2.05)), 0.0, 1.0)


static func _bezier3(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return (u * u * u) * p0 + (3.0 * u * u * t) * p1 + (3.0 * u * t * t) * p2 + (t * t * t) * p3


static func _bezier3_tan(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return (3.0 * u * u) * (p1 - p0) + (6.0 * u * t) * (p2 - p1) + (3.0 * t * t) * (p3 - p2)


static func _smoothstep01(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _ramp1_surface_y(z_loc: float) -> float:
	# Exact Crawler Ramp '1' deck geometry: Crest at Z=-39.02 (Y=4.42) -> Tarmac lip at Z=-62.61 (Y=0.00), slope=10.6 deg!
	if z_loc >= -39.02:
		return 4.42
	if z_loc <= -62.61:
		return 0.0
	return 4.42 * (z_loc + 62.61) / 23.59


static func _front_ramp_surface_y(z_loc: float) -> float:
	# Exact Crawler Front Ramps #04/#05 deck geometry: Hinge at Z=-37.82 (Y=0.92) -> Tarmac lip at Z=-42.33 (Y=0.00), slope=11.3 deg!
	if z_loc >= -37.82:
		return 0.92
	if z_loc <= -42.33:
		return 0.0
	return 0.92 * (z_loc + 42.33) / 4.51


static func _rear_ramp_l_surface_y(x_loc: float) -> float:
	# Exact Crawler Rear Ramp L (#03 PatRailer): Hinge at X=-19.00 (Y=5.18) -> Tarmac lip at X=-31.48 (Y=0.00), slope=22.4 deg!
	if x_loc >= -19.0:
		return 5.18
	if x_loc <= -31.48:
		return 0.0
	return 5.18 * (x_loc + 31.48) / 12.48


static func _sample_two_axle_z(z_loc: float, half_wb: float, is_ramp1: bool) -> Vector2:
	# Samples BOTH front (z - half_wb) and rear (z + half_wb) axles for true 6-wheel crest rollover & tarmac flare!
	# Returns Vector2(center_y, pitch_rad) where negative pitch tilts -Z nose downward onto the ramp!
	var yf := _ramp1_surface_y(z_loc - half_wb) if is_ramp1 else _front_ramp_surface_y(z_loc - half_wb)
	var yr := _ramp1_surface_y(z_loc + half_wb) if is_ramp1 else _front_ramp_surface_y(z_loc + half_wb)
	return Vector2(0.5 * (yf + yr), atan2(yf - yr, 2.0 * half_wb))


static func _sample_two_track_x(x_loc: float, half_track: float) -> Vector2:
	# Samples Left (x - half_track) and Right (x + half_track) wheel tracks on RearRamp_L for exact lateral chassis roll!
	# Returns Vector2(center_y, roll_rad): +roll tilts +X up & -X down flush with RearRamp_L!
	var yr := _rear_ramp_l_surface_y(x_loc + half_track)
	var yl := _rear_ramp_l_surface_y(x_loc - half_track)
	return Vector2(0.5 * (yr + yl), atan2(yr - yl, 2.0 * half_track))


func _compute_safe_deploy_lead_z(xf: Transform3D, desired_z: float, min_z: float) -> float:
	## Raycasts forward along centerline & +-14.8m V-formation lanes so Launch NEVER puts any of the 5 vehicles into a skyscraper or Megalo Bay!
	var best_z := desired_z
	if get_world_3d() != null:
		var dss := get_world_3d().direct_space_state
		var inv_xf := xf.affine_inverse()
		var fwd_w := -xf.basis.z
		var fwd_len := absf(desired_z) + 12.0
		for lane_x: float in [0.0, -14.8, 14.8]:
			var p0 := xf * Vector3(lane_x, 2.4, -26.0)
			var p1 := p0 + fwd_w * maxf(10.0, fwd_len - 26.0)
			var h := dss.intersect_ray(_get_reusable_ray_query(p0, p1, 1))
			if not h.is_empty():
				var hp_loc := inv_xf * (h["position"] as Vector3)
				best_z = maxf(best_z, hp_loc.z + 11.5)
	if not is_neo_city_active:
		var probe_z := best_z
		while probe_z < min_z:
			var wp := xf * Vector3(0.0, 0.0, probe_z)
			if not MegaloCityLayout.is_in_bay(wp.x, wp.z):
				break
			probe_z += 6.0
		best_z = maxf(best_z, probe_z)
	return minf(best_z, min_z)


func _compute_safe_crawler_side_lane_x(xf: Transform3D, side_sign: float, open_wings: bool) -> float:
	## Finds clear lateral street corridor beside Crawler clearing BOTH 95-deg FrontWing (+-49m) AND any adjacent Megalo/Neo City skyscraper!
	var min_x := 53.2 if open_wings else 34.5
	var max_clear := 62.0
	if get_world_3d() != null:
		var dss := get_world_3d().direct_space_state
		var inv_xf := xf.affine_inverse()
		for probe_z: float in [-28.0, -8.0, +16.0]:
			var p0 := xf * Vector3(side_sign * 25.0, 2.4, probe_z)
			var p1 := xf * Vector3(side_sign * 70.0, 2.4, probe_z)
			var h := dss.intersect_ray(_get_reusable_ray_query(p0, p1, 1))
			if not h.is_empty():
				var hloc := inv_xf * (h["position"] as Vector3)
				max_clear = minf(max_clear, absf(hloc.x) - 4.4)
	if max_clear >= min_x:
		return side_sign * minf(min_x + 1.2, max_clear)
	return side_sign * maxf(33.5, max_clear)


func _apply_ramp_wheel_grounding(idx: int, inv_xf: Transform3D, ramp_mode: int) -> void:
	## Keeps independent wheel struts flush against Crawler angled steel ramps (0 floating / 0 sunken tires across crest & tarmac lip!)
	if idx < 0 or idx >= _vehicles.size() or idx >= _veh_wheel_struts.size():
		return
	var v := _vehicles[idx]
	if not is_instance_valid(v):
		return
	var v_xf := v.global_transform
	for st in (_veh_wheel_struts[idx] as Array):
		var sn := st["node"] as Node3D
		if sn == null or not is_instance_valid(sn):
			continue
		var lx: float = float(st["lx"])
		var lz: float = float(st["lz"])
		var w_world := v_xf * Vector3(lx, 0.0, lz)
		var w_loc := inv_xf * w_world
		var surf_y := _ramp1_surface_y(w_loc.z) if ramp_mode == 0 else (_front_ramp_surface_y(w_loc.z) if ramp_mode == 1 else _rear_ramp_l_surface_y(w_loc.x))
		var dy_comp := clampf(surf_y - w_world.y, -0.34, 0.34)
		sn.position.y = float(st["rest_y"]) + dy_comp / maxf(0.15, float(st["y_scale"]))
		st["comp"] = dy_comp
		st["vel"] = 0.0


func _safe_cinema_pos(world_pos: Vector3, look_target: Vector3) -> Vector3:
	## Keeps Launch/Recall cinema cameras strictly clear of Megalo & Neo City skyscrapers (zero building clipping!).
	if world_pos.y < -0.5 or world_pos.y > 76.0:
		return world_pos
	if is_neo_city_active:
		var st_n := get_world_3d().direct_space_state if get_world_3d() != null else null
		if st_n != null:
			var rq := PhysicsRayQueryParameters3D.create(look_target + Vector3(0.0, 2.0, 0.0), world_pos, 1)
			var hit := st_n.intersect_ray(rq)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				return look_target.lerp(hp, 0.85) + Vector3(0.0, 4.0, 0.0)
		return world_pos
	var xf_c := _get_base_transform()
	var inv_xf_c := xf_c.affine_inverse()
	var bm_c := _get_active_base_mode()
	var in_base_h := func(p: Vector3) -> bool:
		var lp := inv_xf_c * p
		return p.y < 72.0 and _is_point_in_base_hull_local(lp, bm_c, false)
	if MegaloCityLayout.is_on_road_or_corridor(world_pos.x, world_pos.z, 2.5) and not in_base_h.call(world_pos):
		return world_pos
	for frac in [0.86, 0.72, 0.58, 0.44]:
		var cand := look_target.lerp(world_pos, float(frac))
		cand.y = maxf(world_pos.y, 8.0)
		if MegaloCityLayout.is_on_road_or_corridor(cand.x, cand.z, 2.0) and not in_base_h.call(cand):
			return cand
	var high_fb := look_target.lerp(world_pos, 0.55)
	high_fb.y = maxf(world_pos.y + 18.0, 36.0)
	if in_base_h.call(high_fb):
		high_fb.y = 74.0
	return high_fb


func _is_point_in_base_hull_local(loc: Vector3, mode: int, include_open_wings: bool = false) -> bool:
	if mode == LaunchMode.CRAWLER_5BAY:
		if absf(loc.x) < 28.5 and loc.z > -44.0 and loc.z < +45.0:
			return true
		if include_open_wings and absf(loc.x) > 15.0 and absf(loc.x) < 53.5 and loc.z > -40.0 and loc.z < +2.5:
			return true
		return false
	if mode == LaunchMode.ROBO_AUX_FLANK:
		return absf(loc.x) < 26.5 and loc.z > -20.5 and loc.z < +20.5
	# Form 1 HQ: covers main fortress paws/hull AND +18.5m rearward retracted sliding flank armor (`z <= +35.5m`)!
	var hq_zmax := 35.5 if (include_open_wings or _hq_flank_open_cached > 0.05) else 22.5
	return absf(loc.x) < 28.0 and loc.z > -28.0 and loc.z < hq_zmax


func _compute_hull_safe_waypoint_local(loc: Vector3, dst_loc: Vector3, mode: int, veh_idx: int) -> Vector3:
	## Routes ground vehicles cleanly around DekaBase HQ (+ retracted flanks!), Crawler (+ 95-deg open Front Wings!) & Robo legs — zero wall penetration from ANY direction!
	var check_wings := (mode == LaunchMode.CRAWLER_5BAY and veh_idx == 2) or (mode == LaunchMode.HQ_FLANK_B1)
	var blocked := false
	for k in range(1, 10):
		var sp := loc.lerp(dst_loc, float(k) * 0.1)
		if _is_point_in_base_hull_local(sp, mode, check_wings):
			blocked = true
			break
	if not blocked:
		return dst_loc
	var xf := _get_base_transform()
	var side_x := 1.0 if dst_loc.x > 5.0 else (-1.0 if dst_loc.x < -5.0 else (1.0 if loc.x >= 0.0 else -1.0))
	var rx := 34.5
	if mode == LaunchMode.CRAWLER_5BAY:
		rx = absf(_compute_safe_crawler_side_lane_x(xf, side_x, check_wings))
	elif mode == LaunchMode.ROBO_AUX_FLANK:
		rx = 32.5
	var rz_f := -58.0 if mode == LaunchMode.CRAWLER_5BAY else (-31.5 if mode == LaunchMode.HQ_FLANK_B1 else -26.5)
	var rz_b := +52.0 if mode == LaunchMode.CRAWLER_5BAY else (+38.5 if mode == LaunchMode.HQ_FLANK_B1 else +26.5)
	# 1. Directly behind or ahead of hull core: swing laterally out to clear outer flank lane first!
	if absf(loc.x) < rx - 4.0:
		return Vector3(side_x * rx, 0.0, rz_b if loc.z >= 0.0 else rz_f)
	# 2. Outside lateral flanks: if on the OPPOSITE side from destination, wrap around front/rear corner cleanly!
	var cur_side := 1.0 if loc.x >= 0.0 else -1.0
	if cur_side != side_x:
		var z_end := rz_f if (dst_loc.z < 0.0 or absf(loc.z - rz_f) <= absf(loc.z - rz_b)) else rz_b
		if absf(loc.z - z_end) > 4.5:
			return Vector3(cur_side * rx, 0.0, z_end)
		return Vector3(side_x * rx, 0.0, z_end)
	# 3. Already on the destination's outer flank: travel parallel along clear outer lane past hull/wings!
	return Vector3(side_x * rx, 0.0, clampf(dst_loc.z, rz_f, rz_b))


func _set_all_vehicles_visible(on: bool) -> void:
	for v in _vehicles:
		if is_instance_valid(v) and v.visible != on:
			v.visible = on


func _get_base_transform() -> Transform3D:
	if mecha != null and is_instance_valid(mecha):
		return mecha.global_transform
	return Transform3D(Basis.IDENTITY, HANGAR_WORLD_POS)


func _get_active_base_mode() -> int:
	if mecha != null and is_instance_valid(mecha):
		if mecha.form == DekaBaseMechaController.Form.CRAWLER:
			return LaunchMode.CRAWLER_5BAY
		if mecha.form == DekaBaseMechaController.Form.ROBO:
			return LaunchMode.ROBO_AUX_FLANK
	return LaunchMode.HQ_FLANK_B1


func _build_ai_support_vfx() -> void:
	## Zero-Allocation Pre-Pooled HDR Support Energy Bolts & Impact Rings for 5-Vehicle Autonomous Combat AI!
	_ai_bolts_root = Node3D.new()
	_ai_bolts_root.name = "Squad5_AI_SupportFX"
	add_child(_ai_bolts_root)

	var bolt_cols := [
		Color(1.0, 0.24, 0.16),  # #01 PatStriker — Crimson Blaster
		Color(0.20, 0.92, 1.0),  # #02 PatGyror   — Aerial Cyan Vulcan
		Color(0.22, 0.96, 0.46), # #03 PatRailer  — Emerald Support Cannon
		Color(1.0, 0.86, 0.24),  # #04 PatArmor   — Golden Searchlight Bolt
		Color(1.0, 0.36, 0.72),  # #05 PatSignaler — Pink/Crimson Pulse
	]
	var sh_bolt := Shader.new()
	sh_bolt.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec3 edge_col : source_color = vec3(1.0, 0.20, 0.14);
uniform float energy = 6.2;
void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float core = pow(ndv, 3.2);
	float halo = pow(ndv, 1.15);
	vec3 col = mix(edge_col, vec3(1.0, 0.99, 0.95), core);
	ALBEDO = col * energy;
	ALPHA = clamp(halo * 0.95, 0.0, 1.0);
}
"""
	_ai_bolt_mats.clear()
	for bc in bolt_cols:
		var bm := ShaderMaterial.new()
		bm.shader = sh_bolt
		bm.set_shader_parameter("edge_col", Vector3(bc.r, bc.g, bc.b))
		bm.set_shader_parameter("energy", 6.4)
		_ai_bolt_mats.append(bm)

	var b_mesh := CapsuleMesh.new()
	b_mesh.radius = 0.36
	b_mesh.height = 12.5
	b_mesh.radial_segments = 12
	b_mesh.rings = 3
	_ai_bolt_pool.clear()
	for bi in range(24):
		var mi := MeshInstance3D.new()
		mi.mesh = b_mesh
		mi.material_override = _ai_bolt_mats[bi % 5]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visible = false
		_ai_bolts_root.add_child(mi)
		_ai_bolt_pool.append({
			"node": mi,
			"active": false,
			"dir": Vector3.FORWARD,
			"speed": 155.0,
			"life": 0.0,
			"dmg": 60.0,
			"label": "S.P.D. 5-SQUAD SUPPORT FIRE!",
			"target": null,
			"is_giant": false,
			"grant_sq_gauge": false,
		})

	var r_mesh := TorusMesh.new()
	r_mesh.inner_radius = 0.72
	r_mesh.outer_radius = 1.0
	r_mesh.rings = 20
	r_mesh.ring_segments = 6
	var r_mat := StandardMaterial3D.new()
	r_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r_mat.albedo_color = Color(0.32, 0.94, 1.0, 0.85)
	r_mat.emission_enabled = true
	r_mat.emission = Color(0.32, 0.94, 1.0)
	r_mat.emission_energy_multiplier = 5.4
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	r_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ai_ring_pool.clear()
	for _ri in range(10):
		var rm := MeshInstance3D.new()
		rm.mesh = r_mesh
		rm.material_override = r_mat
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		rm.visible = false
		_ai_bolts_root.add_child(rm)
		_ai_ring_pool.append({"node": rm, "active": false, "life": 0.0, "max_life": 0.38, "max_r": 9.0})


func _build_patgyror_combat_vfx() -> void:
	## Zero-Allocation Pre-Pooled Deep Aerial Combat VFX for #02 Pat Gyror:
	## - 14 Gyro Vulcan Sapphire Nose Plasma Bolts
	## - 12 Curving Homing Pat-Missiles (6-Salvo [Q] + 12-Salvo Gyro Storm [R]!)
	## - S.P.D. VTOL Aegis Energy Shield Dome ([RMB] Guard + Perfect Deflect <=0.42s!)
	## - Canonical GYRO WAPPER Giant Golden-Cyan Energy Handcuff Binding Rings + Tether Beam ([F]!)
	## - Twin Continuous Sapphire-Gold GYRO STORM Wing Beams ([R]!)
	## - 120m Searchlight Flash Tactical Cone ([T]!) + Wingtip Barrel-Roll Trails ([Alt]!)
	_pg_vfx_root = Node3D.new()
	_pg_vfx_root.name = "PatGyror_AerialCombatFX"
	add_child(_pg_vfx_root)

	# 1. Sapphire Gyro Vulcan Bolt Pool (14)
	var v_mesh := CapsuleMesh.new(); v_mesh.radius = 0.28; v_mesh.height = 10.5; v_mesh.radial_segments = 10; v_mesh.rings = 2
	var v_mat := _ai_bolt_mats[1] # HDR Cyan-Sapphire plasma shader!
	_pg_vulcan_pool.clear()
	for _vi in range(14):
		var mi := MeshInstance3D.new()
		mi.mesh = v_mesh
		mi.material_override = v_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visible = false
		_pg_vfx_root.add_child(mi)
		_pg_vulcan_pool.append({
			"node": mi, "active": false, "dir": Vector3.FORWARD, "speed": 215.0,
			"life": 0.0, "dmg": 72.0, "label": "GYRO VULCAN #02!", "target": null, "is_giant": false,
		})

	# 2. Curving Homing Pat-Missile Pool (12 — Heroic Glowing Cyan-Gold Trails!)
	var m_mesh := CapsuleMesh.new(); m_mesh.radius = 0.44; m_mesh.height = 4.6; m_mesh.radial_segments = 10; m_mesh.rings = 2
	var m_mat := StandardMaterial3D.new()
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_mat.albedo_color = Color(1.0, 0.96, 0.86)
	m_mat.emission_enabled = true
	m_mat.emission = Color(1.0, 0.84, 0.28)
	m_mat.emission_energy_multiplier = 6.2
	var tail_mesh := CylinderMesh.new(); tail_mesh.top_radius = 0.08; tail_mesh.bottom_radius = 0.54; tail_mesh.height = 12.0; tail_mesh.radial_segments = 8
	var tail_mat := StandardMaterial3D.new()
	tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tail_mat.albedo_color = Color(0.28, 0.92, 1.0, 0.92)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(0.24, 0.88, 1.0)
	tail_mat.emission_energy_multiplier = 6.4
	tail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tail_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_pg_missile_pool.clear()
	for _mi in range(12):
		var mn := Node3D.new()
		mn.visible = false
		var body := MeshInstance3D.new(); body.mesh = m_mesh; body.material_override = m_mat
		body.rotation_degrees.x = 90.0; body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mn.add_child(body)
		var tail := MeshInstance3D.new(); tail.mesh = tail_mesh; tail.material_override = tail_mat
		tail.position = Vector3(0.0, 0.0, 6.8); tail.rotation_degrees.x = 90.0
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tail.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mn.add_child(tail)
		_pg_vfx_root.add_child(mn)
		_pg_missile_pool.append({
			"node": mn, "active": false, "vel": Vector3.FORWARD, "speed": 118.0, "turn": 5.8,
			"life": 0.0, "delay": 0.0, "dmg": 120.0, "label": "PAT-MISSILE #02!", "target": null, "is_giant": false,
		})

	# 3. S.P.D. VTOL Aegis Energy Shield Dome ([RMB] Guard + Perfect Aerial Deflect!)
	var sh_shield := Shader.new()
	sh_shield.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 shield_col : source_color = vec3(0.18, 0.86, 1.0);
uniform float pulse = 1.0;
void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = pow(1.0 - ndv, 2.2);
	float hex = 0.55 + 0.45 * sin(UV.x * 48.0) * sin(UV.y * 32.0);
	ALBEDO = shield_col * (2.6 + 3.2 * fres) * pulse;
	ALPHA = clamp((0.12 + 0.72 * fres) * (0.75 + 0.25 * hex), 0.0, 0.92);
}
"""
	var sh_mat := ShaderMaterial.new(); sh_mat.shader = sh_shield
	var sm_dome := SphereMesh.new(); sm_dome.radius = 7.4; sm_dome.height = 10.2; sm_dome.radial_segments = 24; sm_dome.rings = 14
	_pg_shield_dome = MeshInstance3D.new()
	_pg_shield_dome.mesh = sm_dome
	_pg_shield_dome.material_override = sh_mat
	_pg_shield_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pg_shield_dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_shield_dome.visible = false
	_pg_vfx_root.add_child(_pg_shield_dome)

	# 4. Canonical GYRO WAPPER Giant Golden-Cyan S.P.D. Energy Handcuff Rings + Beam ([F]!)
	_pg_wapper_root = Node3D.new()
	_pg_wapper_root.visible = false
	_pg_vfx_root.add_child(_pg_wapper_root)
	var wr_mesh := TorusMesh.new(); wr_mesh.inner_radius = 0.86; wr_mesh.outer_radius = 1.0; wr_mesh.rings = 32; wr_mesh.ring_segments = 10
	var wr_mat_gold := StandardMaterial3D.new()
	wr_mat_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wr_mat_gold.albedo_color = Color(1.0, 0.86, 0.26, 0.92)
	wr_mat_gold.emission_enabled = true; wr_mat_gold.emission = Color(1.0, 0.80, 0.18); wr_mat_gold.emission_energy_multiplier = 6.2
	wr_mat_gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; wr_mat_gold.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; wr_mat_gold.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var wr_mat_cyan := StandardMaterial3D.new()
	wr_mat_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wr_mat_cyan.albedo_color = Color(0.24, 0.94, 1.0, 0.92)
	wr_mat_cyan.emission_enabled = true; wr_mat_cyan.emission = Color(0.20, 0.90, 1.0); wr_mat_cyan.emission_energy_multiplier = 5.8
	wr_mat_cyan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; wr_mat_cyan.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; wr_mat_cyan.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_pg_wapper_ring_a = MeshInstance3D.new(); _pg_wapper_ring_a.mesh = wr_mesh; _pg_wapper_ring_a.material_override = wr_mat_gold
	_pg_wapper_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pg_wapper_ring_a.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_wapper_root.add_child(_pg_wapper_ring_a)
	_pg_wapper_ring_b = MeshInstance3D.new(); _pg_wapper_ring_b.mesh = wr_mesh; _pg_wapper_ring_b.material_override = wr_mat_cyan
	_pg_wapper_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pg_wapper_ring_b.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_wapper_root.add_child(_pg_wapper_ring_b)

	var wb_mesh := CylinderMesh.new(); wb_mesh.top_radius = 0.56; wb_mesh.bottom_radius = 0.88; wb_mesh.height = 1.0; wb_mesh.radial_segments = 12
	_pg_wapper_beam = MeshInstance3D.new(); _pg_wapper_beam.mesh = wb_mesh; _pg_wapper_beam.material_override = wr_mat_gold
	_pg_wapper_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pg_wapper_beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_wapper_beam.visible = false
	_pg_vfx_root.add_child(_pg_wapper_beam)

	# 5. Twin Continuous GYRO STORM Plasma Wing Beams ([R] Ultimate!)
	var sb_mesh := CylinderMesh.new(); sb_mesh.top_radius = 0.58; sb_mesh.bottom_radius = 0.92; sb_mesh.height = 1.0; sb_mesh.radial_segments = 12
	_pg_storm_beam_l = MeshInstance3D.new(); _pg_storm_beam_l.mesh = sb_mesh; _pg_storm_beam_l.material_override = wr_mat_cyan
	_pg_storm_beam_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pg_storm_beam_l.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_storm_beam_l.visible = false; _pg_vfx_root.add_child(_pg_storm_beam_l)
	_pg_storm_beam_r = MeshInstance3D.new(); _pg_storm_beam_r.mesh = sb_mesh; _pg_storm_beam_r.material_override = wr_mat_cyan
	_pg_storm_beam_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pg_storm_beam_r.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_storm_beam_r.visible = false; _pg_vfx_root.add_child(_pg_storm_beam_r)

	# 6. 120m Searchlight Flash Tactical Floodlight Cone ([T]!)
	var sl_mesh := CylinderMesh.new(); sl_mesh.top_radius = 0.45; sl_mesh.bottom_radius = 16.5; sl_mesh.height = 115.0; sl_mesh.radial_segments = 18
	var sl_mat := StandardMaterial3D.new()
	sl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sl_mat.albedo_color = Color(0.55, 0.94, 1.0, 0.24)
	sl_mat.emission_enabled = true; sl_mat.emission = Color(0.45, 0.92, 1.0); sl_mat.emission_energy_multiplier = 4.2
	sl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sl_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; sl_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_pg_searchlight_beam = MeshInstance3D.new(); _pg_searchlight_beam.mesh = sl_mesh; _pg_searchlight_beam.material_override = sl_mat
	_pg_searchlight_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pg_searchlight_beam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_searchlight_beam.visible = false; _pg_vfx_root.add_child(_pg_searchlight_beam)

	# 7. Twin Wingtip Vortex Ribbons (Barrel Roll [Alt] & Mach Afterburner [Shift]!)
	var tr_mesh := CylinderMesh.new(); tr_mesh.top_radius = 0.16; tr_mesh.bottom_radius = 0.02; tr_mesh.height = 18.0; tr_mesh.radial_segments = 8
	_pg_wing_trail_l = MeshInstance3D.new(); _pg_wing_trail_l.mesh = tr_mesh; _pg_wing_trail_l.material_override = tail_mat
	_pg_wing_trail_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pg_wing_trail_l.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_wing_trail_l.visible = false; _pg_vfx_root.add_child(_pg_wing_trail_l)
	_pg_wing_trail_r = MeshInstance3D.new(); _pg_wing_trail_r.mesh = tr_mesh; _pg_wing_trail_r.material_override = tail_mat
	_pg_wing_trail_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _pg_wing_trail_r.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pg_wing_trail_r.visible = false; _pg_vfx_root.add_child(_pg_wing_trail_r)


func _build_cameras() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "Squad_CamPivot"
	add_child(_cam_pivot)

	_cam_3p = Camera3D.new()
	_cam_3p.name = "Squad_Cam3P"
	_cam_3p.fov = 58.0
	_cam_3p.near = 0.4
	_cam_3p.far = MegaloCityLayout.CAMERA_FAR_WORLD
	_cam_pivot.add_child(_cam_3p)

	_cam_1p = Camera3D.new()
	_cam_1p.name = "Squad_Cam1P_PatStriker"
	_cam_1p.fov = 68.0
	_cam_1p.near = 0.25
	_cam_1p.far = MegaloCityLayout.CAMERA_FAR_WORLD
	add_child(_cam_1p)

	_cam_cinema = Camera3D.new()
	_cam_cinema.name = "Squad_CamCinema"
	_cam_cinema.fov = 40.0
	_cam_cinema.near = 0.4
	_cam_cinema.far = MegaloCityLayout.CAMERA_FAR_WORLD
	_cam_cinema_dof = CameraAttributesPractical.new()
	_cam_cinema_dof.dof_blur_far_enabled = false
	_cam_cinema_dof.dof_blur_near_enabled = false
	_cam_cinema_dof.dof_blur_amount = 0.065
	_cam_cinema.attributes = _cam_cinema_dof
	add_child(_cam_cinema)


func _build_gattai_vfx() -> void:
	_fx_root = Node3D.new()
	_fx_root.name = "Gattai_VFX"
	_fx_root.visible = false
	add_child(_fx_root)

	_gattai_sphere = MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 40; sm.rings = 20
	_gattai_sphere.mesh = sm
	var mat_s := StandardMaterial3D.new()
	mat_s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_s.albedo_color = Color(1.0, 0.90, 0.42, 0.48)
	mat_s.emission_enabled = true; mat_s.emission = Color(1.0, 0.86, 0.28); mat_s.emission_energy_multiplier = 4.6
	mat_s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_s.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_gattai_sphere.material_override = mat_s
	_gattai_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_root.add_child(_gattai_sphere)

	_gattai_ring = MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.84; tm.outer_radius = 1.0; tm.rings = 56; tm.ring_segments = 16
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
	var xf := _get_base_transform()
	var bm := _get_active_base_mode()
	if bm == LaunchMode.CRAWLER_5BAY and mecha != null:
		return xf * mecha.get_crawler_bay_local_dock(idx)
	if bm == LaunchMode.ROBO_AUX_FLANK:
		var sx := 1.0 if (idx == 0 or idx == 1 or idx == 3) else -1.0
		return xf * Vector3(sx * 26.5, 0.0, -4.0 + float(idx) * 2.5)
	if mecha != null:
		return xf * mecha.get_hq_b1_bay_local_pos(idx)
	return HANGAR_WORLD_POS + Vector3(BAY_LOCAL_XS[clampi(idx, 0, 4)], -11.20, -6.0)


func get_bay_apron_world_pos(idx: int) -> Vector3:
	var xf := _get_base_transform()
	var bm := _get_active_base_mode()
	if bm == LaunchMode.CRAWLER_5BAY:
		match clampi(idx, 0, 4):
			0: return xf * Vector3(  0.0,  0.0, -72.0) # #01 Dead-centered ahead of Ramp '1' lip (-62.61m)
			1: return xf * Vector3(+29.5, 28.0, +19.50) # #02 Aerial VTOL hover dead-center between FrontWing_R (Z=+1) & RearDoor_R (Z=+38) -> >14m door clearance!
			2: return xf * Vector3(-39.5,  0.0, +16.8) # #03 Diagonal nose-out staging centered 100% inside RearRamp_L steel curbs (Z in [+12.68..+30.88])!
			3: return xf * Vector3(+11.5,  0.0, -52.0) # #04 Dead-aligned ahead of FrontRamp_R (+11.5m) w/ full rear-overhang clearance!
			4: return xf * Vector3(-11.5,  0.0, -52.0) # #05 Dead-aligned ahead of FrontRamp_L (-11.5m) w/ full rear-overhang clearance!
	if bm == LaunchMode.ROBO_AUX_FLANK:
		var sxr := 1.0 if (idx == 0 or idx == 1 or idx == 3) else -1.0
		return xf * Vector3(sxr * 40.0, 0.0, -24.0 - float(idx) * 4.0)
	match clampi(idx, 0, 4):
		0: return xf * Vector3(+33.0,  0.0, -5.0) # #01 East Perpendicular Portal Center Queue Slot 1 (Z=-5.0m dead-center of [-13.1..+4.15] aperture!)
		1: return xf * Vector3(+45.0,  4.8, -5.0) # #02 East Queue Slot 2 (Low VTOL hover well below 10.8m lintel, folds rotors 90 deg before entry!)
		2: return xf * Vector3(-33.0,  0.0, -5.0) # #03 West Perpendicular Portal Center Queue Slot 1
		3: return xf * Vector3(+57.0,  0.0, -5.0) # #04 East Queue Slot 3 (Dead-center Z=-5.0m perpendicular convoy — 0 paw/flank clip!)
		4: return xf * Vector3(-49.0,  0.0, -5.0) # #05 West Queue Slot 2 (Dead-center Z=-5.0m perpendicular convoy — 0 paw/flank clip!)
	return xf * Vector3(+33.0, 0.0, -5.0)


func get_deployed_formation_pos(idx: int, lead_pos: Vector3, lead_yaw: float) -> Vector3:
	var off: Vector3 = (FORMATION_OFFSETS[clampi(idx, 0, 4)] as Vector3).rotated(Vector3.UP, lead_yaw)
	return lead_pos + off


func _apply_integrated_bay_doors(open_01: float, mode_override: int = -1, chase_phase: float = -1.0) -> void:
	var r := clampf(open_01, 0.0, 1.0)
	for i in range(5):
		_door_open_01[i] = r
	var m := _get_active_base_mode() if mode_override < 0 else mode_override
	if mecha == null or not is_instance_valid(mecha):
		return
	if m == LaunchMode.CRAWLER_5BAY:
		_crwl_bay_open_cached = r
		# Strict Door-Before-Ramp Mechanical Interlock: outer clamshell doors & turrets finish opening [0.00..0.52] BEFORE ramps deploy [0.54..1.00]!
		var w_u := _heavy_mech_ease(clampf(r / 0.52, 0.0, 1.0))
		var rmp_u := _heavy_mech_ease(clampf((r - 0.54) / 0.46, 0.0, 1.0))
		mecha.set_crawler_bays_open(w_u, w_u, w_u, rmp_u, w_u)
	else:
		_hq_flank_open_cached = r
		mecha.set_hq_flank_bay_open(r, chase_phase)
		if _hq_amber_sill_root != null:
			_hq_amber_sill_root.visible = (r > 0.05) and (mecha.form == DekaBaseMechaController.Form.HQ)
			if _hq_amber_sill_root.visible:
				_hq_amber_sill_root.global_transform = _get_base_transform()
				# True Per-Stud Sequential Amber Runway Chase (`lfel_side_05..06`: bright traveling wave across all 8 sill studs!)
				for ai in _hq_amber_stud_mats.size():
					var sm := _hq_amber_stud_mats[ai]
					if chase_phase >= 0.0:
						var stud_pos := float(ai) / 7.0
						var dist := absf(fposmod((stud_pos - chase_phase) + 1.5, 1.0) - 0.5)
						var wave := clampf(1.0 - dist * 4.2, 0.0, 1.0)
						sm.emission_energy_multiplier = (2.8 + 8.6 * wave * wave) * r
					else:
						sm.emission_energy_multiplier = 7.8 * r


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
	_qa_pose_frozen = false
	is_piloted_squad = false
	_sync_patstriker_cockpit_mount()
	auto_drive_ai_enabled = false
	_ai_combat_active = false
	lead_speed_mps = 0.0
	speed_kmh = 0.0
	_pending_combine_after_launch = false
	_pending_pilot_after_launch = false
	_pending_recall_after_split = false
	_pending_autodrive_after_launch = false
	_pending_autodrive_after_split = false
	_fx_root.visible = false
	_set_vtol_flare(false)
	_set_hq_steam_puffs(false)
	_tire_smoke_active = false
	for _ts in _tire_smoke_pool:
		_ts["active"] = false
		var _tn := _ts["node"] as MeshInstance3D
		if _tn != null and is_instance_valid(_tn):
			_tn.visible = false
	if _hq_amber_sill_root != null:
		_hq_amber_sill_root.visible = false
	_clear_ai_support_fx()
	if mecha != null and is_instance_valid(mecha):
		mecha.set_hq_flank_bay_open(0.0)
		mecha.set_crawler_bays_open(0.0, 0.0, 0.0, 0.0, 0.0)
		if mecha.hq_interior != null:
			mecha.hq_interior.set_b1_cinema_visible(false)
	_crwl_bay_open_cached = 0.0
	_hq_flank_open_cached = 0.0
	var is_crwl := (_get_active_base_mode() == LaunchMode.CRAWLER_5BAY)
	# Film-canon (`lfel_003/006`, `crwl_031`): #02 PatGyror stows twin blue rotor pods folded 90 deg vertical inside BOTH HQ B1 and Crawler Bay #02!
	_set_patgyror_rotor_fold(1.0)
	_set_all_vehicles_visible(true)
	_squad_root.visible = _b1_walk_visible and (not is_crwl)
	var base_yaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0
	for i in range(5):
		_door_open_01[i] = 0.0
		if i < _vehicles.size():
			var p := get_bay_park_world_pos(i)
			_vehicles[i].global_position = p
			_vehicles[i].rotation = Vector3(0.0, base_yaw, 0.0)
			_vehicles[i].scale = Vector3.ONE
			_veh_prev_pos[i] = p
	if not silent:
		state_changed.emit(state, get_state_short_label())


func snap_deployed_squad_qa(lead_world_pos: Vector3 = Vector3(0.0, 0.0, -44.0), lead_yaw: float = 0.0, doors_open: bool = true) -> void:
	## Deterministic QA helper: places all 5 wheeled DekaMachines outside on open Hub Plaza with DekaBase bays open!
	state = State.SQUAD_5_VEHICLES
	_squad_root.visible = true
	_set_vehicles_shadow_enabled(true)
	_fx_root.visible = false
	_set_vtol_flare(false)
	_set_hq_steam_puffs(false)
	_set_patgyror_rotor_fold(0.0)
	_apply_integrated_bay_doors(1.0 if doors_open else 0.0)
	for i in range(5):
		if i < _vehicles.size():
			var p := get_deployed_formation_pos(i, lead_world_pos, lead_yaw)
			_vehicles[i].global_position = p
			_vehicles[i].rotation = Vector3(0.0, lead_yaw, 0.0)
			_vehicles[i].scale = Vector3.ONE
			_veh_prev_pos[i] = p
	state_changed.emit(state, get_state_short_label())


func snap_5veh_lights_showcase_qa(night_mode: bool = true) -> void:
	## Deterministic QA helper: lines up all 5 separated DekaMachines (#01..#05) side-by-side on clean open apron
	## with ZERO vehicle overlap so every patolamp, headlight, floodlight, spoiler signal & taillight can be audited!
	state = State.SQUAD_5_VEHICLES
	_qa_pose_frozen = true
	_squad_root.visible = true
	_set_all_vehicles_visible(true)
	_set_vehicles_shadow_enabled(true)
	_fx_root.visible = false
	_set_vtol_flare(false)
	_set_hq_steam_puffs(false)
	_set_patgyror_rotor_fold(0.0)
	_set_patgyror_gear_retract(0.0)
	_apply_integrated_bay_doors(0.0)
	var line_poses := [
		Vector3(-25.0, 0.0, -70.0),  # #01 PatStriker (Red)
		Vector3(-12.5, 0.0, -68.0),  # #02 PatGyror (Blue VTOL parked on 4 wheels -> nose searchlight visible!)
		Vector3(  0.0, 0.0, -67.0),  # #03 PatRailer (Green 10-Wheeler Semi)
		Vector3( 12.5, 0.0, -68.0),  # #04 PatArmor (Yellow 6-Louver Floodlight Truck)
		Vector3( 25.0, 0.0, -70.0),  # #05 PatSignaler (Pink Egg Signal Cruiser)
	]
	for i in range(5):
		if i < _vehicles.size():
			_vehicles[i].global_position = line_poses[i]
			_vehicles[i].rotation = Vector3.ZERO
			_vehicles[i].scale = Vector3.ONE
			_veh_prev_pos[i] = line_poses[i]
	env_night_factor = 1.0 if night_mode else 0.0
	if _squad_police_rig != null:
		_squad_police_rig.step(0.016, 1.35, 0.0, env_night_factor, night_mode, true)
	state_changed.emit(state, get_state_short_label())


func snap_hq_flank_launch_qa() -> void:
	## QA Preset helper (`lfel_side_06.jpg`): opens HQ Sliding Flanks + pitch-black cavern w/ 8 blazing amber sill lights + Hero #01 emerging cleanly!
	state = State.SQUAD_5_VEHICLES
	_qa_pose_frozen = true
	launch_mode = LaunchMode.HQ_FLANK_B1
	_squad_root.visible = true
	_set_vehicles_shadow_enabled(true)
	_set_patgyror_rotor_fold(0.0)
	_apply_integrated_bay_doors(1.0, LaunchMode.HQ_FLANK_B1)
	_set_hq_steam_puffs(false, 0.0)
	var xf := _get_base_transform()
	var poses := [
		[Vector3(+26.0,  0.0, -28.0), deg_to_rad(-44.0)],  # #01 PatStriker HERO emerging cleanly right of unobstructed 8-amber-lamp cavern sill!
		[Vector3(+18.0, 42.0, -40.0), deg_to_rad(-28.0)],  # #02 PatGyror VTOL soaring high in PURE OPEN BLUE SKY right of HQ!
		[Vector3(+52.0,  0.0,  -8.0), deg_to_rad(-52.0)],  # #03 PatRailer advancing clean on far-left East tarmac (clear of sill!)
		[Vector3( +3.5,  0.0, -44.0), deg_to_rad(-12.0)],  # #04 PatArmor unobstructed nose, cleanly off cyan console ring & Arena fence!
		[Vector3(+44.5,  0.0, -24.5), deg_to_rad(-40.0)],  # #05 PatSignaler cleanly isolated in open tarmac pocket between #03 & #01 (>26m clear of Arena, below amber sill, above bottom HUD!)
	]
	for i in range(5):
		if i < _vehicles.size():
			_vehicles[i].global_position = xf * (poses[i][0] as Vector3)
			_vehicles[i].rotation = Vector3(0.0, float(poses[i][1]), 0.0)
			_veh_prev_pos[i] = _vehicles[i].global_position
	_set_vtol_flare(true, xf * Vector3(+18.0, 41.2, -40.0), 0.95)


func snap_crawler_clamshell_launch_qa(stage: String = "hero_all5") -> void:
	## QA Preset helper (`crwl_032` under-canopy OR `crwl_033` all-5 simultaneous breakout!):
	state = State.SQUAD_5_VEHICLES
	_qa_pose_frozen = true
	launch_mode = LaunchMode.CRAWLER_5BAY
	_squad_root.visible = true
	_set_vehicles_shadow_enabled(true)
	_apply_integrated_bay_doors(1.0, LaunchMode.CRAWLER_5BAY)
	var xf := _get_base_transform()
	var byaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0
	if stage == "under_canopy":
		# `crwl_032` 1:1 bilateral symmetry: #01 perched high atop Ramp '1', #04 (Left) & #05 (Right) framing symmetrically!
		_set_patgyror_rotor_fold(1.0)
		var p_uc := [
			[Vector3(  0.0, 3.85, -41.5), deg_to_rad(-10.6), 0.0],
			[Vector3(+22.0, 5.40, +22.1), 0.0, deg_to_rad(-25.0)],
			[Vector3(-22.0, 4.10, +21.5), 0.0, deg_to_rad(+72.0)],
			[Vector3(+11.2, 0.62, -33.8), deg_to_rad(-5.6), 0.0],
			[Vector3(-11.2, 0.62, -33.8), deg_to_rad(-5.6), 0.0],
		]
		for i in range(5):
			_vehicles[i].global_position = xf * (p_uc[i][0] as Vector3)
			_vehicles[i].rotation = Vector3(float(p_uc[i][1]), byaw + float(p_uc[i][2]), 0.0)
		_set_vtol_flare(true, xf * Vector3(+22.0, 5.4, +22.1), 0.75)
	else:
		# `crwl_033` + `crwl_034`: ALL 5 vehicles + BOTH Twin Green 4x4 Turrets 100% unobstructed simultaneously!
		_set_patgyror_rotor_fold(0.0)
		var p_h := [
			[Vector3(  0.0,  3.25, -44.8), deg_to_rad(-10.6), 0.0],
			[Vector3( +2.0, 47.00,  -6.0), deg_to_rad( -6.0), deg_to_rad(+14.0)],
			[Vector3(-39.5,  0.00, -34.5), 0.0,               deg_to_rad(+24.0)],
			[Vector3(+16.5,  0.00, -46.5), 0.0,               deg_to_rad(-14.0)],
			[Vector3(-16.5,  0.00, -46.5), 0.0,               deg_to_rad(+14.0)],
		]
		for i in range(5):
			_vehicles[i].global_position = xf * (p_h[i][0] as Vector3)
			_vehicles[i].rotation = Vector3(float(p_h[i][1]), byaw + float(p_h[i][2]), 0.0)
		_set_vtol_flare(true, xf * Vector3(+2.0, 46.2, -6.0), 0.90)


func snap_autodrive_squad_qa() -> void:
	## Deterministic QA helper: places all 5 vehicles mid-autonomous Megalo Boulevard patrol / Boss combat support!
	state = State.SQUAD_5_VEHICLES
	_qa_pose_frozen = false
	is_piloted_squad = false
	auto_drive_ai_enabled = true
	_ai_wp_idx = 1
	_squad_root.visible = true
	_set_vehicles_shadow_enabled(true)
	_fx_root.visible = false
	_set_hq_steam_puffs(false)
	_set_patgyror_rotor_fold(0.0)
	_apply_integrated_bay_doors(0.0)
	var lead_p := Vector3(0.0, 0.0, -124.0)
	var lead_y := deg_to_rad(-6.0)
	var qa_offs := [
		Vector3(  0.0,  0.0,   0.0),
		Vector3(+14.0, 21.5,  -8.0), # #02 PatGyror soaring on aerial VTOL overwatch w/ crisp unfolded gyro wings!
		Vector3(-13.5,  0.0, +11.5),
		Vector3(+20.0,  0.0, +16.5),
		Vector3(-21.5,  0.0, +15.5),
	]
	for i in range(5):
		if i < _vehicles.size():
			var p := lead_p + (qa_offs[i] as Vector3).rotated(Vector3.UP, lead_y)
			_vehicles[i].global_position = p
			_vehicles[i].rotation = Vector3(deg_to_rad(-4.0) if i == 1 else 0.0, lead_y, deg_to_rad(-6.0) if i == 1 else 0.0)
			_vehicles[i].scale = Vector3.ONE
			_veh_prev_pos[i] = p
	_set_vtol_flare(true, _vehicles[1].global_position + Vector3(0.0, 0.6, 0.0), 0.58)
	lead_speed_mps = 28.5
	speed_kmh = 102.6
	_ai_fire_cds = [0.0, 0.0, 0.0, 0.0, 0.0]
	state_changed.emit(state, get_state_short_label())


func snap_combined_qa() -> void:
	state = State.COMBINED_ROBO_45M
	_qa_pose_frozen = false
	is_piloted_squad = false
	formation_detached = false
	_sync_patstriker_cockpit_mount()
	auto_drive_ai_enabled = false
	_squad_root.visible = false
	_fx_root.visible = false
	_set_vtol_flare(false)
	_set_hq_steam_puffs(false)
	if _hq_amber_sill_root != null:
		_hq_amber_sill_root.visible = false
	_clear_ai_support_fx()
	_apply_integrated_bay_doors(0.0)
	state_changed.emit(state, get_state_short_label())


func _get_veh_col_rids() -> Array[RID]:
	if _veh_col_rids_cache.size() != _veh_b1_cols.size():
		_veh_col_rids_cache.clear()
		for bc in _veh_b1_cols:
			if is_instance_valid(bc):
				_veh_col_rids_cache.append(bc.get_rid())
	return _veh_col_rids_cache


func _get_reusable_ray_query(from_p: Vector3, to_p: Vector3, col_mask: int = 1) -> PhysicsRayQueryParameters3D:
	if _ray_query == null:
		_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.from = from_p
	_ray_query.to = to_p
	_ray_query.collision_mask = col_mask
	_ray_query.exclude = _get_veh_col_rids()
	return _ray_query


func _resolve_safe_3p_cam_pos(pivot_pos: Vector3, desired_pos: Vector3) -> Vector3:
	var out := desired_pos
	out.y = maxf(out.y, 0.75)
	if get_world_3d() != null and pivot_pos.distance_squared_to(out) > 0.25:
		var dss := get_world_3d().direct_space_state
		var hit := dss.intersect_ray(_get_reusable_ray_query(pivot_pos, out, 1))
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = hit["normal"]
			out = hp + hn * 0.65
			out.y = maxf(out.y, 0.75)
	return out


func _set_b1_vehicle_colliders_mask(mask: int) -> void:
	if mask == _veh_b1_col_mask:
		return
	_veh_b1_col_mask = mask
	for i in range(_veh_b1_cols.size()):
		if is_instance_valid(_veh_b1_cols[i]):
			_veh_b1_cols[i].collision_layer = 1 if ((mask & (1 << i)) != 0) else 0


func _set_b1_vehicle_colliders_active(on: bool) -> void:
	_set_b1_vehicle_colliders_mask(0b11111 if on else 0)


func set_observer_world_pos(obs_pos: Vector3, player_pos: Vector3 = Vector3(0.0, 9999.0, 0.0)) -> void:
	## Smart Visibility & B1 Walkable Sync (0 outdoor draw calls when sealed; live 5 solid vehicles when player walks into B1!):
	_observer_world_pos = obs_pos
	var in_hq_mode := (_get_active_base_mode() == LaunchMode.HQ_FLANK_B1)
	var hq_int := mecha.hq_interior if (mecha != null) else null
	var p_chk := player_pos if player_pos.y < 9000.0 else obs_pos
	var player_in_b1 := in_hq_mode and hq_int != null and (
		hq_int.is_player_in_b1_vault(obs_pos)
		or hq_int.is_player_approaching_b1(p_chk)
		or hq_int._b1_cinema_force_visible
	)
	_b1_walk_visible = player_in_b1
	var near_flank := in_hq_mode and obs_pos.distance_squared_to(CONTROL_CONSOLE_FLANK) < 2500.0
	_console_ring_near = near_flank
	for ci in _console_labels.size():
		var show_c := in_hq_mode and (obs_pos.distance_squared_to(_console_positions[ci]) < 576.0)
		if _console_labels[ci].visible != show_c:
			_console_labels[ci].visible = show_c
	if _squad_root == null:
		_set_b1_vehicle_colliders_active(false)
		return
	if state == State.DOCKED_IN_HANGAR:
		if player_in_b1:
			var need_sync := not _squad_root.visible
			for i in range(mini(5, _vehicles.size())):
				if not _vehicles[i].visible:
					need_sync = true
					break
			if need_sync:
				_squad_root.visible = true
				_set_all_vehicles_visible(true)
				_set_vehicles_shadow_enabled(false)
				_set_patgyror_rotor_fold(0.0)
				var xf := _get_base_transform()
				for i in range(5):
					if i < _vehicles.size():
						var p := xf * mecha.get_hq_b1_bay_local_pos(i)
						_vehicles[i].global_position = p
						_vehicles[i].rotation = Vector3.ZERO
						_veh_prev_pos[i] = p
			_set_b1_vehicle_colliders_active(true)
		else:
			if _squad_root.visible:
				_squad_root.visible = false
			_set_vehicles_shadow_enabled(false)
			_set_b1_vehicle_colliders_active(false)
	elif state == State.PATSTRIKER_01_SOLO:
		if not _squad_root.visible:
			_squad_root.visible = true
		# Keep #01 PatStriker outdoors on Plaza; whenever DekaRed descends into B1 Vault, show #02..#05 live & solid in Bays 2–5!
		var xf_solo := _get_base_transform()
		for i in range(_vehicles.size()):
			if i == 0:
				_vehicles[i].visible = true
			else:
				var want_v := player_in_b1
				if _vehicles[i].visible != want_v:
					_vehicles[i].visible = want_v
					if want_v and mecha != null:
						var pb := xf_solo * mecha.get_hq_b1_bay_local_pos(i)
						_vehicles[i].global_position = pb
						_vehicles[i].rotation = Vector3.ZERO
						_veh_prev_pos[i] = pb
		_set_vehicles_shadow_enabled(not player_in_b1 and not is_in_patstriker_cockpit_1p())
		var solo_col_mask := (0 if is_piloted_squad else 1) | (0b11110 if player_in_b1 else 0)
		_set_b1_vehicle_colliders_mask(solo_col_mask)
	elif state == State.COMBINED_ROBO_45M:
		if _squad_root.visible:
			_squad_root.visible = false
		_set_b1_vehicle_colliders_mask(0)
	else:
		if not _squad_root.visible:
			_squad_root.visible = true
		_set_vehicles_shadow_enabled(not player_in_b1)
		if state == State.SQUAD_5_VEHICLES:
			var sq_mask := 0
			for ci in range(_veh_b1_cols.size()):
				var piloted_unit := (ci == active_vehicle_idx and is_piloted_squad) or (ci == 1 and is_piloted_patgyror)
				if not piloted_unit:
					sq_mask |= (1 << ci)
			_set_b1_vehicle_colliders_mask(sq_mask)
		else:
			_set_b1_vehicle_colliders_mask(0)


func get_active_vehicle_pos() -> Vector3:
	var idx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1)
	if idx >= 0 and idx < _vehicles.size():
		return _vehicles[idx].global_position
	return _get_base_transform() * Vector3(0.0, 0.0, -44.0)


func get_active_vehicle_yaw() -> float:
	var idx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1)
	if idx >= 0 and idx < _vehicles.size():
		return _vehicles[idx].rotation.y
	return mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0


func get_lead_vehicle_pos() -> Vector3:
	if is_piloted_squad and active_vehicle_idx >= 0 and active_vehicle_idx < _vehicles.size():
		return _vehicles[active_vehicle_idx].global_position
	if not _vehicles.is_empty():
		return _vehicles[0].global_position
	return _get_base_transform() * Vector3(0.0, 0.0, -44.0)


func get_lead_vehicle_yaw() -> float:
	if is_piloted_squad and active_vehicle_idx >= 0 and active_vehicle_idx < _vehicles.size():
		return _vehicles[active_vehicle_idx].rotation.y
	if not _vehicles.is_empty():
		return _vehicles[0].rotation.y
	return mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0


func get_patgyror_pos() -> Vector3:
	if _vehicles.size() > 1 and is_instance_valid(_vehicles[1]):
		return _vehicles[1].global_position
	return get_lead_vehicle_pos() + Vector3(12.5, 16.0, 11.0)


func get_patgyror_yaw() -> float:
	if _vehicles.size() > 1 and is_instance_valid(_vehicles[1]):
		return _vehicles[1].rotation.y
	return get_lead_vehicle_yaw()


func get_patgyror_lock_world_pos() -> Vector3:
	if is_instance_valid(_pg_lock_target) and _pg_lock_target.get("is_ko") != true and _pg_lock_target.get("entity_enabled") != false:
		return _pg_lock_target.global_position + Vector3(0.0, 38.0 if _pg_lock_is_giant else 1.4, 0.0)
	return Vector3.ZERO


func request_launch_and_pilot_patgyror() -> bool:
	## One-key [6] instant takeoff helper: opens hangar & launches 5 vehicles, then transitions cleanly into flying #02 Pat Gyror!
	if state == State.SQUAD_5_VEHICLES:
		return true
	_pending_pilot_patgyror_after_launch = true
	return request_open_hangar_and_launch(false, false, false, false)


func request_split_and_pilot_patgyror(robo_world_pos: Vector3, robo_world_yaw: float) -> bool:
	_pending_pilot_patgyror_after_split = true
	return request_split_from_robo(robo_world_pos, robo_world_yaw, false, false, false)


func get_vehicle_world_positions() -> Array[Vector3]:
	var res: Array[Vector3] = []
	for v in _vehicles:
		res.append(v.global_position)
	return res


func is_player_near_control_console(p: Vector3) -> bool:
	if _get_active_base_mode() != LaunchMode.HQ_FLANK_B1:
		return false
	return p.distance_to(CONTROL_CONSOLE_FLANK) < 4.5


func request_launch_and_pilot_vehicle(veh_idx: int) -> bool:
	var idx := clampi(veh_idx, 0, 4)
	_pending_pilot_vehicle_idx = idx
	if idx == 1:
		return request_launch_and_pilot_patgyror()
	if state == State.SQUAD_5_VEHICLES:
		active_vehicle_idx = idx
		return true
	return request_open_hangar_and_launch(true, false, false, false)


func request_split_and_pilot_vehicle(veh_idx: int, robo_world_pos: Vector3, robo_world_yaw: float) -> bool:
	var idx := clampi(veh_idx, 0, 4)
	_pending_pilot_vehicle_idx = idx
	if idx == 1:
		return request_split_and_pilot_patgyror(robo_world_pos, robo_world_yaw)
	return request_split_from_robo(robo_world_pos, robo_world_yaw, true, false, false)


func deploy_5squad_instant_plaza(lead_idx: int = 0, detached: bool = false, lead_world_pos: Vector3 = Vector3(0.0, 0.0, -64.0), lead_yaw: float = 0.0) -> void:
	## Instant clean 5-Vehicle deployment onto HQ Front Boulevard (used by Role Hub '5 Xe' preset & switching from Solo #01 to #02–#05!).
	if _vehicles.is_empty():
		return
	state = State.SQUAD_5_VEHICLES
	_qa_pose_frozen = false
	auto_drive_ai_enabled = false
	_ai_combat_active = false
	active_vehicle_idx = clampi(lead_idx, 0, 4)
	formation_detached = detached
	_squad_root.visible = true
	_fx_root.visible = false
	_set_all_vehicles_visible(true)
	_set_vehicles_shadow_enabled(true)
	_set_patgyror_rotor_fold(0.0)
	_set_patgyror_gear_retract(0.0)
	_apply_integrated_bay_doors(0.0)
	for i in range(mini(5, _vehicles.size())):
		var p: Vector3 = _clamp_safe_ground_phys(i, get_deployed_formation_pos(i, lead_world_pos, lead_yaw), lead_world_pos)["pos"]
		_vehicles[i].global_position = p
		_vehicles[i].rotation = Vector3(0.0, lead_yaw, 0.0)
		_vehicles[i].scale = Vector3.ONE
		_veh_prev_pos[i] = p
	_reset_vehicle_suspension(-1)
	for _it in range(2):
		_resolve_squad_pairwise_and_world_collisions(0.016, [0, 1, 2, 3, 4])
	for i in range(mini(5, _vehicles.size())):
		_veh_vel[i] = Vector3.ZERO
		_veh_yaw_vel[i] = 0.0
		_veh_prev_pos[i] = _vehicles[i].global_position
	lead_speed_mps = 0.0
	speed_kmh = 0.0
	state_changed.emit(state, get_state_short_label())


func promote_solo_to_5squad(select_idx: int = 0) -> void:
	## Cleanly brings out the remaining 4 DekaMachines alongside #01 PatStriker when switching from Solo #01 to #02–#05 or detaching!
	if _vehicles.is_empty():
		return
	var lead_p := _vehicles[0].global_position
	var lead_y := _vehicles[0].rotation.y
	state = State.SQUAD_5_VEHICLES
	_set_all_vehicles_visible(true)
	_set_vehicles_shadow_enabled(true)
	_set_patgyror_rotor_fold(0.0)
	for i in range(1, mini(5, _vehicles.size())):
		var p: Vector3 = _clamp_safe_ground_phys(i, get_deployed_formation_pos(i, lead_p, lead_y), lead_p)["pos"]
		_vehicles[i].global_position = p
		_vehicles[i].rotation = Vector3(0.0, lead_y, 0.0)
		_vehicles[i].scale = Vector3.ONE
		_reset_vehicle_suspension(i)
		_veh_prev_pos[i] = p
	for _it in range(2):
		_resolve_squad_pairwise_and_world_collisions(0.016, [0, 1, 2, 3, 4])
	for i in range(1, mini(5, _vehicles.size())):
		_veh_vel[i] = Vector3.ZERO
		_veh_yaw_vel[i] = 0.0
		_veh_prev_pos[i] = _vehicles[i].global_position
	active_vehicle_idx = clampi(select_idx, 0, 4)
	state_changed.emit(state, get_state_short_label())


func teleport_squad_to(world_pos: Vector3) -> void:
	## Cleanly relocates the active vehicle (and escorting V-formation vehicles) on Tactical Map fast-travel with zero residual velocity or overlap!
	if _vehicles.is_empty():
		return
	var lead_idx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1) if state == State.SQUAD_5_VEHICLES else 0
	var lead_v: Node3D = _vehicles[lead_idx]
	var lead_y := lead_v.rotation.y
	var safe_lead: Vector3 = _clamp_safe_ground_phys(lead_idx, Vector3(world_pos.x, 0.0, world_pos.z), Vector3(world_pos.x, 0.0, world_pos.z))["pos"]
	lead_v.global_position = safe_lead
	_reset_vehicle_suspension(lead_idx)
	if lead_idx < _veh_prev_pos.size():
		_veh_prev_pos[lead_idx] = safe_lead
	lead_speed_mps = 0.0
	_veh_prev_speed = 0.0
	speed_kmh = 0.0
	if state == State.SQUAD_5_VEHICLES and not formation_detached:
		var slot_k := 1
		for i in range(mini(5, _vehicles.size())):
			if i == lead_idx:
				continue
			var fp: Vector3 = _clamp_safe_ground_phys(i, get_deployed_formation_pos(slot_k, safe_lead, lead_y), safe_lead)["pos"]
			slot_k += 1
			_vehicles[i].global_position = fp
			_vehicles[i].rotation = Vector3(0.0, lead_y, 0.0)
			_reset_vehicle_suspension(i)
			if i < _veh_prev_pos.size():
				_veh_prev_pos[i] = fp
		for _it in range(2):
			_resolve_squad_pairwise_and_world_collisions(0.016, [0, 1, 2, 3, 4])
		for i in range(mini(5, _vehicles.size())):
			_veh_vel[i] = Vector3.ZERO
			_veh_yaw_vel[i] = 0.0
			if i < _veh_prev_pos.size():
				_veh_prev_pos[i] = _vehicles[i].global_position


func toggle_formation_detached() -> bool:
	if state == State.PATSTRIKER_01_SOLO:
		promote_solo_to_5squad(0)
		_sync_patstriker_cockpit_mount()
	formation_detached = not formation_detached
	if sfx != null:
		sfx.play_sfx("hq_cockpit_chime" if formation_detached else "hq_radar_ping", -3.0, 0.0, 1.12 if formation_detached else 0.96)
	var cur_lbl: String = str(VEHICLE_SPECS[clampi(active_vehicle_idx, 0, 4)]["short"])
	if formation_detached:
		voice_line_triggered.emit(
			"TÁCH RỜI ĐỘI HÌNH 5 XE · LÁI ĐỘC LẬP!",
			"Đã TÁCH RỜI! Bạn đang lái độc lập %s · 4 xe còn lại đứng tách biệt tại chỗ — bấm [6/7/8/9/0] hoặc click thanh trên để nhảy sang lái từng xe!" % cur_lbl,
			4.8
		)
	else:
		voice_line_triggered.emit(
			"GOM ĐỘI HÌNH CHỮ V · 5 XE DEKAMACHINE!",
			"Đã GOM ĐỘI HÌNH! 4 xe còn lại sẽ tự động bám đội hình chữ V hộ tống quanh %s!" % cur_lbl,
			4.2
		)
	state_changed.emit(state, get_state_short_label())
	return formation_detached


func get_nearest_deployed_vehicle_idx(p: Vector3) -> int:
	if state == State.PATSTRIKER_01_SOLO:
		return 0 if is_player_near_patstriker_01(p) else -1
	if state != State.SQUAD_5_VEHICLES:
		return -1
	var best_i := -1
	var best_d := 11.5
	for i in range(_vehicles.size()):
		if absf(p.y - _vehicles[i].global_position.y) > 5.0:
			continue
		var d := Vector2(p.x - _vehicles[i].global_position.x, p.z - _vehicles[i].global_position.z).length()
		if d < best_d:
			best_d = d
			best_i = i
	return best_i


func is_player_near_deployed_vehicle(p: Vector3) -> bool:
	return get_nearest_deployed_vehicle_idx(p) >= 0


func cycle_ground_vehicle() -> int:
	## Cycles ground vehicle seamlessly: #01 PatStriker -> #03 PatRailer -> #04 PatArmor -> #05 PatSignaler -> #01!
	if state == State.PATSTRIKER_01_SOLO:
		promote_solo_to_5squad(2)
	if state != State.SQUAD_5_VEHICLES:
		return clampi(active_vehicle_idx, 0, 4)
	var pos := GROUND_CYCLE.find(active_vehicle_idx)
	var next_idx: int = GROUND_CYCLE[(pos + 1) % GROUND_CYCLE.size()]
	set_squad_piloted(true, false, next_idx)
	var sp: Dictionary = VEHICLE_SPECS[next_idx]
	_sq_clip_label = "Đang Lái %s (%s)" % [str(sp["short"]), str(sp["pilot"])]
	if sfx != null:
		sfx.play_sfx("hq_cockpit_chime", -2.8, 0.0, 1.04 + float(next_idx) * 0.04)
	voice_line_triggered.emit(
		"%s · %s" % [str(sp["short"]), str(sp["pilot"])],
		"ĐÃ CHUYỂN LÁI %s! [LMB] %s · [Q] %s · [F] %s · [T] %s · [R] %s · [X] Tách Đội!" % [
			str(sp["short"]), str(sp["weapon"]), str(sp["special"]),
			str(sp["f_name"]), str(sp["t_name"]), str(sp["r_name"])
		],
		4.6
	)
	state_changed.emit(state, get_state_short_label())
	return next_idx


func is_player_near_patstriker_01(p: Vector3) -> bool:
	## True when DekaRed (or Commander) walks close to #01 PatStriker outdoors (Solo Plaza or 5-Squad street)!
	if _vehicles.is_empty():
		return false
	if state == State.PATSTRIKER_01_SOLO or state == State.SQUAD_5_VEHICLES:
		var v0 := _vehicles[0]
		return absf(p.y - v0.global_position.y) < 4.5 and Vector2(p.x - v0.global_position.x, p.z - v0.global_position.z).length() < 12.2
	return false


func get_b1_nearest_bay_info(p: Vector3) -> Dictionary:
	## Deep B1 Walk-Up Inspection: identifies which of the 5 parked DekaMachines (#01..#05) the player is standing beside in B1!
	if not _b1_walk_visible or p.y > -2.0 or mecha == null:
		return {}
	if state != State.DOCKED_IN_HANGAR and state != State.PATSTRIKER_01_SOLO:
		return {}
	const BAY_META := [
		{"unit": "#01 PATSTRIKER", "pilot": "DEKARED #01",    "role": "Xe Tuần Tra 6 Bánh · Thân & Đầu Dekaranger Robo (45m) · 500 km/h"},
		{"unit": "#02 PAT GYROR",  "pilot": "DEKABLUE #02",   "role": "Chiến Đấu Cơ VTOL Cánh Quạt Kép · Chân Trái & Gyro Wapper · Mach 3.2"},
		{"unit": "#03 PAT RAILER", "pilot": "DEKAGREEN #03",  "role": "Xe Bọc Thép Pháo Hạng Nặng · Chân Phải & Bệ Đỡ Judgment Sword"},
		{"unit": "#04 PAT ARMOR",  "pilot": "DEKAYELLOW #04", "role": "Xe Tác Chiến Chiếu Sáng Flash · Tay Phải & Khiên Phản Quang"},
		{"unit": "#05 PAT SIGNALER","pilot": "DEKAPINK #05",  "role": "Xe Chỉ Huy Tín Hiệu S.P.D. · Tay Trái & Signal Cannon"},
	]
	var xf := _get_base_transform()
	var best_idx := -1
	var best_d := 8.8
	for i in range(5):
		var bp := xf * mecha.get_hq_b1_bay_local_pos(i)
		var d := Vector2(p.x - bp.x, p.z - bp.z).length()
		if d < best_d:
			best_d = d
			best_idx = i
	if best_idx < 0:
		return {}
	var parked_here := (state == State.DOCKED_IN_HANGAR) or (best_idx > 0)
	var m: Dictionary = BAY_META[best_idx]
	return {
		"bay_idx": best_idx,
		"unit": m["unit"],
		"pilot": m["pilot"],
		"role": m["role"],
		"parked_in_b1": parked_here,
		"dist": best_d,
	}


func recall_patstriker_solo_to_b1() -> void:
	## Snaps #01 PatStriker from outdoor Plaza right back into B1 Bay #1 so all 5 DekaMachines stand together side-by-side!
	if state != State.PATSTRIKER_01_SOLO:
		return
	_snap_docked_in_hangar(false)
	_b1_inspect_bay_idx = 0
	_b1_inspect_flash_t = 3.2
	if mecha != null and mecha.hq_interior != null and mecha.hq_interior.has_method("pulse_b1_bay_gantry"):
		mecha.hq_interior.pulse_b1_bay_gantry(0)
	if sfx != null:
		sfx.play_sfx("hq_door_servo", -2.5, 0.02, 0.94)
		sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0, 1.15)


func inspect_b1_bay_vehicle(bay_idx: int) -> Dictionary:
	## Runs a live S.P.D. pre-launch system check on B1 Bay #01..#05 (gantry clamp cycle + ruby strobe flash + telemetry!)
	var idx := clampi(bay_idx, 0, 4)
	_b1_inspect_bay_idx = idx
	_b1_inspect_flash_t = 3.6
	if mecha != null and mecha.hq_interior != null and mecha.hq_interior.has_method("pulse_b1_bay_gantry"):
		mecha.hq_interior.pulse_b1_bay_gantry(idx)
	if sfx != null:
		sfx.play_sfx("hq_cockpit_chime", -3.0, 0.0, 1.04 + float(idx) * 0.04)
		sfx.play_mecha_sfx("mecha_hydraulic", -5.0, 0.03, 1.08)
	const TELEM := [
		["BAY #01 · PATSTRIKER #01 (DEKARED)", "Động cơ tuabin 6 bánh S.P.D. 100% · Chế độ Solo & Dẫn Đội sẵn sàng! Bấm [E] lên lái hoặc [5] Phóng Cả 5 Xe!"],
		["BAY #02 · PAT GYROR #02 (DEKABLUE)", "Cánh quạt VTOL kép + 6 Tên Lửa Pat-Missile + Gyro Wapper 100%! Bấm [E / 7] Cất cánh bay ngay!"],
		["BAY #03 · PAT RAILER #03 (DEKAGREEN)", "Hệ thống treo bọc thép + Pháo Railer & Judgment Sword đạt 100%! Bấm [5] Phóng 5 Xe hoặc [Backspace / Shift+C] Hợp Thể 45M!"],
		["BAY #04 · PAT ARMOR #04 (DEKAYELLOW)", "Đèn pha Flash cường độ cao + Giáp bảo vệ tay phải 100%! Đã nháy kiểm tra còi đèn — [5] Xuất Kích · [Backspace / Shift+C] Gattai 45M!"],
		["BAY #05 · PAT SIGNALER #05 (DEKAPINK)", "Cụm đèn tín hiệu chỉ huy + Đại Pháo Signal Cannon 100%! Đã kích hoạt xung kiểm tra — [5] Xuất Kích · [Backspace / Shift+C] Gattai 45M!"],
	]
	return {"title": TELEM[idx][0], "body": TELEM[idx][1]}


func park_patstriker_solo_on_plaza(world_pos: Vector3 = PATSTRIKER_PLAZA_PARK_POS, world_yaw: float = 0.0, silent: bool = true) -> void:
	## Parks ONLY #01 PatStriker outside on HQ Front Plaza ready for DekaRed #01 to walk up, press [E], and drive off!
	if _vehicles.is_empty():
		return
	if state != State.DOCKED_IN_HANGAR and state != State.PATSTRIKER_01_SOLO:
		return
	state = State.PATSTRIKER_01_SOLO
	_qa_pose_frozen = false
	auto_drive_ai_enabled = false
	_ai_combat_active = false
	_squad_root.visible = true
	for i in range(_vehicles.size()):
		_vehicles[i].visible = (i == 0)
	_vehicles[0].global_position = Vector3(world_pos.x, 0.0, world_pos.z)
	_vehicles[0].rotation = Vector3(0.0, world_yaw, 0.0)
	_vehicles[0].scale = Vector3.ONE
	_veh_prev_pos[0] = _vehicles[0].global_position
	_v1_prev_yaw = world_yaw
	lead_speed_mps = 0.0
	speed_kmh = 0.0
	_set_vehicles_shadow_enabled(true)
	if not silent:
		state_changed.emit(state, get_state_short_label())


func is_in_patstriker_cockpit_1p() -> bool:
	return is_piloted_squad and is_first_person and _cockpit_mounted_on_car and patstriker_cockpit != null and patstriker_cockpit.cockpit_active


func toggle_patstriker_cockpit_subcam() -> String:
	if not is_in_patstriker_cockpit_1p():
		return ""
	patstriker_cockpit.toggle_cam_mode()
	_activate_camera()
	var lbl := patstriker_cockpit.get_cam_mode_label()
	if sfx != null:
		sfx.play_sfx("hq_console_beep", -4.0, 0.0, 1.12)
	voice_line_triggered.emit("BUỒNG LÁI PATSTRIKER #01", "Đã chuyển góc buồng lái: %s! ([C] Đổi 3 Góc · [Z/B] Đèn Chớp · [V] 3P · [E] Xuống Xe)" % lbl, 3.2)
	return lbl


func toggle_patstriker_cockpit_strobe() -> bool:
	var next_on := not (alert_active or (patstriker_cockpit != null and patstriker_cockpit.cockpit_strobes_on))
	alert_active = next_on
	if patstriker_cockpit != null and _cockpit_mounted_on_car:
		patstriker_cockpit.set_cockpit_strobe(next_on, true)
	if sfx != null:
		sfx.play_sfx("spd_siren" if next_on else "hq_console_beep", -3.2, 0.0, 1.08 if next_on else 0.92)
	return next_on


func _sq_damage_mult(tgt: Node3D) -> float:
	if _sq_mark_t > 0.0 and is_instance_valid(_sq_mark_target) and tgt == _sq_mark_target:
		return 1.35 if active_vehicle_idx == 3 else 1.25
	return 1.0


func trigger_patstriker_nose_blaster() -> void:
	## [LMB] while driving ANY ground DekaMachine (#01/#03/#04/#05): fires vehicle-calibrated plasma cannons + cockpit recoil on #01!
	if not is_piloted_squad or _vehicles.is_empty() or _v1_blaster_cd > 0.0:
		return
	var vidx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1)
	var sp: Dictionary = VEHICLE_SPECS[vidx]
	_v1_blaster_cd = float(sp["fire_cd"])
	_v1_blaster_side = 1 - _v1_blaster_side
	var v0 := _vehicles[vidx]
	var fwd := -v0.global_transform.basis.z
	var side_x := -float(sp["muzzle_x"]) if _v1_blaster_side == 0 else float(sp["muzzle_x"])
	var muzzle := v0.global_transform * Vector3(side_x, float(sp["muzzle_y"]), float(sp["muzzle_z"]))
	_scan_ai_hostile_target()
	var aim_pt := muzzle + fwd * 155.0
	if is_instance_valid(_ai_cached_target) and _ai_cached_target.get("is_ko") != true and _ai_cached_target.get("entity_enabled") != false:
		var tp := _ai_cached_target.global_position + Vector3(0.0, 28.0 if _ai_cached_target_giant else 1.35, 0.0)
		var to_t := (tp - muzzle).normalized()
		if to_t.dot(fwd) > 0.45 and muzzle.distance_to(tp) < 250.0:
			aim_pt = tp
	var base_dmg := 98.0 if vidx == 2 else (78.0 if vidx == 3 else (58.0 if vidx == 4 else 72.0))
	var mult := _sq_damage_mult(_ai_cached_target)
	_spawn_ai_support_bolt(vidx, muzzle, aim_pt, base_dmg * mult, 185.0 if vidx == 4 else 160.0, "%s · %s!" % [str(sp["short"]), str(sp["weapon"])], true)
	if vidx == 2:
		var muz2 := v0.global_transform * Vector3(-side_x, float(sp["muzzle_y"]), float(sp["muzzle_z"]))
		_spawn_ai_support_bolt(vidx, muz2, aim_pt, base_dmg * 0.72 * mult, 152.0, "#03 PATRAILER SONG PHÁO!", true)
	if is_in_patstriker_cockpit_1p():
		patstriker_cockpit.trigger_combat_impulse("cannon_shot", 0.45)


func trigger_active_vehicle_special_q() -> void:
	## [Q] Canon Special Skill tailored to the active ground vehicle (#01/#03/#04/#05)!
	if not is_piloted_squad or _vehicles.is_empty() or _veh_special_cd > 0.0:
		return
	var vidx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1)
	var sp: Dictionary = VEHICLE_SPECS[vidx]
	var v0 := _vehicles[vidx]
	var fwd := -v0.global_transform.basis.z
	_scan_ai_hostile_target()
	var aim_pt := v0.global_position + Vector3(0.0, 4.0, 0.0) + fwd * 150.0
	if is_instance_valid(_ai_cached_target) and _ai_cached_target.get("is_ko") != true and _ai_cached_target.get("entity_enabled") != false:
		var tp := _ai_cached_target.global_position + Vector3(0.0, 30.0 if _ai_cached_target_giant else 1.4, 0.0)
		if (tp - v0.global_position).normalized().dot(fwd) > 0.30 and v0.global_position.distance_to(tp) < 260.0:
			aim_pt = tp
	var mult := _sq_damage_mult(_ai_cached_target)
	_veh_special_cd = float(sp.get("q_max", 4.0))
	if vidx == 0:
		# #01 PatStriker — 4-Bolt Striker Heavy Rail Burst!
		for bi in range(4):
			var lx := -2.1 if (bi % 2 == 0) else 2.1
			var ly := 1.65 + float(bi / 2) * 0.55
			_spawn_ai_support_bolt(0, v0.global_transform * Vector3(lx, ly, -5.8), aim_pt + Vector3(float(bi - 1.5) * 1.4, 0.0, 0.0), 88.0 * mult, 195.0, "#01 STRIKER RAIL 4×!", true)
		_spawn_ai_impact_ring(v0.global_transform * Vector3(0.0, 1.8, -6.2), 9.0)
		sq_gauge = minf(100.0, sq_gauge + 14.0)
		_sq_clip_label = "STRIKER RAIL 4× KHAI HỎA!"
		if is_in_patstriker_cockpit_1p():
			patstriker_cockpit.trigger_combat_impulse("cannon_shot", 0.72)
		voice_line_triggered.emit("DEKARED #01 · STRIKER RAIL 4×!", "KHAI HỎA LOẠT 4 TIA ĐẠI BÁC TRUY KÍCH PATSTRIKER! (+14% GAUGE)", 3.2)
	elif vidx == 2:
		# #03 PatRailer — 6-Bolt Rear Container Signal Pod Salvo!
		for bi in range(6):
			var lx := float(bi - 2.5) * 1.05
			_spawn_ai_support_bolt(2, v0.global_transform * Vector3(lx, 3.85, +1.5), aim_pt + Vector3(float(bi - 2.5) * 2.2, 1.5, 0.0), 95.0 * mult, 168.0, "#03 PATRAILER CONTAINER SALVO!", true)
		_spawn_ai_impact_ring(v0.global_transform * Vector3(0.0, 4.0, +1.5), 14.0)
		ground_quake_impulse.emit(v0.global_position, 0.50)
		sq_gauge = minf(100.0, sq_gauge + 18.0)
		if sfx != null:
			sfx.play_mecha_sfx("mecha_missile_launch", -2.5, 0.04, 1.05)
		_sq_clip_label = "6 ĐẠN CONTAINER #03!"
		voice_line_triggered.emit("DEKAGREEN #03 · CONTAINER SALVO!", "MỞ KHOANG SAU PATRAILER #03 — PHÓNG 6 ĐẠN PHÁO HẠNG NẶNG!! (+18% GAUGE)", 3.5)
	elif vidx == 3:
		# #04 PatArmor — 120m High-Beam Flashbang Stun (4-arg apply_hit + real 120m Floodlight Cone!)
		_searchlight_source_veh_idx = 3
		_pg_flash_beam_t = 1.85
		_spawn_ai_support_bolt(3, v0.global_transform * Vector3(-2.1, 2.5, -5.5), aim_pt, 85.0 * mult, 180.0, "#04 PATARMOR FLASH!", true)
		_spawn_ai_support_bolt(3, v0.global_transform * Vector3(+2.1, 2.5, -5.5), aim_pt, 85.0 * mult, 180.0, "#04 PATARMOR FLASH!", true)
		if get_tree() != null:
			for grp in ["training_dummies", "alienizer_enemies"]:
				for n in get_tree().get_nodes_in_group(grp):
					if is_instance_valid(n) and n is Node3D and n.get("is_ko") != true and n.get("entity_enabled") != false:
						var nd := n as Node3D
						var to_n := nd.global_position - v0.global_position
						if to_n.length() < 165.0 and fwd.dot(to_n.normalized()) > 0.30 and n.has_method("apply_hit"):
							var is_big: bool = (nd is TrainingDummy and (nd as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
							nd.apply_hit(145.0 * mult, nd.global_position + Vector3(0.0, 26.0 if is_big else 1.4, 0.0), fwd, "#04 PATARMOR FLASHBANG STUN!")
		_spawn_ai_impact_ring(v0.global_transform * Vector3(0.0, 2.4, -6.2), 18.0)
		sq_gauge = minf(100.0, sq_gauge + 18.0)
		if sfx != null:
			sfx.play_mecha_sfx("tf_robo_visor_eye_glint", -1.5, 0.0, 1.12)
		_sq_clip_label = "PATARMOR FLASHBANG 120M!"
		voice_line_triggered.emit("DEKAYELLOW #04 · PATARMOR FLASH!!", "ĐÈN PHA CAO ÁP PATARMOR 120M — LÀM CHOÁNG QUÁI VẬT & CẮT ĐÒN BOSS!! (+18% GAUGE)", 3.6)
	elif vidx == 4:
		# #05 PatSignaler — Giant STOP! Arrest Beam (reuses zero-alloc Energy Handcuff Binding Rings!)
		_wapper_source_veh_idx = 4
		_pg_wapper_t = 3.9
		_pg_wapper_target = _ai_cached_target
		_pg_wapper_is_giant = _ai_cached_target_giant
		if is_instance_valid(_ai_cached_target) and _ai_cached_target.get("is_ko") != true:
			var dir := (aim_pt - v0.global_position).normalized()
			if _ai_cached_target.has_method("apply_hit"):
				_ai_cached_target.apply_hit(260.0 * mult, aim_pt, dir, "#05 PATSIGNALER STOP ARREST BEAM!")
			_spawn_ai_impact_ring(aim_pt, 20.0 if _ai_cached_target_giant else 6.5)
		sq_gauge = minf(100.0, sq_gauge + 20.0)
		if sfx != null:
			sfx.play_mecha_sfx("mecha_knee_laser", -1.8, 0.0, 1.18)
			sfx.play_mecha_sfx("transform_lock_clank", -1.5, 0.0, 1.08)
		_sq_clip_label = "PATSIGNALER · STOP ARREST BEAM!"
		voice_line_triggered.emit("DEKAPINK #05 · STOP! ARREST BEAM!!", "BẮN VÒNG TÍN HIỆU STOP KHỔNG LỒ!! KHÓA CHẶT & LÀM CHOÁNG MỤC TIÊU! (+20% GAUGE)", 3.6)
	if sfx != null:
		sfx.play_sfx("hq_radar_ping", -3.0, 0.0, 1.15)


func trigger_ground_skill_f() -> void:
	## [F] Tactical Mobility / Shockwave / Weak-Point Mark tailored per ground vehicle (#01/#03/#04/#05)!
	if not is_piloted_squad or _vehicles.is_empty() or _sq_f_cd > 0.0:
		return
	var vidx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1)
	var sp: Dictionary = VEHICLE_SPECS[vidx]
	_sq_f_cd = float(sp.get("f_max", 5.5))
	var v := _vehicles[vidx]
	var fwd := -v.global_transform.basis.z
	_scan_ai_hostile_target()

	if vidx == 0 or vidx == 2:
		var is_heavy := (vidx == 2)
		_sq_ram_t = 0.85 if is_heavy else 0.65
		lead_speed_mps = maxf(lead_speed_mps + (22.0 if is_heavy else 26.0), 42.0 if is_heavy else 54.0)
		var ram_r := 36.0 if is_heavy else 26.0
		var ram_dmg := 240.0 if is_heavy else 165.0
		if get_tree() != null:
			for grp in ["training_dummies", "alienizer_enemies"]:
				for n in get_tree().get_nodes_in_group(grp):
					if is_instance_valid(n) and n is Node3D and n.get("is_ko") != true and n.get("entity_enabled") != false:
						var nd := n as Node3D
						if nd.global_position.distance_to(v.global_position) < ram_r and nd.has_method("apply_hit"):
							var is_big: bool = (nd is TrainingDummy and (nd as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
							nd.apply_hit(ram_dmg * _sq_damage_mult(nd), nd.global_position + Vector3(0.0, 22.0 if is_big else 1.2, 0.0), fwd, "#03 HÚC ĐỊA CHẤN BỌC THÉP!" if is_heavy else "#01 TURBO RAM XUNG KÍCH!")
		_spawn_ai_impact_ring(v.global_position + Vector3(0.0, 1.2, 0.0), ram_r * 0.65)
		ground_quake_impulse.emit(v.global_position, 0.95 if is_heavy else 0.55)
		sq_gauge = minf(100.0, sq_gauge + 16.0)
		if sfx != null:
			sfx.play_mecha_sfx("tf_ignition_boom", -2.5, 0.0, 0.88 if is_heavy else 1.18)
		_sq_clip_label = "HÚC ĐỊA CHẤN BỌC THÉP!" if is_heavy else "TURBO INTERCEPTOR RAM!"
		voice_line_triggered.emit(
			"DEKAGREEN #03 · SEISMIC RAM!!" if is_heavy else "DEKARED #01 · TURBO RAM!!",
			"TĂNG TỐC HÚC ĐỊA CHẤN BỌC THÉP 240 DMG PHÁ ĐỘI HÌNH ĐỊCH!!" if is_heavy else "BỨT TỐC TURBO INTERCEPTOR RAM 195 KM/H XUNG KÍCH!!",
			3.4
		)
	elif vidx == 3:
		_searchlight_source_veh_idx = 3
		_pg_flash_beam_t = 1.65
		_sq_mark_t = 8.0
		_sq_mark_target = _ai_cached_target
		_spawn_ai_impact_ring(v.global_transform * Vector3(0.0, 2.2, -5.8), 15.0)
		sq_gauge = minf(100.0, sq_gauge + 15.0)
		if sfx != null:
			sfx.play_sfx("hq_radar_ping", -1.5, 0.0, 1.14)
		_sq_clip_label = "ĐÁNH DẤU ĐIỂM YẾU +35% (8s)!"
		voice_line_triggered.emit("DEKAYELLOW #04 · WEAK-POINT LOCK", "ĐÈN PHA CHIẾN THUẬT PATARMOR ĐÁNH DẤU ĐIỂM YẾU! TẤT CẢ HỎA LỰC ĐỘI +35% SÁT THƯƠNG TRONG 8 GIÂY!", 3.6)
	else:
		_sq_ram_t = 0.60
		lead_speed_mps = maxf(lead_speed_mps + 18.0, 48.0)
		if get_tree() != null:
			for grp in ["training_dummies", "alienizer_enemies"]:
				for n in get_tree().get_nodes_in_group(grp):
					if is_instance_valid(n) and n is Node3D and n.get("is_ko") != true and n.get("entity_enabled") != false:
						var nd := n as Node3D
						if nd.global_position.distance_to(v.global_position) < 42.0 and nd.has_method("apply_hit"):
							var push_d := (nd.global_position - v.global_position).normalized()
							nd.apply_hit(140.0 * _sq_damage_mult(nd), nd.global_position + Vector3(0.0, 1.4, 0.0), push_d, "#05 SONIC SIREN OVERDRIVE 360°!")
		_spawn_ai_impact_ring(v.global_position + Vector3(0.0, 1.8, 0.0), 26.0)
		sq_gauge = minf(100.0, sq_gauge + 18.0)
		if sfx != null:
			sfx.play_sfx("spd_siren", -1.2, 0.0, 1.24)
		_sq_clip_label = "SÓNG CÒI SONIC 360°!"
		voice_line_triggered.emit("DEKAPINK #05 · SONIC OVERDRIVE!!", "PHÁT XUNG CÒI CẢNH SÁT 360° HẤT VĂNG QUÁI ALIENIZER & BỨT TỐC!!", 3.4)


func trigger_ground_skill_t() -> void:
	## [T] Support / Defense Skill tailored per ground vehicle (#01 Radar Lock / #03 Field Repair / #04 SWAT Shield / #05 STOP Barrier)!
	if not is_piloted_squad or _vehicles.is_empty() or _sq_t_cd > 0.0:
		return
	var vidx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1)
	var sp: Dictionary = VEHICLE_SPECS[vidx]
	_sq_t_cd = float(sp.get("t_max", 8.0))
	var v := _vehicles[vidx]
	_scan_ai_hostile_target()

	if vidx == 0:
		_sq_mark_t = 8.0
		_sq_mark_target = _ai_cached_target
		_spawn_ai_impact_ring(v.global_position + Vector3(0.0, 2.0, 0.0), 16.0)
		sq_gauge = minf(100.0, sq_gauge + 16.0)
		if sfx != null:
			sfx.play_sfx("hq_radar_ping", -1.5, 0.0, 1.18)
		_sq_clip_label = "KHÓA ĐUỔI RADAR +25% (8s)!"
		voice_line_triggered.emit("DEKARED #01 · PURSUIT LOCK-ON!", "KHÓA MỤC TIÊU TRUY ĐUỔI! TĂNG +25% SÁT THƯƠNG ĐỘI HÌNH 5 XE TRONG 8 GIÂY!", 3.4)
	elif vidx == 2:
		sq_hp = minf(sq_max_hp, sq_hp + 1400.0)
		pg_hp = minf(pg_max_hp, pg_hp + 1200.0)
		sq_gauge = minf(100.0, sq_gauge + 25.0)
		if mecha != null and is_instance_valid(mecha):
			mecha.hp = minf(mecha.max_hp, mecha.hp + 1200.0)
		_spawn_ai_impact_ring(v.global_position + Vector3(0.0, 2.2, 0.0), 22.0)
		if sfx != null:
			sfx.play_sfx("hq_cockpit_chime", -1.5, 0.0, 1.22)
		_sq_clip_label = "SỬA GIÁP DÃ CHIẾN (+1400 HP)!"
		voice_line_triggered.emit("DEKAGREEN #03 · FIELD REPAIR!", "KÍCH HOẠT XUNG SỬA GIÁP DÃ CHIẾN! HỒI +1400 GIÁP ĐỘI 5 XE & +25% NĂNG LƯỢNG!", 3.6)
	else:
		_sq_shield_t = 4.5
		sq_gauge = minf(100.0, sq_gauge + 15.0)
		_spawn_ai_impact_ring(v.global_position + Vector3(0.0, 2.2, 0.0), 16.0)
		if sfx != null:
			sfx.play_mecha_sfx("mecha_shield", -1.5, 0.0, 1.15 if vidx == 4 else 1.04)
		_sq_clip_label = "KHIÊN GIÁP SWAT (-70% DMG)!" if vidx == 3 else "MÀN CHẮN STOP (-70% DMG)!"
		voice_line_triggered.emit(
			"DEKAYELLOW #04 · SWAT SHIELD!" if vidx == 3 else "DEKAPINK #05 · STOP BARRIER!",
			"BẬT LỒNG KHIÊN NĂNG LƯỢNG BẢO VỆ GIẢM 70% SÁT THƯƠNG TRONG 4.5 GIÂY!",
			3.4
		)


func trigger_ground_ultimate_r() -> void:
	## [R] TUYỆT CHIÊU ĐỘI XE (>=40% Gauge): Distinct Canon Ultimate per Vehicle (#01 / #03 / #04 / #05)!
	if not is_piloted_squad or _vehicles.is_empty():
		return
	var vidx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1)
	var sp: Dictionary = VEHICLE_SPECS[vidx]
	if sq_gauge < 40.0 or _sq_r_cd > 0.0:
		if sfx != null:
			sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.78)
		voice_line_triggered.emit(str(sp["short"]), "Chưa đủ năng lượng Tuyệt Chiêu [R]! (%d%% / 40%%)" % int(sq_gauge), 2.5)
		return
	sq_gauge = maxf(0.0, sq_gauge - 45.0)
	_sq_r_cd = 6.5
	var v := _vehicles[vidx]
	var fwd := -v.global_transform.basis.z
	_scan_ai_hostile_target()
	var aim_pt := v.global_position + fwd * 155.0 + Vector3(0.0, 8.0, 0.0)
	if is_instance_valid(_ai_cached_target) and _ai_cached_target.get("is_ko") != true and _ai_cached_target.get("entity_enabled") != false:
		aim_pt = _ai_cached_target.global_position + Vector3(0.0, 32.0 if _ai_cached_target_giant else 1.4, 0.0)
	var mult := _sq_damage_mult(_ai_cached_target)

	if vidx == 0:
		var shooters := [0, 1, 2, 3, 4] if state == State.SQUAD_5_VEHICLES else [0]
		for si in shooters:
			if si >= _vehicles.size():
				continue
			var sv := _vehicles[si]
			for k in range(3):
				var muz := sv.global_transform * Vector3(float(k - 1) * 1.9, 2.2, -5.2)
				var sp_off := Vector3(float(si - 2) * 2.5 + float(k - 1) * 1.6, float(k) * 1.2, 0.0)
				_spawn_ai_support_bolt(si, muz, aim_pt + sp_off, 105.0 * mult, 185.0, "ĐỘI HÌNH 5 DEKAMACHINE ĐỒNG LOẠT KHAI HỎA!!", false)
		_spawn_ai_impact_ring(v.global_position + Vector3(0.0, 2.5, 0.0), 28.0)
		ground_quake_impulse.emit(v.global_position, 0.85)
		if sfx != null:
			sfx.play_mecha_sfx("volcanic_buster_fire", -2.0, 0.0, 1.15)
		_sq_clip_label = "ALL-5-SQUAD FORMATION VOLLEY!!"
		voice_line_triggered.emit("DEKARED #01 · ALL-5 FORMATION VOLLEY!!", "TOÀN ĐỘI 5 XE DEKAMACHINE ĐỒNG LOẠT KHAI HỎA 15 TIA PHÁO CÔNG LÝ!!", 4.4)
	elif vidx == 2:
		sq_hp = minf(sq_max_hp, sq_hp + 1800.0)
		for bi in range(10):
			var lx := float((bi % 5) - 2) * 1.25
			var ly := 3.4 + float(bi / 5) * 1.1
			_spawn_ai_support_bolt(2, v.global_transform * Vector3(lx, ly, -3.5), aim_pt + Vector3(lx * 1.8, ly, 0.0), 125.0 * mult, 175.0, "#03 PATRAILER CONTAINER OVERDRIVE!", false)
		_spawn_ai_impact_ring(v.global_position + Vector3(0.0, 3.0, 0.0), 30.0)
		ground_quake_impulse.emit(v.global_position, 1.0)
		if sfx != null:
			sfx.play_mecha_sfx("mecha_missile_launch", -1.5, 0.0, 0.92)
		_sq_clip_label = "PATRAILER CONTAINER OVERDRIVE!!"
		voice_line_triggered.emit("DEKAGREEN #03 · CONTAINER OVERDRIVE!!", "KÍCH HOẠT TỔNG LỰC KHOANG PHÁO PATRAILER 10 ĐẠN HẠNG NẶNG + TỰ PHỤC HỒI +1800 GIÁP!!", 4.4)
	elif vidx == 3:
		_searchlight_source_veh_idx = 3
		_pg_flash_beam_t = 2.4
		_sq_mark_t = 10.0
		_sq_mark_target = _ai_cached_target
		for bi in range(8):
			var lx := float((bi % 4) - 1.5) * 1.6
			_spawn_ai_support_bolt(3, v.global_transform * Vector3(lx, 2.8, -5.2), aim_pt + Vector3(lx * 2.0, float(bi / 4) * 2.0, 0.0), 118.0 * mult, 195.0, "#04 SOLAR FLOODLIGHT NOVA!", false)
		_spawn_ai_impact_ring(v.global_transform * Vector3(0.0, 2.8, -5.5), 32.0)
		if sfx != null:
			sfx.play_mecha_sfx("volcanic_buster_fire", -2.2, 0.0, 1.24)
		_sq_clip_label = "SOLAR FLOODLIGHT NOVA!!"
		voice_line_triggered.emit("DEKAYELLOW #04 · SOLAR FLOODLIGHT NOVA!!", "BÙNG NỔ ĐÈN PHA MẶT TRỜI PATARMOR + 8 TIA PHÁO VÀNG ĐÁNH DẤU +35% DMG!!", 4.4)
	else:
		_wapper_source_veh_idx = 4
		_pg_wapper_t = 4.2
		_pg_wapper_target = _ai_cached_target
		_pg_wapper_is_giant = _ai_cached_target_giant
		if is_instance_valid(_ai_cached_target) and _ai_cached_target.has_method("set_judged_guilty"):
			_ai_cached_target.set_judged_guilty(true)
		for bi in range(8):
			var lx := float((bi % 4) - 1.5) * 1.5
			_spawn_ai_support_bolt(4, v.global_transform * Vector3(lx, 2.6, -5.0), aim_pt + Vector3(lx * 1.8, float(bi / 4) * 2.2, 0.0), 122.0 * mult, 205.0, "#05 JUDGEMENT SIGNAL LASER!", false)
		_spawn_ai_impact_ring(aim_pt, 28.0)
		if sfx != null:
			sfx.play_mecha_sfx("volcanic_buster_fire", -2.0, 0.0, 1.28)
			sfx.play_sfx("judge_guilty", -1.5, 0.0)
		_sq_clip_label = "JUDGEMENT SIGNAL LASER!!"
		voice_line_triggered.emit("DEKAPINK #05 · JUDGEMENT SIGNAL LASER!!", "PHÊ CHUẨN XÓA SỔ BẰNG ĐẠI PHÁO TÍN HIỆU PATSIGNALER (2× SÁT THƯƠNG GUILTY)!!", 4.4)


func take_squad_damage(amount: float, _src_pos: Vector3) -> void:
	if not is_piloted_squad:
		return
	var dmg := amount
	if _sq_shield_t > 0.0:
		dmg *= 0.30
	if active_vehicle_idx == 2:
		dmg *= 0.75
	sq_hp = maxf(600.0, sq_hp - dmg)
	if sfx != null:
		sfx.play_mecha_sfx("mecha_shield" if _sq_shield_t > 0.0 else "mecha_armor_hit", -2.8, 0.04, 1.15)
	if is_in_patstriker_cockpit_1p():
		patstriker_cockpit.trigger_combat_impulse("guard_block" if _sq_shield_t > 0.0 else "boss_hit", 0.65)


func _sync_patstriker_cockpit_mount() -> void:
	var want_car_1p := is_piloted_squad and active_vehicle_idx == 0 and is_first_person and patstriker_cockpit != null and not _vehicles.is_empty()
	if want_car_1p:
		var v0 := _vehicles[0]
		if not _cockpit_mounted_on_car or patstriker_cockpit.get_parent() != v0:
			if patstriker_cockpit.get_parent() != null:
				patstriker_cockpit.reparent(v0, false)
			else:
				v0.add_child(patstriker_cockpit)
			# Exact driver canopy height inside #01 PatStriker -> unobstructed panoramic windshield overlooking Megalo Blvd!
			patstriker_cockpit.position = Vector3(0.0, 2.38, -0.35)
			patstriker_cockpit.rotation = Vector3.ZERO
			patstriker_cockpit.scale = Vector3.ONE
			_cockpit_mounted_on_car = true
		patstriker_cockpit.is_combined_robo = false
		patstriker_cockpit.vehicle_solo_mode = (state == State.PATSTRIKER_01_SOLO)
		patstriker_cockpit.set_cockpit_active(true)
		if _v1_orient_node != null:
			_v1_orient_node.visible = false
		if _v1_fx_node != null:
			_v1_fx_node.visible = false
	else:
		if _v1_orient_node != null:
			_v1_orient_node.visible = true
		if _v1_fx_node != null:
			_v1_fx_node.visible = true
		if _cockpit_mounted_on_car and patstriker_cockpit != null:
			patstriker_cockpit.set_cockpit_active(false)
			patstriker_cockpit.is_combined_robo = true
			patstriker_cockpit.vehicle_solo_mode = false
			if patstriker_cockpit_home != null and is_instance_valid(patstriker_cockpit_home):
				patstriker_cockpit.reparent(patstriker_cockpit_home, false)
				patstriker_cockpit.position = patstriker_cockpit_home_pos
				patstriker_cockpit.rotation = Vector3.ZERO
				patstriker_cockpit.scale = Vector3.ONE
			_cockpit_mounted_on_car = false


func is_busy_transitioning() -> bool:
	return state == State.LAUNCHING or state == State.COMBINING_GATTAI or state == State.SPLITTING or state == State.RECALLING_TO_HANGAR


func are_all_doors_open() -> bool:
	if mecha != null and is_instance_valid(mecha):
		if launch_mode == LaunchMode.CRAWLER_5BAY or mecha.form == DekaBaseMechaController.Form.CRAWLER:
			return mecha.are_crawler_bays_open()
		return mecha.is_hq_flank_open()
	for r in _door_open_01:
		if r < 0.85:
			return false
	return true


func get_state_short_label() -> String:
	var bm := _get_active_base_mode()
	var tag := "CRAWLER 5 KHOANG" if bm == LaunchMode.CRAWLER_5BAY else ("ROBO 88.5M · HÔNG" if bm == LaunchMode.ROBO_AUX_FLANK else "DEKABASE B1 · VỎ HÔNG")
	match state:
		State.DOCKED_IN_HANGAR:    return "5 XE TRONG %s (ĐÓNG)" % tag
		State.PATSTRIKER_01_SOLO:  return "XE #01 PATSTRIKER (SOLO)" if is_piloted_squad else ("AI #01 · %s" % _ai_mode_label if auto_drive_ai_enabled else "XE #01 PATSTRIKER · SẴN SÀNG")
		State.LAUNCHING:           return "XUẤT KÍCH %s..." % tag
		State.SQUAD_5_VEHICLES:    return (("BAY #02 (%dm) + AI 4 XE" % int(pg_altitude_m)) if unmanned_ai_enabled else ("BAY #02 PAT GYROR · %dm" % int(pg_altitude_m))) if is_piloted_patgyror else (("AI 5 XE · %s" % _ai_mode_label) if auto_drive_ai_enabled else "5 XE XUẤT KÍCH")
		State.COMBINING_GATTAI:    return "ĐANG HỢP THỂ GATTAI!"
		State.COMBINED_ROBO_45M:   return "ROBO 45M HỢP THỂ"
		State.SPLITTING:           return "ĐANG TÁCH 5 XE!"
		State.RECALLING_TO_HANGAR: return "THU HỒI VÀO %s" % tag
	return "S.P.D. DEKABASE"


func request_open_hangar_and_launch(auto_pilot_squad: bool = false, auto_combine: bool = false, auto_pilot_robo: bool = false, keep_robo_form: bool = false) -> bool:
	## Step 1 -> Step 2: Launches all 5 DekaMachines directly from DekaBase HQ Sliding Flanks, Crawler 5-Bay Clamshell,
	## or (when keep_robo_form=true for Autonomous 5-Vehicle AI support!) DekaBase Robo's Flank Auxiliary Bay!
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
	if state != State.DOCKED_IN_HANGAR and state != State.PATSTRIKER_01_SOLO:
		return false
	if is_piloted_squad:
		is_piloted_squad = false
	_sync_patstriker_cockpit_mount()

	if mecha != null and is_instance_valid(mecha) and mecha.form == DekaBaseMechaController.Form.ROBO and not keep_robo_form:
		mecha.set_form(DekaBaseMechaController.Form.CRAWLER, true)

	launch_mode = _get_active_base_mode()
	var xf := _get_base_transform()
	_crwl_launch_origin = xf.origin
	_crwl_launch_yaw = mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0

	state = State.LAUNCHING
	_state_t = 0.0
	_hq_launch_quake_emitted = false
	_hq_launch_seal_clanked = false
	_crwl_launch_seal_clanked = false
	_cinema_cues.clear()
	_clear_cinema_sparks()
	_c_quake_pos = Vector3.ZERO; _c_quake_vel = Vector3.ZERO
	_c_quake_roll = 0.0; _c_quake_roll_vel = 0.0; _c_shake = 0.0
	_cinema_prog_01 = 0.0
	_pending_pilot_after_launch = auto_pilot_squad
	_pending_combine_after_launch = auto_combine
	_pending_pilot_after_combine = auto_pilot_robo
	_crwl_touchdown_puffed = [false, false, false, false, false]
	_hq_launch_dust_t = [0.0, 0.0, 0.0, 0.0, 0.0]
	if launch_mode == LaunchMode.CRAWLER_5BAY and mecha != null and is_instance_valid(mecha):
		mecha.brake_to_halt_for_launch()
	_set_all_vehicles_visible(true)
	_squad_root.visible = true
	_set_vehicles_shadow_enabled(launch_mode != LaunchMode.HQ_FLANK_B1)
	_set_patgyror_rotor_fold(1.0 if launch_mode != LaunchMode.ROBO_AUX_FLANK else 0.0)
	_set_vtol_flare(false)
	_set_hq_steam_puffs(false)

	for i in range(5):
		var p0 := get_bay_park_world_pos(i)
		_vehicles[i].global_position = p0
		_vehicles[i].rotation = Vector3(0.0, _crwl_launch_yaw, 0.0)
		_vehicles[i].scale = Vector3.ONE
		_veh_start_pos[i] = p0
		_veh_start_yaw[i] = _crwl_launch_yaw
		_veh_prev_pos[i] = p0

	if sfx != null:
		sfx.play_mecha_sfx("mecha_hydraulic", -2.2, 0.0, 0.90)
		sfx.play_sfx("spd_siren", -2.8, 0.0)
	if launch_mode == LaunchMode.CRAWLER_5BAY:
		voice_line_triggered.emit(
			"DEKABASE CRAWLER · 5 KHOANG XUẤT KÍCH!",
			"MỞ NẮP MŨI & 4 CÁNH KHOANG CRAWLER! HẠ CẦU DẪN SỐ 1 · PHÓNG ĐỒNG LOẠT 5 XE DEKAMACHINE!" + (" (Tự động Hợp Thể 45m!)" if auto_combine else ""),
			4.8
		)
	elif launch_mode == LaunchMode.ROBO_AUX_FLANK:
		voice_line_triggered.emit(
			"DEKABASE ROBO 88.5M · ĐỘI 5 XE YỂM TRỢ!",
			"XẢ KHÓA HÔNG ROBO 88.5M! 5 XE DEKAMACHINE XUẤT KÍCH TỰ CHẠY TUẦN TRA & HỎA LỰC YỂM TRỢ!",
			4.6
		)
	else:
		voice_line_triggered.emit(
			"DEKABASE HQ · KHO HẦM B1 & VỎ HÔNG TRƯỢT!",
			"RÚT CẦU LÊN XE B1 · TRƯỢT VỎ HÔNG DEKABASE MỞ HẦM PHÓNG ÁNH SÁNG VÀNG! 5 XE DEKAMACHINE XUẤT KÍCH!" + (" (Tự động Hợp Thể 45m!)" if auto_combine else ""),
			4.8
		)
	state_changed.emit(state, get_state_short_label())
	return true


func toggle_auto_drive_ai(keep_robo_form: bool = false) -> bool:
	return set_auto_drive_ai(not auto_drive_ai_enabled, keep_robo_form)


func is_unmanned_ai_active() -> bool:
	return auto_drive_ai_enabled or (is_piloted_patgyror and unmanned_ai_enabled and state == State.SQUAD_5_VEHICLES) or _pending_autodrive_after_launch or _pending_autodrive_after_split


func set_unmanned_ai(on: bool, auto_deploy: bool = false, keep_robo_form: bool = false) -> bool:
	## Persistent Unmanned Auto-AI Toggle for ALL 5 DekaMachines:
	## - When ON: unoccupied deployed vehicles (5-Squad, #01 Solo, OR 4 Ground Cars beneath piloted #02 PatGyror!)
	##   automatically patrol Megalo City, avoid skyscrapers, maintain pairwise spacing & fire at hostiles!
	## - When OFF: unoccupied vehicles smoothly brake & settle on suspension in Standby (0 auto movement/fire).
	unmanned_ai_enabled = on
	if not on:
		auto_drive_ai_enabled = false
		_pending_autodrive_after_launch = false
		_pending_autodrive_after_split = false
		_ai_combat_active = false
		_ai_mode_label = "TUẦN TRA ĐẠI LỘ"
		if not is_piloted_patgyror:
			_set_vtol_flare(false)
		state_changed.emit(state, get_state_short_label())
		return true

	# Turning ON:
	if is_piloted_patgyror and state == State.SQUAD_5_VEHICLES:
		# Player keeps flying #02 PatGyror while #01/#03/#04/#05 immediately engage Autonomous Ground Escort & Support!
		_ai_wp_idx = _find_nearest_patrol_wp(get_lead_vehicle_pos())
		_ai_target_scan_t = 0.0
		state_changed.emit(state, get_state_short_label())
		return true
	if is_piloted_squad:
		# Armed persistently while player drives — automatically takes over the moment player exits!
		state_changed.emit(state, get_state_short_label())
		return true
	if state == State.SQUAD_5_VEHICLES or (state == State.PATSTRIKER_01_SOLO and not auto_deploy):
		auto_drive_ai_enabled = true
		_ai_wp_idx = _find_nearest_patrol_wp(get_lead_vehicle_pos())
		_ai_target_scan_t = 0.0
		state_changed.emit(state, get_state_short_label())
		return true
	if auto_deploy and (state == State.DOCKED_IN_HANGAR or state == State.PATSTRIKER_01_SOLO):
		_pending_autodrive_after_launch = true
		return request_open_hangar_and_launch(false, false, false, keep_robo_form)
	if state == State.LAUNCHING and auto_deploy:
		_pending_autodrive_after_launch = true
		_pending_pilot_after_launch = false
		return true
	if state == State.SPLITTING and auto_deploy:
		_pending_autodrive_after_split = true
		_pending_pilot_after_launch = false
		return true
	state_changed.emit(state, get_state_short_label())
	return true


func set_auto_drive_ai(on: bool, keep_robo_form: bool = false) -> bool:
	## Enables/disables Autonomous 5-Vehicle Megalo City Patrol + Tactical Combat Support AI (syncs persistent unmanned_ai_enabled)!
	unmanned_ai_enabled = on
	if not on:
		auto_drive_ai_enabled = false
		_pending_autodrive_after_launch = false
		_pending_autodrive_after_split = false
		_ai_combat_active = false
		_ai_mode_label = "TUẦN TRA ĐẠI LỘ"
		if not is_piloted_patgyror:
			_set_vtol_flare(false)
		state_changed.emit(state, get_state_short_label())
		if sfx != null:
			sfx.play_sfx("hq_console_beep", -3.5, 0.0, 0.90)
		voice_line_triggered.emit("AI ĐỘI 5 XE DEKAMACHINE", "Đã TẮT chế độ 5 Xe Tự Chạy! Bấm [6–0] để tự lái tay, [Backspace / Shift+C] Hợp Thể 45m, hoặc [5/H] Thu hồi về Căn Cứ!", 3.6)
		return true

	if state == State.DOCKED_IN_HANGAR or state == State.PATSTRIKER_01_SOLO:
		_pending_autodrive_after_launch = true
		return request_open_hangar_and_launch(false, false, false, keep_robo_form)
	if state == State.LAUNCHING:
		_pending_autodrive_after_launch = true
		_pending_pilot_after_launch = false
		return true
	if state == State.SPLITTING:
		_pending_autodrive_after_split = true
		_pending_pilot_after_launch = false
		return true
	if state == State.SQUAD_5_VEHICLES:
		is_piloted_squad = false
		is_piloted_patgyror = false
		auto_drive_ai_enabled = true
		_sync_patstriker_cockpit_mount()
		_ai_wp_idx = _find_nearest_patrol_wp(get_lead_vehicle_pos())
		_ai_target_scan_t = 0.0
		if sfx != null:
			sfx.play_sfx("hq_radar_ping", -2.5, 0.0, 1.14)
			sfx.play_sfx("spd_siren", -4.0, 0.0)
		state_changed.emit(state, get_state_short_label())
		voice_line_triggered.emit(
			"AI 5 XE TỰ CHẠY · ĐÃ KÍCH HOẠT! [Shift+5]",
			"Cả 5 xe DekaMachine đã bật chế độ TỰ CHẠY TUẦN TRA ĐẠI LỘ MEGALO & YỂM TRỢ HỎA LỰC! (#02 PatGyror bay hộ tống trên không!)",
			4.8
		)
		return true
	return false


func _find_nearest_patrol_wp(p: Vector3) -> int:
	var best_i := 0
	var best_d2 := 1e18
	for i in AI_PATROL_ROUTE.size():
		var d2 := p.distance_squared_to(AI_PATROL_ROUTE[i])
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
	return (best_i + 1) % AI_PATROL_ROUTE.size()


func request_combine_gattai(auto_pilot_robo: bool = true) -> bool:
	## Step 2 -> Step 3: Film-Accurate Gattai! STRICT RULE: If doors are closed (DOCKED_IN_HANGAR),
	## MUST open the 5 Hangar Doors & launch the 5 vehicles outside FIRST before combining!
	if state == State.DOCKED_IN_HANGAR or state == State.PATSTRIKER_01_SOLO:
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
	_sync_patstriker_cockpit_mount()
	is_piloted_patgyror = false
	_clear_patgyror_combat_fx()
	_set_patgyror_gear_retract(0.0)
	_update_patgyror_afterburners(0.0, false)
	auto_drive_ai_enabled = false
	formation_detached = false
	_pending_autodrive_after_launch = false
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


func request_split_from_robo(robo_world_pos: Vector3, robo_world_yaw: float, auto_pilot_squad: bool = true, recall_after: bool = false, auto_drive_after: bool = false) -> bool:
	## Step 3 -> Step 2: Splits 45.0m Dekaranger Robo back into the 5 wheeled DekaMachines in safe V-formation!
	if state != State.COMBINED_ROBO_45M and state != State.DOCKED_IN_HANGAR and state != State.SQUAD_5_VEHICLES:
		return false
	state = State.SPLITTING
	_state_t = 0.0
	_cinema_cues.clear()
	_clear_cinema_sparks()
	_cinema_cam_inited = false
	_c_quake_pos = Vector3.ZERO; _c_quake_vel = Vector3.ZERO
	_c_quake_roll = 0.0; _c_quake_roll_vel = 0.0; _c_shake = 0.0
	_cinema_prog_01 = 0.0
	is_piloted_squad = false
	is_piloted_patgyror = false
	formation_detached = false
	auto_drive_ai_enabled = false
	_ai_combat_active = false
	lead_speed_mps = 0.0
	speed_kmh = 0.0
	_sync_patstriker_cockpit_mount()
	_clear_patgyror_combat_fx()
	_clear_ai_support_fx()
	_set_vtol_flare(false)
	_set_patgyror_rotor_fold(0.0)
	_set_patgyror_gear_retract(0.0)
	_update_patgyror_afterburners(0.0, false)
	_reset_vehicle_suspension(-1)

	var safe_center := _clamp_safe_ground(Vector3(robo_world_pos.x, 0.0, robo_world_pos.z), Vector3(0.0, 0.0, -48.0))
	_combine_center = Vector3(safe_center.x, 0.0, safe_center.z)
	_combine_yaw = robo_world_yaw
	_pending_pilot_after_launch = auto_pilot_squad and (not recall_after) and (not auto_drive_after)
	_pending_recall_after_split = recall_after
	_pending_autodrive_after_split = auto_drive_after and (not recall_after)

	_squad_root.visible = true
	_set_all_vehicles_visible(true)
	_set_vehicles_shadow_enabled(true)
	_fx_root.visible = true
	_fx_root.global_position = _combine_center + Vector3(0.0, 20.0, 0.0)
	# Start vehicles at their combined component heights before landing smoothly onto safe ground-clamped wheels!
	var split_starts := [
		Vector3(0.0, 26.0, 0.0),
		Vector3(6.8, 9.5, 0.0),
		Vector3(-6.8, 9.5, 0.0),
		Vector3(12.8, 32.0, 0.0),
		Vector3(-12.8, 32.0, 0.0),
	]
	for i in range(5):
		var sp: Vector3 = _combine_center + split_starts[i].rotated(Vector3.UP, _combine_yaw)
		var raw_dst := get_deployed_formation_pos(i, _combine_center, _combine_yaw)
		var safe_dst: Vector3 = _clamp_safe_ground_phys(i, raw_dst, _combine_center)["pos"]
		safe_dst.y = 0.0
		_veh_split_dst[i] = safe_dst
		_veh_vel[i] = Vector3.ZERO
		_vehicles[i].global_position = sp
		_vehicles[i].rotation = Vector3(0.0, _combine_yaw, 0.0)
		_vehicles[i].scale = Vector3.ONE
		_veh_start_pos[i] = sp
		_veh_prev_pos[i] = sp

	if sfx != null:
		sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.0, 1.08)
		sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.0, 1.15)
	voice_line_triggered.emit(
		"TÁCH HỢP THỂ (DEKAMACHINE SEPARATION)",
		"Đang tách Dekaranger Robo 45m về đội hình 5 xe bánh lăn DekaMachine!" + (" (Tự động chạy về Kho 01–05 & đóng cửa!)" if recall_after else " Bấm [WASD] lái đội 5 xe, [6–0] Đổi 5 Xe, [5 / H] Thu hồi về Kho, hoặc [Backspace] Hợp thể lại!"),
		4.2
	)
	state_changed.emit(state, get_state_short_label())
	return true


func request_recall_to_hangar() -> bool:
	## Step 2 -> Step 1: Drives all 5 wheeled DekaMachines cleanly back into Bays 01..05 & seals all 5 blast doors shut!
	if state == State.DOCKED_IN_HANGAR:
		voice_line_triggered.emit("KHO CĂN CỨ 01–05", "Cả 5 xe DekaMachine đã nằm gọn bên trong Kho Căn Cứ (cửa đóng kín)! Bấm [5] để Mở Cửa & Xuất Kích!", 3.2)
		return false
	if state == State.PATSTRIKER_01_SOLO:
		is_piloted_squad = false
		formation_detached = false
		_sync_patstriker_cockpit_mount()
		_snap_docked_in_hangar(false)
		voice_line_triggered.emit("KHO CĂN CỨ B1", "Đã đưa xe #01 PatStriker về Kho Ngầm B1 an toàn!", 3.0)
		return true
	if state != State.SQUAD_5_VEHICLES:
		return false

	launch_mode = _get_active_base_mode()
	if launch_mode == LaunchMode.CRAWLER_5BAY and mecha != null and is_instance_valid(mecha):
		mecha.brake_to_halt_for_launch()
	state = State.RECALLING_TO_HANGAR
	_state_t = 0.0
	_cinema_cues.clear()
	_clear_cinema_sparks()
	_cinema_cam_inited = false
	_c_quake_pos = Vector3.ZERO; _c_quake_vel = Vector3.ZERO
	_c_quake_roll = 0.0; _c_quake_roll_vel = 0.0; _c_shake = 0.0
	_cinema_prog_01 = 0.0
	_crwl_recall_gyror_step = 0
	_squad_root.visible = true
	_set_all_vehicles_visible(true)
	_set_vehicles_shadow_enabled(true)
	is_piloted_squad = false
	is_piloted_patgyror = false
	formation_detached = false
	_sync_patstriker_cockpit_mount()
	_clear_patgyror_combat_fx()
	_clear_ai_support_fx()
	_set_patgyror_gear_retract(0.0)
	_update_patgyror_afterburners(0.0, false)
	auto_drive_ai_enabled = false
	_pending_autodrive_after_launch = false
	_ai_combat_active = false
	_set_vtol_flare(false)
	lead_speed_mps = 0.0
	speed_kmh = 0.0
	_reset_vehicle_suspension(-1)

	# Smart Distant Perimeter Staging: if any vehicle was driven > 145m away across Megalo/Neo City,
	# stage it smoothly onto the clear approach corridor (~86-106m from Base) so recall NEVER clips skyscrapers or stalls!
	var xf_r := _get_base_transform()
	var byaw_r := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0
	for i in range(5):
		_veh_recall_phase[i] = 0
		_veh_vel[i] = Vector3.ZERO
		var ap_w := get_bay_apron_world_pos(i)
		var cur_p := _vehicles[i].global_position
		var dist_ap := Vector2(cur_p.x - ap_w.x, cur_p.z - ap_w.z).length()
		if dist_ap > 185.0:
			var sx_st := 1.0 if (i == 0 or i == 1 or i == 3) else -1.0
			var st_loc := Vector3(sx_st * (38.0 + float(i) * 5.0), 28.0 if i == 1 else 0.0, -96.0 - float(i) * 6.0)
			if launch_mode == LaunchMode.CRAWLER_5BAY:
				st_loc = Vector3(sx_st * (32.0 + float(i) * 6.0), 34.0 if i == 1 else 0.0, -108.0 - float(i) * 5.0)
			var st_w := xf_r * st_loc
			_vehicles[i].global_position = st_w
			var to_ap := ap_w - st_w
			_vehicles[i].rotation = Vector3(0.0, atan2(-to_ap.x, -to_ap.z) if Vector2(to_ap.x, to_ap.z).length() > 1.0 else byaw_r, 0.0)
		_veh_start_pos[i] = _vehicles[i].global_position
		_veh_start_yaw[i] = _vehicles[i].rotation.y
		_veh_prev_pos[i] = _vehicles[i].global_position

	if sfx != null:
		sfx.play_sfx("hq_radar_ping", -2.5, 0.0, 1.05)
		sfx.play_mecha_sfx("mecha_hydraulic", -3.5, 0.0, 0.88)
	var dest_txt := "5 KHOANG CRAWLER" if launch_mode == LaunchMode.CRAWLER_5BAY else ("KHOANG HÔNG ROBO 88.5M" if launch_mode == LaunchMode.ROBO_AUX_FLANK else "HẦM NGẦM B1 QUA CỬA HÔNG DEKABASE HQ")
	voice_line_triggered.emit(
		"THU HỒI 5 XE VÀO %s" % dest_txt,
		"5 Xe DekaMachine đang tiến về %s và khóa kín toàn bộ vỏ giáp bảo vệ!" % dest_txt,
		4.2
	)
	state_changed.emit(state, get_state_short_label())
	return true


func set_squad_piloted(active: bool, start_in_cockpit_1p: bool = false, veh_idx: int = -1) -> void:
	if active:
		_qa_pose_frozen = false
		is_piloted_patgyror = false
		_clear_patgyror_combat_fx()
		if veh_idx >= 0 and veh_idx != 1:
			active_vehicle_idx = clampi(veh_idx, 0, 4)
		elif active_vehicle_idx == 1:
			active_vehicle_idx = 0
	is_piloted_squad = active and (state == State.SQUAD_5_VEHICLES or state == State.PATSTRIKER_01_SOLO)
	if is_piloted_squad:
		if state == State.PATSTRIKER_01_SOLO and active_vehicle_idx != 0:
			promote_solo_to_5squad(active_vehicle_idx)
		auto_drive_ai_enabled = false
		_ai_combat_active = false
		if start_in_cockpit_1p and active_vehicle_idx == 0:
			is_first_person = true
			if patstriker_cockpit != null:
				patstriker_cockpit.set_cam_mode(DekarangerRoboCockpit.CamMode.HELM_1P)
		elif veh_idx >= 0 and veh_idx != 0:
			is_first_person = false
		# Preserve real existing momentum of the boarded vehicle -> smooth 0-jolt handoff (no fake +4G suspension spike!)
		var act_v := _vehicles[clampi(active_vehicle_idx, 0, _vehicles.size() - 1)]
		var act_fwd := -act_v.global_transform.basis.z
		var cur_fwd_spd := _veh_vel[active_vehicle_idx].dot(act_fwd)
		lead_speed_mps = cur_fwd_spd
		_veh_prev_speed = cur_fwd_spd
		_veh_prev_fwd_spd[active_vehicle_idx] = cur_fwd_spd
		lead_steer_rad = _veh_steer_cur[active_vehicle_idx]
		speed_kmh = Vector2(_veh_vel[active_vehicle_idx].x, _veh_vel[active_vehicle_idx].z).length() * 3.6
		cam_yaw = get_lead_vehicle_yaw()
		_cam_yaw_vis = cam_yaw
		_v1_prev_yaw = cam_yaw
		_cam_3p.fov = 58.0
		_cam_pivot.global_position = get_lead_vehicle_pos() + Vector3(0.0, float(VEHICLE_SPECS[clampi(active_vehicle_idx, 0, 4)]["cam_h"]), 0.0)
		_sync_patstriker_cockpit_mount()
		_activate_camera()
		if is_in_patstriker_cockpit_1p():
			patstriker_cockpit.snap_to_driving_grip()
	else:
		_sync_patstriker_cockpit_mount()
		# Seamlessly resume Unmanned Auto-AI when player exits vehicle if `unmanned_ai_enabled` is ON!
		if unmanned_ai_enabled and (not is_piloted_patgyror) and (state == State.SQUAD_5_VEHICLES or state == State.PATSTRIKER_01_SOLO):
			auto_drive_ai_enabled = true
			_ai_wp_idx = _find_nearest_patrol_wp(get_lead_vehicle_pos())
			_ai_target_scan_t = 0.0
			state_changed.emit(state, get_state_short_label())


func set_patgyror_piloted(active: bool) -> void:
	## Enter / exit Playable #02 Pat Gyror Silky-Smooth 6-DOF VTOL Free-Flight & Aerial Combat Mode!
	if active:
		_qa_pose_frozen = false
		is_piloted_squad = false
		active_vehicle_idx = 1
		if state == State.PATSTRIKER_01_SOLO:
			promote_solo_to_5squad(1)
		_sync_patstriker_cockpit_mount()
		auto_drive_ai_enabled = false
		_ai_combat_active = false
	is_piloted_patgyror = active and (state == State.SQUAD_5_VEHICLES) and _vehicles.size() > 1
	if is_piloted_patgyror:
		var v2 := _vehicles[1]
		_set_patgyror_rotor_fold(0.0)
		# Smooth immediate VTOL liftoff if #02 was parked on tarmac!
		if v2.global_position.y < 12.0:
			v2.global_position.y = maxf(v2.global_position.y, 14.5)
		pg_altitude_m = v2.global_position.y
		_pg_detach_vy = 0.0
		pg_vel = -v2.global_transform.basis.z * 26.0
		pg_fwd_speed_mps = 26.0
		pg_roll_rad = 0.0
		pg_pitch_rad = 0.0
		_pg_shield_held = false
		_pg_roll_anim_t = 0.0
		cam_yaw = v2.rotation.y
		cam_pitch = deg_to_rad(10.0)
		cam_dist = 24.0
		_cam_pivot.global_position = v2.global_position + Vector3(0.0, 2.5, 0.0)
		_scan_patgyror_target()
		_activate_camera()
		if sfx != null:
			sfx.play_mecha_sfx("mecha_turbine_shift", -2.5, 0.0, 1.18)
			sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0, 1.12)
	else:
		_pg_shield_held = false
		if _pg_shield_dome != null:
			_pg_shield_dome.visible = false
		_cam_3p.fov = 58.0
		# Seamlessly resume Full 5-Vehicle Unmanned Auto-AI when exiting #02 PatGyror if `unmanned_ai_enabled` is ON!
		if unmanned_ai_enabled and (not is_piloted_squad) and state == State.SQUAD_5_VEHICLES:
			auto_drive_ai_enabled = true
			_ai_wp_idx = _find_nearest_patrol_wp(get_lead_vehicle_pos())
			_ai_target_scan_t = 0.0
			state_changed.emit(state, get_state_short_label())


func toggle_camera_view() -> void:
	is_first_person = not is_first_person
	if is_piloted_squad:
		_sync_patstriker_cockpit_mount()
		_activate_camera()
	elif is_piloted_patgyror:
		_activate_camera()


func _activate_camera() -> void:
	if is_busy_transitioning():
		_cam_cinema.make_current()
	elif is_piloted_squad:
		if is_first_person and _cockpit_mounted_on_car and patstriker_cockpit != null:
			var pc := patstriker_cockpit.get_active_camera()
			if pc != null:
				pc.make_current()
				return
		if is_first_person:
			_cam_1p.make_current()
		else:
			_cam_3p.make_current()
	elif is_piloted_patgyror:
		if is_first_person:
			_cam_1p.make_current()
		else:
			_cam_3p.make_current()


func get_active_camera() -> Camera3D:
	if is_busy_transitioning():
		return _cam_cinema
	if is_piloted_squad and is_first_person and _cockpit_mounted_on_car and patstriker_cockpit != null:
		return patstriker_cockpit.get_active_camera()
	return _cam_1p if is_first_person else _cam_3p


var _freelook_override := false


func is_freelook_held() -> bool:
	return _freelook_override or Input.is_key_pressed(KEY_ALT)


func handle_mouse_look(rel: Vector2) -> void:
	if not is_piloted_squad and not is_piloted_patgyror:
		return
	var alt_fl := is_freelook_held()
	if is_in_patstriker_cockpit_1p():
		patstriker_cockpit.handle_mouse_look(rel, alt_fl)
		return
	_mouse_orbit_hold_t = 1.65 if alt_fl else 1.45
	cam_yaw -= rel.x * (0.0032 if alt_fl else 0.0028)
	var p_min := deg_to_rad(-48.0 if alt_fl else -34.0) if is_piloted_patgyror else deg_to_rad(-22.0 if alt_fl else -6.0)
	var p_max := deg_to_rad(62.0 if alt_fl else 46.0) if is_piloted_patgyror else deg_to_rad(58.0 if alt_fl else 42.0)
	cam_pitch = clampf(cam_pitch - rel.y * 0.0024, p_min, p_max)


func handle_mouse_zoom(step: float) -> void:
	if not is_piloted_squad and not is_piloted_patgyror:
		return
	cam_dist = clampf(cam_dist + step * 3.5, 16.0 if is_piloted_patgyror else 18.0, 68.0)


func _spin_vehicle_wheels_and_rotors(idx: int, delta: float, steer_angle: float = 0.0, rotor_boost: float = 1.0, front_spin_mul: float = 1.0, rear_spin_mul: float = 1.0) -> void:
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
	var w_rear_flags: Array = _veh_wheel_is_rear[idx] if idx < _veh_wheel_is_rear.size() else []
	for wi in range(w_list.size()):
		var is_rear := bool(w_rear_flags[wi]) if wi < w_rear_flags.size() else false
		var smul := rear_spin_mul if is_rear else front_spin_mul
		# Under Orient180 (rotation.y = PI), Blender +X axle is inverted -> +d_theta rolls forward cleanly!
		(w_list[wi] as Node3D).rotation.x += d_theta * smul

	# True Inner/Outer Ackermann Differential Steering Geometry + 0.55x Middle-Axle Steering on 6-wheel #01 PatStriker!
	var s_list: Array = _veh_steers[idx]
	var s_lx: Array = _veh_steer_lx[idx] if idx < _veh_steer_lx.size() else []
	var vp: Dictionary = VEH_PHYS[clampi(idx, 0, 4)]
	var wb: float = float(vp["wheelbase"])
	var hw: float = float(vp["track_w"]) * 0.5
	for si in range(s_list.size()):
		var sn := s_list[si] as Node3D
		var axle_mul := 0.55 if (idx == 0 and sn.name.contains("Steer_M")) else 1.0
		var dc := steer_angle * axle_mul
		var target_s := dc
		if absf(dc) > 0.008 and si < s_lx.size():
			var lx: float = float(s_lx[si])
			var r_turn := wb / maxf(0.01, tan(absf(dc)))
			var is_inner := (dc > 0.0 and lx < 0.0) or (dc < 0.0 and lx > 0.0)
			var r_wheel := maxf(2.2, r_turn - hw) if is_inner else (r_turn + hw)
			target_s = signf(dc) * atan2(wb, r_wheel)
		sn.rotation.y = lerpf(sn.rotation.y, target_s, minf(1.0, delta * 10.5))

	if idx == 1: # DM02_PatGyror twin counter-rotating VTOL rotors!
		var spin_spd := (14.5 if state != State.DOCKED_IN_HANGAR else 0.0) * rotor_boost
		for ri in _veh_rotors.size():
			var sgn := 1.0 if (ri % 2 == 0) else -1.0
			_veh_rotors[ri].rotation.y += sgn * spin_spd * delta


func _step_cinema_state(dt: float) -> void:
	_step_cinema_spring(dt)
	_step_cinema_sparks(dt)
	match state:
		State.LAUNCHING:
			if launch_mode == LaunchMode.CRAWLER_5BAY:
				_step_launching_crawler(dt)
			elif launch_mode == LaunchMode.ROBO_AUX_FLANK:
				_step_launching_robo_aux(dt)
			else:
				_step_launching_hq_flank(dt)
		State.COMBINING_GATTAI:
			_step_combining_gattai(dt)
		State.SPLITTING:
			_step_splitting(dt)
		State.RECALLING_TO_HANGAR:
			if launch_mode == LaunchMode.CRAWLER_5BAY:
				_step_recalling_crawler(dt)
			elif launch_mode == LaunchMode.ROBO_AUX_FLANK:
				_step_recalling_robo_aux(dt)
			else:
				_step_recalling_hq_flank(dt)


func _process(delta: float) -> void:
	## Full Render-Rate (120–167Hz) Theatrical Cinema Engine -> 0.0% 60Hz camera/vehicle judder during Launch, Recall, Gattai & Split!
	if _cinema_vfx_prewarm_frames > 0 and not is_busy_transitioning():
		_cinema_vfx_prewarm_frames -= 1
		if _cinema_vfx_prewarm_frames == 1:
			# 1-frame invisible tiny scale=0.0001 GPU warm-up touching SH_CINEMA_DUST, SH_CINEMA_SPARK, VTOL flare & Amber Sill -> eliminates @f1 100ms launch hitch!
			for pi in [0, 2]:
				if pi < _steam_puffs.size() and _steam_puffs[pi] != null:
					_steam_puffs[pi].scale = Vector3(0.0001, 0.0001, 0.0001); _steam_puffs[pi].visible = true
			if not _cinema_spark_pool.is_empty():
				var sm0 := _cinema_spark_pool[0]["node"] as MeshInstance3D
				sm0.scale = Vector3(0.0001, 0.0001, 0.0001); sm0.visible = true
			if _vtol_flare_disc != null:
				_vtol_flare_disc.scale = Vector3(0.0001, 0.0001, 0.0001); _vtol_flare_disc.visible = true
		elif _cinema_vfx_prewarm_frames == 0:
			for pi in [0, 2]:
				if pi < _steam_puffs.size() and _steam_puffs[pi] != null:
					_steam_puffs[pi].visible = false; _steam_puffs[pi].scale = Vector3.ONE
			if not _cinema_spark_pool.is_empty():
				var sm0 := _cinema_spark_pool[0]["node"] as MeshInstance3D
				sm0.visible = false; sm0.scale = Vector3.ONE
			if _vtol_flare_disc != null:
				_vtol_flare_disc.visible = false; _vtol_flare_disc.scale = Vector3.ONE
	if not is_physics_processing():
		return
	var dt := minf(delta, 0.05)
	if is_busy_transitioning():
		_time += dt
		_step_cinema_state(dt)
	elif _cinema_sparks_active:
		_step_cinema_sparks(dt)


func _physics_process(delta: float) -> void:
	if not is_busy_transitioning() or not Engine.is_in_physics_frame():
		_time += delta
	if (not visible) and state == State.DOCKED_IN_HANGAR and not is_busy_transitioning():
		speed_kmh = 0.0
		return
	if _console_ring_near and _console_ring_mat != null:
		_console_ring_mat.emission_energy_multiplier = 2.0 + 0.85 * sin(_time * 4.2)

	if _b1_inspect_flash_t > 0.0:
		_b1_inspect_flash_t = maxf(0.0, _b1_inspect_flash_t - delta)
		if _b1_inspect_flash_t <= 0.0:
			_b1_inspect_bay_idx = -1
	var boost := (1.0 if (alert_active or police_overdrive or auto_drive_ai_enabled or state == State.LAUNCHING or state == State.COMBINING_GATTAI or _b1_inspect_flash_t > 0.0) else (0.58 if (is_piloted_squad or is_piloted_patgyror) else (0.35 if _b1_walk_visible else 0.0)))
	if _patgyror_police_fx != null and is_instance_valid(_patgyror_police_fx):
		_patgyror_police_fx.visible = not (is_piloted_patgyror and is_first_person)
	if _squad_police_rig != null:
		var squad_vis := visible and _squad_root != null and _squad_root.visible and state != State.COMBINED_ROBO_45M
		var squad_deployed := squad_vis and state != State.DOCKED_IN_HANGAR
		var b1_glints := squad_vis and _b1_walk_visible
		# 3-Tier Film-True Budget + Active Vehicle Real Lights (<=4 total shadowless lights!):
		#   - Active piloted vehicle (#01..#05) ALWAYS casts budgeted real headlight + flashing crimson patolamp when patrolling/night/overdrive!
		var act_l_idx := 1 if is_piloted_patgyror else (active_vehicle_idx if is_piloted_squad else -1)
		_squad_police_rig.set_active_light_vehicle(act_l_idx, true)
		# Drive #05 PatSignaler iconic 3-lamp Traffic Signal directly from real physics (Green drive / Yellow turn-drift / Flashing Red brake-STOP!)
		if is_piloted_squad and active_vehicle_idx == 4:
			if _sq_shield_t > 0.0 or _veh_brake_01[4] > 0.30 or speed_kmh < 2.0:
				_squad_police_rig.set_traffic_signal_override(2, _sq_shield_t > 0.0 or _veh_brake_01[4] > 0.30)
			elif absf(_veh_slip_rad[4]) > 0.10 or absf(lead_steer_rad) > 0.28 or _veh_rev_01[4] > 0.15:
				_squad_police_rig.set_traffic_signal_override(1, false)
			else:
				_squad_police_rig.set_traffic_signal_override(0, false)
		elif _veh_brake_01[4] > 0.35:
			_squad_police_rig.set_traffic_signal_override(2, true)
		else:
			_squad_police_rig.set_traffic_signal_override(-1, false)
		var squad_real := squad_deployed and (env_night_factor >= 0.12 or alert_active or police_overdrive or is_piloted_squad or is_piloted_patgyror)
		if squad_vis:
			_squad_police_rig.step(delta, _time, boost, env_night_factor, squad_real, squad_deployed or b1_glints)
		else:
			_squad_police_rig.set_real_lights_enabled(false)

	_step_ai_support_fx(delta)
	_step_patgyror_combat_vfx(delta)
	_step_tire_smoke(delta)
	_step_tire_skidmarks(delta)
	if _pg_shield_pulse_t > 0.0:
		_pg_shield_pulse_t = maxf(0.0, _pg_shield_pulse_t - delta)
		if _pg_shield_pulse_t <= 0.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			set_patgyror_shield_held(false)
	if _v1_blaster_cd > 0.0:
		_v1_blaster_cd = maxf(0.0, _v1_blaster_cd - delta)
	_sq_f_cd = maxf(0.0, _sq_f_cd - delta)
	_sq_t_cd = maxf(0.0, _sq_t_cd - delta)
	_sq_r_cd = maxf(0.0, _sq_r_cd - delta)
	_sq_shield_t = maxf(0.0, _sq_shield_t - delta)
	_sq_ram_t = maxf(0.0, _sq_ram_t - delta)
	if _sq_mark_t > 0.0:
		_sq_mark_t = maxf(0.0, _sq_mark_t - delta)
		if _sq_mark_t <= 0.0:
			_sq_mark_target = null
	if is_piloted_squad:
		sq_gauge = minf(100.0, sq_gauge + 2.8 * delta)
	if _v1_board_ring != null:
		var show_br := (state == State.PATSTRIKER_01_SOLO or state == State.SQUAD_5_VEHICLES) and (not is_piloted_squad) and (not is_piloted_patgyror) and (not auto_drive_ai_enabled) and (not _qa_pose_frozen)
		_v1_board_ring.visible = show_br
		if _v1_board_lbl != null:
			_v1_board_lbl.visible = show_br
		if show_br and _v1_board_ring_mat != null:
			_v1_board_ring_mat.emission_energy_multiplier = 1.75 + 0.95 * sin(_time * 4.5)

	if state == State.DOCKED_IN_HANGAR or state == State.COMBINED_ROBO_45M:
		speed_kmh = 0.0
		if _patgyror_gear_retract_01 > 0.005:
			_set_patgyror_gear_retract(0.0)
		if absf(_pg_pod_tilt_x) > 0.002:
			_set_patgyror_pod_tilt(0.0)
		_update_patgyror_afterburners(0.0, false)
		return

	# Auto-retract #02 landing gear smoothly once clearing low 2004 TV VTOL liftoff (`crwl_034`: gear & nose searchlight stay extended up to 7.5m, fully tucked by 15.5m cruise!)
	if state != State.DOCKED_IN_HANGAR and state != State.COMBINED_ROBO_45M and _vehicles.size() > 1 and is_instance_valid(_vehicles[1]):
		var alt2 := _vehicles[1].global_position.y
		var want_r := clampf((alt2 - 7.5) / 8.0, 0.0, 1.0)
		if absf(want_r - _patgyror_gear_retract_01) > 0.004:
			_set_patgyror_gear_retract(lerpf(_patgyror_gear_retract_01, want_r, minf(1.0, delta * 5.2)))
		if not is_piloted_patgyror:
			_update_patgyror_afterburners(clampf(alt2 / 24.0, 0.0, 0.65), false)

	if is_busy_transitioning():
		# Live gameplay steps all cinema states at full 120–167Hz in _process(); keep deterministic fallback when manual test scripts invoke _physics_process directly!
		if not Engine.is_in_physics_frame():
			_step_cinema_state(delta)
	elif state == State.SQUAD_5_VEHICLES or state == State.PATSTRIKER_01_SOLO:
		if is_piloted_patgyror and state == State.SQUAD_5_VEHICLES:
			_step_patgyror_flight(delta)
		else:
			_step_squad_driving(delta)


func _finish_launch_sequence(final_yaw: float) -> void:
	_set_all_vehicles_visible(true)
	_set_vtol_flare(false)
	_set_hq_steam_puffs(false)
	_set_patgyror_rotor_fold(0.0)
	if launch_mode == LaunchMode.CRAWLER_5BAY:
		_crwl_bay_open_cached = 0.0
		for di_c in range(5):
			_door_open_01[di_c] = 0.0
		if mecha != null and is_instance_valid(mecha):
			# Authentic 2004 TV (`crwl_034.jpg`): Clamshell doors & ramps seal 100% WHILE Twin 4x4 Emerald Beam Turrets STAY RAISED & LEVELED!
			mecha.set_crawler_bays_open(0.0, 0.0, 0.0, 0.0, 1.0)
	else:
		_apply_integrated_bay_doors(0.0, launch_mode)
	if mecha != null and is_instance_valid(mecha) and mecha.hq_interior != null:
		mecha.hq_interior.set_b1_cinema_visible(false)
	for i in range(5):
		_vehicles[i].rotation = Vector3(0.0, final_yaw, 0.0)
		if not (i == 1 and (_pending_autodrive_after_launch or (unmanned_ai_enabled and not _pending_pilot_after_launch and not _pending_combine_after_launch and not _pending_pilot_patgyror_after_launch))):
			_vehicles[i].global_position.y = 0.0
	_reset_vehicle_suspension(-1)
	state = State.SQUAD_5_VEHICLES
	if _pending_combine_after_launch:
		var want_pilot_r := _pending_pilot_after_combine
		_pending_combine_after_launch = false
		_pending_autodrive_after_launch = false
		state_changed.emit(state, get_state_short_label())
		request_combine_gattai(want_pilot_r)
	elif _pending_autodrive_after_launch or (unmanned_ai_enabled and not _pending_pilot_after_launch and not _pending_pilot_patgyror_after_launch):
		_pending_autodrive_after_launch = false
		_pending_pilot_after_launch = false
		auto_drive_ai_enabled = true
		_ai_wp_idx = _find_nearest_patrol_wp(get_lead_vehicle_pos())
		_ai_target_scan_t = 0.0
		state_changed.emit(state, get_state_short_label())
		launch_completed.emit(false)
		voice_line_triggered.emit(
			"AI 5 XE TỰ CHẠY · XUẤT KÍCH HOÀN TẤT!",
			"Đội 5 xe DekaMachine đã xuất kích & bật TỰ CHẠY TUẦN TRA MEGALO CITY + HỎA LỰC YỂM TRỢ! ([Shift+5]/[Shift+6] Tắt/Bật · [5] Thu hồi về Căn Cứ!)",
			4.8
		)
	elif _pending_pilot_patgyror_after_launch:
		_pending_pilot_patgyror_after_launch = false
		_pending_pilot_after_launch = false
		state_changed.emit(state, get_state_short_label())
		patgyror_flight_ready.emit()
	else:
		var want_pilot_s := _pending_pilot_after_launch
		_pending_pilot_after_launch = false
		active_vehicle_idx = clampi(_pending_pilot_vehicle_idx, 0, 4)
		if active_vehicle_idx == 1:
			active_vehicle_idx = 0
		state_changed.emit(state, get_state_short_label())
		launch_completed.emit(want_pilot_s)
		voice_line_triggered.emit(
			"ĐỘI HÌNH 5 DEKAMACHINE ĐÃ XUẤT KÍCH!",
			"5 Xe bánh lăn đã xuất kích! [6/7/8/9/0] Đổi lái từng xe #01–#05 · [X] Tách Đội · [Backspace/C] HỢP THỂ 45M · [Shift+5] AI 5 Xe · [Shift+H] Tắt/Thu Kho!",
			5.0
		)


func _step_launching_hq_flank(delta: float) -> void:
	## MODE 1 — THEATRICAL 4-CUT 2004 TOEI HQ SLIDING FLANKS + B1 VAULT LAUNCH (`lfel_003 -> lfel_side_06 -> lfel_side_08 -> lfel_011..012`, 6.00s, Zero-Clip 120Hz+!)
	_state_t += delta
	_cinema_prog_01 = clampf(_state_t / 6.00, 0.0, 1.0)
	var xf := _get_base_transform()
	var inv_xf := xf.affine_inverse()
	var byaw := _crwl_launch_yaw
	var deploy_lead := xf * Vector3(0.0, 0.0, _compute_safe_deploy_lead_z(xf, -88.0, -64.0))
	var chase_out := fposmod(_state_t * 1.45, 1.0)

	if _cue_cinema_once("hq_b1_chime", _state_t >= 0.04):
		if sfx != null:
			sfx.play_transform_sfx("tf_pa_chime", -3.0, 1.0, true)
			sfx.play_sfx("hq_door_servo", -2.5, 0.0, 0.94)
	if _cue_cinema_once("hq_b1_rev", _state_t >= 0.54):
		if sfx != null:
			sfx.play_transform_sfx("tf_crawler_engine_surge", -2.2, 1.06)

	if _state_t < 1.48:
		_cinema_title = "DEKABASE HQ · KHO NGẦM B1"
		_cinema_sub = "RÚT 5 GIÀN CẦU & MỞ CỬA HẦM · 5 XE DEKAMACHINE XUẤT KÍCH!"
		_cinema_slate = "SHOT H1 · lfel_003 B1 VAULT · 46°"
		_cinema_accent = Color(0.26, 0.92, 1.0)
		_set_patgyror_rotor_fold(1.0)
		var gu := _heavy_mech_ease(_state_t / 0.54)
		var tdu := _heavy_mech_ease((_state_t - 0.02) / 0.46)
		if mecha != null and mecha.hq_interior != null:
			mecha.hq_interior.set_b1_cinema_visible(true)
			mecha.hq_interior.set_b1_gantries_retract(gu)
			if mecha.hq_interior.has_method("set_b1_tunnel_doors_open"):
				mecha.hq_interior.set_b1_tunnel_doors_open(tdu)
		_set_vehicles_shadow_enabled(false)
		_set_all_vehicles_visible(true)
		# Strict Pre-Move Gate: vehicles roll ONLY AFTER overhead gantries (>=0.95) & B1 blast doors (>=0.95) have fully cleared (`t >= 0.56s`)!
		var b1_starts := [0.56, 0.64, 0.64, 0.72, 0.72]
		var b1_clear_ok := (gu >= 0.95 and tdu >= 0.95)
		for i in range(5):
			var surge_u := clampf((_state_t - float(b1_starts[i])) / 0.74, 0.0, 1.0) if b1_clear_ok else 0.0
			var ease_s := pow(surge_u, 1.85)
			var p0 := xf * Vector3(BAY_LOCAL_XS[i], -11.20, -6.0)
			# Cap B1 forward surge at Z=-24.8m so even 15.5m #03 PatRailer's nose (-32.5m) stays strictly inside B1 speedway (-42.5m) w/ 0 wall clip!
			var p1 := xf * Vector3(BAY_LOCAL_XS[i], -11.20, -24.8)
			_vehicles[i].global_position = p0.lerp(p1, ease_s)
			var squat := deg_to_rad(2.4) * sin(surge_u * PI)
			_vehicles[i].rotation = Vector3(squat, byaw, 0.0)
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.55)
			if _squad_police_rig != null:
				_squad_police_rig.set_vehicle_light_state(i, 0.0, 0.0, 0.0, 1.0)
		var cu := _smoothstep01(_state_t / 1.48)
		# Low diagonal floor-level B1 crane sweep (`lfel_003.jpg`) from crimson #01 foreground-right across #02..#05!
		_aim_cinema_world(
			xf * Vector3(lerpf(-25.2, +14.5, cu), lerpf(-8.4, -7.2, cu), lerpf(-21.0, -22.2, cu)),
			xf * Vector3(lerpf(+3.5, -5.5, cu), lerpf(-8.3, -8.0, cu), lerpf(-2.0, -14.5, cu)),
			lerpf(48.0, 44.0, cu)
		)
	elif _state_t < 2.50:
		_cinema_title = "DEKABASE HQ · TRƯỢT VỎ HÔNG"
		_cinema_sub = "XẢ HƠI ÁP SUẤT · MỞ HANG PHÓNG 8 ĐÈN NGƯỠNG HỔ PHÁCH!"
		_cinema_slate = "SHOT H2 · lfel_side_06 FLANK · 36°"
		_cinema_accent = Color(1.0, 0.72, 0.22)
		_set_patgyror_rotor_fold(1.0)
		if mecha != null and mecha.hq_interior != null:
			mecha.hq_interior.set_b1_cinema_visible(false)
		if not _hq_launch_quake_emitted:
			_hq_launch_quake_emitted = true
			ground_quake_impulse.emit(xf.origin, 0.56)
			_trigger_cinema_trauma(10.5, -6.5, 0.50)
			if sfx != null:
				sfx.play_transform_sfx("tf_hq_steam_vent", -0.8, 0.96)
				sfx.play_mecha_sfx("mecha_hydraulic", -2.0, 0.0, 0.88)
		var slide_u := clampf((_state_t - 1.48) / 0.86, 0.0, 1.0)
		var ease_sl := _heavy_mech_ease(slide_u)
		if _cue_cinema_once("hq_flank_lock", slide_u >= 0.92):
			_trigger_cinema_trauma(12.0, 7.2, 0.55)
			if sfx != null:
				sfx.play_transform_sfx("transform_lock_clank", -0.6, 0.92)
		_set_vehicles_shadow_enabled(true)
		_apply_integrated_bay_doors(ease_sl, LaunchMode.HQ_FLANK_B1, chase_out)
		_set_hq_steam_puffs(slide_u > 0.16, clampf((slide_u - 0.16) / 0.84, 0.0, 1.0))
		# Hold all 5 vehicles cleanly behind dark cavern backwall aligned to dead-center portal (`Z=-5.0m`, 0 stacking overlap!)
		for i in range(5):
			var sx := 1.0 if (i == 0 or i == 1 or i == 3) else -1.0
			var p_wait := xf * Vector3(sx * 11.2, 0.0, -5.0)
			_vehicles[i].visible = false
			_vehicles[i].global_position = p_wait
			_vehicles[i].rotation = Vector3(0.0, byaw + (-sx * PI * 0.5), 0.0)
			_veh_prev_pos[i] = p_wait
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.55)
		var cu2 := _smoothstep01((_state_t - 1.48) / 1.02)
		# Authoritative street-level worm's-eye lock (`lfel_side_06`) framing FULL 68m HQ (Dog Head + blue atrium + S.P.D. shoulder + pitch-black cavern + 8 crisp amber studs)!
		var look2 := xf * Vector3(+8.0, lerpf(28.0, 26.5, cu2), -2.0)
		_aim_cinema_world(
			xf * Vector3(lerpf(+82.0, +86.0, cu2), lerpf(7.5, 9.5, cu2), lerpf(-56.0, -62.0, cu2)),
			look2,
			lerpf(44.0, 42.0, cu2)
		)
	else:
		# True Per-Flank Staggered Zero-Clip 2-Stage C1 Breakout (`+X`: #01 -> #02 folded VTOL -> #04; `-X`: #03 -> #05):
		#   Segment 1 (eu in [0..0.34]): Dead-perpendicular clearance out of Z=-5.0m amber portal (`|X|=13.8 -> 29.0m`, >4.3m clear of front bulkhead & >5.3m clear of retracted flank!)
		#   Segment 2 (eu in [0.34..1.00]): C1-continuous wide curve (`|X| >= 30.9m` past front paw Z=-22.2m!) into V-formation!
		var st_times := [2.45, 3.25, 2.60, 4.05, 3.45]
		var all_done := true
		var portal_clear_for_seal := true
		for i in range(5):
			var st_t: float = float(st_times[i])
			var sx := 1.0 if (i == 0 or i == 1 or i == 3) else -1.0
			if _state_t < st_t:
				all_done = false
				portal_clear_for_seal = false
				_vehicles[i].visible = false
				continue
			var was_hidden := not _vehicles[i].visible
			var u := clampf((_state_t - st_t) / 1.55, 0.0, 1.0)
			if u < 1.0:
				all_done = false
			var eu := _punchy_launch_ease(u)
			var half_li: float = (VEH_HULL_BOXES[i] as Vector3).z * 0.5
			# Strict Zero-Backwall & Zero-Paw-Corner Geometry:
			#   - Rear bumper starts strictly outside `|X| = 12.1m` cavern backwall (`start_x = 12.5 + half_li`) -> 0.00m F1 Atrium clipping!
			#   - Travels dead-perpendicular along `Z = -5.0m` until rear tail completely clears `|X| = 22.5m` flank portal (`clear_x = 23.6 + half_li`)!
			#   - Sweeps past front paw corner `(+-22.5, -23.6)` and cuts INSIDE open 48m Front Plaza Apron (`|X| <= 18.0m` before `Z = -38.6m`) -> 0.00m curb/guardrail/lamp clip!
			var start_x := 12.5 + half_li
			var clear_x := 25.0 + half_li
			var p_cur: Vector3
			var tan_v: Vector3
			if eu < 0.34:
				var s1 := eu / 0.34
				p_cur = xf * Vector3(sx * lerpf(start_x, clear_x, s1), 0.0, -5.0)
				tan_v = xf.basis * Vector3(sx * (clear_x - start_x), 0.0, 0.0)
			else:
				var s2 := (eu - 0.34) / 0.66
				var q0 := xf * Vector3(sx * clear_x, 0.0, -5.0)
				var q1 := xf * Vector3(sx * (clear_x + 1.6), 0.0, -25.5)
				var q2 := xf * Vector3(sx * (10.5 if (i == 3 or i == 4) else 7.5), 0.0, -39.0)
				var q3 := get_deployed_formation_pos(i, deploy_lead, byaw)
				p_cur = _bezier3(q0, q1, q2, q3, s2)
				tan_v = _bezier3_tan(q0, q1, q2, q3, s2)
			var loc_i := inv_xf * p_cur
			if absf(loc_i.x) < (23.8 + half_li) and loc_i.z > -24.0:
				portal_clear_for_seal = false
			if i == 1:
				# 2004 TV Zero-Ceiling-Clip Gate (`lfel_side_07`): #02 rolls cleanly on deployed gear (`y = 0.0m`) while rotors stay folded 90 deg inside cavern,
				# then unfolds twin rotors & climbs vertically ONLY AFTER full tail clearance `|X| >= 23.8 + half_li` (0.000m lintel/wall clip & no folded hovering!)
				var cleared_hq := (absf(loc_i.x) >= (23.8 + half_li)) or (loc_i.z < -24.0)
				var u_unfold := clampf((u - 0.34) / 0.22, 0.0, 1.0) if cleared_hq else 0.0
				_set_patgyror_rotor_fold(1.0 - _smoothstep01(u_unfold))
				var lift_u := clampf((u - 0.40) / 0.56, 0.0, 1.0) if cleared_hq else 0.0
				var lift_h := 22.0 if _pending_autodrive_after_launch else 9.2
				p_cur.y = lerpf(0.0, lift_h, _smoothstep01(lift_u)) if (_pending_autodrive_after_launch and cleared_hq) else (sin(lift_u * PI) * lift_h if cleared_hq else 0.0)
				if not cleared_hq:
					_last_hq_gyror_max_y_in_cavern = maxf(_last_hq_gyror_max_y_in_cavern, p_cur.y)
				_set_vtol_flare(cleared_hq and u < 0.90, p_cur + Vector3(0.0, -0.5, 0.0), clampf(0.42 + sin(lift_u * PI) * 0.85, 0.0, 1.0))
			if was_hidden:
				_vehicles[i].visible = true
				_vehicles[i].global_position = p_cur
				_veh_prev_pos[i] = p_cur
				_hq_launch_dust_t[i] = 0.74
				# 2004 TV (`lfel_012.jpg`): dense backlit white practical CO2 steam plumes bursting low across tarmac on BOTH flanks!
				if i != 1:
					for st_s: float in [-1.0, 1.0]:
						var st_w := xf * Vector3(sx * 20.5, 0.72, -5.0 + st_s * 2.8)
						var st_v := xf.basis * Vector3(sx * 9.5, 1.25, st_s * 2.4)
						_spawn_tire_smoke_puff(st_w, st_v, false, 1.32)
				if i == 0:
					_trigger_cinema_trauma(7.5, 4.2, 0.36)
					_spawn_cinema_sparks(xf * Vector3(+18.8, 0.25, -5.0), 6)
					if sfx != null:
						sfx.play_transform_sfx("tf_ignition_boom", -2.2, 1.08)
				elif i == 1 and sfx != null:
					sfx.play_mecha_sfx("mecha_turbine_shift", -2.5, 0.0, 1.16)
			else:
				_vehicles[i].global_position = p_cur
			if _hq_launch_dust_t[i] > 0.0:
				_hq_launch_dust_t[i] = maxf(0.0, _hq_launch_dust_t[i] - delta)
				var dslot := 2 + (i % 6)
				var d_frac := _hq_launch_dust_t[i] / 0.74
				_set_aux_mist_puff(dslot, d_frac > 0.02, xf * Vector3(sx * (19.5 + (1.0 - d_frac) * 6.0), 0.78 + (1.0 - d_frac) * 1.0, -5.0), d_frac * 0.98, Vector3(1.38, 0.58, 1.55))
			var d2 := Vector2(tan_v.x, tan_v.z)
			var steer_a := 0.0
			var roll_t := 0.0
			if d2.length() > 0.05 and u < 0.94:
				var ty := atan2(-d2.x, -d2.y)
				var dyaw := wrapf(ty - _vehicles[i].rotation.y, -PI, PI)
				steer_a = clampf(dyaw * 2.2, -0.45, 0.45)
				roll_t = clampf(-dyaw * 0.24, -deg_to_rad(4.2), deg_to_rad(4.2)) if i != 1 else clampf(-dyaw * 0.46, -deg_to_rad(15.0), deg_to_rad(15.0))
				_vehicles[i].rotation.y = ty if was_hidden else lerp_angle(_vehicles[i].rotation.y, ty, minf(1.0, delta * 9.5))
			else:
				_vehicles[i].rotation.y = lerp_angle(_vehicles[i].rotation.y, byaw, minf(1.0, delta * 8.5))
			# Realistic automotive pitch: rear squat on launch surge (`u < 0.28`) -> crisp braking nose-dive at stop (`u > 0.76`)!
			var pitch_t := 0.0
			if i == 1:
				pitch_t = deg_to_rad(-7.2) * sin(u * PI)
			elif u < 0.30:
				pitch_t = deg_to_rad(2.2) * sin((u / 0.30) * PI)
			elif u > 0.76:
				pitch_t = deg_to_rad(-1.6) * sin(((u - 0.76) / 0.24) * PI)
			_vehicles[i].rotation.x = lerpf(_vehicles[i].rotation.x, pitch_t, minf(1.0, delta * 9.0))
			_vehicles[i].rotation.z = lerpf(_vehicles[i].rotation.z, roll_t, minf(1.0, delta * 9.0))
			_spin_vehicle_wheels_and_rotors(i, delta, steer_a, 1.80)
			if _squad_police_rig != null:
				var brk_l := 1.0 if (u > 0.76 and u < 0.99 and i != 1) else 0.0
				_squad_police_rig.set_vehicle_light_state(i, brk_l, 0.0, steer_a, 1.0 if u < 0.85 else 0.35)

		# Hard Portal-Clearance Gate: auto-seal HQ sliding lower flanks ONLY AFTER ALL 5 vehicles clear |X| >= 26.5m (`t >= 5.20..6.00s`)!
		if _state_t >= 5.20 and portal_clear_for_seal:
			var seal_u := clampf((_state_t - 5.20) / 0.80, 0.0, 1.0)
			_apply_integrated_bay_doors(1.0 - _heavy_mech_ease(seal_u), LaunchMode.HQ_FLANK_B1, chase_out)
			if _cue_cinema_once("hq_seal_servo", seal_u >= 0.05):
				if sfx != null:
					sfx.play_mecha_sfx("mecha_hydraulic", -3.2, 0.0, 0.84)
			if seal_u >= 0.92 and not _hq_launch_seal_clanked:
				_hq_launch_seal_clanked = true
				_trigger_cinema_trauma(11.0, -5.5, 0.42)
				if sfx != null:
					sfx.play_mecha_sfx("mecha_step", -2.6, 0.0, 0.78)
					sfx.play_transform_sfx("transform_lock_clank", -1.4, 0.86)
		else:
			_apply_integrated_bay_doors(1.0, LaunchMode.HQ_FLANK_B1, chase_out)
		var fade_st := clampf(1.0 - (_state_t - 3.80) / 1.35, 0.0, 1.0)
		_set_hq_steam_puffs(fade_st > 0.02, fade_st)

		if _state_t < 3.90:
			# Cut 3 (`lfel_side_07..08`): Tight 38° telephoto portal-edge tracking framing dark cavern + 8 amber studs left & FULL un-cropped #01 PatStriker center-right!
			_cinema_title = "DEKAMACHINE BREAKOUT!!"
			_cinema_sub = "PATSTRIKER #01 & ĐỘI 5 XE XUYÊN MÀN HƠI NƯỚC NGƯỢC SÁNG!"
			_cinema_slate = "SHOT H3 · lfel_side_08 TELE · 38°"
			_cinema_accent = Color(1.0, 0.36, 0.24)
			var cu3a := _smoothstep01((_state_t - 2.50) / 1.40)
			var lead_look := (xf * Vector3(+22.0, 4.4, -7.5)).lerp(_vehicles[0].global_position + Vector3(0.0, 1.8, 0.0), 0.50)
			_aim_cinema_world(
				xf * Vector3(lerpf(+58.0, +54.0, cu3a), lerpf(5.4, 7.0, cu3a), lerpf(-44.0, -56.0, cu3a)),
				lead_look,
				lerpf(37.0, 39.0, cu3a),
				true
			)
		else:
			# Cut 4 (`lfel_011`): Low heroic front-3/4 street sweep framing FULL 68m HQ + Dog Head snout cleanly below top bar + ALL 5 vehicles!
			_cinema_title = "S.P.D. · ĐỘI HÌNH 5 XE XUẤT KÍCH!"
			_cinema_sub = "CHỮ V TÁC CHIẾN · KHÓA KÍN VỎ HÔNG DEKABASE HQ!"
			_cinema_slate = "SHOT H4 · lfel_011 HERO · 44°"
			_cinema_accent = Color(1.0, 0.84, 0.24)
			var cu3b := _smoothstep01((_state_t - 3.90) / 2.10)
			var look3 := xf * Vector3(lerpf(+4.0, 0.0, cu3b), lerpf(21.5, 24.5, cu3b), lerpf(-20.0, -32.0, cu3b))
			_aim_cinema_world(
				xf * Vector3(lerpf(+32.0, -24.0, cu3b), lerpf(5.6, 9.8, cu3b), lerpf(-112.0, -132.0, cu3b)),
				look3,
				lerpf(44.0, 45.0, cu3b)
			)
		if all_done and _state_t >= 6.00:
			_finish_launch_sequence(byaw)


func _step_launching_crawler(delta: float) -> void:
	## MODE 2 — THEATRICAL 5-CUT 2004 TOEI CRAWLER 5-BAY CLAMSHELL LAUNCH (`crwl_009 -> crwl_032 -> crwl_031 -> crwl_033 -> crwl_034`, 6.45s, Strict Door-Before-Ramp & Zero-Clip!)
	_state_t += delta
	_cinema_prog_01 = clampf(_state_t / 6.45, 0.0, 1.0)
	var xf := _get_base_transform()
	var byaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else _crwl_launch_yaw
	var deploy_lead := xf * Vector3(0.0, 0.0, _compute_safe_deploy_lead_z(xf, -98.0, -76.0))
	var inv_xf_cr := xf.affine_inverse()

	# 8-Cue Theatrical Mechanical Foley & Camera Trauma Choreography!
	if _cue_cinema_once("cr_hip_vent", _state_t >= 0.03):
		_trigger_cinema_trauma(8.5, -5.0, 0.42)
		if sfx != null:
			sfx.play_transform_sfx("tf_hq_steam_vent", -0.6, 0.96)
	if _cue_cinema_once("cr_turrets_up", _state_t >= 0.12):
		if sfx != null:
			sfx.play_transform_sfx("tf_crawler_turret_lock", -0.8, 1.0)
	if _cue_cinema_once("cr_clamshell_lock", _state_t >= 0.86):
		_trigger_cinema_trauma(9.5, 5.8, 0.40)
		if sfx != null:
			sfx.play_transform_sfx("transform_lock_clank", -0.8, 0.94)
	if _cue_cinema_once("cr_ramp_slam", _state_t >= 1.60):
		ground_quake_impulse.emit(xf * Vector3(0.0, 0.0, -56.0), 0.65)
		_trigger_cinema_trauma(14.5, -8.0, 0.62)
		_spawn_cinema_sparks(xf * Vector3(0.0, 0.20, -62.5), 8)
		if sfx != null:
			sfx.play_transform_sfx("tf_crawler_wing_slam", -0.4, 1.06)

	if _state_t < 5.30:
		# STRICT MECHANICAL INTERLOCK (`crwl_009 -> 012 -> 032`):
		#   Stage A (0.04..0.88s): Turrets + Nose Canopy + 95-deg Front Wings + 106-deg Rear Doors open FIRST!
		#   Stage B (0.88..1.62s): Steel Viaduct Ramp '1' & Fold-Down Ramps deploy STRICTLY AFTER min(doors) >= 0.92 (0% door-vs-ramp self-clip!)
		var tur_u := _heavy_mech_ease((_state_t - 0.04) / 0.60)
		var nose_u := _heavy_mech_ease((_state_t - 0.06) / 0.78)
		var wing_u := _heavy_mech_ease((_state_t - 0.08) / 0.78)
		var rear_u := _heavy_mech_ease((_state_t - 0.10) / 0.78)
		var doors_min := minf(nose_u, minf(wing_u, rear_u))
		var ramp_u := _heavy_mech_ease((_state_t - 0.88) / 0.74) if doors_min >= 0.92 else 0.0
		for i in range(5):
			_door_open_01[i] = nose_u
		if mecha != null and is_instance_valid(mecha):
			mecha.set_crawler_bays_open(nose_u, wing_u, rear_u, ramp_u, tur_u)
		# Violent pressurized white hip steam jets (`crwl_009`) + Ramp '1' touchdown dust burst (`t=1.58..2.28s`)!
		var hip_s := sin(clampf(_state_t / 1.15, 0.0, 1.0) * PI)
		var h_dr := clampf(_state_t / 1.15, 0.0, 1.0)
		_set_aux_mist_puff(0, hip_s > 0.04, xf * Vector3(+(22.5 + h_dr * 6.5), 4.0 + h_dr * 1.4, -14.0), hip_s * 0.95, Vector3(1.5, 0.85, 1.7))
		_set_aux_mist_puff(1, hip_s > 0.04, xf * Vector3(-(22.5 + h_dr * 6.5), 4.0 + h_dr * 1.4, -14.0), hip_s * 0.95, Vector3(1.5, 0.85, 1.7))
		if _state_t >= 1.58 and _state_t < 2.28:
			var rd_f := 1.0 - clampf((_state_t - 1.58) / 0.70, 0.0, 1.0)
			_set_aux_mist_puff(2, rd_f > 0.03, xf * Vector3(0.0, 0.8 + (1.0 - rd_f) * 1.4, -62.5), rd_f * 0.95, Vector3(2.2, 0.65, 1.4))
		elif _state_t < 3.10:
			_set_aux_mist_puff(2, false)
	else:
		# STRICT SEQUENTIAL SEAL (`crwl_034.jpg` 2004 TV 1:1!): retract steel viaduct & fold-down ramps FIRST (`5.30..5.80s`), THEN close clamshell doors (`5.82..6.42s`)
		# WHILE keeping the Twin 4x4 Emerald Beam Turrets RAISED & LEVELED (`turrets_01 = 1.0`) for combat readiness!
		var r_close := 1.0 - _heavy_mech_ease((_state_t - 5.30) / 0.50)
		var d_close := 1.0 - _heavy_mech_ease((_state_t - 5.82) / 0.60) if r_close <= 0.005 else 1.0
		for i in range(5):
			_door_open_01[i] = d_close
		_crwl_bay_open_cached = d_close
		if mecha != null and is_instance_valid(mecha):
			mecha.set_crawler_bays_open(d_close, d_close, d_close, r_close, 1.0)
		_set_hq_steam_puffs(false)
		if d_close <= 0.06 and not _crwl_launch_seal_clanked:
			_crwl_launch_seal_clanked = true
			_trigger_cinema_trauma(11.5, 6.2, 0.45)
			if sfx != null:
				sfx.play_mecha_sfx("mecha_step", -2.6, 0.0, 0.78)
				sfx.play_transform_sfx("transform_lock_clank", -1.2, 0.86)

	if _state_t < 1.80:
		_set_patgyror_rotor_fold(1.0)
		_set_vtol_flare(false)
		var lift_off := mecha.get_crawler_bay01_lift_offset() if (mecha != null and is_instance_valid(mecha)) else 0.0
		for i in range(5):
			var p_loc := mecha.get_crawler_bay_local_dock(i) if mecha != null else Vector3.ZERO
			if i == 0:
				p_loc.y += lift_off
			var p_dk := xf * p_loc if mecha != null else get_bay_park_world_pos(i)
			_vehicles[i].global_position = p_dk
			_vehicles[i].rotation = Vector3(0.0, byaw, 0.0)
			_veh_prev_pos[i] = p_dk
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.30)
		if _state_t < 0.76:
			# Cut 1 (`crwl_009` + `crwl_012`): Dramatic upward 34° telephoto on venting hip steam & self-leveling 4×4 emerald beam turrets!
			_cinema_title = "DEKABASE CRAWLER · MỞ 5 KHOANG!"
			_cinema_sub = "XẢ HƠI THỦY LỰC · DỰNG PHÁO LỤC BẢO 4×4 TỰ CÂN BẰNG!"
			_cinema_slate = "SHOT C1 · crwl_012 TURRETS · 34°"
			_cinema_accent = Color(0.20, 1.0, 0.56)
			var c1 := _smoothstep01(_state_t / 0.76)
			_aim_cinema_world(
				xf * Vector3(lerpf(-42.0, -48.0, c1), lerpf(7.5, 11.5, c1), lerpf(-24.0, -34.0, c1)),
				xf * Vector3(0.0, lerpf(24.0, 29.0, c1), +14.0),
				lerpf(36.0, 33.0, c1)
			)
		else:
			# Cut 2 (`crwl_032`): Iconic low Under-Canopy 3-Bay Reveal framing #01 atop silver Ramp '1' + #04/#05 beneath 6 brow pin-spots!
			_cinema_title = "CRAWLER · HẠ CẦU THÉP SỐ 1!!"
			_cinema_sub = "NÂNG THANG 2 TRỤ PATSTRIKER #01 · MỞ 4 CÁNH VỎ SÒ 95°!"
			_cinema_slate = "SHOT C2 · crwl_032 CANOPY · 44°"
			_cinema_accent = Color(0.28, 0.92, 1.0)
			var c2 := _smoothstep01((_state_t - 0.76) / 1.04)
			_aim_cinema_world(
				xf * Vector3(lerpf(+8.5, +16.5, c2), lerpf(3.8, 4.8, c2), lerpf(-66.0, -75.0, c2)),
				xf * Vector3(0.0, lerpf(6.8, 6.2, c2), -28.0),
				lerpf(46.0, 42.0, c2)
			)
	elif _state_t < 3.10:
		# Cut 3 (`crwl_031`): Tight 30° telephoto Bay #02 Crimson-vs-Cyan VTOL Liftoff:
		#   Sub-phase A (vu in [0..0.40]): Pure lateral slide onto RearRamp_R helipad (`X=+12.4 -> +29.5m`, rotors 100% folded, >9.9m below ceiling!)
		#   Sub-phase B (vu in [0.40..1.00]): Vertical climb in open air (`X >= +29.5m`, >2.3m clear of Bay #02 roof & >5.9m clear of Turret R!) -> unfold cleanly!
		_cinema_title = "PAT GYROR #02 · PHẢN LỰC VTOL!!"
		_cinema_sub = "TRƯỢT RA BỆ ĐÁP · PHẢN LỰC XANH LAM CẤT CÁNH THẲNG ĐỨNG!"
		_cinema_slate = "SHOT C3 · crwl_031 VTOL · 30°"
		_cinema_accent = Color(0.18, 0.88, 1.0)
		var vu := clampf((_state_t - 1.80) / 1.30, 0.0, 1.0)
		if _cue_cinema_once("cr_vtol_ignite", vu >= 0.04):
			_trigger_cinema_trauma(8.0, 4.5, 0.35)
			if sfx != null:
				sfx.play_mecha_sfx("mecha_turbine_shift", -1.6, 0.0, 1.12)
				sfx.play_transform_sfx("tf_ignition_boom", -2.8, 1.22)
		var p2_loc: Vector3
		var ev_pitch := 0.0
		if vu < 0.40:
			var u_lat := _smoothstep01(vu / 0.40)
			p2_loc = Vector3(lerpf(+12.4, +29.5, u_lat), 5.18 + 0.85 * sin(u_lat * PI * 0.5), +22.18)
			_set_patgyror_rotor_fold(1.0)
		else:
			var u_clm := _smoothstep01((vu - 0.40) / 0.60)
			ev_pitch = u_clm
			p2_loc = _bezier3(
				Vector3(+29.5,  6.03, +22.18),
				Vector3(+31.5, 16.50, +22.18),
				Vector3(+31.0, 30.50, +17.50),
				Vector3(+24.0, 40.50,  +8.50),
				u_clm
			)
			# Unfold twin blue rotor pods ONLY in clear open air (`X >= +28.0m` & `Y >= 16.5m`, OR high above bay roof `Y >= 26.0m`)!
			var unfold_u := 1.0 if p2_loc.y >= 26.0 else (clampf((p2_loc.y - 16.5) / 9.5, 0.0, 1.0) if p2_loc.x >= 28.0 else 0.0)
			_set_patgyror_rotor_fold(1.0 - _smoothstep01(unfold_u))
		var p2_w := xf * p2_loc
		_vehicles[1].global_position = p2_w
		_vehicles[1].rotation = Vector3(deg_to_rad(-10.5) * ev_pitch, byaw, deg_to_rad(-5.5) * sin(ev_pitch * PI))
		_set_vtol_flare(true, p2_w + Vector3(0.0, -0.48, 0.0), clampf(0.48 + sin(vu * PI) * 0.95, 0.42, 1.0))
		for i in range(5):
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 2.5 if i == 1 else 1.0)
		var c3 := _smoothstep01(vu)
		_aim_cinema_world(
			xf * Vector3(lerpf(+48.0, +50.5, c3), lerpf(9.5, 24.0, c3), lerpf(+2.0, +12.5, c3)),
			p2_w + Vector3(0.0, 1.6, 0.0),
			lerpf(30.0, 32.0, c3),
			true
		)
	else:
		var bu := clampf((_state_t - 3.10) / 2.20, 0.0, 1.0)
		var eb := _punchy_launch_ease(bu)
		_set_patgyror_rotor_fold(0.0)
		if _cue_cinema_once("cr_all5_roar", bu >= 0.02):
			if sfx != null:
				sfx.play_transform_sfx("tf_crawler_engine_surge", -1.4, 1.04)

		# #01 PatStriker — True 2-Axle Wheelbase Solver over Ramp '1' Crest (-39.02m) + Damped Spring Tarmac Touchdown + Sparks!
		var z1 := lerpf(-27.02, -98.0, eb)
		var ax1 := _sample_two_axle_z(z1, 5.2, true)
		var td1 := exp(-pow((z1 + 62.61) / 3.4, 2.0))
		var td1_reb := sin(clampf((-z1 - 61.5) / 7.5, 0.0, 1.0) * TAU) * exp(-maxf(0.0, (-z1 - 61.5) * 0.28)) if z1 < -61.5 else 0.0
		var brake1 := deg_to_rad(-1.6) * sin(((bu - 0.78) / 0.22) * PI) if bu > 0.78 else 0.0
		_vehicles[0].global_position = xf * Vector3(0.0, maxf(0.0, ax1.x - td1 * 0.20 + td1_reb * 0.09), z1)
		_vehicles[0].rotation = Vector3(ax1.y + td1_reb * deg_to_rad(1.4) + brake1, byaw, 0.0)
		_set_aux_mist_puff(2, td1 > 0.10, xf * Vector3(0.0, 0.65, -63.2), td1 * 1.0, Vector3(2.0, 0.56, 1.35))
		if not _crwl_touchdown_puffed[0] and z1 <= -62.0:
			_crwl_touchdown_puffed[0] = true
			_trigger_cinema_trauma(9.5, -4.8, 0.38)
			_spawn_cinema_sparks(xf * Vector3(0.0, 0.22, -62.6), 7)
			for s_td: float in [-1.0, 1.0]:
				_spawn_skidmark_strip(xf * Vector3(s_td * 2.5, 0.0, -63.4), byaw, 1.05, 1.65, 0.62)
				_spawn_tire_smoke_puff(xf * Vector3(s_td * 2.6, 0.65, -63.0), xf.basis * Vector3(s_td * 2.8, 1.1, 3.2), false, 1.15)
			if sfx != null:
				sfx.play_sfx("dm_land", -6.2, 0.03, 0.88)

		# #02 PatGyror — Soars dramatically DIRECTLY OVER Crawler's 44m Dog Head (`crwl_034`: Y=48..52m >= +4m above ear tips!) before swooping cleanly to formation!
		var p2_dst := get_deployed_formation_pos(1, deploy_lead, byaw)
		var p2_start := xf * Vector3(+24.0, 40.5, +8.5)
		var p2_horiz_u := pow(eb, 1.35)
		var p2_cur := p2_start.lerp(p2_dst, p2_horiz_u)
		var end_y2 := 24.0 if _pending_autodrive_after_launch else 0.0
		var descend_2 := pow(clampf((bu - 0.62) / 0.38, 0.0, 1.0), 1.65)
		p2_cur.y = lerpf(40.5, end_y2, descend_2) + sin(clampf(bu / 0.88, 0.0, 1.0) * PI) * 11.5
		_vehicles[1].global_position = p2_cur
		_vehicles[1].rotation = Vector3(deg_to_rad(-10.5) * (1.0 - eb), byaw, deg_to_rad(-14.5) * sin(eb * PI))
		_set_vtol_flare(bu < 0.88, p2_cur + Vector3(0.0, -0.5, 0.0), maxf(0.0, 1.0 - bu * 1.12))

		# #03 PatRailer — Film-Canon NOSE-FIRST Breakout w/ Analytical Bay #03 Inner-Wall Yaw Guard (`x_rear <= -6.15m`, 0.00m wall slice!) + Jolt Skyscraper-Safe Port Lane!
		var p3_dst := get_deployed_formation_pos(2, deploy_lead, byaw)
		var p3_cur: Vector3
		var p3_yaw := byaw
		var p3_pitch := 0.0
		var p3_roll := 0.0
		var p3_steer := 0.0
		if eb < 0.38:
			var r3 := eb / 0.38
			var p3_a := Vector3(-12.4, 5.18, +22.18)
			var p3_b := Vector3(-19.0, 5.18, +21.60)
			var p3_c := Vector3(-31.5, 0.00, +19.20)
			var p3_d := Vector3(-39.5, 0.00, +16.80)
			var loc3 := _bezier3(p3_a, p3_b, p3_c, p3_d, r3)
			var tan3 := _bezier3_tan(p3_a, p3_b, p3_c, p3_d, r3)
			var h_dir3 := Vector2(tan3.x, tan3.z).normalized()
			var yf3 := _rear_ramp_l_surface_y(loc3.x + h_dir3.x * 4.8)
			var yr3 := _rear_ramp_l_surface_y(loc3.x - h_dir3.x * 4.8)
			var td3 := exp(-pow((loc3.x + 31.48) / 2.8, 2.0))
			loc3.y = maxf(0.0, 0.5 * (yf3 + yr3) - td3 * 0.14)
			p3_pitch = atan2(yf3 - yr3, 9.6)
			p3_cur = xf * loc3
			var wt3 := xf.basis * Vector3(h_dir3.x, 0.0, h_dir3.y)
			var ty3_raw := atan2(-wt3.x, -wt3.z)
			# Strict Bay #03 inner-wall yaw bound: keeps rear tail `loc3.x + 7.7*sin(rel_yaw) <= -6.15m` while inside Bay #03 (`x > -18.5m`)!
			var rel3 := wrapf(ty3_raw - byaw, -PI, PI)
			if loc3.x > -18.5:
				var max_sin := clampf((-6.15 - loc3.x) / 7.70, 0.0, 1.0)
				rel3 = clampf(rel3, -asin(max_sin), asin(max_sin))
			var ty3_d := byaw + rel3
			p3_yaw = lerp_angle(_vehicles[2].rotation.y, ty3_d, minf(1.0, delta * 9.5))
			p3_steer = clampf(wrapf(ty3_d - _vehicles[2].rotation.y, -PI, PI) * 2.0, -0.45, 0.45)
			_set_aux_mist_puff(3, td3 > 0.10, xf * Vector3(-32.0, 0.55, +19.2), td3 * 0.95, Vector3(1.5, 0.48, 1.9))
			if not _crwl_touchdown_puffed[2] and loc3.x <= -31.2:
				_crwl_touchdown_puffed[2] = true
				_spawn_cinema_sparks(xf * Vector3(-31.5, 0.20, +19.2), 5)
		else:
			var s3 := (eb - 0.38) / 0.62
			var port_x := minf(-56.0, _compute_safe_crawler_side_lane_x(xf, -1.0, true))
			# Keep #03 strictly behind Z=+18.2m until clearing outer tip of swung-open 95-deg FrontWing_L (-49.5m) -> 0.00m wing pod pinch!
			var q0 := xf * Vector3(-39.5, 0.0, +16.8)
			var q1 := xf * Vector3(port_x, 0.0, +18.2)
			var q2 := xf * Vector3(port_x - 2.0, 0.0, -46.0)
			p3_cur = _bezier3(q0, q1, q2, p3_dst, s3)
			var t3 := _bezier3_tan(q0, q1, q2, p3_dst, s3)
			var t3_2d := Vector2(t3.x, t3.z)
			if t3_2d.length() > 0.05 and s3 < 0.94:
				var ty3 := atan2(-t3_2d.x, -t3_2d.y)
				var dy3 := wrapf(ty3 - _vehicles[2].rotation.y, -PI, PI)
				p3_steer = clampf(dy3 * 2.2, -0.45, 0.45)
				p3_roll = clampf(-dy3 * 0.22, -deg_to_rad(3.8), deg_to_rad(3.8))
				p3_yaw = lerp_angle(_vehicles[2].rotation.y, ty3, minf(1.0, delta * 9.5))
			else:
				p3_yaw = lerp_angle(_vehicles[2].rotation.y, byaw, minf(1.0, delta * 8.5))
			if bu > 0.78:
				p3_pitch = deg_to_rad(-1.5) * sin(((bu - 0.78) / 0.22) * PI)
			_set_aux_mist_puff(3, false)
		_vehicles[2].global_position = p3_cur
		_vehicles[2].rotation = Vector3(
			lerpf(_vehicles[2].rotation.x, p3_pitch, minf(1.0, delta * 12.0)),
			p3_yaw,
			lerpf(_vehicles[2].rotation.z, p3_roll, minf(1.0, delta * 10.0))
		)
		_apply_ramp_wheel_grounding(0, inv_xf_cr, 0)
		_apply_ramp_wheel_grounding(2, inv_xf_cr, 2)

		# #04 PatArmor & #05 PatSignaler — Dead-Straight 2-Axle Descent down FrontRamp_R/L past Z=-49.5m, THEN Boulevard-Safe Bezier Merge (`|X| <= 14.8m` -> 0.00m curb/guardrail/lamp clip!)
		for idx_f in [3, 4]:
			var sx := 1.0 if idx_f == 3 else -1.0
			var pf_dst := get_deployed_formation_pos(idx_f, deploy_lead, byaw)
			var pf_cur: Vector3
			var pf_pitch := 0.0
			var pf_roll := 0.0
			var pf_yaw := byaw
			var pf_steer := 0.0
			if eb < 0.42:
				var rf := eb / 0.42
				var zf := lerpf(-26.62, -49.5, rf)
				var axf := _sample_two_axle_z(zf, 4.4, false)
				pf_cur = xf * Vector3(sx * 11.5, axf.x, zf)
				pf_pitch = axf.y
			else:
				var sf := (eb - 0.42) / 0.58
				var b0 := xf * Vector3(sx * 11.5, 0.0, -49.5)
				var b1 := xf * Vector3(sx * 12.6, 0.0, -60.0)
				var b2 := xf * Vector3(sx * 14.8, 0.0, -70.0)
				pf_cur = _bezier3(b0, b1, b2, pf_dst, sf)
				var tf := _bezier3_tan(b0, b1, b2, pf_dst, sf)
				var tf2 := Vector2(tf.x, tf.z)
				if tf2.length() > 0.05 and sf < 0.94:
					var tyf := atan2(-tf2.x, -tf2.y)
					var dyf := wrapf(tyf - _vehicles[idx_f].rotation.y, -PI, PI)
					pf_steer = clampf(dyf * 2.2, -0.45, 0.45)
					pf_roll = clampf(-dyf * 0.22, -deg_to_rad(3.5), deg_to_rad(3.5))
					pf_yaw = lerp_angle(_vehicles[idx_f].rotation.y, tyf, minf(1.0, delta * 9.5))
				else:
					pf_yaw = lerp_angle(_vehicles[idx_f].rotation.y, byaw, minf(1.0, delta * 8.5))
				if bu > 0.78:
					pf_pitch = deg_to_rad(-1.5) * sin(((bu - 0.78) / 0.22) * PI)
			_vehicles[idx_f].global_position = pf_cur
			_vehicles[idx_f].rotation = Vector3(
				lerpf(_vehicles[idx_f].rotation.x, pf_pitch, minf(1.0, delta * 12.0)),
				pf_yaw,
				lerpf(_vehicles[idx_f].rotation.z, pf_roll, minf(1.0, delta * 9.5))
			)
			_apply_ramp_wheel_grounding(idx_f, inv_xf_cr, 1)
			_spin_vehicle_wheels_and_rotors(idx_f, delta, pf_steer, 1.80)

		_spin_vehicle_wheels_and_rotors(0, delta, 0.0, 1.85)
		_spin_vehicle_wheels_and_rotors(1, delta, 0.0, 2.30)
		_spin_vehicle_wheels_and_rotors(2, delta, p3_steer, 1.85)
		if _squad_police_rig != null:
			var brk_cr := 1.0 if (bu > 0.78 and bu < 0.99) else 0.0
			for li_c in range(5):
				_squad_police_rig.set_vehicle_light_state(li_c, brk_cr if li_c != 1 else 0.0, 0.0, p3_steer if li_c == 2 else 0.0, 1.0 if bu < 0.86 else 0.45)

		if _state_t < 4.25:
			# Cut 4 (`crwl_033`): High unobstructed wide 5-way hero breakout crane framing ALL 5 vehicles simultaneously (#01 Ramp '1', #02 airborne above Dog Head, #03 on RearRamp_L, #04/#05 on Front Ramps)!
			_cinema_title = "ALL 5 DEKAMACHINES · XUẤT KÍCH ĐỒNG LOẠT!!"
			_cinema_sub = "PATSTRIKER LAO CẦU SỐ 1 · #03 BÁM CẦU THÉP TRÁI · #04/#05 KẸP SƯỜN!"
			_cinema_slate = "SHOT C4 · crwl_033 HERO 5X · 54°"
			_cinema_accent = Color(1.0, 0.84, 0.24)
			var c4 := _smoothstep01((_state_t - 3.10) / 1.15)
			var look4 := xf * Vector3(-4.0, lerpf(21.5, 24.5, c4), lerpf(-14.0, -24.0, c4))
			_aim_cinema_world(
				xf * Vector3(lerpf(-82.0, -74.0, c4), lerpf(38.0, 40.0, c4), lerpf(-86.0, -96.0, c4)),
				look4,
				lerpf(55.0, 56.0, c4)
			)
		else:
			# Cut 5 (`crwl_034`): Centered on open Central Boulevard (`X=+14..+18m`, ZERO sidewalk trees!) looking UP across FULL Crawler Dog Head + airborne #02 PatGyror soaring directly overhead!
			_cinema_title = "PAT GYROR · VƯỢT ĐẦU CHÓ DEKABASE!!"
			_cinema_sub = "ĐỘI HÌNH 5 XE VÀO VỊ TRÍ · THU CẦU & ĐÓNG KÍN 5 KHOANG!"
			_cinema_slate = "SHOT C5 · crwl_034 FLYOVER · 42°"
			_cinema_accent = Color(0.24, 0.94, 1.0)
			var c5 := _smoothstep01((_state_t - 4.25) / 2.20)
			var look5 := p2_cur.lerp(xf * Vector3(0.0, 26.0, -14.0), lerpf(0.45, 0.72, c5))
			_aim_cinema_world(
				xf * Vector3(lerpf(+14.0, +19.5, c5), lerpf(5.8, 10.5, c5), lerpf(-106.0, -122.0, c5)),
				look5,
				lerpf(42.0, 44.0, c5),
				false
			)

		if _state_t >= 6.45:
			_finish_launch_sequence(byaw)


func _step_launching_robo_aux(delta: float) -> void:
	## MODE 3 — RAPID AUXILIARY FLANK SCRAMBLE FROM 88.5M DEKABASE ROBO (spawns strictly clear of 88.5m Robo's lower calves/legs!)
	_state_t += delta
	_cinema_prog_01 = clampf(_state_t / 2.05, 0.0, 1.0)
	var xf := _get_base_transform()
	var byaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else _crwl_launch_yaw
	var u := clampf(_state_t / 2.05, 0.0, 1.0)
	var eu := _punchy_launch_ease(u)
	var deploy_lead := xf * Vector3(0.0, 0.0, _compute_safe_deploy_lead_z(xf, -68.0, -48.0))
	_set_hq_steam_puffs(u < 0.72, sin(clampf(u / 0.72, 0.0, 1.0) * PI))
	var aux_zs := [-18.0, -2.0, -16.0, +14.0, +2.0]
	for i in range(5):
		var sx := 1.0 if (i == 0 or i == 1 or i == 3) else -1.0
		var p0 := xf * Vector3(sx * 30.0, 0.0, float(aux_zs[i]))
		var p1 := xf * Vector3(sx * 24.0, 0.0, -34.0)
		var p2 := get_deployed_formation_pos(i, deploy_lead, byaw)
		var p_cur := p0.lerp(p1, eu / 0.45) if eu < 0.45 else p1.lerp(p2, (eu - 0.45) / 0.55)
		if i != 1:
			var chk_ra := _resolve_city_wall_box_only(i, p_cur, _vehicles[i].rotation.y)
			if bool(chk_ra["hit"]):
				p_cur = chk_ra["pos"] as Vector3
		if i == 1:
			p_cur.y = lerpf(4.0, 26.0, eu)
			_set_vtol_flare(true, p_cur + Vector3(0.0, -0.5, 0.0), 0.9)
		var prev := _vehicles[i].global_position
		_vehicles[i].global_position = p_cur
		var d2 := Vector2(p_cur.x - prev.x, p_cur.z - prev.z)
		if d2.length() > 0.02:
			_vehicles[i].rotation.y = lerp_angle(_vehicles[i].rotation.y, atan2(-d2.x, -d2.y), minf(1.0, delta * 8.0))
		_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.8)
	var look_ra := xf * Vector3(0.0, 10.0, -34.0)
	_aim_cinema_world(xf * Vector3(+41.0, 22.0, -74.0), look_ra, 40.0)
	if u >= 1.0:
		_finish_launch_sequence(byaw)


func _reset_vehicle_suspension(idx: int = -1) -> void:
	for i in range(5):
		if idx >= 0 and i != idx:
			continue
		_veh_vel[i] = Vector3.ZERO
		_veh_prev_fwd_spd[i] = 0.0
		_veh_heave_y[i] = 0.0
		_veh_heave_vel[i] = 0.0
		_veh_pitch[i] = 0.0
		_veh_pitch_vel[i] = 0.0
		_veh_roll[i] = 0.0
		_veh_roll_vel[i] = 0.0
		_veh_yaw_vel[i] = 0.0
		_veh_slip_rad[i] = 0.0
		_veh_lat_g[i] = 0.0
		_veh_lon_g[i] = 0.0
		_veh_weight_f[i] = 0.5
		_veh_gear[i] = 1
		_veh_rpm_01[i] = 0.22
		_veh_shift_cd[i] = 0.0
		_veh_smoke_cd[i] = 0.0
		_veh_skid_cd[i] = 0.0
		_veh_drift_sfx_cd[i] = 0.0
		_veh_brake_sfx_cd[i] = 0.0
		_veh_brake_01[i] = 0.0
		_veh_rev_01[i] = 0.0
		_veh_abs_active[i] = false
		_veh_tire_temp[i] = 0.18
		if _squad_police_rig != null:
			_squad_police_rig.set_vehicle_light_state(i, 0.0, 0.0, 0.0, 0.0)
		if i < _vehicles.size() and is_instance_valid(_vehicles[i]):
			_veh_prev_yaw_arr[i] = _vehicles[i].rotation.y
		if i < _veh_wheel_struts.size():
			for st in (_veh_wheel_struts[i] as Array):
				st["comp"] = 0.0
				st["vel"] = 0.0
				st["road_y"] = 0.0
				var sn := st["node"] as Node3D
				if sn != null and is_instance_valid(sn):
					sn.position.y = float(st["rest_y"])
				var wn := st.get("wheel_node", null) as Node3D
				if wn != null and is_instance_valid(wn):
					wn.scale = st.get("rest_scale", Vector3.ONE) as Vector3
					wn.rotation.z = 0.0
	if idx < 0 or idx == 1:
		_pg_was_airborne = false
		_pg_last_vy = 0.0
		_pg_detach_vy = 0.0
		_set_patgyror_pod_tilt(0.0)
	for si_r in range(5):
		if idx < 0 or si_r == idx:
			_veh_steer_cur[si_r] = 0.0


func _apply_vehicle_suspension_2nd_order(idx: int, delta: float, fwd_accel: float, lat_accel: float, base_y: float = 0.0, speed_mps: float = 0.0) -> void:
	## Authentic Per-Vehicle 2nd-Order Mass-Spring-Damper Chassis Suspension + Per-Wheel Strut Counter-Travel Grounding (28/28 tires stay glued to Y=0.000m)!
	if idx < 0 or idx >= _vehicles.size() or not is_instance_valid(_vehicles[idx]):
		return
	var v := _vehicles[idx]
	var vp: Dictionary = VEH_PHYS[idx]
	var sdt := minf(delta, 0.033)
	_veh_wall_cd[idx] = maxf(0.0, _veh_wall_cd[idx] - delta)
	_veh_ram_cd[idx] = maxf(0.0, _veh_ram_cd[idx] - delta)

	# Authentic outward body roll (-lat_accel) on heavy wheeled chassis + nose squat (+fwd_accel) / brake dive (-fwd_accel)!
	var tgt_pitch := clampf(fwd_accel * float(vp["pitch_g"]), -deg_to_rad(5.0), deg_to_rad(4.6))
	var tgt_roll := clampf(-lat_accel * float(vp["roll_g"]), -deg_to_rad(6.6), deg_to_rad(6.6))
	var k_h: float = float(vp["k_heave"])
	var d_h: float = float(vp["d_heave"])
	var k_p: float = float(vp["k_pitch"])
	var d_p: float = float(vp["d_pitch"])
	var k_r: float = float(vp["k_roll"])
	var d_r: float = float(vp["d_roll"])

	_veh_heave_vel[idx] += (-k_h * _veh_heave_y[idx] - d_h * _veh_heave_vel[idx]) * sdt
	_veh_heave_y[idx] = clampf(_veh_heave_y[idx] + _veh_heave_vel[idx] * sdt, -0.16, 0.26)
	_veh_pitch_vel[idx] += (-k_p * (_veh_pitch[idx] - tgt_pitch) - d_p * _veh_pitch_vel[idx]) * sdt
	_veh_pitch[idx] = clampf(_veh_pitch[idx] + _veh_pitch_vel[idx] * sdt, -deg_to_rad(6.8), deg_to_rad(6.8))
	_veh_roll_vel[idx] += (-k_r * (_veh_roll[idx] - tgt_roll) - d_r * _veh_roll_vel[idx]) * sdt
	_veh_roll[idx] = clampf(_veh_roll[idx] + _veh_roll_vel[idx] * sdt, -deg_to_rad(8.0), deg_to_rad(8.0))

	var ripple := 0.0
	if base_y < 0.15 and speed_mps > 2.2:
		var spd_01 := clampf(speed_mps / 22.0, 0.0, 1.0)
		ripple = sin(_time * (10.5 + speed_mps * 0.42) + float(idx) * 1.73) * float(vp["ripple"]) * spd_01
	var final_y := maxf(0.0, base_y + _veh_heave_y[idx] + ripple)
	v.global_position.y = final_y
	v.rotation.x = _veh_pitch[idx]
	v.rotation.z = _veh_roll[idx]

	# True Independent 28-Wheel 2nd-Order Spring-Damper Suspension (Asymmetric Bump/Rebound + Road Micro-Bumps + Tire Sidewall Squash & Dynamic Camber!):
	if idx < _veh_wheel_struts.size():
		var grounded := base_y < 0.25 and (idx != 1 or _patgyror_gear_retract_01 < 0.08)
		var sin_rx := sin(_veh_pitch[idx])
		var sin_rz := sin(_veh_roll[idx])
		var cos_y := cos(v.rotation.y)
		var sin_y := sin(v.rotation.y)
		var chassis_dy := final_y - base_y
		var k_strut := 162.0 if idx == 0 else (112.0 if idx == 2 else (138.0 if idx == 3 else 128.0))
		var d_bump := 15.5 if idx == 0 else (12.8 if idx == 2 else 14.0)
		var d_rebound := d_bump * 1.48 # Authentic hydraulic coilover: softer bump absorption, stiffer rebound control!
		var lat_g_norm := clampf(lat_accel / 18.0, -1.5, 1.5)
		var camber_max := deg_to_rad(2.2 if idx == 0 else (1.4 if idx == 2 else (3.6 if idx == 4 else 2.6)))
		var vpos := v.global_position
		var bump_heave_fb := 0.0
		var bump_roll_fb := 0.0
		var bump_pitch_fb := 0.0
		var n_struts := maxf(1.0, float((_veh_wheel_struts[idx] as Array).size()))
		for st in (_veh_wheel_struts[idx] as Array):
			var sn := st["node"] as Node3D
			if sn == null or not is_instance_valid(sn):
				continue
			var rest_y: float = float(st["rest_y"])
			var lx: float = float(st["lx"])
			var lz: float = float(st["lz"])
			var wn := st.get("wheel_node", null) as Node3D
			var rest_sc: Vector3 = st.get("rest_scale", Vector3.ONE) as Vector3
			if grounded:
				# Exact world (wx, wz) of this individual tire -> real axle-by-axle time-delayed bump wave!
				var wx := vpos.x + lx * cos_y + lz * sin_y
				var wz := vpos.z - lx * sin_y + lz * cos_y
				var road_y := _sample_road_micro_bump(wx, wz, speed_mps) if speed_mps > 0.6 else 0.0
				var prev_ry: float = float(st["road_y"])
				st["road_y"] = road_y
				var corner_dy := chassis_dy + lx * sin_rz - lz * sin_rx
				var tgt_comp := clampf(-corner_dy + road_y, -0.32, 0.38)
				var comp: float = float(st["comp"])
				var vel: float = float(st["vel"])
				var err := tgt_comp - comp
				var d_eff := d_bump if err >= 0.0 else d_rebound
				vel += (k_strut * err - d_eff * vel) * sdt
				comp = clampf(comp + vel * sdt, -0.34, 0.40)
				st["comp"] = comp
				st["vel"] = vel
				_last_max_strut_travel_m = maxf(_last_max_strut_travel_m, absf(comp))
				_last_road_bump_travel_m = maxf(_last_road_bump_travel_m, absf(road_y))
				sn.position.y = rest_y + comp / float(st["y_scale"])
				# Feed road-joint / curb impulse delta gently back into sprung chassis!
				var dry := clampf(road_y - prev_ry, -0.06, 0.06)
				bump_heave_fb += dry * 1.15
				bump_roll_fb += dry * signf(lx) * 0.42
				bump_pitch_fb -= dry * signf(lz) * 0.35
				# Volume-preserving tire sidewall squash under compression/cornering load + subtle dynamic camber flex!
				if wn != null and is_instance_valid(wn):
					var load_lat := clampf((1.0 if (lat_g_norm * lx > 0.0) else -0.45) * absf(lat_g_norm) * 0.35, -0.25, 0.48)
					var load_01 := clampf(0.28 + maxf(0.0, comp) * 2.1 + load_lat, 0.0, 1.35)
					var sq := clampf(load_01 * 0.036, 0.0, 0.048)
					wn.scale = Vector3(rest_sc.x * (1.0 + sq * 0.55), rest_sc.y * (1.0 - sq), rest_sc.z * (1.0 + sq * 0.25))
					var dyn_camber := clampf(-lat_g_norm * camber_max * 0.65 - signf(lx) * maxf(0.0, comp) * 0.09, -camber_max, camber_max)
					wn.rotation.z = lerpf(wn.rotation.z, dyn_camber, minf(1.0, delta * 12.0))
			else:
				st["comp"] = lerpf(float(st["comp"]), 0.0, minf(1.0, delta * 10.0))
				st["vel"] = 0.0
				st["road_y"] = 0.0
				sn.position.y = lerpf(sn.position.y, rest_y, minf(1.0, delta * 10.0))
				if wn != null and is_instance_valid(wn):
					wn.scale = wn.scale.lerp(rest_sc, minf(1.0, delta * 10.0))
					wn.rotation.z = lerpf(wn.rotation.z, 0.0, minf(1.0, delta * 10.0))
		if grounded and speed_mps > 2.0:
			_veh_heave_vel[idx] = clampf(_veh_heave_vel[idx] + bump_heave_fb / n_struts * 8.0, -3.5, 3.5)
			_veh_roll_vel[idx] = clampf(_veh_roll_vel[idx] + bump_roll_fb / n_struts * 3.5, -2.5, 2.5)
			_veh_pitch_vel[idx] = clampf(_veh_pitch_vel[idx] + bump_pitch_fb / n_struts * 3.0, -2.5, 2.5)


func _compute_veh_whisker_steer(idx: int, pos: Vector3, want_dir: Vector3, probe_dist: float = 22.0) -> Vector3:
	## 3-Ray Jolt Layer-1 Whisker Avoidance (Center + +-28 deg) + Live DekaBase Hull Repulsion!
	var d_xz := Vector3(want_dir.x, 0.0, want_dir.z)
	if d_xz.length_squared() < 0.0001:
		return Vector3.ZERO
	d_xz = d_xz.normalized()
	var steer := d_xz
	if get_world_3d() != null:
		var dss := get_world_3d().direct_space_state
		var origin := Vector3(pos.x, 2.2, pos.z)
		var left_d := d_xz.rotated(Vector3.UP, deg_to_rad(28.0))
		var right_d := d_xz.rotated(Vector3.UP, deg_to_rad(-28.0))
		var hit_c := dss.intersect_ray(_get_reusable_ray_query(origin, origin + d_xz * probe_dist, 1))
		var hit_l := dss.intersect_ray(_get_reusable_ray_query(origin, origin + left_d * (probe_dist * 0.85), 1))
		var hit_r := dss.intersect_ray(_get_reusable_ray_query(origin, origin + right_d * (probe_dist * 0.85), 1))
		if not hit_c.is_empty():
			var hn: Vector3 = hit_c["normal"]
			hn.y = 0.0
			if hn.length_squared() > 0.01:
				steer += hn.normalized() * 1.45
			if hit_l.is_empty() and not hit_r.is_empty():
				steer += left_d * 1.25
			elif hit_r.is_empty() and not hit_l.is_empty():
				steer += right_d * 1.25
			else:
				steer += (left_d if (idx % 2 == 0) else right_d) * 1.05
		if not hit_l.is_empty():
			var dl := origin.distance_to(hit_l["position"] as Vector3)
			steer += right_d * clampf((probe_dist * 0.85 - dl) / 14.0, 0.2, 1.15)
		if not hit_r.is_empty():
			var dr := origin.distance_to(hit_r["position"] as Vector3)
			steer += left_d * clampf((probe_dist * 0.85 - dr) / 14.0, 0.2, 1.15)
	var b_pos := _get_base_transform().origin
	var away_b := Vector3(pos.x - b_pos.x, 0.0, pos.z - b_pos.z)
	var bd := away_b.length()
	if bd > 0.1 and bd < 42.0:
		steer += (away_b / bd) * clampf((42.0 - bd) / 18.0, 0.2, 1.5)
	steer.y = 0.0
	return steer.normalized() if steer.length_squared() > 0.001 else d_xz


static func _closest_points_segments_2d(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2) -> Array[Vector2]:
	## Exact closed-form closest points between two 2D oriented chassis segments (0 allocations -> real OBB capsule clearance!).
	var d1 := a1 - a0
	var d2 := b1 - b0
	var r := a0 - b0
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 0.00001 and e <= 0.00001:
		return [a0, b0]
	if a <= 0.00001:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 0.00001:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if denom > 0.00001:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			else:
				s = 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	return [a0 + d1 * s, b0 + d2 * t]


func _get_vehicle_capsule_2d(idx: int) -> Dictionary:
	## True per-vehicle oriented 2D capsule dimensions matching real chassis width & length (ZERO nose/tail clipping, ZERO invisible side air-gaps!).
	var v := _vehicles[idx]
	var vp: Dictionary = VEH_PHYS[idx]
	var cap_r := clampf(float(vp["track_w"]) * 0.58, 3.0, 3.6)
	var seg_half := maxf(1.2, float(vp["wheelbase"]) * 0.62 - cap_r)
	var yaw := v.rotation.y
	var fwd2 := Vector2(-sin(yaw), -cos(yaw))
	var ctr := Vector2(v.global_position.x, v.global_position.z)
	return {"a": ctr - fwd2 * seg_half, "b": ctr + fwd2 * seg_half, "r": cap_r, "ctr": ctr, "seg_half": seg_half}


func _resolve_squad_pairwise_and_world_collisions(_delta: float, active_indices: Array[int]) -> void:
	## Oriented 2D Capsule-vs-Capsule Mass-Weighted Elastic Collision w/ Lever-Arm Yaw Torque + Solid Boss/Robo Deflection + Alienizer Bumper Ram!
	var n_act := active_indices.size()
	for a_i in range(n_act):
		var i: int = active_indices[a_i]
		if i < 0 or i >= _vehicles.size() or not is_instance_valid(_vehicles[i]):
			continue
		var vi := _vehicles[i]
		if i == 1 and vi.global_position.y > 3.5:
			continue
		var pi: Dictionary = VEH_PHYS[i]
		var inv_mi: float = 1.0 / float(pi["mass_t"])
		var inv_Ii: float = 1.0 / maxf(18.0, float(pi["mass_t"]) * float(pi["wheelbase"]) * float(pi["yaw_inert"]) * 0.32)
		var cap_i := _get_vehicle_capsule_2d(i)
		for a_j in range(a_i + 1, n_act):
			var j: int = active_indices[a_j]
			if j < 0 or j >= _vehicles.size() or not is_instance_valid(_vehicles[j]):
				continue
			var vj := _vehicles[j]
			if j == 1 and vj.global_position.y > 3.5:
				continue
			var pj: Dictionary = VEH_PHYS[j]
			var cap_j := _get_vehicle_capsule_2d(j)
			var pts := _closest_points_segments_2d(cap_i["a"] as Vector2, cap_i["b"] as Vector2, cap_j["a"] as Vector2, cap_j["b"] as Vector2)
			var ci: Vector2 = pts[0]
			var cj: Vector2 = pts[1]
			var dv2 := cj - ci
			var dist := dv2.length()
			var min_sep: float = float(cap_i["r"]) + float(cap_j["r"])
			if dist < min_sep:
				var nd2 := (dv2 / dist) if dist > 0.01 else Vector2(cos(float(i + j) * 0.9), sin(float(i + j) * 0.9))
				var nd := Vector3(nd2.x, 0.0, nd2.y)
				var pen := min_sep - dist
				var inv_mj: float = 1.0 / float(pj["mass_t"])
				var inv_Ij: float = 1.0 / maxf(18.0, float(pj["mass_t"]) * float(pj["wheelbase"]) * float(pj["yaw_inert"]) * 0.32)
				var inv_sum := inv_mi + inv_mj
				var wi := inv_mi / inv_sum
				var wj := inv_mj / inv_sum
				vi.global_position.x -= nd.x * pen * wi
				vi.global_position.z -= nd.z * pen * wi
				vj.global_position.x += nd.x * pen * wj
				vj.global_position.z += nd.z * pen * wj
				# Re-clamp BOTH separated vehicles against Layer-1 walls & DekaBase OBB so colliding cars NEVER shove each other through buildings or base armor!
				var ci_safe := _clamp_safe_ground_phys(i, vi.global_position, vi.global_position, false)
				vi.global_position.x = (ci_safe["pos"] as Vector3).x
				vi.global_position.z = (ci_safe["pos"] as Vector3).z
				var cj_safe := _clamp_safe_ground_phys(j, vj.global_position, vj.global_position, false)
				vj.global_position.x = (cj_safe["pos"] as Vector3).x
				vj.global_position.z = (cj_safe["pos"] as Vector3).z
				# Refresh cap_i after separation so subsequent pairs see accurate updated position
				cap_i = _get_vehicle_capsule_2d(i)
				# True 2D hull surface contact point & lever arms (r_i, r_j) -> realistic off-center PIT yaw spin torque & mass-weighted elastic bounce!
				var p_contact := ((ci + nd2 * float(cap_i["r"])) + (cj - nd2 * float(cap_j["r"]))) * 0.5
				var ri_2 := p_contact - Vector2(vi.global_position.x, vi.global_position.z)
				var rj_2 := p_contact - Vector2(vj.global_position.x, vj.global_position.z)
				# 2D angular velocity contribution at contact point in Godot right-handed +Y-up XZ plane:
				# omega = (0, w, 0), r = (rx, 0, rz) => omega x r = (+w * rz, 0, -w * rx), torque_y = (r x J)_y = rz * Jx - rx * Jz!
				var v_ci := Vector2(_veh_vel[i].x + _veh_yaw_vel[i] * ri_2.y, _veh_vel[i].z - _veh_yaw_vel[i] * ri_2.x)
				var v_cj := Vector2(_veh_vel[j].x + _veh_yaw_vel[j] * rj_2.y, _veh_vel[j].z - _veh_yaw_vel[j] * rj_2.x)
				var rel_v2 := v_cj - v_ci
				var vn := rel_v2.dot(nd2)
				if vn < 0.0:
					var rixn := ri_2.y * nd2.x - ri_2.x * nd2.y
					var rjxn := rj_2.y * nd2.x - rj_2.x * nd2.y
					var eff_inv := inv_sum + rixn * rixn * inv_Ii + rjxn * rjxn * inv_Ij
					var restitution := 0.28
					var j_imp := -(1.0 + restitution) * vn / maxf(0.0001, eff_inv)
					_veh_vel[i] -= nd * (j_imp * inv_mi)
					_veh_vel[j] += nd * (j_imp * inv_mj)
					_veh_yaw_vel[i] = clampf(_veh_yaw_vel[i] - rixn * j_imp * inv_Ii * 0.65, -2.4, 2.4)
					_veh_yaw_vel[j] = clampf(_veh_yaw_vel[j] + rjxn * j_imp * inv_Ij * 0.65, -2.4, 2.4)
					if i == active_vehicle_idx and is_piloted_squad:
						lead_speed_mps = _veh_vel[i].dot(-vi.global_transform.basis.z)
					elif j == active_vehicle_idx and is_piloted_squad:
						lead_speed_mps = _veh_vel[j].dot(-vj.global_transform.basis.z)
					if absf(vn) > 3.2:
						var imp_s := clampf(absf(vn) / 14.0, 0.35, 1.45)
						_veh_heave_vel[i] -= 0.72 * imp_s * wi * 2.0
						_veh_heave_vel[j] -= 0.72 * imp_s * wj * 2.0
						_veh_roll_vel[i] += clampf(vn * 0.075 * wi * 2.0, -1.2, 1.2)
						_veh_roll_vel[j] -= clampf(vn * 0.075 * wj * 2.0, -1.2, 1.2)
						_veh_pitch_vel[i] += clampf(absf(vn) * 0.045 * wi * 2.0, 0.0, 0.65)
						_veh_pitch_vel[j] += clampf(absf(vn) * 0.045 * wj * 2.0, 0.0, 0.65)
						if absf(vn) > 5.0 and _veh_wall_cd[i] <= 0.0 and _veh_wall_cd[j] <= 0.0:
							_veh_wall_cd[i] = 0.28
							_veh_wall_cd[j] = 0.28
							_spawn_cinema_sparks(Vector3(p_contact.x, 1.8, p_contact.y), 5)
							if sfx != null and (is_piloted_squad or vi.global_position.distance_to(_observer_world_pos) < 90.0):
								sfx.play_mecha_sfx("mecha_armor_hit", -6.0, 0.05, 1.18)
				_last_pairwise_sep_count += 1

	var now_s := float(Time.get_ticks_msec()) * 0.001
	if get_tree() != null and (now_s - _phys_col_cache_t >= 0.75 or (_phys_dummies_cache.is_empty() and _phys_mechas_cache.is_empty())):
		_phys_col_cache_t = now_s
		_phys_dummies_cache = get_tree().get_nodes_in_group("training_dummies")
		_phys_mechas_cache = get_tree().get_nodes_in_group("giant_mechas")

	for idx in active_indices:
		if idx < 0 or idx >= _vehicles.size() or not is_instance_valid(_vehicles[idx]):
			continue
		var v := _vehicles[idx]
		if idx == 1 and v.global_position.y > 4.0:
			continue
		var vrad: float = float(VEH_PHYS[idx]["rad"])
		var vspd := Vector2(_veh_vel[idx].x, _veh_vel[idx].z).length()
		var vfwd := -v.global_transform.basis.z
		for n in _phys_dummies_cache:
			if not is_instance_valid(n) or not (n is TrainingDummy):
				continue
			var d := n as TrainingDummy
			if not d.entity_enabled or d.is_ko:
				continue
			var rel := Vector3(d.global_position.x - v.global_position.x, 0.0, d.global_position.z - v.global_position.z)
			var dist := rel.length()
			if d.preset == TrainingDummy.Preset.ALIENIZER_TROOPER:
				if dist < (vrad + 2.2) and vspd > 6.5 and _veh_ram_cd[idx] <= 0.0:
					_veh_ram_cd[idx] = 0.22
					var rdir := (rel / maxf(dist, 0.01)) if dist > 0.05 else vfwd
					var launch_spd := clampf(10.5 + vspd * 0.55, 11.0, 28.0)
					if d.has_method("apply_trample_launch"):
						d.apply_trample_launch(rdir * launch_spd + Vector3(0.0, 6.2, 0.0))
					if d.has_method("apply_hit"):
						d.apply_hit(clampf(42.0 + float(VEH_PHYS[idx]["mass_t"]) * 1.1, 48.0, 115.0), d.global_position + Vector3(0.0, 1.1, 0.0), rdir, "%s HÚC GIÁP!" % VEHICLE_LABELS[idx])
					_veh_pitch_vel[idx] += 0.35
					_veh_heave_vel[idx] -= 0.45
					_last_trooper_ram_count += 1
					if sfx != null and (is_piloted_squad or v.global_position.distance_to(_observer_world_pos) < 85.0):
						sfx.play_mecha_sfx("mecha_armor_hit", -7.5, 0.06, 1.24)
			elif d.preset == TrainingDummy.Preset.GIANT_MECHANOID:
				var boss_rad := 21.5 + vrad
				if dist < boss_rad:
					var away := (-rel / maxf(dist, 0.01)) if dist > 0.05 else -vfwd
					v.global_position.x = d.global_position.x + away.x * boss_rad
					v.global_position.z = d.global_position.z + away.z * boss_rad
					var vn_b := _veh_vel[idx].x * away.x + _veh_vel[idx].z * away.z
					if vn_b < 0.0:
						_veh_vel[idx] -= away * vn_b * 1.25
						_veh_heave_vel[idx] -= 1.2
						_veh_pitch_vel[idx] += 0.55
						if idx == active_vehicle_idx and is_piloted_squad:
							lead_speed_mps *= 0.45

		for m in _phys_mechas_cache:
			if not is_instance_valid(m) or not (m is DekarangerRoboController):
				continue
			var dr := m as DekarangerRoboController
			if not dr.combined_active:
				continue
			var rel_r := Vector3(v.global_position.x - dr.global_position.x, 0.0, v.global_position.z - dr.global_position.z)
			var dr_dist := rel_r.length()
			var min_r := 12.5 + vrad
			if dr_dist < min_r:
				var away_r := (rel_r / maxf(dr_dist, 0.01)) if dr_dist > 0.05 else Vector3(1.0, 0.0, 0.0)
				v.global_position.x = dr.global_position.x + away_r.x * min_r
				v.global_position.z = dr.global_position.z + away_r.z * min_r
		# Re-clamp after pairwise/Boss/Robo pushbacks so vehicles are NEVER shoved inside skyscrapers or Megalo Bay!
		var post_res := _clamp_safe_ground_phys(idx, v.global_position, _veh_prev_pos[idx] if idx < _veh_prev_pos.size() else v.global_position)
		var post_safe: Vector3 = post_res["pos"]
		v.global_position.x = post_safe.x
		v.global_position.z = post_safe.z
		if bool(post_res["hit_wall"]):
			var hn_p: Vector3 = post_res["hit_normal"]
			var vn_p := _veh_vel[idx].x * hn_p.x + _veh_vel[idx].z * hn_p.z
			if vn_p < 0.0:
				_veh_vel[idx] -= hn_p * vn_p * 1.15
		# Keep wheel-spin prev position synced after collision pushback so pushback never causes erratic backward wheel spin!
		if idx < _veh_prev_pos.size():
			_veh_prev_pos[idx].x = v.global_position.x
			_veh_prev_pos[idx].z = v.global_position.z


func _step_detached_or_coasting_vehicle(idx: int, delta: float, rotor_idle_boost: float = 0.55) -> void:
	## True Real-Physics Coasting, Anisotropic Tire Braking, Collision Slide/Spin & VTOL Auto-Touchdown for Detached / Unpiloted Vehicles!
	if idx < 0 or idx >= _vehicles.size() or not is_instance_valid(_vehicles[idx]):
		return
	var v := _vehicles[idx]
	var vp: Dictionary = VEH_PHYS[idx]
	var mass_t: float = float(vp["mass_t"])
	var yaw := v.rotation.y
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right_v := Vector3(cos(yaw), 0.0, -sin(yaw))

	# 1. Decompose residual momentum (from detaching mid-drive or getting bumped by another vehicle!) into local tire axes
	var v_fwd := _veh_vel[idx].dot(fwd)
	var v_lat := _veh_vel[idx].dot(right_v)
	var prev_fwd := _veh_prev_fwd_spd[idx]
	var y_vel := _veh_yaw_vel[idx]

	# Heavy 62t #03 PatRailer coasts longer with pneumatic air-brake dive; nimble 16t #05 stops crisply; lateral tire scrub damps fast!
	var brake_dec := 17.5 if mass_t > 50.0 else (21.5 if mass_t > 30.0 else 26.5)
	var lat_dec := float(vp["grip"]) * 4.4
	var park_braking := absf(v_fwd) > 2.0
	_veh_brake_01[idx] = lerpf(_veh_brake_01[idx], 1.0 if park_braking else 0.0, minf(1.0, delta * 14.0))
	if _squad_police_rig != null:
		_squad_police_rig.set_vehicle_light_state(idx, _veh_brake_01[idx], 0.0, 0.0, 0.0)
	v_fwd = move_toward(v_fwd, 0.0, brake_dec * delta)
	v_lat = move_toward(v_lat, 0.0, lat_dec * delta)
	y_vel = move_toward(y_vel, 0.0, (5.8 / sqrt(maxf(0.75, float(vp["yaw_inert"])))) * delta)

	# Static friction lock below 0.22 m/s -> 0.000 creep/jitter when parked!
	if absf(v_fwd) < 0.22 and absf(v_lat) < 0.22 and absf(y_vel) < 0.025:
		v_fwd = 0.0
		v_lat = 0.0
		y_vel = 0.0

	yaw += y_vel * delta
	v.rotation.y = yaw
	_veh_yaw_vel[idx] = y_vel
	fwd = Vector3(-sin(yaw), 0.0, -cos(yaw))
	right_v = Vector3(cos(yaw), 0.0, -sin(yaw))
	_veh_vel[idx] = fwd * v_fwd + right_v * v_lat

	# 2. Integrate horizontal position cleanly through 3-ray wide-bumper Jolt collision + elastic wall slide!
	var spd_xz := Vector2(_veh_vel[idx].x, _veh_vel[idx].z).length()
	if spd_xz > 0.02:
		var prev_p := v.global_position
		var col := _clamp_safe_ground_phys(idx, prev_p + _veh_vel[idx] * delta, prev_p)
		var next_p: Vector3 = col["pos"]
		v.global_position.x = next_p.x
		v.global_position.z = next_p.z
		if bool(col["hit_wall"]):
			var hn: Vector3 = col["hit_normal"]
			var vn := _veh_vel[idx].x * hn.x + _veh_vel[idx].z * hn.z
			if vn < 0.0:
				_veh_vel[idx] -= hn * vn * 1.22
			v_fwd = _veh_vel[idx].dot(fwd)
			v_lat = _veh_vel[idx].dot(right_v)
			_veh_yaw_vel[idx] *= 0.45

	# Tire skid smoke when a detached parked vehicle is hard-rammed sideways or braking from high speed!
	_veh_smoke_cd[idx] = maxf(0.0, _veh_smoke_cd[idx] - delta)
	if idx != 1 and _veh_smoke_cd[idx] <= 0.0 and (absf(v_lat) > 3.2 or absf(v_fwd) > 14.0):
		_veh_smoke_cd[idx] = 0.085
		var rc: Vector2 = _veh_rear_contact[idx]
		for side_s: float in [-1.0, 1.0]:
			var wp_t: Vector3 = v.global_position + right_v * (side_s * rc.x) - fwd * rc.y + Vector3(0.0, 0.65, 0.0)
			_spawn_tire_smoke_puff(wp_t, Vector3(0.0, 1.0, 0.0) - _veh_vel[idx] * 0.12, false, 0.92)

	# 3. Real VTOL Controlled Auto-Descent + Ground-Effect Cushion + Oleo Touchdown Bounce for airborne #02 PatGyror!
	var base_y := 0.0
	var rotor_r := rotor_idle_boost
	if idx == 1:
		var cur_y := v.global_position.y
		if cur_y > 0.04 or _pg_detach_vy < -0.05:
			_pg_was_airborne = true
			var want_desc := -clampf(cur_y * 1.45, 2.4, 11.5)
			if cur_y < 6.0:
				want_desc = -clampf(cur_y * 1.15, 2.1, 5.5) # Ground-effect flare cushion before touchdown!
			_pg_detach_vy = move_toward(_pg_detach_vy, want_desc, 14.0 * delta)
			var next_y := maxf(0.0, cur_y + _pg_detach_vy * delta)
			base_y = next_y
			rotor_r = 1.95
			_set_vtol_flare(next_y > 0.35, v.global_position + Vector3(0.0, -0.45, 0.0), clampf(next_y / 8.0, 0.25, 0.72))
			if next_y <= 0.02:
				base_y = 0.0
				if _pg_was_airborne and _pg_detach_vy < -1.15:
					var imp_td := clampf(absf(_pg_detach_vy) / 6.5, 0.45, 1.55)
					_veh_heave_vel[1] -= 1.85 * imp_td
					_veh_pitch_vel[1] += 0.36 * imp_td
					_last_pg_touchdown_count += 1
					if sfx != null and v.global_position.distance_to(_observer_world_pos) < 95.0:
						sfx.play_mecha_sfx("mecha_step", -6.5, 0.03, 1.32)
				_pg_was_airborne = false
				_pg_detach_vy = 0.0
				_set_vtol_flare(false)
		else:
			_pg_detach_vy = 0.0
			_set_vtol_flare(false)

	# 4. Real 2nd-Order Brake-Dive Pitch + Lateral Collision Roll + Grounded Per-Wheel Struts + Rolling Tire Spin!
	var fwd_acc := clampf((v_fwd - prev_fwd) / maxf(0.008, delta), -32.0, 32.0)
	_veh_prev_fwd_spd[idx] = v_fwd
	var lat_acc := clampf(v_fwd * y_vel - v_lat * 1.6, -24.0, 24.0)
	_veh_steer_cur[idx] = lerpf(_veh_steer_cur[idx], 0.0, minf(1.0, delta * 8.0))
	_apply_vehicle_suspension_2nd_order(idx, delta, fwd_acc, lat_acc, base_y, absf(v_fwd))
	_spin_vehicle_wheels_and_rotors(idx, delta, _veh_steer_cur[idx], rotor_r)


func _step_autonomous_wheeled_vehicle(idx: int, delta: float, target_pos: Vector3, target_yaw: float, max_spd: float, align_when_close: bool = true, probe_dist: float = 20.0, base_y: float = 0.0, rotor_boost: float = 1.0) -> void:
	## True Non-Holonomic Ackermann Bicycle-Model AI / V-Formation Driver (ZERO Crab-Walking, Speed-Coupled Turning, Corner Braking & 3-Point Reverse!)
	if idx < 0 or idx >= _vehicles.size() or not is_instance_valid(_vehicles[idx]):
		return
	var v := _vehicles[idx]
	var vp: Dictionary = VEH_PHYS[idx]
	var vspec: Dictionary = VEHICLE_SPECS[idx]
	var yaw := v.rotation.y
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right_v := Vector3(cos(yaw), 0.0, -sin(yaw))
	var v_fwd := _veh_vel[idx].dot(fwd)
	var v_lat := _veh_vel[idx].dot(right_v)
	var prev_fwd := _veh_prev_fwd_spd[idx]

	var to_t := Vector3(target_pos.x - v.global_position.x, 0.0, target_pos.z - v.global_position.z)
	var dist := to_t.length()
	var wb: float = float(vp["wheelbase"])
	var steer_max: float = float(vp["steer_max"])
	var max_yaw_r: float = float(vp["yaw_rate"]) * 1.45
	var steer_a := 0.0
	var yaw_rate_now := 0.0

	if dist > 1.1:
		var steer_dir := _compute_veh_whisker_steer(idx, v.global_position, to_t, probe_dist)
		var want_yaw := atan2(-steer_dir.x, -steer_dir.z)
		var dyaw := wrapf(want_yaw - yaw, -PI, PI)
		var abs_dy := absf(dyaw)
		# Authentic 3-Point Reverse when formation slot is directly behind at short range (<16m) instead of tank-spinning in place!
		var do_reverse := (dist < 16.0 and abs_dy > 2.15)
		var want_fwd := 0.0
		if do_reverse:
			var rev_dy := wrapf(want_yaw + PI - yaw, -PI, PI)
			steer_a = clampf(-rev_dy * 1.55, -steer_max, steer_max)
			want_fwd = -clampf(dist * 1.15, 4.5, 11.5)
		else:
			steer_a = clampf(dyaw * 1.55, -steer_max, steer_max)
			# Cornering speed governor -> heavy 62t #03 brakes cleanly into tight turns with realistic nose-dive & outward body roll!
			var corner_mul := lerpf(1.0, 0.34, clampf(abs_dy / 1.35, 0.0, 1.0))
			var dist_spd := clampf(dist * 2.15, 5.5, max_spd)
			want_fwd = minf(max_spd, dist_spd) * corner_mul

		var acc_lim: float = float(vspec["accel"]) * 1.15 if absf(want_fwd) > absf(v_fwd) else 28.0
		v_fwd = move_toward(v_fwd, want_fwd, acc_lim * delta)
		# True Non-Holonomic Tire Grip: strong lateral scrub eliminates sideways hovercraft crab-walking!
		v_lat = move_toward(v_lat, 0.0, float(vp["grip"]) * 4.2 * delta)
		# Speed-coupled Ackermann yaw rate (wheels must roll to turn the chassis!)
		var kin_yaw_r := (v_fwd / maxf(4.5, wb)) * tan(steer_a) * 1.85
		if not do_reverse and absf(v_fwd) < 2.5 and dist > 2.0:
			kin_yaw_r += clampf(dyaw * 0.85, -0.75, 0.75) * (absf(v_fwd) / 2.5)
		yaw_rate_now = clampf(kin_yaw_r, -max_yaw_r, max_yaw_r)
		yaw += yaw_rate_now * delta
		if align_when_close and dist < 3.2 and absf(v_fwd) > 0.6:
			yaw = lerp_angle(yaw, target_yaw, minf(1.0, delta * 3.2))
	else:
		v_fwd = move_toward(v_fwd, 0.0, 24.0 * delta)
		v_lat = move_toward(v_lat, 0.0, 32.0 * delta)
		if align_when_close and absf(v_fwd) > 0.4:
			var prev_y_al := yaw
			yaw = lerp_angle(yaw, target_yaw, minf(1.0, delta * 4.5))
			yaw_rate_now = wrapf(yaw - prev_y_al, -PI, PI) / maxf(0.008, delta)
		if absf(v_fwd) < 0.25 and absf(v_lat) < 0.25:
			v_fwd = 0.0
			v_lat = 0.0
			yaw_rate_now = 0.0

	v.rotation.y = yaw
	_veh_yaw_vel[idx] = yaw_rate_now
	fwd = Vector3(-sin(yaw), 0.0, -cos(yaw))
	right_v = Vector3(cos(yaw), 0.0, -sin(yaw))
	_veh_vel[idx] = fwd * v_fwd + right_v * v_lat

	var prev_p := v.global_position
	var col := _clamp_safe_ground_phys(idx, prev_p + _veh_vel[idx] * delta, prev_p)
	var safe_p: Vector3 = col["pos"]
	v.global_position.x = safe_p.x
	v.global_position.z = safe_p.z
	if bool(col["hit_wall"]):
		var hn: Vector3 = col["hit_normal"]
		var vn := _veh_vel[idx].x * hn.x + _veh_vel[idx].z * hn.z
		if vn < 0.0:
			_veh_vel[idx] -= hn * vn * 1.18
		v_fwd = _veh_vel[idx].dot(fwd)

	var fwd_acc := clampf((v_fwd - prev_fwd) / maxf(0.008, delta), -34.0, 34.0)
	_veh_prev_fwd_spd[idx] = v_fwd
	var lat_acc := clampf(v_fwd * yaw_rate_now, -28.0, 28.0)
	_veh_steer_cur[idx] = lerpf(_veh_steer_cur[idx], steer_a, minf(1.0, delta * 11.0))
	_apply_vehicle_suspension_2nd_order(idx, delta, fwd_acc, lat_acc, base_y, absf(v_fwd))
	_spin_vehicle_wheels_and_rotors(idx, delta, _veh_steer_cur[idx], rotor_boost)
	# Live automotive lighting on autonomous convoy & AI vehicles (brake lights on corner decel, white xenon reverse lamps on 3-point reverse, AFS cornering headlights!)
	var ai_brk := 1.0 if (fwd_acc < -5.5 and v_fwd > 1.5) else 0.0
	var ai_rev := 1.0 if v_fwd < -0.55 else 0.0
	_veh_brake_01[idx] = lerpf(_veh_brake_01[idx], ai_brk, minf(1.0, delta * 14.0))
	_veh_rev_01[idx] = lerpf(_veh_rev_01[idx], ai_rev, minf(1.0, delta * 14.0))
	if _squad_police_rig != null:
		_squad_police_rig.set_vehicle_light_state(idx, _veh_brake_01[idx], _veh_rev_01[idx], _veh_steer_cur[idx], 0.55 if (alert_active or police_overdrive) else 0.0)


func _step_squad_driving(delta: float) -> void:
	if _vehicles.is_empty():
		return
	if _veh_special_cd > 0.0:
		_veh_special_cd = maxf(0.0, _veh_special_cd - delta)
	if _qa_pose_frozen:
		for i in range(_vehicles.size()):
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.4 if i == 1 else 0.0)
		return
	var lead_idx := clampi(active_vehicle_idx, 0, _vehicles.size() - 1)
	if not is_piloted_squad:
		lead_idx = 0
	var lead := _vehicles[lead_idx]
	var vspec: Dictionary = VEHICLE_SPECS[lead_idx]
	var vphys: Dictionary = VEH_PHYS[lead_idx]
	if is_piloted_squad:
		var throttle := 0.0
		if SpdHud.is_key_down(KEY_W) or Input.is_key_pressed(KEY_UP): throttle += 1.0
		if SpdHud.is_key_down(KEY_S) or Input.is_key_pressed(KEY_DOWN): throttle -= 1.0
		var steer_in := 0.0
		if SpdHud.is_key_down(KEY_A) or Input.is_key_pressed(KEY_LEFT): steer_in += 1.0
		if SpdHud.is_key_down(KEY_D) or Input.is_key_pressed(KEY_RIGHT): steer_in -= 1.0
		if _car_turbo_pulse_t > 0.0:
			_car_turbo_pulse_t = maxf(0.0, _car_turbo_pulse_t - delta)
		var turbo := SpdHud.is_key_down(KEY_SHIFT) or _car_turbo_pulse_t > 0.0 or _sq_ram_t > 0.0
		var brake := SpdHud.is_key_down(KEY_SPACE)

		# === DEEP SIMCADE 2D VEHICLE DYNAMICS (Pacejka Magic Formula, Dynamic Weight Transfer, Yaw Inertia, Gearbox & Static Lock) ===
		_veh_shift_cd[lead_idx] = maxf(0.0, _veh_shift_cd[lead_idx] - delta)
		_veh_smoke_cd[lead_idx] = maxf(0.0, _veh_smoke_cd[lead_idx] - delta)
		_veh_skid_cd[lead_idx] = maxf(0.0, _veh_skid_cd[lead_idx] - delta)
		_veh_drift_sfx_cd[lead_idx] = maxf(0.0, _veh_drift_sfx_cd[lead_idx] - delta)
		_veh_brake_sfx_cd[lead_idx] = maxf(0.0, _veh_brake_sfx_cd[lead_idx] - delta)

		var yaw_l := lead.rotation.y
		var fwd_pre := Vector3(-sin(yaw_l), 0.0, -cos(yaw_l))
		var right_pre := Vector3(cos(yaw_l), 0.0, -sin(yaw_l))
		var v_fwd := _veh_vel[lead_idx].dot(fwd_pre)
		var v_lat := _veh_vel[lead_idx].dot(right_pre)
		var prev_v_fwd := v_fwd

		var max_patrol: float = float(vspec["max_patrol"])
		var max_turbo: float = float(vspec["max_turbo"])
		var max_spd := (max_turbo + (10.0 if _sq_ram_t > 0.0 else 0.0)) if turbo else max_patrol
		var drifting := brake and absf(steer_in) > 0.25 and absf(v_fwd) > 9.5

		# 1. Speed-Sensitive Steering & Automatic Multi-Gear Transmission (`1..6` / `1..8` on 62t #03 PatRailer!)
		var hi_spd_damp := lerpf(1.0, 0.64, clampf((absf(v_fwd) - 16.0) / 28.0, 0.0, 1.0))
		var steer_max := (float(vphys["steer_max"]) + (0.09 if drifting else 0.0)) * hi_spd_damp
		var steer_resp := (14.5 if absf(steer_in) < 0.05 else 11.5) / sqrt(maxf(0.65, float(vphys["yaw_inert"])))
		lead_steer_rad = lerpf(lead_steer_rad, steer_in * steer_max, minf(1.0, delta * steer_resp))

		var num_gears: int = int(vphys["gears"])
		var prev_gear: int = _veh_gear[lead_idx]
		var spd_ratio := clampf(absf(v_fwd) / maxf(1.0, max_turbo), 0.0, 1.08)
		var cur_gear := 0 if v_fwd < -1.0 else clampi(1 + int(floor(spd_ratio * float(num_gears) * 0.94)), 1, num_gears)
		if cur_gear > prev_gear and prev_gear >= 1 and throttle > 0.25 and _veh_shift_cd[lead_idx] <= 0.0:
			_veh_shift_cd[lead_idx] = 0.26
			_last_gear_shift_count += 1
			_veh_pitch_vel[lead_idx] -= 0.20 / maxf(0.8, float(vphys["yaw_inert"]))
			if sfx != null:
				sfx.play_mecha_sfx("mecha_turbine_shift", -12.5, 0.02, 1.08 + float(cur_gear) * 0.06)
		_veh_gear[lead_idx] = cur_gear
		var g_lo := float(maxi(0, cur_gear - 1)) / float(num_gears)
		var g_hi := float(maxi(1, cur_gear)) / float(num_gears)
		_veh_rpm_01[lead_idx] = clampf(0.24 + 0.74 * clampf((spd_ratio - g_lo) / maxf(0.08, g_hi - g_lo), 0.0, 1.0), 0.20, 0.98)

		# 2. Longitudinal Force (Gear Torque Curve + 12Hz ABS Service Brake vs Handbrake Lockup + Quadratic Aerodynamic Drag)
		var a_lon := 0.0
		var base_acc: float = float(vspec["accel"])
		var gear_torque_mul := lerpf(1.28, 0.96, float(maxi(1, cur_gear) - 1) / float(maxi(1, num_gears - 1)))
		var abs_braking := (not brake) and (throttle < -0.1 and v_fwd > 2.2)
		_veh_abs_active[lead_idx] = abs_braking
		var abs_pulse := 1.0
		if abs_braking:
			abs_pulse = 0.88 + 0.12 * sin(_time * 75.4) # Authentic 12 Hz ABS valve modulation!
			_last_abs_pulse_ticks += 1
		if brake:
			if drifting:
				a_lon = -9.8 * signf(v_fwd)
			else:
				var brake_pwr := 38.0 if float(vphys["mass_t"]) < 30.0 else (28.5 if float(vphys["mass_t"]) > 50.0 else 33.5)
				a_lon = -signf(v_fwd) * brake_pwr if absf(v_fwd) > 0.25 else 0.0
		elif _sq_ram_t > 0.0 and throttle >= 0.0:
			a_lon = base_acc * 1.45 * clampf(1.0 - maxf(0.0, v_fwd) / maxf(1.0, max_spd) * 0.35, 0.2, 1.2)
		elif absf(throttle) > 0.05:
			if throttle > 0.0 and v_fwd < -1.5:
				a_lon = 36.0 # Service brake out of reverse
			elif throttle < 0.0 and v_fwd > 1.5:
				a_lon = -(39.0 if float(vphys["mass_t"]) < 45.0 else 30.0) * abs_pulse # 12Hz ABS service brake!
			elif throttle > 0.0:
				var head_room := clampf((max_spd - v_fwd) / maxf(3.0, max_spd * 0.16), 0.0, 1.0)
				a_lon = throttle * base_acc * gear_torque_mul * (1.24 if turbo else 1.0) * head_room
			else:
				var rev_max := 16.5
				var rev_room := clampf((rev_max + v_fwd) / 6.0, 0.0, 1.0)
				a_lon = throttle * base_acc * 0.72 * rev_room
		else:
			a_lon = -signf(v_fwd) * (9.5 + 0.08 * absf(v_fwd)) if absf(v_fwd) > 0.1 else 0.0

		var aero_drag_a := -float(vphys["aero_drag"]) * v_fwd * absf(v_fwd)
		if absf(throttle) > 0.05 and ((throttle > 0.0 and v_fwd > 0.0) or (throttle < 0.0 and v_fwd < 0.0)):
			aero_drag_a *= 0.45 # Engine compensates most wind drag while on throttle; full drag during coast/brake
		v_fwd += (a_lon + aero_drag_a) * delta
		if not brake and v_fwd > max_spd:
			v_fwd = move_toward(v_fwd, max_spd, 14.0 * delta)
		elif v_fwd < -17.0:
			v_fwd = -17.0

		# 3. Dynamic Longitudinal Weight Transfer, High-Speed Aerodynamic Downforce & Tire Thermal Grip Bite
		var lon_acc_raw := clampf((v_fwd - prev_v_fwd) / maxf(0.008, delta), -42.0, 42.0)
		var wb_l: float = float(vphys["wheelbase"])
		var cg_h: float = float(vphys["cg_h"])
		var weight_f := clampf(0.50 - lon_acc_raw * cg_h / (wb_l * 9.81), 0.26, 0.74)
		_veh_weight_f[lead_idx] = weight_f
		_veh_lon_g[lead_idx] = lon_acc_raw / 9.81
		var aero_df := 1.0 + float(vphys["downforce"]) * v_fwd * v_fwd
		var t_temp: float = _veh_tire_temp[lead_idx]
		var thermal_bite := 1.0 + 0.08 * sin(clampf(t_temp, 0.0, 1.0) * PI) # Optimal warm rubber bite (+8% grip peak!)

		# 4. 4-Substep Pacejka Magic Formula Lateral Tire Force & Rotational Yaw Inertia Integrator!
		var yaw_vel := _veh_yaw_vel[lead_idx]
		var a_f := wb_l * 0.48
		var a_r := wb_l * 0.52
		var p_b: float = float(vphys["pacejka_b"])
		var p_c: float = float(vphys["pacejka_c"])
		var d_front: float = float(vphys["pacejka_d"]) * aero_df * thermal_bite
		var d_rear: float = (float(vphys["drift_d"]) if (brake and absf(v_fwd) > 7.0) else float(vphys["pacejka_d"]) * thermal_bite) * aero_df
		var y_inert: float = float(vphys["yaw_inert"])
		var i_norm := (wb_l * wb_l * 0.085) * y_inert
		var g_grip := 26.5
		var sub_dt := minf(delta, 0.033) * 0.25
		var lat_acc_accum := 0.0
		var v_abs := absf(v_fwd)
		if v_abs > 0.35:
			var hi_blend := clampf((v_abs - 3.0) / 5.0, 0.0, 1.0)
			var kin_yaw := (v_fwd * tan(lead_steer_rad)) / wb_l
			for _sub in range(4):
				var v_den := maxf(absf(v_fwd), 4.2)
				var sgn_f := 1.0 if v_fwd >= 0.0 else -1.0
				var alpha_f := clampf(atan2(v_lat - a_f * yaw_vel, v_den) + lead_steer_rad * sgn_f, -1.05, 1.05)
				var alpha_r := clampf(atan2(v_lat + a_r * yaw_vel, v_den), -1.05, 1.05)
				var f_lat_f := -weight_f * g_grip * d_front * sin(p_c * atan(p_b * alpha_f))
				var f_lat_r := -(1.0 - weight_f) * g_grip * d_rear * sin(p_c * atan(p_b * alpha_r))
				var a_lat_tire := f_lat_f + f_lat_r
				var yaw_acc := (-f_lat_f * a_f + f_lat_r * a_r) / i_norm
				# Authentic pneumatic-trail caster self-aligning torque (snaps straight when A/D released) + smooth simcade drift helper!
				var yaw_damp := (1.45 if drifting else (5.2 if absf(steer_in) < 0.05 else 1.55)) / maxf(0.75, y_inert)
				yaw_acc -= yaw_vel * yaw_damp
				if drifting:
					yaw_acc += steer_in * (1.85 / maxf(0.8, y_inert))
				elif absf(steer_in) < 0.05:
					yaw_acc -= yaw_vel * 2.8
				var yaw_dyn := yaw_vel + yaw_acc * sub_dt
				yaw_vel = lerpf(lerpf(yaw_vel, kin_yaw, minf(1.0, sub_dt * 14.0)), yaw_dyn, hi_blend)
				yaw_vel = clampf(yaw_vel, -float(vphys["yaw_rate"]) * (1.28 if drifting else 1.05), float(vphys["yaw_rate"]) * (1.28 if drifting else 1.05))
				v_lat += (a_lat_tire + v_fwd * yaw_vel) * sub_dt
				v_lat *= maxf(0.0, 1.0 - sub_dt * (2.6 if not drifting else 0.72))
				v_lat = clampf(v_lat, -maxf(6.0, v_abs * 0.65), maxf(6.0, v_abs * 0.65))
				yaw_l += yaw_vel * sub_dt
				lat_acc_accum += a_lat_tire
			lat_acc_accum *= 0.25
		else:
			yaw_vel = lerpf(yaw_vel, 0.0, minf(1.0, delta * 14.0))
			v_lat = move_toward(v_lat, 0.0, 20.0 * delta)

		# 5. Low-Speed Static Friction Lock (0.000 m/s creep/jitter when stopped!)
		if absf(throttle) < 0.05 and _sq_ram_t <= 0.0 and Vector2(v_fwd, v_lat).length() < 0.55:
			v_fwd = 0.0
			v_lat = 0.0
			yaw_vel = 0.0

		lead.rotation.y = yaw_l
		_veh_yaw_vel[lead_idx] = yaw_vel
		var fwd := Vector3(-sin(yaw_l), 0.0, -cos(yaw_l))
		var right_l := Vector3(cos(yaw_l), 0.0, -sin(yaw_l))
		_veh_vel[lead_idx] = fwd * v_fwd + right_l * v_lat
		lead_speed_mps = v_fwd
		var slip_rad := atan2(v_lat, maxf(absf(v_fwd), 2.0)) if absf(v_fwd) > 2.5 else 0.0
		_veh_slip_rad[lead_idx] = slip_rad
		_drift_slip_rad = clampf(-slip_rad, -0.58, 0.58)
		_last_max_slip_deg = maxf(_last_max_slip_deg, rad_to_deg(absf(slip_rad)))

		# 6. Move & Resolve 3-Ray Jolt Wall Collisions cleanly
		var prev_lp := lead.global_position
		var col_res := _clamp_safe_ground_phys(lead_idx, prev_lp + _veh_vel[lead_idx] * delta, prev_lp)
		var next_p: Vector3 = col_res["pos"]
		if bool(col_res["hit_wall"]):
			var hn_w: Vector3 = col_res["hit_normal"]
			var vn_w := _veh_vel[lead_idx].x * hn_w.x + _veh_vel[lead_idx].z * hn_w.z
			if vn_w < 0.0:
				_veh_vel[lead_idx] -= hn_w * vn_w * 1.25
			lead_speed_mps = Vector2(_veh_vel[lead_idx].x, _veh_vel[lead_idx].z).dot(Vector2(fwd.x, fwd.z))
			_veh_yaw_vel[lead_idx] *= 0.45
		elif next_p.distance_squared_to(prev_lp) < 0.0001 and absf(lead_speed_mps) > 2.0:
			lead_speed_mps *= 0.35
			_veh_vel[lead_idx] *= 0.35
			_veh_yaw_vel[lead_idx] = 0.0
		lead.global_position.x = next_p.x
		lead.global_position.z = next_p.z

		var accel_dv := clampf((lead_speed_mps - _veh_prev_speed) / maxf(0.008, delta), -42.0, 42.0)
		_veh_prev_speed = lead_speed_mps
		_veh_prev_fwd_spd[lead_idx] = lead_speed_mps
		var lat_acc_l := clampf(lead_speed_mps * yaw_vel - lat_acc_accum * 0.25, -36.0, 36.0)
		_veh_lat_g[lead_idx] = lat_acc_l / 9.81
		_veh_lon_g[lead_idx] = accel_dv / 9.81
		_apply_vehicle_suspension_2nd_order(lead_idx, delta, accel_dv, lat_acc_l, 0.0, absf(lead_speed_mps))
		_near_base_dock_hint = lead.global_position.distance_to(_get_base_transform().origin) < 92.0
		speed_kmh = Vector2(_veh_vel[lead_idx].x, _veh_vel[lead_idx].z).length() * 3.6

		# 7. Authentic Wheelspin (1.45x Turbo Launch), 12Hz ABS Modulation vs Rear Handbrake Lockup (0.12x), Pooled Smoke, 1-Draw MultiMesh Skidmarks & Physics Lighting!
		var launch_spin := throttle > 0.6 and turbo and absf(v_fwd) > 1.2 and absf(v_fwd) < 17.5
		var heavy_lock_brake := brake and absf(v_fwd) > 7.5
		var f_spin_mul := (0.82 * abs_pulse) if abs_braking else (0.92 if heavy_lock_brake else (1.15 if launch_spin else 1.0))
		var r_spin_mul := (0.76 * abs_pulse) if abs_braking else (0.12 if heavy_lock_brake else (1.45 if launch_spin else 1.0))
		_spin_vehicle_wheels_and_rotors(lead_idx, delta, lead_steer_rad, 1.0, f_spin_mul, r_spin_mul)

		# Tire Thermal Integration (drifting & hard braking heat tires -> richer smoke & optimal warm grip!)
		var heat_in := (0.34 if drifting else (0.22 if (heavy_lock_brake or abs_braking) else 0.0)) + clampf(absf(_veh_lat_g[lead_idx]) * 0.08, 0.0, 0.16)
		_veh_tire_temp[lead_idx] = clampf(_veh_tire_temp[lead_idx] + (heat_in - 0.075) * delta, 0.12, 1.0)

		# Live Physics-Coupled Brake Lights, Crimson Brake Asphalt Pool, Reverse Xenon Lamps & AFS Cornering Headlights!
		var want_brk := 1.0 if (brake or abs_braking or accel_dv < -7.5) else 0.0
		var want_rev := 1.0 if (v_fwd < -0.55 or (throttle < -0.15 and v_fwd <= 0.45)) else 0.0
		_veh_brake_01[lead_idx] = lerpf(_veh_brake_01[lead_idx], want_brk, minf(1.0, delta * 18.0))
		_veh_rev_01[lead_idx] = lerpf(_veh_rev_01[lead_idx], want_rev, minf(1.0, delta * 16.0))
		_last_brake_lamp_peak = maxf(_last_brake_lamp_peak, _veh_brake_01[lead_idx])
		_last_rev_lamp_peak = maxf(_last_rev_lamp_peak, _veh_rev_01[lead_idx])
		if _squad_police_rig != null:
			var hb_01 := 1.0 if (turbo or police_overdrive or alert_active or _sq_ram_t > 0.0) else 0.0
			_squad_police_rig.set_vehicle_light_state(lead_idx, _veh_brake_01[lead_idx], _veh_rev_01[lead_idx], lead_steer_rad, hb_01)

		var high_slip := (absf(slip_rad) > deg_to_rad(6.5) and absf(v_fwd) > 7.5) or heavy_lock_brake or launch_spin
		var rc: Vector2 = _veh_rear_contact[lead_idx]
		# Lay Persistent Twin Ribbed Asphalt Tire Skidmarks (1-Draw MultiMesh!) on Drift, Handbrake Lockup, Launch Wheelspin & Hard ABS!
		if (high_slip or (abs_braking and absf(v_fwd) > 9.5 and abs_pulse > 0.92)) and lead_idx != 1 and _veh_skid_cd[lead_idx] <= 0.0:
			_veh_skid_cd[lead_idx] = 0.042 if (drifting or heavy_lock_brake) else 0.068
			var vel_xz := Vector2(_veh_vel[lead_idx].x, _veh_vel[lead_idx].z)
			var travel_yaw := atan2(-vel_xz.x, -vel_xz.y) if vel_xz.length_squared() > 1.0 else yaw_l
			var w_skid := 1.25 if lead_idx == 2 else (1.12 if lead_idx == 3 else 0.92)
			var l_skid := clampf(vel_xz.length() * 0.062, 0.85, 1.95)
			var alpha_skid := clampf(0.46 + 0.28 * _veh_tire_temp[lead_idx] + (0.14 if heavy_lock_brake else 0.0), 0.35, 0.78)
			for side_sk: float in [-1.0, 1.0]:
				var wp_sk: Vector3 = lead.global_position + right_l * (side_sk * rc.x) - fwd * rc.y
				_spawn_skidmark_strip(wp_sk, travel_yaw, w_skid, l_skid, alpha_skid)
		if high_slip and lead_idx != 1 and _veh_smoke_cd[lead_idx] <= 0.0:
			_veh_smoke_cd[lead_idx] = 0.052 if drifting else 0.082
			var smoke_sc := (1.22 if lead_idx == 2 else (1.08 if lead_idx == 3 else 0.96)) * (0.92 + 0.36 * _veh_tire_temp[lead_idx])
			for side_s: float in [-1.0, 1.0]:
				var wp_tire: Vector3 = lead.global_position + right_l * (side_s * rc.x) - fwd * rc.y + Vector3(0.0, 0.68, 0.0)
				var s_vel: Vector3 = -fwd * clampf(absf(v_fwd) * 0.14, 1.2, 4.8) + right_l * (side_s * 1.25 - v_lat * 0.22) + Vector3(0.0, 1.15, 0.0)
				_spawn_tire_smoke_puff(wp_tire, s_vel, false, smoke_sc)
			_last_drift_smoke_count += 1
		if sfx != null:
			if drifting and _veh_drift_sfx_cd[lead_idx] <= 0.0:
				_veh_drift_sfx_cd[lead_idx] = 0.52
				sfx.play_mecha_sfx("mecha_steam_vent", -12.0, 0.05, 1.52)
			elif accel_dv < -17.0 and absf(v_fwd) > 6.5 and _veh_brake_sfx_cd[lead_idx] <= 0.0:
				_veh_brake_sfx_cd[lead_idx] = 0.95
				if lead_idx == 2: # Authentic 62-ton #03 PatRailer pneumatic air-brake hiss!
					sfx.play_mecha_sfx("mecha_steam_vent", -7.2, 0.03, 1.15)
				else:
					sfx.play_mecha_sfx("mecha_hydraulic", -11.5, 0.04, 1.25)

		# Shared zero-alloc Aegis Energy Shield Dome visual for #04 SWAT Shield / #05 STOP Barrier!
		if _pg_shield_dome != null:
			var show_sq_sh := (_sq_shield_t > 0.0) and not is_first_person
			_pg_shield_dome.visible = show_sq_sh
			if show_sq_sh:
				_pg_shield_dome.global_position = lead.global_position + Vector3(0.0, 2.8, 0.0)
				_pg_shield_dome.rotation.y += delta * 2.4
				var sm_sq := _pg_shield_dome.material_override as ShaderMaterial
				if sm_sq != null:
					var sh_c := Vector3(1.0, 0.84, 0.20) if lead_idx == 3 else Vector3(1.0, 0.30, 0.68)
					sm_sq.set_shader_parameter("shield_col", sh_c)
					sm_sq.set_shader_parameter("pulse", 1.15 + 0.35 * sin(_time * 16.0))

		# Update Cinema Squad Cameras smoothly: Hold [Alt] locks pure 360-deg free-orbit; otherwise glides back after 1.45s!
		var alt_fl_sq := is_freelook_held()
		if alt_fl_sq:
			_mouse_orbit_hold_t = maxf(_mouse_orbit_hold_t, 0.35)
		else:
			_mouse_orbit_hold_t = maxf(0.0, _mouse_orbit_hold_t - delta)
		if _mouse_orbit_hold_t <= 0.0:
			cam_yaw = lerp_angle(cam_yaw, lead.rotation.y, minf(1.0, delta * (4.2 if absf(lead_speed_mps) > 2.0 else 2.2)))
		var sm_s := 1.0 - exp(-22.0 * delta)
		if absf(wrapf(cam_yaw - _cam_yaw_vis, -PI, PI)) > 0.65:
			_cam_yaw_vis = cam_yaw; _cam_pitch_vis = cam_pitch
		else:
			_cam_yaw_vis = lerp_angle(_cam_yaw_vis, cam_yaw, sm_s)
			_cam_pitch_vis = lerpf(_cam_pitch_vis, cam_pitch, sm_s)
		var spd_01 := clampf(speed_kmh / 150.0, 0.0, 1.0)
		var want_sq_fov := lerpf(56.0, 69.0, spd_01) + (2.5 if turbo else 0.0) + user_fov_offset
		_cam_3p.fov = lerpf(_cam_3p.fov, clampf(want_sq_fov, 44.0, 90.0), minf(1.0, delta * 5.2))
		var dyn_dist := cam_dist + spd_01 * 5.2 + (2.4 if turbo else 0.0)
		var pivot_t := lead.global_position + Vector3(0.0, float(vspec["cam_h"]), 0.0)
		_cam_pivot.global_position = _cam_pivot.global_position.lerp(pivot_t, minf(1.0, delta * 11.5)) if _cam_pivot.global_position.length() > 0.1 else pivot_t
		var c_off := Vector3(0.0, sin(_cam_pitch_vis) * dyn_dist, cos(_cam_pitch_vis) * dyn_dist).rotated(Vector3.UP, _cam_yaw_vis)
		_cam_3p.global_position = _resolve_safe_3p_cam_pos(_cam_pivot.global_position, _cam_pivot.global_position + c_off)
		var up_tilt := Vector3.UP.rotated(fwd, clampf(-lead_steer_rad * spd_01 * 0.08, -0.045, 0.045)).normalized()
		_cam_3p.look_at(_cam_pivot.global_position + fwd * (8.5 + spd_01 * 4.5), up_tilt)

		_cam_1p.global_position = lead.global_position + Vector3(0.0, float(vspec["cam_1p_y"]), 0.0) + fwd * float(vspec["cam_1p_z"])
		_cam_1p.rotation = Vector3(deg_to_rad(-3.0) + lead.rotation.x * 0.35, lead.rotation.y, lead.rotation.z * 0.25)
		_cam_1p.fov = lerpf(_cam_1p.fov, lerpf(64.0, 74.0, spd_01), minf(1.0, delta * 5.5))

		# Live Real PatStriker #01 Cockpit Telemetry (4-Pass IK Steering Wheel + Throttle + Pedals + 2-DOF G-Force Pendulum!)
		var yaw_rate := wrapf(lead.rotation.y - _v1_prev_yaw, -PI, PI) / maxf(0.008, delta)
		_v1_prev_yaw = lead.rotation.y
		if is_in_patstriker_cockpit_1p():
			patstriker_cockpit.set_freelook_held(is_freelook_held())
			if drifting and not _v1_was_drifting:
				patstriker_cockpit.trigger_combat_impulse("footstep_l" if steer_in >= 0.0 else "footstep_r", 0.52)
			_v1_was_drifting = drifting
			var g_lbl := "R" if _veh_gear[lead_idx] == 0 else ("G%d" % _veh_gear[lead_idx])
			var act_lbl := ("DRIFT %s · %.0f°!" % [g_lbl, rad_to_deg(absf(slip_rad))]) if drifting else (("TURBO %s · %.0fKM/H!" % [g_lbl, speed_kmh]) if turbo and speed_kmh > 70.0 else (("TUẦN TRA · %s" % g_lbl) if speed_kmh > 3.0 else "PATSTRIKER #01 SẴN SÀNG"))
			var boss_d := -1.0
			if is_instance_valid(_ai_cached_target) and _ai_cached_target_giant and _ai_cached_target.get("is_ko") != true:
				boss_d = lead.global_position.distance_to(_ai_cached_target.global_position)
			patstriker_cockpit.step_cockpit(
				delta,
				throttle,
				-steer_in,
				turbo,
				_v1_blaster_cd > 0.05,
				false,
				alert_active or police_overdrive,
				sq_hp, sq_max_hp, sq_gauge,
				speed_kmh,
				boss_d,
				act_lbl,
				Vector3(clampf(-lat_acc_l * 0.75, -22.0, 22.0), 0.0, clampf(-accel_dv, -24.0, 24.0)),
				yaw_rate
			)
	elif auto_drive_ai_enabled and (state == State.SQUAD_5_VEHICLES or state == State.PATSTRIKER_01_SOLO):
		_step_squad_autodrive_ai(delta)
		return
	else:
		# Unmanned Auto-Park Emergency Brake + Static Friction Lock on ALL 5 vehicles (prevents escort trucks from rear-ending stopped lead car when AI turns OFF!)
		for i in range(mini(5, _vehicles.size())):
			_step_detached_or_coasting_vehicle(i, delta, 0.55)
		lead_speed_mps = _veh_vel[lead_idx].dot(-lead.global_transform.basis.z)
		_veh_prev_speed = lead_speed_mps
		speed_kmh = Vector2(_veh_vel[lead_idx].x, _veh_vel[lead_idx].z).length() * 3.6
		_set_vtol_flare(false)
		if state == State.PATSTRIKER_01_SOLO:
			_resolve_squad_pairwise_and_world_collisions(delta, [0])
		else:
			_resolve_squad_pairwise_and_world_collisions(delta, [0, 1, 2, 3, 4])
		return

	if state == State.PATSTRIKER_01_SOLO:
		_resolve_squad_pairwise_and_world_collisions(delta, [0])
		return

	if formation_detached:
		for i in range(mini(5, _vehicles.size())):
			if i == lead_idx:
				continue
			_step_detached_or_coasting_vehicle(i, delta, 0.55)
		_resolve_squad_pairwise_and_world_collisions(delta, [0, 1, 2, 3, 4])
		return

	# Escort Vehicles autonomously follow the active lead vehicle (#01/#03/#04/#05) in V-Formation with true non-holonomic Ackermann steering, corner braking & mass-weighted capsule separation!
	var form_slot := 1
	for i in range(mini(5, _vehicles.size())):
		if i == lead_idx:
			continue
		var v := _vehicles[i]
		var tgt_p: Vector3 = _clamp_safe_ground_phys(i, get_deployed_formation_pos(form_slot, lead.global_position, lead.rotation.y), v.global_position)["pos"]
		form_slot += 1
		var max_e_spd: float = minf(float(VEHICLE_SPECS[i]["max_turbo"]), maxf(18.0, absf(lead_speed_mps) * 1.18 + 14.0))
		var base_ye := 0.0
		if i == 1:
			var want_y := (1.25 + 0.18 * sin(_time * 4.0)) if speed_kmh > 38.0 else 0.0
			base_ye = lerpf(v.global_position.y, want_y, minf(1.0, delta * 4.5))
		_step_autonomous_wheeled_vehicle(i, delta, tgt_p, lead.rotation.y, max_e_spd, true, 18.0, base_ye, 1.35 if speed_kmh > 38.0 else 0.75)

	_resolve_squad_pairwise_and_world_collisions(delta, [0, 1, 2, 3, 4])


func _scan_ai_hostile_target() -> void:
	var tree := get_tree()
	if tree == null:
		_ai_cached_target = null
		_ai_cached_target_giant = false
		return
	var ref_p := get_lead_vehicle_pos()
	var best: Node3D = null
	var best_score := 1e18
	var best_giant := false
	for grp in ["training_dummies", "alienizer_enemies"]:
		for n in tree.get_nodes_in_group(grp):
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			if n.get("is_ko") == true or n.get("entity_enabled") == false:
				continue
			var nd := n as Node3D
			var d := ref_p.distance_to(nd.global_position)
			if d > 780.0:
				continue
			var is_big: bool = (n is TrainingDummy and (n as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
			# Prioritize 82m Giant Boss Daijinryuu heavily when active!
			var score := d * (0.28 if is_big else 1.0)
			if score < best_score:
				best_score = score
				best = nd
				best_giant = is_big
	_ai_cached_target = best
	_ai_cached_target_giant = best_giant


func _clamp_safe_ground_phys(idx: int, p: Vector3, prev: Vector3, emit_fx: bool = true) -> Dictionary:
	## AAA Zero-Wall-Clipping Collision Solver:
	##   1. True CAD-Sized Swept Bumper Rays (full half_l + half_w -> fixes long #03 overhang!)
	##   2. Native Jolt 3D Oriented BoxShape3D Depenetration (`get_rest_info`, 3 passes -> 0.000m corner clip during 33-deg drift, reverse, or rotation!)
	##   3. Exact Minkowski-Expanded Oriented DekaBase HQ / Crawler (+ Open 95-deg Front Wings!) / Robo OBB Clearance!
	var db := MegaloCityLayout.get_drive_bounds(is_neo_city_active)
	var x_min := db.position.x + 10.0
	var x_max := db.end.x - 10.0
	var z_min_b := db.position.y + 10.0
	var z_max_b := db.end.y - 10.0
	var out := Vector3(clampf(p.x, x_min, x_max), 0.0, clampf(p.z, z_min_b, z_max_b))
	var hit_wall := false
	var hit_normal := Vector3.ZERO
	var hit_pos := out
	var impact_spd := 0.0
	var vi_p := clampi(idx, 0, 4)
	var veh_yaw := _vehicles[vi_p].rotation.y if (vi_p < _vehicles.size() and is_instance_valid(_vehicles[vi_p])) else 0.0
	var hull_dim: Vector3 = VEH_HULL_BOXES[vi_p] as Vector3
	var half_w := hull_dim.x * 0.5
	var half_l := hull_dim.z * 0.5

	if not is_neo_city_active and MegaloCityLayout.is_in_bay(out.x, out.z):
		out = Vector3(prev.x, 0.0, prev.z)
		hit_wall = true
		hit_normal = Vector3(0.0, 0.0, -1.0)
	# Pass 1: Swept Full-Extent Bumper Ray Probe along movement vector (prevents high-speed tunneling!)
	var step_v := Vector3(out.x - prev.x, 0.0, out.z - prev.z)
	if step_v.length_squared() > 0.0004 and get_world_3d() != null:
		var dss := get_world_3d().direct_space_state
		var dir_s := step_v.normalized()
		var right_s := Vector3(-dir_s.z, 0.0, dir_s.x)
		var fwd_v := Vector3(-sin(veh_yaw), 0.0, -cos(veh_yaw))
		var rgt_v := Vector3(cos(veh_yaw), 0.0, -sin(veh_yaw))
		# Exact oriented half-extent along movement direction & perpendicular to movement direction!
		var probe_ext := half_l * absf(fwd_v.dot(dir_s)) + half_w * absf(rgt_v.dot(dir_s))
		var half_bw := clampf(half_w * absf(rgt_v.dot(right_s)) + half_l * absf(fwd_v.dot(right_s)), 2.4, 5.2)
		var best_hit: Dictionary = {}
		var best_d2 := 1e18
		var lat_offs: Array[float] = [0.0, -half_bw, half_bw]
		for lat_off: float in lat_offs:
			var off_v: Vector3 = right_s * lat_off
			var p0: Vector3 = Vector3(prev.x, 2.2, prev.z) + off_v
			var p1: Vector3 = Vector3(out.x, 2.2, out.z) + off_v + dir_s * probe_ext
			var h := dss.intersect_ray(_get_reusable_ray_query(p0, p1, 1))
			if not h.is_empty():
				var d2: float = p0.distance_squared_to(h["position"] as Vector3)
				if d2 < best_d2:
					best_d2 = d2
					best_hit = h
		if not best_hit.is_empty():
			hit_wall = true
			hit_pos = best_hit["position"] as Vector3
			var hn: Vector3 = best_hit["normal"]
			hn.y = 0.0
			if hn.length_squared() > 0.01:
				hn = hn.normalized()
				hit_normal = hn
				var slide_v := step_v - hn * minf(0.0, step_v.dot(hn))
				var cand_slide := Vector3(prev.x + slide_v.x + hn.x * 0.24, 0.0, prev.z + slide_v.z + hn.z * 0.24)
				if slide_v.length_squared() > 0.001:
					var s_dir := slide_v.normalized()
					var corner_h := dss.intersect_ray(_get_reusable_ray_query(Vector3(prev.x, 2.2, prev.z), Vector3(cand_slide.x, 2.2, cand_slide.z) + s_dir * probe_ext, 1))
					if not corner_h.is_empty():
						cand_slide = Vector3(prev.x + hn.x * 0.22, 0.0, prev.z + hn.z * 0.22)
				out = cand_slide
			else:
				out = Vector3(prev.x, 0.0, prev.z)

	# Pass 2: True Native Jolt 3D Oriented Hull Box Depenetration (catches sideways 33-deg drifts, reversing tails & corner rotations!)
	var obb_res := _resolve_city_wall_box_only(vi_p, out, veh_yaw)
	if bool(obb_res["hit"]):
		out = obb_res["pos"] as Vector3
		hit_wall = true
		if hit_normal.length_squared() < 0.01:
			hit_normal = obb_res["normal"] as Vector3
			hit_pos = obb_res["point"] as Vector3

	# Pass 3: Exact Minkowski-Expanded Oriented DekaBase HQ / Crawler (+ Open 95-deg Wings!) / Robo OBB Clearance!
	var xf := _get_base_transform()
	var inv_xf := xf.affine_inverse()
	var base_yaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0
	var rel_yaw := wrapf(veh_yaw - base_yaw, -PI, PI)
	var v_ex := half_w * absf(cos(rel_yaw)) + half_l * absf(sin(rel_yaw)) + 0.40
	var v_ez := half_w * absf(sin(rel_yaw)) + half_l * absf(cos(rel_yaw)) + 0.40
	var loc := inv_xf * out
	var prev_loc := inv_xf * prev
	var bm := _get_active_base_mode()
	var core_hx := (28.0 if bm == LaunchMode.CRAWLER_5BAY else (24.0 if bm == LaunchMode.ROBO_AUX_FLANK else 27.2)) + v_ex
	var core_z_min := (-41.5 if bm == LaunchMode.CRAWLER_5BAY else (-17.5 if bm == LaunchMode.ROBO_AUX_FLANK else -22.5)) - v_ez
	var core_z_max := (+41.5 if bm == LaunchMode.CRAWLER_5BAY else (+17.5 if bm == LaunchMode.ROBO_AUX_FLANK else +21.5)) + v_ez
	if absf(loc.x) < core_hx and loc.z > core_z_min and loc.z < core_z_max:
		hit_wall = true
		_last_base_obb_blocks += 1
		var dx_out := core_hx - absf(loc.x)
		var dz_front := absf(loc.z - core_z_min)
		var dz_rear := absf(core_z_max - loc.z)
		if dx_out <= minf(dz_front, dz_rear):
			var sgn_x := 1.0 if (prev_loc.x >= 0.0 if absf(prev_loc.x) > 0.5 else loc.x >= 0.0) else -1.0
			loc.x = sgn_x * (core_hx + 0.25)
			hit_normal = (xf.basis.x * sgn_x).normalized()
		elif dz_front <= dz_rear:
			loc.z = core_z_min - 0.25
			hit_normal = (-xf.basis.z).normalized()
		else:
			loc.z = core_z_max + 0.25
			hit_normal = (xf.basis.z).normalized()
		out = xf * Vector3(loc.x, 0.0, loc.z)
		out.y = 0.0
		hit_pos = out
	# Also guard Form 1 HQ +18.5m Retracted Sliding Flank Armor (`|X| in [15..23], Z in [+3.5..+33.0]`) when HQ flanks are open!
	if bm == LaunchMode.HQ_FLANK_B1 and _hq_flank_open_cached > 0.08:
		var f_x0 := 15.0 - v_ex
		var f_x1 := 23.0 + v_ex
		var f_z0 := +3.5 - v_ez
		var f_z1 := +33.0 + v_ez
		loc = inv_xf * out
		if absf(loc.x) > f_x0 and absf(loc.x) < f_x1 and loc.z > f_z0 and loc.z < f_z1:
			hit_wall = true
			_last_base_obb_blocks += 1
			var sgn_fx := 1.0 if loc.x >= 0.0 else -1.0
			var d_fx := f_x1 - absf(loc.x)
			var d_fz := f_z1 - loc.z
			if d_fx <= d_fz:
				loc.x = sgn_fx * (f_x1 + 0.25)
				hit_normal = (xf.basis.x * sgn_fx).normalized()
			else:
				loc.z = f_z1 + 0.25
				hit_normal = (xf.basis.z).normalized()
			out = xf * Vector3(loc.x, 0.0, loc.z)
			out.y = 0.0
			hit_pos = out
	# Also guard 95-deg Open Crawler Front Clamshell Wings + Deployed Ramp '1' & Rear Ramps when deployed!
	if bm == LaunchMode.CRAWLER_5BAY and _crwl_bay_open_cached > 0.15:
		var w_x0 := 27.0 - v_ex
		var w_x1 := 50.5 + v_ex
		var w_z0 := -38.0 - v_ez
		var w_z1 := +1.0 + v_ez
		loc = inv_xf * out
		if absf(loc.x) > w_x0 and absf(loc.x) < w_x1 and loc.z > w_z0 and loc.z < w_z1:
			hit_wall = true
			_last_base_obb_blocks += 1
			var sgn_wx := 1.0 if loc.x >= 0.0 else -1.0
			var d_out_x := w_x1 - absf(loc.x)
			var d_zf := absf(loc.z - w_z0)
			var d_zr := absf(w_z1 - loc.z)
			if d_out_x <= minf(d_zf, d_zr):
				loc.x = sgn_wx * (w_x1 + 0.25)
				hit_normal = (xf.basis.x * sgn_wx).normalized()
			elif d_zf <= d_zr:
				loc.z = w_z0 - 0.25
				hit_normal = (-xf.basis.z).normalized()
			else:
				loc.z = w_z1 + 0.25
				hit_normal = (xf.basis.z).normalized()
			out = xf * Vector3(loc.x, 0.0, loc.z)
			out.y = 0.0
			hit_pos = out
		# Deployed Steel Viaduct Ramp '1' (`|X| < 6.5, Z in [-63.0..-39.0]`) & Rear Ramps (`|X| in [19.0..32.0], Z in [+12.0..+31.5]`)
		loc = inv_xf * out
		var r1_hx := 6.5 + v_ex
		var r1_z0 := -63.0 - v_ez
		var r1_z1 := -39.0 + v_ez
		if absf(loc.x) < r1_hx and loc.z > r1_z0 and loc.z < r1_z1:
			hit_wall = true
			_last_base_obb_blocks += 1
			var sgn_r1 := 1.0 if (prev_loc.x >= 0.0 if absf(prev_loc.x) > 0.5 else loc.x >= 0.0) else -1.0
			if prev_loc.z <= r1_z0 + 0.5 or absf(loc.z - r1_z0) < (r1_hx - absf(loc.x)):
				loc.z = r1_z0 - 0.25
				hit_normal = (-xf.basis.z).normalized()
			else:
				loc.x = sgn_r1 * (r1_hx + 0.25)
				hit_normal = (xf.basis.x * sgn_r1).normalized()
			out = xf * Vector3(loc.x, 0.0, loc.z)
			out.y = 0.0
			hit_pos = out

	if hit_wall and emit_fx:
		impact_spd = maxf(0.0, -(_veh_vel[vi_p].x * hit_normal.x + _veh_vel[vi_p].z * hit_normal.z)) if hit_normal.length_squared() > 0.01 else Vector2(_veh_vel[vi_p].x, _veh_vel[vi_p].z).length()
		if impact_spd > 5.5 and _veh_wall_cd[vi_p] <= 0.0:
			_veh_wall_cd[vi_p] = 0.45
			_last_wall_bounce_count += 1
			var imp_n := clampf(impact_spd / 22.0, 0.45, 1.45)
			_veh_heave_vel[vi_p] -= 1.45 * imp_n
			_veh_pitch_vel[vi_p] += 0.58 * imp_n
			_veh_roll_vel[vi_p] += randf_range(-0.45, 0.45) * imp_n
			_spawn_cinema_sparks(hit_pos + Vector3(0.0, 1.2, 0.0), 6)
			if sfx != null and (is_piloted_squad or out.distance_to(_observer_world_pos) < 80.0):
				sfx.play_mecha_sfx("mecha_armor_hit", -5.5, 0.05, 1.12)
	return {"pos": out, "hit_wall": hit_wall, "hit_normal": hit_normal, "impact_speed": impact_spd}


func _clamp_safe_ground(p: Vector3, prev: Vector3) -> Vector3:
	return _clamp_safe_ground_phys(0, p, prev)["pos"] as Vector3


func _step_ground4_ai_support(delta: float, anchor_pos: Vector3) -> void:
	## Autonomous Physics-Driven Ground Support for #01/#03/#04/#05 (used when player is flying #02 PatGyror with Unmanned AI ON!)
	if _vehicles.size() < 5:
		return
	_ai_target_scan_t -= delta
	if _ai_target_scan_t <= 0.0:
		_ai_target_scan_t = 0.45
		_scan_ai_hostile_target()
	var has_tgt: bool = is_instance_valid(_ai_cached_target) and bool(_ai_cached_target.get("is_ko") != true) and bool(_ai_cached_target.get("entity_enabled") != false)
	var ground_ids: Array[int] = [0, 2, 3, 4]
	if has_tgt:
		_ai_orbit_ang += delta * (0.34 if _ai_cached_target_giant else 0.68)
		var t_pos := _ai_cached_target.global_position
		var aim_pt := t_pos + Vector3(0.0, 32.0 if _ai_cached_target_giant else 1.35, 0.0)
		var g_rad := 112.0 if _ai_cached_target_giant else 38.0
		for gi in ground_ids.size():
			var idx: int = ground_ids[gi]
			var v := _vehicles[idx]
			var ang_i := _ai_orbit_ang + float(gi) * (TAU * 0.25)
			var raw_slot := Vector3(t_pos.x + cos(ang_i) * g_rad, 0.0, t_pos.z + sin(ang_i) * g_rad)
			_step_autonomous_wheeled_vehicle(idx, delta, raw_slot, v.rotation.y, float(VEHICLE_SPECS[idx]["max_turbo"]) * 0.92, false, 20.0, 0.0, 1.0)
			_ai_fire_cds[idx] -= delta
			if _ai_fire_cds[idx] <= 0.0 and v.global_position.distance_to(t_pos) < (245.0 if _ai_cached_target_giant else 125.0):
				_ai_fire_cds[idx] = randf_range(1.65, 2.35)
				_spawn_ai_support_bolt(idx, v.global_position + Vector3(0.0, 4.4, 0.0), aim_pt)
	else:
		var lead0 := _vehicles[0]
		var db_ai := MegaloCityLayout.get_drive_bounds(is_neo_city_active)
		var target_pt := Vector3(clampf(anchor_pos.x, db_ai.position.x + 24.0, db_ai.end.x - 24.0), 0.0, clampf(anchor_pos.z, db_ai.position.y + 24.0, db_ai.end.y - 24.0))
		var to_a := Vector3(target_pt.x - lead0.global_position.x, 0.0, target_pt.z - lead0.global_position.z)
		if to_a.length() < 26.0:
			var wp_e: Vector3 = AI_PATROL_ROUTE[_ai_wp_idx % AI_PATROL_ROUTE.size()]
			target_pt = wp_e
			if Vector2(wp_e.x - lead0.global_position.x, wp_e.z - lead0.global_position.z).length() < 18.0:
				_ai_wp_idx = (_ai_wp_idx + 1) % AI_PATROL_ROUTE.size()
		for gi in ground_ids.size():
			var idx: int = ground_ids[gi]
			var v := _vehicles[idx]
			var tgt_g: Vector3 = target_pt if idx == 0 else (_clamp_safe_ground_phys(idx, get_deployed_formation_pos(idx, lead0.global_position, lead0.rotation.y), v.global_position)["pos"] as Vector3)
			_step_autonomous_wheeled_vehicle(idx, delta, tgt_g, lead0.rotation.y, float(VEHICLE_SPECS[idx]["max_patrol"]) * 0.96, idx != 0, 20.0, 0.0, 1.0)
	_resolve_squad_pairwise_and_world_collisions(delta, ground_ids)


func _step_squad_autodrive_ai(delta: float) -> void:
	## Deep Autonomous Physics-Driven Self-Driving Boulevard Patrol + Tactical Combat Support AI (5-Squad OR #01 Solo)!
	var is_solo := (state == State.PATSTRIKER_01_SOLO)
	if _vehicles.is_empty() or (not is_solo and _vehicles.size() < 5):
		return
	_ai_target_scan_t -= delta
	if _ai_target_scan_t <= 0.0:
		_ai_target_scan_t = 0.45
		_scan_ai_hostile_target()

	var has_tgt: bool = is_instance_valid(_ai_cached_target) and bool(_ai_cached_target.get("is_ko") != true) and bool(_ai_cached_target.get("entity_enabled") != false)
	if has_tgt != _ai_combat_active:
		_ai_combat_active = has_tgt
		_ai_mode_label = "YỂM TRỢ CHIẾN ĐẤU!" if has_tgt else "TUẦN TRA ĐẠI LỘ"
		state_changed.emit(state, get_state_short_label())

	var ground_ids: Array[int] = [0]
	if not is_solo:
		ground_ids = [0, 2, 3, 4]
	var lead := _vehicles[0]
	if not has_tgt:
		var wp: Vector3 = AI_PATROL_ROUTE[_ai_wp_idx % AI_PATROL_ROUTE.size()]
		var to_wp := Vector3(wp.x - lead.global_position.x, 0.0, wp.z - lead.global_position.z)
		var dist_wp := to_wp.length()
		if dist_wp < 16.0:
			_ai_wp_idx = (_ai_wp_idx + 1) % AI_PATROL_ROUTE.size()
			wp = AI_PATROL_ROUTE[_ai_wp_idx]
			to_wp = Vector3(wp.x - lead.global_position.x, 0.0, wp.z - lead.global_position.z)
		var steer_d0 := _compute_veh_whisker_steer(0, lead.global_position, to_wp, 24.0)
		var want_yaw := atan2(-steer_d0.x, -steer_d0.z)
		var dyaw := wrapf(want_yaw - lead.rotation.y, -PI, PI)
		var turn_sharp := absf(dyaw)
		var tgt_spd := lerpf(29.5, 14.5, clampf(turn_sharp / 1.15, 0.0, 1.0))
		lead_speed_mps = move_toward(lead_speed_mps, tgt_spd, 18.0 * delta)
		lead_steer_rad = lerpf(lead_steer_rad, clampf(dyaw * 1.45, -0.46, 0.46), minf(1.0, delta * 8.0))
		var prev_y0 := lead.rotation.y
		lead.rotation.y = lerp_angle(lead.rotation.y, want_yaw, minf(1.0, delta * 2.85))
		var fwd0 := -lead.global_transform.basis.z
		_veh_vel[0] = _veh_vel[0].lerp(fwd0 * lead_speed_mps, minf(1.0, delta * float(VEH_PHYS[0]["grip"]) * 0.78))
		var cr0 := _clamp_safe_ground_phys(0, lead.global_position + _veh_vel[0] * delta, lead.global_position)
		var p0_s: Vector3 = cr0["pos"]
		lead.global_position.x = p0_s.x
		lead.global_position.z = p0_s.z
		var spd0 := Vector2(_veh_vel[0].x, _veh_vel[0].z).length()
		var f_acc0 := (spd0 - _veh_prev_fwd_spd[0]) / maxf(0.008, delta)
		_veh_prev_fwd_spd[0] = spd0
		var l_acc0 := clampf(spd0 * (wrapf(lead.rotation.y - prev_y0, -PI, PI) / maxf(0.008, delta)), -28.0, 28.0)
		_apply_vehicle_suspension_2nd_order(0, delta, f_acc0, l_acc0, 0.0, spd0)
		speed_kmh = spd0 * 3.6
		_spin_vehicle_wheels_and_rotors(0, delta, lead_steer_rad, 1.0)

		if not is_solo:
			for i in [2, 3, 4]:
				var v := _vehicles[i]
				var tgt_p: Vector3 = _clamp_safe_ground_phys(i, get_deployed_formation_pos(i, lead.global_position, lead.rotation.y), v.global_position)["pos"]
				_step_autonomous_wheeled_vehicle(i, delta, tgt_p, lead.rotation.y, float(VEHICLE_SPECS[i]["max_turbo"]), true, 20.0, 0.0, 1.0)

			var v2 := _vehicles[1]
			var air_off := Vector3(14.0 * cos(_time * 0.55), 0.0, -8.0 + 10.0 * sin(_time * 0.55)).rotated(Vector3.UP, lead.rotation.y)
			var air_tgt := lead.global_position + air_off + Vector3(0.0, 26.5 + 3.2 * sin(_time * 1.3), 0.0)
			var to_a := air_tgt - v2.global_position
			var da := to_a.length()
			if da > 0.5:
				var air_spd := clampf(da * 1.7 + lead_speed_mps * 0.9, 14.0, 56.0)
				_veh_vel[1] = _veh_vel[1].lerp((to_a / da) * air_spd, minf(1.0, delta * 3.8))
				v2.global_position += _veh_vel[1] * delta
				v2.global_position.y = maxf(2.0, v2.global_position.y)
				var ty_a := atan2(-_veh_vel[1].x, -_veh_vel[1].z) if Vector2(_veh_vel[1].x, _veh_vel[1].z).length() > 3.5 else lead.rotation.y
				var bank := clampf(-wrapf(ty_a - v2.rotation.y, -PI, PI) * 0.72, -0.42, 0.42)
				v2.rotation.y = lerp_angle(v2.rotation.y, ty_a, minf(1.0, delta * 4.0))
				v2.rotation.x = lerpf(v2.rotation.x, deg_to_rad(-5.0), minf(1.0, delta * 4.0))
				v2.rotation.z = lerpf(v2.rotation.z, bank, minf(1.0, delta * 4.5))
			_set_patgyror_rotor_fold(0.0)
			_set_vtol_flare(true, v2.global_position + Vector3(0.0, -0.5, 0.0), 0.55)
			_spin_vehicle_wheels_and_rotors(1, delta, 0.0, 2.0)
	else:
		_ai_orbit_ang += delta * (0.34 if _ai_cached_target_giant else 0.72)
		var t_pos := _ai_cached_target.global_position
		var aim_pt := t_pos + Vector3(0.0, 32.0 if _ai_cached_target_giant else 1.35, 0.0)
		var g_rad := 112.0 if _ai_cached_target_giant else 36.0
		for gi in ground_ids.size():
			var idx: int = ground_ids[gi]
			var v := _vehicles[idx]
			var ang_i := _ai_orbit_ang + float(gi) * (TAU * 0.25)
			var raw_slot := Vector3(t_pos.x + cos(ang_i) * g_rad, 0.0, t_pos.z + sin(ang_i) * g_rad)
			_step_autonomous_wheeled_vehicle(idx, delta, raw_slot, v.rotation.y, float(VEHICLE_SPECS[idx]["max_turbo"]) * 0.94, false, 22.0, 0.0, 1.0)
			if idx == 0:
				var spd_c0 := Vector2(_veh_vel[0].x, _veh_vel[0].z).length()
				lead_speed_mps = spd_c0
				speed_kmh = spd_c0 * 3.6
			_ai_fire_cds[idx] -= delta
			if _ai_fire_cds[idx] <= 0.0 and v.global_position.distance_to(t_pos) < (240.0 if _ai_cached_target_giant else 120.0):
				_ai_fire_cds[idx] = randf_range(1.65, 2.35)
				_spawn_ai_support_bolt(idx, v.global_position + Vector3(0.0, 4.4, 0.0), aim_pt)

		if not is_solo:
			var v2 := _vehicles[1]
			var a_rad := 74.0 if _ai_cached_target_giant else 32.0
			var a_ang := -_ai_orbit_ang * 1.45
			var a_alt := (42.0 if _ai_cached_target_giant else 22.0) + 4.0 * sin(_time * 2.1)
			var a_slot := Vector3(t_pos.x + cos(a_ang) * a_rad, a_alt, t_pos.z + sin(a_ang) * a_rad)
			var to_a2 := a_slot - v2.global_position
			var da2 := to_a2.length()
			if da2 > 0.5:
				var spd_a2 := clampf(da2 * 2.0, 20.0, 62.0)
				_veh_vel[1] = _veh_vel[1].lerp((to_a2 / da2) * spd_a2, minf(1.0, delta * 4.2))
				v2.global_position += _veh_vel[1] * delta
				v2.global_position.y = maxf(6.0, v2.global_position.y)
				var ty_a2 := atan2(-_veh_vel[1].x, -_veh_vel[1].z)
				v2.rotation.y = lerp_angle(v2.rotation.y, ty_a2, minf(1.0, delta * 4.5))
				v2.rotation.x = lerpf(v2.rotation.x, deg_to_rad(-8.0), minf(1.0, delta * 4.0))
				v2.rotation.z = lerpf(v2.rotation.z, deg_to_rad(22.0), minf(1.0, delta * 4.0))
			_set_patgyror_rotor_fold(0.0)
			_set_vtol_flare(true, v2.global_position + Vector3(0.0, -0.5, 0.0), 0.85)
			_spin_vehicle_wheels_and_rotors(1, delta, 0.0, 2.4)
			_ai_fire_cds[1] -= delta
			if _ai_fire_cds[1] <= 0.0 and v2.global_position.distance_to(t_pos) < 280.0:
				_ai_fire_cds[1] = randf_range(1.15, 1.65)
				_spawn_ai_support_bolt(1, v2.global_position + Vector3(0.0, 1.5, 0.0), aim_pt)

	_resolve_squad_pairwise_and_world_collisions(delta, ground_ids)


func _spawn_ai_support_bolt(veh_idx: int, origin: Vector3, aim_pos: Vector3, dmg_override: float = -1.0, speed_override: float = -1.0, label_override: String = "", grant_sq_gauge: bool = false) -> void:
	for b in _ai_bolt_pool:
		if not bool(b["active"]):
			var dir := (aim_pos - origin).normalized()
			if dir.length_squared() < 0.01:
				return
			var mi: MeshInstance3D = b["node"]
			mi.material_override = _ai_bolt_mats[clampi(veh_idx, 0, 4)]
			mi.global_position = origin
			mi.look_at(origin + dir, Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT)
			mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			mi.visible = true
			b["active"] = true
			b["dir"] = dir
			b["speed"] = speed_override if speed_override > 0.0 else (175.0 if veh_idx == 1 else 148.0)
			b["life"] = 2.1
			b["dmg"] = dmg_override if dmg_override > 0.0 else ((72.0 if veh_idx == 1 else 58.0) if _ai_cached_target_giant else 42.0)
			b["label"] = label_override if label_override != "" else ("%s YỂM TRỢ!" % VEHICLE_LABELS[clampi(veh_idx, 0, 4)])
			b["target"] = _ai_cached_target
			b["is_giant"] = _ai_cached_target_giant
			b["grant_sq_gauge"] = grant_sq_gauge
			if sfx != null:
				sfx.play_sfx("laser_shot", -9.0, 0.08, 1.15 if veh_idx == 1 else (0.86 if veh_idx == 2 else 0.98))
			return


func _spawn_ai_impact_ring(pos: Vector3, max_r: float) -> void:
	for r in _ai_ring_pool:
		if not bool(r["active"]):
			var mi: MeshInstance3D = r["node"]
			mi.global_position = pos
			mi.scale = Vector3.ONE * 1.5
			mi.visible = true
			r["active"] = true
			r["life"] = float(r["max_life"])
			r["max_r"] = max_r
			return


func _clear_ai_support_fx() -> void:
	for b in _ai_bolt_pool:
		b["active"] = false
		var mi: MeshInstance3D = b["node"]
		if is_instance_valid(mi):
			mi.visible = false
	for r in _ai_ring_pool:
		r["active"] = false
		var rm: MeshInstance3D = r["node"]
		if is_instance_valid(rm):
			rm.visible = false


func _step_ai_support_fx(delta: float) -> void:
	for b in _ai_bolt_pool:
		if not bool(b["active"]):
			continue
		var mi: MeshInstance3D = b["node"]
		b["life"] = float(b["life"]) - delta
		var dir: Vector3 = b["dir"]
		mi.global_position += dir * float(b["speed"]) * delta
		var hit := false
		var tgt: Node3D = b["target"]
		if is_instance_valid(tgt) and bool(tgt.get("is_ko") != true) and bool(tgt.get("entity_enabled") != false):
			var is_big: bool = bool(b["is_giant"])
			var ctr := tgt.global_position + Vector3(0.0, 32.0 if is_big else 1.2, 0.0)
			if mi.global_position.distance_to(ctr) < (24.0 if is_big else 3.8):
				if tgt.has_method("apply_hit"):
					tgt.apply_hit(float(b["dmg"]), mi.global_position, dir, str(b["label"]))
				elif tgt.has_method("take_damage"):
					tgt.take_damage(float(b["dmg"]), dir, str(b["label"]))
				if bool(b.get("grant_sq_gauge", false)):
					sq_gauge = minf(100.0, sq_gauge + 3.5)
				_spawn_ai_impact_ring(mi.global_position, 11.0 if is_big else 3.8)
				hit = true
		if hit or float(b["life"]) <= 0.0:
			b["active"] = false
			mi.visible = false

	for r in _ai_ring_pool:
		if not bool(r["active"]):
			continue
		var rm: MeshInstance3D = r["node"]
		r["life"] = float(r["life"]) - delta
		if float(r["life"]) <= 0.0:
			r["active"] = false
			rm.visible = false
		else:
			var frac := clampf(float(r["life"]) / float(r["max_life"]), 0.0, 1.0)
			var sc := lerpf(float(r["max_r"]), 1.8, frac)
			rm.scale = Vector3(sc, 0.35 * frac, sc)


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
		_trigger_cinema_trauma(13.0, -7.5, 0.58)
		if sfx != null:
			sfx.play_mecha_sfx("mecha_step", 0.5, 0.0, 0.85)
			sfx.play_transform_sfx("transform_lock_clank", -0.4, 0.95)
		ground_quake_impulse.emit(_combine_center, 0.75)

	# Golden Tokusatsu Gattai Flash Burst at climax (0.78..1.0)!
	_gattai_ring.scale = Vector3.ONE * (4.0 + u * 26.0)
	_gattai_ring.rotation.y += delta * 4.5
	if u >= 0.78:
		var fu := (u - 0.78) / 0.22
		if not _gattai_flash_played:
			_gattai_flash_played = true
			_trigger_cinema_trauma(17.0, 9.5, 0.75)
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

	# Sweeping heroic low-angle Tokusatsu Gattai camera w/ dynamic telephoto zoom & trauma!
	_cinema_prog_01 = u
	_cinema_title = "TOKUSOU GATTAI · DEKARANGER ROBO!!"
	_cinema_sub = "HỢP THỂ 5 XE DEKAMACHINE THÀNH CHIẾN GIÁP 45M!"
	_cinema_slate = "SHOT G1 · GATTAI 45M · 38°"
	_cinema_accent = Color(1.0, 0.84, 0.24)
	var eu_c := _smoothstep01(u)
	var ang := _combine_yaw + lerpf(-0.95, 0.55, eu_c)
	var dist_c := lerpf(58.0, 72.0, eu_c)
	_aim_cinema_world(
		_combine_center + Vector3(sin(ang) * dist_c, lerpf(8.5, 24.0, eu_c), cos(ang) * dist_c),
		_combine_center + Vector3(0.0, lerpf(12.0, 26.0, eu_c), 0.0),
		lerpf(38.0, 44.0, eu_c)
	)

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
	## Deep Physics 2-Phase Separation (1.42s):
	##   Phase A (0.00 -> 0.96s): Ballistic parabolic fan-out w/ aero pitch/roll & #02 VTOL descent flare!
	##   Phase B (0.96 -> 1.42s): Real mass-weighted 2nd-order shock-absorber touchdown bounce + rolling tire coast-out + brake dive!
	_state_t += delta
	var total_dur := 1.42
	var air_dur := 0.96
	var u_all := clampf(_state_t / total_dur, 0.0, 1.0)
	var u_air := clampf(_state_t / air_dur, 0.0, 1.0)
	var eu := _heavy_mech_ease(u_air)
	var drop_arc := pow(1.0 - eu, 1.42)
	var fwd_split := Vector3(-sin(_combine_yaw), 0.0, -cos(_combine_yaw))

	if u_air < 1.0:
		for i in range(5):
			var dst := _veh_split_dst[i] if _veh_split_dst[i].length_squared() > 0.01 else get_deployed_formation_pos(i, _combine_center, _combine_yaw)
			var sx := lerpf(_veh_start_pos[i].x, dst.x, eu)
			var sz := lerpf(_veh_start_pos[i].z, dst.z, eu)
			var sy := maxf(0.0, _veh_start_pos[i].y * drop_arc)
			_vehicles[i].global_position = Vector3(sx, sy, sz)
			var side_roll := (1.0 if (i == 1 or i == 3) else (-1.0 if (i == 2 or i == 4) else 0.0)) * deg_to_rad(8.5) * sin(u_air * PI)
			var land_pitch := deg_to_rad(10.5 if i != 1 else 6.0) * (1.0 - eu) * (1.0 - eu)
			_vehicles[i].rotation = Vector3(-land_pitch, _combine_yaw, side_roll)
			if i == 1:
				var flare_k := clampf((12.0 - sy) / 10.0, 0.0, 1.0)
				_set_vtol_flare(flare_k > 0.1, _vehicles[1].global_position + Vector3(0.0, -0.45, 0.0), flare_k * 0.72)
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 2.0 if i == 1 else 1.2)
	else:
		if _cue_cinema_once("split_touchdown", true):
			_trigger_cinema_trauma(8.5, -4.0, 0.34)
			ground_quake_impulse.emit(_combine_center, 0.42)
			if sfx != null:
				sfx.play_sfx("dm_land", -3.8, 0.02, 0.92)
			var drop_imp := [-1.65, -0.95, -2.35, -1.95, -1.55]
			for i in range(5):
				var dst_td := _veh_split_dst[i] if _veh_split_dst[i].length_squared() > 0.01 else get_deployed_formation_pos(i, _combine_center, _combine_yaw)
				_vehicles[i].global_position = Vector3(dst_td.x, 0.0, dst_td.z)
				_vehicles[i].rotation = Vector3(0.0, _combine_yaw, 0.0)
				_veh_heave_vel[i] = float(drop_imp[i])
				_veh_pitch_vel[i] = 0.38 if i != 1 else 0.18
				_veh_vel[i] = fwd_split * (6.2 if i != 2 else 4.8)
				_veh_prev_fwd_spd[i] = _veh_vel[i].length()
				_veh_prev_pos[i] = _vehicles[i].global_position
			_set_vtol_flare(false)
		# Live 2nd-order suspension absorption + brief rolling tire coast-out & brake dive to crisp halt w/ capsule separation!
		for i in range(5):
			var v := _vehicles[i]
			var prev_s := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
			_veh_vel[i] = _veh_vel[i].move_toward(Vector3.ZERO, 15.5 * delta)
			var cur_s := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
			if cur_s > 0.08:
				var safe_roll: Vector3 = _clamp_safe_ground_phys(i, v.global_position + _veh_vel[i] * delta, v.global_position)["pos"]
				v.global_position.x = safe_roll.x
				v.global_position.z = safe_roll.z
			var brake_acc := (cur_s - prev_s) / maxf(0.008, delta)
			_veh_prev_fwd_spd[i] = cur_s
			v.rotation.y = lerp_angle(v.rotation.y, _combine_yaw, 1.0 - exp(-10.0 * delta))
			_apply_vehicle_suspension_2nd_order(i, delta, brake_acc, 0.0, 0.0, cur_s)
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.35 if i == 1 else 0.9)
		_resolve_squad_pairwise_and_world_collisions(delta, [0, 1, 2, 3, 4])

	var vfx_fade := pow(1.0 - eu, 1.75)
	_gattai_sphere.scale = Vector3.ONE * maxf(0.1, 11.5 * vfx_fade)
	_gattai_ring.scale = Vector3.ONE * (15.5 * pow(1.0 - eu, 1.35) + 1.5)
	_gattai_light.light_energy = 5.5 * vfx_fade
	_gattai_light.visible = (_gattai_light.light_energy > 0.01)

	_cinema_prog_01 = u_all
	_cinema_title = "DEKARANGER ROBO · TÁCH ĐỘI HÌNH 5 XE!"
	_cinema_sub = "GIẢI HỢP THỂ 45M VỀ 5 XE DEKAMACHINE!"
	_cinema_slate = "SHOT G2 · SPLIT · 54°"
	_cinema_accent = Color(0.28, 0.92, 1.0)
	var cam_e := _smoothstep01(u_all)
	# Hero front-3/4 elevated angle along open avenue looking slightly back at all 5 fanning vehicles (+ DekaBase HQ behind them!)
	var ang := _combine_yaw + lerpf(-0.24, 0.16, cam_e)
	var sp_dist := lerpf(62.0, 56.0, cam_e)
	var cam_off := Vector3(sin(ang) * sp_dist, lerpf(24.0, 18.5, cam_e), -cos(ang) * sp_dist)
	var look_off := Vector3(0.0, lerpf(6.5, 2.6, cam_e), 8.5).rotated(Vector3.UP, _combine_yaw)
	_aim_cinema_world(
		_combine_center + cam_off,
		_combine_center + look_off,
		lerpf(56.0, 54.0, cam_e)
	)

	if u_all >= 1.0:
		_fx_root.visible = false
		_gattai_light.light_energy = 0.0
		_gattai_light.visible = false
		_set_vtol_flare(false)
		state = State.SQUAD_5_VEHICLES
		for i in range(5):
			_veh_vel[i] = Vector3.ZERO
			_veh_prev_fwd_spd[i] = 0.0
			_veh_prev_pos[i] = _vehicles[i].global_position
		# Pre-align chase camera behind active vehicle so handoff from cinema -> driving is 100% seamless (0° jump!)
		cam_yaw = _combine_yaw
		_cam_yaw_vis = _combine_yaw
		cam_pitch = deg_to_rad(14.0)
		_cam_pitch_vis = cam_pitch
		if _cam_pivot != null and not _vehicles.is_empty():
			var tgt_pv := clampi(_pending_pilot_vehicle_idx, 0, _vehicles.size() - 1)
			_cam_pivot.global_position = _vehicles[tgt_pv].global_position + Vector3(0.0, float(VEHICLE_SPECS[tgt_pv]["cam_h"]), 0.0)
		if _pending_recall_after_split:
			_pending_recall_after_split = false
			_reset_vehicle_suspension(-1)
			state_changed.emit(state, get_state_short_label())
			request_recall_to_hangar()
		elif _pending_autodrive_after_split:
			_pending_autodrive_after_split = false
			_pending_pilot_after_launch = false
			auto_drive_ai_enabled = true
			_ai_wp_idx = _find_nearest_patrol_wp(get_lead_vehicle_pos())
			_ai_target_scan_t = 0.0
			state_changed.emit(state, get_state_short_label())
			split_completed.emit(_combine_center, _combine_yaw, false)
			voice_line_triggered.emit(
				"TÁCH 5 XE · BẬT AI TỰ CHẠY! [Shift+5]",
				"Đã tách Dekaranger Robo 45m về 5 xe DekaMachine & kích hoạt chế độ TỰ CHẠY TUẦN TRA + YỂM TRỢ!",
				4.4
			)
		elif _pending_pilot_patgyror_after_split:
			_pending_pilot_patgyror_after_split = false
			state_changed.emit(state, get_state_short_label())
			patgyror_flight_ready.emit()
		else:
			var want_p := _pending_pilot_after_launch
			_pending_pilot_after_launch = false
			active_vehicle_idx = clampi(_pending_pilot_vehicle_idx, 0, 4)
			if active_vehicle_idx == 1:
				active_vehicle_idx = 0
			state_changed.emit(state, get_state_short_label())
			split_completed.emit(_combine_center, _combine_yaw, want_p)


func _step_recalling_hq_flank(delta: float) -> void:
	## Deep Physics HQ Flank Recall: Real Mass-Weighted Velocity Inertia + 2nd-Order Spring-Damper Suspension (28/28 Struts Grounded!) + Brake Dive/Corner Roll + Single-File Door Gate + Watchdog!
	_state_t += delta
	var xf := _get_base_transform()
	var inv_xf := xf.affine_inverse()
	var byaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0
	var chase_in := 1.0 - fposmod(_state_t * 1.45, 1.0)
	var flank_ready := _hq_flank_open_cached >= 0.92
	# Single-file queue predecessor per flank: East (+X) #01 -> #02 -> #04; West (-X) #03 -> #05
	var queue_pred := [-1, 0, -1, 1, 2]
	var all_parked := true
	var sm_yaw := 1.0 - exp(-9.5 * delta)
	var sm_tilt := 1.0 - exp(-8.5 * delta)

	for i in range(5):
		var v := _vehicles[i]
		if _veh_recall_phase[i] >= 2:
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 0.12)
			continue
		# Unbreakable failsafe watchdog: never let a distant/obstructed vehicle hang recall indefinitely!
		var recall_dist_i: float = _veh_start_pos[i].distance_to(get_bay_apron_world_pos(i)) if i < _veh_start_pos.size() else 0.0
		var hq_watchdog_t := maxf(12.5, recall_dist_i / 28.0)
		if _state_t > hq_watchdog_t:
			_veh_recall_phase[i] = 2
			v.visible = false
			v.global_position = get_bay_park_world_pos(i)
			v.rotation = Vector3(0.0, byaw, 0.0)
			_veh_prev_pos[i] = v.global_position
			_veh_vel[i] = Vector3.ZERO
			if i == 1: _set_vtol_flare(false)
			continue
		all_parked = false
		var sx := 1.0 if (i == 0 or i == 1 or i == 3) else -1.0
		var loc := inv_xf * v.global_position
		var prev_yaw_i := v.rotation.y
		var grip_i: float = float(VEH_PHYS[i]["grip"])
		if _veh_recall_phase[i] == 0:
			# Phase 0: Hull-safe perimeter route w/ real velocity inertia, acceleration squat, cornering body roll & braking dive!
			var slot_w := get_bay_apron_world_pos(i)
			var slot_loc := inv_xf * slot_w
			var wp_loc := slot_loc if i == 1 else _compute_hull_safe_waypoint_local(loc, slot_loc, LaunchMode.HQ_FLANK_B1, i)
			var wp_w := xf * wp_loc
			var to_w := Vector2(wp_w.x - v.global_position.x, wp_w.z - v.global_position.z)
			var dist := to_w.length()
			if (dist < 1.35 and wp_loc.distance_to(slot_loc) < 1.4) or _state_t > maxf(8.8, recall_dist_i / 28.0):
				_veh_recall_phase[i] = 1
			elif dist > 0.05:
				var max_s := 62.0 if i == 1 else 58.0
				var tgt_spd := lerpf(18.0, max_s, clampf(dist / 28.0, 0.0, 1.0))
				var raw_d3 := Vector3(to_w.x / dist, 0.0, to_w.y / dist)
				var nav_d3 := raw_d3 if (i == 1 or dist < 12.0) else _compute_veh_whisker_steer(i, v.global_position, raw_d3, 22.0)
				if i != 1 and nav_d3.dot(raw_d3) < 0.96:
					_last_recall_wall_avoids += 1
				var des_vel := Vector3(nav_d3.x * tgt_spd, 0.0, nav_d3.z * tgt_spd)
				_veh_vel[i] = _veh_vel[i].lerp(des_vel, 1.0 - exp(-(grip_i * 0.92) * delta))
				var cur_spd := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
				var step_v := _veh_vel[i] * delta
				var next_xz := Vector3(wp_w.x, 0.0, wp_w.z) if Vector2(step_v.x, step_v.z).length() > dist else Vector3(v.global_position.x + step_v.x, 0.0, v.global_position.z + step_v.z)
				if i != 1:
					var w_chk := _resolve_city_wall_box_only(i, next_xz, v.rotation.y)
					if bool(w_chk["hit"]):
						next_xz = w_chk["pos"] as Vector3
						_last_recall_wall_avoids += 1
				v.global_position.x = next_xz.x; v.global_position.z = next_xz.z
				var ty := atan2(-nav_d3.x, -nav_d3.z)
				var dyaw := wrapf(ty - v.rotation.y, -PI, PI)
				v.rotation.y = lerp_angle(v.rotation.y, ty, sm_yaw)
				var fwd_acc := clampf((cur_spd - _veh_prev_fwd_spd[i]) / maxf(0.008, delta), -32.0, 32.0)
				_veh_prev_fwd_spd[i] = cur_spd
				var yrate := wrapf(v.rotation.y - prev_yaw_i, -PI, PI) / maxf(0.008, delta)
				var lat_acc := clampf(cur_spd * yrate, -28.0, 28.0)
				if i == 1:
					# Fly strictly ABOVE HQ's 12m retracted sliding flank drums (`y = 26m`) whenever behind/beside flank (`loc.x < 35m` or `loc.z > 3.5m`), then descend onto East portal queue!
					var over_flank := (loc.x < 35.0) or (loc.z > 3.5)
					var want_y := 26.0 if over_flank else (maxf(5.2, minf(loc.y, 12.0)) if Vector2(slot_loc.x - loc.x, slot_loc.z - loc.z).length() > 14.0 else 4.8)
					v.global_position.y = lerpf(v.global_position.y, want_y, 1.0 - exp(-5.8 * delta))
					var aero_pitch := clampf(-cur_spd * 0.0022 - fwd_acc * 0.0035, deg_to_rad(-9.0), deg_to_rad(8.0))
					var aero_bank := clampf(-dyaw * 0.42, -deg_to_rad(14.0), deg_to_rad(14.0))
					v.rotation.x = lerpf(v.rotation.x, aero_pitch, sm_tilt)
					v.rotation.z = lerpf(v.rotation.z, aero_bank, sm_tilt)
					_set_patgyror_pod_tilt(clampf(cur_spd / 45.0, 0.0, 0.65))
					_set_vtol_flare(true, v.global_position + Vector3(0.0, -0.5, 0.0), 0.50)
				else:
					_apply_vehicle_suspension_2nd_order(i, delta, fwd_acc, lat_acc, 0.0, cur_spd)
				_spin_vehicle_wheels_and_rotors(i, delta, clampf(dyaw * 1.8, -float(VEH_PHYS[i]["steer_max"]), float(VEH_PHYS[i]["steer_max"])), 1.45 if i == 1 else 0.95)
		else:
			# Phase 1: Brake smoothly into perpendicular portal queue & hold until HQ flanks are open (>=0.92), predecessor is inside, AND #02 rotors are folded 90 deg!
			var pred_i: int = int(queue_pred[i])
			var pred_clear := true
			if pred_i >= 0 and _veh_recall_phase[pred_i] < 2:
				# Strict single-file entry: wait until predecessor finishes entering tunnel (phase>=2) so #02 never overlaps #01 at the amber sill!
				pred_clear = (_state_t > maxf(9.5, recall_dist_i / 28.0))
			if i == 1:
				# Fold twin blue rotor pods 90 deg vertical while hovering outside portal (`X=+45m`) BEFORE crossing `|X| < 26.5m`!
				_set_patgyror_rotor_fold(minf(1.0, _patgyror_fold_01 + delta * 1.95))
			var rotor_ready := (i != 1) or (_patgyror_fold_01 >= 0.96) or (_state_t > maxf(9.5, recall_dist_i / 28.0))
			var half_li_r: float = (VEH_HULL_BOXES[i] as Vector3).z * 0.5
			var entry_w := xf * Vector3(sx * (12.6 + half_li_r), 0.0, -5.0)
			if not (flank_ready and pred_clear and rotor_ready):
				# Smooth automotive braking settle onto suspension springs while centering onto Z=-5.0m perpendicular portal line!
				var slot_align_loc := inv_xf * get_bay_apron_world_pos(i)
				loc.z = lerpf(loc.z, slot_align_loc.z, 1.0 - exp(-6.5 * delta))
				var al_w := xf * loc
				v.global_position.x = al_w.x; v.global_position.z = al_w.z
				var prev_s := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
				_veh_vel[i] = _veh_vel[i].move_toward(Vector3.ZERO, 34.0 * delta)
				var cur_s := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
				var brk_acc := clampf((cur_s - prev_s) / maxf(0.008, delta), -28.0, 8.0)
				_veh_prev_fwd_spd[i] = cur_s
				var to_e := Vector2(entry_w.x - v.global_position.x, entry_w.z - v.global_position.z)
				if to_e.length() > 0.5:
					v.rotation.y = lerp_angle(v.rotation.y, atan2(-to_e.x, -to_e.y), 1.0 - exp(-6.8 * delta))
				if i == 1:
					v.global_position.y = lerpf(v.global_position.y, 4.8 + 0.26 * sin(_time * 3.5), 1.0 - exp(-5.5 * delta))
					v.rotation.x = lerpf(v.rotation.x, deg_to_rad(2.5), sm_tilt)
					v.rotation.z = lerpf(v.rotation.z, 0.0, sm_tilt)
					_set_patgyror_pod_tilt(0.0)
					_set_vtol_flare(true, v.global_position + Vector3(0.0, -0.5, 0.0), 0.48)
				else:
					_apply_vehicle_suspension_2nd_order(i, delta, brk_acc, 0.0, 0.0, cur_s)
				_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.4 if i == 1 else 0.25)
				if _squad_police_rig != null:
					_squad_police_rig.set_vehicle_light_state(i, 1.0 if i != 1 else 0.0, 0.0, 0.0, 0.35)
				continue

			# Drive smoothly straight through the glowing amber flank threshold into dark cavern -> B1 Vault!
			var to_in := Vector2(entry_w.x - v.global_position.x, entry_w.z - v.global_position.z)
			var dist_in := to_in.length()
			if dist_in < 1.9:
				_veh_recall_phase[i] = 2
				v.visible = false
				v.global_position = get_bay_park_world_pos(i)
				v.rotation = Vector3(0.0, byaw, 0.0)
				_veh_prev_pos[i] = v.global_position
				_veh_vel[i] = Vector3.ZERO
				_veh_prev_fwd_spd[i] = 0.0
				if i == 1:
					_set_vtol_flare(false)
			else:
				# Smooth ease-out automotive velocity + suspension settle as vehicle glides across amber cavern sill!
				var spd_in := lerpf(16.0, 36.0, clampf(dist_in / 16.0, 0.0, 1.0))
				var d2_in := to_in / dist_in
				_veh_vel[i] = _veh_vel[i].lerp(Vector3(d2_in.x * spd_in, 0.0, d2_in.y * spd_in), 1.0 - exp(-(grip_i * 1.15) * delta))
				var cur_in := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
				var step_in := minf(dist_in, maxf(12.0, cur_in) * delta)
				v.global_position.x += d2_in.x * step_in
				v.global_position.z += d2_in.y * step_in
				var ty_in := atan2(-d2_in.x, -d2_in.y)
				var dy_in := wrapf(ty_in - v.rotation.y, -PI, PI)
				v.rotation.y = lerp_angle(v.rotation.y, ty_in, 1.0 - exp(-10.5 * delta))
				var f_acc_in := clampf((cur_in - _veh_prev_fwd_spd[i]) / maxf(0.008, delta), -26.0, 26.0)
				_veh_prev_fwd_spd[i] = cur_in
				var l_acc_in := clampf(cur_in * (wrapf(v.rotation.y - prev_yaw_i, -PI, PI) / maxf(0.008, delta)), -22.0, 22.0)
				if i == 1:
					var want_y_in := clampf((dist_in - 12.0) / 16.0, 0.0, 1.0) * 4.8
					v.global_position.y = lerpf(v.global_position.y, want_y_in, 1.0 - exp(-8.5 * delta))
					v.rotation.x = lerpf(v.rotation.x, 0.0, sm_tilt)
					v.rotation.z = lerpf(v.rotation.z, 0.0, sm_tilt)
					_set_vtol_flare(dist_in > 8.0, v.global_position + Vector3(0.0, -0.45, 0.0), clampf((dist_in - 6.0) / 18.0, 0.0, 0.65))
				else:
					_apply_vehicle_suspension_2nd_order(i, delta, f_acc_in, l_acc_in, 0.0, cur_in)
				_spin_vehicle_wheels_and_rotors(i, delta, clampf(dy_in * 1.8, -0.42, 0.42), 1.0)

	if not all_parked:
		var next_open := minf(1.0, _hq_flank_open_cached + delta * 1.35)
		_apply_integrated_bay_doors(next_open, LaunchMode.HQ_FLANK_B1, chase_in)
		_set_hq_steam_puffs(next_open > 0.25 and next_open < 0.98, sin(next_open * PI) * 0.75)
	else:
		_set_hq_steam_puffs(false)
		if _cue_cinema_once("hq_rec_seal_start", true):
			if sfx != null:
				sfx.play_mecha_sfx("mecha_hydraulic", -2.8, 0.0, 0.86)
		var next_r := maxf(0.0, _hq_flank_open_cached - delta * 1.10)
		_apply_integrated_bay_doors(next_r, LaunchMode.HQ_FLANK_B1, chase_in)
		if next_r <= 0.001:
			_trigger_cinema_trauma(11.0, -5.5, 0.45)
			if sfx != null:
				sfx.play_mecha_sfx("mecha_step", -2.6, 0.0, 0.78)
				sfx.play_transform_sfx("transform_lock_clank", -1.2, 0.88)
			_snap_docked_in_hangar(false)
			voice_line_triggered.emit(
				"DEKABASE HQ · KHO B1 & VỎ HÔNG ĐÃ KHÓA KÍN!",
				"Cả 5 xe DekaMachine đã vào gọn hầm ngầm B1 theo hàng lối và trượt đóng kín hai bên vỏ hông DekaBase!",
				4.2
			)
			return

	# Dynamic 2-Cut Theatrical HQ Recall Camera (replaces frozen tripod!)
	var parked_n := 0
	for pi in range(5):
		if _veh_recall_phase[pi] >= 2: parked_n += 1
	_cinema_prog_01 = clampf((float(parked_n) + (1.0 - _hq_flank_open_cached if all_parked else 0.0)) / 6.0, 0.0, 1.0)
	if not all_parked and parked_n < 2:
		_cinema_title = "DEKABASE HQ · THU HỒI 5 XE!"
		_cinema_sub = "DẪN ĐƯỜNG ĐÈN HỔ PHÁCH · ĐỘI 5 XE NỐI ĐUÔI VÀO HẦM B1!"
		_cinema_slate = "SHOT R1 · HQ RECALL APPROACH · 50°"
		_cinema_accent = Color(1.0, 0.72, 0.22)
		var rc1 := _smoothstep01(clampf(_state_t / 3.2, 0.0, 1.0))
		_aim_cinema_world(
			xf * Vector3(lerpf(+76.0, +66.0, rc1), lerpf(17.5, 20.0, rc1), lerpf(-78.0, -60.0, rc1)),
			xf * Vector3(+24.0, 5.5, -15.0),
			lerpf(52.0, 48.0, rc1)
		)
	else:
		_cinema_title = "DEKABASE HQ · KHÓA KÍN VỎ HÔNG!"
		_cinema_sub = "CẢ 5 XE VÀO HẦM NGẦM B1 · TRƯỢT ĐÓNG KÍN GIÁP HÔNG!"
		_cinema_slate = "SHOT R2 · HQ FLANK SEAL · 34°"
		_cinema_accent = Color(0.28, 0.92, 1.0)
		var rc2 := _smoothstep01(clampf((_state_t - 2.4) / 3.0, 0.0, 1.0))
		_aim_cinema_world(
			xf * Vector3(lerpf(+43.5, +46.0, rc2), lerpf(4.6, 6.2, rc2), lerpf(-28.0, -23.5, rc2)),
			xf * Vector3(+16.0, 8.2, -5.0),
			lerpf(35.0, 33.0, rc2)
		)


func _step_recalling_crawler(delta: float) -> void:
	## Deep Optimized Crawler 5-Bay Live Recall: Auto-Braked Crawler + Strict Door-Open Gate + Hull-Safe Perimeter Routing + Exact 2-Axle Reverse Ramp Climb + VTOL Pad Descent & Rotor Fold + Staged Seal!
	_state_t += delta
	var xf := _get_base_transform()
	var inv_xf := xf.affine_inverse()
	var byaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0
	var doors_ready := _crwl_bay_open_cached >= 0.94
	var all_parked := true

	for i in range(5):
		var v := _vehicles[i]
		if _veh_recall_phase[i] >= 3:
			var dk_loc := mecha.get_crawler_bay_local_dock(i) if mecha != null else Vector3.ZERO
			if i == 0 and mecha != null:
				dk_loc.y += mecha.get_crawler_bay01_lift_offset()
			v.global_position = xf * dk_loc if mecha != null else get_bay_park_world_pos(i)
			v.rotation = Vector3(0.0, byaw, 0.0)
			_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 0.12)
			continue
		# Unbreakable failsafe watchdog for Crawler recall (guarantees 0% hang from any altitude or position!)
		var recall_dist_c: float = _veh_start_pos[i].distance_to(get_bay_apron_world_pos(i)) if i < _veh_start_pos.size() else 0.0
		if _state_t > maxf(15.5, recall_dist_c / 28.0):
			_veh_recall_phase[i] = 3
			if i == 1:
				_set_patgyror_rotor_fold(1.0)
				_set_vtol_flare(false)
			continue
		all_parked = false
		var loc := inv_xf * v.global_position

		var prev_yc := v.rotation.y
		var grip_c: float = float(VEH_PHYS[i]["grip"])
		if _veh_recall_phase[i] == 0:
			# Phase 0: Hull-safe perimeter routing w/ real inertia velocity, 2nd-order suspension & VTOL aero bank!
			var apron_w := get_bay_apron_world_pos(i)
			var apron_loc := inv_xf * apron_w
			if i == 1:
				# #02 PatGyror climbs strictly ABOVE Crawler's 22m open RearDoor_R (`y = 34m`) & Dog Head before hovering dead-center over outer RearRamp_R helipad (`+29.5, 28.0, +19.5`)!
				var horiz_d := Vector2(apron_loc.x - loc.x, apron_loc.z - loc.z).length()
				var target_air := Vector3(apron_loc.x, 38.0 if (horiz_d > 14.0) else 28.0, apron_loc.z)
				var to_a := target_air - loc
				var da := to_a.length()
				if (horiz_d < 2.2 and absf(loc.y - 28.0) < 2.8) or _state_t > maxf(10.5, recall_dist_c / 28.0):
					_veh_recall_phase[i] = 1
				elif da > 0.05:
					var spd_a := lerpf(48.0, 96.0, clampf((da - 35.0) / 85.0, 0.0, 1.0))
					var w_dir := xf.basis * (to_a / da)
					_veh_vel[1] = _veh_vel[1].lerp(w_dir * spd_a, 1.0 - exp(-6.2 * delta))
					var step_a := _veh_vel[1] * delta
					if step_a.length() > da:
						v.global_position = xf * target_air
					else:
						v.global_position += step_a
					var ty2 := atan2(-w_dir.x, -w_dir.z) if Vector2(w_dir.x, w_dir.z).length() > 0.12 else byaw
					var dy2 := wrapf(ty2 - v.rotation.y, -PI, PI)
					v.rotation.y = lerp_angle(v.rotation.y, ty2, 1.0 - exp(-7.5 * delta))
					v.rotation.x = lerpf(v.rotation.x, deg_to_rad(-7.0), 1.0 - exp(-6.0 * delta))
					v.rotation.z = lerpf(v.rotation.z, clampf(-dy2 * 0.45, -deg_to_rad(16.0), deg_to_rad(16.0)), 1.0 - exp(-6.0 * delta))
					_set_patgyror_pod_tilt(clampf(Vector2(_veh_vel[1].x, _veh_vel[1].z).length() / 55.0, 0.0, 0.72))
				_set_patgyror_rotor_fold(0.0)
				_set_vtol_flare(true, v.global_position + Vector3(0.0, -0.5, 0.0), 0.72)
				_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 2.0)
			else:
				var wp_loc := _compute_hull_safe_waypoint_local(loc, apron_loc, LaunchMode.CRAWLER_5BAY, i)
				var wp_w := xf * wp_loc
				var to_w := Vector2(wp_w.x - v.global_position.x, wp_w.z - v.global_position.z)
				var dist := to_w.length()
				if (dist < 2.4 and wp_loc.distance_to(apron_loc) < 1.4) or _state_t > maxf(10.5, recall_dist_c / 28.0):
					_veh_recall_phase[i] = 1
				elif dist > 0.05:
					var tgt_s := lerpf(22.0, 58.0, clampf(dist / 26.0, 0.0, 1.0))
					var raw_c3 := Vector3(to_w.x / dist, 0.0, to_w.y / dist)
					var nav_c3 := raw_c3 if dist < 12.0 else _compute_veh_whisker_steer(i, v.global_position, raw_c3, 22.0)
					if nav_c3.dot(raw_c3) < 0.96:
						_last_recall_wall_avoids += 1
					_veh_vel[i] = _veh_vel[i].lerp(Vector3(nav_c3.x * tgt_s, 0.0, nav_c3.z * tgt_s), 1.0 - exp(-(grip_c * 0.92) * delta))
					var cur_s := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
					var mv_s := minf(dist, maxf(14.0, cur_s) * delta)
					var next_cxz := Vector3(v.global_position.x + nav_c3.x * mv_s, 0.0, v.global_position.z + nav_c3.z * mv_s)
					var cw_chk := _resolve_city_wall_box_only(i, next_cxz, v.rotation.y)
					if bool(cw_chk["hit"]):
						next_cxz = cw_chk["pos"] as Vector3
						_last_recall_wall_avoids += 1
					v.global_position.x = next_cxz.x
					v.global_position.z = next_cxz.z
					var ty := atan2(-nav_c3.x, -nav_c3.z)
					var dyaw := wrapf(ty - v.rotation.y, -PI, PI)
					v.rotation.y = lerp_angle(v.rotation.y, ty, 1.0 - exp(-9.5 * delta))
					var f_acc_c := clampf((cur_s - _veh_prev_fwd_spd[i]) / maxf(0.008, delta), -30.0, 30.0)
					_veh_prev_fwd_spd[i] = cur_s
					var l_acc_c := clampf(cur_s * (wrapf(v.rotation.y - prev_yc, -PI, PI) / maxf(0.008, delta)), -26.0, 26.0)
					_apply_vehicle_suspension_2nd_order(i, delta, f_acc_c, l_acc_c, 0.0, cur_s)
					_spin_vehicle_wheels_and_rotors(i, delta, clampf(dyaw * 1.8, -float(VEH_PHYS[i]["steer_max"]), float(VEH_PHYS[i]["steer_max"])), 1.0)

		elif _veh_recall_phase[i] == 1:
			# Phase 1: Brake onto springs & align nose cleanly forward (`byaw`, or exact 73.3-deg RearRamp_L diagonal nose-out for #03!) & hold for strict Door+Ramp Gate (>= 0.94)!
			var apron_loc := inv_xf * get_bay_apron_world_pos(i)
			var want_yaw1 := (byaw + deg_to_rad(73.3)) if i == 2 else byaw
			var prev_s1 := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
			_veh_vel[i] = _veh_vel[i].move_toward(Vector3.ZERO, 36.0 * delta)
			var cur_s1 := Vector2(_veh_vel[i].x, _veh_vel[i].z).length()
			var brk_1 := clampf((cur_s1 - prev_s1) / maxf(0.008, delta), -28.0, 8.0)
			_veh_prev_fwd_spd[i] = cur_s1
			loc = loc.lerp(apron_loc, 1.0 - exp(-8.5 * delta))
			v.global_position = xf * loc
			v.rotation.y = lerp_angle(v.rotation.y, want_yaw1, 1.0 - exp(-10.5 * delta))
			var yaw_err := absf(wrapf(want_yaw1 - v.rotation.y, -PI, PI))
			if i == 1:
				v.rotation.x = lerpf(v.rotation.x, deg_to_rad(2.5), 1.0 - exp(-7.5 * delta))
				v.rotation.z = lerpf(v.rotation.z, 0.0, 1.0 - exp(-8.5 * delta))
				_set_patgyror_pod_tilt(0.0)
				_set_vtol_flare(true, v.global_position + Vector3(0.0, -0.5, 0.0), 0.72)
				_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 2.0)
			else:
				_apply_vehicle_suspension_2nd_order(i, delta, brk_1, 0.0, 0.0, cur_s1)
				_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 0.4)
			if (doors_ready and yaw_err < deg_to_rad(8.0) and loc.distance_to(apron_loc) < 1.8) or (doors_ready and _state_t > maxf(11.5, recall_dist_c / 28.0)):
				_veh_recall_phase[i] = 2

		else:
			# Phase 2: Precision Multi-Axle Ramp Climb w/ Smooth Ease-Out Automotive Braking + VTOL Pad Touchdown & Rotor Fold!
			if i == 0:
				# #01 PatStriker reverses dead-straight UP Ramp '1' (`X=0.0, Z=-72.0 -> -27.02`) w/ smooth ease-out dock braking!
				var rem1 := absf(-27.02 - loc.z)
				var spd1 := lerpf(9.0, 26.0, clampf(rem1 / 14.0, 0.0, 1.0))
				var next_z := move_toward(loc.z, -27.02, spd1 * delta)
				var ax1 := _sample_two_axle_z(next_z, 5.2, true)
				v.global_position = xf * Vector3(0.0, ax1.x, next_z)
				v.rotation = Vector3(ax1.y, byaw, 0.0)
				_apply_ramp_wheel_grounding(0, inv_xf, 0)
				_spin_vehicle_wheels_and_rotors(0, delta, 0.0, 0.6)
				if _squad_police_rig != null:
					_squad_police_rig.set_vehicle_light_state(0, 1.0 if rem1 < 3.5 else 0.0, 1.0, 0.0, 0.35)
				if absf(next_z - (-27.02)) < 0.15:
					_veh_recall_phase[0] = 3
			elif i == 1:
				# #02 PatGyror: (step 0) Cushioned Vertical VTOL touchdown at X=+29.5m (clear of Bay #02 roof +20.6m & Turret R!) -> (step 1) Fold rotors 0->1 -> (step 2) Smooth ease-out slide into Bay #02!
				if _crwl_recall_gyror_step == 0:
					var rem_y := absf(loc.y - 5.18)
					var spd_y := lerpf(7.5, 21.0, clampf(rem_y / 10.0, 0.0, 1.0))
					var next_y := move_toward(loc.y, 5.18, spd_y * delta)
					v.global_position = xf * Vector3(+29.5, next_y, +19.50)
					v.rotation = Vector3(0.0, byaw, 0.0)
					_set_patgyror_rotor_fold(0.0)
					_set_vtol_flare(true, v.global_position + Vector3(0.0, -0.45, 0.0), clampf((next_y - 5.18) / 14.0 + 0.35, 0.35, 0.95))
					_spin_vehicle_wheels_and_rotors(1, delta, 0.0, 1.85)
					if rem_y < 6.0 and _pg_ge_dust_cd <= 0.0:
						_pg_ge_dust_cd = 0.09
						var da_r := fmod(_time * 6.0, TAU)
						_spawn_tire_smoke_puff(xf * Vector3(+29.5 + cos(da_r) * 2.4, 5.45, +19.50 + sin(da_r) * 2.4), xf.basis * Vector3(cos(da_r) * 5.2, 0.6, sin(da_r) * 5.2), true, 0.85)
					if absf(next_y - 5.18) < 0.12:
						_crwl_recall_gyror_step = 1
						if sfx != null:
							sfx.play_sfx("dm_land", -7.5, 0.02, 1.08)
				elif _crwl_recall_gyror_step == 1:
					var nf := minf(1.0, _patgyror_fold_01 + delta * 1.95)
					_set_patgyror_rotor_fold(nf)
					_set_vtol_flare(nf < 0.70, v.global_position + Vector3(0.0, -0.45, 0.0), maxf(0.0, 0.65 * (1.0 - nf)))
					v.global_position = xf * Vector3(+29.5, 5.18, +19.50)
					v.rotation = Vector3(0.0, byaw, 0.0)
					_spin_vehicle_wheels_and_rotors(1, delta, 0.0, 0.5 * (1.0 - nf))
					if nf >= 0.99:
						_set_vtol_flare(false)
						_crwl_recall_gyror_step = 2
				else:
					var rem_x := absf(loc.x - 12.4)
					var spd_x := lerpf(8.5, 22.0, clampf(rem_x / 8.0, 0.0, 1.0))
					var next_x := move_toward(loc.x, +12.4, spd_x * delta)
					var next_z2 := move_toward(loc.z, +22.18, spd_x * 0.45 * delta)
					v.global_position = xf * Vector3(next_x, 5.18, next_z2)
					v.rotation = Vector3(0.0, byaw, 0.0)
					_set_patgyror_rotor_fold(1.0)
					_set_vtol_flare(false)
					_spin_vehicle_wheels_and_rotors(1, delta, 0.0, 0.1)
					if absf(next_x - 12.4) < 0.15:
						_veh_recall_phase[1] = 3
			elif i == 2:
				# #03 PatRailer reverses smoothly NOSE-OUT back up RearRamp_L staying 100% on steel deck (Z in [+13.0..+22.18]) into Open Rear Bay #03 w/ ease-out braking!
				var dst3 := Vector3(-12.4, 5.18, +22.18)
				var to3_2d := Vector2(dst3.x - loc.x, dst3.z - loc.z)
				var d3_len := to3_2d.length()
				if d3_len < 0.25:
					_veh_recall_phase[2] = 3
				else:
					var spd3 := lerpf(8.5, 21.5, clampf(d3_len / 12.0, 0.0, 1.0))
					var mv3 := minf(d3_len, spd3 * delta)
					var dir3_2d := to3_2d / d3_len
					var nx3 := loc.x + dir3_2d.x * mv3
					var nz3 := loc.z + dir3_2d.y * mv3
					var nose_x := -dir3_2d.x
					var yf3 := _rear_ramp_l_surface_y(nx3 + nose_x * 4.8)
					var yr3 := _rear_ramp_l_surface_y(nx3 - nose_x * 4.8)
					v.global_position = xf * Vector3(nx3, 0.5 * (yf3 + yr3), nz3)
					var rev_pitch := atan2(yf3 - yr3, 9.6)
					var in_bay_u := clampf((nx3 - (-19.0)) / 6.6, 0.0, 1.0)
					var want_rel3 := lerp_angle(deg_to_rad(73.3), 0.0, in_bay_u)
					if nx3 > -18.5:
						var max_sin_r := clampf((-6.15 - nx3) / 7.70, 0.0, 1.0)
						want_rel3 = clampf(want_rel3, -asin(max_sin_r), asin(max_sin_r))
					var want_y3 := byaw + want_rel3
					v.rotation = Vector3(rev_pitch, lerp_angle(v.rotation.y, want_y3, minf(1.0, delta * 9.0)), 0.0)
					_apply_ramp_wheel_grounding(2, inv_xf, 2)
					_spin_vehicle_wheels_and_rotors(2, delta, 0.0, 0.5)
					if _squad_police_rig != null:
						_squad_police_rig.set_vehicle_light_state(2, 1.0 if d3_len < 3.5 else 0.0, 1.0, 0.0, 0.35)
			else:
				# #04 PatArmor & #05 PatSignaler reverse dead-straight UP FrontRamp_R/L (`X=+-11.5, Z=-52.0 -> -26.62`) w/ ease-out braking + white reverse lamps!
				var sx := 1.0 if i == 3 else -1.0
				var rem_f := absf(-26.62 - loc.z)
				var spd_f := lerpf(8.0, 20.5, clampf(rem_f / 10.0, 0.0, 1.0))
				var next_zf := move_toward(loc.z, -26.62, spd_f * delta)
				var axf := _sample_two_axle_z(next_zf, 4.4, false)
				v.global_position = xf * Vector3(sx * 11.5, axf.x, next_zf)
				v.rotation = Vector3(axf.y, byaw, 0.0)
				_apply_ramp_wheel_grounding(i, inv_xf, 1)
				_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 0.5)
				if _squad_police_rig != null:
					_squad_police_rig.set_vehicle_light_state(i, 1.0 if rem_f < 3.5 else 0.0, 1.0, 0.0, 0.35)
				if absf(next_zf - (-26.62)) < 0.15:
					_veh_recall_phase[i] = 3

	if not all_parked:
		var next_op := minf(1.0, _crwl_bay_open_cached + delta * 1.15)
		_apply_integrated_bay_doors(next_op, LaunchMode.CRAWLER_5BAY)
	else:
		if _cue_cinema_once("cr_rec_seal_start", true):
			if sfx != null:
				sfx.play_mecha_sfx("mecha_hydraulic", -2.6, 0.0, 0.88)
		# STRICT SEQUENTIAL SEAL: retract steel ramps to 0.000 FIRST (`next_r: 1.00 -> 0.52`), THEN close clamshell doors & Nose Canopy (`0.50 -> 0.00`) flush to 0.0000!
		var next_r := maxf(0.0, _crwl_bay_open_cached - delta * 0.96)
		_crwl_bay_open_cached = next_r
		var rmp_c := _heavy_mech_ease(clampf((next_r - 0.52) / 0.48, 0.0, 1.0))
		var dor_c := _heavy_mech_ease(clampf(next_r / 0.50, 0.0, 1.0)) if rmp_c <= 0.005 else 1.0
		for i in range(5):
			_door_open_01[i] = dor_c
		if mecha != null and is_instance_valid(mecha):
			mecha.set_crawler_bays_open(dor_c, dor_c, dor_c, rmp_c, dor_c)
		if next_r <= 0.001:
			_trigger_cinema_trauma(12.5, 6.8, 0.48)
			if sfx != null:
				sfx.play_mecha_sfx("mecha_step", -2.4, 0.0, 0.78)
				sfx.play_transform_sfx("transform_lock_clank", -1.0, 0.86)
			_snap_docked_in_hangar(false)
			voice_line_triggered.emit(
				"DEKABASE CRAWLER · 5 KHOANG ĐÃ ĐÓNG KÍN AN TOÀN!",
				"Cả 5 xe DekaMachine đã leo dốc & hạ cánh gọn vào đúng 5 khoang Crawler (PatGyror gập gọn cánh quạt) và khóa kín toàn bộ nắp vỏ giáp!",
				4.2
			)
			return

	# Dynamic 2-Cut Theatrical Crawler Recall Camera (replaces frozen tripod!)
	var cr_parked := 0
	for pi in range(5):
		if _veh_recall_phase[pi] >= 3: cr_parked += 1
	_cinema_prog_01 = clampf((float(cr_parked) + (1.0 - _crwl_bay_open_cached if all_parked else 0.0)) / 6.0, 0.0, 1.0)
	if not all_parked and (cr_parked < 4 or _veh_recall_phase[1] < 3):
		_cinema_title = "DEKABASE CRAWLER · THU HỒI 5 KHOANG!"
		_cinema_sub = "5 XE TỰ DẪN ĐƯỜNG LEO CẦU THÉP & HẠ CÁNH VTOL!"
		_cinema_slate = "SHOT R1 · CRAWLER 5-BAY DOCKING · 50°"
		_cinema_accent = Color(0.28, 0.92, 1.0)
		var crc1 := _smoothstep01(clampf(_state_t / 3.4, 0.0, 1.0))
		# Elevated starboard-front (+X) wide crane: puts #02 PatGyror descending onto X=+29.5m RearRamp_R helipad, #01 on Ramp '1', & #04/#05 on Front Ramps 100% unobstructed (0 Dog-Head eclipse!)
		_aim_cinema_world(
			xf * Vector3(lerpf(+84.0, +72.0, crc1), lerpf(40.0, 42.0, crc1), lerpf(-72.0, -86.0, crc1)),
			xf * Vector3(+6.0, 12.5, -2.0),
			lerpf(52.0, 50.0, crc1)
		)
	else:
		_cinema_title = "DEKABASE CRAWLER · KHÓA KÍN VỎ SÒ!"
		_cinema_sub = "THU CẦU THÉP SỐ 1 · ĐÓNG KÍN 4 CÁNH & NẮP MŨI!"
		_cinema_slate = "SHOT R2 · CLAMSHELL SEAL · 34°"
		_cinema_accent = Color(1.0, 0.84, 0.24)
		var crc2 := _smoothstep01(clampf((_state_t - 2.6) / 5.2, 0.0, 1.0))
		_aim_cinema_world(
			xf * Vector3(lerpf(-36.0, +28.0, crc2), lerpf(16.5, 14.5, crc2), lerpf(-106.0, -114.0, crc2)),
			xf * Vector3(0.0, 17.5, -14.0),
			lerpf(40.0, 38.0, crc2)
		)


func _step_recalling_robo_aux(delta: float) -> void:
	## Hull-Safe & Jolt-Wall-Safe Recall returning all 5 vehicles cleanly around 88.5m DekaBase Robo's legs (0 leg/wall ghosting!)
	_state_t += delta
	var xf := _get_base_transform()
	var inv_xf := xf.affine_inverse()
	var byaw := mecha.rotation.y if (mecha != null and is_instance_valid(mecha)) else 0.0
	var all_parked := true
	for i in range(5):
		if _veh_recall_phase[i] < 2:
			all_parked = false
			var v := _vehicles[i]
			var dst_w := get_bay_apron_world_pos(i) if _veh_recall_phase[i] == 0 else get_bay_park_world_pos(i)
			var wp := dst_w
			if _veh_recall_phase[i] == 0 and i != 1:
				var loc_r := inv_xf * v.global_position
				var dst_loc_r := inv_xf * dst_w
				wp = xf * _compute_hull_safe_waypoint_local(loc_r, dst_loc_r, LaunchMode.ROBO_AUX_FLANK, i)
			var to_w := wp - v.global_position
			var dist := to_w.length()
			if dist < 2.2 and wp.distance_to(dst_w) < 2.5:
				if _veh_recall_phase[i] == 0:
					_veh_recall_phase[i] = 1
				else:
					v.global_position = get_bay_park_world_pos(i)
					v.rotation = Vector3(0.0, byaw, 0.0)
					_veh_recall_phase[i] = 2
			elif dist > 0.05:
				var spd := 52.0 if _veh_recall_phase[i] == 0 else 34.0
				var d3 := to_w / dist
				var cand := v.global_position + d3 * minf(dist, spd * delta)
				if i != 1:
					var rc_chk := _resolve_city_wall_box_only(i, Vector3(cand.x, 0.0, cand.z), v.rotation.y)
					if bool(rc_chk["hit"]):
						cand.x = (rc_chk["pos"] as Vector3).x
						cand.z = (rc_chk["pos"] as Vector3).z
					cand.y = 0.0
				v.global_position = cand
				v.rotation.y = lerp_angle(v.rotation.y, atan2(-d3.x, -d3.z), minf(1.0, delta * 8.0))
				_spin_vehicle_wheels_and_rotors(i, delta, 0.0, 1.1)
	var max_recall_dist := 0.0
	for di in range(mini(5, _veh_start_pos.size())):
		max_recall_dist = maxf(max_recall_dist, _veh_start_pos[di].distance_to(get_bay_park_world_pos(di)))
	if all_parked or _state_t > maxf(6.0, max_recall_dist / 28.0):
		if sfx != null:
			sfx.play_mecha_sfx("mecha_step", -3.0, 0.0, 0.78)
		_snap_docked_in_hangar(false)
		voice_line_triggered.emit(
			"DEKABASE ROBO 88.5M · ĐÃ THU HỒI 5 XE!",
			"Cả 5 xe DekaMachine đã thu gọn an toàn vào khoang chứa bên trong thân DekaBase Robo 88.5m!",
			4.0
		)


# ==============================================================================
# PLAYABLE #02 PAT GYROR SILKY 6-DOF VTOL FREE-FLIGHT & 7-MOVE AERIAL COMBAT KIT
# ==============================================================================
func _scan_patgyror_target() -> void:
	var tree := get_tree()
	if tree == null or _vehicles.size() <= 1:
		_pg_lock_target = null
		_pg_lock_is_giant = false
		return
	var v2 := _vehicles[1]
	var ref_p := v2.global_position
	var fwd := -v2.global_transform.basis.z
	var best: Node3D = null
	var best_score := 1e18
	var best_giant := false
	for grp in ["training_dummies", "alienizer_enemies"]:
		for n in tree.get_nodes_in_group(grp):
			if not is_instance_valid(n) or not (n is Node3D):
				continue
			if n.get("is_ko") == true or n.get("entity_enabled") == false:
				continue
			var nd := n as Node3D
			var to_n := nd.global_position - ref_p
			var d := to_n.length()
			if d > 480.0:
				continue
			var is_big: bool = (n is TrainingDummy and (n as TrainingDummy).preset == TrainingDummy.Preset.GIANT_MECHANOID)
			var align := maxf(0.25, 1.0 - maxf(0.0, fwd.dot(to_n.normalized())) * 0.45)
			var score := d * align * (0.24 if is_big else 1.0)
			if score < best_score:
				best_score = score
				best = nd
				best_giant = is_big
	_pg_lock_target = best
	_pg_lock_is_giant = best_giant


func _pg_damage_mult(tgt: Node3D) -> float:
	if _pg_mark_t > 0.0 and (tgt == _pg_mark_target or _pg_mark_target == null):
		return 1.35
	return 1.0


func _pg_aim_world_point(v2: Node3D) -> Vector3:
	if is_instance_valid(_pg_lock_target) and _pg_lock_target.get("is_ko") != true and _pg_lock_target.get("entity_enabled") != false:
		return _pg_lock_target.global_position + Vector3(0.0, 38.0 if _pg_lock_is_giant else 1.4, 0.0)
	var fwd := -v2.global_transform.basis.z
	return v2.global_position + fwd * 120.0 + Vector3(0.0, -4.0, 0.0)


func trigger_patgyror_vulcan() -> void:
	## [LMB] GYRO VULCAN: Rapid alternating twin sapphire nose plasma cannons (`0.13s` rate, auto-lead!)
	if not is_piloted_patgyror or _vehicles.size() <= 1 or _pg_vulcan_cd > 0.0:
		return
	var v2 := _vehicles[1]
	_pg_vulcan_cd = 0.13
	_pg_vulcan_side = 1 - _pg_vulcan_side
	var sx := -1.24 if _pg_vulcan_side == 0 else +1.24
	var origin := v2.global_transform * Vector3(sx, 1.88, -5.92)
	var aim_p := _pg_aim_world_point(v2)
	var dir := (aim_p - origin).normalized()
	if dir.length_squared() < 0.01:
		dir = -v2.global_transform.basis.z
	for b in _pg_vulcan_pool:
		if not bool(b["active"]):
			var mi: MeshInstance3D = b["node"]
			mi.global_position = origin
			mi.look_at(origin + dir, Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT)
			mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			mi.visible = true
			b["active"] = true
			b["dir"] = dir
			b["speed"] = 225.0
			b["life"] = 1.9
			b["dmg"] = 74.0 * _pg_damage_mult(_pg_lock_target)
			b["label"] = "GYRO VULCAN #02!"
			b["target"] = _pg_lock_target
			b["is_giant"] = _pg_lock_is_giant
			break
	_pg_clip_label = "Khai Hỏa Song Pháo Gyro Vulcan!"
	if sfx != null:
		sfx.play_sfx("laser_shot", -5.2, 0.07, 1.24 if _pg_vulcan_side == 0 else 1.16)


func set_patgyror_shield_held(held: bool) -> void:
	## [RMB] Hold S.P.D. VTOL Aegis Energy Shield + Perfect Aerial Counter-Deflect (`<= 0.42s`)!
	if not is_piloted_patgyror:
		_pg_shield_held = false
		return
	if held and not _pg_shield_held:
		_pg_shield_press_t = _time
		if sfx != null:
			sfx.play_mecha_sfx("mecha_shield", -3.8, 0.0, 1.22)
		# Check instant Perfect Aerial Counter if Giant Boss is telegraphing/attacking right now!
		if is_instance_valid(_pg_lock_target) and _pg_lock_is_giant and _pg_shield_counter_cd <= 0.0:
			var b_st = _pg_lock_target.get("boss_state")
			if b_st != null and int(b_st) >= 2 and int(b_st) <= 5:
				_trigger_patgyror_perfect_deflect()
	_pg_shield_held = held


func _trigger_patgyror_perfect_deflect() -> void:
	if _vehicles.size() <= 1 or _pg_shield_counter_cd > 0.0:
		return
	_pg_shield_counter_cd = 1.4
	_pg_iframe_t = maxf(_pg_iframe_t, 0.85)
	pg_gauge = minf(100.0, pg_gauge + 25.0)
	var v2 := _vehicles[1]
	_spawn_ai_impact_ring(v2.global_position, 14.0)
	if is_instance_valid(_pg_lock_target) and _pg_lock_target.get("is_ko") != true:
		var aim_p := _pg_aim_world_point(v2)
		var dir := (aim_p - v2.global_position).normalized()
		if _pg_lock_target.has_method("apply_hit"):
			_pg_lock_target.apply_hit(380.0 * _pg_damage_mult(_pg_lock_target), aim_p, dir, "PHẢN ĐÒN KHÔNG TRUNG #02!")
		_spawn_ai_impact_ring(aim_p, 18.0)
	if sfx != null:
		sfx.play_sfx("deflect", -1.2, 0.0, 1.08)
		sfx.play_mecha_sfx("mecha_knee_laser", -2.2, 0.0, 1.18)
	_pg_clip_label = "PHẢN ĐÒN KHÔNG TRUNG! (+25% GAUGE)"
	voice_line_triggered.emit("DEKABLUE #02 · PAT GYROR", "PHẢN ĐÒN KHÔNG TRUNG HOÀN HẢO!! (0 SÁT THƯƠNG · +25% GYRO GAUGE · PHẢN XẠ CHÙM PLASMA!)", 3.2)


func trigger_patgyror_missiles(count: int = 6, from_storm: bool = false) -> void:
	## [Q] 6-Salvo Curving Homing Pat-Missiles from under-intake pods!
	if not is_piloted_patgyror or _vehicles.size() <= 1:
		return
	if not from_storm and _pg_q_cd > 0.0:
		return
	if not from_storm:
		_pg_q_cd = 4.6
	var v2 := _vehicles[1]
	_scan_patgyror_target()
	var spawned := 0
	for m in _pg_missile_pool:
		if spawned >= count:
			break
		if not bool(m["active"]):
			var sx := -2.48 if (spawned % 2 == 0) else +2.48
			var origin := v2.global_transform * Vector3(sx, 2.02, -1.05)
			var spread_ang := deg_to_rad(lerpf(-42.0, 42.0, float(spawned) / maxf(1.0, float(count - 1))))
			var lift_ang := deg_to_rad(14.0 + float(spawned % 3) * 8.0)
			var init_dir := (-v2.global_transform.basis.z).rotated(Vector3.UP, spread_ang)
			init_dir = (init_dir + Vector3(0.0, sin(lift_ang), 0.0)).normalized()
			var mn: Node3D = m["node"]
			mn.global_position = origin
			mn.look_at(origin + init_dir, Vector3.UP)
			mn.visible = true
			m["active"] = true
			m["vel"] = init_dir * 78.0
			m["speed"] = 128.0 if from_storm else 116.0
			m["turn"] = 6.2
			m["life"] = 3.2
			m["delay"] = float(spawned) * 0.055
			m["dmg"] = (110.0 if from_storm else 125.0) * _pg_damage_mult(_pg_lock_target)
			m["label"] = "GYRO STORM MISSILE!" if from_storm else "PAT-MISSILE #02!"
			m["target"] = _pg_lock_target
			m["is_giant"] = _pg_lock_is_giant
			spawned += 1
	if not from_storm:
		_pg_clip_label = "Phóng Loạt 6 Tên Lửa Pat-Missile!"
		if sfx != null:
			sfx.play_mecha_sfx("mecha_missile", -1.8, 0.0, 1.15)


func trigger_patgyror_wapper() -> void:
	## [F] Canonical Tokusou Sentai Dekaranger Signature: GYRO WAPPER (Giant S.P.D. Energy Handcuffs Binding Beam!)
	if not is_piloted_patgyror or _vehicles.size() <= 1 or _pg_f_cd > 0.0:
		return
	_pg_f_cd = 7.5
	_wapper_source_veh_idx = 1
	_scan_patgyror_target()
	var v2 := _vehicles[1]
	_pg_wapper_t = 4.6
	_pg_wapper_target = _pg_lock_target
	_pg_wapper_is_giant = _pg_lock_is_giant
	pg_gauge = minf(100.0, pg_gauge + 20.0)
	var aim_p := _pg_aim_world_point(v2)
	if is_instance_valid(_pg_wapper_target) and _pg_wapper_target.get("is_ko") != true:
		var dir := (aim_p - v2.global_position).normalized()
		if _pg_wapper_target.has_method("apply_hit"):
			_pg_wapper_target.apply_hit(350.0 * _pg_damage_mult(_pg_wapper_target), aim_p, dir, "GYRO WAPPER · CÒNG ÁNH SÁNG S.P.D.!")
		_spawn_ai_impact_ring(aim_p, 20.0 if _pg_wapper_is_giant else 6.0)
	if sfx != null:
		sfx.play_mecha_sfx("mecha_knee_laser", -1.5, 0.0, 1.12)
		sfx.play_mecha_sfx("transform_lock_clank", -1.0, 0.0, 1.05)
	_pg_clip_label = "GYRO WAPPER! Khóa Còng Ánh Sáng S.P.D.!"
	voice_line_triggered.emit("DEKABLUE #02 · GYRO WAPPER!!", "BẮN CÒNG ÁNH SÁNG GYRO WAPPER!! KHÓA CHẶT MỤC TIÊU & PHÁ ĐÒN QUÁI VẬT! (+20% GYRO GAUGE)", 3.8)


func trigger_patgyror_barrel_roll() -> void:
	## [Alt] 360° Acrobatic Aileron Barrel Roll Evade (`0.58s` full i-frames + lateral evade impulse + cyan wingtip trails!)
	if not is_piloted_patgyror or _vehicles.size() <= 1 or _pg_alt_cd > 0.0:
		return
	_pg_alt_cd = 2.2
	_pg_roll_anim_t = 0.58
	_pg_iframe_t = 0.62
	var dir_in := 1.0
	if SpdHud.is_key_down(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir_in = -1.0
	elif SpdHud.is_key_down(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir_in = 1.0
	else:
		dir_in = -_pg_roll_dir
	_pg_roll_dir = dir_in
	var v2 := _vehicles[1]
	var right_v := v2.global_transform.basis.x
	pg_vel += right_v * (dir_in * 44.0) + (-v2.global_transform.basis.z) * 18.0
	_pg_clip_label = "BARREL ROLL 360° Né Đòn!"
	if sfx != null:
		sfx.play_sfx("phantom_dash", -2.2, 0.0, 1.14)
		sfx.play_mecha_sfx("mecha_turbine_shift", -3.0, 0.0, 1.32)


func trigger_patgyror_searchlight_mark() -> void:
	## [T] 120m Sapphire Searchlight Flash & Tactical Radar Mark (`+35%` Bonus Aerial Damage for 8.0s!)
	if not is_piloted_patgyror or _vehicles.size() <= 1 or _pg_t_cd > 0.0:
		return
	_pg_t_cd = 8.0
	_searchlight_source_veh_idx = 1
	_pg_flash_beam_t = 1.85
	_pg_mark_t = 8.0
	_scan_patgyror_target()
	_pg_mark_target = _pg_lock_target
	var v2 := _vehicles[1]
	var tree := get_tree()
	if tree != null:
		var fwd := -v2.global_transform.basis.z
		for grp in ["training_dummies", "alienizer_enemies"]:
			for n in tree.get_nodes_in_group(grp):
				if not is_instance_valid(n) or not (n is Node3D) or n.get("is_ko") == true or n.get("entity_enabled") == false:
					continue
				var nd := n as Node3D
				var to_n := nd.global_position - v2.global_position
				if to_n.length() < 165.0 and fwd.dot(to_n.normalized()) > 0.35:
					if nd.has_method("apply_hit"):
						nd.apply_hit(65.0, nd.global_position + Vector3(0.0, 14.0 if nd == _pg_lock_target and _pg_lock_is_giant else 1.4, 0.0), fwd, "ĐÈN PHA KHÔNG KÍCH #02!")
	_spawn_ai_impact_ring(v2.global_transform * Vector3(0.0, 0.98, -6.5), 14.0)
	if sfx != null:
		sfx.play_sfx("hq_radar_ping", -1.5, 0.0, 1.16)
		sfx.play_mecha_sfx("tf_robo_visor_eye_glint", -2.0, 0.0, 1.10)
	_pg_clip_label = "ĐÈN PHA QUÉT ĐIỂM YẾU (+35% DMG · 8s)!"
	voice_line_triggered.emit("DEKABLUE #02 · RADAR LOCK", "ĐÈN PHA KHÔNG KÍCH & ĐÁNH DẤU ĐIỂM YẾU!! TẤT CẢ ĐÒN KHÔNG CHIẾN +35% SÁT THƯƠNG TRONG 8 GIÂY!", 3.6)


func trigger_patgyror_gyro_storm() -> void:
	## [R] TUYỆT CHIÊU: GYRO STORM BARRAGE! (>=40% Gyro Gauge: 3x Rotor Vortex + Twin Continuous Plasma Beams + 12 Homing Missiles!)
	if not is_piloted_patgyror or _vehicles.size() <= 1:
		return
	if pg_gauge < 40.0 or _pg_storm_t > 0.0:
		if sfx != null:
			sfx.play_sfx("hq_console_beep", -4.0, 0.0, 0.78)
		voice_line_triggered.emit("PAT GYROR #02 · GYRO GAUGE", "Cần tối thiểu 40% Gyro Gauge để khai hỏa GYRO STORM BARRAGE! (Hiện tại: %d%%)" % int(pg_gauge), 2.8)
		return
	pg_gauge = maxf(0.0, pg_gauge - 40.0)
	_pg_storm_t = 2.35
	_pg_storm_missile_t = 0.0
	_pg_iframe_t = maxf(_pg_iframe_t, 1.4)
	_scan_patgyror_target()
	trigger_patgyror_missiles(6, true)
	var v2 := _vehicles[1]
	_spawn_ai_impact_ring(v2.global_position, 18.0)
	if sfx != null:
		sfx.play_mecha_sfx("volcanic_buster_fire", -1.2, 0.0, 1.14)
		sfx.play_voice("vo_command", 0.0, true)
	_pg_clip_label = "TUYỆT CHIÊU: GYRO STORM BARRAGE!!"
	voice_line_triggered.emit("DEKABLUE #02 · GYRO STORM BARRAGE!!", "TOÀN LỰC TUA-BIN VTOL 300%!! KHAI HỎA SONG CHÙM PLASMA + 12 TÊN LỬA DẪN ĐƯỜNG TỔNG LỰC!!", 4.4)


func take_patgyror_damage(amount: float, src_pos: Vector3) -> void:
	if not is_piloted_patgyror or _pg_iframe_t > 0.0:
		return
	# Timing [RMB] Aegis Shield within <= 0.42s = PERFECT AERIAL COUNTER!
	if _pg_shield_held and (_time - _pg_shield_press_t) <= 0.42:
		_trigger_patgyror_perfect_deflect()
		return
	var mult := 0.35 if _pg_shield_held else 1.0
	pg_hp = maxf(250.0, pg_hp - amount * mult)
	_pg_out_of_combat_t = 0.0
	if _vehicles.size() > 1:
		var push := (_vehicles[1].global_position - src_pos).normalized()
		pg_vel += push * (12.0 if _pg_shield_held else 24.0)
	if sfx != null:
		sfx.play_mecha_sfx("mecha_shield" if _pg_shield_held else "mecha_armor_hit", -2.5, 0.0, 1.12)


func _clear_patgyror_combat_fx() -> void:
	for b in _pg_vulcan_pool:
		b["active"] = false
		if is_instance_valid(b["node"]):
			(b["node"] as Node3D).visible = false
	for m in _pg_missile_pool:
		m["active"] = false
		if is_instance_valid(m["node"]):
			(m["node"] as Node3D).visible = false
	for nd in [_pg_shield_dome, _pg_wapper_root, _pg_wapper_beam, _pg_storm_beam_l, _pg_storm_beam_r, _pg_searchlight_beam, _pg_wing_trail_l, _pg_wing_trail_r]:
		if nd != null and is_instance_valid(nd):
			nd.visible = false
	_pg_wapper_t = 0.0
	_pg_storm_t = 0.0
	_pg_flash_beam_t = 0.0


func _aim_beam_cylinder(beam: MeshInstance3D, p0: Vector3, p1: Vector3, radius_scale: float = 1.0) -> void:
	var diff := p1 - p0
	var dist := diff.length()
	if dist < 0.25:
		beam.visible = false
		return
	beam.visible = true
	beam.global_position = (p0 + p1) * 0.5
	var dir := diff / dist
	beam.look_at(beam.global_position + dir, Vector3.UP if absf(dir.y) < 0.96 else Vector3.RIGHT)
	beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	beam.scale = Vector3(radius_scale, dist, radius_scale)


func _step_patgyror_combat_vfx(delta: float) -> void:
	_pg_vulcan_cd = maxf(0.0, _pg_vulcan_cd - delta)
	_pg_q_cd = maxf(0.0, _pg_q_cd - delta)
	_pg_f_cd = maxf(0.0, _pg_f_cd - delta)
	_pg_alt_cd = maxf(0.0, _pg_alt_cd - delta)
	_pg_t_cd = maxf(0.0, _pg_t_cd - delta)
	_pg_shield_counter_cd = maxf(0.0, _pg_shield_counter_cd - delta)
	_pg_iframe_t = maxf(0.0, _pg_iframe_t - delta)
	_pg_mark_t = maxf(0.0, _pg_mark_t - delta)
	if _pg_mark_t <= 0.0:
		_pg_mark_target = null

	# 1. Step Gyro Vulcan Plasma Bolts
	for b in _pg_vulcan_pool:
		if not bool(b["active"]):
			continue
		var mi: MeshInstance3D = b["node"]
		b["life"] = float(b["life"]) - delta
		var dir: Vector3 = b["dir"]
		mi.global_position += dir * float(b["speed"]) * delta
		var hit := false
		var tgt: Node3D = b["target"]
		if is_instance_valid(tgt) and bool(tgt.get("is_ko") != true) and bool(tgt.get("entity_enabled") != false):
			var is_big: bool = bool(b["is_giant"])
			var ctr := tgt.global_position + Vector3(0.0, 38.0 if is_big else 1.4, 0.0)
			if mi.global_position.distance_to(ctr) < (26.0 if is_big else 4.2):
				if tgt.has_method("apply_hit"):
					tgt.apply_hit(float(b["dmg"]), mi.global_position, dir, str(b["label"]))
				elif tgt.has_method("take_damage"):
					tgt.take_damage(float(b["dmg"]), dir, str(b["label"]))
				pg_gauge = minf(100.0, pg_gauge + 4.5)
				_spawn_ai_impact_ring(mi.global_position, 10.0 if is_big else 3.5)
				hit = true
		if hit or float(b["life"]) <= 0.0 or mi.global_position.y < -1.0:
			b["active"] = false
			mi.visible = false

	# 2. Step Curving Homing Pat-Missiles!
	for m in _pg_missile_pool:
		if not bool(m["active"]):
			continue
		var mn: Node3D = m["node"]
		if float(m["delay"]) > 0.0:
			m["delay"] = float(m["delay"]) - delta
			if _vehicles.size() > 1:
				mn.global_position = _vehicles[1].global_transform * Vector3(0.0, 2.0, -1.2)
			continue
		m["life"] = float(m["life"]) - delta
		var vel: Vector3 = m["vel"]
		var spd: float = float(m["speed"])
		var tgt: Node3D = m["target"]
		var hit := false
		if is_instance_valid(tgt) and bool(tgt.get("is_ko") != true) and bool(tgt.get("entity_enabled") != false):
			var is_big: bool = bool(m["is_giant"])
			var ctr := tgt.global_position + Vector3(0.0, 38.0 if is_big else 1.4, 0.0)
			var to_t := ctr - mn.global_position
			var dist := to_t.length()
			if dist < (25.0 if is_big else 4.2):
				var ndir := to_t / maxf(0.1, dist)
				if tgt.has_method("apply_hit"):
					tgt.apply_hit(float(m["dmg"]), mn.global_position, ndir, str(m["label"]))
				elif tgt.has_method("take_damage"):
					tgt.take_damage(float(m["dmg"]), ndir, str(m["label"]))
				pg_gauge = minf(100.0, pg_gauge + 5.5)
				_spawn_ai_impact_ring(mn.global_position, 14.0 if is_big else 5.2)
				if sfx != null:
					sfx.play_sfx("explosion", -6.5, 0.10, 1.12)
				hit = true
			elif dist > 0.5:
				var want_v := (to_t / dist) * spd
				vel = vel.lerp(want_v, minf(1.0, delta * float(m["turn"]))).normalized() * spd
		m["vel"] = vel
		mn.global_position += vel * delta
		if vel.length_squared() > 0.1:
			mn.look_at(mn.global_position + vel.normalized(), Vector3.UP if absf(vel.normalized().y) < 0.96 else Vector3.RIGHT)
		if hit or float(m["life"]) <= 0.0 or mn.global_position.y < 0.0:
			m["active"] = false
			mn.visible = false

	# 3. Step Canonical GYRO WAPPER (#02) / STOP ARREST BEAM (#05) Giant Energy Handcuff Rings + Beam!
	if _pg_wapper_t > 0.0:
		_pg_wapper_t = maxf(0.0, _pg_wapper_t - delta)
		var ws_i := clampi(_wapper_source_veh_idx, 0, _vehicles.size() - 1)
		if _pg_wapper_root != null and not _vehicles.is_empty():
			var vs := _vehicles[ws_i]
			var tgt_p := _pg_aim_world_point(vs) if ws_i == 1 else (vs.global_position + (-vs.global_transform.basis.z) * 110.0 + Vector3(0.0, 6.0, 0.0))
			var rad := 22.0 if _pg_wapper_is_giant else 2.8
			if is_instance_valid(_pg_wapper_target) and _pg_wapper_target.get("is_ko") != true:
				tgt_p = _pg_wapper_target.global_position + Vector3(0.0, 38.0 if _pg_wapper_is_giant else 1.4, 0.0)
				# Slow down bound target smoothly!
				if _pg_wapper_target is CharacterBody3D:
					(_pg_wapper_target as CharacterBody3D).velocity *= maxf(0.0, 1.0 - delta * 6.0)
			_pg_wapper_root.visible = (_pg_wapper_t > 0.02)
			_pg_wapper_root.global_position = tgt_p
			_pg_wapper_ring_a.scale = Vector3.ONE * rad
			_pg_wapper_ring_b.scale = Vector3.ONE * (rad * 0.92)
			_pg_wapper_ring_a.rotation = Vector3(deg_to_rad(24.0), _time * 4.2, deg_to_rad(14.0))
			_pg_wapper_ring_b.rotation = Vector3(deg_to_rad(-24.0), -_time * 4.8, deg_to_rad(-18.0))
			if _pg_wapper_beam != null:
				if _pg_wapper_t > 2.6:
					var beam_orig := vs.global_transform * (Vector3(0.0, 1.32, -0.75) if ws_i == 1 else Vector3(0.0, 2.45, -5.2))
					_aim_beam_cylinder(_pg_wapper_beam, beam_orig, tgt_p, 1.15)
				else:
					_pg_wapper_beam.visible = false
	else:
		if _pg_wapper_root != null: _pg_wapper_root.visible = false
		if _pg_wapper_beam != null: _pg_wapper_beam.visible = false

	# 4. Step GYRO STORM BARRAGE Twin Continuous Plasma Beams + Second 6-Missile Wave ([R])!
	if _pg_storm_t > 0.0 and _vehicles.size() > 1:
		_pg_storm_t = maxf(0.0, _pg_storm_t - delta)
		_pg_storm_missile_t += delta
		var v2 := _vehicles[1]
		var aim_p := _pg_aim_world_point(v2)
		var p_l := v2.global_transform * Vector3(-2.48, 2.02, -1.15)
		var p_r := v2.global_transform * Vector3(+2.48, 2.02, -1.15)
		var pulse := 1.0 + 0.25 * sin(_time * 28.0)
		if _pg_storm_beam_l != null: _aim_beam_cylinder(_pg_storm_beam_l, p_l, aim_p, pulse)
		if _pg_storm_beam_r != null: _aim_beam_cylinder(_pg_storm_beam_r, p_r, aim_p, pulse)
		# Continuous beam tick damage + second 6-missile salvo at t=0.85s!
		if _pg_storm_missile_t >= 0.35:
			_pg_storm_missile_t = 0.0
			if is_instance_valid(_pg_lock_target) and _pg_lock_target.get("is_ko") != true:
				var dir := (aim_p - v2.global_position).normalized()
				if _pg_lock_target.has_method("apply_hit"):
					_pg_lock_target.apply_hit(145.0 * _pg_damage_mult(_pg_lock_target), aim_p, dir, "GYRO STORM BEAM!")
				_spawn_ai_impact_ring(aim_p, 20.0 if _pg_lock_is_giant else 6.0)
			if _pg_storm_t > 1.15 and _pg_storm_t < 1.65:
				trigger_patgyror_missiles(6, true)
	else:
		if _pg_storm_beam_l != null: _pg_storm_beam_l.visible = false
		if _pg_storm_beam_r != null: _pg_storm_beam_r.visible = false

	# 5. Step 120m Searchlight Flash Tactical Cone (#02 PatGyror [T] / #04 PatArmor [Q/F/R])!
	if _pg_flash_beam_t > 0.0 and not _vehicles.is_empty() and _pg_searchlight_beam != null:
		_pg_flash_beam_t = maxf(0.0, _pg_flash_beam_t - delta)
		var sl_i := clampi(_searchlight_source_veh_idx, 0, _vehicles.size() - 1)
		var v_sl := _vehicles[sl_i]
		var p0 := v_sl.global_transform * (Vector3(0.0, 0.98, -5.65) if sl_i == 1 else Vector3(0.0, 2.55, -5.25))
		var fwd := -v_sl.global_transform.basis.z
		_pg_searchlight_beam.visible = (_pg_flash_beam_t > 0.02)
		_pg_searchlight_beam.global_position = p0 + fwd * 57.5
		_pg_searchlight_beam.look_at(p0 + fwd * 115.0, Vector3.UP)
		_pg_searchlight_beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	elif _pg_searchlight_beam != null:
		_pg_searchlight_beam.visible = false


func _step_patgyror_flight(delta: float) -> void:
	## Silky-Smooth Arcade-Ace 6-DOF VTOL Flight Controller for #02 DM02_PatGyror!
	if _vehicles.size() <= 1:
		return
	var v2 := _vehicles[1]
	if _qa_pose_frozen:
		_spin_vehicle_wheels_and_rotors(1, delta, 0.0, 2.8)
		_set_patgyror_gear_retract(1.0)
		_update_patgyror_afterburners(0.95, true)
		return

	_pg_target_scan_t -= delta
	if _pg_target_scan_t <= 0.0:
		_pg_target_scan_t = 0.35
		_scan_patgyror_target()

	# Passive hull armor self-repair when out of combat for 4s
	_pg_out_of_combat_t += delta
	if _pg_out_of_combat_t > 4.0 and pg_hp < pg_max_hp:
		pg_hp = minf(pg_max_hp, pg_hp + 120.0 * delta)

	# Continuous hold-to-fire [LMB] Vulcan & hold [RMB] Aegis Shield when mouse captured!
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			trigger_patgyror_vulcan()
		var rmb_now := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if rmb_now != _pg_shield_held:
			set_patgyror_shield_held(rmb_now)

	# 1. Read Smooth 6-DOF Flight Inputs (keyboard + HUD virtual movement pad 1:1!)
	var throttle := 0.0
	if SpdHud.is_key_down(KEY_W) or Input.is_key_pressed(KEY_UP): throttle += 1.0
	if SpdHud.is_key_down(KEY_S) or Input.is_key_pressed(KEY_DOWN): throttle -= 1.0
	var turn_in := 0.0
	if SpdHud.is_key_down(KEY_A) or Input.is_key_pressed(KEY_LEFT): turn_in += 1.0
	if SpdHud.is_key_down(KEY_D) or Input.is_key_pressed(KEY_RIGHT): turn_in -= 1.0
	var climb_in := 0.0
	if SpdHud.is_key_down(KEY_SPACE): climb_in += 1.0
	if SpdHud.is_key_down(KEY_CTRL): climb_in -= 1.0
	pg_mach_active = SpdHud.is_key_down(KEY_SHIFT) and throttle > 0.1 and not _pg_shield_held

	# 2. Smooth Yaw + Ace-Combat Mouse Steering Assist (paused cleanly when Holding [Alt] Free-Look 360°!)
	var alt_fl_pg := is_freelook_held()
	var yaw_rate := 1.85 if not pg_mach_active else 1.48
	v2.rotation.y += turn_in * yaw_rate * delta
	if not alt_fl_pg:
		if absf(turn_in) < 0.05 and (throttle > 0.1 or _pg_shield_held):
			# Gently align nose toward player's camera aim yaw for buttery dogfight tracking!
			var dy_cam := wrapf(cam_yaw - v2.rotation.y, -PI, PI)
			v2.rotation.y = lerp_angle(v2.rotation.y, cam_yaw, minf(1.0, delta * (4.2 if _pg_shield_held else 2.6)))
			turn_in = clampf(dy_cam * 1.4, -1.0, 1.0)
		else:
			cam_yaw = lerp_angle(cam_yaw, v2.rotation.y, minf(1.0, delta * 3.8))

	var max_fwd := (82.0 if pg_mach_active else 46.0) * (0.48 if _pg_shield_held else 1.0) # 295 km/h Mach / 166 km/h Cruise!
	var want_fwd := throttle * max_fwd if throttle >= 0.0 else throttle * 16.0
	var fwd_dir := Vector3(-sin(v2.rotation.y), 0.0, -cos(v2.rotation.y))
	var right_dir := Vector3(cos(v2.rotation.y), 0.0, -sin(v2.rotation.y))
	var alt_now := v2.global_position.y
	# Coordinated Bank-to-Turn Centripetal Lift + Quadratic Aerodynamic Drag + Low-Altitude Ground-Effect Air Cushion!
	var bank_carve := -right_dir * sin(pg_roll_rad) * clampf(pg_fwd_speed_mps * 0.24, 0.0, 13.5) if alt_now > 2.2 else Vector3.ZERO
	var want_vel := fwd_dir * want_fwd + right_dir * (-turn_in * 9.5) + bank_carve + Vector3(0.0, climb_in * (30.0 if climb_in > 0.0 else 28.0), 0.0)
	if alt_now > 1.5 and absf(climb_in) < 0.05:
		want_vel.y += sin(_time * 2.6) * 0.85
	var damp := 5.4 if _pg_shield_held else (3.6 if pg_mach_active else 4.4)
	pg_vel = pg_vel.lerp(want_vel, minf(1.0, delta * damp))
	# Quadratic aerodynamic air drag (gentle during powered throttle, full wind resistance on coast/flare!)
	var pg_spd_mag := pg_vel.length()
	var drag_k := (0.0011 if pg_mach_active else 0.0022) if absf(throttle) > 0.1 else 0.0042
	pg_vel -= pg_vel * pg_spd_mag * drag_k * delta
	# Authentic VTOL Ground-Effect Cushion (`alt < 12m`): compresses air against asphalt & blasts swirling dust wash!
	_pg_ge_dust_cd = maxf(0.0, _pg_ge_dust_cd - delta)
	if alt_now > 0.20 and alt_now < 12.0:
		var ge_01 := 1.0 - (alt_now / 12.0)
		var ge_lift_mul := 0.15 if climb_in < -0.1 else 1.0 # Yield cleanly when pilot commands descent (`CTRL`)!
		pg_vel.y += 5.8 * ge_01 * ge_01 * ge_lift_mul * delta
		_last_ground_effect_ticks += 1
		SpdHubWorld.emit_downwash(Vector4(v2.global_position.x, v2.global_position.z, 1.0 / (28.0 + alt_now * 1.5), clampf(ge_01 * (2.6 if pg_mach_active else 1.75), 0.1, 3.0)))
		if _pg_ge_dust_cd <= 0.0:
			_pg_ge_dust_cd = 0.075
			var ring_ang := fmod(_time * 5.4, TAU)
			for side_d: float in [0.0, PI]:
				var dir_d := Vector3(cos(ring_ang + side_d), 0.0, sin(ring_ang + side_d))
				var p_dust: Vector3 = Vector3(v2.global_position.x, 0.68, v2.global_position.z) + dir_d * (2.6 + (1.0 - ge_01) * 1.8)
				var v_dust: Vector3 = dir_d * (6.5 + 5.5 * ge_01) + Vector3(0.0, 0.85, 0.0)
				_spawn_tire_smoke_puff(p_dust, v_dust, true, 0.96 + 0.45 * ge_01)
	pg_fwd_speed_mps = pg_vel.length()
	speed_kmh = pg_fwd_speed_mps * 3.6

	# 3. Apply Smooth Position + City Airspace & Live Jolt Skyscraper Collision Clearance!
	var prev_pg := v2.global_position
	var cand := prev_pg + pg_vel * delta
	var db_pg := MegaloCityLayout.get_drive_bounds(is_neo_city_active)
	cand.x = clampf(cand.x, db_pg.position.x + 6.0, db_pg.end.x - 6.0)
	cand.z = clampf(cand.z, db_pg.position.y + 6.0, db_pg.end.y - 6.0)
	cand.y = clampf(cand.y, 0.0, MegaloCityLayout.FLIGHT_CEILING_Y)
	var pg_step := cand - prev_pg
	if pg_step.length_squared() > 0.0004 and get_world_3d() != null:
		var dss_pg := get_world_3d().direct_space_state
		var hit_pg := dss_pg.intersect_ray(_get_reusable_ray_query(prev_pg + Vector3(0.0, 2.0, 0.0), cand + Vector3(0.0, 2.0, 0.0) + pg_step.normalized() * 4.2, 1))
		if not hit_pg.is_empty():
			var hn_pg: Vector3 = hit_pg["normal"]
			var hp_pg: Vector3 = hit_pg["position"]
			# Block skyscraper walls & elevated rooftops cleanly while allowing full touchdown onto Y=0.0 tarmac!
			if absf(hn_pg.y) < 0.65 or hp_pg.y > 1.2:
				cand = prev_pg + (pg_step - hn_pg * minf(0.0, pg_step.dot(hn_pg))) + hn_pg * 0.35
				pg_vel = pg_vel - hn_pg * minf(0.0, pg_vel.dot(hn_pg)) * 1.15
	# Form-aware DekaBase 3D clearance (horizontal deflection below roof -> ZERO +62m instant vertical teleport!)
	var xf := _get_base_transform()
	var inv_xf_pg := xf.affine_inverse()
	var loc_b := inv_xf_pg * cand
	var bm_pg := _get_active_base_mode()
	var top_b_y := 34.0 if bm_pg == LaunchMode.CRAWLER_5BAY else (90.0 if bm_pg == LaunchMode.ROBO_AUX_FLANK else 69.0)
	var hx_b := 29.0 if bm_pg == LaunchMode.CRAWLER_5BAY else (26.0 if bm_pg == LaunchMode.ROBO_AUX_FLANK else 28.0)
	var z0_b := -44.0 if bm_pg == LaunchMode.CRAWLER_5BAY else (-20.0 if bm_pg == LaunchMode.ROBO_AUX_FLANK else -36.0)
	var z1_b := +44.0 if bm_pg == LaunchMode.CRAWLER_5BAY else (+20.0 if bm_pg == LaunchMode.ROBO_AUX_FLANK else +34.0)
	if cand.y < top_b_y and absf(loc_b.x) < hx_b and loc_b.z > z0_b and loc_b.z < z1_b:
		if prev_pg.y >= top_b_y - 3.0:
			cand.y = top_b_y
			pg_vel.y = maxf(0.0, pg_vel.y)
		else:
			var dx_e := hx_b - absf(loc_b.x)
			var dz_n := loc_b.z - z0_b
			var dz_s := z1_b - loc_b.z
			if dx_e <= dz_n and dx_e <= dz_s:
				loc_b.x = (hx_b + 0.6) if loc_b.x >= 0.0 else -(hx_b + 0.6)
			elif dz_n <= dz_s:
				loc_b.z = z0_b - 0.6
			else:
				loc_b.z = z1_b + 0.6
			var pushed_pg := xf * Vector3(loc_b.x, cand.y, loc_b.z)
			cand.x = pushed_pg.x
			cand.z = pushed_pg.z
	v2.global_position = cand
	pg_altitude_m = cand.y
	# Oleo Landing-Gear Touchdown Shock Absorption when #02 PatGyror touches tarmac from altitude!
	if cand.y > 0.35:
		if cand.y > 1.2:
			_pg_was_airborne = true
		_pg_last_vy = minf(_pg_last_vy, pg_vel.y)
	elif _pg_was_airborne and cand.y <= 0.12:
		_pg_was_airborne = false
		if _pg_last_vy < -2.2:
			var imp_td := clampf(absf(_pg_last_vy) / 14.0, 0.5, 1.8)
			_veh_heave_vel[1] -= 2.2 * imp_td
			_veh_pitch_vel[1] += 0.42 * imp_td
			_last_pg_touchdown_count += 1
			_spawn_ai_impact_ring(Vector3(cand.x, 0.25, cand.z), 9.5 * imp_td)
			if sfx != null:
				sfx.play_mecha_sfx("mecha_step", -5.5, 0.03, 1.35)
		_pg_last_vy = 0.0
	if cand.y < 0.65:
		_apply_vehicle_suspension_2nd_order(1, delta, 0.0, 0.0, cand.y, pg_fwd_speed_mps)

	# 4. Silky Banking Roll (`±36°`), Climb/Dive Pitch (`±18°`) & 360° Barrel Roll Animation!
	var want_roll := clampf(turn_in * deg_to_rad(36.0 if cand.y > 2.5 else 4.0), -deg_to_rad(38.0), deg_to_rad(38.0))
	var want_pitch := clampf(climb_in * deg_to_rad(15.0) - clampf(throttle, -0.4, 1.0) * deg_to_rad(5.5 if pg_mach_active else 3.0), -deg_to_rad(20.0), deg_to_rad(20.0))
	if cand.y < 1.2:
		want_pitch = 0.0
		want_roll = 0.0
	pg_roll_rad = lerpf(pg_roll_rad, want_roll, minf(1.0, delta * 6.5))
	pg_pitch_rad = lerpf(pg_pitch_rad, want_pitch, minf(1.0, delta * 6.0))
	var extra_roll := 0.0
	if _pg_roll_anim_t > 0.0:
		_pg_roll_anim_t = maxf(0.0, _pg_roll_anim_t - delta)
		var ru := 1.0 - (_pg_roll_anim_t / 0.58)
		extra_roll = _pg_roll_dir * TAU * _smoothstep01(ru)
	v2.rotation.x = pg_pitch_rad + (_veh_pitch[1] if cand.y < 0.8 else 0.0)
	v2.rotation.z = pg_roll_rad + extra_roll + (_veh_roll[1] if cand.y < 0.8 else 0.0)

	# 5. Dynamic VTOL Rotors, Live Thrust-Vectoring RotorPod Tilt, Afterburner Cones, Aegis Shield Dome & Wingtip Trails!
	var rotor_mult := 4.4 if (_pg_storm_t > 0.0) else (3.6 if pg_mach_active else (2.4 if cand.y > 1.0 else 1.1))
	var taxi_steer := turn_in * 0.36 if cand.y < 0.35 else 0.0
	_spin_vehicle_wheels_and_rotors(1, delta, taxi_steer, rotor_mult)
	_set_patgyror_rotor_fold(0.0)
	# Live Orthogonal X-Axis Thrust-Vectoring Pitch Tilt on Twin Ducted RotorPods (+13.5 deg forward Mach / -10 deg air-brake)!
	var want_pod_x := 0.0
	if cand.y > 0.55:
		want_pod_x = clampf(throttle * deg_to_rad(13.5 if pg_mach_active else 9.5), deg_to_rad(-10.0), deg_to_rad(13.5))
	_set_patgyror_pod_tilt(lerpf(_pg_pod_tilt_x, want_pod_x, minf(1.0, delta * 7.5)))
	var thrust_01 := clampf(pg_fwd_speed_mps / 52.0, 0.0, 1.0)
	_update_patgyror_afterburners(thrust_01 if cand.y > 0.8 else 0.0, pg_mach_active or _pg_storm_t > 0.0)
	_set_vtol_flare(cand.y > 1.2, v2.global_position + Vector3(0.0, -0.6, 0.0), clampf(0.55 + (0.45 if pg_mach_active else 0.0), 0.0, 1.0))

	if _pg_shield_dome != null:
		_pg_shield_dome.visible = _pg_shield_held and not is_first_person
		if _pg_shield_dome.visible:
			_pg_shield_dome.global_position = v2.global_position + Vector3(0.0, 2.5, 0.0)
			_pg_shield_dome.rotation.y += delta * 2.2
			var sm_pg := _pg_shield_dome.material_override as ShaderMaterial
			if sm_pg != null:
				sm_pg.set_shader_parameter("shield_col", Vector3(0.18, 0.86, 1.0))
				sm_pg.set_shader_parameter("pulse", 1.15 + 0.35 * sin(_time * 16.0))

	var show_trails := pg_mach_active or _pg_roll_anim_t > 0.0 or _pg_storm_t > 0.0
	if _pg_wing_trail_l != null and _pg_wing_trail_r != null:
		_pg_wing_trail_l.visible = show_trails
		_pg_wing_trail_r.visible = show_trails
		if show_trails:
			var tl := v2.global_transform * Vector3(-4.26, 3.30, +10.2)
			var tr := v2.global_transform * Vector3(+4.26, 3.30, +10.2)
			_pg_wing_trail_l.global_position = tl
			_pg_wing_trail_r.global_position = tr
			_pg_wing_trail_l.global_rotation = v2.global_rotation + Vector3(PI * 0.5, 0.0, 0.0)
			_pg_wing_trail_r.global_rotation = v2.global_rotation + Vector3(PI * 0.5, 0.0, 0.0)

	# Remaining 4 Ground Vehicles (#01/#03/#04/#05):
	# - If Unmanned Auto-AI is ON: autonomously patrol/escort beneath PatGyror & fire tactical support at Boss/Alienizers!
	# - If Unmanned Auto-AI is OFF: smoothly brake & settle on suspension stationary on the tarmac!
	if unmanned_ai_enabled:
		_step_ground4_ai_support(delta, v2.global_position)
	else:
		for gi in [0, 2, 3, 4]:
			if gi < _vehicles.size():
				_step_detached_or_coasting_vehicle(gi, delta, 0.2)
		_resolve_squad_pairwise_and_world_collisions(delta, [0, 2, 3, 4])

	# 6. Dynamic 3P Aerial Chase Cam (Speed-Reactive FOV + Gentle Banking Follow!) & 1P Pat Gyror Fighter Visor Cam!
	var sm_pg := 1.0 - exp(-22.0 * delta)
	if absf(wrapf(cam_yaw - _cam_yaw_vis, -PI, PI)) > 0.65:
		_cam_yaw_vis = cam_yaw; _cam_pitch_vis = cam_pitch
	else:
		_cam_yaw_vis = lerp_angle(_cam_yaw_vis, cam_yaw, sm_pg)
		_cam_pitch_vis = lerpf(_cam_pitch_vis, cam_pitch, sm_pg)
	var want_fov := 73.5 if pg_mach_active else (64.0 if _pg_storm_t > 0.0 else 58.0)
	_cam_3p.fov = lerpf(_cam_3p.fov, want_fov, minf(1.0, delta * 5.0))
	var pivot_t := v2.global_position + Vector3(0.0, 2.8, 0.0)
	_cam_pivot.global_position = _cam_pivot.global_position.lerp(pivot_t, minf(1.0, delta * 12.0))
	var c_off := Vector3(0.0, sin(_cam_pitch_vis) * cam_dist, cos(_cam_pitch_vis) * cam_dist).rotated(Vector3.UP, _cam_yaw_vis)
	_cam_3p.global_position = _resolve_safe_3p_cam_pos(_cam_pivot.global_position, _cam_pivot.global_position + c_off)
	var pg_cam_up := Vector3.UP.rotated(fwd_dir, clampf(pg_roll_rad * 0.18, -0.11, 0.11)).normalized()
	_cam_3p.look_at(_cam_pivot.global_position + fwd_dir * 16.0, pg_cam_up)

	# 1P Fighter Canopy Vista Cam positioned cleanly atop upper canopy brow (unobstructed sky + Boss dead-center, sleek nose hood framing bottom ~12%!)
	var p1_pos := v2.global_transform * Vector3(0.0, 4.42, -2.50)
	var p1_look := v2.global_transform * Vector3(0.0, 3.85, -48.0)
	_cam_1p.global_position = p1_pos
	_cam_1p.look_at(p1_look, v2.global_transform.basis.y.lerp(Vector3.UP, 0.65).normalized())
	_cam_1p.fov = lerpf(_cam_1p.fov, 76.0 if pg_mach_active else 66.0, minf(1.0, delta * 5.5))

	if not _pg_shield_held and _pg_storm_t <= 0.0 and _pg_roll_anim_t <= 0.0 and _pg_flash_beam_t <= 0.0:
		if pg_mach_active:
			_pg_clip_label = "TĂNG LỰC MACH AFTERBURNER (%d km/h)!" % int(speed_kmh)
		elif cand.y < 1.5:
			_pg_clip_label = "Đã Hạ Cánh · [Space] Cất Cánh VTOL!"
		else:
			_pg_clip_label = "Tuần Tra Không Trung · Độ Cao %dm" % int(cand.y)


func snap_patgyror_flight_qa(first_person: bool = false, boss_pos: Vector3 = Vector3(0.0, 0.0, -210.0)) -> void:
	## Deterministic Live Vulkan QA helper: places #02 Pat Gyror banking mid-flight firing Gyro Wapper + Pat-Missiles at 82m Boss!
	state = State.SQUAD_5_VEHICLES
	_qa_pose_frozen = true
	is_piloted_squad = false
	auto_drive_ai_enabled = false
	is_piloted_patgyror = true
	is_first_person = first_person
	_squad_root.visible = true
	_set_vehicles_shadow_enabled(true)
	_fx_root.visible = false
	_set_hq_steam_puffs(false)
	_set_patgyror_rotor_fold(0.0)
	_set_patgyror_gear_retract(1.0)
	_apply_integrated_bay_doors(0.0)
	# Place escort 4 vehicles cleanly along Megalo Boulevard below
	var lead_p := Vector3(-16.0, 0.0, -110.0)
	for i in [0, 2, 3, 4]:
		if i < _vehicles.size():
			_vehicles[i].global_position = get_deployed_formation_pos(i, lead_p, 0.0)
			_vehicles[i].rotation = Vector3.ZERO
	# Place #02 Pat Gyror hero airborne banking gracefully toward 82m Boss Daijinryuu!
	var v2 := _vehicles[1]
	v2.global_position = Vector3(26.0, 44.0, -128.0)
	var to_b := (boss_pos + Vector3(0.0, 38.0, 0.0)) - v2.global_position
	var yaw_b := atan2(-to_b.x, -to_b.z)
	v2.rotation = Vector3(deg_to_rad(-5.0), yaw_b, deg_to_rad(14.0))
	pg_altitude_m = 44.0
	speed_kmh = 264.0
	pg_gauge = 78.0
	pg_mach_active = true
	_pg_mark_t = 6.5
	_pg_clip_label = "KHÔNG CHIẾN GYRO WAPPER + PAT-MISSILE!"
	_update_patgyror_afterburners(1.0, true)
	_set_vtol_flare(true, v2.global_position + Vector3(0.0, -0.6, 0.0), 0.88)
	_scan_patgyror_target()
	# Activate dramatic Gyro Wapper rings + twin wingtip trails + 2 live curving missiles in flight!
	_pg_wapper_t = 3.8
	_pg_wapper_target = _pg_lock_target
	_pg_wapper_is_giant = true
	if _pg_wapper_root != null:
		var bt := boss_pos + Vector3(0.0, 38.0, 0.0)
		_pg_wapper_root.visible = true
		_pg_wapper_root.global_position = bt
		_pg_wapper_ring_a.scale = Vector3.ONE * 22.0
		_pg_wapper_ring_b.scale = Vector3.ONE * 20.0
		_pg_wapper_ring_a.rotation = Vector3(deg_to_rad(24.0), 0.7, deg_to_rad(14.0))
		_pg_wapper_ring_b.rotation = Vector3(deg_to_rad(-24.0), -0.9, deg_to_rad(-18.0))
		if _pg_wapper_beam != null:
			_aim_beam_cylinder(_pg_wapper_beam, v2.global_transform * Vector3(0.0, 1.32, -0.75), bt, 1.35)
	# Fan 4 luminous curving Pat-Missiles with golden-cyan wakes clearly in flight between #02 and Boss Daijinryuu!
	var m_arcs := [
		[Vector3(-12.0, 46.0, 0.0), 0.30],
		[Vector3(+13.0, 48.0, 0.0), 0.36],
		[Vector3(-16.0, 36.0, 0.0), 0.54],
		[Vector3(+15.0, 38.0, 0.0), 0.62],
	]
	for mi_i in range(m_arcs.size()):
		if mi_i < _pg_missile_pool.size():
			var mn: Node3D = _pg_missile_pool[mi_i]["node"]
			var off_v: Vector3 = m_arcs[mi_i][0]
			var t_f: float = float(m_arcs[mi_i][1])
			var mp := v2.global_position.lerp(boss_pos + off_v, t_f)
			mn.global_position = mp
			mn.look_at(boss_pos + Vector3(0.0, 38.0, 0.0), Vector3.UP)
			mn.visible = true
	if _patgyror_police_fx != null and is_instance_valid(_patgyror_police_fx):
		_patgyror_police_fx.visible = not first_person
	if not first_person:
		cam_yaw = yaw_b - deg_to_rad(24.0)
		cam_pitch = deg_to_rad(11.0)
		cam_dist = 20.5
		_cam_pivot.global_position = v2.global_position + Vector3(0.0, 2.2, 0.0)
		var c_off := Vector3(0.0, sin(cam_pitch) * cam_dist, cos(cam_pitch) * cam_dist).rotated(Vector3.UP, cam_yaw)
		_cam_3p.global_position = _cam_pivot.global_position + c_off
		_cam_3p.look_at(v2.global_position + (-v2.global_transform.basis.z) * 18.0, Vector3.UP)
		_cam_3p.fov = 62.0
		_cam_3p.make_current()
	else:
		# Unobstructed 1P Fighter Canopy Vista: sleek arched pearl-white nose framing bottom ~12%, 82m Boss Daijinryuu dead-center!
		_set_vtol_flare(false)
		_cam_1p.global_position = v2.global_transform * Vector3(0.0, 4.42, -2.50)
		_cam_1p.look_at(boss_pos + Vector3(0.0, 38.0, 0.0), Vector3.UP)
		_cam_1p.fov = 66.0
		_cam_1p.make_current()
	state_changed.emit(state, get_state_short_label())


func get_hud_status() -> Dictionary:
	if is_piloted_patgyror:
		return {
			"form": 5,
			"form_short": "#02 PAT GYROR · VTOL",
			"cockpit_cam": "BUỒNG LÁI #02",
			"is_dekaranger": true,
			"is_5squad": true,
			"is_patgyror": true,
			"is_first_person": is_first_person,
			"freelook_active": is_freelook_held(),
			"hp": pg_hp,
			"max_hp": pg_max_hp,
			"volcanic_charge": pg_gauge,
			"volcanic_firing": (_pg_storm_t > 0.0),
			"speed_kmh": speed_kmh,
			"altitude_m": pg_altitude_m,
			"gear_retracted": (_patgyror_gear_retract_01 > 0.5),
			"mach_active": pg_mach_active,
			"mark_t": _pg_mark_t,
			"wapper_t": _pg_wapper_t,
			"pilot_clip": _pg_clip_label,
			"alert_active": alert_active,
			"state_label": get_state_short_label(),
			"skills": {
				"accent": Color(0.24, 0.72, 1.0),
				"q_cd": _pg_q_cd,
				"f_cd": _pg_f_cd,
				"alt_cd": _pg_alt_cd,
				"t_cd": _pg_t_cd,
				"shift_active": _pg_shield_held,
				"r_ready": (pg_gauge >= 40.0 and _pg_storm_t <= 0.0),
				"alert_on": alert_active,
			},
		}
	var is_solo := (state == State.PATSTRIKER_01_SOLO)
	var vidx := clampi(active_vehicle_idx, 0, 4)
	var vsp: Dictionary = VEHICLE_SPECS[vidx]
	var cam_lbl := patstriker_cockpit.get_cam_mode_label() if is_in_patstriker_cockpit_1p() else str(vsp["short"])
	var form_short_lbl := ("%s · ĐỘC LẬP" % str(vsp["short"])) if (formation_detached and not is_solo) else (("%s · SOLO" % str(vsp["short"])) if is_solo else ("%s · ĐỘI 5 XE" % str(vsp["short"])))
	return {
		"form": 4,
		"form_short": form_short_lbl,
		"active_vehicle_idx": vidx,
		"vehicle_code": str(vsp["code"]),
		"vehicle_short": str(vsp["short"]),
		"formation_detached": formation_detached,
		"cockpit_cam": cam_lbl,
		"cockpit_cam_mode": int(patstriker_cockpit.cam_mode) if is_in_patstriker_cockpit_1p() else 0,
		"is_dekaranger": true,
		"is_5squad": true,
		"is_solo_car": is_solo,
		"is_first_person": is_first_person,
		"freelook_active": is_freelook_held(),
		"hp": sq_hp,
		"max_hp": sq_max_hp,
		"volcanic_charge": sq_gauge,
		"volcanic_firing": (_sq_r_cd > 5.0),
		"speed_kmh": speed_kmh,
		"mark_t": _sq_mark_t,
		"shield_t": _sq_shield_t,
		"pilot_clip": _sq_clip_label if _sq_clip_label != "" else (("AI 5 Xe: %s" % _ai_mode_label) if auto_drive_ai_enabled else ("%s · Buồng Lái Thực 1P" % str(vsp["pilot"]) if is_in_patstriker_cockpit_1p() else ("GẦN CĂN CỨ · [5/Shift+H] THU KHO!" if _near_base_dock_hint else ("%s · Lái Tách Rời Độc Lập" % str(vsp["short"]) if formation_detached else "%s · Dẫn Đội Hình V 5 Xe" % str(vsp["short"]))))),
		"alert_active": alert_active or (patstriker_cockpit != null and _cockpit_mounted_on_car and patstriker_cockpit.cockpit_strobes_on),
		"state_label": get_state_short_label(),
		"skills": {
			"accent": vsp["accent"],
			"weapon_name": str(vsp["weapon"]),
			"weapon_desc": str(vsp["weapon_desc"]),
			"special_name": str(vsp["special"]),
			"special_desc": str(vsp["special_desc"]),
			"special_cd": _veh_special_cd,
			"q_max": float(vsp.get("q_max", 4.0)),
			"f_name": str(vsp.get("f_name", "TURBO RAM")),
			"f_desc": str(vsp.get("f_desc", "Xung kích chiến thuật")),
			"f_cd": _sq_f_cd,
			"f_max": float(vsp.get("f_max", 5.5)),
			"t_name": str(vsp.get("t_name", "HỖ TRỢ")),
			"t_desc": str(vsp.get("t_desc", "Kỹ năng hỗ trợ xe")),
			"t_cd": _sq_t_cd,
			"t_max": float(vsp.get("t_max", 8.0)),
			"t_active": (_sq_shield_t > 0.0),
			"r_name": str(vsp.get("r_name", "TUYỆT CHIÊU!")),
			"r_desc": str(vsp.get("r_desc", "Xả hỏa lực cực đại (>=40%)")),
			"r_ready": (sq_gauge >= 40.0 and _sq_r_cd <= 0.0),
			"max_turbo_kmh": int(roundf(float(vsp["max_turbo"]) * 3.6)),
			"c_ready": true,
			"h_ready": true,
			"alert_on": alert_active or (patstriker_cockpit != null and _cockpit_mounted_on_car and patstriker_cockpit.cockpit_strobes_on),
			"auto_ai_on": auto_drive_ai_enabled,
			"in_cockpit_1p": is_in_patstriker_cockpit_1p(),
			"is_solo": is_solo,
			"formation_detached": formation_detached,
			"active_vehicle_idx": vidx,
		},
	}
