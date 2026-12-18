class_name UniversalWalkableBridge
extends Node3D
## Unified 1:1 Toei Warship Bridge (Single Shared GLB -> -50% Cockpit VRAM!) supporting BOTH:
##   1) Seated 1P Piloting (Helm POV + Ep44 Command View with Live Seated DekaMaster Pilot)
##   2) Free On-Foot Bridge Walking in ALL 3 FORMS (HQ 48.0m · Crawler 39.5m · Robo 75.5m)
##      with 5 real interactive [E] stations (Captain Chair, Red Overdrive #1, Blue Auto-Turret #2,
##      Green Armor Repair #3, and Silver Rolling Door -> F5 HQ Corridor OR S.P.D. Ground Air-Drop!).

const GLB_COCKPIT := "res://assets/models/dekabase_cockpit.glb"
const GLB_DEKAMASTER := "res://assets/models/dekamaster.glb"
const GLB_DEKARED := "res://assets/models/dekared.glb"
const SH_SPARK := preload("res://shaders/tokusatsu_spark.gdshader")
const SH_DUST_CLOUD := preload("res://shaders/tokusatsu_dust_cloud.gdshader")

var pilot_role := "dekamaster"

var seated_mode := false
var walk_mode := false
var current_form := 0 # 0=HQ, 1=CRAWLER, 2=ROBO
var manual_shutter_open := false
var cockpit_door_open := 0.0
var alert_active := false
var sfx: SpdSfxEngine = null
var _was_shutter_open := false

# Station cooldowns (seconds)
var cd_overdrive := 0.0
var cd_repair := 0.0

var cockpit_inst: Node3D
var rolling_door: Node3D
var pilot_dm_inst: Node3D
var pilot_anim: AnimationPlayer
var pilot_skel: Skeleton3D
var pilot_head_idx := -1
var pilot_clip_idle: StringName = &""
var pilot_clip_oper: StringName = &""
var pilot_clip_steer: StringName = &""
var pilot_clip_launch: StringName = &""
var pilot_clip_fire: StringName = &""
var pilot_clip_brace: StringName = &""
var pilot_cur_clip := ""
var _pilot_override_t := 0.0

var cam_1p_helm: Camera3D
var cam_1p_cmd: Camera3D
var cam_action_cutin: Camera3D
var _cutin_dof_attr: CameraAttributesPractical

# Film-Accurate Cockpit Activation Props (`tn_02`, `crwl_10s`, `ep49_110s`, `rkyv_189s`, `uvfa_022..023`)
enum BridgeLightMode { NORMAL, ALERT, BLACKOUT, SURGE }
var light_mode: int = BridgeLightMode.NORMAL
var _l_main: OmniLight3D
var _l_rim: OmniLight3D
var _l_surge: OmniLight3D
var _launch_stick_piv: Node3D
var _launch_stick_angle := 0.0
var _launch_stick_target := 0.0
var _license_led_mat: StandardMaterial3D
var _swp_btn_mats: Array[StandardMaterial3D] = []
var _swp_green_led_mat: StandardMaterial3D
var _dbds_panel: Node3D
var _dbds_hex: MeshInstance3D
var _dbds_lbl_main: Label3D
var _dbds_lbl_sub: Label3D
var _activation_flash_t := 0.0

var _lights_root: Node3D
var _alert_lights: Array[OmniLight3D] = []
var _cockpit_emit_mats: Array[Dictionary] = []
var _blackout_tint: MeshInstance3D
var _last_emit_scale := -1.0
var _walk_colliders: Array[StaticBody3D] = []
var _airlock_barrier: StaticBody3D
var _airlock_col_shape: CollisionShape3D
var _time := 0.0
var _last_step_frame := -1

# 6-DOF Damped Spring-Damper Cockpit Seismic Suspension + Tokusatsu Console Sparks!
var _quake_pos := Vector3.ZERO
var _quake_vel := Vector3.ZERO
var _quake_rot_deg := Vector3.ZERO
var _quake_rot_vel := Vector3.ZERO
var _power_flicker_t := 0.0
var _spark_light: OmniLight3D
var _cockpit_sparks: Array[Dictionary] = []
var _mesh_cspark: BoxMesh
var _mat_cspark: ShaderMaterial
var _mesh_cflash: SphereMesh
var _mat_cflash: ShaderMaterial
var _mat_csmoke: ShaderMaterial
var _qa_freeze_sparks := false


static func b2l(bx: float, by: float, bz: float) -> Vector3:
	return Vector3(-bx, bz, by)


func _ready() -> void:
	name = "UniversalWalkableBridge"
	_build_cockpit_shell()
	_build_chair_sword_dock()
	_build_seated_pilot()
	_build_film_activation_props()
	_build_lights()
	_build_cameras()
	_build_walk_colliders()
	_build_bridge_occluders()
	GlbLoaderUtil.disable_gi_recursive(self)
	set_bridge_state(false, false, 0)


func _build_cockpit_shell() -> void:
	cockpit_inst = GlbLoaderUtil.load_glb_scene(GLB_COCKPIT, true)
	if cockpit_inst != null:
		cockpit_inst.name = "Cockpit_Pass4_Unified"
		add_child(cockpit_inst)
		rolling_door = cockpit_inst.find_child("SM_Cockpit_RollingDoor", true, false) as Node3D
		_hide_cockpit_glass(cockpit_inst)
		GlbLoaderUtil.merge_static_meshes_by_material(cockpit_inst, PackedStringArray(["SM_Cockpit_RollingDoor"]))
		# Enclosed F5 cockpit uses shadowless interior lights (0 sun shadows inside!) -> disable 23 wasted sun shadow surfaces (-46 shadow draws)!
		for cm in GlbLoaderUtil.find_all_meshes(cockpit_inst):
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_collect_cockpit_emissives(cockpit_inst)
		GlbLoaderUtil.apply_visibility_range(cockpit_inst, 0.0, 42.0)

	# Translucent deep-blue emergency curtain across viewport during uvfa_022 BLACKOUT so outdoor noon sky doesn't wash out the blackout!
	_blackout_tint = MeshInstance3D.new()
	var bt_q := QuadMesh.new(); bt_q.size = Vector2(7.0, 3.0)
	_blackout_tint.mesh = bt_q
	_blackout_tint.position = b2l(0.0, -3.05, 1.62)
	var m_bt := StandardMaterial3D.new()
	m_bt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_bt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_bt.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_bt.albedo_color = Color(0.012, 0.038, 0.12, 0.86)
	_blackout_tint.material_override = m_bt
	_blackout_tint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blackout_tint.visible = false
	add_child(_blackout_tint)


