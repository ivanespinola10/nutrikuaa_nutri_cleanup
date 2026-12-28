"""Serve the private web build on loopback with the hosting policy enforced."""
import json
import os
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

hosting = json.loads((Path(__file__).resolve().parent.parent / "firebase.json").read_text(encoding="utf-8"))["hosting"]
headers = {item["key"]: item["value"] for rule in hosting["headers"]
           if rule["source"] == "**" for item in rule["headers"]}
policy = "Content-Security-Policy"
if policy not in headers:
    headers[policy] = headers.pop(policy + "-Report-Only")


# The alternate local port and CSP exception are exclusive to Dodo QA.
if "--dodo-test" in sys.argv:
    package_web = os.environ.get("NUTRI_DODO_QA_WEB_ROOT")
    if package_web:
        web_root = Path(package_web).resolve()
        if not (web_root / "main.dart.js").is_file() or not (web_root / "nutri_offline_worker.js").is_file():
            raise SystemExit("Build Dodo TEST incompleto.")
        hosting["public"] = str(web_root)
    headers[policy] = headers[policy].replace(
        "connect-src 'self' blob: https://us-central1-nutrikuaa-nutri.cloudfunctions.net;",
        "connect-src 'self' blob: http://127.0.0.1:5001;",
    )


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=hosting["public"], **kwargs)

    def end_headers(self):
        for name, value in headers.items():
            self.send_header(name, value)
        super().end_headers()


if __name__ == "__main__":
    import webbrowser
    dodo_test = "--dodo-test" in sys.argv
    preview = "--preview" in sys.argv or dodo_test
    port = 18765 if dodo_test else (18764 if '--premium' in sys.argv else (18763 if preview else 8080))
    if "--live-pilot" in sys.argv:
        if len(sys.argv) != 2:
            raise SystemExit("Modo incompatible")
        preview, port = True, 18766
    with ThreadingHTTPServer(("127.0.0.1", port), Handler) as server:
        if preview:
            url = f"http://127.0.0.1:{port}/"
            print("Solo datos ficticios. Abre Chrome o Edge en", url, flush=True)
            webbrowser.open(url)
        server.serve_forever()
