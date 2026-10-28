extends RefCounted
# Spawner: catalog id -> node in the world.

const SpawnerScript := preload("res://scripts/spawner.gd")


func _spawner() -> Node:
	var s: Node = SpawnerScript.new()
	Engine.get_main_loop().root.add_child(s)
	return s


func test_spawn_prop_is_rigidbody() -> String:
	var s := _spawner()
	var crate: Node3D = s.spawn("crate", Transform3D(Basis(), Vector3(0, 5, 0)))
	var ok := crate is RigidBody3D and not crate.find_children("*", "CollisionShape3D", true, false).is_empty()
	var meta: Variant = crate.get_meta("catalog_id", "") if crate else ""
	s.free()
	if not ok:
		return "crate should be a RigidBody3D with a CollisionShape3D"
	return "" if meta == "crate" else "spawned node should carry meta catalog_id"


func test_spawn_unavailable_returns_null() -> String:
	var s := _spawner()
	var n: Node3D = s.spawn("does_not_exist", Transform3D())
	s.free()
	return "" if n == null else "unknown id should spawn nothing"


func test_spawn_character_plays_idle() -> String:
	var s := _spawner()
	var bonfie: Node3D = s.spawn("bonfie_waitress", Transform3D())
	if bonfie == null:
		s.free()
		return "bonfie_waitress did not spawn"
	var ap: AnimationPlayer = bonfie.find_children("*", "AnimationPlayer", true, false)[0]
	var current := ap.current_animation
	var has_body := not bonfie.find_children("*", "StaticBody3D", true, false).is_empty()
	s.free()
	if not has_body:
		return "character should have a StaticBody3D to be aimed at"
	return "" if current == "SALUDO Bonfie edit" else "idle not playing (current: '%s')" % current
