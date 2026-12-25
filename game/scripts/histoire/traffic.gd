extends Node3D
# The cars of the streets. The host drives them: each follows its lane, slows down for what is ahead, gives
# way at the crossings (one car at a time) and stops for people, impatiently. They keep to the
# surroundings of the players: one that is too far away comes back round another corner. The other
# machines are told where they are a few times a second (pack, unpack).

const Car := preload("res://scripts/histoire/car.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Sound := preload("res://scripts/sound.gd")
const FAR := 135.0  # metres from every player: it goes elsewhere
const NEAR := 48.0  # it does not appear nearer than this
const PAINTS := ["#c9ced6", "#e8d9a0", "#d9665b", "#5b9bd9", "#8bc59a", "#f0f0ee", "#3d4452", "#e89ab0", "#b48ce0", "#e8a860"]
const CRUISE := 10.5
const SLOW := 5.0

var story: Node
var cars: Array[Car] = []
var minds: Array[Dictionary] = []
var many := 22
var calm := false  # after hours: hardly anyone drives
var _taken := {}  # junction -> the car that goes through it
var _rng := RandomNumberGenerator.new()
var _turn := 0


func setup(of: Node, count: int) -> void:
	story = of
	many = count
	_rng.seed = 5
	for k in many:
		var what: String = ["berline", "break", "berline", "taxi", "berline", "break", "camionnette"][k % 7]
		var car := Car.new()
		car.id = k
		car.name = "Trafic%d" % k
		car.setup(what, Color("#f2c230") if what == "taxi" else Color(PAINTS[_rng.randi() % PAINTS.size()]))
		car.mode = Car.TRAFFIC
		car.position = Vector3(0, -50, 0)
		car.visible = false
		add_child(car)
		cars.append(car)
		minds.append({"path": PackedVector2Array(), "k": 0, "speed": 0.0, "stuck": 0.0, "hold": 0.0, "push": Vector2.ZERO, "aside": 0.0, "from": Vector2i.ZERO, "way": Vector2i.ZERO, "bend": 0, "straight": true, "gone": true})


# How many cars are out at this hour.
func _wanted() -> int:
	var h: float = story.hour()
	if h >= 2.0 and h < 6.0:
		return many / 5
	if h >= 22.0 or h < 2.0:
		return many / 2
	return many


func drive(delta: float) -> void:
	var eyes: Array[Vector3] = story.eyes()
	if eyes.is_empty():
		return
	_turn += 1
	var out := _wanted()
	for k in many:
		var m := minds[k]
		var car := cars[k]
		if m.gone:
			if k < out and (_turn + k * 7) % 20 == 0:
				_enter(k, eyes)
			continue
		if (_turn + k) % 15 == 0:
			var near := INF
			for e in eyes:
				near = minf(near, Roads.flat(e).distance_to(Roads.flat(car.global_position)))
			if near > FAR or k >= out and near > 70.0:
				_leave(k)
				continue
		_advance(k, delta)


func _leave(k: int) -> void:
	minds[k].gone = true
	cars[k].visible = false
	cars[k].global_position = Vector3(0, -50, 0)
	for j: Vector2i in _taken.keys():
		if _taken[j] == k:
			_taken.erase(j)


# Somewhere on a lane around the players, not under their eyes.
func _enter(k: int, eyes: Array[Vector3], anywhere := false) -> void:
	var from := Roads.flat(eyes[_rng.randi() % eyes.size()])
	var all := Roads.junctions()
	for attempt in 12:
		var j := all[_rng.randi() % all.size()]
		var ways := Roads.ways(j)
		var d := ways[_rng.randi() % ways.size()]
		var lane := Roads.lane(j, d)
		var at := lane[0].lerp(lane[1], _rng.randf_range(0.05, 0.75))
		var away := INF
		for e in eyes:
			away = minf(away, at.distance_to(Roads.flat(e)))
		if away < (20.0 if anywhere else NEAR) or at.distance_to(from) > FAR - 15.0:
			continue
		if away < 80.0 and not anywhere and story.sees(Vector3(at.x, 1.0, at.y)):
			continue
		var free := true
		for o in many:
			if o != k and not minds[o].gone and Roads.flat(cars[o].global_position).distance_to(at) < 12.0:
				free = false
		if not free:
			continue
		var m := minds[k]
		m.from = j
		m.way = d
		m.path = PackedVector2Array([at, lane[1]])
		m.bend = 0
		m.k = 1
		m.speed = CRUISE * 0.8
		m.stuck = 0.0
		m.hold = 0.0
		m.push = Vector2.ZERO
		m.aside = 0.0
		m.gone = false
		var car := cars[k]
		car.visible = true
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Vector3(at.x, 0.0, at.y))
		car.tilt = Vector2.ZERO
		return


