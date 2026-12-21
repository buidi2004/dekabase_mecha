class_name SpdHud
extends CanvasLayer
## AAA Tokusou Sentai Dekaranger / S.P.D. Sumi-Ink (Mực Tàu) Tactical HUD:
## - Deep Matte Sumi-Ink Black Panels + Crisp Ivory/Titanium Framing + Disciplined Single-Accent Buttons (0 rainbow clutter!)
## - Multi-Emblem Vector Super Sentai Logo Suite (S.P.D. Shield, #100 DekaMaster, #01 DekaRed, SP License O/X, DekaBase, Pat-5 Star, Kaiju Hazard & 12 Skill Icons!)
## - Oversized High-Legibility Typography, Detailed Action Hints right on every Skill Card & 2-Line Keycap Guide
## - 2-Tier Centered Sumi-Ink Command Dock + Tabbed [F4] Complete Controls Encyclopedia + [F9] Multi-Logo Sentai Command Hub

signal qa_action_requested(action_id: String)
signal cinema_scrub_requested(ratio_01: float)
signal map_teleport_requested(district_id: String, world_pos: Vector3)
signal day_night_toggle_requested()
signal role_preview_selected(role_id: String)
signal role_deploy_confirmed(role_id: String)
signal role_hub_action_requested(action_id: String)
signal role_deploy_configured(role_id: String, spawn_preset: String, mode_preset: String)
signal setting_changed(key: String, value: Variant)
signal settings_preset_requested(preset_idx: int)
signal settings_reset_requested()
signal mobile_camera_dragged(relative: Vector2)
signal mobile_guard_changed(held: bool)
signal mobile_pinch_zoomed(delta: float)

# Unified Taste-Skill 2.6 Sumi-Ink Palette — matte obsidian, 1px slate hairlines, WCAG >=6.8:1 muted text, ONE primary accent (S.P.D. Gold) + semantic Crimson
const INK_BG        := Color(0.035, 0.043, 0.059, 0.92)
const INK_PANEL     := Color(0.055, 0.067, 0.090, 0.95)
const INK_BTN       := Color(0.082, 0.098, 0.130, 0.92)
const INK_BTN_ACT   := Color(0.145, 0.130, 0.070, 0.96)
const INK_BTN_HOV   := Color(0.135, 0.160, 0.210, 0.96)
const INK_KEYCAP    := Color(0.090, 0.110, 0.149, 0.98)
const INK_BD_SUB    := Color(0.157, 0.188, 0.239, 0.94)
const INK_BD_CRISP  := Color(0.280, 0.330, 0.420, 0.92)
const INK_IVORY     := Color(0.949, 0.961, 0.980, 1.0)
const INK_SILVER    := Color(0.722, 0.761, 0.824, 1.0)
const INK_MUTED     := Color(0.588, 0.635, 0.714, 1.0)
const SPD_GOLD      := Color(0.961, 0.788, 0.259, 1.0)
const SPD_CRIMSON   := Color(0.898, 0.282, 0.302, 1.0)
const SPD_HP_WHITE  := Color(0.902, 0.925, 0.961, 1.0)
const SPD_STEEL     := Color(0.36, 0.86, 0.96, 1.0)
const SPD_EMERALD   := Color(0.24, 0.86, 0.56, 1.0)


static func _make_star_poly(center: Vector2, r_out: float, r_in: float, pts: int = 5, start_deg: float = -90.0) -> PackedVector2Array:
	var arr := PackedVector2Array()
	var step := TAU / float(pts * 2)
	var a0 := deg_to_rad(start_deg)
	for i in range(pts * 2):
		var a := a0 + float(i) * step
		var rr := r_out if (i % 2 == 0) else r_in
		arr.append(Vector2(center.x + cos(a) * rr, center.y + sin(a) * rr))
	return arr


static func _make_ink_panel(bg: Color = INK_BG, border: Color = INK_BD_SUB, _left_accent: Color = INK_BD_SUB, pad_x: int = 12, pad_y: int = 9, _left_w: int = 1, radius: int = 6) -> StyleBoxFlat:
	## Taste-Skill 2.6 Two-Level Surface Ceiling: crisp 1px slate hairline + subtle dark contact shadow (never heavy 4-sided bright boxes!)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 3
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0, 2)
	return sb


class SentaiEmblemIcon extends Control:
	## Razor-Sharp Vector Super Sentai / S.P.D. Logo & Skill Icon Renderer (0 KB VRAM, anti-aliased!)
	## Logo kinds: "spd_shield", "helm_100", "helm_01", "sp_license", "dekabase_mecha", "pat5_star", "kaiju_wanted"
	## Skill kinds: "sword", "gun", "shield", "spin", "badge", "judge", "ultimate", "missile", "laser", "fist", "siren", "cam", "drive"
	var icon_kind := "spd_shield"
	var fg_color := Color(0.95, 0.96, 0.98)
	var accent_color := Color(0.96, 0.79, 0.26)
	var draw_frame := false

	func set_icon(kind: String, fg: Color = Color(0.95, 0.96, 0.98), acc: Color = Color(0.96, 0.79, 0.26)) -> void:
		if icon_kind == kind and fg_color == fg and accent_color == acc:
			return
		icon_kind = kind
		fg_color = fg
		accent_color = acc
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(c.x, c.y) - 1.5
		if r < 4.0:
			return
		var ink := Color(0.04, 0.045, 0.058, 0.96)
		var dim_fg := Color(fg_color.r, fg_color.g, fg_color.b, 0.42)
		if draw_frame:
			var f_poly := PackedVector2Array([
				Vector2(c.x - r, c.y - r * 0.72), Vector2(c.x - r * 0.72, c.y - r),
				Vector2(c.x + r * 0.72, c.y - r), Vector2(c.x + r, c.y - r * 0.72),
				Vector2(c.x + r, c.y + r * 0.72), Vector2(c.x + r * 0.72, c.y + r),
				Vector2(c.x - r * 0.72, c.y + r), Vector2(c.x - r, c.y + r * 0.72),
			])
			draw_colored_polygon(f_poly, ink)
			var f_ol := f_poly.duplicate(); f_ol.append(f_poly[0])
			draw_polyline(f_ol, Color(fg_color.r, fg_color.g, fg_color.b, 0.55), 1.3, true)
			r *= 0.80

		match icon_kind:
			"spd_shield":
				var sh := PackedVector2Array([
					Vector2(c.x - r * 0.84, c.y - r * 0.78),
					Vector2(c.x + r * 0.84, c.y - r * 0.78),
					Vector2(c.x + r * 0.92, c.y + r * 0.05),
					Vector2(c.x, c.y + r * 0.96),
					Vector2(c.x - r * 0.92, c.y + r * 0.05),
				])
				draw_colored_polygon(sh, ink)
				var sh_ol := sh.duplicate(); sh_ol.append(sh[0])
				draw_polyline(sh_ol, fg_color, 1.8, true)
				draw_colored_polygon(SpdHud._make_star_poly(c + Vector2(0, -r * 0.05), r * 0.48, r * 0.21, 5), accent_color)
			"helm_100":
				# DekaMaster #100 Anubian Ears + Curved Gold/Ivory Visor Crest
				var ear_l := PackedVector2Array([c + Vector2(-r * 0.65, -r * 0.10), c + Vector2(-r * 0.86, -r * 0.94), c + Vector2(-r * 0.18, -r * 0.45)])
				var ear_r := PackedVector2Array([c + Vector2( r * 0.65, -r * 0.10), c + Vector2( r * 0.86, -r * 0.94), c + Vector2( r * 0.18, -r * 0.45)])
				draw_colored_polygon(ear_l, fg_color)
				draw_colored_polygon(ear_r, fg_color)
				var helm := PackedVector2Array([
					c + Vector2(-r * 0.72, -r * 0.28), c + Vector2(0, -r * 0.58), c + Vector2(r * 0.72, -r * 0.28),
					c + Vector2(r * 0.62, r * 0.52), c + Vector2(0, r * 0.92), c + Vector2(-r * 0.62, r * 0.52),
				])
				draw_colored_polygon(helm, ink)
				var h_ol := helm.duplicate(); h_ol.append(helm[0])
				draw_polyline(h_ol, fg_color, 1.7, true)
				var visor := PackedVector2Array([c + Vector2(-r * 0.54, -r * 0.04), c + Vector2(0, -r * 0.22), c + Vector2(r * 0.54, -r * 0.04), c + Vector2(r * 0.36, r * 0.28), c + Vector2(0, r * 0.16), c + Vector2(-r * 0.36, r * 0.28)])
				draw_colored_polygon(visor, accent_color)
				draw_line(c + Vector2(0, -r * 0.52), c + Vector2(0, -r * 0.18), fg_color, 1.6, true)
			"helm_01":
				# DekaRed #01 Angled Ranger Helmet + Bold #1 Visor Crest + Top Siren Bar
				draw_rect(Rect2(c.x - r * 0.44, c.y - r * 0.95, r * 0.88, r * 0.24), accent_color)
				var h1 := PackedVector2Array([
					c + Vector2(-r * 0.66, -r * 0.64), c + Vector2(r * 0.66, -r * 0.64),
					c + Vector2(r * 0.80, r * 0.12), c + Vector2(r * 0.45, r * 0.86),
					c + Vector2(-r * 0.45, r * 0.86), c + Vector2(-r * 0.80, r * 0.12),
				])
				draw_colored_polygon(h1, ink)
				var h1_ol := h1.duplicate(); h1_ol.append(h1[0])
				draw_polyline(h1_ol, fg_color, 1.7, true)
				var vis1 := PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.22), c + Vector2(r * 0.62, -r * 0.22), c + Vector2(r * 0.42, r * 0.30), c + Vector2(-r * 0.42, r * 0.30)])
				draw_colored_polygon(vis1, fg_color)
				draw_line(c + Vector2(0, -r * 0.48), c + Vector2(0, r * 0.46), accent_color, 2.4, true)
			"sp_license":
				# Iconic SP License Galactic Court O / X Emblem
				var box := Rect2(c.x - r * 0.88, c.y - r * 0.68, r * 1.76, r * 1.36)
				draw_rect(box, ink)
				draw_rect(box, fg_color, false, 1.6)
				draw_line(Vector2(c.x, box.position.y + 2.0), Vector2(c.x, box.end.y - 2.0), dim_fg, 1.2)
				draw_arc(Vector2(c.x - r * 0.44, c.y), r * 0.28, 0.0, TAU, 16, fg_color, 1.9, true)
				var xc := Vector2(c.x + r * 0.44, c.y)
				var xr := r * 0.25
				draw_line(xc + Vector2(-xr, -xr), xc + Vector2(xr, xr), accent_color, 2.0, true)
				draw_line(xc + Vector2(xr, -xr), xc + Vector2(-xr, xr), accent_color, 2.0, true)
			"dekabase_mecha":
				# DekaBase Giant Mecha Chest Shield + Twin Shoulder Pylons
				var base_p := PackedVector2Array([
					c + Vector2(-r * 0.92, -r * 0.72), c + Vector2(-r * 0.42, -r * 0.72),
					c + Vector2(-r * 0.28, -r * 0.34), c + Vector2(r * 0.28, -r * 0.34),
					c + Vector2(r * 0.42, -r * 0.72), c + Vector2(r * 0.92, -r * 0.72),
					c + Vector2(r * 0.82, r * 0.34), c + Vector2(0, r * 0.94), c + Vector2(-r * 0.82, r * 0.34),
				])
				draw_colored_polygon(base_p, ink)
				var bp_ol := base_p.duplicate(); bp_ol.append(base_p[0])
				draw_polyline(bp_ol, fg_color, 1.7, true)
				draw_circle(c + Vector2(0, r * 0.14), r * 0.28, accent_color)
				draw_circle(c + Vector2(0, r * 0.14), r * 0.13, ink)
			"pat5_star":
				# 5-Star PatMachine Gattai Emblem (Dekaranger Robo 45M!)
				draw_arc(c, r * 0.88, 0.0, TAU, 24, dim_fg, 1.3, true)
				draw_colored_polygon(SpdHud._make_star_poly(c, r * 0.84, r * 0.36, 5), fg_color)
				draw_colored_polygon(SpdHud._make_star_poly(c, r * 0.42, r * 0.18, 5), accent_color)
			"patgyror_jet":
				# #02 Pat Gyror Twin-VTOL Gyro-Jet Silhouette Emblem (0 KB VRAM!)
				var nose := PackedVector2Array([
					c + Vector2(0, -r * 0.96), c + Vector2(r * 0.28, -r * 0.10),
					c + Vector2(r * 0.24, r * 0.84), c + Vector2(0, r * 0.66),
					c + Vector2(-r * 0.24, r * 0.84), c + Vector2(-r * 0.28, -r * 0.10),
				])
				draw_colored_polygon(nose, fg_color)
				draw_arc(c + Vector2(-r * 0.56, r * 0.14), r * 0.36, 0.0, TAU, 18, accent_color, 2.2, true)
				draw_arc(c + Vector2( r * 0.56, r * 0.14), r * 0.36, 0.0, TAU, 18, accent_color, 2.2, true)
				draw_circle(c + Vector2(-r * 0.56, r * 0.14), r * 0.12, fg_color)
				draw_circle(c + Vector2( r * 0.56, r * 0.14), r * 0.12, fg_color)
				draw_line(c + Vector2(-r * 0.22, r * 0.62), c + Vector2(-r * 0.66, r * 0.90), fg_color, 2.0, true)
				draw_line(c + Vector2( r * 0.22, r * 0.62), c + Vector2( r * 0.66, r * 0.90), fg_color, 2.0, true)
			"kaiju_wanted":
				# S-Class Alienizer / Daijinryuu Dragon Hazard Crest
				var dia := PackedVector2Array([c + Vector2(0, -r * 0.95), c + Vector2(r * 0.95, 0), c + Vector2(0, r * 0.95), c + Vector2(-r * 0.95, 0)])
				draw_colored_polygon(dia, Color(0.16, 0.025, 0.028, 0.96))
				var d_ol := dia.duplicate(); d_ol.append(dia[0])
				draw_polyline(d_ol, accent_color, 2.0, true)
				var horns := PackedVector2Array([
					c + Vector2(-r * 0.48, -r * 0.38), c + Vector2(-r * 0.20, -r * 0.05), c + Vector2(0, -r * 0.36),
					c + Vector2(r * 0.20, -r * 0.05), c + Vector2(r * 0.48, -r * 0.38),
					c + Vector2(r * 0.30, r * 0.34), c + Vector2(0, r * 0.56), c + Vector2(-r * 0.30, r * 0.34),
				])
				draw_colored_polygon(horns, fg_color)
				draw_circle(c + Vector2(-r * 0.15, r * 0.08), r * 0.09, accent_color)
				draw_circle(c + Vector2( r * 0.15, r * 0.08), r * 0.09, accent_color)
			"sword":
				draw_line(c + Vector2(-r * 0.72, r * 0.72), c + Vector2(r * 0.78, -r * 0.78), fg_color, 2.6, true)
				draw_line(c + Vector2(-r * 0.48, r * 0.06), c + Vector2(-r * 0.06, r * 0.48), accent_color, 2.4, true)
				draw_line(c + Vector2(-r * 0.82, r * 0.82), c + Vector2(-r * 0.44, r * 0.44), accent_color, 2.8, true)
			"gun":
				draw_line(c + Vector2(-r * 0.72, -r * 0.18), c + Vector2(r * 0.80, -r * 0.18), fg_color, 3.0, true)
				draw_line(c + Vector2(-r * 0.45, -r * 0.12), c + Vector2(-r * 0.65, r * 0.66), fg_color, 2.8, true)
				draw_line(c + Vector2(-r * 0.12, r * 0.16), c + Vector2(r * 0.58, r * 0.16), accent_color, 1.8, true)
				draw_circle(c + Vector2(r * 0.82, -r * 0.18), r * 0.14, accent_color)
			"shield":
				var sp := PackedVector2Array([c + Vector2(0, -r * 0.88), c + Vector2(r * 0.78, -r * 0.45), c + Vector2(r * 0.68, r * 0.36), c + Vector2(0, r * 0.90), c + Vector2(-r * 0.68, r * 0.36), c + Vector2(-r * 0.78, -r * 0.45)])
				var sp_ol := sp.duplicate(); sp_ol.append(sp[0])
				draw_polyline(sp_ol, fg_color, 2.0, true)
				draw_line(c + Vector2(0, -r * 0.56), c + Vector2(0, r * 0.58), accent_color, 1.8, true)
				draw_line(c + Vector2(-r * 0.44, -r * 0.06), c + Vector2(r * 0.44, -r * 0.06), accent_color, 1.8, true)
			"spin":
				draw_arc(c, r * 0.72, deg_to_rad(-160.0), deg_to_rad(135.0), 20, fg_color, 2.2, true)
				draw_arc(c, r * 0.38, deg_to_rad(20.0), deg_to_rad(310.0), 16, accent_color, 1.9, true)
				draw_circle(c, r * 0.14, fg_color)
			"badge":
				draw_colored_polygon(SpdHud._make_star_poly(c, r * 0.80, r * 0.36, 5), accent_color)
				draw_circle(c, r * 0.22, ink)
			"judge":
				draw_arc(c + Vector2(-r * 0.42, 0), r * 0.36, 0.0, TAU, 16, fg_color, 2.1, true)
				var jr := r * 0.32
				var jc := c + Vector2(r * 0.44, 0)
				draw_line(jc + Vector2(-jr, -jr), jc + Vector2(jr, jr), accent_color, 2.3, true)
				draw_line(jc + Vector2(jr, -jr), jc + Vector2(-jr, jr), accent_color, 2.3, true)
			"ultimate":
				draw_colored_polygon(SpdHud._make_star_poly(c, r * 0.90, r * 0.32, 8), accent_color)
				draw_circle(c, r * 0.24, fg_color)
			"missile":
				for off in [Vector2(-r * 0.28, -r * 0.18), Vector2(r * 0.22, r * 0.22)]:
					draw_line(c + off + Vector2(-r * 0.36, r * 0.36), c + off + Vector2(r * 0.36, -r * 0.36), fg_color, 2.6, true)
					draw_circle(c + off + Vector2(r * 0.38, -r * 0.38), r * 0.12, accent_color)
			"laser":
				draw_line(c + Vector2(-r * 0.82, -r * 0.30), c + Vector2(r * 0.82, -r * 0.30), fg_color, 2.2, true)
				draw_line(c + Vector2(-r * 0.82,  r * 0.30), c + Vector2(r * 0.82,  r * 0.30), fg_color, 2.2, true)
				draw_arc(c, r * 0.46, 0.0, TAU, 16, accent_color, 1.7, true)
			"fist":
				var fp := Rect2(c.x - r * 0.56, c.y - r * 0.46, r * 1.12, r * 0.86)
				draw_rect(fp, fg_color, false, 2.1)
				draw_line(c + Vector2(-r * 0.20, -r * 0.46), c + Vector2(-r * 0.20, 0.0), fg_color, 1.5)
				draw_line(c + Vector2( r * 0.20, -r * 0.46), c + Vector2( r * 0.20, 0.0), fg_color, 1.5)
				draw_arc(c, r * 0.84, deg_to_rad(-45.0), deg_to_rad(45.0), 8, accent_color, 1.8, true)
			"siren":
				draw_arc(c + Vector2(0, r * 0.18), r * 0.46, PI, TAU, 16, accent_color, 2.2, true)
				draw_line(c + Vector2(-r * 0.62, r * 0.32), c + Vector2(r * 0.62, r * 0.32), fg_color, 2.4, true)
				for a_d in [-135.0, -90.0, -45.0]:
					var dv := Vector2(cos(deg_to_rad(a_d)), sin(deg_to_rad(a_d)))
					draw_line(c + Vector2(0, r * 0.10) + dv * (r * 0.60), c + Vector2(0, r * 0.10) + dv * (r * 0.90), fg_color, 1.6, true)
			"drive":
				draw_arc(c, r * 0.72, 0.0, TAU, 18, fg_color, 2.0, true)
				draw_circle(c, r * 0.22, accent_color)
				draw_line(c + Vector2(-r * 0.66, 0), c + Vector2(r * 0.66, 0), fg_color, 1.8)
				draw_line(c, c + Vector2(0, r * 0.66), fg_color, 1.8)
			"cam":
				draw_rect(Rect2(c.x - r * 0.74, c.y - r * 0.54, r * 1.48, r * 1.08), fg_color, false, 1.8)
				draw_arc(c, r * 0.30, 0.0, TAU, 16, accent_color, 1.8, true)
			_:
				draw_colored_polygon(SpdHud._make_star_poly(c, r * 0.76, r * 0.34, 5), accent_color)


class SpdBadgeCrest extends Control:
	## Iconic Mực Tàu (Sumi-Ink) S.P.D. Police Shield Crest with Form-Specific Super Sentai Silhouette Crown!
	var badge_text := "100"
	var crest_kind := "dekamaster" # "dekamaster" | "dekared" | "dekabase" | "dekaranger" | "squad5"
	var accent_col := Color(0.96, 0.79, 0.26)
	var bg_tint := Color(0.04, 0.045, 0.058, 0.98)
	var alert_on := false

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(c.x, c.y) - 2.0
		if r < 10.0:
			return
		# Sumi-ink octagonal S.P.D. Police Badge shield (bolder, sharper, zero neon fuzz!)
		var sh := PackedVector2Array([
			Vector2(c.x - r * 0.76, c.y - r * 0.86),
			Vector2(c.x + r * 0.76, c.y - r * 0.86),
			Vector2(c.x + r * 0.96, c.y - r * 0.34),
			Vector2(c.x + r * 0.92, c.y + r * 0.36),
			Vector2(c.x, c.y + r * 0.98),
			Vector2(c.x - r * 0.92, c.y + r * 0.36),
			Vector2(c.x - r * 0.96, c.y - r * 0.34),
		])
		var bg_c := Color(0.24, 0.035, 0.04, 0.98) if alert_on else bg_tint
		var bd_c := Color(0.95, 0.26, 0.22) if alert_on else Color(0.96, 0.80, 0.28)
		draw_colored_polygon(sh, bg_c)
		# Crisp Sumi-Ink diagonal slash shadow band inside crest
		var slash := PackedVector2Array([
			Vector2(c.x - r * 0.84, c.y + r * 0.14),
			Vector2(c.x + r * 0.84, c.y - r * 0.42),
			Vector2(c.x + r * 0.86, c.y - r * 0.12),
			Vector2(c.x - r * 0.78, c.y + r * 0.42),
		])
		draw_colored_polygon(slash, Color(1.0, 1.0, 1.0, 0.055))
		# Subtle center 5-point Super Sentai Police Star watermark
		draw_colored_polygon(SpdHud._make_star_poly(c + Vector2(0, r * 0.06), r * 0.56, r * 0.24, 5), Color(accent_col.r, accent_col.g, accent_col.b, 0.18))
		var sh_ol := sh.duplicate(); sh_ol.append(sh[0])
		draw_polyline(sh_ol, bd_c, 2.4, true)
		# Inner metallic hairline border
		var inner := PackedVector2Array()
		for pt in sh:
			inner.append(c + (pt - c) * 0.84)
		inner.append(inner[0])
		draw_polyline(inner, Color(accent_col.r, accent_col.g, accent_col.b, 0.72), 1.2, true)

		# Form-Specific Super Sentai Silhouette Crown along top edge!
		var cy_top := c.y - r * 0.58
		if crest_kind == "dekamaster":
			# Anubian ears + sharp gold brow
			draw_colored_polygon(PackedVector2Array([Vector2(c.x - r * 0.46, cy_top + 4.0), Vector2(c.x - r * 0.62, cy_top - 7.0), Vector2(c.x - r * 0.18, cy_top + 1.0)]), Color(0.95, 0.97, 1.0))
			draw_colored_polygon(PackedVector2Array([Vector2(c.x + r * 0.46, cy_top + 4.0), Vector2(c.x + r * 0.62, cy_top - 7.0), Vector2(c.x + r * 0.18, cy_top + 1.0)]), Color(0.95, 0.97, 1.0))
			draw_line(Vector2(c.x - r * 0.36, cy_top + 2.0), Vector2(c.x + r * 0.36, cy_top + 2.0), accent_col, 2.0, true)
		elif crest_kind == "dekared":
			# Iconic crimson patrol siren bar + #1 crown
			draw_rect(Rect2(c.x - r * 0.42, cy_top - 4.0, r * 0.84, 5.0), Color(0.95, 0.24, 0.20))
			draw_rect(Rect2(c.x - r * 0.12, cy_top - 4.0, r * 0.24, 5.0), Color(0.98, 0.96, 0.88))
		elif crest_kind == "patgyror":
			# Twin circular VTOL rotor rings + sleek sapphire-silver nose chevron!
			draw_arc(Vector2(c.x - r * 0.34, cy_top), 4.6, 0.0, TAU, 16, bd_c, 1.8, true)
			draw_arc(Vector2(c.x + r * 0.34, cy_top), 4.6, 0.0, TAU, 16, bd_c, 1.8, true)
			draw_colored_polygon(PackedVector2Array([Vector2(c.x, cy_top - 6.0), Vector2(c.x + 5.0, cy_top + 3.0), Vector2(c.x - 5.0, cy_top + 3.0)]), Color(0.95, 0.97, 1.0))
		elif crest_kind == "dekaranger" or crest_kind == "squad5":
			# 5-Star PatMachine Gattai crown!
			for si in range(5):
				var sx := c.x + (float(si) - 2.0) * (r * 0.24)
				var sy := cy_top - (2.5 if si == 2 else 0.0)
				draw_colored_polygon(SpdHud._make_star_poly(Vector2(sx, sy), 3.6 if si == 2 else 2.6, 1.4, 5), bd_c)
		else:
			# DekaBase Giant Mecha Police Bar Crown
			draw_rect(Rect2(c.x - r * 0.48, cy_top - 3.0, r * 0.96, 4.5), bd_c)
			draw_circle(Vector2(c.x, cy_top - 1.0), 3.2, Color(0.96, 0.98, 1.0))

		var fnt := GlbLoaderUtil.get_font(true)
		var sz_top := fnt.get_string_size("S.P.D.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		draw_string(fnt, Vector2(c.x - sz_top.x * 0.5, c.y - 2.0), "S.P.D.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.95, 0.98))
		var num_sz := 16 if badge_text.length() <= 3 else 13
		var sz_num := fnt.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_sz)
		draw_string(fnt, Vector2(c.x - sz_num.x * 0.5, c.y + 15.0), badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_sz, bd_c)


class SpdSegmentedGauge extends Control:
	## High-Contrast Sumi-Ink Segmented Tactical Gauge with Delayed Damage Ghost Trail & Ready Threshold Pin!
	var value := 100.0
	var max_value := 100.0
	var ghost_value := 100.0
	var fill_color := Color(0.24, 0.86, 0.56)
	var ghost_color := Color(0.94, 0.28, 0.22, 0.88)
	var bg_color := Color(0.035, 0.040, 0.050, 0.96)
	var border_color := Color(0.36, 0.40, 0.48, 0.90)
	var segments := 10
	var threshold_ratio := -1.0 # e.g. 0.70 for Vega Impulse, 0.40 for Volcanic Buster
	var ready_pulse := 0.0
	var _initialized := false

	func set_values(val: float, max_v: float, col: Color, thresh: float = -1.0) -> bool:
		var mv := maxf(1.0, max_v)
		var v := clampf(val, 0.0, mv)
		if not _initialized:
			_initialized = true
			ghost_value = v
		var eps := maxf(0.45, mv / maxf(2.0, maxf(size.x, custom_minimum_size.x)))
		var changed := absf(v - value) >= eps or absf(mv - max_value) > 0.01 or col != fill_color or absf(thresh - threshold_ratio) > 0.005
		if v > ghost_value:
			ghost_value = v
		value = v
		max_value = mv
		fill_color = col
		threshold_ratio = thresh
		if changed:
			queue_redraw()
		return changed

	func step_gauge(delta: float, pulse_val: float = 0.0) -> bool:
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
		return dirty

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 4.0 or r.size.y < 3.0:
			return
		var ratio := clampf(value / maxf(1.0, max_value), 0.0, 1.0)
		var g_ratio := clampf(ghost_value / maxf(1.0, max_value), 0.0, 1.0)
		draw_rect(r, bg_color)

		# Delayed damage ghost trail
		if g_ratio > ratio + 0.003:
			draw_rect(Rect2(1.5, 1.5, maxf(0.0, (r.size.x - 3.0) * g_ratio), r.size.y - 3.0), ghost_color)

		# Crisp high-contrast fill + subtle top metallic sheen
		var fw := maxf(0.0, (r.size.x - 3.0) * ratio)
		if fw > 0.5:
			var fc := fill_color.lightened(ready_pulse * 0.18)
			draw_rect(Rect2(1.5, 1.5, fw, r.size.y - 3.0), fc)
			draw_rect(Rect2(1.5, 1.5, fw, maxf(2.0, (r.size.y - 3.0) * 0.30)), Color(1.0, 1.0, 1.0, 0.22 + ready_pulse * 0.10))

		# Bold Sumi-Ink segment dividers (single batched draw_multiline call!)
		if segments > 1:
			var seg_pts := PackedVector2Array()
			seg_pts.resize((segments - 1) * 2)
			for si in range(1, segments):
				var sx := r.size.x * (float(si) / float(segments))
				var oi := (si - 1) * 2
				seg_pts[oi] = Vector2(sx, 1.0)
				seg_pts[oi + 1] = Vector2(sx, r.size.y - 1.0)
			draw_multiline(seg_pts, Color(0.02, 0.024, 0.032, 0.85), 1.8)

		# Ultimate threshold marker pin (70% Vega / 40% Volcanic)
		if threshold_ratio > 0.0 and threshold_ratio < 1.0:
			var tx := r.size.x * threshold_ratio
			var t_met := ratio >= threshold_ratio
			var tc := Color(1.0, 0.96, 0.62, 0.98) if t_met else Color(0.96, 0.80, 0.28, 0.85)
			draw_line(Vector2(tx, 0.0), Vector2(tx, r.size.y), tc, 2.4)

		var bd := Color(0.96, 0.82, 0.28, 0.96) if (ready_pulse > 0.01) else border_color
		draw_rect(r, bd, false, 1.5)


