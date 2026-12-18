shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Realistic Japanese Asphalt Road Shader with crisp WHITE Japanese lane lines & crosswalks
// (Matches Tokusou Sentai Dekaranger crwl_033.jpg & crwl_058.jpg!)
// road_mode: 0 = plain asphalt, 1 = 2-lane white solid center + edges, 2 = 4-lane boulevard (double white center + dashed lanes + edges), 3 = zebra crosswalk pad

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_orm    : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_lut  : filter_linear, repeat_enable;

uniform int road_mode = 2;
uniform float world_uv_scale = 0.085;
uniform float road_width = 24.0;
uniform float road_length = 200.0;
uniform float paint_wear : hint_range(0.0, 0.5) = 0.14;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_wp;
varying vec2 v_loc_uv;
varying vec2 v_road_dim;

// Hardware-bilinear 1-tap macro patch noise via L1-resident 128x128 RG8 LUT (replaces 4 procedural hashes/px!)
float road_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_lut, (i + u + 0.5) * (1.0 / 128.0), 0.0).r;
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_loc_uv = UV;
	// Support zero-stretch MultiMesh instancing via INSTANCE_CUSTOM.xy = (road_width, road_length)!
	v_road_dim = (INSTANCE_CUSTOM.x > 0.5) ? INSTANCE_CUSTOM.xy : vec2(road_width, road_length);
}

void fragment() {
	vec2 wuv = v_wp.xz * world_uv_scale;
	vec3 alb = texture(tex_albedo, wuv).rgb;
	vec3 orm = texture(tex_orm, wuv).rgb;
	vec3 nrm = texture(tex_normal, wuv).rgb;

	// Local U = across road width [0..1], Local V = along road length [0..1]
	float rw = v_road_dim.x;
	float rl = v_road_dim.y;
	float u = v_loc_uv.x;
	float v_m = v_loc_uv.y * rl;
	float x_m = (u - 0.5) * rw;
	float half_w = rw * 0.5;

	float paint = 0.0;
	if (road_mode == 1) {
		// 2-lane Japanese road: crisp white solid center line + outer edge lines (crwl_033.jpg!)
		float center_l = 1.0 - smoothstep(0.11, 0.16, abs(x_m));
		float edge_l = 1.0 - smoothstep(0.12, 0.17, abs(abs(x_m) - (half_w - 0.85)));
		paint = max(center_l, edge_l);
	} else if (road_mode == 2) {
		// 4-lane / Mecha Boulevard: solid double white center + dashed lane dividers + crisp white edge lines
		float d_center = 1.0 - smoothstep(0.10, 0.15, abs(abs(x_m) - 0.34));
		float dash = step(0.45, fract(v_m / 11.0));
		float lane_1 = (1.0 - smoothstep(0.10, 0.15, abs(abs(x_m) - half_w * 0.48))) * dash;
		float edge_l = 1.0 - smoothstep(0.14, 0.19, abs(abs(x_m) - (half_w - 1.15)));
		paint = max(max(d_center, lane_1), edge_l);
	} else if (road_mode == 3) {
		// Japanese white zebra pedestrian crosswalk + crisp 0.45m white stop bar (停止線) ahead of stripes (crwl_058.jpg!)
		float stripe = step(0.46, fract(u * (rw / 1.45)));
		float band = smoothstep(0.14, 0.18, v_loc_uv.y) * smoothstep(0.86, 0.82, v_loc_uv.y);
		float stop_bar = smoothstep(0.90, 0.92, v_loc_uv.y) * smoothstep(0.99, 0.97, v_loc_uv.y) * step(0.04, u) * step(u, 0.96);
		paint = max(stripe * band, stop_bar);
	}

	// Subtle macro asphalt repair patches, dual tire-rut wheel wear tracks (`crwl_033.jpg`) & curb gutter weathering!
	// Gate exp() tire-rut & gutter math strictly to laned roads (road_mode 1 & 2) -> zero wasted exp() on aprons/crosswalks!
	float patch_n = road_noise(v_wp.xz * 0.045);
	float gutter = 0.0;
	float tire_rut = 0.0;
	if (road_mode == 1 || road_mode == 2) {
		float lane_abs = abs(x_m);
		gutter = smoothstep(half_w - 1.65, half_w - 0.15, lane_abs);
		float d_r1 = abs(lane_abs - half_w * 0.24) - 0.82;
		float rut_1 = exp(-(d_r1 * d_r1) * 3.8);
		if (road_mode == 2) {
			float d_r2 = abs(lane_abs - half_w * 0.72) - 0.82;
			float rut_2 = exp(-(d_r2 * d_r2) * 3.8);
			tire_rut = clamp(max(rut_1, rut_2), 0.0, 1.0);
		} else {
			tire_rut = clamp(rut_1, 0.0, 1.0);
		}
	} else if (road_mode == 3) {
		gutter = smoothstep(half_w - 1.65, half_w - 0.15, abs(x_m));
	}
	float wear = clamp(1.0 - paint_wear * (1.0 - orm.r) - (1.0 - orm.r) * 0.06, 0.72, 1.0);
	vec3 paint_col = vec3(0.86, 0.88, 0.88);
	vec3 weathered_alb = alb * (0.91 + 0.14 * patch_n) * (1.0 - gutter * 0.22 - tire_rut * 0.09);
	vec3 road_alb = mix(weathered_alb, weathered_alb * 0.56, night_factor);
	alb = mix(road_alb, paint_col, paint * wear * 0.94);

	ALBEDO = alb;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 0.92;
	AO = orm.r * (1.0 - gutter * 0.18 - tire_rut * 0.06);
	// Pass 7 Dry Tokusatsu Asphalt Discipline: matte porous asphalt in Day/Sunset (NO glossy sunset mirror ocean!), damp gleam strictly at Night!
	float base_rgh = clamp(max(orm.g, 0.74) + (patch_n - 0.5) * 0.10 - gutter * 0.06 - tire_rut * 0.05, 0.68, 0.94);
	float dusk_rgh = mix(base_rgh, 0.72, sunset_factor * 0.22);
	float night_rgh = mix(dusk_rgh, 0.36, night_factor * 0.74);
	ROUGHNESS = mix(night_rgh, 0.66, paint * 0.7);
	METALLIC = orm.b;
}
