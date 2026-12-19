extends SceneTree
## Stage 5 Live Godot 4.x Forward+ Vulkan Verification for DekaBase Robo v5 (Chest & 2 Legs DX Overhaul)

var _gm: Node
var _cam: Camera3D
var _step := -1
var _wait := 0
var _out_dir := "res://renders/v5_dx_godot_qa"

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	_gm = packed.instantiate()
	root.add_child(_gm)
	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.far = 3000.0
	root.add_child(_cam)

func _setup_step(s: int) -> void:
	_step = s
	_wait = 0
	var mecha: Node3D = _gm.mecha
	if _gm.hud:
		_gm.hud.visible = false
	var p: Vector3 = mecha.global_position
	var fwd: Vector3 = -mecha.global_transform.basis.z
	var right: Vector3 = mecha.global_transform.basis.x
	var up := Vector3.UP

	if s == 0:
		mecha.set_form(DekaBaseMechaController.Form.ROBO, true)
		_cam.current = true
		_cam.look_at_from_position(p + fwd * 145.0 + up * 46.0, p + up * 44.5, up)
	elif s == 1:
		_cam.current = true
		_cam.look_at_from_position(p + fwd * 118.0 + right * 82.0 + up * 56.0, p + up * 44.0, up)
	elif s == 2:
		_cam.fov = 44.0
		_cam.current = true
		_cam.look_at_from_position(p + right * 124.0 + fwd * 14.0 + up * 44.0, p + up * 44.0, up)
	elif s == 3:
		_cam.fov = 38.0
		_cam.current = true
		_cam.look_at_from_position(p + fwd * 76.0 + right * 48.0 + up * 36.0, p + fwd * 10.0 + up * 34.0, up)
	elif s == 4:
		# Trigger Volcanic Buster Open pose & unhide sculpted plasma cannon core just as live gameplay does!
		mecha._volcanic_firing = true
		if mecha._robo_volc_core != null:
			mecha._robo_volc_core.visible = true
		var ap: AnimationPlayer = mecha._robo_anim if ("_robo_anim" in mecha) else GlbLoaderUtil.find_animation_player(mecha)
		if ap != null:
			if ap.has_animation("AN_DekaBase_VolcanicBuster"):
				ap.play("AN_DekaBase_VolcanicBuster")
				ap.seek(1.40, true)
				ap.pause()
			elif ap.has_animation("Anim_Volcanic_Open"):
				ap.play("Anim_Volcanic_Open")
				ap.seek(ap.current_animation_length, true)
				ap.pause()
		_cam.fov = 38.0
		_cam.current = true
		_cam.look_at_from_position(p + fwd * 76.0 + right * 34.0 + up * 64.0, p + fwd * 14.0 + up * 62.0, up)
	else:
		print("V5_DX_GODOT_CAPTURE_DONE")
		quit(0)

func _process(_delta: float) -> bool:
	_wait += 1
	if _step == -1:
		if _wait >= 6:
			_setup_step(0)
		return false
	if _wait == 14:
		var names := [
			"01_godot_robo_front.png",
			"02_godot_robo_34.png",
			"03_godot_robo_side.png",
			"04_godot_robo_chest_legs_close.png",
			"05_godot_robo_volcanic_open.png",
		]
		var img := root.get_texture().get_image()
		var fp := ProjectSettings.globalize_path(_out_dir + "/" + names[_step])
		img.save_png(fp)
		print("CAPTURED_V5_GODOT -> ", fp)
		_setup_step(_step + 1)
	return false