class RadarWidget extends Control:
	var player_pos := Vector3.ZERO
	var player_yaw := 0.0
	var radar_range := 42.0
	var blips: Array[Dictionary] = []
	var sweep_t := 0.0
	var _main_pts := PackedVector2Array()
	var _minor_pts := PackedVector2Array()
	var _sh_pts := PackedVector2Array()
	var _br_pts := PackedVector2Array()
	var _cross_pts := PackedVector2Array()
	var _tri_pts := PackedVector2Array()
	var _star_pts := PackedVector2Array()
	var _star_cached_r := -1.0

	func _w2r(wx: float, wz: float, c: Vector2, r: float, cos_y: float, sin_y: float) -> Vector2:
		var dx := wx - player_pos.x
		var dz := wz - player_pos.z
		var rx := dx * cos_y - dz * sin_y
		var rz := dx * sin_y + dz * cos_y
		return c + (Vector2(rx, rz) / radar_range) * r

	func _append_clipped_line(out_pts: PackedVector2Array, p0: Vector2, p1: Vector2, c: Vector2, rad: float) -> void:
		# Zero-allocation circle-clipped segment batcher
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

		# Deep Sumi-Ink Black Radar Scope + Subtle S.P.D. Police Star Watermark
		draw_circle(c, r, Color(0.032, 0.036, 0.046, 0.96))
		if absf(r - _star_cached_r) > 0.5:
			_star_cached_r = r
			_star_pts = SpdHud._make_star_poly(c, r * 0.44, r * 0.19, 5)
			_cross_pts = PackedVector2Array([Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Vector2(c.x, c.y - r), Vector2(c.x, c.y + r)])
			_tri_pts = PackedVector2Array([c + Vector2(0, -9.5), c + Vector2(-6.5, 7), c + Vector2(6.5, 7)])
		draw_colored_polygon(_star_pts, Color(0.92, 0.94, 0.98, 0.045))

		var cull_r := radar_range + 40.0
		var cull_min_x := player_pos.x - cull_r
		var cull_max_x := player_pos.x + cull_r
		var cull_min_z := player_pos.z - cull_r
		var cull_max_z := player_pos.z + cull_r
		var clip_r := r - 3.0
		_main_pts.clear()
		_minor_pts.clear()
		for rd in MegaloCityLayout.ROADS:
			var a: Vector2 = rd["a"]; var b: Vector2 = rd["b"]
			if maxf(a.x, b.x) < cull_min_x or minf(a.x, b.x) > cull_max_x or maxf(a.y, b.y) < cull_min_z or minf(a.y, b.y) > cull_max_z:
				continue
			var pa := _w2r(a.x, a.y, c, r, cos_y, sin_y)
			var pb := _w2r(b.x, b.y, c, r, cos_y, sin_y)
			if float(rd["w"]) >= 24.0:
				_append_clipped_line(_main_pts, pa, pb, c, clip_r)
			else:
				_append_clipped_line(_minor_pts, pa, pb, c, clip_r)
		if not _minor_pts.is_empty():
			draw_multiline(_minor_pts, Color(0.66, 0.72, 0.80, 0.28), 1.5, true)
		if not _main_pts.is_empty():
			draw_multiline(_main_pts, Color(0.84, 0.88, 0.94, 0.54), 3.0, true)

		var sh := MegaloCityLayout.SHUTO_VIADUCT
		_sh_pts.clear()
		for i in range(sh.size() - 1):
			var sa: Vector2 = sh[i]
			var sb: Vector2 = sh[i + 1]
			if maxf(sa.x, sb.x) < cull_min_x or minf(sa.x, sb.x) > cull_max_x or maxf(sa.y, sb.y) < cull_min_z or minf(sa.y, sb.y) > cull_max_z:
				continue
			var p0 := _w2r(sa.x, sa.y, c, r, cos_y, sin_y)
			var p1 := _w2r(sb.x, sb.y, c, r, cos_y, sin_y)
			_append_clipped_line(_sh_pts, p0, p1, c, clip_r)
		if not _sh_pts.is_empty():
			draw_multiline(_sh_pts, Color(0.96, 0.80, 0.28, 0.62), 2.0, true)

		_br_pts.clear()
		var br_s := MegaloCityLayout.BRIDGE_START
		var br_e := MegaloCityLayout.BRIDGE_END
		if not (maxf(br_s.x, br_e.x) < cull_min_x or minf(br_s.x, br_e.x) > cull_max_x or maxf(br_s.y, br_e.y) < cull_min_z or minf(br_s.y, br_e.y) > cull_max_z):
			var ba := _w2r(br_s.x, br_s.y, c, r, cos_y, sin_y)
			var bb := _w2r(br_e.x, br_e.y, c, r, cos_y, sin_y)
			_append_clipped_line(_br_pts, ba, bb, c, clip_r)
		if not _br_pts.is_empty():
			draw_multiline(_br_pts, Color(0.92, 0.95, 0.99, 0.72), 2.4, true)

		var hq_p := _w2r(0.0, 26.0, c, r, cos_y, sin_y)
		if hq_p.distance_to(c) < r - 8.0:
			draw_rect(Rect2(hq_p - Vector2(8.0, 8.0), Vector2(16.0, 16.0)), Color(0.96, 0.80, 0.28, 0.22))
			draw_rect(Rect2(hq_p - Vector2(8.0, 8.0), Vector2(16.0, 16.0)), Color(0.96, 0.97, 0.99, 0.92), false, 1.8)

		draw_arc(c, r, 0.0, TAU, 48, Color(0.28, 0.34, 0.44, 0.90), 1.6)
		draw_arc(c, r * 0.62, 0.0, TAU, 36, Color(0.50, 0.56, 0.66, 0.22), 1.0)
		draw_arc(c, r * 0.30, 0.0, TAU, 24, Color(0.50, 0.56, 0.66, 0.16), 1.0)
		draw_multiline(_cross_pts, Color(0.50, 0.56, 0.66, 0.15), 1.0)
		var sw := fmod(-sweep_t * 2.2, TAU)
		draw_line(c, c + Vector2(cos(sw), sin(sw)) * (r - 2.0), Color(0.96, 0.79, 0.26, 0.36), 1.4)

		for b in blips:
			var wp: Vector3 = b["pos"]
			var d := wp - player_pos
			var rx := d.x * cos_y - d.z * sin_y
			var rz := d.x * sin_y + d.z * cos_y
			var v := Vector2(rx, rz) / radar_range
			if v.length() > 0.92:
				v = v.normalized() * 0.92
			var pt := c + v * r
			var raw_c: Color = b["color"]
			# Disciplined 2-tone semantic radar blips: Crimson for hostiles/Boss, Gold/Ivory for allies/pads (0 rainbow noise!)
			var is_hostile := (raw_c.r > 0.72 and raw_c.g < 0.65)
			var col := SpdHud.SPD_CRIMSON if is_hostile else (SpdHud.SPD_GOLD if (raw_c.r > 0.65 and raw_c.g > 0.55) else SpdHud.SPD_HP_WHITE)
			var rad: float = b.get("radius", 4.2)
			draw_circle(pt, rad + 1.1, Color(0.02, 0.02, 0.03, 0.85))
			draw_circle(pt, rad, col)

		draw_colored_polygon(_tri_pts, Color(0.98, 0.98, 1.0))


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
		var hero_base := Color(0.96, 0.79, 0.26, 0.88) if is_dr else Color(0.94, 0.96, 0.99, 0.84)
		var accent := Color(0.92, 0.28, 0.30, 0.90) if alert_lvl > 0.5 else (hero_base if mode_str.begins_with("FOOT_") else Color(0.94, 0.96, 0.99, 0.86))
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
				draw_line(Vector2(px, 268.0), Vector2(px + dx * 0.55, 268.0), accent, 2.5)
				draw_line(Vector2(px, 268.0), Vector2(px, 328.0), accent, 2.5)
				draw_line(Vector2(px, h - 134.0), Vector2(px + dx * 0.55, h - 134.0), accent, 2.5)
				draw_line(Vector2(px, h - 134.0), Vector2(px, h - 194.0), accent, 2.5)

			var comp_y := 116.0
			draw_rect(Rect2(c.x - 205.0, comp_y, 410.0, 34.0), Color(0.032, 0.036, 0.046, 0.94))
			draw_rect(Rect2(c.x - 205.0, comp_y, 410.0, 34.0), Color(0.84, 0.88, 0.94, 0.80), false, 1.6)
			var dirs := [["N", 0.0], ["NE", 45.0], ["E", 90.0], ["SE", 135.0], ["S", 180.0], ["SW", -135.0], ["W", -90.0], ["NW", -45.0]]
			for item in dirs:
				var diff := wrapf(float(item[1]) - heading_deg, -180.0, 180.0)
				if absf(diff) <= 68.0:
					var tx := c.x + (diff / 68.0) * 182.0
					var lbl_d := str(item[0])
					draw_line(Vector2(tx, comp_y + 2.0), Vector2(tx, comp_y + 9.0), Color(0.84, 0.88, 0.94, 0.82), 1.6)
					draw_string(fnt, Vector2(tx - (6.0 if lbl_d.length() == 1 else 11.0), comp_y + 27.0), lbl_d, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.96, 0.80, 0.28) if absf(diff) < 12.0 else Color(0.94, 0.96, 0.98))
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
					var by := aim_c.y - 10.0
					draw_rect(Rect2(bx - 6.0, by - 2.0, dsz.x + 14.0, 20.0), Color(0.035, 0.038, 0.048, 0.92))
					draw_rect(Rect2(bx - 6.0, by - 2.0, dsz.x + 14.0, 20.0), gcol, false, 1.3)
					draw_string(fnt, Vector2(bx, by + 13.0), dtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, gcol)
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
				if mecha_form == 2:
					# Authentic 2004 Toei Ep.16 (`ep16_1s.jpg`) DekaBase Robo Double Gold-Ivory Target Ring + Crimson Laser Hairlines!
					var hl_a := 0.56 if alert_lvl > 0.1 else 0.30
					var crim_hl := Color(1.0, 0.24, 0.12, hl_a)
					draw_line(Vector2(rc.x, rc.y - rr * 3.1), Vector2(rc.x, rc.y - rr * 1.12), crim_hl, 1.8)
					draw_line(Vector2(rc.x, rc.y + rr * 1.12), Vector2(rc.x, rc.y + rr * 3.1), crim_hl, 1.8)
					draw_line(Vector2(rc.x - rr * 3.6, rc.y), Vector2(rc.x - rr * 1.15, rc.y), crim_hl, 1.8)
					draw_line(Vector2(rc.x + rr * 1.15, rc.y), Vector2(rc.x + rr * 3.6, rc.y), crim_hl, 1.8)
					draw_arc(rc, rr * 0.78, 0.0, TAU, 36, Color(1.0, 0.96, 0.78, 0.88), 2.2)
				else:
					for sx in [-1.0, 1.0]:
						draw_line(rc + Vector2(sx * 90.0, 0.0), rc + Vector2(sx * 165.0, 0.0), Color(0.20, 0.82, 1.0, 0.55), 2.0)
						draw_line(rc + Vector2(sx * 105.0, -36.0), rc + Vector2(sx * 145.0, -36.0), Color(0.20, 0.82, 1.0, 0.36), 1.5)
						draw_line(rc + Vector2(sx * 105.0,  36.0), rc + Vector2(sx * 145.0,  36.0), Color(0.20, 0.82, 1.0, 0.36), 1.5)
			# Crisp tactical range tag with clean 14px clearance past outer reticle tick!
			if target_dist > 0.0 and target_dist < 420.0:
				var in_melee := (mecha_form == 2 and target_dist < 90.0)
				var r_tag := "%dm · %s" % [int(target_dist), "CẬN CHIẾN 5 ĐÒN" if in_melee else ("PHÁO LASER" if mecha_form == 2 else "KHÓA BẮN")]
				var r_tc := Color(0.98, 0.84, 0.30, 0.98) if in_melee else Color(0.94, 0.96, 0.99, 0.96)
				var r_bd := Color(0.96, 0.79, 0.26, 0.72) if in_melee else SpdHud.INK_BD_CRISP
				var t_sz := fnt.get_string_size(r_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
				var bx := rc.x + rr * 1.28 + 14.0
				var by := rc.y - 11.0
				draw_rect(Rect2(bx - 7.0, by - 2.0, t_sz.x + 14.0, 22.0), Color(0.035, 0.043, 0.059, 0.92))
				draw_rect(Rect2(bx - 7.0, by - 2.0, t_sz.x + 14.0, 22.0), r_bd, false, 1.0)
				draw_string(fnt, Vector2(bx, by + 14.0), r_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, r_tc)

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


class HudReadyPulseOverlay extends Control:
	## 1-Draw-Call 120Hz Smooth Golden Breathing Highlight for Ready Ultimate Card & Ready Energy Gauge (0 HUD SubViewport redraws!)
	var pulse_rects: Array[Rect2] = []
	var pulse_alpha := 0.0

	func _draw() -> void:
		if pulse_alpha <= 0.005 or pulse_rects.is_empty():
			return
		var fill_c := Color(1.0, 0.86, 0.32, pulse_alpha * 0.14)
		var edge_c := Color(1.0, 0.92, 0.54, pulse_alpha * 0.72)
		for r in pulse_rects:
			draw_rect(r, fill_c)
			draw_rect(r, edge_c, false, 1.8)


var _gameplay_hud_root: Control
var _hud_cache_vp: SubViewport
var _hud_cache_root: Control
var _hud_cache_rect: TextureRect
var _pulse_overlay: HudReadyPulseOverlay
var _hud_vp_dirty_frames := 2
var _hud_vp_telemetry_pending := false
var _hud_vp_telemetry_cd := 0.0
var _hud_vp_mouse_entered := false
var _hud_vp_last_hover: Control = null
var _qa_info_accum := 0.0
var _clip_label_cache: Dictionary = {}
var _overlay: VisorReticleOverlay
var _radar: RadarWidget
var _lbl_radar_hdr: Label
var _badge_crest: SpdBadgeCrest
var _badge_role_emblem: SentaiEmblemIcon
var _ctrl_left_emblem: SentaiEmblemIcon
var _stat_style: StyleBoxFlat
var _lbl_title: Label
var _lbl_sub: Label
var _gauge_hp: SpdSegmentedGauge
var _lbl_hp: Label
var _lbl_hp_val: Label
var _gauge_energy: SpdSegmentedGauge
var _lbl_energy: Label
var _lbl_energy_val: Label
var _lbl_mode_badge: Label
var _lbl_buff_line: Label
var _lbl_mouse_hint: Label
var _panel_combo: PanelContainer
var _lbl_combo: Label
var _panel_hq_floors: PanelContainer
var _lbl_hq_title: Label
var _btn_hq_rows: Array[Button] = []
var _panel_bridge: PanelContainer
var _lbl_bridge_title: Label
var _lbl_bridge_body: Label
var _panel_skills: HBoxContainer
var _skill_cards: Array[Dictionary] = []
var _lbl_prompt: Label
var _panel_prompt: PanelContainer
var _btn_prompt_action: Button
var _prompt_action_id := ""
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
var _qa_scrim: Control
var _panel_qa: PanelContainer
var _lbl_qa_info: Label
var _panel_help_modal: Control
var _fade_rect: ColorRect
var _ruby_flash_rect: ColorRect
var _panel_tf_bar: PanelContainer
var _lbl_tf_bar: Label
var _cinema_mode_active := false
var _action_bar_top: ColorRect
var _action_bar_bot: ColorRect
var _action_cinema_t := 0.0
var _action_cinema_blend := 0.0
var _action_cinema_bars_enabled := true
var _cinema_clean_film := false
var _cinema_is_hangar_mode := false
var _cinema_bar_blend := 0.0
var _cinema_bar_h := 88.0
var _cinema_top_bar: PanelContainer
var _cinema_bot_bar: PanelContainer
var _cinema_top_style: StyleBoxFlat
var _lbl_cinema_title: Label
var _lbl_cinema_sub: Label
var _lbl_cinema_slate: Label
var _cinema_prog_bar: ProgressBar
var _lbl_cinema_status: Label
var _lbl_cinema_orbit_hint: Label
var _cinema_tf_only_ctrls: Array[Control] = []
var _btn_tf_cam: Button
var _btn_tf_spd: Button
var _btn_tf_pause: Button
var _btn_tf_clean: Button
var _btn_tf_skip: Button
var tactical_map: SpdTacticalMap
var settings_modal: SpdSettingsModal
var _panel_fps_pill: PanelContainer
var _lbl_fps_pill: Label
var _fps_pill_enabled := false
var _fps_pill_accum := 0.0

# Context-Aware 2-Row Always-Visible S.P.D. Command Dock + Collapsible [OPS] Drawer
var _panel_form_dock: PanelContainer
var _panel_context_dock: PanelContainer
var _ctx_cockpit_row: HBoxContainer
var _ctx_foot_row: HBoxContainer
var _panel_ops_drawer: PanelContainer
var _dock_btn_ops: Button
var _ops_drawer_open := false
var _panel_fleet_bar: PanelContainer
var _dock_btn_fleet: Button
var _fleet_bar_pinned := false
var _fleet_veh_btns: Array[Button] = []
var _fleet_btn_gattai: Button
var _fleet_btn_detach: Button
var _fleet_btn_ai5x: Button
var _fleet_btn_ai45m: Button
var _fleet_btn_unmanned_ai: Button
var _fleet_btn_shutdown: Button
var _dock_btn_movepad: Button
var _panel_move_pad: PanelContainer
var _move_pad_visible := false
var _move_pad_btns: Dictionary = {}
var _move_pad_mask: int = -1
var _move_pad_mode_key := ""
var mobile_controls: SpdMobileControls
var _mobile_ui_active := false
static var _virtual_held: Dictionary = {}


static func set_vkey_held(keycode: int, down: bool) -> void:
	if down:
		_virtual_held[keycode] = true
	else:
		_virtual_held.erase(keycode)


static func clear_virtual_keys() -> void:
	_virtual_held.clear()


static func is_key_down(keycode: int) -> bool:
	return Input.is_key_pressed(keycode) or bool(_virtual_held.get(keycode, false))
var _dock_form_btns: Array[Button] = []
var _dock_foot_group: HBoxContainer
var _dock_foot_btns: Array[Button] = []
var _dock_mecha_group: HBoxContainer
var _dock_mecha_btns: Array[Button] = []
var _dock_btn_light: Button
var _dock_btn_city: Button
var _dock_btn_ost: Button
var _dock_btn_monsters: Button
var _dock_btn_boss: Button
var _dock_btn_help: Button
var _dock_btn_settings: Button
var _dock_btn_role: Button
var _dock_btn_db_ai: Button
var _dock_btn_dkr_ai: Button
var _fleet_btn_ai88m: Button
var _dock_btn_hangar: Button
var _dock_btn_patgyror: Button
var _dock_btn_patstriker: Button
var _dock_btn_squad_ai: Button
var _dock_btn_unmanned_ai: Button
var _unmanned_ai_hud_on := false
var _dock_btn_gattai: Button
var _dock_btn_red_light: Button
var _dock_btn_cockpit_flood: Button
var _dock_btn_cam_1p3p: Button
var _dock_btn_cockpit_cam: Button
var _dock_btn_bridge_form: Button
var _dock_btn_bridge_6st: Button
var _dock_btn_gattai_ctx: Button
var _dock_btn_exit_seat: Button
var _dock_btn_ctx_pilot: Button
var _dock_btn_ctx_b1: Button
var _dock_btn_ctx_jet: Button
var _dock_btn_ctx_car: Button
var _dock_btn_ctx_cam_f: Button
var _dock_btn_ctx_light: Button
var _dock_btn_ctx_movepad: Button
var _dock_btn_ctx_role: Button
var _dock_btn_police_od: Button
var _dock_btn_shake: Button
var _dock_btn_24h: Button
var _dock_btn_film_grade: Button
var _dock_btn_weather: Button
var _dock_btn_lens: Button
var _dock_btn_autoturret: Button
var _panel_extra_skills: PanelContainer
var _extra_skills_box: GridContainer
var _btn_extra_skills: Button
var _extra_skills_open := false
var _extra_skills_mode_key := ""
var _panel_hq_quick_bar: PanelContainer
var _pulse_rects_buf: Array[Rect2] = []

# Pre-Game S.P.D. Role-Selection Hub Overlay (DekaMaster #100 vs DekaRed #01)
var _panel_role_hub: Control
var _role_selected := "dekamaster"
var _role_hub_midgame := false
var _role_spawn_preset := "hub_plaza" # "hub_plaza" | "hq_f1" | "hq_f5" | "arena" | "mecha_robo" | "keep_pos"
var _role_mode_preset := "sandbox"    # "sandbox" | "peaceful" | "episode" | "hyakunin"
var _role_card_styles: Dictionary = {}
var _role_card_tags: Dictionary = {}
var _role_card_btns: Dictionary = {}
var _role_spawn_btns: Dictionary = {}
var _role_mode_btns: Dictionary = {}
var _role_hub_btn_monsters: Button
var _role_hub_btn_boss: Button
var _role_hub_btn_city: Button
var _role_hub_btn_light: Button
var _role_hub_btn_ost: Button
var _role_hub_btn_help: Button
var _role_hub_btn_settings: Button
var _role_hub_btn_back: Button
var _role_hub_btn_orbit: Button
var _role_hub_spawn_row: HBoxContainer
var _lbl_role_selected_bar: Label
var _btn_role_deploy: Button
var _role_deploy_style: StyleBoxFlat

# Dynamic [F4] Controls Help Encyclopedia Tabs (Sumi-Ink Multi-Tab Guide!)
var _help_active_role := "dekamaster"
var _help_active_tab := "overview"
var _help_tab_btns: Dictionary = {}
var _help_scroll: ScrollContainer
var _help_content_box: VBoxContainer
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
	_mobile_ui_active = OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")
	for a in OS.get_cmdline_args():
		if a == "--mobile-ui":
			_mobile_ui_active = true
	for a in OS.get_cmdline_user_args():
		if a == "--mobile-ui":
			_mobile_ui_active = true
	_build_ui()
	mobile_controls = SpdMobileControls.new()
	mobile_controls.name = "SpdMobileControls"
	mobile_controls.action_triggered.connect(func(aid: String): qa_action_requested.emit(aid))
	mobile_controls.guard_held_changed.connect(func(h: bool): mobile_guard_changed.emit(h))
	mobile_controls.camera_dragged.connect(func(rel: Vector2): mobile_camera_dragged.emit(rel))
	mobile_controls.pinch_zoomed.connect(func(d: float): mobile_pinch_zoomed.emit(d))
	add_child(mobile_controls)
	set_mobile_ui_active(_mobile_ui_active)


func is_mobile_ui_active() -> bool:
	return _mobile_ui_active


func set_mobile_ui_active(enabled: bool) -> void:
	_mobile_ui_active = enabled
	if mobile_controls != null:
		mobile_controls.set_mobile_enabled(enabled)
	if enabled:
		_move_pad_visible = false
		if _panel_move_pad != null:
			_panel_move_pad.visible = false
		if _panel_skills != null:
			_panel_skills.visible = false
		if _rtl_controls_l1 != null:
			_rtl_controls_l1.visible = false
		if _rtl_controls_l2 != null:
			_rtl_controls_l2.visible = false
		if _lbl_mouse_hint != null:
			_lbl_mouse_hint.visible = false
		if _panel_context_dock != null:
			_panel_context_dock.visible = false
		if _panel_form_dock != null:
			_panel_form_dock.visible = false
		if _panel_fleet_bar != null:
			_panel_fleet_bar.visible = false
		if _panel_ops_drawer != null:
			_panel_ops_drawer.visible = false
		if _btn_extra_skills != null:
			_btn_extra_skills.visible = false
		if _panel_extra_skills != null:
			_panel_extra_skills.visible = false
		if _panel_ctrl != null:
			_panel_ctrl.visible = false
		if _hud_cache_rect != null:
			# Normal alpha blend avoids corrupted dark premult text on Android Mali-G77 Vulkan!
			_hud_cache_rect.material = null
		if _tc_stack != null:
			_tc_stack.offset_top = 56.0
	elif _tc_stack != null:
		_tc_stack.offset_top = 12.0
	_mark_hud_dirty(2, true)


func _mk_label(txt: String, sz: int, col: Color, bold: bool = false, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", GlbLoaderUtil.get_font(bold))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _mk_logo_icon(kind: String, sz: int, fg: Color = INK_IVORY, acc: Color = SPD_GOLD, framed: bool = false) -> SentaiEmblemIcon:
	var ic := SentaiEmblemIcon.new()
	ic.custom_minimum_size = Vector2(sz, sz)
	ic.icon_kind = kind
	ic.fg_color = fg
	ic.accent_color = acc
	ic.draw_frame = framed
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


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
	r.add_theme_color_override("default_color", INK_IVORY)
	return r


func _format_keystrip_bbcode(raw: String) -> String:
	## Mực Tàu High-Contrast Keycap Formatter: stark S.P.D. gold [KEY] badges + subtle silver separators!
	var out := raw
	out = out.replace(" · ", "  [color=#7E8796]·[/color]  ")
	var res := ""
	var i := 0
	var n := out.length()
	while i < n:
		var ch := out.substr(i, 1)
		if ch == "[" and not out.substr(i, 7).begins_with("[color=") and not out.substr(i, 8).begins_with("[/color]"):
			var close_i := out.find("]", i + 1)
			if close_i > i:
				var token := out.substr(i, close_i - i + 1)
				res += "[color=#F8D046][b]%s[/b][/color]" % token
				i = close_i + 1
				continue
		res += ch
		i += 1
	return "[center]%s[/center]" % res


func _mark_hud_dirty(frames: int = 2, urgent: bool = true) -> void:
	if not urgent:
		_hud_vp_telemetry_pending = true
		return
	if frames > _hud_vp_dirty_frames:
		_hud_vp_dirty_frames = frames
	if _hud_cache_vp != null and _gameplay_hud_root != null and _gameplay_hud_root.visible:
		_hud_cache_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _mark_hud_dirty_if_cached(node: Node, frames: int = 2, urgent: bool = true) -> void:
	if node != null and _hud_cache_root != null and _hud_cache_root.is_ancestor_of(node):
		_mark_hud_dirty(frames, urgent)


func _set_cached_vis(c: Control, vis: bool, frames: int = 2) -> void:
	if c != null and c.visible != vis:
		c.visible = vis
		_mark_hud_dirty(frames, true)


func _sync_hud_cache_vp_size() -> void:
	if _hud_cache_vp == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vr := vp.get_visible_rect().size
	var log_sz := Vector2i(maxi(64, int(round(vr.x))), maxi(64, int(round(vr.y))))
	var phys_sz := log_sz if _mobile_ui_active else DisplayServer.window_get_size()
	if phys_sz.x < 64 or phys_sz.y < 64:
		phys_sz = log_sz
	var changed := false
	if _hud_cache_vp.size != phys_sz:
		_hud_cache_vp.size = phys_sz
		changed = true
	if _hud_cache_vp.size_2d_override != log_sz:
		_hud_cache_vp.size_2d_override = log_sz
		changed = true
	if not _hud_cache_vp.size_2d_override_stretch:
		_hud_cache_vp.size_2d_override_stretch = true
		changed = true
	if changed:
		_mark_hud_dirty(2, true)
	_sync_move_pad_responsive_pos()


func _sync_move_pad_responsive_pos() -> void:
	if _tc_stack != null and get_viewport() != null:
		var vw := get_viewport().get_visible_rect().size.x
		# At 1280px–1559px keep top command stack strictly inside the collision-free corridor between Top-Left Status Card (308px) & Top-Right Radar (230px)!
		if vw < 1560.0:
			_tc_stack.offset_left = 314.0
			_tc_stack.offset_right = -232.0
		else:
			_tc_stack.offset_left = 0.0
			_tc_stack.offset_right = 0.0
	if _panel_move_pad == null:
		return
	# Elevated cleanly above the bottom 7-card Skill Deck on all resolutions (0px collision with Skill Card 1!)
	var bot_off := -196.0
	_panel_move_pad.offset_left = 16.0
	_panel_move_pad.offset_right = 246.0
	_panel_move_pad.offset_top = bot_off - 156.0
	_panel_move_pad.offset_bottom = bot_off


func _on_main_viewport_resized() -> void:
	_sync_hud_cache_vp_size()


func _input(event: InputEvent) -> void:
	if _hud_cache_vp == null or _gameplay_hud_root == null or not _gameplay_hud_root.visible or _cinema_mode_active:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not _virtual_held.is_empty():
			clear_virtual_keys()
		return
	if event is InputEventMouse:
		if _mobile_ui_active and mobile_controls != null and mobile_controls.is_touch_actively_held():
			return
		if _tr_box != null and _tr_box.visible and _tr_box.get_global_rect().has_point((event as InputEventMouse).position):
			return
		if not _hud_vp_mouse_entered:
			_hud_vp_mouse_entered = true
			_hud_cache_vp.notification(Viewport.NOTIFICATION_VP_MOUSE_ENTER)
		# Godot 4 delivers event.position in logical visible_rect space, matching _hud_cache_vp.size_2d_override (with stretch=true).
		# Passing the event unscaled with in_local_coords=true guarantees 1:1 button hit accuracy across all window sizes (720p/1080p/4K).
		_hud_cache_vp.push_input(event, true)
		if event is InputEventMouseMotion:
			var hov := _hud_cache_vp.gui_get_hovered_control()
			if hov != _hud_vp_last_hover:
				_hud_vp_last_hover = hov
				_mark_hud_dirty(1, true)
		elif event is InputEventMouseButton:
			if not _mobile_ui_active and not (event as InputEventMouseButton).pressed and not _virtual_held.is_empty():
				clear_virtual_keys()
			_mark_hud_dirty(2, true)
			if _hud_cache_vp.is_input_handled():
				get_viewport().set_input_as_handled()


func _set_keystrip(l1: String, l2: String) -> void:
	var dirty := false
	if l1 != _last_ctrl_l1:
		_last_ctrl_l1 = l1
		_rtl_controls_l1.text = _format_keystrip_bbcode(l1)
		dirty = true
	if l2 != _last_ctrl_l2:
		_last_ctrl_l2 = l2
		_rtl_controls_l2.text = _format_keystrip_bbcode(l2)
		dirty = true
	var want_l2 := (l2 != "")
	if _rtl_controls_l2.visible != want_l2:
		_rtl_controls_l2.visible = want_l2
		dirty = true
	if dirty:
		_mark_hud_dirty(2)


func _mk_bar(fill_col: Color, bg_col: Color, h: int = 12) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(182, h)
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = bg_col
	sb_bg.border_color = INK_BD_SUB
	sb_bg.set_border_width_all(1)
	sb_bg.set_corner_radius_all(3)
	sb_bg.corner_detail = 3
	var sb_fg := StyleBoxFlat.new()
	sb_fg.bg_color = fill_col
	sb_fg.set_corner_radius_all(2)
	sb_fg.corner_detail = 3
	pb.add_theme_stylebox_override("background", sb_bg)
	pb.add_theme_stylebox_override("fill", sb_fg)
	return pb


var _dock_style_cache: Dictionary = {}
var _seg_style_cache: Dictionary = {}
var _underline_tab_cache: Dictionary = {}

func _get_dock_style_pair(active: bool, is_crimson: bool) -> Array:
	## Taste-Skill 2.6 Disciplined Matte Ghost/Outline Button (1px hairline border, cached immutable StyleBoxFlat — 0 GC allocs!)
	var key := (2 if is_crimson else 1) if active else 0
	if _dock_style_cache.has(key):
		return _dock_style_cache[key]
	var sb := StyleBoxFlat.new()
	if active and is_crimson:
		sb.bg_color = Color(0.32, 0.06, 0.08, 0.96)
		sb.border_color = SPD_CRIMSON
	elif active:
		sb.bg_color = Color(0.125, 0.112, 0.062, 0.96)
		sb.border_color = SPD_GOLD
	else:
		sb.bg_color = Color(0.068, 0.080, 0.106, 0.92)
		sb.border_color = INK_BD_SUB
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.corner_detail = 3
	sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 6; sb.content_margin_bottom = 6
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.42, 0.08, 0.10, 0.98) if (active and is_crimson) else INK_BTN_HOV
	sb_h.border_color = Color(1.0, 0.62, 0.60) if (active and is_crimson) else SPD_GOLD
	var pair := [sb, sb_h]
	_dock_style_cache[key] = pair
	return pair


func _get_seg_style_pair(active: bool, accent_kind: int) -> Array:
	## Taste-Skill 2.6 Clean Borderless Segmented Pill inside 1px Capsule (0 box-in-box borders; 2px semantic bottom accent when active — 0 GC allocs!)
	## accent_kind: 0=Gold, 1=Crimson (Đèn Đỏ / Còi), 2=Steel (Đèn Chiếu / Hầm B1)
	var key := (10 + accent_kind) if active else accent_kind
	if _seg_style_cache.has(key):
		return _seg_style_cache[key]
	var sb := StyleBoxFlat.new()
	if active and accent_kind == 1:
		sb.bg_color = Color(0.898, 0.282, 0.302, 0.24)
		sb.border_color = SPD_CRIMSON
		sb.border_width_left = 0; sb.border_width_top = 0; sb.border_width_right = 0; sb.border_width_bottom = 2
	elif active and accent_kind == 2:
		sb.bg_color = Color(0.36, 0.86, 0.96, 0.16)
		sb.border_color = SPD_STEEL
		sb.border_width_left = 0; sb.border_width_top = 0; sb.border_width_right = 0; sb.border_width_bottom = 2
	elif active:
		sb.bg_color = Color(0.961, 0.788, 0.259, 0.17)
		sb.border_color = SPD_GOLD
		sb.border_width_left = 0; sb.border_width_top = 0; sb.border_width_right = 0; sb.border_width_bottom = 2
	elif accent_kind == 1:
		sb.bg_color = Color(0.898, 0.282, 0.302, 0.08)
		sb.set_border_width_all(0)
	elif accent_kind == 2:
		sb.bg_color = Color(0.36, 0.86, 0.96, 0.06)
		sb.set_border_width_all(0)
	else:
		sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		sb.set_border_width_all(0)
	sb.set_corner_radius_all(4)
	sb.corner_detail = 3
	sb.content_margin_left = 9; sb.content_margin_right = 9; sb.content_margin_top = 5; sb.content_margin_bottom = 5
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.898, 0.282, 0.302, 0.34) if accent_kind == 1 else (Color(0.36, 0.86, 0.96, 0.24) if accent_kind == 2 else Color(0.145, 0.175, 0.230, 0.92))
	var pair := [sb, sb_h]
	_seg_style_cache[key] = pair
	return pair


func _style_seg_btn(b: Button, active: bool, accent: Color = SPD_GOLD) -> void:
	var accent_kind := 1 if (accent == SPD_CRIMSON) else (2 if (accent == SPD_STEEL) else 0)
	var pair := _get_seg_style_pair(active, accent_kind)
	b.add_theme_stylebox_override("normal", pair[0])
	b.add_theme_stylebox_override("hover", pair[1])
	b.add_theme_stylebox_override("pressed", pair[1])
	if active and accent_kind == 1:
		b.add_theme_color_override("font_color", Color(1.0, 0.94, 0.94))
	elif active and accent_kind == 2:
		b.add_theme_color_override("font_color", Color(0.84, 0.97, 1.0))
	elif accent_kind == 1:
		b.add_theme_color_override("font_color", Color(1.0, 0.88, 0.88))
	elif accent_kind == 2:
		b.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0))
	else:
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52) if active else INK_IVORY)
	b.add_theme_color_override("font_hover_color", INK_IVORY)


func _style_underline_tab(b: Button, active: bool) -> void:
	var key := 1 if active else 0
	if not _underline_tab_cache.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.961, 0.788, 0.259, 0.08) if active else Color(0.0, 0.0, 0.0, 0.0)
		sb.border_color = SPD_GOLD if active else INK_BD_SUB
		sb.border_width_left = 0; sb.border_width_top = 0; sb.border_width_right = 0
		sb.border_width_bottom = 2 if active else 1
		sb.set_corner_radius_all(0)
		sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 8; sb.content_margin_bottom = 8
		var sb_h := sb.duplicate() as StyleBoxFlat
		sb_h.bg_color = Color(0.12, 0.14, 0.18, 0.65)
		_underline_tab_cache[key] = [sb, sb_h]
	var pair: Array = _underline_tab_cache[key]
	b.add_theme_stylebox_override("normal", pair[0])
	b.add_theme_stylebox_override("hover", pair[1])
	b.add_theme_stylebox_override("pressed", pair[1])
	b.add_theme_color_override("font_color", SPD_GOLD if active else INK_SILVER)
	b.add_theme_color_override("font_hover_color", INK_IVORY)


func _style_dock_btn(b: Button, active: bool, accent: Color = SPD_GOLD) -> void:
	## Unified Taste-Skill Button Styling — cached immutable StyleBoxFlat (0 GC allocs!)
	var is_crimson := (accent == SPD_CRIMSON)
	var pair := _get_dock_style_pair(active, is_crimson)
	var sb: StyleBoxFlat = pair[0]
	var sb_h: StyleBoxFlat = pair[1]
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_h)
	if active and is_crimson:
		b.add_theme_color_override("font_color", Color(1.0, 0.88, 0.88))
	else:
		b.add_theme_color_override("font_color", SPD_GOLD if active else INK_IVORY)
	b.add_theme_color_override("font_hover_color", SPD_GOLD if not (active and is_crimson) else INK_IVORY)


func _mk_dock_btn(txt: String, action_id: String, accent: Color = SPD_GOLD, segmented: bool = true) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 32 if segmented else 36)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	b.add_theme_font_size_override("font_size", 12 if segmented else 13)
	if segmented:
		_style_seg_btn(b, false, accent)
	else:
		_style_dock_btn(b, false, accent)
	if action_id != "":
		b.pressed.connect(func():
			_mark_hud_dirty_if_cached(b, 2)
			qa_action_requested.emit(action_id)
		)
	b.mouse_entered.connect(func(): _mark_hud_dirty_if_cached(b, 1))
	b.mouse_exited.connect(func(): _mark_hud_dirty_if_cached(b, 1))
	return b


func _close_fleet_bar_silent() -> void:
	if not _fleet_bar_pinned:
		return
	_fleet_bar_pinned = false
	_dock_cache_key = ""
	if _panel_fleet_bar != null:
		_set_cached_vis(_panel_fleet_bar, false)
	if _dock_btn_fleet != null:
		_dock_btn_fleet.text = "ĐỘI 5 XE ▾"
		_style_seg_btn(_dock_btn_fleet, false, SPD_GOLD)
		_dock_btn_fleet.add_theme_color_override("font_color", INK_IVORY)


func _close_ops_drawer_silent() -> void:
	if not _ops_drawer_open:
		return
	_ops_drawer_open = false
	_dock_cache_key = ""
	if _panel_ops_drawer != null:
		_set_cached_vis(_panel_ops_drawer, false)
	if _dock_btn_ops != null:
		_dock_btn_ops.text = "MỞ RỘNG ▾"
		_style_seg_btn(_dock_btn_ops, false)


func _toggle_ops_drawer() -> void:
	_ops_drawer_open = not _ops_drawer_open
	if _ops_drawer_open:
		_close_fleet_bar_silent()
	_dock_cache_key = ""
	if _panel_ops_drawer != null:
		_set_cached_vis(_panel_ops_drawer, _ops_drawer_open)
	if _panel_boss_bar != null and _ops_drawer_open:
		_set_cached_vis(_panel_boss_bar, false)
	if _dock_btn_ops != null:
		_dock_btn_ops.text = "MỞ RỘNG ▴" if _ops_drawer_open else "MỞ RỘNG ▾"
		_style_seg_btn(_dock_btn_ops, _ops_drawer_open)
	_mark_hud_dirty(2)


func toggle_ops_drawer_public() -> bool:
	_toggle_ops_drawer()
	return _ops_drawer_open


func toggle_fleet_bar() -> bool:
	_fleet_bar_pinned = not _fleet_bar_pinned
	if _fleet_bar_pinned:
		_close_ops_drawer_silent()
	_dock_cache_key = ""
	if _panel_fleet_bar != null:
		_set_cached_vis(_panel_fleet_bar, _fleet_bar_pinned)
	if _panel_boss_bar != null and _fleet_bar_pinned:
		_set_cached_vis(_panel_boss_bar, false)
	if _dock_btn_fleet != null:
		_dock_btn_fleet.text = "● ĐỘI 5 XE ▴" if _fleet_bar_pinned else "ĐỘI 5 XE ▾"
		_style_seg_btn(_dock_btn_fleet, _fleet_bar_pinned, SPD_GOLD)
		_dock_btn_fleet.add_theme_color_override("font_color", SPD_GOLD if _fleet_bar_pinned else INK_IVORY)
	_mark_hud_dirty(2)
	return _fleet_bar_pinned


func toggle_move_pad() -> bool:
	_move_pad_visible = not _move_pad_visible
	if not _move_pad_visible:
		clear_virtual_keys()
	if _panel_move_pad != null:
		_set_cached_vis(_panel_move_pad, _move_pad_visible and not _cinema_mode_active)
	if _dock_btn_movepad != null:
		_dock_btn_movepad.text = "● [F12] NÚT ẢO" if _move_pad_visible else "[F12] NÚT ẢO"
		_style_seg_btn(_dock_btn_movepad, false, SPD_GOLD)
		_dock_btn_movepad.add_theme_color_override("font_color", SPD_GOLD if _move_pad_visible else INK_IVORY)
	_dock_cache_key = ""
	_mark_hud_dirty(2)
	return _move_pad_visible


func _mk_movepad_btn(lbl: String, keycode: int, action_on_down: String = "", min_w: int = 72, min_h: int = 34) -> Button:
	var b := Button.new()
	b.text = lbl
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	b.add_theme_font_size_override("font_size", 12)
	_style_seg_btn(b, false, SPD_GOLD)
	if keycode != 0:
		b.button_down.connect(func():
			set_vkey_held(keycode, true)
			if action_on_down != "":
				qa_action_requested.emit(action_on_down)
			_mark_hud_dirty(2, true)
		)
		b.button_up.connect(func():
			set_vkey_held(keycode, false)
			_mark_hud_dirty(2, true)
		)
	elif action_on_down != "":
		b.pressed.connect(func():
			qa_action_requested.emit(action_on_down)
			_mark_hud_dirty(2, true)
		)
	b.mouse_entered.connect(func(): _mark_hud_dirty(1))
	b.mouse_exited.connect(func(): _mark_hud_dirty(1))
	return b


func _toggle_extra_skills_tray() -> void:
	_extra_skills_open = not _extra_skills_open
	if _panel_extra_skills != null:
		_set_cached_vis(_panel_extra_skills, _extra_skills_open and _extra_skills_box != null and _extra_skills_box.get_child_count() > 0)
	if _btn_extra_skills != null:
		_btn_extra_skills.text = "ẨN CHIÊU PHỤ ▾" if _extra_skills_open else "CHIÊU PHỤ ▴"
		_style_seg_btn(_btn_extra_skills, _extra_skills_open)
	_mark_hud_dirty(2)


func _sync_extra_skills_buttons(mode_key: String, defs: Array) -> void:
	if _extra_skills_box == null or mode_key == _extra_skills_mode_key:
		return
	_extra_skills_mode_key = mode_key
	for ch in _extra_skills_box.get_children():
		ch.queue_free()
	for item in defs:
		var b := _mk_dock_btn(str(item[0]), str(item[1]), SPD_GOLD, true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_extra_skills_box.add_child(b)
	_extra_skills_box.columns = mini(6, maxi(1, defs.size()))
	if _panel_extra_skills != null:
		_set_cached_vis(_panel_extra_skills, _extra_skills_open and not defs.is_empty())
	_mark_hud_dirty(2)


func _mk_skill_card(_slot_idx: int) -> Dictionary:
	## Taste-Skill 2.6 De-Nested Action Card: 1px slate frame, crisp 2px top status bar, borderless keycap chip, >=9:1 contrast!
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(192, 0)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := StyleBoxFlat.new()
	st.bg_color = INK_BG
	st.border_color = INK_BD_SUB
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.corner_detail = 3
	st.content_margin_left = 10; st.content_margin_right = 10; st.content_margin_top = 0; st.content_margin_bottom = 8
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	st.shadow_size = 5
	st.shadow_offset = Vector2(0, 2)
	card.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	# 2px Top Ready/Ultimate Indicator Strip (replaces noisy SẴN SÀNG spam!)
	var top_bar := ColorRect.new()
	top_bar.custom_minimum_size = Vector2(0, 2)
	top_bar.color = Color(0.84, 0.88, 0.94, 0.72)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_bar)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_hb)

	# High-contrast keycap chip (crisp border + bright slate fill so [Q]/[LMB]/[RMB] pop immediately!)
	var key_p := PanelContainer.new()
	key_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k_st := StyleBoxFlat.new()
	k_st.bg_color = Color(0.115, 0.145, 0.205, 1.0)
	k_st.border_color = Color(0.96, 0.79, 0.26, 0.48)
	k_st.set_border_width_all(1)
	k_st.set_corner_radius_all(3)
	k_st.content_margin_left = 7; k_st.content_margin_right = 7; k_st.content_margin_top = 1; k_st.content_margin_bottom = 1
	key_p.add_theme_stylebox_override("panel", k_st)
	top_hb.add_child(key_p)

	var lbl_key := _mk_label("LMB", 11, Color(1.0, 0.86, 0.34, 1.0), true)
	key_p.add_child(lbl_key)

	var lbl_state := _mk_label("", 11, INK_SILVER, true)
	lbl_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_hb.add_child(lbl_state)

	var lbl_name := _mk_label("VEGA SLASH", 13, INK_IVORY, true)
	lbl_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(lbl_name)

	var lbl_detail := _mk_label("4 chuỗi kiếm · U/R/B/N", 11, Color(0.75, 0.80, 0.87, 1.0), false)
	lbl_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(lbl_detail)

	# Sleek 3px Cooldown / Charge Strip
	var prog_bg := ColorRect.new()
	prog_bg.custom_minimum_size = Vector2(0, 3)
	prog_bg.color = Color(0.11, 0.13, 0.17, 0.96)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(prog_bg)
	var prog_fill := ColorRect.new()
	prog_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	prog_fill.anchor_right = 1.0
	prog_fill.color = SPD_HP_WHITE
	prog_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_bg.add_child(prog_fill)

	var entry := {
		"card": card, "style": st, "key_style": k_st, "top_bar": top_bar,
		"key": lbl_key, "icon": null, "state": lbl_state,
		"name": lbl_name, "detail": lbl_detail,
		"prog_fill": prog_fill, "action_id": "", "action_id_rmb": "", "hovered": false,
		"pulsing": false, "cache_key": "",
	}
	card.mouse_entered.connect(func():
		entry["hovered"] = true
		_mark_hud_dirty(1)
	)
	card.mouse_exited.connect(func():
		entry["hovered"] = false
		_mark_hud_dirty(1)
	)
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			var btn_i := (ev as InputEventMouseButton).button_index
			if btn_i == MOUSE_BUTTON_LEFT:
				var aid: String = str(entry["action_id"])
				if aid != "":
					_mark_hud_dirty(2)
					qa_action_requested.emit(aid)
			elif btn_i == MOUSE_BUTTON_RIGHT:
				var aid_r: String = str(entry["action_id_rmb"])
				if aid_r != "":
					_mark_hud_dirty(2)
					qa_action_requested.emit(aid_r)
	)
	return entry


