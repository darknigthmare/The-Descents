"""Sounds of the tools in hand and of the mountain, synthesised here.

    pip install numpy scipy
    python3 tools/build_sounds.py [hache vent ...]

Loops are closed on themselves by a crossfade. No recording is used.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy.signal import fftconvolve

from build_intro_audio import RATE, band, noise, ramp, rng, span

OUT = Path(__file__).resolve().parents[1] / "prototype/assets/audio/gestes"


def struck(partials, seconds, decay, spread=0.0):
    """Something solid that rings: partial frequencies, each dying faster than the last."""
    t = span(seconds)
    return sum(np.sin(2 * np.pi * f * (1 + rng.uniform(-spread, spread)) * t + rng.uniform(0, 6)) * np.exp(-t * decay * (1 + .5 * i)) / (1 + .6 * i)
               for i, f in enumerate(partials)) * np.minimum(1, t * 900)


def burst(low, high, seconds, decay):
    return band(noise(seconds), low, high) * np.exp(-span(seconds) * decay)


def at(x, *layers):
    """Adds (start, gain, sound) layers onto x."""
    for start, gain, y in layers:
        i = int(start * RATE)
        n = min(len(y), len(x) - i)
        x[i:i + n] += gain * y[:n]
    return x


def room(x, seconds, amount, tone=3000):
    tail = band(noise(seconds), 120, tone, 1) * np.exp(-6.2 * span(seconds) / seconds)
    return x + amount * fftconvolve(x, tail / np.sqrt((tail ** 2).sum()))[:len(x)]


def loop(x, over):
    """The end melts into the beginning: the last `over` seconds are folded back."""
    n = int(over * RATE)
    k = np.sqrt(np.linspace(0, 1, n))
    body = x[:-n].copy()
    body[:n] = body[:n] * k + x[-n:] * k[::-1]
    return body


def hache():
    x = at(np.zeros(int(.7 * RATE)), (0, 1.1, burst(1500, 6500, .1, 70)), (0, .9, struck([138, 236, 415, 690], .5, 17)), (0, .5, burst(90, 700, .4, 20)))
    for i in range(9):  # Splinters.
        at(x, (.03 + .30 * rng.random() ** 1.6, rng.uniform(.1, .4), burst(900, 5200, .05, 130)))
    return room(x, .5, .16)


def levier():
    t = span(.9)
    # Steel that sticks and slips, faster as it gives.
    rate = np.cumsum(ramp(t, [(0, 34), (.55, 95), (.7, 60), (.9, 40)])) / RATE
    grain = np.maximum(0, np.sin(2 * np.pi * rate)) ** 12 * (1 + .4 * noise(.9))
    groan = sum(band(grain, f * .94, f * 1.06) * g for f, g in ((410, 1), (890, .9), (1720, .6), (2900, .3))) * ramp(t, [(0, 0), (.08, 1), (.6, .8), (.75, 0), (.9, 0)])
    return room(at(groan / np.abs(groan).max() * .7, (.58, .9, struck([310, 742, 1390, 2480], .3, 14)), (.58, .6, burst(200, 2600, .15, 40))), .6, .2)


def coupe():
    x = at(np.zeros(int(1.2 * RATE)), (0, .8, burst(1200, 8000, .06, 90)), (0, 1, struck([620, 1910, 3170, 4720, 6900], .6, 12)), (.02, .8, struck([120, 205], .3, 22)))
    for i in range(11):  # The chain runs out and falls.
        at(x, (.12 + .07 * i + rng.uniform(0, .03), rng.uniform(.12, .34) * (1 - i / 16), struck([2100, 3480, 5230], .18, 30, .12)))
    return room(x, .6, .18)


def jet():
    x = band(noise(2.4), 700, 7500, 1) + .7 * band(noise(2.4), 90, 380)
    return loop(x * (1 + .16 * band(noise(2.4), None, 14) * 12), .4)


def sortie():
    t = span(.4)
    cloth = band(noise(.4), 500, 3600, 1) * ramp(t, [(0, 0), (.06, 1), (.2, .4), (.4, 0)])
    return at(.5 * cloth, (.13, .25, struck([1480, 2630, 4100], .2, 34)))


def torche():
    return at(np.zeros(int(.12 * RATE)), (0, .8, burst(1800, 7000, .05, 160)), (.035, 1, burst(1200, 5200, .05, 150)), (.035, .3, struck([840, 2200], .07, 80)))


def corde():
    x = band(noise(2.6), 450, 2600, 1)
    grain = 1 + .5 * np.sin(2 * np.pi * 23 * span(2.6)) * (.5 + .5 * np.sin(2 * np.pi * 3 * span(2.6)))
    return loop(x * grain, .4)


def vent():
    """Open wind over a ridge: gusts, and a whistle that wanders in pitch."""
    seconds = 15.0
    t = span(seconds)
    gust = .55 + .28 * np.sin(2 * np.pi * t / 6) + .17 * np.sin(2 * np.pi * t / 2.4 + 1)
    low, mid, hiss = band(noise(seconds), 60, 260), band(noise(seconds), 260, 900, 1), band(noise(seconds), 1500, 6500, 1)
    whistle = sum(band(noise(seconds), f, f * 1.05) * np.clip(np.sin(2 * np.pi * t / p + a), 0, 1) ** 2 for f, p, a in ((520, 4, 0), (610, 6, 2), (735, 12, 4)))
    return loop((1.4 * low + mid) * gust + .16 * hiss * gust ** 3 + 1.1 * whistle * gust ** 2, 3.0)


def cavite():
    """Air in a great void, and water falling far apart."""
    seconds = 19.0
    x = .55 * band(noise(seconds), 38, 150) + .10 * band(noise(seconds), 200, 620, 1)
    x = x / np.abs(x).max() * .30
    drops = np.zeros(len(x))
    for start in np.arange(.6, 17, 1.13):
        f, size = rng.uniform(780, 1900), rng.uniform(.04, .30)
        t = span(.16)
        at(drops, (start + rng.uniform(0, .8), size, np.sin(2 * np.pi * (f * t + f * 1.6 * t ** 2)) * np.exp(-t * 34) * np.minimum(1, t * 500)))
    return loop(x + room(drops, 2.6, .9, 5200), 3.0)


def station():
    seconds = 10.0
    t = span(seconds)
    hum = sum(np.sin(2 * np.pi * f * t) * g for f, g in ((50, .5), (100, 1), (150, .25), (200, .3), (300, .16)))
    duct = band(noise(seconds), 90, 480, 1) * (1 + .15 * np.sin(2 * np.pi * t / 4))
    return loop(.10 * hum + duct, 2.0)


def roue():
    """Four seconds, two turns: mass, bearings, and one tooth that knocks."""
    seconds = 5.0
    t = span(seconds)
    x = band(noise(seconds), 24, 95) * (1 + .5 * np.sin(np.pi * t)) * 2.2 + .5 * band(noise(seconds), 160, 520, 1) * (.6 + .4 * np.sin(np.pi * t + 1))
    x = x / np.abs(x).max() * .6 + .10 * np.sin(2 * np.pi * 33 * t)
    x = loop(x, 1.0)
    return room(at(x, *[(k + .4, .45 if k % 2 else .7, struck([96, 233, 512, 1130], .5, 13)) for k in range(4)]), 1.0, .2, 1400)


def ailes():
    """A colony in flight: leather, close, and calls at the edge of hearing."""
    x = np.zeros(int(3.6 * RATE))
    for start in rng.uniform(0, 3.45, 190):
        t = span(.07)
        at(x, (start, rng.uniform(.15, 1), band(noise(.07), rng.uniform(180, 420), rng.uniform(900, 2600), 1) * np.sin(np.pi * t / .07) ** 2))
    return loop(at(x, *_calls(3.6, 34, .28)), .5)


def _calls(seconds, count, gain):
    for start in rng.uniform(0, seconds - .1, count):
        t = span(rng.uniform(.02, .06))
        f = rng.uniform(5200, 8200)
        yield start, gain * rng.uniform(.3, 1), np.sin(2 * np.pi * (f * t - 14000 * t ** 2)) * np.sin(np.pi * t / t[-1]) ** 2


def colonie():
    x = .5 * band(noise(4.6), 900, 3800, 1) * (.4 + .6 * np.clip(band(noise(4.6), None, 5) * 40, 0, 1))
    return loop(at(x, *_calls(4.6, 16, .5)), .6)


def neige():
    x = np.zeros(int(.34 * RATE))
    for i in range(38):  # Crystals giving way one after the other.
        at(x, (.26 * rng.random() ** 1.3, rng.uniform(.2, .8), burst(700, 4200, .025, 190)))
    return at(x, (0, .6, burst(90, 420, .2, 26)))


def pierre():
    x = at(np.zeros(int(.4 * RATE)), (0, 1, burst(140, 1300, .16, 46)), (.045, .5, burst(500, 3200, .1, 60)))
    return room(at(x, *[(.05 + .2 * rng.random(), rng.uniform(.05, .2), burst(1500, 5200, .02, 210)) for _ in range(6)]), .6, .22)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for make in (hache, levier, coupe, jet, sortie, torche, corde, vent, cavite, station, roue, ailes, colonie, neige, pierre):
        if len(sys.argv) > 1 and make.__name__ not in sys.argv[1:]:
            continue
        x = make()
        x = x / np.abs(x).max() * .8
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-ar", "32000", "-c:a", "libvorbis", "-q:a", "3",
                        str(OUT / (make.__name__ + ".ogg"))], input=x.astype("<f4").tobytes(), check=True)
        print("%-8s %5.2f s  rms %.3f" % (make.__name__, len(x) / RATE, np.sqrt((x ** 2).mean())))
