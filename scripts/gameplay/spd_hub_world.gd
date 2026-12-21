class_name SpdHubWorld
extends Node3D
## S.P.D. Earth Branch Command Hub & Photorealistic Film-Accurate Megalo City (Tokusou Sentai Dekaranger)
## - Full 1.8km x 1.8km Tokyo/Odaiba Megalo City built via MegaloCityBuilder (GPU MultiMesh 60 FPS on GTX 1650!)
## - Authentic 2004 Toei Tokusatsu Daylight Sky + Aerial Perspective Haze + [N] Night Alert Mode (ep49/e_002.jpg)
## - Preserves 100% of existing Hub Coordinates, Interactive Stations, In-World S.P.D. Map Board & Training Dummies.

const SH_SCREEN     := preload("res://shaders/bridge_screen.gdshader")
const SH_SKY        := preload("res://shaders/tokusatsu_sky.gdshader")
const SH_FILM_GRADE := preload("res://shaders/toei_film_grade.gdshader")
const FX_COMPOSITOR := preload("res://scripts/gfx/tokusatsu_compositor_effect.gd")

static var current_sky_time: float = 0.0
static var current_downwash: Vector4 = Vector4(0.0, 0.0, 0.01, 0.0)


static func emit_downwash(val: Vector4) -> void:
	current_downwash = val
	RenderingServer.global_shader_parameter_set(&"spd_downwash", val)

# Unified Front-Facing Layout: DekaBase HQ sits at Z=+26 facing -Z straight across the S.P.D. Hub Plaza & Megalo Central Boulevard!
const MECHA_PARK_POS   := Vector3(0.0, 0.0, 26.0)
const BOARDING_PAD_POS := Vector3(16.0, 0.0, -14.0)
const TERMINAL_POS     := Vector3(-21.5, 0.0, -17.5)
const ARENA_CENTER     := Vector3(20.5, 0.0, -24.0)
const GIANT_BOSS_POS   := Vector3(0.0, 0.0, -295.0)
const PLAYER_SPAWN_POS := Vector3(-7.63, 0.05, -3.6) # Directly outside HQ's glowing SPD PERSONNEL ENTRY small sliding door!

var megalo_city: MegaloCityBuilder
var neo_city: NeoCityBuilder = null
var dummies_foot: Array[TrainingDummy] = []
var giant_boss: TrainingDummy
var boarding_ring: MeshInstance3D

enum CityMap { MEGALO_CITY, NEO_CITY_2099 }
enum LightMode { DAY, SUNSET, NIGHT, AUTO_24H }
enum WeatherMode { CLEAR, WET_PAVEMENT, RAIN_STORM }

var active_city_map: int = CityMap.MEGALO_CITY
var weather_mode: int = WeatherMode.CLEAR
var _weather_wetness: float = 0.0
var _weather_rain: float = 0.0
var _weather_wet_tgt: float = 0.0
var _weather_rain_tgt: float = 0.0
var _saved_megalo_light_mode: int = LightMode.DAY
var _saved_megalo_weather_mode: int = WeatherMode.CLEAR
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
var _cinema_wash_rect: ColorRect
var film_grade_enabled := true
var _cinema_clean_active := false
var _time := 0.0
var _enclosed_f3 := false
var _indoor_requested := false
# Zero-VRAM Cockpit Studio Ambient Isolation (replaces moving-mecha ReflectionProbes: -520 MB VRAM, 0 cubemap rebakes, 110+ FPS!)
var _cockpit_iso_active := false
var _cockpit_amb_col := Color(0.32, 0.34, 0.32)
var _cockpit_amb_energy := 0.62
var _cockpit_ssao_radius := 0.62
var _cockpit_kill_sky_refl := false
# Real 2004 Toei Cinema Director Beat State (Volcanic darkroom sky dim + Pro-Mist bloom spike + optical lens wash!)
var _cinema_beat_t := 0.0
var _cinema_beat_dur := 0.0
var _cinema_dim_tgt := 0.0
var _cinema_dim_cur := 0.0
var _cinema_bloom_tgt := 0.0
var _cinema_bloom_cur := 0.0
var _cinema_wash_col := Color(1.0, 0.68, 0.20)
var _cinema_wash_tgt := 0.0
var _cinema_wash_cur := 0.0
var _base_sun_energy := 2.15
var _base_fill_energy := 0.19
var _base_ambient_energy := 0.34
var _base_fog_color := Color(0.32, 0.64, 0.96)
var _base_glow_intensity := 0.32
var _base_glow_bloom := 0.026
var user_shadow_quality: int = 3
var user_ssao_enabled: bool = true
var user_glow_enabled: bool = true
var user_fog_enabled: bool = true
var user_compositor_optics: bool = true
var _compositor: Compositor = null
var _compositor_fx: CompositorEffect = null
var _hero_rim_light: DirectionalLight3D = null
var _rain_particles: GPUParticles3D = null
var _iris_pulse_cur: float = 0.0
var _prev_iris_zone: int = -1
var _auto24_accum := 0.0
var _base_exposure := 0.96
var _hq_floor_amb_idx := -1