func _collect_cockpit_emissives(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var sm := mi.get_active_material(si)
				if sm is StandardMaterial3D:
					var st := sm as StandardMaterial3D
					if st.emission_enabled and st.emission_energy_multiplier > 0.05:
						_cockpit_emit_mats.append({"mat": st, "base": st.emission_energy_multiplier})
				elif sm is ShaderMaterial:
					var shm := sm as ShaderMaterial
					var em_v = shm.get_shader_parameter("emit_mult")
					if em_v != null and float(em_v) > 0.05:
						_cockpit_emit_mats.append({"smat": shm, "base": float(em_v)})
	for c in node.get_children():
		_collect_cockpit_emissives(c)


func _hide_pilot_sword(node: Node) -> void:
	if node is MeshInstance3D and (node.name.find("DSword") >= 0 or node.name.find("Sword") >= 0):
		(node as MeshInstance3D).visible = false
	for c in node.get_children():
		_hide_pilot_sword(c)


func _hide_cockpit_glass(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name.find("ViewportGlass") >= 0 or mi.name.find("Glass") >= 0 or mi.name.find("HUD_Reticle") >= 0:
			mi.visible = false
	for c in node.get_children():
		_hide_cockpit_glass(c)


func _build_chair_sword_dock() -> void:
	## Cantilevered Swivel-Chair-Mounted Left-Side Sword Dock (merged into 1 single draw call!)
	var m_dock := StandardMaterial3D.new()
	m_dock.albedo_color = Color(0.22, 0.25, 0.30)
	m_dock.metallic = 0.88
	m_dock.roughness = 0.26
	var parts: Array = []
	for item in [
		[Vector3(0.36, 0.034, 0.044), b2l(+0.41, -0.02, 0.45), -10.0],
		[Vector3(0.36, 0.032, 0.040), b2l(+0.41, +0.02, 0.61), -12.0],
		[Vector3(0.034, 0.34, 0.034), b2l(+0.56, -0.01, 0.42), 0.0],
		[Vector3(0.085, 0.032, 0.085), b2l(+0.55, -0.11, 0.19), 0.0],
	]:
		var bm := BoxMesh.new(); bm.size = item[0]
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(item[2]))), item[1] as Vector3)
		parts.append({"mesh": bm, "xf": xf, "mat": m_dock})
	var dock := MeshInstance3D.new()
	dock.name = "SM_Chair_SwordDock_Unified"
	dock.mesh = GlbLoaderUtil.merge_primitives_by_material(parts)
	dock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dock.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(dock)


func set_pilot_role(role: String) -> void:
	var target_role := "dekared" if role == "dekared" else "dekamaster"
	if target_role == pilot_role and pilot_dm_inst != null:
		return
	pilot_role = target_role
	var was_vis := pilot_dm_inst.visible if (pilot_dm_inst != null and is_instance_valid(pilot_dm_inst)) else false
	if pilot_dm_inst != null and is_instance_valid(pilot_dm_inst):
		pilot_dm_inst.queue_free()
		pilot_dm_inst = null
	pilot_anim = null
	pilot_skel = null
	pilot_head_idx = -1
	pilot_cur_clip = ""
	_pilot_override_t = 0.0
	_build_seated_pilot()
	if pilot_dm_inst != null:
		pilot_dm_inst.visible = was_vis
	if pilot_anim != null:
		pilot_anim.active = was_vis


func _build_seated_pilot() -> void:
	var is_red := (pilot_role == "dekared")
	pilot_dm_inst = GlbLoaderUtil.load_glb_scene(GLB_DEKARED if is_red else GLB_DEKAMASTER, true)
	if pilot_dm_inst != null:
		pilot_dm_inst.name = "Seated_DekaRed_Pilot" if is_red else "Seated_DekaMaster_Pilot"
		pilot_dm_inst.position = Vector3(0.0, 0.02, -0.22)
		add_child(pilot_dm_inst)
		if not is_red:
			_hide_pilot_sword(pilot_dm_inst)
		GlbLoaderUtil.apply_visibility_range(pilot_dm_inst, 0.0, 42.0)
		pilot_anim = GlbLoaderUtil.find_animation_player(pilot_dm_inst)
		pilot_skel = GlbLoaderUtil.find_skeleton(pilot_dm_inst)
		if pilot_skel != null:
			pilot_head_idx = pilot_skel.find_bone("head")
		var pfx := "AN_DekaRed_" if is_red else "AN_DekaMaster_"
		pilot_clip_idle = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Idle")
		pilot_clip_oper = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Operate")
		pilot_clip_steer = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Steer_Drive")
		pilot_clip_launch = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Transform_Launch")
		pilot_clip_fire = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Fire_Volcanic")
		pilot_clip_brace = GlbLoaderUtil.resolve_anim_name(pilot_anim, pfx + "Pilot_Brace_Impact")
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_idle, true)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_oper, true)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_steer, true)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_launch, false)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_fire, true)
		GlbLoaderUtil.set_anim_loop(pilot_anim, pilot_clip_brace, false)
		if pilot_clip_idle != &"":
			pilot_anim.play(pilot_clip_idle)
			pilot_cur_clip = str(pilot_clip_idle)
		pilot_anim.active = false


