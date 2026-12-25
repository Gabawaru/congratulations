extends SceneTree
# Prepares the levels of Nuit Blanche (tools/preparer-nuit-blanche, run before an export):
#   godot --headless --path game --script res://addons/nuit_bake/bake.gd -- --level=pizzeria[,backroom...]
# Each level comes out as one scene per platform in res://assets/baked: walls, props and lamps merged
# by material, light computed once and stored in the vertices, holes closed, doors that work, and the
# walk grid the hunters use. --plan=<file> stops after the grid and writes what a plan needs.
# To look for holes: --draft makes the level without its light (in baked/draft, not to be exported),
# look_out.gd --platform=draft --note looks at it from everywhere and writes down the holes it sees
# (holes/<level>.json), and the next bake closes them. --bare: a draft without the skin of _shell, to
# see where the map really lacks a wall (levels.gd, patches).

const Geo := preload("res://addons/nuit_bake/geo.gd")
const Levels := preload("res://addons/nuit_bake/levels.gd")
const Maker := preload("res://addons/nuit_bake/make_levels.gd")
const Seal := preload("res://addons/nuit_bake/seal.gd")
const Atlas := preload("res://addons/nuit_bake/atlas.gd")
const MapLoader := preload("res://scripts/map_loader.gd")
const WalkGrid := preload("res://scripts/nuit/walk_grid.gd")

const DECOR := 1

var geo: RefCounted
var def: Dictionary
var level := ""
var doors: Array[Dictionary] = []  # {kind: swing/slide/shut, box, slide, hinge, angle}
var body: StaticBody3D  # the decor's collisions: one shape per solid part
var shape_part: Array = []  # shape index -> part index
var fences: StaticBody3D
var grid: RefCounted
var start := Vector3.ZERO
var bounds := AABB()
var draft := false  # no light computed, into baked/draft: to look for holes without waiting
var bare := false  # a draft without its skin: look_out.gd then shows where a real wall is missing
var _clock := 0


func _initialize() -> void:
	var wanted := Levels.ids()
	var plan := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			wanted = Array(arg.get_slice("=", 1).split(","))
		elif arg.begins_with("--plan="):
			plan = arg.get_slice("=", 1)
		elif arg == "--draft":
			draft = true
		elif arg == "--bare":
			draft = true
			bare = true
	await process_frame
	for id: String in wanted:
		level = id
		def = Levels.LEVELS[id]
		_clock = Time.get_ticks_msec()
		await _load()
		await _find_ways()
		if plan != "":
			_write_plan(plan)
			continue
		_hang_lamps()
		_cut()
		await _look()
		_untangle()
		_simplify()
		await _close()
		_unwrap()
		if not _light():
			quit(1)
			return
		if not draft:
			_find_dark()
		_overlap()
		for platform: String in (["mobile"] if draft else ["pc", "mobile"]):
			_save(platform)
	quit()


func note(text: String) -> void:
	print("BAKE %s %5.1f s  %s" % [level, (Time.get_ticks_msec() - _clock) / 1000.0, text])


func _load() -> void:
	geo = Geo.new()
	for memory: Dictionary in [_used, _plains, _around, _metres, _known, _tiles_of]:
		memory.clear()
	if def.has("map"):
		_import()
	else:
		var maker := Maker.new(geo)
		maker.make(level)
		start = maker.start
		bounds = maker.bounds
		def = def.merged({"doors": maker.doors})
	_repair()
	_patch()
	_take_doors()
	note("%d parts, %d triangles" % [geo.parts.size(), geo.triangles()])
	_collide()
	for i in 3:
		await physics_frame
	_hang_doors()


func _import() -> void:
	var map: Node3D = MapLoader.build(root.get_node("Catalog").get_entry(def.map).glb)
	root.add_child(map)
	bounds = MapLoader.bounds(map)
	start = MapLoader.spawn_point(map)
	geo.add_scene(map)
	for light: OmniLight3D in map.find_children("*", "OmniLight3D", true, false):
		var power: float = light.light_energy * float(def.get("omni_power", 100.0))
		for spot: Dictionary in def.get("dim", []):
			if light.global_position.distance_to(spot.at) < spot.reach:
				power *= spot.by
		geo.lamps.append({"at": light.global_position, "size": Vector2(0.3, 0.3), "color": light.light_color, "power": power, "flicker": false, "ball": true})
	map.free()


# The materials an imported map got wrong, and what must go (see levels.gd).
func _repair() -> void:
	var changes := []
	for m: Dictionary in geo.materials:
		var change: Variant = Levels.change(def, m.name)
		changes.append(change)
		if change is Dictionary:
			for key in change:
				m[key] = change[key]
			if change.has("tint") and m.image != null and not change.has("emit"):
				m.image = null if m.mode == "glass" else m.image
	var drop := RegEx.create_from_string(def.get("drop", "^$"))
	var loose := RegEx.create_from_string(def.get("loose", "^$"))
	var kept: Array[Dictionary] = []
	for p: Dictionary in geo.parts:
		var change: Variant = changes[p.material]
		for box: Array in def.get("gone", []):
			_take_out(p, AABB(box[0], box[1] - box[0]))
		if loose.search(p.name) != null:
			p.solid = false
		if p.idx.is_empty() or drop.search(p.name) != null or (change is String and change == "drop"):
			continue
		if change is String and change == "unseen":
			p.shown = false
		kept.append(p)
	geo.parts = kept


# The triangles of a part that are wholly inside a box go.
static func _take_out(p: Dictionary, box: AABB) -> void:
	var kept := PackedInt32Array()
	for t in range(0, p.idx.size() - 2, 3):
		var corners := [p.idx[t], p.idx[t + 1], p.idx[t + 2]]
		if not corners.all(func(i: int) -> bool: return box.has_point(p.v[i])):
			kept.append_array(corners)
	p.idx = kept


func _patch() -> void:
	for patch: Dictionary in def.get("patches", []):
		if patch.has("like"):
			_carry_on(geo.add_box("patch", 0, patch.box[0], patch.box[1]), patch.like)
		elif patch.has("metres"):
			geo.add_box("patch", geo.find_material(patch.material), patch.box[0], patch.box[1], patch.metres)
		else:  # like the walls of the map
			var plain := _plain(geo.find_material(patch.material), 2)
			geo.add_box("patch", plain[0], patch.box[0], patch.box[1], plain[1].x)
	if def.has("niches"):
		_back_niches(def.niches)


# --- the pictures of what is added ---

# What is added beside the walls of a map looks like them. A material may hold several pictures on one
# sheet: the one that is needed becomes a material of its own, that can repeat.
var _used := {}  # [material, side] -> {part of the picture: [area it covers, the same times metres for the whole picture]}
var _plains := {}  # [material, part of the picture] -> material
var _around := {}  # [8 m square, side] -> {material: how often a ray hit it}
var _metres := {}  # material of _around -> metres its picture covers along x and y
var _known := {}  # [8 m square, side] -> the material it has the most


# 0 a floor, 1 a ceiling, 2 a wall.
static func _side_of(normal: Vector3) -> int:
	return 0 if normal.y > 0.7 else 1 if normal.y < -0.7 else 2


# [material, metres it covers along x and y, its part of the picture]. spot: a place on the part that is wanted.
func _plain(material: int, side: int, spot := Vector2.INF) -> Array:
	if not _used.has([material, side]):
		_used[[material, side]] = _parts_of_sheet(material, side)
	var used: Dictionary = _used[[material, side]]
	var best := Rect2()
	for rect: Rect2 in used:
		if (spot == Vector2.INF or rect.grow(0.01).has_point(spot - spot.floor())) and (best.size.x == 0.0 or used[rect][0] > used[best][0]):
			best = rect
	var m: Dictionary = geo.materials[material]
	if m.image == null or maxf(best.size.x, best.size.y) > 0.9 or minf(best.size.x, best.size.y) < 0.2 or best.end.x > 1.0 or best.end.y > 1.0:
		return [material, Vector2.ONE / _tiles(material), Rect2(0, 0, 1, 1)]
	if not _plains.has([material, best]):
		var alone := m.duplicate()
		alone.name = "%s %s" % [m.name, best]
		alone.image = m.image.duplicate()
		if alone.image.is_compressed():
			alone.image.decompress()
		alone.image = alone.image.get_region(Rect2i(best.position * Vector2(m.image.get_size()), best.size * Vector2(m.image.get_size())))
		geo.materials.append(alone)
		_plains[[material, best]] = geo.materials.size() - 1
		note("one picture of the sheet %s: %s" % [m.name, best])
	return [_plains[[material, best]], best.size * used[best][1] / used[best][0], best]


func _parts_of_sheet(material: int, side: int) -> Dictionary:
	var used := {}
	for p: Dictionary in geo.parts:
		if p.material != material:
			continue
		for t in range(0, p.idx.size() - 2, 3):
			var a: Vector3 = p.v[p.idx[t]]
			var across: Vector3 = (p.v[p.idx[t + 2]] - a).cross(p.v[p.idx[t + 1]] - a)
			var q := [p.uv[p.idx[t]], p.uv[p.idx[t + 1]], p.uv[p.idx[t + 2]]]
			var on_picture := absf((q[1] - q[0]).cross(q[2] - q[0]))
			if across.length() < 1.0 or on_picture < 0.0001 or _side_of(across.normalized()) != side:
				continue
			var low: Vector2 = q[0].min(q[1]).min(q[2])
			var span: Vector2 = q[0].max(q[1]).max(q[2]) - low
			var rect := Rect2((low - (low + Vector2.ONE * 0.01).floor()).snappedf(0.0625), span.snappedf(0.0625))
			var sum: Array = used.get_or_add(rect, [0.0, 0.0])
			sum[0] += across.length()
			sum[1] += across.length() * sqrt(across.length() / on_picture)
	return used


# The wall at `at` goes on over a box beside it: the same picture, at the same height.
func _carry_on(box: Dictionary, at: Vector3) -> void:
	for p: Dictionary in geo.parts:
		if is_same(p, box) or p.idx.is_empty() or not Geo.box_of(p).grow(0.05).has_point(at):
			continue
		for t in range(0, p.idx.size() - 2, 3):
			var c := [p.v[p.idx[t]], p.v[p.idx[t + 1]], p.v[p.idx[t + 2]]]
			var across: Vector3 = (c[2] - c[0]).cross(c[1] - c[0])
			if across.length() < 0.01 or absf((at - c[0]).dot(across.normalized())) > 0.03:
				continue
			var there := Geometry3D.get_triangle_barycentric_coords(at, c[0], c[1], c[2])
			if minf(there.x, minf(there.y, there.z)) < 0.0:
				continue
			var q := [p.uv[p.idx[t]], p.uv[p.idx[t + 1]], p.uv[p.idx[t + 2]]]
			var spot: Vector2 = (q[0] + q[1] + q[2]) / 3.0
			var plain := _plain(p.material, _side_of(across.normalized()), spot)
			box.material = plain[0]
			for k in box.v.size():
				var w := Geometry3D.get_triangle_barycentric_coords(box.v[k], c[0], c[1], c[2])
				box.uv[k] = (q[0] * w.x + q[1] * w.y + q[2] * w.z - spot.floor() - plain[2].position) / plain[2].size
			return
	push_error("no wall at %s to carry on" % at)


# Where a flat thing at p is on a picture of one metre.
static func _flat_uv(p: Vector3, normal: Vector3) -> Vector2:
	if absf(normal.y) > 0.7:
		return Vector2(p.x, p.z)
	return Vector2(p.z, -p.y) if absf(normal.x) > absf(normal.z) else Vector2(p.x, -p.y)


# What most of the walls (or floors, or ceilings) look like around a place: [material, metres], or nothing.
func _look_near(at: Vector3, side: int) -> Array:
	var square := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	if not _known.has([square, side]):
		var sum := {}
		for reach in [0, 1, 40]:
			for key: Array in _around:
				if key[1] == side and absi(key[0].x - square.x) <= reach and absi(key[0].y - square.y) <= reach:
					for m: int in _around[key]:
						sum[m] = sum.get(m, 0) + _around[key][m]
			if not sum.is_empty():
				break
		var best := -1
		for m: int in sum:
			if best < 0 or sum[m] > sum[best]:
				best = m
		_known[[square, side]] = best
	var found: int = _known[[square, side]]
	return [found, _metres[found]] if found >= 0 else []


# What was never meant to be seen looks like what is around it.
func _dress(p: Dictionary) -> void:
	var look := _look_near(Geo.box_of(p).get_center(), _side_of(p.n[p.idx[0]]))
	if look.is_empty():
		look = [geo.find_material("tex:mur_beton"), Vector2.ONE * 2.0]
	p.material = look[0]
	for k in p.v.size():
		p.uv[k] = _flat_uv(p.v[k], p.n[k]) / look[1]


# Walls whose foot is a niche with loose panels in it: around them, one sees from a room to the next.
# A board goes all along, right under the wall above, but not across the doors.
func _back_niches(niches: Dictionary) -> void:
	var material: int = geo.find_material(niches.material)
	for p: Dictionary in geo.parts.duplicate():
		if p.idx.is_empty():
			continue
		var box := Geo.box_of(p)
		var thin := 0 if box.size.x < box.size.z else 2
		var along := 2 - thin
		if absf(box.position.y - niches.top) > 0.03 or absf(box.end.y - niches.ceiling) > 0.03 or box.size[thin] > 0.02 or box.size[along] < 3.0:
			continue
		var from := box.position[along]
		var gaps := []
		for door: Dictionary in def.get("doors", []):
			if absf(door.at[thin] - box.position[thin]) < 0.15 and door.at[along] > from and door.at[along] < box.end[along]:
				gaps.append([door.at[along] - door.leaf[along] / 2.0 - 0.02, door.at[along] + door.leaf[along] / 2.0 + 0.02])
		gaps.sort()
		gaps.append([box.end[along], INF])
		for gap: Array in gaps:
			var a := box.position
			var b := box.end
			a[along] = from
			b[along] = gap[0]
			a[thin] -= 0.003
			b[thin] = a[thin] + 0.006
			a.y = niches.bottom
			b.y = niches.top + 0.02
			if b[along] - a[along] > 0.05:
				geo.add_box("Niche", material, a, b, 2.0, "xX" if thin == 0 else "zZ", false, false)
			from = gap[1]


