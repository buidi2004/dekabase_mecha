#!/usr/bin/env bash
# ==============================================================================
# Cascadeur Free Basic — Official Linux (Ubuntu 24.04 / Linux Mint 22) Helper
# ==============================================================================
# - Checks required Cascadeur runtime libraries (Qt6/XCB, LAPACK, OpenGL, etc.).
# - Unpacks an officially downloaded cascadeur-linux*.tgz / .tar.gz archive from
#   $HOME/Downloads into $HOME/Applications/cascadeur-linux.
# - Creates a launcher wrapper and freedesktop .desktop shortcut.
# - NEVER bypasses authentication or download gates: if no archive is found,
#   prints clear Vietnamese instructions to download manually from cascadeur.com.
# ==============================================================================

set -euo pipefail

DOWNLOADS_DIR="${HOME}/Downloads"
INSTALL_DIR="${HOME}/Applications/cascadeur-linux"
DESKTOP_DIR="${HOME}/.local/share/applications"
DESKTOP_FILE="${DESKTOP_DIR}/cascadeur.desktop"
ARCHIVE_OVERRIDE=""
CHECK_ONLY=0
INSTALL_DEPS=0

usage() {
  cat <<'EOF'
Sử dụng: ./tools/install_cascadeur_linux.sh [tùy chọn]

Tùy chọn:
  --archive <đường_dẫn>      Chỉ định trực tiếp file cascadeur-linux*.tgz/.tar.gz
  --install-dir <thư_mục>    Thư mục giải nén (mặc định: ~/Applications/cascadeur-linux)
  --check-only               Chỉ kiểm tra thư viện runtime và file tải về, không giải nén
  --install-deps             Chạy sudo apt install cho các thư viện còn thiếu
  -h, --help                 Hiện hướng dẫn này
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --archive)
      ARCHIVE_OVERRIDE="${2:?Thiếu đường dẫn sau --archive}"
      shift 2
      ;;
    --install-dir)
      INSTALL_DIR="${2:?Thiếu đường dẫn sau --install-dir}"
      shift 2
      ;;
    --check-only)
      CHECK_ONLY=1
      shift
      ;;
    --install-deps)
      INSTALL_DEPS=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "[LỖI] Tùy chọn không hợp lệ: $1" >&2
      usage
      exit 2
      ;;
  esac
done

echo "======================================================================"
echo "  Cascadeur Linux Helper (Ubuntu 24.04 / Linux Mint 22)"
echo "======================================================================"

# ------------------------------------------------------------------------------
# 1. Check required Ubuntu 24.04 runtime libraries for Cascadeur Linux
# ------------------------------------------------------------------------------
REQUIRED_PKGS=(
  libxcb-cursor0
  libxcb-ewmh2
  libxcb-icccm4
  libxcb-image0
  libxcb-keysyms1
  libxcb-randr0
  libxcb-render-util0
  libxcb-shape0
  libxcb-xinerama0
  libxcb-xkb1
  libxkbcommon-x11-0
  liblapack3
  libblas3
  libglu1-mesa
  libegl1
  libopengl0
  libgl1
  libfontconfig1
  libdbus-1-3
  libnss3
  libpulse0
)

# Handle Ubuntu 24.04 t64 audio transition cleanly
if dpkg-query -W -f='${Status}\n' libasound2t64 2>/dev/null | grep -q "install ok installed"; then
  ALSA_PKG="libasound2t64"
elif dpkg-query -W -f='${Status}\n' libasound2 2>/dev/null | grep -q "install ok installed"; then
  ALSA_PKG="libasound2"
else
  ALSA_PKG="libasound2t64"
fi
REQUIRED_PKGS+=("${ALSA_PKG}")

MISSING_PKGS=()
echo ""
echo "[1/3] Kiểm tra thư viện runtime Linux cho Cascadeur:"
for pkg in "${REQUIRED_PKGS[@]}"; do
  if dpkg-query -W -f='${Status}\n' "$pkg" 2>/dev/null | grep -q "install ok installed"; then
    printf "  [OK]    %s\n" "$pkg"
  else
    printf "  [THIẾU] %s\n" "$pkg"
    MISSING_PKGS+=("$pkg")
  fi
done

