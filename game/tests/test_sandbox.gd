extends RefCounted
# The sandbox map: ground, player, spawner with 4 crates already placed.


func test_sandbox_scene_has_player_ground_and_crates() -> String:
	var scene: PackedScene = load("res://scenes/sandbox.tscn")
	if scene == null:
		return "res://scenes/sandbox.tscn does not load"
	var world: Node = scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var player := world.get_node_or_null("Player")
	var spawner := world.get_node_or_null("Spawner")
	var ground := world.get_node_or_null("Ground")
	var missing := [player == null, ground == null, spawner == null]
	var crates := spawner.get_children().filter(func(n): return n.get_meta("catalog_id", "") == "crate").size() if spawner else 0
	world.free()
	if true in missing:
		return "missing Player/Ground/Spawner: %s" % [missing]
	return "" if crates == 4 else "expected 4 crates, got %d" % crates


func test_menu_spawns_three_meters_in_front_of_player() -> String:
	var world: Node = load("res://scenes/sandbox.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var menu := world.find_children("*", "Control", true, false).filter(func(c): return c.has_signal("spawn_requested"))
	if menu.is_empty():
		world.free()
		return "sandbox has no spawn menu"
	menu[0].spawn_requested.emit("ball")
	var player: Node3D = world.get_node("Player")
	var balls := world.get_node("Spawner").get_children().filter(func(n): return n.get_meta("catalog_id", "") == "ball")
	var dist: float = (balls[0].global_position - player.global_position).length() if balls.size() == 1 else -1.0
	world.free()
	if dist < 0:
		return "expected exactly one ball spawned"
	return "" if absf(dist - 3.0) < 0.6 else "ball should appear ~3 m from the player, got %.2f m" % dist


# Firm limit: adult scenes in the sandbox (and basements), never on the restaurant floor.
func test_only_the_sandbox_is_an_adult_area() -> String:
	var flags := {}
	for path in ["res://scenes/sandbox.tscn", "res://scenes/restaurant.tscn"]:
		var world: Node = (load(path) as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(world)
		flags[path] = world.get_node("Spawner").adult_area
		world.free()
	if not flags["res://scenes/sandbox.tscn"]:
		return "the sandbox spawner should allow scenes"
	return "" if not flags["res://scenes/restaurant.tscn"] else "the restaurant floor must never allow scenes"
