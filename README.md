<div align="center">
  <img width="200" alt="Canon EOS Manager" src="https://github.com/user-attachments/assets/5a1ceb14-117e-4449-94e3-365dec81cc44" />
  <h1>Canon EOS Manager</h1>
</div>

Native desktop application for **GNU/Linux** on **`x86_64` (`amd64`)** and **`aarch64` (`arm64`)** built with **Flutter** and **Material 3 Expressive** to inspect, manage, and control **Canon EOS** cameras over USB/PTP using **`libgphoto2`** (`libcamera_bridge.so` consumed via **`dart:ffi`**).

Camera model, firmware, serial numbers, capabilities, and PTP configuration nodes are detected dynamically upon USB connection for any Canon EOS body supported by `libgphoto2`.

---

## 🖼️ Screenshots

| 🌙 Dark | ☀️ Light |
| :---: | :---: |
| <img alt="Dark view 1" src="https://github.com/user-attachments/assets/19cbe891-96be-4348-89ac-dc10a9ce3de9" width="100%" /> | <img alt="Light view 1" src="https://github.com/user-attachments/assets/76f4854b-d263-48d1-8991-c9d4f6924d11" width="100%" /> |
| <img alt="Dark view 2" src="https://github.com/user-attachments/assets/a192d5b1-a06b-45ac-af1d-621346a38b0d" width="100%" /> | <img alt="Light view 2" src="https://github.com/user-attachments/assets/bbd0e701-4f33-4857-baee-86dcdd2866a0" width="100%" /> |
| <img alt="Dark view 3" src="https://github.com/user-attachments/assets/91c6ced1-664e-4fb0-9d0c-5e159b4c38b4" width="100%" /> | <img alt="Light view 3" src="https://github.com/user-attachments/assets/6ea4f20e-8e35-4408-89da-3d232945c9b7" width="100%" /> |

---

## ✨ Features

* 📊 **Summary:** total shutter actuations (`shuttercounter`), color-coded battery indicator (green / orange / red / blinking below 15%), remaining shots, SD card space, EOS identity, clock sync (**Local system time** / **UTC** + host NTP status), and live PTP console.
* 💾 **SD / PTP:** storage capacity and usage bar, supported capabilities, capture/display formats, and device PTP properties (`0xd402`, `0xd407`, `0xd406`).
* 🎥 **Control:** non-blocking **Live View** (off the UI thread), real-time 32-bin luminance histogram, rule-of-thirds grid, 5× zoom, Canon OEM format controls (`L`/`M`/`S`, `Fine`/`Normal`), manual focus steps (`<<<` `<` `>` `>>>`).
* 🎛️ **Image:** full PTP configuration tree (`/main/actions`, `/main/settings`, `/main/status`, `/main/imgsettings`, `/main/capturesettings`, `/main/other`) honoring `Type` and `Readonly`.
* 🛡️ **Diagnostics & Themes:** pre-flight environment checker (`libgphoto2`, `udev` rule, `plugdev` group, `gvfs-gphoto2`), `pkexec` repair helper, and persistent themes (**Dark**, **Light**) with 4 accent palettes (**Violet**, **Blue**, **Green**, **Gray**).

---

## 📦 Dependencies (Debian / Ubuntu)

### ⚙️ Runtime (`.deb`)
* `libc6`, `libstdc++6`, `libgtk-3-0` (or `libgtk-3-0t64`)
* `libgphoto2-6t64`, `libgphoto2-port12t64` (older Debian/Ubuntu: `libgphoto2-6`, `libgphoto2-port12`)
* Recommended: `gphoto2`, `policykit-1`

### 🛠️ Build from source
```bash
sudo apt-get update
sudo apt-get install -y \
  clang cmake ninja-build pkg-config \
  libgtk-3-dev liblzma-dev \
  libgphoto2-dev gphoto2 dpkg-dev policykit-1
```
**Flutter SDK** (`stable`) with Linux desktop enabled:
```bash
flutter config --enable-linux-desktop
```