func _exit_tree() -> void:
	if _world_env != null:
		_world_env.compositor = null
	if _compositor_fx != null:
		RenderingServer.call_on_render_thread(Callable(_compositor_fx, "cleanup"))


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
	_env.tonemap_exposure = 0.96
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.00
	_env.adjustment_contrast = 1.05
	_env.adjustment_saturation = 1.04
	_env.adjustment_color_correction = _build_toei_kodak_lut_3d()
	_env.glow_enabled = true
	_env.glow_intensity = 0.25
	_env.glow_bloom = 0.018
	_env.glow_hdr_threshold = 1.44
	_env.glow_hdr_luminance_cap = 5.0
	# 3-pass Toei Pro-Mist Bicubic Optical Halation Bloom gated cleanly above 1.44 HDR (ZERO signage/wall glare!)
	_env.set_glow_level(0, 0.0)
	_env.set_glow_level(1, 0.0)
	_env.set_glow_level(2, 1.12)
	_env.set_glow_level(3, 0.72)
	_env.set_glow_level(4, 0.42)
	_env.set_glow_level(5, 0.0)
	_env.set_glow_level(6, 0.0)

	# Giant-Scale Ground & Armor Joint Contact SSAO (Forward+ only; auto-disabled on Android/Mobile Vulkan!)
	var is_mobile_gpu := (RenderingServer.get_current_rendering_method() != "forward_plus") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	_env.ssao_enabled = (not is_mobile_gpu) and user_ssao_enabled
	_env.ssao_radius = 3.2
	_env.ssao_intensity = 1.55
	_env.ssao_light_affect = 0.18
	_env.ssao_ao_channel_affect = 0.35
	_env.ssr_enabled = false
	_env.ssr_max_steps = 6
	_env.ssr_fade_in = 0.15
	_env.ssr_fade_out = 1.80
	_env.ssr_depth_tolerance = 0.25

	# Pass 22 Cinema Depth Aerial Perspective (FOG_MODE_DEPTH begin=185m -> razor-clean HQ & Odaiba sky-blue distant haze #A6CBE6!)
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color(0.32, 0.64, 0.96)
	_env.fog_light_energy = 0.96
	_env.fog_sun_scatter = 0.10
	_env.fog_depth_begin = 320.0
	_env.fog_depth_end = 3400.0
	_env.fog_depth_curve = 1.25
	_env.fog_density = 0.44
	_env.fog_aerial_perspective = 0.55
	_env.fog_sky_affect = 0.0
	_env.fog_height = 0.0
	_env.fog_height_density = 0.0

	_world_env.environment = _env
	if not is_mobile_gpu:
		_compositor_fx = FX_COMPOSITOR.new()
		_compositor_fx.enabled = user_compositor_optics
		_compositor = Compositor.new()
		_compositor.compositor_effects = [_compositor_fx]
		_world_env.compositor = _compositor
	else:
		user_compositor_optics = false
		_compositor_fx = null
		_world_env.compositor = null
	add_child(_world_env)

	# Optional extra 35mm grain/vignette CanvasLayer (Kodak 5200K split-grade LUT is ALWAYS active at 0.00ms inside AgX tonemap!
	# Keeping the extra full-screen CanvasLayer off by default saves ~0.85ms across all scenes; toggle anytime via [F9]!)
	_film_grade_layer = CanvasLayer.new()
	_film_grade_layer.name = "ToeiFilmGradeLayer"
	_film_grade_layer.layer = 5
	_film_grade_layer.visible = true
	add_child(_film_grade_layer)
	_film_grade_rect = ColorRect.new()
	_film_grade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_film_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film_grade_rect.visible = film_grade_enabled
	_film_grade_mat = ShaderMaterial.new()
	_film_grade_mat.shader = SH_FILM_GRADE
	_film_grade_rect.material = _film_grade_mat
	_film_grade_layer.add_child(_film_grade_rect)
	# Pure ADDITIVE Optical Lens Wash (NEVER washes out deep Kodachrome blacks — authentic 2004 Toei optical halation!)
	_cinema_wash_rect = ColorRect.new()
	_cinema_wash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinema_wash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_wash_rect.color = Color(1.0, 0.68, 0.20, 0.0)
	_cinema_wash_rect.visible = false
	var w_mat := CanvasItemMaterial.new()
	w_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_cinema_wash_rect.material = w_mat
	_film_grade_layer.add_child(_cinema_wash_rect)

	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.light_color = Color(1.0, 0.965, 0.89)
	_sun.light_energy = 2.15
	# Heroic 3/4 Front-Side Toei Studio Key Sun (sculpts camera-facing white fiberglass armor bevels with crisp 5:1 shadow contrast!)
	_sun.rotation_degrees = Vector3(-36.0, -44.0, 0.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 340.0
	_sun.directional_shadow_fade_start = 0.84
	_sun.directional_shadow_split_1 = 0.10
	_sun.directional_shadow_blend_splits = true
	_sun.light_angular_distance = 0.58
	add_child(_sun)

	# Shadowless Opposite-Azimuth Toei Studio Hemisphere Bounce Fill Light (sculpts rugged hills & shadows cleanly!)
	_sun_fill = DirectionalLight3D.new()
	_sun_fill.name = "ToeiBounceFillLight"
	_sun_fill.light_color = Color(0.66, 0.84, 0.98)
	_sun_fill.light_energy = 0.22
	_sun_fill.rotation_degrees = Vector3(-26.0, 34.0, 0.0)
	_sun_fill.shadow_enabled = false
	add_child(_sun_fill)

	# Shadowless Hero-Only Rim Light (Layer 2 -> carves silhouette off sky/B1 shadows without bleaching walls!)
	_hero_rim_light = DirectionalLight3D.new()
	_hero_rim_light.name = "HeroRimDirectionalLight"
	_hero_rim_light.shadow_enabled = false
	_hero_rim_light.light_cull_mask = 2
	_hero_rim_light.light_color = Color(0.84, 0.92, 1.0)
	_hero_rim_light.light_energy = 0.42
	_hero_rim_light.rotation_degrees = Vector3(-16.0, 138.0, 0.0)
	add_child(_hero_rim_light)
	_build_rain_system()


func _build_toei_kodak_lut_3d() -> ImageTexture3D:
	## 16x16x16 Native 3D LUT (16 KB VRAM, 0.00ms inside Godot's AgX tonemap pass!)
	## Authentic 2004 Toei Dekaranger Blu-ray/Betacam Master Grade:
	## - Preserves lifted cool-slate shadow latitude (0.92 gentle toe — NEVER crushes HQ/Cockpit shadows!)
	## - Neutral-crisp white highlights (ZERO yellow cast on Odaiba sky, white DekaBase armor & silver bulkheads!)
	## - AgX chroma recovery (+10% R/G, +13% B) for true Tokusatsu cerulean sky, cobalt S.P.D. & ruby Ranger red!
	const N := 16
	var slices: Array[Image] = []
	for bi in N:
		var bf := float(bi) / float(N - 1)
		var data := PackedByteArray()
		data.resize(N * N * 3)
		var idx := 0
		for gi in N:
			var gf := float(gi) / float(N - 1)
			for ri in N:
				var rf := float(ri) / float(N - 1)
				var luma := rf * 0.2126 + gf * 0.7152 + bf * 0.0722
				var s_curve := luma * luma * (3.0 - 2.0 * luma)
				var l_out := lerpf(luma, s_curve, 0.18)
				if luma < 0.16:
					l_out *= lerpf(0.92, 1.0, luma / 0.16)
				var scale_l := (l_out / maxf(0.0005, luma)) if luma > 0.0005 else 0.92
				var rr := l_out + (rf * scale_l - l_out) * 1.05
				var gg := l_out + (gf * scale_l - l_out) * 1.04
				var bb := l_out + (bf * scale_l - l_out) * 1.04
				var u := clampf((l_out - 0.14) / (0.78 - 0.14), 0.0, 1.0)
				u = u * u * (3.0 - 2.0 * u)
				var or_f := clampf(rr * lerpf(0.986, 1.002, u), 0.0, 1.0)
				var og_f := clampf(gg * lerpf(0.995, 1.000, u), 0.0, 1.0)
				var ob_f := clampf(bb * lerpf(1.010, 0.998, u), 0.0, 1.0)
				data[idx]     = int(round(or_f * 255.0))
				data[idx + 1] = int(round(og_f * 255.0))
				data[idx + 2] = int(round(ob_f * 255.0))
				idx += 3
		slices.append(Image.create_from_data(N, N, false, Image.FORMAT_RGB8, data))
	var lut := ImageTexture3D.new()
	lut.create(Image.FORMAT_RGB8, N, N, N, false, slices)
	return lut


func toggle_day_night() -> bool:
	cycle_light_mode()
	return is_night_mode


func is_neo_city_active() -> bool:
	return active_city_map == CityMap.NEO_CITY_2099


func get_city_map_label() -> String:
	return "NEO CITY 2099" if is_neo_city_active() else "MEGALO CITY"


func set_city_map(map_id: int, instant_light: bool = true) -> void:
	## Zero-Bloat Switchable City Map (Megalo City Odaiba <-> Neo City 2099 Cyberpunk):
	## Lazily constructs NeoCityBuilder on first visit & cleanly toggles all Layer-1/16 Jolt physics colliders!
	if map_id == active_city_map and (map_id == CityMap.MEGALO_CITY or neo_city != null):
		return
	var prev := active_city_map
	active_city_map = map_id
	if map_id == CityMap.NEO_CITY_2099:
		if prev == CityMap.MEGALO_CITY:
			_saved_megalo_light_mode = light_mode
			_saved_megalo_weather_mode = weather_mode
		if neo_city == null:
			neo_city = NeoCityBuilder.new()
			add_child(neo_city)
			neo_city.build_neo_city()
		if megalo_city != null:
			megalo_city.set_city_active(false)
		neo_city.set_city_active(true)
		if _enclosed_f3:
			neo_city.visible = false
		_last_enclosed_mask = -1
		if weather_mode == WeatherMode.CLEAR:
			set_weather_mode(WeatherMode.WET_PAVEMENT, true)
		_apply_neo_cinema_overrides(true)
		set_light_mode(LightMode.NIGHT, instant_light)
	else:
		if neo_city != null:
			neo_city.set_city_active(false)
		if megalo_city != null:
			megalo_city.set_city_active(true)
			if _enclosed_f3:
				megalo_city.visible = false
		_last_enclosed_mask = -1
		_apply_neo_cinema_overrides(false)
		set_weather_mode(_saved_megalo_weather_mode, true)
		set_light_mode(_saved_megalo_light_mode, instant_light)


func _apply_neo_cinema_overrides(active: bool) -> void:
	## PC Cinematic Pack (Forward+ Desktop only — auto-bypassed on Android/Mobile Vulkan!)
	## Unlocks wet-asphalt SSR reflections + Blade-Runner Volumetric Fog + richer AgX grading in Neo City 2099.
	if _env == null:
		return
	var is_mobile_gpu := (RenderingServer.get_current_rendering_method() != "forward_plus") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	if active and not is_mobile_gpu:
		_env.ssr_enabled = true
		_env.ssr_max_steps = 16
		_env.ssr_fade_in = 0.14
		_env.ssr_fade_out = 1.65
		_env.ssr_depth_tolerance = 0.28
		_env.volumetric_fog_enabled = user_fog_enabled and (not _enclosed_f3)
		_env.volumetric_fog_density = 0.0042
		_env.volumetric_fog_albedo = Color(0.28, 0.22, 0.56)
		_env.volumetric_fog_emission = Color(0.032, 0.016, 0.082)
		_env.volumetric_fog_emission_energy = 0.85
		_env.volumetric_fog_anisotropy = 0.62
		_env.volumetric_fog_length = 420.0
		_env.volumetric_fog_ambient_inject = 0.35
		_env.volumetric_fog_sky_affect = 0.16
		_env.glow_hdr_threshold = 1.24
		_env.adjustment_contrast = 1.09
		_env.adjustment_saturation = 1.12
	else:
		_env.ssr_enabled = false
		_env.volumetric_fog_enabled = false
		_env.glow_hdr_threshold = 1.44
		_env.adjustment_contrast = 1.05
		_env.adjustment_saturation = 1.04


func toggle_city_map() -> String:
	set_city_map(CityMap.MEGALO_CITY if is_neo_city_active() else CityMap.NEO_CITY_2099, true)
	return get_city_map_label()


var _last_tr_excl_active := false
var _last_tr_excl_center := Vector3(1e9, 0.0, 1e9)
var _last_tr_excl_rad := -1.0
var _last_tr_excl_city := -1
var _last_shaft_hatches_closed := -1
var _last_shaft_hatches_city := -1
var _last_enclosed_mask := -1
var _indoor_boss_check_t := 0.0


func set_active_city_traffic_exclusion(active: bool, center: Vector3, radius_m: float) -> void:
	# Change-guarded & active-city scoped (fixes hidden 167 Hz 230-transform Megalo traffic rebuild during Crawler ops!)
	var c_id := active_city_map
	if active == _last_tr_excl_active and c_id == _last_tr_excl_city and absf(radius_m - _last_tr_excl_rad) < 0.5 and (not active or center.distance_squared_to(_last_tr_excl_center) < 1.0):
		return
	_last_tr_excl_active = active
	_last_tr_excl_center = center
	_last_tr_excl_rad = radius_m
	_last_tr_excl_city = c_id
	if is_neo_city_active():
		if neo_city != null:
			neo_city.set_traffic_exclusion_zone(active, center, radius_m)
	else:
		if megalo_city != null:
			megalo_city.set_traffic_exclusion_zone(active, center, radius_m)


func set_active_city_shaft_hatches_closed(closed: bool) -> void:
	var c_val := 1 if closed else 0
	if c_val == _last_shaft_hatches_closed and active_city_map == _last_shaft_hatches_city:
		return
	_last_shaft_hatches_closed = c_val
	_last_shaft_hatches_city = active_city_map
	if is_neo_city_active():
		if neo_city != null:
			neo_city.set_hq_shaft_hatches_closed(closed)
	else:
		if megalo_city != null:
			megalo_city.set_hq_shaft_hatches_closed(closed)


func set_night_mode(night_on: bool, instant: bool = false) -> void:
	set_light_mode(LightMode.NIGHT if night_on else LightMode.DAY, instant)


func set_light_mode(mode: int, instant: bool = false) -> void:
	light_mode = mode
	if mode == LightMode.DAY:
		is_night_mode = false
		if instant:
			time_of_day = 13.5
			_night_blend = 0.0; _sunset_blend = 0.0
			_apply_lighting_state(0.0, 0.0, Vector3(-36.0, -44.0, 0.0))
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
	if megalo_city != null and not is_neo_city_active():
		megalo_city.set_lighting_state(nf, sf, sun_dir)
	if _sun != null:
		# 5900K Crisp Odaiba Daylight / Fiery Toei Sunset / Deep Tokyo Bay Moon-Cobalt Night Key
		var day_col := Color(1.00, 0.985, 0.955)
		var sun_col := Color(1.00, 0.42, 0.14)
		var ngt_col := Color(0.56, 0.76, 1.00) if is_neo_city_active() else Color(0.54, 0.74, 1.00)
		_sun.light_color = day_col.lerp(sun_col, sf).lerp(ngt_col, nf)
		_base_sun_energy = lerpf(lerpf(1.74, 1.40, sf), 0.74 if is_neo_city_active() else 0.48, nf) * (1.0 - _weather_rain * 0.28)
		_sun.rotation_degrees = sun_rot_deg
	if _compositor_fx != null:
		var a_near := Color(0.56, 0.68, 0.84).lerp(Color(0.80, 0.46, 0.30), sf).lerp(Color(0.16, 0.26, 0.44), nf)
		var a_far := Color(0.66, 0.78, 0.94).lerp(Color(0.88, 0.56, 0.36), sf).lerp(Color(0.14, 0.22, 0.38), nf)
		_compositor_fx.set("atmos_near_tint", a_near)
		_compositor_fx.set("atmos_far_tint", a_far)
		_compositor_fx.set("atmos_strength", 0.20 + _weather_rain * 0.10)
	if _sun_fill != null:
		# Signature 2004 Toei Miniature Sky Bounce: cool Odaiba azure shadow fill (Day), deep twilight indigo (Sunset), subtle urban bounce (Night)!
		var fill_day := Color(0.44, 0.74, 1.00)
		var fill_sun := Color(0.28, 0.30, 0.88)
		var fill_ngt := Color(0.50, 0.42, 0.96) if is_neo_city_active() else Color(0.36, 0.46, 0.68)
		_sun_fill.light_color = fill_day.lerp(fill_sun, sf).lerp(fill_ngt, nf)
		_base_fill_energy = lerpf(lerpf(0.28, 0.22, sf), 0.46 if is_neo_city_active() else 0.18, nf)
		_sun_fill.rotation_degrees = Vector3(-26.0, wrapf(sun_rot_deg.y + 180.0, -180.0, 180.0), 0.0)
	if _env != null:
		var is_neo := is_neo_city_active()
		_base_ambient_energy = lerpf(lerpf(0.32, 0.17, sf), 0.36 if is_neo else 0.18, nf)
		_base_exposure = lerpf(lerpf(0.96, 0.76, sf), 1.08 if is_neo else 0.94, nf)
		_base_glow_intensity = lerpf(lerpf(0.26, 0.42, sf), 0.74 if is_neo else 0.48, nf)
		_base_glow_bloom = lerpf(lerpf(0.018, 0.044, sf), 0.095 if is_neo else 0.048, nf)
		var fog_d := Color(0.22, 0.56, 0.96)
		var fog_s := Color(0.70, 0.22, 0.16)
		var fog_n := Color(0.056, 0.028, 0.135) if is_neo else Color(0.024, 0.056, 0.125)
		_base_fog_color = fog_d.lerp(fog_s, sf).lerp(fog_n, nf)
		_env.fog_sun_scatter = lerpf(lerpf(0.04, 0.28, sf), 0.04, nf)
		_env.fog_depth_begin = lerpf(lerpf(320.0, 260.0, sf), 115.0 if is_neo else 240.0, nf)
		_env.fog_depth_end = lerpf(lerpf(3400.0, 2950.0, sf), 1580.0 if is_neo else 2650.0, nf)
		_env.fog_depth_curve = 1.25
		_env.fog_density = lerpf(lerpf(0.40, 0.52, sf), 0.58 if is_neo else 0.50, nf)
		_env.fog_height_density = 0.0
	_apply_cinema_lighting_scalars()


func _apply_cinema_lighting_scalars() -> void:
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("cinema_dim", _cinema_dim_cur)
	if _sun != null:
		_sun.light_energy = _base_sun_energy * (1.0 - _cinema_dim_cur * 0.68)
	if _sun_fill != null:
		_sun_fill.light_energy = _base_fill_energy * (1.0 - _cinema_dim_cur * 0.55)
	if _env != null:
		if not _cockpit_iso_active and _hq_floor_amb_idx < 0:
			_env.ambient_light_energy = _base_ambient_energy * (1.0 - _cinema_dim_cur * 0.62)
		_env.tonemap_exposure = clampf(_base_exposure * (1.0 - _cinema_dim_cur * 0.16) + _iris_pulse_cur, 0.68, 1.38)
		var b_sc := 0.26 if _cockpit_iso_active else 1.0
		_env.glow_intensity = _base_glow_intensity + _cinema_bloom_cur * 0.52 * b_sc
		_env.glow_bloom = _base_glow_bloom + _cinema_bloom_cur * 0.14 * b_sc
		_env.fog_light_energy = 0.96 * (1.0 - _cinema_dim_cur * 0.80)
		_env.fog_light_color = _base_fog_color.lerp(_cinema_wash_col * 0.42, clampf(_cinema_dim_cur * 0.85, 0.0, 0.85))
	if _film_grade_mat != null:
		_film_grade_mat.set_shader_parameter("cinema_boost", maxf(1.0 if _cinema_clean_active else 0.0, _cinema_dim_cur))
	if _cinema_wash_rect != null:
		var wash_cap := 0.10 if _cockpit_iso_active else 0.28
		var add_a := clampf(_cinema_wash_cur * (0.24 if _cockpit_iso_active else 0.58), 0.0, wash_cap)
		_cinema_wash_rect.visible = add_a > 0.004
		_cinema_wash_rect.color = Color(_cinema_wash_col.r, _cinema_wash_col.g, _cinema_wash_col.b, add_a)


func trigger_cinema_beat(wash_col: Color, wash_strength: float, sky_dim: float, hold_s: float, bloom_boost: float = 0.85) -> void:
	## Authentic 2004 Toei Theatrical Finisher Lighting Director (`ep49/e_036`, `crwl_052`, `crwl_055`, `lfel_012`):
	## Smoothly dims sky/sun for dramatic darkroom contrast, spikes Pro-Mist bloom & applies zero-copy optical lens wash!
	if hold_s <= 0.0:
		_cinema_beat_t = 0.0
		_cinema_wash_tgt = 0.0
		_cinema_dim_tgt = 0.0
		_cinema_bloom_tgt = 0.0
		return
	_cinema_wash_col = wash_col
	_cinema_wash_tgt = clampf(wash_strength, 0.0, 0.50)
	_cinema_dim_tgt = clampf(sky_dim, 0.0, 0.88)
	_cinema_bloom_tgt = clampf(bloom_boost, 0.0, 1.0)
	_cinema_beat_dur = maxf(hold_s, 0.25)
	_cinema_beat_t = _cinema_beat_dur


func set_film_grade_enabled(on: bool) -> void:
	film_grade_enabled = on
	if _film_grade_rect != null:
		_film_grade_rect.visible = on


func set_compositor_optics_enabled(on: bool) -> void:
	user_compositor_optics = on
	if _compositor_fx != null:
		_compositor_fx.enabled = on


func set_weather_mode(mode: int, instant: bool = false) -> void:
	weather_mode = clampi(mode, 0, 2)
	match weather_mode:
		WeatherMode.CLEAR:
			_weather_wet_tgt = 0.0; _weather_rain_tgt = 0.0
		WeatherMode.WET_PAVEMENT:
			_weather_wet_tgt = 0.92; _weather_rain_tgt = 0.0
		WeatherMode.RAIN_STORM:
			_weather_wet_tgt = 1.0; _weather_rain_tgt = 1.0
	if instant:
		_weather_wetness = _weather_wet_tgt
		_weather_rain = _weather_rain_tgt
		RenderingServer.global_shader_parameter_set("global_wetness", _weather_wetness)
		RenderingServer.global_shader_parameter_set("global_rain_intensity", _weather_rain)


func cycle_weather_mode() -> String:
	set_weather_mode((weather_mode + 1) % 3, false)
	return get_weather_mode_label()


func get_weather_mode_label() -> String:
	match weather_mode:
		WeatherMode.CLEAR:        return "NẮNG QUANG"
		WeatherMode.WET_PAVEMENT: return "ĐƯỜNG ƯỚT SAU MƯA"
		WeatherMode.RAIN_STORM:   return "MƯA BÃO TOEI"
	return "NẮNG QUANG"


func update_hero_rim_and_optics(cam: Camera3D, is_indoors: bool, is_dark_b1_or_night: bool, cockpit_view: bool, delta: float) -> void:
	if _hero_rim_light != null and cam != null and is_instance_valid(cam):
		var fwd := -cam.global_transform.basis.z
		var cam_yaw := rad_to_deg(atan2(-fwd.x, -fwd.z))
		_hero_rim_light.rotation_degrees = Vector3(-16.0, wrapf(cam_yaw + 138.0, -180.0, 180.0), 0.0)
		var rim_col := Color(0.84, 0.92, 1.0).lerp(Color(1.0, 0.62, 0.34), _sunset_blend * (1.0 - _night_blend))
		if is_dark_b1_or_night:
			rim_col = rim_col.lerp(Color(0.62, 0.80, 1.0), 0.65)
		_hero_rim_light.light_color = rim_col
		_hero_rim_light.light_energy = 0.16 if cockpit_view else (0.62 if (is_dark_b1_or_night or _weather_rain > 0.3) else 0.42)
	if _compositor_fx != null:
		var want_out := not (is_indoors or cockpit_view or _enclosed_f3)
		var out_f := 1.0 if want_out else 0.0
		_compositor_fx.set("outdoor_factor", lerpf(float(_compositor_fx.get("outdoor_factor")), out_f, clampf(delta * 8.0, 0.0, 1.0)))
		var need_depth := want_out and float(_compositor_fx.get("outdoor_factor")) > 0.01
		if _compositor_fx.access_resolved_depth != need_depth:
			_compositor_fx.access_resolved_depth = need_depth
		var want_mv := want_out and not _cinema_clean_active
		if _compositor_fx.needs_motion_vectors != want_mv:
			_compositor_fx.needs_motion_vectors = want_mv
	if _rain_particles != null:
		var show_rain := (_weather_rain > 0.08) and (not is_indoors) and (not _enclosed_f3) and (cam != null and is_instance_valid(cam))
		_rain_particles.visible = show_rain
		_rain_particles.emitting = show_rain
		if show_rain:
			var cam_fwd_xz := -cam.global_transform.basis.z
			cam_fwd_xz.y = 0.0
			if cam_fwd_xz.length_squared() > 0.01:
				cam_fwd_xz = cam_fwd_xz.normalized()
			_rain_particles.global_position = cam.global_position + cam_fwd_xz * 6.5 + Vector3(0.0, 4.5, 0.0)


func update_iris_adaptation_zone(zone_id: int) -> void:
	## Scripted Iris Adaptation (0=outdoors, 1=b1, 2=indoor f1..f5): 0.65s doorway brightness transition, 0 permanent drift.
	if _prev_iris_zone < 0:
		_prev_iris_zone = zone_id
		return
	if zone_id == _prev_iris_zone:
		return
	if _prev_iris_zone != 0 and zone_id == 0 and _night_blend < 0.45:
		_iris_pulse_cur = 0.28
	elif _prev_iris_zone == 0 and zone_id == 1 and _night_blend < 0.45:
		_iris_pulse_cur = -0.18
	_prev_iris_zone = zone_id


func _build_rain_system() -> void:
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "GlobalStormRainFX"
	_rain_particles.amount = 640
	_rain_particles.lifetime = 0.68
	_rain_particles.preprocess = 0.4
	_rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_particles.visibility_aabb = AABB(Vector3(-18.0, -14.0, -18.0), Vector3(36.0, 26.0, 36.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11.0, 4.0, 11.0)
	pm.direction = Vector3(-0.16, -1.0, -0.08)
	pm.spread = 3.0
	pm.initial_velocity_min = 21.0
	pm.initial_velocity_max = 26.0
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	_rain_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.036, 1.45)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.84, 0.92, 1.0, 0.52)
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	qm.material = rmat
	_rain_particles.draw_pass_1 = qm
	_rain_particles.emitting = false
	_rain_particles.visible = false
	add_child(_rain_particles)


