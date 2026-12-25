extends Node3D
# A character of Nuit Blanche (made by cast.gd): it plays its moves by role ("idle", "walk", "run",
# "stun", "down", "sad", "wave", "clap", "dance"), its feet follow the speed it really has, it takes
# the light of the lamps around it, and it costs nothing while it is out of the screen.

const BLEND := 0.22
const RUN_FROM := 1.9  # walking further than this many times the walk's own pace is a run
const FASTEST := 3.0  # a move is never played faster than this
const LAMP := Vector3(0.62, 0.56, 0.54)
const FACES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]

var role := ""
var moves: AnimationPlayer
var names := {}  # role -> animation, when they are not called by their role
var bodies: Array[GeometryInstance3D] = []  # what takes the light
var once := {}  # roles played once, then idle
var lifts := {}  # role -> metres to raise the body by for its soles to be on the floor ("": the other roles)
var _running := false
var _light_left := 0.0
var _around := Vector3(0.3, 0.3, 0.32)
var _key := Vector3(0.3, 0.3, 0.3)
var _from := Vector3(0.3, 0.9, 0.3)
var _lamp := Vector3.ZERO  # in a scene, the way to the camera: a small lamp stands there
var _cut := false  # the light changes at once, with the picture


func _ready() -> void:
	if moves == null:
		return
	moves.deterministic = true  # a bone the new move does not hold goes back to rest, instead of staying where the last one left it
	moves.animation_finished.connect(func(_name: StringName) -> void:
		if once.has(role):
			play("idle"))
	if bodies.is_empty():
		return
	var sleeper := VisibleOnScreenEnabler3D.new()  # nobody is animated behind the camera's back
	sleeper.aabb = AABB(Vector3(-1.0, -0.2, -1.0), Vector3(2.0, 2.6, 2.0))
	sleeper.enable_node_path = NodePath("../%s" % get_path_to(moves))  # before it enters the tree: it stops its parent otherwise
	add_child(sleeper)


# One of its moves; `speed`: how fast it goes over the ground, in m/s, for its feet to follow.
func play(wanted: String, speed := 0.0) -> void:
	if moves == null:
		return
	var move: String = names.get(wanted, wanted)
	if not moves.has_animation(move):
		return
	var rate := 1.0
	var pace: float = moves.get_animation(move).get_meta("pace", 0.0) * global_basis.get_scale().y
	if speed > 0.0:
		rate = clampf(speed / pace if pace > 0.05 else speed / 1.6, 0.6, FASTEST)
	if role != wanted:
		role = wanted
		moves.play(move, BLEND)
		if not lifts.is_empty():
			_raise(lifts.get(wanted, lifts.get("", 0.0)))
	moves.speed_scale = rate


func _raise(height: float) -> void:
	if is_inside_tree():
		create_tween().tween_property(get_child(0), "position:y", height, BLEND)
	else:
		get_child(0).position.y = height


# Standing, walking or running, whichever fits a speed over the ground.
func go(speed: float, still := "idle") -> void:
	if speed < 0.25:
		_running = false
		play(still)
		return
	var walk: String = names.get("walk", "walk")
	var pace := 0.9
	if moves != null and moves.has_animation(walk):
		pace = maxf(moves.get_animation(walk).get_meta("pace", 0.9) * global_basis.get_scale().y, 0.5)
	_running = speed > pace * RUN_FROM * (0.85 if _running else 1.0)  # no hesitation at the limit
	play("run" if _running else "walk", speed)


# Not drawn while a player's camera is inside it or right against it: one would see the inside of its head. What it
# carries for the others (name, words, lamp) stays. No camera: drawn.
func make_way(camera: Camera3D, third_person: bool) -> void:
	var body := get_child(0) as Node3D if get_child_count() > 0 else null
	if body == null or body is Label3D:
		return
	var eye := camera.global_position - global_position if camera != null else Vector3.INF
	body.visible = eye.y < -0.3 or eye.y > 2.3 or Vector2(eye.x, eye.z).length() > (0.8 if third_person else 0.35)


