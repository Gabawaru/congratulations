extends RefCounted
# Finds every way out of a level and closes it. A body the size of the player walks and jumps from
# every cell of the walk grid, 0.5 m at a time: where it gets more than a few steps away from the
# walkable area, or where the floor stops, an invisible fence is put (on its own layer: it stops
# players only, neither sight nor hunters). Then the same body tries again.

const CELL := 0.5
const AWAY := 4  # steps from the walkable area: standing on a table is fine, going behind the decor is not
const LIFTS := [0.0, 0.5, 0.95]  # walking, and two heights of the jump
const DROP := 25.0
const STEP := 0.46  # the player walks up steps of 0.45 m
const DECOR := 1
const FENCE := 8

var space: PhysicsDirectSpaceState3D
var grid: RefCounted
var _body := CapsuleShape3D.new()
var _cells := {}  # Vector2i (0.75 m squares) -> point ids, to find the nearest one quickly


func _init(p_space: PhysicsDirectSpaceState3D, p_grid: RefCounted) -> void:
	space = p_space
	grid = p_grid
	_body.radius = 0.29
	_body.height = 1.55 - STEP
	for i in grid.size():
		var p: Vector3 = grid.points[i]
		_cells.get_or_add(Vector2i(floori(p.x / 0.75), floori(p.z / 0.75)), []).append(i)


# Whether feet are in the walkable area: a cell of the grid is right there, nothing in between.
func _on_grid(p: Vector3) -> bool:
	var c := Vector2i(floori(p.x / 0.75), floori(p.z / 0.75))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i: int in _cells.get(c + Vector2i(dx, dz), []):
				var q: Vector3 = grid.points[i]
				if absf(q.y - p.y) < 0.45 and Vector2(q.x - p.x, q.z - p.z).length() < 0.8 and _moves(p, Vector3(q.x, p.y, q.z)):
					return true
	return false


func _free(feet: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _body
	q.transform = Transform3D(Basis(), feet + Vector3.UP * (STEP + _body.height / 2.0))
	q.collision_mask = DECOR | FENCE
	return space.intersect_shape(q, 1).is_empty()


func _moves(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _body
	q.transform = Transform3D(Basis(), a + Vector3.UP * (STEP + 0.01 + _body.height / 2.0))
	q.motion = b - a
	q.collision_mask = DECOR | FENCE
	return space.cast_motion(q)[0] >= 1.0


# The floor under p; false when it is too steep to stand on, null when there is none.
func _floor(p: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * STEP, p + Vector3.DOWN * DROP, DECOR)
	var h := space.intersect_ray(q)
	if h.is_empty():
		return null
	return h.position if (h.normal as Vector3).y > 0.5 else false


# [{at, dir, lift, void}]: the steps to forbid. reached: how many places the body got to.
func ways_out() -> Dictionary:
	var spots := {}  # Vector3i -> [feet, steps away from the walkable area]
	var layers: Array = []  # by steps away: the keys to visit, those done first
	var done: Array = []
	for i in AWAY + 1:
		layers.append([])
		done.append(0)
	for p: Vector3 in grid.points:
		var k := _key(p)
		if not spots.has(k):
			spots[k] = [p, 0]
			layers[0].append(k)
	var links := {}  # key -> [[key it leads to, step]]
	var voids := {}  # key -> [step]
	var escapes := {}  # key -> true: one more step and the body is out
	while true:
		var away := 0
		while away <= AWAY and done[away] >= layers[away].size():
			away += 1
		if away > AWAY:
			break
		var k: Vector3i = layers[away][done[away]]
		done[away] += 1
		if spots[k][1] != away or links.has(k):  # reached by a shorter way since, or visited
			continue
		links[k] = []
		var a: Vector3 = spots[k][0]
		for d: Vector3 in [Vector3(CELL, 0, 0), Vector3(-CELL, 0, 0), Vector3(0, 0, CELL), Vector3(0, 0, -CELL)]:
			for lift: float in LIFTS:
				var up := Vector3.UP * lift
				if lift > 0.0 and not _moves(a, a + up):
					break
				if not _moves(a + up, a + d + up):
					continue
				var step := {"at": a, "dir": d * 2.0, "lift": lift, "void": false}
				var f: Variant = _floor(a + d + up)
				if f == null:
					step.void = true
					voids.get_or_add(k, []).append(step)
					continue
				if f is bool or not _free(f):
					continue
				var nk := _key(f)
				var steps := 0 if _on_grid(f) else away + 1
				if steps > AWAY:
					if not spots.has(nk):
						escapes[k] = true
					continue
				if not spots.has(nk) or spots[nk][1] > steps:
					spots[nk] = [f, steps]
					layers[steps].append(nk)
				links[k].append([nk, step])
	# Places away from the walkable area from which the body gets out: the fence goes before them.
	var into := {}  # key -> keys that lead to it
	for k in links:
		for l: Array in links[k]:
			into.get_or_add(l[0], []).append(k)
	var bad := {}
	var queue: Array = escapes.keys().filter(func(k): return spots[k][1] > 0)
	for k in queue:
		bad[k] = true
	while not queue.is_empty():
		for from in into.get(queue.pop_back(), []):
			if not bad.has(from) and spots[from][1] > 0:
				bad[from] = true
				queue.append(from)
	var out: Array = []
	for k in links:
		if bad.has(k):
			continue
		var forbidden := {}
		for l: Array in links[k]:
			if bad.has(l[0]):
				forbidden[l[1].dir] = l[1]
		for step: Dictionary in voids.get(k, []):
			forbidden[step.dir] = step
		out.append_array(forbidden.values())
	return {"out": out, "reached": spots.size()}


func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / CELL), roundi(p.y / 0.4), roundi(p.z / CELL))


# The invisible panel that forbids a step: a body standing at `at` just does not touch it.
static func fence_box(way: Dictionary) -> Array:  # [transform, size]
	var centre: Vector3 = way.at + way.dir * 0.46 + Vector3.UP * 1.4
	var side := absf((way.dir as Vector3).x) > 0.5
	return [Transform3D(Basis(), centre), Vector3(0.04, 4.0, 0.42) if side else Vector3(0.42, 4.0, 0.04)]
