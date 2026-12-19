extends SceneTree
## Comprehensive Frame-by-Frame 120+ FPS Profiler & Stutter/Hitch Detector (Godot 4.8 Vulkan)
## Measures EVERY SINGLE FRAME (wall-clock ms, GPU ms, CPU render ms, script process/physics ms,
## draw calls, tris, objects, active lights, shadow casters, SubViewports, VRAM) across 20 real gameplay
## scenarios including combat, interiors, multi-mecha, 5-vehicle squad, night mode, 100-enemy wave, and motion.

var _gm: Node
var _phase := -1
var _frames := 0
var _warmup := 24
var _sample := 120
var _last_tick_us := 0

var _trans_dts: Array[float] = []
var _dts: Array[float] = []
var _gpu_ms: Array[float] = []
var _cpu_ren_ms: Array[float] = []
var _proc_ms: Array[float] = []
var _phys_ms: Array[float] = []
var _dc_sum := 0
var _prim_sum := 0
var _obj_sum := 0
var _phys_obj_max := 0

var _base_gm_children := {}
var _tag := "before"
var _save_pngs := true
var _vp_rid: RID

var _scenarios := [
	"hq_hub_front",
	"dekared_foot3p",
	"dekared_hybrid_magnum",
	"dekared_cockpit",
	"mecha3p_volcanic",
	"qa_robo_volcanic_vs_dragon",
	"qa_dragon_fire_breath_vs_robo",
	"dekaranger_wingman_ai",
	"dekaranger_sword_combat",
	"dekaranger_cockpit_1p",
	"squad_5vehicles_drive",
	"hq_f1_lobby",
	"hq_f3_elevator",
	"hq_f4_atrium",
	"hq_f5_cockpit_walk",
	"hq_b1_vault_hangar",
	"map_aerial_city",
	"map_night_alert",
	"v3_hyakunin_100",
	"dynamic_orbit_hub",
]
var _load_ms := 0.0
var _results := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
		elif a == "--no-png":
			_save_pngs = false
		elif a.begins_with("--sample="):
			_sample = maxi(30, int(a.trim_prefix("--sample=")))
		elif a.begins_with("--only="):
			var list_s := a.trim_prefix("--only=")
			_scenarios.clear()
			for item in list_s.split(","):
				if item.strip_edges() != "":
					_scenarios.append(item.strip_edges())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	_vp_rid = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp_rid, true)

	var t0 := Time.get_ticks_usec()
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	_gm = packed.instantiate()
	root.add_child(_gm)
	_load_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	var vp_sz := DisplayServer.window_get_size()
	print("PROF120_INIT[%s]: load_ms=%.1f window=%dx%d physics_hz=%d" % [
		_tag, _load_ms, vp_sz.x, vp_sz.y, Engine.physics_ticks_per_second
	])
	_last_tick_us = Time.get_ticks_usec()


func _scene_snapshot() -> Dictionary:
	var vis_mesh := 0
	var vis_shad_mesh := 0
	var vis_mm := 0
	var vis_shad_mm := 0
	var vis_omni := 0
	var vis_omni_shad := 0
	var vis_spot := 0
	var vis_spot_shad := 0
	var vis_dir := 0
	var vis_dir_shad := 0
	var active_subvp := 0
	var active_subvp_names: Array[String] = []
	var active_anim := 0
	var ssr_on := false
	var ssao_on := false
	var glow_on := false

	var stack: Array[Node] = [_gm]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is WorldEnvironment:
			var we := n as WorldEnvironment
			if we.environment != null:
				ssr_on = we.environment.ssr_enabled
				ssao_on = we.environment.ssao_enabled
				glow_on = we.environment.glow_enabled
		elif n is SubViewport:
			var svp := n as SubViewport
			if svp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
				active_subvp += 1
				active_subvp_names.append("%s(m=%d)" % [svp.name, int(svp.render_target_update_mode)])
		elif n is AnimationPlayer:
			var ap := n as AnimationPlayer
			if ap.active and ap.is_playing():
				active_anim += 1
		var vis := true
		if n is Node3D:
			vis = (n as Node3D).is_visible_in_tree()
		if vis:
			if n is MeshInstance3D:
				var mi := n as MeshInstance3D
				if mi.mesh != null:
					vis_mesh += 1
					if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
						vis_shad_mesh += 1
			elif n is MultiMeshInstance3D:
				var mmi := n as MultiMeshInstance3D
				if mmi.multimesh != null:
					vis_mm += 1
					if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
						vis_shad_mm += 1
			elif n is OmniLight3D:
				vis_omni += 1
				if (n as OmniLight3D).shadow_enabled: vis_omni_shad += 1
			elif n is SpotLight3D:
				vis_spot += 1
				if (n as SpotLight3D).shadow_enabled: vis_spot_shad += 1
			elif n is DirectionalLight3D:
				vis_dir += 1
				if (n as DirectionalLight3D).shadow_enabled: vis_dir_shad += 1
		for c in n.get_children():
			stack.append(c)
	return {
		"vis_mesh": vis_mesh,
		"vis_shad_mesh": vis_shad_mesh,
		"vis_mm": vis_mm,
		"vis_shad_mm": vis_shad_mm,
		"dir": vis_dir,
		"dir_shad": vis_dir_shad,
		"omni": vis_omni,
		"omni_shad": vis_omni_shad,
		"spot": vis_spot,
		"spot_shad": vis_spot_shad,
		"subvp": active_subvp,
		"subvp_names": active_subvp_names,
		"anim": active_anim,
		"ssr": ssr_on,
		"ssao": ssao_on,
		"glow": glow_on,
	}


