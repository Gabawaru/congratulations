"""Extract the level meshes (local space) and their world transforms from the game's assets.

Usage: python -I extract_world.py <game _Data dir> <out dir> <mesh name> [<mesh name> ...]
Writes <name>.obj (local space, one group per submesh) and transforms.json.
"""
import json
import os
import sys

import UnityPy

data_dir, out_dir, *names = sys.argv[1:]
os.makedirs(out_dir, exist_ok=True)
env = UnityPy.load(data_dir)

# MeshFilter -> GameObject -> Transform chain, for the requested objects.
transforms = {}
meshes_by_pathid = {}
for obj in env.objects:
    if obj.type.name != "MeshFilter":
        continue
    mf = obj.read()
    go = mf.m_GameObject.read()
    if go.m_Name not in names:
        continue
    mesh_ptr = mf.m_Mesh
    chain = []
    tr = None
    for comp in go.m_Component:
        c = comp.component.read()
        if c.object_reader.type.name == "Transform":
            tr = c
    while tr is not None:
        g = tr.m_GameObject.read()
        chain.append({
            "name": g.m_Name,
            "position": [tr.m_LocalPosition.x, tr.m_LocalPosition.y, tr.m_LocalPosition.z],
            "rotation": [tr.m_LocalRotation.x, tr.m_LocalRotation.y, tr.m_LocalRotation.z, tr.m_LocalRotation.w],
            "scale": [tr.m_LocalScale.x, tr.m_LocalScale.y, tr.m_LocalScale.z],
        })
        tr = tr.m_Father.read() if tr.m_Father and tr.m_Father.path_id else None
    transforms[go.m_Name] = {"source": obj.assets_file.name, "mesh_path_id": mesh_ptr.path_id, "chain": chain}
    meshes_by_pathid[go.m_Name] = mesh_ptr

for name, ptr in meshes_by_pathid.items():
    mesh = ptr.read()
    path = os.path.join(out_dir, name + ".obj")
    with open(path, "w", newline="\n") as f:
        f.write(mesh.export())
    transforms[name]["mesh_name"] = mesh.m_Name
    print(f"{name}: mesh '{mesh.m_Name}' -> {path}")

with open(os.path.join(out_dir, "transforms.json"), "w") as f:
    json.dump(transforms, f, indent=1)
print(json.dumps(transforms, indent=1))
