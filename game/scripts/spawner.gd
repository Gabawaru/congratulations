extends Node3D
# Turns a catalog id into a node in the world (as a child of this node).
# Props become RigidBody3D; characters become a Node3D with a capsule StaticBody3D (so the tool
# can aim at them) and play their idle animation. Every spawned root carries meta "catalog_id".

const GlbLoader := preload("res://scripts/glb_loader.gd")
const Outfits := preload("res://scripts/outfits.gd")
const TOON := preload("res://shaders/toon.gdshader")
const TOON_OUTLINE := preload("res://shaders/toon_outline.gdshader")
const CHARACTER_RADIUS := 0.35
const CHARACTER_HEIGHT := 1.75

# Scenes (adult content) spawn only where this is true: the sandbox and basements, never the
# restaurant floor, whose spawner keeps the default.
var adult_area := false


func _catalog() -> Node:
	return get_node("/root/Catalog")


func spawn(id: String, xform: Transform3D) -> Node3D:
	var catalog := _catalog()
	if not catalog.is_available(id):
		return null
	var entry: Dictionary = catalog.get_entry(id)
	if entry["kind"] == "scene" and not adult_area:
		return null
	var node: Node3D = _make_prop(entry) if entry["kind"] == "prop" else _make_character(entry)
	if node == null:
		return null
	node.name = id
	node.set_meta("catalog_id", id)
	add_child(node, true)
	node.global_transform = xform
	if entry["kind"] != "prop":
		Outfits.apply(node, entry, entry.get("default_outfit") if entry.get("default_outfit") else "")
	if entry["kind"] != "prop" and entry.get("idle"):
		var players := node.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty() and players[0].has_animation(entry["idle"]):
			players[0].play(entry["idle"])
	return node


func _make_prop(entry: Dictionary) -> Node3D:
	var body := RigidBody3D.new()
	var size := Vector3(1, 1, 1)
	if entry.get("size") is Array and entry["size"].size() == 3:
		size = Vector3(entry["size"][0], entry["size"][1], entry["size"][2])
	var shape: Shape3D
	var mesh: Mesh
	if entry.get("glb"):
		var model := GlbLoader.load_glb(entry["glb"])
		if model == null:
			return null
		body.add_child(model)
		var box := BoxShape3D.new()
		box.size = _bounds(model).size
		shape = box
	else:
		match entry.get("shape", "box"):
			"sphere":
				shape = SphereShape3D.new(); shape.radius = size.x / 2.0
				mesh = SphereMesh.new(); mesh.radius = size.x / 2.0; mesh.height = size.x
			"cylinder":
				shape = CylinderShape3D.new(); shape.radius = size.x / 2.0; shape.height = size.y
				mesh = CylinderMesh.new(); mesh.top_radius = size.x / 2.0; mesh.bottom_radius = size.x / 2.0; mesh.height = size.y
			_:
				shape = BoxShape3D.new(); shape.size = size
				mesh = BoxMesh.new(); mesh.size = size
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		body.add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.mass = maxf(size.x * size.y * size.z * 20.0, 1.0)
	return body


func _make_character(entry: Dictionary) -> Node3D:
	var model := GlbLoader.load_glb(entry["glb"])
	if model == null:
		return null
	_apply_toon(model)
	var root := Node3D.new()
	root.add_child(model)
	var body := StaticBody3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = CHARACTER_RADIUS
	capsule.height = CHARACTER_HEIGHT
	var col := CollisionShape3D.new()
	col.shape = capsule
	col.position.y = CHARACTER_HEIGHT / 2.0
	body.add_child(col)
	root.add_child(body)
	return root


# Replaces each surface's glTF material by the toon shader, keeping its texture and color.
func _apply_toon(model: Node3D) -> void:
	var outline := ShaderMaterial.new()
	outline.shader = TOON_OUTLINE
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			var toon := ShaderMaterial.new()
			toon.shader = TOON
			if src is BaseMaterial3D:
				toon.set_shader_parameter("albedo_texture", src.albedo_texture)
				toon.set_shader_parameter("albedo_color", src.albedo_color)
				toon.set_shader_parameter("alpha_scissor", src.alpha_scissor_threshold)
			toon.next_pass = outline
			mi.set_surface_override_material(i, toon)


func _bounds(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
