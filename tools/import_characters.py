"""Batch import of characters described in tools/characters.json into the sandbox catalog.

Usage: python -I import_characters.py [id ...]     (no id = every character of the manifest)
The game named by each entry's "source" must be loaded in AssetRipper (clips come from it).
Per character: every skinned mesh of the prefab (minus shadow duplicates, scene attachments and
the unused Beta rig) goes into one glb, mesh nodes named by path (unity_char.mesh_node_name);
every clip of the prefab's controller is imported except blocklisted ones; the catalog entry
lists the outfits as mesh-name prefixes so the game shows one outfit at a time.
"""
import json
import re
import struct
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import import_character as single  # noqa: E402
from unity_char import (component, controller_clip_names, find_gameobject, load_env, mesh_node_name,  # noqa: E402
                        outfit_groups, walk)

MANIFEST = TOOLS / "characters.json"
SKIPPED_MESH_MARKS = ("PITO",)


def select_meshes(paths, scene=False):
    """A scene keeps every model of the prefab (both partners) except a leftover Beta rig.
    Base character meshes: no scene-only attachments (any path segment named "PP" or
    "... PP", or under a "PITO" container), and no leftover Mixamo "Beta_" rig unless it is
    the only model (the endoskeleton is that rig)."""
    def attachment(p):
        return any(seg == "PP" or seg.endswith(" PP") or seg.startswith("PP (") for seg in p.split("/"))
    if scene:
        kept = [p for p in paths if not p.startswith("Beta_")]
        return kept if kept else list(paths)
    kept = [p for p in paths if not attachment(p) and not any(m.upper() in p.upper() for m in SKIPPED_MESH_MARKS)]
    real = [p for p in kept if not p.startswith("Beta_")]
    return real if real else kept


def is_active(path, inactive):
    """A GameObject shows only if it and every ancestor are active (inactive = paths switched off)."""
    parts = path.split("/")
    return not any("/".join(parts[:i]) in inactive for i in range(1, len(parts) + 1))


def outfit_meshes(outfits, meshes):
    """Outfit label -> exact mesh node names. A prefix covers a mesh path equal to it or below it
    on a real "/" boundary ("Marie" does not swallow "MarieCROSENEU"). Meshes in no outfit stay
    visible whatever the outfit (head, eyes...)."""
    return {label: [mesh_node_name(m) for m in meshes
                    if any(m == p or m.startswith(p + "/") for p in prefixes)]
            for label, prefixes in outfits.items()}


def wanted_clips(controller_clips, spec):
    """The controller's clips, then the manifest's "extra_clips" (Humanoid clips play on any
    Humanoid avatar, so a character can borrow another one's)."""
    return list(controller_clips) + [c for c in spec.get("extra_clips", []) if c not in controller_clips]


def allowed_clips(clips, blocklist_path, inventory_paths):
    out = []
    for c in clips:
        try:
            single.check_blocklist([c], blocklist_path, inventory_paths)
            out.append(c)
        except SystemExit:
            print(f"  animation écartée (limite ferme) : {c}")
    return out


def build_entry(spec, clips, source, meshes):
    return {
        "id": spec["id"], "name": spec["name"], "kind": spec.get("kind", "character"),
        "adult": spec.get("kind") == "scene",  # scenes: sandbox only, never the restaurant floor
        "glb": f"res://assets/characters/{spec['id']}/{spec['id']}.glb",
        "shape": None, "size": [0.7, 1.75, 0.7],
        "animations": clips, "idle": spec["idle"] if spec.get("idle") in clips else (clips[0] if clips else None),
        "tags": spec.get("tags", []), "child": False, "source": source,
        "outfits": outfit_meshes(spec.get("outfits", {}), meshes),
        "default_outfit": spec.get("default_outfit"),
        "hidden": hidden_meshes(spec.get("hidden", []), meshes),
    }


def hidden_meshes(prefixes, meshes):
    """Meshes hidden unless the current outfit lists them: "SOMBRA" alternate bodies and the
    accessories named in the manifest (horns, tails...)."""
    return [mesh_node_name(m) for m in meshes
            if "SOMBRA" in m.upper() or any(m == p or m.startswith(p + "/") for p in prefixes)]


def clip_yaml(name, out_dir):
    """The clip's YAML in out_dir: reused when already extracted (re-imports then work whichever
    game AssetRipper holds), else fetched from AssetRipper."""
    cached = Path(out_dir) / (re.sub(r"[^A-Za-z0-9_-]+", "_", name) + ".anim.yaml")
    return cached if cached.exists() else single.fetch_clip_yaml(name, Path(out_dir))


def glb_animation_names(glb):
    """Animations the converter actually wrote: a clip whose curves hit no bone of this prefab
    (a same-named camera clip from another scene) is dropped by unity2gltf, so it must not be
    listed in the catalog either."""
    data = Path(glb).read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    return [a["name"] for a in json.loads(data[20:20 + length]).get("animations", [])]


def import_one(spec, env, data_dir, source):
    go = find_gameobject(env, spec["file"], spec["path_id"])
    scene = spec.get("kind") == "scene"
    nodes = list(walk(go))
    inactive = {p for p, g, _ in nodes if not g.m_IsActive}
    # A scene shows what its prefab shows (Unity keeps unused variants switched off in it);
    # characters keep every variant, the outfits choose.
    meshes = select_meshes([p for p, g, _ in nodes
                            if component(g, "SkinnedMeshRenderer") and component(g, "SkinnedMeshRenderer").m_Mesh.path_id
                            and (not scene or is_active(p, inactive))], scene=scene)
    inventories = sorted((TOOLS.parent / "docs").glob("inventory-*-animations.md"))
    clips = allowed_clips(wanted_clips(controller_clip_names(go), spec), str(single.BLOCKLIST), inventories)
    out_dir = TOOLS.parent / "game" / "assets" / "characters" / spec["id"]
    out_dir.mkdir(parents=True, exist_ok=True)
    anims = [clip_yaml(c, out_dir) for c in clips]
    glb = out_dir / f"{spec['id']}.glb"
    # "parent_scale": the level shrinks the prefab and a parent scales it back (Krampus: x90).
    subprocess.run(single.convert_command(data_dir, spec["file"], spec["path_id"], glb, meshes, anims,
                                          spec.get("parent_scale", False)),
                   check=True, cwd=TOOLS)
    written = set(glb_animation_names(glb))
    clips = [c for c in clips if c in written]
    if spec.get("auto_outfits"):  # clean container structure (the avatar): one outfit per container child
        spec = dict(spec, outfits={o["name"]: o["meshes"] for o in outfit_groups(go)})
    single.upsert_entry(str(single.CATALOG), build_entry(spec, clips, source, meshes))
    print(f"{spec['id']}: {len(meshes)} maillages, {len(clips)} animations, {len(spec.get('outfits', {}))} tenues")


def main():
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    wanted = set(sys.argv[1:])
    for source, block in manifest.items():
        specs = [s for s in block["characters"] if not wanted or s["id"] in wanted]
        if not specs:
            continue
        data_dir = str((TOOLS.parent / block["data_dir"]).resolve())
        env = load_env(data_dir)
        for spec in specs:
            import_one(spec, env, data_dir, source)


if __name__ == "__main__":
    main()
