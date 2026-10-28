"""Top-down obstacle map at body height from UFN-collision.bin.

Usage: python -I analyze_clearance.py <collision.bin> <floor y> <x0> <x1> <z0> <z1> [cell]
'#' = something blocks between knee height (floor+0.35, the controller step) and head
height (floor+1.75); '.' = free. Rows go from z1 (top) to z0.
"""
import struct
import sys

import numpy as np

path, floor, x0, x1, z0, z1 = sys.argv[1], *map(float, sys.argv[2:7])
cell = float(sys.argv[7]) if len(sys.argv) > 7 else 0.1
d = open(path, "rb").read()
_, vc, ic = struct.unpack("<iii", d[4:16])
v = np.frombuffer(d, "<f4", vc * 3, 16).reshape(-1, 3).astype(np.float64)
tri = v[np.frombuffer(d, "<i4", ic, 16 + vc * 12).reshape(-1, 3)]
lo, hi = floor + 0.35, floor + 1.75

# Keep triangles overlapping the body slab and the area; clip them to the slab by sampling.
tmin, tmax = tri.min(1), tri.max(1)
sel = (tmax[:, 1] > lo) & (tmin[:, 1] < hi) & (tmax[:, 0] > x0) & (tmin[:, 0] < x1) & (tmax[:, 2] > z0) & (tmin[:, 2] < z1)
tri = tri[sel]
nx, nz = int((x1 - x0) / cell) + 1, int((z1 - z0) / cell) + 1
grid = np.zeros((nz, nx), bool)
s = np.linspace(0, 1, 25)
for t in tri:
    # barycentric sample points over the triangle
    u, w = np.meshgrid(s, s)
    m = (u + w) <= 1
    u, w = u[m], w[m]
    p = t[0] + u[:, None] * (t[1] - t[0]) + w[:, None] * (t[2] - t[0])
    p = p[(p[:, 1] > lo) & (p[:, 1] < hi)]
    ix = ((p[:, 0] - x0) / cell).astype(int)
    iz = ((p[:, 2] - z0) / cell).astype(int)
    ok = (ix >= 0) & (ix < nx) & (iz >= 0) & (iz < nz)
    grid[iz[ok], ix[ok]] = True

print(f"x {x0}..{x1} (left->right), z {z1}..{z0} (top->bottom), {cell} m cells, slab y {lo:.2f}..{hi:.2f}")
for iz in range(nz - 1, -1, -1):
    print(f"{z0 + iz * cell:6.2f} " + "".join("#" if b else "." for b in grid[iz]))
