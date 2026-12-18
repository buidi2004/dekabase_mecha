class_name SpdTacticalMap
extends Control
## Authentic Toei Tokusou Sentai Dekaranger Full-Screen S.P.D. Megalo City Tactical Map ([M] Key)
## Styled directly on Command Room monitors (references/hq/tv_frames/lfel/lfel_042.jpg & crwl_10s.jpg):
## - True 100% fullscreen modal at ANY aspect ratio (1920x1080 or 1080x1080) with clean outer margin
## - Live 1:1 vector rendering from MegaloCityLayout with ZERO overlapping labels (exact measured pills + leader lines!)
## - Authentic D.B.D.S. Hex Emblem, rotating wireframe Earth Globe, District Intel Card & 4-Color Hex Footer!

signal teleport_requested(district_id: String, world_pos: Vector3)
signal day_night_toggled()
signal close_requested()

class StaticMapLayer extends Control:
	## Baked ONCE per resize into a GPU SubViewport texture -> turns 800+ static building/road 2D draw calls into 1 quad!
	var building_parcels: Array[Dictionary] = []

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

		# 1. Deep Navy S.P.D. Tactical Screen Background (lfel_042.jpg!)
		draw_rect(rect, Color(0.018, 0.050, 0.105, 0.98))
		draw_rect(mr, Color(0.015, 0.042, 0.090, 1.0))

		# 2. Megalo Bay Coastal Water Polygon + Far-Shore Odaiba Landmass
		var bay_pts := PackedVector2Array()
		for p: Vector2 in MegaloCityLayout.BAY_POLYGON:
			bay_pts.append(world_to_px(p.x, p.y))
		draw_colored_polygon(bay_pts, Color(0.028, 0.135, 0.260, 0.96))
		draw_polyline(bay_pts, Color(0.20, 0.76, 0.98, 0.82), 2.0, true)

		# 3. Clean Gutter-Aligned Sector Grid (A-H top gutter, 01-06 left gutter -> ZERO overlap!)
		var cols := ["A", "B", "C", "D", "E", "F", "G", "H"]
		for ix in range(8):
			var gx := lerpf(MegaloCityLayout.WORLD_MIN.x, MegaloCityLayout.WORLD_MAX.x, float(ix) / 7.0)
			var p0 := world_to_px(gx, MegaloCityLayout.WORLD_MIN.y)
			var p1 := world_to_px(gx, MegaloCityLayout.WORLD_MAX.y)
			draw_line(p0, p1, Color(0.14, 0.56, 0.84, 0.20), 1.0)
			draw_string(f_bold, Vector2(p0.x - 4.0, 16.0), cols[ix], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 0.84, 1.0, 0.85))
		for iz in range(6):
			var gz := lerpf(MegaloCityLayout.WORLD_MIN.y, MegaloCityLayout.WORLD_MAX.y, float(iz) / 5.0)
			var p0 := world_to_px(MegaloCityLayout.WORLD_MIN.x, gz)
			var p1 := world_to_px(MegaloCityLayout.WORLD_MAX.x, gz)
			draw_line(p0, p1, Color(0.14, 0.56, 0.84, 0.20), 1.0)
			draw_string(f_bold, Vector2(5.0, p0.y + 4.0), "0%d" % (iz + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 0.84, 1.0, 0.85))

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
		if want_sz != _baked_size or building_parcels.size() != _baked_parcel_count:
			_baked_size = want_sz
			_baked_parcel_count = building_parcels.size()
			_static_vp.size = want_sz
			_static_layer.size = Vector2(want_sz)
			_static_layer.building_parcels = building_parcels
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

		# 10. ZERO-OVERLAP 8 Labeled S.P.D. Districts (dedicated callout offsets + cyan leader lines + font-measured pills!)
		var callout_defs := [
			["01 · DEKABASE HQ",         Vector2(-112.0,  58.0)], # S01: clean southwest offset below HQ!
			["02 · ĐẠI LỘ MEGALO",       Vector2(-120.0, -24.0)], # S02: clean west of central avenue!
			["03 · TÀI CHÍNH TÂY",       Vector2( -36.0, -56.0)], # S03: West financial skyline
			["04 · CAO TỐC SHUTO",       Vector2( -88.0, -18.0)], # S04: NW viaduct bend
			["05 · CẢNG CONTAINER ĐÔNG", Vector2( 116.0, -26.0)], # S05: East harbor over open bay!
			["06 · VỊNH & CẦU RAINBOW",  Vector2(   0.0,  54.0)], # S06: South of bridge span
			["07 · CÔNG VIÊN S.P.D.",    Vector2( 118.0,  22.0)], # S07: Clean east of HQ park!
			["08 · THÁP MEGALO (165M)",  Vector2( 118.0,  16.0)], # S08: North horizon right of tower!
		]
		for i in MegaloCityLayout.DISTRICTS.size():
			var d: Dictionary = MegaloCityLayout.DISTRICTS[i]
			var dp: Vector3 = d["pos"]
			var pin := world_to_px(dp.x, dp.z)
			var off: Vector2 = callout_defs[i][1]
			var tag: String = callout_defs[i][0]
			var is_hov := (i == hovered_district)
			var col: Color = d["color"]

			var tw := f_bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.0
			var th := 23.0
			var lp := pin + off
			lp.x = clampf(lp.x, mr.position.x + tw * 0.5 + 6.0, mr.end.x - tw * 0.5 - 6.0)
			lp.y = clampf(lp.y, mr.position.y + th * 0.5 + 6.0, mr.end.y - th * 0.5 - 6.0)
			var box := Rect2(lp.x - tw * 0.5, lp.y - th * 0.5, tw, th)

			# Crisp leader line + pin dot
			draw_line(pin, lp, Color(col.r, col.g, col.b, 0.72), 1.4, true)
			draw_circle(pin, 3.6, col)
			draw_rect(box, Color(0.018, 0.062, 0.135, 0.94 if is_hov else 0.86))
			draw_rect(box, Color(1.0, 0.88, 0.28) if is_hov else Color(col.r, col.g, col.b, 0.84), false, 2.0 if is_hov else 1.3)
			draw_string(f_bold, Vector2(box.position.x + 8.0, box.position.y + 16.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.95, 0.62) if is_hov else col)

		# 11. Live Entity Markers (Boss 75m, Troopers, Mecha, DekaMaster, Waypoint)
		if boss_alive:
			var bp := world_to_px(boss_pos.x, boss_pos.z)
			var pulse := 1.0 + 0.30 * sin(anim_t * 6.0)
			draw_arc(bp, 17.0 * pulse, 0.0, TAU, 24, Color(1.0, 0.22, 0.18, 0.94), 2.4)
			draw_circle(bp, 5.0, Color(1.0, 0.20, 0.16))
			var btag := "BOSS RỒNG 82M"
			var btw := f_bold.get_string_size(btag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
			var bbox := Rect2(bp.x + 18.0, bp.y - 11.0, btw, 22.0)
			draw_rect(bbox, Color(0.24, 0.03, 0.03, 0.90))
			draw_rect(bbox, Color(1.0, 0.28, 0.22), false, 1.4)
			draw_string(f_bold, Vector2(bbox.position.x + 6.0, bbox.position.y + 15.0), btag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.45, 0.36))

		for tp in troopers:
			draw_circle(world_to_px(tp.x, tp.z), 3.6, Color(1.0, 0.58, 0.18))

		# 5-Bay Armored DekaMachine Launch Hangar (East HQ Compound Wing at X=+56, Z=+26!)
		var hp_pos := world_to_px(56.0, 26.0)
		var h_box := Rect2(hp_pos.x - 10.0, hp_pos.y - 5.0, 20.0, 10.0)
		draw_rect(h_box, Color(0.08, 0.24, 0.44, 0.90))
		draw_rect(h_box, Color(1.0, 0.84, 0.22, 0.92), false, 1.5)
		draw_string(f_bold, Vector2(h_box.end.x + 5.0, h_box.position.y + 9.0), "KHO 5 XE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.88, 0.36))

		# Live DekaBase Mecha Chevron (only draw separate text tag if Mecha left HQ pad so zero overlap with 01!)
		var mp := world_to_px(mecha_pos.x, mecha_pos.z)
		var m_tri := PackedVector2Array([mp + Vector2(0, -10), mp + Vector2(9, 7), mp + Vector2(-9, 7)])
		draw_colored_polygon(m_tri, Color(0.20, 0.90, 1.0))
		draw_polyline(PackedVector2Array([m_tri[0], m_tri[1], m_tri[2], m_tri[0]]), Color.WHITE, 1.4, true)
		if mecha_pos.distance_to(SpdHubWorld.MECHA_PARK_POS) > 15.0:
			var m_lbl := "CRAWLER" if mecha_form == 1 else "ROBO 88.5M"
			draw_string(f_bold, mp + Vector2(12.0, -4.0), m_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.42, 0.96, 1.0))

		# Live Player Position + Heading Cone (Red for DekaRed #01, Gold for DekaMaster #100!)
		var pp := world_to_px(player_pos.x, player_pos.z)
		var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
		var p_dot_col := Color(1.0, 0.30, 0.24) if hero_role == "dekared" else Color(1.0, 0.92, 0.32)
		draw_colored_polygon(PackedVector2Array([pp, pp + fwd.rotated(-0.42) * 24.0, pp + fwd.rotated(0.42) * 24.0]), Color(p_dot_col.r, p_dot_col.g, p_dot_col.b, 0.32))
		draw_circle(pp, 5.2, p_dot_col)
		draw_arc(pp, 8.0, 0.0, TAU, 16, Color.WHITE, 1.5)

		if has_waypoint:
			var wp := world_to_px(waypoint.x, waypoint.z)
			var w_p := 1.0 + 0.25 * sin(anim_t * 5.0)
			draw_arc(wp, 12.0 * w_p, 0.0, TAU, 20, Color(0.24, 1.0, 0.68, 0.95), 2.0)
			draw_line(wp + Vector2(-8, 0), wp + Vector2(8, 0), Color(0.24, 1.0, 0.68), 1.6)
			draw_line(wp + Vector2(0, -8), wp + Vector2(0, 8), Color(0.24, 1.0, 0.68), 1.6)
			var dist_m := int(player_pos.distance_to(waypoint))
			draw_string(f_bold, wp + Vector2(14, 4), "ĐIỂM ĐẾN (%dm)" % dist_m, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.32, 1.0, 0.72))

		# Outer Tactical Bezel + Signature lfel_042.jpg Yellow Border Alert Triangles (tucked cleanly inside right bezel!)
		draw_rect(mr, Color(accent.r, accent.g, accent.b, 0.65), false, 1.8)
		draw_rect(rect, accent, false, 2.2)
		for ty_f in [0.38, 0.56]:
			var ty: float = size.y * float(ty_f)
			draw_colored_polygon(PackedVector2Array([
				Vector2(mr.end.x - 11.0, ty - 8.0), Vector2(mr.end.x - 2.0, ty), Vector2(mr.end.x - 11.0, ty + 8.0)
			]), Color(1.0, 0.84, 0.20, 0.94))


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
	## Iconic crwl_10s.jpg D.B.D.S. Hexagonal Emblem + 4-Color Hex Status Bar (White/Yellow/Blue/Red)!
	func _draw() -> void:
		var w := size.x; var h := size.y
		var f_bold := GlbLoaderUtil.get_font(true)
		draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.11, 0.21, 0.95))
		draw_rect(Rect2(0, 0, w, h), Color(0.22, 0.78, 1.0, 0.72), false, 1.5)
		# Left D.B.D.S. Hex Crest
		var cx := 34.0; var cy := h * 0.5; var hr := minf(22.0, h * 0.38)
		var hpts := PackedVector2Array()
		for k in range(6):
			var a := deg_to_rad(30.0 + float(k) * 60.0)
			hpts.append(Vector2(cx + cos(a) * hr, cy + sin(a) * hr))
		draw_colored_polygon(hpts, Color(0.08, 0.26, 0.48))
		hpts.append(hpts[0])
		draw_polyline(hpts, Color(0.32, 0.92, 1.0), 2.0, true)
		draw_string(f_bold, Vector2(cx - 16.0, cy + 5.0), "SPD", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.86, 0.24))
		draw_string(f_bold, Vector2(68.0, cy - 3.0), "D.B.D.S. MEGALO GRID", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.45, 0.94, 1.0))
		draw_string(f_bold, Vector2(68.0, cy + 14.0), "TOKYO BAY · 1:1800M", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.76, 0.88, 0.98))
		# Iconic 4-hex indicator cluster on right (White / Yellow / Blue / Red from crwl_10s.jpg!)
		var hcols := [Color(0.92, 0.95, 0.98), Color(1.0, 0.84, 0.18), Color(0.20, 0.68, 1.0), Color(0.98, 0.24, 0.20)]
		for i in range(4):
			var hx := w - 118.0 + float(i) * 28.0
			var hp := PackedVector2Array()
			for k in range(6):
				var a := deg_to_rad(30.0 + float(k) * 60.0)
				hp.append(Vector2(hx + cos(a) * 10.5, cy + sin(a) * 10.5))
			draw_colored_polygon(hp, hcols[i])


