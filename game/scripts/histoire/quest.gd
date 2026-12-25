extends RefCounted
# Plays the missions (missions.gd) and the contracts (gigs.gd), step after step. The host decides (run, tick, asked);
# everyone sees the same goal (live): what to do, where, how much is left. A step that goes wrong starts again; a
# contract has three tries, then it is lost and costs what was said when it was taken.

const Missions := preload("res://scripts/histoire/missions.gd")
const Gigs := preload("res://scripts/histoire/gigs.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const People := preload("res://scripts/histoire/people.gd")
const Scenes := preload("res://scripts/histoire/scenes.gd")
const Car := preload("res://scripts/histoire/car.gd")
const Voices := preload("res://scripts/histoire/voices.gd")
const Model := preload("res://scripts/histoire/story_model.gd")
const Sound := preload("res://scripts/sound.gd")
const Wear := preload("res://scripts/histoire/wear.gd")

const TRIES := 3
const COLORS := {"goal": Color(1.0, 0.82, 0.25), "person": Color(0.45, 0.9, 1.0), "thing": Color(0.6, 1.0, 0.5), "car": Color(0.75, 0.6, 1.0), "zone": Color(1.0, 0.55, 0.9), "danger": Color(1.0, 0.3, 0.25), "calm": Color(0.4, 1.0, 0.6)}
# The places one crosses without being seen: who watches, on which round; where one is taken back to (none of the rounds
# comes within sight of it).
const ZONES := {
	"port": {"back": "warehouse_in", "body": "fusible-1", "rounds": [[Vector3(222.0, 0.14, 70.4), Vector3(211.0, 0.14, 70.4)], [Vector3(209.5, 0.14, 67.8), Vector3(224.5, 0.14, 67.8)], [Vector3(231.0, 0.14, 59.6), Vector3(212.0, 0.14, 59.6)]]},
	"fourriere": {"back": "pound", "body": "agent-h", "rounds": [[Vector3(269.5, 0.14, 44.5), Vector3(269.5, 0.14, 31.0)], [Vector3(276.0, 0.14, 31.0), Vector3(276.0, 0.14, 44.5)], [Vector3(280.0, 0.14, 43.0), Vector3(280.0, 0.14, 32.0)]]},
}
const HOUSES := {"c1": "", "c2": "", "c3": "boutique3", "c4": "boutique11"}  # the door in the street; "": any house

var story: Node
var live := {}  # {title, text, do, marks, uses, things, fires, count, need, left, who, folk, beep, shoot, note}
var run := {}  # host: the step under way
var driver: Variant = null  # the tests drive by themselves
var _tries := 0
var _pause := 0.0
var _with: Array = []  # friends who walk along because of the mission
var _hired: Array = []  # inhabitants who are here for it
var _sent: Array = []
var _crowd: Array[int] = []  # inhabitants who came to watch
var _token := 0
var _actor := 0
var _second := 0.0
var _holder: Node3D
var _beams: Array[Node3D] = []
var _things := {}  # index -> node
var _flames := {}
var _next_beep := 0.0
var _told_open := {}


func setup(of: Node) -> void:
	story = of


func build() -> void:
	_holder = Node3D.new()
	_holder.name = "Marks"
	story.add_child(_holder)
	story.units.caught.connect(_reached)
	story.units.spotted.connect(_spotted)


# --- what others ask ---

# For the loading screen: where the story is.
func recap() -> String:
	var s: Dictionary = story.model.state
	if s.done.is_empty() and s.mission == "":
		return "Sept robots, un restaurant, une île. Tu viens d'arriver, et on t'attendait."
	var m: Dictionary = story.model.mission()
	var words := "Jour %d. " % s.day
	if not m.is_empty():
		return words + "%s : %s." % [m.title, story.model.step().get("text", "la suite")]
	if story.model.finished():
		return words + "La nuit est à toi. Les contrats, les affaires et les filles t'attendent."
	var open: Array = story.model.open_missions()
	return words + ("%s t'attend : « %s »." % [Folk.person(open[0].who).name, open[0].title] if not open.is_empty() else "La ville continue sans toi. Elle fait semblant.")


func wants_brigade() -> bool:
	return run.get("do", "") == "lose" or run.get("heat", false)


func tense() -> bool:
	return live.get("do", "") in ["sneak", "rob"] and live.get("inside", true) and story.land != "underground"


func needs_car(id: int) -> bool:
	return run.get("car", 0) == id


func can_leave() -> bool:
	return not story.scene_on() and not run.get("do", "") in ["office"] and not story.crime.inside()


# --- the step ---

# Host: the mission or its step changed.
func refresh() -> void:
	_clean()
	run = {}
	var m: Dictionary = story.model.mission()
	if m.is_empty():
		_unfollow([])
		_break_up()
		_tries = 0
		tell_live()
		return
	var s: Dictionary = story.model.step()
	run = {"do": s.do, "s": s, "title": m.title, "text": s.get("text", ""), "count": 0, "need": 1, "left": -1.0, "marks": [], "uses": [], "things": [], "fires": [], "who": "", "folk": -1, "heat": false, "note": "", "gig": story.model.state.gig != ""}
	if s.has("arm"):
		for name: String in story.model.state.people:
			story.model.arm_with(name, s.arm)
		story.mark()
	_unfollow([s.get("with", ""), s.get("more", "")])
	for who: String in [s.get("with", ""), s.get("more", "")]:
		if who != "" and not story.friends.following.has(who):
			_with.append(who)
			story.tell("follow", [who, someone()])
	if not s.has("crowd"):
		_break_up()
	call("_begin_" + s.do, s)
	for d: Array in s.get("decor", []):  # [thing, spot]: it stands there for as long as the step lasts
		run.things.append([d[0], Places.at(d[1]), "decor:" + d[1], Places.facing(d[1])])
	tell_live()


# As many as there is room for on this machine's streets come to the step's "crowd", once somebody is near enough to see them.
func _draw_crowd() -> void:
	if not run.is_empty() and run.s.has("crowd") and _crowd.is_empty() and near(Places.at(run.s.crowd), 70.0) != 0:
		var kept: Array = story.model.cast().values().filter(func(spot: String) -> bool: return Places.has(spot)).map(func(spot: String) -> Vector2: return Roads.flat(Places.at(spot)))
		var front := Roads.flat(Places.at(run.s.crowd))
		_crowd = story.people.gather(front - Vector2.from_angle(PI / 2.0 - Places.facing(run.s.crowd)) * 1.6, front + Vector2.from_angle(PI / 2.0 - Places.facing(run.s.crowd)) * 6.0, story.people.many - 9, kept + [front])


func _break_up() -> void:
	for who: int in _crowd:
		story.people.let_go(who)
	_crowd.clear()


func _clean() -> void:
	for who: int in _hired:
		story.people.let_go(who)
	_hired.clear()
	for who: String in _sent:
		story.tell("sent", [who, "", ""])
	_sent.clear()
	if run.has("car") and story.cars.has(run.car) and run.get("lent", false):
		story.cars[run.car].set_meta("spare", true)
	if run.get("do", "") in ["sneak", "stun", "guard"]:
		for role: String in ["guard", "fusible", "fan"]:
			story.units.clear(role)
	if run.get("do", "") == "rally":
		story.units.call_all_off("rival")
	if run.get("do", "") in ["job", "office"]:
		story.jobs.stop()


func _unfollow(keep: Array) -> void:
	for who: String in _with.duplicate():
		if not who in keep:
			_with.erase(who)
			story.tell("follow", [who, 0])


func tell_live() -> void:
	var out := {}
	if not run.is_empty():
		for key: String in ["title", "text", "do", "count", "need", "left", "marks", "uses", "things", "fires", "who", "folk", "note", "gig", "beep", "shoot", "inside", "slow", "zone"]:
			if run.has(key):
				out[key] = run[key]
	story.tell("quest", [out])


func catch_up(id: int) -> void:
	if not live.is_empty():
		story.tell("quest", [live], id)


# A failed step waits a moment before it begins again.
func paused() -> bool:
	return _pause > 0.0


# This step is over.
func done() -> void:
	if run.is_empty():
		return
	var model: RefCounted = story.model
	var m: Dictionary = model.mission()
	var gig: bool = model.state.gig != ""
	var level := Model.level_at(model.state.xp)
	var step: Dictionary = run.s
	var over: bool = model.next_step()
	run.over = true
	if over:
		_tries = 0
		story.tell("quest_done", [m.title, m.pay if gig else m.get("gain", {}).get("money", 0), gig])
		if Model.level_at(model.state.xp) > level:
			story.tell("level", [Model.level_at(model.state.xp)])
		if m.get("id", "") == "finale":
			story.tell("free_mode", [])
		if not gig:
			model.deed({"concours": "concert", "fuseaux": "office", "court": "confetti"}.get(m.id, "service" if m.id == "arrivee" else "quiet"))
		if step.get("leave", "") != "":
			model.deed("service")
	story.mark()
	story.sync_now()
	if over and m.get("id", "") == "epiderme":
		for who: String in Folk.GIRLS:
			story.tell("body", [who])
	refresh()
	if over:
		_news()


# Those who have something to ask, now.
func _news() -> void:
	var fresh := []
	for m: Dictionary in story.model.open_missions():
		if not _told_open.has(m.id):
			_told_open[m.id] = true
			if not m.get("auto", false):
				fresh.append(m)
	if not fresh.is_empty():
		story.tell("message", [fresh[0].who, "« %s » : %s" % [fresh[0].title, "j'ai besoin de toi. Regarde ton téléphone."], fresh.size()])


func progress(count: int, need := -1) -> void:
	run.count = count
	if need > 0:
		run.need = need
	tell_live()


func fail(why: String) -> void:
	if run.is_empty() or _pause > 0.0:
		return
	_tries += 1
	var model: RefCounted = story.model
	var m: Dictionary = model.mission()
	if run.gig and _tries >= TRIES:
		var g: Array = model.state.gigs.filter(func(o: Dictionary) -> bool: return o.id == model.state.gig)
		model.drop(model.state.gig)
		var words: String = model.punish(m.cost, m)
		story.tell("quest_failed", [m.title, why, words, true])
		consequence(m.cost)
		if not g.is_empty() and g[0].key == "dossier":
			model.state.dossier = {"seed": g[0].seed + 1, "part": 0}
		story.mark()
		refresh()
		return
	story.tell("quest_failed", [m.title, why, "On recommence l'étape%s." % (" (essai %d sur %d)" % [_tries + 1, TRIES] if run.gig else ""), false])
	_pause = 0.4 if story.autoplay else 3.0


# What a lost promise brings, besides the words.
func consequence(cost: String) -> void:
	if cost == "brigade":
		story.heat.add(3, someone())
	elif cost == "death":
		story.events.hunt(someone())
	elif cost == "car":
		for k in story.model.state.cars.size():
			if story.model.state.cars[k].get("seized", false) and story.cars.has(story.OWNED + k) and story.cars[story.OWNED + k].riders.is_empty():
				story.tell("car_gone", [story.OWNED + k])


# A player lies down, or was caught by the Brigade.
func trouble(what: String) -> void:
	if run.is_empty() or _pause > 0.0:
		return
	match run.do:
		"lose":
			fail("Ils t'ont eu." if what == "caught" else "Tu es tombé.")
		"race", "rally", "bring", "fare", "guard", "tail", "sneak":
			if what == "fell" or run.do in ["race", "fare", "bring"]:
				fail("Contretemps.")
		"stun":
			story.units.clear("fusible")
			run.wave = 0.0
	if story.crime.inside():
		story.crime.lost(what)


# --- where the players are (host) ---

# Who the mission turns around: the one who last did something for it; else anyone who can act.
func someone() -> int:
	if story.peers.has(_actor) and not story.is_out(_actor) and story.peer_pos(_actor) != Vector3.INF:
		return _actor
	for id: int in story.peers:
		if not story.is_out(id) and story.peer_pos(id) != Vector3.INF:
			return id
	return 1


func near(p: Vector3, reach: float, foot := false) -> int:
	var best := 0
	var least := reach
	for id: int in story.peers:
		if story.is_out(id):
			continue
		var at: Vector3 = story.peer_pos(id)
		if at == Vector3.INF or foot and story.car_of(id) != null or absf(at.y - p.y) > 5.0:
			continue
		var d := Vector2(at.x - p.x, at.z - p.z).length()
		if d < least:
			least = d
			best = id
	return best


func gap(p: Vector3) -> float:
	var out := INF
	for id: int in story.peers:
		var at: Vector3 = story.peer_pos(id)
		if at != Vector3.INF and not story.is_out(id) and absf(at.y - p.y) < 6.0:
			out = minf(out, Vector2(at.x - p.x, at.z - p.z).length())
	return out


func driving(id: int) -> bool:
	var c: Car = story.car_of(id)
	return c != null and c.riders.get(0) is int and c.riders[0] == id


func _hire(who: int, at: Vector3, what := People.IDLE, yaw := 0.0) -> void:
	if story.people.hire(who, Roads.flat(at), what, yaw) >= 0 and not who in _hired:
		_hired.append(who)


static func _pave(p: Vector2) -> Vector2:
	return Roads.pavement(p)[1]


# By the pavement nearest to a place, where a car can stop.
func _kerb(name: String) -> Vector3:
	var at := Places.at(name)
	var p := _pave(Roads.flat(at))
	return Vector3(p.x, 0.14, p.y)


# --- every frame, host ---

func tick(delta: float) -> void:
	_second -= delta
	if _second <= 0.0:
		_second = 1.0
		_each_second()
	if story.scene_on():
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			refresh()
		return
	if run.is_empty():
		_by_itself()
		return
	if run.left >= 0.0 and not run.get("frozen", false):
		run.left -= delta
		if run.left <= 0.0:
			run.left = -1.0
			fail("Trop tard.")
			return
	var how: String = "_tick_" + run.do
	if has_method(how):
		call(how, run.s, delta)


# The missions that begin without being asked.
func _by_itself() -> void:
	for m: Dictionary in story.model.open_missions():
		if m.get("auto", false) and story.model.start(m.id):
			story.tell("mission", [m.title, m.who])
			story.mark()
			story.sync_now()
			refresh()
			return
	if _told_open.is_empty():
		_told_open["-"] = true
		_news()


func _each_second() -> void:
	_draw_crowd()
	for l: Array in story.model.late():
		story.tell("quest_failed", [l[0], "Le délai est passé.", l[2], true])
		consequence(l[1])
		story.mark()
		if story.model.mission().is_empty() and not run.is_empty():
			refresh()


# --- what the players do ---

func asked(kind: String, args: Array, id: int) -> bool:
	var model: RefCounted = story.model
	if kind in ["start", "accept", "run", "step"] or kind == "played" and int(args[1]) == run.get("token", -1):
		_actor = id
	match kind:
		"start":
			if model.start(String(args[0])):
				_tries = 0
				story.tell("mission", [model.mission().title, model.mission().who])
				story.mark()
				story.sync_now()
				refresh()
		"accept":
			for o: Dictionary in model.offers(story.show_winter):
				if o.id == args[0]:
					take(o, id)
					return true
		"run":
			_begin(String(args[0]))
		"quit_run":
			if not run.is_empty() and not run.get("do", "") in ["office"] and not story.crime.inside():
				var m: Dictionary = model.mission()
				if not (m.get("auto", false) and not run.gig):
					model.give_up()
					_tries = 0
					story.mark()
					story.sync_now()
					refresh()
		"ransom":
			for g: Dictionary in model.state.gigs.duplicate():
				var m := Gigs.make(g)
				if g.id == args[0] and m.has("ransom") and model.pay(m.ransom):
					model.drop(g.id)
					story.tell("toast", ["Les Fusibles comptent, recomptent, et oublient ton nom.", "money"])
					story.mark()
					refresh()
		"step":
			if not run.is_empty() and _pause <= 0.0 and not story.scene_on():
				_used(String(args[0]), int(args[1]), id)
		"played":
			if run.is_empty() or int(args[1]) != run.get("token", -1):
				return false
			_played(clampf(float(args[0]), 0.0, 1.0), id)
		"snap":  # a photo was taken: who is in it
			if run.get("do", "") == "shoot" and str(args[0]) == str(run.s.who):
				story.count("photos", 1, id)
				done()
			else:
				return str(args[0]).is_valid_int() and story.events.snapped(int(str(args[0])), id)
		_:
			return false
	return true


# Host: a contract is promised, and begins at once when nothing else is under way.
func take(o: Dictionary, id: int) -> bool:
	var why: String = story.model.accept(o)
	if why != "":
		story.tell("toast", [why, ""], id)
		return false
	story.tell("toast", ["Promis : « %s ». Ne pas le faire à temps coûte : %s." % [Gigs.make(o).title, Gigs.COSTS[Gigs.make(o).cost]], ""])
	story.mark()
	if not story.model.busy():
		_begin(o.id)
	return true


func _begin(id: String) -> void:
	if story.model.begin_gig(id):
		_tries = 0
		story.tell("mission", [story.model.mission().title, ""])
		story.mark()
		story.sync_now()
		refresh()


# E, on something of this step.
func _used(what: String, k: int, id: int) -> void:
	match what:
		"talk":
			if run.do == "talk":
				run.play = run.s.scene
				story.play_scene(run.play, "", id)
		"meet":
			if run.do == "meet":
				_met(id)
			elif run.do == "ask":
				_asked_one(k, id)
		"name":
			if run.do == "ask" and run.get("naming", false):
				if k == run.s.good:
					story.tell("toast", ["C'était bien %s. La mairie est ravie, et un peu déçue." % Citizens.one(run.s.who[k]).name, "star"])
					done()
				else:
					fail("Ce n'était pas %s. Il va falloir s'excuser." % Citizens.one(run.s.who[k]).name)
		"pick":
			_pick(k, id)
		"game":
			if run.do == "game":
				run.token = _new_token()
				run.player = id
				story.tell("game", [run.s.game, run.s.level, run.token, run.text], id)
			elif run.do in ["play", "still"] and not run.get("on", false):
				_all_play()
			elif run.do == "spray":
				run.wall = k
				run.token = _new_token()
				run.player = id
				story.tell("game", ["graffiti", 1 + run.count, run.token, "Le mur est à toi"], id)
		"fire":
			_douse(k, id)
		"shoo":
			var o: Dictionary = story.units.by_id(k)
			if not o.is_empty() and o.role == "fan":
				story.units.stun(o, 9.0)
				story.tell("sound", ["arm_hit", o.at])
		"found":
			if run.do == "seek":
				story.tell("sound", ["star", run.beep])
				done()
		"rob":
			if run.do == "rob" and not story.crime.inside():
				story.crime.enter(run.s.house, int(run.seed), int(run.s.need), id, run.s.get("hard", false))


func _new_token() -> int:
	_token += 1
	return _token


# A mini-game ended.
func _played(score: float, id: int) -> void:
	match run.do:
		"game":
			if score >= 0.5:
				run.count += 1
				if run.s.game == "peche":
					story.count("fish", 1, id)
				if run.s.get("heat", 0) > 0 and run.count == 1:
					run.heat = true
					story.heat.add(run.s.heat, id)
				if run.count >= run.need:
					done()
				else:
					tell_live()
			else:
				story.tell("toast", ["Raté. Personne n'a vu. Recommence.", ""], id)
		"spray":
			if score >= 0.5:
				story.tell("painted_wall", [Places.at(run.s.spots[run.wall]), Places.facing(run.s.spots[run.wall]), randi() % 1000])
				story.count("walls", 1, id)
				run.walls.erase(run.wall)
				run.count += 1
				if run.s.get("heat", 0) > 0 and run.count == 1:
					run.heat = true
					story.heat.add(run.s.heat, id)
				if run.walls.is_empty():
					done()
				else:
					_show_walls()
			else:
				story.tell("toast", ["Ça a coulé. C'était volontaire ?", ""], id)
		"play", "still":
			run.scores[id] = score
			var all: Array = story.peers.keys().filter(func(p: int) -> bool: return story.peers[p].ready)
			if all.all(func(p: int) -> bool: return run.scores.has(p)):
				var best: float = run.scores.values().max()
				run.on = false
				if best >= run.wants:
					if run.do == "play":
						story.count("dances" if run.s.song == "danse" else "songs", 1, id)
					story.tell("toast", ["%d %% : %s" % [int(best * 100), "parfait, ou presque." if best > 0.85 else "ça passe !"], "star"])
					done()
				else:
					story.tell("toast", ["%d %%, il en faut %d. On la refait !" % [int(best * 100), int(run.wants * 100)], ""])
					run.wait = 0.3 if story.autoplay else 2.5


func _all_play() -> void:
	run.on = true
	run.scores = {}
	run.token = _new_token()
	run.uses = []
	tell_live()
	story.tell("game", ["rythme:" + run.s.song, 0, run.token, run.text] if run.do == "play" else ["immobile", int(run.s.seconds), run.token, run.text])


# What is counted in the whole game (story.gd, count).
func counted(stat: String, n: int, _id: int) -> void:
	if run.get("do", "") == "count" and run.s.stat == stat and _pause <= 0.0:
		run.count += n
		if run.count >= run.need:
			done()
		else:
			tell_live()


# A shock at the wheel, a passer-by knocked over.
func bumped(id: int, force: float) -> void:
	if force < 3.0 or run.is_empty() or _pause > 0.0:
		return
	if run.do == "race" and run.s.has("slow") or run.do == "bring" and driving(id) and story.car_of(id).id == run.get("car", 0):
		_fault("Choc")


func _fault(why: String) -> void:
	var now := Time.get_ticks_msec()
	if now - int(run.get("last_fault", -9999)) < 1200:
		return
	run.last_fault = now
	run.faults = int(run.get("faults", 0)) + 1
	var most: int = run.s.get("bumps", 3)
	run.note = "%s : %d sur %d" % [why, run.faults, most]
	if run.faults > most:
		fail("Trop de chocs." if why == "Choc" else "Trop vite, trop souvent.")
	else:
		tell_live()


func boarded(id: int, c: Car) -> void:
	if driving(id):
		_actor = id
	if run.get("do", "") == "car" and c.riders.get(0) is int and c.riders[0] == id:
		done()
	elif run.get("do", "") == "bring" and c.id == run.get("car", 0) and driving(id) and not run.get("aboard", false):
		run.aboard = true
		run.marks = [[Places.at(run.s.to), "goal", ""]]
		if run.s.get("heat", 0) > 0 and not run.heat:
			run.heat = true
			story.heat.add(run.s.heat, id)
		tell_live()


func scene_over(id: String, _faults: int) -> void:
	if run.get("do", "") in ["cine", "talk", "bluff"] and id == run.get("play", "-"):
		done()


# Someone was reached by a unit (units.gd): an agent, a fan, a hunter.
func _reached(peer: int, by: Dictionary) -> void:
	if not story.is_host():
		return
	if story.crime.inside():
		story.crime.caught(peer, by)
	elif by.role == "agent":
		story.heat.caught(peer)
	elif by.role == "fan" and run.get("do", "") == "guard":
		run.hearts -= 1
		story.units.stun(by, 6.0)
		run.note = "Patience de ton client : %d sur 3" % maxi(0, run.hearts)
		if run.hearts <= 0:
			fail("Ton client signe des autographes. Il ne s'arrêtera plus.")
		else:
			tell_live()
	elif by.role == "fan" and story.jobs.in_office():
		story.jobs.reached(peer, by)
	elif by.role == "hunter":
		story.tell("hurt", [peer, 55.0, "Une ombre à grandes oreilles t'a dit « bouh »."], 0)


func _spotted(peer: int, by: Dictionary) -> void:
	if not story.is_host():
		return
	if story.crime.inside():
		story.crime.seen_by(peer, by)
	elif story.jobs.in_office():
		story.jobs.seen_by(peer, by)
	elif run.get("do", "") == "sneak" and _pause <= 0.0:
		story.tell("sound", ["whistle", by.at])
		var back: String = ZONES[run.s.zone].back
		for id: int in story.peers:
			if story.peer_pos(id) != Vector3.INF and story.peer_pos(id).distance_to(Places.at(run.s.to)) < 55.0:
				story.tell("warp", [id, Places.at(back), 1.2, "Repéré. On t'a raccompagné à l'entrée, très poliment."])
		fail("Repéré.")


# --- the steps, one after the other: _begin_x prepares, _tick_x watches (host) ---

func _begin_cine(s: Dictionary) -> void:
	run.play = s.id
	if s.id == "prologue":
		_first_car()


# Chiku left it in front of the airport: one sees it at the end of the first scene.
func _first_car() -> void:
	if story.cars.has(story.OWNED):
		return
	var c: Dictionary = story.model.state.cars[0]
	story.bring_car(c.kind, c.paint, Places.at("airport_car"), Places.facing("airport_car") + PI, {"rims": c.rims, "neon": c.neon, "engine": c.engine, "owner": "nous"}, story.OWNED)


func _tick_cine(s: Dictionary, _delta: float) -> void:
	if story.downed.is_empty() and not story.crime.inside():
		story.play_scene(s.id)


func _begin_bluff(s: Dictionary) -> void:
	run.play = "bluff:" + s.set


func _tick_bluff(_s: Dictionary, _delta: float) -> void:
	if story.downed.is_empty():
		story.play_scene(run.play)


func _begin_go(s: Dictionary) -> void:
	run.marks = [[Places.at(s.to), "goal", ""]]
	for who: String in s.get("people", {}):
		_hire(int(who.trim_prefix("c")), Places.at(s.people[who]), People.TALK if randf() < 0.5 else People.IDLE)
	if s.has("lead"):
		_lead(s.lead)


func _tick_go(s: Dictionary, _delta: float) -> void:
	if near(Places.at(s.to), s.near) != 0:
		if s.has("lead"):
			story.count("helped", 1)
		done()


# This inhabitant walks with the nearest player, and takes a seat in their car.
func _lead(who: int) -> void:
	var id := someone()
	if story.people.slot(who) < 0:
		_hire(who, story.peer_pos(id) + Vector3(1.4, 0, 1.0))
	elif not who in _hired:
		_hire(who, _v3(story.people.at_of(who)))
	story.people.follow(who, id)


static func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.14, p.y)


