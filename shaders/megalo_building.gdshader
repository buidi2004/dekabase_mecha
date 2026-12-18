shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Megalo City Real-World Metric Japanese Architectural PBR Shader
// Works identically on MeshInstance3D & MultiMeshInstance3D at ANY scale or rotation!
// - Zero UV stretching: computes true metric facade coordinates from MODEL_MATRIX.
// - Matte weathered concrete vs. glossy reflective Tokyo office glass.
// - Automatic weathered concrete roof on horizontal surfaces (never windows on roofs).
// - Dynamic Night Alert illuminated office/apartment window clusters (ep49/e_002.jpg).

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_mask   : filter_linear_mipmap, repeat_enable; // R=glass, G=rough, B=AO
uniform sampler2D tex_emit   : source_color, filter_linear_mipmap, repeat_enable;

uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float floors_tile_m = 13.8;   // 4 stories x 3.45m = 13.8m vertical tile height
uniform float bays_tile_m   = 18.6;   // 6 window bays x 3.1m = 18.6m horizontal tile width
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform float glass_reflect_boost : hint_range(0.0, 1.0) = 0.56;

varying vec3 v_metric_pos;
varying vec3 v_metric_nrm;
varying vec3 v_world_pos;
varying vec3 v_view_nrm;
varying vec3 v_view_tan;
varying float v_bldg_seed;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_pos = wp;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 ax = normalize(MODEL_MATRIX[0].xyz);
	vec3 ay = normalize(MODEL_MATRIX[1].xyz);
	vec3 az = normalize(MODEL_MATRIX[2].xyz);
	vec3 rel = wp - origin;
	v_metric_pos = vec3(dot(rel, ax), dot(rel, ay), dot(rel, az));
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wt = normalize(cross(vec3(0.0, 1.0, 0.0), wn + vec3(0.0002, 0.0, 0.0)));
	v_view_nrm = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	v_view_tan = normalize((VIEW_MATRIX * vec4(wt, 0.0)).xyz);
	v_metric_nrm = vec3(dot(wn, ax), dot(wn, ay), dot(wn, az));
	v_bldg_seed = hash12(floor(origin.xz * 0.1));
}

