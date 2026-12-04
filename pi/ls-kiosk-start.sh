#!/bin/bash
# Lance Chromium kiosk sur un X léger (vt2), une fois flutter-pi arrêté.
set -euo pipefail
export HOME=/var/lib/salon
mkdir -p /var/lib/salon/chromium-ls

CHROME="$(command -v chromium || command -v chromium-browser || true)"
if [[ -z "$CHROME" ]]; then
  echo "chromium manquant" >&2
  exit 1
fi

HTML="file:///opt/salon/ls-kiosk.html"

# Syntaxe xinit :  xinit <client> [args client...] -- <serveur> [args serveur...]
# (surtout ne PAS mettre un "--" avant les args Chromium)
if command -v xinit >/dev/null 2>&1; then
  exec xinit \
    "$CHROME" \
      --kiosk \
      --noerrdialogs \
      --disable-infobars \
      --disable-session-crashed-bubble \
      --check-for-update-interval=31536000 \
      --password-store=basic \
      --autoplay-policy=no-user-gesture-required \
      --user-data-dir=/var/lib/salon/chromium-ls \
      --no-first-run \
      --disable-gpu-sandbox \
      --use-gl=angle \
      --use-angle=gles \
      "$HTML" \
    -- :0 vt2 -nolisten tcp -keeptty
fi

exec "$CHROME" \
  --ozone-platform=drm \
  --kiosk \
  --noerrdialogs \
  --disable-infobars \
  --user-data-dir=/var/lib/salon/chromium-ls \
  --no-first-run \
  "$HTML"
