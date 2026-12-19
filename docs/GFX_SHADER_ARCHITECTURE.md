# KIẾN TRÚC SHADER & RENDER-PASS — PLANAR REFLECTION · DETAIL LAYER · WET PUDDLE · GLASS FRESNEL

| | |
|---|---|
| **Kèm theo** | `docs/KE_HOACH_TOI_UU_DO_HOA_ANH_SANG_3A.md` v1.2 · `docs/GFX_CONFIG_GODOT48.md` |
| **Engine** | Godot 4.8 Forward+ (renderer forward_plus) — đối chiếu `--doctool` của binary dự án |
| **Tính chất** | Đặc tả thiết kế: sơ đồ pass, công thức, tham số, rubric QA. **Chưa chứa code triển khai** |
| **v1.2 bổ sung** | Interior Mapping (§2B) · POM/Roughness Imperfection/Curvature/Anisotropy (§2C) · Cloud Shadows & Fake Bounce (§3B) · God Rays / Dust / Heat Haze / Rain Ripples / Sun Mie / Anamorphic / CA+Vignette (§4B) |

---

## 0. THỨ TỰ PASS MỤC TIÊU (tổng quan)

```
┌─ 3D OPAQUE (Forward+ clustered, depth prepass kèm streaming/texture_mipmap_bias) ─────────────┐
│  material: Standard/ORM + Clearcoat + AO map + Detail (native hoặc triplanar custom)          │
│            + POM heightmap (LOD-swap > 15–20 m) + Roughness Imperfection + Anisotropy         │
│            + Interior Mapping facade (tắt > 150 m) + Cloud Shadows trong shader ngoài trời    │
└───────────────────────────────────────────────────────────────────────────────────────────────┘
        │
        ├─► SHADOW PASS: CSM 2 split + 1 spot shadow (proxy titan + shadow_caster_mask; gobo 1–2 spot/zone)
        │
        ├─► CONTACT SHADOWS (native screen-space, sun + spot key)
        │
        ├─► SSAO + MULTI-BOUNCE AO (half-res, radius theo zone)
        │
        ├─► REFLECTIONS
        │      ├─ ReflectionProbe (UPDATE_ONCE, box projection, atlas 256 toàn cục) [mọi preset]
        │      ├─ Planar Reflection SubViewport 0.35–0.40x               [Điện Ảnh tùy chọn / Cinematic]
        │      └─ SSR 24 step (chỉ Cinematic)
        │
        ├─► TRANSPARENT (kính Fresnel IOR 1.5, VFX additive)
        ├─► FAKE GOD RAYS (additive, depth fade, 2–3 shaft) · DUST MOTES (250–400 hạt) · HEAT HAZE (quad nhỏ)
        ├─► FOG depth (luôn)  ·  Volumetric Fog 48³ (chỉ Cinematic)  ·  Glow 3 level  ·  Sun Mie halo (sky)
        ├─► TONEMAP AgX + LUT 3D Kodak + adjustment
        ├─► SHARPEN (CAS/FSR sharpness 0.18–0.25) — SAU tonemap, TRƯỚC HUD 2D
        ├─► POST FILM (canvas_item dưới HUD): CA 0.4–0.7 px rìa + Vignette (chung toggle F9 với grain)
        └─► HUD / CanvasLayer (không bị sharpen/CA/vignette)
```

**Nguyên tắc:** mọi thứ đắt tiền (planar, SSR, volumetric, TAA) nằm sau cờ Cinematic; gameplay chỉ thêm thứ rẻ và ổn định. Nhóm "Film/Quang học" (grain + CA + vignette) gộp 1 toggle F9, mặc định tắt.

---

## 1. PLANAR REFLECTION

### 1.1 Mục tiêu & phạm vi

| Hạng mục | Quyết định |
|---|---|
| Bề mặt áp dụng | **Chỉ 2**: sàn atrium F1 (đá bóng) và mặt nước `megalo_water` |
| Chế độ | Tùy chọn ở **Điện Ảnh**, bắt buộc ở **Cinematic**; tắt ở Siêu Mượt/Cân Bằng |
| Độ phân giải | **0.35–0.40×** độ phân giải cửa sổ (1080p → 378–432p) |
| Tần suất | **Mỗi frame** (sửa phản biện v1.0: cách frame gây trễ hình khi xoay camera) |
| Ngân sách | **0.9–1.2 ms** tổng (render + resolve) trên GTX 1650 |
| Fallback | FPS < 45 trong 1 s → tự tắt, dùng probe + cubemap |

### 1.2 Thành phần

| Thành phần | Vai trò |
|---|---|
| `PlanarReflectionRig` (Node3D) | Gắn dưới bề mặt; giữ tham chiếu bề mặt, plane height `h`, danh sách layer cull, SubViewport |
| `PlanarReflectionCamera` (Camera3D) | Camera ảo trong SubViewport, ma trận gương, near-plane oblique |
| SubViewport | Render 3D chỉ cho reflection, `own_world_3d = false` (dùng chung World3D + cull mask), tắt MSAA/TAA/glow/fog |
| Resolve material | Shader nhận reflection RT + roughness + normal + Fresnel + mask vũng, trộn với probe |
| Bộ điều khiển | Bật/tắt theo khoảng cách tới bề mặt, theo preset (Cinematic/Điện Ảnh), theo FPS guard |

### 1.3 Toán học camera gương (mặt phẳng ngang y = h)

- Pháp tuyến `n = (0, 1, 0)` (hoặc `up` của bề mặt nếu dốc), điểm `p0 = (0, h, 0)`.
- Phản chiếu vị trí camera chính `P` qua mặt phẳng:
  `P' = P − 2 · (n · (P − p0)) · n`
