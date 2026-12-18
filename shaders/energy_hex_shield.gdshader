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

varying vec3 v_world_pos;

float hex_dist(vec2 p) {
	p = abs(p);
	return max(dot(p, normalize(vec2(1.0, 1.7320508))), p.x);
}

float hex_grid(vec2 uv) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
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
	if (v_world_pos.y < clip_below_y) {
		discard;
	}
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), rim_power);
	vec2 grid_uv = UV * vec2(hex_scale * 2.0, hex_scale);
	float hline = hex_grid(grid_uv);
	float scan = 0.5 + 0.5 * sin(v_world_pos.y * 0.35 - TIME * pulse_speed);
	float grim = (ground_rim_y > -100.0) ? smoothstep(3.6, 0.0, abs(v_world_pos.y - ground_rim_y)) : 0.0;
	float energy = clamp(base_alpha + hline * 0.68 + fresnel * 0.36 + scan * hline * 0.22 + grim * 0.72, 0.0, 0.74);
	vec3 col = mix(base_color.rgb, rim_color.rgb, clamp(fresnel * 0.58 + hline * 0.65 + grim * 0.85, 0.0, 1.0));
	ALBEDO = col * (1.25 + fresnel * 0.92 + hline * 1.48 + grim * 2.6);
	ALPHA = energy;
}
