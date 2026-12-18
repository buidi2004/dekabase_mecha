extends SceneTree
## Pass 7 Full Gameplay Sandbox GPU Profiler + VRAM Texture Audit + Zero-Loss Capture (Godot 4.8 Vulkan GTX 1650).

var _gm: Node
var _phase := 0
var _frames := 0
var _warmup := 25
var _sample := 60
var _dt_sum := 0.0
var _dc_sum := 0
var _prim_sum := 0
var _obj_sum := 0
var _presets := ["hq_hub_front", "hq_rear_gate", "hq_f1_lobby", "hq_f3_elevator", "hq_f4_atrium"]
var _results := {}


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	_gm = packed.instantiate()
	root.add_child(_gm)
	_start_phase(0)


func _audit_textures() -> void:
	var seen := {}
	var compressed := 0
	var uncompressed := 0
	var uncomp_mb := 0.0
	var uncomp_orm_mb := 0.0
	var stack: Array[Node] = [_gm]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and n.mesh != null:
			var mi := n as MeshInstance3D
			for si in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(si)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					for pair in [[sm.albedo_texture, "alb"], [sm.normal_texture, "nrm"], [sm.roughness_texture, "orm"], [sm.metallic_texture, "orm"], [sm.ao_texture, "orm"], [sm.emission_texture, "emi"]]:
						var t: Texture2D = pair[0]
						if t == null:
							continue
						var rid_id := t.get_rid().get_id()
						if seen.has(rid_id):
							continue
						seen[rid_id] = true
						var img := t.get_image()
						if img == null:
							continue
						if img.is_compressed():
							compressed += 1
						else:
							uncompressed += 1
							var mb := float(img.get_data().size()) / (1024.0 * 1024.0)
							uncomp_mb += mb
							if pair[1] == "orm":
								uncomp_orm_mb += mb
		for c in n.get_children():
			stack.append(c)
	print("SANDBOX_TEX_SUMMARY: unique=%d | compressed=%d | uncompressed=%d (raw=%.1f MB, orm_raw=%.1f MB)" % [
		seen.size(), compressed, uncompressed, uncomp_mb, uncomp_orm_mb
	])


func _start_phase(idx: int) -> void:
	_phase = idx
	_frames = 0
	_dt_sum = 0.0
	_dc_sum = 0
	_prim_sum = 0
	_obj_sum = 0
	if _phase >= _presets.size():
		_audit_textures()
		print("\n=== SANDBOX_BENCHMARK_JSON ===")
		print(JSON.stringify(_results))
		quit(0)
		return
	var pr: String = _presets[_phase]
	if _gm != null and _gm.has_method("_apply_cli_preset"):
		_gm.call_deferred("_apply_cli_preset", pr)


func _process(delta: float) -> bool:
	if _phase >= _presets.size():
		return true
	_frames += 1
	if _frames == 2 and _gm != null and _gm.has_method("_apply_cli_preset"):
		_gm._apply_cli_preset(_presets[_phase])
	if _frames > _warmup and _frames <= _warmup + _sample:
		_dt_sum += delta
		_dc_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		_prim_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		_obj_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	if _frames >= _warmup + _sample:
		var pr: String = _presets[_phase]
		var avg_ms := (_dt_sum / float(_sample)) * 1000.0
		var avg_fps := 1000.0 / maxf(avg_ms, 0.001)
		var avg_dc := int(round(float(_dc_sum) / float(_sample)))
		var avg_pr := int(round(float(_prim_sum) / float(_sample)))
		var avg_ob := int(round(float(_obj_sum) / float(_sample)))
		var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		var tex_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / (1024.0 * 1024.0)
		_results[pr] = {
			"fps": snappedf(avg_fps, 0.1),
			"ms": snappedf(avg_ms, 0.01),
			"draw_calls": avg_dc,
			"primitives": avg_pr,
			"objects": avg_ob,
			"vram_mb": snappedf(vram_mb, 0.1),
			"tex_vram_mb": snappedf(tex_mb, 0.1),
		}
		print("SANDBOX [%14s] FPS=%5.1f | %5.2f ms | draw_calls=%4d | tris=%7d | objs=%4d | VRAM=%5.1f MB (TEX=%5.1f MB)" % [
			pr, avg_fps, avg_ms, avg_dc, avg_pr, avg_ob, vram_mb, tex_mb
		])
		if pr == "hq_f1_lobby" or pr == "hq_f3_elevator":
			var img := root.get_texture().get_image()
			if img != null:
				img.save_png("work/pass7_sandbox_%s.png" % pr)
		_start_phase(_phase + 1)
	return false
