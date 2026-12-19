class_name SpdSettingsModal
extends Control
## AAA Sumi-Ink & S.P.D. Gold Pause / Settings & Full Quick-Launch Modal (`[ESC / F12]`).
## 4 clean editorial tabs:
##   01 · ĐỒ HỌA & TỐI ƯU (Presets, FSR2 Scale, Shadows, SSAO, Glow, Fog, 35mm, VSync, FPS Cap, Light, FPS HUD)
##   02 · ÂM THANH S.P.D. (6 live AudioServer buses + Mute + OST + Sound Test)
##   03 · ĐIỀU KHIỂN & CAMERA (Sensitivity, Invert Y, FOV Offset, 6-DOF Shake, 2.35:1 Bars, Help/Hub)
##   04 · LỆNH NHANH ĐỦ MỌI NÚT (36 categorized 1-click actions -> ZERO hidden/unreachable features!)

signal setting_changed(key: String, value: Variant)
signal preset_requested(preset_idx: int)
signal reset_defaults_requested
signal action_requested(action_id: String)
signal close_requested

const SPD_GOLD := Color(0.95, 0.77, 0.25)
const SPD_CRIMSON := Color(0.86, 0.15, 0.19)
const SPD_CYAN := Color(0.26, 0.86, 0.98)
const INK_IVORY := Color(0.96, 0.97, 0.98)
const INK_SILVER := Color(0.68, 0.73, 0.82)
const INK_BD_SUB := Color(1.0, 1.0, 1.0, 0.12)
const INK_PANEL := Color(0.055, 0.068, 0.094, 0.95)
const INK_KEYCAP := Color(0.090, 0.110, 0.149, 0.98)

var _active_tab := "graphics"
var _tab_btns: Dictionary = {}
var _content_box: VBoxContainer
var _cfg: Dictionary = {}
var _syncing := false
var _lbl_live_perf: Label
var _frame: PanelContainer


func _ready() -> void:
	name = "SpdSettingsModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	resized.connect(_sync_responsive_width)
	_sync_responsive_width()


func _sync_responsive_width() -> void:
	if _frame == null:
		return
	var w := size.x if size.x > 320.0 else 1920.0
	_frame.custom_minimum_size = Vector2(clampf(w - 56.0, 820.0, 1260.0), 0.0)


func _mk_lbl(txt: String, sz: int = 14, col: Color = INK_IVORY, bold: bool = false, wrap: bool = false) -> Label:
	var lb := Label.new()
	lb.text = txt
	lb.add_theme_font_override("font", GlbLoaderUtil.get_font(bold))
	lb.add_theme_font_size_override("font_size", sz)
	lb.add_theme_color_override("font_color", col)
	if wrap:
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lb


func _style_tab(b: Button, active: bool) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.95, 0.77, 0.25, 0.11) if active else Color(0, 0, 0, 0)
	n.border_color = SPD_GOLD if active else Color(1, 1, 1, 0.08)
	n.border_width_bottom = 2 if active else 1
	n.content_margin_left = 10; n.content_margin_right = 10; n.content_margin_top = 8; n.content_margin_bottom = 8
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.95, 0.77, 0.25, 0.16)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_color_override("font_color", SPD_GOLD if active else INK_SILVER)
	b.add_theme_color_override("font_hover_color", INK_IVORY)


func _style_chip(b: Button, active: bool, acc: Color = SPD_GOLD) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = Color(acc.r, acc.g, acc.b, 0.22) if active else INK_KEYCAP
	n.border_color = acc if active else INK_BD_SUB
	n.set_border_width_all(1)
	n.set_corner_radius_all(4)
	n.content_margin_left = 10; n.content_margin_right = 10; n.content_margin_top = 5; n.content_margin_bottom = 5
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(acc.r, acc.g, acc.b, 0.30) if active else Color(0.14, 0.17, 0.23, 0.98)
	h.border_color = acc
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_color_override("font_color", INK_IVORY if active else INK_SILVER)
	b.add_theme_color_override("font_hover_color", INK_IVORY)


