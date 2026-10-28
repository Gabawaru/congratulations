"""Build UFN-collision.bin: world-space, double-sided triangles of the level meshes.

Usage: python -I build_collision.py <world dir> <out file> <mesh name> [...]
Format (little endian): b"UFNC", int32 version=1, int32 vertex count, int32 index count,
float32[3 * vertex count], int32[index count].
"""
import struct
import sys

import numpy as np

sys.path.insert(0, ".")
from world_geom import load_world

world_dir, out, *names = sys.argv[1:]
all_v, all_f, offset = [], [], 0
for name in names:
    v, f, _ = load_world(world_dir, name)
    f = f[:, ::-1]  # undo the winding flip that comes with the OBJ export's mirrored X
    tri = v[f]
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
    f = f[area > 1e-8]
    all_v.append(v)
    all_f.append(f + offset)
    offset += len(v)
    print(f"{name}: {len(v)} vertices, {len(f)} triangles")

v = np.concatenate(all_v).astype("<f4")
f = np.concatenate(all_f)
f = np.concatenate([f, f[:, ::-1]]).astype("<i4")  # double-sided
with open(out, "wb") as fh:
    fh.write(b"UFNC" + struct.pack("<iii", 1, len(v), f.size))
    fh.write(v.tobytes())
    fh.write(f.tobytes())
print(f"-> {out}: {len(v)} vertices, {len(f)} triangles (double-sided)")
