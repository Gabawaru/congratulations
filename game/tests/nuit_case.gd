extends RefCounted
# What the tests that play Nuit Blanche headless share: a game on its own save, waiting for things to
# happen, and a night on a given floor.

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


# A game down in a basement, its hunters dazzled for good; null when it never got there.
func _night(index := 0, rescued := {}) -> Node3D:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	game.model.state.deepest = index
	for key: String in rescued:
		game.model.state.girls[key] = {"trust": 0, "outfit": rescued[key], "colour": ""}
	game._req("start", [index])
	if not await _until(game, func(): return game.phase == "night" and game._arrived, 900):
		await _stop(game)
		return null
	for h in game.hunters:
		h.stun = 1000.0
	return game
