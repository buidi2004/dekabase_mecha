# BẢNG THÔNG SỐ CẤU HÌNH CHI TIẾT — GODOT 4.8 FORWARD+ (GTX 1650 4GB)

| | |
|---|---|
| **Kèm theo** | `docs/KE_HOACH_TOI_UU_DO_HOA_ANH_SANG_3A.md` v1.2 · `docs/GFX_SHADER_ARCHITECTURE.md` |
| **Đối chiếu engine** | `godot --version` = `4.8.stable.official.6b1d9928d`; tên property/key đã đối chiếu với `--doctool` của chính binary dự án |
| **Cập nhật v1.2** | reflection atlas 256 toàn cục; POM, anisotropy, roughness imperfection, curvature wear, Interior Mapping; gobo projector, cloud shadows, fake bounce, decal; particles/post optics |
| **Quy ước** | "Hiện tại" = giá trị đang có trong `project.godot`/script; "Đề xuất" = giá trị thiết kế cho Phase 1–4, **chưa thay đổi gì trong code** |

> Không có code trong tài liệu này: chỉ tên key/property, giá trị, nơi đặt và cách nghiệm thu.

---

## 0. NƠI ÁP DỤNG (map nhanh)

| Nhóm thông số | Nơi đặt |
|---|---|
| ProjectSettings (`rendering/*`) | `project.godot` |
| Environment, Sky, Glow, Fog | `scripts/gameplay/spd_hub_world.gd` → `_build_environment()` |
| Shadow mode/distance runtime | `scripts/gameplay/spd_hub_world.gd` → `apply_graphics_settings()` + nhánh `_indoor_requested`/`enclosed` |
| Đèn nội thất HQ | `scripts/gameplay/hq_walkable_interior.gd` |
| ReflectionProbe | `scripts/gameplay/hq_walkable_interior.gd` (hiện tạo runtime bằng script) |
| Material | `scripts/gameplay/*.gd` helper `_mk_std()` + shader trong `shaders/` |
| Preset người chơi | `scripts/gameplay/spd_settings_manager.gd` → `apply_display_and_engine()` |
| UI hiển thị preset | `scripts/gameplay/spd_settings_modal.gd` |

---

## 1. PROJECT SETTINGS (`rendering/*`)

| Key | Default engine | Hiện tại | Đề xuất Điện Ảnh | Đề xuất Cinematic | Ghi chú |
|---|---|---|---|---|---|
| `renderer/rendering_method` | mobile | `forward_plus` | giữ | giữ | |
| `lights_and_shadows/directional_shadow/size` | 4096 | **2048** | 2048 | 2048 | 4GB: không lên 4096 |
| `lights_and_shadows/directional_shadow/16_bits` | true | true | true | true | |
| `lights_and_shadows/directional_shadow/soft_shadow_filter_quality` | 2 | **1** | 2 (Medium) | 2 | Test ms; fallback 1 |
| `lights_and_shadows/positional_shadow/atlas_size` | 4096 | **1024** | 1024 | 2048 (chỉ nếu dư ms) | |
| `lights_and_shadows/positional_shadow/atlas_16_bits` | true | true | true | true | |
| `lights_and_shadows/positional_shadow/atlas_quadrant_0_subdiv` | 2 | **1** | 0 (512px cho hero spot) | 0 | Quadrant 0 = hero |
| `.../atlas_quadrant_1_subdiv` | 2 | 0 | 1 (256px) | 1 | |
| `.../atlas_quadrant_2_subdiv` | 2 | 0 | 1 | 1 | |
| `.../atlas_quadrant_3_subdiv` | 2 | 0 | 2 (128px) | 2 | |
| `lights_and_shadows/tighter_shadow_caster_culling` | true | (mặc định) | true | true | |
| `lights_and_shadows/contact_shadow/enabled` | **false** | chưa đặt | **true** | **true** | Native 4.8 |
| `lights_and_shadows/contact_shadow/shadow_length` | 1 (int) | — | **1** | 1–2 | Int, không phải float |
| `lights_and_shadows/contact_shadow/surface_thickness` | 0.01 | — | **0.02** | 0.02 | Test 0.01–0.05 |
| `lights_and_shadows/multi_bounce_occlusion/enabled` | **false** | chưa đặt | **true** | **true** | Phải bật tay |
| `reflections/reflection_atlas/reflection_size` | **256** (engine) | 128 | **256** | **256** | **v1.2**: ~4 MiB/probe; 8 slot ≈ 32 MiB; cần reload/restart; giữ 256 mọi preset |
| `reflections/reflection_atlas/reflection_count` | **64** (engine) | 8 | 8 | 8 | Không tăng; 8 slot đủ zone |
| `textures/default_filters/anisotropic_filtering_level` | 2 (4x) | **4 (16x)** | 4 | 4 | Enum 4 = 16x |
| `textures/default_filters/texture_mipmap_bias` | 0.0 | (mặc định) | **−0.25** | −0.25 | Cảnh báo R13 |
| `textures/streaming/enabled` | false | chưa đặt | **true** | true | |
| `textures/streaming/memory_budget_enabled` | false | — | **true** | true | |
| `textures/streaming/memory_budget_mb` | 512 | — | **1536–2048** | 2048 | Đặt trong tổng 3.4GB |
| `textures/streaming/max_lod` | 3 | — | 3 | 3 | |
| `textures/streaming/min_lod` | 0 | — | 0 | 0 | |
| `textures/streaming/max_ops_per_second` | 200 | — | 200 | 200 | Đo hitch |
| `textures/streaming/inactivity_decay_rate_ms` | 5000 | — | 5000 | 5000 | |
| `textures/vram_compression/import_s3tc_bptc` | false | true | true | true | |
| `anti_aliasing/quality/msaa_3d` | 0 | **2 (= 4x)** | 1 (= 2x) khi gameplay | 0 (TAA) | Enum: 0 tắt, 1=2x, 2=4x, 3=8x |
| `anti_aliasing/quality/screen_space_aa` | 0 | 2 (SMAA) | 2 | 2 | |
| `anti_aliasing/quality/use_taa` | false | false | **false** | **true** | Chỉ Cinematic |
| `anti_aliasing/quality/use_debanding` | false | true | true | true | |
| `anti_aliasing/screen_space_roughness_limiter/enabled` | false | true | true | true | |
| `anti_aliasing/screen_space_roughness_limiter/amount` | 0.25 | 0.55 | 0.55 | 0.55 | Specular AA |
| `.../limit` | 0.25 | 0.25 | 0.25 | 0.25 | |
| `environment/ssao/quality` | 0 | 1 | 1 | 2 (nếu dư) | |
| `environment/ssao/half_size` | true | true | true | true | |
| `environment/ssao/blur_passes` | 2 | 2 | 2 | 2 | |
| `environment/screen_space_reflection/roughness_quality` | 0 | 0 | 0 | 1 | Chỉ Cinematic |
| `environment/glow/upscale_mode` | 1 | 1 | 1 | 1 | |
| `environment/volumetric_fog/volume_size` | 64 | 48 | 48 (tắt) | **48** | Chỉ Cinematic |
| `environment/volumetric_fog/volume_depth` | 64 | 48 | 48 | 48 | |
| `global_illumination/voxel_gi/quality` | 0 | 0 | 0 | 0 | Không dùng |
| `occlusion_culling/use_occlusion_culling` | false | true | true | true | |

