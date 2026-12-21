================================================================================
DEKAMASTER MOCAP / ANIMATION DROP FOLDER (100% FREE LINUX PIPELINE)
================================================================================

Thư mục này chứa các file chuyển động nguồn (.fbx, .bvh, .glb) để tự động
retarget hàng loạt sang khung xương chuẩn Humanoid của DekaMaster bằng Blender
4.2 LTS và xuất ra GLB + FBX cho Godot 4.8.

--------------------------------------------------------------------------------
1. NGUỒN TẢI / TẠO CLIP CHUYỂN ĐỘNG MIỄN PHÍ
--------------------------------------------------------------------------------
Bạn có thể thả trực tiếp file (.fbx / .bvh / .glb) vào thư mục này từ:

  [1] Mixamo (https://www.mixamo.com) — Miễn phí 100%
      - Chọn nhân vật Y-Bot / X-Bot hoặc nhân vật bất kỳ -> chọn động tác.
      - Tải về với thiết lập:
        * Format: FBX Binary (.fbx)
        * Skin: Without Skin (nhẹ nhất) hoặc With Skin đều được
        * Frames per Second: 30 (hoặc 60)
        * Keyframe Reduction: None

  [2] Cascadeur Free Basic (https://cascadeur.com/download) — AI Physics miễn phí
      - Cài bản Linux bằng helper: ./tools/install_cascadeur_linux.sh
      - Tạo/chỉnh động tác vật lý -> File > Export > FBX (.fbx) hoặc GLB (.glb)
        (khuyến nghị chuẩn Humanoid / Mixamo / UE rig).

  [3] QuickMagic (https://www.quickmagic.ai) — AI Video-to-Mocap
      - Quay video thực tế -> tách chuyển động -> tải .fbx hoặc .bvh.

  [4] Rokoko Video (https://www.rokoko.com/products/video) — AI Video-to-Mocap
      - Tải .fbx hoặc .bvh trực tiếp vào đây (hoặc chỉnh trong Blender GUI bằng
        addon Rokoko Studio Live / Mwni Animation Retargeting đã cài sẵn).

--------------------------------------------------------------------------------
2. QUY ƯỚC ĐẶT TÊN FILE
--------------------------------------------------------------------------------
Tên file (không tính đuôi mở rộng) sẽ tự động trở thành tên Action / NLA Track
khi xuất sang GLB & Godot 4.8. Nên đặt ngắn gọn, không dấu, dùng gạch dưới:
  - idle_combat.fbx
  - walk_forward.fbx
  - run_sprint.fbx
  - sword_slash_01.fbx
  - sword_combo_finisher.glb
  - dodge_roll.bvh

--------------------------------------------------------------------------------
3. CHẠY RETARGET HÀNG LOẠT (CLI — KHÔNG CẦN MỞ GUI)
--------------------------------------------------------------------------------
Chạy từ thư mục gốc dự án (/home/buidi/Documents/dekabase_mecha):

  /home/buidi/.local/bin/blender --background \
    --python tools/retarget_dekamaster_mocap.py -- \
    --rig exports/dekamaster_anim_kit/dekamaster_clean_rigged.blend \
    --in-dir assets/animations/dekamaster_mocap \
    --out exports/dekamaster_anim_kit/dekamaster_with_mocap.glb

Script sẽ tự động:
  - Nhận diện xương Mixamo (mixamorig:*), Cascadeur, AccuRIG (CC_Base_*),
    Rokoko, và Godot Humanoid.
  - Retarget xoay theo không gian thế giới tôn trọng rest-pose + tỉ lệ chiều cao
    hông (hip height ratio).
  - Bake sạch từng clip vào NLA Action, kẹp chống lún bàn chân (Z >= 0.0),
    giữ nguyên 100% weight giáp cứng (rigid armor).
  - Xuất đồng thời .glb (cho Godot 4.8) và .fbx cùng thư mục đích.

--------------------------------------------------------------------------------
4. CHỈNH TAY TRONG BLENDER 4.2 GUI (TÙY CHỌN)
--------------------------------------------------------------------------------
Hai addon miễn phí đã được cài sẵn trong Blender 4.2 (Edit > Preferences > Add-ons):
  - Animation Retargeting (Mwni) — 100% offline, không cần đăng nhập.
  - Rokoko Studio Live for Blender (v1.4.4) — hỗ trợ retarget & stream.
  - Rigify (tích hợp sẵn trong Blender 4.2 LTS).
