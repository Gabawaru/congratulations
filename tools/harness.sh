#!/usr/bin/env bash
# Harness for the Godot sandbox.
#   tools/harness.sh tests [--only=<filter>]       run all headless tests (exit code = result)
#   tools/harness.sh capture <scene> <frames> <dir> record frames with Movie Maker
#   tools/harness.sh nettest                        Nuit Blanche: a host and a client (two processes) play a night
#   tools/harness.sh modetest                       the arcade and the town: a guest in the wrong mode, then everyone going up and down
#   tools/harness.sh storytest [duo]                a robot plays the whole story mode, alone or as the guest of a host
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
    timeout 150 "$GODOT" --headless --path "$GAME" res://scenes/nuit.tscn -- --nuit-host --nuit-name=Hote --nuit-autotest > "$log-host.log" 2>&1 &
    host=$!
    sleep 5
    timeout 150 "$GODOT" --headless --path "$GAME" res://scenes/nuit.tscn -- --nuit-join=127.0.0.1 --nuit-name=Pote --nuit-autotest > "$log-client.log" 2>&1
    client=$?
    wait "$host"; hostcode=$?
    grep -h "AUTOTEST\|ERROR" "$log-host.log" "$log-client.log"
    [ "$client" -eq 0 ] && [ "$hostcode" -eq 0 ] && echo "nettest: OK" || { echo "nettest: FAIL"; exit 1; }
    ;;
  modetest)
    log="${TMPDIR:-/tmp}/nuit-modetest"
    play() { # name, mode, port, options...
      local name="$1" mode="$2" port="$3"; shift 3
      timeout 110 "$GODOT" --headless --max-fps 60 --path "$GAME" --script res://tests/two_modes.gd -- "--mode=$mode" "--port=$port" "$@" > "$log-$name-$mode.log" 2>&1
    }
    up="--plan=histoire,nuit,histoire"
    play up host 7790 --start=arcade --meet=nuit $up & a=$!
    play up join 7790 --start=histoire --meet=nuit $up & b=$!
    play in host 7791 --start=histoire --meet=histoire & c=$!
    play in join 7791 --start=arcade --meet=histoire & d=$!
    bad=0; for p in $a $b $c $d; do wait "$p" || bad=1; done
    grep -h "MODETEST\|SCRIPT ERROR" "$log"-*.log
    [ "$bad" -eq 0 ] && echo "modetest: OK" || { echo "modetest: FAIL"; exit 1; }
    ;;
  storytest) # the whole story mode played by a robot: alone, or "storytest duo": the guest does everything, the host watches
    log="${TMPDIR:-/tmp}/nuit-story"
    rm -f "$log"-*.log
    play() { # name, engine options, options...
      local name="$1" engine="$2"; shift 2
      # shellcheck disable=SC2086
      timeout 280 "$GODOT" --headless $engine --path "$GAME" --script res://tests/story_play.gd -- "$@" > "$log-$name.log" 2>&1
    }
    pids=""
    if [ "${2:-}" = "duo" ]; then
      n=0
      for what in "--what=story --part=0/2" "--what=story --part=1/2" "--what=side,contracts --part=0/3" "--what=contracts --part=1/3"; do
        port=$((7811 + n)); n=$((n + 1))
        # shellcheck disable=SC2086
        play "duo$n-host" "--max-fps 60" --mode=host --port=$port $what & pids="$pids $!"
        play "duo$n-join" "--max-fps 60" --mode=join --port=$port & pids="$pids $!"
      done
    else
      play 1 "--fixed-fps 60" --what=story,street --part=0/2 --port=7801 & pids="$pids $!"
      play 2 "--fixed-fps 60" --what=story,street --part=1/2 --port=7802 & pids="$pids $!"
      play 3 "--fixed-fps 60" --what=side,contracts --part=0/2 --port=7803 & pids="$pids $!"
      play 4 "--fixed-fps 60" --what=contracts,endless --part=1/2 --port=7804 & pids="$pids $!"
    fi
    bad=0; for p in $pids; do wait "$p" || bad=1; done
    grep -h "STORYTEST\|SCRIPT ERROR" "$log"-*.log
    [ "$bad" -eq 0 ] && echo "storytest: OK" || { echo "storytest: FAIL"; exit 1; }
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
    sed -n '2,9p' "$0"
    exit 2
    ;;
esac