func _begin_car(s: Dictionary) -> void:
	if s.has("give"):  # a car nobody sells: theirs from now on, waiting on the nearest lane
		var lane: Array = story.lane_near(Roads.flat(Places.at(s.give)))
		var k: int = story.model.give_car(s.car)
		var its: Dictionary = story.model.state.cars[k]
		if not story.cars.has(story.OWNED + k) or story.cars[story.OWNED + k].riders.is_empty():
			story.bring_car(its.kind, its.paint, Vector3(lane[0].x, 0.05, lane[0].y), lane[1], {"rims": its.rims, "neon": its.neon, "engine": its.engine, "owner": "nous"}, story.OWNED + k)
		story.mark()
		run.marks = [[Vector3(lane[0].x, 0.05, lane[0].y), "car", ""]]
		return
	for id: int in story.peers:
		if driving(id) and (not s.has("car") or story.car_of(id).kind == s.car):
			run.already = true
			return
	if s.has("car") and story.model.state.done.is_empty():
		_first_car()
		run.marks = [[story.cars[story.OWNED].global_position, "car", ""]]
		return
	var p: Vector3 = story.peer_pos(someone())
	var best := -1
	var least := 45.0
	for id: int in story.cars:
		if id >= story.OWNED and story.cars[id].riders.is_empty() and story.cars[id].global_position.distance_to(p) < least:
			least = story.cars[id].global_position.distance_to(p)
			best = id
	if best < 0:
		for k in story.model.state.cars.size():
			if story.call_car(k, p):
				best = story.OWNED + k
				break
	if best >= 0:
		run.marks = [[story.cars[best].global_position, "car", ""]]


