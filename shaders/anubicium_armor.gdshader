shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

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
uniform sampler2D noise_lut : filter_linear, repeat_enable;

varying vec3 v_local_pos;
varying vec3 v_local_nrm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = mix(VERTEX, CUSTOM0.xyz, use_rest_custom);
	v_local_nrm = mix(abs(NORMAL), CUSTOM1.xyz, use_rest_custom);
}

void fragment() {
	vec3 p = v_local_pos * panel_scale;
	vec2 plane_p = v_local_pos.xy;
	vec2 p2 = p.xy;
	if (v_local_nrm.y > 0.6) {
		plane_p = v_local_pos.xz;
		p2 = p.xz;
	} else if (v_local_nrm.x > 0.6) {
		plane_p = v_local_pos.yz;
		p2 = p.yz;
	}
	vec2 f = abs(fract(p2) - 0.5);
	vec2 line_w = smoothstep(0.470, 0.494, f);
	vec2 grime_w = smoothstep(0.425, 0.494, f);
	vec2 sub_f = abs(fract(p2 * 2.0) - 0.5);
	vec2 sub_line = smoothstep(0.486, 0.498, sub_f) * 0.40;
	float seam = max(max(line_w.x, line_w.y), max(sub_line.x, sub_line.y));
	float grime_band = max(grime_w.x, grime_w.y);

	// Studio-painted fiberglass micro-grain + macro weathering via L1-cached RG8 LUT (2 TMU taps instead of 16 3D hashes!)
	float grain = texture(noise_lut, plane_p * (1.45 / 128.0)).r;
	float macro_w = texture(noise_lut, plane_p * (0.18 / 128.0) + vec2(0.17, 0.31)).g;
	vec3 cell_id = floor(p);
	float tile_var = hash31(cell_id);

	vec3 grime_tint = vec3(0.42, 0.44, 0.47);
	vec3 col = albedo_color.rgb * (0.94 + 0.09 * tile_var) * (0.95 + 0.08 * macro_w);
	col = mix(col, col * grime_tint, grime_band * grime_strength);
	col *= (1.0 - seam * panel_strength * 2.5);

	// Subtle cool sky Fresnel edge catch-light separating giant white/blue/black armor volumes
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.4) * rim_strength * (1.0 - seam * 0.65);
	col = clamp(col + vec3(0.84, 0.90, 0.96) * fres, vec3(0.0), vec3(1.0));

	ALBEDO = col;
	METALLIC = clamp(metallic_val * (1.0 - seam * 0.30 - grime_band * 0.25), 0.0, 1.0);
	ROUGHNESS = clamp(roughness_val + (grain - 0.5) * 0.14 + seam * 0.24 + grime_band * 0.14, 0.08, 0.96);
	SPECULAR = 0.58;
	AO = clamp(1.0 - seam * 0.42 - grime_band * 0.16, 0.45, 1.0);
	if (emission_energy > 0.001) {
		EMISSION = emission_color.rgb * emission_energy * (1.0 - seam * 0.35);
	}
}