func _set_lbl(lb: Label, txt: String, urgent: bool = false) -> void:
	if lb != null and lb.text != txt:
		var was_empty := (lb.text == "")
		lb.text = txt
		_mark_hud_dirty_if_cached(lb, 2 if (urgent or was_empty) else 1, urgent or was_empty)


func _set_skill_card(idx: int, vis: bool, key_txt: String, name_txt: String, state_txt: String, accent: Color, active_or_ready: bool, fill_frac: float = 1.0, action_id: String = "", pulse_ready: bool = false, detail_txt: String = "", _icon_kind: String = "sword", action_id_rmb: String = "") -> void:
	if idx < 0 or idx >= _skill_cards.size():
		return
	var d: Dictionary = _skill_cards[idx]
	var card: PanelContainer = d["card"]
	if card.visible != vis:
		card.visible = vis
		_mark_hud_dirty(2)
	if not vis:
		d["pulsing"] = false
		return
	var hov: bool = bool(d["hovered"])
	var pulsing := pulse_ready and active_or_ready
	d["pulsing"] = pulsing and not hov
	# Encode Ready via top status bar instead of repeating 'SẴN SÀNG' on every card!
	var disp_state := "" if state_txt == "SẴN SÀNG" else state_txt
	var ff_q := int(round(clampf(fill_frac, 0.0, 1.0) * 100.0))
	var ck := "%s|%s|%s|%s|%d|%d|%d|%d|%s|%s|%d" % [key_txt, name_txt, disp_state, detail_txt, accent.to_rgba32(), 1 if active_or_ready else 0, 1 if hov else 0, ff_q, action_id, action_id_rmb, 1 if pulsing else 0]
	var st: StyleBoxFlat = d["style"]
	var top_bar: ColorRect = d["top_bar"]
	var pf: ColorRect = d["prog_fill"]
	var l_st: Label = d["state"]
	var l_det: Label = d["detail"]
	if ck != str(d["cache_key"]):
		var struct_ck := "%s|%s|%d|%d|%d" % [key_txt, name_txt, 1 if active_or_ready else 0, 1 if hov else 0, 1 if pulsing else 0]
		var is_urgent := (struct_ck != str(d.get("struct_ck", "")))
		d["struct_ck"] = struct_ck
		d["cache_key"] = ck
		d["action_id"] = action_id
		d["action_id_rmb"] = action_id_rmb
		if action_id_rmb != "":
			card.tooltip_text = "[%s] %s — %s\nClick Trái: Chiêu chính · Click Phải: Chiêu phụ" % [key_txt, name_txt, detail_txt]
		else:
			card.tooltip_text = "[%s] %s — %s\nClick để kích hoạt nhanh" % [key_txt, name_txt, detail_txt]
		_set_lbl(d["key"] as Label, key_txt, is_urgent)
		_set_lbl(d["name"] as Label, name_txt, is_urgent)
		_set_lbl(l_st, disp_state, is_urgent)
		l_det.visible = (detail_txt != "")
		_set_lbl(l_det, detail_txt, is_urgent)
		pf.anchor_right = clampf(fill_frac, 0.0, 1.0)
		l_st.self_modulate = Color.WHITE
		if active_or_ready:
			st.border_color = SPD_GOLD if (hov or pulsing) else INK_BD_SUB
			st.bg_color = INK_BTN_HOV if hov else (Color(0.072, 0.064, 0.038, 0.95) if pulsing else INK_BG)
			top_bar.color = SPD_GOLD if (pulsing or hov) else Color(0.76, 0.81, 0.88, 0.65)
			l_st.add_theme_color_override("font_color", SPD_GOLD if (pulsing or hov) else INK_IVORY)
			(d["name"] as Label).add_theme_color_override("font_color", INK_IVORY)
			l_det.add_theme_color_override("font_color", Color(0.70, 0.75, 0.82, 1.0))
			pf.color = SPD_GOLD if pulsing else SPD_HP_WHITE
		else:
			st.border_color = INK_BD_CRISP if hov else INK_BD_SUB
			st.bg_color = INK_BTN if hov else Color(0.030, 0.036, 0.048, 0.90)
			top_bar.color = Color(0.24, 0.28, 0.35, 0.85)
			# High-contrast >=9.5:1 cooldown / charge readout (even downscaled at 1080x1080!)
			l_st.add_theme_color_override("font_color", SPD_GOLD if pulse_ready else INK_SILVER)
			(d["name"] as Label).add_theme_color_override("font_color", Color(0.86, 0.90, 0.95, 1.0))
			l_det.add_theme_color_override("font_color", Color(0.72, 0.77, 0.84, 1.0))
			pf.color = SPD_GOLD if pulse_ready else Color(0.62, 0.68, 0.78, 0.88)
		_mark_hud_dirty(2 if is_urgent else 1, is_urgent)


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

	# 1B. Zero-Visual-Loss Dirty-Cached 1:1 Native-Res Transparent SubViewport for Static/Semi-Static Sumi-Ink Panels (~240 -> 1 draw call!)
	_hud_cache_vp = SubViewport.new()
	_hud_cache_vp.name = "SpdHudCacheViewport"
	_hud_cache_vp.transparent_bg = true
	_hud_cache_vp.disable_3d = true
	_hud_cache_vp.use_hdr_2d = false
	_hud_cache_vp.gui_embed_subwindows = true
	_hud_cache_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var vp0 := get_viewport()
	if vp0 != null:
		vp0.size_changed.connect(_on_main_viewport_resized)
	_sync_hud_cache_vp_size()
	_gameplay_hud_root.add_child(_hud_cache_vp)

	_hud_cache_root = Control.new()
	_hud_cache_root.name = "HudCacheRoot"
	_hud_cache_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_cache_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_cache_vp.add_child(_hud_cache_root)

	_hud_cache_rect = TextureRect.new()
	_hud_cache_rect.name = "SpdHudCacheRect"
	_hud_cache_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_cache_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hud_cache_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_hud_cache_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_cache_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm_mat := CanvasItemMaterial.new()
	pm_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_hud_cache_rect.material = pm_mat
	_hud_cache_rect.texture = _hud_cache_vp.get_texture()
	_gameplay_hud_root.add_child(_hud_cache_rect)

	_pulse_overlay = HudReadyPulseOverlay.new()
	_pulse_overlay.name = "HudReadyPulseOverlay"
	_pulse_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pulse_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_hud_root.add_child(_pulse_overlay)

	# 2. Top-Left S.P.D. Tactical Telemetry Card (Taste-Skill 2.6: clean 1px hairline, tabular values right-aligned, zero icon soup!)
	var p_stat := PanelContainer.new()
	_panel_stat = p_stat
	p_stat.position = Vector2(12, 12)
	p_stat.custom_minimum_size = Vector2(344, 0)
	_stat_style = _make_ink_panel(INK_BG, INK_BD_SUB, INK_BD_SUB, 10, 8, 1, 6)
	p_stat.add_theme_stylebox_override("panel", _stat_style)
	_hud_cache_root.add_child(p_stat)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	p_stat.add_child(vb)

	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 8)
	vb.add_child(hdr_hb)

	_badge_crest = SpdBadgeCrest.new()
	_badge_crest.custom_minimum_size = Vector2(48, 48)
	hdr_hb.add_child(_badge_crest)

	var hdr_txt_vb := VBoxContainer.new()
	hdr_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_txt_vb.add_theme_constant_override("separation", 2)
	hdr_hb.add_child(hdr_txt_vb)

	_lbl_title = _mk_label("S.P.D. #100 · DEKAMASTER", 14, INK_IVORY, true)
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_txt_vb.add_child(_lbl_title)
	_badge_role_emblem = null

	_lbl_sub = _mk_label("Tay Không · 3P Hành Động", 11, INK_SILVER, false, true)
	_lbl_sub.custom_minimum_size = Vector2(268, 0)
	hdr_txt_vb.add_child(_lbl_sub)

	var hp_row := HBoxContainer.new()
	vb.add_child(hp_row)
	_lbl_hp = _mk_label("GIÁP CHỈ HUY", 11, INK_SILVER, true)
	_lbl_hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_hp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hp_row.add_child(_lbl_hp)
	_lbl_hp_val = _mk_label("1000 / 1000", 11, INK_IVORY, true)
	_lbl_hp_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_row.add_child(_lbl_hp_val)

	_gauge_hp = SpdSegmentedGauge.new()
	_gauge_hp.custom_minimum_size = Vector2(324, 11)
	_gauge_hp.segments = 10
	_gauge_hp.border_color = INK_BD_SUB
	vb.add_child(_gauge_hp)

	var en_row := HBoxContainer.new()
	vb.add_child(en_row)
	_lbl_energy = _mk_label("VEGA GAUGE", 11, SPD_GOLD, true)
	_lbl_energy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_energy.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	en_row.add_child(_lbl_energy)
	_lbl_energy_val = _mk_label("55%", 11, SPD_GOLD, true)
	_lbl_energy_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	en_row.add_child(_lbl_energy_val)

	_gauge_energy = SpdSegmentedGauge.new()
	_gauge_energy.custom_minimum_size = Vector2(324, 9)
	_gauge_energy.segments = 10
	_gauge_energy.threshold_ratio = 0.70
	_gauge_energy.border_color = INK_BD_SUB
	_gauge_energy.ghost_color = Color(0.98, 0.88, 0.48, 0.65)
	vb.add_child(_gauge_energy)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	vb.add_child(mode_row)
	_lbl_mode_badge = _mk_label("Sẵn Sàng · 0.0 m/s", 11, INK_SILVER, false, true)
	_lbl_mode_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(_lbl_mode_badge)
	_lbl_mouse_hint = _mk_label("[TAB] CHUỘT", 10, SPD_GOLD, true)
	_lbl_mouse_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mode_row.add_child(_lbl_mouse_hint)

	_lbl_buff_line = _mk_label("", 11, SPD_GOLD, true)
	_lbl_buff_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_buff_line.custom_minimum_size = Vector2(324, 0)
	_lbl_buff_line.visible = false
	vb.add_child(_lbl_buff_line)

	# 2B & 3. True-Centered Top Command Stack (offset_left=0, offset_right=0 -> exact 0.0px screen center!)
	var tc_stack := VBoxContainer.new()
	_tc_stack = tc_stack
	tc_stack.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tc_stack.offset_left = 0
	tc_stack.offset_right = 0
	tc_stack.offset_top = 12
	tc_stack.add_theme_constant_override("separation", 6)
	tc_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_cache_root.add_child(tc_stack)

	# Row 1: Primary S.P.D. Form & Navigation Command Pill (1px matte slate frame + borderless segmented tabs!)
	_panel_form_dock = PanelContainer.new()
	_panel_form_dock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_form_dock.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, INK_BD_SUB, 8, 4, 1, 6))
	tc_stack.add_child(_panel_form_dock)

	var dock_primary := HBoxContainer.new()
	dock_primary.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_primary.add_theme_constant_override("separation", 3)
	_panel_form_dock.add_child(dock_primary)

	var form_defs := [
		["[1] HQ 68M", "form_switch_0", "Biến hình Căn Cứ DekaBase HQ 68m [1]"],
		["[2] CRAWLER", "form_switch_1", "Biến hình Xe Chiến Hạm DekaBase Crawler 82m [2]"],
		["[3] ROBO 88M", "form_switch_2", "Biến hình Siêu Robot DekaBase Robo 88.5m [3]"],
		["[4] ROBO 45M", "pilot_dekaranger_45m", "Hợp Thể & Lái Dekaranger Robo 45m [4]"],
	]
	for fi in 4:
		var fb := _mk_dock_btn(form_defs[fi][0], form_defs[fi][1], SPD_GOLD, true)
		fb.tooltip_text = form_defs[fi][2]
		dock_primary.add_child(fb)
		_dock_form_btns.append(fb)
	_dock_btn_hangar = _mk_dock_btn("[5] KHO 5 XE", "toggle_5bay_hangar", SPD_GOLD, true)
	_dock_btn_hangar.tooltip_text = "Mở cửa hông HQ / 5 khoang Crawler phóng 5 xe DekaMachine hoặc Thu hồi về Kho [5]"
	dock_primary.add_child(_dock_btn_hangar)

	_dock_btn_fleet = _mk_dock_btn("ĐỘI 5 XE ▾", "", SPD_GOLD, true)
	_dock_btn_fleet.tooltip_text = "Hiện/Ẩn Thanh Chọn 5 Xe #01–#05 · Hợp Thể / Tách Rời · Tách Đội 1 Xe · AI 5X/45M · Tắt 5X"
	_dock_btn_fleet.pressed.connect(toggle_fleet_bar)
	dock_primary.add_child(_dock_btn_fleet)

	dock_primary.add_child(_mk_label("│", 13, INK_BD_SUB, true))

	_dock_btn_city = _mk_dock_btn("[F11] MEGALO", "toggle_city_map", SPD_GOLD, true)
	_dock_btn_city.tooltip_text = "Chuyển Thành Phố: Megalo City (Toei 2004) ↔ Neo City 2099 (Cyberpunk) [F11]"
	dock_primary.add_child(_dock_btn_city)
	var b_map := _mk_dock_btn("[M] BẢN ĐỒ", "toggle_map", SPD_GOLD, true)
	b_map.tooltip_text = "Mở Bản Đồ Chiến Thuật 8 Khu Vực & Dịch Chuyển Nhanh [M]"
	dock_primary.add_child(b_map)
	_dock_btn_help = _mk_dock_btn("[F4] PHÍM", "toggle_controls_help", SPD_GOLD, true)
	_dock_btn_help.tooltip_text = "Mở Sổ Tay Toàn Bộ Phím & Chiêu Thức S.P.D. [F4]"
	dock_primary.add_child(_dock_btn_help)

	_dock_btn_settings = _mk_dock_btn("[ESC] CÀI ĐẶT", "toggle_settings", SPD_GOLD, true)
	_dock_btn_settings.tooltip_text = "Mở Menu Cài Đặt Chuyên Sâu (Đồ Họa · Âm Thanh · Điều Khiển · 36 Lệnh Nhanh) [ESC]"
	dock_primary.add_child(_dock_btn_settings)

	dock_primary.add_child(_mk_label("│", 13, INK_BD_SUB, true))

	_dock_btn_ops = _mk_dock_btn("MỞ RỘNG ▾", "", SPD_GOLD, true)
	_dock_btn_ops.tooltip_text = "Mở/Đóng ngăn lệnh mở rộng — phím ` (dấu huyền dưới ESC): Đội hình AI, Xem phim [F5], Chế độ chơi, Còi Đội [I], 24H [Shift+N], Màu 35mm, Nhạc nền, Nút Ảo [F12], Tất cả lệnh [F1]"
	_dock_btn_ops.pressed.connect(_toggle_ops_drawer)
	dock_primary.add_child(_dock_btn_ops)

	# Row 1B: Dedicated 5-Vehicle (#01..#05) + Combine/Split + Detach + AI + Turn-OFF Fleet Bar!
	# Auto-visible whenever 5 Vehicles or Dekaranger Robo 45M are active, OR manually pinned via [ĐỘI 5X ▾]!
	_panel_fleet_bar = PanelContainer.new()
	_panel_fleet_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_fleet_bar.add_theme_stylebox_override("panel", _make_ink_panel(INK_PANEL, INK_BD_CRISP, SPD_STEEL, 6, 3, 1, 6))
	_panel_fleet_bar.visible = false
	tc_stack.add_child(_panel_fleet_bar)

	var fl_vb := VBoxContainer.new()
	fl_vb.add_theme_constant_override("separation", 2)
	_panel_fleet_bar.add_child(fl_vb)

	var fl_hb_veh := HBoxContainer.new()
	fl_hb_veh.alignment = BoxContainer.ALIGNMENT_CENTER
	fl_hb_veh.add_theme_constant_override("separation", 3)
	fl_vb.add_child(fl_hb_veh)

	var veh_btn_defs := [
		["[6] #01 ĐỎ", "pilot_vehicle_0", SPD_CRIMSON, "Lái Xe #01 PatStriker (Đỏ · Buồng Lái 1P · 155km/h · Song Pháo) [6]"],
		["[7] #02 BAY", "pilot_vehicle_1", SPD_STEEL, "Bay Chiến Đấu Cơ #02 PatGyror (Xanh · VTOL 6-DOF · 295km/h · 7 Chiêu) [7]"],
		["[8] #03 LỤC", "pilot_vehicle_2", SPD_GOLD, "Lái Xe Giáp #03 PatRailer (Lục · 6×6 · Pháo Xuyên Giáp Hạng Nặng) [8]"],
		["[9] #04 VÀNG", "pilot_vehicle_3", SPD_GOLD, "Lái Xe #04 PatArmor (Vàng · Đèn Pha Choáng Flash · Xung Pháo) [9]"],
		["[0] #05 HỒNG", "pilot_vehicle_4", SPD_GOLD, "Lái Xe #05 PatSignaler (Hồng · Sóng Khóa S.P.D. · 146km/h) [0]"],
	]
	_fleet_veh_btns.clear()
	for vd in veh_btn_defs:
		var veh_btn := _mk_dock_btn(vd[0], vd[1], vd[2], true)
		veh_btn.custom_minimum_size = Vector2(0, 26)
		veh_btn.tooltip_text = vd[3]
		veh_btn.pressed.connect(_close_fleet_bar_silent)
		fl_hb_veh.add_child(veh_btn)
		_fleet_veh_btns.append(veh_btn)

	var fl_hb := HBoxContainer.new()
	fl_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	fl_hb.add_theme_constant_override("separation", 3)
	fl_vb.add_child(fl_hb)

	_fleet_btn_gattai = _mk_dock_btn("[Backspace] HỢP THỂ 45M", "toggle_gattai_split", SPD_GOLD, true)
	_fleet_btn_gattai.custom_minimum_size = Vector2(0, 26)
	_fleet_btn_gattai.tooltip_text = "Hợp Thể 5 Xe -> Dekaranger Robo 45M HOẶC Tách Rời Robo 45M -> 5 Xe #01–#05 [Backspace / Shift+C]"
	_fleet_btn_gattai.pressed.connect(_close_fleet_bar_silent)
	fl_hb.add_child(_fleet_btn_gattai)

	_fleet_btn_detach = _mk_dock_btn("[X] TÁCH ĐỘI", "toggle_5squad_detach", SPD_STEEL, true)
	_fleet_btn_detach.custom_minimum_size = Vector2(0, 26)
	_fleet_btn_detach.tooltip_text = "Tách Rời 1 Xe chạy độc lập (4 xe còn lại đứng tách biệt) ↔ Gom Đội Hình Chữ V 5 Xe [X / Shift+X]"
	fl_hb.add_child(_fleet_btn_detach)

	_fleet_btn_ai88m = _mk_dock_btn("[Shift+3] AI 88M", "toggle_dekabase_ai", SPD_GOLD, true)
	_fleet_btn_ai88m.custom_minimum_size = Vector2(0, 26)
	_fleet_btn_ai88m.tooltip_text = "Giữ phím Shift rồi bấm 3: Bật/Tắt Robo 88.5M tự đánh yểm trợ dù bạn ở đâu"
	fl_hb.add_child(_fleet_btn_ai88m)

	_fleet_btn_ai45m = _mk_dock_btn("[Shift+4] AI 45M", "toggle_dekaranger_ai", SPD_GOLD, true)
	_fleet_btn_ai45m.custom_minimum_size = Vector2(0, 26)
	_fleet_btn_ai45m.tooltip_text = "Giữ phím Shift rồi bấm 4: Bật/Tắt Robo 45M tự đánh yểm trợ dù bạn ở đâu"
	fl_hb.add_child(_fleet_btn_ai45m)

	_fleet_btn_ai5x = _mk_dock_btn("[Shift+5] AI 5X", "toggle_5squad_autodrive", SPD_GOLD, true)
	_fleet_btn_ai5x.custom_minimum_size = Vector2(0, 26)
	_fleet_btn_ai5x.tooltip_text = "Giữ phím Shift rồi bấm 5: Bật/Tắt đội 5 xe tự chạy tuần tra & bắn yểm trợ"
	fl_hb.add_child(_fleet_btn_ai5x)

	_fleet_btn_unmanned_ai = _mk_dock_btn("[Shift+7] TỰ LÁI", "toggle_unmanned_ai_master", SPD_GOLD, true)
	_fleet_btn_unmanned_ai.custom_minimum_size = Vector2(0, 26)
	_fleet_btn_unmanned_ai.tooltip_text = "Công tắc tổng (giữ Shift + 7): Hễ bạn rời ghế thì Robo 45M & 5 Xe tự động chạy thay"
	fl_hb.add_child(_fleet_btn_unmanned_ai)

	_fleet_btn_shutdown = _mk_dock_btn("[Shift+H] TẮT 5X", "shutdown_5squad_and_45m", SPD_CRIMSON, true)
	_fleet_btn_shutdown.custom_minimum_size = Vector2(0, 26)
	_fleet_btn_shutdown.tooltip_text = "Giữ Shift + H: Tắt hẳn AI 5X/45M và thu hồi toàn bộ 5 Xe + Robo 45M gọn về Kho B1"
	_fleet_btn_shutdown.pressed.connect(_close_fleet_bar_silent)
	fl_hb.add_child(_fleet_btn_shutdown)

	# Row 2: ALWAYS-VISIBLE Context Bar (Cockpit Lights [B] ĐÈN ĐỎ & []] ĐÈN CHIẾU + Camera + Form + Seat OR On-Foot Quick Actions!)
	_panel_context_dock = PanelContainer.new()
	_panel_context_dock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_context_dock.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, INK_BD_SUB, 8, 4, 1, 6))
	tc_stack.add_child(_panel_context_dock)

	var ctx_host := VBoxContainer.new()
	ctx_host.add_theme_constant_override("separation", 0)
	_panel_context_dock.add_child(ctx_host)

	# Row 2A: Cockpit & Bridge Dedicated Control Bar (ALWAYS VISIBLE when piloting DekaBase/45M/Xe #01/Bay #02 or walking in F5 Bridge!)
	_ctx_cockpit_row = HBoxContainer.new()
	_ctx_cockpit_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_ctx_cockpit_row.add_theme_constant_override("separation", 3)
	_ctx_cockpit_row.visible = false
	ctx_host.add_child(_ctx_cockpit_row)

	_dock_btn_red_light = _mk_dock_btn("[B] ĐÈN ĐỎ", "toggle_cockpit_red_light", SPD_CRIMSON, true)
	_dock_btn_red_light.tooltip_text = "Bật/Tắt Đèn Đỏ Báo Động & Đèn Chớp trong Buồng Lái 2 Robot DekaBase / Dekaranger 45M & Xe #01 [B / Z]"
	_ctx_cockpit_row.add_child(_dock_btn_red_light)

	_dock_btn_cockpit_flood = _mk_dock_btn("ĐÈN TRẦN (])", "toggle_volcanic_dark", SPD_GOLD, true)
	_dock_btn_cockpit_flood.tooltip_text = "Bật/Tắt Đèn Chiếu Trần Buồng Lái: Sáng Tuần Tra ↔ Tối Chiến Đấu Volcanic chuẩn phim [Phím ]]"
	_ctx_cockpit_row.add_child(_dock_btn_cockpit_flood)

	_dock_btn_cam_1p3p = _mk_dock_btn("[V] GÓC 1P/3P", "toggle_cam", SPD_GOLD, true)
	_dock_btn_cam_1p3p.tooltip_text = "Chuyển góc nhìn Buồng Lái 1P ↔ Toàn Cảnh Robot 3P [V]"
	_ctx_cockpit_row.add_child(_dock_btn_cam_1p3p)

	_dock_btn_cockpit_cam = _mk_dock_btn("[C] 3 GÓC LÁI", "toggle_cockpit_cam", SPD_GOLD, true)
	_dock_btn_cockpit_cam.tooltip_text = "Đổi 3 góc Camera trong Buồng Lái (Mũ 1P · Vai · Chính diện Toei) — chỉ dùng phím [C], Chuột Phải dùng chiêu! [C]"
	_ctx_cockpit_row.add_child(_dock_btn_cockpit_cam)

	_dock_btn_bridge_form = _mk_dock_btn("BUỒNG (\\): 1A", "cycle_cockpit_form", SPD_GOLD, true)
	_dock_btn_bridge_form.tooltip_text = "Đổi 2 Dạng Buồng Lái DekaBase: Dạng 1A HQ/Crawler ↔ Dạng 2 Chiến Đấu Robo [Phím \\]"
	_ctx_cockpit_row.add_child(_dock_btn_bridge_form)

	_dock_btn_bridge_6st = _mk_dock_btn("6 TRẠM ([)", "toggle_team_stations", SPD_GOLD, true)
	_dock_btn_bridge_6st.tooltip_text = "Nâng/Hạ 6 Trạm Chiến Đấu trong Buồng Lái DekaBase (2A Đơn Chỉ Huy ↔ 2B 6 Trạm) [Phím []"
	_ctx_cockpit_row.add_child(_dock_btn_bridge_6st)

	_dock_btn_gattai_ctx = _mk_dock_btn("[Backspace] TÁCH 5 XE", "toggle_gattai_split", SPD_GOLD, true)
	_dock_btn_gattai_ctx.tooltip_text = "Hợp Thể 5 Xe thành Dekaranger Robo 45M hoặc Tách Rời 5 Xe [Backspace / Shift+C]"
	_dock_btn_gattai_ctx.visible = false
	_ctx_cockpit_row.add_child(_dock_btn_gattai_ctx)

	_dock_btn_exit_seat = _mk_dock_btn("[E] RỜI GHẾ", "toggle_bridge_walk", SPD_GOLD, true)
	_dock_btn_exit_seat.tooltip_text = "Đứng dậy đi bộ trên Cầu Chỉ Huy F5 hoặc Rời Buồng Lái [E / P]"
	_ctx_cockpit_row.add_child(_dock_btn_exit_seat)

	# Row 2B: On-Foot / HQ Exploration Quick-Action Bar (ALWAYS VISIBLE on foot — 1 click to Cockpit, B1 Vault, Car #01, Jet #02, Camera, Day/Night, Hero Hub!)
	_ctx_foot_row = HBoxContainer.new()
	_ctx_foot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_ctx_foot_row.add_theme_constant_override("separation", 3)
	ctx_host.add_child(_ctx_foot_row)

	_dock_btn_ctx_pilot = _mk_dock_btn("[P] BUỒNG LÁI", "toggle_pilot", SPD_GOLD, true)
	_dock_btn_ctx_pilot.tooltip_text = "Vào thẳng Ghế Chỉ Huy Buồng Lái DekaBase [P]"
	_ctx_foot_row.add_child(_dock_btn_ctx_pilot)

	_dock_btn_ctx_b1 = _mk_dock_btn("[Shift+0] HẦM B1", "teleport_b1", SPD_STEEL, true)
	_dock_btn_ctx_b1.tooltip_text = "Xuống nhanh Tầng Hầm B1 thăm 5 Xe DekaMachine (-11m) [Shift+0]"
	_ctx_foot_row.add_child(_dock_btn_ctx_b1)

	_dock_btn_ctx_car = _mk_dock_btn("[6] XE #01", "pilot_vehicle_0", SPD_GOLD, true)
	_dock_btn_ctx_car.tooltip_text = "Lên ngay Xe Cảnh Sát Đỏ #01 PatStriker — Buồng Lái Thực [6]"
	_ctx_foot_row.add_child(_dock_btn_ctx_car)

	_dock_btn_ctx_jet = _mk_dock_btn("[7] BAY #02", "pilot_vehicle_1", SPD_GOLD, true)
	_dock_btn_ctx_jet.tooltip_text = "Trực tiếp lái Máy Bay #02 Pat Gyror VTOL bay 6-DOF & không chiến 7 chiêu [7]"
	_ctx_foot_row.add_child(_dock_btn_ctx_jet)

	_dock_btn_ctx_cam_f = _mk_dock_btn("[V] 1P/3P", "toggle_cam", SPD_GOLD, true)
	_dock_btn_ctx_cam_f.tooltip_text = "Đổi góc nhìn Mũ 1P Visor ↔ 3P Hành Động [V]"
	_ctx_foot_row.add_child(_dock_btn_ctx_cam_f)

	_dock_btn_ctx_light = _mk_dock_btn("[L] NGÀY", "toggle_day_night", SPD_GOLD, true)
	_dock_btn_ctx_light.tooltip_text = "Đổi ánh sáng Thành Phố: Ngày / Hoàng Hôn / Đêm / 24H [L]"
	_ctx_foot_row.add_child(_dock_btn_ctx_light)

	_dock_btn_ctx_movepad = _mk_dock_btn("[F12] NÚT ẢO", "", SPD_STEEL, true)
	_dock_btn_ctx_movepad.tooltip_text = "Bật/Tắt Cụm Nút Di Chuyển Bấm Chuột Trực Tiếp (W/A/S/D · Shift · Space · Ctrl · Q · E) [F12]"
	_dock_btn_ctx_movepad.pressed.connect(toggle_move_pad)
	_ctx_foot_row.add_child(_dock_btn_ctx_movepad)

	_dock_btn_ctx_role = _mk_dock_btn("[F9] ĐỔI VAI", "open_role_hub", SPD_GOLD, true)
	_dock_btn_ctx_role.tooltip_text = "Mở Hub Xuất Kích đổi vai DekaMaster #100 ↔ DekaRed #01 [F9]"
	_ctx_foot_row.add_child(_dock_btn_ctx_role)

	# Keep BOTH dropdown drawers (ĐỘI 5 XE & MỞ RỘNG) directly BELOW Row 2 quick bar for consistent UX!
	tc_stack.move_child(_panel_fleet_bar, _panel_context_dock.get_index() + 1)

	# Row 3: Categorized 3-Row Extended Ops Drawer (1-click [MỞ RỘNG ▾] reveals all tactical, AI, film, world & QA commands!)
	_panel_ops_drawer = PanelContainer.new()
	_panel_ops_drawer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_ops_drawer.add_theme_stylebox_override("panel", _make_ink_panel(INK_PANEL, INK_BD_SUB, INK_BD_SUB, 10, 6, 1, 6))
	_panel_ops_drawer.visible = false
	tc_stack.add_child(_panel_ops_drawer)
	var ops_vb := VBoxContainer.new()
	ops_vb.add_theme_constant_override("separation", 4)
	_panel_ops_drawer.add_child(ops_vb)

	# Ops Row A: Fleet, AI Wingmen, Film & Teleport (left-aligned prefix column!)
	var ops_r1 := HBoxContainer.new()
	ops_r1.alignment = BoxContainer.ALIGNMENT_BEGIN
	ops_r1.add_theme_constant_override("separation", 3)
	ops_vb.add_child(ops_r1)
	var ops_l1 := _mk_label("ĐỘI HÌNH", 10, SPD_GOLD, true)
	ops_l1.custom_minimum_size = Vector2(74, 0)
	ops_r1.add_child(ops_l1)
	_dock_btn_db_ai = _mk_dock_btn("[Shift+3] AI 88M", "toggle_dekabase_ai", SPD_GOLD, true)
	_dock_btn_db_ai.tooltip_text = "Giữ Shift + 3: Bật/Tắt Robo 88.5M tự đánh yểm trợ"
	ops_r1.add_child(_dock_btn_db_ai)

	_dock_btn_dkr_ai = _mk_dock_btn("[Shift+4] AI 45M", "toggle_dekaranger_ai", SPD_GOLD, true)
	_dock_btn_dkr_ai.tooltip_text = "Giữ Shift + 4: Bật/Tắt Robo 45M tự đánh yểm trợ"
	ops_r1.add_child(_dock_btn_dkr_ai)
	_dock_btn_squad_ai = _mk_dock_btn("[Shift+5] AI 5X", "toggle_5squad_autodrive", SPD_GOLD, true)
	_dock_btn_squad_ai.tooltip_text = "Giữ Shift + 5: Bật/Tắt đội 5 xe tự chạy tuần tra & bắn yểm trợ"
	ops_r1.add_child(_dock_btn_squad_ai)
	_dock_btn_unmanned_ai = _mk_dock_btn("[Shift+7] TỰ LÁI", "toggle_unmanned_ai_master", SPD_GOLD, true)
	_dock_btn_unmanned_ai.tooltip_text = "Công tắc tổng (giữ Shift + 7): Khi rời ghế, Robo 45M & 5 Xe tự chạy thay"
	ops_r1.add_child(_dock_btn_unmanned_ai)
	_dock_btn_patstriker = _mk_dock_btn("[6] XE #01", "pilot_vehicle_0", SPD_GOLD, true)
	_dock_btn_patstriker.tooltip_text = "Lên lái Xe Cảnh Sát Đỏ #01 PatStriker [6]"
	_dock_btn_patstriker.pressed.connect(_close_ops_drawer_silent)
	ops_r1.add_child(_dock_btn_patstriker)
	_dock_btn_patgyror = _mk_dock_btn("[7] BAY #02", "pilot_vehicle_1", SPD_GOLD, true)
	_dock_btn_patgyror.tooltip_text = "Lái Máy Bay #02 Pat Gyror VTOL bay 6-DOF [7]"
	_dock_btn_patgyror.pressed.connect(_close_ops_drawer_silent)
	ops_r1.add_child(_dock_btn_patgyror)
	_dock_btn_gattai = _mk_dock_btn("[Backspace] HỢP THỂ 45M", "toggle_gattai_split", SPD_GOLD, true)
	_dock_btn_gattai.tooltip_text = "Phím Backspace (xóa lùi): Hợp Thể 5 Xe thành Dekaranger Robo 45M ↔ Tách 5 Xe"
	_dock_btn_gattai.pressed.connect(_close_ops_drawer_silent)
	ops_r1.add_child(_dock_btn_gattai)
	var b_cine := _mk_dock_btn("[F5] XEM PHIM", "cinema_full_showcase", SPD_GOLD, true)
	b_cine.tooltip_text = "Phát đoạn phim cắt cảnh Biến Hình 3 Dạng chuẩn Toei 2.35:1 [F5]"
	b_cine.pressed.connect(_close_ops_drawer_silent)
	ops_r1.add_child(b_cine)
	var b_hq_ret := _mk_dock_btn("[H] VỀ HQ", "teleport_hq_door", SPD_GOLD, true)
	b_hq_ret.tooltip_text = "Dịch chuyển ngay về trước cửa chính Căn Cứ HQ [H]"
	b_hq_ret.pressed.connect(_close_ops_drawer_silent)
	ops_r1.add_child(b_hq_ret)

	# Ops Row B: Combat Modes, Boss/Monsters, Shake & Reset
	var ops_r2 := HBoxContainer.new()
	ops_r2.alignment = BoxContainer.ALIGNMENT_BEGIN
	ops_r2.add_theme_constant_override("separation", 3)
	ops_vb.add_child(ops_r2)
	var ops_l2 := _mk_label("TÁC CHIẾN", 10, SPD_GOLD, true)
	ops_l2.custom_minimum_size = Vector2(74, 0)
	ops_r2.add_child(ops_l2)

	_dock_foot_group = HBoxContainer.new()
	_dock_foot_group.add_theme_constant_override("separation", 3)
	ops_r2.add_child(_dock_foot_group)
	for md in [
		["[F2] TẬP PHIM", "mode_episode", "Chế độ nhiệm vụ 2 pha như 1 tập phim Dekaranger [F2]"],
		["[F3] 1 vs 100", "mode_hyakunin", "Chế độ Bách Nhân Trảm Ep.13 (1 đánh 100 Anaroid) [F3]"],
		["HÒA BÌNH", "peaceful_mode", "Tắt quái để tự do tham quan & thử xe"],
	]:
		var mb := _mk_dock_btn(md[0], md[1], SPD_GOLD, true)
		mb.tooltip_text = md[2]
		mb.pressed.connect(_close_ops_drawer_silent)
		_dock_foot_group.add_child(mb)
		_dock_foot_btns.append(mb)

	_dock_mecha_group = HBoxContainer.new()
	_dock_mecha_group.add_theme_constant_override("separation", 3)
	_dock_mecha_group.visible = false
	ops_r2.add_child(_dock_mecha_group)
	_dock_btn_shake = _mk_dock_btn("[Shift+V] RUNG", "cycle_bridge_shake", SPD_GOLD, true)
	_dock_btn_shake.tooltip_text = "Giữ Shift + V: Đổi cường độ rung Buồng Lái 6-DOF (Chuẩn phim / Vừa / Tắt)"
	_dock_mecha_group.add_child(_dock_btn_shake)
	var b_jdg := _mk_dock_btn("[J] PHÁN XÉT", "trigger_judgement", SPD_GOLD, true)
	b_jdg.tooltip_text = "Gọi Tòa Án Vũ Trụ (Judgement Time!) — Án Đỏ = 2× sát thương & đầy năng lượng [J]"
	_dock_mecha_group.add_child(b_jdg)
	_dock_btn_autoturret = _mk_dock_btn("AI PHÁO", "toggle_autoturret", SPD_GOLD, true)
	_dock_btn_autoturret.tooltip_text = "Bật/Tắt hệ thống tháp pháo DekaBase tự khóa & bắn quái"
	_dock_mecha_group.add_child(_dock_btn_autoturret)

	_dock_btn_monsters = _mk_dock_btn("[F7] QUÁI", "toggle_monsters", SPD_GOLD, true)
	_dock_btn_monsters.tooltip_text = "Bật/Tắt nhóm quái Alienizer trên quảng trường [F7]"
	ops_r2.add_child(_dock_btn_monsters)
	_dock_btn_boss = _mk_dock_btn("[F8] BOSS", "toggle_giant_boss", SPD_GOLD, true)
	_dock_btn_boss.tooltip_text = "Bật/Tắt Boss Đại Thần Long 82m [F8]"
	ops_r2.add_child(_dock_btn_boss)
	var b_resp := _mk_dock_btn("[F10] HỒI QUÁI", "respawn_dummies", SPD_GOLD, true)
	b_resp.tooltip_text = "Hồi sinh lại toàn bộ quái và mục tiêu luyện tập [F10]"
	ops_r2.add_child(b_resp)

	# Ops Row C: World, Lighting, Overdrive Siren, Audio, Energy & Full QA Center
	var ops_r3 := HBoxContainer.new()
	ops_r3.alignment = BoxContainer.ALIGNMENT_BEGIN
	ops_r3.add_theme_constant_override("separation", 3)
	ops_vb.add_child(ops_r3)
	var ops_l3 := _mk_label("HỆ THỐNG", 10, SPD_GOLD, true)
	ops_l3.custom_minimum_size = Vector2(74, 0)
	ops_r3.add_child(ops_l3)
	_dock_btn_police_od = _mk_dock_btn("[I] CÒI ĐỘI", "toggle_police_overdrive", SPD_CRIMSON, true)
	_dock_btn_police_od.tooltip_text = "Phím chữ I (i ngắn): Bật/Tắt đèn còi cảnh sát cực đại toàn đội S.P.D."
	ops_r3.add_child(_dock_btn_police_od)
	_dock_btn_light = _mk_dock_btn("[L] NGÀY", "toggle_day_night", SPD_GOLD, true)
	_dock_btn_light.tooltip_text = "Đổi ánh sáng Thành Phố: Ngày / Hoàng Hôn / Đêm [L]"
	ops_r3.add_child(_dock_btn_light)
	_dock_btn_24h = _mk_dock_btn("[Shift+N] 24H", "toggle_auto_24h", SPD_GOLD, true)
	_dock_btn_24h.tooltip_text = "Giữ Shift + N: Bật/Tắt chu kỳ mặt trời 24H tự động trôi"
	ops_r3.add_child(_dock_btn_24h)
	_dock_btn_weather = _mk_dock_btn("[Shift+L] NẮNG", "cycle_weather", SPD_STEEL, true)
	_dock_btn_weather.tooltip_text = "Giữ Shift + L: Đổi thời tiết (Nắng Quang → Đường Ướt → Mưa Bão)"
	ops_r3.add_child(_dock_btn_weather)
	_dock_btn_film_grade = _mk_dock_btn("MÀU 35MM", "toggle_film_grade", SPD_GOLD, true)
	_dock_btn_film_grade.tooltip_text = "Bật/Tắt bộ lọc màu phim nhựa Toei 2004 (Kodak 35mm)"
	ops_r3.add_child(_dock_btn_film_grade)
	_dock_btn_lens = _mk_dock_btn("ỐNG 28MM", "toggle_telephoto_lens", SPD_GOLD, true)
	_dock_btn_lens.tooltip_text = "Giữ Shift + C (khi lái Mecha): Đổi ống kính 28mm Góc Rộng ↔ 72mm Tele chuẩn phim"
	ops_r3.add_child(_dock_btn_lens)
	_dock_btn_ost = _mk_dock_btn("[F6] NHẠC", "toggle_bgm", SPD_GOLD, true)
	_dock_btn_ost.tooltip_text = "Bật/Tắt nhạc nền OST phim Dekaranger [F6]"
	ops_r3.add_child(_dock_btn_ost)
	_dock_btn_role = _mk_dock_btn("[F9] ĐỔI VAI", "open_role_hub", SPD_GOLD, true)
	_dock_btn_role.tooltip_text = "Mở Hub Xuất Kích đổi vai #100 DekaMaster ↔ #01 DekaRed [F9]"
	_dock_btn_role.pressed.connect(_close_ops_drawer_silent)
	ops_r3.add_child(_dock_btn_role)
	var b_fill := _mk_dock_btn("ĐẦY MÁU/NL", "fill_energy", SPD_GOLD, true)
	b_fill.tooltip_text = "Hồi đầy ngay 100% Máu (Giáp) & Năng Lượng tuyệt chiêu"
	ops_r3.add_child(b_fill)
	_dock_btn_movepad = _mk_dock_btn("[F12] NÚT ẢO", "", SPD_GOLD, true)
	_dock_btn_movepad.tooltip_text = "Bật/Tắt cụm nút di chuyển bấm chuột trực tiếp (W/A/S/D · Shift · Space · Ctrl · Q · E) [F12]"
	_dock_btn_movepad.pressed.connect(toggle_move_pad)
	_style_seg_btn(_dock_btn_movepad, false, SPD_GOLD)
	ops_r3.add_child(_dock_btn_movepad)
	var b_qa_full := _mk_dock_btn("[F1] TẤT CẢ LỆNH", "toggle_qa_panel", SPD_GOLD, true)
	b_qa_full.tooltip_text = "Mở bảng tổng hợp toàn bộ lệnh nhanh & QA S.P.D. [F1]"
	b_qa_full.pressed.connect(_close_ops_drawer_silent)
	ops_r3.add_child(b_qa_full)

	# Dynamic Spacer reserving y=110..158 for FOOT_1P Visor Compass Tape!
	_top_compass_spacer = Control.new()
	_top_compass_spacer.custom_minimum_size = Vector2(0, 48)
	_top_compass_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_compass_spacer.visible = false
	tc_stack.add_child(_top_compass_spacer)

	# Sleek True-Centered Giant Boss 82m Health Strip (clean 1px slate frame + 8px crimson segmented gauge, zero flanking icon clutter!)
	_panel_boss_bar = PanelContainer.new()
	_panel_boss_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_boss_bar.custom_minimum_size = Vector2(540, 0)
	_panel_boss_bar.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, INK_BD_SUB, 14, 8, 1, 6))
	_panel_boss_bar.visible = false
	tc_stack.add_child(_panel_boss_bar)
	var b_vb := VBoxContainer.new()
	b_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_vb.add_theme_constant_override("separation", 5)
	_panel_boss_bar.add_child(b_vb)
	var b_hdr := HBoxContainer.new()
	b_vb.add_child(b_hdr)
	_lbl_boss_name = _mk_label("ĐẠI THẦN LONG DAIJINRYUU · 82M", 13, INK_IVORY, true)
	_lbl_boss_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_hdr.add_child(_lbl_boss_name)
	_lbl_boss_hp = _mk_label("5000 / 5000 · 187m", 13, SPD_GOLD, true)
	b_hdr.add_child(_lbl_boss_hp)
	_gauge_boss = SpdSegmentedGauge.new()
	_gauge_boss.custom_minimum_size = Vector2(512, 8)
	_gauge_boss.segments = 12
	_gauge_boss.bg_color = Color(0.11, 0.06, 0.07, 0.96)
	_gauge_boss.border_color = INK_BD_SUB
	_gauge_boss.ghost_color = Color(1.0, 0.72, 0.56, 0.88)
	b_vb.add_child(_gauge_boss)

	# Emergency Sumi-Ink Red Alert Banner
	_panel_alert = PanelContainer.new()
	_panel_alert.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_alert.add_theme_stylebox_override("panel", _make_ink_panel(Color(0.22, 0.036, 0.044, 0.95), SPD_CRIMSON, SPD_CRIMSON, 14, 7, 1, 6))
	_panel_alert.visible = false
	tc_stack.add_child(_panel_alert)
	var al_hb := HBoxContainer.new()
	al_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	al_hb.add_theme_constant_override("separation", 8)
	_panel_alert.add_child(al_hb)
	_lbl_alert = _mk_label("BÁO ĐỘNG ĐỎ S.P.D. · VOLCANIC BUSTER 60 TRIỆU MÃ LỰC", 14, INK_IVORY, true)
	_lbl_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	al_hb.add_child(_lbl_alert)

	# 4. Top-Right Minimal Sumi-Ink Mini-Radar (clean 1px slate frame, 2-tone blips, compact [M] BẢN ĐỒ)
	var tr_box := VBoxContainer.new()
	_tr_box = tr_box
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr_box.offset_left = -236
	tr_box.offset_right = -16
	tr_box.offset_top = 12
	tr_box.custom_minimum_size = Vector2(220, 0)
	tr_box.add_theme_constant_override("separation", 8)
	_gameplay_hud_root.add_child(tr_box)

	var p_rad := PanelContainer.new()
	p_rad.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, INK_BD_SUB, 10, 8, 1, 6))
	p_rad.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p_rad.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			p_rad.accept_event()
			qa_action_requested.emit("toggle_map")
	)
	tr_box.add_child(p_rad)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 5)
	r_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_rad.add_child(r_vb)
	_lbl_radar_hdr = _mk_label("RADAR · 140m", 11, Color(0.84, 0.89, 0.96, 1.0), true)
	_lbl_radar_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vb.add_child(_lbl_radar_hdr)

	_radar = RadarWidget.new()
	_radar.custom_minimum_size = Vector2(184, 184)
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_vb.add_child(_radar)
	var l_rad_hint := _mk_label("[M] BẢN ĐỒ", 12, SPD_GOLD, true)
	l_rad_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vb.add_child(l_rad_hint)

	_panel_combo = PanelContainer.new()
	_panel_combo.custom_minimum_size = Vector2(224, 0)
	_panel_combo.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, SPD_GOLD, 10, 8, 4, 4))
	_panel_combo.visible = false
	tr_box.add_child(_panel_combo)
	_lbl_combo = _mk_label("", 13, SPD_GOLD, true, true)
	_lbl_combo.custom_minimum_size = Vector2(200, 0)
	_lbl_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_panel_combo.add_child(_lbl_combo)

	# 4B. Adaptive 5-Floor HQ Interior & Glass Elevator Indicator
	_panel_hq_floors = PanelContainer.new()
	_panel_hq_floors.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, INK_BD_CRISP, 10, 8, 4, 4))
	_panel_hq_floors.visible = false
	tr_box.add_child(_panel_hq_floors)
	var hq_vb := VBoxContainer.new()
	hq_vb.add_theme_constant_override("separation", 4)
	_panel_hq_floors.add_child(hq_vb)
	var hq_hdr_hb := HBoxContainer.new()
	hq_hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hq_hdr_hb.add_theme_constant_override("separation", 6)
	hq_vb.add_child(hq_hdr_hb)
	hq_hdr_hb.add_child(_mk_logo_icon("dekabase_mecha", 18, INK_IVORY, SPD_GOLD, false))
	_lbl_hq_title = _mk_label("NỘI THẤT HQ 6 TẦNG", 13, INK_IVORY, true)
	hq_hdr_hb.add_child(_lbl_hq_title)
	var hq_aids := ["hq_floor_5", "hq_floor_4", "hq_floor_3", "hq_floor_2", "hq_floor_1", "hq_floor_b1"]
	for row_idx in 6:
		var rb := _mk_dock_btn("", hq_aids[row_idx], SPD_GOLD, true)
		rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rb.custom_minimum_size = Vector2(200, 25)
		rb.add_theme_font_size_override("font_size", 12)
		rb.tooltip_text = "Click để đi thang máy / dịch chuyển nhanh tới tầng này"
		hq_vb.add_child(rb)
		_btn_hq_rows.append(rb)

	# 4C. Walkable Bridge Live Tactical Card
	_panel_bridge = PanelContainer.new()
	_panel_bridge.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, SPD_GOLD, 10, 8, 4, 4))
	_panel_bridge.visible = false
	tr_box.add_child(_panel_bridge)
	var br_vb := VBoxContainer.new()
	br_vb.add_theme_constant_override("separation", 4)
	_panel_bridge.add_child(br_vb)
	var br_hdr_hb := HBoxContainer.new()
	br_hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	br_hdr_hb.add_theme_constant_override("separation", 6)
	br_vb.add_child(br_hdr_hb)
	br_hdr_hb.add_child(_mk_logo_icon("dekabase_mecha", 18, INK_IVORY, SPD_GOLD, false))
	_lbl_bridge_title = _mk_label("CẦU CHỈ HUY TRỰC CHIẾN", 13, SPD_GOLD, true)
	br_hdr_hb.add_child(_lbl_bridge_title)
	_lbl_bridge_body = _mk_label("", 12, INK_IVORY, false, true)
	_lbl_bridge_body.custom_minimum_size = Vector2(198, 0)
	br_vb.add_child(_lbl_bridge_body)

	# 4D. Film Mission / Ep. 13 HYAKU-NIN GIRI (1 vs 100) Counter Card
	_panel_mission = PanelContainer.new()
	_panel_mission.custom_minimum_size = Vector2(224, 0)
	_panel_mission.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, SPD_CRIMSON, 10, 8, 4, 4))
	_panel_mission.visible = false
	tr_box.add_child(_panel_mission)
	var ms_vb := VBoxContainer.new()
	ms_vb.add_theme_constant_override("separation", 5)
	_panel_mission.add_child(ms_vb)
	var ms_hdr_hb := HBoxContainer.new()
	ms_hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	ms_hdr_hb.add_theme_constant_override("separation", 6)
	ms_vb.add_child(ms_hdr_hb)
	ms_hdr_hb.add_child(_mk_logo_icon("spd_shield", 18, INK_IVORY, SPD_GOLD, false))
	_lbl_mission_title = _mk_label("EP.13 · HYAKU-NIN GIRI", 12, SPD_GOLD, true, true)
	_lbl_mission_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ms_hdr_hb.add_child(_lbl_mission_title)
	_lbl_mission_body = _mk_label("KẺ ĐỊCH CÒN LẠI: 100 / 100", 12, INK_IVORY, true, true)
	_lbl_mission_body.custom_minimum_size = Vector2(198, 0)
	_lbl_mission_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ms_vb.add_child(_lbl_mission_body)
	_bar_mission = _mk_bar(SPD_CRIMSON, Color(0.10, 0.11, 0.14), 12)
	ms_vb.add_child(_bar_mission)

	# 4E. Toei JUDGEMENT TIME! Galactic Court O / X Sumi-Ink Center Overlay
	var j_wrap := CenterContainer.new()
	j_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	j_wrap.offset_top = 158
	j_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_cache_root.add_child(j_wrap)
	_panel_judgement = PanelContainer.new()
	_panel_judgement.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, SPD_GOLD, SPD_GOLD, 18, 14, 4, 6))
	_panel_judgement.visible = false
	j_wrap.add_child(_panel_judgement)
	var j_vb := VBoxContainer.new()
	j_vb.add_theme_constant_override("separation", 10)
	_panel_judgement.add_child(j_vb)
	var j_hdr_hb := HBoxContainer.new()
	j_hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	j_hdr_hb.add_theme_constant_override("separation", 10)
	j_vb.add_child(j_hdr_hb)
	j_hdr_hb.add_child(_mk_logo_icon("sp_license", 28, INK_IVORY, SPD_GOLD, false))
	var j_hdr := _mk_label("S.P.D. GALACTIC COURT  ·  JUDGEMENT TIME!", 18, SPD_GOLD, true)
	j_hdr_hb.add_child(j_hdr)
	j_hdr_hb.add_child(_mk_logo_icon("spd_shield", 28, INK_IVORY, SPD_GOLD, false))
	var j_hb := HBoxContainer.new()
	j_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	j_hb.add_theme_constant_override("separation", 24)
	j_vb.add_child(j_hb)
	_sb_judge_o_lit = GlbLoaderUtil.make_panel_style(Color(0.05, 0.34, 0.20, 0.96), Color(0.32, 0.98, 0.64), 6, 3, 10)
	_sb_judge_o_dim = GlbLoaderUtil.make_panel_style(Color(0.04, 0.05, 0.06, 0.80), INK_BD_SUB, 6, 1, 10)
	_sb_judge_x_lit = GlbLoaderUtil.make_panel_style(Color(0.46, 0.06, 0.07, 0.96), Color(1.0, 0.28, 0.24), 6, 3, 10)
	_sb_judge_x_dim = GlbLoaderUtil.make_panel_style(Color(0.04, 0.05, 0.06, 0.80), INK_BD_SUB, 6, 1, 10)
	_judge_o_panel = PanelContainer.new()
	_judge_o_panel.custom_minimum_size = Vector2(168, 82)
	_judge_o_panel.add_theme_stylebox_override("panel", _sb_judge_o_dim)
	j_hb.add_child(_judge_o_panel)
	_lbl_judge_o = _mk_label("O\nNOT GUILTY", 22, Color(0.30, 0.98, 0.66), true)
	_lbl_judge_o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_judge_o_panel.add_child(_lbl_judge_o)
	_judge_x_panel = PanelContainer.new()
	_judge_x_panel.custom_minimum_size = Vector2(168, 82)
	_judge_x_panel.add_theme_stylebox_override("panel", _sb_judge_x_dim)
	j_hb.add_child(_judge_x_panel)
	_lbl_judge_x = _mk_label("X\nGUILTY", 22, Color(1.0, 0.32, 0.26), true)
	_lbl_judge_x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_judge_x_panel.add_child(_lbl_judge_x)
	_lbl_judge_verdict = _mk_label("ĐANG KẾT NỐI TÒA ÁN TỐI CAO VŨ TRỤ...", 16, INK_IVORY, true)
	_lbl_judge_verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	j_vb.add_child(_lbl_judge_verdict)

	# 4F. S.P.D. Episode / 1 vs 100 Clear Rank Sumi-Ink Summary Card
	var cl_wrap := CenterContainer.new()
	cl_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cl_wrap.offset_top = 96
	cl_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_cache_root.add_child(cl_wrap)
	_panel_clear = PanelContainer.new()
	_panel_clear.custom_minimum_size = Vector2(540, 224)
	_panel_clear.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, SPD_GOLD, SPD_GOLD, 20, 16, 5, 6))
	_panel_clear.visible = false
	cl_wrap.add_child(_panel_clear)
	var cl_vb := VBoxContainer.new()
	cl_vb.add_theme_constant_override("separation", 12)
	_panel_clear.add_child(cl_vb)
	var cl_hdr_hb := HBoxContainer.new()
	cl_hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	cl_hdr_hb.add_theme_constant_override("separation", 10)
	cl_vb.add_child(cl_hdr_hb)
	cl_hdr_hb.add_child(_mk_logo_icon("spd_shield", 30, INK_IVORY, SPD_GOLD, false))
	var cl_hdr := _mk_label("S.P.D. MISSION COMPLETE  ·  CASE CLOSED!", 20, INK_IVORY, true)
	cl_hdr_hb.add_child(cl_hdr)
	cl_hdr_hb.add_child(_mk_logo_icon("pat5_star", 30, INK_IVORY, SPD_GOLD, false))
	_lbl_clear_rank = _mk_label("HẠNG S  —  CHÓ SĂN ĐỊA NGỤC!", 34, SPD_GOLD, true)
	_lbl_clear_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl_vb.add_child(_lbl_clear_rank)
	_lbl_clear_stats = _mk_label("", 16, INK_SILVER, false)
	_lbl_clear_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl_vb.add_child(_lbl_clear_stats)
	var cl_btn := _mk_dock_btn("TIẾP TỤC TUẦN TRA SANDBOX  [ESC / CLICK]", "mode_sandbox")
	cl_btn.add_theme_font_size_override("font_size", 15)
	_style_dock_btn(cl_btn, true)
	cl_btn.pressed.connect(func(): _set_cached_vis(_panel_clear, false))
	cl_vb.add_child(cl_btn)

	# 4D. Sleek Bottom-Left Interactive On-Screen Movement Control Pad (`[F12] NÚT ĐK` — Click/Hold OR Live Keyboard Mirror!)
	_panel_move_pad = PanelContainer.new()
	_panel_move_pad.anchor_left = 0.0; _panel_move_pad.anchor_right = 0.0
	_panel_move_pad.anchor_top = 1.0; _panel_move_pad.anchor_bottom = 1.0
	_panel_move_pad.add_theme_stylebox_override("panel", _make_ink_panel(Color(0.028, 0.035, 0.049, 0.90), INK_BD_SUB, INK_BD_SUB, 8, 6, 1, 6))
	_panel_move_pad.visible = _move_pad_visible
	_hud_cache_root.add_child(_panel_move_pad)
	_sync_move_pad_responsive_pos()

	var mp_vb := VBoxContainer.new()
	mp_vb.add_theme_constant_override("separation", 4)
	_panel_move_pad.add_child(mp_vb)

	var mp_hdr := HBoxContainer.new()
	mp_hdr.add_theme_constant_override("separation", 6)
	mp_vb.add_child(mp_hdr)
	var mp_title := _mk_label("NÚT DI CHUYỂN  [F12]", 11, SPD_GOLD, true)
	mp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_hdr.add_child(mp_title)
	var mp_x := Button.new()
	mp_x.text = "×"
	mp_x.custom_minimum_size = Vector2(24, 22)
	mp_x.focus_mode = Control.FOCUS_NONE
	mp_x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mp_x.tooltip_text = "Ẩn Cụm Nút Di Chuyển [F12]"
	mp_x.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	mp_x.add_theme_font_size_override("font_size", 14)
	_style_seg_btn(mp_x, false, SPD_CRIMSON)
	mp_x.add_theme_color_override("font_color", INK_IVORY)
	mp_x.pressed.connect(toggle_move_pad)
	mp_hdr.add_child(mp_x)

	var mp_r1 := HBoxContainer.new()
	mp_r1.add_theme_constant_override("separation", 4)
	mp_vb.add_child(mp_r1)
	_move_pad_btns["Q"] = _mk_movepad_btn("[Q] CHIÊU", 0, "virtual_q_tap")
	_move_pad_btns["W"] = _mk_movepad_btn("[W] ▲", KEY_W)
	_move_pad_btns["E"] = _mk_movepad_btn("[E] VÀO/RA", 0, "virtual_e_tap")
	mp_r1.add_child(_move_pad_btns["Q"])
	mp_r1.add_child(_move_pad_btns["W"])
	mp_r1.add_child(_move_pad_btns["E"])

	var mp_r2 := HBoxContainer.new()
	mp_r2.add_theme_constant_override("separation", 4)
	mp_vb.add_child(mp_r2)
	_move_pad_btns["A"] = _mk_movepad_btn("[A] ◀", KEY_A)
	_move_pad_btns["S"] = _mk_movepad_btn("[S] ▼", KEY_S)
	_move_pad_btns["D"] = _mk_movepad_btn("[D] ▶", KEY_D)
	mp_r2.add_child(_move_pad_btns["A"])
	mp_r2.add_child(_move_pad_btns["S"])
	mp_r2.add_child(_move_pad_btns["D"])

	var mp_r3 := HBoxContainer.new()
	mp_r3.add_theme_constant_override("separation", 4)
	mp_vb.add_child(mp_r3)
	_move_pad_btns["SHIFT"] = _mk_movepad_btn("SHIFT", KEY_SHIFT)
	_move_pad_btns["SPACE"] = _mk_movepad_btn("SPACE", KEY_SPACE, "virtual_space_tap")
	_move_pad_btns["CTRL"] = _mk_movepad_btn("CTRL", KEY_CTRL)
	mp_r3.add_child(_move_pad_btns["SHIFT"])
	mp_r3.add_child(_move_pad_btns["SPACE"])
	mp_r3.add_child(_move_pad_btns["CTRL"])

	# 5 & 6. Unified Bottom Sumi-Ink Tactical Combat Deck (Voice + Prompt + 7 Skill Cards with Detail Guides + Multi-Logo 2-Line Key Guide!)
	var bot_stack := VBoxContainer.new()
	_bot_stack = bot_stack
	bot_stack.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_stack.offset_top = -390
	bot_stack.offset_bottom = -10
	bot_stack.alignment = BoxContainer.ALIGNMENT_END
	bot_stack.add_theme_constant_override("separation", 7)
	bot_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_cache_root.add_child(bot_stack)

	_panel_voice = PanelContainer.new()
	_panel_voice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_voice.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, SPD_GOLD, 14, 8, 4, 4))
	_panel_voice.visible = false
	bot_stack.add_child(_panel_voice)
	var vc_hb := HBoxContainer.new()
	vc_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vc_hb.add_theme_constant_override("separation", 8)
	_panel_voice.add_child(vc_hb)
	vc_hb.add_child(_mk_logo_icon("spd_shield", 20, INK_IVORY, SPD_GOLD, false))
	_lbl_voice = _mk_label("", 15, INK_IVORY, false)
	_lbl_voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vc_hb.add_child(_lbl_voice)

	_panel_prompt = PanelContainer.new()
	_panel_prompt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_prompt.add_theme_stylebox_override("panel", _make_ink_panel(INK_PANEL, SPD_GOLD, SPD_GOLD, 16, 9, 4, 4))
	_panel_prompt.visible = false
	bot_stack.add_child(_panel_prompt)
	var pr_hb := HBoxContainer.new()
	pr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pr_hb.add_theme_constant_override("separation", 9)
	_panel_prompt.add_child(pr_hb)
	pr_hb.add_child(_mk_logo_icon("spd_shield", 22, INK_IVORY, SPD_GOLD, false))
	_lbl_prompt = _mk_label("[E] VÀO BUỒNG LÁI DEKABASE", 16, INK_IVORY, true)
	_lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pr_hb.add_child(_lbl_prompt)
	_btn_prompt_action = Button.new()
	_btn_prompt_action.text = "LÊN XE #01 [E]"
	_btn_prompt_action.focus_mode = Control.FOCUS_NONE
	_btn_prompt_action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_prompt_action.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	_btn_prompt_action.add_theme_font_size_override("font_size", 14)
	_btn_prompt_action.add_theme_color_override("font_color", INK_IVORY)
	_btn_prompt_action.add_theme_stylebox_override("normal", _make_ink_panel(Color(0.76, 0.10, 0.14, 0.96), SPD_GOLD, SPD_GOLD, 12, 5, 3, 2))
	_btn_prompt_action.add_theme_stylebox_override("hover", _make_ink_panel(Color(0.94, 0.16, 0.18, 1.0), Color(1.0, 0.95, 0.55), SPD_GOLD, 12, 5, 3, 2))
	_btn_prompt_action.add_theme_stylebox_override("pressed", _make_ink_panel(Color(0.54, 0.06, 0.08, 1.0), SPD_GOLD, SPD_GOLD, 12, 5, 3, 2))
	_btn_prompt_action.visible = false
	_btn_prompt_action.mouse_entered.connect(func(): _mark_hud_dirty(1))
	_btn_prompt_action.mouse_exited.connect(func(): _mark_hud_dirty(1))
	_btn_prompt_action.pressed.connect(func():
		if _prompt_action_id != "":
			qa_action_requested.emit(_prompt_action_id)
	)
	pr_hb.add_child(_btn_prompt_action)

	# Tier 0A: Collapsible Extra Special Moves Tray (+ CHIÊU ▴ — exposes 100% of Foot U/R/B/N/G/T/Z/Ctrl/C & Robo Shift+ moves on 1 click!)
	_panel_extra_skills = PanelContainer.new()
	_panel_extra_skills.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_extra_skills.add_theme_stylebox_override("panel", _make_ink_panel(INK_PANEL, INK_BD_SUB, INK_BD_SUB, 8, 5, 1, 6))
	_panel_extra_skills.visible = false
	bot_stack.add_child(_panel_extra_skills)
	_extra_skills_box = GridContainer.new()
	_extra_skills_box.columns = 6
	_extra_skills_box.add_theme_constant_override("h_separation", 4)
	_extra_skills_box.add_theme_constant_override("v_separation", 4)
	_panel_extra_skills.add_child(_extra_skills_box)

	# Tier 0B: Automatic 6-Floor HQ Interior Quick-Jump Bar (appears when walking inside HQ!)
	_panel_hq_quick_bar = PanelContainer.new()
	_panel_hq_quick_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel_hq_quick_bar.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, INK_BD_SUB, 8, 5, 1, 6))
	_panel_hq_quick_bar.visible = false
	bot_stack.add_child(_panel_hq_quick_bar)
	var hq_q_hb := HBoxContainer.new()
	hq_q_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hq_q_hb.add_theme_constant_override("separation", 4)
	_panel_hq_quick_bar.add_child(hq_q_hb)
	hq_q_hb.add_child(_mk_label("TẦNG HQ", 10, SPD_GOLD, true))
	for hqf in [
		["[0] HẦM B1 (5 XE)", "hq_floor_b1", SPD_STEEL],
		["[1] F1 SẢNH", "hq_floor_1", SPD_GOLD],
		["[2] F2 LÒ", "hq_floor_2", SPD_GOLD],
		["[3] F3 DEKAROOM", "hq_floor_3", SPD_GOLD],
		["[4] F4 KÍNH", "hq_floor_4", SPD_GOLD],
		["[5] F5 BUỒNG LÁI", "hq_floor_5", SPD_GOLD],
		["[E] TƯƠNG TÁC", "hq_interact", SPD_GOLD],
	]:
		hq_q_hb.add_child(_mk_dock_btn(hqf[0], hqf[1], hqf[2], true))

	# Tier 1: Interactive 7-Slot Sumi-Ink Tactical Skill Cards (LMB primary + RMB secondary Shift+ action!)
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

	# Tier 2: Crisp 1-Line Context Key Strip + Integrated [+ CHIÊU ▴] Toggle Chip!
	var p_ctrl := PanelContainer.new()
	_panel_ctrl = p_ctrl
	p_ctrl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p_ctrl.add_theme_stylebox_override("panel", _make_ink_panel(Color(0.035, 0.043, 0.059, 0.90), INK_BD_SUB, INK_BD_SUB, 12, 5, 1, 6))
	bot_stack.add_child(p_ctrl)
	_ctrl_left_emblem = null
	var ctrl_outer := HBoxContainer.new()
	ctrl_outer.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_outer.add_theme_constant_override("separation", 10)
	p_ctrl.add_child(ctrl_outer)
	var ctrl_vb := VBoxContainer.new()
	ctrl_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ctrl_vb.add_theme_constant_override("separation", 2)
	ctrl_outer.add_child(ctrl_vb)
	_rtl_controls_l1 = _mk_rich_keystrip(12)
	ctrl_vb.add_child(_rtl_controls_l1)
	_rtl_controls_l2 = _mk_rich_keystrip(12)
	_rtl_controls_l2.visible = false
	ctrl_vb.add_child(_rtl_controls_l2)
	_btn_extra_skills = _mk_dock_btn("CHIÊU PHỤ ▴", "", SPD_GOLD, true)
	_btn_extra_skills.custom_minimum_size = Vector2(0, 28)
	_btn_extra_skills.tooltip_text = "Mở/Đóng bảng lưới toàn bộ chiêu đặc biệt bấm trực tiếp bằng chuột (Full Burst · Dây Cáp · Đá 12.600T · Dậm · Roar · Húc Giáp · Judgement)"
	_btn_extra_skills.pressed.connect(_toggle_extra_skills_tray)
	ctrl_outer.add_child(_btn_extra_skills)

	# 7. Taste-Skill 2.6 Categorized Centered [F1] Full Command & QA Center (Top-Level Modal + Dark Scrim — 0 background clutter!)
	_qa_scrim = Control.new()
	_qa_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_qa_scrim.visible = false
	add_child(_qa_scrim)

	var qa_bg := ColorRect.new()
	qa_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	qa_bg.color = Color(0.012, 0.016, 0.026, 0.82)
	qa_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	qa_bg.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			set_qa_panel_open(false)
	)
	_qa_scrim.add_child(qa_bg)

	var qa_center := CenterContainer.new()
	qa_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	qa_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qa_scrim.add_child(qa_center)

	_panel_qa = PanelContainer.new()
	_panel_qa.custom_minimum_size = Vector2(1160, 0)
	_panel_qa.mouse_filter = Control.MOUSE_FILTER_STOP
	var qa_st := StyleBoxFlat.new()
	qa_st.bg_color = Color(0.035, 0.043, 0.059, 0.97)
	qa_st.border_color = INK_BD_SUB
	qa_st.set_border_width_all(1)
	qa_st.set_corner_radius_all(8)
	qa_st.content_margin_left = 0; qa_st.content_margin_right = 0; qa_st.content_margin_top = 0; qa_st.content_margin_bottom = 0
	qa_st.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	qa_st.shadow_size = 16
	qa_st.shadow_offset = Vector2(0, 6)
	_panel_qa.add_theme_stylebox_override("panel", qa_st)
	_panel_qa.visible = false
	qa_center.add_child(_panel_qa)

	var qa_outer := VBoxContainer.new()
	qa_outer.add_theme_constant_override("separation", 0)
	_panel_qa.add_child(qa_outer)
	var qa_top_acc := ColorRect.new()
	qa_top_acc.custom_minimum_size = Vector2(0, 2)
	qa_top_acc.color = SPD_GOLD
	qa_outer.add_child(qa_top_acc)

	var qa_pad := MarginContainer.new()
	qa_pad.add_theme_constant_override("margin_left", 20)
	qa_pad.add_theme_constant_override("margin_right", 20)
	qa_pad.add_theme_constant_override("margin_top", 14)
	qa_pad.add_theme_constant_override("margin_bottom", 14)
	qa_outer.add_child(qa_pad)

	var qa_vb := VBoxContainer.new()
	qa_vb.add_theme_constant_override("separation", 10)
	qa_pad.add_child(qa_vb)
	var qa_hdr := HBoxContainer.new()
	qa_hdr.add_theme_constant_override("separation", 10)
	qa_vb.add_child(qa_hdr)
	qa_hdr.add_child(_mk_logo_icon("spd_shield", 22, INK_IVORY, SPD_GOLD, false))
	var qa_t := _mk_label("TRUNG TÂM LỆNH ĐẦY ĐỦ & QA S.P.D. [F1]", 17, INK_IVORY, true)
	qa_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qa_hdr.add_child(qa_t)
	_lbl_qa_info = _mk_label("FPS: 60 | CLIP: -", 12, INK_SILVER, false)
	qa_hdr.add_child(_lbl_qa_info)
	var qa_x := _mk_dock_btn("ĐÓNG [F1]", "toggle_qa_panel", SPD_GOLD, false)
	qa_x.custom_minimum_size = Vector2(104, 32)
	qa_hdr.add_child(qa_x)

	var qa_sep := ColorRect.new()
	qa_sep.custom_minimum_size = Vector2(0, 1)
	qa_sep.color = INK_BD_SUB
	qa_vb.add_child(qa_sep)

	var qa_cats := [
		["ROBOT & ĐỘI 5 XE DEKAMACHINE", [
			["[1] Căn Cứ HQ 68M", "form_switch_0"],
			["[2] Pháo Đài Crawler", "form_switch_1"],
			["[3] DekaBase Robo 88M", "form_switch_2"],
			["[4] Dekaranger 45M", "pilot_dekaranger_45m"],
			["[5] Mở/Thu Kho 5 Xe", "toggle_5bay_hangar"],
			["[6] Lái Xe #01 Solo", "board_patstriker_01"],
			["[7] Bay #02 PatGyror", "pilot_patgyror_02"],
			["[Backspace] Hợp Thể / Tách 5X", "toggle_gattai_split"],
			["[Shift+4] AI Đồng Minh 45M", "toggle_dekaranger_ai"],
			["[Shift+5] AI 5 Xe Tự Chạy", "toggle_5squad_autodrive"],
			["[F5] Phim Biến Hình", "cinema_full_showcase"],
			["[P] Lên/Xuống Buồng Lái", "toggle_pilot"],
		]],
		["BUỒNG LÁI · ĐÈN · CAMERA", [
			["[B/Z] Đèn Đỏ Buồng Lái", "toggle_cockpit_red_light"],
			["Phím ] · Đèn Trần Sáng/Tối", "toggle_volcanic_dark"],
			["Phím \\ · Dạng Lái 1A / 2", "cycle_cockpit_form"],
			["Phím [ · 2A Đơn / 6 Trạm", "toggle_team_stations"],
			["[V] Góc Nhìn 1P / 3P", "toggle_cam"],
			["[C] Đổi 3 Góc Buồng Lái", "toggle_cockpit_cam"],
			["[Shift+V] Rung 6-DOF", "cycle_bridge_shake"],
			["[I] Đèn Còi Đội Overdrive", "toggle_police_overdrive"],
			["[E] Rời/Ngồi Ghế F5", "toggle_bridge_walk"],
			["[H] Đổ Bộ / Thu Hồi HQ", "airdrop_or_recall"],
			["AI Tháp Pháo Tự Động", "toggle_autoturret"],
			["[F4] Sổ Tay Toàn Bộ Phím", "toggle_controls_help"],
		]],
		["CHIẾN ĐẤU · NHIỆM VỤ · TUYỆT KỸ", [
			["[F2] Tập Phim 2 Pha", "mode_episode"],
			["[F3] Ep.13 1 vs 100", "mode_hyakunin"],
			["Chế Độ Hòa Bình", "peaceful_mode"],
			["Về Tự Do Sandbox", "mode_sandbox"],
			["[F7] Bật/Tắt Quái", "toggle_monsters"],
			["[F8] Bật/Tắt Boss 82M", "toggle_giant_boss"],
			["AI Boss 82M Phản Công", "toggle_boss_ai"],
			["[J] JUDGEMENT TIME!", "trigger_judgement"],
			["[Shift+R] EP.50 FULL BURST", "skill_mecha_full_burst"],
			["[Shift+Q] Dây Cáp Catch-Rope", "skill_mecha_catch_rope"],
			["Full 100% Giáp & NL", "fill_energy"],
			["[F10] Hồi Sinh Mục Tiêu", "respawn_dummies"],
		]],
		["THẾ GIỚI · DỊCH CHUYỂN · ÂM THANH", [
			["[F9] Hub Đổi Nhân Vật", "open_role_hub"],
			["[M] Bản Đồ 8 Khu Vực", "toggle_map"],
			["[F11] Megalo ↔ Neo 2099", "toggle_city_map"],
			["[L] Đổi Ngày/Hoàng Hôn/Đêm", "toggle_day_night"],
			["[Shift+L] Đổi Thời Tiết (Nắng/Ướt/Bão)", "cycle_weather"],
			["[Shift+N] Mặt Trời 24H", "toggle_auto_24h"],
			["Màu Phim 35mm Toei", "toggle_film_grade"],
			["Quang Học HDR 35mm (Halation)", "toggle_compositor_optics"],
			["Ống Kính 72mm Tele [Shift+C]", "toggle_telephoto_lens"],
			["[F6] Nhạc Nền OST Phim", "toggle_bgm"],
			["[Shift+0] Xuống Hầm B1 (5 Xe)", "teleport_b1"],
			["Về Cửa Chính HQ (F1)", "teleport_hq_door"],
			["Tới Sảnh Kính F4 Atrium (40m)", "teleport_f4"],
			["Tới Buồng Lái F5 (48m)", "teleport_f5"],
			["Tới Bãi Tập Alienizer", "teleport_arena"],
		]],
	]
	for cat in qa_cats:
		var sec_vb := VBoxContainer.new()
		sec_vb.add_theme_constant_override("separation", 5)
		qa_vb.add_child(sec_vb)
		sec_vb.add_child(_mk_label(str(cat[0]), 11, SPD_GOLD, true))
		var g4 := GridContainer.new()
		g4.columns = 4
		g4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g4.add_theme_constant_override("h_separation", 6)
		g4.add_theme_constant_override("v_separation", 5)
		sec_vb.add_child(g4)
		for item in cat[1]:
			var qa_aid: String = str(item[1])
			var b := _mk_dock_btn(str(item[0]), qa_aid, SPD_GOLD, false)
			b.custom_minimum_size = Vector2(0, 32)
			b.add_theme_font_size_override("font_size", 12)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if qa_aid.begins_with("form_switch_") or qa_aid.begins_with("pilot_") or qa_aid.begins_with("board_") or qa_aid.begins_with("teleport_") or qa_aid.begins_with("mode_") or qa_aid.begins_with("skill_") or qa_aid in ["toggle_gattai_split", "cinema_full_showcase", "toggle_pilot", "toggle_bridge_walk", "airdrop_or_recall", "toggle_controls_help", "peaceful_mode", "trigger_judgement", "open_role_hub", "toggle_map"]:
				b.pressed.connect(func(): set_qa_panel_open(false))
			g4.add_child(b)

	# 8. Full-Screen S.P.D. Complete Controls & Pro-Combat Encyclopedia Modal ([F4] Key!)
	_build_controls_help_modal()

	# 9. Full-Screen Interactive S.P.D. Megalo City Tactical Map ([M] Key!)
	tactical_map = SpdTacticalMap.new()
	tactical_map.teleport_requested.connect(func(did: String, wp: Vector3): map_teleport_requested.emit(did, wp))
	tactical_map.day_night_toggled.connect(func(): day_night_toggle_requested.emit())
	tactical_map.city_map_toggled.connect(func(): qa_action_requested.emit("toggle_city_map"))
	tactical_map.b1_vault_requested.connect(func(): qa_action_requested.emit("teleport_b1"))
	tactical_map.close_requested.connect(func(): set_tactical_map_open(false))
	add_child(tactical_map)

	# 9B. Full-Screen AAA S.P.D. Settings & Full Quick-Actions Modal ([ESC]!)
	settings_modal = SpdSettingsModal.new()
	settings_modal.setting_changed.connect(func(k: String, v: Variant): setting_changed.emit(k, v))
	settings_modal.preset_requested.connect(func(idx: int): settings_preset_requested.emit(idx))
	settings_modal.reset_defaults_requested.connect(func(): settings_reset_requested.emit())
	settings_modal.action_requested.connect(func(aid: String): qa_action_requested.emit(aid))
	settings_modal.close_requested.connect(func(): set_settings_open(false))
	add_child(settings_modal)

	# 9C. Optional 4Hz Live Performance Micro-Pill (bottom-right, 0 overlap with move pad, 0 allocs when disabled!)
	_panel_fps_pill = PanelContainer.new()
	_panel_fps_pill.anchor_left = 1.0; _panel_fps_pill.anchor_right = 1.0
	_panel_fps_pill.anchor_top = 1.0; _panel_fps_pill.anchor_bottom = 1.0
	_panel_fps_pill.offset_left = -256; _panel_fps_pill.offset_right = -18
	_panel_fps_pill.offset_top = -44; _panel_fps_pill.offset_bottom = -14
	_panel_fps_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_fps_pill.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, INK_BD_SUB, SPD_GOLD, 10, 4, 1, 5))
	_panel_fps_pill.visible = false
	add_child(_panel_fps_pill)
	_lbl_fps_pill = _mk_label("FPS: -- · --ms · --MB", 12, SPD_GOLD, true)
	_lbl_fps_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fps_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_fps_pill.add_child(_lbl_fps_pill)

	# 10. Crimson Visor Flash + Film Transformation Director Pill + Fade Curtain (hidden when alpha=0 -> 0 full-screen fillrate!)
	_ruby_flash_rect = ColorRect.new()
	_ruby_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ruby_flash_rect.color = Color(1.0, 0.12, 0.14, 0.0)
	_ruby_flash_rect.visible = false
	_ruby_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ruby_flash_rect)

	var tf_wrap := CenterContainer.new()
	tf_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tf_wrap.offset_bottom = -152
	tf_wrap.offset_top = -198
	tf_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_cache_root.add_child(tf_wrap)
	_panel_tf_bar = PanelContainer.new()
	_panel_tf_bar.add_theme_stylebox_override("panel", _make_ink_panel(INK_BG, SPD_GOLD, SPD_GOLD, 12, 7, 4, 4))
	_panel_tf_bar.visible = false
	tf_wrap.add_child(_panel_tf_bar)
	var tf_hb := HBoxContainer.new()
	tf_hb.add_theme_constant_override("separation", 8)
	_panel_tf_bar.add_child(tf_hb)
	tf_hb.add_child(_mk_logo_icon("dekabase_mecha", 20, INK_IVORY, SPD_GOLD, false))
	_lbl_tf_bar = _mk_label("BIẾN HÌNH CHUẨN PHIM", 13, SPD_GOLD, true)
	tf_hb.add_child(_lbl_tf_bar)
	for tf_item in [["[C] Đổi Góc", "tf_toggle_cam"], ["[V] 1×/2×", "tf_toggle_speed"], ["[Space] Bỏ Qua", "tf_skip"]]:
		tf_hb.add_child(_mk_dock_btn(tf_item[0], tf_item[1]))

	# 10B. Theatrical 2.35:1 Toei Sumi-Ink Widescreen Cinema Letterbox Bars
	_cinema_top_bar = PanelContainer.new()
	_cinema_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cinema_top_bar.offset_top = 0
	_cinema_top_bar.offset_bottom = 64
	_cinema_top_style = StyleBoxFlat.new()
	_cinema_top_style.bg_color = Color(0.020, 0.022, 0.028, 0.97)
	_cinema_top_style.border_color = SPD_GOLD
	_cinema_top_style.border_width_bottom = 2
	_cinema_top_style.content_margin_left = 18; _cinema_top_style.content_margin_right = 18
	_cinema_top_style.content_margin_top = 8; _cinema_top_style.content_margin_bottom = 6
	_cinema_top_bar.add_theme_stylebox_override("panel", _cinema_top_style)
	_cinema_top_bar.visible = false
	add_child(_cinema_top_bar)

	# 10C. Sleek 2.35:1 Action-Finisher Cinema Bars (strictly BEHIND HUD controls so radar/dock/top bar are NEVER clipped!)
	_action_bar_top = ColorRect.new()
	_action_bar_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_action_bar_top.color = Color(0.014, 0.016, 0.022, 0.92)
	_action_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_bar_top.visible = false
	add_child(_action_bar_top)
	move_child(_action_bar_top, 0)
	_action_bar_bot = ColorRect.new()
	_action_bar_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_action_bar_bot.color = Color(0.014, 0.016, 0.022, 0.92)
	_action_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_bar_bot.visible = false
	add_child(_action_bar_bot)
	move_child(_action_bar_bot, 0)

	var ct_vb := VBoxContainer.new()
	ct_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ct_vb.add_theme_constant_override("separation", 6)
	_cinema_top_bar.add_child(ct_vb)
	var ct_hb := HBoxContainer.new()
	ct_hb.add_theme_constant_override("separation", 12)
	ct_vb.add_child(ct_hb)
	ct_hb.add_child(_mk_logo_icon("spd_shield", 22, INK_IVORY, SPD_GOLD, false))
	var ct_tag := _mk_label("S.P.D. THEATRICAL  ·  TOEI FILM CUT", 12, SPD_GOLD, true)
	ct_hb.add_child(ct_tag)
	var ct_mid := HBoxContainer.new()
	ct_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ct_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	ct_mid.add_theme_constant_override("separation", 10)
	ct_hb.add_child(ct_mid)
	_lbl_cinema_title = _mk_label("CHOUKYODAI KIDOU!! DEKABASE", 17, SPD_GOLD, true)
	ct_mid.add_child(_lbl_cinema_title)
	ct_mid.add_child(_mk_label("—", 15, INK_MUTED, true))
	_lbl_cinema_sub = _mk_label("BIẾN HÌNH 3 HÌNH THÁI CHUẨN PHIM", 14, INK_IVORY, false)
	ct_mid.add_child(_lbl_cinema_sub)
	_lbl_cinema_slate = _mk_label("SHOT A1 · 2.35:1 · 30FPS", 12, INK_SILVER, true)
	ct_hb.add_child(_lbl_cinema_slate)
	ct_hb.add_child(_mk_logo_icon("dekabase_mecha", 22, INK_SILVER, SPD_GOLD, false))
	_cinema_prog_bar = _mk_bar(SPD_GOLD, Color(0.10, 0.11, 0.14), 8)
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
	_cinema_bot_bar.offset_top = -64
	_cinema_bot_bar.offset_bottom = 0
	var cb_st := StyleBoxFlat.new()
	cb_st.bg_color = Color(0.020, 0.022, 0.028, 0.97)
	cb_st.border_color = INK_BD_CRISP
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
	_cinema_tf_only_ctrls.clear()
	_lbl_cinema_status = _mk_label("> TOEI FILM", 12, SPD_GOLD, true)
	cb_hb.add_child(_lbl_cinema_status)
	var b_step_p := _mk_dock_btn("[,]-1F", "tf_step_prev")
	cb_hb.add_child(b_step_p); _cinema_tf_only_ctrls.append(b_step_p)
	_btn_tf_pause = _mk_dock_btn("[P] Tạm Dừng", "tf_toggle_pause")
	cb_hb.add_child(_btn_tf_pause); _cinema_tf_only_ctrls.append(_btn_tf_pause)
	var b_step_n := _mk_dock_btn("[.]+1F", "tf_step_next")
	cb_hb.add_child(b_step_n); _cinema_tf_only_ctrls.append(b_step_n)
	var b_rep := _mk_dock_btn("[R] Lại", "tf_replay")
	cb_hb.add_child(b_rep); _cinema_tf_only_ctrls.append(b_rep)
	_btn_tf_cam = _mk_dock_btn("[C] Đạo Diễn Toei", "tf_toggle_cam")
	cb_hb.add_child(_btn_tf_cam); _cinema_tf_only_ctrls.append(_btn_tf_cam)
	_btn_tf_spd = _mk_dock_btn("[V] 1× Chuẩn Phim", "tf_toggle_speed")
	cb_hb.add_child(_btn_tf_spd); _cinema_tf_only_ctrls.append(_btn_tf_spd)
	_btn_tf_clean = _mk_dock_btn("[H] Phim Thuần", "tf_clean_film")
	cb_hb.add_child(_btn_tf_clean)
	_btn_tf_skip = _mk_dock_btn("[Space] Bỏ Qua", "tf_skip")
	cb_hb.add_child(_btn_tf_skip)
	_lbl_cinema_orbit_hint = _mk_label("Kéo: Xoay 360° · Cuộn: Zoom · W/S: Cao", 12, INK_SILVER, true)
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

	# 1. Clean 64px Editorial Header Bar (1 single S.P.D. Crest, 1-line title, calm ghost utilities — zero icon soup!)
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_top = 0
	top_bar.offset_bottom = 64
	var top_st := StyleBoxFlat.new()
	top_st.bg_color = Color(0.028, 0.034, 0.048, 0.94)
	top_st.border_color = INK_BD_SUB
	top_st.border_width_left = 0; top_st.border_width_top = 0; top_st.border_width_right = 0; top_st.border_width_bottom = 1
	top_st.content_margin_left = 24; top_st.content_margin_right = 24
	top_st.content_margin_top = 10; top_st.content_margin_bottom = 10
	top_bar.add_theme_stylebox_override("panel", top_st)
	_panel_role_hub.add_child(top_bar)

	var top_layer := Control.new()
	top_layer.custom_minimum_size = Vector2(0, 40)
	top_layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_layer)

	var top_hb := HBoxContainer.new()
	top_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_hb.add_theme_constant_override("separation", 16)
	top_layer.add_child(top_hb)

	var left_brand := HBoxContainer.new()
	left_brand.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_brand.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left_brand.add_theme_constant_override("separation", 10)
	top_hb.add_child(left_brand)
	left_brand.add_child(_mk_logo_icon("spd_shield", 28, INK_IVORY, SPD_GOLD, false))
	var brand_lbl := _mk_label("S.P.D. EARTH BRANCH", 13, INK_SILVER, true)
	left_brand.add_child(brand_lbl)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_child(top_spacer)

	var hdr_title := _mk_label("DEKARANGER  ·  HUB XUẤT KÍCH", 19, INK_IVORY, true)
	hdr_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hdr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_layer.add_child(hdr_title)

	var util_hb := HBoxContainer.new()
	util_hb.alignment = BoxContainer.ALIGNMENT_END
	util_hb.size_flags_horizontal = Control.SIZE_SHRINK_END
	util_hb.add_theme_constant_override("separation", 5)
	top_hb.add_child(util_hb)

	_role_hub_btn_monsters = _mk_role_action_btn("[F7] QUÁI", "toggle_monsters", SPD_GOLD)
	_role_hub_btn_monsters.custom_minimum_size = Vector2(78, 34)
	_role_hub_btn_monsters.add_theme_font_size_override("font_size", 12)
	util_hb.add_child(_role_hub_btn_monsters)
	_role_hub_btn_boss = _mk_role_action_btn("[F8] BOSS", "toggle_boss", SPD_CRIMSON)
	_role_hub_btn_boss.custom_minimum_size = Vector2(80, 34)
	_role_hub_btn_boss.add_theme_font_size_override("font_size", 12)
	util_hb.add_child(_role_hub_btn_boss)
	_role_hub_btn_city = _mk_role_action_btn("[F11] MEGALO", "toggle_city", SPD_GOLD)
	_role_hub_btn_city.custom_minimum_size = Vector2(102, 34)
	_role_hub_btn_city.add_theme_font_size_override("font_size", 12)
	util_hb.add_child(_role_hub_btn_city)
	_role_hub_btn_light = _mk_role_action_btn("[L] NGÀY", "toggle_light", SPD_GOLD)
	_role_hub_btn_light.custom_minimum_size = Vector2(78, 34)
	_role_hub_btn_light.add_theme_font_size_override("font_size", 12)
	util_hb.add_child(_role_hub_btn_light)
	_role_hub_btn_ost = _mk_role_action_btn("[F6] OST", "toggle_bgm", SPD_GOLD)
	_role_hub_btn_ost.custom_minimum_size = Vector2(72, 34)
	_role_hub_btn_ost.add_theme_font_size_override("font_size", 12)
	util_hb.add_child(_role_hub_btn_ost)
	_role_hub_btn_help = _mk_role_action_btn("[F4] PHÍM", "open_help", SPD_GOLD)
	_role_hub_btn_help.custom_minimum_size = Vector2(78, 34)
	_role_hub_btn_help.add_theme_font_size_override("font_size", 12)
	util_hb.add_child(_role_hub_btn_help)
	_role_hub_btn_settings = _mk_role_action_btn("⚙ CÀI ĐẶT", "open_settings", SPD_GOLD)
	_role_hub_btn_settings.custom_minimum_size = Vector2(92, 34)
	_role_hub_btn_settings.add_theme_font_size_override("font_size", 12)
	util_hb.add_child(_role_hub_btn_settings)
	_role_hub_btn_back = _mk_role_action_btn("QUAY LẠI", "close_cancel", SPD_GOLD)
	_role_hub_btn_back.custom_minimum_size = Vector2(82, 34)
	_role_hub_btn_back.add_theme_font_size_override("font_size", 12)
	_role_hub_btn_back.visible = false
	util_hb.add_child(_role_hub_btn_back)

	# 2. Symmetric 388px Left & Right Hero Cards (1096px wide open center 3D hero showcase!)
	var left_wrap := VBoxContainer.new()
	left_wrap.anchor_left = 0.0; left_wrap.anchor_right = 0.0
	left_wrap.anchor_top = 0.0; left_wrap.anchor_bottom = 1.0
	left_wrap.offset_left = 24; left_wrap.offset_right = 412
	left_wrap.offset_top = 80; left_wrap.offset_bottom = -168
	left_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	left_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_role_hub.add_child(left_wrap)

	var card_dm := _mk_role_card(
		"dekamaster",
		"100",
		"DEKAMASTER #100",
		"Doggie Kruger · Chỉ Huy S.P.D. Trái Đất",
		SPD_GOLD,
		Color(0.05, 0.06, 0.08, 0.98),
		"D-Sword Vega · Phản Đạn Laze",
		[
			["KỸ NĂNG", "4 Chuỗi Liên Kiếm · Phản Trảm <=0.38s · Vega Impulse"],
			["QUYỀN HẠN", "Toàn quyền HQ 6 Tầng · Crawler · Robo 88.5M · 5 Xe 45M"],
		],
		[["Cận Chiến Kiếm", 98], ["Phản Đạn Laze", 96], ["Quyền Chỉ Huy", 100]],
		"[1] CHỌN DEKAMASTER"
	)
	card_dm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_wrap.add_child(card_dm)

	var right_wrap := VBoxContainer.new()
	right_wrap.anchor_left = 1.0; right_wrap.anchor_right = 1.0
	right_wrap.anchor_top = 0.0; right_wrap.anchor_bottom = 1.0
	right_wrap.offset_left = -412; right_wrap.offset_right = -24
	right_wrap.offset_top = 80; right_wrap.offset_bottom = -168
	right_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	right_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_role_hub.add_child(right_wrap)

	var card_dr := _mk_role_card(
		"dekared",
		"01",
		"DEKARED #01",
		"Banban Akaza · Đội Trưởng Đột Kích",
		SPD_CRIMSON,
		Color(0.05, 0.06, 0.08, 0.98),
		"Song Súng D-Magnum · Hybrid Magnum",
		[
			["KỸ NĂNG", "Akimbo 44m · Gun-Kata 360° · Đại Pháo Plasma"],
			["QUYỀN HẠN", "Toàn quyền HQ 6 Tầng · Crawler · Robo 88.5M · 5 Xe 45M"],
		],
		[["Hỏa Lực Tầm Xa", 98], ["Cơ Động Gun-Fu", 96], ["Quyền Chỉ Huy", 100]],
		"[2] CHỌN DEKARED"
	)
	card_dr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_wrap.add_child(card_dr)

	# 3. Streamlined 2-Row Bottom Launch Deck + Floating Borderless Camera Hint + ONE Solid-Gold Primary CTA!
	var bot_wrap := CenterContainer.new()
	bot_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_wrap.offset_top = -172
	bot_wrap.offset_bottom = -16
	bot_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_role_hub.add_child(bot_wrap)

	var bot_outer := VBoxContainer.new()
	bot_outer.alignment = BoxContainer.ALIGNMENT_END
	bot_outer.add_theme_constant_override("separation", 8)
	bot_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_wrap.add_child(bot_outer)

	# Matte obsidian backing pill for floating camera hint (>15:1 contrast over sunlit plaza AND night sky!)
	var hint_pill := PanelContainer.new()
	hint_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_st := StyleBoxFlat.new()
	hint_st.bg_color = Color(0.035, 0.043, 0.059, 0.88)
	hint_st.set_border_width_all(0)
	hint_st.set_corner_radius_all(4)
	hint_st.content_margin_left = 14; hint_st.content_margin_right = 14; hint_st.content_margin_top = 4; hint_st.content_margin_bottom = 4
	hint_pill.add_theme_stylebox_override("panel", hint_st)
	bot_outer.add_child(hint_pill)

	_lbl_role_selected_bar = _mk_label("Kéo chuột xoay 360° · Cuộn Zoom · [1 / 2] Đổi chiến binh · [F4] Xem Toàn Bộ Phím · [F11] Đổi Thành Phố · [Enter] Xuất kích", 12, INK_IVORY, false)
	_lbl_role_selected_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_pill.add_child(_lbl_role_selected_bar)

	var bot_panel := PanelContainer.new()
	bot_panel.add_theme_stylebox_override("panel", _make_ink_panel(Color(0.035, 0.043, 0.059, 0.94), INK_BD_SUB, INK_BD_SUB, 16, 12, 1, 8))
	bot_outer.add_child(bot_panel)

	var bot_vb := VBoxContainer.new()
	bot_vb.add_theme_constant_override("separation", 10)
	bot_panel.add_child(bot_vb)

	# Row 1: Two Borderless Segmented Control Rails (Spawn Location │ Game Mode — zero 12-box border clutter!)
	var cfg_hb := HBoxContainer.new()
	cfg_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	cfg_hb.add_theme_constant_override("separation", 12)
	bot_vb.add_child(cfg_hb)

	var spawn_rail := PanelContainer.new()
	var rail_st := StyleBoxFlat.new()
	rail_st.bg_color = Color(0.062, 0.074, 0.100, 0.94)
	rail_st.set_border_width_all(0)
	rail_st.set_corner_radius_all(5)
	rail_st.content_margin_left = 10; rail_st.content_margin_right = 8; rail_st.content_margin_top = 4; rail_st.content_margin_bottom = 4
	spawn_rail.add_theme_stylebox_override("panel", rail_st)
	cfg_hb.add_child(spawn_rail)

	_role_hub_spawn_row = HBoxContainer.new()
	_role_hub_spawn_row.add_theme_constant_override("separation", 3)
	spawn_rail.add_child(_role_hub_spawn_row)
	_role_hub_spawn_row.add_child(_mk_label("XUẤT KÍCH:", 11, SPD_GOLD, true))
	for sp_def in [
		["keep_pos", "Tại Chỗ"],
		["hub_plaza", "Quảng Trường"],
		["hq_f1", "Sảnh F1"],
		["hq_b1", "Hầm B1"],
		["hq_f5", "Cầu F5"],
		["arena", "Bãi Tập"],
		["patstriker_01", "Xe #01"],
		["patgyror_02", "Bay #02"],
		["squad_5x", "5 Xe"],
		["dekaranger_45m", "Robo 45M"],
		["mecha_crawler", "Crawler"],
		["mecha_robo", "Robo 88.5M"],
	]:
		var sid: String = sp_def[0]
		var sb := _mk_role_chip_btn(sp_def[1], func(): set_role_deploy_spawn(sid))
		_role_spawn_btns[sid] = sb
		_role_hub_spawn_row.add_child(sb)

	var mode_rail := PanelContainer.new()
	mode_rail.add_theme_stylebox_override("panel", rail_st)
	cfg_hb.add_child(mode_rail)
	var mode_hb := HBoxContainer.new()
	mode_hb.add_theme_constant_override("separation", 3)
	mode_rail.add_child(mode_hb)
	mode_hb.add_child(_mk_label("CHẾ ĐỘ:", 11, SPD_GOLD, true))
	for md_def in [
		["sandbox", "Tự Do"],
		["peaceful", "Hòa Bình"],
		["episode", "Tập Phim"],
		["hyakunin", "1v100"],
	]:
		var mid: String = md_def[0]
		var mb := _mk_role_chip_btn(md_def[1], func(): set_role_deploy_mode(mid))
		_role_mode_btns[mid] = mb
		mode_hb.add_child(mb)

	# Row 2: 6 Quiet Ghost Preview Buttons flanking ONE Solid-Gold Primary CTA!
	var bot_hb := HBoxContainer.new()
	bot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_hb.add_theme_constant_override("separation", 8)
	bot_vb.add_child(bot_hb)

	for act_left in [
		["[Q] Vũ Khí", "weapon"],
		["[G] Hô Danh", "rollcall"],
		["[F] 360°", "skill"],
	]:
		var ab := _mk_role_action_btn(act_left[0], act_left[1], SPD_GOLD)
		ab.custom_minimum_size = Vector2(118, 40)
		bot_hb.add_child(ab)

	_btn_role_deploy = Button.new()
	_btn_role_deploy.text = "▶  XUẤT KÍCH DEKAMASTER #100  [ENTER]"
	_btn_role_deploy.focus_mode = Control.FOCUS_NONE
	_btn_role_deploy.custom_minimum_size = Vector2(368, 44)
	_btn_role_deploy.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_role_deploy.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	_btn_role_deploy.add_theme_font_size_override("font_size", 15)
	_role_deploy_style = StyleBoxFlat.new()
	_role_deploy_style.bg_color = SPD_GOLD
	_role_deploy_style.set_border_width_all(0)
	_role_deploy_style.set_corner_radius_all(6)
	_role_deploy_style.content_margin_left = 20; _role_deploy_style.content_margin_right = 20
	_role_deploy_style.content_margin_top = 8; _role_deploy_style.content_margin_bottom = 8
	var dep_hov := _role_deploy_style.duplicate() as StyleBoxFlat
	dep_hov.bg_color = Color(1.0, 0.87, 0.40, 1.0)
	_btn_role_deploy.add_theme_stylebox_override("normal", _role_deploy_style)
	_btn_role_deploy.add_theme_stylebox_override("hover", dep_hov)
	_btn_role_deploy.add_theme_stylebox_override("pressed", dep_hov)
	_btn_role_deploy.add_theme_color_override("font_color", Color(0.03, 0.035, 0.045, 1.0))
	_btn_role_deploy.add_theme_color_override("font_hover_color", Color(0.03, 0.035, 0.045, 1.0))
	_btn_role_deploy.pressed.connect(func():
		role_deploy_configured.emit(_role_selected, _role_spawn_preset, _role_mode_preset)
		role_deploy_confirmed.emit(_role_selected)
	)
	bot_hb.add_child(_btn_role_deploy)

	for act_right in [
		["[J] Judgement", "judgement"],
		["[X] Tuyệt Kỹ", "ultimate"],
	]:
		var ab2 := _mk_role_action_btn(act_right[0], act_right[1], SPD_GOLD)
		ab2.custom_minimum_size = Vector2(126, 40)
		bot_hb.add_child(ab2)

	_role_hub_btn_orbit = _mk_role_action_btn("[R] Xoay 360°", "orbit_toggle", SPD_GOLD)
	_role_hub_btn_orbit.custom_minimum_size = Vector2(126, 40)
	bot_hb.add_child(_role_hub_btn_orbit)

	set_role_deploy_spawn("hub_plaza")
	set_role_deploy_mode("sandbox")
	set_role_hub_selection("dekamaster")


