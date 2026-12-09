#!/usr/bin/env bash
# Installe Home Assistant (Docker) à côté de Salon — sans remplacer l’OS.
# Accès : http://<ip-pi>:8123
set -euo pipefail

NAME="homeassistant"
IMAGE="ghcr.io/home-assistant/home-assistant:stable"
CONFIG_DIR="${HA_CONFIG_DIR:-/var/lib/homeassistant}"
TZ_NAME="${TZ:-Europe/Paris}"

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker manquant. Installe Docker puis relance." >&2
  exit 1
fi

echo "==> Config : $CONFIG_DIR"
sudo mkdir -p "$CONFIG_DIR"
sudo chown -R "$(id -u):$(id -g)" "$CONFIG_DIR" 2>/dev/null || true

if docker ps -a --format '{{.Names}}' | grep -qx "$NAME"; then
  echo "==> Conteneur $NAME déjà présent — mise à jour image + recreate"
  docker pull "$IMAGE"
  docker stop "$NAME" >/dev/null 2>&1 || true
  docker rm "$NAME" >/dev/null 2>&1 || true
else
  echo "==> Pull $IMAGE"
  docker pull "$IMAGE"
fi

# host network : découverte appareils + MQTT local (1883) OK.
# Salon reste sur 8080 / 18080 — HA sur 8123.
echo "==> Démarrage $NAME"
docker run -d \
  --name "$NAME" \
  --privileged \
  --restart=unless-stopped \
  --network=host \
  -e "TZ=$TZ_NAME" \
  -v "$CONFIG_DIR:/config" \
  "$IMAGE"

echo "==> Attente port 8123…"
for i in $(seq 1 60); do
  if ss -tln | grep -q ':8123'; then
    echo "OK — Home Assistant écoute sur :8123"
    echo "Ouvre : http://$(hostname -I | awk '{print $1}'):8123"
    docker ps --filter "name=$NAME" --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}'
    exit 0
  fi
  sleep 2
done

echo "Conteneur lancé, mais :8123 pas encore prêt — regarde : docker logs -f $NAME" >&2
docker ps --filter "name=$NAME"
exit 0