func _tick_car(_s: Dictionary, _delta: float) -> void:
	if run.get("already", false):
		done()


func _begin_talk(s: Dictionary) -> void:
	run.who = s.who
	var spot: String = story.friends.where(s.who)[0]
	if spot == "" or not Places.has(spot):
		spot = Folk.person(s.who).get("home", "park")
		if not Places.has(spot):
			spot = "park"
		_sent.append(s.who)
		story.tell("sent", [s.who, spot, "idle"])
	run.marks = [[Places.at(spot), "person", Folk.title(s.who)]]
	run.spot = spot


func _tick_talk(s: Dictionary, _delta: float) -> void:  # their day goes on: the mark follows
	var spot: String = story.friends.where(s.who)[0]
	if spot != run.spot and spot != "" and Places.has(spot):
		run.spot = spot
		run.marks = [[Places.at(spot), "person", Folk.title(s.who)]]
		tell_live()


func _begin_job(s: Dictionary) -> void:
	run.need = s.need
	run.marks = [[Places.at("pizza_pass" if s.job == "salle" else "u_mix"), "goal", ""]]
	story.jobs.begin(s.job, s.need, s.get("clean", false), story.model.rank("ville"))


func _begin_lose(s: Dictionary) -> void:
	run.heat = true
	run.wait = 0.2 if story.autoplay else 1.0


