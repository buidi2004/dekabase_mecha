# Quy Trình Dựng Hard-Surface DekaBase (Blender → Godot 4.8)

## 1. Bộ 3 Bản Vẽ Blueprint Kỹ Thuật 1:1 (`blueprints/`)
Chạy lại bất cứ lúc nào nếu muốn cập nhật bản vẽ:
```bash
python3 tools/tao_blueprint_dekabase.py
```
- `blueprints/blueprint_dekabase_hq.png` — **DekaBase (68 m × 42 m × 35 m)**: Mặt đứng, Mặt bên, Mặt bằng.
- `blueprints/blueprint_crawler.png` — **DekaBase Crawler (44 m × 82 m × 35 m)**: Mặt bên 82 m, Mặt bằng, Mặt trước/sau.
- `blueprints/blueprint_robo.png` — **DekaBase Robo (88,5 m × 35 m)**: Mặt trước (lộ lưới Volcanic Buster), Mặt bên, Mặt sau & cột so sánh tòa nhà 25 tầng (80 m).

## 2. Sinh File `.blend` 14 Cụm Rigid-Body + Armature + Xuất `.glb` Tự Động
Khi máy đã cài **Blender 3.6 / 4.x** (Linux: `sudo apt install blender` hoặc bản portable Blender 4.x):
```bash
blender --background --python tools/blender_build_dekabase.py
```
Script sẽ tự động tạo:
- `blender/dekabase_master.blend` — Đã gắn sẵn 3 tầng Blueprint đúng kích thước mét (`00_Blueprints`), 14 cụm khối hộp vát cạnh (`Bevel + Weighted Normal`), bộ xương `Armature_DekaBase` dùng **Bone Parenting (0% Weight Painting)**, 10 Marker nòng `Finger Missiles`, 2 nòng `Knee Brace Beams`, 4 Action biến hình (`Pose_Base`, `Anim_Base_To_Crawler`, `Anim_Crawler_To_Robo`, `Anim_Volcanic_Open`) và đủ 7 khe vật liệu chuẩn.
- `assets/models/dekabase.glb` — Xuất tự động chuẩn `glTF 2.0 (+Y Up)` nạp trực tiếp vào Godot 4.8.

## 3. Tinh Chỉnh Chi Tiết Hard-Surface Trong Blender
1. Mở `blender/dekabase_master.blend`.
2. Chọn từng cụm rời trong collection `01_DekaBase_Modules` để thêm rãnh chia giáp (panel lines), bulông, chi tiết đầu chó *Anubian*, mũ visor, rãnh bánh xích — **giữ nguyên gốc Origin và quan hệ Bone Parent**.
3. Giữ nguyên 8 tên Material Slot (`Mat_Anubicium_White`, `Mat_Anubicium_Blue`, `Mat_Anubicium_Dark`, `Mat_Anubicium_Silver`, `Mat_Glass_Blue`, `Mat_Siren_Red`, `Mat_Chest_Grid`, `Mat_Decal_SPD`) để Godot tự áp shader kim loại, kính và phát sáng.
4. Xuất `File → Export → glTF 2.0 (.glb)` ghi đè vào `assets/models/dekabase.glb` (bật **+Y Up**, **Apply Modifiers**, **Animation → Group by NLA Track**).

## 4. Chạy Kiểm Tra 3 Hình Thái & Phòng Chỉ Huy 2 Góc Nhìn Trên Godot 4.8
```bash
/home/buidi/Documents/duabo/tools/bin/godot --path /home/buidi/Documents/dekabase_mecha
```
- **`1 / 2 / 3`**: Biến hình mượt giữa **DekaBase (68 m)** · **Crawler (44×82 m)** · **Robo (88,5 m)**
- **`V`**: **Góc 1 Buồng Lái — Phòng Chỉ Huy Toàn Cảnh** (đứng sau ghế Chỉ huy trưởng nhìn trọn đài chỉ huy, trạm sĩ quan, loa phát thanh sơ tán & cửa kính toàn cảnh tàu chiến)
- **`C`**: **Góc 2 Buồng Lái — Đài Lái Cận Cảnh (Main Helm)** (tầm nhìn trực diện bàn lái chính, đôi cần gạt tàu chiến, màn hình radar & tâm ngắm chiến thuật)
- **`E`**: Kích hoạt **Lệnh Sơ Tán Nhân Viên (Báo động đỏ)** — bật đèn xoay khẩn cấp, sóng loa phát thanh PA & màn hình `REFUGE O.K.`
- **`R`**: Mở 2 cánh giáp ngực tụ năng lượng **Volcanic Buster** (60 triệu mã lực)
- **`Kéo chuột / Cuộn`**: Xoay nhìn tự do (cả ngoài 3P lẫn trong 2 góc Phòng Chỉ Huy) · **`F`**: Căn giữa · **`G`**: Bật/tắt thành phố & cao ốc 25 tầng (80 m) đối chiếu tỷ lệ
