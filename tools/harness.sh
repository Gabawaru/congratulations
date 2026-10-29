#!/usr/bin/env bash
# Harness for the Godot sandbox.
#   tools/harness.sh tests [--only=<filter>]       run all headless tests (exit code = result)
#   tools/harness.sh capture <scene> <frames> <dir> record frames with Movie Maker
#   tools/harness.sh nettest                        Nuit Blanche: a host and a client (two processes) play a night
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
  nettest)
    log="${TMPDIR:-/tmp}/nuit-nettest"
    "$GODOT" --headless --path "$GAME" res://scenes/nuit.tscn -- --nuit-host --nuit-name=Hote --nuit-autotest > "$log-host.log" 2>&1 &
    host=$!
    sleep 5
    "$GODOT" --headless --path "$GAME" res://scenes/nuit.tscn -- --nuit-join=127.0.0.1 --nuit-name=Pote --nuit-autotest > "$log-client.log" 2>&1
    client=$?
    wait "$host"; hostcode=$?
    grep -h "AUTOTEST\|ERROR" "$log-host.log" "$log-client.log"
    [ "$client" -eq 0 ] && [ "$hostcode" -eq 0 ] && echo "nettest: OK" || { echo "nettest: FAIL"; exit 1; }
    ;;
  smoke)
    out="$ROOT/docs/captures"; mkdir -p "$out"
    log="$out/smoke.log"
    day=$(date +%F)
    { "$GODOT" --path "$GAME" res://scenes/sandbox.tscn --write-movie "$out/sandbox-$day.png" \
        --fixed-fps 30 --quit-after 300 --disable-vsync
      "$GODOT" --path "$GAME" res://scenes/capture_sandbox.tscn --fixed-fps 30
      # 30 s of service so customers are inside.
      "$GODOT" --path "$GAME" res://scenes/restaurant.tscn --write-movie "$out/restaurant-$day.png" \
        --fixed-fps 30 --quit-after 900 --disable-vsync
    } > "$log" 2>&1
    # Movie Maker numbers its frames (and writes a .wav); keep only the last frame as the dated screenshot.
    for scene in sandbox restaurant; do
      rm -f "$out/$scene-$day.wav"
      last=$(ls "$out/$scene-$day"*.png 2>/dev/null | sort | tail -1)
      [ -n "$last" ] && mv "$last" "$out/$scene-$day.png" && rm -f "$out/$scene-$day"0*.png
    done
    if grep -E "ERROR|SCRIPT ERROR" "$log"; then echo "smoke: FAIL (see $log)"; exit 1; fi
    echo "smoke: OK ($(ls "$out"/*.png | wc -l) captures in docs/captures)"
    ;;
  *)
    sed -n '2,8p' "$0"
    exit 2
    ;;
esac
