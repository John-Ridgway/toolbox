# laptop_cmd.py - HOST-side helper. Talks to the laptop relay through the
# tunnel. Run on the LINUX HOST, not the laptop:
#   python3 laptop_cmd.py "Get-Date"
#   python3 laptop_cmd.py "powershell -File shot.ps1"   (paths relative to wherever the relay was started from)
# Requires the laptop tunnel to be up (tunnel.ps1 running on the laptop).
import base64
import json
import socket
import sys

def run(cmd: str, host: str = "127.0.0.1", port: int = 2222, timeout: int = 300) -> dict:
    s = socket.create_connection((host, port), timeout=timeout)
    try:
        payload = base64.b64encode(cmd.encode("utf-8")).decode("ascii")
        s.sendall((payload + "\n").encode("ascii"))
        data = b""
        while not data.endswith(b"\n"):
            chunk = s.recv(65536)
            if not chunk:
                break
            data += chunk
    finally:
        s.close()
    if not data.strip():
        return {"rc": -1, "out": "empty response (relay disconnected?)"}
    return json.loads(base64.b64decode(data.strip()).decode("utf-8"))

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print('usage: python3 laptop_cmd.py "<powershell command>"')
        sys.exit(2)
    r = run(" ".join(sys.argv[1:]))
    sys.stdout.write(r.get("out", ""))
    if r.get("out") and not r["out"].endswith("\n"):
        sys.stdout.write("\n")
    sys.exit(r.get("rc", 0))
