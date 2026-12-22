"""The jump sound for the Quiet Moon: one long, soft "boing" that rises with the slow jump, and a
gentle low "tum" when he lands (up at 0.6 s, down at 1.95 s of the 2.4 s jump). Pure tones, no noise.
The same recipe as Figure Shelf's models/make_jump_sounds.py. Needs numpy and macOS afconvert.
    python3 tools/make_moon_sounds.py"""
import os, subprocess, tempfile, wave
import numpy as np
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "FigureWorlds.swiftpm", "Resources", "Sounds")
d = np.zeros(int(2.4 * SR))


def tone(at, secs, f, vol, attack, decay, second):
    n = int(secs * SR); u = np.arange(n) / n; ph = 2 * np.pi * np.cumsum(f(u)) / SR
    env = np.minimum(1, u * secs / attack) * np.exp(-decay * u) * np.minimum(1, (1 - u) * secs / .08)
    i = int(at * SR); n = min(n, len(d) - i); d[i:i + n] += (vol * env * (np.sin(ph) + second * np.sin(2 * ph)))[:n]


ease = lambda u: u * u * (3 - 2 * u)
tone(.56, 1.25, lambda u: 260 + 230 * ease(np.minimum(1, u * 1.4)), 1, .05, 2.0, .1)
tone(1.93, .4, lambda u: 160 - 35 * u, .7, .02, 4.0, .05)
d *= 10 ** (-16 / 20) / abs(d).max()
with tempfile.TemporaryDirectory() as t:
    w = os.path.join(t, "a.wav")
    with wave.open(w, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((d * 32767).astype("<i2").tobytes())
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", w, os.path.join(OUT, "sfx_jump_moon.m4a")], check=True)
