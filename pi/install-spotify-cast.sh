#!/usr/bin/env bash
# pychromecast = réveil Cast du Nest pour Spotify.
set -euo pipefail
if [[ $(id -u) -ne 0 ]]; then
  echo "sudo bash $0"
  exit 1
fi
apt-get update
apt-get install -y python3-pip
pip3 install --break-system-packages pychromecast || pip3 install pychromecast
SCRIPT_SRC="$(cd "$(dirname "$0")" && pwd)/wake_spotify_cast.py"
if [[ -f "$SCRIPT_SRC" ]]; then
  install -m 755 "$SCRIPT_SRC" /opt/salon/wake_spotify_cast.py
fi
echo "OK — test: python3 /opt/salon/wake_spotify_cast.py \"Salon Benjamin\""
