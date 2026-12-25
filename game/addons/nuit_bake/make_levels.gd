extends RefCounted
# The levels invented for Nuit Blanche (no map taken from another game): each one is drawn as a plan,
# one letter per cell, then furnished. bake.gd gives them the same light, doors and checks as the
# imported maps. Units are metres; x goes to the right of the plan, z down.
#   rooms: letter -> style {wall, floor, ceiling: materials; *_m: metres per picture (0 for a wall
#     picture that covers the whole height), height, y (floor level), space (rooms of the same space
#     are open on each other), water (level of its surface)}
#   marks: "x,yS:d" -> what is on the south (S) or east (E) side of a cell: see OPENINGS; "|": a wall
#     inside a room, "O": no wall at all

const Geo := preload("res://addons/nuit_bake/geo.gd")

const T := 0.2  # thickness of the walls
# The tallest hunters are 2.8 m high with their ears (TOP in cast.gd): so are the rooms and the archways.
const OPENINGS := {
	"d": {"w": 1.2, "h": 2.5, "door": "swing"},  # a door
	"x": {"w": 1.2, "h": 2.5, "door": "shut"},  # one that never opens
	"s": {"w": 2.4, "h": 2.85, "door": "slide"},  # a shutter, open when the night starts
	"o": {"w": 1.7, "h": 2.85},  # an archway
	"w": {"w": 1.5, "h": 2.1, "foot": 0.95},  # a window between two rooms
}
const ROLLED := 0.1  # metres of a rolled up shutter that show under the wall

var geo: RefCounted
var cell := 2.0
var rows: PackedStringArray
var size := Vector2i.ZERO
var rooms := {}
var marks := {}  # Vector3i(x, y, 0 east / 1 south) -> character
var doors: Array = []  # as in levels.gd
var start := Vector3.ZERO
var bounds := AABB()
var leaf := "porte_bois"
var frame := "color:#3b3f42"
var rim := ""  # the metal round the panels of the ceiling, where they have some
var rng := RandomNumberGenerator.new()


func _init(p_geo: RefCounted) -> void:
	geo = p_geo


# --- plan ---

func plan(p_cell: float, p_rows: Array, p_rooms: Dictionary, p_marks := "") -> void:
	cell = p_cell
	rows = PackedStringArray(p_rows)
	size = Vector2i(rows[0].length(), rows.size())
	for r in rows:
		assert(r.length() == size.x, "a row of the plan has %d letters: %s" % [r.length(), r])
	rooms = p_rooms
	for m in p_marks.split(" ", false):
		var at := m.get_slice(":", 0)
		var c := at.left(-1).split(",")
		mark(Vector2i(int(c[0]), int(c[1])), at.right(1), m.get_slice(":", 1))


func mark(c: Vector2i, side: String, what: String) -> void:
	if side == "W":
		c.x -= 1
		side = "E"
	elif side == "N":
		c.y -= 1
		side = "S"
	marks[Vector3i(c.x, c.y, 0 if side == "E" else 1)] = what


func letter(c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return "#"
	return rows[c.y][c.x]


func _space(l: String) -> String:
	return "#" if l == "#" else rooms[l].get("space", l)


func floor_y(l: String) -> float:
	return rooms[l].get("y", 0.0)


func top_y(l: String) -> float:
	return rooms[l].get("top", rooms[l].height)


# The middle of a cell (or anywhere: 0.5 is half a cell), on its floor.
func at(x: float, y: float) -> Vector3:
	var l := letter(Vector2i(floori(x + 0.5), floori(y + 0.5)))
	return Vector3((x + 0.5) * cell, floor_y(l) if l != "#" else 0.0, (y + 0.5) * cell)


func cells(l: String) -> Array:
	var out := []
	for y in size.y:
		for x in size.x:
			if rows[y][x] == l:
				out.append(Vector2i(x, y))
	return out


# Floors, ceilings, walls, doorways and water.
func build() -> void:
	bounds = AABB(Vector3(0, -1, 0), Vector3(size.x * cell, 8, size.y * cell))
	for l: String in rooms:
		var here := cells(l)
		if here.is_empty():
			continue
		var style: Dictionary = rooms[l]
		_slab("Floor " + l, _mat(style.floor), here, floor_y(l), style.get("floor_m", 2.4), true, 1, true)
		_slab("Ceiling " + l, _mat(style.ceiling), here, top_y(l), style.get("ceiling_m", 2.4), false, 1, true)
		if style.has("water"):
			_slab("Water " + l, _water(), here, style.water, 1.0, true, 2, false)
	for axis in 2:
		_walls(axis)
	_steps()


var _water_material := -1


func _water() -> int:
	if _water_material < 0:
		_water_material = geo.add_material("water", Image.load_from_file("res://assets/textures/eau.jpg"), Color(0.10, 0.42, 0.46, 0.34), "water")
	return _water_material


# One surface over cells, its corners shared so that no crack opens between them.
func _slab(name: String, material: int, here: Array, y: float, metres: float, up: bool, cuts: int, solid: bool) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var id := {}
	var corner := func(p: Vector2i) -> int:
		if not id.has(p):
			id[p] = v.size()
			var q := Vector2(p) * cell / cuts
			v.append(Vector3(q.x, y, q.y))
			n.append(Vector3.UP if up else Vector3.DOWN)
			uv.append(q / metres)
		return id[p]
	for c: Vector2i in here:
		for i in cuts:
			for j in cuts:
				var o := c * cuts + Vector2i(i, j)
				var a: int = corner.call(o)
				var b: int = corner.call(o + Vector2i(1, 0))
				var d: int = corner.call(o + Vector2i(1, 1))
				var e: int = corner.call(o + Vector2i(0, 1))
				idx.append_array([a, b, d, a, d, e] if up else [a, d, b, a, e, d])
	geo.add_part(name, material, v, n, uv, idx, solid)


# A flat panel seen from the side right x up comes from; bl: its bottom left corner.
func quad(name: String, material: int, bl: Vector3, right: Vector3, up: Vector3, uv_low := Vector2(0, 1), uv_high := Vector2(1, 0), solid := true) -> Dictionary:
	var normal := right.cross(up).normalized()
	return geo.add_part(name, material, PackedVector3Array([bl + up, bl + right + up, bl + right, bl]), PackedVector3Array([normal, normal, normal, normal]),
		PackedVector2Array([Vector2(uv_low.x, uv_high.y), uv_high, Vector2(uv_high.x, uv_low.y), uv_low]), PackedInt32Array([0, 1, 2, 0, 2, 3]), solid)


# What stands on one side of a cell: "" (open), "#" (a wall) or one of OPENINGS.
func side_of(c: Vector2i, axis: int) -> String:
	var a := letter(c)
	var b := letter(c + (Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)))
	if a == "#" and b == "#":
		return ""
	var m: String = marks.get(Vector3i(c.x, c.y, axis), "")
	if a != "#" and b != "#":
		if m == "O":
			return ""
		if OPENINGS.has(m):
			return m
	if m == "|":
		return "#"
	return "" if a != "#" and b != "#" and _space(a) == _space(b) else "#"


# One side of a wall: from s0 to s1 along it, y0 to y1, `face` metres off the grid line.
func _face(axis: int, line: float, sign_: float, l: String, s0: float, s1: float, y0: float, y1: float) -> void:
	if y1 - y0 < 0.01 or s1 - s0 < 0.001:
		return
	var style: Dictionary = rooms[l]
	var normal := (Vector3.RIGHT if axis == 0 else Vector3.BACK) * sign_
	var right := Vector3.UP.cross(normal)
	var place := func(s: float, y: float) -> Vector3:
		return (Vector3(line, y, s) if axis == 0 else Vector3(s, y, line)) + normal * T / 2.0
	var a: Vector3 = place.call(s0, y0)
	var b: Vector3 = place.call(s1, y0)
	if (b - a).dot(right) < 0.0:
		var swap := a
		a = b
		b = swap
	var metres: float = style.get("wall_m", 0.0)
	var low := Vector2(a.dot(right), 0.0)
	var high := Vector2(b.dot(right), 0.0)
	if metres > 0.0:
		low = Vector2(low.x, -y0) / metres
		high = Vector2(high.x, -y1) / metres
	else:  # the picture covers the wall from floor to ceiling
		var tall := top_y(l) - floor_y(l)
		low = Vector2(low.x / tall, (top_y(l) - y0) / tall)
		high = Vector2(high.x / tall, (top_y(l) - y1) / tall)
	quad("Wall " + l, _mat(style.wall), a, b - a, Vector3.UP * (y1 - y0), low, high)


# How many walls start across from a corner of the plan: [before it, after it].
func _across(axis: int, line: int, k: int) -> Array:
	var out := []
	for side in 2:
		var c := Vector2i(line - 1 + side, k - 1) if axis == 0 else Vector2i(k - 1, line - 1 + side)
		out.append(1 if side_of(c, 1 - axis) != "" else 0)
	return out


func _walls(axis: int) -> void:
	var lines := size.x if axis == 0 else size.y
	var long := size.y if axis == 0 else size.x
	for line in lines + 1:
		var k := 0
		while k < long:
			var c := Vector2i(line - 1, k) if axis == 0 else Vector2i(k, line - 1)
			var step := Vector2i(0, 1) if axis == 0 else Vector2i(1, 0)
			var next := Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
			var kind := side_of(c, axis)
			if kind == "":
				k += 1
				continue
			var a := letter(c)
			var b := letter(c + next)
			var first := k
			k += 1
			if kind == "#":
				while k < long and side_of(c + step * (k - first), axis) == "#" and letter(c + step * (k - first)) == a and letter(c + step * (k - first) + next) == b:
					k += 1
			var s0 := first * cell
			var s1 := k * cell
			# The ends: on into the corner, up to the middle of a wall that goes by, or a cap.
			for end in 2:
				var node := first if end == 0 else k
				var beyond := side_of(c + step * (-1 if end == 0 else k - first), axis) if (first > 0 if end == 0 else k < long) else ""
				if beyond != "":
					continue
				var across := _across(axis, line, node)
				var way := -1.0 if end == 0 else 1.0
				if across[0] + across[1] == 2:
					continue
				if end == 0:
					s0 -= T / 2.0
				else:
					s1 += T / 2.0
				if across[0] + across[1] == 0:
					var l := a if b == "#" or (a != "#" and top_y(a) > top_y(b)) else b
					var low := minf(floor_y(a) if a != "#" else INF, floor_y(b) if b != "#" else INF)
					var normal := (Vector3.BACK if axis == 0 else Vector3.RIGHT) * way
					var right := Vector3.UP.cross(normal)
					var middle := Vector3(line * cell, low, s0 if end == 0 else s1) if axis == 0 else Vector3(s0 if end == 0 else s1, low, line * cell)
					var tall := top_y(l) - low
					var metres: float = rooms[l].get("wall_m", 0.0)
					quad("Wall end", _mat(rooms[l].wall), middle - right * T / 2.0, right * T, Vector3.UP * tall,
						Vector2(0, 1) if metres == 0.0 else Vector2(0, tall / metres), Vector2(T / tall, 0) if metres == 0.0 else Vector2(T / metres, 0))
			if kind != "#":
				_opening(axis, line * cell, a, b, kind, s0, s1, (first + 0.5) * cell)
				continue
			if a != "#":
				_face(axis, line * cell, -1.0, a, s0, s1, floor_y(a), top_y(a))
			if b != "#":
				_face(axis, line * cell, 1.0, b, s0, s1, floor_y(b), top_y(b))


func _opening(axis: int, line: float, a: String, b: String, kind: String, s0: float, s1: float, middle: float) -> void:
	var spec: Dictionary = OPENINGS[kind]
	var w := minf(spec.w, cell - 0.3)
	var y := maxf(floor_y(a), floor_y(b))
	var h := minf(spec.h, minf(top_y(a), top_y(b)) - y - 0.15)
	var foot: float = spec.get("foot", 0.0)
	var m0 := middle - w / 2.0
	var m1 := middle + w / 2.0
	for side in 2:
		var l := a if side == 0 else b
		var sign_ := -1.0 if side == 0 else 1.0
		_face(axis, line, sign_, l, s0, m0, floor_y(l), top_y(l))
		_face(axis, line, sign_, l, m1, s1, floor_y(l), top_y(l))
		_face(axis, line, sign_, l, m0, m1, y + h, top_y(l))
		if foot > 0.0:
			_face(axis, line, sign_, l, m0, m1, floor_y(l), y + foot)
		elif floor_y(l) < y:  # down into a pool: the wall goes on under the opening, as a step
			var upper := b if side == 0 else a
			var over := line + sign_ * T / 2.0
			geo.add_box("Step " + l, _mat(rooms[upper].get("edge", rooms[upper].floor)), Vector3(line, floor_y(l), m0) if axis == 0 else Vector3(m0, floor_y(l), line),
				Vector3(over, y, m1) if axis == 0 else Vector3(m1, y, over), rooms[upper].get("floor_m", 2.4))
	# The frame: a box on each side and above.
	var metal: int = geo.find_material(frame)
	var deep := T / 2.0 + 0.025
	var put := func(p: Vector3, q: Vector3) -> void:  # (along, up, across)
		if axis == 0:
			geo.add_box("Frame", metal, Vector3(line + p.z, p.y, p.x), Vector3(line + q.z, q.y, q.x), 1.0)
		else:
			geo.add_box("Frame", metal, Vector3(p.x, p.y, line + p.z), Vector3(q.x, q.y, line + q.z), 1.0)
	put.call(Vector3(m0 - 0.06, y + foot, -deep), Vector3(m0 + 0.02, y + h + 0.06, deep))
	put.call(Vector3(m1 - 0.02, y + foot, -deep), Vector3(m1 + 0.06, y + h + 0.06, deep))
	put.call(Vector3(m0 + 0.02, y + h - 0.02, -deep), Vector3(m1 - 0.02, y + h + 0.06, deep))
	if foot > 0.0:
		put.call(Vector3(m0 - 0.06, y + foot - 0.05, -deep - 0.03), Vector3(m1 + 0.06, y + foot, deep + 0.03))
		var glass := _glass()
		if axis == 0:
			geo.add_box("Pane", glass, Vector3(line - 0.01, y + foot, m0), Vector3(line + 0.01, y + h, m1), 1.0, "xX")
		else:
			geo.add_box("Pane", glass, Vector3(m0, y + foot, line - 0.01), Vector3(m1, y + h, line + 0.01), 1.0, "zZ")
	match spec.get("door", ""):
		"swing", "shut":
			var thick := 0.05
			var door := {"at": Vector3(line, y + h / 2.0, middle) if axis == 0 else Vector3(middle, y + h / 2.0, line),
				"leaf": Vector3(thick, h - 0.03, w - 0.05) if axis == 0 else Vector3(w - 0.05, h - 0.03, thick), "picture": leaf}
			if spec.door == "shut":
				door.shut = true
			doors.append(door)
		"slide":
			var box := Vector3(0.07, h - 0.02, w) if axis == 0 else Vector3(w, h - 0.02, 0.07)
			# Rolled up in its case above the opening, on the side of the first room.
			var up := Vector3(line, y + h + h / 2.0 - ROLLED, middle) if axis == 0 else Vector3(middle, y + h + h / 2.0 - ROLLED, line)
			doors.append({"at": up, "leaf": box, "picture": "rideau", "slide": Vector3(0, -(h - ROLLED), 0)})


func _glass() -> int:
	for i in geo.materials.size():
		if geo.materials[i].name == "glass":
			return i
	return geo.add_material("glass", null, Color(0.75, 0.9, 0.95, 0.16), "glass")


# Where two open cells have floors or ceilings at different heights: the side of a pool, the wall
# above the mouth of a lift.
func _steps() -> void:
	for y in size.y:
		for x in size.x:
			for axis in 2:
				var c := Vector2i(x, y)
				var d := c + (Vector2i(1, 0) if axis == 0 else Vector2i(0, 1))
				var a := letter(c)
				var b := letter(d)
				if a == "#" or b == "#" or side_of(c, axis) != "":
					continue
				var middle := Vector3(d.x * cell, 0, (y + 0.5) * cell) if axis == 0 else Vector3((x + 0.5) * cell, 0, d.y * cell)
				var way := Vector3.RIGHT if axis == 0 else Vector3.BACK
				if not is_equal_approx(floor_y(a), floor_y(b)):  # faces the deep side
					var high := a if floor_y(a) > floor_y(b) else b
					_riser(high, rooms[high].get("edge", rooms[high].floor), rooms[high].get("floor_m", 2.4), middle, way * (1.0 if high == a else -1.0), minf(floor_y(a), floor_y(b)), maxf(floor_y(a), floor_y(b)))
				if not is_equal_approx(top_y(a), top_y(b)):  # faces the tall side
					var tall := a if top_y(a) > top_y(b) else b
					var metres: float = rooms[tall].get("wall_m", 0.0)
					_riser(tall, rooms[tall].wall, metres if metres > 0.0 else top_y(tall) - floor_y(tall), middle, way * (-1.0 if tall == a else 1.0), minf(top_y(a), top_y(b)), maxf(top_y(a), top_y(b)))


func _riser(l: String, material: Variant, metres: float, middle: Vector3, normal: Vector3, y0: float, y1: float) -> void:
	var right := Vector3.UP.cross(normal)
	var along := middle.dot(right) / metres
	var half := cell / 2.0 / metres
	quad("Step " + l, _mat(material), Vector3(middle.x, y0, middle.z) - right * cell / 2.0, right * cell, Vector3.UP * (y1 - y0),
		Vector2(along - half, (top_y(l) - y0) / metres), Vector2(along + half, (top_y(l) - y1) / metres))


# --- things ---

# A box in the frame of `xf`: its centre, its size. Small ones do not stop anybody.
func box(xf: Transform3D, material: Variant, centre: Vector3, dims: Vector3, metres := 1.0, faces := "xXyYzZ", fit := false, solid := true) -> void:
	geo.add_box_at("Box", _mat(material), xf * Transform3D(Basis(), centre), dims, metres, faces, fit, solid and dims[dims.max_axis_index()] > 0.35)


func _mat(m: Variant) -> int:
	return m if m is int else geo.find_material(m)


# A tube along the y of `xf`.
func tube(xf: Transform3D, material: Variant, height: float, r0: float, r1: float, sides := 12, solid := true, metres := 1.0) -> Dictionary:
	var p: Dictionary = geo.add_tube("Tube", _mat(material), Vector3.ZERO, height, r0, r1, sides, metres, solid)
	return _move(p, xf)


static func _move(p: Dictionary, xf: Transform3D) -> Dictionary:
	p.v = xf * (p.v as PackedVector3Array)
	var n: PackedVector3Array = p.n
	for i in n.size():
		n[i] = (xf.basis * n[i]).normalized()
	p.n = n
	return p


static func put(p: Vector3, degrees := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), p)


