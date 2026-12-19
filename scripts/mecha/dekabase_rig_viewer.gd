extends Node3D
## DekaBase (S.P.D. Earth Branch) — Trình Kiểm Định 3 Hình Thái 1:1 & Phòng Chỉ Huy Trung Tâm 2 Góc Nhìn (Godot 4.8 Forward+):
## - Tự động nạp file Blender `res://assets/models/dekabase.glb` nếu có; khi chưa xuất .glb, dựng 14 cụm Hard-Surface
##   chuẩn nguyên tác Tokusou Sentai Dekaranger (Trắng Anubicium · Xanh Cobalt SPD · Đen Gunmetal · Bạc Titan · Đèn Còi Đỏ · Vàng Huy Hiệu).
## - 3 hình thái chuẩn tỷ lệ mét 1:1:
##     [1] DekaBase Căn Cứ (Cao 68,0 m · Dài 42,0 m · Rộng 35,0 m · 0 km/h)
##     [2] DekaBase Crawler Pháo Đài (Cao 44,0 m · Dài 82,0 m · Rộng 35,0 m · 120 km/h)
##     [3] DekaBase Robo Siêu Trọng (Cao 88,5 m · Rộng 35,0 m · 80 km/h)
## - 3 chế độ Camera (gồm 2 góc nhìn đặc thù bên trong Phòng Chỉ Huy Trung Tâm — Command Room / Warship Bridge):
##     [V] Đổi vòng / Bật Góc 1: Phòng Chỉ Huy Toàn Cảnh (sau ghế Chỉ Huy trưởng, thấy trọn bàn điều khiển, loa sơ tán & cửa kính lớn)
##     [C] Bật Góc 2: Đài Lái Cận Cảnh (Main Helm, thấy cần gạt tàu chiến, màn hình radar & khung kính toàn cảnh ngắm bắn)
##     [R] Mở giáp ngực tụ năng lượng Volcanic Buster 60 triệu mã lực
##     [E] Kích hoạt Lệnh Sơ Tán Nhân Viên (Báo động đỏ + Loa phát thanh PA + Đèn xoay khẩn cấp)
##     [G] Bật/tắt Cao ốc 25 tầng (80 m) & Xe tuần tra SPD (4,5 m) · [F] Căn giữa · Kéo chuột xoay nhìn tự do.
## - CLI chụp kiểm định QA: godot --path /home/buidi/Documents/dekabase_mecha -- --chup=/tmp/a.png --form=robo --khung=30

enum Form { BASE, CRAWLER, ROBO, DEKARANGER_45M, SCALE_COMPARE }
enum CamMode { HERO_3P, BRIDGE_COMMAND, BRIDGE_HELM }

const GLB_PATH := "res://assets/models/dekabase.glb"
const GLB_HQ_PATH := "res://assets/models/dekabase_hq.glb"
const GLB_CRAWLER_PATH := "res://assets/models/dekabase_crawler.glb"
const GLB_DEKARANGER_PATH := "res://assets/models/dekaranger_robo.glb"
const TRANSFORM_DIR_SCRIPT := preload("res://scripts/gameplay/dekabase_transform_director.gd")
const PARTS_DIR := "res://assets/models/parts"
const PARTS_CFG_PATH := "res://assets/models/parts/parts_config.json"
const SH_ARMOR := preload("res://shaders/anubicium_armor.gdshader")
const SH_GRID := preload("res://shaders/chest_grid.gdshader")
const SH_SCREEN := preload("res://shaders/bridge_screen.gdshader")
const SH_LASER := preload("res://shaders/tokusatsu_laser_beam.gdshader")
const COMMANDER_CTRL := preload("res://scripts/mecha/dekabase_commander_controller.gd")

var FONT_UI: Font
var FONT_BOLD: Font

const FORM_INFO := [
	{"ten": "DEKABASE · CĂN CỨ S.P.D.", "cao": "68,0 m", "dai": "42,0 m", "rong": "35,0 m", "toc": "0 km/h", "nang": "12.000 tấn", "bridge_alt": "61,5 m"},
	{"ten": "DEKABASE CRAWLER · PHÁO ĐÀI", "cao": "44,0 m", "dai": "82,0 m", "rong": "35,0 m", "toc": "120 km/h", "nang": "12.000 tấn", "bridge_alt": "39,5 m"},
	{"ten": "DEKABASE ROBO · ROBOT SIÊU TRỌNG", "cao": "88,5 m", "dai": "24,0 m", "rong": "35,0 m", "toc": "80 km/h", "nang": "12.600 tấn", "bridge_alt": "75,5 m"},
	{"ten": "DEKARANGER ROBO · DELTA SQUAD (45M)", "cao": "45,0 m", "dai": "18,4 m", "rong": "43,4 m", "toc": "115 km/h", "nang": "4.600 tấn", "bridge_alt": "39,2 m"},
	{"ten": "SO TỶ LỆ 1:1 · 45,0M vs 88,5M", "cao": "45m / 88,5m", "dai": "50,85%", "rong": "1:1 Mét", "toc": "115 / 80 km/h", "nang": "4.600 / 12.600t", "bridge_alt": "75,5 m"},
]

var _form_cur: int = Form.ROBO
var _form_target: int = Form.ROBO
var _cam_mode: int = CamMode.HERO_3P
var _w_base := 0.0
var _w_crawler := 0.0
var _w_robo := 1.0
var _volcanic_on := false
var _volcanic_t := 0.0
var _evac_manual := false
var _alert_level := 0.0
var _show_city := true
var _time_s := 0.0
var _using_glb := false
var _loaded_ai_parts: Array[String] = []
var _slot_proc_nodes: Dictionary = {}
var _slot_ai_nodes: Dictionary = {}
var _slot_anchors: Dictionary = {}
var _test_hotswap_blockout := false

# Camera quỹ đạo 3P & tự do quay đầu trong 2 góc Buồng Lái
var _cam: Camera3D
var _orbit_yaw := 0.36
var _orbit_pitch := -0.06
var _orbit_dist := 148.0
var _orbit_target := Vector3(0.0, 44.0, 0.0)
var _orbit_tgt_y_override := -1.0
var _orbit_tgt_z_override := 0.0
var _bridge_yaw := 0.0
var _bridge_pitch := 0.0
var _dragging := false

# Bộ vật liệu PBR nguyên tác S.P.D. (Anubicium Trắng · Cobalt · Navy · Gunmetal · Bạc Titan · Kính · Đèn Còi · Vàng)
var _mat_white: ShaderMaterial
var _mat_blue: ShaderMaterial
var _mat_navy: ShaderMaterial
var _mat_dark: ShaderMaterial
var _mat_silver: ShaderMaterial
var _mat_glass: ShaderMaterial
var _mat_siren: ShaderMaterial
var _mat_gold: ShaderMaterial
var _mat_ok_green: ShaderMaterial
var _mat_grid: ShaderMaterial
var _mat_grid_glb: ShaderMaterial
var _mat_spd_decal: StandardMaterial3D
var _mat_beam_core: StandardMaterial3D
var _mat_beam_outer: StandardMaterial3D

# Vật liệu động riêng cho Phòng Chỉ Huy (Đèn xoay báo động, Loa PA phát sóng, Màn hình chiến thuật)
var _mat_bridge_strobe: ShaderMaterial
var _mat_pa_led: ShaderMaterial
var _mat_pa_wave: StandardMaterial3D
var _bridge_screen_mats: Array[ShaderMaterial] = []

# Cây khớp 14 cụm Rigid-Body (0% Weight Painting)
var _mecha_root: Node3D
var _glb_robo_node: Node3D
var _glb_hq_node: Node3D
var _hq_mid_node: Node3D
var _hq_dog_node: Node3D
var _env_viewer: Environment
var _sun_viewer: DirectionalLight3D
var _glb_crawler_node: Node3D
var _glb_dkr_node: Node3D
var _glb_dkr_anim: AnimationPlayer
var _tf_director: Node3D
var _glb_anim: AnimationPlayer
var _glb_skel: Skeleton3D
var _viewer_laser_root: Node3D
var _v_beam_volc_core: MeshInstance3D
var _v_beam_volc_outer: MeshInstance3D
var _v_beam_volc_orb: MeshInstance3D
var _v_beam_volc_rings: Array[MeshInstance3D] = []
var _v_beam_knee_l: MeshInstance3D
var _v_beam_knee_r: MeshInstance3D
var _v_beam_eye: MeshInstance3D
var _active_laser_mode := ""
var _cli_anim_name := ""
var _cli_anim_t := -1.0
var _cli_head_yaw := 0.0
var _cli_head_pitch := 0.0
var _viewer_anim_cues: Dictionary = {}
var _viewer_prev_anim_name := ""
var _viewer_prev_anim_t := -1.0
var _cli_waist_yaw := 0.0
var _cli_pose_applied := false
var _piv_pelvis: Node3D
var _piv_torso: Node3D
var _piv_anubian: Node3D
var _piv_head: Node3D
var _piv_hatch_l: Node3D
var _piv_hatch_r: Node3D
var _piv_sh_l: Node3D
var _piv_sh_r: Node3D
var _piv_arm_l: Node3D
var _piv_arm_r: Node3D
var _piv_leg_l: Node3D
var _piv_leg_r: Node3D
var _piv_cannon_l: Node3D
var _piv_cannon_r: Node3D
var _beam_mesh_core: MeshInstance3D
var _beam_mesh_outer: MeshInstance3D
var _beam_muzzle_flare: MeshInstance3D
var _siren_light_l: OmniLight3D
var _siren_light_r: OmniLight3D
var _bridge_eye: Node3D

# Kiến trúc 3D Phòng Chỉ Huy Trung Tâm (Command Room / Warship Bridge)
var _bridge_room: Node3D
var _bridge_light_main: OmniLight3D
var _bridge_light_rear: OmniLight3D
var _bridge_light_alert_l: OmniLight3D
var _bridge_light_alert_r: OmniLight3D
var _pa_wave_nodes: Array[Node3D] = []
var _lbl_wall_evac: Array[Label3D] = []

var _city_root: Node3D
var _patrol_sirens: Array[StandardMaterial3D] = []

# HUD Showroom & HUD Kính Toàn Cảnh Đài Chỉ Huy
var _ui_layer: CanvasLayer
var _lbl_form_title: Label
var _lbl_stats: Label
var _lbl_source: Label
var _lbl_alert: Label
var _panel_alert: PanelContainer
var _bridge_hud_panel: PanelContainer
var _lbl_bridge_mode: Label
var _lbl_bridge_telem: Label
var _lbl_bridge_evac: Label
var _helm_reticle: Control
var _btns_form: Array[Button] = []
var _btn_volcanic: Button
var _btn_bridge1: Button
var _btn_bridge2: Button
var _btn_evac: Button
var _btn_city: Button
var _btn_walk: Button
var _btn_ost: Button
var _panel_robo_actions: PanelContainer
var _panel_walk_hint: PanelContainer
var _lbl_walk_hint: Label
var _viewer_crest: Control
var _viewer_anim_row: VBoxContainer
var _lbl_viewer_anim: Label
var _viewer_anim_fill: ColorRect
var _robo_act_btns: Dictionary = {}
var _viewer_hl_anim := ""
var _viewer_last_anim_txt := ""
var _commander: DekaBaseCommanderController
var _sfx: SpdSfxEngine

# Chụp ảnh kiểm định CLI
var _chup_path := ""
var _walk_cp := ""
var _khung_chup := 30
var _dem_khung := 0


func _nap_font(p: String) -> Font:
	var ff := FontFile.new()
	if ff.load_dynamic_font(p) == OK:
		return ff
	if FileAccess.file_exists(p):
		var fb := FileAccess.get_file_as_bytes(p)
		if not fb.is_empty():
			ff.data = fb
			return ff
	return ThemeDB.fallback_font


func _ready() -> void:
	FONT_UI = _nap_font("res://assets/fonts/BeVietnamPro-Medium.ttf")
	FONT_BOLD = _nap_font("res://assets/fonts/BeVietnamPro-SemiBold.ttf")
	_doc_tham_so_cli()
	_tao_moi_truong()
	_tao_vat_lieu()
	_tao_do_thi_doi_chieu()
	_tao_dekabase()
	_nap_cac_cum_ai_glb()
	_tao_camera_va_phong_chi_huy()
	_sfx = SpdSfxEngine.new()
	_sfx.name = "SpdSfxEngine"
	add_child(_sfx)
	_commander = COMMANDER_CTRL.new()
	_commander.sfx = _sfx
	add_child(_commander)
	if _commander.hq_interior != null:
		_commander.hq_interior.sfx = _sfx
	_tao_hud()
	_ap_dung_hinh_thai_tuc_thi(_form_target)
	if _walk_cp != "":
		_bat_nhap_vai_chi_huy(true)
		_commander.teleport_to_checkpoint(_walk_cp)
	_cap_nhat_hud()


func _doc_tham_so_cli() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--test-hotswap":
			_test_hotswap_blockout = true
			continue
		if a == "--no-city":
			_show_city = false
			continue
		var kv := a.trim_prefix("--").split("=")
		if kv.size() < 2:
			continue
		match kv[0]:
			"chup":
				_chup_path = kv[1]
			"walk_cp":
				_walk_cp = kv[1]
				_form_target = Form.BASE
			"khung":
				_khung_chup = maxi(15, int(kv[1]))
			"yaw":
				_orbit_yaw = float(kv[1])
			"pitch":
				_orbit_pitch = float(kv[1])
			"dist":
				_orbit_dist = float(kv[1])
			"ty":
				_orbit_tgt_y_override = float(kv[1])
			"tz":
				_orbit_tgt_z_override = float(kv[1])
			"anim":
				_cli_anim_name = kv[1]
			"anim_t":
				_cli_anim_t = float(kv[1])
			"laser":
				_active_laser_mode = kv[1].to_lower()
			"head_yaw":
				_cli_head_yaw = float(kv[1])
			"head_pitch":
				_cli_head_pitch = float(kv[1])
			"waist_yaw":
				_cli_waist_yaw = float(kv[1])
			"form":
				match kv[1]:
					"0", "base", "hq":
						_form_target = Form.BASE
						_cam_mode = CamMode.HERO_3P
						_orbit_yaw = 0.34
						_orbit_pitch = -0.07
						_orbit_dist = 132.0
					"1", "crawler":
						_form_target = Form.CRAWLER
						_cam_mode = CamMode.HERO_3P
						_orbit_yaw = 0.56
						_orbit_pitch = -0.22
						_orbit_dist = 124.0
					"2", "robo":
						_form_target = Form.ROBO
						_cam_mode = CamMode.HERO_3P
						_orbit_yaw = 0.34
						_orbit_pitch = -0.06
						_orbit_dist = 148.0
					"3", "volcanic":
						_form_target = Form.ROBO
						_cam_mode = CamMode.HERO_3P
						_volcanic_on = true
						_volcanic_t = 1.0
						_orbit_yaw = 0.40
						_orbit_pitch = -0.05
						_orbit_dist = 152.0
					"4", "dekaranger", "dkr":
						_form_target = Form.DEKARANGER_45M
						_cam_mode = CamMode.HERO_3P
						_orbit_yaw = 0.28
						_orbit_pitch = -0.05
						_orbit_dist = 92.0
					"5", "scale_compare", "compare":
						_form_target = Form.SCALE_COMPARE
						_cam_mode = CamMode.HERO_3P
						_orbit_yaw = 0.14
						_orbit_pitch = -0.04
						_orbit_dist = 158.0
					"bridge", "bridge1", "command":
						_form_target = Form.ROBO
						_cam_mode = CamMode.BRIDGE_COMMAND
					"bridge2", "helm":
						_form_target = Form.ROBO
						_cam_mode = CamMode.BRIDGE_HELM
					"bridge_alert", "evac":
						_form_target = Form.ROBO
						_cam_mode = CamMode.BRIDGE_COMMAND
						_evac_manual = true
						_alert_level = 1.0
					"bridge_volcanic":
						_form_target = Form.ROBO
						_cam_mode = CamMode.BRIDGE_HELM
						_volcanic_on = true
						_volcanic_t = 1.0
						_evac_manual = true
						_alert_level = 1.0