# The leaves of the doors that really open (def.doors) leave the decor: they move on their own, with the
# signs and the handles that hang on them.
func _take_doors() -> void:
	doors = []
	var leaf_name := RegEx.create_from_string("(?i)^door(?!frame|knob)")
	for spec: Dictionary in def.get("doors", []):
		var door := {"kind": "swing", "box": AABB(), "slide": spec.get("slide", Vector3.ZERO)}
		if spec.has("shut"):
			door.kind = "shut"
		elif spec.has("slide"):
			door.kind = "slide"
		var leaf := []
		var hung := []
		if spec.has("leaf"):
			var box := AABB(spec.at - spec.leaf / 2.0, spec.leaf)
			hung = _hung_on(box)
			var picture: int = geo.texture(spec.picture) if _handles(hung).is_empty() else geo.bare(spec.picture)
			leaf.append(geo.add_box("door leaf", picture, box.position, box.end, 1.0, "xXyYzZ", true))
			_lay_on(hung, box)
		else:
			for p: Dictionary in geo.parts:
				if leaf_name.search(p.name) != null and Geo.box_of(p).get_center().distance_to(spec.at) < 0.75:
					leaf.append(p)
			if not leaf.is_empty():
				hung = _hung_on(Geo.box_of(leaf[0]))
		if leaf.is_empty():
			push_error("%s: no door at %s" % [level, spec.at])
			continue
		if spec.has("fit"):
			_fit(leaf + hung, spec.fit)
		door.box = Geo.box_of(leaf[0])
		for p: Dictionary in leaf:
			door.box = door.box.merge(Geo.box_of(p))
		var wide := 0 if door.box.size.x > door.box.size.z else 2
		for p: Dictionary in _handles(hung):
			var side: float = Geo.box_of(p).get_center()[wide] - door.box.get_center()[wide]
			if absf(side) > door.box.size[wide] * 0.2:
				door.knob = signf(side)
		if door.kind != "shut":  # what never opens stays in the decor
			for p: Dictionary in leaf + hung:
				p.door = doors.size()
		doors.append(door)


# What the map hung on a leaf, or in the hole of one it never had: signs, handles and their plates.
func _hung_on(leaf: AABB) -> Array:
	var thin := 0 if leaf.size.x < leaf.size.z else 2
	var reach := Vector3(0.1, 0.05, 0.1)
	reach[thin] = 0.32
	var around := AABB(leaf.position - reach, leaf.size + reach * 2.0)
	return geo.parts.filter(func(p: Dictionary) -> bool:
		return p.door < 0 and not p.idx.is_empty() and (_is_sign(p) or _is_handle(p)) and around.has_point(Geo.box_of(p).get_center()))


static func _is_sign(p: Dictionary) -> bool:
	return p.name.begins_with("PLACA") or p.name.begins_with("LETRERO")


func _is_handle(p: Dictionary) -> bool:
	return p.name.to_lower().begins_with("doorknob") or p.name.to_lower().begins_with("handle") \
		or (p.name.begins_with("Cube") and geo.materials[p.material].name.ends_with("Metal_Plain_Trim"))


func _handles(hung: Array) -> Array:
	return hung.filter(_is_handle)


# On a new leaf: the signs flat on the face they were in front of, the handles through it.
func _lay_on(hung: Array, leaf: AABB) -> void:
	var thin := 0 if leaf.size.x < leaf.size.z else 2
	var middle: float = leaf.get_center()[thin]
	var half: float = leaf.size[thin] / 2.0
	var plate := AABB()  # as thick as the leaf that the map had in mind
	for p: Dictionary in hung:
		if p.name.begins_with("Cube"):
			plate = Geo.box_of(p)
	var old: float = plate.get_center()[thin] if plate.size[thin] > 0.0 else middle
	var squeeze: float = (half * 2.0 + 0.02) / plate.size[thin] if plate.size[thin] > 0.0 else 1.0
	for p: Dictionary in hung:
		var box := Geo.box_of(p)
		var side := signf(box.get_center()[thin] - old)
		var knob: bool = not _is_sign(p) and not p.name.begins_with("Cube")  # as far out on one face as on the other
		for k in p.v.size():
			var v: Vector3 = p.v[k]
			if _is_sign(p):
				v[thin] = middle + side * (half + (0.004 if p.name.begins_with("PLACA") else 0.008))
			elif knob:
				v[thin] = middle + ((v[thin] - box.position[thin]) / box.size[thin] * 2.0 - 1.0) * (half + 0.07)
			else:
				v[thin] = middle + (v[thin] - old) * squeeze
			p.v[k] = v


# A leaf too narrow for its hole, or beside it: stretched to go from one edge to the other.
func _fit(leaf: Array, edges: Vector2) -> void:
	var box: AABB = Geo.box_of(leaf[0])
	for p: Dictionary in leaf:
		box = box.merge(Geo.box_of(p))
	var wide := 0 if box.size.x > box.size.z else 2
	for p: Dictionary in leaf:
		for k in p.v.size():
			var v: Vector3 = p.v[k]
			v[wide] = lerpf(edges.x, edges.y, (v[wide] - box.position[wide]) / box.size[wide])
			p.v[k] = v


# Which side each leaf turns on, and which way: where it is the least in the way once open. That is where
# nothing stands, then on the side with the most room, and there against a wall. Its handle is on the other edge.
func _hang_doors() -> void:
	var space := root.world_3d.direct_space_state
	for i in doors.size():
		var door: Dictionary = doors[i]
		if door.kind != "swing":
			continue
		var box: AABB = door.box
		var wide := Vector3.RIGHT if box.size.x > box.size.z else Vector3.BACK
		var width := box.size.dot(wide)
		var ball := SphereShape3D.new()
		ball.radius = 0.06
		var best := INF
		var stopped := 0
		for side: float in [-1.0, 1.0]:
			if side == door.get("knob", 0.0):
				continue
			for angle: float in [-PI / 2.0, PI / 2.0]:
				var hinge := box.get_center() + wide * width / 2.0 * side
				hinge.y = box.position.y
				var out := (-wide * side).rotated(Vector3.UP, angle)
				var blocked := 0
				for k in 12:  # along the open leaf, at three heights
					var s := PhysicsShapeQueryParameters3D.new()
					s.shape = ball
					s.transform.origin = hinge + out * width * (0.35 + 0.65 * (k % 4) / 3.0) + Vector3.UP * (0.5 + 0.6 * (k / 4))
					s.collision_mask = DECOR
					blocked += 1 if not space.intersect_shape(s, 1).is_empty() else 0
				var eye := Vector3.UP * 1.2
				var room := _clear(space, Vector3(box.get_center().x, box.position.y, box.get_center().z) + eye, out, 6.0)
				var beside := _clear(space, hinge + out * width * 0.6 + eye, wide * side, 3.0)
				var score := blocked * 10.0 - room + beside * 0.5
				if score < best:
					best = score
					stopped = blocked
					door.hinge = hinge
					door.angle = angle
		_face_leaf(i, wide, box, signf((box.get_center() - (door.hinge as Vector3)).dot(wide)))
		note("door %d at %s: hinge %s, angle %.0f, blocked %d/12" % [i, box.get_center().snappedf(0.01), (door.hinge as Vector3).snappedf(0.01), rad_to_deg(door.angle), stopped])


# How far one sees from a place, that way.
func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, way: Vector3, reach: float) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * reach, DECOR))
	return reach if hit.is_empty() else from.distance_to(hit.position)


# The handle painted on a new leaf (on the right of its picture) is on the edge that moves, on both faces.
func _face_leaf(i: int, wide: Vector3, box: AABB, free: float) -> void:
	for p: Dictionary in geo.parts:
		if p.door != i or p.name != "door leaf":
			continue
		for k in p.v.size():
			if absf((p.n[k] as Vector3).dot(wide)) < 0.5 and absf((p.n[k] as Vector3).y) < 0.5:
				p.uv[k].x = 0.5 + free * ((p.v[k] as Vector3) - box.get_center()).dot(wide) / box.size.dot(wide)


func _collide() -> void:
	if body != null:
		body.free()
		fences.free()
	body = StaticBody3D.new()
	body.collision_layer = DECOR
	shape_part = []
	for i in geo.parts.size():
		var p: Dictionary = geo.parts[i]
		if not p.solid or p.door >= 0:
			continue
		var faces := PackedVector3Array()
		faces.resize(p.idx.size())
		for k in p.idx.size():
			faces[k] = p.v[p.idx[k]]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		shape_part.append(i)
	root.add_child(body)
	fences = StaticBody3D.new()
	fences.collision_layer = Seal.FENCE
	root.add_child(fences)


func _find_ways() -> void:
	var space := root.world_3d.direct_space_state
	grid = WalkGrid.build_main(space, start, bounds, 150, true)
	note("grid: %d cells from %s" % [grid.size(), grid.start])
	for turn in 4:
		var found: Dictionary = Seal.new(space, grid).ways_out()
		note("turn %d: body reached %d places, %d ways out (%d into the void, %d by walking)" % [turn, found.reached, found.out.size(),
			found.out.filter(func(w): return w.void).size(), found.out.filter(func(w): return w.lift == 0.0).size()])
		if turn == 0:
			first_ways = found.out
		if found.out.is_empty():
			break
		for way: Dictionary in found.out:
			var box: Array = Seal.fence_box(way)
			var shape := BoxShape3D.new()
			shape.size = box[1]
			var col := CollisionShape3D.new()
			col.shape = shape
			col.transform = box[0]
			fences.add_child(col)
		for i in 3:
			await physics_frame


var first_ways: Array = []


# What tells a plan's reader where things are: floor and walls on a 0.25 m raster, cells, ways out.
func _write_plan(path: String) -> void:
	var space := root.world_3d.direct_space_state
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for p: Vector3 in grid.points:
		lo = lo.min(p)
		hi = hi.max(p)
	var cells := []
	var box := BoxShape3D.new()
	box.size = Vector3(0.25, 0.5, 0.25)
	var x := lo.x - 5.0
	while x < hi.x + 5.0:
		var z := lo.z - 5.0
		while z < hi.z + 5.0:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, grid.start.y + 1.2, z), Vector3(x, grid.start.y - 1.0, z), DECOR))
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.collision_mask = DECOR
			q.transform.origin = Vector3(x, grid.start.y + 1.3, z)
			cells.append([snappedf(x, 0.01), snappedf(z, 0.01), 0 if hit.is_empty() else 1, 0 if space.intersect_shape(q, 1).is_empty() else 1])
			z += 0.25
		x += 0.25
	var out := {"cells": cells, "doors": doors.map(func(d): return [d.kind, [d.box.get_center().x, d.box.get_center().y, d.box.get_center().z], [d.box.size.x, d.box.size.y, d.box.size.z]]), "start": [grid.start.x, grid.start.y, grid.start.z],
		"grid": Array(grid.points).map(func(p): return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]),
		"ways": first_ways.map(func(w): return [snappedf(w.at.x, 0.01), snappedf(w.at.y, 0.01), snappedf(w.at.z, 0.01), w.dir.x, w.dir.z, w.lift, w.void])}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()


# --- lamps ---

var lamps: Array = []  # {at, size (of the light panel, x and z), color, power, flicker, turn}


