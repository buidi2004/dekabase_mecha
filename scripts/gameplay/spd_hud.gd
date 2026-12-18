class_name SpdHud
extends CanvasLayer
## AAA Tokusou Sentai Dekaranger / S.P.D. Adaptive Tactical HUD:
## - Custom S.P.D. Hex Shield Crest + Segmented Armor & Energy Gauges with Delayed Damage Ghost Trail & Ready Threshold Notch
## - Dedicated Giant Boss 75m Tactical Health Bar + Telegraph Charge Alert Stack (zero overlap with 1P Visor Compass!)
## - Center X-Hitmarker + Live Mecha Melee/Laser Range Readout + Screen-Edge Hit / Perfect-Parry Vignette Flash
## - Context-Aware Clickable Top-Center S.P.D. Command Dock (0 per-frame StyleBox allocations!)
## - Interactive Framed Tactical Skill Cards with Live Visual Cooldown/Charge Fill Bars & Click-to-Cast
## - Color-Coded BBCode Keystrip + Balanced [F4] Complete S.P.D. Controls & Pro-Combat Encyclopedia Modal
## - Interactive Megalo City Radar ([M] Tactical Map) + Compact 2-Column [F1] Quick-Test Panel

signal qa_action_requested(action_id: String)
signal cinema_scrub_requested(ratio_01: float)
signal map_teleport_requested(district_id: String, world_pos: Vector3)
signal day_night_toggle_requested()
signal role_preview_selected(role_id: String)
signal role_deploy_confirmed(role_id: String)
signal role_hub_action_requested(action_id: String)
signal role_deploy_configured(role_id: String, spawn_preset: String, mode_preset: String)


class SpdBadgeCrest extends Control:
	## Iconic S.P.D. Flat-Top Hexagonal Police Shield Emblem (#100 / #01 / HQ / CRW / 88M)
	var badge_text := "100"
	var accent_col := Color(0.24, 0.90, 1.0)
	var bg_tint := Color(0.05, 0.16, 0.34, 0.96)
	var alert_on := false

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(c.x, c.y) - 2.0
		var hex := PackedVector2Array()
		for k in 6:
			var a := deg_to_rad(float(k) * 60.0)
			hex.append(Vector2(c.x + cos(a) * r, c.y + sin(a) * r))
		var bg_c := Color(0.32, 0.05, 0.06, 0.96) if alert_on else bg_tint
		var bd_c := Color(1.0, 0.30, 0.22) if alert_on else Color(1.0, 0.84, 0.24)
		draw_colored_polygon(hex, bg_c)
		hex.append(hex[0])
		draw_polyline(hex, bd_c, 2.2, true)
		var inner := PackedVector2Array()
		for k in 6:
			var a := deg_to_rad(float(k) * 60.0)
			inner.append(Vector2(c.x + cos(a) * (r - 4.0), c.y + sin(a) * (r - 4.0)))
		inner.append(inner[0])
		draw_polyline(inner, Color(accent_col.r, accent_col.g, accent_col.b, 0.72), 1.2, true)
		var fnt := GlbLoaderUtil.get_font(true)
		var sz_top := fnt.get_string_size("S.P.D", HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		draw_string(fnt, Vector2(c.x - sz_top.x * 0.5, c.y - 4.0), "S.P.D", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.86, 0.95, 1.0))
		var sz_num := fnt.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		draw_string(fnt, Vector2(c.x - sz_num.x * 0.5, c.y + 9.0), badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.28))


class SpdSegmentedGauge extends Control:
	## Backlit Sci-Fi Tactical Segmented Gauge with Delayed Damage Ghost Trail, Specular Gloss & Ready Threshold Pin!
	var value := 100.0
	var max_value := 100.0
	var ghost_value := 100.0
	var fill_color := Color(0.18, 0.88, 0.56)
	var ghost_color := Color(1.0, 0.32, 0.22, 0.85)
	var bg_color := Color(0.05, 0.10, 0.18, 0.94)
	var border_color := Color(0.22, 0.54, 0.80, 0.72)
	var segments := 10
	var threshold_ratio := -1.0 # e.g. 0.70 for Vega Impulse, 0.40 for Volcanic Buster
	var ready_pulse := 0.0
	var _initialized := false

	func set_values(val: float, max_v: float, col: Color, thresh: float = -1.0) -> void:
		var mv := maxf(1.0, max_v)
		var v := clampf(val, 0.0, mv)
		if not _initialized:
			_initialized = true
			ghost_value = v
		var changed := absf(v - value) > 0.01 or absf(mv - max_value) > 0.01 or col != fill_color or absf(thresh - threshold_ratio) > 0.005
		if v > ghost_value:
			ghost_value = v
		value = v
		max_value = mv
		fill_color = col
		threshold_ratio = thresh
		if changed:
			queue_redraw()

	func step_gauge(delta: float, pulse_val: float = 0.0) -> void:
		var dirty := false
		if ghost_value > value + 0.05:
			ghost_value = lerpf(ghost_value, value, clampf(delta * 4.5, 0.0, 1.0))
			if absf(ghost_value - value) < 0.2:
				ghost_value = value
			dirty = true
		if threshold_ratio > 0.0 and (value / maxf(1.0, max_value)) >= threshold_ratio:
			if absf(pulse_val - ready_pulse) > 0.04:
				ready_pulse = pulse_val
				dirty = true
		elif ready_pulse > 0.001:
			ready_pulse = 0.0
			dirty = true
		if dirty:
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 4.0 or r.size.y < 3.0:
			return
		var ratio := clampf(value / maxf(1.0, max_value), 0.0, 1.0)
		var g_ratio := clampf(ghost_value / maxf(1.0, max_value), 0.0, 1.0)
		draw_rect(r, bg_color)

		# Delayed damage ghost trail
		if g_ratio > ratio + 0.003:
			draw_rect(Rect2(1.0, 1.0, maxf(0.0, (r.size.x - 2.0) * g_ratio), r.size.y - 2.0), ghost_color)

		# Primary backlit fill + glossy top highlight sheen
		var fw := maxf(0.0, (r.size.x - 2.0) * ratio)
		if fw > 0.5:
			var fc := fill_color.lightened(ready_pulse * 0.22)
			draw_rect(Rect2(1.0, 1.0, fw, r.size.y - 2.0), fc)
			draw_rect(Rect2(1.0, 1.0, fw, maxf(2.0, (r.size.y - 2.0) * 0.36)), Color(1.0, 1.0, 1.0, 0.24 + ready_pulse * 0.14))

		# Clean tactical segment divider notches (batched into 1 draw_multiline call instead of 10-12 draw_line calls!)
		if segments > 1:
			var seg_pts := PackedVector2Array()
			seg_pts.resize((segments - 1) * 2)
			for si in range(1, segments):
				var sx := r.size.x * (float(si) / float(segments))
				var oi := (si - 1) * 2
				seg_pts[oi] = Vector2(sx, 1.0)
				seg_pts[oi + 1] = Vector2(sx, r.size.y - 1.0)
			draw_multiline(seg_pts, Color(0.02, 0.05, 0.10, 0.62), 1.2)

		# Ultimate threshold marker pin (70% Vega / 40% Volcanic)
		if threshold_ratio > 0.0 and threshold_ratio < 1.0:
			var tx := r.size.x * threshold_ratio
			var t_met := ratio >= threshold_ratio
			var tc := Color(1.0, 0.94, 0.45, 0.96) if t_met else Color(1.0, 0.82, 0.24, 0.78)
			draw_line(Vector2(tx, 0.0), Vector2(tx, r.size.y), tc, 2.0)

		var bd := Color(1.0, 0.86, 0.28, 0.95) if (ready_pulse > 0.01) else border_color
		draw_rect(r, bd, false, 1.2)


class RadarWidget extends Control:
	var player_pos := Vector3.ZERO
	var player_yaw := 0.0
	var radar_range := 42.0
	var blips: Array[Dictionary] = []
	var sweep_t := 0.0

	func _w2r(wx: float, wz: float, c: Vector2, r: float, cos_y: float, sin_y: float) -> Vector2:
		var dx := wx - player_pos.x
		var dz := wz - player_pos.z
		var rx := dx * cos_y - dz * sin_y
		var rz := dx * sin_y + dz * cos_y
		return c + (Vector2(rx, rz) / radar_range) * r

	func _append_clipped_line(out_pts: PackedVector2Array, p0: Vector2, p1: Vector2, c: Vector2, rad: float) -> void:
		# Zero-allocation circle-clipped segment batcher (collapses ~27 antialiased draw_line calls into 3 batched draw_multiline calls!)
		var d := p1 - p0
		var f := p0 - c
		var a := d.dot(d)
		if a < 1e-5:
			return
		var b := 2.0 * f.dot(d)
		var cc := f.dot(f) - rad * rad
		var disc := b * b - 4.0 * a * cc
		if disc < 0.0:
			return
		var sq := sqrt(disc)
		var inv2a := 0.5 / a
		var t1 := (-b - sq) * inv2a
		var t2 := (-b + sq) * inv2a
		var ta := clampf(t1, 0.0, 1.0)
		var tb := clampf(t2, 0.0, 1.0)
		if tb <= ta + 0.001 or t2 < 0.0 or t1 > 1.0:
			return
		out_pts.append(p0 + d * ta)
		out_pts.append(p0 + d * tb)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(c.x, c.y) - 4.0
		var cos_y := cos(-player_yaw)
		var sin_y := sin(-player_yaw)

		draw_circle(c, r, Color(0.022, 0.062, 0.128, 0.92))

		var clip_r := r - 3.0
		var main_pts := PackedVector2Array()
		var minor_pts := PackedVector2Array()
		for rd in MegaloCityLayout.ROADS:
			var a: Vector2 = rd["a"]; var b: Vector2 = rd["b"]
			var pa := _w2r(a.x, a.y, c, r, cos_y, sin_y)
			var pb := _w2r(b.x, b.y, c, r, cos_y, sin_y)
			if float(rd["w"]) >= 24.0:
				_append_clipped_line(main_pts, pa, pb, c, clip_r)
			else:
				_append_clipped_line(minor_pts, pa, pb, c, clip_r)
		if not minor_pts.is_empty():
			draw_multiline(minor_pts, Color(0.24, 0.84, 1.0, 0.34), 1.5, true)
		if not main_pts.is_empty():
			draw_multiline(main_pts, Color(0.24, 0.84, 1.0, 0.62), 3.0, true)

		var sh := MegaloCityLayout.SHUTO_VIADUCT
		var sh_pts := PackedVector2Array()
		for i in range(sh.size() - 1):
			var p0 := _w2r(sh[i].x, sh[i].y, c, r, cos_y, sin_y)
			var p1 := _w2r(sh[i + 1].x, sh[i + 1].y, c, r, cos_y, sin_y)
			_append_clipped_line(sh_pts, p0, p1, c, clip_r)
		if not sh_pts.is_empty():
			draw_multiline(sh_pts, Color(1.0, 0.78, 0.22, 0.68), 2.0, true)

		var br_pts := PackedVector2Array()
		var ba := _w2r(MegaloCityLayout.BRIDGE_START.x, MegaloCityLayout.BRIDGE_START.y, c, r, cos_y, sin_y)
		var bb := _w2r(MegaloCityLayout.BRIDGE_END.x, MegaloCityLayout.BRIDGE_END.y, c, r, cos_y, sin_y)
		_append_clipped_line(br_pts, ba, bb, c, clip_r)
		if not br_pts.is_empty():
			draw_multiline(br_pts, Color(0.55, 0.94, 1.0, 0.78), 2.4, true)

		var hq_p := _w2r(0.0, 26.0, c, r, cos_y, sin_y)
		if hq_p.distance_to(c) < r - 7.0:
			draw_rect(Rect2(hq_p - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), Color(0.22, 0.86, 1.0, 0.36))
			draw_rect(Rect2(hq_p - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), Color(0.42, 0.96, 1.0, 0.92), false, 1.6)

		draw_arc(c, r, 0.0, TAU, 48, Color(0.18, 0.78, 1.0, 0.82), 2.0)
		draw_arc(c, r * 0.62, 0.0, TAU, 36, Color(0.18, 0.78, 1.0, 0.24), 1.0)
		draw_arc(c, r * 0.30, 0.0, TAU, 24, Color(0.18, 0.78, 1.0, 0.18), 1.0)
		var cross_pts := PackedVector2Array([Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Vector2(c.x, c.y - r), Vector2(c.x, c.y + r)])
		draw_multiline(cross_pts, Color(0.18, 0.78, 1.0, 0.16), 1.0)
		var sw := fmod(-sweep_t * 2.2, TAU)
		draw_line(c, c + Vector2(cos(sw), sin(sw)) * (r - 2.0), Color(0.22, 0.92, 1.0, 0.55), 1.6)

		for b in blips:
			var wp: Vector3 = b["pos"]
			var d := wp - player_pos
			var rx := d.x * cos_y - d.z * sin_y
			var rz := d.x * sin_y + d.z * cos_y
			var v := Vector2(rx, rz) / radar_range
			if v.length() > 0.92:
				v = v.normalized() * 0.92
			var pt := c + v * r
			var col: Color = b["color"]
			var rad: float = b.get("radius", 4.0)
			draw_circle(pt, rad, col)

		var tri := PackedVector2Array([c + Vector2(0, -8), c + Vector2(-5.5, 6), c + Vector2(5.5, 6)])
		draw_colored_polygon(tri, Color(0.95, 0.98, 1.0))


