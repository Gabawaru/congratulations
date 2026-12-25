"""Takes in the voices of the game (story mode and the arcade's scenes), recorded with ElevenLabs or by anyone.

  python tools/make_voices.py takes [--lang en] [--letters 860] [--part histoire,arcade,...]
      writes build/voix/prises-<lang>.json: what is still to be said, grouped into takes of one character each.
      "text" is what to give to the voice model, with the way each line is played, "voice" the voice that says it.
      Under about 900 letters in all, ElevenLabs tells when each word is said: that is what cuts a take best;
  python tools/make_voices.py add <recording> <take> [<words>] [--lang en]
      cuts the recording of that take between its lines and puts each one in game/assets/voix/<lang>/<key>.ogg.
      <words> says when each word of "text" is heard (a list of [word, start, end]): ElevenLabs gives it for the
      short takes. A transcription does for the others, less precisely: {"about": [the list]}. Without it the recording is cut at its longest pauses,
      and refused when their number does not fit. The recording is any file ffmpeg reads;
  python tools/make_voices.py one <recording> <key> [--lang en]
      a recording that holds one single line.

The game is written in French and its characters speak English (fr: the same lines in French, for those who prefer).
tools/voices.json has the French cast and how each line is played; tools/voices-en.json has the English cast, what each
line says in English, and how it is played when that is not the same. The key of a line is the same in both languages.
The lines come from game/addons/nuit_bake/voice_lines.gd (--out=build/voix/repliques.json). The game plays the
files that are there and lets the characters babble for the others.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
LINES = ROOT / "build/voix/repliques.json"
LANG = "en"
TAKES = ROOT / "build/voix/prises-en.json"
OUT = ROOT / "game/assets/voix/en"
RATE = 44100
LEAST = 1.1  # seconds: a silence this long separates two lines
LOUD = 0.09  # what a voice is brought to (rms of its speaking parts)
TOYS = {"padoru", "boulon"}  # little machines: they keep their babble
SOUNDS = {"laughs", "sighs"}  # what is heard once, and changes nothing to the lines after it


def language(name: str) -> None:
    global LANG, TAKES, OUT
    LANG, TAKES, OUT = name, ROOT / f"build/voix/prises-{name}.json", ROOT / "game/assets/voix" / name


def played() -> dict:
    """Who has which voice, and how each line is played, in the language of the day."""
    play = json.loads((ROOT / "tools/voices.json").read_text(encoding="utf-8"))
    if LANG != "fr":
        own = json.loads((ROOT / f"tools/voices-{LANG}.json").read_text(encoding="utf-8"))
        # a French line with its own marks inside says nothing of how the other one is played
        own["acting"] = {k: v for k, v in play["acting"].items() if not v.startswith("[")} | own["acting"]
        play = own
    return play


def between(play: dict) -> str:
    return f"\n\n{play['pause']}\n\n" if play["pause"] else "\n\n"


def acted(play: dict, who: str, keys: list, lines: list) -> str:
    """The text to record: each line with the way it is said, in square brackets. That holds until the next one."""
    out, held = [], ""
    for key, line in zip(keys, lines):
        how = line if line.startswith("[") else play["acting"].get(key, play["cast"][who]["style"])
        if not how.startswith("["):
            how = line if how == held else f"[{how}] {line}"
        for written, said in play["say"]:
            how = re.sub(written, said, how)
        out.append(how)
        held = next((h for h in reversed(re.findall(r"\[([^\]]+)\]", how)) if h not in SOUNDS), held)
    return between(play).join(out)


def takes(letters: int, parts: list) -> None:
    play = played()
    lines = [l for l in json.loads(LINES.read_text(encoding="utf-8")) if l["who"] not in TOYS and not (OUT / (l["key"] + ".ogg")).exists()]
    if parts:
        lines = [l for l in lines if l["part"] in parts]
    if "lines" in play:
        for l in (l for l in lines if l["key"] not in play["lines"]):
            print(f"not written yet in {LANG}: {l['who']}: {l['text']}")
        lines = [l | {"text": play["lines"][l["key"]]} for l in lines if l["key"] in play["lines"]]
    out, current = [], {}
    for part in dict.fromkeys(l["part"] for l in lines):
        for l in (l for l in lines if l["part"] == part):
            t = current.get(l["who"])
            if t is None or len(acted(play, l["who"], t["keys"] + [l["key"]], t["lines"] + [l["text"]])) > letters:
                t = {"id": f"{l['who']}-{sum(x['who'] == l['who'] for x in out) + 1}", "who": l["who"], "keys": [], "lines": []}
                out.append(t)
                current[l["who"]] = t
            t["keys"].append(l["key"])
            t["lines"].append(l["text"])
    for t in out:
        t["voice"] = play["cast"][t["who"]]["voice"]
        t["text"] = acted(play, t["who"], t["keys"], t["lines"])
    TAKES.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{len(out)} takes, {sum(len(t['keys']) for t in out)} lines, {sum(len(t['text']) for t in out)} letters")


def sound_of(path: Path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


def loudness(sound: np.ndarray, step: int) -> np.ndarray:
    n = len(sound) // step
    return np.sqrt((sound[: n * step].reshape(n, step) ** 2).mean(axis=1) + 1e-12)


def speaking(sound: np.ndarray, step: int, share: float = 0.01) -> np.ndarray:
    level = loudness(sound, step)  # the recordings have hardly any noise: what is this soft is still the end of a word
    return level > max(0.001, np.percentile(level, 95) * share)


def span(sound: np.ndarray, step: int) -> tuple:
    """The first and the last step of what is said: from the first loud syllable to the last one, with the soft ones
    that hold on to them, but not a breath taken a moment before or after."""
    level, soft = loudness(sound, step), speaking(sound, step, 0.025)
    loud = np.flatnonzero(level > max(0.004, np.percentile(level, 95) * 0.045))
    if len(loud) == 0:
        return ()
    a, b, hold = int(loud[0]), int(loud[-1]), int(0.22 * RATE / step)
    while (more := np.flatnonzero(soft[max(0, a - hold):a])).size:
        a = max(0, a - hold) + int(more[0])
    while (more := np.flatnonzero(soft[b + 1:b + 1 + hold])).size:
        b += 1 + int(more[-1])
    return a, b


def silences(sound: np.ndarray, step: int) -> list:
    """The pauses inside the recording: (length in steps, first step, last step)."""
    says = np.flatnonzero(speaking(sound, step))
    if len(says) == 0:
        return []
    gaps = np.flatnonzero(np.diff(says) > 1)
    return [(int(says[k + 1] - says[k]), int(says[k]), int(says[k + 1])) for k in gaps]


def voiced(sound: np.ndarray) -> float:
    """How loud the speaking parts are."""
    level = loudness(sound, RATE // 100)
    return float(np.sqrt((level[level > level.max() * 0.1] ** 2).mean()))


def save(sound: np.ndarray, key: str, effect: str = "", usual: float = 0.0) -> float:
    """usual: how loud this character is in that take. A whisper stays a little softer than a shout."""
    step = RATE // 100
    says = span(sound, step)
    if not says:
        raise SystemExit(f"{key}: nothing is said")
    a, b = max(0, says[0] * step - RATE // 20), min(len(sound), (says[1] + 1) * step + RATE // 6)
    cut = sound[a:b]
    loud = LOUD * float(np.clip((voiced(cut) / usual) ** 0.3, 0.75, 1.2)) if usual > 0.0 else LOUD
    if effect:
        raw = ["-f", "f32le", "-ar", str(RATE), "-ac", "1"]
        cut = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error"] + raw + ["-i", "-", "-af", effect] + raw + ["-"],
            input=cut.astype(np.float32).tobytes(), check=True, capture_output=True).stdout, dtype=np.float32)
    cut = cut * min(loud / voiced(cut), 0.95 / max(1e-6, np.abs(cut).max()))
    edge = min(RATE // 100, len(cut) // 4)
    cut[:edge] *= np.linspace(0, 1, edge)
    cut[-edge:] *= np.linspace(1, 0, edge)
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
        "-c:a", "libvorbis", "-q:a", "3", str(OUT / (key + ".ogg"))], input=cut.astype(np.float32).tobytes(), check=True)
    return len(cut) / RATE


def borders(take: dict, words: list) -> list:
    """Between two lines: [end of the last word of one, start of the first word of the next, start of that last word],
    in seconds. The end of a word can count the silence and the breath that come after it."""
    said = take["text"].split()
    if [w[0] for w in words] != said:
        raise SystemExit(f"{take['id']}: these are not the words of this take ({len(words)} heard, {len(said)} written)")
    out, i, last, begun, waits, inside = [], 0, 0.0, 0.0, False, False
    for part in take["text"].split("\n\n"):
        if part == played()["pause"]:
            i += len(part.split())
            continue
        waits = i > 0
        for word in part.split():
            inside = inside or word.startswith("[")
            if inside:
                inside = not word.endswith("]")
            elif re.search(r"\w", word):
                if waits:
                    out.append([last, words[i][1], begun])
                    waits = False
                begun, last = words[i][1], words[i][2]
            i += 1
    return out


def cuts_from_words(take: dict, words: list | dict, sound: np.ndarray, step: int) -> list:
    """Where to cut, in samples: one silence for each border between two lines, all of them chosen together. A long
    silence is worth more than a short one (over 0.6 s it is a border for sure), and one close to where the words say the
    line ends more than one that is far: a transcription can be off by a second, and an actor can pause inside a line.
    When the times are exact, no silence is worth going away from them."""
    price = 2.4 if isinstance(words, dict) else 8.0
    words = words["about"] if isinstance(words, dict) else words
    ends = borders(take, words)
    gaps = [(n * step / RATE, (a + b) / 2 * step / RATE, (a + b) // 2 * step) for n, a, b in silences(sound, step) if n * step / RATE >= 0.12]
    level = loudness(sound, step)
    for a, b, begun in ends:  # two lines said in one breath: the softest moment between their words
        first, last = int((min(a, b) - 0.08) * RATE / step), int((max(a, b) + 0.08) * RATE / step) + 1
        if not any(begun <= middle <= max(a, b) + 0.08 for _, middle, _ in gaps) and level[first:last].size:
            k = first + int(np.argmin(level[first:last]))
            gaps.append((0.1, k * step / RATE, k * step))
    gaps.sort(key=lambda gap: gap[1])
    if len(gaps) < len(ends):
        raise SystemExit(f"{take['id']}: {len(gaps)} silences for {len(ends)} borders")
    INF = float("inf")
    cost = [[INF] * len(gaps) for _ in ends]
    back = [[-1] * len(gaps) for _ in ends]
    for i, (a, b, _) in enumerate(ends):
        best, at = (0.0, -1) if i == 0 else (INF, -1)
        for k, (long, middle, _) in enumerate(gaps):
            if i > 0 and k > 0 and cost[i - 1][k - 1] < best:
                best, at = cost[i - 1][k - 1], k - 1
            off = max(0.0, a - middle, middle - b)
            if best < INF and off < 6.0:
                cost[i][k], back[i][k] = best + off * price - min(1.0, max(0.0, long - 0.15) / 0.45) * 3.0, at
    k = int(np.argmin(cost[-1])) if ends else 0
    cuts = []
    for i in reversed(range(len(ends))):
        long, middle, where = gaps[k]
        a, b, begun = ends[i]
        if begun <= middle <= max(a, b) and long >= 0.12:
            pass  # the last word, a silence, the first word: nothing to doubt
        elif long < 0.35 or max(0.0, a - middle, middle - b) > long / 2 + 0.6:
            print(f"{take['id']}: to be checked, {long:.2f} s of silence at {middle:.1f} s for a line that should end between {a:.1f} and {b:.1f} s: {take['lines'][i][-40:]}")
        cuts.append(where)
        k = back[i][k]
    return [0] + cuts[::-1] + [len(sound)]


def add(recording: Path, name: str, words: Path | None = None) -> None:
    take = next((t for t in json.loads(TAKES.read_text(encoding="utf-8")) if t["id"] == name), None)
    if take is None:
        raise SystemExit(f"no take called {name}")
    sound, step, wanted = sound_of(recording), RATE // 100, len(take["keys"])
    if words is not None:
        store(take, sound, cuts_from_words(take, json.loads(words.read_text(encoding="utf-8")), sound, step))
        return
    pauses = sorted(silences(sound, step), reverse=True)
    chosen, others = pauses[: wanted - 1], pauses[wanted - 1:]
    if len(chosen) < wanted - 1 or chosen and chosen[-1][0] < LEAST * 100:
        raise SystemExit(f"{name}: {sum(p[0] >= LEAST * 100 for p in pauses) + 1} lines heard, {wanted} wanted")
    if others and chosen and others[0][0] > chosen[-1][0] * 0.8:
        print(f"{name}: a pause inside a line is nearly as long as those between them ({others[0][0] / 100:.1f} s, {chosen[-1][0] / 100:.1f} s)")
    store(take, sound, [0] + sorted((p[1] + p[2]) // 2 * step for p in chosen) + [len(sound)])


def store(take: dict, sound: np.ndarray, cuts: list) -> None:
    name, effect = take["id"], played()["cast"][take["who"]].get("effect", "")
    if len(cuts) != len(take["keys"]) + 1:
        raise SystemExit(f"{name}: {len(cuts) - 1} lines heard, {len(take['keys'])} wanted")
    pace, loud = [], float(np.median([voiced(sound[a:b]) for a, b in zip(cuts, cuts[1:])]))
    for key, text, a, b in zip(take["keys"], take["lines"], cuts, cuts[1:]):
        pace.append((save(sound[a:b], key, effect, loud) / (len(text) + 6), text))
    usual = float(np.median([p for p, _ in pace]))
    for p, text in pace:
        if not usual / 2.2 < p < usual * 2.2:
            print(f"{name}: to be listened to, {p / usual:.1f} times the usual pace: {text[:60]}")
    print(f"{name}: {len(pace)} lines, {len(sound) / RATE:.0f} s")


def main() -> None:
    if "--lang" in sys.argv[:-1]:
        at = sys.argv.index("--lang")
        language(sys.argv[at + 1])
        del sys.argv[at:at + 2]
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "takes":
        more = dict(zip(sys.argv[2::2], sys.argv[3::2]))
        takes(int(more.get("--letters", 860)), [p for p in more.get("--part", "").split(",") if p])
    elif what == "add" and len(sys.argv) in (4, 5):
        add(Path(sys.argv[2]), sys.argv[3], Path(sys.argv[4]) if len(sys.argv) == 5 else None)
    elif what == "one" and len(sys.argv) == 4:
        print(f"{sys.argv[3]}: {save(sound_of(Path(sys.argv[2])), sys.argv[3]):.1f} s")
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
