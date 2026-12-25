extends RefCounted
# Nuit Blanche rules: who owns which scene, unlock order, nights, gifts, save.

const Model := preload("res://scripts/nuit/nuit_model.gd")


func _model() -> RefCounted:
	var m: RefCounted = Model.new()
	m.set_catalog(Engine.get_main_loop().root.get_node("Catalog").entries())
	return m


func test_every_catalog_scene_has_an_owner_or_a_rule() -> String:
	var m := _model()
	var scenes: Array = Engine.get_main_loop().root.get_node("Catalog").entries().filter(func(e): return e["kind"] == "scene")
	if scenes.size() < 50:
		return "expected the ~59 imported scenes, got %d" % scenes.size()
	var listed: Array = m.all_scenes()
	for e in scenes:
		if not e["id"] in listed:
			return "scene %s is in no girl's list" % e["id"]
	return ""


func test_scene_owners_from_names() -> String:
	var cases := {"Fexa - pieds": ["fexa"], "Type 0 - fellation (UFN)": ["type0"], "Trio Frenni & Bonfie 2": ["frenni", "bonfie"],
		"Fexa Krampus - scène": ["fexa"], "Fredina - main": []}
	for name in cases:
		if Model.scene_girls(name) != cases[name]:
			return "%s -> %s" % [name, Model.scene_girls(name)]
	return ""


func test_nothing_unlocked_before_rescue_then_softest_first() -> String:
	var m := _model()
	if m.unlocked_count() != 0:
		return "a new game must have no scene unlocked"
	var rng := RandomNumberGenerator.new()
	m.end_night(1, "bonfie", 0, true, false)
	m.add_trust("bonfie", Model.FIRST_SCENE_TRUST - m.trust("bonfie"))
	var open: Array = m.scenes_of("bonfie").filter(m.is_unlocked)
	if open.size() != 1 or not m.scene_name(open[0]).contains("baiser"):
		return "first unlocked Bonfie scene should be the kiss, got %s" % [open.map(m.scene_name)]
	m.add_trust("bonfie", 100)
	var own: Array = m.scenes_of("bonfie")
	var trio := own.filter(func(id): return m.scene_name(id).begins_with("Trio"))
	if trio.is_empty() or trio.any(m.is_unlocked):
		return "trio scenes need Frenni too"
	return "" if own.filter(m.is_unlocked).size() == own.size() - trio.size() else "max trust should open all her own scenes"


func test_night_outcomes() -> String:
	var m := _model()
	var lost: String = m.end_night(0, "fexa", 5, false, false)
	if m.state.tokens != 0 or m.is_rescued("fexa") or not lost.contains("perdus"):
		return "a lost night keeps nothing"
	m.end_night(0, "fexa", 5, false, true)
	if m.state.tokens != 5 or m.is_rescued("fexa"):
		return "a retreat keeps the tokens, not the girl"
	m.end_night(1, "fexa", 3, true, false)
	if m.state.tokens != 11 or m.trust("fexa") != Model.RESCUE_TRUST or m.state.deepest != 2:
		return "success: tokens x floor value, girl rescued, next floor open (%s)" % m.state
	m.end_night(1, "fexa", 0, true, false)
	return "" if m.trust("fexa") == Model.RESCUE_TRUST + Model.NIGHT_TRUST + Model.RESCUE_AGAIN_TRUST else "rescuing her again adds trust"


func test_lost_girl_prefers_missing_ones_and_respects_pools() -> String:
	var m := _model()
	var rng := RandomNumberGenerator.new()
	for i in 30:
		if m.lost_girl("ufn", rng) == "goldie" or m.lost_girl("fapnaf", rng) == "type0":
			return "a girl who was not in that game was picked"
	var anywhere := {}
	for i in 300:
		anywhere[m.lost_girl("all", rng)] = true
	if anywhere.size() != Model.GIRLS.size():
		return "anyone can be lost in the new basements (%s)" % [anywhere.keys()]
	for key in ["bonfie", "chiku", "fexa", "frenni", "marie"]:
		m.state.girls[key] = {"trust": 10, "outfit": "", "colour": ""}
	for i in 20:
		if m.lost_girl("fapnaf", rng) != "goldie":
			return "Goldie is the only one missing from FAPNAF"
	return ""


func test_gift_costs_tokens() -> String:
	var m := _model()
	m.state.girls["marie"] = {"trust": 10, "outfit": "", "colour": ""}
	if not m.gift("marie").contains("jetons") or m.trust("marie") != 10:
		return "no gift without tokens"
	m.state.tokens = 7
	m.gift("marie")
	return "" if m.state.tokens == 2 and m.trust("marie") == 10 + Model.GIFT_TRUST else "gift: -5 tokens, +trust"