func _tao_moi_truong() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var smat := PhysicalSkyMaterial.new()
	smat.rayleigh_coefficient = 2.0
	smat.mie_coefficient = 0.006
	smat.turbidity = 8.2
	smat.sun_disk_scale = 1.4
	smat.ground_color = Color(0.14, 0.16, 0.21)
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.28
	env.glow_enabled = true
	env.glow_intensity = 0.34
	env.glow_hdr_threshold = 1.24
	env.glow_bloom = 0.04
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.60
	env.ssr_enabled = false
	env.ssr_max_steps = 28
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 1.80
	env.ssr_depth_tolerance = 0.25
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00040
	env.fog_light_color = Color(0.76, 0.85, 0.97)
	env.fog_sky_affect = 0.0
	_env_viewer = env
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.15
	sun.light_color = Color(1.0, 0.96, 0.91)
	sun.rotation_degrees = Vector3(-34.0, 32.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 240.0
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.08
	_sun_viewer = sun
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.58
	fill.light_color = Color(0.56, 0.76, 1.0)
	fill.rotation_degrees = Vector3(-20.0, -142.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)


func _mk_armor_mat(col: Color, metal: float, rough: float, pscale := 0.20, pstr := 0.12, em_col := Color.BLACK, em_e := 0.0, rim := 0.16) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH_ARMOR
	m.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	m.set_shader_parameter("albedo_color", col)
	m.set_shader_parameter("metallic_val", metal)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("panel_scale", pscale)
	m.set_shader_parameter("panel_strength", pstr)
	m.set_shader_parameter("rim_strength", rim)
	m.set_shader_parameter("emission_color", em_col)
	m.set_shader_parameter("emission_energy", em_e)
	return m


func _mk_screen_mat(mode_id: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH_SCREEN
	m.set_shader_parameter("screen_mode", mode_id)
	m.set_shader_parameter("alert_level", 0.0)
	m.set_shader_parameter("power_level", 0.45)
	_bridge_screen_mats.append(m)
	return m


func _tao_vat_lieu() -> void:
	# Chuẩn bảng màu nguyên tác S.P.D. Dekaranger (Trắng sứ Anubicium, Xanh Cobalt cảnh sát, Navy đậm, Đen Gunmetal, Bạc Titan)
	_mat_white = _mk_armor_mat(Color(0.92, 0.94, 0.98), 0.26, 0.26, 0.18, 0.11, Color.BLACK, 0.0, 0.18)
	_mat_blue = _mk_armor_mat(Color(0.07, 0.27, 0.72), 0.46, 0.24, 0.20, 0.13, Color.BLACK, 0.0, 0.22)
	_mat_navy = _mk_armor_mat(Color(0.05, 0.11, 0.25), 0.42, 0.32, 0.28, 0.10, Color.BLACK, 0.0, 0.16)
	_mat_dark = _mk_armor_mat(Color(0.11, 0.13, 0.18), 0.68, 0.40, 0.26, 0.09, Color.BLACK, 0.0, 0.14)
	_mat_silver = _mk_armor_mat(Color(0.73, 0.78, 0.85), 0.82, 0.23, 0.30, 0.08, Color.BLACK, 0.0, 0.26)
	_mat_glass = _mk_armor_mat(Color(0.07, 0.56, 0.90), 0.18, 0.06, 0.14, 0.04, Color(0.12, 0.68, 1.0), 0.62, 0.30)
	_mat_siren = _mk_armor_mat(Color(0.98, 0.12, 0.12), 0.12, 0.14, 0.32, 0.02, Color(1.0, 0.16, 0.12), 4.6, 0.12)
	_mat_gold = _mk_armor_mat(Color(0.98, 0.78, 0.16), 0.68, 0.22, 0.26, 0.06, Color(0.98, 0.74, 0.16), 0.42, 0.22)
	_mat_ok_green = _mk_armor_mat(Color(0.16, 0.95, 0.52), 0.15, 0.18, 0.30, 0.02, Color(0.18, 1.0, 0.56), 2.4, 0.10)

	_mat_bridge_strobe = _mk_armor_mat(Color(0.45, 0.06, 0.06), 0.15, 0.14, 0.40, 0.02, Color(1.0, 0.14, 0.10), 0.4, 0.10)
	_mat_pa_led = _mk_armor_mat(Color(0.12, 0.75, 1.0), 0.15, 0.18, 0.35, 0.02, Color(0.14, 0.82, 1.0), 1.8, 0.10)

	_mat_pa_wave = StandardMaterial3D.new()
	_mat_pa_wave.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_pa_wave.albedo_color = Color(1.0, 0.36, 0.18, 0.65)
	_mat_pa_wave.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_pa_wave.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_pa_wave.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_grid = ShaderMaterial.new()
	_mat_grid.shader = SH_GRID
	_mat_grid.set_shader_parameter("charge_level", 0.30)
	_mat_grid.set_shader_parameter("uv_atlas_mul", Vector2(3.0, 2.0))

	_mat_grid_glb = ShaderMaterial.new()
	_mat_grid_glb.shader = SH_GRID
	_mat_grid_glb.set_shader_parameter("charge_level", 0.30)
	_mat_grid_glb.set_shader_parameter("uv_atlas_mul", Vector2(1.0, 1.0))

	_mat_spd_decal = StandardMaterial3D.new()
	_mat_spd_decal.albedo_color = Color(0.98, 0.80, 0.20)
	_mat_spd_decal.metallic = 0.60
	_mat_spd_decal.roughness = 0.22
	_mat_spd_decal.emission_enabled = true
	_mat_spd_decal.emission = Color(0.98, 0.78, 0.18)
	_mat_spd_decal.emission_energy_multiplier = 0.65

	_mat_beam_core = StandardMaterial3D.new()
	_mat_beam_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_beam_core.albedo_color = Color(1.0, 0.98, 0.84, 0.96)
	_mat_beam_core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_beam_core.emission_enabled = true
	_mat_beam_core.emission = Color(1.0, 0.92, 0.55)
	_mat_beam_core.emission_energy_multiplier = 6.0

	_mat_beam_outer = StandardMaterial3D.new()
	_mat_beam_outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_beam_outer.albedo_color = Color(0.18, 0.78, 1.0, 0.38)
	_mat_beam_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_beam_outer.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, cname := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if cname != "":
		mi.name = cname
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, segs := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi


func _add_quad(parent: Node3D, sz: Vector2, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi


func _add_label3d(parent: Node3D, txt: String, pos: Vector3, rot_deg: Vector3, fsize := 96, px := 0.008, col := Color(0.76, 0.94, 1.0), out_col := Color(0.03, 0.08, 0.16)) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.font = FONT_BOLD
	lbl.font_size = fsize
	lbl.pixel_size = px
	lbl.modulate = col
	lbl.outline_size = maxi(6, int(fsize * 0.12))
	lbl.outline_modulate = out_col
	lbl.position = pos
	lbl.rotation_degrees = rot_deg
	parent.add_child(lbl)
	return lbl


func _tao_do_thi_doi_chieu() -> void:
	"""Dựng đại lộ 48m, tòa cao ốc 25 tầng (80m), skyline đô thị & 2 xe cảnh sát SPD (4,5m) chuẩn tỷ lệ 1:1."""
	_city_root = Node3D.new()
	_city_root.name = "CityScaleDiorama"
	_city_root.visible = _show_city
	add_child(_city_root)

	var mat_gnd := StandardMaterial3D.new()
	mat_gnd.albedo_color = Color(0.16, 0.18, 0.21)
	mat_gnd.roughness = 0.88
	var gnd_mi := _add_box(_city_root, Vector3(900.0, 0.4, 900.0), Vector3(0.0, -0.2, 0.0), mat_gnd)
	gnd_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat_road := StandardMaterial3D.new()
	mat_road.albedo_color = Color(0.11, 0.12, 0.14)
	mat_road.roughness = 0.78
	var road_mi := _add_box(_city_root, Vector3(48.0, 0.12, 700.0), Vector3(0.0, 0.02, 0.0), mat_road)
	road_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Pass 6 GPU MultiMesh Batching: collapse 135 road paint boxes -> 2 shadowless MultiMesh draw calls (-670 draw calls!)
	var mat_line := StandardMaterial3D.new()
	mat_line.albedo_color = Color(0.92, 0.84, 0.36)
	mat_line.roughness = 0.6
	var mm_center := MultiMesh.new()
	mm_center.transform_format = MultiMesh.TRANSFORM_3D
	var bm_c := BoxMesh.new(); bm_c.size = Vector3(0.45, 0.14, 5.2); mm_center.mesh = bm_c
	mm_center.instance_count = 45
	for zi in range(-22, 23):
		mm_center.set_instance_transform(zi + 22, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, float(zi) * 12.0)))
	var mmi_c := MultiMeshInstance3D.new(); mmi_c.multimesh = mm_center; mmi_c.material_override = mat_line
	mmi_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mmi_c.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_city_root.add_child(mmi_c)

	var mm_side := MultiMesh.new()
	mm_side.transform_format = MultiMesh.TRANSFORM_3D
	var bm_s := BoxMesh.new(); bm_s.size = Vector3(0.32, 0.14, 12.0); mm_side.mesh = bm_s
	mm_side.instance_count = 90
	var idx_s := 0
	for zi in range(-22, 23):
		mm_side.set_instance_transform(idx_s, Transform3D(Basis.IDENTITY, Vector3(-23.2, 0.04, float(zi) * 12.0))); idx_s += 1
		mm_side.set_instance_transform(idx_s, Transform3D(Basis.IDENTITY, Vector3(23.2, 0.04, float(zi) * 12.0))); idx_s += 1
	var mmi_s := MultiMeshInstance3D.new(); mmi_s.multimesh = mm_side; mmi_s.material_override = _mat_white
	mmi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mmi_s.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_city_root.add_child(mmi_s)

	var mat_bldg := _mk_armor_mat(Color(0.24, 0.30, 0.38), 0.42, 0.24, 0.31, 0.20)
	var mat_bldg2 := _mk_armor_mat(Color(0.30, 0.34, 0.40), 0.32, 0.36, 0.28, 0.18)
	var mat_win := _mk_armor_mat(Color(0.16, 0.42, 0.62), 0.25, 0.12, 0.31, 0.08, Color(0.28, 0.56, 0.80), 0.25)

	# Tòa cao ốc 25 tầng (cao đúng 80,0 m) đặt bên phải đại lộ (X=-68m -> cách sạch cánh tay Dekaranger 45m & DekaBase 88.5m!)
	_add_box(_city_root, Vector3(28.0, 80.0, 28.0), Vector3(-68.0, 40.0, -18.0), mat_bldg)
	_add_box(_city_root, Vector3(28.4, 76.0, 28.4), Vector3(-68.0, 39.5, -18.0), mat_win)
	var lbl_25 := Label3D.new()
	lbl_25.text = "CAO ỐC 25 TẦNG · 80,0 m"
	lbl_25.font = FONT_BOLD
	lbl_25.font_size = 96
	lbl_25.pixel_size = 0.042
	lbl_25.modulate = Color(0.68, 0.88, 1.0)
	lbl_25.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl_25.no_depth_test = false
	lbl_25.position = Vector3(-64.0, 92.0, -14.0)
	_city_root.add_child(lbl_25)

	# Skyline đô thị (16 tòa nhà 48m..102m, mở rộng hành lang phía phải X>=148 để camera orbit/QA 100% không bị che!)
	var towers := [
		Vector4(-56, 58, 34, 24), Vector4(-92, 96, -54, 30), Vector4(-88, 66, 20, 26),
		Vector4(-54, 48, -76, 24), Vector4(-102, 78, -110, 28), Vector4(-58, 72, 92, 26),
		Vector4(148, 62, -24, 26), Vector4(146, 86, 54, 28), Vector4(180, 102, -50, 32),
		Vector4(162, 52, -108, 26), Vector4(148, 70, 104, 28), Vector4(168, 60, -142, 26),
		Vector4(-48, 54, -150, 28), Vector4(56, 68, -162, 28), Vector4(0, 92, -230, 38),
		Vector4(-78, 84, -210, 30),
	]
	for i in towers.size():
		var t: Vector4 = towers[i]
		var m_use := mat_bldg if (i % 2 == 0) else mat_bldg2
		var t_mi := _add_box(_city_root, Vector3(t.w, t.y, t.w), Vector3(t.x, t.y * 0.5, t.z), m_use)
		if Vector2(t.x, t.z).length() > 135.0:
			t_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 2 Xe cảnh sát SPD (4,5 m x 1,9 m) ngay trước đại lộ để tôn tỷ lệ 12.000 tấn
	_patrol_sirens.clear()
	for cx in [-12.0, 14.0]:
		var car := Node3D.new()
		car.position = Vector3(cx, 0.0, -36.0 if cx < 0 else -42.0)
		car.rotation_degrees.y = 18.0 if cx < 0 else -12.0
		_city_root.add_child(car)
		_add_box(car, Vector3(1.9, 0.9, 4.5), Vector3(0.0, 0.65, 0.0), _mat_white)
		_add_box(car, Vector3(1.7, 0.65, 2.2), Vector3(0.0, 1.35, 0.1), _mat_dark)
		_add_box(car, Vector3(1.94, 0.24, 4.1), Vector3(0.0, 0.72, 0.0), _mat_blue)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(1.0, 0.16, 0.16)
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.16, 0.16)
		sm.emission_energy_multiplier = 4.0
		_patrol_sirens.append(sm)
		_add_box(car, Vector3(1.1, 0.22, 0.35), Vector3(0.0, 1.76, 0.0), sm)