func _tick_lose(s: Dictionary, delta: float) -> void:
	if run.wait > 0.0:
		run.wait -= delta
		if run.wait <= 0.0:
			story.heat.add(s.get("stars", 2), someone(), s.has("gang"))
		return
	if not story.heat.hunting():
		done()


func _begin_race(s: Dictionary) -> void:
	run.k = 0
	run.need = s.points.size()
	run.left = float(s.seconds)
	run.slow = s.get("slow", 0.0)
	if s.get("heat", 0) > 0:
		run.heat = true
		story.heat.add(s.heat, someone())
	_show_points(s)


func _show_points(s: Dictionary) -> void:
	run.marks = []
	for k in range(run.k, s.points.size()):
		run.marks.append([Places.at(s.points[k]), "goal" if k == run.k else "next", ""])


func _tick_race(s: Dictionary, delta: float) -> void:
	var p := Places.at(s.points[run.k])
	var id := near(p, 8.5)
	if id != 0 and (driving(id) or near(p, 5.0, true) != 0):
		run.k += 1
		run.count = run.k
		if s.has("leave"):
			story.tell("left_thing", [s.leave, p])
		if s.has("words"):
			story.tell("message", [s.words[run.k - 1][0], s.words[run.k - 1][1], 1, true])
		if not s.has("slow"):
			story.count("parcels", 1, id)
		if run.k >= s.points.size():
			done()
			return
		_show_points(s)
		story.tell("sound", ["choice", p])
		tell_live()
	if s.has("slow"):
		for d: int in story.peers:
			if driving(d) and story.peer_speed(d) > s.slow + 1.2:
				run.fast = run.get("fast", 0.0) + delta
				if run.fast > 1.3:
					run.fast = 0.0
					story.tell("says", ["examinateur", "Cinquante. J'ai dit : cinquante."])
					_fault("Excès de vitesse")
				return
		run.fast = 0.0


func _begin_pick(s: Dictionary) -> void:
	run.left_things = range(s.spots.size())
	run.need = s.spots.size()
	_show_things(s)


func _show_things(s: Dictionary) -> void:
	run.marks = []
	run.uses = []
	run.things = []
	var photo: bool = s.get("thing", "") == "photo"
	for k: int in run.left_things:
		var at := Places.at(s.spots[k])
		run.marks.append([at, "thing", ""])
		run.uses.append([at, 3.2 if photo else 2.6, "pick", k, "E : prendre une photo souvenir" if photo else "E : prendre"])
		if not photo:
			run.things.append([s.things[k] if s.has("things") else s.thing, at, k])


func _pick(k: int, id: int) -> void:
	if run.do != "pick" or not k in run.left_things or near(Places.at(run.s.spots[k]), 5.0) == 0:
		return
	run.left_things.erase(k)
	run.count += 1
	var photo: bool = run.s.get("thing", "") == "photo"
	story.tell("sound", ["camera" if photo else "money", Places.at(run.s.spots[k]), -8.0])
	if run.s.has("words"):  # what they say of it, over the phone
		story.tell("message", [run.s.words[k][0], run.s.words[k][1], 1, true])
	if photo:
		story.count("photos", 1, id)
	if run.left_things.is_empty():
		done()
	else:
		_show_things(run.s)
		tell_live()


func _tick_pick(s: Dictionary, _delta: float) -> void:
	if s.get("thing", "") == "photo":
		return
	for k: int in run.left_things:
		var id := near(Places.at(s.spots[k]), 1.5, true)
		if id != 0:
			_pick(k, id)
			return


func _begin_play(s: Dictionary) -> void:
	run.wants = float(s.need)
	run.need = 1
	run.scores = {}
	run.wait = 0.2 if story.autoplay else 1.6
	if run.gig:
		_offer_game()


func _offer_game() -> void:
	run.wait = -1.0
	var p: Vector3 = story.peer_pos(someone())
	run.marks = [[p, "goal", ""]]
	run.uses = [[p, 6.0, "game", 0, "E : commencer"]]


