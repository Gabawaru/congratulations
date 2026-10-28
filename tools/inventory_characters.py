"""Inventory of a Unity game's characters: animated GameObjects carrying a real skinned model.

Usage: python -I inventory_characters.py <game _Data dir> <out .md> [min vertices]
A character = GameObject with an Animator whose hierarchy holds skinned meshes totalling at least
`min vertices` (default 5000). Duplicates (same name and same mesh set) across scenes are grouped.
"""
import collections
import sys

import UnityPy

sys.path.insert(0, ".")
from unity_char import component, walk

data_dir, out = sys.argv[1], sys.argv[2]
min_verts = int(sys.argv[3]) if len(sys.argv) > 3 else 5000
env = UnityPy.load(data_dir)

groups = collections.OrderedDict()
for obj in env.objects:
    if obj.type.name != "Animator":
        continue
    try:
        anim = obj.read()
        go = anim.m_GameObject.read()
        meshes, verts = [], 0
        for path, g, _ in walk(go):
            smr = component(g, "SkinnedMeshRenderer")
            if smr and smr.m_Mesh.path_id:
                m = smr.m_Mesh.read()
                meshes.append((path or g.m_Name, m.m_Name, m.m_VertexData.m_VertexCount))
                verts += m.m_VertexData.m_VertexCount
        if verts < min_verts:
            continue
        controller = anim.m_Controller.read().m_Name if anim.m_Controller and anim.m_Controller.path_id else ""
        key = (go.m_Name, tuple(sorted(m[1] for m in meshes)))
        entry = groups.setdefault(key, {"name": go.m_Name, "controller": controller, "verts": verts,
                                        "meshes": meshes, "where": []})
        # Find the GameObject's own object reader for (file, path id).
        entry["where"].append(f"{go.object_reader.assets_file.name}/{go.object_reader.path_id}")
    except Exception as ex:  # one odd object must not stop the inventory
        print(f"skip {obj.path_id}: {type(ex).__name__}: {ex}")

lines = [f"# Personnages - {data_dir}", "", f"{len(groups)} personnages distincts (>= {min_verts} sommets)", "",
         "| nom | contrôleur | sommets | maillages | occurrences (fichier/path id) |", "|---|---|---|---|---|"]
for e in sorted(groups.values(), key=lambda e: e["name"].lower()):
    mesh_names = ", ".join(sorted({m[1] for m in e["meshes"]}))[:120]
    lines.append(f"| {e['name']} | {e['controller']} | {e['verts']} | {mesh_names} | {', '.join(e['where'][:4])}"
                 f"{' …' if len(e['where']) > 4 else ''} |")
open(out, "w", encoding="utf-8").write("\n".join(lines) + "\n")
print(f"{len(groups)} characters -> {out}")
