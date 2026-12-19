class_name SpdTacticalMap
extends Control
## Authentic Toei Tokusou Sentai Dekaranger Full-Screen S.P.D. Megalo City Tactical Map ([M] Key)
## Styled directly on Command Room monitors (references/hq/tv_frames/lfel/lfel_042.jpg & crwl_10s.jpg):
## - True 100% fullscreen modal at ANY aspect ratio (1920x1080 or 1080x1080) with clean outer margin
## - Live 1:1 vector rendering from MegaloCityLayout with ZERO overlapping labels (exact measured pills + leader lines!)
## - Authentic D.B.D.S. Hex Emblem, rotating wireframe Earth Globe, District Intel Card & 4-Color Hex Footer!

signal teleport_requested(district_id: String, world_pos: Vector3)
signal day_night_toggled()
signal city_map_toggled()
signal b1_vault_requested()
signal close_requested()

class StaticMapLayer extends Control:
	## Baked ONCE per resize into a GPU SubViewport texture -> turns 800+ static building/road 2D draw calls into 1 quad!
	var building_parcels: Array[Dictionary] = []
	var neo_city_mode := false

	func _map_rect() -> Rect2:
		return Rect2(28.0, 24.0, maxf(10.0, size.x - 42.0), maxf(10.0, size.y - 36.0))

	func world_to_px(wx: float, wz: float) -> Vector2:
		var r := _map_rect()
		var u := (wx - MegaloCityLayout.WORLD_MIN.x) / (MegaloCityLayout.WORLD_MAX.x - MegaloCityLayout.WORLD_MIN.x)
		var v := (wz - MegaloCityLayout.WORLD_MIN.y) / (MegaloCityLayout.WORLD_MAX.y - MegaloCityLayout.WORLD_MIN.y)
		return Vector2(r.position.x + u * r.size.x, r.position.y + v * r.size.y)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var mr := _map_rect()
		var f_bold := GlbLoaderUtil.get_font(true)
		var cyan := Color(0.18, 0.84, 1.0)

		# 1. Deep Navy S.P.D. Tactical Screen Background (or Cyberpunk Indigo-Magenta for Neo City 2099!)
		if neo_city_mode:
			draw_rect(rect, Color(0.024, 0.018, 0.068, 0.98))
			draw_rect(mr, Color(0.020, 0.014, 0.056, 1.0))
			# Neo City 2099 Sector Grid & 100m Neon Central Avenue + CyberCore Tower Blocks
			var cols_n := ["A", "B", "C", "D", "E", "F", "G", "H"]
			for ix in range(8):
				var gx := lerpf(MegaloCityLayout.WORLD_MIN.x, MegaloCityLayout.WORLD_MAX.x, float(ix) / 7.0)
				var p0 := world_to_px(gx, MegaloCityLayout.WORLD_MIN.y)
				var p1 := world_to_px(gx, MegaloCityLayout.WORLD_MAX.y)
				draw_line(p0, p1, Color(0.72, 0.22, 0.92, 0.24), 1.0)
				draw_string(f_bold, Vector2(p0.x - 4.0, 16.0), cols_n[ix], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.86, 0.56, 1.0, 0.96))
			for iz in range(6):
				var gz := lerpf(MegaloCityLayout.WORLD_MIN.y, MegaloCityLayout.WORLD_MAX.y, float(iz) / 5.0)
				var p0 := world_to_px(MegaloCityLayout.WORLD_MIN.x, gz)
				var p1 := world_to_px(MegaloCityLayout.WORLD_MAX.x, gz)
				draw_line(p0, p1, Color(0.16, 0.72, 0.94, 0.22), 1.0)
				draw_string(f_bold, Vector2(4.0, p0.y + 4.0), "0%d" % (iz + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.45, 0.88, 1.0, 0.96))
			# Grand 100m Neon Central Avenue (-56..+56m)
			var av_a := world_to_px(-56.0, -760.0); var av_b := world_to_px(56.0, 120.0)
			draw_rect(Rect2(av_a, av_b - av_a), Color(0.06, 0.14, 0.26, 0.88))
			draw_rect(Rect2(av_a, av_b - av_a), Color(0.18, 0.92, 1.0, 0.86), false, 2.0)
			# CyberCore Downtown Tower Districts flanking Neon Avenue
			for side_x in [-1.0, 1.0]:
				for row_z in [-620.0, -460.0, -300.0, -140.0]:
					var ba := world_to_px(side_x * 92.0 - 32.0, row_z - 55.0)
					var bb := world_to_px(side_x * 92.0 + 32.0, row_z + 55.0)
					var br := Rect2(ba, bb - ba)
					draw_rect(br, Color(0.16, 0.08, 0.30, 0.78))
					draw_rect(br, Color(0.95, 0.24, 0.72, 0.62), false, 1.3)
			# DekaBase HQ Compound Plinth in Neo City 2099
			var nc_a := world_to_px(-64.0, -37.0); var nc_b := world_to_px(64.0, 66.0)
			draw_rect(Rect2(nc_a, nc_b - nc_a), Color(0.08, 0.26, 0.48, 0.86))
			draw_rect(Rect2(nc_a, nc_b - nc_a), Color(0.24, 0.96, 1.0, 0.96), false, 2.2)
			return

		draw_rect(rect, Color(0.018, 0.050, 0.105, 0.98))
		draw_rect(mr, Color(0.015, 0.042, 0.090, 1.0))

		# 2. Megalo Bay Coastal Water Polygon + Far-Shore Odaiba Landmass
		var bay_pts := PackedVector2Array()
		for p: Vector2 in MegaloCityLayout.BAY_POLYGON:
			bay_pts.append(world_to_px(p.x, p.y))
		draw_colored_polygon(bay_pts, Color(0.028, 0.135, 0.260, 0.96))
		draw_polyline(bay_pts, Color(0.20, 0.76, 0.98, 0.82), 2.0, true)

		# 3. Clean Gutter-Aligned Sector Grid (A-H top gutter, 01-06 left gutter — >=8.4:1 contrast!)
		var cols := ["A", "B", "C", "D", "E", "F", "G", "H"]
		for ix in range(8):
			var gx := lerpf(MegaloCityLayout.WORLD_MIN.x, MegaloCityLayout.WORLD_MAX.x, float(ix) / 7.0)
			var p0 := world_to_px(gx, MegaloCityLayout.WORLD_MIN.y)
			var p1 := world_to_px(gx, MegaloCityLayout.WORLD_MAX.y)
			draw_line(p0, p1, Color(0.16, 0.42, 0.64, 0.22), 1.0)
			draw_string(f_bold, Vector2(p0.x - 4.0, 16.0), cols[ix], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.51, 0.80, 0.94, 0.96))
		for iz in range(6):
			var gz := lerpf(MegaloCityLayout.WORLD_MIN.y, MegaloCityLayout.WORLD_MAX.y, float(iz) / 5.0)
			var p0 := world_to_px(MegaloCityLayout.WORLD_MIN.x, gz)
			var p1 := world_to_px(MegaloCityLayout.WORLD_MAX.x, gz)
			draw_line(p0, p1, Color(0.16, 0.42, 0.64, 0.22), 1.0)
			draw_string(f_bold, Vector2(4.0, p0.y + 4.0), "0%d" % (iz + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.51, 0.80, 0.94, 0.96))

		# 4. S.P.D. Park Berms & Harbor Quay
		for pr: Rect2 in MegaloCityLayout.PARK_ZONES:
			var a := world_to_px(pr.position.x, pr.position.y)
			var b := world_to_px(pr.end.x, pr.end.y)
			var r_px := Rect2(a, b - a)
			draw_rect(r_px, Color(0.05, 0.26, 0.20, 0.78))
			draw_rect(r_px, Color(0.20, 0.82, 0.58, 0.65), false, 1.4)

		var hq_a := world_to_px(MegaloCityLayout.HARBOR_QUAY.position.x, MegaloCityLayout.HARBOR_QUAY.position.y)
		var hq_b := world_to_px(MegaloCityLayout.HARBOR_QUAY.end.x, MegaloCityLayout.HARBOR_QUAY.end.y)
		draw_rect(Rect2(hq_a, hq_b - hq_a), Color(0.11, 0.16, 0.25, 0.88))
		draw_rect(Rect2(hq_a, hq_b - hq_a), Color(0.50, 0.74, 0.94, 0.68), false, 1.5)

		# 5. Live 380+ Megalo City Building Footprints (rendered ONCE into SubViewport!)
		var scale_x := mr.size.x / (MegaloCityLayout.WORLD_MAX.x - MegaloCityLayout.WORLD_MIN.x)
		var scale_z := mr.size.y / (MegaloCityLayout.WORLD_MAX.y - MegaloCityLayout.WORLD_MIN.y)
		for p in building_parcels:
			var bp: Vector3 = p["pos"]
			var sc: Vector3 = p["scale"]
			var c := world_to_px(bp.x, bp.z)
			var bw := maxf(3.5, 22.0 * sc.x * scale_x)
			var bd := maxf(3.5, 18.0 * sc.z * scale_z)
			var br := Rect2(c - Vector2(bw, bd) * 0.5, Vector2(bw, bd))
			var bt: int = int(p["type"])
			var bcol := Color(0.16, 0.36, 0.58, 0.58) if (bt == 1 or bt == 5 or bt == 6) else Color(0.10, 0.23, 0.39, 0.54)
			draw_rect(br, bcol)
			draw_rect(br, Color(0.32, 0.72, 0.94, 0.36), false, 1.0)

		# 6. Complete Japanese Road Network (glowing cyan wireframe arteries like lfel_042.jpg!)
		for rd in MegaloCityLayout.ROADS:
			var a: Vector2 = rd["a"]; var b: Vector2 = rd["b"]
			var w: float = float(rd["w"])
			var pa := world_to_px(a.x, a.y); var pb := world_to_px(b.x, b.y)
			var lw := clampf(w * scale_x * 0.58, 2.2, 13.0)
			var is_main := w >= 24.0
			draw_line(pa, pb, Color(0.14, 0.74, 0.98, 0.88 if is_main else 0.52), lw, true)
			if is_main:
				draw_line(pa, pb, Color(0.80, 0.97, 1.0, 0.85), 1.3, true)

		# 7. Elevated Shuto-Megalo Expressway Viaduct (Gold!)
		var shuto_px := PackedVector2Array()
		for sp: Vector2 in MegaloCityLayout.SHUTO_VIADUCT:
			shuto_px.append(world_to_px(sp.x, sp.y))
		draw_polyline(shuto_px, Color(1.0, 0.76, 0.22, 0.94), 4.2, true)

		# 8. Megalo Bay Rainbow Suspension Bridge + Twin Pylons + Megalo Tower Icon (strictly clipped inside mr!)
		var br_a := world_to_px(MegaloCityLayout.BRIDGE_START.x, MegaloCityLayout.BRIDGE_START.y)
		var br_b := world_to_px(MegaloCityLayout.BRIDGE_END.x, MegaloCityLayout.BRIDGE_END.y)
		if br_b.x > mr.end.x - 1.0 and absf(br_b.x - br_a.x) > 0.01:
			var t_clip := (mr.end.x - 1.0 - br_a.x) / (br_b.x - br_a.x)
			br_b = br_a.lerp(br_b, clampf(t_clip, 0.0, 1.0))
		if br_b.y > mr.end.y - 1.0 and absf(br_b.y - br_a.y) > 0.01:
			var t_clip_y := (mr.end.y - 1.0 - br_a.y) / (br_b.y - br_a.y)
			br_b = br_a.lerp(br_b, clampf(t_clip_y, 0.0, 1.0))
		draw_line(br_a, br_b, Color(0.45, 0.92, 1.0, 0.95), 5.0, true)
		draw_line(br_a, br_b, Color.WHITE, 1.4, true)
		for tp: Vector2 in MegaloCityLayout.BRIDGE_TOWERS:
			var tpx := world_to_px(tp.x, tp.y)
			draw_rect(Rect2(tpx - Vector2(5, 5), Vector2(10, 10)), Color.WHITE)
			draw_rect(Rect2(tpx - Vector2(5, 5), Vector2(10, 10)), cyan, false, 1.5)
		var mt_px := world_to_px(0.0, -705.0)
		draw_arc(mt_px, 8.5, 0.0, TAU, 16, Color(1.0, 0.42, 0.32), 2.0)
		draw_circle(mt_px, 3.2, Color(1.0, 0.88, 0.34))

		# 9. DekaBase HQ Compound Plinth
		var c_a := world_to_px(-64.0, -37.0); var c_b := world_to_px(64.0, 66.0)
		draw_rect(Rect2(c_a, c_b - c_a), Color(0.08, 0.28, 0.52, 0.82))
		draw_rect(Rect2(c_a, c_b - c_a), Color(0.34, 0.94, 1.0, 0.95), false, 2.2)