func _tao_dekabase() -> void:
	_mecha_root = Node3D.new()
	_mecha_root.name = "DekaBase_Root"
	add_child(_mecha_root)

	# Ưu tiên nạp file Blender `.glb` (nạp thẳng bằng GLTFDocument runtime — không cần mở Editor import!)
	var glb_abs := ProjectSettings.globalize_path(GLB_PATH)
	if FileAccess.file_exists(glb_abs) or FileAccess.file_exists(GLB_PATH) or ResourceLoader.exists(GLB_PATH):
		var inst: Node = null
		if ResourceLoader.exists(GLB_PATH):
			var packed := load(GLB_PATH) as PackedScene
			if packed != null:
				inst = packed.instantiate()
		if inst == null:
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			var ok_glb := false
			if FileAccess.file_exists(glb_abs):
				ok_glb = (doc.append_from_file(glb_abs, state) == OK)
			elif FileAccess.file_exists(GLB_PATH):
				var gb := FileAccess.get_file_as_bytes(GLB_PATH)
				ok_glb = (not gb.is_empty()) and (doc.append_from_buffer(gb, "res://assets/models/", state) == OK)
			if ok_glb:
				inst = doc.generate_scene(state)
		if inst != null and inst is Node3D:
			# Blender xuất mặt trước -Y thành +Z trong glTF (+Y Up); xoay 180° quanh Y để mặt trước nhìn về -Z chuẩn camera Godot!
			(inst as Node3D).rotation_degrees.y = 180.0
			_mecha_root.add_child(inst)
			GlbLoaderUtil.optimize_scene_materials(inst, true, true)
			_glb_robo_node = inst as Node3D
			var rb_head := inst.find_child("SM_Robo_Robo_Head_LOD0", true, false) as Node3D
			if rb_head != null:
				rb_head.position.y += 1.35
			GlbLoaderUtil.build_merged_shadow_proxy(_glb_robo_node, ["SM_Robo_Volcanic_Core_LOD0"])
			_using_glb = true
			_glb_anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_glb_skel = _tim_skeleton(inst)
			_bridge_eye = inst.find_child("Bridge_Eye_Anchor", true, false) as Node3D
			_tao_viewer_lasers()
			print("DEKABASE_BLENDER_GLB_OK: %s (bones=%d, anims=%s)" % [glb_abs, _glb_skel.get_bone_count() if _glb_skel else 0, _glb_anim.get_animation_list() if _glb_anim else []])
			# Nạp thêm mô hình chuyên biệt DekaBase HQ & Crawler qua bộ nhớ đệm VRAM-compressed (`GlbLoaderUtil`)!
			var hq_inst := GlbLoaderUtil.load_glb_scene(GLB_HQ_PATH, true)
			if hq_inst != null:
				hq_inst.visible = false
				_mecha_root.add_child(hq_inst)
				GlbLoaderUtil.build_merged_shadow_proxy(hq_inst)
				_glb_hq_node = hq_inst
				_hq_mid_node = _glb_hq_node.find_child("AR_DekaBase_HQ_MidNoseAtrium_LOD0", true, false) as Node3D
				_hq_dog_node = _glb_hq_node.find_child("AR_DekaBase_HQ_DogHeadRoof_LOD0", true, false) as Node3D
				print("DEKABASE_HQ_GLB_OK: %s" % ProjectSettings.globalize_path(GLB_HQ_PATH))
			var crwl_inst := GlbLoaderUtil.load_glb_scene(GLB_CRAWLER_PATH, true)
			if crwl_inst != null:
				crwl_inst.visible = false
				_mecha_root.add_child(crwl_inst)
				GlbLoaderUtil.build_merged_shadow_proxy(crwl_inst)
				_glb_crawler_node = crwl_inst
				print("DEKABASE_CRAWLER_GLB_OK: %s" % ProjectSettings.globalize_path(GLB_CRAWLER_PATH))
			var dkr_inst := GlbLoaderUtil.load_glb_scene(GLB_DEKARANGER_PATH, true)
			if dkr_inst != null:
				dkr_inst.visible = false
				_mecha_root.add_child(dkr_inst)
				GlbLoaderUtil.build_merged_shadow_proxy(dkr_inst)
				_glb_dkr_node = dkr_inst
				_glb_dkr_anim = GlbLoaderUtil.find_animation_player(dkr_inst)
				if _glb_dkr_anim != null:
					for lp in ["AN_DekaRobo_Idle_Ready", "AN_DekaRobo_Walk", "AN_DekaRobo_Run_Dash", "AN_DekaRobo_Guard"]:
						GlbLoaderUtil.set_anim_loop(_glb_dkr_anim, GlbLoaderUtil.resolve_anim_name(_glb_dkr_anim, lp), true)
				print("DEKARANGER_ROBO_45M_VIEWER_OK: anims=%d" % (_glb_dkr_anim.get_animation_list().size() if _glb_dkr_anim != null else 0))
			_tf_director = TRANSFORM_DIR_SCRIPT.new()
			_tf_director.sfx = _sfx
			_tf_director.sequence_finished.connect(_on_viewer_tf_finished)
			_mecha_root.add_child(_tf_director)
			return

	# === BỘ 14 CỤM RIGID-BODY HARD-SURFACE CHUẨN NGUYÊN TÁC DEKARANGER / S.P.D. ===
	# 1) KHUNG HÔNG PELVIS & KHÓA THẮT LƯNG HUY HIỆU S.P.D.
	_piv_pelvis = Node3D.new(); _piv_pelvis.name = "Bone_Pelvis"
	_mecha_root.add_child(_piv_pelvis)
	_add_box(_piv_pelvis, Vector3(26.2, 9.8, 20.0), Vector3(0.0, 1.0, 0.0), _mat_dark)
	# Tấm giáp váy hông trắng-xanh hai bên & piston bạc
	for side in [-1, 1]:
		_add_box(_piv_pelvis, Vector3(8.2, 8.6, 2.4), Vector3(side * 8.4, 0.6, -10.1), _mat_white)
		_add_box(_piv_pelvis, Vector3(7.4, 2.6, 2.7), Vector3(side * 8.4, -2.0, -10.2), _mat_blue)
		_add_box(_piv_pelvis, Vector3(2.0, 7.6, 15.0), Vector3(side * 13.4, 0.8, 0.0), _mat_white)
		_add_cyl(_piv_pelvis, 1.25, 6.2, Vector3(side * 6.0, 3.8, -6.5), _mat_silver)
	# Khóa thắt lưng Khiên Cảnh Sát S.P.D. vàng đồng + nền navy + chữ SPD
	_add_box(_piv_pelvis, Vector3(8.4, 8.8, 2.6), Vector3(0.0, 1.0, -10.3), _mat_gold)
	_add_box(_piv_pelvis, Vector3(6.8, 7.0, 2.9), Vector3(0.0, 1.0, -10.4), _mat_navy)
	_add_label3d(_piv_pelvis, "SPD", Vector3(0.0, 1.0, -11.95), Vector3(0.0, 180.0, 0.0), 140, 0.022, Color(1.0, 0.86, 0.24), Color(0.04, 0.09, 0.22))

	# 2) THÂN TRÊN (TORSO UPPER) + CỔ ÁO GIÁP COBALT + 2 MẢNG KÍNH XANH NGHIÊNG CÓ KHUNG MULLION
	_piv_torso = Node3D.new(); _piv_torso.name = "Bone_Torso_Upper"
	_piv_pelvis.add_child(_piv_torso)
	_add_box(_piv_torso, Vector3(25.6, 28.0, 20.8), Vector3(0.0, 14.0, 0.6), _mat_white)
	_add_box(_piv_torso, Vector3(26.2, 4.8, 21.8), Vector3(0.0, 25.8, 0.4), _mat_blue)
	_add_box(_piv_torso, Vector3(24.2, 24.8, 6.4), Vector3(0.0, 14.0, 11.8), _mat_white)
	_add_box(_piv_torso, Vector3(18.6, 8.2, 2.0), Vector3(0.0, 22.0, 14.8), _mat_blue)
	# Khe thông gió bạc & 2 đèn còi phụ trên vai cổ ngực
	for side in [-1, 1]:
		_add_box(_piv_torso, Vector3(4.2, 2.0, 1.4), Vector3(side * 7.8, 25.6, -10.4), _mat_silver)
		_add_box(_piv_torso, Vector3(2.8, 1.3, 1.4), Vector3(side * 10.2, 27.6, -10.4), _mat_siren)
		# Hai mảng kính xanh dương nghiêng lớn (đặc trưng nóc Căn Cứ 68m & sườn Pháo Đài Crawler!) có khung trắng + thanh chia bạc
		var wing := Node3D.new()
		wing.position = Vector3(side * 10.2, 22.6, 8.8)
		wing.rotation_degrees = Vector3(-12.0, 0.0, -side * 14.0)
		_piv_torso.add_child(wing)
		_add_box(wing, Vector3(10.0, 21.2, 2.1), Vector3.ZERO, _mat_white)
		_add_box(wing, Vector3(8.5, 19.4, 2.6), Vector3.ZERO, _mat_glass)
		_add_box(wing, Vector3(9.4, 0.55, 2.75), Vector3(0.0, 4.5, 0.0), _mat_silver)
		_add_box(wing, Vector3(9.4, 0.55, 2.75), Vector3(0.0, -4.5, 0.0), _mat_silver)

	# 3) LÕI LƯỚI ĐEN-XANH/VÀNG VOLCANIC BUSTER (60 TRIỆU MÃ LỰC) & CHÙM TIA PLASMA (Hỗ trợ nạp nóng chest_volcanic.glb!)
	var proc_chest := Node3D.new(); proc_chest.name = "Proc_ChestVolcanic"
	_piv_torso.add_child(proc_chest)
	_dang_ky_slot("chest_volcanic", _piv_torso, proc_chest, false)
	_add_box(proc_chest, Vector3(19.6, 18.8, 2.4), Vector3(0.0, 13.6, -9.8), _mat_dark)
	_add_box(proc_chest, Vector3(18.4, 17.4, 1.8), Vector3(0.0, 13.6, -10.2), _mat_silver)
	_add_box(proc_chest, Vector3(17.2, 16.0, 1.4), Vector3(0.0, 13.6, -10.6), _mat_grid)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			_add_box(proc_chest, Vector3(1.6, 1.6, 1.0), Vector3(sx * 8.1, 13.6 + sy * 7.3, -10.8), _mat_gold)

	_beam_mesh_core = _add_cyl(_piv_torso, 3.5, 280.0, Vector3(0.0, 13.6, -151.0), _mat_beam_core, Vector3(90.0, 0.0, 0.0), 20)
	_beam_mesh_outer = _add_cyl(_piv_torso, 7.0, 280.0, Vector3(0.0, 13.6, -151.0), _mat_beam_outer, Vector3(90.0, 0.0, 0.0), 20)
	_beam_muzzle_flare = MeshInstance3D.new()
	var sm_f := SphereMesh.new(); sm_f.radius = 4.6; sm_f.height = 9.2
	_beam_muzzle_flare.mesh = sm_f
	_beam_muzzle_flare.material_override = _mat_beam_core
	_beam_muzzle_flare.position = Vector3(0.0, 13.6, -11.4)
	_beam_muzzle_flare.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_piv_torso.add_child(_beam_muzzle_flare)
	_beam_mesh_core.visible = false
	_beam_mesh_outer.visible = false
	_beam_muzzle_flare.visible = false

	# 4) HAI CÁNH GIÁP NGỰC ĐA TẦNG MỞ BẢN LỀ RA NGOÀI (±10,6 m)
	for side in [-1, 1]:
		var hatch := Node3D.new()
		hatch.position = Vector3(side * 10.6, 13.6, -11.4)
		_piv_torso.add_child(hatch)
		var cx: float = -float(side) * 5.2
		_add_box(hatch, Vector3(10.3, 19.2, 1.8), Vector3(cx, 0.0, 0.0), _mat_white)
		_add_box(hatch, Vector3(9.0, 15.6, 2.2), Vector3(cx, -0.4, -0.1), _mat_blue)
		_add_box(hatch, Vector3(8.0, 2.2, 2.45), Vector3(cx, 6.8, -0.2), _mat_white)
		_add_box(hatch, Vector3(7.4, 1.4, 2.55), Vector3(cx, -5.8, -0.2), _mat_gold)
		_add_box(hatch, Vector3(6.6, 3.2, 2.45), Vector3(cx, 0.8, -0.2), _mat_dark)
		# Trục bản lề bạc bên mép ngoài cánh cửa
		_add_cyl(hatch, 0.72, 17.2, Vector3(-side * 0.2, 0.0, 0.1), _mat_silver, Vector3.ZERO, 12)
		if side < 0:
			_piv_hatch_l = hatch
		else:
			_piv_hatch_r = hatch

	# 5) ĐẦU CHÓ ANUBIAN (DOGGIE KRUGER / DEKAMASTER CREST — Hỗ trợ nạp nóng anubian_crest.glb!)
	_piv_anubian = Node3D.new(); _piv_anubian.name = "Bone_Anubian_Crest"
	_piv_torso.add_child(_piv_anubian)
	var proc_anub := Node3D.new(); proc_anub.name = "Proc_AnubianCrest"
	_piv_anubian.add_child(proc_anub)
	_dang_ky_slot("anubian_crest", _piv_anubian, proc_anub, false)
	_add_box(proc_anub, Vector3(10.8, 9.0, 6.2), Vector3(0.0, 0.2, 0.0), _mat_blue)
	_add_box(proc_anub, Vector3(9.6, 2.8, 4.4), Vector3(0.0, 3.8, -1.6), _mat_white)
	_add_box(proc_anub, Vector3(4.8, 3.6, 5.2), Vector3(0.0, -1.8, -3.8), _mat_silver)
	_add_box(proc_anub, Vector3(2.2, 1.5, 1.2), Vector3(0.0, -0.9, -6.5), _mat_dark)
	_add_box(proc_anub, Vector3(4.0, 1.8, 4.0), Vector3(0.0, -4.1, -2.8), _mat_white)
	# Viên ngọc trán SPD màu xanh kính
	_add_box(proc_anub, Vector3(1.8, 2.2, 1.2), Vector3(0.0, 2.6, -3.4), _mat_glass, Vector3(0.0, 0.0, 45.0))
	for side in [-1, 1]:
		# Tai chó rừng Anubian cao nhọn có viền bạc & đỉnh vàng
		var ear := Node3D.new()
		ear.position = Vector3(side * 4.2, 7.2, 0.2)
		ear.rotation_degrees = Vector3(0.0, 0.0, -side * 11.0)
		proc_anub.add_child(ear)
		_add_box(ear, Vector3(2.5, 8.2, 2.2), Vector3.ZERO, _mat_blue)
		_add_box(ear, Vector3(1.4, 6.4, 2.5), Vector3(0.0, -0.2, -0.1), _mat_silver)
		_add_box(ear, Vector3(1.8, 1.3, 2.4), Vector3(0.0, 3.8, 0.0), _mat_gold)
		# Đôi mắt vàng rực nghiêng góc hung mãnh
		_add_box(proc_anub, Vector3(3.1, 1.3, 1.2), Vector3(side * 2.7, 1.2, -3.2), _mat_gold, Vector3(0.0, 0.0, side * 14.0))

	# 6) ĐẦU CẢNH SÁT CƠ ĐỘNG CHỐNG BẠO ĐỘNG (Hỗ trợ nạp nóng head_robo.glb — vẫn giữ nguyên đèn còi động!)
	_piv_head = Node3D.new(); _piv_head.name = "Bone_Robo_Head"
	_piv_torso.add_child(_piv_head)
	var proc_head := Node3D.new(); proc_head.name = "Proc_HeadRobo"
	_piv_head.add_child(proc_head)
	_dang_ky_slot("head_robo", _piv_head, proc_head, false)
	_add_cyl(proc_head, 4.2, 3.6, Vector3(0.0, 0.4, 0.0), _mat_dark)
	for side in [-1, 1]:
		_add_cyl(proc_head, 0.65, 3.8, Vector3(side * 3.0, 1.0, -1.8), _mat_silver)
	# Vỏ mũ bảo hiểm trắng + mái che mũ cảnh sát + mào giữa xanh Cobalt + huy hiệu vàng trán
	_add_box(proc_head, Vector3(10.6, 9.8, 11.4), Vector3(0.0, 5.8, 0.2), _mat_white)
	_add_box(proc_head, Vector3(10.8, 2.2, 3.8), Vector3(0.0, 8.8, -4.6), _mat_white, Vector3(8.0, 0.0, 0.0))
	_add_box(proc_head, Vector3(5.6, 2.6, 11.2), Vector3(0.0, 11.2, 0.2), _mat_blue)
	_add_box(proc_head, Vector3(2.4, 2.5, 1.4), Vector3(0.0, 9.7, -5.8), _mat_gold)
	# Kính che mắt Visor xanh dương bóng trên nền hốc tối + 2 vạch cảm biến quang học vàng sắc nét
	_add_box(proc_head, Vector3(9.4, 4.0, 1.6), Vector3(0.0, 5.9, -5.1), _mat_dark)
	_add_box(proc_head, Vector3(8.8, 3.2, 1.4), Vector3(0.0, 5.9, -5.55), _mat_glass)
	for side in [-1, 1]:
		_add_box(proc_head, Vector3(2.3, 0.72, 0.30), Vector3(side * 2.1, 5.95, -6.28), _mat_gold, Vector3(0.0, 0.0, side * 7.0))
		_add_box(proc_head, Vector3(2.2, 4.6, 4.4), Vector3(side * 4.5, 3.2, -3.6), _mat_white)
	# Mặt nạ miệng bạc chống bạo động + 2 khe thông hơi đen + giáp cằm đỏ biểu tượng Sentai
	_add_box(proc_head, Vector3(5.8, 3.2, 2.0), Vector3(0.0, 2.8, -5.1), _mat_silver)
	_add_box(proc_head, Vector3(4.2, 0.36, 0.35), Vector3(0.0, 3.3, -6.15), _mat_dark)
	_add_box(proc_head, Vector3(4.2, 0.36, 0.35), Vector3(0.0, 2.45, -6.15), _mat_dark)
	_add_box(proc_head, Vector3(2.8, 1.3, 1.6), Vector3(0.0, 1.2, -5.35), _mat_siren)
	# 2 Cụm Đèn Còi Đỏ Patolamp tròn bọc nắp bạc hai bên tai
	for side in [-1, 1]:
		_add_box(proc_head, Vector3(1.6, 5.2, 4.6), Vector3(side * 5.9, 6.0, -0.2), _mat_dark)
		_add_cyl(proc_head, 1.35, 5.0, Vector3(side * 6.75, 6.0, -0.4), _mat_siren, Vector3.ZERO, 16)
		_add_cyl(proc_head, 1.48, 0.65, Vector3(side * 6.75, 8.7, -0.4), _mat_silver, Vector3.ZERO, 16)
		_add_cyl(proc_head, 1.48, 0.65, Vector3(side * 6.75, 3.3, -0.4), _mat_silver, Vector3.ZERO, 16)
	_siren_light_l = OmniLight3D.new(); _siren_light_l.light_color = Color(1.0, 0.16, 0.12); _siren_light_l.omni_range = 36.0; _siren_light_l.light_energy = 6.0; _siren_light_l.position = Vector3(-8.6, 6.0, -1.0); _piv_head.add_child(_siren_light_l)
	_siren_light_r = OmniLight3D.new(); _siren_light_r.light_color = Color(1.0, 0.16, 0.12); _siren_light_r.omni_range = 36.0; _siren_light_r.light_energy = 6.0; _siren_light_r.position = Vector3(8.6, 6.0, -1.0); _piv_head.add_child(_siren_light_r)

	# 7) HAI VAI VUÔNG PHÁO ĐÀI S.P.D. + TAY CHỐNG BẠO ĐỘNG + 5 NÒNG FINGER MISSILES (Hỗ trợ nạp nóng shoulder_arm_l.glb & tự lật đối xứng không ngược chữ SPD!)
	for side in [-1, 1]:
		var sh := Node3D.new()
		_piv_torso.add_child(sh)
		var proc_sh := Node3D.new(); proc_sh.name = "Proc_Shoulder"
		sh.add_child(proc_sh)
		# Trục khớp vai bạc-đen nối khít vào thân ngực (không hở khe!)
		_add_box(proc_sh, Vector3(5.2, 7.6, 8.4), Vector3(-side * 5.6, 0.0, 0.0), _mat_dark)
		_add_cyl(proc_sh, 3.1, 6.2, Vector3(-side * 5.4, 0.0, 0.0), _mat_silver, Vector3(0.0, 0.0, 90.0), 14)
		# Vai giáp pháo đài Trắng - Cobalt - Đèn còi nóc đỏ - Bảng khung SPD
		_add_box(proc_sh, Vector3(10.8, 15.6, 15.4), Vector3(0.0, 0.0, 0.0), _mat_white)
		_add_box(proc_sh, Vector3(11.2, 6.4, 15.8), Vector3(0.0, 5.0, 0.0), _mat_blue)
		_add_box(proc_sh, Vector3(6.6, 5.0, 1.2), Vector3(0.0, -2.4, -7.6), _mat_dark)
		_add_box(proc_sh, Vector3(4.0, 1.5, 7.0), Vector3(0.0, 8.8, -1.2), _mat_siren)
		_add_box(proc_sh, Vector3(0.9, 6.8, 11.4), Vector3(side * 5.5, 0.0, 0.0), _mat_gold)
		_add_box(proc_sh, Vector3(1.1, 5.8, 10.4), Vector3(side * 5.6, 0.0, 0.0), _mat_navy)
		# Chữ SPD tách riêng khỏi cụm lưới lật đối xứng để không bao giờ bị ngược chữ khi nạp AI 3D!
		_add_label3d(sh, "SPD", Vector3(side * 6.45, 0.0, 0.0), Vector3(0.0, side * 90.0, 0.0), 180, 0.025, Color(1.0, 0.86, 0.24), Color(0.04, 0.09, 0.22))

		var arm := Node3D.new()
		sh.add_child(arm)
		var proc_arm := Node3D.new(); proc_arm.name = "Proc_Arm"
		arm.add_child(proc_arm)
		_add_box(proc_arm, Vector3(7.2, 13.5, 8.4), Vector3(0.0, -14.2, 0.0), _mat_dark)
		_add_box(proc_arm, Vector3(7.8, 2.2, 8.8), Vector3(0.0, -14.2, 0.0), _mat_silver)
		_add_box(proc_arm, Vector3(9.0, 15.4, 10.2), Vector3(0.0, -28.0, -0.4), _mat_white)
		_add_box(proc_arm, Vector3(2.0, 13.0, 8.8), Vector3(side * 4.8, -28.0, -0.4), _mat_blue)
		_add_box(proc_arm, Vector3(9.4, 1.4, 10.5), Vector3(0.0, -33.6, -0.4), _mat_gold)
		_add_box(proc_arm, Vector3(7.6, 2.0, 8.2), Vector3(0.0, -35.8, -0.4), _mat_silver)
		_add_box(proc_arm, Vector3(6.8, 6.2, 7.2), Vector3(0.0, -39.2, -0.4), _mat_dark)
		# Ngón cái cơ khí + 5 nòng Finger Missiles bọc bạc đầu đạn đỏ
		_add_box(proc_arm, Vector3(1.8, 3.4, 2.2), Vector3(-side * 3.8, -39.6, -2.0), _mat_silver, Vector3(0.0, 0.0, side * 18.0))
		for fi in 5:
			var fx := (fi - 2.0) * 1.25
			_add_cyl(proc_arm, 0.44, 3.2, Vector3(fx, -43.2, -1.4), _mat_silver, Vector3.ZERO, 12)
			_add_cyl(proc_arm, 0.34, 0.65, Vector3(fx, -45.0, -1.4), _mat_siren, Vector3.ZERO, 12)

		_dang_ky_slot("shoulder_arm_l", sh, proc_sh, side > 0)
		_dang_ky_slot("shoulder_arm_l", arm, proc_arm, side > 0, true)

		if side < 0:
			_piv_sh_l = sh
			_piv_arm_l = arm
		else:
			_piv_sh_r = sh
			_piv_arm_r = arm

	# 8) ĐÔI CHÂN TRỤ HỘP PHÁO ĐÀI + CỬA HẦM PHÓNG BAY 01/02 + 10 BÁNH XÍCH BẠC + PHÁO KNEE BRACE BEAMS 2 NÒNG
	for side in [-1, 1]:
		var leg := Node3D.new()
		_piv_pelvis.add_child(leg)
		# Đùi trắng + giáp gối xanh Cobalt + đèn báo đỏ đầu gối
		_add_box(leg, Vector3(13.6, 17.6, 17.2), Vector3(0.0, -8.5, 0.0), _mat_white)
		_add_box(leg, Vector3(11.4, 6.0, 3.0), Vector3(0.0, -16.8, -10.8), _mat_blue)
		_add_box(leg, Vector3(3.6, 1.2, 1.4), Vector3(0.0, -14.2, -11.9), _mat_siren)
		# Thân trụ hộp siêu đầm + tấm giáp xanh ống chân
		_add_box(leg, Vector3(15.4, 25.0, 23.2), Vector3(0.0, -28.6, 0.0), _mat_white)
		_add_box(leg, Vector3(12.6, 9.6, 2.2), Vector3(0.0, -23.0, -11.5), _mat_blue)
		# Cửa hầm phóng DekaMachine / PatWings (BAY 01 / BAY 02) khung bạc + thanh sọc ngang + đèn xanh sẵn sàng
		_add_box(leg, Vector3(11.2, 11.4, 1.8), Vector3(0.0, -35.2, -11.5), _mat_silver)
		_add_box(leg, Vector3(9.6, 9.8, 2.1), Vector3(0.0, -35.2, -11.6), _mat_dark)
		for ri in 3:
			_add_box(leg, Vector3(9.2, 0.45, 2.25), Vector3(0.0, -32.4 - ri * 2.6, -11.65), _mat_silver)
		_add_box(leg, Vector3(11.4, 1.3, 2.2), Vector3(0.0, -29.2, -11.6), _mat_gold)
		_add_box(leg, Vector3(1.1, 0.7, 0.8), Vector3(side * 4.4, -29.2, -12.5), _mat_ok_green)
		_add_label3d(leg, "01" if side < 0 else "02", Vector3(0.0, -23.0, -12.75), Vector3(0.0, 180.0, 0.0), 160, 0.025, Color(1.0, 0.88, 0.28), Color(0.04, 0.10, 0.24))
		# Bàn chân pháo đài đế đen + mũi giày xanh Cobalt + cản bạc (tiếp đất vững chãi Y = -42m -> world 0!)
		_add_box(leg, Vector3(16.2, 2.8, 25.4), Vector3(0.0, -40.6, -0.8), _mat_dark)
		_add_box(leg, Vector3(13.2, 2.4, 4.6), Vector3(0.0, -40.8, -12.4), _mat_blue)
		_add_box(leg, Vector3(11.0, 1.1, 1.2), Vector3(0.0, -41.0, -14.8), _mat_silver)
		# Hệ bánh xích Crawler & 5 cặp trục bánh lăn mâm bạc mặt sau (+Z) (Hỗ trợ nạp nóng crawler_treads.glb!)
		var proc_tr := Node3D.new(); proc_tr.name = "Proc_CrawlerTreads"
		leg.add_child(proc_tr)
		_dang_ky_slot("crawler_treads", leg, proc_tr, side > 0)
		_add_box(proc_tr, Vector3(11.6, 24.4, 5.4), Vector3(0.0, -29.0, 11.8), _mat_dark)
		for wi in 5:
			var wy := -19.5 - wi * 4.8
			_add_cyl(proc_tr, 2.2, 12.4, Vector3(0.0, wy, 13.6), _mat_dark, Vector3(0.0, 0.0, 90.0), 16)
			_add_cyl(proc_tr, 1.15, 13.0, Vector3(0.0, wy, 13.6), _mat_silver, Vector3(0.0, 0.0, 90.0), 14)

		# Cụm pháo nòng đôi Crawler Beam / Knee Brace Beam gắn ngoài đầu gối (Hỗ trợ nạp nóng knee_cannon.glb!)
		var can := Node3D.new()
		can.position = Vector3(side * 8.6, -18.0, -1.0)
		leg.add_child(can)
		var proc_can := Node3D.new(); proc_can.name = "Proc_KneeCannon"
		can.add_child(proc_can)
		_dang_ky_slot("knee_cannon", can, proc_can, side > 0)
		_add_box(proc_can, Vector3(5.2, 7.6, 12.8), Vector3(0.0, 0.0, 0.0), _mat_dark)
		_add_box(proc_can, Vector3(5.6, 4.4, 8.2), Vector3(0.0, 0.0, 0.4), _mat_blue)
		_add_box(proc_can, Vector3(5.7, 1.0, 2.0), Vector3(0.0, 2.6, -4.2), _mat_gold)
		for by in [-1.45, 1.45]:
			_add_cyl(proc_can, 0.92, 12.4, Vector3(0.0, by, -10.6), _mat_silver, Vector3(90.0, 0.0, 0.0), 14)
			_add_cyl(proc_can, 1.05, 1.2, Vector3(0.0, by, -15.8), _mat_dark, Vector3(90.0, 0.0, 0.0), 14)
			_add_cyl(proc_can, 0.78, 0.7, Vector3(0.0, by, -16.8), _mat_glass, Vector3(90.0, 0.0, 0.0), 14)

		if side < 0:
			_piv_leg_l = leg
			_piv_cannon_l = can
		else:
			_piv_leg_r = leg
			_piv_cannon_r = can

	_bridge_eye = Node3D.new()
	_bridge_eye.name = "Bridge_Eye_Anchor"
	_bridge_eye.position = Vector3(0.0, 22.0, -12.6)
	_piv_torso.add_child(_bridge_eye)


func _dang_ky_slot(slot_id: String, anchor: Node3D, proc_node: Node3D, mirror_x: bool, proc_only := false) -> void:
	if not _slot_proc_nodes.has(slot_id):
		_slot_proc_nodes[slot_id] = []
		_slot_anchors[slot_id] = []
		_slot_ai_nodes[slot_id] = []
	_slot_proc_nodes[slot_id].append(proc_node)
	if not proc_only:
		_slot_anchors[slot_id].append({"anchor": anchor, "mirror_x": mirror_x})


func _tinh_aabb_de_quy(node: Node, rel_xf: Transform3D) -> AABB:
	var has_box := false
	var acc := AABB()
	var cur_xf := rel_xf
	if node is Node3D:
		cur_xf = rel_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var b := cur_xf * mi.mesh.get_aabb()
			acc = b if not has_box else acc.merge(b)
			has_box = true
	for c in node.get_children():
		var cb := _tinh_aabb_de_quy(c, cur_xf)
		if cb.size != Vector3.ZERO:
			acc = cb if not has_box else acc.merge(cb)
			has_box = true
	return acc