func _tick_play(_s: Dictionary, delta: float) -> void:
	if run.get("on", false) or run.wait < 0.0:
		return
	run.wait -= delta
	if run.wait <= 0.0 and story.downed.is_empty():
		_all_play()


func _begin_still(_s: Dictionary) -> void:
	run.wants = 0.55
	run.scores = {}
	run.wait = 0.2 if story.autoplay else 1.6


func _tick_still(s: Dictionary, delta: float) -> void:
	_tick_play(s, delta)


func _begin_sneak(s: Dictionary) -> void:
	var z: Dictionary = ZONES[s.zone]
	for r: Array in z.rounds:
		var o: Dictionary = story.units.add("guard", r[0], 0.0, z.body, r)
		o.leg = randi() % 2
	run.marks = [[Places.at(s.to), "goal", ""]]
	run.zone = s.zone


func _tick_sneak(s: Dictionary, _delta: float) -> void:
	if near(Places.at(s.to), 2.4, true) != 0:
		story.count("helped", 1)
		done()


func _begin_stun(s: Dictionary) -> void:
	run.need = s.count
	run.marks = [[Places.at(s.at), "danger", ""]]
	run.wave = 0.0


func _tick_stun(s: Dictionary, delta: float) -> void:
	var at := Places.at(s.at)
	if gap(at) > 42.0:
		return
	run.wave -= delta
	if run.wave <= 0.0 and story.units.count("fusible") < mini(3, run.need - run.count):
		run.wave = 2.5
		for k in 24:
			var to := Roads.flat(at) + Vector2.from_angle(randf() * TAU) * randf_range(9.0, 17.0)
			if Roads.can_stand(to):
				var p := Vector3(to.x, 0.3, to.y)
				p.y = maxf(story.ground(p), 0.0)
				var o: Dictionary = story.units.add("fusible", p)
				o.gone = -1.0
				break


# Told by arms.gd: this one is asleep.
func stunned(o: Dictionary, id: int) -> void:
	story.count("stunned", 1, id)
	if run.get("do", "") == "stun" and o.role == "fusible":
		run.count += 1
		if run.count >= run.need:
			done()
		else:
			tell_live()


func _begin_office(s: Dictionary) -> void:
	run.marks = [[Places.at("airport_desk"), "goal", ""]]
	story.jobs.office(s.country, s.get("level", 0))


func _begin_wait(s: Dictionary) -> void:
	run.marks = [[Places.at("flat_bed"), "goal", ""]]


func _tick_wait(s: Dictionary, _delta: float) -> void:
	if fposmod(story.hour() - float(s.hour), 24.0) < 4.0:
		done()


func _begin_under(_s: Dictionary) -> void:
	run.marks = [[Places.at("underground"), "goal", ""]]


func _tick_under(_s: Dictionary, _delta: float) -> void:
	for id: int in story.peers:
		if story.peer_pos(id) != Vector3.INF and story.land_of(story.peer_pos(id)) == "underground":
			done()
			return


func _begin_meet(s: Dictionary) -> void:
	var at := Places.at(s.at)
	if s.has("person"):
		_sent.append(s.person)
		story.tell("sent", [s.person, s.at, "idle"])
		run.who = s.person
	else:
		var p := Roads.near_free(Roads.flat(at), 8)
		if p != Roads.NONE:
			at = Vector3(p.x + 0.5, at.y, p.y + 0.5)
		_hire(s.who, at, People.IDLE, Places.facing(s.at))
		run.folk = s.who
	run.marks = [[at, "person", Folk.title(s.person) if s.has("person") else Citizens.one(s.who).name]]


func _met(id: int) -> void:
	var s: Dictionary = run.s
	if s.has("person"):
		story.tell("says", [s.person, s.say])
	else:
		story.tell("bubble", [s.who, s.say])
		story.model.remember(s.who, "aide", 6)
	story.count("talks", 1, id)
	done()


func _begin_fare(s: Dictionary) -> void:
	run.at = _kerb(s.from)
	_hire(s.who, run.at, People.DOWN if s.get("down", false) else People.WAVE, 0.0)
	run.marks = [[run.at, "person", Citizens.one(s.who).name]]
	run.note = "Il te faut une voiture"


func _tick_fare(s: Dictionary, _delta: float) -> void:
	if not run.get("aboard", false):
		var id := near(run.at, 9.0)
		if id != 0 and driving(id) and story.peer_speed(id) < 1.2 and (story.car_of(id) as Car).free_seat() > 0:
			run.aboard = true
			run.driver = id
			run.left = float(s.seconds)
			run.goal = _kerb(s.to)
			run.marks = [[run.goal, "goal", ""]]
			run.note = ""
			story.people.hide_one(s.who, true)
			story.tell("sound", ["car_door", run.at])
			story.tell("bubble_car", [story.car_of(id).id, Citizens.says(s.who, Gigs.SAID["in_hurt" if s.get("down", false) else "in"]), s.who])
			if s.get("gang", false):
				run.heat = true
				story.heat.add(2, id, true)
			tell_live()
		return
	var id := near(run.goal, 10.0)
	if id != 0 and driving(id) and story.peer_speed(id) < 1.6:
		story.people.hide_one(s.who, false, Roads.flat(run.goal))
		var tip := int(maxf(0.0, run.left) * 0.25)
		story.model.earn(tip)
		story.count("fares", 1, id)
		if tip > 0:
			story.count("tips", tip, id)
			story.tell("money", [tip])
		story.tell("bubble", [s.who, Citizens.says(s.who, Gigs.SAID["out_hurt" if s.get("down", false) else "out"])])
		if s.get("gang", false):
			story.heat.clear()
		done()


func _begin_game(s: Dictionary) -> void:
	run.need = s.times
	var at := Places.at(s.at)
	run.marks = [[at, "goal", ""]]
	run.uses = [[at, 3.4, "game", 0, "E : " + {"cuisine": "cuisiner", "peche": "lancer la ligne", "reparation": "réparer", "muscu": "s'échauffer", "piratage": "pirater"}.get(s.game, "commencer")]]


func _begin_count(s: Dictionary) -> void:
	run.need = s.need


func _begin_guard(s: Dictionary) -> void:
	_lead(s.who)
	run.hearts = 3
	run.waves = s.waves
	run.wave = 6.0
	run.marks = [[Places.at(s.to), "goal", ""]]
	run.note = "Patience de ton client : 3 sur 3"
	run.shoo = true


func _tick_guard(s: Dictionary, delta: float) -> void:
	var at: Vector2 = story.people.at_of(s.who)
	if at == Vector2.INF:
		_lead(s.who)
		return
	for o: Dictionary in story.units.ones:
		if o.role == "fan":
			o.goal = _v3(at)
	run.wave -= delta
	if run.wave <= 0.0 and run.waves > 0:
		run.wave = 17.0
		run.waves -= 1
		for k in 2 + run.count % 2:
			for t in 20:
				var to := at + Vector2.from_angle(randf() * TAU) * randf_range(13.0, 20.0)
				if Roads.can_stand(to):
					story.units.add("fan", _v3(to), 0.0, "", [], "wave")
					break
		run.count += 1
	var p := Places.at(s.to)
	if at.distance_to(Roads.flat(p)) < 8.0:
		done()


func _begin_tail(s: Dictionary) -> void:
	var from := Roads.near_free(Roads.flat(Places.at(s.from)), 8)
	var a := Vector3(from.x + 0.5, 0.14, from.y + 0.5) if from != Roads.NONE else Places.at(s.from)
	_hire(s.who, a, People.PHONE)
	run.marks = [[a, "person", Citizens.one(s.who).name]]
	run.off = 0.0
	run.close = 0.0
	run.moving = false


func _tick_tail(s: Dictionary, delta: float) -> void:
	var at: Vector2 = story.people.at_of(s.who)
	var d := gap(_v3(at))
	if not run.moving:
		if d < 32.0:
			run.moving = true
			var to := Roads.flat(Places.at(s.to))
			if at.distance_to(to) > 75.0:
				to = _pave(at + (to - at).normalized() * 75.0)
			if not story.people.send(s.who, to, false, People.HANDS):
				story.people.send(s.who, _pave(at + Vector2(40, 30)), false, People.HANDS)
			run.marks = []
			run.tail = s.who
			run.note = "Reste entre 6 et 40 mètres"
			tell_live()
		return
	run.off = run.off + delta if d > 44.0 else 0.0
	run.close = run.close + delta if d < 5.0 else maxf(0.0, run.close - delta * 0.5)
	if run.off > 7.0:
		fail("Perdu de vue.")
	elif run.close > 1.6:
		story.tell("bubble", [s.who, Citizens.says(s.who, Gigs.SAID.tail)])
		fail("Repéré.")
	elif story.people.arrived(s.who):
		done()


