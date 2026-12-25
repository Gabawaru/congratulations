extends RefCounted
# Walkable cells of an imported map, found by flood fill from a start point with physics queries
# (Godot's navmesh baking climbs onto roofs and furniture of these decors). Every cell is a spot
# where the player's body fits (a capsule above step height, so small steps stay walkable) and
# every link between two cells is a move that body can make. Loot, hunters and the lost girl are
# placed on cells and walk AStar3D paths between them, so nothing ends up where a player cannot
# go. The map's collisions must already be in the space (one physics frame after adding the map).

const CELL := 0.75
const STEP := 0.4  # highest floor difference between neighbour cells (the player steps up 0.45 m)
const BODY_RADIUS := 0.33  # the player's capsule (0.3) plus a margin
const BODY_HEIGHT := 1.6  # the player's 1.55 m (Nuit Blanche) plus a margin
const MAX_CELLS := 8000
const MAP_LAYER := 1  # decor only: players, girls and hunters are on other layers
# Where a cell's spot may move inside its square when the centre is against a wall, so that
# corridors narrower than the lattice stay connected.
const NUDGES := [Vector2.ZERO, Vector2(0.22, 0), Vector2(-0.22, 0), Vector2(0, 0.22), Vector2(0, -0.22),
	Vector2(0.22, 0.22), Vector2(-0.22, 0.22), Vector2(0.22, -0.22), Vector2(-0.22, -0.22)]

# The same, finer, for grids computed once (nuit_bake): no doorway is missed for a few centimetres.
static var _fine: Array = []
# There, a cell's spot is where there is this much room around the body (m), else that much, else just enough
# for it: tails and arms are wider than a player.
const ROOM := [0.55, 0.45]
const AGAINST_WALL := 0.12  # how much longer a metre feels per neighbour a cell lacks: walkers keep off the walls

var points := PackedVector3Array()
var astar := AStar3D.new()
var start := Vector3.ZERO  # the spot used as start: the one given, or the nearest where the body fits

var _body := CapsuleShape3D.new()  # the body above step height
var _roomy: Array[Shape3D] = []  # the room wanted around it, widest first
var _nudges: Array = NUDGES
var _exclude: Array[RID] = []


static func build(space: PhysicsDirectSpaceState3D, from: Vector3, exclude: Array[RID] = [], max_cells := MAX_CELLS, fine := false) -> RefCounted:
	var grid := new()
	if fine:
		if _fine.is_empty():
			for x in range(-3, 4):
				for z in range(-3, 4):
					_fine.append(Vector2(x, z) * 0.12)
			_fine.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
		grid._nudges = _fine
		for radius: float in ROOM:
			var wide := CylinderShape3D.new()
			wide.radius = radius
			wide.height = BODY_HEIGHT - STEP
			grid._roomy.append(wide)
	grid._exclude = exclude
	grid._body.radius = BODY_RADIUS
	grid._body.height = BODY_HEIGHT - STEP
	grid._fill(space, from, max_cells)
	return grid


# The walkable area of a map: from its start, or, when the start is shut in a small room (the
# FAPNAF backroom starts in the security office, whose only openings are high windows), from the
# nearest spot of an area of at least min_cells, on the start's level within bounds.
static func build_main(space: PhysicsDirectSpaceState3D, from: Vector3, bounds: AABB, min_cells := 150, fine := false) -> RefCounted:
	var grid: RefCounted = build(space, from, [], MAX_CELLS, fine)
	if grid.size() >= min_cells:
		return grid
	var probe: RefCounted = build(space, from, [], 1)  # only for its queries
	var seeds := []
	var x := bounds.position.x + 1.25
	while x < bounds.end.x:
		var z := bounds.position.z + 1.25
		while z < bounds.end.z:
			var spot: Variant = probe._floor(space, Vector3(x, from.y + 1.5, z), 4.0)
			if spot != null and absf((spot as Vector3).y - from.y) < 1.5 and probe._fits(space, spot):
				seeds.append(spot)
			z += 2.5
		x += 2.5
	seeds.sort_custom(func(a, b): return (a as Vector3).distance_to(from) < (b as Vector3).distance_to(from))
	var small: Array = [grid]  # areas already found too small
	for spot: Vector3 in seeds.slice(0, 60):
		if small.any(func(g): return g.size() > 0 and g.nearest(spot).distance_to(spot) < CELL):
			continue
		var area: RefCounted = build(space, spot, [], min_cells)
		if area.size() >= min_cells:
			return build(space, spot, [], MAX_CELLS, fine)
		small.append(area)
	return grid


