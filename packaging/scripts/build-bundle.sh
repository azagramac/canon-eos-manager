#!/usr/bin/env bash
set -euo pipefail

# Usage: ./packaging/scripts/build-bundle.sh [version] [release|debug]
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VERSION="${1:-$(grep -E '^version:' "${ROOT_DIR}/pubspec.yaml" | head -n1 | awk '{print $2}' | cut -d'+' -f1)}"
MODE="${2:-release}"
HOST_ARCH="$(uname -m)"

case "${MODE}" in
  release) CMAKE_TYPE="Release" ;;
  debug)   CMAKE_TYPE="Debug" ;;
  *) echo "Unsupported build mode: ${MODE} (expected release or debug)" >&2; exit 1 ;;
esac

case "${HOST_ARCH}" in
  x86_64)        ARCH="amd64"; FLUTTER_ARCH="x64" ;;
  aarch64|arm64) ARCH="arm64"; FLUTTER_ARCH="arm64" ;;
  *) echo "Unsupported architecture: ${HOST_ARCH}" >&2; exit 1 ;;
esac

echo "[1/4] Building native bridge libcamera_bridge.so (${ARCH}, ${CMAKE_TYPE})..."
cmake -S "${ROOT_DIR}/native" -B "${ROOT_DIR}/native/build" -DCMAKE_BUILD_TYPE="${CMAKE_TYPE}"
cmake --build "${ROOT_DIR}/native/build" -j"$(nproc)"

echo "[2/4] Building Flutter Linux application (${ARCH}, ${MODE})..."
cd "${ROOT_DIR}"
if [[ ! -f "linux/runner/main.cc" ]]; then
  flutter create --platforms=linux --project-name canon_eos_450d_manager .
fi
flutter pub get
flutter build linux "--${MODE}" --dart-define="APP_VERSION=${VERSION}"

BUNDLE_DIR="${ROOT_DIR}/build/linux/${FLUTTER_ARCH}/${MODE}/bundle"
echo "[3/4] Bundling libcamera_bridge.so, icon, .desktop and udev rule..."
mkdir -p "${BUNDLE_DIR}/lib" "${BUNDLE_DIR}/packaging/udev" "${BUNDLE_DIR}/packaging/desktop" "${BUNDLE_DIR}/packaging/icons"
cp -f "${ROOT_DIR}/native/build/libcamera_bridge.so"* "${BUNDLE_DIR}/lib/"
cp -f "${ROOT_DIR}/packaging/udev/99-canon-eos-450d.rules" "${BUNDLE_DIR}/packaging/udev/"
cp -f "${ROOT_DIR}/packaging/desktop/canon-eos-450d-manager.desktop" "${BUNDLE_DIR}/packaging/desktop/"
cp -f "${ROOT_DIR}/packaging/icons/canon-eos-450d-manager.png" "${BUNDLE_DIR}/packaging/icons/"

mkdir -p "${ROOT_DIR}/dist"
SUFFIX=""
if [[ "${MODE}" == "debug" ]]; then
  SUFFIX="-debug"
fi
TAR_FILE="${ROOT_DIR}/dist/canon-eos-450d-manager_${VERSION}${SUFFIX}_${ARCH}.tar.gz"
echo "[4/4] Archiving ${TAR_FILE}..."
tar -C "${BUNDLE_DIR}" -czf "${TAR_FILE}" .
echo "Bundle created: ${TAR_FILE}"
