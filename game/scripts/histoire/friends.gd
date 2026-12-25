extends Node3D
# The named characters of the story, on this machine. Where each one is follows from what every machine knows:
# the hour, the mission, the scene under way, whom they walk with, the car they sit in. So hardly anything
# about them goes over the network, and they are at the same place for everyone, give or take a step.

const Cast := preload("res://scripts/nuit/cast.gd")
const Car := preload("res://scripts/histoire/car.gd")
const Wardrobe := preload("res://scripts/nuit/wardrobe.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Wear := preload("res://scripts/histoire/wear.gd")
const SEEN := 80.0
const NAMED := 9.0  # metres: their name shows from here
const STILL := {"u_bass": "dance", "u_dance": "dance", "u_table": "sit", "u_stage": "dance", "pound_cage": "sad", "journal": "phone", "crowd_a": "clap", "crowd_c": "clap",
	"crowd_e": "clap", "crowd_g": "wave", "stage": "wave"}  # what one does at these places for a mission

var story: Node
var ones := {}  # who -> see _one()
var staged := {}  # who -> [spot, move], for a scene
var sent := {}  # who -> [spot, move], for an outing or at the flat
var following := {}  # who -> the player they walk with
var riding := {}  # who -> [car's id, seat]
var _for_now := {}  # who -> outfit, for a scene
var _human_now := {}  # who is human for a scene, before the mission makes it last
var _turn := 0


func setup(of: Node) -> void:
	story = of
	for who: String in Folk.WHO:
		if Folk.WHO[who].has("id"):
			ones[who] = _one()


static func _one() -> Dictionary:
	return {"node": null, "at": Vector3.INF, "yaw": 0.0, "spot": "", "move": "idle", "path": [], "speed": 0.0, "act": "", "act_left": 0.0, "worn": "?", "label": null, "think": 0.0, "y": 0.0, "said": 0.0, "shade": 0.0, "here": false}


# An inhabitant ("c12"), who only has a body here for as long as a scene needs them.
static func _passing(who: String) -> bool:
	return who.begins_with("c") and who.substr(1).is_valid_int()


func _body(who: String) -> Node3D:
	var one: Dictionary = ones[who]
	if one.node == null:
		var c: Dictionary = Citizens.one(int(who.substr(1))) if _passing(who) else {}
		var id: String = c.body if not c.is_empty() else story.body_of(who)
		one.node = Cast.make(id)
		if one.node == null:
			return null
		one.node.set_meta("body", id)
		add_child(one.node)
		if not c.is_empty():
			one.node.recolor(Color(c.cloth), Color(c.hair), Color(c.skin) if c.skin != "" else null)
			one.node.scale *= c.size
			if c.hat != "":
				Wear.add(one.node, c.hat, Color(Wear.FOR_PLAYERS[c.hat][1]) if Wear.FOR_PLAYERS.has(c.hat) else Color(c.cloth))
		one.node.set_meta("friend", who)
		var label := Label3D.new()
		label.text = Folk.title(who)
		label.position.y = _tall(one.node) / one.node.scale.y + 0.28
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 40
		label.pixel_size = 0.0034
		label.outline_size = 12
		label.modulate = Color(Folk.person(who).color).lightened(0.35)
		one.node.add_child(label)
		one.label = label
		one.worn = "?"
	return one.node


func is_human(who: String) -> bool:
	return who in story.model.state.human or _human_now.has(who)


# Under everybody's eyes, in a scene: human from now on.
func become_human(who: String) -> void:
	if is_human(who) or not ones.has(who):
		return
	_human_now[who] = true
	change_body(who)
	_there(who)


# Another body for the same character (the human version): made again when next seen.
func change_body(who: String) -> void:
	if ones.has(who) and ones[who].node != null and ones[who].node.get_meta("body") != story.body_of(who):
		ones[who].node.queue_free()
		ones[who].node = null


static func _tall(node: Node3D) -> float:
	var head: Dictionary = node.get_child(0).get_meta("head", {})
	return (head.get("top", 1.8) as float) * node.scale.y


# --- where they are ---

func where(who: String) -> Array:
	if staged.has(who):
		return staged[who]
	if sent.has(who):
		return sent[who]
	var cast: Dictionary = story.model.cast()
	if cast.has(who):
		return [cast[who], STILL.get(cast[who], "idle")]
	var h: float = story.hour()
	if who in story.model.at_home() and (h >= 23.0 or h < 10.0) and not (h >= 2.0 and h < 5.0):
		return [Folk.person(who).home, "idle"]
	return Folk.at_hour(who, h, story.model.state.done)


# In sight, as far as places go: a scene may leave them out of its picture all the same.
func is_here(who: String) -> bool:
	return ones.has(who) and ones[who].node != null and ones[who].here


# Where they stand, INF when they are not in this land.
func at(who: String) -> Vector3:
	if riding.has(who):
		var car: Node3D = story.car(riding[who][0])
		return car.global_position if car != null else Vector3.INF
	return ones[who].at if ones.has(who) and _lands(who) else Vector3.INF


func _lands(who: String) -> bool:
	return following.has(who) or riding.has(who) or Places.land(where(who)[0]) == story.land and where(who)[0] != ""


func head(who: String) -> Vector3:
	return ones[who].node.head()


func forward(who: String) -> Vector3:
	var z: Vector3 = ones[who].node.global_basis.z
	return Vector3(z.x, 0, z.z).normalized()


# The one in front of someone, "".
func near(p: Vector3, ahead: Vector3, reach := 2.6) -> String:
	var best := ""
	var least := reach
	for who: String in ones:
		var node: Node3D = ones[who].node
		if node == null or not node.visible or riding.has(who):
			continue
		var to: Vector3 = node.global_position - p
		to.y = 0.0
		var d := to.length()
		if absf(node.global_position.y - p.y) > 1.6 or d > least:
			continue
		if d > 0.9 and to.normalized().dot(ahead) < 0.35:
			continue
		least = d
		best = who
	return best


# --- told what to do ---

# In a scene: over there, at once.
func stage(who: String, spot: String, move: String) -> void:
	if not ones.has(who):
		if not _passing(who):
			return
		ones[who] = _one()
	staged[who] = [spot, move]
	_put(who, spot, move)
	var one: Dictionary = ones[who]
	if spot.contains("~") and one.at != Vector3.INF:  # one of the points around a place: they look at the players
		var to: Vector3 = story.peer_pos(1) - one.at
		if to != Vector3.INF and Vector2(to.x, to.z).length() > 0.2:
			one.yaw = atan2(to.x, to.z)
	_there(who)


# There for the next picture already.
func _there(who: String) -> void:
	var one: Dictionary = ones[who]
	if one.at == Vector3.INF or not _lands(who):
		return
	var node := _body(who)
	if node != null:
		node.visible = true
		one.here = true
		node.global_position = one.at
		node.rotation.y = one.yaw
		node.play(one.move)


func unstage() -> void:
	staged.clear()
	for who: String in ones.keys():
		if _passing(who):
			if ones[who].node != null:
				ones[who].node.queue_free()
			ones.erase(who)
	for who: String in _for_now:
		if ones.has(who):
			ones[who].worn = "?"
	_for_now.clear()
	if story.model.state.mission != "epiderme":  # over in a moment: they stay so
		var now := _human_now.keys()
		_human_now.clear()
		now.map(change_body)
	for who: String in ones:
		ones[who].act = ""
		ones[who].act_left = 0.0


func wear_for_now(who: String, outfit: String) -> void:
	_for_now[who] = outfit
	if ones.has(who):
		ones[who].worn = "?"


func follow(who: String, peer: int) -> void:
	if not ones.has(who):
		return
	if peer == 0:
		following.erase(who)
		riding.erase(who)
		ones[who].spot = "?"
		return
	if not following.has(who):
		var one: Dictionary = ones[who]
		var p: Vector3 = story.peer_pos(peer)
		if one.at == Vector3.INF or one.at.distance_to(p) > 25.0:
			one.at = _beside(p, story.peer_yaw(peer), ones.keys().find(who))
			one.y = one.at.y
	following[who] = peer
	ones[who].path = []


# Those who walk with this player.
func with(peer: int) -> Array:
	return following.keys().filter(func(who: String) -> bool: return following[who] == peer)


func speaks(who: String, move: String, seconds: float) -> void:
	if ones.has(who):
		ones[who].act = move
		ones[who].act_left = seconds


# Turned towards someone at once, unless they sit.
func turn_to(who: String, p: Vector3) -> void:
	if ones.has(who) and ones[who].move != "sit" and ones[who].node != null:
		var one: Dictionary = ones[who]
		one.yaw = atan2(p.x - one.at.x, p.z - one.at.z)
		one.node.rotation.y = one.yaw


func all_play(move: String) -> void:
	for who: String in staged:
		speaks(who, move, 6.0)


func say(who: String, text: String, seconds := 0.0) -> void:
	if is_here(who):
		story.bubble(ones[who].node, text, seconds if seconds > 0.0 else 1.8 + text.length() * 0.055, _tall(ones[who].node) / ones[who].node.scale.y + 0.32)


func _put(who: String, spot: String, move: String) -> void:
	var one: Dictionary = ones[who]
	one.spot = spot
	one.move = move if move != "" else "idle"
	one.path = []
	one.speed = 0.0
	if spot == "" or not Places.has(spot):
		one.at = Vector3.INF
		return
	one.at = Places.at(spot)
	one.yaw = Places.facing(spot)
	one.y = one.at.y
	if one.node != null:
		one.node.global_position = one.at
		one.node.rotation.y = one.yaw


static func _beside(p: Vector3, yaw: float, k: int) -> Vector3:
	return p + Vector3(0.95 if k % 2 == 0 else -0.95, 0, 0.9 + 0.5 * (k % 3)).rotated(Vector3.UP, yaw)


# --- every frame ---

func show_all(delta: float, eye: Vector3) -> void:
	_turn += 1
	var k := 0
	for who: String in ones:
		k += 1
		var one: Dictionary = ones[who]
		one.act_left = maxf(0.0, one.act_left - delta)
		if riding.has(who):
			_ride(who, delta, eye)
			continue
		if following.has(who):
			var seat: Array = story.fair.seat_of(who)
			if seat.is_empty():
				if one.has("aloft"):
					one.erase("aloft")
					one.at = _beside(Places.at("pier_wheel"), 0.0, k)
				_follow(who, delta, k)
			else:  # in the big wheel, facing the player
				one.aloft = true
				one.at = seat[0]
				one.y = seat[0].y
				one.yaw = seat[1]
				one.move = "sit"
				one.speed = 0.0
				one.path = []
		else:
			_stay(who, delta, eye)
		var near: bool = one.at != Vector3.INF and _lands(who) and one.at.distance_squared_to(eye) < SEEN * SEEN
		one.here = near
		if not near:
			if one.node != null:
				one.node.visible = false
			continue
		var node := _body(who)
		if node == null:
			continue
		node.visible = true
		if one.speed > 0.3 and (_turn + k) % 3 == 0:
			var y: float = story.ground(one.at)
			if y > -INF:
				one.at.y = y
		one.y = lerpf(one.y, one.at.y, minf(1.0, delta * 9.0)) if absf(one.y - one.at.y) < 1.5 else one.at.y
		node.global_position = Vector3(one.at.x, one.y, one.at.z)
		node.rotation.y = lerp_angle(node.rotation.y, one.yaw, minf(1.0, delta * 8.0))
		if one.speed > 0.3:
			node.go(one.speed)
		else:
			node.play(one.act if one.act_left > 0.0 and one.move != "sit" and one.act != "" else one.move)
		_dress(who, delta)
		one.label.visible = not story.scene_on() and one.at.distance_squared_to(eye) < NAMED * NAMED


func _dress(who: String, delta: float) -> void:
	var one: Dictionary = ones[who]
	var worn: String = _for_now.get(who, story.model.state.wear.get(who, ""))
	var dyed: String = story.model.state.dyes.get(who, "")
	if worn + "|" + dyed != one.worn and not _passing(who):
		one.worn = worn + "|" + dyed
		if who in Folk.GIRLS:
			Wear.put(one.node, who, worn, is_human(who), "noel" if story.noel.on and not _human_now.has(who) else "")  # the day it happens, what is left of before must be seen
			Wardrobe.dye(one.node, "" if is_human(who) else dyed)
		else:
			Wear.put(one.node, who, worn)
			if Folk.person(who).has("hat"):
				Wear.add(one.node, Folk.person(who).hat[0], Color(Folk.person(who).hat[1]))
		one.shade = 0.0
	one.node.light(story.place(), 1.0 if one.move != "sit" or story.fair.seat_of(who).is_empty() else 2.0, delta)  # the lamps of the big wheel
	one.shade -= delta
	if one.shade <= 0.0:
		one.shade = 0.4
		Wear.shade_at(one.node, story.place())


# At their place, or on their way to the next one.
func _stay(who: String, delta: float, eye: Vector3) -> void:
	var one: Dictionary = ones[who]
	var w := where(who)
	if w[0] != one.spot:
		var before: Vector3 = one.at
		if w[0] == "" or not Places.has(w[0]) or Places.land(w[0]) != story.land or before == Vector3.INF or one.spot in ["", "?"] and before == Vector3.INF:
			_put(who, w[0], w[1])
			return
		var to: Vector3 = Places.at(w[0])
		if before.distance_to(eye) > 60.0 and to.distance_to(eye) > 60.0 or before.distance_to(to) < 0.6:
			_put(who, w[0], w[1])
			return
		one.spot = w[0]
		one.move = w[1]
		one.path = story.way(before, to)
		if one.path.is_empty():
			_put(who, w[0], w[1])
			return
	one.move = w[1] if w[1] != "" else "idle"
	if one.path.is_empty():
		one.speed = 0.0
		return
	if one.at.distance_to(eye) > 75.0:  # nobody looks: they are there already
		_put(who, w[0], w[1])
		return
	_along(one, 1.75, delta)
	if one.path.is_empty():
		_put(who, w[0], w[1])


func _along(one: Dictionary, speed: float, delta: float) -> void:
	var step := speed * delta
	one.speed = speed
	while step > 0.0 and not one.path.is_empty():
		var to: Vector3 = one.path[0]
		var gap := Vector2(to.x - one.at.x, to.z - one.at.z)
		var d := gap.length()
		if d > 0.03:
			one.yaw = atan2(gap.x, gap.y)
		if d > step:
			one.at.x += gap.x / d * step
			one.at.z += gap.y / d * step
			step = 0.0
		else:
			one.at.x = to.x
			one.at.z = to.z
			step -= d
			one.path.pop_front()


# Behind the player they walk with, around what is in the way.
func _follow(who: String, delta: float, k: int) -> void:
	var one: Dictionary = ones[who]
	var peer: int = following[who]
	var p: Vector3 = story.peer_pos(peer)
	if p == Vector3.INF or story.fair.carries(peer) and one.at != Vector3.INF:  # there is no room for them up there
		one.speed = 0.0
		one.move = "idle"
		return
	if one.at == Vector3.INF or one.at.distance_to(p) > 32.0:
		one.at = _beside(p, story.peer_yaw(peer), k)
		one.y = one.at.y
		one.path = []
	var flat := Vector2(p.x - one.at.x, p.z - one.at.z)
	var gap := flat.length()
	one.move = "idle"
	if gap < 1.9 + 0.35 * (k % 3) or gap < 3.2 and one.speed <= 0.0:
		one.speed = 0.0
		one.path = []
		if gap > 0.3:
			one.yaw = atan2(flat.x, flat.y)
		return
	one.think -= delta
	if one.think <= 0.0 or one.path.is_empty():
		one.think = 0.5
		one.path = [p] if story.clear(one.at, p) else story.way(one.at, p)
		if one.path.is_empty():
			one.path = [p]
	_along(one, clampf(gap * 1.1, 1.5, 6.6), delta)


func _ride(who: String, delta: float, eye: Vector3) -> void:
	var car: Node3D = story.car(riding[who][0])
	var one: Dictionary = ones[who]
	if car == null:
		return
	one.at = car.global_position
	one.y = one.at.y
	one.yaw = car.rotation.y + PI
	one.speed = 0.0
	var seen: bool = Car.KINDS[car.kind].has("open") and car.global_position.distance_squared_to(eye) < 60.0 * 60.0
	if one.node == null and not seen:
		return
	var node := _body(who)
	if node == null:
		return
	node.visible = seen
	one.here = seen
	one.label.visible = false
	if seen:
		node.play("drive" if riding[who][1] == 0 else "sit")
		node.global_transform = (car.seat_place(riding[who][1], 0.6 * node.scale.y) as Transform3D).scaled_local(node.scale)
		_dress(who, delta)
