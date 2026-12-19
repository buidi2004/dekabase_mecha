shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Procedural Crackling High-Voltage Console Short-Circuit Electric Arc Bolt (0 textures!)

uniform vec3 arc_core : source_color = vec3(0.92, 0.98, 1.0);
uniform vec3 arc_glow : source_color = vec3(0.22, 0.72, 1.0);
uniform float intensity = 1.0;
uniform float seed = 1.0;

void fragment() {
	vec2 uv = UV;
	float t = floor(TIME * 32.0) * 0.37 + seed * 13.7;
	// Multi-octave jagged lightning centerline
	float jig = sin(uv.x * 16.0 + t * 5.0) * 0.14
	          + sin(uv.x * 37.0 - t * 11.0) * 0.08
	          + cos(uv.x * 64.0 + t * 17.0) * 0.04;
	float ends = sin(uv.x * 3.14159265);
	float dist = abs(uv.y - (0.5 + jig * ends));
	float core = smoothstep(0.075, 0.008, dist) * ends;
	float halo = exp(-dist * 9.5) * ends * 0.85;
	float a = clamp((core + halo) * intensity, 0.0, 1.0);
	ALBEDO = (arc_glow * halo * 2.8 + arc_core * core * 5.2) * intensity;
	ALPHA = a;
}