void fragment() {
	vec3 an = abs(v_metric_nrm);
	bool is_roof = an.y > 0.65;

	if (is_roof) {
		// Weathered concrete rooftop waterproofing slab + subtle gravel grid
		vec2 ruv = v_metric_pos.xz * 0.12;
		vec2 g = abs(fract(ruv) - 0.5);
		float seam = max(smoothstep(0.47, 0.496, g.x), smoothstep(0.47, 0.496, g.y));
		float n_var = hash12(floor(v_metric_pos.xz * 0.25));
		vec3 roof_col = vec3(0.47, 0.49, 0.48) * (0.92 + 0.12 * n_var) * (1.0 - seam * 0.18);
		ALBEDO = roof_col * tint_color.rgb;
		ROUGHNESS = 0.88;
		METALLIC = 0.04;
		AO = 0.90;
		EMISSION = vec3(0.0);
	} else {
		// Pick horizontal coordinate cleanly along facade wall (handles curved walls seamlessly!)
		float u_m = (an.x > an.z) ? v_metric_pos.z : v_metric_pos.x;
		if (an.x > 0.35 && an.z > 0.35) {
			// Curved / cylindrical wall angle unwrapping!
			float ang = atan(v_metric_pos.z, v_metric_pos.x);
			float rad = max(8.0, length(v_metric_pos.xz));
			u_m = ang * rad;
		}
		float v_m = max(0.0, v_metric_pos.y);

		// Per-building slight unique shift & concrete tonal variation
		vec2 fuv = vec2(u_m / bays_tile_m + v_bldg_seed * 0.5, 1.0 - (v_m / floors_tile_m));
		vec3 alb = texture(tex_albedo, fuv).rgb;
		vec3 msk = texture(tex_mask, fuv).rgb;
		float is_glass = msk.r;
		float rgh = msk.g;
		float tex_ao = msk.b;

		// Subtle per-building warm/cool concrete tint variation so blocks feel like real Tokyo!
		vec3 bldg_var = mix(vec3(0.95, 0.96, 0.98), vec3(1.04, 1.01, 0.96), v_bldg_seed);
		alb *= tint_color.rgb * bldg_var;

		// Street-level Japanese storefront lobby & contact grime occlusion (0..4.4m)
		float lobby_band = 1.0 - smoothstep(3.4, 4.6, v_m);
		alb = mix(alb, alb * vec3(0.68, 0.72, 0.76), lobby_band * (1.0 - is_glass * 0.5));
		float ground_ao = mix(0.66, 1.0, smoothstep(0.0, 12.0, v_m));

		// Subtle tactile facade relief normal perturbation (culled >115m via squared distance; reuses vertex world normal!)
		vec3 d_cam = v_world_pos - CAMERA_POSITION_WORLD;
		if (dot(d_cam, d_cam) < 13225.0) {
			float h_c = tex_ao * 0.62 - is_glass * 0.38;
			vec3 msk_u = texture(tex_mask, fuv + vec2(0.0026, 0.0)).rgb;
			vec3 msk_v = texture(tex_mask, fuv + vec2(0.0, 0.0026)).rgb;
			float h_u = msk_u.b * 0.62 - msk_u.r * 0.38;
			float h_v = msk_v.b * 0.62 - msk_v.r * 0.38;
			NORMAL = normalize(v_view_nrm + v_view_tan * ((h_c - h_u) * 1.35) + VIEW_MATRIX[1].xyz * ((h_v - h_c) * 1.35));
		}

		// Pass 7 Tokyo Curtain-Wall Sky Fresnel Reflection (strictly gated to glass pixels -> skips normalize/pow on ~65% concrete!)
		if (is_glass > 0.005) {
			float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			float fres = pow(1.0 - ndv, 2.7);
			vec3 sky_refl = mix(mix(vec3(0.46, 0.58, 0.66), vec3(0.76, 0.38, 0.18), sunset_factor), vec3(0.04, 0.07, 0.14), night_factor);
			alb = mix(alb, mix(alb, sky_refl, clamp(fres * (glass_reflect_boost + sunset_factor * 0.24) + 0.16, 0.0, 0.85)), is_glass);
		}

		// Film-calibrated Night Alert & Golden-Hour Early-Dusk lit windows (skipped in pure Daytime -> -1 texture tap/px!)
		float lit_fac = max(night_factor, sunset_factor * 0.48);
		vec3 final_em = vec3(0.0);
		if (lit_fac > 0.01 && is_glass > 0.05) {
			vec2 euv = fuv + vec2(v_bldg_seed * 3.17, floor(v_bldg_seed * 7.0) * 0.25);
			vec2 win_cell = floor(vec2(u_m / 3.1, v_m / 3.45));
			float win_rand = hash12(win_cell + vec2(v_bldg_seed * 41.0, floor(win_cell.y * 0.5) * 13.7));
			float win_on = step(0.75, win_rand);
			vec3 raw_em = texture(tex_emit, euv).rgb;
			vec3 warm_shift = mix(vec3(1.0, 0.70, 0.28), vec3(0.78, 0.88, 1.0), step(0.88, win_rand));
			vec3 em = mix(raw_em, warm_shift * max(raw_em.r, max(raw_em.g, raw_em.b)), 0.55) * is_glass * win_on;
			vec3 lobby_em = vec3(1.0, 0.82, 0.52) * lobby_band * is_glass * lit_fac * 0.98;
			final_em = em * mix(0.015, 2.40, lit_fac) + lobby_em;
		}

		ALBEDO = alb;
		METALLIC = mix(0.05, 0.44, is_glass);
		ROUGHNESS = clamp(mix(rgh, 0.09, is_glass), 0.06, 0.94);
		SPECULAR = mix(0.35, 0.88, is_glass);
		AO = clamp(tex_ao * ground_ao, 0.38, 1.0);
		EMISSION = final_em;
	}
}
