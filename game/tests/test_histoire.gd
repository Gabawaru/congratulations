extends "res://tests/story_case.gd"
# The story mode played for real, headless: the first missions, a contract, somebody who follows, the big wheel, the
# street, and what the finale opens. tools/harness.sh storytest plays all the rest.

const Car := preload("res://scripts/histoire/car.gd")


func test_the_first_missions() -> String:
	var game: Node3D = await _town()
	if game == null:
		return "the town did not open"
	var out := ""
	if not await _wait(func() -> bool: return game.scene_on(), 10.0):
		out = "the first scene does not begin"
	elif not game.cars.has(game.OWNED):
		out = "the first scene shows a car that is not there yet"
	else:
		var way := PhysicsRayQueryParameters3D.create(Places.at("airport_view") + Vector3.UP * 1.8, game.cars[game.OWNED].global_position + Vector3.UP * 0.8, Car.WALLS | Car.GROUND)
		if not game.get_world_3d().direct_space_state.intersect_ray(way).is_empty():
			out = "something hides the car that the first scene shows"
	if out == "":
		out = await _play(game, func() -> bool: return "porte" in game.model.state.done)
	if out == "" and (not game.model.finished() and game.model.state.xp <= 0):
		out = "two missions done and nothing learnt"
	await _close(game)
	return out


# Somebody you lead stood still for good as soon as they had stopped beside you.
func test_who_follows_you_walks_again() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	_calm(game)
	var out := ""
	var here := Places.at("journal")
	game.place_player(here, 0.0)
	var who := 12
	if game.people.hire(who, Roads.flat(here) + Vector2(0.0, 1.4)) < 0:
		out = "nobody could be hired"
	else:
		game.people.follow(who, game.me())
		await _wait(func() -> bool: return false, 2.0)
		var there := Places.at("mairie")  # round the corner: the way there begins less than a step away
		if Roads.clear(game.people.at_of(who), Roads.flat(there)):
			out = "nothing stands between the two places"
		game.place_player(there, 0.0)
		if out == "" and not await _wait(func() -> bool: return game.people.at_of(who).distance_to(Roads.flat(game.player.global_position)) < 4.0, 30.0):
			out = "still %.0f m behind" % game.people.at_of(who).distance_to(Roads.flat(game.player.global_position))
	await _close(game)
	return out


# The small games once drew themselves in a corner, half out of the screen: they had no size.
func test_a_small_game_fills_the_screen_and_takes_the_keys() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	_calm(game)
	game.autoplay = false
	game.ui.open_game("muscu", 1, 0, "")
	await _wait(func() -> bool: return false, 0.2)
	var games: Control = game.ui.games
	var out := ""
	var screen: Vector2 = game.get_viewport().get_visible_rect().size
	if games.size.distance_to(screen) > 1.0:
		out = "it is %s, the screen %s" % [games.size, screen]
	elif not Rect2(Vector2.ZERO, screen).encloses(games._box()):
		out = "it draws itself at %s" % games._box()
	for key: int in [KEY_LEFT, KEY_RIGHT, KEY_LEFT]:
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			e.pressed = down
			Input.parse_input_event(e)
		await _wait(func() -> bool: return false, 0.1)
	if out == "" and games._at <= 0.0:
		out = "the keys do nothing"
	await _close(game)
	return out


func test_a_contract_is_kept() -> String:
	var game: Node3D = await _town(["arrivee", "porte", "annonce"])
	if game == null:
		return "the town did not open"
	_calm(game)
	game.quest._pause = 0.0
	var out := ""
	for key: String in ["fleurs", "garde"]:
		game.model.state.gigs.clear()
		game.model.state.gig = ""
		game.quest.refresh()
		var o: Dictionary = Gigs.offer(key, 11, 1)
		var money: int = game.model.state.money
		out = game.model.accept(o)
		if out == "":
			game.quest._begin(o.id)
			out = await _play(game, func() -> bool: return game.quest.run.is_empty() or game.model.state.gig != o.id)
		if out == "" and game.model.state.money <= money:
			out = "%s paid nothing" % key
		if out != "":
			break
	await _close(game)
	return out


func test_the_big_wheel() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	_calm(game)
	var out := ""
	var foot := Places.at("pier_wheel")
	game.place_player(foot, 0.0)
	game.model.earn(20)
	game.ask("wheel", [])
	if not await _wait(func() -> bool: return game.fair.cabin >= 0 and game.player.global_position.y > foot.y + 6.0, 70.0):
		out = "it does not go up (cabin %d, height %.1f)" % [game.fair.cabin, game.player.global_position.y]
	game.ask("wheel_off", [false])
	if out == "" and not await _wait(func() -> bool: return game.fair.cabin < 0 and game.player.global_position.distance_to(foot) < 5.0, 5.0):
		out = "one stays up there"
	await _close(game)
	return out


# Six o'clock in Shanghai: whoever stands at their own desk is working; three steps further, they are leaving.
func test_one_is_left_alone_at_ones_desk() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	_calm(game)
	game.player.set_physics_process(false)
	game.jobs.office("shanghai", 0)
	game.jobs._fly()
	var out := ""
	if not await _wait(func() -> bool: return game.land == "bureau" and not game.busy(), 8.0):
		out = "the plane never landed"
	else:
		game.units.clear("colleague")
		game.jobs.now.phase = "sortie"
		game.jobs._watch_the_door()
		var desk := Places.at("bureau_moi")
		var boss: Dictionary = game.units.ones.filter(func(o: Dictionary) -> bool: return o.role == "boss")[0]
		boss.patrol = []
		boss.path = []
		boss.at = desk + Vector3(-5.0, 0, 0)
		boss.home = PI / 2.0
		game.player.global_position = desk
		await _wait(func() -> bool: return false, 6.0)
		if game.jobs.now.seen != 0:
			out = "told off at their own desk"
		game.player.global_position = desk + Vector3(-2.4, 0, 0)
		if out == "" and not await _wait(func() -> bool: return game.jobs.now.get("seen", 0) > 0, 6.0):
			out = "nobody sees them leave"
	await _close(game)
	return out


