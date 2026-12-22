# Canon EOS Manager

Native desktop application for **GNU/Linux (Debian 13)** on **`x86_64` (`amd64`)** and **`aarch64` (`arm64`)** to inspect, manage, and control **Canon EOS** cameras over USB/PTP using **`libgphoto2`** (C/C++ shared library `libcamera_bridge.so` consumed from **Flutter** via **`dart:ffi`** with **Material 3 Expressive** UI).

Verified on real hardware with a **Canon EOS 450D** (`04a9:3145`), and built to work with any Canon EOS body supported by `libgphoto2`.

---

## Features

* **Summary:** total shutter actuations (`shuttercounter`), color-coded battery indicator (green / orange / red / blinking below 15%), remaining shots, SD card space, EOS identity, clock sync (**Local system time** / **UTC** + host NTP status), and live PTP console.
* **SD / PTP:** storage capacity and usage bar, supported capabilities, capture/display formats, and device PTP properties (`0xd402`, `0xd407`, `0xd406`).
* **Control:** non-blocking **Live View** (off the UI thread), real-time 32-bin luminance histogram, rule-of-thirds grid, 5× zoom, Canon OEM format controls (`L`/`M`/`S`, `Fine`/`Normal`), manual focus steps (`<<<` `<` `>` `>>>`), shutter button with real-time status LED (**red → orange → green**), and **RAM → PC** transfer.
* **Image:** full PTP configuration tree (`/main/actions`, `/main/settings`, `/main/status`, `/main/imgsettings`, `/main/capturesettings`, `/main/other`) honoring `Type` and `Readonly`.
* **Diagnostics & Themes:** pre-flight environment checker (`libgphoto2`, `udev` rule, `plugdev` group, `gvfs-gphoto2`), `pkexec` repair helper, and persistent themes (**Dark**, **Light**, **AMOLED**) with 4 accent palettes (**Violet**, **Blue**, **Green**, **Gray**).
* **Automatic locale:** displays **Spanish (Spain)** when the OS locale is `es_ES` / `es-ES`; otherwise defaults to **English**.

---

## Dependencies (Debian 13)

### Runtime (`.deb`)
* `libc6`, `libstdc++6`, `libgtk-3-0`
* `libgphoto2-6t64`, `libgphoto2-port12t64` (older Debian/Ubuntu: `libgphoto2-6`, `libgphoto2-port12`)
* Recommended: `gphoto2`, `policykit-1`

### Build from source
```bash
sudo apt-get update
sudo apt-get install -y \
  clang cmake ninja-build pkg-config \
  libgtk-3-dev liblzma-dev \
  libgphoto2-dev libgphoto2-6t64 libgphoto2-port12t64 \
  gphoto2 dpkg-dev policykit-1
```
**Flutter SDK** (`stable`) with Linux desktop enabled:
```bash
flutter config --enable-linux-desktop
```

---

## Installation (`.deb`)

Download `canon-eos-manager-<version>-<amd64|arm64>.deb` from **GitHub Releases** and install it:

```bash
sudo dpkg -i canon-eos-manager-*.deb
sudo apt-get install -f   # only if any runtime dependency is missing
```

Installed files:
* Binary and libraries (including `libcamera_bridge.so`) in `/opt/canon-eos-450d-manager/`
* Symlink in `/usr/bin/canon-eos-450d-manager`
* GNOME desktop entry in `/usr/share/applications/canon-eos-450d-manager.desktop`
* `hicolor` icons (`48`–`512 px`)
* `udev` rule in `/etc/udev/rules.d/99-canon-eos-450d.rules`

### Clean uninstall

```bash
sudo apt-get remove canon-eos-450d-manager   # removes app, launcher, and icons
sudo apt-get purge canon-eos-450d-manager    # also removes the udev rule
```

---

## USB Permissions & `udev`

To run without `sudo`/`root`:

```bash
sudo ./packaging/scripts/install-udev.sh
sudo usermod -aG plugdev "$USER"
```
Log out and back in after adding your user to `plugdev`.

### Avoid duplicate dock icons in GNOME (`gvfs-gphoto2`)

If GNOME auto-mounts the camera via `gvfs-gphoto2-volume-monitor` (causing duplicate *Canon Digital Camera* dock icons or USB claim error `-53`):

```bash
systemctl --user stop gvfs-gphoto2-volume-monitor.service
systemctl --user mask gvfs-gphoto2-volume-monitor.service
systemctl --user restart gvfs-daemon
```
*(Reversible with `systemctl --user unmask gvfs-gphoto2-volume-monitor.service`.)*

---

## Local Build & Packaging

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

## CI/CD (GitHub Actions)

[`.github/workflows/build-release.yml`](.github/workflows/build-release.yml) automatically reads the app version from `pubspec.yaml`, runs `flutter analyze`, and builds in parallel on native **`ubuntu-24.04` (`amd64`)** and **`ubuntu-24.04-arm` (`arm64`)** runners:

* **`develop` & pull requests:** `debug` builds uploaded as workflow artifacts.
* **`main` / `master` / `v*` tags:** `release` builds (`.tar.gz` + `.deb`) automatically published to **GitHub Releases**.

---

## Notes

* **Clock sync:** `/main/actions/syncdatetime=1` applies **UTC** on older EOS bodies; by default the app writes the UNIX epoch directly to `/main/settings/datetime` and provides an explicit **Local time / UTC** selector.
* **Logs:** app logs are written to `/tmp/canon_eos_450d.log` and native bridge logs to `/tmp/canon_eos_450d_native.log`.
* **Layout:**
  ```text
  CanonUI/
  ├── .github/workflows/build-release.yml
  ├── assets/images/                        # icon.png and logo_canon.png
  ├── lib/                                  # Flutter app (FFI, models, services, theme, screens)
  ├── linux/                                # Official Flutter Linux runner
  ├── native/                               # C/C++ libgphoto2 bridge (portable x86_64/arm64 CMake)
  ├── packaging/                            # .desktop, hicolor icons, udev rule, and build scripts
  ├── test/                                 # Widget tests
  └── pubspec.yaml
  ```
