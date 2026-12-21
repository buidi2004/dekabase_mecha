shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Megalo City Real-World Metric Japanese Architectural PBR Shader
// Works identically on MeshInstance3D & MultiMeshInstance3D at ANY scale or rotation!
// - Zero UV stretching: computes true metric facade coordinates from MODEL_MATRIX.
// - Matte weathered concrete vs. glossy reflective Tokyo office glass.
// - Automatic weathered concrete roof on horizontal surfaces (never windows on roofs).
// - Dynamic Night Alert illuminated office/apartment window clusters (ep49/e_002.jpg).

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_mask   : filter_linear_mipmap_anisotropic, repeat_enable; // R=glass, G=rough, B=AO
uniform sampler2D tex_emit   : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float floors_tile_m = 13.8;   // 4 stories x 3.45m = 13.8m vertical tile height
uniform float bays_tile_m   = 18.6;   // 6 window bays x 3.1m = 18.6m horizontal tile width
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform float glass_reflect_boost : hint_range(0.0, 1.0) = 0.64;
uniform vec3 sun_dir = vec3(-0.42, 0.64, -0.64);
global uniform float global_wetness;
global uniform float global_rain_intensity;

varying vec3 v_metric_pos;
varying vec3 v_metric_nrm;
varying vec3 v_world_pos;
varying vec3 v_world_nrm;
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
	vec3 ax = normalize(MODEL_MATRIX[0].xyz + vec3(1e-5, 0.0, 0.0));
	vec3 ay = normalize(MODEL_MATRIX[1].xyz + vec3(0.0, 1e-5, 0.0));
	vec3 az = normalize(MODEL_MATRIX[2].xyz + vec3(0.0, 0.0, 1e-5));
	vec3 rel = wp - origin;
	v_metric_pos = vec3(dot(rel, ax), dot(rel, ay), dot(rel, az));
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0, 1e-5, 0.0));
	v_world_nrm = wn;
	vec3 wt = normalize(cross(vec3(0.0, 1.0, 0.0), wn + vec3(0.0002, 0.0, 0.0)) + vec3(1e-5, 0.0, 0.0));
	v_view_nrm = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz + vec3(0.0, 0.0, 1e-5));
	v_view_tan = normalize((VIEW_MATRIX * vec4(wt, 0.0)).xyz + vec3(1e-5, 0.0, 0.0));
	v_metric_nrm = vec3(dot(wn, ax), dot(wn, ay), dot(wn, az));
	v_bldg_seed = hash12(floor(origin.xz * 0.1));
}