---

## 🚀 Installation (`.deb`)

Download `canon-eos-manager-<version>-<amd64|arm64>.deb` from **GitHub Releases** and install it:

```bash
sudo dpkg -i canon-eos-manager-*.deb
sudo apt-get install -f   # only if any runtime dependency is missing
```

Installed files:
* Binary and libraries (including `libcamera_bridge.so`) in `/opt/canon-eos-manager/`
* Symlink in `/usr/bin/canon-eos-manager`
* GNOME desktop entry in `/usr/share/applications/canon-eos-manager.desktop`
* `hicolor` icons (`48`–`512 px`)
* `udev` rule in `/etc/udev/rules.d/99-canon-eos.rules`

### 🧹 Clean uninstall

```bash
sudo apt-get remove canon-eos-manager   # removes app, launcher, and icons
sudo apt-get purge canon-eos-manager    # also removes the udev rule
```

---

## 🔌 USB Permissions & `udev`

To run without `sudo`/`root`:

```bash
sudo ./packaging/scripts/install-udev.sh
sudo usermod -aG plugdev "$USER"
```
Log out and back in after adding your user to `plugdev`.

### 🖥️ Avoid duplicate dock icons in GNOME (`gvfs-gphoto2`)

If GNOME auto-mounts the camera via `gvfs-gphoto2-volume-monitor` (causing duplicate *Canon Digital Camera* dock icons or USB claim error `-53`):

```bash
systemctl --user stop gvfs-gphoto2-volume-monitor.service
systemctl --user mask gvfs-gphoto2-volume-monitor.service
systemctl --user restart gvfs-daemon
```
*(Reversible with `systemctl --user unmask gvfs-gphoto2-volume-monitor.service`.)*

---

## 🔨 Local Build & Packaging

```bash
chmod +x packaging/scripts/*.sh
./packaging/scripts/build-bundle.sh         # version auto-read from pubspec.yaml
./packaging/scripts/build-deb.sh amd64      # or arm64 on aarch64 hosts
```

Artifacts are written to `dist/`:
* `canon-eos-manager-<version>-<arch>.tar.gz` (or `-debug-<arch>.tar.gz`)
* `canon-eos-manager-<version>-<arch>.deb` (release)
* `canon-eos-manager-<version>-debug-<arch>.deb` (debug)

---

## 🤖 CI/CD (GitHub Actions)

[`.github/workflows/build-release.yml`](.github/workflows/build-release.yml) automatically resolves the app version from `pubspec.yaml`, runs `flutter analyze`, and builds in parallel on native **`ubuntu-latest` (`amd64`)** and **`ubuntu-24.04-arm` (`arm64`)** runners:

* 🧪 **`develop` & feature branches:** `debug` pre-releases (`v<version>-develop.<n>`).
* 🏷️ **`main` / `master` / `v*` tags:** `release` builds (`.tar.gz` + `.deb` + `SHA256SUMS.txt`) published to **GitHub Releases**.

---

## 📝 Notes

* 🕒 **Clock sync:** `/main/actions/syncdatetime=1` applies **UTC** on EOS bodies; by default the app writes the UNIX epoch directly to `/main/settings/datetime` and provides an explicit **Local time / UTC** selector.
* 📄 **Logs:** app logs are written to `/tmp/canon_eos_manager.log` and native bridge logs to `/tmp/canon_eos_manager_native.log`.
* 📂 **Layout:**
  ```text
  canon-eos-manager/
  ├── .github/workflows/build-release.yml
  ├── assets/images/                        # icon.png and logo_canon.png
  ├── lib/                                  # Flutter app (FFI, models, services, theme, screens)
  ├── linux/                                # Official Flutter Linux runner
  ├── native/                               # C/C++ libgphoto2 bridge (portable x86_64/arm64 CMake)
  ├── packaging/                            # .desktop, hicolor icons, udev rule, and build scripts
  ├── test/                                 # Widget tests
  └── pubspec.yaml
  ```