---

## 2. ENVIRONMENT / WORLDENVIRONMENT

| Property | Hiện tại | Đề xuất Gameplay | Đề xuất Cinematic | Ghi chú |
|---|---|---|---|---|
| `background_mode` | BG_SKY | giữ | giữ | |
| `sky.process_mode` | INCREMENTAL | giữ | giữ | |
| `sky.radiance_size` | `RADIANCE_SIZE_128` | giữ | 256 (nếu dư ms) | 128 rẻ, ổn định |
| `ambient_light_source` | AMBIENT_SOURCE_SKY | giữ | giữ | |
| `ambient_light_energy` | **0.42** | **0.22–0.28** ngày; 0.16 hoàng hôn; 0.10 đêm; 0.18 nội thất | như gameplay | Tăng tương phản khối |
| `ambient_light_sky_contribution` | default 1.0 | 1.0 | 1.0 | |
| `tonemap_mode` | `TONE_MAPPER_AGX` | giữ | giữ | |
| `tonemap_exposure` | 0.96 | 0.96 ngày / 1.08 hoàng hôn / 1.20 đêm / 1.05 HQ / 0.92 cockpit | như gameplay | Exposure ladder |
| `tonemap_white` / `tonemap_agx_white` | default | giữ | giữ | |
| `adjustment_enabled` | true | giữ | giữ | |
| `adjustment_brightness / contrast / saturation` | 1.00 / 1.05 / 1.04 | giữ | giữ | |
| `adjustment_color_correction` | LUT 3D Kodak | giữ + LUT night riêng | giữ | |
| `glow_enabled` | true | theo preset | true | |
| `glow_intensity` | 0.25 | 0.25 | 0.28 | |
| `glow_bloom` | 0.018 | giữ | giữ | |
| `glow_hdr_threshold` | **1.44** | **1.44–1.60** | 1.44 | Khóa trần emission ≤ 4.0 |
| `glow_hdr_luminance_cap` | default 12.0 | **4.0–6.0** | 4.0–6.0 | Chống nổ bloom |
| `glow_levels/1..7` | 0,0,1.12,0.72,0.42,0,0 | giữ | giữ | 3 pass pro-mist |
| `glow_strength` | default 1.0 | 1.0 | 1.0 | |
| `ssao_enabled` | true | bật (trừ preset Siêu Mượt) | true | Kèm Multi-Bounce AO |
| `ssao_radius` | **3.2** | **1.4** vùng hero / 3.2 ngoài trời | 1.6 | Radius theo zone |
| `ssao_intensity` | **1.75** | **1.30–1.50** | 1.40 | Giảm vì đã có contact shadow |
| `ssao_power` | default 1.5 | 1.5 | 1.5 | |
| `ssao_detail` | default 0.5 | 0.5 | 0.5 | |
| `ssao_horizon` | default 0.06 | 0.06 | 0.06 | |
| `ssao_sharpness` | default 0.98 | 0.98 | 0.98 | |
| `ssao_light_affect` | default 0.0 | **0.15–0.25** | 0.20 | AO ảnh hưởng direct |
| `ssao_ao_channel_affect` | default 0.0 | **0.30–0.45** (khi có AO map) | 0.40 | Kết hợp baked AO |
| `ssil_enabled` | default false | false | false | Quá đắt cho 1650 |
| `ssr_enabled` | **false** | false | **true** | Chỉ Cinematic |
| `ssr_max_steps` | 6 (chưa dùng) | — | **24** | |
| `ssr_fade_in / fade_out` | 0.15 / 1.80 | — | 0.15 / 1.80 | |
| `ssr_depth_tolerance` | 0.25 | — | 0.25 | |
| `fog_enabled` | true | true (tắt khi enclosed) | true | |
| `fog_mode` | FOG_MODE_DEPTH | giữ | giữ | |
| `fog_depth_begin / end / curve` | 185 / 1520 / 1.25 | giữ | giữ | |
| `fog_density` | 0.44 | giữ | giữ | |
| `fog_light_color / energy` | (0.32,0.64,0.96) / 0.96 | giữ | giữ | |
| `fog_sun_scatter` | 0.10 | 0.10 | 0.12 | |
| `fog_aerial_perspective` | 0.55 | 0.55 | 0.55 | |
| `fog_sky_affect` | 0.0 | giữ | giữ | |
| `fog_height / fog_height_density` | 0 / 0 | **0–2 m / 0.02–0.05** (height haze buổi sáng) | 0.04 | Test histogram |
| `volumetric_fog_enabled` | false | false | **true** | |
| `volumetric_fog_density` | 0.05 | — | **0.010–0.020** | Rất thấp, tránh sương đặc |
| `volumetric_fog_albedo` | white | — | (0.86,0.90,1.0) | Lạnh nhẹ |
| `volumetric_fog_anisotropy` | 0.2 | — | 0.55 | Forward scattering |
| `volumetric_fog_length` | 64 | — | 96 | |
| `volumetric_fog_detail_spread` | 2.0 | — | 2.0 | |
| `volumetric_fog_gi_inject` | 1.0 | — | 0.0 (không có GI động) | Tránh nguồn sáng lạ |
| `volumetric_fog_ambient_inject` | 0.0 | — | 0.15 | |
| `volumetric_fog_temporal_reprojection_enabled` | true | — | true | |
| `volumetric_fog_temporal_reprojection_amount` | 0.9 | — | 0.9 | |
| `reflected_light_source` | default | giữ | giữ | Probe/IBL |
| `adjustment_*` + 35mm grain | CanvasLayer 0.85ms | tắt mặc định (giữ LUT) | bật | Đã có cờ F9 |

