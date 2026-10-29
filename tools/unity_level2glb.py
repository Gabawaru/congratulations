"""Convert the static decor of a Unity scene (a levelN file) to one .glb.

Usage: python -I unity_level2glb.py <game _Data dir> <levelN> <out.glb> [--skip <root name> ...] [--max-tex 1024]

Only MeshRenderers of active objects are kept: characters (SkinnedMeshRenderer), UI, lights,
particles and scripts are left out. Each kept renderer becomes one node with its world matrix;
a statically batched renderer points into Unity's combined mesh, whose vertices are already in
world space, so its own submeshes are cut out of it and placed at the origin.
Same handedness conversion as unity2gltf.py (X mirrored, winding reversed).
"""
import argparse
import io
import sys

import numpy as np
from pygltflib import (GLTF2, Asset, Attributes, Buffer, Material, Mesh, Node, PbrMetallicRoughness,
                       Primitive, Scene, Texture, TextureInfo)
from UnityPy.helpers.MeshHelper import MeshHandler

sys.path.insert(0, ".")
from unity2gltf import FLOAT, UINT, Blob, S, mirror_vec  # noqa: E402
from unity_char import component, load_env  # noqa: E402

TEX_NAMES = ("_MainTex", "_BaseMap", "_BaseColorMap")
# Source engine tool textures (sky box, nodraw, clip, invisible blocks) kept by maps ported from GMod:
# they are not meant to be seen and the sky box would wall the whole level in.
TOOL_PREFIX = "TOOLS_"


