#Requires -Version 5.1
# Ouvre un tunnel SSH vers le Pi puis le portail Spotify en 127.0.0.1
# (Spotify n'accepte le callback HTTP que sur localhost, pas salon.local).
#
# Important : le tunnel pointe vers l'app Dart (18080), PAS nginx (8080),
# pour éviter l'auth AD PAM qui casserait le callback OAuth.
#
# Usage (depuis le dossier du repo, pas depuis system32) :
#   cd "T:\Raspberry salon"
#   powershell -ExecutionPolicy Bypass -File .\scripts\spotify-connect.ps1
#   powershell -ExecutionPolicy Bypass -File .\scripts\spotify-connect.ps1 192.168.0.17

param(
    [Parameter(Position = 0)]
    [string]$Target = "192.168.0.17"
)

$ErrorActionPreference = "Stop"
$sshDir = "C:\Windows\System32\OpenSSH"
$env:Path = "$sshDir;" + $env:Path
$sshExe = Join-Path $sshDir "ssh.exe"
if (-not (Test-Path $sshExe)) { throw "ssh introuvable: $sshExe" }

$askPass = Join-Path $PSScriptRoot "ssh-askpass.cmd"
if (-not (Test-Path $askPass)) {
    throw "Manque ssh-askpass.cmd (mot de passe SSH du Pi)"
}
$env:SSH_ASKPASS = $askPass
$env:SSH_ASKPASS_REQUIRE = "force"
$env:DISPLAY = "1"

$user = if ($env:SALON_SSH_USER) { $env:SALON_SSH_USER } else { "salon" }
$remote = "${user}@$Target"
# Local 8080 = ce que Spotify a en Redirect URI
# Distant 18080 = salon Dart (derrière nginx AD sur 8080)
$localPort = 8080
$remotePort = 18080

# Libère l'ancien tunnel s'il existe
Get-NetTCPConnection -LocalPort $localPort -State Listen -ErrorAction SilentlyContinue |
    ForEach-Object {
        try { Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue } catch {}
    }

Write-Host "==> Tunnel SSH $remote  (127.0.0.1:$localPort -> Pi:$remotePort)"
$sshArgs = @(
    "-N",
    "-L", "${localPort}:127.0.0.1:${remotePort}",
    "-o", "StrictHostKeyChecking=accept-new",
    "-o", "PreferredAuthentications=password",
    "-o", "PubkeyAuthentication=no",
    "-o", "ExitOnForwardFailure=yes",
    "-o", "ServerAliveInterval=30",
    $remote
)
$proc = Start-Process -FilePath $sshExe -ArgumentList $sshArgs -PassThru -WindowStyle Hidden

# Attend que le port écoute
$ok = $false
for ($i = 0; $i -lt 25; $i++) {
    Start-Sleep -Milliseconds 400
    if ($proc.HasExited) {
        throw "Tunnel SSH ferme tout de suite (mot de passe / reseau ?)"
    }
    try {
        $c = Get-NetTCPConnection -LocalPort $localPort -State Listen -ErrorAction SilentlyContinue
        if ($c) { $ok = $true; break }
    } catch {}
}
if (-not $ok) {
    try { Stop-Process -Id $proc.Id -Force } catch {}
    throw "Port $localPort pas pret — tunnel echoue"
}

Write-Host "OK — ouvre le navigateur. Laisse cette fenetre ouverte pendant la connexion Spotify."
Start-Process "http://127.0.0.1:${localPort}/?panel=spotify"

Write-Host ""
Write-Host "1) Client ID / Secret deja enregistres"
Write-Host "2) Bouton Connecter Spotify"
Write-Host "3) Accepter les droits (playlists inclus)"
Write-Host "4) Tu dois revenir sur http://127.0.0.1:8080/?spotify=ok"
Write-Host ""
Write-Host "Dans le Dashboard Spotify, Redirect URI doit etre :"
Write-Host "  http://127.0.0.1:8080/api/spotify/callback"
Write-Host ""
Write-Host "Ctrl+C pour fermer le tunnel quand c'est fini."
try {
    Wait-Process -Id $proc.Id
} finally {
    try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch {}
}
