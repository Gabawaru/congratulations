extends SceneTree
# Portraits of the characters for the icon and the poster (tools/nuit-export/make_icons.py puts them
# together): each one three times, lit from the front, from behind on the left and from behind on the
# right, on a transparent background. Needs a window:
#   godot --path game --script res://addons/nuit_bake/portraits.gd -- --out=<folder> [--only=fexa] [--size=2048]

const Cast := preload("res://scripts/nuit/cast.gd")
# turn: of the body, degrees; head: pitch, yaw and roll added to the neck and the head; at: seconds
# in the move; up: middle of the picture above the head bone; tall: metres in the picture.
const WHO := {
	"fexa": {"id": "fexa-habillee", "turn": 24.0, "head": Vector3(-7, -6, 7), "at": 2.0, "up": 0.04, "tall": 1.2},
	"frenni": {"id": "frenni-habillee", "turn": -20.0, "head": Vector3(-6, 5, -5), "at": 2.0, "up": 0.07, "tall": 1.2},
	"bonfie": {"id": "bonfie-habillee", "turn": 20.0, "head": Vector3(-5, -4, 5), "at": 2.0, "up": 0.1, "tall": 1.2},
	"chiku": {"id": "chiku-habillee", "turn": 20.0, "head": Vector3(-8, -4, 6), "at": 2.0, "up": 0.04, "tall": 1.2},
	"marie": {"id": "marie-habillee", "turn": -22.0, "head": Vector3(-8, 4, -7), "at": 2.0, "up": 0.04, "tall": 1.2},
}
const LIGHTS := {
	"front": [Vector3(0.42, 0.38, 0.44), Vector3(0.62, 0.56, 0.5), Vector3(0.45, 0.75, 0.8)],
	"left": [Vector3.ZERO, Vector3(1, 1, 1), Vector3(-1.0, 0.45, -1.15)],
	"right": [Vector3.ZERO, Vector3(1, 1, 1), Vector3(1.0, 0.5, -1.15)],
}


func _initialize() -> void:
	var out := "build/portraits"
	var only := ""
	var size := 2048
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg.begins_with("--size="):
			size = int(arg.trim_prefix("--size="))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i(size, size)
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	view.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 24.0
	view.add_child(cam)
	cam.current = true
	for name: String in WHO:
		if only != "" and not name in only.split(","):
			continue
		var w: Dictionary = WHO[name]
		var actor: Node3D = Cast.make(w.id)
		view.add_child(actor)
		for shadow in actor.find_children("*", "MeshInstance3D", true, false):  # the round shadow on the floor
			shadow.visible = shadow in actor.bodies
		actor.rotation_degrees.y = w.turn
		await process_frame
		actor.moves.play("idle")
		actor.moves.seek(w.at, true)
		actor.moves.pause()
		actor.process_mode = Node.PROCESS_MODE_DISABLED
		var skeleton: Skeleton3D = actor.find_children("*", "Skeleton3D", true, false)[0]
		var head := Vector3.ZERO
		for b in skeleton.get_bone_count():
			var bone := skeleton.get_bone_name(b).to_lower()
			if bone.ends_with("neck") or bone.ends_with("head"):
				var bend := Quaternion.from_euler(w.head * PI / 180.0 / 2.0)
				skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b) * bend)
		await process_frame
		for b in skeleton.get_bone_count():
			if skeleton.get_bone_name(b).to_lower().ends_with("head"):
				head = skeleton.global_transform * skeleton.get_bone_global_pose(b).origin
		var middle := head + Vector3.UP * (0.08 + float(w.up))
		cam.position = middle + Vector3(0, 0.03, float(w.tall) / (2.0 * tan(deg_to_rad(cam.fov / 2.0))))
		cam.look_at(middle)
		for light: String in LIGHTS:
			for body in actor.bodies:
				body.set_instance_shader_parameter("around", LIGHTS[light][0])
				body.set_instance_shader_parameter("key", LIGHTS[light][1])
				body.set_instance_shader_parameter("key_from", LIGHTS[light][2])
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var image := view.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			image.save_png(out.path_join("%s-%s.png" % [name, light]))
		print("PORTRAIT %s" % name)
		actor.queue_free()
		await process_frame
	quit()