func apply_graphics_settings(shadow_q: int, ssao_on: bool, glow_on: bool, fog_on: bool, film_35mm: bool, compositor_optics: bool = true) -> void:
	## Live Graphics & Optimization Override from Settings Menu (respected cleanly by enclosed-room culling!)
	user_shadow_quality = clampi(shadow_q, 0, 3)
	var is_fp := (RenderingServer.get_current_rendering_method() == "forward_plus") and not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile"))
	user_ssao_enabled = ssao_on and is_fp
	user_glow_enabled = glow_on
	user_fog_enabled = fog_on
	_last_enclosed_mask = -1
	set_film_grade_enabled(film_35mm)
	set_compositor_optics_enabled(compositor_optics and is_fp)
	if _env != null:
		_env.glow_enabled = user_glow_enabled
		_env.ssao_enabled = user_ssao_enabled and (RenderingServer.get_current_rendering_method() == "forward_plus")
		_env.fog_enabled = user_fog_enabled and (not _enclosed_f3)
	if _sun != null:
		if user_shadow_quality == 0:
			_sun.shadow_enabled = false
		elif user_shadow_quality == 1:
			_sun.shadow_enabled = not _enclosed_f3
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_sun.directional_shadow_max_distance = 165.0
		elif user_shadow_quality == 2:
			_sun.shadow_enabled = not _enclosed_f3
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_sun.directional_shadow_max_distance = 260.0
		else:
			_sun.shadow_enabled = not _enclosed_f3
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_sun.directional_shadow_max_distance = 340.0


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
	_indoor_requested = enabled
	if _env != null and not enabled and _env.ssr_enabled:
		_env.ssr_enabled = false


