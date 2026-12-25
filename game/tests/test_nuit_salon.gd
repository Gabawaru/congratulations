extends "res://tests/nuit_case.gd"
# What the rescued girls do in the Salon (salon_life.gd), and the outfits they keep.

const SalonLife := preload("res://scripts/nuit/salon_life.gd")
const SalonModel := preload("res://scripts/nuit/nuit_model.gd")
const Cast := preload("res://scripts/nuit/cast.gd")
const STEP := 1.0 / 30.0


# The Salon with these girls rescued: {key: outfit}.
func _salon(rescued: Dictionary) -> Node3D:
	var game := _start()
	await _until(game, func(): return game._arrived and game.phase == "hub")
	for key: String in rescued:
		game.model.state.girls[key] = {"trust": 10, "outfit": rescued[key], "colour": ""}
	game._life.open(game.map, game.model.state.girls.keys(), game._rng)
	game._spawn_hub_girls()
	return game


# Every place can be stood on and walked to, looks at something, and those of a pair face each other.
func test_every_place_of_the_salon_is_free() -> String:
	var game := await _salon({})
	var problems: Array = []
	for name: String in SalonLife.PLACES:
		var place: Dictionary = SalonLife.PLACES[name]
		var at := Vector3(place.at.x, SalonLife.FLOOR, place.at.y)
		if not game.map.fits(at, 0.33, 1.9):
			problems.append("%s: something stands there" % name)
		var cell: Vector3 = game.grid.nearest(at)
		if not place.get("behind", false) and (cell.distance_to(at) > 0.6 or game.map.door_between(cell, at, true) >= 0):
			problems.append("%s cannot be walked to (%.2f m from the nearest cell)" % [name, cell.distance_to(at)])
		if place.get("behind", false) and cell.distance_to(at) < 0.5:
			problems.append("%s should be behind the bar" % name)
		if not SalonLife.DO.has(place.do):
			problems.append("%s: %s is nothing to do" % [name, place.do])
		if place.has("with"):
			var other: Dictionary = SalonLife.PLACES[place["with"]]
			if other["with"] != name or place.at.distance_to(other.at) < 1.0 or place.at.distance_to(other.at) > 2.2:
				problems.append("%s and %s are no pair" % [name, place["with"]])
		for other_name: String in SalonLife.PLACES:
			if other_name != name and place.at.distance_to(SalonLife.PLACES[other_name].at) < 0.95:
				problems.append("%s and %s are on each other" % [name, other_name])
	await _stop(game)
	return "; ".join(problems)


# Five minutes of the Salon with everyone home: each does several things and walks, one serves behind the bar,
# nobody stands in a piece of furniture nor in somebody else, nobody goes through a door.
func test_the_girls_are_busy() -> String:
	var game := await _salon({})
	var problems: Array = []
	var life: RefCounted = game._life
	life.open(game.map, game.Model.GIRLS.keys(), game._rng)
	life.said.clear()  # the greeting
	var done := {}
	var walked := {}
	var together := 0
	var alone := 0
	var last := {}
	var away := [Vector3(-60, 1.01, 100)]
	for i in 30 * 300:
		life.step(STEP, away)
		for key: String in life.girls:
			var g: Dictionary = life.girls[key]
			done.get_or_add(key, {})[g.what] = true
			walked[key] = walked.get(key, 0.0) + g.pos.distance_to(last.get(key, g.pos))
			if g.pos.distance_to(last.get(key, g.pos)) > 0.1:
				problems.append("%s jumps" % key)
			last[key] = g.pos
			if g.what == "talk" and g.path.is_empty() and not life.girls.values().any(func(o): return o.place == SalonLife.PLACES[g.place]["with"]):
				alone += 1
		if i % 30 == 0:
			var here: Array = life.girls.values()
			for a in here.size():
				for b in a:
					if here[a].path.is_empty() and here[b].path.is_empty() and game._flat(here[a].pos, here[b].pos) < 0.7:
						together += 1
				if here[a].path.is_empty() and not game.map.fits(here[a].pos, 0.3, 1.9):
					problems.append("someone stands in something at %s" % here[a].pos)
		if problems.size() > 4:
			break
	var serving: Array = life.girls.keys().filter(func(k): return life.girls[k].serves)
	if serving.size() != 1:
		problems.append("one should serve behind the bar (%s)" % [serving])
	for key: String in life.girls:
		if not key in serving and (done[key].size() < 3 or walked[key] < 15.0):
			problems.append("%s only did %s and walked %.0f m in five minutes" % [key, done[key].keys(), walked[key]])
	if together > 6:
		problems.append("they stand in each other (%d s)" % together)
	if alone > 30 * 60:
		problems.append("someone talks alone for %d s" % (alone / 30))
	if life.said.size() > 0:
		problems.append("with nobody near they should keep quiet (%s)" % [life.said[0]])
	await _stop(game)
	return "; ".join(problems)


