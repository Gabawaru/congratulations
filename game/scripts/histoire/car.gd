extends CharacterBody3D
# A car of Baie-Néon: parked, in the traffic (traffic.gd moves it), driven here by the player, or driven
# on another machine (then it only follows what it is told). Its body comes from ville_objets.scn (made by
# addons/nuit_bake/make_town_things.gd): its nose towards -z, its wheels on the ground at y = 0.

const Sound := preload("res://scripts/sound.gd")
const LAYER := 64  # cars
const GROUND := 16
const WALLS := 32
const LOW := -1.05  # under this, it is in the sea
const KINDS := {  # top speed (m/s), push (m/s²), half width of the body, half length, height, van?
	"berline": {"top": 25.0, "push": 8.5, "wide": 0.92, "long": 2.1, "tall": 1.25, "name": "Berline"},
	"break": {"top": 23.0, "push": 7.5, "wide": 0.92, "long": 2.1, "tall": 1.28, "name": "Break"},
	"taxi": {"top": 26.0, "push": 9.0, "wide": 0.92, "long": 2.1, "tall": 1.3, "name": "Taxi"},
	"camionnette": {"top": 19.0, "push": 6.0, "wide": 1.05, "long": 2.35, "tall": 1.8, "name": "Camionnette", "van": true},
	"bar": {"top": 27.0, "push": 9.0, "wide": 1.05, "long": 2.35, "tall": 1.85, "name": "Fourgon de la Brigade", "van": true},
	"cabriolet": {"top": 28.0, "push": 10.0, "wide": 0.92, "long": 2.1, "tall": 0.9, "name": "Cabriolet", "open": true},
	"traineau": {"top": 24.0, "push": 9.0, "wide": 0.7, "long": 2.6, "tall": 1.3, "name": "Traîneau", "open": true},
}
# The sleigh of Christmas has no wheels but a reindeer in front; two sit in it, one on the presents, one on the reindeer.
const SLEIGH := [Vector3(-0.26, 0.36, 1.45), Vector3(0.26, 0.36, 1.45), Vector3(0.0, 0.86, 1.95), Vector3(0.0, 0.8, -1.2)]
const SLEIGH_AT := Vector3(0, 0, 1.3)
const REINDEER_AT := Vector3(0, 0, -1.25)
const SEATS := [Vector3(-0.36, 0.0, 0.18), Vector3(0.36, 0.0, 0.18), Vector3(-0.36, 0.0, 0.95), Vector3(0.36, 0.0, 0.95)]
const DOORS := [Vector3(-1.75, 0, 0.1), Vector3(1.75, 0, 0.1), Vector3(-1.75, 0, 1.2), Vector3(1.75, 0, 1.2), Vector3(0, 0, 3.2), Vector3(0, 0, -3.2)]

signal bumped(other: Object, force: float)  # driven here: it hit something
signal drowned

enum {PARKED, TRAFFIC, DRIVEN, FAR}

var id := 0
var kind := "berline"
var paint := Color("#c9ced6")
var gloss := 0.4
var neon := Color(0, 0, 0, 0)  # light under the car
var rims := 0
var engine := 0  # upgrades, 0 to 2
var mode := PARKED
var owner_name := ""  # the player it belongs to, "" for one that is only borrowed
var riders := {}  # seat -> who sits there: a player's number, or the name of a character
var parts: Array[MeshInstance3D] = []  # what takes the light
var wheels: Array[Node3D] = []
var speed := 0.0  # forwards, m/s
var slip := 0.0  # sideways
var steer := 0.0
var throttle := 0.0
var braking := false
var drift := false
var boost := 0.0  # seconds of nitro left
var on_ground := true
var tilt := Vector2.ZERO  # pitch, roll
var off_road := false  # moved by traffic.gd or units.gd, and over a pavement: the height it is given is only a guess
var _fall := 0.0
var _lean := Vector2.ZERO
var _light_left := 0.0
var _sound: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _glow: MeshInstance3D
var _want := Transform3D()  # FAR: where it was last seen
var _want_speed := 0.0
var _want_steer := 0.0
var _silent := 0.0
var _shining := -1.0
var _spin := 0.0
var _axle := 0.32  # how high the wheels turn
var _feet: Array[Vector2] = []  # where they touch the ground: front right, front left, back right, back left
var _stood := Vector3.INF  # parked: where it was put on its wheels
static var _things: Node3D
static var _halo: StandardMaterial3D


# The models of the town's things, once town.gd has dressed them.
static func things(platform: String, town: Node3D) -> Node3D:
	if _things == null:
		_things = load("res://assets/baked/%s/ville_objets.scn" % platform).instantiate()
	town.dress([_things.get_meta("look")], town.scene_file_path)
	return _things


