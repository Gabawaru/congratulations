"""Read a Unity character (GameObject hierarchy) with UnityPy: transforms, skinned meshes, bone paths.

Shared by the Unity -> glTF converter. Paths are relative to the animated root, joined with '/',
which is what Unity hashes (CRC32) into AnimationClip binding paths.
"""
import zlib

import UnityPy


def load_env(data_dir):
    return UnityPy.load(data_dir)


def find_gameobject(env, file_name, path_id):
    for obj in env.objects:
        if obj.type.name == "GameObject" and obj.path_id == path_id and obj.assets_file.name == file_name:
            return obj.read()
    raise KeyError(f"GameObject {path_id} not found in {file_name}")


def component(go, type_name):
    for c in go.m_Component:
        ref = c.component
        if ref.path_id and ref.deref().type.name == type_name:
            return ref.read()
    return None


def walk(go):
    """Yield (relative path, GameObject, Transform) for go and all descendants, depth first."""
    root_tr = component(go, "Transform")
    stack = [("", root_tr)]
    while stack:
        path, tr = stack.pop()
        g = tr.m_GameObject.read()
        yield path, g, tr
        for child in reversed(tr.m_Children):
            ct = child.read()
            name = ct.m_GameObject.read().m_Name
            stack.append((f"{path}/{name}" if path else name, ct))


def path_hash(path):
    return zlib.crc32(path.encode("utf-8")) & 0xFFFFFFFF


def default_mesh_paths(go):
    """Paths of the skinned meshes the game shows by default: every GameObject from the root down
    is active and the renderer is enabled (inactive outfits and props are left out)."""
    hidden = set()
    paths = []
    for path, g, _ in walk(go):
        parent = path.rsplit("/", 1)[0] if "/" in path else ("" if path else None)
        if not g.m_IsActive or (parent is not None and parent in hidden):
            hidden.add(path)
            continue
        smr = component(g, "SkinnedMeshRenderer")
        if smr is not None and smr.m_Enabled and smr.m_Mesh.path_id:
            paths.append(path)
    return paths


def _mesh_paths_under(go, prefix):
    out = []
    for path, g, _ in walk(go):
        if path.startswith(prefix):
            smr = component(g, "SkinnedMeshRenderer")
            if smr is not None and smr.m_Mesh.path_id:
                out.append(path)
    return out


def outfit_groups(go):
    """Outfits of a character prefab: its outfit container is the root child holding the most
    skinned meshes; each direct child of that container is one outfit (a single mesh or a group).
    Shadow-only duplicates ("SOMBRA") are left out. Returns [{"name", "meshes": [paths]}]."""
    root_tr = component(go, "Transform")
    best, best_count = None, 0
    for child in root_tr.m_Children:
        name = child.read().m_GameObject.read().m_Name
        count = len(_mesh_paths_under(go, name + "/")) + len(_mesh_paths_under(go, name)[:1])
        if count > best_count:
            best, best_count = child.read(), count
    if best is None:
        return []
    container = best.m_GameObject.read().m_Name
    outfits = []
    for child in best.m_Children:
        name = child.read().m_GameObject.read().m_Name
        if "SOMBRA" in name.upper():
            continue
        prefix = f"{container}/{name}"
        meshes = [p for p in _mesh_paths_under(go, prefix) if p == prefix or p.startswith(prefix + "/")]
        meshes = [p for p in meshes if "SOMBRA" not in p.upper()]
        if meshes:
            outfits.append({"name": name, "meshes": meshes})
    return outfits


def mesh_node_name(path):
    """glTF node name for a skinned mesh: its original hierarchy path, made Godot-safe.
    Godot reparents skinned meshes under the Skeleton3D, so the name is what keeps track of
    which outfit a mesh belongs to (catalog outfits list these names' prefixes)."""
    return "M__" + "".join(ch if ch.isalnum() or ch == "_" else "_" for ch in path)


def controller_clip_names(go):
    """Clip names of the root Animator's controller, unique, in controller order."""
    anim = component(go, "Animator")
    if anim is None or not anim.m_Controller.path_id:
        return []
    names = []
    for ref in anim.m_Controller.read().m_AnimationClips:
        if ref.path_id:
            name = ref.read().m_Name
            if name not in names:
                names.append(name)
    return names
