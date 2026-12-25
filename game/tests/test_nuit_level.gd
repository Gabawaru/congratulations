extends RefCounted
# The prepared decors of Nuit Blanche: what they hide, and what they must not.

const Cast := preload("res://scripts/nuit/cast.gd")
const Model := preload("res://scripts/nuit/nuit_model.gd")
const EYES := Vector3(0, 1.6, 0)
const PAIRS := 700  # people in plain sight, in each decor


# What is behind walls is not drawn, but whoever can be seen is: from anywhere, anywhere.
func test_nobody_in_plain_sight_is_left_out() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var names := ["salon"]
	for floor: Dictionary in Model.FLOORS:
		if not floor.level in names:
			names.append(floor.level)
	for name: String in names:
		var level: Node3D = (load(Cast.decor(name)) as PackedScene).instantiate()
		tree.root.add_child(level)
		level.setup()
		await tree.physics_frame
		await tree.physics_frame
		var space := tree.root.world_3d.direct_space_state
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var points: PackedVector3Array = level.grid.points
		var seen := 0
		var hidden := 0
		var lost: Array[Vector3] = []
		for tried in 40000:
			if seen >= PAIRS:
				break
			var from := points[rng.randi() % points.size()]
			var to := points[rng.randi() % points.size()]
			if from.distance_to(to) < 1.0 or from.distance_to(to) > 30.0:
				continue
			level.look_from(from + EYES)
			var drawn: bool = level.shows(to)
			hidden += int(not drawn)
			for high: float in [1.65, 1.1, 0.5]:
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(from + EYES, to + Vector3.UP * high, 1)).is_empty():
					seen += 1
					if not drawn:
						lost.append(to)
					break
		level.queue_free()
		await tree.process_frame
		if seen < PAIRS:
			return "%s: only %d people in plain sight" % [name, seen]
		if lost.size() > 0:
			return "%s: %d people out of %d in plain sight are not drawn, one of them at %s" % [name, lost.size(), seen, lost[0]]
		if name == "backroom" and hidden == 0:
			return "nobody is ever left out: shows() is of no use"
	return ""
