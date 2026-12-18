shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Soft Radial-Falloff Warm Sodium Streetlamp Asphalt Pool (0 hard disc edges!)
uniform vec4 pool_color : source_color = vec4(1.0, 0.72, 0.32, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.34;

void fragment() {
	float r = length(UV * 2.0 - vec2(1.0));
	float falloff = pow(clamp(1.0 - r, 0.0, 1.0), 2.4);
	float a = falloff * intensity;
	ALBEDO = pool_color.rgb * a;
	ALPHA = a;
}
