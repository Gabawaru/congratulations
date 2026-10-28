extends RefCounted
# Sound catalog and the Sfx autoload.


func _sfx() -> Node:
	var s: Node = (Engine.get_main_loop() as SceneTree).root.get_node("Sfx")
	s.history.clear()
	return s


func test_all_sound_files_load() -> String:
	var s := _sfx()
	for role in s.roles():
		for path in s.files(role):
			var stream: AudioStream = s.load_stream(path)
			if stream == null or stream.get_length() <= 0.0:
				return "%s (%s) does not load" % [path, role]
	return "" if s.roles().size() >= 14 else "expected at least 14 sound roles, got %d" % s.roles().size()


func test_unknown_role_is_silent() -> String:
	var s := _sfx()
	var p: Variant = s.play("does_not_exist")
	return "" if p == null and s.history.is_empty() else "unknown role should play nothing"


func test_play_records_role() -> String:
	var s := _sfx()
	var p: Variant = s.play("pay")
	if not p is AudioStreamPlayer:
		return "play('pay') should return an AudioStreamPlayer"
	return "" if s.history == ["pay"] else "history should be ['pay'], got %s" % [s.history]


func test_music_loops_and_replaces() -> String:
	var s := _sfx()
	s.play_music("music_restaurant")
	var first: AudioStream = s.music_player().stream
	s.play_music("music_sandbox")
	var second: AudioStream = s.music_player().stream
	var loops: bool = second is AudioStreamWAV and second.loop_mode == AudioStreamWAV.LOOP_FORWARD
	s.stop_music()
	if first == second:
		return "music should switch tracks"
	return "" if loops else "music should loop"
