#Requires -Version 5.1
# Build + push l'app Flutter sur le Pi, puis restart.
# Usage :
#   powershell -ExecutionPolicy Bypass -File .\scripts\push-pi.ps1
#   powershell -ExecutionPolicy Bypass -File .\scripts\push-pi.ps1 salon.local
#   powershell -ExecutionPolicy Bypass -File .\scripts\push-pi.ps1 salon.local -Force

param(
    [Parameter(Position = 0)]
    [string]$Target = "",

    [switch]$Force
)

$ErrorActionPreference = "Stop"
$Repo = Split-Path $PSScriptRoot -Parent
Set-Location $Repo

$sshDir = "C:\Windows\System32\OpenSSH"
$env:Path = "C:\src\flutter\bin;$sshDir;" + $env:Path
$sshExe = Join-Path $sshDir "ssh.exe"
$scpExe = Join-Path $sshDir "scp.exe"
if (-not (Test-Path $sshExe)) { throw "ssh introuvable: $sshExe" }
if (-not (Test-Path $scpExe)) { throw "scp introuvable: $scpExe" }

# Auth non interactive (user/pass salon)
$askPass = Join-Path $PSScriptRoot "ssh-askpass.cmd"
$env:SSH_ASKPASS = $askPass
$env:SSH_ASKPASS_REQUIRE = "force"
$env:DISPLAY = "1"
$sshOpts = @("-o", "StrictHostKeyChecking=accept-new", "-o", "PreferredAuthentications=password", "-o", "PubkeyAuthentication=no")

foreach ($a in $args) {
    if ("$a" -eq "-Force") { $Force = $true }
    elseif ("$a" -notlike "-*" -and -not $Target) { $Target = "$a" }
}

$hostName = if ($Target.Trim()) { $Target.Trim() } else { "salon.local" }
$user = if ($env:SALON_SSH_USER) { $env:SALON_SSH_USER } else { "salon" }
$remote = "${user}@${hostName}"
$stampPath = Join-Path $PSScriptRoot ".push-pi-stamp"

function Get-SourceStamp {
    $paths = @(
        (Join-Path $Repo "lib"),
        (Join-Path $Repo "assets"),
        (Join-Path $Repo "pubspec.yaml"),
        (Join-Path $Repo "pubspec.lock"),
        (Join-Path $Repo "pi\tuya_local.py"),
        (Join-Path $Repo "pi\zigbee_ctl.py"),
        (Join-Path $Repo "pi\install-zigbee.sh"),
        (Join-Path $Repo "pi\zigbee")
    )
    $hasher = [System.Security.Cryptography.SHA256]::Create()
    $ms = New-Object System.IO.MemoryStream
    foreach ($p in $paths) {
        if (-not (Test-Path $p)) { continue }
        if (Test-Path $p -PathType Container) {
            Get-ChildItem -Path $p -Recurse -File | Sort-Object FullName | ForEach-Object {
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($_.FullName + "|" + $_.Length + "|" + $_.LastWriteTimeUtc.Ticks)
                $ms.Write($bytes, 0, $bytes.Length)
            }
        } else {
            $item = Get-Item $p
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($item.FullName + "|" + $item.Length + "|" + $item.LastWriteTimeUtc.Ticks)
            $ms.Write($bytes, 0, $bytes.Length)
        }
    }
    $ms.Position = 0
    $hash = ($hasher.ComputeHash($ms) | ForEach-Object { $_.ToString("x2") }) -join ""
    $ms.Dispose()
    $hasher.Dispose()
    return $hash
}

$stamp = Get-SourceStamp
$prev = if (Test-Path $stampPath) { (Get-Content $stampPath -Raw).Trim() } else { "" }
$bundleOk = Test-Path "dist\salon\kernel_blob.bin"

if ($Force -or -not $bundleOk -or $stamp -ne $prev) {
    Write-Host "==> Build Flutter"
    & "$PSScriptRoot\build-pi.ps1"
    if (-not (Test-Path "dist\salon\kernel_blob.bin")) {
        throw "Bundle manquant: dist\salon"
    }
    Set-Content -Path $stampPath -Value $stamp -NoNewline
} else {
    Write-Host "==> Build ignore (sources inchangees, utilise -Force pour forcer)"
}