func _mk_role_action_btn(txt: String, action_id: String, accent: Color = SPD_GOLD) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 38)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	b.add_theme_font_size_override("font_size", 13)
	_style_dock_btn(b, false, accent)
	b.pressed.connect(func(): role_hub_action_requested.emit(action_id))
	return b


func _mk_role_chip_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 32)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	b.add_theme_font_size_override("font_size", 12)
	_style_seg_btn(b, false)
	b.pressed.connect(cb)
	return b


func set_role_deploy_spawn(spawn_id: String) -> void:
	_role_spawn_preset = spawn_id
	for k in _role_spawn_btns.keys():
		var b: Button = _role_spawn_btns[k]
		_style_seg_btn(b, str(k) == _role_spawn_preset)


func set_role_deploy_mode(mode_id: String) -> void:
	_role_mode_preset = mode_id
	for k in _role_mode_btns.keys():
		var b: Button = _role_mode_btns[k]
		_style_seg_btn(b, str(k) == _role_mode_preset)


func get_role_deploy_spawn() -> String:
	return _role_spawn_preset


func get_role_deploy_mode() -> String:
	return _role_mode_preset


func update_role_hub_toolbar(light_short: String, bgm_on: bool, auto_orbit: bool, neo_city_on: bool = false, monsters_on: bool = true, boss_on: bool = true) -> void:
	if _role_hub_btn_monsters != null:
		_role_hub_btn_monsters.text = "[F7] QUÁI" if monsters_on else "[F7] QUÁI:0"
		_style_dock_btn(_role_hub_btn_monsters, monsters_on, SPD_GOLD)
	if _role_hub_btn_boss != null:
		_role_hub_btn_boss.text = "[F8] BOSS" if boss_on else "[F8] BOSS:0"
		_style_dock_btn(_role_hub_btn_boss, boss_on, SPD_CRIMSON)
	if _role_hub_btn_city != null:
		_role_hub_btn_city.text = "[F11] NEO 2099" if neo_city_on else "[F11] MEGALO"
		_style_dock_btn(_role_hub_btn_city, neo_city_on, SPD_GOLD)
	if _role_hub_btn_light != null:
		_role_hub_btn_light.text = "[L] %s" % light_short
		_style_dock_btn(_role_hub_btn_light, false)
	if _role_hub_btn_ost != null:
		_role_hub_btn_ost.text = "[F6] OST" if bgm_on else "[F6] OST:0"
		_style_dock_btn(_role_hub_btn_ost, false)
	if _role_hub_btn_orbit != null:
		_role_hub_btn_orbit.text = "● [R] Xoay: BẬT" if auto_orbit else "[R] Xoay 360°"
		_style_dock_btn(_role_hub_btn_orbit, false)
		if auto_orbit:
			_role_hub_btn_orbit.add_theme_color_override("font_color", SPD_GOLD)


