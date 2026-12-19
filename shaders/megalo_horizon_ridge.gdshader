shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Atmospheric Coastal Horizon Ridge Shader for distant Kanagawa / Boso mountains
// Dissolves base waterline seamlessly into marine Odaiba horizon mist (eliminates bald "clay gumdrop" seams!)

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_wp;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 rock = texture(tex_albedo, v_wp.xz * 0.008).rgb;
	vec3 ridge_day = mix(vec3(0.30, 0.42, 0.52), vec3(0.42, 0.52, 0.60), rock.r);
	vec3 ridge_sun = mix(vec3(0.28, 0.16, 0.22), vec3(0.46, 0.24, 0.20), rock.r);
	vec3 ridge_ngt = vec3(0.025, 0.032, 0.048);
	vec3 base_c = mix(mix(ridge_day, ridge_sun, sunset_factor), ridge_ngt, night_factor);

	vec3 hor_col = mix(mix(vec3(0.64, 0.78, 0.86), vec3(0.88, 0.38, 0.14), sunset_factor), vec3(0.075, 0.068, 0.066), night_factor);
	// Soft marine horizon mist dissolving coastal ridges seamlessly into Tokyo Bay horizon (0 hard dark cone edges!)
	float base_mist = 1.0 - smoothstep(-4.0, 62.0, v_wp.y);
	float mist_w = clamp(base_mist * 0.90 + mix(0.42, 0.62, night_factor), 0.0, 0.96);

	ALBEDO = mix(base_c, hor_col, mist_w);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	EMISSION = hor_col * (base_mist * 0.24) * (1.0 - night_factor * 0.25);
}
