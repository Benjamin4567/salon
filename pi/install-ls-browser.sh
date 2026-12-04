#!/bin/bash
# Installe Chromium + X léger + pont pour la page Lausanne-Sport.
set -euo pipefail
run() {
  if [[ "$(id -u)" -eq 0 ]]; then
    "$@"
  else
    printf '%s\n' "${SALON_SUDO_PASS:-salon}" | sudo -S "$@"
  fi
}

echo "==> Paquets navigateur kiosque"
run apt-get update -qq
run apt-get install -y -qq chromium xserver-xorg xinit \
  || run apt-get install -y -qq chromium-browser xserver-xorg xinit

run mkdir -p /var/lib/salon/chromium-ls /opt/salon/systemd
run cp -f /opt/salon/salon-bridge.py /opt/salon/salon-bridge.py
run cp -f /opt/salon/ls-kiosk.html /opt/salon/ls-kiosk.html
run cp -f /opt/salon/ls-kiosk-start.sh /opt/salon/ls-kiosk-start.sh
run chmod +x /opt/salon/salon-bridge.py /opt/salon/ls-kiosk-start.sh /opt/salon/install-ls-browser.sh

run cp -f /opt/salon/systemd/salon-bridge.service /etc/systemd/system/salon-bridge.service
run cp -f /opt/salon/systemd/salon-ls.service /etc/systemd/system/salon-ls.service

# Unité salon avec Conflicts (depuis le bundle)
if [[ -f /opt/salon/systemd/salon.service ]]; then
  run cp -f /opt/salon/systemd/salon.service /etc/systemd/system/salon.service
fi

run systemctl daemon-reload
run systemctl enable --now salon-bridge.service
echo "OK — icône ballon dans le rail → site LS · bouton ← Salon pour revenir"
