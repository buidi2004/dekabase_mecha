# KẾ HOẠCH TỐI ƯU ĐỒ HOẠ 3A
## Đổ bóng · Phản chiếu · Ánh sáng — DekaBase SPD (Godot 4.8 Forward+ / GTX 1650 4GB)

| | |
|---|---|
| **Loại tài liệu** | Kế hoạch kỹ thuật + khung báo cáo (KHÔNG bao gồm code) |
| **Phạm vi** | Pipeline ánh sáng, shadow, reflection, post-process của game mecha/tokusatsu hiện tại |
| **Mục tiêu chất lượng** | "AAA-read": nhất quán vật lý, kiểm soát được, giữ nguyên art direction Toei 2004 |
| **Mục tiêu hiệu năng** | 1080p · 60 fps (p96 ≤ 16.6 ms) trên GTX 1650 4GB ở preset "Điện Ảnh" |
| **Phiên bản** | **v1.2** — cập nhật native Godot 4.8 (contact shadow, multi-bounce AO, AreaLight3D, Directional LightmapGI, texture streaming) + **patch v1.2**: reflection atlas 256, POM, anisotropy, lightweight FX, gobo, decals, optics |
| **Tài liệu kèm** | `docs/GFX_CONFIG_GODOT48.md` (bảng thông số) · `docs/GFX_SHADER_ARCHITECTURE.md` (kiến trúc shader) |

---

## 0. TÓM TẮT ĐIỀU HÀNH (đọc 60 giây)

Dự án đã có nền tảng kỹ thuật tốt: Forward+, AgX tonemap, LUT Kodak, SSAO nửa phân giải, sky radiance 128px incremental, reflection probe `UPDATE_ONCE` box-projected, SSR **đã tắt đúng hướng** cho card 4GB. Vấn đề không phải "thiếu hiệu ứng", mà là **thiếu kiến trúc phân lớp và ngân sách đo được**:

1. **Đổ bóng** đang dùng 1 cấu hình CSM cho mọi bối cảnh (165/260/340 m), chưa phân biệt nhân vật 1.8 m và titan 88 m → lãng phí shadow pass và dễ acne khi nới distance.
2. **Phản chiếu** phụ thuộc 4 probe 128px + sky IBL; chưa có tier cho bề mặt hero (sàn atrium, kính cabin, giáp chrome) và chưa có planar reflection cho chế độ điện ảnh.
3. **Ánh sáng** đang "đèn nào cũng bật": ~38 omni trong HQ interior, chưa có ngân sách light theo zone, chưa có exposure ladder theo thời điểm.
4. **Chưa có baseline đo chuẩn** (cùng camera, cùng giờ, cùng build) nên mọi tuyên bố "tối ưu" hiện tại không kiểm chứng được.

Kế hoạch chia **5 phase / 5 tuần**, mỗi phase có **gate số học** (math-first, theo Stage 4 của `AGENTS.md`), kết thúc bằng **Cinematic Mode 30 fps** (bật SSR + planar + volumetric có kiểm soát) và **bộ báo cáo before/after**.

---

## 1. HIỆN TRẠNG KỸ THUẬT (audit snapshot)

### 1.1 Cấu hình renderer

| Hạng mục | Giá trị hiện tại | Nguồn |
|---|---|---|
| Renderer | Forward+ (Godot 4.8) | `project.godot` |
| Độ phân giải | 1920×1080, stretch `canvas_items` | `project.godot` |
| MSAA / AA | MSAA 2x (project), preset Điện Ảnh đẩy 4x + SMAA; **TAA tắt** | `project.godot`, `spd_settings_manager.gd` |
| Upscale | FSR khi `render_scale < 1.0`, sharpness 0.2 | `spd_settings_manager.gd` |
| Tonemap | AgX, exposure 0.96, contrast 1.05, sat 1.04, LUT 3D Kodak | `spd_hub_world.gd` |
| Sky | Shader tokusatsu, radiance 128px, `PROCESS_MODE_INCREMENTAL` | `spd_hub_world.gd` |
| Ambient | Sky IBL, energy 0.42 | `spd_hub_world.gd` |
| Glow | Level 2/3/4 = 1.12/0.72/0.42, threshold 1.44 | `spd_hub_world.gd` |
| Fog | Depth 185 → 1520 m, density 0.44, aerial 0.55 | `spd_hub_world.gd` |
| SSAO | half_size, 2 blur pass, radius 3.2 m, intensity 1.75 | `project.godot`, `spd_hub_world.gd` |
| SSR | **Tắt toàn cục** | `spd_hub_world.gd` |
| Reflection probe | 6 spec / 4 active, box projection, `UPDATE_ONCE`, 128px, atlas 8 slot | `hq_walkable_interior.gd`, `project.godot` |
| GI | Không dùng SDFGI/VoxelGI; nhiều mesh `GI_MODE_DISABLED`; **chưa có LightmapGI** | grep toàn repo |
| Đèn | 1 Directional + ~38 omni trong HQ interior | `hq_walkable_interior.gd` |

### 1.2 Số liệu hiệu năng đã ghi (bench cũ — cần đo lại baseline)

| Cảnh | Draw calls | Primitives | FPS | VRAM báo cáo |
|---|---|---|---|---|
| dekared_cockpit | 508–575 | ~458k | 83–154 | ~402–420 MB |
| dekared_foot3p | 638–798 | ~433–509k | 89–182 | ~402 MB |
| dekared_hybrid_magnum | 668–690 | ~425–508k | 80–226 | ~402 MB |
| hq_f1_lobby | 580–703 | ~431–544k | 65–81 | ~419–438 MB |
| hq_f4_atrium | 510–543 | — | 63–125 | — |

> **Đọc số liệu này cẩn thận:** chênh lệch before/after trong `work/pass8_bench_*.json` là do khác nội dung cảnh/ánh sáng, **không phải regression đã xác nhận**. Đây chính là lý do Phase 0 phải khóa baseline.

### 1.3 Điểm mạnh đã có (giữ nguyên, không phá)

- SSR tắt mặc định → đúng cho 4GB, tránh noise + chi phí.
- Probe `UPDATE_ONCE` + `interior` + `box_projection` → hướng đúng, rẻ hơn SSR ~70x theo ghi chú nội bộ.
- Tắt sun shadow khi vào phòng kín (`enclosed`), hạ shadow distance trong nhà (75/105 m) → logic tốt.
- `cast_shadow = OFF` cho VFX/beam/label → tránh shadow pass rác.
- AgX + LUT + pro-mist bloom đã tạo "look" tokusatsu đặc trưng.
- Đã có công cụ đo: `tools/bench_deep_perf_pass8.gd`, `bench_frame_by_frame_120fps.gd`, `bench_hq_interior_perf.gd`.

### 1.4 Khoảng trống cần lấp

| # | Khoảng trống | Hệ quả |
|---|---|---|
| G1 | Không có baseline ảnh/ số liệu cố định | Không chứng minh được cải thiện |
| G2 | Một cấu hình shadow cho mọi scale (1.8 m ↔ 88 m) | Acne hoặc mất bóng tùy cảnh |
| G3 | SSAO radius 3.2 m dùng cả cho hero 1.8 m | Hero "lơ lửng", mất contact shadow |
| G4 | Probe 128px đồng hạng cho mọi bề mặt | Bề mặt hero nhòe, thiếu "đắt tiền" |
| G5 | Không có planar reflection cho sàn/nước | Thiếu điểm nhấn AAA |
| G6 | ~38 omni không ngân sách, không ưu tiên | Tốn cluster + khó kiểm soát look |
| G7 | Không có exposure ladder / auto-exposure policy | Cảnh đêm bị "bệt", cảnh ngày cháy |
| G8 | Không có LightmapGI cho nội thất tĩnh | Shadow/AO nội thất phải làm realtime |
| G9 | Chưa có chính sách TAA/FSR vs ghosting mecha | Rủi ro shimmer/ghost khi chuyển động nhanh |
| G10 | Không có preset matrix tường minh 4 mức | Người chơi không hiểu trade-off |

### 1.5 Tính năng native Godot 4.8 đã xác minh trên binary của dự án

Đã kiểm tra trực tiếp `godot --version` = `4.8.stable.official.6b1d9928d` và dump doc engine (`--doctool`). Các khoảng trống G2–G8 **không cần tự viết**, dùng native:

| Tính năng | Key / class chính xác | Default engine | Giải quyết |
|---|---|---|---|
| Screen-Space Contact Shadows | `rendering/lights_and_shadows/contact_shadow/enabled` + `shadow_length` (int) + `surface_thickness` (float) | false / 1 / 0.01 | G3 (contact shadow) |
| Bật/tắt theo từng đèn | `Light3D.shadow_contact_shadows_allow`, `shadow_contact_shadows_blur` | true / 1.0 | G3 |
| Multi-Bounce Ambient Occlusion | `rendering/lights_and_shadows/multi_bounce_occlusion/enabled` | false (project cũ bị tắt) | G3, G6 (AO xỉn màu) |
| AreaLight3D | class `AreaLight3D` (`area_size`, `area_texture`, `area_attenuation`, `area_range`, `area_normalize_energy`) | mới | G6 (38 omni) |
| Directional LightmapGI | `LightmapGI.directional = true` + `specular_intensity` (float) | false / 0.0 | G8 (nội thất phẳng) |
| Texture streaming | `rendering/textures/streaming/enabled` + `memory_budget_mb` (512) + importer `StreamedTexture2D` | false / 512 | R1 (VRAM) |
| Mipmap bias toàn cục | `rendering/textures/default_filters/texture_mipmap_bias` | 0.0 | "Siêu sắc nét" |
| Shadow caster mask | `Light3D.shadow_caster_mask` + `tighter_shadow_caster_culling` | all / true | Shadow proxy |
| Clearcoat 2 lớp | `BaseMaterial3D.clearcoat_enabled`, `clearcoat`, `clearcoat_roughness` | false / 1.0 / 0.5 | Phản chiếu giáp |

> **Điểm chưa xác minh — không đưa vào kế hoạch:** tích hợp "Feral GameMode" trong Godot 4.8 **không tìm thấy** trong binary/chuỗi của engine. Việc khóa xung khi bench vẫn làm ở tầng OS (governor/`gamemoderun` bên ngoài), không phụ thuộc engine.

> **Lưu ý triển khai:** `contact_shadow/shadow_length` là **int** (không phải float) — cần xác nhận tooltip trong editor trước khi chốt giá trị; mặc định 1 được đề xuất giữ nguyên cho cảnh mecha, chỉ tăng 2 cho titan nếu cần.

### 1.6 Patch v1.2 — đối chiếu tính năng bổ sung với binary 4.8

| Hạng mục | Kết luận đối chiếu | Native? | Khóa / ghi chú kỹ thuật |
|---|---|---|---|
| Reflection atlas 256 | **Khả thi toàn cục**: engine default `reflection_atlas/reflection_size = 256`, `reflection_count = 64`; project đang ép `count = 8`, `size = 128` | Native | 256² × 6 mặt × 8 B (RGBA16F) × 1.33 mip ≈ 4 MiB/probe → **8 slot ≈ 32 MiB**. Atlas tạo lúc khởi tạo → **cần restart/reload**, không đổi runtime theo preset |
| POM (Parallax Occlusion Mapping) | Có trên `BaseMaterial3D`: `heightmap_enabled`, `heightmap_deep_parallax`, `heightmap_min_layers`, `heightmap_max_layers`, `heightmap_scale`, `heightmap_texture`, `heightmap_flip_*` | Native | **Không có distance fade** tích hợp → phải LOD-swap material ngoài 15–20 m; cần UV1 + tangent |
| Micro-anisotropy | Có: `BaseMaterial3D.anisotropy_enabled`, `anisotropy`, `anisotropy_flowmap` | Native | Cần tangent; chỉ dùng cho thép phay/kim loại |
| Curvature edge wear | **Không native** | Offline | Nướng curvature/cavity từ Blender vào map, đưa vào kênh roughness/AO |
| Roughness imperfection | Native giới hạn: `roughness_texture` **nhân** vào `roughness` | Native một phần | Muốn cộng/trừ ±0.08–0.15 linh hoạt → bake sẵn vào roughness map **hoặc** custom spatial shader |
| Interior Mapping | **Không native** | Custom shader | 1 atlas phòng + ray-box trong cửa sổ + Fresnel ngoài; 0.10–0.15 ms |
| Light projector (gobo) | Có `Light3D.light_projector` | Native | **Chỉ hoạt động khi đèn có shadow bật** (`"Projector texture only works with shadows active"`); **không** dùng cho AreaLight (dùng `area_texture`); không hỗ trợ Compatibility |
| Cloud shadows | **Không native** | Custom shader | Noise world-space chiếu theo hướng nắng; Decal chỉ là xấp xỉ (làm tối albedo, không giảm riêng direct light) |
| Fake bounce fill | Native đèn shadowless | Native | 2–3 Omni/Area nhỏ, energy 0.15–0.30 |
| Decals | `Decal` node đầy đủ: `texture_albedo/normal/orm/emission`, `albedo_mix`, `modulate`, `distance_fade`, `upper/lower_fade`, `normal_fade` | Native (Forward+) | Tính theo cluster; giới hạn số decal/zone |
| Fake god rays | Hình học nón/tấm + shader | Custom | Godot 4 **không** còn `SCREEN_TEXTURE`/`DEPTH_TEXTURE` built-in → dùng uniform `hint_screen_texture`, `hint_depth_texture`, `hint_normal_roughness_texture` |
| Bụi bay | `GPUParticles3D` | Native | 250–400 hạt, quad mềm |
| Heat haze | **Không native** | Custom shader | `hint_screen_texture` + offset noise; tắt ngoài 40 m |
| Chromatic aberration / vignette | **Không native** | Custom canvas post | Chỉ pass 2D cuối, chung nhóm Film toggle |
| Sun Mie halo | Custom trong `shaders/tokusatsu_sky.gdshader` | Custom | 0 pass thêm |

**Hệ quả thiết kế:**
1. `reflection_size = 256` dùng **chung cho mọi preset** (32 MB là rẻ); bỏ ý định "giữ 128 cho Siêu Mượt/Cân Bằng" vì atlas không đổi runtime nếu không restart.
2. Gobo projector phải tính vào **ngân sách đèn có shadow** (tối đa 1–2 spot gobo/zone; thay cho spot key thường, không cộng thêm).
3. Mọi hiệu ứng custom (interior mapping, cloud shadow, god rays, haze, post optics) đều là shader mới — đưa vào Phase 2–4 như công việc riêng, không phải bật cờ.

---

## 2. MỤC TIÊU & KPI (đo được, không cảm tính)

### 2.1 KPI hiệu năng

| KPI | Ngưỡng đạt | Cách đo |
|---|---|---|
| Frame time p96 (preset Điện Ảnh, 1080p) | **≤ 16.6 ms** | `bench_deep_perf_pass8.gd` |
| Frame time p99 | ≤ 20.0 ms | cùng công cụ |
| Hitch khi chuyển tầng / đổi mode | ≤ 33 ms, 0 hitch > 50 ms | `bench_frame_by_frame_120fps.gd` |
| VRAM đỉnh | **≤ 3.4 GB** (card 4 GB) | `RENDERING_INFO_VIDEO_MEM_USED` + GPU-Z |
| Draw calls ngoài trời | ≤ 700 | `RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME` |
| Draw calls trong nhà | ≤ 650 | cùng |
| Primitives | ≤ 550k | cùng |
| Probe update trung bình | ≤ 0.3 ms; spike ≤ 4 ms | profiler + frame-by-frame |

### 2.2 KPI chất lượng hình ảnh

| KPI | Ngưỡng đạt | Cách kiểm |
|---|---|---|
| Shadow acne / peter-panning | **0 ca** trên 8 ảnh chuẩn | soi 100% crop + edge check |
| Nổ bloom / NaN / INF | **0 ca** (đặc biệt B1 hangar) | HDR clamp check + ảnh |
| Reflection "đọc được" trên 3 bề mặt hero | Sàn atrium, kính cabin, giáp chrome | đánh giá có rubric |
| Luminance histogram | Nằm trong dải mục tiêu theo zone (±8%) | script đo histogram |
| ΔE vùng không chủ đích sau tối ưu | ≤ 3.0 (giữ look) | so ảnh before/after |
| Đồng nhất ánh sáng giữa 5 tầng HQ | Cùng hướng key, cùng nhiệt độ theo zone | ảnh + bảng Kelvin |

### 2.3 KPI "AAA-read" (định tính có rubric)

- **Silhouette read:** mecha đọc rõ khối trong 1 giây ở 3/4 view, kể cả ngược sáng.
- **Material separation:** kim loại / sơn mờ / kính / cao su phân biệt được **không cần màu** (chỉ nhìn specular + roughness).
- **Grounding:** mọi nhân vật/ mecha có contact shadow rõ trong bán kính 1.5× bàn chân.
- **Scale cue:** titan 88 m phải có bóng đổ dài + haze + parallax đọc được ở 300 m.
- **Consistency:** không cảnh nào "trôi" exposure giữa các lần cắt camera.

---

## 3. NGUYÊN TẮC THIẾT KẾ ÁNH SÁNG (lighting grammar)

### 3.1 Bốn lớp ánh sáng bắt buộc