# Script d'install inclus dans le bundle
$applySh = Join-Path $Repo "dist\salon\apply.sh"
$applyBody = @(
    '#!/bin/bash'
    'set -euo pipefail'
    'SRC=/tmp/salon-bundle'
    'test -f "$SRC/kernel_blob.bin"'
    'run() { printf "%s\n" "${SALON_SUDO_PASS:?set SALON_SUDO_PASS}" | sudo -S "$@" 2>/dev/null; }'
    'run rsync -a --delete --exclude apply.sh "$SRC"/ /opt/salon/'
    'run mkdir -p /var/lib/salon /var/lib/salon/photos /var/lib/salon/reports /etc/salon'
    'run chmod 700 /etc/salon'
    'if [ -f "$SRC/systemd/salon.service" ]; then run cp "$SRC/systemd/salon.service" /etc/systemd/system/salon.service; fi'
    'if [ -f "$SRC/systemd/salon-roomba-sync.service" ]; then run cp "$SRC/systemd/salon-roomba-sync.service" /etc/systemd/system/salon-roomba-sync.service; fi'
    'if [ -f "$SRC/systemd/salon-roomba-sync.timer" ]; then run cp "$SRC/systemd/salon-roomba-sync.timer" /etc/systemd/system/salon-roomba-sync.timer; fi'
    'run systemctl daemon-reload'
    'if [ -f "$SRC/VERSION" ]; then run cp "$SRC/VERSION" /var/lib/salon/VERSION; run cp "$SRC/VERSION" /opt/salon/VERSION; fi'
    'run chmod +x /opt/salon/wake_spotify_cast.py /opt/salon/ha_nest_ctl.py /opt/salon/ha_lan_devices.py /opt/salon/ha_3d_printer.py /opt/salon/heating_report.py /opt/salon/install-heating-report.sh /opt/salon/install-spotify-cast.sh /opt/salon/boot-update.sh /opt/salon/install-ls-browser.sh /opt/salon/ls-kiosk-start.sh /opt/salon/salon-bridge.py /opt/salon/install-zigbee.sh /opt/salon/zigbee-wait-dongle.sh /opt/salon/zigbee-start.sh /opt/salon/zigbee-start-docker.sh /opt/salon/zigbee-update-port.py /opt/salon/zigbee_ctl.py /opt/salon/ha_roomba_sync.py /opt/salon/ldap_auth.py 2>/dev/null || true'
    # LDAP AD (créé une fois ; défauts = domaine sora.local / DS216)
    'if [ ! -f /etc/salon/ldap.env ]; then'
    '  printf "%s\n" "LDAP_ENABLED=true" "LDAP_URL=ldaps://192.168.0.34:636" "LDAP_DOMAIN=sora.local" "LDAP_BASE_DN=DC=sora,DC=local" "LDAP_ADMIN_GROUP=Domain Admins" "LDAP_ACCESS_GROUP=salon" "LDAPTLS_REQCERT=never" | run tee /etc/salon/ldap.env >/dev/null'
    '  run chmod 600 /etc/salon/ldap.env'
    'fi'
    'run sed -i "s/^LDAP_ACCESS_GROUP=.*/LDAP_ACCESS_GROUP=salon/" /etc/salon/ldap.env 2>/dev/null || true'
    'run bash -lc "grep -q \"^LDAP_ACCESS_GROUP=\" /etc/salon/ldap.env || echo LDAP_ACCESS_GROUP=salon >> /etc/salon/ldap.env"'
    'run mkdir -p /etc/systemd/system/salon.service.d'
    'printf "%s\n" "[Service]" "EnvironmentFile=-/etc/salon/ldap.env" | run tee /etc/systemd/system/salon.service.d/ldap.conf >/dev/null'
    'run systemctl daemon-reload'
    'run sed -i "s/\r$//" /opt/salon/wake_spotify_cast.py /opt/salon/ha_nest_ctl.py /opt/salon/ha_lan_devices.py /opt/salon/ha_3d_printer.py /opt/salon/heating_report.py /opt/salon/install-heating-report.sh /opt/salon/install-spotify-cast.sh /opt/salon/boot-update.sh /opt/salon/install-ls-browser.sh /opt/salon/ls-kiosk-start.sh /opt/salon/salon-bridge.py /opt/salon/ls-kiosk.html /opt/salon/install-zigbee.sh /opt/salon/zigbee-wait-dongle.sh /opt/salon/zigbee-start.sh /opt/salon/zigbee-start-docker.sh /opt/salon/zigbee-update-port.py /opt/salon/zigbee_ctl.py /opt/salon/ha_roomba_sync.py /opt/salon/ldap_auth.py /opt/salon/zigbee-configuration.yaml /opt/salon/zigbee-docker-compose.yml /opt/salon/zigbee-mosquitto.conf 2>/dev/null || true'
    'if [ -f /opt/salon/ha_roomba_sync.py ]; then run cp /opt/salon/ha_roomba_sync.py /var/lib/homeassistant/ha_roomba_sync.py; run chmod 755 /var/lib/homeassistant/ha_roomba_sync.py; fi'
    'run systemctl enable --now salon-roomba-sync.timer 2>/dev/null || true'
    'run systemctl start salon-roomba-sync.service 2>/dev/null || true'
    'bash /opt/salon/install-heating-report.sh >/tmp/salon-heating-install.log 2>&1 || true'
    'SALON_SUDO_PASS="$SALON_SUDO_PASS" bash /opt/salon/install-ls-browser.sh >/tmp/salon-ls-install.log 2>&1 || true'
    'run bash /opt/salon/install-zigbee.sh >/tmp/salon-zigbee-install.log 2>&1 || true'
    # Portail : page /login app (plus de Basic Auth PAM navigateur)
    'if [ -f "$SRC/nginx-salon.conf" ]; then'
    '  run cp "$SRC/nginx-salon.conf" /etc/nginx/sites-available/salon-ad'
    '  run ln -sfn /etc/nginx/sites-available/salon-ad /etc/nginx/sites-enabled/salon-ad'
    '  run nginx -t && run systemctl reload nginx'
    'fi'
    'run systemctl restart salon'
    'sleep 1'
    'systemctl is-active salon'
) -join "`n"
[IO.File]::WriteAllText($applySh, ($applyBody -replace "`r`n", "`n") + "`n")

