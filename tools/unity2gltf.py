"""Convert a Unity character (skinned meshes + skeleton + textures + AssetRipper .anim YAML) to .glb.

Usage:
  python -I unity2gltf.py <game _Data dir> <assets file> <GameObject path id> <out.glb>
         --mesh <relative path> [--mesh ...] [--anim <clip.yaml> ...]

Unity is left-handed (X right, Y up, Z forward), glTF right-handed: X is mirrored on every
position, rotation, matrix and the triangle winding is reversed. Animation curves are Unity
Hermite keyframes, resampled at the clip's sample rate.
"""
import argparse
import io
import re
import sys

import numpy as np
import yaml
from pygltflib import (GLTF2, Accessor, Animation, AnimationChannel, AnimationChannelTarget,
                       AnimationSampler, Asset, Attributes, Buffer, BufferView, Image, Material,
                       Mesh, Node, PbrMetallicRoughness, Primitive, Scene, Skin, Texture,
                       TextureInfo)
from UnityPy.helpers.MeshHelper import MeshHandler

sys.path.insert(0, ".")
import humanoid  # noqa: E402
from unity_char import component, find_gameobject, load_env, mesh_node_name, path_hash, walk

FLOAT, USHORT, UINT = 5126, 5123, 5125
S = np.diag([-1.0, 1.0, 1.0, 1.0])  # mirror X


class Blob:
    """Accumulates binary data and accessors for the single glTF buffer."""

    def __init__(self, gltf):
        self.g, self.data = gltf, bytearray()

    def add(self, array, comp, type_, target=None, minmax=False):
        array = np.ascontiguousarray(array)
        while len(self.data) % 4:
            self.data.append(0)
        off = len(self.data)
        self.data += array.tobytes()
        self.g.bufferViews.append(BufferView(buffer=0, byteOffset=off, byteLength=array.nbytes, target=target))
        acc = Accessor(bufferView=len(self.g.bufferViews) - 1, componentType=comp, count=len(array), type=type_)
        if minmax:
            acc.min = np.atleast_1d(array.min(0)).tolist()  # glTF wants arrays, also for SCALAR
            acc.max = np.atleast_1d(array.max(0)).tolist()
        self.g.accessors.append(acc)
        return len(self.g.accessors) - 1

    def add_bytes(self, raw, mime):
        while len(self.data) % 4:
            self.data.append(0)
        off = len(self.data)
        self.data += raw
        self.g.bufferViews.append(BufferView(buffer=0, byteOffset=off, byteLength=len(raw)))
        self.g.images.append(Image(bufferView=len(self.g.bufferViews) - 1, mimeType=mime))
        return len(self.g.images) - 1


def mirror_vec(v):
    v = np.array(v, dtype=np.float32).reshape(-1, 3)
    v[:, 0] *= -1
    return v


def mirror_quat(q):
    x, y, z, w = q
    return [x, -y, -z, w]


def bone_nodes(refs, lookup):
    """glTF node per skin bone. A null reference (bone deleted in the game, still listed by the
    renderer) follows the first real bone, the skeleton root, instead of failing."""
    nodes = [lookup(r) if r.path_id else None for r in refs]
    root = next((n for n in nodes if n is not None), 0)
    return [root if n is None else n for n in nodes]


def skin_attributes(indices, weights, vertex_count):
    if not indices and not weights:
        # Rigid piece without a skin channel: every vertex follows the first bone.
        joints = np.zeros((vertex_count, 4), dtype=np.uint16)
        values = np.zeros((vertex_count, 4), dtype=np.float32)
        values[:, 0] = 1
        return joints, values
    joints = np.asarray(indices).reshape(vertex_count, -1)
    if weights is None:
        # Indices without weights: each listed influence carries the full weight (Unity's
        # single-bone skin); normalisation below spreads it if several are listed.
        weights = np.ones(joints.shape, dtype=np.float32)
    values = np.asarray(weights, dtype=np.float32).reshape(vertex_count, -1)
    if joints.shape != values.shape or not np.isfinite(values).all() or (values < 0).any() \
            or (joints < 0).any() or (joints > 65535).any():
        raise ValueError("Invalid skin joints or weights")
    if joints.shape[1] > 4:
        strongest = np.argsort(-values, axis=1)[:, :4]
        joints = np.take_along_axis(joints, strongest, axis=1)
        values = np.take_along_axis(values, strongest, axis=1)
    padding = 4 - joints.shape[1]
    joints = np.pad(joints, ((0, 0), (0, padding))).astype(np.uint16)
    values = np.pad(values, ((0, 0), (0, padding)))
    values[values.sum(1) == 0, 0] = 1
    values /= values.sum(1, keepdims=True)
    return joints, values


