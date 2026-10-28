"""Import a Unity character into the sandbox catalog.

Usage:
  python -I import_character.py <game _Data dir> <assets file> <GameObject path id>
         --id <id> --name <name> --mesh <relative path> [--mesh ...]
         --clip "<clip name>" [--clip ...] [--idle "<clip name>"] [--tags a,b] [--source fapnaf]

Fetches each clip as YAML from the local AssetRipper server (game already loaded in it),
refuses clips listed in tools/blocklist.txt (firm limits), converts with unity2gltf.py into
game/assets/characters/<id>/<id>.glb and adds or replaces the entry in game/catalog/catalog.json.
"""
import argparse
import html
import json
import re
import subprocess
import sys
import urllib.parse
import urllib.request
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
CATALOG = ROOT / "game" / "catalog" / "catalog.json"
BLOCKLIST = TOOLS / "blocklist.txt"
ASSETRIPPER = "http://127.0.0.1:17890"


def upsert_entry(catalog_path: str, entry: dict) -> None:
    path = Path(catalog_path)
    data = json.loads(path.read_text(encoding="utf-8")) if path.exists() else []
    for i, existing in enumerate(data):
        if existing.get("id") == entry["id"]:
            data[i] = entry
            break
    else:
        data.append(entry)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def check_blocklist(clips: list, blocklist_path: str) -> None:
    lines = Path(blocklist_path).read_text(encoding="utf-8").splitlines()
    blocked = {l.strip() for l in lines if l.strip() and not l.lstrip().startswith("#")}
    refused = [c for c in clips if c in blocked]
    if refused:
        raise SystemExit(f"refusé : limite ferme ({', '.join(refused)})")


def find_clip_path(name: str) -> str:
    """AssetRipper asset path (JSON, URL-encoded) of the AnimationClip with this exact name."""
    page = urllib.request.urlopen(f"{ASSETRIPPER}/Search/View?q={urllib.parse.quote(name)}", timeout=300).read().decode()
    # Result rows: <tr data-class="AnimationClip">...<a href="/Assets/View?Path=P" ...>NAME</a>...
    rows = re.findall(r'<tr data-class="AnimationClip">.*?href="/Assets/View\?Path=([^"]+)"[^>]*>(.*?)</a>', page)
    for path, row_name in rows:
        if html.unescape(row_name).strip() == name:
            return path
    raise SystemExit(f"clip introuvable dans AssetRipper : {name}")


def fetch_clip_yaml(name: str, out_dir: Path) -> Path:
    path = find_clip_path(name)
    out = out_dir / (re.sub(r"[^A-Za-z0-9_-]+", "_", name) + ".anim.yaml")
    out.write_bytes(urllib.request.urlopen(f"{ASSETRIPPER}/Assets/Yaml?Path={path}", timeout=600).read())
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("data_dir"); ap.add_argument("assets_file"); ap.add_argument("path_id", type=int)
    ap.add_argument("--id", required=True); ap.add_argument("--name", required=True)
    ap.add_argument("--mesh", action="append", required=True)
    ap.add_argument("--clip", action="append", default=[])
    ap.add_argument("--idle"); ap.add_argument("--tags", default=""); ap.add_argument("--source", default="")
    a = ap.parse_args()

    check_blocklist(a.clip, str(BLOCKLIST))
    out_dir = ROOT / "game" / "assets" / "characters" / a.id
    out_dir.mkdir(parents=True, exist_ok=True)
    anims = [fetch_clip_yaml(c, out_dir) for c in a.clip]

    glb = out_dir / f"{a.id}.glb"
    cmd = [sys.executable, "-I", str(TOOLS / "unity2gltf.py"), a.data_dir, a.assets_file, str(a.path_id), str(glb)]
    for m in a.mesh:
        cmd += ["--mesh", m]
    for y in anims:
        cmd += ["--anim", str(y)]
    subprocess.run(cmd, check=True, cwd=TOOLS)

    upsert_entry(str(CATALOG), {
        "id": a.id, "name": a.name, "kind": "character",
        "glb": f"res://assets/characters/{a.id}/{a.id}.glb",
        "shape": None, "size": [0.7, 1.75, 0.7],
        "animations": a.clip, "idle": a.idle,
        "tags": [t for t in a.tags.split(",") if t], "child": False, "source": a.source,
    })
    print(f"catalogue : {a.id} ({len(a.clip)} animations) -> {glb}")


if __name__ == "__main__":
    main()
