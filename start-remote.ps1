# start-remote.ps1 - service starter for remote piloting.
#
# Preferred (container) mode: a docker container named "toolbox" carries the
# TLS client and the reverse tunnel. This script makes sure it is running and
# starts the relay, which must run inside the interactive desktop session.
#
# Fallback (legacy) mode: with no toolbox container present, starts the
# bundled stunnel.exe + tunnel.ps1 pair instead (the old arrangement).
#
# Idempotent: skips anything already running. Shows a status box at the end
# unless -Quiet (used by the logon scheduled task).
param([switch]$Quiet)

$dir = Split-Path -Parent $MyInvocation.MyCommand.Path

function Port-Listening([int]$p) {
    try { $c = New-Object Net.Sockets.TcpClient; $c.Connect('127.0.0.1', $p); $c.Close(); $true } catch { $false }
}

# ensure the user ssh config carries the tunnel alias (used by the legacy
# fallback path); idempotent, user-level file.
$cfg = Join-Path $env:USERPROFILE '.ssh\config'
if (-not (Test-Path $cfg)) {
    New-Item -ItemType Directory (Split-Path $cfg) -Force | Out-Null
}
if (-not (Select-String -Path $cfg -Pattern 'Host laptop-tunnel' -Quiet -ErrorAction SilentlyContinue)) {
    @'
Host laptop-tunnel
    HostName 127.0.0.1
    Port 2223
    User snutz
    BatchMode yes
    StrictHostKeyChecking accept-new
    ExitOnForwardFailure yes
    ServerAliveInterval 27
    ServerAliveCountMax 4
    RemoteForward 2222 127.0.0.1:2222
    RemoteForward 9222 127.0.0.1:9222
'@ | Add-Content $cfg
}

# --- ensure Docker Desktop is running (primary config = container tunnel) ---
function Test-DockerReady {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { return $false }
    & docker info 2>$null | Out-Null
    return ($LASTEXITCODE -eq 0)
}
if (-not (Test-DockerReady)) {
    $dd = 'C:\Program Files\Docker\Docker\Docker Desktop.exe'
    if (-not (Test-Path $dd)) { $dd = 'C:\Program Files\Docker\Docker\frontend\Docker Desktop.exe' }
    if (Test-Path $dd) {
        Start-Process $dd
        foreach ($i in 1..45) {          # engine can take ~90s to come up
            Start-Sleep -Seconds 2
            if (Test-DockerReady) { break }
        }
    }
}

# --- detect the toolbox container (docker may still be starting) ---
$containerMode = $false
if (Get-Command docker -ErrorAction SilentlyContinue) {
    foreach ($i in 1..3) {
        $names = & docker ps -a --filter "name=^toolbox$" --format "{{.Names}}" 2>$null
        if ($LASTEXITCODE -eq 0) {
            if ($names -match 'toolbox') { $containerMode = $true }
            break
        }
        Start-Sleep -Seconds 2
    }
}

$relayWas = Port-Listening 2222
$containerStarted = $false
$tunnelWas = $false
$stunnelWas = $false

if ($containerMode) {
    # the container carries the tunnel; retire any legacy tunnel processes
    @(Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" |
        Where-Object { $_.CommandLine -like '*laptop-tunnel*' }) |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    $state = & docker inspect -f "{{.State.Status}}" toolbox 2>$null
    if ($state -ne 'running') {
        & docker start toolbox 2>$null | Out-Null
        $containerStarted = $true
    }
} else {
    $tunnelWas = @(Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" |
        Where-Object { $_.CommandLine -like '*laptop-tunnel*' }) -ne @()
    $stunnelWas = Port-Listening 2223
    if (-not $stunnelWas) {
        Start-Process cmd -ArgumentList '/c', ('title laptop-stunnel & "' + $dir + '\stunnel\stunnel.exe" "' + $dir + '\stunnel\client.conf"') -WindowStyle Minimized
    }
    if (-not $tunnelWas) {
        Start-Process cmd -ArgumentList '/c', ('title laptop-tunnel & powershell -NoProfile -ExecutionPolicy Bypass -File "' + $dir + '\tunnel.ps1"') -WindowStyle Minimized
    }
}

if (-not $relayWas) {
    Start-Process cmd -ArgumentList '/c', ('title laptop-relay & powershell -NoProfile -ExecutionPolicy Bypass -File "' + $dir + '\relay.ps1"') -WindowStyle Minimized
}

# --- keep-awake mouse jiggle: relay-gated (the script checks port 2222 each
# cycle and idles while the relay is down). Idempotent via a named mutex, so
# repeated start-remote runs never stack instances.
Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ($dir + '\jiggle.ps1') -WindowStyle Hidden

Start-Sleep -Seconds 6

$relayNow = Port-Listening 2222
$msg = "laptop-driver status"
if ($containerMode) {
    $cstate = & docker inspect -f "{{.State.Status}}" toolbox 2>$null
    $msg += "`ntunnel container (toolbox): " + $(if ($cstate -eq 'running') { 'running' } else { "NOT RUNNING ($cstate)" })
    if ($containerStarted) { $msg += "`nstarted: tunnel container" }
} else {
    $stunnelNow = Port-Listening 2223
    $tunnelNow = @(Get-CimInstance Win32_Process -Filter "Name='ssh.exe'" |
        Where-Object { $_.CommandLine -like '*laptop-tunnel*' }) -ne @()
    $msg += "`nstunnel TLS client (127.0.0.1:2223): " + $(if ($stunnelNow) { 'listening' } else { 'FAILED' })
    $msg += "`ntunnel (ssh -R to host): " + $(if ($tunnelNow) { 'ssh process alive' } else { 'FAILED' })
    if (-not $stunnelWas) { $msg += "`nstarted: stunnel TLS client" }
    if (-not $tunnelWas) { $msg += "`nstarted: tunnel" }
}
$msg += "`nrelay  (127.0.0.1:2222): " + $(if ($relayNow) { 'listening' } else { 'FAILED' })
if ($relayWas) { $msg += "`nrelay was already running (skipped)" }
if (-not $containerMode) {
    $msg += "`n`nNote: no toolbox container found - legacy mode. Run"
    $msg += "`ninstall-container.ps1 from the repo folder to switch over."
}
$msg += "`n`nNote: Edge with the CDP port is NOT a service - it is"
$msg += "`nlaunched on demand when browser work is needed."
if (-not $Quiet) {
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show($msg, "toolbox", "OK", "Information")
} else {
    Write-Host $msg
}