# A stroll ends where nobody is, nobody goes and there is nothing to do: one used to stop on a dancer's feet.
func test_a_stroll_ends_on_free_floor() -> String:
	var game := await _salon({})
	var problems: Array = []
	var life: RefCounted = game._life
	life.open(game.map, game.Model.GIRLS.keys(), game._rng)
	if life._open.size() < 60:
		problems.append("only %d points of open floor" % life._open.size())
	for i in 400:
		var key: String = life.girls.keys()[i % life.girls.size()]
		var g: Dictionary = life.girls[key]
		var at: Vector3 = life._somewhere(g)
		for name: String in SalonLife.PLACES:
			if game._flat(at, Vector3(SalonLife.PLACES[name].at.x, 0, SalonLife.PLACES[name].at.y)) < 0.95:
				problems.append("she would stop on %s" % name)
		for other: String in life.girls:
			if other != key and minf(game._flat(at, life.girls[other].goal), game._flat(at, life.girls[other].pos)) < 0.95:
				problems.append("%s would stop on %s" % [key, other])
		if problems.size() > 4:
			break
		if i % 3 == 0:  # they move about in the meantime
			g.merge({"pos": at, "goal": at, "place": "", "path": []}, true)
	await _stop(game)
	return "; ".join(problems)


# They turn to whoever comes close and wave, stay as long as their panel is open, then go back to what they did.
func test_they_stop_for_a_player() -> String:
	var game := await _salon({"bonfie": "", "marie": ""})
	var problems: Array = []
	var life: RefCounted = game._life
	var key: String = life.girls.keys().filter(func(k): return not life.girls[k].serves)[0]
	var g: Dictionary = life.girls[key]
	g.heed = 0.0
	var by: Vector3 = g.pos + Vector3(1.6, 0, 0.3)
	life.step(STEP, [by])
	if g.role != "wave" or absf(wrapf(g.yaw - atan2(1.6, 0.3), -PI, PI)) > 0.05:
		problems.append("%s should turn to the player and wave (%s, %.2f)" % [key, g.role, g.yaw])
	var at: Vector3 = g.pos
	for i in 30 * 60:
		life.step(STEP, [by])
	if g.pos.distance_to(at) > 0.01 or g.role != "idle":
		problems.append("she should stay while the player is there")
	var far := Vector3(-60, 1.01, 100)
	for i in 30 * 60:
		life.step(STEP, [far], {key: at + Vector3(2.5, 0, 0)})
	if g.pos.distance_to(at) > 0.01:
		problems.append("she should not leave while the player's panel is open")
	var went := false  # by the end she may well be back where she was
	for i in 30 * 90:
		life.step(STEP, [far])
		went = went or g.pos.distance_to(at) > 0.5
	if not went:
		problems.append("she should go on with her life once the player is gone")
	life.dance(key)
	life.step(STEP, [far])
	if g.role != "dance":
		problems.append("asked to dance, she should")
	await _stop(game)
	return "; ".join(problems)


# Back from a night: those who live there look at the elevator, the one who was saved arrives with the players and
# walks in.
func test_the_salon_greets_who_comes_back() -> String:
	var game := await _salon({})
	var problems: Array = []
	var life: RefCounted = game._life
	for how in ["won", "lost", "fled", ""]:
		life.open(game.map, ["bonfie", "marie", "fexa"], game._rng, how, "fexa" if how == "won" else "")
		if life.said.is_empty():
			problems.append("%s: nobody says a word" % how)
		var looking := 0
		for key: String in life.girls:
			var g: Dictionary = life.girls[key]
			var to: Vector3 = game.map.start - g.pos
			if absf(wrapf(g.yaw - atan2(to.x, to.z), -PI, PI)) < 0.05:
				looking += 1
			elif g.serves or Vector2(to.x, to.z).length() < SalonLife.IN_VIEW:
				problems.append("%s: %s does not look at the elevator" % [how, key])
		if looking < 1:
			problems.append("%s: nobody looks at the elevator" % how)
		var posed := 0
		for i in 45:  # one second and a half later
			life.step(STEP, [Vector3(-60, 1.01, 100)])
		for key: String in life.girls:
			posed += 1 if life.girls[key].role == SalonLife.BACK[how].pose else 0
		if posed < 1:
			problems.append("%s: nobody shows anything (%s)" % [how, life.girls.values().map(func(g): return g.role)])
		if how == "won":
			if life.girls.fexa.pos.distance_to(game.map.start) > 3.2:
				problems.append("the one who was saved should arrive with the players")
			for i in 30 * 30:
				life.step(STEP, [Vector3(-60, 1.01, 100)])
			if life.girls.fexa.pos.distance_to(game.map.start) < 3.0:
				problems.append("then she should walk in")
	await _stop(game)
	return "; ".join(problems)