---

## 3. DIRECTIONAL LIGHT (SUN) — `DirectionalLight3D`

| Property | Default | Hiện tại | Ban ngày | Hoàng hôn | Đêm | Nội thất HQ | Ghi chú |
|---|---|---|---|---|---|---|---|
| `light_color` | white | — | (1.0, 0.97, 0.92) | (1.0, 0.72, 0.45) | (0.55, 0.68, 1.0) | dùng key indoor riêng | |
| `light_energy` | 1.0 | — | 1.35–1.55 | 1.15 | 0.30 | 0.0 (ẩn) | Key:Fill 4:1–6:1 |
| `light_temperature` | 6500 | — | 5800 K | 3200 K | 9000 K | — | Phải bật mode temperature |
| `light_specular` | 1.0 | — | 1.0 | 1.0 | 0.5 | — | |
| `light_angular_distance` | 0.0 | — | **0.55–0.7°** | 0.7° | 0.5° | — | Penumbra tự nhiên |
| `shadow_enabled` | false | true | true | true | true (thấp) | false khi enclosed | |
| `directional_shadow_mode` | 2 (4 split) | 2-split | SHADOW_PARALLEL_2_SPLITS | như ngày | 2-split | SHADOW_ORTHOGONAL | |
| `directional_shadow_split_1` | **0.1** | (mặc định) | **0.07–0.10** | 0.08 | 0.10 | — | Dồn texel gần |
| `directional_shadow_max_distance` | 100 | 340 | **240** | 240 | 180 | 75–105 | Giảm từ 340 |
| `directional_shadow_fade_start` | 0.8 | — | 0.8 | 0.8 | 0.8 | — | |
| `directional_shadow_blend_splits` | false | — | true (nếu đủ ms) | true | false | false | Tránh seam cứng |
| `directional_shadow_pancake_size` | 20 | — | 20 | 20 | 20 | 12 | |
| `shadow_bias` | 0.1 | default | 0.06–0.10 | 0.06–0.10 | 0.08 | 0.05 | Audit 6 hướng |
| `shadow_normal_bias` | 2.0 | default | 1.5–2.0 | 1.5–2.0 | 2.0 | 1.0–1.5 | |
| `shadow_blur` | 1.0 | default | 1.0 | 1.0 | 1.0 | 1.0 | Không tăng để tránh bệt |
| `shadow_contact_shadows_allow` | **true** | — | true | true | true | true (nếu có đèn) | Native |
| `shadow_contact_shadows_blur` | 1.0 | — | 1.0 | 1.0 | 1.0 | 1.0 | |
| `shadow_caster_mask` | all | — | all | all | all | all | Tách layer nếu cần |
| `shadow_opacity` | 1.0 | — | 1.0 | 1.0 | 1.0 | 1.0 | |
| `sky_mode` | LIGHT_AND_SKY | — | giữ | giữ | giữ | LIGHT_ONLY | |

