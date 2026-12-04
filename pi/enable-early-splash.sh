#!/usr/bin/env bash
# Active un boot 100 % splash (style téléphone / Windows) :
# écran plein, animé, sans logs kernel ni getty.
# Sur le Pi :  sudo bash pi/enable-early-splash.sh
set -euo pipefail

PI_DIR="$(cd "$(dirname "$0")" && pwd)"

if [[ $(id -u) -ne 0 ]]; then
  echo "Lance en root : sudo bash $0"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
if ! command -v plymouth-set-default-theme >/dev/null 2>&1; then
  echo "==> Installation Plymouth"
  apt-get update -qq
  apt-get install -y -qq plymouth plymouth-themes
fi

echo "==> Thème Plymouth animé"
mkdir -p /usr/share/plymouth/themes/salon
cp "$PI_DIR/plymouth/salon.plymouth" /usr/share/plymouth/themes/salon/
cp "$PI_DIR/plymouth/salon.script" /usr/share/plymouth/themes/salon/

mkdir -p /etc/initramfs-tools/conf.d
cat >/etc/initramfs-tools/conf.d/plymouth <<'EOF'
# Salon — splash dès l'initramfs
FRAMEBUFFER=y
EOF

# Hooks DRM utiles sur Pi 5 / DSI
HOOKS=/etc/initramfs-tools/modules
touch "$HOOKS"
for mod in drm drm_kms_helper vc4 v3d; do
  grep -qxF "$mod" "$HOOKS" 2>/dev/null || echo "$mod" >> "$HOOKS"
done

plymouth-set-default-theme -R salon

echo "==> cmdline silencieuse (plus de code à l’écran)"
for CMDLINE in /boot/firmware/cmdline.txt /boot/cmdline.txt; do
  [[ -f "$CMDLINE" ]] || continue
  python3 - <<PY
from pathlib import Path
p = Path("$CMDLINE")
parts = p.read_text().strip().split()
# Déplace la console loin de tty1 (écran)
parts = [x for x in parts if not x.startswith("console=") and x != "console"]
# Garde serial si présent historiquement : on force tty3 pour le framebuffer
wanted = [
    "quiet",
    "splash",
    "logo.nologo",
    "vt.global_cursor_default=0",
    "loglevel=0",
    "plymouth.ignore-serial-consoles",
    "systemd.show_status=false",
    "rd.systemd.show_status=false",
    "rd.udev.log_level=3",
    "console=tty3",
]
# Retire anciennes clés puis ajoute
keys = {t.split("=")[0] for t in wanted}
parts = [x for x in parts if x.split("=")[0] not in keys and x not in keys]
# quiet/splash tôt dans la ligne
parts = wanted + parts
p.write_text(" ".join(parts) + "\n")
print("updated", p)
PY
done

echo "==> config.txt (pas de rainbow firmware)"
for CFG in /boot/firmware/config.txt /boot/config.txt; do
  [[ -f "$CFG" ]] || continue
  grep -qxF 'disable_splash=1' "$CFG" || printf '\ndisable_splash=1\n' >> "$CFG"
  # Pas de logo raspberry au boot GPU
  grep -qxF 'disable_overscan=1' "$CFG" || true
done

echo "==> Service salon + masque console tty1"
cp "$PI_DIR/systemd/salon.service" /etc/systemd/system/salon.service
systemctl daemon-reload
systemctl enable salon.service
systemctl disable getty@tty1.service 2>/dev/null || true
systemctl mask getty@tty1.service 2>/dev/null || true
mkdir -p /etc/systemd/journald.conf.d
cat >/etc/systemd/journald.conf.d/salon-quiet.conf <<'EOF'
[Journal]
ForwardToConsole=no
MaxLevelConsole=warning
EOF

echo "==> Initramfs"
update-initramfs -u

echo
echo "OK — reboot pour le nouveau démarrage :"
echo "  sudo reboot"
