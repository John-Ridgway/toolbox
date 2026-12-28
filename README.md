# toolbox

Remote-piloting toolkit for this Windows laptop. The host-side assistant
drives the laptop through an outbound-only, TLS-wrapped SSH tunnel: no
inbound ports, no firewall changes, no admin rights.

## Layout

The tunnel layer ships as a Docker image (`ghcr.io/john-ridgway/toolbox`)
so the laptop keeps a single neutral background container instead of a set
of service windows. The Windows-side scripts (the command relay and the
GUI drivers) stay on the host OS because they need the interactive desktop
session.

- `Dockerfile`, `entrypoint.sh`, `known_hosts` - the tunnel container.
- `install-container.ps1` - one-time container setup on the laptop.
- `relay.ps1` - command server (127.0.0.1:2222, interactive session).
  `-Bind <ip>` optional (default 127.0.0.1).
- `start-remote.bat` / `start-remote.ps1` - logon-time starter. Prefers the
  toolbox container; falls back to the legacy stunnel + tunnel pair.
- `install-task.ps1` - registers the per-user logon task (no admin).
- `tunnel.ps1`, `stunnel-portable.zip` - legacy tunnel path (fallback only).
- `shot.ps1`, `uia.ps1`, `click.ps1`, `type.ps1`, `launch-edge.ps1` -
  GUI drivers (screenshot, UIA tree, eased click, type, Edge CDP).
- `verify.ps1` - environment check. Run first; send the output back.
- `demo-filter.ps1` - demo harness.
- `laptop_cmd.py`, `cdp.py` - host-side helpers.
- `host/` - reference configs for the host side (stunnel server, funnel).

## One-time setup on the laptop

1. Copy this folder to `C:\source\devtools` (or keep it anywhere).
2. Make sure an ssh keypair exists and its public half is installed on the
   host: append `%USERPROFILE%\.ssh\id_ed25519.pub` to the host's
   `~/.ssh/authorized_keys`.
3. From this folder:
   `powershell -ExecutionPolicy Bypass -File install-container.ps1`
4. Run `start-remote.bat` once (or reboot) so the logon task starts
   everything.

Updates: `docker pull ghcr.io/john-ridgway/toolbox:latest` then
`docker restart toolbox`. The container also refreshes the scripts in the
mounted folder on every start, so the repo stays in sync automatically.

## How the tunnel reaches the host

The container dials the first reachable target, in order:

1. `10.0.0.83:443` - the host on the local network.
2. `100.91.37.64:443` - the host over the tailnet.
3. `snutz.tail21557b.ts.net:443` - the host from anywhere: Tailscale
   Funnel publishes the name on public DNS and relays TLS-terminated TCP
   to the host's sshd.

Each leg is wrapped in TLS by the container's stunnel client, so the
session looks like ordinary HTTPS egress on 443. Override the list with
the `TOOLBOX_TARGETS` env var (also `TOOLBOX_USER`, `TOOLBOX_PORT`,
`TOOLBOX_RELAY_TARGET`, `TOOLBOX_KEY`).

## Host side (reference)

- A stunnel server unwraps 443 to local sshd (`host/stunnel-server.conf`).
- `tailscale funnel --bg --tls-terminated-tcp=443 tcp://127.0.0.1:22`
  publishes sshd on the public tailnet name (TLS terminated at the edge,
  plaintext ssh handed to sshd).
- The relay is reached from the host on `127.0.0.1:2222`.

## Notes

- The container mounts the ssh key read-only at run time; nothing secret
  is baked into the image, so pulling it needs no login.
- If the tunnel container cannot bind host port 2222 (a stale ssh session
  still holds it), it retries automatically; killing the stale `ssh.exe`
  frees it immediately.
- The container reaches the Windows relay via `host.docker.internal`. If a
  Docker setup ever refuses that, start `relay.ps1 -Bind 0.0.0.0`.
- Non-interactive screenshots can come out black; the interactive drivers
  above are the reliable path.