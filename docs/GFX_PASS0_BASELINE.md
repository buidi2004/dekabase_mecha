# BÁO CÁO BASELINE PHASE 0 — GFX AUDIT / GATE G0

| | |
|---|---|
| **Ngày chạy** | 2026-12-19 (giờ local), hoàn tất ~02:51 |
| **Build hash** | `5322930b52da4ceae5846f7863bd58577cfdb3ab9a8aa339659912d433f7f7ad` (689 file; gồm `project.godot`, `.godot`, `assets/`, `scripts/`, `shaders/`, `scenes/`, `textures/`, 2 tool đo) |
| **Engine** | Godot `4.8.stable.official.6b1d9928d` — Vulkan Forward+ |
| **Thiết bị** | NVIDIA GeForce GTX 1650 4 GB, driver `580.196.07` |
| **Cấu hình đo** | 1920×1080 fullscreen, V-Sync tắt, preset **Điện Ảnh** (mặc định `graphics_preset=2`), `render_scale=1.0`, `XDG_DATA_HOME` cô lập (không có `spd_settings.cfg`) |
| **Trạng thái Gate G0** | **Đạt phần kỹ thuật/tái lập:** 8 ảnh chuẩn + bench 3 lần median + histogram + log, tái lập bằng 1 lệnh. **Chưa chốt số hiệu năng sạch:** lúc đo có tiến trình khác chạy đồng thời trên máy (xem §5); cần chạy lại khi máy rảnh để chốt acceptance. |

> Tài liệu này là **báo cáo số liệu đo baseline**, không chứa code game. Hai tài liệu thiết kế `docs/GFX_CONFIG_GODOT48.md` và `docs/GFX_SHADER_ARCHITECTURE.md` giữ nguyên; 4 cảnh báo kỹ thuật vẫn được bảo toàn (xem §6).

---

## 1. Deliverable & lệnh tái lập

| Deliverable | Đường dẫn | Ghi chú |
|---|---|---|
| 8 ảnh chuẩn | `renders/gfx_audit/pass0/01..08_*.png` | 8 PNG 1920×1080 RGB, mapping theo Phụ lục C của kế hoạch |
| Bench median | `work/gfx_pass0_bench.json` | Trung vị 3 lần chạy độc lập cho 8 preset + raw runs + môi trường đo |
| Histogram | `work/gfx_pass0_hist.json` | Histogram 256 bin + 64 bin chuẩn hoá, percentile & clipping cho 8 ảnh |
| Log/raw | `work/gfx_pass0_raw/` | `capture.log`, `capture_manifest.json`, `bench_run{1,2,3}.json/.log`, `all_runs.json` |
| Tool đo | `tools/run_gfx_pass0.py`, `tools/capture_gfx_pass0_shots.gd` | Script hạ tầng đo (không phải code game) |

**Lệnh tái lập 1 lệnh:** `python3 tools/run_gfx_pass0.py`

- Runner tạo snapshot cố định của project trong `/tmp/opencode/gfx_pass0_snapshot`, băm build hash trước khi đo để file bị sửa đồng thời không ảnh hưởng build.
- Mỗi ảnh chuẩn instantiate `main_gameplay_sandbox.tscn` mới với preset CLI tương ứng, chờ 24 frame warmup rồi chụp; có đóng modal nếu bị mở nhầm.
- Bench chạy 3 tiến trình riêng, mỗi tiến trình 8 preset, mỗi preset warmup 24 frame + sample 55 frame (tổng 79 frame), lấy trung vị từng trường từng preset.
- Runner tự xoá snapshot và userdata tạm sau khi xong (không để lại ~300 MB rác trong `/tmp`).
- Thời gian chạy thực tế lần này: **216,0 s** (do máy đang có tải đồng thời; trên máy rảnh sẽ nhanh hơn).

---

## 2. Shot list 8 ảnh chuẩn (Phụ lục C)