func _nap_cac_cum_ai_glb() -> void:
	"""Tự động quét thư mục `assets/models/parts/*.glb` (từ Tripo / Meshy / Rodin) bằng GLTFDocument runtime (không cần mở Editor .import) và tự chuẩn hóa AABB khớp khít khớp xương!"""
	if _using_glb:
		return
	# Xóa cụm AI cũ nếu bấm [U] nạp lại
	for k in _slot_ai_nodes.keys():
		for n in _slot_ai_nodes[k]:
			if is_instance_valid(n):
				n.queue_free()
		_slot_ai_nodes[k] = []
	for k in _slot_proc_nodes.keys():
		for pn in _slot_proc_nodes[k]:
			if is_instance_valid(pn):
				(pn as Node3D).visible = true
	_loaded_ai_parts.clear()

	var cfg: Dictionary = {}
	var cfg_abs := ProjectSettings.globalize_path(PARTS_CFG_PATH)
	if FileAccess.file_exists(cfg_abs):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(cfg_abs))
		if parsed is Dictionary:
			cfg = parsed

	var blockout_fallback := {
		"head_robo": "res://ai_3d_pipeline/blockouts/cluster_01a_head_robo.glb",
		"anubian_crest": "res://ai_3d_pipeline/blockouts/cluster_01b_anubian_crest.glb",
		"chest_volcanic": "res://ai_3d_pipeline/blockouts/cluster_02_chest_core.glb",
		"shoulder_arm_l": "res://ai_3d_pipeline/blockouts/cluster_03_shoulder_arm_l.glb",
		"knee_cannon": "res://ai_3d_pipeline/blockouts/cluster_04a_knee_cannon.glb",
		"crawler_treads": "res://ai_3d_pipeline/blockouts/cluster_04b_crawler_treads.glb",
	}

	for slot_id in _slot_anchors.keys():
		var scfg: Dictionary = cfg.get(slot_id, {})
		var fname := str(scfg.get("file", "%s.glb" % slot_id))
		var abs_path := ProjectSettings.globalize_path("%s/%s" % [PARTS_DIR, fname])
		if not FileAccess.file_exists(abs_path):
			if _test_hotswap_blockout and blockout_fallback.has(slot_id):
				abs_path = ProjectSettings.globalize_path(str(blockout_fallback[slot_id]))
			else:
				continue
		if not FileAccess.file_exists(abs_path):
			continue

		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(abs_path, state) != OK:
			push_warning("DekaBase HotSwap: Không đọc được GLB %s" % abs_path)
			continue
		var template := doc.generate_scene(state)
		if template == null or not (template is Node3D):
			continue

		var t_arr: Array = scfg.get("target_size", [10.0, 10.0, 10.0])
		var target_sz := Vector3(float(t_arr[0]), float(t_arr[1]), float(t_arr[2]))
		var o_arr: Array = scfg.get("anchor_offset", [0.0, 0.0, 0.0])
		var anchor_off := Vector3(float(o_arr[0]), float(o_arr[1]), float(o_arr[2]))
		var r_arr: Array = scfg.get("rot_deg", [0.0, 0.0, 0.0])
		var rot_d := Vector3(float(r_arr[0]), float(r_arr[1]), float(r_arr[2]))
		var auto_fit := bool(scfg.get("auto_fit", true))
		var fit_mode := str(scfg.get("fit_mode", "center"))
		var scale_mul := float(scfg.get("scale_mul", 1.0))
		var ov_sh := bool(scfg.get("override_shader", false))

		# Tính AABB gốc để tự căn tỷ lệ chuẩn mét 1:1 dù AI xuất chuẩn 1m hay chuẩn mét!
		var raw_box := _tinh_aabb_de_quy(template, Transform3D.IDENTITY)
		var uni_scale := scale_mul
		if auto_fit and raw_box.size.x > 0.001 and raw_box.size.y > 0.001 and raw_box.size.z > 0.001:
			var sx := target_sz.x / raw_box.size.x
			var sy := target_sz.y / raw_box.size.y
			var sz := target_sz.z / raw_box.size.z
			uni_scale = minf(sx, minf(sy, sz)) * scale_mul
		var center_raw := raw_box.position + raw_box.size * 0.5
		var pivot_raw := center_raw
		if fit_mode == "bottom":
			pivot_raw = Vector3(center_raw.x, raw_box.position.y, center_raw.z)
		elif fit_mode == "top":
			pivot_raw = Vector3(center_raw.x, raw_box.position.y + raw_box.size.y, center_raw.z)

		var anchors: Array = _slot_anchors[slot_id]
		for i in anchors.size():
			var info: Dictionary = anchors[i]
			var anc: Node3D = info["anchor"]
			var mir: bool = bool(info["mirror_x"])
			var inst := template if i == 0 else template.duplicate()
			if ov_sh or _test_hotswap_blockout:
				_gan_shader_cho_glb(inst)
			var wrap := Node3D.new()
			wrap.name = "AI3D_%s_%d" % [slot_id, i]
			wrap.position = Vector3(-anchor_off.x if mir else anchor_off.x, anchor_off.y, anchor_off.z)
			wrap.rotation_degrees = Vector3(rot_d.x, -rot_d.y if mir else rot_d.y, -rot_d.z if mir else rot_d.z)
			wrap.scale = Vector3(-uni_scale if mir else uni_scale, uni_scale, uni_scale)
			(inst as Node3D).position = -pivot_raw
			wrap.add_child(inst)
			anc.add_child(wrap)
			_slot_ai_nodes[slot_id].append(wrap)

		for pn in _slot_proc_nodes[slot_id]:
			if is_instance_valid(pn):
				(pn as Node3D).visible = false
		_loaded_ai_parts.append(slot_id)
		print("DEKABASE_AI_PART_OK: %s <- %s (scale=%.3f)" % [slot_id, abs_path, uni_scale])


func _gan_shader_cho_glb(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si)
				if sm == null:
					continue
				match sm.resource_name:
					"Mat_Anubicium_White": mi.set_surface_override_material(si, _mat_white)
					"Mat_Anubicium_Blue": mi.set_surface_override_material(si, _mat_blue)
					"Mat_Anubicium_Dark": mi.set_surface_override_material(si, _mat_dark)
					"Mat_Anubicium_Silver": mi.set_surface_override_material(si, _mat_silver)
					"Mat_Glass_Blue": mi.set_surface_override_material(si, _mat_glass)
					"Mat_Siren_Red": mi.set_surface_override_material(si, _mat_siren)
					"Mat_Chest_Grid": mi.set_surface_override_material(si, _mat_grid_glb)
					"Mat_Decal_SPD": mi.set_surface_override_material(si, _mat_spd_decal)
	for c in node.get_children():
		_gan_shader_cho_glb(c)


func _them_ghe_si_quan(parent: Node3D, pos: Vector3, yaw_deg: float, is_commander := false) -> void:
	"""Dựng ghế điều khiển phong cách DekaRoom (khung ống bạc, nệm đen, vỏ lưng xanh-trắng chuẩn đài chỉ huy)."""
	var ch := Node3D.new()
	ch.position = pos
	ch.rotation_degrees.y = yaw_deg
	parent.add_child(ch)
	var sc := 0.98 if is_commander else 0.92
	# Chân xoay thép bạc
	_add_cyl(ch, 0.34 * sc, 0.06, Vector3(0.0, 0.03, 0.0), _mat_silver, Vector3.ZERO, 14)
	_add_cyl(ch, 0.10 * sc, 0.42 * sc, Vector3(0.0, 0.24 * sc, 0.0), _mat_silver, Vector3.ZERO, 12)
	# Đệm ngồi + tay vịn Cobalt
	_add_box(ch, Vector3(0.66 * sc, 0.12 * sc, 0.58 * sc), Vector3(0.0, 0.46 * sc, -0.02), _mat_dark)
	for sx in [-1, 1]:
		_add_box(ch, Vector3(0.09 * sc, 0.22 * sc, 0.46 * sc), Vector3(sx * 0.36 * sc, 0.59 * sc, 0.0), _mat_blue)
		_add_box(ch, Vector3(0.11 * sc, 0.05 * sc, 0.48 * sc), Vector3(sx * 0.36 * sc, 0.70 * sc, 0.0), _mat_silver)
	# Tựa lưng vỏ cứng trắng + đỉnh tựa đầu Cobalt thấp gọn + huy hiệu SPD mặt sau (tạo khung tiền cảnh chuẩn, không chắn màn hình!)
	var back_h := 0.62 * sc if is_commander else 0.60 * sc
	_add_box(ch, Vector3(0.62 * sc, back_h, 0.12 * sc), Vector3(0.0, 0.46 * sc + back_h * 0.5, 0.25 * sc), _mat_white, Vector3(8.0, 0.0, 0.0))
	_add_box(ch, Vector3(0.52 * sc, 0.18 * sc, 0.14 * sc), Vector3(0.0, 0.46 * sc + back_h + 0.05 * sc, 0.29 * sc), _mat_blue, Vector3(8.0, 0.0, 0.0))
	if is_commander:
		_add_box(ch, Vector3(0.32, 0.14, 0.04), Vector3(0.0, 0.46 * sc + back_h * 0.60, 0.34 * sc), _mat_gold, Vector3(8.0, 0.0, 0.0))
		_add_label3d(ch, "S.P.D.", Vector3(0.0, 0.46 * sc + back_h * 0.60, 0.37 * sc), Vector3(-8.0, 0.0, 0.0), 48, 0.0022, Color(0.06, 0.12, 0.26), Color(1.0, 0.84, 0.24))


func _them_cum_loa_so_tan(parent: Node3D, pos: Vector3, rot_deg: Vector3) -> void:
	"""Dựng cụm Loa Phát Thanh Sơ Tán S.P.D. (vỏ tối, 4 lá lưới loa bạc, đèn LED trạng thái & 2 vòng sóng âm khi báo động!)."""
	var spk := Node3D.new()
	spk.position = pos
	spk.rotation_degrees = rot_deg
	parent.add_child(spk)
	_add_box(spk, Vector3(0.76, 0.44, 0.34), Vector3.ZERO, _mat_dark)
	_add_box(spk, Vector3(0.80, 0.06, 0.38), Vector3(0.0, 0.23, 0.0), _mat_white)
	_add_box(spk, Vector3(0.80, 0.06, 0.38), Vector3(0.0, -0.23, 0.0), _mat_blue)
	# 4 thanh lưới tản âm bạc mặt trước (+Z hướng vào giữa phòng!)
	for li in 4:
		_add_box(spk, Vector3(0.62, 0.035, 0.04), Vector3(0.0, -0.11 + li * 0.075, 0.18), _mat_silver)
	# Thanh LED trạng thái phát thanh
	_add_box(spk, Vector3(0.56, 0.055, 0.05), Vector3(0.0, 0.16, 0.18), _mat_pa_led)
	# Hai vòng sóng âm thanh phát sáng (chỉ bật khi đang phát Lệnh Sơ Tán / Biến hình!)
	var wgroup := Node3D.new()
	wgroup.position = Vector3(0.0, 0.0, 0.28)
	wgroup.visible = false
	spk.add_child(wgroup)
	for wi in 2:
		var r := 0.24 + wi * 0.16
		_add_box(wgroup, Vector3(r * 2.2, 0.035, 0.02), Vector3(0.0, r * 0.55, wi * 0.18), _mat_pa_wave)
		_add_box(wgroup, Vector3(r * 2.2, 0.035, 0.02), Vector3(0.0, -r * 0.55, wi * 0.18), _mat_pa_wave)
	_pa_wave_nodes.append(wgroup)


func _tao_camera_va_phong_chi_huy() -> void:
	_cam = Camera3D.new()
	_cam.fov = 52.0
	_cam.near = 0.12
	_cam.far = 2500.0
	_cam.current = true
	add_child(_cam)

	# === KIẾN TRÚC 3D PHÒNG CHỈ HUY TRUNG TÂM DEKABASE (DEKAROOM / WARSHIP COMMAND BRIDGE — 10,8m × 7,4m × 4,35m) ===
	_bridge_room = Node3D.new()
	_bridge_room.name = "DekaBase_CommandRoom_Bridge"
	_bridge_room.visible = false
	add_child(_bridge_room)
	_bridge_screen_mats.clear()
	_pa_wave_nodes.clear()
	_lbl_wall_evac.clear()

	# 1) Sàn boong thép công nghiệp & dải đèn dẫn lối màu xanh dương SPD
	_add_box(_bridge_room, Vector3(10.8, 0.24, 7.6), Vector3(0.0, -0.12, -0.65), _mat_dark)
	_add_box(_bridge_room, Vector3(4.6, 0.03, 5.2), Vector3(0.0, 0.015, -1.6), _mat_navy)
	for sx in [-1, 1]:
		_add_box(_bridge_room, Vector3(0.08, 0.035, 4.8), Vector3(sx * 1.45, 0.018, -1.7), _mat_glass)
		_add_box(_bridge_room, Vector3(0.06, 0.035, 4.4), Vector3(sx * 2.35, 0.018, -1.5), _mat_silver)

	# 2) Bục Chỉ Huy Trung Tâm nâng cao (Commander's Dais — nơi đặt ghế Chỉ Huy Trưởng Doggie Kruger!)
	_add_box(_bridge_room, Vector3(4.2, 0.22, 2.8), Vector3(0.0, 0.11, 0.95), _mat_navy)
	_add_box(_bridge_room, Vector3(4.24, 0.045, 0.06), Vector3(0.0, 0.22, -0.45), _mat_gold)
	_add_box(_bridge_room, Vector3(3.4, 0.20, 2.3), Vector3(0.0, 0.32, 1.05), _mat_dark)
	_add_box(_bridge_room, Vector3(3.44, 0.04, 0.06), Vector3(0.0, 0.42, -0.10), _mat_glass)
	# Lan can an toàn inox bạc hai bên bục chỉ huy
	for sx in [-1, 1]:
		_add_cyl(_bridge_room, 0.035, 0.90, Vector3(sx * 1.62, 0.87, 0.08), _mat_silver, Vector3.ZERO, 10)
		_add_cyl(_bridge_room, 0.035, 0.90, Vector3(sx * 1.62, 0.87, 1.92), _mat_silver, Vector3.ZERO, 10)
		_add_box(_bridge_room, Vector3(0.06, 0.055, 1.92), Vector3(sx * 1.62, 1.32, 1.00), _mat_silver)
		_add_box(_bridge_room, Vector3(0.045, 0.04, 1.92), Vector3(sx * 1.62, 0.92, 1.00), _mat_blue)

	# Bục màn hình điều khiển trung tâm của Chỉ Huy Trưởng (Command Lectern, đặt tại Z = -0.02, nghiêng +20° về phía Chỉ Huy!)
	_add_box(_bridge_room, Vector3(0.92, 0.88, 0.44), Vector3(0.0, 0.86, 0.02), _mat_white)
	_add_box(_bridge_room, Vector3(0.38, 0.84, 0.48), Vector3(0.0, 0.86, 0.02), _mat_blue)
	_add_box(_bridge_room, Vector3(1.42, 0.14, 0.58), Vector3(0.0, 1.32, -0.02), _mat_dark, Vector3(20.0, 0.0, 0.0))
	_add_quad(_bridge_room, Vector2(0.72, 0.38), Vector3(-0.08, 1.408, -0.04), _mk_screen_mat(3), Vector3(-70.0, 0.0, 0.0))
	# Nút đỏ kích hoạt Biến hình / Sơ tán khẩn cấp có vòng bảo vệ vàng trên bục Chỉ Huy
	_add_cyl(_bridge_room, 0.095, 0.05, Vector3(0.46, 1.385, 0.04), _mat_gold, Vector3(20.0, 0.0, 0.0), 14)
	_add_cyl(_bridge_room, 0.065, 0.075, Vector3(0.46, 1.405, 0.04), _mat_siren, Vector3(20.0, 0.0, 0.0), 14)
	# Ghế Chỉ Huy Trưởng lưng gọn (đặt tại Z = +1.05 trên bục Y = 0.42 -> đỉnh tựa đầu Y = 1.66m, tạo tiền cảnh đẹp dưới tầm mắt Góc 1!)
	_them_ghe_si_quan(_bridge_room, Vector3(0.0, 0.42, 1.05), 0.0, true)

	# 3) Bàn Điều Khiển Đài Lái Chính (Forward Main Helm Console, Z = -3.32, rộng 5,0 m, nghiêng +16° hướng mặt bàn về phía phi công!)
	_add_box(_bridge_room, Vector3(5.0, 0.82, 0.92), Vector3(0.0, 0.41, -3.36), _mat_white)
	_add_box(_bridge_room, Vector3(4.8, 0.16, 0.96), Vector3(0.0, 0.68, -3.34), _mat_blue)
	_add_box(_bridge_room, Vector3(5.1, 0.22, 1.06), Vector3(0.0, 0.92, -3.26), _mat_dark, Vector3(16.0, 0.0, 0.0))
	_add_box(_bridge_room, Vector3(4.9, 0.05, 0.05), Vector3(0.0, 0.80, -2.72), _mat_silver)

	# 3 Màn hình hiển thị chiến thuật góc nghiêng (nằm nổi rõ trên mặt bàn Đài Lái, không cắt xuyên!)
	# - Giữa: Radar & Đô thị 1:1
	_add_box(_bridge_room, Vector3(1.52, 0.62, 0.08), Vector3(0.0, 1.24, -3.60), _mat_navy, Vector3(-24.0, 0.0, 0.0))
	_add_quad(_bridge_room, Vector2(1.42, 0.54), Vector3(0.0, 1.255, -3.55), _mk_screen_mat(0), Vector3(-24.0, 0.0, 0.0))
	_add_label3d(_bridge_room, "RADAR CHIẾN THUẬT · S.P.D.", Vector3(0.0, 1.56, -3.68), Vector3(-24.0, 0.0, 0.0), 42, 0.0024, Color(0.55, 0.90, 1.0))
	# - Trái: Lò phản ứng 12.000 tấn & Biến hình
	_add_box(_bridge_room, Vector3(1.16, 0.56, 0.08), Vector3(-1.44, 1.22, -3.44), _mat_navy, Vector3(-24.0, 16.0, 0.0))
	_add_quad(_bridge_room, Vector2(1.06, 0.48), Vector3(-1.42, 1.235, -3.39), _mk_screen_mat(1), Vector3(-24.0, 16.0, 0.0))
	_add_label3d(_bridge_room, "LÒ PHẢN ỨNG · 12.000 TẤN", Vector3(-1.44, 1.52, -3.52), Vector3(-24.0, 16.0, 0.0), 40, 0.0022, Color(1.0, 0.86, 0.34))
	# - Phải: Hệ thống Vũ khí & Sóng Loa Sơ Tán
	_add_box(_bridge_room, Vector3(1.16, 0.56, 0.08), Vector3(1.44, 1.22, -3.44), _mat_navy, Vector3(-24.0, -16.0, 0.0))
	_add_quad(_bridge_room, Vector2(1.06, 0.48), Vector3(1.42, 1.235, -3.39), _mk_screen_mat(2), Vector3(-24.0, -16.0, 0.0))
	_add_label3d(_bridge_room, "VŨ KHÍ & LOA SƠ TÁN PA", Vector3(1.44, 1.52, -3.52), Vector3(-24.0, -16.0, 0.0), 40, 0.0022, Color(0.42, 0.96, 0.68))

	# Đôi Cần Gạt Điều Khiển Tàu Chiến (Battleship Dual Throttle Levers) + Bàn phím phát sáng lộ rõ trên mặt bàn nghiêng +16°!
	for sx in [-1, 1]:
		_add_box(_bridge_room, Vector3(0.24, 0.07, 0.34), Vector3(sx * 0.58, 0.98, -2.98), _mat_silver, Vector3(16.0, 0.0, 0.0))
		_add_box(_bridge_room, Vector3(0.05, 0.28, 0.05), Vector3(sx * 0.58, 1.13, -3.02), _mat_silver, Vector3(-16.0, 0.0, 0.0))
		_add_box(_bridge_room, Vector3(0.28, 0.065, 0.085), Vector3(sx * 0.58, 1.25, -3.06), _mat_dark)
		_add_box(_bridge_room, Vector3(0.18, 0.03, 0.095), Vector3(sx * 0.58, 1.28, -3.06), _mat_gold if sx < 0 else _mat_siren)
	# Dải phím cảm ứng phát sáng (xanh kính · vàng · xanh lục) nổi gọn trên mặt bàn nghiêng +16°
	_add_box(_bridge_room, Vector3(0.68, 0.032, 0.24), Vector3(0.0, 0.965, -2.96), _mat_glass, Vector3(16.0, 0.0, 0.0))
	_add_box(_bridge_room, Vector3(0.62, 0.032, 0.22), Vector3(-1.32, 0.965, -2.94), _mat_gold, Vector3(16.0, 0.0, 0.0))
	_add_box(_bridge_room, Vector3(0.62, 0.032, 0.22), Vector3(1.32, 0.965, -2.94), _mat_ok_green, Vector3(16.0, 0.0, 0.0))

	# 4) Hai Trạm Sĩ Quan Cánh Trái & Phải uốn vòng cung kiểu DekaRoom + 2 Ghế sĩ quan
	for sx in [-1, 1]:
		var wing_c := Node3D.new()
		wing_c.position = Vector3(sx * 3.55, 0.0, -1.55)
		wing_c.rotation_degrees.y = -sx * 46.0
		_bridge_room.add_child(wing_c)
		_add_box(wing_c, Vector3(2.35, 0.82, 0.88), Vector3(0.0, 0.41, 0.0), _mat_white)
		_add_box(wing_c, Vector3(2.25, 0.14, 0.92), Vector3(0.0, 0.66, 0.0), _mat_blue)
		_add_box(wing_c, Vector3(2.42, 0.20, 0.98), Vector3(0.0, 0.90, 0.06), _mat_dark, Vector3(16.0, 0.0, 0.0))
		_add_box(wing_c, Vector3(0.96, 0.52, 0.08), Vector3(-0.54, 1.24, -0.24), _mat_navy, Vector3(-22.0, 0.0, 0.0))
		_add_quad(wing_c, Vector2(0.88, 0.44), Vector3(-0.54, 1.25, -0.19), _mk_screen_mat(1 if sx < 0 else 0), Vector3(-22.0, 0.0, 0.0))
		_add_box(wing_c, Vector3(0.96, 0.52, 0.08), Vector3(0.54, 1.24, -0.24), _mat_navy, Vector3(-22.0, 0.0, 0.0))
		_add_quad(wing_c, Vector2(0.88, 0.44), Vector3(0.54, 1.25, -0.19), _mk_screen_mat(2 if sx < 0 else 3), Vector3(-22.0, 0.0, 0.0))
		_add_box(wing_c, Vector3(1.65, 0.032, 0.22), Vector3(0.0, 0.965, 0.24), _mat_glass, Vector3(16.0, 0.0, 0.0))
		# Ghế sĩ quan ngồi quay mặt về phía trạm điều khiển
		_them_ghe_si_quan(_bridge_room, Vector3(sx * 2.68, 0.0, -0.92), -sx * 48.0, false)

	# 5) Cửa Kính Quan Sát Toàn Cảnh Khổng Lồ (rộng 5,8m không chắn tầm mắt!) + Khung Sườn Tàu Chiến & Trần Coffered
	_add_box(_bridge_room, Vector3(10.8, 1.05, 0.42), Vector3(0.0, 0.525, -4.25), _mat_white)
	_add_box(_bridge_room, Vector3(10.8, 0.14, 0.48), Vector3(0.0, 1.06, -4.22), _mat_blue)
	_add_box(_bridge_room, Vector3(10.8, 0.72, 0.58), Vector3(0.0, 3.92, -4.08), _mat_white)
	_add_box(_bridge_room, Vector3(8.6, 0.34, 0.14), Vector3(0.0, 3.68, -3.82), _mat_navy)
	_add_label3d(_bridge_room, "S.P.D. EARTH BRANCH  ·  PHÒNG CHỈ HUY TRUNG TÂM DEKABASE  ·  COMMAND BRIDGE", Vector3(0.0, 3.68, -3.73), Vector3.ZERO, 44, 0.0028, Color(0.65, 0.92, 1.0), Color(0.03, 0.08, 0.18))

	# Hai thanh cột kính mảnh chữ A (tại X = ±3.05m, giữ rộng hoàn toàn 6m trung tâm nhìn ra thành phố!)
	for sx in [-1, 1]:
		_add_box(_bridge_room, Vector3(0.20, 2.86, 0.24), Vector3(sx * 3.05, 2.46, -4.20), _mat_dark, Vector3(0.0, 0.0, -sx * 5.0))
		_add_box(_bridge_room, Vector3(0.07, 2.74, 0.28), Vector3(sx * 3.05, 2.46, -4.20), _mat_silver, Vector3(0.0, 0.0, -sx * 5.0))
		# Khung vách hai bên phòng chỉ huy (X = ±5.15m) + sọc Cobalt SPD
		_add_box(_bridge_room, Vector3(0.32, 4.35, 7.6), Vector3(sx * 5.20, 2.15, -0.65), _mat_white)
		_add_box(_bridge_room, Vector3(0.38, 0.52, 7.4), Vector3(sx * 5.14, 1.55, -0.65), _mat_blue)
		_add_box(_bridge_room, Vector3(0.38, 0.14, 7.4), Vector3(sx * 5.14, 1.85, -0.65), _mat_gold)
		# Màn hình tường theo dõi Sơ tán Nhân viên & Cửa an toàn ("REFUGE O.K.") đặt gọn trong góc nhìn Góc 1
		var wall_scr := Node3D.new()
		wall_scr.position = Vector3(sx * 4.02, 2.42, -2.92)
		wall_scr.rotation_degrees.y = -sx * 40.0
		_bridge_room.add_child(wall_scr)
		_add_box(wall_scr, Vector3(1.88, 0.96, 0.12), Vector3.ZERO, _mat_navy)
		_add_quad(wall_scr, Vector2(1.74, 0.80), Vector3(0.0, -0.02, 0.075), _mk_screen_mat(2), Vector3.ZERO)
		var l_ev := _add_label3d(wall_scr, "SƠ TÁN NHÂN VIÊN · REFUGE O.K.", Vector3(0.0, 0.42, 0.09), Vector3.ZERO, 42, 0.00148, Color(0.35, 0.98, 0.62))
		_lbl_wall_evac.append(l_ev)

	# Trần tàu chỉ huy + 4 Khung vòm thép trắng + Dải đèn trần + 4 Đèn xoay Báo Động Đỏ
	_add_box(_bridge_room, Vector3(10.8, 0.28, 7.6), Vector3(0.0, 4.28, -0.65), _mat_dark)
	_add_box(_bridge_room, Vector3(10.8, 4.35, 0.32), Vector3(0.0, 2.15, 3.05), _mat_white)
	for rz in [-3.15, -1.25, 0.65, 2.72]:
		_add_box(_bridge_room, Vector3(10.4, 0.26, 0.34), Vector3(0.0, 4.08, rz), _mat_white)
		_add_box(_bridge_room, Vector3(4.2, 0.08, 0.14), Vector3(0.0, 3.94, rz), _mat_glass)
		for sx in [-1, 1]:
			_add_box(_bridge_room, Vector3(0.32, 4.15, 0.36), Vector3(sx * 4.98, 2.08, rz), _mat_silver)
	# 4 Đèn xoay khẩn cấp đỏ trên trần phòng chỉ huy
	for sx in [-1, 1]:
		for sz in [-2.65, 0.15]:
			_add_cyl(_bridge_room, 0.18, 0.14, Vector3(sx * 2.55, 4.00, sz), _mat_dark, Vector3.ZERO, 12)
			_add_cyl(_bridge_room, 0.14, 0.22, Vector3(sx * 2.55, 3.84, sz), _mat_bridge_strobe, Vector3.ZERO, 12)

	# 6) 4 CỤM LOA PHÁT THANH SƠ TÁN S.P.D. (Nằm gọn đẹp trong khung góc trên trái/phải của cả Góc 1 & Góc 2!)
	_them_cum_loa_so_tan(_bridge_room, Vector3(-2.78, 3.24, -3.50), Vector3(16.0, 28.0, 0.0))
	_them_cum_loa_so_tan(_bridge_room, Vector3(2.78, 3.24, -3.50), Vector3(16.0, -28.0, 0.0))
	_them_cum_loa_so_tan(_bridge_room, Vector3(-4.38, 3.26, -0.35), Vector3(14.0, 68.0, 0.0))
	_them_cum_loa_so_tan(_bridge_room, Vector3(4.38, 3.26, -0.35), Vector3(14.0, -68.0, 0.0))

	# 7) Hệ thống đèn nội thất Phòng Chỉ Huy (Phạm vi 14m chỉ chiếu sáng nội thất, chuyển ánh sáng đỏ khi Báo động Sơ tán!)
	_bridge_light_main = OmniLight3D.new()
	_bridge_light_main.light_color = Color(0.76, 0.89, 1.0)
	_bridge_light_main.light_energy = 2.6
	_bridge_light_main.omni_range = 14.0
	_bridge_light_main.position = Vector3(0.0, 3.35, -1.45)
	_bridge_room.add_child(_bridge_light_main)

	_bridge_light_rear = OmniLight3D.new()
	_bridge_light_rear.light_color = Color(0.88, 0.93, 1.0)
	_bridge_light_rear.light_energy = 1.9
	_bridge_light_rear.omni_range = 12.0
	_bridge_light_rear.position = Vector3(0.0, 3.20, 1.45)
	_bridge_room.add_child(_bridge_light_rear)

	_bridge_light_alert_l = OmniLight3D.new()
	_bridge_light_alert_l.light_color = Color(1.0, 0.14, 0.10)
	_bridge_light_alert_l.light_energy = 0.0
	_bridge_light_alert_l.omni_range = 12.0
	_bridge_light_alert_l.position = Vector3(-2.6, 3.35, -2.0)
	_bridge_room.add_child(_bridge_light_alert_l)

	_bridge_light_alert_r = OmniLight3D.new()
	_bridge_light_alert_r.light_color = Color(1.0, 0.14, 0.10)
	_bridge_light_alert_r.light_energy = 0.0
	_bridge_light_alert_r.omni_range = 12.0
	_bridge_light_alert_r.position = Vector3(2.6, 3.35, -2.0)
	_bridge_room.add_child(_bridge_light_alert_r)