class VisorReticleOverlay extends Control:
	var mode_str := "FOOT_3P" # FOOT_3P, FOOT_1P, MECHA_1P, MECHA_3P, NONE
	var hero_role := "dekamaster"
	var weapon_drawn := false
	var target_in_range := false
	var target_dist := -1.0
	var lock_dist := -1.0
	var mecha_form := 2
	var heading_deg := 0.0
	var alert_lvl := 0.0
	var hitmarker_t := 0.0
	var hitmarker_heavy := false
	var vignette_col := Color(1.0, 0.18, 0.14)
	var vignette_alpha := 0.0
	var reticle_hidden := false
	var boss_bar_visible := false
	var lock_screen_pos := Vector2(-1.0, -1.0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := size * 0.5
		var is_dr := (hero_role == "dekared")
		var hero_base := Color(1.0, 0.34, 0.24, 0.84) if is_dr else Color(0.18, 0.84, 1.0, 0.78)
		var accent := Color(1.0, 0.28, 0.22, 0.88) if alert_lvl > 0.5 else (hero_base if mode_str.begins_with("FOOT_") else Color(0.18, 0.84, 1.0, 0.78))
		var fnt := GlbLoaderUtil.get_font(true)

		# Screen-edge damage / perfect-parry tactile vignette flash!
		if vignette_alpha > 0.005:
			var band := 46.0
			for step_i in 3:
				var f := 1.0 - float(step_i) / 3.0
				var a := vignette_alpha * f * 0.58
				var bw := band * (0.45 + 0.55 * float(step_i) / 2.0)
				var vc := Color(vignette_col.r, vignette_col.g, vignette_col.b, a)
				draw_rect(Rect2(0.0, 0.0, w, bw), vc)
				draw_rect(Rect2(0.0, h - bw, w, bw), vc)
				draw_rect(Rect2(0.0, bw, bw, h - bw * 2.0), vc)
				draw_rect(Rect2(w - bw, bw, bw, h - bw * 2.0), vc)

		if mode_str == "FOOT_1P":
			var corner_len := 64.0
			for sx in [0.0, 1.0]:
				var px := 28.0 if sx == 0.0 else (w - 28.0)
				var dx := corner_len if sx == 0.0 else -corner_len
				draw_line(Vector2(px, 218.0), Vector2(px + dx * 0.55, 218.0), accent, 2.5)
				draw_line(Vector2(px, 218.0), Vector2(px, 278.0), accent, 2.5)
				draw_line(Vector2(px, h - 134.0), Vector2(px + dx * 0.55, h - 134.0), accent, 2.5)
				draw_line(Vector2(px, h - 134.0), Vector2(px, h - 194.0), accent, 2.5)

			var comp_y := 86.0 if boss_bar_visible else 50.0
			draw_rect(Rect2(c.x - 190.0, comp_y, 380.0, 32.0), Color(0.08, 0.03, 0.04, 0.88) if is_dr else Color(0.03, 0.07, 0.13, 0.88))
			draw_rect(Rect2(c.x - 190.0, comp_y, 380.0, 32.0), accent, false, 1.5)
			var dirs := [["N", 0.0], ["NE", 45.0], ["E", 90.0], ["SE", 135.0], ["S", 180.0], ["SW", -135.0], ["W", -90.0], ["NW", -45.0]]
			for item in dirs:
				var diff := wrapf(float(item[1]) - heading_deg, -180.0, 180.0)
				if absf(diff) <= 68.0:
					var tx := c.x + (diff / 68.0) * 168.0
					var lbl_d := str(item[0])
					draw_line(Vector2(tx, comp_y + 2.0), Vector2(tx, comp_y + 8.0), accent, 1.5)
					draw_string(fnt, Vector2(tx - (6.0 if lbl_d.length() == 1 else 10.0), comp_y + 26.0), lbl_d, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.88, 0.28) if absf(diff) < 12.0 else Color(0.92, 0.97, 1.0))
			var tri_c := PackedVector2Array([Vector2(c.x, comp_y + 10.0), Vector2(c.x - 5.0, comp_y), Vector2(c.x + 5.0, comp_y)])
			draw_colored_polygon(tri_c, Color(1.0, 0.85, 0.25, 0.95))

			var rcol := Color(1.0, 0.86, 0.24, 0.96) if (target_in_range or lock_dist > 0.0) else (Color(1.0, 0.44, 0.34, 0.94) if is_dr else Color(0.32, 0.94, 1.0, 0.90))
			var rad_r := 17.0 if (target_in_range or lock_dist > 0.0) else 12.0
			draw_arc(c, rad_r, 0.0, TAU, 24, Color(0.02, 0.04, 0.08, 0.85), 4.5)
			draw_arc(c, rad_r, 0.0, TAU, 24, rcol, 2.2)
			if is_dr and weapon_drawn:
				for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
					var dv := Vector2(cos(ang), sin(ang))
					draw_line(c + dv * (rad_r + 3.0), c + dv * (rad_r + 10.0), Color(0.02, 0.04, 0.08, 0.85), 4.0)
					draw_line(c + dv * (rad_r + 3.0), c + dv * (rad_r + 10.0), rcol, 2.0)
			draw_circle(c, 3.0, Color(0.02, 0.04, 0.08, 0.85))
			draw_circle(c, 2.0, rcol)

		elif mode_str == "FOOT_3P" and not reticle_hidden:
			if is_dr and weapon_drawn:
				# Crisp S.P.D. #01 Dual D-Magnum 3P Tactical Aim Crosshair (44m range readout!)
				var aim_c := lock_screen_pos if lock_screen_pos.x >= 0.0 else c
				var hot := target_in_range or (lock_dist > 0.0 and lock_dist <= 44.0)
				var gcol := Color(1.0, 0.88, 0.28, 0.96) if hot else Color(1.0, 0.42, 0.32, 0.86)
				var dk_g := Color(0.02, 0.04, 0.08, 0.82)
				var gr := 14.0 if hot else 11.0
				draw_arc(aim_c, gr, 0.0, TAU, 24, dk_g, 3.6)
				draw_arc(aim_c, gr, 0.0, TAU, 24, gcol, 1.8)
				for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
					var dv := Vector2(cos(ang), sin(ang))
					draw_line(aim_c + dv * (gr * 0.55), aim_c + dv * (gr + 8.0), dk_g, 3.6)
					draw_line(aim_c + dv * (gr * 0.55), aim_c + dv * (gr + 8.0), gcol, 1.8)
				draw_circle(aim_c, 2.2, gcol)
				if lock_dist > 0.0 and lock_dist <= 46.0:
					var dtag := "%dm · D-MAGNUM" % int(lock_dist)
					var dsz := fnt.get_string_size(dtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
					var bx := aim_c.x + gr + 14.0
					var by := aim_c.y - 9.0
					draw_rect(Rect2(bx - 5.0, by - 1.0, dsz.x + 10.0, 17.0), Color(0.10, 0.02, 0.03, 0.86))
					draw_rect(Rect2(bx - 5.0, by - 1.0, dsz.x + 10.0, 17.0), gcol, false, 1.1)
					draw_string(fnt, Vector2(bx, by + 11.0), dtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, gcol)
			elif lock_dist > 0.0 and lock_screen_pos.x >= 0.0:
				var lcol := Color(0.32, 0.94, 1.0, 0.92)
				draw_arc(lock_screen_pos, 14.0, 0.0, TAU, 20, Color(0.02, 0.04, 0.08, 0.80), 3.4)
				draw_arc(lock_screen_pos, 14.0, 0.0, TAU, 20, lcol, 1.6)
				var mtag := "%dm" % int(lock_dist)
				draw_string(fnt, lock_screen_pos + Vector2(18.0, 4.0), mtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.90, 0.34))

		elif (mode_str == "MECHA_1P" or mode_str == "MECHA_3P") and not reticle_hidden:
			var rc := c
			if mode_str == "MECHA_3P":
				rc = lock_screen_pos if lock_screen_pos.x >= 0.0 else Vector2(c.x, h * 0.40)
			var rr := 48.0 if mode_str == "MECHA_1P" else 34.0
			var dk := Color(0.015, 0.035, 0.075, 0.78)
			# High-contrast dark outline backing so reticle pops even over sunlit white armor!
			draw_arc(rc, rr, 0.0, TAU, 40, dk, 4.4)
			draw_arc(rc, rr, 0.0, TAU, 40, accent, 2.0)
			draw_arc(rc, rr * 0.45, 0.0, TAU, 28, dk, 3.6)
			draw_arc(rc, rr * 0.45, 0.0, TAU, 28, Color(1.0, 0.86, 0.24, 0.92), 1.6)
			for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
				var dir := Vector2(cos(ang), sin(ang))
				draw_line(rc + dir * (rr * 0.55), rc + dir * (rr * 1.28), dk, 4.4)
				draw_line(rc + dir * (rr * 0.55), rc + dir * (rr * 1.28), accent, 2.0)
			if mode_str == "MECHA_1P":
				for sx in [-1.0, 1.0]:
					draw_line(rc + Vector2(sx * 90.0, 0.0), rc + Vector2(sx * 165.0, 0.0), Color(0.20, 0.82, 1.0, 0.55), 2.0)
					draw_line(rc + Vector2(sx * 105.0, -36.0), rc + Vector2(sx * 145.0, -36.0), Color(0.20, 0.82, 1.0, 0.36), 1.5)
					draw_line(rc + Vector2(sx * 105.0,  36.0), rc + Vector2(sx * 145.0,  36.0), Color(0.20, 0.82, 1.0, 0.36), 1.5)
			# Crisp tactical range tag with clean 14px clearance past outer reticle tick!
			if target_dist > 0.0 and target_dist < 420.0:
				var in_melee := (mecha_form == 2 and target_dist < 90.0)
				var r_tag := "%dm · %s" % [int(target_dist), "CẬN CHIẾN 5 ĐÒN" if in_melee else ("PHÁO LASER" if mecha_form == 2 else "KHÓA BẮN")]
				var r_tc := Color(1.0, 0.88, 0.30, 0.96) if in_melee else Color(0.45, 0.94, 1.0, 0.94)
				var t_sz := fnt.get_string_size(r_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
				var bx := rc.x + rr * 1.28 + 14.0
				var by := rc.y - 10.0
				draw_rect(Rect2(bx - 6.0, by - 2.0, t_sz.x + 12.0, 19.0), Color(0.018, 0.052, 0.110, 0.86))
				draw_rect(Rect2(bx - 6.0, by - 2.0, t_sz.x + 12.0, 19.0), Color(r_tc.r, r_tc.g, r_tc.b, 0.72), false, 1.2)
				draw_string(fnt, Vector2(bx, by + 12.0), r_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, r_tc)

		# Tactile Tokusatsu X-Hitmarker at center screen (hidden when detached cinematic/QA camera is active!)
		if hitmarker_t > 0.005 and not reticle_hidden:
			var ha := clampf(hitmarker_t / 0.22, 0.0, 1.0)
			var expand := (1.0 - ha) * (10.0 if hitmarker_heavy else 6.0)
			var inner_r := 7.0 + expand
			var outer_r := (19.0 if hitmarker_heavy else 14.0) + expand
			var hcol := Color(1.0, 0.86, 0.24, ha) if hitmarker_heavy else Color(0.95, 0.99, 1.0, ha)
			var thick := 3.0 if hitmarker_heavy else 2.2
			for ang_deg in [45.0, 135.0, 225.0, 315.0]:
				var d := Vector2(cos(deg_to_rad(ang_deg)), sin(deg_to_rad(ang_deg)))
				draw_line(c + d * inner_r, c + d * outer_r, Color(0.02, 0.04, 0.08, ha * 0.85), thick + 2.0, true)
				draw_line(c + d * inner_r, c + d * outer_r, hcol, thick, true)


var _gameplay_hud_root: Control
var _overlay: VisorReticleOverlay
var _radar: RadarWidget
var _lbl_radar_hdr: Label
var _badge_crest: SpdBadgeCrest
var _stat_style: StyleBoxFlat
var _lbl_title: Label
var _lbl_sub: Label
var _gauge_hp: SpdSegmentedGauge
var _lbl_hp: Label
var _gauge_energy: SpdSegmentedGauge
var _lbl_energy: Label
var _lbl_mode_badge: Label
var _lbl_buff_line: Label
var _lbl_mouse_hint: Label
var _panel_combo: PanelContainer
var _lbl_combo: Label
var _panel_hq_floors: PanelContainer
var _lbl_hq_title: Label
var _lbl_hq_rows: Array[Label] = []
var _panel_bridge: PanelContainer
var _lbl_bridge_title: Label
var _lbl_bridge_body: Label
var _panel_skills: HBoxContainer
var _skill_cards: Array[Dictionary] = []
var _lbl_prompt: Label
var _panel_prompt: PanelContainer
var _lbl_voice: Label
var _panel_voice: PanelContainer
var _rtl_controls_l1: RichTextLabel
var _rtl_controls_l2: RichTextLabel
var _last_ctrl_l1 := ""
var _last_ctrl_l2 := ""

# Unified Top-Center Stack (Dock + Optional 1P Compass Spacer + Giant Boss HP Bar + Alert Banner!)
var _top_compass_spacer: Control
var _panel_boss_bar: PanelContainer
var _lbl_boss_name: Label
var _lbl_boss_hp: Label
var _gauge_boss: SpdSegmentedGauge
var _panel_alert: PanelContainer
var _lbl_alert: Label

var _panel_stat: PanelContainer
var _tc_stack: VBoxContainer
var _tr_box: VBoxContainer
var _bot_stack: VBoxContainer
var _panel_ctrl: PanelContainer
var _panel_qa: PanelContainer
var _lbl_qa_info: Label
var _panel_help_modal: Control
var _fade_rect: ColorRect
var _ruby_flash_rect: ColorRect
var _panel_tf_bar: PanelContainer
var _lbl_tf_bar: Label
var _cinema_mode_active := false
var _cinema_clean_film := false
var _cinema_top_bar: PanelContainer
var _cinema_bot_bar: PanelContainer
var _cinema_top_style: StyleBoxFlat
var _lbl_cinema_title: Label
var _lbl_cinema_sub: Label
var _lbl_cinema_slate: Label
var _cinema_prog_bar: ProgressBar
var _lbl_cinema_status: Label
var _lbl_cinema_orbit_hint: Label
var _btn_tf_cam: Button
var _btn_tf_spd: Button
var _btn_tf_pause: Button
var _btn_tf_clean: Button
var _btn_tf_skip: Button
var tactical_map: SpdTacticalMap

# Context-Aware Top-Center S.P.D. Quick Dock
var _panel_form_dock: PanelContainer
var _dock_form_btns: Array[Button] = []
var _dock_foot_group: HBoxContainer
var _dock_foot_btns: Array[Button] = []
var _dock_mecha_group: HBoxContainer
var _dock_mecha_btns: Array[Button] = []
var _dock_btn_light: Button
var _dock_btn_ost: Button
var _dock_btn_monsters: Button
var _dock_btn_boss: Button
var _dock_btn_help: Button
var _dock_btn_role: Button
var _dock_btn_dkr_ai: Button
var _dock_btn_hangar: Button
var _dock_btn_gattai: Button

# Pre-Game S.P.D. Role-Selection Hub Overlay (DekaMaster #100 vs DekaRed #01)
var _panel_role_hub: Control
var _role_selected := "dekamaster"
var _role_hub_midgame := false
var _role_spawn_preset := "hub_plaza" # "hub_plaza" | "hq_f1" | "hq_f5" | "arena" | "mecha_robo" | "keep_pos"
var _role_mode_preset := "sandbox"    # "sandbox" | "peaceful" | "episode" | "hyakunin"
var _role_card_styles: Dictionary = {}
var _role_card_tags: Dictionary = {}
var _role_spawn_btns: Dictionary = {}
var _role_mode_btns: Dictionary = {}
var _role_hub_btn_light: Button
var _role_hub_btn_ost: Button
var _role_hub_btn_back: Button
var _role_hub_btn_orbit: Button
var _role_hub_spawn_row: HBoxContainer
var _lbl_role_selected_bar: Label
var _btn_role_deploy: Button
var _role_deploy_style: StyleBoxFlat

# Dynamic [F4] Controls Help Role Section (switches seamlessly between DekaMaster #100 & DekaRed #01!)
var _help_active_role := "dekamaster"
var _help_sec1_title: Label
var _help_sec1_rows_box: VBoxContainer
var _help_btn_dm: Button
var _help_btn_dr: Button
var _help_sec1_card: PanelContainer
var _help_sec1_sep: ColorRect

# Judgement Court & Mission / Clear Cards
var _panel_judgement: PanelContainer
var _judge_o_panel: PanelContainer
var _judge_x_panel: PanelContainer
var _lbl_judge_o: Label
var _lbl_judge_x: Label
var _lbl_judge_verdict: Label
var _panel_mission: PanelContainer
var _lbl_mission_title: Label
var _lbl_mission_body: Label
var _bar_mission: ProgressBar
var _panel_clear: PanelContainer
var _lbl_clear_rank: Label
var _lbl_clear_stats: Label
var max_combo_session := 0

var _voice_timer := 0.0
var _combo_timer := 0.0
var _combo_count := 0
var _combo_dmg := 0.0
var _last_atk_name := ""
var _dock_cache_key := ""
var _badge_cache_key := ""
var _hq_floors_cache_key := ""
var _cinema_pause_cache := -1
var _mouse_cache := -1
var _pulse_time := 0.0
var _sb_judge_o_lit: StyleBoxFlat
var _sb_judge_o_dim: StyleBoxFlat
var _sb_judge_x_lit: StyleBoxFlat
var _sb_judge_x_dim: StyleBoxFlat

var _radar_redraw_accum := 0.0
var _last_ov_mode := ""
var _last_ov_role := ""
var _last_ov_wep := false
var _last_ov_hdg := -999.0
var _last_ov_rng := false
var _last_ov_al := -1.0
var _last_ov_dist := -999
var _last_ov_lock_dist := -999
var _last_ov_boss_vis := false


func _ready() -> void:
	layer = 10
	_build_ui()


func _mk_label(txt: String, sz: int, col: Color, bold: bool = false, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", GlbLoaderUtil.get_font(bold))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _mk_rich_keystrip(sz: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", GlbLoaderUtil.get_font(false))
	r.add_theme_font_override("bold_font", GlbLoaderUtil.get_font(true))
	r.add_theme_font_size_override("normal_font_size", sz)
	r.add_theme_font_size_override("bold_font_size", sz)
	r.add_theme_color_override("default_color", Color(0.86, 0.94, 1.0))
	return r


func _format_keystrip_bbcode(raw: String) -> String:
	## Colorizes every [KEY] token in crisp S.P.D. gold and bullets in tactical cyan for 0.2s scannability!
	var out := raw
	out = out.replace(" · ", "  [color=#4CA6D8]·[/color]  ")
	var res := ""
	var i := 0
	var n := out.length()
	while i < n:
		var ch := out.substr(i, 1)
		if ch == "[" and not out.substr(i, 7).begins_with("[color=") and not out.substr(i, 8).begins_with("[/color]"):
			var close_i := out.find("]", i + 1)
			if close_i > i:
				var token := out.substr(i, close_i - i + 1)
				res += "[color=#FFE45C][b]%s[/b][/color]" % token
				i = close_i + 1
				continue
		res += ch
		i += 1
	return "[center]%s[/center]" % res


func _set_keystrip(l1: String, l2: String) -> void:
	if l1 != _last_ctrl_l1:
		_last_ctrl_l1 = l1
		_rtl_controls_l1.text = _format_keystrip_bbcode(l1)
	if l2 != _last_ctrl_l2:
		_last_ctrl_l2 = l2
		_rtl_controls_l2.text = _format_keystrip_bbcode(l2)
	_rtl_controls_l2.visible = (l2 != "")


func _mk_bar(fill_col: Color, bg_col: Color, h: int = 12) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(182, h)
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = bg_col
	sb_bg.border_color = Color(0.18, 0.42, 0.66, 0.55)
	sb_bg.set_border_width_all(1)
	sb_bg.set_corner_radius_all(3)
	sb_bg.corner_detail = 4
	var sb_fg := StyleBoxFlat.new()
	sb_fg.bg_color = fill_col
	sb_fg.set_corner_radius_all(3)
	sb_fg.corner_detail = 4
	pb.add_theme_stylebox_override("background", sb_bg)
	pb.add_theme_stylebox_override("fill", sb_fg)
	return pb


func _style_dock_btn(b: Button, active: bool, accent: Color = Color(0.24, 0.88, 1.0)) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.28, 0.94) if active else Color(0.04, 0.09, 0.18, 0.88)
	sb.border_color = accent if active else Color(0.20, 0.52, 0.78, 0.62)
	sb.set_border_width_all(2 if active else 1)
	sb.set_corner_radius_all(5)
	sb.corner_detail = 4
	sb.content_margin_left = 4; sb.content_margin_right = 4; sb.content_margin_top = 3; sb.content_margin_bottom = 3
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.09, 0.22, 0.38, 0.96)
	sb_h.border_color = Color(1.0, 0.86, 0.26)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_h)
	b.add_theme_color_override("font_color", accent if active else Color(0.86, 0.93, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.55))


func _mk_dock_btn(txt: String, action_id: String, accent: Color = Color(0.24, 0.88, 1.0)) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	b.add_theme_font_size_override("font_size", 10)
	_style_dock_btn(b, false, accent)
	b.pressed.connect(func(): qa_action_requested.emit(action_id))
	return b


func _mk_skill_card(slot_idx: int) -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(146, 0)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.028, 0.068, 0.135, 0.90)
	st.border_color = Color(0.22, 0.82, 1.0, 0.85)
	st.border_width_left = 3; st.border_width_top = 1; st.border_width_right = 1; st.border_width_bottom = 2
	st.set_corner_radius_all(6)
	st.content_margin_left = 8; st.content_margin_right = 8; st.content_margin_top = 5; st.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 6)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_hb)

	var key_p := PanelContainer.new()
	key_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k_st := StyleBoxFlat.new()
	k_st.bg_color = Color(0.08, 0.22, 0.38, 0.96)
	k_st.border_color = Color(0.32, 0.90, 1.0, 0.90)
	k_st.set_border_width_all(1)
	k_st.set_corner_radius_all(4)
	k_st.content_margin_left = 5; k_st.content_margin_right = 5; k_st.content_margin_top = 1; k_st.content_margin_bottom = 1
	key_p.add_theme_stylebox_override("panel", k_st)
	top_hb.add_child(key_p)

	var lbl_key := _mk_label("LMB", 10, Color(1.0, 0.92, 0.38), true)
	key_p.add_child(lbl_key)

	var lbl_state := _mk_label("SẴN SÀNG", 10, Color(0.32, 0.96, 0.72), true)
	lbl_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_hb.add_child(lbl_state)

	var lbl_name := _mk_label("VEGA SLASH", 11, Color(0.94, 0.98, 1.0), true)
	vb.add_child(lbl_name)

	# Visual 4px Cooldown / Ultimate Charge Progress Strip snugly anchored to bottom of each Skill Card!
	var prog_bg := ColorRect.new()
	prog_bg.custom_minimum_size = Vector2(0, 4)
	prog_bg.color = Color(0.14, 0.22, 0.34, 0.94)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(prog_bg)
	var prog_fill := ColorRect.new()
	prog_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	prog_fill.anchor_right = 1.0
	prog_fill.color = Color(0.24, 0.90, 1.0, 0.95)
	prog_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_bg.add_child(prog_fill)

	var entry := {
		"card": card, "style": st, "key_style": k_st,
		"key": lbl_key, "state": lbl_state, "name": lbl_name,
		"prog_fill": prog_fill, "action_id": "", "hovered": false,
		"cache_key": "",
	}
	card.mouse_entered.connect(func(): entry["hovered"] = true)
	card.mouse_exited.connect(func(): entry["hovered"] = false)
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var aid: String = str(entry["action_id"])
			if aid != "":
				qa_action_requested.emit(aid)
	)
	return entry


func _set_lbl(lb: Label, txt: String) -> void:
	if lb != null and lb.text != txt:
		lb.text = txt


func _set_skill_card(idx: int, vis: bool, key_txt: String, name_txt: String, state_txt: String, accent: Color, active_or_ready: bool, fill_frac: float = 1.0, action_id: String = "", pulse_ready: bool = false) -> void:
	if idx < 0 or idx >= _skill_cards.size():
		return
	var d: Dictionary = _skill_cards[idx]
	var card: PanelContainer = d["card"]
	if card.visible != vis:
		card.visible = vis
	if not vis:
		return
	var hov: bool = bool(d["hovered"])
	var pulsing := pulse_ready and active_or_ready
	var ff_q := int(round(clampf(fill_frac, 0.0, 1.0) * 200.0))
	var ck := "%s|%s|%s|%d|%d|%d|%d|%s|%d" % [key_txt, name_txt, state_txt, accent.to_rgba32(), 1 if active_or_ready else 0, 1 if hov else 0, ff_q, action_id, 1 if pulsing else 0]
	var st: StyleBoxFlat = d["style"]
	var k_st: StyleBoxFlat = d["key_style"]
	var pf: ColorRect = d["prog_fill"]
	var l_st: Label = d["state"]
	if ck != str(d["cache_key"]):
		d["cache_key"] = ck
		d["action_id"] = action_id
		d["pulse_q"] = -1
		_set_lbl(d["key"] as Label, key_txt)
		_set_lbl(d["name"] as Label, name_txt)
		_set_lbl(l_st, state_txt)
		pf.anchor_right = clampf(fill_frac, 0.0, 1.0)
		l_st.self_modulate = Color.WHITE
		if active_or_ready:
			var bc := Color(1.0, 0.90, 0.36) if hov else accent
			st.border_color = bc
			st.bg_color = Color(0.06, 0.14, 0.26, 0.95) if hov else Color(0.032, 0.080, 0.160, 0.92)
			k_st.border_color = bc
			l_st.add_theme_color_override("font_color", bc)
			(d["name"] as Label).add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))
			pf.color = bc
		else:
			st.border_color = Color(0.36, 0.54, 0.72, 0.85) if hov else Color(0.24, 0.34, 0.46, 0.72)
			st.bg_color = Color(0.035, 0.065, 0.125, 0.88) if hov else Color(0.025, 0.048, 0.095, 0.84)
			k_st.border_color = Color(0.34, 0.46, 0.58, 0.75)
			l_st.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
			(d["name"] as Label).add_theme_color_override("font_color", Color(0.80, 0.86, 0.94))
			pf.color = Color(1.0, 0.72, 0.22, 0.95) if pulse_ready else Color(accent.r * 0.82, accent.g * 0.82, accent.b * 0.82, 0.90)
	if pulsing and not hov:
		# Lightweight pulse update: mutates cached StyleBox & self_modulate with ZERO theme-override notifications!
		var pulse_q := int(_pulse_time * 12.0)
		if pulse_q != int(d.get("pulse_q", -1)):
			d["pulse_q"] = pulse_q
			var glow := (0.5 + 0.5 * sin(_pulse_time * 6.5)) * 0.25
			var bc := accent.lightened(glow)
			st.border_color = bc
			st.bg_color = Color(0.032 + glow * 0.14, 0.080 + glow * 0.08, 0.160, 0.92)
			k_st.border_color = bc
			pf.color = bc
			l_st.self_modulate = Color(1.0 + glow * 0.45, 1.0 + glow * 0.45, 1.0 + glow * 0.45, 1.0)