# A copy, with a material of its own: its light and its colours are its business.
static func thing(name: String) -> MeshInstance3D:
	var m: MeshInstance3D = _things.get_node(NodePath(name)).duplicate()
	m.set_surface_override_material(0, m.mesh.surface_get_material(0).duplicate())
	return m


static func look(m: MeshInstance3D) -> ShaderMaterial:
	return m.get_surface_override_material(0)


# A thing that is not a car, lit as its place is.
static func light_thing(m: MeshInstance3D, place: Node3D, at: Vector3) -> void:
	if place == null or at == Vector3.INF:
		return
	var six: PackedColorArray = place.light_at(at + Vector3.UP * 0.5)
	var around := (six[0] + six[1] + six[4] + six[5]) / 4.0
	var from := Vector3(six[0].r - six[1].r, 0.0, six[4].r - six[5].r) * 0.8 + Vector3(0, maxf(six[2].r, 0.05), 0)
	look(m).set_shader_parameter("around", Vector3(around.r, around.g, around.b).max(Vector3.ONE * 0.12))
	look(m).set_shader_parameter("key", Vector3(six[2].r, six[2].g, six[2].b))
	look(m).set_shader_parameter("key_from", from.normalized())


static func forget() -> void:
	if _things != null:
		_things.free()
		_things = null


func setup(what: String, color: Color) -> void:
	kind = what
	paint = color
	var how: Dictionary = KINDS[kind]
	collision_layer = LAYER
	collision_mask = WALLS | LAYER
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(how.wide * 2.0 - 0.1, how.tall - 0.35, how.long * 2.0 - 0.1)
	shape.shape = box
	shape.position.y = 0.35 + box.size.y / 2.0
	add_child(shape)
	var body := thing(kind)
	add_child(body)
	parts = [body]
	if kind == "traineau":
		body.position = SLEIGH_AT
		var reindeer := thing("renne")
		reindeer.position = REINDEER_AT
		add_child(reindeer)
		parts.append(reindeer)
	var van: bool = how.has("van")
	_axle = 0.35 if van else 0.32
	for k in 4:
		_feet.append(Vector2((0.785 if van else 0.705) * (1.0 if k % 2 == 0 else -1.0), (-1.6 if van else -1.32) if k < 2 else (1.6 if van else 1.30)))
	for k in 0 if kind == "traineau" else 4:
		var hub := Node3D.new()
		var side := 1.0 if k % 2 == 0 else -1.0
		hub.position = Vector3(_feet[k].x, _axle, _feet[k].y)
		var wheel := thing("roue")
		if side < 0.0:
			wheel.rotation.y = PI
		if van:
			wheel.scale = Vector3.ONE * 1.09
		wheel.visibility_range_end = 60.0
		hub.add_child(wheel)
		add_child(hub)
		wheels.append(hub)
		parts.append(wheel)
	repaint()


# After a change of paint, rims or neon.
func repaint() -> void:
	const RIMS := [Color(0.72, 0.74, 0.78), Color(1.0, 0.72, 0.2), Color(0.12, 0.12, 0.14), Color(1.0, 0.3, 0.6), Color(0.3, 0.9, 1.0)]
	for m in parts:
		look(m).set_shader_parameter("paint", Color(paint, gloss) if m == parts[0] else Color(RIMS[rims % RIMS.size()], 0.7))
	if neon.a > 0.0 and _glow == null:
		if _halo == null:
			_halo = StandardMaterial3D.new()
			_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_halo.disable_fog = true
			_halo.vertex_color_use_as_albedo = false
			var fade := Gradient.new()
			fade.set_color(0, Color.WHITE)
			fade.set_color(1, Color.BLACK)
			var soft := GradientTexture2D.new()
			soft.gradient = fade
			soft.fill = GradientTexture2D.FILL_RADIAL
			soft.fill_from = Vector2(0.5, 0.5)
			soft.fill_to = Vector2(1.0, 0.5)
			_halo.albedo_texture = soft
		_glow = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(3.4, 5.8)
		_glow.mesh = plane
		_glow.position.y = 0.05
		add_child(_glow)
	if _glow != null:
		var own: StandardMaterial3D = _halo.duplicate()
		own.albedo_color = Color(neon.r, neon.g, neon.b)
		_glow.material_override = own
		_glow.visible = neon.a > 0.0


