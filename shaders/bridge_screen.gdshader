shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Shader Màn Hình Chiến Thuật Phòng Chỉ Huy DekaBase (SPD Command Room - QuadMesh UV 0..1)
// screen_mode: 0 = Radar & Bản đồ Đô thị | 1 = Biểu đồ Năng lượng & 3 Hình thái | 2 = Bảng Sơ tán & Sóng Loa PA | 3 = Khóa Mục tiêu Volcanic Core
uniform int screen_mode = 0;
uniform float alert_level : hint_range(0.0, 1.0) = 0.0;
uniform float power_level : hint_range(0.0, 1.0) = 0.4;

void fragment() {
	vec2 uv = UV;
	// Khung viền màn hình mảnh & lưới quét nhẹ
	float border_x = smoothstep(0.0, 0.025, uv.x) * smoothstep(1.0, 0.975, uv.x);
	float border_y = smoothstep(0.0, 0.04, uv.y) * smoothstep(1.0, 0.96, uv.y);
	float inside = border_x * border_y;
	float scan = 0.90 + 0.10 * sin(uv.y * 140.0 + TIME * 4.0);

	vec3 bg_norm = vec3(0.02, 0.07, 0.14);
	vec3 bg_alert = vec3(0.15, 0.025, 0.03);
	vec3 bg = mix(bg_norm, bg_alert, alert_level * (0.55 + 0.45 * sin(TIME * 7.5)));

	vec3 c_main = mix(vec3(0.14, 0.80, 1.0), vec3(1.0, 0.28, 0.20), alert_level * 0.75);
	vec3 c_gold = vec3(1.0, 0.82, 0.22);
	vec3 c_ok   = vec3(0.22, 0.96, 0.56);

	vec3 col = bg;

	// Lưới tọa độ nền tinh tế
	vec2 grid = abs(fract(uv * vec2(10.0, 6.0)) - 0.5);
	float g_line = max(smoothstep(0.47, 0.495, grid.x), smoothstep(0.46, 0.495, grid.y));
	col += c_main * g_line * 0.14;

	if (screen_mode == 0) {
		// Radar chiến thuật quét 360° + chấm mục tiêu đô thị
		vec2 p = (uv - vec2(0.32, 0.50)) * vec2(1.55, 1.0);
		float r = length(p);
		float rings = smoothstep(0.015, 0.0, abs(r - 0.16)) + smoothstep(0.015, 0.0, abs(r - 0.30)) + smoothstep(0.015, 0.0, abs(r - 0.43));
		float ang = atan(p.y, p.x);
		float sweep_ang = mod(-TIME * 2.2, 6.28318) - 3.14159;
		float d_ang = mod(ang - sweep_ang + 6.28318, 6.28318);
		float sweep = smoothstep(0.95, 0.0, d_ang) * step(r, 0.43);
		float cross_l = (smoothstep(0.008, 0.0, abs(p.x)) + smoothstep(0.008, 0.0, abs(p.y))) * step(r, 0.43);
		col += c_main * (rings * 0.85 + sweep * 0.55 + cross_l * 0.30);

		// Cột thông số bên phải radar
		if (uv.x > 0.64 && uv.x < 0.94 && uv.y > 0.18 && uv.y < 0.84) {
			float row = fract(uv.y * 9.0);
			float row_id = floor(uv.y * 9.0);
			float bar_len = 0.35 + 0.55 * fract(sin(row_id * 19.3 + floor(TIME * 2.0) * 0.15) * 437.5);
			float bar = step(0.28, row) * step(row, 0.72) * step((uv.x - 0.64) / 0.30, bar_len);
			col += mix(c_main, c_gold, step(5.5, row_id)) * bar * 0.85;
		}
		// Chấm mục tiêu đỏ nhấp nháy
		float blip = smoothstep(0.035, 0.012, length(p - vec2(0.18, 0.12)));
		col += mix(c_gold, vec3(1.0, 0.22, 0.18), 0.5 + 0.5 * sin(TIME * 9.0)) * blip * 1.4;
	} else if (screen_mode == 1) {
		// Biểu đồ công suất lò phản ứng & cột trạng thái 12.000 tấn
		float bx = uv.x * 12.0;
		float bid = floor(bx);
		float bf = fract(bx);
		float h = clamp(0.24 + 0.48 * power_level + 0.20 * sin(TIME * 3.4 + bid * 0.85), 0.12, 0.90);
		float bar = step(0.18, bf) * step(bf, 0.82) * step(0.12, uv.y) * step(uv.y, h);
		vec3 bcol = mix(c_main, c_gold, smoothstep(0.45, 0.82, uv.y));
		bcol = mix(bcol, vec3(1.0, 0.26, 0.20), alert_level * 0.45);
		col += bcol * bar * 1.15;
		// Đường sóng công suất
		float wave_y = 0.76 + 0.08 * sin(uv.x * 22.0 - TIME * 6.0);
		col += c_gold * smoothstep(0.022, 0.0, abs(uv.y - wave_y)) * 1.1;
	} else if (screen_mode == 2) {
		// Màn hình Trạng thái Sơ Tán Nhân Viên (REFUGE STATUS) & Sóng Loa Phát Thanh PA
		float cy = 0.54;
		float amp = mix(0.05, 0.26, alert_level) * (0.65 + 0.35 * sin(TIME * 11.0 + uv.x * 14.0));
		float env = sin(uv.x * 3.14159);
		float w1 = cy + sin(uv.x * 34.0 - TIME * 12.0) * amp * env;
		float w2 = cy + cos(uv.x * 22.0 + TIME * 9.0) * amp * 0.65 * env;
		float line1 = smoothstep(0.026, 0.005, abs(uv.y - w1));
		float line2 = smoothstep(0.020, 0.004, abs(uv.y - w2));
		vec3 wcol = mix(c_ok, vec3(1.0, 0.32, 0.22), alert_level);
		col += wcol * (line1 * 1.3 + line2 * 0.75);
		// Thanh tiến độ sơ tán đáy màn hình (REFUGE O.K.)
		float prog_box = step(0.08, uv.x) * step(uv.x, 0.92) * step(0.12, uv.y) * step(uv.y, 0.24);
		float fill_x = mix(0.92, 0.55 + 0.37 * (0.5 + 0.5 * sin(TIME * 2.5)), alert_level);
		float prog_fill = prog_box * step(uv.x, fill_x);
		col += c_main * prog_box * 0.22 + mix(c_ok, c_gold, alert_level) * prog_fill * 1.05;
	} else {
		// Khóa mục tiêu & Lưới Volcanic Core 60M HP
		vec2 p = uv - vec2(0.5);
		float box_t = max(abs(p.x), abs(p.y));
		float frame = smoothstep(0.014, 0.0, abs(box_t - 0.32)) + smoothstep(0.012, 0.0, abs(box_t - 0.16));
		float diag = smoothstep(0.012, 0.0, abs(abs(p.x) - abs(p.y))) * step(0.10, box_t) * step(box_t, 0.36);
		float core = smoothstep(0.12, 0.02, length(p)) * (0.55 + 0.75 * power_level);
		col += c_main * (frame * 0.9 + diag * 0.5) + c_gold * core * 1.5;
	}

	// Viền phát sáng bo khung màn hình
	vec3 rim_col = mix(vec3(0.18, 0.76, 1.0), vec3(1.0, 0.28, 0.20), alert_level);
	col = mix(rim_col * 0.85, col * scan, inside);
	ALBEDO = col;
}
