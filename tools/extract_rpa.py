"""Extract the sounds of a Ren'Py game (RPA-3.0 archive) as OGG files.

Usage: python -I extract_rpa.py <archive.rpa> <out dir>
audio/*.ogg -> music/, audio/ambient -> ambient/, audio/effect -> effect/, audio/h_effect -> adult/
(adult sounds are for the sandbox and basement scenes only). Names are slugged like extract_audio.py
(slug copied here: -I keeps this folder off the import path).
The index is a pickle: it is read with every class refused, so a crafted archive cannot run code.
"""
import io
import pickle
import re
import sys
import zlib
from pathlib import Path

KINDS = {"ambient": "ambient", "effect": "effect", "h_effect": "adult"}


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


class _DataOnly(pickle.Unpickler):
    def find_class(self, module, name):
        raise pickle.UnpicklingError(f"classe refusée dans l'index : {module}.{name}")


def read_index(archive):
    """{name: (offset, length, prefix)} from the archive's header and index."""
    with open(archive, "rb") as f:
        magic, offset, key = f.readline().decode().split()[:3]
        if magic != "RPA-3.0":
            raise SystemExit(f"format non géré : {magic}")
        offset, key = int(offset, 16), int(key, 16)
        f.seek(offset)
        index = _DataOnly(io.BytesIO(zlib.decompress(f.read()))).load()
    out = {}
    for name, parts in index.items():
        o, n, *rest = parts[0]
        prefix = rest[0] if rest else b""
        out[name] = (o ^ key, n ^ key, prefix.encode("latin1") if isinstance(prefix, str) else prefix)
    return out


def sound_path(name):
    """Output path (relative) for an archive sound, or None for anything else."""
    parts = name.split("/")
    if parts[0] != "audio" or not name.lower().endswith(".ogg"):
        return None
    kind = KINDS.get(parts[1], "music") if len(parts) > 2 else "music"
    return Path(kind) / f"{slug(Path(parts[-1]).stem)}.ogg"


def extract_sounds(archive, out_dir):
    out = Path(out_dir)
    count = 0
    with open(archive, "rb") as f:
        for name, (offset, length, prefix) in sorted(read_index(archive).items()):
            rel = sound_path(name)
            if rel is None:
                continue
            f.seek(offset)
            path = out / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(prefix + f.read(length - len(prefix)))
            count += 1
    print(f"{count} sons -> {out}")


if __name__ == "__main__":
    extract_sounds(*sys.argv[1:3])
