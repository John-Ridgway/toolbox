# relay.ps1 - user-level command server for the remote agent.

# Listens on 127.0.0.1:2222 (or -Bind <ip>) inside the CURRENT (interactive desktop) session.

# Protocol: one line in = base64(UTF8 PowerShell script); one line out =

# base64(UTF8 JSON {"rc": <int>, "out": <string>}).

# Every command runs as a child powershell with a watchdog: on timeout the

# whole child process tree is killed and rc=-2 is returned, so one stuck

# command can never block the queue again.

param([string]$Bind = '127.0.0.1', [int]$Port = 2222, [int]$TimeoutMs = 240000)



$ErrorActionPreference = "Continue"

$log = "$env:TEMP\laptop-relay.log"

function Log($m) {

    "$(Get-Date -Format s) $m" | Add-Content -Path $log -Encoding UTF8

}

$tmpCmd = "$env:TEMP\laptop-relay-cmd.ps1"



$bindIp = if ($Bind -in @('*', '0.0.0.0', 'any')) { [System.Net.IPAddress]::Any } else { [System.Net.IPAddress]::Parse($Bind) }
$listener = New-Object System.Net.Sockets.TcpListener($bindIp, $Port)

$listener.Start()

Log "relay listening on 127.0.0.1:$Port (session $((Get-Process -Id $PID).SessionId))"

Write-Host "relay listening on 127.0.0.1:$Port (watchdog ${TimeoutMs}ms) - leave this window open."



while ($true) {

    $client = $listener.AcceptTcpClient()

    try {

        $stream = $client.GetStream()

        $reader = New-Object System.IO.StreamReader($stream)

        $writer = New-Object System.IO.StreamWriter($stream)

        $writer.AutoFlush = $true

        while ($true) {

            $line = $reader.ReadLine()

            if ($null -eq $line) { break }

            $line = $line.Trim()

            if ($line -eq "") { continue }

            try {

                $scriptText = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($line))

                $preview = $scriptText.Substring(0, [Math]::Min(120, $scriptText.Length)).Replace("`n", " ").Replace("`r", " ")

                Log ("cmd: " + $preview)

                [System.IO.File]::WriteAllText($tmpCmd, $scriptText, (New-Object System.Text.UTF8Encoding $true))

                $psi = New-Object System.Diagnostics.ProcessStartInfo

                $psi.FileName = "powershell.exe"

                $psi.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $tmpCmd + '"'

                $psi.UseShellExecute = $false

                $psi.RedirectStandardOutput = $true

                $psi.RedirectStandardError = $true

                $p = [System.Diagnostics.Process]::Start($psi)

                $outTask = $p.StandardOutput.ReadToEndAsync()

                $errTask = $p.StandardError.ReadToEndAsync()

                $finished = $p.WaitForExit($TimeoutMs)

                if (-not $finished) {

                    cmd /c ("taskkill /T /F /PID " + $p.Id) | Out-Null

                    Start-Sleep -Milliseconds 300

                    $json = @{ rc = -2; out = "TIMEOUT: command exceeded $TimeoutMs ms; child process tree killed" } | ConvertTo-Json -Compress

                    Log "cmd timed out; tree killed"

                } else {

                    $out = $outTask.Result

                    $err = $errTask.Result

                    $combined = $out

                    if ($err -and $err.Trim()) { $combined = $combined + "`n--- stderr ---`n" + $err }

                    $json = @{ rc = $p.ExitCode; out = $combined } | ConvertTo-Json -Compress

                }

            } catch {

                $json = @{ rc = -1; out = $_.Exception.Message } | ConvertTo-Json -Compress

                Log ("err: " + $_.Exception.Message)

            }

            $writer.WriteLine([System.Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($json)))

        }

    } catch {

        Log ("conn error: " + $_.Exception.Message)

    }

    try { $client.Close() } catch { }

}

