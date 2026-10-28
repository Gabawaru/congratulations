"""Unity hides objects with a zero scale; Godot cannot build a bone from a zero basis."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import unity2gltf as u  # noqa: E402


def test_zero_scale_becomes_tiny_keeping_sign():
    assert u.safe_scale([0.0, 1.0, -0.0]) == [u.TINY_SCALE, 1.0, u.TINY_SCALE]
    assert u.safe_scale([2.0, -1.5, 0.5]) == [2.0, -1.5, 0.5]
