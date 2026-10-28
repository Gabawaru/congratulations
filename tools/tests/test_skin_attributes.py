import sys
from pathlib import Path
import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from unity2gltf import skin_attributes


def test_two_influences_are_padded_without_changing_bindings():
    joints, weights = skin_attributes([[7, 2], [3, 1]], [[0.75, 0.25], [0, 0]], 2)
    assert joints.tolist() == [[7, 2, 0, 0], [3, 1, 0, 0]]
    np.testing.assert_allclose(weights, [[0.75, 0.25, 0, 0], [1, 0, 0, 0]])


def test_more_than_four_influences_keep_the_strongest():
    joints, weights = skin_attributes([[0, 1, 2, 3, 4]], [[0.05, 0.2, 0.1, 0.25, 0.4]], 1)
    assert joints.tolist() == [[4, 3, 1, 2]]
    np.testing.assert_allclose(weights.sum(1), [1])


@pytest.mark.parametrize('indices,weights', [([[0, 1]], [[1]]), ([[0, -1]], [[0.5, 0.5]]), ([[0]], [[float('nan')]])])
def test_invalid_skin_is_rejected(indices, weights):
    with pytest.raises(ValueError):
        skin_attributes(indices, weights, 1)


def test_mesh_without_skin_channel_is_bound_rigidly_to_first_bone():
    # Rigid pieces (Bonfie croseneu "Body.008") carry no per-vertex weights: UnityPy gives None.
    joints, weights = skin_attributes(None, None, 3)
    assert joints.tolist() == [[0, 0, 0, 0]] * 3
    np.testing.assert_allclose(weights, [[1, 0, 0, 0]] * 3)


def test_single_influence_without_weights_means_full_weight():
    # Bonfie croseneu "Body.008": one bone index per vertex and no weights (Unity implies 1.0).
    joints, weights = skin_attributes([5, 9, 5], None, 3)
    assert joints.tolist() == [[5, 0, 0, 0], [9, 0, 0, 0], [5, 0, 0, 0]]
    np.testing.assert_allclose(weights, [[1, 0, 0, 0]] * 3)


def test_missing_bone_references_fall_back_to_the_skeleton_root():
    from unity2gltf import bone_nodes

    class Ref:
        def __init__(self, path_id):
            self.path_id = path_id
    nodes = bone_nodes([Ref(10), Ref(0), Ref(30)], lambda r: {10: 1, 30: 3}[r.path_id])
    assert nodes == [1, 1, 3]  # the null bone follows the first real one (skeleton root)
