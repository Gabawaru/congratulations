extends SceneTree
# Two processes going from one mode of the game to the other (tools/harness.sh modetest): a guest who asked for the
# wrong mode is taken to its host's, then everyone goes up to the town and back down to the Salon together.
#   godot --headless --path game --script res://tests/two_modes.gd -- --mode=host|join --port=7790
#     --start=arcade|histoire  --meet=nuit|histoire (where both must meet)  --plan=histoire,nuit,... (where they go next)

const Session := preload("res://scripts/nuit/session.gd")
const ArcadeModel := preload("res://scripts/nuit/nuit_model.gd")
const StoryModel := preload("res://scripts/histoire/story_model.gd")

var opts := {"mode": "host", "port": "7790", "start": "arcade", "meet": "nuit", "plan": ""}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		opts[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	Session._args_read = true
	Session.mode = opts.mode
	Session.port = int(opts.port)
	Session.upnp = false
	Session.scenes = -1
	Session.player_name = "Hôte" if opts.mode == "host" else "Pote"
	Session.save_path = "user://two-modes-%s/nuit-blanche.json" % opts.mode
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Session.save_path.get_base_dir()))
	var arcade := ArcadeModel.new()  # finished: the way up is open
	for girl: String in ArcadeModel.GIRLS:
		arcade.state.girls[girl] = {"trust": 1, "outfit": "", "colour": ""}
	arcade.save_file(Session.save_path)
	var story := StoryModel.new()  # past the prologue, which one does not leave
	story.player(Session.player_name)
	story.state.done = ["arrivee", "porte", "annonce"]
	story.save_file(Session.save_path.get_base_dir().path_join(StoryModel.SHARED))
	Session.story = opts.start == "histoire"
	if opts.mode == "join":
		await create_timer(4.0).timeout
	change_scene_to_file(Session.scene())
	await process_frame
	var good := await _meet(opts.meet)
	for to: String in opts.plan.split(",", false):
		if good:
			await create_timer(1.5).timeout
			if opts.mode == "host" and to == "histoire":
				current_scene._ask("town", [])
			elif opts.mode == "host":
				current_scene.ask("arcade", [])
			good = await _meet(to)
	await create_timer(5.0 if opts.mode == "host" else 1.0).timeout  # the host knows its guest before that one has read the place
	print("MODETEST %s: %s" % [opts.mode, "OK" if good else "FAIL"])
	quit(0 if good else 1)


# Whether both players end up together in this scene, ready to play.
func _meet(what: String) -> bool:
	var end := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < end:
		await process_frame
		var game := current_scene
		if game == null or game.scene_file_path.get_file().get_basename() != what:
			continue
		if game.peers.size() == 2 and (game.ready_to_play if what == "histoire" else game._arrived and game.phase == "hub"):
			print("MODETEST %s: together in %s" % [opts.mode, what])
			return true
	print("MODETEST %s: alone, in %s instead of %s" % [opts.mode, current_scene.scene_file_path if current_scene != null else "nothing", what])
	return false