func _build_film_activation_props() -> void:
	## Adds canonical Toei TV transformation controls right onto Commander's SWP34 Helm Desk:
	##  1) Central Red-Ball Activation Lever w/ yellow-black hazard collar (`tn_02.jpg`)
	##  2) Illuminated SWP34 Push-Buttons & `...LICENSE/IN` Red LED Beacon (`ep49_110s`, `rkyv_189s`)
	##  3) Floating `D.B.D.S.` (DekaBase Defense System) Hexagonal Tactical Display (`crwl_10s.jpg`)
	var desk_center := b2l(0.0, -1.16, 1.03)
	var props := Node3D.new()
	props.name = "Film_Activation_Props"
	props.position = desk_center
	add_child(props)

	# 1. Central Red-Ball Launch Joystick (`tn_02.jpg`) — thrusts forward `-28°` on launch!
	var m_bez := StandardMaterial3D.new(); m_bez.albedo_color = Color(0.95, 0.78, 0.10); m_bez.metallic = 0.25; m_bez.roughness = 0.35
	var m_chr := StandardMaterial3D.new(); m_chr.albedo_color = Color(0.84, 0.88, 0.92); m_chr.metallic = 0.92; m_chr.roughness = 0.14
	var m_blk := StandardMaterial3D.new(); m_blk.albedo_color = Color(0.06, 0.07, 0.09); m_blk.roughness = 0.55
	var m_red_ball := StandardMaterial3D.new()
	m_red_ball.albedo_color = Color(0.95, 0.08, 0.06); m_red_ball.metallic = 0.15; m_red_ball.roughness = 0.10
	m_red_ball.emission_enabled = true; m_red_ball.emission = Color(1.0, 0.10, 0.06); m_red_ball.emission_energy_multiplier = 1.4

	var haz := MeshInstance3D.new(); var hm := CylinderMesh.new(); hm.top_radius = 0.085; hm.bottom_radius = 0.095; hm.height = 0.022
	haz.mesh = hm; haz.position = Vector3(0.0, 0.012, -0.02); haz.material_override = m_bez; haz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.add_child(haz)

	var col_ring := MeshInstance3D.new(); var crm := CylinderMesh.new(); crm.top_radius = 0.062; crm.bottom_radius = 0.068; crm.height = 0.028
	col_ring.mesh = crm; col_ring.position = Vector3(0.0, 0.026, -0.02); col_ring.material_override = m_chr; col_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.add_child(col_ring)

	_launch_stick_piv = Node3D.new(); _launch_stick_piv.position = Vector3(0.0, 0.032, -0.02)
	props.add_child(_launch_stick_piv)
	var stalk := MeshInstance3D.new(); var stm := CylinderMesh.new(); stm.top_radius = 0.013; stm.bottom_radius = 0.026; stm.height = 0.16
	stalk.mesh = stm; stalk.position = Vector3(0.0, 0.08, 0.0); stalk.material_override = m_blk; stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_launch_stick_piv.add_child(stalk)
	var ball := MeshInstance3D.new(); var bsm := SphereMesh.new(); bsm.radius = 0.036; bsm.height = 0.072
	ball.mesh = bsm; ball.position = Vector3(0.0, 0.17, 0.0); ball.material_override = m_red_ball; ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_launch_stick_piv.add_child(ball)

	# 2. Flashing SWP34 3 White Push-Buttons + Green Jewel Pilot LED (`ep49_110s`) + `...LICENSE/IN` Red LED (`rkyv_189s`)
	for bi in 3:
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = Color(0.82, 0.94, 1.0)
		bm.emission_enabled = true; bm.emission = Color(0.55, 0.88, 1.0); bm.emission_energy_multiplier = 1.2
		_swp_btn_mats.append(bm)
		var bcap := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = Vector3(0.056, 0.018, 0.056)
		bcap.mesh = bx; bcap.position = Vector3(-0.26 - float(bi) * 0.16, 0.024, -0.01); bcap.material_override = bm
		bcap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		props.add_child(bcap)

	_swp_green_led_mat = StandardMaterial3D.new()
	_swp_green_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_swp_green_led_mat.albedo_color = Color(0.18, 1.0, 0.45)
	_swp_green_led_mat.emission_enabled = true; _swp_green_led_mat.emission = Color(0.12, 1.0, 0.38); _swp_green_led_mat.emission_energy_multiplier = 1.2
	var g_led := MeshInstance3D.new(); var gls := SphereMesh.new(); gls.radius = 0.022; gls.height = 0.044
	g_led.mesh = gls; g_led.position = Vector3(-0.68, 0.032, -0.08); g_led.material_override = _swp_green_led_mat
	g_led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.add_child(g_led)

	_license_led_mat = StandardMaterial3D.new()
	_license_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_license_led_mat.albedo_color = Color(1.0, 0.18, 0.14)
	_license_led_mat.emission_enabled = true; _license_led_mat.emission = Color(1.0, 0.10, 0.06); _license_led_mat.emission_energy_multiplier = 1.4
	var led_mi := MeshInstance3D.new(); var lbx := BoxMesh.new(); lbx.size = Vector3(0.065, 0.036, 0.115)
	led_mi.mesh = lbx; led_mi.position = Vector3(0.545, 0.062, 0.01); led_mi.material_override = _license_led_mat
	led_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.add_child(led_mi)

	# 3. `D.B.D.S.` (DekaBase Defense System) Cyan Holographic Projection Display (`crwl_10s.jpg`)
	_dbds_panel = Node3D.new()
	_dbds_panel.name = "DBDS_HoloScreen"
	_dbds_panel.position = Vector3(0.0, 0.72, -0.34)
	_dbds_panel.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	props.add_child(_dbds_panel)

	var bg_q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1.52, 0.44)
	bg_q.mesh = qm; bg_q.position = Vector3(0.0, 0.0, 0.0)
	var m_bg := StandardMaterial3D.new()
	m_bg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_bg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_bg.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_bg.albedo_color = Color(0.02, 0.10, 0.22, 0.78)
	bg_q.material_override = m_bg; bg_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dbds_panel.add_child(bg_q)

	var m_hex := StandardMaterial3D.new()
	m_hex.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_hex.albedo_color = Color(0.28, 0.92, 1.0)
	m_hex.emission_enabled = true; m_hex.emission = Color(0.22, 0.88, 1.0); m_hex.emission_energy_multiplier = 3.2
	_dbds_hex = MeshInstance3D.new()
	var htm := TorusMesh.new(); htm.inner_radius = 0.056; htm.outer_radius = 0.074; htm.rings = 6; htm.ring_segments = 6
	_dbds_hex.mesh = htm; _dbds_hex.position = Vector3(-0.56, 0.01, 0.035); _dbds_hex.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_dbds_hex.material_override = m_hex; _dbds_hex.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dbds_panel.add_child(_dbds_hex)

	_dbds_lbl_main = Label3D.new()
	_dbds_lbl_main.text = "D.B.D.S.  ·  S.P.D. EARTH BRANCH"
	_dbds_lbl_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dbds_lbl_main.position = Vector3(-0.41, 0.06, 0.015)
	_dbds_lbl_main.font = GlbLoaderUtil.get_font(true); _dbds_lbl_main.font_size = 31; _dbds_lbl_main.pixel_size = 0.0020
	_dbds_lbl_main.modulate = Color(0.45, 0.96, 1.0); _dbds_lbl_main.outline_size = 8; _dbds_lbl_main.outline_modulate = Color(0.01, 0.05, 0.12)
	_dbds_panel.add_child(_dbds_lbl_main)

	_dbds_lbl_sub = Label3D.new()
	_dbds_lbl_sub.text = "SUPER MAGNETIC SYSTEM · LICENSE/IN READY"
	_dbds_lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dbds_lbl_sub.position = Vector3(-0.41, -0.07, 0.015)
	_dbds_lbl_sub.font = GlbLoaderUtil.get_font(false); _dbds_lbl_sub.font_size = 23; _dbds_lbl_sub.pixel_size = 0.0019
	_dbds_lbl_sub.modulate = Color(1.0, 0.88, 0.32); _dbds_lbl_sub.outline_size = 6; _dbds_lbl_sub.outline_modulate = Color(0.02, 0.04, 0.08)
	_dbds_panel.add_child(_dbds_lbl_sub)

	_build_overhead_crt_bank()


func _build_overhead_crt_bank() -> void:
	## Pass 7 Toei Warship Bridge Realism (`uvfa_023.jpg` / `ep44_30s.jpg`):
	## 4 hanging ceiling CRT telemetry monitors with scanline glows + twin overhead fluorescent H-baffles (cleanly visible above Commander!)
	var crt_root := Node3D.new()
	crt_root.name = "Overhead_CRT_Bank"
	add_child(crt_root)

	var m_frame := StandardMaterial3D.new()
	m_frame.albedo_color = Color(0.11, 0.13, 0.17); m_frame.metallic = 0.68; m_frame.roughness = 0.36
	var m_baffle := StandardMaterial3D.new()
	m_baffle.albedo_color = Color(0.84, 0.96, 1.0); m_baffle.emission_enabled = true
	m_baffle.emission = Color(0.66, 0.94, 1.0); m_baffle.emission_energy_multiplier = 2.2
	_cockpit_emit_mats.append({"mat": m_baffle, "base": 2.2})

	var sh_crt := Shader.new()
	sh_crt.code = """
shader_type spatial;
render_mode unshaded;
uniform vec3 tint = vec3(0.22, 0.84, 1.0);
uniform float emit_mult = 1.45;
uniform float seed = 0.0;
void fragment() {
	vec2 uv = UV;
	float scan = 0.86 + 0.14 * sin(uv.y * 130.0);
	float border = step(0.05, uv.x) * step(uv.x, 0.95) * step(0.07, uv.y) * step(uv.y, 0.93);
	float grid = max(step(0.92, fract(uv.x * 8.0)), step(0.90, fract(uv.y * 5.0))) * 0.22;
	vec2 rc = (uv - vec2(0.32, 0.50)) * vec2(1.45, 1.0);
	float r_dist = length(rc);
	float radar_ring = (smoothstep(0.025, 0.0, abs(r_dist - 0.34)) + smoothstep(0.02, 0.0, abs(r_dist - 0.19))) * 0.85;
	float wave = exp(-abs(uv.y - (0.50 + 0.22 * sin(uv.x * 16.0 + TIME * 2.4 + seed))) * 24.0) * step(0.54, uv.x);
	float bars = step(uv.x, 0.62 + 0.30 * fract(sin(floor(uv.y * 7.0) * 12.9 + seed) * 437.5)) * step(0.56, uv.x) * step(0.22, fract(uv.y * 7.0)) * 0.42;
	vec3 bg = vec3(0.015, 0.045, 0.085);
	vec3 col = bg + tint * (grid + radar_ring + wave * 0.95 + bars) * scan * border;
	ALBEDO = col * emit_mult;
}
"""
	# Lowered cleanly into upper 25% of Shot C6 (`uvfa_023`) camera frame & tilted DOWN -18 deg toward lens!
	var mon_specs := [
		[Vector3(-1.38, 2.20, 0.54), Vector3(-18.0,  22.0, 0.0), Color(0.20, 0.94, 0.72), 1.1],
		[Vector3(-0.62, 2.26, 0.78), Vector3(-16.0,   9.0, 0.0), Color(0.24, 0.88, 1.00), 2.3],
		[Vector3( 0.62, 2.26, 0.78), Vector3(-16.0,  -9.0, 0.0), Color(1.00, 0.76, 0.18), 3.7],
		[Vector3( 1.38, 2.20, 0.54), Vector3(-18.0, -22.0, 0.0), Color(0.26, 0.86, 1.00), 5.1],
	]
	var case_m := BoxMesh.new(); case_m.size = Vector3(0.68, 0.44, 0.20)
	var scr_m := QuadMesh.new(); scr_m.size = Vector2(0.60, 0.36)
	var rod_m := CylinderMesh.new(); rod_m.top_radius = 0.022; rod_m.bottom_radius = 0.022; rod_m.height = 0.88
	for ms in mon_specs:
		var holder := Node3D.new()
		holder.position = ms[0]; holder.rotation_degrees = ms[1]
		crt_root.add_child(holder)
		var cmi := MeshInstance3D.new(); cmi.mesh = case_m; cmi.material_override = m_frame
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(cmi)
		var rmi := MeshInstance3D.new(); rmi.mesh = rod_m; rmi.position = Vector3(0.0, 0.52, 0.0); rmi.material_override = m_frame
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(rmi)
		var smat := ShaderMaterial.new(); smat.shader = sh_crt
		smat.set_shader_parameter("tint", Vector3((ms[2] as Color).r, (ms[2] as Color).g, (ms[2] as Color).b))
		smat.set_shader_parameter("emit_mult", 1.55)
		smat.set_shader_parameter("seed", float(ms[3]))
		_cockpit_emit_mats.append({"smat": smat, "base": 1.55})
		var smi := MeshInstance3D.new(); smi.mesh = scr_m; smi.position = Vector3(0.0, 0.0, -0.106)
		smi.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		smi.material_override = smat; smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(smi)

	# Twin overhead fluorescent light strip baffles (`uvfa_023.jpg` ceiling warship fixtures!)
	var strip_m := BoxMesh.new(); strip_m.size = Vector3(1.85, 0.05, 0.14)
	for sx in [-1.25, 1.25]:
		var fl := MeshInstance3D.new(); fl.mesh = strip_m
		fl.position = Vector3(sx, 2.98, 0.18); fl.material_override = m_baffle
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crt_root.add_child(fl)


