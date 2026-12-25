extends RefCounted
# What lies about in the basements: arcade tokens, batteries, a page of the notebook; one mesh and one draw each.

const SHADER := preload("res://shaders/pickup.gdshader")
const SIDES := 28

static var _made := {}  # kind -> Mesh, shared


static func make(kind: String) -> MeshInstance3D:
	if not _made.has(kind):
		_made[kind] = {"token": _token, "battery": _battery, "page": _page}[kind].call()
	var out := MeshInstance3D.new()
	out.mesh = _made[kind]
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3(-0.22, -0.26, -0.22), Vector3(0.44, 0.52, 0.44))  # it turns in the shader
	return out


static func _token() -> Mesh:
	var gold := Color(1.0, 0.78, 0.24, 1.0)
	var worn := Color(0.86, 0.55, 0.1, 0.5)
	var st := _start()
	var stand := Basis(Vector3.RIGHT, PI / 2.0)  # on its edge
	_lathe(st, stand, [[0.0, 0.012, worn], [0.128, 0.012, worn], [0.138, 0.024, gold], [0.16, 0.024, gold], [0.172, 0.012, gold],
		[0.172, -0.012, worn], [0.16, -0.024, gold], [0.138, -0.024, gold], [0.128, -0.012, worn], [0.0, -0.012, worn]])
	var star := PackedVector2Array()
	for k in 10:
		star.append(Vector2.from_angle(PI / 2.0 + k * PI / 5.0) * (0.104 if k % 2 == 0 else 0.046))
	for side: float in [1.0, -1.0]:
		_stamp(st, star, side, 0.012, 0.021, gold)
	return _finish(st)


static func _battery() -> Mesh:
	var steel := Color(0.78, 0.8, 0.84, 1.0)
	var green := Color(0.16, 0.86, 0.32, 0.5)
	var black := Color(0.05, 0.06, 0.07, 0.35)
	var st := _start()
	var lean := Basis(Vector3.BACK, deg_to_rad(14.0))
	_lathe(st, lean, [[0.0, 0.19, steel], [0.034, 0.19, steel], [0.034, 0.16, steel], [0.078, 0.16, steel], [0.088, 0.148, steel],
		[0.088, 0.125, steel], [0.088, 0.1249, green], [0.088, -0.07, green], [0.088, -0.0701, black], [0.088, -0.145, black],
		[0.088, -0.1451, steel], [0.078, -0.17, steel], [0.0, -0.17, steel]])
	var bolt := PackedVector2Array([Vector2(0.012, 0.1), Vector2(-0.034, 0.018), Vector2(-0.006, 0.018), Vector2(-0.014, -0.05), Vector2(0.034, 0.038), Vector2(0.006, 0.038)])
	for side: float in [1.0, -1.0]:
		_stamp(st, bolt, side, 0.084, 0.0905, Color(1.0, 0.95, 0.6, 0.0), lean)
	return _finish(st)


# Torn off a pad, written on both sides.
static func _page() -> Mesh:
	var paper := Color(1.0, 0.94, 0.76, 0.2)
	var ink := Color(0.17, 0.2, 0.45, 0.0)
	var st := _start()
	var lean := Basis(Vector3.BACK, deg_to_rad(-9.0))
	for side: float in [1.0, -1.0]:
		_stamp(st, _sheet(-0.11, -0.15, 0.11, 0.15), side, 0.0, 0.005, paper, lean)
		_stamp(st, _sheet(-0.11, 0.122, 0.11, 0.15), side, 0.005, 0.012, Color(0.62, 0.16, 0.14, 0.3), lean)
		for k in 8:
			var y := 0.092 - k * 0.028
			_stamp(st, _sheet(-0.085, y - 0.004, 0.085 - 0.034 * ((k * 5) % 3), y + 0.004), side, 0.005, 0.0062, ink, lean)
	return _finish(st)


static func _sheet(left: float, low: float, right: float, high: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(left, low), Vector2(right, low), Vector2(right, high), Vector2(left, high)])


static func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(st: SurfaceTool) -> Mesh:
	var out := st.commit()
	var look := ShaderMaterial.new()
	look.shader = SHADER
	out.surface_set_material(0, look)
	return out


static func _corner(st: SurfaceTool, turn: Basis, at: Vector3, normal: Vector3, color: Color) -> void:
	st.set_color(color)
	st.set_normal((turn * normal).normalized())
	st.add_vertex(turn * at)


# A shape turned about its axis (Y): points [radius, height, colour] from its top to its bottom.
static func _lathe(st: SurfaceTool, turn: Basis, points: Array) -> void:
	for p in points.size() - 1:
		var a: Array = points[p]
		var b: Array = points[p + 1]
		var slope := Vector2(a[1] - b[1], b[0] - a[0])  # outwards, upwards
		if slope.length() < 0.0005:
			continue
		for k in SIDES:
			var corners := []
			for step: Array in [[k, a], [k + 1, a], [k + 1, b], [k, b]]:
				var angle: float = TAU * step[0] / SIDES
				var out := Vector3(cos(angle), 0.0, sin(angle))
				corners.append([out * step[1][0] + Vector3.UP * step[1][1], out * slope.x + Vector3.UP * slope.y, a[2]])
			for i: int in [0, 2, 1, 0, 3, 2]:
				_corner(st, turn, corners[i][0], corners[i][1], corners[i][2])


# A flat shape standing out of a face turned towards +Z (side 1) or -Z (side -1).
static func _stamp(st: SurfaceTool, shape: PackedVector2Array, side: float, low: float, high: float, color: Color, turn := Basis()) -> void:
	var place := func(p: Vector2, z: float) -> Vector3:
		return Vector3(p.x * side, p.y, z * side)
	var indices := Geometry2D.triangulate_polygon(shape)
	for t in range(0, indices.size(), 3):
		var three := [shape[indices[t]], shape[indices[t + 1]], shape[indices[t + 2]]]
		if (three[1] - three[0]).cross(three[2] - three[0]) > 0.0:  # clockwise seen from the front
			three.reverse()
		for p: Vector2 in three:
			_corner(st, turn, place.call(p, high), Vector3(0, 0, side), color)
	var wind := 0.0
	for i in shape.size():
		wind += shape[i].cross(shape[(i + 1) % shape.size()])
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		if wind > 0.0:
			var c := a
			a = b
			b = c
		var out := Vector3(-(b - a).y * side, (b - a).x, 0.0)
		for q: Array in [[a, low], [a, high], [b, high], [a, low], [b, high], [b, low]]:
			_corner(st, turn, place.call(q[0], q[1]), out, Color(color.r * 0.7, color.g * 0.7, color.b * 0.7, color.a))