func _build_ui() -> void:
	# 0. Dedicated Gameplay HUD Root (clean single-switch visibility for modals -> ZERO stuck panels!)
	_gameplay_hud_root = Control.new()
	_gameplay_hud_root.name = "GameplayHudRoot"
	_gameplay_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameplay_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gameplay_hud_root)

	# 1. Fullscreen Visor, Hitmarker, Range Etch & Vignette Overlay
	_overlay = VisorReticleOverlay.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_hud_root.add_child(_overlay)

	# 2. Top-Left S.P.D. Tactical Telemetry Panel (Crest + Segmented Gauges + Mouse Mode Indicator!)
	var p_stat := PanelContainer.new()
	_panel_stat = p_stat
	p_stat.position = Vector2(14, 12)
	p_stat.custom_minimum_size = Vector2(336, 0)
	_stat_style = StyleBoxFlat.new()
	_stat_style.bg_color = Color(0.024, 0.058, 0.122, 0.88)
	_stat_style.border_color = Color(0.22, 0.84, 1.0, 0.88)
	_stat_style.border_width_left = 4; _stat_style.border_width_top = 1; _stat_style.border_width_right = 1; _stat_style.border_width_bottom = 2
	_stat_style.set_corner_radius_all(8)
	_stat_style.content_margin_left = 10; _stat_style.content_margin_right = 12; _stat_style.content_margin_top = 8; _stat_style.content_margin_bottom = 8
	p_stat.add_theme_stylebox_override("panel", _stat_style)
	_gameplay_hud_root.add_child(p_stat)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p_stat.add_child(vb)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 9)
	vb.add_child(hdr_hb)

	_badge_crest = SpdBadgeCrest.new()
	_badge_crest.custom_minimum_size = Vector2(52, 52)
	hdr_hb.add_child(_badge_crest)

	var hdr_txt_vb := VBoxContainer.new()
	hdr_txt_vb.add_theme_constant_override("separation", 1)
	hdr_hb.add_child(hdr_txt_vb)

	_lbl_title = _mk_label("S.P.D. #100  ·  DEKAMASTER", 18, Color(0.36, 0.94, 1.0), true)
	hdr_txt_vb.add_child(_lbl_title)
	_lbl_sub = _mk_label("VŨ KHÍ: TAY KHÔNG  |  3P HÀNH ĐỘNG", 12, Color(0.86, 0.94, 1.0), false)
	hdr_txt_vb.add_child(_lbl_sub)
	_lbl_mouse_hint = _mk_label("CHUỘT: TỰ DO BẤM HUD [LMB Khóa]", 10, Color(1.0, 0.86, 0.32), true)
	hdr_txt_vb.add_child(_lbl_mouse_hint)

	_lbl_hp = _mk_label("GIÁP CHỈ HUY HP: 1000 / 1000", 12, Color(0.54, 0.98, 0.76), true)
	vb.add_child(_lbl_hp)
	_gauge_hp = SpdSegmentedGauge.new()
	_gauge_hp.custom_minimum_size = Vector2(246, 14)
	_gauge_hp.segments = 10
	vb.add_child(_gauge_hp)

	_lbl_energy = _mk_label("VEGA GAUGE: 55%", 12, Color(1.0, 0.86, 0.28), true)
	vb.add_child(_lbl_energy)
	_gauge_energy = SpdSegmentedGauge.new()
	_gauge_energy.custom_minimum_size = Vector2(246, 12)
	_gauge_energy.segments = 10
	_gauge_energy.threshold_ratio = 0.70
	_gauge_energy.ghost_color = Color(1.0, 0.92, 0.55, 0.65)
	vb.add_child(_gauge_energy)

	_lbl_mode_badge = _mk_label("TRẠNG THÁI: Sẵn Sàng | 0.0 m/s", 12, Color(0.76, 0.90, 1.0), false)
	vb.add_child(_lbl_mode_badge)

	_lbl_buff_line = _mk_label("", 11, Color(1.0, 0.88, 0.30), true)
	_lbl_buff_line.visible = false
	vb.add_child(_lbl_buff_line)

	# 2B & 3. Unified Top-Center Stack (Quick Dock + 1P Compass Spacer + Giant Boss 75m HP Bar + Alert Banner -> 0 overlap!)
	var tc_stack := VBoxContainer.new()
	_tc_stack = tc_stack
	tc_stack.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tc_stack.offset_top = 10
	tc_stack.add_theme_constant_override("separation", 6)
	tc_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_hud_root.add_child(tc_stack)

	_panel_form_dock = PanelContainer.new()
	_panel_form_dock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_form_dock.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.024, 0.060, 0.125, 0.90), Color(0.22, 0.84, 1.0, 0.85), 8, 2, 5))
	tc_stack.add_child(_panel_form_dock)
	var dock_hb := HBoxContainer.new()
	dock_hb.add_theme_constant_override("separation", 2)
	_panel_form_dock.add_child(dock_hb)

	var form_cols := [Color(0.24, 0.88, 1.0), Color(0.22, 1.0, 0.56), Color(1.0, 0.80, 0.24), Color(1.0, 0.34, 0.24)]
	var form_defs := [["[1] HQ", "form_switch_0"], ["[2] CRAWL", "form_switch_1"], ["[3] ROBO", "form_switch_2"], ["[4] 45M", "pilot_dekaranger_45m"]]
	for fi in 4:
		var fb := _mk_dock_btn(form_defs[fi][0], form_defs[fi][1], form_cols[fi])
		dock_hb.add_child(fb)
		_dock_form_btns.append(fb)
	_dock_btn_dkr_ai = _mk_dock_btn("[S+4] AI", "toggle_dekaranger_ai", Color(1.0, 0.62, 0.22))
	dock_hb.add_child(_dock_btn_dkr_ai)
	_dock_btn_hangar = _mk_dock_btn("[5] KHO 5X", "toggle_5bay_hangar", Color(0.26, 0.90, 1.0))
	dock_hb.add_child(_dock_btn_hangar)
	_dock_btn_gattai = _mk_dock_btn("[C] GATTAI", "toggle_gattai_split", Color(1.0, 0.82, 0.22))
	dock_hb.add_child(_dock_btn_gattai)
	var b_cine := _mk_dock_btn("[F5] CINE", "cinema_full_showcase", Color(1.0, 0.34, 0.28))
	b_cine.tooltip_text = "Xem chuỗi Biến Hình 3 Dạng chuẩn phim Toei 2.35:1 [F5]"
	dock_hb.add_child(b_cine)

	dock_hb.add_child(_mk_label("|", 11, Color(0.26, 0.72, 0.96, 0.65), true))

	_dock_foot_group = HBoxContainer.new()
	_dock_foot_group.add_theme_constant_override("separation", 3)
	dock_hb.add_child(_dock_foot_group)
	for md in [["[F2] TẬP", "mode_episode", Color(1.0, 0.84, 0.24)], ["[F3] 1v100", "mode_hyakunin", Color(1.0, 0.36, 0.28)]]:
		var mb := _mk_dock_btn(md[0], md[1], md[2])
		_dock_foot_group.add_child(mb)
		_dock_foot_btns.append(mb)

	_dock_mecha_group = HBoxContainer.new()
	_dock_mecha_group.add_theme_constant_override("separation", 2)
	_dock_mecha_group.visible = false
	dock_hb.add_child(_dock_mecha_group)
	for mm in [["[F2] EP", "mode_episode", Color(1.0, 0.84, 0.24)], ["[V] CAM", "toggle_cam", Color(0.32, 0.92, 1.0)], ["[C] LÁI", "toggle_cockpit_cam", Color(0.32, 0.92, 1.0)], ["[B] CÒI", "toggle_alert_siren", Color(1.0, 0.34, 0.26)], ["[E] GHẾ", "toggle_bridge_walk", Color(1.0, 0.84, 0.28)]]:
		var mmb := _mk_dock_btn(mm[0], mm[1], mm[2])
		_dock_mecha_group.add_child(mmb)
		_dock_mecha_btns.append(mmb)

	dock_hb.add_child(_mk_label("|", 11, Color(0.26, 0.72, 0.96, 0.65), true))

	# Pass 10 Always-Visible Independent Enemy Toggles (Compact width -> >= 24px clean margin from Top-Left & Top-Right HUD!)
	_dock_btn_monsters = _mk_dock_btn("[F7] QUÁI", "toggle_monsters", Color(1.0, 0.62, 0.20))
	dock_hb.add_child(_dock_btn_monsters)
	_dock_btn_boss = _mk_dock_btn("[F8] BOSS", "toggle_giant_boss", Color(1.0, 0.30, 0.26))
	dock_hb.add_child(_dock_btn_boss)

	dock_hb.add_child(_mk_label("|", 11, Color(0.26, 0.72, 0.96, 0.65), true))

	dock_hb.add_child(_mk_dock_btn("[M] MAP", "toggle_map", Color(0.30, 0.92, 1.0)))
	_dock_btn_light = _mk_dock_btn("[L] NGÀY", "toggle_day_night", Color(1.0, 0.86, 0.30))
	dock_hb.add_child(_dock_btn_light)
	_dock_btn_ost = _mk_dock_btn("[F6] OST", "toggle_bgm", Color(0.32, 0.96, 0.66))
	dock_hb.add_child(_dock_btn_ost)
	_dock_btn_role = _mk_dock_btn("[F9] NV", "open_role_hub", Color(1.0, 0.36, 0.28))
	dock_hb.add_child(_dock_btn_role)
	_dock_btn_help = _mk_dock_btn("[F4] ?", "toggle_controls_help", Color(1.0, 0.86, 0.28))
	dock_hb.add_child(_dock_btn_help)
	dock_hb.add_child(_mk_dock_btn("[F1] QA", "toggle_qa_panel", Color(0.82, 0.90, 1.0)))

	# Dynamic Spacer reserving y=52..84 for FOOT_1P Visor Compass Tape!
	_top_compass_spacer = Control.new()
	_top_compass_spacer.custom_minimum_size = Vector2(0, 38)
	_top_compass_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_compass_spacer.visible = false
	tc_stack.add_child(_top_compass_spacer)

	# Cinematic Giant Boss 75m Tactical Health Bar!
	_panel_boss_bar = PanelContainer.new()
	_panel_boss_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_boss_bar.custom_minimum_size = Vector2(540, 0)
	_panel_boss_bar.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.10, 0.024, 0.036, 0.90), Color(1.0, 0.30, 0.22, 0.90), 8, 2, 7))
	_panel_boss_bar.visible = false
	tc_stack.add_child(_panel_boss_bar)
	var b_vb := VBoxContainer.new()
	b_vb.add_theme_constant_override("separation", 3)
	_panel_boss_bar.add_child(b_vb)
	var b_hdr := HBoxContainer.new()
	b_vb.add_child(b_hdr)
	_lbl_boss_name = _mk_label("MỤC TIÊU CẤP S · ĐẠI THẦN LONG DAIJINRYUU (82M)", 12, Color(1.0, 0.84, 0.30), true)
	_lbl_boss_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_hdr.add_child(_lbl_boss_name)
	_lbl_boss_hp = _mk_label("5000 / 5000 · 187m", 12, Color(1.0, 0.72, 0.64), true)
	b_hdr.add_child(_lbl_boss_hp)
	_gauge_boss = SpdSegmentedGauge.new()
	_gauge_boss.custom_minimum_size = Vector2(518, 12)
	_gauge_boss.segments = 12
	_gauge_boss.bg_color = Color(0.14, 0.03, 0.04, 0.94)
	_gauge_boss.border_color = Color(1.0, 0.36, 0.24, 0.85)
	_gauge_boss.ghost_color = Color(1.0, 0.88, 0.36, 0.90)
	b_vb.add_child(_gauge_boss)

	# Emergency Alert Banner
	_panel_alert = PanelContainer.new()
	_panel_alert.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_alert.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.45, 0.04, 0.04, 0.92), Color(1.0, 0.28, 0.20), 8, 2, 8))
	_panel_alert.visible = false
	tc_stack.add_child(_panel_alert)
	_lbl_alert = _mk_label("BÁO ĐỘNG ĐỎ S.P.D. · VOLCANIC BUSTER 60 TRIỆU MÃ LỰC", 14, Color(1.0, 0.92, 0.86), true)
	_lbl_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_alert.add_child(_lbl_alert)

	# 4. Top-Right Mini-Radar (click opens [M] Map!) + Adaptive Context Cards
	var tr_box := VBoxContainer.new()
	_tr_box = tr_box
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr_box.offset_left = -216
	tr_box.offset_right = -14
	tr_box.offset_top = 14
	tr_box.custom_minimum_size = Vector2(202, 0)
	tr_box.add_theme_constant_override("separation", 7)
	_gameplay_hud_root.add_child(tr_box)

	var p_rad := PanelContainer.new()
	p_rad.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.03, 0.07, 0.14, 0.86), Color(0.18, 0.78, 1.0, 0.84), 10, 2, 6))
	p_rad.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p_rad.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			qa_action_requested.emit("toggle_map")
	)
	tr_box.add_child(p_rad)

	var r_vb := VBoxContainer.new()
	r_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_rad.add_child(r_vb)
	_lbl_radar_hdr = _mk_label("MEGALO RADAR [M] · 120m", 11, Color(0.42, 0.92, 1.0), true)
	_lbl_radar_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vb.add_child(_lbl_radar_hdr)

	_radar = RadarWidget.new()
	_radar.custom_minimum_size = Vector2(162, 162)
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_vb.add_child(_radar)
	var l_rad_hint := _mk_label("BẤM MỞ BẢN ĐỒ [M]", 9, Color(0.64, 0.88, 1.0, 0.88), true)
	l_rad_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vb.add_child(l_rad_hint)

	_panel_combo = PanelContainer.new()
	_panel_combo.custom_minimum_size = Vector2(240, 0)
	_panel_combo.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.04, 0.07, 0.14, 0.90), Color(1.0, 0.80, 0.22, 0.94), 9, 2, 8))
	_panel_combo.visible = false
	tr_box.add_child(_panel_combo)
	_lbl_combo = _mk_label("", 12, Color(1.0, 0.88, 0.28), true, true)
	_lbl_combo.custom_minimum_size = Vector2(220, 0)
	_lbl_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_panel_combo.add_child(_lbl_combo)

	# 4B. Adaptive 5-Floor HQ Interior & Glass Elevator Indicator
	_panel_hq_floors = PanelContainer.new()
	_panel_hq_floors.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.03, 0.08, 0.16, 0.90), Color(0.22, 0.86, 1.0, 0.88), 9, 2, 8))
	_panel_hq_floors.visible = false
	tr_box.add_child(_panel_hq_floors)
	var hq_vb := VBoxContainer.new()
	hq_vb.add_theme_constant_override("separation", 3)
	_panel_hq_floors.add_child(hq_vb)
	_lbl_hq_title = _mk_label("NỘI THẤT HQ 5 TẦNG", 12, Color(0.42, 0.92, 1.0), true)
	_lbl_hq_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hq_vb.add_child(_lbl_hq_title)
	for _fi in 5:
		var rl := _mk_label("", 12, Color(0.80, 0.90, 0.98), true)
		hq_vb.add_child(rl)
		_lbl_hq_rows.append(rl)

	# 4C. Walkable Bridge Live Tactical Card
	_panel_bridge = PanelContainer.new()
	_panel_bridge.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.04, 0.08, 0.16, 0.92), Color(1.0, 0.80, 0.24, 0.92), 9, 2, 8))
	_panel_bridge.visible = false
	tr_box.add_child(_panel_bridge)
	var br_vb := VBoxContainer.new()
	br_vb.add_theme_constant_override("separation", 3)
	_panel_bridge.add_child(br_vb)
	_lbl_bridge_title = _mk_label("CẦU CHỈ HUY TRỰC CHIẾN", 12, Color(1.0, 0.86, 0.28), true)
	_lbl_bridge_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	br_vb.add_child(_lbl_bridge_title)
	_lbl_bridge_body = _mk_label("", 11, Color(0.88, 0.95, 1.0), false, true)
	_lbl_bridge_body.custom_minimum_size = Vector2(182, 0)
	br_vb.add_child(_lbl_bridge_body)

	# 4D. Film Mission / Ep. 13 HYAKU-NIN GIRI (1 vs 100) Counter Card
	_panel_mission = PanelContainer.new()
	_panel_mission.custom_minimum_size = Vector2(202, 0)
	_panel_mission.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.05, 0.08, 0.16, 0.92), Color(1.0, 0.30, 0.24, 0.92), 9, 2, 8))
	_panel_mission.visible = false
	tr_box.add_child(_panel_mission)
	var ms_vb := VBoxContainer.new()
	ms_vb.add_theme_constant_override("separation", 4)
	_panel_mission.add_child(ms_vb)
	_lbl_mission_title = _mk_label("EP.13 · HYAKU-NIN GIRI", 11, Color(1.0, 0.84, 0.28), true, true)
	_lbl_mission_title.custom_minimum_size = Vector2(182, 0)
	_lbl_mission_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ms_vb.add_child(_lbl_mission_title)
	_lbl_mission_body = _mk_label("KẺ ĐỊCH CÒN LẠI: 100 / 100", 11, Color(0.96, 0.98, 1.0), true, true)
	_lbl_mission_body.custom_minimum_size = Vector2(182, 0)
	_lbl_mission_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ms_vb.add_child(_lbl_mission_body)
	_bar_mission = _mk_bar(Color(1.0, 0.28, 0.22), Color(0.10, 0.12, 0.20), 10)
	ms_vb.add_child(_bar_mission)

	# 4E. Toei JUDGEMENT TIME! Galactic Court O / X Center Overlay
	var j_wrap := CenterContainer.new()
	j_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	j_wrap.offset_top = 124
	j_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_hud_root.add_child(j_wrap)
	_panel_judgement = PanelContainer.new()
	_panel_judgement.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.02, 0.05, 0.12, 0.94), Color(0.96, 0.82, 0.26, 0.95), 14, 3, 14))
	_panel_judgement.visible = false
	j_wrap.add_child(_panel_judgement)
	var j_vb := VBoxContainer.new()
	j_vb.add_theme_constant_override("separation", 8)
	_panel_judgement.add_child(j_vb)
	var j_hdr := _mk_label("S.P.D. GALACTIC COURT  ·  JUDGEMENT TIME!", 16, Color(0.98, 0.86, 0.30), true)
	j_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	j_vb.add_child(j_hdr)
	var j_hb := HBoxContainer.new()
	j_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	j_hb.add_theme_constant_override("separation", 24)
	j_vb.add_child(j_hb)
	_sb_judge_o_lit = GlbLoaderUtil.make_panel_style(Color(0.06, 0.42, 0.24, 0.96), Color(0.32, 1.0, 0.66), 10, 3, 8)
	_sb_judge_o_dim = GlbLoaderUtil.make_panel_style(Color(0.03, 0.08, 0.08, 0.65), Color(0.14, 0.34, 0.26), 10, 1, 8)
	_sb_judge_x_lit = GlbLoaderUtil.make_panel_style(Color(0.54, 0.06, 0.08, 0.96), Color(1.0, 0.26, 0.22), 10, 3, 8)
	_sb_judge_x_dim = GlbLoaderUtil.make_panel_style(Color(0.10, 0.04, 0.05, 0.65), Color(0.36, 0.14, 0.14), 10, 1, 8)
	_judge_o_panel = PanelContainer.new()
	_judge_o_panel.custom_minimum_size = Vector2(150, 74)
	_judge_o_panel.add_theme_stylebox_override("panel", _sb_judge_o_dim)
	j_hb.add_child(_judge_o_panel)
	_lbl_judge_o = _mk_label("O\nNOT GUILTY", 20, Color(0.28, 1.0, 0.68), true)
	_lbl_judge_o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_judge_o_panel.add_child(_lbl_judge_o)
	_judge_x_panel = PanelContainer.new()
	_judge_x_panel.custom_minimum_size = Vector2(150, 74)
	_judge_x_panel.add_theme_stylebox_override("panel", _sb_judge_x_dim)
	j_hb.add_child(_judge_x_panel)
	_lbl_judge_x = _mk_label("X\nGUILTY", 20, Color(1.0, 0.32, 0.26), true)
	_lbl_judge_x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_judge_x_panel.add_child(_lbl_judge_x)
	_lbl_judge_verdict = _mk_label("ĐANG KẾT NỐI TÒA ÁN TỐI CAO VŨ TRỤ...", 15, Color(0.95, 0.98, 1.0), true)
	_lbl_judge_verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	j_vb.add_child(_lbl_judge_verdict)

	# 4F. S.P.D. Episode / 1 vs 100 Clear Rank Summary Card
	var cl_wrap := CenterContainer.new()
	cl_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cl_wrap.offset_top = 64
	cl_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_hud_root.add_child(cl_wrap)
	_panel_clear = PanelContainer.new()
	_panel_clear.custom_minimum_size = Vector2(490, 210)
	_panel_clear.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.03, 0.07, 0.14, 0.94), Color(1.0, 0.84, 0.24, 0.98), 14, 3, 14))
	_panel_clear.visible = false
	cl_wrap.add_child(_panel_clear)
	var cl_vb := VBoxContainer.new()
	cl_vb.add_theme_constant_override("separation", 10)
	_panel_clear.add_child(cl_vb)
	var cl_hdr := _mk_label("S.P.D. MISSION COMPLETE  ·  CASE CLOSED!", 18, Color(0.38, 0.94, 1.0), true)
	cl_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl_vb.add_child(cl_hdr)
	_lbl_clear_rank = _mk_label("HẠNG S  —  CHÓ SĂN ĐỊA NGỤC!", 32, Color(1.0, 0.86, 0.22), true)
	_lbl_clear_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl_vb.add_child(_lbl_clear_rank)
	_lbl_clear_stats = _mk_label("", 15, Color(0.92, 0.96, 1.0), false)
	_lbl_clear_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl_vb.add_child(_lbl_clear_stats)
	var cl_btn := Button.new()
	cl_btn.text = "TIẾP TỤC TUẦN TRA SANDBOX  [ESC / CLICK]"
	cl_btn.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	cl_btn.add_theme_font_size_override("font_size", 14)
	cl_btn.pressed.connect(func(): _panel_clear.visible = false; qa_action_requested.emit("mode_sandbox"))
	cl_vb.add_child(cl_btn)

	# 5 & 6. Unified Bottom Tactical Combat Deck (Voice + Prompt + Interactive Skill Cards + Color-Coded BBCode Keystrip!)
	var bot_stack := VBoxContainer.new()
	_bot_stack = bot_stack
	bot_stack.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_stack.offset_top = -340
	bot_stack.offset_bottom = -10
	bot_stack.alignment = BoxContainer.ALIGNMENT_END
	bot_stack.add_theme_constant_override("separation", 6)
	bot_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_hud_root.add_child(bot_stack)

	_panel_voice = PanelContainer.new()
	_panel_voice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_voice.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.03, 0.07, 0.15, 0.92), Color(1.0, 0.80, 0.24), 9, 2, 9))
	_panel_voice.visible = false
	bot_stack.add_child(_panel_voice)
	_lbl_voice = _mk_label("", 14, Color(0.96, 0.98, 1.0), false)
	_lbl_voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_voice.add_child(_lbl_voice)

	_panel_prompt = PanelContainer.new()
	_panel_prompt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_prompt.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.04, 0.14, 0.28, 0.94), Color(0.24, 0.92, 1.0), 9, 2, 8))
	_panel_prompt.visible = false
	bot_stack.add_child(_panel_prompt)
	_lbl_prompt = _mk_label("[E] VÀO BUỒNG LÁI DEKABASE", 15, Color(0.96, 0.99, 1.0), true)
	_lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_prompt.add_child(_lbl_prompt)

	# Tier 1: 7 Interactive Framed S.P.D. Tactical Skill Cards with Live Cooldown/Charge Bars!
	_panel_skills = HBoxContainer.new()
	_panel_skills.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_skills.add_theme_constant_override("separation", 7)
	_panel_skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_skills.visible = false
	bot_stack.add_child(_panel_skills)
	for si in 7:
		var cd := _mk_skill_card(si)
		_panel_skills.add_child(cd["card"])
		_skill_cards.append(cd)

	# Tier 2: Crisp 2-Line Color-Coded BBCode Keystrip (gold [KEY] tokens, instant scannability!)
	var p_ctrl := PanelContainer.new()
	_panel_ctrl = p_ctrl
	p_ctrl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ctrl_st := StyleBoxFlat.new()
	ctrl_st.bg_color = Color(0.022, 0.052, 0.110, 0.92)
	ctrl_st.border_color = Color(0.18, 0.66, 0.94, 0.82)
	ctrl_st.set_border_width_all(1)
	ctrl_st.set_corner_radius_all(8)
	ctrl_st.content_margin_left = 14; ctrl_st.content_margin_right = 14
	ctrl_st.content_margin_top = 6; ctrl_st.content_margin_bottom = 6
	p_ctrl.add_theme_stylebox_override("panel", ctrl_st)
	bot_stack.add_child(p_ctrl)
	var ctrl_vb := VBoxContainer.new()
	ctrl_vb.add_theme_constant_override("separation", 2)
	p_ctrl.add_child(ctrl_vb)
	_rtl_controls_l1 = _mk_rich_keystrip(12)
	ctrl_vb.add_child(_rtl_controls_l1)
	_rtl_controls_l2 = _mk_rich_keystrip(11)
	ctrl_vb.add_child(_rtl_controls_l2)

	# 7. Compact 2-Column [F1] Quick-Test & QA Command Panel (with crisp [X] Close Button!)
	_panel_qa = PanelContainer.new()
	_panel_qa.position = Vector2(18, 240)
	_panel_qa.custom_minimum_size = Vector2(540, 0)
	_panel_qa.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.03, 0.06, 0.12, 0.94), Color(1.0, 0.80, 0.22), 10, 2, 10))
	_panel_qa.visible = false
	_gameplay_hud_root.add_child(_panel_qa)

	var qa_vb := VBoxContainer.new()
	qa_vb.add_theme_constant_override("separation", 6)
	_panel_qa.add_child(qa_vb)
	var qa_hdr := HBoxContainer.new()
	qa_vb.add_child(qa_hdr)
	var qa_t := _mk_label("BẢNG ĐIỀU KHIỂN NHANH & QA [F1]  ·  (ESC/TAB thả chuột)", 13, Color(1.0, 0.86, 0.28), true)
	qa_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qa_hdr.add_child(qa_t)
	var qa_x := _mk_dock_btn("ĐÓNG [F1]", "toggle_qa_panel", Color(1.0, 0.36, 0.28))
	qa_hdr.add_child(qa_x)
	_lbl_qa_info = _mk_label("FPS: 60 | CLIP: -", 11, Color(0.80, 0.94, 1.0), false)
	qa_vb.add_child(_lbl_qa_info)

	var qa_grid := GridContainer.new()
	qa_grid.columns = 2
	qa_grid.add_theme_constant_override("h_separation", 6)
	qa_grid.add_theme_constant_override("v_separation", 4)
	qa_vb.add_child(qa_grid)

	var qa_btns := [
		["Đổi Nhân Vật DekaMaster / DekaRed [F9]", "open_role_hub"],
		["Bật/Tắt Quái Alienizer [F7]", "toggle_monsters"],
		["Bật/Tắt Boss Rồng 82m Daijinryuu [F8]", "toggle_giant_boss"],
		["Chế Độ Hòa Bình (Tắt Quái + Boss)", "peaceful_mode"],
		["Chế Độ Tập Phim 2 Pha [F2]", "mode_episode"],
		["Ep.13 Bách Nhân Trảm 1v100 [F3]", "mode_hyakunin"],
		["Về Chế Độ Tự Do Sandbox", "mode_sandbox"],
		["Sổ Tay Toàn Bộ Phím [F4]", "toggle_controls_help"],
		["Dạng 1 · Căn Cứ HQ [1]", "form_switch_0"],
		["Dạng 2 · Pháo Đài Crawler [2]", "form_switch_1"],
		["Dạng 3 · DekaBase Robo [3]", "form_switch_2"],
		["Lái Dekaranger Robo / 5 Xe [4]", "pilot_dekaranger_45m"],
		["Mở/Đóng Kho 5 Xe DekaMachine [5]", "toggle_5bay_hangar"],
		["Hợp Thể 45m / Tách 5 Xe [C]", "toggle_gattai_split"],
		["Bật/Tắt AI Đồng Minh 45m [S+4]", "toggle_dekaranger_ai"],
		["Xem Phim Biến Hình Full [F5]", "cinema_full_showcase"],
		["Mở Bản Đồ Megalo City [M]", "toggle_map"],
		["Đổi Ánh Sáng Ngày/Đêm [L]", "toggle_day_night"],
		["Bật/Tắt Bộ Lọc Phim 35mm Toei", "toggle_film_grade"],
		["Bật/Tắt Nhạc OST Phim [F6]", "toggle_bgm"],
		["Bật/Tắt Còi Báo Động Đỏ [B]", "toggle_alert_siren"],
		["Bật/Tắt AI Boss Rồng 82m Phản Công", "toggle_boss_ai"],
		["Bật/Tắt AI Tháp Pháo Tự Động", "toggle_autoturret"],
		["Rời / Ngồi Ghế Chỉ Huy [E]", "toggle_bridge_walk"],
		["Lên / Xuống Buồng Lái [P]", "toggle_pilot"],
		["Đổ Bộ Mặt Đất / Thu Hồi HQ [H]", "airdrop_or_recall"],
		["Về Cửa Nhỏ HQ (F1) [H]", "teleport_hq_door"],
		["Tới Tầng F4 Sảnh Kính (40m)", "teleport_f4"],
		["Tới Tầng F5 Buồng Lái (48m)", "teleport_f5"],
		["Tới Bãi Tập Alienizer", "teleport_arena"],
		["Đổi Góc Nhìn 1P / 3P [V]", "toggle_cam"],
		["Đổi Góc Buồng Lái Helm/Ep44 [C]", "toggle_cockpit_cam"],
		["Hồi Đầy 100% Giáp & Năng Lượng", "fill_energy"],
		["Hồi Sinh Toàn Bộ Mục Tiêu", "respawn_dummies"],
	]
	for item in qa_btns:
		var b := _mk_dock_btn(item[0], item[1], Color(0.28, 0.86, 1.0))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qa_grid.add_child(b)

	# 8. Full-Screen S.P.D. Complete Controls & Pro-Combat Encyclopedia Modal ([F4] Key!)
	_build_controls_help_modal()

	# 9. Full-Screen Interactive S.P.D. Megalo City Tactical Map ([M] Key!)
	tactical_map = SpdTacticalMap.new()
	tactical_map.teleport_requested.connect(func(did: String, wp: Vector3): map_teleport_requested.emit(did, wp))
	tactical_map.day_night_toggled.connect(func(): day_night_toggle_requested.emit())
	tactical_map.close_requested.connect(func(): set_tactical_map_open(false))
	add_child(tactical_map)

	# 10. Crimson Visor Flash + Film Transformation Director Pill + Fade Curtain (hidden when alpha=0 -> 0 full-screen fillrate!)
	_ruby_flash_rect = ColorRect.new()
	_ruby_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ruby_flash_rect.color = Color(1.0, 0.12, 0.14, 0.0)
	_ruby_flash_rect.visible = false
	_ruby_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ruby_flash_rect)

	var tf_wrap := CenterContainer.new()
	tf_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tf_wrap.offset_bottom = -138
	tf_wrap.offset_top = -182
	tf_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_hud_root.add_child(tf_wrap)
	_panel_tf_bar = PanelContainer.new()
	_panel_tf_bar.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.06, 0.02, 0.03, 0.92), Color(1.0, 0.24, 0.20, 0.95), 9, 2, 7))
	_panel_tf_bar.visible = false
	tf_wrap.add_child(_panel_tf_bar)
	var tf_hb := HBoxContainer.new()
	tf_hb.add_theme_constant_override("separation", 8)
	_panel_tf_bar.add_child(tf_hb)
	_lbl_tf_bar = _mk_label("BIẾN HÌNH CHUẨN PHIM", 12, Color(1.0, 0.90, 0.62), true)
	tf_hb.add_child(_lbl_tf_bar)
	for tf_item in [["[C] Đổi Góc", "tf_toggle_cam"], ["[V] 1×/2×", "tf_toggle_speed"], ["[Space] Bỏ Qua", "tf_skip"]]:
		tf_hb.add_child(_mk_dock_btn(tf_item[0], tf_item[1], Color(1.0, 0.82, 0.26)))

	# 10B. Theatrical 2.35:1 Toei Widescreen Cinema Letterbox Bars (Auto-hides gameplay clutter during Film Transform!)
	_cinema_top_bar = PanelContainer.new()
	_cinema_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cinema_top_bar.offset_top = 0
	_cinema_top_bar.offset_bottom = 60
	_cinema_top_style = StyleBoxFlat.new()
	_cinema_top_style.bg_color = Color(0.012, 0.014, 0.022, 0.96)
	_cinema_top_style.border_color = Color(1.0, 0.24, 0.18, 0.92)
	_cinema_top_style.border_width_bottom = 2
	_cinema_top_style.content_margin_left = 18; _cinema_top_style.content_margin_right = 18
	_cinema_top_style.content_margin_top = 8; _cinema_top_style.content_margin_bottom = 6
	_cinema_top_bar.add_theme_stylebox_override("panel", _cinema_top_style)
	_cinema_top_bar.visible = false
	add_child(_cinema_top_bar)

	var ct_vb := VBoxContainer.new()
	ct_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ct_vb.add_theme_constant_override("separation", 6)
	_cinema_top_bar.add_child(ct_vb)
	var ct_hb := HBoxContainer.new()
	ct_hb.add_theme_constant_override("separation", 12)
	ct_vb.add_child(ct_hb)
	var ct_tag := _mk_label("S.P.D. THEATRICAL  ·  TOEI FILM CUT", 11, Color(1.0, 0.36, 0.28), true)
	ct_hb.add_child(ct_tag)
	var ct_mid := HBoxContainer.new()
	ct_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ct_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	ct_mid.add_theme_constant_override("separation", 10)
	ct_hb.add_child(ct_mid)
	_lbl_cinema_title = _mk_label("CHOUKYODAI KIDOU!! DEKABASE", 16, Color(1.0, 0.86, 0.26), true)
	ct_mid.add_child(_lbl_cinema_title)
	ct_mid.add_child(_mk_label("—", 14, Color(0.62, 0.72, 0.86), true))
	_lbl_cinema_sub = _mk_label("BIẾN HÌNH 3 HÌNH THÁI CHUẨN PHIM", 13, Color(0.92, 0.96, 1.0), false)
	ct_mid.add_child(_lbl_cinema_sub)
	_lbl_cinema_slate = _mk_label("SHOT A1 · 2.35:1 · 30FPS", 11, Color(0.36, 0.90, 1.0), true)
	ct_hb.add_child(_lbl_cinema_slate)
	_cinema_prog_bar = _mk_bar(Color(1.0, 0.78, 0.22), Color(0.08, 0.10, 0.16), 7)
	_cinema_prog_bar.value = 0.0
	_cinema_prog_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_cinema_prog_bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cinema_prog_bar.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var r := clampf((ev as InputEventMouseButton).position.x / maxf(1.0, _cinema_prog_bar.size.x), 0.0, 1.0)
			cinema_scrub_requested.emit(r)
		elif ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			var r := clampf((ev as InputEventMouseMotion).position.x / maxf(1.0, _cinema_prog_bar.size.x), 0.0, 1.0)
			cinema_scrub_requested.emit(r)
	)
	ct_vb.add_child(_cinema_prog_bar)

	_cinema_bot_bar = PanelContainer.new()
	_cinema_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cinema_bot_bar.offset_top = -60
	_cinema_bot_bar.offset_bottom = 0
	var cb_st := StyleBoxFlat.new()
	cb_st.bg_color = Color(0.012, 0.014, 0.022, 0.96)
	cb_st.border_color = Color(0.24, 0.86, 1.0, 0.88)
	cb_st.border_width_top = 2
	cb_st.content_margin_left = 14; cb_st.content_margin_right = 14
	cb_st.content_margin_top = 10; cb_st.content_margin_bottom = 10
	_cinema_bot_bar.add_theme_stylebox_override("panel", cb_st)
	_cinema_bot_bar.visible = false
	add_child(_cinema_bot_bar)

	var cb_hb := HBoxContainer.new()
	cb_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cb_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	cb_hb.add_theme_constant_override("separation", 7)
	_cinema_bot_bar.add_child(cb_hb)
	_lbl_cinema_status = _mk_label("> TOEI FILM", 11, Color(1.0, 0.90, 0.56), true)
	cb_hb.add_child(_lbl_cinema_status)
	cb_hb.add_child(_mk_dock_btn("[,]-1F", "tf_step_prev", Color(0.65, 0.90, 1.0)))
	_btn_tf_pause = _mk_dock_btn("[P] Tạm Dừng", "tf_toggle_pause", Color(0.32, 0.98, 0.68))
	cb_hb.add_child(_btn_tf_pause)
	cb_hb.add_child(_mk_dock_btn("[.]+1F", "tf_step_next", Color(0.65, 0.90, 1.0)))
	cb_hb.add_child(_mk_dock_btn("[R] Lại", "tf_replay", Color(1.0, 0.72, 0.28)))
	_btn_tf_cam = _mk_dock_btn("[C] Đạo Diễn Toei", "tf_toggle_cam", Color(0.28, 0.92, 1.0))
	cb_hb.add_child(_btn_tf_cam)
	_btn_tf_spd = _mk_dock_btn("[V] 1× Chuẩn Phim", "tf_toggle_speed", Color(1.0, 0.84, 0.26))
	cb_hb.add_child(_btn_tf_spd)
	_btn_tf_clean = _mk_dock_btn("[H] Phim Thuần", "tf_clean_film", Color(0.82, 0.72, 1.0))
	cb_hb.add_child(_btn_tf_clean)
	_btn_tf_skip = _mk_dock_btn("[Space] Bỏ Qua", "tf_skip", Color(1.0, 0.36, 0.28))
	cb_hb.add_child(_btn_tf_skip)
	_lbl_cinema_orbit_hint = _mk_label("Kéo: Xoay 360° · Cuộn: Zoom · W/S: Cao", 11, Color(0.42, 0.94, 1.0), true)
	_lbl_cinema_orbit_hint.visible = false
	cb_hb.add_child(_lbl_cinema_orbit_hint)

	# 10C. Pre-Game S.P.D. Role-Selection Hub (DekaMaster #100 vs DekaRed #01 with live 3D showcase!)
	_build_role_select_hub()

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.02, 0.06, 0.14, 0.0)
	_fade_rect.visible = false
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _build_role_select_hub() -> void:
	_panel_role_hub = Control.new()
	_panel_role_hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_role_hub.visible = false
	_panel_role_hub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel_role_hub)

	# 1. Top S.P.D. Role-Select Command Header (slim 70px bar + live Light/OST/Back utility controls!)
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_top = 0
	top_bar.offset_bottom = 72
	var top_st := StyleBoxFlat.new()
	top_st.bg_color = Color(0.014, 0.038, 0.088, 0.92)
	top_st.border_color = Color(0.24, 0.88, 1.0, 0.92)
	top_st.border_width_bottom = 2
	top_st.content_margin_left = 22; top_st.content_margin_right = 22
	top_st.content_margin_top = 8; top_st.content_margin_bottom = 8
	top_bar.add_theme_stylebox_override("panel", top_st)
	_panel_role_hub.add_child(top_bar)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_hb)

	var left_tag_vb := VBoxContainer.new()
	left_tag_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	left_tag_vb.custom_minimum_size = Vector2(240, 0)
	top_hb.add_child(left_tag_vb)
	left_tag_vb.add_child(_mk_label("S.P.D. EARTH BRANCH", 12, Color(0.38, 0.94, 1.0), true))
	left_tag_vb.add_child(_mk_label("DEKABASE COMMAND HUB", 10, Color(0.74, 0.88, 1.0), false))

	var top_vb := VBoxContainer.new()
	top_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_vb.add_theme_constant_override("separation", 2)
	top_hb.add_child(top_vb)
	var hdr_title := _mk_label("TOKUSOU SENTAI DEKARANGER  ·  HUB XUẤT KÍCH CHIẾN BINH S.P.D.", 19, Color(0.96, 0.99, 1.0), true)
	hdr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_vb.add_child(hdr_title)
	var hdr_sub := _mk_label("CHỌN DEKAMASTER #100 HOẶC DEKARED #01  ·  CẢ 2 ĐỀU TOÀN QUYỀN CĂN CỨ HQ 5 TẦNG · CRAWLER · ROBO 88.5M · KHO 5 XE · ROBO 45M", 11, Color(1.0, 0.88, 0.36), true)
	hdr_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_vb.add_child(hdr_sub)

	var util_hb := HBoxContainer.new()
	util_hb.alignment = BoxContainer.ALIGNMENT_END
	util_hb.custom_minimum_size = Vector2(240, 0)
	util_hb.add_theme_constant_override("separation", 6)
	top_hb.add_child(util_hb)

	_role_hub_btn_light = _mk_role_action_btn("[L] NGÀY", "toggle_light", Color(1.0, 0.86, 0.30))
	util_hb.add_child(_role_hub_btn_light)
	_role_hub_btn_ost = _mk_role_action_btn("[F6] OST", "toggle_bgm", Color(0.32, 0.96, 0.66))
	util_hb.add_child(_role_hub_btn_ost)
	_role_hub_btn_back = _mk_role_action_btn("QUAY LẠI [ESC]", "close_cancel", Color(1.0, 0.38, 0.30))
	_role_hub_btn_back.visible = false
	util_hb.add_child(_role_hub_btn_back)

	# 2. Content-Hugging Left & Right Hero Dossier Containers (ZERO dead vertical void at any resolution!)
	var left_wrap := VBoxContainer.new()
	left_wrap.anchor_left = 0.0; left_wrap.anchor_right = 0.0
	left_wrap.anchor_top = 0.0; left_wrap.anchor_bottom = 1.0
	left_wrap.offset_left = 24; left_wrap.offset_right = 442
	left_wrap.offset_top = 82; left_wrap.offset_bottom = -162
	left_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	left_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_role_hub.add_child(left_wrap)

	var card_dm := _mk_role_card(
		"dekamaster",
		"100",
		"DEKAMASTER #100",
		"Doggie Kruger · Chỉ Huy S.P.D. Trái Đất",
		Color(0.24, 0.90, 1.0),
		Color(0.05, 0.16, 0.34, 0.96),
		"D-SWORD VEGA (Kiếm Pháp & Phản Đạn Laze)",
		[
			"[LMB] 4 Chuỗi Liên Kiếm (Vega -> Bách Nhân 5 Đòn -> Cross-X -> Xuyên Tâm)",
			"[RMB] Thủ Kiếm Chắn & Phản Đạn Laze (<=0.38s = Phản Trảm Tức Thì!)",
			"[F · U/R/B/N] Xoáy 360° · Cư Hợp · Thượng Trảm · Bối Trảm · Cross-X",
			"[J · X] Phán Xét 2× DMG · Tuyệt Chiêu VEGA IMPULSE (Sóng Kiếm Đôi)"
		],
		[["Cận Chiến Kiếm", 98], ["Phòng Thủ Phản Đạn", 96], ["Quyền Chỉ Huy HQ", 100]],
		"[1] CHỌN DEKAMASTER #100"
	)
	card_dm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_wrap.add_child(card_dm)

	var right_wrap := VBoxContainer.new()
	right_wrap.anchor_left = 1.0; right_wrap.anchor_right = 1.0
	right_wrap.anchor_top = 0.0; right_wrap.anchor_bottom = 1.0
	right_wrap.offset_left = -442; right_wrap.offset_right = -24
	right_wrap.offset_top = 82; right_wrap.offset_bottom = -162
	right_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	right_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_role_hub.add_child(right_wrap)

	var card_dr := _mk_role_card(
		"dekared",
		"01",
		"DEKARED #01",
		"Banban Akaza · Đội Trưởng Đột Kích (Juukundou)",
		Color(1.0, 0.40, 0.32),
		Color(0.24, 0.05, 0.07, 0.96),
		"SONG SÚNG D-MAGNUM 01 & 02 -> HYBRID MAGNUM",
		[
			"[LMB] Song Súng Akimbo 3 Phát 44m · [Space+LMB] Air Drop-Shot",
			"[RMB] Ngắm Chặn & Phản Đạn Laze (<=0.38s = Xạ Kích Phản Đòn!)",
			"[F · U/R/B/N] Gun-Kata 360° · Quick-Draw · Akimbo Burst · Cross-Fire X",
			"[J · X] Phán Xét 2× DMG · Ghép Nòng HYBRID MAGNUM (Đại Pháo Plasma!)"
		],
		[["Hỏa Lực Tầm Xa", 98], ["Tốc Độ Cơ Động", 96], ["Quyền Chỉ Huy HQ", 100]],
		"[2] CHỌN DEKARED #01"
	)
	card_dr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_wrap.add_child(card_dr)

	# 3. Bottom Tactical Showcase + Quick-Deploy Configuration Dock
	var bot_wrap := CenterContainer.new()
	bot_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_wrap.offset_top = -158
	bot_wrap.offset_bottom = -12
	bot_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_role_hub.add_child(bot_wrap)

	var bot_panel := PanelContainer.new()
	bot_panel.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.016, 0.044, 0.098, 0.94), Color(0.28, 0.88, 1.0, 0.92), 12, 2, 10))
	bot_wrap.add_child(bot_panel)

	var bot_vb := VBoxContainer.new()
	bot_vb.add_theme_constant_override("separation", 6)
	bot_panel.add_child(bot_vb)

	_lbl_role_selected_bar = _mk_label("ĐANG XEM TRƯỚC: DEKAMASTER #100 · Kéo chuột xoay 360° · Cuộn Zoom · [1/2] Đổi chiến binh", 12, Color(0.88, 0.96, 1.0), true)
	_lbl_role_selected_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bot_vb.add_child(_lbl_role_selected_bar)

	# Row 1: Quick-Deploy Spawn Location & Game Mode Selector Chips
	var cfg_hb := HBoxContainer.new()
	cfg_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	cfg_hb.add_theme_constant_override("separation", 5)
	bot_vb.add_child(cfg_hb)

	_role_hub_spawn_row = HBoxContainer.new()
	_role_hub_spawn_row.add_theme_constant_override("separation", 4)
	cfg_hb.add_child(_role_hub_spawn_row)
	_role_hub_spawn_row.add_child(_mk_label("XUẤT KÍCH:", 10, Color(0.72, 0.88, 1.0), true))
	for sp_def in [
		["keep_pos", "Tại Chỗ"],
		["hub_plaza", "Quảng Trường HQ"],
		["hq_f1", "Sảnh F1"],
		["hq_f5", "Buồng Lái F5"],
		["arena", "Bãi Tập"],
		["mecha_robo", "Lái Robo 88.5M"],
	]:
		var sid: String = sp_def[0]
		var sb := _mk_role_chip_btn(sp_def[1], func(): set_role_deploy_spawn(sid))
		_role_spawn_btns[sid] = sb
		_role_hub_spawn_row.add_child(sb)

	cfg_hb.add_child(_mk_label("|", 11, Color(0.28, 0.72, 0.96, 0.68), true))
	cfg_hb.add_child(_mk_label("CHẾ ĐỘ:", 10, Color(1.0, 0.86, 0.34), true))
	for md_def in [
		["sandbox", "Tự Do"],
		["peaceful", "Hòa Bình"],
		["episode", "Tập Phim"],
		["hyakunin", "1 vs 100"],
	]:
		var mid: String = md_def[0]
		var mb := _mk_role_chip_btn(md_def[1], func(): set_role_deploy_mode(mid))
		_role_mode_btns[mid] = mb
		cfg_hb.add_child(mb)

	# Row 2: Live 3D Showcase Action Buttons + Primary Deploy Button
	var bot_hb := HBoxContainer.new()
	bot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_hb.add_theme_constant_override("separation", 7)
	bot_vb.add_child(bot_hb)

	for act_left in [
		["[Q] Vũ Khí", "weapon", Color(0.32, 0.92, 1.0)],
		["[G] Hô Danh", "rollcall", Color(1.0, 0.84, 0.26)],
		["[F] Chiêu 360°", "skill", Color(0.30, 0.98, 0.68)],
	]:
		var ab := _mk_role_action_btn(act_left[0], act_left[1], act_left[2])
		ab.custom_minimum_size = Vector2(106, 36)
		bot_hb.add_child(ab)

	_btn_role_deploy = Button.new()
	_btn_role_deploy.text = "▶  XUẤT KÍCH — VÀO GAME NGAY  [ENTER]"
	_btn_role_deploy.focus_mode = Control.FOCUS_NONE
	_btn_role_deploy.custom_minimum_size = Vector2(338, 40)
	_btn_role_deploy.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_role_deploy.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	_btn_role_deploy.add_theme_font_size_override("font_size", 14)
	_role_deploy_style = StyleBoxFlat.new()
	_role_deploy_style.bg_color = Color(0.10, 0.44, 0.68, 0.98)
	_role_deploy_style.border_color = Color(1.0, 0.88, 0.28)
	_role_deploy_style.set_border_width_all(2)
	_role_deploy_style.set_corner_radius_all(8)
	_role_deploy_style.content_margin_left = 14; _role_deploy_style.content_margin_right = 14
	_role_deploy_style.content_margin_top = 6; _role_deploy_style.content_margin_bottom = 6
	var dep_hov := _role_deploy_style.duplicate() as StyleBoxFlat
	dep_hov.bg_color = Color(0.95, 0.34, 0.16, 0.98)
	dep_hov.border_color = Color(1.0, 0.96, 0.62)
	_btn_role_deploy.add_theme_stylebox_override("normal", _role_deploy_style)
	_btn_role_deploy.add_theme_stylebox_override("hover", dep_hov)
	_btn_role_deploy.add_theme_stylebox_override("pressed", dep_hov)
	_btn_role_deploy.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_btn_role_deploy.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	_btn_role_deploy.pressed.connect(func():
		role_deploy_configured.emit(_role_selected, _role_spawn_preset, _role_mode_preset)
		role_deploy_confirmed.emit(_role_selected)
	)
	bot_hb.add_child(_btn_role_deploy)

	for act_right in [
		["[J] Judgement", "judgement", Color(1.0, 0.86, 0.28)],
		["[X] Tuyệt Kỹ", "ultimate", Color(1.0, 0.38, 0.28)],
	]:
		var ab2 := _mk_role_action_btn(act_right[0], act_right[1], act_right[2])
		ab2.custom_minimum_size = Vector2(106, 36)
		bot_hb.add_child(ab2)

	_role_hub_btn_orbit = _mk_role_action_btn("[R] Xoay 360°", "orbit_toggle", Color(0.64, 0.88, 1.0))
	_role_hub_btn_orbit.custom_minimum_size = Vector2(106, 36)
	bot_hb.add_child(_role_hub_btn_orbit)

	set_role_deploy_spawn("hub_plaza")
	set_role_deploy_mode("sandbox")
	set_role_hub_selection("dekamaster")


