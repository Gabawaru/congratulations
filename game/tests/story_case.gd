extends RefCounted
# What the tests that play the story mode headless share: the town on its own save, a clock that goes faster, and
# the robot that plays (story_bot.gd).

const Session := preload("res://scripts/nuit/session.gd")
const Model := preload("res://scripts/histoire/story_model.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Gigs := preload("res://scripts/histoire/gigs.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const StoryScene := preload("res://scenes/histoire.tscn")
const Bot := preload("res://tests/story_bot.gd")
const Arcade := preload("res://scripts/nuit/nuit_model.gd")
const FOLDER := "user://test-histoire"
const FAST := 4.0  # seconds of the game in a second

var bot: RefCounted
var _purse := 0  # the coins of the arcade's save


# The town, with these missions already done. Null when it never opened.
func _town(done := [], hour := 14.0) -> Node3D:
	Session.mode = "solo"
	Session.again = false
	Session.player_name = "Alex"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	Session.save_path = FOLDER + "/nuit-blanche.json"
	_forget()
	if _purse > 0:
		var a := Arcade.new()
		a.state.tokens = _purse
		a.save_file(Session.save_path)
	if not done.is_empty():
		var m := Model.new()
		m.player("Alex").arms.append("impulsion")
		m.state.done.append_array(done)
		m.state.minute = int(hour * 60.0)
		m.save_file(FOLDER + "/histoire.json")
	var game: Node3D = StoryScene.instantiate()
	game.autoplay = true
	var tree: SceneTree = Engine.get_main_loop()
	tree.root.add_child(game)
	var began := Time.get_ticks_msec()
	while not game.ready_to_play and Time.get_ticks_msec() - began < 60000:
		await tree.process_frame
	if not game.ready_to_play:
		await _close(game)
		return null
	Engine.time_scale = FAST
	Engine.physics_ticks_per_second = int(60 * FAST)
	bot = Bot.new(game)
	return game


# Nothing but what the test asks for: no mission, no street event.
func _calm(game: Node3D) -> void:
	game.model.state.mission = ""
	game.quest.run = {}
	game.quest._pause = 1e9


func _close(game: Node3D) -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	game.queue_free()
	for i in 3:
		await Engine.get_main_loop().process_frame
	_forget()


func _forget() -> void:
	for f: String in ["nuit-blanche.json", "histoire.json"]:
		if FileAccess.file_exists(FOLDER + "/" + f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER + "/" + f))


# Waits for that, at most so many seconds of the game.
func _wait(check: Callable, seconds: float) -> bool:
	var tree: SceneTree = Engine.get_main_loop()
	var left := seconds
	while left > 0.0:
		if check.call():
			return true
		await tree.process_frame
		left -= tree.root.get_process_delta_time()
	return check.call()


# The robot plays until that is true; "" or where it stayed stuck for so many seconds of the game.
func _play(game: Node3D, over: Callable, stuck := 45.0) -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var last := ""
	var since := 0.0
	while not over.call():
		var run: Dictionary = game.quest.run
		var now := "%s %s/%s/%s/%s/%s, %d m" % [game.model.state.mission if game.model.state.gig == "" else game.model.state.gig, game.model.state.step, run.get("do", "-"), run.get("count", 0), run.get("k", 0), game.cutscene.at if game.scene_on() else -1, bot._along]  # somebody who is led a long way is not stuck
		since = 0.0 if now != last else since + tree.root.get_process_delta_time()
		last = now
		if since > stuck:
			return "stuck at %s (%s)" % [now, game.quest.live.get("text", "")]
		bot.step()
		await tree.process_frame
	return ""