func _dong_bo_glb_theo_hinh_thai(f: int) -> void:
	if not _using_glb:
		return
	var show_hq := (f == Form.BASE and _glb_hq_node != null)
	var show_crwl := (f == Form.CRAWLER and _glb_crawler_node != null)
	var show_dkr := ((f == Form.DEKARANGER_45M or f == Form.SCALE_COMPARE) and _glb_dkr_node != null)
	var show_robo := (f == Form.ROBO or f == Form.SCALE_COMPARE) or (not show_hq and not show_crwl and not show_dkr)
	if _glb_hq_node != null:
		_glb_hq_node.visible = show_hq
	if _commander != null:
		_commander.set_hq_interior_visible(show_hq)
	if _glb_crawler_node != null:
		_glb_crawler_node.visible = show_crwl
	if _glb_robo_node != null:
		_glb_robo_node.visible = show_robo
		# Camera at -Z looking +Z -> +X = SCREEN LEFT (88.5m DekaBase Robo), -X = SCREEN RIGHT (45.0m Dekaranger Robo)!
		_glb_robo_node.position = Vector3(27.0, 0.0, 0.0) if f == Form.SCALE_COMPARE else Vector3.ZERO
	if _glb_dkr_node != null:
		_glb_dkr_node.visible = show_dkr
		_glb_dkr_node.position = Vector3(-21.0, 0.0, 0.0) if f == Form.SCALE_COMPARE else Vector3.ZERO
		if show_dkr and _glb_dkr_anim != null:
			var dan := "AN_DekaRobo_Idle_Ready"
			if _cli_anim_name != "":
				for cand in _glb_dkr_anim.get_animation_list():
					if cand == _cli_anim_name or cand.begins_with(_cli_anim_name):
						dan = cand
						break
			var resolved := GlbLoaderUtil.resolve_anim_name(_glb_dkr_anim, dan)
			if resolved != &"":
				_glb_dkr_anim.play(resolved)
				if _cli_anim_t >= 0.0:
					_glb_dkr_anim.seek(_cli_anim_t, true)
					if _chup_path != "": _glb_dkr_anim.pause()
	if show_robo and _glb_anim != null:
		var aname := "Pose_Base" if f == Form.BASE else ("Anim_Base_To_Crawler" if f == Form.CRAWLER else "Pose_Robo")
		if (f == Form.ROBO or f == Form.SCALE_COMPARE) and _cli_anim_name != "" and not _cli_anim_name.begins_with("AN_DekaRobo_"):
			for cand in _glb_anim.get_animation_list():
				if cand == _cli_anim_name or cand.begins_with(_cli_anim_name):
					aname = cand
					break
		if _glb_anim.has_animation(aname):
			_glb_anim.play(aname)
			if (f == Form.ROBO or f == Form.SCALE_COMPARE) and _cli_anim_t >= 0.0:
				_glb_anim.seek(_cli_anim_t, true)
				if _chup_path != "":
					_glb_anim.pause()


func _ap_dung_hinh_thai_tuc_thi(f: int) -> void:
	_form_cur = f
	_form_target = f
	_w_base = 1.0 if f == Form.BASE else 0.0
	_w_crawler = 1.0 if f == Form.CRAWLER else 0.0
	_w_robo = 1.0 if f == Form.ROBO else 0.0
	_dong_bo_glb_theo_hinh_thai(f)
	_cap_nhat_tu_the_14_cum()
	_cap_nhat_camera(1.0)


func _cap_nhat_tu_the_14_cum() -> void:
	if _using_glb or _piv_pelvis == null:
		return
	var wb := _w_base
	var wc := _w_crawler
	var wr := _w_robo

	# 1) Hông Pelvis: Base ngồi khít trên trụ hầm (30m), Crawler hạ sát bánh chạm đất Y=0 (15.8m), Robo đứng 42m
	_piv_pelvis.position = Vector3(0.0, 30.0 * wb + 15.8 * wc + 42.0 * wr, 6.0 * wc)

	# 2) Thân trên Torso_Upper: gập ngang -90° về -Z ở Crawler, dựng thẳng khít hông ở Base & Robo
	_piv_torso.position = Vector3(0.0, 6.0 * wb + 4.2 * wc + 6.0 * wr, -0.5 * wb - 10.0 * wc)
	_piv_torso.rotation_degrees = Vector3(-90.0 * wc, 0.0, 0.0)

	# 3) Đầu chó Anubian: Mặt tiền Base / Nóc tháp chỉ huy Crawler / Giáp lưng Robo
	_piv_anubian.position = Vector3(0.0, 14.0 * wb + 14.5 * wc + 14.0 * wr, -13.2 * wb + 17.5 * wc + 13.8 * wr)
	_piv_anubian.rotation_degrees = Vector3(90.0 * wc, 180.0 * wr, 0.0)

	# 4) Đầu Cảnh Sát Chống Bạo Động: trồi đỉnh 88,5m ở Robo
	var head_y := 13.0 * wb + 12.0 * wc + 28.0 * wr
	_piv_head.position = Vector3(0.0, head_y, 0.0)
	_piv_head.scale = Vector3.ONE * lerpf(0.01, 1.0, smoothstep(0.35, 0.85, wr))

	# 5) 2 Cánh giáp ngực mở rộng ra ngoài (-Z) lộ lưới đen-xanh/vàng Volcanic Buster
	var hatch_ang := (104.0 + 20.0 * _volcanic_t) * smoothstep(0.45, 0.95, wr)
	_piv_hatch_l.rotation_degrees = Vector3(0.0, hatch_ang, 0.0)
	_piv_hatch_r.rotation_degrees = Vector3(0.0, -hatch_ang, 0.0)

	# 6) 2 Vai SPD & Tay chống bạo động tách sạch khỏi pháo gối
	var sh_x := 11.8 * wb + 12.2 * wc + 19.6 * wr
	var sh_y := 14.5 * wb + 12.5 * wc + 21.5 * wr
	_piv_sh_l.position = Vector3(-sh_x, sh_y, 0.0)
	_piv_sh_r.position = Vector3(sh_x, sh_y, 0.0)
	var arm_sc := lerpf(0.01, 1.0, smoothstep(0.30, 0.85, wr))
	_piv_arm_l.scale = Vector3.ONE * arm_sc
	_piv_arm_r.scale = Vector3.ONE * arm_sc
	_piv_arm_l.rotation_degrees = Vector3(-12.0 * wr, 0.0, -6.5 * wr)
	_piv_arm_r.rotation_degrees = Vector3(-12.0 * wr, 0.0, 6.5 * wr)
	# Khi đã nạp cụm AI nguyên khối `shoulder_arm_l.glb`, tự thu gọn khi biến sang Base/Crawler để tay không lòi ra khỏi sườn pháo đài!
	if _slot_ai_nodes.has("shoulder_arm_l") and (_slot_ai_nodes["shoulder_arm_l"] as Array).size() > 0:
		var show_ai_arm := wr > 0.45
		for n in _slot_ai_nodes["shoulder_arm_l"]:
			if is_instance_valid(n):
				(n as Node3D).visible = show_ai_arm
		for pn in _slot_proc_nodes.get("shoulder_arm_l", []):
			if is_instance_valid(pn) and (pn as Node).name == "Proc_Shoulder":
				(pn as Node3D).visible = not show_ai_arm

	# 7) Đôi Chân trụ hộp + Bánh xích Crawler (duỗi ngang về sau +Z tổng 82m, chạm đất Y=0)
	var leg_x := 9.6 * wb + 9.8 * wc + 9.2 * wr
	var leg_y := 12.0 * wb
	var leg_z := 4.0 * wc
	_piv_leg_l.position = Vector3(-leg_x, leg_y, leg_z)
	_piv_leg_r.position = Vector3(leg_x, leg_y, leg_z)
	_piv_leg_l.rotation_degrees = Vector3(90.0 * wc, 180.0 * wc, 0.0)
	_piv_leg_r.rotation_degrees = Vector3(90.0 * wc, 180.0 * wc, 0.0)

	# 8) Pháo nòng đôi Crawler Beam / Knee Brace Beam
	var can_x_s := 8.6 * wb - 8.6 * wc + 8.6 * wr
	var can_y := -20.0 * wb - 8.0 * wc - 18.0 * wr
	var can_z := 11.0 * wb - 12.0 * wc - 1.0 * wr
	var can_pitch := 90.0 * wb + 90.0 * wc
	_piv_cannon_l.position = Vector3(-can_x_s, can_y, can_z)
	_piv_cannon_r.position = Vector3(can_x_s, can_y, can_z)
	_piv_cannon_l.rotation_degrees = Vector3(can_pitch, 0.0, 0.0)
	_piv_cannon_r.rotation_degrees = Vector3(can_pitch, 0.0, 0.0)

	# 9) Hiệu ứng Volcanic Buster 60 triệu mã lực
	var show_beam := _volcanic_on and wr > 0.85 and _volcanic_t > 0.55
	_beam_mesh_core.visible = show_beam
	_beam_mesh_outer.visible = show_beam
	if _beam_muzzle_flare:
		_beam_muzzle_flare.visible = show_beam
	if show_beam:
		var bw := smoothstep(0.55, 1.0, _volcanic_t) * (0.94 + 0.08 * sin(_time_s * 34.0))
		_beam_mesh_core.scale = Vector3(bw, 1.0, bw)
		_beam_mesh_outer.scale = Vector3(bw * 1.12, 1.0, bw * 1.12)
		if _beam_muzzle_flare:
			_beam_muzzle_flare.scale = Vector3.ONE * (bw * 1.15)
	var charge_v := 0.28 + 0.72 * _volcanic_t
	_mat_grid.set_shader_parameter("charge_level", charge_v)
	if _mat_grid_glb:
		_mat_grid_glb.set_shader_parameter("charge_level", charge_v)


func _cap_nhat_camera(alpha: float) -> void:
	if _cam_mode != CamMode.HERO_3P:
		_bridge_room.visible = true
		# Neo Phòng Chỉ Huy sạch sẽ phía trước mặt tiền theo đúng độ cao 3 hình thái (Robo 70,5m giữ rõ chùm tia Volcanic phía dưới!)
		var room_anchor := Vector3(0.0, 70.5, -16.0)
		if _form_target == Form.BASE:
			room_anchor = Vector3(0.0, 61.5, -17.5)
		elif _form_target == Form.CRAWLER:
			room_anchor = Vector3(0.0, 39.5, -35.5)
		_bridge_room.global_position = room_anchor

		var local_eye := Vector3(0.0, 2.86, 2.38) if _cam_mode == CamMode.BRIDGE_COMMAND else Vector3(0.0, 1.94, -1.04)
		var base_pitch := -0.18 if _cam_mode == CamMode.BRIDGE_COMMAND else -0.135
		_cam.fov = 68.0 if _cam_mode == CamMode.BRIDGE_COMMAND else 72.0

		var target_pos := _bridge_room.to_global(local_eye)
		_cam.global_position = target_pos if alpha >= 0.99 else _cam.global_position.lerp(target_pos, alpha)
		var yaw := _bridge_yaw
		var pitch := clampf(base_pitch + _bridge_pitch, -0.45, 0.30)
		var look_dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)).normalized()
		_cam.look_at(_cam.global_position + look_dir * 45.0, Vector3.UP)
		return

	_bridge_room.visible = false
	_cam.fov = 52.0
	var default_y := 23.0 if _form_target == Form.DEKARANGER_45M else (42.0 if _form_target == Form.SCALE_COMPARE else (34.0 * _w_base + 22.0 * _w_crawler + 44.0 * _w_robo))
	var tgt_y := _orbit_tgt_y_override if _orbit_tgt_y_override >= 0.0 else default_y
	var desired_tgt := Vector3(0.0, tgt_y, _orbit_tgt_z_override)
	_orbit_target = desired_tgt if alpha >= 0.99 else _orbit_target.lerp(desired_tgt, alpha)
	var cp := cos(_orbit_pitch)
	var dir := Vector3(sin(_orbit_yaw) * cp, -sin(_orbit_pitch), -cos(_orbit_yaw) * cp)
	var desired_pos := _orbit_target + dir * _orbit_dist
	desired_pos.y = maxf(desired_pos.y, 4.5)
	_cam.global_position = desired_pos if alpha >= 0.99 else _cam.global_position.lerp(desired_pos, alpha)
	_cam.look_at(_orbit_target, Vector3.UP)


func _tao_box(bg: Color, bd: Color, bw := 1, rad := 6, px := 12, py := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


func _tao_nut(txt: String, cb: Callable, act := false) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT_BOLD)
	b.add_theme_font_size_override("font_size", 11)
	_style_nut(b, act)
	b.pressed.connect(cb)
	return b


func _style_nut(b: Button, act: bool, alert_style := false) -> void:
	if b == null:
		return
	var bg := Color(0.10, 0.28, 0.56, 0.92) if act else Color(0.06, 0.09, 0.15, 0.84)
	var bd := Color(0.96, 0.78, 0.24, 0.95) if act else Color(0.35, 0.58, 0.88, 0.35)
	var fc := Color(1.0, 0.90, 0.42) if act else Color(0.88, 0.93, 0.98)
	if alert_style and act:
		bg = Color(0.48, 0.08, 0.08, 0.94)
		bd = Color(1.0, 0.36, 0.24, 0.98)
		fc = Color(1.0, 0.92, 0.68)
	b.add_theme_stylebox_override("normal", _tao_box(bg, bd, 2 if act else 1, 5, 9, 6))
	b.add_theme_stylebox_override("hover", _tao_box(bg.lightened(0.14), Color(0.98, 0.84, 0.36), 2, 5, 9, 6))
	b.add_theme_color_override("font_color", fc)


