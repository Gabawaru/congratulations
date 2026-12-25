extends "res://tests/nuit_case.gd"
# The doors of Nuit Blanche: they open, they shut, nothing hangs in their way, and no hunter ever opens
# a shut one. It goes round by an open way or bangs on the door, then gives up and leaves.

const STEP := 1.0 / 60.0


# A door that opens with floor on both sides less than 2 m away: [door, a spot on each side]. `apart`: whether
# shutting it (and every other one) must keep its two sides from each other.
func _door_with_floor(game: Node3D, kind := "swing", apart := true) -> Array:
	var level: Node3D = game.map
	var open: Array = level.open_doors()
	game._set_doors([])
	var out := []
	for i in level.doors.size():
		if level.doors[i].node == null or level.doors[i].kind != kind:
			continue
		var at: Vector3 = level.door_at(i)
		var wide: bool = level.doors[i].box.size.x > level.doors[i].box.size.z
		var sides := [Vector3.INF, Vector3.INF]
		for p: Vector3 in game.grid.points:
			var across: float = p.z - at.z if wide else p.x - at.x
			var along: float = p.x - at.x if wide else p.z - at.z
			if absf(along) < 0.4 and absf(across) > 0.7 and absf(across) < 1.9 and absf(p.y - level.doors[i].box.position.y) < 0.6:
				sides[0 if across > 0.0 else 1] = p
		if sides[0] != Vector3.INF and sides[1] != Vector3.INF and (not apart or level.part_at(sides[0]) != level.part_at(sides[1])):
			out = [i] + sides
			break
	game._set_doors(open)
	return out


func _hunt(h: Dictionary, from: Vector3, prey: Vector3) -> void:
	h.merge({"stun": 0.0, "flee": 0.0, "pos": from, "hunt": 3.0, "seen": prey, "door": -1, "wait": 0.0, "think": 0.0, "target": 0,
		"look": 0.0, "path": [], "tired": 0.0, "shut_in": 0.0}, true)


# E opens a door and shuts it, not on someone; shut, it hides what is behind.
func test_a_door_opens_and_shuts() -> String:
	var game := await _night()
	if game == null:
		return "night never started"
	var problems: Array = []
	var level: Node3D = game.map
	var found := _door_with_floor(game)
	if found.is_empty():
		await _stop(game)
		return "no door with floor on both sides"
	var door: int = found[0]
	var here: Vector3 = found[1]
	var there: Vector3 = found[2]
	level.set_door(door, false, true)
	await _frames(2)
	var doorway: Vector3 = level.door_at(door)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var player: CharacterBody3D = game.player
	player.global_position = here
	player.look_at(Vector3(doorway.x, here.y, doorway.z))
	var act: Dictionary = game._interaction()
	if act.get("kind") != "door" or act.get("text") != "E : ouvrir la porte":
		problems.append("facing a shut door, E should open it (%s)" % act)
	if game._sees(space, here + Vector3.UP * 1.5, there + Vector3.UP * 1.5):
		problems.append("a shut door should hide what is behind")
	game._use()
	await _frames(50)
	if not level.doors[door].open or not game._sees(space, here + Vector3.UP * 1.5, there + Vector3.UP * 1.5):
		problems.append("E should open the door")
	player.global_position = Vector3(doorway.x, here.y, doorway.z)
	game._req("door", [door, false])
	if not level.doors[door].open:
		problems.append("a door should not shut on someone")
	player.global_position = here
	game._req("door", [door, false])
	await _frames(50)
	if level.doors[door].open:
		problems.append("E should shut it again")
	await _stop(game)
	return "; ".join(problems)


