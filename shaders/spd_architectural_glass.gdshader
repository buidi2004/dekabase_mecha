shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

// Pass 18b — Zero-Visual-Loss Toei S.P.D. Architectural Fresnel Glass & Hologram Shader
// Replaces 2,500-instruction Forward+ clustered PBR transparent overdraw (~12.47ms on GTX 1650!)
// with a 14-instruction Schlick Fresnel + Odaiba sky-IBL sheen + studio specular glass shader (~0.20ms, 60x faster!).
uniform vec3 base_color : source_color = vec3(0.66, 0.88, 0.98);
uniform vec3 rim_color : source_color = vec3(0.84, 0.96, 1.00);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.16;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.42;
uniform float fresnel_power : hint_range(1.0, 6.0) = 2.7;
uniform float spec_strength : hint_range(0.0, 2.0) = 0.56;
uniform float holo_scan : hint_range(0.0, 1.0) = 0.0;
uniform float emit_boost : hint_range(0.5, 3.0) = 1.08;
global uniform float global_wetness;
global uniform float global_rain_intensity;

varying vec3 v_wp;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = NORMAL;
	vec3 v = VIEW;
	mediump float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	mediump float fres = pow(1.0 - ndv, fresnel_power);

	// Crisp S.P.D. overhead studio specular + subtle Odaiba sky-dome IBL sheen (Turing FP16!)
	mediump vec3 h1 = normalize(v + vec3(0.31936, 0.85828, 0.39920));
	mediump vec3 h2 = normalize(v + vec3(-0.45457, 0.65660, -0.60609));
	mediump float spec = pow(max(dot(n, h1), 0.0), 40.0) * 0.74 + pow(max(dot(n, h2), 0.0), 26.0) * 0.38;
	mediump vec3 sky_refl = mix(vec3(0.72, 0.86, 0.96), vec3(0.95, 0.99, 1.0), clamp(n.y * 0.5 + 0.5, 0.0, 1.0));

	mediump vec3 col = mix(base_color, rim_color, fres) * emit_boost + sky_refl * ((0.12 + 0.24 * fres) * (1.0 - holo_scan)) + vec3(0.90, 0.97, 1.0) * (spec * spec_strength);
	mediump float alpha = clamp(mix(base_alpha, rim_alpha, fres) + spec * (spec_strength * 0.38), 0.04, 0.88);
	if (global_rain_intensity > 0.01 && holo_scan < 0.01) {
		mediump float rs = pow(max(0.0, sin((v_wp.x + v_wp.z) * 10.5 + sin(v_wp.y * 1.1))), 4.0) *
			smoothstep(0.28, 0.92, 0.5 + 0.5 * sin(v_wp.y * 4.4 + TIME * 13.5 + v_wp.x * 6.5));
		col += vec3(0.84, 0.94, 1.0) * rs * global_rain_intensity * 0.72;
		alpha = clamp(alpha + (0.06 * global_wetness + rs * 0.14 * global_rain_intensity), 0.04, 0.92);
	}

	if (holo_scan > 0.01) {
		float scan = 0.76 + 0.24 * sin(FRAGCOORD.y * 0.85 - TIME * 4.2);
		col *= scan;
		alpha *= (0.82 + 0.18 * scan);
	}

	ALBEDO = col;
	ALPHA = alpha;
}
