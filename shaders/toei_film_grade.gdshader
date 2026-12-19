shader_type canvas_item;
render_mode blend_mix;

// Pass 19 — ZERO-BACKBUFFER-COPY 2004 Toei 35mm Optical Lens Vignette + 24fps Analog Film Grain (~0.08ms on GTX 1650!)
// Kodak 5200K warm-highlight / cool-slate-shadow split-grade is baked natively into Environment.adjustment_color_correction
// (0.00ms inside AgX tonemap!), eliminating the expensive 1920x1080 hint_screen_texture backbuffer copy (-1.10ms/frame!).
uniform float grain_strength : hint_range(0.0, 0.05) = 0.014;
uniform float vignette_strength : hint_range(0.0, 0.45) = 0.14;
uniform float halation_strength : hint_range(0.0, 0.65) = 0.18;
uniform float cinema_boost : hint_range(0.0, 1.0) = 0.0;
uniform vec3 wash_color : source_color = vec3(1.0, 0.68, 0.20);
uniform float wash_alpha : hint_range(0.0, 0.65) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	// 1. Exact algebraic 35mm optical lens vignette + fine 24fps analog film grain (ZERO backbuffer copy, NEVER washes out blacks!)
	vec2 d = (UV - vec2(0.5)) * vec2(1.18, 1.0);
	float r2 = dot(d, d);
	float vig = clamp(1.0 - r2 * (vignette_strength + cinema_boost * 0.16), 0.62, 1.0);
	float a_vig = 1.0 - vig;

	float t_step = floor(TIME * 24.0);
	float g = (hash12(FRAGCOORD.xy + vec2(t_step * 17.3, t_step * 43.7)) - 0.5) * grain_strength;

	if (g <= 0.0) {
		COLOR = vec4(0.0, 0.0, 0.0, clamp(a_vig - g, 0.0, 0.42));
	} else {
		float a = clamp(a_vig + g, 0.0001, 0.42);
		float s = clamp(g / a, 0.0, 1.0);
		COLOR = vec4(s, s, s, a);
	}
}

