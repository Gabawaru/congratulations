extends RefCounted
# Nuit Blanche played headless in solo: hub, a night on -1, the hunters, a rescue, a moment.

const Session := preload("res://scripts/nuit/session.gd")
const NuitScene := preload("res://scenes/nuit.tscn")
const SAVE := "user://test-nuit-game.json"


func _start() -> Node3D:
	Session.mode = "solo"
	Session.save_path = SAVE
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var game: Node3D = NuitScene.instantiate()
	Engine.get_main_loop().root.add_child(game)
	return game


func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame


func _until(game: Node3D, check: Callable, limit := 300) -> bool:
	for i in limit:
		if check.call():
			return true
		await Engine.get_main_loop().physics_frame
	return false


func _stop(game: Node3D) -> void:
	game.queue_free()
	await _frames(2)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func test_rescue_night_then_hub() -> String:
	var game := _start()
	if not await _until(game, func(): return game.grid != null and game.phase == "hub"):
		await _stop(game)
		return "hub never got ready"
	game._req("start", [0])
	if not await _until(game, func(): return game.phase == "night" and game._night_ready):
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
		game.girl.node.global_position = game.elevator + Vector3(1, 0, 0)
		game._use()
		if not await _until(game, func(): return game.phase == "hub" and game.hub_girls.has(key)):
			problem = "back at the elevator with her: she should be rescued and in the hub"
	if problem == "" and (game.model.state.tokens != 1 or not FileAccess.file_exists(SAVE)):
		problem = "the night's token should be saved (%d)" % game.model.state.tokens
	await _stop(game)
	return problem


func test_hunter_catches_then_flashlight_stuns() -> String:
	var game := _start()
	await _until(game, func(): return game.grid != null and game.phase == "hub")
	game._req("start", [0])
	if not await _until(game, func(): return game.phase == "night" and game._night_ready):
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
	game.player.global_position = spot
	game.player.look_at(Vector3(cell.x, spot.y, cell.z))
	var flat := Vector2(cell.x - spot.x, cell.z - spot.z).length()
	game.player.head.rotation = Vector3(atan2(cell.y + 1.2 - spot.y - 1.6, flat), 0, 0)
	game.player.flashlight.visible = true
	game.battery = 100.0
	for i in 90:
		game._hunter(h, 1.0 / 60.0, 0.0, game.get_world_3d().direct_space_state)  # speed 0: it stays put
		if h.stun > 0.0:
			break
	if h.stun <= 0.0:
		problem = "a beam held on the hunter should stun it"
	# Light off, hunter on the player: caught; solo = night lost, back to the hub with nothing.
	game.player.flashlight.visible = false
	h.stun = 0.0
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
	await _until(game, func(): return game.grid != null and game.phase == "hub")
	var scene_id := ""
	for id in game.model.scenes_of("fexa"):
		scene_id = id
		break
	game._start_moment(scene_id, "map_fnop_cuarto")
	await _frames(4)
	var problem := "" if game.moment == null else "a locked scene must not play"
	game.model.state.girls["fexa"] = {"trust": 100, "outfit": ""}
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
