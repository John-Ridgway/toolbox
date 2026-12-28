# demo-filter.ps1 - brings the saved Allegiant Air Logs Jira filter ON SCREEN
# with the mouse (taskbar click -> address bar click -> type URL -> Enter),
# waits for it to render, then reads the issue rows back FROM THE SCREEN and
# saves them, so results come from what is visibly displayed - not a
# background API call.
$kit = 'C:\Users\devin.shanor-smith\Downloads\laptop-driver\laptop-driver'
$ErrorActionPreference = 'Stop'
Start-Sleep -Seconds 15
Add-Type -AssemblyName UIAutomationClient; Add-Type -AssemblyName UIAutomationTypes
$root = [System.Windows.Automation.AutomationElement]::RootElement
# 1) Edge forward via its taskbar button
$all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
foreach ($e in $all) {
  $ct = $e.Current.ControlType.ProgrammaticName -replace 'ControlType\.',''
  if ($ct -eq 'Button' -and ($e.Current.Name -like 'Microsoft Edge - *' -or $e.Current.Name -eq 'Microsoft Edge')) {
    $r = $e.Current.BoundingRectangle
    & (Join-Path $kit 'click.ps1') -X ([int]($r.X + $r.Width / 2)) -Y ([int]($r.Y + $r.Height / 2))
    break
  }
}
Start-Sleep -Milliseconds 1200
# 2) find the Edge window and click its address bar
$win = $null
foreach ($w in $root.FindAll([System.Windows.Automation.TreeScope]::Children, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Window)))) {
  if ($w.Current.Name -match 'Edge') { $win = $w; break }
}
if (-not $win) { 'DEMO-FAIL: no Edge window'; exit 1 }
$addr = $null
foreach ($x in $win.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Edit)))) {
  if ($x.Current.Name -match 'Address') { $addr = $x; break }
}
if (-not $addr) { 'DEMO-FAIL: no address bar'; exit 1 }
$r = $addr.Current.BoundingRectangle
& (Join-Path $kit 'click.ps1') -X ([int]($r.X + $r.Width / 2)) -Y ([int]($r.Y + $r.Height / 2))
Start-Sleep -Milliseconds 600
# 3) type the filter URL and hit Enter
& (Join-Path $kit 'type.ps1') -Text 'https://traxcorp.atlassian.net/issues/?filter=16791' -Enter
Start-Sleep -Seconds 9
# 4) read the issue rows OFF THE SCREEN and save them
$sb = New-Object System.Text.StringBuilder
$nodes = $win.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
$n = 0
foreach ($e in $nodes) {
  $nm = $e.Current.Name
  if ($nm -and $nm -match '^[A-Z]{2,12}-\d{2,6}' -and $n -lt 25) {
    $r = $e.Current.BoundingRectangle
    [void]$sb.AppendLine($nm + '  [' + [int]$r.X + ',' + [int]$r.Y + ']')
    $n++
  }
}
$winName = $win.Current.Name
$head = 'window: ' + $winName + "`r`nrows-found: " + $n + "`r`n"
($head + $sb.ToString()) | Set-Content (Join-Path $env:TEMP 'filter-onscreen.txt')
& (Join-Path $kit 'shot.ps1')
'demo-filter: done (' + $n + ' on-screen rows)'
