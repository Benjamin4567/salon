#!/usr/bin/env bash
# System updates at boot (called from Salon splash).
# Non-interactive; bounded by timeouts.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a

LOG=/var/lib/salon/boot-update.log
mkdir -p /var/lib/salon /var/lib/salon/photos /var/lib/salon/reports
exec >>"$LOG" 2>&1
echo "=== $(date -Is) boot-update ==="

# No network = silent skip
if ! ping -c1 -W2 1.1.1.1 >/dev/null 2>&1 && ! ping -c1 -W2 8.8.8.8 >/dev/null 2>&1; then
  echo "no network — skip"
  exit 0
fi

timeout 90 apt-get update -qq || {
  echo "apt update failed/timeout — skip upgrade"
  exit 0
}

# Non-interactive upgrade; ignore exit so the dashboard can still start
timeout 180 apt-get upgrade -y -qq \
  -o Dpkg::Options::="--force-confdef" \
  -o Dpkg::Options::="--force-confold" || echo "apt upgrade incomplete"

echo "done $(date -Is)"
exit 0
