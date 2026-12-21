class_name DekaBaseTransformDirector
extends Node3D
## Pass 6 — Frame-by-Frame Toei Master Director for DekaBase (`HQ 68m <-> Crawler 81.8m <-> Robo 88.5m`).
## - 100% Frame-Locked Deterministic Seek Engine (`0.000ms` drift across `0.25x / 0.5x / 1x / 2x`, `[ ,/. ]` ±1F stepping & timeline scrub!)
## - Authentic 4-Shot Beat 0 Cockpit Activation Montage (`A1 crwl_3s Dutch Tilt` -> `A2 ep49_110s SWP34` -> `A3 rkyv_189s LICENSE/IN` -> `A4 crwl_10s/tn_02 D.B.D.S. + Red Stick`)
## - Authentic 5-Cut `HQ -> Crawler` (`B1 crwl_008 Siren Wheel w/ 3-Bulb Strobe` -> `B2 crwl_009 Horizontal Seam Steam` -> `B3 crwl_010 26mm Worm's-Eye Boom` -> `B4 crwl_011 Wing Slam` -> `B5 crwl_012 Emerald Turrets`)
## - Authentic 8-Cut `Crawler -> Robo` (`C1-C5 Stand-Up` -> `C6 uvfa_022 Blackout -> uvfa_023 Surge` -> `C7 uvfa_024..026 Head 180° + Anamorphic Eye-Glint Flare` -> `C8 uvfa_027..030 Hero Dust Reveal + Toe-to-Helmet Tilt-Up`)!

signal beat_callout(speaker: String, text: String)
signal cinema_beat_title(title_jp: String, subtitle_vn: String, accent: Color)
signal ruby_flash_changed(alpha: float)
signal sequence_finished(final_form: int)

const GLB_TRANSFORM := "res://assets/models/dekabase_transform.glb"
const SH_DUST_CLOUD := preload("res://shaders/tokusatsu_dust_cloud.gdshader")
const SH_SPARK := preload("res://shaders/tokusatsu_spark.gdshader")
const SPEED_PRESETS := [0.25, 0.5, 1.0, 2.0]
const SPEED_LABELS := ["0.25× Siêu Chậm", "0.5× Slow-Mo", "1× Chuẩn Phim", "2× Nhanh"]

enum CamMode { TOEI_DIRECTOR, FIRST_PERSON_OR_STREET, FREE_ORBIT_360 }

var active := false
var paused := false
var cam_mode: int = CamMode.TOEI_DIRECTOR
var cinematic_cam_enabled := true
var speed_idx := 2                 # Default 1.0x Film Pace (0=0.25x, 1=0.5x, 2=1x, 3=2x)
var fast_speed_mode := false
var target_form := 0
var start_form := 0

# Interactive 360° Free Cinema Orbit (auto-tracks rig height + mouse drag/zoom + W/S vertical pan!)
var orbit_yaw := -0.55
var orbit_pitch := -0.18
var orbit_dist := 112.0
var orbit_ty_offset := 0.0
var _auto_orbit_ty := 34.0
var _total_seq_stages := 1
var _done_seq_stages := 0
var _current_shot_slate := "SHOT A1 · crwl_3s"

var sfx: SpdSfxEngine = null
var bridge: UniversalWalkableBridge = null
var foot_commander: Node3D = null
var pilot_role := "dekamaster"

var _rig_node: Node3D
var _anim: AnimationPlayer
var _cam_dir: Camera3D
var _cam_dof_attr: CameraAttributesPractical
var _vfx_root: Node3D
var _siren_lights: Array[OmniLight3D] = []
var _wheel_strobes: Array[Node3D] = []       # 3-bulb rotating crimson hotspot inside 8-spoke siren wheels (`crwl_008`)
var _eye_glint_root: Node3D                  # Anamorphic horizontal crimson-white optical eye-glint star (`uvfa_026`)
var _eye_glint_mat: ShaderMaterial
var _emerald_light: OmniLight3D
var _ruby_visor_light: OmniLight3D
var _emerald_energy := 0.0
var _ruby_visor_energy := 0.0
var _rig_rebound_y := 0.0
var _mesh_ring: PlaneMesh
var _mat_ring: ShaderMaterial
var _active_rings: Array[Dictionary] = []

var _queue: Array[Dictionary] = []
var _seq_template: Array[Dictionary] = []
var _cur_stage: Dictionary = {}
var _stage_t := 0.0
var _stage_start_s := 0.0
var _stage_end_s := 1.0
var _stage_dur := 1.0
var _stage_base_speed := 1.0
var _stage_kind := "" # "COCKPIT_BEAT0", "FOOT_REMOTE_BEAT0", "CLIP", "BRIDGE_BLACKOUT_SURGE", "HERO_TILTUP"
var _fired_cues: Dictionary = {}
var _in_cockpit_trigger := false
var _pre_cam_was_1p := false
var _shake := 0.0
var _quake_pos := Vector3.ZERO
var _quake_vel := Vector3.ZERO
var _quake_roll := 0.0
var _quake_roll_vel := 0.0
var _ruby_flash := 0.0
var _time := 0.0
var _qa_freeze_vfx := false
var _qa_freeze_beat0 := false

# Pre-allocated Zero-Alloc VFX pools (Volumetric Sunlit Toei Dust + Steam + 3D Asphalt Debris + Sparks + Rings!)
var _steam_fade_mats: Array[ShaderMaterial] = []
var _dust_fade_mats: Array[ShaderMaterial] = []
var _mat_spark: ShaderMaterial
var _mat_debris: StandardMaterial3D
var _mesh_puff: SphereMesh
var _mesh_spark: BoxMesh
var _mesh_debris: BoxMesh
var _active_puffs: Array[Dictionary] = []
var _pool_puffs: Array[MeshInstance3D] = []
var _pool_debris: Array[MeshInstance3D] = []
var _pool_sparks: Array[MeshInstance3D] = []
var _pool_rings: Array[MeshInstance3D] = []
var _bg_load_started := false
var _bg_load_delay := 0.35
var _bg_poll_cd := 0.0
var _bg_prewarm_frames := 0
var _vfx_warm_done := false
var _bg_thread: Thread = null
var _bg_gltf_doc: GLTFDocument = null
var _bg_gltf_state: GLTFState = null
var _bg_gltf_ready := false
var _bg_gltf_failed := false


func _ready() -> void:
	name = "DekaBaseTransformDirector"
	_init_vfx_resources()
	_setup_director_camera()
	visible = false
	_start_background_preload()


func _exit_tree() -> void:
	if _bg_thread != null and _bg_thread.is_started():
		_bg_thread.wait_to_finish()
	_bg_thread = null


func _start_background_preload() -> void:
	if _bg_load_started or _rig_node != null:
		return
	_bg_load_started = true
	if ResourceLoader.exists(GLB_TRANSFORM):
		ResourceLoader.load_threaded_request(GLB_TRANSFORM)
		return
	var abs_path := ProjectSettings.globalize_path(GLB_TRANSFORM)
	var src_p := ""
	if FileAccess.file_exists(abs_path):
		src_p = abs_path
	elif FileAccess.file_exists(GLB_TRANSFORM):
		src_p = GLB_TRANSFORM
	else:
		_bg_gltf_failed = true
		return
	_bg_thread = Thread.new()
	_bg_thread.start(Callable(self, "_bg_parse_gltf_worker").bind(src_p))


func _bg_parse_gltf_worker(src_path: String) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := ERR_FILE_NOT_FOUND
	if src_path.begins_with("res://"):
		var buf := FileAccess.get_file_as_bytes(src_path)
		if not buf.is_empty():
			err = doc.append_from_buffer(buf, "res://assets/models/", st)
	else:
		err = doc.append_from_file(src_path, st)
	if err == OK:
		_bg_gltf_doc = doc
		_bg_gltf_state = st
		_bg_gltf_ready = true
	else:
		_bg_gltf_failed = true


