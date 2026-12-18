extends SceneTree
## Pass 8 Deep Performance Profiler (Zero-Visual-Loss Baseline & Verification)
## Measures unthrottled FPS, avg ms, 1% low ms, draw calls, tris, objects, VRAM,
## active lights, shadow casters, ShaderMaterial distribution, physics bodies,
## uncompressed textures (including ShaderMaterial uniforms!), and saves exact PNGs for PSNR/SSIM diff!

var _gm: Node
var _phase := -1
var _frames := 0
var _warmup := 24
var _sample := 55
var _dts: Array[float] = []
var _dc_sum := 0
var _prim_sum := 0
var _obj_sum := 0
var _proc_sum := 0.0
var _phys_sum := 0.0
var _base_gm_children := {}
var _tag := "before"
var _presets := [
	"hq_hub_front",
	"dekared_foot3p",
	"dekared_hybrid_magnum",
	"dekared_cockpit",
	"mecha3p_volcanic",
	"hq_f1_lobby",
	"hq_f4_atrium",
	"map_aerial_city",
]
var _load_ms := 0.0
var _results := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var t0 := Time.get_ticks_usec()
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	_gm = packed.instantiate()
	root.add_child(_gm)
	_load_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	print("LOAD_MS[%s]=%.1f" % [_tag, _load_ms])


func _forensic_scene_audit() -> void:
	var vis_mesh := 0
	var vis_shadow_mesh := 0
	var vis_multimesh := 0
	var vis_multimesh_inst := 0
	var vis_shadow_mm := 0
	var vis_omni := 0
	var vis_omni_shad := 0
	var vis_spot := 0
	var vis_spot_shad := 0
	var vis_dir := 0
	var bodies := 0
	var shapes := 0
	var active_shapes := 0
	var by_parent := {}
	var by_shader := {}
	var tex_seen := {}
	var tex_uncomp := 0
	var tex_uncomp_mb := 0.0
	var big_tex: Array[Dictionary] = []

	var stack: Array[Node] = [_gm]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var n3d_vis := true
		if n is Node3D:
			n3d_vis = (n as Node3D).is_visible_in_tree()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if n3d_vis and mi.mesh != null:
				vis_mesh += 1
				if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					vis_shadow_mesh += 1
				var p_nm: String = String(mi.get_parent().name) if mi.get_parent() != null else "root"
				by_parent[p_nm] = int(by_parent.get(p_nm, 0)) + 1
				var sc := mi.mesh.get_surface_count()
				for si in sc:
					var mat := mi.get_active_material(si)
					_inspect_mat(mat, by_shader, tex_seen, big_tex)
		elif n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			if n3d_vis and mmi.multimesh != null:
				vis_multimesh += 1
				var cnt := mmi.multimesh.visible_instance_count if mmi.multimesh.visible_instance_count >= 0 else mmi.multimesh.instance_count
				vis_multimesh_inst += cnt
				if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					vis_shadow_mm += 1
				if mmi.material_override != null:
					_inspect_mat(mmi.material_override, by_shader, tex_seen, big_tex)
				elif mmi.multimesh.mesh != null:
					for si in mmi.multimesh.mesh.get_surface_count():
						_inspect_mat(mmi.multimesh.mesh.surface_get_material(si), by_shader, tex_seen, big_tex)
		elif n is OmniLight3D and n3d_vis:
			vis_omni += 1
			if (n as OmniLight3D).shadow_enabled: vis_omni_shad += 1
		elif n is SpotLight3D and n3d_vis:
			vis_spot += 1
			if (n as SpotLight3D).shadow_enabled: vis_spot_shad += 1
		elif n is DirectionalLight3D and n3d_vis:
			vis_dir += 1
		elif n is PhysicsBody3D:
			bodies += 1
		elif n is CollisionShape3D:
			shapes += 1
			if not (n as CollisionShape3D).disabled:
				active_shapes += 1
		for c in n.get_children():
			stack.append(c)

	for bt in big_tex:
		if not bool(bt["comp"]):
			tex_uncomp += 1
			tex_uncomp_mb += float(bt["mb"])

	# Sort top parents by visible mesh count
	var p_arr: Array[Dictionary] = []
	for k in by_parent.keys():
		p_arr.append({"k": k, "n": int(by_parent[k])})
	p_arr.sort_custom(func(a, b): return a["n"] > b["n"])

	big_tex.sort_custom(func(a, b): return float(a["mb"]) > float(b["mb"]))

	print("FORENSIC[%s]: vis_mesh=%d (shad=%d) | vis_mm=%d (inst=%d, shad=%d) | lights: dir=%d omni=%d(shad=%d) spot=%d(shad=%d) | physics: bodies=%d shapes=%d(active=%d)" % [
		_tag, vis_mesh, vis_shadow_mesh, vis_multimesh, vis_multimesh_inst, vis_shadow_mm,
		vis_dir, vis_omni, vis_omni_shad, vis_spot, vis_spot_shad, bodies, shapes, active_shapes
	])
	print("TOP_MESH_PARENTS:", p_arr.slice(0, 12))
	print("SHADERS_USED:", by_shader)
	print("TEX_AUDIT: unique=%d uncompressed=%d (%.1f MB) | TOP_10_TEX=%s" % [
		tex_seen.size(), tex_uncomp, tex_uncomp_mb, str(big_tex.slice(0, 10))
	])


