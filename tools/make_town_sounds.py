#!/usr/bin/env python3
"""The sounds of Baie-Neon (story mode), computed: python tools/make_town_sounds.py
Writes game/assets/sons/ville_*.wav (mono, 16 bits, 32 kHz), and two .ogg (ffmpeg) for what goes on all the
time. See game/catalog/sounds.json for their roles and game/catalog/musics.json, "airs".
Those that loop end where they began: their length holds a whole number of periods."""
import subprocess

import numpy as np

import make_night_sounds as kit
from make_night_sounds import OUT, RATE, at, band, low, noise, save, t, thump, tone


def ring(x):  # a noise that joins up with itself
    n = RATE // 4
    y = x[:-n].copy()
    fade = np.linspace(0, 1, n)
    y[:n] = y[:n] * np.sqrt(fade) + x[-n:] * np.sqrt(1 - fade)
    return y


def saw(hz, seconds, soft=0.0):
    p = (t(seconds) * hz) % 1.0
    x = 2 * p - 1
    return low(x, soft) if soft else x


def more():
    # a plane goes over, and lands
    s = 3.4
    k = t(s)
    hum = low(noise(s), 420) * 1.6 + sum(np.sin(2 * np.pi * hz * (1 - 0.12 * k / s) * k) * a for hz, a in ((118, 0.12), (236, 0.07), (357, 0.05)))
    save("ville_avion", at(4.4, (0, hum * np.sin(np.pi * np.clip(k / s, 0, 1)) ** 1.6), (2.7, band(noise(0.5), 700, 4200) * np.exp(-t(0.5) * 9) * 0.35), (2.9, thump(70, 0.4, 9) * 0.3)), 0.7, 0.6)
    # hands that clap, a dozen people
    s = 3.2
    hands = np.zeros(int(s * RATE))
    for who in range(14):
        at_, pace, hz = kit.rng.uniform(0, 0.25), kit.rng.uniform(0.19, 0.29), kit.rng.uniform(900, 1900)
        while at_ < s - 0.08:
            i = int(at_ * RATE)
            clap = band(noise(0.04), hz * 0.6, hz * 2.2) * np.exp(-t(0.04) * 95)
            hands[i:i + len(clap)] += clap * kit.rng.uniform(0.5, 1.0)
            at_ += pace * kit.rng.uniform(0.9, 1.12)
    save("ville_bravo", hands * np.minimum(1, t(s) * 5) * np.minimum(1, (s - t(s)) * 0.9), 0.6, 0.2)
    # rain on the roofs (it loops), thunder, the bells of a sleigh
    drops = band(noise(2.25), 1400, 9000) * (0.7 + 0.3 * low(noise(2.25), 40) / 0.05)
    save("ville_pluie", ring(np.clip(drops, -1.2, 1.2) + low(noise(2.25), 300) * 0.7), 0.4, 0.0)
    save("ville_tonnerre", at(3.6, (0, band(noise(0.25), 200, 3500) * np.exp(-t(0.25) * 14)), (0.05, low(noise(3.4), 130) * np.exp(-t(3.4) * 1.3) * (1 + 0.6 * np.sin(2 * np.pi * 2.3 * t(3.4))) * 4)), 0.8, 0.8)
    bells = [(i * 0.21, sum(tone(hz * kit.rng.uniform(0.985, 1.015), 0.3, 15) for hz in (3136, 4186, 5274)) * (1.0 if i % 2 == 0 else 0.6)) for i in range(8)]
    save("ville_grelots", at(1.9, *bells), 0.35, 0.2)
    # someone sleeps
    s = 1.6
    snore = saw(62, s, 700) * np.sin(np.pi * np.clip(t(s) / 0.9, 0, 1)) ** 1.4 * (1 + 0.5 * np.sin(2 * np.pi * 27 * t(s)))
    save("ville_ronfle", snore, 0.35, 0.2)


