extends Node3D
# A customer walking a fixed route: door -> entry turnstile -> counter (orders, takes a table or
# queues) -> table (waits, is served, eats) -> exit turnstile -> exit. step(delta) drives it so
# tests can run it without a scene tree.

signal left(customer: Node3D)
signal ordered(customer: Node3D)
signal turnstile(customer: Node3D)
signal stormed_out(customer: Node3D)

enum State { ENTERING, QUEUING, ORDERED, SEATED_WAITING, EATING, LEAVING, GONE }

const SPEED := 1.6
const EAT_TIME := 8.0
const ARRIVED := 0.05

var state := State.ENTERING
var order := ""
var patience := 60.0
var reception_available := true
var rng := RandomNumberGenerator.new()

var _route := {}
var _seating: RefCounted
var _model: RefCounted
var _path: Array[Vector3] = []
var _table := -1
var _waited := 0.0
var _eat_left := 0.0


func setup(route: Dictionary, seating: RefCounted, model: RefCounted) -> void:
	_route = route
	_seating = seating
	_model = model
	position = route["door"]
	_path = [route["turnstile_in"], route["counter"]]


func step(delta: float) -> void:
	match state:
		State.ENTERING:
			if _walk(delta):
				if not reception_available:
					_waited += delta
					if _waited > patience:
						_leave(true)
					return
				var items := _menu_items()
				order = items[rng.randi_range(0, items.size() - 1)]
				ordered.emit(self)
				_try_seat()
		State.QUEUING:
			_waited += delta
			if _waited > patience:
				_leave(true)
			else:
				_try_seat()
		State.ORDERED:
			_waited += delta
			if _walk(delta):
				state = State.SEATED_WAITING
		State.SEATED_WAITING:
			_waited += delta
			if _waited > patience:
				_leave(true)
		State.EATING:
			_eat_left -= delta
			if _eat_left <= 0.0:
				_leave(false)
		State.LEAVING:
			if _walk(delta):
				_seating.release(_table)
				_table = -1
				state = State.GONE
				left.emit(self)


# Returns the amount paid: 0 for the wrong item or when not waiting at a table.
func serve(item: String) -> float:
	if state != State.SEATED_WAITING or item != order:
		return 0.0
	var amount: float = _model.payment(item, _waited)
	_model.earn(amount)
	_model.stats["served"] += 1
	state = State.EATING
	_eat_left = EAT_TIME
	return amount


# End of day or impatience: head for the exit turnstile.
func leave() -> void:
	if state != State.LEAVING and state != State.GONE:
		_leave(false)


func waiting_seconds() -> float:
	return _waited


func _menu_items() -> Array:
	return _model.MENU.keys()


func _try_seat() -> void:
	_table = _seating.claim()
	if _table < 0:
		state = State.QUEUING
		return
	state = State.ORDERED
	_path = [_route["tables"][_table]]


func _leave(angry: bool) -> void:
	if angry:
		_model.stats["left_angry"] += 1
		stormed_out.emit(self)
	state = State.LEAVING
	_path = [_route["turnstile_out"], _route["exit"]]


# Moves along _path; true once the last point is reached.
func _walk(delta: float) -> bool:
	var budget := SPEED * delta
	while not _path.is_empty() and budget > 0.0:
		var to := _path[0] - position
		var d := to.length()
		if d <= budget + ARRIVED:
			position = _path.pop_front()
			if position in [_route["turnstile_in"], _route["turnstile_out"]]:
				turnstile.emit(self)
			budget -= d
		else:
			position += to / d * budget
			_face(_path[0])
			budget = 0.0
	return _path.is_empty()


func _face(target: Vector3) -> void:
	var flat := Vector3(target.x, position.y, target.z)
	if flat.distance_to(position) > 0.01:
		rotation.y = atan2(position.x - flat.x, position.z - flat.z)
