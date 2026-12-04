#Requires -Version 5.1
# Build l'APK debug (meme signature qu'Android Studio) et l'envoie sur le Pi pour OTA.
# Usage :
#   powershell -ExecutionPolicy Bypass -File .\scripts\push-remote-apk.ps1
#   powershell -ExecutionPolicy Bypass -File .\scripts\push-remote-apk.ps1 salon.local

param(
    [Parameter(Position = 0)]
    [string]$Target = "salon.local"
)

# Mot de passe sudo Pi : $env:SALON_SUDO_PASS (obligatoire si sudo demande un mdp)

$ErrorActionPreference = "Stop"
$Repo = Split-Path $PSScriptRoot -Parent
$Android = Join-Path $Repo "android-remote"
Set-Location $Android

# JDK Android Studio (force, ignore un JAVA_HOME casse)
$javaHome = $null
$jbrCandidates = @(
    "C:\Program Files\Android\Android Studio\jbr",
    "$env:LOCALAPPDATA\Programs\Android\Android Studio\jbr",
    "C:\Program Files\Google\Android Studio\jbr"
) + @(Get-ChildItem "C:\Program Files\Microsoft\jdk-*" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
if ($env:JAVA_HOME -and (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME "bin\java.exe"))) {
    $jbrCandidates = @($env:JAVA_HOME) + $jbrCandidates
}
foreach ($jbr in $jbrCandidates) {
    if (-not $jbr) { continue }
    $javaExe = Join-Path $jbr "bin\java.exe"
    if (Test-Path -LiteralPath $javaExe) {
        $javaHome = $jbr
        break
    }
}
if (-not $javaHome) {
    throw "JDK introuvable (Android Studio jbr ou Microsoft/Eclipse JDK 17+)."
}
$env:JAVA_HOME = $javaHome
$env:Path = (Join-Path $javaHome "bin") + ";" + $env:Path
Write-Host "JAVA_HOME=$javaHome"

$hostName = $Target.Trim()
$user = "salon"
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

# Lire version depuis build.gradle.kts
$gradle = Get-Content (Join-Path $Android "app\build.gradle.kts") -Raw
$codeM = [regex]::Match($gradle, 'versionCode\s*=\s*(\d+)')
$nameM = [regex]::Match($gradle, 'versionName\s*=\s*"([^"]+)"')
$versionCode = if ($codeM.Success) { $codeM.Groups[1].Value } else { "0" }
$versionName = if ($nameM.Success) { $nameM.Groups[1].Value } else { "0.0.0" }

Write-Host "==> Build APK debug (v$versionName / code $versionCode)"
$gradlew = Join-Path $Android "gradlew.bat"
if (-not (Test-Path -LiteralPath $gradlew)) {
    throw "gradlew.bat manquant dans android-remote"
}
# cmd.exe propage JAVA_HOME de facon fiable vers Gradle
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
$metaPath = Join-Path $env:TEMP "salon-remote-version.json"
Set-Content -Path $metaPath -Value $meta -NoNewline

Write-Host "==> Upload vers $remote (/var/lib/salon/remote)"
$sudoPass = if ($env:SALON_SUDO_PASS) { $env:SALON_SUDO_PASS } else { "changeme" }
$mkdirCmd = 'if sudo -n true 2>/dev/null; then sudo mkdir -p /var/lib/salon/remote && sudo chown ' + $user + ':' + $user + ' /var/lib/salon/remote; else printf "%s\n" "' + $sudoPass.Replace('"','') + '" | sudo -S mkdir -p /var/lib/salon/remote && printf "%s\n" "' + $sudoPass.Replace('"','') + '" | sudo -S chown ' + $user + ':' + $user + ' /var/lib/salon/remote; fi'
& $sshExe @sshOpts $remote $mkdirCmd
if ($LASTEXITCODE -ne 0) { throw "ssh mkdir failed" }

& $scpExe @sshOpts $apk "${remote}:/var/lib/salon/remote/salon-remote.apk"
if ($LASTEXITCODE -ne 0) { throw "scp apk failed" }
& $scpExe @sshOpts $metaPath "${remote}:/var/lib/salon/remote/version.json"
if ($LASTEXITCODE -ne 0) { throw "scp meta failed" }

Write-Host "OK - APK $versionName ($versionCode) sur le Pi"
Write-Host "Sur le telephone: ouvre Salon Remote (MAJ auto)"
Write-Host ("Ou: http://{0}:8080/api/remote/version" -f $hostName)