---

## 4. ĐÈN CỤC BỘ & AREA LIGHT

### 4.1 `AreaLight3D` (mới 4.7–4.8, thay dãy đèn trần HQ)

| Property | Default | Đề xuất dải đèn trần | Practical nhỏ | Ghi chú |
|---|---|---|---|---|
| `area_size` | Vector2(1,1) | (4.0–6.0 m, 0.25–0.4 m) | (0.4, 0.4) | Dài theo dãy đèn |
| `area_range` | 5.0 | 7–10 m | 2–3 m | |
| `area_attenuation` | 1.0 | 1.0 | 1.5 | |
| `area_normalize_energy` | true | true | true | |
| `area_texture` | null | texture dải LED (optional) | null | Thay projector |
| `light_size` (override) | 0.5 | 0.3–0.5 | 0.2 | |
| `light_color` / `light_temperature` | white | 6000–6500 K (lạnh) | 2200–3200 K hoặc cyan accent | Tương phản nóng–lạnh |
| `light_energy` | 1.0 | 0.8–1.4 (đo theo lux hiển thị) | 0.5–1.0 | |
| `shadow_enabled` | false | **false** | false | Chỉ spot key có shadow |
| `shadow_bias` (override) | — | — | — | |
| `shadow_normal_bias` | 1.0 | — | — | |
| `light_specular` | 1.0 | 1.0 | 1.0 | Tạo vệt phản chiếu |
| `distance_fade_enabled` | false | true (> 35 m) | true | |
| `distance_fade_begin / length` | 40 / 10 | 30 / 10 | 20 / 5 | |

**Ngân sách:** HQ interior ≤ **10 AreaLight3D + 4 practical**; ngoài trời ≤ 6 omni/area không shadow + 1 sun.
**Lưu ý engine:** Forward+ hỗ trợ shadow cho AreaLight3D; Compatibility **không** — không dùng Compatibility.

### 4.2 `SpotLight3D` (fill/key phụ có shadow)

| Property | Đề xuất | Ghi chú |
|---|---|---|
| `spot_range` | 12–22 m | |
| `spot_angle` | 32–45° | |
| `spot_angle_attenuation` | 0.8–1.2 | |
| `spot_attenuation` | 1.0–1.4 | |
| `light_energy` | 2.0–5.0 | |
| `light_temperature` | 5600–6000 K | |
| `shadow_enabled` | **chỉ 1 spot/zone** | |
| `shadow_bias` | 0.04–0.08 | Đối chiếu atlas 512–1024 |
| `shadow_normal_bias` | 1.0–1.5 | |
| `shadow_contact_shadows_allow` | true | |
| `shadow_caster_mask` | all | |

### 4.3 `OmniLight3D` (accent / practical)

| Property | Đề xuất |
|---|---|
| `omni_range` | 2.5–6 m |
| `omni_attenuation` | 1.0–2.0 |
| `light_energy` | 0.4–1.2 |
| `shadow_enabled` | **false** (bắt buộc trừ ngoại lệ đã duyệt) |
| `light_specular` | 0.5–1.0 |
| `distance_fade_enabled` | true |

---

## 5. REFLECTION PROBE — `ReflectionProbe`

| Property | F1 Atrium (hero) | B1 Hangar (hero) | F2/F3/F5 | Phòng nhỏ | Ghi chú |
|---|---|---|---|---|---|
| Atlas size | **256 toàn cục** | **256 toàn cục** | 256 | 256 | **v1.2 chốt**: ProjectSettings `reflection_size = 256`, `reflection_count = 8`; ~4 MiB/probe, 8 slot ≈ 32 MiB; cần reload; không đổi runtime; bỏ tier 128/64 |
| `size` | khớp khe phòng (31×11×26 m đã có, audit lại) | (62×14×38 m) | khớp phòng | khớp phòng | Đo từ AABB thực |
| `origin_offset` | đặt thấp ~1.2–1.6 m sát khu đứng nhìn sàn | 1.5 m | 1.5 m | 1.5 m | Không đặt giữa phòng |
| `box_projection` | true | true | true | true | |
| `interior` | true | true | true | true | |
| `blend_distance` | 1.5–2.5 m | 2.0–3.0 m | 1.5 m | 1.0 m | Tránh nhảy gương ở cửa |
| `update_mode` | UPDATE_ONCE + dirty flag | UPDATE_ONCE + dirty flag | UPDATE_ONCE | UPDATE_ONCE | |
| `intensity` | **0.95** | **0.95** | 0.85 | 0.80 | |
| `max_distance` | 45 | 45 | 35 | 20 | |
| `ambient_mode` | AMBIENT_DISABLED | AMBIENT_DISABLED | AMBIENT_DISABLED | DISABLED | |
| `ambient_color_energy` | — | — | — | — | |
| `enable_shadows` | false | false | false | false | |
| `cull_mask` | mặc định | mặc định | mặc định | mặc định | |
| `reflection_mask` | mặc định | mặc định | mặc định | mặc định | |
| `mesh_lod_threshold` | 1.0 | 1.0 | 1.0 | 1.0 | |