def trs_matrix(p, q, s):
    """Unity local transform (position, quaternion x,y,z,w, scale) as a 4x4 matrix."""
    x, y, z, w = q
    r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                  [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m = np.eye(4)
    m[:3, :3] = r * np.asarray(s, dtype=np.float64)
    m[:3, 3] = p
    return m


def to_gltf_matrix(m):
    """Unity world matrix -> glTF node matrix (X mirrored), flattened column-major."""
    return (S @ m @ S).T.reshape(-1).tolist()


def submesh_part(triangles):
    """Cut submeshes out of a bigger mesh: (used vertex indices, each submesh's remapped triangles)."""
    tris = [np.asarray(t, dtype=np.int64).reshape(-1, 3) for t in triangles]
    used, inverse = np.unique(np.concatenate(tris).reshape(-1), return_inverse=True)
    bounds = np.cumsum([0] + [t.size for t in tris])
    return used, [inverse[a:b].reshape(-1, 3) for a, b in zip(bounds[:-1], bounds[1:])]


def scene_objects(env, level, skip=()):
    """(GameObject, world matrix) for every active object of the level (skipped names prune their subtree)."""
    for obj in env.objects:
        if obj.assets_file.name != level or obj.type.name != "Transform":
            continue
        tr = obj.read()
        if tr.m_Father.path_id:
            continue
        stack = [(tr, np.eye(4))]
        while stack:
            t, parent = stack.pop()
            go = t.m_GameObject.read()
            if not go.m_IsActive or go.m_Name in skip:
                continue
            p, q, s = t.m_LocalPosition, t.m_LocalRotation, t.m_LocalScale
            world = parent @ trs_matrix([p.x, p.y, p.z], [q.x, q.y, q.z, q.w], [s.x, s.y, s.z])
            yield go, world
            stack.extend((c.read(), world) for c in t.m_Children)


def scene_renderers(objects):
    """(name, renderer, filter, world matrix) for every enabled MeshRenderer with a non-empty mesh."""
    out = []
    for go, world in objects:
        mr, mf = component(go, "MeshRenderer"), component(go, "MeshFilter")
        if mr is not None and mf is not None and mr.m_Enabled and mf.m_Mesh.path_id                 and mf.m_Mesh.read().m_VertexData.m_VertexCount:  # emptied by the build: nothing to draw
            out.append((go.m_Name, mr, mf, world))
    return out


def scene_spawn(objects):
    """Where the game puts the player: the position of the camera that has the enabled AudioListener."""
    for go, world in objects:
        listener = component(go, "AudioListener")
        if listener is not None and listener.m_Enabled and component(go, "Camera") is not None:
            return world[:3, 3]
    return None


class LevelWriter:
    def __init__(self, max_tex):
        self.g = GLTF2(asset=Asset(generator="UFN-mod unity_level2glb"), scenes=[Scene(nodes=[])], scene=0)
        self.blob = Blob(self.g)
        self.max_tex = max_tex
        self.textures, self.materials, self.handlers, self.meshes = {}, {}, {}, {}

    def handler(self, mesh):
        key = (mesh.object_reader.assets_file.name, mesh.object_reader.path_id)
        if key not in self.handlers:
            mh = MeshHandler(mesh)
            mh.process()
            self.handlers[key] = (mh, mh.get_triangles())
        return key, self.handlers[key]

    def texture(self, mat):
        for name, env in mat.m_SavedProperties.m_TexEnvs:
            if name in TEX_NAMES and env.m_Texture.path_id:
                key = (env.m_Texture.deref().assets_file.name, env.m_Texture.path_id)
                if key not in self.textures:
                    img = env.m_Texture.read().image
                    img.thumbnail((self.max_tex, self.max_tex))
                    buf = io.BytesIO()
                    opaque = img.mode != "RGBA" or img.getextrema()[3][0] == 255
                    if opaque:
                        img.convert("RGB").save(buf, "JPEG", quality=88)
                    else:
                        img.save(buf, "PNG")
                    src = self.blob.add_bytes(buf.getvalue(), "image/jpeg" if opaque else "image/png")
                    self.g.textures.append(Texture(source=src))
                    self.textures[key] = (len(self.g.textures) - 1, opaque)
                return self.textures[key]
        return None, True

    def material(self, ref):
        key = (ref.deref().assets_file.name, ref.path_id) if ref is not None and ref.path_id else None
        if key not in self.materials:
            mat = ref.read() if key else None
            if mat is not None and mat.m_Name.upper().startswith(TOOL_PREFIX):
                self.materials[key] = None
                return None
            tex, opaque = self.texture(mat) if mat else (None, True)
            color = [1.0, 1.0, 1.0, 1.0]
            for name, c in mat.m_SavedProperties.m_Colors if mat else []:
                if name in ("_Color", "_BaseColor"):
                    color = [min(max(v, 0.0), 1.0) for v in (c.r, c.g, c.b, c.a)]
            pbr = PbrMetallicRoughness(baseColorFactor=color, metallicFactor=0.0, roughnessFactor=0.8,
                                       baseColorTexture=TextureInfo(index=tex) if tex is not None else None)
            self.g.materials.append(Material(name=mat.m_Name if mat else "default", pbrMetallicRoughness=pbr,
                                             alphaMode="OPAQUE" if opaque else "MASK",
                                             alphaCutoff=None if opaque else 0.5))
            self.materials[key] = len(self.g.materials) - 1
        return self.materials[key]

    def add_part(self, mh, triangles, materials):
        """One glTF mesh from the given submeshes of a Unity mesh (one primitive per submesh)."""
        # Empty submeshes, line/point topologies (counts not a multiple of 3) and tool surfaces are dropped.
        kept = [(t, m) for t, m in zip(triangles, materials) if m is not None and np.size(t) and np.size(t) % 3 == 0]
        if not kept:
            raise ValueError("aucun triangle")
        triangles, materials = zip(*kept)
        used, tris = submesh_part(triangles)
        verts = np.asarray(mh.m_Vertices, dtype=np.float32).reshape(-1, 3)[used]
        attrs = Attributes(POSITION=self.blob.add(mirror_vec(verts), FLOAT, "VEC3", 34962, minmax=True))
        if mh.m_Normals:
            normals = np.asarray(mh.m_Normals, dtype=np.float32).reshape(len(mh.m_Vertices), -1)[:, :3]  # some are xyzw
            attrs.NORMAL = self.blob.add(mirror_vec(normals[used]),
                                         FLOAT, "VEC3", 34962)
        if mh.m_UV0:
            uv = np.array(mh.m_UV0, dtype=np.float32).reshape(-1, 2)[used]
            uv[:, 1] = 1 - uv[:, 1]
            attrs.TEXCOORD_0 = self.blob.add(uv, FLOAT, "VEC2", 34962)
        prims = []
        for t, mat in zip(tris, materials):
            idx = t[:, ::-1].astype(np.uint32).reshape(-1)
            prims.append(Primitive(attributes=attrs, indices=self.blob.add(idx, UINT, "SCALAR", 34963), material=mat))
        self.g.meshes.append(Mesh(primitives=prims))
        return len(self.g.meshes) - 1

    def add_renderer(self, name, mr, mf, world):
        mesh = mf.m_Mesh.read()
        key, (mh, tris) = self.handler(mesh)
        mats = [self.material(m) for m in mr.m_Materials] or [self.material(None)]
        batch = mr.m_StaticBatchInfo
        if batch.subMeshCount:
            first, count = batch.firstSubMesh, batch.subMeshCount
            part = tris[first:first + count]
            mesh_index = self.add_part(mh, part, [mats[min(i, len(mats) - 1)] for i in range(len(part))])
            matrix = None  # combined mesh: vertices already in world space
        else:
            mkey = (key, tuple(mats))
            if mkey not in self.meshes:
                self.meshes[mkey] = self.add_part(mh, tris, [mats[min(i, len(mats) - 1)] for i in range(len(tris))])
            mesh_index = self.meshes[mkey]
            matrix = to_gltf_matrix(world)
        self.g.nodes.append(Node(name=name, mesh=mesh_index, matrix=matrix))
        self.g.scenes[0].nodes.append(len(self.g.nodes) - 1)

    def save(self, path):
        self.g.buffers.append(Buffer(byteLength=len(self.blob.data)))
        self.g.set_binary_blob(bytes(self.blob.data))
        self.g.save_binary(path)
        return len(self.blob.data)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("data_dir"); ap.add_argument("level"); ap.add_argument("out")
    ap.add_argument("--skip", action="append", default=[]); ap.add_argument("--max-tex", type=int, default=1024)
    a = ap.parse_args()
    env = load_env(a.data_dir)
    w = LevelWriter(a.max_tex)
    objects = list(scene_objects(env, a.level, set(a.skip)))
    renderers = scene_renderers(objects)
    for name, mr, mf, world in renderers:
        try:
            w.add_renderer(name, mr, mf, world)
        except Exception as e:  # one unreadable mesh must not lose the whole level
            print(f"ignoré {name}: {e}")
    spawn = scene_spawn(objects)
    if spawn is not None:  # empty node the game teleports the player to
        w.g.nodes.append(Node(name="Spawn", translation=mirror_vec(spawn)[0].tolist()))
        w.g.scenes[0].nodes.append(len(w.g.nodes) - 1)
    size = w.save(a.out)
    print(f"{a.level}: {len(renderers)} objets, {len(w.g.meshes)} maillages, {len(w.g.textures)} textures "
          f"-> {a.out} ({size / 1e6:.1f} MB), départ {None if spawn is None else spawn.round(2).tolist()}")


if __name__ == "__main__":
    main()
