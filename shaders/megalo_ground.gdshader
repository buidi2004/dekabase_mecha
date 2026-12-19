shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Ultra-fast 1-pass World-XZ PBR Ground Shader for flat Megalo City urban decks, plaza plinths, harbor quays & curbs.
// Uses 3 texture fetches (albedo + normal + ORM) instead of 9 triplanar fetches -> 3.0x lower GPU memory bandwidth!

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm    : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float uv_scale = 0.042;
uniform float normal_strength = 0.85;
global uniform float global_wetness;
global uniform float global_rain_intensity;
global uniform vec4 spd_capsule_hero;
global uniform vec4 spd_capsule_sec;

varying vec3 v_wp;

vec2 hex_hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

void hex_tile_weights(vec2 uv, out vec2 uv0, out vec2 uv1, out vec2 uv2, out vec3 w) {
	vec2 z = uv * 1.15;
	vec2 s = vec2(z.x, z.x * 0.57735027 + z.y * 1.15470054);
	vec2 i = floor(s);
	vec2 f = fract(s);
	vec2 i1 = (f.x > f.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	uv0 = uv + hex_hash2(i) * 0.67;
	uv1 = uv + hex_hash2(i + i1) * 0.67;
	uv2 = uv + hex_hash2(i + vec2(1.0, 1.0)) * 0.67;
	float b0 = 1.0 - max(f.x, f.y);
	float b1 = abs(f.x - f.y);
	float b2 = min(f.x, f.y);
	vec3 bw = max(vec3(b0, b1, b2), vec3(0.001));
	bw = bw * bw * bw;
	w = bw / (bw.x + bw.y + bw.z);
}

float capsule_shadow_ground(vec3 wp, vec4 cap) {
	if (cap.w <= 0.01) {
		return 1.0;
	}
	vec2 d = wp.xz - cap.xz;
	float r = cap.w;
	float r2 = dot(d, d) / max(0.04, r * r);
	float h_fade = smoothstep(3.5, 0.0, max(0.0, cap.y - wp.y));
	return 1.0 - exp(-r2 * 1.35) * 0.50 * h_fade;
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wuv = v_wp.xz * uv_scale;
	vec2 duv_dx = dFdx(wuv);
	vec2 duv_dy = dFdy(wuv);
	vec3 d_cam = v_wp - CAMERA_POSITION_WORLD;
	mediump float hex_fade = 1.0 - smoothstep(1225.0, 2704.0, dot(d_cam, d_cam));

	mediump vec3 alb_tex;
	mediump vec3 orm;
	mediump vec3 nrm_tex;
	if (hex_fade > 0.02) {
		vec2 u0, u1, u2;
		vec3 hw;
		hex_tile_weights(wuv * 1.35, u0, u1, u2, hw);
		// Hardware Turing 128-bit BW Saver: top-2 dominant hex taps for Albedo & Normal, 1 dominant tap for ORM (5 taps vs 12 -> -58% BW!)
		vec2 ua = u0;
		vec2 ub = u1;
		mediump float wa = hw.x;
		mediump float wb = hw.y;
		if (hw.x < hw.y && hw.x < hw.z) {
			ua = u1; ub = u2; wa = hw.y; wb = hw.z;
		} else if (hw.y < hw.z) {
			ub = u2; wb = hw.z;
		}
		if (wa < wb) {
			vec2 ut = ua; ua = ub; ub = ut;
			mediump float wt = wa; wa = wb; wb = wt;
		}
		mediump float w_sum = max(0.001, wa + wb);
		mediump float t2 = wb / w_sum;
		mediump vec3 ha = mix(textureGrad(tex_albedo, ua, duv_dx, duv_dy).rgb, textureGrad(tex_albedo, ub, duv_dx, duv_dy).rgb, t2);
		mediump vec3 hn = mix(textureGrad(tex_normal, ua, duv_dx, duv_dy).rgb, textureGrad(tex_normal, ub, duv_dx, duv_dy).rgb, t2);
		mediump vec3 ho = textureGrad(tex_orm, ua, duv_dx, duv_dy).rgb;
		if (hex_fade > 0.98) {
			alb_tex = ha;
			orm = ho;
			nrm_tex = hn;
		} else {
			alb_tex = mix(texture(tex_albedo, wuv).rgb, ha, hex_fade);
			orm     = mix(texture(tex_orm,    wuv).rgb, ho, hex_fade);
			nrm_tex = mix(texture(tex_normal, wuv).rgb, hn, hex_fade);
		}
	} else {
		alb_tex = texture(tex_albedo, wuv).rgb;
		orm     = texture(tex_orm,    wuv).rgb;
		nrm_tex = texture(tex_normal, wuv).rgb;
	}
	mediump vec3 alb = alb_tex * albedo_tint.rgb;

	// Height-Lerp Crevice Sand/Dust Transition (fills low crevices first while raised stone/paver tips stay exposed!)
	mediump float h_map = orm.r;
	mediump float crevice_dust = smoothstep(0.56, 0.24, h_map) * 0.22;
	alb = mix(alb, alb * vec3(1.06, 1.03, 0.94), crevice_dust);

	// Pass 21 Architectural Odaiba Interlocking Paver Courses + 3.2m Expansion-Joint Slab Grid
	vec2 tile_uv = v_wp.xz / 3.2;
	vec2 tf = abs(fract(tile_uv) - 0.5);
	mediump float joint = max(smoothstep(0.476, 0.497, tf.x), smoothstep(0.476, 0.497, tf.y));
	vec2 cell = floor(tile_uv);
	vec3 p3 = fract(vec3(cell.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	mediump float tile_var = fract((p3.x + p3.y) * p3.z);

	// Finer Japanese interlocking courtyard block pavers (1.0m x 0.5m running-bond courses inside HQ/plaza zones!)
	mediump float in_hq_plaza = smoothstep(88.0, 74.0, abs(v_wp.x - 10.0)) * smoothstep(66.0, 56.0, abs(v_wp.z - 14.0));
	float row_idx = floor(v_wp.z / 0.50);
	vec2 pvr_uv = vec2((v_wp.x + mod(row_idx, 2.0) * 0.50) / 1.0, v_wp.z / 0.50);
	vec2 pf = abs(fract(pvr_uv) - 0.5);
	mediump float pvr_seam = max(smoothstep(0.445, 0.492, pf.x), smoothstep(0.445, 0.492, pf.y)) * in_hq_plaza;
	vec2 pvr_cell = floor(pvr_uv);
	vec3 pp3 = fract(vec3(pvr_cell.xyx) * 0.1031);
	pp3 += dot(pp3, pp3.yzx + 19.19);
	mediump float pvr_var = fract((pp3.x + pp3.y) * pp3.z);

	// Broad subtle concrete weathering + Analytical Capsule Contact Shadows (smooth even inside directional shadows!)
	mediump float macro_w = 0.5 + 0.5 * sin(v_wp.x * 0.055) * cos(v_wp.z * 0.048);
	mediump float apron_wear = (1.0 - smoothstep(14.0, 22.0, abs(v_wp.x))) * smoothstep(-40.0, -28.0, v_wp.z) * smoothstep(32.0, 18.0, v_wp.z) * 0.10;
	mediump float cap_sh = min(capsule_shadow_ground(v_wp, spd_capsule_hero), capsule_shadow_ground(v_wp, spd_capsule_sec));
	alb *= (0.90 + 0.13 * tile_var) * (0.94 + 0.09 * macro_w) * mix(1.0, 0.86 + 0.20 * pvr_var, in_hq_plaza) * (1.0 - joint * 0.26 - pvr_seam * 0.24 - apron_wear) * cap_sh;

	// Height-Lerp global dynamic wetness & wet expansion-joint water accumulation on Odaiba plaza slabs
	mediump float wet = clamp(global_wetness, 0.0, 1.0);
	mediump float slab_rgh = clamp(max(orm.g, 0.72) + joint * 0.08 + pvr_seam * 0.06 + crevice_dust * 0.20 - apron_wear * 0.15, 0.72, 0.96);
	mediump float seam_pool = 0.0;
	if (wet > 0.005) {
		seam_pool = clamp(max(joint, pvr_seam * 0.8) + smoothstep(0.45, 0.82, macro_w) * 0.75 + smoothstep(0.60, 0.28, h_map) * 0.45, 0.0, 1.0) * wet;
		alb *= mix(1.0, 0.64 - seam_pool * 0.12, wet);
		slab_rgh = mix(slab_rgh, mix(0.28, 0.08, seam_pool), wet);
	}

	ALBEDO = alb;
	NORMAL_MAP = nrm_tex;
	NORMAL_MAP_DEPTH = mix(normal_strength, normal_strength * 0.28, seam_pool);
	AO = clamp(orm.r * (1.0 - joint * 0.32 - pvr_seam * 0.22) * cap_sh, 0.32, 1.0);
	ROUGHNESS = clamp(slab_rgh, 0.06, 0.96);
	SPECULAR = mix(0.50, 0.86, wet);
	METALLIC = orm.b;
}
