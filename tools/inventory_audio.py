"""List a Unity game's AudioClips (name, length, channels, frequency) into a markdown file.

Usage: python -I inventory_audio.py <game _Data dir> <out .md>
"""
import sys

import UnityPy

data_dir, out = sys.argv[1], sys.argv[2]
env = UnityPy.load(data_dir)
rows = []
for obj in env.objects:
    if obj.type.name != "AudioClip":
        continue
    clip = obj.read()
    rows.append((clip.m_Name, round(getattr(clip, "m_Length", 0.0), 2), getattr(clip, "m_Channels", "?"),
                 getattr(clip, "m_Frequency", "?"), obj.assets_file.name, obj.path_id))
rows.sort(key=lambda r: r[0].lower())
lines = [f"# Sons - {data_dir}", "", f"{len(rows)} AudioClips", "", "| nom | durée (s) | canaux | Hz | fichier | path id |",
         "|---|---|---|---|---|---|"]
lines += [f"| {n} | {l} | {c} | {f} | {a} | {p} |" for n, l, c, f, a, p in rows]
open(out, "w", encoding="utf-8").write("\n".join(lines) + "\n")
print(f"{len(rows)} clips -> {out}")
