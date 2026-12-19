shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

// Analytical Ray-Cone Searchlight Beam w/ Beer-Lambert Extinction (zero depth-buffer copy stall!)
uniform vec4 beam_color : source_color = vec4(0.76, 0.88, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	mediump float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	mediump float edge = ndv * ndv * ndv * sqrt(ndv);
	mediump float beer = exp(-UV.y * 1.95) * smoothstep(1.0, 0.68, UV.y);
	mediump float height_fade = smoothstep(0.0, 0.14, UV.y) * beer;
	mediump float alpha = min(1.0, (edge * 0.88 + ndv * ndv * ndv * 0.25) * height_fade * intensity * 1.95);
	ALBEDO = beam_color.rgb * alpha;
	ALPHA = alpha;
}
