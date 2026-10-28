import json
from pathlib import Path
from pygltflib import GLTF2

ROOT = Path(__file__).resolve().parents[2]

def test_imported_joint_and_bind_pose_counts_match():
    entries = json.loads((ROOT / 'game/catalog/catalog.json').read_text(encoding='utf-8'))
    for entry in entries:
        if entry['kind'] != 'character':
            continue
        gltf = GLTF2.load(str(ROOT / 'game' / entry['glb'].removeprefix('res://')))
        for skin in gltf.skins:
            assert len(skin.joints) == gltf.accessors[skin.inverseBindMatrices].count, entry['id']
