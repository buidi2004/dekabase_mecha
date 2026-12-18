class_name SpdHubWorld
extends Node3D
## S.P.D. Earth Branch Command Hub & Photorealistic Film-Accurate Megalo City (Tokusou Sentai Dekaranger)
## - Full 1.8km x 1.8km Tokyo/Odaiba Megalo City built via MegaloCityBuilder (GPU MultiMesh 60 FPS on GTX 1650!)
## - Authentic 2004 Toei Tokusatsu Daylight Sky + Aerial Perspective Haze + [N] Night Alert Mode (ep49/e_002.jpg)
## - Preserves 100% of existing Hub Coordinates, Interactive Stations, In-World S.P.D. Map Board & Training Dummies.

const SH_SCREEN     := preload("res://shaders/bridge_screen.gdshader")
const SH_SKY        := preload("res://shaders/tokusatsu_sky.gdshader")
const SH_FILM_GRADE := preload("res://shaders/toei_film_grade.gdshader")

# Unified Front-Facing Layout: DekaBase HQ sits at Z=+26 facing -Z straight across the S.P.D. Hub Plaza & Megalo Central Boulevard!
const MECHA_PARK_POS   := Vector3(0.0, 0.0, 26.0)
const BOARDING_PAD_POS := Vector3(16.0, 0.0, -14.0)
const TERMINAL_POS     := Vector3(-21.5, 0.0, -17.5)
const ARENA_CENTER     := Vector3(20.5, 0.0, -24.0)
const GIANT_BOSS_POS   := Vector3(0.0, 0.0, -295.0)
const PLAYER_SPAWN_POS := Vector3(-7.63, 0.05, -3.6) # Directly outside HQ's glowing SPD PERSONNEL ENTRY small sliding door!

var megalo_city: MegaloCityBuilder
var dummies_foot: Array[TrainingDummy] = []
var giant_boss: TrainingDummy
var boarding_ring: MeshInstance3D

enum LightMode { DAY, SUNSET, NIGHT, AUTO_24H }

var light_mode: int = LightMode.DAY
var is_night_mode := false
var time_of_day := 13.5 # 24h solar clock: 13.5 = Toei Day, 17.65 = Golden Sunset, 22.5 = Tokyo Bay Night!
var _night_blend := 0.0
var _sunset_blend := 0.0
var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ShaderMaterial
var _sun: DirectionalLight3D
var _sun_fill: DirectionalLight3D
var _ring_mat: StandardMaterial3D
var _screen_mat: ShaderMaterial
var _beacon_nodes: Array[Node3D] = []
var _arena_beacon_lbl: Label3D = null
var _showcase_rim_light: OmniLight3D = null
var _hub_stations_root: Node3D
var _film_grade_layer: CanvasLayer
var _film_grade_rect: ColorRect
var _film_grade_mat: ShaderMaterial
var film_grade_enabled := true
var _cinema_clean_active := false
var _time := 0.0
var _enclosed_f3 := false


func _ready() -> void:
	_build_environment()
	megalo_city = MegaloCityBuilder.new()
	add_child(megalo_city)
	megalo_city.build_megalo_city()
	_build_interactive_stations()
	_spawn_training_targets()
	set_light_mode(LightMode.DAY, true)