# A flat outline (x, y) pushed along z, `width` wide around the middle; narrow: width of its top.
func prism(xf: Transform3D, material: Variant, outline: PackedVector2Array, width: float, narrow := -1.0, solid := true) -> void:
	var m := _mat(material)
	var low := INF
	var high := -INF
	for p in outline:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	var half := func(y: float) -> float:
		return (width if narrow < 0.0 else lerpf(width, narrow, (y - low) / maxf(high - low, 0.001))) / 2.0
	if not Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var v := PackedVector3Array([Vector3(a.x, a.y, half.call(a.y)), Vector3(b.x, b.y, half.call(b.y)), Vector3(b.x, b.y, -half.call(b.y)), Vector3(a.x, a.y, -half.call(a.y))])
		var idx := PackedInt32Array([0, 1, 2, 0, 2, 3])
		var out := (v[2] - v[0]).cross(v[1] - v[0]).normalized()
		if out.dot(Vector3(-(b - a).y, (b - a).x, 0)) < 0.0:
			idx = PackedInt32Array([0, 2, 1, 0, 3, 2])
			out = -out
		var long := a.distance_to(b)
		_move(geo.add_part("Prism", m, v, PackedVector3Array([out, out, out, out]), PackedVector2Array([Vector2.ZERO, Vector2(long, 0), Vector2(long, width), Vector2(0, width)]), idx, solid), xf)
	var tri := Geometry2D.triangulate_polygon(outline)
	for side: float in [-1.0, 1.0]:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		for p in outline:
			v.append(Vector3(p.x, p.y, half.call(p.y) * side))
			n.append(Vector3(0, 0, side))
			uv.append(p)
		var idx := PackedInt32Array()
		for i in range(0, tri.size() - 2, 3):
			var t := [tri[i], tri[i + 1], tri[i + 2]]
			if (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]]).z * side < 0.0:
				t = [t[0], t[2], t[1]]
			idx.append_array(t)
		_move(geo.add_part("Prism", m, v, n, uv, idx, solid), xf)


# One of the four pictures of a sheet (0 1 / 2 3), flat on what is behind it.
func picture(sheet: String, which: int, xf: Transform3D, dims: Vector2, glow := 0.0) -> void:
	var low := Vector2(which % 2, which / 2) * 0.5 + Vector2.ONE * 0.004
	var high := low + Vector2.ONE * 0.492
	var m: int = geo.texture(sheet) if glow <= 0.0 else geo.texture(sheet, Color.WHITE, Color(glow, glow, glow))
	var p := quad("Picture", m, Vector3(-dims.x / 2.0, -dims.y / 2.0, 0), Vector3(dims.x, 0, 0), Vector3(0, dims.y, 0), Vector2(low.x, high.y), Vector2(high.x, low.y), false)
	_move(p, xf)


# Where something hangs on a wall: the middle of a cell's side, `up` metres high, facing the room.
func on_wall(x: float, y: float, side: String, up: float, off := 0.012) -> Transform3D:
	var c := Vector2i(floori(x + 0.5), floori(y + 0.5))
	var wall := side_of(c - Vector2i(int(side == "W"), int(side == "N")), 0 if side in ["E", "W"] else 1)
	if wall != "#":
		push_error("make_levels: no wall to hang on, %s of %s (\"%s\")" % [side, c, wall])
	var p := at(x, y) + Vector3.UP * up
	var inside: float = cell / 2.0 - T / 2.0 - off
	match side:
		"N":
			return Transform3D(Basis(), p + Vector3(0, 0, -inside))
		"S":
			return Transform3D(Basis(Vector3.UP, PI), p + Vector3(0, 0, inside))
		"W":
			return Transform3D(Basis(Vector3.UP, PI / 2.0), p + Vector3(-inside, 0, 0))
	return Transform3D(Basis(Vector3.UP, -PI / 2.0), p + Vector3(inside, 0, 0))


func light(p: Vector3, dims: Vector2, color: Color, power: float, flicker := false, ball := false) -> void:
	geo.lamps.append({"at": p, "size": dims, "color": color, "power": power, "flicker": flicker, "ball": ball})


# A bright square in the ceiling. state: "on", "off" or "flicker".
func panel(p: Vector3, dims: Vector2, color: Color, power: float, state := "on") -> void:
	var m: int
	match state:
		"on":
			m = geo.texture("panneau_lumineux", Color.WHITE, color * 1.7)
		"flicker":
			m = geo.texture("panneau_lumineux", Color(0.97, 0.97, 0.97), color * 1.5)
			geo.materials[m].blinks = true
		_:
			m = geo.texture("panneau_lumineux", Color(0.42, 0.42, 0.4))
	geo.add_box("Panel", m, p + Vector3(-dims.x / 2.0, -0.03, -dims.y / 2.0), p + Vector3(dims.x / 2.0, 0.0, dims.y / 2.0), 1.0, "yxXzZ", true, false)
	if rim != "":  # hides the edge of the ceiling, which the sides of the panel would light in patches
		var half := Vector3(dims.x / 2.0, 0, dims.y / 2.0)
		for s: float in [-1.0, 1.0]:
			geo.add_box("Rim", _mat(rim), p + Vector3(-half.x - 0.06, -0.045, s * half.z), p + Vector3(half.x + 0.06, 0, s * (half.z + 0.06)), 1.0, "xXyzZ", false, false)
			geo.add_box("Rim", _mat(rim), p + Vector3(s * half.x, -0.045, -half.z), p + Vector3(s * (half.x + 0.06), 0, half.z), 1.0, "xXy", false, false)
	if state != "off":
		light(p + Vector3.DOWN * 0.05, dims * 0.95, color, power, state == "flicker")


# A window on the night, on an outer wall: it lights the room a little.
func window(xf: Transform3D, dims := Vector2(1.7, 1.5), power := 26.0) -> void:
	var m: int = geo.texture("fenetre", Color(0.5, 0.5, 0.55), Color(0.8, 0.85, 1.1))
	_move(quad("Window", m, Vector3(-dims.x / 2.0, -dims.y / 2.0, 0), Vector3(dims.x, 0, 0), Vector3(0, dims.y, 0), Vector2(0, 1), Vector2(1, 0), false), xf)
	var sill := xf * Transform3D(Basis(), Vector3(0, -dims.y / 2.0 - 0.03, 0.05))
	box(sill, "color:#8c8f8c", Vector3.ZERO, Vector3(dims.x + 0.16, 0.05, 0.16), 1.0, "xXyYzZ", false, false)
	if power > 0.0:
		light(xf * Vector3(0, 0, 0.55), Vector2(0.9, 0.9), Color(0.5, 0.64, 1.0), power, false, true)


# The lift: every night starts and ends in it. One or more cells of the letter "L".
func lift(side: String) -> void:
	var here := cells("L")
	var middle := Vector3.ZERO
	for c: Vector2i in here:
		middle += at(c.x, c.y) / here.size()
	start = middle + Vector3.UP * 0.05
	var top := top_y("L")
	panel(middle + Vector3.UP * top, Vector2(1.1, 1.1), Color(1.0, 0.86, 0.62), 70.0)
	var turn: float = {"N": 180.0, "S": 0.0, "E": 90.0, "W": -90.0}[side]
	var xf := put(middle, turn)  # its open side is towards +z
	var half := cell * sqrt(here.size()) / 2.0 - T / 2.0
	for s: float in [-1.0, 1.0]:  # handrails, and the panel with the buttons
		_rail(xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(s * (half - 0.07), 0.95, -half + 0.25)), half * 2.0 - 0.6)
		for z: float in [-half + 0.45, half - 0.55]:  # what holds them
			box(xf, "tex:metal", Vector3(s * (half - 0.035), 0.935, z), Vector3(0.07, 0.02, 0.03), 1.0, "xXyYzZ", false, false)
		box(xf, "tex:metal", Vector3(s * (half - 0.5), 0.935, -half + 0.035), Vector3(0.03, 0.02, 0.07), 1.0, "xXyYzZ", false, false)
	_rail(xf * Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(half - 0.3, 0.95, -half + 0.07)), half * 2.0 - 0.6)
	box(xf, "color:#24272a", Vector3(half - 0.02, 1.35, half - 0.5), Vector3(0.04, 0.5, 0.24))
	for k in 5:
		box(xf, geo.texture("plastique", Color(1.0, 0.8, 0.4), Color(1.0, 0.7, 0.25) * (1.6 if k == 0 else 0.35)), Vector3(half - 0.045, 1.52 - k * 0.085, half - 0.5), Vector3(0.012, 0.045, 0.045), 1.0, "xXyYzZ", true, false)


func _rail(xf: Transform3D, long: float) -> void:
	tube(xf, "tex:metal", long, 0.022, 0.022, 8, false)


func crate(p: Vector3, dims: Vector3, turn := 0.0) -> void:
	box(put(p, turn), "tex:carton", Vector3(0, dims.y / 2.0, 0), dims, 1.0, "xXYzZ", true)


# A pile of boxes against something.
func crates(p: Vector3, many: int) -> void:
	for i in many:
		var a := rng.randf_range(0.42, 0.75)
		var dims := Vector3(a, rng.randf_range(0.35, 0.6), rng.randf_range(0.42, 0.7))
		var spot := p + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) if i > 0 else p
		crate(spot, dims, rng.randf_range(-25, 25))
		if rng.randf() < 0.45:
			crate(spot + Vector3(rng.randf_range(-0.05, 0.05), dims.y, rng.randf_range(-0.05, 0.05)), dims * rng.randf_range(0.6, 0.9), rng.randf_range(-40, 40))


func table(xf: Transform3D, dims: Vector3, top: Variant, legs: Variant) -> void:
	box(xf, top, Vector3(0, dims.y - 0.02, 0), Vector3(dims.x, 0.04, dims.z), 1.2)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			box(xf, legs, Vector3(x * (dims.x / 2.0 - 0.05), dims.y / 2.0 - 0.02, z * (dims.z / 2.0 - 0.05)), Vector3(0.04, dims.y - 0.04, 0.04), 1.0, "xXzZ", false, false)
	# What stops a body: the legs are too thin.
	unseen(xf, Vector3(0, dims.y / 2.0, 0), Vector3(dims.x, dims.y, dims.z) * 0.96)


func chair(xf: Transform3D, seat: Variant, legs: Variant, high := 0.45) -> void:
	box(xf, seat, Vector3(0, high, 0), Vector3(0.4, 0.035, 0.4))
	box(xf, seat, Vector3(0, high + 0.34, -0.19), Vector3(0.38, 0.26, 0.03))
	for x: float in [-1.0, 1.0]:
		box(xf, legs, Vector3(x * 0.17, high / 2.0, 0.17), Vector3(0.03, high, 0.03), 1.0, "xXzZ", false, false)
		box(xf, legs, Vector3(x * 0.17, (high + 0.45) / 2.0, -0.18), Vector3(0.03, high + 0.45, 0.03), 1.0, "xXzZ", false, false)


# Stops bodies, shows nothing.
func unseen(xf: Transform3D, centre: Vector3, dims: Vector3) -> void:
	geo.add_box_at("Unseen", geo.find_material("color:#000000"), xf * Transform3D(Basis(), centre), dims, 1.0, "xXYzZ", false, true).shown = false


# A row of lockers along a wall, their doors towards +z.
func lockers(xf: Transform3D, many: int, tint := Color.WHITE) -> void:
	var m: int = geo.texture("casier", tint)
	var w := 0.42
	for i in many:
		var x := (i - (many - 1) / 2.0) * w
		box(xf, m, Vector3(x, 0.98, 0.22), Vector3(w, 1.86, 0.001), 1.0, "Z", true)
	box(xf, "color:#3d5166", Vector3(0, 0.98, 0.11), Vector3(many * w, 1.86, 0.215), 1.0, "xXY")
	box(xf, "color:#23262a", Vector3(0, 0.025, 0.1), Vector3(many * w, 0.05, 0.18), 1.0, "xXzZ", false, false)


func shelf(xf: Transform3D, wide := 1.6, high := 2.1) -> void:
	for turn in 2:
		var side := xf * Transform3D(Basis(Vector3.UP, PI * turn), Vector3.ZERO)
		_move(quad("Shelf", geo.texture("etagere"), Vector3(-wide / 2.0, 0, 0.17), Vector3(wide, 0, 0), Vector3(0, high, 0), Vector2(0, 1), Vector2(wide / high, 0)), side)
	box(xf, "tex:bois", Vector3(0, high / 2.0, 0), Vector3(wide, high, 0.338), 1.2, "xXY")


func _glow(color: Color, strength: float, blinks := false) -> int:
	var name := "glow %s %.2f %s" % [color.to_html(), strength, blinks]
	for i in geo.materials.size():
		if geo.materials[i].name == name:
			return i
	var m: int = geo.add_material(name, null, Color.WHITE, "opaque", color * strength)
	geo.materials[m].blinks = blinks
	return m


func ball(xf: Transform3D, material: Variant, centre: Vector3, r: float, rings := 5) -> void:
	geo.add_ball("Ball", _mat(material), xf * centre, r, rings, false)


func pipe(a: Vector3, b: Vector3, r: float, material: Variant, sides := 8, solid := false) -> void:
	if (b - a).normalized().y < -0.99:
		pipe(b, a, r, material, sides, solid)
		return
	tube(Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), a), material, a.distance_to(b), r, r, sides, solid)


# How a lamp of a place left to itself is doing.
func _state(off: float, flicker := 0.12) -> String:
	var luck := rng.randf()
	return "off" if luck < off else "flicker" if luck < off + flicker else "on"


# Panels in the ceiling of a room, over the cells that `pick` keeps.
func panels(l: String, pick: Callable, dims: Vector2, color: Color, power: float, off := 0.25) -> void:
	for c: Vector2i in cells(l):
		if pick.call(c):
			panel(Vector3((c.x + 0.5) * cell, top_y(l), (c.y + 0.5) * cell), dims, color, power, _state(off))


# A tube under the ceiling.
func neon(p: Vector3, turned: bool, color: Color, power: float, state := "on", long := 1.3) -> void:
	var along := Vector3(0.05, 0, long / 2.0) if turned else Vector3(long / 2.0, 0, 0.05)
	geo.add_box("Neon", _mat("color:#4c5053"), p - along - Vector3(0.04, 0.05, 0.04), p + along + Vector3(0.04, 0, 0.04), 1.0, "xXyzZ", false, false)
	geo.add_box("Neon", _mat("color:#8a8a80") if state == "off" else _glow(color, 1.9, state == "flicker"), p - along - Vector3(0, 0.085, 0), p + along - Vector3(0, 0.05, 0), 1.0, "xXyzZ", false, false)
	if state != "off":
		light(p + Vector3.DOWN * 0.1, Vector2(along.x, along.z) * 2.0, color, power, state == "flicker")


# A coloured ball of light on a wire.
func lantern(top: Vector3, drop: float, color: Color, power: float, r := 0.17) -> void:
	pipe(top + Vector3.DOWN * drop, top, 0.012, "color:#202225", 4)
	var c := top + Vector3.DOWN * (drop + r * 0.8)
	geo.add_ball("Lantern", _glow(color, 1.5), c, r, 5, false)
	light(c + Vector3.DOWN * (r + 0.14), Vector2(0.3, 0.3), color, power, false, true)


# Paint on the floor, from a to b.
func paint(a: Vector3, b: Vector3, wide: float, material: Variant) -> void:
	var along := (b - a).normalized()
	var side := Vector3.UP.cross(along) * wide / 2.0
	quad("Paint", _mat(material), a + side + Vector3.UP * 0.008, -side * 2.0, b - a, Vector2(0, 1), Vector2(1, 0), false)


# Little flags on a string between two points.
func garland(a: Vector3, b: Vector3, sag := 0.35) -> void:
	var colors := ["#e2433f", "#f4c232", "#3f8fe0", "#57b868"]
	var many := maxi(4, int(a.distance_to(b) / 0.34))
	var normal := (b - a).cross(Vector3.UP).normalized()
	for k in 4:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var idx := PackedInt32Array()
		for i in range(k, many, 4):
			var ends := []
			for t: float in [(i + 0.12) / many, (i + 0.88) / many]:
				ends.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
			idx.append_array([v.size(), v.size() + 1, v.size() + 2])
			v.append_array([ends[0], ends[1], (ends[0] + ends[1]) / 2.0 + Vector3.DOWN * 0.24])
			n.append_array([normal, normal, normal])
		var uv := PackedVector2Array()
		uv.resize(v.size())
		geo.add_part("Garland", _mat("color:" + colors[k]), v, n, uv, idx, false)
	var from := a
	for i in range(1, 9):  # the string they hang from
		var to := a.lerp(b, i / 8.0) + Vector3.DOWN * sag * 4.0 * (i / 8.0) * (1.0 - i / 8.0)
		pipe(from, to, 0.006, "color:#d8d8d8", 3)
		from = to


func balloons(p: Vector3, many: int) -> void:
	for i in many:
		var c := p + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(1.6, 2.2), rng.randf_range(-0.35, 0.35))
		ball(put(c), ["color:#e2433f", "color:#f4c232", "color:#3f8fe0", "color:#57b868", "color:#c95fc0"][i % 5], Vector3.ZERO, rng.randf_range(0.14, 0.18), 5)
		pipe(p, c + Vector3.DOWN * 0.15, 0.006, "color:#d8d8d8", 3)


# The head of a costume, looking towards +z.
func mascot(xf: Transform3D, fur: Variant, pale: Variant, s: float) -> void:
	ball(xf, fur, Vector3.ZERO, s, 7)
	for x: float in [-1.0, 1.0]:
		ball(xf, fur, Vector3(x * 0.72, 0.74, 0) * s, 0.36 * s, 5)
		ball(xf, pale, Vector3(x * 0.72, 0.74, 0.17) * s, 0.24 * s, 4)
		ball(xf, "color:#f2efe6", Vector3(x * 0.36, 0.2, 0.84) * s, 0.2 * s, 5)
		ball(xf, "color:#0b0b0d", Vector3(x * 0.34, 0.19, 0.97) * s, 0.11 * s, 4)
	ball(xf, pale, Vector3(0, -0.28, 0.74) * s, 0.46 * s, 6)
	ball(xf, "color:#16120f", Vector3(0, -0.08, 1.16) * s, 0.13 * s, 4)


# A costume nobody wears any more, where it was left.
func doll(xf: Transform3D, fur: Variant, pale: Variant, sits := false) -> void:
	var low := 0.0 if sits else 0.55
	ball(xf, fur, Vector3(0, low + 0.38, 0), 0.36, 6)
	ball(xf, pale, Vector3(0, low + 0.36, 0.13), 0.27, 5)
	ball(xf, fur, Vector3(0, low + 0.72, 0), 0.27, 5)
	mascot(xf * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, low + 1.12, 0.03)), fur, pale, 0.27)
	for x: float in [-1.0, 1.0]:
		pipe(xf * Vector3(x * 0.24, low + 0.78, 0), xf * Vector3(x * 0.46, low + 0.32, 0.1), 0.085, fur)
		ball(xf, fur, Vector3(x * 0.46, low + 0.3, 0.1), 0.105, 4)
		if sits:
			pipe(xf * Vector3(x * 0.16, 0.14, 0.1), xf * Vector3(x * 0.3, 0.13, 0.62), 0.11, fur)
			ball(xf, pale, Vector3(x * 0.3, 0.15, 0.66), 0.13, 4)
		else:
			pipe(xf * Vector3(x * 0.16, 0.08, 0.02), xf * Vector3(x * 0.17, 0.62, 0), 0.115, fur)
			ball(xf, fur, Vector3(x * 0.17, 0.09, 0.07), 0.13, 4)
	unseen(xf, Vector3(0, 0.8, 0), Vector3(0.7, 1.6, 0.5))


