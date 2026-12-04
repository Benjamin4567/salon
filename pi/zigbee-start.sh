#!/usr/bin/env bash
# Démarre Zigbee2MQTT dès que la clé USB est présente.
set -euo pipefail
export ZIGBEE_DATA="${ZIGBEE_DATA:-/opt/zigbee2mqtt/data}"
/opt/salon/zigbee-wait-dongle.sh
cd /opt/zigbee2mqtt
exec /usr/bin/npm start
