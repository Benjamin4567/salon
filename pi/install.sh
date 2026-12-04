#!/usr/bin/env bash
# Transforme un Raspberry Pi OS Lite 64-bit en appliance Salon.
# À lancer SUR le Pi 5, une fois, en root.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PI_DIR="$(cd "$(dirname "$0")" && pwd)"
BOOT=/boot/firmware
CONFIG="$BOOT/config.txt"
CMDLINE="$BOOT/cmdline.txt"

if [[ $(id -u) -ne 0 ]]; then
  echo "Lance ce script en root : sudo $0"
  exit 1
fi

if [[ ! -f "$CONFIG" ]]; then
  echo "Pas de $CONFIG — ce script doit tourner sur le Pi."
  exit 1
fi

echo "==> Paquets"
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y \
  cmake git build-essential \
  libgl1-mesa-dev libgles2-mesa-dev libegl1-mesa-dev \
  libdrm-dev libgbm-dev libsystemd-dev libinput-dev \
  libudev-dev libxkbcommon-dev fontconfig \
  ttf-mscorefonts-installer \
  fonts-noto-color-emoji fonts-noto-core fonts-dejavu-core \
  plymouth plymouth-themes \
  network-manager

fc-cache -f || true

echo "==> config.txt (Waveshare 10.1 DSI + KMS)"
cp -a "$CONFIG" "$CONFIG.bak.$(date +%s)"

ensure_line() {
  local file="$1"
  local line="$2"
  grep -Fqx "$line" "$file" || printf '\n%s\n' "$line" >> "$file"
}

# L'image Lite a déjà souvent dtoverlay=vc4-kms-v3d. On n'en ajoute pas un second.
if ! grep -qE '^dtoverlay=vc4-kms-v3d' "$CONFIG"; then
  ensure_line "$CONFIG" 'dtoverlay=vc4-kms-v3d'
fi

sed -i 's/^display_auto_detect=.*/display_auto_detect=0/' "$CONFIG"
if ! grep -q '^display_auto_detect=' "$CONFIG"; then
  ensure_line "$CONFIG" 'display_auto_detect=0'
fi

ensure_line "$CONFIG" 'disable_splash=1'
ensure_line "$CONFIG" 'max_framebuffers=2'
ensure_line "$CONFIG" 'disable_fw_kms_setup=1'

if ! grep -q 'vc4-kms-dsi-waveshare-panel-v2' "$CONFIG"; then
  cat >> "$CONFIG" <<'EOF'

#DSI1 Use
dtoverlay=vc4-kms-dsi-waveshare-panel-v2,10_1_inch_a
#DSI0 Use
# dtoverlay=vc4-kms-dsi-waveshare-panel-v2,10_1_inch_a,dsi0
EOF
fi

echo "==> cmdline.txt (console paysage + splash silencieux)"
python3 - <<'PY'
from pathlib import Path
p = Path("/boot/firmware/cmdline.txt")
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

echo "==> flutter-pi"
if [[ ! -x /usr/local/bin/flutter-pi ]]; then
  tmp=/tmp/flutter-pi
  rm -rf "$tmp"
  git clone --depth 1 https://github.com/ardera/flutter-pi.git "$tmp"
  cmake -S "$tmp" -B "$tmp/build"
  cmake --build "$tmp/build" -j"$(nproc)"
  cmake --install "$tmp/build"
fi

echo "==> Dossiers appliance"
mkdir -p /opt/salon /var/lib/salon /var/lib/salon/photos /var/lib/salon/reports /usr/share/plymouth/themes/salon
mkdir -p /etc/salon
chmod 700 /etc/salon
# Config claire legacy → migrée en config.enc chiffré au 1er démarrage de l'app.
if [[ ! -f /var/lib/salon/config.enc && ! -f /var/lib/salon/config.json ]]; then
  cp "$ROOT/assets/config/default.json" /var/lib/salon/config.json
  chmod 600 /var/lib/salon/config.json
fi
if [[ -f /var/lib/salon/config.json ]]; then
  chmod 600 /var/lib/salon/config.json || true
fi
if [[ -f /var/lib/salon/config.enc ]]; then
  chmod 600 /var/lib/salon/config.enc || true
fi

echo "==> Plymouth"
cp "$PI_DIR/plymouth/salon.plymouth" /usr/share/plymouth/themes/salon/
cp "$PI_DIR/plymouth/salon.script" /usr/share/plymouth/themes/salon/
if command -v plymouth-set-default-theme >/dev/null; then
  plymouth-set-default-theme salon || true
fi
if command -v update-initramfs >/dev/null; then
  update-initramfs -u || true
fi

echo "==> systemd : uniquement Flutter, pas de bureau"
systemctl set-default multi-user.target
systemctl disable lightdm.service 2>/dev/null || true
systemctl disable gdm.service 2>/dev/null || true
systemctl disable lightdm 2>/dev/null || true
systemctl disable graphical.target 2>/dev/null || true
systemctl disable getty@tty1.service 2>/dev/null || true

cp "$PI_DIR/systemd/salon.service" /etc/systemd/system/salon.service
systemctl daemon-reload
systemctl enable salon.service

echo
echo "Appliance prête."
echo "1. Compile le bundle Flutter sur le PC :  scripts/build-pi.ps1"
echo "2. Copie-le vers /opt/salon"
echo "3. reboot"
echo
echo "Si l'écran est noir, teste l'autre port DSI (dsi0) dans $CONFIG"
echo "Si le tactile est de travers, ajoute swapxy,invx à l'overlay."