| Lớp | Vai trò | Nguồn | Có shadow? | Ngân sách |
|---|---|---|---|---|
| **Key** | Khối chính, hướng mặt trời | Directional 5600–6000K | Có (CSM) | 1 |
| **Fill** | Mở vùng tối, giữ chi tiết giáp | Sky IBL + 1 spot/zone | Spot: có (nhỏ) | 1 shadowed |
| **Rim / Practical** | Tách silhouette khỏi nền, nguồn sáng trong cảnh | Emissive + omni nhỏ | Không | ≤ 6 ngoài trời |
| **Accent** | Đèn cảnh báo, reactor, police strobe | Emissive + omni màu | Không | ≤ 4 |

**Quy tắc cứng:** mỗi zone **chỉ 1 đèn có shadow ngoài sun**; mọi đèn còn lại `shadow_enabled = false`. Đèn không có shadow rẻ hơn nhiều và không gây acne.

### 3.2 Exposure ladder (khóa, không auto)

| Zone | Exposure | Ghi chú |
|---|---|---|
| Ban ngày ngoài trời | 0.96 (hiện tại) | Giữ |
| Hoàng hôn | 1.08 | Tăng nhẹ để giữ màu cam |
| Đêm / mưa | 1.20 | Bù thiếu key, không bù bằng ambient |
| Nội thất HQ | 1.05 | Ổn định giữa 5 tầng |
| Cockpit (studio) | 0.92 | Tối hơn để HUD nổi |

**Tắt auto exposure** (nếu có bật) — auto exposure làm grade "trôi" và phá LUT. Thay bằng **exposure ladder theo zone** + cross-fade 0.25 s khi chuyển.

### 3.3 Color script (giữ chất Toei 2004)

- **Ngày:** key 5800K, fill trời 7500–9000K, practical 3200K (tương phản ấm/lạnh).
- **Hoàng hôn:** key 3200K cường độ cao, fill 8000K thấp, rim 2200K.
- **Đêm:** ambient 9000K rất thấp, practical 2200K, accent cyan 12000K cho công nghệ.
- **Quy tắc "một màu nhấn":** mỗi cảnh chỉ 1 hue accent (đỏ SPD / cyan reactor / vàng cảnh báo), tránh "cầu vồng đèn".

### 3.4 Vì sao "AAA" ở đây không phải photoreal

Art direction là tokusatsu 2004: high-key, hard sun, pro-mist bloom, màu bão hòa. "AAA-read" đạt được bằng **nhất quán + kiểm soát + grounding**, không bằng tăng sample hay thêm hiệu ứng. Mọi đề xuất dưới đây phục vụ 3 từ khóa: **rõ (readable) – nhất quán (consistent) – có chủ đích (intentional)**.

---

## 4. TRỤ CỘT 1 — ĐỔ BÓNG (SHADOWS)

### 4.1 Kiến trúc đề xuất: 3 tầng shadow

| Tầng | Đối tượng | Kỹ thuật | Ngân sách |
|---|---|---|---|
| **Macro** | Titan 88 m, nhà cao tầng, địa hình | CSM 2 split, 2048, distance 240 m | 1.4 ms |
| **Meso** | Hero 1.8 m, mecha 12–45 m, props lớn | CSM split gần (0–18 m) + spot shadow | 0.6 ms |
| **Micro** | Chi tiết giáp, khe, dây | SSAO 2 bán kính + AO decal/blob | 0.7 ms |

### 4.2 Việc cần làm

1. **Tối ưu CSM distribution**
   - Giữ 2 split (4 split quá đắt trên 1650), nhưng đẩy `directional_shadow_split_1` xuống **0.07–0.10** để dồn texel cho vùng gần (tương đương ~4K quanh nhân vật).
   - Ngoài trời giảm `max_distance` **340 → 240 m** (fog đã che từ 185 m).
   - Trong nhà giữ 75/105 m như hiện tại.

2. **Shadow proxy cho titan**
   - Mesh occluder low-poly (≤ 2k tri) đại diện titan, `cast_shadow` ON; mesh chi tiết `cast_shadow` OFF khi ở xa.
   - Dùng thêm `Light3D.shadow_caster_mask` nếu cần tách layer, giữ `tighter_shadow_caster_culling = true`.
   - Lợi ích: bóng đổ đúng khối mà không đẩy 400k tri vào shadow pass.

3. **Static shadow pruning theo khoảng cách**
   - Props < 0.4 m: tắt cast shadow ngoài 25 m; biển hiệu/decal/VFX OFF.
   - Tự động hóa bằng nhóm "shadow tier" gắn vào mesh lúc build, không sửa tay từng object.

4. **Contact shadow bằng Screen-Space Contact Shadows (native) thay cho 2 pass SSAO**
   - Bật `rendering/lights_and_shadows/contact_shadow/enabled = true` (mặc định engine đang false).
   - `shadow_length = 1` (int, giữ mặc định cho mecha), `surface_thickness = 0.01–0.03`.
   - Chỉ bật `shadow_contact_shadows_allow = true` cho **sun + spot key**; đèn phụ tắt để tiết kiệm.
   - Tách SSAO theo zone: **radius 1.2–1.6 m / intensity 1.4–1.5** cho vùng nhân vật; **3.2 m / 1.75** cho cảnh quan ngoài trời.
   - Bật **Multi-Bounce AO** (`multi_bounce_occlusion/enabled = true`) để khe giáp giữ màu phản xạ thay vì xám bệt; giảm bớt `ssao_intensity` (1.75 → ~1.4) do đã có contact shadow.
   - Thêm **blob/AO decal** dưới chân mecha lớn: grounding vẫn còn cả khi preset Siêu Mượt tắt SSAO + CSM.
   - Mục tiêu: hero không "lơ lửng" ở mọi preset.

5. **Audit bias & softness**
   - Kiểm 6 hướng nắng: `shadow_bias`, `shadow_normal_bias`, `shadow_blur`, `light_angular_distance`.
   - Tiêu chí: không acne trên panel mỏng (< 2 cm), không peter-panning ở chân mecha; khoảng hở 0–15 cm giao cho Contact Shadows.
   - Sun penumbra: giữ `light_angular_distance` ~0.5–0.7° thay vì tăng blur (rẻ hơn, đúng vật lý hơn).

6. **Specular Occlusion + AO map cho vật liệu (chống "đồ chơi nhựa")**
   - Cấp đủ kênh AO nướng sẵn cho giáp/sàn: `ao_texture` + `ao_light_affect 0.35–0.55`.
   - Tận dụng specular occlusion của Forward+ để ánh sáng sky IBL không rò vào hốc sâu.

6. **Shadow atlas phân bổ theo nhu cầu**
   - Hiện: atlas 1024, quadrant 0 subdiv 1, còn lại 0.
   - Đề xuất: **hero spot 512–1024** (quadrant 0 subdiv 0), phụ 256, còn lại 128.
   - Chỉ bật spot shadow cho **đèn key phụ** trong nhà, không bật cho đèn trang trí.

7. **LightmapGI cho nội thất tĩnh (thử nghiệm có gate)**
   - Chỉ bake HQ interior (hình học tĩnh), không bake city procedural.
   - Mục tiêu: giảm nhu cầu spot shadow + tăng AO tiếp xúc.
   - Gate: bake ≤ 10 phút, VRAM +≤ 120 MB, ΔE ≤ 3 ngoài vùng cải thiện; nếu vượt → hoãn.

### 4.3 Nghiệm thu Phase shadow

- 0 acne / 0 peter-panning trên 8 ảnh chuẩn.
- Shadow pass giảm **≥ 20%** thời gian so baseline.
- Titan vẫn có bóng đổ đọc được ở 300 m.
- Preset "Siêu Mượt" vẫn có grounding (blob) dù tắt CSM.

---

## 5. TRỤ CỘT 2 — PHẢN CHIẾU (REFLECTIONS)

### 5.1 Chiến lược: probe-first, SSR chỉ để "thưởng thức"

SSR trên 4GB là bẫy: noise, chi phí, và artifact ở rìa màn hình. Giữ **probe làm nền**, SSR chỉ bật trong **Cinematic Mode**.

| Lớp phản chiếu | Kỹ thuật | Bật khi nào | Ngân sách |
|---|---|---|---|
| **Ambient/IBL** | Sky radiance 128px | Luôn | ~0 |
| **Local probe** | Box-projected `UPDATE_ONCE` | Luôn | 0.05–0.2 ms |
| **Planar** | Render target 0.35–0.40×, mỗi frame (v1.2) | Cinematic (+tùy chọn Điện Ảnh) | 1.2 ms |
| **SSR** | 24 step, roughness limiter | Cinematic | 2.5 ms |
| **Fake specular** | Anisotropic streak trong shader | Luôn | ~0 |

### 5.2 Việc cần làm

