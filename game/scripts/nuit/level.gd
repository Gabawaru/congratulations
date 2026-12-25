extends Node3D
# A decor prepared by addons/nuit_bake: chunks of merged geometry, shown only from where they can be
# seen, doors, the walk grid of the hunters, and the light of the lamps at every cell (for the
# characters, who are not in the lightmap).

const WalkGrid := preload("res://scripts/nuit/walk_grid.gd")
const Buttons := preload("res://scripts/nuit/buttons.gd")
const ZONE := 3.0  # metres, as in bake.gd
const DOOR_TIME := 0.55
const REACH := 2.0
const DOORWAY := 0.12  # metres around a shut leaf where nobody can stand
const STOREY := 1.5  # what is further above or below a door has nothing to do with it

@export var data := {}

var grid: RefCounted
var start := Vector3.ZERO
var doors: Array[Dictionary] = []  # {node (null: it never opens), kind, open, box (closed), angle, slide, home, tween, shape}
var buttons: Array[Dictionary] = []  # beside some doors, see buttons.gd
var ways: AStar3D  # the walk grid of those who cannot open a door: the shut ones cut it

var _cuts: Array[Dictionary] = []  # door -> {cells: in its doorway, links: through it (pairs of cells), rooms: it joins}
var _room := PackedInt32Array()  # cell -> its room, every door shut; in the doorway of a door: -1 - that door
var _cells: Array[PackedInt32Array] = []  # room -> its cells
var _part := PackedInt32Array()  # room -> the part of the level it is in: open doors join rooms
var _chunks := {}  # chunk index -> MeshInstance3D
var _zone := Vector2i(1 << 20, 0)


func _ready() -> void:
	setup()


# Also callable before the level is in the tree (its loading is prepared behind a black screen).
func setup() -> void:
	if grid != null:
		return
	grid = WalkGrid.restore(data.points, data.links, data.start)
	start = data.start
	for child in get_children():
		if child.has_meta("chunk"):
			_chunks[child.get_meta("chunk")] = child
	for i in data.doors.size():
		var door: Dictionary = data.doors[i].duplicate()
		door.node = get_node_or_null("Door%d" % i)
		door.open = door.kind == "slide"  # shutters wait up, doors wait shut
		door.tween = null
		doors.append(door)
		if door.node != null:
			door.shape = door.node.get_node("Body/Shape")
			_pose(door, 1.0 if door.open else 0.0)
	_find_rooms()


# Once the level is in the tree and its collisions are there. `level`: its name.
func add_buttons(level: String) -> void:
	if buttons.is_empty():
		buttons = Buttons.put(self, level)


# Shows what can be seen from a camera, hides the rest.
func look_from(p: Vector3) -> void:
	var zone := Vector2i(floori(p.x / ZONE), floori(p.z / ZONE))
	if zone == _zone:
		return
	_zone = zone
	var seen := {}
	var known := false
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var list: Variant = data.zones.get(zone + Vector2i(dx, dz))
			if list != null:
				known = true
				for i: int in list:
					seen[i] = true
	for i: int in _chunks:
		_chunks[i].visible = not known or seen.has(i)


func show_all() -> void:
	_zone = Vector2i(1 << 20, 0)
	for i: int in _chunks:
		_chunks[i].visible = true


# Whether someone standing at p can be in sight: not when all that is around them is hidden, behind walls. Where
# there is only floor (the big ones are never hidden) nothing tells, and they are drawn.
func shows(p: Vector3) -> bool:
	var known := false
	for i: int in _chunks:
		var box: AABB = _chunks[i].get_aabb()
		if absf(p.y - clampf(p.y, box.position.y, box.end.y)) > 2.5:
			continue
		var out := Vector2(p.x - clampf(p.x, box.position.x, box.end.x), p.z - clampf(p.z, box.position.z, box.end.z)).length()
		if _chunks[i].visible and out < 1.0:
			return true
		known = known or out == 0.0
	return not known


# The lowest floor one can stand on.
func bottom() -> float:
	var low := start.y
	for p: Vector3 in grid.points:
		low = minf(low, p.y)
	return low


# Light of the lamps around p, as six colours: +x, -x, +y (from above), -y, +z, -z.
func light_at(p: Vector3) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(6)
	var id: int = grid.closest(p)
	if id < 0:
		return out
	var total := 0.0
	var ids: Array = [id]
	ids.append_array(grid.astar.get_point_connections(id))
	for i: int in ids:
		var w: float = 1.0 / (0.15 + grid.points[i].distance_squared_to(p))
		total += w
		for k in 6:
			var at := (i * 6 + k) * 3
			out[k] += Color(data.light[at], data.light[at + 1], data.light[at + 2]) * w
	for k in 6:
		out[k] = out[k] / total
	return out


