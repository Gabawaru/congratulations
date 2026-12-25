extends Node3D
# The big wheel of the pier. It turns day and night, its lamps go on with those of the streets, and it takes people for a
# turn: whoever pays, the player who sits down with them, or the friend who walks with them. On everyone's screen it is at
# the same angle from the moment somebody boards.

const Car := preload("res://scripts/histoire/car.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Sound := preload("res://scripts/sound.gd")

const FOOT := "pier_wheel"
const SIZE := 0.9  # of the wheel: its lowest cabin clears the platform
const RIM := 10.4 * SIZE  # where the cabins hang
const CABINS := 12
const TURN := 60.0  # seconds
const PRICE := 5
const FLOOR := 1.95  # of a cabin, under the point it hangs from
const SEAT := 0.55  # on each side of its middle

var story: Node3D
var cabin := -1  # the one this player is in
var _side := 0
var _left := 0.0  # seconds before this player is down again
var _said := false
var _aboard := {}  # player -> [cabin, side]
var _angle := 0.0
var _hub := Vector3.ZERO
var _wheel: Node3D
var _cabins: Array[Node3D] = []
var _light_left := 0.0
var _was_third := false


func setup(of: Node3D) -> void:
	story = of
	for s: Array in story.town.data.signs:
		if s[0] == "wheel":
			_hub = s[1]
	_wheel = Car.thing("grande_roue")
	_wheel.scale = Vector3(SIZE, SIZE, 1.0)
	add_child(_wheel)
	for k in CABINS:
		var c := Car.thing("cabine")
		add_child(c)
		_cabins.append(c)
	_turn(0.0)


# Where a cabin hangs.
func _hook(k: int) -> Vector3:
	var a := _angle + TAU * k / CABINS
	return _hub + Vector3(cos(a), sin(a), 0.0) * RIM


func _seat(k: int, side: int) -> Vector3:
	return _hook(k) + Vector3(SEAT if side == 1 else -SEAT, 0.05 - FLOOR, 0.0)


# How far from the bottom, in radians: a little more each second once it is past.
func _past(k: int) -> float:
	return wrapf(_angle + TAU * k / CABINS + PI / 2.0, -PI, PI)


func _turn(delta: float) -> void:
	_angle = wrapf(_angle + TAU / TURN * delta, 0.0, TAU)
	_wheel.position = _hub
	_wheel.rotation.z = _angle
	for k in CABINS:
		_cabins[k].position = _hook(k)
		_cabins[k].rotation.z = sin(_angle * 9.0 + k * 1.7) * 0.025


# Every machine, every frame.
func draw(delta: float) -> void:
	visible = story.town.visible
	_turn(delta)
	_light_left -= delta
	if _light_left <= 0.0 and visible:
		_light_left = 0.5
		for node: MeshInstance3D in _cabins + [_wheel]:
			Car.light_thing(node, story.town, node.position)
			Car.look(node).set_shader_parameter("shining", 2.0 if story.town.night > 0.35 else 0.0)
	if cabin < 0:
		return
	_left -= delta
	story.player.global_position = _seat(cabin, _side)
	story.player.velocity = Vector3.ZERO
	story.pose = "sit"
	if _left < TURN * 0.55 and not _said:
		_said = true
		story.ask("wheel_top", [])
	if _left <= 0.0:
		_left = INF
		story.ask("wheel_off", [true])


# --- who sits where ---

func carries(id: int) -> bool:
	return _aboard.has(id)


# The friend who sits in front of the player they walk with: [where, the way they face], [] when they stay below.
func seat_of(who: String) -> Array:
	var id: int = story.friends.following.get(who, 0)
	if not _aboard.has(id) or story.friends.with(id)[0] != who:
		return []
	var k: int = _aboard[id][0]
	var side: int = 1 - int(_aboard[id][1])
	if _aboard.values().has([k, side]):
		return []
	return [_seat(k, side), -PI / 2.0 if side == 1 else PI / 2.0]


# --- host ---

# "wheel": to board. "wheel_top": halfway. "wheel_off": down again, by themself or because the turn is over.
func asked(kind: String, args: Array, id: int) -> bool:
	match kind:
		"wheel":
			if _aboard.has(id) or story.scene_on():
				return true
			if story.heat.stars > 0:
				story.tell("toast", ["« Pas avec la Brigade aux fesses. » Le forain est formel.", ""], id)
			elif story.model.pay(PRICE):
				story.tell("wheel", [id] + _free())
		"wheel_top":
			var with: Array = story.friends.with(id) if _aboard.has(id) else []
			if not with.is_empty() and not seat_of(with[0]).is_empty():
				story.tell("says", [with[0], Folk.WHEEL.get(with[0], "On voit tout, d'ici.")])
				if story.model.state.today.get("wheel_" + with[0], 0) == 0:
					story.model.count("wheel_" + with[0], 1)
					story.model.state.stats.erase("wheel_" + with[0])
					story.model.like(story.name_of(id), with[0], 3)
		"wheel_off":
			if _aboard.has(id):
				story.tell("wheel", [id, -1, 0, _angle])
				if args[0]:
					story.count("rides", 1, id)
					story.gain(0, 5)
		_:
			return false
	return true


# The cabin to board: the one where a player has just sat down alone, else the empty one nearest to the ground.
func _free() -> Array:
	var best := [0, 0, _angle]
	var least := INF
	for k in CABINS:
		var taken := []
		for id: int in _aboard:
			if _aboard[id][0] == k:
				taken.append(_aboard[id][1])
				if not story.friends.with(id).is_empty():
					taken.append(1 - int(_aboard[id][1]))
		var far := absf(_past(k))
		if taken.size() == 1 and far < 0.7:
			return [k, 1 - int(taken[0]), _angle]
		if taken.is_empty() and far < least:
			least = far
			best = [k, 0, _angle]
	return best


func catch_up(id: int) -> void:
	for who: int in _aboard:
		story.tell("wheel", [who, _aboard[who][0], _aboard[who][1], _angle], id)


# --- everyone ---

func told(kind: String, args: Array) -> bool:
	if kind != "wheel":
		return false
	var id: int = args[0]
	_angle = args[3]
	if args[1] < 0:
		_aboard.erase(id)
		if id == story.me():
			_get_off(true)
		return true
	_aboard[id] = [args[1], args[2]]
	if id == story.me():
		cabin = args[1]
		_side = args[2]
		_left = TURN - _past(cabin) / TAU * TURN
		_said = false
		story.ui.fade(0.7, "")
		story.crouched = false
		story.arms.put_away()
		_was_third = story.player.third_person
		if _was_third:
			story.player.toggle_view()
		story.player.set_physics_process(false)
		story.player.rotation.y = 0.45 if _side == 1 else -0.45  # towards the town
		story.player.head.rotation.x = 0.0
		Sound.play("car_door", -8.0)
		story.ui.toast("Un tour complet. « Gardez les bras, les jambes et les câbles à l'intérieur. »", "")
	return true


# This player leaves the cabin, for the foot of the wheel or because something puts them elsewhere (story.place_player).
func _get_off(to_the_foot: bool) -> void:
	if cabin < 0:
		return
	cabin = -1
	story.pose = ""
	story.player.set_physics_process(true)
	if _was_third and not story.player.third_person:
		story.player.toggle_view()
	if to_the_foot:
		story.ui.fade(0.7, "")
		story.place_player(Places.at(FOOT), Places.facing(FOOT))


func put_elsewhere() -> void:
	if cabin >= 0:
		_get_off(false)
		story.ask("wheel_off", [false])


func gone(id: int) -> void:
	_aboard.erase(id)