func trigger_launch_activation(headline: String, subline: String, dur: float = 1.65) -> void:
	_activation_flash_t = dur
	_launch_stick_target = -28.0
	if sfx:
		sfx.play_sfx("hq_radar_ping", -2.5, 0.0)
		sfx.play_mecha_sfx("transform_lock_clank", -3.0, 0.02, 1.10)
	if _dbds_lbl_main != null:
		_dbds_lbl_main.text = headline
		_dbds_lbl_main.modulate = Color(1.0, 0.34, 0.24)
	if _dbds_lbl_sub != null:
		_dbds_lbl_sub.text = subline
	var l_clip := pilot_clip_launch if pilot_clip_launch != &"" else pilot_clip_oper
	if pilot_anim != null and l_clip != &"":
		pilot_cur_clip = str(l_clip)
		_pilot_override_t = maxf(dur, 1.85)
		pilot_anim.play(l_clip, 0.08, 1.15)


func play_pilot_impact_brace() -> void:
	if pilot_anim != null and pilot_clip_brace != &"":
		pilot_cur_clip = str(pilot_clip_brace)
		_pilot_override_t = 1.10
		pilot_anim.play(pilot_clip_brace, 0.06, 1.15)


func qa_freeze_pilot_launch(t_sec: float = 1.13) -> void:
	var l_clip := pilot_clip_launch if pilot_clip_launch != &"" else pilot_clip_oper
	if pilot_anim != null and l_clip != &"":
		pilot_cur_clip = str(l_clip)
		_pilot_override_t = 99.0
		pilot_anim.play(l_clip, 0.0)
		pilot_anim.seek(t_sec, true)
		pilot_anim.pause()


func set_bridge_light_mode(mode: int) -> void:
	var prev_mode := light_mode
	light_mode = mode
	if mode == BridgeLightMode.SURGE and prev_mode != BridgeLightMode.SURGE and sfx:
		sfx.play_sfx("hq_cockpit_chime", -2.5, 0.0, 1.08)


func set_bridge_light_mode_instant(mode: int) -> void:
	set_bridge_light_mode(mode)
	step_bridge(1.0, Vector3.ZERO, false, mode == BridgeLightMode.ALERT)


func _build_lights() -> void:
	_lights_root = Node3D.new()
	_lights_root.name = "BridgeLights"
	add_child(_lights_root)

	_l_main = OmniLight3D.new()
	_l_main.position = Vector3(0.0, 2.45, -0.45)
	_l_main.light_color = Color(0.84, 0.94, 1.0)
	_l_main.light_energy = 2.6
	_l_main.omni_range = 10.5
	_l_main.shadow_enabled = false
	_lights_root.add_child(_l_main)

	_l_rim = OmniLight3D.new()
	_l_rim.position = Vector3(1.15, 2.05, 0.85)
	_l_rim.light_color = Color(0.56, 0.82, 1.0)
	_l_rim.light_energy = 1.7
	_l_rim.omni_range = 8.0
	_l_rim.shadow_enabled = false
	_lights_root.add_child(_l_rim)

	_l_surge = OmniLight3D.new()
	_l_surge.position = Vector3(0.0, 2.55, -0.85)
	_l_surge.light_color = Color(0.88, 0.98, 1.0)
	_l_surge.light_energy = 0.0
	_l_surge.omni_range = 14.0
	_l_surge.shadow_enabled = false
	_l_surge.visible = false
	_lights_root.add_child(_l_surge)

	for sx in [-1.85, 1.85]:
		var l_red := OmniLight3D.new()
		l_red.position = Vector3(sx, 2.15, -1.35)
		l_red.light_color = Color(1.0, 0.14, 0.10)
		l_red.light_energy = 0.0
		l_red.omni_range = 8.5
		l_red.shadow_enabled = false
		l_red.visible = false
		_lights_root.add_child(l_red)
		_alert_lights.append(l_red)

	_spark_light = OmniLight3D.new()
	_spark_light.position = Vector3(0.0, 1.55, -1.15)
	_spark_light.light_color = Color(1.0, 0.78, 0.28)
	_spark_light.light_energy = 0.0
	_spark_light.omni_range = 7.5
	_spark_light.shadow_enabled = false
	_spark_light.visible = false
	_lights_root.add_child(_spark_light)

	_mesh_cspark = BoxMesh.new(); _mesh_cspark.size = Vector3(0.0045, 0.0045, 0.14)
	_mat_cspark = ShaderMaterial.new()
	_mat_cspark.shader = SH_SPARK
	_mat_cspark.set_shader_parameter("core_color", Color(1.0, 0.99, 0.92, 1.0))
	_mat_cspark.set_shader_parameter("tail_color", Color(1.0, 0.52, 0.06, 1.0))
	_mat_cspark.set_shader_parameter("hdr_energy", 9.5)
	_mat_cspark.set_shader_parameter("fade_alpha", 1.0)
	_mesh_cflash = SphereMesh.new(); _mesh_cflash.radius = 0.032; _mesh_cflash.height = 0.064; _mesh_cflash.radial_segments = 16; _mesh_cflash.rings = 8
	_mat_cflash = ShaderMaterial.new()
	_mat_cflash.shader = SH_SPARK
	_mat_cflash.set_shader_parameter("core_color", Color(1.0, 0.99, 0.90, 1.0))
	_mat_cflash.set_shader_parameter("tail_color", Color(1.0, 0.54, 0.06, 1.0))
	_mat_cflash.set_shader_parameter("hdr_energy", 8.5)
	_mat_cflash.set_shader_parameter("radial_fresnel", 3.4)
	_mat_cflash.set_shader_parameter("fade_alpha", 1.0)
	_mat_csmoke = ShaderMaterial.new()
	_mat_csmoke.shader = SH_DUST_CLOUD
	_mat_csmoke.set_shader_parameter("noise_lut", GlbLoaderUtil.get_noise_lut_rg8())
	_mat_csmoke.set_shader_parameter("top_color", Color(0.88, 0.90, 0.94, 0.42))
	_mat_csmoke.set_shader_parameter("shadow_color", Color(0.32, 0.34, 0.40, 0.42))
	_mat_csmoke.set_shader_parameter("soft_depth_m", 0.35)
	_mat_csmoke.set_shader_parameter("noise_scale", 2.8)
	_mat_csmoke.set_shader_parameter("billow_speed", 1.2)


