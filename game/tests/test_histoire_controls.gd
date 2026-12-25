extends "res://tests/story_case.gd"
# The town played with a controller, then with fingers: the same events as the real ones, through Input.

const Pad := preload("res://scripts/nuit/pad.gd")
const PadEvents := preload("res://tests/pad_events.gd")
const Touch := preload("res://scripts/histoire/story_touch.gd")

var _game: Node3D


func _flat() -> Vector2:
	return Roads.flat(_game.player.global_position)


# How far one goes in that many seconds.
func _goes(seconds: float) -> float:
	var from := _flat()
	await _pass(seconds)
	return from.distance_to(_flat())


func _pass(seconds: float) -> void:
	await _wait(func() -> bool: return false, seconds)


func _tap(button: int, seconds := 0.6) -> void:
	await PadEvents.button(button, true)
	await PadEvents.button(button, false)
	await _pass(seconds)


# A car in front of the player, on a straight street; its number.
func _car_there() -> int:
	var lane: Array = _game.lane_near(Vector2(100.0, 178.0))
	var id: int = _game.bring_car("berline", "#e8506a", Vector3(lane[0].x, 0.1, lane[0].y), lane[1], {})
	await _pass(0.5)
	var car: Node3D = _game.car(id)
	_game.place_player(car.global_position - car.global_basis.x * 1.9, car.rotation.y - PI / 2.0)
	await _pass(0.5)
	return id


func test_the_town_with_a_controller() -> String:
	_game = await _town(["arrivee", "porte"])
	if _game == null:
		return "the town did not open"
	_calm(_game)
	var out := await _with_a_controller()
	await PadEvents.rest()
	await _close(_game)
	return out


func _with_a_controller() -> String:
	_game.place_player(Places.at("beach") + Vector3(6, 0, 0), PI / 2.0)
	await _pass(0.5)
	await PadEvents.axis(JOY_AXIS_LEFT_Y, -1.0)
	var far: float = await _goes(1.0)
	if far < 2.0:
		return "the stick moves one %.1f m in a second" % far
	await _tap(Pad.GALLERY, 0.3)
	if not _game.ui.is_phone():
		return "Select does not open the phone"
	far = await _goes(1.0)
	if far > 0.1:
		return "one walks behind the open phone: %.1f m" % far
	await PadEvents.axis(JOY_AXIS_LEFT_Y, 0.0)
	await _tap(Pad.BACK)
	if _game.ui.is_open():
		return "B does not put the phone away"
	await _tap(JOY_BUTTON_DPAD_UP)
	for b: Button in _game.ui.panel.find_children("*", "Button", true, false):
		if b.text == "S'asseoir":
			b.grab_focus()
	var floor_y: float = _game.player.global_position.y
	await _tap(JOY_BUTTON_A, 0.3)
	if _game.pose != "sit" or absf(_game.player.global_position.y - floor_y) > 0.05:
		return "A chose to sit and made one jump (« %s »)" % _game.pose
	var id: int = await _car_there()
	var car: Node3D = _game.car(id)
	await _tap(Pad.USE, 1.0)
	if _game.ride != car:
		return "X does not take the wheel (%s)" % _game.act.get("text", "nothing offered")
	await PadEvents.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _pass(1.5)
	if car.speed < 7.0:
		return "RT: %.1f m/s after a second and a half" % car.speed
	var yaw: float = car.rotation.y
	await PadEvents.axis(JOY_AXIS_LEFT_X, -0.8)
	await _pass(0.5)
	await PadEvents.axis(JOY_AXIS_LEFT_X, 0.0)
	if angle_difference(yaw, car.rotation.y) < 0.2:
		return "the stick to the left turns it by %.2f" % angle_difference(yaw, car.rotation.y)
	await PadEvents.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await PadEvents.axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	var stops: bool = await _wait(func() -> bool: return car.speed < 0.6, 3.0)
	await PadEvents.axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	if not stops:
		return "LT does not stop it: %.1f m/s" % car.speed
	await _wait(func() -> bool: return absf(car.speed) < 0.6, 3.0)
	await _tap(Pad.USE, 1.0)
	return "" if _game.ride == null else "X does not leave the car"


# --- with fingers ---

func _finger(index: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = _game.get_viewport().get_screen_transform() * at
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _slide(index: int, at: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = _game.get_viewport().get_screen_transform() * at
	e.relative = by
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _place_of(button: String) -> Vector2:
	for b: Array in _game.touch._buttons():
		if b[0] == button:
			return _game.touch._canvas.global_position + b[1]
	return Vector2.INF


func _press(button: String, seconds := 0.5) -> bool:
	var at := _place_of(button)
	if at == Vector2.INF:
		return false
	_finger(4, at, true)
	await _pass(0.1)
	_finger(4, at, false)
	await _pass(seconds)
	return true


func test_the_town_with_fingers() -> String:
	Touch.asked = true
	_game = await _town(["arrivee", "porte"])
	var out := "the town did not open"
	if _game != null:
		_calm(_game)
		out = await _with_fingers()
		await _close(_game)
	Touch.asked = false
	Pad.touch = false
	Input.emulate_mouse_from_touch = true
	(Engine.get_main_loop() as SceneTree).root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	return out


func _with_fingers() -> String:
	if _game.touch == null:
		return "no touch controls"
	_game.place_player(Places.at("beach") + Vector3(6, 0, 0), PI / 2.0)
	await _pass(0.5)
	var stick := Vector2(210, _game.touch._canvas.size.y - 200)
	_finger(1, stick, true)
	_slide(1, stick + Vector2(0, -100), Vector2(0, -100))
	var walked: float = await _goes(1.0)
	_slide(1, stick + Vector2(0, -190), Vector2(0, -90))
	var ran: float = await _goes(1.0)
	_finger(1, stick, false)
	if walked < 2.0 or ran < walked * 1.4:
		return "the stick: %.1f m walking, %.1f m pushed further" % [walked, ran]
	for b: Array in [["crouch", func() -> bool: return _game.crouched], ["light", func() -> bool: return _game.player.flashlight.visible], ["phone", func() -> bool: return _game.ui.is_phone()]]:
		if not await _press(b[0]) or not b[1].call():
			return "the button « %s » does nothing" % b[0]
	var away: Array = _game.ui.panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Ranger le téléphone")
	if away.is_empty():
		return "nothing to put the phone away with"
	var at: Vector2 = away[0].get_global_rect().get_center()
	_finger(5, at, true)
	await _pass(0.1)
	_finger(5, at, false)
	await _pass(0.4)
	if _game.ui.is_open():
		return "a finger on a panel's button is not a click"
	await _press("crouch")
	var id: int = await _car_there()
	var car: Node3D = _game.car(id)
	await _press("use", 1.0)
	if _game.ride != car:
		return "the big button does not take the wheel"
	var gas := _place_of("gas")
	_finger(3, gas, true)
	await _pass(1.5)
	if car.speed < 7.0:
		return "« Gaz »: %.1f m/s after a second and a half" % car.speed
	var brake := _place_of("brake")
	_slide(3, brake, brake - gas)  # the thumb slides from one pedal to the other
	var stops: bool = await _wait(func() -> bool: return car.speed < 0.6, 3.0)
	_finger(3, brake, false)
	if not stops:
		return "the thumb on « Frein » does not stop it: %.1f m/s" % car.speed
	await _wait(func() -> bool: return absf(car.speed) < 0.6, 3.0)
	await _press("use", 1.0)
	return "" if _game.ride == null else "the big button does not leave the car"