# The lamps of the map (def.lamps: parts by name), then new ones on the ceilings of dark places.
func _hang_lamps() -> void:
	lamps = geo.lamps.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level)
	for spec: Dictionary in def.get("lamps", []):
		var name := RegEx.create_from_string(spec.node)
		for p: Dictionary in geo.parts:
			if name.search(p.name) == null:
				continue
			var box: AABB = Geo.box_of(p)
			lamps.append({"at": Vector3(box.get_center().x, box.position.y - 0.06, box.get_center().z), "size": Vector2(clampf(box.size.x, 0.15, 1.5), clampf(box.size.z, 0.15, 1.5)),
				"color": spec.color, "power": spec.power, "flicker": rng.randf() < spec.get("flicker", 0.1)})
	var auto: Dictionary = def.get("auto_lamps", {})
	var added := 0
	var space := root.world_3d.direct_space_state
	# A ball of light just under a ceiling burns it white, or leaves a black ring round its fitting:
	# that one only shines downwards, from a panel.
	for l: Dictionary in lamps:
		if def.has("map") and l.get("ball", false) and not space.intersect_ray(PhysicsRayQueryParameters3D.create(l.at, l.at + Vector3.UP * 0.5, DECOR)).is_empty():
			l.ball = false
			l.size = Vector2(0.8, 0.8)
			l.power *= 0.4
	if def.has("map"):  # an amber one over the elevator, seen from afar (in the others it is a cabin)
		var foot: Vector3 = grid.start + Vector3.UP * 1.5
		var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot, foot + Vector3.UP * 6.0, DECOR))
		var at: Vector3 = roof.position if not roof.is_empty() else grid.start + Vector3.UP * 3.0
		geo.add_box("neon", geo.texture("metal", Color(0.35, 0.35, 0.36)), at - Vector3(0.36, 0.05, 0.36), at + Vector3(0.36, 0, 0.36), 1.0, "xXyzZ", false, false)
		geo.add_box("neon", geo.add_material("lift on", null, Color.WHITE, "opaque", Color(1.0, 0.66, 0.26) * 2.2), at - Vector3(0.3, 0.08, 0.3), at + Vector3(0.3, -0.05, 0.3), 1.0, "xXyzZ", false, false)
		lamps.append({"at": at - Vector3(0, 0.1, 0), "size": Vector2(0.6, 0.6), "color": Color(1.0, 0.74, 0.4), "power": 70.0, "flicker": false})
	if not auto.is_empty():
		var cells := range(grid.size())
		cells.sort_custom(func(a, b): return grid.openness(a) > grid.openness(b) if grid.openness(a) != grid.openness(b) else a < b)
		var case: int = geo.texture("metal", Color(0.35, 0.35, 0.36))
		var tube: int = geo.add_material("neon on", null, Color.WHITE, "opaque", (auto.color as Color) * 2.0)
		var off: int = geo.add_material("neon off", null, Color(0.55, 0.55, 0.5))
		for i: int in cells:
			var eye: Vector3 = grid.points[i] + Vector3.UP * 1.5
			var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3.UP * 6.0, DECOR))
			if up.is_empty() or (up.normal as Vector3).y > -0.8 or (up.position as Vector3).y < eye.y + 0.55:
				continue
			var at: Vector3 = up.position
			if lamps.any(func(l): return Vector2(l.at.x - at.x, l.at.z - at.z).length() < auto.every and space.intersect_ray(PhysicsRayQueryParameters3D.create(l.at + Vector3.DOWN * 0.3, eye, DECOR)).is_empty()):
				continue
			var works: bool = rng.randf() > auto.get("broken", 0.2)
			var along := Vector3(0.6, 0, 0.09) if rng.randf() < 0.5 else Vector3(0.09, 0, 0.6)
			geo.add_box("neon", case, at - along * 1.1 - Vector3(0.04, 0.05, 0.04), at + along * 1.1 + Vector3(0.04, 0, 0.04), 1.0, "xXyzZ", false, false)
			geo.add_box("neon", tube if works else off, at - along - Vector3(0, 0.09, 0), at + along - Vector3(0, 0.05, 0), 1.0, "xXyzZ", false, false)
			lamps.append({"at": at - Vector3(0, 0.1, 0), "size": Vector2(along.x, along.z) * 2.0, "color": auto.color, "power": auto.power if works else 0.0, "flicker": works and rng.randf() < auto.get("flicker", 0.15)})
			added += 1
	lamps = lamps.filter(func(l): return l.power > 0.0)
	note("%d lamps (%d added, %d flicker)" % [lamps.size(), added, lamps.filter(func(l): return l.flicker).size()])


# --- pieces: what is seen, from where ---

const PIECE := 4.5
const CHUNK := 9.0


# Long triangles are halved, always in the middle of an edge longer than PIECE: two triangles that
# share an edge cut it at the same point, so no crack opens between them.
static func _halve(p: Dictionary) -> void:
	var stack: Array = []
	for i in range(0, p.idx.size() - 2, 3):
		stack.append(Vector3i(p.idx[i], p.idx[i + 1], p.idx[i + 2]))
	var out := PackedInt32Array()
	var middle := {}
	while not stack.is_empty():
		var t: Vector3i = stack.pop_back()
		var best := -1
		var longest := PIECE
		for k in 3:
			var l: float = p.v[t[k]].distance_to(p.v[t[(k + 1) % 3]])
			if l > longest:
				longest = l
				best = k
		if best < 0:
			out.append_array([t.x, t.y, t.z])
			continue
		var a: int = t[best]
		var b: int = t[(best + 1) % 3]
		var c: int = t[(best + 2) % 3]
		var key := Vector2i(mini(a, b), maxi(a, b))
		if not middle.has(key):
			middle[key] = p.v.size()
			p.v.append((p.v[a] + p.v[b]) / 2.0)
			p.n.append((p.n[a] + p.n[b]).normalized())
			p.uv.append((p.uv[a] + p.uv[b]) / 2.0)
		stack.append(Vector3i(a, middle[key], c))
		stack.append(Vector3i(middle[key], b, c))
	p.idx = out


# A triangle too thin to be seen, or hit. Imported maps have thousands: they close the slits between
# the others.
static func _is_hair(p: Dictionary, i: int) -> bool:
	var a: Vector3 = p.v[p.idx[i]]
	var b: Vector3 = p.v[p.idx[i + 1]]
	var c: Vector3 = p.v[p.idx[i + 2]]
	return (c - a).cross(b - a).length() < 0.0002 * maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))


# The slivers of a wall (small triangles in the plane of a large one, side by side with it) go into the
# large one's piece. On their own they would be lit by their corners alone, some of them in the dark at
# the foot of the wall: each one drew a black line across it.
static func _join_slivers(p: Dictionary, keys: Array) -> void:
	var faces := PackedVector3Array()
	var size := {}  # piece -> twice its area
	for t in keys.size():
		var a: Vector3 = p.v[p.idx[t * 3]]
		faces.append((p.v[p.idx[t * 3 + 2]] - a).cross(p.v[p.idx[t * 3 + 1]] - a))
		size[keys[t]] = size.get(keys[t], 0.0) + faces[t].length()
	var large := func(key: Array) -> bool:
		return key[1] != Vector3i.ZERO and size.get(key, 0.0) > 0.5
	var from := []  # triangles whose sides are still to be looked at
	var small := {}
	var plane := {}  # triangle -> the plane of the large one it goes with
	for t in keys.size():
		if large.call(keys[t]):
			from.append(t)
			plane[t] = Plane(faces[t].normalized(), p.v[p.idx[t * 3]])
		else:
			small[t] = true
	if from.is_empty() or small.is_empty():
		return
	var number := {}  # the same for all the corners at one place
	var corner := PackedInt32Array()
	for i: int in p.idx:
		corner.append(number.get_or_add(Vector3i((p.v[i] * 500.0).round()), number.size()))
	var side := func(t: int, k: int) -> Vector2i:
		var a := corner[t * 3 + k]
		var b := corner[t * 3 + (k + 1) % 3]
		return Vector2i(mini(a, b), maxi(a, b))
	var along := {}  # side -> the small triangles that have it
	for t: int in small:
		for k in 3:
			along.get_or_add(side.call(t, k), []).append(t)
	while not from.is_empty():
		var t: int = from.pop_back()
		var wall: Plane = plane[t]
		for k in 3:
			for other: int in along.get(side.call(t, k), []):
				if not small.has(other) or faces[other].dot(wall.normal) <= faces[other].length() * 0.9 \
						or range(3).any(func(j: int) -> bool: return absf(wall.distance_to(p.v[p.idx[other * 3 + j]])) > 0.01):
					continue
				small.erase(other)
				var here := [keys[other][0], keys[t][1]]
				keys[other] = here if large.call(here) else keys[t]
				plane[other] = wall
				from.append(other)