func _mk_role_action_btn(txt: String, action_id: String, accent: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	b.add_theme_font_size_override("font_size", 11)
	_style_dock_btn(b, false, accent)
	b.pressed.connect(func(): role_hub_action_requested.emit(action_id))
	return b


func _mk_role_chip_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	b.add_theme_font_size_override("font_size", 10)
	_style_dock_btn(b, false, Color(0.28, 0.90, 1.0))
	b.pressed.connect(cb)
	return b


func set_role_deploy_spawn(spawn_id: String) -> void:
	_role_spawn_preset = spawn_id
	for k in _role_spawn_btns.keys():
		var b: Button = _role_spawn_btns[k]
		_style_dock_btn(b, str(k) == _role_spawn_preset, Color(0.28, 0.92, 1.0))


func set_role_deploy_mode(mode_id: String) -> void:
	_role_mode_preset = mode_id
	for k in _role_mode_btns.keys():
		var b: Button = _role_mode_btns[k]
		var acc := Color(0.32, 0.96, 0.66) if str(k) == "peaceful" else (Color(1.0, 0.36, 0.28) if str(k) == "hyakunin" else Color(1.0, 0.84, 0.26))
		_style_dock_btn(b, str(k) == _role_mode_preset, acc)


func get_role_deploy_spawn() -> String:
	return _role_spawn_preset


func get_role_deploy_mode() -> String:
	return _role_mode_preset


func update_role_hub_toolbar(light_short: String, bgm_on: bool, auto_orbit: bool) -> void:
	if _role_hub_btn_light != null:
		_role_hub_btn_light.text = "[L] %s" % light_short
		_style_dock_btn(_role_hub_btn_light, true, Color(1.0, 0.86, 0.30))
	if _role_hub_btn_ost != null:
		_role_hub_btn_ost.text = "[F6] OST" if bgm_on else "[F6] OST:0"
		_style_dock_btn(_role_hub_btn_ost, bgm_on, Color(0.32, 0.96, 0.66))
	if _role_hub_btn_orbit != null:
		_role_hub_btn_orbit.text = "[R] Xoay: BẬT" if auto_orbit else "[R] Xoay 360°"
		_style_dock_btn(_role_hub_btn_orbit, auto_orbit, Color(0.38, 0.94, 1.0))


func _mk_role_card(role_id: String, badge_num: String, hero_name: String, subtitle: String, accent: Color, crest_bg: Color, weapon_desc: String, moves: Array, stats: Array, footer_hint: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.020, 0.052, 0.108, 0.90)
	st.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 14; st.content_margin_right = 14
	st.content_margin_top = 12; st.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", st)
	_role_card_styles[role_id] = {"style": st, "accent": accent}

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	# Header: S.P.D. Hex Badge + Name + Active Tag
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr)

	var crest := SpdBadgeCrest.new()
	crest.custom_minimum_size = Vector2(54, 54)
	crest.badge_text = badge_num
	crest.accent_col = accent
	crest.bg_tint = crest_bg
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(crest)

	var nh_vb := VBoxContainer.new()
	nh_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nh_vb.add_theme_constant_override("separation", 2)
	nh_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(nh_vb)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nh_vb.add_child(name_row)

	var lbl_n := _mk_label(hero_name, 17, accent, true)
	lbl_n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(lbl_n)

	var tag_lbl := _mk_label("★ ĐANG CHỌN", 10, Color(1.0, 0.90, 0.28), true)
	_role_card_tags[role_id] = tag_lbl
	name_row.add_child(tag_lbl)

	nh_vb.add_child(_mk_label(subtitle, 11, Color(0.84, 0.93, 1.0), false))

	var sep1 := ColorRect.new()
	sep1.custom_minimum_size = Vector2(0, 1)
	sep1.color = Color(accent.r, accent.g, accent.b, 0.45)
	sep1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep1)

	# Weapon Box
	var w_lbl := _mk_label("VŨ KHÍ: %s" % weapon_desc, 11, Color(1.0, 0.90, 0.48), true, true)
	vb.add_child(w_lbl)

	# Film Signature Moves
	for mv in moves:
		var ml := _mk_label("•  %s" % str(mv), 11, Color(0.90, 0.96, 1.0), false, true)
		vb.add_child(ml)

	# Full DekaBase Command Badge
	var base_p := PanelContainer.new()
	base_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_p.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.05, 0.16, 0.22, 0.94), Color(0.26, 0.96, 0.66, 0.85), 6, 1, 6))
	vb.add_child(base_p)
	var base_l := _mk_label("✓ FULL QUYỀN: HQ 5 TẦNG · CRAWLER · ROBO 88.5M · KHO 5 XE · ROBO 45M", 10, Color(0.42, 1.0, 0.74), true)
	base_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	base_p.add_child(base_l)

	# Stat Bars
	for s_item in stats:
		var shb := HBoxContainer.new()
		shb.add_theme_constant_override("separation", 8)
		shb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(shb)
		var sl := _mk_label(str(s_item[0]), 10, Color(0.78, 0.90, 1.0), true)
		sl.custom_minimum_size = Vector2(126, 0)
		shb.add_child(sl)
		var sb := _mk_bar(accent, Color(0.05, 0.10, 0.18, 0.92), 9)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(120, 9)
		sb.max_value = 100.0
		sb.value = float(s_item[1])
		sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shb.add_child(sb)
		var sv := _mk_label("%d" % int(s_item[1]), 10, Color(1.0, 0.92, 0.56), true)
		sv.custom_minimum_size = Vector2(26, 0)
		sv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		shb.add_child(sv)

	var foot_l := _mk_label("%s  (Nhấp đúp để vào game ngay)" % footer_hint, 11, Color(accent.r, accent.g, accent.b, 0.98), true)
	foot_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(foot_l)

	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				set_role_hub_selection(role_id)
				role_preview_selected.emit(role_id)
				if mb.double_click:
					role_deploy_configured.emit(role_id, _role_spawn_preset, _role_mode_preset)
					role_deploy_confirmed.emit(role_id)
	)
	return card


