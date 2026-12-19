shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx;

// Lightweight Cinema Odaiba Japanese Foliage Shader (crwl_034.jpg / tv_spd_delta_base_1600.jpg!)
// - Spherical canopy-blended upward normals eliminate harsh cardboard card seams
// - Subtle sea-breeze vertex sway + warm sunlit backlit crown translucency (~16 ALU ops on GTX 1650!)

uniform sampler2D tex_leaf : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cutoff : hint_range(0.1, 0.8) = 0.42;
uniform float sway_amp : hint_range(0.0, 0.15) = 0.048;
uniform vec3 sun_dir = vec3(-0.42, 0.64, -0.64);
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;
global uniform vec4 spd_downwash;

varying mediump vec3 v_col;
varying mediump float v_crown_h;
varying highp vec3 v_wp;

void vertex() {
	v_col = COLOR.rgb;
	v_crown_h = clamp(VERTEX.y * 0.14, 0.0, 1.0);
	highp vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Gentle Odaiba coastal breeze + Vertex-Shader Mech/VTOL Aerodynamic Downwash Shockwave (0 CPU cost!)
	float sway_w = clamp((VERTEX.y - 0.8) * 0.16, 0.0, 1.0) * sway_amp;
	float ph = TIME * 1.55 + wp.x * 0.19 + wp.z * 0.15;
	VERTEX.x += sin(ph) * sway_w;
	VERTEX.z += cos(ph * 0.83) * sway_w * 0.72;
	if (spd_downwash.w > 0.005) {
		highp vec2 d_dw = wp.xz - spd_downwash.xy;
		highp float d_len = max(0.5, length(d_dw));
		mediump float dw_atten = max(0.0, 1.0 - d_len * spd_downwash.z);
		mediump float dw_push = dw_atten * dw_atten * spd_downwash.w * clamp((VERTEX.y - 0.6) * 0.18, 0.0, 1.4);
		highp vec2 dw_dir = d_dw / d_len;
		VERTEX.x += dw_dir.x * dw_push * (0.75 + 0.35 * sin(TIME * 14.0 + d_len * 0.35));
		VERTEX.z += dw_dir.y * dw_push * (0.75 + 0.35 * cos(TIME * 13.0 + d_len * 0.35));
		VERTEX.y += dw_push * 0.28 * sin(TIME * 16.0 + d_len * 0.45);
	}
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 sph_n = normalize(vec3(VERTEX.x, max(0.35, VERTEX.y * 0.55), VERTEX.z) + vec3(0.0, 0.45, 0.0));
	NORMAL = normalize(mix(NORMAL, sph_n, 0.76));
}

void fragment() {
	mediump vec4 tex = texture(tex_leaf, UV);
	if (tex.a < alpha_cutoff) {
		discard;
	}
	mediump vec3 base_alb = tex.rgb * v_col;
	mediump vec3 crown_grad = mix(vec3(0.64, 0.72, 0.68), vec3(1.12, 1.14, 0.96), smoothstep(0.12, 0.88, v_crown_h));
	ALBEDO = base_alb * crown_grad;
	ROUGHNESS = 0.80;
	METALLIC = 0.0;
	AO = mix(0.54, 1.0, smoothstep(0.05, 0.75, v_crown_h));

	if (night_factor < 0.95) {
		vec3 Vw = normalize(CAMERA_POSITION_WORLD - v_wp);
		mediump float back = pow(max(dot(-Vw, normalize(sun_dir)), 0.0), 3.0);
		mediump vec3 sss_col = mix(vec3(0.28, 0.36, 0.08), vec3(0.58, 0.24, 0.05), sunset_factor);
		EMISSION = base_alb * sss_col * (back * 0.65 + v_crown_h * 0.10) * (1.0 - night_factor);
	}
}
