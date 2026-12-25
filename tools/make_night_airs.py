#!/usr/bin/env python3
"""What each place of Nuit Blanche sounds like, computed: python tools/make_night_airs.py
Writes game/assets/sons/air_*.ogg, 24 s loops whose end runs into their beginning, and three short
tunes (someone found, brought back, or lost). Needs ffmpeg. See make_night_sounds.py for the rest."""
import pathlib
import subprocess

import numpy as np

RATE = 32000
LONG = 24  # seconds: every wave below makes a whole number of turns in it
N = RATE * LONG
OUT = pathlib.Path(__file__).resolve().parent.parent / "game" / "assets" / "sons"
rng = np.random.default_rng(11)
T = np.arange(N) / RATE
FREQ = np.fft.rfftfreq(N, 1 / RATE)


def noise(lo, hi, fall=0.0):
    """Noise between lo and hi Hz, `fall` dB less per octave."""
    f = np.maximum(FREQ, 1)
    shape = 1 / (1 + (lo / f) ** 4) / (1 + (f / hi) ** 4) * (f / lo) ** (-fall / 6.02)
    x = np.fft.irfft(shape * np.exp(2j * np.pi * rng.random(len(FREQ))), N)
    return x / x.std()


def wave(hz, phase=None):
    """A pure note, its height rounded so that it loops."""
    return np.sin(2 * np.pi * round(hz * LONG) / LONG * T + (rng.random() * 6.28 if phase is None else phase))


def swell(slow, fast, depth):
    """Something that comes and goes, between `slow` and `fast` turns per loop."""
    x = sum(np.sin(2 * np.pi * k * T / LONG + rng.random() * 6.28) / k ** 0.5 for k in range(slow, fast + 1))
    x = (x - x.min()) / (x.max() - x.min())
    return 1 - depth + depth * x


def put(*events):
    """Events (second, samples), wrapped around the end of the loop."""
    out = np.zeros(N)
    for start, x in events:
        np.add.at(out, (int(start * RATE) + np.arange(len(x))) % N, x)
    return out


def room(x, seconds, bright=3000.0, dry=0.3):
    """x heard in a big empty room: its echoes die in `seconds`."""
    n = min(N, int(seconds * RATE))
    tail = rng.standard_normal(n) * np.exp(-6.9 * np.arange(n) / n)
    tail[: int(0.012 * RATE)] = 0
    h = np.fft.rfft(tail / np.sqrt((tail ** 2).sum()), N) / (1 + (FREQ / bright) ** 2)
    return dry * x + np.fft.irfft(np.fft.rfft(x) * h, N)


def strike(modes, seconds):
    """Something hard that is hit: [(Hz, strength, how fast it dies)]."""
    x = np.arange(int(seconds * RATE)) / RATE
    y = sum(a * np.sin(2 * np.pi * f * x) * np.exp(-d * x) for f, a, d in modes)
    y[: 60] *= np.linspace(0, 1, 60)
    return y


def drip(hz):
    x = np.arange(int(0.09 * RATE)) / RATE
    return np.sin(2 * np.pi * np.cumsum(hz * (1 + 9 * x)) / RATE) * np.exp(-x * 45) * np.minimum(1, x / 0.002)


def chime(hz, seconds=2.4, strength=1.0):
    """A tooth of a music box."""
    return strength * strike([(hz, 1.0, 2.6), (hz * 2.0, 0.28, 4.5), (hz * 5.4, 0.16, 14), (hz * 8.9, 0.05, 30)], seconds)


def note(steps, base=880.0):
    return base * 2 ** (steps / 12)


def save(name, x, level, loop=True):
    """level: average strength in dB."""
    x = x / np.sqrt((x ** 2).mean()) * 10 ** (level / 20)
    x = np.tanh(x * 1.1) / 1.1
    path = OUT / f"{name}.ogg"
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", str(path)],
                   input=x.astype("<f4").tobytes(), check=True)
    back = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32)
    seam = abs(float(back[0] - back[-1])) / (np.abs(np.diff(back)).max() + 1e-9)
    print(f"{path.name}: {len(back) / RATE:.3f} s, {path.stat().st_size // 1024} KB, peak {np.abs(back).max():.2f}" + (f", seam {seam:.2f} of the biggest step" if loop else ""))
    assert not loop or (len(back) == N and seam < 1.0), "the loop does not close"


