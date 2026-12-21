shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Megalo Bay (Tokyo Bay / Odaiba) Realistic Linear-PBR Animated Coastal Ocean Shader (Day / Sunset / Night!)
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.42, 0.64, -0.64);
uniform vec3 deep_color_day : source_color = vec3(0.018, 0.105, 0.195);
uniform vec3 shallow_color_day : source_color = vec3(0.052, 0.195, 0.275);
uniform vec3 deep_color_night : source_color = vec3(0.006, 0.018, 0.044);
uniform sampler2D wave_lut  : filter_linear, repeat_enable;
global uniform float spd_sky_time;
global uniform float global_wetness;
global uniform float global_rain_intensity;
global uniform vec4 spd_seismic_pulse;

varying vec3 v_wp;

// Zero-Visual-Loss Analytic Height+Gradient LUT Fetch (1 TMU tap -> H, dH/dx, dH/dz vs 3 finite-diff taps: -66% ocean TMU/ALU!)
vec3 vwave_lut(vec2 p) {
	vec3 s = textureLod(wave_lut, (p + 0.5) * (1.0 / 128.0), 0.0).rgb;
	return vec3(s.r, (s.g - 0.5) * (2.90 / 0.95), (s.b - 0.5) * (2.90 / 0.95));
}

vec3 wave_h_grad(vec2 p, float t, float w2) {
	const mat2 r1 = mat2(vec2(0.866, -0.500), vec2(0.500, 0.866));
	vec3 g0 = vwave_lut(p * 0.038 + vec2(t * 0.26, t * 0.15));
	vec3 g1 = vwave_lut((r1 * p) * 0.105 - vec2(t * 0.20, -t * 0.30));
	// Chain rule: grad(f(A * p)) = A^T * grad(f)
	vec2 d0 = g0.yz * (0.038 * 0.50);
	vec2 d1 = (transpose(r1) * g1.yz) * (0.105 * 0.32);
	float h = g0.x * 0.50 + g1.x * 0.32;
	vec2 grad = d0 + d1;
	if (w2 > 0.01) {
		const mat2 r2 = mat2(vec2(0.540, 0.841), vec2(-0.841, 0.540));
		vec3 g2 = vwave_lut((r2 * p) * 0.260 + vec2(t * 0.36, -t * 0.18));
		h += g2.x * (0.18 * w2);
		grad += (transpose(r2) * g2.yz) * (0.260 * 0.18 * w2);
	}
	return vec3(h, grad.x, grad.y);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * 0.85;
	vec3 d_cam = CAMERA_POSITION_WORLD - v_wp;
	// Smoothly fade fine 3rd ripple octave beyond 180-260m (eliminates distant shimmer & cuts ocean TMU fetches -33%!)
	float cam_d2 = dot(d_cam, d_cam);
	float w2 = smoothstep(67600.0, 32400.0, cam_d2);
	vec3 hg = wave_h_grad(v_wp.xz, t, w2);
	float h0 = hg.x;

	// Titan footstep gravity shockwaves + rain pock perturbation across Tokyo Bay
	float seismic_crest = 0.0;
	vec2 seismic_grad = vec2(0.0);
	if (spd_seismic_pulse.w > 0.0) {
		float age = spd_sky_time - spd_seismic_pulse.w;
		if (age >= 0.0 && age < 4.5) {
			vec2 dv = v_wp.xz - spd_seismic_pulse.xz;
			float dist = length(dv) + 0.001;
			float front = age * 62.0;
			float ring_env = exp(-pow((dist - front) * 0.085, 2.0)) * exp(-age * 0.65) * smoothstep(260.0, 20.0, dist);
			float wave_s = sin((dist - front) * 0.65);
			seismic_crest = max(0.0, wave_s) * ring_env * 0.85;
			seismic_grad = (dv / dist) * cos((dist - front) * 0.65) * ring_env * 0.55;
		}
	}
	vec2 rain_grad = vec2(0.0);
	if (global_rain_intensity > 0.01 && cam_d2 < 9025.0) {
		rain_grad = vec2(sin(v_wp.x * 5.2 + TIME * 9.0), cos(v_wp.z * 5.7 - TIME * 8.4)) * 0.09 * global_rain_intensity * (1.0 - smoothstep(2500.0, 9025.0, cam_d2));
	}

	vec3 n_pert = normalize(vec3(-(hg.y + seismic_grad.x + rain_grad.x) * 1.18, 1.0, -(hg.z + seismic_grad.y + rain_grad.y) * 1.18));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n_pert, 0.0)).xyz, 0.72));

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float om = 1.0 - ndv;
	float fres = om * om * om * sqrt(om);

	float near_shore = 1.0 - smoothstep(148.0, 310.0, max(v_wp.z, v_wp.x - 95.0));
	vec3 w_base = mix(deep_color_day, shallow_color_day, near_shore * 0.52);
	if (sunset_factor > 0.001) {
		vec3 w_sunset = mix(vec3(0.024, 0.048, 0.110), vec3(0.105, 0.082, 0.115), near_shore * 0.48);
		w_base = mix(w_base, w_sunset, sunset_factor);
	}
	if (night_factor > 0.001) {
		w_base = mix(w_base, deep_color_night, night_factor);
	}

	// Realistic linear Tokyo Bay sky reflection (crisp Odaiba cyan Day / burning amber-rose Sunset / deep indigo Night!)
	vec3 sky_r = mix(mix(vec3(0.18, 0.38, 0.56), vec3(0.72, 0.30, 0.14), sunset_factor), vec3(0.032, 0.052, 0.105), night_factor);
	vec3 col = mix(w_base, sky_r, fres * 0.68 + 0.07);

	// Dual-lobe molten-gold & crisp diamond sun-path shimmering reflection across Megalo Bay waves!
	if (night_factor < 0.999) {
		vec3 w_view = normalize(d_cam);
		vec3 refl_w = reflect(-w_view, normalize(vec3(n_pert.x * 0.65, 1.0, n_pert.z * 0.65)));
		float sdot_w = max(dot(refl_w, sun_dir), 0.0);
		if (sdot_w > 0.01) {
			float glint_broad = pow(sdot_w, mix(64.0, 18.0, sunset_factor));
			float glint_spark = pow(sdot_w, mix(260.0, 110.0, sunset_factor)) * 1.45;
			vec3 glint_col = mix(vec3(0.95, 0.97, 1.0) * 0.58, vec3(1.55, 0.66, 0.18) * 1.50, sunset_factor);
			col += glint_col * (glint_broad + glint_spark) * (1.0 - night_factor);
		}
	}

	// Night & Golden-Dusk Tokyo Bay waterfront + Rainbow Bridge shimmering reflection ribbons on waves!
	float dusk_night = max(night_factor, sunset_factor * 0.45);
	if (dusk_night > 0.05) {
		float wave_jit = n_pert.x * 26.0 + n_pert.z * 18.0;
		float br_band = exp(-pow((v_wp.z - (v_wp.x * 0.52 - 118.0) + wave_jit * 0.6) * 0.022, 2.0));
		float city_glow = smoothstep(520.0, 180.0, length(v_wp.xz - vec2(120.0, 60.0))) * (0.4 + 0.6 * pow(max(0.0, sin(v_wp.x * 0.09 + wave_jit * 0.35)), 6.0));
		vec3 bay_refl = vec3(1.0, 0.72, 0.32) * city_glow * 0.24 + vec3(0.76, 0.88, 1.0) * br_band * 0.38;
		col += bay_refl * dusk_night * (0.35 + 0.65 * fres);
	}

	// Animated coastal seawall & harbor quay breaker foam line (eliminates flat water-to-concrete cut!)
	float d_south = abs(v_wp.z - 190.2) + (step(256.0, v_wp.x) + step(v_wp.x, -1462.0)) * 99.0;
	float d_quay  = abs(v_wp.x - 334.2) + (step(40.0, v_wp.z) + step(v_wp.z, -352.0)) * 99.0;
	float d_east  = abs(v_wp.x - 254.2) + (step(v_wp.z, 38.0) * step(-352.0, v_wp.z) + step(192.0, v_wp.z) + step(v_wp.z, -1462.0)) * 99.0;
	float d_far   = abs(v_wp.x - 728.0) + (step(v_wp.z, 25.0) + step(762.0, v_wp.z)) * 99.0;
	float wall_d  = min(min(d_south, d_quay), min(d_east, d_far));
	float shore_foam = (1.0 - smoothstep(0.6, 5.2 + sin(t * 2.1 + v_wp.x * 0.08 + v_wp.z * 0.08) * 1.4, wall_d)) * (0.45 + 0.55 * smoothstep(0.42, 0.76, h0));

	float foam = clamp(smoothstep(0.72, 0.88, h0) * (0.10 + near_shore * 0.20) + shore_foam * 0.68 + seismic_crest * 0.55 + global_rain_intensity * 0.04, 0.0, 0.88);
	vec3 foam_col = mix(mix(vec3(0.68, 0.78, 0.82), vec3(0.78, 0.48, 0.30), sunset_factor), vec3(0.14, 0.20, 0.28), night_factor);
	col = mix(col, foam_col, foam);

	ALBEDO = col;
	METALLIC = 0.20;
	ROUGHNESS = mix(0.055, 0.26, foam);
	SPECULAR = 0.95;
}
