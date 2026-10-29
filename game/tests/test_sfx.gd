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


func _restaurant() -> Node:
	var r: Node = load("res://scenes/restaurant.tscn").instantiate()
	r.save_path = ""
	(Engine.get_main_loop() as SceneTree).root.add_child(r)
	return r


func test_restaurant_plays_its_music() -> String:
	var s := _sfx()
	var r := _restaurant()
	var stream: AudioStream = s.music_player().stream
	var playing: bool = s.music_player().playing
	r.free()
	s.stop_music()
	return "" if playing and stream == s.load_stream(s.files("music_restaurant")[0]) else "restaurant music should play"


func test_service_plays_its_sounds() -> String:
	var s := _sfx()
	var r := _restaurant()
	for i in 900:  # 90 s of service with the serving bot
		r._bot_step()
		r.advance(0.1)
	r.free()
	for role in ["door_in", "turnstile", "order", "cook_start", "cook_done", "pickup", "pay"]:
		if not role in s.history:
			return "missing sound '%s' during service (heard %s)" % [role, s.history]
	return ""


func test_tablet_sounds() -> String:
	var s := _sfx()
	var r := _restaurant()
	r.tablet.toggle()
	r.tablet.toggle()
	r.free()
	return "" if "tablet_open" in s.history and "tablet_close" in s.history else "tablet should click open and closed"


func test_footsteps_every_half_meter() -> String:
	var s := _sfx()
	var p: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(p)
	p.step_role = "step_wood"
	p.footsteps(1.2)
	p.free()
	return "" if s.history.count("step_wood") == 2 else "1.2 m should give 2 steps, got %s" % [s.history]


func test_tool_mode_change_blips() -> String:
	var s := _sfx()
	var tool: Node3D = load("res://scripts/tool_gun.gd").new()
	tool.cycle_mode(1)
	tool.free()
	return "" if "tool_mode" in s.history else "changing tool mode should blip"


func test_ogg_music_loads_and_loops() -> String:
	var s := _sfx()
	s.play_music("music_gw")
	var stream: AudioStream = s.music_player().stream
	s.stop_music()
	if not stream is AudioStreamOggVorbis:
		return "music_gw should be an OGG stream, got %s" % [stream]
	return "" if stream.loop else "OGG music should loop"


func test_mp3_music_loads_and_loops() -> String:
	var s := _sfx()
	s.play_music("music_shc")
	var stream: AudioStream = s.music_player().stream
	s.stop_music()
	if not stream is AudioStreamMP3:
		return "music_shc should be an MP3 stream, got %s" % [stream]
	return "" if stream.loop else "MP3 music should loop"
