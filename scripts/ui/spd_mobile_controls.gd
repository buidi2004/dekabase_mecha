class_name SpdMobileControls
extends Control
## Dedicated multi-touch Android/Mobile controls overlay for DekaBase SPD.
## Independent touch-index tracking for: left virtual analog joystick (+auto-sprint ring),
## open-screen camera drag, context-aware right-hand thumb action arc, and compact top quick bar.

signal action_triggered(action_id: String)
signal guard_held_changed(held: bool)
signal camera_dragged(relative: Vector2)
signal pinch_zoomed(delta: float)

const SPD_GOLD := Color(0.973, 0.816, 0.275, 1.0)
const SPD_GOLD_SOFT := Color(0.973, 0.816, 0.275, 0.34)
const SPD_CRIMSON := Color(0.91, 0.16, 0.22, 1.0)
const SPD_CYAN := Color(0.24, 0.84, 1.0, 1.0)
const SPD_EMERALD := Color(0.24, 0.90, 0.56, 1.0)
const INK_BG := Color(0.035, 0.045, 0.068, 0.62)
const INK_BG_PRESS := Color(0.14, 0.18, 0.26, 0.88)
const INK_IVORY := Color(0.96, 0.97, 0.99, 1.0)
const INK_SILVER := Color(0.76, 0.81, 0.88, 0.90)
const JOY_DEADZONE := 0.16
const JOY_SPRINT_RADIUS := 0.90

var active_enabled := false
var is_modal_blocked := false
var allow_hub_orbit := false

var _mode_key := ""
var _joy_touch_id := -1
var _joy_center := Vector2.ZERO
var _joy_radius := 76.0
var _joy_vec := Vector2.ZERO
var _joy_base_pos := Vector2(124.0, 0.0)
var _joy_auto_sprint := false
var _joy_shift_held := false

var _cam_touches: Dictionary = {} # touch_index -> Vector2
var _cam_last_pinch_dist := -1.0

var _held_vkeys: Dictionary = {} # touch_index -> keycode
var _held_guard_touches: Dictionary = {} # touch_index -> true

var _arc_buttons: Array[Dictionary] = []
var _quick_bar: HBoxContainer
var _quick_btns: Array[Button] = []
var _more_drawer: PanelContainer
var _more_btn: Button
var _joy_draw_ctrl: _JoystickCanvas
var _right_anchor: Control
var _safe_left := 16.0
var _safe_right := 16.0
var _safe_top := 8.0
var _safe_bottom := 12.0


class _JoystickCanvas extends Control:
	var owner_ctrl: SpdMobileControls

	func _draw() -> void:
		if owner_ctrl == null:
			return
		var c := size * 0.5
		var r := owner_ctrl._joy_radius
		var active := owner_ctrl._joy_touch_id >= 0
		var sprinting := owner_ctrl._joy_auto_sprint and active

		# Outer sprint ring
		draw_arc(c, r, 0.0, TAU, 48, SPD_GOLD if sprinting else Color(0.85, 0.90, 0.98, 0.28 if not active else 0.62), 2.5 if not sprinting else 3.5, true)
		draw_circle(c, r - 2.0, Color(0.03, 0.04, 0.06, 0.34 if not active else 0.48))
		# Inner deadzone guide
		draw_arc(c, r * JOY_DEADZONE, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.14), 1.0, true)
		# Cardinal ticks (N/E/S/W)
		for i in 4:
			var ang := float(i) * PI * 0.5
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(c + dir * (r - 12.0), c + dir * (r - 4.0), Color(0.97, 0.82, 0.28, 0.55), 2.0, true)

		# Responsive thumb knob
		var knob_pos := c + owner_ctrl._joy_vec * (r * 0.72)
		var knob_r := 30.0
		draw_circle(knob_pos + Vector2(0.0, 2.0), knob_r, Color(0.0, 0.0, 0.0, 0.35))
		draw_circle(knob_pos, knob_r, Color(0.18, 0.22, 0.30, 0.86) if active else Color(0.08, 0.10, 0.14, 0.72))
		draw_arc(knob_pos, knob_r, 0.0, TAU, 32, SPD_GOLD if active else Color(0.75, 0.82, 0.92, 0.55), 2.5, true)
		if sprinting:
			var font := GlbLoaderUtil.get_font(true)
			draw_string(font, c + Vector2(-24.0, -r - 8.0), "CHẠY!", HORIZONTAL_ALIGNMENT_CENTER, 48.0, 12, SPD_GOLD)


