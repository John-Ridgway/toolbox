# Stop the JiggleAwake jiggle: end the task instance + kill any running copy.
schtasks /End /TN JiggleAwake 2>$null | Out-Null
Get-WmiObject Win32_Process -Filter "Name='powershell.exe'" |
  Where-Object { $_.CommandLine -match 'jiggle\.ps1' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Write-Output 'jiggle stopped (task stays registered; disable with: schtasks /Change /TN JiggleAwake /Disable)'