class MapCanvas extends Control:
	var player_pos := Vector3.ZERO
	var player_yaw := 0.0
	var mecha_pos := Vector3(0.0, 0.0, 26.0)
	var mecha_form := 0
	var boss_pos := Vector3(0.0, 0.0, -295.0)
	var boss_alive := true
	var dkr_pos := Vector3.ZERO
	var dkr_active := false
	var squad_positions: Array[Vector3] = []
	var neo_city_mode := false
	var troopers: Array[Vector3] = []
	var building_parcels: Array[Dictionary] = []
	var waypoint := Vector3.ZERO
	var has_waypoint := false
	var hovered_district := -1
	var alert_active := false
	var is_night := false
	var hero_role := "dekamaster"
	var anim_t := 0.0

	var _static_vp: SubViewport
	var _static_layer: StaticMapLayer
	var _static_tex_rect: TextureRect
	var _baked_size := Vector2i.ZERO
	var _baked_parcel_count := -1
	var _baked_neo_city := false

	signal map_clicked(world_pos: Vector3, district_idx: int)
	signal district_hovered(district_idx: int)

	func _ready() -> void:
		_static_vp = SubViewport.new()
		_static_vp.disable_3d = true
		_static_vp.transparent_bg = false
		_static_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_static_vp)

		_static_layer = StaticMapLayer.new()
		_static_layer.clip_contents = true
		_static_vp.add_child(_static_layer)

		_static_tex_rect = TextureRect.new()
		_static_tex_rect.show_behind_parent = true
		_static_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_static_tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_static_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_static_tex_rect.texture = _static_vp.get_texture()
		add_child(_static_tex_rect)

	func ensure_static_baked() -> void:
		if not is_visible_in_tree() or _static_vp == null or size.x < 16.0 or size.y < 16.0:
			return
		var want_sz := Vector2i(int(round(size.x)), int(round(size.y)))
		if want_sz != _baked_size or building_parcels.size() != _baked_parcel_count or neo_city_mode != _baked_neo_city:
			_baked_size = want_sz
			_baked_parcel_count = building_parcels.size()
			_baked_neo_city = neo_city_mode
			_static_vp.size = want_sz
			_static_layer.size = Vector2(want_sz)
			_static_layer.building_parcels = building_parcels
			_static_layer.neo_city_mode = neo_city_mode
			_static_layer.queue_redraw()
			_static_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
			if is_visible_in_tree():
				ensure_static_baked()

	func _map_rect() -> Rect2:
		# Dedicated clean gutters for column labels (A..H top 22px) and row labels (01..06 left 26px)!
		return Rect2(28.0, 24.0, maxf(10.0, size.x - 42.0), maxf(10.0, size.y - 36.0))

	func world_to_px(wx: float, wz: float) -> Vector2:
		var r := _map_rect()
		var u := (wx - MegaloCityLayout.WORLD_MIN.x) / (MegaloCityLayout.WORLD_MAX.x - MegaloCityLayout.WORLD_MIN.x)
		var v := (wz - MegaloCityLayout.WORLD_MIN.y) / (MegaloCityLayout.WORLD_MAX.y - MegaloCityLayout.WORLD_MIN.y)
		return Vector2(r.position.x + u * r.size.x, r.position.y + v * r.size.y)

	func px_to_world(pt: Vector2) -> Vector3:
		var r := _map_rect()
		var u := clampf((pt.x - r.position.x) / r.size.x, 0.0, 1.0)
		var v := clampf((pt.y - r.position.y) / r.size.y, 0.0, 1.0)
		var wx := lerpf(MegaloCityLayout.WORLD_MIN.x, MegaloCityLayout.WORLD_MAX.x, u)
		var wz := lerpf(MegaloCityLayout.WORLD_MIN.y, MegaloCityLayout.WORLD_MAX.y, v)
		return Vector3(wx, 0.05, wz)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mp := (event as InputEventMouseMotion).position
			var prev := hovered_district
			hovered_district = -1
			for i in MegaloCityLayout.DISTRICTS.size():
				var dp: Vector3 = MegaloCityLayout.DISTRICTS[i]["pos"]
				if mp.distance_to(world_to_px(dp.x, dp.z)) < 54.0:
					hovered_district = i
					break
			if hovered_district != prev:
				district_hovered.emit(hovered_district)
				queue_redraw()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var wp := px_to_world(mb.position)
				waypoint = wp
				has_waypoint = true
				map_clicked.emit(wp, hovered_district)
				queue_redraw()

	func _draw() -> void:
		ensure_static_baked()
		var rect := Rect2(Vector2.ZERO, size)
		var mr := _map_rect()
		var f_bold := GlbLoaderUtil.get_font(true)
		var cyan := Color(0.18, 0.84, 1.0)
		var accent := Color(1.0, 0.30, 0.22) if alert_active else cyan

		# Live Animated Radar Sweep centered on HQ (clamped strictly inside map frame!)
		var hq_px := world_to_px(0.0, 26.0)
		var max_r := minf(minf(hq_px.x - mr.position.x, mr.end.x - hq_px.x), minf(hq_px.y - mr.position.y, mr.end.y - hq_px.y)) - 4.0
		max_r = maxf(24.0, max_r)
		for frac in [0.32, 0.65, 0.98]:
			draw_arc(hq_px, max_r * float(frac), 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.16), 1.2)
		var sw_ang := fmod(-anim_t * 1.15, TAU)
		draw_line(hq_px, hq_px + Vector2(cos(sw_ang), sin(sw_ang)) * (max_r * 0.98), Color(accent.r, accent.g, accent.b, 0.48), 2.0, true)

		# 10. ZERO-OVERLAP 8 Labeled S.P.D. Districts (Unified Sumi-Dark + Slate tags; Gold exclusively on hover!)
		var callout_defs := [
			["01 · DEKABASE HQ",         Vector2(-156.0,  52.0)], # S01: clean southwest offset — zero overlap with KHO 5 XE or player
			["02 · ĐẠI LỘ MEGALO",       Vector2(-128.0, -24.0)], # S02: clean west of central avenue
			["03 · TÀI CHÍNH TÂY",       Vector2( -36.0, -56.0)], # S03: West financial skyline
			["04 · CAO TỐC SHUTO",       Vector2( -88.0, -20.0)], # S04: NW viaduct bend
			["05 · CẢNG CONTAINER ĐÔNG", Vector2( 116.0, -28.0)], # S05: East harbor over open bay
			["06 · VỊNH & CẦU RAINBOW",  Vector2(   0.0,  54.0)], # S06: South of bridge span
			["07 · CÔNG VIÊN S.P.D.",    Vector2( 146.0,  42.0)], # S07: Clean southeast of HQ park — zero overlap with KHO 5 XE
			["08 · THÁP MEGALO (165M)",  Vector2( 120.0,  18.0)], # S08: North horizon right of tower
		]
		var neutral_line := Color(0.54, 0.68, 0.82, 0.72)
		var neutral_bd := Color(0.42, 0.54, 0.68, 0.88)
		var neutral_txt := Color(0.92, 0.95, 0.98, 1.0)
		var gold_acc := SpdHud.SPD_GOLD
		for i in MegaloCityLayout.DISTRICTS.size():
			var d: Dictionary = MegaloCityLayout.DISTRICTS[i]
			var dp: Vector3 = d["pos"]
			var pin := world_to_px(dp.x, dp.z)
			var off: Vector2 = callout_defs[i][1]
			var tag: String = callout_defs[i][0]
			var is_hov := (i == hovered_district)

			var tw := f_bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.0
			var th := 24.0
			var lp := pin + off
			lp.x = clampf(lp.x, mr.position.x + tw * 0.5 + 6.0, mr.end.x - tw * 0.5 - 6.0)
			lp.y = clampf(lp.y, mr.position.y + th * 0.5 + 6.0, mr.end.y - th * 0.5 - 6.0)
			var box := Rect2(lp.x - tw * 0.5, lp.y - th * 0.5, tw, th)

			# Crisp leader line + pin dot (monochrome slate; gold strictly on hover)
			draw_line(pin, lp, gold_acc if is_hov else neutral_line, 1.6 if is_hov else 1.2, true)
			draw_circle(pin, 3.8 if is_hov else 3.2, gold_acc if is_hov else Color(0.76, 0.86, 0.96, 0.96))
			draw_rect(box, Color(0.055, 0.068, 0.095, 0.95) if is_hov else Color(0.032, 0.044, 0.068, 0.90))
			draw_rect(box, gold_acc if is_hov else neutral_bd, false, 1.6 if is_hov else 1.0)
			draw_string(f_bold, Vector2(box.position.x + 8.0, box.position.y + 16.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, gold_acc if is_hov else neutral_txt)

		# 11. Live Entity Markers (Boss 82m strictly Crimson, Troopers, Mecha, Player, Waypoint)
		if boss_alive:
			var bp := world_to_px(boss_pos.x, boss_pos.z)
			var pulse := 1.0 + 0.24 * sin(anim_t * 5.2)
			draw_arc(bp, 16.0 * pulse, 0.0, TAU, 24, Color(0.92, 0.28, 0.30, 0.94), 2.2)
			draw_circle(bp, 4.8, SpdHud.SPD_CRIMSON)
			var btag := "BOSS RỒNG 82M"
			var btw := f_bold.get_string_size(btag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
			var bbox := Rect2(bp.x + 18.0, bp.y - 12.0, btw, 24.0)
			draw_rect(bbox, Color(0.18, 0.035, 0.045, 0.94))
			draw_rect(bbox, SpdHud.SPD_CRIMSON, false, 1.2)
			draw_string(f_bold, Vector2(bbox.position.x + 7.0, bbox.position.y + 16.0), btag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.72, 0.72))

		for tp in troopers:
			draw_circle(world_to_px(tp.x, tp.z), 3.4, Color(0.92, 0.36, 0.34, 0.90))

		# Subterranean B1 5-Vehicle Launch Vault directly beneath DekaBase HQ (0, 26) — crisp pill NE, zero overlap!
		var hp_pos := world_to_px(0.0, 26.0)
		var h_box := Rect2(hp_pos.x - 10.0, hp_pos.y - 5.0, 20.0, 10.0)
		draw_rect(h_box, Color(0.08, 0.20, 0.36, 0.85))
		draw_rect(h_box, gold_acc, false, 1.3)
		var h_lbl_pos := Vector2(h_box.end.x + 36.0, h_box.position.y - 22.0)
		draw_line(Vector2(h_box.end.x, h_box.position.y + 1.0), h_lbl_pos + Vector2(0.0, 10.0), Color(gold_acc.r, gold_acc.g, gold_acc.b, 0.78), 1.2, true)
		var h_tag := "HẦM B1 · 5 XE"
		var h_tw := f_bold.get_string_size(h_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
		var h_pill := Rect2(h_lbl_pos.x, h_lbl_pos.y, h_tw, 20.0)
		draw_rect(h_pill, Color(0.035, 0.045, 0.068, 0.92))
		draw_rect(h_pill, Color(gold_acc.r, gold_acc.g, gold_acc.b, 0.75), false, 1.0)
		draw_string(f_bold, Vector2(h_pill.position.x + 6.0, h_pill.position.y + 14.0), h_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, gold_acc)

		# Live 5 DekaMachine Vehicles (when deployed on street / solo #01!)
		var sq_cols := [Color(0.98, 0.28, 0.24), Color(0.24, 0.68, 1.0), Color(0.26, 0.90, 0.44), Color(0.98, 0.82, 0.22), Color(0.98, 0.46, 0.76)]
		for si in squad_positions.size():
			var spx := world_to_px(squad_positions[si].x, squad_positions[si].z)
			var scol: Color = sq_cols[si % sq_cols.size()]
			draw_rect(Rect2(spx - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), scol)
			draw_rect(Rect2(spx - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color.WHITE, false, 1.1)

		# Live Dekaranger Robo 45M Diamond Marker (crisp crimson-bordered obsidian pill matching Boss marker!)
		if dkr_active:
			var dp45 := world_to_px(dkr_pos.x, dkr_pos.z)
			var d_pts := PackedVector2Array([dp45 + Vector2(0, -9), dp45 + Vector2(8, 0), dp45 + Vector2(0, 9), dp45 + Vector2(-8, 0)])
			draw_colored_polygon(d_pts, Color(0.96, 0.30, 0.24, 0.95))
			draw_polyline(PackedVector2Array([d_pts[0], d_pts[1], d_pts[2], d_pts[3], d_pts[0]]), Color.WHITE, 1.3, true)
			var d_tag := "ROBO 45M"
			var d_tw := f_bold.get_string_size(d_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
			var d_pill := Rect2(dp45.x + 11.0, dp45.y - 10.0, d_tw, 20.0)
			draw_rect(d_pill, Color(0.08, 0.03, 0.04, 0.92))
			draw_rect(d_pill, Color(0.98, 0.34, 0.28, 0.85), false, 1.0)
			draw_string(f_bold, Vector2(d_pill.position.x + 6.0, d_pill.position.y + 14.0), d_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.72, 0.66))

		# Live DekaBase Mecha Chevron
		var mp := world_to_px(mecha_pos.x, mecha_pos.z)
		var m_tri := PackedVector2Array([mp + Vector2(0, -10), mp + Vector2(9, 7), mp + Vector2(-9, 7)])
		draw_colored_polygon(m_tri, Color(0.51, 0.80, 0.94))
		draw_polyline(PackedVector2Array([m_tri[0], m_tri[1], m_tri[2], m_tri[0]]), Color.WHITE, 1.4, true)
		if mecha_pos.distance_to(SpdHubWorld.MECHA_PARK_POS) > 15.0:
			var m_lbl := "CRAWLER" if mecha_form == 1 else "ROBO 88.5M"
			draw_string(f_bold, mp + Vector2(12.0, -4.0), m_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.94, 1.0))

		# Live Player Position + Heading Cone (Crimson for DekaRed #01, Gold for DekaMaster #100)
		var pp := world_to_px(player_pos.x, player_pos.z)
		var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
		var p_dot_col := SpdHud.SPD_CRIMSON if hero_role == "dekared" else gold_acc
		draw_colored_polygon(PackedVector2Array([pp, pp + fwd.rotated(-0.42) * 24.0, pp + fwd.rotated(0.42) * 24.0]), Color(p_dot_col.r, p_dot_col.g, p_dot_col.b, 0.30))
		draw_circle(pp, 5.2, p_dot_col)
		draw_arc(pp, 8.0, 0.0, TAU, 16, Color.WHITE, 1.4)

		if has_waypoint:
			var wp := world_to_px(waypoint.x, waypoint.z)
			var w_p := 1.0 + 0.22 * sin(anim_t * 5.0)
			draw_arc(wp, 12.0 * w_p, 0.0, TAU, 20, gold_acc, 2.0)
			draw_line(wp + Vector2(-8, 0), wp + Vector2(8, 0), gold_acc, 1.6)
			draw_line(wp + Vector2(0, -8), wp + Vector2(0, 8), gold_acc, 1.6)
			var dist_m := int(player_pos.distance_to(waypoint))
			var wtag := "ĐIỂM GHIM (%dm)" % dist_m
			var wtw := f_bold.get_string_size(wtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
			draw_rect(Rect2(wp.x + 12.0, wp.y - 10.0, wtw, 20.0), Color(0.04, 0.05, 0.07, 0.92))
			draw_rect(Rect2(wp.x + 12.0, wp.y - 10.0, wtw, 20.0), gold_acc, false, 1.0)
			draw_string(f_bold, wp + Vector2(18, 4), wtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, gold_acc)

		# Clean single 1px matte frame (no competing double neon bezels!)
		draw_rect(mr, Color(0.22, 0.34, 0.48, 0.72), false, 1.0)
		draw_rect(rect, SpdHud.INK_BD_SUB, false, 1.0)


class GlobeWidget extends Control:
	## Rotating Wireframe Earth Globe (lfel_042.jpg mid-left monitor tribute!)
	var anim_t := 0.0
	var alert_active := false

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(c.x, c.y) - 5.0
		var col := Color(1.0, 0.34, 0.24) if alert_active else Color(0.22, 0.84, 1.0)
		draw_circle(c, r, Color(0.03, 0.09, 0.18, 0.92))
		draw_arc(c, r, 0.0, TAU, 40, col, 2.0)
		for lat_v in [-0.62, -0.30, 0.0, 0.30, 0.62]:
			var lat: float = float(lat_v)
			var yy: float = c.y + lat * r
			var hw: float = sqrt(maxf(0.0, 1.0 - lat * lat)) * r
			draw_line(Vector2(c.x - hw, yy), Vector2(c.x + hw, yy), Color(col.r, col.g, col.b, 0.42), 1.1)
		for i in range(6):
			var ang := fmod(anim_t * 0.55 + float(i) * (PI / 6.0), PI)
			var rx := cos(ang) * r
			var pts := PackedVector2Array()
			for s in range(25):
				var th := -PI * 0.5 + (float(s) / 24.0) * PI
				pts.append(Vector2(c.x + rx * cos(th), c.y + r * sin(th)))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.42), 1.1, true)
		var mx := c.x + sin(anim_t * 0.55 + 0.8) * r * 0.55
		var my := c.y - r * 0.26
		draw_circle(Vector2(mx, my), 4.0, Color(1.0, 0.86, 0.24))


class DbdsFooterBar extends Control:
	## Minimalist Borderless S.P.D. D.B.D.S. Colophon (clean Taste-Skill typography, zero mystery color dots!)
	func _draw() -> void:
		var w := size.x; var h := size.y
		var f_bold := GlbLoaderUtil.get_font(true)
		var f_reg := GlbLoaderUtil.get_font(false)
		draw_line(Vector2(0.0, 1.0), Vector2(w, 1.0), SpdHud.INK_BD_SUB, 1.0)
		var cy := h * 0.5 + 5.0
		draw_string(f_bold, Vector2(0.0, cy), "D.B.D.S. MEGALO GRID", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, SpdHud.SPD_GOLD)
		var r_txt := "TOKYO BAY · 1:1800M"
		var r_w := f_reg.get_string_size(r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(f_reg, Vector2(w - r_w, cy), r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.68, 0.74, 0.82, 1.0))


var _frame: PanelContainer
var _canvas: MapCanvas
var _globe: GlobeWidget
var _lbl_coords: Label
var _lbl_status: Label
var _lbl_intel_title: Label
var _lbl_intel: Label
var _lbl_intel_coords: Label
var _lbl_legend_hero: Label
var _btn_city_toggle: Button
var _btn_daynight: Button
var _lbl_map_title: Label
var _btn_deploy_wp: Button
var _selected_wp := Vector3.ZERO
var _selected_did := "WAYPOINT"
var _hovered_idx := 0
var _last_player_pos := Vector3.ZERO
var _has_wp := false
var _ui_redraw_accum := 0.0


func _ready() -> void:
	visible = false
	_sync_fullscreen_size()
	_build_ui()
	visibility_changed.connect(_sync_fullscreen_size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_fullscreen_size()


func _sync_fullscreen_size() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _frame != null:
		var vr := get_viewport_rect().size
		if vr.x < 100.0 or vr.y < 100.0:
			vr = Vector2(1920.0, 1080.0)
		# Cap vertical aspect stretch on square/tall windows -> crisp 16:9 proportion & ZERO sidebar void chasm!
		var fw := clampf(vr.x - 48.0, 960.0, 1840.0)
		var fh := clampf(vr.y - 48.0, 620.0, 980.0)
		_frame.custom_minimum_size = Vector2(fw, fh)


func _mk_lbl(txt: String, sz: int, col: Color, bold: bool = false, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", GlbLoaderUtil.get_font(bold))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _style_spd_button(b: Button, is_row: bool = false, is_primary_gold: bool = false) -> void:
	## Taste-Skill 2.6 Disciplined Matte Sumi-Ink Button (WCAG >=7.2:1 disabled, zero heavy multi-border noise!)
	var sb_n := StyleBoxFlat.new()
	if is_primary_gold:
		sb_n.bg_color = SpdHud.SPD_GOLD
		sb_n.set_border_width_all(0)
	elif is_row:
		sb_n.bg_color = Color(0.068, 0.082, 0.112, 0.92)
		sb_n.border_color = Color(0.22, 0.26, 0.34, 0.85)
		sb_n.border_width_left = 2; sb_n.border_width_top = 0; sb_n.border_width_right = 0; sb_n.border_width_bottom = 0
	else:
		sb_n.bg_color = Color(0.075, 0.090, 0.120, 0.92)
		sb_n.border_color = SpdHud.INK_BD_SUB
		sb_n.set_border_width_all(1)
	sb_n.set_corner_radius_all(5)
	sb_n.content_margin_left = 12; sb_n.content_margin_right = 12; sb_n.content_margin_top = 8; sb_n.content_margin_bottom = 8
	var sb_h := sb_n.duplicate() as StyleBoxFlat
	if is_primary_gold:
		sb_h.bg_color = Color(1.0, 0.88, 0.40, 1.0)
	elif is_row:
		sb_h.bg_color = Color(0.115, 0.135, 0.180, 0.98)
		sb_h.border_color = SpdHud.SPD_GOLD
		sb_h.border_width_left = 3
	else:
		sb_h.bg_color = Color(0.13, 0.155, 0.20, 0.98)
		sb_h.border_color = SpdHud.SPD_GOLD
	var sb_d := StyleBoxFlat.new()
	sb_d.bg_color = Color(0.090, 0.110, 0.149, 0.96)
	sb_d.border_color = Color(0.18, 0.22, 0.28, 0.90)
	sb_d.set_border_width_all(1)
	sb_d.set_corner_radius_all(5)
	sb_d.content_margin_left = 12; sb_d.content_margin_right = 12; sb_d.content_margin_top = 8; sb_d.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", sb_n)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_h)
	b.add_theme_stylebox_override("disabled", sb_d)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if is_primary_gold:
		b.add_theme_color_override("font_color", Color(0.03, 0.035, 0.045, 1.0))
		b.add_theme_color_override("font_hover_color", Color(0.03, 0.035, 0.045, 1.0))
	else:
		b.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))
		b.add_theme_color_override("font_hover_color", SpdHud.SPD_GOLD)
	b.add_theme_color_override("font_disabled_color", Color(0.66, 0.71, 0.78, 1.0))


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.012, 0.015, 0.022, 0.88)
	add_child(bg)

	var center_host := CenterContainer.new()
	center_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center_host)

	var frame := PanelContainer.new()
	_frame = frame
	frame.custom_minimum_size = Vector2(1840, 980)
	var frame_st := StyleBoxFlat.new()
	frame_st.bg_color = Color(0.035, 0.043, 0.059, 0.97)
	frame_st.border_color = SpdHud.INK_BD_SUB
	frame_st.set_border_width_all(1)
	frame_st.set_corner_radius_all(8)
	frame_st.content_margin_left = 0; frame_st.content_margin_right = 0; frame_st.content_margin_top = 0; frame_st.content_margin_bottom = 0
	frame_st.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	frame_st.shadow_size = 14
	frame_st.shadow_offset = Vector2(0, 5)
	frame.add_theme_stylebox_override("panel", frame_st)
	center_host.add_child(frame)

	var frame_outer_vb := VBoxContainer.new()
	frame_outer_vb.add_theme_constant_override("separation", 0)
	frame.add_child(frame_outer_vb)

	# Sleek 2px Gold Top Signature Accent Line (replaces heavy 4-sided 5px gold frame!)
	var top_bar_acc := ColorRect.new()
	top_bar_acc.custom_minimum_size = Vector2(0, 2)
	top_bar_acc.color = SpdHud.SPD_GOLD
	frame_outer_vb.add_child(top_bar_acc)

	var inner_pad := MarginContainer.new()
	inner_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner_pad.add_theme_constant_override("margin_left", 20)
	inner_pad.add_theme_constant_override("margin_right", 20)
	inner_pad.add_theme_constant_override("margin_top", 14)
	inner_pad.add_theme_constant_override("margin_bottom", 14)
	frame_outer_vb.add_child(inner_pad)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	inner_pad.add_child(root_vb)

	# Clean Editorial Header (1 single S.P.D. Crest + Clear Title + 2 Ghost Utilities)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr)
	var ic_l := SpdHud.SentaiEmblemIcon.new()
	ic_l.icon_kind = "spd_shield"; ic_l.custom_minimum_size = Vector2(26, 26); ic_l.draw_frame = false
	hdr.add_child(ic_l)
	_lbl_map_title = _mk_lbl("BẢN ĐỒ TÁC CHIẾN MEGALO CITY", 19, SpdHud.INK_IVORY, true)
	_lbl_map_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_lbl_map_title)

	_btn_city_toggle = Button.new()
	_btn_city_toggle.text = "MEGALO CITY [F11]"
	_btn_city_toggle.custom_minimum_size = Vector2(0, 34)
	_btn_city_toggle.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	_btn_city_toggle.add_theme_font_size_override("font_size", 13)
	_style_spd_button(_btn_city_toggle)
	_btn_city_toggle.pressed.connect(func(): city_map_toggled.emit())
	hdr.add_child(_btn_city_toggle)

	_btn_daynight = Button.new()
	_btn_daynight.text = "NGÀY PHIM [L]"
	_btn_daynight.custom_minimum_size = Vector2(0, 34)
	_btn_daynight.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	_btn_daynight.add_theme_font_size_override("font_size", 13)
	_style_spd_button(_btn_daynight)
	_btn_daynight.pressed.connect(func(): day_night_toggled.emit())
	hdr.add_child(_btn_daynight)

	var btn_close := Button.new()
	btn_close.text = "ĐÓNG [M / ESC]"
	btn_close.custom_minimum_size = Vector2(0, 34)
	btn_close.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	btn_close.add_theme_font_size_override("font_size", 13)
	_style_spd_button(btn_close)
	btn_close.pressed.connect(func(): close_requested.emit())
	hdr.add_child(btn_close)

	var hdr_sep := ColorRect.new()
	hdr_sep.custom_minimum_size = Vector2(0, 1)
	hdr_sep.color = SpdHud.INK_BD_SUB
	root_vb.add_child(hdr_sep)

	# Main Split: Interactive Map Canvas (Left 66%) + 1px Vertical Divider + Borderless Command Sidebar (Right 34% — zero double borders!)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root_vb.add_child(body)

	_canvas = MapCanvas.new()
	_canvas.clip_contents = true
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_stretch_ratio = 2.05
	_canvas.map_clicked.connect(_on_map_clicked)
	_canvas.district_hovered.connect(_on_district_hovered)
	body.add_child(_canvas)

	var v_div := ColorRect.new()
	v_div.custom_minimum_size = Vector2(1, 0)
	v_div.color = SpdHud.INK_BD_SUB
	body.add_child(v_div)

	var svb := VBoxContainer.new()
	svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svb.size_flags_stretch_ratio = 1.0
	svb.add_theme_constant_override("separation", 10)
	body.add_child(svb)

	# 1. Compact Globe + Live Telemetry (all text >= 9:1 contrast!)
	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 12)
	svb.add_child(g_row)

	_globe = GlobeWidget.new()
	_globe.custom_minimum_size = Vector2(68, 68)
	g_row.add_child(_globe)

	var g_info := VBoxContainer.new()
	g_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_info.alignment = BoxContainer.ALIGNMENT_CENTER
	g_info.add_theme_constant_override("separation", 3)
	g_row.add_child(g_info)
	_lbl_status = _mk_lbl("TUẦN TRA S.P.D. · AN TOÀN", 14, SpdHud.INK_IVORY, true)
	g_info.add_child(_lbl_status)
	_lbl_coords = _mk_lbl("VỊ TRÍ: X=0m · Z=0m · Y=0m", 12, Color(0.76, 0.80, 0.86, 1.0), false)
	g_info.add_child(_lbl_coords)
	g_info.add_child(_mk_lbl("Chạm bản đồ ghim điểm · Chọn khu bên dưới đi nhanh", 12, Color(0.70, 0.75, 0.82, 1.0), false, true))

	# 2. Waypoint Teleport CTA + Instant Underground B1 5-Vehicle Vault Jump!
	var cta_row := HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 8)
	svb.add_child(cta_row)

	_btn_deploy_wp = Button.new()
	_btn_deploy_wp.text = "CHẠM BẢN ĐỒ GHIM ĐIỂM"
	_btn_deploy_wp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_deploy_wp.custom_minimum_size = Vector2(0, 40)
	_btn_deploy_wp.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	_btn_deploy_wp.add_theme_font_size_override("font_size", 13)
	_style_spd_button(_btn_deploy_wp, false, false)
	_btn_deploy_wp.disabled = true
	_btn_deploy_wp.pressed.connect(func():
		if _has_wp:
			teleport_requested.emit(_selected_did, _selected_wp)
	)
	cta_row.add_child(_btn_deploy_wp)

	var btn_b1 := Button.new()
	btn_b1.text = "HẦM B1 (5 XE)"
	btn_b1.custom_minimum_size = Vector2(114, 40)
	btn_b1.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	btn_b1.add_theme_font_size_override("font_size", 12)
	_style_spd_button(btn_b1, false, false)
	btn_b1.pressed.connect(func():
		b1_vault_requested.emit()
		close_requested.emit()
	)
	cta_row.add_child(btn_b1)

	var btn_boss_tp := Button.new()
	btn_boss_tp.text = "BOSS 82M"
	btn_boss_tp.custom_minimum_size = Vector2(92, 40)
	btn_boss_tp.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	btn_boss_tp.add_theme_font_size_override("font_size", 12)
	_style_spd_button(btn_boss_tp, false, false)
	btn_boss_tp.add_theme_color_override("font_color", Color(1.0, 0.60, 0.56))
	btn_boss_tp.pressed.connect(func():
		var bp_tp := _canvas.boss_pos + Vector3(0.0, 0.0, 115.0)
		teleport_requested.emit("BOSS_82M", bp_tp)
	)
	cta_row.add_child(btn_boss_tp)

	# 3. 8 Evenly Distributed Fast-Travel Rows (fills sidebar rhythm cleanly — 0% dead chasm!)
	svb.add_child(_mk_lbl("ĐIỀU ĐỘNG NHANH · 8 KHU VỰC", 11, SpdHud.SPD_GOLD, true))
	var dist_vb := VBoxContainer.new()
	dist_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dist_vb.add_theme_constant_override("separation", 6)
	svb.add_child(dist_vb)
	for i in MegaloCityLayout.DISTRICTS.size():
		var d: Dictionary = MegaloCityLayout.DISTRICTS[i]
		var btn := Button.new()
		btn.text = "%s · %s   →" % [d["code"], d["name"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 44)
		btn.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
		btn.add_theme_font_size_override("font_size", 13)
		_style_spd_button(btn, true, false)
		var did: String = d["id"]
		var dpos: Vector3 = d["tp_foot"]
		var idx_c := i
		btn.pressed.connect(func(): teleport_requested.emit(did, dpos))
		btn.mouse_entered.connect(func(): _on_district_hovered(idx_c))
		dist_vb.add_child(btn)

	# 4. Auto-Height Enriched Sector Intel Card (live distance + sector coordinates, 0% empty stretch!)
	var intel_p := PanelContainer.new()
	intel_p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var intel_st := StyleBoxFlat.new()
	intel_st.bg_color = Color(0.058, 0.070, 0.098, 0.94)
	intel_st.border_color = SpdHud.INK_BD_SUB
	intel_st.set_border_width_all(1)
	intel_st.set_corner_radius_all(6)
	intel_st.content_margin_left = 12; intel_st.content_margin_right = 12; intel_st.content_margin_top = 10; intel_st.content_margin_bottom = 10
	intel_p.add_theme_stylebox_override("panel", intel_st)
	svb.add_child(intel_p)
	var intel_vb := VBoxContainer.new()
	intel_vb.add_theme_constant_override("separation", 5)
	intel_p.add_child(intel_vb)
	_lbl_intel_title = _mk_lbl("KHU 01 · CĂN CỨ DEKABASE HQ", 13, SpdHud.SPD_GOLD, true)
	intel_vb.add_child(_lbl_intel_title)
	_lbl_intel = _mk_lbl("Trụ sở Trái Đất S.P.D. · Quảng trường 68m · Kết nối trực tiếp Đại lộ Chiến đấu Megalo 6 làn & Cảng Đông.", 13, SpdHud.INK_IVORY, false, true)
	intel_vb.add_child(_lbl_intel)
	_lbl_intel_coords = _mk_lbl("Tọa độ: X=0m · Z=26m  ·  Khoảng cách: 0m", 12, SpdHud.INK_SILVER, false)
	intel_vb.add_child(_lbl_intel_coords)

	# 5. Structured 2x3 Tactical Legend Grid (>=6.5:1 rendered contrast even on downscaled windows!)
	var leg_grid := GridContainer.new()
	leg_grid.columns = 2
	leg_grid.add_theme_constant_override("h_separation", 14)
	leg_grid.add_theme_constant_override("v_separation", 6)
	svb.add_child(leg_grid)
	leg_grid.add_child(_mk_lbl("▲  DekaBase HQ", 12, Color(0.56, 0.84, 0.98, 1.0), true))
	_lbl_legend_hero = _mk_lbl("●  DekaMaster #100", 12, SpdHud.SPD_GOLD, true)
	leg_grid.add_child(_lbl_legend_hero)
	leg_grid.add_child(_mk_lbl("◎  Boss Rồng 82M", 12, Color(0.98, 0.50, 0.50, 1.0), true))
	leg_grid.add_child(_mk_lbl("━  Cao Tốc Shuto", 12, SpdHud.SPD_GOLD, true))
	leg_grid.add_child(_mk_lbl("◆  Dekaranger 45M", 12, Color(1.0, 0.56, 0.48, 1.0), true))
	leg_grid.add_child(_mk_lbl("■  Đội 5 Xe S.P.D.", 12, Color(0.42, 0.84, 1.0, 1.0), true))

	# 6. Minimal Borderless D.B.D.S. Colophon
	var foot := DbdsFooterBar.new()
	foot.custom_minimum_size = Vector2(0, 28)
	svb.add_child(foot)
	_sync_fullscreen_size()


func _on_district_hovered(idx: int) -> void:
	if idx >= 0 and idx < MegaloCityLayout.DISTRICTS.size():
		_hovered_idx = idx
		var d: Dictionary = MegaloCityLayout.DISTRICTS[idx]
		var dp: Vector3 = d["pos"]
		var dist_m := int(_last_player_pos.distance_to(dp))
		if _lbl_intel_title != null:
			_lbl_intel_title.text = "%s · %s" % [d["code"], d["name"]]
		if _lbl_intel != null:
			_lbl_intel.text = str(d["sub"])
		if _lbl_intel_coords != null:
			_lbl_intel_coords.text = "Tọa độ: X=%dm · Z=%dm  ·  Cách vị trí: %dm" % [int(dp.x), int(dp.z), dist_m]


func _on_map_clicked(world_pos: Vector3, district_idx: int) -> void:
	if district_idx >= 0 and district_idx < MegaloCityLayout.DISTRICTS.size():
		var d: Dictionary = MegaloCityLayout.DISTRICTS[district_idx]
		_selected_did = str(d["id"])
		_selected_wp = d["tp_foot"]
		_btn_deploy_wp.text = "▶  ĐIỀU ĐỘNG TỚI: %s" % d["name"]
		_on_district_hovered(district_idx)
	else:
		_selected_did = "WAYPOINT"
		_selected_wp = world_pos
		_btn_deploy_wp.text = "▶  DỊCH CHUYỂN TỚI (X:%d, Z:%d)" % [int(world_pos.x), int(world_pos.z)]
	_has_wp = true
	_btn_deploy_wp.disabled = false
	_style_spd_button(_btn_deploy_wp, false, true)


func update_map_data(p_pos: Vector3, p_yaw: float, m_pos: Vector3, m_form: int, b_pos: Vector3, b_alive: bool, troopers: Array[Vector3], parcels: Array[Dictionary], alert_on: bool, night_on: bool, light_label: String = "", role_id: String = "dekamaster", neo_city_on: bool = false, dkr_pos: Vector3 = Vector3.ZERO, dkr_active: bool = false, squad_positions: Array[Vector3] = []) -> void:
	_last_player_pos = p_pos
	_canvas.player_pos = p_pos
	_canvas.player_yaw = p_yaw
	_canvas.mecha_pos = m_pos
	_canvas.mecha_form = m_form
	_canvas.boss_pos = b_pos
	_canvas.boss_alive = b_alive
	_canvas.dkr_pos = dkr_pos
	_canvas.dkr_active = dkr_active
	_canvas.squad_positions = squad_positions
	_canvas.neo_city_mode = neo_city_on
	_canvas.troopers = troopers
	_canvas.hero_role = role_id
	if _lbl_map_title != null:
		_lbl_map_title.text = "BẢN ĐỒ TÁC CHIẾN NEO CITY 2099" if neo_city_on else "BẢN ĐỒ TÁC CHIẾN MEGALO CITY"
	if _btn_city_toggle != null:
		_btn_city_toggle.text = "NEO CITY 2099 [F11]" if neo_city_on else "MEGALO CITY [F11]"
		_btn_city_toggle.add_theme_color_override("font_color", SpdHud.SPD_GOLD if neo_city_on else SpdHud.INK_IVORY)
	if _lbl_legend_hero != null:
		if role_id == "dekared":
			_lbl_legend_hero.text = "●  DekaRed #01"
			_lbl_legend_hero.add_theme_color_override("font_color", Color(0.98, 0.50, 0.50, 1.0))
		else:
			_lbl_legend_hero.text = "●  DekaMaster #100"
			_lbl_legend_hero.add_theme_color_override("font_color", SpdHud.SPD_GOLD)
	_on_district_hovered(_hovered_idx)
	if _canvas.building_parcels.size() != parcels.size() or _canvas._baked_neo_city != neo_city_on:
		_canvas.building_parcels = parcels
		_canvas.ensure_static_baked()
	_canvas.alert_active = alert_on
	_canvas.is_night = night_on
	_globe.alert_active = alert_on
	_lbl_status.text = "BÁO ĐỘNG ĐỎ · CODE RED" if alert_on else "TUẦN TRA S.P.D. · AN TOÀN"
	_lbl_status.add_theme_color_override("font_color", SpdHud.SPD_CRIMSON if alert_on else SpdHud.INK_IVORY)
	_lbl_coords.text = "VỊ TRÍ: X=%dm · Z=%dm · Y=%dm" % [int(p_pos.x), int(p_pos.z), int(p_pos.y)]
	var clean_l := light_label.replace(" [N]", "").replace("[N]", "").replace(" [L]", "").replace("[L]", "").strip_edges()
	_btn_daynight.text = ("%s [L]" % clean_l) if clean_l != "" else ("ĐÊM BÁO ĐỘNG [L]" if night_on else "NGÀY PHIM [L]")


func _process(delta: float) -> void:
	if not visible:
		return
	_canvas.anim_t += delta
	_globe.anim_t += delta
	_ui_redraw_accum += delta
	# Smooth 30 Hz animated radar sweep & globe redraw (static city map is already baked once in SubViewport!)
	if _ui_redraw_accum >= 0.033:
		_ui_redraw_accum = 0.0
		_canvas.queue_redraw()
		_globe.queue_redraw()