# Big parts are cut into pieces of a few metres, each hidden or shown on its own. Their large faces
# are also sorted by the way they look: _look turns round those that are seen from behind.
func _cut() -> void:
	var out: Array[Dictionary] = []
	for p: Dictionary in geo.parts:
		var length: float = Geo.box_of(p).get_longest_axis_size()
		if p.door >= 0 or length < 1.2:
			out.append(p)
			continue
		if length > PIECE * 1.6:
			_halve(p)
		var keys := []  # triangle -> its piece: [square, the way it looks, if it is large]
		for i in range(0, p.idx.size() - 2, 3):
			var a: Vector3 = p.v[p.idx[i]]
			var b: Vector3 = p.v[p.idx[i + 1]]
			var c: Vector3 = p.v[p.idx[i + 2]]
			var cell := Vector3i(((a + b + c) / 3.0 / PIECE).floor()) if length > PIECE * 1.6 else Vector3i.ZERO
			var across := (c - a).cross(b - a)
			keys.append([cell, Vector3i((across.normalized() * 3.0).round()) if across.length() > 0.3 else Vector3i.ZERO])
		_join_slivers(p, keys)
		var cells := {}
		for t in keys.size():
			cells.get_or_add(keys[t], []).append(t * 3)
		if cells.size() == 1:
			p.wall = keys[0][1] != Vector3i.ZERO
			out.append(p)
			continue
		for key in cells:
			var remap := {}
			var piece := {"name": p.name, "material": p.material, "solid": p.solid, "shown": p.shown, "door": -1, "wall": key[1] != Vector3i.ZERO,
				"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "idx": PackedInt32Array()}
			for i: int in cells[key]:
				for k in 3:
					var old: int = p.idx[i + k]
					if not remap.has(old):
						remap[old] = remap.size()
						piece.v.append(p.v[old])
						piece.n.append(p.n[old])
						piece.uv.append(p.uv[old])
					piece.idx.append(remap[old])
			out.append(piece)
	geo.parts = out


var chunks: Array = []  # Vector2i of the squares that hold something visible
var zones := {}  # Vector2i (3 m square of the camera) -> PackedInt32Array of the chunks seen from it
var spare: Array[Dictionary] = []  # what no ray reached: _close brings some of it back
var holes: Array = []  # [eye, direction]: rays that left the level
const ZONE := 3.0


static func chunk_of(p: Dictionary) -> Vector2i:
	if p.has("chunk"):
		return p.chunk  # the box changes a little once simplified
	var c: Vector3 = Geo.box_of(p).get_center()
	return Vector2i(floori(c.x / CHUNK), floori(c.z / CHUNK))


# Rays from every cell, all around: pieces never reached are left out, flat ones seen from behind are
# turned round, and each zone of the level knows which chunks can be seen from it.
func _look() -> void:
	var bodies: Array[StaticBody3D] = []  # a few hundred shapes each: the physics engine takes no more
	var piece_of := {}  # body -> its shapes' pieces
	var facing := []  # the way a flat piece looks, or zero
	var see_through := []
	var chunk_id := {}
	var piece_chunk := []
	var give_shapes := func() -> void:  # to the parts that have none yet
		for piece in range(facing.size(), geo.parts.size()):
			var p: Dictionary = geo.parts[piece]
			var faces := PackedVector3Array()
			faces.resize(p.idx.size())
			var mean := Vector3.ZERO
			for k in p.idx.size():
				faces[k] = p.v[p.idx[k]]
			var total := 0.0
			for k in range(0, faces.size() - 2, 3):
				var c := (faces[k + 2] - faces[k]).cross(faces[k + 1] - faces[k])
				mean += c
				total += c.length()
			facing.append(mean.normalized() if total > 0.0 and mean.length() > 0.98 * total else Vector3.ZERO)
			see_through.append(p.door >= 0 or p.name == "Unseen" or geo.materials[p.material].mode != "opaque")
			var square := chunk_of(p)
			if not chunk_id.has(square):
				chunk_id[square] = chunk_id.size()
			p.chunk = square
			piece_chunk.append(chunk_id[square])
			p.seen = false
			if Geo.box_of(p).get_longest_axis_size() < 0.15 or total < 0.002 \
					or range(0, p.idx.size() - 2, 3).all(func(i: int) -> bool: return _is_hair(p, i)):
				continue
			if bodies.is_empty() or bodies[-1].is_inside_tree() or piece_of[bodies[-1].get_instance_id()].size() >= 256:
				bodies.append(StaticBody3D.new())
				bodies[-1].collision_layer = 16
				piece_of[bodies[-1].get_instance_id()] = []
			piece_of[bodies[-1].get_instance_id()].append(piece)
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			var col := CollisionShape3D.new()
			col.shape = shape
			bodies[-1].add_child(col)
		for b in bodies:
			if not b.is_inside_tree():
				root.add_child(b)
	give_shapes.call()
	for i in 3:
		await physics_frame
	var space := root.world_3d.direct_space_state
	_shell(space, piece_of, see_through, facing)
	give_shapes.call()
	for i in 3:
		await physics_frame
	chunks = chunk_id.keys()
	const RAYS := 260
	var golden := PI * (3.0 - sqrt(5.0))
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 16
	var behind := {}
	var front := {}
	var filled := {}
	holes = []
	var look_along := func(eye: Vector3, dir: Vector3) -> void:
		var here: Dictionary = zones.get_or_add(Vector2i(floori(eye.x / ZONE), floori(eye.z / ZONE)), {})
		var from := eye
		for step in 5:
			query.from = from
			query.to = eye + dir * 90.0
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				if holes.size() < 200000:
					holes.append([eye, dir])
				return
			var piece: int = piece_of[hit.collider_id][hit.shape]
			var p: Dictionary = geo.parts[piece]
			p.seen = true
			here[piece_chunk[piece]] = true
			var side: float = (facing[piece] as Vector3).dot(dir)
			if side > 0.02:
				behind[piece] = behind.get(piece, 0) + 1
			elif side < -0.02:
				front[piece] = front.get(piece, 0) + 1
			if not see_through[piece]:
				if not p.shown:
					filled[piece] = true
				return
			from = hit.position + dir * 0.02
	for i in grid.size():
		var eye: Vector3 = grid.points[i] + Vector3.UP * (1.5 if i % 3 else 2.0)
		for k in RAYS:
			var y := 1.0 - 2.0 * (k + 0.5) / RAYS
			var a: float = golden * k + i * 0.7
			look_along.call(eye, Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	# What no ray happened to reach, but shows from a cell: rays aimed at its own triangles.
	var reaches := func(eye: Vector3, target: Vector3, piece: int) -> bool:
		query.from = eye
		query.to = eye + (target - eye) * 1.02
		for step in 4:
			var hit := space.intersect_ray(query)
			if hit.is_empty() or piece_of[hit.collider_id][hit.shape] == piece or eye.distance_to(hit.position) > eye.distance_to(target) - 0.03:
				return true
			if not see_through[piece_of[hit.collider_id][hit.shape]]:
				return false
			query.from = hit.position + (target - eye).normalized() * 0.02
		return false
	var spots := func(p: Dictionary, many: int) -> Array:
		var out := []
		for k in many:
			var t: int = luck.randi() % (p.idx.size() / 3) * 3
			var a := sqrt(luck.randf())
			var b := luck.randf()
			out.append(p.v[p.idx[t]] * (1.0 - a) + p.v[p.idx[t + 1]] * a * (1.0 - b) + p.v[p.idx[t + 2]] * a * b)
		return out
	var late := 0
	for piece in geo.parts.size():
		var p: Dictionary = geo.parts[piece]
		if p.seen or not p.shown:
			continue
		var tried := 0
		var near := _cells_near(Geo.box_of(p).get_center(), 14.0)
		var step := maxi(1, near.size() / (20 if p.name == "Shell" else 60))
		for k in range(0, near.size(), step):
			var eye: Vector3 = grid.points[near[k]] + Vector3.UP * (1.5 if tried % 3 else 2.0)
			for target: Vector3 in spots.call(p, 6):
				if reaches.call(eye, target, piece):
					p.seen = true
					break
			tried += 1
			if p.seen:
				break
		if p.seen:
			late += 1
			zones[Vector2i(floori(grid.points[near[tried * step - step]].x / ZONE), floori(grid.points[near[tried * step - step]].z / ZONE))][piece_chunk[piece]] = true
	# The back of a wall, through a slit of the one in front of it: one would see straight through both.
	# Seen by two rays at least, away from its edges, where the next wall begins.
	var peeped := 0
	var on_back := func(eye: Vector3, target: Vector3, piece: int) -> bool:
		query.from = eye
		query.to = eye + (target - eye) * 1.02
		for step in 4:
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				return false
			var other: int = piece_of[hit.collider_id][hit.shape]
			if other == piece:
				return true
			if not see_through[other]:
				return false
			query.from = hit.position + (target - eye).normalized() * 0.02
		return false
	for piece in geo.parts.size():
		var p: Dictionary = geo.parts[piece]
		var looks: Vector3 = facing[piece]
		if not p.shown or see_through[piece] or looks == Vector3.ZERO or p.name == "Shell" or behind.get(piece, 0) > 1:
			continue
		var box: AABB = Geo.box_of(p)
		var middle := box.get_center()
		var eyes := _cells_near(middle, 7.0).filter(func(i: int) -> bool:
			return (middle - grid.points[i] - Vector3.UP * 1.5).dot(looks) > 0.2)
		var inside := box.grow(-0.04)
		for axis in 3:
			if box.size[axis] < 0.12:
				inside.position[axis] = box.position[axis] - 0.01
				inside.size[axis] = box.size[axis] + 0.02
		var many := clampi(int(box.get_longest_axis_size() * 8.0), 6, 30)
		var seen_by := 0
		for k in range(0, eyes.size(), maxi(1, eyes.size() / 24)):
			var eye: Vector3 = grid.points[eyes[k]] + Vector3.UP * luck.randf_range(1.2, 2.0)
			for target: Vector3 in spots.call(p, many):
				if inside.has_point(target) and on_back.call(eye, target, piece):
					seen_by += 1
					zones[Vector2i(floori(eye.x / ZONE), floori(eye.z / ZONE))][piece_chunk[piece]] = true
			if seen_by > 1:
				p.seen = true
				behind[piece] = 2
				peeped += 1
				break
	# The same for every square and every place it was not seen from: a room at the end of a corridor,
	# through a door, is a few pixels that random rays miss.
	var in_zone := {}
	for i in grid.size():
		in_zone.get_or_add(Vector2i(floori(grid.points[i].x / ZONE), floori(grid.points[i].z / ZONE)), []).append(i)
	var in_chunk := {}
	for piece in geo.parts.size():
		if geo.parts[piece].seen and geo.parts[piece].shown:
			in_chunk.get_or_add(piece_chunk[piece], []).append(piece)
	var aimed := 0
	for zone: Vector2i in in_zone:
		for c: int in in_chunk:
			if zones[zone].has(c):
				continue
			for k in 48:
				var piece: int = in_chunk[c][luck.randi() % in_chunk[c].size()]
				var eye: Vector3 = grid.points[in_zone[zone][luck.randi() % in_zone[zone].size()]] + Vector3.UP * luck.randf_range(1.2, 2.0)
				if reaches.call(eye, spots.call(geo.parts[piece], 1)[0], piece):
					zones[zone][c] = true
					aimed += 1
					break
	var kept: Array[Dictionary] = []
	var turned := 0
	var doubled := 0
	var dropped := 0
	var area := 0.0
	var skin := 0
	spare = []
	for piece in geo.parts.size():
		var p: Dictionary = geo.parts[piece]
		if filled.has(piece) and not p.shown:
			p.shown = true
			_dress(p)
			area += Geo.box_of(p).get_longest_axis_size()
		if p.door >= 0:
			p.seen = true
		if p.name == "Shell" and p.seen:
			skin += 1
		if p.shown and not p.seen:
			dropped += 1
			p.shown = false
			p.unseen = true
			if not p.solid:
				spare.append(p)
				continue  # a wall behind a wall still stops a body
		kept.append(p)
		if not p.shown or behind.get(piece, 0) < 2:
			continue
		if geo.materials[p.material].mode != "opaque":
			p.two_sided = true
			continue
		p.one_sided = true
		if front.get(piece, 0) * 20 < behind[piece]:  # nobody sees its front
			Geo.turn(p)
			turned += 1
		else:  # a second face, so that each side has the light that falls on it
			var twin: Dictionary = p.duplicate(true)
			Geo.turn(twin)
			twin.solid = false
			kept.append(twin)
			doubled += 1
	geo.parts = kept
	for b in bodies:
		b.queue_free()
	await physics_frame
	note("look: %d chunks, %d zones, %d pieces never seen, %d found late, %d backs seen through a slit, %d squares seen from afar, %d turned round, %d given two faces, %d hidden walls shown, %d pieces of skin kept, %d rays out" % [
		chunks.size(), zones.size(), dropped, late, peeped, aimed, turned, doubled, filled.size(), skin, holes.size()])


# Imported maps are stage sets: a floor stops short of its wall, a vent hangs in front of nothing. A
# closed skin goes around all the air that can be seen, a hand behind what is there, in the materials
# of the walls and floors nearby. Only what shows through a gap is kept (_look drops the rest).
const VOXEL := 0.5
const SKIN := 8  # voxels: the longest side of one piece


func _shell(space: PhysicsDirectSpaceState3D, piece_of: Dictionary, see_through: Array, facing: Array) -> void:
	if bare:
		return
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in grid.size():
		low = low.min(grid.points[i])
		high = high.max(grid.points[i])
	low -= Vector3(16, 3, 16)
	var n := Vector3i(((high + Vector3(16, 8, 16) - low) / VOXEL).ceil())
	var air := PackedByteArray()
	air.resize(n.x * n.y * n.z)
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 16
	var looks := {}  # [piece, side] -> its picture alone, as _plain gives it
	const RAYS := 220
	var golden := PI * (3.0 - sqrt(5.0))
	var step := maxi(1, grid.size() * RAYS / 260000)
	for i in range(0, grid.size(), step):
		var eye: Vector3 = grid.points[i] + Vector3.UP * (1.5 if i % 2 else 1.9)
		for k in RAYS:
			var y := 1.0 - 2.0 * (k + 0.5) / RAYS
			var a: float = golden * k + i * 0.9
			var dir := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			query.from = eye
			query.to = eye + dir * 60.0
			var reached := -1.0
			for through in 6:
				var hit := space.intersect_ray(query)
				if hit.is_empty():
					break
				var piece: int = piece_of[hit.collider_id][hit.shape]
				if not see_through[piece]:
					reached = eye.distance_to(hit.position)
					if (facing[piece] as Vector3) != Vector3.ZERO and geo.parts[piece].shown:  # not the walls that only collide
						var side := _side_of(hit.normal)
						if not looks.has([piece, side]):
							var p: Dictionary = geo.parts[piece]
							var spot := Vector2.ZERO
							for corner: int in p.idx:
								spot += p.uv[corner] / p.idx.size()
							looks[[piece, side]] = _plain(p.material, side, spot)
						var look: Array = looks[[piece, side]]
						_metres[look[0]] = look[1]
						var count: Dictionary = _around.get_or_add([Vector2i(floori(hit.position.x / 8.0), floori(hit.position.z / 8.0)), side], {})
						count[look[0]] = count.get(look[0], 0) + 1
					break
				query.from = hit.position + dir * 0.02
			if reached < 0.0:
				continue
			var at := (eye - low) / VOXEL
			var pace := dir * 0.5  # half a voxel at a time, up to just inside the wall
			var steps := int(reached / (VOXEL * 0.5))
			for s in steps + 1:
				air[int(at.x) + n.x * (int(at.y) + n.y * int(at.z))] = 1
				at += pace
			at = (eye + dir * (reached + 0.03) - low) / VOXEL
			if at.x >= 1.0 and at.y >= 1.0 and at.z >= 1.0 and at.x < n.x - 1 and at.y < n.y - 1 and at.z < n.z - 1:
				air[int(at.x) + n.x * (int(at.y) + n.y * int(at.z))] = 1
	# The odd corner no ray went through.
	var steps_of := [1, -1, n.x, -n.x, n.x * n.y, -n.x * n.y]
	for turn in 2:
		var more := PackedInt32Array()
		for z in range(1, n.z - 1):
			for y in range(1, n.y - 1):
				var row := n.x * (y + n.y * z)
				for x in range(1, n.x - 1):
					if air[row + x] == 0 and air[row + x + 1] + air[row + x - 1] + air[row + x + n.x] + air[row + x - n.x] + air[row + x + n.x * n.y] + air[row + x - n.x * n.y] >= 4:
						more.append(row + x)
		for at in more:
			air[at] = 1

	var before: int = geo.parts.size()
	var axes := [[0, 1, 2], [1, 0, 2], [2, 0, 1]]  # normal, then the two sides of a piece
	for face in 6:
		var d: int = axes[face / 2][0]
		var u: int = axes[face / 2][1]
		var w: int = axes[face / 2][2]
		var out: int = steps_of[face]
		for slice in range(1, n[d] - 1):
			var mask := PackedByteArray()
			mask.resize(n[u] * n[w])
			var any := false
			for b in range(1, n[w] - 1):
				for a in range(1, n[u] - 1):
					var c := Vector3i.ZERO
					c[d] = slice
					c[u] = a
					c[w] = b
					var at := c.x + n.x * (c.y + n.y * c.z)
					if air[at] == 1 and air[at + out] == 0:
						mask[a + n[u] * b] = 1
						any = true
			if not any:
				continue
			for b in n[w]:
				for a in n[u]:
					if mask[a + n[u] * b] == 0:
						continue
					var wide := 1
					while wide < SKIN and a + wide < n[u] and mask[a + wide + n[u] * b] == 1:
						wide += 1
					var tall := 1
					while tall < SKIN and b + tall < n[w]:
						var full := true
						for x in wide:
							full = full and mask[a + x + n[u] * (b + tall)] == 1
						if not full:
							break
						tall += 1
					for y in tall:
						for x in wide:
							mask[a + x + n[u] * (b + y)] = 0
					var corner := Vector3.ZERO
					corner[d] = slice + (1 if face % 2 == 0 else 0)
					corner[u] = a
					corner[w] = b
					var along := Vector3.ZERO
					along[u] = wide
					var up := Vector3.ZERO
					up[w] = tall
					var v := PackedVector3Array([low + corner * VOXEL, low + (corner + along) * VOXEL, low + (corner + along + up) * VOXEL, low + (corner + up) * VOXEL])
					var normal := Vector3.ZERO
					normal[d] = -1.0 if face % 2 == 0 else 1.0
					var idx := PackedInt32Array([0, 1, 2, 0, 2, 3])
					if (v[2] - v[0]).cross(v[1] - v[0]).dot(normal) < 0.0:
						idx = PackedInt32Array([0, 2, 1, 0, 3, 2])
					var look := _look_near((v[0] + v[2]) / 2.0, _side_of(normal))
					if look.is_empty():
						continue
					var uv := PackedVector2Array()
					for q in v:
						uv.append(_flat_uv(q, normal) / look[1])
					geo.add_part("Shell", look[0], v, PackedVector3Array([normal, normal, normal, normal]), uv, idx, false)
	var worn := {}
	for i in range(before, geo.parts.size()):
		var worn_name: String = geo.materials[geo.parts[i].material].name
		worn[worn_name] = worn.get(worn_name, 0) + 1
	note("shell: %s voxels, %d pieces of skin: %s" % [n, geo.parts.size() - before, worn])


# How many times a material's picture repeats in a metre.
var _tiles_of := {}
func _tiles(material: int) -> float:
	if _tiles_of.has(material):
		return _tiles_of[material]
	var on_picture := 0.0
	var in_world := 0.0
	for p: Dictionary in geo.parts:
		if p.material != material or in_world > 200.0:
			continue
		for k in range(0, p.idx.size() - 2, 3):
			on_picture += absf((p.uv[p.idx[k + 1]] - p.uv[p.idx[k]]).cross(p.uv[p.idx[k + 2]] - p.uv[p.idx[k]]))
			in_world += (p.v[p.idx[k + 1]] - p.v[p.idx[k]]).cross(p.v[p.idx[k + 2]] - p.v[p.idx[k]]).length()
	_tiles_of[material] = clampf(sqrt(on_picture / maxf(in_world, 0.0001)), 0.05, 4.0)
	return _tiles_of[material]


func _cells_near(p: Vector3, radius: float) -> Array:
	var near := []
	for i in grid.size():
		var d: float = grid.points[i].distance_to(p)
		if d < radius:
			near.append([d, i])
	near.sort_custom(func(a, b): return a[0] < b[0])
	return near.map(func(n): return n[1])


# --- lighter meshes ---

const HAIR := 0.002  # metres
const SAME_PLANE := 0.0015


# Imported maps have surfaces twice at the same place, or laid exactly on each other: they flicker, and
# each one puts the other in the dark when the light is computed. What the same material covers goes,
# what lies on something else comes forward by a hair, the smallest on top.
func _untangle() -> void:
	var todo := []  # [rank, -area, piece, first corner]
	var flat := []  # piece -> the way it looks when it is flat, or zero
	for i in geo.parts.size():
		var p: Dictionary = geo.parts[i]
		flat.append(Vector3.ZERO)
		if p.door >= 0 or p.idx.is_empty() or p.name == "Unseen" or not (p.shown or p.solid):
			continue
		if p.name == "Shell":  # only there for what shows through the gaps: never over a real wall
			for k in p.v.size():
				p.v[k] -= p.n[k] * HAIR
			continue
		var mean := Vector3.ZERO
		var total := 0.0
		var mine := []
		for k in range(0, p.idx.size() - 2, 3):
			var c: Vector3 = (p.v[p.idx[k + 2]] - p.v[p.idx[k]]).cross(p.v[p.idx[k + 1]] - p.v[p.idx[k]])
			mean += c
			total += c.length()
			if c.length() > 0.004:
				mine.append([0, -c.length(), i, k])
		if total > 0.0 and mean.length() > 0.9999 * total:
			flat[i] = mean.normalized()
		var rank := 3 if not p.shown else 2 if geo.materials[p.material].mode != "opaque" else 1 if flat[i] != Vector3.ZERO else 0
		for t: Array in mine:
			t[0] = rank
		todo.append_array(mine)
	todo.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1] if a[1] != b[1] else a[2] < b[2] if a[2] != b[2] else a[3] < b[3])
	var ways := {}  # rounded normal -> [normal, x and y of its planes]
	var laid := {}  # [way, plane, 2 m square] -> what lies there: places in `entries`
	var entries := []  # [corners in the plane, their box, piece, distance of the plane]
	var gone := {}  # piece -> {first corner of a triangle that goes: true}
	var level_of := PackedInt32Array()
	level_of.resize(geo.parts.size())
	for t: Array in todo:
		var p: Dictionary = geo.parts[t[2]]
		var a: Vector3 = p.v[p.idx[t[3]]]
		var b: Vector3 = p.v[p.idx[t[3] + 1]]
		var c: Vector3 = p.v[p.idx[t[3] + 2]]
		var normal := (c - a).cross(b - a).normalized()
		var way := Vector3i((normal * 200.0).round())
		if not ways.has(way):
			var x := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
			ways[way] = [normal, x, normal.cross(x)]
		var axes: Array = ways[way]
		var corners := PackedVector2Array([Vector2(a.dot(axes[1]), a.dot(axes[2])), Vector2(b.dot(axes[1]), b.dot(axes[2])), Vector2(c.dot(axes[1]), c.dot(axes[2]))])
		var box := Rect2(corners[0], Vector2.ZERO).expand(corners[1]).expand(corners[2])
		var far := a.dot(axes[0])
		var plane := roundi(far / SAME_PLANE)
		var low := Vector2i((box.position / 2.0).floor())
		var high := Vector2i((box.end / 2.0).floor())
		var under := {}  # what lies there already
		for d in [plane - 1, plane, plane + 1]:
			for x in range(low.x, high.x + 1):
				for y in range(low.y, high.y + 1):
					for id: int in laid.get([way, d, Vector2i(x, y)], []):
						if absf(entries[id][3] - far) < SAME_PLANE and box.intersects(entries[id][1]):
							under[id] = true
		var area: float = -t[1] / 2.0
		var same := 0.0
		var on_other := 0.0
		var above := 0
		for id: int in under:
			var other: Array = entries[id]
			var shared := 0.0
			for shape: PackedVector2Array in Geometry2D.intersect_polygons(corners, other[0]):
				for k in range(1, shape.size() - 1):
					shared += (shape[k] - shape[0]).cross(shape[k + 1] - shape[0]) / 2.0
			shared = absf(shared)
			if shared < 0.0004:
				continue
			if geo.parts[other[2]].material == p.material:
				same += shared
			else:
				on_other += shared
			if other[2] != t[2]:
				above = maxi(above, level_of[other[2]] + 1)
		if same > area * 0.97 or (t[0] == 3 and same + on_other > 0.0004):
			gone.get_or_add(t[2], {})[t[3]] = true
			continue
		if t[0] == 3:
			continue
		if flat[t[2]] != Vector3.ZERO:
			level_of[t[2]] = maxi(level_of[t[2]], mini(above, 5))
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				laid.get_or_add([way, plane, Vector2i(x, y)], []).append(entries.size())
		entries.append([corners, box, t[2], far])
	var kept: Array[Dictionary] = []
	var out := 0
	var lifted := 0
	for i in geo.parts.size():
		var p: Dictionary = geo.parts[i]
		if gone.has(i):
			var rest := PackedInt32Array()
			for k in range(0, p.idx.size() - 2, 3):
				if not gone[i].has(k):
					rest.append_array([p.idx[k], p.idx[k + 1], p.idx[k + 2]])
			if p.shown:
				out += gone[i].size()
				p.whole = p.idx  # a body still stops on all of it
				if rest.is_empty():
					if not p.solid:
						continue
					p.shown = false
					p.shade = rest
				else:
					p.idx = rest
			else:
				p.shade = rest
		if level_of[i] > 0 and p.shown:
			lifted += 1
			for k in p.v.size():
				p.v[k] += (flat[i] as Vector3) * HAIR * level_of[i]
		kept.append(p)
	geo.parts = kept
	note("untangled: %d triangles that were there twice, %d pieces brought forward" % [out, lifted])