# Links between cells as pairs of ids, and the grid made again from them (levels keep theirs).
func links() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in points.size():
		for j in astar.get_point_connections(i):
			if j > i:
				out.append(i)
				out.append(j)
	return out


static func restore(p_points: PackedVector3Array, p_links: PackedInt32Array, p_start: Vector3) -> RefCounted:
	var grid := new()
	grid.start = p_start
	grid.astar.reserve_space(maxi(p_points.size(), 1))
	for p in p_points:
		grid._add(p)
	for i in range(0, p_links.size() - 1, 2):
		grid.astar.connect_points(p_links[i], p_links[i + 1])
	for id in p_points.size():
		grid.astar.set_point_weight_scale(id, 1.0 + AGAINST_WALL * (8 - grid.openness(id)))
	return grid


func _fill(space: PhysicsDirectSpaceState3D, from: Vector3, max_cells: int) -> void:
	var first: Variant = _start_spot(space, from)
	if first == null:
		return
	start = first
	var index := {}  # Vector2i cell -> point id
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	index[Vector2i.ZERO] = _add(first)
	var origin := Vector2(start.x, start.z)
	while not queue.is_empty() and points.size() < max_cells:
		var cell: Vector2i = queue.pop_front()
		var here := points[index[cell]]
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := cell + offset
			if index.has(next):
				if not astar.are_points_connected(index[cell], index[next]) and _passable(space, here, points[index[next]]):
					astar.connect_points(index[cell], index[next])
				continue
			var spot: Variant = _cell_spot(space, origin + Vector2(next) * CELL, here)
			if spot == null:
				continue
			index[next] = _add(spot)
			astar.connect_points(index[cell], index[next])
			queue.append(next)
	# Diagonal links where the body passes: smoother paths for the girl and the hunters.
	for cell: Vector2i in index:
		for offset: Vector2i in [Vector2i(1, 1), Vector2i(1, -1)]:
			var next: Vector2i = cell + offset
			if index.has(next) and _passable(space, points[index[cell]], points[index[next]]):
				astar.connect_points(index[cell], index[next])


func _add(p: Vector3) -> int:
	var id := points.size()
	points.append(p)
	astar.add_point(id, p)
	return id


# The given start, or the nearest floor around it (up to 4 m, in sight) where the body fits:
# a map's start can be a chair or a corner of the decor.
func _start_spot(space: PhysicsDirectSpaceState3D, from: Vector3) -> Variant:
	var here: Variant = _floor(space, from)
	if here != null and _fits(space, here):
		return here
	for ring in range(1, 17):
		var radius := ring * 0.25
		for k in 16:
			var angle := TAU * k / 16.0
			var p := from + Vector3(cos(angle), 0, sin(angle)) * radius
			var spot: Variant = _floor(space, p, 1.0)
			if spot != null and _fits(space, spot) and _sees(space, from + Vector3.UP * 0.6, (spot as Vector3) + Vector3.UP * 0.6):
				return spot
	return null


