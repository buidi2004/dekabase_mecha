shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// Shader Lưới Tụ Năng Lượng Ngực Đen - Xanh/Vàng (Volcanic Buster 60 Triệu Mã Lực)
uniform float charge_level : hint_range(0.0, 1.0) = 0.35;
uniform vec2 grid_cells = vec2(8.0, 6.0);
uniform vec2 uv_atlas_mul = vec2(3.0, 2.0);

void fragment() {
	// Procedural BoxMesh dùng lưới 3x2 (uv_atlas_mul=3,2), còn GLB/Blender/AI dùng UV chuẩn [0..1] (uv_atlas_mul=1,1)!
	vec2 fuv = fract(UV * uv_atlas_mul);
	vec2 gv = fuv * grid_cells;
	vec2 f = fract(gv);
	vec2 cell = floor(gv);

	// Viền khung thép đen dày + lõi phát sáng vát góc bên trong từng ô
	float outer_box = step(0.11, f.x) * step(f.x, 0.89) * step(0.12, f.y) * step(f.y, 0.88);
	float inner_core = smoothstep(0.46, 0.16, length(f - vec2(0.5)));

	// Lõi vàng nóng ở tâm, vòng ngoài xanh dương SPD + sóng quét tụ năng lượng
	vec2 cn = (cell + 0.5) / grid_cells - vec2(0.5);
	float r = length(cn * vec2(1.05, 1.22));
	float wave = 0.78 + 0.22 * sin(TIME * (3.8 + charge_level * 12.0) - r * 9.5);
	float scan = 0.92 + 0.08 * sin(fuv.y * 90.0 - TIME * 8.0);

	// Pass 8 Toei Vacuum-Formed Concave Diamond-Facet 24K Gold Glint (`tb_03.jpg` / `ref_suit_front.png`)
	vec2 df = abs(f - vec2(0.5));
	float diamond = clamp(1.0 - (df.x + df.y) * 1.45, 0.0, 1.0);
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float facet_glint = pow(diamond, 2.2) * (0.28 + 0.55 * pow(1.0 - ndv, 2.0));

	vec3 col_cyan = vec3(0.08, 0.72, 1.00);
	vec3 col_gold = vec3(0.96, 0.70, 0.12);
	vec3 col_hot  = vec3(1.00, 0.94, 0.68);

	float gold_mix = smoothstep(0.48 - charge_level * 0.18, 0.14, r);
	vec3 cell_col = mix(col_cyan, col_gold, gold_mix);
	cell_col = mix(cell_col, col_hot, clamp((inner_core * 0.45 + charge_level * 0.50 + facet_glint * 0.42) * smoothstep(0.46, 0.0, r), 0.0, 1.0));

	float energy = (0.95 + charge_level * 2.25) * wave * scan * (0.72 + 0.42 * inner_core);
	vec3 dark_frame = vec3(0.018, 0.024, 0.036);
	vec3 rim_metal = vec3(0.06, 0.09, 0.14);
	float frame_hi = step(0.06, f.x) * step(f.x, 0.94) * step(0.07, f.y) * step(f.y, 0.93) * (1.0 - outer_box);

	vec3 base_col = mix(dark_frame, rim_metal, frame_hi);
	ALBEDO = mix(base_col, cell_col * energy, outer_box);
}
