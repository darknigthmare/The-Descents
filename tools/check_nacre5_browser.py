"""Verify the published Web files and play the Nacre tsunami briefing in Chromium."""
import argparse
import hashlib
import io
import json
import os
import time
from pathlib import Path
from urllib.error import URLError
from urllib.request import Request, urlopen

from PIL import Image
from playwright.sync_api import sync_playwright

from check_nacre4_browser import HEIGHT, PUBLIC_URL, REGIONS, WIDTH, read_label, wait_for_screen


# The in-game French subtitles sit just above the bottom letterbox bar.
REGIONS["prologue"] = (0.147, 0.801, 0.853, 0.844)


def sha256(stream):
    return hashlib.file_digest(stream, "sha256").hexdigest()


def verify_site(directory, url, report, wait_seconds):
    expected = {}
    for file in directory.glob("index.*"):
        with file.open("rb") as stream:
            expected[file.name] = sha256(stream)
    if not {"index.html", "index.js", "index.pck", "index.wasm"} <= expected.keys():
        raise ValueError("Export Web incomplet")
    expected[""] = expected["index.html"]
    report["pck_sha256"] = expected["index.pck"]
    deadline = time.monotonic() + wait_seconds
    # The PCK changes with the game even when the engine and loader are identical.
    # Compare every other file and the actual landing URL once the pack is ready.
    order = ["index.pck", *sorted(expected.keys() - {"index.pck"})]
    while True:
        try:
            for name in order:
                request = Request(url + name, headers={"Cache-Control": "no-cache"})
                with urlopen(request, timeout=75) as response:
                    if sha256(response) != expected[name]:
                        raise ValueError(f"{name or '/'} diffère de l’archive publiée")
            report["ressources_http"] = expected
            return
        except (URLError, TimeoutError, ValueError) as error:
            if time.monotonic() >= deadline:
                raise
            print(f"Propagation Pages en cours ({error})", flush=True)
            time.sleep(min(15, max(0, deadline - time.monotonic())))


def wait_for_radio(page, output, stage, report, phrases):
    deadline = time.monotonic() + 150
    last = ""
    while time.monotonic() < deadline:
        data = page.screenshot(timeout=60000)
        with Image.open(io.BytesIO(data)) as frame:
            last = read_label(frame, "prologue")
        if any(all(word in last for word in words) for words in phrases):
            (output / f"{stage}.png").write_bytes(data)
            report["etapes"][stage] = last
            print(stage, last, flush=True)
            return
        (output / f"{stage}.png").write_bytes(data)
        page.wait_for_timeout(200)
    raise RuntimeError(f"{stage} non reconnu dans la transmission française : {last}")


def play(url, output, report):
    flags = ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
             "--enable-webgl", "--disable-dev-shm-usage", "--disable-gpu-watchdog",
             "--autoplay-policy=no-user-gesture-required"]
    with sync_playwright() as playwright, playwright.chromium.launch(
        args=flags, executable_path=os.environ.get("PLAYWRIGHT_CHROMIUM_EXECUTABLE")
    ) as browser:
        report["chromium"] = browser.version
        page = browser.new_page(viewport={"width": WIDTH, "height": HEIGHT}, device_scale_factor=1)
        page.on("pageerror", lambda error: report["erreurs"].append(str(error)))
        page.on("crash", lambda *_: report["erreurs"].append("Processus de rendu interrompu"))

        def log(message):
            report["console"].append([message.type, message.text[:400]])
            if message.type == "error" or "SCRIPT ERROR:" in message.text:
                report["erreurs"].append(message.text)

        page.on("console", log)
        page.on("response", lambda r: report["erreurs"].append(f"HTTP {r.status} {r.url}")
                if r.status >= 400 else None)
        page.goto(url, wait_until="domcontentloaded", timeout=90000)
        page.locator("#status").wait_for(state="hidden", timeout=180000)
        page.wait_for_timeout(1600)
        page.keyboard.press("Escape")
        wait_for_screen(page, output, "01-menu", report)
        page.keyboard.press("Enter")
        wait_for_screen(page, output, "02-briefing", report)
        page.mouse.click(round(WIDTH * 177 / 480), round(HEIGHT * 195 / 300))
        wait_for_radio(page, output, "03-base", report, [("TYPHON", "NACRE"), ("EQUIPAGES", "BASE")])
        wait_for_radio(page, output, "04-alerte-tsunami", report, [("TSUNAMI", "VAGUE")])
        page.keyboard.press("e")
        wait_for_screen(page, output, "05-toit", report)
        if report["erreurs"]:
            raise RuntimeError(str(report["erreurs"]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("web", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--url", default=PUBLIC_URL)
    parser.add_argument("--propagation-timeout", type=int, default=480)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    url = args.url.rstrip("/") + "/"
    report = {"url": url, "resolution": [WIDTH, HEIGHT], "etapes": {}, "erreurs": [], "console": []}
    try:
        verify_site(args.web, url, report, args.propagation_timeout)
        play(url, args.output, report)
        report["resultat"] = "réussi"
    except Exception as error:
        report["resultat"] = "échec"
        report["diagnostic"] = repr(error)
        raise
    finally:
        (args.output / "navigation.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
