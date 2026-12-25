"""Spoken lines of the tower radio, the human threats, the refuge and the descent.

    godot --headless --path prototype --script tests/test_voix.gd -- /tmp/lines.json
    python3 tools/build_voices.py <folder with the Piper voices> /tmp/lines.json [part/parts]

One reading (fr_FR-siwis-medium) is recast into every person: pitch, throat
length, pace and liveliness are set per role, then the room or the radio.
Files are named after the text they say, see prototype/scripts/voix.gd.
Lines already recorded are kept; delete a file to record it again.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np

import build_intro_audio as studio

OUT = Path(__file__).resolve().parents[1] / "prototype/assets/audio/voix"
# First match wins: pace, pitch, throat length, liveliness.
ROLES = [
    ("^CANAL", (1.10, 0.72, 1.12, 0.45)),
    ("^BRAVO", (0.90, 0.60, 1.24, 1.20)),
    ("^HÉLIX", (0.92, 0.53, 1.19, 1.15)),
    ("^ANA RIOS", (0.96, 1.05, 0.98, 1.20)),
    ("^SAMUEL", (0.92, 0.64, 1.14, 1.25)),
    ("^NORA", (1.06, 0.97, 1.01, 1.10)),
    ("^LÉA", (0.98, 1.03, 0.99, 1.05)),
    ("^MINA", (0.93, 1.07, 0.98, 1.15)),
    ("^THÉO", (0.95, 0.67, 1.13, 1.20)),
    ("^SOFIA", (0.97, 0.95, 1.02, 1.05)),
    ("^JEANNE", (1.12, 0.89, 1.03, 0.95)),
    ("^MARC", (1.02, 0.60, 1.18, 1.10)),
    ("MAUD", (0.98, 0.90, 1.03, 1.05)),
    ("BASILE", (1.12, 0.53, 1.21, 0.95)),
    ("ANOUK", (0.97, 1.02, 0.99, 1.10)),
    ("BASTIEN", (0.93, 0.66, 1.14, 1.20)),
    ("ROSE", (0.96, 1.08, 0.97, 1.05)),
    ("ILAN", (0.95, 0.70, 1.12, 1.10)),
    ("ALINE", (1.06, 0.92, 1.02, 0.95)),
    ("SELIM", (1.00, 0.58, 1.18, 1.15)),
    ("ALMA|ENFANT", (0.94, 1.30, 0.87, 1.25)),
    ("SALOMÉ|DU 15", (1.02, 0.94, 1.02, 0.95)),
    ("MAËLLE", (0.95, 1.06, 0.98, 1.15)),
    ("INÈS", (0.94, 1.03, 1.00, 1.10)),
    ("NADIA", (0.92, 1.10, 0.97, 1.20)),
    ("LÉONIE", (1.14, 1.04, 0.99, 0.80)),
    ("ÉLISE", (1.04, 0.98, 1.01, 1.05)),
    ("BRUN|DU 5", (0.94, 0.86, 1.05, 0.90)),
    ("IRÈNE", (1.06, 0.83, 1.05, 1.10)),
    ("FARIDA", (1.02, 0.90, 1.03, 1.00)),
    ("SOREL", (1.06, 0.88, 1.03, 0.72)),
    ("VARGA", (0.96, 0.80, 1.07, 0.95)),
    ("MAGASINIER", (0.96, 0.57, 1.20, 1.15)),
    ("DÉBUSQUEUR", (1.10, 0.52, 1.22, 0.70)),
    ("CONTREMAÎTRE", (1.30, 0.55, 1.20, 0.60)),
    ("KESSLER", (1.00, 0.61, 1.17, 1.05)),
    ("KARL", (1.12, 0.55, 1.20, 0.80)),
    ("MALIK", (0.92, 0.58, 1.19, 1.10)),
    ("TOMAS", (0.94, 0.64, 1.16, 1.20)),
    ("SACHA", (0.93, 0.68, 1.14, 1.15)),
    ("RUBEN", (0.92, 0.62, 1.16, 1.20)),
    ("KARIM", (1.00, 0.59, 1.18, 0.95)),
    ("HUGO", (0.96, 0.69, 1.12, 1.05)),
    ("YANN", (1.05, 0.54, 1.21, 1.00)),
    ("YOUSSEF", (1.02, 0.56, 1.20, 1.05)),
    ("PAUL", (0.98, 0.63, 1.15, 1.10)),
    ("DENIS", (1.06, 0.66, 1.14, 1.05)),
    ("OPÉRATEUR", (0.96, 0.60, 1.17, 1.00)),
    ("FIDÈLE", (0.92, 0.65, 1.15, 1.25)),
    ("RÉMI", (0.95, 0.62, 1.16, 1.15)),
    ("", (0.96, 0.66, 1.14, 1.05)),
]
# Lines quoted in a narration: who is heard is in the sentence itself.
QUOTED = {"Une lampe": "ÉLISE", "C’est Alma": "ALMA", "c’est Varga": "VARGA", "Vos noms sont au registre. C": "VARGA"}


def role(line):
    who = next((name for start, name in QUOTED.items() if start in line["said"]), line["who"])
    return next(voice for names, voice in ROLES if re.search(names, who))


def readable(text):
    text = re.sub(r"(\d+) h (\d+)", r"\1 heures \2", text)
    text = re.sub(r" · (\d) / (\d)", r", \1 sur \2", text)
    text = re.sub(r"\bA(\d\d)\b", r"A \1", text)
    text = text.replace("AUBE-20", "Aube vingt").replace("NACRE-204", "Nacre deux cent quatre").replace("0 sur 3", "aucun sur 3")
    text = text.replace("SILLAGE", "Sillage").replace("’", "'").replace("“", "").replace("”", "")
    text = text.replace("mbre, sept, quai", "mbre. Sept. Quai").replace("c'est Varga", "c'est Vargâ").replace("Hespérie était", "Hespérie, était")
    return re.sub(r"^…\s*", "", text)


def main():
    folder, listing = sys.argv[1:3]
    part, parts = map(int, sys.argv[3].split("/")) if len(sys.argv) > 3 else (0, 1)
    OUT.mkdir(parents=True, exist_ok=True)
    lines = json.loads(Path(listing).read_text())
    for line in lines[part::parts]:
        target = OUT / line["file"]
        if target.exists():
            continue
        studio.CAST["line"] = (*role(line), "storm" if re.search("DÉGRADÉ|SATURÉE|ÉCHO|CANAL", line["who"]) else "radio" if line["radio"] else "room")
        x = studio.speak(folder, "line", readable(line["said"]), 30.0)
        x = x.mean(axis=0) if x.ndim == 2 else x
        x = x / np.abs(x).max() * 0.82
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(studio.RATE), "-ac", "1", "-i", "-",
                        "-ar", "32000", "-c:a", "libvorbis", "-q:a", "3", str(target)], input=x.astype("<f4").tobytes(), check=True)
        print(line["who"][:22], round(len(x) / studio.RATE, 1), "s", flush=True)


if __name__ == "__main__":
    main()
