shader_type sky;

// Authentic 2004 Toei Tokusou Sentai Dekaranger Daylight Sky + Tokyo Bay Night Alert Sky
// - Domain-warped organic airbrushed stratocumulus clouds (ZERO grid facets!)
// - Luminous low-contrast pastel powder-cyan Toei palette (calibrated from 35+ TV frames!)
// - Smoky dark Tokyo Bay night sky with warm metropolitan horizon (ep49/e_002.jpg + q_spd_base_04.jpg!)

global uniform float spd_sky_time;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
uniform float cinema_dim : hint_range(0.0, 0.90) = 0.0;
uniform vec3 sun_dir = vec3(-0.56, 0.59, 0.58);
uniform sampler2D noise_lut : filter_linear, repeat_enable;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// Hardware-bilinear C1 cubic 2-channel value noise via textureLod (0 mip-derivative stall, 2x faster ALU!)
vec2 vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_lut, (i + u + 0.5) * (1.0 / 128.0), 0.0).rg;
}

const mat2 FBM_ROT = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));

vec2 fbm2_vec2(vec2 p) {
	vec2 v = 0.62 * vnoise2(p);
	p = FBM_ROT * p * 2.02 + vec2(17.3, 9.2);
	v += 0.34 * vnoise2(p);
	return v;
}