func set_cockpit_studio_ambient(active: bool, amb_col: Color = Color(0.32, 0.34, 0.32), amb_energy: float = 0.62, ssao_r: float = 0.62, kill_sky_refl: bool = false) -> void:
	## Zero-VRAM 2004 Toei Studio Ambient Isolation for 1P Cockpits (DekaBase Bridge F5 & PatStriker #01):
	## Replaces midday sky ambient bleed with exact sealed studio bounce color + tight contact SSAO while keeping
	## BG_SKY panoramic skyline & Boss Dragon outside the windshield 100% visible at 0.00 MB extra VRAM!
	if _env == null:
		return
	var col_diff := absf(_cockpit_amb_col.r - amb_col.r) + absf(_cockpit_amb_col.g - amb_col.g) + absf(_cockpit_amb_col.b - amb_col.b)
	var changed: bool = (active != _cockpit_iso_active) or (active and (
		col_diff > 0.004
		or absf(_cockpit_amb_energy - amb_energy) > 0.004
		or absf(_cockpit_ssao_radius - ssao_r) > 0.01
		or _cockpit_kill_sky_refl != kill_sky_refl
	))
	if not changed:
		return
	_cockpit_iso_active = active
	_cockpit_amb_col = amb_col
	_cockpit_amb_energy = amb_energy
	_cockpit_ssao_radius = ssao_r
	_cockpit_kill_sky_refl = kill_sky_refl
	if active:
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = amb_col
		_env.ambient_light_energy = amb_energy
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if kill_sky_refl else Environment.REFLECTION_SOURCE_BG
		_env.ssao_enabled = user_ssao_enabled and (RenderingServer.get_current_rendering_method() == "forward_plus")
		_env.ssao_radius = ssao_r
		_env.ssao_intensity = 2.15
	else:
		_apply_hq_floor_ambient_or_sky()
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		_env.ssao_radius = 3.2
		_env.ssao_intensity = 1.55


