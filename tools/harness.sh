#!/usr/bin/env bash
# Harness for the Godot sandbox.
#   tools/harness.sh tests [--only=<filter>]       run all headless tests (exit code = result)
#   tools/harness.sh capture <scene> <frames> <dir> record frames with Movie Maker
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="$ROOT/tools/godot/Godot_v4.7.2-stable_win64_console.exe"
GAME="$ROOT/game"

case "${1:-}" in
  tests)
    shift
    "$GODOT" --headless --path "$GAME" --script res://tests/run_tests.gd -- "$@" 2>&1 \
      | grep -v -E "^Godot Engine|^$"
    exit "${PIPESTATUS[0]}"
    ;;
  capture)
    scene="$2"; frames="$3"; out="$4"
    mkdir -p "$out"
    "$GODOT" --path "$GAME" "$scene" --write-movie "$out/frame.png" --fixed-fps 30 --quit-after "$frames" 2>&1 \
      | grep -v -E "^Godot Engine|^$"
    exit "${PIPESTATUS[0]}"
    ;;
  *)
    sed -n '2,4p' "$0"
    exit 2
    ;;
esac
