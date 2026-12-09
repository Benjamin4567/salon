#!/usr/bin/env bash
set -euo pipefail
IP="${1:-192.168.0.53}"
DIR="${HOME}/dorita980-tools"
mkdir -p "$DIR"
cd "$DIR"
if [[ ! -d node_modules/dorita980 ]]; then
  npm init -y >/dev/null 2>&1 || true
  npm install dorita980
fi

SCRIPT="$(find node_modules/dorita980 -type f \( -name getpassword.js -o -name 'get-roomba-password*' \) | head -1)"
if [[ -z "$SCRIPT" ]]; then
  echo "Script getpassword introuvable" >&2
  exit 1
fi

echo "Robot cible: $IP"
ping -c 1 -W 2 "$IP" || true
echo
echo ">>> Sur le Roomba: maintiens HOME ~2 secondes (bip / Wi-Fi clignote)."
echo ">>> Ferme l'app iRobot. Attente 25 s puis tentative..."
sleep 25

# Envoie Entrée automatiquement après le message interactif du script.
# Le package lit stdin après le prompt.
set +e
printf '\n' | timeout 60 node "$SCRIPT" "$IP"
RC=$?
set -e
if [[ $RC -ne 0 ]]; then
  echo "Retry dans 5 s (rappuie HOME si besoin)..."
  sleep 5
  printf '\n' | timeout 60 node "$SCRIPT" "$IP"
fi