# What was asked for: once a door is shut, the hunter that was after the player stays on its side, at every
# difficulty. It bangs on the door, longer when it is harder, then it goes away.
func test_no_hunter_opens_a_shut_door() -> String:
	var game := await _night()
	if game == null:
		return "night never started"
	var problems: Array = []
	var level: Node3D = game.map
	var found := _door_with_floor(game)
	if found.is_empty():
		await _stop(game)
		return "no door that keeps its two sides apart"
	var door: int = found[0]
	var h: Dictionary = game.hunters[0]
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var held := []
	for hard in game.Model.DIFFICULTIES.size():
		game.difficulty = hard
		game._set_doors([])
		game._calm = 0.0
		game.player.global_position = found[1]
		_hunt(h, found[2], found[1])
		h.shut_in = -1000.0  # how one shut in gets out is another test
		var mine: int = level.part_at(found[2])
		var banged := 0.0
		var left := false
		for i in 60 * 60:
			game._hunter(h, STEP, 5.0, space)
			if h.door >= 0:
				banged += STEP
			elif banged > 0.0 and h.pos.distance_to(found[2]) > 2.5:
				left = true
			if not level.open_doors().is_empty():
				problems.append("%d: the hunter opened a door after %.1f s" % [hard, i * STEP])
				break
			if level.part_at(h.pos) != mine:
				problems.append("%d: the hunter went through a shut door" % hard)
				break
			if game.downed.size() > 0 or game.phase != "night":
				problems.append("%d: the hunter caught someone behind a shut door" % hard)
				break
		held.append(banged)
		if not left and level.cells_in(mine).size() > 60:
			problems.append("%d: the hunter never gave up and left" % hard)
	if held.any(func(s): return s <= 0.5):
		problems.append("each should bang on the door for a while (%s s)" % [held])
	h.stun = 1000.0
	await _stop(game)
	return "; ".join(problems)


# A door shut in one of two ways does not make the hunters stupid: they take the other one.
func test_hunters_go_round_a_shut_door() -> String:
	var game := await _night()
	if game == null:
		return "night never started"
	var problems: Array = []
	var level: Node3D = game.map
	var all: Array = range(level.doors.size())
	var tried := 0
	var h: Dictionary = game.hunters[0]
	for i in level.doors.size():
		if level.doors[i].node == null:
			continue
		game._set_doors(all.filter(func(d): return d != i))
		var found := [Vector3.INF, Vector3.INF]
		for p: Vector3 in game.grid.points:
			if game._flat(p, level.door_at(i)) < 1.9 and game._flat(p, level.door_at(i)) > 0.8 and absf(p.y - level.doors[i].box.position.y) < 0.6 \
					and not level.in_doorway(i, p):
				found[0 if game._side(i, p) > 0.0 else 1] = p
		if found[0] == Vector3.INF or found[1] == Vector3.INF or level.part_at(found[0]) != level.part_at(found[1]):
			continue
		if level.way(found[0], found[1]).size() < 8:
			continue
		tried += 1
		_hunt(h, found[0], found[1])
		h.hunt = 1000.0
		game._calm = 1000.0
		game.player.global_position = game.elevator
		game._grace[1] = 1000.0
		var there := false
		for k in 60 * 40:
			game._hunter(h, STEP, 5.0, game.get_world_3d().direct_space_state)
			if h.pos.distance_to(found[1]) < 0.8:
				there = true
				break
		if not there:
			problems.append("door %d shut: the hunter does not come round by the open way" % i)
		if level.doors[i].open:
			problems.append("door %d: the hunter opened it" % i)
		if tried >= 2:
			break
	if tried == 0:
		problems.append("no door with a way round to try")
	h.stun = 1000.0
	await _stop(game)
	return "; ".join(problems)


