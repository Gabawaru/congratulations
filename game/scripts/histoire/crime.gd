extends Node3D
# The burglaries, in the four places made for them (make_town_more.gd): a lock to pick in the street, then somebody's home
# at night, with what it holds, those who sleep there, those who go round, the cameras, the glass cases and the safe. When
# someone sees you, the Brigade is there within a minute. Then out again, by the door, with whatever the bag holds.
# A burglary is always a step of a contract ("rob", quest.gd); the plan board of the hideout writes contracts of its own.
# The host decides and tells everyone `now`; every machine draws it.

const Car := preload("res://scripts/histoire/car.gd")
const Gigs := preload("res://scripts/histoire/gigs.gd")
const Goods := preload("res://scripts/histoire/goods.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Sound := preload("res://scripts/sound.gd")

const FROM := 100000  # the tokens of its mini-games, up to those of jobs.gd
const TO := 200000
const RANKS := {"c1": 0, "c2": 1, "c3": 2, "c4": 4}
const LOCK := {"c1": 1, "c2": 3, "c3": 5, "c4": 7}
const SAFE := {"c2": 180, "c3": 320, "c4": 900}  # what it holds
const STARS := {"c1": 1, "c2": 2, "c3": 3, "c4": 4}  # for those who leave with the alarm on
const SECONDS := {"c1": 60.0, "c2": 60.0, "c3": 55.0, "c4": 75.0}
const CASES := 8  # at the jeweller's, the first eight are under glass
const COMES_IN := {"c1": "Ça sent le chien et la lessive. Il n'y a pas de chien.", "c2": "Trois salons. Dans le deuxième, quelqu'un ronfle en do.", "c3": "Tout brille. Toi aussi, un peu, dans la vitrine.", "c4": "La banque, la nuit. Même le silence prend des intérêts."}
# By voice (units.gd): the four who may live there, and the guards.
const WHO_IS_IT := {"manteaux": ["Chéri, c'est toi ? Je n'ai pas de chéri."], "rue_m3": ["Je suis armé ! D'un oreiller !"], "inspectrice": ["Il y a quelqu'un ?"], "chapeau": ["C'est encore le frigo ?"]}
const SHOUTS := {"manteaux": ["Au voleur ! Poliment, mais au voleur !"], "rue_m3": ["Reposez ce vase, il est faux !"], "inspectrice": ["Je vous vois. Je vous vois très bien."], "chapeau": ["HÉ ! C'est chez quelqu'un, ici !"],
	"agent": ["HÉ ! C'est chez quelqu'un, ici !", "Je vous vois. Je vous vois très bien.", "Au voleur ! Poliment, mais au voleur !"]}
const HEARD := {"manteaux": ["C'était quoi, ça ?"], "rue_m3": ["Encore les canalisations."], "inspectrice": ["Je vais voir. Je n'ai pas envie, mais je vais voir."], "chapeau": ["J'ai entendu un bruit. Un bruit d'humain."],
	"agent": ["C'était quoi, ça ?", "Encore les canalisations.", "Je vais voir. Je n'ai pas envie, mais je vais voir."]}

var story: Node3D
var now := {}  # {house, door, hard, need, loot, open, safe, alarm, took, cash, worth, jam}
var _token := FROM
var _ask := {}  # the mini-game under way: {token, what: "lock" or "safe", ...}
var _grace := 0.0  # nobody looks yet
var _send := 0.0
var _nodes := {}
var _beep := 0.0
var _here := false
var _rng := RandomNumberGenerator.new()


func setup(of: Node3D) -> void:
	story = of
	_rng.randomize()


func catch_up(id: int) -> void:
	if not now.is_empty():
		story.tell("crime", [now], id)


func inside() -> bool:
	return not now.is_empty()


# Behind a piece of furniture, and crouched: nobody sees that one.
func tucked(id: int) -> bool:
	if now.is_empty() or not story.peer_low(id):
		return false
	var p: Vector3 = story.peer_pos(id)
	for spot in Places.numbered(now.house + "_cache"):
		if Vector2(p.x - Places.at(spot).x, p.z - Places.at(spot).z).length() < 1.0:
			return true
	return false


# --- before (host) ---

# From the board of the hideout: a contract of its own, paid by what the bag holds.
func plan(house: String, hard: bool, id: int) -> void:
	if not RANKS.has(house) or story.model.rank("rue") < RANKS[house] or story.model.busy():
		return
	var o := Gigs.offer("coup", _rng.randi() % 100000, story.model.rank("rue"))
	o.house = house
	o.hard = hard
	story.quest.take(o, id)


# E at the door: the lock first.
func enter(house: String, seed_of: int, need: int, id: int, hard := false) -> void:
	if inside():
		return
	var level: int = LOCK[house] + (2 if hard else 0) + mini(4, story.model.rank("rue") / 3) - (2 if _has("crochet") else 0)
	_ask = {"token": _new_token(), "what": "lock", "house": house, "seed": seed_of, "need": need, "hard": hard}
	story.tell("game", ["crochetage", clampi(level, 0, 12), _token, "La serrure. Doucement : elle dort aussi."], id)


func _new_token() -> int:
	_token = FROM + (_token + 1 - FROM) % (TO - FROM)
	return _token


func _has(tool: String) -> bool:
	return tool in story.model.state.tools


func _go_in() -> void:
	var house: String = _ask.house
	var door: Vector3 = Places.at(story.quest.run.door)
	var loot := Goods.loot(house, _ask.seed, Places.numbered(house + "_butin").size())
	var safe := int(SAFE.get(house, 0) * (1.5 if _ask.hard else 1.0))
	# never more than three quarters of what the bag can bring back
	var worths: Array = loot.map(func(t: String) -> int: return Goods.LOOT[t][1])
	worths.sort()
	var most := safe
	for k in mini(story.model.bag_size(), worths.size()):
		most += worths[worths.size() - 1 - k]
	now = {"house": house, "door": story.quest.run.door, "hard": _ask.hard, "need": mini(_ask.need, int(most * 0.72)), "loot": loot, "open": [], "safe": 0 if safe > 0 else 1, "holds": safe, "alarm": -1.0, "took": [], "cash": 0, "worth": 0, "jam": false}
	_grace = 5.0
	_people(house)
	var into := Places.at(house + "_entree")
	var k := 0
	for id: int in story.peers:
		if story.peer_pos(id) != Vector3.INF and not story.is_out(id) and story.peer_pos(id).distance_to(door) < 40.0:
			story.tell("warp", [id, into + Vector3((k % 2) * 0.9 - 0.45, 0, 0.2), 1.8, COMES_IN[house], Places.facing(house + "_entree") + PI])
			k += 1
	story.tell("sound", ["door_open"])
	_tell()


# Those who live there, those who watch, and the cameras.
func _people(house: String) -> void:
	var units: Node = story.units
	units.clear("owner")
	units.clear("guard")
	units.watch = false
	var door := Places.at(house + "_entree")
	var way: Array = Places.numbered(house + "_ronde").map(func(s: String) -> Vector3: return Places.at(s))
	var far := 0
	for k in way.size():
		if way[k].distance_to(door) > way[far].distance_to(door):
			far = k
	way = way.slice(far) + way.slice(0, far)
	if Places.has(house + "_lit"):
		var o: Dictionary = units.add("owner", Places.at(house + "_lit"), Places.facing(house + "_lit"), "", way, "down")
		o.asleep = true
	var walkers := 1 if house != "c1" or now.hard or story.model.rank("rue") >= 2 else 0
	if now.hard and house != "c1":
		walkers += 1
	for k in walkers:
		var from := k * way.size() / 2
		var his := way.slice(from) + way.slice(0, from)
		units.add("owner" if house == "c1" else "guard", his[0], 0.0, "", his)
	var tour: Array = Places.numbered(house + "_tour").map(func(s: String) -> Vector3: return Places.at(s))
	if not tour.is_empty():
		units.add("guard", tour[0], 0.0, "", tour)
	for spot in Places.numbered(house + "_camera"):
		units.camera(Places.at(spot), Places.facing(spot))


# --- meanwhile (host) ---

func _in_there() -> Array:
	return story.peers.keys().filter(func(id: int) -> bool: return story.peer_pos(id) != Vector3.INF and not story.is_out(id) and story.land_of(story.peer_pos(id)) == now.house)


func tick(delta: float) -> void:
	if now.is_empty() or story.scene_on():
		return
	if _grace > 0.0:
		_grace -= delta
		if _grace <= 0.0:
			story.units.watch = true
	elif _in_there().is_empty():  # gone some other way
		_drop()
		_over("Le coup est abandonné.")
		return
	_hear(delta)
	if now.alarm >= 0.0:
		now.alarm = maxf(0.0, now.alarm - delta)
		if now.alarm <= 0.0:
			for id: int in _in_there():
				var sum := mini(story.model.state.money, 50 * int(STARS[now.house]))
				story.model.earn(-sum)
				story.fined(id, sum)
			_drop()
			_over("La Brigade a fait le tour par la cuisine. Le butin est resté là-bas.")
			return
	_send -= delta
	if _send <= 0.0:
		_tell()


# Those who sleep hear one walk; those who go round hear one run, and come to look.
func _hear(delta: float) -> void:
	for o: Dictionary in story.units.ones:
		var asleep: bool = o.get("asleep", false)
		if o.camera or o.stun > 0.0 or not asleep and (not o.role in ["guard", "owner"] or o.get("hunts", false) or o.patrol.is_empty()):
			continue
		var loud := 0.0
		var from := Vector3.ZERO
		for id: int in _in_there():
			var v: float = story.peer_speed(id)
			var reach := 0.0 if v < 2.2 else (3.2 if asleep else 0.0) if v < 4.6 else 6.5 if asleep else 8.0
			reach *= 0.5 if _has("chaussures") else 1.0
			var how: float = 1.0 - story.peer_pos(id).distance_to(o.at) / reach if reach > 0.0 else 0.0
			if how > loud:
				loud = how
				from = story.peer_pos(id)
		if not asleep:
			o.ears = maxf(0.0, o.get("ears", 0.0) - delta)
			if loud > 0.0 and o.ears <= 0.0:
				o.ears = 5.0
				_come_and_see(o, from)
			continue
		o.sleep = clampf(o.get("sleep", 0.0) + (loud * delta * 0.9 if loud > 0.0 else -delta * 0.08), 0.0, 1.0)
		o.snore = o.get("snore", 1.0) - delta
		if o.sleep >= 1.0:
			_wake(o)
		elif o.snore <= 0.0:
			o.snore = 3.4
			story.tell("sound", ["snore", o.at, -9.0])


func _wake(o: Dictionary) -> void:
	o.asleep = false
	var best: Vector3 = o.patrol[0]
	for p: Vector3 in o.patrol:
		if p.distance_to(o.at) < best.distance_to(o.at):
			best = p
	o.at = best
	o.leg = o.patrol.find(best)
	o.still = "idle"
	o.move = "idle"
	o.wait = 1.6
	story.units.says(o, WHO_IS_IT, _rng.randi())


func _noise(at: Vector3, reach: float) -> void:
	for o: Dictionary in story.units.ones:
		if o.camera or not o.role in ["guard", "owner"] or o.at.distance_to(at) > reach:
			continue
		if o.get("asleep", false):
			o.sleep = o.get("sleep", 0.0) + 0.55
			continue
		_come_and_see(o, at)


func _come_and_see(o: Dictionary, at: Vector3) -> void:
	o.path = story.way(o.at, at)
	o.wait = 0.0
	o.hurry = 4.0
	story.units.says(o, HEARD, _rng.randi())


func seen_by(peer: int, by: Dictionary) -> void:
	if now.is_empty() or _grace > 0.0:
		return
	if by.camera and _has("brouilleur") and not now.jam:
		now.jam = true
		story.units.blind = 5.0
		story.tell("toast", ["Brouilleur : les caméras clignent des yeux cinq secondes.", ""])
		return
	if now.alarm < 0.0:
		now.alarm = SECONDS[now.house] * (0.75 if now.hard else 1.0)
		story.tell("alarm", [])
	if not by.camera:
		story.units.says(by, SHOUTS, _rng.randi())
		if by.role == "guard":
			by.hunts = true
		else:
			by.patrol = []
			by.path = []
			by.still = "phone"
			by.move = "phone"
	_tell()


# A guard laid a hand on someone: out, without the bag; unless somebody else still holds it.
func caught(peer: int, _by: Dictionary) -> void:
	story.tell("warp", [peer, _outside(), 1.8, "« Et la prochaine fois, sonnez ! »", _to_street()])
	if _in_there().filter(func(id: int) -> bool: return id != peer).is_empty():
		_drop()
		_over("Le gardien t'a raccompagné. Il a gardé le sac.")


# Someone fell, or an agent caught them (quest.gd).
func lost(_what: String) -> void:
	if _in_there().is_empty():
		_drop()
		_over("Le coup a mal tourné.")


# What was taken here stays here.
func _drop() -> void:
	for thing: String in now.took:
		story.model.state.bag.erase(thing)
	now.took = []
	now.cash = 0
	now.worth = 0


# In front of the door, in the street.
func _outside() -> Vector3:
	return Places.at(now.door)


func _to_street() -> float:
	return Places.facing(now.door) + (PI if now.door.begins_with("home:") else 0.0)


# why "": they are out, on their own feet.
func _over(why: String) -> void:
	for id: int in _in_there():
		story.tell("warp", [id, _outside(), 1.6, why, _to_street()])
	var was := now
	now = {}
	story.units.clear("owner")
	story.units.clear("guard")
	story.units.watch = true
	story.units.blind = 0.0
	story.quest.run.inside = false
	story.quest.run.left = -1.0
	story.quest.run.note = ""
	story.tell("crime", [{}])
	if why != "":
		story.quest.fail(why)
		return
	if was.cash > 0:
		story.model.earn(was.cash)
		story.tell("money", [was.cash])
	if was.worth >= was.need:
		story.count("robbed", 1)
		if was.house == "c4":
			story.count("banks", 1)
	story.mark()
	story.quest.robbed(was.worth, was.need)


func _tell() -> void:
	_send = 2.0
	story.tell("crime", [now])
	var run: Dictionary = story.quest.run
	run.inside = true
	run.uses = []
	run.need = now.need
	run.count = now.worth
	run.frozen = true
	run.left = now.alarm
	run.marks = [[Places.at(now.house + "_entree"), "next" if now.worth >= now.need or now.alarm >= 0.0 else "zone", ""]] if now.worth >= now.need or now.alarm >= 0.0 else []
	run.text = "La Brigade arrive : sors par la porte" if now.alarm >= 0.0 else "Tu as ce qu'il faut : ressors par la porte" if now.worth >= now.need else "Remplis ton sac"
	run.note = "Sac : %d sur %d" % [story.model.state.bag.size(), story.model.bag_size()]
	story.quest.tell_live()


# --- E ---

func interaction(at: Vector3, ahead: Vector3) -> Dictionary:
	if now.is_empty() or story.land != now.house:
		return {}
	var best := {}
	var least := 1.75
	for k: int in now.loot.size():
		if now.loot[k] == "":
			continue
		var d := _far(at, ahead, "%s_butin%d" % [now.house, k + 1])
		if d < least:
			least = d
			best = {"kind": "crime", "what": "take", "k": k, "text": "E : " + _offer(k)}
			if _under_glass(k):
				best = {"kind": "crime", "what": "case", "k": k, "text": "E : découper la vitrine" if _has("verre") else "E : casser la vitrine (bruyant)"}
	if now.safe == 0 and _far(at, ahead, now.house + "_coffre") < least:
		least = _far(at, ahead, now.house + "_coffre")
		best = {"kind": "crime", "what": "safe", "k": 0, "text": "E : écouter le coffre" if _has("stetho") else "E : ouvrir le coffre"}
	if _far(at, ahead, now.house + "_entree") < minf(least, 1.7):
		best = {"kind": "crime", "what": "out", "k": 0, "text": "E : sortir (%d € sur %d)" % [now.worth, now.need]}
	return best


func _far(at: Vector3, ahead: Vector3, spot: String) -> float:
	var to := Places.at(spot) - at
	var flat := Vector3(to.x, 0, to.z)
	return flat.length() - (0.45 if flat.length() > 0.2 and flat.normalized().dot(ahead) > 0.6 else 0.0)


func _under_glass(k: int) -> bool:
	return now.house == "c3" and k < CASES and not k in now.open


func _name(thing: String) -> String:
	var name: String = Goods.LOOT[thing][0]
	return name.left(1).to_lower() + name.substr(1)


# The thing of the bag that is worth the least.
func _least() -> String:
	var out := ""
	for thing: String in story.model.state.bag:
		if out == "" or Goods.LOOT[thing][1] < Goods.LOOT[out][1]:
			out = thing
	return out


func _offer(k: int) -> String:
	var thing: String = now.loot[k]
	if story.model.state.bag.size() < story.model.bag_size():
		return "prendre %s (%d €)" % [_name(thing), Goods.LOOT[thing][1]]
	return "poser %s, prendre %s (%d €)" % [_name(_least()), _name(thing), Goods.LOOT[thing][1]]


func asked(kind: String, args: Array, id: int) -> bool:
	if kind == "played" and int(args[1]) >= FROM and int(args[1]) < TO:
		if _ask.get("token", 0) == int(args[1]):
			_played(float(args[0]))
		return true
	if kind != "crime":
		return false
	if now.is_empty():
		return true
	var k := int(args[1]) if args.size() > 1 else 0
	match args[0]:
		"take":
			_take(k, id)
		"case":
			if _under_glass(k):
				now.open.append(k)
				var at := Places.at("c3_butin%d" % (k + 1))
				if _has("verre"):
					story.tell("sound", ["card", at])
				else:
					story.tell("sound", ["glass", at])
					_noise(at, 11.0)
				_tell()
		"safe":
			if now.safe == 0:
				var level: int = {"c2": 3, "c3": 5, "c4": 7}[now.house] + (2 if now.hard else 0) - (3 if _has("stetho") else 0)
				_ask = {"token": _new_token(), "what": "safe"}
				story.tell("game", ["coffre", clampi(level, 0, 12), _token, "Le coffre. Il a trois secrets et une charnière."], id)
		"out":
			_leave(id)
	return true


func _take(k: int, id: int) -> void:
	if k < 0 or k >= now.loot.size() or now.loot[k] == "" or _under_glass(k):
		return
	var thing: String = now.loot[k]
	var back := ""
	if story.model.state.bag.size() >= story.model.bag_size():
		back = _least()
		story.model.state.bag.erase(back)
		if back in now.took:
			now.took.erase(back)
			now.worth -= Goods.LOOT[back][1]
	story.model.put_in_bag(thing)
	now.took.append(thing)
	now.worth += Goods.LOOT[thing][1]
	now.loot[k] = back
	story.tell("sound", ["pickup", story.peer_pos(id)])
	story.mark()
	_tell()


func _played(score: float) -> void:
	var what: String = _ask.what
	if what == "lock":
		if score >= 0.5 and story.quest.run.get("do", "") == "rob" and not inside():
			_go_in()
		elif score < 0.5:
			story.tell("toast", ["La serrure a gagné. Elle a de l'expérience.", ""])
	elif inside() and now.safe == 0:
		if score >= 0.5:
			now.safe = 1
			now.cash += now.holds
			now.worth += now.holds
			story.tell("sound", ["mission_done"])
			story.tell("toast", ["Dans le coffre : %d €, et une photo du coffre." % now.holds, "money"])
		else:
			_noise(Places.at(now.house + "_coffre"), 9.0)
		_tell()
	_ask = {}


func _leave(id: int) -> void:
	var door := Places.at(now.house + "_entree")
	if story.peer_pos(id).distance_to(door) > 4.0:
		return
	var loud: bool = now.alarm >= 0.0
	var stay := _in_there().filter(func(other: int) -> bool: return other != id and story.peer_pos(other).distance_to(door) > 5.0)
	for other: int in _in_there():
		if not other in stay:
			story.tell("warp", [other, _outside(), 1.4, "" if loud else "Personne n'a rien vu. C'est presque vexant.", _to_street()])
	story.tell("sound", ["door_close"])
	if not stay.is_empty():
		story.tell("toast", ["%s attend dehors, l'air de rien." % story.name_of(id), ""])
		return
	if loud:
		story.heat.add(STARS[now.house], id)
	else:
		story.gain(0, 15)
	_over("")


# --- everywhere ---

func told(kind: String, args: Array) -> bool:
	match kind:
		"crime":
			if not story.is_host():
				now = args[0]
		"alarm":
			Sound.play("spotted", -4.0)
			story.ui.big("Repéré !", "La Brigade est en route. Sors par la porte.")
		_:
			return false
	return true


func draw(delta: float) -> void:
	var here: bool = not now.is_empty() and story.land == now.house
	if here and not _here:
		story.ui.toast("%s : accroupi, on te voit moins. En courant, on t'entend." % ("Bouton « Bas »" if Pad.touch and not Pad.active else Pad.press("back", "C")))
	_here = here
	for key: String in _nodes.keys():
		var k := int(key)
		if not here or k >= now.loot.size() or now.loot[k] == "" or _nodes[key].get_meta("thing") != now.loot[k]:
			_nodes[key].queue_free()
			_nodes.erase(key)
	if not here:
		return
	var t := Time.get_ticks_msec() / 1000.0
	for k: int in now.loot.size():
		if now.loot[k] == "":
			continue
		if not _nodes.has(str(k)):
			_nodes[str(k)] = _show_thing(now.loot[k], "%s_butin%d" % [now.house, k + 1])
		var star: Node3D = _nodes[str(k)].get_meta("star")
		star.scale = Vector3.ONE * maxf(0.02, sin(t * 2.6 + k * 1.7) - 0.35)
	if not story.is_host() and now.alarm >= 0.0:
		now.alarm = maxf(0.0, now.alarm - delta)
	if now.alarm >= 0.0:
		_beep -= delta
		if _beep <= 0.0:
			_beep = 1.0
			Sound.play("alarm", -16.0)


func _show_thing(thing: String, spot: String) -> Node3D:
	var node: Node3D = Car.thing(Goods.LOOT[thing][2])
	node.set_meta("thing", thing)
	add_child(node)
	node.global_position = Places.at(spot)
	node.rotation.y = Places.facing(spot)
	Car.light_thing(node, story.town, Places.at(spot) + Vector3.UP * 0.4)
	var star := MeshInstance3D.new()  # it catches the eye now and then
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	var look: StandardMaterial3D = story.quest._glow(Color(1.0, 0.92, 0.6, 0.8))
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	look.albedo_texture = _spark()
	quad.material = look
	star.mesh = quad
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(star)
	star.position = Vector3(0.06, 0.2, 0.06)
	node.set_meta("star", star)
	return node


static var _sparkle: ImageTexture


# A four-pointed star.
static func _spark() -> ImageTexture:
	if _sparkle == null:
		var image := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var p := Vector2(absf(x - 23.5), absf(y - 23.5)) / 24.0
				var light := clampf(0.03 / (p.x * p.y * 6.0 + 0.012) * (1.0 - maxf(p.x, p.y)), 0.0, 1.0) * clampf(1.2 - p.length() * 1.3, 0.0, 1.0)
				image.set_pixel(x, y, Color(light, light, light, light))
		_sparkle = ImageTexture.create_from_image(image)
	return _sparkle
