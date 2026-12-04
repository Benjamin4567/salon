#!/usr/bin/env bash
# Mosquitto démarre tout de suite ; Zigbee2MQTT attend la clé USB.
set -euo pipefail

DIR=/opt/zigbee2mqtt
export ZIGBEE_DATA="$DIR/data"
mkdir -p "$DIR/data"

cd "$DIR"
# Conf / compose à jour depuis /opt/salon si présents
[[ -f /opt/salon/zigbee-docker-compose.yml ]] && cp -f /opt/salon/zigbee-docker-compose.yml "$DIR/docker-compose.yml"
[[ -f /opt/salon/zigbee-mosquitto.conf ]] && cp -f /opt/salon/zigbee-mosquitto.conf "$DIR/mosquitto.conf"
[[ -f /opt/salon/zigbee-configuration.yaml && ! -f "$DIR/data/configuration.yaml" ]] && \
  cp -f /opt/salon/zigbee-configuration.yaml "$DIR/data/configuration.yaml"
sed -i 's/\r$//' "$DIR/docker-compose.yml" "$DIR/mosquitto.conf" "$DIR/data/configuration.yaml" 2>/dev/null || true

docker compose up -d mosquitto
sleep 1

echo "==> En attente de la clé Zigbee USB…"
/opt/salon/zigbee-wait-dongle.sh

PORT="$(python3 - <<'PY'
import re
from pathlib import Path
text = Path("/opt/zigbee2mqtt/data/configuration.yaml").read_text(encoding="utf-8")
m = re.search(r"(?m)^\s*port:\s*(\S+)", text)
print(m.group(1) if m else "/dev/ttyACM0")
PY
)"

cat >"$DIR/docker-compose.override.yml" <<EOF
services:
  zigbee2mqtt:
    devices:
      - ${PORT}:${PORT}
    privileged: true
    network_mode: host
EOF

docker compose up -d --force-recreate zigbee2mqtt
exec docker compose logs -f zigbee2mqtt
