# type.ps1 - types text into the focused control (SendKeys SendText escapes
# special characters automatically).
# Usage: powershell -File type.ps1 -Text "hello world" [-Enter]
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

[System.Windows.Forms.SendKeys]::SendWait((Esc $Text))
if ($Enter) {
    Start-Sleep -Milliseconds 100
    [System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
}
Write-Host "typed $($Text.Length) chars$(if ($Enter) { ' + Enter' } else { '' })"