const KEEP := 0.007  # metres a simplified prop may differ from the original
const KEEP_SOLID := 0.03  # and its collision


func _simplify() -> void:
	var before := 0
	var after := 0
	var solid := 0
	for p: Dictionary in geo.parts:
		p.solid_idx = p.get("whole", p.idx)
		if p.solid and p.solid_idx.size() > 180:
			p.solid_idx = lighter({"v": p.v, "n": p.n, "uv": p.uv, "idx": p.solid_idx}, KEEP_SOLID)
		if p.shown:
			before += p.idx.size() / 3
			if p.idx.size() > 120 and not p.get("wall", false):  # one would see through the edges of a lighter wall
				p.idx = lighter(p, p.get("keep", KEEP))
			after += p.idx.size() / 3
		solid += p.solid_idx.size() / 3 if p.solid else 0
	note("triangles: %d shown, %d once simplified, %d for collisions" % [before, after, solid])


# Indices of the lightest version of a part that stays within `error` metres of it.
static func lighter(p: Dictionary, error: float) -> PackedInt32Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p.v
	arrays[Mesh.ARRAY_NORMAL] = p.n
	arrays[Mesh.ARRAY_TEX_UV] = p.uv
	arrays[Mesh.ARRAY_INDEX] = p.idx
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(60.0, 25.0, [])
	var best: PackedInt32Array = p.idx
	for i in mesh.get_surface_lod_count(0):
		if mesh.get_surface_lod_size(0, i) <= error and mesh.get_surface_lod_indices(0, i).size() < best.size():
			best = mesh.get_surface_lod_indices(0, i)
	return best


# --- the last holes ---

const DRAWN := 32  # collision layers for _close: what is drawn, from the side it is drawn...
const ANY := 64  # ...and all there is, from both sides
const GRAZE := 3  # rays every 30 cm along the edges of what is drawn