Write-Host "==> Copie vers $remote"
& $sshExe @sshOpts $remote "mkdir -p /tmp/salon-bundle && rm -rf /tmp/salon-bundle/*"
if ($LASTEXITCODE -ne 0) { throw "ssh mkdir failed" }

& $scpExe @sshOpts -r "dist\salon\*" "${remote}:/tmp/salon-bundle/"
if ($LASTEXITCODE -ne 0) { throw "scp failed" }

Write-Host "==> Install /opt/salon (sudo)"
$sudoPass = if ($env:SALON_SUDO_PASS) { $env:SALON_SUDO_PASS } else { "salon" }
# Échapper pour bash simple-quoted côté distant
$sudoPassEsc = $sudoPass.Replace("'", "'\\''")
& $sshExe @sshOpts $remote "SALON_SUDO_PASS='$sudoPassEsc' bash /tmp/salon-bundle/apply.sh"
if ($LASTEXITCODE -ne 0) { throw "install/restart failed" }

Write-Host "==> Health check http://${hostName}:8080/login"
$ok = $false
for ($i = 1; $i -le 18; $i++) {
    try {
        $res = Invoke-WebRequest -Uri "http://${hostName}:8080/login" -UseBasicParsing -TimeoutSec 5
        if ($res.StatusCode -eq 200 -and $res.Content -match 'Salon') {
            Write-Host ("Health OK (try {0}) page login" -f $i)
            $ok = $true
            break
        }
    } catch {
        # app / nginx encore en boot
    }
    Start-Sleep -Seconds 3
}
if (-not $ok) {
    Write-Host "Health: timeout (app peut encore demarrer) - verifie http://${hostName}:8080/login"
}

Write-Host "OK - app mise a jour."
Write-Host ("Reglages : http://{0}:8080" -f $hostName)
