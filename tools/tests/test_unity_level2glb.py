"""Unity scene decor -> glb: transforms and cutting submeshes out of Unity's combined meshes."""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import unity_level2glb as lv  # noqa: E402


def test_trs_matrix_rotates_then_scales_then_moves():
    half_turn_y = [0.0, 1.0, 0.0, 0.0]  # 180 degrees around Y
    m = lv.trs_matrix([1, 2, 3], half_turn_y, [2, 2, 2])
    assert np.allclose(m @ [1, 0, 0, 1], [-1, 2, 3, 1])


def test_gltf_matrix_mirrors_x_like_the_vertices():
    m = lv.trs_matrix([5, 0, 0], [0, 0, 0, 1], [1, 1, 1])
    g = np.array(lv.to_gltf_matrix(m)).reshape(4, 4).T  # column-major
    assert np.allclose(g @ [-1, 0, 0, 1], [-6, 0, 0, 1])  # mirrored point, mirrored translation


def test_submesh_part_keeps_only_used_vertices_and_remaps():
    used, tris = lv.submesh_part([[[4, 5, 6]], [[6, 5, 9], [9, 4, 6]]])
    assert used.tolist() == [4, 5, 6, 9]
    assert tris[0].tolist() == [[0, 1, 2]]
    assert tris[1].tolist() == [[2, 1, 3], [3, 0, 2]]
