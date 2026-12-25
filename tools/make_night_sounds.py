#!/usr/bin/env python3
"""The sounds of Nuit Blanche that none of the games had, computed: python tools/make_night_sounds.py
Writes game/assets/sons/*.wav (mono, 16 bits, 32 kHz). See game/catalog/sounds.json for their roles."""
import pathlib
import wave

import numpy as np

RATE = 32000
OUT = pathlib.Path(__file__).resolve().parent.parent / "game" / "assets" / "sons"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds):
    return rng.standard_normal(int(seconds * RATE))


def low(x, hz):
    """Two passes of a one-pole low pass."""
    a = 1 - np.exp(-2 * np.pi * hz / RATE)
    for _ in range(2):
        y, out = 0.0, np.empty_like(x)
        for i, v in enumerate(x):
            y += a * (v - y)
            out[i] = y
        x = out
    return x


def band(x, lo, hi):
    return low(x, hi) - low(x, lo)


def at(length, *parts):
    """Parts [start in seconds, samples] mixed in `length` seconds."""
    out = np.zeros(int(length * RATE))
    for start, x in parts:
        i = int(start * RATE)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n]
    return out


def save(name, x, peak=0.9, fade=0.01):
    x = x / max(1e-9, np.abs(x).max()) * peak
    n = int(fade * RATE)
    if n:
        x[-n:] *= np.linspace(1, 0, n)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{name}.wav {len(x) / RATE:.2f} s")


def tone(hz, seconds, decay, detune=0.0):
    x = t(seconds)
    return np.sin(2 * np.pi * hz * x + detune * np.sin(2 * np.pi * 5 * x)) * np.exp(-x * decay)


def thump(hz, seconds, decay, drop=0.6):
    """A blow: a low note that falls."""
    x = t(seconds)
    f = hz * (1 + drop * np.exp(-x * 30))
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-x * decay)


