"""Exercise the official Nacre 4 Web archive through its normal keyboard and mouse controls."""
import argparse
import hashlib
import io
import json
import re
import subprocess
import time
import unicodedata
from pathlib import Path
from urllib.request import urlopen

from PIL import Image, ImageOps
from playwright.sync_api import sync_playwright


PACK_SHA = "c47efeecf6c7f4fb2b29e57de46203011487403d857a246970dbc9c0f0037770"
PUBLIC_URL = "https://darknigthmare.github.io/The-Descents/"
WIDTH, HEIGHT = 720, 450
REGIONS = {
    "menu": (0.03, 0.277, 0.33, 0.403),
    "briefing": (0.223, 0.274, 0.66, 0.359),
    "roof": (0.024, 0.073, 0.354, 0.12),
    "bearing": (0.431, 0.0125, 0.569, 0.061),
    "scope": (0.39, 0.892, 0.61, 0.944),
}


def read_label(frame, name):
    w, h = frame.size
    bounds = tuple(round(fraction * length) for fraction, length in zip(REGIONS[name], (w, h, w, h)))
    crop = ImageOps.autocontrast(frame.crop(bounds).convert("L"))
    crop = ImageOps.invert(crop.resize((crop.width * 5, crop.height * 5), Image.Resampling.LANCZOS))
    buffer = io.BytesIO()
    crop.save(buffer, format="PNG")
    result = subprocess.run(["tesseract", "stdin", "stdout", "--psm", "7", "-l", "eng"],
                            input=buffer.getvalue(), capture_output=True, check=True)
    words = unicodedata.normalize("NFKD", result.stdout.decode()).encode("ascii", "ignore").decode()
    return " ".join(words.upper().split())


def matches(stage, labels):
    if stage == "01-menu":
        return "DESCEN" in labels["menu"]
    if stage == "02-briefing":
        return "NOUVELLE" in labels["briefing"] and "INTERVENTION" in labels["briefing"]
    heading = re.search(r"\b317\s*[^\w\s]?\s*(?:NO|N0)\b", labels["bearing"])
    binoculars = "VISER" in labels["scope"] and "REP" in labels["scope"]
    if stage == "04-jumelles":
        return bool(heading and binoculars)
    return "POSTE" in labels["roof"] and "COM" in labels["roof"] and not (heading or binoculars)


def wait_for_screen(page, output, stage, report):
    keys = {"01-menu": ("menu",), "02-briefing": ("briefing",)}.get(stage, ("roof", "bearing", "scope"))
    last_labels = {}
    deadline = time.monotonic() + 95
    while time.monotonic() < deadline:
        page.wait_for_timeout(900)
        data = page.screenshot(timeout=60000)
        (output / (stage + ".png")).write_bytes(data)
        with Image.open(io.BytesIO(data)) as frame:
            last_labels = {name: read_label(frame, name) for name in keys}
        if matches(stage, last_labels):
            report["etapes"][stage] = last_labels
            print(stage, last_labels, flush=True)
            return
    raise RuntimeError(f"{stage} non reconnu à l’écran : {last_labels}")


def check(directory, output):
    output.mkdir(parents=True, exist_ok=True)
    with (directory / "index.pck").open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    if digest != PACK_SHA:
        raise ValueError(f"Le PCK ne correspond pas à la publication Nacre 4 : {digest}")
    report = {"pck_sha256": digest, "resolution": [WIDTH, HEIGHT], "etapes": {}, "erreurs": [], "console": []}
    flags = ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--enable-webgl",
             "--disable-dev-shm-usage", "--disable-gpu-watchdog", "--autoplay-policy=no-user-gesture-required"]
    try:
        report["url"] = PUBLIC_URL
        report["ressources_http"] = {}
        for file in sorted(directory.glob("index.*")):
            with file.open("rb") as local, urlopen(PUBLIC_URL + file.name, timeout=90) as response:
                expected = hashlib.file_digest(local, "sha256").hexdigest()
                actual = hashlib.file_digest(response, "sha256").hexdigest()
                report["ressources_http"][file.name] = actual
                if actual != expected:
                    raise ValueError(f"{file.name} : le site et l’archive diffèrent")
        with urlopen(PUBLIC_URL, timeout=60) as entry:
            if hashlib.file_digest(entry, "sha256").hexdigest() != report["ressources_http"]["index.html"]:
                raise ValueError("La page d’entrée publique diffère de l’export vérifié.")
        with sync_playwright() as playwright, playwright.chromium.launch(args=flags) as browser:
            report["chromium"] = browser.version
            page = browser.new_page(viewport={"width": WIDTH, "height": HEIGHT}, device_scale_factor=1)
            page.on("pageerror", lambda e: report["erreurs"].append(str(e)))
            page.on("crash", lambda *_: report["erreurs"].append("Processus de rendu interrompu"))

            def log(message):
                report["console"].append([message.type, message.text[:400]])
                if message.type == "error" or "SCRIPT ERROR:" in message.text:
                    report["erreurs"].append(message.text)

            page.on("console", log)
            page.on("response", lambda r: report["erreurs"].append(f"HTTP {r.status} {r.url}")
                    if r.status >= 400 else None)
            page.goto(PUBLIC_URL, wait_until="domcontentloaded", timeout=90000)
            page.locator("#status").wait_for(state="hidden", timeout=180000)
            page.wait_for_timeout(1600)
            page.keyboard.press("Escape")
            wait_for_screen(page, output, "01-menu", report)
            page.keyboard.press("Enter")
            wait_for_screen(page, output, "02-briefing", report)
            page.mouse.click(round(WIDTH * 177 / 480), round(HEIGHT * 195 / 300))
            page.wait_for_timeout(3500)
            page.keyboard.press("e")
            wait_for_screen(page, output, "03-toit", report)
            page.keyboard.press("b")
            wait_for_screen(page, output, "04-jumelles", report)
            page.keyboard.press("Escape")
            wait_for_screen(page, output, "05-retour-toit", report)
            if report["erreurs"]:
                raise RuntimeError(str(report["erreurs"]))
            report["resultat"] = "réussi"
    except Exception as error:
        report["resultat"] = "échec"
        report["diagnostic"] = repr(error)
        raise
    finally:
        (output / "navigation.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    check(args.web, args.output)