class _RoundActionButton extends Control:
	signal pressed_touch(touch_id: int)
	signal released_touch(touch_id: int)

	var label_txt := ""
	var sub_txt := ""
	var accent := SPD_GOLD
	var fill_ratio := 1.0
	var is_ready := true
	var is_active := false
	var is_primary := false
	var _pressed_id := -1
	var _pulse_t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func set_spec(lbl: String, sub: String, acc: Color, primary: bool = false) -> void:
		var changed := (label_txt != lbl) or (sub_txt != sub) or (accent != acc) or (is_primary != primary)
		label_txt = lbl
		sub_txt = sub
		accent = acc
		is_primary = primary
		if changed:
			queue_redraw()

	func set_state(ready_v: bool, fill_v: float, active_v: bool) -> void:
		var f := clampf(fill_v, 0.0, 1.0)
		if is_ready != ready_v or absf(fill_ratio - f) > 0.02 or is_active != active_v:
			is_ready = ready_v
			fill_ratio = f
			is_active = active_v
			queue_redraw()

	func is_down() -> bool:
		return _pressed_id >= 0

	func force_release() -> void:
		if _pressed_id >= 0:
			var tid := _pressed_id
			_pressed_id = -1
			queue_redraw()
			released_touch.emit(tid)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var te := event as InputEventScreenTouch
			if te.pressed:
				if _pressed_id < 0:
					_pressed_id = te.index
					queue_redraw()
					pressed_touch.emit(te.index)
					accept_event()
			elif te.index == _pressed_id:
				_pressed_id = -1
				queue_redraw()
				released_touch.emit(te.index)
				accept_event()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed and _pressed_id < 0:
					_pressed_id = 999
					queue_redraw()
					pressed_touch.emit(999)
					accept_event()
				elif not mb.pressed and _pressed_id == 999:
					_pressed_id = -1
					queue_redraw()
					released_touch.emit(999)
					accept_event()

	func _process(delta: float) -> void:
		if is_active or (is_primary and is_ready):
			_pulse_t += delta * 5.0
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		var down := _pressed_id >= 0
		var bg := INK_BG_PRESS if down else (Color(0.08, 0.11, 0.16, 0.78) if is_active else INK_BG)
		if not is_ready:
			bg = Color(0.02, 0.025, 0.04, 0.56)

		# Shadow
		draw_circle(c + Vector2(0.0, 2.5), r, Color(0.0, 0.0, 0.0, 0.42))
		# Body
		draw_circle(c, r, bg)
		# Cooldown arc
		if fill_ratio < 0.995:
			draw_arc(c, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * fill_ratio, 36, accent, 3.5, true)
		else:
			var ring_col := accent if (is_ready or is_active) else Color(0.42, 0.48, 0.58, 0.45)
			if is_active or (down and is_ready):
				ring_col = ring_col.lightened(0.28)
			var w := 3.5 if (is_primary or down or is_active) else 2.2
			draw_arc(c, r - 1.5, 0.0, TAU, 36, ring_col, w, true)
			if is_active:
				var pa := 0.25 + 0.25 * sin(_pulse_t)
				draw_arc(c, r + 2.0, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, pa), 2.0, true)

		var font := GlbLoaderUtil.get_font(true)
		var main_sz := 16 if is_primary else 12
		var txt_col := INK_IVORY if is_ready else Color(0.62, 0.68, 0.76, 0.85)
		var y_main := c.y + (2.0 if sub_txt == "" else -2.0)
		draw_string(font, Vector2(0.0, y_main + 4.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, main_sz, txt_col)
		if sub_txt != "":
			var sub_col := accent if is_ready else INK_SILVER
			draw_string(font, Vector2(0.0, c.y + (19.0 if is_primary else 15.0)), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 10 if not is_primary else 11, sub_col)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	get_viewport().size_changed.connect(_apply_safe_layout)
	_apply_safe_layout()
	visible = active_enabled


func set_mobile_enabled(enabled: bool) -> void:
	active_enabled = enabled
	visible = enabled
	if not enabled:
		release_all_touches()
	_apply_safe_layout()


func release_all_touches() -> void:
	_joy_touch_id = -1
	_joy_vec = Vector2.ZERO
	_joy_auto_sprint = false
	if _joy_shift_held:
		_joy_shift_held = false
		SpdHud.set_vkey_held(KEY_SHIFT, false)
	for kc in [KEY_W, KEY_A, KEY_S, KEY_D]:
		SpdHud.set_vkey_held(kc, false)
	for kc in _held_vkeys.values():
		SpdHud.set_vkey_held(int(kc), false)
	_held_vkeys.clear()
	if not _held_guard_touches.is_empty():
		_held_guard_touches.clear()
		guard_held_changed.emit(false)
	_cam_touches.clear()
	_cam_last_pinch_dist = -1.0
	for entry in _arc_buttons:
		var btn: _RoundActionButton = entry["btn"]
		if btn != null:
			btn.force_release()
	if _joy_draw_ctrl != null:
		_joy_draw_ctrl.queue_redraw()


func _build_ui() -> void:
	# Left virtual joystick canvas
	_joy_draw_ctrl = _JoystickCanvas.new()
	_joy_draw_ctrl.owner_ctrl = self
	_joy_draw_ctrl.custom_minimum_size = Vector2(188.0, 188.0)
	_joy_draw_ctrl.size = Vector2(188.0, 188.0)
	_joy_draw_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_joy_draw_ctrl)

	# Right thumb arc anchor (bottom-right)
	_right_anchor = Control.new()
	_right_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_right_anchor)

	# 8 Action slots positioned ergonomically around right thumb
	# 0: Primary (big bottom-right)
	# 1: Guard/Secondary (left of primary)
	# 2: Skill Q (upper-left of primary)
	# 3: Skill F (above primary)
	# 4: Jump / Special / Skill U (far left-lower)
	# 5: Ultimate X / R (upper-right)
	# 6: Utility A (small pill above left arc — e.g. J / T / Detach)
	# 7: Utility B (small pill above right arc — e.g. K / G / 5 Bay)
	var layout_defs := [
		{"pos": Vector2(-114, -114), "sz": Vector2(92, 92), "primary": true},   # 0 Primary
		{"pos": Vector2(-202, -92),  "sz": Vector2(70, 70), "primary": false},  # 1 Guard / RMB
		{"pos": Vector2(-190, -172), "sz": Vector2(68, 68), "primary": false},  # 2 Q
		{"pos": Vector2(-108, -198), "sz": Vector2(68, 68), "primary": false},  # 3 F
		{"pos": Vector2(-276, -86),  "sz": Vector2(62, 62), "primary": false},  # 4 Space / U
		{"pos": Vector2(-24,  -204), "sz": Vector2(72, 72), "primary": false},  # 5 Ult (shifted in layout)
		{"pos": Vector2(-264, -162), "sz": Vector2(58, 58), "primary": false},  # 6 Util A
		{"pos": Vector2(-102, -272), "sz": Vector2(58, 58), "primary": false},  # 7 Util B
	]
	layout_defs[5]["pos"] = Vector2(-84, -206) # keep inside viewport!
	layout_defs[3]["pos"] = Vector2(-158, -238)
	layout_defs[7]["pos"] = Vector2(-82, -280)

	for i in layout_defs.size():
		var d: Dictionary = layout_defs[i]
		var btn := _RoundActionButton.new()
		btn.size = d["sz"]
		btn.position = d["pos"]
		btn.is_primary = bool(d["primary"])
		btn.set_spec("OK", "", SPD_GOLD, btn.is_primary)
		var slot_i := i
		btn.pressed_touch.connect(func(tid: int): _on_arc_btn_down(slot_i, tid))
		btn.released_touch.connect(func(tid: int): _on_arc_btn_up(slot_i, tid))
		_right_anchor.add_child(btn)
		_arc_buttons.append({
			"btn": btn,
			"kind": "action", # "action" | "guard" | "vkey"
			"action": "",
			"vkey": 0,
		})

	# Compact Top-Center Quick Bar (touch >=42px tall, concise labels)
	_quick_bar = HBoxContainer.new()
	_quick_bar.add_theme_constant_override("separation", 5)
	_quick_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_quick_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quick_bar)

	var qdefs := [
		["HQ", "form_switch_0"],
		["CRW", "form_switch_1"],
		["88M", "form_switch_2"],
		["45M", "pilot_dekaranger_45m"],
		["5XE", "toggle_5bay_hangar"],
		["1P", "toggle_cam"],
		["CAM", "toggle_cockpit_cam"],
		["⋯", "__toggle_more__"],
		["MAP", "toggle_map"],
		["NV", "open_role_hub"],
		["⚙", "toggle_settings"],
	]
	for qd in qdefs:
		var b := Button.new()
		b.text = str(qd[0])
		b.custom_minimum_size = Vector2(46.0 if qd[0] != "⚙" and qd[0] != "⋯" else 42.0, 42.0)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
		b.add_theme_font_size_override("font_size", 12)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.035, 0.045, 0.068, 0.72)
		st.border_color = Color(0.75, 0.82, 0.92, 0.42)
		st.set_border_width_all(1)
		st.set_corner_radius_all(8)
		st.content_margin_left = 6; st.content_margin_right = 6
		var st_p := st.duplicate() as StyleBoxFlat
		st_p.bg_color = Color(0.18, 0.22, 0.30, 0.92)
		st_p.border_color = SPD_GOLD
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", st_p)
		b.add_theme_color_override("font_color", INK_IVORY)
		var aid := str(qd[1])
		if aid == "__toggle_more__":
			_more_btn = b
			b.pressed.connect(_toggle_more_drawer)
		else:
			b.pressed.connect(func():
				if _more_drawer != null:
					_more_drawer.visible = false
				action_triggered.emit(aid)
			)
		_quick_bar.add_child(b)
		_quick_btns.append(b)

	# Collapsible PC-parity drawer (camera angles, combat tools, environment, audio, boss/wave)
	_more_drawer = PanelContainer.new()
	_more_drawer.visible = false
	_more_drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dst := StyleBoxFlat.new()
	dst.bg_color = Color(0.03, 0.04, 0.065, 0.88)
	dst.border_color = SPD_GOLD_SOFT
	dst.set_border_width_all(1)
	dst.set_corner_radius_all(10)
	dst.content_margin_left = 8; dst.content_margin_right = 8
	dst.content_margin_top = 8; dst.content_margin_bottom = 8
	_more_drawer.add_theme_stylebox_override("panel", dst)
	var dgrid := GridContainer.new()
	dgrid.columns = 4
	dgrid.add_theme_constant_override("h_separation", 6)
	dgrid.add_theme_constant_override("v_separation", 6)
	_more_drawer.add_child(dgrid)
	var more_defs := [
		["LÊN/XUỐNG E", "hq_interact"],
		["TÁCH/GATTAI", "toggle_gattai_split"],
		["5 XE BAY", "toggle_5bay_hangar"],
		["ĐỔI V.KHÍ", "toggle_weapon"],
		["PHÁN XỬ J", "trigger_judgement"],
		["QUÁI F7", "toggle_monsters"],
		["BOSS F8", "toggle_giant_boss"],
		["HỒI ĐẦY", "fill_energy"],
		["NGÀY/ĐÊM", "toggle_day_night"],
		["THỜI TIẾT", "cycle_weather"],
		["ĐÈN CÒI", "toggle_alert_siren"],
		["OST F6", "toggle_bgm"],
		["LENS TELE", "toggle_telephoto_lens"],
		["RUNG CAM", "cycle_bridge_shake"],
		["PHIM F5", "cinema_full_showcase"],
		["BẢNG F1", "toggle_qa_panel"],
		["PHÍM F4", "toggle_controls_help"],
		["35MM FILM", "toggle_film_grade"],
	]
	for md in more_defs:
		var mb := Button.new()
		mb.text = str(md[0])
		mb.custom_minimum_size = Vector2(98.0, 38.0)
		mb.focus_mode = Control.FOCUS_NONE
		mb.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
		mb.add_theme_font_size_override("font_size", 11)
		var mst := StyleBoxFlat.new()
		mst.bg_color = Color(0.08, 0.11, 0.16, 0.88)
		mst.border_color = Color(0.75, 0.82, 0.92, 0.34)
		mst.set_border_width_all(1)
		mst.set_corner_radius_all(6)
		var mst_p := mst.duplicate() as StyleBoxFlat
		mst_p.bg_color = Color(0.20, 0.24, 0.34, 0.96)
		mst_p.border_color = SPD_GOLD
		mb.add_theme_stylebox_override("normal", mst)
		mb.add_theme_stylebox_override("hover", mst)
		mb.add_theme_stylebox_override("pressed", mst_p)
		mb.add_theme_color_override("font_color", INK_IVORY)
		var maid := str(md[1])
		mb.pressed.connect(func():
			_more_drawer.visible = false
			action_triggered.emit(maid)
		)
		dgrid.add_child(mb)
	add_child(_more_drawer)

	apply_mode("FOOT_DM", {})


