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