func _tao_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root)

	# Tâm ngắm chiến thuật mảnh chỉ bật ở Góc 2 Đài Lái Cận Cảnh (Main Helm)
	_helm_reticle = Control.new()
	_helm_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_helm_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_helm_reticle.visible = false
	_helm_reticle.draw.connect(_ve_tam_ngam_dai_lai)
	root.add_child(_helm_reticle)

	# Góc trên trái: Thẻ thông số kỹ thuật chuẩn 1:1 SPD + Huy Hiệu Lục Giác & Thanh Tiến Trình Hoạt Ảnh
	var tl := PanelContainer.new()
	tl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl.offset_left = 18; tl.offset_top = 16; tl.offset_right = 472
	tl.add_theme_stylebox_override("panel", _tao_box(Color(0.032, 0.068, 0.135, 0.88), Color(0.28, 0.78, 1.0, 0.72), 2, 8, 13, 9))
	root.add_child(tl)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	tl.add_child(tv)

	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 10)
	tv.add_child(thb)

	_viewer_crest = Control.new()
	_viewer_crest.custom_minimum_size = Vector2(48, 48)
	_viewer_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewer_crest.draw.connect(_ve_huy_hieu_spd)
	thb.add_child(_viewer_crest)

	var t_hdr := VBoxContainer.new()
	t_hdr.add_theme_constant_override("separation", 1)
	t_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thb.add_child(t_hdr)

	var l_badge := Label.new()
	l_badge.text = "S.P.D. EARTH BRANCH · DEKABASE 3 HÌNH THÁI 1:1"
	l_badge.add_theme_font_override("font", FONT_BOLD)
	l_badge.add_theme_font_size_override("font_size", 10)
	l_badge.add_theme_color_override("font_color", Color(0.45, 0.86, 1.0))
	t_hdr.add_child(l_badge)

	_lbl_form_title = Label.new()
	_lbl_form_title.add_theme_font_override("font", FONT_BOLD)
	_lbl_form_title.add_theme_font_size_override("font_size", 16)
	_lbl_form_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	t_hdr.add_child(_lbl_form_title)

	var l_cam_hint := Label.new()
	l_cam_hint.text = "Kéo chuột: Xoay 360° · Cuộn: Zoom · [F] Căn Cam · [V/C] Buồng Lái"
	l_cam_hint.add_theme_font_override("font", FONT_UI)
	l_cam_hint.add_theme_font_size_override("font_size", 10)
	l_cam_hint.add_theme_color_override("font_color", Color(0.56, 0.84, 0.96))
	t_hdr.add_child(l_cam_hint)

	_lbl_stats = Label.new()
	_lbl_stats.add_theme_font_override("font", FONT_UI)
	_lbl_stats.add_theme_font_size_override("font_size", 11)
	_lbl_stats.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	tv.add_child(_lbl_stats)

	_lbl_source = Label.new()
	_lbl_source.add_theme_font_override("font", FONT_UI)
	_lbl_source.add_theme_font_size_override("font_size", 10)
	_lbl_source.add_theme_color_override("font_color", Color(0.64, 0.80, 0.94))
	tv.add_child(_lbl_source)

	# Thanh tiến trình hoạt ảnh GLB trực tiếp + nút duyệt đủ 35 clip ([ / ]) (chỉ hiện ở Dạng 3 Robo)
	_viewer_anim_row = VBoxContainer.new()
	_viewer_anim_row.add_theme_constant_override("separation", 3)
	_viewer_anim_row.visible = false
	tv.add_child(_viewer_anim_row)

	var anim_hdr := HBoxContainer.new()
	anim_hdr.add_theme_constant_override("separation", 4)
	_viewer_anim_row.add_child(anim_hdr)

	_lbl_viewer_anim = Label.new()
	_lbl_viewer_anim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_viewer_anim.add_theme_font_override("font", FONT_BOLD)
	_lbl_viewer_anim.add_theme_font_size_override("font_size", 10)
	_lbl_viewer_anim.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	anim_hdr.add_child(_lbl_viewer_anim)

	var btn_prev_clip := _tao_nut("[<]", func() -> void: _duyet_clip_robo(-1), false)
	btn_prev_clip.add_theme_font_size_override("font_size", 10)
	btn_prev_clip.add_theme_stylebox_override("normal", _tao_box(Color(0.08, 0.14, 0.24, 0.90), Color(0.38, 0.72, 0.96, 0.65), 1, 4, 6, 1))
	btn_prev_clip.add_theme_stylebox_override("hover", _tao_box(Color(0.14, 0.28, 0.48, 0.96), Color(1.0, 0.86, 0.32), 1, 4, 6, 1))
	anim_hdr.add_child(btn_prev_clip)

	var btn_next_clip := _tao_nut("[>]", func() -> void: _duyet_clip_robo(1), false)
	btn_next_clip.add_theme_font_size_override("font_size", 10)
	btn_next_clip.add_theme_stylebox_override("normal", _tao_box(Color(0.08, 0.14, 0.24, 0.90), Color(0.38, 0.72, 0.96, 0.65), 1, 4, 6, 1))
	btn_next_clip.add_theme_stylebox_override("hover", _tao_box(Color(0.14, 0.28, 0.48, 0.96), Color(1.0, 0.86, 0.32), 1, 4, 6, 1))
	anim_hdr.add_child(btn_next_clip)

	var anim_track := ColorRect.new()
	anim_track.custom_minimum_size = Vector2(0, 5)
	anim_track.color = Color(0.18, 0.28, 0.44, 0.96)
	anim_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewer_anim_row.add_child(anim_track)

	_viewer_anim_fill = ColorRect.new()
	_viewer_anim_fill.anchor_left = 0.0; _viewer_anim_fill.anchor_top = 0.0
	_viewer_anim_fill.anchor_bottom = 1.0; _viewer_anim_fill.anchor_right = 0.0
	_viewer_anim_fill.color = Color(1.0, 0.82, 0.24, 0.98)
	_viewer_anim_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anim_track.add_child(_viewer_anim_fill)

	# Góc trên phải: Thẻ Trạng Thái Buồng Lái Phòng Chỉ Huy (chỉ hiện khi ở Góc 1 hoặc Góc 2 Bridge!)
	_bridge_hud_panel = PanelContainer.new()
	_bridge_hud_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_bridge_hud_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bridge_hud_panel.offset_right = -18; _bridge_hud_panel.offset_top = 16; _bridge_hud_panel.offset_left = -360
	_bridge_hud_panel.add_theme_stylebox_override("panel", _tao_box(Color(0.04, 0.08, 0.16, 0.84), Color(0.28, 0.76, 1.0, 0.62), 1, 7, 13, 9))
	_bridge_hud_panel.visible = false
	root.add_child(_bridge_hud_panel)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 3)
	_bridge_hud_panel.add_child(bv)

	_lbl_bridge_mode = Label.new()
	_lbl_bridge_mode.add_theme_font_override("font", FONT_BOLD)
	_lbl_bridge_mode.add_theme_font_size_override("font_size", 12)
	_lbl_bridge_mode.add_theme_color_override("font_color", Color(0.46, 0.88, 1.0))
	bv.add_child(_lbl_bridge_mode)

	_lbl_bridge_telem = Label.new()
	_lbl_bridge_telem.add_theme_font_override("font", FONT_UI)
	_lbl_bridge_telem.add_theme_font_size_override("font_size", 11)
	_lbl_bridge_telem.add_theme_color_override("font_color", Color(0.90, 0.95, 1.0))
	bv.add_child(_lbl_bridge_telem)

	_lbl_bridge_evac = Label.new()
	_lbl_bridge_evac.add_theme_font_override("font", FONT_BOLD)
	_lbl_bridge_evac.add_theme_font_size_override("font_size", 10)
	_lbl_bridge_evac.add_theme_color_override("font_color", Color(0.32, 0.96, 0.62))
	bv.add_child(_lbl_bridge_evac)

	# Thanh cảnh báo Sơ tán Loa Phát Thanh PA / Volcanic Buster giữa trên
	_panel_alert = PanelContainer.new()
	_panel_alert.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel_alert.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_alert.offset_top = 86
	_panel_alert.add_theme_stylebox_override("panel", _tao_box(Color(0.34, 0.05, 0.05, 0.90), Color(1.0, 0.30, 0.22, 0.95), 2, 6, 18, 7))
	_panel_alert.visible = false
	root.add_child(_panel_alert)
	_lbl_alert = Label.new()
	_lbl_alert.add_theme_font_override("font", FONT_BOLD)
	_lbl_alert.add_theme_font_size_override("font_size", 12)
	_lbl_alert.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
	_panel_alert.add_child(_lbl_alert)

	# Thanh gợi ý tương tác nhập vai DekaMaster (Cửa nhỏ · Cầu thang · Thang máy F1-F5 · Ghế Chỉ Huy)
	_panel_walk_hint = PanelContainer.new()
	_panel_walk_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel_walk_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_walk_hint.offset_bottom = -68
	_panel_walk_hint.offset_top = -104
	_panel_walk_hint.add_theme_stylebox_override("panel", _tao_box(Color(0.03, 0.09, 0.18, 0.90), Color(0.26, 0.85, 1.0, 0.82), 1, 7, 16, 7))
	_panel_walk_hint.visible = false
	root.add_child(_panel_walk_hint)
	_lbl_walk_hint = Label.new()
	_lbl_walk_hint.add_theme_font_override("font", FONT_BOLD)
	_lbl_walk_hint.add_theme_font_size_override("font_size", 12)
	_lbl_walk_hint.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_panel_walk_hint.add_child(_lbl_walk_hint)

	# Thanh nút điều khiển đáy màn hình (đủ 3 hình thái + Nhập vai Chỉ Huy + 2 góc Buồng Lái + Volcanic + Loa Sơ Tán + Đô thị)
	var bot := PanelContainer.new()
	bot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bot.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bot.offset_bottom = -16
	bot.offset_top = -58
	bot.add_theme_stylebox_override("panel", _tao_box(Color(0.04, 0.07, 0.13, 0.88), Color(0.36, 0.66, 0.96, 0.52), 1, 7, 9, 6))
	root.add_child(bot)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	bot.add_child(hb)
	_btns_form.clear()
	var f_labels := ["[1] Căn Cứ (68m)", "[2] Crawler (82m)", "[3] Robo (88,5m)", "[4] DekaRobo (45m)", "[5] So 45m/88m"]
	for i in 5:
		var idx := i
		var bf := _tao_nut(f_labels[i], func() -> void: _chon_hinh_thai(idx), i == _form_target)
		_btns_form.append(bf)
		hb.add_child(bf)

	_btn_bridge1 = _tao_nut("[V] Chỉ Huy (Góc 1)", func() -> void:
		_cam_mode = CamMode.HERO_3P if _cam_mode == CamMode.BRIDGE_COMMAND else CamMode.BRIDGE_COMMAND
		_bridge_yaw = 0.0; _bridge_pitch = 0.0
		_cap_nhat_hud()
	, _cam_mode == CamMode.BRIDGE_COMMAND)
	hb.add_child(_btn_bridge1)

	_btn_bridge2 = _tao_nut("[C] Đài Lái (Góc 2)", func() -> void:
		_cam_mode = CamMode.HERO_3P if _cam_mode == CamMode.BRIDGE_HELM else CamMode.BRIDGE_HELM
		_bridge_yaw = 0.0; _bridge_pitch = 0.0
		_cap_nhat_hud()
	, _cam_mode == CamMode.BRIDGE_HELM)
	hb.add_child(_btn_bridge2)

	_btn_volcanic = _tao_nut("[R] Volcanic Buster", func() -> void:
		_toggle_viewer_volcanic()
	, _volcanic_on)
	hb.add_child(_btn_volcanic)

	_btn_evac = _tao_nut("[E] Loa Sơ Tán", func() -> void:
		_evac_manual = not _evac_manual
		if _evac_manual and _sfx:
			_sfx.play_sfx("spd_siren", -1.5, 0.0)
			_sfx.play_voice("vo_hq_evac_jp", 0.5, true)
		elif _sfx:
			_sfx.play_sfx("hq_console_beep", -4.0, 0.0)
		_cap_nhat_hud()
	, _evac_manual)
	hb.add_child(_btn_evac)

	_btn_city = _tao_nut("[G] Đô thị 80m", func() -> void:
		_show_city = not _show_city
		if _city_root:
			_city_root.visible = _show_city
		_cap_nhat_hud()
	, _show_city)
	hb.add_child(_btn_city)

	_btn_walk = _tao_nut("[P] Chỉ Huy Đi Bộ", func() -> void:
		_bat_nhap_vai_chi_huy(not (_commander != null and _commander.active))
	, false)
	hb.add_child(_btn_walk)

	_btn_ost = _tao_nut("[F6] OST: BẬT", func() -> void:
		if _sfx: _sfx.toggle_bgm_enabled()
		_cap_nhat_hud()
	, true)
	hb.add_child(_btn_ost)

	# Thanh kiểm định đầy đủ 14 động tác & phím tắt DekaBase Robo (không bỏ sót bất kỳ phím nào!)
	_panel_robo_actions = PanelContainer.new()
	_panel_robo_actions.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel_robo_actions.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel_robo_actions.offset_bottom = -64
	_panel_robo_actions.offset_top = -102
	_panel_robo_actions.add_theme_stylebox_override("panel", _tao_box(Color(0.03, 0.07, 0.14, 0.86), Color(1.0, 0.80, 0.24, 0.60), 1, 6, 8, 4))
	root.add_child(_panel_robo_actions)
	var rhb := HBoxContainer.new()
	rhb.add_theme_constant_override("separation", 4)
	_panel_robo_actions.add_child(rhb)
	_robo_act_btns.clear()
	for ra in [
		["[W] Đi", KEY_W, "AN_DekaBase_Walk"], ["[M] Đấm", KEY_M, "AN_DekaBase_MegaPunch"],
		["[H] Song Quyền", KEY_H, "AN_DekaBase_Double_Hammer"], ["[Q] Tên Lửa", KEY_Q, "AN_DekaBase_FingerMissile"],
		["[K] Laser Gối", KEY_K, "AN_DekaBase_KneeLaser"], ["[T] Laser Mắt", KEY_T, "__EYE_LASER__"],
		["[L] Quét Đầu", KEY_L, "AN_DekaBase_Look_Sweep"], ["[Z] Khom", KEY_Z, "AN_DekaBase_Crouch_Inspect"],
		["[X] Ngước", KEY_X, "AN_DekaBase_LookUp_LeanBack"], ["[J] Trượt", KEY_J, "AN_DekaBase_Hit_Stagger_Back"],
		["[B] Ngã", KEY_B, "AN_DekaBase_Knockdown_Back"], ["[Y] Chào", KEY_Y, "AN_DekaBase_Hero_Salute"],
		["[U] Nạp AI", KEY_U, ""], ["[F] Căn Cam", KEY_F, ""],
	]:
		var rk: int = int(ra[1])
		var an_key: String = str(ra[2])
		var rb := _tao_nut(ra[0], func() -> void: _dispatch_viewer_hotkey(rk), false)
		rb.add_theme_font_size_override("font_size", 11)
		rhb.add_child(rb)
		if an_key != "":
			_robo_act_btns[an_key] = rb


func _toggle_viewer_volcanic() -> void:
	if _form_target != Form.ROBO:
		_chon_hinh_thai(Form.ROBO)
	_volcanic_on = not _volcanic_on
	_active_laser_mode = "volcanic" if _volcanic_on else ""
	if _volcanic_on and _sfx:
		_sfx.play_voice("vo_volcanic_buster", 0.8, true)
		_sfx.play_mecha_sfx("volcanic_buster_charge", -0.8, 0.0)
	if _using_glb and _glb_anim != null:
		var vb_an := "AN_DekaBase_VolcanicBuster" if _glb_anim.has_animation("AN_DekaBase_VolcanicBuster") else "Anim_Volcanic_Open"
		if _glb_anim.has_animation(vb_an):
			_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
			if _volcanic_on:
				_glb_anim.play(vb_an)
			else:
				_glb_anim.play("AN_DekaBase_Idle_Scan" if _glb_anim.has_animation("AN_DekaBase_Idle_Scan") else "Pose_Robo")
	_cap_nhat_hud()


