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


func test_character_uses_toon_material() -> String:
	var s := _spawner()
	var bonfie: Node3D = s.spawn("bonfie_waitress", Transform3D())
	var reference: Node3D = preload("res://scripts/glb_loader.gd").load_glb(
		Engine.get_main_loop().root.get_node("Catalog").get_entry("bonfie_waitress")["glb"])
	var originals := {}
	for mi in reference.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			originals["%s/%d" % [mi.name, i]] = m.albedo_texture if m is BaseMaterial3D else null
	reference.free()
	var problem := ""
	var surfaces := 0
	for mi in bonfie.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			surfaces += 1
			var mat: Material = mi.get_surface_override_material(i)
			if not (mat is ShaderMaterial and mat.shader.resource_path == "res://shaders/toon.gdshader"):
				problem = "%s surface %d is not using toon.gdshader" % [mi.name, i]
				break
			var want: Texture2D = originals.get("%s/%d" % [mi.name, i])
			var got: Texture2D = mat.get_shader_parameter("albedo_texture")
			if want != null and (got == null or got.get_size() != want.get_size()):
				problem = "%s surface %d lost its original texture" % [mi.name, i]
				break
		if problem != "":
			break
	s.free()
	if surfaces == 0:
		return "bonfie has no surfaces"
	return problem


func _scene_id() -> String:
	for e in Engine.get_main_loop().root.get_node("Catalog").entries():
		if e["kind"] == "scene":
			return e["id"]
	return ""


func test_scene_only_spawns_in_an_adult_area() -> String:
	var id := _scene_id()
	if id == "":
		return "no scene in the catalog"
	var s := _spawner()
	var refused: Node3D = s.spawn(id, Transform3D())
	s.adult_area = true
	var spawned: Node3D = s.spawn(id, Transform3D())
	var was_refused := refused != null
	var did_spawn := spawned != null
	var playing := ""
	if spawned:
		var aps := spawned.find_children("*", "AnimationPlayer", true, false)
		playing = aps[0].current_animation if not aps.is_empty() else ""
	s.free()
	if was_refused:
		return "a scene must not spawn outside an adult area (restaurant floor)"
	if not did_spawn:
		return "scene did not spawn in the adult area"
	return "" if playing != "" else "scene animation should play"
