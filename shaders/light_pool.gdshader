shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

// Soft Radial-Falloff Warm Sodium Streetlamp Asphalt Pool (0 hard disc edges!)
uniform vec4 pool_color : source_color = vec4(1.0, 0.68, 0.24, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.54;

void fragment() {
	float r = length(UV * 2.0 - vec2(1.0));
	float f = clamp(1.0 - r, 0.0, 1.0);
	float falloff = f * f * sqrt(f);
	float a = falloff * intensity;
	ALBEDO = pool_color.rgb * a;
	ALPHA = a;
}