# --- doors ---

# The door whose button is right in front of someone at p looking along `forward`, else the nearest door
# within reach that way (or right against it).
func door_near(p: Vector3, forward := Vector3.ZERO, reach := REACH) -> int:
	for b in buttons:
		var to := Vector3(b.at.x - p.x, 0, b.at.z - p.z)
		if to.length() < 1.5 and to.dot(b.facing) < 0.0 and forward.dot(to.normalized()) > 0.85 and absf(b.at.y - p.y) < 2.6:
			return b.door
	var best := -1
	var near := reach
	for i in doors.size():
		var c := door_at(i)
		var to := Vector3(c.x - p.x, 0, c.z - p.z)
		var d := to.length()
		if d < near and absf(c.y - p.y) < 2.6 and (forward == Vector3.ZERO or d < 0.7 or forward.dot(to / d) > 0.35):
			near = d
			best = i
	return best


# The middle of a doorway.
func door_at(i: int) -> Vector3:
	return (doors[i].box as AABB).get_center()


# Whether someone standing at p would be caught in the leaf if it closed.
func in_doorway(i: int, p: Vector3) -> bool:
	var box := (doors[i].box as AABB).grow(0.32)
	return box.has_point(Vector3(p.x, box.get_center().y, p.z)) and absf(p.y - box.position.y) < 2.6


# Doors as they are when the level opens: shutters up, the others shut.
func reset_doors() -> void:
	for i in doors.size():
		set_door(i, doors[i].kind == "slide", true)


func open_doors() -> Array:
	return range(doors.size()).filter(func(i): return doors[i].open)


# A blow on a closed door.
func shake_door(i: int) -> void:
	var door := doors[i]
	if door.node == null or door.open or not is_inside_tree():
		return
	if door.tween != null:
		door.tween.kill()
	door.tween = create_tween()
	for x: float in [0.045, -0.02, 0.0]:
		if door.kind == "slide":
			door.tween.tween_property(door.node, "position", door.home + (door.slide as Vector3) + Vector3(x, 0, x) * 0.5, 0.05)
		else:
			door.tween.tween_property(door.node, "rotation:y", signf(door.angle) * x, 0.05)


func set_door(i: int, open: bool, now := false) -> void:
	var door := doors[i]
	if door.node == null or door.open == open:
		return
	door.open = open
	_cut(i, not open)
	_join()
	for b in buttons:
		if b.door == i:
			b.node.mesh = b.looks[1 if open else 0]
	if door.tween != null:
		door.tween.kill()
	if now or not is_inside_tree():
		_pose(door, 1.0 if open else 0.0)
		return
	door.tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	door.tween.tween_method(func(t: float) -> void: _pose(door, t), 0.0 if open else 1.0, 1.0 if open else 0.0, DOOR_TIME)


# The cells one can walk to from the elevator without going through a door, open or not.
func hall() -> PackedInt32Array:
	var first: int = grid.closest(start)
	var seen := {first: true}
	var queue := [first]
	while not queue.is_empty():
		var id: int = queue.pop_back()
		for next in grid.astar.get_point_connections(id):
			if not seen.has(next) and door_between(grid.points[id], grid.points[next], true) < 0:
				seen[next] = true
				queue.append(next)
	return PackedInt32Array(seen.keys())


# The closed door between two points, or -1 (the walk grid ignores doors); any: open ones too.
func door_between(a: Vector3, b: Vector3, any := false) -> int:
	for i in doors.size():
		if doors[i].node != null and (any or not doors[i].open) and _goes_through(i, a, b):
			return i
	return -1


func _goes_through(i: int, a: Vector3, b: Vector3) -> bool:
	var box := (doors[i].box as AABB).grow(DOORWAY)
	var y := box.get_center().y
	return absf(a.y - box.position.y) < STOREY and box.intersects_segment(Vector3(a.x, y, a.z), Vector3(b.x, y, b.z)) != null


# --- rooms: where someone who opens no door can go ---