func _mk_role_card(role_id: String, badge_num: String, hero_name: String, subtitle: String, accent: Color, crest_bg: Color, weapon_desc: String, traits: Array, stats: Array, footer_hint: String) -> PanelContainer:
	## Taste-Skill 2.6 Crisp Asymmetric Hero Dossier Card (zero nested inner boxes, 3 scannable traits, calm outline selection!)
	var card := PanelContainer.new()
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var st := _make_ink_panel(INK_BG, INK_BD_SUB, INK_BD_SUB, 16, 14, 1, 8)
	card.add_theme_stylebox_override("panel", st)
	_role_card_styles[role_id] = {"style": st, "accent": accent}

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	# Header: Clean S.P.D. Crest + Hero Title + Subtle Selected Indicator
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr)

	var crest := SpdBadgeCrest.new()
	crest.custom_minimum_size = Vector2(54, 54)
	crest.badge_text = badge_num
	crest.crest_kind = role_id
	crest.accent_col = accent
	crest.bg_tint = crest_bg
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(crest)

	var nh_vb := VBoxContainer.new()
	nh_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nh_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	nh_vb.add_theme_constant_override("separation", 3)
	nh_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(nh_vb)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nh_vb.add_child(name_row)

	var lbl_n := _mk_label(hero_name, 18, INK_IVORY, true)
	lbl_n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(lbl_n)

	var tag_lbl := _mk_label("★ ĐANG CHỌN", 11, SPD_GOLD, true)
	_role_card_tags[role_id] = tag_lbl
	name_row.add_child(tag_lbl)

	var sub_l := _mk_label(subtitle, 12, INK_SILVER, false)
	nh_vb.add_child(sub_l)

	var sep1 := ColorRect.new()
	sep1.custom_minimum_size = Vector2(0, 1)
	sep1.color = INK_BD_SUB
	sep1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep1)

	# 3 Scannable Key-Value Spec Rows (replaces dense 4-paragraph wall + redundant FULL QUYỀN nested box!)
	var spec_vb := VBoxContainer.new()
	spec_vb.add_theme_constant_override("separation", 8)
	spec_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(spec_vb)

	var w_block := VBoxContainer.new()
	w_block.add_theme_constant_override("separation", 2)
	w_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_block.add_child(_mk_label("VŨ KHÍ CHÍNH", 11, INK_SILVER, true))
	w_block.add_child(_mk_label(weapon_desc, 13, SPD_GOLD, true, true))
	spec_vb.add_child(w_block)

	for tr_item in traits:
		var t_block := VBoxContainer.new()
		t_block.add_theme_constant_override("separation", 2)
		t_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_block.add_child(_mk_label(str(tr_item[0]), 11, INK_SILVER, true))
		t_block.add_child(_mk_label(str(tr_item[1]), 12, INK_IVORY, false, true))
		spec_vb.add_child(t_block)

	var sep2 := ColorRect.new()
	sep2.custom_minimum_size = Vector2(0, 1)
	sep2.color = INK_BD_SUB
	sep2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep2)

	# Sleek Monochrome Gold Stat Bars (6px tall, crisp tabular values!)
	var st_vb := VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 6)
	st_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(st_vb)
	for s_item in stats:
		var shb := HBoxContainer.new()
		shb.add_theme_constant_override("separation", 8)
		shb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st_vb.add_child(shb)
		var sl := _mk_label(str(s_item[0]), 12, INK_SILVER, false)
		sl.custom_minimum_size = Vector2(126, 0)
		shb.add_child(sl)
		var sb := _mk_bar(SPD_GOLD, Color(0.11, 0.13, 0.17, 0.96), 7)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sb.custom_minimum_size = Vector2(100, 7)
		sb.max_value = 100.0
		sb.value = float(s_item[1])
		sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shb.add_child(sb)
		var sv := _mk_label("%d" % int(s_item[1]), 12, INK_IVORY, true)
		sv.custom_minimum_size = Vector2(28, 0)
		sv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		shb.add_child(sv)

	# Calm Secondary Selection Button (never competes with the single solid-gold Primary CTA at bottom center!)
	var sel_btn := Button.new()
	sel_btn.text = footer_hint
	sel_btn.custom_minimum_size = Vector2(0, 38)
	sel_btn.focus_mode = Control.FOCUS_NONE
	sel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sel_btn.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
	sel_btn.add_theme_font_size_override("font_size", 13)
	_style_dock_btn(sel_btn, false, SPD_GOLD)
	sel_btn.pressed.connect(func():
		if _role_selected == role_id:
			role_deploy_configured.emit(role_id, _role_spawn_preset, _role_mode_preset)
			role_deploy_confirmed.emit(role_id)
		else:
			set_role_hub_selection(role_id)
			role_preview_selected.emit(role_id)
	)
	vb.add_child(sel_btn)
	_role_card_btns[role_id] = {"btn": sel_btn, "hint": footer_hint, "accent": SPD_GOLD}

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
		var sel: bool = (str(rid) == _role_selected)
		st.bg_color = Color(0.052, 0.060, 0.080, 0.96) if sel else Color(0.028, 0.034, 0.048, 0.88)
		st.border_color = SPD_GOLD if sel else INK_BD_SUB
		st.set_border_width_all(1)
		if _role_card_tags.has(rid):
			var tl: Label = _role_card_tags[rid]
			tl.visible = sel
		if _role_card_btns.has(rid):
			var binfo: Dictionary = _role_card_btns[rid]
			var sbtn: Button = binfo["btn"]
			sbtn.text = ("✓ ĐANG CHỌN · [ENTER] VÀO GAME" if sel else str(binfo["hint"]))
			_style_dock_btn(sbtn, sel, SPD_GOLD)
	if _lbl_role_selected_bar != null:
		var h_lbl := "DEKARED #01 (Banban Akaza)" if _role_selected == "dekared" else "DEKAMASTER #100 (Doggie Kruger)"
		_lbl_role_selected_bar.text = "%s  ·  Kéo chuột xoay 360°  ·  Cuộn Zoom  ·  [1 / 2] Đổi chiến binh" % h_lbl
	if _btn_role_deploy != null:
		var cta := "ĐỔI SANG" if _role_hub_midgame else "XUẤT KÍCH"
		_btn_role_deploy.text = "▶  %s %s  [ENTER]" % [cta, "DEKARED #01" if _role_selected == "dekared" else "DEKAMASTER #100"]


func _sync_modal_visibility() -> void:
	if _gameplay_hud_root == null:
		return
	var modal_open := is_role_hub_open() or is_tactical_map_open() or is_controls_help_open() or is_settings_open() or is_qa_panel_open()
	if modal_open and _ops_drawer_open:
		_close_ops_drawer_silent()
	if modal_open and _fleet_bar_pinned:
		_close_fleet_bar_silent()
	if modal_open and _extra_skills_open:
		_extra_skills_open = false
		if _panel_extra_skills != null:
			_panel_extra_skills.visible = false
		if _btn_extra_skills != null:
			_btn_extra_skills.text = "CHIÊU PHỤ ▴"
			_style_seg_btn(_btn_extra_skills, false)
	if modal_open:
		clear_virtual_keys()
	_gameplay_hud_root.visible = not modal_open
	if _panel_fps_pill != null:
		_panel_fps_pill.visible = _fps_pill_enabled and not is_settings_open() and not is_qa_panel_open() and not _cinema_mode_active
	if not modal_open:
		_mark_hud_dirty(2)
	elif _hud_cache_vp != null:
		_hud_cache_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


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
	_mark_hud_dirty(2)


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
		if is_settings_open():
			settings_modal.visible = false
		if is_qa_panel_open():
			_qa_scrim.visible = false
			_panel_qa.visible = false
	else:
		if is_controls_help_open():
			_panel_help_modal.visible = false
		if is_settings_open():
			settings_modal.visible = false
		if is_qa_panel_open():
			_qa_scrim.visible = false
			_panel_qa.visible = false
	if selected_role != "":
		set_role_hub_selection(selected_role)
	if _panel_role_hub != null:
		_panel_role_hub.visible = open
	_sync_modal_visibility()


func is_role_hub_open() -> bool:
	return _panel_role_hub != null and _panel_role_hub.visible


func _build_controls_help_modal() -> void:
	## Taste-Skill 2.6 Balanced 1280x740 Centered Editorial Reference Modal (ZERO 556px dead void, ZERO 3-level box nesting!)
	_panel_help_modal = Control.new()
	_panel_help_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_help_modal.visible = false
	add_child(_panel_help_modal)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.012, 0.015, 0.022, 0.84)
	_panel_help_modal.add_child(bg)

	var center_host := CenterContainer.new()
	center_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_help_modal.add_child(center_host)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1380, 0)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var f_st := StyleBoxFlat.new()
	f_st.bg_color = Color(0.035, 0.043, 0.059, 0.97)
	f_st.border_color = INK_BD_SUB
	f_st.set_border_width_all(1)
	f_st.set_corner_radius_all(8)
	f_st.content_margin_left = 0; f_st.content_margin_right = 0; f_st.content_margin_top = 0; f_st.content_margin_bottom = 0
	f_st.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	f_st.shadow_size = 16
	f_st.shadow_offset = Vector2(0, 6)
	frame.add_theme_stylebox_override("panel", f_st)
	center_host.add_child(frame)

	var frame_outer := VBoxContainer.new()
	frame_outer.add_theme_constant_override("separation", 0)
	frame.add_child(frame_outer)

	var gold_top := ColorRect.new()
	gold_top.custom_minimum_size = Vector2(0, 2)
	gold_top.color = SPD_GOLD
	frame_outer.add_child(gold_top)

	var inner_pad := MarginContainer.new()
	inner_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner_pad.add_theme_constant_override("margin_left", 28)
	inner_pad.add_theme_constant_override("margin_right", 28)
	inner_pad.add_theme_constant_override("margin_top", 20)
	inner_pad.add_theme_constant_override("margin_bottom", 20)
	frame_outer.add_child(inner_pad)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 14)
	inner_pad.add_child(root_vb)

	# Clean Editorial Header (1 single S.P.D. Shield + Title + Quiet Close Button)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr)
	hdr.add_child(_mk_logo_icon("spd_shield", 26, INK_IVORY, SPD_GOLD, false))
	var h_title := _mk_label("SỔ TAY PHÍM & CHIÊU THỨC S.P.D.", 20, INK_IVORY, true)
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(h_title)
	var btn_close := _mk_dock_btn("ĐÓNG [F4 / ESC]", "toggle_controls_help", SPD_GOLD, false)
	btn_close.custom_minimum_size = Vector2(140, 34)
	hdr.add_child(btn_close)

	# Borderless Underline Tab Bar (01..05 — zero bordered button clutter!)
	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 4)
	root_vb.add_child(tab_bar)
	var tab_defs := [
		["overview", "01 · TỔNG QUAN"],
		["dekamaster", "02 · #100 DEKAMASTER"],
		["dekared", "03 · #01 DEKARED"],
		["dekabase", "04 · DEKABASE 88.5M"],
		["dekaranger", "05 · 45M · BAY #02 · HQ"],
	]
	_help_tab_btns.clear()
	for td in tab_defs:
		var tid: String = td[0]
		var tb := Button.new()
		tb.text = td[1]
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 38)
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tb.add_theme_font_override("font", GlbLoaderUtil.get_font(true))
		tb.add_theme_font_size_override("font_size", 13)
		_style_underline_tab(tb, false)
		tb.pressed.connect(func(): _set_help_tab(tid))
		tab_bar.add_child(tb)
		_help_tab_btns[tid] = tb

	# Scroll-safe Auto-Fit 2-Column Editorial Content Host (0% dead void on 1080p AND 0% clipping on 720p!)
	_help_scroll = ScrollContainer.new()
	_help_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_help_scroll.custom_minimum_size = Vector2(0, 0)
	_help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(_help_scroll)

	_help_content_box = VBoxContainer.new()
	_help_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_content_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_help_content_box.add_theme_constant_override("separation", 14)
	_help_content_box.minimum_size_changed.connect(_fit_help_scroll_height)
	_help_scroll.add_child(_help_content_box)

	_set_help_tab("overview")