# What the player presses: gas and brake from 0 to 1, wheel from -1 (left) to 1.
func command(gas: float, brake: float, wheel: float, hand: bool, nitro: bool) -> void:
	throttle = gas - brake
	braking = brake > 0.1 and speed > 0.5
	drift = hand
	steer = wheel
	if nitro and boost <= 0.0 and engine >= 2 and _boost_rest <= 0.0:
		boost = 2.2
		_boost_rest = 8.0

var _boost_rest := 0.0


# How ready the next push is, from 0 to 1.
func nitro() -> float:
	return 1.0 - _boost_rest / 8.0


func _physics_process(delta: float) -> void:
	match mode:
		DRIVEN:
			_drive(delta)
		FAR:
			_follow(delta)
		PARKED:
			if not global_position.is_equal_approx(_stood):
				_settle()


func top() -> float:
	return KINDS[kind].top * (1.0 + 0.12 * engine) * (1.35 if boost > 0.0 else 1.0)


func _drive(delta: float) -> void:
	boost = maxf(0.0, boost - delta)
	_boost_rest = maxf(0.0, _boost_rest - delta)
	var how: Dictionary = KINDS[kind]
	var push: float = how.push * (1.0 + 0.15 * engine) * (1.8 if boost > 0.0 else 1.0)
	var fastest := top()
	if on_ground:
		if boost > 0.0:
			throttle = maxf(throttle, 1.0)
		if throttle > 0.0:
			speed += (push * (1.0 - maxf(speed, 0.0) / fastest) if speed >= 0.0 else 17.0) * throttle * delta
		elif throttle < 0.0:
			speed += (17.0 if speed > 0.0 else push * 0.6 * (1.0 + speed / 8.0)) * throttle * delta
		speed = move_toward(speed, 0.0, (0.6 + absf(speed) * 0.05 + (5.0 if drift else 0.0)) * delta)
		var bite := 1.8 if drift else (7.0 if absf(speed) > 13.0 else 11.0)
		slip = move_toward(slip * exp(-bite * delta), 0.0, 0.6 * delta)
	var hold := clampf(speed / 5.0, -1.0, 1.0) * (1.0 / (1.0 + absf(speed) / 24.0))
	var turn := steer * (3.1 if drift else 2.35) * hold * delta
	if on_ground:
		rotate_y(-turn)
		slip += speed * turn * (0.85 if drift else 0.42)  # the car goes on where it was going
	var way := -global_basis.z
	way = Vector3(way.x, 0, way.z).normalized()
	var side := Vector3(-way.z, 0, way.x)
	velocity = way * speed - side * slip
	velocity.y = 0.0
	var before := velocity
	move_and_slide()
	var got := get_real_velocity()
	var lost := (before - Vector3(got.x, 0, got.z)).length()
	for k in get_slide_collision_count():
		var hit := get_slide_collision(k)
		if lost > 1.2:
			bumped.emit(hit.get_collider(), lost)
			if lost > 3.0 and _crash_rest <= 0.0:
				_crash_rest = 0.35
				Sound.at("crash", hit.get_position(), clampf(lost - 14.0, -12.0, 2.0), 60.0)
			break
	_crash_rest -= delta
	if lost > 0.6:
		velocity = Vector3(got.x, 0, got.z)
		speed = clampf(velocity.dot(way), -8.0, 60.0) * (0.75 if lost > 6.0 else 1.0)
		slip = -velocity.dot(side) * 0.6
	_stand(delta)
	_lean = _lean.lerp(Vector2(clampf(throttle * 0.02 - (0.035 if braking else 0.0), -0.05, 0.03), clampf(-slip * 0.012, -0.06, 0.06)), minf(1.0, delta * 6.0))
	_dress(delta)

var _crash_rest := 0.0


# The ground under its four wheels: how high it is in the middle (-INF: nothing under it), and its slope. A slope that is
# not known, for want of ground under one of them, is Vector2.INF.
func _under() -> Array:
	var space := get_world_3d().direct_space_state
	var way := Vector3(-global_basis.z.x, 0, -global_basis.z.z).normalized()
	var side := Vector3(-way.z, 0, way.x)
	var heights: Array[float] = []
	for foot in _feet:
		var at := global_position + side * foot.x - way * foot.y
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, at + Vector3.DOWN * 3.0, GROUND))
		if not hit.is_empty():
			heights.append(hit.position.y)
	if heights.size() < 2:
		return [-INF, Vector2.INF]
	var middle: float = heights.reduce(func(sum: float, y: float) -> float: return sum + y) / heights.size()
	if heights.size() < 4:
		return [middle, Vector2.INF]
	return [middle, Vector2(atan2((heights[0] + heights[1] - heights[2] - heights[3]) / 2.0, _feet[2].y - _feet[0].y),
		atan2((heights[0] + heights[2] - heights[1] - heights[3]) / 2.0, _feet[0].x - _feet[1].x))]


