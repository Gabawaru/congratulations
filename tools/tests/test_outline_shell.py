"""Unity in-model outlines (an inflated shell painted with a tiny plain black texture) are dropped:
drawn with normal culling they would cover the body; the game's toon shader outlines instead."""
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import unity2gltf as u  # noqa: E402


def test_tiny_plain_black_texture_is_an_outline_shell():
    assert u.is_outline_texture(Image.new("RGBA", (16, 16), (0, 0, 0, 255)))


def test_real_textures_are_not_shells():
    assert not u.is_outline_texture(Image.new("RGBA", (2048, 2048), (0, 0, 0, 255)))  # big dark atlas
    small = Image.new("RGBA", (16, 16), (0, 0, 0, 255))
    small.putpixel((3, 3), (200, 10, 10, 255))
    assert not u.is_outline_texture(small)