| # | File | Preset | Nội dung | Draw calls | Primitives | VRAM lúc chụp |
|---|---|---|---|---:|---:|---:|
| 1 | `01_hub_noon_hero.png` | `hq_hub_front` | Hub — trưa, 3/4 hero | 420 | 652.644 | 742,1 MB |
| 2 | `02_hub_sunset.png` | `map_sunset_golden` | Hub — hoàng hôn | 490 | 677.646 | 758,1 MB |
| 3 | `03_hub_night.png` | `map_night_alert` | Hub — đêm (night alert) | 437 | 676.423 | 758,0 MB |
| 4 | `04_hq_f1_atrium.png` | `hq_f1_lobby` | HQ F1 atrium/lobby | 294 | 316.122 | 840,8 MB |
| 5 | `05_hq_f4_atrium.png` | `hq_f4_atrium` | HQ F4 atrium | 345 | 608.780 | 840,8 MB |
| 6 | `06_cockpit.png` | `dekared_cockpit` | Cockpit (DekaRed 1P) | 300 | 513.607 | 841,5 MB |
| 7 | `07_b1_hangar.png` | `hq_b1_vault_hangar` | B1 hangar (5 xe) | 265 | 161.330 | 838,7 MB |
| 8 | `08_titan_88m_vs_hero.png` | `dekaranger_scale_45m_88m` | Titan 88 m vs hero 45 m | 455 | 770.905 | 844,4 MB |

- Đã kiểm tra trực quan contact sheet: cả 8 ảnh đúng cảnh, đúng HUD/camera, không có ảnh đen, không sót overlay tactical map hay menu.
- Ảnh 1–3 là hub (trưa/hoàng hôn/đêm), ảnh 4–8 là HQ/cockpit/B1/titan theo Phụ lục C.
- VRAM lúc chụp tăng dần theo khu vực interior/hangar (~840 MB) do texture/probe nội thất; đây là VRAM engine báo, chưa phải peak 30 phút.

---

## 3. Bench hiệu năng — trung vị 3 lần chạy (1920×1080, V-Sync off)

| Preset | FPS | ms | p96 ms (4% chậm) | Draw calls | Primitives | VRAM |
|---|---:|---:|---:|---:|---:|---:|
| `hq_hub_front` | 79,2 | 12,62 | 13,34 | 426 | 653.180 | 742,1 MB |
| `dekared_foot3p` | 78,0 | 12,82 | 12,96 | 447 | 617.763 | 742,8 MB |
| `dekared_hybrid_magnum` | 76,7 | 13,04 | 14,46 | 421 | 758.212 | 744,1 MB |
| `dekared_cockpit` | 62,5 | 15,98 | 16,66 | 304 | 513.778 | 744,3 MB |
| `mecha3p_volcanic` | 64,7 | 15,46 | 27,46 | 504 | 841.152 | 747,5 MB |
| `hq_f1_lobby` | 45,0 | 22,22 | 32,96 | 535 | 699.478 | 830,4 MB |
| `hq_f4_atrium` | 73,1 | 13,68 | 13,88 | 286 | 548.598 | 830,4 MB |
| `map_aerial_city` | 79,0 | 12,66 | 12,96 | 362 | 648.617 | 830,3 MB |

**Tổng hợp baseline (trung vị từng preset):**

| Chỉ số | Giá trị |
|---|---:|
| FPS thấp nhất / trung vị 8 preset | **45,0 / 74,9 fps** |
| ms trung vị / cao nhất | **13,36 / 22,22 ms** |
| p96 xấu nhất | **32,96 ms** (`hq_f1_lobby`) |
| Draw calls trung vị / đỉnh | 424 / 535 |
| Primitives trung vị / đỉnh | 650.898 / 841.152 |
| VRAM đỉnh (engine) | **830,4 MB** |
| Texture VRAM đỉnh | 547,7 MB |
| Objects đỉnh | 985 |

**Phân tán 3 lần chạy (FPS từng lần):**

| Preset | Lần 1 | Lần 2 | Lần 3 |
|---|---:|---:|---:|
| `hq_hub_front` | 88,8 | 78,4 | 79,2 |
| `dekared_foot3p` | 84,0 | 55,9 | 78,0 |
| `dekared_hybrid_magnum` | 83,9 | 45,4 | 76,7 |
| `dekared_cockpit` | 72,9 | 57,6 | 62,5 |
| `mecha3p_volcanic` | 86,8 | 40,3 | 64,7 |
| `hq_f1_lobby` | 63,6 | 45,0 | 31,3 |
| `hq_f4_atrium` | 76,1 | 44,6 | 73,1 |
| `map_aerial_city` | 84,4 | 79,0 | 74,3 |

