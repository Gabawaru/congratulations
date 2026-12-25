extends RefCounted
# The streets of Baie-Néon as data (addons/nuit_bake/make_town.gd draws them): junctions, lanes to drive
# on the right, pavements, and the way from one place to another, by road (GPS) or on foot (the walk grid
# that town_bake.gd stores, one cell per metre). Flat: x and z of the world as a Vector2.

const T := 14.0
const LANE := 2.2  # from the middle of the road
const WALK := 5.75  # the same, for the middle of the pavement
const COLS := [1, 7, 12, 17, 22]
const ROWS := [1, 5, 9, 12]
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const NONE := Vector2i(-1, -1)

static var _tiles: AStarGrid2D
static var _feet: AStarGrid2D


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func at(j: Vector2i) -> Vector2:
	return (Vector2(j) + Vector2(0.5, 0.5)) * T


static func right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


static func is_junction(j: Vector2i) -> bool:
	return j.x in COLS and j.y in ROWS and j != Vector2i(7, 1)


# The junction one reaches from j that way, or NONE.
static func next(j: Vector2i, d: Vector2i) -> Vector2i:
	var list: Array = COLS if d.x != 0 else ROWS
	var here: int = j.x if d.x != 0 else j.y
	if d.y < 0 and j.x == 7 and j.y == 5:
		return NONE
	var k := list.find(here) + d.x + d.y
	while k >= 0 and k < list.size():
		var to := Vector2i(list[k], j.y) if d.x != 0 else Vector2i(j.x, list[k])
		if is_junction(to):
			return to
		k += d.x + d.y
	return NONE


static func ways(j: Vector2i) -> Array[Vector2i]:
	return WAYS.filter(func(d: Vector2i) -> bool: return next(j, d) != NONE)


static func junctions() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: int in COLS:
		for r: int in ROWS:
			if is_junction(Vector2i(c, r)):
				out.append(Vector2i(c, r))
	return out


