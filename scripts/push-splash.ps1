#Requires -Version 5.1
# Met a jour splash anime Salon + boot silencieux sur un Pi deja flashe.
# Usage (depuis le repo) :
#   powershell -ExecutionPolicy Bypass -File .\scripts\push-splash.ps1

$ErrorActionPreference = "Stop"
$Repo = Split-Path $PSScriptRoot -Parent
$hostName = if ($args[0]) { $args[0] } else { "salon.local" }
$user = "salon"

$ply = Join-Path $Repo "pi\plymouth"
$svc = Join-Path $Repo "pi\systemd\salon.service"
$enable = Join-Path $Repo "pi\enable-early-splash.sh"

Write-Host "==> Splash anime + boot silencieux -> ${user}@${hostName}"
scp `
  "$ply\salon.script" `
  "$ply\salon.plymouth" `
  $svc `
  $enable `
  "${user}@${hostName}:/tmp/"

ssh -t "${user}@${hostName}" @'
set -e
# Mini arbre pi/ pour enable-early-splash.sh
sudo mkdir -p /tmp/pi-splash/plymouth /tmp/pi-splash/systemd
sudo cp /tmp/salon.script /tmp/salon.plymouth /tmp/pi-splash/plymouth/
sudo cp /tmp/salon.service /tmp/pi-splash/systemd/salon.service
sudo cp /tmp/enable-early-splash.sh /tmp/pi-splash/enable-early-splash.sh
sudo sed -i "s/\r$//" /tmp/pi-splash/enable-early-splash.sh /tmp/pi-splash/plymouth/* /tmp/pi-splash/systemd/*
sudo bash /tmp/pi-splash/enable-early-splash.sh
'@

Write-Host "OK - le Pi redemarre avec le splash pro."
