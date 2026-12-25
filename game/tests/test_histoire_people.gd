extends "res://tests/story_case.gd"
# Who is where in the town: the rooms are not empty while people crowd at their doors, and the Underground has its
# customers at night.

const People := preload("res://scripts/histoire/people.gd")
const Club := preload("res://scripts/histoire/club.gd")


func _inside(game: Node3D, room: String) -> Array:
	var r: Rect2 = game.town.data.rooms[room][0]
	return game.people.walkers.filter(func(w: Dictionary) -> bool: return not w.gone and r.has_point(w.at))


func test_the_rooms_are_not_empty() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	_calm(game)
	var out := ""
	for place: Array in [["cafe", 13.0, 5], ["casino", 21.0, 8], ["arcade", 21.0, 5], ["airport", 21.0, 6], ["pizzeria", 21.0, 4]]:
		game.model.state.minute = place[1] * 60.0
		game.place_player(Places.at(place[0]), 0.0)
		if not await _wait(func() -> bool: return _inside(game, place[0]).size() >= place[2], 6.0):
			out += "%s: %d inside; " % [place[0], _inside(game, place[0]).size()]
		var seen := {}
		for w: Dictionary in _inside(game, place[0]):
			if w.do == People.SIT:
				var seat: Array = game.people.days[w.who].seat
				if seat.is_empty() or w.at.distance_to(Vector2(seat[1], seat[2])) > 0.7:
					out += "somebody sits on nothing; "
				elif seen.has(seat[0]):
					out += "two on one chair; "
				else:
					seen[seat[0]] = true
	await _close(game)
	return out


# Where they stand must be a place one can walk to (chairs apart), and nobody is given the place of another.
func test_the_places_inside_are_free() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	var out := ""
	var all: Array[Vector2] = []
	for place: String in People.INSIDE:
		for p: Array in People.INSIDE[place]:
			var at := Vector2(p[0], p[1])
			var room: Rect2 = game.town.data.rooms[place.trim_suffix("*").trim_suffix("_hall")][0]
			if not room.has_point(at):
				out += "%s %s is outside; " % [place, at]
			var free := Roads.near_free(at, 2)
			if free == Roads.NONE or (Vector2(free) + Vector2(0.5, 0.5)).distance_to(at) > (1.8 if p[3] == People.SIT else 1.2):
				out += "%s %s cannot be reached; " % [place, at]
			if all.any(func(q: Vector2) -> bool: return q.distance_to(at) < 0.65):
				out += "%s %s is somebody else's; " % [place, at]
			all.append(at)
	await _close(game)
	return out


# From the top of a wardrobe, a jump would go over the walls: the ceilings stop the body of a player.
func test_nobody_leaves_a_room_over_its_walls() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	await _wait(func() -> bool: return false, 0.1)
	var body := CapsuleShape3D.new()
	body.radius = game.player.body_radius
	body.height = 1.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = game.player.collision_mask
	var out := ""
	for room: String in game.town.data.rooms:
		var r: Array = game.town.data.rooms[room]
		var i: Rect2 = r[0].grow(-0.31)
		for k in 25:
			var at := i.position + i.size * Vector2(k % 5, k / 5) / 4.0
			q.transform.origin = Vector3(at.x, r[2] + r[1] - 0.35, at.y)  # its head twenty centimetres through
			if game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				out += "%s is open above %s; " % [room, at.snappedf(0.1)]
				break
	await _close(game)
	return out


# A passer-by the camera goes through is not drawn, and is there again once they are out of its way.
func test_nobody_is_drawn_around_the_camera() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	_calm(game)
	game.place_player(Places.at("beach"), 0.0)
	if not game.player.third_person:
		game.player.toggle_view()
	var near := func() -> Array: return game.people.walkers.filter(func(w: Dictionary) -> bool: return w.node != null and w.node.visible)
	if not await _wait(func() -> bool: return near.call().size() > 0, 6.0):
		await _close(game)
		return "nobody on the beach"
	var w: Dictionary = near.call()[0]
	var put := func(beside: float) -> void:
		w.at = Roads.flat(game.player.camera.global_position) + Vector2(beside, 0)
	var out := ""
	if not await _wait(func() -> bool:
			put.call(0.0)
			return w.node != null and not w.node.get_child(0).visible, 2.0):
		out = "somebody is drawn with the camera in them; "
	if not await _wait(func() -> bool:
			put.call(1.6)
			return w.node != null and w.node.visible and w.node.get_child(0).visible, 2.0):
		out += "somebody the camera has left is still missing"
	await _close(game)
	return out


func test_the_underground_has_customers_at_night() -> String:
	var game: Node3D = await _town(["arrivee", "porte"], 23.0)
	if game == null:
		return "the town did not open"
	_calm(game)
	var guests := func() -> int: return game.units.count("client")
	var out := ""
	await game.go_under(true)
	if not await _wait(func() -> bool: return guests.call() >= 6, 4.0):
		out = "only %d customers at eleven" % guests.call()
	var knows: int = game.club._who_knows()
	if out == "" and not await _wait(func() -> bool: return game.units.by_id(game.club._in[knows]).move == "wave", 2.0):
		out = "nobody waves"
	if out == "":
		game.ui.hud_view.waypoint = Vector2.INF
		var had: int = game.model.state.money
		game.ask("guest", [knows])
		await _wait(func() -> bool: return false, 0.5)
		if not game.club._told or "club%d" % knows not in game.model.state.seen:
			out = "the one who waves said nothing"
		elif game.units.by_id(game.club._in[knows]).move == "wave":
			out = "still waving after the secret"
		elif game.club._night % 3 != 0 and game.ui.hud_view.waypoint == Vector2.INF and game.model.state.money == had:
			out = "the secret is worth nothing"
	game.place_player(Places.at("u_door"), Places.facing("u_door") + PI)
	await _wait(func() -> bool: return false, 0.3)
	if out == "" and not "ruelle" in String(game.doings.interaction().get("text", "")):
		out = "at the door one is offered « %s »" % game.doings.interaction().get("text", "")
	game.model.state.minute = 2.0 * 60.0 + 5.0
	if out == "" and not await _wait(func() -> bool: return guests.call() == 0, 60.0):
		out = "%d are still there after closing time" % guests.call()
	game.model.state.minute = 15.0 * 60.0
	await _wait(func() -> bool: return false, 1.0)
	if out == "" and guests.call() != 0:
		out = "customers in the middle of the afternoon"
	await _close(game)
	return out