# An arcade machine, its back at the origin, its player on the +x side.
func arcade(xf: Transform3D, game: int, color: String) -> void:
	prism(xf, color, PackedVector2Array([Vector2(0, 0), Vector2(0.72, 0), Vector2(0.72, 0.84), Vector2(0.92, 0.93), Vector2(0.92, 0.99), Vector2(0.6, 1.1),
		Vector2(0.45, 1.62), Vector2(0.78, 1.74), Vector2(0.78, 1.96), Vector2(0, 1.96)]), 0.7)
	var up := Vector3(-0.15, 0.52, 0).normalized()
	var out := Vector3(up.y, -up.x, 0)
	picture("ecrans", game, xf * Transform3D(Basis(Vector3(0, 0, -1), up, out), Vector3(0.525, 1.36, 0) + out * 0.012), Vector2(0.56, 0.44), 1.5)
	box(xf, _glow(Color(1.0, 0.75, 0.3), 1.2), Vector3(0.785, 1.85, 0), Vector3(0.012, 0.16, 0.6), 1.0, "XyYzZ", false, false)
	for i in 3:
		box(xf, ["color:#e2433f", "color:#f4c232", "color:#57b868"][i], Vector3(0.8, 1.04, -0.05 + i * 0.1), Vector3(0.05, 0.03, 0.05), 1.0, "xXYzZ", false, false)
	pipe(xf * Vector3(0.78, 1.03, -0.22), xf * Vector3(0.78, 1.15, -0.22), 0.012, "color:#202225", 4)
	ball(xf, "color:#e2433f", Vector3(0.78, 1.17, -0.22), 0.03, 3)


# A drinks machine, its back against the wall behind it.
func vending(xf: Transform3D) -> void:
	box(xf, "color:#8f1f28", Vector3(0, 0.95, 0.38), Vector3(0.95, 1.9, 0.75))
	picture("ecrans", 3, xf * Transform3D(Basis(), Vector3(-0.1, 1.18, 0.768)), Vector2(0.64, 1.2), 0.9)
	box(xf, "color:#17181b", Vector3(-0.1, 0.32, 0.76), Vector3(0.6, 0.18, 0.02), 1.0, "xXyYZ", false, false)
	light(xf * Vector3(-0.1, 1.15, 1.1), Vector2(0.4, 0.4), Color(0.78, 0.92, 1.0), 16.0, false, true)


# Metal shelves with boxes, their back against the wall behind them.
func rack(xf: Transform3D, wide: float) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [0.03, 0.47]:
			box(xf, "color:#5a6066", Vector3(x * (wide / 2.0 - 0.02), 1.0, z), Vector3(0.04, 2.0, 0.04), 1.0, "xXzZ", false, false)
	for k in 4:
		var y := 0.15 + k * 0.58
		box(xf, "color:#6a7076", Vector3(0, y, 0.25), Vector3(wide, 0.03, 0.48), 1.0, "xXyYzZ", false, false)
		var x := -wide / 2.0 + 0.08
		while x < wide / 2.0 - 0.4 and k < 3:
			var dims := Vector3(rng.randf_range(0.28, 0.42), rng.randf_range(0.2, 0.42), 0.36)
			if rng.randf() < 0.75:
				box(xf, "tex:carton", Vector3(x + dims.x / 2.0, y + 0.015 + dims.y / 2.0, 0.26), dims, 1.0, "xXYzZ", true, false)
			x += dims.x + rng.randf_range(0.03, 0.2)
	unseen(xf, Vector3(0, 1.0, 0.25), Vector3(wide, 2.0, 0.5))


func bench(xf: Transform3D, long: float, seat: Variant, legs: Variant = "color:#3d4247") -> void:
	box(xf, seat, Vector3(0, 0.43, 0), Vector3(long, 0.05, 0.36), 1.2)
	for x: float in [-1.0, 1.0]:
		box(xf, legs, Vector3(x * (long / 2.0 - 0.25), 0.2, 0), Vector3(0.06, 0.41, 0.3), 1.0, "xXzZ", false, false)
	unseen(xf, Vector3(0, 0.22, 0), Vector3(long, 0.44, 0.34))


# Toilets along a wall behind them (z = 0), in stalls a metre wide.
func stalls(xf: Transform3D, many: int, tint: String) -> void:
	var board: int = geo.texture("plastique", Color(tint.trim_prefix("color:")))
	var steel := "color:#a3aaae"
	for i in many + 1:
		var x := (i - many / 2.0) * 1.05
		box(xf, board, Vector3(x, 1.08, 0.75), Vector3(0.04, 1.85, 1.5))
		box(xf, steel, Vector3(x, 1.02, 1.5), Vector3(0.06, 2.04, 0.06), 1.0, "xXzZ", false, false)
	box(xf, steel, Vector3(0, 2.05, 1.5), Vector3(many * 1.05 + 0.08, 0.06, 0.07), 1.0, "xXyYzZ", false, false)
	for i in many:
		var x := (i - many / 2.0 + 0.5) * 1.05
		tube(xf * Transform3D(Basis(), Vector3(x, 0, 0.42)), "color:#e4e6e2", 0.4, 0.15, 0.2, 10)
		box(xf, "color:#dcdfda", Vector3(x, 0.62, 0.12), Vector3(0.4, 0.42, 0.18))
		var ajar := rng.randf_range(1.2, 1.5)  # the little doors, all left open: inwards, out of the way
		var leaf := xf * Transform3D(Basis(Vector3.UP, ajar), Vector3(x - 0.5, 0, 1.5))
		box(leaf, board, Vector3(0.42, 1.08, 0), Vector3(0.84, 1.8, 0.03), 1.0, "xXyYzZ", false, false)
		for z: float in [-0.025, 0.025]:
			box(leaf, steel, Vector3(0.75, 1.05, z), Vector3(0.05, 0.14, 0.03), 1.0, "xXyYzZ", false, false)
			for y: float in [0.24, 1.92]:
				box(leaf, steel, Vector3(0.42, y, z * 0.68), Vector3(0.84, 0.035, 0.006), 1.0, "yYzZ", false, false)


# Sinks and mirrors on the wall behind them.
func sinks(xf: Transform3D, many: int) -> void:
	for i in many:
		var x := (i - (many - 1) / 2.0) * 0.85
		box(xf, "color:#e4e6e2", Vector3(x, 0.8, 0.22), Vector3(0.52, 0.16, 0.42))
		box(xf, "color:#8b9296", Vector3(x, 0.94, 0.08), Vector3(0.04, 0.14, 0.12), 1.0, "xXYzZ", false, false)
		box(xf, "color:#8b9296", Vector3(x, 0.36, 0.1), Vector3(0.07, 0.72, 0.07), 1.0, "xXzZ", false, false)
		box(xf, "color:#a9bcc2", Vector3(x, 1.5, 0.012), Vector3(0.55, 0.72, 0.02), 1.0, "xXyYZ", false, false)


# --- cars ---

# A piece of a curved shape: `shape` gives the point of the surface at (a, b), `outline` is the part of
# it that is drawn (cut along a grid of `step`, for it to bend), `map` the place in the picture. off:
# how far in front of the surface; heart: a point inside, to tell which way is out (or in: `inwards`).
func skin(xf: Transform3D, material: Variant, shape: Callable, outline: PackedVector2Array, step: Vector2, map: Callable, off := 0.0, heart := Vector3(0, 0.6, 0), inwards := false) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var reach := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		reach = reach.expand(p)
	const E := 0.01
	for i in range(floori(reach.position.x / step.x), ceili(reach.end.x / step.x)):
		for j in range(floori(reach.position.y / step.y), ceili(reach.end.y / step.y)):
			var c := Vector2(i, j) * step
			var square := PackedVector2Array([c, c + Vector2(step.x, 0), c + step, c + Vector2(0, step.y)])
			for piece in Geometry2D.intersect_polygons(square, outline):
				var base := v.size()
				for p in piece:
					var q: Vector3 = shape.call(p)
					var along: Vector3 = shape.call(p + Vector2(E, 0)) - shape.call(p - Vector2(E, 0))
					var across: Vector3 = shape.call(p + Vector2(0, E)) - shape.call(p - Vector2(0, E))
					var out := along.cross(across).normalized()
					var away := (q - heart).normalized() * (-1.0 if inwards else 1.0)
					if out == Vector3.ZERO:
						out = away
					elif out.dot(away) < 0.0:
						out = -out
					v.append(q + out * off)
					n.append(out)
					uv.append(map.call(p))
				var tri := Geometry2D.triangulate_polygon(piece)
				for k in range(0, tri.size() - 2, 3):
					var t := [base + tri[k], base + tri[k + 1], base + tri[k + 2]]
					if (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]]).dot(n[t[0]] + n[t[1]] + n[t[2]]) < 0.0:
						t = [t[0], t[2], t[1]]
					idx.append_array(t)
	var part: Dictionary = geo.add_part("Skin", _mat(material), v, n, uv, idx, false)
	part.loose = true  # lit at its corners, there are enough of them
	part.keep = 0.002  # simplified, it must stay under what is laid on it (see `off`)
	_move(part, xf)


static func _patch(low: Vector2, high: Vector2) -> PackedVector2Array:
	return PackedVector2Array([low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)])


# Where a point between `low` and `high` falls in a part of a picture (v goes down).
static func _onto(rect: Rect2, low: Vector2, high: Vector2) -> Callable:
	return func(p: Vector2) -> Vector2:
		var t := (p - low) / (high - low)
		return rect.position + rect.size * Vector2(t.x, 1.0 - t.y)


# The shape of a car by its height above the ground: half its length, half its width, and how far to
# the side it is at x (rounded corners); then the height of its bonnet (x > 0) and of its boot.
static func _car_end(y: float) -> float:
	return 2.15 - 0.1 * pow(clampf((y - 0.42) / 0.5, 0.0, 1.0), 2.0) - 0.05 * pow(clampf((0.36 - y) / 0.16, 0.0, 1.0), 2.0)


static func _car_wide(y: float) -> float:
	return 0.87 - 0.045 * pow(clampf((0.5 - y) / 0.3, 0.0, 1.0), 2.0) - 0.06 * pow(clampf((y - 0.62) / 0.3, 0.0, 1.0), 2.0)


static func _car_side(x: float, y: float) -> float:
	return _car_wide(y) * pow(maxf(0.0, 1.0 - pow(absf(x) / _car_end(y), 8.0)), 0.25)


static func _car_deck(x: float) -> float:
	return 0.93 - 0.24 * pow(clampf((x - 0.7) / 1.45, 0.0, 1.0), 2.2) - 0.06 * pow(clampf((-x - 1.6) / 0.55, 0.0, 1.0), 2.0)


# The side of its cabin, leaning in; never wider than the body under it.
static func _car_wall(x: float, y: float) -> float:
	return minf(lerpf(0.775, 0.59, pow(clampf((y - 0.9) / 0.5, 0.0, 1.0), 1.25)), _car_side(x, 0.88) - 0.012)


# A wheel, its outer face at z (its sign says which side).
func _wheel(xf: Transform3D, x: float, z: float, r: float) -> void:
	var s := signf(z)
	var heart := Vector3(x, r, 0)
	skin(xf, "color:#17171a", func(p: Vector2) -> Vector3: return Vector3(x + cos(p.x) * r, r + sin(p.x) * r, z - s * p.y),
		_patch(Vector2.ZERO, Vector2(TAU, 0.21)), Vector2(TAU / 16.0, 0.21), func(_p: Vector2) -> Vector2: return Vector2.ZERO, 0.0, Vector3(x, r, z - s * 0.1))
	var rim := PackedVector2Array()
	for k in 16:
		rim.append(Vector2(x, r) + Vector2.from_angle(TAU * k / 16.0) * r)
	skin(xf, "tex:voiture", func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, z), rim, Vector2(8, 8),
		_onto(Rect2(0, 0, 0.5, 0.5), Vector2(x - r, 0), Vector2(x + r, r * 2.0)), 0.0, heart)


# A car, its nose towards +x, 4.3 m long. lights: they were left on; boot: it has one, instead of a
# sloping back. Its paint has the doors, the dirt and the dust; the rest comes from a sheet of parts
# (tools/make_level_textures.py, cars()).
func car(xf: Transform3D, color: String, lights := 0.0, boot := false) -> void:
	const LOW := 0.21
	const ARCH := 0.385
	const CORNER := 0.9362  # x of a corner of the bumpers, as a share of the half length: (1 - 0.8^4)^(1/8)
	var body: int = geo.texture("carrosserie", Color(color.trim_prefix("color:")), Color.BLACK, 0.7)
	var glass: int = geo.texture("voiture", Color.WHITE, Color.BLACK, 0.9)
	var flank := _onto(Rect2(0, 0, 1, 0.25), Vector2(-2.15, 0.15), Vector2(2.15, 0.95))
	# Its sides, open over the wheels.
	var edge := PackedVector2Array()
	for k in 6:
		var y := lerpf(0.88, LOW, k / 5.0)
		edge.append(Vector2(-CORNER * _car_end(y), minf(y, _car_deck(-2.0) - 0.036)))
	for wheel: float in [-1.30, 1.32]:
		var low := asin((0.32 - LOW) / ARCH)
		for k in 15:
			edge.append(Vector2(wheel, 0.32) + Vector2.from_angle(lerpf(PI + low, -low, k / 14.0)) * ARCH)
	for k in 6:
		var y := lerpf(LOW, 0.735, k / 5.0)
		edge.append(Vector2(CORNER * _car_end(y), y))
	for k in range(1, 28):
		var x := lerpf(CORNER * _car_end(0.735), -CORNER * _car_end(0.88), k / 28.0)
		edge.append(Vector2(x, _car_deck(x) - 0.036))
	for s: float in [-1.0, 1.0]:
		skin(xf, body, func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, s * _car_side(p.x, p.y)), edge, Vector2(0.2, 0.17), flank)
		for wheel: float in [-1.30, 1.32]:
			skin(xf, "color:#0c0c0e", func(p: Vector2) -> Vector3:
				var at := Vector2(wheel, 0.32) + Vector2.from_angle(p.x) * ARCH
				return Vector3(at.x, at.y, s * lerpf(0.58, _car_side(at.x, at.y) - 0.002, p.y)),
				_patch(Vector2(-0.3, 0), Vector2(PI + 0.3, 1)), Vector2(0.4, 1), func(_p: Vector2) -> Vector2: return Vector2.ZERO, 0.0, Vector3(wheel, 0.32, s * 0.7), true)
			_wheel(xf, wheel, s * 0.81, 0.32)
	# The bonnet, the boot and what shows beside the cabin; then the two ends.
	var rear := Vector2(-1.52, -0.80) if boot else Vector2(-1.84, -1.05)  # the foot and the top of the back window
	var tip := [2.06, 2.08]
	for k in 5:
		tip = [_car_end(_car_deck(tip[0]) - 0.04), _car_end(_car_deck(-tip[1]) - 0.04)]
	var deck := func(p: Vector2) -> Vector3:
		var u := clampf(p.x, -1.0, 1.0)
		var x: float = signf(u) * (tip[0] if u > 0.0 else tip[1]) * (1.0 - (1.0 - absf(u)) * (1.0 - absf(u)))
		var side := _car_side(x, _car_deck(x) - 0.04)
		return Vector3(x, _car_deck(x) - 0.04 + 0.04 * (1.0 - pow(p.y, 4.0)) * minf(1.0, side / 0.7), p.y * side)
	var under := func(x: float) -> float: return signf(x) * (1.0 - sqrt(1.0 - absf(x) / 2.07))
	for piece: Rect2 in [Rect2(under.call(0.96), -1, 1.0 - under.call(0.96), 2), Rect2(-1, -1, 1.0 + under.call(rear.x + 0.06), 2),
			Rect2(under.call(rear.x), 0.88, under.call(1.0) - under.call(rear.x), 0.12), Rect2(under.call(rear.x), -1, under.call(1.0) - under.call(rear.x), 0.12)]:
		skin(xf, body, deck, _patch(piece.position, piece.end), Vector2(0.1, 0.25), func(p: Vector2) -> Vector2:
			var x := signf(p.x) * 2.07 * (1.0 - (1.0 - absf(p.x)) * (1.0 - absf(p.x)))
			return Vector2((x + 2.15) / 4.3, 0.5 + p.y * 0.23), 0.0, Vector3(0, 0.3, 0))
	var parts: int = geo.texture("voiture")
	for way: float in [1.0, -1.0]:
		var front := way > 0.0
		var shape := func(p: Vector2) -> Vector3:  # across, from -0.8 to 0.8 of the half width; up
			var bend := pow(maxf(0.0, 1.0 - pow(absf(p.x), 4.0)), 0.125)
			var top := 0.75
			for k in 4:
				top = _car_deck(way * bend * _car_end(top)) - 0.036
			var y := lerpf(LOW, top, p.y)
			return Vector3(way * bend * _car_end(y), y, p.x * _car_wide(y))
		var end := _onto(Rect2(0.0 if front else 0.5, 0.75, 0.5, 0.25), Vector2(-1, 0.0), Vector2(1, 1.35 if front else 1.08))
		var fine := Vector2(0.1, 0.25)  # the same for what is laid on it, or one would come through the other
		skin(xf, body, shape, _patch(Vector2(-0.8, 0), Vector2(0.8, 1)), fine, end)
		for s: float in [-1.0, 1.0]:
			var a := Vector2(0.44, 0.64) if front else Vector2(0.42, 0.62)
			var b := Vector2(0.795, 0.93)
			var glow := Color.BLACK
			if lights > 0.0:
				glow = Color(2.3, 2.15, 1.75) if front else Color(1.5, 0.3, 0.25)
			var sheet := Rect2(0.505, 0.005 if front else 0.255, 0.49, 0.24)
			if s < 0.0:  # the other way round
				sheet = Rect2(sheet.end.x, sheet.position.y, -sheet.size.x, sheet.size.y)
			var low := a if s > 0.0 else Vector2(-b.x, a.y)
			var high := b if s > 0.0 else Vector2(-a.x, b.y)
			skin(xf, geo.texture("voiture", Color.WHITE, glow, 0.9), shape, _patch(low, high), fine, _onto(sheet, low, high), 0.004)
			if lights > 0.0 and front:
				light(xf * Vector3(2.45, 0.62, s * 0.55), Vector2(0.2, 0.2), Color(1.0, 0.92, 0.74), lights, false, true)
		if front:
			skin(xf, parts, shape, _patch(Vector2(-0.4, 0.70), Vector2(0.4, 0.90)), fine, _onto(Rect2(0.005, 0.76, 0.49, 0.23), Vector2(-0.4, 0.70), Vector2(0.4, 0.90)), 0.004)
		var foot := 0.40 if front else 0.62
		var number := 0.5 + 0.125 * (color.hash() % 2)
		skin(xf, parts, shape, _patch(Vector2(-0.29, foot), Vector2(0.29, foot + 0.2)), fine,
			_onto(Rect2(0.5, number, -0.5, 0.125) if front else Rect2(0.0, number, 0.5, 0.125), Vector2(-0.29, foot), Vector2(0.29, foot + 0.2)), 0.006)
	# The cabin: its frame in the colour of the body, its windows just in front of it.
	var roof := func(u: float) -> float: return 1.38 + 0.045 * pow(maxf(0.0, sin(PI * clampf(u, 0.0, 1.0))), 0.6)
	var screen := func(p: Vector2, foot: float, top: float, bulge: float) -> Vector3:
		var y := lerpf(0.88, 1.38, p.y)
		var x := lerpf(foot, top, p.y)
		return Vector3(x + bulge * (1.0 - p.x * p.x) * (1.0 - 0.5 * p.y), y, p.x * _car_wall(x, y))
	var ahead := func(p: Vector2) -> Vector3: return screen.call(p, 1.04, 0.22, 0.10)
	var behind := func(p: Vector2) -> Vector3: return screen.call(p, rear.x, rear.y, -0.07)
	var cover := func(p: Vector2) -> Vector3:
		var bow := 1.0 - p.y * p.y
		var y: float = roof.call(p.x)
		return Vector3(lerpf(rear.y - 0.035 * bow, 0.22 + 0.05 * bow, p.x), y + 0.03 * bow * sin(PI * clampf(p.x, 0.0, 1.0)), p.y * _car_wall(0.0, y))
	var plain := func(p: Vector2) -> Vector2: return Vector2(0.45 + p.x * 0.12, 0.5 + p.y * 0.12)
	var pane_of := func(a: Vector2, b: Vector2) -> Callable: return _onto(Rect2(0.505, 0.505, 0.49, 0.49), a, b)
	skin(xf, body, ahead, _patch(Vector2(-1, 0), Vector2(1, 1)), Vector2(0.25, 0.34), plain)
	skin(xf, body, behind, _patch(Vector2(-1, 0), Vector2(1, 1)), Vector2(0.25, 0.34), plain)
	skin(xf, body, cover, _patch(Vector2(0, -1), Vector2(1, 1)), Vector2(0.2, 0.4), plain)
	skin(xf, glass, ahead, _patch(Vector2(-0.91, 0.09), Vector2(0.91, 0.94)), Vector2(0.26, 0.34), pane_of.call(Vector2(-0.91, 0.09), Vector2(0.91, 0.94)), 0.004)
	skin(xf, glass, behind, _patch(Vector2(-0.88, 0.16), Vector2(0.88, 0.92)), Vector2(0.26, 0.34), pane_of.call(Vector2(-0.88, 0.16), Vector2(0.88, 0.92)), 0.004)
	var frame_ := PackedVector2Array([Vector2(rear.x, 0.88), Vector2(1.04, 0.88), Vector2(0.22, 1.38)])
	for k in range(1, 9):
		frame_.append(Vector2(lerpf(0.22, rear.y, k / 8.0), roof.call(1.0 - k / 8.0)))
	for s: float in [-1.0, 1.0]:
		var pane := func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, s * _car_wall(p.x, p.y))
		skin(xf, body, pane, frame_, Vector2(0.4, 0.13), plain)
		for w: Array in [[Vector2(0.80, 0.945), Vector2(0.20, 1.325), Vector2(0.05, 1.352), Vector2(-0.105, 1.36), Vector2(-0.105, 0.945)],
				[Vector2(-0.175, 0.945), Vector2(-0.175, 1.36), Vector2(rear.y + 0.25, 1.352), Vector2(rear.y + 0.07, 1.325), Vector2(rear.x + 0.44, 1.05), Vector2(rear.x + 0.42, 0.945)]]:
			skin(xf, glass, pane, PackedVector2Array(w), Vector2(0.4, 0.13), pane_of.call(Vector2(-1.45, 0.945), Vector2(0.85, 1.36)), 0.004)
		# A mirror: a box with round corners.
		var at := Vector3(0.70, 1.0, s * 0.905)
		skin(xf, body, func(p: Vector2) -> Vector3:
			var round_ := func(value: float) -> float: return signf(value) * pow(absf(value), 0.6)
			var wide := pow(maxf(0.0, cos(p.y)), 0.6)
			return at + Vector3(0.05 * round_.call(cos(p.x)) * wide, 0.065 * round_.call(sin(p.y)), 0.1 * round_.call(sin(p.x)) * wide),
			_patch(Vector2(0, -PI / 2.0), Vector2(TAU, PI / 2.0)), Vector2(PI / 4.0, PI / 4.0), func(_p: Vector2) -> Vector2: return Vector2(0.45, 0.5), 0.0, at)
		box(xf, "color:#17171a", Vector3(0.70, 0.955, s * 0.78), Vector3(0.05, 0.03, 0.14), 1.0, "xXyYzZ", false, false)
	pipe(xf * Vector3(-2.14, 0.24, 0.48), xf * Vector3(-1.9, 0.24, 0.48), 0.03, "color:#3a3b3e", 8)
	box(xf, "color:#0c0c0e", Vector3(0, 0.455, 0), Vector3(3.84, 0.53, 1.16), 1.0, "xXyYzZ", false, false)  # what is under it all
	unseen(xf, Vector3(0, 0.45, 0), Vector3(4.26, 0.94, 1.74))
	unseen(xf, Vector3((rear.x + 0.95) / 2.0, 1.16, 0), Vector3(0.6 - rear.y, 0.5, 1.3))


