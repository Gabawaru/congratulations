extends CanvasLayer
# Touch screen controls of Nuit Blanche (phones, tablets; -- --touch on a PC to try them): a stick
# appears under the left thumb to walk (pushed well past its edge: run), dragging on the right half
# looks around, round buttons jump, run, light the lamp and do what can be done here (their label
# says it), and a top row opens the menu, the view, a ping, the chat, the gallery and "coincé" (K).
# While a panel or the chat is open, touches are plain clicks again. A game controller hides them
# (the screen is free) until the next touch.

const Pad := preload("res://scripts/nuit/pad.gd")
const SafeArea := preload("res://scripts/nuit/safe_area.gd")
const STICK_RADIUS := 110.0
const LOOK_SENSITIVITY := 0.006
const STICK_SIDE := 0.45  # share of the screen width, from the left, where a touch grabs the stick
const SPRINT := 1.45  # times the stick's radius: a thumb this far from its middle runs
const AMBER := Color(1, 0.78, 0.25)
const VERBS := {"shut": "Ouvrir", "girl": "Parler", "floors": "Descendre", "revive": "Relever",
	"escort": "Suis-moi", "elevator": "Remonter", "leave_moment": "Salon"}

var game: Node  # nuit.gd
var player: CharacterBody3D
var _canvas: Control
var _stick_touch := -1
var _stick_center := Vector2.ZERO
var _stick := Vector2.ZERO
var _look_touch := -1
var _running := false  # by the button
var _sprinting := false  # by the stick


static var asked := false  # by a test: as on a phone


static func wanted() -> bool:
	return asked or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "--touch" in OS.get_cmdline_user_args()


func _ready() -> void:
	layer = 5
	_canvas = SafeArea.new()
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)


func _blocked() -> bool:
	return game.ui.is_open() or game.ui.chat_open() or game.tale.on()


func _process(_delta: float) -> void:
	var blocked := _blocked()
	Input.emulate_mouse_from_touch = blocked  # panel buttons need clicks; the game does not
	if blocked and (_stick_touch != -1 or _look_touch != -1 or _running or _sprinting):
		_release_all()
	_canvas.queue_redraw()


# [action, centre, radius, label] for what can be done right now.
func _buttons() -> Array:
	var s := _canvas.size
	var out := [
		["use", Vector2(s.x - 150, s.y - 190), 76.0, _verb()],
		["jump", Vector2(s.x - 310, s.y - 105), 56.0, "Saut"],
		["run", Vector2(s.x - 320, s.y - 265), 50.0, "Courir"],
		["light", Vector2(s.x - 110, s.y - 370), 50.0, "Lampe"],
	]
	var top := [["menu", "Menu"], ["view", "Vue"], ["ping", "Ping"], ["stuck", "Coincé"]]
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		top.append(["chat", "Chat"])
	if game.phase == "hub" and game.moment == null:
		top.append(["gallery", "Galerie"])
	for i in top.size():
		out.append([top[i][0], Vector2(s.x - 60 - i * 92, 62), 40.0, top[i][1]])
	if game.moment != null:
		out.append(["next", Vector2(s.x - 330, s.y - 420), 50.0, "Anim."])
	return out


# What the big button does here and now, or "" when there is nothing to do.
func _verb() -> String:
	var kind: String = game.act.get("kind", "")
	if kind == "door":
		return "Ouvrir" if game.act.open else "Fermer"
	return VERBS.get(kind, "")


func _is_on(b: Array) -> bool:
	return b[0] == "run" and (_running or _sprinting) or b[0] == "light" and player.flashlight.visible or b[0] == "use" and b[3] != ""


func _button_at(at: Vector2) -> String:
	for b: Array in _buttons():
		if at.distance_to(b[1]) <= b[2] + 8.0:
			return b[0]
	return ""


func _input(event: InputEvent) -> void:
	if Pad.note(event):
		visible = false
		return
	if event is InputEventScreenTouch:
		visible = true
	if _blocked() or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var at: Vector2 = event.position - _canvas.global_position
	if event is InputEventScreenTouch:
		if event.pressed:
			var b := _button_at(at)
			if b != "":
				if not game.ui.lift.covers():  # else it only goes past the loading screen
					_press(b)
			elif at.x < _canvas.size.x * STICK_SIDE and _stick_touch == -1:
				_stick_touch = event.index
				_stick_center = at
				_stick = Vector2.ZERO
			elif _look_touch == -1:
				_look_touch = event.index
		elif event.index == _stick_touch:
			_stick_touch = -1
			_stick = Vector2.ZERO
			_sprinting = false
			_apply_stick()
		elif event.index == _look_touch:
			_look_touch = -1
	elif event.index == _stick_touch:
		var push := (at - _stick_center) / STICK_RADIUS
		_stick = push.limit_length(1.0)
		_sprinting = push.length() > SPRINT
		_apply_stick()
	elif event.index == _look_touch:
		player.look(event.relative, LOOK_SENSITIVITY)
	get_viewport().set_input_as_handled()


