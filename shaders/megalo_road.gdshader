shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Realistic Japanese Asphalt Road Shader with crisp WHITE Japanese lane lines & crosswalks
// (Matches Tokusou Sentai Dekaranger crwl_033.jpg & crwl_058.jpg!)
// road_mode: 0 = plain asphalt, 1 = 2-lane white solid center + edges, 2 = 4-lane boulevard (double white center + dashed lanes + edges), 3 = zebra crosswalk pad

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm    : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_lut  : filter_linear, repeat_enable;

uniform int road_mode = 2;
uniform float world_uv_scale = 0.085;
uniform float road_width = 24.0;
uniform float road_length = 200.0;
uniform float paint_wear : hint_range(0.0, 0.5) = 0.14;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
global uniform float global_wetness;
global uniform float global_rain_intensity;
global uniform vec4 spd_capsule_hero;
global uniform vec4 spd_capsule_sec;

varying highp vec3 v_wp;
varying vec2 v_loc_uv;
varying vec2 v_road_dim;

// Hardware-bilinear 1-tap macro patch noise via L1-resident 128x128 RG8 LUT (replaces 4 procedural hashes/px!)
mediump float road_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_lut, (i + u + 0.5) * (1.0 / 128.0), 0.0).r;
}

mediump float capsule_shadow_road(highp vec3 wp, vec4 cap) {
	if (cap.w <= 0.01) {
		return 1.0;
	}
	highp vec2 d = wp.xz - cap.xz;
	mediump float r = cap.w;
	mediump float r2 = dot(d, d) / max(0.04, r * r);
	mediump float h_fade = smoothstep(3.5, 0.0, max(0.0, cap.y - wp.y));
	return 1.0 - exp(-r2 * 1.35) * 0.52 * h_fade;
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_loc_uv = UV;
	// Support zero-stretch MultiMesh instancing via INSTANCE_CUSTOM.xy = (road_width, road_length)!
	v_road_dim = (INSTANCE_CUSTOM.x > 0.5) ? INSTANCE_CUSTOM.xy : vec2(road_width, road_length);
}