var _canvas: MapCanvas
var _globe: GlobeWidget
var _lbl_coords: Label
var _lbl_status: Label
var _lbl_intel: Label
var _lbl_legend: Label
var _btn_daynight: Button
var _btn_deploy_wp: Button
var _selected_wp := Vector3.ZERO
var _selected_did := "WAYPOINT"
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


func _mk_lbl(txt: String, sz: int, col: Color, bold: bool = false, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", GlbLoaderUtil.get_font(bold))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _style_spd_button(b: Button, accent: Color = Color(0.20, 0.82, 1.0)) -> void:
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.04, 0.11, 0.21, 0.94)
	sb_n.border_color = accent
	sb_n.border_width_left = 4; sb_n.border_width_top = 1; sb_n.border_width_right = 1; sb_n.border_width_bottom = 1
	sb_n.set_corner_radius_all(5)
	sb_n.content_margin_left = 10; sb_n.content_margin_right = 10; sb_n.content_margin_top = 6; sb_n.content_margin_bottom = 6
	var sb_h := sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.08, 0.24, 0.42, 0.98)
	sb_h.border_color = Color(1.0, 0.86, 0.26)
	var sb_d := sb_n.duplicate() as StyleBoxFlat
	sb_d.bg_color = Color(0.03, 0.06, 0.12, 0.72)
	sb_d.border_color = Color(0.24, 0.36, 0.48, 0.60)
	b.add_theme_stylebox_override("normal", sb_n)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_h)
	b.add_theme_stylebox_override("disabled", sb_d)
	b.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.56))


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.012, 0.030, 0.068, 0.90)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.022, 0.058, 0.120, 0.98), Color(0.22, 0.84, 1.0, 0.94), 10, 2, 14))
	margin.add_child(frame)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	frame.add_child(root_vb)

	# Top Command Header Bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr)
	var title := _mk_lbl("S.P.D. EARTH BRANCH  //  BẢN ĐỒ TÁC CHIẾN MEGALO CITY", 20, Color(0.36, 0.94, 1.0), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_btn_daynight = Button.new()
	_btn_daynight.text = "NGÀY PHIM [L / N]"
	_btn_daynight.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	_btn_daynight.add_theme_font_size_override("font_size", 13)
	_style_spd_button(_btn_daynight, Color(1.0, 0.82, 0.24))
	_btn_daynight.pressed.connect(func(): day_night_toggled.emit())
	hdr.add_child(_btn_daynight)

	var btn_close := Button.new()
	btn_close.text = "ĐÓNG [M / ESC]"
	btn_close.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	btn_close.add_theme_font_size_override("font_size", 13)
	_style_spd_button(btn_close, Color(1.0, 0.34, 0.26))
	btn_close.pressed.connect(func(): close_requested.emit())
	hdr.add_child(btn_close)

	# Main Split: Interactive Map Canvas (Left 68%) + D.B.D.S. Command Sidebar (Right 32%)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_vb.add_child(body)

	_canvas = MapCanvas.new()
	_canvas.clip_contents = true
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_stretch_ratio = 2.25
	_canvas.map_clicked.connect(_on_map_clicked)
	_canvas.district_hovered.connect(_on_district_hovered)
	body.add_child(_canvas)

	var side_p := PanelContainer.new()
	side_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_p.size_flags_stretch_ratio = 1.0
	side_p.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.028, 0.074, 0.148, 0.96), Color(0.18, 0.72, 0.96, 0.82), 8, 2, 12))
	body.add_child(side_p)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 7)
	side_p.add_child(svb)

	# Rotating Wireframe Earth Globe + Live Status Telemetry
	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 10)
	svb.add_child(g_row)

	_globe = GlobeWidget.new()
	_globe.custom_minimum_size = Vector2(86, 86)
	g_row.add_child(_globe)

	var g_info := VBoxContainer.new()
	g_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_info.add_theme_constant_override("separation", 3)
	g_row.add_child(g_info)
	g_info.add_child(_mk_lbl("S.P.D. COMMAND CENTER", 14, Color(1.0, 0.86, 0.26), true))
	_lbl_status = _mk_lbl("TRẠNG THÁI: TUẦN TRA S.P.D.", 12, Color(0.32, 0.96, 0.64), true)
	g_info.add_child(_lbl_status)
	_lbl_coords = _mk_lbl("TỌA ĐỘ: X=0m · Z=0m", 12, Color(0.84, 0.94, 1.0), false)
	g_info.add_child(_lbl_coords)
	g_info.add_child(_mk_lbl("Bấm bản đồ ghim điểm · Bấm 8 khu dưới đi nhanh", 10, Color(0.64, 0.86, 0.98), false))

	_btn_deploy_wp = Button.new()
	_btn_deploy_wp.text = "DỊCH CHUYỂN TỚI ĐIỂM ĐÃ GHIM"
	_btn_deploy_wp.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	_btn_deploy_wp.add_theme_font_size_override("font_size", 12)
	_style_spd_button(_btn_deploy_wp, Color(0.24, 0.96, 0.66))
	_btn_deploy_wp.disabled = true
	_btn_deploy_wp.pressed.connect(func():
		if _has_wp:
			teleport_requested.emit(_selected_did, _selected_wp)
	)
	svb.add_child(_btn_deploy_wp)

	svb.add_child(_mk_lbl("ĐIỀU ĐỘNG NHANH 8 KHU VỰC MEGALO CITY", 12, Color(1.0, 0.86, 0.28), true))
	for i in MegaloCityLayout.DISTRICTS.size():
		var d: Dictionary = MegaloCityLayout.DISTRICTS[i]
		var btn := Button.new()
		btn.text = "%s · %s" % [d["code"], d["name"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
		btn.add_theme_font_size_override("font_size", 12)
		_style_spd_button(btn, d["color"])
		var did: String = d["id"]
		var dpos: Vector3 = d["tp_foot"]
		var idx_c := i
		btn.pressed.connect(func(): teleport_requested.emit(did, dpos))
		btn.mouse_entered.connect(func(): _on_district_hovered(idx_c))
		svb.add_child(btn)

	# Selected District Intel Card (shows canonical d["sub"] details — eliminates empty sidebar void!)
	var intel_p := PanelContainer.new()
	intel_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	intel_p.add_theme_stylebox_override("panel", GlbLoaderUtil.make_panel_style(Color(0.02, 0.06, 0.12, 0.92), Color(0.18, 0.68, 0.92, 0.60), 6, 1, 8))
	svb.add_child(intel_p)
	var intel_vb := VBoxContainer.new()
	intel_vb.add_theme_constant_override("separation", 4)
	intel_p.add_child(intel_vb)
	intel_vb.add_child(_mk_lbl("THÔNG TIN TÌNH BÁO KHU VỰC", 11, Color(0.42, 0.90, 1.0), true))
	_lbl_intel = _mk_lbl("KHU 01 · CĂN CỨ DEKABASE HQ\nTrụ sở Trái Đất S.P.D. · Quảng trường 68m · Kết nối trực tiếp Đại lộ Chiến đấu Megalo 6 làn & Cảng Đông.", 12, Color(0.86, 0.94, 1.0), false, true)
	intel_vb.add_child(_lbl_intel)

	# Wrapped Legend (ZERO overflow, 100% bundled BeVietnamPro glyphs!)
	_lbl_legend = _mk_lbl("CHÚ GIẢI: Tam giác Xanh = DekaBase · Chấm Vàng = DekaMaster #100 · Vòng Đỏ = Boss Rồng 82m · Vàng = Cao tốc Shuto · Xanh = Vịnh & Cầu Rainbow", 11, Color(0.72, 0.88, 0.98), false, true)
	svb.add_child(_lbl_legend)

	# Iconic crwl_10s.jpg D.B.D.S. Hex Footer Bar!
	var foot := DbdsFooterBar.new()
	foot.custom_minimum_size = Vector2(0, 52)
	svb.add_child(foot)


func _on_district_hovered(idx: int) -> void:
	if idx >= 0 and idx < MegaloCityLayout.DISTRICTS.size():
		var d: Dictionary = MegaloCityLayout.DISTRICTS[idx]
		var dp: Vector3 = d["pos"]
		_lbl_intel.text = "%s · %s\n%s\nTọa độ chuẩn: X=%dm, Z=%dm" % [d["code"], d["name"], d["sub"], int(dp.x), int(dp.z)]


func _on_map_clicked(world_pos: Vector3, district_idx: int) -> void:
	if district_idx >= 0 and district_idx < MegaloCityLayout.DISTRICTS.size():
		var d: Dictionary = MegaloCityLayout.DISTRICTS[district_idx]
		_selected_did = str(d["id"])
		_selected_wp = d["tp_foot"]
		_btn_deploy_wp.text = "ĐIỀU ĐỘNG TỚI: %s" % d["name"]
		_on_district_hovered(district_idx)
	else:
		_selected_did = "WAYPOINT"
		_selected_wp = world_pos
		_btn_deploy_wp.text = "DỊCH CHUYỂN TỚI (X:%d, Z:%d)" % [int(world_pos.x), int(world_pos.z)]
	_has_wp = true
	_btn_deploy_wp.disabled = false


func update_map_data(p_pos: Vector3, p_yaw: float, m_pos: Vector3, m_form: int, b_pos: Vector3, b_alive: bool, troopers: Array[Vector3], parcels: Array[Dictionary], alert_on: bool, night_on: bool, light_label: String = "", role_id: String = "dekamaster") -> void:
	_canvas.player_pos = p_pos
	_canvas.player_yaw = p_yaw
	_canvas.mecha_pos = m_pos
	_canvas.mecha_form = m_form
	_canvas.boss_pos = b_pos
	_canvas.boss_alive = b_alive
	_canvas.troopers = troopers
	_canvas.hero_role = role_id
	if _lbl_legend != null:
		var hero_leg := "Chấm Đỏ = DekaRed #01" if role_id == "dekared" else "Chấm Vàng = DekaMaster #100"
		_lbl_legend.text = "CHÚ GIẢI: Tam giác Xanh = DekaBase · %s · Vòng Đỏ = Boss Rồng 82m · Vàng = Cao tốc Shuto · Xanh = Vịnh & Cầu Rainbow" % hero_leg
	if _canvas.building_parcels.is_empty() and not parcels.is_empty():
		_canvas.building_parcels = parcels
		_canvas.ensure_static_baked()
	_canvas.alert_active = alert_on
	_canvas.is_night = night_on
	_globe.alert_active = alert_on
	_lbl_status.text = "BÁO ĐỘNG ĐỎ: CODE RED!" if alert_on else "TRẠNG THÁI: TUẦN TRA S.P.D."
	_lbl_status.add_theme_color_override("font_color", Color(1.0, 0.34, 0.24) if alert_on else Color(0.32, 0.96, 0.64))
	_lbl_coords.text = "VỊ TRÍ: X=%dm · Z=%dm · Y=%dm" % [int(p_pos.x), int(p_pos.z), int(p_pos.y)]
	var clean_l := light_label.replace(" [N]", "").replace("[N]", "").replace(" [L]", "").replace("[L]", "").strip_edges()
	_btn_daynight.text = ("%s [L / N]" % clean_l) if clean_l != "" else ("ĐÊM BÁO ĐỘNG [L / N]" if night_on else "NGÀY PHIM [L / N]")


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