- Phản chiếu hướng nhìn `d` và vector lên `u`: lật thành phần pháp tuyến:
  `d' = d − 2 (n · d) n`, `u' = u − 2 (n · u) n`
- Camera ảo có đúng cùng FOV, near, far, aspect với camera chính (để chiếu lại bằng UV màn hình).
- **Ma trận phản chiếu** để đưa điểm thế giới sang ảnh gương:
  `R = I − 2 n nᵀ`, tịnh tiến `t = 2 (n · p0) n`; điểm `x' = R x + t`.
- **Clip nghiêng (oblique near-plane):** đặt near plane trùng mặt phẳng gương để không vẽ gì nằm dưới sàn. Dùng phép hiệu chỉnh projection ma trận của Lengyel: thay hàng 3 của ma trận `P` bằng vector mặt phẳng clip `c` tính từ `P · (R x + t)` sao cho `clip.z ≈ 0` tại mặt phẳng. Kết quả: mọi tam giác dưới sàn bị cắt bởi near plane thay vì lộn ngược.
- **Chiếu ngược để lấy UV:** resolve dùng UV màn hình hiện tại `uv` của fragment nhận phản chiếu — vì camera ảo cùng projection với camera chính, một điểm trên sàn ở UV `uv` phản chiếu đúng nội dung đã render tại `uv` (chỉ khác là cảnh nhìn từ phía dưới lên). Không cần ma trận chiếu lại phức tạp; có thể lệch nhẹ do clip nghiêng → bù bằng nhân ma trận `mirror_viewproj⁻¹` nếu cần chính xác tuyệt đối.

### 1.4 Cull mask SubViewport (bắt buộc — quyết định ngân sách)

| Layer | Đưa vào planar? | Ghi chú |
|---|---|---|
| Tường lớn, trần, dầm, cột | ✅ | silhouette chính |
| Dải AreaLight/emissive, biển sáng | ✅ | vệt sáng "đắt tiền" |
| Nhân vật, mecha, titan | ✅ | phản chiếu bóng người |
| Sàn nhận phản chiếu | ❌ | tránh tự phản chiếu |
| Props nhỏ (< 0.5 m), rác cảnh | ❌ | cắt |
| VFX additive, particle, beam | ❌ | tránh double |
| Decal, dây, ống nhỏ | ❌ | cắt |
| Sky | ✅ (nếu thấy qua cửa) | nếu không có sky trong phòng kín → tắt |

**Tắt trong SubViewport:** MSAA, TAA, glow, fog depth (để nền đen/không), SSAO (không chạy render pass 2D), volumetric. Shadow atlas của SubViewport vẫn được render lại theo cull mask đã lọc — kiểm tra ms thực tế; nếu > 0.4 ms thì giảm casters xuống tường/nhân vật chính.

### 1.5 Resolve shader — đầu vào & công thức

**Đầu vào:**
| Uniform | Kiểu | Ý nghĩa |
|---|---|---|
| `reflection_tex` | sampler2D | color của SubViewport (đã tonemap? **Không** — giữ linear; xem lưu ý) |
| `reflection_depth` | sampler2D (optional) | fade theo độ sâu |
| `roughness_tex` / `roughness` | sampler/float | độ nhám bề mặt nhận |
| `normal_tex` | sampler | nhiễu sóng/đá |
| `puddle_mask` | sampler/float | mask vũng nước (0–1) |
| `planar_strength` | 0–1 | fade khi camera xa/ở rìa |
| `probe_fallback` | samplerCubemap | dùng khi tắt planar / roughness cao |
| `edge_fade` | float | chiều rộng feather ở rìa bề mặt (m) |

**Lưu ý màu:** Godot tonemap chỉ áp lên viewport chính. Nếu SubViewport xuất linear HDR (khuyến nghị: `hdr_2d` hoặc render linear, resolve trước tonemap hoặc chấp nhận LDR cho reflection vì reflection vốn nhạt), cần chốt một trong hai:
- **Phương án A (khuyến nghị, rẻ):** SubViewport render LDR đã tonemap (dùng chung tone mapper của viewport? Godot áp tonemap ở mức viewport, SubViewport có environment riêng nếu `own_world_3d=false` vẫn dùng chung Environment của World3D → được tonemap cùng). Resolve nhân `reflection_tex` vào sau tonemap? Không — material nhận sáng nằm trong pass tonemap. Chấp nhận: reflection LDR hòa với probe (cũng LDR sau tonemap của probe capture) → **nhất quán**, chi phí thấp.
- **Phương án B:** resolve trong môi trường linear HDR trước tonemap — phức tạp hơn, chỉ làm nếu ảnh bị lệch sáng.

**Công thức trộn:**

1. Fresnel Schlick cho bề mặt nhận:
   `F = F0 + (1 − F0) · (1 − cosθ)^5`, với `F0 = 0.04` (nước/đá bóng) hoặc `F0` của material gốc; `cosθ = n·v`.
2. Lọc theo roughness: chọn mip `m = roughness^p · max_mip` (p ≈ 1.5–2) trên reflection RT (tạo 3–4 mip khi resolve). Bề mặt rất nhám → chuyển hoàn toàn sang probe.
3. Hệ số trộn planar:
   `w_planar = smoothstep(0.55, 0.20, roughness) · planar_strength · edge_fade · puddle_boost`
   - sàn đá đánh bóng `roughness 0.10–0.18` → `w ≈ 0.9`
   - vũng nước `roughness 0.06` → `w = 1.0`
   - bê tông `roughness 0.7` → `w = 0`
4. Màu phản chiếu cuối:
   `refl = lerp(sample_probe(probe_fallback), sample_planar(mip), w_planar)`
   `specular += refl · F · ao_spec · light_specular_mask`