func set_role_hub_selection(role_id: String) -> void:
	_role_selected = "dekared" if role_id == "dekared" else "dekamaster"
	for rid in _role_card_styles.keys():
		var info: Dictionary = _role_card_styles[rid]
		var st: StyleBoxFlat = info["style"]
		var acc: Color = info["accent"]
		var sel: bool = (str(rid) == _role_selected)
		st.bg_color = Color(acc.r * 0.15, acc.g * 0.12, acc.b * 0.15, 0.94) if sel else Color(0.018, 0.044, 0.092, 0.82)
		st.border_color = Color(1.0, 0.88, 0.28, 1.0) if sel else Color(acc.r, acc.g, acc.b, 0.42)
		st.set_border_width_all(3 if sel else 1)
		if _role_card_tags.has(rid):
			var tl: Label = _role_card_tags[rid]
			tl.visible = sel
	if _lbl_role_selected_bar != null:
		if _role_selected == "dekared":
			_lbl_role_selected_bar.text = "ĐANG XEM TRƯỚC: DEKARED #01 (BANBAN AKAZA) · Kéo chuột xoay 360° · Cuộn Zoom · [1 / 2] Đổi · [Enter] Xuất Kích"
			_lbl_role_selected_bar.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42))
			if _role_deploy_style != null:
				_role_deploy_style.bg_color = Color(0.76, 0.14, 0.12, 0.98)
		else:
			_lbl_role_selected_bar.text = "ĐANG XEM TRƯỚC: DEKAMASTER #100 (DOGGIE KRUGER) · Kéo chuột xoay 360° · Cuộn Zoom · [1 / 2] Đổi · [Enter] Xuất Kích"
			_lbl_role_selected_bar.add_theme_color_override("font_color", Color(0.62, 0.96, 1.0))
			if _role_deploy_style != null:
				_role_deploy_style.bg_color = Color(0.08, 0.40, 0.68, 0.98)
	if _btn_role_deploy != null:
		var cta := "ĐỔI SANG" if _role_hub_midgame else "XUẤT KÍCH VỚI"
		_btn_role_deploy.text = "▶  %s %s  [ENTER]" % [cta, "DEKARED #01" if _role_selected == "dekared" else "DEKAMASTER #100"]


func _sync_modal_visibility() -> void:
	if _gameplay_hud_root == null:
		return
	var modal_open := is_role_hub_open() or is_tactical_map_open() or is_controls_help_open()
	_gameplay_hud_root.visible = not modal_open


func reset_role_visual_state(role_id: String) -> void:
	## Forces immediate HUD theme/badge/card/gauge refresh on hero switch -> 0 stale ghost bars or cyan/red mismatch!
	_dock_cache_key = ""
	_badge_cache_key = ""
	_hq_floors_cache_key = ""
	_last_ctrl_l1 = ""
	_last_ctrl_l2 = ""
	_last_ov_role = ""
	for d in _skill_cards:
		d["cache_key"] = ""
	if _gauge_hp != null:
		_gauge_hp._initialized = false
	if _gauge_energy != null:
		_gauge_energy._initialized = false
	_set_help_role_tab(role_id)


func set_role_hub_visible(open: bool, selected_role: String = "", is_midgame: bool = false) -> void:
	_role_hub_midgame = is_midgame
	if _role_hub_btn_back != null:
		_role_hub_btn_back.visible = is_midgame
	if _role_spawn_btns.has("keep_pos"):
		(_role_spawn_btns["keep_pos"] as Button).visible = is_midgame
	if open:
		if is_midgame:
			set_role_deploy_spawn("keep_pos")
		elif _role_spawn_preset == "keep_pos":
			set_role_deploy_spawn("hub_plaza")
		if is_tactical_map_open():
			tactical_map.visible = false
		if is_controls_help_open():
			_panel_help_modal.visible = false
	if selected_role != "":
		set_role_hub_selection(selected_role)
	if _panel_role_hub != null:
		_panel_role_hub.visible = open
	_sync_modal_visibility()


func is_role_hub_open() -> bool:
	return _panel_role_hub != null and _panel_role_hub.visible


func _build_controls_help_modal() -> void:
	_panel_help_modal = Control.new()
	_panel_help_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_help_modal.visible = false
	add_child(_panel_help_modal)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.008, 0.022, 0.052, 0.97)
	_panel_help_modal.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_panel_help_modal.add_child(margin)

	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.020, 0.054, 0.114, 0.98), Color(0.24, 0.86, 1.0, 0.95), 12, 2, 18))
	margin.add_child(frame)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	frame.add_child(root_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr)
	var title := _mk_label("S.P.D. EARTH BRANCH  //  SỔ TAY TOÀN BỘ PHÍM ĐIỀU KHIỂN & CHIÊU THỨC DEKARANGER (100% ĐẦY ĐỦ)", 19, Color(0.38, 0.94, 1.0), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var btn_close := _mk_dock_btn("ĐÓNG [F4 / ESC]", "toggle_controls_help", Color(1.0, 0.34, 0.26))
	btn_close.add_theme_font_size_override("font_size", 13)
	hdr.add_child(btn_close)

	var sections := [
		{
			"title": "01 · DEKAMASTER #100 — BỘ CHIẾN & KIẾM PHÁP D-SWORD VEGA",
			"color": Color(0.28, 0.92, 1.0),
			"rows": [
				["W A S D  /  Shift  /  Space", "Đi bộ · Giữ Shift chạy nhanh · Nhảy (Vượt cầu thang HQ)"],
				["Q", "Rút / Tra kiếm D-Sword Vega (Chuyển đổi Tay Không / Kiếm Pháp)"],
				["LMB (Chuột Trái)", "Tay không: Combo 3 đòn -> Quyền Cước · Cầm kiếm: 4 Chuỗi Liên Kiếm (Vega -> Bách Nhân 5 Kiếm -> Cross-X -> Xuyên Tâm)"],
				["Space + LMB (Trên không)", "Air Helm Breaker — Chém bổ sấm sét từ trên không xuống mặt đất"],
				["RMB (Chuột Phải)", "Cầm kiếm (Giữ): Chắn & Phản Đạn Laze (Canh chuẩn = Phản Trảm!) · Tay không: Múa Kiếm Thủ 90°"],
				["Z  hoặc  MMB (Chuột Giữa)", "Khóa / Hủy Khóa mục tiêu Alienizer trong tầm 32m"],
				["Alt / Ctrl   ·   C", "Phantom Dash (Lướt tàn ảnh bất tử ngắn) · Tactical Dodge (Lách né)"],
				["F  ·  U  ·  R  ·  B  ·  N", "[F] Xoáy 360° · [U] Cư Hợp · [R] Thượng Trảm · [B] Bối Trảm · [N] Cross-X (tự rút kiếm · [F10] Reset địch tập)"],
				["K  ·  J  ·  X", "[K] Face On (+320 HP, +22% tốc) · [J] JUDGEMENT (Guilty = 100% Gauge & 2× DMG) · [X] VEGA IMPULSE / HYBRID MAGNUM (>=70%)"],
				["T  ·  G  ·  H  ·  F9", "[T] Ra lệnh · [G] Hô Danh (+35%) · [H] Thu hồi HQ · [F9] Mở Hub Chọn Nhân Vật (DekaMaster #100 / DekaRed #01)"],
			]
		},
		{
			"title": "02 · DEKABASE MECHA — 3 HÌNH THÁI (HQ · CRAWLER · ROBO 88.5M)",
			"color": Color(1.0, 0.82, 0.24),
			"rows": [
				["1  ·  2  ·  3", "Chuyển dạng chuẩn phim Toei: [1] Căn Cứ HQ (68m) · [2] Pháo Đài Crawler (82m) · [3] Siêu Robot DekaBase Robo (88.5m)"],
				["W A S D · S+A/D · Alt+W", "Tiến/Lùi/Xoay trụ · [Shift+A/D] Di chuyển ngang chiến thuật · [Alt+W] Chạy Húc 104 km/h (Phanh gấp tự trượt gót!)"],
				["LMB (Theo Hình Thái)", "HQ: Pháo Phòng Thủ · Crawler: Pháo 4×4 · Robo: Gần (<90m) = Combo 5 Đòn (MegaPunch -> Quét Ngang -> Thăng Thiên -> Đá Phá Giáp -> Song Quyền) · Xa = Laser Tay"],
				["Q  /  Shift + Q", "HQ: Khiên Aegis · Crawler: 8 Tên Lửa · Robo: [Q] 10 Tên Lửa Ngón Tay · [Shift+Q] Quăng Dây Khống Chế S.P.D. CATCH-ROPE!"],
				["Shift (Giữ)", "HQ: Tự Hồi Giáp · Crawler: Turbo Ram 165 km/h · Robo: Khiên Anubicium (Đỡ đòn tự nén gối hấp thụ lực · Chặn chuẩn <=0.48s = 0 DMG +25% Charge)"],
				["R  /  Shift + R", "[R] Tuyệt Chiêu Dạng (HQ Tổng Động Viên / Crawler 16 Nòng / Robo Volcanic Buster 60M-HP) · [Shift+R] EP.50 ALL-OUT FULL BURST!!"],
				["F · U · T · H · O (Robo)", "[F] Song Laser Gối · [U] Song Pháo Vai Ruby · [T] Laser Mắt · [H] Song Quyền Double Hammer · [O] Đá Phá Giáp 12.600t"],
				["Shift + F/G/H/Z/Y/T/U", "[S+F] Dậm Địa Chấn · [S+G] Power Roar · [S+H] Húc Giáp · [S+Z] Hạ Gối Bắn Tỉa · [S+Y] Hô Danh · [S+T] Húc Đầu Anubian · [S+U] Khai Chiến Intro"],
				["G · Z · X · Y · J · Alt+J/K", "[J] JUDGEMENT BOSS 82M (X = 2× DMG + 100% Charge!) · [G/Z/X/Y] Tư Thế · [Alt+J/K] QA Trượt/Ngã"],
				["V  ·  C / RMB  ·  B  ·  E/P", "[V] Đổi 1P Buồng Lái / 3P · [C/RMB] Đổi Mắt Lái / Ghế Ep.44 · [B] Còi Báo Động & Loa Sơ Tán · [E/P] Rời Ghế đi bộ Cầu Chỉ Huy"],
				["4  ·  Shift+4  (Dekaranger 45m)", "[4] Lái Dekaranger Robo (45m) · [Shift+4] Bật/Tắt AI Đồng Minh 45m · [LMB] Kiếm 3 Đòn · [RMB] Chắn/Phản · [Q] Signal Cannon · [F] Đá Xoáy · [T] Flash · [R] JUSTICE FLASH!"],
			]
		},
		{
			"title": "03 · NỘI THẤT HQ 5 TẦNG · CẦU CHỈ HUY · BIẾN HÌNH CHUẨN PHIM",
			"color": Color(0.26, 0.96, 0.66),
			"rows": [
				["E (Tương Tác Ngữ Cảnh)", "Mở cửa HQ · Gọi thang máy · Nạp Lò Phản Ứng F2 (+100%) · Phát động Đợt Quái tại Bàn DekaRoom F3 · Ngồi/Rời Ghế F5 · Trạm Lệnh & Cổng Hub"],
				["1 · 2 · 3 · 4 · 5 (Thang Máy)", "Khi đứng trong Thang Máy Kính HQ: Chọn trực tiếp Tầng F1 (Sảnh) -> F2 (Lò) -> F3 (DekaRoom) -> F4 (Atrium) -> F5 (Buồng Lái 48m)"],
				["E trên Cầu Chỉ Huy (3 Dạng)", "Tương tác Bệ #1 Đỏ (+40% Charge) · Bệ #2 Xanh (AI Pháo Tự Động) · Bệ #3 Lục (+2200 HP Giáp) · Cửa Cuốn Bạc (Đổ Bộ Mặt Đất!)"],
				["E tại Vòng Cyan mặt đất", "Sau khi đổ bộ cạnh chân Crawler/Robo: Quay lại Cầu Chỉ Huy lập tức (hoặc bấm [H] thu hồi về Quảng trường HQ)"],
				["Đang Biến Hình Phim Toei", "[F5] Xem Phim Full · [1–6] Nhảy Cảnh DVD · [H] Phim Thuần 2.35:1 · [C] Đạo Diễn / 1P / Xoay 360° · [V] 0.25×–2× · [P] Dừng · [,/.] ±1F · [R] Lại · [Space] Bỏ Qua"],
			]
		},
		{
			"title": "04 · HỆ THỐNG · BẢN ĐỒ MEGALO CITY · CHẾ ĐỘ CHƠI & ÂM THANH",
			"color": Color(1.0, 0.56, 0.30),
			"rows": [
				["M  (Bản Đồ Tác Chiến)", "Mở Bản Đồ 8 Khu Vực Megalo City · Bấm chuột trái ghim tọa độ / Dịch chuyển nhanh · [N/L] Đổi Ngày/Đêm · [M/Esc] Đóng"],
				["5  ·  C  ·  H  (Kho 5 Xe DekaMachine)", "[5] Mở 5 Cửa Kho Bay 01–05 & Phóng 5 Xe Bánh Lăn (hoặc Thu Hồi Về Kho) · [C] Hợp Thể 5 Xe → Dekaranger Robo 45m / Tách 5 Xe · [4] Lái Đội 5 Xe / Robo 45m"],
				["F7  ·  F8  (Bật/Tắt Quái & Boss)", "[F7] Bật/Tắt Quái Alienizer (Bãi tập & Đợt quái nhỏ) · [F8] Bật/Tắt Boss Rồng Daijinryuu 82m ngoài Đại lộ (độc lập nhau!)"],
				["F2  ·  F3", "[F2] Bật/Tắt Chế Độ Tập Phim Dekaranger (Pha 1 Bộ Chiến -> Pha 2 Boss Rồng 82m) · [F3] Bật/Tắt Ep.13 Bách Nhân Trảm (1 vs 100)"],
				["L  ·  Shift + N  ·  F10", "[L] Đổi ánh sáng Ngày / Hoàng Hôn / Đêm · [Shift+N] Chu kỳ Mặt Trời 24H · [F10] Reset Mục Tiêu Tập Luyện"],
				["F6  ·  F4  ·  F1  ·  F9", "[F6] Bật/Tắt Nhạc Nền OST Dekaranger · [F4] Sổ Tay Phím này · [F1] Bảng QA · [F9] Hub Đổi Nhân Vật (DekaMaster #100 / DekaRed #01)"],
				["Esc  /  Tab  ·  Scroll", "[Esc / Tab] Khóa hoặc Thả con trỏ chuột để bấm trực tiếp thẻ kỹ năng & nút HUD · [Scroll] Zoom Camera 3P"],
			]
		},
	]

	# Balanced Content-Hugged 2-Row Grid (zero dead vertical void, crisp aligned key pills!)
	var row_top := HBoxContainer.new()
	row_top.add_theme_constant_override("separation", 14)
	root_vb.add_child(row_top)

	var row_bot := HBoxContainer.new()
	row_bot.add_theme_constant_override("separation", 14)
	root_vb.add_child(row_bot)

	for si in sections.size():
		var sec: Dictionary = sections[si]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col: Color = sec["color"]
		card.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.026, 0.068, 0.138, 0.95), Color(col.r, col.g, col.b, 0.85), 8, 2, 13))
		if si < 2:
			row_top.add_child(card)
		else:
			row_bot.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 7)
		card.add_child(cvb)

		if si == 0:
			_help_sec1_card = card
			var sh_hb := HBoxContainer.new()
			sh_hb.add_theme_constant_override("separation", 8)
			cvb.add_child(sh_hb)
			_help_sec1_title = _mk_label(sec["title"], 14, col, true)
			_help_sec1_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sh_hb.add_child(_help_sec1_title)
			_help_btn_dm = _mk_role_chip_btn("#100 DEKAMASTER", func(): _set_help_role_tab("dekamaster"))
			sh_hb.add_child(_help_btn_dm)
			_help_btn_dr = _mk_role_chip_btn("#01 DEKARED", func(): _set_help_role_tab("dekared"))
			sh_hb.add_child(_help_btn_dr)
			_help_sec1_sep = ColorRect.new()
			_help_sec1_sep.custom_minimum_size = Vector2(0, 1)
			_help_sec1_sep.color = Color(col.r, col.g, col.b, 0.48)
			cvb.add_child(_help_sec1_sep)
			_help_sec1_rows_box = VBoxContainer.new()
			_help_sec1_rows_box.add_theme_constant_override("separation", 7)
			cvb.add_child(_help_sec1_rows_box)
			_set_help_role_tab("dekamaster")
			continue

		var sh := _mk_label(sec["title"], 14, col, true)
		cvb.add_child(sh)

		var sep := ColorRect.new()
		sep.custom_minimum_size = Vector2(0, 1)
		sep.color = Color(col.r, col.g, col.b, 0.48)
		cvb.add_child(sep)

		for row in sec["rows"]:
			_add_help_row(cvb, row[0], row[1], col)

	# Pro-Combat Tactical Tip Strip (covers BOTH DekaMaster #100 & DekaRed #01!)
	var tip_p := PanelContainer.new()
	tip_p.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.05, 0.11, 0.20, 0.94), Color(1.0, 0.84, 0.24, 0.80), 7, 1, 8))
	root_vb.add_child(tip_p)
	var foot := _mk_label("MẸO CHIẾN THUẬT S.P.D.: Canh [RMB] <= 0.38s kích hoạt PHẢN TRẢM (#100) / XẠ KÍCH PHẢN ĐÒN (#01) · Giữ [Shift] <= 0.48s lúc Boss bắn = CHẮN HOÀN HẢO (0 DMG + 25% Volcanic) · [J] Guilty = 2× DMG + 100% Gauge · [F9] Đổi nhân vật bất cứ lúc nào!", 12, Color(1.0, 0.92, 0.62), true)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_p.add_child(foot)


