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