5. Feather rìa: dùng `edge_fade` (0.3–0.8 m) dựa trên khoảng cách tới biên bề mặt hoặc mask; tránh reflection "tràn" ra ngoài sàn.

### 1.6 Vận hành & chống lỗi

| Tình huống | Xử lý |
|---|---|
| Camera xoay nhanh | Cập nhật **mỗi frame**; không cách frame |
| Camera đi ra xa bề mặt (> 30 m) | `planar_strength` fade → tắt SubViewport (`update_mode` disabled) |
| Vào phòng khác (F2–F5, B1) | Chỉ rig của bề mặt hiện tại active; các rig khác tắt |
| FPS < 45 trong 1 s | Tắt planar, fallback probe; bật lại khi FPS > 55 trong 3 s |
| Puddle có sẵn trong mask | Bề mặt khô `w` thấp, vũng `w` cao → chỉ vũng "gương" mạnh |
| Dưới sàn có geometry (hầm, móng) | Oblique clip near-plane loại bỏ |
| Water surface có cuộn sóng | Normal map của `megalo_water` cộng thêm vào phép lọc mip; không sample theo chiều dọc |

### 1.7 QA planar

| Kiểm tra | Ngưỡng |
|---|---|
| Xoay camera 180° trong 0.5 s | Bóng phản chiếu trễ ≤ 1 frame (so frame kế tiếp) |
| Chi phí | ≤ 1.2 ms (gameplay Điện Ảnh), ≤ 1.0 ms khi tắt shadow trong SubViewport |
| Rìa sàn | Không reflection tràn ra ngoài; feather mượt |
| Dưới sàn | 0 chi tiết lộn ngược |
| Va chạm vũng/hạt mưa | Không rung rinh giả; mip chọn theo roughness ổn định |

---

## 2. DETAIL LAYER (chống "mờ/nhựa" cho Titan 88 m & kiến trúc lớn)

### 2.1 Hai chế độ

| Chế độ | Khi nào | Cách làm | Chi phí |
|---|---|---|---|
| **A. Native detail** | Mecha ≤ 45 m, tường nhà gần, sàn | `BaseMaterial3D`: `detail_enabled`, `detail_albedo`, `detail_normal`, `detail_mask`, `detail_blend_mode`, `detail_uv_layer = UV1` | ~0 |
| **B. Triplanar world-space** | Titan 88 m, megalo tower, mặt đường dài, vách lớn UV thưa | Shader spatial tự viết fallback cho detail: chiếu 3 mặt phẳng thế giới | 0.15–0.25 ms |

### 2.2 Triplanar detail — toán học

- Trọng số 3 mặt phẳng theo pháp tuyến thế giới `N`:
  `w = |N|^k`, `k = 4–6`; chuẩn hóa `ŵ_i = w_i / Σw`.
- Toạ độ: với scale `s` (lần lặp/mét):
  - mặt X: `(p.z, p.y) · s`
  - mặt Y: `(p.x, p.z) · s`
  - mặt Z: `(p.x, p.y) · s`
- Sample albedo/detail normal/roughness trên 3 mặt, trộn theo `ŵ`.
- **Triplanar normal map:** sample normal 3 mặt, đưa về tangent-space tương ứng rồi trộn bằng "whiteout blend" (uổng noise, phổ biến):
  `N_out = normalize(ŵx·(nx + N) + ŵy·(ny + N) + ŵz·(nz + N))` với `nx` được chiếu lại đúng trục.
- **Fade theo khoảng cách camera** (chống moiré):
  `f(d) = 1` với `d ≤ 6 m`; giảm tuyến tính tới `0` tại `d = 25 m`; `> 25 m` tắt hẳn detail (mip bias + aniso 16x xử lý phần còn lại).
- **Chống lặp (anti-tiling):** 2 octave: lớp chính `s₁ = 1/1.2 m⁻¹`, lớp phụ `s₂ = 1/4.8 m⁻¹` (4× tile) trộn 70/30; thêm 1 texture modulation tần số thấp (512px, world-space) thay đổi cường độ detail 0.7–1.3.

### 2.3 Bộ texture detail (3 họ vật liệu)

| Họ | Albedo (xám) | Normal | Roughness var | Tile size gốc |
|---|---|---|---|---|
| Sơn tĩnh điện (giáp titan) | hạt mịn + vết xước | phẳng + xước nhẹ | 0.85–1.15 | 0.8–1.2 m |
| Phay kim loại (khớp/chrome) | vân phay dọc | vân cào nhẹ | 0.8–1.2 | 0.6–1.0 m |
| Bê tông / đá (kiến trúc) | vân khoáng + lỗ rỗ | lồi lõm nhẹ | 0.85–1.25 | 1.2–1.6 m |

- Kích thước 512×512, seamless 100%, nén VRAM; tổng 3 họ × 3 map ≈ 4.5 MB.
- Trên Titan: 3 họ trộn theo mask (giáp / khung / họa tiết) bằng `detail_mask` hoặc vertex color — chỉ 1 material 4K nhìn vẫn sắc ở 0.5 m.

### 2.4 QA detail

| Kiểm tra | Ngưỡng |
|---|---|
| Camera cách chân Titan 0.5 m | Thấy rõ vân hạt/xước khi chưa cần nới LOD |
| Camera di chuyển ngang 5 m | Detail không "trượt" (world-space ổn định) |
| Khoảng cách 8–25 m | Không shimmer/moiré; fade mượt |
| Chi phí | +≤ 0.25 ms trên cảnh hub; +0.1 ms khi 1 material triplanar |
| Texel density | ≥ 512 px/m ở khu người chơi tiếp cận; ≥ 128 px/m cho > 100 m |