func _add_help_row(parent_vb: VBoxContainer, key_txt: String, desc_txt: String, col: Color) -> void:
	var rhb := HBoxContainer.new()
	rhb.add_theme_constant_override("separation", 10)
	parent_vb.add_child(rhb)

	var kp := PanelContainer.new()
	kp.custom_minimum_size = Vector2(204, 0)
	kp.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var kst := StyleBoxFlat.new()
	kst.bg_color = Color(0.06, 0.16, 0.30, 0.94)
	kst.border_color = Color(col.r, col.g, col.b, 0.72)
	kst.set_border_width_all(1)
	kst.set_corner_radius_all(4)
	kst.content_margin_left = 7; kst.content_margin_right = 7; kst.content_margin_top = 3; kst.content_margin_bottom = 3
	kp.add_theme_stylebox_override("panel", kst)
	rhb.add_child(kp)
	kp.add_child(_mk_label(key_txt, 11, Color(1.0, 0.92, 0.46), true))

	var dl := _mk_label(desc_txt, 13, Color(0.92, 0.97, 1.0), false, true)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rhb.add_child(dl)


func _set_help_role_tab(role_id: String) -> void:
	_help_active_role = "dekared" if role_id == "dekared" else "dekamaster"
	if _help_sec1_rows_box == null:
		return
	for ch in _help_sec1_rows_box.get_children():
		ch.queue_free()
	var is_dr := (_help_active_role == "dekared")
	var col := Color(1.0, 0.42, 0.34) if is_dr else Color(0.28, 0.92, 1.0)
	if _help_sec1_title != null:
		_help_sec1_title.text = "01 · DEKARED #01 — BỘ CHIẾN & SONG SÚNG D-MAGNUM (JUUKUNDOU)" if is_dr else "01 · DEKAMASTER #100 — BỘ CHIẾN & KIẾM PHÁP D-SWORD VEGA"
		_help_sec1_title.add_theme_color_override("font_color", col)
	if _help_sec1_sep != null:
		_help_sec1_sep.color = Color(col.r, col.g, col.b, 0.48)
	if _help_sec1_card != null:
		_help_sec1_card.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.026, 0.068, 0.138, 0.95), Color(col.r, col.g, col.b, 0.85), 8, 2, 13))
	if _help_btn_dm != null:
		_style_dock_btn(_help_btn_dm, not is_dr, Color(0.28, 0.92, 1.0))
	if _help_btn_dr != null:
		_style_dock_btn(_help_btn_dr, is_dr, Color(1.0, 0.42, 0.34))

	var rows: Array
	if is_dr:
		rows = [
			["W A S D  /  Shift  /  Space", "Đi bộ · Giữ Shift chạy nhanh (phanh trượt gót!) · Nhảy (Vượt cầu thang HQ)"],
			["Q", "Rút / Xoay thu Song Súng D-Magnum 01 & 02 (Chuyển Tay Không / Akimbo Gun-Fu)"],
			["LMB (Chuột Trái)", "Tay không: Combo 3 đòn -> Juukundou · Cầm súng: Song Súng Akimbo 3 Phát tầm xa 44m"],
			["Space + LMB (Trên không)", "Air Drop-Shot — Nhảy bắn song súng không trung & đáp đất chấn động"],
			["RMB (Chuột Phải)", "Cầm súng (Giữ): Ngắm Chặn & Phản Tia Laze (<=0.38s = Xạ Kích Phản Đòn!) · Tay không: Rút súng"],
			["Z  hoặc  MMB (Chuột Giữa)", "Khóa / Hủy Khóa mục tiêu Alienizer trong tầm 44m (Tự động ngắm bắn D-Magnum!)"],
			["Alt / Ctrl   ·   C", "Phantom Dash (Lướt tàn ảnh đỏ-vàng bất tử ngắn) · Tactical Dodge (Lách né)"],
			["F  ·  U  ·  R  ·  B  ·  N", "[F] Gun-Kata 360° · [U] Quick-Draw Snap · [R] Akimbo Burst · [B] Back-Spin 360° · [N] Cross-Fire X"],
			["K  ·  J  ·  X", "[K] Face On (+320 HP, +22% tốc) · [J] JUDGEMENT #01 (Guilty = 100% & 2× DMG) · [X] HYBRID MAGNUM (>=70%)"],
			["T  ·  G  ·  H  ·  F9", "[T] Ra lệnh · [G] Hô Danh #01 (+35% Gauge) · [H] Thu hồi HQ · [F9] Hub Đổi Nhân Vật"],
		]
	else:
		rows = [
			["W A S D  /  Shift  /  Space", "Đi bộ · Giữ Shift chạy nhanh · Nhảy (Vượt cầu thang HQ)"],
			["Q", "Rút / Tra kiếm D-Sword Vega (Chuyển đổi Tay Không / Kiếm Pháp)"],
			["LMB (Chuột Trái)", "Tay không: Combo 3 đòn -> Quyền Cước · Cầm kiếm: 4 Chuỗi Liên Kiếm (Vega -> Bách Nhân 5 Kiếm -> Cross-X -> Xuyên Tâm)"],
			["Space + LMB (Trên không)", "Air Helm Breaker — Chém bổ sấm sét từ trên không xuống mặt đất"],
			["RMB (Chuột Phải)", "Cầm kiếm (Giữ): Chắn & Phản Đạn Laze (Canh <=0.38s = Phản Trảm!) · Tay không: Múa Kiếm Thủ 90°"],
			["Z  hoặc  MMB (Chuột Giữa)", "Khóa / Hủy Khóa mục tiêu Alienizer trong tầm 32m"],
			["Alt / Ctrl   ·   C", "Phantom Dash (Lướt tàn ảnh bất tử ngắn) · Tactical Dodge (Lách né)"],
			["F  ·  U  ·  R  ·  B  ·  N", "[F] Xoáy 360° · [U] Cư Hợp · [R] Thượng Trảm · [B] Bối Trảm · [N] Cross-X (tự rút kiếm · [F10] Reset địch tập)"],
			["K  ·  J  ·  X", "[K] Face On (+320 HP, +22% tốc) · [J] JUDGEMENT #100 (Guilty = 100% & 2× DMG) · [X] VEGA IMPULSE (>=70%)"],
			["T  ·  G  ·  H  ·  F9", "[T] Ra lệnh · [G] Hô Danh #100 (+35% Gauge) · [H] Thu hồi HQ · [F9] Hub Đổi Nhân Vật"],
		]
	for r in rows:
		_add_help_row(_help_sec1_rows_box, r[0], r[1], col)


func set_tactical_map_open(open: bool) -> void:
	if open and _panel_help_modal != null and _panel_help_modal.visible:
		_panel_help_modal.visible = false
	if tactical_map != null:
		tactical_map.visible = open
	_sync_modal_visibility()


func is_tactical_map_open() -> bool:
	return tactical_map != null and tactical_map.visible


func set_controls_help_open(open: bool, role_id: String = "") -> void:
	if open:
		if is_tactical_map_open():
			tactical_map.visible = false
		if role_id != "":
			_set_help_role_tab(role_id)
	if _panel_help_modal != null:
		_panel_help_modal.visible = open
	_sync_modal_visibility()
	if _dock_btn_help != null:
		_style_dock_btn(_dock_btn_help, open, Color(1.0, 0.86, 0.28))


func is_controls_help_open() -> bool:
	return _panel_help_modal != null and _panel_help_modal.visible


func is_episode_clear_open() -> bool:
	return _panel_clear != null and _panel_clear.visible


func toggle_qa_panel() -> void:
	_panel_qa.visible = not _panel_qa.visible


func show_voice_line(speaker: String, text: String, dur: float = 3.6) -> void:
	var full := "[%s]: \"%s\"" % [speaker, text]
	_lbl_voice.text = full
	if full.length() > 96:
		_lbl_voice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lbl_voice.custom_minimum_size = Vector2(1080.0, 0.0)
	else:
		_lbl_voice.autowrap_mode = TextServer.AUTOWRAP_OFF
		_lbl_voice.custom_minimum_size = Vector2.ZERO
	_panel_voice.visible = true
	_voice_timer = dur


func clear_voice_line() -> void:
	_panel_voice.visible = false
	_voice_timer = 0.0


func set_reticle_visible(vis: bool) -> void:
	if _overlay != null:
		_overlay.reticle_hidden = not vis
		_overlay.queue_redraw()


func trigger_hitmarker(is_heavy: bool = false) -> void:
	if _overlay != null:
		_overlay.hitmarker_t = 0.22
		_overlay.hitmarker_heavy = is_heavy
		_overlay.queue_redraw()


func set_mecha_lock_screen_pos(sp: Vector2) -> void:
	if _overlay != null and _overlay.lock_screen_pos.distance_squared_to(sp) > 2.25:
		_overlay.lock_screen_pos = sp
		_overlay.queue_redraw()


func flash_screen_feedback(col: Color, alpha: float = 0.30) -> void:
	if _overlay != null:
		_overlay.vignette_col = col
		_overlay.vignette_alpha = maxf(_overlay.vignette_alpha, clampf(alpha, 0.0, 0.55))
		_overlay.queue_redraw()


func register_hit(dmg: float, atk_name: String, killed: bool) -> void:
	_combo_count += 1
	max_combo_session = maxi(max_combo_session, _combo_count)
	_combo_dmg += dmg
	_combo_timer = 3.2
	_last_atk_name = atk_name + (" · HẠ GỤC!" if killed else "")
	_lbl_combo.text = "COMBO x%d\n%s\nTỔNG: %d DMG" % [_combo_count, _last_atk_name, int(_combo_dmg)]
	_panel_combo.visible = true
	trigger_hitmarker(killed or dmg >= 140.0)


func update_judgement_overlay(show: bool, spinning: bool, active_is_x: bool, verdict_txt: String) -> void:
	if _panel_judgement == null:
		return
	_panel_judgement.visible = show
	if not show:
		return
	var o_lit := (not active_is_x)
	var x_lit := active_is_x
	_judge_o_panel.add_theme_stylebox_override("panel", _sb_judge_o_lit if o_lit else _sb_judge_o_dim)
	_judge_x_panel.add_theme_stylebox_override("panel", _sb_judge_x_lit if x_lit else _sb_judge_x_dim)
	_lbl_judge_verdict.text = verdict_txt
	_lbl_judge_verdict.add_theme_color_override("font_color", Color(1.0, 0.36, 0.28) if (not spinning and x_lit) else (Color(0.34, 1.0, 0.70) if (not spinning and o_lit) else Color(1.0, 0.88, 0.34)))


func show_episode_clear(title_mode: String, rank: String, elapsed_s: float, kills: int, deflected: int, hero_role: String = "dekamaster") -> void:
	if _panel_clear == null:
		return
	var is_dr := (hero_role == "dekared")
	var r_col := Color(1.0, 0.86, 0.20) if rank == "S" else (Color(1.0, 0.42, 0.32) if (rank == "A" and is_dr) else (Color(0.32, 0.92, 1.0) if rank == "A" else Color(0.84, 0.88, 0.94)))
	var motto_s := "HỎA CẦU RỰC LỬA S.P.D. #01!!" if is_dr else "CHÓ SĂN ĐỊA NGỤC HOÀN HẢO!"
	var motto := motto_s if rank == "S" else ("CHIẾN CÔNG XUẤT SẮC S.P.D.!" if rank == "A" else "HOÀN THÀNH NHIỆM VỤ S.P.D.")
	_lbl_clear_rank.text = "HẠNG %s  —  %s" % [rank, motto]
	_lbl_clear_rank.add_theme_color_override("font_color", r_col)
	var mins := int(elapsed_s) / 60
	var secs := int(elapsed_s) % 60
	var def_lbl := "Tia Laze đã Chặn/Phản" if is_dr else "Số tia Laze đã Phản Đạn"
	_lbl_clear_stats.text = "%s\nThời gian hoàn thành: %02d:%02d  ·  Quái Alienizer đã hạ: %d\nMax Combo: x%d  ·  %s: %d" % [
		title_mode, mins, secs, kills, max_combo_session, def_lbl, deflected
	]
	_panel_clear.visible = true


func hide_episode_clear() -> void:
	if _panel_clear != null:
		_panel_clear.visible = false


func update_dock_and_mission(active_form: int, mode_id: int, mission_info: Dictionary, is_mecha: bool = false, bgm_on: bool = true, light_short: String = "NGÀY", alert_on: bool = false, monsters_on: bool = true, boss_on: bool = true, hero_role: String = "dekamaster", dkr_ai_on: bool = false, hangar_state: int = 0) -> void:
	if is_tactical_map_open() or is_controls_help_open() or is_role_hub_open():
		return
	var dkey := "%d|%d|%s|%s|%s|%s|%s|%s|%s|%s|%d" % [active_form, mode_id, str(is_mecha), str(bgm_on), light_short, str(alert_on), str(monsters_on), str(boss_on), hero_role, str(dkr_ai_on), hangar_state]
	if dkey != _dock_cache_key:
		_dock_cache_key = dkey
		var form_cols := [Color(0.24, 0.88, 1.0), Color(0.22, 1.0, 0.56), Color(1.0, 0.80, 0.24), Color(1.0, 0.34, 0.24)]
		for i in _dock_form_btns.size():
			var is_sel := (i == active_form) or (i == 3 and active_form == 4)
			_style_dock_btn(_dock_form_btns[i], is_sel, form_cols[i])
		if _dock_btn_dkr_ai != null:
			_dock_btn_dkr_ai.text = "[S+4] AI:ON" if dkr_ai_on else "[S+4] AI"
			_style_dock_btn(_dock_btn_dkr_ai, dkr_ai_on, Color(1.0, 0.62, 0.22))
		if _dock_btn_hangar != null:
			var h_open := (hangar_state != 0)
			_dock_btn_hangar.text = "[5] VỀ KHO" if (hangar_state == 2 or hangar_state == 4) else ("[5] MỞ..." if (hangar_state == 1 or hangar_state == 6) else "[5] MỞ KHO")
			_style_dock_btn(_dock_btn_hangar, h_open, Color(0.26, 0.92, 1.0))
		if _dock_btn_gattai != null:
			# Avoid duplicate [C] hotkey while piloting DekaBase HQ/Crawler/Robo (where [C] toggles Cockpit Subcam!)
			_dock_btn_gattai.visible = not (is_mecha and active_form <= 2)
			var is_comb := (hangar_state == 4)
			_dock_btn_gattai.text = "[C] TÁCH 5X" if is_comb else ("[C] HỢP THỂ!" if hangar_state == 2 else "[C] GATTAI")
			_style_dock_btn(_dock_btn_gattai, is_comb or hangar_state == 2, Color(1.0, 0.38, 0.24) if is_comb else Color(1.0, 0.84, 0.22))

		if _dock_foot_group != null:
			_dock_foot_group.visible = not is_mecha
		if _dock_mecha_group != null:
			_dock_mecha_group.visible = is_mecha

		if _dock_foot_btns.size() >= 2:
			_style_dock_btn(_dock_foot_btns[0], mode_id == 1, Color(1.0, 0.86, 0.24))
			_style_dock_btn(_dock_foot_btns[1], mode_id == 2, Color(1.0, 0.34, 0.26))
		if _dock_mecha_btns.size() >= 5:
			_style_dock_btn(_dock_mecha_btns[0], mode_id == 1, Color(1.0, 0.86, 0.24))
			_dock_mecha_btns[2].visible = (active_form != 3 and active_form != 4)
			_style_dock_btn(_dock_mecha_btns[3], alert_on, Color(1.0, 0.32, 0.24))
			_dock_mecha_btns[4].text = "[E] RỜI" if (active_form == 3 or active_form == 4) else "[E] GHẾ"

		if _dock_btn_monsters != null:
			_dock_btn_monsters.text = "[F7] QUÁI" if monsters_on else "[F7] QUÁI:0"
			_style_dock_btn(_dock_btn_monsters, monsters_on, Color(1.0, 0.62, 0.20))
		if _dock_btn_boss != null:
			_dock_btn_boss.text = "[F8] BOSS" if boss_on else "[F8] BOSS:0"
			_style_dock_btn(_dock_btn_boss, boss_on, Color(1.0, 0.30, 0.26))
		if _dock_btn_light != null:
			_dock_btn_light.text = "[L] %s" % light_short
		if _dock_btn_ost != null:
			_dock_btn_ost.text = "[F6] OST" if bgm_on else "[F6] OST:0"
			_style_dock_btn(_dock_btn_ost, bgm_on, Color(0.32, 0.96, 0.66))
		if _dock_btn_role != null:
			var is_dr_b := (hero_role == "dekared")
			_dock_btn_role.text = "[F9] #01" if is_dr_b else "[F9] #100"
			_style_dock_btn(_dock_btn_role, true, Color(1.0, 0.30, 0.24) if is_dr_b else Color(0.24, 0.90, 1.0))

	if _panel_mission != null:
		var show_m := not mission_info.is_empty() and bool(mission_info.get("active", false))
		_panel_mission.visible = show_m
		if show_m:
			_lbl_mission_title.text = str(mission_info.get("title", "NHIỆM VỤ S.P.D."))
			_lbl_mission_body.text = str(mission_info.get("body", ""))
			_bar_mission.max_value = float(mission_info.get("max_v", 100.0))
			_bar_mission.value = float(mission_info.get("cur_v", 0.0))


func set_ruby_flash(alpha: float) -> void:
	if _ruby_flash_rect != null:
		var a := clampf(alpha, 0.0, 0.85)
		_ruby_flash_rect.color.a = a
		_ruby_flash_rect.visible = (a > 0.002)


func set_transform_director_bar(vis: bool, cam_label: String = "", speed_label: String = "") -> void:
	if _panel_tf_bar == null:
		return
	_panel_tf_bar.visible = vis and not _cinema_mode_active
	if vis and _lbl_tf_bar != null:
		_lbl_tf_bar.text = "BIẾN HÌNH CHUẨN PHIM (%s · %s)  |" % [cam_label, speed_label]


func show_cinema_beat_title(title_jp: String, subtitle_vn: String, accent: Color) -> void:
	if _lbl_cinema_title != null:
		_lbl_cinema_title.text = title_jp
		_lbl_cinema_title.add_theme_color_override("font_color", accent)
	if _lbl_cinema_sub != null:
		_lbl_cinema_sub.text = subtitle_vn
	if _cinema_top_style != null:
		_cinema_top_style.border_color = Color(accent.r, accent.g, accent.b, 0.92)


func toggle_cinema_clean_hud() -> bool:
	## Pure 2.35:1 Theatrical Film Mode [H]: hides controls & text slates inside letterbox bars while keeping sleek matte-black cinema framing!
	_cinema_clean_film = not _cinema_clean_film
	_apply_cinema_clean_state()
	return _cinema_clean_film


func _apply_cinema_clean_state() -> void:
	if _cinema_top_bar != null and _cinema_top_bar.get_child_count() > 0:
		(_cinema_top_bar.get_child(0) as CanvasItem).visible = not _cinema_clean_film
	if _cinema_bot_bar != null and _cinema_bot_bar.get_child_count() > 0:
		(_cinema_bot_bar.get_child(0) as CanvasItem).visible = not _cinema_clean_film
	if _btn_tf_clean != null:
		_btn_tf_clean.text = "[H] Hiện HUD" if _cinema_clean_film else "[H] Phim Thuần"
		_style_dock_btn(_btn_tf_clean, _cinema_clean_film, Color(0.82, 0.72, 1.0))


func _update_cinema_letterbox_bars() -> void:
	## Exact 2.35:1 Theatrical Cinemascope Bar Height dynamically fitted to viewport resolution!
	var vp := get_viewport()
	if vp == null:
		return
	var sz := vp.get_visible_rect().size
	var bar_h := clampf((sz.y - (sz.x / 2.35)) * 0.5, 68.0, 148.0)
	if _cinema_top_bar != null:
		_cinema_top_bar.offset_top = 0.0
		_cinema_top_bar.offset_bottom = bar_h
	if _cinema_bot_bar != null:
		_cinema_bot_bar.offset_top = -bar_h
		_cinema_bot_bar.offset_bottom = 0.0


func set_cinema_mode(active: bool, cam_label: String = "Đạo Diễn Toei", speed_label: String = "1× Chuẩn Phim", is_paused: bool = false, prog_01: float = 0.0, slate_txt: String = "2.35:1  ·  30FPS") -> void:
	if active != _cinema_mode_active:
		_cinema_mode_active = active
		if not active:
			_cinema_clean_film = false
			_apply_cinema_clean_state()
		else:
			_update_cinema_letterbox_bars()
		if _cinema_top_bar != null: _cinema_top_bar.visible = active
		if _cinema_bot_bar != null: _cinema_bot_bar.visible = active
		if _overlay != null: _overlay.visible = not active
		if _panel_stat != null: _panel_stat.visible = not active
		if _tc_stack != null: _tc_stack.visible = not active
		if _tr_box != null: _tr_box.visible = not active
		if _panel_ctrl != null: _panel_ctrl.visible = not active
		if _panel_tf_bar != null: _panel_tf_bar.visible = false
		if active:
			if _panel_prompt != null: _panel_prompt.visible = false
			if _panel_skills != null: _panel_skills.visible = false
			if _panel_qa != null: _panel_qa.visible = false
			if _bot_stack != null: _bot_stack.offset_bottom = -68
		else:
			if _bot_stack != null: _bot_stack.offset_bottom = -10
	if active:
		if _cinema_prog_bar != null: _cinema_prog_bar.value = clampf(prog_01, 0.0, 1.0) * 100.0
		if _lbl_cinema_slate != null: _lbl_cinema_slate.text = slate_txt
		if _btn_tf_cam != null: _btn_tf_cam.text = "[C] %s" % cam_label
		if _btn_tf_spd != null: _btn_tf_spd.text = "[V] %s" % speed_label
		if _btn_tf_pause != null:
			var cp_i := 1 if is_paused else 0
			if cp_i != _cinema_pause_cache:
				_cinema_pause_cache = cp_i
				_btn_tf_pause.text = "[P] Tiếp Tục" if is_paused else "[P] Tạm Dừng"
				_style_dock_btn(_btn_tf_pause, is_paused, Color(0.32, 0.98, 0.68))
		if _lbl_cinema_status != null:
			_lbl_cinema_status.text = "|| TẠM DỪNG" if is_paused else "> TOEI FILM"
		if _lbl_cinema_orbit_hint != null:
			_lbl_cinema_orbit_hint.visible = (cam_label.find("360") >= 0)


func flash_transition(on_mid: Callable) -> void:
	_fade_rect.visible = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.92, 0.18)
	tw.tween_callback(on_mid)
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.28)
	tw.tween_callback(func(): _fade_rect.visible = false)


