extends RefCounted
# The spoken lines of the story. A line has a voice when its file is there: res://assets/voix/<language>/<key>.ogg,
# where the key comes from who speaks and what is said, in French (tools/make_voices.py makes them from the texts, with
# ElevenLabs). The player picks the language of the voices, what is written stays in French. Without a file in that
# language, the character babbles in syllables, at their own pitch.
# The characters have a voice each and are heard close by (say). The 320 inhabitants share eight (citizens.gd, voice), the
# units have the one of their body (units.gd, VOICES), and they are all heard from where they stand (near). Each table of
# lines says which voice has which, so that nobody is given a line their voice did not record.

const Folk := preload("res://scripts/histoire/folk.gd")
const Music := preload("res://scripts/nuit/music.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const FOLDER := "res://assets/voix/"
const REACH := 30.0  # metres: further than that, nobody hears them
const AT_ONCE := 3  # voices of the street at the same time

static var _player: AudioStreamPlayer
static var _near: Array[AudioStreamPlayer3D] = []
static var _babble := 0  # syllables still to say
static var _next := 0.0
static var _pitch := 1.0


# What is really spoken: gestures and sounds, written in brackets, are not.
static func spoken(text: String) -> String:
	var out := ""
	var deep := 0
	for c in text:
		if c == "(":
			deep += 1
		elif c == ")":
			deep = maxi(0, deep - 1)
		elif deep == 0:
			out += c
	return out.strip_edges()


static func key(who: String, text: String) -> String:
	return ("%s|%s" % [who, spoken(text)]).md5_text().substr(0, 16)


static func file(who: String, text: String) -> String:
	return FOLDER.path_join(Quality.tongue).path_join(key(who, text) + ".ogg")


static func has(who: String, text: String) -> bool:
	return FileAccess.file_exists(file(who, text))


# How a line begins, up to its first stop: that is what is recorded of those with somebody's name in them.
static func head(text: String) -> String:
	for i in range(1, text.length() - 1):
		if text[i] in ".!?:" and text[i + 1] == " " and text[i - 1] != ".":
			return text.substr(0, i + 1)
	return ""


# Its file: of the whole line, else of how it begins; "" when nothing of it was recorded.
static func recorded(who: String, text: String) -> String:
	if has(who, text):
		return file(who, text)
	var first := head(text)
	return file(who, first) if first != "" and has(who, first) else ""


# "c12" has the voice of the inhabitant number 12, a character their own.
static func voice_of(who: String) -> String:
	return Folk.person(who).get("voice", who)


# Says a line, close by; `far`: metres it comes from. Seconds it lasts, 0 when there is only babble.
static func say(who: String, text: String, far := 0.0) -> float:
	hush()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return 0.0
	if _player == null or not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.name = "Voice"
		tree.root.add_child(_player)
	var p := Folk.person(who)
	var path := recorded(voice_of(who), text)
	var stream := AudioStreamOggVorbis.load_from_file(path) if path != "" else null
	_pitch = p.get("pitch", 1.0)
	if stream != null:
		_player.stream = stream
		_player.bus = AudioServer.get_bus_name(Music.speech_bus())
		_player.pitch_scale = p.get("tone", 1.0)
		_player.volume_db = -clampf((far - 4.0) * 0.9, 0.0, 9.0)
		_player.play()
		return _begun(_after(voice_of(who), text), stream.get_length() / _player.pitch_scale, 1.0)
	var words := spoken(text)
	if words == "" or p.get("name", "") == "":
		return 0.0  # a gesture, or the narrator: read in silence
	_babble = clampi(words.length() / 7, 1, 14)
	_next = 0.0
	return 0.0


# Someone of the street says it: heard from where they are, and only syllables when it was not recorded.
# tone: a little higher or lower than the others who have the same voice; pitch: of the syllables.
static func near(node: Node3D, who: String, text: String, tone := 1.0, pitch := 1.0) -> float:
	var path := recorded(who, text)
	if path == "" or _player != null and is_instance_valid(_player) and _player.playing:
		chirp(pitch, spoken(text).length())
		return 0.0
	_near = _near.filter(func(p: Variant) -> bool: return is_instance_valid(p) and p.playing)
	for p in _near.duplicate():  # nobody says two things at once
		if p.get_parent() == node or _near.size() >= AT_ONCE and p == _near[0]:
			p.queue_free()
			_near.erase(p)
	var stream := AudioStreamOggVorbis.load_from_file(path)
	if stream == null:
		return 0.0
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = AudioServer.get_bus_name(Music.speech_bus())
	p.pitch_scale = tone
	p.unit_size = 6.0  # the camera stands a few metres behind the player: no fainter for that
	p.max_db = 0.0
	p.max_distance = REACH + 6.0
	p.panning_strength = 0.6
	node.add_child(p)
	p.position.y = 1.5
	p.finished.connect(p.queue_free)
	p.play()
	_near.append(p)
	_pitch = pitch
	return _begun(_after(who, text), stream.get_length() / tone, 0.5)


# The letters that were not recorded, after the beginning that was.
static func _after(who: String, text: String) -> int:
	return 0 if has(who, text) else text.length() - head(text).length()


# The music makes room, and what was not recorded is babbled once the voice is done.
static func _begun(rest: int, seconds: float, share: float) -> float:
	Music.make_room(seconds + 0.2, share)
	_babble = clampi(rest / 8, 1, 10) if rest > 0 else 0
	_next = seconds
	return seconds + _babble * 0.14


# Someone without a recorded voice says something: only syllables.
static func chirp(pitch: float, letters: int) -> void:
	if _player != null and is_instance_valid(_player) and _player.playing:
		return
	_babble = clampi(letters / 9, 1, 8)
	_pitch = pitch
	_next = 0.0


# Called every frame while a line is on screen.
static func babble(delta: float) -> void:
	if _babble <= 0:
		return
	_next -= delta
	if _next > 0.0:
		return
	_babble -= 1
	_next = randf_range(0.10, 0.17)
	var sfx := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")
	if sfx != null:
		var p: AudioStreamPlayer = sfx.play("voice", -13.0)
		if p != null:
			p.bus = AudioServer.get_bus_name(Music.speech_bus())
			p.pitch_scale = _pitch * randf_range(0.92, 1.1)


# Everyone is silent, at once.
static func hush() -> void:
	_babble = 0
	Music.make_room(0.0)
	if _player != null and is_instance_valid(_player):
		_player.stop()
	for p in _near:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	_near.clear()
