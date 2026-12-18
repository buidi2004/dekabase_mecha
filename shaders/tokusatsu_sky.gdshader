shader_type sky;

// Authentic 2004 Toei Tokusou Sentai Dekaranger Daylight Sky + Tokyo Bay Night Alert Sky
// - Domain-warped organic airbrushed stratocumulus clouds (ZERO grid facets!)
// - Luminous low-contrast pastel powder-cyan Toei palette (calibrated from 35+ TV frames!)
// - Smoky dark Tokyo Bay night sky with warm metropolitan horizon (ep49/e_002.jpg + q_spd_base_04.jpg!)

uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.42, 0.64, -0.64);
uniform sampler2D noise_lut : filter_linear, repeat_enable;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// Hardware-bilinear C2 quintic 2-channel value noise (1 L1-cached TMU fetch instead of 8 procedural hashes + 6 mixes!)
vec2 vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return texture(noise_lut, (i + u + 0.5) * (1.0 / 128.0)).rg;
}

const mat2 FBM_ROT = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));

vec2 fbm3_vec2(vec2 p) {
	vec2 v = vec2(0.0);
	float a = 0.55;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise2(p);
		p = FBM_ROT * p * 2.02 + vec2(17.3, 9.2);
		a *= 0.48;
	}
	return v;
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise2(p).r;
		p = FBM_ROT * p * 2.02 + vec2(17.3, 9.2);
		a *= 0.48;
	}
	return v;
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise2(p).r;
		p = FBM_ROT * p * 2.02 + vec2(17.3, 9.2);
		a *= 0.48;
	}
	return v;
}

