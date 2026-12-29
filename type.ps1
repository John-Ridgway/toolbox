# type.ps1 - types text into the focused control one character per tick,
# human-paced at 60-90 wpm (randomly drifting inside the band, ~6 chars
# per word). SendKeys SendText escapes special characters automatically.
#
# Usage: powershell -File type.ps1 -Text "hello world" [-Enter]
# NOTE: the relay watchdog kills a command tree after 240s - split long
# texts into <=~1200-char chunks across separate dispatches.

param(
    [Parameter(Mandatory = $true)][string]$Text,
    [switch]$Enter
)

Add-Type -AssemblyName System.Windows.Forms

function Esc([string]$t) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($c in $t.ToCharArray()) {
        if ('+^%~(){}[]'.IndexOf($c) -ge 0) { [void]$sb.Append('{' + $c + '}') }
        else { [void]$sb.Append([string]$c) }
    }
    $sb.ToString()
}

$charsPerWord = 6
$keyOverheadMs = 20     # approx SendWait cost per char; subtracted so the WALL pace stays in the 60-90wpm band
foreach ($c in $Text.ToCharArray()) {
    [System.Windows.Forms.SendKeys]::SendWait((Esc ([string]$c)))
    $wpm = 60 + (Get-Random -Minimum 0 -Maximum 31)
    $ms = [int](60000.0 / ($wpm * $charsPerWord)) - $keyOverheadMs
    $jitter = Get-Random -Minimum -10 -Maximum 11
    Start-Sleep -Milliseconds ([Math]::Max(30, $ms + $jitter))
}

if ($Enter) {
    Start-Sleep -Milliseconds 150
    [System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
}

Write-Host "typed $($Text.Length) chars at human pace$(if ($Enter) { ' + Enter' } else { '' })"