func _fit_help_scroll_height() -> void:
	if _help_scroll == null or _help_content_box == null:
		return
	var vp_h := 1080.0
	var vp := get_viewport()
	if vp != null:
		vp_h = vp.get_visible_rect().size.y
	var max_h := clampf(vp_h - 180.0, 320.0, 820.0)
	var content_h := _help_content_box.get_combined_minimum_size().y + 18.0
	var target_h := clampf(content_h, 240.0, max_h)
	if absf(_help_scroll.custom_minimum_size.y - target_h) > 1.0:
		_help_scroll.custom_minimum_size.y = target_h


func _add_help_row(parent_vb: VBoxContainer, key_txt: String, desc_txt: String, add_divider: bool = true) -> void:
	## Flat Borderless Keycap Chip (#171C26, 0px border) + High-Contrast Description + Subtle Hairline Divider
	var row_vb := VBoxContainer.new()
	row_vb.add_theme_constant_override("separation", 6)
	parent_vb.add_child(row_vb)

	var rhb := HBoxContainer.new()
	rhb.add_theme_constant_override("separation", 14)
	row_vb.add_child(rhb)

	var kp := PanelContainer.new()
	kp.custom_minimum_size = Vector2(158, 0)
	kp.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var kst := StyleBoxFlat.new()
	kst.bg_color = INK_KEYCAP
	kst.set_border_width_all(0)
	kst.set_corner_radius_all(4)
	kst.content_margin_left = 10; kst.content_margin_right = 10; kst.content_margin_top = 4; kst.content_margin_bottom = 4
	kp.add_theme_stylebox_override("panel", kst)
	rhb.add_child(kp)
	var kl := _mk_label(key_txt, 13, SPD_GOLD, true)
	kp.add_child(kl)

	var dl := _mk_label(desc_txt, 14, INK_IVORY, false, true)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rhb.add_child(dl)

	if add_divider:
		var div := ColorRect.new()
		div.custom_minimum_size = Vector2(0, 1)
		div.color = Color(1.0, 1.0, 1.0, 0.06)
		row_vb.add_child(div)


func _add_help_section_card(parent: Control, title_txt: String, _icon_kind: String, rows: Array) -> void:
	## Taste-Skill Borderless Typographic Section (uppercase gold eyebrow + 1px hairline + clean rows — ZERO box-in-box!)
	var cvb := VBoxContainer.new()
	cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cvb.add_theme_constant_override("separation", 8)
	parent.add_child(cvb)
	cvb.add_child(_mk_label(title_txt, 11, SPD_GOLD, true))
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = INK_BD_SUB
	cvb.add_child(sep)
	for i in rows.size():
		_add_help_row(cvb, rows[i][0], rows[i][1], i < rows.size() - 1)


func _add_help_tip_callout(parent: Control, title_txt: String, bullets: Array) -> void:
	## Quiet Level-2 Tactical Callout inside Right Column (pulls stranded bottom tip cleanly into 2-column rhythm!)
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.058, 0.070, 0.098, 0.92)
	st.border_color = INK_BD_SUB
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.content_margin_left = 14; st.content_margin_right = 14; st.content_margin_top = 12; st.content_margin_bottom = 12
	box.add_theme_stylebox_override("panel", st)
	parent.add_child(box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	box.add_child(vb)
	vb.add_child(_mk_label(title_txt, 11, SPD_GOLD, true))
	for b in bullets:
		vb.add_child(_mk_label("·  %s" % str(b), 13, INK_SILVER, false, true))


func _set_help_tab(tab_id: String) -> void:
	_help_active_tab = tab_id
	for k in _help_tab_btns.keys():
		_style_underline_tab(_help_tab_btns[k] as Button, str(k) == tab_id)
	if _help_content_box == null:
		return
	for ch in _help_content_box.get_children():
		_help_content_box.remove_child(ch)
		ch.queue_free()

	if tab_id == "overview":
		_add_help_tip_callout(_help_content_box, "CÁCH ĐỌC PHÍM TẮT · ĐỌC 1 LẦN LÀ NHỚ", [
			"[Shift+5] nghĩa là: GIỮ phím Shift (phím dài ở mép trái/phải bàn phím) rồi bấm 5 — KHÔNG phải phím chữ S.",
			"[E / 0] = bấm E HOẶC 0 đều được · [WASD+Shift] = vừa đi vừa giữ Shift để chạy · [Giữ Alt] = nhấn giữ, thả ra là thôi.",
			"[LMB] Chuột trái · [RMB] Chuột phải · [MMB] Bấm con lăn · [Backspace] Phím xóa lùi · [Esc / Tab] Thả chuột để bấm nút.",
		])
	else:
		_add_help_tip_callout(_help_content_box, "CÁCH ĐỌC PHÍM TẮT · ĐỌC 1 LẦN LÀ NHỚ", [
			"[Shift+phím] = GIỮ Shift (mép trái/phải) rồi bấm phím (KHÔNG phải chữ S) · [Backspace] = Phím xóa lùi · [Esc / Tab] = Thả chuột bấm nút.",
			"[LMB] = Chuột trái · [RMB] = Chuột phải · [MMB] = Bấm con lăn · [Giữ Alt] = Nhấn giữ để xoay camera 360°.",
		])

	var col_hb := HBoxContainer.new()
	col_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_hb.add_theme_constant_override("separation", 28)
	_help_content_box.add_child(col_hb)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 18)
	col_hb.add_child(left_col)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 18)
	col_hb.add_child(right_col)

	if tab_id == "overview":
		left_col.size_flags_stretch_ratio = 1.0
		right_col.size_flags_stretch_ratio = 1.0
		_add_help_section_card(left_col, "CHIẾN BINH BỘ CHIẾN · #100 DEKAMASTER & #01 DEKARED", "helm_100", [
			["W A S D · Shift", "Đi bộ · Giữ Shift chạy tốc độ cao"],
			["Space · Space+LMB", "Nhảy vượt cầu thang HQ · Đòn Không Kích (Air Breaker / Drop-Shot)"],
			["Q · LMB · RMB", "[Q] Rút/Tra vũ khí · [LMB] Chuỗi đòn · [RMB] Chắn & Phản Laze ≤0.38s"],
			["F · U / R / B / N", "[F] Chiêu Xoáy 360° · [U/R/B/N] 4 Tuyệt Kỹ Kiếm Pháp / Gun-Fu"],
			["K · J · X · G", "[K] Face On (+HP/+Tốc) · [J] Phán Xét 2× · [X] Tuyệt Kỹ · [G] Hô Danh"],
			["Alt · Ctrl · C · Z", "[Giữ Alt] Cam 360° · [Ctrl] Lướt Tàn Ảnh · [C] Né · [Z/MMB] Khóa mục tiêu"],
		])
		_add_help_tip_callout(left_col, "CHUỖI CHIẾN ĐẤU CƠ BẢN", [
			"Bộ chiến: [Q] Rút vũ khí → [LMB] Liên hoàn 4 đòn → [F] Xoáy 360° → [X] Tuyệt kỹ.",
			"Chuyển nhanh: Bấm [P] vào thẳng Buồng Lái DekaBase hoặc [6 / 7] lên máy bay & xe #01.",
			"Thả chuột: Bấm [Esc] hoặc [Tab] bất kỳ lúc nào để bấm trực tiếp thẻ kỹ năng & [MỞ RỘNG ▾].",
		])
		_add_help_section_card(right_col, "SIÊU ROBOT DEKABASE 88.5M · ĐỘI 5 XE 45M · BUỒNG LÁI & ĐÈN", "dekabase_mecha", [
			["1 · 2 · 3 · 4 · 5", "[1] HQ 68m · [2] Crawler 82m · [3] Robo 88.5m · [4] Robo 45m · [5] Kho 5 Xe"],
			["6 · 7 · C · E / P", "[6] Bay #02 · [7] Xe #01 · [C] Hợp Thể 45M / 3 Góc · [E] Tương Tác · [P] Buồng Lái"],
			["B / Z · Phím ] · I", "[B/Z] Đèn Đỏ Báo Động Buồng Lái 2 Robot · Phím ngoặc vuông phải: Đèn Sáng ↔ Tối · [I] Đèn Còi Đội"],
			["Phím [ · Phím \\ · V · Shift+V", "Phím ngoặc vuông trái: 2A Đơn ↔ 6 Trạm · Phím gạch chéo ngược: 2 Dạng Buồng Lái · [V] 1P/3P · [Shift+V] Rung"],
			["0 · Shift+0 · F5", "[0] Gọi/Chọn B1 Thang Máy · [Shift+0] Tới nhanh Hầm B1 · [F5] Phim Biến Hình 2.35:1"],
			["F2 · F3 · F7 · F8", "[F2] Tập Phim · [F3] 1 vs 100 · [F7] Quái · [F8] Boss 82m · [F1] Tất Cả Lệnh"],
			["M · F11 · L · F6 · F9", "[M] Bản Đồ · [F11] Megalo ↔ Neo City · [L] Ngày/Đêm · [F6] Nhạc · [F9] Đổi Vai"],
			["Esc / Tab · Scroll", "Thả / khóa chuột bấm thanh nút trên cùng, thẻ kỹ năng & [MỞ RỘNG ▾] · Cuộn Zoom 3P"],
		])
		_add_help_tip_callout(right_col, "MẸO CHIẾN THUẬT S.P.D.", [
			"Canh [RMB] ≤0.38s kích hoạt PHẢN TRẢM (#100) / XẠ KÍCH PHẢN ĐÒN (#01).",
			"Giữ [Shift] ≤0.48s lúc Boss bắn = Chắn Hoàn Hảo (0 DMG +25% Charge).",
			"[J] Phán Xét GUILTY lập tức cho 2× Sát Thương + đầy 100% thanh Gauge.",
		])
	elif tab_id == "dekamaster":
		left_col.size_flags_stretch_ratio = 1.45
		right_col.size_flags_stretch_ratio = 1.0
		_add_help_section_card(left_col, "#100 DEKAMASTER (DOGGIE KRUGER) · KIẾM PHÁP D-SWORD VEGA", "helm_100", [
			["W A S D · Shift", "Đi bộ · Giữ Shift chạy nhanh · [Space] Nhảy vượt cầu thang HQ"],
			["Q", "Rút / Tra kiếm D-Sword Vega (Chuyển Tay Không ↔ Kiếm Pháp)"],
			["LMB", "Tay không: Quyền cước 3 đòn · Kiếm: 4 chuỗi liên kiếm Vega → Xuyên Tâm"],
			["Space + LMB", "Air Helm Breaker — Chém bổ sấm sét từ không trung xuống mặt đất"],
			["RMB (Giữ)", "Thủ kiếm chắn & phản tia laze (canh ≤ 0.38s = PHẢN TRẢM TỨC THÌ!)"],
			["F / U / R / B / N", "[F] Xoáy 360° · [U] Rút nhanh · [R] Chém hất · [B] Chém lùi · [N] Chém chéo X"],
			["K · J · X", "[K] Face On (+320 HP, +22% tốc) · [J] Phán Xét 2× · [X] VEGA IMPULSE"],
			["Z/MMB · Ctrl · C · Alt", "[Z / MMB] Khóa mục tiêu 32m · [Ctrl] Lướt Tàn Ảnh · [C] Né · [Giữ Alt] Cam 360°"],
			["G · T · H · E · P", "[G] Hô Danh (+35% Gauge) · [T] Gọi lệnh đội · [H] Về cửa HQ · [E] Cửa/Thang · [P] Vào Buồng Lái"],
		])
		_add_help_section_card(right_col, "CHUỖI CHIẾN THUẬT & NẠP VEGA GAUGE", "spd_shield", [
			["Phản Trảm ≤ 0.38s", "Giữ [RMB] đúng lúc tia laze chạm tới để phản nguyên sát thương & +22% Gauge."],
			["Combo Sát Thương", "[J] Judgement (2× DMG) → [K] Face On → [X] VEGA IMPULSE → [F] Xoáy 360°."],
			["Điều Động Mecha", "Bấm [P] vào thẳng Buồng Lái DekaBase hoặc [1–5] chuyển 3 Dạng & Đội 5 Xe."],
		])
		_add_help_tip_callout(right_col, "MẸO CHỈ HUY #100", [
			"Rút kiếm [Q] trước khi vào góc hẹp trong HQ để đón đòn phục kích của Alienizer.",
			"Bấm [F9] bất kỳ lúc nào để mở Hub Đổi Vai (#100 DekaMaster ↔ #01 DekaRed) hoặc đổi điểm xuất kích.",
		])
	elif tab_id == "dekared":
		left_col.size_flags_stretch_ratio = 1.45
		right_col.size_flags_stretch_ratio = 1.0
		_add_help_section_card(left_col, "#01 DEKARED (BANBAN AKAZA) · SONG SÚNG D-MAGNUM JUUKUNDOU", "helm_01", [
			["W A S D · Shift", "Đi bộ · Giữ Shift chạy bứt tốc (phanh trượt gót) · [Space] Nhảy cao"],
			["Q", "Rút / Xoay thu Song Súng D-Magnum 01 & 02 (Tay Không ↔ Akimbo)"],
			["LMB", "Tay không: Juukundou 3 đòn · Súng: Xả loạt Song Súng Akimbo 3 Phát 44m"],
			["Space + LMB", "Air Drop-Shot — Nhảy bắn song súng không trung & đáp đất chấn động"],
			["RMB (Giữ)", "Ngắm chặn & phản tia laze (Canh <=0.38s = XẠ KÍCH PHẢN ĐÒN!)"],
			["F / U / R / B / N", "[F] Gun-Kata 360° · [U] Quick-Draw · [R] Burst · [B] Back-Spin · [N] Cross-Fire"],
			["K · J · X", "[K] Face On (+320 HP, +22% tốc) · [J] Judgement 2× · [X] HYBRID MAGNUM"],
			["Z / MMB · Ctrl · C · Alt", "Khóa mục tiêu 44m tự bám tâm · [Ctrl] Phantom Dash · [C] Né · [Giữ Alt] Cam 360°"],
			["G · T · H · E / P", "[G] Hô Danh #01 (+35% Gauge) · [T] Ra lệnh · [H] Về HQ · [E/P] HQ/Mecha"],
		])
		_add_help_section_card(right_col, "CHUỖI HỎA LỰC & NẠP MAGNUM GAUGE", "pat5_star", [
			["Xạ Kích <=0.38s", "Canh giữ [RMB] ngay lúc địch bắn để bắn triệt tiêu, phản đạn & +22% Gauge."],
			["Chuỗi Hỏa Lực", "[Z] Khóa 44m -> [J] Judgement -> [Space+LMB] Drop-Shot -> [X] HYBRID MAGNUM."],
			["Xuất Kích 5 Xe", "Bấm [6] lái PatStriker #01, [7] bay #02, [5] phóng 5 Xe, [Backspace / Shift+C] Hợp Thể 45M ngay lập tức."],
		])
		_add_help_tip_callout(right_col, "MẸO ĐỘT KÍCH #01", [
			"Giữ khoảng cách 20–40m cùng [Z] Khóa mục tiêu để xả Akimbo chính xác tuyệt đối.",
			"Dùng [Space + LMB] vượt qua đợt quét tầm thấp của nhóm Anaroids.",
		])
	elif tab_id == "dekabase":
		left_col.size_flags_stretch_ratio = 1.45
		right_col.size_flags_stretch_ratio = 1.0
		_add_help_section_card(left_col, "DEKABASE MECHA · 3 HÌNH THÁI CHUẨN PHIM (68M · 82M · 88.5M)", "dekabase_mecha", [
			["1 · 2 · 3", "Biến hình: [1] Căn Cứ HQ 68m · [2] Crawler 82m · [3] DekaBase Robo 88.5m"],
			["WASD · Space · Ctrl", "Di chuyển · [Space] Nhảy Phản Lực / Phanh Neo · [Ctrl+W] Chạy Húc 98 km/h"],
			["LMB · RMB", "[LMB] Đánh Combo 5 / Pháo · [RMB] Giữ Khiên Anubicium (<=0.48s = 0 DMG) / Nhấp Húc Giáp (HQ: Aegis · Crawler: Turbo)"],
			["Q / Shift + Q", "HQ: Khiên Aegis · Crawler: 8 Tên Lửa · Robo: [Q] 10 Tên Lửa / [Shift+Q] Cáp Catch-Rope"],
			["Shift (Giữ)", "Giữ Khiên / Lướt Ngang [Shift+A/D] · Crawler: Turbo Ram 165km/h · HQ: Tự Sửa Giáp"],
			["R / Shift + R", "[R] Tuyệt Chiêu Dạng (Volcanic Buster 40%) · [Shift+R] EP.50 FULL BURST (80%)!"],
			["F · U · T · H · O", "[F] Laser Gối · [U] Pháo Vai · [T] Laser Mắt · [H] Song Quyền · [O] Đá 12.600t"],
			["Shift + F/G/H/Z/Y", "[Shift+F] Dậm · [Shift+G] Roar · [Shift+H] Húc Giáp · [Shift+Z] Quỳ Bắn · [Shift+Y] Hô Danh"],
			["J · V · C · Shift+V · E/P", "[J] Judgement Boss · [V] 1P/3P · [C] Đổi 3 Góc Buồng Lái · [Shift+V] Rung 6-DOF · [E/P] Rời Ghế"],
		])
		_add_help_section_card(right_col, "ĐIỀU KHIỂN ĐÈN & BUỒNG LÁI DEKABASE (F5 BRIDGE)", "spd_shield", [
			["B / Z (hoặc Nút Đỏ)", "Bật/Tắt Đèn Đỏ Báo Động & Đèn Chớp Xoay Buồng Lái (có thể click công tắc đỏ 3D trên bàn!)"],
			["Phím ] (Đèn Trần)", "Bật/Tắt Đèn Chiếu Trần Buồng Lái: Sáng Tuần Tra ↔ Tối Chiến Đấu Volcanic (Ep.16!)"],
			["Phím [  ·  Phím \\", "Phím [ Nâng/Hạ 6 Trạm (2A Đơn ↔ 2B 6 Trạm) · Phím \\ Chuyển Dạng Buồng Lái 1A ↔ 2"],
			["I · Alt (Giữ)", "[I] Bật/Tắt Đèn Còi Cảnh Sát Cực Đại Toàn Đội · [Giữ Alt] Xoay Camera 360° Tự Do"],
			["Đi Bộ Cầu Chỉ Huy", "Bấm [E] rời ghế ngay trên Crawler/Robo để dùng 3 Bệ Nạp +40% / AI Pháo / Sửa Giáp"],
		])
		_add_help_tip_callout(right_col, "MẸO CHIẾN ĐẤU & GÓC NHÌN ĐIỆN ẢNH", [
			"Giữ [RMB] hoặc [Shift] <=0.48s trước đòn Boss = Chặn Hoàn Hảo (0 DMG, phản choáng & +25% Charge); nhấp nhanh [RMB] = Húc Giáp!",
			"Đổi 3 góc trong Buồng Lái bằng phím [C] (Chuột Phải [RMB] luôn dùng để Chắn/Húc Giáp, không làm lệch góc nhìn!).",
			"Bấm [F5] xem trọn bộ chuỗi Biến Hình 3 Dạng chuẩn phim Toei 2.35:1.",
		])
	else:
		left_col.size_flags_stretch_ratio = 1.1
		right_col.size_flags_stretch_ratio = 1.0
		_add_help_section_card(left_col, "ĐỘI 5 XE DEKAMACHINE (#01–#05) · TÁCH RỜI & ROBO 45M", "patgyror_jet", [
			["6 · 7 · 8 · 9 · 0", "[6] Xe #01 Đỏ · [7] Bay #02 · [8] Xe #03 Lục · [9] Xe #04 Vàng · [0] Xe #05 Hồng"],
			["4 · 5 · Backspace", "[4] Robo 45M · [5] Phóng/Thu 5 Xe · [Backspace / Shift+C] Hợp Thể 45M ↔ Tách 5 Xe"],
			["X · Shift+H · Shift+4/5", "[X] Tách Đội (lái riêng 1 xe) ↔ Gom Đội V · [Shift+H] TẮT 5X · [Shift+4/5] AI 45M / 5X"],
			["5 Chiêu Từng Xe", "[LMB] Pháo chính · [Q] Chiêu riêng · [F] Xung kích/Soi · [T] Khiên/Sửa · [R] Tuyệt Chiêu!"],
			["Bay #02 (6-DOF)", "[WASD] Bay nghiêng ±36° · [Space] Lên 155m · [Ctrl] Hạ · [Shift] Mach · [LMB/RMB/Q/F/X/T/R]"],
			["Robo 45M & Hợp Kích", "[LMB] Kiếm 3 Đòn · [Q] Cannon · [F] Đá · [G] Gyro Wapper · [U] Khiên STOP · [T] Flash · [R] Justice · [Shift+R] Song Hợp Kích 2 Robot!"],
		])
		_add_help_section_card(right_col, "NỘI THẤT HQ (B1–F5) · CHẾ ĐỘ PHIM · BẢN ĐỒ & HỆ THỐNG", "spd_shield", [
			["E · 0 (HQ) · Shift+0", "[E] Cửa/Thang/Xe B1/Ghế F5 · [0 trong HQ] Tầng B1 · [Shift+0] Tới nhanh Hầm B1"],
			["F12 · F5 (Phim Toei)", "[F12] Bật/Tắt Cụm Nút Di Chuyển Bấm Chuột · [F5] Phim Biến Hình 2.35:1 Toei"],
			["M · F11 · L · Shift+N", "[M] Bản Đồ 8 Khu · [F11] Megalo ↔ Neo City 2099 · [L] Ngày/Đêm · [Shift+N] 24H"],
			["F2 · F3 · F7 · F8", "[F2] Tập Phim · [F3] Ep.13 1v100 · [F7] Quái · [F8] Boss Rồng 82m"],
			["F6 · F9 · F1 · F10", "[F6] Nhạc OST · [F9] Hub Nhân Vật · [F1] Bảng QA · [F10] Reset Địch Tập"],
			["ESC · ` · TAB", "[ESC] Menu Cài Đặt & 36 Lệnh Nhanh · [`] Ngăn MỞ RỘNG · [TAB] Thả/Khóa Chuột"],
		])
		_add_help_tip_callout(right_col, "THANH ĐỘI 5 XE · MENU CÀI ĐẶT [ESC] & NÚT DI CHUYỂN", [
			"Bấm [ĐỘI 5 XE ▾] hoặc phím [6/7/8/9/0] để đổi lái tức thì giữa cả 5 xe #01–#05; [Backspace] Hợp Thể / Tách Rời!",
			"Bấm [TAB] thả/khóa chuột tức thì, [ESC] mở Menu Cài Đặt (Đồ Họa/Âm Thanh/36 Lệnh), [`] mở [MỞ RỘNG ▾], [F12] Nút ĐK Ảo.",
		])
	call_deferred("_fit_help_scroll_height")


func _set_help_role_tab(role_id: String) -> void:
	_help_active_role = "dekared" if role_id == "dekared" else "dekamaster"
	_set_help_tab(_help_active_role)


func set_tactical_map_open(open: bool) -> void:
	if open and _panel_help_modal != null and _panel_help_modal.visible:
		_panel_help_modal.visible = false
	if open and settings_modal != null and settings_modal.visible:
		settings_modal.visible = false
	if open and is_qa_panel_open():
		_qa_scrim.visible = false
		_panel_qa.visible = false
	if tactical_map != null:
		tactical_map.visible = open
	_sync_modal_visibility()


func is_tactical_map_open() -> bool:
	return tactical_map != null and tactical_map.visible


func set_controls_help_open(open: bool, role_id: String = "") -> void:
	if open:
		if is_tactical_map_open():
			tactical_map.visible = false
		if is_settings_open():
			settings_modal.visible = false
		if is_qa_panel_open():
			_qa_scrim.visible = false
			_panel_qa.visible = false
		if role_id != "":
			_set_help_role_tab(role_id)
	if _panel_help_modal != null:
		_panel_help_modal.visible = open
		if open:
			move_child(_panel_help_modal, get_child_count() - 1)
			call_deferred("_fit_help_scroll_height")
	_sync_modal_visibility()
	if _dock_btn_help != null:
		_style_seg_btn(_dock_btn_help, open, SPD_GOLD)
		_mark_hud_dirty(2)


func is_controls_help_open() -> bool:
	return _panel_help_modal != null and _panel_help_modal.visible


func set_settings_open(open: bool, cfg_dict: Dictionary = {}, tab_id: String = "") -> void:
	if open:
		if is_tactical_map_open():
			tactical_map.visible = false
		if is_controls_help_open():
			_panel_help_modal.visible = false
		if is_qa_panel_open():
			_qa_scrim.visible = false
			_panel_qa.visible = false
	if settings_modal != null:
		if not cfg_dict.is_empty():
			settings_modal.refresh_values(cfg_dict)
		if tab_id != "":
			settings_modal.set_tab(tab_id)
		settings_modal.visible = open
		if open:
			move_child(settings_modal, get_child_count() - 1)
			var fps_now := int(Engine.get_frames_per_second())
			var ms_now := (1000.0 / maxf(1.0, float(fps_now))) if fps_now > 0 else 0.0
			var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0
			settings_modal.update_live_perf_label(fps_now, ms_now, vram_mb)
	_sync_modal_visibility()
	if _dock_btn_settings != null:
		_style_seg_btn(_dock_btn_settings, open, SPD_GOLD)
		_mark_hud_dirty(2)


func is_settings_open() -> bool:
	return settings_modal != null and settings_modal.visible


func set_fps_counter_visible(on: bool) -> void:
	_fps_pill_enabled = on
	_fps_pill_accum = 0.25
	if _panel_fps_pill != null:
		_panel_fps_pill.visible = on and not is_settings_open() and not is_qa_panel_open() and not _cinema_mode_active


func set_action_cinema_bars_enabled(on: bool) -> void:
	_action_cinema_bars_enabled = on
	if not on:
		_action_cinema_t = 0.0


func is_episode_clear_open() -> bool:
	return _panel_clear != null and _panel_clear.visible


func is_qa_panel_open() -> bool:
	return _qa_scrim != null and _qa_scrim.visible


func _refresh_qa_live_label() -> void:
	if _lbl_qa_info == null:
		return
	var fps_i := int(Engine.get_frames_per_second())
	var ms_f := (1000.0 / maxf(1.0, float(fps_i))) if fps_i > 0 else 0.0
	var vram_f := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0
	_lbl_qa_info.text = "LIVE: %d FPS · %.1f ms · %.0f MB VRAM" % [fps_i, ms_f, vram_f]


func set_qa_panel_open(open: bool) -> void:
	if open:
		if is_tactical_map_open():
			tactical_map.visible = false
		if is_controls_help_open():
			_panel_help_modal.visible = false
		if is_settings_open():
			settings_modal.visible = false
	if _qa_scrim != null:
		_qa_scrim.visible = open
	if _panel_qa != null:
		_panel_qa.visible = open
	if open and _qa_scrim != null:
		move_child(_qa_scrim, get_child_count() - 1)
		_qa_info_accum = 0.0
		_refresh_qa_live_label()
	_sync_modal_visibility()


func toggle_qa_panel() -> void:
	set_qa_panel_open(not is_qa_panel_open())


func set_dekabase_ai_indicator(on: bool) -> void:
	if _fleet_btn_ai88m != null:
		_fleet_btn_ai88m.text = "● [Shift+3] AI 88M" if on else "[Shift+3] AI 88M"
		_style_seg_btn(_fleet_btn_ai88m, on, SPD_GOLD)
	if _dock_btn_db_ai != null:
		_dock_btn_db_ai.text = "[Shift+3] AI:ON" if on else "[Shift+3] AI 88M"
		_style_seg_btn(_dock_btn_db_ai, on)


func show_voice_line(speaker: String, text: String, dur: float = 3.6) -> void:
	if _cinema_mode_active:
		_set_cached_vis(_panel_voice, false)
		_voice_timer = 0.0
		return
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
	_mark_hud_dirty(2)


func clear_voice_line() -> void:
	_set_cached_vis(_panel_voice, false)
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
	_set_cached_vis(_panel_judgement, show)
	if not show:
		return
	var o_lit := (not active_is_x)
	var x_lit := active_is_x
	_judge_o_panel.add_theme_stylebox_override("panel", _sb_judge_o_lit if o_lit else _sb_judge_o_dim)
	_judge_x_panel.add_theme_stylebox_override("panel", _sb_judge_x_lit if x_lit else _sb_judge_x_dim)
	_lbl_judge_verdict.text = verdict_txt
	_lbl_judge_verdict.add_theme_color_override("font_color", Color(1.0, 0.36, 0.28) if (not spinning and x_lit) else (Color(0.34, 1.0, 0.70) if (not spinning and o_lit) else Color(1.0, 0.88, 0.34)))
	_mark_hud_dirty(2)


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
	_mark_hud_dirty(2)


func set_prompt_action(btn_label: String, action_id: String) -> void:
	_prompt_action_id = action_id
	if _btn_prompt_action != null:
		var show_btn := (action_id != "" and btn_label != "")
		_set_cached_vis(_btn_prompt_action, show_btn)
		if show_btn and _btn_prompt_action.text != btn_label:
			_btn_prompt_action.text = btn_label
			_mark_hud_dirty(1)


func hide_episode_clear() -> void:
	_set_cached_vis(_panel_clear, false)


