"""Serve the private web build on loopback with the hosting policy enforced."""
import json
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

hosting = json.loads(Path("firebase.json").read_text(encoding="utf-8"))["hosting"]
headers = {item["key"]: item["value"] for rule in hosting["headers"]
           if rule["source"] == "**" for item in rule["headers"]}
policy = "Content-Security-Policy"
if policy not in headers:
    headers[policy] = headers.pop(policy + "-Report-Only")


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=hosting["public"], **kwargs)

    def end_headers(self):
        for name, value in headers.items():
            self.send_header(name, value)
        super().end_headers()


if __name__ == "__main__":
    import sys
    import webbrowser
    preview = "--preview" in sys.argv
    port = 18764 if '--premium' in sys.argv else (18763 if preview else 8080)
    with ThreadingHTTPServer(("127.0.0.1", port), Handler) as server:
        if preview:
            url = f"http://127.0.0.1:{port}/"
            print("Solo datos ficticios. Abre Chrome o Edge en", url, flush=True)
            webbrowser.open(url)
        server.serve_forever()
