@tool
class_name TokusatsuCompositorEffect
extends CompositorEffect
## Godot 4.8 Forward+ HDR Linear GLSL Compute Pipeline (EFFECT_CALLBACK_TYPE_POST_TRANSPARENT).
## Pass 1 (Half-Res): Kodachrome 35mm Red/Orange Filmic Halation extraction + pre-scatter.
## Optional Copy Pass (only when motion blur enabled): full-res race-free color snapshot.
## Pass 2 (Full-Res): Selective Velocity Motion Blur (1.35px deadzone),
##                    Halation composite, 3-Layer IMAX Depth Atmospheric Scale, Shadow Toe Roll-off.

@export var halation_enabled: bool = true
@export_range(0.8, 3.0, 0.05) var halation_threshold: float = 1.42
@export_range(0.0, 1.5, 0.02) var halation_intensity: float = 0.24

@export var motion_blur_enabled: bool = true
@export_range(0.0, 1.0, 0.02) var motion_blur_strength: float = 0.28

@export var depth_atmos_enabled: bool = true
@export_range(0.0, 1.0, 0.02) var outdoor_factor: float = 1.0
@export var atmos_near_tint: Color = Color(0.56, 0.68, 0.84, 1.0)
@export var atmos_far_tint: Color = Color(0.66, 0.78, 0.94, 1.0)
@export_range(0.0, 1.0, 0.02) var atmos_strength: float = 0.20

@export_range(0.0, 1.0, 0.02) var shadow_desat_strength: float = 0.32

var last_init_ok: bool = false
var last_error: String = ""

var _rd: RenderingDevice = null
var _shader_halation: RID = RID()
var _pipeline_halation: RID = RID()
var _shader_copy: RID = RID()
var _pipeline_copy: RID = RID()
var _shader_composite: RID = RID()
var _pipeline_composite: RID = RID()
var _sampler_linear: RID = RID()
var _sampler_nearest: RID = RID()

var _cached_size: Vector2i = Vector2i.ZERO
var _cached_half_size: Vector2i = Vector2i.ZERO
var _cached_color_fmt: int = -1
var _halation_tex: RID = RID()
var _blur_src_tex: RID = RID()
var _dummy_tex: RID = RID()
var _rids_cleaned: bool = false

const _GLSL_HALATION := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D color_tex;
layout(rgba16f, set = 0, binding = 1) uniform writeonly image2D halation_out;

layout(push_constant, std430) uniform Params {
	vec2 full_size;
	vec2 half_size;
	float threshold;
	float pad0;
	float pad1;
	float pad2;
} p;

vec3 extract_halation(vec2 uv) {
	vec3 c = textureLod(color_tex, uv, 0.0).rgb;
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float excess = max(0.0, lum - p.threshold);
	float knee = excess / (1.0 + excess * 0.42);
	float ratio = knee / max(lum, 0.0001);
	vec3 src = c * ratio;
	float energy = max(src.r, max(src.g, src.b));
	vec3 kodachrome_tint = mix(vec3(1.0, 0.25, 0.035), vec3(1.0, 0.42, 0.08), clamp(src.g / max(src.r, 0.01), 0.0, 1.0) * 0.45);
	return mix(kodachrome_tint * energy, src * vec3(1.35, 0.34, 0.05), 0.35);
}

void main() {
	ivec2 gid = ivec2(gl_GlobalInvocationID.xy);
	ivec2 hs = ivec2(p.half_size);
	if (gid.x >= hs.x || gid.y >= hs.y) {
		return;
	}
	vec2 uv = (vec2(gid) + 0.5) / p.half_size;
	vec2 d = 0.85 / p.full_size;
	vec3 acc = extract_halation(uv) * 0.36;
	acc += extract_halation(uv + vec2( d.x,  d.y)) * 0.16;
	acc += extract_halation(uv + vec2(-d.x,  d.y)) * 0.16;
	acc += extract_halation(uv + vec2( d.x, -d.y)) * 0.16;
	acc += extract_halation(uv + vec2(-d.x, -d.y)) * 0.16;
	imageStore(halation_out, gid, vec4(min(acc, vec3(4.5)), 1.0));
}
"""

const _GLSL_COPY := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D color_src;
layout(rgba16f, set = 0, binding = 1) uniform writeonly image2D blur_dst;

layout(push_constant, std430) uniform Params {
	vec2 full_size;
	vec2 pad0;
} p;

void main() {
	ivec2 gid = ivec2(gl_GlobalInvocationID.xy);
	ivec2 fs = ivec2(p.full_size);
	if (gid.x >= fs.x || gid.y >= fs.y) {
		return;
	}
	imageStore(blur_dst, gid, texelFetch(color_src, gid, 0));
}
"""

