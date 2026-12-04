#!/usr/bin/env bash
# Installe Mosquitto + Zigbee2MQTT (Docker) sur le Pi Salon.
# Prêt dès qu'une clé Zigbee USB est branchée.
# Usage: sudo bash /opt/salon/install-zigbee.sh
set -euo pipefail

DIR=/opt/zigbee2mqtt
SRC=/opt/salon
echo "==> Zigbee gateway Salon (Docker) → $DIR"

export DEBIAN_FRONTEND=noninteractive

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker manquant — installation…"
  curl -fsSL https://get.docker.com | sh
  usermod -aG docker salon 2>/dev/null || true
  systemctl enable --now docker
fi

if ! docker compose version >/dev/null 2>&1; then
  apt-get update -qq
  apt-get install -y -qq docker-compose-plugin || apt-get install -y -qq docker-compose || true
fi

# Clients MQTT pour zigbee_ctl.py (hors docker)
apt-get update -qq
apt-get install -y -qq mosquitto-clients || true

# Arrêter un éventuel mosquitto système (conflit port 1883 avec le conteneur)
systemctl disable --now mosquitto.service 2>/dev/null || true
pkill -x mosquitto 2>/dev/null || true
# Nettoyer conf système qui réécoute 1883
rm -f /etc/mosquitto/conf.d/salon.conf 2>/dev/null || true
# Ancien service npm éventuel — on le remplace juste après
systemctl stop zigbee2mqtt.service 2>/dev/null || true

mkdir -p "$DIR/data"
# Compose + mosquitto conf
if [[ -f "$SRC/zigbee-docker-compose.yml" ]]; then
  cp -f "$SRC/zigbee-docker-compose.yml" "$DIR/docker-compose.yml"
elif [[ -f "$SRC/zigbee/docker-compose.yml" ]]; then
  cp -f "$SRC/zigbee/docker-compose.yml" "$DIR/docker-compose.yml"
fi
if [[ -f "$SRC/zigbee-mosquitto.conf" ]]; then
  cp -f "$SRC/zigbee-mosquitto.conf" "$DIR/mosquitto.conf"
fi

# Config Z2M initiale (si absente)
if [[ ! -f "$DIR/data/configuration.yaml" ]]; then
  if [[ -f "$SRC/zigbee-configuration.yaml" ]]; then
    cp -f "$SRC/zigbee-configuration.yaml" "$DIR/data/configuration.yaml"
  else
    cat >"$DIR/data/configuration.yaml" <<'EOF'
homeassistant: false
permit_join: false
mqtt:
  base_topic: zigbee2mqtt
  server: mqtt://127.0.0.1:1883
serial:
  port: /dev/ttyACM0
  adapter: auto
frontend:
  enabled: true
  port: 8091
advanced:
  log_level: info
  network_key: GENERATE
  pan_id: GENERATE
  channel: 11
EOF
  fi
fi

# Scripts
for f in zigbee-wait-dongle.sh zigbee-start.sh zigbee-update-port.py zigbee_ctl.py zigbee-start-docker.sh; do
  if [[ -f "$SRC/$f" ]]; then
    chmod +x "$SRC/$f" || true
    sed -i 's/\r$//' "$SRC/$f" || true
  fi
done
sed -i 's/\r$//' "$DIR/docker-compose.yml" "$DIR/mosquitto.conf" "$DIR/data/configuration.yaml" 2>/dev/null || true

# Service systemd qui lance docker compose après détection clé
if [[ -f "$SRC/systemd/zigbee2mqtt.service" ]]; then
  cp -f "$SRC/systemd/zigbee2mqtt.service" /etc/systemd/system/zigbee2mqtt.service
fi
sed -i 's/\r$//' /etc/systemd/system/zigbee2mqtt.service

# Udev: redémarre le gateway quand une clé Zigbee est branchée
cat >/etc/udev/rules.d/99-salon-zigbee.rules <<'EOF'
ACTION=="add", SUBSYSTEM=="tty", KERNEL=="ttyUSB*|ttyACM*", RUN+="/bin/systemctl restart zigbee2mqtt.service"
EOF
udevadm control --reload-rules || true

systemctl daemon-reload
systemctl enable zigbee2mqtt.service
systemctl restart zigbee2mqtt.service || true

# Pull images en avance
cd "$DIR"
docker compose pull || true

IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
echo ""
echo "OK — Mosquitto (docker) : mqtt://127.0.0.1:1883"
echo "OK — Zigbee2MQTT UI     : http://${IP:-salon.local}:8091"
echo "OK — Contrôle           : python3 /opt/salon/zigbee_ctl.py status"
echo "Branche la Sonoff ZBDongle-P (rallonge USB), puis page Zigbee sur l'écran."
