shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

// Radial Noise-Feathered Cracked-Asphalt Stomp Impact & Skid Trench Decal Shader (ZERO sharp polygonal borders!)
uniform sampler2D noise_lut : filter_linear, repeat_enable;
uniform vec4 core_color : source_color = vec4(0.06, 0.06, 0.07, 1.0);
uniform vec4 dust_rim_color : source_color = vec4(0.46, 0.43, 0.38, 1.0);
uniform float fade_alpha = 0.78;
uniform float seed_offset = 0.0;

// Hardware-bilinear 1-tap smooth 2D noise via shared RG8 LUT (replaces 8 procedural hashes/px!)
float noise2d(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_lut, (i + f + 0.5) * (1.0 / 128.0), 0.0).r;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r >= 0.96) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.0;
	} else {
		float ang = atan(p.y, p.x);
		float n1 = noise2d(p * 4.5 + vec2(seed_offset, seed_offset * 1.7));
		float n2 = noise2d(p * 11.0 - vec2(seed_offset * 1.3, seed_offset * 0.6));
		float warp_r = r + (n1 - 0.5) * 0.28 + (n2 - 0.5) * 0.11;

		// Jagged dark fracture veins radiating boldly across sunlit asphalt from stomped footprint center
		float spokes = abs(sin(ang * 7.0 + n1 * 4.2));
		float crack = smoothstep(0.82, 0.96, spokes) * smoothstep(0.95, 0.20, warp_r) * smoothstep(0.06, 0.18, r);
		float core = smoothstep(0.72, 0.14, warp_r);
		float dusty_ring = smoothstep(0.92, 0.42, warp_r) * smoothstep(0.18, 0.56, warp_r) * (0.45 + 0.55 * n2);

		vec3 col = mix(dust_rim_color.rgb, core_color.rgb, clamp(core * 0.88 + crack * 0.98, 0.0, 1.0));
		float edge_zero = smoothstep(0.96, 0.52, r);
		float a = clamp((core * 0.68 + crack * 0.92 + dusty_ring * 0.36) * edge_zero * fade_alpha, 0.0, 0.92);

		ALBEDO = col;
		ALPHA = a;
	}
}