def unity_matrix(m):
    return np.array([[m.e00, m.e01, m.e02, m.e03], [m.e10, m.e11, m.e12, m.e13],
                     [m.e20, m.e21, m.e22, m.e23], [m.e30, m.e31, m.e32, m.e33]], dtype=np.float64)


TINY_SCALE = 1e-4


def safe_scale(scale):
    """Zero components (Unity's way to hide a node) become tiny: Godot cannot build a bone from a
    zero basis, while an animation that restores the scale still works."""
    return [x if abs(x) >= TINY_SCALE else TINY_SCALE for x in scale]


def is_outline_texture(img):
    """A tiny, plain black texture: the inflated-shell outline of a Unity model."""
    return img.width <= 64 and img.height <= 64 and max(img.convert("RGB").getextrema(), key=lambda e: e[1])[1] == 0


def material_image(mat):
    for name, env in mat.m_SavedProperties.m_TexEnvs if mat else []:
        if name in ("_MainTex", "_BaseMap", "_BaseColorMap") and env.m_Texture.path_id:
            return env.m_Texture.read().image
    return None


def material_texture(blob, mat, cache):
    """Base color texture of a Unity material (_MainTex / _BaseMap), as a glTF texture index."""
    if mat is None:
        return None
    for name, env in mat.m_SavedProperties.m_TexEnvs:
        if name in ("_MainTex", "_BaseMap", "_BaseColorMap") and env.m_Texture.path_id:
            tex = env.m_Texture.read()
            key = (tex.object_reader.assets_file.name, tex.object_reader.path_id)
            if key not in cache:
                png = io.BytesIO()
                tex.image.save(png, "PNG")
                img = blob.add_bytes(png.getvalue(), "image/png")
                blob.g.textures.append(Texture(source=img))
                cache[key] = len(blob.g.textures) - 1
            return cache[key]
    return None


def hermite(t, k0, k1):
    dt = k1["time"] - k0["time"]
    if dt <= 0:
        return np.array(k0["v"])
    s = (t - k0["time"]) / dt
    h00, h10 = 2 * s**3 - 3 * s**2 + 1, s**3 - 2 * s**2 + s
    h01, h11 = -2 * s**3 + 3 * s**2, s**3 - s**2
    p0, p1 = np.array(k0["v"]), np.array(k1["v"])
    m0, m1 = np.array(k0["out"]) * dt, np.array(k1["in"]) * dt
    m0 = np.where(np.isfinite(m0), m0, 0)  # infinite slopes = stepped keys
    m1 = np.where(np.isfinite(m1), m1, 0)
    return h00 * p0 + h10 * m0 + h01 * p1 + h11 * m1


def sample_curve(keys, times):
    out = []
    j = 0
    for t in times:
        while j < len(keys) - 2 and keys[j + 1]["time"] < t:
            j += 1
        if t <= keys[0]["time"] or len(keys) == 1:
            out.append(keys[0]["v"])
        elif t >= keys[-1]["time"]:
            out.append(keys[-1]["v"])
        else:
            out.append(hermite(t, keys[j], keys[j + 1]))
    return np.array(out, dtype=np.float64)


