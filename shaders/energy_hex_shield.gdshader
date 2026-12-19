shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec4 base_color : source_color = vec4(0.18, 0.86, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.85, 0.98, 1.0, 1.0);
uniform float hex_scale = 18.0;
uniform float base_alpha = 0.14;
uniform float rim_power = 2.4;
uniform float pulse_speed = 2.8;
uniform float clip_below_y = -999.0;
uniform float ground_rim_y = -999.0;
uniform float uv_edge_fade : hint_range(0.0, 0.5) = 0.0;

varying vec3 v_world_pos;

const vec2 HEX_N = vec2(0.5, 0.8660254);

float hex_dist(vec2 p) {
	p = abs(p);
	return max(dot(p, HEX_N), p.x);
}

float hex_grid(vec2 uv) {
	const vec2 r = vec2(1.0, 1.7320508);
	const vec2 h = vec2(0.5, 0.8660254);
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float d = 0.5 - hex_dist(gv);
	return smoothstep(0.06, 0.015, d);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Branchless clip mask (avoids `discard;` so GTX 1650 Early-Z hardware culling stays 100% active!)
	float clip_m = step(clip_below_y, v_world_pos.y);
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), rim_power);
	vec2 grid_uv = UV * vec2(hex_scale * 2.0, hex_scale);
	float hline = hex_grid(grid_uv);
	float scan = 0.5 + 0.5 * sin(v_world_pos.y * 0.35 - TIME * pulse_speed);
	float grim = (ground_rim_y > -100.0) ? smoothstep(3.6, 0.0, abs(v_world_pos.y - ground_rim_y)) : 0.0;
	float r_uv = length((UV - vec2(0.5)) * 2.0);
	float efade = (uv_edge_fade > 0.001) ? smoothstep(1.0, 1.0 - uv_edge_fade, r_uv) : 1.0;
	float erim = (uv_edge_fade > 0.001) ? smoothstep(1.0, 1.0 - uv_edge_fade * 0.42, r_uv) * smoothstep(1.0 - uv_edge_fade * 1.18, 1.0 - uv_edge_fade * 0.42, r_uv) : 0.0;
	float energy = clamp(base_alpha + hline * 0.68 + fresnel * 0.36 + scan * hline * 0.22 + grim * 0.72 + erim * 0.58, 0.0, 0.78) * clip_m * efade;
	vec3 col = mix(base_color.rgb, rim_color.rgb, clamp(fresnel * 0.58 + hline * 0.65 + grim * 0.85 + erim * 0.80, 0.0, 1.0));
	ALBEDO = col * (1.25 + fresnel * 0.92 + hline * 1.48 + grim * 2.6 + erim * 1.85);
	ALPHA = energy;
}
