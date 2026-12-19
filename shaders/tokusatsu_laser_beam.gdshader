shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Authentic 2004 Toei Tokusatsu Optical-Compositing Plasma Beam & Braided Catch-Rope Shader
// Hot razor-sharp inner plasma filament + saturated chroma optical halo + axial lightning + optional helical rope braid!
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.88, 1.0);
uniform vec4 edge_color : source_color = vec4(0.14, 0.84, 1.0, 1.0);
uniform float scroll_speed = 12.0;
uniform float energy = 4.2;
uniform float stripe_freq = 16.0;
uniform float core_sharpness = 3.0;
uniform float pulse_amp = 0.18;
uniform float alpha_scale = 0.94;
uniform float braid_mode = 0.0; // 0.0 = Toei Optical Plasma Laser | 1.0 = Braided S.P.D. Catch-Rope Arrest Cable

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float core_mask = pow(ndv, core_sharpness);
	float halo_mask = pow(ndv, 0.85) * (1.0 - core_mask * 0.65);
	float om = 1.0 - ndv;
	float rim_mask = (om * om) * ndv * 3.2;

	float t = TIME * scroll_speed;
	float end_fade = smoothstep(0.0, 0.025, UV.y) * smoothstep(1.0, 0.95, UV.y);
	float pulse = 1.0 + pulse_amp * sin(TIME * 42.0 - UV.y * 16.0);

	if (braid_mode > 0.5) {
		// Counter-wound twin helical energy braids + high-voltage electric spark rings (S.P.D. Catch-Rope!)
		float s1 = 0.5 + 0.5 * sin(UV.x * 6.28318 * 2.0 + UV.y * stripe_freq - t * 1.4);
		float s2 = 0.5 + 0.5 * sin(UV.x * 6.28318 * 2.0 - UV.y * stripe_freq - t * 1.4);
		float b1 = s1 * s1 * s1;
		float b2 = s2 * s2 * s2;
		float weave = clamp(b1 + b2, 0.0, 1.0);
		float sr = 0.5 + 0.5 * sin(UV.y * 22.0 - t * 3.6);
		float sr2 = sr * sr; float sr4 = sr2 * sr2;
		float spark_ring = sr4 * sr4;
		vec3 rcol = mix(edge_color.rgb, core_color.rgb, clamp(weave * 0.78 + core_mask * 0.55 + spark_ring * 0.5, 0.0, 1.0));
		float rint = (0.38 + 0.85 * weave + 0.65 * core_mask + 0.70 * spark_ring) * energy * pulse;
		ALBEDO = rcol * rint;
		ALPHA = clamp((0.42 + 0.58 * weave + 0.35 * core_mask) * end_fade * alpha_scale, 0.0, 1.0);
	} else {
		// Classic Toei Sentai optical-composited plasma beam: razor white-hot inner core + deep saturated chroma glow + plasma streaks!
		float helix1 = 0.5 + 0.5 * sin(UV.x * 6.28318 * 3.0 + UV.y * stripe_freq - t * 2.6);
		float helix2 = 0.5 + 0.5 * sin(UV.x * 6.28318 * 6.0 - UV.y * (stripe_freq * 1.7) - t * 4.2);
		float sg = 0.5 + 0.5 * sin(UV.y * 18.0 - t * 4.8);
		float sg2 = sg * sg;
		float surge = sg2 * sg2;
		float crackle = smoothstep(0.66, 0.98, helix1 * 0.58 + helix2 * 0.42);

		vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(core_mask * 1.05 + crackle * 0.24 + surge * 0.16, 0.0, 1.0));
		float intensity = (0.28 * halo_mask + 1.35 * core_mask + 0.42 * rim_mask + 0.48 * crackle + 0.36 * surge) * energy * pulse;

		ALBEDO = col * intensity;
		ALPHA = clamp((0.28 * halo_mask + 0.88 * core_mask + 0.26 * rim_mask + 0.28 * crackle) * end_fade * alpha_scale, 0.0, 1.0);
	}
}