func _ve_huy_hieu_spd() -> void:
	if _viewer_crest == null:
		return
	var c := _viewer_crest.size * 0.5
	var r := minf(c.x, c.y) - 2.0
	var acc := Color(0.24, 0.88, 1.0) if _form_target == Form.BASE else (Color(0.22, 1.0, 0.56) if _form_target == Form.CRAWLER else (Color(1.0, 0.82, 0.24) if _form_target == Form.ROBO else Color(1.0, 0.34, 0.24)))
	var tag := "HQ" if _form_target == Form.BASE else ("CRW" if _form_target == Form.CRAWLER else ("88M" if _form_target == Form.ROBO else ("45M" if _form_target == Form.DEKARANGER_45M else "1:1")))
	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in 6:
		var a := deg_to_rad(float(k) * 60.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
		inner.append(c + Vector2(cos(a), sin(a)) * (r - 3.0))
	_viewer_crest.draw_colored_polygon(pts, Color(0.03, 0.09, 0.18, 0.96))
	_viewer_crest.draw_polyline(pts + PackedVector2Array([pts[0]]), acc, 2.0, true)
	_viewer_crest.draw_polyline(inner + PackedVector2Array([inner[0]]), Color(acc.r, acc.g, acc.b, 0.38), 1.0, true)
	var bcol := Color(1.0, 0.26, 0.22) if (_alert_level > 0.35 or _evac_manual) else Color(1.0, 0.86, 0.26)
	_viewer_crest.draw_string(FONT_BOLD, Vector2(0.0, c.y - 3.5), "SPD", HORIZONTAL_ALIGNMENT_CENTER, _viewer_crest.size.x, 9, bcol)
	_viewer_crest.draw_string(FONT_BOLD, Vector2(0.0, c.y + 8.5), tag, HORIZONTAL_ALIGNMENT_CENTER, _viewer_crest.size.x, 10, Color(0.96, 0.98, 1.0))


func _ve_tam_ngam_dai_lai() -> void:
	"""Vẽ kính HUD chiến thuật siêu mảnh trên cửa kính toàn cảnh ở Góc 2 Đài Lái Cận Cảnh (Main Helm)."""
	var sz := _helm_reticle.size
	var cx := sz.x * 0.5
	var cy := sz.y * 0.36
	var col_c := Color(0.24, 0.84, 1.0, 0.42) if _alert_level < 0.35 else Color(1.0, 0.42, 0.28, 0.52)
	var col_g := Color(1.0, 0.84, 0.26, 0.55)
	# Dấu ngoặc khóa mục tiêu trung tâm
	var r := 42.0
	var b := 14.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var px: float = cx + float(sx) * r
			var py: float = cy + float(sy) * r
			_helm_reticle.draw_line(Vector2(px, py), Vector2(px - float(sx) * b, py), col_c, 1.6)
			_helm_reticle.draw_line(Vector2(px, py), Vector2(px, py - float(sy) * b), col_c, 1.6)
	# Vạch chân trời ngang mảnh & điểm tâm ngắm
	_helm_reticle.draw_line(Vector2(cx - 118.0, cy), Vector2(cx - 56.0, cy), col_c, 1.2)
	_helm_reticle.draw_line(Vector2(cx + 56.0, cy), Vector2(cx + 118.0, cy), col_c, 1.2)
	_helm_reticle.draw_circle(Vector2(cx, cy), 3.0, col_g)
	# Thanh thước la bàn trên đỉnh khung kính
	var comp_y := 132.0
	_helm_reticle.draw_line(Vector2(cx - 150.0, comp_y), Vector2(cx + 150.0, comp_y), col_c, 1.0)
	for ti in range(-5, 6):
		var tx := cx + float(ti) * 26.0
		var th := 8.0 if ti == 0 else 4.0
		_helm_reticle.draw_line(Vector2(tx, comp_y), Vector2(tx, comp_y + th), col_g if ti == 0 else col_c, 1.4 if ti == 0 else 1.0)


func _bat_nhap_vai_chi_huy(on: bool) -> void:
	if _commander == null:
		return
	if on:
		_cam_mode = CamMode.HERO_3P
		_bridge_room.visible = false
		_ap_dung_hinh_thai_tuc_thi(Form.BASE)
		if not _commander.active:
			_commander.reset_spawn_outside()
		_commander.set_walk_mode(true)
	else:
		_commander.set_walk_mode(false)
		if _cam:
			_cam.current = true
	_cap_nhat_hud()


func _on_viewer_tf_finished(final_form: int) -> void:
	_form_target = clampi(final_form, 0, 2)
	_form_cur = _form_target
	_dong_bo_glb_theo_hinh_thai(_form_target)
	if _cam != null and (_commander == null or not _commander.active):
		_cam.current = true
	_cap_nhat_hud()


func _chon_hinh_thai(f: int) -> void:
	var prev_f := _form_target
	if _commander != null and _commander.active and f != Form.BASE:
		_bat_nhap_vai_chi_huy(false)
	_form_target = clampi(f, 0, 4)
	if _form_target != Form.ROBO:
		_volcanic_on = false
	if _form_target == Form.DEKARANGER_45M:
		_cam_mode = CamMode.HERO_3P
		_orbit_dist = 92.0
	elif _form_target == Form.SCALE_COMPARE:
		_cam_mode = CamMode.HERO_3P
		_orbit_dist = 158.0
	if _using_glb and _tf_director != null and bool(_tf_director.has_rig()) and _chup_path == "" and _form_target != prev_f and prev_f <= Form.ROBO and _form_target <= Form.ROBO:
		_tf_director.sfx = _sfx
		if bool(_tf_director.start_sequence(prev_f, _form_target, false, false)):
			if _glb_hq_node: _glb_hq_node.visible = false
			if _glb_crawler_node: _glb_crawler_node.visible = false
			if _glb_robo_node: _glb_robo_node.visible = false
			if _commander != null: _commander.set_hq_interior_visible(false)
			_cap_nhat_hud()
			return
	if _sfx != null and _form_target != prev_f:
		if _form_target == Form.ROBO:
			_sfx.play_voice("vo_dekabase_launch", 0.8, true)
			_sfx.play_mecha_sfx("transform_crawler_robo", -1.0, 0.0)
		else:
			_sfx.play_mecha_sfx("transform_base_crawler", -1.5, 0.0)
	_dong_bo_glb_theo_hinh_thai(_form_target)
	_cap_nhat_hud()


func _cap_nhat_hud() -> void:
	if _lbl_form_title == null:
		return
	var info: Dictionary = FORM_INFO[_form_target]
	_lbl_form_title.text = str(info["ten"])
	_lbl_stats.text = "Cao %s  ·  Dài %s  ·  Rộng %s  ·  %s  ·  %s" % [
		info["cao"], info["dai"], info["rong"], info["nang"], info["toc"]
	]
	if _using_glb:
		if _form_target == Form.BASE and _glb_hq_node != null:
			_lbl_source.text = "Nguồn 3D: Blender GLB (assets/models/dekabase_hq.glb · Chuẩn Toei/DX)"
		elif _form_target == Form.CRAWLER and _glb_crawler_node != null:
			_lbl_source.text = "Nguồn 3D: Blender GLB (assets/models/dekabase_crawler.glb · Pháo Đài 1:1)"
		elif _form_target == Form.DEKARANGER_45M and _glb_dkr_node != null:
			_lbl_source.text = "Nguồn 3D: Dekaranger Robo GLB (25 Xương · 19 Clip · [</>] Duyệt động tác)"
		elif _form_target == Form.SCALE_COMPARE:
			_lbl_source.text = "So Tỷ Lệ 1:1 Mét: DekaBase Robo (88,5m · Trái) vs Dekaranger Robo (45,0m · Phải)"
		else:
			_lbl_source.text = "Nguồn 3D: Blender GLB (assets/models/dekabase.glb)"
	elif _loaded_ai_parts.size() > 0:
		_lbl_source.text = "Cụm AI 3D Hot-Swap: %d/6 cụm (%s) · [U] Nạp lại" % [_loaded_ai_parts.size(), ", ".join(_loaded_ai_parts)]
	else:
		_lbl_source.text = "14 Cụm Rigid-Body 1:1 · Thả AI .glb vào assets/models/parts/ + [U] Nạp nóng"

	var in_bridge := _cam_mode != CamMode.HERO_3P
	_bridge_hud_panel.visible = in_bridge
	_helm_reticle.visible = (_cam_mode == CamMode.BRIDGE_HELM)
	if in_bridge:
		_lbl_bridge_mode.text = "GÓC 1 · ĐÀI CHỈ HUY TOÀN CẢNH (COMMAND BRIDGE)" if _cam_mode == CamMode.BRIDGE_COMMAND else "GÓC 2 · ĐÀI LÁI CẬN CẢNH (MAIN HELM VIEW)"
		var view_txt := "Toàn cảnh tàu chiến" if _cam_mode == CamMode.BRIDGE_COMMAND else "Đài lái cận cảnh"
		_lbl_bridge_telem.text = "Cao độ đài: %s  ·  Tầm nhìn: %s" % [info["bridge_alt"], view_txt]
		if _evac_manual or _alert_level > 0.35:
			_lbl_bridge_evac.text = "LOA PA: ĐANG PHÁT LỆNH SƠ TÁN · REFUGE O.K."
			_lbl_bridge_evac.add_theme_color_override("font_color", Color(1.0, 0.45, 0.30))
		else:
			_lbl_bridge_evac.text = "LOA PA: TRỰC CHIẾN · NHÂN VIÊN AN TOÀN (REFUGE O.K.)"
			_lbl_bridge_evac.add_theme_color_override("font_color", Color(0.32, 0.96, 0.62))

	for i in _btns_form.size():
		_style_nut(_btns_form[i], i == _form_target)
	_style_nut(_btn_bridge1, _cam_mode == CamMode.BRIDGE_COMMAND)
	_style_nut(_btn_bridge2, _cam_mode == CamMode.BRIDGE_HELM)
	_style_nut(_btn_volcanic, _volcanic_on, true)
	_style_nut(_btn_evac, _evac_manual, true)
	_style_nut(_btn_city, _show_city)
	var walk_on := (_commander != null and _commander.active)
	if _btn_walk:
		_style_nut(_btn_walk, walk_on, true)
	if _btn_ost:
		var ost_on := (_sfx == null or _sfx.bgm_enabled)
		_btn_ost.text = "[F6] OST: BẬT" if ost_on else "[F6] OST: TẮT"
		_style_nut(_btn_ost, ost_on)
	if _panel_robo_actions:
		_panel_robo_actions.visible = (_form_target == Form.ROBO and _cam_mode == CamMode.HERO_3P and not walk_on)
	if _panel_walk_hint:
		_panel_walk_hint.visible = walk_on
	if _viewer_crest != null:
		_viewer_crest.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if _chup_path != "":
		return
	if _tf_director != null and bool(_tf_director.active):
		if e is InputEventMouseButton:
			var mb_tf := e as InputEventMouseButton
			if mb_tf.button_index == MOUSE_BUTTON_LEFT or mb_tf.button_index == MOUSE_BUTTON_RIGHT:
				_dragging = mb_tf.pressed
			elif mb_tf.pressed and int(_tf_director.cam_mode) == 2:
				if mb_tf.button_index == MOUSE_BUTTON_WHEEL_UP:
					_tf_director.handle_orbit_zoom(-9.0)
				elif mb_tf.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					_tf_director.handle_orbit_zoom(9.0)
			return
		elif e is InputEventMouseMotion and _dragging and int(_tf_director.cam_mode) == 2:
			_tf_director.handle_orbit_input((e as InputEventMouseMotion).relative)
			return
		elif e is InputEventKey and e.pressed and not e.echo:
			var kc_tf := (e as InputEventKey).keycode
			if kc_tf == KEY_SPACE:
				_tf_director.skip_to_end()
				return
			elif kc_tf == KEY_C:
				_tf_director.toggle_camera_view()
				return
			elif kc_tf == KEY_V:
				_tf_director.toggle_speed_mode()
				return
			elif kc_tf == KEY_P:
				_tf_director.toggle_pause()
				return
			elif kc_tf == KEY_COMMA or kc_tf == KEY_LEFT:
				_tf_director.step_frames(-5 if Input.is_key_pressed(KEY_SHIFT) else -1)
				return
			elif kc_tf == KEY_PERIOD or kc_tf == KEY_RIGHT:
				_tf_director.step_frames(5 if Input.is_key_pressed(KEY_SHIFT) else 1)
				return
			elif kc_tf == KEY_R:
				_tf_director.replay_current_sequence()
				return
			elif kc_tf == KEY_W and int(_tf_director.cam_mode) == 2:
				_tf_director.handle_orbit_pan_y(4.5)
				return
			elif kc_tf == KEY_S and int(_tf_director.cam_mode) == 2:
				_tf_director.handle_orbit_pan_y(-4.5)
				return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_P:
		_bat_nhap_vai_chi_huy(not (_commander != null and _commander.active))
		return
	if _commander != null and _commander.active:
		if _commander.handle_input(e):
			return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed and _cam_mode == CamMode.HERO_3P:
			_orbit_dist = clampf(_orbit_dist * 0.90, 38.0, 320.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed and _cam_mode == CamMode.HERO_3P:
			_orbit_dist = clampf(_orbit_dist * 1.11, 38.0, 320.0)
	elif e is InputEventMouseMotion and _dragging:
		var mm := e as InputEventMouseMotion
		if _cam_mode == CamMode.HERO_3P:
			_orbit_yaw -= mm.relative.x * 0.006
			_orbit_pitch = clampf(_orbit_pitch - mm.relative.y * 0.005, -0.78, 0.25)
		else:
			_bridge_yaw = clampf(_bridge_yaw - mm.relative.x * 0.0045, -0.72, 0.72)
			_bridge_pitch = clampf(_bridge_pitch - mm.relative.y * 0.0040, -0.28, 0.32)
	elif e is InputEventKey and e.pressed and not e.echo:
		var kc := (e as InputEventKey).keycode
		_dispatch_viewer_hotkey(kc)


func _dispatch_viewer_hotkey(kc: int) -> void:
	match kc:
		KEY_F5:
			if _using_glb and _tf_director != null and bool(_tf_director.has_rig()):
				_form_target = Form.ROBO
				_volcanic_on = false
				if _commander != null and _commander.active:
					_bat_nhap_vai_chi_huy(false)
				_tf_director.sfx = _sfx
				if bool(_tf_director.start_sequence(Form.BASE, Form.ROBO, false, false)):
					if _glb_hq_node: _glb_hq_node.visible = false
					if _glb_crawler_node: _glb_crawler_node.visible = false
					if _glb_robo_node: _glb_robo_node.visible = false
					if _commander != null: _commander.set_hq_interior_visible(false)
					_cap_nhat_hud()
		KEY_1: _chon_hinh_thai(Form.BASE)
		KEY_2: _chon_hinh_thai(Form.CRAWLER)
		KEY_3: _chon_hinh_thai(Form.ROBO)
		KEY_4: _chon_hinh_thai(Form.DEKARANGER_45M)
		KEY_5: _chon_hinh_thai(Form.SCALE_COMPARE)
		KEY_V:
			_cam_mode = CamMode.HERO_3P if _cam_mode == CamMode.BRIDGE_COMMAND else CamMode.BRIDGE_COMMAND
			_bridge_yaw = 0.0; _bridge_pitch = 0.0
			_cap_nhat_hud()
		KEY_C:
			_cam_mode = CamMode.HERO_3P if _cam_mode == CamMode.BRIDGE_HELM else CamMode.BRIDGE_HELM
			_bridge_yaw = 0.0; _bridge_pitch = 0.0
			_cap_nhat_hud()
		KEY_R:
			_toggle_viewer_volcanic()
		KEY_K:
			if _using_glb and _form_target == Form.ROBO:
				_active_laser_mode = "" if _active_laser_mode == "knee" else "knee"
				if _active_laser_mode == "knee" and _sfx:
					_sfx.play_voice("vo_knee_beam", 0.5, true)
					_sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.06)
				if _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_KneeLaser"):
					_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
					_glb_anim.play("AN_DekaBase_KneeLaser" if _active_laser_mode == "knee" else "AN_DekaBase_Idle_Scan")
		KEY_T:
			if _using_glb and _form_target == Form.ROBO:
				_active_laser_mode = "" if _active_laser_mode == "eye" else "eye"
				if _active_laser_mode == "eye" and _sfx:
					_sfx.play_mecha_sfx("mecha_knee_laser", -2.0, 0.03, 1.24)
				if _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_Look_Sweep"):
					_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
					_glb_anim.play("AN_DekaBase_Look_Sweep" if _active_laser_mode == "eye" else "AN_DekaBase_Idle_Scan")
		KEY_W:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_Walk"):
				_active_laser_mode = ""
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_Walk")
		KEY_M:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_MegaPunch"):
				_active_laser_mode = ""
				if _sfx: _sfx.play_mecha_sfx("mecha_hydraulic", -3.0, 0.03, 1.08)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_MegaPunch")
		KEY_Q:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_FingerMissile"):
				_active_laser_mode = ""
				if _sfx:
					_sfx.play_voice("vo_finger_missile", 0.5, true)
					_sfx.play_mecha_sfx("mecha_hydraulic", -4.0, 0.03, 1.05)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_FingerMissile")
		KEY_L:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_Look_Sweep"):
				_active_laser_mode = ""
				if _sfx: _sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_Look_Sweep")
		KEY_Z:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_Crouch_Inspect"):
				_active_laser_mode = ""
				if _sfx:
					_sfx.play_mecha_sfx("mecha_hydraulic", -2.0, 0.03)
					_sfx.play_mecha_sfx("mecha_steam_vent", -2.5, 0.04)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_Crouch_Inspect")
		KEY_X:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_LookUp_LeanBack"):
				_active_laser_mode = ""
				if _sfx: _sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 1.12)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_LookUp_LeanBack")
		KEY_J:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_Hit_Stagger_Back"):
				_active_laser_mode = ""
				if _sfx:
					_sfx.play_mecha_sfx("mecha_armor_hit", -0.5, 0.04)
					_sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.05)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_Hit_Stagger_Back")
		KEY_B:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_Knockdown_Back"):
				_active_laser_mode = ""
				if _sfx:
					_sfx.play_mecha_sfx("mecha_armor_hit", 0.5, 0.02)
					_sfx.play_mecha_sfx("mecha_steam_vent", -2.0, 0.04)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_Knockdown_Back")
		KEY_H:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_Double_Hammer"):
				_active_laser_mode = ""
				if _sfx:
					_sfx.play_mecha_sfx("mecha_hydraulic", -2.5, 0.03, 0.92)
					_sfx.play_mecha_sfx("mecha_turbine_shift", -4.0, 0.02)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_Double_Hammer")
		KEY_Y:
			if _using_glb and _form_target == Form.ROBO and _glb_anim != null and _glb_anim.has_animation("AN_DekaBase_Hero_Salute"):
				_active_laser_mode = ""
				if _sfx:
					_sfx.play_mecha_sfx("mecha_hydraulic", -3.5, 0.03, 1.08)
					_sfx.play_voice("vo_gotchu", 0.5, true)
				_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
				_glb_anim.play("AN_DekaBase_Hero_Salute")
		KEY_E:
			_evac_manual = not _evac_manual
			if _evac_manual and _sfx:
				_sfx.play_sfx("spd_siren", -1.5, 0.0)
				_sfx.play_voice("vo_hq_evac_jp", 0.5, true)
			elif _sfx:
				_sfx.play_sfx("hq_console_beep", -4.0, 0.0)
			_cap_nhat_hud()
		KEY_F6:
			if _sfx: _sfx.toggle_bgm_enabled()
			_cap_nhat_hud()
		KEY_G:
			_show_city = not _show_city
			if _city_root: _city_root.visible = _show_city
			_cap_nhat_hud()
		KEY_U:
			_nap_cac_cum_ai_glb()
			_cap_nhat_hud()
		KEY_F:
			_orbit_yaw = 0.36; _orbit_pitch = -0.06; _orbit_dist = 148.0
			_bridge_yaw = 0.0; _bridge_pitch = 0.0
		KEY_BRACKETLEFT:
			_duyet_clip_robo(-1)
		KEY_BRACKETRIGHT:
			_duyet_clip_robo(1)


func _duyet_clip_robo(step: int) -> void:
	if not _using_glb:
		return
	var ap: AnimationPlayer = _glb_dkr_anim if (_form_target == Form.DEKARANGER_45M or _form_target == Form.SCALE_COMPARE) else (_glb_anim if _form_target == Form.ROBO else null)
	if ap == null:
		return
	var lst: PackedStringArray = ap.get_animation_list()
	if lst.is_empty():
		return
	var cur := String(ap.current_animation)
	var idx := 0
	for i in lst.size():
		if String(lst[i]) == cur:
			idx = i
			break
	idx = posmod(idx + step, lst.size())
	_active_laser_mode = ""
	_viewer_anim_cues.clear(); _viewer_prev_anim_t = -1.0
	ap.play(lst[idx])
	if _sfx:
		_sfx.play_sfx("hq_console_beep", -5.0, 0.0, 1.08 if step > 0 else 0.94)