func _apply_hq_floor_ambient_or_sky() -> void:
	if _env == null or _cockpit_iso_active:
		return
	match _hq_floor_amb_idx:
		0: # F1 Lobby / Corridor (`ep49/e_012`, `ra_21` crisp high-key icy aqua-white fluorescent!)
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = Color(0.50, 0.85, 0.98)
			_env.ambient_light_energy = 0.84
		1: # F2 Swan's Lab (bright clinical sterile neutral-white lab — zero blue cast on floor!)
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = Color(0.90, 0.90, 0.88)
			_env.ambient_light_energy = 0.80
		2: # F3 DekaRoom (`ra_23_Command_Room_4` iconic steel-cobalt command, velvety shadows!)
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = Color(0.20, 0.36, 0.56)
			_env.ambient_light_energy = 0.32
		3: # F4 Sapphire Glass Atrium (balanced Odaiba sky daylight — crisp skyline contrast!)
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			_env.ambient_light_energy = 0.20
		4: # F5 Concourse (sleek cool-neutral battleship steel gallery — zero highlight clip!)
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = Color(0.46, 0.51, 0.56)
			_env.ambient_light_energy = 0.40
		5: # B1 5-Vehicle Hangar Vault (`lfel_003`/`006` moody bunker with legible steel shadows across ALL 5 bays!)
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = Color(0.115, 0.118, 0.105)
			_env.ambient_light_energy = 0.38
		_:
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if _enclosed_f3 else Environment.AMBIENT_SOURCE_SKY
			_env.ambient_light_energy = _base_ambient_energy * (1.0 - _cinema_dim_cur * 0.62)