---

## 2B. INTERIOR MAPPING — THÁP MEGALO CITY (v1.2, custom shader)

### 2B.1 Ý tưởng

Mỗi ô cửa sổ trên facade là một **hộp phòng 3D ảo** nằm sau mặt kính. Ray từ camera xuyên qua ô cửa, cắt các mặt trong của hộp, sample atlas nội thất → cửa sổ có chiều sâu thật theo góc nhìn mà **không thêm tam giác**.

### 2B.2 Toán học

- Tọa độ ô: `cell_uv = fract(building_uv · grid)`, `cell_id = floor(building_uv · grid)`; hash `cell_id` → biến thể phòng, tint ấm/lạnh, 10–25% cửa tắt.
- Không gian phòng chuẩn hóa: `x ∈ [0,1]` (ngang ô), `y ∈ [0,1]` (cao ô), `z ∈ [0, D]` với `D = depth_m / window_width_m` ≈ **0.8–1.6** (phòng sâu 2–4 m trên ô rộng 2.2–3.2 m).
- Hướng ray trong không gian facade: lấy vị trí camera thế giới (`INV_VIEW_MATRIX[3].xyz`), đổi vào tangent-space của facade; `dir = normalize(cam_pos_tangent − fragment_pos_tangent)`; đảo dấu trục z để ray đi vào trong phòng.
- Giao ray với 5 mặt hộp (`x=0`, `x=1`, `y=0`, `y=1`, `z=D`): với mỗi mặt tính `t = (plane − origin) / dir`; chọn `t > 0` nhỏ nhất; điểm trúng `P`, xác định mặt bị cắt → UV atlas tương ứng.
- Chỉ lấy phần `P` nằm trong biên phòng (luôn đúng vì hộp kín); nếu ray đi ngược ra ngoài (camera ngang mặt kính) → kẹp về mặt sau để không lộ mép.
- Màu nội thất: `C_int = atlas(room_variant, face_uv, wall)` × `room_light_tint` × `room_brightness (0.15–0.35)` × `cell_on_mask`.
- Ngoài kính: `F = F0 + (1−F0)(1−cosθ)^5` (`F0 0.04–0.06`), `C_refl = sample(sky/probe)`.
- Kết quả: `C = lerp(C_int, C_refl, F) + frame_mask` (khung cửa tối, bụi bẩn mép).
- **Fade xa:** `t = smoothstep(150, 120, dist_camera)`; ngoài 150 m → fallback texture phẳng phát sáng (0 parallax).

### 2B.3 Atlas & tham số

| Tham số | Đề xuất |
|---|---|
| Atlas | 512 (4×4 phòng) hoặc 1024 nếu nhìn gần được (< 30 m) |
| Layout | mỗi phòng: tường sau + 2 tường bên + sàn/trần (có thể gộp thành 3 mặt chính) |
| Nhiệt màu nội thất | 2800–3200 K; thiểu số phòng lạnh 5000 K; 10–25% tắt |
| Cửa sổ ban ngày | nội thất tối hơn sky → `C_int × 0.25`; đêm: sáng rõ |
| Tắt > 150 m | fallback emissive map phẳng |
| Chi phí | ~0.10–0.15 ms toàn thành phố |

### 2B.4 QA

| Kiểm tra | Ngưỡng |
|---|---|
| Camera đi ngang tháp ở 20 m | Thấy rõ phòng "dịch chuyển" theo parallax, không dán phẳng |
| Mép ô cửa | 0 seam giữa các ô; khung cửa che mép |
| 80–150 m | 0 moiré; fade mượt |
| > 150 m | Fallback phẳng, 0 nhấp nháy khi băng qua ngưỡng |

---

## 2C. VI CHI TIẾT BỀ MẶT — POM · ROUGHNESS IMPERFECTION · CURVATURE · ANISOTROPY (v1.2)

### 2C.1 POM (native `BaseMaterial3D`)

- Bật `heightmap_enabled`, `heightmap_deep_parallax = true`, `heightmap_min_layers 8`, `heightmap_max_layers 16`, `heightmap_scale 2–5`.
- Height map grayscale 512–1024, biên độ thật **1–4 cm** (khe gạch/lưới thép).
- Cơ chế: shader native march theo view vector trong tangent-space qua các layer height, lệch UV từng bước → silhouette gồ lên theo góc nhìn, 0 tam giác thêm.
- **Giới hạn:** không có distance fade → LOD-swap material thường ngoài **15–20 m**; không dùng cho mặt nhìn chính diện; cần UV1 + tangent.
- Áp dụng: sàn lưới thép B1, khe gạch đá F1, nứt nhựa đường, hốc tản nhiệt DekaBase.

### 2C.2 Roughness Imperfection

- Texture noise 512 tile (vệt lau, vân tay, xước mảnh, dầu loang).
- Công thức: `r_final = clamp(r_base + (T.r · 2 − 1) · A, 0.02, 1.0)`, `A = 0.08–0.15` (quy đổi biên độ ±A).
- Native `StandardMaterial3D` **nhân** roughness texture → nếu không dùng custom shader: bake composite vào map roughness gốc (ORM) với `roughness = 1.0`, sao cho giá trị map nằm trong `r_base ± A`.
- Áp dụng: sàn atrium, kính cabin, tường thép, giáp chrome.
- Hiệu quả: vệt phản chiếu (probe/planar) bị "vỡ" tự nhiên khi camera dịch chuyển, hết cảm giác nhựa đúc phẳng lì.

### 2C.3 Curvature Edge Wear