func _begin_catch(s: Dictionary) -> void:
	var p := Roads.near_free(Roads.flat(Places.at(s.at)), 8)
	var a := Vector3(p.x + 0.5, 0.14, p.y + 0.5) if p != Roads.NONE else Places.at(s.at)
	_hire(s.who, a, People.PHONE)
	run.marks = [[a, "person", Citizens.one(s.who).name]]
	run.flees = 0.0


func _tick_catch(s: Dictionary, delta: float) -> void:
	var at: Vector2 = story.people.at_of(s.who)
	var p := _v3(at)
	var id := near(p, 2.0, true)
	if id != 0:
		story.people.does(story.people.slot(s.who), People.HANDS, 6.0)
		story.tell("bubble", [s.who, Citizens.says(s.who, Gigs.SAID.catch)])
		done()
		return
	var d := gap(p)
	run.flees -= delta
	if d < 15.0 and (run.flees <= 0.0 or story.people.arrived(s.who)):
		run.flees = 6.0
		var from := Roads.flat(story.peer_pos(near(p, 30.0) if near(p, 30.0) != 0 else someone()))
		var way := (at - from).normalized()
		for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 2.2]:
			var to := _pave(at + way.rotated(turn) * 46.0)
			if to.distance_to(from) > d and story.people.send(s.who, to, true, People.IDLE):
				break
	if int(run.get("shown", 0)) != int(Time.get_ticks_msec() / 400):  # the mark runs with them
		run.shown = int(Time.get_ticks_msec() / 400)
		run.marks = [[p, "person", Citizens.one(s.who).name]]
		tell_live()


func _begin_bring(s: Dictionary) -> void:
	var lane: Array = story.lane_near(Roads.flat(Places.at(s.from)))
	var id: int = story.bring_car(s.car, ["#c9ced6", "#7a8f6a", "#b85a4a", "#5a6f9a"][randi() % 4], Vector3(lane[0].x, 0.05, lane[0].y), lane[1])
	run.car = id
	run.lent = true
	run.marks = [[Vector3(lane[0].x, 0.05, lane[0].y), "car", ""]]
	run.slow = s.get("slow", 0.0)
	run.note = "Chocs : 0 sur %d" % s.bumps


func _tick_bring(s: Dictionary, delta: float) -> void:
	var c: Car = story.car(run.car)
	if c == null:
		fail("La voiture a disparu.")
		return
	if not run.get("aboard", false):
		return
	if s.has("slow") and absf(c.speed) > s.slow + 1.0:
		run.fast = run.get("fast", 0.0) + delta
		if run.fast > 1.5:
			run.fast = 0.0
			_fault("Trop vite")
			return
	else:
		run.fast = 0.0
	var gap_left := Roads.flat(c.global_position).distance_to(Roads.flat(Places.at(s.to)))
	if gap_left < 10.0 and absf(c.speed) < 1.6 and not story.heat.hunting():
		done()
	elif gap_left < 10.0 and story.heat.hunting() and run.note != "Sème-les d'abord":
		run.note = "Sème-les d'abord"
		tell_live()


func _begin_rob(s: Dictionary) -> void:
	var seed_of: int = hash(story.model.state.gig) & 0xffff
	run.seed = seed_of
	var door: String = HOUSES[s.house] if HOUSES[s.house] != "" else "home:%d" % (seed_of % 75)
	run.door = door
	run.need = s.need
	run.inside = false
	run.marks = [[Places.at(door), "goal", ""]]
	run.uses = [[Places.at(door), 3.2, "rob", 0, "E : crocheter la serrure"]]


# Told by crime.gd: out again, with that much in the bag.
func robbed(worth: int, need: int) -> void:
	if run.get("do", "") != "rob":
		return
	if worth >= need:
		done()
	else:
		fail("%d € de butin : il en fallait %d." % [worth, need])


func _begin_spray(s: Dictionary) -> void:
	run.walls = range(s.spots.size())
	run.need = s.spots.size()
	_show_walls(false)


func _show_walls(told := true) -> void:
	run.marks = []
	run.uses = []
	for k: int in run.walls:
		var at := Places.at(run.s.spots[k])
		run.marks.append([at, "goal", ""])
		run.uses.append([at, 3.4, "game", k, "E : repeindre ce mur"])
	if told:
		tell_live()


func _begin_fire(s: Dictionary) -> void:
	run.fires = []
	for k in s.spots.size():
		run.fires.append([Places.at(s.spots[k]), k, 3])
	run.need = s.spots.size()
	run.left = float(s.seconds)
	_show_fires()


func _show_fires() -> void:
	run.marks = []
	run.uses = []
	for f: Array in run.fires:
		run.marks.append([f[0], "danger", ""])
		run.uses.append([f[0], 3.6, "fire", f[1], "E : éteindre"])


func _douse(k: int, id: int) -> void:
	for f: Array in run.fires.duplicate():
		if f[1] == k and near(f[0], 6.0) != 0:
			f[2] -= 1
			story.tell("fx", ["foam", f[0]])
			if f[2] <= 0:
				run.fires.erase(f)
				run.count += 1
				story.count("fires", 1, id)
			if run.fires.is_empty():
				done()
				return
	_show_fires()
	tell_live()


func _begin_shoot(s: Dictionary) -> void:
	var p := Roads.near_free(Roads.flat(Places.at(s.at)), 8)
	var a := Vector3(p.x + 0.5, 0.14, p.y + 0.5) if p != Roads.NONE else Places.at(s.at)
	_hire(s.who, a, [People.PHONE, People.IDLE, People.TALK][randi() % 3], Places.facing(s.at))
	run.marks = [[a, "person", Citizens.one(s.who).name]]
	run.shoot = s.who


func _begin_ask(s: Dictionary) -> void:
	run.asked = []
	run.need = 4
	run.clues = []
	for k in 4:
		var p := Roads.near_free(Roads.flat(Places.at(s.spots[k])), 8)
		var a := Vector3(p.x + 0.5, 0.14, p.y + 0.5) if p != Roads.NONE else Places.at(s.spots[k])
		_hire(s.who[k], a, People.IDLE, Places.facing(s.spots[k]))
		run.marks.append([a, "person", Citizens.one(s.who[k]).name])
		run.uses.append([a, 3.0, "meet", k, "E : interroger %s" % Citizens.one(s.who[k]).name])


# Three of them tell something true about the fourth.
func _asked_one(k: int, id: int) -> void:
	if k in run.asked:
		return
	run.asked.append(k)
	run.count = run.asked.size()
	var s: Dictionary = run.s
	var bad := Citizens.one(s.who[s.good])
	var words := Citizens.says(s.who[k], Gigs.SAID.alibi)
	if k != s.good:
		var n: int = range(4).filter(func(i: int) -> bool: return i != s.good).find(k)
		words = Gigs.CLUES[n] % [bad.job, bad.name.substr(0, 2), bad.temper_name][n]
	run.clues.append("%s (%s) : « %s »" % [Citizens.one(s.who[k]).name, Citizens.one(s.who[k]).job, words])
	story.tell("bubble", [s.who[k], words])
	story.count("talks", 1, id)
	run.marks = []
	run.uses = []
	for i in 4:
		if not i in run.asked:
			var a := _v3(story.people.at_of(s.who[i]))
			run.marks.append([a, "person", Citizens.one(s.who[i]).name])
			run.uses.append([a, 3.0, "meet", i, "E : interroger %s" % Citizens.one(s.who[i]).name])
	run.note = "\n".join(run.clues.map(func(c: String) -> String: return c.get_slice(" : ", 0) + " : " + c.substr(c.find("«"))))
	if run.asked.size() == 4:
		run.naming = true
		story.tell("choose", [run.clues, s.who])
	tell_live()


