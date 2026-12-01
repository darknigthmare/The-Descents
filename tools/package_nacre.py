"""Build the three downloadable Nacre archives from a checkout and two Godot exports."""
import argparse
import json
from hashlib import file_digest
from pathlib import Path
import subprocess
from zipfile import ZIP_DEFLATED, ZipFile

DIRECTORY = "The-Tower-Descent/"
WEB_FILES = (
    "index.html", "index.js", "index.wasm", "index.pck", "index.png", "index.icon.png",
    "index.apple-touch-icon.png", "index.audio.worklet.js", "index.audio.position.worklet.js",
)
LICENSES = {
    "LICENCES-GODOT.txt": "GODOT_LICENSES.txt",
    "OpenSans-Licence.txt": "OPEN_SANS_LICENSE.txt",
    "OpenSans-Notice.txt": "OPEN_SANS_NOTICE.txt",
}


def checksum(path):
    with path.open("rb") as stream:
        return file_digest(stream, "sha256").hexdigest()


def write_archive(dest, items):
    if len({name.casefold() for name, _ in items}) != len(items):
        raise ValueError(f"Duplicate filenames in {dest.name}")
    with ZipFile(dest, "w", ZIP_DEFLATED, compresslevel=5) as archive:
        for name, path in sorted(items):
            archive.write(path, DIRECTORY + name)
    with ZipFile(dest) as archive:
        for name, path in items:
            with archive.open(DIRECTORY + name) as stream:
                if file_digest(stream, "sha256").hexdigest() != checksum(path):
                    raise ValueError(f"Archive verification failed for {name}")


def build(repo, exports, output):
    marker = json.loads((repo / ".publication/nacre-release.json").read_text())
    edition = int(marker["tag"].removeprefix("nacre-"))
    prefix = f"The-Tower-Descent-Nacre-{edition}"
    output.mkdir(parents=True, exist_ok=True)
    guide = [("LIRE-MOI.md", repo / "docs/Nacre/JOUER.md")]
    legal = [("Licences/" + name, repo / "dist" / source) for name, source in LICENSES.items()]
    legal.append(("Licences/Prologue-Voix.txt", repo / "prototype/assets/audio/PROLOGUE-VOIX.txt"))
    launchers = repo / "tools/nacre-launchers"
    windows = [
        ("TheTowerDescent.exe", exports / "windows/TheTowerDescent.exe"),
        ("Lancer-Compatibilite.cmd", launchers / "Lancer-Compatibilite.cmd"),
    ]
    web = [(name, exports / "web" / name) for name in WEB_FILES]
    web.extend((name, launchers / name) for name in ("Lancer-Web.py", "Lancer-Web.cmd"))
    tracked = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "prototype", "docs/A16", "docs/Nacre"], cwd=repo
    ).decode().split("\0")
    sources = [(name, repo / name) for name in tracked if name]
    paths = []
    for name, members in (
        ("Windows-x64", guide + legal + windows),
        ("Web", guide + legal + web),
        ("Sources-Godot", guide + legal + sources),
    ):
        dest = output / f"{prefix}-{name}.zip"
        write_archive(dest, members)
        paths.append(dest)
    sums = output / "SHA256SUMS.txt"
    sums.write_text("".join(f"{checksum(p)}  {p.name}\n" for p in paths), encoding="ascii")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exports", type=Path, help="Directory containing web/ and windows/")
    parser.add_argument("output", type=Path)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    build(args.repo.resolve(), args.exports, args.output)
