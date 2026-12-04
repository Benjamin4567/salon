#!/usr/bin/env bash
# Remet le boot / splash comme avant (écran noir après enable-early-splash).
# Sur le Pi : sudo bash restore-boot.sh
set -euo pipefail

PI_DIR="$(cd "$(dirname "$0")" && pwd)"

if [[ $(id -u) -ne 0 ]]; then
  echo "Lance en root : sudo bash $0"
  exit 1
fi

echo "==> Service salon (version stable)"
cp "$PI_DIR/systemd/salon.service" /etc/systemd/system/salon.service
systemctl daemon-reload
systemctl enable salon.service
systemctl enable getty@tty1.service 2>/dev/null || true

echo "==> Plymouth simple (ou text si problème DRM)"
mkdir -p /usr/share/plymouth/themes/salon
cp "$PI_DIR/plymouth/salon.plymouth" /usr/share/plymouth/themes/salon/
cp "$PI_DIR/plymouth/salon.script" /usr/share/plymouth/themes/salon/
rm -f /etc/initramfs-tools/conf.d/plymouth

# Thème text = plus sûr pour DSI si le script casse l'affichage
if command -v plymouth-set-default-theme >/dev/null 2>&1; then
  if [[ -d /usr/share/plymouth/themes/text ]]; then
    plymouth-set-default-theme -R text || plymouth-set-default-theme text || true
  else
    plymouth-set-default-theme -R salon || plymouth-set-default-theme salon || true
  fi
fi

update-initramfs -u || true

echo "==> Redémarrage salon"
systemctl restart salon.service || true
systemctl --no-pager --full status salon.service || true

echo
echo "OK. Si l'écran est encore noir : sudo reboot"