func _inspect_mat(mat: Material, by_shader: Dictionary, tex_seen: Dictionary, big_tex: Array[Dictionary]) -> void:
	if mat == null:
		return
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var sp := sm.shader.resource_path if (sm.shader != null and sm.shader.resource_path != "") else "inline_shader"
		by_shader[sp] = int(by_shader.get(sp, 0)) + 1
		if sm.shader != null:
			for u in sm.shader.get_shader_uniform_list():
				var unm: String = str(u.get("name", ""))
				var val: Variant = sm.get_shader_parameter(unm)
				if val is Texture2D:
					_reg_tex(val as Texture2D, sp.get_file() + ":" + unm, tex_seen, big_tex)
	elif mat is StandardMaterial3D:
		var st := mat as StandardMaterial3D
		for pair in [[st.albedo_texture, "alb"], [st.normal_texture, "nrm"], [st.roughness_texture, "orm"], [st.metallic_texture, "met"], [st.ao_texture, "ao"], [st.emission_texture, "emi"]]:
			if pair[0] != null:
				_reg_tex(pair[0] as Texture2D, st.resource_name + ":" + pair[1], tex_seen, big_tex)


func _reg_tex(t: Texture2D, label: String, tex_seen: Dictionary, big_tex: Array[Dictionary]) -> void:
	var rid_id := t.get_rid().get_id()
	if tex_seen.has(rid_id):
		return
	tex_seen[rid_id] = true
	var img := t.get_image()
	if img == null or img.is_empty():
		return
	var mb := snappedf(float(img.get_data().size()) / (1024.0 * 1024.0), 0.01)
	big_tex.append({"lbl": label, "w": img.get_width(), "h": img.get_height(), "comp": img.is_compressed(), "mb": mb})


