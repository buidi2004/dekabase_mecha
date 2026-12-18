extends SceneTree
## Real-Time GPU Performance Profiler for DekaBase HQ Interior (Godot 4.8 Forward+ Vulkan on GTX 1650).
## Measures Draw Calls, Rendered Primitives, Scene Objects, VRAM (MB), and average FPS / Frame Time (ms)
## across 4 real gameplay zones: Exterior Rear Gate, F1 Atrium, F3 DekaRoom, and F4 Lounge.

var _viewer: Node
var _phase := 0
var _frames := 0
var _warmup := 25
var _sample := 60
var _dt_sum := 0.0
var _dc_sum := 0
var _prim_sum := 0
var _obj_sum := 0
var _checkpoints := ["rear_door", "f1_lobby", "f3_dekaroom", "f4_lounge"]
var _results := {}


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var packed := load("res://scenes/dekabase_viewer.tscn") as PackedScene
	_viewer = packed.instantiate()
	root.add_child(_viewer)
	_start_phase(0)


func _start_phase(idx: int) -> void:
	_phase = idx
	_frames = 0
	_dt_sum = 0.0
	_dc_sum = 0
	_prim_sum = 0
	_obj_sum = 0
	if _phase >= _checkpoints.size():
		print("\n=== PERF_BENCHMARK_JSON ===")
		print(JSON.stringify(_results))
		quit(0)
		return
	var cp: String = _checkpoints[_phase]
	var cmd: Variant = _viewer.get("_commander")
	if cmd != null and cmd.has_method("teleport_to_checkpoint"):
		cmd.teleport_to_checkpoint(cp)
	else:
		# Wait a frame if _ready hasn't populated _commander yet
		call_deferred("_retry_tp", cp)


func _retry_tp(cp: String) -> void:
	var cmd: Variant = _viewer.get("_commander")
	if cmd != null and cmd.has_method("teleport_to_checkpoint"):
		cmd.teleport_to_checkpoint(cp)


func _process(delta: float) -> bool:
	if _phase >= _checkpoints.size():
		return true
	_frames += 1
	if _frames == 2:
		_retry_tp(_checkpoints[_phase])
	if _frames > _warmup and _frames <= _warmup + _sample:
		_dt_sum += delta
		_dc_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		_prim_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		_obj_sum += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	if _frames >= _warmup + _sample:
		var cp: String = _checkpoints[_phase]
		var avg_ms := (_dt_sum / float(_sample)) * 1000.0
		var avg_fps := 1000.0 / maxf(avg_ms, 0.001)
		var avg_dc := int(round(float(_dc_sum) / float(_sample)))
		var avg_pr := int(round(float(_prim_sum) / float(_sample)))
		var avg_ob := int(round(float(_obj_sum) / float(_sample)))
		var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		var tex_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / (1024.0 * 1024.0)
		_results[cp] = {
			"fps": snappedf(avg_fps, 0.1),
			"ms": snappedf(avg_ms, 0.01),
			"draw_calls": avg_dc,
			"primitives": avg_pr,
			"objects": avg_ob,
			"vram_mb": snappedf(vram_mb, 0.1),
			"tex_vram_mb": snappedf(tex_mb, 0.1),
		}
		print("PERF [%12s] FPS=%5.1f | %5.2f ms | draw_calls=%4d | tris=%7d | objs=%4d | VRAM=%5.1f MB (TEX=%5.1f MB)" % [
			cp, avg_fps, avg_ms, avg_dc, avg_pr, avg_ob, vram_mb, tex_mb
		])
		if cp == "f1_lobby" or cp == "f3_dekaroom":
			var img := root.get_texture().get_image()
			if img != null:
				img.save_png("work/pass7_viewer_%s.png" % cp)
		_start_phase(_phase + 1)
	return false
