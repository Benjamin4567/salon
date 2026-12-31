#Requires -Version 5.1
$ErrorActionPreference = "Stop"
$Repo = Split-Path $PSScriptRoot -Parent
Set-Location $Repo
$env:Path = "C:\src\flutter\bin;" + $env:Path
if (-not (Test-Path (Join-Path $Repo "pubspec.yaml"))) { throw "pubspec.yaml manquant" }

# flutter-pi exige le MEME SDK que l'engine du Pi (.flutter-version = 3.47.3).
# Sinon: "Can't load Kernel binary: Invalid SDK hash" et plus de port 8080.
$pinFile = Join-Path $Repo ".flutter-version"
if (Test-Path $pinFile) {
    $want = (Get-Content $pinFile -Raw).Trim()
    $verOut = & flutter --version 2>&1 | Out-String
    $m = [regex]::Match($verOut, "Flutter\s+(\S+)")
    $have = if ($m.Success) { $m.Groups[1].Value } else { "" }
    if ($want -and $have -and ($have -ne $want)) {
        Write-Host "ATTENTION: Flutter $have != pin $want (voir .flutter-version)"
        Write-Host "Corrige avec:  cd C:\src\flutter; git checkout $want"
        throw "Flutter SDK incompatible avec flutter-pi (Invalid SDK hash)"
    }
    Write-Host "Flutter $have (pin OK)"
}

# Stamp de version AVANT le bundle pour assets/version.txt
$pubspec = Get-Content (Join-Path $Repo "pubspec.yaml") -Raw
$verMatch = [regex]::Match($pubspec, '(?m)^version:\s*(\S+)')
$appVer = if ($verMatch.Success) { $verMatch.Groups[1].Value } else { "0.0.0" }
$builtAt = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$versionBody = "$appVer`nbuilt=$builtAt`n"
Set-Content -Path (Join-Path $Repo "assets\version.txt") -Value $versionBody -NoNewline

Write-Host "flutter pub get..."
flutter pub get
if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed" }
Write-Host "flutter build bundle..."
flutter build bundle --target-platform=linux-arm64
if ($LASTEXITCODE -ne 0) { throw "flutter build bundle failed" }
$out = Join-Path $Repo "dist\salon"
$assets = Join-Path $Repo "build\flutter_assets"
if (-not (Test-Path $assets)) { throw "flutter_assets manquant" }
New-Item -ItemType Directory -Force -Path $out | Out-Null
Remove-Item "$out\*" -Recurse -Force -ErrorAction SilentlyContinue
Copy-Item -Recurse -Force "$assets\*" $out

# Nest Cast wake + mises à jour
$extra = @(
    "pi\wake_spotify_cast.py",
    "pi\ha_nest_ctl.py",
    "pi\ha_lan_devices.py",
    "pi\ha_3d_printer.py",
    "scripts\setup-ha-salon-token.py",
    "pi\tuya_local.py",
    "pi\heating_report.py",
    "pi\install-heating-report.sh",
    "pi\install-spotify-cast.sh",
    "pi\boot-update.sh",
    "pi\salon-bridge.py",
    "pi\ls-kiosk.html",
    "pi\ls-kiosk-start.sh",
    "pi\install-ls-browser.sh",
    "pi\install-zigbee.sh",
    "pi\zigbee-wait-dongle.sh",
    "pi\zigbee-start.sh",
    "pi\zigbee-start-docker.sh",
    "pi\zigbee-update-port.py",
    "pi\zigbee_ctl.py",
    "pi\ha_roomba_sync.py",
    "pi\zigbee\configuration.yaml",
    "pi\zigbee\docker-compose.yml",
    "pi\zigbee\mosquitto.conf",
    "pi\nginx\salon.conf",
    "pi\ldap_auth.py"
)
foreach ($rel in $extra) {
    $src = Join-Path $Repo $rel
    if (Test-Path $src) {
        $leaf = Split-Path $rel -Leaf
        if ($rel -like "*zigbee\configuration.yaml") { $leaf = "zigbee-configuration.yaml" }
        if ($rel -like "*zigbee\docker-compose.yml") { $leaf = "zigbee-docker-compose.yml" }
        if ($rel -like "*zigbee\mosquitto.conf") { $leaf = "zigbee-mosquitto.conf" }
        if ($rel -like "*nginx\salon.conf") { $leaf = "nginx-salon.conf" }
        Copy-Item -Force $src (Join-Path $out $leaf)
    }
}
# Unités systemd LS + Zigbee
$sysdOut = Join-Path $out "systemd"
New-Item -ItemType Directory -Force -Path $sysdOut | Out-Null
foreach ($u in @(
    "salon-bridge.service",
    "salon-ls.service",
    "salon.service",
    "zigbee2mqtt.service",
    "salon-roomba-sync.service",
    "salon-roomba-sync.timer"
)) {
    $src = Join-Path $Repo "pi\systemd\$u"
    if (Test-Path $src) { Copy-Item -Force $src (Join-Path $sysdOut $u) }
}