func _start_phase(idx: int) -> void:
	_phase = idx
	_frames = 0
	_dts.clear()
	_dc_sum = 0
	_prim_sum = 0
	_obj_sum = 0
	_proc_sum = 0.0
	_phys_sum = 0.0
	if _phase >= _presets.size():
		_results["_meta"] = {"load_ms": snappedf(_load_ms, 0.1)}
		var out_f := FileAccess.open("work/pass8_bench_%s.json" % _tag, FileAccess.WRITE)
		if out_f != null:
			out_f.store_string(JSON.stringify(_results, "  "))
			out_f.close()
		print("PASS8_BENCH_JSON[%s]=%s" % [_tag, JSON.stringify(_results)])
		quit(0)
		return
	var pr: String = _presets[_phase]
	if _gm != null:
		if _base_gm_children.is_empty():
			for ch in _gm.get_children():
				_base_gm_children[ch.get_instance_id()] = true
		else:
			# Cleanly free any transient VFX/QA cameras spawned directly on _gm during previous preset
			for ch in _gm.get_children():
				if not _base_gm_children.has(ch.get_instance_id()):
					ch.queue_free()
		_gm._role_hub_active = false
		if _gm.hud != null:
			_gm.hud.set_role_hub_visible(false)
			_gm.hud.visible = true
		if _gm.world != null:
			_gm.world.set_hub_beacons_visible(true)
		if _gm.player != null:
			_gm.player.qa_pose_locked = false
			if not pr.begins_with("dekared_"):
				_gm._apply_hero_role("dekamaster")
		if _gm.mecha != null:
			_gm.mecha._volcanic_firing = false
			_gm.mecha._volcanic_timer = 0.0
			if _gm.mecha._beam_core != null: _gm.mecha._beam_core.visible = false
			if _gm.mecha._beam_outer != null: _gm.mecha._beam_outer.visible = false
			if _gm.mecha._beam_charge_orb != null: _gm.mecha._beam_charge_orb.visible = false
			if _gm.mecha._beam_impact != null: _gm.mecha._beam_impact.visible = false
			if _gm.mecha._beam_impact_core != null: _gm.mecha._beam_impact_core.visible = false
			if _gm.mecha._beam_chest_light != null:
				_gm.mecha._beam_chest_light.visible = false
				_gm.mecha._beam_chest_light.light_energy = 0.0
			for sr in _gm.mecha._beam_shock_rings:
				if is_instance_valid(sr): sr.visible = false
			if _gm.mecha._robo_anim != null:
				_gm.mecha._robo_anim.speed_scale = 1.0
		_gm._apply_cli_preset(pr)


func _process(delta: float) -> bool:
	if _phase < 0:
		_frames += 1
		if _frames >= 2:
			_start_phase(0)
		return false
	if _phase >= _presets.size():
		return true
	_frames += 1
	if _frames == 10 and _phase == 0:
		_forensic_scene_audit()
	if _frames > _warmup and _frames <= _warmup + _sample:
		_dts.append(delta)
		_dc_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		_prim_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		_obj_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		_proc_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		_phys_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	if _frames >= _warmup + _sample:
		var pr: String = _presets[_phase]
		var sum_dt := 0.0
		for d in _dts: sum_dt += d
		var n_f := maxf(1.0, float(_dts.size()))
		var avg_ms := (sum_dt / n_f) * 1000.0
		var avg_fps := 1000.0 / maxf(avg_ms, 0.001)
		_dts.sort()
		var p99_idx := mini(_dts.size() - 1, int(floor(float(_dts.size()) * 0.96)))
		var low1_ms := _dts[p99_idx] * 1000.0
		var avg_dc := int(round(float(_dc_sum) / n_f))
		var avg_pr := int(round(float(_prim_sum) / n_f))
		var avg_ob := int(round(float(_obj_sum) / n_f))
		var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		var tex_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / (1024.0 * 1024.0)
		var proc_ms := _proc_sum / n_f
		var phys_ms := _phys_sum / n_f
		_results[pr] = {
			"fps": snappedf(avg_fps, 0.1),
			"ms": snappedf(avg_ms, 0.02),
			"p96_ms": snappedf(low1_ms, 0.02),
			"cpu_proc_ms": snappedf(proc_ms, 0.02),
			"cpu_phys_ms": snappedf(phys_ms, 0.02),
			"draw_calls": avg_dc,
			"primitives": avg_pr,
			"objects": avg_ob,
			"vram_mb": snappedf(vram_mb, 0.1),
			"tex_vram_mb": snappedf(tex_mb, 0.1),
		}
		print("BENCH[%s | %-21s] FPS=%5.1f | %5.2fms (p96=%5.2f) | cpu=%.2f+%.2fms | dc=%4d | tris=%7d | objs=%4d | VRAM=%5.1fMB(TEX=%4.1fMB)" % [
			_tag, pr, avg_fps, avg_ms, low1_ms, proc_ms, phys_ms, avg_dc, avg_pr, avg_ob, vram_mb, tex_mb
		])
		var img := root.get_texture().get_image()
		if img != null:
			img.save_png("work/pass8_%s_%s.png" % [_tag, pr])
		_start_phase(_phase + 1)
	return false
