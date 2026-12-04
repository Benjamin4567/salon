#!/bin/bash -e
# Installe flutter-pi, le tableau Flutter, Plymouth, et la config Waveshare DSI.
# Exécuté pendant la construction de l'image (pi-gen), PAS sur le Pi de Benjamin.

install -d "${ROOTFS_DIR}/opt/salon"
install -d "${ROOTFS_DIR}/var/lib/salon"
install -d "${ROOTFS_DIR}/usr/share/plymouth/themes/salon"
install -d "${ROOTFS_DIR}/etc/udev/rules.d"
install -d "${ROOTFS_DIR}/etc/systemd/system"

# --- flutter-pi (binaire compilé pour ARM64 dans le rootfs) ---
on_chroot << 'EOF'
set -e
if [[ ! -x /usr/local/bin/flutter-pi ]]; then
  rm -rf /tmp/flutter-pi
  git clone --depth 1 https://github.com/ardera/flutter-pi.git /tmp/flutter-pi
  cmake -S /tmp/flutter-pi -B /tmp/flutter-pi/build
  cmake --build /tmp/flutter-pi/build -j"$(nproc)"
  cmake --install /tmp/flutter-pi/build
  rm -rf /tmp/flutter-pi
fi
fc-cache -f || true
EOF

# --- Bundle Flutter (préparé sur le PC dans dist/salon) ---
BUNDLE_SRC="${STAGE_DIR}/files/opt/salon"
if [[ -d "${BUNDLE_SRC}" ]] && [[ -f "${BUNDLE_SRC}/kernel_blob.bin" || -f "${BUNDLE_SRC}/app.so" || -d "${BUNDLE_SRC}/fonts" ]]; then
  rsync -a --delete "${BUNDLE_SRC}/" "${ROOTFS_DIR}/opt/salon/"
else
  echo "ATTENTION: dist/salon absent — image sans app Flutter."
  echo "Lance d'abord scripts/build-pi.ps1 puis rebuild l'image."
  # Marqueur pour que le service sache qu'il manque le bundle
  echo "missing-bundle" > "${ROOTFS_DIR}/opt/salon/MISSING"
fi

install -m 644 files/var/lib/salon/config.json "${ROOTFS_DIR}/var/lib/salon/config.json"
install -m 644 files/usr/share/plymouth/themes/salon/salon.plymouth \
  "${ROOTFS_DIR}/usr/share/plymouth/themes/salon/salon.plymouth"
install -m 644 files/usr/share/plymouth/themes/salon/salon.script \
  "${ROOTFS_DIR}/usr/share/plymouth/themes/salon/salon.script"
install -m 644 files/etc/udev/rules.d/99-salon-touch.rules \
  "${ROOTFS_DIR}/etc/udev/rules.d/99-salon-touch.rules"
install -m 644 files/etc/systemd/system/salon.service \
  "${ROOTFS_DIR}/etc/systemd/system/salon.service"

# --- Boot : Waveshare 10.1 DSI + splash silencieux ---
on_chroot << 'EOF'
set -e

CFG=/boot/firmware/config.txt
if [[ ! -f "$CFG" ]]; then
  CFG=/boot/config.txt
fi

# backup
cp -a "$CFG" "${CFG}.bak.salon" || true

# désactive auto-detect écran
if grep -q '^display_auto_detect=' "$CFG"; then
  sed -i 's/^display_auto_detect=.*/display_auto_detect=0/' "$CFG"
else
  printf '\ndisplay_auto_detect=0\n' >> "$CFG"
fi

grep -qE '^dtoverlay=vc4-kms-v3d' "$CFG" || printf '\ndtoverlay=vc4-kms-v3d\n' >> "$CFG"
grep -qxF 'disable_splash=1' "$CFG" || printf 'disable_splash=1\n' >> "$CFG"
grep -qxF 'max_framebuffers=2' "$CFG" || printf 'max_framebuffers=2\n' >> "$CFG"
grep -qxF 'disable_fw_kms_setup=1' "$CFG" || printf 'disable_fw_kms_setup=1\n' >> "$CFG"

if ! grep -q 'vc4-kms-dsi-waveshare-panel-v2' "$CFG"; then
  cat >> "$CFG" <<'OVERLAY'

#DSI1 Use
dtoverlay=vc4-kms-dsi-waveshare-panel-v2,10_1_inch_a
#DSI0 Use
# dtoverlay=vc4-kms-dsi-waveshare-panel-v2,10_1_inch_a,dsi0
OVERLAY
fi

CMDLINE=/boot/firmware/cmdline.txt
[[ -f "$CMDLINE" ]] || CMDLINE=/boot/cmdline.txt
python3 - <<'PY'
from pathlib import Path
for p in (Path("/boot/firmware/cmdline.txt"), Path("/boot/cmdline.txt")):
    if not p.exists():
        continue
    parts = p.read_text().strip().split()
    wanted = [
        "video=DSI-1:800x1280@60,rotate=90",
        "quiet",
        "splash",
        "logo.nologo",
        "vt.global_cursor_default=0",
    ]
    for token in reversed(wanted):
        key = token.split("=")[0]
        parts = [x for x in parts if not x.startswith(key + "=") and x != key]
        parts.insert(0, token)
    p.write_text(" ".join(parts) + "\n")
PY

# Plymouth
if command -v plymouth-set-default-theme >/dev/null 2>&1; then
  plymouth-set-default-theme salon || true
fi
if command -v update-initramfs >/dev/null 2>&1; then
  update-initramfs -u || true
fi

# Appliance : pas de bureau, uniquement Flutter
systemctl set-default multi-user.target
systemctl enable salon.service
systemctl disable getty@tty1.service 2>/dev/null || true
systemctl disable lightdm.service 2>/dev/null || true
systemctl disable gdm3.service 2>/dev/null || true
EOF
