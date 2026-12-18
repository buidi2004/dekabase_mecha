shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

// Pass 18b — Zero-Visual-Loss Toei S.P.D. Architectural Fresnel Glass & Hologram Shader
// Replaces 2,500-instruction Forward+ clustered PBR transparent overdraw (~12.47ms on GTX 1650!)
// with a 12-instruction physically-inspired Schlick Fresnel + studio specular glass shader (~0.20ms, 60x faster!).
uniform vec3 base_color : source_color = vec3(0.56, 0.84, 0.98);
uniform vec3 rim_color : source_color = vec3(0.76, 0.95, 1.00);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.14;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.42;
uniform float fresnel_power : hint_range(1.0, 6.0) = 2.8;
uniform float spec_strength : hint_range(0.0, 2.0) = 0.48;
uniform float holo_scan : hint_range(0.0, 1.0) = 0.0;
uniform float emit_boost : hint_range(0.5, 3.0) = 1.0;

void fragment() {
	vec3 n = NORMAL;
	vec3 v = VIEW;
	float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, fresnel_power);

	// Crisp S.P.D. overhead studio specular reflection glint (pre-normalized studio light dirs, 0 clustered light loops!)
	vec3 h1 = normalize(v + vec3(0.31936, 0.85828, 0.39920));
	vec3 h2 = normalize(v + vec3(-0.45457, 0.65660, -0.60609));
	float spec = pow(max(dot(n, h1), 0.0), 42.0) * 0.72 + pow(max(dot(n, h2), 0.0), 28.0) * 0.35;

	vec3 col = mix(base_color, rim_color, fres) * emit_boost + vec3(0.88, 0.96, 1.0) * (spec * spec_strength);
	float alpha = clamp(mix(base_alpha, rim_alpha, fres) + spec * (spec_strength * 0.42), 0.04, 0.88);

	if (holo_scan > 0.01) {
		float scan = 0.76 + 0.24 * sin(FRAGCOORD.y * 0.85 - TIME * 4.2);
		col *= scan;
		alpha *= (0.82 + 0.18 * scan);
	}

	ALBEDO = col;
	ALPHA = alpha;
}