- **Không native** — bake curvature/cavity từ mesh gốc (Blender: Pointiness/Bevel/AO → curvature).
- Mép vát: `r_edge = r_base − k·C` với `k = 0.05–0.12` (mép bóng hơn); hốc/lõm: cavity đưa vào AO map (`ao_light_affect 0.35–0.55`) hoặc ambient occlusion.
- Gộp vào map roughness/ORM của giáp DekaBase + 5 xe Deka → mép vát bắt sáng lẹm đúng chất kim loại.

### 2C.4 Anisotropy (thép phay)

- `anisotropy_enabled = true`, `anisotropy 0.6–0.8`, tuỳ chọn `anisotropy_flowmap` (RG = hướng phay tangent-space).
- Yêu cầu tangent; chỉ dùng trên khớp tay/chân thép phay trần, không dùng cho giáp sơn clearcoat.
- Hiệu quả: vệt specular kéo dẹt dọc hướng phay (GGX anisotropic) — dấu hiệu "kim loại gia công" rất khó giả bằng roughness thường.

### 2C.5 QA vi chi tiết

| Kiểm tra | Ngưỡng |
|---|---|
| POM video di chuyển 1 m | 0 nhấp nháy layer; silhouette gồ đúng; swap LOD 15–20 m không giật |
| Imperfection crop sàn/kính | Vệt reflection đứt đoạn tự nhiên; không loang như noise thô |
| Không có hiệu ứng | Cùng camera: sàn/kính "phẳng lì" → khác biệt thấy rõ trước/sau |
| Curvature mép giáp | Mép vát sáng hơn nền rõ rệt ở crop 200% |
| Anisotropy khớp phay | Vệt kéo dẹt đúng 1 trục; 0 seam ở UV |

---

## 3. WET PUDDLE (nhựa đường ướt)

### 3.1 Mask vũng

- **Nguồn mask:** noise thế giới 2 tần số thấp (tile 8–12 m + 2.5–4 m), `puddle = smoothstep(t0, t1, noise)` với `t0 = 0.52`, `t1 = 0.66` → ~15–20% diện tích ướt.
- Có thể ghi vào **vertex color alpha** lúc build đường (`megalo_road.gdshader` / `tokusatsu_asphalt_scuff`) để đỡ sample runtime; hoặc sample noise 256px (tái sử dụng `noise_lut` đã có trong `GlbLoaderUtil`).
- **Feather mép vũng 3–5 cm** (smoothstep theo độ cao/mask) để không thấy đường cắt cứng.

### 3.2 Thay đổi vật liệu khi có nước (bắt buộc theo vật lý)

| Thuộc tính | Khô | Ướt (puddle = 1) | Diễn giải |
|---|---|---|---|
| Albedo | 0.08–0.12 xám | **× 0.70** | Vật liệu thấm nước tối hơn |
| Roughness | 0.82–0.90 | **0.04–0.08** (phẳng lặng, + gợn nhẹ) | Mặt nước gương |
| Normal | nhám cốt liệu | 70% phẳng + 30% gợn mưa (normal map cuộn 2 lớp) | |
| F0 | — | 0.04 (Schlick) | |
| Specular | yếu | mạnh theo Fresnel | |

Công thức:
- `r = lerp(r_dry, r_wet, puddle)`
- `albedo = lerp(albedo_dry, albedo_dry · 0.70, puddle)`
- `F = 0.04 + 0.96 (1 − cosθ)^5`

### 3.3 Nguồn phản chiếu (ưu tiên)

1. **Planar** (nếu rig đang bật) — `roughness < 0.10` → 100% planar.
2. **ReflectionProbe / sky cubemap** — khi planar tắt hoặc camera xa.
3. **SSR** (chỉ Cinematic) — chỉ thêm cho vùng vũng bên ngoài vùng planar phủ.
Không bao giờ để 2 nguồn cùng cộng ánh (chỉ lerp), tránh sáng đôi.

### 3.4 Anisotropic streak (đèn đường / mặt trời kéo vệt)

- Lobe thứ 2, riêng cho nền đường: GGX anisotropic với tangent cố định **hướng chiếu của sun/đèn chính lên mặt đường** (projection world-space, không dùng tangent của UV để vệt luôn hướng đúng).
- `α_t = 0.08–0.12`, `α_b = 0.28–0.36` (anisotropy 0.65–0.75), roughness 0.18–0.24.
- Cường độ: chỉ 20–35% năng lượng của lobe chính, nhân thêm `wet_edge = smoothstep(0.15, 0.45, puddle)` để vệt kéo dài **qua rìa vũng** nơi mặt đường còn ẩm (đây là chi tiết "đắt tiền": streak chạy qua mép nước).
- Gợn mưa (optional): 2 lớp normal scroll chậm (0.03 / 0.023 Hz), cường độ 0.2–0.35, chỉ trong `puddle > 0.5`; tắt ở Cinematic nếu gây rung.

### 3.5 Không thêm geometry — không extra pass

- Toàn bộ nằm trong shader mặt đường hiện có (mask + biến thể roughness/albedo + lobe phụ).
- Cost: +2 sample noise (hoặc 1 nếu vertex color), +1 normal sample, +1 lobe — ~0.05–0.10 ms toàn cảnh đường (đã nằm trong 0.1 ms dự phòng budget).
- Không dùng Decal cho vũng (tốn draw + z-fight với đường dốc).

### 3.6 QA wet puddle

