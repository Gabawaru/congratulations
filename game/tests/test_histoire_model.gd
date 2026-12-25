extends RefCounted
# The rules of the story, its missions and its inhabitants: no scene here, but every name they use must exist.

const Model := preload("res://scripts/histoire/story_model.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Scenes := preload("res://scripts/histoire/scenes.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Gigs := preload("res://scripts/histoire/gigs.gd")
const Goods := preload("res://scripts/histoire/goods.gd")
const Wear := preload("res://scripts/histoire/wear.gd")
const CastList := preload("res://addons/nuit_bake/cast_list.gd")
const Faces := preload("res://addons/nuit_bake/town_faces.gd")
const Car := preload("res://scripts/histoire/car.gd")
const Cutscene := preload("res://scripts/histoire/cutscene.gd")
const DOS := ["cine", "go", "car", "talk", "bluff", "job", "lose", "race", "pick", "play", "still", "sneak", "stun", "office", "wait", "under", "meet", "fare", "game", "count", "guard", "tail", "catch", "bring", "rob", "spray", "fire", "shoot", "ask", "rally", "seek"]

static var _data := {}
static var _drawn := []


static func _town() -> Dictionary:
	if _data.is_empty():
		var town: Node = load("res://assets/baked/pc/ville.scn").instantiate()
		_data = town.data
		town.free()
		Roads.setup(_data)
	Places.setup(_data.spots, _data.homes)
	return _data


func test_calendar_and_money() -> String:
	var m := Model.new()
	if Model.clock(m.state.minute) != "8 h 04" or m.state.day != 1:
		return "the story begins at %s" % Model.clock(m.state.minute)
	if m.advance(60.0) or not m.advance(1440.0) or m.state.day != 2:
		return "the days do not follow"
	m.state.minute = 1380.0
	if absf(m.until(3.0) - 240.0) > 0.01 or m.free_hours():
		return "from 23:00 to 3:00: %.1f minutes" % m.until(3.0)
	m.state.minute = 180.0
	if not m.free_hours() or m.has_brigade():
		return "at 3:00 the girls are free and the Brigade sleeps"
	if m.pay(41) or not m.pay(40) or m.state.money != 0:
		return "40 € pay 40 €, not 41"
	return ""


func test_love_takes_words() -> String:
	var m := Model.new()
	m.state.money = 5000
	for day in 40:
		m.state.day = day + 1
		var t := m.topic("A", "chiku")
		if t.size() < 3 or t[2].size() < 2:
			return "no subject on day %d" % day
		if m.answer("A", "chiku", 0) == "" or m.answer("A", "chiku", 0) != "":
			return "one talk a day"
		m.give("A", "chiku", "bouquet" if Folk.GIFTS.has("bouquet") else Folk.GIFTS.keys()[0])
	m.like("A", "chiku", 500)
	if m.points("A", "chiku") != Folk.LOVE - 1:
		return "%d points without a word" % m.points("A", "chiku")
	if m.propose("A", "chiku") or not m.say_word("A", "chiku"):
		return "the word comes first"
	m.like("A", "chiku", 500)
	if not m.propose("A", "chiku") or m.can_propose("A", "chiku") or m.partner("A") != "chiku":
		return "then the ring"
	m.love("A", "bonfie").word = true
	m.love("A", "bonfie").points = 90
	if m.can_propose("A", "bonfie"):
		return "two rings"
	if not m.marry("A", "chiku") or m.points("A", "chiku") != 100 or m.at_home() != ["chiku"] or m.level_name("A", "chiku") != "Mariée":
		return "then the wedding"
	m.break_up("A", "chiku")
	return "" if m.partner("A") == "" and m.points("A", "chiku") <= 40 else "a break-up is a break-up"


func test_dates_have_hours_and_a_price() -> String:
	var m := Model.new()
	m.like("A", "fexa", 20)
	for where: String in Folk.DATES:
		var d: Dictionary = Folk.DATES[where]
		m.state.money = 0
		m.state.minute = fmod(d.hours[0] + 0.5, 24.0) * 60.0
		if d.price > 0 and m.no_date("A", "fexa", where) == "":
			return "%s is free" % where
		m.state.money = 500
		if m.no_date("A", "fexa", where) != "":
			return "%s: %s" % [where, m.no_date("A", "fexa", where)]
		m.went_out("A", "fexa", where)
		if m.no_date("A", "fexa", where) == "":
			return "%s twice the same day" % where
		m.state.day += 1
	return ""


# One after the other, every mission can be begun and the last one is the finale; those beside the story are not
# needed for it, and can all be done as well.
func test_the_missions_lead_to_the_end() -> String:
	var m := Model.new()
	m.player("A")
	var why := _play_all(m, func(o: Dictionary) -> bool: return not o.get("side", false))
	var story := Missions.LIST.filter(func(o: Dictionary) -> bool: return not o.get("side", false)).size()
	if why != "" or m.state.done.size() != story or m.state.done[-1] != "finale" or not m.finished() or m.state.brigade:
		return "%d missions of %d %s" % [m.state.done.size(), story, why]
	if Missions.count(m.state.done) != "%d missions sur %d" % [story, story]:
		return "it says: %s" % Missions.count(m.state.done)
	if m.player("A").arms != ["impulsion"] or m.points("A", "chiku") <= 40:
		return "the missions gave nothing"
	Missions.winter = false
	if m.open_missions().any(func(o: Dictionary) -> bool: return o.id == "noel"):
		return "Christmas in summer"
	Missions.winter = true
	why = _play_all(m, func(_o: Dictionary) -> bool: return true)
	Missions.winter = false
	if why != "" or m.state.done.size() != Missions.LIST.size():
		return "%d missions of %d in all %s" % [m.state.done.size(), Missions.LIST.size(), why]
	if m.state.human.size() != 7 or not m.change_skin("chiku", false) or m.state.human.size() != 6:
		return "nobody became human: %s" % str(m.state.human)
	var k := m.give_car("traineau")
	if m.give_car("traineau") != k or Model.normalise(m.state.duplicate(true)).cars.size() != m.state.cars.size():
		return "the sleigh is lost or comes twice"
	return "" if Folk.at_hour("padoru", 12.0, m.state.done)[0] != "" and Folk.at_hour("padoru", 12.0)[0] == "" else "Padoru has no other life"


static func _play_all(m: Model, wanted: Callable) -> String:
	var turns := 0
	while true:
		var open := m.open_missions().filter(wanted)
		if open.is_empty():
			return ""
		var one: Dictionary = open[turns % open.size()]
		m.start(one.id)
		for k in one.steps.size():
			if m.step().get("do", "") == "" or m.next_step() != (k == one.steps.size() - 1):
				return "%s, step %d" % [one.id, k]
		turns += 1
	return ""


# Places, people, outfits, questions and scenes named by the missions all exist.
func test_every_name_of_the_story_exists() -> String:
	_town()
	var bad := PackedStringArray()
	var wants_spot := func(name: String, from: String): if not Places.has(name) or Places.at(name) == Vector3.INF: bad.append("%s: no spot %s" % [from, name])
	var wants_who := func(who: String, from: String): if not Folk.WHO.has(who): bad.append("%s: nobody called %s" % [from, who])
	var things: Node = load("res://assets/baked/pc/ville_objets.scn").instantiate()
	var wants_thing := func(thing: String, from: String): if not things.has_node(NodePath(thing)) and not thing.begins_with("tete:"): bad.append("%s: no thing %s" % [from, thing])
	var sounds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://catalog/sounds.json"))
	for m: Dictionary in Missions.LIST:
		wants_who.call(m.who, m.id)
		for s: Dictionary in m.steps:
			if not s.do in DOS:
				bad.append("%s: %s" % [m.id, s.do])
			for key: String in ["to", "at", "give"]:
				if s.has(key):
					wants_spot.call(s[key], m.id)
			for name: String in s.get("points", []) + s.get("spots", []):
				wants_spot.call(name, m.id)
			for d: Array in s.get("decor", []):
				wants_spot.call(d[1], m.id)
				wants_thing.call(d[0], m.id)
			for thing: String in s.get("things", []) + ([s.thing] if s.has("thing") and s.thing != "photo" else []) + ([s.leave] if s.has("leave") else []):
				wants_thing.call(thing, m.id)
			for w: Array in s.get("words", []):
				wants_who.call(w[0], m.id)
			for key: String in ["words", "things"]:
				if s.has(key) and s[key].size() != (s.get("points", []) + s.get("spots", [])).size():
					bad.append("%s: %d %s for %s" % [m.id, s[key].size(), key, s.do])
			for who: String in s.get("cast", {}):
				wants_who.call(who, m.id)
				if s.cast[who] != "":
					wants_spot.call(s.cast[who], m.id)
			for key: String in ["id", "scene"]:
				if s.has(key) and not Scenes.ALL.has(s[key]):
					bad.append("%s: no scene %s" % [m.id, s[key]])
			if s.has("set") and not Missions.BLUFFS.has(s.set):
				bad.append("%s: no questions %s" % [m.id, s.set])
			if s.do != "cine" and s.do != "under" and s.do != "bluff" and not s.has("text"):
				bad.append("%s: a step without words" % m.id)
	for id: String in Scenes.ALL:
		var scene: Dictionary = Scenes.ALL[id]
		for who: String in scene.get("cast", {}):
			wants_who.call(who, id)
			wants_spot.call(scene.cast[who][0], id)
		for who: String in scene.get("wear", {}):
			if not Wear.OUTFITS.has(scene.wear[who]):
				bad.append("%s: no outfit %s" % [id, scene.wear[who]])
		for t: Array in scene.get("things", []):
			wants_thing.call(t[0], id)
			wants_spot.call(t[1], id)
		for l: Array in scene.lines:
			var opts: Dictionary = l[2] if l.size() > 2 else {}
			if opts.has("from"):
				wants_spot.call(opts.from, id)
				wants_spot.call(opts.see, id)
			for who: String in opts.get("stage", {}):
				wants_who.call(who, id)
				wants_spot.call(opts.stage[who][0], id)
			if opts.has("fx") and opts.fx != "siren_far" and not sounds.has(opts.fx):
				bad.append("%s: no sound %s" % [id, opts.fx])
		bad.append_array(_too_near(id, scene))
		for key: String in ["at", "me", "to"]:
			if scene.has(key) and typeof(scene[key]) == TYPE_STRING and scene[key] != "":
				wants_spot.call(scene[key], id)
	for who: String in Folk.WHO:
		if Folk.WHO[who].has("id") and not CastList.all().has(Folk.WHO[who].id):
			bad.append("%s: no body %s" % [who, Folk.WHO[who].id])
		for d: Array in Folk.WHO[who].get("day", []) + (Folk.WHO[who].later[1] if Folk.WHO[who].has("later") else []):
			if d[1] != "":
				wants_spot.call(d[1], who)
		if Folk.WHO[who].has("later") and Missions.get_mission(Folk.WHO[who].later[0]).is_empty():
			bad.append("%s: another life after %s" % [who, Folk.WHO[who].later[0]])
	things.free()
	return "\n".join(bad.slice(0, 12))


# Nobody stands on somebody else's feet in a scene.
static func _too_near(id: String, scene: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var at := {}
	for who: String in scene.get("cast", {}):
		at[who] = Places.at(scene.cast[who][0])
	if scene.get("me", scene.get("at", "")) != "":
		at["the player"] = Places.at(scene.get("me", scene.get("at", "")))
	var all := at.keys()
	for a in all.size():
		for b in range(a + 1, all.size()):
			if at[all[a]].distance_to(at[all[b]]) < 0.9:
				out.append("%s: %s and %s are %.2f m apart" % [id, all[a], all[b], at[all[a]].distance_to(at[all[b]])])
	return out


# When the camera has a place of its own, whoever speaks is in front of it, and not so near that they are left out.
func test_the_one_who_speaks_is_in_the_picture() -> String:
	_town()
	var bad := PackedStringArray()
	for id: String in Scenes.ALL:
		var scene: Dictionary = Scenes.ALL[id]
		var stands := {}
		for who: String in scene.get("cast", {}):
			stands[who] = scene.cast[who][0]
		for l: Array in scene.lines:
			var opts: Dictionary = l[2] if l.size() > 2 else {}
			for who: String in opts.get("stage", {}):
				stands[who] = opts.stage[who][0]
			if not opts.has("from") or opts.has("off") or typeof(l[1]) != TYPE_STRING or not stands.has(l[0]):
				continue
			var eye := Places.at(opts.from) * Vector3(1, 0, 1)
			var ahead := Places.at(opts.see) * Vector3(1, 0, 1) - eye
			var there := Places.at(stands[l[0]]) * Vector3(1, 0, 1) - eye
			if there.length() < Cutscene.TOO_NEAR:
				bad.append("%s: %s is %.1f m from the lens: %s" % [id, l[0], there.length(), l[1]])
			elif rad_to_deg(ahead.angle_to(there)) > 38.0:
				bad.append("%s: %s is %.0f degrees aside: %s" % [id, l[0], rad_to_deg(ahead.angle_to(there)), l[1]])
	return "\n".join(bad)


# Every kind of contract, for beginners and for legends: what it names exists, it has words, and it pays more and more.
func test_every_contract_can_be_written() -> String:
	_town()
	for key: String in Gigs.ALL:
		var last := 0
		for rank: int in [0, 3, 9, 40]:
			for seed_of in 6:
				var g := Gigs.make(Gigs.offer(key, seed_of * 17 + rank, rank))
				if g.title == "" or g.text == "" or g.steps.is_empty() or g.who < 0 or not Gigs.COSTS.has(g.cost):
					return "%s: %s" % [key, g]
				var wrong := _check_steps(g.steps)
				if wrong != "":
					return "%s (rank %d): %s" % [key, rank, wrong]
			var pays := Gigs.pay(key, rank)
			if rank > 0 and pays <= last and not key in ["dette", "coup"]:  # one pays with being left alone, the other with what is taken
				return "%s pays %d € at rank %d" % [key, pays, rank]
			last = pays
	for seed_of in 96:  # every story, told every way
		for part in 4:
			var g := Gigs.make({"id": "x", "key": "dossier", "seed": seed_of, "rank": seed_of / 4, "side": "ville", "part": part})
			var wrong := _check_steps(g.steps)
			if wrong != "" or g.scenes.d.lines.size() < 2 or "{" in str(g.scenes) .replace("{ ", "").replace("{\"", "").replace("{}", ""):
				return "dossier %d.%d: %s %s" % [seed_of, part, wrong, g.scenes]
	return ""


func _check_steps(steps: Array) -> String:
	for s: Dictionary in steps:
		if not s.do in DOS:
			return "nobody plays %s" % s.do
		if s.do != "cine" and not s.has("text"):
			return "%s without words" % s.do
		var names := []
		for d: Array in s.get("decor", []):
			if not Places.has(d[1]):
				return "no spot %s" % d[1]
		for key: String in ["to", "at", "from"]:
			if s.has(key):
				names.append(s[key])
		for name: String in names + s.get("points", []) + s.get("spots", []) + s.get("people", {}).values():
			if not Places.has(name) or Places.at(name) == Vector3.INF:
				return "no spot %s" % name
			var p := Places.at(name)
			if Places.land(name) == "ville" and p.y < 5.0 and not name in ["pound_cage", "pound_gate", "crate", "pizza_table3", "bridge", "peche2"]:
				var free := Roads.near_free(Roads.flat(p), 8)
				if free == Roads.NONE or (Vector2(free) + Vector2(0.5, 0.5)).distance_to(Roads.flat(p)) > 2.4:
					return "nobody can stand near %s" % name
	return ""


func test_a_promise_is_a_promise() -> String:
	var m := Model.new()
	var board := m.offers(true)
	if board.size() != 7 or board.filter(func(o: Dictionary) -> bool: return o.side == "rue").size() < 3:
		return "%d offers" % board.size()
	if m.accept(board[0]) != "" or m.accept(board[0]) == "" or m.offers(true).size() != 6:
		return "taken twice"
	if not m.begin_gig(board[0].id) or m.open_missions() != [] or m.step().is_empty():
		return "it does not begin"
	var g := m.mission()
	var money: int = m.state.money
	for k in g.steps.size():
		if m.next_step() != (k == g.steps.size() - 1):
			return "step %d" % k
	if m.state.money != money + g.pay or m.state.rep[g.side] != 4 or m.state.gigs.size() != 0 or m.state.xp < g.xp:
		return "it was not paid: %s" % m.state
	# and one that is not kept
	m.state.rep.ville = 50
	m.accept(m.offers(true)[0])
	m.advance(1300.0)
	m.advance(1300.0)
	var lost := m.late()
	if lost.size() != 1 or m.state.gigs.size() != 0 or lost[0][2] == "":
		return "forgotten without a word: %s" % [lost]
	return ""


func test_what_it_costs() -> String:
	var m := Model.new()
	m.state.money = 1000
	m.state.rep.ville = 30
	var g := {"side": "ville", "who": 12}
	for cost: String in Gigs.COSTS:
		if m.punish(cost, g) == "":
			return cost
	if m.state.money >= 1000 or m.state.rep.ville >= 30 or m.folk(12).mood >= 0 or not m.state.cars[0].seized or m.state.shut != m.state.day:
		return str(m.state)
	for k in 30:
		m.punish("fine", g)
		m.punish("rep", g)
		m.punish("car", g)
	return "" if m.state.money >= 0 and m.state.rep.ville >= 0 else "below zero"


func test_there_is_no_last_level() -> String:
	var before := -1
	for level in [1, 2, 5, 10, 50, 200, 1000]:
		var xp := Model.xp_for(level)
		if Model.level_at(xp) != level or Model.level_at(xp - 1) != level - 1 or xp <= before:
			return "level %d at %d" % [level, xp]
		before = xp
	var m := Model.new()
	m.state.rep.rue = 5000
	m.state.money = 1 << 40
	for o: Dictionary in m.offers(false):
		if Gigs.make(o).pay <= 0:
			return "nothing for a legend"
	var last := 0
	for k in 30:
		var gives := m.shop_gives("glace", k + 1)
		if gives <= last or not m.buy_shop("glace"):
			return "the ice cream shop stops at %d" % k
		last = gives
	return ""


func test_challenges_and_trophies() -> String:
	var m := Model.new()
	var three := Gigs.challenges(1, 0)
	var money: int = m.state.money
	if not m.count(three[0].stat, three[0].need - 1).filter(func(w: Array) -> bool: return w[1] > 0).is_empty():
		return "too soon"
	var won := m.count(three[0].stat, 1).filter(func(w: Array) -> bool: return w[1] > 0)
	if won.size() != 1 or m.state.money != money + three[0].pay or not m.count(three[0].stat, 50).filter(func(w: Array) -> bool: return w[1] > 0).is_empty():
		return "won %s" % [won]
	m.morning()
	if m.state.today != {} or m.state.won != [] or m.state.stats[three[0].stat] != three[0].need + 50:
		return "the morning"
	for d in 60:
		var c := Gigs.challenges(d, d)
		if c.size() != 3 or c[0].stat == c[1].stat or c[1].stat == c[2].stat:
			return "day %d: %s" % [d, c]
	return "" if not Goods.TROPHIES.map(func(t: Array) -> String: return t[0]).any(func(id: String) -> bool: return Goods.TROPHIES.filter(func(t: Array) -> bool: return t[0] == id).size() > 1) else "two trophies with the same name"


func test_business_and_loot() -> String:
	var m := Model.new()
	m.state.money = 100000
	if not m.buy_shop("arcade") or m.morning()[0] <= 0 or not m.buy_share("mime", 3) or m.buy_share("mime", -4) or not m.buy_share("mime", -3):
		return "business"
	for id: String in Goods.SHARES:
		var least := 1 << 30
		var most := 0
		for d in 100:
			least = mini(least, Goods.share(id, d))
			most = maxi(most, Goods.share(id, d))
		if most <= least:
			return "%s never moves" % id
	for house: String in ["c1", "c2", "c3", "c4"]:
		for thing: String in Goods.loot(house, 3, 12):
			if not Goods.LOOT.has(thing):
				return "%s: %s" % [house, thing]
	m.state.stash = ["lingot", "montre"]
	var money: int = m.state.money
	var sum := m.sell_stash()
	return "" if sum > 150 and m.state.money == money + sum and m.state.stash.is_empty() and m.buy_tool("sac") and m.bag_size() == 10 else "the fence"


func test_a_save_survives() -> String:
	var m := Model.new()
	m.like("A", "marie", 30)
	m.accept(m.offers(false)[0])
	m.begin_gig(m.state.gigs[0].id)
	m.remember(44, "vole", -20)
	m.state.shops["glace"] = 2
	m.state.human = ["chiku"]
	var path := "user://histoire-essai.json"
	if m.save_file(path) != "":
		return "not written"
	var n := Model.new()
	if n.load_file(path) != "":
		return "not read"
	if n.points("A", "marie") != 30 or n.state.gig != m.state.gig or n.mission().title != m.mission().title or n.folk(44).mood != -20 or n.state.shops.glace != 2 or n.state.human != ["chiku"]:
		return str(n.state)
	for bad: String in ["", "[]", "{\"format\":1,\"gigs\":[3,{\"key\":\"rien\"}],\"folks\":{\"9999\":{},\"x\":1},\"bag\":[\"cactus\"],\"shares\":{\"mime\":\"a\"},\"mission\":\"nulle\",\"step\":99,\"rep\":{\"rue\":-4}}", "{\"format\":7}"]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		var o := Model.new()
		o.load_file(path)
		if o.state.gigs != [] or o.state.folks != {} or o.state.bag != [] or o.state.step != 0 or o.state.rep.rue != 0:
			return "%s gave %s" % [bad, o.state]
	DirAccess.remove_absolute(path)
	return ""


func test_the_newspaper() -> String:
	var m := Model.new()
	m.deed("splash")
	m.deed("chase")
	var paper := m.print_paper()
	if paper.title != Folk.NEWS.chase[0] or m.state.deeds != [] or paper.ads.size() != 2 or paper.horoscope == "":
		return str(paper)
	for what: String in Model.NEWS_ORDER:
		if not Folk.NEWS.has(what):
			return "no news about %s" % what
	return ""


# --- what the town is drawn with ---

# The town as make_town.gd draws it today, not as it was last saved: [its faces, the cars that stand in it].
static func _sources() -> Array:
	if _drawn.is_empty():
		var maker: RefCounted = load("res://addons/nuit_bake/make_town.gd").new()
		maker.make()
		_drawn = [maker.g, maker.parked]
		maker.more = null  # each holds the other
	return _drawn


# The light is computed on the side a face is seen from when its corners go round counterclockwise: the leaves drawn the
# other way were black in full daylight.
func test_every_face_is_lit_on_its_right_side() -> String:
	var g: Faces = _sources()[0]
	var wrong := 0
	for q: int in g.kind.size():
		var a := q * 4
		var way: Vector3 = (g.pos[a + 2] - g.pos[a]).cross(g.pos[a + 3] - g.pos[a + 1])
		var n: Vector3 = g.nor[a] + g.nor[a + 1] + g.nor[a + 2] + g.nor[a + 3]
		if way.normalized().dot(n.normalized()) < (0.3 if g.kind[q] == Faces.CUT else -0.05):  # leaves: not edgeways either
			wrong += 1
	return "" if wrong == 0 else "%d faces of %d are lit from behind" % [wrong, g.kind.size()]


# What something covers of the ground: its middle, which way it is, half its length and half its width.
static func _covered(at: Vector2, way: Vector2, long: float, wide: float) -> PackedVector2Array:
	var a := way * long
	var b := way.orthogonal() * wide
	return [at - a - b, at + a - b, at + a + b, at - a + b]


# A car left in a street stands along it, its nose the way one drives there. It leaves the lanes free and goes through
# nothing: neither a lamp, nor a palm tree, nor another car.
func test_cars_are_well_parked() -> String:
	var lanes: Array[PackedVector2Array] = []
	for j in Roads.junctions():
		for d in Roads.ways(j):
			lanes.append(Roads.lane(j, d))
	var g: Faces = _sources()[0]
	var others: Array[PackedVector2Array] = []
	var out := ""
	for p: Array in _sources()[1]:
		var how: Dictionary = Car.KINDS[p[2]]
		var at := Roads.flat(p[0])
		var nose := Vector2.UP.rotated(-deg_to_rad(p[1]))
		var here := _covered(at, nose, how.long, how.wide)
		var wrong := []
		for lane in lanes:
			var way := lane[0].direction_to(lane[1])
			if not Geometry2D.intersect_polygons(here, _covered((lane[0] + lane[1]) / 2.0, way, lane[0].distance_to(lane[1]) / 2.0, 1.05)).is_empty():
				wrong.append("in a lane")
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, lane[0], lane[1])) < 3.0 and nose.dot(way) < 0.9:
				wrong.append("not along the street")
		for box in g.blocks:
			if box.end.y > p[0].y + 0.2 and box.position.y < p[0].y + 1.2 and not Geometry2D.intersect_polygons(here, _covered(Roads.flat(box.get_center()), Vector2.RIGHT, box.size.x / 2.0, box.size.z / 2.0)).is_empty():
				wrong.append("through what stands at %s" % Roads.flat(box.get_center()))
		if others.any(func(o: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(here, o).is_empty()):
			wrong.append("in another car")
		others.append(here)
		if not wrong.is_empty():
			out += "\n  %s at %s: %s" % [p[2], at, ", ".join(wrong)]
	return out


# --- the inhabitants ---

func test_320_different_people() -> String:
	var names := {}
	var bodies: Array = CastList.all().keys()
	for k in Citizens.MANY:
		var c := Citizens.one(k)
		if names.has(c.name):
			return "two people are called %s" % c.name
		names[c.name] = k
		if not c.body in bodies or c.friend == k or c.rival == k or c.secret == "" or c.friend < 0 or c.friend >= Citizens.MANY:
			return "%d: %s" % [k, c]
		if Citizens.title(k) == "":
			return "%s does nothing" % c.name
	return "" if names.size() == 320 else "%d people" % names.size()


# All of them have somewhere to be at every hour, and can walk there.
func test_everyone_has_a_day() -> String:
	_town()
	var walks := 0
	for k in Citizens.MANY:
		for day in [1, 2]:
			var plan := Citizens.plan(k, day)
			if plan.size() < 2:
				return "%s has nothing to do" % Citizens.one(k).name
			var last := -1.0
			for p: Array in plan:
				if p[0] <= last:
					return "%s: %s" % [Citizens.one(k).name, plan]
				last = p[0]
				if p[1] != "home" and not Places.has(p[1]):
					return "%s goes to %s" % [Citizens.one(k).name, p[1]]
		for h in 24:
			var n := Citizens.now(k, 3, h + 0.5)
			if n.to == "" or n.do == "":
				return "%s at %d: %s" % [Citizens.one(k).name, h, n]
		if k % 8 == 0:
			var doors: Array = _data.homes
			var home: Vector3 = doors[Citizens.one(k).home % doors.size()][0]
			for p: Array in Citizens.plan(k, 1):
				if p[1] != "home":
					var way := Roads.stroll(Roads.flat(home), Roads.flat(Places.at(p[1])))
					walks += 1
					if way.size() < 2:
						return "%s cannot walk from home to %s" % [Citizens.one(k).name, p[1]]
	return "" if walks > 60 else "%d walks" % walks


func test_they_say_what_they_remember() -> String:
	for k in Citizens.MANY:
		for turn in 6:
			for folk: Dictionary in [{"mood": 0, "did": [], "turn": 0}, {"mood": 80, "did": ["aide"], "turn": 3}, {"mood": -80, "did": ["vole", "renverse"], "turn": 2}]:
				var l := Citizens.line(k, folk, turn, turn % 2 == 0)
				if l == "" or "{" in l or "%" in l and not "% " in l:
					return "%d: %s" % [k, l]
	return ""
