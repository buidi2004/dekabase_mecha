shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Pass 7 — 2004 Toei Studio-Painted Miniature Fiberglass & Anubicium Alloy Shader (`crwl_008.jpg`, `ref_suit_front.png`)
// - Micro-grain painted fiberglass roughness modulation (eliminates flat sterile CG plastic!)
// - Darkened panel-seam cavity AO grime + subtle metallic bevel edge wear
// - Tuned off-white highlight discipline for AgX filmic tonemapping
uniform vec4 albedo_color : source_color = vec4(0.80, 0.83, 0.86, 1.0);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.12;
uniform float roughness_val : hint_range(0.04, 1.0) = 0.38;
uniform float panel_scale : hint_range(0.05, 2.5) = 0.22;
uniform float panel_strength : hint_range(0.0, 0.40) = 0.14;
uniform float grime_strength : hint_range(0.0, 0.40) = 0.14;
uniform float rim_strength : hint_range(0.0, 0.60) = 0.14;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 14.0) = 0.0;
uniform float use_rest_custom = 0.0;
uniform float clearcoat_val : hint_range(0.0, 1.0) = 0.12;
uniform float fabric_sheen : hint_range(0.0, 1.0) = 0.0;
uniform float is_outdoor_armor = 1.0;
uniform sampler2D noise_lut : filter_linear, repeat_enable;
global uniform float global_wetness;
global uniform float global_rain_intensity;

varying vec3 v_local_pos;
varying vec3 v_local_nrm;
varying highp vec3 v_wp;
varying mediump float v_world_up;

mediump float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = (use_rest_custom > 0.5) ? CUSTOM0.xyz : VERTEX;
	v_local_nrm = (use_rest_custom > 0.5) ? CUSTOM1.xyz : abs(NORMAL);
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0, 1e-5, 0.0)).y;
}

