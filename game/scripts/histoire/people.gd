extends Node3D
# Those of the 320 inhabitants (citizens.gd) who are near the players. The host follows the day of each of them, gives a
# body to the nearest, walks them along the pavements and decides what they do: a phone call, a talk, a jump aside, a
# grudge. The other machines are told (pack, unpack). A task can hire one: they then do what it says (hire, send, follow).

const Cast := preload("res://scripts/nuit/cast.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Wear := preload("res://scripts/histoire/wear.gd")
const FAR := 72.0
const NEAR := 26.0
const SEEN := 60.0  # drawn within this
const DOES := ["walk", "idle", "phone", "talk", "run", "down", "hands_up", "aim", "sit", "dance", "clap", "wave", "carry"]
const WALK := 0
const IDLE := 1
const PHONE := 2
const TALK := 3
const RUN := 4
const DOWN := 5
const HANDS := 6
const AIM := 7
const SIT := 8
const DANCE := 9
const CLAP := 10
const WAVE := 11
const CARRY := 12
# Inside, where one sits or stands: place of their day -> [[x, z, degrees, what they do there], ...]; "casino*": for those
# who work there. First come, first served: the others stay at the door. Four chairs of the restaurant are here and not
# among the tables one serves (jobs.gd, TABLES).
const INSIDE := {
	"cafe": [[31.2, 157.85, 180, SIT], [44.2, 160.55, 0, SIT], [31.2, 160.35, 0, SIT], [35.35, 154.95, 180, TALK], [44.2, 162.25, 180, SIT], [31.2, 156.15, 0, SIT], [44.2, 156.15, 0, SIT], [39.9, 154.95, 180, PHONE], [31.2, 162.05, 180, SIT], [44.2, 157.85, 180, SIT]],
	"casino": [[115.2, 154.0, 90, IDLE], [129.8, 155.7, 90, CLAP], [120.0, 161.4, 116, IDLE], [132.6, 160.8, -90, IDLE], [129.2, 161.3, -114, CLAP], [115.2, 157.4, 90, IDLE], [132.6, 157.4, -90, TALK], [123.2, 159.8, -64, IDLE], [129.8, 159.1, 90, IDLE], [115.2, 160.8, 90, WAVE], [126.0, 159.8, 64, TALK], [132.6, 154.0, -90, IDLE]],
	"casino*": [[121.6, 158.9, 0, IDLE], [127.6, 158.9, 0, IDLE], [127.2, 149.7, 0, IDLE]],
	"arcade": [[142.7, 154.4, -90, IDLE], [154.9, 156.15, 90, CLAP], [142.7, 161.4, -90, IDLE], [154.9, 159.65, 90, IDLE], [142.7, 157.9, -90, WAVE], [150.2, 164.4, 122, CLAP], [154.9, 154.4, 90, IDLE], [145.4, 154.1, 200, PHONE]],
	"pizzeria": [[189.45, 164.8, 90, SIT], [191.35, 164.8, -90, SIT], [201.55, 159.2, 90, SIT], [203.45, 159.2, -90, SIT], [184.2, 156.6, -90, IDLE], [188.2, 159.9, -110, CLAP], [204.7, 156.5, 180, IDLE], [188.0, 162.9, -70, CLAP]],
	"airport_hall": [[77.35, 60.82, 0, SIT], [79.45, 59.98, 180, SIT], [81.95, 60.82, 0, SIT], [84.05, 59.98, 180, SIT], [86.55, 60.82, 0, SIT], [94.6, 59.4, 180, IDLE], [88.65, 60.82, 0, SIT], [99.9, 63.4, 90, TALK], [93.2, 59.8, 170, PHONE], [82.65, 60.82, 0, SIT]],
	"auto": [[262.0, 142.0, 12, IDLE], [274.9, 142.0, -8, TALK], [256.4, 142.0, 5, CLAP], [270.6, 143.6, 40, PHONE]],
}
const INDOORS := 42.0  # how near a player must be for them to be there
const AT_HOME := 18.0  # they come before those in the street who are that much nearer: a room with nobody in it looks dead
const SPARE := 8  # bodies nobody uses at the moment, kept for the next ones
const CRY := 6.0  # seconds between two who cry out when something frightens them

var story: Node
var many := 34
var walkers: Array[Dictionary] = []  # the bodies on the streets: see _nobody()
var days: Array[Dictionary] = []  # host, for each inhabitant: {leg, path, long, at, out, do, inside}
var homes: Array = []  # [where, degrees, floors] of the town
var _slot_of := {}  # inhabitant -> their body's number
var _seats := {}  # host: "cafe3" -> who has it
var _last := {}  # host: player -> where they were a moment ago
var _fresh := {}  # host: player who has just been taken somewhere else -> seconds: the street there fills up at once
var _pool: Array[Node3D] = []  # bodies nobody uses, the last one put away at the end
var _rng := RandomNumberGenerator.new()
var _turn := 0
var _quiet := 0.0  # host: seconds before someone may cry out again


func setup(of: Node, count: int, doors: Array) -> void:
	story = of
	many = count
	homes = doors
	_rng.seed = 11
	for k in many:
		walkers.append(_nobody())
	for k in Citizens.MANY:
		days.append({"leg": -1, "path": PackedVector2Array(), "long": 0.0, "at": Vector2.INF, "out": false, "do": IDLE, "inside": true, "seat": []})


static func _nobody() -> Dictionary:
	return {"who": -1, "node": null, "shown": -1, "gone": true, "at": Vector2.ZERO, "yaw": 0.0, "do": IDLE, "speed": 1.35, "wait": 0.0, "path": PackedVector2Array(), "k": 0, "leg": -1, "then": IDLE, "inside": false,
		"scared": 0.0, "side": 0.0, "anger": 0.0, "angry_at": 0, "armed": "", "y": 0.14, "dy": 0.0, "tint": "", "pin": false, "after": 0, "again": 0.0, "hidden": false}


# --- host: the day of everyone ---

# Where a place of their day is for this one: everyone keeps their own spot around it.
func _door(k: int, place: String) -> Vector2:
	if place == "home":
		return Roads.flat(homes[Citizens.one(k).home % homes.size()][0]) if not homes.is_empty() else Vector2(100, 100)
	var around := 1.6
	for l: Array in Citizens.LEISURE:
		if l[0] == place:
			around = l[1]
	var turn := k * 2.399963
	var at := Roads.flat(story.spot(place)) + Vector2(cos(turn), sin(turn)) * around * sqrt(fmod(k * 0.618, 1.0))
	var free := Roads.near_free(at, 8)
	return at if Roads.can_stand(at) or free == Roads.NONE else Vector2(free) + Vector2(0.5, 0.5)


# A seat for them where they go, if one is left: [its name, x, z, degrees, what they do], or [].
func _take_seat(k: int, place: String, works: bool) -> Array:
	var mine: Array = days[k].seat
	if not mine.is_empty():
		_seats.erase(mine[0])
	var there := place + "*" if works else place
	var all: Array = INSIDE.get(there, [])
	for n in all.size():
		var name := there + str(n)
		if not _seats.has(name):
			_seats[name] = k
			return [name] + all[n]
	return []


func _follow_day(k: int) -> void:
	var n := Citizens.now(k, story.day(), story.hour())
	var d := days[k]
	if d.leg != n.leg:
		d.leg = n.leg
		var from := _door(k, n.from) if d.seat.is_empty() else Vector2(d.seat[1], d.seat[2])
		d.seat = _take_seat(k, n.to, n.inside)
		var to := _door(k, n.to) if d.seat.is_empty() else Vector2(d.seat[1], d.seat[2])
		d.path = Roads.stroll(from, to) if d.seat.is_empty() or _slot_of.has(k) else PackedVector2Array()  # nobody sees them: they are there already
		if not d.seat.is_empty():
			d.path.append(to)  # a chair is not a place one walks to
		d.long = 0.0
		for i in range(1, d.path.size()):
			d.long += d.path[i - 1].distance_to(d.path[i])
	var walked: float = n.since * 60.0 * Citizens.one(k).pace
	d.inside = n.inside and d.seat.is_empty()
	d.then = maxi(IDLE, DOES.find(n.do)) if d.seat.is_empty() else d.seat[4]
	if d.path.is_empty() or walked >= d.long:
		d.at = d.path[-1] if not d.path.is_empty() else _door(k, n.to)
		d.out = not d.inside
		d.do = d.then
	else:
		d.at = _on(d.path, walked)
		d.out = true
		d.do = WALK


static func _on(path: PackedVector2Array, far: float) -> Vector2:
	for i in range(1, path.size()):
		var long := path[i - 1].distance_to(path[i])
		if far <= long:
			return path[i - 1].move_toward(path[i], far)
		far -= long
	return path[-1]


# How many are out near the players: fewer on phones, and in the small hours.
func _wanted() -> int:
	return many


func live(delta: float) -> void:
	var eyes: Array[Vector3] = story.eyes()
	if eyes.is_empty():
		return
	_turn += 1
	_quiet -= delta
	_who_moved(delta)
	var share := 40 if story.just_arrived else 12  # they may have come with a scene: everyone is seen to sooner
	for n in share:
		var k := (_turn * share + n) % days.size()
		if not _slot_of.has(k) or not walkers[_slot_of[k]].pin:
			_follow_day(k)
	if _turn % 6 == 0 or not _fresh.is_empty():
		_choose(eyes)
	for k in many:
		if not walkers[k].gone:
			_step(k, delta)


# Host, behind the loading card: everyone is where they are at that hour, those around have a body.
func settle(eye: Vector3) -> void:
	for k in days.size():
		_follow_day(k)
	_choose([eye])


# A taxi, a scene, a flight: they were there, they are here.
func _who_moved(delta: float) -> void:
	for id: int in _fresh.keys():
		_fresh[id] -= delta
		if _fresh[id] <= 0.0:
			_fresh.erase(id)
	for id: int in story.peers:
		var p: Vector3 = story.peer_pos(id)
		if p == Vector3.INF:
			continue
		var here := Roads.flat(p)
		if _last.has(id) and here.distance_to(_last[id]) > 25.0:
			_fresh[id] = 0.8
		_last[id] = here


# Whoever is near a player who has just arrived may appear before their eyes.
func _new_there(p: Vector2) -> bool:
	return story.just_arrived or _fresh.keys().any(func(id: int) -> bool: return _last[id].distance_to(p) < FAR)


static func _away(eyes: Array[Vector3], p: Vector2) -> float:
	var near := INF
	for e in eyes:
		near = minf(near, Roads.flat(e).distance_to(p))
	return near


# Who has a body: the nearest ones. Nobody appears or disappears under the eyes of a player.
func _choose(eyes: Array[Vector3]) -> void:
	var idle: Array[int] = []
	for k in many:
		var w := walkers[k]
		if not w.gone and not w.pin and _away(eyes, w.at) > (FAR if not _seated(w.who) else INDOORS) + 6.0:
			_dismiss(k)
		if w.gone and not w.pin:
			idle.append(k)
	var near := []
	for who in days.size():
		var d := days[who]
		if d.out and not _slot_of.has(who):
			var far := _away(eyes, d.at)
			if far < (FAR if not _seated(who) else INDOORS):
				near.append([far, who, far - (AT_HOME if _seated(who) else 0.0)])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	var made := 0
	for n: Array in near:
		if made >= (many if story.just_arrived or not _fresh.is_empty() else 3):
			return
		var d := days[n[1]]
		var new_there := _new_there(d.at)
		if not new_there:
			var door: bool = not d.path.is_empty() and d.at.distance_to(d.path[0]) < 3.0
			if _seated(n[1]):  # through a window, from further away, nobody sees them come
				if n[0] < NEAR and eyes.any(func(e: Vector3) -> bool: return story.free_line(e + Vector3.UP * 1.5, Vector3(d.at.x, 1.3, d.at.y))):
					continue
			elif not door and (n[0] < 14.0 or n[0] < NEAR * 2.0 and story.sees(Vector3(d.at.x, 1.2, d.at.y))):
				continue
		if idle.is_empty():
			var worst := -1
			var most: float = maxf(n[0] + 14.0, 40.0) if not _seated(n[1]) else maxf(n[0] + 5.0, 24.0)
			for k in many:
				if not walkers[k].pin and not walkers[k].gone:
					var far := _away(eyes, walkers[k].at)
					if far > most and (new_there or far > 55.0 or not story.sees(Vector3(walkers[k].at.x, 1.2, walkers[k].at.y))):
						most = far
						worst = k
			if worst < 0:
				return
			_dismiss(worst)
			idle.append(worst)
		_give_body(idle.pop_back(), n[1])
		made += 1


# In their seat, or at their machine, inside (host).
func _seated(who: int) -> bool:
	var d := days[who]
	return not d.seat.is_empty() and d.do != WALK


func _dismiss(k: int) -> void:
	_slot_of.erase(walkers[k].who)
	walkers[k].gone = true
	walkers[k].who = -1
	walkers[k].pin = false
	walkers[k].after = 0


func _give_body(k: int, who: int) -> void:
	var w := walkers[k]
	var c := Citizens.one(who)
	var d := days[who]
	w.who = who
	w.gone = false
	w.at = d.at
	w.speed = c.pace
	w.side = ((who * 37) % 100) * 0.011 - 0.55
	w.armed = c.arm
	w.scared = 0.0
	w.anger = 0.0
	w.wait = 0.0
	w.pin = false
	w.after = 0
	w.hidden = false
	w.leg = d.leg
	w.inside = d.inside
	w.then = d.then
	w.do = d.do
	w.k = 0
	w.path = PackedVector2Array()
	if d.do == WALK:
		var left := PackedVector2Array()
		var walked := 0.0
		var here := _walked(d)
		for i in range(1, d.path.size()):
			walked += d.path[i - 1].distance_to(d.path[i])
			if walked > here:
				left.append(d.path[i])
		w.path = left
	else:
		w.yaw = _turned(who, d.at)
	_slot_of[who] = k


func _walked(d: Dictionary) -> float:
	var far := 0.0
	var best := 0.0
	var least := INF
	for i in range(1, d.path.size()):
		var q := Geometry2D.get_closest_point_to_segment(d.at, d.path[i - 1], d.path[i])
		if q.distance_squared_to(d.at) < least:
			least = q.distance_squared_to(d.at)
			best = far + d.path[i - 1].distance_to(q)
		far += d.path[i - 1].distance_to(d.path[i])
	return best


# Those who stand around a place look at its middle, or at the street.
func _turned(who: int, at: Vector2) -> float:
	var s: Array = days[who].seat
	if not s.is_empty() and at.distance_to(Vector2(s[1], s[2])) < 0.9:
		return deg_to_rad(s[3])
	var n := Citizens.now(who, story.day(), story.hour())
	if n.to == "home" or not story.has_spot(n.to):
		return who * 1.7
	var to: Vector2 = Roads.flat(story.spot(n.to)) - at
	return atan2(to.x, to.y) if to.length() > 0.8 else who * 1.7


# --- host: one of them, a step further ---

func _step(k: int, delta: float) -> void:
	var w := walkers[k]
	if w.hidden:
		return
	w.wait = maxf(0.0, w.wait - delta)
	w.scared = maxf(0.0, w.scared - delta)
	w.anger = maxf(0.0, w.anger - delta)
	if w.do == DOWN:
		if w.wait > 0.0:
			return
		w.do = IDLE
		w.wait = 0.8 if w.scared <= 0.0 else 0.0
	if w.do in [HANDS, AIM, CLAP, WAVE, DANCE, TALK, PHONE, IDLE] and w.wait > 0.0:
		return
	if not w.pin and w.leg != days[w.who].leg:  # time to go somewhere else
		var d := days[w.who]
		w.leg = d.leg
		w.inside = d.inside
		w.then = d.then
		w.path = Roads.stroll(w.at, d.path[-1]) if not d.path.is_empty() else PackedVector2Array()
		if not d.seat.is_empty():
			w.path.append(d.path[-1])
		w.k = 0
	if w.after != 0:
		_go_after(w, delta)
		return
	var dodge: Vector2 = story.danger_at(w.at)  # a car that comes: they jump out of its way
	if dodge != Vector2.ZERO:
		w.at += dodge * 5.5 * delta
		if w.scared <= 0.0:
			_cry_out(w)
		w.scared = maxf(w.scared, 2.5)
	if w.k >= w.path.size():
		if w.inside and not w.pin:
			_dismiss(k)
		elif w.scared > 0.0 and not w.pin:
			w.path = Roads.stroll(w.at, days[w.who].path[0] if days[w.who].path.size() > 1 else _door(w.who, "home"))
			w.k = 0
			w.leg = -2  # then back to what they were doing
		else:
			if w.do in [WALK, RUN]:
				w.yaw = _turned(w.who, w.at) if not w.pin else w.yaw
			w.do = w.then
		return
	_walk(w, k, delta)


func _walk(w: Dictionary, k: int, delta: float) -> void:
	var goal: Vector2 = w.path[w.k]
	if w.k < w.path.size() - 1 and days[w.who].seat.is_empty():
		goal += Vector2(w.side, w.side)  # everyone keeps to their own line
	var to: Vector2 = goal - w.at
	var hurry: bool = w.scared > 0.0 or w.do == RUN
	var speed: float = w.speed if not hurry else 4.6
	if w.do != CARRY:
		w.do = RUN if hurry else WALK
	if to.length() < 0.7:
		w.k += 1
		if w.k < w.path.size() and not hurry and not w.pin and w.path[w.k].distance_to(w.at) > 4.0 and _rng.randf() < 0.16:
			w.do = [PHONE, IDLE, PHONE][_rng.randi() % 3]
			w.wait = _rng.randf_range(3.0, 8.0)
		return
	var way: Vector2 = to.normalized()
	for o in many:  # room for one another
		if o != k and not walkers[o].gone:
			var d: Vector2 = w.at - walkers[o].at
			if d.length_squared() < 0.8 and d.length_squared() > 0.0001:
				way += d.normalized() * 0.7
	for e: Vector3 in story.eyes():
		var d: Vector2 = w.at - Roads.flat(e)
		if d.length_squared() < 0.9 and d.length_squared() > 0.0001:
			way += d.normalized() * 1.2
	way = way.normalized()
	w.at += way * speed * delta
	w.yaw = lerp_angle(w.yaw, atan2(way.x, way.y), minf(1.0, delta * 6.0))


# Walking behind a player (a client, someone one protects).
func _go_after(w: Dictionary, delta: float) -> void:
	var p: Vector3 = story.peer_pos(w.after)
	if p == Vector3.INF:
		return
	var goal := Roads.flat(p)
	var gap: float = goal.distance_to(w.at)
	if gap < 2.3:
		w.do = IDLE
		w.path = PackedVector2Array()
		w.yaw = lerp_angle(w.yaw, atan2(goal.x - w.at.x, goal.y - w.at.y), minf(1.0, delta * 5.0))
		return
	if gap > 45.0:
		var free := Roads.near_free(goal + Vector2(1.5, 1.5), 4)
		w.at = Vector2(free) + Vector2(0.5, 0.5) if free != Roads.NONE else goal
		return
	w.again -= delta  # not "wait": whoever stands and waits does not take a step
	if w.path.is_empty() or w.k >= w.path.size() or w.again <= 0.0:
		w.again = 0.5
		w.path = PackedVector2Array([goal]) if Roads.clear(w.at, goal) else Roads.path(w.at, goal)
		w.k = 0
		if w.path.is_empty():
			w.path = PackedVector2Array([goal])
	var to: Vector2 = w.path[w.k] - w.at
	if to.length() < 0.5:
		w.k += 1
		return
	var speed := clampf(gap * 1.1, 1.4, 6.4)
	w.do = WALK if speed < 2.4 else RUN
	w.at += to.normalized() * speed * delta
	w.yaw = lerp_angle(w.yaw, atan2(to.x, to.y), minf(1.0, delta * 8.0))


# --- for the tasks (host) ---

# This inhabitant is needed at a place: they are there from now on, whatever their day says. Their body's number, -1: no room.
func hire(who: int, at: Vector2, what := IDLE, yaw := 0.0) -> int:
	var k: int = _slot_of.get(who, -1)
	if k < 0:
		for n in many:
			if walkers[n].gone and not walkers[n].pin:
				k = n
		if k < 0:
			var most := -1.0
			var eyes: Array[Vector3] = story.eyes()
			for n in many:
				if not walkers[n].pin:
					var far := _away(eyes, walkers[n].at)
					if far > most:
						most = far
						k = n
			if k < 0:
				return -1
			_dismiss(k)
		days[who].at = at
		_give_body(k, who)
	var w := walkers[k]
	w.pin = true
	w.at = at
	w.do = what
	w.then = what
	w.yaw = yaw
	w.path = PackedVector2Array()
	w.k = 0
	w.wait = 0.0
	w.after = 0
	w.hidden = false
	return k


# Those who come to watch something: rows of them, the first one at `front`, all facing `at`. Who came.
func gather(front: Vector2, at: Vector2, count: int, keep_off: Array) -> Array[int]:
	var came: Array[int] = []
	var ahead := (at - front).normalized()
	var aside := ahead.orthogonal()
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	var who := luck.randi() % days.size()
	for row in 7:
		for n in 13:
			var p := front - ahead * (row * 1.5 + luck.randf_range(0.0, 0.5)) + aside * (((n + 1) / 2) * (1 if n % 2 == 1 else -1) * 1.4 + luck.randf_range(-0.3, 0.3))
			if came.size() >= count or keep_off.any(func(q: Vector2) -> bool: return p.distance_to(q) < 1.0) or not Roads.can_stand(p):
				continue
			who = (who + 37) % days.size()
			while _slot_of.has(who) and walkers[_slot_of[who]].pin:
				who = (who + 1) % days.size()
			var to := at - p
			if hire(who, p, [DANCE, CLAP, DANCE, WAVE, IDLE][luck.randi() % 5], atan2(to.x, to.y)) < 0:
				return came
			came.append(who)
	return came


func let_go(who: int) -> void:
	if not _slot_of.has(who):
		return
	var w := walkers[_slot_of[who]]
	w.pin = false
	w.after = 0
	w.leg = -2  # back to their day
	if w.hidden:
		_dismiss(_slot_of[who])


func let_all_go() -> void:
	for w in walkers:
		if w.pin:
			let_go(w.who)


func slot(who: int) -> int:
	return _slot_of.get(who, -1)


# Off they go: true when there is a way.
func send(who: int, to: Vector2, running := false, then := IDLE) -> bool:
	var k := slot(who)
	if k < 0:
		return false
	var w := walkers[k]
	w.after = 0
	w.path = Roads.stroll(w.at, to)
	w.k = 0
	w.wait = 0.0
	w.then = then
	w.do = RUN if running else WALK
	w.scared = 999.0 if running else 0.0
	return not w.path.is_empty()


func arrived(who: int) -> bool:
	var k := slot(who)
	return k < 0 or walkers[k].k >= walkers[k].path.size() and walkers[k].after == 0


func follow(who: int, peer: int) -> void:
	if slot(who) >= 0:
		walkers[slot(who)].after = peer
		walkers[slot(who)].path = PackedVector2Array()
		walkers[slot(who)].hidden = false


# In a car, or out of it there.
func hide_one(who: int, hidden: bool, at := Vector2.INF) -> void:
	var k := slot(who)
	if k >= 0:
		walkers[k].hidden = hidden
		if at != Vector2.INF:
			walkers[k].at = at
			walkers[k].path = PackedVector2Array()


func at_of(who: int) -> Vector2:
	return walkers[_slot_of[who]].at if _slot_of.has(who) else days[who].at if who < days.size() else Vector2.INF


# --- what happens to them (host) ---

# Something frightens those around `at`.
func scare(at: Vector3, reach: float, seconds := 6.0) -> void:
	for w in walkers:
		if not w.gone and not w.pin and w.do != DOWN and w.at.distance_to(Roads.flat(at)) < reach:
			if w.scared <= 0.0:
				_cry_out(w)
			w.scared = maxf(w.scared, seconds)
			w.wait = 0.0
			if w.k < w.path.size() and (w.path[w.k] - w.at).dot(w.at - Roads.flat(at)) < 0.0:  # not towards it
				w.path = PackedVector2Array()
				w.k = 0


# One at a time, and only where a player can hear it.
func _cry_out(w: Dictionary) -> void:
	if _quiet <= 0.0 and story.eyes().any(func(p: Vector3) -> bool: return Roads.flat(p).distance_to(w.at) < 16.0):
		_quiet = CRY
		story.tell("bubble", [w.who, Citizens.says(w.who, "scared")])


func fall(k: int, seconds: float) -> void:
	if k >= 0 and k < many and not walkers[k].gone:
		walkers[k].do = DOWN
		walkers[k].wait = seconds
		walkers[k].scared = 8.0


func does(k: int, what: int, seconds: float, towards := Vector2.INF) -> void:
	if k < 0 or k >= many or walkers[k].gone or walkers[k].do == DOWN:
		return
	if walkers[k].do == SIT and what != DOWN:  # they stay on their chair, and turn their head at most
		walkers[k].wait = seconds
		return
	walkers[k].do = what
	walkers[k].wait = seconds
	if towards != Vector2.INF:
		var d: Vector2 = towards - walkers[k].at
		walkers[k].yaw = atan2(d.x, d.y)


# The nearest body, -1. ahead: only those one looks at.
func nearest(at: Vector3, reach: float, ahead := Vector3.ZERO) -> int:
	var best := -1
	var least := reach
	for k in many:
		var w := walkers[k]
		if w.gone or w.hidden or w.do == DOWN:
			continue
		var to: Vector2 = w.at - Roads.flat(at)
		var d := to.length()
		if d < least and (ahead == Vector3.ZERO or d < 0.9 or to.normalized().dot(Vector2(ahead.x, ahead.z)) > 0.4):
			least = d
			best = k
	return best


# --- everywhere ---

# The body of an inhabitant: taken from those that are not in use, dressed for this one.
func _body(k: int) -> Node3D:
	var w := walkers[k]
	if w.node != null and w.shown == w.who:
		return w.node
	_put_away(k)
	var c := Citizens.one(w.who)
	var node: Node3D = null
	for n in range(_pool.size() - 1, -1, -1):
		if _pool[n].get_meta("kind") == c.body:
			node = _pool.pop_at(n)
			break
	if node == null:
		node = Cast.make(c.body)
		if node == null:
			return null
		add_child(node)
		node.set_meta("size", node.scale)
		node.set_meta("kind", c.body)
	node.set_meta("walker", k)
	node.recolor(Color(c.cloth), Color(c.hair), Color(c.skin) if c.skin != "" else null)
	node.scale = (node.get_meta("size") as Vector3) * c.size
	Wear.bare(node)
	if c.hat != "":
		Wear.add(node, c.hat, Color(Wear.FOR_PLAYERS[c.hat][1]) if Wear.FOR_PLAYERS.has(c.hat) else Color(c.cloth))
	w.node = node
	w.shown = w.who
	return node


func _put_away(k: int) -> void:
	var w := walkers[k]
	if w.node != null:
		w.node.visible = false
		_pool.append(w.node)
		if _pool.size() > SPARE:
			(_pool.pop_front() as Node).queue_free()
	w.node = null
	w.shown = -1


func show_all(delta: float, eye: Vector3, town: Node3D) -> void:
	_turn += 0 if story.is_host() else 1
	var made := 0
	for k in many:
		var w := walkers[k]
		var near: bool = not w.gone and not w.hidden and w.at.distance_squared_to(Roads.flat(eye)) < SEEN * SEEN and not story.friends.staged.has("c%d" % w.who)
		if not near:
			if w.node != null:
				if w.gone or w.shown != w.who:
					_put_away(k)
				else:
					w.node.visible = false
			continue
		var fresh: bool = w.node == null or w.shown != w.who or not w.node.visible
		if w.node == null or w.shown != w.who:
			if made >= 2 and not story.just_arrived:
				continue
			made += 1
		var node := _body(k)
		if node == null:
			continue
		node.visible = true
		var here := Vector2(node.position.x, node.position.z)
		var to: Vector2 = w.at
		if fresh or here.distance_to(to) > 3.0:
			here = to
			node.rotation.y = w.yaw
			w.dy = 0.0
		var before := here
		here = here.lerp(to, minf(1.0, delta * 9.0))
		w.dy -= delta
		var y: float = 0.14 if not Roads.on_road(here) or _kerb(here) else 0.0
		if not Roads.on_road(here):  # a beach, a yard: as high as the ground is there
			if w.dy <= 0.0:
				w.dy = 0.25 + 0.01 * k
				var real: float = story.bare_ground(Vector3(here.x, 0.6, here.y))
				w.floor = real if real > -INF else 0.14
			y = w.get("floor", 0.14)
		w.y = lerpf(w.y, y, minf(1.0, delta * 9.0)) if not fresh else y
		node.position = Vector3(here.x, w.y, here.y)
		node.rotation.y = lerp_angle(node.rotation.y, w.yaw, minf(1.0, delta * 9.0))
		var move: String = DOES[w.do]
		if move in ["walk", "run"]:
			node.go(maxf(before.distance_to(here) / maxf(delta, 0.001), 0.3))
		else:
			node.play(move)
		node.light(town, 1.0, delta)
		if (_turn + k) % 24 == 0 and Citizens.one(w.who).hat != "":
			Wear.shade_at(node, town)


# On the pavement: two metres and a half along both sides of every street.
static func _kerb(p: Vector2) -> bool:
	var c := (p / Roads.T).floor()
	var f := p - c * Roads.T
	var open := func(d: Vector2) -> bool: return Roads.on_road((c + Vector2(0.5, 0.5) + d) * Roads.T)
	return (f.x < 2.5 and not open.call(Vector2.LEFT)) or (f.x > 11.5 and not open.call(Vector2.RIGHT)) \
		or (f.y < 2.5 and not open.call(Vector2.UP)) or (f.y > 11.5 and not open.call(Vector2.DOWN)) \
		or ((f.x < 2.5 or f.x > 11.5) and (f.y < 2.5 or f.y > 11.5))


func hide_all() -> void:
	for w in walkers:
		if w.node != null:
			w.node.visible = false


# --- told to the other machines: eight bytes each ---

func pack(into: StreamPeerBuffer) -> void:
	into.put_u8(many)
	for w in walkers:
		var here: bool = not w.gone and not w.hidden
		into.put_u16(clampi(int(w.at.x * 100.0), 0, 65535) if here else 0)
		into.put_u16(clampi(int(w.at.y * 100.0), 0, 65535) if here else 0)
		into.put_u8(int(fposmod(w.yaw, TAU) / TAU * 256.0) & 255)
		into.put_u8(w.do)
		into.put_u16(maxi(0, w.who))


func unpack(from: StreamPeerBuffer) -> void:
	var count := from.get_u8()
	_slot_of.clear()
	for k in count:
		var x := from.get_u16() / 100.0
		var z := from.get_u16() / 100.0
		var yaw := from.get_u8() / 256.0 * TAU
		var what := from.get_u8()
		var who := from.get_u16()
		if k >= many:
			continue
		var w := walkers[k]
		w.gone = x == 0.0
		if not w.gone:
			w.at = Vector2(x, z)
			w.yaw = yaw
			w.do = mini(what, DOES.size() - 1)
			w.who = mini(who, Citizens.MANY - 1)
			_slot_of[w.who] = k
