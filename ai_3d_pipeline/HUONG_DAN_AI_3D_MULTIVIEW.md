# Quy Trình Hybrid AI 3D Multi-View Cho DekaBase (Tripo AI · Meshy · Hyper3D Rodin → Godot 4.8)

Bộ công cụ trong `ai_3d_pipeline/` đã chuẩn bị sẵn **cả 2 nguồn đầu vào chuẩn công nghiệp** (Ảnh 4 góc trực diện gióng hàng ngang `1024×1024` + Khối 3D Blockout 1:1 `.obj` & `.glb`) để bạn chạy trên **Tripo AI P2.0 / 3.1**, **Meshy 7.1 / N1 Retexture** hoặc **Hyper3D Rodin Gen-2.5** mượt mà trên máy có GTX 1650 4GB, sau đó **thả thẳng `.glb` vào Godot 4.8 mà không làm vỡ khớp biến hình 3 dạng**.

---

## 1. Cấu trúc thư mục đã chuẩn bị sẵn

- `ai_3d_pipeline/multiview_ready/<cum>/` — **6 cụm chi tiết phức tạp**, mỗi cụm gồm:
  - `01_front.png`, `02_left.png`, `03_back.png`, `04_right.png` (`1024×1024`, nền trắng tinh `#FFFFFF`, ánh sáng phẳng, gióng hàng ngang đỉnh-đáy 100%).
  - `*_transparent.png` (bản RGBA trong suốt cho công cụ thích nền alpha).
  - `qa_alignment_sheet.png` (bảng 4 góc kẻ sẵn 5 đường gióng ngang để kiểm tra trực quan).
- `ai_3d_pipeline/blockouts/` — **8 bộ lưới 3D Blockout chuẩn mét 1:1 (`.obj`+`.mtl` và `.glb`)**:
  - `cluster_01a_head_robo.{obj,glb}` — Đầu Cảnh Sát Chống Bạo Động (`14,8 × 12,5 × 12,0 m`)
  - `cluster_01b_anubian_crest.{obj,glb}` — Phù hiệu Đầu chó Anubian (`11,2 × 16,0 × 10,2 m`)
  - `cluster_02_chest_core.{obj,glb}` — Lõi lưới năng lượng Volcanic Buster (`19,6 × 18,8 × 2,4 m`, giữ nguyên 2 cánh cửa ngực đóng/mở động)
  - `cluster_02_chest_volcanic.{obj,glb}` — Toàn bộ cụm ngực mở (tham chiếu đầy đủ cho Meshy N1 / Rodin)
  - `cluster_03_shoulder_arm_l.{obj,glb}` — Vai pháo đài (chừa trống ô bảng `SPD` để lật đối xứng không ngược chữ) + Tay 5 nòng `Finger Missiles`
  - `cluster_04a_knee_cannon.{obj,glb}` — Pháo nòng đôi `Knee Brace Beam / Crawler Beam`
  - `cluster_04b_crawler_treads.{obj,glb}` — Cụm bánh xích 5 trục bánh lăn Crawler
  - `dekabase_robo_full_blockout.{obj,glb}` — Toàn thân Robo 88,5 m tham chiếu tỷ lệ tổng thể
- `assets/models/parts/` — **Thư mục nạp nóng (Hot-Swap)** trực tiếp vào Godot 4.8 kèm file tinh chỉnh `parts_config.json`.

---

## 2. Cách chạy từng nền tảng AI 3D Web

### A. Meshy N1 Retexture (Khuyên dùng nhanh nhất — giữ khớp biến hình 100%)
1. Mở **Meshy → AI Texturing (Meshy N1)**.
2. Tải trực tiếp file `.glb` (hoặc `.obj`) từ `ai_3d_pipeline/blockouts/cluster_*.glb`.
3. Nạp 4 ảnh tham chiếu `01_front.png` .. `04_right.png` của đúng cụm tương ứng từ `ai_3d_pipeline/multiview_ready/<cum>/`.
4. Chọn **PBR Maps (Albedo + Metallic + Roughness + Normal)** độ phân giải **4K** → Xuất **glTF (.glb)**.
5. Kết quả giữ chuẩn kích thước mét 1:1 và **không bao giờ bị cấn giáp khi biến hình 3 dạng**!

### B. Tripo AI (Tripo 3.1 / P2.0 Multi-View — dựng chi tiết cơ khí sắc nét)
1. Mở **Tripo AI → Image to 3D → Multi-View**.
2. Nạp đúng 4 ảnh `01_front.png`, `02_left.png`, `03_back.png`, `04_right.png` vào 4 ô **Front / Left / Back / Right**.
3. Bật **Quad Topology**, giới hạn poly khoảng **10.000 – 20.000 faces**, bật **PBR + Smart UV** → Xuất **.glb**.

### C. Hyper3D Rodin (Gen-2.5 / PolyGen — khóa phom hộp vuông vức)
1. Mở **Hyper3D Rodin → Multi-View + ControlNet / Bounding Box**.
2. Nạp 4 ảnh trực diện của cụm cần dựng + (tùy chọn) tải file `cluster_*.obj` làm khung khóa hình học **Bounding Box / Voxel** để cạnh hộp vuông vức không bị bo tròn.
3. Chọn **Quad Mesh (10k–20k faces)** + PBR → Xuất **.glb**.

---

## 3. Thả `.glb` vào Godot 4.8 — Tự động căn tỷ lệ & Lật đối xứng!

Đổi tên file `.glb` tải về từ AI đúng theo bảng dưới và thả thẳng vào `assets/models/parts/`:

| Tên file trong `assets/models/parts/` | Khớp gắn tự động trong Godot 4.8 | Ghi chú quan trọng |
| --- | --- | --- |
| `head_robo.glb` | `Bone_Robo_Head` (đỉnh 88,5 m) | Tự căn đáy sát cổ + giữ nguyên đèn còi đỏ động |
| `anubian_crest.glb` | `Bone_Anubian_Crest` | Tự xoay lên nóc Crawler & ra mặt tiền Base |
| `chest_volcanic.glb` | Khe lõi ngực `Bone_Torso_Upper` | Giữ nguyên 2 cánh giáp ngực đóng/mở & chùm tia 60M HP |
| `shoulder_arm_l.glb` | Vai + Tay Trái **& tự lật đối xứng sang Phải** | Giữ nguyên chữ **`SPD`** 3D không bị lật ngược trên cả 2 vai! |
| `knee_cannon.glb` | Pháo gối Trái **& tự lật đối xứng sang Phải** | Tự gập theo Crawler Beam & Knee Brace Beam |
| `crawler_treads.glb` | Bánh xích sau chân Trái **& Phải** | Nếu AI xuất nằm ngang trục X, chỉnh `"rot_deg": [0, 0, 90]` trong `parts_config.json` |

### Nạp nóng ngay không cần khởi động lại game
- Chạy Godot 4.8:
  ```bash
  /home/buidi/Documents/duabo/tools/bin/godot --path /home/buidi/Documents/dekabase_mecha
  ```
- Bấm phím **`[U]`** bất cứ lúc nào để nạp lại toàn bộ cụm `.glb` mới thả vào `assets/models/parts/` và cập nhật tinh chỉnh từ `parts_config.json` (`rot_deg`, `anchor_offset`, `scale_mul`, `override_shader`).
- Nếu muốn thay ảnh chụp mô hình **DX / SMP Minipla** của riêng bạn, chỉ cần đặt file 4 góc vào `ai_3d_pipeline/raw_sheets/` rồi chạy lại:
  ```bash
  python3 tools/chuan_hoa_multiview_ai.py
  ```
