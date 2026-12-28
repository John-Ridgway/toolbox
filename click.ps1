# click.ps1 - human-like cursor glide + click.
# The pointer travels in eased steps along a RANDOM ARCED path (perpendicular
# bow between 2 and 100 px off the straight centerline, random side), with a
# RANDOM total travel time, biased fast: ~90% of clicks 0.2-0.8 s, ~10%
# slow (1.4-2 s), then presses the button.
# Usage: powershell -File click.ps1 -X 960 -Y 540 [-Button left|right|double]
#        [-Steps 25] [-Teleport] [-DurationMs 0] [-ArcPx 0]
param(
    [Parameter(Mandatory = $true)][int]$X,
    [Parameter(Mandatory = $true)][int]$Y,
    [ValidateSet("left", "right", "double")][string]$Button = "left",
    [int]$Steps = 25,
    [switch]$Teleport,
    [int]$DurationMs = 0,
    [int]$ArcPx = 0
)

$oldLib = $env:LIB
$env:LIB = ''
try {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Mouse {
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, UIntPtr dwExtraInfo);
    public const uint LEFTDOWN = 0x02, LEFTUP = 0x04, RIGHTDOWN = 0x08, RIGHTUP = 0x10;
}
"@
} finally {
    $env:LIB = $oldLib
}
Add-Type -AssemblyName System.Windows.Forms
$pos = [System.Windows.Forms.Cursor]::Position
$x0 = $pos.X
$y0 = $pos.Y

if (-not $Teleport) {
    if ($Steps -lt 1) { $Steps = 1 }
    if ($DurationMs -le 0) {
        # Biased-fast mix (user, 2026-12-27): ~1 in 10 clicks slow (~2 s),
        # the rest quick (0.2-0.8 s).
        if ((Get-Random -Minimum 0 -Maximum 10) -eq 0) {
            $DurationMs = Get-Random -Minimum 1400 -Maximum 2001
        } else {
            $DurationMs = Get-Random -Minimum 200 -Maximum 801
        }
    }
    if ($ArcPx -le 0) {
        $ArcPx = Get-Random -Minimum 2 -Maximum 101
        if ((Get-Random -Minimum 0 -Maximum 2) -eq 1) { $ArcPx = -$ArcPx }
    }
    $dx = $X - $x0
    $dy = $Y - $y0
    $len = [Math]::Sqrt(($dx * $dx) + ($dy * $dy))
    $stepMs = [int]($DurationMs / $Steps)
    if ($stepMs -lt 4) { $stepMs = 4 }
    if ($len -lt 2) {
        [void][Mouse]::SetCursorPos($X, $Y)
    } else {
        $ux = -$dy / $len
        $uy = $dx / $len
        for ($i = 1; $i -le $Steps; $i++) {
            $t = $i / $Steps
            $e = $t * $t * (3 - 2 * $t)
            $off = $ArcPx * [Math]::Sin([Math]::PI * $e)
            $nx = [int]($x0 + $dx * $e + $ux * $off)
            $ny = [int]($y0 + $dy * $e + $uy * $off)
            [void][Mouse]::SetCursorPos($nx, $ny)
            Start-Sleep -Milliseconds $stepMs
        }
        [void][Mouse]::SetCursorPos($X, $Y)
    }
} else {
    [void][Mouse]::SetCursorPos($X, $Y)
}
Start-Sleep -Milliseconds 120

if ($Button -eq "double") {
    [Mouse]::mouse_event([Mouse]::LEFTDOWN, 0, 0, 2, [UIntPtr]::Zero)
    [Mouse]::mouse_event([Mouse]::LEFTUP, 0, 0, 2, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 80
}

$down = if ($Button -eq "right") { [Mouse]::RIGHTDOWN } else { [Mouse]::LEFTDOWN }
$up   = if ($Button -eq "right") { [Mouse]::RIGHTUP }   else { [Mouse]::LEFTUP }
[Mouse]::mouse_event($down, 0, 0, 0, [UIntPtr]::Zero)
Start-Sleep -Milliseconds 60
[Mouse]::mouse_event($up, 0, 0, 0, [UIntPtr]::Zero)

Write-Host "glided+clicked $Button at ($X,$Y) from ($x0,$y0) in ${DurationMs}ms arc=${ArcPx}px"
