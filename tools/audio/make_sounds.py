"""Writes the ten original sound effects. Only the Python standard library is used: no samples, no recordings.

    python3 tools/audio/make_sounds.py [output folder]

Every file is 16-bit mono WAV at 44.1 kHz and comes out byte for byte the same on every run.
"""
import array
import csv
import hashlib
import math
import os
import random
import sys
import wave

RATE = 44100
TAU = math.tau
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


class Track:
    def __init__(self, seconds, seed):
        self.data = [0.0] * int(seconds * RATE)
        self.rng = random.Random(seed)

    def tone(self, start, seconds, pitch, level, decay, overtones=((1, 1.0),), attack=0.003, bend=1.0, wobble=0.0):
        """A struck or blown note. `bend` is the pitch ratio reached at the end."""
        first, count = int(start * RATE), int(seconds * RATE)
        phase = 0.0
        for n in range(min(count, len(self.data) - first)):
            t = n / RATE
            now = pitch * bend ** (t / seconds) * (1 + wobble * math.sin(TAU * 7 * t))
            phase += now / RATE
            shape = min(1.0, t / attack) * math.exp(-decay * t) * min(1.0, (seconds - t) / 0.01)
            self.data[first + n] += level * shape * sum(amount * math.sin(TAU * phase * ratio) * math.exp(-decay * 0.35 * (ratio - 1) * t) for ratio, amount in overtones)

    def noise(self, start, seconds, level, decay, center, width=0.7, sweep=1.0, swell=0.0):
        """Filtered noise: clicks, air and dust. `sweep` moves the filter, `swell` makes it rise first."""
        first, count = int(start * RATE), int(seconds * RATE)
        low = band = 0.0
        for n in range(min(count, len(self.data) - first)):
            t = n / RATE
            u = t / seconds
            f = 2 * math.sin(math.pi * min(0.22, center * sweep ** u / RATE))
            high = self.rng.uniform(-1, 1) - low - width * band
            band += f * high
            low += f * band
            shape = math.sin(math.pi * u) ** swell if swell else min(1.0, t / 0.001) * math.exp(-decay * t)
            self.data[first + n] += level * shape * min(1.0, (seconds - t) / 0.005) * band

    def save(self, path, peak):
        mean = sum(self.data) / len(self.data)
        top = max(abs(x - mean) for x in self.data)
        edge = int(0.002 * RATE)
        out = array.array("h")
        for n, x in enumerate(self.data):
            fade = min(1.0, n / edge, (len(self.data) - 1 - n) / edge)
            out.append(int(round((x - mean) / top * peak * fade * 32767)))
        if sys.byteorder == "big":
            out.byteswap()
        with wave.open(path, "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(out.tobytes())
        return out


BELL = ((1, 1.0), (2.76, 0.45), (5.4, 0.2))
WOOD = ((1, 1.0), (3.9, 0.3), (9.2, 0.08))
REED = ((1, 1.0), (2, 0.5), (3, 0.33), (4, 0.2), (5, 0.12))


def ratchet(s):
    for index, at in enumerate((0.0, 0.055, 0.11)):
        s.noise(at, 0.03, 1.0, 180, 3600)
        s.tone(at, 0.05, 1900 + index * 160, 0.45, 90, BELL, 0.0005)


def connect(s):
    s.noise(0, 0.03, 1.0, 160, 2600)
    s.tone(0, 0.16, 190, 0.9, 26, WOOD, 0.001, 0.7)
    s.noise(0.05, 0.02, 0.8, 220, 4200)
    s.tone(0.05, 0.3, 1244, 0.5, 13, BELL, 0.001)


def cell(s):
    s.tone(0, 0.2, 784, 1.0, 24, WOOD, 0.001)
    s.tone(0.0, 0.2, 1568, 0.25, 30, ((1, 1.0),), 0.001)


def lost(s):
    s.tone(0, 0.22, 466, 1.0, 9, REED, 0.006, 0.94)
    s.tone(0.17, 0.36, 311, 1.0, 7, REED, 0.006, 0.82)
    s.noise(0.17, 0.08, 0.4, 50, 900)


def impact(s):
    s.tone(0, 0.24, 170, 1.0, 14, ((1, 1.0), (2, 0.25)), 0.001, 0.32)
    s.noise(0, 0.12, 0.9, 42, 1500, 0.9, 0.4)


def travel(s):
    s.noise(0, 1.1, 0.8, 0, 500, 0.35, 5.0, 1.4)
    s.tone(0, 1.1, 196, 0.35, 0.6, ((1, 1.0), (2, 0.4)), 0.25, 2.2, 0.01)
    for index in range(6):
        s.noise(0.12 + index * 0.15, 0.03, 0.35, 150, 2400 + index * 260)


def arrive(s):
    for index, pitch in enumerate((523.25, 698.46, 880.0, 1174.66)):
        s.tone(index * 0.095, 0.95 - index * 0.095, pitch, 0.7, 5.5, BELL, 0.002)
    s.noise(0, 0.05, 0.6, 90, 1400)


def coin(s):
    for index, pitch in enumerate((2093.0, 2489.0, 2349.3)):
        s.tone(index * 0.045, 0.24, pitch, 0.7 - index * 0.12, 20, BELL, 0.0008)
    s.noise(0, 0.012, 0.4, 300, 6000)


def warning(s):
    for at in (0.0, 0.3):
        s.tone(at, 0.24, 392, 0.8, 3, REED, 0.012)
        s.tone(at, 0.24, 415.3, 0.5, 3, REED, 0.012)


def recovery(s):
    for index, pitch in enumerate((293.66, 440.0, 587.33)):
        s.tone(index * 0.16, 0.24 if index < 2 else 0.62, pitch, 0.9, 4, REED, 0.01)
    s.noise(0, 0.5, 0.35, 0, 800, 0.5, 4.0, 1.0)


# name: (recipe, seconds, peak level)
SOUNDS = {
    "ratchet": (ratchet, 0.2, 0.5),
    "connect": (connect, 0.38, 0.7),
    "cell": (cell, 0.2, 0.5),
    "lost": (lost, 0.55, 0.65),
    "impact": (impact, 0.26, 0.75),
    "travel": (travel, 1.1, 0.6),
    "arrive": (arrive, 1.0, 0.7),
    "coin": (coin, 0.34, 0.45),
    "warning": (warning, 0.58, 0.65),
    "recovery": (recovery, 0.98, 0.7),
}


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "art", "exports", "audio")
    os.makedirs(folder, exist_ok=True)
    rows = []
    for index, (name, (recipe, seconds, peak)) in enumerate(SOUNDS.items()):
        track = Track(seconds, 7100 + index)
        recipe(track)
        path = os.path.join(folder, name + ".wav")
        data = track.save(path, peak)
        top = max(abs(x) for x in data)
        rms = math.sqrt(sum(x * x for x in data) / len(data)) / 32768
        crossings = sum(1 for a, b in zip(data, data[1:]) if (a < 0) != (b < 0)) / 2 / seconds
        if top >= 32767 or data[0] != 0 or data[-1] != 0 or rms < 0.01:
            raise SystemExit(f"{name} is clipped, clicks at the edge or is silent")
        with open(path, "rb") as file:
            digest = hashlib.sha256(file.read()).hexdigest()
        rows.append([name + ".wav", round(len(data) / RATE, 3), round(20 * math.log10(top / 32768), 1), round(20 * math.log10(rms), 1), round(crossings), digest])
    with open(os.path.join(folder, "report.csv"), "w", newline="", encoding="utf-8") as out:
        writer = csv.writer(out)
        writer.writerow(["file", "seconds", "peak_db", "rms_db", "zero_crossings_hz", "sha256"])
        writer.writerows(rows)
    for row in rows:
        print(*row[:5])


main()