**Ghi chú kỹ thuật (v1.2):** `reflection_atlas/reflection_size` là ProjectSettings toàn cục (engine default 256, project đang ép 128) — **không phải property cấp probe**. Nâng toàn cục lên 256 với `reflection_count = 8` tốn ≈ 32 MiB và giải quyết dứt điểm nút thắt #2; atlas được tạo lúc khởi tạo renderer nên **cần reload/restart** (không đổi runtime theo preset). `UPDATE_ONCE` giữ chi phí/frame ≈ 0 ms.

**B1 hangar vẫn skip probe** để tránh NaN/INF bloom (theo ghi chú hiện có trong `hq_walkable_interior.gd`) — nếu dùng hero 256 cho B1 phải test riêng bước này.

---

## 6. LIGHTMAPGI (thử nghiệm — chỉ HQ interior tĩnh)

| Property | Default | Đề xuất | Ghi chú |
|---|---|---|---|
| `directional` | false | **true** | Giữ hướng nắng |
| `specular_intensity` | **0.0** | **0.5–0.8** | Yếu tố "giữ độ bóng" — bắt buộc đặt tay |
| `quality` | 1 (Medium) | 1 | Bake 1 lần offline |
| `bounces` | 3 | 2–3 | |
| `bounce_indirect_energy` | 1.0 | 1.0 | |
| `texel_scale` | 1.0 | 1.0–1.5 | Đo texel density sàn/giáp |
| `use_denoiser` | true | true | |
| `denoiser_strength` | 0.1 | 0.1 | |
| `interior` | false | **true** | Phòng kín |
| `environment_mode` | 1 | giữ | |
| `max_texture_size` | 16384 | 4096 | 4GB |
| `use_texture_for_bounces` | true | true | |
| `supersampling` | false | true (nếu bake nhanh) | |
| `supersampling_factor` | 2.0 | 2.0 | |

**Điều kiện mesh:** UV2 có sẵn, `GeometryInstance3D.gi_mode = GI_MODE_STATIC` cho mesh tĩnh (không phải `DISABLED`), `gi_lightmap_texel_scale` = 1.0. Chỉ áp cho HQ interior geometry, **không** áp cho city procedural.

**Gate:** bake ≤ 10 phút; VRAM +≤ 120 MB; ΔE ≤ 3 ở vùng không cải thiện; nếu fail → giữ dynamic probe + AO map, hoãn LightmapGI.

---

## 7. BASEMATERIAL3D / MATERIAL LOOK

### 7.1 Quy tắc chung

- Mọi vật liệu nhận sáng: dùng `StandardMaterial3D`/`ORMMaterial3D` (không unshaded trừ HUD/emissive).
- AO map nướng: `ao_enabled`, `ao_texture`, `ao_texture_channel`, `ao_light_affect = 0.35–0.55`, `ao_on_uv2 = false`.
- Specular AA: `roughness` thực + `specular_mode = SPECULAR_SCHLICK_GGX` (mặc định).
- Chi tiết vi mô: `detail_enabled`, `detail_albedo`, `detail_normal`, `detail_mask`, `detail_blend_mode = MIX/ADD`, `detail_uv_layer = UV1`.

### 7.2 Bảng vật liệu đề xuất

| Bề mặt | metallic | roughness | clearcoat | clearcoat_roughness | AO map `ao_light_affect` | Detail layer | Ghi chú |
|---|---|---|---|---|---|---|---|
| Giáp mecha đỏ (sơn bóng) | 0.25–0.45 | 0.28–0.38 | **true**, 0.8–1.0 | **0.04–0.10** | 0.45 | hạt sơn 512 + vết xước nhẹ | Dual-lobe |
| Giáp xanh/trắng | 0.20–0.40 | 0.30–0.42 | true, 0.7–0.9 | 0.06–0.12 | 0.45 | như trên | |
| Giáp chrome / khớp kim loại | 0.90–1.0 | 0.12–0.22 | false | — | 0.40 | xước phay 512 | Cubemap spec |
| Sàn atrium đá bóng | 0.0–0.05 | 0.10–0.18 | true, 0.5 | 0.05–0.08 | 0.35 | vân đá 512 | Planar chỉ đây |
| Sàn bê tông mờ | 0.0 | 0.65–0.80 | false | — | 0.45 | vân bê tông 512 | |
| Kính kiến trúc | 0.0 | 0.02–0.06 | false | — | 0.20 | — | Fresnel IOR 1.5 + edge tint |
| Nhựa đường khô | 0.0 | 0.80–0.90 | false | — | 0.40 | hạt cốt liệu 512 | |
| Nhựa đường vũng ướt | 0.0 | **0.04–0.08** | false | — | 0.35 | — | Albedo × 0.70 |
| Cao su / cáp | 0.0 | 0.55–0.70 | false | — | 0.40 | — | |
| Titan 88 m (xa) | 0.2–0.3 | 0.40–0.50 | true, 0.5 | 0.12 | 0.35 | detail tần số cao + LOD fade | Texel density |

