"""Makes the quiet background sounds for rain and for Sunny Beach (seamless 20 s loops).

    python3 tools/make_weather_sounds.py        (needs ffmpeg)

Only filtered noise: soft steady rain, and slow small waves. No thunder, no gulls, nothing sudden.
"""
import math, os, random, struct, subprocess, tempfile, wave

RATE, SECONDS, FADE = 44100, 20, 2
OUT = os.path.join(os.path.dirname(__file__), "..", "FigureWorlds.swiftpm", "Resources", "Sounds")


def noise(seed, low_hz, high_hz, n):
    """White noise with the lows under low_hz and the highs over high_hz softened away."""
    r = random.Random(seed)
    a, b = 1 - math.exp(-2 * math.pi * high_hz / RATE), 1 - math.exp(-2 * math.pi * low_hz / RATE)
    x1 = x2 = lo = 0.0
    out = []
    for _ in range(n):
        x1 += (r.uniform(-1, 1) - x1) * a
        x2 += (x1 - x2) * a
        lo += (x2 - lo) * b
        out.append(x2 - lo)
    return out


def loop(x):
    """Blends the extra end into the start, so the loop has no seam."""
    n, f = RATE * SECONDS, RATE * FADE
    out = x[:n]
    for i in range(f):
        k = i / f
        out[i] = x[i] * math.sqrt(k) + x[n + i] * math.sqrt(1 - k)
    return out


def save(name, x, rms_db):
    rms = math.sqrt(sum(v * v for v in x) / len(x))
    g = 10 ** (rms_db / 20) / rms
    peak = max(abs(v) for v in x) * g
    assert peak < 0.9, peak
    with tempfile.TemporaryDirectory() as d:
        wav = os.path.join(d, "a.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(b"".join(struct.pack("<h", int(v * g * 32767)) for v in x))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "aac", "-b:a", "96k",
                        os.path.join(OUT, name)], check=True)
    print(name, "rms", rms_db, "dB, peak %.2f" % peak)


n = RATE * (SECONDS + FADE)

# Rain: a soft even hush, with a slightly brighter patter that comes and goes a little.
hush, patter = noise(1, 250, 1500, n), noise(2, 1200, 4200, n)
rain = [h + 0.35 * p * (1 + 0.25 * math.sin(2 * math.pi * i / RATE / 10)) for i, (h, p) in enumerate(zip(hush, patter))]

# The sea: two slow waves over a low murmur. Whole waves fit in the loop.
deep, foam = noise(3, 60, 420, n), noise(4, 300, 1800, n)
sea = []
for i in range(n):
    t = i / RATE
    a = 0.5 - 0.5 * math.cos(2 * math.pi * t / 10)
    b = 0.5 - 0.5 * math.cos(2 * math.pi * t / (20 / 3) + 1.3)
    sea.append(deep[i] * (0.8 + 0.6 * a) + foam[i] * (0.05 + 0.5 * a ** 2 + 0.2 * b ** 2))

save("amb_rain.m4a", loop(rain), -39)
save("amb_beach.m4a", loop(sea), -37)
