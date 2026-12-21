<div align="center">

# 🚨 DekaBase SPD — Playable Action & Mecha Sandbox

**Game hành động & mô phỏng siêu robot chuẩn *Tokusou Sentai Dekaranger (S.P.D. Earth Branch)* trên Godot 4.8 Forward+ & Jolt Physics**

[![Engine](https://img.shields.io/badge/Godot-4.8%20Forward%2B-478CBF?logo=godotengine&logoColor=white)](#cách-chạy-dự-án)
[![Physics](https://img.shields.io/badge/Physics-Jolt%203D-2EA44F)](#kiến-trúc--cấu-trúc-dự-án)
[![3D Pipeline](https://img.shields.io/badge/3D%20Pipeline-Blender%20Hard--Surface%20%2B%20GLB-F5792A?logo=blender&logoColor=white)](README_BLENDER_PIPELINE.md)
[![Scale](https://img.shields.io/badge/Mecha%20Scale-HQ%2068m%20%7C%20Crawler%2082m%20%7C%20Robo%2088.5m-E11D48)](#hệ-thống-mecha--biến-hình)

<br/>

<img src="docs/showcase/01_hero_full_burst.jpg" alt="DekaBase Robo 88.5m All-Out Full Burst vs Boss Daijinryuu 82m" width="100%"/>

*88.5m **DekaBase Robo** khai hỏa **Volcanic Buster (60 triệu mã lực)** kết hợp song laser gối **All-Out Full Burst** đối đầu **Boss Rồng Daijinryuu 82m** giữa trung tâm Megalo City.*

</div>

---

## ✨ Điểm Nổi Bật

- **2 Chiến Binh S.P.D. điều khiển được (`[F9]`):** **DekaMaster #100** (*Doggie Kruger* — Kiếm pháp D-Sword Vega & phản đạn laze) và **DekaRed #01** (*Banban Akaza* — Song súng D-Magnum 01/02 Akimbo & ghép nòng Hybrid Magnum), cùng quyền chỉ huy toàn bộ căn cứ.
- **Biến hình 3 hình thái chuẩn phim Toei (`[1]/[2]/[3]`):** **DekaBase HQ (68m)** → **DekaBase Crawler (82m)** → **DekaBase Robo (88.5m)** với chuỗi cắt cảnh đạo diễn đa góc máy (tùy chỉnh tốc độ `0.25×–2×`, chuyển góc camera, tua từng khung hình).
- **Nội thất Căn Cứ HQ 5 tầng đi bộ tự do:** Sảnh F1, Lò phản ứng F2, DekaRoom F3, Sảnh kính quan sát F4 (40m) và **Buồng lái Cầu Chỉ Huy F5 (48m)** có thang máy kính hoạt động trực tiếp.
- **Kho phóng 5 xe DekaMachine & Dekaranger Robo (45m) (`[4]/[5]`):** Mở 5 cửa kho Bay 01–05 phóng **PatStriker, PatGyror, PatRailer, PatArmor, PatSignaler**, hợp thể **Tokusou Gattai → Dekaranger Robo 45m** (lái trực tiếp hoặc bật AI đồng minh hỗ trợ).
- **Đại chiến Boss Rồng 82m Daijinryuu (`[F8]`):** AI phản xạ chiến đấu, đòn phun lửa tầm xa, dậm địa chấn, thanh máu Boss & hệ thống Phán Xét **Judgement Time (`[J]`)** nhân `2× DMG`.
- **Thành phố Megalo City & HUD Chiến Thuật S.P.D.:** 8 khu vực, bản đồ tác chiến (`[M]`), chu kỳ Ngày / Hoàng Hôn / Đêm (`[L]`), tối ưu hiệu năng cao trên **GTX 1650 4GB**.

---

## 📸 Hình Ảnh Gameplay Nổi Bật

### 1. Bộ 3 Hình Thái DekaBase & Thành Phố Megalo City
<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/showcase/02_dekabase_hq_megalo_city.jpg" alt="DekaBase HQ 68m tại Megalo City" width="100%"/>
      <br/><sub><b>DekaBase HQ (68m)</b> — Góc máy truyền hình tại Quảng trường S.P.D. Megalo City</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/showcase/03_dekabase_crawler.jpg" alt="DekaBase Crawler 82m khai hỏa" width="100%"/>
      <br/><sub><b>DekaBase Crawler (82m)</b> — Pháo đài bánh xích 165 km/h xả loạt 8 tên lửa & song pháo</sub>
    </td>
  </tr>
</table>

### 2. Đại Chiến Boss Kaiju 82m & Tỷ Lệ Thực 1:1
<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/showcase/04_boss_daijinryuu_clash.jpg" alt="Daijinryuu phun lửa vs Khiên Anubicium DekaBase Robo" width="100%"/>
      <br/><sub><b>Boss Rồng Daijinryuu (82m)</b> phun lửa va chạm trực diện Khiên Năng Lượng Anubicium</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/showcase/08_scale_robo_88m_vs_45m.jpg" alt="So sánh tỷ lệ 88.5m DekaBase Robo vs 45m Dekaranger Robo" width="100%"/>
      <br/><sub><b>Chuẩn Tỷ Lệ 2:1</b> — <b>DekaBase Robo (88.5m)</b> đứng cạnh <b>Dekaranger Robo (45m)</b></sub>
    </td>
  </tr>
</table>

### 3. Hai Chiến Binh S.P.D. — Bộ Chiến & Tuyệt Kỹ
<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/showcase/05_role_select_hub.jpg" alt="Hub chọn chiến binh DekaMaster #100 & DekaRed #01" width="100%"/>
      <br/><sub><b>Hub Chọn Chiến Binh 3D</b> — So sánh thông số & thử chiêu trực tiếp #100 vs #01</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/showcase/06_dekamaster_vega_impulse.jpg" alt="DekaMaster #100 Vega Impulse" width="100%"/>
      <br/><sub><b>DekaMaster #100</b> tung tuyệt kỹ <b>Vega Impulse</b> càn quét binh đoàn Alienizer</sub>
    </td>
  </tr>
</table>

### 4. Kho Phóng 5 Xe DekaMachine & Nội Thất Căn Cứ 5 Tầng
<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/showcase/07_hangar_5_dekamachines.jpg" alt="Kho 5 xe DekaMachine Bay 01-05" width="100%"/>
      <br/><sub><b>Launch Bay 01–05</b> — Phóng đồng thời 5 xe DekaMachine sẵn sàng Hợp Thể Gattai</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/showcase/09_hq_interior_f4_atrium.jpg" alt="Nội thất HQ Tầng F4 Atrium" width="100%"/>
      <br/><sub><b>Nội Thất HQ 5 Tầng (Tầng F4 · 40m)</b> — Đi bộ qua sảnh kính quan sát Boss ngoài đại lộ</sub>
    </td>
  </tr>
</table>

### 5. Buồng Lái Cầu Chỉ Huy D.B.D.S. (Tầng F5)
<div align="center">
  <img src="docs/showcase/10_bridge_cockpit_f5.jpg" alt="Buồng lái Cầu Chỉ Huy F5" width="92%"/>
  <br/><sub><b>Cầu Chỉ Huy D.B.D.S. (S.P.D. Earth Branch)</b> — Trực tiếp ngồi ghế lái điều khiển Mecha với kính HUD thực tế ảo</sub>
</div>

### 6. Chu Kỳ Ngày / Hoàng Hôn / Đêm & Thành Phố Megalo City
<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/showcase/11_megalo_city_sunset.jpg" alt="Megalo City và DekaBase HQ lúc hoàng hôn" width="100%"/>
      <br/><sub><b>Hoàng Hôn Megalo City</b> — Toàn cảnh cầu treo, thành phố và căn cứ DekaBase dưới nắng chiều</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/showcase/12_dekabase_hq_night.jpg" alt="DekaBase HQ 68m ban đêm" width="100%"/>
      <br/><sub><b>DekaBase HQ (68m) — Chế Độ Đêm</b> — Hệ thống đèn pha thể tích xanh–đỏ–trắng quét bầu trời sao</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/showcase/17_megalo_plaza_dekared.jpg" alt="DekaRed #01 tại quảng trường lục giác Megalo City" width="100%"/>
      <br/><sub><b>DekaRed #01</b> — Tuần tra tại Quảng trường lát gạch lục giác ngoài trời ở Megalo City</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/showcase/13_b1_hangar_patstriker.jpg" alt="Cận cảnh xe PatStriker trong hầm B1" width="100%"/>
      <br/><sub><b>Hầm Xe B1 — PatStriker #01</b> — Sơn bóng metallic micro-flake cùng dàn xe S.P.D. phía sau</sub>
    </td>
  </tr>
</table>

### 7. Chi Tiết Nội Thất Căn Cứ 5 Tầng (F1 → F4 → F5)
<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/showcase/14_hq_f1_atrium_hud.jpg" alt="Đại sảnh tầng F1 với DekaMaster và HUD" width="100%"/>
      <br/><sub><b>Đại Sảnh F1</b> — <b>DekaMaster #100</b> trên nền logo S.P.D. cùng hệ thống HUD tác chiến tiếng Việt</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/showcase/15_hq_f4_sky_lounge.jpg" alt="Sảnh kính tầng F4 nhìn ra Megalo City" width="100%"/>
      <br/><sub><b>Sảnh Kính F4 (Sky Lounge)</b> — Cổng vòm S.P.D., bàn điều khiển và tầm nhìn đường chân trời thành phố</sub>
    </td>
  </tr>
</table>
<div align="center">
  <img src="docs/showcase/16_hq_f5_command_bridge.jpg" alt="Buồng chỉ huy tầng F5 nhìn ra trung tâm Megalo City" width="92%"/>
  <br/><sub><b>Buồng Chỉ Huy F5</b> — Góc nhìn từ bảng điều khiển qua cửa sổ lục giác xuống trung tâm Megalo City</sub>
</div>

---

## ⚔️ Hệ Thống Nhân Vật & Mecha

### Chiến Binh Bộ Chiến
| Chiến Binh | Vũ Khí Chính | Lối Chơi & Tuyệt Kỹ |
| :--- | :--- | :--- |
| **DekaMaster #100** *(Doggie Kruger)* | **D-Sword Vega** | 4 chuỗi liên kiếm, **Phản Trảm Laze** (`RMB <= 0.38s`), Xoáy 360°, Cư Hợp, Cross-X, **Vega Impulse (`[X]`)** |
| **DekaRed #01** *(Banban Akaza)* | **Song Súng D-Magnum 01 & 02** | Gun-Fu Juukundou tầm xa 44m, Air Drop-Shot, **Xạ Kích Phản Đòn** (`RMB <= 0.38s`), ghép nòng **Hybrid Magnum (`[X]`)** |

### Hệ Thống Mecha & Biến Hình
| Đơn Vị | Kích Thước | Vai Trò & Kỹ Năng Nổi Bật |
| :--- | :---: | :--- |
| **DekaBase HQ** | `68m × 42m × 35m` | Căn cứ 5 tầng đi bộ tự do, Pháo phòng thủ, Khiên Aegis, Tổng Động Viên (`[R]`) |
| **DekaBase Crawler** | `44m × 82m × 35m` | Pháo đài bánh xích **Turbo Ram 165 km/h**, Pháo 4×4, Loạt 8 tên lửa, **Emerald 16 Nòng (`[R]`)** |
| **DekaBase Robo** | `88.5m` | Combo 5 đòn cận chiến, Khiên Anubicium, 10 tên lửa ngón tay, Catch-Rope, Song Laser Gối/Vai/Mắt, **Volcanic Buster 60M-HP (`[R]`)**, **All-Out Full Burst (`Shift+R`)** |
| **Dekaranger Robo + 5 Xe** | `45m` | Phóng 5 xe Bay 01–05 (`[5]`), Hợp thể Tokusou Gattai (`[C]`), Kiếm phán quyết, Signal Cannon, **Justice Flash (`[R]`)**, hỗ trợ AI đồng minh (`Shift+4`) |

### 4 Chế Độ Chơi
1. **Tự Do (Sandbox):** Khám phá toàn bộ Megalo City, nội thất HQ, 3 hình thái DekaBase, kho 5 xe & tùy chọn bật/tắt quái.
2. **Hòa Bình (Peaceful):** Tham quan kiến trúc căn cứ 5 tầng, thử biến hình và chụp ảnh không có địch.
3. **Tập Phim (Episode Mode — `[F2]`):** Pha 1 bộ chiến phá án Alienizer → Pha 2 biến hình đối đầu Boss Rồng Daijinryuu 82m.
4. **1 vs 100 — Bách Nhân Trảm (`[F3]`):** Tái hiện tập 13 kinh điển chống lại 100 quân Alienizer.

---

## 🎮 Bảng Điều Khiển Nhanh

<details open>
<summary><b>Bộ Chiến (DekaMaster #100 / DekaRed #01)</b></summary>

| Phím | Chức Năng |
| :--- | :--- |
| `W A S D` / `Shift` / `Space` | Di chuyển / Chạy nhanh / Nhảy |
| `Q` | Rút hoặc thu vũ khí (**D-Sword Vega** / **Song Súng D-Magnum**) |
| `LMB` / `Space + LMB` | Chuỗi combo chính / Đòn không kích (Air Helm Breaker / Air Drop-Shot) |
| `RMB` | Giữ thủ & phản tia laze (canh `<= 0.38s` = Phản đòn tức thì!) |
| `F` · `U` · `R` · `B` · `N` | Bộ 5 chiêu đặc biệt (Xoáy 360°, Cư Hợp / Quick-Draw, Thượng Trảm / Akimbo Burst, Bối Trảm, Cross-X) |
| `Z` / `MMB` · `Alt/Ctrl` | Khóa mục tiêu Alienizer · Phantom Dash né đòn |
| `K` · `J` · `X` | Face On hồi máu · **Judgement Time** (`2× DMG`) · Tuyệt kỹ **Vega Impulse / Hybrid Magnum** |

</details>

<details>
<summary><b>Điều Khiển Mecha, HQ 5 Tầng & Hệ Thống</b></summary>

| Phím | Chức Năng |
| :--- | :--- |
| `1` · `2` · `3` | Chuyển đổi hình thái: **HQ (68m)** · **Crawler (82m)** · **DekaBase Robo (88.5m)** |
| `4` / `Shift + 4` · `5` | Lái / Bật AI **Dekaranger Robo (45m)** · Mở 5 cửa kho phóng 5 xe DekaMachine |
| `LMB` · `Q` · `Shift` | Combo cận chiến / 10 Tên lửa ngón tay (`Shift+Q`: Catch-Rope) / Khiên Anubicium (`<=0.48s` chặn hoàn hảo) |
| `R` / `Shift + R` | Tuyệt kỹ theo hình thái (**Volcanic Buster**) / **All-Out Full Burst** |
| `F` · `U` · `T` · `H` · `O` | Song Laser Gối · Song Pháo Vai · Laser Mắt · Double Hammer · Đá Phá Giáp |
| `V` · `C` · `E` | Chuyển góc 1P Buồng lái / 3P · Đổi camera ghế lái · Tương tác cửa, thang máy `1–5`, bệ điều khiển |
| `M` · `L` · `F4` · `F6` · `F7` · `F8` · `F9` | Bản đồ Megalo City · Ngày/Hoàng hôn/Đêm · Sổ tay phím · Nhạc OST · Quái nhỏ · Boss Rồng 82m · Hub đổi nhân vật |

</details>

---

## 🏗️ Kiến Trúc & Cấu Trúc Dự Án

```text
dekabase_mecha/
├── project.godot                # Cấu hình Godot 4.8 Forward+ & Jolt Physics (tối ưu GTX 1650 4GB)
├── scenes/
│   ├── main_gameplay_sandbox.tscn   # Scene gameplay chính (Megalo City + HQ 5 tầng + Boss)
│   └── dekabase_viewer.tscn         # Scene kiểm tra rig & biến hình độc lập
├── scripts/
│   ├── gameplay/                # Controller DekaMaster/DekaRed, DekaBase 3 dạng, Dekaranger Robo, HQ 5 tầng, HUD, AI, SFX
│   ├── city/                    # Megalo City builder & layout 8 khu vực
│   ├── mecha/                   # Rig viewer & commander camera
│   └── ui/                      # Bản đồ tác chiến S.P.D. Tactical Map
├── shaders/                     # Shaders giáp Anubicium, tia laser Tokusatsu, nước Megalo, màn hình cầu chỉ huy
├── assets/                      # Model GLB tối ưu, PBR textures, âm thanh SFX/OST, font chữ
├── blueprints/                  # Bản vẽ kỹ thuật tỷ lệ 1:1 (HQ, Crawler, Robo)
├── tools/                       # Pipeline Blender CAD → GLB, Spatial Oracle QA & Godot live capture
├── docs/showcase/               # Bộ ảnh gameplay nổi bật cho README
└── README_BLENDER_PIPELINE.md   # Hướng dẫn chi tiết quy trình dựng 3D Blender → Godot
```

---

## 🚀 Cách Chạy Dự Án

### Yêu Cầu
- **Godot Engine 4.8** (Forward+ / Vulkan)
- GPU hỗ trợ Vulkan (đã tối ưu chạy mượt trên **NVIDIA GTX 1650 4GB** hoặc tương đương)

### Khởi Chạy Nhanh
```bash
git clone https://github.com/buidi2004/dekabase_mecha.git
cd dekabase_mecha
godot --path .
```
Hoặc mở trực tiếp tệp `project.godot` bằng Godot Editor và bấm **Run (`F5`)**.

- Xem chi tiết quy trình dựng mô hình 3D Hard-Surface từ Blender sang Godot tại **[README_BLENDER_PIPELINE.md](README_BLENDER_PIPELINE.md)**.
