extends Node
# Sounds by role (res://catalog/sounds.json): play("pay") picks one of the role's files at random.
# WAVs, OGGs and MP3s live in the .gdignore'd assets folder and are loaded at runtime, like the glb models.
# A missing role or file is silent; history records what was played (tests).

const CATALOG := "res://catalog/sounds.json"
const MUSIC_DB := -12.0

var history: Array[String] = []

var _roles := {}
var _cache := {}
var _music: AudioStreamPlayer


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	if data is Dictionary:
		_roles = data
	else:
		push_error("Sfx: %s is not a JSON object" % CATALOG)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)


func roles() -> Array:
	return _roles.keys()


func files(role: String) -> Array:
	return _roles.get(role, [])


func load_stream(path: String) -> AudioStream:
	if not _cache.has(path):
		if not FileAccess.file_exists(path):
			_cache[path] = null
		elif path.get_extension() == "ogg":
			_cache[path] = AudioStreamOggVorbis.load_from_file(path)
		elif path.get_extension() == "mp3":
			_cache[path] = AudioStreamMP3.load_from_file(path)
		else:
			_cache[path] = AudioStreamWAV.load_from_file(path)
	return _cache[path]


func play(role: String, volume_db := 0.0) -> AudioStreamPlayer:
	var choices := files(role)
	if choices.is_empty():
		return null
	var stream := load_stream(choices.pick_random())
	if stream == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	history.append(role)
	return p


func play_music(role: String) -> void:
	var choices := files(role)
	if choices.is_empty():
		return
	var stream := load_stream(choices[0])
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	elif stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = true
	if stream and _music.stream != stream:
		_music.stream = stream
		_music.play()


func stop_music() -> void:
	_music.stop()


func music_player() -> AudioStreamPlayer:
	return _music