const _GLSL_COMPOSITE := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(set = 0, binding = 1) uniform sampler2D halation_tex;
layout(set = 0, binding = 2) uniform sampler2D depth_tex;
layout(set = 0, binding = 3) uniform sampler2D velocity_tex;
layout(set = 0, binding = 4) uniform sampler2D blur_src_tex;

layout(push_constant, std430) uniform Params {
	vec2 full_size;
	float halation_intensity;
	float motion_blur_strength;
	vec4 inv_proj_zw_rows;
	vec4 atmos_near;
	vec4 atmos_far;
	float outdoor_factor;
	float atmos_strength;
	float shadow_desat;
	float use_blur_src;
} p;

vec3 scatter_halation(vec2 uv) {
	vec2 ht = 1.0 / max(p.full_size * 0.5, vec2(1.0));
	vec3 c0 = textureLod(halation_tex, uv, 0.0).rgb * 0.24;
	vec3 c_inner = (
		textureLod(halation_tex, uv + vec2( 1.6 * ht.x,  0.0), 0.0).rgb +
		textureLod(halation_tex, uv + vec2(-1.6 * ht.x,  0.0), 0.0).rgb +
		textureLod(halation_tex, uv + vec2( 0.0,  1.6 * ht.y), 0.0).rgb +
		textureLod(halation_tex, uv + vec2( 0.0, -1.6 * ht.y), 0.0).rgb
	) * 0.11;
	vec3 c_outer = (
		textureLod(halation_tex, uv + vec2( 3.2 * ht.x,  3.2 * ht.y), 0.0).rgb +
		textureLod(halation_tex, uv + vec2(-3.2 * ht.x,  3.2 * ht.y), 0.0).rgb +
		textureLod(halation_tex, uv + vec2( 3.2 * ht.x, -3.2 * ht.y), 0.0).rgb +
		textureLod(halation_tex, uv + vec2(-3.2 * ht.x, -3.2 * ht.y), 0.0).rgb
	) * 0.08 * vec3(1.18, 0.62, 0.15);
	return c0 + c_inner + c_outer;
}

