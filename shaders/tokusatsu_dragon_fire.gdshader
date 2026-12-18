shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Authentic Tokusatsu 82m Kaiju Dragon Volumetric Fire Breath Torrent Shader
// - Animated vertex billowing flame waves expanding along UV.y (0 = Dragon Jaw Muzzle -> 1 = Expanding Inferno Tip)
// - True HDR incandescent yellow-white core -> molten orange mid-jet -> crimson flickering flame tongues
// - Turbulent FBM flame erosion for roaring tongues of fire (ZERO static cone / hard cutline!)
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.76, 1.0);
uniform vec4 mid_color  : source_color = vec4(1.0, 0.44, 0.04, 1.0);
uniform vec4 tip_color  : source_color = vec4(0.88, 0.08, 0.02, 1.0);
uniform float hdr_energy = 7.5;
uniform float flow_speed = 9.5;
uniform float fade_alpha = 1.0;
uniform float billow_amp = 0.28;
uniform sampler2D noise_lut : filter_linear, repeat_enable;

varying vec3 v_world_pos;
varying float v_along;
varying vec3 v_swirl_off;

// Hardware-bilinear 1-tap 3D smooth value noise via RG8 LUT (G(x,y) == R(x+17, y+37); 8x fewer ops than 8-hash noise3d!)
float noise3d(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec2 uv = (i.xy + vec2(17.0, 37.0) * i.z) + f.xy;
	vec2 rg = textureLod(noise_lut, (uv + 0.5) * (1.0 / 128.0), 0.0).rg;
	return mix(rg.r, rg.g, f.z);
}

void vertex() {
	// CylinderMesh UV.y goes 0 at top (+Y) to 1 at bottom (-Y); we orient +Y -> forward along jaw so along=0 at jaw!
	float along = clamp(UV.y, 0.0, 1.0);
	v_along = along;
	float t = TIME * flow_speed;
	vec3 p = vec3(VERTEX.x * 1.4, along * 5.2 - t * 0.55, VERTEX.z * 1.4);
	float w1 = noise3d(p) - 0.5;
	float w2 = noise3d(p * 2.1 + vec3(3.1, -t * 0.85, 1.7)) - 0.5;
	float disp = (w1 * 0.7 + w2 * 0.3) * billow_amp * (0.18 + 1.35 * along);
	VERTEX += NORMAL * disp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_swirl_off = vec3(sin(t * 0.3), -t * 0.25, cos(t * 0.3));
}

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float along = v_along;
	float t = TIME * flow_speed;

	// Dual-octave rushing flame turbulence (world-space + axial flow, trig swirl hoisted to vertex!)
	float n1 = noise3d(v_world_pos * 0.14 + v_swirl_off);
	float n2 = noise3d(vec3(UV.x * 8.0, along * 7.5 - t * 1.15, t * 0.28));
	float n3 = noise3d(vec3(UV.x * 16.0 + 4.3, along * 14.0 - t * 2.05, 1.9));
	float flame = clamp(n1 * 0.32 + n2 * 0.44 + n3 * 0.24, 0.0, 1.0);

	// Soft muzzle ignition & roaring eroded flame-tongue tip + feather-soft radial edges (ZERO hard/angular silhouette!)
	float start_fade = smoothstep(0.0, 0.055, along);
	float tip_erode = smoothstep(1.0, 0.44, along + (flame - 0.5) * 0.52);
	float rim_soft = pow(ndv, 2.25) * smoothstep(0.16, 0.84, flame * 0.72 + ndv * 0.48);

	// Thermal color gradient: White-Yellow Furnace Core -> Molten Orange -> Deep Crimson Tongues
	float heat = clamp((1.0 - along * 0.78) * (0.55 + 0.65 * ndv) + (flame - 0.42) * 0.65, 0.0, 1.0);
	vec3 col = mix(tip_color.rgb, mid_color.rgb, smoothstep(0.10, 0.54, heat));
	col = mix(col, core_color.rgb, smoothstep(0.54, 0.92, heat));

	// Billowing fire streaks
	float tongues = smoothstep(0.18, 0.84, flame * 0.72 + ndv * 0.52);
	float intensity = (0.35 + 1.15 * heat + 0.45 * tongues) * hdr_energy * (0.90 + 0.14 * sin(TIME * 38.0 - along * 14.0));

	ALBEDO = col * intensity;
	ALPHA = clamp(start_fade * tip_erode * rim_soft * (0.40 + 0.60 * tongues) * fade_alpha, 0.0, 1.0);
}