# A door-high column of concrete with a warning band.
func pillar(p: Vector3, wide: float, high: float, material: Variant = "tex:mur_beton") -> void:
	for f in "xXzZ":
		geo.add_box("Pillar", _mat(material), p - Vector3(wide / 2.0, 0, wide / 2.0), p + Vector3(wide / 2.0, high, wide / 2.0), high, f)


# Walls inside a room, never two exits less than two: no dead end to be cornered in.
func maze(l: String, many: int) -> void:
	var here := cells(l)
	var open_sides := func(c: Vector2i) -> int:
		return int(side_of(c, 0) in ["", "d", "s", "o"]) + int(side_of(c, 1) in ["", "d", "s", "o"]) + int(side_of(c - Vector2i(1, 0), 0) in ["", "d", "s", "o"]) + int(side_of(c - Vector2i(0, 1), 1) in ["", "d", "s", "o"])
	for i in many * 12:
		if many <= 0:
			return
		var c: Vector2i = here[rng.randi() % here.size()]
		var axis := rng.randi() % 2
		var d := c + (Vector2i(1, 0) if axis == 0 else Vector2i(0, 1))
		var k := Vector3i(c.x, c.y, axis)
		if letter(d) != l or marks.has(k):
			continue
		marks[k] = "|"
		if open_sides.call(c) < 2 or open_sides.call(d) < 2 or not _whole():
			marks.erase(k)
		else:
			many -= 1


# --- the levels ---

func make(name: String) -> void:
	rng.seed = hash(name)
	call(name)


const LIFT := {"wall": "tex:metal", "wall_m": 1.6, "floor": "tex:metal", "floor_m": 1.3, "ceiling": "tex:metal", "ceiling_m": 1.3, "height": 3.0}


# Level 0 of the Backrooms: damp carpet, yellow paper, and the hum of the lamps.
func niveau0() -> void:
	const W := 21
	const H := 20
	leaf = "porte_metal"
	frame = "color:#6d6038"
	var room := {"wall": "tex:papier_jaune", "floor": "tex:moquette", "floor_m": 3.0, "ceiling": "tex:dalles_plafond", "ceiling_m": 1.2, "height": 3.0}
	var grid := []
	for y in H:
		grid.append("a".repeat(W))
	# Solid blocks, away from the lift.
	for i in 16:
		var w := rng.randi_range(1, 3)
		var h := rng.randi_range(1, 2)
		var x := rng.randi_range(1, W - w - 1)
		var y := rng.randi_range(1, H - h - 1)
		if x < 4 and y < 4:
			continue
		for j in h:
			grid[y + j] = (grid[y + j] as String).left(x) + "#".repeat(w) + (grid[y + j] as String).substr(x + w)
	# Rooms with real doors, one in each part of the level but the lift's: the way round is long enough here
	# for a door in any other wall to be of no use.
	var shut: Array[Rect2i] = []
	for sector in range(1, 9):
		var room_size := Vector2i(rng.randi_range(2, 3), rng.randi_range(2, 3))
		var low := Vector2i(sector % 3 * 7, sector / 3 * 7)
		var high := Vector2i(mini(low.x + 6, W - 1), mini(low.y + 6, H - 1))
		var r := Rect2i(Vector2i(rng.randi_range(low.x + 1, high.x - room_size.x), rng.randi_range(low.y + 1, high.y - room_size.y)), room_size)
		shut.append(r)
		for y in range(r.position.y - 1, r.end.y + 1):
			for x in range(r.position.x - 1, r.end.x + 1):
				grid[y] = (grid[y] as String).left(x) + ("r" if r.has_point(Vector2i(x, y)) else "a") + (grid[y] as String).substr(x + 1)
	grid[0] = "L" + (grid[0] as String).substr(1)
	plan(2.2, grid, {"a": room, "r": room.duplicate(), "L": LIFT})
	mark(Vector2i(0, 0), "S", "|")
	mark(Vector2i(0, 0), "E", "O")
	for r in shut:  # the large ones have two ways out
		var sides := ["N", "S", "E", "W"]
		for i in (2 if r.size.x + r.size.y > 4 else 1):
			var side: String = sides.pop_at(rng.randi() % sides.size())
			var c := r.position + Vector2i(rng.randi() % r.size.x, rng.randi() % r.size.y)
			match side:
				"N":
					c.y = r.position.y
				"S":
					c.y = r.end.y - 1
				"E":
					c.x = r.end.x - 1
				"W":
					c.x = r.position.x
			mark(c, side, "d")
	# Walls that lead nowhere, some with an archway; never so many that a place is shut in.
	var tries := 0
	var built := 0
	while built < 62 and tries < 600:
		tries += 1
		var axis := rng.randi() % 2
		var long := rng.randi_range(1, 4)
		var c := Vector2i(rng.randi_range(0, W - 2), rng.randi_range(0, H - 2))
		if c.x < 2 and c.y < 2:
			continue
		var added := []
		for i in long:
			var k := Vector3i(c.x, c.y + i, 0) if axis == 0 else Vector3i(c.x + i, c.y, 1)
			var cell_ := Vector2i(k.x, k.y)
			if marks.has(k) or side_of(cell_, axis) != "" or letter(cell_) != "a" or letter(cell_ + (Vector2i(1, 0) if axis == 0 else Vector2i(0, 1))) != "a":
				break
			marks[k] = "|"
			added.append(k)
		if added.is_empty():
			continue
		if added.size() >= 3 and rng.randf() < 0.75:
			marks[added[1]] = "o"
		if not _whole():
			for k in added:
				marks.erase(k)
		else:
			built += 1
	# Whatever ended up shut in is filled.
	var reached := _reach(Vector2i(0, 0))
	for y in H:
		for x in W:
			if rows[y][x] != "#" and not reached.has(Vector2i(x, y)):
				rows[y] = rows[y].left(x) + "#" + rows[y].substr(x + 1)
	build()
	lift("E")
	var tired := FastNoiseLite.new()  # whole areas where the lamps gave up
	tired.seed = 3
	tired.frequency = 0.11
	var under := {}  # cells with a lamp
	for y in range(0, H, 2):
		for x in range(0, W, 2):
			var c := Vector2i(x + (y / 2) % 2, y)
			if not letter(c) in ["a", "r"]:
				continue
			var worn := tired.get_noise_2d(c.x, c.y) + rng.randf_range(-0.12, 0.12)
			var state := "off" if worn > 0.13 else "flicker" if rng.randf() < 0.14 else "on"
			under[c] = true
			panel(at(c.x, c.y) + Vector3.UP * 3.0, Vector2(1.16, 0.58) if rng.randf() < 0.2 else Vector2(1.16, 1.16), Color(1.0, 0.93, 0.66), 46.0, state)
	# Pillars, and the few things somebody left behind.
	var free := cells("a").filter(func(c): return c.x + c.y > 3)
	for i in 9:
		var c: Vector2i = free[rng.randi() % free.size()]
		if not under.has(c) and [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].all(func(d): return letter(c + d) == "a" and side_of(c, 0) + side_of(c, 1) + side_of(c - Vector2i(1, 0), 0) + side_of(c - Vector2i(0, 1), 1) == ""):
			var p := at(c.x, c.y)
			for f in "xXzZ":
				geo.add_box("Pillar", geo.find_material("tex:papier_jaune"), p - Vector3(0.3, 0, 0.3), p + Vector3(0.3, 3.0, 0.3), 3.0, f)
	for i in 7:
		var c: Vector2i = free[rng.randi() % free.size()]
		var p := at(c.x, c.y) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		match i % 4:
			0:
				chair(put(p, rng.randf_range(0, 360)), "color:#5b3a24", "color:#33363a")
			1:
				crates(p, 3)
			2:
				table(put(p, rng.randf_range(0, 360)), Vector3(1.3, 0.74, 0.7), "tex:bois", "color:#33363a")
				chair(put(p + Vector3(0, 0, 0.8), 170), "color:#5b3a24", "color:#33363a")
			3:  # a stack of chairs
				for k in 4:
					chair(put(p + Vector3(0, k * 0.16, k * 0.03), 20), "color:#5b3a24", "color:#33363a")
	for i in shut.size():  # what is kept in the rooms, along a wall without a door
		var r := shut[i]
		for side: String in ["N", "E", "S", "W"]:
			var walls := []
			for k in (r.size.x if side in ["N", "S"] else r.size.y):
				var c := Vector2i(r.position.x + k, r.position.y if side == "N" else r.end.y - 1) if side in ["N", "S"] else Vector2i(r.position.x if side == "W" else r.end.x - 1, r.position.y + k)
				walls.append(side_of(c - Vector2i(int(side == "W"), int(side == "N")), 0 if side in ["E", "W"] else 1) == "#")
			if walls.has(false):
				continue
			var k := (walls.size() - 1) / 2.0
			var spot := on_wall(r.position.x + k if side in ["N", "S"] else (r.position.x if side == "W" else r.end.x - 1) as float,
				r.position.y + k if side in ["E", "W"] else (r.position.y if side == "N" else r.end.y - 1) as float, side, 0.0)
			match i % 4:
				0:
					rack(spot, 2.2)
				1:
					table(spot * put(Vector3(0, 0, 0.45)), Vector3(1.5, 0.74, 0.7), "tex:bois", "color:#33363a")
					chair(spot * put(Vector3(0.1, 0, 1.15), 165), "color:#5b3a24", "color:#33363a")
				2:
					crates(spot * Vector3(0, 0, 0.9), 4)
				3:
					shelf(spot * put(Vector3(0, 0, 0.19)), 1.8, 2.1)
			break
	var hung := 0
	for c: Vector2i in free:
		for side in ["N", "W", "S", "E"]:
			var there := c + ({"N": Vector2i(0, -1), "S": Vector2i(0, 1), "E": Vector2i(1, 0), "W": Vector2i(-1, 0)}[side] as Vector2i)
			if letter(there) == "#" and rng.randf() < 0.05 and hung < 7:
				picture("affiches", [0, 1, 2, 3][hung % 4], on_wall(c.x, c.y, side, 1.55), Vector2(0.75, 0.75))
				hung += 1


# Whether every cell can still be reached from the lift.
func _whole() -> bool:
	return _reach(Vector2i(0, 0)).size() >= _floor_cells


var _floor_cells := 0