1. **Nâng reflection atlas lên 256px toàn cục (v1.2 — gỡ nút thắt #2)**
   - Đặt `rendering/reflections/reflection_atlas/reflection_size = 256`, giữ `reflection_count = 8`.
   - Bộ nhớ: 256² × 6 × 8 B × 1.33 ≈ 4 MiB/probe → **≈ 32 MiB cho 8 slot** (rất rẻ trên 4 GB).
   - `UPDATE_ONCE` → chi phí/frame gần như **0 ms**; độ nét phản chiếu toàn bộ HQ + Hangar tăng gấp đôi.
   - **Cần restart/reload** để tạo lại atlas; không đổi runtime theo preset → dùng 256 cho **mọi preset** (bỏ phương án tier 256/128/64).
   - Hero probe: `intensity 0.95`, `interior true`, `origin_offset` thấp sát khu đứng nhìn sàn, box bounds khớp chính xác phòng (audit bounds!), `blend_distance 1.5–3.0 m`.
   - Probe còn lại: `intensity 0.85`, dirty-flag rebake.
   - B1 hangar: vẫn skip probe theo ghi chú cũ (tránh NaN/INF bloom) → chỉ nâng 256 cho HQ; nếu muốn bật lại B1 phải test riêng.

2. **Dirty-flag rebake**
   - Chỉ rebake khi: đổi time-of-day, bật/tắt đèn lớn, chuyển tầng.
   - Prebake lúc load + cross-fade 0.3 s → tránh hitch khi vào phòng.
   - Đo spike: mục tiêu ≤ 4 ms.

3. **Planar reflection (kiến trúc sửa theo phản biện: 0 độ trễ)**
   - Chỉ 2 bề mặt: sàn atrium F1 và mặt nước `megalo_water`.
   - Render **mỗi frame** ở **0.35–0.40×** thay vì 0.5× cách frame (cách frame gây trễ hình khi xoay camera nhanh).
   - SubViewport riêng: **cull mask chỉ** tường lớn, trần, dải đèn AreaLight/emissive, nhân vật, mecha; tắt props nhỏ, tắt SSAO, tắt shadow pass, tắt MSAA, tắt glow.
   - Blend theo `roughness` bề mặt + Fresnel; chi phí mục tiêu **0.9–1.2 ms**.
   - Dùng được ở preset **Điện Ảnh** (tùy chọn); **Cinematic bắt buộc**; tắt ngay khi FPS < 45.
   - Gate: 0 nhấp nháy/trễ khi camera xoay nhanh; chi tiết xem `docs/GFX_SHADER_ARCHITECTURE.md`.

4. **SSR "cinematic only"**
   - Bật trong Cinematic: `max_steps 24`, fade in/out 0.15/1.8, depth tolerance 0.25 (đã có).
   - Giữ `screen_space_roughness_limiter` 0.55/0.25 (đã bật trong project).
   - Gate: không noise trên sàn bóng, không "kéo" reflection của HUD.

5. **Fake specular + Clearcoat 2 lớp (rẻ, "đắt tiền")**
   - **Giáp mecha / 5 xe Deka:** bật `clearcoat_enabled` (`clearcoat 0.8–1.0`, `clearcoat_roughness 0.04–0.10`) trên nền `roughness 0.25–0.42` → 2 tầng phản xạ: nền giữ khối, lớp phủ tạo vệt gương sắc dọc cạnh vát.
   - **Nhựa đường ướt:** streak anisotropic theo hướng nắng trong `tokusatsu_asphalt_scuff.gdshader` + mask vũng nước world-space (roughness 0.85 → 0.06, albedo tối ~30%).
   - **Kính cabin/nhà cao tầng:** Fresnel IOR 1.5 + edge tint (độ dày giả), reflection probe riêng 64px; tránh "quả cầu trắng".
   - **Giáp chrome:** cubemap + Fresnel boost, không cần SSR.
   - Chi tiết pass/ math: `docs/GFX_SHADER_ARCHITECTURE.md`.

6. **Chống artifact đã biết**
   - B1 hangar: skip probe để tránh NaN/INF bloom trên 1650 (đã làm) → **giữ + thêm HDR clamp check** vào QA.
   - Probe bounds sai gây "gương méo" → audit bounds bằng AABB thực của phòng.

### 5.3 Nghiệm thu Phase reflection

- 3 bề mặt hero đọc được reflection (rubric ảnh).
- 0 NaN/INF, 0 bloom nổ.
- Probe update trung bình ≤ 0.2 ms; spike ≤ 4 ms.
- Cinematic: planar + SSR chạy ≥ 30 fps ổn định.

---

## 6. TRỤ CỘT 3 — ÁNH SÁNG GIÁN TIẾP & KHÔNG KHÍ

### 6.1 GI: chọn đúng công cụ cho 4GB

| Công cụ | Quyết định | Lý do |
|---|---|---|
| SDFGI | **Không** | VRAM + chi phí quá cao cho 1650 |
| VoxelGI | **Không** (giữ disable) | Cùng lý do |
| LightmapGI | **Có, giới hạn HQ interior** | Tĩnh, chất lượng cao, chi phí runtime ~0 |
| Directional LightmapGI | **Có** (`LightmapGI.directional = true`) | Giữ hướng nắng trong bake, không phẳng |
| `LightmapGI.specular_intensity` | **0.5–0.8** (default 0.0) | Giữ độ bóng kim loại/sàn gạch sau bake |
| Probe ambient | **Có, cho phòng kín** | Tránh nội thất "phẳng" |
| Emissive GI | Không | Không có GI động |

**Nguyên tắc:** nội thất tĩnh dùng bake; ngoài trời dùng sky IBL + AO; mọi thứ động dựa vào probe + SSAO.

### 6.2 Việc cần làm

1. **Thay dãy đèn trần bằng AreaLight3D (Godot 4.8)**
   - Dùng `AreaLight3D` (`area_size` dài theo dãy đèn, `area_texture` cho dải LED, `area_attenuation` ~1.0, `area_normalize_energy` true).
   - Mục tiêu: **38 omni → ≤ 10 AreaLight + ≤ 4 practical**; vệt phản chiếu dài trên sàn atrium/giáp chrome thay vì đốm tròn giả.
   - Ngoài trời: ≤ 6 omni không shadow + 1 sun.
   - Cắt đèn xa (> 35 m) bằng `distance_fade` + `visible` toggle; đo cluster ≤ 8 đèn/pixel.

2. **Tỷ lệ Key : Fill và Ambient**
   - Hạ `ambient_light_energy` ban ngày **0.42 → 0.22–0.28**, đẩy sun mạnh hơn để Key:Fill ≈ **4:1–6:1**.
   - Bù vùng tối bằng **Multi-Bounce AO** + fill lạnh 7500–9000K, không bù bằng ambient trắng.
   - Mục tiêu: khối mecha đọc rõ, bóng có trọng lượng, không bệt xám.

3. **Emissive budget**
   - Trần emission energy ≤ 4.0 để bloom không nổ.
   - Emissive không thay thế đèn thật ở nơi cần đổ bóng; chỉ dùng cho accent.

3. **Fog & atmosphere**
   - Giữ depth fog 185–1520 m cho gameplay (rẻ, ổn định).
   - Volumetric fog 48³ **chỉ Cinematic** (đã có setting) — gate 30 fps.
   - Thêm **height fog nhẹ** cho megalo city buổi sáng (tăng scale cue).
   - God rays: dùng billboard/light-shaft shader, không volumetric.

4. **Night mode pass**
   - Exposure 1.20, ambient hạ, practical 2200K, accent cyan.
   - Kiểm: không mất chi tiết giáp đen, không tím hóa do AgX + LUT.

5. **Cinematic light rig (per-shot)**
   - Bộ đèn "hero shot": key mạnh + rim 2 bên + practical nền, tách khỏi gameplay rig.
   - Chỉ bật trong chế độ chụp phim, không ảnh hưởng gameplay.

---

## 7. TRỤ CỘT 4 — POST-PROCESS, AA, UPSCALING

| Hạng mục | Quyết định | Ghi chú |
|---|---|---|
| Tonemap | **AgX** (giữ) | Bảo vệ highlight trắng giáp |
| LUT | Kodak 3D (giữ) + LUT riêng day/night | Tránh "trôi" màu |
| Glow | 3 level (giữ), threshold 1.44 | Thêm clamp emission |
| Debanding | Bật | Bắt buộc với sky gradient |
| Film grain | Tùy chọn (F9) | Đã tối ưu 0.85 ms khi tắt |
| MSAA | **2x** gameplay + Điện Ảnh (4x chỉ Cinematic) | 4x tốn bandwidth trên 1650 |
| SMAA (phương án A) | MSAA 2x + SMAA | Giữ cạnh nhưng có thể hơi "mềm" panel line |
| Tắt SMAA (phương án B) | MSAA 2x + Roughness Limiter (Specular AA) + FSR/CAS 0.20 | **Test crop 200% ở Phase 4** — thường sắc hơn trên hard-surface |
| TAA | **Chỉ Cinematic**, bật khi MSAA tắt | Ghosting mecha nhanh — phải test frame-by-frame |
| FSR2 | Siêu Mượt 0.75 / Cân Bằng 0.85 | Test shimmer panel line |
| Sharpening | FSR/CAS **0.18–0.25, đặt sau tonemap** | Không khuếch đại nhiễu SSAO |
| Anisotropic | **16x** (`anisotropic_filtering_level = 4`) | Mặt đường/sàn/giáp nhìn chéo vẫn bén |
| Mipmap bias | **−0.25 … −0.35** (`texture_mipmap_bias`) | Decal/vạch kẻ/panel line sắc, chi phí ~0 |
| Texture streaming | Bật, budget 1.5–2.0 GB | Chống tràn VRAM 4 GB |

**Quyết định cần chốt (ADR):** TAA có được bật mặc định không? Đề xuất: **không** — mecha chuyển động nhanh + TAA trên 1650 tạo ghost rõ. Chỉ bật trong Cinematic với `motion vectors` kiểm tra kỹ. Với AA gameplay, Phase 4 test crop 200%: **(A)** MSAA 2x + SMAA so với **(B)** MSAA 2x + Roughness Limiter + FSR/CAS 0.20 (tắt SMAA) — chọn B nếu sắc cạnh hơn trên panel line mà không răng cưa HUD 3D.

---

## 7.5 BỔ SUNG v1.2 — VI CHI TIẾT, ÁNH SÁNG CÓ CẤU TRÚC & QUANG HỌC

> Tổng cộng thêm: **~1.05–1.45 ms**, **+~50 MB VRAM** — vẫn dư > 4 ms headroom. Phân bổ Phase 2–4 để không chặn Phase 0 baseline.
> Chi tiết công thức/kiến trúc: `docs/GFX_SHADER_ARCHITECTURE.md` mục 2B–4H; thông số: `docs/GFX_CONFIG_GODOT48.md` mục 7.4–7.9.

### A. Vật liệu vi mô (Phase 2) — ~0.35–0.50 ms · +~25 MB VRAM

| # | Kỹ thuật | Áp dụng | Thông số chính | Ghi chú / gate |
|---|---|---|---|---|
| A1 | **POM** (Parallax Occlusion Mapping) | Sàn lưới thép B1, khe gạch đá F1, nứt nhựa đường, hốc tản nhiệt DekaBase | `heightmap_enabled`, `heightmap_deep_parallax = true`, `heightmap_min_layers 8`, `heightmap_max_layers 16`, `heightmap_scale 2–5` | Native trên `BaseMaterial3D`; **không có distance fade** → LOD-swap material thường ngoài **15–20 m**; cần UV1 + tangent; gate: 0 nhấp nháy khi di chuyển, hết sai khác > 15 m |
| A2 | **Roughness Imperfection** (vết lau, vân tay, xước, dầu) | Sàn atrium, kính cabin, tường thép, giáp chrome | Texture 512 tiling; biên độ **±0.08–0.15** vào roughness | `StandardMaterial3D.roughness_texture` **nhân** roughness → bake composite sẵn **hoặc** custom shader; gate: vệt phản chiếu vỡ tự nhiên khi camera dịch chuyển |
| A3 | **Curvature Edge Wear + Anisotropy** | Mép vát DekaBase + 5 xe Deka; thép phay khớp tay/chân | Bake curvature/cavity (Blender) → giảm nhẹ roughness tại mép; `anisotropy_enabled`, `anisotropy 0.6–0.8` (hoặc flowmap) | Curvature **không native** (bake offline); anisotropy cần tangent; gate: vệt specular kéo dẹt đúng chất cơ khí, 0 seam |
| A4 | **Interior Mapping** | Tháp Megalo City quanh Titan | 1 atlas phòng 512–1024; ray-box theo ô cửa sổ, sâu phòng 2–4 m; Fresnel ngoài + sky/probe; **tắt > 150 m** | **Không native** → custom spatial shader; gate: parallax đúng khi camera dịch chuyển, 0 seam, 0 moiré xa |

### B. Ánh sáng có cấu trúc (Phase 3) — ~0.30–0.40 ms · +~15 MB VRAM

| # | Kỹ thuật | Áp dụng | Thông số chính | Ghi chú / gate |
|---|---|---|---|---|
| B1 | **Gobo `light_projector`** | Spot chính HQ + B1 Hangar (khung cửa, lưới thông gió, thanh giằng) | `light_projector` texture đen-trắng; bắt buộc `shadow_enabled = true`; `rendering/textures/light_projectors/filter = 3` | **Native nhưng đi kèm shadow** → **thay** spot key, tối đa **1–2 gobo/zone**; **không** dùng cho AreaLight (dùng `area_texture`) |
| B2 | **Cloud Shadows** | Nắng ngoài trời, Titan, đường phố | Noise world-space trôi chậm chiếu theo hướng nắng; giảm **15–22%** direct sun; không đụng ambient/emissive | **Không native** → custom shader/global uniform; Decal chỉ là fallback xấp xỉ; gate: trôi mượt, không giật theo camera |
| B3 | **Fake Bounce Fill** | Gầm mecha, chân tường HQ, hành lang | 2–3 Omni/Area **shadowless**, energy **0.15–0.30**, bán kính lớn sát sàn/tường; màu ấm (nhựa đường) hoặc màu tường HQ | Nằm trong ngân sách đèn/zone (≤ 10 Area + ≤ 4 practical); gate: mecha không "tách nền", 0 đèn vượt trần |
| B4 | **Decals** | Vệt lốp, dầu loang, nước mưa rỉ chân tường, trầy trước thang máy HQ | `Decal` node: `texture_albedo/normal/orm`, `albedo_mix`, `modulate`, `upper/lower_fade`, `distance_fade`; dầu dùng ORM roughness **0.05–0.15** | Native Forward+; gate: ≤ 24 decal/zone, 0 z-fight, tương phản phản chiếu đọc rõ trên bê tông nhám |

### C. Không khí & quang học máy quay (Phase 4) — ~0.40–0.55 ms · +~10 MB VRAM

| # | Kỹ thuật | Áp dụng | Thông số chính | Ghi chú / gate |
|---|---|---|---|---|
| C1 | **Fake God Rays** | Giếng trời F1/F4, đèn rọi B1 Hangar | Nón/tấm nghiêng additive; mờ theo cạnh (Fresnel) + mờ khi cắt vật thể (`hint_depth_texture`) | Custom shader (Godot 4 không còn `SCREEN_TEXTURE`); ~0.15 ms; gate: 0 lộ cạnh hình học khi đi xuyên qua |
| C2 | **Dust Motes** | HQ/Hangar (bụi mịn), ngoài trời (bụi nắng/sương) | `GPUParticles3D` **250–400 hạt** quad mềm, hộp bám camera | Sáng trong vùng AreaLight: xấp xỉ bằng global uniform 4 đèn gần nhất; gate: ≤ 0.1 ms, 0 hạt xuyên tường |
| C3 | **Heat Haze** | Ống xả 5 xe Deka, họng tản nhiệt DekaBase, nhựa đường trưa | Quad nhỏ, shader đọc `hint_screen_texture` + offset noise; **tắt ngoài 40 m** | < 0.2 ms; gate: 0 artifact với HUD 3D, không áp lên HUD |
| C4 | **Rain Ripples** | Vũng nước đêm/mưa | Normal gợn đồng tâm procedural + 2 lớp cuộn | Nối tiếp Wet Puddle (`GFX_SHADER_ARCHITECTURE.md` §3) |
| C5 | **Sun Mie Halo** | `tokusatsu_sky.gdshader` | Lobe tán xạ Henyey-Greenstein (g ≈ 0.7–0.8) quanh hướng mặt trời, màu ấm | 0 pass thêm; gate: quay ngược sáng có halo mềm, không cháy trắng |
| C6 | **Anamorphic Streak** | Đèn còi S.P.D đỏ/xanh, lõi reactor | Billboard sprite ngang additive gắn emitter | **Không** blur toàn màn hình; gate: 0 streak trên nền sáng khác |
| C7 | **CA + Vignette** | Post cuối, chung nhóm Film (F9) | CA **0.4–0.7 px** chỉ 15% rìa; vignette mềm | Custom canvas post; đặt **dưới** lớp HUD để HUD không bị CA |

**Thứ tự an toàn:** giữ nguyên Phase 0 → Phase 1 → v1.1 như cũ; nhét A vào Phase 2, B vào Phase 3, C vào Phase 4 (thêm deliverable + gate, không đổi mốc baseline).

---

## 8. NGÂN SÁCH HIỆU NĂNG (ms/frame @1080p, GTX 1650)

### 8.1 Gameplay — preset Điện Ảnh (mục tiêu 60 fps)

| Hạng mục | Ngân sách | Ghi chú |
|---|---|---|
| Geometry + material | 6.0 | 550k prim, 700 draw |
| Shadow (2 split + 1 spot) | 1.9 | Sau tối ưu + proxy |
| Contact Shadows (SS) | 0.35 | Native, chỉ sun + 1 spot |
| SSAO + Multi-Bounce AO | 0.5 | half res, radius theo zone |
| AreaLight cluster | 0.2 | ≤ 10 area light |
| Reflection probe | 0.2 | UPDATE_ONCE |
| Fog depth | 0.3 | |
| Glow | 0.5 | 3 level |
| Post/tonemap/LUT | 0.4 | Sharpening sau tonemap |
| Texture streaming | 0.1 | Budget 1.5–2.0 GB |
| UI/2D | 0.6 | |
| **v1.1 subtotal** | **11.05** | headroom ~5.5 ms (chưa tính v1.2) |
| v1.2 A+B+C (§7.5) | **+1.05–1.45** | POM/imperfection/interior + gobo/cloud/bounce/decals + rays/dust/haze/optics |
| **Tổng v1.2** | **12.1–12.5** | **headroom ~4.1–4.5 ms** |

### 8.2 Cinematic — 30 fps (mục tiêu)

| Hạng mục | Ngân sách |
|---|---|
| Gameplay base (v1.2) | 12.1–12.5 |
| Planar reflection (0.35–0.40×, mỗi frame) | 1.2 |
| SSR | 2.5 |
| Volumetric fog | 1.5 |
| TAA | 0.8 |
| **Tổng** | **18.1–18.5 ms → ~54 fps** (dư cho 30 fps) |

> Ngân sách là **mục tiêu để đo**, không phải số liệu đã đạt. Phase 0 sẽ thay bằng số thực.

---

## 9. LỘ TRÌNH 5 PHASE (5 tuần)

### Phase 0 — Baseline & Instrumentation (2 ngày)

| Việc | Deliverable |
|---|---|
| Khóa build hash, chốt 8 camera chuẩn (5 hub + 3 HQ) | `renders/gfx_audit/pass0/` |
| Chốt giờ/ánh sáng cố định cho từng ảnh | bảng shot list |
| Chạy bench 3 lần, lấy trung vị | `work/gfx_pass0_bench.json` |
| Đo VRAM đỉnh + draw calls + primitives | bảng baseline |
| Đo histogram luminance 8 ảnh | `work/gfx_pass0_hist.json` |

**Gate G0:** có baseline đầy đủ, tái lập được trong 1 lệnh.

> **Trạng thái Phase 0 (2026-12-19):** baseline kỹ thuật đã chạy xong — build hash `5322930b…`, 8 ảnh `renders/gfx_audit/pass0/`, `work/gfx_pass0_bench.json` (trung vị 3 lần), `work/gfx_pass0_hist.json`; tái lập bằng `python3 tools/run_gfx_pass0.py`. Lúc đo có tiến trình khác chạy đồng thời nên số hiệu năng cần chạy lại khi máy rảnh trước khi chốt acceptance. Chi tiết: `docs/GFX_PASS0_BASELINE.md`.

### Phase 1 — Shadow Architecture (Tuần 1)

| Việc | Deliverable |
|---|---|
| Chỉnh CSM split 0.07–0.10 + distance 240 m | preset matrix cập nhật |
| Shadow proxy titan + `shadow_caster_mask` | mesh + rule |
| Static shadow pruning theo distance | danh sách tier |
| Bật Contact Shadows native + `surface_thickness` + `shadow_length` | ảnh before/after |
| Bật Multi-Bounce AO + giảm `ssao_intensity` | ảnh khe giáp |
| Tách SSAO radius theo zone + blob chân | ảnh + số |
| Audit bias 6 hướng nắng | báo cáo bias |

**Gate G1:** 0 acne/peter-panning; shadow pass −20%; titan đọc bóng ở 300 m; hero có contact shadow cả khi SSAO tắt.

### Phase 2 — Reflection System (Tuần 2)

| Việc | Deliverable |
|---|---|
| Nâng `reflection_size = 256` toàn cục (8 slot ≈ 32 MiB) + reload test | atlas budget + ảnh before/after |
| Audit box bounds + `origin_offset` + `blend_distance` 6 phòng | ảnh + số |
| Dirty-flag rebake + prebake | spike ≤ 4 ms |
| Planar reflection 0.35–0.40× mỗi frame + cull mask | demo 10 s + ms |
| SSR cinematic profile | ảnh + số |
| Clearcoat 2 lớp cho giáp mecha/5 xe | ảnh crop + preset |
| Wet puddle + anisotropic streak + Fresnel kính | ảnh crop |
| **v1.2 A1** POM sàn lưới B1 / gạch F1 / nứt đường (+ LOD swap > 15–20 m) | ảnh crop + ms |
| **v1.2 A2** Roughness Imperfection 512 (±0.08–0.15) | ảnh crop di chuyển |
| **v1.2 A3** Curvature edge wear bake + anisotropy thép phay | ảnh crop mép giáp |
| **v1.2 A4** Interior Mapping tháp Megalo (tắt > 150 m) | ảnh + ms |

**Gate G2:** 3 bề mặt hero đọc reflection (256px); 0 NaN/bloom nổ; spike ≤ 4 ms; planar 0 trễ khi xoay camera; POM 0 nhấp nháy; interior mapping 0 seam; tổng VRAM ≤ baseline + 60 MB.

### Phase 3 — Lighting Grammar & GI (Tuần 3)

| Việc | Deliverable |
|---|---|
| Đổi dãy đèn trần sang AreaLight3D (38 omni → ≤ 10 Area + 4 practical) | bảng zone → đèn |
| Hạ ambient 0.42 → 0.22–0.28, Key:Fill 4:1–6:1 | ảnh before/after |
| Exposure ladder + khóa auto exposure | bảng 5 zone |
| Directional LightmapGI + `specular_intensity` 0.5–0.8 (HQ interior) | báo cáo quyết định |
| Night mode pass | ảnh night |
| Cinematic light rig | ảnh hero shot |
| **v1.2 B1** Gobo `light_projector` cho 1–2 spot key HQ/B1 (có shadow) | ảnh pattern + số shadow |
| **v1.2 B2** Cloud shadows world-space (giảm 15–22% direct sun) | ảnh + ms |
| **v1.2 B3** Fake bounce fill 2–3 đèn shadowless per zone | ảnh mecha đứng cạnh tường |
| **v1.2 B4** Decal: vệt lốp/dầu/nước rỉ/trầy (≤ 24/zone) | ảnh + số decal |

**Gate G3:** histogram trong dải; 0 cảnh cháy; nhất quán 5 tầng; ≤ 10 area light + 4 practical/zone; gobo không vượt ngân sách spot shadow; cloud shadows 0 giật; decal 0 z-fight.

### Phase 4 — Post, AA, Upscaling, Streaming, Preset Matrix (Tuần 4)

| Việc | Deliverable |
|---|---|
| Chốt TAA on/off (ADR) + MSAA 2x/4x | quyết định + bằng chứng ghost |
| **v1.2 AA A/B**: MSAA 2x+SMAA vs MSAA 2x+tắt SMAA+Roughness Limiter+sharpen 0.20 (crop 200%) | ảnh crop + quyết định |
| Bật anisotropic 16x + mipmap bias −0.25…−0.35 | ảnh crop chéo góc |
| Sharpening FSR 0.18–0.25 sau tonemap | ảnh crop |
| FSR2 0.75/0.85 test shimmer | ảnh crop |
| Glow/emission clamp | ảnh |
| Texture streaming (`enabled`, budget 1.5–2.0 GB) + importer Streamed | số VRAM + hitch |
| **v1.2 C1** Fake god rays giếng trời F1/F4 + đèn rọi B1 | ảnh + ms |
| **v1.2 C2** Dust motes 250–400 hạt GPUParticles3D | ảnh + ms |
| **v1.2 C3** Heat haze ống xả/tản nhiệt (tắt > 40 m) | ảnh + ms |
| **v1.2 C4** Rain ripples đêm/mưa + **C5** Sun Mie halo | ảnh |
| **v1.2 C6** Anamorphic streak đèn còi/reactor; **C7** CA 0.4–0.7 px + vignette (nhóm Film) | ảnh + toggle F9 |
| Preset matrix 4 mức (Siêu Mượt/Cân Bằng/Điện Ảnh/Cinematic) | bảng thông số |
| Đo lại toàn bộ 8 ảnh + bench | `work/gfx_pass4_*` |

**Gate G4:** p96 ≤ 16.6 ms; VRAM ≤ 3.4 GB; 4 preset chạy đúng mô tả; 0 hitch streaming > 4 ms; AA chọn xong có bằng chứng crop; nhóm quang học bật/tắt được bằng 1 toggle.

### Phase 5 — Cinematic Mode & Báo cáo (Tuần 5)

| Việc | Deliverable |
|---|---|
| Ghép Cinematic Mode (planar + SSR + volumetric + TAA) | demo 30 s |
| Chụp bộ ảnh trailer (6–8 shot) | `renders/gfx_audit/final/` |
| Báo cáo tổng kết + before/after | tài liệu báo cáo |
| Hướng dẫn vận hành preset | 1 trang |

**Gate G5:** Cinematic ≥ 30 fps ổn định; báo cáo đầy đủ; không regression gameplay.

---

## 10. PHƯƠNG PHÁP ĐO & QA (math-first, theo Stage 4 `AGENTS.md`)

### 10.1 Protocol chụp ảnh

- **Cố định:** build hash, độ phân giải 1920×1080, preset, giờ trong game, vị trí camera, FOV.
- **Đặt tên:** `gfx_<pass>_<scene>_<preset>_<before|after>.png`.
- **Lưu:** `renders/gfx_audit/pass<N>/`.
- **8 shot chuẩn:** hub day, hub dusk, hub night, HQ F1, HQ F4, cockpit, B1 hangar, titan vs hero.

### 10.2 Kiểm tra số học trước khi nhìn ảnh

| Kiểm tra | Ngưỡng | Công cụ |
|---|---|---|
| Pixel diff vùng không chủ đích | ΔE ≤ 3 | script so ảnh |
| Histogram luminance | trong dải ±8% | script |
| Edge continuity của bóng | 0 đứt gãy > 2 px | Canny + đếm |
| HDR clamp (NaN/INF) | 0 pixel | kiểm tra buffer |
| Reflection energy ratio | 0.85–1.15 so kỳ vọng | đo vùng |
| Draw call / primitive / VRAM | theo KPI | `RenderingServer` |

### 10.3 Quy tắc "không tuyên bố SHIP"

Theo `AGENTS.md` Stage 4: **không** tuyên bố đạt nếu còn hotspot hình ảnh mức HIGH/MED hoặc vượt ngân sách. Mọi kết luận phải kèm ảnh + số.

### 10.4 QA tài sản (không đổi)

Mọi asset mới đưa vào pass ánh sáng vẫn phải qua Stage 4/5 của pipeline `neural-cad-3d` (spatial oracle + BVH + GLB verify) **trước** khi được đánh giá ánh sáng — tránh tối ưu ánh sáng trên mesh lỗi.

---

## 11. KHUNG BÁO CÁO (mẫu báo cáo gửi đi)

### 11.1 Cấu trúc báo cáo (tối đa 12 trang)

1. **Tóm tắt điều hành** — 5 dòng: đã làm gì, số liệu chính, quyết định cần duyệt.
2. **Phạm vi & mục tiêu** — phase nào, KPI nào.
3. **Baseline vs hiện tại** — bảng 6 chỉ số (p96, p99, VRAM, draw, prim, hitch).
4. **Thay đổi theo trụ cột** — shadow / reflection / lighting / post, mỗi mục 3–5 gạch đầu dòng.
5. **Bằng chứng** — 8 cặp ảnh before/after + 2 ảnh crop chi tiết.
6. **Ngân sách vs thực đo** — bảng ms từng pass.
7. **Rủi ro & hành động** — bảng rủi ro → giảm thiểu → owner.
8. **Quyết định cần duyệt (ADR)** — 1–3 mục, mỗi mục 2 lựa chọn + khuyến nghị.
9. **Kế hoạch phase kế** — 5 dòng.
10. **Phụ lục** — preset matrix, danh sách file thay đổi, shot list.

### 11.2 Nhịp báo cáo

| Thời điểm | Nội dung | Người nhận |
|---|---|---|
| Thứ 6 hàng tuần | Báo cáo phase (theo mẫu trên) | Tech lead + Art lead |
| Cuối phase | Gate review 30 phút + demo 5 phút | Cả team |
| Kết thúc Phase 5 | Báo cáo tổng kết + gallery | Toàn bộ stakeholder |

### 11.3 Bảng KPI mẫu (điền số thực)

| KPI | Baseline | Mục tiêu | Thực đo | Đạt? |
|---|---|---|---|---|
| p96 frame time | ? | ≤ 16.6 ms | | |
| VRAM đỉnh | ? | ≤ 3.4 GB | | |
| Draw calls | ? | ≤ 700 | | |
| Shadow pass | ? | −20% | | |
| Probe spike | ? | ≤ 4 ms | | |
| Ảnh đạt rubric | ? | 8/8 | | |

---

## 12. RỦI RO & GIẢM THIỂU

| # | Rủi ro | Xác suất | Tác động | Giảm thiểu |
|---|---|---|---|---|
| R1 | Tràn VRAM 4 GB khi thêm probe 256 + lightmap | Trung bình | Cao | Texture streaming budget 1.5–2.0 GB + importer Streamed; gate VRAM mỗi phase |
| R2 | TAA ghosting mecha chuyển động nhanh | Cao | Trung bình | Chỉ Cinematic, bật khi MSAA tắt; test frame-by-frame 120 fps |
| R3 | FSR shimmer trên panel line mỏng | Trung bình | Trung bình | Test crop, sharpening sau tonemap, scale ≥ 0.85 khi gameplay |
| R4 | Probe rebake hitch khi chuyển tầng | Trung bình | Cao | Prebake + cross-fade + dirty flag |
| R5 | Lightmap bake lâu/khó iterate hình học procedural | Cao | Trung bình | Chỉ bake HQ tĩnh; city dùng probe |
| R6 | AgX + LUT + film grain chồng → mất chi tiết tối | Trung bình | Trung bình | Histogram gate, giảm grain, LUT riêng night |
| R7 | Shadow acne khi nới distance | Trung bình | Trung bình | Audit bias 6 hướng, proxy mesh, để Contact Shadows lo khoảng gần |
| R8 | Scope creep "AAA" | Cao | Cao | Khóa KPI, mọi yêu cầu mới vào backlog phase sau |
| R9 | Không có lighting artist chuyên trách | Trung bình | Cao | Light rig prefab theo zone + rubric ảnh |
| R10 | Regression gameplay vì cinematic settings | Trung bình | Cao | Tách tuyệt đối 2 profile, test tự động mỗi phase |
| R11 | AreaLight3D còn mới, ít tài liệu/bug ẩn (LTC atlas, cluster) | Trung bình | Trung bình | Thử 1 phòng trước (F1 atrium), đo ms + ảnh; rollback về omni nếu lỗi |
| R12 | Contact Shadows gây halo/quầng ở vật mỏng, ngưỡng `surface_thickness` nhạy | Trung bình | Trung bình | Test 6 ngưỡng 0.01–0.05, chỉ bật sun + 1 spot, tắt theo preset yếu |
| R13 | Mipmap bias âm gây lấp lánh ở texture có mip bẩn / alpha test | Thấp | Trung bình | Chỉ áp global −0.25; kiểm alpha foliage/lưới; override về 0 nếu nhiễu |
| R14 | POM không có distance fade native → nhấp nháy/moiré ở xa | Trung bình | Trung bình | LOD-swap material thường ngoài 15–20 m; chỉ dùng trên bề mặt nhìn xiên; test video di chuyển |
| R15 | Gobo `light_projector` đòi hỏi shadow ON → đội ngân sách shadow | Cao | Trung bình | Chỉ 1–2 spot gobo/zone, **thay** spot key; đo lại shadow pass; AreaLight dùng `area_texture` |
| R16 | Decal nhiều gây overdraw/cluster cost; z-fight | Trung bình | Thấp | ≤ 24 decal/zone, `distance_fade`, không chồng sát mặt phẳng |
| R17 | Heat haze/refraction đọc `hint_screen_texture` gây artifact thứ tự trong suốt | Trung bình | Trung bình | Chỉ quad nhỏ, render sau opaque, tắt > 40 m, không phủ HUD; test với kính/beam |
| R18 | `reflection_size` không đổi runtime → kỳ vọng "128 cho preset yếu" không thực hiện được | Chắc chắn | Thấp | Dùng 256 toàn cục (~32 MiB); nếu cần tiết kiệm thì giảm `reflection_count` |
| R19 | Interior mapping: seam giữa ô cửa, moiré ở xa, truy vấn atlas | Trung bình | Trung bình | Atlas 512–1024, tắt > 150 m fallback phẳng; audit cửa sổ bằng ảnh 0.5 m và 80 m |
| R20 | Gói quang học (CA/vignette/grain + rays + dust + haze) cộng dồn vượt 1.5 ms | Trung bình | Trung bình | Gom 1 toggle "Film/Quang học"; đo từng món; cắt món đắt nhất trước |

---

## 13. DEFINITION OF DONE (checklist nghiệm thu tổng)

- [ ] Baseline + 8 ảnh chuẩn tái lập được bằng 1 lệnh.
- [ ] p96 ≤ 16.6 ms @1080p preset Điện Ảnh trên GTX 1650.
- [ ] VRAM đỉnh ≤ 3.4 GB, không OOM trong 30 phút chơi liên tục.
- [ ] 0 acne / 0 peter-panning / 0 NaN / 0 bloom nổ trên 8 ảnh.
- [ ] Hero luôn có contact shadow ở cả 4 preset.
- [ ] Contact Shadows native bật cho sun + 1 spot key; 0 halo/quầng trên 8 ảnh.
- [ ] Multi-Bounce AO bật; khe giáp giữ màu phản xạ (không xám bệt).
- [ ] Dãy đèn trần HQ dùng AreaLight3D ≤ 10 + ≤ 4 practical; vệt phản chiếu dài trên sàn đọc được.
- [ ] Directional LightmapGI + `specular_intensity` 0.5–0.8 cho HQ interior (nếu qua gate bake).
- [ ] Texture streaming bật (budget ≤ 2.0 GB), 0 hitch > 4 ms.
- [ ] Anisotropic 16x + mipmap bias âm + sharpening đặt sau tonemap.
- [ ] **v1.2** reflection atlas 256 toàn cục (8 slot, ≈32 MiB) hoạt động sau reload, ảnh hưởng toàn bộ HQ.
- [ ] **v1.2** POM sàn lưới B1/gạch F1/nứt đường: 0 nhấp nháy, LOD swap > 15–20 m; Roughness Imperfection + curvature edge wear + anisotropy thép phay; Interior Mapping 0 seam, tắt > 150 m.
- [ ] **v1.2** Gobo 1–2 spot/zone không vượt ngân sách shadow; cloud shadows 15–22% không giật; bounce fill 2–3 đèn/zone; decals ≤ 24/zone, 0 z-fight.
- [ ] **v1.2** Fake god rays + dust motes + heat haze + rain ripples + Sun Mie halo + anamorphic streak + CA/vignette gộp 1 toggle phim, tổng ≤ 1.45 ms.
- [ ] **v1.2** AA A/B (MSAA 2x+SMAA vs MSAA 2x+tắt SMAA+roughness limiter+sharpen 0.20) có ảnh crop 200% và quyết định.
- [ ] Titan 88 m đọc được bóng + scale ở 300 m.
- [ ] 3 bề mặt hero có reflection đọc được.
- [ ] Cinematic Mode ≥ 30 fps ổn định, tắt được ngay trong menu.
- [ ] Preset matrix 4 mức hoạt động đúng mô tả, có tooltip giải thích.
- [ ] Báo cáo tổng kết + gallery before/after đã giao.

---

## PHỤ LỤC A — PRESET MATRIX ĐỀ XUẤT

| Thông số | Siêu Mượt | Cân Bằng | Điện Ảnh | Cinematic |
|---|---|---|---|---|
| Render scale | 0.75 (FSR) | 0.85 (FSR) | 1.0 | 1.0 |
| MSAA | Tắt | 2x | 2x | Tắt (dùng TAA) |
| SMAA / FXAA | FXAA | SMAA | **A: SMAA · B: tắt SMAA** (test crop) | SMAA |
| TAA | Tắt | Tắt | Tắt | Bật (test ghost) |
| Aniso / mip bias | 4x / 0 | 8x / −0.15 | 16x / −0.25 | 16x / −0.25 |
| Sharpening sau tonemap | 0.20 | 0.22 | 0.22 (B: 0.20) | 0.20 |
| POM | Tắt | Gần ≤ 12 m | Gần ≤ 18 m | Gần ≤ 20 m |
| Roughness imperfection / curvature | Tắt | Tắt | Bật | Bật |
| Interior Mapping | Tắt (> 150 m phẳng) | Bật (tắt > 150 m) | Bật | Bật |
| Gobo / cloud / bounce / decals | Tắt | Gobo 1 + bounce | Gobo 1–2 + cloud + bounce + decals | Đầy đủ |
| God rays / dust / haze / optics | Tắt | Tắt | Dust nhẹ + gobo | Đầy đủ (nhóm Film) |
| CSM | 1 split / 160 m | 2 split / 220 m | 2 split / 240 m | 2 split / 240 m |
| Shadow size | 1024 | 2048 | 2048 | 2048 |
| Spot shadow | Tắt | 512 | 1024 | 1024 |
| Contact Shadows | Tắt (+blob) | Bật (sun) | Bật (sun + spot) | Bật (sun + spot) |
| SSAO | Tắt (+blob) | 1 pass + MB-AO | 1 pass + MB-AO | 1 pass + MB-AO |
| Probe | **8 slot × 256px toàn cục (≈32 MiB)** — không đổi theo preset vì atlas tạo lúc khởi tạo; active probe theo zone như cũ |
| Planar | Tắt | Tắt | Tùy chọn (≤ 1.2 ms) | 2 bề mặt (0.35×) |
| SSR | Tắt | Tắt | Tắt | 24 step |
| Volumetric fog | Tắt | Tắt | Tắt | 48³ |
| Glow | 1 level | 2 level | 3 level | 3 level |
| Film grain | Tắt | Tùy chọn | Tùy chọn | Bật |
| Texture streaming | Bật | Bật | Bật | Bật |
| FPS mục tiêu | 90+ | 75+ | 60 | 30 |

---

## PHỤ LỤC B — HỆ THỐNG/FILE LIÊN QUAN

| Khu vực | File |
|---|---|
| Cấu hình renderer | `project.godot` |
| Environment / sky / fog / glow | `scripts/gameplay/spd_hub_world.gd` |
| Shadow runtime + culling | `scripts/gameplay/spd_hub_world.gd` (nhánh `_indoor_requested`, `enclosed`) |
| Probe nội thất | `scripts/gameplay/hq_walkable_interior.gd` |
| Preset & settings | `scripts/gameplay/spd_settings_manager.gd`, `spd_settings_modal.gd` |
| Bench | `tools/bench_deep_perf_pass8.gd`, `bench_frame_by_frame_120fps.gd`, `bench_hq_interior_perf.gd` |
| Sky shader | `shaders/tokusatsu_sky.gdshader` |
| Nước / đường / kính | `shaders/megalo_water.gdshader`, `tokusatsu_asphalt_scuff.gdshader`, `spd_architectural_glass.gdshader` |
| Ảnh QA | `renders/final_godot_qa/`, `docs/showcase/` |
| Số liệu bench cũ | `work/pass8_bench_*.json` |

---

## PHỤ LỤC D — TÀI LIỆU TRIỂN KHAI KÈM THEO (v1.2)

| Tài liệu | Nội dung |
|---|---|
| `docs/GFX_CONFIG_GODOT48.md` | Bảng thông số cấu hình chi tiết đã đối chiếu với `godot --doctool` 4.8: ProjectSettings, Environment, đèn, probe, LightmapGI, BaseMaterial3D (POM, anisotropy, coat), texture streaming, Decal, projector, import texture, Viewport, preset |
| `docs/GFX_SHADER_ARCHITECTURE.md` | Kiến trúc shader: Planar Reflection, Detail Layer + triplanar, Wet Puddle, kính Fresnel, **Interior Mapping, Cloud Shadows, Fake God Rays, Dust Motes, Heat Haze, Rain Ripples, Sun Mie, Anamorphic Streak, CA/Vignette**, thứ tự pass và test QA |
| `docs/GFX_PASS0_BASELINE.md` | Báo cáo baseline Phase 0: build hash, 8 ảnh chuẩn, bench trung vị 3 lần, histogram luminance, caveat tranh chấp tài nguyên |

> Hai tài liệu trên là **đặc tả thiết kế** (tham số, công thức, sơ đồ pass) — chưa chứa mã shader triển khai; việc viết code thuộc Phase 1–4 khi có gate baseline.

---

## PHỤ LỤC C — SHOT LIST 8 ẢNH CHUẨN

| # | Shot | Mục đích kiểm |
|---|---|---|
| 1 | Hub — trưa, 3/4 hero | Key/fill, contact shadow, reflection giáp |
| 2 | Hub — hoàng hôn | Rim light, màu ấm, bóng dài |
| 3 | Hub — đêm | Exposure ladder, practical, accent |
| 4 | HQ F1 atrium | Probe 256, sàn bóng, lightmap |
| 5 | HQ F4 atrium | Sky IBL blend, kính |
| 6 | Cockpit | Studio rig, HUD readability |
| 7 | B1 hangar | Chống NaN, probe skip, 5 xe |
| 8 | Titan 88 m vs hero | Scale cue, shadow proxy, haze |

---

*Tài liệu này là kế hoạch và khung báo cáo. Không bao gồm code; mọi thay đổi kỹ thuật sẽ được triển khai theo từng phase với gate số học tương ứng.*
