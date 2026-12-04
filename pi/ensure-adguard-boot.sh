#!/bin/bash
# Durcit le démarrage auto d’AdGuard Home au boot du Pi.
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
  echo "Relance avec sudo."
  exit 1
fi

if [[ ! -x /opt/AdGuardHome/AdGuardHome ]]; then
  echo "AdGuardHome binaire manquant — lance d’abord install-adguard.sh"
  exit 1
fi

# Stub DNS systemd-resolved ne doit pas prendre :53 (AdGuard LAN).
# Le Pi lui-même résout via le routeur 192.168.0.1.
mkdir -p /etc/systemd/resolved.conf.d
cat >/etc/systemd/resolved.conf.d/adguard-no-stub.conf <<'EOF'
[Resolve]
DNSStubListener=no
DNS=192.168.0.1
FallbackDNS=9.9.9.9 1.1.1.1
Domains=~.
EOF
systemctl restart systemd-resolved 2>/dev/null || true
if [[ ! -L /etc/resolv.conf ]]; then
  printf 'nameserver 192.168.0.1\nnameserver 9.9.9.9\n' >/etc/resolv.conf
fi
if command -v nmcli >/dev/null 2>&1; then
  conn=$(nmcli -t -f NAME,DEVICE connection show --active | awk -F: '$2=="wlan0"{print $1; exit}')
  if [[ -n "${conn:-}" ]]; then
    nmcli connection modify "$conn" ipv4.dns "192.168.0.1" ipv4.ignore-auto-dns yes || true
    nmcli connection up "$conn" || true
  fi
fi

# Unit durcie : attend le réseau, redémarre toujours.
cat >/etc/systemd/system/AdGuardHome.service <<'EOF'
[Unit]
Description=AdGuard Home: Network-level blocker
ConditionFileIsExecutable=/opt/AdGuardHome/AdGuardHome
After=network-online.target systemd-resolved.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=/opt/AdGuardHome/AdGuardHome -s run
WorkingDirectory=/opt/AdGuardHome
Restart=always
RestartSec=5
StartLimitIntervalSec=0
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable AdGuardHome
systemctl restart AdGuardHome
sleep 2
systemctl --no-pager --full status AdGuardHome || true

# Vérifie ports
ss -tlnp | grep -E ':53|:80' || true
echo "OK — AdGuard Home enabled + Restart=always (survives reboot)"
