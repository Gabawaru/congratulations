"""Horizontal surfaces of the level: a column probe and per-cell floor heights.

Usage: python -I analyze_floor.py <world dir> <x> <z>
"""
import sys

import numpy as np

sys.path.insert(0, ".")
from world_geom import load_world

world_dir, px, pz = sys.argv[1], float(sys.argv[2]), float(sys.argv[3])
parts = [load_world(world_dir, n) for n in ("world_geometry", "wall_block")]
tri = np.concatenate([v[f] for v, f, _ in parts])          # (n, 3, 3)
src = np.concatenate([np.full(len(f), i) for i, (_, f, _) in enumerate(parts)])
n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
area = np.linalg.norm(n, axis=1)
ok = area > 1e-9
n[ok] /= area[ok, None]


def column(x, z):
    """Every triangle crossed by the vertical line at (x, z): height and normal y."""
    a, b, c = tri[:, 0, [0, 2]], tri[:, 1, [0, 2]], tri[:, 2, [0, 2]]
    p = np.array([x, z])
    def cross2(u, v): return u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
    d1, d2, d3 = cross2(b - a, p - a), cross2(c - b, p - b), cross2(a - c, p - c)
    inside = ok & (((d1 >= 0) & (d2 >= 0) & (d3 >= 0)) | ((d1 <= 0) & (d2 <= 0) & (d3 <= 0))) & (np.abs(n[:, 1]) > 1e-6)
    res = []
    for i in np.nonzero(inside)[0]:
        t0 = tri[i, 0]
        y = t0[1] - (n[i, 0] * (x - t0[0]) + n[i, 2] * (z - t0[2])) / n[i, 1]
        res.append((y, n[i, 1], src[i]))
    return sorted(res, reverse=True)


print(f"== column at x={px} z={pz}  (normal y: +1 faces up, -1 faces down; src 0=world_geometry 1=wall_block)")
for y, ny, s in column(px, pz):
    print(f"  y={y:7.2f}  ny={ny:+.2f}  src={s}")

# Up-facing horizontal surfaces near office level, sampled around the camera.
print("\n== office surroundings: up-facing floor height per 1 m cell (blank = no floor between y -3 and 1)")
xs = np.arange(px - 15, px + 15.1, 1.0)
zs = np.arange(pz + 15, pz - 15.1, -1.0)
print("      " + "".join(f"{int(x):>5}" for x in xs[::3]))
for z in zs:
    row = []
    for x in xs:
        ys = [y for y, ny, _ in column(x, z) if ny > 0.7 and -3 < y < 1]
        row.append(f"{max(ys):5.1f}" if ys else "    .")
    print(f"{z:6.1f}" + "".join(row))