func _reach(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var queue := [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if seen.has(n) or letter(n) == "#":
				continue
			var kind := side_of(c, 0) if d == Vector2i(1, 0) else side_of(n, 0) if d == Vector2i(-1, 0) else side_of(c, 1) if d == Vector2i(0, 1) else side_of(n, 1)
			if kind in ["", "d", "s", "o"]:
				seen[n] = true
				queue.append(n)
	if _floor_cells == 0:
		_floor_cells = seen.size()
	return seen


const SOFT := ["color:#d9403c", "color:#efbf34", "color:#3b86d8", "color:#4fae62", "color:#b657b0", "color:#e57f2e"]


# An indoor playground after closing time.
func jeux() -> void:
	leaf = "porte_jeux"
	frame = "color:#e7b42e"
	var base := {"wall": "tex:mur_jeux", "floor": "tex:lino", "floor_m": 2.2, "ceiling": "tex:dalles_plafond", "ceiling_m": 1.2, "height": 3.0}
	var hall := {"wall": "tex:mur_jeux", "floor": "tex:sol_mousse", "floor_m": 2.2, "ceiling": "tex:plafond_beton", "ceiling_m": 3.0, "height": 4.6, "space": "s"}
	plan(2.2, [
		"LLhhhhhhcccccccpaaaaaa",
		"LLhhhhhhcccccccpaaaaaa",
		"hhhhhhhhcccccccpaaaaaa",
		"hhhhhhhhcccccccpaaaaaa",
		"hhhhhhhhpppppppppppppp",
		"psssssssssssssspmmmmmm",
		"psssssssssssssspmmmmmm",
		"pssbbbbsssssssspmmmmmm",
		"pssbbbbsssssssspmmmmmm",
		"pssbbbbsssssssspmmmmmm",
		"psssssssssssssspmmmmmm",
		"psssssssssssssspmmmmmm",
		"pppppppppppppppppppppp",
		"kkkkkktttt#rrrrpgggggg",
		"kkkkkktttt#rrrrpgggggg",
		"kkkkkktttt#rrrrpgggggg",
	], {
		"L": LIFT, "p": base, "s": hall,
		"h": base.merged({"height": 3.2}, true),
		"b": hall.merged({"y": -0.35, "edge": "color:#d9403c"}, true),
		"c": {"wall": geo.texture("mur_beton", Color(0.5, 0.4, 0.75)), "floor": geo.texture("moquette", Color(0.42, 0.36, 0.8)), "floor_m": 2.0, "ceiling": geo.texture("dalles_plafond", Color(0.34, 0.3, 0.46)), "ceiling_m": 1.2, "height": 3.0},
		"a": base.merged({"floor": "tex:bois", "floor_m": 1.6}, true),
		"m": base.merged({"floor": "tex:sol_mousse"}, true),
		"k": {"wall": "tex:carrelage_blanc", "wall_m": 1.6, "floor": "tex:lino", "floor_m": 2.2, "ceiling": "tex:dalles_plafond", "ceiling_m": 1.2, "height": 3.0},
		"t": {"wall": "tex:carrelage_bleu", "wall_m": 1.6, "floor": "tex:carrelage_blanc", "floor_m": 1.6, "ceiling": "tex:dalles_plafond", "ceiling_m": 1.2, "height": 3.0},
		"r": {"wall": "tex:mur_beton", "floor": "tex:sol_beton", "floor_m": 3.0, "ceiling": "tex:plafond_beton", "ceiling_m": 3.0, "height": 3.0},
		"g": base.merged({"wall": geo.texture("mur_jeux", Color(0.55, 0.6, 0.95)), "floor": geo.texture("moquette", Color(0.4, 0.5, 0.95)), "ceiling": geo.texture("dalles_plafond", Color(0.3, 0.34, 0.55))}, true),
	}, "1,0E:O 1,1E:O 7,2E:o 14,1E:d 10,3S:o 15,1E:d 19,3S:d 7,4E:o 0,4S:o 2,4S:w 3,4S:w 5,4S:o 11,4S:o 0,8E:o 14,6E:o 14,10E:d 3,11S:d 12,11S:o"
		+ " 15,5E:o 15,10E:o 18,4S:d 20,11S:d 1,12S:s 4,12S:d 5,14E:d 8,12S:d 12,12S:d 14,14E:d 15,14E:d 19,12S:d")
	maze("m", 26)
	build()
	lift("E")
	var id := Transform3D()

	# Reception.
	for part: Array in [[Vector3(11.5, 0.5, 3.0), Vector3(4.2, 1.0, 0.7)], [Vector3(9.75, 0.5, 1.95), Vector3(0.7, 1.0, 1.4)]]:
		box(id, "color:#3b86d8", part[0], part[1])
		box(id, "tex:bois", part[0] + Vector3.UP * 0.53, part[1] * Vector3(1, 0, 1) + Vector3(0.14, 0.06, 0.14), 1.2)
	box(id, "color:#26282c", Vector3(12.6, 1.2, 2.95), Vector3(0.44, 0.28, 0.36))
	mascot(put(Vector3(11.5, 2.25, 0.14)), "color:#8a5a33", "color:#d9b98c", 0.6)
	vending(put(Vector3(6.6, 0, 0.12)))
	doll(put(Vector3(16.7, 0, 0.9), -40), "color:#8a5a33", "color:#d9b98c")
	bench(put(Vector3(8.0, 0, 7.6)), 1.9, "color:#d9403c")
	bench(put(Vector3(11.2, 0, 7.6)), 1.9, "color:#efbf34")
	for i in 5:  # shoes left behind
		for k in 4:
			box(put(Vector3(17.28, 0.12 + k * 0.32, 7.0 + i * 0.34)), "color:#e8e2d2" if (i + k) % 2 else "color:#c9bfa8", Vector3.ZERO, Vector3(0.36, 0.02, 0.32), 1.0, "xYzZ", false, false)
			if rng.randf() < 0.45:
				box(put(Vector3(17.24, 0.19 + k * 0.32, 7.0 + i * 0.34)), SOFT[rng.randi() % 6], Vector3.ZERO, Vector3(0.26, 0.1, 0.1), 1.0, "xXYzZ", false, false)
	unseen(id, Vector3(17.3, 0.6, 7.7), Vector3(0.36, 1.2, 1.8))
	garland(Vector3(0.15, 3.1, 6.2), Vector3(17.45, 3.1, 6.2))
	garland(Vector3(4.6, 3.1, 0.15), Vector3(17.45, 3.1, 8.6), 0.45)
	picture("affiches", 1, on_wall(0, 3, "W", 1.5), Vector2(0.9, 0.9))
	picture("affiches", 0, on_wall(4, 0, "N", 1.6), Vector2(0.8, 0.8))
	panels("h", func(c): return c.x % 2 == 0 and c.y % 2 == 1 and c.x > 1, Vector2(1.16, 1.16), Color(1.0, 0.88, 0.7), 46.0, 0.3)

	# The big hall: a pool of balls, a climbing frame, foam blocks.
	_slab("Balls", geo.find_material("tex:balles"), cells("b"), -0.05, 2.0, true, 2, false)
	for i in 58:
		var inside := i < 34
		var p := Vector3(rng.randf_range(6.8, 15.2), -0.02, rng.randf_range(15.6, 21.8)) if inside else Vector3(rng.randf_range(2.8, 26.0), 0.09, rng.randf_range(11.6, 25.8))
		if inside or not Rect2(6.5, 15.3, 9.0, 6.8).has_point(Vector2(p.x, p.z)):
			ball(id, SOFT[i % 6], p, 0.09, 4)
	_climbing_frame(Vector3(18.4, 0, 15.9))
	for f: Array in [[4.0, 12.6, 0, 20], [5.1, 13.1, 1, 0], [3.4, 24.6, 2, 35], [16.8, 12.6, 0, 12], [17.0, 13.7, 2, 80], [28.4, 12.3, 1, 0], [31.6, 16.2, 0, 40], [30.8, 17.6, 1, 0],
			[14.4, 24.4, 0, 8], [15.5, 24.9, 0, 30], [14.9, 24.6, 3, 15], [20.2, 23.8, 2, -20], [30.2, 20.4, 0, 65], [3.2, 19.0, 1, 0], [9.0, 24.2, 1, 0], [28.6, 24.7, 2, 140]]:
		_foam(put(Vector3(f[0], 0, f[1]), f[3]), f[2])
	mascot(put(Vector3(at(11, 5).x, 3.5, 11.12)), "color:#8a5a33", "color:#d9b98c", 0.95)
	doll(put(Vector3(31.9, 0, 25.3), -135), "color:#5f7fae", "color:#c9d6e6", true)
	for l: Array in [[5.2, 13.2, Color(1.0, 0.5, 0.62), 150.0], [17.0, 13.0, Color(0.5, 0.85, 1.0), 130.0], [29.6, 13.4, Color(1.0, 0.82, 0.45), 150.0], [11.0, 18.7, Color(1.0, 0.88, 0.74), 220.0],
			[29.8, 19.6, Color(0.55, 1.0, 0.7), 120.0], [8.4, 24.4, Color(1.0, 0.68, 0.38), 130.0], [21.0, 24.4, Color(0.74, 0.6, 1.0), 150.0]]:
		lantern(Vector3(l[0], 4.6, l[1]), 0.9, l[2], l[3])
	garland(Vector3(2.4, 4.4, 14.6), Vector3(32.8, 4.4, 14.6), 0.8)
	garland(Vector3(2.4, 4.4, 22.8), Vector3(32.8, 4.4, 22.8), 0.8)
	picture("affiches", 1, on_wall(1, 6, "W", 1.8), Vector2(1.2, 1.2))
	picture("affiches", 2, on_wall(8, 11, "S", 1.8), Vector2(1.2, 1.2))

	# The arcade.
	for i in 10:
		arcade(put(Vector3(19.2 + i * 1.18, 0, 0.16), -90), i % 3, SOFT[i % 6] if i % 2 else "color:#20222c")
	for i in 5:
		arcade(put(Vector3(23.0 + i * 1.18, 0, 4.86), 90), (i + 1) % 3, "color:#20222c" if i % 2 else SOFT[(i + 3) % 6])
		arcade(put(Vector3(23.0 + i * 1.18, 0, 4.94), -90), (i + 2) % 3, "color:#2a2030" if i % 2 else SOFT[(i + 1) % 6])
	table(put(Vector3(30.6, 0, 7.4)), Vector3(2.3, 0.82, 1.25), _glow(Color(0.75, 0.9, 1.0), 0.7), "color:#20222c")
	vending(put(Vector3(18.4, 0, 8.68), 180))
	for x: float in [20.5, 25.5, 30.5]:
		neon(Vector3(x, 3.0, 2.6), false, Color(0.62, 0.3, 1.0), 80.0, "on", 2.2)
		neon(Vector3(x, 3.0, 7.0), false, Color(1.0, 0.3, 0.72), 60.0, _state(0.0, 0.4), 2.2)

	# The birthday nobody came to.
	for z: float in [2.7, 5.7]:
		table(put(Vector3(42.6, 0, z)), Vector3(5.2, 0.72, 0.95), "color:#efe6da", "color:#9aa0a5")
		for i in 6:
			for side: float in [-1.0, 1.0]:
				var p := Vector3(40.5 + i * 0.84, 0, z + side * rng.randf_range(0.66, 0.85))
				if rng.randf() < 0.85:
					chair(put(p, (180.0 if side > 0.0 else 0.0) + rng.randf_range(-14, 14)), SOFT[(i + int(side) + 1) % 6], "color:#d8d8d8")
				tube(put(Vector3(p.x, 0.72, z + side * 0.3)), "color:#fbfbf6", 0.014, 0.12, 0.14, 10, false)
				if rng.randf() < 0.6:
					tube(put(Vector3(p.x + 0.2, 0.72, z + side * 0.2)), SOFT[(i * 2 + 1) % 6], 0.2, 0.07, 0.004, 8, false)
	tube(put(Vector3(42.6, 0.72, 2.7)), "color:#f3d9dd", 0.16, 0.24, 0.24, 14, false)
	tube(put(Vector3(42.6, 0.88, 2.7)), "color:#c9566b", 0.1, 0.15, 0.15, 14, false)
	doll(put(Vector3(46.6, 0, 2.7), -90), "color:#c58fb4", "color:#f2dfea")
	for p: Vector3 in [Vector3(36.2, 0, 7.8), Vector3(47.4, 0, 7.6), Vector3(36.2, 0, 0.9)]:
		balloons(p, 5)
	for i in 6:
		crate(Vector3(46.4 + (i % 3) * 0.5, 0.0 if i < 3 else 0.36, 0.7 + (i % 2) * 0.3), Vector3(0.42, 0.36, 0.42), rng.randf_range(-20, 20))
	garland(Vector3(35.35, 2.9, 4.3), Vector3(48.25, 2.9, 4.3))
	garland(Vector3(35.35, 2.9, 0.3), Vector3(48.25, 2.9, 8.5), 0.4)
	for x in [17, 20]:
		window(on_wall(x, 0, "N", 1.65), Vector2(1.7, 1.5), 34.0)
	panels("a", func(c): return c.x % 3 == 1 and c.y == 2, Vector2(1.16, 1.16), Color(1.0, 0.86, 0.72), 40.0, 0.4)

	# The foam maze.
	for l: Array in [[16.0, 6.0, Color(1.0, 0.45, 0.5)], [19.5, 5.5, Color(0.5, 0.8, 1.0)], [18.0, 8.5, Color(1.0, 0.8, 0.4)], [21.0, 8.0, Color(0.6, 1.0, 0.65)], [16.5, 10.6, Color(0.8, 0.6, 1.0)], [20.0, 10.5, Color(1.0, 0.65, 0.4)]]:
		lantern(at(l[0], l[1]) + Vector3.UP * 3.0, 0.12, l[2], 55.0, 0.13)

	# Kitchen.
	box(id, "tex:metal", Vector3(6.4, 0.45, 34.72), Vector3(7.6, 0.9, 0.72), 1.4)
	box(id, "color:#c4c9cc", Vector3(6.4, 0.92, 34.7), Vector3(7.7, 0.04, 0.78))
	box(id, "tex:metal", Vector3(7.4, 2.25, 34.75), Vector3(2.6, 0.5, 0.7), 1.4)
	box(id, "color:#d5d9da", Vector3(0.72, 1.0, 34.3), Vector3(1.1, 2.0, 0.9))
	box(id, "color:#7d8388", Vector3(1.22, 1.2, 33.83), Vector3(0.04, 0.7, 0.04), 1.0, "xXyYzZ", false, false)
	table(put(Vector3(6.2, 0, 31.7)), Vector3(2.8, 0.9, 0.95), "color:#c4c9cc", "color:#7d8388")
	for i in 5:
		box(put(Vector3(5.4 + (i % 2) * 0.55, 0.945 + (i / 2) * 0.05, 31.7), rng.randf_range(-12, 12)), "tex:carton", Vector3.ZERO, Vector3(0.42, 0.045, 0.42), 1.0, "xXYzZ", true, false)
	for x: float in [6.9, 7.9]:
		for z: float in [34.55, 34.85]:
			tube(put(Vector3(x, 0.94, z)), "color:#1c1d20", 0.02, 0.12, 0.12, 10, false)
	rack(put(Vector3(12.9, 0, 29.8), -90), 1.8)
	for x: float in [3.3, 9.4]:
		neon(Vector3(x, 3.0, 32.0), false, Color(0.92, 1.0, 0.96), 60.0, "on" if x < 5.0 else "flicker")

	# Toilets, then the store room and the costumes in it.
	stalls(put(Vector3(17.8, 0, 35.08), 180), 4, "color:#e57f2e")
	sinks(put(Vector3(21.88, 0, 31.4), -90), 3)
	neon(Vector3(17.6, 3.0, 31.4), false, Color(0.85, 1.0, 0.98), 74.0, "flicker")
	rack(put(Vector3(29.0, 0, 35.08), 180), 2.4)
	rack(put(Vector3(31.6, 0, 35.08), 180), 2.2)
	rack(put(Vector3(24.34, 0, 33.4), 90), 2.4)
	crates(Vector3(25.2, 0, 29.6), 4)
	crates(Vector3(32.0, 0, 29.5), 3)
	doll(put(Vector3(26.0, 0, 34.5), 150), "color:#8a5a33", "color:#d9b98c")
	doll(put(Vector3(27.0, 0, 34.6), 185), "color:#c58fb4", "color:#f2dfea")
	neon(Vector3(29.0, 3.0, 31.9), true, Color(1.0, 0.8, 0.55), 60.0)

	# The room where the little ones slept.
	for i in 5:
		for z: float in [29.9, 34.0]:
			var x := 37.4 + i * 2.05 + (0.0 if z > 31.0 or i < 3 else 1.1)
			box(put(Vector3(x, 0.05, z)), SOFT[(i * 2 + int(z)) % 6], Vector3.ZERO, Vector3(0.95, 0.1, 1.7), 1.0, "xXYzZ")
			box(put(Vector3(x, 0.14, z + (0.62 if z > 31.0 else -0.62)), rng.randf_range(-15, 15)), "color:#e9ecf4", Vector3.ZERO, Vector3(0.5, 0.09, 0.32), 1.0, "xXYzZ", false, false)
			if rng.randf() < 0.6:
				box(put(Vector3(x, 0.12, z - (0.3 if z > 31.0 else -0.3)), rng.randf_range(-8, 8)), "color:#6f7fb5", Vector3.ZERO, Vector3(0.9, 0.05, 0.95), 1.0, "xXYzZ", false, false)
	for i in 34:
		var a := rng.randf_range(0, TAU)
		box(put(Vector3(rng.randf_range(35.6, 48.0), 2.992, rng.randf_range(29.0, 34.8)), rad_to_deg(a)), _glow(Color(0.95, 1.0, 0.65), 1.1), Vector3.ZERO, Vector3(0.07, 0.012, 0.07), 1.0, "y", false, false)
	ball(id, _glow(Color(1.0, 0.93, 0.7), 1.3), Vector3(47.9, 1.9, 34.7), 0.3, 6)  # the moon, on its foot
	pipe(Vector3(47.9, 0, 34.7), Vector3(47.9, 1.63, 34.7), 0.025, "color:#d8d8d8")
	tube(put(Vector3(47.9, 0, 34.7)), "color:#d8d8d8", 0.04, 0.19, 0.16, 14, false)
	light(Vector3(47.2, 1.9, 34.0), Vector2(0.4, 0.4), Color(0.6, 0.7, 1.0), 38.0, false, true)
	light(Vector3(37.0, 1.9, 31.6), Vector2(0.4, 0.4), Color(0.6, 0.7, 1.0), 18.0, false, true)

	panels("p", func(c): return (c.x + c.y) % 3 == 0, Vector2(0.58, 1.16), Color(1.0, 0.9, 0.74), 46.0, 0.28)
	for a: Array in [[9, 4, "N", 3], [17, 12, "S", 2], [15, 8, "E", 0], [0, 10, "W", 1], [6, 12, "N", 3]]:
		picture("affiches", a[3], on_wall(a[0], a[1], a[2], 1.55), Vector2(0.75, 0.75))


# Two storeys of coloured posts, a slide into the pool and a tunnel to the floor. p: a corner.
func _climbing_frame(p: Vector3) -> void:
	const DX := 2.4
	const DZ := 2.5
	for i in 4:
		for j in 3:
			tube(put(p + Vector3(i * DX, 0, j * DZ)), SOFT[(i + j) % 6], 3.7, 0.07, 0.07, 8)
	for t: Array in [[0, 0, 2.2], [1, 0, 2.2], [1, 1, 2.2], [2, 1, 2.2], [2, 0, 3.0]]:
		box(put(p + Vector3((t[0] + 0.5) * DX, t[2], (t[1] + 0.5) * DZ)), SOFT[(t[0] * 2 + t[1]) % 6], Vector3.ZERO, Vector3(DX + 0.1, 0.12, DZ + 0.1))
	for r: Array in [[0, 0, 1, 0, 2.2], [1, 0, 2, 0, 2.2], [2, 0, 3, 0, 3.0], [3, 0, 3, 1, 3.0], [3, 1, 3, 2, 2.2], [1, 2, 2, 2, 2.2], [0, 1, 1, 1, 2.2], [1, 1, 1, 2, 2.2]]:
		for up: float in ([0.45, 0.9] if r[4] < 2.5 else [0.33, 0.62]):  # no higher than the posts
			pipe(p + Vector3(r[0] * DX, r[4] + up, r[1] * DZ), p + Vector3(r[2] * DX, r[4] + up, r[3] * DZ), 0.035, "color:#e9e6dc", 6)
	for roof: Array in [[0.5, 0.5, 1], [2.5, 0.5, 0]]:
		tube(put(p + Vector3(roof[0] * DX, 3.62, roof[1] * DZ), 45), SOFT[roof[2]], 0.8, 1.75, 0.02, 4, false)
	# The slide goes down towards -x.
	var z := p.z + 0.5 * DZ
	var line := [Vector2(p.x, 2.28), Vector2(p.x - 0.5, 2.2), Vector2(p.x - 2.9, 0.42), Vector2(p.x - 3.6, 0.22)]
	for part: Array in [[0.0, 0.0, 0.76, "color:#efbf34"], [0.2, -0.4, 0.05, "color:#d9403c"], [0.2, 0.4, 0.05, "color:#d9403c"]]:
		var outline := PackedVector2Array()
		for q: Vector2 in line:
			outline.append(q + Vector2(0, part[0]))
		for i in line.size():
			outline.append((line[line.size() - 1 - i] as Vector2) - Vector2(0, 0.08))
		prism(put(Vector3(0, 0, z + part[1])), part[3], outline, part[2], -1.0, false)
	unseen(Transform3D(), Vector3(p.x - 1.75, 1.2, z), Vector3(3.6, 2.4, 0.86))
	# The tunnel turns towards +z.
	var way := [p + Vector3(2.5 * DX, 2.75, 1.9 * DZ), p + Vector3(2.5 * DX, 2.45, 2.0 * DZ + 0.7), p + Vector3(2.5 * DX, 1.15, 2.0 * DZ + 2.3), p + Vector3(2.5 * DX, 0.52, 2.0 * DZ + 3.5)]
	for i in 3:
		pipe(way[i], way[i + 1], 0.5, SOFT[[2, 3, 0][i]], 14, true)
		geo.add_ball("Knee", _mat(SOFT[[2, 3, 0][i]]), way[i + 1], 0.5, 6, false) if i < 2 else null
	pipe(way[3], way[3] + (way[3] - way[2]).normalized() * 0.02, 0.43, "color:#0d0d10", 14)


# A foam block: a cube, a roll, a wedge or an arch laid on others.
func _foam(xf: Transform3D, kind: int) -> void:
	var color: String = SOFT[rng.randi() % 6]
	match kind:
		0:
			box(xf, color, Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8))
		1:
			tube(xf, color, 0.85, 0.42, 0.42, 14)
		2:
			prism(xf, color, PackedVector2Array([Vector2(-0.7, 0), Vector2(0.7, 0), Vector2(-0.7, 0.75)]), 0.75)
		3:
			box(xf, color, Vector3(0, 0.98, 0), Vector3(1.5, 0.36, 0.7))


# White tiles, warm water, nobody. The rooms under the swimming pool.
func piscines() -> void:
	leaf = "porte_metal"
	frame = "color:#d7dedd"
	var dry := {"wall": "tex:carrelage_blanc", "wall_m": 1.6, "floor": "tex:carrelage_blanc", "floor_m": 1.6, "ceiling": geo.texture("carrelage_blanc", Color(0.86, 0.94, 0.94)), "ceiling_m": 3.2, "height": 3.0}
	var wet := {"floor": "tex:carrelage_bleu", "edge": "tex:carrelage_bleu", "y": -0.35, "water": -0.08}
	plan(2.2, [
		"LLwwwwwwwwwwpvvvvvvvvv",
		"LLwwwwwwwwwwpvvvvvvvvv",
		"ww11111111wwpvvvvvvvvv",
		"ww11111111wwpvvvvvvvvv",
		"ww11111111wwpppppppppp",
		"ww11111111wwphhhhhhhhp",
		"wwwwwwwwwwwwphhhhhhhhp",
		"wwwwwwwwwwwwphhhhhhhhp",
		"pppp44pppppppppppppppp",
		"22222222yooooooooooooo",
		"22222222yoo333333333oo",
		"22222222yoo333333333oo",
		"22222222yoo333ooo333oo",
		"22222222yoo333ooo333oo",
		"22222222yoo333333333oo",
		"55555555yoo333333333oo",
		"55555555yooooooooooooo",
		"tttttttttttzzzzzzzzzzz",
		"tttttttttttzzzzzzzzzzz",
	], {
		"L": LIFT, "p": dry,
		"w": dry.merged({"height": 4.4}, true),
		"1": dry.merged(wet, true).merged({"height": 4.4, "space": "w"}, true),
		"4": dry.merged(wet, true).merged({"space": "p"}, true),
		"2": dry.merged(wet, true).merged({"height": 3.5}, true),
		"5": dry.merged({"height": 3.5, "space": "2"}, true),
		"o": dry.merged({"height": 5.4}, true),
		"3": dry.merged(wet, true).merged({"height": 5.4, "space": "o"}, true),
		"y": dry.merged({"wall": "tex:carrelage_bleu", "ceiling": "tex:carrelage_bleu", "ceiling_m": 1.6}, true),
		"v": dry.merged({"wall": geo.texture("carrelage_blanc", Color(0.95, 0.88, 0.74)), "floor": "tex:lino", "floor_m": 2.2, "ceiling": "tex:dalles_plafond", "ceiling_m": 1.2}, true),
		"h": dry.merged({"wall": "tex:carrelage_bleu", "floor": "tex:carrelage_bleu"}, true),
		"t": {"wall": "tex:mur_beton", "floor": "tex:sol_beton", "floor_m": 3.0, "ceiling": "tex:plafond_beton", "ceiling_m": 3.0, "height": 3.0},
		"z": dry.merged({"height": 3.4, "floor": "tex:bois", "floor_m": 1.6}, true),
	}, "1,0E:O 1,1E:O 11,1E:o 11,6E:o 1,7S:o 9,7S:o 4,7S:O 5,7S:O 4,8S:O 5,8S:O 8,8S:o 12,8S:o 18,8S:o 7,10E:o 7,15E:o 8,10E:o 8,14E:o 2,16S:d 8,16S:d 10,17E:s"
		+ " 15,16S:o 20,16S:o 12,1E:d 16,3S:d 20,3S:d 14,4S:o 19,4S:d 12,6E:d 20,6E:o 15,7S:d")
	build()
	rim = "color:#9fabab"
	lift("E")
	var id := Transform3D()
	var white := "tex:carrelage_blanc"
	var sky := Color(0.72, 0.9, 1.0)

	# The first pool: columns along it, skylights over it.
	for i in 6:
		for z: float in [3.85, 13.75]:
			tube(put(Vector3(4.6 + i * 3.44, 0, z)), white, 4.4, 0.27, 0.27, 14, true, 1.6)
	for x: float in [7.0, 13.2, 19.4]:
		panel(Vector3(x, 4.4, 8.8), Vector2(2.4, 2.4), sky, 190.0, "on" if x > 8.0 else "flicker")
	for z: float in [5.6, 12.0]:
		_ladder(put(Vector3(4.4, 0, z), 90))
	bench(put(Vector3(25.7, 0, 9.6), 90), 2.4, white, white)
	bench(put(Vector3(12.0, 0, 16.9)), 2.4, white, white)
	picture("affiches", 1, on_wall(6, 0, "N", 1.8), Vector2(1.3, 1.3))
	picture("affiches", 0, on_wall(11, 4, "E", 1.8), Vector2(0.9, 0.9))

	# The forest of columns: water everywhere, no telling how far it goes.
	for x in range(1, 8):
		for y in range(10, 15):
			if (x + y) % 2 == 0:
				tube(put(Vector3(x * cell, -0.35, y * cell)), white, 3.85, 0.3, 0.3, 14, true, 1.6)
	for l: Array in [[1.5, 10.0], [5.5, 9.6], [3.5, 12.0], [6.5, 13.0], [1.0, 13.6]]:
		panel(at(l[0], l[1]) * Vector3(1, 0, 1) + Vector3.UP * 3.5, Vector2(1.1, 1.1), sky, 60.0, _state(0.0, 0.3))
	panel(at(3.5, 15.5) + Vector3.UP * 3.5, Vector2(2.4, 1.1), sky, 60.0)
	bench(put(Vector3(1.0, 0, 34.6), 90), 2.2, white, white)

	# The second pool, its island and what floats in it.
	for x: float in [30.4, 36.3, 42.2]:
		for z: float in [23.4, 34.0]:
			panel(Vector3(x, 5.4, z), Vector2(2.0, 2.0), sky, 150.0, _state(0.17, 0.17) if x > 31.0 else "on")
	_duck(put(Vector3(38.6, -0.2, 32.2), 150), 1.0)
	_duck(put(Vector3(26.6, -0.12, 23.9), 40), 0.3)
	_duck(put(Vector3(16.4, -0.12, 9.2), -60), 0.24)
	var chair_at := put(Vector3(34.1, 0, 28.6), -35)  # the lifeguard's chair, on the island
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.42, 0.42]:
			pipe(chair_at * Vector3(x * 1.3, 0, z * 1.3), chair_at * Vector3(x, 1.9, z), 0.035, "color:#e9ecea", 6)
	for y: float in [0.45, 0.9, 1.35]:
		pipe(chair_at * Vector3(-0.5, y, 0.52 - y * 0.05), chair_at * Vector3(0.5, y, 0.52 - y * 0.05), 0.025, "color:#e9ecea", 6)
	box(chair_at, "color:#d9403c", Vector3(0, 1.92, 0), Vector3(0.9, 0.06, 0.9))
	box(chair_at, "color:#d9403c", Vector3(0, 2.35, -0.42), Vector3(0.9, 0.8, 0.05))
	unseen(chair_at, Vector3(0, 1.0, 0), Vector3(1.1, 2.0, 1.1))
	# A slide comes out of the wall and ends in the water.
	var way := [Vector3(48.5, 4.5, 21.6), Vector3(45.6, 4.0, 21.8), Vector3(43.0, 3.1, 22.6), Vector3(41.6, 1.8, 24.6), Vector3(41.2, 0.5, 26.8)]
	for i in 4:
		pipe(way[i], way[i + 1], 0.62, ["color:#d9403c", "color:#efbf34"][i % 2], 16, true)
		if i < 3:
			geo.add_ball("Knee", _mat(["color:#d9403c", "color:#efbf34"][i % 2]), way[i + 1], 0.62, 7, false)
	pipe(way[4], way[4] + (way[4] - way[3]).normalized() * 0.02, 0.54, "color:#0b0d0f", 16)
	pipe(Vector3(43.0, -0.35, 22.6), Vector3(43.0, 2.6, 22.6), 0.09, "color:#aeb7b8", 8, true)
	for z: float in [24.4, 33.0]:
		_ladder(put(Vector3(24.2, 0, z), 90))
	bench(put(Vector3(47.7, 0, 29.0), 90), 2.6, white, white)
	picture("affiches", 2, on_wall(21, 14, "E", 1.9), Vector2(1.3, 1.3))
	picture("affiches", 1, on_wall(14, 9, "N", 1.9), Vector2(1.3, 1.3))
	for y in [9.6, 12.2, 14.9]:  # the blue tunnel between the two
		panel(at(8, y) + Vector3.UP * 3.0, Vector2(0.55, 0.55), sky, 26.0, "flicker" if y > 14.0 else "on")

	# Changing rooms.
	for z: float in [3.1, 5.9]:
		for turn: float in [0.0, 180.0]:
			lockers(put(Vector3(38.6, 0, z), turn), 24, Color(0.95, 1.0, 1.0) if turn == 0.0 else Color(1.0, 0.86, 0.6))
		bench(put(Vector3(36.0, 0, z + 1.35)), 2.2, "tex:bois")
		bench(put(Vector3(41.5, 0, z + 1.35)), 2.2, "tex:bois")
	bench(put(Vector3(38.6, 0, 0.7)), 3.0, "tex:bois")
	lockers(put(Vector3(48.28, 0, 4.3), -90), 9)
	for x: float in [32.0, 38.6, 45.4]:
		for z: float in [1.5, 7.6]:
			neon(Vector3(x, 3.0, z), false, Color(1.0, 0.95, 0.82), 52.0, _state(0.3, 0.2))
	# Showers, away from the door in the same wall.
	for i in 6:
		var x := 35.6 + i * 2.0
		box(id, white, Vector3(x, 1.0, 16.7), Vector3(0.1, 2.0, 1.7), 1.6)
		if i < 5:
			pipe(Vector3(x + 1.0, 2.25, 17.52), Vector3(x + 1.0, 2.25, 17.0), 0.02, "color:#aeb7b8", 6)
			tube(put(Vector3(x + 1.0, 2.2, 17.0)), "color:#c4cccc", 0.05, 0.1, 0.04, 10, false)
			box(id, "color:#c4cccc", Vector3(x + 1.0, 1.15, 17.46), Vector3(0.12, 0.18, 0.1), 1.0, "xXyYz", false, false)
	sinks(put(Vector3(38.0, 0, 11.12)), 5)
	for x: float in [32.0, 38.0, 44.0]:
		neon(Vector3(x, 3.0, 14.2), false, Color(0.85, 1.0, 1.0), 52.0, _state(0.2, 0.3))

	# Pumps, tanks and pipes.
	for i in 3:
		var x := 5.0 + i * 5.2
		tube(put(Vector3(x, 0, 40.7)), geo.texture("metal", Color(0.65, 0.85, 0.9)), 2.1, 0.62, 0.62, 16, true, 1.6)
		pipe(Vector3(x, 2.1, 40.7), Vector3(x, 2.62, 40.7), 0.09, "color:#2f6f8f", 8)
		box(id, "color:#b03a2e", Vector3(x + 1.5, 0.35, 41.0), Vector3(0.9, 0.7, 0.8))
		pipe(Vector3(x + 0.6, 0.45, 41.0), Vector3(x + 1.1, 0.45, 41.0), 0.08, "color:#2f6f8f", 8)
	for z: float in [40.7, 41.2, 41.5]:
		pipe(Vector3(0.12, 2.62, z), Vector3(24.0, 2.62, z), 0.09, ["color:#2f6f8f", "color:#8a9296", "color:#b03a2e"][int((z - 40.7) * 2.4)], 8)
	box(id, "color:#4a5358", Vector3(12.3, 1.0, 37.62), Vector3(2.2, 2.0, 0.36))
	for i in 8:
		box(id, _glow([Color(1.0, 0.25, 0.15), Color(0.3, 1.0, 0.4), Color(1.0, 0.8, 0.3)][i % 3], 1.3), Vector3(11.5 + i * 0.22, 1.5, 37.81), Vector3(0.05, 0.05, 0.02), 1.0, "xXyYZ", false, false)
	for x: float in [3.4, 10.6, 19.0]:
		neon(Vector3(x, 3.0, 38.9), false, Color(1.0, 0.78, 0.5), 42.0, "on" if x < 9.0 else _state(0.2, 0.6))

	# The winter garden: deck chairs in front of a night that should not be there.
	for x in range(12, 22, 2):
		window(on_wall(x, 18, "S", 1.75), Vector2(2.6, 2.1), 40.0)
	for i in 5:
		_deck_chair(put(Vector3(26.8 + i * 4.3, 0, 40.0), 180.0 + rng.randf_range(-12, 12)), SOFT[(i * 2) % 6])
	for x: float in [25.2, 29.0, 42.0, 47.4]:  # none in front of the shutter
		_palm(put(Vector3(x, 0, 41.0), rng.randf_range(0, 90)))
	panel(Vector3(36.0, 3.4, 39.2), Vector2(1.1, 1.1), Color(1.0, 0.86, 0.66), 40.0, "flicker")

	panels("p", func(c): return (c.x + c.y * 2) % 4 == 0, Vector2(0.55, 1.1), Color(0.86, 0.96, 1.0), 40.0, 0.25)