func _begin_rally(s: Dictionary) -> void:
	run.need = s.points.size() - 1
	run.k = 0
	run.start = 0.0
	run.marks = [[Places.at(s.points[0]), "goal", ""]]
	run.note = "Présente-toi au départ, en voiture"


func _tick_rally(s: Dictionary, delta: float) -> void:
	var p := Places.at(s.points[run.k])
	if run.k == 0:
		var id := near(p, 14.0)
		if id == 0 or not driving(id) or story.peer_speed(id) > 2.5 and run.start <= 0.0:
			run.start = 0.0
			return
		if run.start <= 0.0:
			run.start = 3.6 if not story.autoplay else 0.2
			story.tell("countdown", [3])
			var flat: Array = s.points.map(func(n: String) -> Vector2: return Roads.flat(Places.at(n)))
			for r in s.rivals:
				var lane: Array = story.lane_near(flat[0] + Vector2(0, 7.0 * (r + 1)))
				story.units.send("rival", lane[0], 0, flat.slice(1), 0.0)
		run.start -= delta
		if run.start <= 0.0:
			for v: Dictionary in story.units.vans:
				if v.on and v.role == "rival":
					v.top = 13.2 + 0.35 * s.get("level", 0) + randf() * 1.2
			run.k = 1
			run.note = ""
			run.frozen = false
			_show_points(s)
			tell_live()
		return
	var me := near(p, 10.0)
	if me != 0 and driving(me):
		run.k += 1
		run.count = run.k - 1
		story.tell("sound", ["choice", p])
		if run.k >= s.points.size():
			done()
			return
		_show_points(s)
		tell_live()
	for v: Dictionary in story.units.vans:
		if v.on and v.role == "rival" and v.at_point >= v.points.size():
			fail("Quelqu'un est arrivé avant toi. Il s'excuse, d'ailleurs.")
			return


func _begin_seek(s: Dictionary) -> void:
	run.beep = Places.at(s.at)
	var about := Places.at(s.at.get_slice("~", 0))
	run.marks = [[about, "zone", ""]]
	run.uses = [[run.beep, 2.4, "found", 0, "E : fouiller ici"]]


# --- everywhere: what the host tells ---

func told(kind: String, args: Array) -> bool:
	match kind:
		"quest":
			if live.get("do", "") != args[0].get("do", "") or live.get("title", "") != args[0].get("title", ""):
				story.ui.drop_game(0, 100000)
			live = args[0]
			_draw_marks()
			story.ui.state_changed()
		"mission":
			story.ui.big(args[0], ("Avec " + Folk.person(args[1]).name) if args[1] != "" and Folk.person(args[1]).name != "" else "Contrat")
			Sound.play("star", -8.0)
		"quest_done":
			story.ui.big("Mission accomplie" if not args[2] else "Contrat tenu", "%s%s" % [args[0], "   +%d €" % args[1] if args[1] > 0 else ""])
			Sound.play("mission_done", -5.0)
		"free_mode":
			story.ui.big("MODE LIBRE", "L'histoire est finie, pas la ville. Tout est ouvert, rien n'est obligé, et la Brigade est rentrée chez elle.")
		"quest_failed":
			story.ui.drop_game(0, 100000)
			story.ui.big("Contrat perdu" if args[3] else "Raté", "%s\n%s %s" % [args[0], args[1], args[2]])
			Sound.play("mission_failed", -5.0)
		"message":
			Sound.play("phone_message", -5.0)
			var from: String = Folk.title(args[0])
			story.ui.toast(args[1] if from == "" else "%s : %s" % [from, args[1]], "phone" if from != "" else "star")
			if args.size() > 3 and from != "" and not story.scene_on():
				Voices.say(args[0], args[1])
		"choose":
			story.ui.open_accuse(args[0], args[1])
		"countdown":
			story.ui.countdown(args[0])
		"game":
			story.ui.open_game(args[0], args[1], args[2], args[3])
		"left_thing":
			var node := Car.thing(args[0])
			if node != null:
				_holder.add_child(node)
				node.global_position = args[1] + Vector3(0.4, 0.05, 0.3)
				_light_thing(node)
				story.get_tree().create_timer(90.0).timeout.connect(node.queue_free)
		"painted_wall":
			_paint_wall(args[0], args[1], args[2])
		"bubble_car":
			var c: Car = story.car(args[0])
			if c != null:
				var p := Citizens.one(args[2])
				story.speak_up(c, p.voice, args[1], p.tone, p.pitch, 2.3)
		_:
			return false
	return true


# E, for this player, on what the step wants: {} when nothing is near.
func interaction(at: Vector3, ahead: Vector3) -> Dictionary:
	if live.is_empty() or story.ride != null:
		return {}
	if live.get("who", "") != "" and story.friends.near(at, ahead, 3.2) == live.who:
		return {"kind": "quest", "what": "meet" if live.do == "meet" else "talk", "k": 0, "text": "E : parler à %s" % Folk.person(live.who).name}
	if live.get("folk", -1) >= 0:
		var node: Node3D = story.figure(live.folk)
		if node != null and node.global_position.distance_to(at) < 3.0:
			return {"kind": "quest", "what": "meet", "k": 0, "text": "E : parler à %s" % Citizens.one(live.folk).name}
	var best := {}
	var least := INF
	for u: Array in live.get("uses", []):
		var d := (u[0] as Vector3).distance_to(at)
		if d < u[1] and d < least:
			least = d
			best = {"kind": "quest", "what": u[2], "k": u[3], "text": u[4]}
	if not best.is_empty():
		return best
	if live.do == "guard":
		for o: Dictionary in story.units.ones:
			if o.role == "fan" and o.stun <= 0.0 and o.at.distance_to(at) < 2.6:
				return {"kind": "quest", "what": "shoo", "k": o.id, "text": "E : écarter poliment"}
	if live.do == "shoot" and not story.arms.photo_mode():
		var node: Node3D = story.figure(live.shoot)
		if node != null and node.global_position.distance_to(at) < 22.0:
			return {"kind": "camera", "text": "E : sortir l'appareil photo"}
	return {}


# Where a mark shows for this player: in another land, it is the way there that counts.
func seen_at(p: Vector3) -> Vector3:
	var there: String = story.land_of(p)
	if there == story.land:
		return p
	if story.land == "underground":
		return Places.at("u_door")
	if there == "underground" and story.land == "ville":
		return Places.at("underground")
	return p


# Tens of metres of light where one has to go.
func _draw_marks() -> void:
	for b in _beams:
		b.queue_free()
	_beams.clear()
	for m: Array in live.get("marks", []):
		var node := beam_of(m)
		_holder.add_child(node)
		_beams.append(node)
	var kept := {}
	for t: Array in live.get("things", []):
		kept[t[2]] = true
		if not _things.has(t[2]) or not is_instance_valid(_things[t[2]]) or _things[t[2]].get_meta("thing") != t[0]:
			if _things.has(t[2]) and is_instance_valid(_things[t[2]]):
				_things[t[2]].queue_free()
			var node := _a_thing(t[0])
			if node == null:
				continue
			node.set_meta("thing", t[0])
			_holder.add_child(node)
			_things[t[2]] = node
			if node is MeshInstance3D:
				_light_thing(node, t[1])
		_things[t[2]].global_position = t[1] + (Vector3.ZERO if t.size() > 3 else Vector3.UP * 0.7)
		if t.size() > 3:
			_things[t[2]].rotation.y = t[3]
	for k: Variant in _things.keys():
		if not kept.has(k):
			if is_instance_valid(_things[k]):
				_things[k].queue_free()
			_things.erase(k)
	var burning := {}
	for f: Array in live.get("fires", []):
		burning[f[1]] = true
		if not _flames.has(f[1]):
			_flames[f[1]] = _flame()
			_holder.add_child(_flames[f[1]])
			_flames[f[1]].global_position = f[0]
		_flames[f[1]].scale = Vector3.ONE * (0.4 + 0.3 * f[2])
	for k: Variant in _flames.keys():
		if not burning.has(k):
			_flames[k].queue_free()
			_flames.erase(k)