func test_save_round_trip_and_rejects_bad_files() -> String:
	var path := "user://test-nuit.json"
	var m := _model()
	m.state.tokens = 42
	m.state.girls["goldie"] = {"trust": 55, "outfit": "Robe", "colour": ""}
	if m.save_file(path) != "":
		return "save failed"
	var back := _model()
	if back.load_file(path) != "" or back.state.tokens != 42 or back.trust("goldie") != 55 or not back.state.tokens is int:
		return "reload lost data: %s" % back.state
	m.state.tokens = 43
	if m.save_file(path) != "" or back.load_file(path) != "" or back.state.tokens != 43:
		return "a save must take the place of the one before"
	if FileAccess.file_exists(path + ".tmp"):
		return "a save must not leave another file behind"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(Model.fresh().merged({"tokens": -3}, true)))
	f.close()
	var bad := _model()
	var error: String = bad.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if error == "" or bad.state.tokens != 0:
		return "a broken save must be refused"
	if not Model.validate(Model.fresh()):
		return "a new game must be a good save"
	for wrong: Dictionary in [{"difficulty": 9}, {"girls": {"inconnue": {"trust": 1, "outfit": "", "colour": ""}}}, {"girls": {"fexa": {"trust": 1, "outfit": "", "colour": "Verte"}}},
			{"clothes": {"fexa": ["Nue"]}}, {"colours": {"inconnue": ["Dorée"]}}, {"wheel": 3}]:
		if Model.validate(Model.fresh().merged(wrong, true)):
			return "%s must be refused" % wrong
	return ""