func _init_vfx_resources() -> void:
	# Upgraded 2004 Toei Volumetric Billowing Dust & Pressurized Steam Shader (sunlit top rim + turbulent billow edges!)
	_steam_fade_mats.clear()
	_dust_fade_mats.clear()
	var _nlut := GlbLoaderUtil.get_noise_lut_rg8()
	for fi in range(12):
		var frac_f := float(fi) / 11.0
		var a_val := lerpf(0.84, 0.02, frac_f)
		var a_stm := lerpf(0.95, 0.03, frac_f)
		var ms := ShaderMaterial.new(); ms.shader = SH_DUST_CLOUD
		ms.set_shader_parameter("noise_lut", _nlut)
		ms.set_shader_parameter("top_color", Color(1.0, 1.0, 1.0, a_stm))
		ms.set_shader_parameter("shadow_color", Color(0.42, 0.52, 0.66, a_stm))
		ms.set_shader_parameter("soft_depth_m", 1.6)
		ms.set_shader_parameter("ember_strength", 0.0)
		ms.set_shader_parameter("fade_alpha", 1.0)
		ms.set_shader_parameter("noise_scale", 0.32)
		ms.set_shader_parameter("billow_speed", 1.40)
		ms.set_shader_parameter("seed_offset", float(fi) * 2.1)
		_steam_fade_mats.append(ms)
		var md := ShaderMaterial.new(); md.shader = SH_DUST_CLOUD
		md.set_shader_parameter("noise_lut", _nlut)
		# Pass 8 Toei Practical Miniature Concrete-Limestone Dust Palette (`crwl_011` — warm limestone tops -> cool grey shadows, 0 polka dots!)
		md.set_shader_parameter("top_color", Color(0.86, 0.83, 0.77, a_val))
		md.set_shader_parameter("shadow_color", Color(0.36, 0.39, 0.43, a_val))
		md.set_shader_parameter("soft_depth_m", 3.4)
		md.set_shader_parameter("ember_strength", 0.0)
		md.set_shader_parameter("fade_alpha", 1.0)
		md.set_shader_parameter("noise_scale", 0.14)
		md.set_shader_parameter("billow_speed", 0.72)
		md.set_shader_parameter("seed_offset", float(fi) * 1.7)
		_dust_fade_mats.append(md)

	_mat_spark = ShaderMaterial.new(); _mat_spark.shader = SH_SPARK
	_mat_spark.set_shader_parameter("core_color", Color(1.0, 0.99, 0.92, 1.0))
	_mat_spark.set_shader_parameter("tail_color", Color(1.0, 0.50, 0.05, 1.0))
	_mat_spark.set_shader_parameter("hdr_energy", 11.0)
	_mat_spark.set_shader_parameter("fade_alpha", 1.0)

	_mat_debris = StandardMaterial3D.new()
	_mat_debris.albedo_color = Color(0.46, 0.44, 0.40)
	_mat_debris.roughness = 0.88

	_mesh_puff = SphereMesh.new(); _mesh_puff.radius = 3.0; _mesh_puff.height = 6.0; _mesh_puff.radial_segments = 24; _mesh_puff.rings = 16
	# Razor-sharp HDR metallic welding spark streaks + high-contrast 3D concrete rubble chunks!
	_mesh_spark = BoxMesh.new(); _mesh_spark.size = Vector3(0.30, 0.30, 4.6)
	_mesh_debris = BoxMesh.new(); _mesh_debris.size = Vector3(2.05, 1.12, 2.45)

	_vfx_root = Node3D.new(); _vfx_root.name = "TransformVFX"
	add_child(_vfx_root)

	# Clean Pulsing Toei Red Emergency Siren Lights
	for pos in [Vector3(-18.0, 38.0, -8.0), Vector3(18.0, 38.0, -8.0)]:
		var sl := OmniLight3D.new()
		sl.position = pos
		sl.light_color = Color(1.0, 0.10, 0.08)
		sl.light_energy = 0.0
		sl.omni_range = 65.0
		sl.shadow_enabled = false
		sl.visible = false
		_vfx_root.add_child(sl)
		_siren_lights.append(sl)

	# 3-Bulb Rotating Internal Crimson Optical Strobe Hotspots anchored INSIDE the exact measured 8-Spoke Red Siren Wheel Dome (`(-22.15, 12.60, +13.73)`, `crwl_008.jpg`)!
	var sh_bulb := Shader.new()
	sh_bulb.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r2 = dot(p, p);
	float core = exp(-r2 * 5.5);
	float halo = exp(-r2 * 1.9) * 0.55;
	vec3 col = mix(vec3(1.0, 0.08, 0.05), vec3(1.0, 0.92, 0.85), clamp(core * 1.15, 0.0, 1.0));
	ALBEDO = col * 2.8;
	ALPHA = clamp((core + halo) * smoothstep(1.0, 0.15, length(p)), 0.0, 1.0);
}
"""
	var m_bulb := ShaderMaterial.new(); m_bulb.shader = sh_bulb
	var q_bulb := QuadMesh.new(); q_bulb.size = Vector2(2.6, 2.6)
	for sx in [-1.0, 1.0]:
		var hub := Node3D.new()
		hub.position = Vector3(sx * 22.35, 12.60, 13.73)
		hub.visible = false
		for bi in 3:
			var ang := float(bi) * TAU / 3.0
			var b := MeshInstance3D.new()
			b.mesh = q_bulb; b.material_override = m_bulb
			b.position = Vector3(sx * 0.18, sin(ang) * 1.85, cos(ang) * 1.85)
			b.rotation_degrees = Vector3(0.0, -90.0 if sx < 0.0 else 90.0, 0.0)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hub.add_child(b)
		var wl := OmniLight3D.new()
		wl.position = Vector3(sx * 1.1, 0.0, 0.0)
		wl.light_color = Color(1.0, 0.12, 0.08); wl.light_energy = 10.0; wl.omni_range = 18.0; wl.shadow_enabled = false
		hub.add_child(wl)
		_vfx_root.add_child(hub)
		_wheel_strobes.append(hub)

	# True 35mm Anamorphic Optical Crimson-White Eye-Glint Lens Flare Shader (`uvfa_026.jpg` — needle-tapered, 0 rectangular edges!)
	_eye_glint_root = Node3D.new()
	_eye_glint_root.name = "Anamorphic_Ruby_EyeGlint"
	_eye_glint_root.position = Vector3(0.0, 79.35, 11.45)
	_eye_glint_root.rotation_degrees = Vector3(0.0, 16.0, 0.0)
	_eye_glint_root.visible = false
	_vfx_root.add_child(_eye_glint_root)
	var sh_glint := Shader.new()
	sh_glint.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float intensity = 0.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float edge_x = pow(max(0.0, 1.0 - abs(p.x)), 2.2);
	float edge_y = pow(max(0.0, 1.0 - abs(p.y)), 2.4);
	// Needle-tapered horizontal 35mm anamorphic streak (fades strictly to 0 before x=+-1, preserves razor-sharp visor & silver brow!)
	float h_streak = exp(-abs(p.y) * 34.0) * edge_x;
	float h_halo   = exp(-abs(p.y) * 10.5) * pow(max(0.0, 1.0 - abs(p.x)), 3.0) * 0.30;
	// Subtle vertical star diamond spike
	float v_spike  = exp(-abs(p.x) * 28.0) * edge_y * 0.38;
	// Tight blazing optical ruby-white core centered right on the Robo crimson visor
	float core     = exp(-(p.x * p.x * 46.0 + p.y * p.y * 58.0));
	float glow     = exp(-(p.x * p.x * 11.0 + p.y * p.y * 16.0)) * 0.24;
	float lum = (h_streak * 1.35 + h_halo + v_spike + core * 1.55 + glow) * intensity;
	vec3 col = mix(vec3(1.0, 0.06, 0.09), vec3(1.0, 0.94, 0.92), clamp(core * 1.15 + h_streak * 0.65, 0.0, 1.0));
	ALBEDO = col * 2.4;
	ALPHA = clamp(lum, 0.0, 1.0);
}
"""
	_eye_glint_mat = ShaderMaterial.new(); _eye_glint_mat.shader = sh_glint
	_eye_glint_mat.set_shader_parameter("intensity", 0.0)
	var gq := QuadMesh.new(); gq.size = Vector2(36.0, 14.0)
	var gmi := MeshInstance3D.new()
	gmi.mesh = gq; gmi.material_override = _eye_glint_mat
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eye_glint_root.add_child(gmi)

	# Emerald Turret Ignition Glow (`crwl_012`, measured ctr Z=+15.1, Y=32.5) & Crimson Ruby Visor Flare (`uvfa_025..026`)
	_emerald_light = OmniLight3D.new()
	_emerald_light.position = Vector3(0.0, 33.5, 15.0)
	_emerald_light.light_color = Color(0.14, 1.0, 0.52)
	_emerald_light.light_energy = 0.0; _emerald_light.omni_range = 64.0; _emerald_light.shadow_enabled = false
	_emerald_light.visible = false
	_vfx_root.add_child(_emerald_light)

	_ruby_visor_light = OmniLight3D.new()
	_ruby_visor_light.position = Vector3(0.0, 79.2, 13.5)
	_ruby_visor_light.light_color = Color(1.0, 0.06, 0.08)
	_ruby_visor_light.light_energy = 0.0; _ruby_visor_light.omni_range = 52.0; _ruby_visor_light.shadow_enabled = false
	_ruby_visor_light.visible = false
	_vfx_root.add_child(_ruby_visor_light)

	# Pass 8 Soft Feathered Dusty Pressure-Ripple Shockwave Shader (`crwl_011` — ZERO opaque orange floor sticker!)
	_mesh_ring = PlaneMesh.new(); _mesh_ring.size = Vector2(36.0, 36.0)
	var sh_ring := Shader.new()
	sh_ring.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float band = exp(-pow((r - 0.72) * 5.2, 2.0));
	float ang = atan(p.y, p.x);
	float wisp = 0.72 + 0.28 * sin(ang * 11.0 + TIME * 4.0) * cos(ang * 7.0 - TIME * 2.5);
	float edge = smoothstep(1.0, 0.84, r) * smoothstep(0.32, 0.56, r);
	ALBEDO = mix(vec3(0.62, 0.60, 0.56), vec3(0.86, 0.83, 0.76), band);
	ALPHA = clamp(band * edge * wisp * 0.26, 0.0, 0.28);
}
"""
	_mat_ring = ShaderMaterial.new(); _mat_ring.shader = sh_ring

	# Pre-allocate reusable VFX MeshInstance3D pools (ZERO `new()` / `add_child()` / `queue_free()` hitches on impact beats!)
	_pool_puffs.clear()
	for _pi in range(64):
		var pmi := MeshInstance3D.new()
		pmi.mesh = _mesh_puff; pmi.material_override = _dust_fade_mats[0]
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		pmi.visible = false
		_vfx_root.add_child(pmi)
		_pool_puffs.append(pmi)
	_pool_debris.clear()
	for _di in range(40):
		var dmi := MeshInstance3D.new()
		dmi.mesh = _mesh_debris; dmi.material_override = _mat_debris
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		dmi.visible = false
		_vfx_root.add_child(dmi)
		_pool_debris.append(dmi)
	_pool_sparks.clear()
	for _si in range(24):
		var smi := MeshInstance3D.new()
		smi.mesh = _mesh_spark; smi.material_override = _mat_spark
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		smi.visible = false
		_vfx_root.add_child(smi)
		_pool_sparks.append(smi)
	_pool_rings.clear()
	for _ri in range(6):
		var rmi := MeshInstance3D.new()
		rmi.mesh = _mesh_ring; rmi.material_override = _mat_ring
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		rmi.visible = false
		_vfx_root.add_child(rmi)
		_pool_rings.append(rmi)


func poll_background_preload(dt: float) -> void:
	## Async background-thread GLTF parse + 2-frame invisible Vulkan pipeline warm-up -> ZERO 220ms [F5] freeze & ZERO 54ms B2 shader stutter!
	if active or _qa_freeze_vfx or _qa_freeze_beat0:
		return
	if _rig_node == null:
		if _bg_gltf_failed:
			return
		if not _bg_load_started:
			_start_background_preload()
			return
		_bg_poll_cd -= dt
		if _bg_poll_cd > 0.0:
			return
		_bg_poll_cd = 0.04
		if _bg_gltf_ready:
			if _bg_thread != null and _bg_thread.is_started():
				_bg_thread.wait_to_finish()
			_bg_thread = null
			_bg_gltf_ready = false
			if _bg_gltf_doc != null and _bg_gltf_state != null:
				var gen := _bg_gltf_doc.generate_scene(_bg_gltf_state)
				_bg_gltf_doc = null
				_bg_gltf_state = null
				if gen != null and gen is Node3D:
					_rig_node = gen as Node3D
					_rig_node.rotation_degrees.y = 180.0
					GlbLoaderUtil.optimize_scene_materials(_rig_node, true, true)
					_rig_node.name = "Rig_DekaBase_Transform"
					add_child(_rig_node)
					_anim = GlbLoaderUtil.find_animation_player(_rig_node)
					if _anim != null:
						for n in _anim.get_animation_list():
							GlbLoaderUtil.set_anim_loop(_anim, n, false)
					_rig_node.visible = true
					_bg_prewarm_frames = 2
			return
		if ResourceLoader.exists(GLB_TRANSFORM):
			var st := ResourceLoader.load_threaded_get_status(GLB_TRANSFORM)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				var packed := ResourceLoader.load_threaded_get(GLB_TRANSFORM) as PackedScene
				if packed != null:
					GlbLoaderUtil._packed_scene_cache[GLB_TRANSFORM] = packed
				_load_transform_rig()
				if _rig_node != null:
					_rig_node.visible = true
				_bg_prewarm_frames = 2
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_load_transform_rig()
				if _rig_node == null:
					_bg_gltf_failed = true
				else:
					_bg_prewarm_frames = 2
	elif _bg_prewarm_frames > 0:
		_bg_prewarm_frames -= 1
		if _bg_prewarm_frames == 1:
			# 1-frame tiny scale=0.0001 GPU pipeline warm touching Transform Rig + ALL 5 custom VFX shaders!
			scale = Vector3(0.0001, 0.0001, 0.0001)
			visible = true
			if _rig_node != null: _rig_node.visible = true
			if _pool_puffs.size() >= 2:
				_pool_puffs[0].material_override = _steam_fade_mats[0]; _pool_puffs[0].visible = true
				_pool_puffs[1].material_override = _dust_fade_mats[0]; _pool_puffs[1].visible = true
			if not _pool_debris.is_empty(): _pool_debris[0].visible = true
			if not _pool_sparks.is_empty(): _pool_sparks[0].visible = true
			if not _pool_rings.is_empty(): _pool_rings[0].visible = true
			_set_wheel_strobes_visible(true)
			_set_eye_glint_intensity(0.5)
		elif _bg_prewarm_frames == 0:
			visible = false
			scale = Vector3.ONE
			if _pool_puffs.size() >= 2:
				_pool_puffs[0].visible = false; _pool_puffs[1].visible = false
			if not _pool_debris.is_empty(): _pool_debris[0].visible = false
			if not _pool_sparks.is_empty(): _pool_sparks[0].visible = false
			if not _pool_rings.is_empty(): _pool_rings[0].visible = false
			_set_wheel_strobes_visible(false)
			_set_eye_glint_intensity(0.0)
			_vfx_warm_done = true


func _load_transform_rig() -> void:
	_rig_node = GlbLoaderUtil.load_glb_scene(GLB_TRANSFORM, true)
	if _rig_node != null:
		_rig_node.name = "Rig_DekaBase_Transform"
		add_child(_rig_node)
		_anim = GlbLoaderUtil.find_animation_player(_rig_node)
		if _anim != null:
			for n in _anim.get_animation_list():
				GlbLoaderUtil.set_anim_loop(_anim, n, false)


func _setup_director_camera() -> void:
	_cam_dir = Camera3D.new()
	_cam_dir.name = "Cam_Transform_Director"
	_cam_dir.fov = 44.0
	_cam_dir.near = 0.4
	_cam_dir.far = MegaloCityLayout.CAMERA_FAR_WORLD
	_cam_dof_attr = CameraAttributesPractical.new()
	_cam_dof_attr.dof_blur_far_enabled = false
	_cam_dof_attr.dof_blur_near_enabled = false
	_cam_dof_attr.dof_blur_amount = 0.07
	_cam_dir.attributes = _cam_dof_attr
	add_child(_cam_dir)


func _ensure_rig_loaded() -> void:
	if _rig_node == null:
		if _bg_thread != null and _bg_thread.is_started():
			_bg_thread.wait_to_finish()
		_bg_thread = null
		if _bg_gltf_ready and _bg_gltf_doc != null and _bg_gltf_state != null:
			_bg_gltf_ready = false
			var gen := _bg_gltf_doc.generate_scene(_bg_gltf_state)
			_bg_gltf_doc = null
			_bg_gltf_state = null
			if gen != null and gen is Node3D:
				_rig_node = gen as Node3D
				_rig_node.rotation_degrees.y = 180.0
				GlbLoaderUtil.optimize_scene_materials(_rig_node, true, true)
				_rig_node.name = "Rig_DekaBase_Transform"
				add_child(_rig_node)
				_anim = GlbLoaderUtil.find_animation_player(_rig_node)
				if _anim != null:
					for n in _anim.get_animation_list():
						GlbLoaderUtil.set_anim_loop(_anim, n, false)
		elif _bg_load_started and ResourceLoader.exists(GLB_TRANSFORM):
			var st := ResourceLoader.load_threaded_get_status(GLB_TRANSFORM)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				var packed := ResourceLoader.load_threaded_get(GLB_TRANSFORM) as PackedScene
				if packed != null:
					GlbLoaderUtil._packed_scene_cache[GLB_TRANSFORM] = packed
		if _rig_node == null:
			_load_transform_rig()
	if scale != Vector3.ONE:
		scale = Vector3.ONE
	_bg_prewarm_frames = 0


func has_rig() -> bool:
	if _rig_node != null and _anim != null:
		return true
	return ResourceLoader.exists(GLB_TRANSFORM) or FileAccess.file_exists(ProjectSettings.globalize_path(GLB_TRANSFORM)) or FileAccess.file_exists(GLB_TRANSFORM)


func start_sequence(from_form: int, to_form: int, from_cockpit: bool, was_1p: bool) -> bool:
	_ensure_rig_loaded()
	if _rig_node == null or _anim == null or from_form == to_form:
		return false
	clear_vfx()
	if sfx: sfx.stop_transform_audio()
	start_form = from_form
	target_form = to_form
	_in_cockpit_trigger = from_cockpit
	_pre_cam_was_1p = was_1p
	active = true
	paused = false
	orbit_ty_offset = 0.0
	visible = true
	_rig_node.visible = true
	if _anim != null:
		_anim.active = true
	_queue.clear()
	_fired_cues.clear()
	_ruby_flash = 0.0
	_emerald_energy = 0.0
	_ruby_visor_energy = 0.0
	ruby_flash_changed.emit(0.0)

	# 1) Beat 0 — 4-Shot Toei Bridge Activation Montage (inside Bridge) OR Remote Hub License Launch Cut-In!
	var hl := "D.B.D.S. · DEKABASE CRAWLER LAUNCH!!" if to_form == 1 else ("CHOUKYODAI KIDOU!! DEKABASE ROBO!!" if to_form == 2 else "D.B.D.S. · BASE RECALL SEQUENCE")
	var sub := "SUPER MAGNETIC LOCK · LICENSE/IN · STAND BY!"
	if from_cockpit and bridge != null:
		_queue.append({"kind": "COCKPIT_BEAT0", "dur": 2.20, "headline": hl, "subline": sub, "from": from_form, "to": to_form})
	elif (not from_cockpit) and foot_commander != null:
		_queue.append({"kind": "FOOT_REMOTE_BEAT0", "dur": 1.15, "headline": hl, "subline": "MASTER LICENSE REMOTE LAUNCH!", "from": from_form, "to": to_form})

	# 2) Exact Frame-Locked TV Broadcast Stage Order (C5 90° Stand-Up -> C6 Bridge Blackout/Surge -> C7 Head 180° Eye-Glint -> C8 Hero Dust Reveal + Tilt-Up!)
	if from_form == 0 and to_form == 1:
		_queue.append({"kind": "CLIP", "clip": "AN_Film_HQ_To_Crawler", "start_f": 1, "end_f": 180, "speed": 1.0})
	elif from_form == 1 and to_form == 2:
		_queue.append({"kind": "CLIP", "clip": "AN_Film_Crawler_To_Robo", "start_f": 1, "end_f": 146, "speed": 1.0})
		if from_cockpit and bridge != null:
			_queue.append({"kind": "BRIDGE_BLACKOUT_SURGE", "dur": 1.30})
		_queue.append({"kind": "CLIP", "clip": "AN_Film_Crawler_To_Robo", "start_f": 146, "end_f": 210, "speed": 0.92})
		_queue.append({"kind": "HERO_TILTUP", "dur": 2.45})
	elif from_form == 0 and to_form == 2:
		_queue.append({"kind": "CLIP", "clip": "AN_Film_HQ_To_Crawler", "start_f": 1, "end_f": 180, "speed": 1.18})
		_queue.append({"kind": "CLIP", "clip": "AN_Film_Crawler_To_Robo", "start_f": 1, "end_f": 146, "speed": 1.02})
		if from_cockpit and bridge != null:
			_queue.append({"kind": "BRIDGE_BLACKOUT_SURGE", "dur": 1.30})
		_queue.append({"kind": "CLIP", "clip": "AN_Film_Crawler_To_Robo", "start_f": 146, "end_f": 210, "speed": 0.92})
		_queue.append({"kind": "HERO_TILTUP", "dur": 2.45})
	elif from_form == 2 and to_form == 1:
		_queue.append({"kind": "CLIP", "clip": "AN_Film_Robo_To_Crawler", "start_f": 1, "end_f": 165, "speed": 1.10})
	elif from_form == 1 and to_form == 0:
		_queue.append({"kind": "CLIP", "clip": "AN_Film_Crawler_To_HQ", "start_f": 1, "end_f": 150, "speed": 1.10})
	elif from_form == 2 and to_form == 0:
		_queue.append({"kind": "CLIP", "clip": "AN_Film_Robo_To_Crawler", "start_f": 1, "end_f": 165, "speed": 1.25})
		_queue.append({"kind": "CLIP", "clip": "AN_Film_Crawler_To_HQ", "start_f": 1, "end_f": 150, "speed": 1.20})

	_seq_template = _queue.duplicate(true)
	_total_seq_stages = maxi(1, _queue.size())
	_done_seq_stages = 0
	for sl in _siren_lights:
		sl.light_energy = 8.0
	_advance_stage()
	return true


func jump_to_chapter(ch_idx: int) -> String:
	## Instant Pro DVD Chapter Jump `[1..6]` during active Cinema Showcase!
	if not active or _seq_template.is_empty():
		return ""
	var idx := clampi(ch_idx - 1, 0, _seq_template.size() - 1)
	clear_vfx()
	if sfx: sfx.stop_transform_audio()
	_queue = _seq_template.slice(idx).duplicate(true)
	_done_seq_stages = idx
	_advance_stage()
	return "CH%d/%d · %s" % [idx + 1, _seq_template.size(), _current_shot_slate]


func _apply_cinema_quake(imp_y: float, imp_roll: float, bridge_sparks: bool = false) -> void:
	_quake_vel += Vector3(randf_range(-1.4, 1.4) * absf(imp_y) * 0.18, -absf(imp_y), 0.0)
	_quake_roll_vel += imp_roll
	if bridge != null:
		bridge.apply_bridge_impulse(Vector3(0.0, -absf(imp_y) * 0.045, 0.06), Vector3(-absf(imp_y) * 0.85, 0.0, imp_roll * 1.1), bridge_sparks, 0.18 if bridge_sparks else 0.0)


func replay_current_sequence() -> bool:
	if not active:
		return false
	return start_sequence(start_form, target_form, _in_cockpit_trigger, _pre_cam_was_1p)


func _get_speed_mult() -> float:
	return float(SPEED_PRESETS[clampi(speed_idx, 0, SPEED_PRESETS.size() - 1)])


func toggle_camera_view() -> String:
	cam_mode = (cam_mode + 1) % 3
	cinematic_cam_enabled = (cam_mode == CamMode.TOEI_DIRECTOR)
	_apply_active_camera()
	if cam_mode == CamMode.TOEI_DIRECTOR:
		return "GÓC ĐẠO DIỄN PHIM TOEI"
	if cam_mode == CamMode.FREE_ORBIT_360:
		return "XOAY TỰ DO 360° (Kéo Chuột + Cuộn + W/S)"
	return "GÓC 1P TRONG BUỒNG LÁI" if _in_cockpit_trigger else "GÓC CHỈ HUY DƯỚI PHỐ"


func toggle_speed_mode() -> String:
	speed_idx = (speed_idx + 1) % SPEED_PRESETS.size()
	fast_speed_mode = (speed_idx == 3)
	return SPEED_LABELS[speed_idx]


func toggle_pause() -> bool:
	if not active:
		return false
	paused = not paused
	if sfx: sfx.set_transform_audio_paused(paused)
	return paused


func step_frames(delta_frames: int) -> String:
	## Deterministic ±1F / ±5F director's frame-step inspection (works seamlessly with 360° Free Orbit!)
	if not active:
		return ""
	paused = true
	if sfx: sfx.set_transform_audio_paused(true)
	var df_s := float(delta_frames) / 30.0
	_stage_t = clampf(_stage_t + df_s, _stage_start_s, _stage_end_s)
	_apply_deterministic_stage_frame(true)
	return get_hud_slate_text()


func scrub_stage_01(ratio_01: float) -> void:
	## Interactive scrub across the active film stage from Cinema top timeline bar!
	if not active:
		return
	var r := clampf(ratio_01, 0.0, 1.0)
	_stage_t = lerpf(_stage_start_s, _stage_end_s, r)
	_apply_deterministic_stage_frame(true)


func handle_orbit_input(rel: Vector2) -> void:
	if active and cam_mode == CamMode.FREE_ORBIT_360:
		orbit_yaw -= rel.x * 0.0055
		orbit_pitch = clampf(orbit_pitch - rel.y * 0.0045, -0.78, 0.36)


func handle_orbit_zoom(delta_z: float) -> void:
	if active and cam_mode == CamMode.FREE_ORBIT_360:
		orbit_dist = clampf(orbit_dist + delta_z * 11.0, 34.0, 210.0)


func handle_orbit_pan_y(dy: float) -> void:
	if active and cam_mode == CamMode.FREE_ORBIT_360:
		orbit_ty_offset = clampf(orbit_ty_offset + dy, -36.0, 48.0)


func get_sequence_progress_01() -> float:
	if not active:
		return 0.0
	var sp := clampf((_stage_t - _stage_start_s) / maxf(0.05, _stage_end_s - _stage_start_s), 0.0, 1.0)
	return clampf((float(_done_seq_stages) + sp) / float(maxi(1, _total_seq_stages)), 0.0, 1.0)


func get_stage_progress_01() -> float:
	if not active:
		return 0.0
	return clampf((_stage_t - _stage_start_s) / maxf(0.05, _stage_end_s - _stage_start_s), 0.0, 1.0)


func get_hud_cam_label() -> String:
	if cam_mode == CamMode.TOEI_DIRECTOR: return "Đạo Diễn Toei"
	if cam_mode == CamMode.FREE_ORBIT_360: return "Xoay 360°"
	return "1P Buồng Lái" if _in_cockpit_trigger else "Dưới Phố"


func get_hud_speed_label() -> String:
	if paused: return "TẠM DỪNG"
	return SPEED_LABELS[clampi(speed_idx, 0, SPEED_LABELS.size() - 1)]


func get_hud_slate_text() -> String:
	if not active:
		return "2.35:1  ·  30FPS"
	var sec_now := maxf(0.0, _stage_t)
	var mm := int(sec_now) / 60
	var ss := int(sec_now) % 60
	var ff := int(round((sec_now - floorf(sec_now)) * 30.0)) % 30
	var tc := "%02d:%02d:%02d" % [mm, ss, ff]
	if _stage_kind == "CLIP":
		var f_now := clampi(int(round(_stage_t * 30.0)) + 1, 1, maxi(1, int(round(_stage_dur * 30.0))))
		var f_tot := maxi(1, int(round(_stage_dur * 30.0)))
		return "%s  |  F%03d/%03d · %s · 30FPS" % [_current_shot_slate, f_now, f_tot, tc]
	return "%s  |  %s · 2.35:1 · 30FPS" % [_current_shot_slate, tc]


func skip_to_end() -> void:
	if not active:
		return
	if sfx: sfx.stop_transform_audio(false)
	_queue.clear()
	_finish_all(false)


func _advance_stage() -> void:
	if _queue.is_empty():
		_finish_all()
		return
	_cur_stage = _queue.pop_front()
	_stage_kind = str(_cur_stage["kind"])
	_fired_cues.clear()
	_set_wheel_strobes_visible(false)
	_set_eye_glint_intensity(0.0)

	if _stage_kind == "COCKPIT_BEAT0":
		_stage_start_s = 0.0
		_stage_end_s = float(_cur_stage["dur"])
		_stage_dur = _stage_end_s
		_stage_base_speed = 1.0
		_stage_t = 0.0
		var preview_clip := "AN_Film_HQ_To_Crawler" if start_form == 0 else ("AN_Film_Crawler_To_Robo" if start_form == 1 else "AN_Film_Robo_To_Crawler")
		_seek_clip(preview_clip, 0.0)
		if bridge != null:
			bridge.set_bridge_state(true, false, start_form)
			bridge.set_pilot_head_hidden(false)
			bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.ALERT)
			bridge.trigger_launch_activation(str(_cur_stage["headline"]), str(_cur_stage["subline"]), _stage_dur + 0.4)
		if sfx:
			sfx.set_transform_klaxon(true, -9.5)
			sfx.play_transform_voice("vo_hq_crawler_pa" if target_form == 1 else "vo_hq_evac_jp", 0.5, true)
		_current_shot_slate = "SHOT A1 · crwl_3s"
		var pilot_nm := "DEKARED #01 · BANBAN AKAZA" if pilot_role == "dekared" else "CHỈ HUY DOGGIE KRUGER"
		var lic_nm := "SP LICENSE #01" if pilot_role == "dekared" else "MASTER LICENSE"
		beat_callout.emit(pilot_nm, "BÁO ĐỘNG ĐỎ! SUPER MAGNETIC — CẮM %s — %s" % [lic_nm, str(_cur_stage["headline"])])
		cinema_beat_title.emit("D.B.D.S.  ·  COMMANDER LAUNCH!", str(_cur_stage["headline"]), Color(1.0, 0.34, 0.24))
		_apply_active_camera()

	elif _stage_kind == "FOOT_REMOTE_BEAT0":
		_stage_start_s = 0.0
		_stage_end_s = float(_cur_stage["dur"])
		_stage_dur = _stage_end_s
		_stage_base_speed = 1.0
		_stage_t = 0.0
		var preview_clip := "AN_Film_HQ_To_Crawler" if start_form == 0 else ("AN_Film_Crawler_To_Robo" if start_form == 1 else "AN_Film_Robo_To_Crawler")
		_seek_clip(preview_clip, 0.0)
		_rig_node.visible = true
		if sfx:
			sfx.play_transform_sfx("tf_license_latch", -0.5, 1.0, true)
			sfx.set_transform_klaxon(true, -8.5)
			sfx.play_transform_voice("vo_dekabase_launch" if target_form == 2 else "vo_crawler_launch", 1.0, true)
		_current_shot_slate = "SHOT A0 · SP LICENSE #01" if pilot_role == "dekared" else "SHOT A0 · MASTER LICENSE"
		var r_spk := "DEKARED #01 (HUB S.P.D.)" if pilot_role == "dekared" else "DEKAMASTER #100 (HUB S.P.D.)"
		var r_lic := "SP LICENSE #01" if pilot_role == "dekared" else "MASTER LICENSE"
		beat_callout.emit(r_spk, "%s KÍCH HOẠT TỪ XA! — %s" % [r_lic, str(_cur_stage["headline"])])
		cinema_beat_title.emit("EMERGENCY!!  %s LAUNCH" % r_lic, str(_cur_stage["headline"]), Color(1.0, 0.34, 0.26) if pilot_role == "dekared" else Color(0.28, 0.92, 1.0))
		_apply_active_camera()

	elif _stage_kind == "CLIP":
		var clip_nm := str(_cur_stage["clip"])
		var an := GlbLoaderUtil.resolve_anim_name(_anim, clip_nm)
		if an == &"":
			_advance_stage()
			return
		var alen := _anim.get_animation(an).length
		var sf := int(_cur_stage.get("start_f", 1))
		var ef := int(_cur_stage.get("end_f", int(round(alen * 30.0)) + 1))
		_stage_start_s = clampf(float(maxi(0, sf - 1)) / 30.0, 0.0, alen)
		_stage_end_s = clampf(float(maxi(1, ef - 1)) / 30.0, _stage_start_s + 0.05, alen)
		_stage_dur = alen
		_stage_base_speed = float(_cur_stage.get("speed", 1.0))
		_stage_t = _stage_start_s
		_rig_node.visible = true
		_anim.play(an, 0.0)
		_anim.seek(_stage_t, true)
		_anim.pause()
		if sfx and sf <= 2:
			if clip_nm == "AN_Film_HQ_To_Crawler":
				sfx.set_transform_klaxon(true, -7.5)
			elif clip_nm == "AN_Film_Crawler_To_Robo":
				sfx.set_transform_klaxon(false)
			else:
				sfx.set_transform_klaxon(false)
				sfx.play_transform_sfx("tf_reverse_powerdown", -0.5)
		if bridge != null and sf <= 2:
			bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.ALERT)
		_apply_active_camera()
		_apply_deterministic_stage_frame(false)

	elif _stage_kind == "BRIDGE_BLACKOUT_SURGE":
		# Exact Toei Broadcast Order: C6 (`uvfa_022` 0.0..0.55s Pitch-Dark Blackout -> `uvfa_023` 0.55..1.30s Blinding White-Cyan Floodlight Surge!)
		_stage_start_s = 0.0
		_stage_end_s = float(_cur_stage["dur"])
		_stage_dur = _stage_end_s
		_stage_base_speed = 1.0
		_stage_t = 0.0
		_current_shot_slate = "SHOT C6 · uvfa_022 BLACKOUT"
		if bridge != null:
			# Cut straight into Form 2A (Robo Solo Bare Deck — `rkyv_wide_135s` & `uvfa_022` BLACKOUT) before Surge deploys the 5 Team Stations!
			bridge.set_team_stations_deployed(false, true)
			bridge.set_bridge_state(true, false, 2)
			bridge.set_pilot_head_hidden(false)
			bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.BLACKOUT)
			bridge.trigger_launch_activation("POWER REROUTING · 90° LOCK", "CHUYỂN BUỒNG LÁI CHIẾN ĐẤU ROBO (2A ĐƠN CHỈ HUY) — TÁI PHÂN BỔ NĂNG LƯỢNG!", _stage_dur + 0.25)
			bridge.play_pilot_impact_brace()
		if sfx:
			sfx.set_transform_klaxon(false)
			sfx.play_transform_sfx("tf_robo_blackout_drop", 0.4)
		beat_callout.emit("BUỒNG LÁI CHỈ HUY", "TẮT ĐÈN TÁI PHÂN BỔ NĂNG LƯỢNG 12.600 TẤN — CHỜ KHỞI ĐỘNG LÕI ROBO!!")
		cinema_beat_title.emit("POWER REROUTING · uvfa_022", "TẮT ĐÈN BUỒNG LÁI · TẬP TRUNG NĂNG LƯỢNG LÕI D.B.D.S.", Color(0.28, 0.86, 1.0))
		_apply_active_camera()

	elif _stage_kind == "HERO_TILTUP":
		# C8 (`uvfa_027` Wide Dust Reveal -> `uvfa_028..030` Continuous Toe-to-Helmet Vertical Tilt-Up!)
		_stage_start_s = 0.0
		_stage_end_s = float(_cur_stage["dur"])
		_stage_dur = _stage_end_s
		_stage_base_speed = 1.0
		_stage_t = 0.0
		_rig_node.visible = false # Parent mecha/viewer switches seamlessly to Hero Suit `dekabase.glb` right off crimson eye-glint flare!
		_ruby_flash = 0.94
		ruby_flash_changed.emit(_ruby_flash)
		_spawn_dust_burst(Vector3(0.0, 2.5, 0.0), 18, 28.0, 15.0)
		_spawn_dust_burst(Vector3(-14.0, 4.0, -18.0), 10, 20.0, 10.0)
		_spawn_dust_burst(Vector3( 14.0, 4.0, -18.0), 10, 20.0, 10.0)
		_spawn_seismic_ring(Vector3(0.0, 0.6, 0.0), 4.6)
		if bridge != null:
			bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.SURGE)
		if sfx:
			sfx.set_transform_klaxon(false)
			sfx.play_transform_voice("vo_pa_all_set_up", 1.2, true)
			sfx.play_transform_sfx("tf_robo_fanfare_complete", -0.5)
			sfx.play_transform_sfx("mecha_step", 0.0, 0.88)
		_current_shot_slate = "SHOT C8 · uvfa_027 HERO"
		beat_callout.emit("DEKABASE SYSTEM", "ALL IS SETTLED. ALL SET UP!! — DEKABASE ROBO 88,5M SẴN SÀNG CHIẾN ĐẤU!!")
		cinema_beat_title.emit("ALL IS SETTLED.  ALL SET UP!!", "DEKABASE ROBO · 88,5M · 12.600 TẤN XUẤT KÍCH!", Color(1.0, 0.84, 0.24))
		_apply_active_camera()


func _apply_active_camera() -> void:
	if not active:
		return
	var is_bridge_stage := (_stage_kind == "COCKPIT_BEAT0" or _stage_kind == "BRIDGE_BLACKOUT_SURGE")
	for sl in _siren_lights:
		if is_instance_valid(sl):
			sl.visible = not is_bridge_stage
	var want_street_cmd := (cam_mode == CamMode.FIRST_PERSON_OR_STREET and not _in_cockpit_trigger and not (is_bridge_stage and cam_mode == CamMode.TOEI_DIRECTOR))
	if not want_street_cmd and foot_commander != null and foot_commander.has_method("set_active_mode") and bool(foot_commander.get("is_active")):
		foot_commander.call("set_active_mode", false)
	if is_bridge_stage and cam_mode == CamMode.TOEI_DIRECTOR and bridge != null and bridge.cam_action_cutin != null:
		bridge.visible = true
		bridge.set_bridge_state(true, false, start_form if _stage_kind == "COCKPIT_BEAT0" else 2)
		bridge.set_pilot_head_hidden(false)
		bridge.cam_action_cutin.current = true
		return
	if cam_mode == CamMode.FIRST_PERSON_OR_STREET:
		if _in_cockpit_trigger and bridge != null:
			bridge.visible = true
			bridge.set_bridge_state(true, false, target_form)
			bridge.set_pilot_head_hidden(true)
			bridge.cam_1p_helm.current = true
			return
		elif (not _in_cockpit_trigger) and foot_commander != null and foot_commander.has_method("set_active_mode"):
			if bridge != null:
				bridge.visible = false
			foot_commander.call("set_active_mode", true)
			return
	if bridge != null:
		bridge.visible = false
	if _cam_dir != null:
		_cam_dir.current = true


func is_showing_hero_tiltup() -> bool:
	return active and _stage_kind == "HERO_TILTUP"


func is_showing_cockpit_beat0() -> bool:
	return active and (_stage_kind == "COCKPIT_BEAT0" or _stage_kind == "BRIDGE_BLACKOUT_SURGE")


func get_current_shake() -> float:
	return _shake


func step(dt: float) -> void:
	_time += dt
	# Rotate internal 3-bulb siren wheel strobes smoothly (`crwl_008`)!
	for i in _wheel_strobes.size():
		if _wheel_strobes[i].visible:
			_wheel_strobes[i].rotation.x += dt * (6.4 if i == 0 else -6.4)
	if not _qa_freeze_vfx and not paused:
		_step_puffs(dt)
		_step_rings(dt)
	if _ruby_flash > 0.0 and not paused:
		_ruby_flash = maxf(0.0, _ruby_flash - dt * 2.3)
		ruby_flash_changed.emit(_ruby_flash)
	if _emerald_energy > 0.0 and not paused:
		_emerald_energy = maxf(0.0, _emerald_energy - dt * 15.0)
		if _emerald_light != null:
			_emerald_light.light_energy = _emerald_energy
			_emerald_light.visible = (_emerald_energy > 0.01)
	if _ruby_visor_energy > 0.0 and not paused:
		_ruby_visor_energy = maxf(0.0, _ruby_visor_energy - dt * 16.0)
		if _ruby_visor_light != null:
			_ruby_visor_light.light_energy = _ruby_visor_energy
			_ruby_visor_light.visible = (_ruby_visor_energy > 0.01)
	# Subtle 12,600-ton Crawler wing-slam suspension compression rebound (`B4 crwl_011`)!
	if absf(_rig_rebound_y) > 0.002 and not paused:
		_rig_rebound_y = lerpf(_rig_rebound_y, 0.0, clampf(dt * 9.5, 0.0, 1.0))
		if _rig_node != null: _rig_node.position.y = _rig_rebound_y
	if not active:
		return

	if cam_mode == CamMode.FREE_ORBIT_360:
		_step_free_orbit_camera()
	if paused:
		return

	# 100% Frame-Locked Advance (ZERO speed/camera desync at 0.25x / 0.5x / 1x / 2x!)
	_stage_t += dt * _stage_base_speed * _get_speed_mult()
	_shake = maxf(0.0, _shake - dt * 1.55)
	var sdt := minf(dt, 0.033)
	_quake_vel += (-50.0 * _quake_pos - 7.6 * _quake_vel) * sdt
	_quake_pos = (_quake_pos + _quake_vel * sdt).clamp(Vector3(-2.4, -3.2, -1.6), Vector3(2.4, 2.2, 1.6))
	_quake_roll_vel += (-44.0 * _quake_roll - 7.0 * _quake_roll_vel) * sdt
	_quake_roll = clampf(_quake_roll + _quake_roll_vel * sdt, -4.2, 4.2)

	# Pulse red emergency siren lights (strictly OFF during interior Cockpit Beat 0 & pitch-black Bridge Blackout!)
	var is_br_stage := (_stage_kind == "COCKPIT_BEAT0" or _stage_kind == "BRIDGE_BLACKOUT_SURGE")
	for i in _siren_lights.size():
		if is_br_stage:
			_siren_lights[i].light_energy = 0.0
			_siren_lights[i].visible = false
		else:
			var se := 12.0 * maxf(0.0, sin(_time * 11.0 + float(i) * PI))
			_siren_lights[i].light_energy = se
			_siren_lights[i].visible = (se > 0.01)

	_apply_deterministic_stage_frame(false)

	if _stage_t >= _stage_end_s:
		_done_seq_stages += 1
		_advance_stage()


func _apply_deterministic_stage_frame(is_manual_scrub: bool) -> void:
	var stage_p := clampf((_stage_t - _stage_start_s) / maxf(0.05, _stage_end_s - _stage_start_s), 0.0, 1.0)
	if _stage_kind == "COCKPIT_BEAT0":
		_step_beat0(stage_p, is_manual_scrub)
	elif _stage_kind == "FOOT_REMOTE_BEAT0":
		_step_foot_remote_beat0(stage_p)
	elif _stage_kind == "BRIDGE_BLACKOUT_SURGE":
		_step_bridge_blackout_surge(stage_p, is_manual_scrub)
	elif _stage_kind == "CLIP":
		var clip_nm := str(_cur_stage["clip"])
		if _anim != null:
			_anim.seek(clampf(_stage_t, 0.0, _stage_dur), true)
		var clip_p := clampf(_stage_t / maxf(0.05, _stage_dur), 0.0, 1.0)
		_step_clip_cues_and_camera(clip_nm, clip_p, is_manual_scrub)
	elif _stage_kind == "HERO_TILTUP":
		_auto_orbit_ty = 44.0
		if cam_mode == CamMode.TOEI_DIRECTOR:
			_step_hero_tiltup_camera(stage_p)
	if cam_mode == CamMode.FREE_ORBIT_360:
		_step_free_orbit_camera()


func _step_free_orbit_camera() -> void:
	var ty := clampf(_auto_orbit_ty + orbit_ty_offset, 8.0, 88.0)
	var cp := Vector3(
		sin(orbit_yaw) * cos(orbit_pitch) * orbit_dist,
		maxf(4.5, ty - sin(orbit_pitch) * orbit_dist),
		cos(orbit_yaw) * cos(orbit_pitch) * orbit_dist
	)
	_aim_local(cp, Vector3(0.0, ty, 0.0), 46.0)


func _cue_once(key: String, p: float, threshold: float, skip_if_scrub: bool = false) -> bool:
	if skip_if_scrub:
		return false
	if p >= threshold and not _fired_cues.has(key):
		_fired_cues[key] = true
		return true
	return false


func _set_wheel_strobes_visible(vis: bool) -> void:
	for h in _wheel_strobes:
		h.visible = vis


func _set_eye_glint_intensity(val: float) -> void:
	if _eye_glint_root == null:
		return
	var v := clampf(val, 0.0, 1.0)
	_eye_glint_root.visible = (v > 0.02)
	if _eye_glint_root.visible and _eye_glint_mat != null:
		_eye_glint_root.scale = Vector3(lerpf(0.45, 1.15, v), lerpf(0.55, 1.05, v), 1.0)
		_eye_glint_mat.set_shader_parameter("intensity", v)


func _step_beat0(p: float, is_scrub: bool) -> void:
	## Authentic 4-Shot Toei Bridge Activation Montage (`A1 crwl_3s Dutch Tilt` -> `A2 ep49_110s SWP34` -> `A3 rkyv_189s LICENSE/IN` -> `A4 crwl_10s/tn_02 Red-Ball Joystick`)!
	if bridge == null:
		return
	if _cue_once("b0_swp", p, 0.25, is_scrub):
		if sfx: sfx.play_transform_sfx("tf_swp34_switches", -1.2, 1.0, true)
	if _cue_once("b0_lic", p, 0.46, is_scrub):
		if sfx:
			sfx.play_transform_sfx("tf_license_latch", -0.4, 1.0, true)
			sfx.play_transform_sfx("tf_pa_chime", -2.2, 1.0, true)
	if _cue_once("b0_stick", p, 0.68, is_scrub):
		if sfx:
			sfx.play_transform_voice("vo_dekabase_launch" if target_form == 2 else "vo_crawler_launch", 1.2, true)
			sfx.play_transform_sfx("tf_ignition_boom", 0.2)

	if cam_mode != CamMode.TOEI_DIRECTOR:
		return
	if p < 0.25:
		# A1 (`crwl_3s.jpg`): Dramatic +11° Dutch-Tilt low-angle looking up at Commander under crimson strobe!
		_current_shot_slate = "SHOT A1 · crwl_3s ALERT"
		var t := smoothstep(0.0, 1.0, p / 0.25)
		bridge.aim_action_cutin_local(Vector3(lerpf(0.96, 0.84, t), 1.10, -0.56), Vector3(0.0, 1.38, -0.18), 50.0, 11.0)
	elif p < 0.46:
		# A2 (`ep49_110s.jpg`): Tight 45° top-down macro on SUPER MAGNETIC illuminated white buttons + green jewel pilot LED!
		_current_shot_slate = "SHOT A2 · ep49_110s SUPER MAGNETIC"
		var t := smoothstep(0.0, 1.0, (p - 0.25) / 0.21)
		bridge.aim_action_cutin_local(Vector3(lerpf(-0.46, -0.32, t), 1.54, -0.78), Vector3(-0.42, 1.05, -1.25), 38.0, 0.0, true)
	elif p < 0.68:
		# A3 (`rkyv_189s.jpg`): Tight macro on `...LICENSE/IN` red-bordered dock flashing crimson LED!
		_current_shot_slate = "SHOT A3 · rkyv_189s LICENSE"
		var t := smoothstep(0.0, 1.0, (p - 0.46) / 0.22)
		bridge.aim_action_cutin_local(Vector3(lerpf(0.96, 0.82, t), 1.46, -0.84), Vector3(0.52, 1.08, -1.25), 38.0, 0.0, true)
	else:
		# A4 (`crwl_10s.jpg` + `tn_02.jpg`): Heroic side-3/4 macro on `D.B.D.S.` Screen + Red-Ball Launch Stick slammed `-28°`!
		_current_shot_slate = "SHOT A4 · tn_02 RED STICK"
		var t := smoothstep(0.0, 1.0, (p - 0.68) / 0.32)
		bridge.aim_action_cutin_local(Vector3(lerpf(1.16, 1.02, t), lerpf(1.50, 1.42, t), lerpf(0.42, 0.26, t)), Vector3(-0.06, 1.15, -1.04), lerpf(54.0, 48.0, t), 0.0)


func _step_bridge_blackout_surge(p: float, is_scrub: bool) -> void:
	## Authentic Toei C6 (`uvfa_022` 0.0..0.44 Pitch-Dark Blue Blackout -> `uvfa_023` 0.44..1.00 Blinding White-Cyan Floodlight Surge!)
	if bridge == null:
		return
	var is_surge := p >= 0.44
	if _cue_once("c6_surge", p, 0.44, is_scrub):
		# Surge deploys all 5 Team Stations smoothly out of the floor (`Form 2A -> Form 2B`, exact `uvfa_023` / `uvfa_44s`!)
		bridge.set_team_stations_deployed(true, false)
		bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.SURGE)
		bridge.trigger_launch_activation("D.B.D.S.  ·  FULL POWER SURGE!!", "TRIỂN KHAI 6 TRẠM CHIẾN ĐẤU (2B) — KHỞI ĐỘNG KÍNH MẮT ĐỎ RUBY!", 1.2)
		if sfx:
			sfx.play_transform_sfx("tf_robo_bridge_surge", 0.4)
			sfx.play_transform_sfx("tf_pa_chime", -1.6, 1.14, true)
		cinema_beat_title.emit("POWER SURGE!!  ·  uvfa_023", "BÙNG SÁNG BUỒNG LÁI DẠNG 2B — TRIỂN KHAI 6 TRẠM CHIẾN ĐẤU!", Color(0.55, 0.98, 1.0))
	elif is_scrub:
		bridge.set_team_stations_deployed(is_surge, true)
		bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.SURGE if is_surge else UniversalWalkableBridge.BridgeLightMode.BLACKOUT)
	_current_shot_slate = "SHOT C6 · uvfa_023 SURGE" if is_surge else "SHOT C6 · uvfa_022 BLACKOUT"
	if cam_mode == CamMode.TOEI_DIRECTOR:
		# Unobstructed front-facing symmetric wide portrait (`Z=-1.36` between DBDS & Desk, looking straight at Commander + bright Bridge walls/pedestals, `uvfa_022/023`)!
		var t := smoothstep(0.0, 1.0, p)
		bridge.aim_action_cutin_local(Vector3(0.0, lerpf(1.56, 1.60, t), lerpf(-1.40, -1.32, t)), Vector3(0.0, 1.32, 0.35), lerpf(62.0, 58.0, t), 0.0)


func _step_foot_remote_beat0(p: float) -> void:
	_auto_orbit_ty = 34.0
	if cam_mode != CamMode.TOEI_DIRECTOR or foot_commander == null:
		return
	var fp_l := to_local(foot_commander.global_position)
	var cam_l := fp_l + Vector3(lerpf(2.8, 3.4, p), lerpf(1.55, 1.95, p), lerpf(-4.2, -3.5, p))
	var tgt_l := fp_l.lerp(Vector3(0.0, 26.0, 0.0), lerpf(0.08, 0.35, p)) + Vector3(0.0, 1.35, 0.0)
	_aim_local(cam_l, tgt_l, lerpf(46.0, 52.0, p))


func _step_clip_cues_and_camera(clip_nm: String, p: float, is_scrub: bool) -> void:
	# Smooth bridge height tracking for realistic 1P Cockpit Windshield Ride (`[C]` toggle!)
	if bridge != null:
		if clip_nm == "AN_Film_HQ_To_Crawler":
			var d_frac := clampf((p - 0.30) / 0.35, 0.0, 1.0)
			bridge.position = Vector3(0.0, lerpf(48.0, 39.5, d_frac), lerpf(0.0, -15.0, d_frac))
			bridge.rotation_degrees.x = sin(d_frac * PI) * -3.5
		elif clip_nm == "AN_Film_Crawler_To_Robo":
			var r_frac := clampf((p - 0.35) / 0.32, 0.0, 1.0)
			bridge.position = Vector3(0.0, lerpf(39.5, 75.5, r_frac), lerpf(-15.0, -15.0, r_frac))
			bridge.rotation_degrees.x = sin(r_frac * PI) * 5.2
		elif clip_nm == "AN_Film_Robo_To_Crawler":
			var b_frac := clampf((p - 0.25) / 0.45, 0.0, 1.0)
			bridge.position = Vector3(0.0, lerpf(75.5, 39.5, b_frac), -15.0)
			bridge.rotation_degrees.x = sin(b_frac * PI) * -4.2
		elif clip_nm == "AN_Film_Crawler_To_HQ":
			var u_frac := clampf((p - 0.30) / 0.50, 0.0, 1.0)
			bridge.position = Vector3(0.0, lerpf(39.5, 48.0, u_frac), lerpf(-15.0, 0.0, u_frac))
			bridge.rotation_degrees.x = sin(u_frac * PI) * 3.0

	# =========================================================================
	# (B) HQ -> CRAWLER (`AN_Film_HQ_To_Crawler`, 5 Canonical Toei Cuts B1..B5!)
	# =========================================================================
	if clip_nm == "AN_Film_HQ_To_Crawler":
		_auto_orbit_ty = lerpf(34.0, 19.0, smoothstep(0.28, 0.72, p))
		_set_wheel_strobes_visible(p < 0.22)
		_set_eye_glint_intensity(0.0)

		if _cue_once("hq_siren", p, 0.02, is_scrub):
			if sfx:
				sfx.set_transform_klaxon(true, -6.5)
				sfx.play_transform_sfx("mecha_turbine_shift", -1.8)
			beat_callout.emit("DEKABASE SYSTEM", "CẢNH BÁO SƠ TÁN! KHỞI ĐỘNG BÁNH CÒI ĐỎ — TÁCH KHÓA THÂN TRÊN HQ!")
			cinema_beat_title.emit("D.B.D.S.  ·  HQ ➔ CRAWLER", "BÁNH CÒI ĐỎ 8 CHẤU QUAY · TÁCH KHÓA THÂN TRÊN!", Color(0.24, 0.92, 1.0))
		if _cue_once("hq_steam1", p, 0.16, is_scrub):
			if sfx:
				sfx.play_transform_sfx("transform_lock_clank", -1.0)
				sfx.play_transform_sfx("tf_hq_steam_vent", 0.2)
			_spawn_steam_seam(25.2, true)
			_shake = 0.52
		if _cue_once("hq_steam2", p, 0.22, is_scrub):
			_spawn_steam_seam(24.6, true)
			_shake = 0.42
		if _cue_once("hq_steam3", p, 0.28, is_scrub):
			if sfx: sfx.play_transform_sfx("tf_hq_steam_vent", -1.0, 1.06)
			_spawn_steam_seam(23.5, true)
		if _cue_once("hq_descent", p, 0.34, is_scrub):
			if sfx: sfx.play_transform_sfx("tf_hq_crane_descent", -0.4)
			_spawn_steam_seam(17.5, false)
			cinema_beat_title.emit("CRAWLER DESCENT  ·  crwl_010", "TAY ĐÒN CHÉO TITAN & XÍCH BỤNG HẠ THÂN TRÊN -24M!", Color(0.32, 0.92, 1.0))
		if _cue_once("hq_hull_land", p, 0.64, is_scrub):
			if sfx: sfx.play_transform_sfx("mecha_step", -0.5, 0.92)
			_spawn_dust_burst(Vector3(0.0, 1.8, -36.0), 14, 20.0, 9.5)
			_spawn_debris_burst(Vector3(0.0, 1.2, -36.0), 12, 18.0)
			_spawn_seismic_ring(Vector3(0.0, 0.45, -36.0), 2.8)
			_shake = 0.80
			_apply_cinema_quake(14.0, -8.0, false)
		if _cue_once("hq_wing_slam", p, 0.785, is_scrub):
			if sfx:
				sfx.set_transform_klaxon(false)
				sfx.play_transform_sfx("tf_crawler_wing_slam", 0.6)
				sfx.play_transform_sfx("transform_lock_clank", -1.2)
			# Exact measured Z=-46.5 directly beneath slammed Front Wing Treads (`crwl_011`) + 12,600-ton suspension rebound!
			_rig_rebound_y = -0.35
			if _rig_node != null: _rig_node.position.y = _rig_rebound_y
			_spawn_dust_burst(Vector3(-22.0, 2.0, -46.5), 16, 22.0, 11.5)
			_spawn_dust_burst(Vector3( 22.0, 2.0, -46.5), 16, 22.0, 11.5)
			_spawn_debris_burst(Vector3(-20.0, 1.2, -46.5), 10, 20.0)
			_spawn_debris_burst(Vector3( 20.0, 1.2, -46.5), 10, 20.0)
			_spawn_seismic_ring(Vector3(0.0, 0.45, -46.5), 3.6)
			_shake = 1.12
			_apply_cinema_quake(22.0, 14.0, false)
			cinema_beat_title.emit("WING TREAD IMPACT!!  ·  crwl_011", "12.600 TẤN ĐẬP XÍCH VAI TRƯỚC XUỐNG ĐẠI LỘ!", Color(1.0, 0.78, 0.22))
		if _cue_once("hq_turrets", p, 0.83, is_scrub):
			if sfx: sfx.play_transform_sfx("tf_crawler_turret_lock", -0.4)
			beat_callout.emit("DEKABASE CRAWLER", "NÂNG PHÁO LỤC BẢO 4×4 (+70°) — PHÁO ĐÀI DI ĐỘNG 81,8M XUẤT KÍCH!!")
			cinema_beat_title.emit("DEKABASE CRAWLER  ·  crwl_012", "PHÁO LỤC BẢO 4×4 KHÓA GÓC +70° · SẴN SÀNG XUẤT KÍCH!", Color(0.20, 1.0, 0.56))
		if _cue_once("hq_turret_lock", p, 0.94, is_scrub):
			_emerald_energy = 26.0
			if _emerald_light != null:
				_emerald_light.light_energy = _emerald_energy
				_emerald_light.visible = true
			if sfx: sfx.play_transform_sfx("tf_crawler_engine_surge", -0.4)
			_shake = 0.45

		# 5 Exact TV-Grounded Camera Cuts (`B1 crwl_008` -> `B2 crwl_009` -> `B3 crwl_010` -> `B4 crwl_011` -> `B5 crwl_012`)
		if p < 0.155:
			_current_shot_slate = "SHOT B1 · crwl_008 SIREN"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				var t := smoothstep(0.0, 1.0, p / 0.155)
				_aim_local(Vector3(-42.0, lerpf(10.8, 11.8, t), lerpf(2.0, 9.0, t)), Vector3(-21.2, 12.6, 13.7), 34.0)
		elif p < 0.322:
			_current_shot_slate = "SHOT B2 · crwl_009 STEAM"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				var t := smoothstep(0.0, 1.0, (p - 0.155) / 0.167)
				_aim_local(Vector3(-46.0, 24.8, lerpf(-24.0, -14.0, t)), Vector3(-12.0, 26.0, -2.0), 34.0)
		elif p < 0.656:
			_current_shot_slate = "SHOT B3 · crwl_010 BOOM"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				# Extreme 26mm worm's-eye wide angle (`FOV=56°`) looking UP UNDER advancing prow & diagonal boom!
				var t := smoothstep(0.0, 1.0, (p - 0.322) / 0.334)
				_aim_local(Vector3(lerpf(-32.0, -44.0, t), lerpf(4.2, 6.2, t), lerpf(-58.0, -76.0, t)), Vector3(0.0, lerpf(24.0, 15.0, t), lerpf(-16.0, -26.0, t)), 56.0)
		elif p < 0.828:
			_current_shot_slate = "SHOT B4 · crwl_011 SLAM"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				# Street-level telephoto (`Y=3.2m`) right onto slamming S.P.D front wing pod at Z=-46.5!
				var t := smoothstep(0.0, 1.0, (p - 0.656) / 0.172)
				_aim_local(Vector3(-56.0, lerpf(3.2, 5.2, t), lerpf(-84.0, -78.0, t)), Vector3(-14.0, 10.5, -44.0), 40.0)
		else:
			_current_shot_slate = "SHOT B5 · crwl_012 TURRETS"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				# Low-angle sky-backed upward close-up isolating twin 4x4 emerald turrets at (0, 32.5, +15.1)!
				var t := smoothstep(0.0, 1.0, (p - 0.828) / 0.172)
				_aim_local(Vector3(lerpf(-42.0, -56.0, t), lerpf(16.0, 22.0, t), lerpf(-14.0, -28.0, t)), Vector3(0.0, 30.0, 14.0), 42.0)

	# =========================================================================
	# (C) CRAWLER -> ROBO (`AN_Film_Crawler_To_Robo`, Cuts C1..C5 & C7!)
	# =========================================================================
	elif clip_nm == "AN_Film_Crawler_To_Robo":
		_set_wheel_strobes_visible(false)
		if p < 0.35:
			_auto_orbit_ty = 24.0
		elif p < 0.70:
			_auto_orbit_ty = lerpf(24.0, 44.0, smoothstep(0.35, 0.70, p))
		else:
			_auto_orbit_ty = 78.5

		if _cue_once("cr_arm_swing", p, 0.02, is_scrub):
			if sfx:
				sfx.play_transform_sfx("tf_pa_chime", -2.2, 1.0, true)
				sfx.play_transform_voice("vo_pa_standby_robot", 1.0, true)
			beat_callout.emit("DEKABASE SYSTEM", "STAND BY FOR ROBOT POSITION — VUNG CẲNG TAY BÁNH CÒI ĐỎ +135° LẮP KHỚP VAI!")
			cinema_beat_title.emit("STAND BY FOR ROBOT POSITION!!", "uvfa_006..008 · VUNG CẲNG TAY + BÁNH CÒI ĐỎ 8 CHẤU +135°!", Color(1.0, 0.32, 0.24))
		if _cue_once("cr_arms_pa", p, 0.06, is_scrub):
			# Zero-BGM raw mechanical arm +135-deg servo swing & magnetic clamp SFX (zero overlap with Standby PA voice!)
			if sfx: sfx.play_transform_sfx("tf_robo_arm_swing", -0.5)
		if _cue_once("cr_arm_dock", p, 0.22, is_scrub):
			if sfx: sfx.play_transform_sfx("transform_lock_clank", 0.2)
			# Exact measured shoulder socket (-22.5, 9.5, -27.0) with crisp welding sparks!
			_spawn_clamp_sparks(Vector3(-22.5, 9.5, -27.0))
			_spawn_clamp_sparks(Vector3( 22.5, 9.5, -27.0))
			_shake = 0.82
		if _cue_once("cr_jaw_open", p, 0.27, is_scrub):
			if sfx: sfx.play_transform_sfx("tf_hq_steam_vent", -1.2, 0.88)
			cinema_beat_title.emit("HEAD UNLOCK · uvfa_012", "HÁ HÀM DƯỚI ĐẦU CHÓ +52° · MỞ KHÓA TRỤC CỔ!", Color(0.36, 0.90, 1.0))
		if _cue_once("cr_standup", p, 0.36, is_scrub):
			if sfx:
				sfx.play_transform_voice("vo_pa_stand_up", 1.1, true)
				sfx.play_transform_sfx("transform_crawler_robo", -2.2)
			_spawn_dust_burst(Vector3(0.0, 2.5, 10.0), 16, 26.0, 13.0)
			_spawn_debris_burst(Vector3(0.0, 1.2, 10.0), 14, 22.0)
			_shake = 0.98
			_apply_cinema_quake(18.0, -11.0, false)
			beat_callout.emit("DEKABASE SYSTEM", "CHOUKYODAI KIDOU!! ĐỨNG DẬY 90° · XÒE CỬA BƯỚM NGỰC VÀNG 180°!!")
			cinema_beat_title.emit("CHOUKYODAI KIDOU!!  uvfa_018..021", "ĐỨNG DẬY 90° · XÒE CỬA BƯỚM LƯỚI VÀNG 180°!", Color(1.0, 0.82, 0.22))
		if _cue_once("cr_chest_lock", p, 0.65, is_scrub):
			if sfx:
				sfx.play_transform_sfx("tf_robo_chest_triple_lock", 0.6)
				sfx.play_transform_sfx("tf_hq_steam_vent", -1.8, 0.95)
			_spawn_seismic_ring(Vector3(0.0, 0.45, 8.0), 3.8)
			_spawn_debris_burst(Vector3(0.0, 1.2, 8.0), 12, 20.0)
			_shake = 1.10
			_apply_cinema_quake(20.0, 12.0, false)
		if _cue_once("cr_head_spin", p, 0.72, is_scrub):
			if sfx:
				sfx.play_transform_sfx("tf_robo_head_spin_lock", 0.4, 1.0, true)
				sfx.play_transform_voice("vo_pa_blast_off", 1.0, true)
			beat_callout.emit("DEKABASE SYSTEM", "XOAY MŨ ĐẦU CHÓ 180° — KHỞI ĐỘNG KÍNH MẮT ĐỎ RUBY CRIMSON!!")
			cinema_beat_title.emit("ROBO HEAD LOCK  ·  uvfa_024..026", "XOAY MŨ ĐẦU CHÓ 180° · BÙNG SÁNG KÍNH MẮT ĐỎ RUBY!", Color(1.0, 0.16, 0.18))
		if _cue_once("cr_visor_ignite", p, 0.84, is_scrub):
			_ruby_visor_energy = 26.0
			if _ruby_visor_light != null:
				_ruby_visor_light.light_energy = _ruby_visor_energy
				_ruby_visor_light.visible = true
		if _cue_once("cr_visor_flash", p, 0.90, is_scrub):
			_ruby_flash = 0.88
			_ruby_visor_energy = 32.0
			if _ruby_visor_light != null:
				_ruby_visor_light.light_energy = _ruby_visor_energy
				_ruby_visor_light.visible = true
			ruby_flash_changed.emit(_ruby_flash)
			# Authentic 2004 Toei Crimson Ruby Visor Sub-Boom + Crystalline Eye-Glint Chime (ZERO DekaMaster henshin reuse!)
			if sfx: sfx.play_transform_sfx("tf_robo_visor_eye_glint", 0.8)
			_shake = 0.65

		# Deterministic Anamorphic Crimson-White Optical Eye-Glint Star (`uvfa_026`, p = 0.89..1.00)!
		if p >= 0.89:
			var gf := clampf((p - 0.89) / 0.11, 0.0, 1.0)
			_set_eye_glint_intensity(sin(gf * PI * 0.85))
			if _ruby_visor_light != null and is_scrub:
				_ruby_visor_light.light_energy = 28.0 * gf
		elif p >= 0.83:
			_set_eye_glint_intensity(0.0)
			if _ruby_visor_light != null and is_scrub:
				_ruby_visor_light.light_energy = 18.0
		else:
			_set_eye_glint_intensity(0.0)

		# Exact TV-Grounded Multi-Cut Camera (`C1A` -> `C1B` -> `C2` -> `C3` -> `C4/C5` -> `C7 IMAX Head & Eye-Glint`)!
		if p < 0.086:
			_current_shot_slate = "SHOT C1A · uvfa_006 UNCLAMP"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				var t := smoothstep(0.0, 1.0, p / 0.086)
				_aim_local(Vector3(-76.0, 18.0, lerpf(20.0, 12.0, t)), Vector3(-22.0, 16.0, 4.0), 38.0)
		elif p < 0.171:
			_current_shot_slate = "SHOT C1B · uvfa_008 ARM ARC"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				var t := smoothstep(0.0, 1.0, (p - 0.086) / 0.085)
				_aim_local(Vector3(-68.0, 14.0, lerpf(-38.0, -30.0, t)), Vector3(-24.0, 30.0, -5.0), 42.0)
		elif p < 0.257:
			_current_shot_slate = "SHOT C2 · uvfa_009 LOCK"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				var t := smoothstep(0.0, 1.0, (p - 0.171) / 0.086)
				_aim_local(Vector3(-56.0, 11.5, lerpf(-44.0, -38.0, t)), Vector3(-22.0, 8.0, -27.0), 36.0)
		elif p < 0.362:
			_current_shot_slate = "SHOT C3 · uvfa_012 JAW"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				var t := smoothstep(0.0, 1.0, (p - 0.257) / 0.105)
				_aim_local(Vector3(lerpf(-24.0, -18.0, t), 28.0, -54.0), Vector3(0.0, 36.5, -18.0), 34.0)
		elif p < 0.700:
			_current_shot_slate = "SHOT C5 · uvfa_019 STAND-UP"
			if cam_mode == CamMode.TOEI_DIRECTOR:
				# Single locked heroic front-3/4 low-angle street shot (`Y=12m`) watching continuous 90° stand-up + 180° butterfly chest!
				var t := smoothstep(0.0, 1.0, (p - 0.362) / 0.338)
				_aim_local(Vector3(lerpf(42.0, 36.0, t), lerpf(14.0, 26.0, t), lerpf(82.0, 76.0, t)), Vector3(0.0, lerpf(26.0, 44.0, t), 4.0), lerpf(56.0, 62.0, t))
		else:
			_current_shot_slate = "SHOT C7 · uvfa_026 VISOR" if p >= 0.89 else ("SHOT C7 · uvfa_025 RUBY" if p >= 0.83 else "SHOT C7 · uvfa_024 HEAD")
			if cam_mode == CamMode.TOEI_DIRECTOR:
				# Tight IMAX telephoto close-up directly into 180°-rotated Dog-Head, Silver Faceplate & Blazing Ruby Eye-Glint w/ 35mm Telephoto DOF!
				var t := smoothstep(0.0, 1.0, (p - 0.700) / 0.300)
				_aim_local(Vector3(lerpf(20.0, 14.0, t), lerpf(77.5, 78.8, t), lerpf(44.0, 39.5, t)), Vector3(0.0, 79.5, 5.0), lerpf(41.0, 37.5, t), true)

	else:
		# Reverse De-Transformation (`Robo -> Crawler` or `Crawler -> HQ`)
		_set_wheel_strobes_visible(false)
		_set_eye_glint_intensity(0.0)
		_auto_orbit_ty = 32.0
		_current_shot_slate = "SHOT R1 · BASE RECALL"
		if _cue_once("rev_siren", p, 0.05, is_scrub):
			if sfx: sfx.play_transform_sfx("tf_pa_chime", -2.5, 0.88, true)
			cinema_beat_title.emit("D.B.D.S.  ·  BASE RECALL", "THU HỒI BIẾN HÌNH NGƯỢC CHUẨN CƠ KHÍ!", Color(0.32, 0.90, 1.0))
		if _cue_once("rev_mid", p, 0.45, is_scrub):
			if sfx:
				sfx.play_transform_sfx("tf_reverse_powerdown", -0.6)
				sfx.play_transform_sfx("tf_hq_steam_vent", -1.4, 0.86)
			_spawn_steam_seam(24.0, true)
			_shake = 0.45
		if _cue_once("rev_end", p, 0.85, is_scrub):
			if sfx:
				sfx.play_transform_sfx("mecha_step", -1.0, 0.90)
				sfx.play_transform_sfx("transform_lock_clank", -1.0)
			_spawn_dust_burst(Vector3(0.0, 2.0, 0.0), 10, 20.0, 9.0)
			_spawn_seismic_ring(Vector3(0.0, 0.45, 0.0), 3.0)
		if cam_mode == CamMode.TOEI_DIRECTOR:
			var ang := lerpf(deg_to_rad(32.0), deg_to_rad(-36.0), smoothstep(0.0, 1.0, p))
			var rad := 112.0
			_aim_local(Vector3(sin(ang) * rad, lerpf(42.0, 28.0, p), -cos(ang) * rad), Vector3(0.0, 32.0, 0.0), 42.0)


func _step_hero_tiltup_camera(p: float) -> void:
	## Authentic 2-Cut C8 Hero Reveal (`uvfa_027..030` — full towering 88.5m Hero Suit + raised +1.35m Head + Odaiba Sky headroom inside 2.35:1!):
	##  Cut 1 (0.00..0.35, `uvfa_027`): Wide low-angle Hero Suit emerging from towering concrete-limestone city dust curtain!
	##  Cut 2 (0.35..1.00, `uvfa_028..030`): Continuous tilt-up from glowing Red Siren Toe-Caps -> Emerald Knees -> 24K Gold Chest -> Full Raised Dog-Helmet + Sky!
	if p < 0.35:
		_current_shot_slate = "SHOT C8A · uvfa_027 REVEAL"
		var t := smoothstep(0.0, 1.0, p / 0.35)
		_aim_local(Vector3(lerpf(-36.0, -30.0, t), lerpf(16.0, 24.0, t), lerpf(-156.0, -148.0, t)), Vector3(0.0, lerpf(46.0, 50.0, t), 0.0), 51.0)
	else:
		_current_shot_slate = "SHOT C8B · uvfa_030 TILT-UP"
		var t := smoothstep(0.0, 1.0, (p - 0.35) / 0.65)
		var cam_pos := Vector3(lerpf(-26.0, -30.0, t), lerpf(12.0, 50.0, t), lerpf(-96.0, -158.0, t))
		var tgt := Vector3(0.0, lerpf(18.0, 52.0, t), 0.0)
		_aim_local(cam_pos, tgt, lerpf(46.0, 52.0, t))


func _aim_local(local_pos: Vector3, local_target: Vector3, fov_deg: float, telephoto_dof: bool = false) -> void:
	if _cam_dir == null:
		return
	var j := _quake_pos
	if _shake > 0.02:
		j += Vector3(sin(_time * 28.0), cos(_time * 34.0), sin(_time * 24.0)) * _shake * 0.72
	_cam_dir.fov = fov_deg
	_cam_dir.position = local_pos + j
	if _cam_dof_attr != null:
		_cam_dof_attr.dof_blur_far_enabled = telephoto_dof
		if telephoto_dof:
			var f_dist := local_pos.distance_to(local_target)
			_cam_dof_attr.dof_blur_far_distance = f_dist + 22.0
			_cam_dof_attr.dof_blur_far_transition = 38.0
			_cam_dof_attr.dof_blur_amount = 0.075
	if is_inside_tree():
		_cam_dir.look_at(to_global(local_target), Vector3.UP)
	else:
		_cam_dir.transform = Transform3D(Basis.looking_at((local_target - (local_pos + j)).normalized(), Vector3.UP), local_pos + j)
	if absf(_quake_roll) > 0.02:
		_cam_dir.rotate_object_local(Vector3.FORWARD, deg_to_rad(_quake_roll * 0.55))


func _spawn_steam_seam(y_height: float, high_pressure: bool = true) -> void:
	var spd_mul := 1.45 if high_pressure else 1.0
	for sx in [-1.0, 1.0]:
		for i in 6:
			var z_off := -16.0 + float(i) * 6.4
			var vel := Vector3(sx * randf_range(26.0, 40.0) * spd_mul, randf_range(2.5, 9.5), randf_range(-4.5, 4.5))
			_add_puff(Vector3(sx * 16.5, y_height, z_off), vel, randf_range(1.1, 1.9), randf_range(3.8, 5.6), 0.85, true)


func _spawn_dust_burst(center: Vector3, count: int, spread_r: float, up_spd: float) -> void:
	for i in count:
		var ang := float(i) * TAU / float(maxi(1, count)) + randf_range(-0.22, 0.22)
		var r := randf_range(spread_r * 0.22, spread_r)
		var pos := center + Vector3(cos(ang) * r, randf_range(0.4, 3.2), sin(ang) * r)
		var vel := Vector3(cos(ang) * randf_range(10.0, 22.0), randf_range(up_spd * 0.45, up_spd * 1.25), sin(ang) * randf_range(10.0, 22.0))
		_add_puff(pos, vel, randf_range(1.6, 2.8), randf_range(4.8, 7.6), randf_range(0.95, 1.45), false)


func _acquire_pool_mi(pool: Array[MeshInstance3D]) -> MeshInstance3D:
	for mi in pool:
		if is_instance_valid(mi) and not mi.visible:
			mi.visible = true
			return mi
	return null


func _spawn_debris_burst(center: Vector3, count: int = 12, spread_r: float = 18.0) -> void:
	if _mesh_debris == null or _mat_debris == null:
		return
	for i in count:
		var mi := _acquire_pool_mi(_pool_debris)
		if mi == null:
			break
		var ang := randf_range(0.0, TAU)
		var r := randf_range(spread_r * 0.2, spread_r)
		mi.position = center + Vector3(cos(ang) * r, randf_range(1.2, 4.5), sin(ang) * r)
		var sc := randf_range(0.80, 1.65)
		mi.scale = Vector3(sc, sc * randf_range(0.55, 1.05), sc * randf_range(0.70, 1.35))
		mi.rotation = Vector3.ZERO
		_active_puffs.append({
			"node": mi,
			"vel": Vector3(cos(ang) * randf_range(14.0, 30.0), randf_range(22.0, 38.0), sin(ang) * randf_range(14.0, 30.0)),
			"rot_v": Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
			"t": 0.0, "dur": randf_range(1.15, 1.65), "s0": sc, "s1": sc * 0.12, "is_spark": false, "is_debris": true, "bounced": false
		})


func _spawn_clamp_sparks(center: Vector3) -> void:
	for i in 8:
		var mi := _acquire_pool_mi(_pool_sparks)
		if mi == null:
			break
		mi.position = center
		mi.scale = Vector3.ONE * 0.9
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.35, 1.0), randf_range(-1.0, 1.0)).normalized()
		if dir.length_squared() > 0.01:
			mi.basis = Basis.looking_at(dir, Vector3.UP)
		_active_puffs.append({"node": mi, "vel": dir * randf_range(20.0, 34.0), "t": 0.0, "dur": 0.34, "s0": 0.9, "s1": 0.12, "is_spark": true})


func _add_puff(pos: Vector3, vel: Vector3, s0: float, s1: float, dur: float, is_steam: bool) -> void:
	var mi := _acquire_pool_mi(_pool_puffs)
	if mi == null:
		return
	mi.material_override = _steam_fade_mats[0] if is_steam else _dust_fade_mats[0]
	mi.position = pos
	mi.scale = Vector3.ONE * s0
	_active_puffs.append({"node": mi, "vel": vel, "t": 0.0, "dur": dur, "s0": s0, "s1": s1, "is_spark": false, "is_steam": is_steam})


func _step_puffs(dt: float) -> void:
	var i := _active_puffs.size() - 1
	while i >= 0:
		var p: Dictionary = _active_puffs[i]
		p["t"] = float(p["t"]) + dt
		var mi := p["node"] as MeshInstance3D
		var frac := float(p["t"]) / maxf(0.05, float(p["dur"]))
		if frac >= 1.0 or not is_instance_valid(mi):
			if is_instance_valid(mi): mi.visible = false
			_active_puffs.remove_at(i)
		elif bool(p.get("is_debris", false)):
			var dv := (p["vel"] as Vector3) + Vector3(0.0, -34.0 * dt, 0.0)
			mi.position += dv * dt
			if mi.position.y < 0.35 and dv.y < 0.0:
				mi.position.y = 0.35
				if not bool(p.get("bounced", false)):
					p["bounced"] = true
					dv.y = -dv.y * 0.38; dv.x *= 0.62; dv.z *= 0.62
				else:
					dv *= 0.25; dv.y = 0.0
			p["vel"] = dv
			mi.rotation += (p["rot_v"] as Vector3) * dt
			if frac > 0.72:
				mi.scale = Vector3.ONE * lerpf(float(p["s0"]), float(p["s1"]), (frac - 0.72) / 0.28)
		else:
			mi.position += (p["vel"] as Vector3) * dt * (1.0 - frac * 0.55)
			mi.scale = Vector3.ONE * lerpf(float(p["s0"]), float(p["s1"]), frac)
			if not bool(p["is_spark"]):
				var step_i := clampi(int(frac * 11.0), 0, 11)
				mi.material_override = _steam_fade_mats[step_i] if bool(p.get("is_steam", false)) else _dust_fade_mats[step_i]
		i -= 1


func _spawn_seismic_ring(pos: Vector3, max_sc: float = 3.8) -> void:
	var mi := _acquire_pool_mi(_pool_rings)
	if mi == null:
		return
	mi.position = pos
	mi.scale = Vector3(0.45, 0.24, 0.45)
	_active_rings.append({"node": mi, "t": 0.0, "dur": 0.68, "max_sc": max_sc})


func _step_rings(dt: float) -> void:
	var i := _active_rings.size() - 1
	while i >= 0:
		var r: Dictionary = _active_rings[i]
		r["t"] = float(r["t"]) + dt
		var mi := r["node"] as MeshInstance3D
		var frac := float(r["t"]) / maxf(0.05, float(r["dur"]))
		if frac >= 1.0 or not is_instance_valid(mi):
			if is_instance_valid(mi): mi.visible = false
			_active_rings.remove_at(i)
		else:
			var sc := lerpf(0.45, float(r["max_sc"]), smoothstep(0.0, 1.0, frac))
			mi.scale = Vector3(sc, lerpf(0.32, 0.08, frac), sc)
		i -= 1


func clear_vfx() -> void:
	_qa_freeze_vfx = false
	_qa_freeze_beat0 = false
	_set_wheel_strobes_visible(false)
	_set_eye_glint_intensity(0.0)
	for pm in _pool_puffs:
		if is_instance_valid(pm): pm.visible = false
	for dm in _pool_debris:
		if is_instance_valid(dm): dm.visible = false
	for sm in _pool_sparks:
		if is_instance_valid(sm): sm.visible = false
	for rm in _pool_rings:
		if is_instance_valid(rm): rm.visible = false
	_active_puffs.clear()
	_active_rings.clear()
	_emerald_energy = 0.0
	_ruby_visor_energy = 0.0
	if _emerald_light != null:
		_emerald_light.light_energy = 0.0
		_emerald_light.visible = false
	if _ruby_visor_light != null:
		_ruby_visor_light.light_energy = 0.0
		_ruby_visor_light.visible = false


func cancel_sequence() -> void:
	## Synchronously aborts an active transform sequence without firing sequence_finished (used by instant set_form resets).
	var was_act := active
	active = false
	paused = false
	visible = false
	clear_vfx()
	_stage_kind = ""
	_ruby_flash = 0.0
	ruby_flash_changed.emit(0.0)
	_shake = 0.0
	_quake_pos = Vector3.ZERO; _quake_vel = Vector3.ZERO
	_quake_roll = 0.0; _quake_roll_vel = 0.0
	if _cam_dof_attr != null:
		_cam_dof_attr.dof_blur_far_enabled = false
	if was_act and sfx:
		sfx.stop_transform_audio(false)
	_rig_rebound_y = 0.0
	if _rig_node != null:
		_rig_node.position.y = 0.0
	if _anim != null:
		_anim.stop()
		_anim.active = false
	if bridge != null:
		bridge.rotation_degrees.x = 0.0
		bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.NORMAL)
		if target_form == 2 and not bridge.team_stations_deployed:
			bridge.set_team_stations_deployed(true, true)
	for sl in _siren_lights:
		sl.light_energy = 0.0
		sl.visible = false


func _finish_all(keep_fanfare: bool = true) -> void:
	active = false
	paused = false
	visible = false
	clear_vfx()
	_stage_kind = ""
	_ruby_flash = 0.0
	ruby_flash_changed.emit(0.0)
	_shake = 0.0
	_quake_pos = Vector3.ZERO; _quake_vel = Vector3.ZERO
	_quake_roll = 0.0; _quake_roll_vel = 0.0
	if _cam_dof_attr != null:
		_cam_dof_attr.dof_blur_far_enabled = false
	if sfx:
		sfx.stop_transform_audio(keep_fanfare)
	_rig_rebound_y = 0.0
	if _rig_node != null:
		_rig_node.position.y = 0.0
	if _anim != null:
		_anim.stop()
		_anim.active = false
	if bridge != null:
		bridge.rotation_degrees.x = 0.0
		bridge.set_bridge_light_mode(UniversalWalkableBridge.BridgeLightMode.NORMAL)
		if target_form == 2 and not bridge.team_stations_deployed:
			bridge.set_team_stations_deployed(true, true)
	for sl in _siren_lights:
		sl.light_energy = 0.0
		sl.visible = false
	sequence_finished.emit(target_form)


func set_qa_beat(beat_id: String) -> void:
	## Deterministic CLI QA freeze helper for V4/V5/V6 Vulkan Film Transformation Verification Sheets!
	_ensure_rig_loaded()
	clear_vfx()
	active = false
	visible = true
	_rig_node.visible = true
	if _anim != null:
		_anim.active = true
	for sl in _siren_lights:
		sl.light_energy = 10.0
		sl.visible = true
	match beat_id:
		"tf_beat0_cockpit":
			visible = false
			_qa_freeze_beat0 = true
			if bridge != null:
				bridge.visible = true
				bridge.set_bridge_state(true, false, 0)
				bridge.set_pilot_head_hidden(false)
				bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.ALERT)
				bridge.trigger_launch_activation("CHOUKYODAI KIDOU!! DEKABASE ROBO!!", "SUPER MAGNETIC LOCK · LICENSE/IN · RED STICK ENGAGED!", 9.0)
				bridge.qa_freeze_pilot_launch(34.0 / 30.0)
				bridge._launch_stick_angle = -28.0
				if bridge._launch_stick_piv != null:
					bridge._launch_stick_piv.rotation_degrees.x = -28.0
				bridge.aim_action_cutin_local(Vector3(1.12, 1.54, 0.42), Vector3(-0.04, 1.12, -1.08), 54.0, 0.0)
				bridge.cam_action_cutin.current = true
		"tf_hq_descent":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_HQ_To_Crawler", 88.0 / 30.0)
			_spawn_steam_seam(23.0, true)
			_spawn_steam_seam(15.0, false)
			_step_puffs(0.20)
			_qa_freeze_vfx = true
			_aim_local(Vector3(-76.0, 9.5, -86.0), Vector3(0.0, 21.0, -10.0), 42.0)
			_cam_dir.current = true
		"tf_crawler_turrets":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_HQ_To_Crawler", 174.0 / 30.0)
			_spawn_dust_burst(Vector3(-22.0, 2.0, -46.5), 12, 18.0, 9.0)
			_spawn_dust_burst(Vector3( 22.0, 2.0, -46.5), 12, 18.0, 9.0)
			_step_puffs(0.22)
			_qa_freeze_vfx = true
			_aim_local(Vector3(-88.0, 30.0, -76.0), Vector3(0.0, 20.0, 0.0), 42.0)
			_cam_dir.current = true
		"tf_forearm_swing":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_Crawler_To_Robo", 30.0 / 30.0)
			_spawn_clamp_sparks(Vector3(-24.0, 24.0, 0.0))
			_step_puffs(0.14)
			_qa_freeze_vfx = true
			_aim_local(Vector3(-108.0, 30.0, -12.0), Vector3(-12.0, 22.0, 2.0), 44.0)
			_cam_dir.current = true
		"tf_robo_standup_visor":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_Crawler_To_Robo", 196.0 / 30.0)
			_spawn_dust_burst(Vector3(0.0, 2.5, 14.0), 14, 24.0, 11.0)
			_step_puffs(0.22)
			_qa_freeze_vfx = true
			_aim_local(Vector3(36.0, 38.0, 74.0), Vector3(0.0, 41.5, 2.0), 66.0)
			_cam_dir.current = true
		"tf_cinema_wing_slam":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_HQ_To_Crawler", 144.0 / 30.0)
			_spawn_dust_burst(Vector3(-22.0, 2.0, -46.5), 14, 20.0, 10.5)
			_spawn_dust_burst(Vector3( 22.0, 2.0, -46.5), 14, 20.0, 10.5)
			_spawn_debris_burst(Vector3(-18.0, 1.0, -46.5), 10, 18.0)
			_spawn_debris_burst(Vector3( 18.0, 1.0, -46.5), 10, 18.0)
			_spawn_seismic_ring(Vector3(0.0, 0.35, -46.5), 3.0)
			_step_puffs(0.22)
			_step_rings(0.28)
			_qa_freeze_vfx = true
			_aim_local(Vector3(-78.0, 15.0, -96.0), Vector3(0.0, 17.5, -18.0), 44.0)
			_cam_dir.current = true
		"tf_cinema_mid_blackout":
			visible = false
			_qa_freeze_beat0 = true
			if bridge != null:
				bridge.visible = true
				bridge.set_bridge_state(true, false, 2)
				bridge.set_pilot_head_hidden(false)
				bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.BLACKOUT)
				bridge.trigger_launch_activation("POWER REROUTING · CHEST LOCK", "TÁI PHÂN BỔ NĂNG LƯỢNG · 90° STAND-UP", 9.0)
				bridge.qa_freeze_pilot_launch(34.0 / 30.0)
				bridge.aim_action_cutin_local(Vector3(1.18, 1.50, 0.50), Vector3(-0.08, 1.16, -0.96), 54.0, 0.0)
				bridge.cam_action_cutin.current = true
		"tf_cinema_head_imax":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_Crawler_To_Robo", 196.0 / 30.0)
			if _ruby_visor_light != null:
				_ruby_visor_light.position = Vector3(0.0, 79.2, 13.5)
				_ruby_visor_light.light_energy = 24.0
				_ruby_visor_light.visible = true
			_qa_freeze_vfx = true
			_aim_local(Vector3(17.5, 78.5, 42.0), Vector3(0.0, 79.5, 5.0), 40.0, true)
			_cam_dir.current = true
		# === PASS 6 NEW FRAME-BY-FRAME TOEI MASTER DIRECTOR QA BEATS ===
		"tf_p6_siren_wheel":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_HQ_To_Crawler", 12.0 / 30.0)
			_set_wheel_strobes_visible(true)
			_qa_freeze_vfx = true
			_aim_local(Vector3(-42.0, 11.4, 5.5), Vector3(-21.2, 12.6, 13.7), 34.0)
			_cam_dir.current = true
		"tf_p6_wormseye_boom":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_HQ_To_Crawler", 88.0 / 30.0)
			# Soft volumetric dust kept strictly at ground flanks (Y=1..3.5m) so diagonal titanium boom & twin black under-belly tracks are 100% unobstructed!
			_spawn_dust_burst(Vector3(-24.0, 1.2, -16.0), 6, 10.0, 3.2)
			_spawn_dust_burst(Vector3( 24.0, 1.2, -16.0), 6, 10.0, 3.2)
			_spawn_steam_seam(25.5, true)
			_step_puffs(0.32)
			_qa_freeze_vfx = true
			_aim_local(Vector3(-34.0, 4.8, -64.0), Vector3(0.0, 18.0, -19.0), 56.0)
			_cam_dir.current = true
		"tf_p6_bridge_surge":
			visible = false
			_qa_freeze_beat0 = true
			if bridge != null:
				bridge.visible = true
				bridge.set_bridge_state(true, false, 2)
				bridge.set_pilot_head_hidden(false)
				bridge.set_bridge_light_mode_instant(UniversalWalkableBridge.BridgeLightMode.SURGE)
				bridge.trigger_launch_activation("D.B.D.S.  ·  FULL POWER SURGE!!", "NĂNG LƯỢNG 100% — KHỞI ĐỘNG KÍNH MẮT ĐỎ RUBY!", 9.0)
				bridge.qa_freeze_pilot_launch(34.0 / 30.0)
				bridge.aim_action_cutin_local(Vector3(0.0, 1.58, -1.36), Vector3(0.0, 1.32, 0.35), 60.0, 0.0)
				bridge.cam_action_cutin.current = true
		"tf_p6_eye_glint":
			if bridge != null: bridge.visible = false
			_seek_clip("AN_Film_Crawler_To_Robo", 198.0 / 30.0)
			if _ruby_visor_light != null:
				_ruby_visor_light.position = Vector3(0.0, 79.2, 13.5)
				_ruby_visor_light.light_energy = 28.0
				_ruby_visor_light.visible = true
			_set_eye_glint_intensity(0.95)
			_qa_freeze_vfx = true
			_aim_local(Vector3(15.5, 78.5, 41.0), Vector3(0.0, 79.5, 5.0), 38.5, true)
			_cam_dir.current = true


func _seek_clip(clip_nm: String, sec: float) -> void:
	if _anim == null:
		return
	var an := GlbLoaderUtil.resolve_anim_name(_anim, clip_nm)
	if an != &"":
		_anim.play(an, 0.0)
		_anim.seek(sec, true)
		_anim.pause()