func _ladder(xf: Transform3D) -> void:  # down into a pool towards +x of its own frame
	for z: float in [-0.25, 0.25]:
		pipe(xf * Vector3(z, 0, -0.35), xf * Vector3(z, 0.75, -0.3), 0.022, "color:#c4cccc", 6)
		pipe(xf * Vector3(z, 0.75, -0.3), xf * Vector3(z, 0.75, 0.12), 0.022, "color:#c4cccc", 6)
		pipe(xf * Vector3(z, 0.75, 0.12), xf * Vector3(z, -0.33, 0.14), 0.022, "color:#c4cccc", 6)


# A toy duck; its body is about 1.6 m long at s = 1.
func _duck(xf: Transform3D, s: float) -> void:
	var yellow := "color:#f0c419"
	ball(xf, yellow, Vector3(0, 0.62, 0) * s, 0.95 * s, 8)
	ball(xf, yellow, Vector3(0, 0.72, -0.62) * s, 0.55 * s, 6)
	ball(xf, yellow, Vector3(0, 1.0, -1.05) * s, 0.22 * s, 5)
	ball(xf, yellow, Vector3(0, 1.72, 0.42) * s, 0.62 * s, 8)
	for x: float in [-1.0, 1.0]:
		ball(xf, "color:#d9ab12", Vector3(x * 0.72, 0.78, -0.2) * s, 0.42 * s, 6)
		ball(xf, "color:#0b0b0d", Vector3(x * 0.3, 1.88, 0.92) * s, 0.1 * s, 5)
	ball(xf, "color:#e8742a", Vector3(0, 1.62, 1.02) * s, 0.2 * s, 5)
	ball(xf, "color:#e8742a", Vector3(0, 1.6, 1.16) * s, 0.15 * s, 5)
	if s > 0.5:
		geo.add_ball("Unseen", _mat(yellow), xf * (Vector3(0, 0.62, 0) * s), 0.93 * s, 5, true).shown = false


func _deck_chair(xf: Transform3D, color: String) -> void:
	for x: float in [-0.3, 0.3]:
		pipe(xf * Vector3(x, 0.02, 0.75), xf * Vector3(x, 0.95, -0.7), 0.025, "tex:bois", 6)
		pipe(xf * Vector3(x, 0.02, -0.55), xf * Vector3(x, 0.5, 0.35), 0.025, "tex:bois", 6)
	prism(xf * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO), color, PackedVector2Array([Vector2(0.68, 0.92), Vector2(0.1, 0.36), Vector2(-0.55, 0.34), Vector2(-0.55, 0.31), Vector2(0.12, 0.33), Vector2(0.71, 0.9)]), 0.56, -1.0, false)
	unseen(xf, Vector3(0, 0.4, 0), Vector3(0.66, 0.8, 1.4))


# A plastic palm tree in a pot.
func _palm(xf: Transform3D) -> void:
	tube(xf, "color:#7d4a33", 0.42, 0.22, 0.29, 12)
	pipe(xf * Vector3(0, 0.4, 0), xf * Vector3(0.1, 1.75, 0.05), 0.045, "color:#6b5236", 7)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2 * (i % 2)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3.UP.cross(d) * 0.11
		var p0 := Vector3(0.1, 1.75, 0.05)
		var p1 := p0 + d * 0.5 + Vector3.UP * (0.28 - 0.1 * (i % 2))
		var p2 := p0 + d * 0.98 + Vector3.DOWN * (0.12 + 0.12 * (i % 3))
		var v := PackedVector3Array([xf * p0, xf * (p1 + side), xf * (p1 - side), xf * p2])
		geo.add_part("Leaf", _mat("color:#2f7a45" if i % 2 else "color:#3c8f52"), v, PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), PackedInt32Array([0, 1, 2, 1, 3, 2]), false)


