"""Tests for tools/import_character.py (catalog upsert and firm-limit blocklist)."""
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import import_character as ic  # noqa: E402


def entry(id_, name):
    return {"id": id_, "name": name, "kind": "character", "glb": f"res://assets/characters/{id_}/{id_}.glb",
            "shape": None, "size": [0.7, 1.75, 0.7], "animations": [], "idle": None, "tags": [],
            "child": False, "source": "test"}


def test_upsert_adds_then_replaces(tmp_path):
    catalog = tmp_path / "catalog.json"
    catalog.write_text(json.dumps([{"id": "crate", "name": "Caisse", "kind": "prop"}]), encoding="utf-8")
    ic.upsert_entry(str(catalog), entry("bonfie", "Bonfie v1"))
    ic.upsert_entry(str(catalog), entry("bonfie", "Bonfie v2"))
    data = json.loads(catalog.read_text(encoding="utf-8"))
    assert [e["id"] for e in data] == ["crate", "bonfie"]
    assert data[1]["name"] == "Bonfie v2"


def test_blocklisted_clip_is_refused(tmp_path):
    blocklist = tmp_path / "blocklist.txt"
    blocklist.write_text("# firm limits\nCONTEN FEXA NO QUIERE!\n", encoding="utf-8")
    with pytest.raises(SystemExit, match="refusé : limite ferme"):
        ic.check_blocklist(["SALUDO Bonfie edit", "CONTEN FEXA NO QUIERE!"], str(blocklist))
    ic.check_blocklist(["SALUDO Bonfie edit"], str(blocklist))  # allowed clips pass


def test_clip_of_blocklisted_controller_is_refused(tmp_path):
    # A blocklist line can name a controller: its clips (from an inventory) are refused too.
    blocklist = tmp_path / "blocklist.txt"
    blocklist.write_text("CONTEN FEXA NO QUIERE!\n", encoding="utf-8")
    inventory = tmp_path / "inventory.md"
    inventory.write_text("## CONTEN FEXA NO QUIERE!  -  used by: X\n- clips: FEXA_NO_BAILA! (4.65s), NADA (1.0s)\n"
                         "## Bonfie  -  used by: Y\n- clips: SALUDO Bonfie edit (3.8s)\n", encoding="utf-8")
    with pytest.raises(SystemExit, match="refusé : limite ferme"):
        ic.check_blocklist(["FEXA_NO_BAILA!"], str(blocklist), [str(inventory)])
    ic.check_blocklist(["SALUDO Bonfie edit"], str(blocklist), [str(inventory)])


def test_convert_command_uses_absolute_paths(tmp_path, monkeypatch):
    # The converter runs with cwd=tools/, so a path relative to the caller's cwd must be resolved first.
    monkeypatch.chdir(tmp_path)
    cmd = ic.convert_command("game_Data", "level9", 2840, Path("out.glb"), ["Body"], [Path("a.anim.yaml")])
    assert Path(cmd[cmd.index("level9") - 1]) == (tmp_path / "game_Data").resolve()
    assert Path(cmd[cmd.index("level9") + 2]).is_absolute()
    assert Path(cmd[cmd.index("--anim") + 1]).is_absolute()


def test_convert_command_parent_scale_only_when_asked():
    plain = ic.convert_command("game_Data", "level23", 463, Path("out.glb"), [], [])
    scaled = ic.convert_command("game_Data", "level23", 463, Path("out.glb"), [], [], parent_scale=True)
    assert "--parent-scale" not in plain and "--parent-scale" in scaled
