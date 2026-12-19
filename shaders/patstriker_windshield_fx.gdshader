shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Procedural Armored PatStriker Windshield Combat Physics FX (0 texture lookups, 0 cost when idle!)
// Renders: (1) Corner Armored-Glass Stress Fractures, (2) Expanding Kinetic Impact Ripple Ring,
//          (3) High-Voltage Justice/Parry Perimeter Plasma Arcs, (4) High-Speed Sprint Wind Streaks!

uniform float crack_lvl : hint_range(0.0, 1.0) = 0.0;
uniform float impact_ripple : hint_range(0.0, 1.0) = 0.0;
uniform vec2 impact_uv = vec2(0.32, 0.42);
uniform float energy_arc : hint_range(0.0, 1.0) = 0.0;
uniform float speed_streak : hint_range(0.0, 1.0) = 0.0;
uniform vec3 arc_color : source_color = vec3(0.35, 0.88, 1.0);

float _hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float _crack_lines(vec2 uv, vec2 origin, float scale_f) {
	vec2 d = uv - origin;
	float dist = length(d);
	float ang = atan(d.y, d.x);
	// Radial jagged stress rays + concentric fracture rings
	float ray_id = floor(ang * 4.2 + sin(dist * 18.0) * 0.45);
	float ray_jit = sin(ang * 13.0 + dist * 24.0 + ray_id * 2.7);
	float radial = smoothstep(0.06, 0.0, abs(fract(ang * 2.1 + ray_jit * 0.05) - 0.5)) * smoothstep(scale_f, 0.02, dist);
	float ring = smoothstep(0.012, 0.0, abs(fract(dist * 7.5 + sin(ang * 5.0) * 0.12) - 0.5)) * smoothstep(scale_f * 0.85, 0.04, dist);
	return clamp(radial * 0.85 + ring * 0.65, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec3 col = vec3(0.0);
	float alpha = 0.0;

	// Edge vignette mask so center targeting reticle ALWAYS stays 100% crystal clear!
	vec2 c = (uv - vec2(0.5)) * vec2(1.75, 1.0);
	float edge_r = length(c);
	float edge_mask = smoothstep(0.34, 0.78, edge_r);

	// 1. Armored-Glass Corner Stress Fractures (auto-heals as HP recovers!)
	if (crack_lvl > 0.01) {
		float cr1 = _crack_lines(uv, vec2(0.08, 0.86), 0.34 * crack_lvl + 0.08);
		float cr2 = _crack_lines(uv, vec2(0.92, 0.82), 0.30 * crack_lvl + 0.06);
		float cr3 = _crack_lines(uv, impact_uv, 0.28 * crack_lvl);
		float cr = clamp(cr1 + cr2 + cr3 * edge_mask, 0.0, 1.0) * crack_lvl;
		col += vec3(0.62, 0.90, 1.0) * cr * 1.15;
		alpha = max(alpha, cr * 0.78);
	}

	// 2. Expanding Kinetic Shockwave Impact Ripple Ring across Armored Glass!
	if (impact_ripple > 0.01) {
		float rad = (1.0 - impact_ripple) * 0.95;
		float d = length((uv - impact_uv) * vec2(1.6, 1.0));
		float r1 = (d - rad) * (1.0 / 0.045);
		float r2 = (d - rad * 0.72) * (1.0 / 0.025);
		float ring = exp(-(r1 * r1)) * impact_ripple;
		float ring2 = exp(-(r2 * r2)) * impact_ripple * 0.6;
		col += mix(vec3(1.0, 0.72, 0.28), arc_color, 0.45) * (ring + ring2) * 1.6;
		alpha = max(alpha, (ring + ring2) * 0.85);
	}

	// 3. Perimeter Electrostatic Plasma Arcs (JUSTICE FLASH / Guard Parry / Overdrive!)
	if (energy_arc > 0.01) {
		float ang = atan(c.y, c.x);
		float bolt = sin(ang * 14.0 + t * 28.0) * 0.05 + cos(ang * 23.0 - t * 36.0) * 0.03;
		float bd = (edge_r - (0.74 + bolt)) * (1.0 / 0.032);
		float band = exp(-(bd * bd)) * energy_arc;
		float flicker = 0.65 + 0.35 * step(0.35, _hash21(vec2(floor(t * 24.0), floor(ang * 8.0))));
		col += arc_color * band * flicker * 2.1;
		alpha = max(alpha, band * flicker * 0.85);
	}

	// 4. High-Speed Slipstream Speed-Lines along outer windshield borders when sprinting!
	if (speed_streak > 0.01) {
		float ang = atan(c.y, c.x);
		float sp1 = max(0.0, sin(ang * 26.0 + floor(t * 14.0) * 1.7));
		float sp2 = sp1 * sp1; float sp4 = sp2 * sp2; float sp8 = sp4 * sp4;
		float spoke = sp8 * sp4 * sp2;
		float streak_wave = fract(edge_r * 3.5 - t * 5.2);
		float s_val = spoke * smoothstep(0.0, 0.3, streak_wave) * smoothstep(1.0, 0.6, streak_wave) * edge_mask * speed_streak;
		col += vec3(0.75, 0.94, 1.0) * s_val * 0.85;
		alpha = max(alpha, s_val * 0.55);
	}

	// Zero-discard Early-Z additive output (exact algebraic no-op when alpha==0!)
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.95);
}
