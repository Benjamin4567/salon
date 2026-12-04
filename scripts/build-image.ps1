#Requires -Version 5.1
# Prepare stage + launch Windows Docker pi-gen arm64 build.

$ErrorActionPreference = "Stop"
$Repo = Split-Path $PSScriptRoot -Parent
Set-Location $Repo
$env:Path = "C:\Program Files\Docker\Docker\resources\bin;C:\Program Files\Git\cmd;" + $env:Path

Write-Host "SALON image build (arm64 / Pi 5)"

# Docker
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Error "Docker introuvable"
}
docker info 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"
    for ($i = 0; $i -lt 60; $i++) {
        Start-Sleep 2
        docker info 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { break }
    }
}

# Flutter bundle
$bundle = Join-Path $Repo "dist\salon"
if (-not (Test-Path (Join-Path $bundle "kernel_blob.bin"))) {
    & "$PSScriptRoot\build-pi.ps1"
}
$stageFiles = Join-Path $Repo "image\stage-salon\00-install\files\opt\salon"
New-Item -ItemType Directory -Force -Path $stageFiles | Out-Null
Remove-Item "$stageFiles\*" -Recurse -Force -ErrorAction SilentlyContinue
Copy-Item -Recurse -Force "$bundle\*" $stageFiles

# pi-gen arm64
$pigen = "C:\src\pi-gen-salon-arm64"
if (-not (Test-Path (Join-Path $pigen "build.sh"))) {
    New-Item -ItemType Directory -Force -Path C:\src | Out-Null
    git clone --depth 1 --branch arm64 https://github.com/RPi-Distro/pi-gen.git $pigen
}

@(
    "stage2\SKIP_IMAGES",
    "stage3\SKIP",
    "stage4\SKIP",
    "stage5\SKIP",
    "stage4\SKIP_IMAGES",
    "stage5\SKIP_IMAGES"
) | ForEach-Object {
    New-Item -ItemType File -Force -Path (Join-Path $pigen $_) | Out-Null
}

$destStage = Join-Path $pigen "stage-salon"
if (Test-Path $destStage) { Remove-Item $destStage -Recurse -Force }
Copy-Item -Recurse (Join-Path $Repo "image\stage-salon") $destStage

Get-ChildItem $destStage -Recurse -File -Filter *.sh | ForEach-Object {
    $c = [IO.File]::ReadAllText($_.FullName) -replace "`r`n", "`n" -replace "`r", "`n"
    [IO.File]::WriteAllText($_.FullName, $c, (New-Object System.Text.UTF8Encoding $false))
}

$config = @"
IMG_NAME='salon'
RELEASE='trixie'
LOCALE_DEFAULT='fr_FR.UTF-8'
TARGET_HOSTNAME='salon'
KEYBOARD_KEYMAP='fr'
KEYBOARD_LAYOUT='fr'
TIMEZONE_DEFAULT='Europe/Paris'
FIRST_USER_NAME='salon'
FIRST_USER_PASS='salon'
DISABLE_FIRST_BOOT_USER_RENAME=1
ENABLE_SSH=1
STAGE_LIST='stage0 stage1 stage2 stage-salon'
"@
[IO.File]::WriteAllText((Join-Path $pigen "config"), ($config -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding $false))
Copy-Item (Join-Path $pigen "config") (Join-Path $Repo "image\pi-gen.config") -Force

Write-Host "Launching run-pigen-docker.ps1 ..."
& "$PSScriptRoot\run-pigen-docker.ps1"