# Every square of road.
static func streets() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(_tiles.region.position.y, _tiles.region.end.y):
		for x in range(_tiles.region.position.x, _tiles.region.end.x):
			if not _tiles.is_point_solid(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


# The lane from j that way: [start, end], both 7 m from the middle of their junction.
static func lane(j: Vector2i, d: Vector2i) -> PackedVector2Array:
	var way := Vector2(d)
	var side := right(way) * LANE
	return [at(j) + way * T * 0.5 + side, at(next(j, d)) - way * T * 0.5 + side]


# Through a junction, from the end of a lane going `d` to the start of the one going `turn`.
static func bend(j: Vector2i, d: Vector2i, turn: Vector2i, steps := 7) -> PackedVector2Array:
	var a := at(j) - Vector2(d) * T * 0.5 + right(Vector2(d)) * LANE
	var b := at(j) + Vector2(turn) * T * 0.5 + right(Vector2(turn)) * LANE
	var out := PackedVector2Array()
	var middle := (a + b) / 2.0
	if d.x * turn.y - d.y * turn.x != 0:  # where both lanes would meet
		middle = Vector2(b.x, a.y) if d.x != 0 else Vector2(a.x, b.y)
	for k in range(1, steps + 1):
		var t := float(k) / steps
		out.append(a.lerp(middle, t).lerp(middle.lerp(b, t), t))
	return out


# --- pavements ---

# The corner of a junction where pavements meet: which = Vector2i(±1, ±1).
static func corner(j: Vector2i, which: Vector2i) -> Vector2:
	return at(j) + Vector2(which) * WALK


# Where one can walk from a corner: [[junction, corner, crossing the road?], ...]
static func from_corner(j: Vector2i, which: Vector2i) -> Array:
	var out := []
	for d in WAYS:
		var across := Vector2i(-which.x, which.y) if d.x != 0 else Vector2i(which.x, -which.y)
		var out_of := (d.x != 0 and d.x == which.x) or (d.y != 0 and d.y == which.y)
		if out_of:  # along the road that leaves on this side
			var to := next(j, d)
			if to != NONE:
				out.append([to, across, false])
		else:
			var over := Vector2i(0, which.y) if d.x != 0 else Vector2i(which.x, 0)
			out.append([j, across, next(j, over) != NONE])
	return out


# --- strolling: along the pavements, over the crossings ---

static var _walks: AStar2D
static var _sides: Array = []  # the pavements between two corners: [id, id, where, where]


static func _weave() -> void:
	_walks = AStar2D.new()
	_sides = []
	var ids := {}
	for j in junctions():
		for which: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			ids[[j, which]] = ids.size()
			_walks.add_point(ids[[j, which]], corner(j, which))
	for from: Array in ids:
		for n: Array in from_corner(from[0], from[1]):
			var to: int = ids[[n[0], n[1]]]
			if not _walks.are_points_connected(ids[from], to):
				_walks.connect_points(ids[from], to)
				if not n[2]:
					_sides.append([ids[from], to, corner(from[0], from[1]), corner(n[0], n[1])])


# The nearest point of a pavement: [its pavement's number, where].
static func pavement(p: Vector2) -> Array:
	if _walks == null:
		_weave()
	var best := [-1, p]
	var least := INF
	for k in _sides.size():
		var q := Geometry2D.get_closest_point_to_segment(p, _sides[k][2], _sides[k][3])
		var d := q.distance_squared_to(p)
		if d < least:
			least = d
			best = [k, q]
	return best


# From one place of the town to another as a passer-by goes: to the pavement, along the streets, and in at the other end.
static func stroll(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := pavement(from)
	var b := pavement(to)
	var straight := from.distance_to(to)
	if straight < 26.0 or a[0] < 0 or straight < from.distance_to(a[1]) + to.distance_to(b[1]):
		return path(from, to)
	var middle := PackedVector2Array([a[1], b[1]])
	if a[0] != b[0]:
		var least := INF
		for i in 2:
			for k in 2:
				var way := _walks.get_point_path(_sides[a[0]][i], _sides[b[0]][k])
				if way.is_empty():
					continue
				var long: float = (a[1] as Vector2).distance_to(way[0]) + way[-1].distance_to(b[1])
				for n in range(1, way.size()):
					long += way[n - 1].distance_to(way[n])
				if long < least:
					least = long
					middle = PackedVector2Array([a[1]]) + way + PackedVector2Array([b[1]])
	var out := PackedVector2Array()
	if from.distance_to(a[1]) > 1.0:
		out = path(from, a[1])
	out.append_array(middle)
	if to.distance_to(b[1]) > 1.0:
		out.append_array(path(b[1], to))
	return out


# --- the way from here to there ---

static func setup(town: Dictionary) -> void:
	var map: PackedStringArray = town.map
	_tiles = AStarGrid2D.new()
	_tiles.region = Rect2i(0, 0, map[0].length(), map.size())
	_tiles.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_tiles.update()
	for r in map.size():
		for c in map[r].length():
			_tiles.set_point_solid(Vector2i(c, r), map[r][c] != "=")
	_feet = AStarGrid2D.new()
	var size: Vector2i = town.walk_size
	_feet.region = Rect2i(Vector2i.ZERO, size)
	_feet.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_feet.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_feet.update()
	var cells: PackedByteArray = town.walk
	for k in cells.size() * 8:
		if cells[k >> 3] & (1 << (k & 7)) == 0:
			_feet.set_point_solid(Vector2i(k % size.x, k / size.x))


# By road: the middles of the tiles, from the one nearest to `from` to the one nearest to `to`.
static func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := _nearest_road(from)
	var b := _nearest_road(to)
	if a == NONE or b == NONE:
		return PackedVector2Array()
	var out := PackedVector2Array()
	for tile: Vector2i in _tiles.get_id_path(a, b):
		var p := at(tile)
		if out.size() > 1 and is_zero_approx((out[-1] - out[-2]).cross(p - out[-1])):
			out[-1] = p  # straight on
		else:
			out.append(p)
	return out


static func _nearest_road(p: Vector2) -> Vector2i:
	var here := Vector2i((p / T).floor())
	var best := NONE
	var least := INF
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var c := here + Vector2i(dx, dy)
			if _tiles.is_in_boundsv(c) and not _tiles.is_point_solid(c):
				var d := at(c).distance_squared_to(p)
				if d < least:
					least = d
					best = c
	return best


static func on_road(p: Vector2) -> bool:
	var c := Vector2i((p / T).floor())
	return _tiles != null and _tiles.is_in_boundsv(c) and not _tiles.is_point_solid(c)


static func can_stand(p: Vector2) -> bool:
	var c := Vector2i(p.floor())
	return _feet != null and _feet.is_in_boundsv(c) and not _feet.is_point_solid(c)


static func near_free(p: Vector2, reach := 6) -> Vector2i:
	var here := Vector2i(p.floor())
	for r in reach + 1:
		var best := NONE
		var least := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and can_stand(p + Vector2(dx, dy)):
					var d := (Vector2(here + Vector2i(dx, dy)) + Vector2(0.5, 0.5)).distance_squared_to(p)
					if d < least:
						least = d
						best = here + Vector2i(dx, dy)
		if best != NONE:
			return best
	return NONE


# On foot, around walls and furniture; empty when there is no way.
static func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := near_free(from)
	var b := near_free(to)
	if a == NONE or b == NONE:
		return PackedVector2Array()
	var out := PackedVector2Array()
	for c: Vector2i in _feet.get_id_path(a, b, true):
		out.append(Vector2(c) + Vector2(0.5, 0.5))
	if not out.is_empty():
		out[-1] = to if can_stand(to) else out[-1]
	return out


# Nothing to walk into on the straight line.
static func clear(from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to) / 0.5)
	for k in range(1, steps):
		if not can_stand(from.lerp(to, float(k) / steps)):
			return false
	return true