| Kiểm tra | Ngưỡng |
|---|---|
| Góc nhìn thẳng (cosθ ~ 0.9) | Vũng tối hơn rõ, phản chiếu nhạt (đúng Fresnel) |
| Góc nhìn xiên (cosθ ~ 0.2) | Vũng phản chiếu gương rõ, sky/đèn đọc được |
| Mép vũng | Feather 3–5 cm, không răng cưa; streak qua mép |
| Di chuyển | Mask thế giới không trôi; normal gợn không rung moiré |
| Ảnh chuyển động | 0 shimmer; 0 z-fight (không decal) |
| Ảnh ban đêm | Streak align hướng đèn, không lệch do tangent |

---

## 3B. CLOUD SHADOWS & FAKE BOUNCE FILL (v1.2)

### 3B.1 Cloud Shadows (custom shader — không native)

- **Nguyên lý:** mặt trời ngoài trời bị mây che từng mảng. Mô phỏng bằng noise 2D world-space chiếu theo hướng nắng, trôi chậm theo gió.
- Noise 512 (2 lớp: tile lớn 40–60 m, lớp phụ 12–18 m), sample tại `p_xz − sun_dir_xz · h + wind · t` (h = độ cao bề mặt).
- `mask = smoothstep(0.45, 0.62, noise)` → `atten = 1 − strength · mask`, `strength = 0.15–0.22`.
- **Chỉ tác động direct sun** (diffuse + specular của key), **không** đụng ambient/emissive/fog. Vì vậy phải áp trong **các shader material ngoài trời** (đường, đất, facade, mái) qua global uniform; `StandardMaterial3D` thuần không tách được thành phần.
- Fallback (nếu không muốn sửa nhiều shader): 1–2 `Decal` lớn màu tối `albedo_mix 0.15–0.25` — chỉ là xấp xỉ (tối cả ambient), chấp nhận cho demo.
- Tốc độ trôi: 3–6 m/s; hướng gió lệch 20–35° so với trục đường để mảng mây quét ngang đường phố và thân Titan.
- Chi phí: 1 sample noise/lớp → **~0.15 ms** toàn cảnh.
- QA: mây trôi mượt, không giật theo camera (world-space); không ảnh hưởng bóng đổ CSM; ban đêm tắt.

### 3B.2 Fake Bounce Fill (native shadowless lights)

| Tham số | Đề xuất | Ghi chú |
|---|---|---|
| Loại đèn | 2–3 `OmniLight3D` hoặc `AreaLight3D` **shadow_enabled = false** | Nằm trong ngân sách đèn/zone |
| `light_energy` | **0.15–0.30** | Rất nhỏ, chỉ nâng nền |
| `omni_range` / `area_range` | 6–12 m | Sát mặt đất/tường |
| Độ cao | 0.3–0.8 m | "Màu hắt từ sàn" |
| Màu | Gầm mecha/đường: xám ấm (0.55, 0.48, 0.40); tường HQ: theo màu tường (xanh/đỏ nhạt) | Lấy từ albedo nền × 0.6 |
| `light_specular` | 0.0–0.2 | Tránh highlight giả |
| Vị trí | 1 đèn dọc "lane" hero di chuyển, 1–2 đèn chân tường chính | Không rải khắp bản đồ |

- Mục đích: nhân vật/mecha đi qua vùng LightmapGI không bị "tách nền"; gầm xe có ánh sáng hắt màu mặt đường.
- QA: mecha đứng cạnh tường màu và trên nhựa đường → viền gầm hòa nền; tổng đèn ≤ ngân sách zone.

---

## 4. KÍNH FRESNEL (cabin, nhà cao tầng) — bổ sung cho shader kính

| Thành phần | Công thức / tham số |
|---|---|
| Fresnel | Schlick `F = F0 + (1 − F0)(1 − cosθ)^5`, `F0 = 0.04` (IOR 1.5) |
| Base transmission | `1 − F`, nhân tint kính (cabin: cyan nhạt; nhà: xanh nhẹ) |
| Reflection | `sample(probe_or_sky) · F · spec_ao`; không dùng SSR gameplay |
| Edge tint (giả độ dày) | Nhân màu đậm hơn 1.4× tại `cosθ < 0.35`; đủ để bỏ cảm giác "tấm film mỏng" |
| Roughness | 0.02–0.06; tránh "quả cầu trắng": `light_specular` kính giảm 0.4–0.6, `roughness` ≥ 0.02 |
| Tránh bug đã biết | Kính cabin không nhận unshaded trắng; giữ reflection probe riêng trong atlas 256 chung cho cabin nếu cần |

---

## 4B. KHÔNG KHÍ & QUANG HỌC MÁY QUAY (v1.2)

> Lưu ý chung: Godot 4 **không còn** `SCREEN_TEXTURE` / `DEPTH_TEXTURE` built-in — mọi shader dưới đây dùng uniform `hint_screen_texture`, `hint_depth_texture`, `hint_normal_roughness_texture` (đã xác minh trong binary 4.8). `SCREEN_UV` built-in vẫn dùng để lấy toạ độ màn hình.

### 4B.1 Fake God Rays (gameplay 60 fps khi tắt Volumetric Fog)

| Thành phần | Thiết kế |
|---|---|
| Mesh | Nón cụt/tấm nghiêng từ giếng trời F1/F4 hoặc đèn rọi B1; dài 4–10 m; 8–12 cạnh; `cull_disabled` |
| Vật liệu | Spatial, unshaded, blend additive, `depth_draw_never`, depth test ON |
| Mờ cạnh | `F_edge = pow(1 − |N·V|, p)`, p 1.5–2.5 |
| Mờ hai đầu | Fade theo trục UV.y (đỉnh/đáy mềm) |
| Mờ khi cắt vật thể | Linear hoá `hint_depth_texture`, so view-depth fragment; fade trong 0.3–0.8 m |
| Nhiễu bụi | Noise cuộn dọc trục (UV.y − t·speed), biên độ 0.7–1.3 |
| Cường độ | 0.04–0.10 (rất thấp; additive) |
| Tắt khi camera quá gần | dist < 0.5 m → alpha 0 |
| Chi phí | ~0.15 ms (2–3 shaft) |