# A school at night, with the desks still in rows.
func ecole() -> void:
	leaf = "porte_bois"
	frame = "color:#5b4632"
	var base := {"wall": "tex:mur_ecole", "floor": "tex:lino", "floor_m": 2.2, "ceiling": "tex:dalles_plafond", "ceiling_m": 1.2, "height": 3.0}
	var class_room := base.merged({"floor": "tex:bois", "floor_m": 1.6}, true)
	plan(2.2, [
		"aaaaabbbbbttttcccccddddd",
		"aaaaabbbbbttttcccccddddd",
		"aaaaabbbbbttttcccccddddd",
		"aaaaabbbbbttttcccccddddd",
		"pppppppppppppppppppppppp",
		"pLLpiiiiiiiipkkkkkkkkkkp",
		"pLLpiiiiiiiipkkkkkkkkkkp",
		"ppppiiiiiiiipkkkkkkkkkkp",
		"p##piiiiiiiipkkkkkkkkkkp",
		"pppppppppppppppppppppppp",
		"ggggggggggpfffffphhhhhhp",
		"ggggggggggpfffffphhhhhhp",
		"ggggggggggpfffffphhhhhhp",
		"ggggggggggpfffffphhhhhhp",
		"ggggggggggpppppppppppppp",
		"gggggggggg##############",
	], {
		"L": LIFT, "p": base, "a": class_room, "b": class_room, "c": class_room, "d": class_room,
		"i": base.merged({"floor": geo.texture("moquette", Color(0.75, 0.36, 0.3)), "floor_m": 2.6}, true),
		"k": base,
		"f": base.merged({"floor": geo.texture("moquette", Color(0.5, 0.6, 0.75)), "floor_m": 2.6}, true),
		"h": base.merged({"wall": geo.texture("mur_ecole", Color(0.8, 0.95, 1.0))}, true),
		"t": {"wall": "tex:carrelage_blanc", "wall_m": 1.6, "floor": "tex:carrelage_bleu", "floor_m": 2.4, "ceiling": "tex:dalles_plafond", "ceiling_m": 1.2, "height": 3.0},
		"g": {"wall": "tex:mur_ecole", "floor": "tex:bois", "floor_m": 1.6, "ceiling": "tex:plafond_beton", "ceiling_m": 3.0, "height": 6.2},
	}, "2,5E:O 2,6E:O 1,3S:d 4,2E:d 8,3S:d 11,3S:d 15,3S:d 18,2E:d 22,3S:d 3,7E:o 11,6E:d 7,4S:d 8,8S:d 12,6E:s 17,4S:o 15,8S:d 20,8S:s 22,7E:d"
		+ " 2,9S:s 7,9S:d 9,12E:d 9,14E:o 10,11E:d 13,13S:d 12,9S:w 14,9S:w 16,12E:d 19,9S:d 22,11E:w 21,13S:d")
	build()
	lift("E")
	var id := Transform3D()
	var tired := Color(1.0, 0.95, 0.8)

	for room: Array in [[0.0, 11.0, -1.0], [11.0, 22.0, 1.0], [30.8, 41.8, -1.0], [41.8, 52.8, 1.0]]:
		_class_room(room[0], room[1], room[2])
	for x in [0, 2, 4, 5, 7, 9, 14, 16, 18, 19, 21, 23]:
		window(on_wall(x, 0, "N", 1.75), Vector2(1.75, 1.6), 30.0)

	# Toilets.
	stalls(put(Vector3(26.4, 0, 0.12)), 6, "color:#3f7f78")
	sinks(put(Vector3(30.68, 0, 5.6), -90), 4)
	for z: float in [3.0, 7.0]:
		neon(Vector3(26.4, 3.0, z), false, Color(0.88, 1.0, 0.96), 50.0, "flicker" if z < 4.0 else "on")

	# The library.
	for x: float in [11.3, 13.3, 19.9, 21.9, 23.9]:
		for z: float in [13.5, 17.2]:
			shelf(put(Vector3(x, 0, z), 90), 2.3, 2.15)
	table(put(Vector3(16.6, 0, 15.4)), Vector3(1.9, 0.75, 1.0), "tex:bois", "color:#4b3524")
	for p: Array in [[16.1, 14.6, 0], [17.1, 16.2, 180], [15.3, 15.4, 90]]:
		chair(put(Vector3(p[0], 0, p[1]), p[2]), "color:#5b3a24", "color:#33363a")
	tube(put(Vector3(16.6, 0.75, 15.4)), "color:#2f6b4a", 0.3, 0.03, 0.03, 6, false)
	tube(put(Vector3(16.6, 1.05, 15.4)), _glow(Color(0.45, 1.0, 0.6), 0.9), 0.16, 0.19, 0.08, 12, false)
	light(Vector3(16.6, 0.98, 15.7), Vector2(0.2, 0.2), Color(1.0, 0.86, 0.6), 30.0, false, true)
	for i in 9:  # books on the floor
		box(put(Vector3(rng.randf_range(9.6, 25.6), 0.03, rng.randf_range(14.75, 16.0)), rng.randf_range(0, 180)), ["color:#7a2824", "color:#263e68", "color:#2c543a", "color:#96763e"][i % 4], Vector3.ZERO, Vector3(0.24, 0.05, 0.17), 1.0, "xXYzZ", false, false)
	for p: Vector3 in [Vector3(12.4, 3.0, 15.4), Vector3(17.0, 3.0, 12.2), Vector3(22.0, 3.0, 15.4)]:
		neon(p, false, tired, 46.0, _state(0.3, 0.2))

	# The canteen.
	for t: Array in [[32.6, 12.9], [42.4, 12.9], [30.6, 17.5], [38.6, 17.5], [42.0, 17.5], [48.6, 17.9]]:
		table(put(Vector3(t[0], 0, t[1])), Vector3(3.0, 0.75, 0.8), "color:#d9d3bf", "color:#5c6266")
		for side: float in [-1.0, 1.0]:
			bench(put(Vector3(t[0], 0, t[1] + side * 0.68)), 2.8, "color:#c98a3c")
		for i in 3:
			if rng.randf() < 0.55:
				box(put(Vector3(t[0] - 1.0 + i, 0.77, t[1] + rng.randf_range(-0.18, 0.18)), rng.randf_range(-15, 15)), SOFT[rng.randi() % 6], Vector3.ZERO, Vector3(0.42, 0.025, 0.3), 1.0, "xXYzZ", false, false)
	box(id, "tex:metal", Vector3(47.7, 0.45, 12.3), Vector3(4.6, 0.9, 0.7), 1.4)
	box(id, "color:#c4c9cc", Vector3(47.7, 0.93, 12.3), Vector3(4.8, 0.05, 0.9))
	for x: float in [46.2, 47.2, 48.2]:
		tube(put(Vector3(x, 0.95, 12.3)), "color:#9aa1a5", 0.22, 0.2, 0.22, 12, false)
	vending(put(Vector3(28.74, 0, 17.0), 90))
	for p: Vector3 in [Vector3(32.0, 3.0, 15.2), Vector3(39.0, 3.0, 15.2), Vector3(46.0, 3.0, 15.2)]:
		neon(p, false, tired, 60.0, _state(0.15, 0.25), 1.8)

	# The gym: moonlight from high windows.
	for x in [1, 3, 5, 7]:
		window(on_wall(x, 15, "S", 4.7), Vector2(1.9, 1.5), 75.0)
	for l: Array in [[Vector3(2.4, 0, 23.6), Vector3(19.6, 0, 23.6)], [Vector3(2.4, 0, 33.6), Vector3(19.6, 0, 33.6)], [Vector3(2.4, 0, 23.6), Vector3(2.4, 0, 33.6)], [Vector3(19.6, 0, 23.6), Vector3(19.6, 0, 33.6)], [Vector3(11.0, 0, 23.6), Vector3(11.0, 0, 33.6)]]:
		paint(l[0], l[1], 0.08, "color:#e8e6da")
	for i in 20:
		var a0 := TAU * i / 20.0
		var a1 := TAU * (i + 1) / 20.0
		paint(Vector3(11.0 + cos(a0) * 1.8, 0, 28.6 + sin(a0) * 1.8), Vector3(11.0 + cos(a1) * 1.8, 0, 28.6 + sin(a1) * 1.8), 0.08, "color:#d9403c")
	_basket(put(Vector3(0.12, 0, 28.6), 90))
	_basket(put(Vector3(21.88, 0, 29.6), -90))
	for i in 9:
		ball(id, "color:#c9632a", Vector3(rng.randf_range(1.5, 20.0), 0.12, rng.randf_range(23.0, 34.2)), 0.12, 6)
	for k in 4:
		box(put(Vector3(3.4 + (k % 2) * 0.06, 0.1 + k * 0.2, 33.9), rng.randf_range(-3, 3)), "color:#2f5f9f" if k % 2 else "color:#3a6fb3", Vector3.ZERO, Vector3(2.0, 0.19, 1.3))
	var horse := put(Vector3(14.6, 0, 25.6), 25)
	box(horse, "color:#7a4a2a", Vector3(0, 1.05, 0), Vector3(1.6, 0.34, 0.36))
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.2, 0.2]:
			pipe(horse * Vector3(x * 1.1, 0, z * 1.6), horse * Vector3(x, 0.9, z * 0.7), 0.03, "color:#8b9296", 6)
	unseen(horse, Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 0.6))
	for k in 11:  # climbing bars
		pipe(Vector3(12.4, 0.3 + k * 0.24, 35.0), Vector3(17.2, 0.3 + k * 0.24, 35.0), 0.02, "tex:bois", 5)
	for x: float in [12.4, 14.0, 15.6, 17.2]:
		box(id, "tex:bois", Vector3(x, 1.45, 35.02), Vector3(0.06, 2.9, 0.12), 1.0, "xXYzZ", false, false)
	bench(put(Vector3(20.9, 0, 25.0), 90), 2.4, "tex:bois")
	bench(put(Vector3(8.4, 0, 34.7)), 3.0, "tex:bois")
	for p: Vector3 in [Vector3(6.0, 6.2, 28.6), Vector3(16.0, 6.2, 28.6)]:
		panel(p, Vector2(1.2, 1.2), Color(1.0, 0.9, 0.7), 150.0, "off" if p.x < 7.0 else "flicker")

	# The staff room.
	table(put(Vector3(29.8, 0, 25.4)), Vector3(3.0, 0.75, 1.2), "tex:bois", "color:#4b3524")
	for i in 3:
		for side: float in [-1.0, 1.0]:
			chair(put(Vector3(28.8 + i, 0, 25.4 + side * 0.95), (180.0 if side > 0.0 else 0.0) + rng.randf_range(-25, 25)), "color:#46525e", "color:#33363a")
	box(id, "color:#6b3a34", Vector3(32.6, 0.25, 30.2), Vector3(2.0, 0.42, 0.85))
	box(id, "color:#7a443d", Vector3(32.6, 0.62, 30.5), Vector3(2.0, 0.55, 0.25))
	for x: float in [31.55, 33.65]:
		box(id, "color:#7a443d", Vector3(x, 0.35, 30.2), Vector3(0.2, 0.62, 0.9))
	box(id, "color:#c9ccc6", Vector3(34.6, 0.5, 23.2), Vector3(0.7, 1.0, 0.8))
	box(id, "color:#3a3f44", Vector3(34.6, 1.03, 23.2), Vector3(0.66, 0.06, 0.76), 1.0, "xXYzZ", false, false)
	shelf(put(Vector3(24.5, 0, 28.6), 90), 1.9, 2.1)
	picture("affiches", 3, on_wall(15, 12, "E", 1.6), Vector2(1.0, 1.0))
	picture("affiches", 2, on_wall(15, 11, "E", 1.6), Vector2(0.9, 0.9))
	neon(Vector3(29.8, 3.0, 25.4), false, Color(1.0, 0.86, 0.64), 60.0)
	neon(Vector3(29.8, 3.0, 29.0), false, tired, 50.0, "off")

	# The laboratory, and what is kept in its tank.
	for t: Array in [[42.0, 25.2], [42.0, 28.2], [47.4, 25.2]]:
		box(id, "color:#e4e6e2", Vector3(t[0], 0.87, t[1]), Vector3(3.0, 0.06, 0.95))
		box(id, "color:#59707a", Vector3(t[0], 0.42, t[1]), Vector3(2.8, 0.84, 0.75))
		pipe(Vector3(t[0], 0.9, t[1]), Vector3(t[0], 1.2, t[1]), 0.02, "color:#aeb7b8", 6)
		for i in 4:
			var tint: Color = [Color(0.4, 1.0, 0.5), Color(1.0, 0.6, 0.25), Color(0.4, 0.7, 1.0), Color(0.9, 0.4, 1.0)][rng.randi() % 4]
			tube(put(Vector3(t[0] - 1.2 + i * 0.75, 0.9, t[1] + rng.randf_range(-0.25, 0.25))), _glow(tint, 0.35), 0.16, 0.07, 0.03, 8, false)
	rack(put(Vector3(37.55, 0, 24.0), 90), 2.0)
	rack(put(Vector3(39.4, 0, 30.68), 180), 2.4)
	var tank := put(Vector3(48.9, 0, 28.9), -140)
	tube(tank, "color:#3a4248", 0.35, 0.72, 0.72, 18)
	tube(tank * Transform3D(Basis(), Vector3(0, 0.35, 0)), _glass(), 1.7, 0.62, 0.62, 18)
	tube(tank * Transform3D(Basis(), Vector3(0, 2.05, 0)), "color:#3a4248", 0.25, 0.72, 0.72, 18)
	mascot(tank * Transform3D(Basis(Vector3.BACK, 0.3), Vector3(0, 1.15, 0)), "color:#5f7f5a", "color:#a9c79a", 0.33)
	light(tank * Vector3(0, 0.62, 0.95), Vector2(0.4, 0.4), Color(0.35, 1.0, 0.5), 42.0, false, true)
	neon(Vector3(42.0, 3.0, 26.6), false, Color(0.86, 0.98, 1.0), 50.0, "flicker")
	_board(put(Vector3(50.48, 1.6, 27.6), -90), Vector2(2.4, 1.2))

	# Corridors.
	for l: Array in [[3, 4, "N", 5], [5.6, 4, "N", 9], [13.4, 4, "N", 5], [17.3, 4, "N", 9], [20.2, 4, "N", 6], [4.9, 9, "S", 8], [23, 5.4, "E", 7], [0, 5.6, "W", 12], [13.5, 14, "S", 14], [19.0, 14, "S", 10]]:
		var spot := on_wall(l[0], l[1], l[2], 0.0, 0.0)
		lockers(spot, l[3], Color.WHITE if int(l[1]) % 2 == 0 else Color(1.0, 0.8, 0.62))
	for a: Array in [[2, 7, "S", 0], [2, 9, "N", 3], [10, 9, "N", 1], [16, 14, "S", 2], [23, 9, "E", 0], [10, 10, "E", 3]]:
		picture("affiches", a[3], on_wall(a[0], a[1], a[2], 1.6), Vector2(0.8, 0.8))
	for c: Array in [[10.2, 4.3, 70], [14.6, 9.2, 200], [0.1, 9.0, 40], [23.0, 13.1, 10]]:
		chair(put(at(c[0], c[1]), c[2]), "color:#5b3a24", "color:#33363a")
	for c: Vector2i in cells("p"):
		if (c.x + c.y * 2) % 4 == 1:
			neon(Vector3((c.x + 0.5) * cell, 3.0, (c.y + 0.5) * cell), c.y > 4 and c.y != 9 and c.y != 14, tired, 44.0, _state(0.34, 0.16))


func _board(xf: Transform3D, dims: Vector2) -> void:
	_move(quad("Board", geo.texture("tableau"), Vector3(-dims.x / 2.0, -dims.y / 2.0, 0.03), Vector3(dims.x, 0, 0), Vector3(0, dims.y, 0), Vector2(0, 1), Vector2(1, 0), false), xf)
	box(xf, "tex:bois", Vector3(0, 0, 0.012), Vector3(dims.x + 0.12, dims.y + 0.12, 0.03), 1.0, "xXyYZ", false, false)
	box(xf, "tex:bois", Vector3(0, -dims.y / 2.0 - 0.05, 0.08), Vector3(dims.x, 0.03, 0.12), 1.0, "xXyYZ", false, false)


# Four rows of double desks in front of a board on the west (-1) or east (1) wall.
func _class_room(x0: float, x1: float, side: float) -> void:
	var wall := x0 + 0.112 if side < 0.0 else x1 - 0.112
	_board(put(Vector3(wall, 1.6, 4.0), -90.0 * side), Vector2(3.2, 1.25))
	var turn := 90.0 * side
	table(put(Vector3(wall - side * 1.35, 0, 2.6), turn), Vector3(1.4, 0.76, 0.7), "tex:bois", "color:#4b3524")
	chair(put(Vector3(wall - side * 0.65, 0, 2.6), -turn), "color:#5b3a24", "color:#33363a")
	box(put(Vector3(wall - side * 1.3, 0.82, 2.35), rng.randf_range(-20, 20)), "color:#7a2824", Vector3.ZERO, Vector3(0.24, 0.1, 0.3), 1.0, "xXYzZ", false, false)
	for i in 4:
		for z: float in [1.5, 4.0, 6.4]:
			if rng.randf() < 0.1:
				continue
			var p := Vector3(wall - side * (3.3 + i * 1.72), 0, z)
			table(put(p, turn + rng.randf_range(-4, 4)), Vector3(1.25, 0.72, 0.52), "tex:bois", "color:#5c6266")
			for s: float in [-0.32, 0.32]:
				if rng.randf() < 0.88:
					chair(put(p + Vector3(-side * rng.randf_range(0.5, 0.68), 0, s), turn + rng.randf_range(-18, 18)), "color:#a9682f", "color:#5c6266", 0.43)
	for x: float in [x0 + 3.2, x1 - 3.2]:
		neon(Vector3(x, 3.0, 4.2), true, Color(1.0, 0.95, 0.8), 56.0, _state(0.45, 0.18))


# A basketball hoop on the wall behind it.
func _basket(xf: Transform3D) -> void:
	box(xf, "color:#8b9296", Vector3(0, 3.5, 0.35), Vector3(0.08, 0.08, 0.7), 1.0, "xXyYzZ", false, false)
	box(xf, "color:#eceae2", Vector3(0, 3.6, 0.72), Vector3(1.7, 1.0, 0.04), 1.0, "xXyYzZ", false, false)
	box(xf, "color:#d9403c", Vector3(0, 3.4, 0.745), Vector3(0.6, 0.42, 0.012), 1.0, "Z", false, false)
	for i in 10:
		var a := TAU * i / 10.0
		var b := TAU * (i + 1) / 10.0
		pipe(xf * Vector3(cos(a) * 0.24, 3.15, 1.02 + sin(a) * 0.24), xf * Vector3(cos(b) * 0.24, 3.15, 1.02 + sin(b) * 0.24), 0.014, "color:#e57f2e", 5)