func _toggle_more_drawer() -> void:
	if _more_drawer == null:
		return
	_more_drawer.visible = not _more_drawer.visible
	if _more_drawer.visible:
		_apply_safe_layout()


func _apply_safe_layout() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vr := vp.get_visible_rect().size
	var win_sz := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win_sz.x > 0 and win_sz.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var sx := vr.x / float(win_sz.x)
		var sy := vr.y / float(win_sz.y)
		# Note 20 Ultra curved AMOLED edges + punch-hole cutout safe inset (>=26px sides!)
		_safe_left = clampf(float(safe.position.x) * sx + 18.0, 26.0, 110.0)
		_safe_right = clampf(float(win_sz.x - safe.end.x) * sx + 18.0, 26.0, 110.0)
		_safe_top = clampf(float(safe.position.y) * sy + 6.0, 6.0, 48.0)
		_safe_bottom = clampf(float(win_sz.y - safe.end.y) * sy + 12.0, 12.0, 48.0)
	else:
		_safe_left = 26.0
		_safe_right = 26.0
		_safe_top = 8.0
		_safe_bottom = 14.0

	if _joy_draw_ctrl != null:
		var jsz := 188.0
		_joy_draw_ctrl.position = Vector2(_safe_left + 12.0, vr.y - _safe_bottom - jsz - 12.0)
		_joy_base_pos = _joy_draw_ctrl.position + Vector2(jsz * 0.5, jsz * 0.5)
		_joy_center = _joy_base_pos

	if _right_anchor != null:
		_right_anchor.position = Vector2(vr.x - _safe_right, vr.y - _safe_bottom)
		# Responsive arc scaling for narrow phones vs tablets
		var s := clampf(vr.y / 720.0, 0.88, 1.18)
		_right_anchor.scale = Vector2(s, s)

	if _quick_bar != null:
		# Explicit pixel centering (zero anchor drift on Note 20 Ultra 19.3:9 screen!)
		var bar_w := 556.0
		_quick_bar.anchor_left = 0.0; _quick_bar.anchor_right = 0.0
		_quick_bar.anchor_top = 0.0; _quick_bar.anchor_bottom = 0.0
		_quick_bar.offset_left = 0.0; _quick_bar.offset_right = bar_w
		_quick_bar.offset_top = 0.0; _quick_bar.offset_bottom = 44.0
		_quick_bar.size = Vector2(bar_w, 44.0)
		_quick_bar.position = Vector2(maxf(280.0, (vr.x - bar_w) * 0.5), _safe_top)
		if _more_drawer != null:
			var dw := 428.0
			_more_drawer.size = Vector2(dw, 0.0)
			_more_drawer.position = Vector2(clampf((vr.x - dw) * 0.5, _safe_left, vr.x - _safe_right - dw), _safe_top + 48.0)