func apply_bridge_impulse(pos_imp: Vector3, rot_imp_deg: Vector3, spark_burst: bool = false, power_dip: float = 0.0) -> void:
	## Inject true 6-DOF 12,600-ton seismic jolt into F5 Cockpit Bridge suspension + pilot recoil + optional console sparks!
	_quake_vel += pos_imp
	_quake_rot_vel += rot_imp_deg
	if power_dip > 0.01:
		_power_flicker_t = maxf(_power_flicker_t, power_dip)
	if spark_burst and (seated_mode or walk_mode):
		_spawn_cockpit_sparks(14)


func get_quake_cam_offset() -> Vector3:
	return _quake_pos


func get_quake_cam_rot_rad() -> Vector3:
	return Vector3(deg_to_rad(_quake_rot_deg.x), deg_to_rad(_quake_rot_deg.y), deg_to_rad(_quake_rot_deg.z))


func _spawn_cockpit_sparks(count: int = 18) -> void:
	if _mesh_cspark == null or _mat_cspark == null:
		return
	# Burst from flanking left & right console seams (leaves center D.B.D.S. + Master License cleanly visible!)
	var origins := [Vector3(-0.92, 1.02, -1.04), Vector3(0.88, 1.00, -1.04), Vector3(-0.62, 0.94, -1.16), Vector3(0.64, 0.94, -1.16)]
	if _spark_light != null:
		_spark_light.light_energy = 6.2
		_spark_light.visible = true
	# Soft-halo HDR electrical arc-flash starbursts right above the left & right sparking console seams
	for fi in 2:
		if _cockpit_sparks.size() >= 64:
			break
		var f_mi := MeshInstance3D.new()
		f_mi.mesh = _mesh_cflash; f_mi.material_override = _mat_cflash
		f_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f_mi.position = origins[fi] + Vector3(0.0, 0.035, 0.0)
		add_child(f_mi)
		_cockpit_sparks.append({"node": f_mi, "vel": Vector3.ZERO, "t": 0.0, "dur": 0.28, "is_flash": true, "base_s": Vector3.ONE * 1.10})
	# Subtle crisp scorched electrical smoke wisps rising from the short-circuiting console seams
	if _mat_csmoke != null:
		for wi in 4:
			if _cockpit_sparks.size() >= 64:
				break
			var sm := MeshInstance3D.new()
			sm.mesh = _mesh_cflash; sm.material_override = _mat_csmoke
			sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sm.position = origins[wi % 2] + Vector3(randf_range(-0.08, 0.08), 0.05, randf_range(-0.04, 0.04))
			sm.scale = Vector3.ONE * randf_range(2.2, 3.6)
			add_child(sm)
			_cockpit_sparks.append({"node": sm, "vel": Vector3(randf_range(-0.18, 0.18), randf_range(0.55, 0.95), randf_range(0.05, 0.25)), "t": 0.0, "dur": 0.95, "is_smoke": true, "base_s": sm.scale})
	for i in count:
		if _cockpit_sparks.size() >= 64:
			break
		var org: Vector3 = origins[i % origins.size()] + Vector3(randf_range(-0.10, 0.10), randf_range(-0.04, 0.06), randf_range(-0.06, 0.06))
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh_cspark; mi.material_override = _mat_cspark
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = org
		var dir := Vector3(-signf(org.x) * randf_range(0.18, 0.92) + randf_range(-0.22, 0.22), randf_range(0.50, 1.55), randf_range(0.35, 1.25)).normalized()
		mi.basis = Basis.looking_at(dir, Vector3.UP)
		var l_sc := Vector3(randf_range(0.75, 1.25), randf_range(0.75, 1.25), randf_range(0.65, 1.45))
		mi.scale = l_sc
		add_child(mi)
		_cockpit_sparks.append({"node": mi, "vel": dir * randf_range(1.9, 4.1), "t": 0.0, "dur": randf_range(0.36, 0.68), "base_s": l_sc})


func qa_freeze_quake_sparks() -> void:
	## Deterministic QA preset inside F5 Bridge: tilted seismic shock + impact-braced Doggie Kruger + live HDR console spark shower!
	_qa_freeze_sparks = true
	_quake_pos = Vector3(0.045, -0.085, 0.03)
	_quake_rot_deg = Vector3(-3.2, 0.6, 4.8)
	_power_flicker_t = 0.0
	play_pilot_impact_brace()
	if pilot_anim != null and pilot_clip_brace != &"":
		pilot_anim.seek(0.28, true)
		pilot_anim.pause()
	for s in _cockpit_sparks:
		if is_instance_valid(s["node"]): (s["node"] as Node).queue_free()
	_cockpit_sparks.clear()
	_spawn_cockpit_sparks(34)
	for s in _cockpit_sparks:
		var mi := s["node"] as MeshInstance3D
		if bool(s.get("is_flash", false)):
			mi.scale = Vector3.ONE * 1.45
			continue
		var v := s["vel"] as Vector3
		if bool(s.get("is_smoke", false)):
			mi.position += v * 0.24
			mi.scale = (s["base_s"] as Vector3) * 1.55
			continue
		var dt_s := randf_range(0.05, 0.18)
		mi.position += v * dt_s + Vector3(0.0, -4.9 * dt_s * dt_s, 0.0)
		var v_now := v + Vector3(0.0, -9.8 * dt_s, 0.0)
		if v_now.length_squared() > 0.01:
			mi.basis = Basis.looking_at(v_now.normalized(), Vector3.UP)
	if _spark_light != null:
		_spark_light.light_energy = 5.4
		_spark_light.visible = true


func _build_cameras() -> void:
	cam_1p_helm = Camera3D.new()
	cam_1p_helm.name = "Cam_Cockpit_1P_Helm"
	cam_1p_helm.position = Vector3(0.0, 1.46, -0.34)
	cam_1p_helm.rotation_degrees = Vector3(-2.5, 0.0, 0.0)
	cam_1p_helm.fov = 78.0
	cam_1p_helm.near = 0.06
	cam_1p_helm.far = 2500.0
	add_child(cam_1p_helm)

	cam_1p_cmd = Camera3D.new()
	cam_1p_cmd.name = "Cam_Cockpit_1P_Command"
	cam_1p_cmd.position = Vector3(0.88, 1.48, 0.88)
	cam_1p_cmd.rotation_degrees = Vector3(-7.0, 27.0, 0.0)
	cam_1p_cmd.fov = 66.0
	cam_1p_cmd.near = 0.06
	cam_1p_cmd.far = 2500.0
	add_child(cam_1p_cmd)

	# Hero Close-Up Cut-In framing DekaMaster pressing SWP34 + Master License + Red-Ball Launch Stick + D.B.D.S. Screen!
	cam_action_cutin = Camera3D.new()
	cam_action_cutin.name = "Cam_Cockpit_ActionCutIn"
	cam_action_cutin.fov = 56.0
	cam_action_cutin.near = 0.05
	cam_action_cutin.far = 2500.0
	_cutin_dof_attr = CameraAttributesPractical.new()
	_cutin_dof_attr.dof_blur_far_enabled = false
	_cutin_dof_attr.dof_blur_near_enabled = false
	_cutin_dof_attr.dof_blur_amount = 0.08
	cam_action_cutin.attributes = _cutin_dof_attr
	add_child(cam_action_cutin)
	aim_action_cutin_local(Vector3(1.08, 1.56, 0.35), Vector3(-0.04, 1.12, -1.16))


