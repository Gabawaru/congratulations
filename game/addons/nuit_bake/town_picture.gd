extends SceneTree
# The pictures of the town, taken in the story mode itself: assets/baked/pictures/ville*.webp, for its loading card and
# for its page of the title screen. Needs a window:
#   godot --path game --script res://addons/nuit_bake/town_picture.gd [-- --only=ville --out=folder]

const Session := preload("res://scripts/nuit/session.gd")
const Cast := preload("res://scripts/nuit/cast.gd")
const StoryModel := preload("res://scripts/histoire/story_model.gd")
const SIZE := Vector2i(1600, 900)
# eye, to: the camera; hour; who: [character, place, the way it faces in degrees, move]
const SHOTS := {
	"ville": {"eye": Vector3(187.0, 1.5, 178.6), "to": Vector3(194.4, 3.7, 168.0), "hour": 21.5, "who": [
		["bonfie-habillee", Vector3(188.3, 0.02, 174.0), 330.0, "wave"], ["frenni-habillee", Vector3(190.0, 0.02, 174.4), 322.0, "idle"], ["fexa-habillee", Vector3(191.3, 0.02, 175.6), 305.0, "talk"]]},
	"ville2": {"eye": Vector3(108.0, 1.5, 204.0), "to": Vector3(140.0, 7.6, 236.0), "hour": 20.6, "who": [
		["chiku-habillee", Vector3(111.9, -0.3, 206.1), 232.0, "wave"], ["goldie-habillee", Vector3(111.9, -0.3, 207.7), 215.0, "idle"]]},
	"ville3": {"eye": Vector3(131.0, 1.5, 180.5), "to": Vector3(123.9, 4.2, 168.0), "hour": 22.5, "who": [
		["marie-habillee", Vector3(129.9, 0.02, 176.1), 22.0, "idle"], ["type0-habillee", Vector3(130.7, 0.02, 175.2), 14.0, "talk"]]},
}

var actors := []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := ""
	var out := "res://assets/baked/pictures"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	root.size = SIZE
	Session._args_read = true
	Session.mode = "solo"
	Session.save_path = "user://town-picture/nuit-blanche.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Session.save_path.get_base_dir()))
	var model := StoryModel.new()
	model.player(Session.player_name)
	model.state.done = ["arrivee"]
	model.save_file(Session.save_path.get_base_dir().path_join(StoryModel.SHARED))
	load("res://scripts/histoire/noel.gd").season = 0  # the same all year round
	var game: Node3D = load("res://scenes/histoire.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.ready_to_play:
		await process_frame
	game.quest._pause = 1e9
	root.msaa_3d = Viewport.MSAA_4X
	root.scaling_3d_scale = 1.5
	game.ui.visible = false
	RenderingServer.frame_pre_draw.connect(_clear_the_view.bind(game))
	var camera := Camera3D.new()
	camera.fov = 58.0
	camera.far = 1500.0
	game.add_child(camera)
	for name: String in SHOTS:
		if only != "" and not name in only.split(","):
			continue
		var shot: Dictionary = SHOTS[name]
		var away: Vector3 = (shot.eye - shot.to) * Vector3(1, 0, 1)
		game.place_player(shot.eye + away.normalized() * 1.5, 0.0)
		game._me.visible = false
		game.model.state.minute = shot.hour * 60.0
		game.sky.set_hour(shot.hour)
		camera.look_at_from_position(shot.eye, shot.to)
		camera.make_current()
		actors = []
		for w: Array in shot.who:
			var actor: Node3D = Cast.make(w[0])
			game.add_child(actor)
			actor.global_position = w[1]
			actor.rotation_degrees.y = w[2]
			actor.play(w[3])
			actors.append(actor)
		for i in 150:  # people and cars come, the light settles
			for actor: Node3D in actors:
				actor.light(game.town, 1.0, 0.1)
				actor.film(shot.eye)
			game._me.visible = false
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var file := out.path_join(name + ".webp")
		image.save_webp(file, true, 0.82)
		print("PICTURE %s, %d KB" % [file, FileAccess.get_file_as_bytes(file).size() / 1024])
		for actor: Node3D in actors:
			actor.queue_free()
		actors = []
	quit()


# Nobody walks through those who pose, nor right in front of the camera.
func _clear_the_view(game: Node3D) -> void:
	var eye := root.get_viewport().get_camera_3d().global_position
	for w: Dictionary in game.people.walkers:
		var node: Node3D = w.node
		if node != null and node.visible:
			node.visible = node.global_position.distance_to(eye) > 6.5 and not actors.any(func(a: Node3D) -> bool: return a.global_position.distance_to(node.global_position) < 2.2)
