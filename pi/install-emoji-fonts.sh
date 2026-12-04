#!/usr/bin/env bash
# Polices emoji pour flutter-pi (sinon les emoji calendrier / titres sont invisibles).
set -euo pipefail
if [[ $(id -u) -ne 0 ]]; then
  echo "sudo bash $0"
  exit 1
fi
apt-get update
apt-get install -y fonts-noto-color-emoji fonts-noto-core fonts-dejavu-core
fc-cache -f
echo "OK — polices emoji installees. Redemarremy: sudo systemctl restart salon"