# What each door cuts, and the rooms there are once they are all shut.
func _find_rooms() -> void:
	ways = AStar3D.new()
	ways.reserve_space(maxi(grid.size(), 1))
	for id in grid.size():
		ways.add_point(id, grid.points[id], grid.astar.get_point_weight_scale(id))
	for i in range(0, data.links.size() - 1, 2):
		ways.connect_points(data.links[i], data.links[i + 1])
	_room.resize(grid.size())
	_room.fill(-1 - doors.size())
	for i in doors.size():
		var cut := {"cells": [], "links": [], "rooms": []}
		_cuts.append(cut)
		if doors[i].node == null:
			continue
		var frame := (doors[i].box as AABB).grow(DOORWAY)
		var around := frame.grow(1.6)  # a link is shorter
		var y := frame.get_center().y
		for id in grid.size():
			var p: Vector3 = grid.points[id]
			if not around.has_point(Vector3(p.x, y, p.z)) or absf(p.y - frame.position.y) > STOREY:
				continue
			if frame.has_point(Vector3(p.x, y, p.z)):
				cut.cells.append(id)
				_room[id] = -1 - i
			for next in grid.astar.get_point_connections(id):
				if next > id and _goes_through(i, p, grid.points[next]):
					cut.links.append_array([id, next])
		_cut(i, true)
	for first in grid.size():
		if _room[first] != -1 - doors.size():
			continue
		var room := PackedInt32Array([first])
		_room[first] = _cells.size()
		var k := 0
		while k < room.size():
			for next in ways.get_point_connections(room[k]):
				if _room[next] == -1 - doors.size():
					_room[next] = _cells.size()
					room.append(next)
			k += 1
		_cells.append(room)
	_part.resize(_cells.size())
	for i in doors.size():
		for id: int in _cuts[i].links:
			if _room[id] >= 0 and not _room[id] in _cuts[i].rooms:
				_cuts[i].rooms.append(_room[id])
	for i in doors.size():
		if doors[i].node != null and doors[i].open:
			_cut(i, false)
	_join()


func _cut(i: int, shut: bool) -> void:
	for k in range(0, _cuts[i].links.size(), 2):
		if shut:
			ways.disconnect_points(_cuts[i].links[k], _cuts[i].links[k + 1])
		else:
			ways.connect_points(_cuts[i].links[k], _cuts[i].links[k + 1])
	for id: int in _cuts[i].cells:
		ways.set_point_disabled(id, shut)
	if not shut:  # two doors one behind the other may cut the same link
		for other in doors.size():
			if other != i and doors[other].node != null and not doors[other].open:
				_cut(other, true)


func _join() -> void:
	for r in _part.size():
		_part[r] = r
	for i in doors.size():
		if doors[i].node == null or not doors[i].open:
			continue
		for r: int in _cuts[i].rooms:
			var from := _part[r]
			for k in _part.size():
				if _part[k] == from:
					_part[k] = _part[_cuts[i].rooms[0]]


func _part_of(id: int) -> int:
	if _room[id] >= 0:
		return _part[_room[id]]
	var joined: Array = _cuts[-1 - _room[id]].rooms
	return _part[joined[0]] if not joined.is_empty() else -1


# The part of the level a spot is in: the same for two spots with no shut door in between.
func part_at(p: Vector3) -> int:
	var id := ways.get_closest_point(p)
	return _part_of(id) if id >= 0 else -1


func cells_in(part: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for r in _part.size():
		if _part[r] == part:
			out.append_array(_cells[r])
	return out


# The parts of the level, the widest first.
func parts() -> Array:
	var sizes := {}
	for r in _part.size():
		sizes[_part[r]] = sizes.get(_part[r], 0) + _cells[r].size()
	var out := sizes.keys()
	out.sort_custom(func(a, b): return sizes[a] > sizes[b])
	return out


# The way from a to b for someone who opens no door, or [] when a shut one is in between.
func way(a: Vector3, b: Vector3) -> Array:
	if grid.size() == 0:
		return []
	return Array(ways.get_point_path(ways.get_closest_point(a), ways.get_closest_point(b)))


# The same when there is none: up to the shut door that keeps them apart, and on through it.
func way_to_door(a: Vector3, b: Vector3) -> Array:
	var ids: PackedInt64Array = grid.astar.get_id_path(grid.closest(a), grid.closest(b))
	var mine := part_at(a)
	for k in range(ids.size() - 1, -1, -1):
		if _part_of(ids[k]) == mine and not ways.is_point_disabled(ids[k]):
			var out := way(a, grid.points[ids[k]])
			for id in ids.slice(k + 1):
				out.append(grid.points[id])
			return out
	return []


# Whether someone this wide and this tall can stand at p without being in a wall, a lamp or a piece of furniture.
func fits(p: Vector3, radius: float, height: float) -> bool:
	var body := CylinderShape3D.new()
	body.radius = radius
	body.height = height - WalkGrid.STEP
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.transform.origin = p + Vector3.UP * (WalkGrid.STEP + body.height / 2.0)
	q.collision_mask = WalkGrid.MAP_LAYER
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# 0 = in the frame, 1 = out of the way.
func _pose(door: Dictionary, t: float) -> void:
	if door.kind == "slide":
		door.node.position = door.home + (door.slide as Vector3) * (1.0 - t)
	else:
		door.node.rotation.y = float(door.angle) * t
	door.shape.disabled = door.open or t > 0.15  # nobody is pushed by a leaf that moves