# Parked: on its wheels, once and for all, as soon as there is ground under it.
func _settle() -> void:
	var under := _under()
	if under[0] == -INF:
		return
	global_position.y = under[0]
	tilt = under[1] if under[1] != Vector2.INF else Vector2.ZERO
	_stood = global_position
	parts[0].rotation = Vector3(tilt.x, 0, tilt.y)
	_lift_wheels()


# The wheels follow the ground as the body does: half on a pavement, two of them are higher.
func _lift_wheels() -> void:
	for hub in wheels:
		hub.position.y = _axle + hub.position.x * sin(tilt.y) - hub.position.z * sin(tilt.x)


# On the ground, at the height of its four wheels; else it falls.
func _stand(delta: float) -> void:
	var under := _under()
	var floor_y: float = under[0]
	if floor_y > -INF and global_position.y <= floor_y + 0.12 + maxf(0.0, -_fall * delta):
		on_ground = true
		_fall = 0.0
		global_position.y = lerpf(global_position.y, floor_y, minf(1.0, delta * 14.0))
		if under[1] != Vector2.INF:
			tilt = tilt.lerp(under[1], minf(1.0, delta * 10.0))
	else:
		if on_ground and speed > 5.0 and tilt.x > 0.06:
			_fall = speed * sin(tilt.x)  # off the end of a ramp
		on_ground = false
		_fall -= 12.0 * delta
		global_position.y += _fall * delta
	if global_position.y < LOW and floor_y < LOW + 0.3 or global_position.y < -6.0:
		drowned.emit()


# Wheels, body, lights and sounds.
func _dress(delta: float) -> void:
	_spin = fmod(_spin - speed / 0.32 * delta, TAU)
	for k in wheels.size():
		wheels[k].rotation = Vector3(_spin, 0, 0)
		if k < 2:
			wheels[k].basis = Basis(Vector3.UP, -steer * 0.5) * Basis(Vector3.RIGHT, _spin)
	parts[0].rotation = Vector3(tilt.x + _lean.x, 0, tilt.y + _lean.y)
	_lift_wheels()
	if kind == "traineau":  # the reindeer gallops
		var beat := _run * 1.1
		_run = fmod(_run + speed * delta, TAU * 100.0)
		var leap := minf(1.0, absf(speed) / 5.0)
		parts[1].position = REINDEER_AT + Vector3.UP * absf(sin(beat)) * 0.16 * leap
		parts[1].rotation = Vector3(tilt.x + sin(beat * 2.0) * 0.07 * leap, -steer * 0.16, tilt.y)
	_hear(delta)

var _run := 0.0


func _hear(_delta: float) -> void:
	if _sound == null:
		var sfx := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")
		if sfx == null:
			return
		_sound = _looped(sfx, "sleigh" if kind == "traineau" else "engine" if engine < 2 else "engine_electric", -9.0)
		_skid = _looped(sfx, "skid", -80.0)
	if _sound == null:
		return
	if kind == "traineau":
		_sound.pitch_scale = 0.85 + minf(absf(speed), 20.0) * 0.02
		_sound.volume_db = -34.0 + minf(absf(speed), 9.0) * 2.6
		return
	_sound.pitch_scale = 0.75 + absf(speed) / 13.0 * (0.8 if absf(speed) < 12.0 else 0.62) + maxf(throttle, 0.0) * 0.12 + (0.5 if boost > 0.0 else 0.0)
	_sound.volume_db = -14.0 + minf(absf(speed), 12.0) * 0.3 + maxf(throttle, 0.0) * 3.0
	var loud := (absf(slip) - 1.6) * 6.0 if on_ground else -80.0
	_skid.volume_db = clampf(loud - 26.0, -80.0, -9.0) if loud > 0.0 else -80.0


func _looped(sfx: Node, role: String, volume: float) -> AudioStreamPlayer3D:
	var stream: AudioStream = sfx.looped(role)
	if stream == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume
	p.unit_size = 5.0
	p.max_distance = 60.0
	add_child(p)
	p.play()
	return p


# The driver has left, or the car is only standing there.
func rest() -> void:
	mode = PARKED
	_stood = Vector3.INF
	speed = 0.0
	slip = 0.0
	steer = 0.0
	throttle = 0.0
	braking = false
	for p: AudioStreamPlayer3D in [_sound, _skid]:
		if p != null:
			p.queue_free()
	_sound = null
	_skid = null
	_shining = -1.0


# --- driven on another machine ---

