extends RefCounted
# The small games of the story (scripts/histoire/games.gd): someone used to games wins them, someone clumsy wins the
# first levels, and nobody wins without touching anything.

const Games := preload("res://scripts/histoire/games.gd")
const Player := preload("res://tests/game_player.gd")
const TRIES := 12


func _names() -> Array:
	return Games.KINDS.keys().filter(func(k: String) -> bool: return k != "rythme") + Games.SONGS.keys().map(func(s: String) -> String: return "rythme:" + s)


# Which level says "hard" for that game: "immobile" counts in seconds (12 at the office, 20 and 30 in the story; shorter,
# it is won by luck), a song is what it is.
func _level(name: String, level: int) -> int:
	return 12 + level * 2 if name == "immobile" else 0 if name.begins_with("rythme") else level


func _won(name: String, level: int, clumsy: float) -> int:
	var won := 0
	for k in TRIES:
		var g: Control = Games.new()
		Engine.get_main_loop().root.add_child(g)
		g.set_process(false)
		g._rng.seed = k * 31 + level
		if Player.new(g, k * 7 + level, clumsy).play(name, _level(name, level)) >= 0.5:
			won += 1
		g.free()
	return won


func test_nobody_wins_with_their_hands_in_their_pockets() -> String:
	for name: String in _names():
		for level in [0, 8]:
			for k in TRIES if name == "immobile" else 1:  # the needle moves by itself: luck has a hand in that one
				var g: Control = Games.new()
				Engine.get_main_loop().root.add_child(g)
				g.set_process(false)
				g._rng.seed = k * 31 + level
				var score: float = Player.new(g, 3).play(name, _level(name, level), 1.0, true)
				g.free()
				if score < 0.0:
					return "%s ne finit jamais tout seul (niveau %d)" % [name, level]
				if score >= 0.5:
					return "%s se gagne sans rien toucher : %.2f (niveau %d)" % [name, score, level]
	return ""


func test_leaving_at_once_wins_nothing() -> String:
	for name: String in _names():
		var g: Control = Games.new()
		Engine.get_main_loop().root.add_child(g)
		g.set_process(false)
		var score := [-1.0]
		g.over.connect(func(s: float) -> void: score[0] = s)
		g.begin(name, _level(name, 0))
		for i in 90:
			g._process(1.0 / 60.0)
		g.give_up()
		for i in 600:
			if score[0] >= 0.0:
				break
			g._process(1.0 / 60.0)
		g.free()
		if score[0] < 0.0 or score[0] >= 0.5:
			return "%s : partir au bout d'une seconde et demie donne %.2f" % [name, score[0]]
	return ""


func test_each_game_can_be_won() -> String:
	for name: String in _names():
		var first := _won(name, 0, 1.0)
		var later := _won(name, 8, 1.0)
		var last := _won(name, 14, 1.0)
		if first < TRIES or later < TRIES * 0.8 or last < TRIES * 0.5:
			return "%s : %d, %d et %d parties gagnées sur %d aux niveaux 0, 8 et 14" % [name, first, later, last, TRIES]
	return ""


func test_clumsy_players_win_the_first_levels() -> String:
	for name: String in _names():
		var first := _won(name, 0, 2.0)
		var next := _won(name, 3, 2.0)
		if first < TRIES * 0.8 or next < TRIES * 0.6:
			return "%s : %d et %d parties gagnées sur %d aux niveaux 0 et 3" % [name, first, next, TRIES]
	return ""