def main():
    kit.rng = np.random.default_rng(24)
    # an engine turning at 40 periods a second: the game changes its pitch with the speed
    s = 1.0
    k = t(s)
    engine = sum(np.sin(2 * np.pi * 40 * h * k + ph) * a for h, a, ph in ((1, 1.0, 0), (2, 0.75, 0.6), (3, 0.42, 1.9), (4, 0.3, 0.4), (6, 0.2, 2.2), (8, 0.13, 1.0)))
    engine *= 1 + 0.25 * np.sin(2 * np.pi * 20 * k)
    save("ville_moteur", np.tanh(engine * 0.8), 0.7, 0.0)
    whirr = sum(np.sin(2 * np.pi * h * k) * a for h, a in ((220, 0.5), (440, 0.3), (663, 0.16), (1102, 0.09)))
    save("ville_moteur_elec", whirr * (1 + 0.1 * np.sin(2 * np.pi * 8 * k)), 0.4, 0.0)
    save("ville_pneus", ring(band(noise(1.25), 700, 3600) * 0.6 + sum(np.sin(2 * np.pi * (780 + 60 * i) * t(1.25) + 5 * np.sin(2 * np.pi * (3 + i) * t(1.25))) * 0.2 for i in range(3))), 0.6, 0.0)
    for name, notes in (("ville_klaxon", (415, 523)), ("ville_klaxon_grave", (233, 294))):
        x = sum(np.tanh(np.sin(2 * np.pi * n * t(0.42)) * 3) for n in notes)
        x *= np.minimum(1, t(0.42) * 60) * np.minimum(1, (0.42 - t(0.42)) * 25)
        save(name, low(x, 3800), 0.6)
    glass = sum(tone(hz, 0.6, 9 + i * 2) * 0.12 for i, hz in enumerate((2300, 3170, 4210, 5530)))
    save("ville_choc", at(0.9, (0, thump(58, 0.5, 9) * 1.2), (0, band(noise(0.35), 150, 2600) * np.exp(-t(0.35) * 14)), (0.03, glass * 0.6)), 0.9)
    save("ville_portiere", at(0.35, (0, thump(95, 0.2, 24)), (0.004, band(noise(0.08), 400, 3000) * np.exp(-t(0.08) * 60) * 0.7)), 0.7)
    # the patrol's siren: up and down in two seconds, it loops
    s = 2.0
    f = 640 + 260 * np.sin(2 * np.pi * t(s) / s)
    save("ville_sirene", low(np.tanh(np.sin(2 * np.pi * np.cumsum(f - f.mean() + 640) / RATE) * 2.2), 3000), 0.5, 0.0)
    # weapons
    f = 1500 * np.exp(-t(0.35) * 9) + 140
    zap = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t(0.35) * 8)
    save("ville_impulsion", at(0.45, (0, zap), (0, band(noise(0.1), 1500, 9000) * np.exp(-t(0.1) * 45) * 0.8)), 0.8)
    save("ville_touche", at(0.6, (0, band(noise(0.5), 2500, 9000) * np.exp(-t(0.5) * 7) * (np.sin(2 * np.pi * 34 * t(0.5)) > 0.1)), (0, thump(120, 0.3, 12) * 0.7)), 0.7)
    save("ville_peinture", at(0.4, (0, thump(150, 0.12, 28, 1.0)), (0.05, low(noise(0.22), 1200) * np.exp(-t(0.22) * 18) * 1.3)), 0.75)
    party = sum(np.sin(2 * np.pi * hz * t(0.5)) * np.exp(-t(0.5) * 5) * 0.1 for hz in (880, 1108, 1318))
    save("ville_confettis", at(1.1, (0, thump(80, 0.3, 13)), (0, band(noise(0.2), 300, 6000) * np.exp(-t(0.2) * 22)), (0.08, party), (0.05, band(noise(1.0), 5000, 12000) * np.exp(-t(1.0) * 3.4) * 0.16)), 0.85, 0.2)
    save("ville_vide", tone(210, 0.12, 30) + tone(140, 0.12, 24), 0.5)
    # the phone, the notebook, the till, the paper
    save("ville_message", at(0.6, (0, tone(988, 0.25, 9)), (0.11, tone(1319, 0.45, 7))), 0.5, 0.1)
    save("ville_appel", at(1.6, *[(0.0 + i * 0.09, tone((1047, 1319)[i % 2], 0.2, 12)) for i in range(6)], *[(0.8 + i * 0.09, tone((1047, 1319)[i % 2], 0.2, 12)) for i in range(6)]), 0.4, 0.1)
    save("ville_argent", at(0.7, (0, tone(1760, 0.3, 14)), (0.07, tone(2349, 0.55, 8)), (0, band(noise(0.05), 2000, 9000) * np.exp(-t(0.05) * 70) * 0.5)), 0.5, 0.1)
    save("ville_mission", at(1.8, *[(0.13 * i, tone(hz, 1.0, 3.4, 0.3)) for i, hz in enumerate((392, 523.25, 659.25, 783.99))], (0.52, tone(1046.5, 1.2, 2.6, 0.4))), 0.6, 0.3)
    save("ville_rate", at(1.3, *[(0.2 * i, tone(hz, 0.7, 5, 0.6)) for i, hz in enumerate((392, 349.2, 293.7))]), 0.55, 0.3)
    save("ville_journal", at(0.7, *[(0.05 + 0.11 * i, band(noise(0.18), 1200, 7000) * np.exp(-((t(0.18) - 0.07) / 0.05) ** 2) * g) for i, g in enumerate((0.6, 1.0, 0.7, 0.4))]), 0.4, 0.1)
    save("ville_choix", tone(1175, 0.09, 40) * 0.7 + tone(1568, 0.09, 44) * 0.4, 0.3)
    save("ville_etoile", at(0.9, (0, tone(880, 0.3, 10)), (0.14, tone(698, 0.3, 9)), (0.28, tone(880, 0.6, 6))), 0.55, 0.2)
    # a voice, one syllable: the game changes its pitch for each character
    for i, (f1, f2) in enumerate(((730, 1090), (530, 1840), (400, 800), (660, 1720))):
        buzz = saw(196, 0.09)
        x = (band(buzz, f1 * 0.8, f1 * 1.25) * 1.4 + band(buzz, f2 * 0.85, f2 * 1.18)) * np.sin(np.pi * t(0.09) / 0.09) ** 0.7
        save(f"ville_voix_{i + 1}", x, 0.45)
    # the sea, the referee, the camera, a string, a lock, a window, a net, a spray can, a card, the bell of the kitchen
    save("ville_plouf", at(1.3, (0, thump(70, 0.4, 9)), (0.01, band(noise(1.1), 300, 5200) * np.exp(-t(1.1) * 4.2) * (1 + 0.5 * np.sin(2 * np.pi * 9 * t(1.1))))), 0.8, 0.3)
    trill = 2350 + 160 * np.sign(np.sin(2 * np.pi * 34 * t(0.7)))
    save("ville_sifflet", np.sin(2 * np.pi * np.cumsum(trill) / RATE) * np.minimum(1, t(0.7) * 50) * np.minimum(1, (0.7 - t(0.7)) * 12) * 0.8 + band(noise(0.7), 1800, 4200) * 0.12, 0.45)
    save("ville_photo", at(0.4, (0, band(noise(0.03), 1800, 9000) * np.exp(-t(0.03) * 120)), (0.11, band(noise(0.05), 900, 6000) * np.exp(-t(0.05) * 80)), (0.02, tone(5200, 0.3, 14) * 0.06)), 0.6)
    save("ville_note", at(0.8, (0, tone(392, 0.8, 5.5, 0.4)), (0, tone(784, 0.6, 8) * 0.4), (0, tone(1176, 0.4, 12) * 0.2)), 0.5, 0.2)
    save("ville_cliquet", at(0.2, (0, band(noise(0.02), 1500, 8000) * np.exp(-t(0.02) * 200)), (0.05, tone(1900, 0.12, 50) * 0.5), (0.06, thump(240, 0.08, 50) * 0.6)), 0.6)
    save("ville_verre", at(1.0, (0, band(noise(0.12), 2500, 12000) * np.exp(-t(0.12) * 30)), *[(0.02 + 0.05 * i, tone(hz, 0.5, 11 + i) * 0.2) for i, hz in enumerate((3170, 4420, 2710, 5330, 3890, 6100))]), 0.6, 0.2)
    save("ville_panier", band(noise(0.32), 1400, 7000) * np.exp(-((t(0.32) - 0.08) / 0.07) ** 2), 0.45)
    save("ville_spray", band(noise(0.55), 2600, 11000) * np.minimum(1, t(0.55) * 40) * np.minimum(1, (0.55 - t(0.55)) * 12) * 0.8, 0.4)
    save("ville_carte", band(noise(0.09), 1200, 8000) * np.exp(-((t(0.09) - 0.03) / 0.018) ** 2), 0.4)
    save("ville_sonnette", at(1.2, (0, tone(2093, 1.1, 5)), (0, tone(4186 * 1.01, 0.8, 9) * 0.35), (0, band(noise(0.01), 3000, 9000) * 0.4)), 0.4, 0.2)
    # the beat of the rhythm game: a drum, a cymbal
    save("ville_tam", at(0.4, (0, thump(62, 0.36, 11) * 1.2), (0, band(noise(0.02), 900, 5000) * np.exp(-t(0.02) * 160) * 0.3)), 0.7)
    save("ville_tss", band(noise(0.09), 6000, 14000) * np.exp(-t(0.09) * 48), 0.22)
    # the alarm of a shop: it loops
    k = t(1.0)
    save("ville_alarme", low(np.tanh(np.sin(2 * np.pi * np.where(np.sin(2 * np.pi * 4 * k) > 0, 880, 660) * k) * 2.5), 4200), 0.4, 0.0)
    # what one hears all the time, in turn: day, night (they loop)
    k = t(12.25)
    swell = 0.55 + 0.45 * np.sin(2 * np.pi * k / 6.0 - 1.2)
    sea = low(noise(12.25), 900) * swell
    gulls = np.zeros_like(sea)
    for start, hz in ((1.4, 1450), (1.9, 1380), (7.2, 1600), (7.6, 1500), (8.05, 1420)):
        n = t(0.34)
        cry = np.sin(2 * np.pi * np.cumsum(hz * (1 + 0.35 * np.sin(np.pi * n / 0.34))) / RATE) * np.sin(np.pi * n / 0.34) ** 1.5
        i = int(start * RATE)
        gulls[i:i + len(cry)] += cry
    save("ville_air_jour", ring(sea + gulls * 0.035 + low(noise(12.25), 240) * 0.9), 0.5, 0.0)
    crickets = np.sin(2 * np.pi * 4300 * k) * (np.sin(2 * np.pi * 21 * k) > 0.2) * (np.sin(2 * np.pi * 0.75 * k) > 0) * 0.05
    save("ville_air_nuit", ring(sea * 0.7 + low(noise(12.25), 170) * 1.1 + crickets * 0.45), 0.42, 0.0)
    more()
    for name in ("ville_air_jour", "ville_air_nuit"):
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(OUT / f"{name}.wav"), "-c:a", "libvorbis", "-q:a", "3", str(OUT / f"{name}.ogg")], check=True)
        (OUT / f"{name}.wav").unlink()


if __name__ == "__main__":
    main()
