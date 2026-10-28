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
