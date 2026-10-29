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
			return "a girl without a model in that basement was picked"
	for key in ["bonfie", "chiku", "fexa", "frenni", "marie"]:
		m.state.girls[key] = {"trust": 10, "outfit": ""}
	for i in 20:
		if m.lost_girl("fapnaf", rng) != "goldie":
			return "Goldie is the only one missing from FAPNAF"
	return ""


func test_gift_costs_tokens() -> String:
	var m := _model()
	m.state.girls["marie"] = {"trust": 10, "outfit": ""}
	if not m.gift("marie").contains("jetons") or m.trust("marie") != 10:
		return "no gift without tokens"
	m.state.tokens = 7
	m.gift("marie")
	return "" if m.state.tokens == 2 and m.trust("marie") == 10 + Model.GIFT_TRUST else "gift: -5 tokens, +trust"


func test_save_round_trip_and_rejects_bad_files() -> String:
	var path := "user://test-nuit.json"
	var m := _model()
	m.state.tokens = 42
	m.state.girls["goldie"] = {"trust": 55, "outfit": "Robe"}
	if m.save_file(path) != "":
		return "save failed"
	var back := _model()
	if back.load_file(path) != "" or back.state.tokens != 42 or back.trust("goldie") != 55 or not back.state.tokens is int:
		return "reload lost data: %s" % back.state
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"version":1,"tokens":-3,"deepest":0,"girls":{},"seen":[]}')
	f.close()
	var bad := _model()
	var error: String = bad.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if error == "" or bad.state.tokens != 0:
		return "a broken save must be refused"
	return "" if not Model.validate({"version": 1, "tokens": 0, "deepest": 0, "girls": {"inconnue": {"trust": 1, "outfit": ""}}, "seen": []}) \
		else "unknown girl must be refused"


func test_rooms_are_maps_and_never_the_hub() -> String:
	var catalog: Node = Engine.get_main_loop().root.get_node("Catalog")
	for id in Model.ROOMS:
		if catalog.get_entry(id).get("kind") != "map":
			return "room %s is not a catalog map" % id
	return "" if not Model.ROOMS.has("map_fnop_salon") else "the hub (Salon) must not be a scene room"