func _friendly_clip_label(raw: String) -> String:
	if raw.find("Ultimate_JusticeFlash") >= 0: return "JUDGEMENT SWORD: JUSTICE FLASH!!"
	if raw.find("Sword_Combo3_Cleave") >= 0: return "Chém Bổ Kiếm Phán Quyết #3"
	if raw.find("Sword_Combo2") >= 0: return "Chém Ngược Kiếm Phán Quyết #2"
	if raw.find("Sword_Combo1") >= 0: return "Chém Chéo Kiếm Phán Quyết #1"
	if raw.find("Signal_Cannon") >= 0: return "Pháo Tín Hiệu Signal Cannon (3 Phát)"
	if raw.find("Spin_Kick") >= 0: return "Đá Xoáy Không Trung 360°"
	if raw.find("PatArmor_Flash") >= 0: return "Đèn Pha PatArmor Flash Stun"
	if raw.find("DekaRobo_Hero_RollCall") >= 0: return "Hô Danh Dekaranger Robo (45m)"
	if raw.find("DekaRobo_Run_Dash") >= 0: return "Chạy Tốc Độ Cao 115 km/h"
	if raw.find("DekaRobo_Guard") >= 0: return "Chắn Kiếm & Phản Đòn"
	if raw.find("DekaRobo_Hit_Stagger") >= 0: return "Trúng Đòn Giật Lùi"
	if raw.find("DekaRobo_Knockdown") >= 0: return "Ngã & Bật Dậy Chiến Đấu"
	if raw.find("DekaRobo_Idle_Ready") >= 0: return "Trực Chiến 5 Chiến Xa PatMachines"
	if raw.find("Full_Burst_AllOut") >= 0: return "EP.50 ALL-OUT FULL BURST!!"
	if raw.find("VolcanicBuster") >= 0: return "VOLCANIC BUSTER 60M-HP!!"
	if raw.find("Double_Hammer") >= 0: return "Song Quyền Double Hammer"
	if raw.find("Uppercut_Sky") >= 0: return "Thăng Thiên Quyền Uppercut"
	if raw.find("Backhand_Sweep") >= 0: return "Quét Ngang Phá Giáp 12600t"
	if raw.find("Heavy_Stomp_Quake") >= 0: return "Dậm Chân Địa Chấn 12600t"
	if raw.find("Power_Roar") >= 0: return "Quá Tải Lò Anubicium Roar"
	if raw.find("Emergency_RollCall") >= 0: return "Hô Danh Khởi Động S.P.D."
	if raw.find("Shield_Bash") >= 0: return "Húc Giáp Phản Công"
	if raw.find("Knee_Drop_Brace") >= 0: return "Hạ Gối Bắn Tỉa Cố Định"
	if raw.find("Hero_Salute") >= 0: return "Chào Chiến Thắng S.P.D."
	if raw.find("Shoulder_Cannon") >= 0: return "Song Pháo Vai Ruby"
	if raw.find("KneeLaser") >= 0: return "Song Tia Laser Gối"
	if raw.find("FingerMissile") >= 0: return "10 Tên Lửa Ngón Tay"
	if raw.find("MegaPunch") >= 0: return "Cú Đấm Siêu Trọng"
	if raw.find("Landing_Heavy") >= 0: return "Hạ Cánh Thủy Lực 12600t"
	if raw.find("Strafe_L") >= 0 or raw.find("Strafe_R") >= 0: return "Di Chuyển Ngang Chiến Thuật"
	if raw.find("Crouch_Inspect") >= 0: return "Khom Người Quan Sát"
	if raw.find("LookUp_LeanBack") >= 0: return "Ngước Nhìn Ngã Sau"
	if raw.find("Hit_Stagger_Side") >= 0: return "Trúng Đòn Ngang Sườn"
	if raw.find("Hit_Stagger_Back") >= 0: return "Trượt Lùi Phanh Ma Sát"
	if raw.find("Battle_Ready_Intro") >= 0: return "Khai Chiến S.P.D. Battle Ready"
	if raw.find("Catch_Rope_Throw") >= 0: return "Quăng Dây Khống Chế Catch-Rope"
	if raw.find("Low_Sweep_Kick") >= 0: return "Đá Phá Giáp 12.600 Tấn"
	if raw.find("Head_Butt_Ram") >= 0: return "Húc Đầu Giáp Anubian"
	if raw.find("Guard_Impact") >= 0: return "Khiên Hấp Thụ Chấn Động"
	if raw.find("Brake_Skid_Stop") >= 0: return "Phanh Trượt Gót 12.600 Tấn"
	if raw.find("Sprint_Charge") >= 0: return "Chạy Húc Xung Phong 12.600t"
	if raw.find("Knockdown_Side") >= 0: return "Ngã Ngang Sườn & Gượng Dậy"
	if raw.find("Knockdown_Back") >= 0: return "Ngã Ngửa & Gượng Dậy"
	if raw.find("Walk_Back") >= 0: return "Giật Lùi Chiến Thuật"
	if raw.find("Turn_L") >= 0 or raw.find("Turn_R") >= 0: return "Xoay Trụ 12.600 Tấn"
	if raw.find("Look_Sweep") >= 0: return "Quay Đầu & Eo Quan Sát"
	if raw.find("Idle_Scan") >= 0: return "Trực Chiến Quét Mục Tiêu"
	if raw.find("Pilot_Transform_Launch") >= 0: return "KÍCH HOẠT CHOUKYODAI KIDOU!"
	if raw.find("Pilot_Fire_Volcanic") >= 0: return "KHAI HỎA VOLCANIC BUSTER!"
	if raw.find("Pilot_Steer_Drive") >= 0: return "ĐIỀU KHIỂN CẦN LÁI ĐÔI"
	if raw.find("Pilot_Brace_Impact") >= 0: return "CHỐNG CHẤN ĐỘNG BUỒNG LÁI"
	if raw.find("Pilot_Operate") >= 0: return "Vận hành Buồng Lái"
	if raw.find("Pilot_Idle") >= 0: return "Trực chiến Ghế Chỉ Huy"
	if raw.find("Iaido_Blink") >= 0: return "Nhất Kích Cư Hợp Trảm"
	if raw.find("HyakuNin_Chain5") >= 0: return "Bách Nhân Trảm 5 Liên Kiếm"
	if raw.find("Cross_X") >= 0: return "Thập Tự Phán Quyết Cross-X"
	if raw.find("Rising_Vega") >= 0: return "Thượng Trảm Vega Fang"
	if raw.find("Spinning_Back") >= 0: return "Hồi Toàn Bối Trảm 360°"
	if raw.find("Sword_Thrust") >= 0: return "Đột Kích Xuyên Tâm"
	if raw.find("Parry_Riposte") >= 0: return "Gạt Đòn Phản Trảm!"
	if raw.find("Laser_Deflect") >= 0: return "Tam Liên Phản Đạn Laze"
	if raw.find("Tactical_Dodge") >= 0: return "Lách Bước Né Đòn"
	if raw.find("Unarmed_Roundhouse") >= 0: return "Liên Hoàn Quyền Cước"
	if raw.find("Hybrid_Magnum") >= 0: return "HYBRID MAGNUM (ĐẠI PHÁO GHÉP NÒNG)!!"
	if raw.find("Gun_Kata") >= 0: return "GUN-KATA BÃO ĐẠN 360°!"
	if raw.find("Gun_Shoot") >= 0: return "Song Súng D-Magnum Akimbo"
	if raw.find("Gun_Guard") >= 0: return "Ngắm Bắn Chặn Đạn Laze"
	if raw.find("Gun_Draw") >= 0: return "Rút Song Súng D-Magnum 01 & 02"
	if raw.find("Air_Dropshot") >= 0: return "Air Drop-Shot Xạ Kích Không Trung"
	if raw.find("Victory_Holster") >= 0: return "Tra Súng Chiến Thắng #01"
	if raw.find("Judgement") >= 0: return "JUDGEMENT TIME!"
	if raw.find("Vega_Impulse") >= 0: return "VEGA IMPULSE!!"
	if raw.find("Whirlwind") >= 0: return "Bách Nhân Trảm 360°"
	if raw.find("Guard_Parry") >= 0: return "Chặn & Phản Đạn Laze"
	if raw.find("Phantom_Dash") >= 0: return "Phantom Dash"
	if raw.find("HelmBreaker") >= 0: return "Air Helm Breaker"
	if raw.find("Emergency_Henshin") >= 0: return "Emergency! Face On!"
	if raw.find("Victory_Sheath") >= 0: return "Tra Kiếm Chiến Thắng"
	if raw.find("Guard") >= 0 or raw.find("Flourish") >= 0: return "Thủ Kiếm 90°"
	if raw.find("Sword_Slash") >= 0: return "Chém Vega Slash"
	if raw.find("Sword_Draw") >= 0: return "Rút D-Sword Vega"
	if raw.find("Melee") >= 0: return "Đòn Cận Chiến"
	if raw.find("RollCall") >= 0: return "Hô Danh #01 — 1! Hitotsu!" if raw.find("DekaRed") >= 0 else "Hô Danh #100"
	if raw.find("Talk") >= 0: return "Ra Lệnh Chỉ Huy"
	if raw.find("Run") >= 0 or raw.find("Sprint") >= 0: return "Chạy Nhanh"
	if raw.find("Walk") >= 0: return "Tuần Tra"
	return "Sẵn Sàng"