# She does not cut herself short to say hello to someone who comes close.
func test_a_greeting_waits_for_what_is_being_said() -> String:
	var game := await _salon({"bonfie": ""})
	var node: Node3D = game.hub_girls.bonfie
	game._life.girls.bonfie.merge({"path": [], "left": 60.0}, true)
	game.player.global_position = node.global_position + Vector3(0, 0, 1.6)
	node.remove_meta("greeted")
	game._say("bonfie", "Merci de m'avoir sortie de là !")
	await _frames(4)
	var words: Label3D = node.get_node_or_null("Bubble")
	var result := "" if words != null and words.text == "Merci de m'avoir sortie de là !" else "she says \"%s\"" % (words.text if words else "")
	await _stop(game)
	return result


# What everyone sees is what the host decided: the nodes follow, and a client takes what it hears.
func test_everyone_sees_the_same_salon() -> String:
	var game := await _salon({"bonfie": "", "chiku": "", "goldie": ""})
	var problems: Array = []
	game.player.global_position = Vector3(-60, 1.01, 22)
	await _frames(120)
	for key: String in game.hub_girls:
		var g: Dictionary = game._life.girls[key]
		if game.hub_girls[key].global_position.distance_to(g.pos) > 0.6:
			problems.append("%s is drawn %.1f m from where she is" % [key, game.hub_girls[key].global_position.distance_to(g.pos)])
	game._life.girls.clear()  # a client has no such list
	game._h([["bonfie", Vector3(-57.5, 1.01, 36.3), 1.0, "clap"]])
	await _frames(3)
	if game.hub_girls.bonfie.global_position.distance_to(Vector3(-57.5, 1.01, 36.3)) > 0.05 and game._busy.bonfie.role != "clap":
		problems.append("a client should show what the host says")
	await _stop(game)
	return "; ".join(problems)


# The outfit chosen for a girl stays on her: lost again in a basement, back in the Salon, and when the game is
# started again. No move brings back the clothes of another one.
func test_an_outfit_stays_on() -> String:
	var problems: Array = []
	var game := await _night(2, {"marie": "Grenouillère", "bonfie": "Jessica Rabbit"})
	if game == null:
		return "night never started"
	await _until(game, func(): return not game.girl.is_empty())
	game.model.state.colours.bonfie = ["Givre"]
	game.model.set_colour("bonfie", "Givre")
	for key: String in ["marie", "bonfie"]:
		game._finish_night(false, true)
		await _until(game, func(): return game._arrived and game.phase == "hub", 900)
		game._descend(2, 0, key)
		if not await _until(game, func(): return game.phase == "night" and game._arrived, 900):
			problems.append("%s: the night never opened" % key)
			continue
		var outfit: String = game.model.state.girls[key].outfit
		if game.girl.node.get_meta("outfit") != outfit:
			problems.append("%s lost again should wear %s (%s)" % [key, outfit, game.girl.node.get_meta("outfit")])
		if game.girl.node.get_meta("colour") != game.model.state.girls[key].colour:
			problems.append("%s lost again should keep her colour" % key)
	game.model.state.girls.marie.outfit = "Nue"
	if game._worn_below("marie") != "":
		problems.append("the basements only show clothes")
	game.model.state.girls.marie.outfit = "Grenouillère"
	game.model.save_file(SAVE)
	game.queue_free()
	await _frames(2)
	game = NuitScene.instantiate()  # started again on the same save
	Engine.get_main_loop().root.add_child(game)
	if not await _until(game, func(): return game._arrived and game.phase == "hub", 900) or game.hub_girls.marie.get_meta("outfit") != "Grenouillère" \
			or game.hub_girls.bonfie.get_meta("outfit") != "Jessica Rabbit" or game.hub_girls.bonfie.get_meta("colour") != "Givre":
		problems.append("started again, they should wear what was chosen")
	await _stop(game)
	return "; ".join(problems)


