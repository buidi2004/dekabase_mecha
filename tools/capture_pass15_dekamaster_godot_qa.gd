extends SceneTree
## Stage 5 Final Live Godot 4.8 Forward+ Vulkan Verification (Front Hero + Live Sword Combat + F1 Atrium + Seated Cockpit Pilot!)

var _gm: Node
var _cam: Camera3D
var _step := -1
var _wait := 0
var _out_dir := "res://renders/dekamaster/godot_pass15_live"

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var packed := load("res://scenes/main_gameplay_sandbox.tscn") as PackedScene
	_gm = packed.instantiate()
	root.add_child(_gm)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 3000.0
	root.add_child(_cam)

func _setup_step(s: int) -> void:
	_step = s
	_wait = 0
	var player: Node3D = _gm.player
	var mecha: Node3D = _gm.mecha
	if s == 0:
		# 1. Hub Plaza FRONT 3/4 Hero Close-Up (Player faces -Z -> camera at -Z front-3/4!)
		_gm._apply_cli_preset("hq_hub_front")
		player.global_position = Vector3(-1.5, 0.05, -24.0)
		player.rotation.y = 0.0
		player.set_first_person(false)
		if _gm.hud: _gm.hud.visible = false
		var p := player.global_position
		_cam.current = true
		_cam.look_at_from_position(p + Vector3(-0.95, 1.32, -2.05), p + Vector3(0.0, 1.04, 0.0), Vector3.UP)
	elif s == 1:
		# 2. Live D-Sword Vega Combat Pose (Freeze controller & play Sword_Slash_Combo apex live!)
		_gm._apply_cli_preset("hq_hub_front")
		player.global_position = Vector3(-1.5, 0.05, -24.0)
		player.rotation.y = 0.0
		player.set_first_person(false)
		player.set_physics_process(false)
		player.set_process(false)
		var ap: AnimationPlayer = GlbLoaderUtil.find_animation_player(player)
		if ap != null and ap.has_animation("AN_DekaMaster_Sword_Slash_Combo"):
			ap.play("AN_DekaMaster_Sword_Slash_Combo")
			ap.seek(0.46, true)
			ap.pause()
		var p := player.global_position
		_cam.current = true
		_cam.look_at_from_position(p + Vector3(1.15, 1.38, -2.20), p + Vector3(0.0, 1.02, -0.10), Vector3.UP)
	elif s == 2:
		# 3. Inside DekaBase HQ F1 Atrium Lobby (FRONT 3/4 Hero Bust + S.P.D. Atrium!)
		player.set_physics_process(true)
		player.set_process(true)
		_gm._apply_cli_preset("hq_f1_lobby")
		var ap: AnimationPlayer = GlbLoaderUtil.find_animation_player(player)
		if ap != null and ap.has_animation("AN_DekaMaster_Idle_Stand"):
			ap.play("AN_DekaMaster_Idle_Stand")
		player.rotation.y = deg_to_rad(155.0) # Face toward camera inside Atrium!
		var p := player.global_position
		_cam.current = true
		_cam.look_at_from_position(p + Vector3(-1.10, 1.38, 2.15), p + Vector3(0.0, 1.06, 0.0), Vector3.UP)
	elif s == 3:
		# 4. Seated Inside F5 Cockpit Captain Chair (Real Mecha Pilot Commander!)
		_gm._apply_mode(true, false, true)
		mecha.set_form(DekaBaseMechaController.Form.HQ, true)
		if _gm.hud: _gm.hud.visible = false
		var cmd: Node3D = null
		for nm in ["_commander", "commander", "bridge"]:
			var v = mecha.get(nm)
			if v != null and nm != "bridge":
				cmd = v
				break
		if cmd == null and mecha.bridge != null:
			# Inspect bridge commander child
			for c in mecha.bridge.get_children():
				if "Commander" in c.name or "DekaMaster" in c.name:
					cmd = c
					break
		if cmd != null:
			var cp := cmd.global_position
			var fwd := -cmd.global_transform.basis.z
			var right := cmd.global_transform.basis.x
			_cam.current = true
			_cam.look_at_from_position(cp + fwd * 1.45 + right * 0.90 + Vector3(0.0, 1.42, 0.0), cp + Vector3(0.0, 0.96, 0.0), Vector3.UP)
			print("CAPTURED_COCKPIT_CMD=", cmd.name, " pos=", cp)
		else:
			# Fallback: position camera right in front of Captain Chair in bridge!
			var sp: Vector3 = mecha.bridge.get_chair_stand_world_pos()
			_cam.current = true
			_cam.look_at_from_position(sp + Vector3(0.95, 1.42, -1.35), sp + Vector3(0.0, 0.95, 0.35), Vector3.UP)
			print("CAPTURED_BRIDGE_FALLBACK pos=", sp)
	else:
		print("PASS15_GODOT_FRONT_CAPTURE_DONE")
		quit(0)

func _process(_delta: float) -> bool:
	_wait += 1
	if _step == -1:
		if _wait >= 4:
			_setup_step(0)
		return false
	if _wait == 12:
		var names := ["01_hub_hero_front.png", "02_sword_combat_front.png", "03_f1_atrium_front.png", "04_f5_cockpit_front.png"]
		var img := root.get_texture().get_image()
		var fp := ProjectSettings.globalize_path(_out_dir + "/" + names[_step])
		img.save_png(fp)
		print("CAPTURED_LIVE -> ", fp)
		_setup_step(_step + 1)
	return false
