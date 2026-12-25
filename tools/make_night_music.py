#!/usr/bin/env python3
"""The music of Nuit Blanche: which tracks for which moment. python tools/make_night_music.py
Measures each track (how loud it is, where it really starts) and writes game/catalog/musics.json, which
game/scripts/nuit/music.gd reads. To change a music, change the lists below and run this again.
The two big WAVs of the title and of the Salon are turned into OGG in game/assets/baked/music. Needs ffmpeg."""
import json
import pathlib
import subprocess

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent / "game"
GW, GWA, SHC, FAP = "assets/audio/gw/music/", "assets/audio/gw/ambient/", "assets/audio/shc/music/", "assets/audio/fapnaf/"
LOUD = -18.0  # LUFS: every track is brought to this, then to the volume of its moment

# moment: (volume in dB, seconds of silence between two tracks, tracks)
MOMENTS = {
    "titre": (-5, (1, 2), [FAP + "bonfie_theme_lofi_2.wav", GW + "kyoko_theme.ogg", FAP + "marie_shop_lofi.wav"]),
    "salon": (-7, (1, 4), [FAP + "marie_shop_lofi.wav", GW + "champagne_at_sunset.ogg", GW + "steady_enjoyment.ogg",
                           GW + "smilin_and_vibin.ogg", GW + "inspired_thinking.ogg", GW + "litae.ogg", FAP + "bonfie_theme_lofi_2.wav"]),
    "gagne": (-6, (1, 4), [GW + "clap_and_sing.ogg", GW + "smilin_and_vibin.ogg", GW + "champagne_at_sunset.ogg"]),
    "perdu": (-9, (1, 4), [GW + "gw_s_song.ogg", GW + "flashback.ogg", GW + "beforedawn.ogg"]),
    "intime": (-9, (1, 3), [GW + "litae.ogg", SHC + "calm.mp3", GW + "steady_enjoyment.ogg"]),
    "poursuite": (-1, (0, 0), [GW + "ogre_boss.ogg", GW + "aggression.ogg", GW + "escape_route.ogg", GW + "fight_or_flight.ogg"]),
    "escorte": (-9, (2, 6), [GWA + "the_world.ogg", GW + "travel_chair.ogg", GW + "beforedawn.ogg"]),
    # Looking for the girl, floor by floor: far from each other, so that the place is heard too.
    "pizzeria": (-12, (8, 20), [GWA + "the_music_box.ogg", GW + "funny_song.ogg", GWA + "emerald_cage.ogg"]),
    "backroom": (-12, (8, 20), [GWA + "emerald_cage.ogg", GW + "middleearth.ogg", GW + "ancestral_spirits.ogg"]),
    "niveau0": (-13, (12, 28), [GWA + "circles_in_the_sand.ogg", GW + "styx.ogg", GW + "time_alone.ogg"]),
    "jeux": (-12, (8, 20), [GWA + "the_music_box.ogg", GWA + "dancing_skeletons.ogg", GW + "funny_song.ogg"]),
    "piscines": (-12, (10, 24), [GW + "atlantis.ogg", GW + "water_lies.ogg", GW + "zen_garden.ogg"]),
    "ecole": (-12, (8, 22), [GW + "grief_and_emptiness.ogg", GW + "we_were_friends.ogg", GW + "flashback.ogg"]),
    "parking": (-12, (10, 24), [GW + "styx.ogg", GW + "time_alone.ogg", GW + "middleearth.ogg"]),
    "pizzeria2": (-11, (6, 14), [GW + "ancestral_spirits.ogg", GWA + "dancing_skeletons.ogg", GW + "styx.ogg"]),
    "backroom2": (-11, (6, 14), [GW + "styx.ogg", GW + "grief_and_emptiness.ogg", GW + "ancestral_spirits.ogg"]),
}
# What is heard under the music, all the time (tools/make_night_sounds.py), and its volume.
AIRS = {"pizzeria": ("pizzeria", -8), "backroom": ("backroom", -7), "niveau0": ("neons", -9), "jeux": ("jeux", -8),
        "piscines": ("eau", -7), "ecole": ("vent", -7), "parking": ("souffle", -8), "pizzeria2": ("pizzeria", -5), "backroom2": ("backroom", -4)}


def samples(path, rate=11025):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32)


def loudness(path):
    text = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr
    return float([line for line in text.splitlines() if line.strip().startswith("I:")][-1].split()[1])


def starts(path, strong):
    """Seconds before the first sound, or before the track is at full strength."""
    x = samples(path)
    n = 11025 // 2
    db = 10 * np.log10((x[:len(x) // n * n].reshape(-1, n) ** 2).mean(1) + 1e-9)
    if strong:
        full = np.convolve(db, np.ones(6) / 6, "valid")
        return max(0.0, int(np.argmax(full > np.percentile(db, 85) - 3)) / 2 - 0.5)
    return max(0.0, int(np.argmax(np.abs(x) > 0.01)) / 11025 - 0.1)


def main():
    tracks = {}
    for moment, (_, _, files) in MOMENTS.items():
        for file in files:
            name = pathlib.Path(file).stem
            if name in tracks:
                continue
            path = ROOT / file
            if path.suffix == ".wav":
                light = ROOT / "assets/baked/music" / (name + ".ogg")
                if not light.exists():
                    light.parent.mkdir(parents=True, exist_ok=True)
                    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(path), "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4", str(light)], check=True)
                path = light
            tracks[name] = {"file": "res://" + path.relative_to(ROOT).as_posix(), "gain": round(LOUD - loudness(path), 1),
                            "from": round(starts(path, moment == "poursuite"), 1)}
            print(name, tracks[name])
    out = {"tracks": tracks,
           "moments": {m: {"volume": v, "pause": list(p), "tracks": [pathlib.Path(f).stem for f in files]} for m, (v, p, files) in MOMENTS.items()},
           "airs": {k: {"file": f"res://assets/sons/air_{a}.ogg", "volume": v} for k, (a, v) in AIRS.items()}}
    text = json.dumps(out, indent=1, ensure_ascii=False)
    (ROOT / "catalog/musics.json").write_text(text + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