### 7.3 Detail layer cho Titan & kiến trúc lớn

| Tham số | Đề xuất | Ghi chú |
|---|---|---|
| Tile size thế giới | 0.8–1.5 m/lần lặp | UV1 nhân theo mét |
| Texture | 512×512 seamless: albedo xám, normal trung tính, roughness variation | 3 loại: sơn tĩnh điện, phay kim loại, bê tông |
| `detail_blend_mode` | MIX (albedo), ADD (normal) | |
| Fade theo khoảng cách | 0–6 m: 100%; 6–25 m: giảm; > 25 m: 0% | Chống moiré |
| Texel budget | 3 bộ × 3 map × 512 = ~4.5 MB nén | Rẻ |
| Khi nào dùng shader riêng | Nếu cần triplanar/thế giới | Xem `GFX_SHADER_ARCHITECTURE.md` |

### 7.4 POM — Parallax Occlusion Mapping (`BaseMaterial3D`)

| Property | Default | Đề xuất | Ghi chú |
|---|---|---|---|
| `heightmap_enabled` | false | **true** (chỉ material cận cảnh) | Native; cần UV1 + tangent |
| `heightmap_texture` | — | Grayscale 512–1024 (16-bit nếu có) | Chiều cao thật (cm) map vào [0,1] |
| `heightmap_scale` | 5.0 | **2–5** | Tinh chỉnh theo chiều sâu thật; quá lớn → méo rìa |
| `heightmap_deep_parallax` | false | **true** | Bật mới có POM nhiều layer |
| `heightmap_min_layers` / `max_layers` | (không ghi default trong doctool) | **8 / 16** | Ít layer ở xa, nhiều layer ở gần; đặt rõ giá trị trong material |
| `heightmap_flip_texture / tangent / binormal` | false | theo UV | Đảo nếu bề mặt bị "lõm thay vì lồi" |
| LOD distance | — | **LOD-swap material thường ngoài 15–20 m** | Native **không có distance fade** → dùng mesh LOD/visibility range |

Áp dụng: sàn lưới thép B1, khe gạch đá F1, nứt nhựa đường, hốc tản nhiệt DekaBase. Không dùng trên bề mặt nhìn chính diện (POM vô nghĩa, tốn layer).

### 7.5 Anisotropy — thép phay (`BaseMaterial3D`)

| Property | Default | Đề xuất | Ghi chú |
|---|---|---|---|
| `anisotropy_enabled` | false | **true** (chỉ kim loại phay) | Cần tangent |
| `anisotropy` | 0.0 | **0.6–0.8** | Quá 0.85 → vệt loang |
| `anisotropy_flowmap` | — | Optional (RG = hướng tangent) | Khi vân phay không thẳng theo UV |
| `roughness` đi kèm | — | 0.15–0.35 | Metal 0.9–1.0 |

### 7.6 Roughness Imperfection & Curvature Edge Wear

| Thành phần | Cách làm | Thông số |
|---|---|---|
| Imperfection map | Texture 512 tile: vệt lau, vân tay, xước mảnh, dầu loang | Biên độ **±0.08–0.15** quanh roughness gốc; blend Multiply |
| Cách áp (native) | `roughness_texture` **nhân** vào `roughness` → bake sẵn giá trị composite vào map roughness (ORM/R channel); đặt `roughness` = 1.0 rồi để map quyết định | `roughness_texture`, `roughness_texture_channel = RED` |
| Cách áp (linh hoạt) | Custom spatial shader: `r = clamp(base_r + (tex - 0.5) * amplitude, 0, 1)` | amplitude 0.16–0.30 (tương đương ±0.08–0.15) |
| Curvature/cavity | **Không native** — bake Blender vào texture: mép cạnh → roughness thấp hơn 0.05–0.12; hốc → AO | Đưa vào `roughness_texture` hoặc `ao_texture` + `ao_light_affect 0.35–0.55` |
| Áp dụng | Sàn atrium, kính cabin, tường thép, giáp chrome, mép vát DekaBase/5 xe | — |

### 7.7 Interior Mapping — tháp Megalo City (custom shader)

| Tham số | Đề xuất | Ghi chú |
|---|---|---|
| Ô cửa sổ | 2.2–3.2 m ngang × 1.4–1.8 m tầng | Tính từ UV thế giới của tòa nhà |
| Sâu phòng | 2–4 m | Ray-box trong không gian ô cửa |
| Atlas phòng | 512 (4×4 biến thể) hoặc 1024 | Ấm 2800–3200K, 10–25% cửa sổ tắt |
| Độ sáng nội thất | 0.15–0.35 | Tránh cạnh tranh với neon/ban ngày |
| Fresnel ngoài | F0 0.04–0.06, trộn sky/probe | Giữ kính phản chiếu trời |
| Fade xa | Tắt > **150 m** (fallback texture phẳng) | Chống moiré + tiết kiệm |
| Chi phí | ~0.10–0.15 ms toàn thành phố | 1 sample atlas |

### 7.8 Gobo Light Projector (`Light3D.light_projector`)

