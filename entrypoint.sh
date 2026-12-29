#!/bin/bash
# toolbox container supervisor.
# Keeps an outbound, TLS-wrapped reverse SSH tunnel alive from this machine
# to the host, with automatic target failover (LAN / tailnet / public name).
set -u

USER_NAME="${TOOLBOX_USER:-snutz}"
TARGETS="${TOOLBOX_TARGETS:-10.0.0.83 100.91.37.64 snutz.tail21557b.ts.net}"
TARGET_PORT="${TOOLBOX_PORT:-443}"
RELAY_TARGET="${TOOLBOX_RELAY_TARGET:-host.docker.internal}"
KEY_SRC="${TOOLBOX_KEY:-/run/toolbox-key}"

mkdir -p /root/.ssh
chmod 700 /root/.ssh
if [ -f "$KEY_SRC" ]; then
    cp "$KEY_SRC" /root/.ssh/id_ed25519
    chmod 600 /root/.ssh/id_ed25519
fi

# The laptop kit folder is git-owned (C:\source\toolbox): `git pull` is the
# update path, so the container no longer refreshes it (user directive
# 2026-12-29). The mount may still exist for ad-hoc access; nothing writes.

# keep-awake jiggle (user request 2026-12-29): lives in this container, not
# as a separate Windows process. Reaches the relay directly
# (host.docker.internal) and gates itself on relay reachability; logs to
# docker logs.
bash /kit/jiggle-loop.sh &
JIG_PID=$!

SSH_PID=""
STUN_PID=""
cleanup() {
    kill $SSH_PID $STUN_PID $JIG_PID 2>/dev/null
    exit 0
}
trap cleanup TERM INT

pick_target() {
    local t
    for t in $TARGETS; do
        if nc -z -w 2 "$t" "$TARGET_PORT" 2>/dev/null; then
            printf '%s' "$t"
            return 0
        fi
    done
    return 1
}

while true; do
    TARGET="$(pick_target)" || { sleep 5; continue; }
    echo "[toolbox] $(date -u '+%Y-%m-%d %H:%M:%S')Z tunnel target $TARGET:$TARGET_PORT"

    {
        echo "[toolbox]"
        echo "client = yes"
        echo "accept = 127.0.0.1:2223"
        echo "connect = $TARGET:$TARGET_PORT"
        echo "sni = $TARGET"
        echo "verify = 0"
    } > /etc/stunnel/toolbox.conf

    stunnel /etc/stunnel/toolbox.conf &
    STUN_PID=$!

    for _ in 1 2 3 4 5 6 7 8 9 10; do
        nc -z 127.0.0.1 2223 2>/dev/null && break
        sleep 0.3
    done

    if ! kill -0 $STUN_PID 2>/dev/null; then
        echo "[toolbox] $(date -u '+%Y-%m-%d %H:%M:%S')Z stunnel exited early; retrying"
        sleep 3
        continue
    fi

    ssh -N \
        -i /root/.ssh/id_ed25519 \
        -o BatchMode=yes \
        -o StrictHostKeyChecking=yes \
        -o UserKnownHostsFile=/etc/toolbox/known_hosts \
        -o ServerAliveInterval=27 \
        -o ServerAliveCountMax=4 \
        -o ExitOnForwardFailure=yes \
        -o ConnectTimeout=15 \
        -R 2222:$RELAY_TARGET:2222 \
        -R 9222:$RELAY_TARGET:9222 \
        -p 2223 "$USER_NAME@127.0.0.1" &
    SSH_PID=$!

    wait "$SSH_PID"
    RC=$?
    echo "[toolbox] $(date -u '+%Y-%m-%d %H:%M:%S')Z tunnel closed (rc=$RC), reconnecting"

    kill $STUN_PID 2>/dev/null
    wait $STUN_PID 2>/dev/null

    sleep $((4 + RANDOM % 6))
done