func _reset_between_scenarios(next_preset: String) -> void:
	if _gm == null:
		return
	if _base_gm_children.is_empty():
		for ch in _gm.get_children():
			_base_gm_children[ch.get_instance_id()] = true
	else:
		for ch in _gm.get_children():
			if not _base_gm_children.has(ch.get_instance_id()):
				ch.queue_free()
	_gm.set("_role_hub_active", false)
	_gm.set("_cli_preset", "")
	var hud: Node = _gm.get("hud")
	if hud != null:
		hud.call("set_role_hub_visible", false)
		hud.set("visible", true)
	var world: Node = _gm.get("world")
	if world != null:
		world.call("set_light_mode", 0, true) # DAY
		world.call("set_hub_beacons_visible", true)
		world.call("set_indoor_ssr", false)
		world.call("set_enclosed_f3_mode", false, false, false, false)
	var ai_dir: Node = _gm.get("ai_director")
	if ai_dir != null and ai_dir.has_method("start_sandbox"):
		ai_dir.call("start_sandbox")
	var player: Node = _gm.get("player")
	if player != null:
		player.set("qa_pose_locked", false)
		player.set("global_position", SpdHubWorld.PLAYER_SPAWN_POS)
		if not next_preset.begins_with("dekared_") and next_preset != "dekaranger_cockpit_1p":
			_gm.call("_apply_hero_role", "dekamaster")
	var mecha: Node = _gm.get("mecha")
	if mecha != null:
		if mecha.has_method("set_hq_enclosed_f3_cull"):
			mecha.call("set_hq_enclosed_f3_cull", false)
		mecha.set("global_position", SpdHubWorld.MECHA_PARK_POS)
		mecha.set("rotation", Vector3.ZERO)
		mecha.set("_volcanic_firing", false)
		mecha.set("_volcanic_timer", 0.0)
		for fn in ["_beam_core", "_beam_outer", "_beam_charge_orb", "_beam_impact", "_beam_impact_core"]:
			var bn = mecha.get(fn)
			if bn != null: bn.visible = false
		var bcl = mecha.get("_beam_chest_light")
		if bcl != null:
			bcl.visible = false
			bcl.light_energy = 0.0
		var rings = mecha.get("_beam_shock_rings")
		if rings is Array:
			for sr in rings:
				if is_instance_valid(sr): sr.visible = false
		var ranim = mecha.get("_robo_anim")
		if ranim != null:
			ranim.speed_scale = 1.0
		var hq_int = mecha.get("hq_interior")
		if hq_int != null:
			hq_int.call("set_b1_cinema_visible", false)
	var dkr: Node = _gm.get("dekaranger_robo")
	if dkr != null:
		dkr.call("set_combined_active", false, Vector3.ZERO, 0.0, false)
	var hng: Node = _gm.get("dekamachine_hangar")
	if hng != null:
		hng.set("auto_drive_ai_enabled", false)
		hng.set("player_driving_squad", false)
		if int(hng.get("state")) != 0 and hng.has_method("snap_docked_qa"):
			hng.call("snap_docked_qa")
	if bool(_gm.get("in_5squad_drive")):
		_gm.call("_exit_5squad_drive")
	if bool(_gm.get("in_dekaranger_robo")):
		_gm.set("in_dekaranger_robo", false)


