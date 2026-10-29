"""Ren'Py RPA-3.0 archives (Goddess Whim keeps its sounds in one)."""
import pickle
import sys
import zlib
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import extract_rpa as rpa  # noqa: E402

KEY = 0x42424242


def make_rpa(path, files):
    """Writes files {name: bytes} the way Ren'Py does: data, then the obfuscated zlib'd pickle index."""
    body, index, offset = b"", {}, 34
    for name, data in files.items():
        index[name] = [(offset ^ KEY, len(data) ^ KEY, b"")]
        body += data
        offset += len(data)
    head = f"RPA-3.0 {offset:016x} {KEY:08x}\n".encode()
    assert len(head) == 34
    path.write_bytes(head + body + zlib.compress(pickle.dumps(index)))


def test_index_gives_offsets_and_lengths(tmp_path):
    arc = tmp_path / "a.rpa"
    make_rpa(arc, {"audio/a.ogg": b"AAAA", "images/b.webp": b"BB"})
    idx = rpa.read_index(arc)
    assert idx["audio/a.ogg"] == (34, 4, b"")
    assert idx["images/b.webp"] == (38, 2, b"")


def test_index_with_code_in_the_pickle_is_refused(tmp_path):
    arc = tmp_path / "evil.rpa"
    payload = zlib.compress(pickle.dumps(print))
    arc.write_bytes(f"RPA-3.0 {34:016x} {KEY:08x}\n".encode() + payload)
    with pytest.raises(pickle.UnpicklingError):
        rpa.read_index(arc)


def test_sounds_are_sorted_by_kind_with_slug_names(tmp_path):
    arc = tmp_path / "a.rpa"
    make_rpa(arc, {"audio/Fun_in_Kyoto.ogg": b"M", "audio/ambient/The Music Box.ogg": b"A",
                   "audio/effect/buttons/sfx_button1.ogg": b"E", "audio/h_effect/slurp_1.ogg": b"H",
                   "images/x.webp": b"I"})
    rpa.extract_sounds(arc, tmp_path / "out")
    got = sorted(p.relative_to(tmp_path / "out").as_posix() for p in (tmp_path / "out").rglob("*.ogg"))
    assert got == ["adult/slurp_1.ogg", "ambient/the_music_box.ogg", "effect/sfx_button1.ogg", "music/fun_in_kyoto.ogg"]
    assert (tmp_path / "out/music/fun_in_kyoto.ogg").read_bytes() == b"M"
