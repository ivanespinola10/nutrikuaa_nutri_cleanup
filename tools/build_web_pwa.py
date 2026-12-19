"""Build a content-addressed offline worker from the exact web release files."""
import hashlib
import json
from pathlib import Path
from urllib.parse import quote

ROOT = Path("build/web")
WORKER = "nutri_offline_worker.js"
REQUIRED = (
    "index.html", "flutter_bootstrap.js", "main.dart.js", "manifest.json",
    "nutri_pwa.js", "nutri_vault.js", "sqlite3.wasm", "sqlite3mc.wasm", "sqflite_sw.js",
    "assets/assets/data/nutrikuaa_foods.db",
    "assets/assets/data/food_db_manifest.json",
)

def main():
    for name in REQUIRED:
        if not (ROOT / name).is_file():
            raise SystemExit(f"Missing required offline asset: {name}")
    entries = {}
    for file in sorted(ROOT.rglob("*")):
        if not file.is_file() or file.name == WORKER or file.suffix == ".map":
            continue
        relative = file.relative_to(ROOT).as_posix()
        if relative == "flutter_service_worker.js" or any(part.startswith(".") for part in file.relative_to(ROOT).parts):
            continue
        entries[quote(relative, safe="/")] = hashlib.sha256(file.read_bytes()).hexdigest()
    template = Path("tools/nutri_offline_worker.template.js").read_text(encoding="utf-8")
    version = hashlib.sha256((template + json.dumps(entries, sort_keys=True)).encode()).hexdigest()
    worker = template.replace("__BUILD_ID__", version).replace("__ASSET_HASHES__", json.dumps(entries, sort_keys=True))
    (ROOT / WORKER).write_text(worker, encoding="utf-8")
    print(f"Offline build: {version[:12]}, {len(entries)} verified assets")

if __name__ == "__main__":
    main()