QA: 0 lộ cạnh hình học khi camera bay xuyên qua; không cháy trắng khi nhìn ngược sáng.

### 4B.2 Dust Motes (`GPUParticles3D`)

| Tham số | Đề xuất |
|---|---|
| `amount` / `lifetime` | **250–400** / 6–10 s; `preprocess` 3 s |
| Phát xạ | Hộp ~8×4×8 m bám camera (lerp chậm); `local_coords = false` |
| Chuyển động | `ParticleProcessMaterial`: gravity ≈ 0, vận tốc 0.05–0.15 m/s, turbulence nhẹ 0.1–0.2 |
| Mesh | Quad 1–3 cm, billboard, additive unshaded, alpha mềm; soft depth fade 0.2–0.5 m (`hint_depth_texture`) |
| Bắt sáng | Global uniform 4 AreaLight gần nhất (vị trí, bán kính, màu): `bright = Σ exp(−(d/r)²·k)`; ngoài vùng sáng base 0.15 |
| Ngoài trời | Bụi nắng/sương mỏng hơn (opacity ~0.25) |
| Chi phí | ≤ 0.1 ms |

QA: 0 hạt xuyên tường; không nổi đè HUD; tắt khi vào menu.

### 4B.3 Heat Haze

| Thành phần | Thiết kế |
|---|---|
| Đặt | Ống xả 5 xe Deka, họng tản nhiệt DekaBase, mặt đường trưa (đoạn gần) |
| Hình học | Quad nhỏ 0.6–1.5 m |
| Shader | Transparent unshaded; `screen_uv = SCREEN_UV + noise(uv·scale + t)·str·falloff`; sample `hint_screen_texture`; off ≤ 0.0015 UV (~2 px @1080p) |
| Mask | Gradient dọc × depth fade (vật thể vs scene) × distance fade 40→30 m |
| Depth write | OFF; render sau opaque |
| Chi phí | < 0.2 ms |

QA: 0 artifact với HUD 3D (HUD layer sau 3D); không lộ mép quad khi đi ngang.

### 4B.4 Rain Ripples (đêm/mưa — nối Wet Puddle §3)

- Grid ô 0.12–0.25 m; hash mỗi ô random pha; `t = fract(time·rate + hash)`; vòng bán kính `r = t·speed`; sóng `w = sin((d − r)·freq)·exp(−|d − r|·k)·(1 − t)`; nhiễu normal = gradient × strength.
- 2 lớp lệch pha; chỉ chạy khi `rain_intensity > 0` và `puddle > 0.35`.
- Viền ẩm quanh vũng: albedo −10% dải 0.1–0.25 m quanh mask.
- QA: vòng tròn định kỳ, không rung; tắt sạch khi tắt mưa.

### 4B.5 Sun Mie Halo (`tokusatsu_sky.gdshader`)

- `c = dot(view_dir, sun_dir)`; Henyey-Greenstein `P = (1 − g²) / (4π (1 + g² − 2g·c)^{3/2})`, `g = 0.72–0.78`.
- `halo = warm(1.0, 0.86, 0.68) × P × energy 0.06–0.12`, cộng vào sky trước tonemap AgX.
- QA: quay ngược sáng có halo mềm ôm viền vai; histogram trung tâm không cháy.

### 4B.6 Anamorphic Streak

- Quad billboard **ngang** (aspect 6:1–10:1), additive, texture streak gaussian, gắn trực tiếp đèn còi S.P.D đỏ/xanh + lõi reactor.
- Cường độ theo emission emitter; depth test ON (bị tường che); fade 30–60 m.
- **Không** làm blur toàn màn hình.
- QA: chỉ xuất hiện đúng emitter, 0 streak trên biển sáng khác.

### 4B.7 Chromatic Aberration + Vignette (canvas_item post)

- CanvasLayer đặt **dưới** layer HUD; ColorRect full-rect; shader `canvas_item` đọc screen texture.
- CA: `r = |uv − 0.5| / 0.7071`; lệch kênh `off = (uv − 0.5) · r² · k`; k chọn sao cho lệch cực đại **0.4–0.7 px** tại vùng rìa ~15% khung; chỉ dịch R/B.
- Vignette: `v = 1 − s · smoothstep(0.55, 1.0, r)`, `s = 0.18–0.28`.
- Chung toggle **Film (F9)** với film grain; chi phí 0.10–0.15 ms.
- QA: HUD không bị CA/vignette; crop rìa khung thấy CA nhẹ; histogram vùng trung tâm Δ ≤ 2%.

---

## 5. SHARPEN SAU TONEMAP (khi scale = 1.0)

- **Vị trí:** sau AgX + LUT + adjustment, trước khi HUD 2D vẽ đè. Nếu dùng FSR upscale: `fsr_sharpness` đã nằm sau post 3D → đặt 0.20–0.22 là đủ.
- **Khi scale = 1.0:** thêm pass fullscreen sharpen kiểu CAS (Contrast Adaptive Sharpening), cường độ **0.18–0.25**, chỉ tác động kênh luma có biên rõ (không khuếch đại nhiễu AO/SSAO).
- **Không đặt trước tonemap:** tránh làm nổi noise SSAO/contact shadow trong vùng tối và gây halo quanh highlight HDR.
- Cost: ~0.15–0.25 ms @1080p.
- QA: crop panel line giáp + vạch đường + chữ HUD 3D: cạnh sắc hơn nhưng 0 halo/ringing; histogram luma không đổi ±2%.