func _process(dt: float) -> void:
	_time_s += dt
	if _sfx != null:
		var walk_in_hq := _commander != null and _commander.active and _commander.hq_interior != null and _commander.hq_interior.is_player_inside_hq(_commander._player.global_position)
		var r_prox := _commander.hq_interior.get_reactor_proximity(_commander._player.global_position) if walk_in_hq else 0.0
		var ac_z := 2 if _cam_mode != CamMode.HERO_3P else (_commander.hq_interior.get_acoustic_zone(_commander._player.global_position) if walk_in_hq else 0)
		_sfx.set_acoustic_zone(ac_z, dt)
		_sfx.update_mecha_physics(dt, _form_target, _cam_mode != CamMode.HERO_3P, 0.0, false, walk_in_hq or _cam_mode != CamMode.HERO_3P, r_prox)
		_sfx.set_bgm_state("mecha_boss" if (_volcanic_on or _evac_manual) else "patrol_hq")
	var t_b := 1.0 if _form_target == Form.BASE else 0.0
	var t_c := 1.0 if _form_target == Form.CRAWLER else 0.0
	var t_r := 1.0 if _form_target == Form.ROBO else 0.0
	var spd := dt * 1.35
	_w_base = move_toward(_w_base, t_b, spd)
	_w_crawler = move_toward(_w_crawler, t_c, spd)
	_w_robo = move_toward(_w_robo, t_r, spd)
	var sum_w := maxf(_w_base + _w_crawler + _w_robo, 0.001)
	_w_base /= sum_w
	_w_crawler /= sum_w
	_w_robo /= sum_w

	var transforming := absf(_w_base - t_b) > 0.01 or absf(_w_crawler - t_c) > 0.01 or absf(_w_robo - t_r) > 0.01
	_volcanic_t = move_toward(_volcanic_t, 1.0 if _volcanic_on else 0.0, dt * 1.1)
	var want_alert := 1.0 if (transforming or _evac_manual or (_volcanic_on and _form_target == Form.ROBO)) else 0.0
	_alert_level = move_toward(_alert_level, want_alert, dt * 2.4)

	# Nhấp nháy đèn còi đỏ SPD & xe tuần tra
	var pulse := 0.5 + 0.5 * sin(_time_s * (14.0 if _alert_level > 0.2 else 5.5))
	var head_vis := smoothstep(0.35, 0.85, _w_robo)
	_mat_siren.set_shader_parameter("emission_energy", 2.2 + 5.0 * pulse)
	if is_instance_valid(_siren_light_l):
		_siren_light_l.light_energy = (2.5 + 6.0 * pulse) * head_vis
	if is_instance_valid(_siren_light_r):
		_siren_light_r.light_energy = (2.5 + 6.0 * (1.0 - pulse)) * head_vis
	for i in _patrol_sirens.size():
		_patrol_sirens[i].emission_energy_multiplier = 1.5 + 4.5 * (pulse if i == 0 else (1.0 - pulse))

	# Cập nhật ánh sáng, màn hình & Hệ thống Loa Phát Thanh Sơ Tán bên trong Phòng Chỉ Huy (skip khi ẩn!)
	if _bridge_room != null and _bridge_room.visible:
		var pwr := clampf(0.38 + 0.62 * _volcanic_t + (0.25 if transforming else 0.0), 0.0, 1.0)
		for sm in _bridge_screen_mats:
			sm.set_shader_parameter("alert_level", _alert_level)
			sm.set_shader_parameter("power_level", pwr)
		_mat_bridge_strobe.set_shader_parameter("emission_energy", 0.35 + _alert_level * (2.8 + 5.8 * pulse))
		if _alert_level > 0.25:
			_mat_pa_led.set_shader_parameter("albedo_color", Color(1.0, 0.28, 0.16))
			_mat_pa_led.set_shader_parameter("emission_color", Color(1.0, 0.32, 0.14))
			_mat_pa_led.set_shader_parameter("emission_energy", 2.0 + 4.0 * pulse)
		else:
			_mat_pa_led.set_shader_parameter("albedo_color", Color(0.12, 0.75, 1.0))
			_mat_pa_led.set_shader_parameter("emission_color", Color(0.14, 0.82, 1.0))
			_mat_pa_led.set_shader_parameter("emission_energy", 1.8)

		var show_waves := _alert_level > 0.35
		for wn in _pa_wave_nodes:
			wn.visible = show_waves
			if show_waves:
				var sc := 0.85 + 0.32 * pulse
				wn.scale = Vector3(sc, sc, 1.0)
		var want_evac_txt := "KHẨN CẤP · SƠ TÁN · REFUGE O.K." if show_waves else "SƠ TÁN NHÂN VIÊN · REFUGE O.K."
		var want_evac_col := Color(1.0, 0.45, 0.26) if show_waves else Color(0.35, 0.98, 0.62)
		for lb in _lbl_wall_evac:
			if lb.text != want_evac_txt:
				lb.text = want_evac_txt
				lb.modulate = want_evac_col

		if is_instance_valid(_bridge_light_main):
			_bridge_light_main.light_energy = lerpf(2.6, 0.85, _alert_level)
			_bridge_light_rear.light_energy = lerpf(1.9, 0.75, _alert_level)
			_bridge_light_alert_l.light_energy = _alert_level * (1.8 + 4.2 * pulse)
			_bridge_light_alert_r.light_energy = _alert_level * (1.8 + 4.2 * (1.0 - pulse))

	# Thanh thông báo Loa Phát Thanh Sơ Tán / Volcanic Buster
	if _panel_alert:
		if transforming:
			_panel_alert.visible = true
			_lbl_alert.text = "LOA PHÁT THANH S.P.D.: KHẨN CẤP SƠ TÁN — ĐANG BIẾN HÌNH... · [V] Đổi tốc độ · [Space] Bỏ qua"
		elif _volcanic_on and _form_target == Form.ROBO:
			_panel_alert.visible = true
			_lbl_alert.text = "VOLCANIC BUSTER · 60 TRIỆU MÃ LỰC · ĐÃ MỞ LƯỚI NĂNG LƯỢNG NGỰC!"
		elif _evac_manual:
			_panel_alert.visible = true
			_lbl_alert.text = "LOA PHÁT THANH S.P.D.: \"TOÀN BỘ NHÂN VIÊN RỜI KHU LÀM VIỆC, DI CHUYỂN ĐẾN KHU SƠ TÁN AN TOÀN!\" · REFUGE O.K."
		else:
			_panel_alert.visible = false

	if _helm_reticle and _helm_reticle.visible:
		_helm_reticle.queue_redraw()

	_cap_nhat_tu_the_14_cum()
	_cap_nhat_viewer_lasers()
	_step_viewer_anim_audio()
	# Cập nhật thanh tiến trình hoạt ảnh GLB & tô sáng nút động tác Robo đang phát (0 cấp phát/khung!)
	if _viewer_anim_row != null:
		var ap_now: AnimationPlayer = _glb_dkr_anim if (_form_target == Form.DEKARANGER_45M or _form_target == Form.SCALE_COMPARE) else (_glb_anim if _form_target == Form.ROBO else null)
		var show_anim_bar := (_using_glb and ap_now != null and ap_now.current_animation != "" and (_commander == null or not _commander.active))
		_viewer_anim_row.visible = show_anim_bar
		if show_anim_bar:
			var cur_a := String(ap_now.current_animation)
			var cur_t := ap_now.current_animation_position
			var cur_len := maxf(0.01, ap_now.current_animation_length)
			var clean_nm := cur_a.replace("AN_DekaBase_", "").replace("AN_DekaRobo_", "").replace("_", " ")
			var anim_txt := "CLIP: %s  ·  %.2fs / %.2fs" % [clean_nm, cur_t, cur_len]
			if anim_txt != _viewer_last_anim_txt:
				_viewer_last_anim_txt = anim_txt
				_lbl_viewer_anim.text = anim_txt
			_viewer_anim_fill.anchor_right = clampf(cur_t / cur_len, 0.0, 1.0)
			var hl_key := "__EYE_LASER__" if (_active_laser_mode == "eye" and cur_a == "AN_DekaBase_Look_Sweep") else cur_a
			if hl_key != _viewer_hl_anim:
				if _viewer_hl_anim != "" and _robo_act_btns.has(_viewer_hl_anim):
					_style_nut(_robo_act_btns[_viewer_hl_anim], false)
				if _robo_act_btns.has(hl_key):
					_style_nut(_robo_act_btns[hl_key], true)
				_viewer_hl_anim = hl_key
		elif _viewer_hl_anim != "":
			if _robo_act_btns.has(_viewer_hl_anim):
				_style_nut(_robo_act_btns[_viewer_hl_anim], false)
			_viewer_hl_anim = ""
	if _tf_director != null:
		_tf_director.step(dt)
		if bool(_tf_director.active) and bool(_tf_director.is_showing_hero_tiltup()):
			if _glb_robo_node: _glb_robo_node.visible = true
			if _glb_hq_node: _glb_hq_node.visible = false
			if _glb_crawler_node: _glb_crawler_node.visible = false
	if _commander != null and _commander.active:
		# Snap cleanly to HQ Form 1 whenever walking inside HQ (never leave 130K-tri SM_Robo visible behind walls!)
		if _form_target != Form.BASE or _w_base < 0.99:
			_form_target = Form.BASE; _w_base = 1.0; _w_crawler = 0.0; _w_robo = 0.0
			if _glb_robo_node: _glb_robo_node.visible = false
			if _glb_crawler_node: _glb_crawler_node.visible = false
		var in_hq_now := _commander.hq_interior != null and _commander.hq_interior.is_player_inside_hq(_commander._player.global_position)
		var py := _commander._player.global_position.y
		var enclosed_f3 := in_hq_now and (py < -4.0 or (py > 9.5 and py < 37.5))
		if _env_viewer != null and _env_viewer.ssr_enabled != in_hq_now:
			_env_viewer.ssr_enabled = in_hq_now
		if _sun_viewer != null and _sun_viewer.shadow_enabled == enclosed_f3:
			_sun_viewer.shadow_enabled = not enclosed_f3
		# Smart Enclosed-Room Culling: F3 DekaRoom (24.5..37.5m) has 0 exterior windows -> cull city & opaque exterior HQ hull!
		if _city_root != null:
			_city_root.visible = _show_city and not enclosed_f3
		if _glb_hq_node != null:
			_glb_hq_node.visible = not enclosed_f3
			var hide_up := _commander.is_on_upper_observation_floor()
			if _hq_mid_node: _hq_mid_node.visible = not hide_up
			if _hq_dog_node: _hq_dog_node.visible = not hide_up
		if _lbl_stats:
			_lbl_stats.text = _commander.get_hud_status_text()
		if _lbl_walk_hint:
			_lbl_walk_hint.text = _commander.get_context_hint()
	else:
		if _env_viewer != null and _env_viewer.ssr_enabled:
			_env_viewer.ssr_enabled = false
		if _sun_viewer != null and not _sun_viewer.shadow_enabled:
			_sun_viewer.shadow_enabled = true
		if _city_root != null and _city_root.visible != _show_city:
			_city_root.visible = _show_city
		if _hq_mid_node: _hq_mid_node.visible = true
		if _hq_dog_node: _hq_dog_node.visible = true
		_cap_nhat_camera(1.0 - exp(-dt * 8.0))

	if _chup_path != "":
		_dem_khung += 1
		if _dem_khung >= _khung_chup:
			var img := get_viewport().get_texture().get_image()
			var err := img.save_png(_chup_path)
			print("DEKABASE_CAPTURE_OK: %s (err=%d)" % [_chup_path, err])
			get_tree().quit(0)


func _viewer_cue_once(cid: String, cur_t: float, at_s: float) -> bool:
	if cur_t >= at_s and not _viewer_anim_cues.has(cid):
		_viewer_anim_cues[cid] = true
		return true
	return false


func _viewer_loop_crossed(prev_t: float, cur_t: float, at_s: float) -> bool:
	if prev_t < 0.0:
		return false
	if cur_t >= prev_t:
		return prev_t < at_s and cur_t >= at_s
	return prev_t < at_s or cur_t >= at_s


func _step_viewer_anim_audio() -> void:
	if _sfx == null or _chup_path != "" or not _using_glb or _form_target != Form.ROBO or _glb_anim == null or not _glb_anim.is_playing():
		return
	var an := String(_glb_anim.current_animation)
	if an != _viewer_prev_anim_name:
		_viewer_prev_anim_name = an
		_viewer_anim_cues.clear()
		_viewer_prev_anim_t = -1.0
	var t := _glb_anim.current_animation_position
	var pt := _viewer_prev_anim_t

	if an == "AN_DekaBase_Walk":
		if _viewer_loop_crossed(pt, t, 0.40):
			_sfx.play_mecha_sfx("mecha_step", -1.5, 0.03, 0.96)
		if _viewer_loop_crossed(pt, t, 1.20):
			_sfx.play_mecha_sfx("mecha_step", -1.5, 0.03, 1.03)
	elif an == "AN_DekaBase_MegaPunch":
		if _viewer_cue_once("mp_hit", t, 0.45):
			_sfx.play_mecha_sfx("mecha_punch", 0.2, 0.03)
	elif an == "AN_DekaBase_Double_Hammer":
		if _viewer_cue_once("dh_slam", t, 0.72):
			_sfx.play_mecha_sfx("mecha_punch", 0.5, 0.02, 0.85)
			_sfx.play_mecha_sfx("explosion_giant", -1.5, 0.03)
	elif an == "AN_DekaBase_VolcanicBuster":
		if _viewer_cue_once("vb_open", t, 0.62):
			_sfx.play_mecha_sfx("transform_lock_clank", -3.5, 0.02, 0.92)
		if _viewer_cue_once("vb_fire", t, 0.90):
			_sfx.play_mecha_sfx("volcanic_buster_fire", 0.5, 0.0)
		if _viewer_cue_once("vb_close", t, 1.98):
			_sfx.play_mecha_sfx("transform_lock_clank", -3.0, 0.02)
			_sfx.play_mecha_sfx("mecha_steam_vent", -2.5, 0.04)
	elif an == "AN_DekaBase_KneeLaser":
		if _viewer_cue_once("kl_fire", t, 0.22):
			_sfx.play_mecha_sfx("mecha_knee_laser", -0.8, 0.02)
		if _viewer_cue_once("kl_vent", t, 1.26):
			_sfx.play_mecha_sfx("mecha_steam_vent", -6.5, 0.04, 1.08)
	elif an == "AN_DekaBase_FingerMissile":
		if _viewer_cue_once("fm_fire", t, 0.28):
			_sfx.play_mecha_sfx("mecha_missile", -1.0, 0.02)
		if _viewer_cue_once("fm_ret", t, 1.15):
			_sfx.play_mecha_sfx("mecha_hydraulic", -6.0, 0.04, 0.94)
	elif an == "AN_DekaBase_Knockdown_Back":
		if _viewer_cue_once("kd_slam", t, 1.04):
			_sfx.play_mecha_sfx("explosion_giant", 0.5, 0.02, 0.85)
			_sfx.play_mecha_sfx("transform_lock_clank", 0.0, 0.02, 0.82)
		if _viewer_cue_once("kd_push", t, 1.92):
			_sfx.play_mecha_sfx("mecha_hydraulic", -1.5, 0.03, 0.84)
			_sfx.play_mecha_sfx("mecha_steam_vent", -3.0, 0.04, 0.92)
		if _viewer_cue_once("kd_stand", t, 2.55):
			_sfx.play_mecha_sfx("mecha_step", -0.5, 0.02, 0.88)
			_sfx.play_mecha_sfx("transform_lock_clank", -3.5, 0.02)
	elif an == "AN_DekaBase_Hit_Stagger_Back":
		if _viewer_cue_once("stg_plant", t, 1.02):
			_sfx.play_mecha_sfx("mecha_step", -4.5, 0.03, 0.96)
	elif an == "AN_DekaBase_Crouch_Inspect":
		if _viewer_cue_once("cr_lock", t, 0.65):
			_sfx.play_mecha_sfx("transform_lock_clank", -5.5, 0.02, 0.92)
	elif an == "AN_DekaBase_Hero_Salute":
		if _viewer_cue_once("sal_lock", t, 0.55):
			_sfx.play_mecha_sfx("transform_lock_clank", -6.5, 0.02, 1.22)
		if _viewer_cue_once("sal_low", t, 2.05):
			_sfx.play_mecha_sfx("mecha_hydraulic", -5.5, 0.03, 0.96)
	elif an == "AN_DekaBase_Look_Sweep":
		if _viewer_loop_crossed(pt, t, 1.00) or _viewer_loop_crossed(pt, t, 2.15):
			_sfx.play_mecha_sfx("mecha_hydraulic", -7.5, 0.04, 1.14)

	_viewer_prev_anim_t = t


func _tim_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var found := _tim_skeleton(c)
		if found != null:
			return found
	return null


func _mk_viewer_laser_mat(core: Color, edge: Color, spd: float, energy: float, freq: float, alpha_s: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SH_LASER
	sm.set_shader_parameter("core_color", core)
	sm.set_shader_parameter("edge_color", edge)
	sm.set_shader_parameter("scroll_speed", spd)
	sm.set_shader_parameter("energy", energy)
	sm.set_shader_parameter("stripe_freq", freq)
	sm.set_shader_parameter("alpha_scale", alpha_s)
	return sm


func _tao_viewer_lasers() -> void:
	if _viewer_laser_root != null:
		return
	_viewer_laser_root = Node3D.new()
	_viewer_laser_root.name = "ViewerTokusatsuLasers"
	add_child(_viewer_laser_root)

	# 1) Volcanic Buster 60M-HP Multi-Layer GPU Plasma Hyper-Beam
	var cm_c := CylinderMesh.new(); cm_c.top_radius = 2.8; cm_c.bottom_radius = 4.0; cm_c.height = 1.0; cm_c.radial_segments = 24
	_v_beam_volc_core = MeshInstance3D.new(); _v_beam_volc_core.mesh = cm_c
	_v_beam_volc_core.material_override = _mk_viewer_laser_mat(Color(1.0, 0.99, 0.90), Color(1.0, 0.80, 0.24), 7.5, 5.4, 16.0, 0.98)
	_v_beam_volc_core.visible = false
	_viewer_laser_root.add_child(_v_beam_volc_core)

	var cm_o := CylinderMesh.new(); cm_o.top_radius = 6.2; cm_o.bottom_radius = 8.4; cm_o.height = 1.0; cm_o.radial_segments = 24
	_v_beam_volc_outer = MeshInstance3D.new(); _v_beam_volc_outer.mesh = cm_o
	_v_beam_volc_outer.material_override = _mk_viewer_laser_mat(Color(1.0, 0.88, 0.38), Color(0.18, 0.78, 1.0), 5.0, 3.8, 10.0, 0.68)
	_v_beam_volc_outer.visible = false
	_viewer_laser_root.add_child(_v_beam_volc_outer)

	var orb_m := SphereMesh.new(); orb_m.radius = 6.2; orb_m.height = 12.4
	_v_beam_volc_orb = MeshInstance3D.new(); _v_beam_volc_orb.mesh = orb_m
	_v_beam_volc_orb.material_override = _mk_viewer_laser_mat(Color(1.0, 1.0, 0.94), Color(1.0, 0.72, 0.16), 8.5, 6.2, 8.0, 0.95)
	_v_beam_volc_orb.visible = false
	_viewer_laser_root.add_child(_v_beam_volc_orb)

	var ring_m := TorusMesh.new(); ring_m.inner_radius = 5.4; ring_m.outer_radius = 7.4
	var ring_mat := _mk_viewer_laser_mat(Color(1.0, 0.94, 0.62), Color(0.20, 0.88, 1.0), 6.0, 4.6, 12.0, 0.82)
	for ri in 4:
		var sr := MeshInstance3D.new(); sr.mesh = ring_m; sr.material_override = ring_mat; sr.visible = false
		_viewer_laser_root.add_child(sr)
		_v_beam_volc_rings.append(sr)

	# 2) Twin Knee Brace Emerald Beams
	var cm_k := CylinderMesh.new(); cm_k.top_radius = 1.45; cm_k.bottom_radius = 2.05; cm_k.height = 1.0; cm_k.radial_segments = 18
	var mat_k := _mk_viewer_laser_mat(Color(0.88, 1.0, 0.92), Color(0.12, 1.0, 0.44), 9.0, 5.2, 14.0, 0.94)
	_v_beam_knee_l = MeshInstance3D.new(); _v_beam_knee_l.mesh = cm_k; _v_beam_knee_l.material_override = mat_k; _v_beam_knee_l.visible = false
	_v_beam_knee_r = MeshInstance3D.new(); _v_beam_knee_r.mesh = cm_k; _v_beam_knee_r.material_override = mat_k; _v_beam_knee_r.visible = false
	_viewer_laser_root.add_child(_v_beam_knee_l)
	_viewer_laser_root.add_child(_v_beam_knee_r)

	# 3) Anubian Head Visor Ruby Scanning Laser
	var cm_e := CylinderMesh.new(); cm_e.top_radius = 0.85; cm_e.bottom_radius = 1.25; cm_e.height = 1.0; cm_e.radial_segments = 16
	var mat_e := _mk_viewer_laser_mat(Color(1.0, 0.34, 0.22), Color(0.96, 0.03, 0.03), 10.5, 4.2, 18.0, 0.96)
	_v_beam_eye = MeshInstance3D.new(); _v_beam_eye.mesh = cm_e; _v_beam_eye.material_override = mat_e; _v_beam_eye.visible = false
	_viewer_laser_root.add_child(_v_beam_eye)


func _orient_viewer_beam(mi: MeshInstance3D, start_w: Vector3, dir_w: Vector3, length: float, rad_s: float) -> void:
	if mi == null:
		return
	var nd := dir_w.normalized()
	mi.visible = true
	mi.global_position = start_w + nd * (length * 0.5)
	mi.look_at(start_w + nd * (length + 10.0), Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mi.scale = Vector3(rad_s, length, rad_s)


func _get_viewer_muzzle(bone_name: String, fallback_pos: Vector3, fallback_dir: Vector3) -> Array:
	if _glb_skel != null:
		var bi := _glb_skel.find_bone(bone_name)
		if bi >= 0:
			var gp := _glb_skel.get_bone_global_pose(bi)
			var wpos: Vector3 = _glb_skel.global_transform * gp.origin
			var wdir: Vector3 = (_glb_skel.global_transform.basis * gp.basis.y).normalized()
			if wdir.length_squared() < 0.001:
				wdir = fallback_dir
			return [wpos, wdir]
	return [fallback_pos, fallback_dir]


func _cap_nhat_viewer_lasers() -> void:
	if _viewer_laser_root == null:
		return
	var robo_on := _using_glb and _form_target == Form.ROBO and _glb_robo_node != null and _glb_robo_node.visible
	if robo_on and _glb_skel != null and not _cli_pose_applied and (absf(_cli_head_yaw) > 0.01 or absf(_cli_head_pitch) > 0.01 or absf(_cli_waist_yaw) > 0.01):
		_cli_pose_applied = true
		var bw := _glb_skel.find_bone("Bone_Waist")
		if bw >= 0 and absf(_cli_waist_yaw) > 0.01:
			_glb_skel.set_bone_pose_rotation(bw, _glb_skel.get_bone_pose_rotation(bw) * Quaternion(Vector3.UP, deg_to_rad(_cli_waist_yaw)))
		var bh := _glb_skel.find_bone("Bone_Robo_Head")
		if bh >= 0:
			_glb_skel.set_bone_pose_rotation(bh, _glb_skel.get_bone_pose_rotation(bh) * Quaternion(Vector3.UP, deg_to_rad(_cli_head_yaw)) * Quaternion(Vector3.RIGHT, -deg_to_rad(_cli_head_pitch)))

	var show_volc := robo_on and (_active_laser_mode == "volcanic" or _volcanic_on)
	var show_knee := robo_on and _active_laser_mode == "knee"
	var show_eye := robo_on and _active_laser_mode == "eye"

	if show_volc:
		var mv := _get_viewer_muzzle("Bone_Muzzle_Volcanic", Vector3(0.0, 60.88, -17.4), Vector3(0.0, 0.0, -1.0))
		var sp: Vector3 = mv[0]; var dv: Vector3 = mv[1]
		_orient_viewer_beam(_v_beam_volc_core, sp, dv, 220.0, 1.0 + 0.12 * sin(_time_s * 36.0))
		_orient_viewer_beam(_v_beam_volc_outer, sp, dv, 220.0, 1.12 + 0.16 * cos(_time_s * 28.0))
		_v_beam_volc_orb.visible = true
		_v_beam_volc_orb.global_position = sp + dv * 2.2
		_v_beam_volc_orb.scale = Vector3.ONE * (1.05 + 0.15 * sin(_time_s * 40.0))
		for ri in _v_beam_volc_rings.size():
			var sr := _v_beam_volc_rings[ri]
			sr.visible = true
			var phase := fmod(_time_s * 1.8 + float(ri) * 0.25, 1.0)
			sr.global_position = sp + dv * (10.0 + phase * 110.0)
			sr.look_at(sr.global_position + dv * 10.0, Vector3.UP)
			sr.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			sr.scale = Vector3.ONE * (0.78 + phase * 1.25)
	else:
		_v_beam_volc_core.visible = false
		_v_beam_volc_outer.visible = false
		_v_beam_volc_orb.visible = false
		for sr in _v_beam_volc_rings:
			sr.visible = false

	if show_knee:
		var ml := _get_viewer_muzzle("Bone_Muzzle_Knee_L", Vector3(-10.22, 26.78, -17.60), Vector3(0.0, 0.0, -1.0))
		var mr := _get_viewer_muzzle("Bone_Muzzle_Knee_R", Vector3( 10.22, 26.78, -17.60), Vector3(0.0, 0.0, -1.0))
		_orient_viewer_beam(_v_beam_knee_l, ml[0], ml[1], 190.0, 1.0 + 0.12 * sin(_time_s * 42.0))
		_orient_viewer_beam(_v_beam_knee_r, mr[0], mr[1], 190.0, 1.0 + 0.12 * cos(_time_s * 42.0))
	else:
		_v_beam_knee_l.visible = false
		_v_beam_knee_r.visible = false

	if show_eye:
		var me := _get_viewer_muzzle("Bone_Muzzle_EyeLaser", Vector3(0.0, 82.6, -6.5), Vector3(0.0, 0.0, -1.0))
		_orient_viewer_beam(_v_beam_eye, me[0], me[1], 180.0, 1.0 + 0.14 * sin(_time_s * 48.0))
	else:
		_v_beam_eye.visible = false
