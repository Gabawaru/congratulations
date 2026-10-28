"""Tests for tools/import_characters.py (manifest-driven batch import)."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import import_characters as ic  # noqa: E402


def test_base_character_skips_scene_attachments_and_beta_rig():
    paths = ["SKINS/Body ropa", "Bonfie/Body (SOMBRA)", "mixamorig:Hips/Hips/CONTEN PITO/PP (bonfie)/PP",
             "mixamorig:Hips/Hips/Horse PP/Horse PP",
             "Beta_Surface", "SKINS/Bikini"]
    # "SOMBRA" bodies are real textured bodies (Bonfie's McRonalds outfit uses one): kept.
    assert ic.select_meshes(paths) == ["SKINS/Body ropa", "Bonfie/Body (SOMBRA)", "SKINS/Bikini"]


def test_outfits_resolve_to_exact_meshes_on_path_boundaries():
    meshes = ["Marie/Normal Body", "Marie/Normal Body/Body", "MarieCROSENEU/MarieBody.004", "Marie NSFW/Bikini"]
    out = ic.outfit_meshes({"Habillée": ["Marie"], "Croseneu": ["MarieCROSENEU"]}, meshes)
    assert out == {"Habillée": ["M__Marie_Normal_Body", "M__Marie_Normal_Body_Body"],
                   "Croseneu": ["M__MarieCROSENEU_MarieBody_004"]}


def test_blocklisted_clips_are_dropped_not_fatal(tmp_path):
    blocklist = tmp_path / "blocklist.txt"
    blocklist.write_text("FEXA_NO_BAILA!\n", encoding="utf-8")
    assert ic.allowed_clips(["Idle", "FEXA_NO_BAILA!", "Dance"], str(blocklist), []) == ["Idle", "Dance"]


def test_entry_has_outfits_and_default():
    spec = {"id": "bonfie", "name": "Bonfie", "tags": ["perso"], "default_outfit": "Habillée",
            "outfits": {"Habillée": ["SKINS/Body ropa"]}}
    e = ic.build_entry(spec, ["Idle", "Dance"], "fapnaf", ["SKINS/Body ropa"])
    assert e["kind"] == "character" and e["glb"] == "res://assets/characters/bonfie/bonfie.glb"
    assert e["animations"] == ["Idle", "Dance"] and e["idle"] == "Idle"
    assert e["outfits"] == {"Habillée": ["M__SKINS_Body_ropa"]} and e["default_outfit"] == "Habillée"
    assert e["child"] is False


def test_hidden_meshes_are_sombra_bodies_and_listed_accessories():
    meshes = ["SKINS/Body ropa", "Bonfie/Body (SOMBRA)", "Head/CUERNOS CONTEN/CUERNO1/Cylinder", "Head/Tongue/Tongue"]
    spec = {"id": "b", "name": "B", "outfits": {"Habillée": ["SKINS/Body ropa"]}, "hidden": ["Head/CUERNOS CONTEN"]}
    e = ic.build_entry(spec, [], "fapnaf", meshes)
    assert e["hidden"] == ["M__Bonfie_Body__SOMBRA_", "M__Head_CUERNOS_CONTEN_CUERNO1_Cylinder"]


def test_beta_rig_is_kept_when_it_is_the_only_model():
    # The endoskeleton's visible model *is* the Mixamo Beta rig.
    assert ic.select_meshes(["Beta_Surface", "Beta_Joints"]) == ["Beta_Surface", "Beta_Joints"]


def test_glb_animation_names_reads_the_json_chunk(tmp_path):
    import json, struct
    doc = json.dumps({"animations": [{"name": "DRAW"}, {"name": "SACA ARMA"}]}).encode()
    doc += b" " * (-len(doc) % 4)
    glb = tmp_path / "x.glb"
    glb.write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(doc)) + struct.pack("<II", len(doc), 0x4E4F534A) + doc)
    assert ic.glb_animation_names(glb) == ["DRAW", "SACA ARMA"]


def test_idle_is_dropped_when_its_clip_was_not_imported():
    spec = {"id": "t", "name": "T", "idle": "Breath"}
    assert ic.build_entry(spec, [], "ufn", ["Body"])["idle"] is None
    assert ic.build_entry(spec, ["Breath", "Wave"], "ufn", ["Body"])["idle"] == "Breath"


def test_clip_already_extracted_is_reused_without_assetripper(tmp_path, monkeypatch):
    (tmp_path / "SACA_ARMA.anim.yaml").write_text("cached")
    monkeypatch.setattr(ic.single, "fetch_clip_yaml", lambda c, d: (_ for _ in ()).throw(AssertionError("fetched")))
    assert ic.clip_yaml("SACA ARMA", tmp_path) == tmp_path / "SACA_ARMA.anim.yaml"


def test_scene_keeps_partner_meshes_and_is_marked_adult():
    paths = ["Body", "PP", "body/PP", "Beta_Surface"]
    assert ic.select_meshes(paths, scene=True) == ["Body", "PP", "body/PP"]
    e = ic.build_entry({"id": "s", "name": "S", "kind": "scene"}, ["Loop"], "fapnaf", ["Body", "PP"])
    assert e["kind"] == "scene" and e["adult"] is True and e["child"] is False and e["idle"] == "Loop"


def test_character_entry_is_not_adult():
    e = ic.build_entry({"id": "c", "name": "C"}, [], "fapnaf", ["Body"])
    assert e["kind"] == "character" and e["adult"] is False


def test_inactive_objects_and_their_children_are_inactive():
    inactive = {"Onesie", "Marie/Bikini"}
    assert ic.is_active("Marie/Body", inactive)
    assert not ic.is_active("Onesie", inactive)
    assert not ic.is_active("Marie/Bikini/Strap", inactive)
    assert ic.is_active("OnesieX", inactive)


def test_extra_clips_are_added_after_the_controller_ones():
    # Humanoid clips fit every Humanoid avatar: a character whose controller only has a
    # jumpscare pose borrows the selection-screen idles.
    assert ic.wanted_clips(["Jumpscare_Pose"], {"extra_clips": ["Breath", "Jumpscare_Pose"]}) == ["Jumpscare_Pose", "Breath"]
    assert ic.wanted_clips(["A"], {}) == ["A"]