---

## 6. NGÂN SÁCH TỔNG HỢP (ms, 1080p, GTX 1650)

| Hạng mục | Gameplay Điện Ảnh | Cinematic |
|---|---|---|
| Detail layer (native + triplanar) | ≤ 0.25 | ≤ 0.25 |
| Wet puddle + streak | 0.05–0.10 | 0.05–0.10 |
| Kính Fresnel | ~0.02 | ~0.02 |
| Sharpen sau tonemap | 0.20 | 0.20 |
| **v1.2 A** POM + imperfection + interior mapping | 0.35–0.50 | 0.35–0.50 |
| **v1.2 B** Gobo + cloud shadows + bounce fill + decals | 0.30–0.40 | 0.30–0.40 |
| **v1.2 C** God rays + dust + haze + ripples + optics | 0.40–0.55 | 0.40–0.55 |
| **Tổng mục này** | **+1.6–2.0 ms** | **+2.8–3.2 ms** |
| **v1.2 bao gồm planar (Cinematic)** | — | +1.2 ms → tổng +4.0–4.4 ms |

> Đã tính trong budget kế hoạch v1.2 (mục 8): gameplay base 12.1–12.5 ms (headroom ~4.1–4.5 ms); Cinematic 18.1–18.5 ms → ~54 fps lý thuyết, mục tiêu 30 fps thực đo. `reflection_atlas 256` (8 slot ≈ 32 MiB) tốn ~0 ms/frame.

---

## 7. THỨ TỰ TRIỂN KHAI & GATE

| Bước | Phase | Deliverable | Gate |
|---|---|---|---|
| Clearcoat + detail native + AO map | Phase 2 | Ảnh crop giáp/sàn | Khe giáp giữ màu; 0 "đồ chơi nhựa" |
| Triplanar detail Titan | Phase 2 | Ảnh 0.5 m–25 m | 0 moiré, 0 trượt |
| Wet puddle + streak | Phase 2 | Ảnh khô/ướt/đêm | Fresnel đúng, streak đúng hướng |
| Planar reflection rig | Phase 2 | Demo 10 s | Trễ ≤ 1 frame, ≤ 1.2 ms, 0 lộn ngược |
| Sharpen sau tonemap | Phase 4 | Crop cạnh | 0 halo, luma ±2% |
| **v1.2 A** POM + roughness imperfection + curvature/anisotropy + interior mapping | Phase 2 | Ảnh crop sàn/kính/mép giáp + cửa sổ tháp 0.5–80 m | 0 nhấp nháy POM, LOD-swap 15–20 m; 0 seam interior; 0 moiré |
| **v1.2 B** Gobo projector + cloud shadows + fake bounce + decals | Phase 3 | Ảnh pattern + video mây + ảnh decal | Gobo ≤ 1–2 spot/zone (có shadow); cloud 15–22% không giật; ≤ 24 decal/zone, 0 z-fight |
| **v1.2 C** God rays + dust motes + heat haze + rain ripples + Sun Mie + anamorphic + CA/vignette | Phase 4 | Ảnh + ms từng món + toggle Film F9 | Tổng ≤ 0.55 ms (không kể ripples/sky ~0 ms); 0 lộ cạnh quad/streak; HUD sạch |
| **v1.2 AA A/B** MSAA 2x+SMAA vs MSAA 2x+tắt SMAA+Roughness Limiter+sharpen 0.22 | Phase 4 | Crop 200% panel line + HUD 3D | Chọn phương án sắc hơn, 0 ghost/shimmer |
| Tích hợp Cinematic | Phase 5 | Demo 30 s @30 fps | 0 artifact; ≤ 18.5 ms; VRAM ≤ 3.4 GB |

---

## 8. SHOT TEST BỔ SUNG (ngoài 8 ảnh chuẩn)

| # | Shot | Kiểm |
|---|---|---|
| S1 | Sàn F1 — camera thấp nhìn chéo 15° | Planar + Fresnel, rìa feather |
| S2 | Sàn F1 — xoay camera 180° video 2 s | 0 trễ hình |
| S3 | Đường megalo — vũng nước lúc 17h | Wet puddle, streak qua mép |
| S4 | Đường megalo — đêm | Streak align đèn, không sáng đôi |
| S5 | Chân Titan 0.5 m + 10 m + 30 m | Detail layer, fade, mip |
| S6 | Kính cabin nhìn thẳng vs nghiêng | Fresnel, edge tint |
| S7 | Crop panel line + vạch kẻ | Sharpen 0 halo |
| S8 | Sàn lưới thép B1 / khe gạch F1 — camera quét 0.5–20 m | POM nổi khối, 0 nhấp nháy, LOD-swap 15–20 m |
| S9 | Sàn atrium/kính cabin dịch camera 1 m | Roughness Imperfection: vệt phản chiếu vỡ tự nhiên |
| S10 | Mép vát giáp DekaBase + khớp tay thép phay (crop 200%) | Curvature edge wear, vệt anisotropy kéo dẹt |
| S11 | Cửa sổ Megalo City ở 15 m / 80 m / 160 m | Interior Mapping parallax, 0 seam, tắt > 150 m |
| S12 | Giếng trời F1/F4 + Hangar (gameplay) | Fake god rays, dust motes, gobo pattern |
| S13 | Đường megalo trưa + ống xả xe Deka | Cloud shadows trôi, heat haze tắt > 40 m |
| S14 | Đường megalo đêm mưa | Rain ripples + wet puddle streak |
| S15 | Quay ngược sáng mặt trời + đèn còi S.P.D + toggle F9 | Sun Mie halo, anamorphic streak, CA/vignette (HUD sạch) |