> Đọc số: `ms` là thời gian frame trung bình từ delta SceneTree; `p96 ms` là mức 4% frame chậm nhất (theo script bench). `cpu_proc_ms` bị bỏ khỏi kết luận vì là lỗi/artifact của `Performance.TIME_PROCESS` (giá trị hàng trăm ms, xem §5).

---

## 4. Histogram luminance 8 ảnh

Công thức: `Y' = 0.2126·R' + 0.7152·G' + 0.0722·B'` trên RGB sRGB đã chuẩn hoá `[0,1]` (Rec.709 luma, giữ nguyên encoding sRGB). JSON lưu histogram 256 bin (count) + 64 bin (normalized) cho từng ảnh.

| # | Shot | Mean Y' | p05 | p50 | p95 | p99 | ≥0,98 (%) | ≤0,02 (%) |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 01 | hub_noon_hero | 0,4215 | 0,0408 | 0,4444 | 0,8451 | 0,8855 | 0,005 | 0,619 |
| 02 | hub_sunset | 0,2495 | 0,0137 | 0,1971 | 0,5557 | 0,6343 | 0,007 | 7,381 |
| 03 | hub_night | 0,1494 | 0,0059 | 0,0910 | 0,6939 | 0,8036 | 0,002 | 8,382 |
| 04 | hq_f1_atrium | 0,2913 | 0,0211 | 0,2592 | 0,7104 | 0,8848 | 0,007 | 4,042 |
| 05 | hq_f4_atrium | 0,4246 | 0,0564 | 0,4385 | 0,8127 | 0,9094 | 0,006 | 0,078 |
| 06 | cockpit | 0,2669 | 0,0426 | 0,1813 | 0,8269 | 0,8575 | 0,016 | 0,942 |
| 07 | b1_hangar | 0,1598 | 0,0000 | 0,0913 | 0,6390 | 0,9283 | 0,103 | 16,662 |
| 08 | titan_88m_vs_hero | 0,4237 | 0,0524 | 0,4345 | 0,8359 | 0,8524 | 0,012 | 0,000 |

- Mean Y' trung bình 8 ảnh: **0,2983**; trung vị 0,2791; thấp nhất 0,1494 (night); cao nhất 0,4246 (F4 atrium).
- **Highlight clip rất thấp:** xấu nhất 0,103% pixel ≥ 0,98 (B1 hangar) → baseline chưa có hiện tượng nổ highlight diện rộng; p99 xấu nhất 0,9283.
- **Black clip cao ở cảnh tối:** B1 hangar 16,662% pixel ≤ 0,02; night 8,382%; sunset 7,381%; F1 4,042%. Đây là mốc baseline cần soát khi thêm POM/SSAO/Multi-Bounce AO và kiểm tra NaN/bloom B1 ở Phase 2–4.
- Ảnh HQ F1 hiện có mean 0,291 và 4,04% black clip (nội thất tối hơn hub day/F4), là ứng viên chính cho exposure ladder / bounce fill.

---

## 5. Cảnh báo & giới hạn của lần đo (phải đọc trước khi dùng số)

1. **Tranh chấp tài nguyên từ tiến trình khác (chính):** lúc chạy có tiến trình Godot khác trên cùng project (`bench_deep_perf_pass8.gd --tag=after` ở lần 1; một script khác ở cuối lần 3), load average 6,3–12,1 trên 16 core. `work/gfx_pass0_bench.json` ghi rõ `run_environment`, và log ghi `concurrent_godot_detected=True`. Vì vậy:
   - 3 lần chạy dao động mạnh (ví dụ `hq_f1_lobby`: 63,6 → 45,0 → 31,3 fps; `dekared_hybrid_magnum`: 83,9 → 45,4 → 76,7 fps).
   - Trung vị bị kéo xuống và p96 bị nhiễu. Số **chưa dùng để chốt pass/fail acceptance**; chỉ dùng làm mốc kỹ thuật + bằng chứng có thể tái lập.
   - Ngay cả ở lần tốt nhất, `hq_f1_lobby` mới đạt **63,6 fps / 15,74 ms / p96 16,66 ms** — sát ngưỡng 60 fps (p96 ≤ 16,6 ms); các preset khác trong lần tốt nhất đạt ~72–89 fps. Do đó **không được kết luận "đã đạt 60 fps toàn bộ"** từ baseline này.
   - Việc cần làm: chạy lại `python3 tools/run_gfx_pass0.py` khi không còn tiến trình Godot/bench khác; so sánh `run_environment` và chênh lệch 3 lần trước khi chốt baseline hiệu năng.
