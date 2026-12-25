extends RefCounted
# The characters of Nuit Blanche (scripts/nuit/actor.gd): how they stand never depends on what they did before.

const Cast := preload("res://scripts/nuit/cast.gd")


func test_a_move_forgets_the_one_before() -> String:
	for who: String in ["dr_livesey", "endo", "padoru", "maud"]:
		var fresh := _pose(who, ["idle"])
		if fresh.is_empty():
			return "%s has no prepared body" % who
		for before: String in ["walk", "run", "stun", "dance"]:
			var after := _pose(who, [before, "idle"])
			for bone: String in fresh:
				var far: float = fresh[bone].origin.distance_to(after[bone].origin)
				var turned: float = fresh[bone].basis.get_rotation_quaternion().angle_to(after[bone].basis.get_rotation_quaternion())
				if far > 0.02 or turned > 0.08:
					return "%s stands otherwise after %s: %s moved by %.2f m, turned by %.0f degrees" % [who, before, bone, far, rad_to_deg(turned)]
	return ""


# The camera inside somebody shows the inside of their head: they are not drawn then, but their name stays.
func test_nobody_is_drawn_around_the_camera() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var actor := Cast.make("maud")
	var label := Label3D.new()
	actor.add_child(label)
	root.add_child(actor)
	actor.global_position = Vector3(4, 1, 4)
	var camera := Camera3D.new()
	root.add_child(camera)
	var out := ""
	for case: Array in [[Vector3(0, 1.7, 0.5), true, false], [Vector3(0, 1.7, 0.5), false, true], [Vector3(0.2, 1.6, 0), false, false],
			[Vector3(0, 1.7, 1.1), true, true], [Vector3(0.1, 3.5, 0), true, true], [Vector3(0.1, -1.2, 0), true, true]]:
		camera.global_position = actor.global_position + case[0]
		actor.make_way(camera, case[1])
		if (actor.get_child(0) as Node3D).visible != case[2]:
			out += "%s, %s: should %sbe drawn; " % [case[0], "third person" if case[1] else "first person", "" if case[2] else "not "]
		if not label.visible or not actor.visible:
			out += "the name is gone; "
	camera.global_position = actor.global_position + Vector3.UP
	actor.make_way(camera, true)
	actor.make_way(null, true)
	if not (actor.get_child(0) as Node3D).visible:
		out += "still hidden without a camera; "
	camera.free()
	actor.free()
	return out


# Where every bone is at the first instant of the last of these moves, each played until it has taken over.
static func _pose(who: String, roles: Array) -> Dictionary:
	var actor := Cast.make(who)
	if actor == null or actor.moves == null:
		return {}
	(Engine.get_main_loop() as SceneTree).root.add_child(actor)
	actor.moves.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for role: String in roles:
		actor.play(role)
		for k in 20:
			actor.moves.advance(0.05)
	actor.moves.seek(0.0, true)
	var out := {}
	for bones: Skeleton3D in actor.find_children("*", "Skeleton3D", true, false):
		for b in bones.get_bone_count():
			out[bones.get_bone_name(b)] = bones.get_bone_global_pose(b)
	actor.free()
	return out