func update_hud(is_mecha: bool, status: Dictionary, prompt_txt: String, player_pos: Vector3, player_yaw: float, blips: Array[Dictionary], target_in_range: bool, giant_dist: float, hq_info: Dictionary = {}, bridge_info: Dictionary = {}, boss_warn: String = "", boss_info: Dictionary = {}, mouse_captured: bool = false) -> void:
	if _cinema_mode_active or is_tactical_map_open() or is_controls_help_open() or is_role_hub_open():
		return
	var fp: bool = bool(status.get("is_first_person", false))
	var inside_hq: bool = (not is_mecha) and bool(hq_info.get("inside_hq", false))
	var in_elev: bool = inside_hq and bool(hq_info.get("in_elevator", false))
	var in_live_bridge: bool = (not is_mecha) and bool(bridge_info.get("in_bridge", false)) and int(bridge_info.get("form", 0)) != 0
	if _top_compass_spacer != null:
		_top_compass_spacer.visible = (not is_mecha and fp)

	var mc_i := 1 if mouse_captured else 0
	if mc_i != _mouse_cache and _lbl_mouse_hint != null:
		_mouse_cache = mc_i
		if mouse_captured:
			_lbl_mouse_hint.text = "CHUỘT: CHIẾN ĐẤU [ESC/TAB Thả Bấm HUD]"
			_lbl_mouse_hint.add_theme_color_override("font_color", Color(0.56, 0.88, 1.0))
		else:
			_lbl_mouse_hint.text = "CHUỘT: TỰ DO BẤM HUD [LMB Khóa Chiến Đấu]"
			_lbl_mouse_hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32))

	# Giant Boss 75m Top-Center Tactical Health Bar!
	var show_boss := false
	if not boss_info.is_empty() and bool(boss_info.get("alive", false)) and not inside_hq and not in_live_bridge:
		var ai_on: bool = bool(boss_info.get("ai_enabled", false))
		var b_dist: float = float(boss_info.get("dist", giant_dist))
		show_boss = (is_mecha and b_dist > 0.0 and b_dist < 360.0) or ai_on or (b_dist > 0.0 and b_dist < 140.0)
	if _panel_boss_bar != null:
		_panel_boss_bar.visible = show_boss
		if show_boss:
			var b_hp: float = float(boss_info.get("hp", 5000.0))
			var b_max: float = maxf(1.0, float(boss_info.get("max_hp", 5000.0)))
			var b_nm: String = str(boss_info.get("name", "QUÁI VẬT CƠ KHÍ KHỔNG LỒ (75M)"))
			var b_dist_i := int(float(boss_info.get("dist", giant_dist)))
			var b_ratio := b_hp / b_max
			_set_lbl(_lbl_boss_name, "MỤC TIÊU CẤP S · %s" % b_nm)
			_set_lbl(_lbl_boss_hp, "%d / %d HP  ·  %dm" % [int(b_hp), int(b_max), b_dist_i])
			var b_col := Color(1.0, 0.24, 0.18) if b_ratio < 0.35 else Color(1.0, 0.62, 0.16)
			_gauge_boss.set_values(b_hp, b_max, b_col, -1.0)

	if not is_mecha:
		var is_dr: bool = str(status.get("hero_role", "dekamaster")) == "dekared"
		var badge_s: String = str(status.get("badge", "01" if is_dr else "100"))
		var hero_acc: Color = Color(1.0, 0.42, 0.34) if is_dr else Color(0.24, 0.90, 1.0)
		var bkey := "%s|%s" % [badge_s, str(boss_warn != "")]
		if bkey != _badge_cache_key:
			_badge_cache_key = bkey
			_badge_crest.badge_text = badge_s
			_badge_crest.accent_col = hero_acc
			_badge_crest.bg_tint = Color(0.24, 0.05, 0.07, 0.96) if is_dr else Color(0.05, 0.16, 0.34, 0.96)
			_badge_crest.alert_on = (boss_warn != "")
			_badge_crest.queue_redraw()
			_lbl_title.add_theme_color_override("font_color", Color(1.0, 0.48, 0.38) if is_dr else Color(0.36, 0.94, 1.0))
		var want_stat_bd := Color(1.0, 0.30, 0.24, 0.92) if boss_warn != "" else Color(hero_acc.r, hero_acc.g, hero_acc.b, 0.88)
		if _stat_style.border_color != want_stat_bd:
			_stat_style.border_color = want_stat_bd

		_set_lbl(_lbl_title, str(status.get("hero_title", "S.P.D. #100  ·  DEKAMASTER")))
		var w_drawn: bool = bool(status.get("weapon_drawn", false))
		var w_txt := str(status.get("weapon_name", "D-SWORD VEGA" if w_drawn else "TAY KHÔNG (CẬN CHIẾN)"))
		var c_txt := "1P KÍNH VISOR" if fp else "3P HÀNH ĐỘNG"
		_set_lbl(_lbl_sub, "VŨ KHÍ: %s  |  %s" % [w_txt, c_txt])
		var cur_hp: float = float(status["hp"])
		var max_hp_v: float = maxf(1.0, float(status["max_hp"]))
		var hp_col := Color(1.0, 0.26, 0.20) if (cur_hp / max_hp_v) < 0.30 else Color(0.18, 0.88, 0.56)
		_gauge_hp.set_values(cur_hp, max_hp_v, hp_col, -1.0)
		_set_lbl(_lbl_hp, "%s HP: %d / %d" % ["GIÁP DEKARED" if is_dr else "GIÁP CHỈ HUY", int(cur_hp), int(max_hp_v)])

		var vg: float = float(status["vega_gauge"])
		var g_nm: String = str(status.get("gauge_name", "VEGA GAUGE"))
		var u_nm: String = str(status.get("ult_name", "VEGA IMPULSE"))
		_gauge_energy.set_values(vg, 100.0, Color(1.0, 0.36, 0.22) if vg >= 70.0 else Color(0.98, 0.74, 0.16), 0.70)
		_set_lbl(_lbl_energy, "%s: %d%% %s" % [g_nm, int(vg), ("· %s SẴN SÀNG! [X]" % u_nm) if vg >= 70.0 else ""])

		if in_live_bridge:
			var f_nm := "CRAWLER (39.5m)" if int(bridge_info.get("form", 1)) == 1 else "DEKABASE ROBO (75.5m)"
			_set_lbl(_lbl_mode_badge, "VỊ TRÍ: CẦU CHỈ HUY %s" % f_nm)
		elif inside_hq:
			_set_lbl(_lbl_mode_badge, "VỊ TRÍ: %s" % str(hq_info.get("floor_name", "HQ")))
		else:
			_set_lbl(_lbl_mode_badge, "TRẠNG THÁI: %s  |  %.1f m/s" % [_friendly_clip_label(str(status["clip_name"])), float(status["speed_mps"])])

		var fsk: Dictionary = status.get("foot_skills", {})
		var tags: Array[String] = []
		var sb_t: float = float(fsk.get("speed_buff_t", 0.0))
		if sb_t > 0.05:
			tags.append("FACE ON +22%% (%.1fs)" % sb_t)
		var lk_nm: String = str(status.get("lock_name", ""))
		var lk_d: float = float(status.get("lock_dist", -1.0))
		if lk_nm != "":
			tags.append("KHÓA: %s (%dm)" % [lk_nm, int(lk_d)] if lk_d > 0.0 else ("KHÓA: %s" % lk_nm))
		var def_cnt: int = int(status.get("deflected", 0))
		if def_cnt > 0:
			tags.append("%s: %d" % ["CHẶN ĐẠN" if is_dr else "PHẢN ĐẠN", def_cnt])
		_lbl_buff_line.visible = not tags.is_empty()
		if _lbl_buff_line.visible:
			_set_lbl(_lbl_buff_line, "  ·  ".join(tags))

		# Adaptive Symmetric Zero-Duplication Keystrip (clean 1-line combat bar for BOTH DekaRed #01 & DekaMaster #100!)
		if in_live_bridge:
			_set_keystrip(
				"CẦU CHỈ HUY: [WASD+Shift] Đi/Chạy · [E] Ngồi Ghế / Bệ #1-#3 / Cửa Cuốn Đổ Bộ · [Q] Rút Vũ Khí · [P] Lái Nhanh",
				"[1-3] Đổi 3 Dạng · [V] 1P/3P · [F9] Đổi Nhân Vật · [M] Bản Đồ · [L] Ánh Sáng · [F6] OST · [F4] Toàn Bộ Phím · [Esc] Chuột"
			)
		elif in_elev:
			_set_keystrip(
				"THANG MÁY KÍNH HQ: [1] F1 Sảnh · [2] F2 Lò · [3] F3 DekaRoom · [4] F4 Sảnh Kính · [5] F5 Buồng Lái · [E] Lên Thẳng F5",
				"[V] 1P/3P · [P] Vào Buồng Lái Nhanh · [F9] Đổi Nhân Vật · [M] Bản Đồ · [F6] OST · [F4] Toàn Bộ Phím · [Esc] Chuột"
			)
		elif inside_hq:
			_set_keystrip(
				"NỘI THẤT HQ 5 TẦNG: [WASD+Shift] Đi/Chạy · [Space] Nhảy · [E] Cửa / Thang Máy / Lò F2 / Bàn F3 / Ghế F5 · [P] Lái Nhanh",
				"[1-3] Biến Hình · [Q] Vũ Khí · [V] 1P/3P · [F9] Đổi Nhân Vật · [M] Bản Đồ · [L] Ánh Sáng · [F4] Toàn Bộ Phím · [Esc] Chuột"
			)
		elif is_dr:
			if w_drawn:
				_set_keystrip(
					"[WASD+Shift] Chạy · [Space+LMB] Air Drop-Shot · [Q] Tra Súng · [Alt] Dash · [C] Né · [Z] Khóa · [U/R/B/N] Gun-Fu · [G] Hô Danh #01 · [P] Lái · [F9] NV · [F4] Phím",
					""
				)
			else:
				_set_keystrip(
					"[WASD+Shift] Chạy · [Q] Rút Song Súng D-Magnum · [Alt] Dash · [C] Né · [Z] Khóa · [U/R/B/N] Gun-Fu · [G] Hô Danh #01 · [E] HQ · [P] Lái · [F9] NV · [F4] Phím",
					""
				)
		else:
			if w_drawn:
				_set_keystrip(
					"[WASD+Shift] Chạy · [Space+LMB] Bổ Không · [Q] Tra Kiếm · [Alt] Dash · [C] Né · [Z] Khóa · [U/R/B/N] Kiếm Kỹ · [G] Hô Danh #100 · [P] Lái · [F9] NV · [F4] Phím",
					""
				)
			else:
				_set_keystrip(
					"[WASD+Shift] Chạy · [Q] Rút D-Sword Vega · [Alt] Dash · [C] Né · [Z] Khóa · [U/R/B/N] Kiếm Kỹ · [G] Hô Danh #100 · [E] HQ · [P] Lái · [F9] NV · [F4] Phím",
					""
				)

		# Tier 1: 6 Interactive Framed Hero Skill Cards with Live Cooldown/Charge Bars!
		_panel_skills.visible = (not inside_hq) and (not in_live_bridge) and not fsk.is_empty()
		if _panel_skills.visible:
			var f_cd: float = float(fsk.get("f_cd", 0.0))
			var k_cd: float = float(fsk.get("k_cd", 0.0))
			var j_cd: float = float(fsk.get("j_cd", 0.0))
			var x_rdy: bool = bool(fsk.get("x_ready", false))
			var g_act: bool = bool(fsk.get("guard_active", false))
			var f_acc: Color = fsk.get("accent", hero_acc)
			var f_nm_s: String = str(fsk.get("f_name", "GUN-KATA 360°" if is_dr else "XOÁY 360°"))
			var x_nm_s: String = str(fsk.get("x_name", u_nm))
			var lmb_key := "LMB · U/R/B/N"
			var lmb_sub := ("3 PHÁT · GUN-FU" if is_dr else "4 CHUỖI · KIẾM KỸ") if w_drawn else ("3 ĐÒN · GUN-FU" if is_dr else "3 ĐÒN · KIẾM KỸ")
			var rmb_sub := "ĐANG CHẶN!" if g_act else (("GIỮ NGẮM" if is_dr else "GIỮ") if w_drawn else ("RÚT SÚNG" if is_dr else "THỦ 90°"))
			_set_skill_card(0, true, lmb_key, str(fsk.get("lmb", "COMBO")), lmb_sub, f_acc, true, 1.0, "skill_foot_lmb")
			_set_skill_card(1, true, "RMB", str(fsk.get("rmb", "PHẢN ĐẠN")), rmb_sub, Color(1.0, 0.86, 0.26) if g_act else f_acc.lightened(0.18), true, 1.0, "skill_foot_rmb")
			_set_skill_card(2, true, "F", f_nm_s, "SẴN SÀNG" if f_cd <= 0.05 else "%.1fs" % f_cd, f_acc, f_cd <= 0.05, 1.0 - clampf(f_cd / 4.2, 0.0, 1.0), "skill_foot_f")
			var k_st := "BẬT %.1fs" % sb_t if sb_t > 0.05 else ("SẴN SÀNG" if k_cd <= 0.05 else "%.1fs" % k_cd)
			var k_fill := (sb_t / 9.0) if sb_t > 0.05 else (1.0 - clampf(k_cd / 16.0, 0.0, 1.0))
			_set_skill_card(3, true, "K", "FACE ON! +22%", k_st, Color(0.32, 1.0, 0.64), sb_t > 0.05 or k_cd <= 0.05, k_fill, "skill_foot_k")
			_set_skill_card(4, true, "J", "JUDGEMENT", "SẴN SÀNG" if j_cd <= 0.05 else "%.1fs" % j_cd, Color(1.0, 0.84, 0.24), j_cd <= 0.05, 1.0 - clampf(j_cd / 6.0, 0.0, 1.0), "trigger_judgement")
			_set_skill_card(5, true, "X", x_nm_s, "KHAI HỎA!" if x_rdy else "%d%%" % int(vg), Color(1.0, 0.42, 0.30), x_rdy, vg / 100.0, "trigger_vega", true)
			_set_skill_card(6, false, "", "", "", Color.WHITE, false)

		_panel_alert.visible = (boss_warn != "")
		if boss_warn != "":
			_set_lbl(_lbl_alert, boss_warn)
		_overlay.mode_str = "FOOT_1P" if fp else "FOOT_3P"
		_overlay.hero_role = "dekared" if is_dr else "dekamaster"
		_overlay.weapon_drawn = w_drawn
		_overlay.lock_dist = lk_d
		_overlay.alert_lvl = 1.0 if boss_warn != "" else 0.0
		_radar.radar_range = 240.0 if in_live_bridge else (36.0 if inside_hq else 120.0)
	else:
		var fm: int = int(status["form"])
		var fm_acc := Color(0.24, 0.88, 1.0) if fm == 0 else (Color(0.22, 1.0, 0.56) if fm == 1 else (Color(1.0, 0.80, 0.24) if fm == 2 else (Color(0.26, 0.92, 1.0) if fm == 4 else Color(1.0, 0.34, 0.24))))
		var show_al := (boss_warn != "") or bool(status["alert_active"]) or bool(status["volcanic_firing"])
		var mbkey := "%d|%s" % [fm, str(show_al)]
		if mbkey != _badge_cache_key:
			_badge_cache_key = mbkey
			_badge_crest.badge_text = "HQ" if fm == 0 else ("CRW" if fm == 1 else ("88M" if fm == 2 else ("5XE" if fm == 4 else "45M")))
			_badge_crest.accent_col = fm_acc
			_badge_crest.bg_tint = Color(0.05, 0.16, 0.34, 0.96)
			_badge_crest.alert_on = show_al
			_badge_crest.queue_redraw()
			_lbl_title.add_theme_color_override("font_color", fm_acc.lightened(0.18))
		var want_m_bd := Color(1.0, 0.30, 0.22, 0.95) if show_al else fm_acc
		if _stat_style.border_color != want_m_bd:
			_stat_style.border_color = want_m_bd

		_set_lbl(_lbl_title, ("S.P.D.  ·  %s" % status["form_short"]) if (fm == 3 or fm == 4) else ("DEKABASE  ·  %s" % status["form_short"]))
		var c_txt := ("1P BUỒNG LÁI (%s)" % status["cockpit_cam"]) if fp else ("3P ĐỘI 5 XE BÁNH LĂN" if fm == 4 else ("3P DELTA SQUAD 45M" if fm == 3 else "3P ROBOT KHỔNG LỒ"))
		_set_lbl(_lbl_sub, "TỐC ĐỘ: %d km/h  |  %s" % [int(status["speed_kmh"]), c_txt])
		var m_hp: float = float(status["hp"])
		var m_max: float = maxf(1.0, float(status["max_hp"]))
		var m_hp_col := Color(1.0, 0.26, 0.20) if (m_hp / m_max) < 0.30 else Color(0.18, 0.88, 0.56)
		_gauge_hp.set_values(m_hp, m_max, m_hp_col, -1.0)
		_set_lbl(_lbl_hp, "%s: %d / %d" % ["GIÁP 5 DEKAMACHINE" if (fm == 3 or fm == 4) else "GIÁP ANUBICIUM", int(m_hp), int(m_max)])

		var vc: float = float(status["volcanic_charge"])
		_gauge_energy.set_values(vc, 100.0, Color(1.0, 0.34, 0.20) if vc >= 40.0 else Color(0.98, 0.72, 0.16), 0.40)
		var ult_lbl := "TỔNG ĐỘNG VIÊN [R]" if fm == 0 else ("EMERALD 16 NÒNG [R]" if fm == 1 else ("VOLCANIC BUSTER [R]" if fm == 2 else ("TOKUSOU GATTAI [C]" if fm == 4 else "JUSTICE FLASH [R]")))
		var vb_ready := "SẴN SÀNG!" if vc >= 40.0 else "ĐANG NẠP..."
		_set_lbl(_lbl_energy, "%s: %d%% · %s" % [ult_lbl, int(vc), vb_ready])

		var dist_str := "ĐẠI THẦN LONG 82M: %dm" % int(giant_dist) if giant_dist > 0.0 else "KHU VỰC AN TOÀN"
		_set_lbl(_lbl_mode_badge, "%s  |  %s" % [dist_str, _friendly_clip_label(str(status["pilot_clip"]))])

		var m_tags: Array[String] = []
		if fm == 4:
			m_tags.append("5 XE BÁNH LĂN XUẤT KÍCH · [C] HỢP THỂ 45M · [H/5] THU HỒI VỀ KHO 01–05")
		elif fm == 3:
			var sk_d: Dictionary = status.get("skills", {})
			if bool(sk_d.get("shift_active", false)):
				m_tags.append("CHẮN GIÁP PATMACHINES [RMB]")
			m_tags.append("5 PATMACHINES · 45.0M · [C] TÁCH 5 XE · [H] VỀ KHO 01–05")
		else:
			if bool(status.get("auto_turret", false)):
				m_tags.append("AI PHÁO TỰ ĐỘNG: BẬT")
			if bool(status.get("alert_active", false)):
				m_tags.append("BÁO ĐỘNG [B]")
			if fm == 2:
				m_tags.append("[J] JUDGEMENT 2× · [S+R] FULL BURST")
		_lbl_buff_line.visible = not m_tags.is_empty()
		if _lbl_buff_line.visible:
			_set_lbl(_lbl_buff_line, "  ·  ".join(m_tags))

		# Adaptive Color-Coded 2-Line Keystrip per Mecha Form
		if fm == 0:
			_set_keystrip(
				"DẠNG 1 HQ (68M): [1-3] Biến Hình · [4] Dekaranger 45m · [LMB] Pháo Phòng Thủ · [Q] Khiên Aegis · [R] Tổng Động Viên · [E/P] Rời Ghế",
				"[V] 1P/3P · [C/RMB] Đổi Mắt Lái/Ghế Ep.44 · [S+4] AI Đồng Minh 45m · [M] Bản Đồ · [L/Shift+N] Sáng 24H · [F4] Sổ Tay · [Esc] Chuột"
			)
		elif fm == 1:
			_set_keystrip(
				"DẠNG 2 CRAWLER (82M): [WASD] Lái · [Shift] Turbo Ram 165km/h · [LMB] Pháo 4×4 · [Q] 8 Tên Lửa · [R] 16 Nòng · [4] Dekaranger 45m · [E/P] Rời Ghế",
				"[1-3] Biến Hình · [S+4] AI Đồng Minh 45m · [V] 1P/3P · [C/RMB] Buồng Lái · [B] Còi · [M] Bản Đồ · [F4] Sổ Tay · [Esc] Chuột"
			)
		elif fm == 4:
			_set_keystrip(
				"ĐỘI 5 XE DEKAMACHINE: [WASD] Lái PatStriker #01 + 4 Xe Hộ Tống · [Shift] Turbo 148km/h · [Space] Phanh · [C] HỢP THỂ 45M (GATTAI!) · [H/5] Thu Hồi Về Kho 01–05",
				"[V] 1P Ca-pô / 3P · [B] Còi Cảnh Sát S.P.D. · [E/P] Xuống Xe · [1-3] Sang DekaBase · [M] Bản Đồ · [F4] Sổ Tay · [Esc] Chuột"
			)
		elif fm == 3:
			_set_keystrip(
				"DEKARANGER ROBO (45M): [WASD+Shift] Chạy 115km/h · [LMB] Kiếm 3 Đòn · [RMB] Chắn · [Q] Signal Cannon · [F] Đá Xoáy · [T] Flash · [R] JUSTICE FLASH!",
				"[C] TÁCH 5 XE · [H/5] THU HỒI VỀ KHO 01–05 · [G] Hô Danh · [V] 1P/3P · [B] Còi · [E/P] Rời Buồng Lái · [1-3] DekaBase · [F4] Sổ Tay · [Esc] Chuột"
			)
		else:
			_set_keystrip(
				"[WASD] Đi · [Alt+W] Xung Phong · [O] Đá Phá Giáp · [H] Song Quyền · [J] JUDGEMENT BOSS · [4] 45M · [E/P] Rời Ghế",
				"[S+R] Full Burst 80% · [S+Q] Dây Cáp · [S+F] Dậm · [S+G] Gầm · [S+H] Húc Giáp · [S+T] Húc Đầu · [S+U] Intro · [F5] Phim · [F4] Sổ Tay"
			)

		# Tier 1: Interactive Framed Mecha Skill Cards with Visual Cooldown / Charge Bars!
		var sk: Dictionary = status.get("skills", {})
		_panel_skills.visible = not sk.is_empty()
		if _panel_skills.visible:
			var acc: Color = sk.get("accent", fm_acc)
			var q_cd: float = float(sk.get("q_cd", 0.0))
			var q_act_t: float = float(sk.get("q_active_t", 0.0))
			var q_act: bool = bool(sk.get("q_active", false))
			var q_max := 14.0 if fm == 0 else (7.0 if fm == 1 else (8.0 if fm == 2 else 2.8))
			var q_fill := (q_act_t / 6.0) if q_act else (1.0 - clampf(q_cd / q_max, 0.0, 1.0))
			var q_st := ("%.1fs" % q_act_t if q_act_t > 0.05 else "ĐANG BẬT") if q_act else ("%.1fs" % q_cd if q_cd > 0.05 else "SẴN SÀNG")
			var sh_act: bool = bool(sk.get("shift_active", false))
			var sh_st := "ĐANG BẬT" if sh_act else "GIỮ"
			var r_rdy: bool = bool(sk.get("r_ready", false))
			var r_st := "KHAI HỎA!" if r_rdy else "%d%%" % int(vc)

			if fm == 4:
				_set_skill_card(0, true, "WASD", "LÁI 5 XE S.P.D.", "BÁNH LĂN", Color(0.28, 0.92, 1.0), true, 1.0, "")
				_set_skill_card(1, true, "Shift", "TURBO 148 KM/H", "TĂNG TỐC", Color(0.24, 1.0, 0.58), true, 1.0, "")
				_set_skill_card(2, true, "C", "TOKUSOU GATTAI!", "HỢP THỂ 45M", Color(1.0, 0.84, 0.22), true, 1.0, "toggle_gattai_split", true)
				_set_skill_card(3, true, "H / 5", "THU HỒI KHO 01–05", "ĐÓNG CỬA", Color(0.42, 0.82, 1.0), true, 1.0, "toggle_5bay_hangar")
				_set_skill_card(4, true, "B", "CÒI CẢNH SÁT", "BẬT" if bool(sk.get("alert_on", false)) else "TẮT", Color(1.0, 0.34, 0.24), true, 1.0, "toggle_alert_siren")
				_set_skill_card(5, true, "V", "GÓC NHÌN 1P/3P", "ĐỔI CAM", Color(0.76, 0.90, 1.0), true, 1.0, "toggle_cam")
				_set_skill_card(6, false, "", "", "", Color.WHITE, false)
			elif fm == 3:
				var f_cd3: float = float(sk.get("f_cd", 0.0))
				var t_cd3: float = float(sk.get("t_cd", 0.0))
				_set_skill_card(0, true, "LMB", "KIẾM PHÁN QUYẾT", "3 ĐÒN", Color(0.32, 0.94, 1.0), true, 1.0, "skill_dkr_lmb")
				_set_skill_card(1, true, "RMB", "CHẮN / PHẢN ĐÒN", sh_st, Color(1.0, 0.90, 0.28) if sh_act else Color(0.42, 0.88, 1.0), true, 1.0, "")
				_set_skill_card(2, true, "Q", "SIGNAL CANNON", q_st, Color(1.0, 0.36, 0.24), q_cd <= 0.05, q_fill, "skill_dkr_q")
				_set_skill_card(3, true, "F", "ĐÁ XOÁY 360°", "SẴN SÀNG" if f_cd3 <= 0.05 else "%.1fs" % f_cd3, Color(0.26, 1.0, 0.62), f_cd3 <= 0.05, 1.0 - clampf(f_cd3 / 3.6, 0.0, 1.0), "skill_dkr_f")
				_set_skill_card(4, true, "T", "PATARMOR FLASH", "SẴN SÀNG" if t_cd3 <= 0.05 else "%.1fs" % t_cd3, Color(0.92, 0.96, 1.0), t_cd3 <= 0.05, 1.0 - clampf(t_cd3 / 6.5, 0.0, 1.0), "skill_dkr_t")
				_set_skill_card(5, true, "G", "HÔ DANH 45M", "SẴN SÀNG", Color(1.0, 0.78, 0.24), true, 1.0, "skill_dkr_g")
				_set_skill_card(6, true, "R", "JUSTICE FLASH!", r_st, Color(1.0, 0.86, 0.22) if r_rdy else acc, r_rdy, vc / 100.0, "skill_dkr_r", true)
			elif fm == 2:
				var f_t: float = float(sk.get("f_cd", 0.0))
				var u_t: float = float(sk.get("u_cd", 0.0))
				var t_t: float = float(sk.get("t_cd", 0.0))
				var full_rdy: bool = bool(sk.get("full_ready", vc >= 80.0))
				var r_sub_2 := "FULL SẴN SÀNG!" if full_rdy else ("VOLCANIC!" if r_rdy else "%d%%" % int(vc))
				_set_skill_card(0, true, "LMB / S+LMB", "COMBO 5 / PHÁO TAY", "CẬN / XA", Color(0.32, 0.92, 1.0), true, 1.0, "skill_mecha_lmb")
				_set_skill_card(1, true, "Q / S+Q", "TÊN LỬA / DÂY CÁP", q_st, acc, q_cd <= 0.05, q_fill, "skill_mecha_q")
				_set_skill_card(2, true, "F / S+F", "LASER GỐI / DẬM", "%.1fs" % f_t if f_t > 0.05 else "SẴN SÀNG", Color(0.24, 1.0, 0.62), f_t <= 0.05, 1.0 - clampf(f_t / 4.5, 0.0, 1.0), "skill_mecha_f")
				_set_skill_card(3, true, "U / S+U", "PHÁO VAI / INTRO", "%.1fs" % u_t if u_t > 0.05 else "SẴN SÀNG", Color(1.0, 0.42, 0.28), u_t <= 0.05, 1.0 - clampf(u_t / 5.0, 0.0, 1.0), "skill_mecha_u")
				_set_skill_card(4, true, "T / S+T", "LASER MẮT / HÚC", "%.1fs" % t_t if t_t > 0.05 else "SẴN SÀNG", Color(1.0, 0.34, 0.34), t_t <= 0.05, 1.0 - clampf(t_t / 3.5, 0.0, 1.0), "skill_mecha_t")
				_set_skill_card(5, true, "Shift", "CHẮN GIÁP", sh_st, Color(1.0, 0.90, 0.28) if sh_act else Color(0.36, 0.88, 1.0), true, 1.0, "")
				_set_skill_card(6, true, "R / S+R", "VOLCANIC / FULL", r_sub_2, Color(1.0, 0.34, 0.22) if full_rdy else (Color(1.0, 0.78, 0.22) if r_rdy else acc), r_rdy, vc / 100.0, "skill_mecha_r", true)
			else:
				_set_skill_card(0, true, "LMB", str(sk.get("lmb", "")), "SẴN SÀNG", Color(0.94, 0.98, 1.0), true, 1.0, "skill_mecha_lmb")
				_set_skill_card(1, true, "Q", str(sk.get("q_name", "")), q_st, acc, q_cd <= 0.05 or q_act, q_fill, "skill_mecha_q")
				_set_skill_card(2, true, "Shift", str(sk.get("shift_name", "")), sh_st, Color(1.0, 0.90, 0.28) if sh_act else acc, true, 1.0, "")
				_set_skill_card(3, true, "R", str(sk.get("r_name", "")), r_st, Color(1.0, 0.84, 0.24), r_rdy, vc / 100.0, "skill_mecha_r", true)
				_set_skill_card(4, false, "", "", "", Color.WHITE, false)
				_set_skill_card(5, false, "", "", "", Color.WHITE, false)
				_set_skill_card(6, false, "", "", "", Color.WHITE, false)

		_panel_alert.visible = show_al
		if boss_warn != "":
			_set_lbl(_lbl_alert, boss_warn)
		elif bool(status.get("volcanic_firing", false)):
			_set_lbl(_lbl_alert, "BÁO ĐỘNG ĐỎ S.P.D. · %s ĐANG KHAI HỎA!" % ult_lbl)
		elif show_al:
			_set_lbl(_lbl_alert, "CẢNH BÁO TÁC CHIẾN S.P.D. · BÁO ĐỘNG KHẨN CẤP ĐANG BẬT!")
		var is_cmd_cam: bool = str(status.get("cockpit_cam", "")).find("EP44") >= 0
		var in_cutin: bool = bool(status.get("in_cutin", false))
		_overlay.mode_str = "NONE" if in_cutin else (("FOOT_3P" if is_cmd_cam else "MECHA_1P") if fp else "MECHA_3P")
		_overlay.mecha_form = fm
		_overlay.alert_lvl = 1.0 if show_al else 0.0
		_radar.radar_range = 340.0

	_set_lbl(_lbl_radar_hdr, "MEGALO RADAR [M] · %dm" % int(_radar.radar_range))

	# 5-Floor HQ Mini Tracker Card OR Live Bridge Walk Card
	_panel_hq_floors.visible = inside_hq and not in_live_bridge
	if _panel_hq_floors.visible:
		var p_fl: int = int(hq_info.get("floor_idx", 0))
		var e_fl: int = int(hq_info.get("elev_floor_idx", 0))
		var e_mov: bool = bool(hq_info.get("elev_moving", false))
		var e_tgt: int = int(hq_info.get("elev_target_idx", 0))
		var cab_i: int = int(roundf(float(hq_info.get("cabin_y", 0.0))))
		var hq_ck := "%d|%d|%d|%d|%d" % [p_fl, e_fl, 1 if e_mov else 0, e_tgt, cab_i if e_mov else -1]
		if hq_ck != _hq_floors_cache_key:
			_hq_floors_cache_key = hq_ck
			var short_fl := ["F1 Sảnh An Ninh", "F2 Kho Kỹ Thuật", "F3 DekaRoom", "F4 Sảnh Kính 40m", "F5 Buồng Lái 48m"]
			_lbl_hq_title.text = "THANG MÁY: %dm" % cab_i if e_mov else "NỘI THẤT HQ 5 TẦNG"
			for row_i in 5:
				var fi := 4 - row_i
				var mark_p := "> " if fi == p_fl else "  "
				var mark_e := " [TM]" if (fi == e_fl and not e_mov) else (" [DI CHUYỂN]" if (e_mov and fi == e_tgt) else "")
				_lbl_hq_rows[row_i].text = "%s%s%s" % [mark_p, short_fl[fi], mark_e]
				_lbl_hq_rows[row_i].add_theme_color_override("font_color", Color(1.0, 0.88, 0.28) if fi == p_fl else Color(0.76, 0.88, 0.98))

	_panel_bridge.visible = in_live_bridge
	if in_live_bridge:
		var fm_b: int = int(bridge_info.get("form", 1))
		var alt_b: float = float(bridge_info.get("alt_m", 39.5))
		var at_s := "BẬT" if bool(bridge_info.get("auto_turret", false)) else "TẮT"
		var ov_cd: float = float(bridge_info.get("cd_overdrive", 0.0))
		var rp_cd: float = float(bridge_info.get("cd_repair", 0.0))
		_set_lbl(_lbl_bridge_title, "CẦU CHỈ HUY %s" % ("CRAWLER" if fm_b == 1 else "ROBO 88.5M"))
		_set_lbl(_lbl_bridge_body, "Cao độ: %.1fm · Tự lái: ỔN ĐỊNH\nBệ #1 Nạp +40%%: %s\nBệ #2 AI Pháo: %s\nBệ #3 Sửa Giáp: %s\nCửa cuốn: [E] Đổ bộ mặt đất" % [
			alt_b,
			"Sẵn sàng" if ov_cd <= 0.05 else "%.0fs" % ov_cd,
			at_s,
			"Sẵn sàng" if rp_cd <= 0.05 else "%.0fs" % rp_cd,
		])

	_panel_prompt.visible = (prompt_txt != "")
	_set_lbl(_lbl_prompt, prompt_txt)

	var hdg_d := rad_to_deg(player_yaw)
	var dist_i := int(giant_dist)
	var lock_i := int(_overlay.lock_dist)
	var boss_vis_now := _panel_boss_bar != null and _panel_boss_bar.visible
	_overlay.boss_bar_visible = boss_vis_now
	_overlay.target_in_range = target_in_range
	_overlay.target_dist = giant_dist
	_overlay.heading_deg = hdg_d
	var ov_dirty := (_overlay.mode_str != _last_ov_mode) or (_overlay.hero_role != _last_ov_role) or (_overlay.weapon_drawn != _last_ov_wep) or (target_in_range != _last_ov_rng) or (absf(_overlay.alert_lvl - _last_ov_al) > 0.05) or (_overlay.mode_str == "FOOT_1P" and (absf(hdg_d - _last_ov_hdg) > 0.25 or boss_vis_now != _last_ov_boss_vis)) or (_overlay.mode_str.begins_with("MECHA_") and dist_i != _last_ov_dist) or (_overlay.mode_str == "FOOT_3P" and lock_i != _last_ov_lock_dist)
	if ov_dirty:
		_last_ov_mode = _overlay.mode_str
		_last_ov_role = _overlay.hero_role
		_last_ov_wep = _overlay.weapon_drawn
		_last_ov_hdg = hdg_d
		_last_ov_rng = target_in_range
		_last_ov_al = _overlay.alert_lvl
		_last_ov_dist = dist_i
		_last_ov_lock_dist = lock_i
		_last_ov_boss_vis = boss_vis_now
		_overlay.queue_redraw()

	_radar.player_pos = player_pos
	_radar.player_yaw = player_yaw
	_radar.blips = blips

	if _panel_qa.visible:
		_lbl_qa_info.text = "FPS: %d | MODE: %s | CAM: %s | POS: (%.1f, %.1f, %.1f) | CLIP: %s" % [
			Engine.get_frames_per_second(),
			"MECHA" if is_mecha else "ON_FOOT",
			"1P" if fp else "3P",
			player_pos.x, player_pos.y, player_pos.z,
			status.get("pilot_clip", status.get("clip_name", "-")),
		]


func _process(delta: float) -> void:
	_pulse_time += delta
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 5.2)
	if not is_tactical_map_open() and not is_controls_help_open() and not is_role_hub_open():
		if _gauge_hp != null:
			_gauge_hp.step_gauge(delta, 0.0)
		if _gauge_energy != null:
			_gauge_energy.step_gauge(delta, pulse)
		if _gauge_boss != null and _panel_boss_bar != null and _panel_boss_bar.visible:
			_gauge_boss.step_gauge(delta, 0.0)
		if _radar != null:
			_radar.sweep_t += delta
			_radar_redraw_accum += delta
			if _radar_redraw_accum >= 0.083:
				_radar_redraw_accum = 0.0
				_radar.queue_redraw()
		if _overlay != null:
			var ov_anim := false
			if _overlay.hitmarker_t > 0.0:
				_overlay.hitmarker_t = maxf(0.0, _overlay.hitmarker_t - delta)
				ov_anim = true
			if _overlay.vignette_alpha > 0.0:
				_overlay.vignette_alpha = maxf(0.0, _overlay.vignette_alpha - delta * 1.45)
				ov_anim = true
			if ov_anim:
				_overlay.queue_redraw()
	if _voice_timer > 0.0:
		_voice_timer -= delta
		if _voice_timer <= 0.0:
			_panel_voice.visible = false
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0
			_combo_dmg = 0.0
			_lbl_combo.text = ""
			_panel_combo.visible = false
