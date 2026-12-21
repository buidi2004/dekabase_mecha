================================================================================
DEKARED (#01) MOCAP / ANIMATION DROP FOLDER (100% FREE LINUX PIPELINE)
Banban Akaza · Song Súng D-Magnum 01/02 · Gun-Kata · Hybrid Magnum · SP License
================================================================================

Thư mục này chứa các clip chuyển động nguồn (.fbx, .bvh, .glb, .gltf) để tự động
retarget hàng loạt sang khung xương chuẩn Humanoid 22 xương của DekaRed bằng
Blender 4.2 LTS và xuất ra GLB + FBX cho Godot 4.8.

File BoneMap đi kèm (khớp 1:1 Godot 4.8 SkeletonProfileHumanoid, 22/22 xương chính):
  assets/animations/dekared_humanoid_bonemap.tres

--------------------------------------------------------------------------------
1. NGUỒN TẢI / TẠO CLIP CHUYỂN ĐỘNG MIỄN PHÍ
--------------------------------------------------------------------------------
Thả trực tiếp file (.fbx / .bvh / .glb) vào thư mục này từ các nguồn sau:

  [1] Mixamo (https://www.mixamo.com) — Miễn phí 100%
      - Chọn nhân vật Y-Bot / X-Bot (hoặc nhân vật bất kỳ) -> tìm động tác.
      - Thiết lập tải về khuyến nghị:
        * Format: FBX Binary (.fbx)
        * Skin: Without Skin (nhẹ nhất, đúng chuẩn retarget)
        * Frames per Second: 30
        * Keyframe Reduction: None
      - Mẹo: Với clip đi/chạy/né dùng cho di chuyển game, bật "In Place" trên
        Mixamo (hoặc thêm cờ --in-place khi chạy script ở mục 3).

  [2] Cascadeur Free (https://cascadeur.com/download) — AI Physics miễn phí
      - Cài bản Linux bằng script sẵn có của dự án:
          ./tools/install_cascadeur_linux.sh
      - Tự dựng hoặc chỉnh vật lý cho tư thế nhảy bắn Gun-Kata / Hybrid Magnum
        -> File > Export > FBX (.fbx) hoặc GLB (.glb) theo chuẩn Humanoid /
        Mixamo / UE rig.

  [3] QuickMagic (https://www.quickmagic.ai) — AI Video-to-Mocap
      - Quay video thực tế (ví dụ cảnh rút súng, giơ SP License, lăn né) ->
        tách xương tự động -> tải .fbx hoặc .bvh thả vào thư mục này.

  [4] Rokoko Video (https://www.rokoko.com/products/video) — AI Video-to-Mocap
      - Tải trực tiếp .fbx hoặc .bvh vào đây (hoặc tinh chỉnh ngay trong Blender
        GUI bằng addon Rokoko Studio Live v1.4.4 đã cài sẵn).

Từ khóa tìm kiếm đề xuất riêng cho phong cách DekaRed (#01):
  - `pistol idle`        : Tư thế thủ súng D-Magnum 01/02 khi chờ/ngắm
  - `pistol shoot`       : Bắn đơn, giật tay D-Magnum 01 hoặc liên thanh Gun-Kata
  - `pistol walk`        : Bước đi chiến thuật giữ súng ngang ngực/tầm mắt
  - `dual pistols`       : Song súng D-Magnum 01/02 & xoay người quét mục tiêu
  - `dodge roll`         : Lăn né nhanh kiểu hành động SPD rồi bật dậy bắn tiếp
  - `jump`               : Bật nhảy, đáp đất và bắn trên không (Gun-Kata trên không)
  - `martial arts kick`  : Đá xoay/đá tạt cận chiến trước khi kết liễu bằng súng
  - `action pose`        : Tư thế biến hình / giơ SP License ("Judgement!") / Hybrid Magnum

--------------------------------------------------------------------------------
2. QUY ƯỚC ĐẶT TÊN FILE
--------------------------------------------------------------------------------
Tên file (bỏ đuôi mở rộng) sẽ tự động trở thành tên Action / NLA Track trong GLB
và Godot 4.8. Nên đặt ngắn gọn, không dấu, dùng dấu gạch dưới:
  - idle_pistol.fbx
  - walk_pistol.fbx
  - shoot_dmagnum_01.fbx
  - dual_pistols_gunkata.fbx
  - hybrid_magnum_fire.glb
  - dodge_roll.fbx
  - jump_aerial.fbx
  - kick_martial_arts.fbx
  - action_pose_sp_license.fbx

--------------------------------------------------------------------------------
3. LỆNH RETARGET HÀNG LOẠT (1 LỆNH CLI DUY NHẤT)
--------------------------------------------------------------------------------
Chạy từ thư mục gốc dự án (/home/buidi/Documents/dekabase_mecha):

  /home/buidi/.local/bin/blender --background \
    --python tools/retarget_dekamaster_mocap.py -- \
    --rig exports/dekared_anim_kit/dekared_clean_rigged.blend \
    --in-dir assets/animations/dekared_mocap \
    --out exports/dekared_anim_kit/dekared_with_mocap.glb

Script tự động xử lý:
  - Nhận diện xương Mixamo (mixamorig:*), Cascadeur, AccuRIG (CC_Base_*),
    Rokoko, QuickMagic và Godot Humanoid -> map sang 22 xương chuẩn:
    Hips, Spine, Spine1, Spine2, Neck, Head,
    LeftShoulder, LeftArm, LeftForeArm, LeftHand,
    RightShoulder, RightArm, RightForeArm, RightHand,
    LeftUpLeg, LeftLeg, LeftFoot, LeftToeBase,
    RightUpLeg, RightLeg, RightFoot, RightToeBase.
  - Retarget theo không gian thế giới tôn trọng rest-pose + tỉ lệ chiều cao hông.
  - Bake từng clip thành NLA Action ở 30fps, kẹp chống lún bàn chân (Z >= 0.0),
    giữ nguyên 100% weight giáp cứng (rigid armor).
  - Xuất đồng thời `exports/dekared_anim_kit/dekared_with_mocap.glb` và file
    `.fbx` đi kèm.

Cờ tùy chọn hữu ích (đã hỗ trợ sẵn trong `tools/retarget_dekamaster_mocap.py`):
  --in-place         Xóa dịch chuyển ngang XY ở xương gốc (để clip chạy tại chỗ).
  --fps 30           Đổi tốc độ khung hình bake (mặc định: 30).
  --no-fbx           Chỉ xuất .glb, bỏ qua file .fbx.
  --out-blend <path> Lưu thêm file .blend chứa toàn bộ NLA Track để chỉnh tay.
  --recursive        Quét cả thư mục con bên trong --in-dir.

Khi import `dekared_with_mocap.glb` vào Godot 4.8:
  - Mở Import Dock -> Skeleton3D -> Retarget -> Bone Map -> chọn
    `res://assets/animations/dekared_humanoid_bonemap.tres` rồi nhấn Reimport.

--------------------------------------------------------------------------------
4. GẮN PROPS (props_dmagnum_and_license.glb) TRONG GODOT 4.8 BẰNG BoneAttachment3D
--------------------------------------------------------------------------------
Bộ đạo cụ rời `props_dmagnum_and_license.glb` chứa D-Magnum 01, D-Magnum 02 và
SP License. Tùy loại khung xương đang dùng, gắn `BoneAttachment3D` làm con trực
tiếp của `Skeleton3D` như sau:

  [A] Trên rig mocap chuẩn Humanoid (`dekared_with_mocap.glb` + BoneMap):
      - D-Magnum 01 (súng tay phải): `BoneAttachment3D` -> `bone_name = "RightHand"`
      - D-Magnum 02 (súng tay trái): `BoneAttachment3D` -> `bone_name = "LeftHand"`
      - SP License (giơ thẻ / đeo hông):
          * Khi đeo thắt lưng: `bone_name = "Hips"`
          * Khi giơ thẻ Judgement: `bone_name = "LeftHand"` (hoặc bật/tắt node con
            ẩn/hiện theo AnimationPlayer / track gọi hàm)
      - Chế độ Hybrid Magnum (ghép D-Magnum 01 + 02 thành súng trường nặng):
          * Gắn node gốc Hybrid Magnum vào `RightHand`, đặt `Transform3D` offset
            khớp báng súng vào lòng bàn tay phải và ẩn mesh D-Magnum 02 rời
            (hoặc chuyển vị trí tương đối theo xương tay phải).

  [B] Trên rig chiến đấu gốc có xương đạo cụ chuyên biệt (ví dụ rig gameplay):
      - D-Magnum 01: `BoneAttachment3D` -> `bone_name = "weapon_magnum_R"`
      - D-Magnum 02: `BoneAttachment3D` -> `bone_name = "weapon_magnum_L"`
      - SP License : `BoneAttachment3D` -> `bone_name = "weapon_license"` (nếu rig có)

  Các bước thao tác nhanh trong Scene Godot 4.8:
    1. Chuột phải vào node `Skeleton3D` -> Add Child Node -> `BoneAttachment3D`.
    2. Trong Inspector, đặt `Bone Name` là `RightHand`, `LeftHand`,
       `weapon_magnum_R`, hoặc `weapon_magnum_L` (tắt `Override Pose`).
    3. Kéo thả mesh tương ứng từ `props_dmagnum_and_license.glb` vào làm con của
       `BoneAttachment3D` đó.
    4. Căn lại `Position` / `Rotation` cục bộ của mesh con sao cho nòng súng hướng
       thẳng theo trục ngắm của bàn tay và cò súng nằm đúng vị trí ngón trỏ.

--------------------------------------------------------------------------------
5. ADDON BLENDER 4.2 MIỄN PHÍ ĐÃ CÀI SẴN (CHỈNH TAY TRONG GUI)
--------------------------------------------------------------------------------
Vào `Edit > Preferences > Add-ons` trong Blender 4.2 LTS để sử dụng ngay:
  - Mwni Animation Retargeting — retarget 100% offline, không cần đăng nhập.
  - Rokoko Studio Live v1.4.4  — hỗ trợ retarget, làm mượt clip & stream trực tiếp.
  - Rigify                     — tích hợp sẵn trong Blender 4.2 LTS để tinh chỉnh
                                 hoặc tạo rig điều khiển bổ sung khi cần.
