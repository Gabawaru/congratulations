"""Inventory of a Unity game's animations: who uses which controller, its clips, states, params.

Usage: python -I inventory_animations.py <game _Data dir> <out .md>
Read-only; works on Mono and IL2CPP builds (only serialized assets are read).
"""
import collections
import sys

import UnityPy

data_dir, out = sys.argv[1], sys.argv[2]
env = UnityPy.load(data_dir)

clips = {}          # (file, path_id) -> (name, length)
controllers = {}    # (file, path_id) -> dict
users = collections.defaultdict(set)   # controller key -> GameObject names
loose_names = collections.Counter()


def key(ptr, obj):
    # Resolve a PPtr to (assets file name, path id) so pointers across files match.
    try:
        target = ptr.deref()
        return (target.assets_file.name, target.path_id)
    except Exception:
        return (obj.assets_file.name, ptr.path_id)


for obj in env.objects:
    t = obj.type.name
    try:
        if t == "AnimationClip":
            c = obj.read()
            length = None
            try:
                mc = c.m_MuscleClip
                length = round(mc.m_StopTime - mc.m_StartTime, 2)
            except Exception:
                pass
            clips[(obj.assets_file.name, obj.path_id)] = (c.m_Name, length)
        elif t == "AnimatorController":
            c = obj.read()
            tos = getattr(c, "m_TOS", None) or []
            strings = sorted({s for _, s in (tos.items() if isinstance(tos, dict) else tos) if s and "/" not in s})
            controllers[(obj.assets_file.name, obj.path_id)] = {
                "name": c.m_Name,
                "clips": [key(p, obj) for p in c.m_AnimationClips],
                "strings": strings,
            }
        elif t == "Animator":
            a = obj.read()
            if a.m_Controller and a.m_Controller.path_id:
                users[key(a.m_Controller, obj)].add(a.m_GameObject.read().m_Name)
    except Exception as ex:  # keep going: one odd object must not stop the inventory
        loose_names[f"unreadable {t}: {type(ex).__name__}"] += 1

used = set()
lines = [f"# Animations - {data_dir}", "",
         f"{len(controllers)} controllers, {len(clips)} clips", ""]
for k, c in sorted(controllers.items(), key=lambda kv: kv[1]["name"].lower()):
    who = ", ".join(sorted(users.get(k, []))) or "(no Animator found in scenes)"
    lines.append(f"## {c['name']}  -  used by: {who}")
    names = []
    for ck in c["clips"]:
        used.add(ck)
        n, ln = clips.get(ck, (f"? {ck[1]}", None))
        names.append(f"{n} ({ln}s)" if ln is not None else n)
    lines.append("- clips: " + (", ".join(sorted(set(names))) or "none"))
    if c["strings"]:
        lines.append("- states/params: " + ", ".join(c["strings"][:80]) + (" ..." if len(c["strings"]) > 80 else ""))
    lines.append("")

orphans = sorted(n for k, (n, _) in clips.items() if k not in used)
lines += [f"## Clips not referenced by any controller ({len(orphans)})", ", ".join(orphans), ""]
if loose_names:
    lines += ["## Read issues", *[f"- {k}: {v}" for k, v in loose_names.items()]]
open(out, "w", encoding="utf-8").write("\n".join(lines))
print(f"{len(controllers)} controllers, {len(clips)} clips, {len(orphans)} orphan clips -> {out}")