func _set_slot(idx: int, vis: bool, lbl: String, sub: String, acc: Color, kind: String, action_id: String, vkey: int = 0, ready_v: bool = true, fill_v: float = 1.0, active_v: bool = false) -> void:
	if idx < 0 or idx >= _arc_buttons.size():
		return
	var entry: Dictionary = _arc_buttons[idx]
	var btn: _RoundActionButton = entry["btn"]
	if btn == null:
		return
	btn.visible = vis
	if not vis:
		btn.force_release()
		return
	entry["kind"] = kind
	entry["action"] = action_id
	entry["vkey"] = vkey
	btn.set_spec(lbl, sub, acc, idx == 0)
	btn.set_state(ready_v, fill_v, active_v)


func apply_mode(mode_key: String, status: Dictionary) -> void:
	if _arc_buttons.size() < 8:
		return
	_mode_key = mode_key
	var vc := float(status.get("volcanic_charge", status.get("vega_gauge", 0.0)))
	var sk: Dictionary = status.get("skills", {})
	var fsk: Dictionary = status.get("foot_skills", {})
	var w_drawn := bool(status.get("weapon_drawn", false))

	match mode_key:
		"FOOT_HQ":
			_set_slot(0, true, "T.TÁC", "E", SPD_GOLD, "action", "hq_interact")
			_set_slot(1, true, "CHẠY", "HOLD", Color(0.55, 0.78, 1.0), "vkey", "", KEY_SHIFT)
			_set_slot(2, true, "NHẢY", "SPACE", SPD_CYAN, "action", "virtual_space_tap")
			_set_slot(3, true, "VŨ KHÍ", "Q", SPD_GOLD, "action", "toggle_weapon")
			_set_slot(4, false, "", "", SPD_GOLD, "action", "")
			_set_slot(5, true, "HẦM B1", "5 XE", SPD_CYAN, "action", "teleport_b1")
			_set_slot(6, true, "F4", "KÍNH", INK_SILVER, "action", "teleport_f4")
			_set_slot(7, true, "F5", "LÁI", SPD_GOLD, "action", "teleport_f5")
		"FOOT_DR", "FOOT_DM":
			var is_dr := (mode_key == "FOOT_DR")
			var acc := SPD_CRIMSON if is_dr else SPD_GOLD
			var f_cd := float(fsk.get("f_cd", 0.0))
			var k_cd := float(fsk.get("k_cd", 0.0))
			var j_cd := float(fsk.get("j_cd", 0.0))
			var g_act := bool(fsk.get("guard_active", false))
			var x_rdy := bool(fsk.get("x_ready", vc >= 70.0))
			_set_slot(0, true, ("BẮN" if w_drawn else "ĐÁNH") if is_dr else ("CHÉM" if w_drawn else "ĐÁNH"), "COMBO", acc, "action", "skill_foot_lmb")
			_set_slot(1, true, "THỦ", "PHẢN", SPD_GOLD if g_act else acc, "guard", "", 0, true, 1.0, g_act)
			_set_slot(2, true, "RÚT", "SÚNG" if is_dr else "KIẾM", acc, "action", "toggle_weapon")
			_set_slot(3, true, "XOÁY", "360°" if f_cd <= 0.05 else "%.1fs" % f_cd, acc, "action", "skill_foot_f", 0, f_cd <= 0.05, 1.0 - clampf(f_cd / 4.2, 0.0, 1.0))
			_set_slot(4, true, "NHẢY", "SPACE", SPD_CYAN, "action", "virtual_space_tap")
			_set_slot(5, true, "TUYỆT", "X!" if x_rdy else "%d%%" % int(vc), SPD_GOLD, "action", "trigger_vega", 0, x_rdy, vc / 100.0, x_rdy)
			_set_slot(6, true, "PHÁN", "J", SPD_GOLD, "action", "trigger_judgement", 0, j_cd <= 0.05, 1.0 - clampf(j_cd / 6.0, 0.0, 1.0))
			_set_slot(7, true, "FACE", "K", SPD_EMERALD, "action", "skill_foot_k", 0, k_cd <= 0.05, 1.0 - clampf(k_cd / 16.0, 0.0, 1.0))
		"MECHA_0":
			var q_cd0 := float(sk.get("q_cd", 0.0))
			var r_rdy0 := bool(sk.get("r_ready", vc >= 40.0))
			_set_slot(0, true, "PHÁO", "HQ", SPD_GOLD, "action", "skill_mecha_lmb")
			_set_slot(1, true, "SỬA", "HOLD", SPD_EMERALD, "guard", "", 0, true, 1.0, bool(sk.get("shift_active", false)))
			_set_slot(2, true, "AEGIS", "Q", SPD_CYAN, "action", "skill_mecha_q", 0, q_cd0 <= 0.05, 1.0 - clampf(q_cd0 / 14.0, 0.0, 1.0))
			_set_slot(3, true, "5 XE", "BAY", SPD_CYAN, "action", "toggle_5bay_hangar")
			_set_slot(4, true, "GHẾ", "E", INK_SILVER, "action", "toggle_pilot")
			_set_slot(5, true, "HỎA LỰC", "R!" if r_rdy0 else "%d%%" % int(vc), SPD_GOLD, "action", "skill_mecha_r", 0, r_rdy0, vc / 100.0, r_rdy0)
			_set_slot(6, true, "PHÁN", "J", SPD_GOLD, "action", "trigger_judgement")
			_set_slot(7, true, "PHIM", "F5", SPD_GOLD, "action", "cinema_full_showcase")
		"MECHA_1":
			var q_cd1 := float(sk.get("q_cd", 0.0))
			var r_rdy1 := bool(sk.get("r_ready", vc >= 40.0))
			_set_slot(0, true, "Đ.BÁC", "4×4", SPD_GOLD, "action", "skill_mecha_lmb")
			_set_slot(1, true, "TURBO", "RAM", SPD_CRIMSON, "guard", "", 0, true, 1.0, bool(sk.get("shift_active", false)))
			_set_slot(2, true, "8 TL", "Q", SPD_CYAN, "action", "skill_mecha_q", 0, q_cd1 <= 0.05, 1.0 - clampf(q_cd1 / 7.0, 0.0, 1.0))
			_set_slot(3, true, "PHANH", "NEO", INK_SILVER, "vkey", "", KEY_SPACE)
			_set_slot(4, true, "5 XE", "BAY", SPD_CYAN, "action", "toggle_5bay_hangar")
			_set_slot(5, true, "EMERALD", "R!" if r_rdy1 else "%d%%" % int(vc), SPD_GOLD, "action", "skill_mecha_r", 0, r_rdy1, vc / 100.0, r_rdy1)
			_set_slot(6, true, "CAM", "C", INK_SILVER, "action", "toggle_cockpit_cam")
			_set_slot(7, true, "PHÁN", "J", SPD_GOLD, "action", "trigger_judgement")
		"MECHA_2":
			var q_cd2 := float(sk.get("q_cd", 0.0))
			var f_cd2 := float(sk.get("f_cd", 0.0))
			var u_cd2 := float(sk.get("u_cd", 0.0))
			var t_cd2 := float(sk.get("t_cd", 0.0))
			var sh2 := bool(sk.get("shift_active", false))
			var r_rdy2 := bool(sk.get("r_ready", vc >= 40.0))
			var full2 := vc >= 80.0
			_set_slot(0, true, "ĐÁNH", "PHÁO", SPD_GOLD, "action", "skill_mecha_lmb")
			_set_slot(1, true, "KHIÊN", "HOLD", SPD_GOLD if sh2 else SPD_CYAN, "guard", "", 0, true, 1.0, sh2)
			_set_slot(2, true, "10 TL", "Q", SPD_CYAN, "action", "skill_mecha_q", 0, q_cd2 <= 0.05, 1.0 - clampf(q_cd2 / 8.0, 0.0, 1.0))
			_set_slot(3, true, "GỐI", "F", SPD_CRIMSON, "action", "skill_mecha_f", 0, f_cd2 <= 0.05, 1.0 - clampf(f_cd2 / 4.5, 0.0, 1.0))
			_set_slot(4, true, "VAI", "U", SPD_CRIMSON, "action", "skill_mecha_u", 0, u_cd2 <= 0.05, 1.0 - clampf(u_cd2 / 5.0, 0.0, 1.0))
			_set_slot(5, true, "BURST" if full2 else "VOLC", "R!" if r_rdy2 else "%d%%" % int(vc), SPD_GOLD, "action", "skill_mecha_full_burst" if full2 else "skill_mecha_r", 0, r_rdy2, vc / 100.0, r_rdy2)
			_set_slot(6, true, "MẮT", "T", SPD_CRIMSON, "action", "skill_mecha_t", 0, t_cd2 <= 0.05, 1.0 - clampf(t_cd2 / 3.5, 0.0, 1.0))
			_set_slot(7, true, "PHÁN", "J", SPD_GOLD, "action", "trigger_judgement")
		"MECHA_3":
			var q_cd3 := float(sk.get("q_cd", 0.0))
			var f_cd3 := float(sk.get("f_cd", 0.0))
			var r_rdy3 := bool(sk.get("r_ready", vc >= 40.0))
			_set_slot(0, true, "KIẾM", "3 ĐÒN", SPD_CRIMSON, "action", "skill_dkr_lmb")
			_set_slot(1, true, "CHẮN", "PHẢN", SPD_CYAN, "guard", "", 0, true, 1.0, bool(sk.get("shift_active", false)))
			_set_slot(2, true, "SIGNAL", "Q", SPD_GOLD, "action", "skill_dkr_q", 0, q_cd3 <= 0.05, 1.0 - clampf(q_cd3 / 2.8, 0.0, 1.0))
			_set_slot(3, true, "XOÁY", "F", SPD_CRIMSON, "action", "skill_dkr_f", 0, f_cd3 <= 0.05, 1.0 - clampf(f_cd3 / 3.6, 0.0, 1.0))
			_set_slot(4, true, "STOP", "U", SPD_CYAN, "action", "skill_dkr_u")
			_set_slot(5, true, "FLASH", "R!" if r_rdy3 else "%d%%" % int(vc), SPD_GOLD, "action", "skill_dkr_r", 0, r_rdy3, vc / 100.0, r_rdy3)
			_set_slot(6, true, "TÁCH", "5 XE", INK_SILVER, "action", "toggle_gattai_split")
			_set_slot(7, true, "HỢP KÍCH", "2 RB", SPD_GOLD, "action", "skill_dual_sync")
		"MECHA_4":
			var q_cd4 := float(sk.get("special_cd", 0.0))
			var f_cd4 := float(sk.get("f_cd", 0.0))
			var r_rdy4 := bool(sk.get("r_ready", vc >= 40.0))
			var det4 := bool(status.get("formation_detached", false))
			_set_slot(0, true, "PHÁO", "LMB", SPD_GOLD, "action", "skill_car_lmb")
			_set_slot(1, true, "DRIFT", "HOLD", SPD_CYAN, "vkey", "", KEY_SPACE)
			_set_slot(2, true, "CHIÊU", "Q", SPD_CRIMSON, "action", "skill_car_q", 0, q_cd4 <= 0.05, 1.0 - clampf(q_cd4 / 4.5, 0.0, 1.0))
			_set_slot(3, true, "TURBO", "SHIFT", SPD_GOLD, "vkey", "", KEY_SHIFT)
			_set_slot(4, true, "XUNG", "F", SPD_CRIMSON, "action", "skill_car_f", 0, f_cd4 <= 0.05, 1.0 - clampf(f_cd4 / 5.5, 0.0, 1.0))
			_set_slot(5, true, "TUYỆT", "R!" if r_rdy4 else "%d%%" % int(vc), SPD_GOLD, "action", "skill_car_r", 0, r_rdy4, vc / 100.0, r_rdy4)
			_set_slot(6, true, "GOM V" if det4 else "TÁCH", "X", SPD_CYAN, "action", "toggle_5squad_detach")
			_set_slot(7, true, "45M", "GATTAI", SPD_GOLD, "action", "toggle_gattai_split")
		"MECHA_5":
			var q_cd5 := float(sk.get("q_cd", 0.0))
			var r_rdy5 := bool(sk.get("r_ready", vc >= 40.0))
			_set_slot(0, true, "VULCAN", "VTOL", SPD_CYAN, "action", "skill_pg_lmb")
			_set_slot(1, true, "KHIÊN", "HOLD", SPD_GOLD, "guard", "", 0, true, 1.0, bool(sk.get("shift_active", false)))
			_set_slot(2, true, "6 TL", "Q", SPD_CYAN, "action", "skill_pg_q", 0, q_cd5 <= 0.05, 1.0 - clampf(q_cd5 / 4.6, 0.0, 1.0))
			_set_slot(3, true, "LÊN", "HOLD", SPD_EMERALD, "vkey", "", KEY_SPACE)
			_set_slot(4, true, "HẠ", "HOLD", INK_SILVER, "vkey", "", KEY_CTRL)
			_set_slot(5, true, "STORM", "R!" if r_rdy5 else "%d%%" % int(vc), SPD_GOLD, "action", "skill_pg_r", 0, r_rdy5, vc / 100.0, r_rdy5)
			_set_slot(6, true, "ROLL", "X", SPD_CYAN, "action", "skill_pg_alt")
			_set_slot(7, true, "45M", "GATTAI", SPD_GOLD, "action", "toggle_gattai_split")


