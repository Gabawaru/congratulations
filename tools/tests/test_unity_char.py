"""Tests for unity_char helpers: default (visible) meshes and controller clip names."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import unity_char as uc  # noqa: E402


class Ref:
    """Minimal stand-in for a UnityPy PPtr."""
    def __init__(self, target, type_name="", path_id=1):
        self.target, self.path_id, self._type = target, path_id, type_name

    def read(self):
        return self.target

    def deref(self):
        return type("Reader", (), {"type": type("T", (), {"name": self._type})})()


def node(name, active=True, smr_enabled=None, children=(), clips=None):
    """GameObject + Transform (+ optional SkinnedMeshRenderer / Animator) graph."""
    go = type("GO", (), {})()
    tr = type("TR", (), {})()
    go.m_Name, go.m_IsActive = name, active
    tr.m_GameObject, tr.m_Children = Ref(go), [Ref(c[1]) for c in children]
    comps = [type("C", (), {"component": Ref(tr, "Transform")})()]
    if smr_enabled is not None:
        smr = type("SMR", (), {"m_Enabled": smr_enabled, "m_Mesh": Ref(object())})()
        comps.append(type("C", (), {"component": Ref(smr, "SkinnedMeshRenderer")})())
    if clips is not None:
        ctrl = type("Ctrl", (), {"m_AnimationClips": [Ref(type("Clip", (), {"m_Name": n})()) for n in clips]})()
        anim = type("Anim", (), {"m_Controller": Ref(ctrl)})()
        comps.append(type("C", (), {"component": Ref(anim, "Animator")})())
    go.m_Component = comps
    return go, tr


def test_default_meshes_skip_inactive_branches_and_disabled_renderers():
    body = node("Body", smr_enabled=True)
    hidden_outfit = node("Outfit", smr_enabled=True)
    skins = node("Skins", active=False, children=[hidden_outfit])
    off = node("Off", smr_enabled=False)
    root = node("Root", children=[body, skins, off])
    assert uc.default_mesh_paths(root[0]) == ["Body"]


def test_controller_clip_names_are_unique_in_order():
    root = node("Root", clips=["Idle", "Wave", "Idle", "Dance"])
    assert uc.controller_clip_names(root[0]) == ["Idle", "Wave", "Dance"]


def test_outfits_are_the_container_children():
    clothed = node("BONFIE Body ropa", smr_enabled=True)
    group = node("Bonfie_croseneu", children=[node("Body", smr_enabled=True), node("Jacket", smr_enabled=True)])
    container = node("SKINS DE BONFIE", children=[clothed, group])
    shadow = node("Bonfie", children=[node("Body (SOMBRA)", smr_enabled=True)])
    root = node("BONFIE FULL", children=[container, shadow])
    outfits = uc.outfit_groups(root[0])
    assert [o["name"] for o in outfits] == ["BONFIE Body ropa", "Bonfie_croseneu"]
    assert outfits[1]["meshes"] == ["SKINS DE BONFIE/Bonfie_croseneu/Body", "SKINS DE BONFIE/Bonfie_croseneu/Jacket"]


def test_mesh_node_name_keeps_the_path_and_is_godot_safe():
    name = uc.mesh_node_name("SKINS DE BONFIE/Bonfie_croseneu/Body.008")
    assert name == "M__SKINS_DE_BONFIE_Bonfie_croseneu_Body_008"
    assert all(ch not in name for ch in ".:/@%\" ")