func _mk_btn(txt: String, active: bool = false, acc: Color = SPD_GOLD, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(min_w, 32)
	b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	b.add_theme_font_size_override("font_size", 12)
	_style_chip(b, active, acc)
	return b


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.010, 0.014, 0.022, 0.80)
	add_child(bg)

	var host := CenterContainer.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)

	_frame = PanelContainer.new()
	_frame.custom_minimum_size = Vector2(1260, 0)
	_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fst := StyleBoxFlat.new()
	fst.bg_color = Color(0.032, 0.040, 0.056, 0.97)
	fst.border_color = INK_BD_SUB
	fst.set_border_width_all(1)
	fst.set_corner_radius_all(8)
	fst.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	fst.shadow_size = 18
	fst.shadow_offset = Vector2(0, 6)
	_frame.add_theme_stylebox_override("panel", fst)
	host.add_child(_frame)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	_frame.add_child(outer)

	var gold_line := ColorRect.new()
	gold_line.custom_minimum_size = Vector2(0, 2)
	gold_line.color = SPD_GOLD
	outer.add_child(gold_line)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 26)
	pad.add_theme_constant_override("margin_right", 26)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	outer.add_child(pad)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	pad.add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr)
	var title_lb := _mk_lbl("⚙  TRUNG TÂM CÀI ĐẶT & LỆNH NHANH S.P.D.", 20, INK_IVORY, true)
	title_lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_lb)
	_lbl_live_perf = _mk_lbl("LIVE: 120 FPS · 515 MB VRAM", 12, SPD_CYAN, true)
	hdr.add_child(_lbl_live_perf)
	var btn_x := _mk_btn("TIẾP TỤC CHƠI [ESC]", true, SPD_GOLD, 188.0)
	btn_x.pressed.connect(func(): close_requested.emit())
	hdr.add_child(btn_x)

	# Tab Bar
	var tbar := HBoxContainer.new()
	tbar.add_theme_constant_override("separation", 4)
	root_vb.add_child(tbar)
	var tabs := [
		["graphics", "01 · ĐỒ HỌA & HIỆU NĂNG"],
		["audio", "02 · ÂM THANH S.P.D."],
		["controls", "03 · ĐIỀU KHIỂN & CAMERA"],
		["actions", "04 · LỆNH NHANH (ĐỦ MỌI NÚT)"],
	]
	_tab_btns.clear()
	for td in tabs:
		var tid: String = td[0]
		var tb := Button.new()
		tb.text = td[1]
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 36)
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tb.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
		tb.add_theme_font_size_override("font_size", 13)
		_style_tab(tb, tid == _active_tab)
		tb.pressed.connect(func(): set_tab(tid))
		tbar.add_child(tb)
		_tab_btns[tid] = tb

	# Content Container
	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.custom_minimum_size = Vector2(0, 480)
	_content_box.add_theme_constant_override("separation", 12)
	root_vb.add_child(_content_box)

	# Footer
	var sep_f := ColorRect.new()
	sep_f.custom_minimum_size = Vector2(0, 1)
	sep_f.color = INK_BD_SUB
	root_vb.add_child(sep_f)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	root_vb.add_child(foot)
	var b_rst := _mk_btn("↺ KHÔI PHỤC MẶC ĐỊNH", false, SPD_CRIMSON, 178.0)
	b_rst.pressed.connect(func(): reset_defaults_requested.emit())
	foot.add_child(b_rst)
	var b_hlp := _mk_btn("[F4] SỔ TAY PHÍM", false, SPD_CYAN, 148.0)
	b_hlp.pressed.connect(func():
		close_requested.emit()
		action_requested.emit("toggle_controls_help")
	)
	foot.add_child(b_hlp)
	var b_hub := _mk_btn("[F9] HUB ĐỔI NHÂN VẬT", false, SPD_GOLD, 168.0)
	b_hub.pressed.connect(func():
		close_requested.emit()
		action_requested.emit("open_role_hub")
	)
	foot.add_child(b_hub)
	var spc := Control.new()
	spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spc)
	var hint_lb := _mk_lbl("Tự động lưu cài đặt  ·  [TAB] Thả/Khóa chuột nhanh", 12, INK_SILVER, false)
	foot.add_child(hint_lb)


func refresh_values(cfg_dict: Dictionary) -> void:
	_cfg = cfg_dict.duplicate(true)
	for k in _tab_btns.keys():
		_style_tab(_tab_btns[k] as Button, str(k) == _active_tab)
	_rebuild_tab()


func update_live_perf_label(fps: int, ms: float, vram_mb: float) -> void:
	if _lbl_live_perf != null and visible:
		_lbl_live_perf.text = "LIVE: %d FPS · %.1f ms · %.0f MB VRAM" % [fps, ms, vram_mb]


