#!/bin/bash
# stunnel-supervise.sh - keeps the TLS front (443 -> local sshd) running.
# stunnel 5.82 forks/exits in ways systemd's Type=simple mis-tracks under a
# user/system unit, so this loop is the supervised main process instead.
while true; do
    /usr/bin/stunnel /home/snutz/.hermes/stunnel/server.conf
    sleep 2
done