func _on_arc_btn_down(slot_idx: int, touch_id: int) -> void:
	if slot_idx < 0 or slot_idx >= _arc_buttons.size():
		return
	var entry: Dictionary = _arc_buttons[slot_idx]
	var kind: String = str(entry["kind"])
	if kind == "guard":
		var was_empty := _held_guard_touches.is_empty()
		_held_guard_touches[touch_id] = true
		if was_empty:
			guard_held_changed.emit(true)
	elif kind == "vkey":
		var kc := int(entry["vkey"])
		if kc != 0:
			_held_vkeys[touch_id] = kc
			SpdHud.set_vkey_held(kc, true)
	else:
		var aid := str(entry["action"])
		if aid != "":
			action_triggered.emit(aid)


func _on_arc_btn_up(slot_idx: int, touch_id: int) -> void:
	if slot_idx < 0 or slot_idx >= _arc_buttons.size():
		return
	var entry: Dictionary = _arc_buttons[slot_idx]
	var kind: String = str(entry["kind"])
	if kind == "guard":
		_held_guard_touches.erase(touch_id)
		if _held_guard_touches.is_empty():
			guard_held_changed.emit(false)
	elif kind == "vkey":
		if _held_vkeys.has(touch_id):
			var kc := int(_held_vkeys[touch_id])
			_held_vkeys.erase(touch_id)
			if not _held_vkeys.values().has(kc):
				SpdHud.set_vkey_held(kc, false)