# Someone right behind a shut door is not caught through it; a hunter in the doorway is pushed back by the
# door that shuts on it, to the other side of who shuts it.
func test_a_door_shut_on_a_hunter_pushes_it_back() -> String:
	var game := await _night()
	if game == null:
		return "night never started"
	var problems: Array = []
	var level: Node3D = game.map
	var found := _door_with_floor(game)
	if found.is_empty():
		await _stop(game)
		return "no door that keeps its two sides apart"
	var door: int = found[0]
	var h: Dictionary = game.hunters[0]
	level.set_door(door, true, true)
	await _frames(2)
	game.player.global_position = found[1]
	_hunt(h, level.door_at(door), found[1])
	h.pos.y = found[1].y
	h.stun = 1000.0
	game._req("door", [door, false])
	if level.doors[door].open:
		problems.append("a hunter in the doorway should not keep the door open")
	if level.in_doorway(door, h.pos) or game._side(door, h.pos) == game._side(door, found[1]):
		problems.append("the hunter should be pushed to the other side")
	await _frames(3)
	var thin: Vector3 = (found[1] - level.door_at(door)) * Vector3(1, 0, 1)
	game.player.global_position = Vector3(level.door_at(door).x, found[1].y, level.door_at(door).z) + thin.normalized() * 0.4
	h.pos = Vector3(level.door_at(door).x, found[1].y, level.door_at(door).z) - thin.normalized() * 0.4
	h.flee = 0.0
	game._grace.clear()
	game._catch(h, game.get_world_3d().direct_space_state)
	if not game.downed.is_empty() or game.phase != "night":
		problems.append("nobody is caught through a shut door")
	await _stop(game)
	return "; ".join(problems)


# The girl opens a shut door in her way and shuts it behind her; one the player left open stays open; and
# she does not open to a hunter.
func test_the_girl_shuts_the_doors_behind_her() -> String:
	var game := await _night()
	if game == null:
		return "night never started"
	var problems: Array = []
	var level: Node3D = game.map
	var found := _door_with_floor(game)
	if found.is_empty():
		await _stop(game)
		return "no door that keeps its two sides apart"
	var door: int = found[0]
	var far: Vector3 = found[1]
	for id in level.cells_in(level.part_at(found[1])):  # a few metres further than the door
		var p: Vector3 = game.grid.points[id]
		if p.distance_to(found[1]) < 6.0 and p.distance_to(level.door_at(door)) > far.distance_to(level.door_at(door)):
			far = p
	for left_open in [false, true]:
		game._set_doors([door] if left_open else [])
		game.player.global_position = far
		game.girl.merge({"following": 1, "pos": found[2], "path": [], "think": 0.0, "moving": false, "opened": {}, "waits": false}, true)
		var opened := false
		for i in 60 * 12:
			game._girl_step(STEP)
			opened = opened or level.doors[door].open
		if not opened or game.girl.pos.distance_to(far) > 3.5:
			problems.append("she should come through the door (%.1f m away)" % game.girl.pos.distance_to(far))
		if level.doors[door].open != left_open:
			problems.append("she should %s" % ("leave open what the player left open" if left_open else "shut the door behind her"))
	game._set_doors([])
	game.girl.merge({"following": 1, "pos": found[2], "path": [], "think": 0.0, "moving": false, "opened": {}}, true)
	game.hunters[0].merge({"pos": found[1], "stun": 0.0, "wait": 1000.0}, true)
	game._calm = 1000.0
	for i in 60 * 4:
		game._girl_step(STEP)
	if level.doors[door].open:
		problems.append("she should not open a door with a hunter right behind it")
	game.hunters[0].stun = 1000.0
	await _stop(game)
	return "; ".join(problems)


# A hunter shut in away from everyone does not wait there for the whole night: it comes back elsewhere, far from
# the players and where none can see it. The one the player hides from stays out of their room.
func test_a_hunter_shut_in_gets_out() -> String:
	var game := await _night()
	if game == null:
		return "night never started"
	var problems: Array = []
	var level: Node3D = game.map
	game._set_doors([])
	var parts: Array = level.parts()
	var small: int = parts.back()
	for part: int in parts:
		if part != parts[0] and level.cells_in(part).size() > 8:
			small = part
	game.player.global_position = game.grid.points[level.cells_in(parts[0])[0]]
	var h: Dictionary = game.hunters[0]
	_hunt(h, game.grid.points[level.cells_in(small)[0]], Vector3.ZERO)
	h.hunt = 0.0
	game._calm = 0.0
	game.difficulty = 3
	game._grace[1] = 1000.0
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var out := -1.0
	for i in 60 * 45:
		game._hunter(h, STEP, 5.0, space)
		if level.part_at(h.pos) != small:
			out = i * STEP
			break
	if out < 25.0:
		problems.append("shut in, it should be out after about 30 s in Hardcore (%.0f)" % out)
	elif level.part_at(h.pos) != parts[0] or h.pos.distance_to(game.player.global_position) < game.SAFE_DISTANCE - 2.0:
		problems.append("it should come back in the widest part, far from the player")
	if not level.open_doors().is_empty():
		problems.append("it should not open a door")
	# the player shut in a small room: nobody comes in
	game.player.global_position = game.grid.points[level.cells_in(small)[0]]
	game.difficulty = 3
	for i in 60 * 45:
		game._hunter(h, STEP, 5.0, space)
		if level.part_at(h.pos) == small:
			problems.append("a hunter got into the room the player shut themselves in")
			break
	h.stun = 1000.0
	await _stop(game)
	return "; ".join(problems)


