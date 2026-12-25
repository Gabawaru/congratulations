extends SceneTree
# The picture of each place shown by the elevator's card (scripts/nuit/lift.gd), taken in the
# prepared decors: assets/baked/pictures/<name>.webp. Needs a window:
#   godot --path game --script res://addons/nuit_bake/pictures.gd [-- --only=jeux --out=folder]

const Cast := preload("res://scripts/nuit/cast.gd")
const Model := preload("res://scripts/nuit/nuit_model.gd")
const NuitGame := preload("res://scripts/nuit/nuit.gd")
const SIZE := Vector2i(1280, 720)
# at, yaw, pitch: the camera (degrees); who: characters [id, metres ahead, metres to the right, role,
# degrees turned away from the camera]; torch: lit by the player's lamp; shine: the light the
# characters take [all around, from the front], that of the place if not said.
const SHOTS := {
	"salon": {"at": Vector3(-60.0, 2.55, 25.2), "yaw": 135.3, "pitch": -7.0, "torch": false,
		"shine": [Vector3(0.5, 0.44, 0.5), Vector3(0.5, 0.44, 0.4)],
		"who": [["bonfie-habillee", 3.6, 1.0, "idle", -6.0], ["chiku-habillee", 3.9, 2.5, "idle", -18.0], ["frenni-habillee", 4.5, -0.35, "idle", 8.0]]},
	"pizzeria": {"at": Vector3(16.8, 0.7, -3.3), "yaw": 75.0, "pitch": -5.0, "torch": true, "who": [["endo", 6.0, 0.9, "walk", 0.0]]},
	"backroom": {"at": Vector3(46.4, -1.9, 57.7), "yaw": 110.0, "pitch": -5.0, "torch": true, "who": [["dr_livesey", 4.6, 1.3, "walk", 0.0]]},
	"niveau0": {"at": Vector3(34.1, 1.5, 43.1), "yaw": 30.0, "pitch": -4.0, "torch": false, "who": [["endo", 9.0, 1.4, "idle", 0.0]]},
	"jeux": {"at": Vector3(21.0, 1.5, 14.2), "yaw": 105.0, "pitch": -6.0, "torch": false, "who": [["padoru", 6.5, 1.2, "idle", 0.0]]},
	"piscines": {"at": Vector3(0.7, 1.2, 22.5), "yaw": 270.0, "pitch": -5.0, "torch": false, "who": [["dr_livesey", 9.0, 1.8, "idle", 0.0]]},
	"ecole": {"at": Vector3(52.0, 1.5, 13.2), "yaw": 180.0, "pitch": -4.0, "torch": true, "who": [["endo", 7.5, 0.4, "run", 0.0]]},
	"parking": {"at": Vector3(0.5, 1.5, 24.1), "yaw": 262.0, "pitch": -5.0, "torch": true, "who": [["dr_livesey", 5.2, -1.6, "walk", 0.0]]},
	"pizzeria2": {"level": "pizzeria", "floor": 7, "at": Vector3(8.6, 0.7, -5.5), "yaw": 285.0, "pitch": -3.0, "torch": true, "who": [["endo", 3.4, 0.55, "run", 0.0]]},
	"backroom2": {"level": "backroom", "floor": 8, "at": Vector3(74.5, -1.5, 67.1), "yaw": 60.0, "pitch": -4.0, "torch": true, "who": [["dr_livesey", 3.6, -0.7, "run", 0.0]]},
	# Whoever caught the player, close.
	"endo": {"level": "ecole", "floor": 5, "at": Vector3(52.0, 1.5, 13.2), "yaw": 180.0, "pitch": 5.0, "torch": true, "who": [["endo", 1.0, 0.27, "idle", 0.0]]},
	"dr_livesey": {"level": "backroom", "floor": 8, "at": Vector3(47.5, -1.75, 56.6), "yaw": 135.0, "pitch": 2.0, "torch": true, "who": [["dr_livesey", 1.25, 0.4, "run", 0.0]]},
	"padoru": {"level": "backroom", "floor": 8, "at": Vector3(47.5, -2.35, 56.6), "yaw": 135.0, "pitch": 2.0, "torch": true, "who": [["padoru", 1.15, 0.35, "run", 0.0]]},
}


func _initialize() -> void:
	var only := ""
	var out := "res://assets/baked/pictures"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	root.scaling_3d_scale = 1.5
	root.positional_shadow_atlas_16_bits = false
	root.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	await process_frame
	for name: String in SHOTS:
		if only == "" or name in only.split(","):
			await _take(name, SHOTS[name], out)
	quit()


func _take(name: String, shot: Dictionary, out: String) -> void:
	var level_name: String = shot.get("level", name)
	var path := "res://assets/baked/pc/%s.scn" % level_name
	if not ResourceLoader.exists(path):
		push_error("pictures: %s is missing" % path)
		return
	var place := Node3D.new()
	root.add_child(place)
	var level: Node3D = load(path).instantiate()
	place.add_child(level)
	var floor: Dictionary = {}
	for f: Dictionary in Model.FLOORS:
		if f.get("mood", f.level) == name:
			floor = f
	var world := WorldEnvironment.new()
	world.environment = NuitGame.make_environment()
	var fog: Color = floor.get("fog", Color(0, 0, 0, 0))
	world.environment.fog_enabled = fog.a > 0.0
	world.environment.fog_light_color = Color(fog, 1.0)
	world.environment.fog_density = fog.a
	place.add_child(world)
	var strength: float = floor.get("light", 1.0)
	RenderingServer.global_shader_parameter_set("level_light", strength)
	RenderingServer.global_shader_parameter_set("level_relief", 0.06)
	RenderingServer.global_shader_parameter_set("level_flicker", Vector3(1, 0.9, 0.75))
	var cam := Camera3D.new()
	place.add_child(cam)
	cam.fov = 68.0
	cam.position = shot.at
	cam.rotation_degrees = Vector3(shot.pitch, shot.yaw, 0)
	cam.current = true
	if shot.torch:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(0.15, -0.15, 0.25)
		lamp.light_color = NuitGame.LAMP_COLOR
		lamp.light_energy = NuitGame.LAMP_ENERGY
		lamp.spot_range = 22.0
		lamp.spot_angle = NuitGame.LAMP_ANGLE
		lamp.spot_attenuation = 0.8
		lamp.spot_angle_attenuation = NuitGame.LAMP_EDGE
		lamp.shadow_enabled = true
		lamp.shadow_bias = 0.06
		lamp.shadow_normal_bias = 1.2
		cam.add_child(lamp)
	for i in 3:
		await physics_frame
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(shot.yaw))
	var right := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(shot.yaw))
	var actors := []
	for w: Array in shot.who:
		var actor: Node3D = Cast.make(w[0])
		place.add_child(actor)
		var spot: Vector3 = shot.at + ahead * w[1] + right * w[2]
		actor.global_position = level.grid.nearest(spot + Vector3.DOWN * 1.5)
		var to: Vector3 = shot.at - actor.global_position
		actor.rotation.y = atan2(to.x, to.z) + deg_to_rad(w[4])
		actor.play(w[3])
		actors.append(actor)
	level.look_from(cam.position)
	for i in 40:  # the moves are under way, the light has settled
		for actor: Node3D in actors:
			if shot.has("shine"):
				actor.shine(shot.shine[0], shot.shine[1])
			else:
				actor.light(level, strength, 0.1)
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var file := out.path_join(name + ".webp")
	image.save_webp(file, true, 0.82)
	print("PICTURE %s, %d KB" % [file, FileAccess.get_file_as_bytes(file).size() / 1024])
	place.queue_free()
	await process_frame