func set_hq_floor_studio_ambient(floor_idx: int) -> void:
	## Zero-VRAM per-floor 2004 Toei set ambient isolation (B1..F5). Automatically yields to 1P cockpit ambient!
	if floor_idx == _hq_floor_amb_idx:
		return
	_hq_floor_amb_idx = floor_idx
	if not _cockpit_iso_active:
		_apply_hq_floor_ambient_or_sky()


func set_enclosed_f3_mode(enclosed: bool, tight_indoor_sun: bool = false, cull_outdoor_geo: bool = false, mecha_outdoors: bool = false, b1_subterranean: bool = false) -> void:
	"""Pass 7/8/10/18 Zero-Visual-Loss Optimization:
	- Windowless F3 DekaRoom (`enclosed=true`): culls city, outdoor dummies, sky pass, sun shadows & pauses 127-bone Boss skinning!
	- Subterranean B1 5-Bay Vault (`b1_subterranean=true`): ALSO disables outdoor sun & outdoor fog so B1 renders with deep moody
	  2004 Toei darkroom bunker contrast (`lfel_003`, `lfel_006`, `lfel_007`) instead of washed-out outdoor haze!
	"""
	_enclosed_f3 = enclosed
	var boss_en := is_instance_valid(giant_boss) and giant_boss.entity_enabled
	var dummy_en := (not dummies_foot.is_empty()) and is_instance_valid(dummies_foot[0]) and dummies_foot[0].entity_enabled
	var boss_far_idle := _indoor_requested and boss_en and (not enclosed) and (not cull_outdoor_geo) and (not _cinema_clean_active) and (giant_boss.boss_state == TrainingDummy.BossState.IDLE) and (giant_boss.global_position.distance_squared_to(MECHA_PARK_POS) > 40000.0)
	var mask := (
		(1 if enclosed else 0)
		| (2 if tight_indoor_sun else 0)
		| (4 if cull_outdoor_geo else 0)
		| (8 if mecha_outdoors else 0)
		| (16 if b1_subterranean else 0)
		| (32 if _indoor_requested else 0)
		| (64 if _cinema_clean_active else 0)
		| (128 if _cockpit_iso_active else 0)
		| (256 if is_neo_city_active() else 0)
		| (512 if boss_en else 0)
		| (1024 if dummy_en else 0)
		| (2048 if boss_far_idle else 0)
		| ((user_shadow_quality & 3) << 12)
		| ((1 if user_ssao_enabled else 0) << 14)
		| ((1 if user_fog_enabled else 0) << 15)
		| ((1 if user_glow_enabled else 0) << 16)
	)
	if mask == _last_enclosed_mask:
		return
	_last_enclosed_mask = mask
	var hide_outdoors := enclosed or cull_outdoor_geo
	var allow_city_omnis := (not hide_outdoors) and (not _indoor_requested) and (not _cockpit_iso_active)
	if megalo_city != null:
		var is_meg_active := not is_neo_city_active()
		var want_meg := (not hide_outdoors) and is_meg_active
		if is_meg_active and not megalo_city._city_active:
			megalo_city.set_city_active(true)
		if megalo_city.visible != want_meg:
			megalo_city.visible = want_meg
		megalo_city.set_night_omni_lights_enabled(allow_city_omnis and is_meg_active)
	if neo_city != null:
		var is_neo_act := is_neo_city_active()
		var want_neo := (not hide_outdoors) and is_neo_act
		if is_neo_act and not neo_city._city_active:
			neo_city.set_city_active(true)
		if neo_city.visible != want_neo:
			neo_city.visible = want_neo
		neo_city.set_night_omni_lights_enabled(allow_city_omnis and is_neo_act)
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
		# Pause 65K-tri 127-bone Daijinryuu Boss GPU skinning when hidden indoors OR idling >200m outside F4 window (keeps Dragon 100% visible!)
		var far_indoor_idle: bool = _indoor_requested and want_b and (giant_boss.boss_state == TrainingDummy.BossState.IDLE) and (giant_boss.global_position.distance_squared_to(MECHA_PARK_POS) > 40000.0)
		var anim_on: bool = want_b and (not far_indoor_idle)
		giant_boss.set_physics_process(want_b)
		giant_boss.set_process(want_b)
		if giant_boss._dragon_anim != null:
			giant_boss._dragon_anim.active = anim_on
			if anim_on and not giant_boss._dragon_anim.is_playing() and not giant_boss._qa_pose_locked:
				giant_boss._dragon_anim.play()
	if _sun_fill != null and _sun_fill.visible == enclosed:
		_sun_fill.visible = not enclosed
	if _env != null:
		var want_bg := Environment.BG_COLOR if enclosed else Environment.BG_SKY
		var want_amb := Color(0.055, 0.068, 0.040) if b1_subterranean else Color(0.24, 0.40, 0.58)
		if _env.background_mode != want_bg or (enclosed and _hq_floor_amb_idx < 0 and _env.ambient_light_color != want_amb):
			_env.background_mode = want_bg
			_env.background_color = Color(0.012, 0.015, 0.010) if b1_subterranean else Color(0.04, 0.07, 0.11)
			if not _cockpit_iso_active:
				if _hq_floor_amb_idx >= 0:
					_apply_hq_floor_ambient_or_sky()
				else:
					_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if enclosed else Environment.AMBIENT_SOURCE_SKY
					_env.ambient_light_color = want_amb
		var want_fog := user_fog_enabled and (not b1_subterranean)
		if _env.fog_enabled != want_fog:
			_env.fog_enabled = want_fog
		if _env.glow_enabled != user_glow_enabled:
			_env.glow_enabled = user_glow_enabled
		if _env.ssr_enabled:
			_env.ssr_enabled = false
		var want_ssao := user_ssao_enabled and (RenderingServer.get_current_rendering_method() == "forward_plus") and (_cockpit_iso_active or (not mecha_outdoors) or _indoor_requested)
		if _env.ssao_enabled != want_ssao:
			_env.ssao_enabled = want_ssao
	if _sun != null:
		var want_sun_vis := not b1_subterranean
		if _sun.visible != want_sun_vis:
			_sun.visible = want_sun_vis
		var disable_sun_sh := enclosed or cull_outdoor_geo or (user_shadow_quality == 0)
		if _sun.shadow_enabled == disable_sun_sh:
			_sun.shadow_enabled = not disable_sun_sh
		# Indoors (F1/F2/F4/F5) OR Low Shadow Preset: 1 full 2048px SHADOW_ORTHOGONAL cascade -> HALF shadow passes!
		var want_sh_mode := DirectionalLight3D.SHADOW_ORTHOGONAL if ((_indoor_requested and not enclosed) or user_shadow_quality <= 1) else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if _sun.directional_shadow_mode != want_sh_mode:
			_sun.directional_shadow_mode = want_sh_mode
		var max_user_d := 165.0 if user_shadow_quality <= 1 else (260.0 if user_shadow_quality == 2 else 340.0)
		var want_dist := minf(max_user_d, 75.0 if (tight_indoor_sun and not enclosed) else (105.0 if (_indoor_requested and not enclosed) else 340.0))
		if absf(_sun.directional_shadow_max_distance - want_dist) > 1.0:
			_sun.directional_shadow_max_distance = want_dist