func _advance(k: int, delta: float) -> void:
	var m := minds[k]
	var car := cars[k]
	var here: Vector2 = Roads.flat(car.global_position) - m.push - Roads.right(_heading(car)) * m.aside
	var path: PackedVector2Array = m.path
	var want := CRUISE
	if m.k < m.bend:  # in the crossing
		want = CRUISE * 0.8 if m.straight else SLOW
	else:
		_free(m.from, k)
		var left: float = here.distance_to(path[m.k])  # to the next one
		if left < 14.0:
			want = lerpf(SLOW, CRUISE, clampf(left / 14.0, 0.0, 1.0))
		if left < 5.5 and not _may_pass(k):
			want = minf(want, maxf(0.0, (left - 1.5) * 1.4))
	# what is ahead
	var ahead := _heading(car)
	var gap := INF
	var alive := false  # someone, not a car that is parked in the way
	for o in many:
		if o == k or minds[o].gone:
			continue
		var g := _gap(here, ahead, Roads.flat(cars[o].global_position), 1.5)
		if g < gap and _heading(cars[o]).dot(ahead) > -0.3:
			gap = g
	for thing: Array in story.in_the_way():  # [Vector2, half width, does it move]
		var g := _gap(here, ahead, thing[0], thing[1])
		if g < gap:
			gap = g
			alive = thing[2]
	if gap < 16.0 and m.aside > -1.0:
		want = minf(want, maxf(0.0, (gap - 5.2) * 1.1))
	if m.hold > 0.0:
		m.hold -= delta
		want = 0.0
	m.speed = move_toward(m.speed, want, (11.0 if want < m.speed else 3.6) * delta)
	m.stuck = m.stuck + delta if gap < 7.0 and m.speed < 0.4 else maxf(0.0, m.stuck - delta * 2.0)
	if m.stuck > 2.2 and _rng.randf() < delta * 0.45:
		story.tell("horn", [k])
	var around: float = -3.3 if (m.stuck > 5.0 or (m.aside < -0.2 and gap < 11.0)) and not alive and m.k >= m.bend else 0.0
	m.aside = move_toward(m.aside, around, 2.4 * delta)
	if m.aside < -0.4:
		m.speed = maxf(m.speed, 2.6)
	m.push = m.push.move_toward(Vector2.ZERO, 1.2 * delta)
	var step: float = m.speed * delta
	while step > 0.0 and m.k < path.size():
		var d: float = here.distance_to(path[m.k])
		if d > step:
			here = here.move_toward(path[m.k], step)
			step = 0.0
		else:
			here = path[m.k]
			step -= d
			m.k += 1
	if m.k >= path.size():
		_next_lane(k)
		path = m.path
	var to: Vector2 = path[m.k] - here
	if to.length() > 0.05:
		var yaw := atan2(-to.x, -to.y)
		car.rotation.y = lerp_angle(car.rotation.y, yaw, minf(1.0, delta * 7.0))
		car.steer = clampf(-angle_difference(car.rotation.y, yaw) * 2.0, -1.0, 1.0)
	var at: Vector2 = here + m.push + Roads.right(_heading(car)) * m.aside
	car.global_position = Vector3(at.x, 0.0, at.y)
	if _on_kerb(at, _heading(car)):
		car.off_road = true
		car.lie(minf(1.0, delta * 12.0))
	else:
		car.off_road = false
		car.tilt = car.tilt.lerp(Vector2.ZERO, minf(1.0, delta * 12.0))
	car.braking = want < m.speed - 0.5 or m.speed < 0.2
	car.speed = m.speed
	car._dress(delta)


