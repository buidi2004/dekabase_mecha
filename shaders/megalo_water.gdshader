shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Megalo Bay (Tokyo Bay / Odaiba) Realistic Linear-PBR Animated Coastal Ocean Shader (Day / Sunset / Night!)
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.42, 0.64, -0.64);
uniform vec3 deep_color_day : source_color = vec3(0.04, 0.15, 0.23);
uniform vec3 shallow_color_day : source_color = vec3(0.09, 0.24, 0.32);
uniform vec3 deep_color_night : source_color = vec3(0.008, 0.022, 0.048);
uniform sampler2D noise_lut : filter_linear, repeat_enable;
uniform sampler2D wave_lut  : filter_linear, repeat_enable;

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
	float w2 = smoothstep(67600.0, 32400.0, dot(d_cam, d_cam));
	vec3 hg = wave_h_grad(v_wp.xz, t, w2);
	float h0 = hg.x;

	vec3 n_pert = normalize(vec3(-hg.y * 0.925, 1.0, -hg.z * 0.925));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n_pert, 0.0)).xyz, 0.62));

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.4);

	float near_shore = 1.0 - smoothstep(148.0, 310.0, max(v_wp.z, v_wp.x - 95.0));
	vec3 w_base = mix(deep_color_day, shallow_color_day, near_shore * 0.55);
	if (sunset_factor > 0.001) {
		vec3 w_sunset = mix(vec3(0.032, 0.058, 0.115), vec3(0.11, 0.095, 0.13), near_shore * 0.50);
		w_base = mix(w_base, w_sunset, sunset_factor);
	}
	if (night_factor > 0.001) {
		w_base = mix(w_base, deep_color_night, night_factor);
	}

	// Realistic linear Tokyo Bay sky reflection (powder cyan Day / amber-rose Sunset / deep indigo Night!)
	vec3 sky_r = mix(mix(vec3(0.18, 0.30, 0.39), vec3(0.54, 0.24, 0.13), sunset_factor), vec3(0.03, 0.05, 0.10), night_factor);
	vec3 col = mix(w_base, sky_r, fres * 0.60 + 0.06);

	// Molten-gold sun-path shimmering reflection across Megalo Bay waves (signature Sentai coastal sunset!)
	if (night_factor < 0.999) {
		vec3 w_view = normalize(d_cam);
		vec3 refl_w = reflect(-w_view, normalize(vec3(n_pert.x * 0.55, 1.0, n_pert.z * 0.55)));
		float glint_pow = mix(88.0, 22.0, sunset_factor);
		float glint = pow(max(dot(refl_w, sun_dir), 0.0), glint_pow);
		vec3 glint_col = mix(vec3(0.92, 0.94, 0.96) * 0.36, vec3(1.45, 0.62, 0.16) * 1.40, sunset_factor);
		col += glint_col * glint * (1.0 - night_factor);
	}

	float foam = smoothstep(0.73, 0.89, h0) * (0.09 + near_shore * 0.22);
	vec3 foam_col = mix(mix(vec3(0.52, 0.62, 0.66), vec3(0.66, 0.42, 0.28), sunset_factor), vec3(0.12, 0.18, 0.26), night_factor);
	col = mix(col, foam_col, foam);

	ALBEDO = col;
	METALLIC = 0.16;
	ROUGHNESS = mix(0.08, 0.24, foam);
	SPECULAR = 0.92;
}
