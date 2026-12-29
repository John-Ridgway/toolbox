# JiggleAwake - keep-awake mouse jiggle, relay-gated (user request 2026-12-29).
# While the relay is listening on 127.0.0.1:2222, nudges the cursor a few px
# every random 120-178 s so the display never reaches its ~3-minute idle
# threshold. Idles (no jiggle) while the relay is down. Single instance via
# mutex; log: %LOCALAPPDATA%\Temp\jiggle.log (rotates past 256 KB).
# Started by start-remote.ps1 (and the SyncHelper logon task that calls it).
# Stop: C:\source\toolbox\stop-jiggle.ps1

$m = New-Object System.Threading.Mutex($false, 'JiggleAwakeMutex')
if (-not $m.WaitOne(0)) { exit 0 }

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
$log = Join-Path $env:LOCALAPPDATA 'Temp\jiggle.log'

function Write-Log([string]$line) {
  try {
    if ((Test-Path $log) -and ((Get-Item $log).Length -gt 262144)) { Remove-Item $log }
    Add-Content -Path $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  ' + $line)
  } catch {}
}

while ($true) {
  Start-Sleep -Seconds (Get-Random -Minimum 120 -Maximum 179)
  try {
    $relayUp = [bool](Get-NetTCPConnection -LocalPort 2222 -State Listen -ErrorAction SilentlyContinue)
    if (-not $relayUp) { Write-Log 'idle (relay down)'; continue }
    $p  = [System.Windows.Forms.Cursor]::Position
    $x0 = $p.X; $y0 = $p.Y
    $dx = Get-Random -Minimum -7 -Maximum 8
    $dy = Get-Random -Minimum -7 -Maximum 8
    if ($dx -eq 0 -and $dy -eq 0) { $dx = 5 }
    $b  = [System.Windows.Forms.SystemInformation]::VirtualScreen
    if ($x0 + $dx -lt $b.X + 8 -or $x0 + $dx -gt $b.X + $b.Width  - 8 -or
        $y0 + $dy -lt $b.Y + 8 -or $y0 + $dy -gt $b.Y + $b.Height - 8) { $dx = -$dx; $dy = -$dy }
    [System.Windows.Forms.Cursor]::Position = [System.Drawing.Point]::new(($x0 + $dx), ($y0 + $dy))
    Start-Sleep -Milliseconds (Get-Random -Minimum 60 -Maximum 140)
    [System.Windows.Forms.Cursor]::Position = [System.Drawing.Point]::new($x0, $y0)
    Write-Log ('jiggle ' + $dx + ',' + $dy)
  } catch { Write-Log ('error ' + $_.Exception.Message) }
}
