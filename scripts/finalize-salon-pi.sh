#!/bin/bash
# Finalise le clone : user SSH salon, plus de chambre / adguard / n8n.
set -euo pipefail
PASS_OLD="${1:-chambre}"
PASS_NEW="${2:-salon}"
run() { printf '%s\n' "$PASS_OLD" | sudo -S "$@" 2>/dev/null; }

echo "==> Stop extras"
run systemctl stop AdGuardHome 2>/dev/null || true
run systemctl disable AdGuardHome 2>/dev/null || true
run systemctl stop chambre-vnc chambre-vnc-raw 2>/dev/null || true
run systemctl disable chambre-vnc chambre-vnc-raw 2>/dev/null || true
run rm -f /etc/systemd/system/chambre-vnc.service /etc/systemd/system/chambre-vnc-raw.service 2>/dev/null || true

# n8n / mosquitto containers (noms hérités chambre)
if command -v docker >/dev/null 2>&1; then
  run docker rm -f n8n-n8n-1 chambre-mosquitto 2>/dev/null || true
  # Ne touche pas zigbee/tuya si utiles au salon — seulement n8n + ancien mosquitto nommé chambre
fi
# Dossiers n8n / AdGuard
run rm -rf /opt/n8n /opt/AdGuardHome 2>/dev/null || true

echo "==> Hostname + hosts"
run hostnamectl set-hostname salon
run sed -i 's/\bchambre\b/salon/g' /etc/hosts || true

echo "==> systemd User=salon (avant rename user)"
if [[ -f /etc/systemd/system/salon.service ]]; then
  run sed -i 's/User=chambre/User=salon/g; s/Group=chambre/Group=salon/g; s|/home/chambre|/home/salon|g' \
    /etc/systemd/system/salon.service
fi
for f in /etc/systemd/system/salon-*.service; do
  [[ -f "$f" ]] || continue
  run sed -i 's/User=chambre/User=salon/g; s/Group=chambre/Group=salon/g; s|/home/chambre|/home/salon|g' "$f"
done

echo "==> Rename Linux user chambre -> salon"
if id chambre >/dev/null 2>&1 && ! id salon >/dev/null 2>&1; then
  run groupmod -n salon chambre || true
  run usermod -l salon -d /home/salon -m chambre
fi
if id salon >/dev/null 2>&1; then
  # sudo -S lit la 1re ligne (mdp), chpasswd lit la suite
  printf '%s\n%s\n' "$PASS_OLD" "salon:${PASS_NEW}" | sudo -S chpasswd 2>/dev/null || true
  if [[ -d /etc/sudoers.d ]]; then
    run bash -c 'grep -rl chambre /etc/sudoers.d 2>/dev/null | while read -r f; do sed -i "s/chambre/salon/g" "$f"; done' || true
  fi
fi

# Nettoyage résidus
run rm -rf /opt/chambre /var/lib/chambre /etc/chambre 2>/dev/null || true
run rm -rf /var/lib/salon/chevet /var/lib/salon/remote 2>/dev/null || true
run rm -f /etc/systemd/system/chambre*.service 2>/dev/null || true
run systemctl daemon-reload || true

# Config display name if plaintext config exists
if [[ -f /var/lib/salon/config.json ]]; then
  run python3 - <<'PY'
import json
from pathlib import Path
p=Path('/var/lib/salon/config.json')
try:
  d=json.loads(p.read_text())
  old = (d.get('nestDeviceName') or '').strip()
  if old in ('', 'Salon Benjamin', 'Chambre Benjamin', 'Chambre'):
    d['nestDeviceName'] = 'Salon'
  d.pop('adguardMonitorEnabled', None)
  d.pop('adguardUrl', None)
  p.write_text(json.dumps(d, ensure_ascii=False, indent=2)+'\n')
  print('config.json updated nestDeviceName=', d.get('nestDeviceName'))
except Exception as e:
  print('config.json skip', e)
PY
fi

run systemctl restart salon || true
echo "==> DONE"
hostname
getent passwd salon || true
id salon || true
systemctl is-active salon || true
# Preuve : plus de user chambre
id chambre 2>/dev/null && echo "WARN: chambre still exists" || echo "OK: no user chambre"