def main():
    click = band(noise(0.03), 1500, 7000) * np.exp(-t(0.03) * 220)
    save("lampe", at(0.09, (0, click), (0.035, click * 0.6)), 0.5)

    # The lamp dazzling someone: a snap, a burst of light, a whine that dies away.
    whine = np.sin(2 * np.pi * np.cumsum(5200 * np.exp(-t(0.7) * 2.2) + 500) / RATE) * np.exp(-t(0.7) * 5) * 0.25
    burst = band(noise(0.35), 700, 9000) * np.exp(-t(0.35) * 16)
    save("flash", at(0.75, (0, click * 2), (0.005, burst), (0.01, whine), (0, thump(110, 0.3, 14) * 0.5)), 0.8)

    # A fist on a door.
    wood = band(noise(0.25), 90, 900) * np.exp(-t(0.25) * 24)
    save("coup_porte", at(0.6, (0, thump(72, 0.5, 9)), (0, wood * 1.3), (0.012, tone(190, 0.3, 18) * 0.25)), 0.95)
    # A handle that turns and a door that does not.
    rattle = [(d, band(noise(0.05), 600, 5000) * np.exp(-t(0.05) * 90) * g) for d, g in [(0, 1), (0.07, 0.7), (0.19, 0.9), (0.25, 0.6)]]
    save("porte_bloquee", at(0.45, *rattle, (0.19, thump(95, 0.2, 22) * 0.35)), 0.7)

    # Something has seen you: a cluster of close notes that scrapes upward.
    x = t(1.5)
    sting = sum(np.sign(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.10 * x)) / RATE)) for f in (311, 330, 349, 466, 494))
    env = np.minimum(1, x / 0.02) * np.exp(-x * 2.6)
    save("repere", low(sting, 2600) * env + low(noise(1.5), 500) * env * 0.8, 0.8, 0.2)

    # A heart, for one second: two beats.
    save("coeur", at(0.95, (0, thump(52, 0.25, 16, 0.4)), (0.24, thump(46, 0.25, 18, 0.4) * 0.7)), 0.95)

    # Out of breath: in, then out.
    def breath(seconds, lo, hi):
        return band(noise(seconds), lo, hi) * np.sin(np.pi * t(seconds) / seconds) ** 1.5
    save("souffle", at(1.25, (0, breath(0.5, 900, 3800) * 0.7), (0.58, breath(0.62, 500, 2400))), 0.55)

    # Caught.
    save("attrape", at(1.6, (0, thump(48, 1.3, 3.2, 1.6)), (0, low(noise(0.9), 1400) * np.exp(-t(0.9) * 5)), (0.05, low(sting, 900)[: int(1.4 * RATE)] * env[: int(1.4 * RATE)] * 0.25)), 0.95, 0.2)

    # The lift: a motor that slows down, a stop, a bell.
    y = t(1.5)
    motor = np.sin(2 * np.pi * np.cumsum(74 - 26 * y) / RATE) * 0.5 + low(noise(1.5), 220) * 1.6
    motor *= np.minimum(1, y / 0.1) * np.clip((1.45 - y) / 0.4, 0, 1)
    bell = at(1.4, (0, tone(1318, 1.4, 3.2)), (0, 0.5 * tone(2637, 1.2, 5)), (0, 0.25 * tone(3951, 0.8, 8)))
    save("ascenseur", at(3.1, (0, motor), (1.4, thump(60, 0.3, 16) * 0.8), (1.62, bell * 0.55)), 0.7, 0.3)

    # The feet of the hunters.
    save("pas_lourd", at(0.32, (0, thump(64, 0.28, 17)), (0, band(noise(0.1), 200, 1800) * np.exp(-t(0.1) * 50) * 0.8)), 0.8)
    ring = at(0.25, (0, tone(820, 0.25, 26)), (0, tone(1370, 0.2, 34) * 0.7), (0, tone(2210, 0.15, 48) * 0.4))
    save("pas_metal", at(0.32, (0, thump(70, 0.25, 20)), (0, ring * 0.35), (0, click * 0.6)), 0.8)

    # Feet on carpet, then in water.
    save("pas_moquette", at(0.18, (0, thump(88, 0.14, 38, 0.3)), (0, low(noise(0.14), 900) * np.exp(-t(0.14) * 42) * 0.7)), 0.45)

    def bubble(hz):
        x = t(0.08)
        return np.sin(2 * np.pi * np.cumsum(hz * (1 + 26 * x)) / RATE) * np.exp(-x * 38)
    for k, (length, notes) in enumerate([(0.42, (430, 640, 520)), (0.36, (520, 380, 700)), (0.46, (350, 560, 460))]):
        splash = band(noise(length), 350, 4200) * np.minimum(t(length) / 0.03, 1) * np.exp(-t(length) * 11)
        save(f"pas_eau_{k + 1}", at(0.5, (0, splash), *[(0.05 + 0.08 * i, bubble(hz) * (0.36 - 0.09 * i)) for i, hz in enumerate(notes)]), 0.6)

    # The wheel of the Salon: a peg against the pointer, a prize, and the big one.
    tap = band(noise(0.05), 900, 5200) * np.exp(-t(0.05) * 130)
    save("roulette_tic", at(0.07, (0, tap), (0, tone(1650, 0.06, 90) * 0.35), (0, thump(310, 0.06, 70, 0.2) * 0.5)), 0.55)

    def chime(hz, seconds=0.9):
        return tone(hz, seconds, 5.5) + 0.45 * tone(hz * 2.0, seconds, 8) + 0.2 * tone(hz * 3.01, seconds, 13)
    save("roulette_gain", at(1.7, *[(0.11 * i, chime(hz)) for i, hz in enumerate((523.25, 659.25, 783.99, 1046.5))]), 0.7, 0.3)
    coins = [(0.75 + 0.055 * i, chime(1700 + 260 * (i * 7 % 5), 0.3) * 0.3) for i in range(22)]
    save("roulette_jackpot", at(2.9, *[(0.1 * i, chime(hz)) for i, hz in enumerate((523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0))], *coins), 0.75, 0.5)
    save("roulette_rien", at(0.8, (0, tone(392, 0.4, 6) * 0.8), (0.17, tone(330, 0.6, 5))), 0.5, 0.2)


if __name__ == "__main__":
    main()