func _start_phase(idx: int) -> void:
	_phase = idx
	_frames = 0
	_trans_dts.clear()
	_dts.clear()
	_gpu_ms.clear()
	_cpu_ren_ms.clear()
	_proc_ms.clear()
	_phys_ms.clear()
	_dc_sum = 0
	_prim_sum = 0
	_obj_sum = 0
	_phys_obj_max = 0

	if _phase >= _scenarios.size():
		_results["_meta"] = {
			"load_ms": snappedf(_load_ms, 0.1),
			"viewport": [int(root.get_visible_rect().size.x), int(root.get_visible_rect().size.y)],
			"physics_hz": Engine.physics_ticks_per_second,
		}
		var out_p := "work/prof120_%s.json" % _tag
		var out_f := FileAccess.open(out_p, FileAccess.WRITE)
		if out_f != null:
			out_f.store_string(JSON.stringify(_results, "  "))
			out_f.close()
		print("PROF120_DONE[%s]: saved %s" % [_tag, out_p])
		quit(0)
		return

	var sc: String = _scenarios[_phase]
	_reset_between_scenarios(sc)
	if sc == "dynamic_orbit_hub":
		_gm.call("_apply_cli_preset", "hq_hub_front")
	else:
		_gm.call("_apply_cli_preset", sc)
	_last_tick_us = Time.get_ticks_usec()


func _pct(sorted_arr: Array[float], q: float) -> float:
	if sorted_arr.is_empty():
		return 0.0
	var idx := mini(sorted_arr.size() - 1, maxi(0, int(floor(float(sorted_arr.size() - 1) * q))))
	return sorted_arr[idx]


func _avg(arr: Array[float]) -> float:
	if arr.is_empty():
		return 0.0
	var s := 0.0
	for v in arr:
		s += v
	return s / float(arr.size())