2. **`cpu_proc_ms` là số rác:** `Performance.TIME_PROCESS` cho ra 56–867 ms dù frame chỉ 12–22 ms. Giữ trong raw/median để đối chiếu lịch sử nhưng **không dùng cho gate**, không dùng để kết luận nghẽn CPU.
3. **VRAM ~742–830 MB** là `RenderingServer.VIDEO_MEM_USED` tại thời điểm chụp/bench, thấp hơn nhiều ngân sách 3,4 GB; chưa kiểm tra leak/OOM 30 phút (thuộc QA sau). Texture VRAM ~547,7 MB đỉnh.
4. **`hq_f1_lobby` trong shot 04 vs preset bench:** ảnh chuẩn #4 dùng preset `hq_f1_lobby` nhưng draw/prims lúc chụp (294 / 316.122) khác bench (535 / 699.478) do thời điểm/trạng thái animation/HUD khác nhau giữa đường chụp ảnh và đường bench — không phải regression, đúng tinh thần "khóa baseline" của kế hoạch.
5. **Ảnh và bench đều 1920×1080 thật:** đã kiểm tra kích thước từng PNG; bench được truyền thêm preset khởi động để GameManager không ép cửa sổ về windowed 1048p.
6. **Không sửa code game trong Phase 0:** chỉ thêm 2 tool đo và báo cáo; 4 cảnh báo kỹ thuật vẫn nguyên trong docs thiết kế.

---

## 6. Bốn cảnh báo kỹ thuật vẫn được giữ nguyên

| # | Cảnh báo | Vị trí đã xác nhận còn nguyên |
|---|---|---|
| 1 | **POM không có native distance fade** → LOD-swap material thường ngoài 15–20 m | `KE_HOACH...` §1.6/§7.5 A1/R14; `GFX_CONFIG...` §7.4/gotcha 13; `GFX_SHADER...` §2C |
| 2 | **`light_projector` chỉ chạy khi `shadow_enabled=true`**, không dùng cho `AreaLight3D` (dùng `area_texture`), tối đa 1–2 gobo/zone và thay spot key | `KE_HOACH...` §1.6/§7.5 B1/R15; `GFX_CONFIG...` §7.8/gotcha 12; `GFX_SHADER...` |
| 3 | **Godot 4 không còn `SCREEN_TEXTURE`/`DEPTH_TEXTURE` built-in** → dùng `hint_screen_texture`/`hint_depth_texture`/`hint_normal_roughness_texture` | `KE_HOACH...` §1.6/§7.5 C1–C2; `GFX_CONFIG...` post optics/gotcha 15; `GFX_SHADER...` §4B |
| 4 | **Tổng v1.2 cộng +1,05–1,45 ms** → gameplay 12,1–12,5 ms (dư 4,1–4,5 ms tới 16,6 ms); Cinematic 18,1–18,5 ms (~54 fps theo lý thuyết, mục tiêu đo 30 fps) | `KE_HOACH...` §8; `GFX_SHADER...` §6 |

---

## 7. Kết luận & việc kế tiếp

- **Gate G0 (kỹ thuật):** ĐẠT — có đủ 8 ảnh 1920×1080, `gfx_pass0_bench.json` (trung vị 3 lần + raw), `gfx_pass0_hist.json`, log, build hash, lệnh tái lập 1 lệnh, tự dọn temp.
- **Gate G0 (chốt số hiệu năng):** chưa sạch do tải đồng thời; cần chạy lại một lần khi máy rảnh để thay `gfx_pass0_bench.json` và xác nhận lại bảng §3. Ảnh và histogram không bị ảnh hưởng bởi tranh chấp thời gian nên có thể dùng làm baseline hình ảnh ngay.
- Việc kế tiếp theo kế hoạch: **Phase 1 — Shadow Architecture** (CSM split, distance 240 m, shadow proxy titan, static shadow pruning, contact shadow, shadow caster mask) với gate đo lại bằng cùng 8 ảnh + cùng lệnh bench.
