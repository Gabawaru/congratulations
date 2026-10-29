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


const MapLoader := preload("res://scripts/map_loader.gd")


func _sandbox() -> Node:
	var world: Node = load("res://scenes/sandbox.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	return world


func test_every_map_loads_with_the_player_on_its_floor() -> String:
	var catalog: Node = (Engine.get_main_loop() as SceneTree).root.get_node("Catalog")
	var maps: Array = catalog.sandbox_entries().filter(func(e): return e["kind"] == "map" and e.get("glb"))
	if maps.size() < 8:
		return "expected at least 8 maps, got %d" % maps.size()
	var world := _sandbox()
	var player: CharacterBody3D = world.get_node("Player")
	for entry in maps:
		if not catalog.is_available(entry["id"]):
			world.free()
			return "%s: missing %s (run tools/import_levels.sh)" % [entry["id"], entry["glb"]]
		world.load_map(entry["id"])
		var below: Variant = MapLoader.floor_under(world.current_map, player.global_position)
		if below == null or player.global_position.y - (below as Vector3).y > 0.05:
			var at := player.global_position
			world.free()
			return "%s: no floor under the player at %s" % [entry["id"], at]
	world.free()
	return ""


func test_terrain_entry_brings_the_player_back() -> String:
	var world := _sandbox()
	var player: CharacterBody3D = world.get_node("Player")
	world.spawn_in_front("map_ufn_pizzeria")  # through the menu path
	var away: bool = player.global_position.x > 500
	world.load_map("map_terrain")
	var back: bool = player.global_position.distance_to(Vector3(0, 1, 0)) < 0.01 and player.respawn_y == -50.0
	world.free()
	return "" if away and back else "map then terrain should go to the map and back (away %s, back %s)" % [away, back]
