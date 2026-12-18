#!/bin/bash
# Met à jour le conteneur Home Assistant (image :stable) sur le Pi Salon.
set -euo pipefail
NAME="${HA_CONTAINER:-homeassistant}"
CONFIG_DIR="${HA_CONFIG_DIR:-/var/lib/homeassistant}"
IMAGE="${HA_IMAGE:-ghcr.io/home-assistant/home-assistant:stable}"

echo "==> Pull $IMAGE"
docker pull "$IMAGE"

echo "==> Stop / recreate $NAME"
docker stop "$NAME" >/dev/null || true
docker rm "$NAME" >/dev/null || true

docker run -d \
  --name "$NAME" \
  --restart=unless-stopped \
  --network=host \
  -e TZ=Europe/Zurich \
  -v "$CONFIG_DIR":/config \
  --privileged \
  "$IMAGE"

echo "==> Attente :8123…"
for i in $(seq 1 60); do
  if ss -tln 2>/dev/null | grep -q ':8123'; then
    echo "OK — Home Assistant écoute sur :8123"
    docker inspect "$NAME" --format 'image={{.Config.Image}} status={{.State.Status}}'
    exit 0
  fi
  sleep 2
done
echo "Conteneur relancé, :8123 pas encore prêt — docker logs -f $NAME" >&2
exit 1
