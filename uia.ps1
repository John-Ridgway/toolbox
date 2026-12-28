# uia.ps1 - dumps the UI Automation tree as readable text (how the agent

# "reads the screen" for precise clicking: element names + bounding boxes).

# Usage: powershell -File uia.ps1 [-Out C:\temp\uia.txt] [-Full] [-MaxDepth 10] [-MaxNodes 400]

param(

    [string]$Out = "$env:TEMP\uia.txt",

    [switch]$Full,

    [int]$MaxDepth = 10,

    [int]$MaxNodes = 400

)



Add-Type -AssemblyName UIAutomationClient

Add-Type -AssemblyName UIAutomationTypes



$script:count = 0

$sb = New-Object System.Text.StringBuilder



function Walk($el, $depth) {

    if ($depth -gt $MaxDepth -or $script:count -ge $MaxNodes) { return }

    $script:count++

    try {

        $name = $el.Current.Name

        $ct = $el.Current.ControlType.ProgrammaticName -replace 'ControlType\.', ''

        $r = $el.Current.BoundingRectangle

        $rect = if ($r.Width -gt 0 -and $r.Height -gt 0) {
            " [$([int]$r.X),$([int]$r.Y) $([int]$r.Width)x$([int]$r.Height)]"
        } else { "" }
        $tgl = ""
        try {
            $ts = $el.Current.ToggleState
            if ($ts -ne [System.Windows.Automation.ToggleState]::Indeterminate -or $ct -eq 'CheckBox') { $tgl = " <$ts>" }
        } catch { }
        $indent = " " * ($depth * 2)
        [void]$sb.AppendLine("$indent$ct : $name$rect$tgl")
    } catch { }

    try {

        foreach ($c in $el.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {

            Walk $c ($depth + 1)

        }

    } catch { }

}



if ($Full) {

    Walk ([System.Windows.Automation.AutomationElement]::RootElement) 0

} else {

    $fg = [System.Windows.Automation.AutomationElement]::FocusedElement

    if (-not $fg) { $fg = [System.Windows.Automation.AutomationElement]::RootElement }

    Walk $fg 0

}



$dir = Split-Path $Out -Parent

if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

$sb.ToString() | Set-Content -Path $Out -Encoding UTF8

Write-Host "saved: $Out ($($script:count) nodes$(if ($Full) { ', full desktop' } else { ', focused window' }))"

