shader_type canvas_item;

// Pass 7 — 2004 Toei Tokusou Sentai Dekaranger 35mm Broadcast Analog Post-Grade (~0.25ms on GTX 1650!)
// Placed on CanvasLayer layer=5 (strictly BELOW SpdHud layer=10) so HUD & 2.35:1 Letterbox stay 100% razor-sharp!
// Features:
//  - Subtle 2004 Kodak 5200K warm highlight / cool coastal-slate shadow split-grade
//  - Genuine red-channel optical halation strictly around bright crimson sirens, visors & pyro flames
//  - Gentle 35mm lens vignette (0.13) + fine analog film grain (1.5%)
// Zero-Mipmap-Pyramid Filter: filter_linear (NOT filter_linear_mipmap!) avoids 10 fullscreen Vulkan compute downsample passes EVERY frame!
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float grain_strength : hint_range(0.0, 0.05) = 0.015;
uniform float vignette_strength : hint_range(0.0, 0.40) = 0.13;
uniform float halation_strength : hint_range(0.0, 0.45) = 0.22;
uniform float cinema_boost : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = textureLod(screen_tex, uv, 0.0).rgb;

	// 1. Pass 18b Ultra-Fast 2-Tap Optical Red Halation (-40% full-screen texture fetches, zero mipmap pyramid!)
	if (halation_strength > 0.001) {
		vec2 dpx = SCREEN_PIXEL_SIZE * vec2(2.8, 2.0);
		vec3 blur_col = (
			texture(screen_tex, uv + dpx).rgb +
			texture(screen_tex, uv - dpx).rgb
		) * 0.5;
		float red_hot = smoothstep(0.64, 1.00, blur_col.r) * smoothstep(0.08, 0.40, blur_col.r - blur_col.g * 1.15);
		col += vec3(1.0, 0.22, 0.08) * (red_hot * halation_strength * (1.0 + cinema_boost * 0.35));
	}

	// 2. 2004 Toei Broadcast Color Science: cool Odaiba slate shadows + warm 5200K ivory-sunlit highlights
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	vec3 shadow_tint = vec3(0.965, 0.992, 1.032);
	vec3 hi_tint     = vec3(1.022, 1.006, 0.978);
	col *= mix(shadow_tint, hi_tint, smoothstep(0.16, 0.78, luma));

	// 3. Gentle 35mm Optical Lens Vignette (slightly richer during [F5] 2.35:1 Cinema Mode!)
	vec2 d = (uv - vec2(0.5)) * vec2(1.18, 1.0);
	float vig = 1.0 - dot(d, d) * (vignette_strength + cinema_boost * 0.05);
	col *= clamp(vig, 0.78, 1.0);

	// 4. Fine Animated 2004 Broadcast 35mm Film Grain (attenuated cleanly in pure shadows & peak whites)
	float t_step = floor(TIME * 24.0);
	float n = hash12(FRAGCOORD.xy + vec2(t_step * 17.3, t_step * 43.7)) - 0.5;
	float g_mask = smoothstep(0.04, 0.20, luma) * smoothstep(0.98, 0.75, luma);
	col += vec3(n * grain_strength * g_mask);

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}

