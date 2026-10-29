#!/usr/bin/env bash
# Re-extracts the decor of the original games' maps (git-ignored .glb) into game/assets/levels.
# Rooms of the sex scenes are left out (their decor comes with the scenes), and so are the
# fixed-camera screens (menu, PC, arcade machine): nothing to walk in.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PY="$ROOT/tools/venv/Scripts/python.exe"
L="$ROOT/game/assets/levels"
UFN="$ROOT/original/Ultimate Freaky Night_Data"
FAP="$ROOT/sources/fapnaf/game/FAP N.A.F. ARCADE MODE_Data"
mkdir -p "$L"
cd "$ROOT/tools"
level() { "$PY" -I unity_level2glb.py "$1" "$2" "$L/$3.glb"; }
level "$UFN" level1 ufn_pizzeria
level "$FAP" level3 fapnaf_backroom
level "$FAP" level7 fapnaf_boutique
level "$FAP" level8 fapnaf_vestiaire
level "$FAP" level9 fapnaf_skins
level "$FAP" level12 fapnaf_bureau