func _process(delta: float) -> bool:
	var now_us := Time.get_ticks_usec()
	var wall_ms := float(now_us - _last_tick_us) / 1000.0
	_last_tick_us = now_us

	if _phase < 0:
		_frames += 1
		if _frames >= 3:
			if _gm == null or _gm.get("player") == null:
				push_error("PROF120_ABORT: GameManager failed to initialize player!")
				quit(2)
				return true
			var vp_r := root.get_visible_rect().size
			print("PROF120_READY[%s]: viewport=%dx%d" % [_tag, int(vp_r.x), int(vp_r.y)])
			_start_phase(0)
		return false
	if _phase >= _scenarios.size():
		return true

	_frames += 1
	var sc: String = _scenarios[_phase]

	if sc == "dynamic_orbit_hub" and _gm != null:
		var pl: Node = _gm.get("player")
		if pl != null:
			pl.set("cam_yaw", float(pl.get("cam_yaw")) + delta * 0.95)
			pl.set("cam_pitch", deg_to_rad(10.0 + sin(float(_frames) * 0.05) * 6.0))

	if _frames <= _warmup:
		if _frames >= 2:
			_trans_dts.append(wall_ms)
	elif _frames <= _warmup + _sample:
		_dts.append(wall_ms)
		_gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid))
		_cpu_ren_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid))
		_proc_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		_phys_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		_dc_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		_prim_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		_obj_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		_phys_obj_max = maxi(_phys_obj_max, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))

	if _frames >= _warmup + _sample:
		var sorted_dts: Array[float] = []
		sorted_dts.assign(_dts)
		sorted_dts.sort()
		var avg_ms := _avg(_dts)
		var avg_fps := 1000.0 / maxf(avg_ms, 0.001)
		var p95_ms := _pct(sorted_dts, 0.95)
		var p99_ms := _pct(sorted_dts, 0.99)
		var max_ms: float = sorted_dts[sorted_dts.size() - 1]
		var min_fps := 1000.0 / maxf(max_ms, 0.001)
		var p1_low_fps := 1000.0 / maxf(p99_ms, 0.001)
		var trans_max := 0.0
		for td in _trans_dts:
			trans_max = maxf(trans_max, td)
		var drops_120 := 0
		var drops_100 := 0
		for d in _dts:
			if d > 8.333: drops_120 += 1
			if d > 10.0: drops_100 += 1

		var gpu_avg := _avg(_gpu_ms)
		var gpu_sorted: Array[float] = []
		gpu_sorted.assign(_gpu_ms)
		gpu_sorted.sort()
		var gpu_p99 := _pct(gpu_sorted, 0.99)
		var gpu_max: float = gpu_sorted[gpu_sorted.size() - 1]
		var cpu_ren_avg := _avg(_cpu_ren_ms)
		var cpu_ren_sorted: Array[float] = []
		cpu_ren_sorted.assign(_cpu_ren_ms)
		cpu_ren_sorted.sort()
		var cpu_ren_max: float = cpu_ren_sorted[cpu_ren_sorted.size() - 1]

		var n_f := float(_dts.size())
		var avg_dc := int(round(float(_dc_sum) / n_f))
		var avg_pr := int(round(float(_prim_sum) / n_f))
		var avg_ob := int(round(float(_obj_sum) / n_f))
		var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		var tex_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / (1024.0 * 1024.0)
		var snap := _scene_snapshot()

		var status_str := "PASS>=120" if (drops_120 == 0 and min_fps >= 120.0) else ("DROP_SPIKE" if avg_fps >= 120.0 else "FAIL<120")

		# Keep worst 5 frame timings so we know whether spikes are 1-off or sustained
		var top5: Array[float] = []
		for ti in range(maxi(0, sorted_dts.size() - 5), sorted_dts.size()):
			top5.append(snappedf(sorted_dts[ti], 0.02))

		_results[sc] = {
			"status": status_str,
			"avg_fps": snappedf(avg_fps, 0.1),
			"p1_low_fps": snappedf(p1_low_fps, 0.1),
			"min_fps": snappedf(min_fps, 0.1),
			"avg_ms": snappedf(avg_ms, 0.02),
			"p95_ms": snappedf(p95_ms, 0.02),
			"p99_ms": snappedf(p99_ms, 0.02),
			"max_ms": snappedf(max_ms, 0.02),
			"top5_ms": top5,
			"trans_max_ms": snappedf(trans_max, 0.02),
			"drops_under_120": drops_120,
			"drops_under_100": drops_100,
			"gpu_avg_ms": snappedf(gpu_avg, 0.02),
			"gpu_p99_ms": snappedf(gpu_p99, 0.02),
			"gpu_max_ms": snappedf(gpu_max, 0.02),
			"cpu_ren_avg_ms": snappedf(cpu_ren_avg, 0.02),
			"cpu_ren_max_ms": snappedf(cpu_ren_max, 0.02),
			"phys_active": _phys_obj_max,
			"draw_calls": avg_dc,
			"primitives": avg_pr,
			"objects": avg_ob,
			"vram_mb": snappedf(vram_mb, 0.1),
			"tex_vram_mb": snappedf(tex_mb, 0.1),
			"scene": snap,
		}
		print("%-28s | %-10s | AVG=%5.1f (1%%=%5.1f MIN=%5.1f) | ms=%5.2f p99=%5.2f max=%5.2f tr=%5.1f | <120=%3d | GPU=%5.2f(p99=%5.2f) CPUr=%4.2f | dc=%4d tris=%7d | L(d%d/o%d/s%d sh:%d/%d/%d) ssr=%s subvp=%s" % [
			sc, status_str, avg_fps, p1_low_fps, min_fps, avg_ms, p99_ms, max_ms, trans_max, drops_120,
			gpu_avg, gpu_p99, cpu_ren_avg, avg_dc, avg_pr,
			int(snap["dir"]), int(snap["omni"]), int(snap["spot"]),
			int(snap["dir_shad"]), int(snap["omni_shad"]), int(snap["spot_shad"]),
			"Y" if bool(snap["ssr"]) else "N", str(snap["subvp_names"])
		])
		if _save_pngs and sc != "dynamic_orbit_hub":
			var img := root.get_texture().get_image()
			if img != null:
				img.save_png("work/prof120_%s_%s.png" % [_tag, sc])
		_start_phase(_phase + 1)
	return false
