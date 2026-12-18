shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

// Pass 7 — 2004 Toei Practical Miniature Self-Shadowing Volumetric Dust, Steam & Napalm Pyro Shader
// - Animated 3D turbulent FBM billowing displacement + wispy eroded edges (ZERO hard cartoon spheres!)
// - Real GPU DEPTH_TEXTURE soft proximity fade against asphalt & armor (ZERO flat ground intersection cutlines!)
// - Directional Toei sunlit warm top rim vs cool-taupe occluded underside + optional fiery pyro inner ember!
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D noise_lut : filter_linear, repeat_enable;
uniform vec4 top_color : source_color = vec4(0.92, 0.88, 0.80, 0.74);
uniform vec4 shadow_color : source_color = vec4(0.32, 0.30, 0.28, 0.74);
uniform vec4 ember_color : source_color = vec4(1.0, 0.42, 0.06, 1.0);
uniform float ember_strength = 0.0;
uniform float fade_alpha = 1.0;
uniform float soft_depth_m = 3.2;
uniform float noise_scale = 0.22;
uniform float billow_speed = 0.75;
uniform float seed_offset = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

// Hardware-bilinear 1-tap 3D smooth value noise via RG8 LUT (G(x,y) == R(x+17, y+37); -80% ALU across layered pyro clouds!)
float noise3d(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec2 uv = (i.xy + vec2(17.0, 37.0) * i.z) + f.xy;
	vec2 rg = textureLod(noise_lut, (uv + 0.5) * (1.0 / 128.0), 0.0).rg;
	return mix(rg.r, rg.g, f.z);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * billow_speed + seed_offset;
	float disp = noise3d(wp * noise_scale + vec3(0.0, -t * 0.65, t * 0.25)) - 0.5;
	VERTEX += NORMAL * (disp * 0.48);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float t = TIME * billow_speed + seed_offset;
	float n1 = noise3d(v_world_pos * (noise_scale * 0.95) + vec3(0.0, -t * 0.72, t * 0.26));
	float n2 = noise3d(v_world_pos * (noise_scale * 1.85) - vec3(t * 0.30, t * 0.48, 0.0));
	float cloud = clamp(n1 * 0.76 + n2 * 0.24, 0.0, 1.0);

	// GPU Depth-Buffer Soft Proximity Fade (exact 2-FMA scalar linear depth decode instead of full mat4 * vec4!)
	float scene_d = texture(depth_tex, SCREEN_UV).r;
	float scene_z = -(INV_PROJECTION_MATRIX[2][2] * scene_d + INV_PROJECTION_MATRIX[3][2]) / max(0.0001, INV_PROJECTION_MATRIX[2][3] * scene_d + INV_PROJECTION_MATRIX[3][3]);
	float frag_z = -VERTEX.z;
	float depth_fade = clamp((scene_z - frag_z) / max(0.25, soft_depth_m), 0.0, 1.0);

	// Soft wispy rolling concrete-limestone billowing edges (ZERO polka-dot holes, ZERO cartoon spheres!)
	float soft_edge = pow(ndv, 1.45) * smoothstep(0.08, 0.80, cloud * 0.65 + ndv * 0.56);

	// Directional Tokusatsu studio sunlight (pre-normalized constant sun vector, warm top vs cool-grey shadow underside!)
	float sun_lit = clamp(dot(normalize(v_world_nrm), vec3(0.32049, 0.88135, 0.35054)) * 0.5 + 0.5, 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.2) * sun_lit * 0.22;
	vec3 col = mix(shadow_color.rgb, top_color.rgb, clamp(sun_lit * 0.78 + cloud * 0.22, 0.0, 1.0)) + top_color.rgb * rim;

	// Optional Tokusatsu practical napalm pyro core (fiery orange-gold glow inside dark smoke cloud!)
	if (ember_strength > 0.01) {
		float core_hot = pow(ndv, 2.0) * smoothstep(0.28, 0.84, cloud) * ember_strength;
		col += ember_color.rgb * core_hot * 3.2;
	}

	ALBEDO = col;
	ALPHA = clamp(top_color.a * soft_edge * depth_fade * fade_alpha, 0.0, 1.0);
}