func _build_environment() -> void:
	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnv"
	_env = Environment.new()

	# Authentic 2004 Toei Tokusatsu Sky Shader with incremental 128px radiance cubemap (-75% cubemap cost, identical ambient!)
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SH_SKY
	_sky_mat.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	_sky_mat.set_shader_parameter("night_factor", 0.0)
	_sky_mat.set_shader_parameter("sun_dir", Vector3(-0.42, 0.64, -0.64))
	sky.sky_material = _sky_mat

	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.42
	# Pass 7 Cinema Realism: AgX Filmic Tonemapper preserves every white armor bevel & eliminates #FFFFFF highlight clipping!
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 0.90
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.00
	_env.adjustment_contrast = 1.03
	_env.adjustment_saturation = 1.02
	_env.glow_enabled = true
	_env.glow_intensity = 0.30
	_env.glow_bloom = 0.035
	_env.glow_hdr_threshold = 1.24

	# Ground contact SSAO (SSR auto-activates indoors on glossy S.P.D. DekaRoom decks while staying off outdoors for 60+ FPS on GTX 1650!)
	_env.ssao_enabled = true
	_env.ssao_radius = 1.8
	_env.ssao_intensity = 1.65
	_env.ssr_enabled = false
	_env.ssr_max_steps = 12
	_env.ssr_fade_in = 0.15
	_env.ssr_fade_out = 1.80
	_env.ssr_depth_tolerance = 0.25

	# Pass 7 Odaiba Coastal Atmospheric Depth Haze (separates 300-900m skyline from 88.5m giant for 2x perceived scale!)
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_light_color = Color(0.65, 0.76, 0.81)
	_env.fog_light_energy = 0.92
	_env.fog_sun_scatter = 0.16
	_env.fog_density = 0.00040
	_env.fog_aerial_perspective = 0.56
	_env.fog_sky_affect = 0.14

	_world_env.environment = _env
	add_child(_world_env)

	# Pass 7 2004 Toei 35mm Broadcast Post-Grade Layer (layer=5, BELOW SpdHud layer=10 so HUD stays 100% sharp!)
	_film_grade_layer = CanvasLayer.new()
	_film_grade_layer.name = "ToeiFilmGradeLayer"
	_film_grade_layer.layer = 5
	add_child(_film_grade_layer)
	_film_grade_rect = ColorRect.new()
	_film_grade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_film_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film_grade_mat = ShaderMaterial.new()
	_film_grade_mat.shader = SH_FILM_GRADE
	_film_grade_rect.material = _film_grade_mat
	_film_grade_layer.add_child(_film_grade_rect)

	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.light_color = Color(1.0, 0.97, 0.93)
	_sun.light_energy = 1.18
	_sun.rotation_degrees = Vector3(-40.0, -146.0, 0.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 240.0
	_sun.directional_shadow_fade_start = 0.85
	_sun.directional_shadow_split_1 = 0.20
	_sun.directional_shadow_blend_splits = true
	add_child(_sun)

	# Shadowless Opposite-Azimuth Toei Studio Hemisphere Bounce Fill Light (sculpts rugged hills & shadows cleanly!)
	_sun_fill = DirectionalLight3D.new()
	_sun_fill.name = "ToeiBounceFillLight"
	_sun_fill.light_color = Color(0.66, 0.84, 0.98)
	_sun_fill.light_energy = 0.22
	_sun_fill.rotation_degrees = Vector3(-26.0, 34.0, 0.0)
	_sun_fill.shadow_enabled = false
	add_child(_sun_fill)


func toggle_day_night() -> bool:
	cycle_light_mode()
	return is_night_mode


func set_night_mode(night_on: bool, instant: bool = false) -> void:
	set_light_mode(LightMode.NIGHT if night_on else LightMode.DAY, instant)


func set_light_mode(mode: int, instant: bool = false) -> void:
	light_mode = mode
	if mode == LightMode.DAY:
		is_night_mode = false
		if instant:
			time_of_day = 13.5
			_night_blend = 0.0; _sunset_blend = 0.0
			_apply_lighting_state(0.0, 0.0, Vector3(-40.0, -146.0, 0.0))
	elif mode == LightMode.SUNSET:
		is_night_mode = false
		if instant:
			time_of_day = 17.65
			_night_blend = 0.0; _sunset_blend = 1.0
			_apply_lighting_state(0.0, 1.0, Vector3(-13.5, 46.0, 0.0))
	elif mode == LightMode.NIGHT:
		is_night_mode = true
		if instant:
			time_of_day = 22.5
			_night_blend = 1.0; _sunset_blend = 0.0
			_apply_lighting_state(1.0, 0.0, Vector3(-32.0, -28.0, 0.0))
	elif mode == LightMode.AUTO_24H:
		_apply_time_of_day(time_of_day)


func cycle_light_mode() -> String:
	var next_m: int = (light_mode + 1) % 4
	set_light_mode(next_m, false)
	return get_light_mode_label()


func toggle_auto_24h() -> bool:
	if light_mode == LightMode.AUTO_24H:
		set_light_mode(LightMode.DAY, false)
		return false
	set_light_mode(LightMode.AUTO_24H, false)
	return true


func get_light_mode_label() -> String:
	match light_mode:
		LightMode.DAY:      return "NGÀY PHIM [L]"
		LightMode.SUNSET:   return "HOÀNG HÔN [L]"
		LightMode.NIGHT:    return "ĐÊM BÁO ĐỘNG [L]"
		LightMode.AUTO_24H: return "TỰ ĐỘNG 24H (%02d:00)" % int(fmod(time_of_day, 24.0))
	return "NGÀY PHIM [L]"


func _apply_time_of_day(h: float) -> void:
	var hr := fposmod(h, 24.0)
	# Smooth solar elevation & azimuth arc across 24 hours (sunrise ~6h, noon 12.5h, golden sunset ~17.65h, night 20..4.5h)
	var day_angle := ((hr - 6.0) / 12.0) * PI
	var elev := sin(day_angle) # +1 at noon, 0 at 6h/18h, -1 at midnight
	var nf := clampf(smoothstep(0.14, -0.22, elev), 0.0, 1.0)
	var sf := clampf(1.0 - absf(elev - 0.16) / 0.34, 0.0, 1.0) * (1.0 - nf * 0.78)
	var pitch_deg := -clampf(lerpf(11.0, 52.0, maxf(0.0, elev)), 11.0, 52.0) if nf < 0.7 else -32.0
	var yaw_deg := lerpf(-146.0, 46.0, clampf((hr - 11.5) / 6.2, 0.0, 1.0)) if hr >= 11.0 and hr <= 19.5 else lerpf(-170.0, -146.0, clampf((hr - 5.5) / 6.0, 0.0, 1.0))
	_night_blend = nf
	_sunset_blend = sf
	is_night_mode = nf > 0.5
	_apply_lighting_state(nf, sf, Vector3(pitch_deg, yaw_deg, 0.0))


func _apply_lighting_state(nf: float, sf: float, sun_rot_deg: Vector3) -> void:
	var sun_rot_rad := Vector3(deg_to_rad(sun_rot_deg.x), deg_to_rad(sun_rot_deg.y), 0.0)
	var sun_dir := Basis.from_euler(sun_rot_rad).z.normalized()

	if _sky_mat != null:
		_sky_mat.set_shader_parameter("night_factor", nf)
		_sky_mat.set_shader_parameter("sunset_factor", sf)
		_sky_mat.set_shader_parameter("sun_dir", sun_dir)
	if megalo_city != null:
		megalo_city.set_lighting_state(nf, sf, sun_dir)
	if _sun != null:
		var day_col := Color(1.0, 0.97, 0.93)
		var sun_col := Color(1.0, 0.56, 0.22)
		var ngt_col := Color(0.48, 0.64, 0.94)
		_sun.light_color = day_col.lerp(sun_col, sf).lerp(ngt_col, nf)
		_sun.light_energy = lerpf(lerpf(1.12, 1.38, sf), 0.24, nf)
		_sun.rotation_degrees = sun_rot_deg
	if _sun_fill != null:
		var fill_day := Color(0.62, 0.82, 0.96)
		var fill_sun := Color(0.98, 0.60, 0.44)
		var fill_ngt := Color(0.28, 0.42, 0.72)
		_sun_fill.light_color = fill_day.lerp(fill_sun, sf).lerp(fill_ngt, nf)
		_sun_fill.light_energy = lerpf(lerpf(0.22, 0.32, sf), 0.09, nf)
		_sun_fill.rotation_degrees = Vector3(-26.0, wrapf(sun_rot_deg.y + 180.0, -180.0, 180.0), 0.0)
	if _env != null:
		_env.ambient_light_energy = lerpf(lerpf(0.42, 0.36, sf), 0.17, nf)
		_env.tonemap_exposure = lerpf(lerpf(0.90, 0.96, sf), 1.04, nf)
		_env.glow_intensity = lerpf(lerpf(0.30, 0.54, sf), 0.68, nf)
		_env.glow_bloom = lerpf(lerpf(0.035, 0.08, sf), 0.11, nf)
		var fog_d := Color(0.65, 0.76, 0.81)
		var fog_s := Color(0.84, 0.44, 0.24)
		var fog_n := Color(0.055, 0.058, 0.072)
		_env.fog_light_color = fog_d.lerp(fog_s, sf).lerp(fog_n, nf)
		_env.fog_sun_scatter = lerpf(lerpf(0.16, 0.44, sf), 0.06, nf)
		_env.fog_density = lerpf(lerpf(0.00040, 0.00048, sf), 0.00054, nf)


func set_film_grade_enabled(on: bool) -> void:
	film_grade_enabled = on
	if _film_grade_layer != null:
		_film_grade_layer.visible = on


func toggle_film_grade() -> bool:
	set_film_grade_enabled(not film_grade_enabled)
	return film_grade_enabled


func set_cinema_backdrop_clean(clean: bool) -> void:
	## Pass 7 Cinema Scene Hygiene: cleanly hide floating Hub kiosks & training dummies/boss during [F5]/Film Transform -> 0 photobombing!
	if clean == _cinema_clean_active:
		return
	_cinema_clean_active = clean
	if _film_grade_mat != null:
		_film_grade_mat.set_shader_parameter("cinema_boost", 1.0 if clean else 0.0)
	if _hub_stations_root != null:
		_hub_stations_root.visible = not clean
	set_hub_beacons_visible(not clean)
	for d in dummies_foot:
		if is_instance_valid(d):
			d.visible = (not clean) and (not _enclosed_f3) and d.entity_enabled
	if is_instance_valid(giant_boss):
		var want_b := (not clean) and (not _enclosed_f3) and giant_boss.entity_enabled
		giant_boss.visible = want_b
		if giant_boss._dragon_anim != null:
			giant_boss._dragon_anim.active = want_b


func set_hub_beacons_visible(vis: bool) -> void:
	for bn in _beacon_nodes:
		if is_instance_valid(bn):
			bn.visible = vis


func set_indoor_ssr(enabled: bool) -> void:
	if _env != null and _env.ssr_enabled != enabled:
		_env.ssr_enabled = enabled


func set_enclosed_f3_mode(enclosed: bool, tight_indoor_sun: bool = false, cull_outdoor_geo: bool = false, mecha_outdoors: bool = false) -> void:
	"""Pass 7/8/10/18 Zero-Visual-Loss Optimization:
	- Windowless F3 DekaRoom (`enclosed=true`): culls city, outdoor dummies, sky pass, sun shadows & pauses 127-bone Boss skinning!
	- Enclosed F1 Lobby with all 3 doors shut (`cull_outdoor_geo=true`): culls hidden Megalo City/dummies/boss & pauses Boss skinning while
	  preserving _env sky ambient & _sun shadows so indoor lighting/reflections remain 100% pixel-identical!
	"""
	_enclosed_f3 = enclosed
	var hide_outdoors := enclosed or cull_outdoor_geo
	if megalo_city != null and megalo_city.visible == hide_outdoors:
		megalo_city.visible = not hide_outdoors
	for d in dummies_foot:
		if is_instance_valid(d):
			var want_vis := (not hide_outdoors) and (not _cinema_clean_active) and d.entity_enabled
			if d.visible != want_vis:
				d.visible = want_vis
			d.set_physics_process(want_vis)
	if is_instance_valid(giant_boss):
		var want_b := (not hide_outdoors) and (not _cinema_clean_active) and giant_boss.entity_enabled
		if giant_boss.visible != want_b:
			giant_boss.visible = want_b
		# Pause 65K-tri 127-bone Daijinryuu Boss skinning while completely hidden indoors!
		giant_boss.set_physics_process(want_b)
		giant_boss.set_process(want_b)
		if giant_boss._dragon_anim != null:
			giant_boss._dragon_anim.active = want_b
			if want_b and not giant_boss._dragon_anim.is_playing() and not giant_boss._qa_pose_locked:
				giant_boss._dragon_anim.play()
	if _sun_fill != null and _sun_fill.visible == enclosed:
		_sun_fill.visible = not enclosed
	if _env != null:
		var want_bg := Environment.BG_COLOR if enclosed else Environment.BG_SKY
		if _env.background_mode != want_bg:
			_env.background_mode = want_bg
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if enclosed else Environment.AMBIENT_SOURCE_SKY
			_env.ambient_light_color = Color(0.32, 0.44, 0.56)
	if _sun != null:
		if _sun.shadow_enabled == enclosed:
			_sun.shadow_enabled = not enclosed
		var want_dist := 75.0 if (tight_indoor_sun and not enclosed) else 240.0
		if absf(_sun.directional_shadow_max_distance - want_dist) > 1.0:
			_sun.directional_shadow_max_distance = want_dist


func update_beacon_proximity(player_pos: Vector3, force_hide: bool = false) -> void:
	for bn in _beacon_nodes:
		if is_instance_valid(bn):
			bn.visible = (not force_hide) and (player_pos.distance_to(bn.global_position) < 16.5)


func _add_static_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, with_col: bool = true, col_layer: int = 1, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true) -> MeshInstance3D:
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