# Only the front of a thing is drawn. Rays through what will be drawn find where one would see out of the
# level, by a slit or through the back of something that has none: what was left out comes back there,
# and what shows its back gets a second face. The squares they land on are seen from their zone.
func _close() -> void:
	var space := root.world_3d.direct_space_state
	var things: Array = geo.parts + spare
	var bodies: Array[StaticBody3D] = []
	var piece_of := {}  # body -> its shapes' things
	var filling := {}  # layer -> the body that takes the next shapes
	var put := func(piece: int, idx: PackedInt32Array, layer: int, both: bool) -> void:
		var body: StaticBody3D = filling.get(layer)
		if body == null or body.is_inside_tree() or piece_of[body.get_instance_id()].size() >= 256:
			body = StaticBody3D.new()
			body.collision_layer = layer
			bodies.append(body)
			filling[layer] = body
			piece_of[body.get_instance_id()] = []
		piece_of[body.get_instance_id()].append(piece)
		var faces := PackedVector3Array()
		faces.resize(idx.size())
		for k in idx.size():
			faces[k] = things[piece].v[idx[k]]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = both
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
	for piece in things.size():
		var p: Dictionary = things[piece]
		var idx: PackedInt32Array = p.idx if p.shown else p.get("shade", p.idx)
		if p.door >= 0 or p.name == "Unseen" or geo.materials[p.material].mode != "opaque" \
				or range(0, idx.size() - 2, 3).all(func(i: int) -> bool: return _is_hair(p, i)):
			continue
		if p.shown:
			put.call(piece, idx, DRAWN, _both_sides(p))
		put.call(piece, idx, ANY, true)
	var index_of := {}
	for i in chunks.size():
		index_of[chunks[i]] = i
	var ray := func(layer: int) -> PhysicsRayQueryParameters3D:
		var q := PhysicsRayQueryParameters3D.new()
		q.collision_mask = layer
		return q
	var drawn: PhysicsRayQueryParameters3D = ray.call(DRAWN)
	var any: PhysicsRayQueryParameters3D = ray.call(ANY)
	var fronts: PhysicsRayQueryParameters3D = ray.call(ANY)
	fronts.hit_back_faces = false
	var out := []  # [eye, direction] of the rays that see nothing (always the same array: look_along holds it)
	var look_along := func(eye: Vector3, dir: Vector3) -> void:
		drawn.from = eye
		drawn.to = eye + dir * 90.0
		var hit := space.intersect_ray(drawn)
		if hit.is_empty():
			out.append([eye, dir])
			return
		var square := chunk_of(things[piece_of[hit.collider_id][hit.shape]])
		if not index_of.has(square):
			index_of[square] = chunks.size()
			chunks.append(square)
		zones.get_or_add(Vector2i(floori(eye.x / ZONE), floori(eye.z / ZONE)), {})[index_of[square]] = true
	var edges := []
	for p: Dictionary in geo.parts:
		if p.shown and p.door < 0 and p.name != "Shell" and p.name != "Unseen" and geo.materials[p.material].mode == "opaque":
			edges.append_array(_rim(p))
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	const RAYS := 260
	var golden := PI * (3.0 - sqrt(5.0))
	var twins := {}  # thing -> the triangles that already have a second face
	var known: Array = _known_holes()
	for sweep in 10:
		out.clear()
		for b in bodies:
			if not b.is_inside_tree():
				root.add_child(b)
		for i in 3:
			await physics_frame
		for i in grid.size():
			var eye: Vector3 = grid.points[i] + Vector3.UP * luck.randf_range(1.2, 2.0)
			for k in RAYS:
				var y := 1.0 - 2.0 * (k + 0.5) / RAYS
				var a: float = golden * k + i * 1.3 + sweep * 0.37 + 0.2
				look_along.call(eye, Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
		for h: Array in known:
			look_along.call(Vector3(h[0], h[1], h[2]), Vector3(h[3], h[4], h[5]).normalized())
		var random := out.size()
		for edge: Array in edges:
			var eyes: PackedInt32Array = edge[3]
			var many := clampi(ceili((edge[0] as Vector3).distance_to(edge[1]) / 0.3), 1, 14) * GRAZE
			for k in many:
				var aside := exp(luck.randf_range(-6.9, -2.8))  # 1 mm to 6 cm
				var target: Vector3 = (edge[0] as Vector3).lerp(edge[1], (k + luck.randf()) / many) + edge[2] * aside
				var eye: Vector3 = grid.points[eyes[luck.randi() % eyes.size()]] + Vector3.UP * luck.randf_range(1.2, 2.0)
				look_along.call(eye, eye.direction_to(target))
		var found := out.size()
		var back := 0
		var lined := 0
		var void_seen := 0
		for turn in 6:  # behind what is mended there may be something else
			if out.is_empty():
				break
			var again := out.duplicate()
			out.clear()
			for o: Array in again:
				look_along.call(o[0], o[1])
			for o: Array in out:
				any.from = o[0]
				any.to = o[0] + o[1] * 90.0
				fronts.from = any.from
				fronts.to = any.to
				var hit := space.intersect_ray(any)
				if hit.is_empty():
					void_seen += 1
					continue
				var piece: int = piece_of[hit.collider_id][hit.shape]
				var p: Dictionary = things[piece]
				var facing := space.intersect_ray(fronts)
				if not facing.is_empty() and facing.position.distance_to(hit.position) < 0.0005:
					if not p.shown:  # it was left out
						_show_again(p)
						if piece >= geo.parts.size():
							p.spared = true
						put.call(piece, p.idx, DRAWN, _both_sides(p))
						back += 1
					continue
				var mine := _facing_away(p, hit.position, o[1], twins.get_or_add(piece, {}))
				if mine.is_empty():
					continue
				things.append(_lining(p, mine))
				put.call(things.size() - 1, things[-1].idx, DRAWN, false)
				lined += 1
			for b in bodies:
				if not b.is_inside_tree():
					root.add_child(b)
			for i in 3:
				await physics_frame
		note("close: %d edges, %d rays out by chance and %d along the edges; %d pieces brought back, %d backs lined, %d left, %d into the void" % [
			edges.size(), random, found - random, back, lined, out.size(), void_seen])
		if found == 0:
			break
	var first: int = geo.parts.size()
	for piece in range(first, things.size()):
		if things[piece].shown:
			geo.parts.append(things[piece])
	for b in bodies:
		b.queue_free()
	await physics_frame


# Where look_out.gd saw the void in a level already made: [eye, direction], six numbers.
func _known_holes() -> Array:
	var path := "res://addons/nuit_bake/holes/%s.json" % level
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else []


func _both_sides(p: Dictionary) -> bool:
	return (p.get("two_sided", false) or geo.materials[p.material].two_sided) and not p.get("one_sided", false)


func _show_again(p: Dictionary) -> void:
	p.shown = true
	p.idx = p.get("shade", p.idx)
	if not p.has("solid_idx"):
		p.solid_idx = p.idx
	if p.name == "Shell":
		for k in p.v.size():
			p.v[k] -= p.n[k] * HAIR
	elif not p.get("unseen", false):  # it was never meant to be seen
		_dress(p)


# The triangle of a part whose back is at `at` for a ray going `dir`, and all that look the same way:
# their first corners in p.idx. Empty when they were given already.
func _facing_away(p: Dictionary, at: Vector3, dir: Vector3, given: Dictionary) -> PackedInt32Array:
	var idx: PackedInt32Array = p.idx if p.shown else p.get("shade", p.idx)
	var looks := Vector3.ZERO
	var ways := PackedVector3Array()
	for k in range(0, idx.size() - 2, 3):
		var a: Vector3 = p.v[idx[k]]
		var n: Vector3 = (p.v[idx[k + 2]] - a).cross(p.v[idx[k + 1]] - a).normalized()
		ways.append(n)
		if looks == Vector3.ZERO and n.dot(dir) > 0.0 and absf((at - a).dot(n)) < 0.003 \
				and Geometry3D.segment_intersects_triangle(at - dir * 0.05, at + dir * 0.05, a, p.v[idx[k + 1]], p.v[idx[k + 2]]) != null:
			looks = n
	var out := PackedInt32Array()
	if looks == Vector3.ZERO:
		return out
	for t in ways.size():
		if ways[t].dot(looks) > 0.9 and not given.has(t * 3):
			given[t * 3] = true
			out.append(t * 3)
	return out


# A second face for some triangles of a part.
func _lining(p: Dictionary, triangles: PackedInt32Array) -> Dictionary:
	var idx: PackedInt32Array = p.idx if p.shown else p.get("shade", p.idx)
	var place := {}
	var twin := {"name": p.name, "material": p.material, "v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
		"idx": PackedInt32Array(), "solid": false, "shown": true, "door": -1, "seen": true, "one_sided": true, "chunk": chunk_of(p)}
	for t in triangles:
		for k in 3:
			var from: int = idx[t + k]
			if not place.has(from):
				place[from] = twin.v.size()
				twin.v.append(p.v[from])
				twin.n.append(p.n[from])
				twin.uv.append(p.uv[from])
			twin.idx.append(place[from])
	if not p.shown and not p.get("unseen", false):
		_dress(twin)
	Geo.turn(twin)
	twin.solid_idx = PackedInt32Array()
	return twin


# The edges that no other triangle of a part shares, and from where they can be seen:
# [from, to, the way out of the part, cells].
func _rim(p: Dictionary) -> Array:
	var once := {}
	for t in range(0, p.idx.size() - 2, 3):
		var normal: Vector3 = (p.v[p.idx[t + 2]] - p.v[p.idx[t]]).cross(p.v[p.idx[t + 1]] - p.v[p.idx[t]]).normalized()
		for k in 3:
			var a: Vector3 = p.v[p.idx[t + k]]
			var b: Vector3 = p.v[p.idx[t + (k + 1) % 3]]
			var ka := Vector3i((a * 500.0).round())
			var kb := Vector3i((b * 500.0).round())
			if ka == kb:
				continue
			var key := [ka, kb] if ka < kb else [kb, ka]
			if once.has(key):
				once[key] = []
				continue
			var aside := (b - a).cross(normal).normalized()
			once[key] = [a, b, aside if aside.dot(p.v[p.idx[t + (k + 2) % 3]] - a) < 0.0 else -aside, normal]
	var rim: Array = once.values().filter(func(edge: Array) -> bool:
		return not edge.is_empty() and (edge[0] as Vector3).distance_to(edge[1]) > 0.12)
	if rim.is_empty():
		return []
	var near := _cells_near(Geo.box_of(p).get_center(), 8.0)
	var out := []
	for edge: Array in rim:
		var eyes := PackedInt32Array()
		for i: int in near:
			if (grid.points[i] + Vector3.UP * 1.5 - edge[0]).dot(edge[3]) > 0.05:
				eyes.append(i)
		if not eyes.is_empty():
			out.append([edge[0], edge[1], edge[2], eyes])
	return out


# --- light: a map for the large surfaces, one colour per vertex for the rest ---

const TEXEL := 1.0 / 14.0  # metres

var mapped := {}  # arrays of every lightmapped triangle, with its second UV and the piece it is from
var map_size := Vector2i.ZERO
var loose: Array = []  # pieces lit per vertex


func _unwrap() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var tag := PackedColorArray()
	var idx := PackedInt32Array()
	loose = []
	var area_mapped := 0.0
	for i in geo.parts.size():
		var p: Dictionary = geo.parts[i]
		p.mapped = false
		if not p.shown or p.idx.is_empty():
			continue
		var m: Dictionary = geo.materials[p.material]
		var area := 0.0
		for k in range(0, p.idx.size() - 2, 3):
			area += (p.v[p.idx[k + 2]] - p.v[p.idx[k]]).cross(p.v[p.idx[k + 1]] - p.v[p.idx[k]]).length() / 2.0
		if m.mode != "opaque" or p.get("loose", false) or m.emit.get_luminance() > 0.2 or area < 0.25 \
				or (area / (p.idx.size() / 3.0) < 0.02 and not p.get("wall", false)):
			loose.append(i)
			continue
		p.mapped = true
		area_mapped += area
		var base := v.size()
		v.append_array(p.v)
		n.append_array(p.n)
		uv.append_array(p.uv)
		var c := Color8(i & 255, (i >> 8) & 255, (i >> 16) & 255)
		for k in p.v.size():
			tag.append(c)
		for k: int in p.idx:
			idx.append(base + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = tag
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var error := mesh.lightmap_unwrap(Transform3D(), TEXEL)
	map_size = mesh.lightmap_size_hint
	mapped = {}
	var out: Array = mesh.surface_get_arrays(0)
	mapped.v = out[Mesh.ARRAY_VERTEX]
	mapped.n = out[Mesh.ARRAY_NORMAL]
	mapped.uv = out[Mesh.ARRAY_TEX_UV]
	mapped.uv2 = out[Mesh.ARRAY_TEX_UV2]
	mapped.idx = out[Mesh.ARRAY_INDEX]
	var piece := PackedInt32Array()
	for c: Color in out[Mesh.ARRAY_COLOR]:
		piece.append(c.r8 | c.g8 << 8 | c.b8 << 16)
	mapped.piece = piece
	var beside := _slivers()
	note("%d triangles lit by their corners in the plane of a wall of the lightmap (%.2f m2)%s" % beside)
	note("lightmap: %s for %.0f m2 (%d triangles), %d pieces lit per vertex, unwrap %s" % [map_size, area_mapped, idx.size() / 3, loose.size(), error_string(error)])


const OVERLAP := 0.0005  # metres


# Two surfaces side by side let what is behind them show through, a pixel here and there, unless they have
# the very same corners. So the large triangles all go a little over their neighbours.
func _overlap() -> void:
	var faces := _faces()
	var held := _widen(mapped, ["uv", "uv2"], ["n", "piece"], 0.0, faces)
	for i: int in loose:
		var p: Dictionary = geo.parts[i]
		if p.door < 0 and p.idx.size() <= 360 and geo.materials[p.material].mode == "opaque":
			held += _widen(p, ["uv", "color"], ["n"], 0.02, faces)
	note("%d sides end inside a wall, against its face" % held)


# The large triangles that stand still, by half metre: [normal, distance, corner, side, side].
func _faces() -> Dictionary:
	var faces := {}
	var put := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var across := (c - a).cross(b - a)
		if across.length() < 0.02:
			return
		var face := [across.normalized(), across.normalized().dot(a), a, b - a, c - a]
		var box := AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.002)
		var last := Vector3i((box.end * 2.0).floor())
		var first := Vector3i((box.position * 2.0).floor())
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				for z in range(first.z, last.z + 1):
					faces.get_or_add(Vector3i(x, y, z), []).append(face)
	for k in range(0, mapped.idx.size() - 2, 3):
		if geo.parts[mapped.piece[mapped.idx[k]]].door < 0:
			put.call(mapped.v[mapped.idx[k]], mapped.v[mapped.idx[k + 1]], mapped.v[mapped.idx[k + 2]])
	for i: int in loose:
		var p: Dictionary = geo.parts[i]
		if p.door < 0 and geo.materials[p.material].mode == "opaque":
			for k in range(0, p.idx.size() - 2, 3):
				put.call(p.v[p.idx[k]], p.v[p.idx[k + 1]], p.v[p.idx[k + 2]])
	return faces


# What stops inside a wall, against its face, must not go over: it would come out as a thin black line.
static func _comes_out(a: Vector3, b: Vector3, out: Vector3, normal: Vector3, faces: Dictionary) -> bool:
	if a.distance_to(b) < 0.1:
		return false
	for along: float in [0.5, 0.1, 0.9]:
		var at := a.lerp(b, along)
		if _on_face(at + normal * 0.01, out, faces) and _on_face(at - normal * 0.01, out, faces):
			return true
	return false


static func _on_face(at: Vector3, out: Vector3, faces: Dictionary) -> bool:
	for face: Array in faces.get(Vector3i((at * 2.0).floor()), []):
		var normal: Vector3 = face[0]
		if normal.dot(out) < 0.5 or absf(normal.dot(at) - face[1]) > 0.001:
			continue
		var from: Vector3 = at - face[2]
		var across: Vector3 = face[3].cross(face[4])
		var y := from.cross(face[4]).dot(across) / across.length_squared()
		var z: float = face[3].cross(from).dot(across) / across.length_squared()
		if minf(y, z) > -0.001 and y + z < 1.001:
			return true
	return false


# The triangles of `a` larger than `least` get corners of their own, pushed out in their plane. What runs
# along them (`blend`) goes on running, and each corner keeps what is its own (`same`). Says how many
# sides were held back.
static func _widen(a: Dictionary, blend: Array, same: Array, least: float, faces: Dictionary) -> int:
	var held := 0
	for t in range(0, a.idx.size() - 2, 3):
		var old := [a.idx[t], a.idx[t + 1], a.idx[t + 2]]
		var c := [a.v[old[0]], a.v[old[1]], a.v[old[2]]]
		var u: Vector3 = c[1] - c[0]
		var w: Vector3 = c[2] - c[0]
		var across := u.cross(w)
		if across.length() < maxf(least * 2.0, 0.000001):
			continue
		var out := []  # for each side, the way out of the triangle
		for k in 3:
			out.append(((c[(k + 1) % 3] - c[k]) as Vector3).normalized().cross(across.normalized()))
		var push := [OVERLAP, OVERLAP, OVERLAP]
		for k in 3:
			if _comes_out(c[k], c[(k + 1) % 3], out[k], across.normalized(), faces):
				push[k] = -0.0001
				held += 1
		for k in 3:
			var one: Vector3 = out[k]
			var two: Vector3 = out[(k + 2) % 3]
			var first: float = push[k]
			var second: float = push[(k + 2) % 3]
			var lean := one.dot(two)
			var move := (one + two) * minf(first, second) / maxf(1.0 + lean, 0.01)
			if first != second and absf(lean) < 0.95:
				move = (one * (first - second * lean) + two * (second - first * lean)) / (1.0 - lean * lean)
			var at: Vector3 = c[k] + move.limit_length(4.0 * OVERLAP)
			var y: float = (at - c[0]).cross(w).dot(across) / across.length_squared()  # where it is between the corners
			var z: float = u.cross(at - c[0]).dot(across) / across.length_squared()
			a.idx[t + k] = a.v.size()
			a.v.append(at)
			for name: String in blend:
				a[name].append(a[name][old[0]] * (1.0 - y - z) + a[name][old[1]] * y + a[name][old[2]] * z)
			for name: String in same:
				a[name].append(a[name][old[k]])
	return held


# What is lit by its corners alone beside a wall of the lightmap, in the same plane, where a line may show:
# [how many triangles, their area, the parts that have the most].
func _slivers() -> Array:
	var spot := func(p: Vector3) -> Vector3i: return Vector3i((p * 500.0).round())
	var side := func(a: Vector3i, b: Vector3i) -> Array: return [a, b] if a < b else [b, a]
	var walls := {}  # side -> planes of the lightmap along it
	for p: Dictionary in geo.parts:
		if not p.mapped or p.door >= 0:
			continue
		for i in range(0, p.idx.size() - 2, 3):
			var c := [p.v[p.idx[i]], p.v[p.idx[i + 1]], p.v[p.idx[i + 2]]]
			var across: Vector3 = (c[2] - c[0]).cross(c[1] - c[0])
			if across.length() > 0.0001:
				for k in 3:
					walls.get_or_add(side.call(spot.call(c[k]), spot.call(c[(k + 1) % 3])), []).append([Plane(across.normalized(), c[0]), p.material])
	var many := 0
	var area := 0.0
	var parts := {}  # name -> area
	for i: int in loose:
		var p: Dictionary = geo.parts[i]
		if p.door >= 0 or geo.materials[p.material].mode != "opaque" or geo.materials[p.material].emit.get_luminance() > 0.2:
			continue
		for t in range(0, p.idx.size() - 2, 3):
			var c := [p.v[p.idx[t]], p.v[p.idx[t + 1]], p.v[p.idx[t + 2]]]
			var across: Vector3 = (c[2] - c[0]).cross(c[1] - c[0])
			var beside := func(k: int) -> bool:
				return walls.get(side.call(spot.call(c[k]), spot.call(c[(k + 1) % 3])), []).any(func(w: Array) -> bool:
					return w[1] == p.material and across.dot(w[0].normal) > across.length() * 0.9 and c.all(func(q: Vector3) -> bool: return absf(w[0].distance_to(q)) < 0.01))
			if range(3).any(beside):
				many += 1
				area += across.length() / 2.0
				parts[p.name] = parts.get(p.name, 0.0) + across.length() / 2.0
	var names := parts.keys()
	names.sort_custom(func(x: String, y: String) -> bool: return parts[x] > parts[y])
	return [many, area, "".join(names.slice(0, 3).map(func(x: String) -> String: return ", %s %.2f" % [x, parts[x]]))]


const BLENDER := ["C:/Program Files/Blender Foundation/Blender 5.1/blender.exe", "/Applications/Blender.app/Contents/MacOS/Blender", "blender"]

var map_light := PackedByteArray()  # RGBA8, square root of light / 4; alpha = the flickering lamps
var cell_light := PackedFloat32Array()  # per grid cell: 6 directions x RGB
const PROBE_AXES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]