# In a house one burgles: those who go round come to look when one runs, not when one walks.
func test_running_is_heard() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	_calm(game)
	game.player.set_physics_process(false)
	game.quest._pause = 0.0
	var o := Gigs.offer("coup", 3, 1)
	o.house = "c2"
	var out: String = game.model.accept(o)
	game.quest._begin(o.id)
	game.place_player(Places.at(game.quest.run.door), 0.0)
	await _wait(func() -> bool: return false, 0.3)
	game.crime._ask = {"house": "c2", "seed": 3, "need": 100, "hard": false}
	game.crime._go_in()
	if out == "" and not await _wait(func() -> bool: return game.land == "c2" and not game.busy(), 8.0):
		out = "the door does not open"
	elif out == "":
		var guard: Dictionary = game.units.ones.filter(func(o: Dictionary) -> bool: return not o.camera and not o.get("asleep", false))[0]
		game.units.watch = false
		game.crime._grace = 1e9
		for run: bool in [false, true]:
			guard.at = Places.at("c2_ronde1")
			guard.path = []
			guard.wait = 1e9
			guard.ears = 0.0
			game.player.global_position = guard.at + Vector3(2.0, 0, 0)
			game.player.velocity = Vector3(6.0 if run else 3.0, 0, 0)
			await _wait(func() -> bool: return false, 1.0)
			if (guard.wait < 1e8) != run:
				out = "a guard two metres away %s" % ("hears nothing" if run else "comes for a footstep")
				break
	await _close(game)
	return out


# One purse for both modes: the coins earned down in the arcade are there in town, and it is said once.
func test_the_coins_come_up() -> String:
	_purse = 7
	Session.brought = 7
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		Session.brought = 0
		return "the town did not open"
	var out := ""
	if game.model.state.jetons != 7 or Session.brought != 0:
		out = "%d coins, %d still down there" % [game.model.state.jetons, Session.brought]
	await _close(game)
	return out


# The end of the story: everything is open, the Brigade goes home, and comes back only when asked.
func test_the_finale_opens_the_free_mode() -> String:
	var before: Array = Missions.LIST.filter(func(m: Dictionary) -> bool: return not m.get("side", false) and m.id != "finale").map(func(m: Dictionary) -> String: return m.id)
	var game: Node3D = await _town(before, 21.0)
	if game == null:
		return "the town did not open"
	game.ask("start", ["finale"])
	var out: String = await _play(game, func() -> bool: return "finale" in game.model.state.done, 60.0)
	if out == "":
		game.model.state.minute = 15 * 60
		if not game.model.finished():
			out = "the story is not finished"
		elif game.model.state.brigade or game.model.has_brigade():
			out = "the Brigade is still out"
		else:
			game.ask("patrols", [true])
			if not game.model.has_brigade():
				out = "the Brigade does not come back when asked"
	if out == "" and not game.model.offers(false).any(func(o: Dictionary) -> bool: return o.key == "dossier"):
		out = "no endless story on offer"
	await _close(game)
	return out


# Every wheel touches the ground: the cars left half on a pavement, those of the dealer, those that drive by, one that is
# pushed aside, and one that is brought across a kerb.
func test_cars_stand_on_their_wheels() -> String:
	var game: Node3D = await _town(["arrivee", "porte"])
	if game == null:
		return "the town did not open"
	_calm(game)
	var driving := func() -> Array: return range(game.traffic.many).filter(func(k: int) -> bool: return not game.traffic.minds[k].gone and game.traffic.minds[k].k >= game.traffic.minds[k].bend)
	await _wait(func() -> bool: return driving.call().size() > 3, 10.0)
	game.bring_car("camionnette", "#ffffff", Vector3(50.0, 0.4, 170.5), 0.0)
	var pushed: int = driving.call()[0]
	for i in 2:
		game.traffic.bump(pushed, Roads.right(game.traffic._heading(game.traffic.cars[pushed])) * 1.6)
	await _wait(func() -> bool: return false, 0.5)
	var out := ""
	for c: Node3D in game.cars.values() + game._shown + driving.call().map(func(k: int) -> Node3D: return game.traffic.cars[k]):
		var gaps: Array = c.wheels.map(func(hub: Node3D) -> float: return _under_wheel(game, hub, 0.35 if Car.KINDS[c.kind].has("van") else 0.32))
		if gaps.any(func(gap: float) -> bool: return absf(gap) > 0.02):
			out += "\n  %s %s at (%.1f, %.2f, %.1f): %s m under its wheels" % [c.name, c.kind, c.global_position.x, c.global_position.y, c.global_position.z, gaps.map(func(gap: float) -> float: return snappedf(gap, 0.01))]
	await _close(game)
	return out


# What is left between a wheel and the ground, in metres.
static func _under_wheel(game: Node3D, hub: Node3D, radius: float) -> float:
	var at := hub.global_position
	var hit := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 3.0, Car.GROUND))
	return at.y - radius - hit.position.y if not hit.is_empty() else INF