void fragment() {
	vec3 p = v_local_pos * panel_scale;
	vec2 plane_p = v_local_pos.xy;
	vec2 p2 = p.xy;
	if (v_local_nrm.y >= v_local_nrm.x && v_local_nrm.y >= v_local_nrm.z) {
		plane_p = v_local_pos.xz;
		p2 = p.xz;
	} else if (v_local_nrm.x >= v_local_nrm.z) {
		plane_p = v_local_pos.yz;
		p2 = p.yz;
	}
	vec2 f = abs(fract(p2) - 0.5);
	vec2 line_w = smoothstep(0.470, 0.494, f);
	vec2 grime_w = smoothstep(0.425, 0.494, f);
	vec2 sub_f = abs(fract(p2 * 2.0) - 0.5);
	vec2 sub_line = smoothstep(0.486, 0.498, sub_f) * 0.40;
	mediump float seam = max(max(line_w.x, line_w.y), max(sub_line.x, sub_line.y));
	mediump float grime_band = max(grime_w.x, grime_w.y);

	// Studio-painted fiberglass micro-grain + <5.5m Metallic Car-Paint Micro-Flake + Gravity Dust (N.up)!
	mediump float grain = texture(noise_lut, plane_p * (1.45 / 128.0)).r;
	mediump float macro_w = texture(noise_lut, plane_p * (0.18 / 128.0) + vec2(0.17, 0.31)).g;
	highp vec3 d_cam = v_wp - CAMERA_POSITION_WORLD;
	mediump float flake_vis = 1.0 - smoothstep(30.25, 81.0, dot(d_cam, d_cam));
	mediump vec2 flake_rg = (flake_vis > 0.01) ? texture(noise_lut, plane_p * (5.20 / 128.0)).rg : vec2(0.5);
	mediump float flake_pop = step(0.68, flake_rg.r) * flake_vis * (1.0 - fabric_sheen);
	vec3 cell_id = floor(p);
	mediump float tile_var = hash31(cell_id);

	// Upward-Facing Gravity Dust Settle (`N · up` on sky-facing mecha shoulders/prow rooftops!)
	mediump float up_c = clamp(v_world_up, 0.0, 1.0);
	mediump float up_dust = up_c * up_c * up_c * (0.055 + 0.065 * macro_w) * is_outdoor_armor;
	mediump vec3 grime_tint = vec3(0.42, 0.44, 0.47);
	mediump vec3 col = albedo_color.rgb * (0.94 + 0.09 * tile_var) * (0.95 + 0.08 * macro_w);
	col = mix(col, col * vec3(0.86, 0.85, 0.81), up_dust);
	col = mix(col, col * grime_tint, grime_band * grime_strength);
	col *= (1.0 - seam * panel_strength * 2.5);

	// Subtle cool sky Fresnel edge catch-light + <5.5m metallic flake shimmer under Clearcoat
	vec3 n_gsaa = normalize(NORMAL + vec3(0.0, 0.0, 1e-5));
	mediump float ndv = clamp(dot(n_gsaa, normalize(VIEW + vec3(0.0, 0.0, 1e-5))), 0.0, 1.0);
	mediump float om = 1.0 - ndv;
	mediump float fres = om * om * om * sqrt(max(om, 0.0)) * rim_strength * (1.0 - seam * 0.65);
	col = clamp(col + vec3(0.84, 0.90, 0.96) * fres + vec3(0.95, 0.98, 1.0) * (flake_pop * 0.055), vec3(0.0), vec3(1.0));
	if (fabric_sheen > 0.01) {
		col = clamp(col + col * (om * om * 0.22 * fabric_sheen), vec3(0.0), vec3(1.0));
	}

	// Global dynamic rain wetness + vertical film droplets on outdoor armor/chassis
	mediump float wet_out = clamp(global_wetness * is_outdoor_armor, 0.0, 1.0);
	mediump float rain_streak = 0.0;
	if (wet_out > 0.005) {
		float rs_phase = fract(v_local_pos.y * 0.95 + macro_w * 4.0 + TIME * (0.4 + global_rain_intensity * 2.2));
		mediump float rs_col = smoothstep(0.60, 0.98, 0.5 + 0.5 * sin(plane_p.x * 19.0 + macro_w * 8.0));
		rain_streak = smoothstep(0.72, 0.98, rs_phase) * rs_col * global_rain_intensity;
		col *= mix(1.0, 0.85, wet_out * (1.0 - metallic_val * 0.55));
	}

	// Calibrated Geometric Specular Anti-Aliasing (Kaplanyan/Hill variance, capped safely for SSR-limiter compat)
	vec3 dndu = dFdx(n_gsaa);
	vec3 dndv = dFdy(n_gsaa);
	mediump float gsaa_var = min(max(dot(dndu, dndu), dot(dndv, dndv)), 0.14);
	mediump float base_rgh = clamp(roughness_val + (grain - 0.5) * 0.14 + seam * 0.24 + grime_band * 0.14 + up_dust * 1.4 - flake_pop * 0.16, 0.06, 0.96);
	base_rgh = mix(base_rgh, max(0.10, base_rgh * 0.38), wet_out * (1.0 - rain_streak * 0.45));
	mediump float aa_rgh = sqrt(clamp(base_rgh * base_rgh + gsaa_var * 0.80, 0.0, 1.0));

	ALBEDO = col;
	METALLIC = clamp(metallic_val * (1.0 - seam * 0.30 - grime_band * 0.25 - up_dust) + flake_pop * 0.14, 0.0, 1.0);
	ROUGHNESS = clamp(mix(aa_rgh, max(0.08, aa_rgh * 0.65), clearcoat_val * (1.0 - seam * 0.7)), 0.06, 0.96);
	SPECULAR = clamp(mix(0.58, 0.84, max(wet_out, clearcoat_val * 0.6)) + flake_pop * 0.28, 0.0, 1.0);
	AO = clamp(1.0 - seam * 0.42 - grime_band * 0.16, 0.45, 1.0);
	if (emission_energy > 0.001) {
		EMISSION = emission_color.rgb * emission_energy * (1.0 - seam * 0.35);
	}
}
