# install-task.ps1 - registers a per-user logon task so the relay starts

# automatically at logon. Current-user tasks need no admin.

# Usage: powershell -ExecutionPolicy Bypass -File install-task.ps1

$dir = Split-Path -Parent $MyInvocation.MyCommand.Path

$bat = Join-Path $dir "start-remote.bat"

schtasks /create /tn "SyncHelper" /tr "`"$bat`" -Quiet" /sc onlogon /rl limited /f
if ($LASTEXITCODE -eq 0) {
    Write-Host "OK: task SyncHelper registered - the relay will start at every logon."
} else {
    Write-Host "schtasks failed with exit $LASTEXITCODE - use start-remote.bat manually instead."
}