func update_dock_and_mission(active_form: int, mode_id: int, mission_info: Dictionary, is_mecha: bool = false, bgm_on: bool = true, light_short: String = "NGÀY", alert_on: bool = false, monsters_on: bool = true, boss_on: bool = true, hero_role: String = "dekamaster", dkr_ai_on: bool = false, hangar_state: int = 0, squad_ai_on: bool = false, cockpit_red_on: bool = false, in_bridge_walk: bool = false, neo_city_on: bool = false, cockpit_ui: Dictionary = {}) -> void:
	if is_tactical_map_open() or is_controls_help_open() or is_role_hub_open() or is_settings_open() or is_qa_panel_open():
		return
	var ck_dark: bool = bool(cockpit_ui.get("cockpit_dark", false))
	var br_f2: bool = bool(cockpit_ui.get("bridge_form2", false))
	var br_6st: bool = bool(cockpit_ui.get("team_6", false))
	var pol_od: bool = bool(cockpit_ui.get("police_od", false))
	var is_fp_v: bool = bool(cockpit_ui.get("is_fp", false))
	var a24_on: bool = bool(cockpit_ui.get("auto_24h", false))
	var fg_on: bool = bool(cockpit_ui.get("film_grade", false))
	var at_on: bool = bool(cockpit_ui.get("auto_turret", false))
	var act_veh: int = int(cockpit_ui.get("active_veh_idx", -1))
	var squad_det: bool = bool(cockpit_ui.get("squad_detached", false))
	var unm_ai: bool = bool(cockpit_ui.get("unmanned_ai", false))
	var dkr_unm: bool = bool(cockpit_ui.get("dkr_unmanned_ai", false))
	var sq_unm: bool = bool(cockpit_ui.get("squad_unmanned_ai", false))
	var wx_short: String = str(cockpit_ui.get("weather_short", "NẮNG"))
	var tele_on: bool = bool(cockpit_ui.get("telephoto_lens", false))
	_unmanned_ai_hud_on = unm_ai
	var fleet_active: bool = (hangar_state != 0) or (active_form >= 3) or dkr_ai_on or squad_ai_on or unm_ai
	var show_fleet_bar: bool = _fleet_bar_pinned
	var dkey := "%d|%d|%s|%s|%s|%s|%s|%s|%s|%s|%d|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%d|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [active_form, mode_id, str(is_mecha), str(bgm_on), light_short, str(alert_on), str(monsters_on), str(boss_on), hero_role, str(dkr_ai_on), hangar_state, str(squad_ai_on), str(cockpit_red_on), str(in_bridge_walk), str(neo_city_on), str(_ops_drawer_open), str(ck_dark), str(br_f2), str(br_6st), str(pol_od), str(is_fp_v), str(a24_on), str(fg_on), str(at_on), act_veh, str(squad_det), str(show_fleet_bar), str(fleet_active), str(_move_pad_visible), str(unm_ai), str(dkr_unm), str(sq_unm), wx_short, str(tele_on)]
	if dkey != _dock_cache_key:
		_dock_cache_key = dkey
		for i in _dock_form_btns.size():
			var is_sel := (i == active_form)
			_style_seg_btn(_dock_form_btns[i], is_sel)
		if _dock_btn_fleet != null:
			_dock_btn_fleet.text = "● ĐỘI 5 XE ▴" if show_fleet_bar else ("● ĐỘI 5 XE ▾" if fleet_active else "ĐỘI 5 XE ▾")
			_style_seg_btn(_dock_btn_fleet, show_fleet_bar, SPD_GOLD)
			if not show_fleet_bar:
				_dock_btn_fleet.add_theme_color_override("font_color", SPD_GOLD if fleet_active else INK_IVORY)
		if _dock_btn_movepad != null:
			_dock_btn_movepad.text = "● [F12] NÚT ẢO" if _move_pad_visible else "[F12] NÚT ẢO"
			_style_seg_btn(_dock_btn_movepad, false, SPD_GOLD)
			_dock_btn_movepad.add_theme_color_override("font_color", SPD_GOLD if _move_pad_visible else INK_IVORY)
		if _dock_btn_ctx_movepad != null:
			_dock_btn_ctx_movepad.text = "● [F12] NÚT ẢO" if _move_pad_visible else "[F12] NÚT ẢO"
			_style_seg_btn(_dock_btn_ctx_movepad, _move_pad_visible, SPD_STEEL)
		if _panel_fleet_bar != null:
			_panel_fleet_bar.visible = show_fleet_bar
		if show_fleet_bar:
			var is_comb_f := (hangar_state == 4 or active_form == 3)
			var veh_accents := [SPD_CRIMSON, SPD_STEEL, SPD_GOLD, SPD_GOLD, SPD_GOLD]
			for vi in _fleet_veh_btns.size():
				var is_v_sel := (not is_comb_f) and ((active_form == 5 and vi == 1) or (active_form == 4 and act_veh == vi))
				_style_seg_btn(_fleet_veh_btns[vi], is_v_sel, veh_accents[vi])
				if is_comb_f:
					_fleet_veh_btns[vi].add_theme_color_override("font_color", INK_SILVER)
			if _fleet_btn_gattai != null:
				_fleet_btn_gattai.text = "[Backspace] TÁCH 5 XE" if is_comb_f else ("[Backspace] HỢP THỂ 45M!" if hangar_state == 2 else "[Backspace] HỢP THỂ 45M")
				_style_seg_btn(_fleet_btn_gattai, is_comb_f or hangar_state == 2, SPD_GOLD)
			if _fleet_btn_detach != null:
				_fleet_btn_detach.visible = not is_comb_f
				var det_key_lbl := "[Shift+X] " if active_form == 5 else ("[X] " if active_form == 4 else "")
				_fleet_btn_detach.text = ("● %sĐỘC LẬP" % det_key_lbl) if squad_det else ("%sTÁCH ĐỘI" % det_key_lbl)
				_fleet_btn_detach.tooltip_text = "Tách 1 xe chạy riêng ↔ Gom đội 5 xe chữ V (phím tắt: [X] khi lái 5 xe, [Shift+X] khi bay #02)"
				_style_seg_btn(_fleet_btn_detach, squad_det, SPD_STEEL)
			if _fleet_btn_ai45m != null:
				_fleet_btn_ai45m.text = "● [Shift+4] AI 45M" if dkr_ai_on else ("● [Shift+4] 45M:AUTO" if dkr_unm else "[Shift+4] AI 45M")
				_style_seg_btn(_fleet_btn_ai45m, dkr_ai_on or dkr_unm, SPD_GOLD)
			if _fleet_btn_ai5x != null:
				_fleet_btn_ai5x.text = "● [Shift+5] AI 5X" if squad_ai_on else ("● [Shift+5] 5X:AUTO" if sq_unm else "[Shift+5] AI 5X")
				_style_seg_btn(_fleet_btn_ai5x, squad_ai_on or sq_unm, SPD_GOLD)
			if _fleet_btn_unmanned_ai != null:
				_fleet_btn_unmanned_ai.text = "● [Shift+7] TỰ LÁI:ON" if unm_ai else "[Shift+7] TỰ LÁI"
				_style_seg_btn(_fleet_btn_unmanned_ai, unm_ai, SPD_GOLD)
			if _fleet_btn_shutdown != null:
				_fleet_btn_shutdown.text = "[Shift+H] TẮT 5X" if fleet_active else "[Shift+H] KHO ĐÓNG"
				_style_seg_btn(_fleet_btn_shutdown, fleet_active, SPD_CRIMSON)
		if _dock_btn_dkr_ai != null:
			_dock_btn_dkr_ai.text = "[Shift+4] AI:ON" if dkr_ai_on else ("[Shift+4] AUTO" if dkr_unm else "[Shift+4] AI 45M")
			_style_seg_btn(_dock_btn_dkr_ai, dkr_ai_on or dkr_unm)
		if _dock_btn_hangar != null:
			var h_open := (hangar_state != 0 and hangar_state != 7)
			_dock_btn_hangar.text = "[5] THU 5 XE" if (hangar_state == 2 or hangar_state == 4) else ("[5] ĐANG MỞ..." if (hangar_state == 1 or hangar_state == 6) else ("[5] PHÓNG 5X" if hangar_state == 7 else "[5] KHO 5 XE"))
			_style_seg_btn(_dock_btn_hangar, h_open)
		if _dock_btn_patgyror != null:
			_style_seg_btn(_dock_btn_patgyror, active_form == 5)
		if _dock_btn_patstriker != null:
			_style_seg_btn(_dock_btn_patstriker, active_form == 4 or hangar_state == 7, SPD_GOLD)
		if _dock_btn_squad_ai != null:
			_dock_btn_squad_ai.text = "[Shift+5] 5X:ON" if squad_ai_on else ("[Shift+5] AUTO" if sq_unm else "[Shift+5] AI 5X")
			_style_seg_btn(_dock_btn_squad_ai, squad_ai_on or sq_unm)
		if _dock_btn_unmanned_ai != null:
			_dock_btn_unmanned_ai.text = "● [Shift+7] TỰ LÁI:ON" if unm_ai else "[Shift+7] TỰ LÁI"
			_style_seg_btn(_dock_btn_unmanned_ai, unm_ai, SPD_GOLD)
		if _dock_btn_gattai != null:
			_dock_btn_gattai.visible = not (is_mecha and active_form <= 2)
			var is_comb := (hangar_state == 4)
			_dock_btn_gattai.text = "[Backspace] TÁCH 5 XE" if is_comb else ("[Backspace] HỢP THỂ 45M!" if hangar_state == 2 else "[Backspace] HỢP THỂ 45M")
			_style_seg_btn(_dock_btn_gattai, is_comb or hangar_state == 2)

		# Always-visible Row 2 Context Bar: Cockpit/Bridge Lights & Controls vs On-Foot Quick Actions!
		var show_cockpit_bar := is_mecha or in_bridge_walk
		var is_dekabase_ctx := in_bridge_walk or (is_mecha and active_form <= 2)
		if _ctx_cockpit_row != null:
			_ctx_cockpit_row.visible = show_cockpit_bar
		if _ctx_foot_row != null:
			_ctx_foot_row.visible = not show_cockpit_bar
		if show_cockpit_bar:
			var rl_on := cockpit_red_on or alert_on
			if _dock_btn_red_light != null:
				_dock_btn_red_light.text = "● [B] ĐÈN ĐỎ: BẬT" if rl_on else "[B] ĐÈN ĐỎ: TẮT"
				if rl_on:
					_style_seg_btn(_dock_btn_red_light, true, SPD_CRIMSON)
				else:
					_style_seg_btn(_dock_btn_red_light, false, SPD_GOLD)
					_dock_btn_red_light.add_theme_color_override("font_color", INK_SILVER)
			if _dock_btn_cockpit_flood != null:
				_dock_btn_cockpit_flood.visible = (active_form != 5) or in_bridge_walk
				_dock_btn_cockpit_flood.text = "ĐÈN TRẦN (]): TỐI" if ck_dark else "● ĐÈN TRẦN (]): SÁNG"
				_style_seg_btn(_dock_btn_cockpit_flood, false, SPD_GOLD)
				_dock_btn_cockpit_flood.add_theme_color_override("font_color", INK_SILVER if ck_dark else SPD_GOLD)
			if _dock_btn_cam_1p3p != null:
				_dock_btn_cam_1p3p.visible = is_mecha
				_dock_btn_cam_1p3p.text = "● [V] GÓC 1P" if is_fp_v else "[V] GÓC 3P"
				_style_seg_btn(_dock_btn_cam_1p3p, false, SPD_GOLD)
				_dock_btn_cam_1p3p.add_theme_color_override("font_color", SPD_GOLD if is_fp_v else INK_SILVER)
			if _dock_btn_cockpit_cam != null:
				_dock_btn_cockpit_cam.visible = is_mecha and (active_form != 5)
				_style_seg_btn(_dock_btn_cockpit_cam, false, SPD_GOLD)
				_dock_btn_cockpit_cam.add_theme_color_override("font_color", INK_SILVER)
			if _dock_btn_bridge_form != null:
				_dock_btn_bridge_form.visible = is_dekabase_ctx
				_dock_btn_bridge_form.text = "● BUỒNG (\\): DẠNG 2" if br_f2 else "BUỒNG (\\): DẠNG 1A"
				_style_seg_btn(_dock_btn_bridge_form, false, SPD_GOLD)
				_dock_btn_bridge_form.add_theme_color_override("font_color", SPD_GOLD if br_f2 else INK_SILVER)
			if _dock_btn_bridge_6st != null:
				_dock_btn_bridge_6st.visible = is_dekabase_ctx
				_dock_btn_bridge_6st.text = "● 6 TRẠM ([): BẬT" if br_6st else "6 TRẠM ([)"
				_style_seg_btn(_dock_btn_bridge_6st, false, SPD_GOLD)
				_dock_btn_bridge_6st.add_theme_color_override("font_color", SPD_GOLD if br_6st else INK_SILVER)
			if _dock_btn_gattai_ctx != null:
				_dock_btn_gattai_ctx.visible = (not is_dekabase_ctx) and (not show_fleet_bar) and (active_form == 3 or active_form == 4 or active_form == 5)
				var is_comb2 := (hangar_state == 4 or active_form == 3)
				_dock_btn_gattai_ctx.text = "[Backspace] TÁCH 5 XE" if is_comb2 else "[Backspace] HỢP THỂ 45M"
				_style_seg_btn(_dock_btn_gattai_ctx, is_comb2, SPD_GOLD)
			if _dock_btn_exit_seat != null:
				_dock_btn_exit_seat.text = "[E] NGỒI GHẾ" if (in_bridge_walk and not is_mecha) else ("[E] RỜI LÁI" if (active_form >= 3) else "[E] RỜI GHẾ")
				_style_seg_btn(_dock_btn_exit_seat, false, SPD_GOLD)
				_dock_btn_exit_seat.add_theme_color_override("font_color", INK_IVORY)
		else:
			if _dock_btn_ctx_cam_f != null:
				_dock_btn_ctx_cam_f.text = "[V] GÓC 1P" if is_fp_v else "[V] GÓC 3P"
				_style_seg_btn(_dock_btn_ctx_cam_f, is_fp_v, SPD_GOLD)
			if _dock_btn_ctx_light != null:
				_dock_btn_ctx_light.text = "[L] %s" % light_short
				_style_seg_btn(_dock_btn_ctx_light, light_short == "ĐÊM", SPD_GOLD)
			if _dock_btn_ctx_role != null:
				_dock_btn_ctx_role.text = "[F9] ĐỔI VAI"
				_dock_btn_ctx_role.tooltip_text = ("Đang chơi #01 DekaRed — bấm [F9] mở Hub đổi sang #100 DekaMaster" if hero_role == "dekared" else "Đang chơi #100 DekaMaster — bấm [F9] mở Hub đổi sang #01 DekaRed")
				_style_seg_btn(_dock_btn_ctx_role, false, SPD_CRIMSON if hero_role == "dekared" else SPD_GOLD)

		if _dock_foot_group != null:
			_dock_foot_group.visible = not is_mecha
		if _dock_mecha_group != null:
			_dock_mecha_group.visible = is_mecha or in_bridge_walk

		if _dock_foot_btns.size() >= 2:
			_style_seg_btn(_dock_foot_btns[0], mode_id == 1)
			_style_seg_btn(_dock_foot_btns[1], mode_id == 2)
		if _dock_btn_police_od != null:
			_dock_btn_police_od.text = "● [I] CÒI:ON" if pol_od else "[I] CÒI ĐỘI"
			_style_seg_btn(_dock_btn_police_od, pol_od, SPD_CRIMSON)

		if _dock_btn_monsters != null:
			_dock_btn_monsters.text = "[F7] QUÁI" if monsters_on else "[F7] Q:0"
			_style_seg_btn(_dock_btn_monsters, monsters_on)
		if _dock_btn_boss != null:
			_dock_btn_boss.text = "[F8] BOSS" if boss_on else "[F8] B:0"
			_style_seg_btn(_dock_btn_boss, boss_on)
		if _dock_btn_city != null:
			_dock_btn_city.text = "[F11] NEO 2099" if neo_city_on else "[F11] MEGALO"
			_style_seg_btn(_dock_btn_city, false)
			if neo_city_on:
				_dock_btn_city.add_theme_color_override("font_color", SPD_GOLD)
		if _dock_btn_light != null:
			_dock_btn_light.text = "[L] %s" % light_short
		if _dock_btn_24h != null:
			_style_seg_btn(_dock_btn_24h, a24_on)
		if _dock_btn_film_grade != null:
			_style_seg_btn(_dock_btn_film_grade, fg_on)
		if _dock_btn_weather != null:
			_dock_btn_weather.text = "[Shift+L] %s" % wx_short
			_style_seg_btn(_dock_btn_weather, wx_short != "NẮNG", SPD_STEEL)
		if _dock_btn_lens != null:
			_dock_btn_lens.text = "ỐNG 72MM" if tele_on else "ỐNG 28MM"
			_style_seg_btn(_dock_btn_lens, tele_on, SPD_GOLD)
		if _dock_btn_autoturret != null:
			_dock_btn_autoturret.text = "● AI PHÁO" if at_on else "AI PHÁO"
			_style_seg_btn(_dock_btn_autoturret, at_on)
		if _dock_btn_ost != null:
			_dock_btn_ost.text = "[F6] NHẠC" if bgm_on else "[F6] TẮT NHẠC"
			_style_seg_btn(_dock_btn_ost, bgm_on)
		if _dock_btn_role != null:
			_dock_btn_role.text = "[F9] ĐỔI VAI"
			_dock_btn_role.tooltip_text = ("Đang chơi #01 DekaRed — bấm [F9] mở Hub đổi sang #100 DekaMaster" if hero_role == "dekared" else "Đang chơi #100 DekaMaster — bấm [F9] mở Hub đổi sang #01 DekaRed")
			_style_seg_btn(_dock_btn_role, false)
		if _dock_btn_ops != null:
			var ops_any := pol_od or a24_on or at_on or dkr_ai_on or squad_ai_on
			_dock_btn_ops.text = "MỞ RỘNG ▴" if _ops_drawer_open else ("● MỞ RỘNG ▾" if ops_any else "MỞ RỘNG ▾")
			_style_seg_btn(_dock_btn_ops, _ops_drawer_open)
		_mark_hud_dirty(2)

	if _panel_mission != null:
		var show_m := not mission_info.is_empty() and bool(mission_info.get("active", false))
		if _panel_mission.visible != show_m:
			_panel_mission.visible = show_m
		if show_m:
			var t_m := str(mission_info.get("title", "NHIỆM VỤ S.P.D."))
			var b_m := str(mission_info.get("body", ""))
			if _lbl_mission_title.text != t_m:
				_lbl_mission_title.text = t_m
			if _lbl_mission_body.text != b_m:
				_lbl_mission_body.text = b_m
			var mv := float(mission_info.get("max_v", 100.0))
			var cv := float(mission_info.get("cur_v", 0.0))
			if absf(_bar_mission.max_value - mv) > 0.01:
				_bar_mission.max_value = mv
			if absf(_bar_mission.value - cv) > 0.01:
				_bar_mission.value = cv


func set_ruby_flash(alpha: float) -> void:
	if _ruby_flash_rect != null:
		var a := clampf(alpha, 0.0, 0.85)
		_ruby_flash_rect.color.a = a
		_ruby_flash_rect.visible = (a > 0.002)


func set_transform_director_bar(vis: bool, cam_label: String = "", speed_label: String = "") -> void:
	if _panel_tf_bar == null:
		return
	_set_cached_vis(_panel_tf_bar, vis and not _cinema_mode_active)
	if vis and _lbl_tf_bar != null:
		_set_lbl(_lbl_tf_bar, "BIẾN HÌNH CHUẨN PHIM (%s · %s)  |" % [cam_label, speed_label])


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
	## Exact 2.35:1 Theatrical Cinemascope Bar Height dynamically fitted & smoothly animated into/out of viewport!
	var vp := get_viewport()
	if vp != null:
		var sz := vp.get_visible_rect().size
		_cinema_bar_h = clampf((sz.y - (sz.x / 2.35)) * 0.5, 68.0, 148.0)
	var b := clampf(_cinema_bar_blend, 0.0, 1.0)
	var eb := 1.0 - pow(1.0 - b, 3.0)
	var cur_h := _cinema_bar_h * eb
	var show_bars := b > 0.004
	if _cinema_top_bar != null:
		_cinema_top_bar.visible = show_bars
		if show_bars:
			_cinema_top_bar.offset_top = cur_h - _cinema_bar_h
			_cinema_top_bar.offset_bottom = cur_h
	if _cinema_bot_bar != null:
		_cinema_bot_bar.visible = show_bars
		if show_bars:
			_cinema_bot_bar.offset_top = -cur_h
			_cinema_bot_bar.offset_bottom = _cinema_bar_h - cur_h


func set_hangar_cinema_mode(active: bool, title_txt: String = "", sub_txt: String = "", prog_01: float = 0.0, slate_txt: String = "2.35:1 · TOEI FILM", accent: Color = Color(1.0, 0.84, 0.24)) -> void:
	## Sleek 2.35:1 Theatrical Letterbox for 5-Vehicle HQ/Crawler Launch, Recall & Gattai (hides DVD scrub/step clutter, keeps [H] & [Space]!)
	if not active:
		if _cinema_is_hangar_mode:
			_cinema_is_hangar_mode = false
			set_cinema_mode(false)
		return
	_cinema_is_hangar_mode = true
	set_cinema_mode(true, "Đạo Diễn Toei", "1× Chuẩn Phim", false, prog_01, slate_txt)
	show_cinema_beat_title(title_txt, sub_txt, accent)
	for ctrl in _cinema_tf_only_ctrls:
		if is_instance_valid(ctrl):
			ctrl.visible = false
	if _lbl_cinema_status != null:
		_lbl_cinema_status.text = "> S.P.D. LAUNCH CINEMA"
	if _lbl_cinema_orbit_hint != null:
		_lbl_cinema_orbit_hint.visible = false


func set_cinema_mode(active: bool, cam_label: String = "Đạo Diễn Toei", speed_label: String = "1× Chuẩn Phim", is_paused: bool = false, prog_01: float = 0.0, slate_txt: String = "2.35:1  ·  30FPS") -> void:
	if active != _cinema_mode_active:
		_cinema_mode_active = active
		if not active:
			_cinema_clean_film = false
			_cinema_is_hangar_mode = false
			_apply_cinema_clean_state()
		else:
			_update_cinema_letterbox_bars()
		if _overlay != null: _overlay.visible = not active
		if _panel_stat != null: _panel_stat.visible = not active
		if _tc_stack != null: _tc_stack.visible = not active
		if _tr_box != null: _tr_box.visible = not active
		if _panel_ctrl != null: _panel_ctrl.visible = not active
		if _panel_move_pad != null:
			_panel_move_pad.visible = _move_pad_visible and not active
		if active:
			clear_virtual_keys()
		if _panel_tf_bar != null: _panel_tf_bar.visible = false
		if active:
			if _panel_voice != null: _panel_voice.visible = false
			_voice_timer = 0.0
			if _panel_prompt != null: _panel_prompt.visible = false
			if _panel_skills != null: _panel_skills.visible = false
			if _panel_extra_skills != null: _panel_extra_skills.visible = false
			if _panel_hq_quick_bar != null: _panel_hq_quick_bar.visible = false
			if _panel_judgement != null: _panel_judgement.visible = false
			if _panel_clear != null: _panel_clear.visible = false
			if _panel_fps_pill != null: _panel_fps_pill.visible = false
			if _qa_scrim != null: _qa_scrim.visible = false
			if _panel_qa != null: _panel_qa.visible = false
			if _bot_stack != null: _bot_stack.offset_bottom = -68
		else:
			if _panel_fps_pill != null: _panel_fps_pill.visible = _fps_pill_enabled and not is_settings_open()
			if _bot_stack != null: _bot_stack.offset_bottom = -10
		_mark_hud_dirty(2)
	if active:
		if not _cinema_is_hangar_mode:
			for ctrl in _cinema_tf_only_ctrls:
				if is_instance_valid(ctrl) and not ctrl.visible:
					ctrl.visible = true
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
	move_child(_fade_rect, get_child_count() - 1)
	_fade_rect.visible = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.92, 0.18)
	tw.tween_callback(on_mid)
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.28)
	tw.tween_callback(func(): _fade_rect.visible = false)


func _friendly_clip_label(raw: String) -> String:
	if _clip_label_cache.has(raw):
		return str(_clip_label_cache[raw])
	var res := _friendly_clip_label_uncached(raw)
	if _clip_label_cache.size() < 256:
		_clip_label_cache[raw] = res
	return res


