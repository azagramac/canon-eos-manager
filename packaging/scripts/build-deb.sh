#!/usr/bin/env bash
set -euo pipefail

# Usage: ./packaging/scripts/build-deb.sh [amd64|arm64] [version] [release|debug]
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ARCH="${1:-$(dpkg --print-architecture)}"
VERSION="${2:-$(grep -E '^version:' "${ROOT_DIR}/pubspec.yaml" | head -n1 | awk '{print $2}' | cut -d'+' -f1)}"
MODE="${3:-release}"
PKG_NAME="canon-eos-manager"
BIN_NAME="canon_eos_manager"
OUT_DIR="${ROOT_DIR}/dist"
STAGE="$(mktemp -d "/tmp/deb-${PKG_NAME}-${VERSION}-${ARCH}.XXXXXX")"
trap 'rm -rf "${STAGE}"' EXIT

case "${MODE}" in
  release) DEB_SUFFIX="" ;;
  debug)   DEB_SUFFIX="-debug" ;;
  *) echo "Unsupported build mode: ${MODE} (expected release or debug)" >&2; exit 1 ;;
esac

case "${ARCH}" in
  amd64|x86_64) ARCH="amd64"; FLUTTER_ARCH="x64" ;;
  arm64|aarch64) ARCH="arm64"; FLUTTER_ARCH="arm64" ;;
  *) echo "Unsupported architecture: ${ARCH}" >&2; exit 1 ;;
esac

BUNDLE_DIR="${ROOT_DIR}/build/linux/${FLUTTER_ARCH}/${MODE}/bundle"
if [[ ! -d "${BUNDLE_DIR}" ]]; then
  echo "Flutter bundle not found at ${BUNDLE_DIR}. Run build-bundle.sh first." >&2
  exit 1
fi

mkdir -p \
  "${STAGE}/DEBIAN" \
  "${STAGE}/opt/${PKG_NAME}" \
  "${STAGE}/etc/udev/rules.d" \
  "${STAGE}/usr/share/applications" \
  "${STAGE}/usr/share/icons/hicolor" \
  "${STAGE}/usr/bin"
chmod 0755 "${STAGE}" "${STAGE}/DEBIAN"

cp -a "${BUNDLE_DIR}/." "${STAGE}/opt/${PKG_NAME}/"
cp -f "${ROOT_DIR}/native/build/libcamera_bridge.so"* "${STAGE}/opt/${PKG_NAME}/lib/"
cp -f "${ROOT_DIR}/packaging/udev/99-canon-eos.rules" "${STAGE}/etc/udev/rules.d/99-canon-eos.rules"
cp -f "${ROOT_DIR}/packaging/desktop/canon-eos-manager.desktop" "${STAGE}/usr/share/applications/${PKG_NAME}.desktop"
cp -a "${ROOT_DIR}/packaging/icons/hicolor/." "${STAGE}/usr/share/icons/hicolor/"
ln -sf "/opt/${PKG_NAME}/${BIN_NAME}" "${STAGE}/usr/bin/${PKG_NAME}"

cat > "${STAGE}/DEBIAN/control" <<EOF
Package: ${PKG_NAME}
Version: ${VERSION}
Section: graphics
Priority: optional
Architecture: ${ARCH}
Depends: libc6, libstdc++6, libgtk-3-0 | libgtk-3-0t64, libgphoto2-6 | libgphoto2-6t64, libgphoto2-port12 | libgphoto2-port12t64
Recommends: gphoto2, policykit-1
Maintainer: Canon EOS Manager Maintainers <noreply@github.com>
Homepage: https://github.com/azagramac/canon-eos-manager
Description: Native GNU/Linux desktop manager for Canon EOS cameras (USB/PTP)
 Flutter Linux desktop application built with Material 3 Expressive and a
 native C/C++ libgphoto2 bridge (libcamera_bridge.so) for Canon EOS cameras.
EOF

cat > "${STAGE}/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
rm -f /etc/udev/rules.d/99-canon-eos-*.rules || true
if command -v udevadm >/dev/null 2>&1; then
  udevadm control --reload-rules || true
  udevadm trigger --action=add --attr-match=idVendor=04a9 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t /usr/share/icons/hicolor || true
fi
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database /usr/share/applications || true
fi
exit 0
EOF
chmod 0755 "${STAGE}/DEBIAN/postinst"

cat > "${STAGE}/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
case "$1" in
  remove|purge)
    rm -rf /opt/canon-eos-manager || true
    rm -f /usr/bin/canon-eos-manager || true
    if [ "$1" = "purge" ]; then
      rm -f /etc/udev/rules.d/99-canon-eos.rules || true
    fi
    if command -v udevadm >/dev/null 2>&1; then
      udevadm control --reload-rules || true
      udevadm trigger --action=add --attr-match=idVendor=04a9 || true
    fi
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
      gtk-update-icon-cache -f -t /usr/share/icons/hicolor || true
    fi
    if command -v update-desktop-database >/dev/null 2>&1; then
      update-desktop-database /usr/share/applications || true
    fi
    ;;
esac
exit 0
EOF
chmod 0755 "${STAGE}/DEBIAN/postrm"

mkdir -p "${OUT_DIR}"
DEB_FILE="${OUT_DIR}/canon-eos-manager-${VERSION}${DEB_SUFFIX}-${ARCH}.deb"
dpkg-deb --build --root-owner-group "${STAGE}" "${DEB_FILE}"
echo "Debian package created: ${DEB_FILE}"