| Tham số | Giá trị | Ghi chú |
|---|---|---|
| Class hỗ trợ | `SpotLight3D`, `OmniLight3D` | **Không** hỗ trợ `AreaLight3D` (dùng `area_texture`); không Compatibility |
| Điều kiện bắt buộc | `shadow_enabled = true` | *"Projector texture only works with shadows active"* → tính vào ngân sách spot shadow |
| `light_projector` | Texture grayscale 512–1024 (trắng = truyền sáng, đen = chặn) | Khung cửa, lưới thông gió, thanh giằng cầu trục |
| `rendering/textures/light_projectors/filter` | 3 (linear mipmap anisotropic) | Mặc định |
| Ngân sách | **1–2 spot gobo/zone** (thay spot key) | HQ + B1 Hangar |

### 7.9 Decal / Particles / Post (v1.2)

**Decal (`Decal` node — Forward+):**

| Property | Default | Đề xuất | Ghi chú |
|---|---|---|---|
| `size` | (2,2,2) | theo vệt (1–6 m) | Projection box |
| `texture_albedo / normal / orm / emission` | — | Dầu: ORM roughness 0.05–0.15; nước: albedo tối | ORM hỗ trợ roughness trực tiếp |
| `albedo_mix` | 1.0 | 0.6–1.0 | Độ phủ |
| `modulate` | white | tùy vết | |
| `normal_fade` | 0.0 | 0.2–0.5 | Mép mềm |
| `upper_fade / lower_fade` | 0.3 / 0.3 | 0.3–0.5 | |
| `distance_fade_enabled` | false | **true** | `distance_fade_begin 40`, `length 10` |
| Ngân sách | — | **≤ 24 decal/zone** | 0 z-fight |

**Bụi (`GPUParticles3D`):** `amount 250–400`, `lifetime 6–10`, hộp phát bám camera (~8×4×8 m), `ParticleProcessMaterial` gravity ≈ 0, turbulence nhẹ, quad mềm + depth fade, additive unshaded; sáng theo 4 AreaLight gần nhất qua global uniform.

**Post optics (custom canvas_item):** CA **0.4–0.7 px** chỉ 15% rìa khung, vignette mềm; đặt cuối (dưới lớp HUD); chung nhóm toggle Film (F9); ~0.1–0.15 ms. Godot 4 **không** còn `SCREEN_TEXTURE`/`DEPTH_TEXTURE` built-in → dùng uniform `hint_screen_texture`, `hint_depth_texture`, `hint_normal_roughness_texture`.

---

## 8. TEXTURE IMPORT & STREAMING

| Loại texture | Importer | Compression | Mipmap | Filter | Streaming |
|---|---|---|---|---|---|
| Môi trường ≥ 2K (tường, sàn, đường, city) | **StreamedTexture2D** (`ResourceImporterStreamedTexture`) | VRAM S3TC/BPTC | On | 16x aniso | Bật, `min_lod_override 0`, `max_lod_override 0` |
| Giáp/mecha hero ≤ 2K | Texture2D chuẩn | VRAM S3TC/BPTC | On | 16x | Tắt (giữ nóng) |
| Decal, biển hiệu, HUD 3D | Texture2D | VRAM / lossless | On | 8x | Tắt |
| Normal map | Texture2D / Streamed | `normal_map = on` | On | 16x | Theo kích thước |
| ORM (AO/Rough/Metal) | Texture2D | VRAM | On | 8x | Theo kích thước |

- Tổng ngân sách streaming: **1.5–2.0 GB** (`memory_budget_mb`), chừa ≥ 1.4 GB cho render target, shadow, probe, geometry.
- Kiểm tra: `RENDERING_INFO_VIDEO_MEM_USED` ổn định sau khi teleport qua 5 tầng 10 lần.
- Không stream texture < 1K (overhead không đáng).

---

## 9. VIEWPORT / ANTI-ALIASING / UPSCALING

| Thông số | Siêu Mượt | Cân Bằng | Điện Ảnh | Cinematic |
|---|---|---|---|---|
| `viewport.scaling_3d_scale` | 0.75 | 0.85 | 1.0 | 1.0 |
| `viewport.scaling_3d_mode` | FSR | FSR | BILINEAR | BILINEAR |
| `viewport.fsr_sharpness` | 0.20 | 0.22 | (0.20 nếu có CAS pass) | 0.20 |
| `viewport.msaa_3d` | MSAA_DISABLED | MSAA_2X | MSAA_2X | MSAA_DISABLED |
| `viewport.screen_space_aa` | FXAA | SMAA | SMAA | SMAA |
| `viewport.use_taa` | false | false | false | **true** |
| `viewport.use_debanding` | true | true | true | true |
| Roughness limiter | true | true | true | true |

**Ghi chú:** `fsr_sharpness` chỉ có tác dụng khi mode FSR; ở render scale 1.0 muốn sharpening 0.18–0.25 phải dùng pass riêng đặt **sau tonemap** (trước HUD 2D) — thiết kế ở `GFX_SHADER_ARCHITECTURE.md` mục 6.

---

## 10. KIỂM CHỨNG THEO TỪNG NHÓM (đối chiếu `AGENTS.md` Stage 4 — math-first)

