extends Node
# The music of Nuit Blanche. The game says what is going on, this picks the track and fades from one
# to the next: `play` for a moment that lasts (title, Salon, a floor, the way back with the girl...),
# `hunted` while a hunter is after the player, `air` for the sound of the place itself. A track comes
# back only after all the others of its moment were heard, even from one night to the next.
# catalog/musics.json says which tracks go with which moment (written by tools/make_night_music.py).

const CATALOG := "res://catalog/musics.json"
const BUS := "Musique"
const SPEECH := "Voix"  # the bus of those who speak (histoire/voices.gd)
const BACK := 7.5  # dB the music steps back by while a line is said
const HOLD := 3.5  # seconds a chase goes on being heard after its last hunter gave up
const AGAIN := 25.0  # seconds within which a new chase takes up the tune of the last one

# One track being heard: its volume goes to `goal` (0 to 1) by itself.
class Deck:
	var name := ""
	var player: AudioStreamPlayer
	var level := 0.0
	var goal := 1.0
	var pace := 1.0  # per second
	var volume := 0.0  # dB at level 1
	var from := 0.0
	var tune := true  # and not the sound of a place, which does not step back for a voice

var moment := ""  # what `play` was told last
var _moments := {}
var _tracks := {}
var _airs := {}
var _bags := {}  # moment -> the tracks not heard yet
var _last := {}  # moment -> the last one heard
var _calm: Deck
var _chase: Deck
var _air: Deck
var _old: Array = []  # those fading away
var _pause := 0.0  # before the next track
var _hunt_left := 0.0
var _chase_was := ""
var _chase_at := 0.0
var _since := INF  # seconds since the last chase

static var _said := 0.0  # seconds of voice still to come
static var _yield := 0.0  # dB the music steps back by for them
static var _down := 0.0  # dB it is down by now


# The one player of music, under the Sfx autoload so that it goes on from a scene to the next.
static func dj() -> Node:
	var sfx := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")
	if sfx == null:
		return null
	var node: Node = sfx.get_node_or_null("DJ")
	if node == null:
		sfx.stop_music()  # the other games' music
		node = load("res://scripts/nuit/music.gd").new()
		node.name = "DJ"
		sfx.add_child(node)
	return node


# Its volume, apart from that of the other sounds.
static func bus() -> int:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
		var low := AudioEffectLowPassFilter.new()  # see muffle()
		low.cutoff_hz = 500.0
		AudioServer.add_bus_effect(i, low)
		AudioServer.set_bus_effect_enabled(i, 0, false)
	return i


# The voices have their volume too.
static func speech_bus() -> int:
	var i := AudioServer.get_bus_index(SPEECH)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, SPEECH)
		AudioServer.set_bus_send(i, "Master")
	return i


# Someone speaks for that long: the music makes room. share: how much of it, 1 for a scene. 0 seconds: they are done.
static func make_room(seconds: float, share := 1.0) -> void:
	_said = seconds
	_yield = BACK * share


func _init() -> void:
	bus()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	if data is Dictionary:
		_moments = data.get("moments", {})
		_tracks = data.get("tracks", {})
		_airs = data.get("airs", {})
	else:
		push_error("Music: %s is not a JSON object" % CATALOG)


# A moment begins ("" for silence). `first`: the moment its first track is taken from (the Salon does
# not sound the same after a rescue and after a disaster).
func play(what: String, first := "", fade := 1.6) -> void:
	if what == moment and first == "":
		return
	moment = what
	_let_go(_calm, fade)
	_calm = null
	_pause = 0.0
	if what != "":
		_calm = _start(what if first == "" else first, 1.0 / maxf(fade, 0.05))


# Called as long as a hunter is after the player; `near` from 0 to 1.
func hunted(near: float) -> void:
	_hunt_left = HOLD
	if _chase == null:
		var again := _since < AGAIN and _chase_was != ""
		_chase = _start("poursuite", 2.2, _chase_was if again else "", _chase_at if again else -1.0)
		if _calm != null:
			_calm.goal = 0.0
			_calm.pace = 1.6
	if _chase != null:
		_chase.goal = lerpf(0.55, 1.0, clampf(near, 0.0, 1.0))


# The chase is over at once (caught, or back in the elevator).
func calm_down(fade := 0.5) -> void:
	_hunt_left = 0.0
	if _chase != null:
		_chase_was = _chase.name
		_chase_at = _chase.player.get_playback_position() if _chase.player.playing else _chase.from
		_since = 0.0
		_let_go(_chase, fade)
		_chase = null
	if _calm != null:
		_calm.goal = 1.0
		_calm.pace = 0.4