func is_touch_actively_held() -> bool:
	return _joy_touch_id >= 0 or not _held_vkeys.is_empty() or not _held_guard_touches.is_empty()


func _is_point_in_hud_buttons(pt: Vector2) -> bool:
	if _quick_bar != null and _quick_bar.visible and _quick_bar.get_global_rect().grow(6.0).has_point(pt):
		return true
	if _more_drawer != null and _more_drawer.visible and _more_drawer.get_global_rect().grow(6.0).has_point(pt):
		return true
	for entry in _arc_buttons:
		var btn: _RoundActionButton = entry["btn"]
		if btn != null and btn.visible and btn.get_global_rect().grow(6.0).has_point(pt):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not active_enabled or (is_modal_blocked and not allow_hub_orbit):
		return
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var vp_sz := get_viewport().get_visible_rect().size
		if te.pressed:
			if not is_modal_blocked and _joy_touch_id < 0 and te.position.x < vp_sz.x * 0.42 and te.position.y > vp_sz.y * 0.30 and not _is_point_in_hud_buttons(te.position):
				_joy_touch_id = te.index
				# Anchor gently around where thumb lands (clamped inside left safe zone)
				var min_x := _safe_left + _joy_radius + 12.0
				var max_x := vp_sz.x * 0.34
				var min_y := vp_sz.y * 0.46
				var max_y := vp_sz.y - _safe_bottom - _joy_radius - 10.0
				_joy_center = Vector2(clampf(te.position.x, min_x, maxf(min_x, max_x)), clampf(te.position.y, min_y, maxf(min_y, max_y)))
				_joy_draw_ctrl.position = _joy_center - _joy_draw_ctrl.size * 0.5
				_update_joystick(te.position)
				get_viewport().set_input_as_handled()
			elif not _is_point_in_hud_buttons(te.position):
				_cam_touches[te.index] = te.position
				if _cam_touches.size() == 2:
					var pts := _cam_touches.values()
					_cam_last_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			if te.index == _joy_touch_id:
				_joy_touch_id = -1
				_joy_vec = Vector2.ZERO
				_joy_auto_sprint = false
				if _joy_shift_held:
					_joy_shift_held = false
					SpdHud.set_vkey_held(KEY_SHIFT, false)
				for kc in [KEY_W, KEY_A, KEY_S, KEY_D]:
					SpdHud.set_vkey_held(kc, false)
				_joy_draw_ctrl.position = _joy_base_pos - _joy_draw_ctrl.size * 0.5
				_joy_draw_ctrl.queue_redraw()
				get_viewport().set_input_as_handled()
			if _cam_touches.has(te.index):
				_cam_touches.erase(te.index)
				if _cam_touches.size() < 2:
					_cam_last_pinch_dist = -1.0
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _joy_touch_id:
			_update_joystick(de.position)
			get_viewport().set_input_as_handled()
		elif _cam_touches.has(de.index):
			_cam_touches[de.index] = de.position
			if _cam_touches.size() == 2:
				var pts := _cam_touches.values()
				var d := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				if _cam_last_pinch_dist > 0.0:
					pinch_zoomed.emit((_cam_last_pinch_dist - d) * 0.025)
				_cam_last_pinch_dist = d
			else:
				camera_dragged.emit(de.relative * 1.45)


