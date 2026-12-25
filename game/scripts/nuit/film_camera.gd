extends Camera3D
# The camera of the scenes, in the story mode (histoire/cutscene.gd) and in the tale of the arcade (tale_player.gd):
# where it stands for a face, two people or all of them, as far as the walls let it, and never quite still.

var walls := 1 | 8 | 16 | 32
const ASIDE := 12.0  # degrees it looks past the face when there is a question: the answers are written on the right

var side := 1.0  # the side of the faces it is on: changed from one shot to the next
var asking := false
var _want := Transform3D()
var _wide_open := 45.0
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	var drift := _want
	drift.origin += _want.basis.x * sin(_time * 0.35) * 0.05 * side
	global_transform = drift
	fov = lerpf(fov, _wide_open, minf(1.0, delta * 3.0))


# In front of a face, a little aside.
func shot(head: Vector3, facing: Vector3, away: float, turn: float, up: float, angle: float) -> void:
	var best := Vector3.ZERO
	var most := -1.0
	for t: float in [turn, -turn, turn * 1.9, -turn * 1.9, 0.0]:
		var eye := head + facing.rotated(Vector3.UP, t) * away + Vector3.UP * up
		var got := open_line(head, eye)
		var free := got.distance_to(head)
		if free > most + 0.05:
			most = free
			best = got
		if free > away - 0.1:
			break
	aim(best, head + Vector3.DOWN * 0.07, angle if most > 1.0 else angle + 14.0)


# From one to the other, over a shoulder. False when there is no room behind it.
func over(from: Vector3, to: Vector3) -> bool:
	var way := (to - from).normalized()
	for turn: float in [side, -side]:
		var beside := way.cross(Vector3.UP).normalized() * turn
		var eye := open_line(from, from - way * 1.25 + beside * 0.62 + Vector3.UP * 0.18)
		if eye.distance_to(from) > 1.0:
			aim(eye, to - beside * 0.18 + Vector3.DOWN * 0.08, 42.0)
			return true
	return false


# All of them, from where there is room.
func wide(a: Vector3, b: Vector3) -> void:
	var middle := (a + b) / 2.0
	var away := clampf(a.distance_to(b) * 0.9 + 3.4, 4.0, 8.0)
	var best := middle + Vector3(0, 1, 3)
	var most := -1.0
	for k in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0 + 0.3 * side)
		var got := open_line(middle, middle + way * away + Vector3.UP * 0.9)
		var free := got.distance_to(middle)
		# rather from the side of the talk than behind someone
		if a.distance_to(b) > 0.5:
			free *= 0.6 + 0.4 * absf(way.cross(((b - a) * Vector3(1, 0, 1)).normalized()).y)
		if free > most:
			most = free
			best = got
	aim(best, middle + Vector3.DOWN * 0.25, 52.0)


# As far as nothing is in the way.
func open_line(from: Vector3, to: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, walls))
	return to if hit.is_empty() else from.move_toward(hit.position, maxf(0.15, from.distance_to(hit.position) - 0.22))


# The one it looks at sat down, stood up or stepped aside: it goes along.
func shift(by: Vector3) -> void:
	_want.origin += by


func aim(eye: Vector3, to: Vector3, angle: float) -> void:
	if eye.distance_to(to) < 0.05:
		eye += Vector3(0, 0.1, 0.4)
	_want = Transform3D(Basis(), eye).looking_at(to, Vector3.UP)
	if asking:
		_want.basis = Basis(Vector3.UP, -deg_to_rad(ASIDE)) * _want.basis
	_wide_open = angle
	fov = angle + 1.5
	_time = 0.0
	global_transform = _want