func state() -> Array:
	return [global_position, rotation.y, speed, steer, (1 if braking else 0) | (2 if drift else 0) | (4 if boost > 0.0 else 0)]


# Someone else drives it, on their own machine: it waits where it is for the first news.
func far() -> void:
	mode = FAR
	_want = global_transform
	_want_speed = 0.0
	_want_steer = 0.0


func told(s: Array) -> void:
	_want = Transform3D(Basis(Vector3.UP, s[1]), s[0])
	_want_speed = s[2]
	_want_steer = s[3]
	braking = s[4] & 1
	drift = s[4] & 2
	boost = 0.1 if s[4] & 4 else 0.0
	_silent = 0.0
	if global_position.distance_to(_want.origin) > 8.0:
		global_transform = _want


func _follow(delta: float) -> void:
	_silent += delta
	if _silent < 0.5:
		_want.origin -= _want.basis.z * _want_speed * delta
	var near := minf(1.0, delta * 12.0)
	global_position = global_position.lerp(_want.origin, near)
	rotation.y = lerp_angle(rotation.y, _want.basis.get_euler().y, near)
	speed = lerpf(speed, _want_speed if _silent < 0.5 else 0.0, near)
	steer = lerpf(steer, _want_steer, near)
	throttle = clampf(_want_speed - speed, 0.0, 1.0)
	if off_road or not riders.is_empty():
		lie(near)
	else:
		tilt = tilt.lerp(Vector2.ZERO, near)
	_dress(delta)


# Moved by somebody else, and not only along the streets: it takes the slope of the ground, and its height too when
# nobody knows it better. Not in the air, off the end of a ramp.
func lie(near: float) -> void:
	var under := _under()
	if under[0] == -INF or not off_road and global_position.y > under[0] + 0.25:
		tilt = tilt.lerp(Vector2.ZERO, near)
		return
	if off_road:
		global_position.y = under[0]
	if under[1] != Vector2.INF:
		tilt = tilt.lerp(under[1], near)


# --- the rest ---

# Its light, asked to the town a few times a second; at night it lights its lamps.
func light(town: Node3D, delta: float) -> void:
	_light_left -= delta
	if _light_left > 0.0:
		return
	_light_left = (0.2 if mode != PARKED else 1.0) + randf() * 0.1
	var six: PackedColorArray = town.light_at(global_position + Vector3.UP * 0.6)
	var around := (six[0] + six[1] + six[4] + six[5]) / 4.0
	var from := Vector3(six[0].r - six[1].r, 0.0, six[4].r - six[5].r) * 0.8 + Vector3(0, maxf(six[2].r, 0.05), 0)
	var shining := 0.0
	if mode != PARKED:
		shining = 2.0 if braking else (1.0 if town.night > 0.3 else 0.0)
	for m in parts:
		look(m).set_shader_parameter("around", Vector3(around.r, around.g, around.b))
		look(m).set_shader_parameter("key", Vector3(six[2].r, six[2].g, six[2].b))
		look(m).set_shader_parameter("key_from", from.normalized())
		if shining != _shining:
			look(m).set_shader_parameter("shining", shining)
	_shining = shining


# Where one gets out: the first door with nothing against it.
func way_out(seat: int) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.5
	q.shape = capsule
	q.collision_mask = WALLS | LAYER
	q.exclude = [get_rid()]
	for k in DOORS.size():
		var at := global_transform * (DOORS[(k + seat) % DOORS.size()] as Vector3)
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 2.5, GROUND))
		if down.is_empty():
			continue
		at.y = down.position.y
		q.transform = Transform3D(Basis(), at + Vector3.UP * 1.05)
		if space.intersect_shape(q, 1).is_empty() and space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, at + Vector3.UP * 1.0, WALLS)).is_empty():
			return at + Vector3.UP * 0.05
	return global_position + Vector3.UP * (KINDS[kind].tall + 0.2)


func seat_of(who: Variant) -> int:
	for seat: int in riders:
		if typeof(riders[seat]) == typeof(who) and riders[seat] == who:
			return seat
	return -1


func free_seat() -> int:
	for seat in SEATS.size():
		if not riders.has(seat):
			return seat
	return -1


# Where someone sits: their feet are `hips` lower than the seat.
func seat_place(seat: int, hips: float) -> Transform3D:
	if kind == "traineau":
		var part := parts[1] if seat == 3 else parts[0]
		var on: Vector3 = SLEIGH[seat] - (REINDEER_AT if seat == 3 else SLEIGH_AT)
		return part.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(on.x, 0.52 + on.y - hips, on.z))
	var at: Vector3 = SEATS[seat]
	return parts[0].global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(at.x, 0.52 - hips, at.z))
