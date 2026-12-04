#!/bin/bash
# Renomme chambre -> salon sur un clone chambre (chemins, hostname, services).
set -euo pipefail

PASS="${1:-chambre}"
run() { printf '%s\n' "$PASS" | sudo -S "$@" 2>/dev/null; }

echo "==> Stop chambre"
run systemctl stop chambre || true
run systemctl disable chambre || true

echo "==> Hostname salon"
run hostnamectl set-hostname salon
if [[ -f /etc/hosts ]]; then
  run sed -i 's/\bchambre\b/salon/g' /etc/hosts || true
fi

echo "==> Dossiers"
[[ -d /opt/chambre && ! -d /opt/salon ]] && run mv /opt/chambre /opt/salon
[[ -d /var/lib/chambre && ! -d /var/lib/salon ]] && run mv /var/lib/chambre /var/lib/salon
[[ -d /etc/chambre && ! -d /etc/salon ]] && run mv /etc/chambre /etc/salon
[[ -d /usr/share/plymouth/themes/chambre && ! -d /usr/share/plymouth/themes/salon ]] \
  && run mv /usr/share/plymouth/themes/chambre /usr/share/plymouth/themes/salon || true

run mkdir -p /opt/salon /var/lib/salon /etc/salon
run chmod 700 /etc/salon || true

echo "==> Plymouth theme files"
if [[ -d /usr/share/plymouth/themes/salon ]]; then
  run bash -c 'cd /usr/share/plymouth/themes/salon && for f in chambre.*; do [[ -e "$f" ]] && mv "$f" "salon.${f#chambre.}" || true; done'
  run sed -i 's/chambre/salon/g; s/Chambre/Salon/g; s/CHAMBRE/SALON/g' \
    /usr/share/plymouth/themes/salon/salon.plymouth \
    /usr/share/plymouth/themes/salon/salon.script 2>/dev/null || true
  if command -v plymouth-set-default-theme >/dev/null; then
    run plymouth-set-default-theme salon || true
  fi
fi

echo "==> systemd units"
if [[ -f /etc/systemd/system/chambre.service ]]; then
  run cp /etc/systemd/system/chambre.service /etc/systemd/system/salon.service
  run sed -i 's|/opt/chambre|/opt/salon|g; s|/var/lib/chambre|/var/lib/salon|g; s|/etc/chambre|/etc/salon|g; s/CHAMBRE_/SALON_/g; s/Chambre/Salon/g; s/chambre/salon/g' \
    /etc/systemd/system/salon.service
  run systemctl disable chambre.service || true
  run rm -f /etc/systemd/system/chambre.service
fi
for u in chambre-bridge chambre-ls chambre-hotspot; do
  src=/etc/systemd/system/${u}.service
  dst=/etc/systemd/system/${u/chambre/salon}.service
  if [[ -f "$src" ]]; then
    run cp "$src" "$dst"
    run sed -i 's|/opt/chambre|/opt/salon|g; s|/var/lib/chambre|/var/lib/salon|g; s|/etc/chambre|/etc/salon|g; s/CHAMBRE_/SALON_/g; s/chambre/salon/g; s/Chambre/Salon/g' "$dst"
    run systemctl disable "$u" || true
    run rm -f "$src"
  fi
done

# udev
if [[ -f /etc/udev/rules.d/99-chambre-touch.rules ]]; then
  run mv /etc/udev/rules.d/99-chambre-touch.rules /etc/udev/rules.d/99-salon-touch.rules || true
fi

echo "==> Replace remaining chambre strings under /opt/salon text files"
if [[ -d /opt/salon ]]; then
  run bash -c 'grep -rl chambre /opt/salon --include="*.sh" --include="*.py" --include="*.service" --include="*.html" --include="*.json" --include="*.yaml" --include="*.yml" --include="*.conf" 2>/dev/null | while read -r f; do sed -i "s/chambre/salon/g; s/Chambre/Salon/g; s/CHAMBRE/SALON/g" "$f"; done' || true
fi

run systemctl daemon-reload
run systemctl enable salon.service || true

echo "==> Done rename"
hostname
ls -d /opt/salon /var/lib/salon /etc/salon
systemctl cat salon.service | head -25
