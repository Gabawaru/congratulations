#!/usr/bin/env python3
"""Real sound effects (made with ElevenLabs from a line of text each) in the place of the synthesised ones.

make_real_sounds.py <folder of the recordings: name.mp3> [names...]
Writes game/assets/sons/<name>.wav or .ogg (32 kHz, mono) under the name, as loud as and about as long as the sound
make_night_sounds.py, make_night_airs.py and make_town_sounds.py make under it: the game needs no change, and running
those three again gives the synthesised ones back. A one-shot is cut to its first event; the end of a loop runs into
its beginning."""
import subprocess, sys
from pathlib import Path
import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "game/assets/sons"
# One-shots: the most they last (seconds), 1 when only the first event is kept (a second knock, a second step...), and
# where they start in the recording when it is not at the first sound.
ONCE = {
    "pas_eau_1": (0.6, 1), "pas_eau_2": (0.6, 1), "pas_eau_3": (0.6, 1), "pas_lourd": (0.4, 1),
    "pas_metal": (0.4, 1), "pas_moquette": (0.25, 1), "porte_bloquee": (0.7, 0), "coup_porte": (0.8, 1),
    "roulette_tic": (0.08, 1), "ville_carte": (0.16, 1), "ville_cliquet": (0.22, 1),
    "ville_vide": (0.16, 1), "ville_klaxon": (0.6, 1), "ville_klaxon_grave": (0.8, 1), 
    "ville_photo": (0.6, 0), "ville_portiere": (0.55, 1), "ville_peinture": (0.5, 0), "ville_impulsion": (0.5, 1),
    "ville_spray": (0.6, 1), "attrape": (1.8, 0), "flash": (0.9, 0), "repere": (1.7, 0), "roulette_gain": (1.8, 0),
    "ville_argent": (1.1, 0, 0.68), "ville_choc": (1.5, 0), "ville_confettis": (1.5, 0), "ville_journal": (0.9, 0),
    "ville_plouf": (1.7, 0), "ville_verre": (1.2, 0), "ville_ronfle": (1.45, 0), "ville_sonnette": (1.6, 0),
    "ville_sifflet": (0.8, 1), "ville_touche": (0.75, 0), "ascenseur": (3.6, 0), "roulette_jackpot": (3.4, 0),
    "ville_avion": (4.8, 0), "ville_bravo": (3.6, 0), "ville_tonnerre": (4.4, 0),
}
# Loops: which part of the recording goes on and on, when it is not all of it (seconds).
PART = {"ville_pneus": (0.1, 2.95), "air_neons": (0.1, 15.2)}
LOOPS = ["ville_moteur", "ville_moteur_elec", "ville_pneus", "ville_pluie", "ville_sirene", "ville_grelots"]
AIRS = ["air_backroom", "air_eau", "air_jeux", "air_neons", "air_pizzeria", "air_souffle", "air_vent", "ville_air_jour", "ville_air_nuit"]


def read(path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def write(name: str, x: np.ndarray) -> Path:
    path = next(p for p in (OUT / f"{name}.wav", OUT / f"{name}.ogg") if p.exists())
    how = ["-c:a", "pcm_s16le"] if path.suffix == ".wav" else ["-c:a", "libvorbis", "-q:a", "3"]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", *how, str(path)],
                   input=x.astype(np.float32).tobytes(), check=True)
    return path


def level(x: np.ndarray, window=0.05) -> np.ndarray:
    n = max(1, int(window * RATE))
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same") + 1e-12)


# What the ear makes of it: low notes count for less (A-weighting).
def heard(x: np.ndarray) -> np.ndarray:
    f = np.fft.rfftfreq(len(x), 1 / RATE) ** 2
    gain = 12194.0 ** 2 * f ** 2 / ((f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194.0 ** 2)) * 1.2589
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))


# As loud as the old one: its loudest tenth of a second, or the whole of it for what goes on and on (`top`: no peak
# above this).
def as_loud(x: np.ndarray, old: np.ndarray, whole: bool, top=0.92) -> np.ndarray:
    loud = (lambda s: np.sqrt((s ** 2).mean())) if whole else (lambda s: level(s, min(0.1, len(s) / RATE)).max())
    x = x * loud(heard(old)) / max(loud(heard(x)), 1e-9)
    over = np.abs(x) > top * 0.7
    if np.abs(x).max() > top:  # round the peaks off instead of cutting them
        knee = top * 0.7
        x = np.where(over, np.sign(x) * (knee + (top - knee) * np.tanh((np.abs(x) - knee) / (top - knee))), x)
    return x


def once(x: np.ndarray, most: float, alone: bool, begin=0.0) -> np.ndarray:
    x = x[int(begin * RATE):]
    env = level(x, 0.006)
    start = max(0, int(np.argmax(env > env.max() * 0.08)) - int(0.004 * RATE))
    end = len(x) - int(np.argmax((env > env.max() * 0.004)[::-1]))
    if alone:  # to where it has died away, or where another event starts
        slow = level(x, 0.03)
        top = start + int(np.argmax(slow[start:start + int(max(most, 0.12) * RATE)]))
        quiet = slow[top] * 0.02
        for i in range(top, end):
            if slow[i] < quiet:
                end = i
                break
    end = min(end, start + int(most * RATE), len(x))
    x = x[start:end].copy()
    n = min(int(0.002 * RATE), len(x) // 4)
    x[:n] *= np.linspace(0, 1, n)
    n = min(int(max(0.02, 0.22 * len(x) / RATE) * RATE), len(x) // 2)
    x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    return x


def loop(x: np.ndarray, part=None, fade=0.4) -> np.ndarray:
    a, b = part or (0.05, len(x) / RATE - 0.05)
    x = x[int(a * RATE):int(b * RATE)]
    n = int(fade * RATE)
    k = np.linspace(0, np.pi / 2, n)
    head, body, tail = x[:n], x[n:-n], x[-n:]
    return np.concatenate([tail * np.cos(k) + head * np.sin(k), body])


def main() -> None:
    src = Path(sys.argv[1])
    for name in sys.argv[2:] or [*ONCE, *LOOPS, *AIRS]:
        if not (src / f"{name}.mp3").exists():
            print("no recording of", name)
            continue
        old = read(next(p for p in (OUT / f"{name}.wav", OUT / f"{name}.ogg") if p.exists()))
        x = read(src / f"{name}.mp3")
        x = as_loud(once(x, *ONCE[name]) if name in ONCE else loop(x, PART.get(name)), old, name not in ONCE, 0.45 if name in AIRS else 0.92)
        path = write(name, x)
        print(f"{path.name:24} {len(old) / RATE:6.2f} s -> {len(x) / RATE:6.2f} s, peak {np.abs(x).max():.2f}")


if __name__ == "__main__":
    main()
