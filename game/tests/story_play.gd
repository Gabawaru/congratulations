extends SceneTree
# Plays the whole story mode by itself, as fast as it goes: every mission, contract, chapter of the endless stories and
# street event must come to its end. Alone, or by two: then the guest does everything and the host only watches.
# tools/harness.sh storytest runs it. godot --headless --path game --script res://tests/story_play.gd -- --what=story,side,contracts,endless,street
# [--part=k/n: only one mission, contract... in n] [--mode=solo|host|join --port=N] [--stuck=seconds of the game]

const Session := preload("res://scripts/nuit/session.gd")
const Model := preload("res://scripts/histoire/story_model.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Gigs := preload("res://scripts/histoire/gigs.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Bot := preload("res://tests/story_bot.gd")
const ENDLESS := 16  # how many chapters of the endless stories: one of each tale

var opts := {"what": "story", "part": "0/1", "mode": "solo", "port": "7795", "stuck": "40"}
var game: Node3D
var bot: RefCounted
var bad := 0
var done := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			opts[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1)
	_go.call_deferred()


func _go() -> void:
	Session.mode = opts.mode
	Session._args_read = true
	Session.upnp = false
	Session.port = int(opts.port)
	Session.player_name = "Alex" if opts.mode != "join" else "Sam"
	var folder: String = "user://histoire-%s-%s" % [opts.mode, opts.port]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	Session.save_path = folder + "/nuit-blanche.json"
	for f: String in ["nuit-blanche.json", "histoire.json"]:
		if FileAccess.file_exists(folder + "/" + f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder + "/" + f))
	if opts.mode == "join":
		await create_timer(3.0).timeout
	var what: PackedStringArray = opts.what.split(",")
	var parts: PackedStringArray = opts.part.split("/")
	var main: Array = Missions.LIST.filter(func(m: Dictionary) -> bool: return not m.get("side", false)).map(func(m: Dictionary) -> String: return m.id)
	# a part of the story begins with all that comes before it done
	var first := main.size() * int(parts[0]) / int(parts[1])
	var last := main.size() * (int(parts[0]) + 1) / int(parts[1])
	if opts.mode != "join" and not (what[0] == "story" and first == 0):
		var m := Model.new()
		m.player("Alex").arms.append("impulsion")
		m.player("Sam").arms.append("impulsion")
		m.state.done.append_array(main.slice(0, first) if what[0] == "story" else main.slice(0, main.size() - 1))
		m.state.minute = 10 * 60
		m.save_file(folder + "/histoire.json")
	game = (load("res://scenes/histoire.tscn") as PackedScene).instantiate()
	game.autoplay = true
	root.add_child(game)
	current_scene = game
	if not await _real(func() -> bool: return game.ready_to_play, 60.0):
		_say("the town did not open")
		quit(1)
		return
	bot = Bot.new(game)
	if opts.mode == "join":  # until the host is gone
		while is_instance_valid(game) and current_scene == game and game.peers.size() > 1:
			bot.step()
			await process_frame
		_say("over, %d times E" % bot.pressed.size())
		quit(0)
		return
	if opts.mode == "host":
		bot.idle = true
		if not await _real(func() -> bool:
			bot.step()
			return game.peers.size() == 2 and game.peers.values().all(func(p: Dictionary) -> bool: return p.ready), 40.0):
			_say("nobody came")
			quit(1)
			return
	for kind in what:
		match kind:
			"story":
				await _story(main.slice(first, last))
			"side":
				_calm()
				game.quest._pause = 0.0
				if not "finale" in game.model.state.done:
					game.model.state.done.append("finale")
				game.show_winter = true
				Missions.winter = true
				await _story(Missions.LIST.filter(func(m: Dictionary) -> bool: return m.get("side", false)).map(func(m: Dictionary) -> String: return m.id))
			"contracts":
				var keys: Array = Gigs.ALL.keys()
				await _contracts(keys.filter(func(key: String) -> bool: return keys.find(key) % int(parts[1]) == int(parts[0])).map(func(key: String) -> Dictionary: return Gigs.offer(key, 7 + key.length(), 1)))
			"endless":
				var some := []
				for n in range(int(parts[0]), ENDLESS, int(parts[1])):
					some.append({"id": "dossier-%d-%d" % [n + 1, n % 4], "key": "dossier", "seed": n + 1, "side": "ville" if n % 2 == 0 else "rue", "rank": 1 + n % 9, "part": n % 4})
				await _contracts(some)
			"street":
				await _street(int(parts[0]), int(parts[1]))
	_say("%d played to the end, %d not" % [done, bad])
	quit(1 if bad > 0 or done == 0 else 0)