# Where its head is, for a camera to show it.
func head() -> Vector3:
	var body := get_child(0) if get_child_count() > 0 else null
	var bones: Skeleton3D = body.get_node_or_null("Skeleton") if body != null else null
	var about: Dictionary = body.get_meta("head", {}) if body != null else {}
	var k := bones.find_bone(about.get("bone", "")) if bones != null else -1
	if k < 0:
		return global_position + Vector3.UP * 1.7
	return bones.global_transform * bones.get_bone_global_pose(k).origin + Vector3.UP * about.get("lift", 0.1) * scale.y


# The light of the lamps where it stands, asked to the decor a few times a second.
func light(level: Node3D, strength: float, delta: float) -> void:
	_light_left -= delta
	if _light_left > 0.0 or bodies.is_empty():
		return
	_light_left = 0.15 + randf() * 0.1
	var six: PackedColorArray = level.light_at(global_position)
	var sum := Vector3.ZERO
	var best := Vector3.ZERO
	var from := Vector3(0, 0.2, 0)
	for k in 6:
		var c := Vector3(six[k].r, six[k].g, six[k].b)
		sum += c
		from += FACES[k] * (c.x + c.y + c.z)
		best = best.max(c)
	sum *= strength / 6.0
	best *= strength
	var key := (best - sum).max(Vector3.ZERO) * 0.75
	if _lamp != Vector3.ZERO:  # only felt where it is dark
		var lamp := LAMP * clampf(1.0 - (sum + key).length() / 1.3, 0.0, 1.0)
		from = from.normalized() * key.length() + _lamp * lamp.length() * 1.6
		key += lamp
		var most := (sum * 0.75 + key).length() / 1.45  # and a pale face keeps its colour in full light
		if most > 1.0:
			sum /= most
			key /= most
	_take(sum * 0.75, key, from.normalized())


func filmed() -> bool:
	return _lamp != Vector3.ZERO


# A scene films it from this eye; Vector3.INF: it is over.
func film(eye: Vector3) -> void:
	_lamp = Vector3.ZERO if eye == Vector3.INF else (eye - global_position + Vector3.DOWN * 0.6).normalized()
	_light_left = 0.0
	_cut = true


# Other colours for the clothes, the hair and the skin of a prepared character; null: its own.
func recolor(cloth: Variant, hair: Variant = null, skin: Variant = null) -> void:
	if get_child_count() == 0 or bodies.is_empty():
		return
	var light: Dictionary = get_child(0).get_meta("light", {})
	for w: Array in [["cloth", cloth, 1, 0.5], ["hairs", hair, 3, 0.7], ["skin", skin, 2, 0.0]]:
		if not light.has(w[2]):
			continue
		var c := Color(0, 0, 0, 0)
		if w[1] != null:
			c = (w[1] as Color).srgb_to_linear()
			c.a = w[3] / maxf(light[w[2]], 0.004) if w[3] > 0.0 else 1.0
			if w[3] > 0.0:
				c = Color(c.r / w[3] * 0.9, c.g / w[3] * 0.9, c.b / w[3] * 0.9, c.a)
		bodies[0].set_instance_shader_parameter(w[0], c)


# A light of its own, where there is no decor to ask.
func shine(around: Vector3, key: Vector3) -> void:
	_take(around, key, Vector3(0.35, 0.85, 0.4))


func _take(around: Vector3, key: Vector3, from: Vector3) -> void:
	var share := 1.0 if _cut else 0.5
	_cut = false
	_around = _around.lerp(around, share)
	_key = _key.lerp(key, share)
	_from = _from.lerp(from, share)
	for body in bodies:
		body.set_instance_shader_parameter("around", _around)
		body.set_instance_shader_parameter("key", _key)
		body.set_instance_shader_parameter("key_from", _from)
