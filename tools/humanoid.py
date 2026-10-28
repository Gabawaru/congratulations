"""Unity Humanoid clips -> bone rotations.

A Humanoid clip stores no bone transforms: it stores muscle values (-1..1 per degree of freedom of
each human bone) and the body pose (RootT/RootQ: centre of mass and orientation). The Avatar of
the character holds what turns them back into its own skeleton: per bone, the axes (pre/post
rotations, signs, angle limits) and the default human pose. All maths here are in Unity space
(left-handed, quaternions x,y,z,w); unity2gltf mirrors the result like any other rotation curve.
"""
import numpy as np

# Human bones in Mecanim order (Avatar.m_Human.m_HumanBoneIndex), then the 15 bones of a hand.
BODY_BONES = ["Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot",
              "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftUpperArm",
              "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand", "LeftToes", "RightToes",
              "LeftEye", "RightEye", "Jaw"]
FINGERS = ["Thumb", "Index", "Middle", "Ring", "Little"]


def _muscle_table():
    """Muscle name -> (bone name, axis). Axis 0 is the twist (x), 1 and 2 the two swings (y, z)."""
    t = {}
    for part, bone in (("Spine", "Spine"), ("Chest", "Chest"), ("UpperChest", "UpperChest")):
        t[f"{part} Twist Left-Right"], t[f"{part} Left-Right"], t[f"{part} Front-Back"] = \
            (bone, 0), (bone, 1), (bone, 2)
    for part in ("Neck", "Head"):
        t[f"{part} Turn Left-Right"], t[f"{part} Tilt Left-Right"], t[f"{part} Nod Down-Up"] = \
            (part, 0), (part, 1), (part, 2)
    t["Jaw Left-Right"], t["Jaw Close"] = ("Jaw", 1), ("Jaw", 2)
    for s in ("Left", "Right"):
        t[f"{s} Eye In-Out"], t[f"{s} Eye Down-Up"] = (f"{s}Eye", 1), (f"{s}Eye", 2)
        t[f"{s} Upper Leg Twist In-Out"], t[f"{s} Upper Leg In-Out"], t[f"{s} Upper Leg Front-Back"] = \
            (f"{s}UpperLeg", 0), (f"{s}UpperLeg", 1), (f"{s}UpperLeg", 2)
        t[f"{s} Lower Leg Twist In-Out"], t[f"{s} Lower Leg Stretch"] = (f"{s}LowerLeg", 0), (f"{s}LowerLeg", 2)
        t[f"{s} Foot Twist In-Out"], t[f"{s} Foot Up-Down"] = (f"{s}Foot", 1), (f"{s}Foot", 2)
        t[f"{s} Toes Up-Down"] = (f"{s}Toes", 2)
        t[f"{s} Shoulder Front-Back"], t[f"{s} Shoulder Down-Up"] = (f"{s}Shoulder", 1), (f"{s}Shoulder", 2)
        t[f"{s} Arm Twist In-Out"], t[f"{s} Arm Front-Back"], t[f"{s} Arm Down-Up"] = \
            (f"{s}UpperArm", 0), (f"{s}UpperArm", 1), (f"{s}UpperArm", 2)
        t[f"{s} Forearm Twist In-Out"], t[f"{s} Forearm Stretch"] = (f"{s}LowerArm", 0), (f"{s}LowerArm", 2)
        t[f"{s} Hand In-Out"], t[f"{s} Hand Down-Up"] = (f"{s}Hand", 1), (f"{s}Hand", 2)
        for f in FINGERS:
            t[f"{s}Hand.{f}.Spread"] = (f"{s}{f}1", 1)
            for k in (1, 2, 3):
                t[f"{s}Hand.{f}.{k} Stretched"] = (f"{s}{f}{k}", 2)
    return t


MUSCLES = _muscle_table()


def qmul(a, b):
    """Hamilton product of quaternion arrays (..., 4) stored x,y,z,w."""
    ax, ay, az, aw = np.moveaxis(np.asarray(a, dtype=np.float64), -1, 0)
    bx, by, bz, bw = np.moveaxis(np.asarray(b, dtype=np.float64), -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by,
                     aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw,
                     aw * bw - ax * bx - ay * by - az * bz], axis=-1)


def qconj(q):
    q = np.array(q, dtype=np.float64)
    q[..., :3] *= -1
    return q