func _say(text: String) -> void:
	print("STORYTEST %s: %s" % [opts.mode, text])


func _real(check: Callable, seconds: float) -> bool:
	var began := Time.get_ticks_msec()
	while not check.call():
		if Time.get_ticks_msec() - began > seconds * 1000.0:
			return false
		await process_frame
	return true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _calm() -> void:
	game.model.state.mission = ""
	game.model.state.step = 0
	game.model.state.gigs.clear()
	game.model.state.gig = ""
	game.heat.clear()
	game.quest.refresh()


# The robot plays (on this machine, or the guest's on the other) until that is so.
func _play(name: String, over: Callable) -> bool:
	var last := ""
	var since := 0.0
	var began := Time.get_ticks_msec()
	while not over.call():
		var run: Dictionary = game.quest.run
		var walks := str(game.people.at_of(run.tail).snapped(Vector2(6, 6))) if run.get("do", "") == "tail" and run.get("tail", -1) >= 0 else ""
		var now := walks + "%s/%s/%s/%s/%s/%s/%s" % [game.heat.stars, str(game.jobs.now).hash(), game.model.state.step, run.get("do", "-"), run.get("count", 0), run.get("k", 0), game.cutscene.at if game.scene_on() else -1]
		since = 0.0 if now != last else since + root.get_process_delta_time()
		last = now
		if since > float(opts.stuck):
			bad += 1
			_say("%s STUCK at %s, « %s »" % [name, now, game.quest.live.get("text", "")])
			return false
		bot.step()
		await process_frame
	done += 1
	print("  %s: %.1f s" % [name, (Time.get_ticks_msec() - began) / 1000.0])
	return true


func _story(ids: Array) -> void:
	for id: String in ids:
		await _real(func() -> bool: return game.model.state.mission != "" or game.scene_on() or not game.quest._pause > 0.0, 8.0)
		if game.model.state.mission == "" and not id in game.model.state.done:
			game.ask("start", [id])
			await _frames(3)
		if game.model.state.mission != id and not id in game.model.state.done:
			bad += 1
			_say("%s does not begin (under way: %s)" % [id, game.model.state.mission])
			return
		if not await _play(id, func() -> bool: return id in game.model.state.done):
			return


func _contracts(offers: Array) -> void:
	for o: Dictionary in offers:
		_calm()
		await _frames(3)
		var why: String = game.model.accept(o)
		if why != "":
			bad += 1
			_say("%s refused: %s" % [o.id, why])
			continue
		game.quest._begin(o.id)
		await _play("%s (%s)" % [Gigs.make(o).title, o.id], func() -> bool: return game.quest.run.is_empty() or game.model.state.gig != o.id)


func _street(part: int, parts_of: int) -> void:
	_calm()
	game.quest._pause = 1e9
	game.model.like(game.my_name(), "chiku", 30)
	var kinds: Array = game.events.KINDS.keys()
	for kind: String in kinds.filter(func(k: String) -> bool: return kinds.find(k) % parts_of == part):
		game.model.state.minute = 11 * 60 if kind == "rdv" else int((game.events.KINDS[kind][1] + 1.0) * 60.0) % 1440
		game.place_player(Places.at(["pizzeria", "journal", "beach", "clinique"][done % 4]), 0.0)
		await _frames(40)
		var began := false
		for n in 5:
			began = began or game.events.begin(kind, game.me())
			await _frames(4)
		if not began:
			bad += 1
			_say("%s does not begin" % kind)
			continue
		var left := 180.0
		while not game.events.now.is_empty() and left > 0.0:
			bot.step_event()
			await process_frame
			left -= root.get_process_delta_time()
			if left < 165.0 and kind in ["pluie", "defile", "patrouille"] and not game.events.now.is_empty():  # nothing more to see
				game.events.now.left = minf(game.events.now.left, 0.5)
		if left > 0.0:
			done += 1
		else:
			bad += 1
			_say("%s never ends" % kind)
			game.events.end("")
		await _frames(5)
