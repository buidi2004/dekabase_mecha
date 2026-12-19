extends SceneTree
## Phase 0 baseline capture: 8 canonical 1920x1080 shots (Appendix C of the lighting optimization plan).
## Each shot instantiates a fresh main_gameplay_sandbox.tscn with `_cli_preset` pre-set, so framing/lighting/state
## matches the single-shot CLI path with zero cross-shot contamination.
## Usage (from project root or snapshot):
##   godot --path <proj> --screen 1 --fullscreen --resolution 1920x1080 --script tools/capture_gfx_pass0_shots.gd -- --out-dir=<abs dir> --manifest=<abs json> [--warmup=24]

const SHOTS := [
	{"id": "01", "name": "hub_noon_hero", "preset": "hq_hub_front", "label": "Hub — trưa, 3/4 hero"},
	{"id": "02", "name": "hub_sunset", "preset": "map_sunset_golden", "label": "Hub — hoàng hôn"},
	{"id": "03", "name": "hub_night", "preset": "map_night_alert", "label": "Hub — đêm (night alert)"},
	{"id": "04", "name": "hq_f1_atrium", "preset": "hq_f1_lobby", "label": "HQ F1 atrium/lobby"},
	{"id": "05", "name": "hq_f4_atrium", "preset": "hq_f4_atrium", "label": "HQ F4 atrium"},
	{"id": "06", "name": "cockpit", "preset": "dekared_cockpit", "label": "Cockpit (DekaRed 1P)"},
	{"id": "07", "name": "b1_hangar", "preset": "hq_b1_vault_hangar", "label": "B1 hangar (5 xe)"},
	{"id": "08", "name": "titan_88m_vs_hero", "preset": "dekaranger_scale_45m_88m", "label": "Titan 88 m vs hero 45 m"},
]

var _out_dir := "renders/gfx_audit/pass0"
var _manifest_path := "work/gfx_pass0_shots_meta.json"
var _warmup := 24
var _shots_meta: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out-dir="):
			_out_dir = a.trim_prefix("--out-dir=")
		elif a.begins_with("--manifest="):
			_manifest_path = a.trim_prefix("--manifest=")
		elif a.begins_with("--warmup="):
			_warmup = maxi(4, int(a.trim_prefix("--warmup=")))
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var manifest_abs := _manifest_path
	if not manifest_abs.begins_with("/"):
		manifest_abs = ProjectSettings.globalize_path("res://" + manifest_abs)
	DirAccess.make_dir_recursive_absolute(manifest_abs.get_base_dir())
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	if packed == null:
		push_error("PASS0_CAPTURE_FAILED: cannot load main_gameplay_sandbox.tscn")
		quit(1)
		return
	await process_frame
	for shot in SHOTS:
		var preset: String = String(shot["preset"])
		var t0 := Time.get_ticks_msec()
		var gm: Node = packed.instantiate()
		gm.set("_cli_preset", preset)
		gm.set("_cli_shot_path", "")
		root.add_child(gm)
		for _i in range(_warmup):
			await process_frame
		# Canonical shot must be clean gameplay: close any modal accidentally left/toggled open (e.g. stray [M] input).
		var hud_node = gm.get("hud")
		if hud_node != null:
			var closed_modal := false
			if hud_node.has_method("is_tactical_map_open") and hud_node.is_tactical_map_open():
				hud_node.set_tactical_map_open(false)
				closed_modal = true
			if hud_node.has_method("is_settings_open") and hud_node.is_settings_open():
				hud_node.set_settings_open(false)
				closed_modal = true
			if hud_node.has_method("is_controls_help_open") and hud_node.is_controls_help_open():
				hud_node.set_controls_help_open(false)
				closed_modal = true
			if hud_node.has_method("is_qa_panel_open") and hud_node.is_qa_panel_open():
				hud_node.set_qa_panel_open(false)
				closed_modal = true
			if closed_modal:
				print("PASS0_MODAL_CLOSED: preset=%s" % preset)
				await process_frame
		var img := root.get_texture().get_image()
		if img == null:
			push_error("PASS0_CAPTURE_FAILED: null image for " + preset)
			quit(2)
			return
		var out_path := _out_dir.path_join("%s_%s.png" % [String(shot["id"]), String(shot["name"])])
		var err := img.save_png(out_path)
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		var elapsed_ms := Time.get_ticks_msec() - t0
		_shots_meta.append({
			"id": shot["id"],
			"name": shot["name"],
			"label": shot["label"],
			"preset": preset,
			"file": out_path,
			"width": img.get_width(),
			"height": img.get_height(),
			"save_err": err,
			"warmup_frames": _warmup,
			"draw_calls": draws,
			"primitives": prims,
			"vram_mb": snappedf(vram_mb, 0.1),
			"load_plus_warmup_ms": elapsed_ms,
		})
		print("PASS0_SHOT_SAVED: %s (err=%d, preset=%s, %dx%d, draws=%d, prims=%d, vram=%.1fMB, setup_ms=%d)" % [
			out_path, err, preset, img.get_width(), img.get_height(), draws, prims, vram_mb, elapsed_ms
		])
		if gm.is_inside_tree():
			gm.queue_free()
		await process_frame
		await process_frame
	var out := {
		"godot": str(Engine.get_version_info().get("string", "")),
		"warmup_frames": _warmup,
		"shots": _shots_meta,
	}
	var mf := FileAccess.open(manifest_abs, FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify(out, "  "))
		mf.close()
	print("PASS0_CAPTURE_DONE: shots=%d manifest=%s" % [_shots_meta.size(), manifest_abs])
	quit(0)