# The players' saves were made when the game had four basements: nothing they earned may be lost.
func test_a_save_of_the_first_version_still_loads() -> String:
	var path := "user://test-nuit-v1.json"
	var names := ["Pizzeria", "Backroom", "Pizzeria cauchemar", "Backroom cauchemar"]
	for old in 4:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string('{"version":1,"tokens":37,"deepest":%d,"girls":{"fexa":{"trust":64,"outfit":"Bikini"}},"seen":["scene_x"]}' % old)
		f.close()
		var m := _model()
		var error: String = m.load_file(path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if error != "":
			return "a save of version 1 was refused: %s" % error
		if m.state.tokens != 37 or m.trust("fexa") != 64 or m.state.girls.fexa.outfit != "Bikini" or m.state.seen != ["scene_x"]:
			return "something was lost on the way: %s" % m.state
		if not Model.FLOORS[m.state.deepest].name.ends_with(names[old]) or m.state.difficulty != 1:
			return "deepest floor %d should still be %s, not %s" % [old, names[old], Model.FLOORS[m.state.deepest].name]
		if not Model.validate(m.state):
			return "the converted save cannot be saved again"
	return ""


# The second version had no wheel: what the girls wore is kept, as won.
func test_a_save_of_the_second_version_still_loads() -> String:
	var path := "user://test-nuit-v2.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"version":2,"tokens":12,"deepest":5,"difficulty":2,"girls":{"marie":{"trust":30,"outfit":"Noël"},"fexa":{"trust":64,"outfit":"Bikini"}},"seen":["scene_x"]}')
	f.close()
	var m := _model()
	var error: String = m.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if error != "" or m.state.tokens != 12 or m.state.deepest != 5 or m.state.difficulty != 2 or m.state.seen != ["scene_x"]:
		return "something was lost on the way: %s %s" % [error, m.state]
	if m.state.girls.marie.outfit != "Noël" or m.state.clothes != {"marie": ["Noël"]} or m.state.girls.fexa.outfit != "Bikini":
		return "they should keep what they wore: %s" % m.state
	return "" if Model.validate(m.state) else "the converted save cannot be saved again"


# The wheel: twelve prizes that nobody has yet, each of them won in the end, nothing twice, the price paid each time.
func test_everything_can_be_won_at_the_wheel() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var m := _model()
	if not m.spin(rng).is_empty():
		return "no spin without jetons"
	m.state.girls["fexa"] = {"trust": 10, "outfit": "", "colour": ""}
	m.fill_wheel(rng)
	var total := 0
	for key: String in Model.GIRLS:
		total += Model.Wardrobe.count(key)
	var hits := {}
	var spins := 0
	while spins < 4000:
		m.state.tokens = 1000
		var trust: int = m.trust("fexa")
		var wheel: Array = m.state.wheel.duplicate(true)
		var got: Dictionary = m.spin(rng)
		spins += 1
		hits[got.index] = hits.get(got.index, 0) + 1
		var prize: Dictionary = got.prize
		if prize != wheel[got.index]:
			return "it gives something else than what it shows"
		var paid: int = 1000 - m.state.tokens
		var due: int = {"tokens": Model.SPIN_COST - int(prize.get("n", 0)), "again": 0}.get(prize.kind, Model.SPIN_COST)
		if paid != due:
			return "%s: %d jetons paid, not %d" % [Model.prize_name(prize), paid, due]
		if prize.kind == "gift" and m.trust("fexa") != mini(trust + Model.ROUND_TRUST, Model.MAX_TRUST):
			return "a round should please everyone"
		for i in m.state.wheel.size():
			for k in i:
				if m.state.wheel[i].has("girl") and m.state.wheel[i] == m.state.wheel[k]:
					return "the same prize is there twice"
		if not Model.validate(m.state):
			return "the save is not good any more after %s" % Model.prize_name(prize)
		var won := 0
		for key: String in Model.GIRLS:
			won += m.won_count(key)
		if won == total and hits.size() == 12 and hits.values().all(func(n): return n > 10):
			break
	for key: String in Model.GIRLS:
		if m.won_count(key) != Model.Wardrobe.count(key):
			return "%s never got everything (%d of %d)" % [key, m.won_count(key), Model.Wardrobe.count(key)]
	if m.state.wheel.any(func(p): return p.has("girl")):
		return "with everything won, only jetons should be left"
	return "" if spins < 400 else "it takes %d spins to win everything" % spins


# An outfit of the wheel must be won first; the others and the usual one are there from the start.
func test_an_outfit_of_the_wheel_must_be_won() -> String:
	var m := _model()
	m.state.girls["marie"] = {"trust": 10, "outfit": "", "colour": ""}
	var labels := ["Habillée", "Vache", "Noël"]
	m.set_outfit("marie", "Noël")
	m.set_colour("marie", "Dorée")
	if m.state.girls.marie.outfit != "" or m.state.girls.marie.colour != "" or m.wardrobe("marie", labels) != ["Habillée", "Vache"]:
		return "not won yet: %s" % m.state.girls.marie
	m.state.clothes.marie = ["Noël"]
	m.state.colours.marie = ["Dorée"]
	m.set_outfit("marie", "Noël")
	m.set_colour("marie", "Dorée")
	if m.state.girls.marie.outfit != "Noël" or m.state.girls.marie.colour != "Dorée" or m.wardrobe("marie", labels) != labels or m.colours("marie") != ["", "Dorée"]:
		return "won, she should wear it"
	m.set_colour("marie", "")
	return "" if m.state.girls.marie.colour == "" else "her own colour is always there"


func test_difficulties_get_harder_and_pay_more() -> String:
	var worse := {"hunters": 1, "speed": 1, "sight": 1, "hear": 1, "drain": 1, "jetons": 1, "calm": -1, "door": 1, "tired": -1, "vents": -1, "stun": -1}
	for i in range(1, Model.DIFFICULTIES.size()):
		for key: String in worse:
			if (Model.DIFFICULTIES[i][key] - Model.DIFFICULTIES[i - 1][key]) * worse[key] < 0:
				return "%s: %s is easier than %s" % [key, Model.DIFFICULTIES[i].name, Model.DIFFICULTIES[i - 1].name]
	for f in Model.FLOORS.size():
		if Model.hunters_on(f, 0) < 1 or Model.hunters_on(f, 1) != Model.FLOORS[f].hunters:
			return "wrong number of hunters on %s" % Model.FLOORS[f].name
	var m := _model()
	m.set_difficulty(3)
	m.end_night(0, "fexa", 10, false, true)
	if m.state.tokens != 25:
		return "ten tokens of -1 in Hardcore should give 25 jetons, not %d" % m.state.tokens
	m.set_difficulty(99)
	return "" if Model.validate(m.state) else "a difficulty out of range got in"


func test_rooms_are_maps_and_never_the_hub() -> String:
	var catalog: Node = Engine.get_main_loop().root.get_node("Catalog")
	for id in Model.ROOMS:
		if catalog.get_entry(id).get("kind") != "map":
			return "room %s is not a catalog map" % id
	return "" if not Model.ROOMS.has("map_fnop_salon") else "the hub (Salon) must not be a scene room"
