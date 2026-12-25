extends "res://tests/nuit_case.gd"
# Nuit Blanche played headless in solo: hub, a night on -1, the hunters, the difficulties,
# a rescue, a moment, every level reachable from its elevator and closed, E's prompt, K to get
# unstuck, the touch controls, the keyboard of a phone and the calls it gets, the chat and the pings,
# the addresses typed in "Rejoindre", and a game controller in the game, its menus and the title screen.

const TouchControls := preload("res://scripts/nuit/touch_controls.gd")
const MenuScene := preload("res://scenes/nuit_menu.tscn")
const PadEvents := preload("res://tests/pad_events.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Lift := preload("res://scripts/nuit/lift.gd")
const SafeArea := preload("res://scripts/nuit/safe_area.gd")
const Options := preload("res://scripts/nuit/options.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const ArcadeModel := preload("res://scripts/nuit/nuit_model.gd")
const StoryModel := preload("res://scripts/histoire/story_model.gd")


func test_rescue_night_then_hub() -> String:
	var game := _start()
	if not await _until(game, func(): return game._arrived and game.phase == "hub"):
		await _stop(game)
		return "hub never got ready"
	game._req("start", [0])
	if not await _until(game, func(): return game.phase == "night" and game._arrived):
		await _stop(game)
		return "night -1 never started"
	var problem := ""
	if game.hunters.size() != 2 or game.tokens.size() != 8 or game.girl.is_empty():
		problem = "night -1 should have 2 hunters, 8 tokens and a girl (%d, %d, %s)" % [game.hunters.size(), game.tokens.size(), game.girl.get("key")]
	for h in game.hunters:  # out of the way for this test
		h.stun = 1000.0
	var key: String = game.girl.get("key", "")
	if problem == "":
		game.player.global_position = game.tokens[0].pos  # walking onto a token picks it up
		await _frames(3)
		if game.found != 1:
			problem = "token not picked up"
	if problem == "":
		game.player.global_position = game.girl.node.global_position + Vector3(0.5, 0, 0)
		game._use()
		if game.girl.following != 1:
			problem = "E near the girl should make her follow"
	if problem == "":
		game.player.global_position = game.elevator
		game.girl.pos = game.elevator + Vector3(1, 0, 0)
		game._use()
		if not await _until(game, func(): return game.phase == "hub" and game._arrived and game.hub_girls.has(key)):
			problem = "back at the elevator with her: she should be rescued and in the hub"
	if problem == "" and (game.model.state.tokens != 1 or not FileAccess.file_exists(SAVE)):
		problem = "the night's token should be saved (%d)" % game.model.state.tokens
	await _stop(game)
	return problem


# Caught alone: back in the Salon at once, on their feet, with the music of a lost night.
func test_caught_alone_stands_up_in_the_salon() -> String:
	var game := _start()
	if not await _until(game, func(): return game._arrived and game.phase == "hub"):
		await _stop(game)
		return "hub never got ready"
	game._req("start", [0])
	if not await _until(game, func(): return game.phase == "night" and game._arrived):
		await _stop(game)
		return "night -1 never started"
	var problem := ""
	if not game._dj.now() in game._dj._moments.pizzeria.tracks:
		problem = "the pizzeria plays %s" % game._dj.now()
	var h: Dictionary = game.hunters[0]
	h.anim = game.HUNTS
	h.node.global_position = game.player.global_position + Vector3(2, 0, 0)
	game._feel_danger(0.016)
	if problem == "" and not game._dj.now() in game._dj._moments.poursuite.tracks:
		problem = "with a hunter running at the player, what plays is %s" % game._dj.now()
	game._event("downed", [1])
	game._check_wipe()
	if problem == "" and not await _until(game, func(): return game._arrived and game.phase == "hub"):
		problem = "caught, and never back in the Salon"
	await _frames(40)  # longer than the fall
	if problem == "" and (absf(game.player.camera.rotation.z) > 0.01 or absf(game.player.head.position.y - game.player.eye_height) > 0.02):
		problem = "back in the Salon lying on the floor (roll %.2f, eyes at %.2f)" % [game.player.camera.rotation.z, game.player.head.position.y]
	if problem == "" and not game._dj.now() in game._dj._moments.perdu.tracks:
		problem = "after a lost night the Salon plays %s" % game._dj.now()
	await _stop(game)
	return problem


func test_hunter_catches_then_flashlight_stuns() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	game._req("start", [0])
	if not await _until(game, func(): return game.phase == "night" and game._arrived):
		await _stop(game)
		return "night never started"
	var problem := ""
	var h: Dictionary = game.hunters[0]
	game.hunters[1].stun = 1000.0
	# Light on, looking straight at the hunter a few metres ahead: it gets stunned.
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var cell: Vector3 = game.grid.points[0]
	var spot := Vector3.INF
	for p: Vector3 in game.grid.points:  # a cell 3-5 m away with nothing in between
		if p.distance_to(cell) > 3.0 and p.distance_to(cell) < 5.0 and game._sees(space, p + Vector3.UP * 1.6, cell + Vector3.UP * 1.2):
			spot = p
			break
	if spot == Vector3.INF:
		await _stop(game)
		return "no pair of cells in sight of each other"
	h.pos = cell
	h.path = []
	h.wait = 1000.0  # it stays put
	game._calm = 1000.0
	game.player.global_position = spot
	game.player.look_at(Vector3(cell.x, spot.y, cell.z))
	var flat := Vector2(cell.x - spot.x, cell.z - spot.z).length()
	game.player.head.rotation = Vector3(atan2(cell.y + 1.2 - spot.y - 1.6, flat), 0, 0)
	game.player.flashlight.visible = true
	game.battery = 100.0
	for i in 90:
		game._hunter(h, 1.0 / 60.0, 0.0, game.get_world_3d().direct_space_state)
		if h.stun > 0.0:
			break
	if h.stun <= 0.0:
		problem = "a beam held on the hunter should stun it"
	# Light off, hunter on the player: caught; solo = night lost, back to the hub with nothing.
	game.player.flashlight.visible = false
	h.stun = 0.0
	h.flee = 0.0
	h.pos = game.player.global_position
	game._simulate(1.0 / 60.0)
	if problem == "" and not await _until(game, func(): return game.phase == "hub"):
		problem = "caught alone: the night should end"
	if problem == "" and (game.model.state.tokens != 0 or game.model.rescued_count() != 0):
		problem = "a lost night keeps nothing"
	await _stop(game)
	return problem


func test_moment_only_in_private_room() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var scene_id := ""
	for id in game.model.scenes_of("fexa"):
		scene_id = id
		break
	game._start_moment(scene_id, "map_fnop_cuarto")
	await _frames(4)
	var problem := "" if game.moment == null else "a locked scene must not play"
	game.model.state.girls["fexa"] = {"trust": 100, "outfit": "", "colour": ""}
	game._start_moment(scene_id, "map_fnop_salon")
	await _frames(4)
	if problem == "" and game.moment != null:
		problem = "the hub is not a private room"
	game._start_moment(scene_id, "map_fnop_cuarto")
	await _until(game, func(): return game._moment_scene != null, 60)
	if problem == "" and game._moment_scene == null:
		problem = "unlocked scene should play in the Chambre"
	if problem == "" and game.spawner.find_children("*", "", false, false).any(func(n): return String(n.get_meta("catalog_id", "")).begins_with("scene_")):
		problem = "a scene ended up in the hub spawner"
	if problem == "":
		game._use()  # E: back to the hub
		await _frames(2)
		if game.moment != null:
			problem = "E should leave the moment"
	await _stop(game)
	return problem


# Every basement of the list opens, everything in it can be reached from the elevator, its doors open
# and close, and the player cannot leave it.
func test_every_level_is_whole() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problems: Array = []
	var seen := {}
	for i in game.Model.FLOORS.size():
		var level: String = game.Model.FLOORS[i].level
		if seen.has(level):
			continue
		seen[level] = true
		if not ResourceLoader.exists(game.Cast.decor(level)):
			problems.append("%s was not prepared" % level)
			continue
		game.model.state.deepest = i
		game._req("start", [i])
		if not await _until(game, func(): return game.phase == "night" and game._arrived, 900):
			problems.append("%s never opened" % level)
			break
		if game.grid.size() < 400:
			problems.append("%s is small: %d cells" % [level, game.grid.size()])
		var spots: Array = game.tokens.map(func(t): return t.pos) + game.batteries.map(func(b): return b.pos) + game.hunters.map(func(h): return h.pos)
		spots.append(game.girl.pos)
		for p: Vector3 in spots:
			var path: Array = game.grid.path(game.elevator, p)
			if path.is_empty() or (path.back() as Vector3).distance_to(p) > 0.1:
				problems.append("%s: %s cannot be walked to from the elevator" % [level, p])
		var moving: int = game.map.doors.filter(func(d): return d.node != null).size()
		if moving < 2:
			problems.append("%s has %d doors that open" % [level, moving])
		problems.append_array(_wrong_buttons(game, level))
		game.player.global_position = game.elevator + Vector3(0, 60, 0)  # out of the level: brought back
		if not await _until(game, func(): return game.player.global_position.distance_to(game.elevator) < 3.0, 200):
			problems.append("%s: a player out of the level should be brought back (%s)" % [level, game.player.global_position])
		game._finish_night(false, false)
		await _until(game, func(): return game._arrived and game.phase == "hub")
	await _stop(game)
	return "; ".join(problems)


# Every shutter has a button on each side and the Backroom's five keypads work: whoever stands in front
# of one and faces it gets its door with E, and it changes when the door does.
func _wrong_buttons(game: Node3D, level: String) -> Array:
	var problems: Array = []
	var map: Node3D = game.map
	var beside := {}
	game.girl.following = 1  # lost right beside a button, she would answer first
	for b: Dictionary in map.buttons:
		beside[b.door] = beside.get(b.door, 0) + 1
		var spot: Vector3 = b.at + b.facing * 0.8
		var floor: Vector3 = game.grid.nearest(spot)
		if Vector2(floor.x - spot.x, floor.z - spot.z).length() > 0.7:
			problems.append("%s: nobody can stand in front of the button at %s" % [level, b.at])
		game.player.global_position = Vector3(spot.x, floor.y, spot.z)
		game.player.look_at(game.player.global_position - b.facing)
		var act: Dictionary = game._interaction()
		if act.get("kind") != "door" or act.get("door") != b.door:
			problems.append("%s: the button at %s should work door %d (%s)" % [level, b.at, b.door, act])
		var open: bool = map.doors[b.door].open
		var look: Mesh = b.node.mesh
		map.set_door(b.door, not open, true)
		if b.node.mesh == look:
			problems.append("%s: the button at %s does not show that its door moved" % [level, b.at])
		map.set_door(b.door, open, true)
	for i in map.doors.size():
		if map.doors[i].kind == "slide" and beside.get(i, 0) != 2:
			problems.append("%s: shutter %d at %s has %d buttons" % [level, i, map.door_at(i), beside.get(i, 0)])
	if level == "backroom" and map.buttons.size() != 5:
		problems.append("the Backroom has %d keypads that work" % map.buttons.size())
	return problems


# In Hardcore, a press of the lamp only switches it; the elevator's panel changes the difficulty.
func test_hardcore_needs_aim_and_the_panel_sets_it() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problems: Array = []
	game.player.global_position = game.elevator
	game._use()
	var picks: Array = game.ui.panel.find_children("*", "Button", true, false).filter(func(b): return b.text == "Hardcore")
	if picks.size() != 1:
		await _stop(game)
		return "the elevator should offer the difficulties"
	picks[0].pressed.emit()
	if game.model.state.difficulty != 3 or not game.ui.is_open():
		problems.append("Hardcore should be chosen, the panel still open (%d)" % game.model.state.difficulty)
	game.ui.close()
	game._req("start", [0])
	if not await _until(game, func(): return game.phase == "night" and game._arrived):
		await _stop(game)
		return "night never started"
	if game.hunters.size() != 4:
		problems.append("two more hunters in Hardcore (%d)" % game.hunters.size())
	var h: Dictionary = game.hunters[0]
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var pair := _two_cells_in_sight(game)
	h.pos = pair[0]
	h.wait = 1000.0
	game.player.global_position = pair[1]
	game.player.look_at(Vector3(pair[0].x, pair[1].y, pair[0].z))
	game.player.flashlight.visible = false
	game.player.toggle_flashlight()
	if h.stun > 0.0 or not game.player.flashlight.visible:
		problems.append("in Hardcore a press should only light the lamp")
	game._req("flash", [game.player.camera.global_position, -game.player.camera.global_basis.z])
	if h.stun > 0.0:
		problems.append("nor should the host accept a flash")
	for i in 90:
		game._hunter(h, 1.0 / 60.0, 0.0, space)
	if h.stun <= 0.0:
		problems.append("held on it, the beam should dazzle")
	await _stop(game)
	return "; ".join(problems)


# Two cells 4 to 7 m apart, on the same floor, with nothing in between.
func _two_cells_in_sight(game: Node3D) -> Array:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for i in range(0, game.grid.size(), 20):
		var cell: Vector3 = game.grid.points[i]
		for p: Vector3 in game.grid.points:
			if p.distance_to(cell) > 4.0 and p.distance_to(cell) < 7.0 and absf(p.y - cell.y) < 0.2 \
					and game._sees(space, p + Vector3.UP * 1.45, cell + Vector3.UP * 1.2):
				return [cell, p]
	return []


# What a client receives while its basement is still loading waits for its arrival.
func test_a_slow_client_catches_up() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	game._req("start", [0])
	if not await _until(game, func(): return game.phase == "night" and game._arrived):
		await _stop(game)
		return "night never started"
	for h in game.hunters:
		h.stun = 1000.0
	var problems: Array = []
	var door := -1
	for i in game.map.doors.size():
		if game.map.doors[i].node != null and not game.map.doors[i].open:
			door = i
	game._arrived = false
	game._event("take", [2, 1])
	game._event("door", [door, true])
	if game.found != 0 or game.map.doors[door].open:
		problems.append("nothing should happen before the arrival")
	game._arrive()
	if game.found != 1 or not game.tokens[2].taken or not game.map.doors[door].open:
		problems.append("the token and the door should be caught up (%d, %s)" % [game.found, game.map.doors[door].open])
	# A peer still loading is not hunted, and nobody is lost while it is on its way.
	game.peers[7] = game._peer_entry("Lent")
	game._away[7] = true
	if game._alive_peers() != [1]:
		problems.append("someone still loading should not be hunted (%s)" % [game._alive_peers()])
	game.downed[1] = true
	game._check_wipe()
	if game.phase != "night":
		problems.append("the night should wait for them")
	await _stop(game)
	return "; ".join(problems)


func test_e_prompt_names_what_it_does() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problem := ""
	game.player.global_position = game.elevator
	if game._interaction().get("kind", "") != "floors":
		problem = "at the elevator E should open the floors (%s)" % game._interaction()
	game.model.state.girls["fexa"] = {"trust": 0, "outfit": "", "colour": ""}
	game._spawn_hub_girls()
	var her: Node3D = game.hub_girls.get("fexa")
	if problem == "" and her == null:
		problem = "a rescued girl should stand in the hub"
	if problem == "":
		# Third person, 1.5 m in front of her and facing her: the camera is 3 m behind the player.
		var at: Vector3 = her.global_position + Vector3(0, 0, 1.5)
		game.player.global_position = at
		game.player.look_at(Vector3(her.global_position.x, at.y, her.global_position.z))
		game.player.third_person = true
		game.player.camera.position = Vector3(0, 0.3, game.player.THIRD_PERSON_DISTANCE)
		await _frames(2)
		var act: Dictionary = game._interaction()
		if act.get("kind", "") != "girl" or act.get("key", "") != "fexa" or not "Fexa" in act.get("text", ""):
			problem = "facing Fexa in third person, E should talk to her (%s)" % act
	await _stop(game)
	return problem


# An outfit chosen just before going down, whose file was still being read, is on her when back.
func test_an_outfit_chosen_too_late_is_worn_on_return() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	game.model.state.girls["marie"] = {"trust": 0, "outfit": "", "colour": ""}
	game._spawn_hub_girls()
	if not game.hub_girls.has("marie"):
		await _stop(game)
		return "a rescued girl should stand in the hub"
	game._descend(0, 0, "fexa")
	game.model.state.girls["marie"].outfit = "Noël"
	await _until(game, func(): return game._arrived and game.phase == "night")
	game._enter_hub([])
	await _until(game, func(): return game._arrived and game.phase == "hub")
	await _frames(2)
	var worn: String = game.hub_girls["marie"].get_meta("outfit", "") if game.hub_girls.has("marie") else "?"
	var count := 0
	for node in game.spawner.get_children():
		count += int(node.get_meta("girl", "") == "marie" and not node.is_queued_for_deletion())
	await _stop(game)
	return "" if worn == "Noël" and count == 1 else "she should wear Noël, once (wears %s, %d of her)" % [worn, count]


func test_k_puts_a_wedged_player_back_on_the_grid() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problem := ""
	var cell: Vector3 = game.grid.points[game.grid.size() / 2]
	game.player.global_position = cell + Vector3(0.2, 2.5, 0.1)  # up in the decor
	game._unstick()
	if game.player.global_position.distance_to(cell + Vector3.UP * 0.05) > 0.01:
		problem = "K should move the player to the nearest walkable cell (%s, cell %s)" % [game.player.global_position, cell]
	game.player.global_position = cell + Vector3(0, 3, 0)
	game._unstick()
	if problem == "" and game.player.global_position.y < cell.y + 2.0:
		problem = "K should wait for its cooldown"
	await _stop(game)
	return problem


func _touch(touch: CanvasLayer, index: int, at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	touch._input(e)


func _drag(touch: CanvasLayer, index: int, at: Vector2, relative: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	e.relative = relative
	touch._input(e)


func _button(touch: CanvasLayer, action: String) -> Vector2:
	for b: Array in touch._buttons():  # where it is on the screen
		if b[0] == action:
			return touch._canvas.global_position + b[1]
	return Vector2(-1000, -1000)


func test_touch_controls_walk_look_and_press() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var touch: CanvasLayer = TouchControls.new()
	touch.game = game
	touch.player = game.player
	game.add_child(touch)
	await _frames(1)
	touch._canvas.set_block_signals(true)  # or it would fit the screen again
	if touch._canvas.size.x < 100.0:  # headless: no real screen
		touch._canvas.size = Vector2(1600, 900)
	touch._canvas.position.x = 90.0  # as when a notch pushes the buttons away from the edge
	var size: Vector2 = touch._canvas.size
	var corner: Vector2 = touch._canvas.global_position + Vector2(0, size.y)  # bottom left, on the screen
	var problem := ""
	var open := 0
	for id in game.grid.size():
		if game.grid.openness(id) == 8:
			open = id
			break
	game.player.global_position = game.grid.points[open] + Vector3.UP * 0.05
	await _frames(2)
	var from: Vector3 = game.player.global_position
	# Left thumb: the stick appears under it; pushing it up walks forward.
	_touch(touch, 0, corner + Vector2(200, -200), true)
	_drag(touch, 0, corner + Vector2(200, -310), Vector2(0, -110))
	if Input.get_action_strength("move_forward") < 0.9:
		problem = "pushing the stick up should press move_forward (%.2f)" % Input.get_action_strength("move_forward")
	await _frames(30)
	var walked: float = ((game.player.global_position - from) * Vector3(1, 0, 1)).length()
	if problem == "" and walked < 0.3:
		problem = "the stick should walk the player (%.2f m)" % walked
	if problem == "" and Input.is_action_pressed("run"):
		problem = "the stick pushed to its edge should walk, not run"
	_drag(touch, 0, corner + Vector2(200, -380), Vector2(0, -70))
	if problem == "" and not Input.is_action_pressed("run"):
		problem = "the stick pushed far past its edge should run"
	_touch(touch, 0, corner + Vector2(200, -380), false)
	if problem == "" and (Input.get_action_strength("move_forward") > 0.0 or Input.is_action_pressed("run")):
		problem = "lifting the thumb should stop walking and running"
	# The big button says what it does here.
	for kind: String in touch.VERBS:
		game.act = {"kind": kind}
		if problem == "" and touch._verb() == "":
			problem = "the big button has no word for %s" % kind
	game.act = {}
	if problem == "" and touch._verb() != "":
		problem = "with nothing to do, the big button should say nothing"
	# Right side: dragging turns the view.
	var yaw: float = game.player.rotation.y
	var spot := Vector2(size.x * 0.65, size.y * 0.45)
	_touch(touch, 1, spot, true)
	_drag(touch, 1, spot + Vector2(100, 0), Vector2(100, 0))
	_touch(touch, 1, spot + Vector2(100, 0), false)
	if problem == "" and absf(angle_difference(yaw, game.player.rotation.y) + 100 * touch.LOOK_SENSITIVITY) > 0.01:
		problem = "a drag on the right should turn the player (%.3f -> %.3f)" % [yaw, game.player.rotation.y]
	# Buttons: flashlight, "Coincé", menu (which turns the touches back into clicks); none of them through
	# the loading screen, that a finger anywhere goes past.
	var lit: bool = game.player.flashlight.visible
	game.ui.show_loading({"title": "Essai"})
	_touch(touch, 2, _button(touch, "light"), true)
	_touch(touch, 2, _button(touch, "light"), false)
	_touch(touch, 2, _button(touch, "menu"), true)
	_touch(touch, 2, _button(touch, "menu"), false)
	if problem == "" and (game.player.flashlight.visible != lit or game.ui.is_open()):
		problem = "a finger on the loading screen should not press the button behind it"
	game.ui.hide_loading()
	_touch(touch, 2, _button(touch, "light"), true)
	_touch(touch, 2, _button(touch, "light"), false)
	if problem == "" and game.player.flashlight.visible == lit:
		problem = "the Lampe button should switch the flashlight"
	_touch(touch, 2, _button(touch, "stuck"), true)
	if problem == "" and game._unstuck_left <= 0.0:
		problem = "the Coincé button should do what K does"
	_touch(touch, 2, _button(touch, "menu"), true)
	if problem == "" and not game.ui.is_open():
		problem = "the Menu button should open the menu"
	_touch(touch, 3, corner + Vector2(200, -200), true)
	if problem == "" and touch._stick_touch != -1:
		problem = "with the menu open, touches should go to its buttons, not to the stick"
	game.ui.close()
	touch._release_all()
	Input.emulate_mouse_from_touch = true
	await _stop(game)
	return problem


# What is typed stays in sight above the keyboard that comes up on a phone, on the title screen as in
# the chat, which a finger elsewhere closes.
func test_the_keyboard_of_a_phone_hides_nothing() -> String:
	var root: Window = Engine.get_main_loop().root
	var was := root.size
	root.size = Vector2i(1280, 720)
	var problems: Array = []
	var menu: Node = MenuScene.instantiate()
	root.add_child(menu)
	menu._open("online")
	menu._address.grab_focus()
	await _frames(3)
	var usual: float = menu._address.get_global_rect().end.y
	SafeArea.pretend = 0.55  # the share of the screen it takes
	await _frames(3)
	var top := 720.0 * 0.45
	if usual <= top:
		problems.append("the test is pointless: the field was above the keyboard (%d)" % usual)
	if menu._address.get_global_rect().end.y > top:
		problems.append("the address should be above the keyboard (%d, not under %d)" % [menu._address.get_global_rect().end.y, top])
	SafeArea.pretend = 0.0
	await _frames(3)
	if absf(menu._address.get_global_rect().end.y - usual) > 1.0:
		problems.append("the page should come back down with the keyboard")
	menu.queue_free()
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	game.ui.open_chat()
	game._free_player()
	SafeArea.pretend = 0.55
	await _frames(3)
	var box: Rect2 = game.ui._chat_edit.get_global_rect()
	if box.end.y > top or box.position.y < 0.0:
		problems.append("the chat should be above the keyboard (%s)" % box)
	SafeArea.pretend = 0.0
	var finger := InputEventScreenTouch.new()
	finger.pressed = true
	finger.position = box.get_center()
	game.ui._input(finger)
	if not game.ui.chat_open():
		problems.append("a finger on the chat's box should leave it open")
	finger.position = Vector2(1200, 60)
	game.ui._input(finger)
	if game.ui.chat_open() or game.player.process_mode == Node.PROCESS_MODE_DISABLED:
		problems.append("a finger elsewhere should close the chat and give the player back")
	await _stop(game)
	root.size = was
	return "; ".join(problems)


# A call, or another app: the solo game is on its pause menu when the player comes back.
func test_a_call_pauses_the_game() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problems: Array = []
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	if not game.ui.is_open() or not game._paused:
		problems.append("the pause menu should be open")
	game.ui.close()
	game.ui.open_floors(game.model, true)
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	if game._paused:
		problems.append("a panel already open should stay as it is")
	await _stop(game)
	return "; ".join(problems)


# The girl stays where she is when the player she was following leaves the game.
func test_escort_ends_when_its_leader_leaves() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	game._req("start", [0])
	await _until(game, func(): return game.phase == "night" and game._arrived)
	for h in game.hunters:
		h.stun = 1000.0
	var problems: Array = []
	game.peers[77] = game._peer_entry("Pote")
	game._event("escort", [77])
	if game.girl.following != 77 or game._dj.moment != "escorte":
		problems.append("she should follow, to the escort's music (%s)" % game._dj.moment)
	game._on_peer_left(77)
	if game.girl.following != 0 or game._dj.moment == "escorte":
		problems.append("she should be alone again, with the floor's music (%s, %s)" % [game.girl.following, game._dj.moment])
	await _stop(game)
	return "; ".join(problems)


# "Auto" forgets the step it found only when the image is chosen again, not when a volume moves.
func test_a_volume_leaves_the_image_alone() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problems: Array = []
	var before := [Quality.choice, Quality.step, Quality.music, Quality.look]
	Quality.choice = 0
	Quality.step = 4
	var box := VBoxContainer.new()
	game.add_child(box)
	Options.fill(box, game._apply_options)
	var sliders := box.find_children("*", "HSlider", true, false)
	sliders[0].value = 1.6
	sliders[2].value = 0.4
	if Quality.step != 4:
		problems.append("moving a slider put the image back to step %d" % Quality.step)
	if absf(game.player.look_scale - 1.6) > 0.01 or absf(Quality.music - 0.4) > 0.01:
		problems.append("the sliders should act at once (%.2f, %.2f)" % [game.player.look_scale, Quality.music])
	var auto: Button = box.find_children("*", "Button", true, false)[0]
	auto.pressed.emit()
	if Quality.step != Quality._first_step():
		problems.append("choosing Auto should start from its first step (%d)" % Quality.step)
	Quality.choice = before[0]
	Quality.step = before[1]
	Quality.set_music(before[2])
	Quality.look = before[3]
	Quality.write()
	await _stop(game)
	return "; ".join(problems)


# "Auto": a slow game loses a step of the image, a smooth one gets it back; what had to be taken back
# twice is left alone, and the shadows of the torch wait for the next loading screen.
func test_the_image_follows_the_machine() -> String:
	var root: Window = Engine.get_main_loop().root
	var before := [Quality.choice, Quality.step]
	var problems: Array = []
	var play := func(seconds: float, frame: float) -> void:
		for k in ceili(seconds / frame):
			Quality.follow(frame, root, null)
	Quality._climbed = true  # as after a step up earlier on: a choice starts afresh
	Quality.choose(0)
	var first: int = Quality.step
	play.call(3.0, 0.6)  # something loading, not a slow game
	if Quality.step != first:
		problems.append("a loading should not touch the image (%d)" % Quality.step)
	for turn in 2:
		play.call(1.7, 1.0 / 30.0)
		if Quality.step != first + 1:
			problems.append("turn %d: 30 images a second should cost a step (%d)" % [turn, Quality.step])
		play.call(10.5, 1.0 / 60.0)
		if Quality.step != first:
			problems.append("turn %d: 60 images a second should bring it back (%d)" % [turn, Quality.step])
	play.call(1.7, 1.0 / 30.0)
	play.call(40.0, 1.0 / 60.0)
	if Quality.step != first + 1:
		problems.append("a step taken back twice should not be tried again (%d)" % Quality.step)
	Quality.choose(0)
	play.call(25.0, 1.0 / 60.0)
	if not Quality.on_phone() and (Quality.step != 1 or not Quality.settle(root, null) or Quality.step != 0):
		problems.append("the shadows should come at the next loading, not before (%d)" % Quality.step)
	for level in [1, 2, 3]:
		Quality.choose(level)
		var chosen: int = Quality.step
		play.call(5.0, 1.0 / 20.0)
		if Quality.step != chosen:
			problems.append("%s was chosen by the player, it should stay" % Quality.NAMES[level])
	Quality.choose(before[0])
	Quality.step = before[1]
	Quality.apply(root, null)
	return "; ".join(problems)


func test_chat_and_ping_reach_every_player() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problem := ""
	game._ask("chat", ["  salut\nles amis  "])
	await _frames(1)
	if not "salut les amis" in game.ui.chat_log.text:
		problem = "a chat line should show in the log (%s)" % game.ui.chat_log.text
	var markers := func(): return game.get_children().filter(func(n): return n is Label3D).size()
	var before: int = markers.call()
	game._ask("ping", [game.player.global_position + Vector3(2, 0, 0)])
	game._ask("ping", [game.player.global_position])  # a second within a second: ignored
	await _frames(1)
	if problem == "" and markers.call() - before != 1:
		problem = "one ping should leave one marker (%d)" % (markers.call() - before)
	await _stop(game)
	return problem


# The lost girl's call, a marker and a friend's name are seen through walls: from afar they must still be
# words, not a black smudge on a wall. Her name only shows to who can see her or is near.
func test_words_seen_through_walls_can_be_read() -> String:
	var game := await _night()
	if game == null:
		return "night never started"
	var problems: PackedStringArray = []
	var player: CharacterBody3D = game.player
	player.set_physics_process(false)
	game._call_left = 1000.0
	var tall := func(words: Label3D) -> float:  # its letters on a screen of 720 lines
		var gap: float = player.camera.global_position.distance_to(words.global_position)
		return words.font_size * words.pixel_size * words.scale.y / gap / tan(deg_to_rad(player.camera.fov) / 2.0) * 360.0
	var her: Node3D = game.girl.node
	var tag: Label3D = her.get_node("Help")
	if her.has_node("Bubble"):
		her.get_node("Bubble").free()
	player.global_position = her.global_position + Vector3(1.5, 0, 0)
	for i in 2:  # the first comes before the game's own _process
		await Engine.get_main_loop().process_frame
	if not tag.visible or tall.call(tag) < 14.0:
		problems.append("her name should show to who is beside her")
	game.peers[77] = game._peer_entry("Pote")
	game.peers[77].pos = player.global_position
	game._ensure_puppet(77)
	game._bubble(her, "Par ici !", 30.0, true)
	game._ping("Pote", player.global_position)
	var marker: Label3D = game.get_children().filter(func(n): return n is Label3D).back()
	for gap in [8.0, 25.0, 60.0]:
		player.global_position = her.global_position + Vector3(gap, 0, 0)
		await Engine.get_main_loop().process_frame
		for words: Label3D in [her.get_node("Bubble"), marker, game.peers[77].label]:
			if not words.no_depth_test or tall.call(words) < 12.0:
				problems.append("%.0f m away, '%s' is %.0f pixels tall" % [gap, words.text, tall.call(words)])
	her.get_node("Bubble").free()
	await Engine.get_main_loop().process_frame
	if tag.visible and tag.no_depth_test:
		problems.append("60 m away, her name is a smudge on every wall")
	game.peers[77].node.free()
	game.peers.erase(77)
	await _stop(game)
	return "; ".join(problems)


func test_join_address_forms() -> String:
	var cases := {
		"192.168.1.20": ["192.168.1.20", 7777],
		" 88.12.34.56:7000 ": ["88.12.34.56", 7000],
		"nuit.example.fr:7777": ["nuit.example.fr", 7777],
		"[::1]:8000": ["::1", 8000],
		"fe80::1": ["fe80::1", 7777],
		"1.2.3.4:abc": [],
		"1.2.3.4:70000": [],
		"": [],
	}
	for text: String in cases:
		var got := Session.parse_address(text)
		if got != cases[text]:
			return "address %s should read as %s, not %s" % [text, cases[text], got]
	return ""


# A button pressed then released, with the frames in between that a thumb takes.
func _pad(button: int) -> void:
	await PadEvents.button(button, true)
	await _frames(3)
	await PadEvents.button(button, false)
	await _frames(3)


func _focused(game: Node) -> String:
	var owner := game.get_viewport().gui_get_focus_owner()
	return owner.text if owner is Button else str(owner)


func test_controller_plays_the_game_and_its_menus() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problems: Array = []
	# At the elevator, the prompt and the sign name the key, then the controller's button.
	game.player.global_position = game.elevator
	await _frames(3)
	if not game.ui.prompt.text.begins_with("E : ascenseur"):
		problems.append("with the keyboard the prompt should say E (%s)" % game.ui.prompt.text)
	await PadEvents.axis(JOY_AXIS_RIGHT_X, 0.8)
	await PadEvents.axis(JOY_AXIS_RIGHT_X, 0.0)
	await _frames(3)
	if not game.ui.prompt.text.begins_with("X : ascenseur"):
		problems.append("with a controller the prompt should say X (%s)" % game.ui.prompt.text)
	if not "X : descendre" in game.get_node("ElevatorSign").text:
		problems.append("so should the elevator's sign (%s)" % game.get_node("ElevatorSign").text)
	if not "Start : menu" in game.ui.help.text:
		problems.append("the help line should list the controller's buttons (%s)" % game.ui.help.text)
	# X opens the elevator on its first floor, the D-pad and the stick go down the list, B leaves.
	await _pad(JOY_BUTTON_X)
	if not game.ui.is_open() or not "Pizzeria" in _focused(game):
		problems.append("X should open the elevator, first floor focused (%s)" % _focused(game))
	await _pad(JOY_BUTTON_DPAD_DOWN)
	if not game.ui.is_open() or not "Backroom" in _focused(game):  # locked, but its line can be read
		problems.append("the D-pad should go to the next button (%s)" % _focused(game))
	await PadEvents.axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(3)
	await PadEvents.axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(3)
	if not "Pizzeria" in _focused(game):
		problems.append("the left stick should move in a menu too (%s)" % _focused(game))
	await _pad(JOY_BUTTON_B)
	if game.ui.is_open():
		problems.append("B should close the panel")
	# Start opens the menu; A on "Reprendre" closes it, and that A is not a jump.
	await _pad(JOY_BUTTON_START)
	if not game.ui.is_open() or _focused(game) != "Reprendre":
		problems.append("Start should open the menu on Reprendre (%s)" % _focused(game))
	var floor_y: float = game.player.global_position.y
	await _pad(JOY_BUTTON_A)
	if game.ui.is_open():
		problems.append("A should press Reprendre")
	if game.player.global_position.y > floor_y + 0.02:
		problems.append("the A that closes a menu should not jump")
	# A quick tap, pressed and released within one frame.
	await _pad(JOY_BUTTON_START)
	await PadEvents.tap(JOY_BUTTON_A)
	await _frames(4)
	if game.ui.is_open() or game.player.global_position.y > floor_y + 0.02:
		problems.append("a quick A should close the menu without a jump (open %s, y %.2f)" % [game.ui.is_open(), game.player.global_position.y - floor_y])
	# B and Start close a panel even when it has nothing to focus.
	for button in [JOY_BUTTON_B, JOY_BUTTON_START]:
		game.ui._open("Rien a choisir")
		await _pad(button)
		if game.ui.is_open():
			problems.append("button %d should close a panel without buttons" % button)
			game.ui.close()
	# Select: the gallery, there and back.
	await _pad(JOY_BUTTON_BACK)
	if not game.ui.is_open():
		problems.append("Select should open the gallery")
	# The place, in a drop-down list: A opens it, down and A pick the next one, B only leaves the list.
	var room: String = game.ui._room
	for button in [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A]:
		await _pad(button)
	if game.ui._room == room:
		problems.append("the controller should pick another room (%s)" % game.ui._room)
	room = game.ui._room
	for button in [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_B]:
		await _pad(button)
	if not game.ui.is_open() or game.ui._room != room:
		problems.append("B in the list should only close the list (open %s, %s)" % [game.ui.is_open(), game.ui._room])
	# Holding the D-pad goes through the whole list.
	await PadEvents.button(JOY_BUTTON_DPAD_DOWN, true)
	if not await _until(game, func(): return _focused(game) == "Fermer", 600):
		problems.append("holding the D-pad should reach the end of the gallery (%s)" % _focused(game))
	await PadEvents.button(JOY_BUTTON_DPAD_DOWN, false)
	await _pad(JOY_BUTTON_BACK)
	if game.ui.is_open():
		problems.append("Select should close the gallery")
	# D-pad down gets unstuck, RB marks a spot.
	game._unstuck_left = 0.0
	await _pad(JOY_BUTTON_DPAD_DOWN)
	if game._unstuck_left <= 0.0:
		problems.append("D-pad down should do what K does")
	# Back to the keyboard: the prompts name the keys again.
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SHIFT
	key.pressed = true
	Input.parse_input_event(key)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	game.player.global_position = game.elevator
	await _frames(3)
	if not game.ui.prompt.text.begins_with("E : ascenseur") or not "E : descendre" in game.get_node("ElevatorSign").text:
		problems.append("back on the keyboard, the prompts should say E (%s / %s)" % [game.ui.prompt.text, game.get_node("ElevatorSign").text])
	await PadEvents.rest()
	await _stop(game)
	return "; ".join(problems)


func test_controller_turns_the_wheel() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problems: Array = []
	game.model.state.tokens = 20
	game.player.global_position = Vector3(-56.4, 1.01, 31.8)
	game.player.rotation.y = -PI / 2.0  # towards +X
	await _pad(JOY_BUTTON_X)
	if not game.ui.at_wheel() or not _focused(game).begins_with("Tourner"):
		problems.append("X should open the wheel, ready to turn (%s)" % _focused(game))
	else:
		await _pad(JOY_BUTTON_A)
		if not game._salon.wheel.turning:
			problems.append("A should turn it")
		await _pad(JOY_BUTTON_B)
		if game.ui.is_open() or game._salon.wheel.view.current:
			problems.append("B should leave it, even while it turns")
		game._salon.wheel._time = game._salon.wheel.SECONDS - 0.05
		if not await _until(game, func(): return not game._salon.wheel.turning, 60):
			problems.append("it should stop all the same")
	await PadEvents.rest()
	await _stop(game)
	return "; ".join(problems)


# How hard the night is, at the elevator, and the music's volume, in the options of the menu.
func test_controller_sets_the_difficulty_and_a_volume() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var problems: Array = []
	var before: float = Quality.music
	game.player.global_position = game.elevator
	await _frames(3)
	await _pad(JOY_BUTTON_X)
	await _pad(JOY_BUTTON_DPAD_UP)
	for i in 4:
		await _pad(JOY_BUTTON_DPAD_RIGHT)
	if _focused(game) != "Hardcore":
		problems.append("up then right should reach Hardcore (%s)" % _focused(game))
	await _pad(JOY_BUTTON_A)
	if game.model.state.difficulty != 3 or not game.ui.is_open():
		problems.append("A should choose it and leave the panel open (%d)" % game.model.state.difficulty)
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_START)
	for i in 8:
		if not _focused(game).begins_with("Options"):
			await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	var sliders: Array = game.ui.panel.find_children("*", "HSlider", true, false)
	if sliders.size() != 4:
		problems.append("A on Options should open them (%d sliders)" % sliders.size())
	else:
		for i in 8:
			if game.get_viewport().gui_get_focus_owner() != sliders[2]:
				await _pad(JOY_BUTTON_DPAD_DOWN)
		sliders[2].value = 0.5
		for i in 3:
			await _pad(JOY_BUTTON_DPAD_LEFT)
		if absf(Quality.music - 0.35) > 0.01:
			problems.append("left should lower the music (%.2f)" % Quality.music)
		for i in 6:
			if not _focused(game) in Quality.TONGUES.values():
				await _pad(JOY_BUTTON_DPAD_DOWN)
		for i in 2:
			if _focused(game) != "Français":
				await _pad(JOY_BUTTON_DPAD_RIGHT)
		await _pad(JOY_BUTTON_A)
		if Quality.tongue != "fr":
			problems.append("down, right and A should give the French voices (%s, « %s »)" % [Quality.tongue, _focused(game)])
		for i in 4:
			if not _focused(game) in ["Oui", "Non"]:
				await _pad(JOY_BUTTON_DPAD_DOWN)
		if _focused(game) != "Non":
			await _pad(JOY_BUTTON_DPAD_RIGHT)
		await _pad(JOY_BUTTON_A)
		if Pad.shakes:
			problems.append("further down, « Non » should stop the controller shaking (« %s »)" % _focused(game))
	Pad.shakes = true
	Quality.set_tongue("en")
	Quality.set_music(before)
	Quality.write()
	await PadEvents.rest()
	await _stop(game)
	return "; ".join(problems)


# A controller shakes at the strong moments: only while it is the one in use, and unless the option says no.
func test_controller_shakes() -> String:
	var problems: Array = []
	for how: Array in [[true, true, Vector2(0.5, 1.0)], [false, true, Vector2.ZERO], [true, false, Vector2.ZERO]]:
		Input.stop_joy_vibration(Pad.device)
		Pad.active = how[0]
		Pad.shakes = how[1]
		Pad.shake(0.5, 1.7, 0.2)
		if not Input.get_joy_vibration_strength(Pad.device).is_equal_approx(how[2]):
			problems.append("in use %s, option %s: it shakes %s" % [how[0], how[1], Input.get_joy_vibration_strength(Pad.device)])
	Pad.shakes = true
	Input.stop_joy_vibration(Pad.device)
	var game := await _night()
	if game == null:
		return "the lift should go down"
	Pad.active = true
	game._event("downed", [game.multiplayer.get_unique_id()])
	if Input.get_joy_vibration_strength(Pad.device).y < 0.9:
		problems.append("being caught should be felt (%s)" % Input.get_joy_vibration_strength(Pad.device))
	Input.stop_joy_vibration(Pad.device)
	Pad.active = false
	await _stop(game)
	return "; ".join(problems)


# From "parler à Fexa" to the scene and back without touching the keyboard.
func test_controller_plays_a_moment() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	game.model.state.girls["fexa"] = {"trust": 100, "outfit": "", "colour": ""}
	game._spawn_hub_girls()
	var her: Node3D = game.hub_girls["fexa"]
	var at: Vector3 = her.global_position + Vector3(0, 0, 1.5)
	game.player.global_position = at
	game.player.look_at(Vector3(her.global_position.x, at.y, her.global_position.z))
	await _frames(2)
	var problems: Array = []
	await _pad(JOY_BUTTON_X)
	if not game.ui.is_open() or not _focused(game).begins_with("Offrir"):
		problems.append("X in front of Fexa should open her panel (%s)" % _focused(game))
	for i in 8:
		if _focused(game).begins_with("Accepter"):
			break
		await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	if not await _until(game, func(): return game._moment_scene != null, 120):
		problems.append("A should start the scene the D-pad reached (%s)" % _focused(game))
	else:
		var count: int = game.catalog.get_entry(game._moment_scene.get_meta("catalog_id")).animations.size()
		if not "flèches gauche / droite" in game.ui.status.text:
			problems.append("the status line should tell the controller's buttons (%s)" % game.ui.status.text)
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		if game._moment_anim != 1 % count:
			problems.append("D-pad right should play the next animation (%d of %d)" % [game._moment_anim, count])
		await _pad(JOY_BUTTON_DPAD_LEFT)
		await _pad(JOY_BUTTON_DPAD_LEFT)
		if game._moment_anim != count - 1:
			problems.append("D-pad left should go back, round to the last one (%d of %d)" % [game._moment_anim, count])
		var yaw: float = game.player.rotation.y
		await PadEvents.axis(JOY_AXIS_RIGHT_X, 1.0)
		await _frames(8)
		await PadEvents.axis(JOY_AXIS_RIGHT_X, 0.0)
		if is_equal_approx(yaw, game.player.rotation.y):
			problems.append("the right stick should look around during a scene")
		await _pad(JOY_BUTTON_X)
		if game.moment != null:
			problems.append("X should leave the scene")
	await PadEvents.rest()
	await _stop(game)
	return "; ".join(problems)


func test_controller_hides_the_touch_buttons() -> String:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	var touch: CanvasLayer = TouchControls.new()
	touch.game = game
	touch.player = game.player
	game.add_child(touch)
	await _frames(1)
	var problem := ""
	await _pad(JOY_BUTTON_Y)
	if touch.visible:
		problem = "a controller should hide the touch buttons"
	_touch(touch, 0, Vector2(200, 400), true)
	_touch(touch, 0, Vector2(200, 400), false)
	if problem == "" and not touch.visible:
		problem = "touching the screen should bring them back"
	await PadEvents.rest()
	touch._release_all()
	Input.emulate_mouse_from_touch = true
	await _stop(game)
	return problem


func test_controller_on_the_title_screen() -> String:
	var menu: Node = MenuScene.instantiate()
	Engine.get_main_loop().root.add_child(menu)
	await _frames(2)
	var problems: Array = []
	await _pad(JOY_BUTTON_DPAD_DOWN)
	if _focused(menu) != "Mode arcade":
		problems.append("the first press should pick up Mode arcade (%s)" % _focused(menu))
	await _pad(JOY_BUTTON_A)
	if menu._page != "arcade" or _focused(menu) != "Jouer en solo":
		problems.append("A should open the page of the mode, on its first button (%s, %s)" % [menu._page, _focused(menu)])
	await _pad(JOY_BUTTON_DPAD_DOWN)
	if _focused(menu) != "Jouer en ligne":
		problems.append("then the D-pad should go down (%s)" % _focused(menu))
	await _pad(JOY_BUTTON_A)
	if menu._page != "online" or not _focused(menu).begins_with("Héberger"):
		problems.append("A should open the online page, on its first button (%s, %s)" % [menu._page, _focused(menu)])
	await _pad(JOY_BUTTON_B)
	if menu._page != "arcade" or _focused(menu) != "Jouer en ligne":
		problems.append("B should come back to the button that opened it (%s, %s)" % [menu._page, _focused(menu)])
	await _pad(JOY_BUTTON_B)
	if menu._page != "main" or _focused(menu) != "Mode arcade":
		problems.append("B again should come back to the title (%s, %s)" % [menu._page, _focused(menu)])
	for page: String in ["help", "options"]:
		menu._open(page)
		await _frames(2)
		if menu.get_viewport().gui_get_focus_owner() == null:
			problems.append("the %s page should give the controller something to hold" % page)
	menu._open("main")
	menu._show_poster()  # as when the program starts
	menu._poster_time = 1.0
	await _pad(JOY_BUTTON_A)
	if menu._poster != null or menu._page != "main":
		problems.append("a button should go past the poster, and do nothing else (%s)" % menu._page)
	await PadEvents.rest()
	menu.queue_free()
	await _frames(2)
	return "; ".join(problems)


# The two modes of the title: the story opens once the seven girls are home, one may join a friend's before, and
# each page says how far its game is.
func test_the_story_opens_after_the_arcade() -> String:
	var problems: Array = []
	var save := "user://test-menu/nuit-blanche.json"
	var town := "user://test-menu/histoire.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://test-menu"))
	for path: String in [save, town]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Session.save_path = save
	var menu: Node = MenuScene.instantiate()
	Engine.get_main_loop().root.add_child(menu)
	await _frames(1)
	menu._open("story")
	if not menu._starts.story.disabled or not "0 filles sauvées sur 7" in menu._notes.story.text:
		problems.append("the story should be closed at first (%s)" % menu._notes.story.text)
	menu._open("online")
	if not menu._host.disabled or menu._online_title.text != "Histoire en ligne":
		problems.append("nobody hosts a story that is closed (%s)" % menu._online_title.text)
	menu._back()
	if menu._page != "story" or not Session.story or Session.scene() != "res://scenes/histoire.tscn":
		problems.append("the online page should come back to the story's (%s)" % menu._page)
	menu._open("arcade")
	menu._open("online")
	if menu._host.disabled or menu._starts.arcade.disabled or Session.story or Session.scene() != "res://scenes/nuit.tscn":
		problems.append("the arcade is always open")
	var arcade := ArcadeModel.new()
	for girl: String in ArcadeModel.GIRLS:
		arcade.state.girls[girl] = {"trust": 1, "outfit": "", "colour": ""}
	arcade.save_file(save)
	var story := StoryModel.new()
	story.player("Alex")
	story.state.done = ["arrivee", "porte", "noel"]
	story.save_file(town)
	menu._open("story")
	if menu._starts.story.disabled or not "2 missions sur 20 et 1 à côté" in menu._notes.story.text:
		problems.append("seven girls home should open the story (%s)" % menu._notes.story.text)
	menu._open("online")
	if menu._host.disabled:
		problems.append("and let the player host it")
	for text: String in ["{ broken", "[]"]:  # a save nobody can read is not a finished game, and does not stop the title screen
		var file := FileAccess.open(save, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		menu._open("story")
		if not menu._starts.story.disabled:
			problems.append("a broken save should not open the story (%s)" % text)
	menu.queue_free()
	Session.story = false
	await _frames(2)
	return "; ".join(problems)


# A game was left for the title screen, which took the network away: the next one, alone, must answer all the same.
func test_a_second_game_answers_too() -> String:
	Engine.get_main_loop().root.multiplayer.multiplayer_peer = null
	var game := _start()
	if not await _until(game, func(): return game._arrived and game.phase == "hub"):
		await _stop(game)
		return "the hub never got ready"
	var wanted: int = (int(game.model.state.difficulty) + 1) % 3
	game._ask("difficulty", [wanted])
	await _frames(2)
	var problem := "" if int(game.model.state.difficulty) == wanted else "nothing answers in the second game"
	await _stop(game)
	return problem


# The card of the elevator stays long enough to be read, but a key, a button or a finger goes past it.
func test_the_elevator_card_can_be_passed() -> String:
	var problems: Array = []
	var finger := InputEventScreenTouch.new()
	finger.pressed = true
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	for event: InputEvent in [finger, key, button]:
		var lift: CanvasLayer = Lift.new()
		Engine.get_main_loop().root.add_child(lift)
		lift.shut({"title": "École", "picture": "ecole", "sign": "-6", "tone": "down", "tip": "Une astuce."})
		lift._least = 5.0
		await _frames(3)
		if not lift.is_shut() or lift.left() < 4.0:
			problems.append("the doors should stay shut while the card is read (%.1f s left)" % lift.left())
		lift._input(event)
		if lift.left() < 4.0:
			problems.append("what was pressed before the card came should not pass it")
		lift._shown = 0.5
		lift._input(event)
		if lift.left() > 0.0:
			problems.append("%s should go past the card" % event.get_class())
		lift.open()
		if not await _until(null, func(): return not lift.visible, 120):
			problems.append("the doors should open")
		lift.queue_free()
	return "; ".join(problems)


func test_controller_buttons_are_named_after_its_brand() -> String:
	var wanted := {"Xbox Series X Controller": "X", "Steam Virtual Gamepad": "X", "": "X",
		"PS5 Controller": "Carré", "DualSense Wireless Controller": "Carré", "Sony DualShock 4": "Carré",
		"Wireless Controller": "Carré", "Xbox Wireless Controller": "X",
		"Nintendo Switch Pro Controller": "Y", "Joy-Con (L/R)": "Y"}
	for controller: String in wanted:
		var use: String = PadEvents.Pad.names_for(controller).use
		if use != wanted[controller]:
			return "%s: the use button should be called %s, not %s" % [controller, wanted[controller], use]
	for names in [PadEvents.Pad.PLAYSTATION, PadEvents.Pad.SWITCH]:
		if names.keys() != PadEvents.Pad.XBOX.keys():
			return "every brand should name the same buttons (%s)" % [names.keys()]
	for where in PadEvents.Pad.HELP:
		if "{" in PadEvents.Pad.help(where):
			return "a button has no name in: %s" % PadEvents.Pad.help(where)
	return ""


# One press of the lamp is enough, without aiming: the hunter is 25 degrees off the middle of the
# screen. Then a lost night goes back to the very same Salon, which waited in memory.
func test_a_press_of_the_lamp_dazzles_at_once() -> String:
	var game := _start()
	if not await _until(game, func(): return game._arrived and game.phase == "hub"):
		await _stop(game)
		return "hub never got ready"
	var salon: Node3D = game.map
	game._req("start", [0])
	if not await _until(game, func(): return game.phase == "night" and game._arrived):
		await _stop(game)
		return "night never started"
	var problem := ""
	var h: Dictionary = game.hunters[0]
	game.hunters[1].stun = 1000.0
	var player: CharacterBody3D = game.player
	var pair := _two_cells_in_sight(game)
	var cell: Vector3 = pair[0]
	var spot: Vector3 = pair[1]
	h.pos = cell
	h.path = []
	h.stun = 0.0
	h.wait = 1000.0
	player.global_position = spot
	player.look_at(Vector3(cell.x, spot.y, cell.z))
	player.rotate_y(deg_to_rad(25.0))
	player.head.rotation = Vector3.ZERO
	player.flashlight.visible = false
	game.battery = 50.0
	player.toggle_flashlight()
	if h.stun <= 0.0:
		problem = "a press of the lamp should dazzle the hunter in view at once"
	elif not player.flashlight.visible or game.battery >= 50.0:
		problem = "the lamp should stay on and the flash cost some battery (%.1f)" % game.battery
	if problem == "":
		h.stun = 0.0
		h.anim = 0
		game._flash_left = 0.0
		player.rotate_y(PI)
		player.toggle_flashlight()
		if h.stun > 0.0:
			problem = "a hunter behind the player should not be dazzled"
		elif player.flashlight.visible:
			problem = "a press that dazzles nobody should switch the lamp off"
	game._finish_night(false, false)
	if not await _until(game, func(): return game.phase == "hub" and game._arrived) and problem == "":
		problem = "the lost night never went back to the Salon"
	if problem == "" and (game.map != salon or game.grid.size() == 0):
		problem = "the Salon should have waited in memory, not been loaded again"
	await _stop(game)
	return problem
