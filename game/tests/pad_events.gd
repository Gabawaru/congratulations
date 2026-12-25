extends RefCounted
# A game controller for the tests: the same events a real one sends, through Input, so that they
# cross the actions, the menus and _unhandled_input like the player's own. Real ones arrive between
# two physics ticks, and Godot's menus rely on it: so do these (hence the await).

const Pad := preload("res://scripts/nuit/pad.gd")


static func button(index: int, pressed: bool) -> void:
	await Engine.get_main_loop().process_frame
	_button(index, pressed)


# Pressed and released before the game sees either.
static func tap(index: int) -> void:
	await Engine.get_main_loop().process_frame
	_button(index, true)
	_button(index, false)


static func axis(index: int, value: float) -> void:
	await Engine.get_main_loop().process_frame
	_axis(index, value)


# Puts the controller down: sticks centred, and the game back to naming the keys.
static func rest() -> void:
	await Engine.get_main_loop().process_frame
	for index in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT]:
		_axis(index, 0.0)
	Pad.active = false


static func _button(index: int, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func _axis(index: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = index
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()