func _update_joystick(pt: Vector2) -> void:
	var delta := pt - _joy_center
	var dist := delta.length()
	var clamped := delta if dist <= _joy_radius else (delta / maxf(dist, 0.001) * _joy_radius)
	_joy_vec = clamped / maxf(_joy_radius, 1.0)
	var mag := _joy_vec.length()
	if mag < JOY_DEADZONE:
		SpdHud.set_vkey_held(KEY_W, false)
		SpdHud.set_vkey_held(KEY_S, false)
		SpdHud.set_vkey_held(KEY_A, false)
		SpdHud.set_vkey_held(KEY_D, false)
		_joy_auto_sprint = false
	else:
		SpdHud.set_vkey_held(KEY_W, _joy_vec.y < -0.32)
		SpdHud.set_vkey_held(KEY_S, _joy_vec.y > 0.32)
		SpdHud.set_vkey_held(KEY_A, _joy_vec.x < -0.32)
		SpdHud.set_vkey_held(KEY_D, _joy_vec.x > 0.32)
		_joy_auto_sprint = (mag >= JOY_SPRINT_RADIUS)

	if _joy_auto_sprint != _joy_shift_held:
		_joy_shift_held = _joy_auto_sprint
		SpdHud.set_vkey_held(KEY_SHIFT, _joy_shift_held)
	_joy_draw_ctrl.queue_redraw()