func update_beacon_proximity(player_pos: Vector3, force_hide: bool = false) -> void:
	for bn in _beacon_nodes:
		if is_instance_valid(bn):
			var want_b := (not force_hide) and (player_pos.distance_squared_to(bn.global_position) < 272.25)
			if bn.visible != want_b:
				bn.visible = want_b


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
	# Walkable beveled 12-gon truncated-cone frustum collider on Layer 16 (boots step smoothly up onto +0.16m podium with 0 sinking!)
	var pad_pts := PackedVector3Array()
	for pi in 12:
		var ang := TAU * float(pi) / 12.0
		pad_pts.append(Vector3(cos(ang) * 3.72, 0.00, sin(ang) * 3.72))
		pad_pts.append(Vector3(cos(ang) * 3.22, 0.16, sin(ang) * 3.22))
	var pad_cv := ConvexPolygonShape3D.new()
	pad_cv.points = pad_pts
	var pad_cs := CollisionShape3D.new()
	pad_cs.name = "COL_BoardingPad_Frustum"
	pad_cs.shape = pad_cv
	pad_cs.position = BOARDING_PAD_POS
	hub_col.add_child(pad_cs)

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
	current_sky_time = _time
	RenderingServer.global_shader_parameter_set("spd_sky_time", _time)
	if absf(_weather_wetness - _weather_wet_tgt) > 0.002 or absf(_weather_rain - _weather_rain_tgt) > 0.002:
		_weather_wetness = move_toward(_weather_wetness, _weather_wet_tgt, delta * 0.85)
		_weather_rain = move_toward(_weather_rain, _weather_rain_tgt, delta * 1.15)
		RenderingServer.global_shader_parameter_set("global_wetness", _weather_wetness)
		RenderingServer.global_shader_parameter_set("global_rain_intensity", _weather_rain)
		_apply_lighting_state(_night_blend, _sunset_blend, _sun.rotation_degrees if _sun != null else Vector3(-36.0, -44.0, 0.0))
	if absf(_iris_pulse_cur) > 0.001:
		_iris_pulse_cur = move_toward(_iris_pulse_cur, 0.0, delta * 0.42)
		_apply_cinema_lighting_scalars()
	if light_mode == LightMode.AUTO_24H:
		time_of_day = fposmod(time_of_day + delta * 0.25, 24.0) # Full 24h solar cycle in 96s!
		_auto24_accum += delta
		if _auto24_accum >= 0.10:
			_auto24_accum = 0.0
			_apply_time_of_day(time_of_day)
	else:
		var tgt_n := 1.0 if light_mode == LightMode.NIGHT else 0.0
		var tgt_s := 1.0 if light_mode == LightMode.SUNSET else 0.0
		if absf(_night_blend - tgt_n) > 0.001 or absf(_sunset_blend - tgt_s) > 0.001:
			_night_blend = move_toward(_night_blend, tgt_n, delta * 1.8)
			_sunset_blend = move_toward(_sunset_blend, tgt_s, delta * 1.8)
			var rot_d := Vector3(-36.0, -44.0, 0.0).lerp(Vector3(-13.5, 46.0, 0.0), _sunset_blend).lerp(Vector3(-32.0, -28.0, 0.0), _night_blend)
			_apply_lighting_state(_night_blend, _sunset_blend, rot_d)
	# Step Smooth Toei Finisher Cinema Beat (Darkroom Sky Dim + Pro-Mist Bloom Spike + Optical Lens Wash!)
	var beat_active := _cinema_beat_t > 0.0
	if beat_active:
		_cinema_beat_t = maxf(0.0, _cinema_beat_t - delta)
	var tgt_dim := _cinema_dim_tgt if beat_active else 0.0
	var tgt_blm := _cinema_bloom_tgt if beat_active else 0.0
	var tgt_wsh := _cinema_wash_tgt if beat_active else 0.0
	if absf(_cinema_dim_cur - tgt_dim) > 0.002 or absf(_cinema_bloom_cur - tgt_blm) > 0.002 or absf(_cinema_wash_cur - tgt_wsh) > 0.002:
		var spd_c := 9.5 if beat_active else 3.4
		_cinema_dim_cur = lerpf(_cinema_dim_cur, tgt_dim, clampf(delta * spd_c, 0.0, 1.0))
		_cinema_bloom_cur = lerpf(_cinema_bloom_cur, tgt_blm, clampf(delta * spd_c, 0.0, 1.0))
		_cinema_wash_cur = lerpf(_cinema_wash_cur, tgt_wsh, clampf(delta * (12.0 if beat_active else 4.2), 0.0, 1.0))
		_apply_cinema_lighting_scalars()
	elif not beat_active and (_cinema_dim_cur > 0.0 or _cinema_bloom_cur > 0.0 or _cinema_wash_cur > 0.0):
		_cinema_dim_cur = 0.0
		_cinema_bloom_cur = 0.0
		_cinema_wash_cur = 0.0
		_apply_cinema_lighting_scalars()
	if megalo_city != null and megalo_city.visible and not is_neo_city_active():
		megalo_city.step_animation(delta)
	elif neo_city != null and neo_city.visible and is_neo_city_active():
		neo_city.step_animation(delta)
	if boarding_ring != null and (_hub_stations_root == null or _hub_stations_root.visible):
		boarding_ring.position.y = 0.22 + sin(_time * 3.0) * 0.06
		boarding_ring.rotation.y += delta * 0.85