void main() {
	ivec2 gid = ivec2(gl_GlobalInvocationID.xy);
	ivec2 fs = ivec2(p.full_size);
	if (gid.x >= fs.x || gid.y >= fs.y) {
		return;
	}
	vec2 uv = (vec2(gid) + 0.5) / p.full_size;

	vec4 base = imageLoad(color_image, gid);
	vec3 col = base.rgb;

	// 1. Selective Velocity Motion Blur (zero-copy when off or below 1.35px velocity deadzone).
	if (p.use_blur_src > 0.5 && p.motion_blur_strength > 0.01) {
		vec2 vel = texelFetch(velocity_tex, gid, 0).rg;
		vec2 vel_px = vel * p.full_size;
		float speed_px = length(vel_px);
		if (speed_px > 1.35) {
			float blur_px = clamp((speed_px - 1.35) * p.motion_blur_strength, 0.0, 14.0);
			vec2 step_uv = (vel_px / max(speed_px, 0.001)) * (blur_px / p.full_size) * 0.25;
			vec3 mb_acc = textureLod(blur_src_tex, uv, 0.0).rgb * 0.28;
			mb_acc += textureLod(blur_src_tex, clamp(uv + step_uv,       vec2(0.001), vec2(0.999)), 0.0).rgb * 0.20;
			mb_acc += textureLod(blur_src_tex, clamp(uv - step_uv,       vec2(0.001), vec2(0.999)), 0.0).rgb * 0.20;
			mb_acc += textureLod(blur_src_tex, clamp(uv + step_uv * 2.0, vec2(0.001), vec2(0.999)), 0.0).rgb * 0.16;
			mb_acc += textureLod(blur_src_tex, clamp(uv - step_uv * 2.0, vec2(0.001), vec2(0.999)), 0.0).rgb * 0.16;
			float blend_w = smoothstep(1.35, 5.5, speed_px) * 0.85;
			col = mix(col, mb_acc, blend_w);
		}
	}

	// 2. 3-Layer IMAX Depth Atmospheric Black-Point Lift (outdoors only, skips skybox).
	if (p.outdoor_factor > 0.01 && p.atmos_strength > 0.005) {
		float raw_d = texelFetch(depth_tex, gid, 0).r;
		if (raw_d > 0.00001) {
			float denom = raw_d * p.inv_proj_zw_rows.z + p.inv_proj_zw_rows.w;
			float view_z = (raw_d * p.inv_proj_zw_rows.x + p.inv_proj_zw_rows.y) / (abs(denom) > 1e-6 ? denom : 1e-6);
			float dist_m = abs(view_z);
			float mid_veil = smoothstep(38.0, 210.0, dist_m);
			float far_veil = smoothstep(170.0, 780.0, dist_m);
			vec3 lift_col = mix(p.atmos_near.rgb, p.atmos_far.rgb, far_veil);
			float veil_w = (mid_veil * 0.38 + far_veil * 0.62) * p.atmos_strength * p.outdoor_factor;
			col = mix(col, max(col, lift_col * 0.42) + lift_col * 0.16, clamp(veil_w, 0.0, 0.34));
		}
	}

	// 3. Kodachrome 35mm Film Halation composite.
	if (p.halation_intensity > 0.005) {
		vec3 halo = scatter_halation(uv) * p.halation_intensity;
		col += halo;
	}

	// 4. Filmic Shadow Toe Desaturation (cleans deep black saturation noise).
	if (p.shadow_desat > 0.01) {
		float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
		float toe = (1.0 - smoothstep(0.004, 0.028, lum)) * p.shadow_desat;
		col = mix(col, vec3(lum), toe);
	}

	imageStore(color_image, gid, vec4(col, base.a));
}
"""


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	needs_motion_vectors = true


func cleanup() -> void:
	if _rids_cleaned or _rd == null:
		return
	_rids_cleaned = true
	for r in [_pipeline_halation, _shader_halation, _pipeline_copy, _shader_copy,
			_pipeline_composite, _shader_composite, _halation_tex, _blur_src_tex,
			_dummy_tex, _sampler_linear, _sampler_nearest]:
		if r.is_valid():
			_rd.free_rid(r)
	_pipeline_halation = RID()
	_shader_halation = RID()
	_pipeline_copy = RID()
	_shader_copy = RID()
	_pipeline_composite = RID()
	_shader_composite = RID()
	_halation_tex = RID()
	_blur_src_tex = RID()
	_dummy_tex = RID()
	_sampler_linear = RID()
	_sampler_nearest = RID()


func _ensure_pipelines() -> bool:
	if _pipeline_halation.is_valid() and _pipeline_copy.is_valid() and _pipeline_composite.is_valid():
		return true
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return false
	_rids_cleaned = false

	var src_h := RDShaderSource.new()
	src_h.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src_h.source_compute = _GLSL_HALATION
	var spv_h := _rd.shader_compile_spirv_from_source(src_h)
	if not spv_h.compile_error_compute.is_empty():
		last_error = "Halation SPIR-V: " + spv_h.compile_error_compute
		push_error("TokusatsuCompositorEffect: " + last_error)
		enabled = false
		return false
	_shader_halation = _rd.shader_create_from_spirv(spv_h)
	_pipeline_halation = _rd.compute_pipeline_create(_shader_halation)

	var src_cp := RDShaderSource.new()
	src_cp.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src_cp.source_compute = _GLSL_COPY
	var spv_cp := _rd.shader_compile_spirv_from_source(src_cp)
	if not spv_cp.compile_error_compute.is_empty():
		last_error = "Copy SPIR-V: " + spv_cp.compile_error_compute
		push_error("TokusatsuCompositorEffect: " + last_error)
		enabled = false
		return false
	_shader_copy = _rd.shader_create_from_spirv(spv_cp)
	_pipeline_copy = _rd.compute_pipeline_create(_shader_copy)

	var src_c := RDShaderSource.new()
	src_c.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src_c.source_compute = _GLSL_COMPOSITE
	var spv_c := _rd.shader_compile_spirv_from_source(src_c)
	if not spv_c.compile_error_compute.is_empty():
		last_error = "Composite SPIR-V: " + spv_c.compile_error_compute
		push_error("TokusatsuCompositorEffect: " + last_error)
		enabled = false
		return false
	_shader_composite = _rd.shader_create_from_spirv(spv_c)
	_pipeline_composite = _rd.compute_pipeline_create(_shader_composite)

	var samp_lin := RDSamplerState.new()
	samp_lin.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	samp_lin.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	samp_lin.mip_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	samp_lin.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	samp_lin.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler_linear = _rd.sampler_create(samp_lin)

	var samp_near := RDSamplerState.new()
	samp_near.mag_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	samp_near.min_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	samp_near.mip_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	samp_near.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	samp_near.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler_nearest = _rd.sampler_create(samp_near)

	var fmt_dummy := RDTextureFormat.new()
	fmt_dummy.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	fmt_dummy.width = 2
	fmt_dummy.height = 2
	fmt_dummy.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fmt_dummy.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	_dummy_tex = _rd.texture_create(fmt_dummy, RDTextureView.new())

	last_init_ok = _pipeline_halation.is_valid() and _pipeline_copy.is_valid() and _pipeline_composite.is_valid()
	return last_init_ok


func _ensure_targets(full_size: Vector2i, color_fmt: int) -> void:
	var half_size := Vector2i(maxi(1, (full_size.x + 1) / 2), maxi(1, (full_size.y + 1) / 2))
	if _cached_size == full_size and _cached_color_fmt == color_fmt and _halation_tex.is_valid():
		return
	if _halation_tex.is_valid():
		_rd.free_rid(_halation_tex)
		_halation_tex = RID()
	if _blur_src_tex.is_valid():
		_rd.free_rid(_blur_src_tex)
		_blur_src_tex = RID()

	var fmt_h := RDTextureFormat.new()
	fmt_h.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	fmt_h.width = half_size.x
	fmt_h.height = half_size.y
	fmt_h.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fmt_h.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	_halation_tex = _rd.texture_create(fmt_h, RDTextureView.new())

	var fmt_b := RDTextureFormat.new()
	fmt_b.texture_type = RenderingDevice.TEXTURE_TYPE_2D
	fmt_b.width = full_size.x
	fmt_b.height = full_size.y
	fmt_b.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fmt_b.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	_blur_src_tex = _rd.texture_create(fmt_b, RDTextureView.new())

	_cached_size = full_size
	_cached_half_size = half_size
	_cached_color_fmt = color_fmt


func _render_callback(_effect_callback_type: int, render_data: RenderData) -> void:
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	if not enabled or _rids_cleaned:
		return
	if not _ensure_pipelines():
		return
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	var rsd := render_data.get_render_scene_data() as RenderSceneDataRD
	if rsb == null or rsd == null:
		return

	var size: Vector2i = rsb.get_internal_size()
	if size.x <= 0 or size.y <= 0:
		return

	var view_count: int = rsb.get_view_count()
	for view in view_count:
		var color_tex: RID = rsb.get_color_layer(view)
		var depth_tex: RID = rsb.get_depth_layer(view) if access_resolved_depth else RID()
		var vel_tex: RID = rsb.get_velocity_layer(view) if needs_motion_vectors else RID()
		if not color_tex.is_valid():
			continue
		var cfmt := _rd.texture_get_format(color_tex)
		_ensure_targets(size, int(cfmt.format))

		# Pass 1: Half-res Halation Extraction + Pre-scatter
		if halation_enabled and halation_intensity > 0.005:
			var u_c := RDUniform.new()
			u_c.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			u_c.binding = 0
			u_c.add_id(_sampler_linear)
			u_c.add_id(color_tex)

			var u_h := RDUniform.new()
			u_h.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
			u_h.binding = 1
			u_h.add_id(_halation_tex)

			var uset_h := UniformSetCacheRD.get_cache(_shader_halation, 0, [u_c, u_h])
			var pc_h := PackedFloat32Array([
				float(size.x), float(size.y),
				float(_cached_half_size.x), float(_cached_half_size.y),
				halation_threshold, 0.0, 0.0, 0.0
			]).to_byte_array()

			var cl_h := _rd.compute_list_begin()
			_rd.compute_list_bind_compute_pipeline(cl_h, _pipeline_halation)
			_rd.compute_list_bind_uniform_set(cl_h, uset_h, 0)
			_rd.compute_list_set_push_constant(cl_h, pc_h, pc_h.size())
			_rd.compute_list_dispatch(cl_h, ceili(_cached_half_size.x / 8.0), ceili(_cached_half_size.y / 8.0), 1)
			_rd.compute_list_end()

		# Optional race-free color snapshot for selective velocity motion blur
		var use_blur := motion_blur_enabled and motion_blur_strength > 0.01 and vel_tex.is_valid()
		if use_blur and _blur_src_tex.is_valid():
			var u_cp_src := RDUniform.new()
			u_cp_src.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			u_cp_src.binding = 0
			u_cp_src.add_id(_sampler_nearest)
			u_cp_src.add_id(color_tex)

			var u_cp_dst := RDUniform.new()
			u_cp_dst.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
			u_cp_dst.binding = 1
			u_cp_dst.add_id(_blur_src_tex)

			var uset_cp := UniformSetCacheRD.get_cache(_shader_copy, 0, [u_cp_src, u_cp_dst])
			var pc_cp := PackedFloat32Array([
				float(size.x), float(size.y), 0.0, 0.0
			]).to_byte_array()

			var cl_cp := _rd.compute_list_begin()
			_rd.compute_list_bind_compute_pipeline(cl_cp, _pipeline_copy)
			_rd.compute_list_bind_uniform_set(cl_cp, uset_cp, 0)
			_rd.compute_list_set_push_constant(cl_cp, pc_cp, pc_cp.size())
			_rd.compute_list_dispatch(cl_cp, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
			_rd.compute_list_end()

		# Pass 2: Full-res Composite (Selective Motion Blur + IMAX Depth Atmos + Halation + Shadow Toe)
		var proj: Projection = rsd.get_view_projection(view)
		var inv_proj: Projection = proj.inverse()

		var u_out := RDUniform.new()
		u_out.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u_out.binding = 0
		u_out.add_id(color_tex)

		var u_hal := RDUniform.new()
		u_hal.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u_hal.binding = 1
		u_hal.add_id(_sampler_linear)
		u_hal.add_id(_halation_tex if (halation_enabled and _halation_tex.is_valid()) else _dummy_tex)

		var u_dep := RDUniform.new()
		u_dep.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u_dep.binding = 2
		u_dep.add_id(_sampler_nearest)
		var use_depth := access_resolved_depth and depth_atmos_enabled and outdoor_factor > 0.01 and depth_tex.is_valid()
		u_dep.add_id(depth_tex if use_depth else _dummy_tex)

		var u_vel := RDUniform.new()
		u_vel.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u_vel.binding = 3
		u_vel.add_id(_sampler_nearest)
		u_vel.add_id(vel_tex if vel_tex.is_valid() else _dummy_tex)

		var u_bsrc := RDUniform.new()
		u_bsrc.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u_bsrc.binding = 4
		u_bsrc.add_id(_sampler_linear)
		u_bsrc.add_id(_blur_src_tex if use_blur else _dummy_tex)

		var uset_c := UniformSetCacheRD.get_cache(_shader_composite, 0, [u_out, u_hal, u_dep, u_vel, u_bsrc])
		var pc_c := PackedFloat32Array([
			float(size.x), float(size.y),
			halation_intensity if halation_enabled else 0.0,
			motion_blur_strength if use_blur else 0.0,
			inv_proj.z.z, inv_proj.w.z, inv_proj.z.w, inv_proj.w.w,
			atmos_near_tint.r, atmos_near_tint.g, atmos_near_tint.b, 1.0,
			atmos_far_tint.r, atmos_far_tint.g, atmos_far_tint.b, 1.0,
			outdoor_factor if use_depth else 0.0,
			atmos_strength if use_depth else 0.0,
			shadow_desat_strength,
			1.0 if use_blur else 0.0
		]).to_byte_array()

		var cl_c := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(cl_c, _pipeline_composite)
		_rd.compute_list_bind_uniform_set(cl_c, uset_c, 0)
		_rd.compute_list_set_push_constant(cl_c, pc_c, pc_c.size())
		_rd.compute_list_dispatch(cl_c, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
		_rd.compute_list_end()
