shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Tokusatsu S.P.D. Cinema Optical Police Strobe & Volumetric Cone Shader (Zero hard quad/cylinder edges!)
// fx_mode = 0: 35mm Anamorphic Star-Flare / Strobe Glint (for billboard/quad flares)
// fx_mode = 1: Volumetric Fresnel Searchlight / Rotating Patolamp Cone (along -Z, UV.y = 0 at emitter -> 1 at tip)
// fx_mode = 2: Traffic-Signal / Patrol LED Disc Halo (smooth circular radial glow)

uniform int fx_mode = 0;
uniform vec4 light_color : source_color = vec4(1.0, 0.10, 0.12, 1.0);
uniform float intensity : hint_range(0.0, 14.0) = 3.2;
uniform float streak_stretch : hint_range(0.5, 6.0) = 2.6;
uniform float cone_edge_pow : hint_range(1.0, 4.5) = 2.1;

void fragment() {
	if (fx_mode == 0) {
		// 35mm Anamorphic Optical Glint (Turing FP16 color/falloff math)
		vec2 p = (UV - vec2(0.5)) * 2.0;
		mediump float r = length(p);
		mediump float border_fade = smoothstep(1.0, 0.22, r);
		mediump float core = exp(-dot(p, p) * 14.0);
		mediump float halo = exp(-dot(p, p) * 2.8) * 0.58;
		mediump float h_streak = exp(-abs(p.y) * 14.0) * pow(max(0.0, 1.0 - abs(p.x)), 1.65) * clamp(streak_stretch * 0.42, 0.2, 1.4);
		mediump float v_glint  = exp(-abs(p.x) * 18.0) * pow(max(0.0, 1.0 - abs(p.y)), 2.2) * 0.34;
		mediump float lum = (core * 1.45 + halo + h_streak + v_glint) * border_fade;
		mediump vec3 col = mix(light_color.rgb, vec3(1.0, 0.97, 0.94), clamp(core * 0.92 + h_streak * 0.32, 0.0, 0.94));
		ALBEDO = col * intensity * lum;
		ALPHA = clamp(lum * min(intensity, 1.0), 0.0, 1.0);
	} else if (fx_mode == 1) {
		// Analytical Ray-Cone Volumetric Beam w/ Beer-Lambert Extinction (zero depth-buffer copy stall!)
		mediump float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
		mediump float edge = pow(ndv, max(cone_edge_pow, 2.75));
		mediump float near_fade = smoothstep(0.0, 0.12, UV.y);
		mediump float beer_lambert = exp(-UV.y * 2.15) * smoothstep(1.0, 0.68, UV.y);
		mediump float n2 = ndv * ndv;
		mediump float core_beam = (n2 * n2 * ndv * sqrt(ndv)) * beer_lambert * 0.62;
		mediump float a = (edge * 0.68 * beer_lambert + core_beam) * near_fade * clamp(intensity, 0.0, 1.15);
		mediump vec3 col = mix(light_color.rgb, vec3(1.0, 0.98, 0.95), clamp(core_beam * 0.90, 0.0, 0.44));
		ALBEDO = col * (1.06 + intensity * 0.42);
		ALPHA = clamp(a, 0.0, 0.34);
	} else {
		// Circular Patrol / Traffic LED Disc Glow
		vec2 p = (UV - vec2(0.5)) * 2.0;
		mediump float r = length(p);
		mediump float disc = smoothstep(1.0, 0.52, r);
		mediump float hot = exp(-r * r * 5.2);
		mediump vec3 col = mix(light_color.rgb, vec3(1.0, 0.98, 0.95), clamp(hot * 0.80, 0.0, 0.85));
		ALBEDO = col * intensity * (disc * 0.55 + hot * 1.15);
		ALPHA = clamp((disc * 0.72 + hot * 0.65) * min(intensity, 1.0), 0.0, 1.0);
	}
}