def main():
    # Level 0: tubes that hum, each a little out of tune with the next, and one that sizzles.
    hum = sum(wave(120 * k + d, None) * a for k, a in [(1, 1), (2, 0.8), (3, 0.3), (4, 0.35), (6, 0.14), (8, 0.08), (10, 0.05)] for d in (0, 0.125, -0.21))
    sizzle = noise(2600, 7500) * np.maximum(0, wave(120, 0)) ** 3 * swell(3, 40, 0.8)
    tick = [(s, strike([(2100, 0.6, 90), (3300, 0.4, 120)], 0.08)) for s in (5.1, 5.22, 5.61, 17.4, 17.47)]
    save("air_neons", hum * swell(1, 4, 0.2) + sizzle * 0.35 + noise(35, 110, 3) * 0.7 + room(put(*tick), 1.2, 4000) * 2.0, -24)

    # The pools: water that laps, drops far away, a pump.
    lap = noise(260, 1300, 4) * swell(5, 16, 1.0) ** 2 + 0.5 * noise(500, 2600, 4) * swell(9, 26, 1.0) ** 3
    drops = put(*[(s, drip(h)) for s, h in ((1.2, 950), (4.4, 1350), (4.75, 1150), (9.3, 820), (12.9, 1500), (16.1, 1020), (16.6, 1250), (21.7, 890))])
    save("air_eau", room(lap, 2.6, 2200, 0.5) + room(drops, 4.0, 5000, 0.5) * 6 + (wave(50) + 0.5 * wave(100)) * 0.35 + noise(40, 160, 3) * 0.6, -26)

    # The car park: big fans, metal that settles somewhere, a leak.
    fans = noise(45, 420, 6) * swell(1, 5, 0.35) + 0.35 * wave(49) * swell(2, 6, 0.6) + 0.2 * wave(98) + 0.12 * wave(147)
    clank = strike([(212, 1, 5), (467, 0.8, 7), (893, 0.6, 9), (1430, 0.4, 13), (2210, 0.2, 20)], 1.2)
    leak = [(s, drip(h) * 0.7) for s, h in ((2.0, 700), (5.0, 710), (8.0, 690), (11.0, 705), (14.0, 700), (17.0, 695), (20.0, 705), (23.0, 700))]
    save("air_souffle", fans + room(put((6.4, clank), (6.72, clank * 0.4), (19.2, clank * 0.6)), 4.5, 1500, 0.05) * 1.6 + room(put(*leak), 3.5, 3500, 0.3) * 2.5, -24)

    # The school: wind in the corridors, a clock, wood that creaks.
    wind = sum(noise(f, f * 1.25, 0) * swell(1, 7, 1.0) ** 2 * g for f, g in ((190, 1), (310, 0.9), (460, 0.6), (690, 0.35)))
    clock = put(*[(s, strike([(1900 if s % 2 else 1650, 0.5, 130), (3100, 0.3, 160), (420, 0.4, 70)], 0.07)) for s in range(LONG)])

    def creak(seconds, slow, quick):
        x = np.arange(int(seconds * RATE)) / RATE
        turns = np.cumsum(slow + (quick - slow) * np.sin(np.pi * x / seconds) ** 2 + 5 * np.sin(2 * np.pi * 3.1 * x)) / RATE
        teeth = (np.diff(np.floor(turns), prepend=0) > 0).astype(float)
        body = strike([(540, 1, 60), (980, 0.8, 80), (1620, 0.5, 110)], 0.09)
        return np.convolve(teeth, body)[: len(x)] * np.sin(np.pi * x / seconds)
    save("air_vent", wind + room(clock, 1.6, 3500, 0.4) * 0.8 + room(put((7.3, creak(1.1, 22, 60)), (18.8, creak(0.7, 35, 80) * 0.7)), 1.8, 2500, 0.2) * 1.1, -26)

    # The playroom: air conditioning, and a music box that nobody wound up.
    tune = [(1.0, 0), (1.9, 3), (2.8, 7), (3.9, 10), (5.4, 8), (6.9, 7), (13.2, 0), (14.3, 3), (15.6, 2), (17.6, -5)]
    box = put(*[(s, chime(note(k, 659.3) * (1 - 0.006 * i / 9), 2.2)) for i, (s, k) in enumerate(tune)])
    save("air_jeux", noise(60, 700, 5) * swell(1, 3, 0.2) + 0.3 * wave(100) + 0.12 * wave(200) + room(box, 3.2, 1800, 0.05) * 1.5, -26)

    # The pizzeria: fridges, a servo now and then behind a wall, a machine that beeps far away.
    def servo(seconds, lo, hi):
        x = np.arange(int(seconds * RATE)) / RATE
        f = lo + (hi - lo) * np.clip(np.sin(np.pi * x / seconds) * 1.6, 0, 1)
        turn = 2 * np.pi * np.cumsum(f) / RATE
        return (np.sin(turn) + 0.5 * np.sin(2 * turn) + 0.33 * np.sin(3 * turn)) * np.clip(np.minimum(x, seconds - x) / 0.05, 0, 1)
    fridge = (wave(50) + 0.7 * wave(100) + 0.35 * wave(150) + 0.2 * wave(200)) * swell(2, 5, 0.4) + noise(70, 500, 5) * 0.8
    beeps = put(*[(s, strike([(h, 0.5, 9), (h * 2, 0.15, 14)], 0.3)) for s, h in ((3.0, 988), (3.2, 1319), (15.5, 784), (15.7, 988), (15.9, 1175))])
    moves = put((8.2, servo(0.8, 170, 260)), (9.1, servo(0.45, 210, 150)), (20.3, servo(1.1, 140, 230)))
    save("air_pizzeria", fridge + room(moves, 1.4, 900, 0.05) * 0.9 + room(beeps, 2.4, 1500, 0.03) * 0.8, -26)

    # The backroom: concrete, pipes that knock, water that seeps.
    knock = strike([(128, 1, 14), (301, 0.7, 18), (655, 0.4, 26), (1240, 0.2, 40)], 0.5)
    pipes = put(*[(s, knock * g) for s, g in ((4.0, 1), (4.35, 0.6), (4.7, 0.8), (13.8, 0.5), (22.0, 0.9), (22.3, 0.4))])
    seep = put(*[(s, drip(h)) for s, h in ((2.6, 620), (8.9, 760), (11.4, 680), (18.2, 720))])
    save("air_backroom", noise(30, 190, 5) * swell(1, 4, 0.4) + 0.3 * wave(100) + room(pipes, 2.8, 1200, 0.1) * 1.4 + room(seep, 3.0, 3500, 0.2) * 3, -25)

    # The three tunes, on the same music box.
    def tune_of(notes, seconds, base):
        x = np.zeros(int(seconds * RATE))
        for start, steps, strength in notes:
            y = chime(note(steps, base), min(2.4, seconds - start - 0.01), strength)
            i = int(start * RATE)
            x[i: i + len(y)] += y[: len(x) - i]
        return x * np.minimum(1, (seconds - np.arange(len(x)) / RATE) / 0.4)
    save("trouvee", tune_of([(0, 0, 0.8), (0.13, 4, 0.9), (0.26, 7, 1)], 1.8, 784), -20, False)
    save("sauvee", tune_of([(0, 0, 0.8), (0.12, 4, 0.8), (0.24, 7, 0.9), (0.36, 12, 1), (0.62, 9, 0.7), (0.78, 12, 0.9), (0.94, 16, 1), (0.94, 7, 0.6)], 3.0, 659.3), -19, False)
    save("perdue", tune_of([(0, 7, 0.9), (0.34, 3, 0.85), (0.72, 2, 0.8), (1.2, -1, 1), (1.2, -13, 0.7)], 3.0, 587.3), -20, False)


if __name__ == "__main__":
    main()
