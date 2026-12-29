# Stop the JiggleAwake jiggle: kill any running copy. start-remote relaunches
# it on the next run; to disable keep-awake entirely, remove the jiggle
# Start-Process line from start-remote.ps1.
Get-WmiObject Win32_Process -Filter "Name='powershell.exe'" |
  Where-Object { $_.CommandLine -match 'toolbox\\jiggle\.ps1' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Write-Output 'jiggle stopped'