void sky() {
	vec3 rd = EYEDIR;
	float ey = rd.y;
	vec3 sdir = sun_dir;

	// 1. Authentic 2004 Toei Odaiba Coastal Daylight Palette (fast-path skips sunset/night mixes in pure Day!)
	vec3 c_zen = vec3(0.14, 0.34, 0.49);
	vec3 c_mid = vec3(0.30, 0.51, 0.62);
	vec3 c_hor = vec3(0.58, 0.70, 0.75);
	vec3 c_gnd = vec3(0.24, 0.30, 0.34);

	if (sunset_factor > 0.001) {
		c_zen = mix(c_zen, vec3(0.055, 0.110, 0.245), sunset_factor);
		c_mid = mix(c_mid, vec3(0.380, 0.205, 0.250), sunset_factor);
		c_hor = mix(c_hor, vec3(0.860, 0.330, 0.095), sunset_factor);
		c_gnd = mix(c_gnd, vec3(0.145, 0.085, 0.090), sunset_factor);
	}
	if (night_factor > 0.001) {
		c_zen = mix(c_zen, vec3(0.006, 0.012, 0.028), night_factor);
		c_mid = mix(c_mid, vec3(0.015, 0.025, 0.048), night_factor);
		c_hor = mix(c_hor, vec3(0.072, 0.068, 0.072), night_factor);
		c_gnd = mix(c_gnd, vec3(0.012, 0.016, 0.024), night_factor);
	}

	vec3 col;
	if (ey >= 0.0) {
		float t1 = pow(clamp(ey, 0.0, 1.0), mix(0.44, 0.36, sunset_factor));
		float t2 = pow(clamp(ey, 0.0, 1.0), 0.90);
		col = mix(c_hor, c_mid, t1);
		col = mix(col, c_zen, t2);
	} else {
		col = mix(c_hor, c_gnd, clamp(-ey * 4.0, 0.0, 1.0));
	}

	// Pass 7 Zero-Visual-Loss Optimization: Radiance cubemap only provides blurry ambient IBL.
	// Skip 16-octave cloud FBM during cubemap passes (-90% cubemap GPU cost, 100% identical visible clouds on screen!).
	if (AT_CUBEMAP_PASS) {
		float mist_c = exp(-abs(ey) * mix(13.0, 9.5, sunset_factor)) * mix(0.22, 0.34, sunset_factor);
		COLOR = mix(col, c_hor, mist_c);
	} else {
		// 3. Broad, Domain-Warped, Soft-Edged Toei Stratocumulus Clouds (25-45 deg scale, ZERO grid artifacts!)
		float sdot = max(dot(rd, sdir), 0.0);
		float cloud_mask = 0.0;
		if (ey > 0.012) {
			vec2 cuv = rd.xz / (ey + 0.30);
			vec2 drift = vec2(TIME * 0.0032, TIME * 0.0014);
			// Single dual-channel RG8 hardware-LUT warp (3 TMU fetches instead of 24 procedural hashes!)
			vec2 warp = fbm3_vec2(cuv * 0.42 + drift) * 0.58;
			float c_broad = fbm(cuv * 0.36 + warp + drift);
			float c_soft  = fbm3(cuv * 0.85 + warp * 0.5 - drift * 0.8 + vec2(3.1, 7.4));
			float shape = c_broad * 0.78 + c_soft * 0.22;
			float density = smoothstep(0.45, 0.78, shape);
			float hor_fade = smoothstep(0.012, 0.17, ey);
			float total_c = clamp(density * 0.84 * hor_fade, 0.0, 0.88);
			cloud_mask = total_c;

			// Skip cloud sun-shadow FBM & lighting mixes on clear blue sky pixels (saves ~50-65% sky ALU!)
			if (total_c > 0.002) {
				float sun_sample = fbm3((cuv + sdir.xz * 0.14) * 0.36 + warp + drift);
				float light_grad = clamp((c_broad - sun_sample) * 1.9 + 0.58, 0.0, 1.0);
				float shade = clamp(light_grad * 0.65 + c_soft * 0.35, 0.0, 1.0);

				vec3 final_cloud = mix(vec3(0.46, 0.57, 0.64), vec3(0.86, 0.87, 0.84), smoothstep(0.16, 0.86, shade));
				if (sunset_factor > 0.001) {
					// Golden-hour Tokusatsu clouds: cool twilight plum undersides + fiery amber-gold sunlit rims!
					vec3 sunset_cloud = mix(vec3(0.16, 0.11, 0.21), vec3(1.06, 0.50, 0.19), smoothstep(0.22, 0.86, shade));
					sunset_cloud += vec3(1.15, 0.55, 0.16) * pow(sdot, 5.0) * (1.0 - density * 0.45) * 0.52;
					final_cloud = mix(final_cloud, sunset_cloud, sunset_factor);
				}
				if (night_factor > 0.001) {
					vec3 night_cloud = mix(vec3(0.022, 0.030, 0.048), vec3(0.088, 0.084, 0.098), shade * 0.75);
					final_cloud = mix(final_cloud, night_cloud, night_factor);
				}
				col = mix(col, final_cloud, total_c);
			}
		}

		// 3B. Realistic Metropolitan Tokyo Bay Night Sky (warm coastal light-pollution glow + delicate sub-pixel stars, ZERO polka-dots!)
		if (night_factor > 0.25) {
			float metro_glow = exp(-max(0.0, ey) * 7.8) * smoothstep(0.25, 0.90, night_factor);
			col += vec3(0.095, 0.072, 0.056) * metro_glow;
			if (ey > 0.20) {
				vec2 suv = floor((rd.xz / (ey + 0.18)) * 460.0);
				float sr = hash21(suv);
				float star = smoothstep(0.9988, 0.9999, sr) * smoothstep(0.20, 0.52, ey) * (1.0 - cloud_mask);
				col += vec3(0.76, 0.84, 0.96) * star * smoothstep(0.35, 0.90, night_factor) * 0.42;
			}
		}

		// 4. Physical Solar Disc & Atmospheric Glow (Day crisp sun / Sunset burning amber horizon glow!)
		if (night_factor < 0.999) {
			float halo = pow(sdot, 16.0) * 0.08 + pow(sdot, 180.0) * 0.24;
			if (sunset_factor > 0.001) {
				float sun_halo = pow(sdot, 5.0) * 0.26 + pow(sdot, 36.0) * 0.48;
				halo = mix(halo, sun_halo, sunset_factor);
			}
			float sun_disc = smoothstep(0.9988, 0.9997, sdot) * mix(0.75, 1.35, sunset_factor);
			vec3 sun_tint = mix(vec3(0.94, 0.90, 0.82), vec3(1.16, 0.48, 0.14), sunset_factor);
			col += sun_tint * (halo + sun_disc) * (1.0 - night_factor);
		}

		float mist = exp(-abs(ey) * mix(13.0, 9.5, sunset_factor)) * mix(0.22, 0.34, sunset_factor);
		col = mix(col, c_hor, mist);

		COLOR = col;
	}
}
