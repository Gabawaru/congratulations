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