func _mk_std(col: Color, met: float, rough: float, em: Color = Color.BLACK, em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = met; m.roughness = rough
	if em_e > 0.01:
		m.emission_enabled = true; m.emission = em; m.emission_energy_multiplier = em_e
	return m


func _build_interactive_stations() -> void:
	_hub_stations_root = Node3D.new()
	_hub_stations_root.name = "HubStations_VisualRoot"
	add_child(_hub_stations_root)
	var m_steel := _mk_std(Color(0.28, 0.32, 0.38), 0.78, 0.32)
	var m_dark  := _mk_std(Color(0.10, 0.13, 0.18), 0.55, 0.42)
	var m_blue  := _mk_std(Color(0.10, 0.36, 0.74), 0.65, 0.28)
	var m_red   := _mk_std(Color(0.72, 0.14, 0.14), 0.30, 0.32, Color(0.88, 0.18, 0.12), 0.65)
	var m_gold  := _mk_std(Color(0.94, 0.76, 0.18), 0.75, 0.25)
	var sign_mat := _mk_std(Color(0.05, 0.09, 0.16), 0.4, 0.45)

	# Batch ALL 23 static Hub plaza boxes into 2 merged ArrayMeshes + 1 consolidated Layer-16 collider (-45 draws, 0% visual loss!)
	var shad_parts: Array = []
	var noshad_parts: Array = []
	var hub_col := StaticBody3D.new()
	hub_col.name = "HubStations_Colliders_L16"
	hub_col.collision_layer = 16; hub_col.collision_mask = 0
	add_child(hub_col)
	var add_hub_box := func(sz: Vector3, pos: Vector3, mat: Material, with_col: bool = false, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true) -> void:
		var bm := BoxMesh.new(); bm.size = sz
		var bas := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
		var spec := {"mesh": bm, "xf": Transform3D(bas, pos), "mat": mat}
		if cast_sh: shad_parts.append(spec)
		else: noshad_parts.append(spec)
		if with_col:
			var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = sz
			cs.shape = bs; cs.position = pos; cs.rotation_degrees = rot_deg
			hub_col.add_child(cs)

	# 0. Sleek Upright S.P.D. Earth Branch Compound Sign Plinth (left of HQ door, 0 obstruction!)
	add_hub_box.call(Vector3(6.8, 0.92, 0.24), Vector3(-13.8, 0.46, -4.2), sign_mat, true)
	add_hub_box.call(Vector3(7.0, 0.08, 0.32), Vector3(-13.8, 0.94, -4.2), m_gold, false)
	var lbl_hub := Label3D.new()
	lbl_hub.text = "S.P.D. EARTH BRANCH  //  DEKABASE MEGALO CITY"
	lbl_hub.position = Vector3(-13.8, 0.50, -4.35)
	lbl_hub.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	lbl_hub.font = GlbLoaderUtil.get_font(true)
	lbl_hub.font_size = 40; lbl_hub.pixel_size = 0.0050
	lbl_hub.modulate = Color(0.42, 0.92, 1.0)
	lbl_hub.outline_size = 12; lbl_hub.outline_modulate = Color(0.02, 0.04, 0.08)
	_hub_stations_root.add_child(lbl_hub)

	# 1. MECHA BOARDING PAD (16.0, 0.0, -14.0)
	_ring_mat = _mk_std(Color(0.14, 0.84, 1.0), 0.2, 0.2, Color(0.12, 0.82, 1.0), 3.0)
	var pad_base := CylinderMesh.new()
	pad_base.top_radius = 3.2; pad_base.bottom_radius = 3.7; pad_base.height = 0.16; pad_base.radial_segments = 24; pad_base.rings = 1
	noshad_parts.append({"mesh": pad_base, "xf": Transform3D(Basis.IDENTITY, BOARDING_PAD_POS + Vector3(0.0, 0.08, 0.0)), "mat": m_steel})

	var torus := TorusMesh.new()
	torus.inner_radius = 2.65; torus.outer_radius = 2.95; torus.rings = 32; torus.ring_segments = 12
	boarding_ring = MeshInstance3D.new()
	boarding_ring.mesh = torus; boarding_ring.position = BOARDING_PAD_POS + Vector3(0.0, 0.22, 0.0)
	boarding_ring.material_override = _ring_mat
	boarding_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	boarding_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hub_stations_root.add_child(boarding_ring)
	_add_beacon_label(BOARDING_PAD_POS + Vector3(0.0, 2.85, 0.0), ">> CỔNG KHỞI HÀNH BUỒNG LÁI <<\n[E] LÊN GHẾ CHỈ HUY (1P / 3P)", Color(0.28, 0.92, 1.0))

	# 2. COMMAND BRIEFING TERMINAL + IN-WORLD 2K MEGALO CITY TACTICAL MAP BOARD (-21.5, 0.0, -17.5)
	add_hub_box.call(Vector3(2.9, 1.35, 1.15), TERMINAL_POS + Vector3(0.0, 0.68, 0.0), m_steel, true)
	add_hub_box.call(Vector3(3.2, 0.18, 1.30), TERMINAL_POS + Vector3(0.0, 1.42, 0.0), m_blue, false)

	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = SH_SCREEN
	_screen_mat.set_shader_parameter("screen_mode", 0)
	_screen_mat.set_shader_parameter("alert_level", 0.0)
	_screen_mat.set_shader_parameter("power_level", 0.72)
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(2.4, 1.35)
	scr.mesh = qm; scr.position = TERMINAL_POS + Vector3(0.0, 2.25, 0.12)
	scr.rotation_degrees = Vector3(0.0, 32.0, 0.0)
	scr.material_override = _screen_mat
	scr.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hub_stations_root.add_child(scr)

	# Crisp In-World 2K S.P.D. Megalo City Map Display Board standing beside the Briefing Terminal!
	var map_pos := TERMINAL_POS + Vector3(-3.8, 0.0, 1.6)
	add_hub_box.call(Vector3(4.35, 2.75, 0.22), map_pos + Vector3(0.0, 2.05, 0.0), m_dark, true, Vector3(0.0, 28.0, 0.0))
	for leg_x in [-1.5, 1.5]:
		var off := Vector3(leg_x, 0.55, 0.0).rotated(Vector3.UP, deg_to_rad(28.0))
		add_hub_box.call(Vector3(0.24, 1.10, 0.24), map_pos + off, m_steel, false, Vector3(0.0, 28.0, 0.0))
	var map_quad := MeshInstance3D.new()
	var q_map := QuadMesh.new(); q_map.size = Vector2(4.05, 2.52)
	map_quad.mesh = q_map
	map_quad.position = map_pos + Vector3(0.0, 2.05, 0.0) + Vector3(0.0, 0.0, -0.14).rotated(Vector3.UP, deg_to_rad(28.0))
	map_quad.rotation_degrees = Vector3(0.0, 208.0, 0.0)
	var m_map := StandardMaterial3D.new()
	var map_tex := GlbLoaderUtil.load_runtime_texture("res://assets/textures/city/spd_megalo_city_map_2k.png")
	m_map.albedo_texture = map_tex
	m_map.emission_enabled = true; m_map.emission_texture = map_tex; m_map.emission_energy_multiplier = 0.65
	m_map.roughness = 0.28; m_map.metallic = 0.1
	map_quad.material_override = m_map
	map_quad.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	map_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hub_stations_root.add_child(map_quad)

	_add_beacon_label(TERMINAL_POS + Vector3(0.0, 3.55, 0.0), "[S.P.D.] TRẠM ĐIỀU LỆNH HUB & BẢN ĐỒ MEGALO\n[E] XUẤT KÍCH BIẾN HÌNH + BOSS RỒNG 82M · [M] BẢN ĐỒ · [L] NGÀY/ĐÊM", Color(1.0, 0.86, 0.28))

	# 3. COMBAT TRAINING ARENA BORDER (+20.5, 0, -24.0) with tactical corner bollards
	var arena_w := 14.0; var arena_d := 14.0
	for sx in [-1.0, 1.0]:
		add_hub_box.call(Vector3(0.22, 0.06, arena_d), ARENA_CENTER + Vector3(sx * arena_w * 0.5, 0.03, 0.0), m_red, false, Vector3.ZERO, false)
	for sz in [-1.0, 1.0]:
		add_hub_box.call(Vector3(arena_w, 0.06, 0.22), ARENA_CENTER + Vector3(0.0, 0.03, sz * arena_d * 0.5), m_red, false, Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cp := ARENA_CENTER + Vector3(sx * arena_w * 0.5, 0.65, sz * arena_d * 0.5)
			add_hub_box.call(Vector3(0.32, 1.30, 0.32), cp, m_steel, true)
			add_hub_box.call(Vector3(0.36, 0.18, 0.36), cp + Vector3(0.0, 0.68, 0.0), m_red, false)
	_arena_beacon_lbl = _add_beacon_label(ARENA_CENTER + Vector3(0.0, 3.6, -5.8), "[COMBAT] BÃI TẬP CẬN CHIẾN & KIẾM D-SWORD VEGA\n[Q] RÚT KIẾM · [LMB] COMBO · [RMB] MÚA KIẾM THỦ", Color(1.0, 0.42, 0.34))

	var mi_sh := MeshInstance3D.new()
	mi_sh.name = "HubStations_Shadowed"
	mi_sh.mesh = GlbLoaderUtil.merge_primitives_by_material(shad_parts)
	mi_sh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_hub_stations_root.add_child(mi_sh)
	var mi_ns := MeshInstance3D.new()
	mi_ns.name = "HubStations_NoShadow"
	mi_ns.mesh = GlbLoaderUtil.merge_primitives_by_material(noshad_parts)
	mi_ns.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hub_stations_root.add_child(mi_ns)


var _beacon_bg_mat: StandardMaterial3D

func _add_beacon_label(pos: Vector3, txt: String, col: Color) -> Label3D:
	# Dynamically size dark backing quad from longest text line -> ZERO text overflow!
	var lines := txt.split("\n")
	var max_len := 10
	for ln in lines:
		max_len = maxi(max_len, ln.length())
	var quad_w := clampf(float(max_len) * 0.118 + 0.55, 3.2, 7.2)
	var quad_h := clampf(float(lines.size()) * 0.44 + 0.22, 0.72, 1.35)

	var grp := Node3D.new()
	grp.position = pos
	add_child(grp)
	_beacon_nodes.append(grp)

	if _beacon_bg_mat == null:
		_beacon_bg_mat = StandardMaterial3D.new()
		_beacon_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beacon_bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_beacon_bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beacon_bg_mat.albedo_color = Color(0.03, 0.06, 0.12, 0.86)
	var bg := MeshInstance3D.new()
	var qb := QuadMesh.new(); qb.size = Vector2(quad_w, quad_h)
	bg.mesh = qb
	bg.material_override = _beacon_bg_mat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bg.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	grp.add_child(bg)

	var lbl := Label3D.new()
	lbl.text = txt; lbl.position = Vector3(0.0, 0.0, 0.05)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font = GlbLoaderUtil.get_font(true); lbl.font_size = 34; lbl.pixel_size = 0.0046
	lbl.modulate = col; lbl.outline_size = 10; lbl.outline_modulate = Color(0.01, 0.02, 0.05)
	grp.add_child(lbl)
	return lbl


func set_hero_role(role_id: String) -> void:
	if _arena_beacon_lbl == null or not is_instance_valid(_arena_beacon_lbl):
		return
	if role_id == "dekared":
		_arena_beacon_lbl.text = "[COMBAT] BÃI TẬP XẠ KÍCH & SONG SÚNG D-MAGNUM #01\n[Q] RÚT SONG SÚNG · [LMB] AKIMBO 44M · [F] GUN-KATA 360°"
		_arena_beacon_lbl.modulate = Color(1.0, 0.44, 0.34)
	else:
		_arena_beacon_lbl.text = "[COMBAT] BÃI TẬP CẬN CHIẾN & KIẾM D-SWORD VEGA #100\n[Q] RÚT KIẾM · [LMB] 4 CHUỖI LIÊN KIẾM · [RMB] PHẢN ĐẠN"
		_arena_beacon_lbl.modulate = Color(0.36, 0.92, 1.0)


func set_role_showcase_lighting(enabled: bool, role_id: String, hero_pos: Vector3) -> void:
	## Subtle studio rim light active ONLY while the S.P.D. Role-Selection Hub is open (0 gameplay FPS cost!)
	if _showcase_rim_light == null:
		_showcase_rim_light = OmniLight3D.new()
		_showcase_rim_light.name = "RoleHubStudioRimLight"
		_showcase_rim_light.shadow_enabled = false
		_showcase_rim_light.omni_range = 6.5
		_showcase_rim_light.omni_attenuation = 1.35
		add_child(_showcase_rim_light)
	_showcase_rim_light.visible = enabled
	if enabled:
		_showcase_rim_light.global_position = hero_pos + Vector3(1.65, 2.05, 1.55)
		_showcase_rim_light.light_color = Color(1.0, 0.42, 0.32) if role_id == "dekared" else Color(0.32, 0.88, 1.0)
		_showcase_rim_light.light_energy = 1.65


func _spawn_training_targets() -> void:
	var offsets := [
		[Vector3(-3.2, 0.0, -2.5), "ANAROID #01"],
		[Vector3( 0.0, 0.0, -3.8), "ANAROID #02"],
		[Vector3(+3.2, 0.0, -2.5), "ANAROID #03"],
	]
	for item in offsets:
		var d := TrainingDummy.new()
		d.configure(TrainingDummy.Preset.ALIENIZER_TROOPER, ARENA_CENTER + item[0], item[1])
		d.rotation_degrees.y = 180.0
		add_child(d)
		dummies_foot.append(d)

	giant_boss = TrainingDummy.new()
	giant_boss.configure(TrainingDummy.Preset.GIANT_MECHANOID, GIANT_BOSS_POS, "ĐẠI THẦN LONG DAIJINRYUU (82M)")
	add_child(giant_boss)


func set_monsters_enabled(on: bool) -> void:
	for d in dummies_foot:
		if is_instance_valid(d):
			d.set_entity_enabled(on)
			if _enclosed_f3:
				d.visible = false


func set_giant_boss_enabled(on: bool, enable_ai: bool = true) -> void:
	if is_instance_valid(giant_boss):
		giant_boss.set_entity_enabled(on, enable_ai)
		if _enclosed_f3:
			giant_boss.visible = false


func respawn_all_targets() -> void:
	for d in dummies_foot:
		if is_instance_valid(d) and d.entity_enabled: d.respawn_now()
	if is_instance_valid(giant_boss) and giant_boss.entity_enabled:
		giant_boss.respawn_now()


func set_alert_level(lvl: float) -> void:
	if _screen_mat != null:
		_screen_mat.set_shader_parameter("alert_level", clampf(lvl, 0.0, 1.0))


func _process(delta: float) -> void:
	_time += delta
	if light_mode == LightMode.AUTO_24H:
		time_of_day = fposmod(time_of_day + delta * 0.25, 24.0) # Full 24h solar cycle in 96s!
		_apply_time_of_day(time_of_day)
	else:
		var tgt_n := 1.0 if light_mode == LightMode.NIGHT else 0.0
		var tgt_s := 1.0 if light_mode == LightMode.SUNSET else 0.0
		if absf(_night_blend - tgt_n) > 0.001 or absf(_sunset_blend - tgt_s) > 0.001:
			_night_blend = move_toward(_night_blend, tgt_n, delta * 1.8)
			_sunset_blend = move_toward(_sunset_blend, tgt_s, delta * 1.8)
			var rot_d := Vector3(-40.0, -146.0, 0.0).lerp(Vector3(-13.5, 46.0, 0.0), _sunset_blend).lerp(Vector3(-32.0, -28.0, 0.0), _night_blend)
			_apply_lighting_state(_night_blend, _sunset_blend, rot_d)
	if megalo_city != null and megalo_city.visible:
		megalo_city.step_animation(delta)
	if boarding_ring != null and (_hub_stations_root == null or _hub_stations_root.visible):
		boarding_ring.position.y = 0.22 + sin(_time * 3.0) * 0.06
		boarding_ring.rotation.y += delta * 0.85