# Something to look for or to see: a thing of the town, or "tete:<thing>:<colour>", what someone wears on their head.
static func _a_thing(name: String) -> Node3D:
	if name.begins_with("tete:"):
		return Wear.loose(name.get_slice(":", 1), Color(name.get_slice(":", 2)))
	var node := Car.thing(name)
	if name == "neocafe":  # its sign, and something to bump into
		var sign := Label3D.new()
		sign.text = "NÉO-CAFÉ   0,10 €"
		sign.font_size = 96
		sign.pixel_size = 0.0025
		sign.outline_size = 0
		sign.modulate = Color(0.55, 0.92, 1.0)
		sign.position = Vector3(0, 2.84, 0.402)
		node.add_child(sign)
		var body := StaticBody3D.new()
		body.collision_layer = 1 | 32
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(2.5, 1.1, 0.72)
		shape.position.y = 0.55
		body.add_child(shape)
		node.add_child(body)
	elif name == "caisse":  # a closed one
		var box := StaticBody3D.new()
		box.collision_layer = 1 | 32
		var whole := CollisionShape3D.new()
		whole.shape = BoxShape3D.new()
		(whole.shape as BoxShape3D).size = Vector3(1.38, 2.2, 1.08)
		whole.position.y = 1.1
		box.add_child(whole)
		node.add_child(box)
	elif name == "caisse0":  # what is written on it, and its three walls
		for w: Array in [["NÉOTRONIQUE — TYPE 0", 0.0024, Vector3(0, 2.71, 0.768), 0.0], ["HAUT — BAS — L'AUTRE HAUT", 0.0016, Vector3(0, 2.5, 0.768), 0.0],
				["NÉOTRONIQUE\nTYPE 0", 0.0026, Vector3(-0.864, 1.78, 0), -PI / 2.0], ["NÉOTRONIQUE\nTYPE 0", 0.0026, Vector3(0.864, 1.78, 0), PI / 2.0]]:
			var words := Label3D.new()
			words.text = w[0]
			words.font_size = 64
			words.pixel_size = w[1]
			words.outline_size = 0
			words.modulate = Color(0.2, 0.12, 0.1)
			words.position = w[2]
			words.rotation.y = w[3]
			node.add_child(words)
		var walls := StaticBody3D.new()
		walls.collision_layer = 1 | 32
		for w: Array in [[Vector3(1.78, 2.5, 0.12), Vector3(0, 1.25, -0.7)], [Vector3(0.12, 2.5, 1.42), Vector3(-0.85, 1.25, 0)], [Vector3(0.12, 2.5, 1.42), Vector3(0.85, 1.25, 0)]]:
			var wall := CollisionShape3D.new()
			wall.shape = BoxShape3D.new()
			(wall.shape as BoxShape3D).size = w[0]
			wall.position = w[1]
			walls.add_child(wall)
		node.add_child(walls)
	return node


# One mark, [where, kind, label]: a column of light, a ring on the ground, and what it says.
func beam_of(m: Array) -> Node3D:
	var color: Color = COLORS.get(m[1], Color(1, 0.82, 0.25, 1))
	var node := Node3D.new()
	node.set_meta("at", m[0])
	node.set_meta("kind", m[1])
	var next: bool = m[1] == "next"
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.0 if next else 0.55
	tube.bottom_radius = 0.55 if not m[1] == "zone" else 14.0
	if m[1] == "zone":
		tube.top_radius = 14.0
	tube.height = 26.0 if not next and m[1] != "zone" else 3.0
	tube.radial_segments = 14
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	beam.mesh = tube
	beam.position.y = tube.height / 2.0
	beam.material_override = _glow(Color(color, 0.2 if m[1] != "zone" else 0.09))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.scale.y = 0.04 if m[1] == "calm" else 1.0  # a place where one is left alone: the ring says enough
	node.add_child(beam)
	if m[1] != "zone":
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.72
		torus.outer_radius = 0.9
		torus.rings = 20
		torus.ring_segments = 4
		ring.mesh = torus
		ring.position.y = 0.06
		ring.name = "Ring"
		var look := _glow(Color(color, 0.75))
		look.blend_mode = BaseMaterial3D.BLEND_MODE_MIX  # light added to a pale floor is only white
		ring.material_override = look
		node.add_child(ring)
	if m.size() > 2 and m[2] != "":
		var label := Label3D.new()
		label.text = m[2]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = 0.0009
		label.font_size = 40
		label.outline_size = 12
		label.modulate = color.lightened(0.4)
		label.position.y = 2.9 if m[1] != "calm" else 1.9
		node.add_child(label)
	return node


static func _glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_fog = true
	m.albedo_color = color
	return m


# A little fire: three crossed tongues that dance.
func _flame() -> Node3D:
	var out := Node3D.new()
	for k in 3:
		var one := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.42 - 0.1 * k
		cone.height = 1.3 - 0.3 * k
		cone.radial_segments = 7
		cone.rings = 1
		one.mesh = cone
		one.position = Vector3(0, cone.height / 2.0, 0)
		one.material_override = _glow([Color(1.0, 0.35, 0.05, 0.55), Color(1.0, 0.6, 0.1, 0.6), Color(1.0, 0.9, 0.5, 0.7)][k])
		out.add_child(one)
	return out


# The things one picks up are lit as their place is.
func _light_thing(node: Node3D, at := Vector3.INF) -> void:
	if node.has_method("light") or not node is MeshInstance3D:
		return
	Car.light_thing(node, story.place(), at if at != Vector3.INF else node.global_position)


const TAGS := ["ELLES DANSENT", "74", "LIBRE", "BIP", "NUIT BLANCHE", "PAS UN ROBOT", "FAIT MAIN", "CLIGNEZ", "JE VOTE WIFI", "DÉSOLÉ POUR LE MUR"]

# On the wall behind the spot, big and bright.
func _paint_wall(at: Vector3, yaw: float, n: int) -> void:
	var way := Vector3(sin(yaw), 0, cos(yaw))
	var eye := at + Vector3.UP * 1.6
	var hit: Dictionary = story.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + way * 5.0, 1 | 32))
	var tag := Label3D.new()
	tag.text = TAGS[n % TAGS.size()]
	tag.font_size = 120
	tag.pixel_size = 0.0085
	tag.outline_size = 34
	tag.modulate = Color.from_hsv(fmod(n * 0.37, 1.0), 0.75, 1.0)
	tag.outline_modulate = Color.from_hsv(fmod(n * 0.37 + 0.45, 1.0), 0.9, 0.35)
	tag.double_sided = false
	_holder.add_child(tag)
	if hit.is_empty():
		tag.global_position = eye + way * 1.2
		tag.rotation.y = yaw + PI
	else:
		tag.global_position = hit.position + hit.normal * 0.04 + Vector3.UP * 0.2
		tag.look_at(tag.global_position - hit.normal, Vector3.UP)
	tag.rotate_object_local(Vector3.FORWARD, 0.09 * (1 if n % 2 == 0 else -1))


func show(delta: float) -> void:
	if live.get("left", -1.0) > 0.0 and not story.scene_on():
		live.left = maxf(0.0, live.left - delta)
	var t := Time.get_ticks_msec() / 1000.0
	var eye: Vector3 = story.ear()
	for b in _beams:
		var at: Vector3 = seen_at(b.get_meta("at"))
		b.global_position = at
		var there: bool = story.land_of(at) == story.land and not story.scene_on()
		b.visible = there
		if b.has_node("Ring"):
			b.get_node("Ring").scale = Vector3.ONE * (1.0 + 0.12 * sin(t * 4.0))
		if b.get_child(0) is MeshInstance3D and b.get_meta("kind") != "zone":
			b.get_child(0).visible = eye.distance_to(at) > 5.0
	for k: Variant in _things:
		if is_instance_valid(_things[k]) and k is int:  # not the decor
			_things[k].rotation.y = t * 1.6
	for k: Variant in _flames:
		for c in _flames[k].get_child_count():
			var one: Node3D = _flames[k].get_child(c)
			one.scale = Vector3(1.0 + 0.14 * sin(t * 9.0 + c * 2.0 + int(k)), 1.0 + 0.25 * sin(t * 12.0 + c * 1.7 + int(k) * 2.0), 1.0 + 0.14 * cos(t * 8.0 + c))
			one.rotation.y = t * (2.0 + c)
	if live.has("tail"):
		pass
	if live.has("beep"):
		_next_beep -= delta
		if _next_beep <= 0.0:
			var d := eye.distance_to(live.beep)
			_next_beep = clampf(d * 0.055, 0.14, 2.2)
			if d < 60.0:
				Sound.play("choice", lerpf(-4.0, -22.0, clampf(d / 60.0, 0.0, 1.0)))