# Cycles (Blender, in the background) computes the light: see light.py. False when it could not.
func _light() -> bool:
	if draft:
		map_light.resize(map_size.x * map_size.y * 4)
		map_light.fill(110)
		for i: int in loose:
			var colors := PackedColorArray()
			colors.resize(geo.parts[i].v.size())
			colors.fill(Color8(110, 110, 110, 0))
			geo.parts[i].color = colors
		cell_light.resize(grid.size() * 18)
		cell_light.fill(0.7)
		return true
	var dir := ProjectSettings.globalize_path("res://../build/nuit_light/%s" % level)
	DirAccess.make_dir_recursive_absolute(dir)
	var bin := FileAccess.open(dir + "/scene.bin", FileAccess.WRITE)
	var objects := []
	var put := func(name: String, v: PackedVector3Array, n: PackedVector3Array, uv2: PackedVector2Array, idx: PackedInt32Array, mats: PackedInt32Array) -> void:
		if idx.is_empty():
			return
		objects.append({"name": name, "vertices": v.size(), "triangles": idx.size() / 3, "uv2": not uv2.is_empty(), "offset": bin.get_position()})
		bin.store_buffer(v.to_byte_array())
		bin.store_buffer(n.to_byte_array())
		bin.store_buffer(uv2.to_byte_array())
		bin.store_buffer(idx.to_byte_array())
		bin.store_buffer(mats.to_byte_array())
	# Large surfaces: the level's, then those of the doors, which stop no light (they move). A shutter waits
	# rolled up in the dark: it is lit where it comes down.
	var lowered: PackedVector3Array = mapped.v.duplicate()
	for k in lowered.size():
		var door: int = geo.parts[mapped.piece[k]].door
		if door >= 0:
			lowered[k] += doors[door].slide
	for ghost in [false, true]:
		var idx := PackedInt32Array()
		var mats := PackedInt32Array()
		for k in range(0, mapped.idx.size() - 2, 3):
			var p: Dictionary = geo.parts[mapped.piece[mapped.idx[k]]]
			if (p.door >= 0) != ghost:
				continue
			idx.append_array([mapped.idx[k], mapped.idx[k + 1], mapped.idx[k + 2]])
			mats.append(p.material)
		put.call("map_ghost" if ghost else "map", lowered if ghost else mapped.v, mapped.n, mapped.uv2, idx, mats)
	for kind in ["vertex", "vertex_ghost", "hidden"]:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var idx := PackedInt32Array()
		var mats := PackedInt32Array()
		for i in geo.parts.size():
			var p: Dictionary = geo.parts[i]
			if kind == "hidden":
				if p.shown or not p.solid or p.name == "Unseen":
					continue
			elif p.mapped or not p.shown or (p.door >= 0 or geo.materials[p.material].mode != "opaque") != (kind == "vertex_ghost"):
				continue
			var base := v.size()
			if kind != "hidden":
				p.first = base
				p.ghost = kind == "vertex_ghost"
			var down: Vector3 = doors[p.door].slide if p.door >= 0 else Vector3.ZERO
			for q: Vector3 in p.v:
				v.append(q + down)
			n.append_array(p.n)
			var shade: PackedInt32Array = p.get("shade", p.idx) if kind == "hidden" else p.idx
			for k: int in shade:
				idx.append(base + k)
			for k in shade.size() / 3:
				mats.append(p.material)
		put.call(kind, v, n, PackedVector2Array(), idx, mats)
	# A tiny cube at chest height on every cell: what the light is there, in six directions.
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pi := PackedInt32Array()
	var pm := PackedInt32Array()
	for cell: Vector3 in grid.points:
		for axis: Vector3 in PROBE_AXES:
			var up := Vector3.UP if absf(axis.y) < 0.5 else Vector3.RIGHT
			var right := up.cross(axis)
			var c := cell + Vector3.UP * 1.1 + axis * 0.02
			var base := pv.size()
			for corner: Vector3 in [-right + up, right + up, right - up, -right - up]:
				pv.append(c + corner * 0.02)
				pn.append(axis)
			pi.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
			pm.append_array([0, 0])
	put.call("probe", pv, pn, PackedVector2Array(), pi, pm)
	bin.close()
	var mats := []
	for m: Dictionary in geo.materials:
		var mean := _mean(m.image) if m.image != null else Color.WHITE
		var glow: Color = Color.BLACK if m.get("blinks", false) else m.emit
		mats.append({"color": [mean.r * m.tint.r, mean.g * m.tint.g, mean.b * m.tint.b], "emit": [mean.r * glow.r * mean.a, mean.g * glow.g * mean.a, mean.b * glow.b * mean.a]})
	var list := lamps.map(func(l): return {"at": [l.at.x, l.at.y, l.at.z], "size": [l.size.x, l.size.y], "color": [l.color.r, l.color.g, l.color.b], "power": l.power, "flicker": l.flicker, "ball": l.get("ball", false)})
	var f := FileAccess.open(dir + "/scene.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"objects": objects, "materials": mats, "lamps": list, "size": [map_size.x, map_size.y], "samples": def.get("samples", 48), "sky": def.get("sky", [0, 0, 0]), "ambient": def.get("ambient", [0.055, 0.06, 0.075])}))
	f.close()
	var stamp := FileAccess.get_md5(dir + "/scene.bin") + FileAccess.get_md5(dir + "/scene.json") + FileAccess.get_md5("res://addons/nuit_bake/light.py")
	if FileAccess.file_exists(dir + "/done.txt") and FileAccess.get_file_as_string(dir + "/done.txt") == stamp:
		note("light: unchanged since the last bake")
		_read_light(dir)
		return true
	DirAccess.remove_absolute(dir + "/done.txt")
	var blender := ""
	for path: String in BLENDER:
		if FileAccess.file_exists(path) or not path.contains("/"):
			blender = path
			break
	var said := []
	var code := OS.execute(blender, ["--background", "--factory-startup", "--python-exit-code", "1", "--python", ProjectSettings.globalize_path("res://addons/nuit_bake/light.py"), "--", dir], said, true)
	if code != 0:
		push_error("%s: Blender could not compute the light (code %d)\n%s" % [level, code, "\n".join(said).right(3000)])
		return false
	for line in "\n".join(said).split("\n"):
		if line.begins_with("LIGHT"):
			note(line.strip_edges())
	f = FileAccess.open(dir + "/done.txt", FileAccess.WRITE)
	f.store_string(stamp)
	f.close()
	_read_light(dir)
	return true


# Large surfaces that stayed black where there is light: something is wrong with them.
func _find_dark() -> void:
	var spots := []  # [area, where, material]
	for k in range(0, mapped.idx.size() - 2, 3):
		var a: Vector3 = mapped.v[mapped.idx[k]]
		var b: Vector3 = mapped.v[mapped.idx[k + 1]]
		var c: Vector3 = mapped.v[mapped.idx[k + 2]]
		var area := (b - a).cross(c - a).length() / 2.0
		var p: Dictionary = geo.parts[mapped.piece[mapped.idx[k]]]
		if area < 0.1 or p.name == "Shell":
			continue
		if p.door >= 0:  # a shutter is seen once down
			var down: Vector3 = doors[p.door].slide
			a += down
			b += down
			c += down
		var most := 0
		for w: Vector3 in [Vector3(0.34, 0.33, 0.33), Vector3(0.7, 0.15, 0.15), Vector3(0.15, 0.7, 0.15), Vector3(0.15, 0.15, 0.7)]:
			var uv: Vector2 = mapped.uv2[mapped.idx[k]] * w.x + mapped.uv2[mapped.idx[k + 1]] * w.y + mapped.uv2[mapped.idx[k + 2]] * w.z
			var at := Vector2i(uv * Vector2(map_size)).clamp(Vector2i.ZERO, map_size - Vector2i.ONE)
			for i in 4:
				most = maxi(most, map_light[(at.x + at.y * map_size.x) * 4 + i])
		if most > 9:  # 0.005
			continue
		var normal := (c - a).cross(b - a).normalized()
		var middle := (a + b + c) / 3.0 + normal * 0.6
		var cell: int = grid.closest(middle - Vector3.UP * minf(1.1, maxf(0.0, middle.y - a.y + 1.1)))
		if cell < 0 or grid.points[cell].distance_to(middle) > 3.2:
			continue
		var there := 0.0
		for i in 18:
			there = maxf(there, cell_light[cell * 18 + i])
		if there > 0.06:
			spots.append([area, (a + b + c) / 3.0, "%s %s" % [p.name, geo.materials[p.material].name]])
	spots.sort_custom(func(x, y): return x[0] > y[0])
	var sum := 0.0
	for s: Array in spots:
		sum += s[0]
	note("dark: %.1f m2 without light in lit places, %d triangles" % [sum, spots.size()])
	for s: Array in spots.slice(0, 8):
		note("  dark %.2f m2 at %s  %s" % [s[0], (s[1] as Vector3).snappedf(0.1), s[2]])


func _read_light(dir: String) -> void:
	map_light = FileAccess.get_file_as_bytes(dir + "/map.bin")
	var per_vertex := {"vertex": FileAccess.get_file_as_bytes(dir + "/vertex.bin"), "vertex_ghost": FileAccess.get_file_as_bytes(dir + "/vertex_ghost.bin")}
	for p: Dictionary in geo.parts:
		if p.has("first"):
			var bytes: PackedByteArray = per_vertex["vertex_ghost" if p.ghost else "vertex"]
			var colors := PackedColorArray()
			for k in p.v.size():
				var at: int = (p.first + k) * 4
				colors.append(Color8(bytes[at], bytes[at + 1], bytes[at + 2], bytes[at + 3]))
			p.color = colors
	cell_light = FileAccess.get_file_as_bytes(dir + "/probe.bin").to_float32_array()


# Mean colour of a picture, in linear light (alpha: how much of it is drawn).
static func _mean(image: Image) -> Color:
	var small: Image = image.duplicate()
	small.convert(Image.FORMAT_RGBA8)
	small.resize(16, 16, Image.INTERPOLATE_LANCZOS)
	var sum := Color(0, 0, 0, 0)
	for y in 16:
		for x in 16:
			var c := small.get_pixel(x, y).srgb_to_linear()
			sum += Color(c.r, c.g, c.b, c.a) / 256.0
	return sum


# --- the scene ---

const OUT := "res://assets/baked/%s"
const SHADERS := {"opaque": "level", "two": "level_two", "cutout": "level_cut", "glass": "level_glass", "water": "level_water"}
const DENSITY := {"pc": 480.0, "mobile": 300.0}  # texels per metre worth keeping
const LARGEST := {"pc": 2048, "mobile": 1024}
const FEW := 1500  # a material with fewer triangles than this in the level is one draw, always shown
const EVERYWHERE := Vector2i(9999, 0)


# Phones have their own, where the torches cost almost nothing (see shaders/torch.gdshaderinc).
static func _shader(mode: String, platform: String) -> Shader:
	return load("res://shaders/%s%s.gdshader" % [SHADERS[mode], "_phone" if platform == "mobile" else ""])


func _save(platform: String) -> void:
	var scene := Node3D.new()
	scene.name = level.capitalize().replace(" ", "")
	scene.set_script(load("res://scripts/nuit/level.gd"))
	var light_image := Image.create_from_data(map_size.x, map_size.y, false, Image.FORMAT_RGBA8, map_light)
	var light_texture := ImageTexture.create_from_image(light_image)
	var add := func(parent: Node, child: Node, name: String) -> void:
		child.name = name
		parent.add_child(child)
		child.owner = scene

	# Every triangle to draw: [part, index of its first corner in the arrays, arrays]. The props are
	# lighter still on a phone.
	var strips := []  # {part, on_map, v, n, uv, uv2, color, idx}
	var map_strips := {}
	for k in range(0, mapped.idx.size() - 2, 3):
		var i: int = mapped.piece[mapped.idx[k]]
		if not map_strips.has(i):
			map_strips[i] = {"part": geo.parts[i], "on_map": true, "v": mapped.v, "n": mapped.n, "uv": mapped.uv, "extra": mapped.uv2, "idx": PackedInt32Array()}
			strips.append(map_strips[i])
		map_strips[i].idx.append_array([mapped.idx[k], mapped.idx[k + 1], mapped.idx[k + 2]])
	for i: int in loose:
		var p: Dictionary = geo.parts[i]
		var idx: PackedInt32Array = p.idx
		if platform == "mobile" and idx.size() > 360 and p.door < 0:
			idx = lighter(p, p.get("keep", KEEP * 2.0))
		strips.append({"part": p, "on_map": false, "v": p.v, "n": p.n, "uv": p.uv, "extra": p.color, "idx": idx})
	var sheets := _sheets(strips, platform)

	# Triangles by place (a chunk or a door), then by material.
	var meshes := {}  # chunk Vector2i or door int -> {key: {v, n, uv, extra, idx}}
	var load_of := {}  # what is drawn at once -> its triangles in the level
	for s: Dictionary in strips:
		var m: Dictionary = geo.materials[s.part.material]
		var two: bool = (s.part.get("two_sided", false) or m.two_sided) and not s.part.get("one_sided", false)
		s.key = [sheets[s.part.material].name if sheets.has(s.part.material) else s.part.material, s.on_map, two and m.mode == "opaque"]
		if m.has("gloss") and m.image != null and not s.on_map:  # one for all the colours of a picture
			s.key = [[m.image, m.gloss], false, false]
		load_of[s.key] = load_of.get(s.key, 0) + s.idx.size() / 3
	var density := {}  # Image -> [texture area, world area]
	for s: Dictionary in strips:
		var p: Dictionary = s.part
		var place: Variant = p.door if p.door >= 0 else (EVERYWHERE if load_of[s.key] < FEW else chunk_of(p))
		var g: Dictionary = meshes.get_or_add(place, {}).get_or_add(s.key, {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "extra": PackedVector2Array() if s.on_map else PackedColorArray(), "paint": PackedVector2Array(), "idx": PackedInt32Array()})
		var painted: bool = s.key[0] is Array
		var tint: Color = geo.materials[p.material].tint
		var on: Dictionary = sheets.get(p.material, {})
		var shine: Color = geo.materials[p.material].emit
		var plain: bool = geo.materials[p.material].image == null  # one colour: the middle of its spot on the sheet
		var remap := {}
		var d: Array = density.get_or_add(geo.materials[p.material].image, [0.0, 0.0])
		for k in range(0, s.idx.size() - 2, 3):
			var a: int = s.idx[k]
			var b: int = s.idx[k + 1]
			var c: int = s.idx[k + 2]
			d[0] += absf((s.uv[b] - s.uv[a]).cross(s.uv[c] - s.uv[a])) / 2.0
			d[1] += (s.v[b] - s.v[a]).cross(s.v[c] - s.v[a]).length() / 2.0
			var shift := Vector2.ZERO
			if not on.is_empty():
				shift = (s.uv[a] as Vector2).min(s.uv[b]).min(s.uv[c]).floor()
			for old: int in [a, b, c]:
				var id: Variant = old if shift == Vector2.ZERO else [old, shift]
				if not remap.has(id):
					remap[id] = g.v.size()
					g.v.append(s.v[old])
					g.n.append(s.n[old])
					g.uv.append(s.uv[old] if on.is_empty() else Atlas.place(Vector2.ONE * 0.5 if plain else s.uv[old] - shift, on.box, on.rect, SHEET))
					if geo.materials[p.material].get("blinks", false):  # a tired lamp: its own light goes with the others'
						g.extra.append(Color(0, 0, 0, sqrt(minf(1.0, shine.get_luminance() / 4.0))))
					elif s.on_map or (on.is_empty() and not painted) or shine == Color.BLACK:
						g.extra.append(s.extra[old])
					else:  # what shines by itself: more light in its vertices
						var l: Color = s.extra[old]
						g.extra.append(Color(sqrt(minf(1.0, l.r * l.r + shine.r / 4.0)), sqrt(minf(1.0, l.g * l.g + shine.g / 4.0)), sqrt(minf(1.0, l.b * l.b + shine.b / 4.0)), l.a))
					if painted:
						g.paint.append(Vector2(floorf(tint.r * 255.0) + 0.25 + tint.g / 2.0, tint.b))
				g.idx.append(remap[id])

	var materials := {}
	var weight := 0
	var textures := {}
	var picture_of := func(image: Image, alpha: bool) -> ImageTexture:
		var of := [image, alpha]
		if not textures.has(of):
			var d: Array = density[image]
			textures[of] = _texture(image, platform, alpha, sqrt(d[0] / maxf(d[1], 0.0001)))
		return textures[of]
	var material_of := func(key: Array) -> ShaderMaterial:
		if materials.has(key):
			return materials[key]
		var out := ShaderMaterial.new()
		if key[0] is String:  # a sheet: "opaque 0", "cutout 1"...
			var mode: String = key[0].get_slice(" ", 0)
			out.shader = _shader("two" if mode == "opaque" and key[2] else mode, platform)
			out.set_shader_parameter("picture", _sheet_textures[key[0]])
		elif key[0] is Array:  # paint and glass
			out.shader = _shader("opaque", platform)
			out.set_shader_parameter("picture", picture_of.call(key[0][0], false))
			out.set_shader_parameter("gloss", key[0][1])
			out.set_shader_parameter("painted", true)
		else:
			var m: Dictionary = geo.materials[key[0]]
			out.shader = _shader("two" if m.mode == "opaque" and key[2] else m.mode, platform)
			out.set_shader_parameter("tint", m.tint)
			if m.emit != Color.BLACK and not m.get("blinks", false):
				out.set_shader_parameter("shine", Vector3(m.emit.r, m.emit.g, m.emit.b))
			if m.has("gloss"):
				out.set_shader_parameter("gloss", m.gloss)
			if m.image != null:
				out.set_shader_parameter("picture", picture_of.call(m.image, m.mode != "opaque"))
		if key[1]:
			out.set_shader_parameter("mapped", true)
			out.set_shader_parameter("light_map", light_texture)
		materials[key] = out
		return out
	var mesh_of := func(place: Variant, origin: Vector3) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for key: Array in meshes[place]:
			var g: Dictionary = meshes[place][key]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis(), -origin) * (g.v as PackedVector3Array)
			arrays[Mesh.ARRAY_NORMAL] = g.n
			arrays[Mesh.ARRAY_TEX_UV] = g.uv
			arrays[Mesh.ARRAY_TEX_UV2 if key[1] else Mesh.ARRAY_COLOR] = g.extra
			if not g.paint.is_empty():
				arrays[Mesh.ARRAY_TEX_UV2] = g.paint
			arrays[Mesh.ARRAY_INDEX] = g.idx
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, material_of.call(key))
		return mesh

	var index_of := {}
	for i in chunks.size():
		index_of[chunks[i]] = i
	var surfaces := 0
	var triangles := 0
	for place in meshes:
		if place is int:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh_of.call(place, Vector3.ZERO)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if place != EVERYWHERE:
			mi.set_meta("chunk", index_of[place])
		add.call(scene, mi, "Chunk_%d_%d" % [place.x, place.y] if place != EVERYWHERE else "Everywhere")
		surfaces += mi.mesh.get_surface_count()
		for s in mi.mesh.get_surface_count():
			triangles += mi.mesh.surface_get_array_index_len(s) / 3

	var decor := StaticBody3D.new()
	decor.collision_layer = DECOR
	decor.collision_mask = 0
	add.call(scene, decor, "Decor")
	var faces := {}
	for p: Dictionary in geo.parts:
		if p.solid and p.door < 0:
			var c := chunk_of(p)
			if not faces.has(c):
				faces[c] = PackedVector3Array()
			var list := PackedVector3Array()
			list.resize(p.solid_idx.size())
			for k in p.solid_idx.size():
				list[k] = p.v[p.solid_idx[k]]
			faces[c].append_array(list)
	for c in faces:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces[c])
		var col := CollisionShape3D.new()
		col.shape = shape
		add.call(decor, col, "Shape_%d_%d" % [c.x, c.y])
	var guard := StaticBody3D.new()
	guard.collision_layer = Seal.FENCE
	guard.collision_mask = 0
	add.call(scene, guard, "Fences")
	var boxes := {}
	for fence: CollisionShape3D in fences.get_children():
		var size: Vector3 = (fence.shape as BoxShape3D).size
		if not boxes.has(size):
			boxes[size] = BoxShape3D.new()
			boxes[size].size = size
		var col := CollisionShape3D.new()
		col.shape = boxes[size]
		col.transform = fence.transform
		add.call(guard, col, "Fence%d" % guard.get_child_count())

	var door_data := []
	for i in doors.size():
		var door: Dictionary = doors[i].duplicate()
		door_data.append(door)
		if door.kind == "shut":
			continue
		var home: Vector3 = door.hinge if door.kind == "swing" else door.box.get_center()
		var node := Node3D.new()
		node.position = home
		door.home = home
		if door.kind == "slide":  # `box` is where the shutter is once shut
			door.box = AABB(door.box.position + door.slide, door.box.size)
		add.call(scene, node, "Door%d" % i)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh_of.call(i, home)
		add.call(node, mi, "Leaf")
		var solid := StaticBody3D.new()
		solid.collision_layer = DECOR
		solid.collision_mask = 0
		add.call(node, solid, "Body")
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (doors[i].box.size as Vector3).max(Vector3.ONE * 0.08)
		col.shape = box
		col.position = doors[i].box.get_center() - home
		add.call(solid, col, "Shape")

	var zone_lists := {}
	for zone in zones:
		zone_lists[zone] = PackedInt32Array(zones[zone].keys())
	scene.data = {"points": grid.points, "links": grid.links(), "start": grid.start, "zones": zone_lists, "doors": door_data, "light": cell_light,
		"lamps": lamps.map(func(l): return l.at), "bright": def.get("bright", false)}
	var packed := PackedScene.new()
	packed.pack(scene)
	var dir := OUT % ("draft" if draft else platform)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := "%s/%s.scn" % [dir, level]
	var error := ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	scene.free()
	for m in textures.values() + _sheet_textures.values():
		weight += m.get_image().get_data_size()
	note("%s: %s, %.1f MB on disk, %d draws, %d triangles, %d textures and %d sheets %.0f MB" % [platform, error_string(error), FileAccess.get_file_as_bytes(path).size() / 1048576.0, surfaces, triangles, textures.size(), _sheet_textures.size(), weight / 1048576.0])


