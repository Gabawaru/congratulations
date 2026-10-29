#!/usr/bin/env bash
# Re-extracts the game's sounds (git-ignored) from the original games into game/assets/audio.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PY="$ROOT/tools/venv/Scripts/python.exe"
A="$ROOT/game/assets/audio"
"$PY" -I "$ROOT/tools/extract_audio.py" "$ROOT/original/Ultimate Freaky Night_Data" "$A/ufn" \
  putdown Snapmouse_1_clk_3 achievement blip
"$PY" -I "$ROOT/tools/extract_audio.py" "$ROOT/sources/fapnaf/game/FAP N.A.F. ARCADE MODE_Data" "$A/fapnaf" \
  "Marie Shop LOFI" Bonfie_Theme_lofi_2 SmallBellSound Bell5 GlassItemPickup caja_registradora_money \
  door_open01 door_close01 menu_open menu_close \
  WoodStep01 WoodStep02 WoodStep03 WoodStep04 WoodStep05 WoodStep06 WoodStep07 \
  concrete_step1 concrete_step2 concrete_step3 concrete_step4 concrete_step5 concrete_step6 concrete_step7 concrete_step8
"$PY" -I "$ROOT/tools/extract_rpa.py" "$ROOT/sources/goddess-whim/archive.rpa" "$A/gw"
# SpecialHaremClass keeps its sounds as plain files next to the archive (unzip game/music and game/sound
# of the 0.4.7a zip into sources/specialharem). Adult tracks go to adult/; the 44-byte WAVs are empty.
SHC="$ROOT/sources/specialharem/SpecialHaremClass-0.4.7a-pc/game"
mkdir -p "$A/shc/music" "$A/shc/ambient" "$A/shc/effect" "$A/shc/adult"
for f in "$SHC"/music/* "$SHC"/sound/*; do
  name="$(basename "$f")"
  [ "$(stat -c %s "$f")" -gt 1000 ] || continue
  case "$(basename "$(dirname "$f")")/$name" in
    music/sexy*|sound/vibration_*) dir=adult ;;
    music/ambient_*|music/shower.mp3) dir=ambient ;;
    music/ringtone.wav|music/swing.mp3|sound/*) dir=effect ;;
    *) dir=music ;;
  esac
  cp "$f" "$A/shc/$dir/$name"
done
