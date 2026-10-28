#!/usr/bin/env bash
# Harness for the Godot sandbox.
#   tools/harness.sh tests [--only=<filter>]       run all headless tests (exit code = result)
#   tools/harness.sh capture <scene> <frames> <dir> record frames with Movie Maker
#   tools/harness.sh smoke                          run the real map 300 frames + the capture scene;
#                                                   fails on any ERROR, writes docs/captures/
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
  smoke)
    out="$ROOT/docs/captures"; mkdir -p "$out"
    log="$out/smoke.log"
    { "$GODOT" --path "$GAME" res://scenes/sandbox.tscn --write-movie "$out/sandbox-$(date +%F).png"         --fixed-fps 30 --quit-after 300 --disable-vsync
      "$GODOT" --path "$GAME" res://scenes/capture_sandbox.tscn --fixed-fps 30
    } > "$log" 2>&1
    # Movie Maker numbers its frames (and writes a .wav); keep only the last frame as the dated screenshot.
    rm -f "$out"/sandbox-*.wav
    last=$(ls "$out"/sandbox-$(date +%F)*.png 2>/dev/null | sort | tail -1)
    [ -n "$last" ] && mv "$last" "$out/sandbox-$(date +%F).png" && rm -f "$out"/sandbox-$(date +%F)0*.png
    if grep -E "ERROR|SCRIPT ERROR" "$log"; then echo "smoke: FAIL (see $log)"; exit 1; fi
    echo "smoke: OK ($(ls "$out"/*.png | wc -l) captures in docs/captures)"
    ;;
  *)
    sed -n '2,6p' "$0"
    exit 2
    ;;
esac