def read_clip(path):
    text = open(path, encoding="utf-8").read()
    text = re.sub(r"^%YAML.*$|^%TAG.*$|^--- !u!.*$", "", text, flags=re.M)
    clip = yaml.safe_load(text)["AnimationClip"]

    def keys(curve, comps):
        return [{"time": float(k["time"]), "v": [float(k["value"][c]) for c in comps],
                 "in": [float(k["inSlope"][c]) for c in comps], "out": [float(k["outSlope"][c]) for c in comps]}
                for k in curve["curve"]["m_Curve"]]

    tracks = []
    for kind, comps in (("m_RotationCurves", "xyzw"), ("m_PositionCurves", "xyz"), ("m_ScaleCurves", "xyz")):
        for c in clip.get(kind) or []:
            # AssetRipper gives a bone path when it could resolve it, else Unity's CRC32 of it.
            p = str(c["path"])
            tracks.append((kind, int(p) if p.isdigit() else path_hash(p), keys(c, comps)))
    for c in clip.get("m_FloatCurves") or []:
        if c.get("classID") == 95:  # Animator: a Humanoid muscle or body curve (humanoid.py)
            tracks.append(("muscle", c["attribute"], [{"time": float(k["time"]), "v": [float(k["value"])],
                                                      "in": [float(k["inSlope"])], "out": [float(k["outSlope"])]}
                                                     for k in c["curve"]["m_Curve"]]))
    info = clip["m_AnimationClipSettings"]
    return clip["m_Name"], clip.get("m_SampleRate", 30), info["m_StartTime"], info["m_StopTime"], tracks


def human_rig(nodes):
    """(avatar, path of its Animator) for the first Animator with a Humanoid avatar, else None."""
    for path, go, _ in nodes:
        animator = component(go, "Animator")
        if animator and animator.m_Avatar.path_id:
            avatar = animator.m_Avatar.deref().parse_as_dict()
            if avatar["m_Avatar"]["m_Human"]["data"]["m_Skeleton"]["data"]["m_Node"]:
                return humanoid.load_avatar(avatar), path
    return None


def relative_path(path, base):
    """path below base ("" for base itself), None when it is not under base."""
    if path == base:
        return ""
    if base == "":
        return path
    return path[len(base) + 1:] if path.startswith(base + "/") else None


def space_of(nodes, by_path, base, path):
    """Unity global (t, q, s) of the transform at path, in the space of the GameObject at base."""
    t, q, s = np.zeros(3), np.array([0.0, 0.0, 0.0, 1.0]), np.ones(3)
    parts = relative_path(path, base).split("/") if path != base else []
    for i in range(len(parts)):
        tr = nodes[by_path["/".join(([base] if base else []) + parts[:i + 1])]][2]
        p, r, sc = tr.m_LocalPosition, tr.m_LocalRotation, tr.m_LocalScale
        t = t + humanoid.qrotate(q, s * [p.x, p.y, p.z])
        q, s = humanoid.qmul(q, [r.x, r.y, r.z, r.w]), s * [sc.x, sc.y, sc.z]
    return t, q, s


def humanoid_channels(rig, nodes, by_path, muscles, frames):
    """Muscle curves -> (node index, "rotation"/"translation", Unity local values per frame)."""
    avatar, base = rig
    by_id = {}
    for i, (path, _, _) in enumerate(nodes):
        rel = relative_path(path, base)
        if rel is not None:
            by_id[path_hash(rel)] = i
    out = []
    for node_id, chans in humanoid.pose_tracks(avatar, muscles, frames).items():
        node = by_id.get(node_id)
        if node is None:
            continue
        q = chans["rotation"]
        if "translation" in chans:  # the hips, given in Animator space: made local to their parent
            parent = nodes[node][0].rsplit("/", 1)[0] if "/" in nodes[node][0] else ""
            pt, pq, ps = space_of(nodes, by_path, base, parent)
            out.append((node, "translation", humanoid.qrotate(humanoid.qconj(pq), chans["translation"] - pt) / ps))
            q = humanoid.qmul(humanoid.qconj(pq), q)
        out.append((node, "rotation", q))
    return out


