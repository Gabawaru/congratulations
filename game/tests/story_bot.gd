extends RefCounted
# Plays the story mode by itself: it goes where the marks are (at once), presses E, answers, serves, drives. What it can
# finish, a player can: it asks for things the way the screens and the keys do. See test_histoire.gd.

const People := preload("res://scripts/histoire/people.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Jobs := preload("res://scripts/histoire/jobs.gd")

var g: Node3D
var pressed: Array[String] = []  # every "E : ..." it used
var wait := 0
var idle := false  # looks at the scenes with the others, does nothing else
var _step := ""
var _k := 0
var _since := 0
var _trail := PackedVector2Array()  # where one leads somebody
var _along := 0


func _init(game: Node3D) -> void:
	g = game


func _go(p: Vector3, look := Vector3.INF) -> void:
	if not p.is_finite():
		return
	var yaw := 0.0
	if look != Vector3.INF:
		yaw = atan2(-(look.x - p.x), -(look.z - p.z))
	if g.player.global_position.distance_to(p) > 0.3:
		g.place_player(p, yaw)
	else:
		g.player.rotation.y = yaw


# Beside there, where one can stand, looking at it.
func _near(p: Vector3, far := 1.2) -> void:
	for a in 12:
		var q := p + Vector3(far, 0, 0).rotated(Vector3.UP, a * TAU / 12.0)
		if g.land_of(p) != "ville" or g.town.room_at(p) != "" or Roads.can_stand(Roads.flat(q)):
			if g.free_line(q + Vector3.UP * 1.2, p + Vector3.UP * 1.2):
				_go(q, p)
				return
	_go(p)


func _on_foot() -> bool:
	if g.ride == null:
		return true
	g.ask("leave", [g.ride.way_out(g.seat), g.ride.rotation.y])
	wait = 4
	return false


func _press() -> bool:
	g.act = g.doings.interaction()
	if not g.act.has("kind"):
		return false
	pressed.append(g.act.get("text", ""))
	g.doings.use(g.act)
	wait = 3 if g.is_host() else 12  # the answer takes the way to the host and back
	return true


# Puts the car one drives there.
func _drive(p: Vector3) -> void:
	var c: Node3D = g.ride
	c.global_position = Vector3(p.x, maxf(0.05, g.ground(p + Vector3.UP * 0.5)), p.z)
	c.speed = 0.0
	c.slip = 0.0
	g.player.global_position = c.global_position + Vector3.UP * 0.3


func _get_a_car() -> bool:
	if g.ride != null and g.seat == 0:
		return true
	if g.ride != null:
		return _on_foot() and false
	if not g.is_host():  # one of those parked along the streets, brought here
		for id: int in g.cars:
			if id >= g.PARKED and id < g.OWNED and g.cars[id].riders.is_empty():
				g.place_player(g.cars[id].global_position + Vector3(1.8, 0.2, 0), 0.0)
				g.ask("board", [id, 0])
				wait = 25
				return false
	var id: int = g.bring_car("berline", "#4a7fd0", g.player.global_position + Vector3(2.2, 0, 0), 0.0)
	g.ask("board", [id, 0])
	wait = 6
	return false


# The step under way: all of it on the host, what everyone is told on a guest.
func _run() -> Dictionary:
	if g.is_host():
		return g.quest.run
	if g.quest.live.is_empty():
		return {}
	var out: Dictionary = g.quest.live.duplicate()
	for key: String in ["marks", "uses", "things", "fires"]:
		if not out.has(key):
			out[key] = []
	out.s = g.model.step()
	return {} if out.s.is_empty() or out.s.do != out.do else out


# One frame. False while there is nothing it knows how to do.
func step() -> bool:
	if wait > 0:
		wait -= 1
		return true
	if g.scene_on():
		if g.ui.choosing():
			var l: Dictionary = g.cutscene.lines[g.cutscene.at]
			for n in l.ask.size():
				if l.ask[n][3]:
					g.ask("choice", [g.cutscene.at, n])
					break
			wait = 1 if g.is_host() else 8
		elif g.alone():
			g.next_line()
			wait = 1
		else:
			g.ask("read", [g.cutscene.at])
			wait = 4
		return true
	if idle:
		if g.jobs.now.get("phase", "") == "sortie" and g.land == "bureau":  # nobody is left behind in the office
			_go(Places.at("bureau_sortie"))
			wait = 4
		return true
	if g.ui.playing() or not g.downed.is_empty():
		return true
	var run := _run()
	if run.is_empty() or g.quest._pause > 0.0:
		return true
	var s: Dictionary = run.s
	if _step != run.do + str(s.get("text", "")):
		_step = run.do + str(s.get("text", ""))
		_since = 0
		_k = 0
	_since += 1
	if g.ui.is_open() and run.do != "ask":
		g.ui.close()
		wait = 2
		return true
	var how: String = "_do_" + run.do
	if not has_method(how):
		return run.do in ["cine", "bluff", "play", "still"] and _do_play(run, s)
	return call(how, run, s)


func _do_play(run: Dictionary, _s: Dictionary) -> bool:
	if run.gig and not run.uses.is_empty():
		if _on_foot():
			_go(run.uses[0][0])
			_press()
	return true


func _do_go(_run: Dictionary, s: Dictionary) -> bool:
	if g.ride != null:
		_drive(Places.at(s.to))
	else:
		_go(Places.at(s.to))
	wait = 2
	return true


func _do_car(run: Dictionary, _s: Dictionary) -> bool:
	if run.marks.is_empty():
		return _get_a_car() or true
	_near(run.marks[0][0], 2.0)
	_press()
	return true


func _do_talk(run: Dictionary, s: Dictionary) -> bool:
	if not _on_foot():
		return true
	var at: Vector3 = g.friends.at(s.who)
	if at == Vector3.INF:
		_go(run.marks[0][0])
		wait = 10
		return true
	_near(at, 1.3)
	_press()
	return true


func _do_meet(run: Dictionary, s: Dictionary) -> bool:
	if s.has("person"):
		return _do_talk(run, {"who": s.person})
	if not _on_foot():
		return true
	var node: Node3D = g.figure(s.who)
	if node == null:
		_go(run.marks[0][0])
		wait = 5
		return true
	_near(node.global_position, 1.2)
	_press()
	return true


func _do_job(_run: Dictionary, _s: Dictionary) -> bool:
	if not _on_foot():
		return true
	var now: Dictionary = g.jobs.now
	if now.is_empty():
		return true
	if now.job == "bar" and g.land != "underground":
		g.go_under(true)
		wait = 20
		return true
	var mine: Array = now.hands.get(g.me(), [])
	for seat: String in now.guests:
		var guest: Dictionary = now.guests[seat]
		if guest.state == 0 or guest.state == 1 and not mine.is_empty() and mine[0] == guest.wants:
			_go(Places.at(seat) + Vector3(sin(Places.facing(seat)), 0, cos(Places.facing(seat))) * 0.9, Places.at(seat))
			_press()
			return true
	if not mine.is_empty():
		return true
	if now.job == "salle":
		for k: int in now.pass.size():
			if now.pass[k][2] <= 0.0:
				_go(Places.at("pizza_pass") + Vector3(0, 0, 0.3), g.jobs._on_pass(k))
				_press()
				return true
	else:
		for seat: String in now.guests:
			if now.guests[seat].state == 1:
				_go(Places.at("u_mix"))
				_press()
				g.ui.close()
				g.ask("job", ["mixed", int(now.guests[seat].wants)])
				return true
	return true


func _do_lose(_run: Dictionary, _s: Dictionary) -> bool:
	if g.heat.stars > 0:
		if _on_foot():
			_go(Places.at("flat_middle"))
	return true


# Far from the vans, on a road; again as soon as one is near.
func _flee() -> void:
	var vans: Array = g.units.vans.filter(func(v: Dictionary) -> bool: return v.on and v.role != "rival").map(func(v: Dictionary) -> Vector3: return v.car.global_position)
	if vans.any(func(p: Vector3) -> bool: return p.distance_to(g.ride.global_position) < 55.0):
		for j: Vector2i in Roads.junctions():
			var at := Vector3(Roads.at(j).x, 0.05, Roads.at(j).y)
			if vans.all(func(p: Vector3) -> bool: return p.distance_to(at) > 90.0):
				_drive(at)
				return
	g.ride.speed = 0.0


func _do_race(run: Dictionary, s: Dictionary) -> bool:
	if s.has("slow") or g.ride != null or _get_a_car():
		if g.ride == null:
			return _get_a_car() or true
		_drive(run.marks[0][0])
		wait = 2 if g.is_host() else 12
	return true


func _do_rally(run: Dictionary, _s: Dictionary) -> bool:
	if g.ride == null:
		return _get_a_car() or true
	_drive(run.marks[0][0])
	wait = 2 if g.is_host() else 12
	return true


func _do_pick(run: Dictionary, s: Dictionary) -> bool:
	if not _on_foot() or run.marks.is_empty():
		return true
	_go(run.marks[0][0])
	if s.get("thing", "") == "photo":
		_press()
	else:
		wait = 3
	return true


func _do_sneak(_run: Dictionary, s: Dictionary) -> bool:
	if _on_foot():
		_go(Places.at(s.to))
		wait = 3
	return true


func _do_stun(_run: Dictionary, s: Dictionary) -> bool:
	if not _on_foot():
		return true
	for o: Dictionary in g.units.ones:
		if o.role == "fusible" and o.stun <= 0.0:
			var from: Vector3 = g.player.global_position
			g.ask("shot", ["impulsion", from + Vector3.UP * 1.4, o.at + Vector3.UP, Vector3.UP, "unit", o.id, 0])
			wait = 4
			return true
	_go(Places.at(s.at))
	wait = 5
	return true


func _do_office(_run: Dictionary, _s: Dictionary) -> bool:
	if not _on_foot():
		return true
	var now: Dictionary = g.jobs.now
	match now.get("phase", ""):
		"vol":
			_go(Places.at("airport_desk"))
			_press()
		"travail":
			_go(Places.at(Jobs.COUNTRIES[now.country][3][now.at][0]))
			_press()
		"sortie":
			_go(Places.at("bureau_sortie"))
			wait = 4
	return true


func _do_wait(_run: Dictionary, s: Dictionary) -> bool:
	if _on_foot():
		_go(Places.at("flat_bed"))
		g.ask("sleep", [s.hour])
		wait = 30
	return true


func _do_under(_run: Dictionary, _s: Dictionary) -> bool:
	if _on_foot():
		_go(Places.at("underground"))
		_press()
		wait = 20
	return true


func _do_fare(run: Dictionary, _s: Dictionary) -> bool:
	if _get_a_car():
		_drive(run.marks[0][0])
		wait = 3 if g.is_host() else 15
	return true


func _do_game(run: Dictionary, _s: Dictionary) -> bool:
	if _on_foot() and not run.uses.is_empty():
		_go(run.uses[0][0])
		_press()
	return true


func _do_spray(run: Dictionary, s: Dictionary) -> bool:
	return _do_game(run, s)


func _do_rob(run: Dictionary, s: Dictionary) -> bool:
	if not _on_foot():
		return true
	if not g.crime.inside():
		_go(run.uses[0][0])
		_press()
		wait = 12
		return true
	var now: Dictionary = g.crime.now
	if g.land != now.house:  # it left again before the answer came
		_go(Places.at(now.house + "_entree"))
		wait = 5
		return true
	if now.worth < now.need:
		if now.safe == 0:
			_go(Places.at(now.house + "_coffre"))
			_press()
			return true
		for k: int in now.loot.size():
			if now.loot[k] != "" and not (g.model.state.bag.size() >= g.model.bag_size() and preload("res://scripts/histoire/goods.gd").LOOT[now.loot[k]][1] <= preload("res://scripts/histoire/goods.gd").LOOT[g.crime._least()][1]):
				_go(Places.at("%s_butin%d" % [now.house, k + 1]))
				_press()
				return true
	_go(Places.at(now.house + "_entree"))
	_press()
	wait = 20
	return true


func _do_fire(run: Dictionary, _s: Dictionary) -> bool:
	if _on_foot() and not run.uses.is_empty():
		_near(run.uses[0][0], 1.6)
		_press()
	return true


func _do_shoot(run: Dictionary, s: Dictionary) -> bool:
	if not _on_foot():
		return true
	var node: Node3D = g.figure(s.who)
	if node == null:
		_go(run.marks[0][0])
		wait = 5
		return true
	_near(node.global_position, 4.0)
	if _k == 0:
		_k = 1
		if not _press():
			return false
		return true
	g.arms.photo(false)
	g.ask("snap", [s.who])
	wait = 4
	return true


func _do_ask(run: Dictionary, s: Dictionary) -> bool:
	if not _on_foot():
		return true
	if run.count >= 4:
		g.ui.close()
		g.ask("step", ["name", s.good])
		wait = 5
		return true
	_near(run.uses[0][0], 1.2)
	_press()
	return true


func _do_seek(run: Dictionary, _s: Dictionary) -> bool:
	if _on_foot():
		_go(run.beep)
		_press()
	return true


func _do_count(run: Dictionary, s: Dictionary) -> bool:
	if s.stat == "stolen":  # a wallet: an inhabitant passes by
		for w: Dictionary in g.people.walkers:
			if w.who >= 0 and not w.hidden:
				_go(Vector3(w.at.x, w.y, w.at.y) + Vector3(0.8, 0, 0))
				g.ask("steal", [w.who])
				wait = 8
				break
	return run.do == "count"


func _do_guard(run: Dictionary, s: Dictionary) -> bool:  # they walk behind: a few metres at a time
	if not _on_foot():
		return true
	var at: Vector2 = g.people.at_of(s.who)
	var to: Vector2 = Roads.flat(Places.at(s.to))
	for o: Dictionary in g.units.ones:
		if o.role == "fan" and o.stun <= 0.0 and Roads.flat(o.at).distance_to(at) < 6.0:
			_near(o.at, 1.2)
			_press()
			return true
	if _trail.is_empty() or _trail[-1].distance_to(to) > 1.0:  # the way, once: a point every metre
		_trail = PackedVector2Array([at])
		for q: Vector2 in Array(Roads.stroll(at, to)) + [to]:
			while _trail[-1].distance_to(q) > 1.0:
				_trail.append(_trail[-1].move_toward(q, 1.0))
		_along = 0
	while _along < _trail.size() - 1 and _trail[_along].distance_to(at) < 5.0:
		_along += 1
	_go(Vector3(_trail[_along].x, 0.14, _trail[_along].y))
	wait = 10
	return true


func _do_tail(run: Dictionary, s: Dictionary) -> bool:
	if not _on_foot():
		return true
	var at: Vector2 = g.people.at_of(s.who)
	if not run.marks.is_empty():  # still where it was seen first
		at = Roads.flat(run.marks[0][0])
	for a in 12:
		var q := at + Vector2.from_angle(a * TAU / 12.0) * 14.0
		if Roads.can_stand(q):
			_go(Vector3(q.x, 0.14, q.y))
			break
	wait = 25
	return true


func _do_catch(_run: Dictionary, s: Dictionary) -> bool:
	if _on_foot():
		var at: Vector2 = g.people.at_of(s.who)
		if at != Vector2.INF:
			_go(Vector3(at.x, 0.14, at.y))
		wait = 2
	return true


func _do_bring(run: Dictionary, s: Dictionary) -> bool:
	if run.marks[0][1] == "car" or g.ride == null:
		if not _on_foot():
			return true
		_near(run.marks[0][0] if run.marks[0][1] == "car" else g.car(run.car).global_position, 1.9)
		_press()
		return true
	if g.heat.hunting():
		_flee()
		return true
	_drive(Places.at(s.to))
	wait = 3
	return true


# One frame of what the director set up (events.gd).
func step_event() -> void:
	if wait > 0:
		wait -= 1
		return
	var now: Dictionary = g.events.now
	if g.scene_on() or g.ui.playing() or now.is_empty():
		return
	if g.ui.is_open():
		g.ui.close()
		wait = 2
		return
	var how: String = "_event_" + now.kind
	if has_method(how):
		call(how, now)
		return
	if not _on_foot():
		return
	for u: Array in now.uses:
		var at: Vector3 = g.events._place_of(u[0])
		if at != Vector3.INF:
			_near(at, 1.0)
			_press()
			wait = 4
			return
	for m: Array in g.events.marks():
		_go(m[0])
		wait = 4
		return


func _event_vol(now: Dictionary) -> void:
	if _on_foot():
		_go(g.events._place_of(now.marks[0][0]))
		wait = 2


func _event_vedette(now: Dictionary) -> void:
	g.ask("snap", [now.marks[0][0]])
	wait = 4


func _event_rouge(now: Dictionary) -> void:  # turns to each of them, the lamp on
	if not g.player.flashlight.visible:
		g.player.toggle_flashlight()
	var best := Vector3.INF
	for m: Array in g.events.marks():
		if best == Vector3.INF or m[0].distance_to(g.player.global_position) < best.distance_to(g.player.global_position):
			best = m[0]
	if best != Vector3.INF:
		var to: Vector3 = best - g.player.global_position
		g.player.rotation.y = atan2(-to.x, -to.z)
	wait = 0 if now.left > 0.0 else 4


func _event_casse(_now: Dictionary) -> void:
	for m: Array in g.events.marks():
		var from: Vector3 = g.player.global_position
		g.ask("shot", ["impulsion", from + Vector3.UP * 1.4, m[0] + Vector3.UP, Vector3.UP, "unit", int(g.events.now.marks[0][0].substr(1)), 0])
		wait = 6
		return
