#!/bin/bash
# Si aucun Wi-Fi client n'est connecté après le boot, ouvre un hotspot
# "SSID Salon-Benjamin (mot de passe via SALON_HOTSPOT_PASS) pour configurer depuis le téléphone.
set -e
sleep 8
export LANG=C

if ! command -v nmcli >/dev/null 2>&1; then
  exit 0
fi

rfkill unblock wifi 2>/dev/null || true
nmcli radio wifi on 2>/dev/null || true

# Déjà connecté en client Wi-Fi ?
if nmcli -t -f TYPE,STATE connection show --active 2>/dev/null | grep -q '^802-11-wireless:activated$'; then
  # Ignore si c'est notre hotspot
  if ! nmcli -t -f NAME connection show --active 2>/dev/null | grep -qx 'SalonHotspot'; then
    exit 0
  fi
fi

# Ethernet up ? alors pas besoin de hotspot obligatoire
if nmcli -t -f DEVICE,TYPE,STATE device 2>/dev/null | grep -E ':(ethernet|eth):connected' >/dev/null; then
  exit 0
fi

DEV="$(nmcli -t -f DEVICE,TYPE device 2>/dev/null | awk -F: '$2=="wifi"{print $1; exit}')"
DEV="${DEV:-wlan0}"

nmcli connection delete SalonHotspot 2>/dev/null || true
nmcli device wifi hotspot ifname "$DEV" con-name SalonHotspot ssid Salon-Benjamin password "${SALON_HOTSPOT_PASS:-ChangeMeHotspot}" || true