# The last level of the car park: three halls that fire curtains cut from each other.
func parking() -> void:
	leaf = "porte_metal"
	frame = "color:#c79a26"
	var base := {"wall": "tex:mur_beton", "floor": "tex:sol_beton", "floor_m": 4.0, "ceiling": "tex:plafond_beton", "ceiling_m": 4.0, "height": 3.1}
	plan(2.4, [
		"LLppppppppppppqqqqqqqqqq",
		"LLppppppppppppqqqqqqqqqq",
		"ppppppppppppppqqqqqqqqqq",
		"ppppppppppppppqqqqqqqqqq",
		"ppppppppppppppqqqqqqqqqq",
		"ppppppppppppppqqqqqqqqqq",
		"ppppggguuuuuupqqqqqqqqqq",
		"ppppggguuuuuupqqqqqqqqqq",
		"rrrrrrruuuuuurrrrrrrrrrr",
		"rrrrrrrrrrrrrrrrrrrrrrrr",
		"rrrrrrrrrrrrrrrrrrrrrrrr",
		"rrrrrrrrrrrrrrrrrrrrrrrr",
		"rrrrrrrrrrrrrrrrrrrrrrrr",
		"rrrrrrrrrrrrrrrrvvvvvvvv",
		"wwwwwwwwrrrrrrrrvvvvvvvv",
		"wwwwwwwwrrrrrrrrvvvvvvvv",
	], {
		"L": LIFT, "p": base, "q": base, "r": base,
		"g": base.merged({"wall": geo.texture("mur_beton", Color(1.0, 0.93, 0.78)), "floor": "tex:lino", "floor_m": 2.2, "ceiling": "tex:dalles_plafond", "ceiling_m": 1.2, "height": 3.0}, true),
		"u": base,
		"v": base.merged({"height": 3.0}, true),
		"w": base.merged({"wall": "tex:carrelage_blanc", "wall_m": 1.6}, true),
	}, "1,0E:O 1,1E:O 13,1E:s 13,3E:s 13,6E:d 1,7S:s 13,7S:d 17,7S:s 22,7S:d 4,5S:w 5,5S:w 3,7E:d 6,6E:d 9,5S:d 12,7E:d 10,8S:d 3,13S:s 7,14E:o 18,12S:s 15,14E:d"
		+ " 17,14E:| 17,15E:| 19,14E:| 19,15E:| 21,14E:| 21,15E:| 16,13S:d 17,13S:| 18,13S:s 19,13S:| 20,13S:d 21,13S:| 22,13S:d 23,13S:|")
	build()
	lift("E")
	var id := Transform3D()
	var cold := Color(0.86, 0.96, 1.0)
	var sodium := Color(1.0, 0.62, 0.26)
	var line := "color:#cfcdbd"

	# Parking places: [x of the first, z of the back wall, how many, way of the noses, cars]
	for row: Array in [[9.0, 0.3, 9, 1.0, "rb..wg.k."], [36.4, 0.3, 8, 1.0, ".wb.rk.g"], [36.4, 9.6, 6, -1.0, "k.gr.b"], [36.4, 9.8, 6, 1.0, ".wb..r"], [3.2, 27.0, 5, -1.0, "g.b.w"], [3.2, 27.2, 5, 1.0, ".rk.."],
			[24.6, 28.2, 5, -1.0, "b.kw."], [24.6, 28.4, 5, 1.0, "r..g."]]:
		var way: float = row[3]
		for i in row[2] + 1:
			var x: float = row[0] + i * 2.55
			paint(Vector3(x, 0, row[1]), Vector3(x, 0, row[1] + way * 4.8), 0.1, line)
			if i < row[2] and row[4][i] != ".":
				var color: String = {"r": "color:#8d2320", "b": "color:#28466e", "w": "color:#c9cbc6", "g": "color:#4b5a4c", "k": "color:#26282c"}[row[4][i]]
				car(put(Vector3(x + 1.275 + rng.randf_range(-0.08, 0.08), 0, row[1] + way * rng.randf_range(2.45, 2.7)), (-90.0 if way > 0.0 else 90.0) + (180.0 if rng.randf() < 0.3 else 0.0) + rng.randf_range(-2, 2)), color, 0.0, (i * 2 + int(row[1])) % 3 == 0)
	# Pillars, with their warning band.
	for p: Array in [[8.9, 5.8], [16.6, 5.8], [24.2, 5.8], [31.9, 5.8], [8.9, 12.0], [16.6, 12.0], [36.3, 5.8], [44.0, 5.8], [51.6, 5.8], [36.3, 14.9], [44.0, 14.9], [51.9, 14.9], [51.9, 9.7],
			[2.4, 21.6], [10.8, 21.6], [16.6, 27.1], [16.6, 32.6], [24.4, 22.8], [32.0, 22.8], [40.0, 22.8], [47.6, 22.8], [40.0, 28.3], [47.6, 28.3], [30.6, 34.2], [24.4, 34.2]]:
		pillar(Vector3(p[0], 0, p[1]), 0.5, 3.1)
		for k in 3:
			geo.add_box("Band", _mat("color:#d8a820" if k % 2 == 0 else "color:#1c1d20"), Vector3(p[0] - 0.26, 0.3 + k * 0.28, p[1] - 0.26), Vector3(p[0] + 0.26, 0.58 + k * 0.28, p[1] + 0.26), 1.0, "xXzZYy", false, false)
	# The one whose driver never came back.
	car(put(Vector3(49.0, 0, 12.0), 158), "color:#6d1c1c", 90.0)
	doll(put(Vector3(46.0, 0, 13.4), 60), "color:#6b6f78", "color:#b9bec8", true)
	car(put(Vector3(21.2, 0, 9.0), 8), "color:#c9a23a", 0.0, true)
	_van(put(Vector3(35.9, 0, 32.4), 90))
	for a: Array in [[5.6, 9.6, 90], [27.0, 9.4, 90], [40.8, 17.6, 0], [13.0, 24.0, 90], [21.6, 30.6, 0], [43.8, 25.4, -90]]:
		_arrow(put(Vector3(a[0], 0, a[1]), a[2]))
	for a: Array in [[Vector3(33.0, 0, 2.4), 90.0], [Vector3(44.0, 0, 20.4), 0.0]]:  # speed bumps
		for i in 6:
			box(put(a[0], a[1]), "color:#d8a820" if i % 2 else "color:#1c1d20", Vector3(-1.05 + i * 0.42, 0.03, 0), Vector3(0.42, 0.06, 0.34), 1.0, "xXYzZ", false, false)
	for c: Vector3 in [Vector3(19.0, 0, 8.0), Vector3(23.6, 0, 8.2), Vector3(19.4, 0, 10.4), Vector3(37.2, 0, 24.6), Vector3(38.1, 0, 25.4), Vector3(9.4, 0, 33.0)]:
		_cone(put(c, rng.randf_range(0, 90)))

	# Lamps: whole rows are dead. Pipes run under the ceiling.
	for l: Array in [["p", cold, 0.32], ["q", cold, 0.42], ["r", sodium, 0.36]]:
		for c: Vector2i in cells(l[0]):
			if c.x % 3 == 1 and c.y % 3 == 1:
				neon(Vector3((c.x + 0.5) * cell, 3.1, (c.y + 0.5) * cell), c.y % 2 == 0, l[1], 88.0, _state(l[2], 0.14), 1.6)
	for z: float in [7.6, 7.95, 20.0]:
		pipe(Vector3(0.12, 2.92, z), Vector3(33.4 if z < 15.0 else 16.7, 2.92, z), 0.07, "color:#a33026" if z < 7.8 else "color:#8a9296", 8)
	for x: float in [35.0, 56.8]:
		pipe(Vector3(x, 2.95, 0.12), Vector3(x, 2.95, 19.0), 0.09, "color:#8a9296", 8)
	pipe(Vector3(0.12, 2.96, 26.0), Vector3(57.4, 2.96, 26.0), 0.11, "color:#8a9296", 8)
	pipe(Vector3(0.12, 2.92, 25.6), Vector3(57.4, 2.92, 25.6), 0.06, "color:#a33026", 8)

	# Signs.
	for a: Array in [[3, 0, "N", 0], [13, 5, "E", 3], [8, 5, "S", 2], [0, 10, "W", 0], [23, 3, "E", 0], [23, 10, "E", 1], [14, 5, "W", 3], [12, 9, "N", 2], [1, 2, "N", 1]]:
		picture("panneaux", a[3], on_wall(a[0], a[1], a[2], 1.75), Vector2(1.0, 1.0))

	# The guard's booth: his screens still look at the halls.
	table(put(Vector3(13.2, 0, 15.2)), Vector3(3.6, 0.76, 0.8), "color:#c9c4b4", "color:#4b5054")
	for i in 3:
		box(put(Vector3(12.0 + i * 1.1, 1.0, 15.05), 180.0 + (i - 1) * 14.0), "color:#1d1f23", Vector3.ZERO, Vector3(0.62, 0.46, 0.4))
		picture("ecrans", i, put(Vector3(12.0 + i * 1.1, 1.0, 15.05), (i - 1) * -14.0) * Transform3D(Basis(), Vector3(0, 0, 0.212)), Vector2(0.52, 0.38), 1.1)
	light(Vector3(13.1, 1.15, 15.9), Vector2(0.4, 0.4), Color(0.6, 0.8, 1.0), 20.0, false, true)
	chair(put(Vector3(13.4, 0, 16.3), 200), "color:#2d3136", "color:#33363a")
	lockers(put(Vector3(15.6, 0, 19.08), 180), 5)
	picture("affiches", 3, on_wall(4, 7, "S", 1.6), Vector2(0.8, 0.8))
	neon(Vector3(12.8, 3.0, 17.4), false, Color(1.0, 0.88, 0.66), 34.0, "flicker")

	# Behind the grey doors: switchboards, the ventilation, the generator.
	for i in 6:
		box(id, "color:#5c666c", Vector3(18.0 + i * 0.95, 1.05, 21.32), Vector3(0.9, 2.1, 0.4))
		box(id, _glow([Color(0.3, 1.0, 0.4), Color(1.0, 0.25, 0.15)][int(i in [2, 5])], 1.4), Vector3(18.0 + i * 0.95, 1.7, 21.11), Vector3(0.07, 0.07, 0.02), 1.0, "xXyYz", false, false)
	box(id, "color:#39525e", Vector3(27.6, 0.6, 16.6), Vector3(3.0, 1.2, 1.4))
	pipe(Vector3(26.2, 1.0, 16.6), Vector3(29.0, 1.0, 16.6), 0.55, "color:#48626f", 14, true)
	pipe(Vector3(28.6, 1.4, 16.6), Vector3(28.6, 3.1, 16.6), 0.13, "color:#8a9296", 10)
	pipe(Vector3(24.1, 2.8, 14.9), Vector3(31.15, 2.8, 14.9), 0.26, "tex:metal", 12)  # out of the wall beside the door
	pipe(Vector3(24.1, 2.8, 14.45), Vector3(24.1, 2.8, 14.9), 0.26, "tex:metal", 12)
	geo.add_ball("Knee", _mat("tex:metal"), Vector3(24.1, 2.8, 14.9), 0.26, 6, false)
	for x: float in [25.4, 28.0, 30.4]:
		pipe(Vector3(x, 2.8, 14.9), Vector3(x, 3.1, 14.9), 0.03, "color:#8a9296", 5)
	crates(Vector3(29.9, 0, 20.5), 4)  # in the corner no door opens on
	for x: float in [20.6, 27.2]:
		neon(Vector3(x, 3.1, 19.9), false, Color(1.0, 0.3, 0.2) if x > 25.0 else cold, 40.0, "flicker" if x > 25.0 else "on")

	# The car wash.
	for z: float in [34.7, 37.3]:
		for x: float in [6.4, 12.6]:
			tube(put(Vector3(x, 0.12, z)), "color:#2f62a8" if x < 10.0 else "color:#b1332c", 2.1, 0.42, 0.42, 14, true)
			pipe(Vector3(x, 0, z), Vector3(x, 3.1, z), 0.05, "color:#c4cccc", 6)
	for x: float in [6.4, 12.6]:
		box(id, "color:#8d959a", Vector3(x, 2.95, 36.0), Vector3(0.3, 0.3, 3.4))
	car(put(Vector3(9.6, 0, 36.0), 2), "color:#7f98a8")
	paint(Vector3(0.4, 0, 36.0), Vector3(18.6, 0, 36.0), 0.5, "color:#3b3e41")
	for x: float in [4.4, 14.6]:
		neon(Vector3(x, 3.1, 36.0), true, cold, 70.0, "on" if x < 10.0 else "flicker")

	# Storage: a corridor of boxes, some open.
	for i in 4:
		var x := 40.8 + i * 4.8
		if i != 2:
			crates(Vector3(x + 1.0, 0, 37.2), 3 + i)
			rack(put(Vector3(x - 1.4, 0, 38.26), 180), 1.6)
		neon(Vector3(x, 3.0, 36.0), true, Color(1.0, 0.82, 0.6), 34.0, _state(0.35, 0.2))
	doll(put(Vector3(50.3, 0, 37.5), 180), "color:#8a5a33", "color:#d9b98c")
	doll(put(Vector3(51.3, 0, 37.7), 165), "color:#5f7fae", "color:#c9d6e6")
	for x: float in [42.0, 50.4]:
		neon(Vector3(x, 3.0, 32.4), false, Color(1.0, 0.82, 0.6), 38.0, "on" if x < 45.0 else "flicker")


# The line of its roof, windscreen and bonnet, from the back (x < 0) to the nose; half its width there.
static func _van_top(x: float) -> float:
	const K := 0.045  # how round the angles are
	var roof := 2.12 - 0.012 * x * x
	var screen := 1.24 + (1.93 - x) * 1.02
	var nose := 1.24 - (x - 1.93) * 0.5
	var low := K * log(exp((screen - 1.6) / K) + exp((nose - 1.6) / K)) + 1.6
	return 1.6 - K * log(exp((1.6 - roof) / K) + exp((1.6 - low) / K))


static func _van_side(x: float, y: float) -> float:
	var wide := lerpf(0.95, 0.86, pow(clampf((y - 1.15) / 0.95, 0.0, 1.0), 1.6))
	wide *= pow(maxf(0.0, 1.0 - pow(clampf((x - 1.2) / 1.24, 0.0, 1.0), 6.0)), 0.25)
	return wide * pow(maxf(0.0, 1.0 - pow(clampf((-x - 1.9) / 0.47, 0.0, 1.0), 8.0)), 0.25)


# The van of the pizzeria, its nose towards +x.
func _van(xf: Transform3D) -> void:
	const LOW := 0.30
	const ARCH := 0.43
	const BROW := 0.06  # from the middle of the roof down to its edges
	var body: int = geo.texture("camionnette", Color.WHITE, Color.BLACK, 0.45)
	var glass: int = geo.texture("voiture", Color.WHITE, Color.BLACK, 0.9)
	var parts: int = geo.texture("voiture")
	var plain := func(p: Vector2) -> Vector2: return Vector2(0.505 + (p.x + 2.4) / 4.85 * 0.49, 0.625 + p.y * 0.12)
	var pane_of := func(a: Vector2, b: Vector2) -> Callable: return _onto(Rect2(0.505, 0.505, 0.49, 0.49), a, b)
	var edge := PackedVector2Array([Vector2(-2.311, 1.95), Vector2(-2.311, 1.1), Vector2(-2.311, LOW)])
	for wheel: float in [-1.6, 1.6]:
		var low := asin((0.35 - LOW) / ARCH)
		for k in 15:
			edge.append(Vector2(wheel, 0.35) + Vector2.from_angle(lerpf(PI + low, -low, k / 14.0)) * ARCH)
	edge.append(Vector2(2.296, LOW))
	for k in 40:
		var x := lerpf(2.296, -2.311, k / 39.0)
		edge.append(Vector2(x, _van_top(x) - BROW + 0.004))
	for s: float in [-1.0, 1.0]:
		var flank := func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, s * _van_side(p.x, p.y))
		skin(xf, body, flank, edge, Vector2(0.24, 0.24), _onto(Rect2(0, 0, 1, 0.5), Vector2(-2.4, 0.3), Vector2(2.45, 2.2)), 0.0, Vector3(0, 1, 0))
		skin(xf, glass, flank, PackedVector2Array([Vector2(0.60, 1.29), Vector2(1.60, 1.29), Vector2(1.06, 1.86), Vector2(0.60, 1.89)]), Vector2(0.3, 0.2), pane_of.call(Vector2(0.60, 1.29), Vector2(1.60, 1.89)), 0.005, Vector3(0, 1, 0))
		var low_ := Vector2(-2.12, 1.24) if s > 0.0 else Vector2(-1.95, 1.08)
		var high_ := Vector2(-1.04, 1.78) if s > 0.0 else Vector2(-0.35, 1.88)
		skin(xf, body, flank, _patch(low_, high_), Vector2(0.4, 0.2), _onto(Rect2(0.502, 0.752, 0.496, 0.246) if s > 0.0 else Rect2(0.998, 0.752, -0.496, 0.246), low_, high_), 0.006, Vector3(0, 1, 0))
		for wheel: float in [-1.6, 1.6]:
			skin(xf, "color:#0c0c0e", func(p: Vector2) -> Vector3:
				var at := Vector2(wheel, 0.35) + Vector2.from_angle(p.x) * ARCH
				return Vector3(at.x, at.y, s * lerpf(0.64, _van_side(at.x, at.y) - 0.002, p.y)),
				_patch(Vector2(-0.2, 0), Vector2(PI + 0.2, 1)), Vector2(0.3, 1), func(_p: Vector2) -> Vector2: return Vector2.ZERO, 0.0, Vector3(wheel, 0.35, s * 0.8), true)
			_wheel(xf, wheel, s * 0.89, 0.35)
		skin(xf, "color:#26282c", func(p: Vector2) -> Vector3:  # a mirror
			var wide := pow(maxf(0.0, cos(p.y)), 0.5)
			return Vector3(1.56, 1.45, s * 1.08) + Vector3(0.05 * cos(p.x) * wide, 0.16 * signf(p.y) * pow(absf(sin(p.y)), 0.6), 0.09 * sin(p.x) * wide),
			_patch(Vector2(0, -PI / 2.0), Vector2(TAU, PI / 2.0)), Vector2(PI / 5.0, PI / 5.0), func(_p: Vector2) -> Vector2: return Vector2.ZERO, 0.0, Vector3(1.56, 1.45, s * 1.08))
		box(xf, "color:#26282c", Vector3(1.55, 1.36, s * 0.97), Vector3(0.04, 0.03, 0.2), 1.0, "xXyYzZ", false, false)
	var over := func(p: Vector2) -> Vector3:  # along x, across from -1 to 1
		var brow := BROW * (1.0 - pow(p.y, 4.0)) * clampf((2.435 - p.x) / 0.12, 0.0, 1.0) * clampf((p.x + 2.365) / 0.05, 0.0, 1.0)
		return Vector3(p.x, _van_top(p.x) - BROW + brow, p.y * _van_side(p.x, _van_top(p.x) - BROW))
	skin(xf, body, over, _patch(Vector2(-2.365, -1), Vector2(2.435, 1)), Vector2(0.12, 0.25), plain, 0.0, Vector3(0, 0.6, 0))
	skin(xf, glass, over, _patch(Vector2(1.20, -0.88), Vector2(1.87, 0.88)), Vector2(0.17, 0.22), func(p: Vector2) -> Vector2: return Vector2(0.75 + p.y * 0.27, 0.505 + (p.x - 1.20) / 0.67 * 0.49), 0.006, Vector3(0, 0.6, 0))
	var front := func(p: Vector2) -> Vector3:  # across, up from 0 to 1
		var x := 1.2 + 1.24 * pow(maxf(0.0, 1.0 - pow(p.x, 4.0)), 1.0 / 6.0)
		return Vector3(x, lerpf(LOW, _van_top(x) - BROW + 0.004, p.y), p.x * 0.95)
	var back := func(p: Vector2) -> Vector3:  # across, metres from the ground
		return Vector3(-1.9 - 0.47 * pow(maxf(0.0, 1.0 - pow(p.x, 4.0)), 0.125), p.y, p.x * lerpf(0.95, 0.86, pow(clampf((p.y - 1.15) / 0.95, 0.0, 1.0), 1.6)))
	var heart := Vector3(0, 0.8, 0)
	var fine := Vector2(0.1, 0.5)
	skin(xf, body, front, _patch(Vector2(-0.85, 0), Vector2(0.85, 1)), fine, func(p: Vector2) -> Vector2: return Vector2(0.75 + p.x * 0.2, 0.74 - p.y * 0.1), 0.0, heart)
	skin(xf, body, back, _patch(Vector2(-0.9, LOW), Vector2(0.9, _van_top(-2.33) - BROW + 0.004)), Vector2(0.1, 0.25), _onto(Rect2(0, 0.5, 0.5, 0.5), Vector2(-1, 0.3), Vector2(1, 2.2)), 0.0, heart)
	skin(xf, "color:#2a2c30", front, _patch(Vector2(-0.86, 0), Vector2(0.86, 0.40)), fine, func(_p: Vector2) -> Vector2: return Vector2.ZERO, 0.014, heart)
	skin(xf, "color:#2a2c30", back, _patch(Vector2(-0.9, LOW), Vector2(0.9, 0.50)), Vector2(0.1, 0.25), func(_p: Vector2) -> Vector2: return Vector2.ZERO, 0.014, heart)
	skin(xf, parts, front, _patch(Vector2(-0.46, 0.55), Vector2(0.46, 0.86)), fine, _onto(Rect2(0.005, 0.76, 0.49, 0.23), Vector2(-0.46, 0.55), Vector2(0.46, 0.86)), 0.006, heart)
	skin(xf, parts, front, _patch(Vector2(-0.27, 0.10), Vector2(0.27, 0.28)), fine, _onto(Rect2(0.5, 0.625, -0.5, 0.125), Vector2(-0.27, 0.10), Vector2(0.27, 0.28)), 0.02, heart)
	skin(xf, parts, back, _patch(Vector2(-0.27, 0.56), Vector2(0.27, 0.69)), Vector2(0.1, 0.25), _onto(Rect2(0.0, 0.625, 0.5, 0.125), Vector2(-0.27, 0.56), Vector2(0.27, 0.69)), 0.006, heart)
	for s: float in [-1.0, 1.0]:
		var a := Vector2(0.52 if s > 0.0 else -0.84, 0.52)
		var b := Vector2(0.84 if s > 0.0 else -0.52, 0.90)
		skin(xf, glass, front, _patch(a, b), fine, _onto(Rect2(0.505, 0.005, 0.49, 0.24) if s > 0.0 else Rect2(0.995, 0.005, -0.49, 0.24), a, b), 0.006, heart)
		a = Vector2(0.77 if s > 0.0 else -0.89, 0.62)
		b = Vector2(0.89 if s > 0.0 else -0.77, 1.02)
		skin(xf, glass, back, _patch(a, b), Vector2(0.1, 0.25), _onto(Rect2(0.505, 0.255, 0.49, 0.24) if s > 0.0 else Rect2(0.995, 0.255, -0.49, 0.24), a, b), 0.006, heart)
		a = Vector2(0.10 if s > 0.0 else -0.66, 1.32)
		b = Vector2(0.66 if s > 0.0 else -0.10, 1.80)
		skin(xf, glass, back, _patch(a, b), Vector2(0.1, 0.25), pane_of.call(a, b), 0.006, heart)
	mascot(xf * Transform3D(Basis(), Vector3(-0.33, 1.46, 0.78)), "color:#8a5a33", "color:#d9b98c", 0.40)
	box(xf, "color:#0c0c0e", Vector3(0, 0.55, 0), Vector3(4.3, 0.56, 1.28), 1.0, "xXyYzZ", false, false)
	unseen(xf, Vector3(0.03, 0.6, 0), Vector3(4.8, 1.2, 1.9))
	unseen(xf, Vector3(-0.5, 1.6, 0), Vector3(3.72, 1.04, 1.8))


func _arrow(xf: Transform3D) -> void:  # towards +x
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for p: Vector2 in [Vector2(-1.1, -0.09), Vector2(0.4, -0.09), Vector2(0.4, 0.09), Vector2(-1.1, 0.09), Vector2(0.4, -0.32), Vector2(1.1, 0), Vector2(0.4, 0.32)]:
		v.append(xf * Vector3(p.x, 0.008, p.y))
		n.append(Vector3.UP)
	var uv := PackedVector2Array()
	uv.resize(v.size())
	geo.add_part("Paint", _mat("color:#cfcdbd"), v, n, uv, PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6]), false)


func _cone(xf: Transform3D) -> void:
	box(xf, "color:#c9521f", Vector3(0, 0.02, 0), Vector3(0.36, 0.04, 0.36), 1.0, "xXYzZ", false, false)
	tube(xf * Transform3D(Basis(), Vector3(0, 0.04, 0)), "color:#c9521f", 0.2, 0.13, 0.085, 10, false)
	tube(xf * Transform3D(Basis(), Vector3(0, 0.24, 0)), "color:#e9e7de", 0.12, 0.085, 0.058, 10, false)
	tube(xf * Transform3D(Basis(), Vector3(0, 0.36, 0)), "color:#c9521f", 0.16, 0.058, 0.025, 10, false)