func set_tab(tab_id: String) -> void:
	_active_tab = tab_id
	for k in _tab_btns.keys():
		_style_tab(_tab_btns[k] as Button, str(k) == tab_id)
	_rebuild_tab()


func _add_section(parent: Control, heading: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	parent.add_child(vb)
	vb.add_child(_mk_lbl(heading, 11, SPD_GOLD, true))
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = INK_BD_SUB
	vb.add_child(line)
	return vb


func _add_choice_row(parent: VBoxContainer, label_txt: String, choices: Array, cur_val: Variant, key: String, is_preset: bool = false) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	parent.add_child(hb)
	var lb := _mk_lbl(label_txt, 13, INK_IVORY, false)
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lb)
	for ch in choices:
		var c_lbl: String = str(ch[0])
		var c_val: Variant = ch[1]
		var eq: bool = false
		if cur_val is float or c_val is float:
			eq = absf(float(cur_val) - float(c_val)) < 0.005
		else:
			eq = bool(cur_val == c_val)
		var b := _mk_btn(c_lbl, eq, SPD_GOLD)
		b.pressed.connect(func():
			if _syncing: return
			if is_preset:
				preset_requested.emit(int(c_val))
			else:
				setting_changed.emit(key, c_val)
		)
		hb.add_child(b)


func _add_toggle_row(parent: VBoxContainer, label_txt: String, cur_on: bool, key: String, on_txt: String = "BẬT", off_txt: String = "TẮT") -> void:
	_add_choice_row(parent, label_txt, [[on_txt, true], [off_txt, false]], cur_on, key, false)


