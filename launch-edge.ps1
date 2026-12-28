# launch-edge.ps1 - starts Edge with the Chrome DevTools protocol (CDP) port
# open, using the user's real Edge profile (so logins/cookies/history are his).
# GOTCHA: the debug port only activates if Edge is NOT already running with
# that profile. This script closes nothing - if CDP doesn't come up, close
# Edge fully and rerun, or pass -ProfileDir to use a separate profile.
# Usage: powershell -File launch-edge.ps1 [-Port 9222] [-Url https://www.bing.com] [-ProfileDir ""]
param(
    [int]$Port = 9222,
    [string]$Url = "https://www.bing.com",
    [string]$ProfileDir = ""
)

$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (-not (Test-Path $edge)) { $edge = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" }
if (-not (Test-Path $edge)) { Write-Host "ERROR: msedge.exe not found at default paths"; exit 1 }

if ($ProfileDir) {
    $args = @("--remote-debugging-port=$Port", "--user-data-dir=$ProfileDir", $Url)
} else {
    $args = @("--remote-debugging-port=$Port", $Url)
}

Start-Process $edge -ArgumentList $args
Start-Sleep -Seconds 3

# Check whether CDP actually came up
try {
    $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 "http://localhost:$Port/json/version"
    Write-Host "Edge launched; CDP live on http://localhost:$Port"
} catch {
    Write-Host "Edge launched BUT CDP not answering on port $Port."
    Write-Host "Likely cause: Edge was already running with this profile."
    Write-Host "Fix: close all Edge windows and rerun, or pass -ProfileDir C:\temp\edge-profile"
}