const SHEET := Vector2i(2048, 2048)
const SHARE := {"pc": 1024, "mobile": 640}  # texels: larger pictures keep their own texture

var _sheet_textures := {}  # "opaque 0" -> ImageTexture


# The pictures that hardly repeat go together on sheets: material -> {name, box, rect}.
func _sheets(strips: Array, platform: String) -> Dictionary:
	var used := {}
	for s: Dictionary in strips:
		var m: Dictionary = geo.materials[s.part.material]
		if m.mode in ["glass", "water"] or m.has("gloss") or (s.on_map and m.emit != Color.BLACK):
			used[s.part.material] = null
			continue
		if used.has(s.part.material) and used[s.part.material] == null:
			continue
		var u: Dictionary = used.get_or_add(s.part.material, {"low": Vector2.INF, "high": -Vector2.INF, "uv": 0.0, "area": 0.0})
		for k in range(0, s.idx.size() - 2, 3):
			var a: Vector2 = s.uv[s.idx[k]]
			var b: Vector2 = s.uv[s.idx[k + 1]]
			var c: Vector2 = s.uv[s.idx[k + 2]]
			var low := a.min(b).min(c)
			var shift := low.floor()
			u.low = (u.low as Vector2).min(low - shift)
			u.high = (u.high as Vector2).max(a.max(b).max(c) - shift)
			u.uv += absf((b - a).cross(c - a)) / 2.0
			u.area += (s.v[s.idx[k + 1]] - s.v[s.idx[k]]).cross(s.v[s.idx[k + 2]] - s.v[s.idx[k]]).length() / 2.0
	var out := {}
	var by_mode := {"opaque": [], "cutout": []}
	var white := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	for i: int in used:
		if used[i] == null:
			continue
		var m: Dictionary = geo.materials[i]
		var u: Dictionary = used[i]
		var image: Image = m.image if m.image != null else white
		var full := Vector2(image.get_size())
		if m.image == null:
			u.low = Vector2.ONE * 0.25
			u.high = Vector2.ONE * 0.75
		var box := Atlas.whole(image, Rect2(u.low, u.high - u.low))
		var texels: float = sqrt(u.uv * full.x * full.y / maxf(u.area, 0.0001))
		var ratio := minf(1.0, DENSITY[platform] * 1.2 / maxf(texels, 1.0)) if m.image != null else 1.0
		var size := Vector2i((box.size * full * ratio).ceil()).max(Vector2i(8, 8))
		if maxi(size.x, size.y) > SHARE[platform]:
			continue
		out[i] = {"box": box, "size": size, "image": image}
		by_mode[m.mode].append(i)
	_sheet_textures = {}
	for mode: String in by_mode:
		var spots := Atlas.pack(by_mode[mode].map(func(i): return out[i].size), SHEET)
		var pages := {}
		for k in spots.size():
			var i: int = by_mode[mode][k]
			var page: int = spots[k].page
			if not pages.has(page):
				pages[page] = Image.create(SHEET.x, SHEET.y, false, Image.FORMAT_RGBA8)
				pages[page].fill(Color(0.3, 0.3, 0.3))
			var image: Image = out[i].image
			if image.get_format() != Image.FORMAT_RGBA8:
				image = image.duplicate()
				image.convert(Image.FORMAT_RGBA8)
			if image.has_mipmaps():
				image = image.duplicate()
				image.clear_mipmaps()
			Atlas.draw(pages[page], image, out[i].box, spots[k].rect, geo.materials[i].tint)
			out[i].name = "%s %d" % [mode, page]
			out[i].rect = spots[k].rect
		for page in pages:
			_sheet_textures["%s %d" % [mode, page]] = Geo.squeeze(pages[page], platform, mode == "cutout")
	return out


# A picture ready for the graphics chip: no larger than it is seen, with mipmaps, compressed.
func _texture(source: Image, platform: String, alpha: bool, repeats: float) -> ImageTexture:
	var image: Image = source.duplicate()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8 if alpha else Image.FORMAT_RGB8)
	var w := nearest_po2(image.get_width())
	var h := nearest_po2(image.get_height())
	while maxi(w, h) > LARGEST[platform]:
		w /= 2
		h /= 2
	while maxi(w, h) > 128 and repeats * sqrt(float(w) * h) > DENSITY[platform] * 1.4:
		w /= 2
		h /= 2
	image.resize(maxi(w, 4), maxi(h, 4), Image.INTERPOLATE_LANCZOS)
	return Geo.squeeze(image, platform, alpha)
