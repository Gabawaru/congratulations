extends "res://scripts/nuit/touch_controls.gd"
# The touch controls of the story mode: those of the arcade, plus what the town asks for. On foot: crouch, aim, shoot,
# the next thing to hold. At the wheel: the stick steers, the right thumb has the pedals (held down, and one may slide
# from one to the other). During a scene or a mini-game, touches are clicks.

const PEDALS := ["gas", "brake", "hand", "nitro"]

var gas: float:
	get: return 1.0 if "gas" in _held.values() or nitro else 0.0
var brake: float:
	get: return 1.0 if "brake" in _held.values() else 0.0
var hand: bool:
	get: return "hand" in _held.values()
var nitro: bool:
	get: return "nitro" in _held.values()
var _held := {}  # finger -> pedal


func wheel() -> float:
	return signf(_stick.x) * pow(absf(_stick.x), 1.35) if absf(_stick.x) > 0.08 else 0.0


func _blocked() -> bool:
	return game.busy()


func _driving() -> bool:
	return game.ride != null and game.seat == 0


func _buttons() -> Array:
	var s := _canvas.size
	var out := []
	if game.ride != null:
		out.append(["use", Vector2(s.x - 480, s.y - 84), 50.0, _verb()])
		if _driving():
			out.append_array([["gas", Vector2(s.x - 128, s.y - 170), 86.0, "Gaz"], ["brake", Vector2(s.x - 320, s.y - 112), 66.0, "Frein"], ["hand", Vector2(s.x - 330, s.y - 268), 50.0, "Dérape"]])
			if game.ride.engine >= 2:
				out.append(["nitro", Vector2(s.x - 150, s.y - 335), 50.0, "Nitro"])
	elif game.arms.photo_mode():
		out.append_array([["shoot", Vector2(s.x - 150, s.y - 190), 76.0, "Photo"], ["aim", Vector2(s.x - 330, s.y - 130), 54.0, "Selfie"], ["zoom", Vector2(s.x - 330, s.y - 270), 50.0, "Zoom"], ["away", Vector2(s.x - 110, s.y - 370), 50.0, "Ranger"]])
	else:
		out.append_array([
			["use", Vector2(s.x - 150, s.y - 190), 76.0, _verb()],
			["jump", Vector2(s.x - 310, s.y - 105), 56.0, "Saut"],
			["run", Vector2(s.x - 320, s.y - 265), 50.0, "Courir"],
			["light", Vector2(s.x - 110, s.y - 370), 50.0, "Lampe"],
			["crouch", Vector2(s.x - 440, s.y - 70), 46.0, "Bas"],
		])
		if game.arms.owned() > 0:
			out.append(["arm", Vector2(s.x - 232, s.y - 390), 46.0, game.arms.name_of_held()])
			if game.arms.held != "":
				out.append(["shoot", Vector2(s.x - 455, s.y - 210), 62.0, "Tir"])
				out.append(["aim", Vector2(s.x - 450, s.y - 340), 46.0, "Viser"])
	var top := [["menu", "Menu"], ["phone", "Tél."], ["view", "Vue"], ["stuck", "Coincé"]]
	if game.ride != null:
		top = [["menu", "Menu"], ["phone", "Tél."], ["horn", "Klaxon"], ["radio", "Radio"]]
	else:
		top.append(["emotes", "Gestes"])
	if not game.alone():
		top.append_array([["ping", "Ping"], ["chat", "Chat"]])
	for i in top.size():
		out.append([top[i][0], Vector2(s.x - 60 - i * 90, 62), 40.0, top[i][1]])
	return out


# The first word of what E would do; the whole of it is written at the bottom of the screen.
func _verb() -> String:
	var kind: String = game.act.get("kind", "")
	if kind == "":
		return ""
	if kind in ["friend", "citizen"]:
		return "Parler"
	if kind == "pet":
		return "Boulon"
	var word: String = String(game.act.get("text", "")).trim_prefix("E : ").get_slice(" ", 0)
	return word.left(1).to_upper() + word.substr(1)


func _is_on(b: Array) -> bool:
	return b[0] in _held.values() or b[0] == "crouch" and game.crouched or b[0] == "aim" and (game.arms.aiming or game.arms.selfie) or super(b)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed and _held.has(event.index):
		_held.erase(event.index)
		get_viewport().set_input_as_handled()
		return
	if _driving() and not _blocked() and (event is InputEventScreenTouch and event.pressed or event is InputEventScreenDrag and _held.has(event.index)):
		var b := _button_at(event.position - _canvas.global_position)
		if b in PEDALS:
			visible = true
			_held[event.index] = b
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenDrag and event.index == _look_touch and game.ride != null and not _blocked():
		game.turn_view(event.relative * LOOK_SENSITIVITY)
		get_viewport().set_input_as_handled()
		return
	super(event)


func _process(delta: float) -> void:
	if not _held.is_empty() and (_blocked() or not _driving()):
		_held.clear()
	super(delta)


func _press(action: String) -> void:
	match action:
		"use": game.use()
		"jump": player.queue_jump()
		"run":
			_running = not _running
			_apply_stick()
		"light": player.toggle_flashlight()
		"crouch": game.crouch()
		"arm", "zoom": game.arms.next(1)
		"shoot": game.arms.shoot()
		"aim": game.arms.toggle_aim()
		"away": game.arms.photo(false)
		"menu": game.open_pause()
		"phone": game.ui.open_phone()
		"view": player.toggle_view()
		"stuck": game.unstick()
		"emotes": game.ui.open_emotes()
		"ping": game.ping_ahead()
		"chat": game.open_chat()
		"horn": game.ask("horn", [game.ride.id])
		"radio": game.next_radio()


# At the wheel, the stick only steers.
func _apply_stick() -> void:
	if game.ride == null:
		super()
		return
	for action in ["move_left", "move_right", "move_forward", "move_back", "run"]:
		Input.action_release(action)
