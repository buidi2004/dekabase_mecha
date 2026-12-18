shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// True HDR Additive Tokusatsu Welding / Console / Brake-Skid Spark & Soft-Halo Starburst Shader
// Outputs genuine >1.0 HDR radiance (bypassing Godot 4 StandardMaterial3D UNSHADED ignoring emission!)
uniform vec4 core_color : source_color = vec4(1.0, 0.99, 0.92, 1.0);
uniform vec4 tail_color : source_color = vec4(1.0, 0.52, 0.06, 1.0);
uniform float hdr_energy = 10.5;
uniform float fade_alpha = 1.0;
uniform float radial_fresnel = 0.0;

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	if (radial_fresnel > 0.01) {
		float rf = pow(ndv, radial_fresnel);
		float core_pin = pow(ndv, radial_fresnel * 2.1);
		vec3 fcol = mix(tail_color.rgb, core_color.rgb, clamp(core_pin * 1.45, 0.0, 1.0));
		ALBEDO = fcol * hdr_energy * (0.28 + 0.72 * core_pin);
		ALPHA = clamp(rf * fade_alpha, 0.0, 1.0);
	} else {
		float along = clamp(UV.y, 0.0, 1.0);
		float radial = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
		float hot = pow(clamp(radial * 0.72 + ndv * 0.45, 0.0, 1.0), 1.6) * smoothstep(0.0, 0.65, along);
		float taper = smoothstep(0.0, 0.14, along) * smoothstep(1.0, 0.84, along);
		vec3 col = mix(tail_color.rgb, core_color.rgb, clamp(hot * 1.25, 0.0, 1.0));
		ALBEDO = col * hdr_energy * (0.45 + 0.55 * hot);
		ALPHA = clamp((0.35 + 0.65 * radial) * taper * fade_alpha, 0.0, 1.0);
	}
}