| Nhóm | Số liệu phải đo | Ngưỡng |
|---|---|---|
| Contact Shadows | ảnh crop chân mecha + tường | 0 halo; bóng chân rõ ≤ 0.15 m |
| Multi-Bounce AO | ΔE màu khe giáp so trước | Góc hốc không xám bệt: độ bão hòa giảm ≤ 10% |
| Area lights | số đèn/zone, ms, ảnh vệt phản chiếu | ≤ 10 Area + 4 practical; vệt dài đọc được |
| Ambient 0.22–0.28 | histogram luminance + 8 ảnh | Không vùng tối < 3% pixel bị cắt đen |
| CSM split 0.07–0.10 | ảnh chân mecha 3 m + titan 300 m | 0 acne; texel gần rõ |
| LightmapGI | bake time, VRAM, ΔE | ≤ 10 phút; +≤ 120 MB; ΔE ≤ 3 |
| Probe atlas 256 toàn cục | ảnh 3 bề mặt hero + VRAM | Reflection đọc được, 0 NaN; +≈32 MiB; hiệu lực sau reload |
| Streaming | VRAM sau teleport 10 vòng | ≤ 3.4 GB; 0 hitch > 4 ms |
| AA/Sharpening (A/B) | crop 200% panel line + HUD 3D | Chọn phương án sắc hơn; 0 ghost; 0 shimmer |
| POM | video di chuyển sàn lưới/gạch; ảnh 15–20 m | 0 nhấp nháy, sàn lưới nổi khối, LOD swap không giật |
| Imperfection + curvature + anisotropy | crop sàn/kính/mép giáp khi camera dịch chuyển | Vệt phản chiếu vỡ tự nhiên; mép vát sáng lẹm; vệt kéo dẹt đúng trục |
| Interior Mapping | ảnh cửa sổ tháp ở 0.5 m–80 m | Parallax đúng, 0 seam/moiré; tắt > 150 m |
| Gobo / cloud / bounce / decal | ảnh pattern + số đèn + ΔE grounding | 1–2 gobo/zone không vượt shadow; cloud 15–22% không giật; bounce 2–3 đèn; ≤ 24 decal, 0 z-fight |
| God rays / dust / haze / optics | ảnh + ms từng món | ≤ 0.15 + 0.10 + 0.20 ms; CA 0.4–0.7 px; toggle Film tắt sạch |

---

## 11. GOTCHAS ĐÃ XÁC MINH (đừng quên)

1. `multi_bounce_occlusion/enabled` và `contact_shadow/enabled` đều **mặc định false** → project cũ tự động tắt, phải bật tay trong `project.godot`.
2. `LightmapGI.specular_intensity` mặc định **0.0** → nếu không đặt sẽ mất specular sau khi bake.
3. `contact_shadow/shadow_length` là **int**, không phải float.
4. `msaa_3d` trong `project.godot` hiện là `2` = **4x** (enum), không phải 2x.
5. Texture streaming cần cả `streaming/enabled` và `memory_budget_enabled`; texture phải được import bằng `StreamedTexture2D`.
6. AreaLight3D không có shadow ở Compatibility; dùng forward_plus như hiện tại.
7. `DirectionalLight3D.directional_shadow_mode` enum: 0 orthogonal, 1 = 2 splits, 2 = 4 splits — code hiện tại dùng constant nên đọc đúng tên, nhưng đừng nhầm giá trị raw.
8. TAA và MSAA không nên bật đồng thời — Cinematic dùng TAA kèm MSAA tắt.
9. `shadow_caster_mask` của đèn và `cast_shadow` của mesh phải phối hợp; `tighter_shadow_caster_culling` mặc định true.
10. "Feral GameMode" **không có** trong binary 4.8 — khóa xung làm ở OS, không đưa vào ProjectSettings.
11. (v1.2) `reflection_atlas/reflection_size` engine mặc định **256**, `reflection_count` mặc định **64** — project đang ép 128/8. Đặt 256/8; **phải reload project** mới tạo lại atlas; không đổi runtime theo preset.
12. (v1.2) `light_projector` **chỉ chạy khi đèn có shadow bật**; không dùng cho AreaLight3D (dùng `area_texture`); không hỗ trợ Compatibility.
13. (v1.2) POM `BaseMaterial3D` **không có distance fade**; phải LOD-swap material ngoài 15–20 m; `heightmap_min/max_layers` không có default trong doctool → đặt rõ 8/16.
14. (v1.2) `roughness_texture` **nhân** vào `roughness`; muốn cộng/trừ ±0.08–0.15 phải bake composite hoặc dùng custom shader.
15. (v1.2) Godot 4 **không còn** `SCREEN_TEXTURE` / `DEPTH_TEXTURE` built-in — dùng uniform `hint_screen_texture`, `hint_depth_texture`, `hint_normal_roughness_texture`.
16. (v1.2) Anisotropy (`BaseMaterial3D`) cần tangent; Curvature/edge wear và Interior Mapping **không native** (bake offline / custom shader); Chromatic aberration & vignette **không native** (custom canvas post).
17. (v1.2) `Decal` chỉ hoạt động Forward+/Mobile (không Compatibility); `texture_orm` là kênh đưa roughness vào decal (dầu loang).
