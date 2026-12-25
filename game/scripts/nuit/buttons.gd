extends RefCounted
# The buttons beside the doors: one on the wall on each side of every shutter, and the screens of the
# keypads that the Backroom came with. A red bar: the door is shut; a green arrow: it is open. E works
# on them as on the door itself (level.gd, door_near).

const Cast := preload("res://scripts/nuit/cast.gd")
const HEIGHT := 1.3  # metres above the floor
const FAR := 16.0  # metres from which they are drawn
const GLOW := 1.7
const SHUT := Color(1.0, 0.1, 0.05)
const OPEN := Color(0.12, 1.0, 0.28)
const SCREENS := {  # level -> [middle of the screen of a keypad, where it faces]
	"backroom": [
		[Vector3(43.078, -1.54, 28.54), Vector3.LEFT], [Vector3(43.402, -1.54, 28.54), Vector3.RIGHT],
		[Vector3(49.588, -1.51, 28.5), Vector3.LEFT], [Vector3(49.922, -1.6, 28.51), Vector3.RIGHT],
		[Vector3(53.248, -1.51, 28.5), Vector3.LEFT],
	],
}

static var _look: ShaderMaterial  # the decor's own, with a colour per vertex; shared


# Puts them in a level that is in the tree and whose collisions are there.
# [{door, at, facing, node, looks: [mesh when the door is shut, when it is open]}]
static func put(map: Node3D, level: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for screen: Array in SCREENS.get(level, []):
		var door := 0
		for i in map.doors.size():
			if map.door_at(i).distance_to(screen[0]) < map.door_at(door).distance_to(screen[0]):
				door = i
		out.append(_hang(map, door, screen[0], screen[1], true))
	var space := map.get_world_3d().direct_space_state
	for i in map.doors.size():
		if map.doors[i].kind != "slide":
			continue
		var box: AABB = map.doors[i].box
		var across := Vector3.RIGHT if box.size.x < box.size.z else Vector3.BACK
		for facing: Vector3 in [across, -across]:
			var spot := _beside(space, box, facing)
			if spot != Vector3.INF:
				out.append(_hang(map, i, spot, facing, false))
	return out


# A flat piece of wall beside a shutter, as near as possible; INF when there is none.
static func _beside(space: PhysicsDirectSpaceState3D, box: AABB, facing: Vector3) -> Vector3:
	var along := Vector3(absf(facing.z), 0, absf(facing.x))
	var middle := box.get_center()
	for off: float in [0.24, 0.32, 0.42, 0.55, 0.7]:
		for side: float in [1.0, -1.0]:
			var at := Vector3(middle.x, box.position.y + HEIGHT, middle.z) + along * side * (box.size.dot(along) / 2.0 + off)
			var depths := []
			for corner: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var p := at + along * corner.x * 0.09 + Vector3.UP * corner.y * 0.13
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + facing * 0.9, p))
				if hit.is_empty() or hit.normal.dot(facing) < 0.97:
					break
				depths.append((hit.position - p).dot(facing))
			if depths.size() == 5 and depths.max() - depths.min() < 0.012 and depths.max() < 0.45:
				return at + facing * depths.max()
	return Vector3.INF


static func _hang(map: Node3D, door: int, at: Vector3, facing: Vector3, screen: bool) -> Dictionary:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = load("res://shaders/level%s.gdshader" % ("_phone" if Cast.platform() == "mobile" else ""))
		_look.set_shader_parameter("painted", true)
	var six: PackedColorArray = map.light_at(at + facing * 0.4)
	var light: Color = six[(0 if facing.x > 0.0 else 1) if absf(facing.x) > 0.5 else (4 if facing.z > 0.0 else 5)]
	var looks := [_mesh(false, light, screen), _mesh(true, light, screen)]
	var node := MeshInstance3D.new()
	node.mesh = looks[1 if map.doors[door].open else 0]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = FAR
	node.transform = Transform3D(Basis.looking_at(-facing), at)
	map.add_child(node)
	return {"door": door, "at": at, "facing": facing, "node": node, "looks": looks}


# Facing +Z, its back against the wall.
static func _mesh(open: bool, light: Color, screen: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_look)
	var lit := Color(sqrt(minf(light.r / 4.0, 1.0)), sqrt(minf(light.g / 4.0, 1.0)), sqrt(minf(light.b / 4.0, 1.0)), 0.0)
	var glow := Color(1, 1, 1, 0) * sqrt(GLOW / 4.0)
	var color := OPEN if open else SHUT
	var top := 0.003
	if screen:
		_raise(st, _plate(0.128, 0.104, 0.006), 0.0, top, color, glow)
	else:
		_raise(st, _plate(0.17, 0.25, 0.016), 0.0, 0.034, Color(0.72, 0.52, 0.09), lit)
		_raise(st, _disc(0.062), 0.034, 0.041, Color(0.05, 0.05, 0.055), lit)
		top = 0.052
		_raise(st, _disc(0.048), 0.041, top, color, glow)
	var mark := PackedVector2Array([Vector2(0.026, -0.016), Vector2(0.0, 0.024), Vector2(-0.026, -0.016)]) if open else _plate(0.058, 0.015, 0.002)
	_raise(st, mark, top, top + 0.0015, Color.WHITE, glow)
	return st.commit()


static func _plate(wide: float, high: float, cut: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for corner: Vector2 in [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		var p := corner * Vector2(wide, high) / 2.0
		var first := Vector2(-corner.x * cut, 0) if corner.x * corner.y < 0.0 else Vector2(0, -corner.y * cut)
		var second := Vector2(0, -corner.y * cut) if corner.x * corner.y < 0.0 else Vector2(-corner.x * cut, 0)
		out.append(p + first)
		out.append(p + second)
	return out


static func _disc(radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 24:
		out.append(Vector2.from_angle(TAU * k / 24.0) * radius)
	return out


# A convex shape (counterclockwise) standing out of the wall between two depths: its front and its side.
static func _raise(st: SurfaceTool, shape: PackedVector2Array, low: float, high: float, paint: Color, light: Color) -> void:
	paint = paint.srgb_to_linear()
	st.set_color(light)
	st.set_uv(Vector2.ZERO)
	st.set_uv2(Vector2(floorf(paint.r * 255.0) + 0.25 + paint.g / 2.0, paint.b))  # see `painted` in level.gdshaderinc
	st.set_normal(Vector3.BACK)
	for i in range(1, shape.size() - 1):
		for k: int in [0, i + 1, i]:
			st.add_vertex(Vector3(shape[k].x, shape[k].y, high))
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		st.set_normal(Vector3((b - a).y, (a - b).x, 0).normalized())
		for corner: Array in [[a, high], [b, high], [b, low], [a, high], [b, low], [a, low]]:
			st.add_vertex(Vector3(corner[0].x, corner[0].y, corner[1]))
