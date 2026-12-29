# install-container.ps1 - one-time container setup.
# Pulls the toolbox image and (re)creates the container with the ssh key
# mounted read-only and the kit folder mounted (the folder is git-owned).
#
# Usage: powershell -ExecutionPolicy Bypass -File install-container.ps1 [-KitDir C:\source\toolbox]
param([string]$KitDir = 'C:\source\toolbox')

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host "docker not found on PATH - install/start Docker Desktop first."
    exit 1
}

$key = Join-Path $env:USERPROFILE '.ssh\id_ed25519'
if (-not (Test-Path $key)) {
    Write-Host "WARNING: no ssh key at $key"
    Write-Host "Create one (ssh-keygen -t ed25519) and append the .pub half to the"
    Write-Host "host's ~/.ssh/authorized_keys before relying on the tunnel."
}

if (-not (Test-Path $KitDir)) {
    New-Item -ItemType Directory -Path $KitDir -Force | Out-Null
    Write-Host "Created $KitDir"
}

docker pull ghcr.io/john-ridgway/toolbox:latest
if ($LASTEXITCODE -ne 0) { Write-Host "pull failed with exit $LASTEXITCODE"; exit 1 }

docker rm -f toolbox 2>$null | Out-Null
# PS 5.1 note: argument-array splatting avoids fragile backtick continuations.
$runArgs = @(
    'run', '-d', '--name', 'toolbox', '--restart', 'unless-stopped',
    '-v', "${key}:/run/toolbox-key:ro",
    '-v', "${KitDir}:/devtools",
    'ghcr.io/john-ridgway/toolbox:latest'
)
docker @runArgs
if ($LASTEXITCODE -eq 0) {
    Write-Host "OK: container 'toolbox' created and started."
    Write-Host "The kit folder $KitDir is git-owned: update it with git pull."
    Write-Host "Then run start-remote.bat (or reboot) to start the relay."
} else {
    Write-Host "docker run failed with exit $LASTEXITCODE"
}
