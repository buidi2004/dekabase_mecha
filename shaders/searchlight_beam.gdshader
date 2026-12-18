shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Soft Volumetric Fresnel-Faded Tokusatsu Night Searchlight Beam (q_spd_base_04.jpg!)
// Eliminates hard geometric cylinder edges completely.

uniform vec4 beam_color : source_color = vec4(0.76, 0.88, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float height_fade = smoothstep(0.0, 0.08, UV.y) * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.55);
	float alpha = edge * height_fade * intensity;
	ALBEDO = beam_color.rgb * alpha;
	ALPHA = alpha;
}
