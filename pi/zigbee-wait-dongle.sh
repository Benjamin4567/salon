#!/usr/bin/env bash
# Attend la clé Zigbee USB et met à jour configuration.yaml (port + adapter).
set -euo pipefail

DATA="${ZIGBEE_DATA:-/opt/zigbee2mqtt/data}"
CFG="$DATA/configuration.yaml"
MAX_WAIT="${ZIGBEE_WAIT_SEC:-0}"  # 0 = attendre indéfiniment

detect_port() {
  local p
  for p in /dev/serial/by-id/usb-*Zigbee* \
           /dev/serial/by-id/usb-*zigbee* \
           /dev/serial/by-id/usb-ITead* \
           /dev/serial/by-id/usb-ITEAD* \
           /dev/serial/by-id/usb-Silicon_Labs* \
           /dev/serial/by-id/*CC2652* \
           /dev/serial/by-id/*zbdongle*; do
    if [[ -e "$p" ]]; then
      echo "$p"
      return 0
    fi
  done
  for p in /dev/ttyUSB0 /dev/ttyACM0 /dev/ttyUSB1 /dev/ttyACM1; do
    if [[ -e "$p" ]]; then
      echo "$p"
      return 0
    fi
  done
  return 1
}

guess_adapter() {
  local port="$1"
  local id
  id="$(basename "$port" 2>/dev/null || true)"
  if echo "$id" | grep -qiE 'Dongle_Plus_V2|Sonoff_Zigbee_3.0_USB_Dongle_Plus_V2|EFR32|ember'; then
    echo "ember"
    return
  fi
  if echo "$id" | grep -qiE 'ConBee|dresden'; then
    echo "deconz"
    return
  fi
  if echo "$id" | grep -qiE 'Dongle_Plus|CC2652|zstack|ITead|ITEAD'; then
    echo "zstack"
    return
  fi
  echo "auto"
}

elapsed=0
while true; do
  if PORT="$(detect_port)"; then
    ADAPTER="$(guess_adapter "$PORT")"
    mkdir -p "$DATA"
    if [[ ! -f "$CFG" && -f /opt/salon/zigbee-configuration.yaml ]]; then
      cp -f /opt/salon/zigbee-configuration.yaml "$CFG"
    fi
    UPDATER=/opt/salon/zigbee-update-port.py
    if [[ ! -f "$UPDATER" ]]; then
      UPDATER=/opt/salon/zigbee_update_port.py
    fi
    if [[ -f "$UPDATER" ]]; then
      python3 "$UPDATER" "$CFG" "$PORT" "$ADAPTER"
    fi
    echo "OK dongle=$PORT adapter=$ADAPTER"
    exit 0
  fi
  if [[ "$MAX_WAIT" -gt 0 && "$elapsed" -ge "$MAX_WAIT" ]]; then
    echo "TIMEOUT: aucune clé Zigbee USB détectée" >&2
    exit 1
  fi
  sleep 2
  elapsed=$((elapsed + 2))
  if (( elapsed % 30 == 0 )); then
    echo "En attente de la clé Zigbee USB… (${elapsed}s)"
  fi
done
