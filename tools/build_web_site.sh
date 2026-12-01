#!/usr/bin/env bash
# Produce a self-contained Godot WebGL 2 build from the checked-out game.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
out="$(realpath -m "${1:?Indiquer un dossier de sortie pour le site}")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export XDG_DATA_HOME="$work/data"
export TOWER_SOURCE_ROOT="$repo"
cd "$work"
editor="Godot_v4.7.2-stable_linux.x86_64"
curl --silent --show-error --fail --location --retry 3 --output godot.zip "https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/${editor}.zip"
echo "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  godot.zip" | sha256sum --check -
unzip -q godot.zip
chmod +x "$editor"
GODOT_EDITOR="$work/$editor"
python3 "$repo/tools/fetch_export_templates.py" --web-only
python3 - <<'PY'
import hashlib, json, os
from pathlib import Path
pins = json.loads((Path(os.environ["TOWER_SOURCE_ROOT"])/"docs/EXPORT_TEMPLATE_PROVENANCE.json").read_text())
templates = Path(os.environ["XDG_DATA_HOME"])/"godot/export_templates/4.7.2.stable"
for entry in pins["files"]:
    if entry["name"] == "windows_release_x86_64.exe":
        continue
    with (templates/entry["name"]).open("rb") as source:
        digest = hashlib.sha256()
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    if digest.hexdigest() != entry["sha256"]:
        raise SystemExit(f"Empreinte incorrecte pour {entry['name']}")
PY

cd "$repo"
mkdir -p "$out" "$work/pack-smoke"
"$GODOT_EDITOR" --headless --path prototype --editor --import 2>&1 | tee "$work/import.log"
"$GODOT_EDITOR" --headless --path prototype --export-release Web "$out/index.html" 2>&1 | tee "$work/export.log"
cd "$work/pack-smoke"
"$GODOT_EDITOR" --headless --fixed-fps 60 --main-pack "$out/index.pck" --script "$repo/prototype/tests/test_exported_pack.gd" 2>&1 | tee "$work/pack.log"
if grep -E '(^|[[:space:]])(SCRIPT )?ERROR:' "$work"/{import,export,pack}.log; then exit 1; fi
grep -q 'PASS exported pack:' "$work/pack.log"
cp "$repo/docs/GODOT_LICENSES.txt" "$out/GODOT_LICENSES.txt"
cp "$repo/prototype/assets/fonts/LICENSE.txt" "$out/OPEN_SANS_LICENSE.txt"
cp "$repo/prototype/assets/fonts/NOTICE.txt" "$out/OPEN_SANS_NOTICE.txt"
python3 - "$out" <<'PY'
import json, re, sys
from pathlib import Path
root = Path(sys.argv[1])
html = (root/"index.html").read_text()
config = json.loads(re.search(r"^const GODOT_CONFIG = (.+);$", html, re.M)[1])
assert "const GODOT_THREADS_ENABLED = false;" in html
assert config["executable"] == "index"
for name, size in config["fileSizes"].items():
    assert size > 0 and (root/name).stat().st_size == size, name
assert (root/"index.wasm").open("rb").read(4) == b"\0asm"
assert (root/"index.pck").open("rb").read(4) == b"GDPC"
PY
