extends RefCounted
# Builds a walkable map from a decor .glb made by tools/unity_level2glb.py: every mesh gets a
# triangle collision, and the player starts at the "Spawn" node (the original game's camera)
# when there is floor under it, otherwise on the floor at the centre of the map.

const GlbLoader := preload("res://scripts/glb_loader.gd")
const FnopRoom := preload("res://scenes/fnop_room.tscn")
const FLOOR_SEARCH := 4.0  # metres looked down for floor under a start point
# Props smaller than this get no collision: a cup or a button cannot block anyone but can snag
# the player, and Jolt refuses the flattened triangles of the tiniest ones.
const SMALL_PROP := 0.3
const BACKFACES := true


# A folder (ending in "/") is a Fnop export: fnop_room.gd places its meshes and collisions once in the tree.
static func build(glb: String) -> Node3D:
	if glb.ends_with("/"):
		var room: Node3D = FnopRoom.instantiate()
		room.root = glb
		return room
	var model := GlbLoader.load_glb(glb)
	if model == null:
		return null
	# One static body at the map root with every triangle already in map space: a mesh at 1/100
	# under a x100 node (UFN pizzeria) has triangles too small for a per-mesh collision shape,
	# whose builder drops them as degenerate, so the player fell through that floor.
	var body := StaticBody3D.new()
	body.name = "Collision"
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var xform := _to_root(mi, model)
		if (xform * mi.get_aabb()).get_longest_axis_size() < SMALL_PROP:
			continue
		var shape := ConcavePolygonShape3D.new()
		# Both sides: a wall or a sign made of single faces must not let a body through from behind.
		shape.backface_collision = BACKFACES
		shape.set_faces(xform * mi.mesh.get_faces())
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
	model.add_child(body)
	return model


static func _to_root(node: Node3D, root: Node3D) -> Transform3D:
	var xform := Transform3D()
	while node != root:
		xform = node.transform * xform
		node = node.get_parent()
	return xform


# Start point in world space, once the map is in the tree. The floor is found in the mesh
# triangles, not through physics: new collisions are only queryable a physics step later.
static func spawn_point(map: Node3D) -> Vector3:
	var marker := map.find_child("Spawn", true, false) as Node3D
	if marker != null:
		var hit: Variant = floor_under(map, marker.global_position)
		if hit != null:
			return hit
	var box := bounds(map)
	var centre := box.get_center()
	var hit: Variant = floor_under(map, Vector3(centre.x, box.position.y + 1.7, centre.z))
	return hit if hit != null else Vector3(centre.x, box.end.y, centre.z)


static func bounds(map: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in map.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


# Highest surface within FLOOR_SEARCH below from (+10 cm), or null.
static func floor_under(map: Node3D, from: Vector3) -> Variant:
	var top := from + Vector3.UP * 0.5
	var bottom := from + Vector3.DOWN * FLOOR_SEARCH
	var best: Variant = null
	for mi: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		var to_local := mi.global_transform.affine_inverse()
		var a := to_local * top
		var b := to_local * bottom
		if not mi.get_aabb().grow(0.01).intersects_segment(a, b):
			continue
		# Tested in world space: some maps keep 1/100-scale meshes on a x100 node, whose local
		# triangles are small enough for Godot's intersection test to reject them as degenerate.
		var faces := mi.global_transform * mi.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(top, bottom, faces[i], faces[i + 1], faces[i + 2])
			if hit != null and (best == null or (hit as Vector3).y > (best as Vector3).y):
				best = hit
	return best + Vector3.UP * 0.1 if best != null else null
