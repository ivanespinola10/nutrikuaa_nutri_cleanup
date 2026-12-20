"""Serve the private web build on loopback with the hosting policy enforced."""
import json
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

hosting = json.loads(Path("firebase.json").read_text())["hosting"]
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
    ThreadingHTTPServer(("127.0.0.1", 8080), Handler).serve_forever()