# Everywhere: the doors stand as the host says, no hunter starts behind a shut one, the lost girl has room around
# her, and every door that opens lets a body through.
func test_the_doors_of_every_level() -> String:
	var problems: Array = []
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var seen := {}
	for i in game.Model.FLOORS.size():
		var name: String = game.Model.FLOORS[i].level
		if seen.has(name):
			continue
		seen[name] = true
		game.model.state.deepest = i
		game._req("start", [i])
		if not await _until(game, func(): return game.phase == "night" and game._arrived, 900):
			problems.append("%s never opened" % name)
			break
		var level: Node3D = game.map
		var swing: Array = range(level.doors.size()).filter(func(d): return level.doors[d].node != null and level.doors[d].kind == "swing")
		var open: Array = swing.filter(func(d): return level.doors[d].open)
		if open.size() == swing.size() or (swing.size() > 5 and open.is_empty()):
			problems.append("%s: some doors should start open and some shut (%d of %d)" % [name, open.size(), swing.size()])
		var layout: Dictionary = game._make_layout()
		for h: Array in layout.hunters:
			if level.part_at(h[1]) != level.parts()[0]:
				problems.append("%s: a hunter starts behind a shut door" % name)
		if not level.fits(layout.girl_pos, 0.5, 1.9):
			problems.append("%s: the lost girl stands in something at %s" % [name, layout.girl_pos])
		problems.append_array(await _doors_in_the_way(game, name))
		game._set_doors([])
		var rooms: int = level.parts().filter(func(p): return level.cells_in(p).size() > 10).size()
		if rooms < 3:
			problems.append("%s: with its doors shut it should have rooms to hide in (%d parts)" % [name, rooms])
		game._finish_night(false, false)
		await _until(game, func(): return game._arrived and game.phase == "hub")
	await _stop(game)
	return "; ".join(problems)


# Through each open door, the body of a player on seven lines across the doorway.
func _doors_in_the_way(game: Node3D, name: String) -> Array:
	var out: Array = []
	var level: Node3D = game.map
	game._set_doors(range(level.doors.size()))
	await _frames(2)
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.13
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for i in level.doors.size():
		if level.doors[i].node == null:
			continue
		var box: AABB = level.doors[i].box
		var wide := Vector3.RIGHT if box.size.x > box.size.z else Vector3.BACK
		var thin := Vector3.BACK if wide == Vector3.RIGHT else Vector3.RIGHT
		var edge := box.size.dot(wide) / 2.0 - 0.34
		var free := 0
		for k in 7:
			q.transform.origin = Vector3(box.get_center().x, box.position.y + 0.44 + body.height / 2.0, box.get_center().z) + wide * lerpf(-edge, edge, k / 6.0)
			var passes := true
			for way in [1.0, -1.0]:
				q.motion = Vector3.ZERO
				passes = passes and space.intersect_shape(q, 1).is_empty()
				q.motion = thin * way * 0.95
				passes = passes and space.cast_motion(q)[0] > 0.99
			free += 1 if passes else 0
		if free < 6:
			out.append("%s: door %d at %s lets a body through on %d lines of 7" % [name, i, box.get_center().snappedf(0.1), free])
	return out
