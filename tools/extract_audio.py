"""Extract named AudioClips from a Unity game as WAV files.

Usage: python -I extract_audio.py <game _Data dir> <out dir> "<clip name>" [...]
Each clip is written as <out dir>/<slug>.wav (slug: lowercase, non-alphanumerics -> "_").
Exits non-zero if a requested name is missing, so typos are caught.
"""
import re
import sys
from pathlib import Path

import UnityPy


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def main() -> None:
    data_dir, out_dir, *names = sys.argv[1:]
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    wanted = set(names)
    done = set()
    for obj in UnityPy.load(data_dir).objects:
        if obj.type.name != "AudioClip":
            continue
        clip = obj.read()
        if clip.m_Name not in wanted or clip.m_Name in done:
            continue
        samples = clip.samples  # {sub-name: wav bytes}, decoded through FMOD
        if not samples:
            print(f"vide : {clip.m_Name}")
            continue
        data = next(iter(samples.values()))
        path = out / f"{slug(clip.m_Name)}.wav"
        path.write_bytes(data)
        done.add(clip.m_Name)
        print(f"{clip.m_Name} -> {path.name} ({len(data) // 1024} Ko)")
    missing = wanted - done
    if missing:
        raise SystemExit(f"introuvables : {sorted(missing)}")


if __name__ == "__main__":
    main()