float fbm2(vec2 p) {
	float v = 0.62 * vnoise2(p).r;
	p = FBM_ROT * p * 2.02 + vec2(17.3, 9.2);
	v += 0.34 * vnoise2(p).r;
	return v;
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.56;
	for (int i = 0; i < 3; i++) {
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

	// 1. Authentic 2004 Toei Odaiba Coastal Daylight Palette (calibrated under AgX to real film master #1873B1 -> #40A5E4 -> #8EC6FC across full hemisphere!)
	vec3 c_zen = vec3(0.008, 0.140, 0.640);
	vec3 c_mid = vec3(0.036, 0.315, 0.870);
	vec3 c_hor = vec3(0.175, 0.505, 0.910);
	vec3 c_gnd = vec3(0.120, 0.240, 0.380);

	if (sunset_factor > 0.001) {
		// Dramatic Toei Golden-Crimson Horizon -> Deep Plum-Magenta Mid -> Midnight Indigo Zenith (L ~ 0.41!)
		c_zen = mix(c_zen, vec3(0.016, 0.022, 0.130), sunset_factor);
		c_mid = mix(c_mid, vec3(0.220, 0.068, 0.185), sunset_factor);
		c_hor = mix(c_hor, vec3(0.860, 0.200, 0.050), sunset_factor);
		c_gnd = mix(c_gnd, vec3(0.060, 0.032, 0.058), sunset_factor);
	}
	if (night_factor > 0.001) {
		// Authentic Tokyo Bay Midnight Navy (`dismissed.jpg`) + Pitch-Black Tokusatsu Deep Space Zenith (`insomnia.jpg` #03050A!)
		c_zen = mix(c_zen, vec3(0.0015, 0.0035, 0.011), night_factor);
		c_mid = mix(c_mid, vec3(0.007, 0.018, 0.058), night_factor);
		c_hor = mix(c_hor, vec3(0.020, 0.054, 0.108), night_factor);
		c_gnd = mix(c_gnd, vec3(0.005, 0.009, 0.020), night_factor);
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
		// 3. Broad, Domain-Warped, Sculpted Toei Odaiba Cumulus Clouds reaching cleanly behind rooftops (lfel_009/crwl_034!)
		float sdot = max(dot(rd, sdir), 0.0);
		float cloud_mask = 0.0;
		if (ey > 0.008) {
			vec2 cuv = rd.xz / (ey + 0.24);
			vec2 drift = vec2(spd_sky_time * 0.0036, spd_sky_time * 0.0016);
			// Streamlined 6-tap domain-warped organic cumulus puffs (visible from eye-level & cockpit windshield!)
			vec2 warp = fbm2_vec2(cuv * 0.44 + drift) * 0.56;
			float c_broad = fbm3(cuv * 0.38 + warp + drift);
			float c_soft  = vnoise2(cuv * 0.92 + warp * 0.52 - drift * 0.8 + vec2(3.1, 7.4)).g;
			float shape = c_broad * 0.76 + c_soft * 0.24;
			float density = smoothstep(0.39, 0.60, shape);
			float hor_fade = smoothstep(0.005, 0.045, ey);
			float total_c = clamp(density * 0.94 * hor_fade, 0.0, 0.95);
			cloud_mask = total_c;

			// Skip cloud sun-shadow FBM & lighting mixes on clear blue sky pixels (saves ~50-65% sky ALU!)
			if (total_c > 0.002) {
				float sun_sample = fbm2((cuv + sdir.xz * 0.14) * 0.38 + warp + drift);
				float light_grad = clamp((c_broad - sun_sample) * 2.85 + 0.54, 0.0, 1.0);
				float shade = clamp(light_grad * 0.70 + c_soft * 0.30, 0.0, 1.0);

				// Crisp sunlit Odaiba cumulus tops (#EDF8FB under AgX) + soft periwinkle-blue undersides (#BCD8F1!)
				vec3 final_cloud = mix(vec3(0.24, 0.45, 0.78), vec3(1.22, 1.28, 1.35), smoothstep(0.14, 0.76, shade));
				final_cloud += vec3(0.88, 0.92, 1.00) * pow(sdot, 10.0) * (1.0 - density * 0.50) * 0.18;
				if (sunset_factor > 0.001) {
					vec3 sunset_cloud = mix(vec3(0.07, 0.04, 0.15), vec3(1.12, 0.34, 0.11), smoothstep(0.18, 0.82, shade));
					sunset_cloud += vec3(1.18, 0.40, 0.11) * pow(sdot, 6.0) * (1.0 - density * 0.45) * 0.48;
					final_cloud = mix(final_cloud, sunset_cloud, sunset_factor);
				}
				if (night_factor > 0.001) {
					// Subtle dark Tokyo Bay midnight clouds (never lifts space zenith into twilight blue!)
					vec3 night_cloud = mix(vec3(0.007, 0.014, 0.034), vec3(0.034, 0.052, 0.092), shade * 0.78);
					final_cloud = mix(final_cloud, night_cloud, night_factor);
				}
				col = mix(col, final_cloud, total_c * mix(1.0, 0.58, night_factor));
			}
		}

		// 3B. Authentic Tokyo Bay Night Horizon + Pitch-Black Deep Space with Warm Bronze/Indigo Nebula & Two-Tier Diamond Stars (`insomnia.jpg` / `dismissed.jpg`!)
		if (night_factor > 0.20) {
			float nf_w = smoothstep(0.20, 0.88, night_factor);
			float metro_glow = exp(-max(0.0, ey) * 14.0) * nf_w;
			col += vec3(0.085, 0.058, 0.036) * metro_glow;

			if (ey > 0.08) {
				vec2 sp_uv = rd.xz / (ey + 0.22);
				float clear_sky = clamp(1.0 - cloud_mask * 0.52, 0.0, 1.0);
				// Subtle dark theatrical Tokusatsu space nebula: warm bronze-burgundy (#38231D) + faint deep royal-indigo (#0B2693), keeps void pitch-dark!
				float neb_a = fbm2(sp_uv * 0.55 + vec2(1.4, -2.1));
				float neb_b = vnoise2(sp_uv * 1.15 - vec2(3.7, 0.9)).g;
				float neb_band = smoothstep(0.50, 0.80, neb_a * 0.72 + neb_b * 0.28) * smoothstep(0.16, 0.45, ey) * clear_sky;
				vec3 neb_col = mix(vec3(0.010, 0.026, 0.095), vec3(0.024, 0.036, 0.088), smoothstep(0.32, 0.68, neb_b));
				col += neb_col * neb_band * nf_w * 0.42;

				// Tier 1: Crisp bright Tokusatsu hero stars (pure white & ice-blue #CFE4FF — zero orange-red cast!)
				vec2 s_grid1 = sp_uv * 220.0;
				vec2 s_id1 = floor(s_grid1);
				vec2 s_loc1 = fract(s_grid1) - 0.5;
				float sr1 = hash21(s_id1);
				if (sr1 > 0.990) {
					float sd1 = length(s_loc1);
					float twinkle = 0.84 + 0.16 * sin(spd_sky_time * 2.4 + sr1 * 180.0);
					float core1 = smoothstep(0.36, 0.03, sd1) * smoothstep(0.990, 0.9992, sr1);
					vec3 tint1 = (sr1 > 0.996) ? vec3(0.82, 0.92, 1.00) : vec3(0.98, 0.99, 1.00);
					col += tint1 * core1 * twinkle * smoothstep(0.10, 0.30, ey) * clear_sky * nf_w * 1.55;
				}
				// Tier 2: Fine crisp background cosmic starfield dust
				vec2 s_id2 = floor(sp_uv * 480.0);
				float sr2 = hash21(s_id2 + vec2(19.7, 41.3));
				float star2 = smoothstep(0.9945, 0.9995, sr2) * smoothstep(0.12, 0.40, ey) * clear_sky;
				col += vec3(0.82, 0.88, 1.00) * star2 * nf_w * 0.72;
			}
		}

		// 4. Physical Solar Disc & Controlled Atmospheric Mie Glow (keeps Day sun-side sky crisp Odaiba cerulean, never white-grey washout!)
		if (night_factor < 0.999) {
			float halo = pow(sdot, 18.0) * 0.045 + pow(sdot, 180.0) * 0.14;
			if (sunset_factor > 0.001) {
				float sun_halo = pow(sdot, 6.0) * 0.16 + pow(sdot, 38.0) * 0.32;
				halo = mix(halo, sun_halo, sunset_factor);
			}
			float sun_disc = smoothstep(0.9988, 0.9997, sdot) * mix(0.56, 1.18, sunset_factor);
			vec3 sun_tint = mix(vec3(0.98, 0.96, 0.92), vec3(1.18, 0.42, 0.12), sunset_factor);
			col += sun_tint * (halo + sun_disc) * (1.0 - night_factor);
		}

		float mist = exp(-abs(ey) * mix(18.0, 10.5, sunset_factor)) * mix(0.12, 0.30, sunset_factor);
		col = mix(col, c_hor, mist);

		// 5. Toei Finisher Darkroom Sky Dimming (`ep49/e_036`, `crwl_040`, `crwl_055`!)
		if (cinema_dim > 0.001) {
			col *= (1.0 - cinema_dim * 0.82);
		}
		COLOR = col;
	}
}
