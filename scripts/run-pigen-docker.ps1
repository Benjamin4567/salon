#Requires -Version 5.1
# Build Salon Raspberry Pi OS image (arm64) with Docker Desktop + Windows paths.

$ErrorActionPreference = "Continue"
$env:Path = "C:\Program Files\Docker\Docker\resources\bin;C:\Program Files\Git\cmd;" + $env:Path

$Pigen = "C:\src\pi-gen-salon-arm64"
$Config = Join-Path $Pigen "config"
$Name = "pigen_work"
$Log = "C:\src\pi-gen-salon-build.log"

if (-not (Test-Path (Join-Path $Pigen "Dockerfile"))) {
    throw "pi-gen introuvable: $Pigen (clone branch arm64)"
}

Write-Host "Log: $Log"
Write-Host "Pigen: $Pigen"

# Fix CRLF
Get-ChildItem $Pigen -Recurse -File | Where-Object {
  $_.Extension -match '\.(sh|sed|txt|conf|cfg|in|list|sources)$' -or
  $_.Name -in @('Dockerfile','depends','common','config','build.sh','build-docker.sh','remove-comments.sed','_docker_inner.sh') -or
  ($_.Extension -eq '' -and $_.Length -lt 200KB)
} | ForEach-Object {
  try {
    if ($_.Length -gt 2MB) { return }
    $bytes = [IO.File]::ReadAllBytes($_.FullName)
    if ($bytes -contains 0) { return }
    $text = [Text.Encoding]::UTF8.GetString($bytes)
    if ($text.Contains([char]13)) {
      $text2 = $text -replace "`r`n", "`n" -replace "`r", "`n"
      [IO.File]::WriteAllText($_.FullName, $text2, (New-Object System.Text.UTF8Encoding $false))
    }
  } catch {}
}

cmd /c "docker rm -vf $Name >nul 2>&1"
cmd /c "docker rm -vf ${Name}_cont >nul 2>&1"
if (Test-Path $Log) { Remove-Item $Log -Force }

# Inner build script mounted at runtime (not baked into image)
$inner = @'
set -e
mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc || true
echo "binfmt entries:"
ls /proc/sys/fs/binfmt_misc || true
if ! arch-test arm64; then
  echo "arm64 emulation missing"
  exit 1
fi
echo "arm64 emulation OK"
cd /pi-gen
./build.sh
rsync -av work/*/build.log deploy/ || true
'@
$innerFile = Join-Path $Pigen "_docker_inner.sh"
[IO.File]::WriteAllText($innerFile, ($inner -replace "`r`n","`n" -replace "`r","`n"), (New-Object System.Text.UTF8Encoding $false))

Write-Host "Building docker image pi-gen (cached OK if unchanged)..."
cmd /c "docker build --platform linux/386 --build-arg BASE_IMAGE=docker.io/i386/debian:trixie -t pi-gen `"$Pigen`" >> `"$Log`" 2>&1"
if ($LASTEXITCODE -ne 0) {
    Get-Content $Log -Tail 50
    throw "docker build failed ($LASTEXITCODE)"
}
Write-Host "Image pi-gen built."

Write-Host "Installing arm64 qemu binfmt RIGHT BEFORE run..."
cmd /c "docker run --privileged --rm tonistiigi/binfmt --install arm64 >> `"$Log`" 2>&1"

$gitHash = "unknown"
Push-Location $Pigen
try { $gitHash = (git rev-parse HEAD 2>$null) } catch {}
Pop-Location

Write-Host "Running privileged build (30-90+ min)..."
# Mount inner script + config from host
cmd /c "docker run --name $Name --privileged --volume `"${Config}:/config:ro`" --volume `"${innerFile}:/inner.sh:ro`" -e GIT_HASH=$gitHash pi-gen bash -e -o pipefail /inner.sh >> `"$Log`" 2>&1"
$runCode = $LASTEXITCODE
if ($runCode -ne 0) {
    Write-Host "Container failed ($runCode). Tail:"
    Get-Content $Log -Tail 100
    throw "pi-gen container failed ($runCode)"
}

Write-Host "Copying deploy/ ..."
$deploy = Join-Path $Pigen "deploy"
New-Item -ItemType Directory -Force -Path $deploy | Out-Null
cmd /c "docker cp ${Name}:/pi-gen/deploy/. `"$deploy`""
cmd /c "docker logs --timestamps $Name > `"$deploy\build-docker.log`" 2>&1"
cmd /c "docker rm -v $Name >nul 2>&1"

$outDir = "C:\Users\benja\OneDrive\Documents\raspberry\image\deploy"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
Copy-Item "$deploy\*" $outDir -Force -ErrorAction SilentlyContinue

Write-Host "Done."
Get-ChildItem $deploy | Format-Table Name, Length, LastWriteTime
Get-ChildItem $outDir | Format-Table Name, Length, LastWriteTime
