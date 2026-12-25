extends RefCounted
# The music of Nuit Blanche: every moment has its tracks, none comes back before the others were
# heard, and a chase takes over then gives back.

const Music := preload("res://scripts/nuit/music.gd")
const Model := preload("res://scripts/nuit/nuit_model.gd")
const MOMENTS := ["titre", "salon", "gagne", "perdu", "intime", "poursuite", "escorte"]


func _dj() -> Node:
	var dj: Node = Music.new()
	Engine.get_main_loop().root.add_child(dj)
	return dj


func _wait(seconds: float) -> void:
	await Engine.get_main_loop().create_timer(seconds).timeout


func test_every_moment_has_tracks_that_load() -> String:
	var dj := _dj()
	var problem := ""
	var wanted: Array = MOMENTS.duplicate()
	for floor: Dictionary in Model.FLOORS:
		var mood: String = floor.get("mood", floor.level)
		wanted.append(mood)
		if not dj._airs.has(mood) or not FileAccess.file_exists(dj._airs[mood].file):
			problem = "%s has no air" % mood
	for moment: String in wanted:
		var tracks: Array = dj._moments.get(moment, {}).get("tracks", [])
		if tracks.size() < 3:
			problem = "%s has %d tracks: always the same ones" % [moment, tracks.size()]
	for name: String in dj._tracks:
		var stream: AudioStream = Music._read(dj._tracks[name].file, false)
		if stream == null or stream.get_length() < float(dj._tracks[name].from) + 5.0:
			problem = "%s does not load" % name
	dj.free()
	return problem


func test_no_track_comes_back_before_the_others() -> String:
	var dj := _dj()
	var problem := ""
	for moment: String in dj._moments:
		var count: int = dj._moments[moment].tracks.size()
		var heard := []
		for i in count * 4:
			heard.append(dj._next(moment))
		for round in 4:
			var once := {}
			for name: String in heard.slice(round * count, (round + 1) * count):
				once[name] = true
			if once.size() != count:
				problem = "%s: %s" % [moment, heard]
		for i in heard.size() - 1:
			if heard[i] == heard[i + 1]:
				problem = "%s: %s twice in a row" % [moment, heard[i]]
	dj.free()
	return problem


func test_a_chase_takes_over_then_gives_back() -> String:
	var dj := _dj()
	dj.play("pizzeria")
	await _wait(0.3)
	var calm: String = dj.now()
	var problem := "" if calm in dj._moments.pizzeria.tracks else "the pizzeria plays %s" % calm
	dj.hunted(1.0)
	await _wait(0.4)
	var chase: String = dj.now()
	if problem == "" and not chase in dj._moments.poursuite.tracks:
		problem = "chased, and what plays is %s" % chase
	if problem == "" and not dj._chase.player.playing:
		problem = "the chase is silent"
	if problem == "" and dj._calm.goal > 0.0:
		problem = "the music of the floor goes on under the chase"
	dj._hunt_left = 0.05  # as if the hunters had given up long ago
	await _wait(0.2)
	if problem == "" and (dj.now() != calm or dj._calm.goal < 1.0):
		problem = "after the chase, %s should come back, not %s" % [calm, dj.now()]
	dj.hunted(0.5)
	if problem == "" and dj.now() != chase:
		problem = "a new chase right after should take up %s, not %s" % [chase, dj.now()]
	dj.calm_down()
	dj.play("")
	await _wait(0.1)
	if problem == "" and dj.now() != "":
		problem = "silence asked, %s plays" % dj.now()
	dj.free()
	return problem


func test_the_next_track_follows_after_a_pause() -> String:
	var dj := _dj()
	dj.play("salon")
	await _wait(0.2)
	var first: String = dj.now()
	dj._calm.player.finished.emit()
	var problem := "" if dj.now() == "" and dj._pause > 0.0 else "no pause after a track"
	dj._pause = 0.01
	await _wait(0.1)
	if problem == "" and (dj.now() == "" or dj.now() == first):
		problem = "after %s comes '%s'" % [first, dj.now()]
	dj.free()
	return problem