func _friendly_clip_label_uncached(raw: String) -> String:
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
	if raw.find("DekaRobo_Idle_Ready") >= 0: return "Trực Chiến 5 Chiến Xa"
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
	if _cinema_mode_active or is_tactical_map_open() or is_controls_help_open() or is_role_hub_open() or is_settings_open() or is_qa_panel_open():
		return
	var fp: bool = bool(status.get("is_first_person", false))
	var inside_hq: bool = (not is_mecha) and bool(hq_info.get("inside_hq", false))
	var in_elev: bool = inside_hq and bool(hq_info.get("in_elevator", false))
	var in_live_bridge: bool = (not is_mecha) and bool(bridge_info.get("in_bridge", false)) and int(bridge_info.get("form", 0)) != 0
	if _top_compass_spacer != null:
		_set_cached_vis(_top_compass_spacer, not is_mecha and fp)

	var mc_i := 1 if mouse_captured else 0
	if mc_i != _mouse_cache and _lbl_mouse_hint != null:
		_mouse_cache = mc_i
		if mouse_captured:
			_lbl_mouse_hint.text = "[TAB] THẢ CHUỘT"
			_lbl_mouse_hint.add_theme_color_override("font_color", INK_SILVER)
		else:
			_lbl_mouse_hint.text = "● CHUỘT TỰ DO"
			_lbl_mouse_hint.add_theme_color_override("font_color", SPD_GOLD)
		_mark_hud_dirty(2)

	# Giant Boss 82m True-Centered Health Bar (strictly Crimson semantic accent; auto-yields while Fleet/OPS drawer is open!)
	var show_boss := false
	if not _ops_drawer_open and not _fleet_bar_pinned and not boss_info.is_empty() and bool(boss_info.get("alive", false)) and not inside_hq and not in_live_bridge:
		var ai_on: bool = bool(boss_info.get("ai_enabled", false))
		var b_dist: float = float(boss_info.get("dist", giant_dist))
		show_boss = (is_mecha and b_dist > 0.0 and b_dist < 360.0) or ai_on or (b_dist > 0.0 and b_dist < 140.0)
	if _panel_boss_bar != null:
		_set_cached_vis(_panel_boss_bar, show_boss)
		if show_boss:
			var b_hp: float = float(boss_info.get("hp", 5000.0))
			var b_max: float = maxf(1.0, float(boss_info.get("max_hp", 5000.0)))
			var b_nm: String = str(boss_info.get("name", "ĐẠI THẦN LONG DAIJINRYUU (82M)"))
			var b_dist_i := int(float(boss_info.get("dist", giant_dist)))
			var b_ratio := b_hp / b_max
			_set_lbl(_lbl_boss_name, b_nm)
			_set_lbl(_lbl_boss_hp, "%d / %d  ·  %dm" % [int(b_hp), int(b_max), b_dist_i])
			var b_col := Color(1.0, 0.22, 0.22) if b_ratio < 0.35 else SPD_CRIMSON
			if _gauge_boss.set_values(b_hp, b_max, b_col, -1.0):
				_mark_hud_dirty(1, false)

	if not is_mecha:
		var is_dr: bool = str(status.get("hero_role", "dekamaster")) == "dekared"
		var badge_s: String = str(status.get("badge", "01" if is_dr else "100"))
		var hero_acc: Color = SPD_CRIMSON if is_dr else SPD_GOLD
		var bkey := "F|%s|%s" % [badge_s, str(boss_warn != "")]
		if bkey != _badge_cache_key:
			_badge_cache_key = bkey
			_badge_crest.badge_text = badge_s
			_badge_crest.crest_kind = "dekared" if is_dr else "dekamaster"
			_badge_crest.accent_col = hero_acc
			_badge_crest.bg_tint = Color(0.05, 0.06, 0.08, 0.98)
			_badge_crest.alert_on = (boss_warn != "")
			_badge_crest.queue_redraw()
			if _badge_role_emblem != null:
				_badge_role_emblem.set_icon("helm_01" if is_dr else "helm_100", INK_IVORY, hero_acc)
			if _ctrl_left_emblem != null:
				_ctrl_left_emblem.set_icon("helm_01" if is_dr else "helm_100", INK_IVORY, hero_acc)
			_lbl_title.add_theme_color_override("font_color", INK_IVORY)
			_mark_hud_dirty(2)
		var want_stat_bd := SPD_CRIMSON if boss_warn != "" else INK_BD_SUB
		if _stat_style.border_color != want_stat_bd:
			_stat_style.border_color = want_stat_bd
			_mark_hud_dirty(1)

		_set_lbl(_lbl_title, str(status.get("hero_title", "S.P.D. #100 · DEKAMASTER")))
		var w_drawn: bool = bool(status.get("weapon_drawn", false))
		var w_txt := str(status.get("weapon_name", "D-Sword Vega" if w_drawn else "Tay Không"))
		var c_txt := "1P Visor" if fp else "3P Hành Động"
		_set_lbl(_lbl_sub, "%s  ·  %s" % [w_txt, c_txt])
		var cur_hp: float = float(status["hp"])
		var max_hp_v: float = maxf(1.0, float(status["max_hp"]))
		var hp_col := SPD_CRIMSON if (cur_hp / max_hp_v) < 0.30 else SPD_HP_WHITE
		if _gauge_hp.set_values(cur_hp, max_hp_v, hp_col, -1.0):
			_mark_hud_dirty(1, false)
		_set_lbl(_lbl_hp, "GIÁP DEKARED" if is_dr else "GIÁP CHỈ HUY")
		_set_lbl(_lbl_hp_val, "%d / %d" % [int(cur_hp), int(max_hp_v)])

		var vg: float = float(status["vega_gauge"])
		var g_nm: String = str(status.get("gauge_name", "VEGA GAUGE"))
		var u_nm: String = str(status.get("ult_name", "VEGA IMPULSE"))
		if _gauge_energy.set_values(vg, 100.0, SPD_GOLD if vg >= 70.0 else Color(0.84, 0.72, 0.34), 0.70):
			_mark_hud_dirty(1, false)
		_set_lbl(_lbl_energy, g_nm)
		_set_lbl(_lbl_energy_val, "%d%% · [X] SẴN SÀNG" % int(vg) if vg >= 70.0 else "%d%%" % int(vg))

		if in_live_bridge:
			var f_nm := "Crawler 39.5m" if int(bridge_info.get("form", 1)) == 1 else "DekaBase Robo 75.5m"
			_set_lbl(_lbl_mode_badge, "Cầu Chỉ Huy · %s" % f_nm)
		elif inside_hq:
			var fl_clean := str(hq_info.get("floor_name", "HQ")).split(" (")[0]
			_set_lbl(_lbl_mode_badge, "HQ · %s" % fl_clean)
		else:
			_set_lbl(_lbl_mode_badge, "%s  ·  %.1f m/s" % [_friendly_clip_label(str(status["clip_name"])), float(status["speed_mps"])])

		var fsk: Dictionary = status.get("foot_skills", {})
		var tags: Array[String] = []
		if bool(status.get("freelook_active", false)):
			tags.append("CAMERA TỰ DO 360° [ALT]")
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
		if _unmanned_ai_hud_on:
			tags.append("● AI TRỐNG LÁI: BẬT [Shift+7]")
		_set_cached_vis(_lbl_buff_line, not tags.is_empty())
		if _lbl_buff_line.visible:
			_set_lbl(_lbl_buff_line, "  ·  ".join(tags))

		# Crisp 1-Line Context Key Strip (Row 2 already displays live clickable cockpit/HQ/vehicle buttons — zero redundancy!)
		if in_live_bridge:
			_set_keystrip("CẦU CHỈ HUY F5: [WASD+Shift] Đi/Chạy · [E] Ngồi Ghế / 3 Bệ Lệnh / Đổ Bộ · [P] Lái Nhanh · [Alt] Cam 360° · [F4] Sổ Tay", "")
		elif in_elev:
			_set_keystrip("THANG MÁY KÍNH: [0] Hầm B1 · [1–5] Chọn Tầng F1–F5 · [Alt] Cam 360° · [P] Buồng Lái · [TAB] Thả Chuột", "")
		elif inside_hq:
			var is_b1_now := int(hq_info.get("floor_idx", 0)) == HqWalkableInterior.FLOOR_IDX_B1
			if is_b1_now:
				_set_keystrip("HẦM B1 (5 XE): [WASD+Shift] Thăm Xe · [E] Lái #01 / Bay #02 / Mở Hầm · [5] Phóng 5 Xe · [Backspace] Hợp Thể 45M · [Alt] Cam 360°", "")
			else:
				_set_keystrip("NỘI THẤT HQ 6 TẦNG: [WASD+Shift] Đi/Chạy · [E] Cửa/Thang/Trạm · [0 / Shift+0] Xuống Hầm B1 · [P] Buồng Lái · [TAB] Chuột", "")
		elif is_dr:
			_set_keystrip("#01 DEKARED: [WASD+Shift] Chạy · [Space] Nhảy · [U/R/B/N] 4 Đòn Gun-Fu · [Ctrl] Lướt · [C] Né · [Z] Khóa 44m · [Giữ Alt] Cam 360°", "")
		else:
			_set_keystrip("#100 DEKAMASTER: [WASD+Shift] Chạy · [Space] Nhảy · [U/R/B/N] 4 Kiếm Kỹ · [Ctrl] Lướt · [C] Né · [Z] Khóa 32m · [Giữ Alt] Cam 360°", "")

		# Right sidebar `_panel_hq_floors` already provides all 6 clickable floors + live elevator tracker -> keep bottom clutter-free!
		_set_cached_vis(_panel_hq_quick_bar, false)

		# Tier 0A: Populate ALL Extra Foot Combat Moves for 1-click [+ CHIÊU ▴] Tray!
		if inside_hq or in_live_bridge:
			_sync_extra_skills_buttons("foot_hq", [
				["[E] Tương Tác", "hq_interact"],
				["[Q] Vũ Khí", "toggle_weapon"],
				["[G] Hô Danh", "skill_foot_g"],
				["[T] Hiệu Lệnh", "skill_foot_t"],
				["[H] Về Cửa HQ", "teleport_hq_door"],
				["[F5] Phim Biến Hình", "cinema_full_showcase"],
			])
		elif is_dr:
			_sync_extra_skills_buttons("foot_dr", [
				["[U] Quick-Draw", "skill_foot_u"],
				["[R] Akimbo Burst", "skill_foot_r"],
				["[B] Back-Spin 360°", "skill_foot_b"],
				["[N] Cross-Fire X", "skill_foot_n"],
				["[G] Hô Danh +35%", "skill_foot_g"],
				["[T] Ra Lệnh", "skill_foot_t"],
				["[Z] Khóa 44m", "skill_foot_lock"],
				["[Ctrl] Lướt", "skill_foot_dash"],
				["[C] Né", "skill_foot_dodge"],
			])
		else:
			_sync_extra_skills_buttons("foot_dm", [
				["[U] Cư Hợp Trảm", "skill_foot_u"],
				["[R] Thượng Trảm", "skill_foot_r"],
				["[B] Bối Trảm 360°", "skill_foot_b"],
				["[N] Cross-X", "skill_foot_n"],
				["[G] Hô Danh +35%", "skill_foot_g"],
				["[T] Hiệu Lệnh", "skill_foot_t"],
				["[Z] Khóa 32m", "skill_foot_lock"],
				["[Ctrl] Lướt", "skill_foot_dash"],
				["[C] Né", "skill_foot_dodge"],
			])

		# Tier 1: Complete 7-Slot Interactive Hero Skill Deck ([Q] Weapon Draw + LMB/RMB/F/K/J/X!)
		_set_cached_vis(_panel_skills, (not inside_hq) and (not in_live_bridge) and not fsk.is_empty())
		if _panel_skills.visible:
			var f_cd: float = float(fsk.get("f_cd", 0.0))
			var k_cd: float = float(fsk.get("k_cd", 0.0))
			var j_cd: float = float(fsk.get("j_cd", 0.0))
			var x_rdy: bool = bool(fsk.get("x_ready", false))
			var g_act: bool = bool(fsk.get("guard_active", false))
			var f_acc: Color = fsk.get("accent", hero_acc)
			var f_nm_s: String = str(fsk.get("f_name", "GUN-KATA 360°" if is_dr else "XOÁY 360°"))
			var x_nm_s: String = str(fsk.get("x_name", u_nm))
			var q_nm := ("TRA D-MAGNUM" if w_drawn else "RÚT D-MAGNUM") if is_dr else ("TRA D-SWORD" if w_drawn else "RÚT D-SWORD")
			var q_st := "ĐANG CẦM" if w_drawn else "TAY KHÔNG"
			var q_det := ("Song Súng ↔ Tay Không" if is_dr else "Kiếm Vega ↔ Tay Không")
			var lmb_det := ("Bắn 3 phát 44m · U/R/B/N" if is_dr else "4 chuỗi kiếm · U/R/B/N") if w_drawn else ("Combo 3 đòn · [Q] rút súng" if is_dr else "Quyền cước · [Q] rút kiếm")
			var rmb_nm := str(fsk.get("rmb", "PHẢN ĐẠN")) if w_drawn else ("RÚT SÚNG NHANH" if is_dr else "RÚT THỦ NHANH")
			var rmb_st := "ĐANG CHẶN!" if g_act else ("GIỮ" if w_drawn else "NHẤN")
			var rmb_det := ("Canh ≤0.38s phản xạ kích" if is_dr else "Canh ≤0.38s phản trảm") if w_drawn else ("Nhấn rút D-Magnum nhanh" if is_dr else "Nhấn rút D-Sword thủ 90°")
			var f_det := "Bắn quét vòng 360° quanh thân" if is_dr else "Lốc xoáy 360° hất tung địch"
			var x_det := "Ghép nòng đại pháo (≥70%)" if is_dr else "Sóng kiếm Vega đôi (≥70%)"
			var lmb_ic := ("gun" if is_dr else "sword") if w_drawn else "fist"
			_set_skill_card(0, true, "Q", q_nm, q_st, f_acc, true, 1.0, "toggle_weapon", false, q_det, lmb_ic)
			_set_skill_card(1, true, "LMB", str(fsk.get("lmb", "COMBO")), "SẴN SÀNG", f_acc, true, 1.0, "skill_foot_lmb", false, lmb_det, lmb_ic)
			_set_skill_card(2, true, "RMB", rmb_nm, rmb_st, SPD_GOLD if g_act else f_acc, true, 1.0, "skill_foot_rmb", g_act, rmb_det, "shield")
			_set_skill_card(3, true, "F", f_nm_s, "SẴN SÀNG" if f_cd <= 0.05 else "%.1fs" % f_cd, f_acc, f_cd <= 0.05, 1.0 - clampf(f_cd / 4.2, 0.0, 1.0), "skill_foot_f", false, f_det, "spin")
			var k_st := "BẬT %.1fs" % sb_t if sb_t > 0.05 else ("SẴN SÀNG" if k_cd <= 0.05 else "%.1fs" % k_cd)
			var k_fill := (sb_t / 9.0) if sb_t > 0.05 else (1.0 - clampf(k_cd / 16.0, 0.0, 1.0))
			_set_skill_card(4, true, "K", "FACE ON!", k_st, SPD_EMERALD, sb_t > 0.05 or k_cd <= 0.05, k_fill, "skill_foot_k", sb_t > 0.05, "Hồi +320 HP · +22% tốc độ", "badge")
			_set_skill_card(5, true, "J", "JUDGEMENT", "SẴN SÀNG" if j_cd <= 0.05 else "%.1fs" % j_cd, SPD_GOLD, j_cd <= 0.05, 1.0 - clampf(j_cd / 6.0, 0.0, 1.0), "trigger_judgement", false, "Tuyên án = 2× DMG · Đầy NL", "judge")
			_set_skill_card(6, true, "X", x_nm_s, "KHAI HỎA!" if x_rdy else "%d%%" % int(vg), SPD_GOLD, x_rdy, vg / 100.0, "trigger_vega", true, x_det, "ultimate")

		_set_cached_vis(_panel_alert, boss_warn != "")
		if boss_warn != "":
			_set_lbl(_lbl_alert, boss_warn)
		_overlay.mode_str = "FOOT_1P" if fp else "FOOT_3P"
		_overlay.hero_role = "dekared" if is_dr else "dekamaster"
		_overlay.weapon_drawn = w_drawn
		_overlay.lock_dist = lk_d
		_overlay.alert_lvl = 1.0 if boss_warn != "" else 0.0
		_radar.radar_range = 260.0 if in_live_bridge else (36.0 if inside_hq else 140.0)
	else:
		var fm: int = int(status["form"])
		var is_solo_top := (fm == 4 and bool(status.get("is_solo_car", false)))
		var vcode_top := str(status.get("vehicle_code", "01"))
		var sk_top: Dictionary = status.get("skills", {})
		var fm_acc: Color = Color(0.32, 0.78, 1.0) if fm == 5 else (sk_top.get("accent", SPD_GOLD) if fm == 4 else (SPD_CRIMSON if fm == 3 else SPD_GOLD))
		var show_al := (boss_warn != "") or bool(status["alert_active"]) or bool(status["volcanic_firing"])
		var mbkey := "M|%d|%s|%s|%s" % [fm, str(is_solo_top), vcode_top, str(show_al)]
		if mbkey != _badge_cache_key:
			_badge_cache_key = mbkey
			_badge_crest.badge_text = "HQ" if fm == 0 else ("CRW" if fm == 1 else ("88M" if fm == 2 else (("#%s" % vcode_top) if fm == 4 else ("02" if fm == 5 else "45M"))))
			_badge_crest.crest_kind = "patgyror" if fm == 5 else ("squad5" if fm == 4 else ("dekaranger" if fm == 3 else "dekabase"))
			_badge_crest.accent_col = fm_acc
			_badge_crest.bg_tint = Color(0.06, 0.06, 0.08, 0.98)
			_badge_crest.alert_on = show_al
			_badge_crest.queue_redraw()
			var m_ic := "patgyror_jet" if fm == 5 else ("pat5_star" if (fm == 3 or fm == 4) else "dekabase_mecha")
			if _badge_role_emblem != null:
				_badge_role_emblem.set_icon(m_ic, INK_IVORY, fm_acc)
			if _ctrl_left_emblem != null:
				_ctrl_left_emblem.set_icon(m_ic, INK_IVORY, fm_acc)
			_lbl_title.add_theme_color_override("font_color", INK_IVORY)
			_mark_hud_dirty(2)
		var want_m_bd := SPD_CRIMSON if show_al else INK_BD_SUB
		if _stat_style.border_color != want_m_bd:
			_stat_style.border_color = want_m_bd
			_mark_hud_dirty(1)

		_set_lbl(_lbl_title, ("S.P.D. · %s" % status["form_short"]) if (fm == 3 or fm == 4 or fm == 5) else ("DEKABASE · %s" % status["form_short"]))
		var c_txt := ""
		if fm == 4:
			if fp:
				var ccm := int(status.get("cockpit_cam_mode", 0))
				c_txt = "1P Buồng Lái #01" if ccm == 0 else ("1P Góc Vai #01" if ccm == 1 else "Góc Phim Toei #01")
			else:
				c_txt = "3P Xe #01 Solo" if is_solo_top else "3P Đội 5 Xe"
		else:
			c_txt = ("1P Lái · %s" % status["cockpit_cam"]) if fp else ("3P VTOL" if fm == 5 else ("3P Delta Squad 45M" if fm == 3 else "3P Robo Khổng Lồ"))
		if fm == 5:
			var alt_m := int(round(float(status.get("altitude_m", 0.0))))
			var cam_s5 := "1P VTOL" if fp else "3P VTOL"
			_set_lbl(_lbl_sub, "%d km/h · Cao %dm · %s" % [int(status["speed_kmh"]), alt_m, cam_s5])
		else:
			_set_lbl(_lbl_sub, "%d km/h  ·  %s" % [int(status["speed_kmh"]), c_txt])
		var m_hp: float = float(status["hp"])
		var m_max: float = maxf(1.0, float(status["max_hp"]))
		var m_hp_col := SPD_CRIMSON if (m_hp / m_max) < 0.30 else SPD_HP_WHITE
		if _gauge_hp.set_values(m_hp, m_max, m_hp_col, -1.0):
			_mark_hud_dirty(1, false)
		_set_lbl(_lbl_hp, "GIÁP PAT GYROR #02" if fm == 5 else (("GIÁP %s" % str(status.get("vehicle_short", "PATSTRIKER #01"))) if fm == 4 else ("GIÁP 5 DEKAMACHINE" if fm == 3 else "GIÁP ANUBICIUM")))
		_set_lbl(_lbl_hp_val, "%d / %d" % [int(m_hp), int(m_max)])

		var vc: float = float(status["volcanic_charge"])
		if _gauge_energy.set_values(vc, 100.0, SPD_GOLD if vc >= 40.0 else Color(0.84, 0.72, 0.34), 0.40):
			_mark_hud_dirty(1, false)
		var ult_lbl := "HỎA LỰC HQ [R]" if fm == 0 else ("EMERALD 16 [R]" if fm == 1 else ("VOLCANIC [R]" if fm == 2 else ("TUYỆT CHIÊU [R]" if fm == 4 else ("GYRO STORM [R]" if fm == 5 else "JUSTICE FLASH [R]"))))
		_set_lbl(_lbl_energy, ult_lbl)
		_set_lbl(_lbl_energy_val, "%d%% · SẴN SÀNG" % int(vc) if vc >= 40.0 else "%d%%" % int(vc))

		# Eliminate Boss distance duplication when Top-Center Boss Bar is already showing it!
		if show_boss:
			_set_lbl(_lbl_mode_badge, "Tư Thế: %s" % _friendly_clip_label(str(status["pilot_clip"])))
		else:
			var dist_str := "Boss 82m: %dm" % int(giant_dist) if giant_dist > 0.0 else "Khu Vực An Toàn"
			_set_lbl(_lbl_mode_badge, "%s · %s" % [dist_str, _friendly_clip_label(str(status["pilot_clip"]))])

		var m_tags: Array[String] = []
		if bool(status.get("freelook_active", false)):
			m_tags.append("CAMERA TỰ DO 360° [ALT]")
		if fm == 5:
			m_tags.append("CÀNG: %s" % ("THU" if bool(status.get("gear_retracted", false)) else "HẠ"))
			if bool(status.get("mach_active", false)):
				m_tags.append("MACH 295KM/H")
			var mk_t: float = float(status.get("mark_t", 0.0))
			if mk_t > 0.1:
				m_tags.append("ĐÁNH DẤU +35%% (%.1fs)" % mk_t)
			var wp_t: float = float(status.get("wapper_t", 0.0))
			if wp_t > 0.1:
				m_tags.append("CÒNG WAPPER (%.1fs)" % wp_t)
			var sk_p: Dictionary = status.get("skills", {})
			if bool(sk_p.get("shift_active", false)):
				m_tags.append("KHIÊN AEGIS [RMB]")
		elif fm == 4:
			var is_solo4 := bool(status.get("is_solo_car", false))
			var vsh4 := str(status.get("vehicle_short", "#01 PATSTRIKER"))
			var fdet4 := bool(status.get("formation_detached", false))
			var sh4_t: float = float(status.get("shield_t", 0.0))
			var mk4_t: float = float(status.get("mark_t", 0.0))
			if sh4_t > 0.1:
				m_tags.append("KHIÊN -70%% (%.1fs)" % sh4_t)
			if mk4_t > 0.1:
				m_tags.append("ĐÁNH DẤU DMG (%.1fs)" % mk4_t)
			if fp:
				m_tags.append("%s · BUỒNG LÁI 1P · [C] 3 GÓC" % vsh4)
			elif fdet4:
				m_tags.append("%s · CHẠY ĐỘC LẬP · [X] GOM ĐỘI" % vsh4)
			elif is_solo4:
				m_tags.append("%s SOLO · [V] 1P · [5] 5 XE" % vsh4)
			else:
				m_tags.append("%s · ĐỘI HÌNH 5 XE · [Backspace] 45M" % vsh4)
		elif fm == 3:
			if fp:
				m_tags.append("ĐỘI 5 XE: #01 · #02 · #03 · #04 · #05")
			var wp3_t: float = float(status.get("wapper_t", 0.0))
			if wp3_t > 0.1:
				m_tags.append("CÒNG WAPPER #02 (%.1fs)" % wp3_t)
			var sb3_t: float = float(status.get("stop_barrier_t", 0.0))
			if sb3_t > 0.1:
				m_tags.append("KHIÊN STOP #05 -70%% (%.1fs)" % sb3_t)
			var sk_d: Dictionary = status.get("skills", {})
			if bool(sk_d.get("shift_active", false)):
				m_tags.append("CHẮN GIÁP [RMB]")
		else:
			if fm == 2:
				var m_poise := int(round(float(status.get("poise", 100.0))))
				var kd_imm := float(status.get("kd_immunity_t", 0.0))
				var ctr_t := float(status.get("counter_buff_t", 0.0))
				if kd_imm > 0.1:
					m_tags.append("CHỐNG NGÃ: %.0fs" % kd_imm)
				else:
					m_tags.append("ỔN ĐỊNH: %d%%" % m_poise)
				if ctr_t > 0.1:
					m_tags.append("PHẢN +35%% (%.1fs)" % ctr_t)
				if fp:
					m_tags.append("RUNG: %s [Shift+V]" % str(status.get("bridge_shake_lbl", "PHIM")))
				else:
					m_tags.append("[J] JUDGEMENT · [Shift+R] FULL BURST")
			elif fp:
				m_tags.append("RUNG BUỒNG LÁI: %s [Shift+V]" % str(status.get("bridge_shake_lbl", "PHIM")))
			if bool(status.get("auto_turret", false)):
				m_tags.append("AI PHÁO: BẬT")
			if bool(status.get("alert_active", false)):
				m_tags.append("BÁO ĐỘNG [B]")
		if _unmanned_ai_hud_on:
			m_tags.append("● AI TRỐNG LÁI: BẬT [Shift+7]")
		_set_cached_vis(_lbl_buff_line, not m_tags.is_empty())
		if _lbl_buff_line.visible:
			_set_lbl(_lbl_buff_line, "  ·  ".join(m_tags))

		# Crisp 1-Line Context Key Strip per Mecha / Vehicle Form (Row 2 already displays live Cockpit Lights/Camera/Form buttons!)
		_set_cached_vis(_panel_hq_quick_bar, false)
		if fm == 0:
			_set_keystrip("HQ 68M: [1–3] Biến Hình · [4] Robo 45M · [5] Kho 5 Xe · [J] Judgement · [F5] Phim Biến Hình · [E/P] Rời Ghế", "")
			_sync_extra_skills_buttons("mecha_0", [
				["[J] JUDGEMENT", "trigger_judgement"],
				["[5] Kho 5 Xe", "toggle_5bay_hangar"],
				["[F5] Phim Biến Hình", "cinema_full_showcase"],
				["AI Tháp Pháo", "toggle_autoturret"],
				["[I] Còi Đội", "toggle_police_overdrive"],
			])
		elif fm == 1:
			_set_keystrip("CRAWLER 82M: [WASD] Lái · [RMB / Shift] Turbo Ram 165km/h · [Space] Phanh Neo · [V] 1P↔3P · [C] 3 Góc Lái · [TAB] Thả Chuột", "")
			_sync_extra_skills_buttons("mecha_1", [
				["[Space] Phanh Neo", "skill_mecha_jump"],
				["[J] JUDGEMENT", "trigger_judgement"],
				["[5] Phóng 5 Xe", "toggle_5bay_hangar"],
				["[F5] Phim Biến Hình", "cinema_full_showcase"],
				["[H] Thu Hồi HQ", "airdrop_or_recall"],
			])
		elif fm == 5:
			_set_keystrip("PAT GYROR #02: [WASD] Bay 6-DOF · [Space] Lên 155m · [Ctrl] Hạ · [Shift] Mach 295km/h · [6/8/9/0] Đổi 4 Xe · [Shift+X] Tách Đội · [Backspace] Hợp Thể 45M", "")
			_sync_extra_skills_buttons("mecha_5", [
				["[Backspace] Hợp Thể 45M", "toggle_gattai_split"],
				["[Shift+X] Tách/Gom Đội", "toggle_5squad_detach"],
				["[Shift+5] AI 4 Xe", "toggle_5squad_autodrive"],
				["[Shift+7] Tự Lái", "toggle_unmanned_ai_master"],
				["[6] #01 Đỏ", "pilot_vehicle_0"],
				["[8] #03 Lục", "pilot_vehicle_2"],
				["[Shift+H] Tắt 5X", "shutdown_5squad_and_45m"],
			])
		elif fm == 4:
			var vsh_k := str(status.get("vehicle_short", "#01 PATSTRIKER"))
			var det_k := bool(status.get("formation_detached", false))
			_set_keystrip("%s: [WASD] Lái · [Shift] Turbo · [Space] Drift · [6–0] Đổi 5 Xe · [X] %s · [Backspace] Hợp Thể 45M · [Shift+H] Tắt 5X" % [vsh_k, "Gom Đội V" if det_k else "Tách Đội 1 Xe"], "")
			_sync_extra_skills_buttons("mecha_4_%s" % ("det" if det_k else "v"), [
				["[Backspace] Hợp Thể 45M", "toggle_gattai_split"],
				["[X] Gom Đội V" if det_k else "[X] Tách Đội", "toggle_5squad_detach"],
				["[Shift+5] AI 5 Xe", "toggle_5squad_autodrive"],
				["[7] Bay #02", "pilot_vehicle_1"],
				["[Shift+H] Tắt & Thu Kho", "shutdown_5squad_and_45m"],
			])
		elif fm == 3:
			_set_keystrip("DEKARANGER 45M: [WASD+Shift] Chạy · [RMB] Chắn/Phản · [G] Wapper #02 · [U] Khiên STOP #05 · [Shift+R] Song Hợp Kích 2 Robot · [Backspace] Tách 5 Xe", "")
			_sync_extra_skills_buttons("mecha_3", [
				["[Shift+R] Hợp Kích 2 Robot", "skill_dual_sync"],
				["[J] JUDGEMENT", "trigger_judgement"],
				["[Y] Hô Danh 45M", "skill_dkr_y"],
				["[Space] Nhảy Phản Lực", "skill_mecha_jump"],
				["[Backspace] Tách 5 Xe", "toggle_gattai_split"],
				["[Shift+H] Tắt & Về Kho", "shutdown_5squad_and_45m"],
			])
		else:
			_set_keystrip("ROBO 88.5M: [WASD] Đi · [LMB] Đánh/Pháo · [RMB] Giữ Khiên / Nhấp Húc Giáp · [V] 1P↔3P · [C] 3 Góc Lái · [TAB] Thả Chuột", "")
			_sync_extra_skills_buttons("mecha_2", [
				["[Shift+R] FULL BURST", "skill_mecha_full_burst"],
				["[Shift+Q] Dây Cáp", "skill_mecha_catch_rope"],
				["[O] Đá 12.600T", "skill_mecha_kick"],
				["[H] Song Quyền", "skill_mecha_hammer"],
				["[Shift+F] Dậm Đất", "skill_mecha_stomp"],
				["[Shift+G] Gầm Roar", "skill_mecha_roar"],
				["[Shift+H] Húc Giáp", "skill_mecha_shield_bash"],
				["[Shift+T] Húc Đầu", "skill_mecha_headbutt"],
				["[Shift+Z] Quỳ Bắn", "skill_mecha_knee_drop"],
				["[J] Judgement", "trigger_judgement"],
				["[Shift+Y] Hô Danh", "skill_mecha_salute"],
				["[Space] Nhảy", "skill_mecha_jump"],
			])

		# Tier 1: Interactive Sumi-Ink Mecha Skill Cards with Vector Icons & Detailed Move Descriptions!
		var sk: Dictionary = status.get("skills", {})
		_set_cached_vis(_panel_skills, not sk.is_empty())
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

			if fm == 5:
				var q_cd5: float = float(sk.get("q_cd", 0.0))
				var f_cd5: float = float(sk.get("f_cd", 0.0))
				var a_cd5: float = float(sk.get("alt_cd", 0.0))
				var t_cd5: float = float(sk.get("t_cd", 0.0))
				_set_skill_card(0, true, "LMB", "GYRO VULCAN", "SONG PHÁO", acc, true, 1.0, "skill_pg_lmb", false, "Song pháo mũi tự dẫn đường", "gun")
				_set_skill_card(1, true, "RMB", "KHIÊN PHẢN ĐÒN", sh_st, SPD_GOLD if sh_act else acc, true, 1.0, "skill_pg_rmb_pulse", sh_act, "<=0.42s: 0 DMG + Phản", "shield")
				_set_skill_card(2, true, "Q", "6 PAT-MISSILE", "SẴN SÀNG" if q_cd5 <= 0.05 else "%.1fs" % q_cd5, acc, q_cd5 <= 0.05, 1.0 - clampf(q_cd5 / 4.6, 0.0, 1.0), "skill_pg_q", false, "6 tên lửa cong tự tìm địch", "missile")
				_set_skill_card(3, true, "F", "GYRO WAPPER", "SẴN SÀNG" if f_cd5 <= 0.05 else "%.1fs" % f_cd5, SPD_GOLD if f_cd5 <= 0.05 else acc, f_cd5 <= 0.05, 1.0 - clampf(f_cd5 / 7.5, 0.0, 1.0), "skill_pg_f", false, "Còng S.P.D. khóa & phá Boss", "laser")
				_set_skill_card(4, true, "X", "BARREL ROLL", "SẴN SÀNG" if a_cd5 <= 0.05 else "%.1fs" % a_cd5, acc, a_cd5 <= 0.05, 1.0 - clampf(a_cd5 / 2.2, 0.0, 1.0), "skill_pg_alt", false, "Lộn nhào 360° bất tử né đòn", "spin")
				_set_skill_card(5, true, "T", "ĐÈN PHA QUÉT", "SẴN SÀNG" if t_cd5 <= 0.05 else "%.1fs" % t_cd5, acc, t_cd5 <= 0.05, 1.0 - clampf(t_cd5 / 8.0, 0.0, 1.0), "skill_pg_t", false, "Choáng & dấu +35% DMG", "siren")
				_set_skill_card(6, true, "R", "GYRO STORM!", r_st, SPD_GOLD, r_rdy, vc / 100.0, "skill_pg_r", true, "3× Rotor · Beam · 12 Tên lửa", "ultimate")
			elif fm == 4:
				var det4 := bool(sk.get("formation_detached", false))
				var sp_cd4: float = float(sk.get("special_cd", 0.0))
				var q_max4: float = maxf(1.0, float(sk.get("q_max", 4.5)))
				var f_cd4: float = float(sk.get("f_cd", 0.0))
				var f_max4: float = maxf(1.0, float(sk.get("f_max", 5.5)))
				var t_cd4: float = float(sk.get("t_cd", 0.0))
				var t_max4: float = maxf(1.0, float(sk.get("t_max", 8.0)))
				var t_act4: bool = bool(sk.get("t_active", false))
				var r_rdy4: bool = bool(sk.get("r_ready", false))
				var v_wep4 := str(sk.get("weapon_name", "SONG PHÁO MŨI"))
				var v_wdesc4 := str(sk.get("weapon_desc", "Song pháo plasma mũi xe"))
				var v_spc4 := str(sk.get("special_name", "STRIKER RAIL 4×"))
				var v_sdesc4 := str(sk.get("special_desc", "Khai hỏa chiêu chiến thuật"))
				var v_fn4 := str(sk.get("f_name", "TURBO RAM"))
				var v_fd4 := str(sk.get("f_desc", "Xung kích chiến thuật"))
				var v_tn4 := str(sk.get("t_name", "HỖ TRỢ"))
				var v_td4 := str(sk.get("t_desc", "Kỹ năng hỗ trợ phòng thủ"))
				var v_rn4 := str(sk.get("r_name", "TUYỆT CHIÊU!"))
				var v_rd4 := str(sk.get("r_desc", "Hỏa lực cực đại (>=40%)"))
				_set_skill_card(0, true, "LMB", v_wep4, "KHAI HỎA", acc, true, 1.0, "skill_car_lmb", false, v_wdesc4, "gun")
				_set_skill_card(1, true, "Q", v_spc4, "SẴN SÀNG" if sp_cd4 <= 0.05 else "%.1fs" % sp_cd4, acc, sp_cd4 <= 0.05, 1.0 - clampf(sp_cd4 / q_max4, 0.0, 1.0), "skill_car_q", false, v_sdesc4, "missile")
				_set_skill_card(2, true, "F", v_fn4, "SẴN SÀNG" if f_cd4 <= 0.05 else "%.1fs" % f_cd4, acc, f_cd4 <= 0.05, 1.0 - clampf(f_cd4 / f_max4, 0.0, 1.0), "skill_car_f", false, v_fd4, "spin")
				_set_skill_card(3, true, "T", v_tn4, "ĐANG BẬT" if t_act4 else ("SẴN SÀNG" if t_cd4 <= 0.05 else "%.1fs" % t_cd4), SPD_GOLD if t_act4 else acc, t_cd4 <= 0.05 or t_act4, 1.0 if t_act4 else (1.0 - clampf(t_cd4 / t_max4, 0.0, 1.0)), "skill_car_t", t_act4, v_td4, "shield")
				_set_skill_card(4, true, "R", v_rn4, "KHAI HỎA!" if r_rdy4 else "%d%%" % int(vc), SPD_GOLD, r_rdy4, vc / 100.0, "skill_car_r", true, v_rd4, "ultimate")
				_set_skill_card(5, true, "X", "GOM ĐỘI V" if det4 else "TÁCH 1 XE", "ĐỘC LẬP" if det4 else "ĐỘI 5 XE", SPD_STEEL if det4 else acc, true, 1.0, "toggle_5squad_detach", det4, "Tách 1 xe ↔ Gom đội 5 xe", "drive")
				_set_skill_card(6, true, "Backspace", "TOKUSOU GATTAI!", "HỢP THỂ 45M", SPD_GOLD, true, 1.0, "toggle_gattai_split", false, "Hợp thể 5 xe -> 45M [Shift+C]", "badge")
			elif fm == 3:
				var f_cd3: float = float(sk.get("f_cd", 0.0))
				var g_cd3: float = float(sk.get("g_cd", 0.0))
				var u_cd3: float = float(sk.get("u_cd", 0.0))
				var u_act3: bool = bool(sk.get("u_active", false))
				var t_cd3: float = float(sk.get("t_cd", 0.0))
				var gu_st3 := "KHIÊN BẬT" if u_act3 else ("SẴN SÀNG" if g_cd3 <= 0.05 else "%.1fs" % g_cd3)
				_set_skill_card(0, true, "LMB", "KIẾM PHÁN QUYẾT", "3 ĐÒN", acc, true, 1.0, "skill_dkr_lmb", false, "Chuỗi 3 nhát Judgment Sword", "sword")
				_set_skill_card(1, true, "RMB", "KHIÊN PHẢN ĐÒN", sh_st, SPD_GOLD if sh_act else acc, true, 1.0, "skill_dkr_rmb_pulse", sh_act, "<=0.42s = 0 DMG + Phản đòn", "shield")
				_set_skill_card(2, true, "Q", "SIGNAL CANNON", q_st, acc, q_cd <= 0.05, q_fill, "skill_dkr_q", false, "Đại pháo tín hiệu 3 màu (#05)", "gun")
				_set_skill_card(3, true, "F", "ĐÁ XOÁY 360°", "SẴN SÀNG" if f_cd3 <= 0.05 else "%.1fs" % f_cd3, acc, f_cd3 <= 0.05, 1.0 - clampf(f_cd3 / 3.6, 0.0, 1.0), "skill_dkr_f", false, "Đá lốc xoáy quét rộng (#03)", "spin")
				_set_skill_card(4, true, "G / U", "WAPPER / STOP", gu_st3, SPD_GOLD if u_act3 else Color(0.32, 0.94, 1.0), g_cd3 <= 0.05 or u_act3, 1.0 if u_act3 else (1.0 - clampf(g_cd3 / 7.5, 0.0, 1.0)), "skill_dkr_g", u_act3, "Còng #02 · RMB: Khiên #05", "shield", "skill_dkr_u")
				_set_skill_card(5, true, "T", "PATARMOR FLASH", "SẴN SÀNG" if t_cd3 <= 0.05 else "%.1fs" % t_cd3, acc, t_cd3 <= 0.05, 1.0 - clampf(t_cd3 / 6.5, 0.0, 1.0), "skill_dkr_t", false, "Đèn pha #04 choáng quái", "siren")
				_set_skill_card(6, true, "R / Shift+R", "JUSTICE FLASH", r_st, SPD_GOLD, r_rdy, vc / 100.0, "skill_dkr_r", true, "Justice Flash · Shift+R: Hợp Kích", "ultimate", "skill_dual_sync")
			elif fm == 2:
				var f_t: float = float(sk.get("f_cd", 0.0))
				var u_t: float = float(sk.get("u_cd", 0.0))
				var t_t: float = float(sk.get("t_cd", 0.0))
				var cr_t: float = float(sk.get("catch_rope_cd", 0.0))
				var bash_t: float = float(sk.get("bash_cd", 0.0))
				var rmb_st := "KHIÊN BẬT" if sh_act else ("HÚC %.1fs" % bash_t if bash_t > 0.05 else "GIỮ / NHẤP")
				var q_lbl_2 := q_st if q_cd > 0.05 else ("CÁP %.1fs" % cr_t if cr_t > 0.05 else "SẴN SÀNG")
				var full_rdy: bool = bool(sk.get("full_ready", vc >= 80.0))
				var r_sub_2 := "FULL BURST!" if full_rdy else ("KHAI HỎA!" if r_rdy else "%d%%" % int(vc))
				_set_skill_card(0, true, "LMB", "ĐÁNH / PHÁO TAY", "CẬN / XA", acc, true, 1.0, "skill_mecha_lmb", false, "Gần: Combo 5 · Xa: Pháo ngón", "fist")
				_set_skill_card(1, true, "RMB", "KHIÊN & HÚC GIÁP", rmb_st, SPD_GOLD if sh_act else acc, sh_act or bash_t <= 0.05, 1.0 if sh_act else (1.0 - clampf(bash_t / 3.2, 0.0, 1.0)), "skill_mecha_shield_bash", sh_act, "Giữ: Khiên 0 DMG · Nhấp: Húc", "shield", "skill_mecha_shift_pulse")
				_set_skill_card(2, true, "Q", "10 TÊN LỬA NGÓN", q_lbl_2, acc, q_cd <= 0.05, q_fill, "skill_mecha_q", false, "10 Tên lửa · Shift+Q: Dây Cáp", "missile", "skill_mecha_catch_rope")
				_set_skill_card(3, true, "F", "SONG LASER GỐI", "%.1fs" % f_t if f_t > 0.05 else "SẴN SÀNG", acc, f_t <= 0.05, 1.0 - clampf(f_t / 4.5, 0.0, 1.0), "skill_mecha_f", false, "Laser Gối · Shift+F: Dậm Đất", "laser", "skill_mecha_stomp")
				_set_skill_card(4, true, "U", "PHÁO VAI RUBY", "%.1fs" % u_t if u_t > 0.05 else "SẴN SÀNG", acc, u_t <= 0.05, 1.0 - clampf(u_t / 5.0, 0.0, 1.0), "skill_mecha_u", false, "Pháo Vai · Shift+U: Thế Chiến", "missile", "skill_mecha_intro")
				_set_skill_card(5, true, "T", "LASER MẮT ĐỎ", "%.1fs" % t_t if t_t > 0.05 else "SẴN SÀNG", acc, t_t <= 0.05, 1.0 - clampf(t_t / 3.5, 0.0, 1.0), "skill_mecha_t", false, "Tia Mắt · Shift+T: Húc Đầu", "laser", "skill_mecha_headbutt")
				_set_skill_card(6, true, "R", "VOLCANIC BUSTER", r_sub_2, SPD_GOLD, r_rdy, vc / 100.0, "skill_mecha_r", true, "60M-HP (40%) · Shift+R: Full 80%", "ultimate", "skill_mecha_full_burst")
			else:
				var lmb_d0 := "Tháp pháo phòng thủ HQ" if fm == 0 else "Loạt đại bác 4×4 Crawler"
				var q_d0 := "Khiên Aegis chống đạn 6s" if fm == 0 else "8 tên lửa dẫn đường tầm xa"
				var sh_d0 := "Giữ tự hồi giáp HQ [Shift]" if fm == 0 else "Giữ tăng tốc 165km/h [Shift]"
				var r_d0 := "Toàn hỏa lực căn cứ (>=40%)" if fm == 0 else "16 nòng Emerald (>=40%)"
				_set_skill_card(0, true, "LMB", str(sk.get("lmb", "")), "SẴN SÀNG", acc, true, 1.0, "skill_mecha_lmb", false, lmb_d0, "gun")
				_set_skill_card(1, true, "RMB", str(sk.get("shift_name", "")), sh_st, SPD_GOLD if sh_act else acc, true, 1.0, "skill_mecha_shift_pulse", sh_act, sh_d0, "shield" if fm == 0 else "drive")
				_set_skill_card(2, true, "Q", str(sk.get("q_name", "")), q_st, acc, q_cd <= 0.05 or q_act, q_fill, "skill_mecha_q", q_act, q_d0, "shield" if fm == 0 else "missile")
				_set_skill_card(3, true, "R", str(sk.get("r_name", "")), r_st, SPD_GOLD, r_rdy, vc / 100.0, "skill_mecha_r", true, r_d0, "ultimate")
				_set_skill_card(4, true, "J", "JUDGEMENT", "PHÁN XÉT", SPD_GOLD, true, 1.0, "trigger_judgement", false, "Xét xử Boss (X = 2× +100%)", "judge")
				_set_skill_card(5, true, "5", "MỞ KHO 5 XE", "CỬA SƯỜN" if fm == 0 else "5 VỎ SÒ", acc, true, 1.0, "toggle_5bay_hangar", false, "Phóng / Thu hồi 5 DekaMachine", "badge")
				_set_skill_card(6, true, "V", "BUỒNG LÁI 1P", "1P F5" if fp else "3P NGOÀI", SPD_GOLD if fp else acc, true, 1.0, "toggle_cam", fp, "Đổi Buồng Lái 1P ↔ 3P", "cam")

		_set_cached_vis(_panel_alert, show_al)
		if boss_warn != "":
			_set_lbl(_lbl_alert, boss_warn)
		elif bool(status.get("volcanic_firing", false)):
			_set_lbl(_lbl_alert, "BÁO ĐỘNG ĐỎ S.P.D. · %s ĐANG KHAI HỎA!" % ult_lbl)
		elif show_al:
			_set_lbl(_lbl_alert, "CẢNH BÁO TÁC CHIẾN S.P.D. · BÁO ĐỘNG KHẨN CẤP ĐANG BẬT!")
		var is_cmd_cam: bool = str(status.get("cockpit_cam", "")).find("GHẾ CHỈ HUY") >= 0
		var is_toei_portrait: bool = (fp and int(status.get("cockpit_cam_mode", 0)) == 2)
		var in_cutin: bool = bool(status.get("in_cutin", false)) or is_toei_portrait
		_overlay.mode_str = "NONE" if in_cutin else (("FOOT_3P" if is_cmd_cam else "MECHA_1P") if fp else "MECHA_3P")
		_overlay.mecha_form = fm
		_overlay.alert_lvl = 1.0 if show_al else 0.0
		_radar.radar_range = 620.0 if (fm == 4 or fm == 5) else 480.0

	_set_lbl(_lbl_radar_hdr, "RADAR · %dm" % int(_radar.radar_range))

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
			var short_fl := ["F1 Sảnh An Ninh", "F2 Kho Kỹ Thuật", "F3 DekaRoom", "F4 Sảnh Kính", "F5 Buồng Lái", "B1 Kho 5 Xe"]
			var display_order := [4, 3, 2, 1, 0, 5]
			_lbl_hq_title.text = "THANG MÁY: %dm" % cab_i if e_mov else "NỘI THẤT HQ 6 TẦNG"
			for row_i in 6:
				var fi: int = display_order[row_i]
				var mark_p := "▶ " if fi == p_fl else "  "
				var mark_e := " [TM]" if (fi == e_fl and not e_mov) else (" [TM...]" if (e_mov and fi == e_tgt) else "")
				var rb_f: Button = _btn_hq_rows[row_i]
				rb_f.text = "%s%s%s" % [mark_p, short_fl[fi], mark_e]
				_style_seg_btn(rb_f, fi == p_fl, SPD_GOLD if fi != 5 else SPD_STEEL)
				if fi != p_fl:
					rb_f.add_theme_color_override("font_color", Color(0.38, 0.92, 1.0) if fi == 5 else Color(0.76, 0.88, 0.98))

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

	_set_cached_vis(_panel_prompt, prompt_txt != "")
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

	# Context-smart labels for Bottom-Left Virtual Movement Pad (only updates on mode change -> 0 allocs!)
	var mp_mk := "M%d" % int(status.get("form", 0)) if is_mecha else "FOOT"
	if _mobile_ui_active and mobile_controls != null:
		if _panel_skills != null and _panel_skills.visible:
			_panel_skills.visible = false
		if _panel_move_pad != null and _panel_move_pad.visible:
			_panel_move_pad.visible = false
		if _rtl_controls_l1 != null and _rtl_controls_l1.visible:
			_rtl_controls_l1.visible = false
		if _rtl_controls_l2 != null and _rtl_controls_l2.visible:
			_rtl_controls_l2.visible = false
		var m_mode_key := ""
		if not is_mecha:
			if inside_hq or in_live_bridge:
				m_mode_key = "FOOT_HQ"
			elif str(status.get("hero_role", "dekamaster")) == "dekared":
				m_mode_key = "FOOT_DR"
			else:
				m_mode_key = "FOOT_DM"
		else:
			m_mode_key = "MECHA_%d" % int(status.get("form", 0))
		mobile_controls.apply_mode(m_mode_key, status)
	if mp_mk != _move_pad_mode_key and _move_pad_btns.size() >= 9:
		_move_pad_mode_key = mp_mk
		var b_q: Button = _move_pad_btns["Q"]
		var b_e: Button = _move_pad_btns["E"]
		var b_sh: Button = _move_pad_btns["SHIFT"]
		var b_sp: Button = _move_pad_btns["SPACE"]
		var b_ct: Button = _move_pad_btns["CTRL"]
		if mp_mk == "M5":
			b_q.text = "[Q] T.LỬA"; b_e.text = "[E] RỜI LÁI"; b_sh.text = "MACH"; b_sp.text = "BAY LÊN"; b_ct.text = "HẠ ĐỘ"
		elif mp_mk == "M4":
			b_q.text = "[Q] CHIÊU"; b_e.text = "[E] RỜI LÁI"; b_sh.text = "TURBO"; b_sp.text = "DRIFT"; b_ct.text = "CTRL"
		elif mp_mk == "M3":
			b_q.text = "[Q] PHÁO"; b_e.text = "[E] RỜI LÁI"; b_sh.text = "CHẠY"; b_sp.text = "NHẢY"; b_ct.text = "CTRL"
		elif mp_mk == "M1":
			b_q.text = "[Q] T.LỬA"; b_e.text = "[E] GHẾ"; b_sh.text = "TURBO"; b_sp.text = "NEO"; b_ct.text = "CTRL"
		elif mp_mk == "M2":
			b_q.text = "[Q] T.LỬA"; b_e.text = "[E] GHẾ"; b_sh.text = "KHIÊN"; b_sp.text = "NHẢY"; b_ct.text = "HÚC"
		elif mp_mk == "M0":
			b_q.text = "[Q] KHIÊN"; b_e.text = "[E] GHẾ"; b_sh.text = "SỬA"; b_sp.text = "SPACE"; b_ct.text = "CTRL"
		else:
			b_q.text = "[Q] VŨ KHÍ"; b_e.text = "[E] T.TÁC"; b_sh.text = "CHẠY"; b_sp.text = "NHẢY"; b_ct.text = "LƯỚT"
		_mark_hud_dirty(2)

	_radar.player_pos = player_pos
	_radar.player_yaw = player_yaw
	_radar.blips = blips


func trigger_action_cinema_bars(hold_s: float) -> void:
	## Smoothly slides in slim theatrical 2.35:1 letterbox bars behind HUD during giant mecha finishers (hold_s <= 0 cancels immediately!)
	if hold_s <= 0.0:
		_action_cinema_t = 0.0
		return
	if not _action_cinema_bars_enabled or _cinema_mode_active or is_role_hub_open():
		return
	_action_cinema_t = maxf(_action_cinema_t, maxf(hold_s, 0.45))


func _process(delta: float) -> void:
	_pulse_time += delta
	if is_qa_panel_open():
		_qa_info_accum += delta
		if _qa_info_accum >= 0.25:
			_qa_info_accum = 0.0
			_refresh_qa_live_label()
	if _fps_pill_enabled or is_settings_open():
		_fps_pill_accum += delta
		if _fps_pill_accum >= 0.25:
			_fps_pill_accum = 0.0
			var fps_i := int(Engine.get_frames_per_second())
			var ms_f := (1000.0 / maxf(1.0, float(fps_i))) if fps_i > 0 else 0.0
			var vram_f := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0
			if _fps_pill_enabled and _lbl_fps_pill != null and _panel_fps_pill != null:
				_panel_fps_pill.visible = not is_settings_open() and not _cinema_mode_active
				if _panel_fps_pill.visible:
					_lbl_fps_pill.text = "%d FPS · %.1fms · %.0fMB" % [fps_i, ms_f, vram_f]
					_lbl_fps_pill.add_theme_color_override("font_color", SPD_EMERALD if fps_i >= 90 else (SPD_GOLD if fps_i >= 55 else Color(1.0, 0.46, 0.42)))
			if is_settings_open() and settings_modal != null:
				settings_modal.update_live_perf_label(fps_i, ms_f, vram_f)
	# Smooth theatrical 2.35:1 cinema letterbox slide-in/out (~0.23s cubic ease-out, zero harsh pop!)
	var target_b := 1.0 if _cinema_mode_active else 0.0
	if absf(_cinema_bar_blend - target_b) > 0.001:
		_cinema_bar_blend = move_toward(_cinema_bar_blend, target_b, minf(delta, 0.05) * 4.4)
		_update_cinema_letterbox_bars()
	if _action_cinema_t > 0.0:
		_action_cinema_t = maxf(0.0, _action_cinema_t - delta)
	var want_ab := 1.0 if (_action_cinema_bars_enabled and _action_cinema_t > 0.0 and not _cinema_mode_active and not is_role_hub_open() and not is_settings_open()) else 0.0
	if absf(_action_cinema_blend - want_ab) > 0.002:
		_action_cinema_blend = move_toward(_action_cinema_blend, want_ab, minf(delta, 0.05) * (5.2 if want_ab > 0.5 else 3.4))
		var e_ab := _action_cinema_blend * _action_cinema_blend * (3.0 - 2.0 * _action_cinema_blend)
		var vp_ab := get_viewport()
		var bar_px := (vp_ab.get_visible_rect().size.y * 0.072 if vp_ab != null else 76.0) * e_ab
		var ab_vis := e_ab > 0.01
		if _action_bar_top != null:
			_action_bar_top.visible = ab_vis
			_action_bar_top.offset_top = 0.0
			_action_bar_top.offset_bottom = bar_px
		if _action_bar_bot != null:
			_action_bar_bot.visible = ab_vis
			_action_bar_bot.offset_top = -bar_px
			_action_bar_bot.offset_bottom = 0.0
		if _gameplay_hud_root != null:
			_gameplay_hud_root.modulate.a = lerpf(1.0, 0.55, e_ab)
	var hud_live := not is_tactical_map_open() and not is_controls_help_open() and not is_role_hub_open() and not is_settings_open() and not is_qa_panel_open() and not _cinema_mode_active
	if mobile_controls != null:
		mobile_controls.is_modal_blocked = not hud_live
		mobile_controls.allow_hub_orbit = is_role_hub_open()
		var want_mc_vis := _mobile_ui_active and hud_live
		if mobile_controls.visible != want_mc_vis:
			mobile_controls.visible = want_mc_vis
			if not want_mc_vis:
				mobile_controls.release_all_touches()
	if hud_live:
		if _panel_move_pad != null and _panel_move_pad.visible and _move_pad_btns.size() >= 7:
			var mk := 0
			if is_key_down(KEY_W) or Input.is_key_pressed(KEY_UP): mk |= 1
			if is_key_down(KEY_A) or Input.is_key_pressed(KEY_LEFT): mk |= 2
			if is_key_down(KEY_S) or Input.is_key_pressed(KEY_DOWN): mk |= 4
			if is_key_down(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mk |= 8
			if is_key_down(KEY_SHIFT): mk |= 16
			if is_key_down(KEY_SPACE): mk |= 32
			if is_key_down(KEY_CTRL): mk |= 64
			if mk != _move_pad_mask:
				_move_pad_mask = mk
				_style_seg_btn(_move_pad_btns["W"], (mk & 1) != 0, SPD_GOLD)
				_style_seg_btn(_move_pad_btns["A"], (mk & 2) != 0, SPD_GOLD)
				_style_seg_btn(_move_pad_btns["S"], (mk & 4) != 0, SPD_GOLD)
				_style_seg_btn(_move_pad_btns["D"], (mk & 8) != 0, SPD_GOLD)
				_style_seg_btn(_move_pad_btns["SHIFT"], (mk & 16) != 0, SPD_STEEL)
				_style_seg_btn(_move_pad_btns["SPACE"], (mk & 32) != 0, SPD_GOLD)
				_style_seg_btn(_move_pad_btns["CTRL"], (mk & 64) != 0, SPD_STEEL)
				_mark_hud_dirty(2, true)
		if _gauge_hp != null and _gauge_hp.step_gauge(delta, 0.0):
			_mark_hud_dirty(1, false)
		if _gauge_energy != null and _gauge_energy.step_gauge(delta, 0.0):
			_mark_hud_dirty(1, false)
		if _gauge_boss != null and _panel_boss_bar != null and _panel_boss_bar.visible and _gauge_boss.step_gauge(delta, 0.0):
			_mark_hud_dirty(1, false)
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
	if _pulse_overlay != null:
		_pulse_rects_buf.clear()
		if hud_live:
			if _panel_stat != null and _panel_stat.visible and _gauge_energy != null and _gauge_energy.threshold_ratio > 0.0 and (_gauge_energy.value / maxf(1.0, _gauge_energy.max_value)) >= _gauge_energy.threshold_ratio:
				_pulse_rects_buf.append(_gauge_energy.get_global_rect())
			if _panel_skills != null and _panel_skills.visible:
				for sd in _skill_cards:
					if bool(sd.get("pulsing", false)):
						var sc: PanelContainer = sd["card"]
						if sc != null and sc.visible:
							_pulse_rects_buf.append(sc.get_global_rect())
		if _pulse_rects_buf.is_empty():
			if _pulse_overlay.visible:
				_pulse_overlay.visible = false
				_pulse_overlay.pulse_rects.clear()
		else:
			_pulse_overlay.visible = true
			_pulse_overlay.pulse_rects = _pulse_rects_buf
			_pulse_overlay.pulse_alpha = 0.5 + 0.5 * sin(_pulse_time * 6.0)
			_pulse_overlay.queue_redraw()
	if _voice_timer > 0.0:
		_voice_timer -= delta
		if _voice_timer <= 0.0:
			_set_cached_vis(_panel_voice, false)
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0
			_combo_dmg = 0.0
			_lbl_combo.text = ""
			_panel_combo.visible = false
	if _hud_cache_vp != null:
		# Viewport size sync is driven by main viewport `size_changed` signal -> zero per-frame OS DisplayServer IPC!
		if _hud_vp_telemetry_cd > 0.0:
			_hud_vp_telemetry_cd = maxf(0.0, _hud_vp_telemetry_cd - delta)
		if _hud_vp_telemetry_pending and _hud_vp_telemetry_cd <= 0.0:
			_hud_vp_telemetry_pending = false
			_hud_vp_telemetry_cd = 0.20
			_hud_vp_dirty_frames = maxi(_hud_vp_dirty_frames, 1)
		if _hud_vp_dirty_frames > 0 and _gameplay_hud_root != null and _gameplay_hud_root.visible:
			_hud_cache_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			_hud_vp_dirty_frames -= 1
		elif _hud_cache_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_hud_cache_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