if [[ ${#MISSING_PKGS[@]} -gt 0 ]]; then
  echo ""
  echo "  -> Còn thiếu ${#MISSING_PKGS[@]} thư viện cần thiết cho Cascadeur Qt6/Physics:"
  echo "     sudo apt update && sudo apt install -y ${MISSING_PKGS[*]}"
  if [[ "$INSTALL_DEPS" -eq 1 && "$CHECK_ONLY" -eq 0 ]]; then
    echo ""
    echo "  -> Đang cài đặt các thư viện còn thiếu qua apt..."
    sudo apt update
    sudo apt install -y "${MISSING_PKGS[@]}"
  fi
else
  echo "  -> Tất cả thư viện runtime Linux cần thiết đã sẵn sàng!"
fi

# ------------------------------------------------------------------------------
# 2. Locate official Cascadeur Linux archive in ~/Downloads
# ------------------------------------------------------------------------------
echo ""
echo "[2/3] Tìm gói cài đặt Cascadeur Linux chính thức:"

FOUND_ARCHIVE=""
if [[ -n "$ARCHIVE_OVERRIDE" ]]; then
  if [[ -f "$ARCHIVE_OVERRIDE" ]]; then
    FOUND_ARCHIVE="$ARCHIVE_OVERRIDE"
  else
    echo "[LỖI] Không tìm thấy file: $ARCHIVE_OVERRIDE" >&2
    exit 1
  fi
else
  shopt -s nullglob
  candidates=(
    "${DOWNLOADS_DIR}"/cascadeur-linux*.tgz
    "${DOWNLOADS_DIR}"/cascadeur-linux*.tar.gz
    "${DOWNLOADS_DIR}"/Cascadeur-linux*.tgz
    "${DOWNLOADS_DIR}"/Cascadeur-linux*.tar.gz
  )
  shopt -u nullglob

  if [[ ${#candidates[@]} -gt 0 ]]; then
    # Pick the newest archive by modification time
    FOUND_ARCHIVE="$(ls -t "${candidates[@]}" | head -n 1)"
  fi
fi

if [[ -z "$FOUND_ARCHIVE" ]]; then
  echo "  -> Chưa tìm thấy file cascadeur-linux*.tgz / .tar.gz trong ${DOWNLOADS_DIR}."
  echo ""
  echo "======================================================================"
  echo "  HƯỚNG DẪN TẢI CASCADEUR FREE BASIC CHÍNH THỨC (MIỄN PHÍ 100%)"
  echo "======================================================================"
  echo "  1. Mở trình duyệt và truy cập trang tải chính thức:"
  echo "       https://cascadeur.com/download"
  echo "  2. Đăng nhập (hoặc tạo tài khoản Cascadeur Free Basic miễn phí)."
  echo "  3. Chọn phiên bản Linux (.tgz / .tar.gz) và lưu vào thư mục:"
  echo "       ${DOWNLOADS_DIR}/"
  echo "  4. Sau khi tải xong, chạy lại lệnh:"
  echo "       ./tools/install_cascadeur_linux.sh"
  if [[ ${#MISSING_PKGS[@]} -gt 0 ]]; then
    echo "     (Hoặc kèm --install-deps để tự cài thêm: ${MISSING_PKGS[*]})"
  fi
  echo ""
  echo "  Mẹo xuất animation cho DekaMaster:"
  echo "  - Trong Cascadeur, xuất .fbx hoặc .glb rồi thả vào:"
  echo "      assets/animations/dekamaster_mocap/"
  echo "  - Sau đó chạy tools/retarget_dekamaster_mocap.py để batch retarget!"
  echo "======================================================================"
  exit 0
fi

echo "  [TÌM THẤY] ${FOUND_ARCHIVE}"

if [[ "$CHECK_ONLY" -eq 1 ]]; then
  echo ""
  echo "[CHECK-ONLY] Hoàn tất kiểm tra. Bỏ --check-only để giải nén vào ${INSTALL_DIR}."
  exit 0
fi

# ------------------------------------------------------------------------------
# 3. Unpack archive cleanly into ~/Applications/cascadeur-linux & create launcher
# ------------------------------------------------------------------------------
echo ""
echo "[3/3] Giải nén vào ${INSTALL_DIR} và tạo Desktop Launcher..."

TMP_STAGE="$(mktemp -d)"
trap 'rm -rf "${TMP_STAGE}"' EXIT

tar -xzf "${FOUND_ARCHIVE}" -C "${TMP_STAGE}"

# If archive extracts to a single top-level directory, unwrap it cleanly
shopt -s nullglob dotglob
entries=("${TMP_STAGE}"/*)
shopt -u nullglob dotglob

SRC_ROOT="${TMP_STAGE}"
if [[ ${#entries[@]} -eq 1 && -d "${entries[0]}" ]]; then
  SRC_ROOT="${entries[0]}"
fi

mkdir -p "$(dirname "${INSTALL_DIR}")"
rm -rf "${INSTALL_DIR}"
mv "${SRC_ROOT}" "${INSTALL_DIR}"

# Locate Cascadeur executable
CASC_BIN=""
for candidate in \
  "${INSTALL_DIR}/cascadeur" \
  "${INSTALL_DIR}/bin/cascadeur" \
  "${INSTALL_DIR}/Cascadeur"; do
  if [[ -f "$candidate" ]]; then
    CASC_BIN="$candidate"
    chmod +x "$CASC_BIN"
    break
  fi
done

if [[ -z "$CASC_BIN" ]]; then
  CASC_BIN="$(find "${INSTALL_DIR}" -maxdepth 3 -type f -iname "cascadeur" | head -n 1 || true)"
  if [[ -n "$CASC_BIN" ]]; then
    chmod +x "$CASC_BIN"
  fi
fi

if [[ -z "$CASC_BIN" ]]; then
  echo "[CẢNH BÁO] Đã giải nén vào ${INSTALL_DIR} nhưng chưa tìm thấy binary 'cascadeur'." >&2
  echo "           Vui lòng kiểm tra nội dung thư mục: ls -la ${INSTALL_DIR}" >&2
  exit 1
fi

# Create wrapper script with clean Qt XCB fallback on Linux Mint / Ubuntu 24.04
WRAPPER="${INSTALL_DIR}/run_cascadeur.sh"
cat > "${WRAPPER}" <<EOF
#!/usr/bin/env bash
set -euo pipefail
export QT_QPA_PLATFORM="\${QT_QPA_PLATFORM:-xcb}"
cd "$(dirname "${CASC_BIN}")"
exec "${CASC_BIN}" "\$@"
EOF
chmod +x "${WRAPPER}"

# Detect icon if bundled inside archive
CASC_ICON="$(find "${INSTALL_DIR}" -maxdepth 4 -type f \( -iname "*cascadeur*.png" -o -iname "*cascadeur*.svg" -o -iname "icon*.png" \) | head -n 1 || true)"
[[ -z "$CASC_ICON" ]] && CASC_ICON="applications-graphics"

mkdir -p "${DESKTOP_DIR}"
cat > "${DESKTOP_FILE}" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=Cascadeur
GenericName=3D Physics Keyframe Animation
Comment=AI-assisted 3D physics animation software (Free Basic)
Exec=${WRAPPER} %f
Icon=${CASC_ICON}
Path=${INSTALL_DIR}
Terminal=false
Categories=Graphics;3DGraphics;AudioVideo;
StartupNotify=true
EOF
chmod +x "${DESKTOP_FILE}"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "${DESKTOP_DIR}" 2>/dev/null || true
fi

echo ""
echo "======================================================================"
echo "  CÀI ĐẶT CASCADEUR LINUX THÀNH CÔNG!"
echo "======================================================================"
echo "  Thư mục cài đặt : ${INSTALL_DIR}"
echo "  Thực thi        : ${WRAPPER}"
echo "  Desktop Entry   : ${DESKTOP_FILE}"
if [[ ${#MISSING_PKGS[@]} -gt 0 && "$INSTALL_DEPS" -eq 0 ]]; then
  echo ""
  echo "  [LƯU Ý] Nhớ cài các thư viện còn thiếu trước khi mở Cascadeur:"
  echo "    sudo apt update && sudo apt install -y ${MISSING_PKGS[*]}"
fi
echo ""
echo "  Sau khi xuất animation (.fbx / .glb) từ Cascadeur, thả vào:"
echo "    /home/buidi/Documents/dekabase_mecha/assets/animations/dekamaster_mocap/"
echo "======================================================================"
