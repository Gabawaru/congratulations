extends "res://tests/nuit_case.gd"
# The story of the arcade: what is told and when, its words, its places, its notebook, and the scenes as they are played.

const Tale := preload("res://scripts/nuit/tale.gd")
const Model := preload("res://scripts/nuit/nuit_model.gd")
const Cast := preload("res://scripts/nuit/cast.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Actor := preload("res://scripts/nuit/actor.gd")
const NuitUI := preload("res://scripts/nuit/nuit_ui.gd")
const Pad := preload("res://scripts/nuit/pad.gd")


func _model(girls := []) -> RefCounted:
	var m := Model.new()
	for key: String in girls:
		m.state.girls[key] = {"trust": 0, "outfit": "", "colour": ""}
	return m


func _all() -> Array:
	return Model.GIRLS.keys()


# Every line has a voice, a place to be seen from, a sound that exists and words that fit in the band.
func test_every_line_can_be_shown() -> String:
	var sfx := (Engine.get_main_loop() as SceneTree).root.get_node("Sfx")
	for id: String in Tale.SCENES:
		if Tale.title(id) == id:
			return "%s has no name for the notebook" % id
		for l: Array in Tale.SCENES[id]:
			var opts: Dictionary = l[2] if l.size() > 2 else {}
			var says := []
			if l[0] == "?":
				if l[1].size() < 2 or l[1].size() > 4:
					return "%s: %d answers" % [id, l[1].size()]
				for a: Array in l[1]:
					if a[0].length() > 60:
						return "%s: this answer is too long: %s" % [id, a[0]]
					if a[2] != "":
						says.append([a[1], a[2]])
			else:
				says.append([l[0], l[1]])
			for s: Array in says:
				if not Folk.WHO.has(s[0]):
					return "%s: nobody is called %s" % [id, s[0]]
				if s[1].length() > 190:
					return "%s: too long to be read: %s" % [id, s[1]]
				if s[0] in Model.GIRLS and not Tale.cast_of(id).has(s[0]):
					return "%s speaks in %s and is not there" % [s[0], id]
			for key: String in opts:
				if not key in ["see", "cam", "do", "all", "fx", "dark", "white", "only", "who", "alone", "keep", "big"]:
					return "%s: what is '%s'?" % [id, key]
			if opts.has("see") and not Tale.VIEWS.has(opts.see) or opts.has("cam") and not opts.cam in ["close", "two", "me"]:
				return "%s: nothing to be seen: %s" % [id, opts]
			if opts.has("fx") and not opts.fx in sfx.roles():
				return "%s: no sound is called %s" % [id, opts.fx]
			if opts.has("do") and not opts.do in ["talk", "wave", "clap", "sad", "hands_up", "dance", "idle"]:
				return "%s: no move is called %s" % [id, opts.do]
	return ""


# Everyone stands on the floor of the Salon, nobody inside another, and the stairs can be reached.
func test_everyone_has_room_in_the_scenes() -> String:
	var level: Node3D = (load(Cast.decor("salon")) as PackedScene).instantiate()
	level.setup()
	var wrong := ""
	for place: String in Tale.PLACES:
		var taken: Array[Vector2] = []
		for who: String in Tale.PLACES[place]:
			var at: Vector2 = Tale.PLACES[place][who][0]
			var p := Vector3(at.x, Tale.FLOOR, at.y)
			if level.grid.nearest(p).distance_to(p) > 0.65:
				wrong = "%s: %s is not on the floor (%.2f m away)" % [place, who, level.grid.nearest(p).distance_to(p)]
			for other in taken:
				if other.distance_to(at) < 1.1:
					wrong = "%s: %s is in someone's way" % [place, who]
			taken.append(at)
	level.free()
	return wrong


func test_what_is_told_and_when() -> String:
	var m := _model()
	if Tale.due(m.state) != ["debut"]:
		return "the first night does not begin with its scene"
	if Tale.due(m.state) != [] or Tale.due(m.state, "lost") != [] or Tale.due(m.state, "fled") != []:
		return "something is told again, or for nothing"
	var got := []
	for n in _all().size():
		var key: String = _all()[n]
		m.state.girls[key] = {"trust": 0, "outfit": "", "colour": ""}
		got = Tale.due(m.state, "won", key, 2)
		var must := ["fille:" + key, "appel:%d" % (n + 1)] if n < 6 else ["fille:" + key, "fin"]
		if got != must:
			return "girl %d (%s): %s instead of %s" % [n + 1, key, got, must]
	if not m.finished():
		return "everyone is home and it is not over"
	if Tale.due(m.state, "won", "chiku", 0) != [] or Tale.due(m.state, "won", "chiku", Tale.LAST_FLOOR) != ["fond"]:
		return "the bottom is not told once, on its own"
	if Tale.due(m.state) != []:
		return "a finished game starts with a scene again"
	return ""


# A save from before the tale: what is behind is not told, what is ahead is.
func test_an_old_save_only_hears_what_is_new() -> String:
	var old := Model.fresh()
	old.erase("told")
	old.erase("pages")
	for key: String in ["chiku", "marie"]:
		old.girls[key] = {"trust": 3, "outfit": "", "colour": ""}
	var state := Model.normalise(old)
	if not state.has("told") or not state.has("pages") or not state.pages.is_empty():
		return "nothing was made of the old save"
	if Tale.due(state) != []:
		return "a scene from the past is shown"
	state.girls["fexa"] = {"trust": 0, "outfit": "", "colour": ""}
	if Tale.due(state, "won", "fexa", 1) != ["fille:fexa", "appel:3"]:
		return "the next girl has nothing to say"
	var done := Model.fresh()
	done.erase("told")
	for key: String in _all():
		done.girls[key] = {"trust": 9, "outfit": "", "colour": ""}
	done = Model.normalise(done)
	if Tale.due(done) != ["fin"]:
		return "whoever had already saved everyone never sees the end"
	return ""


func test_the_notebook() -> String:
	if Tale.PAGES.size() != Model.FLOORS.size() * Tale.PAGES_EACH:
		return "%d pages for %d floors" % [Tale.PAGES.size(), Model.FLOORS.size()]
	var state := Model.fresh()
	var order := []
	for floor in Model.FLOORS.size():
		for k in 5:
			var page := Tale.next_page(state, floor)
			if page < 0:
				break
			state.pages.append(page)
			order.append(page)
	if order != range(Tale.PAGES.size()):
		return "the pages come as %s" % [order]
	var kept := Model.normalise(JSON.parse_string(JSON.stringify(state)))
	if kept.pages.size() != Tale.PAGES.size() or Tale.next_page(kept, 3) != -1:
		return "the pages are lost with the save"
	for text: String in Tale.PAGES:
		if text.length() > 170:
			return "this page does not fit: " + text
	for key: String in _all():
		if Tale.going_down(key, false, 0) == "" or Tale.going_down(key, true, 1) == Tale.going_down(key, true, 2):
			return "%s has no reason to be down there" % key
	for by: String in ["", "endo", "dr_livesey", "padoru"]:
		if Tale.comment("lost", by, 7) == "" or Tale.comment("won", by, -7) == "":
			return "the switchboard has nothing to say"
	return ""


# A new game opens with the first scene; the player cannot move meanwhile, reads it to the end and is free.
func test_the_first_night_opens_with_its_scene() -> String:
	Session.scenes = 1
	var game := _start()
	var wrong := await _first_night(game)
	Session.scenes = 0
	await _stop(game)
	return wrong


func _first_night(game: Node3D) -> String:
	if not await _until(game, func(): return game.tale.on(), 900):
		return "no scene at the start"
	if game.tale.scene() != "debut":
		return "it starts with " + game.tale.scene()
	if game.player.process_mode != Node.PROCESS_MODE_DISABLED or not game.tale.camera.current or game.ui._safe.visible:
		return "the player still plays behind the scene"
	if not game._interaction().is_empty():
		return "something can be used during a scene"
	var asked := false
	for k in 60:
		if not game.tale.on():
			break
		if game.tale._cinema.choosing():
			var one := InputEventKey.new()
			one.physical_keycode = KEY_2
			one.pressed = true
			game._unhandled_input(one)
			asked = true
		else:
			var key := InputEventKey.new()
			key.physical_keycode = KEY_E
			key.pressed = true
			game._unhandled_input(key)
		await _frames(2)
	if game.tale.on():
		return "it never ends"
	if not asked:
		return "nothing was asked"
	if game.player.process_mode == Node.PROCESS_MODE_DISABLED or not game.player.camera.current or not game.ui._safe.visible:
		return "the player is not given back the game"
	if game.model.state.told != ["debut"] or not game._watching.is_empty():
		return "it does not count as told"
	return ""


# The way out at the end: skipping leaves the last question, "stay" gives the game back, and the stairs then open.
func test_the_end_is_not_skipped_by_accident() -> String:
	Session.scenes = 1
	var game := _start()
	var wrong := await _the_end(game)
	Session.scenes = 0
	await _stop(game)
	return wrong


func _the_end(game: Node3D) -> String:
	await _until(game, func(): return game.tale.on(), 900)
	game.tale.skip()
	if game.tale.on():
		return "the first scene cannot be skipped"
	game._req("town", [])
	if game._leaving:
		return "the town is open before the end"
	game.player.global_position = game.STAIRS
	if game._interaction().get("kind", "") != "stairs":
		return "nothing at the foot of the stairs"
	game._use()
	if game.ui.is_open():
		return "the stairs ask something although they are shut"
	for key: String in _all():
		game.model.state.girls[key] = {"trust": 0, "outfit": "", "colour": ""}
	game._life.open(game.map, _all(), game._rng)
	game._spawn_hub_girls()
	game._show_scenes(Tale.due(game.model.state))
	if game.tale.scene() != "fin" or game.tale.stage.size() != 7:
		return "the end is not played by the seven of them"
	game.tale.skip()
	if not game.tale.on() or not game.tale._lines[game.tale._at].opts.get("keep", false):
		return "skipping the end skips what it opens"
	game.tale.next()
	game.tale.next()
	if not game.tale._cinema.choosing():
		return "nobody asks whether to go up"
	game.tale._cinema.choose(1)
	game.tale.next()
	game.tale.next()
	if game.tale.on() or game._leaving:
		return "staying does not stay"
	game.player.global_position = game.STAIRS
	game._use()
	if not game.ui.is_open():
		return "the stairs do not ask"
	game.ui.close()
	return ""


# The page is shown beside the game, and what the game says at that moment can still be read.
func test_a_page_does_not_cover_the_message() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var wrong := ""
	var before := Pad.touch
	for touch: bool in [false, true]:
		Pad.touch = touch
		var ui: CanvasLayer = NuitUI.new()
		tree.root.add_child(ui)
		ui.say("Étage 9 : La Pizzeria. Trouve Goldie et ramène-la à l'ascenseur !")
		ui.show_page(Tale.page_title(0), Tale.PAGES[0])
		for i in 3:
			await tree.process_frame
		if ui._card.get_global_rect().intersects(ui.message.get_global_rect()):
			wrong += "touch %s: the page %s is over the message %s; " % [touch, ui._card.get_global_rect(), ui.message.get_global_rect()]
		ui.free()
	Pad.touch = before
	return wrong


# A page lies in the basement: walked over, it is read, kept with the save and never comes again.
func test_a_page_is_found_and_kept() -> String:
	var game := await _night(1)
	if game == null:
		return "no night"
	var wrong := ""
	if game.page.is_empty() or game.page.number != Tale.PAGES_EACH:
		wrong = "the first page of the floor is not there: %s" % [game.page]
	elif game.grid.nearest(game.page.pos).distance_to(game.page.pos) > 0.6:
		wrong = "it is out of reach"
	else:
		game.player.global_position = game.page.pos + Vector3.UP * 0.1
		if not await _until(game, func(): return game.page.taken, 120):
			wrong = "walking over it does nothing"
		elif game.model.state.pages != [Tale.PAGES_EACH] or not game._layout().page.is_empty():
			wrong = "it is not kept: %s" % [game.model.state.pages]
		elif Tale.next_page(game.model.state, 1) != Tale.PAGES_EACH + 1:
			wrong = "the same page again"
	await _stop(game)
	return wrong
