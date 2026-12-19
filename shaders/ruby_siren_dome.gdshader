shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Pass 7 — 2004 Toei Miniature Fluted Polycarbonate Blood-Ruby Siren Dome Shader (`crwl_008.jpg`, `uvfa_025.jpg`)
// Deep dark blood-crimson Fresnel grazing edges + subtle fluted internal prism facets + warm tungsten core glow!
uniform vec4 deep_ruby : source_color = vec4(0.16, 0.004, 0.008, 1.0);
uniform vec4 mid_ruby  : source_color = vec4(0.68, 0.018, 0.022, 1.0);
uniform vec4 core_glow : source_color = vec4(1.0, 0.16, 0.08, 1.0);
uniform float glow_energy : hint_range(0.0, 6.0) = 0.72;
uniform float flute_freq : hint_range(4.0, 48.0) = 18.0;
uniform float spin_speed : hint_range(0.0, 24.0) = 6.8;

varying vec3 v_loc_pos;
varying vec3 v_loc_nrm;
varying vec3 v_loc_eye;

void vertex() {
	v_loc_pos = VERTEX;
	v_loc_nrm = NORMAL;
	v_loc_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 n_view = normalize(NORMAL);
	vec3 v_dir = normalize(VIEW);
	float ndv = clamp(dot(n_view, v_dir), 0.0, 1.0);
	float om = 1.0 - ndv;
	float fres = om * om * sqrt(om);

	// Optical Polycarbonate IOR 1.49 Internal Parallax Refraction + Koito Parabolic Mirror Core!
	vec3 inc_loc = normalize(v_loc_pos - v_loc_eye);
	vec3 n_loc = normalize(v_loc_nrm);
	vec3 refr_loc = refract(inc_loc, n_loc, 1.0 / 1.49);
	vec3 core_pos = v_loc_pos + refr_loc * 0.14;
	float ang_outer = atan(v_loc_pos.z, v_loc_pos.x);
	float ang_core = atan(core_pos.z, core_pos.x);
	float flute = 0.5 + 0.5 * sin(ang_outer * flute_freq + v_loc_pos.y * 6.0);
	float rot_main = pow(0.5 + 0.5 * cos(ang_core - TIME * spin_speed), 5.0);
	float rot_back = pow(0.5 + 0.5 * cos(ang_core - TIME * spin_speed + 3.14159), 6.0) * 0.45;
	float mirror_sweep = clamp(rot_main + rot_back, 0.0, 1.25);
	float core_depth_focus = clamp(1.0 - abs(core_pos.y) * 1.15, 0.35, 1.0);
	float inner_sparkle = (ndv * ndv) * (0.50 + 0.50 * flute) * core_depth_focus;

	// Thick blood-ruby acrylic absorption: dark garnet at grazing angles, jewel crimson at center, hot halogen flash on mirror sweep!
	vec3 col = mix(mid_ruby.rgb, deep_ruby.rgb, clamp(fres * 0.92, 0.0, 1.0));
	col += vec3(0.55, 0.06, 0.04) * inner_sparkle * 0.48;
	vec3 hot_col = mix(core_glow.rgb, vec3(1.0, 0.86, 0.68), clamp(mirror_sweep * 0.65, 0.0, 0.65));

	ALBEDO = col;
	METALLIC = 0.12;
	ROUGHNESS = mix(0.04, 0.14, flute * 0.35);
	SPECULAR = 0.94;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.035;
	EMISSION = hot_col * glow_energy * (0.24 + 0.58 * inner_sparkle + 0.95 * mirror_sweep * (0.45 + 0.55 * flute)) * (1.0 - fres * 0.55);
}

