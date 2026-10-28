"""Shared helpers: load an extracted OBJ back into Unity world space."""
import json
import os

import numpy as np


def load_obj(path):
    verts, groups, faces = [], [], []
    group = 0
    with open(path) as f:
        for line in f:
            if line.startswith("v "):
                verts.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("g "):
                group += 1
            elif line.startswith("f "):
                idx = [int(p.split("/")[0]) - 1 for p in line.split()[1:4]]
                faces.append(idx)
                groups.append(group)
    return np.array(verts, dtype=np.float64), np.array(faces, dtype=np.int64), np.array(groups)


def quat_matrix(q):
    x, y, z, w = q
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ])


def to_world(verts, chain, combined=False):
    # UnityPy's OBJ export mirrors X (right-handed OBJ); undo it to get Unity local space.
    v = verts.copy()
    v[:, 0] *= -1
    if combined:  # static-batching combined meshes are already in world space
        return v
    for node in chain:  # chain[0] is the object itself, then its parents
        v = v * np.array(node["scale"])
        v = v @ quat_matrix(node["rotation"]).T
        v = v + np.array(node["position"])
    return v


def load_world(world_dir, name):
    t = json.load(open(os.path.join(world_dir, "transforms.json")))[name]
    verts, faces, groups = load_obj(os.path.join(world_dir, name + ".obj"))
    combined = t.get("mesh_name", "").startswith("Combined Mesh")
    return to_world(verts, t["chain"], combined), faces, groups