void fragment() {
	highp vec2 wuv = v_wp.xz * world_uv_scale;
	highp vec2 duv_dx = dFdx(wuv);
	highp vec2 duv_dy = dFdy(wuv);
	highp vec3 d_cam = v_wp - CAMERA_POSITION_WORLD;
	mediump float hex_fade = 1.0 - smoothstep(900.0, 2304.0, dot(d_cam, d_cam));

	mediump vec3 alb;
	mediump vec3 orm;
	mediump vec3 nrm;
	if (hex_fade > 0.02) {
		// Quasi-hex stochastic UV offset breakup within <=48m (5 TMU fetches vs 9, 0 inner redundant texture() fetch!)
		vec2 cell_id = floor(wuv * 1.6);
		vec2 cell_f = fract(wuv * 1.6);
		vec2 off_a = fract(sin(vec2(dot(cell_id, vec2(127.1, 311.7)), dot(cell_id, vec2(269.5, 183.3)))) * 43758.5453) * 0.53;
		vec2 off_b = fract(sin(vec2(dot(cell_id + vec2(1.0, 0.0), vec2(127.1, 311.7)), dot(cell_id + vec2(1.0, 0.0), vec2(269.5, 183.3)))) * 43758.5453) * 0.53;
		mediump float hx_w = smoothstep(0.28, 0.72, cell_f.x);
		vec2 dom_off = (hx_w < 0.5) ? off_a : off_b;
		mediump vec3 ha = mix(textureGrad(tex_albedo, wuv + off_a, duv_dx, duv_dy).rgb, textureGrad(tex_albedo, wuv + off_b, duv_dx, duv_dy).rgb, hx_w);
		mediump vec3 hn = mix(textureGrad(tex_normal, wuv + off_a, duv_dx, duv_dy).rgb, textureGrad(tex_normal, wuv + off_b, duv_dx, duv_dy).rgb, hx_w);
		mediump vec3 ho = textureGrad(tex_orm, wuv + dom_off, duv_dx, duv_dy).rgb;
		if (hex_fade > 0.98) {
			alb = ha;
			orm = ho;
			nrm = hn;
		} else {
			alb = mix(texture(tex_albedo, wuv).rgb, ha, hex_fade * 0.75);
			orm = mix(texture(tex_orm,    wuv).rgb, ho, hex_fade * 0.75);
			nrm = mix(texture(tex_normal, wuv).rgb, hn, hex_fade * 0.75);
		}
	} else {
		alb = texture(tex_albedo, wuv).rgb;
		orm = texture(tex_orm, wuv).rgb;
		nrm = texture(tex_normal, wuv).rgb;
	}

	// Local U = across road width [0..1], Local V = along road length [0..1]
	float rw = v_road_dim.x;
	float rl = v_road_dim.y;
	float u = v_loc_uv.x;
	float v_m = v_loc_uv.y * rl;
	float x_m = (u - 0.5) * rw;
	float half_w = rw * 0.5;

	float paint = 0.0;
	float is_yellow = 0.0;
	if (road_mode == 1) {
		// 2-lane Japanese road: authentic Japanese ORANGE-YELLOW no-passing centerline + crisp white outer edge lines!
		float center_l = 1.0 - smoothstep(0.11, 0.16, abs(x_m));
		float edge_l = 1.0 - smoothstep(0.12, 0.17, abs(abs(x_m) - (half_w - 0.85)));
		is_yellow = center_l;
		paint = max(center_l, edge_l);
	} else if (road_mode == 2) {
		// 4/6-lane Mecha Boulevard: solid double white/amber center + dashed lane dividers + Japanese ◇ crosswalk-ahead diamonds & arrows!
		float d_center = 1.0 - smoothstep(0.10, 0.15, abs(abs(x_m) - 0.34));
		float dash_p = fract(v_m / 11.0);
		float dash_fw = clamp(fwidth(v_m / 11.0), 0.005, 0.25);
		float dash = smoothstep(0.45 - dash_fw, 0.45 + dash_fw, dash_p) * (1.0 - smoothstep(1.0 - dash_fw, 1.0, dash_p));
		float lane_1 = (1.0 - smoothstep(0.10, 0.15, abs(abs(x_m) - half_w * 0.48))) * dash;
		float edge_l = 1.0 - smoothstep(0.14, 0.19, abs(abs(x_m) - (half_w - 1.15)));
		// Japanese ◇ Pedestrian-Crosswalk-Ahead Diamonds centered in outer & inner driving lanes every 46m (crwl_033/crwl_058!)
		float dz = mod(v_m + 14.0, 46.0) - 23.0;
		float dx_in = abs(abs(x_m) - half_w * 0.25);
		float dx_out = abs(abs(x_m) - half_w * 0.72);
		float d_in = dx_in * 1.45 + abs(dz) * 0.42;
		float d_out = dx_out * 1.45 + abs(dz) * 0.42;
		float dia_in = (1.0 - smoothstep(0.95, 1.04, d_in)) * smoothstep(0.68, 0.76, d_in);
		float dia_out = (1.0 - smoothstep(0.95, 1.04, d_out)) * smoothstep(0.68, 0.76, d_out);
		float diamonds = max(dia_in, dia_out) * step(18.0, rw);
		// Subtle straight lane forward arrow 14m ahead of diamonds
		float az = mod(v_m + 28.0, 46.0) - 23.0;
		float a_shaft = (1.0 - smoothstep(0.16, 0.21, dx_in)) * smoothstep(-2.4, -2.2, az) * smoothstep(1.2, 1.0, az);
		float a_head = smoothstep(0.6, 0.8, az) * smoothstep(2.4, 2.2, az) * (1.0 - smoothstep(max(0.0, (2.3 - az) * 0.46), max(0.05, (2.3 - az) * 0.46 + 0.08), dx_in));
		float arrow = max(a_shaft, a_head) * step(18.0, rw);
		is_yellow = d_center * 0.65;
		paint = max(max(max(d_center, lane_1), edge_l), max(diamonds, arrow));
	} else if (road_mode == 3) {
		// Japanese white zebra pedestrian crosswalk w/ analytic fwidth() AA (zero intersection moiré!)
		float cw_x = u * (rw / 1.45);
		float cw_fw = clamp(fwidth(cw_x), 0.01, 0.28);
		float cw_f = fract(cw_x);
		float stripe = smoothstep(0.46 - cw_fw, 0.46 + cw_fw, cw_f) * (1.0 - smoothstep(1.0 - cw_fw, 1.0, cw_f));
		float band = smoothstep(0.14, 0.18, v_loc_uv.y) * smoothstep(0.86, 0.82, v_loc_uv.y);
		float sb_fw = clamp(fwidth(v_loc_uv.y), 0.004, 0.04);
		float stop_bar = smoothstep(0.90 - sb_fw, 0.92 + sb_fw, v_loc_uv.y) * smoothstep(0.99 + sb_fw, 0.97 - sb_fw, v_loc_uv.y) * step(0.04, u) * step(u, 0.96);
		paint = max(stripe * band, stop_bar);
	}

	// Subtle macro asphalt repair patches, dual tire-rut wheel wear tracks (`crwl_033.jpg`), cast-iron manholes & curb gutter weathering!
	// Gate exp() tire-rut & gutter math strictly to laned roads (road_mode 1 & 2) -> zero wasted exp() on aprons/crosswalks!
	float patch_n = road_noise(v_wp.xz * 0.045);
	float puddle_n = road_noise(v_wp.xz * 0.092 + vec2(7.3, 4.1));
	float gutter = 0.0;
	float tire_rut = 0.0;
	float manhole = 0.0;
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
		// Subtle Japanese cast-iron street manhole covers every 34m near outer lane shoulder
		vec2 mh_d = vec2(abs(x_m) - (half_w - 3.6), mod(v_m + 6.0, 34.0) - 17.0);
		manhole = 1.0 - smoothstep(0.36, 0.42, length(mh_d));
	} else if (road_mode == 3) {
		gutter = smoothstep(half_w - 1.65, half_w - 0.15, abs(x_m));
	}
	mediump float wear = clamp(1.0 - paint_wear * (1.0 - orm.r) - (1.0 - orm.r) * 0.06, 0.72, 1.0);
	mediump float curb_dust = smoothstep(0.54, 0.24, orm.r) * clamp(gutter * 0.85 + 0.10, 0.0, 1.0) * 0.20;
	mediump float cap_sh = min(capsule_shadow_road(v_wp, spd_capsule_hero), capsule_shadow_road(v_wp, spd_capsule_sec));
	mediump vec3 paint_col = mix(vec3(0.88, 0.90, 0.90), vec3(0.92, 0.64, 0.14), is_yellow);
	mediump vec3 weathered_alb = alb * 0.74 * (0.90 + 0.16 * patch_n) * (1.0 - gutter * 0.24 - tire_rut * 0.12);
	weathered_alb = mix(weathered_alb, vec3(0.42, 0.40, 0.36), curb_dust);
	weathered_alb = mix(weathered_alb, vec3(0.14, 0.15, 0.17), manhole * 0.85);
	mediump float w_eff = clamp(global_wetness, 0.0, 1.0);
	mediump float rain_eff = clamp(global_rain_intensity, 0.0, 1.0);
	// Height-Lerp water puddles gather strictly in low aggregate troughs (orm.r < 0.55) first!
	mediump float wet_patch = smoothstep(0.44 - w_eff * 0.20, 0.72, puddle_n + gutter * 0.22 + tire_rut * 0.18 + smoothstep(0.58, 0.26, orm.r) * 0.28);
	if (w_eff > 0.005) {
		weathered_alb *= mix(1.0, 0.65 - wet_patch * 0.12, w_eff);
	}
	mediump vec3 road_alb = mix(weathered_alb, weathered_alb * 0.56, night_factor);
	alb = mix(road_alb, paint_col * mix(1.0, 0.90, w_eff), paint * wear * 0.94) * cap_sh;

	ALBEDO = alb;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = mix(0.92, 0.16, max(wet_patch * w_eff, night_factor * wet_patch * 0.55));
	AO = orm.r * (1.0 - gutter * 0.18 - tire_rut * 0.06) * cap_sh;
	// Dry Tokusatsu Asphalt Discipline in Clear Day/Sunset; patchy damp sheen at Night or active Global Weather puddles!
	mediump float base_rgh = clamp(max(orm.g, 0.74) + (patch_n - 0.5) * 0.10 - gutter * 0.06 - tire_rut * 0.05 + curb_dust * 0.18, 0.68, 0.94);
	mediump float dusk_rgh = mix(base_rgh, 0.72, sunset_factor * 0.22);
	mediump float night_rgh = mix(dusk_rgh, mix(0.50, 0.18, wet_patch), night_factor * 0.82);
	mediump float puddle_rgh = mix(mix(0.32, 0.065, wet_patch), 0.14, rain_eff * 0.35);
	mediump float storm_rgh = mix(night_rgh, puddle_rgh, w_eff);
	ROUGHNESS = mix(mix(storm_rgh, 0.34, manhole * 0.7), mix(0.66, 0.24, w_eff), paint * 0.7);
	SPECULAR = mix(0.50, 0.92, w_eff * (0.45 + 0.55 * wet_patch));
	METALLIC = max(orm.b, manhole * 0.52);
	if (rain_eff > 0.01) {
		vec3 d_cam_r = v_wp - CAMERA_POSITION_WORLD;
		if (dot(d_cam_r, d_cam_r) < 3025.0) {
			vec2 pcell = floor(v_wp.xz * 2.2);
			vec2 pfrac = fract(v_wp.xz * 2.2) - 0.5;
			float rp = fract(sin(dot(pcell, vec2(12.9898, 78.233))) * 43758.5453 + TIME * 1.85);
			float rdist = length(pfrac);
			float ring = exp(-pow((rdist - rp * 0.45) * 18.0, 2.0)) * (1.0 - rp) * wet_patch * rain_eff;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(pfrac.x, 0.0, pfrac.y, 0.0)).xyz * ring * 0.45);
		}
	}
}
