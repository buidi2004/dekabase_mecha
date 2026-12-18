shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Ultra-fast 1-pass World-XZ PBR Ground Shader for flat Megalo City urban decks, plaza plinths, harbor quays & curbs.
// Uses 3 texture fetches (albedo + normal + ORM) instead of 9 triplanar fetches -> 3.0x lower GPU memory bandwidth!

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_orm    : filter_linear_mipmap, repeat_enable;

uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float uv_scale = 0.042;
uniform float normal_strength = 0.85;

varying vec3 v_wp;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wuv = v_wp.xz * uv_scale;
	vec3 alb = texture(tex_albedo, wuv).rgb * albedo_tint.rgb;
	vec3 orm = texture(tex_orm, wuv).rgb;

	// Pass 7 Architectural Japanese Concrete Expansion-Joint Slab Grid (3.2m tiles) + Subtle Urban Weathering (0 extra texture fetches!)
	vec2 tile_uv = v_wp.xz / 3.2;
	vec2 tf = abs(fract(tile_uv) - 0.5);
	float joint = max(smoothstep(0.478, 0.497, tf.x), smoothstep(0.478, 0.497, tf.y));
	vec2 cell = floor(tile_uv);
	vec3 p3 = fract(vec3(cell.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	float tile_var = fract((p3.x + p3.y) * p3.z);
	alb *= (0.95 + 0.08 * tile_var) * (1.0 - joint * 0.16);

	ALBEDO = alb;
	NORMAL_MAP = texture(tex_normal, wuv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	AO = clamp(orm.r * (1.0 - joint * 0.24), 0.35, 1.0);
	ROUGHNESS = clamp(orm.g + joint * 0.08, 0.55, 0.96);
	METALLIC = orm.b;
}
