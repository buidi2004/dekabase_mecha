shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Pass 7 — 2004 Toei Miniature Fluted Polycarbonate Blood-Ruby Siren Dome Shader (`crwl_008.jpg`, `uvfa_025.jpg`)
// Deep dark blood-crimson Fresnel grazing edges + subtle fluted internal prism facets + warm tungsten core glow!
uniform vec4 deep_ruby : source_color = vec4(0.16, 0.004, 0.008, 1.0);
uniform vec4 mid_ruby  : source_color = vec4(0.68, 0.018, 0.022, 1.0);
uniform vec4 core_glow : source_color = vec4(1.0, 0.16, 0.08, 1.0);
uniform float glow_energy : hint_range(0.0, 6.0) = 0.72;
uniform float flute_freq : hint_range(4.0, 48.0) = 18.0;

varying vec3 v_loc_pos;
varying vec3 v_loc_nrm;

void vertex() {
	v_loc_pos = VERTEX;
	v_loc_nrm = NORMAL;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.4);

	// Subtle internal acrylic Fresnel flute ridges catching studio key light
	float ang = atan(v_loc_pos.z, v_loc_pos.x);
	float flute = 0.5 + 0.5 * sin(ang * flute_freq + v_loc_pos.y * 6.0);
	float inner_sparkle = pow(ndv, 2.2) * (0.65 + 0.35 * flute);

	// Thick blood-ruby acrylic absorption: dark garnet at grazing angles, jewel crimson at center!
	vec3 col = mix(mid_ruby.rgb, deep_ruby.rgb, clamp(fres * 0.92, 0.0, 1.0));
	col += vec3(0.45, 0.04, 0.03) * inner_sparkle * 0.45;

	ALBEDO = col;
	METALLIC = 0.12;
	ROUGHNESS = mix(0.05, 0.14, flute * 0.35);
	SPECULAR = 0.92;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
	EMISSION = core_glow.rgb * glow_energy * (0.28 + 0.72 * inner_sparkle) * (1.0 - fres * 0.65);
}

