shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
// Ultra-lightweight Tokusatsu Console Electrical Smoke Wisp billboard shader (0 texture fetches!)

uniform vec4 smoke_color : source_color = vec4(0.66, 0.72, 0.80, 0.55);
uniform float fade = 1.0;

void vertex() {
	// Camera-facing billboard preserving scale
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float d = length(p);
	float wisp = sin(p.x * 4.5 + TIME * 2.2) * cos(p.y * 4.5 - TIME * 1.8) * 0.16;
	float a = smoothstep(0.96, 0.18, d + wisp) * smoke_color.a * clamp(fade, 0.0, 1.0);
	ALBEDO = smoke_color.rgb;
	ALPHA = a;
}