# A spot in the square around xz, within STEP of the neighbour's floor, where the body fits: with room
# around it if there is one, else the nearest to the middle.
func _cell_spot(space: PhysicsDirectSpaceState3D, xz: Vector2, neighbour: Vector3) -> Variant:
	var spots := []
	for nudge: Vector2 in _nudges:
		var p := xz + nudge
		var spot: Variant = _floor(space, Vector3(p.x, neighbour.y, p.y))
		if spot != null and absf((spot as Vector3).y - neighbour.y) <= STEP and _fits(space, spot):
			spots.append(spot)
	for room: Shape3D in _roomy + ([_body] as Array[Shape3D]):
		for spot: Vector3 in spots:
			if (room == _body or _fits(space, spot, room)) and _passable(space, neighbour, spot):
				return spot
	return null


# Floor under p (searched from STEP above to `below` under it), or null.
func _floor(space: PhysicsDirectSpaceState3D, p: Vector3, below := 1.0) -> Variant:
	var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * (STEP + 0.05), p + Vector3.DOWN * below, MAP_LAYER)
	down.exclude = _exclude
	var hit := space.intersect_ray(down)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.6:
		return null
	return hit.position


func _body_at(feet: Vector3) -> Transform3D:
	return Transform3D(Basis(), feet + Vector3.UP * (STEP + _body.height / 2.0))


# The body (above step height), or the room wanted around it, overlaps nothing at this floor spot.
func _fits(space: PhysicsDirectSpaceState3D, feet: Vector3, room: Shape3D = _body) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = room
	q.transform = _body_at(feet)
	q.collision_mask = MAP_LAYER
	q.exclude = _exclude
	return space.intersect_shape(q, 1).is_empty()


# The body can move from a to b and back: nothing in the way above step height, and floor under
# the middle. Both ways (AStar links are), and at both floor levels when they differ: a walking
# body only rises or drops once its feet pass the edge of a step.
func _passable(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	if absf(a.y - b.y) > STEP:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _body
	q.collision_mask = MAP_LAYER
	q.exclude = _exclude
	var levels := [a.y] if absf(a.y - b.y) < 0.05 else [a.y, b.y]
	for y: float in levels:
		var from := Vector3(a.x, y, a.z)
		var to := Vector3(b.x, y, b.z)
		for way: Array in [[from, to], [to, from]]:
			q.transform = _body_at(way[0])
			q.motion = (way[1] as Vector3) - (way[0] as Vector3)
			if space.cast_motion(q)[0] < 1.0:
				return false
	var mid := (a + b) / 2.0
	var middle: Variant = _floor(space, Vector3(mid.x, maxf(a.y, b.y), mid.z), STEP + 1.0)
	return middle != null and (middle as Vector3).y > minf(a.y, b.y) - STEP


func _sees(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, MAP_LAYER)
	q.exclude = _exclude
	return space.intersect_ray(q).is_empty()


func size() -> int:
	return points.size()


func closest(p: Vector3) -> int:
	return astar.get_closest_point(p) if points.size() > 0 else -1


# The cell nearest to p, or p itself when there is no grid.
func nearest(p: Vector3) -> Vector3:
	return points[closest(p)] if points.size() > 0 else p


# Walking path (cell floors) from a to b, as an Array so walkers can consume it in place.
func path(a: Vector3, b: Vector3) -> Array:
	if points.is_empty():
		return []
	return Array(astar.get_point_path(closest(a), closest(b)))


# Random cell at least min_distance (straight line) from every point in avoid.
func random_cell(rng: RandomNumberGenerator, avoid: Array = [], min_distance := 0.0) -> Vector3:
	for attempt in 64:
		var p := points[rng.randi_range(0, points.size() - 1)]
		if avoid.all(func(a): return (a as Vector3).distance_to(p) >= min_distance):
			return p
	return points[rng.randi_range(0, points.size() - 1)]


# How many cells around a cell are walkable (8 = open floor, fewer = against a wall).
func openness(id: int) -> int:
	return astar.get_point_connections(id).size()


# Straight-line distance of the farthest cell from p (how big the reachable area is).
func reach_from(p: Vector3) -> float:
	var far := 0.0
	for q in points:
		far = maxf(far, q.distance_to(p))
	return far
