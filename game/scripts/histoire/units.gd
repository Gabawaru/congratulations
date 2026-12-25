extends Node3D
# Those who are there for the game and not for their own life: the Brigade and its vans, the Fusibles, the admirers of
# a star, the guards and owners of the places one burgles, the colleagues abroad, the hunters of a red night, the
# rivals of a race. The host moves them (live) and tells the others (pack, unpack); every machine shows them.

const Cast := preload("res://scripts/nuit/cast.gd")
const Car := preload("res://scripts/histoire/car.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Sound := preload("res://scripts/sound.gd")

const BODIES := ["agent-h", "agent-f", "fusible-1", "fusible-2", "fusible-3", "collegue-1", "collegue-2", "patron", "passante-2", "passant-3", "passante-5", "passant-6", "endo", "padoru", "dr_livesey", "maud"]
const MOVES := ["idle", "walk", "run", "aim", "down", "sit", "talk", "phone", "wave", "clap", "hands_up", "dance"]  # sixteen at most, and in this order: told by their number
const ROLES := ["agent", "fusible", "fan", "guard", "owner", "colleague", "boss", "hunter", "client"]  # client: at the bar (jobs.gd), in the Underground (club.gd), or anyone who only stands there (events.gd)
const SEES := {"agent": [15.0, 62.0], "fusible": [30.0, 180.0], "fan": [40.0, 180.0], "guard": [9.0, 34.0], "owner": [7.0, 40.0], "colleague": [6.5, 30.0], "boss": [11.0, 34.0], "hunter": [22.0, 80.0]}  # metres, degrees each side
# Whose voice each body has (voices.gd). The little machine has none: it babbles.
const VOICES := {"agent-h": "agent", "agent-f": "agente", "dr_livesey": "livesey", "maud": "maud", "endo": "endo", "passante-2": "manteaux", "passante-5": "inspectrice", "passant-6": "chapeau", "passant-3": "rue_m3",
	"fusible-1": "fusible_m", "fusible-2": "fusible_f", "fusible-3": "fusible_m", "collegue-1": "rue_m1", "collegue-2": "rue_f1", "patron": "rue_m3"}
const EYE := {"colleague": 1.2, "boss": 1.65, "guard": 1.6, "owner": 1.6}
const SEEN := 75.0
const VANS := 5
const FIRST_VAN := 300

signal caught(peer: int, by: Dictionary)  # an agent, a hunter or an admirer reached someone
signal spotted(peer: int, by: Dictionary)  # a guard has seen someone for long enough
signal shot(by: Dictionary, peer: int, hit: bool)

var story: Node
var ones: Array[Dictionary] = []
var vans: Array[Dictionary] = []  # {car, on, path, k, speed, role, after, block, out, turn, points, at_point, done}
var watch := true  # host: the guards look
var blind := 0.0  # seconds the cameras stay blind
var _next := 1
var _nodes := {}  # id -> node
var _cones := {}  # id -> mesh
var _cone_look: StandardMaterial3D
var _turn := 0
var _rng := RandomNumberGenerator.new()


func setup(of: Node) -> void:
	story = of
	_rng.randomize()
	for k in VANS:
		var car := Car.new()
		car.id = FIRST_VAN + k
		car.name = "Unite%d" % k
		car.setup("bar" if k < 3 else ["berline", "cabriolet"][k - 3], Color("#e8eef4") if k < 3 else [Color("#8a5fc9"), Color("#4cb8b8")][k - 3])
		car.mode = Car.TRAFFIC
		car.off_road = true
		car.position = Vector3(0, -50, 0)
		car.visible = false
		add_child(car)
		vans.append({"car": car, "on": false, "path": PackedVector2Array(), "k": 0, "speed": 0.0, "role": "", "after": 0, "block": 0.0, "out": false, "think": 0.0, "points": [], "at_point": 0, "top": 15.0, "horn": 0.0})


# --- on foot (host) ---

# Someone more, there. patrol: places they go round to; without any, they stand (or run after somebody, depending on the role).
func add(role: String, at: Vector3, yaw := 0.0, body := "", patrol: Array = [], move := "idle") -> Dictionary:
	if body == "":
		body = {"agent": BODIES[_rng.randi() % 2], "fusible": BODIES[2 + _rng.randi() % 3], "fan": BODIES[8 + _rng.randi() % 4], "guard": "agent-h", "owner": BODIES[8 + _rng.randi() % 4], "colleague": BODIES[5 + _rng.randi() % 2],
			"boss": "patron", "hunter": BODIES[12 + _rng.randi() % 3]}[role]
	var one := {"id": _next, "role": role, "body": body, "at": at, "yaw": yaw, "home": yaw, "speed": 0.0, "move": move, "still": move, "stun": 0.0, "path": [], "patrol": patrol, "leg": 0, "wait": _rng.randf_range(0.0, 1.5), "alert": 0.0, "after": 0,
		"think": _rng.randf() * 0.5, "aim": 0.0, "touch": 0.0, "lost": 0.0, "camera": false}
	_next = _next % 250 + 1
	ones.append(one)
	return one


# A camera: it turns from side to side, and what it sees is seen.
func camera(at: Vector3, yaw: float) -> Dictionary:
	var one := add("guard", at, yaw, "agent-h")
	one.camera = true
	return one


func remove(one: Dictionary) -> void:
	ones.erase(one)


func clear(role := "") -> void:
	ones = ones.filter(func(o: Dictionary) -> bool: return role != "" and o.role != role)


func count(role: String) -> int:
	return ones.filter(func(o: Dictionary) -> bool: return o.role == role).size()


func bodies() -> Array:
	return _nodes.values()


func by_id(id: int) -> Dictionary:
	for o in ones:
		if o.id == id:
			return o
	return {}


# One of them says something. lines: what each voice has to say of it (VOICES), or each body for those who have none.
func says(one: Dictionary, lines: Dictionary, r: int) -> String:
	var mine: Array = lines.get(VOICES.get(one.body, one.body), [])
	if mine.is_empty():
		return ""
	story.tell("unit_says", [one.id, mine[r % mine.size()]])
	return mine[r % mine.size()]


func stun(one: Dictionary, seconds: float) -> void:
	one.stun = maxf(one.stun, seconds)
	one.move = "down"
	one.speed = 0.0
	one.alert = 0.0
	one.aim = 0.0


# Does this one see that player? In the cone, near enough, and nothing between them. Crouched people are lower.
func _sees(o: Dictionary, peer: int) -> bool:
	var how: Array = SEES[o.role]
	var p: Vector3 = story.peer_pos(peer)
	if p == Vector3.INF or story.crime.tucked(peer) or story.jobs.looks_busy(peer):
		return false
	var low: bool = story.peer_low(peer)
	var eye: Vector3 = o.at + Vector3.UP * (float(EYE.get(o.role, 1.6)) if not o.camera else 0.0)
	var to := p + Vector3.UP * (0.75 if low else 1.45) - eye
	var flat := Vector3(to.x, 0, to.z)
	var far: float = how[0] * (0.62 if low else 1.0) * (0.8 if "chaussures" in story.model.state.tools and o.role in ["guard", "owner"] else 1.0)
	if flat.length() > far or absf(to.y) > 3.5:
		return false
	if flat.length() > 1.0 and flat.normalized().dot(Vector3(sin(o.yaw), 0, cos(o.yaw))) < cos(deg_to_rad(how[1])):
		return false
	return story.free_line(eye, eye + to)


func live(delta: float) -> void:
	_turn += 1
	blind = maxf(0.0, blind - delta)
	for o in ones.duplicate():
		if o.stun > 0.0:
			o.stun -= delta
			if o.stun <= 0.0:
				o.move = o.still
			continue
		if o.camera:
			o.yaw = o.home + sin(Time.get_ticks_msec() / 1000.0 * 0.6 + o.id) * 0.8
			if blind <= 0.0:
				_look(o, delta)
			continue
		match o.role:
			"agent":
				_chase(o, delta, 5.2 + 0.3 * story.heat.stars, 1.25)
			"hunter":
				_chase(o, delta, 4.7, 1.2)
			"fan":
				_chase(o, delta, o.get("fast", 3.6), 1.3)
			"client":
				if not o.path.is_empty():
					_along(o, o.get("fast", 1.4), delta)
				elif o.speed > 0.0:
					_stop(o)
			"fusible":
				_fight(o, delta)
			_:
				if o.get("asleep", false):
					continue
				if o.get("hunts", false):  # a guard who has seen someone
					_chase(o, delta, 4.0, 1.1)
				else:
					_round(o, delta)
					_look(o, delta)
	for v in vans:
		if v.on:
			_drive(v, delta)


# The player this one is after: the one told, else the nearest on foot (or in a car, for the Brigade).
func _prey(o: Dictionary) -> int:
	if o.after != 0 and story.peer_pos(o.after) != Vector3.INF and not story.is_out(o.after):
		return o.after
	var best := 0
	var least := 90.0
	for id: int in story.peers:
		var p: Vector3 = story.peer_pos(id)
		if p != Vector3.INF and not story.is_out(id) and p.distance_to(o.at) < least:
			least = p.distance_to(o.at)
			best = id
	return best


func _chase(o: Dictionary, delta: float, fast: float, reach: float) -> void:
	var id := _prey(o)
	var to: Vector3 = o.goal if o.has("goal") else story.peer_pos(id) if id != 0 else Vector3.INF
	if to == Vector3.INF or story.scene_on():
		_stop(o)
		return
	var gap := Vector2(to.x - o.at.x, to.z - o.at.z).length()
	if gap < reach and absf(to.y - o.at.y) < 2.0:
		_stop(o)
		o.touch += delta
		if o.touch > (0.35 if o.role != "agent" else 0.7):
			o.touch = -2.0
			caught.emit(id, o)
		return
	o.touch = minf(o.touch + delta, 0.0) if o.touch < 0.0 else 0.0
	o.think -= delta
	if o.think <= 0.0 or o.path.is_empty():
		o.think = 0.45 + _rng.randf() * 0.25
		o.path = [to] if story.clear(o.at, to) else story.way(o.at, to)
		if o.path.is_empty():
			o.path = [to]
	_along(o, fast if gap > 2.0 else fast * 0.8, delta)


func _stop(o: Dictionary) -> void:
	o.speed = 0.0
	o.path = []
	o.move = o.still


func _along(o: Dictionary, speed: float, delta: float) -> void:
	var step := speed * delta
	o.speed = speed
	o.move = "run" if speed > 2.6 else "walk"
	while step > 0.0 and not o.path.is_empty():
		var to: Vector3 = o.path[0]
		var gap := Vector2(to.x - o.at.x, to.z - o.at.z)
		var d := gap.length()
		if d > 0.03:
			o.yaw = lerp_angle(o.yaw, atan2(gap.x, gap.y), minf(1.0, delta * 9.0))
		if d > step:
			o.at.x += gap.x / d * step
			o.at.z += gap.y / d * step
			step = 0.0
		else:
			o.at.x = to.x
			o.at.z = to.z
			step -= d
			o.path.pop_front()
	if (_turn + int(o.id)) % 5 == 0:
		var y: float = story.ground(o.at)
		if y > -INF:
			o.at.y = y


# At a distance, one shot now and then; the arm goes up first, so that one can move away.
func _fight(o: Dictionary, delta: float) -> void:
	var id := _prey(o)
	var to: Vector3 = story.peer_pos(id) if id != 0 else Vector3.INF
	if to == Vector3.INF or story.scene_on():
		_stop(o)
		return
	var gap := Vector2(to.x - o.at.x, to.z - o.at.z).length()
	var sees: bool = gap < 26.0 and story.free_line(o.at + Vector3.UP * 1.5, to + Vector3.UP * 1.2)
	if o.aim > 0.0:
		o.aim -= delta
		o.move = "aim"
		o.speed = 0.0
		o.yaw = lerp_angle(o.yaw, atan2(to.x - o.at.x, to.z - o.at.z), minf(1.0, delta * 7.0))
		if o.aim <= 0.0:
			var speed: float = story.peer_speed(id)
			var chance := clampf(0.85 - gap * 0.02 - speed * 0.075, 0.08, 0.8) if sees else 0.0
			shot.emit(o, id, _rng.randf() < chance)
			o.wait = _rng.randf_range(1.4, 3.0)
		return
	o.wait -= delta
	if sees and gap < 17.0:
		if o.wait <= 0.0:
			o.aim = 0.85
			return
		if gap > 6.0 and int(o.id) % 2 == 0:  # some keep still, some come closer
			o.path = [to]
			_along(o, 1.6, delta)
		else:
			_stop(o)
			o.yaw = lerp_angle(o.yaw, atan2(to.x - o.at.x, to.z - o.at.z), minf(1.0, delta * 5.0))
		return
	if gap < 80.0:
		o.think -= delta
		if o.think <= 0.0 or o.path.is_empty():
			o.think = 0.7
			o.path = story.way(o.at, to)
			if o.path.is_empty():
				o.path = [to]
		_along(o, 3.9, delta)
	else:
		_stop(o)


# From one place of their round to the next, with a look around.
func _round(o: Dictionary, delta: float) -> void:
	if o.alert > 0.05:  # something moved over there
		o.speed = 0.0
		if o.move in ["walk", "run"]:
			o.move = "idle"
		return
	if o.patrol.is_empty():
		o.yaw = o.home + sin(Time.get_ticks_msec() / 1000.0 * 0.5 + o.id * 1.7) * (0.5 if o.role != "colleague" else 0.75)
		o.move = o.still
		return
	if o.wait > 0.0:
		o.wait -= delta
		o.speed = 0.0
		o.move = "idle"
		return
	if o.path.is_empty():
		o.leg = (o.leg + 1) % o.patrol.size()
		o.path = [o.patrol[o.leg]] if story.clear(o.at, o.patrol[o.leg]) else story.way(o.at, o.patrol[o.leg])
	o.hurry = maxf(0.0, o.get("hurry", 0.0) - delta)  # they heard something (crime.gd)
	_along(o, 2.5 if o.hurry > 0.0 else 1.7 if o.role == "boss" else 1.5, delta)
	if o.path.is_empty():
		o.wait = _rng.randf_range(0.8, 2.6)


func _look(o: Dictionary, delta: float) -> void:
	if not watch or story.scene_on():
		o.alert = 0.0
		return
	var seen := 0
	for id: int in story.peers:
		if not story.is_out(id) and _sees(o, id):
			seen = id
	if seen != 0:
		var before: float = o.alert
		var gap: float = (story.peer_pos(seen) as Vector3).distance_to(o.at)
		o.alert = minf(1.0, o.alert + delta * (0.75 if gap > 5.0 else 1.4))
		if not o.camera:
			var to: Vector3 = story.peer_pos(seen) - o.at
			o.yaw = lerp_angle(o.yaw, atan2(to.x, to.z), minf(1.0, delta * 2.5))
		if before < 1.0 and o.alert >= 1.0:
			spotted.emit(seen, o)
	else:
		o.alert = maxf(0.0, o.alert - delta * 0.45)


# --- at the wheel (host) ---

# A car of the Brigade (role "bar"), of the gang ("gang") or a rival ("rival", which goes through `points`). -1: none is free.
func send(role: String, from: Vector2, after := 0, points: Array = [], top := 15.0) -> int:
	for k in (range(3) if role != "rival" else [3, 4]):
		var v := vans[k]
		if v.on:
			continue
		v.on = true
		v.role = role
		v.after = after
		v.points = points
		v.at_point = 0
		v.top = top
		v.block = 0.0
		v.out = false
		v.think = 0.0
		v.speed = 4.0
		v.path = PackedVector2Array()
		v.k = 0
		var car: Car = v.car
		car.paint = Color("#e8eef4") if role == "bar" else Color("#20222c") if role == "gang" else car.paint
		car.repaint()
		car.visible = true
		car.global_position = Vector3(from.x, 0.0, from.y)
		return k
	return -1


func call_off(k: int) -> void:
	vans[k].on = false
	vans[k].car.visible = false
	vans[k].car.global_position = Vector3(0, -50, 0)


func call_all_off(role := "") -> void:
	for k in vans.size():
		if vans[k].on and (role == "" or vans[k].role == role):
			call_off(k)


func _drive(v: Dictionary, delta: float) -> void:
	var car: Car = v.car
	if v.block > 0.0:  # its engine had a shock (arms.gd)
		v.block -= delta
		v.speed = move_toward(v.speed, 0.0, 14.0 * delta)
		car.speed = v.speed
		car.global_position -= car.global_basis.z * v.speed * delta
		car.lie(minf(1.0, delta * 12.0))
		return
	var here := Roads.flat(car.global_position)
	var to := Vector2.INF
	if v.role == "rival":
		if v.at_point >= v.points.size():
			v.speed = move_toward(v.speed, 0.0, 8.0 * delta)
		else:
			to = v.points[v.at_point]
			if here.distance_to(to) < 9.0:
				v.at_point += 1
				v.path = PackedVector2Array()
				return
	else:
		var p: Vector3 = story.peer_pos(v.after)
		if p != Vector3.INF:
			to = Roads.flat(p)
	var gap := here.distance_to(to) if to != Vector2.INF else 0.0
	v.think -= delta
	if to != Vector2.INF and (v.think <= 0.0 and v.role != "rival" or v.path.is_empty() or v.k >= v.path.size()):
		v.think = 1.1
		var straight: bool = v.role != "rival" and gap < 26.0 and story.free_line(car.global_position + Vector3.UP, Vector3(to.x, 1.0, to.y))
		v.path = PackedVector2Array([here, to]) if straight else Roads.route(here, to)
		v.k = 1
	if v.path.size() < 2 or v.k >= v.path.size():
		car.speed = 0.0
		return
	var goal: Vector2 = v.path[v.k]
	while here.distance_to(goal) < 4.0 and v.k < v.path.size() - 1:
		v.k += 1
		goal = v.path[v.k]
	var way := (goal - here).normalized()
	var ahead: Vector2 = v.path[mini(v.k + 1, v.path.size() - 1)] - goal
	var bend := absf(way.angle_to(ahead)) if ahead.length() > 0.5 else 0.0
	var fast: float = v.top
	if bend > 0.35:
		fast = minf(fast, 6.5 + here.distance_to(goal) * 0.55)
	var stop := 6.5 if v.role != "rival" else 0.0
	if v.role != "rival" and gap < 14.0:
		fast = minf(fast, maxf(0.0, (gap - stop) * 1.6 + story.peer_speed(v.after)))
	v.speed = move_toward(v.speed, fast, (9.0 if fast > v.speed else 16.0) * delta)
	here += way * v.speed * delta
	car.braking = fast < v.speed - 1.0
	car.speed = v.speed
	car.global_position = Vector3(here.x, 0.0, here.y)
	car.lie(minf(1.0, delta * 12.0))
	if v.speed > 0.4:
		car.rotation.y = lerp_angle(car.rotation.y, atan2(-way.x, -way.y), minf(1.0, delta * 6.0))
	car._dress(delta)


# --- everywhere ---

func show_all(delta: float, eye: Vector3) -> void:
	var here := {}
	for o in ones:
		here[o.id] = true
		if o.camera:
			_cone(o, eye)
			continue
		var near: bool = o.at.distance_squared_to(eye) < SEEN * SEEN
		var node: Node3D = _nodes.get(o.id)
		if node != null and node.get_meta("body") != o.body:
			node.queue_free()
			_nodes.erase(o.id)
			node = null
		if not near:
			if node != null:
				node.visible = false
			continue
		if node == null:
			node = Cast.make(o.body)
			if node == null:
				continue
			node.set_meta("body", o.body)
			node.set_meta("unit", o.id)
			add_child(node)
			_nodes[o.id] = node
			node.global_position = o.at
			node.rotation.y = o.yaw
		node.visible = true
		var before := node.global_position
		node.global_position = before.lerp(o.at, minf(1.0, delta * 10.0)) if before.distance_to(o.at) < 4.0 else o.at
		node.rotation.y = lerp_angle(node.rotation.y, o.yaw, minf(1.0, delta * 9.0))
		if o.move in ["walk", "run"]:
			node.go(maxf(o.speed, 0.4))
		else:
			node.play(o.move)
		node.light(story.place(), 1.0, delta)
		_cone(o, eye)
	for id: int in _nodes.keys():
		if not here.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
	for id: int in _cones.keys():
		if not here.has(id):
			_cones[id].queue_free()
			_cones.erase(id)
	for v in vans:
		var car: Car = v.car
		if car.visible and car.global_position.distance_squared_to(eye) < 150.0 * 150.0:
			car.light(story.town, delta)


# What a guard sees, drawn on the floor: one plays with it.
func _cone(o: Dictionary, eye: Vector3) -> void:
	var shown: bool = o.role in ["guard", "owner", "boss", "colleague"] and o.move != "down" and o.at.distance_squared_to(eye) < 40.0 * 40.0 and not (o.camera and blind > 0.0)
	var cone: MeshInstance3D = _cones.get(o.id)
	if not shown:
		if cone != null:
			cone.visible = false
		return
	if cone == null:
		if _cone_look == null:
			_cone_look = StandardMaterial3D.new()
			_cone_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_cone_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_cone_look.vertex_color_use_as_albedo = true
			_cone_look.cull_mode = BaseMaterial3D.CULL_DISABLED
			_cone_look.disable_fog = true
		cone = MeshInstance3D.new()
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var how: Array = SEES[o.role]
		for k in 12:
			for e: Array in [[0.0, 0.0], [1.0, k / 12.0], [1.0, (k + 1) / 12.0]]:
				var a: float = deg_to_rad(how[1]) * (e[1] * 2.0 - 1.0)
				tool.set_color(Color(1, 1, 1, 0.5 * (1.0 - e[0] * 0.92)))
				tool.add_vertex(Vector3(sin(a), 0, cos(a)) * how[0] * e[0])
		cone.mesh = tool.commit()
		cone.material_override = _cone_look.duplicate()
		add_child(cone)
		_cones[o.id] = cone
	cone.visible = true
	var y: float = o.at.y + 0.04 if not o.camera else story.floor_under(o.at) + 0.05
	cone.global_position = Vector3(o.at.x, y, o.at.z)
	cone.rotation.y = o.yaw
	cone.material_override.albedo_color = Color(1.0, 0.85, 0.3).lerp(Color(1.0, 0.15, 0.1), o.alert)


# --- told to the other machines ---

func pack(into: StreamPeerBuffer) -> void:
	into.put_u8(ones.size())
	for o in ones:
		into.put_u8(o.id)
		into.put_u8(ROLES.find(o.role) | (128 if o.camera else 0) | (64 if o.stun > 0.0 else 0))
		into.put_u8(BODIES.find(o.body))
		into.put_u16(clampi(int(o.at.x * 80.0 + 8000.0), 0, 65535))
		into.put_u16(clampi(int(o.at.y * 100.0 + 1000.0), 0, 65535))
		into.put_u16(clampi(int(o.at.z * 100.0), 0, 65535))
		into.put_u8(int(fposmod(o.yaw, TAU) / TAU * 256.0) & 255)
		into.put_u8(MOVES.find(o.move) | (int(clampf(o.alert, 0.0, 1.0) * 15.0) << 4))
		into.put_u8(clampi(int(o.speed * 20.0), 0, 255))
	var out := vans.filter(func(v: Dictionary) -> bool: return v.on)
	into.put_u8(out.size())
	for v: Dictionary in out:
		into.put_u8(vans.find(v))
		into.put_u8(["bar", "gang", "rival"].find(v.role))
		into.put_u16(clampi(int(v.car.global_position.x * 100.0), 0, 65535))
		into.put_u16(clampi(int(v.car.global_position.z * 100.0), 0, 65535))
		into.put_u8(int(fposmod(v.car.rotation.y, TAU) / TAU * 256.0) & 255)
		into.put_u8(clampi(int(v.speed * 8.0), 0, 127) | (128 if v.car.braking else 0))
	into.put_u8(int(blind * 10.0) if blind < 25.0 else 255)


func unpack(from: StreamPeerBuffer) -> void:
	var known := {}
	for o in ones:
		known[o.id] = o
	ones = []
	for n in from.get_u8():
		var id := from.get_u8()
		var role := from.get_u8()
		var body: String = BODIES[mini(from.get_u8(), BODIES.size() - 1)]
		var x := (from.get_u16() - 8000.0) / 80.0
		var y := (from.get_u16() - 1000.0) / 100.0
		var z := from.get_u16() / 100.0
		var yaw := from.get_u8() / 256.0 * TAU
		var move := from.get_u8()
		var speed := from.get_u8() / 20.0
		var o: Dictionary = known.get(id, {"id": id})
		o.merge({"role": ROLES[mini(role & 15, ROLES.size() - 1)], "camera": role & 128 != 0, "stun": 1.0 if role & 64 else 0.0, "body": body, "at": Vector3(x, y, z), "yaw": yaw, "move": MOVES[mini(move & 15, MOVES.size() - 1)], "alert": (move >> 4) / 15.0, "speed": speed}, true)
		ones.append(o)
	var out := {}
	for n in from.get_u8():
		var k := mini(from.get_u8(), VANS - 1)
		var role: String = ["bar", "gang", "rival"][mini(from.get_u8(), 2)]
		var x := from.get_u16() / 100.0
		var z := from.get_u16() / 100.0
		var yaw := from.get_u8() / 256.0 * TAU
		var s := from.get_u8()
		out[k] = true
		var v := vans[k]
		if not v.on or v.role != role:
			v.role = role
			v.car.paint = Color("#e8eef4") if role == "bar" else Color("#20222c") if role == "gang" else v.car.paint
			v.car.repaint()
		v.on = true
		v.speed = (s & 127) / 8.0
		v.car.visible = true
		v.car.mode = Car.FAR
		v.car.told([Vector3(x, 0.0, z), yaw, v.speed, 0.0, 1 if s & 128 else 0])
	for k in VANS:
		if vans[k].on and not out.has(k):
			call_off(k)
	blind = from.get_u8() / 10.0
