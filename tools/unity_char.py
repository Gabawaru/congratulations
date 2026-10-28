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