def parent_scale(tr):
    """Product of the (uniform) local scales of a Transform's ancestors."""
    factor = 1.0
    while tr.m_Father.path_id:
        tr = tr.m_Father.read()
        factor *= tr.m_LocalScale.x
    return factor


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("data_dir"); ap.add_argument("assets_file"); ap.add_argument("path_id", type=int); ap.add_argument("out")
    ap.add_argument("--mesh", action="append", default=[]); ap.add_argument("--anim", action="append", default=[])
    ap.add_argument("--parent-scale", action="store_true",
                    help="also apply the scale of the object's parents in its level (a scene shrunk by its prefab)")
    a = ap.parse_args()

    env = load_env(a.data_dir)
    root = find_gameobject(env, a.assets_file, a.path_id)
    g = GLTF2(asset=Asset(generator="UFN-mod unity2gltf"), scenes=[Scene(nodes=[0])], scene=0)
    blob = Blob(g)

    # Nodes: the whole transform hierarchy, local TRS mirrored.
    nodes = list(walk(root))
    index = {}
    for i, (path, go, tr) in enumerate(nodes):
        p, r, s = tr.m_LocalPosition, tr.m_LocalRotation, tr.m_LocalScale
        g.nodes.append(Node(name=go.m_Name, translation=[-p.x, p.y, p.z], rotation=mirror_quat([r.x, r.y, r.z, r.w]),
                            scale=safe_scale([s.x, s.y, s.z])))
        index[(tr.object_reader.assets_file.name, tr.object_reader.path_id)] = i
    # The character sits at the origin facing +Z: drop where the source scene placed it, keep its scale.
    g.nodes[0].translation, g.nodes[0].rotation = [0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0]
    if a.parent_scale:
        factor = parent_scale(nodes[0][2])
        g.nodes[0].scale = [s * factor for s in g.nodes[0].scale]
    for i, (path, go, tr) in enumerate(nodes):
        kids = [index[(c.deref().assets_file.name, c.path_id)] for c in tr.m_Children]
        if kids:
            g.nodes[i].children = kids
    by_path = {path: i for i, (path, _, _) in enumerate(nodes)}
    by_hash = {path_hash(path): i for i, (path, _, _) in enumerate(nodes)}

    tex_cache = {}
    for rel in a.mesh:
        _, go, tr = nodes[by_path[rel]]
        smr = component(go, "SkinnedMeshRenderer")
        mesh = smr.m_Mesh.read()
        mh = MeshHandler(mesh)
        mh.process()
        pos = blob.add(mirror_vec(mh.m_Vertices), FLOAT, "VEC3", 34962, minmax=True)
        attrs = Attributes(POSITION=pos)
        if mh.m_Normals:
            attrs.NORMAL = blob.add(mirror_vec(mh.m_Normals), FLOAT, "VEC3", 34962)
        if mh.m_UV0:
            uv = np.array(mh.m_UV0, dtype=np.float32).reshape(-1, 2)
            uv[:, 1] = 1 - uv[:, 1]  # Unity UV origin bottom-left, glTF top-left
            attrs.TEXCOORD_0 = blob.add(uv, FLOAT, "VEC2", 34962)
        # A renderer whose mesh has no bind poses is a rigid piece: Unity draws it at its own
        # transform, so it is exported without a skin on its node.
        skinned = len(mesh.m_BindPose) > 0
        bones = []
        if skinned:
            joints, weights = skin_attributes(mh.m_BoneIndices, mh.m_BoneWeights, len(mh.m_Vertices))
            attrs.JOINTS_0 = blob.add(joints, USHORT, "VEC4", 34962)
            attrs.WEIGHTS_0 = blob.add(weights, FLOAT, "VEC4", 34962)
            # Some renderers retain extra bones that this mesh's skin never references.
            bones = bone_nodes(smr.m_Bones[:len(mesh.m_BindPose)],
                               lambda b: index[(b.deref().assets_file.name, b.path_id)])
            if len(bones) != len(mesh.m_BindPose) or joints.max() >= len(bones):
                raise ValueError("Skin references a bone without a bind pose: " + rel)
            ibm = np.array([(S @ unity_matrix(m) @ S).T for m in mesh.m_BindPose], dtype=np.float32)  # column-major
            g.skins.append(Skin(joints=bones, inverseBindMatrices=blob.add(ibm.reshape(-1, 16), FLOAT, "MAT4"),
                                skeleton=bones[0]))

        prims = []
        tris = mh.get_triangles()
        mats = [m.read() if m.path_id else None for m in smr.m_Materials]
        for si, sub in enumerate(tris):
            idx = np.array(sub, dtype=np.uint32).reshape(-1, 3)[:, ::-1]  # mirrored -> reverse winding
            mat = mats[min(si, len(mats) - 1)] if mats else None
            img = material_image(mat)
            if img is not None and is_outline_texture(img):
                continue  # in-model outline shell: drawn front-culled in Unity, it would hide the body here
            tex = material_texture(blob, mat, tex_cache)
            pbr = PbrMetallicRoughness(baseColorTexture=TextureInfo(index=tex) if tex is not None else None,
                                       metallicFactor=0.0, roughnessFactor=0.8)
            g.materials.append(Material(name=mat.m_Name if mat else f"mat{si}", pbrMetallicRoughness=pbr,
                                        alphaMode="MASK", alphaCutoff=0.5, doubleSided=False))
            prims.append(Primitive(attributes=attrs, indices=blob.add(idx.reshape(-1), UINT, "SCALAR", 34963),
                                   material=len(g.materials) - 1))
        g.meshes.append(Mesh(name=mesh.m_Name, primitives=prims))
        g.nodes[by_path[rel]].mesh = len(g.meshes) - 1
        g.nodes[by_path[rel]].name = mesh_node_name(rel)  # outfit membership survives Godot reparenting
        if skinned:
            g.nodes[by_path[rel]].skin = len(g.skins) - 1
        print(f"mesh {rel}: {len(mh.m_Vertices)} verts, {len(tris)} submeshes, {len(bones) if skinned else 'rigide'} bones")

    rig = None  # Humanoid avatar, looked up on the first muscle clip
    for clip_path in a.anim:
        name, rate, t0, t1, tracks = read_clip(clip_path)
        times = np.arange(t0, t1 + 1e-6, 1.0 / rate, dtype=np.float64)
        t_acc = blob.add((times - t0).astype(np.float32), FLOAT, "SCALAR", minmax=True)
        anim = Animation(name=name)
        for kind, h, keys in tracks:
            node = by_hash.get(h) if kind != "muscle" else None
            if node is None:
                continue
            vals = sample_curve(keys, times)
            if kind == "m_RotationCurves":
                vals /= np.linalg.norm(vals, axis=1, keepdims=True)
                vals[:, 1:3] *= -1
                prop, typ = "rotation", "VEC4"
            elif kind == "m_PositionCurves":
                vals[:, 0] *= -1
                prop, typ = "translation", "VEC3"
            else:
                prop, typ = "scale", "VEC3"
            out = blob.add(vals.astype(np.float32), FLOAT, typ)
            anim.samplers.append(AnimationSampler(input=t_acc, output=out, interpolation="LINEAR"))
            anim.channels.append(AnimationChannel(sampler=len(anim.samplers) - 1,
                                                  target=AnimationChannelTarget(node=node, path=prop)))
        muscles = {name: sample_curve(keys, times)[:, 0] for kind, name, keys in tracks if kind == "muscle"}
        if muscles:
            rig = rig if rig is not None else human_rig(nodes) or False
            for node, prop, vals in humanoid_channels(rig, nodes, by_path, muscles, len(times)) if rig else []:
                vals = np.array(vals, dtype=np.float64)
                if prop == "rotation":
                    vals[:, 1:3] *= -1
                else:
                    vals[:, 0] *= -1
                out = blob.add(vals.astype(np.float32), FLOAT, "VEC4" if prop == "rotation" else "VEC3")
                anim.samplers.append(AnimationSampler(input=t_acc, output=out, interpolation="LINEAR"))
                anim.channels.append(AnimationChannel(sampler=len(anim.samplers) - 1,
                                                      target=AnimationChannelTarget(node=node, path=prop)))
        if not anim.channels:  # a same-named clip of another object (a camera): nothing to animate here
            print(f"anim {name}: aucune piste sur ce modèle, ignorée")
            continue
        g.animations.append(anim)
        print(f"anim {name}: {len(anim.channels)} channels, {len(times)} frames @ {rate} fps")

    g.buffers.append(Buffer(byteLength=len(blob.data)))
    g.set_binary_blob(bytes(blob.data))
    g.save_binary(a.out)
    print(f"-> {a.out} ({len(blob.data) / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
