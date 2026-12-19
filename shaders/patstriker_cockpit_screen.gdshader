shader_type spatial;
render_mode unshaded, cull_back;
// Ultra-lightweight live animated cockpit CRT Radar, Oscilloscope & MFD shader (0.05ms GPU!)
// screen_mode: 0 = Live Sweeping Green Radar CRT, 1 = Telemetry/Transom Shimmer, 2 = PatStriker/5-Squad MFD Pulse

uniform sampler2D base_tex : source_color, filter_linear_mipmap;
uniform int screen_mode = 0;
uniform float emit_boost = 1.45;
uniform float alert_lvl = 0.0;
uniform float power_surge = 0.0;
uniform float scanline_strength = 0.14;
uniform float damage_glitch = 0.0;
uniform float brownout_dim = 0.0;

float _hash11(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Tokusatsu Combat Impact Horizontal Sync Tear & RGB Split when Boss slams Robo!
	vec3 col;
	if (damage_glitch > 0.01) {
		float band = floor(uv.y * 28.0 + floor(t * 36.0));
		float tear = (_hash11(band) - 0.5) * 0.14 * damage_glitch;
		vec2 guv = vec2(fract(uv.x + tear), uv.y);
		float rgb_off = 0.018 * damage_glitch;
		col.r = texture(base_tex, vec2(clamp(guv.x + rgb_off, 0.0, 1.0), guv.y)).r;
		col.g = texture(base_tex, guv).g;
		col.b = texture(base_tex, vec2(clamp(guv.x - rgb_off, 0.0, 1.0), guv.y)).b;
		float snow = step(0.84 - damage_glitch * 0.28, _hash11(floor(uv.y * 120.0) + t * 80.0));
		col = mix(col, vec3(0.85, 0.94, 1.0), snow * damage_glitch * 0.65);
	} else {
		col = texture(base_tex, uv).rgb;
	}

	// Subtle crisp CRT horizontal scanlines
	float scan = 1.0 - scanline_strength * (0.5 + 0.5 * sin(uv.y * 260.0 + t * 4.0));
	col *= scan;

	if (screen_mode == 0) {
		// LIVE 360-DEGREE ROTATING PHOSPHOR RADAR SWEEP + BLINKING TARGET BLIPS!
		vec2 d = uv * 2.0 - vec2(1.0);
		float r = length(d);
		float mask = smoothstep(1.0, 0.94, r);
		float ang = atan(d.y, d.x);
		float sweep_ang = mod(-t * 2.35, 6.2831853) - 3.14159265;
		float diff = mod(ang - sweep_ang + 6.2831853, 6.2831853);
		float wedge = pow(clamp(1.0 - diff / 1.55, 0.0, 1.0), 2.8);
		float lead = smoothstep(0.08, 0.0, diff) * 1.4;
		// Expanding sonar ring pulse
		float pulse_r = fract(t * 0.45);
		float pr_d = (r - pulse_r) * (1.0 / 0.035);
		float ring = exp(-(pr_d * pr_d)) * (1.0 - pulse_r) * 0.65;
		// Blinking Boss target ping in upper quadrant
		float b1_d = length(d - vec2(0.18, -0.44)) * (1.0 / 0.08);
		float b1 = exp(-(b1_d * b1_d)) * (0.5 + 0.5 * sin(t * 9.0));
		vec3 radar_col = mix(vec3(0.08, 0.96, 0.36), vec3(1.0, 0.24, 0.18), alert_lvl * 0.65);
		col = col * (0.68 + 0.72 * wedge) + radar_col * (lead * 0.75 + ring + wedge * 0.25) + vec3(1.0, 0.30, 0.20) * b1 * 1.1;
		col *= mask;
	} else if (screen_mode == 1) {
		// LIVE OVERHEAD TELEMETRY & SOFFIT WAVEFORM SHIMMER + MOVING DATA BAR!
		float wb_d = fract(uv.x * 1.5 - t * 0.45) - 0.5;
		float wave_band = exp(-(wb_d * wb_d) * 28.0) * 0.22;
		float pulse = 0.92 + 0.08 * sin(t * 5.2 + uv.x * 6.0);
		col = col * pulse + vec3(0.28, 0.88, 1.0) * wave_band;
		col += vec3(0.35, 0.04, 0.06) * alert_lvl * (0.5 + 0.5 * sin(t * 10.0));
	} else {
		// LIVE CONSOLE MFD: subtle holographic scan sweep + Justice Flash overdrive glow!
		float sy_d = fract(uv.y - t * 0.35) - 0.5;
		float sweep_y = exp(-(sy_d * sy_d) * 45.0) * 0.18;
		col += vec3(0.20, 0.84, 1.0) * sweep_y;
		col += vec3(0.45, 0.14, 0.04) * (alert_lvl * 0.35 + power_surge * 0.75);
	}

	float power_mul = clamp(1.0 - brownout_dim * 0.62, 0.18, 1.0);
	ALBEDO = col * (emit_boost + power_surge * 0.65) * power_mul;
}