func _add_slider_row(parent: VBoxContainer, label_txt: String, min_v: float, max_v: float, step_v: float, cur_v: float, fmt_fn: Callable, key: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	parent.add_child(hb)
	var lb := _mk_lbl(label_txt, 13, INK_IVORY, false)
	lb.custom_minimum_size = Vector2(235, 0)
	hb.add_child(lb)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = cur_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	hb.add_child(sl)
	var vl := _mk_lbl(str(fmt_fn.call(cur_v)), 13, SPD_GOLD, true)
	vl.custom_minimum_size = Vector2(78, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(vl)
	sl.value_changed.connect(func(nv: float):
		vl.text = str(fmt_fn.call(nv))
		_cfg[key] = nv
		if not _syncing:
			setting_changed.emit(key, nv)
	)
	sl.drag_ended.connect(func(changed: bool):
		if changed and not _syncing:
			setting_changed.emit("_save_only", true)
	)


func _rebuild_tab() -> void:
	if _content_box == null:
		return
	_syncing = true
	for ch in _content_box.get_children():
		ch.queue_free()

	if _active_tab == "graphics":
		var cols := HBoxContainer.new()
		cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_theme_constant_override("separation", 30)
		_content_box.add_child(cols)

		var lcol := VBoxContainer.new()
		lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lcol.add_theme_constant_override("separation", 14)
		cols.add_child(lcol)
		var rcol := VBoxContainer.new()
		rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcol.add_theme_constant_override("separation", 14)
		cols.add_child(rcol)

		var s_pre := _add_section(lcol, "CẤU HÌNH NHANH & HIỂN THỊ")
		_add_choice_row(s_pre, "Preset Đồ Họa", [["SIÊU MƯỢT", 0], ["CÂN BẰNG", 1], ["ĐIỆN ẢNH", 2]], int(_cfg.get("graphics_preset", 2)), "graphics_preset", true)
		_add_choice_row(s_pre, "Tỉ Lệ Độ Phân Giải 3D (FSR 1.0)", [["75%", 0.75], ["85%", 0.85], ["90%", 0.90], ["100% Gốc", 1.0]], float(_cfg.get("render_scale", 1.0)), "render_scale")
		_add_choice_row(s_pre, "Chế Độ Màn Hình", [["Cửa Sổ", 0], ["Toàn Màn Hình", 1], ["Độc Quyền", 2]], int(_cfg.get("window_mode", 0)), "window_mode")
		_add_toggle_row(s_pre, "V-Sync (Chống Xé Hình)", bool(_cfg.get("vsync_enabled", false)), "vsync_enabled", "BẬT", "TẮT (MAX FPS)")
		_add_choice_row(s_pre, "Giới Hạn Khung Hình (FPS)", [["Không GH", 0], ["144", 144], ["120", 120], ["90", 90], ["60", 60]], int(_cfg.get("fps_cap", 0)), "fps_cap")
		_add_toggle_row(s_pre, "Hiển Thị Bộ Đếm FPS / ms / VRAM", bool(_cfg.get("show_fps_counter", false)), "show_fps_counter")

		var s_fx := _add_section(rcol, "CHẤT LƯỢNG HÌNH ẢNH & ÁNH SÁNG")
		_add_choice_row(s_fx, "Đổ Bóng Mặt Trời (CSM)", [["Tắt", 0], ["Thấp", 1], ["Vừa", 2], ["Cao Phim", 3]], int(_cfg.get("shadow_quality", 3)), "shadow_quality")
		_add_toggle_row(s_fx, "SSAO (Đổ Bóng Chiều Sâu Góc Hẹp)", bool(_cfg.get("ssao_enabled", true)), "ssao_enabled")
		_add_toggle_row(s_fx, "Glow / Bloom Quang Học", bool(_cfg.get("glow_enabled", true)), "glow_enabled")
		_add_toggle_row(s_fx, "Sương Mù Khí Quyển Thành Phố", bool(_cfg.get("fog_enabled", true)), "fog_enabled")
		_add_toggle_row(s_fx, "Bộ Lọc Màu Phim 35mm Toei", bool(_cfg.get("film_grade_35mm", true)), "film_grade_35mm")
		_add_toggle_row(s_fx, "Quang Học 35mm HDR (Halation & Độ Sâu)", bool(_cfg.get("compositor_optics", true)), "compositor_optics")

		var s_env := _add_section(rcol, "THỜI GIAN & THÀNH PHỐ TRỰC TIẾP")
		var env_hb := HBoxContainer.new()
		env_hb.add_theme_constant_override("separation", 8)
		s_env.add_child(env_hb)
		for it in [["[L] Đổi Ngày/Hoàng Hôn/Đêm", "toggle_day_night"], ["[Shift+N] Chu Kỳ 24H", "toggle_auto_24h"], ["[F11] Megalo ↔ Neo City", "toggle_city_map"]]:
			var eb := _mk_btn(it[0], false, SPD_CYAN)
			eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var aid: String = it[1]
			eb.pressed.connect(func(): action_requested.emit(aid))
			env_hb.add_child(eb)

	elif _active_tab == "audio":
		var cols := HBoxContainer.new()
		cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_theme_constant_override("separation", 30)
		_content_box.add_child(cols)
		var lcol := VBoxContainer.new()
		lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lcol.add_theme_constant_override("separation", 14)
		cols.add_child(lcol)
		var rcol := VBoxContainer.new()
		rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcol.add_theme_constant_override("separation", 14)
		cols.add_child(rcol)

		var pct_fmt := func(v: float) -> String: return "%d%%" % int(round(v * 100.0))
		var s_mix := _add_section(lcol, "BỘ TRỘN 6 KÊNH ÂM THANH S.P.D.")
		_add_slider_row(s_mix, "Âm Lượng Tổng (Master)", 0.0, 1.0, 0.05, float(_cfg.get("vol_master", 1.0)), pct_fmt, "vol_master")
		_add_slider_row(s_mix, "Nhạc Nền OST Dekaranger", 0.0, 1.0, 0.05, float(_cfg.get("vol_bgm", 0.85)), pct_fmt, "vol_bgm")
		_add_slider_row(s_mix, "Hiệu Ứng Chiến Đấu (SFX)", 0.0, 1.0, 0.05, float(_cfg.get("vol_sfx", 1.0)), pct_fmt, "vol_sfx")
		_add_slider_row(s_mix, "Tiếng Robot & Động Cơ (Mecha)", 0.0, 1.0, 0.05, float(_cfg.get("vol_mecha", 1.0)), pct_fmt, "vol_mecha")
		_add_slider_row(s_mix, "Giọng Lồng Tiếng Nhật (Voice)", 0.0, 1.0, 0.05, float(_cfg.get("vol_voice", 1.0)), pct_fmt, "vol_voice")
		_add_slider_row(s_mix, "Âm Thanh Môi Trường (Ambience)", 0.0, 1.0, 0.05, float(_cfg.get("vol_ambience", 0.85)), pct_fmt, "vol_ambience")

		var s_act := _add_section(rcol, "CHẾ ĐỘ & KIỂM TRA ÂM THANH")
		_add_toggle_row(s_act, "Tắt Tiếng Toàn Bộ Game (Mute)", bool(_cfg.get("mute_all", false)), "mute_all", "ĐANG TẮT TIẾNG", "BÌNH THƯỜNG")
		var ahb := HBoxContainer.new()
		ahb.add_theme_constant_override("separation", 8)
		s_act.add_child(ahb)
		var b_ost := _mk_btn("[F6] Bật / Tắt Nhạc Nền OST", false, SPD_GOLD)
		b_ost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_ost.pressed.connect(func(): action_requested.emit("toggle_bgm"))
		ahb.add_child(b_ost)
		var b_tst := _mk_btn("▶ Thử Tiếng Còi & Giọng S.P.D.", false, SPD_CYAN)
		b_tst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_tst.pressed.connect(func(): action_requested.emit("test_audio_sfx"))
		ahb.add_child(b_tst)
		s_act.add_child(_mk_lbl("Mọi thay đổi âm lượng được áp dụng tức thì trên 6 AudioBus độc lập (có bộ chống rè Limiter & không gian vang HQ).", 13, INK_SILVER, false, true))

	elif _active_tab == "controls":
		var cols := HBoxContainer.new()
		cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_theme_constant_override("separation", 30)
		_content_box.add_child(cols)
		var lcol := VBoxContainer.new()
		lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lcol.add_theme_constant_override("separation", 14)
		cols.add_child(lcol)
		var rcol := VBoxContainer.new()
		rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcol.add_theme_constant_override("separation", 14)
		cols.add_child(rcol)

		var sens_fmt := func(v: float) -> String: return "%.2f×" % v
		var fov_fmt := func(v: float) -> String: return "%+d°" % int(round(v))
		var s_cam := _add_section(lcol, "CHUỘT, GÓC NHÌN & CẢM GIÁC LÁI")
		_add_slider_row(s_cam, "Độ Nhạy Chuột (Mọi Chế Độ)", 0.30, 2.50, 0.05, float(_cfg.get("mouse_sensitivity", 1.0)), sens_fmt, "mouse_sensitivity")
		_add_slider_row(s_cam, "Điều Chỉnh Góc Nhìn (FOV Offset)", -10.0, 15.0, 1.0, float(_cfg.get("fov_offset", 0.0)), fov_fmt, "fov_offset")
		_add_toggle_row(s_cam, "Đảo Ngược Trục Y Chuột (Invert Y)", bool(_cfg.get("invert_y", false)), "invert_y")
		_add_choice_row(s_cam, "Cường Độ Rung Camera & Buồng Lái", [["Tắt (0%)", 0], ["Vừa (50%)", 1], ["Chuẩn Phim", 2]], int(_cfg.get("shake_intensity", 2)), "shake_intensity")
		_add_toggle_row(s_cam, "Khung Điện Ảnh 2.35:1 (Launch / Finisher)", bool(_cfg.get("cinema_bars_enabled", true)), "cinema_bars_enabled")

		var s_tips := _add_section(rcol, "HƯỚNG DẪN NHANH & KHÔNG BỎ SÓT PHÍM")
		for tip in [
			"[ESC] (hoặc [Shift+F12]) Mở hoặc đóng Trung Tâm Cài Đặt & Lệnh Nhanh; [F12] bật/tắt Cụm Nút Di Chuyển Ảo.",
			"[TAB] Thả / Khóa con trỏ chuột tức thì để bấm trực tiếp vào Thẻ Kỹ Năng, Tầng HQ B1–F5 & thanh [MỞ RỘNG ▾].",
			"[`] (Dấu huyền dưới ESC) Mở / Đóng nhanh ngăn lệnh mở rộng [MỞ RỘNG ▾].",
			"[Giữ ALT] Xoay camera tự do 360° ngắm nhân vật, Robot 88.5M, 45M, 5 Xe & Máy bay #02.",
			"[F4] Xem đầy đủ Sổ Tay Phím & Combo theo từng nhân vật (#100 DekaMaster, #01 DekaRed, Mecha, Bay #02).",
		]:
			s_tips.add_child(_mk_lbl("·  %s" % tip, 13, INK_SILVER, false, true))

	else:
		# Tab 4: Complete 3-Column Zero-Missing-Button Quick Action Launchpad!
		var cols := HBoxContainer.new()
		cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_theme_constant_override("separation", 20)
		_content_box.add_child(cols)

		var groups := [
			[
				"BIẾN HÌNH, 5 XE & ĐIỀU KHIỂN",
				SPD_GOLD,
				[
					["[1] Dạng 1: DekaBase HQ 68m", "form_switch_0"],
					["[2] Dạng 2: DekaBase Crawler 82m", "form_switch_1"],
					["[3] Dạng 3: DekaBase Robo 88.5m", "form_switch_2"],
					["[4] Lái Dekaranger Robo 45m", "pilot_dekaranger_45m"],
					["[5] Mở / Thu Kho 5 Xe (HQ & Crawler)", "toggle_5bay_hangar"],
					["[6] Lái Xe #01 PatStriker (Buồng Lái)", "board_patstriker_01"],
					["[7] Bay #02 Pat Gyror (6-DOF VTOL)", "pilot_patgyror_02"],
					["[Backspace / Shift+C] Hợp Thể 45M / Tách 5 Xe", "toggle_gattai_split"],
					["[Shift+5] Bật/Tắt AI 5 Xe Tự Chạy", "toggle_5squad_autodrive"],
					["[Shift+4] Bật/Tắt AI Đồng Minh 45M", "toggle_dekaranger_ai"],
					["[F5] Xem Phim Biến Hình Full 2.35:1", "cinema_full_showcase"],
					["[P] Vào / Rời Buồng Lái Nhanh", "toggle_pilot"],
				],
			],
			[
				"BẢN ĐỒ, NỘI THẤT HQ & CHIẾN ĐẤU",
				SPD_CYAN,
				[
					["[F11] Đổi Megalo City ↔ Neo City 2099", "toggle_city_map"],
					["[M] Mở Bản Đồ Chiến Thuật 8 Khu", "toggle_map"],
					["[Shift+0] Xuống Thẳng Hầm B1 (5 Xe -11m)", "teleport_b1"],
					["Tới Sảnh Kính F4 Atrium (40m)", "teleport_f4"],
					["Tới Buồng Lái F5 Đi Bộ (48m)", "teleport_f5"],
					["[H] Thu Hồi Mecha / Về Cửa HQ", "teleport_hq_door"],
					["[F2] Chế Độ Tập Phim Dekaranger", "mode_episode"],
					["[F3] Bách Nhân Trảm Ep.13 (1 vs 100)", "mode_hyakunin"],
					["Chế Độ Tự Do Sandbox", "mode_sandbox"],
					["[F7] Bật / Tắt Quái Alienizer", "toggle_monsters"],
					["[F8] Bật / Tắt Boss Đại Thần Long 82m", "toggle_giant_boss"],
					["[F10] Hồi Sinh Toàn Bộ Mục Tiêu Tập", "respawn_targets"],
				],
			],
			[
				"BUỒNG LÁI, ĐÈN CÒI & HỆ THỐNG",
				SPD_CRIMSON,
				[
					["[V] Đổi Góc Nhìn 1P / 3P", "toggle_cam"],
					["[C] Đổi Góc Trong Buồng Lái", "toggle_cockpit_cam"],
					["[B/Z] Đèn Đỏ Báo Động Buồng Lái", "toggle_cockpit_red_light"],
					["[I] Đèn Cảnh Sát Toàn Đội (Overdrive)", "toggle_police_overdrive"],
					["[L] Đổi Ngày / Hoàng Hôn / Đêm", "toggle_day_night"],
					["[Shift+N] Bật / Tắt Chu Kỳ 24H Tự Động", "toggle_auto_24h"],
					["[[] Đổi Sàn Buồng Lái 2A ↔ 2B", "toggle_team_stations"],
					["[]] Đèn Buồng Lái Tối Điện Ảnh", "toggle_volcanic_dark"],
					["[\\] Đổi 2 Dạng Buồng Lái HQ/Robo", "cycle_cockpit_form"],
					["[Shift+V] Đổi Mức Rung 6-DOF Buồng Lái", "cycle_bridge_shake"],
					["[F6] Bật / Tắt Nhạc Nền OST", "toggle_bgm"],
					["[F1] Bật / Tắt Bảng Kiểm Thử QA", "toggle_qa_panel"],
				],
			],
		]
		for grp in groups:
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.add_theme_constant_override("separation", 5)
			cols.add_child(col)
			var sec := _add_section(col, str(grp[0]))
			sec.add_theme_constant_override("separation", 4)
			var acc_c: Color = grp[1] as Color
			for item in (grp[2] as Array):
				var b := _mk_btn(str(item[0]), false, acc_c)
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.custom_minimum_size = Vector2(0, 29)
				var aid: String = str(item[1])
				b.pressed.connect(func():
					close_requested.emit()
					action_requested.emit(aid)
				)
				sec.add_child(b)

	_syncing = false