static func _heading(car: Car) -> Vector2:
	return Vector2(-car.global_basis.z.x, -car.global_basis.z.z).normalized()


# Pushed aside by somebody, it has two wheels on the pavement.
static func _on_kerb(at: Vector2, way: Vector2) -> bool:
	var from_middle := Vector2(fposmod(at.x, Roads.T), fposmod(at.y, Roads.T)) - Vector2.ONE * Roads.T / 2.0
	return absf(from_middle.y if absf(way.x) > absf(way.y) else from_middle.x) > 3.6


# Metres to something ahead, INF when it is not in the way.
static func _gap(here: Vector2, ahead: Vector2, at: Vector2, half: float) -> float:
	var to := at - here
	var along := to.dot(ahead)
	if along < 0.5 or along > 18.0 or absf(to.cross(ahead)) > 0.95 + half:
		return INF
	return along


func _free(j: Vector2i, k: int) -> void:
	if _taken.get(j, -1) == k:
		_taken.erase(j)


# One car at a time in a crossing.
func _may_pass(k: int) -> bool:
	var m := minds[k]
	var j := Roads.next(m.from, m.way)
	var who: int = _taken.get(j, -1)
	if who == k:
		return true
	if who >= 0 and not minds[who].gone and Roads.flat(cars[who].global_position).distance_to(Roads.at(j)) < 16.0:
		return false
	_taken[j] = k
	return true


# At the end of its lane, a car already knows where it goes: the bend and the lane after it.
func _next_lane(k: int) -> void:
	var m := minds[k]
	var j := Roads.next(m.from, m.way)
	var ways := Roads.ways(j).filter(func(d: Vector2i) -> bool: return d != -m.way)
	var turn: Vector2i = ways[_rng.randi() % ways.size()] if not ways.is_empty() else -m.way
	var path := Roads.bend(j, m.way, turn)
	m.bend = path.size()
	m.straight = turn == m.way
	path.append(Roads.lane(j, turn)[1])
	m.path = path
	m.k = 0
	m.from = j
	m.way = turn


# Hit by a player's car: it is pushed aside and stops, for a moment.
func bump(k: int, push: Vector2) -> void:
	if k < 0 or k >= many or minds[k].gone:
		return
	minds[k].push = (minds[k].push + push.limit_length(1.6)).limit_length(2.6)
	minds[k].speed = 0.0
	minds[k].hold = 3.0


# A player takes it: it leaves the traffic.
func give(k: int) -> void:
	_leave(k)


# --- told to the other machines: seven bytes each ---

func pack(into: StreamPeerBuffer) -> void:
	into.put_u8(many)
	for k in many:
		var car := cars[k]
		var here: bool = not minds[k].gone
		into.put_u16(clampi(int(car.global_position.x * 100.0), 0, 65535) if here else 0)
		into.put_u16(clampi(int(car.global_position.z * 100.0), 0, 65535) if here else 0)
		into.put_u8(int(fposmod(car.rotation.y, TAU) / TAU * 256.0) & 255)
		into.put_u8(clampi(int(car.speed * 8.0), 0, 127) | (128 if car.braking else 0))


func unpack(from: StreamPeerBuffer) -> void:
	var count := from.get_u8()
	for k in count:
		var x := from.get_u16() / 100.0
		var z := from.get_u16() / 100.0
		var yaw := from.get_u8() / 256.0 * TAU
		var s := from.get_u8()
		if k >= many:
			continue
		var car := cars[k]
		if x == 0.0:
			car.visible = false
			car.mode = Car.TRAFFIC
			car.global_position = Vector3(0, -50, 0)
			continue
		car.visible = true
		car.mode = Car.FAR
		car.off_road = _on_kerb(Vector2(x, z), Vector2(-sin(yaw), -cos(yaw)))
		car.told([Vector3(x, 0.0, z), yaw, (s & 127) / 8.0, 0.0, 1 if s & 128 else 0])


func light(town: Node3D, delta: float, eye: Vector3) -> void:
	for car in cars:
		if car.visible and car.global_position.distance_squared_to(eye) < 150.0 * 150.0:
			car.light(town, delta)
