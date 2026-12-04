#!/bin/bash
# Installe matplotlib pour les PDF chauffage Salon.
set -euo pipefail
run() { printf '%s\n' "${SALON_SUDO_PASS:-${SUDO_PASS:-}}" | sudo -S "$@" 2>/dev/null; }
run apt-get update -qq
run apt-get install -y -qq python3-matplotlib python3-pil
chmod +x /opt/salon/heating_report.py 2>/dev/null || true
echo "OK matplotlib pour rapports chauffage"
