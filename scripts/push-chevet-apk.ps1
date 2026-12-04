#Requires -Version 5.1
# Build l'APK Salon Chevet et l'envoie sur le Pi pour OTA.
# Usage :
#   powershell -ExecutionPolicy Bypass -File .\scripts\push-chevet-apk.ps1
#   powershell -ExecutionPolicy Bypass -File .\scripts\push-chevet-apk.ps1 salon.local

param(
    [Parameter(Position = 0)]
    [string]$Target = "salon.local"
)

$ErrorActionPreference = "Stop"
$Repo = Split-Path $PSScriptRoot -Parent
$Android = Join-Path $Repo "android-chevet"
Set-Location $Android

$javaHome = $null
$jbrCandidates = @(
    "C:\Program Files\Android\Android Studio\jbr",
    "$env:LOCALAPPDATA\Programs\Android\Android Studio\jbr",
    "C:\Program Files\Google\Android Studio\jbr"
)
foreach ($jbr in $jbrCandidates) {
    $javaExe = Join-Path $jbr "bin\java.exe"
    if (Test-Path -LiteralPath $javaExe) {
        $javaHome = $jbr
        break
    }
}
if (-not $javaHome) {
    throw "JDK Android Studio introuvable (jbr). Ouvre Android Studio une fois puis reessaie."
}
$env:JAVA_HOME = $javaHome
$env:Path = (Join-Path $javaHome "bin") + ";" + $env:Path
Write-Host "JAVA_HOME=$javaHome"

$hostName = $Target.Trim()
$user = if ($env:SALON_SSH_USER) { $env:SALON_SSH_USER } else { "salon" }
$remote = "${user}@${hostName}"
$sshDir = "C:\Windows\System32\OpenSSH"
$sshExe = Join-Path $sshDir "ssh.exe"
$scpExe = Join-Path $sshDir "scp.exe"
if (-not (Test-Path $sshExe)) { throw "ssh introuvable" }

$askPass = Join-Path $PSScriptRoot "ssh-askpass.cmd"
$env:SSH_ASKPASS = $askPass
$env:SSH_ASKPASS_REQUIRE = "force"
$env:DISPLAY = "1"
$sshOpts = @("-o", "StrictHostKeyChecking=accept-new", "-o", "PreferredAuthentications=password", "-o", "PubkeyAuthentication=no")

$gradle = Get-Content (Join-Path $Android "app\build.gradle.kts") -Raw
$codeM = [regex]::Match($gradle, 'versionCode\s*=\s*(\d+)')
$nameM = [regex]::Match($gradle, 'versionName\s*=\s*"([^"]+)"')
$versionCode = if ($codeM.Success) { $codeM.Groups[1].Value } else { "0" }
$versionName = if ($nameM.Success) { $nameM.Groups[1].Value } else { "0.0.0" }

Write-Host "==> Build APK debug (v$versionName / code $versionCode)"
$gradlew = Join-Path $Android "gradlew.bat"
if (-not (Test-Path -LiteralPath $gradlew)) {
    throw "gradlew.bat manquant dans android-chevet"
}
$cmd = "set `"JAVA_HOME=$javaHome`" && set `"Path=%JAVA_HOME%\bin;%Path%`" && `"$gradlew`" assembleDebug --quiet"
cmd.exe /c $cmd
if ($LASTEXITCODE -ne 0) { throw "assembleDebug failed" }

$apk = Join-Path $Android "app\build\outputs\apk\debug\app-debug.apk"
if (-not (Test-Path $apk)) { throw "APK introuvable: $apk" }

$meta = @{
    versionCode = [int]$versionCode
    versionName = $versionName
    uploadedAt  = (Get-Date).ToUniversalTime().ToString("o")
} | ConvertTo-Json -Compress
$metaPath = Join-Path $env:TEMP "salon-chevet-version.json"
Set-Content -Path $metaPath -Value $meta -NoNewline

Write-Host "==> Upload vers $remote (/var/lib/salon/chevet)"
$sudoPass = if ($env:SALON_SUDO_PASS) { $env:SALON_SUDO_PASS } else { "salon" }
$mkdirCmd = 'if sudo -n true 2>/dev/null; then sudo mkdir -p /var/lib/salon/chevet && sudo chown ' + $user + ':' + $user + ' /var/lib/salon/chevet; else printf "%s\n" "' + $sudoPass.Replace('"','') + '" | sudo -S mkdir -p /var/lib/salon/chevet && printf "%s\n" "' + $sudoPass.Replace('"','') + '" | sudo -S chown ' + $user + ':' + $user + ' /var/lib/salon/chevet; fi'
& $sshExe @sshOpts $remote $mkdirCmd
if ($LASTEXITCODE -ne 0) { throw "ssh mkdir failed" }

& $scpExe @sshOpts $apk "${remote}:/var/lib/salon/chevet/salon-chevet.apk"
if ($LASTEXITCODE -ne 0) { throw "scp apk failed" }
& $scpExe @sshOpts $metaPath "${remote}:/var/lib/salon/chevet/version.json"
if ($LASTEXITCODE -ne 0) { throw "scp meta failed" }

Write-Host "OK - APK Chevet $versionName ($versionCode) sur le Pi"
Write-Host ("OTA: http://{0}:8080/api/chevet/version" -f $hostName)
Write-Host "Install USB: adb install -r app\build\outputs\apk\debug\app-debug.apk"