Set-Content -Path (Join-Path $out "VERSION") -Value $versionBody -NoNewline
$assetVer = Join-Path $out "assets\version.txt"
$assetsDir = Split-Path $assetVer -Parent
if (-not (Test-Path $assetsDir)) { New-Item -ItemType Directory -Force -Path $assetsDir | Out-Null }
Set-Content -Path $assetVer -Value $versionBody -NoNewline

# Script d'install inclus dans le zip OTA (meme logique que push-pi)
$applySh = Join-Path $out "apply.sh"
$applyBody = @(
    '#!/bin/bash'
    'set -euo pipefail'
    'SRC=/tmp/salon-bundle'
    'test -f "$SRC/kernel_blob.bin"'
    'sudo rsync -a --delete --exclude apply.sh "$SRC"/ /opt/salon/'
    'sudo mkdir -p /var/lib/salon /etc/salon'
    'sudo chmod 700 /etc/salon'
    'if [ -f "$SRC/systemd/salon.service" ]; then sudo cp "$SRC/systemd/salon.service" /etc/systemd/system/salon.service; sudo systemctl daemon-reload; fi'
    'if [ -f "$SRC/VERSION" ]; then sudo cp "$SRC/VERSION" /var/lib/salon/VERSION; sudo cp "$SRC/VERSION" /opt/salon/VERSION; fi'
    'sudo chmod +x /opt/salon/wake_spotify_cast.py /opt/salon/ha_nest_ctl.py /opt/salon/ha_lan_devices.py /opt/salon/ha_3d_printer.py /opt/salon/heating_report.py /opt/salon/install-heating-report.sh /opt/salon/install-spotify-cast.sh /opt/salon/boot-update.sh /opt/salon/install-zigbee.sh /opt/salon/zigbee-wait-dongle.sh /opt/salon/zigbee-start.sh /opt/salon/zigbee-start-docker.sh /opt/salon/zigbee-update-port.py /opt/salon/zigbee_ctl.py 2>/dev/null || true'
    'sudo sed -i "s/\r$//" /opt/salon/wake_spotify_cast.py /opt/salon/ha_nest_ctl.py /opt/salon/ha_lan_devices.py /opt/salon/ha_3d_printer.py /opt/salon/heating_report.py /opt/salon/install-heating-report.sh /opt/salon/install-spotify-cast.sh /opt/salon/boot-update.sh /opt/salon/install-zigbee.sh /opt/salon/zigbee-wait-dongle.sh /opt/salon/zigbee-start.sh /opt/salon/zigbee-start-docker.sh /opt/salon/zigbee-update-port.py /opt/salon/zigbee_ctl.py /opt/salon/zigbee-configuration.yaml /opt/salon/zigbee-docker-compose.yml /opt/salon/zigbee-mosquitto.conf 2>/dev/null || true'
    'bash /opt/salon/install-heating-report.sh >/tmp/salon-heating-install.log 2>&1 || true'
    'bash /opt/salon/install-zigbee.sh >/tmp/salon-zigbee-install.log 2>&1 || true'
    'sudo systemctl restart salon'
    'sleep 1'
    'systemctl is-active salon'
) -join "`n"
[IO.File]::WriteAllText($applySh, ($applyBody -replace "`r`n", "`n") + "`n")

# Zip pour upload admin (:8080 → Mise à jour)
$zipPath = Join-Path $Repo "dist\salon-update.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Compress-Archive -Path (Join-Path $out "*") -DestinationPath $zipPath -Force
Write-Host "Bundle pret : $out"
Write-Host "Update zip  : $zipPath ($appVer)"



