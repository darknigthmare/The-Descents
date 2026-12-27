"""Mouth movements of the recorded lines, measured on the recordings themselves.

    godot --headless --path prototype --script tests/test_voix.gd -- /tmp/lines.json
    python3 tools/build_mouths.py /tmp/lines.json

Twelve times a second: how far the mouth opens (loudness) and how round it is
(a dull sound is an o or a u, a bright one an i or an s). Run it again after
tools/build_voices.py. Read by prototype/scripts/voix.gd.
"""
import json
import subprocess
import sys
import unicodedata
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "prototype"
RATE, STEP = 16000, 16000 // 12
PEOPLE = sorted(p.stem for p in (ROOT / "assets/models/personnes").glob("*.glb"))


def who(line):
    """The person seen saying it; `?` for someone without a face of their own."""
    name = unicodedata.normalize("NFD", line["who"].lower()).encode("ascii", "ignore").decode()
    if line["radio"] or not name or name.startswith("alex") or "loin" in name:
        return ""
    return next((p for p in PEOPLE if p in name.replace(",", " ").split()), "?")


def track(path):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, "<f4")
    x = np.pad(x, (0, -len(x) % STEP)).reshape(-1, STEP)
    loud = np.sqrt((x ** 2).mean(axis=1))
    power = np.abs(np.fft.rfft(x * np.hanning(STEP), axis=1)) ** 2
    hz = np.fft.rfftfreq(STEP, 1 / RATE)
    voice = (hz > 250) & (hz < 5000)
    bright = (power[:, voice] * hz[voice]).sum(axis=1) / np.maximum(power[:, voice].sum(axis=1), 1e-9)
    opened = np.clip(loud / np.percentile(loud, 92), 0, 1) ** 0.8
    opened[opened < 0.12] = 0
    spoken = bright[opened > 0]
    dull, sharp = np.percentile(spoken, [15, 75])
    rounded = np.clip((sharp - bright) / max(sharp - dull, 1), 0, 1) * (opened > 0)
    return "".join(f"{round(o * 15):x}{round(r * 15):x}" for o, r in zip(opened, rounded))


def main():
    rows = []
    for line in sorted(json.loads(Path(sys.argv[1]).read_text()), key=lambda l: l["file"]):
        if who(line):
            rows.append(f'\t"{line["file"][:-4]}": "{who(line)}|{track(ROOT / "assets/audio/voix" / line["file"])}",')
    (ROOT / "scripts/bouches.gd").write_text("extends RefCounted\n## Written by tools/build_mouths.py: who is seen saying each recorded line, then opening and roundness, twelve times a second.\nconst LINES := {\n" + "\n".join(rows) + "\n}\n")
    print(len(rows), "lines")


if __name__ == "__main__":
    main()