func _press(action: String) -> void:
	match action:
		"use": game._use()
		"jump": player.queue_jump()
		"run":
			_running = not _running
			_apply_stick()
		"light": player.toggle_flashlight()
		"menu": game._open_pause()
		"view": player.toggle_view()
		"ping": game._ping_ahead()
		"stuck": game._unstick()
		"chat": game._open_chat()
		"gallery": game._toggle_gallery()
		"next": game._next_moment_anim(1)


func _apply_stick() -> void:
	var v := _stick if _stick.length() > 0.15 else Vector2.ZERO
	_set_action("move_left", maxf(0.0, -v.x))
	_set_action("move_right", maxf(0.0, v.x))
	_set_action("move_forward", maxf(0.0, -v.y))
	_set_action("move_back", maxf(0.0, v.y))
	_set_action("run", 1.0 if _running or _sprinting else 0.0)


func _set_action(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_all() -> void:
	_stick_touch = -1
	_look_touch = -1
	_stick = Vector2.ZERO
	_running = false
	_sprinting = false
	_apply_stick()


func _draw_controls() -> void:
	if _blocked():
		return
	var white := Color(1, 1, 1, 0.9)
	if _stick_touch != -1:
		_canvas.draw_circle(_stick_center, STICK_RADIUS, Color(0, 0, 0, 0.2))
		_canvas.draw_arc(_stick_center, STICK_RADIUS, 0.0, TAU, 64, Color(AMBER, 0.8) if _sprinting else Color(1, 1, 1, 0.35), 4.0, true)
		_canvas.draw_circle(_stick_center + _stick * STICK_RADIUS, 44.0, Color(AMBER, 0.6) if _sprinting else Color(1, 1, 1, 0.45), true, -1.0, true)
	else:
		var spot := Vector2(210, _canvas.size.y - 200)
		_canvas.draw_arc(spot, STICK_RADIUS, 0.0, TAU, 64, Color(1, 1, 1, 0.16), 3.0, true)
		_canvas.draw_circle(spot, 40.0, Color(1, 1, 1, 0.1), true, -1.0, true)
	for b: Array in _buttons():
		var at: Vector2 = b[1]
		var r: float = b[2]
		var on := _is_on(b)
		var idle: bool = b[0] == "use" and b[3] == ""
		_canvas.draw_circle(at, r, Color(AMBER, 0.3) if on else Color(0, 0, 0, 0.12 if idle else 0.34), true, -1.0, true)
		_canvas.draw_arc(at, r, 0.0, TAU, 48, Color(AMBER, 0.95) if on else Color(1, 1, 1, 0.16 if idle else 0.4), 3.0, true)
		match b[0]:
			"use":
				if b[3] != "":
					_write(at, r, b[3], 25)
			"jump":
				_line(at, [Vector2(-15, -2), Vector2(0, -19), Vector2(15, -2)], white)
				_line(at, [Vector2(0, -17), Vector2(0, 9)], white)
				_write(at + Vector2(0, 26), r, b[3], 15)
			"run":
				for x in [-13, 3]:
					_line(at, [Vector2(x, -19), Vector2(x + 12, -8), Vector2(x, 3)], white)
				_write(at + Vector2(0, 21), r, b[3], 14)
			"light":
				_line(at, [Vector2(-20, -12), Vector2(-3, -12), Vector2(4, -17), Vector2(4, 1), Vector2(-3, -4), Vector2(-20, -4), Vector2(-20, -12)], white)
				for ray: Array in [[Vector2(10, -14), Vector2(19, -18)], [Vector2(11, -8), Vector2(21, -8)], [Vector2(10, -2), Vector2(19, 2)]]:
					_line(at, ray, white)
				_write(at + Vector2(0, 21), r, b[3], 14)
			_:
				_write(at, r, b[3], 20 if r > 45.0 else 16)


func _line(at: Vector2, points: Array, color: Color) -> void:
	_canvas.draw_polyline(PackedVector2Array(points.map(func(p: Vector2) -> Vector2: return at + p)), color, 3.5, true)


func _write(at: Vector2, r: float, text: String, size: int) -> void:
	var font := ThemeDB.fallback_font
	while size > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > r * 1.75:
		size -= 1
	_canvas.draw_string(font, at + Vector2(-r, size * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, size, Color.WHITE)