void fragment() {
	vec3 an = abs(v_metric_nrm);
	bool is_roof = an.y > 0.65;

	// Compute ALL screen-space derivatives in uniform control flow (critical for Mali-G77 / Adreno Mobile Vulkan!)
	vec2 ruv = v_metric_pos.xz * 0.12;
	vec2 g_fw = max(fwidth(ruv), vec2(0.004));
	float u_m_all = (an.x > an.z) ? v_metric_pos.z : v_metric_pos.x;
	float v_m_all = max(0.0, v_metric_pos.y);
	vec2 win_uv_all = vec2(u_m_all * (1.0 / 3.1), v_m_all * (1.0 / 3.45));
	vec2 win_f_all = fract(win_uv_all);
	float b_fw_all = max(fwidth(win_f_all.y), 0.015);

	if (is_roof) {
		// Weathered concrete rooftop waterproofing slab + subtle gravel grid
		vec2 g = abs(fract(ruv) - 0.5);
		float seam = max(smoothstep(0.47 - g_fw.x, 0.496 + g_fw.x, g.x), smoothstep(0.47 - g_fw.y, 0.496 + g_fw.y, g.y));
		float n_var = hash12(floor(v_metric_pos.xz * 0.25));
		vec3 roof_col = vec3(0.47, 0.49, 0.48) * (0.92 + 0.12 * n_var) * (1.0 - seam * 0.18);
		float r_wet = clamp(global_wetness, 0.0, 1.0);
		ALBEDO = roof_col * tint_color.rgb * mix(1.0, 0.68, r_wet);
		ROUGHNESS = mix(0.88, 0.18, r_wet);
		SPECULAR = mix(0.45, 0.88, r_wet);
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

		// Authentic 6-tone Tokyo architectural concrete/tile palette (crwl_043/crwl_063/lfel_014 — eliminates grey clone blocks!)
		vec3 pal_a = mix(vec3(1.08, 1.04, 0.95), vec3(1.04, 0.97, 0.86), smoothstep(0.0, 0.33, v_bldg_seed));
		vec3 pal_b = mix(vec3(0.95, 0.91, 0.82), vec3(0.84, 0.88, 0.94), smoothstep(0.33, 0.66, v_bldg_seed));
		vec3 pal_c = mix(vec3(0.82, 0.82, 0.80), vec3(0.80, 0.88, 0.98), smoothstep(0.66, 1.0, v_bldg_seed));
		vec3 bldg_var = (v_bldg_seed < 0.34) ? pal_a : ((v_bldg_seed < 0.67) ? pal_b : pal_c);
		// Keep curtain-glass hue crisp while concrete/tile picks up full Tokyo palette diversity
		alb *= tint_color.rgb * mix(bldg_var, mix(vec3(1.0), bldg_var, 0.35), is_glass);

		// Subtle Tokyo vertical concrete rain-streaking & architectural cornice grime (0 extra texture fetches!)
		float streak_n = hash12(vec2(floor(u_m * 0.55), floor(v_bldg_seed * 47.0)));
		float rain_stain = mix(1.0, 0.89 + 0.11 * streak_n, (1.0 - is_glass) * 0.72);
		alb *= rain_stain;

		// Street-level Japanese storefront lobby & contact grime occlusion (0..4.4m)
		float lobby_band = 1.0 - smoothstep(3.5, 4.7, v_m);
		alb = mix(alb, alb * vec3(0.62, 0.66, 0.72), lobby_band * (1.0 - is_glass * 0.45));
		float ground_ao = mix(0.62, 1.0, smoothstep(0.0, 12.5, v_m));

		// Subtle tactile facade relief normal perturbation w/ smooth distance fadeout (0 pop-in at 75m!)
		vec3 d_cam = v_world_pos - CAMERA_POSITION_WORLD;
		float d_cam2 = dot(d_cam, d_cam);
		if (d_cam2 < 5625.0) {
			float n_fade = 1.0 - smoothstep(2600.0, 5625.0, d_cam2);
			float h_c = tex_ao * 0.62 - is_glass * 0.38;
			vec3 msk_u = texture(tex_mask, fuv + vec2(0.0026, 0.0)).rgb;
			vec3 msk_v = texture(tex_mask, fuv + vec2(0.0, 0.0026)).rgb;
			float h_u = msk_u.b * 0.62 - msk_u.r * 0.38;
			float h_v = msk_v.b * 0.62 - msk_v.r * 0.38;
			NORMAL = normalize(v_view_nrm + v_view_tan * ((h_c - h_u) * 1.40 * n_fade) + VIEW_MATRIX[1].xyz * ((h_v - h_c) * 1.40 * n_fade));
		}

		// Pass 21 True Analytic Tokyo Curtain-Wall Sky/Cloud/City/Sun Reflection + Per-Window Blind Depth (strictly gated to glass pixels -> skips hash12/floor/fract on ~65% concrete!)
		float lit_fac = max(night_factor, sunset_factor * 0.30);
		vec3 final_em = vec3(0.0);
		if (is_glass > 0.005) {
			vec2 win_uv = vec2(u_m * (1.0 / 3.1), v_m * (1.0 / 3.45));
			vec2 win_cell = floor(win_uv);
			vec2 win_f = fract(win_uv);
			float win_rand = hash12(win_cell + vec2(v_bldg_seed * 41.0, floor(win_cell.y * 0.5) * 13.7));
			// Daytime subtle office blind/interior luminance depth w/ analytic fwidth() AA (zero shimmer!)
			float blind_drop = 0.25 + 0.65 * fract(win_rand * 7.13);
			float in_blind = smoothstep(blind_drop - b_fw_all, blind_drop + b_fw_all, win_f.y);
			float room_depth = mix(0.68, 1.12, fract(win_rand * 3.71)) * mix(1.0, 1.18, in_blind * (1.0 - night_factor));
			alb = mix(alb, alb * room_depth, is_glass * 0.55);

			vec3 Vw = normalize(CAMERA_POSITION_WORLD - v_world_pos + vec3(0.0, 0.0, 1e-5));
			vec3 Nw = normalize(v_world_nrm + vec3(0.0, 1e-5, 0.0));
			vec3 Rw = reflect(-Vw, Nw);
			float ry = Rw.y;
			vec3 sky_hi = mix(mix(vec3(0.14, 0.40, 0.68), vec3(0.18, 0.14, 0.32), sunset_factor), vec3(0.015, 0.028, 0.065), night_factor);
			vec3 sky_lo = mix(mix(vec3(0.68, 0.80, 0.88), vec3(0.96, 0.44, 0.16), sunset_factor), vec3(0.10, 0.08, 0.07), night_factor);
			vec3 city_lo = mix(mix(vec3(0.16, 0.20, 0.25), vec3(0.22, 0.13, 0.12), sunset_factor), vec3(0.05, 0.045, 0.045), night_factor);
			vec3 env_refl = (ry >= 0.0) ? mix(sky_lo, sky_hi, sqrt(max(clamp(ry, 0.0, 1.0), 0.0))) : mix(sky_lo * 0.62, city_lo, clamp(-ry * 2.8, 0.0, 1.0));
			// Reflected sunlit cumulus streak on curtain glass (lfel_014.jpg look!)
			float cl_refl = smoothstep(0.35, 0.82, 0.5 + 0.5 * sin(Rw.x * 5.2 + Rw.z * 3.4 + v_bldg_seed * 6.0)) * smoothstep(0.04, 0.42, ry) * (1.0 - night_factor);
			env_refl = mix(env_refl, mix(vec3(0.95, 0.96, 0.94), vec3(1.05, 0.56, 0.22), sunset_factor), cl_refl * 0.36);
			// Crisp directional solar mirror glint across glass facades (sun_dir pre-normalized on CPU!)
			float s_dot = dot(Rw, sun_dir);
			if (s_dot > 0.01 && night_factor < 0.999) {
				float s_glint = pow(max(s_dot, 0.0001), mix(34.0, 18.0, sunset_factor)) * (1.0 - night_factor);
				env_refl += mix(vec3(1.0, 0.96, 0.88), vec3(1.35, 0.62, 0.22), sunset_factor) * s_glint * 0.58;
			}

			float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			float om = 1.0 - ndv;
			float fres = om * om * sqrt(max(om, 0.0));
			alb = mix(alb, mix(alb, env_refl, clamp(fres * (glass_reflect_boost + sunset_factor * 0.22) + 0.20, 0.0, 0.88)), is_glass);

			// Film-calibrated Night Alert & Golden-Hour Whole-Floor Office Bands + Storefront Glow (ep49/e_002, e_035, e_040!)
			if (lit_fac > 0.01 && is_glass > 0.05) {
				vec2 euv = fuv + vec2(v_bldg_seed * 3.17, floor(v_bldg_seed * 7.0) * 0.25);
				float floor_seed = hash12(vec2(win_cell.y, v_bldg_seed * 97.3));
				float floor_band = step(0.62, floor_seed) * step(0.24, win_rand);
				float single_win = step(0.70, win_rand);
				float win_on = max(floor_band, single_win);
				float floor_warm = step(0.46, fract(floor_seed * 11.3 + win_rand * 0.35));
				vec3 raw_em = texture(tex_emit, euv).rgb;
				float em_luma = max(0.32, max(raw_em.r, max(raw_em.g, raw_em.b)));
				vec3 office_col = mix(vec3(1.0, 0.68, 0.26), vec3(0.84, 0.93, 1.0), floor_warm);
				float room_var = 0.68 + 0.52 * fract(win_rand * 13.1);
				vec3 em = office_col * em_luma * room_var * is_glass * win_on;
				vec3 lobby_em = vec3(1.0, 0.78, 0.40) * lobby_band * is_glass * lit_fac * 1.42;
				final_em = em * mix(0.02, 2.65, lit_fac) + lobby_em;
			}
		}

		mediump vec3 wet_alb_f = mix(vec3(1.0), vec3(mix(0.76, 0.92, is_glass)), global_wetness);
		ALBEDO = alb * wet_alb_f;
		mediump float wet_wall_streak = 0.0;
		if (global_rain_intensity > 0.01 && d_cam2 < 4225.0) {
			wet_wall_streak = smoothstep(0.68, 0.98, 0.5 + 0.5 * sin(u_m * 6.5 + sin(v_m * 0.5))) *
				smoothstep(0.50, 0.95, fract(v_m * 0.42 + TIME * 2.8 + u_m * 0.17)) * global_rain_intensity;
		}
		METALLIC = mix(0.05, 0.44, is_glass);
		mediump float dry_rgh = mix(rgh, 0.09, is_glass);
		ROUGHNESS = clamp(mix(dry_rgh, mix(0.32, 0.06, is_glass), max(global_wetness, wet_wall_streak)), 0.05, 0.94);
		SPECULAR = mix(mix(0.35, 0.88, is_glass), 0.92, global_wetness);
		AO = clamp(tex_ao * ground_ao, 0.38, 1.0);
		EMISSION = final_em;
	}
}