# The wheel, as a player uses it: E in front of it, one spin paid, everyone sees it stop on what was won, what was won
# is put on, and the player's own eyes come back.
func test_the_wheel_gives_what_it_shows() -> String:
	var game := await _salon({"fexa": ""})
	var problems: Array = []
	var wheel: Node3D = game._salon.wheel
	game.model.state.tokens = 100
	game.player.global_position = Vector3(-56.4, 1.01, 31.8)
	game.player.rotation.y = -PI / 2.0  # towards +X
	for i in 40:
		game._life.girls.fexa.pos = Vector3(-60, 1.01, 22)
		await _frames(1)
	if game._interaction().get("kind") != "wheel":
		problems.append("E should turn the wheel (%s)" % game._interaction())
	game._use()
	if not wheel.view.current or not game.ui.at_wheel():
		problems.append("the wheel should be on the screen")
	var stops := 0
	for round in 3:
		var shown: Array = game.model.state.wheel.duplicate(true)
		if round == 1:  # a colour for her, to put on
			for prize: Dictionary in game.model.state.wheel:
				if prize.kind == "colour":
					prize.merge({"girl": "fexa", "name": "Toxique"}, true)
					break
		var before: int = game.model.state.tokens
		game.ui._wheel.spin.pressed.emit()
		if not wheel.turning or not game.ui._wheel.spin.disabled:
			problems.append("the wheel should turn, and only once at a time")
		var prize: Dictionary = game._spun_by[1]
		if prize.kind in ["colour", "clothes", "gift"] and game.model.state.tokens != before - game.Model.SPIN_COST:
			problems.append("a spin should cost %d jetons" % game.Model.SPIN_COST)
		game.ui.spin_requested.emit()  # again, by someone else
		wheel._time = wheel.SECONDS - 0.05
		await _until(game, func(): return not wheel.turning, 60)
		stops += 1
		var step := TAU / shown.size()
		var under: int = posmod(roundi(wheel._angle / step), shown.size())
		if wheel._words[under].text != game.Model.prize_name(prize):
			problems.append("it stops on %s and gives %s" % [wheel._words[under].text, game.Model.prize_name(prize)])
		if not game.Model.prize_name(prize) in game.ui._wheel.said.text or game.ui._wheel.spin.disabled:
			problems.append("the panel should say it: %s" % game.ui._wheel.said.text)
	game.model.state.colours.fexa = ["Toxique"]
	game._wear({"kind": "colour", "girl": "fexa", "name": "Toxique"})
	await _frames(2)
	if game.hub_girls.fexa.get_meta("colour") != "Toxique" or game.model.state.girls.fexa.colour != "Toxique":
		problems.append("what was won should be put on")
	game.ui.close()
	await _frames(1)
	if not game.player.camera.current:
		problems.append("the player should see with their own eyes again")
	game.model.state.tokens = 3
	game._ask("spin", [])
	if wheel.turning or game.model.state.tokens != 3:
		problems.append("no spin without the jetons")
	await _stop(game)
	return "; ".join(problems)


# Each outfit of each girl, by its visible pieces: the same ones whatever she does.
func test_no_move_changes_an_outfit() -> String:
	var problems: Array = []
	var catalog: Node = Engine.get_main_loop().root.get_node("Catalog")
	for key: String in SalonModel.GIRLS:
		var entry: Dictionary = catalog.get_entry(SalonModel.GIRLS[key].hub)
		var done := 0
		for outfit: String in entry.get("outfits", {}):
			if Cast.dressed(key, outfit) != "" or done >= 2:
				continue
			done += 1
			var actor: Node3D = Cast.make_girl(key, entry, outfit)
			Engine.get_main_loop().root.add_child(actor)
			var before := _pieces(actor)
			for role in ["idle", "walk", "wave", "clap", "dance", "sad"]:
				actor.play(role, 1.0 if role == "walk" else 0.0)
				actor.moves.advance(0.4)
				actor.moves.advance(0.4)
				if _pieces(actor) != before:
					problems.append("%s in %s: %s changes what she wears" % [key, outfit, role])
			actor.free()
	return "; ".join(problems)


func _pieces(actor: Node3D) -> Array:
	return actor.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_visible_in_tree() and not m.scale.is_zero_approx()).map(func(m): return m.name)
