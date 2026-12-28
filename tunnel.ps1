# tunnel.ps1 - keeps the reverse SSH tunnel from this laptop to the host alive.

# Forwards TWO host-side ports back to the laptop:

#   host 2222 -> laptop 2222 (the relay command server)

#   host 9222 -> laptop 9222 (Edge DevTools protocol, once Edge is launched)

# Usage: powershell -ExecutionPolicy Bypass -File tunnel.ps1

#        (optional: -TargetHost 10.0.0.83 -User snutz)

param(

    [string]$TargetHost = "10.0.0.83",

    [string]$User = "snutz"

)



Write-Host "[tunnel] wire: ssh wrapped in TLS to host:443 (local stunnel front at 127.0.0.1:2223)"

Write-Host "[tunnel] forwards riding that wire: host 2222 -> laptop relay, host 9222 -> laptop Edge CDP"

Write-Host "[tunnel] leave this window open (or set up a logon task). Ctrl+C to stop."



while ($true) {

    Write-Host "[tunnel] $(Get-Date -Format HH:mm:ss) connecting..."

    ssh laptop-tunnel

    $pause = Get-Random -Minimum 4 -Maximum 9

    Write-Host "[tunnel] disconnected; reconnecting in $pause s..."

    Start-Sleep -Seconds $pause

}

