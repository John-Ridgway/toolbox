# verify.ps1 - reports what this laptop can do for the remote agent.

# Run: powershell -ExecutionPolicy Bypass -File verify.ps1

# Send the full output back to the agent.



$results = [ordered]@{}

function Check($name, $script) {

    try { $results[$name] = (& $script) }

    catch { $results[$name] = "ERROR: $($_.Exception.Message)" }

}



Check "WindowsEdition" { (Get-CimInstance Win32_OperatingSystem).Caption }

Check "OSBuild" { [System.Environment]::OSVersion.Version.ToString() }

Check "CurrentUser" { "$env:USERDOMAIN\$env:USERNAME" }

Check "IsAdmin" { ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }

Check "SSHClient" { if (Get-Command ssh -ErrorAction SilentlyContinue) { (cmd /c "ssh -V 2>&1") } else { "NOT FOUND" } }

Check "SSHServerService" {

    $s = Get-Service sshd -ErrorAction SilentlyContinue

    if ($s) { "$($s.Name) : $($s.Status) (StartType=$($s.StartType))" } else { "sshd service NOT FOUND" }

}

Check "WordCOM" {

    try { $w = New-Object -ComObject Word.Application; $v = $w.Version; $w.Quit()

          [void][Runtime.InteropServices.Marshal]::ReleaseComObject($w); "AVAILABLE (version $v)" }

    catch { "NOT AVAILABLE" }

}

Check "WordCOMInstance" {

    $w = New-Object -ComObject Word.Application

    $info = "path=$($w.Path) build=$($w.Build)"

    $w.Quit()

    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($w)

    $ctr = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue

    if ($ctr) { $info += " | C2R products: $($ctr.ProductReleaseIds)" }

    else { $info += " | no ClickToRun key (MSI-era Office?)" }

    $info

}

Check "OutlookCOMInstance" {

    $o = New-Object -ComObject Outlook.Application

    $info = "version=$($o.Version) build=$($o.Build)"

    $o.Quit()

    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($o)

    $new = Get-AppxPackage -Name "Microsoft.OutlookForWindows" -ErrorAction SilentlyContinue

    if ($new) { $info += " | new Outlook (OutlookForWindows) present: $($new.Version)" }

    $info

}

Check "EdgeInstalled" {

    $p1 = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"

    $p2 = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"

    if (Test-Path $p1) { "FOUND: $p1" } elseif (Test-Path $p2) { "FOUND: $p2" } else { "NOT at default paths" }

}

Check "ScreenResolution" {

    Add-Type -AssemblyName System.Windows.Forms

    [System.Windows.Forms.Screen]::PrimaryScreen.Bounds.ToString()

}

Check "SessionContextVerdict" {

    $mine = (Get-Process -Id $PID).SessionId

    $e = Get-Process explorer -ErrorAction SilentlyContinue | Select-Object -First 1

    if ($e -and $e.SessionId -eq $mine) {

        "OK - same session as explorer ($mine); GUI/screenshot will work from the relay"

    } elseif ($e) {

        "MISMATCH - this shell is session $mine vs explorer session $($e.SessionId); run the relay from the desktop (start-relay.bat)"

    } else { "explorer not found - cannot compare" }

}

Check "RelayListening" {

    try { $c = New-Object Net.Sockets.TcpClient; $c.Connect("127.0.0.1", 2222); $c.Close(); "YES (127.0.0.1:2222)" }

    catch { "no" }

}

Check "LogonTaskRegistered" {

    $t = cmd /c "schtasks /query /tn SyncHelper 2>nul"

    if ($LASTEXITCODE -eq 0) { "registered" } else { "not registered" }

}



Write-Host ""

Write-Host "==== laptop-driver verify ===="

foreach ($k in $results.Keys) { Write-Host ("{0,-28} {1}" -f $k, $results[$k]) }

Write-Host "=============================="

Write-Host "Send everything above back for review."