def qnormalize(q):
    q = np.asarray(q, dtype=np.float64)
    return q / np.linalg.norm(q, axis=-1, keepdims=True)


def qrotate(q, v):
    """Rotates vectors (..., 3) by quaternions (..., 4)."""
    v4 = np.concatenate([np.asarray(v, dtype=np.float64), np.zeros(np.shape(v)[:-1] + (1,))], axis=-1)
    return qmul(qmul(q, v4), qconj(q))[..., :3]


def qfrom_basis(right, up, front):
    """Quaternion of the rotation whose columns are the three (orthonormal) axes."""
    m = np.stack([right, up, front], axis=-1)
    w = np.sqrt(np.maximum(0.0, 1.0 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = np.sqrt(np.maximum(0.0, 1.0 + m[0, 0] - m[1, 1] - m[2, 2])) / 2
    y = np.sqrt(np.maximum(0.0, 1.0 - m[0, 0] + m[1, 1] - m[2, 2])) / 2
    z = np.sqrt(np.maximum(0.0, 1.0 - m[0, 0] - m[1, 1] + m[2, 2])) / 2
    x, y, z = np.copysign(x, m[2, 1] - m[1, 2]), np.copysign(y, m[0, 2] - m[2, 0]), np.copysign(z, m[1, 0] - m[0, 1])
    return qnormalize(np.array([x, y, z, w]))


def zyroll_to_quat(v):
    """Mecanim's twist/swing parametrisation: v = tan(angle/2) per axis (x twist, y and z swing)."""
    x, y, z = np.moveaxis(np.asarray(v, dtype=np.float64), -1, 0)
    return qnormalize(np.stack([x, y + x * z, z - x * y, np.ones_like(x)], axis=-1))


def axes_unproject(axes, muscles):
    """Local rotation of a bone for muscle values (..., 3) in -1..1 (Mecanim AxesUnproject)."""
    m = np.asarray(muscles, dtype=np.float64)
    angle = np.where(m < 0, -m * axes["min"], m * axes["max"])
    roll = zyroll_to_quat(np.tan(angle * axes["sgn"] / 2))
    return qnormalize(qmul(qmul(axes["pre"], roll), qconj(axes["post"])))


def _vec(d, keys="xyz"):
    return np.array([d[k] for k in keys], dtype=np.float64)


def load_avatar(avatar):
    """The parts of an Avatar (UnityPy parse_as_dict) the pose needs. Human skeleton nodes come
    parents first; their ids are Unity's CRC32 of the node path under the Animator."""
    human = avatar["m_Avatar"]["m_Human"]["data"]
    sk = human["m_Skeleton"]["data"]
    pose = human["m_SkeletonPose"]["data"]["m_X"]
    nodes = []
    for i, (n, node_id) in enumerate(zip(sk["m_Node"], sk["m_ID"])):
        axes = None
        if n["m_AxesId"] >= 0:
            a = sk["m_AxesArray"][n["m_AxesId"]]
            axes = {"pre": _vec(a["m_PreQ"], "xyzw"), "post": _vec(a["m_PostQ"], "xyzw"), "sgn": _vec(a["m_Sgn"]),
                    "min": _vec(a["m_Limit"]["m_Min"]), "max": _vec(a["m_Limit"]["m_Max"])}
        nodes.append({"id": node_id, "parent": n["m_ParentId"], "axes": axes,
                      "t": _vec(pose[i]["t"]), "q": _vec(pose[i]["q"], "xyzw")})
    bones = {name: i for name, i in zip(BODY_BONES, human["m_HumanBoneIndex"]) if i >= 0}
    for side, hand, present in (("Left", "m_LeftHand", human["m_HasLeftHand"]),
                                ("Right", "m_RightHand", human["m_HasRightHand"])):
        if present:
            for k, i in enumerate(human[hand]["data"]["m_HandBoneIndex"]):
                if i >= 0:
                    bones[f"{side}{FINGERS[k // 3]}{k % 3 + 1}"] = i
    return {"nodes": nodes, "bones": bones, "scale": human["m_Scale"],
            "mass": {name: m for name, m in zip(BODY_BONES, human["m_HumanBoneMass"])},
            "root_t": _vec(human["m_RootX"]["t"]), "root_q": _vec(human["m_RootX"]["q"], "xyzw")}


def _globals(av, local_q, hips_t, hips_q):
    """Global (Animator-space) positions/rotations of the human nodes under the hips."""
    nodes, hips = av["nodes"], av["bones"]["Hips"]
    gt, gq = {hips: hips_t}, {hips: hips_q}
    for i, n in enumerate(nodes):
        p = n["parent"]
        if i != hips and p in gt:
            gt[i] = gt[p] + qrotate(gq[p], np.broadcast_to(n["t"], gt[p].shape))
            gq[i] = qmul(gq[p], local_q[i])
    return gt, gq


def _body(av, gt):
    """Mecanim's body pose: centre of mass of the human bones, and orientation from the hips and
    shoulders (up: legs centre to arms centre; right: left to right legs and arms)."""
    b = av["bones"]
    com = sum(gt[b[name]] * m for name, m in av["mass"].items() if name in b and m)
    leg_l, leg_r, arm_l, arm_r = (gt[b[n]] for n in ("LeftUpperLeg", "RightUpperLeg", "LeftUpperArm", "RightUpperArm"))
    up = (arm_l + arm_r - leg_l - leg_r) / 2
    up /= np.linalg.norm(up, axis=-1, keepdims=True)
    right = (leg_r - leg_l) + (arm_r - arm_l)
    right -= up * np.sum(right * up, axis=-1, keepdims=True)
    right /= np.linalg.norm(right, axis=-1, keepdims=True)
    front = np.cross(right, up)
    q = np.stack([qfrom_basis(r, u, f) for r, u, f in zip(right.reshape(-1, 3), up.reshape(-1, 3), front.reshape(-1, 3))])
    return com, q.reshape(right.shape[:-1] + (4,))


def pose_tracks(av, curves, frames):
    """Muscle curves (name -> values per frame) -> Unity local rotations per human node id, plus
    the hips' Animator-space position and rotation (caller makes them local to the hips' parent).
    Missing muscles stay at 0; nodes without axes keep their default pose."""
    nodes, bones = av["nodes"], av["bones"]
    angles = {i: np.zeros((frames, 3)) for i in range(len(nodes))}
    for name, values in curves.items():
        if name in MUSCLES and MUSCLES[name][0] in bones:
            bone, axis = MUSCLES[name]
            angles[bones[bone]][:, axis] = values
    hips = bones["Hips"]
    human = set(bones.values()) - {hips}
    local_q = {i: axes_unproject(n["axes"], angles[i]) if i in human and n["axes"] else np.tile(n["q"], (frames, 1))
               for i, n in enumerate(nodes)}
    # Body pose of this frame's limbs with the hips at the origin, unrotated.
    gt, _ = _globals(av, local_q, np.zeros((frames, 3)), np.tile([0.0, 0.0, 0.0, 1.0], (frames, 1)))
    com, body_q = _body(av, gt)
    # Mecanim's own centre differs slightly from this mass sum: the default pose calibrates it.
    t_local_q = {i: np.tile(n["q"], (1, 1)) for i, n in enumerate(nodes)}
    path, i = [], hips
    while i >= 0:
        path.append(i); i = nodes[i]["parent"]
    h_t, h_q = np.zeros(3), np.array([0.0, 0.0, 0.0, 1.0])
    for i in reversed(path):
        h_t, h_q = h_t + qrotate(h_q, nodes[i]["t"]), qmul(h_q, nodes[i]["q"])
    gt0, _ = _globals(av, t_local_q, np.zeros((1, 3)), np.array([[0.0, 0.0, 0.0, 1.0]]))
    com0, q0 = _body(av, gt0)
    world_q0 = qmul(h_q, q0[0])
    offset = qrotate(qconj(world_q0), av["root_t"] - (h_t + qrotate(h_q, com0[0])))
    root_t = np.stack([curves.get(f"RootT.{c}", np.full(frames, av["root_t"]["xyz".index(c)] / av["scale"]))
                       for c in "xyz"], axis=-1) * av["scale"]
    root_q = qnormalize(np.stack([curves.get(f"RootQ.{c}", np.full(frames, av["root_q"]["xyzw".index(c)]))
                                  for c in "xyzw"], axis=-1))
    hips_q = qmul(root_q, qconj(body_q))
    hips_t = root_t - qrotate(root_q, offset) - qrotate(hips_q, com)
    out = {nodes[i]["id"]: {"rotation": local_q[i]} for i in human if nodes[i]["axes"]}
    out[nodes[hips]["id"]] = {"rotation": hips_q, "translation": hips_t}
    return out
