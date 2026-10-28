"""unity2gltf.read_clip: AssetRipper YAML curves into numbers."""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from unity2gltf import read_clip, sample_curve  # noqa: E402

CLIP = """%YAML 1.1
%TAG !u! tag:unity3d.com,2011:
--- !u!74 &7400000
AnimationClip:
  m_Name: Step
  m_SampleRate: 30
  m_AnimationClipSettings:
    m_StartTime: 0
    m_StopTime: 1
  m_RotationCurves: []
  m_PositionCurves:
  - curve:
      m_Curve:
      - time: 0
        value: {x: 0, y: 0, z: 0}
        inSlope: {x: 0, y: 0, z: 0}
        outSlope: {x: Infinity, y: 0, z: -Infinity}
      - time: 1
        value: {x: 1, y: 2, z: 8E-05}
        inSlope: {x: Infinity, y: 0, z: 0}
        outSlope: {x: 0, y: 0, z: 0}
    path: Hips
  m_ScaleCurves: []
"""


def test_infinite_slopes_written_as_text_become_numbers(tmp_path):
    # Unity writes stepped keys with Infinity slopes; YAML reads them as strings.
    p = tmp_path / "step.anim.yaml"
    p.write_text(CLIP, encoding="utf-8")
    name, rate, t0, t1, tracks = read_clip(str(p))
    keys = tracks[0][2]
    vals = sample_curve(keys, np.array([0.0, 0.5, 1.0]))
    assert np.isfinite(vals).all()
    assert vals[-1].tolist() == [1.0, 2.0, 8e-05]  # "8E-05" (no dot) is text for YAML 1.1


MUSCLE_CLIP = CLIP.replace("  m_ScaleCurves: []\n", """  m_ScaleCurves: []
  m_FloatCurves:
  - curve:
      m_Curve:
      - time: 0
        value: 0.25
        inSlope: 0
        outSlope: 0
    attribute: Left Arm Down-Up
    path:
    classID: 95
  - curve:
      m_Curve:
      - time: 0
        value: 1
        inSlope: 0
        outSlope: 0
    attribute: blendShape.mouthopen
    path: Body
    classID: 137
""")


def test_humanoid_muscle_curves_are_kept_by_name(tmp_path):
    p = tmp_path / "muscle.anim.yaml"
    p.write_text(MUSCLE_CLIP, encoding="utf-8")
    tracks = read_clip(str(p))[4]
    muscles = [t for t in tracks if t[0] == "muscle"]
    assert [(kind, name) for kind, name, _ in muscles] == [("muscle", "Left Arm Down-Up")]
    assert sample_curve(muscles[0][2], np.array([0.0])).tolist() == [[0.25]]
