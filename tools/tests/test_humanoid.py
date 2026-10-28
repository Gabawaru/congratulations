"""Humanoid muscle clips -> bone rotations (UFN animates every character this way)."""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import humanoid as h  # noqa: E402

I = np.array([0.0, 0.0, 0.0, 1.0])
RIGHT_ANGLE = np.pi / 2


def axis_angle(axis, angle):
    return np.append(np.array(axis, dtype=float) * np.sin(angle / 2), np.cos(angle / 2))


def same_rotation(a, b):
    return abs(abs(np.dot(h.qnormalize(a), h.qnormalize(b))) - 1) < 1e-6


def plain_axes():
    return {"pre": I, "post": I, "sgn": np.ones(3), "min": -np.full(3, RIGHT_ANGLE), "max": np.full(3, RIGHT_ANGLE)}


def test_every_unity_muscle_has_a_bone_and_axis():
    assert len(h.MUSCLES) == 95
    assert h.MUSCLES["Left Arm Down-Up"] == ("LeftUpperArm", 2)
    assert h.MUSCLES["RightHand.Index.1 Stretched"] == ("RightIndex1", 2)
    assert h.MUSCLES["Spine Twist Left-Right"] == ("Spine", 0)


def test_full_muscle_reaches_the_limit_on_its_axis():
    assert same_rotation(h.axes_unproject(plain_axes(), [0, 0, 1]), axis_angle([0, 0, 1], RIGHT_ANGLE))
    assert same_rotation(h.axes_unproject(plain_axes(), [0.5, 0, 0]), axis_angle([1, 0, 0], RIGHT_ANGLE / 2))


def test_negative_muscle_uses_the_min_limit():
    axes = dict(plain_axes(), min=np.array([0, 0, -0.2]))
    assert same_rotation(h.axes_unproject(axes, [0, 0, -1]), axis_angle([0, 0, 1], -0.2))


def test_zero_muscles_give_the_axes_rest_rotation():
    pre, post = axis_angle([0, 1, 0], 0.3), axis_angle([1, 0, 0], 0.7)
    axes = dict(plain_axes(), pre=pre, post=post)
    assert same_rotation(h.axes_unproject(axes, [0, 0, 0]), h.qmul(pre, h.qconj(post)))


def tiny_avatar():
    """Hips with two legs and, through a spine, two arms: symmetric, all at rest identity."""
    def node(i, parent, t, axes=True):
        return {"id": 100 + i, "parent": parent, "axes": plain_axes() if axes else None, "t": np.array(t, float), "q": I}
    nodes = [node(0, -1, [0, 0, 0], axes=False), node(1, 0, [0, 1, 0]), node(2, 1, [-0.2, 0, 0]),
             node(3, 1, [0.2, 0, 0]), node(4, 1, [0, 0.5, 0]), node(5, 4, [-0.2, 0, 0]), node(6, 4, [0.2, 0, 0])]
    bones = {"Hips": 1, "LeftUpperLeg": 2, "RightUpperLeg": 3, "Spine": 4, "LeftUpperArm": 5, "RightUpperArm": 6}
    mass = {"Hips": 0.5, "LeftUpperLeg": 0.1, "RightUpperLeg": 0.1, "Spine": 0.1, "LeftUpperArm": 0.1, "RightUpperArm": 0.1}
    com = sum(np.array(p) * m for p, m in (([0, 1, 0], 0.5), ([-0.2, 1, 0], 0.1), ([0.2, 1, 0], 0.1),
                                            ([0, 1.5, 0], 0.1), ([-0.2, 1.5, 0], 0.1), ([0.2, 1.5, 0], 0.1)))
    return {"nodes": nodes, "bones": bones, "mass": mass, "scale": 1.0, "root_t": com, "root_q": I}


def test_body_rotation_turns_the_hips():
    av = tiny_avatar()
    turn = axis_angle([0, 1, 0], RIGHT_ANGLE)
    curves = {f"RootQ.{c}": np.array([turn["xyzw".index(c)]]) for c in "xyzw"}
    curves.update({f"RootT.{c}": np.array([av["root_t"]["xyz".index(c)]]) for c in "xyz"})
    hips = h.pose_tracks(av, curves, 1)[101]
    assert same_rotation(hips["rotation"][0], turn)
    assert np.allclose(hips["translation"][0], [0, 1, 0])


def test_body_position_moves_the_hips_scaled():
    av = dict(tiny_avatar(), scale=2.0)
    curves = {"RootT.x": np.array([1.0]), "RootT.y": np.array([av["root_t"][1] / 2]), "RootT.z": np.array([0.0])}
    assert np.allclose(h.pose_tracks(av, curves, 1)[101]["translation"][0], [2, 1, 0])


def test_muscle_curve_rotates_its_bone_only():
    av = tiny_avatar()
    out = h.pose_tracks(av, {"Spine Front-Back": np.array([0.0, 1.0])}, 2)
    assert same_rotation(out[104]["rotation"][1], axis_angle([0, 0, 1], RIGHT_ANGLE))
    assert same_rotation(out[104]["rotation"][0], I)
    assert same_rotation(out[102]["rotation"][1], I)
