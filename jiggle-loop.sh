#!/bin/bash
# keep-awake jiggle (user request 2026-12-29): sends a mouse-move command to
# the Windows relay every random 120-178 s so the display never reaches its
# ~3-minute idle threshold. Runs INSIDE this container - no separate
# Windows-side process (user directive: hide it in the docker image).
#
# Gate: when the relay is down the /dev/tcp open fails and the cycle is
# skipped, so the cursor only waggles while the relay is active (user rule).
#
# Movement uses mouse_event(MOUSEEVENTF_MOVE), NOT SetCursorPos/Cursor.Position:
# only injected input (mouse_event/keybd_event/SendInput) resets the Windows
# input-idle timer. SetCursorPos moves the cursor but the idle logic ignores
# it - which is why the old Windows-side jiggle failed (screen still slept).
#
# The $env:LIB='' guard is required: this laptop's LIB env var points at a
# non-existent C:\source\GCC\lib and CodeDom treats the invalid path as an
# error, killing every Add-Type (same workaround click.ps1 uses).
set -u
RELAY_HOST="${TOOLBOX_RELAY_TARGET:-host.docker.internal}"
RELAY_PORT="${TOOLBOX_RELAY_PORT:-2222}"

log() { echo "[jiggle] $(date -u '+%Y-%m-%d %H:%M:%S')Z $*"; }

while true; do
    # Random 18-28 s, NOT the original 120-178 s: event-log measurement
    # 2026-12-29 showed this machine (Modern Standby, on battery) re-enters
    # sleep exactly 30 s after each INJECTED wake (vs ~3 min after genuine
    # user input), so any interval >= 30 s leaves the screen dark most of
    # the time. Keep the band under 30 s.
    sleep $((18 + RANDOM % 11))
    # Gate: relay must be listening; failure = relay down, skip the cycle.
    exec 3<>/dev/tcp/$RELAY_HOST/$RELAY_PORT 2>/dev/null || { log 'relay down; idle'; continue; }
    dx=$((RANDOM % 11 - 5))
    dy=$((RANDOM % 11 - 5))
    if [ "$dx" -eq 0 ] && [ "$dy" -eq 0 ]; then dx=5; fi
    # P/Invoke params are int, NOT uint: PowerShell throws on converting a
    # negative int to UInt32, so uint params silently no-op on every negative
    # delta (rc stays 0). int marshals bit-identically to the DWORD args.
    ps_cmd="\$env:LIB=''; Add-Type -Namespace M -Name U -MemberDefinition '[DllImport(\"user32.dll\")] public static extern void mouse_event(int f, int dx, int dy, int e, UIntPtr x);'; [M.U]::mouse_event(0x01, $dx, $dy, 0, [UIntPtr]::Zero); Write-Output 'moved $dx,$dy'"
    b64=$(printf '%s' "$ps_cmd" | base64 | tr -d '\n')
    printf '%s\n' "$b64" >&3
    if IFS= read -r -t 240 resp <&3; then
        out=$(printf '%s' "$resp" | base64 -d 2>/dev/null)
        log "jiggle $dx,$dy -> $out"
    else
        log "jiggle $dx,$dy -> no response (timeout)"
    fi
    exec 3<&- 2>/dev/null
    exec 3>&- 2>/dev/null
done