func aim_action_cutin_local(local_pos: Vector3, local_target: Vector3, fov_deg: float = 56.0, roll_deg: float = 0.0, macro_dof: bool = false) -> void:
	if cam_action_cutin == null:
		return
	cam_action_cutin.fov = fov_deg
	cam_action_cutin.position = local_pos
	if _cutin_dof_attr != null:
		_cutin_dof_attr.dof_blur_far_enabled = macro_dof
		if macro_dof:
			var f_d := local_pos.distance_to(local_target)
			_cutin_dof_attr.dof_blur_far_distance = f_d + 0.55
			_cutin_dof_attr.dof_blur_far_transition = 1.65
			_cutin_dof_attr.dof_blur_amount = 0.085
	if is_inside_tree():
		cam_action_cutin.look_at(to_global(local_target), Vector3.UP)
	else:
		cam_action_cutin.transform = Transform3D(Basis.looking_at((local_target - local_pos).normalized(), Vector3.UP), local_pos)
	if absf(roll_deg) > 0.01:
		cam_action_cutin.rotate_object_local(Vector3.FORWARD, deg_to_rad(roll_deg))


func _add_col_box(pos: Vector3, sz: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new(); bx.size = sz
	cs.shape = bx
	sb.add_child(cs)
	add_child(sb)
	_walk_colliders.append(sb)
	return sb


func _build_walk_colliders() -> void:
	# Complete walkable bridge enclosure + raised rear dais + 6 console/chair colliders (active at 48m HQ, 39.5m Crawler & 75.5m Robo!)
	_add_col_box(b2l(0.0, 0.0, -0.08), Vector3(7.30, 0.20, 6.50))          # Main floor (top Y = +0.02)
	_add_col_box(b2l(0.0, +1.70, 0.075), Vector3(7.20, 0.11, 3.04))        # Rear dais step 1
	_add_col_box(b2l(0.0, +1.80, 0.185), Vector3(7.20, 0.11, 2.82))        # Rear dais step 2 (top Y = +0.24)
	_add_col_box(b2l(0.0, -3.28, 1.65), Vector3(7.40, 3.30, 0.26))         # Front viewport wall
	_add_col_box(b2l(0.0, +3.28, 1.65), Vector3(7.40, 3.30, 0.26))         # Rear wall
	_add_col_box(b2l(+3.68, 0.0, 1.65), Vector3(0.26, 3.30, 6.60))         # Right bulkhead
	_add_col_box(b2l(-3.68, -1.85, 1.65), Vector3(0.26, 3.30, 2.74))       # Left wall front of rolling door
	_add_col_box(b2l(-3.68, +2.09, 1.65), Vector3(0.26, 3.30, 2.26))       # Left wall rear of rolling door
	_add_col_box(b2l(0.0, -1.26, 0.545), Vector3(2.15, 1.05, 0.72))        # Commander SWP34 Helm Desk
	_add_col_box(b2l(0.00, -0.22, 0.64), Vector3(0.76, 1.24, 0.72))        # Captain Chair
	_add_col_box(b2l(0.00, +1.36, 0.96), Vector3(0.68, 1.44, 0.60))        # Pedestal #1 Red
	_add_col_box(b2l(-1.46, +0.86, 0.96), Vector3(0.68, 1.44, 0.60))       # Pedestal #2 Blue
	_add_col_box(b2l(+1.46, +0.86, 0.96), Vector3(0.68, 1.44, 0.60))       # Pedestal #3 Green
	_add_col_box(b2l(-1.78, -0.86, 0.57), Vector3(1.45, 1.08, 0.64))       # Wing Console #4 Yellow
	_add_col_box(b2l(+1.78, -0.86, 0.57), Vector3(1.45, 1.08, 0.64))       # Wing Console #5 Pink


func _build_bridge_occluders() -> void:
	## Pass 8 Embree Occlusion Culling: 6 conservative BoxOccluder3D panels inside opaque cockpit rear/side/floor/ceiling shells
	## (100% clear of the front panoramic windshield & left rolling door -> culls hidden Megalo City towers in 1P cockpit!)
	var occ_root := Node3D.new()
	occ_root.name = "Bridge_HardwareOccluders"
	add_child(occ_root)
	var specs := [
		[Vector3(6.80, 2.90, 0.18), b2l( 0.00, +3.30, 1.65)],  # Solid rear bulkhead wall
		[Vector3(0.18, 2.90, 5.60), b2l(+3.68, +0.20, 1.65)],  # Solid right bulkhead wall
		[Vector3(0.18, 2.90, 2.20), b2l(-3.68, -1.90, 1.65)],  # Left wall front of rolling door
		[Vector3(0.18, 2.90, 1.80), b2l(-3.68, +2.15, 1.65)],  # Left wall rear of rolling door
		[Vector3(6.80, 0.16, 5.90), b2l( 0.00,  0.00, -0.10)], # Solid deck floor
		[Vector3(6.80, 0.16, 5.60), b2l( 0.00, +0.20, 3.35)],  # Solid overhead ceiling
	]
	for sp in specs:
		var oi := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = sp[0]
		oi.occluder = bo
		oi.position = sp[1]
		occ_root.add_child(oi)

	# Airlock safety barrier across the Rolling Doorway — active ONLY in Crawler/Robo so player never falls off at 75.5m!
	_airlock_barrier = StaticBody3D.new()
	_airlock_barrier.collision_layer = 1
	_airlock_barrier.collision_mask = 0
	_airlock_barrier.position = b2l(-3.68, +0.24, 1.40)
	_airlock_col_shape = CollisionShape3D.new()
	var abx := BoxShape3D.new(); abx.size = Vector3(0.26, 2.80, 1.68)
	_airlock_col_shape.shape = abx
	_airlock_barrier.add_child(_airlock_col_shape)
	add_child(_airlock_barrier)


func set_bridge_state(p_seated: bool, p_walk: bool, p_form: int) -> void:
	seated_mode = p_seated
	walk_mode = p_walk
	current_form = p_form
	var show_cockpit := p_seated or p_walk or (p_form == 0)
	visible = show_cockpit
	if pilot_dm_inst != null:
		pilot_dm_inst.visible = p_seated
	if pilot_anim != null:
		pilot_anim.active = p_seated
	if _lights_root != null:
		_lights_root.visible = p_seated or p_walk
	var col_on := p_walk or (p_form == 0 and not p_seated)
	for sb in _walk_colliders:
		if is_instance_valid(sb):
			sb.collision_layer = 1 if col_on else 0
	if _airlock_col_shape != null:
		# Open walkway into F5 HQ Corridor ONLY in Form 0 (HQ); sealed Airlock drop-door in Form 1 (Crawler) & Form 2 (Robo)!
		_airlock_col_shape.disabled = (not col_on) or (p_form == 0)
		_airlock_barrier.collision_layer = 1 if (col_on and p_form != 0) else 0


func set_pilot_head_hidden(hidden: bool) -> void:
	if pilot_skel == null or pilot_head_idx < 0:
		return
	pilot_skel.set_bone_pose_scale(pilot_head_idx, Vector3(0.001, 0.001, 0.001) if hidden else Vector3.ONE)


func update_pilot_anim(is_operating: bool, is_helm_1p: bool, pilot_action: String = "auto") -> void:
	if pilot_anim == null or _pilot_override_t > 0.0:
		return
	var want_clip := pilot_clip_idle
	match pilot_action:
		"fire":
			want_clip = pilot_clip_fire if pilot_clip_fire != &"" else pilot_clip_oper
		"impact":
			want_clip = pilot_clip_brace if pilot_clip_brace != &"" else pilot_clip_idle
		"steer":
			want_clip = pilot_clip_steer if pilot_clip_steer != &"" else pilot_clip_oper
		"operate":
			want_clip = pilot_clip_oper if pilot_clip_oper != &"" else pilot_clip_idle
		"idle":
			want_clip = pilot_clip_idle
		_:
			want_clip = pilot_clip_oper if (is_operating or is_helm_1p) else pilot_clip_idle
	if want_clip != &"" and pilot_cur_clip != str(want_clip):
		pilot_cur_clip = str(want_clip)
		pilot_anim.play(want_clip, 0.18)


func get_chair_stand_world_pos() -> Vector3:
	# Wide-open center-aisle standing spot (1.04m from Pedestal #2 Blue, 0.82m from Captain Chair -> 0% arm/leg clipping!)
	return to_global(b2l(-0.52, +0.42, 0.28))


func is_player_inside_bridge(player_global_pos: Vector3) -> bool:
	var lp := to_local(player_global_pos)
	return absf(lp.x) <= 3.72 and absf(lp.z) <= 3.32 and lp.y >= -0.35 and lp.y <= 3.45


func get_bridge_hud_info(auto_turret_on: bool) -> Dictionary:
	return {
		"in_bridge": walk_mode,
		"form": current_form,
		"alt_m": global_position.y,
		"auto_turret": auto_turret_on,
		"cd_overdrive": cd_overdrive,
		"cd_repair": cd_repair,
	}


func try_interact(player_global_pos: Vector3) -> String:
	var lp := to_local(player_global_pos)
	if lp.distance_to(b2l(0.00, -0.22, 0.20)) < 2.25:
		return "SIT_CHAIR"
	if lp.distance_to(b2l(0.00, +1.36, 0.26)) < 1.85:
		if cd_overdrive > 0.0:
			return "COOLDOWN_OVERDRIVE"
		cd_overdrive = 12.0
		return "BRIDGE_OVERDRIVE"
	if lp.distance_to(b2l(-1.46, +0.86, 0.26)) < 1.85:
		return "BRIDGE_AUTOTURRET"
	if lp.distance_to(b2l(+1.46, +0.86, 0.26)) < 1.85:
		if cd_repair > 0.0:
			return "COOLDOWN_REPAIR"
		cd_repair = 15.0
		return "BRIDGE_REPAIR"
	if lp.distance_to(b2l(-3.55, +0.24, 0.20)) < 2.15:
		if current_form == 0:
			manual_shutter_open = not manual_shutter_open
			return "TOGGLE_SHUTTER"
		return "AIRDROP_GROUND"
	return ""


func get_context_prompt(player_global_pos: Vector3, auto_turret_on: bool) -> String:
	var lp := to_local(player_global_pos)
	if lp.distance_to(b2l(0.00, -0.22, 0.20)) < 2.25:
		return "[E] NGỒI LẠI GHẾ CHỈ HUY TRƯỞNG & TIẾP QUẢN ĐIỀU KHIỂN!"
	if lp.distance_to(b2l(0.00, +1.36, 0.26)) < 1.85:
		if cd_overdrive > 0.0:
			return "BỆ #1 ĐỎ · Đang hồi nạp quá tải (%.0fs)..." % cd_overdrive
		return "[E] BỆ #1 ĐỎ · NẠP QUÁ TẢI +40% NĂNG LƯỢNG TUYỆT CHIÊU!"
	if lp.distance_to(b2l(-1.46, +0.86, 0.26)) < 1.85:
		var st := "ĐANG BẬT" if auto_turret_on else "ĐANG TẮT"
		return "[E] BỆ #2 XANH · AI THÁP PHÁO TỰ ĐỘNG YỂM TRỢ (%s)" % st
	if lp.distance_to(b2l(+1.46, +0.86, 0.26)) < 1.85:
		if cd_repair > 0.0:
			return "BỆ #3 LỤC · Đang hồi sửa chữa giáp (%.0fs)..." % cd_repair
		return "[E] BỆ #3 LỤC · SỬA CHỮA GIÁP ANUBICIUM (+2.200 HP)!"
	if lp.distance_to(b2l(-3.55, +0.24, 0.20)) < 2.15:
		if current_form == 0:
			return "CỬA CUỐN BUỒNG LÁI F5 · Bước ra Hành lang F5 hoặc bấm [E]"
		return "[E] CỬA ĐỔ BỘ S.P.D. · NHẢY DÙ XUỐNG MẶT ĐẤT CẠNH CHÂN ROBOT!"
	return ""


func step_bridge(dt: float, player_global_pos: Vector3, has_player_walking: bool, alert_on: bool) -> void:
	var pf := Engine.get_physics_frames()
	if pf == _last_step_frame:
		return
	_last_step_frame = pf
	_time += dt
	alert_active = alert_on
	if cd_overdrive > 0.0: cd_overdrive = maxf(0.0, cd_overdrive - dt)
	if cd_repair > 0.0: cd_repair = maxf(0.0, cd_repair - dt)
	if _pilot_override_t > 0.0: _pilot_override_t = maxf(0.0, _pilot_override_t - dt)
	# Zero-Visual-Loss Early-Out: skip hidden bridge light/material/door churn & pause hidden pilot skinning when outdoors/3P!
	if not is_visible_in_tree() and _cockpit_sparks.is_empty():
		if pilot_anim != null and pilot_anim.active:
			pilot_anim.active = false
		if _activation_flash_t > 0.0:
			_activation_flash_t = maxf(0.0, _activation_flash_t - dt)
		return
	if pilot_anim != null:
		var want_pa := seated_mode and pilot_dm_inst != null and pilot_dm_inst.visible
		if pilot_anim.active != want_pa:
			pilot_anim.active = want_pa

	# Animate central red-ball launch joystick + SWP34 buttons + `...LICENSE/IN` LED + `D.B.D.S.` hex!
	if _activation_flash_t > 0.0:
		_activation_flash_t = maxf(0.0, _activation_flash_t - dt)
		if _activation_flash_t <= 0.0:
			_launch_stick_target = 0.0
			if _dbds_lbl_main != null:
				_dbds_lbl_main.text = "D.B.D.S.  ·  S.P.D. EARTH BRANCH"
				_dbds_lbl_main.modulate = Color(0.45, 0.96, 1.0)
			if _dbds_lbl_sub != null:
				_dbds_lbl_sub.text = "SUPER MAGNETIC SYSTEM · LICENSE/IN READY"
	_launch_stick_angle = move_toward(_launch_stick_angle, _launch_stick_target, dt * 115.0)
	if _launch_stick_piv != null:
		_launch_stick_piv.rotation_degrees.x = _launch_stick_angle
	if _dbds_hex != null:
		_dbds_hex.rotation.z += dt * (4.8 if _activation_flash_t > 0.0 else 1.2)
	for bi in _swp_btn_mats.size():
		var pulse := 1.0 if _activation_flash_t <= 0.0 else (0.4 + 3.8 * maxf(0.0, sin(_time * 16.0 - float(bi) * 1.4)))
		_swp_btn_mats[bi].emission_energy_multiplier = pulse
	if _swp_green_led_mat != null:
		_swp_green_led_mat.emission_energy_multiplier = 7.5 if _activation_flash_t > 0.0 else 1.1
	if _license_led_mat != null:
		_license_led_mat.emission_energy_multiplier = 6.2 if _activation_flash_t > 0.0 else (1.1 + 0.5 * sin(_time * 4.0))

	# Film-accurate Bridge Lighting States (`NORMAL`, `ALERT crwl_3s`, `BLACKOUT uvfa_022/ep16_49s`, `SURGE uvfa_023`)
	var eff_mode := light_mode
	if eff_mode == BridgeLightMode.NORMAL and (alert_on or _activation_flash_t > 0.0):
		eff_mode = BridgeLightMode.ALERT
	var want_emit := 1.0
	if _l_main != null and _l_rim != null and _l_surge != null:
		match eff_mode:
			BridgeLightMode.BLACKOUT:
				want_emit = 0.08
				_l_main.light_color = Color(0.10, 0.34, 0.98)
				_l_rim.light_color = Color(0.18, 0.56, 1.0)
				_l_main.light_energy = move_toward(_l_main.light_energy, 0.55, dt * 12.0)
				_l_rim.light_energy = move_toward(_l_rim.light_energy, 0.95, dt * 12.0)
				_l_surge.light_energy = move_toward(_l_surge.light_energy, 0.0, dt * 14.0)
			BridgeLightMode.SURGE:
				# Pass 7 Controlled Toei Teal-White Warship Floodlight (`uvfa_023.jpg` — crisp POLICE emblem & consoles, 0 milky blowout!)
				want_emit = 1.18
				_l_main.light_color = Color(0.76, 0.96, 0.98)
				_l_rim.light_color = Color(0.45, 0.88, 0.95)
				_l_surge.light_color = Color(0.78, 0.96, 1.0)
				_l_main.light_energy = 3.2
				_l_rim.light_energy = 2.2
				_l_surge.light_energy = 2.6
			BridgeLightMode.ALERT:
				want_emit = 0.82
				_l_main.light_color = Color(0.84, 0.94, 1.0)
				_l_rim.light_color = Color(0.56, 0.82, 1.0)
				_l_main.light_energy = move_toward(_l_main.light_energy, 1.85, dt * 6.0)
				_l_rim.light_energy = move_toward(_l_rim.light_energy, 1.25, dt * 6.0)
				_l_surge.light_energy = move_toward(_l_surge.light_energy, 0.0, dt * 8.0)
			_:
				want_emit = 1.0
				_l_main.light_color = Color(0.84, 0.94, 1.0)
				_l_rim.light_color = Color(0.56, 0.82, 1.0)
				_l_main.light_energy = move_toward(_l_main.light_energy, 2.6, dt * 5.0)
				_l_rim.light_energy = move_toward(_l_rim.light_energy, 1.7, dt * 5.0)
				_l_surge.light_energy = move_toward(_l_surge.light_energy, 0.0, dt * 8.0)
		_l_surge.visible = (_l_surge.light_energy > 0.01)
	if absf(want_emit - _last_emit_scale) > 0.01 or _power_flicker_t > 0.0:
		var flick := 1.0
		if _power_flicker_t > 0.0:
			_power_flicker_t = maxf(0.0, _power_flicker_t - dt)
			flick = 0.48 + 0.52 * absf(sin(_time * 48.0))
		_last_emit_scale = want_emit
		for em_d in _cockpit_emit_mats:
			if em_d.has("mat"):
				(em_d["mat"] as StandardMaterial3D).emission_energy_multiplier = float(em_d["base"]) * want_emit * flick
			elif em_d.has("smat"):
				(em_d["smat"] as ShaderMaterial).set_shader_parameter("emit_mult", float(em_d["base"]) * want_emit * flick)

	# 6-DOF Damped Harmonic Spring-Damper Cockpit Seismic Suspension + Pilot Recoil + Console Sparks!
	if not _qa_freeze_sparks:
		var sdt := minf(dt, 0.033)
		_quake_vel += (-62.0 * _quake_pos - 8.4 * _quake_vel) * sdt
		_quake_pos = (_quake_pos + _quake_vel * sdt).clamp(Vector3(-0.14, -0.18, -0.14), Vector3(0.14, 0.14, 0.14))
		_quake_rot_vel += (-52.0 * _quake_rot_deg - 7.4 * _quake_rot_vel) * sdt
		_quake_rot_deg = (_quake_rot_deg + _quake_rot_vel * sdt).clamp(Vector3(-6.5, -3.5, -7.5), Vector3(6.5, 3.5, 7.5))
		if _spark_light != null:
			if _spark_light.light_energy > 0.01:
				_spark_light.light_energy = maxf(0.0, _spark_light.light_energy - dt * 14.0)
			_spark_light.visible = (_spark_light.light_energy > 0.01)
		var si := _cockpit_sparks.size() - 1
		while si >= 0:
			var sp: Dictionary = _cockpit_sparks[si]
			sp["t"] = float(sp["t"]) + dt
			var mi := sp["node"] as MeshInstance3D
			var frac := float(sp["t"]) / maxf(0.05, float(sp["dur"]))
			if frac >= 1.0 or not is_instance_valid(mi):
				if is_instance_valid(mi): mi.queue_free()
				_cockpit_sparks.remove_at(si)
			else:
				if bool(sp.get("is_flash", false)):
					mi.scale = (sp["base_s"] as Vector3) * lerpf(1.35, 0.05, frac)
				elif bool(sp.get("is_smoke", false)):
					mi.position += (sp["vel"] as Vector3) * dt
					mi.scale = (sp["base_s"] as Vector3) * lerpf(1.0, 2.4, frac)
				else:
					var sv := (sp["vel"] as Vector3) + Vector3(0.0, -11.5 * dt, 0.0)
					sp["vel"] = sv
					mi.position += sv * dt
					if sv.length_squared() > 0.01:
						mi.basis = Basis.looking_at(sv.normalized(), Vector3.UP)
					mi.scale = (sp["base_s"] as Vector3) * lerpf(1.0, 0.15, frac)
			si -= 1
	if pilot_dm_inst != null and seated_mode:
		pilot_dm_inst.position = Vector3(0.0, 0.02, -0.22) + _quake_pos * Vector3(0.32, 0.45, 0.35)
		# Preserve 180-deg forward facing toward SWP34 Helm Desk & uvfa_023 symmetric portrait camera!
		pilot_dm_inst.rotation_degrees = Vector3(_quake_rot_deg.x * 0.55, 180.0, _quake_rot_deg.z * 0.65)
	if _blackout_tint != null:
		_blackout_tint.visible = (eff_mode == BridgeLightMode.BLACKOUT)

	for i in _alert_lights.size():
		if eff_mode == BridgeLightMode.BLACKOUT:
			_alert_lights[i].light_energy = 0.0
			_alert_lights[i].visible = false
		elif alert_on or eff_mode == BridgeLightMode.ALERT:
			_alert_lights[i].light_energy = 2.0 + 4.4 * (0.5 + 0.5 * sin(_time * 10.5 + float(i) * PI))
			_alert_lights[i].visible = true
		else:
			_alert_lights[i].light_energy = 0.0
			_alert_lights[i].visible = false

	var want_sh := 0.0
	if current_form == 0:
		var near_door := has_player_walking and to_local(player_global_pos).distance_to(b2l(-3.75, +0.24, 0.90)) < 2.35
		want_sh = 1.0 if (manual_shutter_open or near_door) else 0.0
	var sh_open_now := want_sh > 0.5
	if sh_open_now != _was_shutter_open:
		_was_shutter_open = sh_open_now
		if sfx and (has_player_walking or seated_mode):
			sfx.play_sfx("hq_shutter_roll", -3.5, 0.03)
	cockpit_door_open = move_toward(cockpit_door_open, want_sh, dt * 2.0)
	if rolling_door != null:
		var sy := lerpf(1.0, 0.06, cockpit_door_open)
		rolling_door.scale.y = sy
		rolling_door.position.y = (1.0 - sy) * 2.06
