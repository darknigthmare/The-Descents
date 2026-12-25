"""Score, effects and voices of the opening, mixed for its three sequences.

    pip install numpy scipy piper-tts pyworld
    python3 tools/build_intro_audio.py <folder with the Piper voices>

The folder holds fr_FR-siwis-medium (.onnx and .onnx.json). One clear reading is
recast into six people: pitch, throat length and pace change separately.
Everything else is synthesised here: no sampled music or recording is used.
Cue times follow nacre_prologue_director.gd and cinematic_director.gd.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt, sosfiltfilt

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "prototype/assets/audio"
rng = np.random.default_rng(271104)
NOTE = {n: i for i, n in enumerate("C C# D Eb E F F# G Ab A Bb B".split())}


def hz(name):
    return 440.0 * 2 ** ((NOTE[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


def span(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def band(x, low=None, high=None, order=2):
    if low and high:
        sos = butter(order, [low, high], "band", fs=RATE, output="sos")
    else:
        sos = butter(order, low or high, "high" if low else "low", fs=RATE, output="sos")
    return sosfilt(sos, x)


def noise(seconds):
    return rng.standard_normal(int(seconds * RATE))


def ramp(t, points):
    return np.interp(t, *zip(*points))


def saw(f, t, phase=0.0):
    return 2.0 * ((f * t + phase) % 1.0) - 1.0


class Mix:
    """A stereo bus. Every sound is placed by start time, level and position."""

    def __init__(self, seconds):
        self.seconds = seconds
        self.data = np.zeros((2, int(seconds * RATE)))

    def add(self, x, at=0.0, gain=1.0, pan=0.0):
        if x.ndim == 1:
            angle = (pan + 1.0) * np.pi / 4
            x = np.stack([x * np.cos(angle), x * np.sin(angle)]) * 1.2
        start = int(at * RATE)
        skip = max(0, -start)
        start = max(0, start)
        n = min(x.shape[1] - skip, self.data.shape[1] - start)
        if n > 0:
            self.data[:, start:start + n] += x[:, skip:skip + n] * gain

    def reverb(self, seconds, amount, tone=4200):
        t = span(seconds)
        tail = np.stack([band(noise(seconds), 140, tone, 1) for _ in range(2)]) * np.exp(-6.2 * t / seconds)
        tail /= np.sqrt((tail ** 2).sum(axis=1, keepdims=True))
        n = self.data.shape[1]
        self.data = self.data + amount * np.stack([fftconvolve(self.data[i], tail[i])[:n] for i in range(2)])
        return self


# Instruments -----------------------------------------------------------------

def strings(notes, seconds, attack=1.2, release=1.4, bright=1900):
    t = span(seconds)
    out = np.zeros((2, len(t)))
    for f in map(hz, notes):
        for k in range(7):
            drift = 1.0 + (k - 3) * 0.0021 + 0.0016 * np.sin(2 * np.pi * (4.7 + 0.21 * k) * t + k)
            v = saw(1.0, np.cumsum(f * drift) / RATE, rng.random())
            out[0] += v * (1 - k / 8)
            out[1] += v * (k + 1) / 8
    env = np.minimum(1, t / attack) * np.minimum(1, (seconds - t) / release)
    return np.stack([band(o, 70, bright) for o in out]) * env / (3.2 * len(notes) ** 0.6)


def staccato(f, seconds=0.26):
    t = span(seconds)
    x = sum(saw(f * (1 + d), t, rng.random()) for d in (-0.004, 0.0, 0.005)) / 3
    return band(x, 60, 1500) * np.exp(-t * 15) * np.minimum(1, t * 220)


def piano(f, seconds=4.5):
    t = span(seconds)
    x = sum(np.sin(2 * np.pi * f * n * np.sqrt(1 + 0.0004 * n * n) * t) * np.exp(-t * (0.8 + 0.55 * n)) / n ** 1.4
            for n in range(1, 9))
    return (x + 0.06 * band(noise(seconds), 300, 2600) * np.exp(-t * 60)) * np.minimum(1, t * 400)


def brass(notes, seconds=4.0):
    t = span(seconds)
    x = sum(saw(hz(n) * (1 + d), t, rng.random()) for n in notes for d in (-0.006, -0.002, 0.003, 0.007))
    dark, open_ = band(x, None, 240), band(x, None, 1500)
    swell = np.exp(-((t - 0.35) / 0.9) ** 2)
    return np.tanh((dark * 0.7 + open_ * swell * 0.8) / len(notes) * 0.8) * np.minimum(1, t * 14) * np.minimum(1, (seconds - t) / 1.6)


def drum(deep=52.0, seconds=1.8):
    t = span(seconds)
    body = np.sin(2 * np.pi * (deep * t + 5.5 * (1 - np.exp(-t * 26)))) * np.exp(-t * 3.7)
    return np.tanh(1.5 * body) + 0.35 * band(noise(seconds), 90, 900) * np.exp(-t * 24)


def boom(seconds=5.0):
    t = span(seconds)
    low = np.sin(2 * np.pi * (31 * t + 7 * (1 - np.exp(-t * 11)))) * np.exp(-t * 1.1)
    crack = band(noise(seconds), 45, 2400) * np.exp(-t * 5.5)
    return np.tanh(1.7 * low + 0.7 * crack)


def riser(seconds, top=5200):
    t = span(seconds) / seconds
    x = noise(seconds)
    low, mid, high = band(x, 120, 500), band(x, 500, 1600), band(x, 1600, top)
    return (low * (1 - t) + mid * t + high * t ** 3) * t ** 2.2 * 0.5


def sea(seconds, period=7.0):
    t = span(seconds)
    a, b = (band(noise(seconds), 90, 1100, 1), band(noise(seconds), 90, 1500, 1))
    return np.stack([a * (0.6 + 0.4 * np.sin(2 * np.pi * t / period)), b * (0.6 + 0.4 * np.sin(2 * np.pi * t / period + 1.1))]) * 0.5


def gale(seconds):
    t = span(seconds)
    gust = 0.55 + 0.3 * np.sin(2 * np.pi * t / 5.3) + 0.15 * np.sin(2 * np.pi * t / 1.9 + 1)
    low = np.stack([band(noise(seconds), 110, 420) for _ in range(2)])
    whistle = np.stack([band(noise(seconds), 640, 760) for _ in range(2)])
    return (low * gust + whistle * 0.4 * gust ** 3) * 0.8


def rain(seconds, muffled):
    return np.stack([band(noise(seconds), 500 if muffled else 1300, 2100 if muffled else 7500, 1) for _ in range(2)]) * 0.16


def rotor(seconds, rate=19.0):
    """Blade slap over turbine whine."""
    t = span(seconds)
    slap = np.maximum(0, np.sin(2 * np.pi * rate * t)) ** 5
    body = np.stack([band(noise(seconds), 45, 620) for _ in range(2)])
    whine = 0.018 * np.sin(2 * np.pi * 1130 * t + 0.6 * np.sin(2 * np.pi * 7 * t))
    return body * (0.3 + 1.1 * slap) + 0.5 * np.sin(2 * np.pi * rate * t) * (0.4 + 0.6 * slap) + whine


def ping(f=1240.0, seconds=1.2):
    t = span(seconds)
    return np.sin(2 * np.pi * f * t) * np.exp(-t * 6.5) * np.minimum(1, t * 300)


def click(low, high, seconds=0.12):
    t = span(seconds)
    return band(noise(seconds), low, high) * np.exp(-t * 55)


def fade(x, points):
    return x * ramp(np.arange(x.shape[-1]) / RATE, points)


# Voices ----------------------------------------------------------------------

CAST = {  # pace, pitch, throat length, liveliness of the intonation, treatment
    "veille": (0.96, 1.00, 1.00, 1.10, "radio"),
    "varga": (0.98, 0.80, 1.07, 0.95, "room"),
    "varga_radio": (0.96, 0.80, 1.07, 0.95, "radio"),
    "vigie": (0.86, 0.66, 1.13, 1.45, "storm"),
    "helix": (0.90, 0.53, 1.19, 1.15, "intercom"),
    "bravo": (0.86, 0.60, 1.24, 1.20, "radio"),
}
PROLOGUE_LINES = [
    (0.9, 5.3, "veille", "Le typhon est sur Nacre. Les rafales ont arraché l'antenne du port."),
    (6.1, 8.8, "varga", "Gardez les équipages à la base."),
    (9.6, 16.3, "veille", "Alerte tsunami ! La bouée du large confirme une vague, en direction de Nacre."),
    (17.7, 21.7, "vigie", "Ici la vigie... Une ligne blanche, plein sud !"),
    (22.5, 25.2, "vigie", "Elle passe la digue ! Le quai !"),
    (30.0, 36.4, "varga", "Alpha, harnais et trousses de secours. Bravo, prenez le second appareil."),
    (38.0, 43.4, "helix", "Alex, à bord ! Accrochez votre longe au rail, près de la porte."),
    (44.9, 49.5, "helix", "On a décollé. Je garde la côte sur ma gauche."),
    (50.0, 55.7, "varga_radio", "Une fois sur les toits, on sera seuls. Les pilotes devront repartir."),
    (57.1, 62.9, "helix", "Base, ici Hélix deux. On prend la passe sud. Prochain appel à la verticale."),
]
ARRIVAL_LINES = [
    (0.6, 7.0, "helix", "Nacre en vue. Le phare émerge au nord-ouest. La marina est inondée. Les deux tours sont toujours debout."),
    (7.2, 13.6, "varga_radio", "Alpha sur Aube, Bravo sur Hespérie. On vérifie chaque signal. Aucun étage n'est déclaré sûr."),
    (14.2, 20.2, "bravo", "Bravo posé. Nous voyons votre équipe de l'autre côté. On reste en contact."),
    (21.0, 27.8, "varga_radio", "Alex, le repère bleu à l'ouest engage le rappel vers le trente. Ana Rios vous attend au restaurant."),
]
_voice = []


def recast(x, rate, pitch, throat, life):
    """Another speaker from the same reading, without the slowed-tape effect."""
    import pyworld
    f0, times = pyworld.harvest(x.astype(np.float64), rate, f0_floor=90, f0_ceil=420)
    envelope = pyworld.cheaptrick(x.astype(np.float64), f0, times, rate)
    breath = pyworld.d4c(x.astype(np.float64), f0, times, rate)
    voiced = f0 > 0
    middle = np.exp(np.log(f0[voiced]).mean())
    f0[voiced] = middle * pitch * (f0[voiced] / middle) ** life
    bins = np.arange(envelope.shape[1])
    envelope = np.exp(np.stack([np.interp(bins * throat, bins, row) for row in np.log(envelope)]))
    breath = np.stack([np.interp(bins * throat, bins, row) for row in breath])
    return pyworld.synthesize(f0, envelope.copy(order="C"), breath.copy(order="C"), rate)


def speak(folder, role, text, room):
    from piper_tts import PiperVoice, SynthesisConfig
    pace, pitch, throat, life, treatment = CAST[role]
    if not _voice:
        _voice.append(PiperVoice.load(str(Path(folder) / "fr_FR-siwis-medium.onnx")))
    rate = _voice[0].config.sample_rate
    for _ in range(4):
        config = SynthesisConfig(length_scale=pace, noise_scale=0.667, noise_w_scale=0.8)
        x = np.concatenate([c.audio_float_array for c in _voice[0].synthesize(text, config)])
        loud = np.flatnonzero(np.abs(x) > 0.012 * np.abs(x).max() + 0.004)
        x = x[max(0, loud[0] - 450):loud[-1] + 1300]
        if len(x) / rate <= room:
            break
        pace *= 0.985 * room * rate / len(x)
    if pitch != 1.0:
        x = recast(x, rate, pitch, throat, life)
    x = resample_poly(x, RATE // 50, rate // 50)
    x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * 0.14
    # Broadcast chain: levelling, then the colour of the place or the link.
    level = np.sqrt(np.maximum(1e-6, sosfiltfilt(butter(1, 9, fs=RATE, output="sos"), x ** 2)))
    x = x * np.minimum(3.0, (0.14 / np.maximum(level, 0.03)) ** 0.45)
    if treatment == "room":
        x = band(x, 90) + 0.35 * band(x, 130, 320) + 0.25 * band(x, 3000, 7000)
        x = np.pad(x, (0, RATE // 2))
        bus = Mix(len(x) / RATE)
        bus.add(x)
        return bus.reverb(0.5, 0.16).data
    low, high, drive = {"radio": (320, 3300, 2.6), "storm": (420, 2800, 4.2), "intercom": (210, 3900, 2.9)}[treatment]
    x = np.tanh(drive * band(x, low, high, 3)) / drive ** 0.72 * 1.5
    x = np.pad(x, (int(0.05 * RATE), int(0.10 * RATE)))
    hiss = band(rng.standard_normal(len(x)), 600, 3400) * (0.011 if treatment != "storm" else 0.028)
    if treatment == "storm":
        t = np.arange(len(x)) / RATE
        x = x * (0.82 + 0.18 * np.sin(2 * np.pi * 6.1 * t + 2 * np.sin(2 * np.pi * 0.9 * t)))
    x = x + hiss
    x[:len(click(700, 3000))] += 0.10 * click(700, 3000)
    x[-len(click(700, 3000)):] += 0.12 * click(700, 3000)
    return band(x, 150)


def cast(folder, seconds, lines):
    bus = Mix(seconds)
    for at, until, role, text in lines:
        x = speak(folder, role, text, until - at - 0.16)
        bus.add(x, at, 1.25 if role == "varga" else 1.0)
        print("%-12s %5.2f  %4.2f s of %4.2f" % (role, at, x.shape[-1] / RATE, until - at))
    return bus


# Sequences -------------------------------------------------------------------

THEME = [("D3 A3 D4 F4", "D2"), ("Bb2 F3 D4 F4", "Bb1"), ("F3 A3 C4 F4", "F2"), ("C3 G3 C4 E4", "C2")]


def ostinato(bus, start, end, beat, roots, first, last):
    pattern = (1, 1, 1.5, 1, 1.2, 1, 1.5, 2)
    i, at = 0, start
    while at < end - 0.05:
        p = (at - start) / (end - start)
        f = hz(roots[int(p * len(roots)) % len(roots)])
        accent = 1.0 if i % 4 == 0 else 0.62
        bus.add(staccato(f * pattern[i % 8]), at, accent * (first + (last - first) * p), -0.35 if i % 2 else 0.35)
        i += 1
        at = start + i * beat


def boot():
    music, fx = Mix(15.0), Mix(15.0)
    for at, n, g in [(0.35, "D2", 0.55), (0.35, "D3", 0.35), (1.35, "A3", 0.30), (1.85, "F4", 0.24), (3.6, "Bb2", 0.42),
                     (4.1, "F4", 0.22), (4.6, "D4", 0.22), (5.6, "C3", 0.42), (6.1, "G4", 0.22), (6.6, "E4", 0.22)]:
        music.add(piano(hz(n)), at, g, 0.15 if hz(n) > 250 else -0.1)
    music.add(strings(["D3", "A3"], 5.4, 2.6, 1.4, 900), 0.4, 0.16)
    music.add(strings(["Bb2", "F3", "D4"], 3.4, 1.4, 1.2, 1300), 3.2, 0.24)
    music.add(strings(["C3", "G3", "E4"], 2.9, 1.2, 0.4, 1900), 5.4, 0.32)
    ostinato(music, 4.8, 8.0, 0.2, ["Bb1", "C2"], 0.10, 0.42)
    fx.add(riser(3.0), 5.0, 0.32)
    music.add(brass(["D1", "D2", "A2"], 5.0), 8.0, 0.55)
    fx.add(boom(5.0), 8.0, 0.55)
    music.add(strings(["D3", "A3", "D4", "F4", "A4"], 3.0, 0.12, 1.2, 3000), 8.0, 0.50)
    music.add(strings(["Bb2", "F3", "D4", "F4", "Bb4"], 2.4, 0.5, 1.0, 2600), 10.4, 0.42)
    music.add(strings(["A2", "E3", "A3", "D4"], 2.9, 0.6, 2.2, 1800), 12.1, 0.36)
    for at, n in [(10.5, "D5"), (11.2, "F5"), (12.1, "E5"), (12.9, "A4")]:
        music.add(piano(hz(n)), at, 0.17, 0.2)
    fx.add(fade(sea(15.0), [(0, 0), (3.6, 0.15), (5, 0.5), (13, 0.45), (15, 0.2)]), 0, 0.30)
    return music.reverb(3.4, 0.55).data + fx.reverb(2.0, 0.2).data


def prologue(folder):
    T = 68.0
    music, fx, bed = Mix(T), Mix(T), Mix(T)
    # The watch room: rain on the glass, a low drone and three isolated notes.
    bed.add(fade(rain(17.0, True), [(0, 0), (0.8, 1), (16.6, 1), (17, 0)]), 0, 0.75)
    bed.add(fade(gale(17.0), [(0, 1.0), (2.8, 0.9), (3.4, 0.30), (14.3, 0.32), (14.6, 1.0), (17, 0.9)]), 0, 0.36)
    music.add(strings(["D2", "A2"], 9.6, 2.5, 1.5, 500), 0, 0.34)
    for at, n in [(1.0, "D3"), (3.4, "F3"), (5.7, "E3"), (7.6, "Bb2")]:
        music.add(piano(hz(n)), at, 0.30)
    for at in (3.7, 5.4, 7.1, 8.8):
        fx.add(ping(), at, 0.035, 0.4)
    # The alert. The pulse stays under the bulletin and stops at the sea.
    fx.add(boom(3.0), 9.0, 0.28)
    music.add(brass(["D1", "D2", "Eb2"], 3.2), 9.0, 0.34)
    for i in range(8):
        fx.add(ping(880 if i % 2 else 1108, 0.5), 9.05 + i * 0.36, 0.07 if i < 4 else 0.03, 0.3)
    ostinato(music, 10.0, 17.0, 0.2, ["D2", "D2", "Bb1", "Eb2"], 0.14, 0.40)
    music.add(strings(["D3", "Eb3", "A3"], 7.6, 5.5, 0.3, 1500), 9.6, 0.30)
    fx.add(riser(2.6), 14.4, 0.30)
    # The withdrawn sea: almost no music, one rising body of water.
    t = span(12.0)
    roar = np.stack([band(noise(12.0), 28, 260), band(noise(12.0), 28, 260)]) * 1.9
    hiss = np.stack([band(noise(12.0), 300, 4200, 1) for _ in range(2)])
    swell = ramp(t, [(0, 0.03), (2.4, 0.14), (5.0, 0.62), (7.3, 1.25), (8.0, 1.1), (9.6, 0.42), (12.0, 0.14)])
    fx.add(np.tanh(roar * swell + hiss * swell ** 2 * 0.42), 17.0, 0.50)
    bed.add(fade(gale(12.0), [(0, 0.9), (5, 1.0), (9, 0.6), (12, 0.3)]), 17.0, 0.40)
    music.add(strings(["A4", "Bb4"], 5.2, 4.2, 0.2, 3200), 17.1, 0.17)
    fx.add(riser(2.4, 7000), 19.6, 0.42)
    fx.add(boom(5.0), 22.0, 0.55)
    music.add(brass(["C1", "C2", "G2", "C#2"], 4.4), 22.0, 0.62)
    music.add(strings(["C3", "C#3", "G3", "F#4"], 3.2, 0.1, 1.6, 3600), 22.0, 0.40)
    for at in (22.8, 23.5, 24.05, 24.45):
        music.add(drum(47), at, 0.55)
    fx.add(boom(6.0), 24.7, 0.80)
    for i in range(26):  # Quay timber and glass breaking up.
        fx.add(click(*((180, 900) if i % 3 else (1800, 7000)), 0.4), 24.65 + 2.4 * (i / 26) ** 1.5, 0.30 * (1 - i / 40), rng.uniform(-0.8, 0.8))
    music.add(piano(hz("D2"), 4.5), 26.6, 0.42)
    music.add(strings(["D3", "A3"], 3.4, 1.4, 1.3, 700), 26.3, 0.24)
    # Departure. A steady pulse, footsteps and buckles.
    bed.add(fade(rain(15.0, False), [(0, 0), (0.3, 0.7), (8, 0.8), (14.5, 0.5), (15, 0)]), 29.0, 0.42)
    bed.add(fade(gale(15.0), [(0, 0.35), (4, 0.5), (15, 0.7)]), 29.0, 0.30)
    for i in range(18):
        at = 29.0 + i * 0.8
        if at < 44:
            music.add(drum(50, 1.2), at, 0.30 + 0.012 * i)
            music.add(drum(74, 0.6), at + 0.6, 0.12 + 0.008 * i, 0.3)
    ostinato(music, 29.0, 44.0, 0.2, ["D2", "D2", "F2", "F2", "Bb1", "Bb1", "C2", "C2"], 0.26, 0.46)
    for start, notes in [(29.2, ["D3", "A3"]), (32.6, ["F3", "C4"]), (36.6, ["Bb2", "F3", "D4"]), (40.2, ["C3", "G3", "E4"])]:
        music.add(strings(notes, 4.4, 1.2, 1.0, 1500), start, 0.26)
    for at in (29.9, 30.5, 31.3, 32.0):
        fx.add(click(1500, 6500, 0.16), at, 0.26, -0.2)
        fx.add(click(2600, 9000, 0.10), at + 0.09, 0.18, -0.1)
    for i in range(11):
        fx.add(click(70, 520, 0.2), 33.2 + i * 0.37, 0.42, -0.3 + 0.05 * i)
    # The aircraft: outside, then through the cabin wall, then receding.
    blades = rotor(35.0)
    inside = np.stack([band(c, None, 330) for c in blades]) * 1.5
    g = np.arange(blades.shape[1]) / RATE + 33.0
    fx.add(blades * ramp(g, [(33, 0), (36.8, 0.16), (37.2, 0.62), (43, 0.80), (44, 0.95), (47, 0.95), (47.05, 0), (57.4, 0), (58.6, 0.85), (61, 0.8), (68, 0.26)]), 33.0, 0.34)
    fx.add(inside * ramp(g, [(33, 0), (46.95, 0), (47.05, 0.9), (57.0, 0.9), (58.4, 0), (68, 0)]), 33.0, 0.36)
    fx.add(band(noise(1.0), 160, 1500) * np.sin(np.pi * span(1.0)), 59.8, 0.10)
    fx.add(riser(1.8), 42.2, 0.30)
    # Take-off carries the whole theme for the first time.
    fx.add(boom(4.0), 44.0, 0.34)
    for i, (chord, root) in enumerate(THEME * 2):
        at = 44.0 + i * 3.0
        level = [0.42, 0.40, 0.30, 0.30, 0.40, 0.46, 0.44, 0.40][i]
        music.add(strings(chord.split(), 3.9, 0.35, 1.0, [2400, 2200, 1500, 1500, 2000, 2500, 2600, 2000][i]), at, level)
        music.add(strings([root], 3.6, 0.3, 0.7, 420), at, level * 0.9)
        if i != 2:
            music.add(drum(46), at, 0.42)
    ostinato(music, 44.0, 65.0, 0.2, ["D2", "Bb1", "F2", "C2"] * 2, 0.36, 0.30)
    for at, n, g_ in [(56, "A4", .3), (57.5, "D5", .3), (59, "F5", .32), (60.5, "E5", .3), (62, "D5", .3), (63.5, "C5", .26), (65, "A4", .24)]:
        music.add(strings([n], 1.9, 0.3, 0.6, 3000), at, g_ * 0.8, 0.0)
    music.add(strings(["D2", "A2", "D3"], 4.0, 1.0, 1.2, 900), 64.6, 0.34)
    voices = cast(folder, T, PROLOGUE_LINES)
    return desk(music.reverb(2.8, 0.42), fx.reverb(1.8, 0.14), bed, voices)


def arrival(folder):
    T = 28.0
    music, fx, bed = Mix(T), Mix(T), Mix(T)
    fx.add(fade(rotor(T), [(0, 0.35), (4, 0.9), (7, 0.55), (13, 0.75), (21, 0.42), (25, 0.24), (28, 0.10)]), 0, 0.26)
    bed.add(fade(gale(T), [(0, 0.4), (7, 0.9), (28, 0.8)]), 0, 0.32)
    for i, (chord, root) in enumerate(THEME):
        at = i * 7.0
        music.add(strings(chord.split(), 7.9, 1.1, 1.6, [1900, 1700, 1500, 1300][i]), at, [0.42, 0.34, 0.30, 0.30][i])
        music.add(strings([root], 7.4, 0.6, 1.2, 380), at, 0.36)
        music.add(drum(46), at, 0.40 - 0.05 * i)
    ostinato(music, 0.0, 20.8, 0.2, ["D2", "Bb1", "F2"], 0.30, 0.14)
    music.add(piano(hz("D3")), 24.6, 0.22)
    music.add(piano(hz("A3")), 25.4, 0.18)
    fx.add(boom(2.6), 13.3, 0.14)
    return desk(music.reverb(2.8, 0.42), fx.reverb(1.6, 0.12), bed, cast(folder, T, ARRIVAL_LINES))


def desk(music, fx, bed, voices):
    """Speech leads: the score gives way by 7 dB, effects by 4 dB."""
    follower = sosfiltfilt(butter(1, 2.2, fs=RATE, output="sos"), np.abs(voices.data).max(axis=0))
    speech = np.clip(follower / 0.035, 0, 1)
    return music.data * (1 - 0.55 * speech) + (fx.data + bed.data) * (1 - 0.38 * speech) + voices.data * 1.25


def master(x, name, edges=(0.02, 0.35)):
    n = x.shape[1]
    t = np.arange(n) / RATE
    x = np.stack([band(c, 26) for c in x]) * np.minimum(1, t / edges[0]) * np.minimum(1, (n / RATE - t) / edges[1])
    with tempfile.NamedTemporaryFile(suffix=".f32") as raw:
        (x / max(1e-9, np.abs(x).max()) * 0.8).T.astype("<f4").tofile(raw.name)
        source = ["-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", raw.name]
        report = subprocess.run(["ffmpeg", "-hide_banner", *source, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr
        loud = float(report.rsplit("I:", 1)[1].split()[0])
        chain = "volume=%.2fdB,alimiter=limit=0.84:attack=4:release=90:level=0" % (-16.5 - loud)
        subprocess.run(["ffmpeg", "-v", "error", "-y", *source, "-af", chain, "-c:a", "libvorbis", "-q:a", "4", str(OUT / name)], check=True)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    master(boot(), "nacre_ouverture.ogg", (0.02, 0.9))
    master(prologue(sys.argv[1]), "nacre_prologue_fr.ogg", (0.3, 0.12))
    master(arrival(sys.argv[1]), "nacre_arrivee_fr.ogg", (0.1, 0.6))