# The sound of the place itself, under the music ("" for none).
func air(place: String, fade := 1.2) -> void:
	var name := place if _airs.has(place) else ""
	if _air != null and _air.name == name:
		return
	_let_go(_air, fade)
	_air = null
	if name != "":
		_air = _open(name, _airs[name].file, float(_airs[name].volume), 0.0, true)
		_air.tune = false
		_air.pace = 1.0 / maxf(fade, 0.05)


# From the floor, everything sounds far away.
func muffle(on: bool) -> void:
	AudioServer.set_bus_effect_enabled(bus(), 0, on)


# What is playing now: the chase if there is one, else the moment's track ("" in the pauses).
func now() -> String:
	return _chase.name if _chase != null else (_calm.name if _calm != null else "")


func _process(delta: float) -> void:
	_since += delta
	_said = maxf(0.0, _said - delta)
	var room := _yield if _said > 0.0 else 0.0
	_down = move_toward(_down, room, delta * (24.0 if room > _down else 8.0))
	if _hunt_left > 0.0:
		_hunt_left -= delta
		if _hunt_left <= 0.0:
			calm_down(2.5)
	elif _chase != null:
		calm_down(2.5)
	for deck: Deck in [_calm, _chase, _air]:
		if deck != null:
			_fade(deck, delta)
	for deck: Deck in _old.duplicate():
		_fade(deck, delta)
		if deck.level <= 0.0:
			_old.erase(deck)
			deck.player.queue_free()
	if _calm == null and moment != "" and _chase == null:
		_pause -= delta
		if _pause <= 0.0:
			_calm = _start(moment, 0.6)


func _fade(deck: Deck, delta: float) -> void:
	deck.level = move_toward(deck.level, deck.goal, deck.pace * delta)
	deck.player.volume_db = deck.volume + linear_to_db(maxf(deck.level * deck.level, 0.0001)) - (_down if deck.tune else 0.0)
	deck.player.stream_paused = deck.level <= 0.0 and deck.goal <= 0.0


func _let_go(deck: Deck, fade: float) -> void:
	if deck == null:
		return
	deck.goal = 0.0
	deck.pace = 1.0 / maxf(fade, 0.05)
	_old.append(deck)


# The next track of a moment, or `name` where it was left.
func _start(what: String, pace: float, name := "", at := -1.0) -> Deck:
	if not _moments.has(what):
		return null
	if name == "":
		name = _next(what)
	var track: Dictionary = _tracks[name]
	var deck := _open(name, track.file, float(_moments[what].volume) + float(track.gain), at if at >= 0.0 else float(track.from), false)
	deck.pace = pace
	deck.player.finished.connect(_ended.bind(deck, what))
	return deck


func _next(what: String) -> String:
	var bag: Array = _bags.get(what, [])
	if bag.is_empty():
		bag = Array(_moments[what].tracks).duplicate()
		bag.shuffle()
		if bag.size() > 1 and bag[-1] == _last.get(what, ""):  # not twice in a row
			bag.push_front(bag.pop_back())
		_bags[what] = bag
	_last[what] = bag.pop_back()
	return _last[what]


func _ended(deck: Deck, what: String) -> void:
	deck.player.queue_free()
	if deck == _chase:
		_chase = _start("poursuite", 4.0)
	elif deck == _calm:
		_calm = null
		var pause: Array = _moments[moment if _moments.has(moment) else what].pause
		_pause = randf_range(pause[0], pause[1])
	else:
		_old.erase(deck)


# The file (a few MB) is read in the background: the picture never waits for a music.
func _open(name: String, file: String, volume: float, from: float, loop: bool) -> Deck:
	var deck := Deck.new()
	deck.name = name
	deck.volume = volume
	deck.from = from
	deck.player = AudioStreamPlayer.new()
	deck.player.bus = BUS
	deck.player.volume_db = -80.0
	add_child(deck.player)
	WorkerThreadPool.add_task(_fetch.bind(deck.player.get_instance_id(), file, loop, from))
	return deck


# In another thread: the player may be gone when the file is read, so only its number is kept.
static func _fetch(player: int, file: String, loop: bool, from: float) -> void:
	_begin.call_deferred(player, _read(file, loop), from)


static func _read(file: String, loop: bool) -> AudioStream:
	if not FileAccess.file_exists(file):
		return null
	if file.get_extension() == "mp3":
		var mp3 := AudioStreamMP3.load_from_file(file)
		if mp3 != null:
			mp3.loop = loop
		return mp3
	var ogg := AudioStreamOggVorbis.load_from_file(file)
	if ogg != null:
		ogg.loop = loop
	return ogg


static func _begin(id: int, stream: AudioStream, from: float) -> void:
	var player := instance_from_id(id) as AudioStreamPlayer
	if player == null or player.is_queued_for_deletion():
		return
	if stream == null:
		push_warning("Music: a track is missing")
		return
	player.stream = stream
	player.play(from)
