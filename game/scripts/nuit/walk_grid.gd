extends RefCounted
# Walkable cells of an imported map, found by flood fill from a start point with physics rays
# (Godot's navmesh baking climbs onto roofs and furniture of these decors). Every cell is
# reachable on foot from the start, so loot, hunters and the lost girl are placed on cells, and
# hunters follow AStar3D paths between them. The map's collisions must already be in the space
# (one physics frame after adding the map).

const CELL := 0.75
const STEP := 0.45  # highest floor difference between neighbour cells
const HEADROOM := 1.5
const MAX_CELLS := 8000
const MAP_LAYER := 1  # decor only: players, girls and hunters are on other layers

var points := PackedVector3Array()
var astar := AStar3D.new()


static func build(space: PhysicsDirectSpaceState3D, start: Vector3, exclude: Array[RID] = []) -> RefCounted:
	var grid := new()
	grid._fill(space, start, exclude)
	return grid


func _fill(space: PhysicsDirectSpaceState3D, start: Vector3, exclude: Array[RID]) -> void:
	var first: Variant = _floor(space, start, exclude)
	if first == null:
		return
	var index := {}  # Vector2i cell -> point id
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	index[Vector2i.ZERO] = _add(first)
	var origin := Vector2(start.x, start.z)
	while not queue.is_empty() and points.size() < MAX_CELLS:
		var cell: Vector2i = queue.pop_front()
		var here := points[index[cell]]
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := cell + offset
			if index.has(next):
				if not astar.are_points_connected(index[cell], index[next]) \
						and absf(points[index[next]].y - here.y) <= STEP and _clear(space, here, points[index[next]], exclude):
					astar.connect_points(index[cell], index[next])
				continue
			var xz := origin + Vector2(next) * CELL
			var floor: Variant = _floor(space, Vector3(xz.x, here.y, xz.y), exclude)
			if floor == null or absf((floor as Vector3).y - here.y) > STEP or not _clear(space, here, floor, exclude):
				continue
			index[next] = _add(floor)
			astar.connect_points(index[cell], index[next])
			queue.append(next)


func _add(p: Vector3) -> int:
	var id := points.size()
	points.append(p)
	astar.add_point(id, p)
	return id


# Floor under p (searched from STEP above to 1 m below) with HEADROOM free above it, or null.
func _floor(space: PhysicsDirectSpaceState3D, p: Vector3, exclude: Array[RID]) -> Variant:
	var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * (STEP + 0.05), p + Vector3.DOWN * 1.0, MAP_LAYER)
	down.exclude = exclude
	var hit := space.intersect_ray(down)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.6:
		return null
	var floor: Vector3 = hit.position
	var up := PhysicsRayQueryParameters3D.create(floor + Vector3.UP * 0.05, floor + Vector3.UP * HEADROOM, MAP_LAYER)
	up.exclude = exclude
	return null if not space.intersect_ray(up).is_empty() else floor


# Nothing between two neighbour floors at knee and chest height.
func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array[RID]) -> bool:
	for h in [0.5, 1.2]:
		var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * h, b + Vector3.UP * h, MAP_LAYER)
		q.exclude = exclude
		q.hit_back_faces = true
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func size() -> int:
	return points.size()


func closest(p: Vector3) -> int:
	return astar.get_closest_point(p) if points.size() > 0 else -1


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


# Straight-line distance of the farthest cell from p (how big the reachable area is).
func reach_from(p: Vector3) -> float:
	var far := 0.0
	for q in points:
		far = maxf(far, q.distance_to(p))
	return far
