# cdp.py - HOST-side minimal Chrome DevTools protocol client for the laptop Edge.
# Requires the laptop tunnel up (host 127.0.0.1:9222 -> laptop Edge CDP).
import json
import urllib.request

import websocket

BASE = "http://127.0.0.1:9222"


def targets():
    return json.load(urllib.request.urlopen(BASE + "/json/list", timeout=8))


def page_targets():
    return [t for t in targets() if t.get("type") == "page"]


class CDP:
    def __init__(self, ws_url=None):
        if ws_url is None:
            pages = page_targets()
            if not pages:
                raise RuntimeError("no page targets on 9222")
            ws_url = pages[0]["webSocketDebuggerUrl"]
        self.ws = websocket.create_connection(ws_url, timeout=60)
        self.mid = 0

    def send(self, method, params=None):
        self.mid += 1
        self.ws.send(json.dumps({"id": self.mid, "method": method, "params": params or {}}))
        while True:
            msg = json.loads(self.ws.recv())
            if msg.get("id") == self.mid:
                return msg

    def evaluate(self, expr, await_promise=True):
        r = self.send("Runtime.evaluate", {
            "expression": expr,
            "returnByValue": True,
            "awaitPromise": await_promise,
        })
        res = r.get("result", {})
        if "exceptionDetails" in res:
            return {"error": res["exceptionDetails"].get("text", "exception")}
        return {"value": res.get("result", {}).get("value")}

    def navigate(self, url):
        self.send("Page.navigate", {"url": url})

    def close(self):
        try:
            self.ws.close()
        except Exception:
            pass


if __name__ == "__main__":
    import sys
    c = CDP()
    print(json.dumps(c.evaluate(" ".join(sys.argv[1:]) or "location.href"), indent=1))
