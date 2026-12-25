extends RefCounted
# The director of the town. When nothing has happened for a while, something does, close to the players: a bag is
# snatched, a small robot is lost, a car won't start, a parade goes by, the lights go out... Nobody has to join in; one
# looks away and it ends by itself. Also here: what draws the Brigade's eye to a robot in the street, and the gang that
# comes for a broken promise (hunt). The host decides and tells everyone `now`; every machine shows it.

const Car := preload("res://scripts/histoire/car.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Goods := preload("res://scripts/histoire/goods.gd")
const People := preload("res://scripts/histoire/people.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Scenes := preload("res://scripts/histoire/scenes.gd")
const Sound := preload("res://scripts/sound.gd")

const FROM := 300000  # the tokens of its mini-games
const QUIET := [55.0, 120.0]  # seconds without anything before something happens
# kind: [how often, from this hour, to this one (over 24: the next morning), how long it lasts, does it ask for something?]
const KINDS := {
	"vol": [3, 8, 24, 70.0, true], "robot": [2, 7, 23, 170.0, true], "panne": [2, 6, 25, 150.0, true], "defile": [2, 10, 23, 75.0, false],
	"duel": [2, 13, 26, 90.0, true], "colis": [2, 8, 21, 60.0, true], "patrouille": [2, 8, 26, 80.0, false], "courant": [2, 21, 29, 80.0, true],
	"pluie": [1, 0, 24, 160.0, false], "rouge": [2, 22, 29, 80.0, true], "cadeau": [3, 0, 24, 140.0, true], "rdv": [3, 9, 26, 180.0, true],
	"casse": [2, 9, 27, 120.0, true], "vedette": [2, 9, 23, 80.0, true], "poules": [1, 7, 21, 100.0, true],
}
const PARADES := ["de la Fête de la Vis", "de la Journée mondiale du Grille-pain", "des quarante ans de la grande roue", "du carnaval d'à côté, qui s'est trompé de rue", "des gens qui ont retrouvé leurs clés", "de l'Amicale des Moustaches", "pour la réouverture du rond-point"]
const ROBOTS := ["un aspirateur fugueur", "une balance vexée", "un réveil en retard", "une cafetière qui voulait voir la mer", "un robot tondeuse allergique à l'herbe"]
const TALK := [13.0, 24.0]  # seconds between two things said by someone one passes
# What is said then, by the voices that say it (citizens.gd, VOICES): whoever is cast for it has one of these.
const VICTIMS := {  # [when it happens, once they have their bag back]
	"rue_f1": ["AU VOLEUR ! Mon sac ! Il y a mon goûter dedans !", "Mon goûter ! Vous êtes quelqu'un de bien !"], "rue_f3": ["Rendez-moi ça ! Ma tante est dedans ! En photo !", "Ma tante vous remercie. Elle sourit. Enfin, sur la photo."],
	"rue_m3": ["Mon sac ! Il est moche, mais c'est le MIEN !", "Mon sac ! Toujours aussi moche ! Merci, vraiment."],
}
const THIEVES := {"rue_m0": ["D'accord, d'accord ! Je le rangeais !"], "rue_f2": ["C'était un test. Vous avez réussi."], "rue_m1": ["Il était trop lourd, de toute façon."]}
const OWNERS := {"rue_m3": ["Mon petit ! Il a maigri !"], "rue_f0": ["Il vous a parlé de moi ? En bien ?"], "rue_f3": ["Je croyais qu'il était parti pour quelqu'un d'autre."]}
const DRIVERS := {  # [what is wrong with the car, still wrong, it starts again]
	"rue_m1": ["Je l'ai vexée au feu rouge.", "Maintenant, elle fait « clac » en deux tons.", "ELLE REPART ! Vous avez dit quoi à l'oreille du carburateur ?"], "rue_f0": ["Elle fait « clac », puis elle fait « non ».", "Elle a toussé. C'est bon signe ? Non ?", "Elle ronronne ! Vous êtes un ange ! Avec du cambouis !"],
	"rue_m2": ["J'ai mis de l'eau gazeuse. C'était une erreur ?", "Il y avait de la fumée blanche. Maintenant, elle est noire. On avance ?", "Elle marche ! Mieux qu'avant ! Avant, elle ne marchait pas !"],
}
const PARADERS := {"rue_m0": ["Encore quelqu'un ! On manque de moustaches !"], "rue_f2": ["Suivez le mouvement ! Personne ne le connaît !"]}
const DANCERS := {"rue_m0": ["Toi. Oui, toi. Tu danses, ou tu regardes ?"], "rue_f2": ["On m'appelle le Genou de Feu. Viens."], "rue_m2": ["Le trottoir est à qui le secoue !"]}
const FANS := {"rue_f2": ["La voix du GPS ! C'est %s !"], "rue_m0": ["Je rêve ! C'est %s ! La voix du GPS !"]}
const STARS := {"rue_f1": ["Mon profil ! Le gauche ! LE GAUCHE !"], "rue_m1": ["Pas de photo ! ... Une seule. Bon, trois."]}
const PATROL := {  # the two agents on their round
	"agent": ["Rien à signaler. C'est suspect.", "Tu as vu ce lampadaire ? Il nous regarde.", "Hier, j'ai contrôlé ma machine à laver. Elle a avoué."], "agente": ["Un grille-pain, ça se reconnaît au regard.", "Reste sur tes gardes. Et sur ton trottoir."],
}
const HEY := {"agent": ["HÉ ! Votre amie, là. Elle fait « bzz » quand elle marche !"]}
const TELLS := ["Allô, la Brigade ? Il y a un grille-pain en robe.", "Dites, votre amie... elle ronronne ?", "Je ne veux pas d'ennuis, mais elle a dit « mise à jour ».", "Ses oreilles bougent. J'appelle quelqu'un."]

var story: Node3D
var now := {}  # {kind, title, text, left, marks [[place or inhabitant or "u<id>", kind, label]], uses [[place or inhabitant, reach, what, text]], things [[model, where]]}
var _run := {}  # host: what only it needs: the people, the units, the phase
var _next := 70.0
var _last: Array[String] = []
var _told := 0.0
var _token := FROM
var _red_day := -1
var _bold := 0.0  # how long a robot has been walking about undisguised
var _talk := 9.0
var _shown := ""
var _gang: Array[int] = []  # those who came for a broken promise
var _gang_left := 0.0
var _nodes: Array[Node3D] = []
var _beams: Array[Node3D] = []
var _beat := 0.0
var _rng := RandomNumberGenerator.new()


func setup(of: Node3D) -> void:
	story = of
	_rng.randomize()


func catch_up(id: int) -> void:
	if not now.is_empty():
		story.tell("event", [now], id)
		if now.kind in ["courant", "rouge"]:
			story.tell("dark" if now.kind == "courant" else "red", [1.0], id)


# --- host: when ---

func tick(delta: float) -> void:
	if story.scene_on():
		return
	_call_off(delta)
	if not now.is_empty():
		_go_on(delta)
		return
	var calm: bool = story.heat.stars == 0 and not story.crime.inside() and not story.jobs.in_office() and story.quest.run.get("left", -1.0) <= 0.0
	_suspicion(delta)
	if calm:
		_small_talk(delta)
	if not calm or not story.eyes().any(func(e: Vector3) -> bool: return story.land_of(e) == "ville" and not story.town.room_at(e) in ["flat", "casino", "bureau"]):
		_next = maxf(_next, 25.0)
		return
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(QUIET[0], QUIET[1])
		if not story.autoplay:
			_pick()


func _pick() -> void:
	var id := _outside()
	if id == 0:
		return
	var h: float = story.hour()
	var bag := []
	for kind: String in KINDS:
		var how: Array = KINDS[kind]
		var there: bool = h >= how[1] and h < how[2] or h + 24.0 < how[2]
		if not there or kind in _last or how[4] and not story.quest.run.is_empty() or not _fits(kind, id):
			continue
		for n in how[0]:
			bag.append(kind)
	bag.shuffle()
	for kind: String in bag:
		if begin(kind, id):
			return


func _outside() -> int:
	var all: Array = story.peers.keys().filter(func(id: int) -> bool:
		return story.peer_pos(id) != Vector3.INF and not story.is_out(id) and story.land_of(story.peer_pos(id)) == "ville" and story.town.room_at(story.peer_pos(id)) == "")
	return all[_rng.randi() % all.size()] if not all.is_empty() else 0


func _fits(kind: String, id: int) -> bool:
	var s: Dictionary = story.model.state
	match kind:
		"patrouille":
			return story.model.has_brigade()
		"pluie":
			return not story.show_winter
		"cadeau":
			return story.show_winter
		"rouge":
			return s.done.size() >= 6 and _red_day != s.day and story.car_of(id) == null
		"casse":
			return s.done.size() >= 3 and not story.model.player(story.name_of(id)).arms.is_empty()
		"rdv":
			return not _dear(id).is_empty()
		"panne":
			return _stopped_car(story.peer_pos(id)) != null
		"vedette", "poules":
			return story.car_of(id) == null
	return true


# Host: this happens now, near that one. False: no room for it.
func begin(kind: String, id: int) -> bool:
	now = {"kind": kind, "title": "", "text": "", "left": KINDS[kind][3], "marks": [], "uses": [], "things": []}
	_run = {"for": id, "folk": [], "units": [], "phase": 0, "t": 0.0}
	if not call("_begin_" + kind, id):
		_clean()
		now = {}
		return false
	_last.append(kind)
	if _last.size() > 5:
		_last.pop_front()
	_tell()
	return true


func _go_on(delta: float) -> void:
	now.left -= delta
	_run.t += delta
	_told -= delta
	if _told <= 0.0:
		_tell()
	if has_method("_tick_" + now.kind):
		call("_tick_" + now.kind, delta)
		if now.is_empty():
			return
	if now.left <= 0.0:
		if has_method("_late_" + now.kind):
			call("_late_" + now.kind)
		if not now.is_empty():
			end("")


# words: what the corner of the screen says. sum: euros. good: does the town think better of them?
func end(words: String, sum := 0, xp := 0, good := false) -> void:
	_clean()
	now = {}
	_run = {}
	if words != "":
		story.tell("toast", [words, "star" if sum > 0 or xp > 0 else ""])
	if sum != 0 or xp > 0:
		story.gain(sum, xp)
	if good:
		story.model.state.rep.ville += 1
		story.count("helped", 1)
	story.tell("event", [{}])
	_next = _rng.randf_range(QUIET[0], QUIET[1])


func _clean() -> void:
	for k: int in _run.get("folk", []):
		if not k in story.quest._hired:
			story.people.let_go(k)
	for id: int in _run.get("units", []):
		var o: Dictionary = story.units.by_id(id)
		if not o.is_empty():
			story.units.remove(o)
	if _run.has("who"):
		story.tell("sent", [_run.who, "", ""])
	if now.get("kind", "") == "courant":
		story.tell("dark", [0.0])
	elif now.get("kind", "") == "rouge":
		story.tell("red", [0.0])
	elif now.get("kind", "") == "pluie":
		story.weather.rain = 0.0
		story.weather.dark = 0.0


func _tell() -> void:
	_told = 2.5
	story.tell("event", [now])


# --- places and people (host) ---

# On a pavement, that far from there; INF when there is none.
func _spot(p: Vector3, from: float, to: float) -> Vector3:
	for n in 40:
		var q := Roads.flat(p) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(from, to)
		var side: Vector2 = Roads.pavement(q)[1]
		var d := side.distance_to(Roads.flat(p))
		if d > from * 0.7 and d < to * 1.35 and Roads.can_stand(side):
			return Vector3(side.x, 0.14, side.y)
	return Vector3.INF


# A little ahead of those who drive.
func _around(id: int) -> Vector3:
	var p: Vector3 = story.peer_pos(id)
	var yaw: float = story.peer_yaw(id)
	return p + Vector3(sin(yaw), 0, cos(yaw)) * minf(60.0, story.peer_speed(id) * 4.0)


# Someone who was not in the street. says: a table of lines by voice, when they have something to say.
func _somebody(at: Vector3, what := People.IDLE, yaw := 0.0, says := {}) -> int:
	var voice: String = _any(says.keys()) if not says.is_empty() else ""
	for n in 30:
		var k := _rng.randi() % Citizens.MANY
		if voice != "":
			k = Citizens.with_voice(k, [voice])
		if story.people.slot(k) < 0 and not Citizens.one(k).body.begins_with("agent"):
			if story.people.hire(k, Roads.flat(at), what, yaw) < 0:
				return -1
			_run.folk.append(k)
			return k
	return -1


func _says(k: int, text: String) -> void:
	story.tell("bubble", [k, text])


# What they have to say of a table by voice.
func _line(k: int, says: Dictionary, n := 0) -> String:
	return says.get(Citizens.one(k).voice, says.values()[0])[n]


func _any(list: Array) -> Variant:
	return list[_rng.randi() % list.size()]


func _name(k: int) -> String:
	return Citizens.one(k).first


func _far(id: int, k: int) -> float:
	return Roads.flat(story.peer_pos(id)).distance_to(story.people.at_of(k))


# The player on foot nearest to that inhabitant: [who, metres].
func _nearest(k: int) -> Array:
	var best := [0, INF]
	for id: int in story.peers:
		if story.peer_pos(id) != Vector3.INF and not story.is_out(id) and _far(id, k) < best[1]:
			best = [id, _far(id, k)]
	return best


func _give_up(far: float) -> void:
	now.left = minf(now.left, far)


# --- a bag is snatched ---

func _begin_vol(id: int) -> bool:
	var at := _spot(_around(id), 13.0, 24.0)
	if at == Vector3.INF:
		return false
	var victim := _somebody(at, People.HANDS, 0.0, VICTIMS)
	var thief := _somebody(at + Vector3(1.0, 0, 0.6), People.IDLE, 0.0, THIEVES)
	var to := _spot(at, 60.0, 100.0)
	if victim < 0 or thief < 0 or to == Vector3.INF or not story.people.send(thief, Roads.flat(to), true):
		return false
	_run.victim = victim
	_run.thief = thief
	_says(victim, _line(victim, VICTIMS))
	now.title = "Vol à l'arraché"
	now.text = "Rattrape %s" % _name(thief)
	now.marks = [[thief, "person", ""]]
	story.tell("sound", ["whistle", at])
	return true


func _tick_vol(_delta: float) -> void:
	var thief: int = _run.thief
	var slot: int = story.people.slot(thief)
	if slot < 0:
		end("")
		return
	var close := _nearest(thief)
	if close[1] < 1.9 or story.people.walkers[slot].do == People.DOWN:
		_says(thief, _line(thief, THIEVES))
		story.people.does(slot, People.HANDS, 6.0)
		story.model.remember(_run.victim, "aide", 26)
		story.doings.after(2.6, _says.bind(_run.victim, _line(_run.victim, VICTIMS, 1)))  # once the thief has had their say
		story.tell("sound", ["pickup", story.peer_pos(maxi(1, close[0]))] if close[0] != 0 else ["pickup"])
		end("Sac rendu à %s." % _name(_run.victim), 25, 14, true)
	elif story.people.arrived(thief):
		var to := _spot(story.peer_pos(_run["for"]), 60.0, 110.0)
		if to != Vector3.INF:
			story.people.send(thief, Roads.flat(to), true)


func _late_vol() -> void:
	end("Le sac est loin. Le goûter aussi.")


# --- a small robot is lost ---

func _begin_robot(id: int) -> bool:
	var at := _spot(_around(id), 14.0, 32.0)
	var home := _spot(at, 32.0, 70.0) if at != Vector3.INF else at
	if home == Vector3.INF:
		return false
	_run.at = home
	now.title = "Robot perdu"
	now.text = "Tu entends un petit « bip » triste : ramasse-le"
	now.things = [["boulon", at]]
	now.marks = [[at, "thing", ""]]
	now.uses = [[at, 2.3, "prendre", "E : ramasser le petit robot"]]
	return true


func _use_robot(what: String, id: int) -> void:
	if what == "prendre" and _run.phase == 0:
		var owner := _somebody(_run.at, People.PHONE, 0.0, OWNERS)
		if owner < 0:
			end("Il est reparti tout seul. Il avait un rendez-vous.")
			return
		_run.phase = 1
		_run.owner = owner
		now.things = []
		now.text = "C'est %s, à %s. Ramène-le" % [_any(ROBOTS), _name(owner)]
		now.marks = [[owner, "person", ""]]
		now.uses = [[owner, 2.8, "rendre", "E : le rendre à %s" % _name(owner)]]
		story.tell("sound", ["pickup", story.peer_pos(id)])
		_tell()
	elif what == "rendre" and _run.phase == 1:
		_says(_run.owner, _line(_run.owner, OWNERS))
		story.model.remember(_run.owner, "aide", 26)
		end("Un robot retrouvé, une famille au complet.", 30, 14, true)


# --- a car that won't start ---

func _stopped_car(p: Vector3) -> Car:
	for c: Car in story.cars.values():
		if c.id >= 100 and c.id < 200 and c.riders.is_empty() and c.global_position.distance_to(p) < 75.0 and c.global_position.distance_to(p) > 9.0 and story.town.room_at(c.global_position) == "":
			return c
	return null


func _begin_panne(id: int) -> bool:
	var c := _stopped_car(story.peer_pos(id))
	if c == null:
		return false
	var by: Vector3 = c.way_out(0)
	var who := _somebody(by, People.PHONE, c.rotation.y, DRIVERS)
	if who < 0:
		return false
	_run.car = c.id
	_run.owner = who
	_says(who, _line(who, DRIVERS))
	now.title = "En panne"
	now.text = "La voiture de %s ne veut plus rien savoir" % _name(who)
	now.marks = [[by, "car", ""]]
	now.uses = [[who, 3.2, "reparer", "E : aider %s" % _name(who)]]
	return true


func _tick_panne(_delta: float) -> void:
	_run.smoke = _run.get("smoke", 0.0) - _delta
	var c: Car = story.car(_run.car)
	if c == null or not c.riders.is_empty():
		end("")
	elif _run.smoke <= 0.0:
		_run.smoke = 1.8
		story.tell("fx", ["smoke", c.global_position - c.global_basis.z * 1.7 + Vector3.UP * 0.4])


func _use_panne(_what: String, id: int) -> void:
	_game("reparation", 1 + story.model.rank("ville") / 2, "Le moteur boude. Parle-lui avec une clé de douze.", id)


func _played_panne(score: float, _id: int) -> void:
	if score < 0.5:
		_says(_run.owner, _line(_run.owner, DRIVERS, 1))
		return
	_says(_run.owner, _line(_run.owner, DRIVERS, 2))
	story.model.remember(_run.owner, "aide", 30)
	story.tell("sound", ["horn", story.car(_run.car).global_position])
	end("Voiture réparée, à la main et au charme.", 45, 16, true)


# --- a parade ---

func _begin_defile(id: int) -> bool:
	var at := _spot(_around(id), 24.0, 42.0)
	var to := _spot(at, 50.0, 90.0) if at != Vector3.INF else at
	if to == Vector3.INF:
		return false
	var way := Roads.stroll(Roads.flat(at), Roads.flat(to))
	if way.size() < 2:
		return false
	var back := (way[0] - way[1]).normalized()
	_run.to = to
	for k in 7:
		var p := Roads.flat(at) + back * 1.5 * (k / 2) + back.orthogonal() * (0.7 if k % 2 == 0 else -0.7)
		if not Roads.can_stand(p):
			p = Roads.flat(at) + back * 0.8 * k
		var who := _somebody(Vector3(p.x, 0.14, p.y), People.DANCE, 0.0, PARADERS if k == 1 else {})
		if who < 0:
			break
		story.people.send(who, Roads.flat(to), false, People.DANCE)
	if _run.folk.size() < 4:
		return false
	_run.name = _any(PARADES)
	now.head = _run.folk[0]
	now.uses = [[_run.folk[0], 5.0, "danser", "E : défiler avec eux"]]
	story.tell("toast", ["Voilà la parade %s !" % _run.name, ""])
	return true


func _tick_defile(delta: float) -> void:
	_run.next = _run.get("next", 5.0) - delta
	if _run.next > 0.0:
		return
	_run.next = _rng.randf_range(6.0, 9.0)
	var head: Vector2 = story.people.at_of(_run.folk[0])
	story.tell("fx", ["confetti", Vector3(head.x, 0.14, head.y)])
	for who: int in _run.folk:
		story.people.does(story.people.slot(who), People.DANCE, 3.2)


func _use_defile(_what: String, id: int) -> void:
	if id in _run.get("joined", []):
		return
	_run.joined = _run.get("joined", []) + [id]
	story.tell("emote", [id, "dance"])
	story.count("dances", 1, id)
	story.gain(0, 12)
	for who: int in _run.folk:
		story.model.remember(who, "danse", 8)
	_says(_run.folk[1], _line(_run.folk[1], PARADERS))


# --- someone wants to dance against you ---

func _begin_duel(id: int) -> bool:
	var at := _spot(_around(id), 9.0, 20.0)
	if at == Vector3.INF:
		return false
	var who := _somebody(at, People.DANCE, 0.0, DANCERS)
	if who < 0:
		return false
	_run.owner = who
	_says(who, _line(who, DANCERS))
	now.title = "Duel de trottoir"
	now.text = "%s te défie à la danse" % _name(who)
	now.marks = [[who, "person", ""]]
	now.uses = [[who, 3.0, "danser", "E : relever le défi"]]
	return true


func _use_duel(_what: String, id: int) -> void:
	_game("rythme:danse", 1 + story.model.rank("rue") / 2, "Duel contre %s" % _name(_run.owner), id)


func _played_duel(score: float, id: int) -> void:
	if score >= 0.5:
		_says(_run.owner, Citizens.says(_run.owner, "dance_won"))
		story.model.remember(_run.owner, "battu", 6)
		story.count("dances", 1, id)
		end("Duel gagné : le trottoir est à toi.", 30, 14)
	else:
		_says(_run.owner, Citizens.says(_run.owner, "dance_lost"))
		end("Duel perdu. Le trottoir reste neutre.", 0, 4)


# --- a parcel fell from a van ---

func _begin_colis(id: int) -> bool:
	var at := _spot(_around(id), 12.0, 28.0)
	if at == Vector3.INF:
		return false
	var best := ""
	for n in 25:
		var home := "home:%d" % (_rng.randi() % 75)
		var d := Places.at(home).distance_to(at)
		if d > 70.0 and d < 170.0:
			best = home
	if best == "":
		return false
	_run.home = best
	now.title = "Colis tombé d'une camionnette"
	now.text = "Ramasse-le"
	now.things = [["colis", at]]
	now.marks = [[at, "thing", ""]]
	now.uses = [[at, 2.3, "prendre", "E : ramasser le colis"]]
	return true


func _use_colis(_what: String, id: int) -> void:
	if _run.phase == 0:
		_run.phase = 1
		var to := Places.at(_run.home)
		now.left = 34.0 + story.peer_pos(id).distance_to(to) / 3.6
		now.things = []
		now.uses = []
		now.text = "Porte-le à l'adresse, avant que quelqu'un ne pleure"
		now.marks = [[to, "goal", ""]]
		story.tell("sound", ["pickup", story.peer_pos(id)])
		_tell()


func _tick_colis(_delta: float) -> void:
	if _run.phase == 1 and story.quest.gap(Places.at(_run.home)) < 4.5:
		story.count("parcels", 1)
		end(_any(["Colis livré. C'était une boîte pour ranger des boîtes.", "Colis livré. On t'a dit merci à travers la porte.", "Colis livré. Dedans, ça a dit « enfin »."]), 40, 14, true)


func _late_colis() -> void:
	if _run.phase == 1:
		var kept: bool = story.model.put_in_bag("nain")
		end("Trop tard : le colis est à toi. Dedans, %s." % ("un nain de jardin, dans ton sac" if kept else "de l'air de bonne qualité"))


# --- two agents on their round ---

func _begin_patrouille(id: int) -> bool:
	var at := _spot(_around(id), 26.0, 45.0)
	var to := _spot(story.peer_pos(id), 26.0, 60.0)
	if at == Vector3.INF or to == Vector3.INF or at.distance_to(to) < 25.0:
		return false
	var way := Roads.stroll(Roads.flat(at), Roads.flat(to))
	for k in 2:
		var o: Dictionary = story.units.add("client", at + Vector3(0.9 * k, 0, 0.5 * k), 0.0, ["agent-h", "agent-f"][k])
		o.path = Array(way).map(func(p: Vector2) -> Vector3: return Vector3(p.x + 0.5 * k, 0.14, p.y + 0.5 * k))
		o.fast = 1.5
		_run.units.append(o.id)
	return true


func _tick_patrouille(delta: float) -> void:
	_run.talk = _run.get("talk", 3.0) - delta
	var first: Dictionary = story.units.by_id(_run.units[0])
	if first.is_empty():
		end("")
		return
	if _run.talk <= 0.0:
		_run.talk = 9.0
		var n := _rng.randi() % 2
		story.tell("unit_says", [_run.units[n], _any(PATROL[["agent", "agente"][n]])])
	for id: int in story.peers:
		if story.car_of(id) != null or story.peer_pos(id) == Vector3.INF or story.peer_pos(id).distance_to(first.at) > 9.0 or _shows(id) == "":
			continue
		story.tell("unit_says", [first.id, HEY.agent[0]])
		story.tell("sound", ["whistle", first.at])
		story.heat.add(1, id)
		end("La Brigade a remarqué %s. Sème-la, ou change sa tenue." % Folk.person(_shows(id)).name)
		return
	if first.path.is_empty() and first.speed == 0.0 and _run.t > 6.0:
		end("")


# The robot who walks with that player, for all to see: neither disguised nor in her human version.
func _shows(id: int) -> String:
	for who: String in story.friends.with(id):
		if who in Folk.GIRLS and not who in story.model.state.human and story.model.state.wear.get(who, "") != "discrete":
			return who
	return ""


# People talk, when a robot takes a walk among them.
func _suspicion(delta: float) -> void:
	if not story.model.has_brigade() or story.heat.stars > 0:
		_bold = 0.0
		return
	for id: int in story.peers:
		var p: Vector3 = story.peer_pos(id)
		if p == Vector3.INF or story.car_of(id) != null or story.land_of(p) != "ville" or story.town.room_at(p) != "" or _shows(id) == "":
			continue
		var k: int = story.people.nearest(p, 7.0)
		if k < 0:
			continue
		_bold += delta
		if _bold > 34.0:
			_bold = -30.0
			_says(story.people.walkers[k].who, Citizens.says(story.people.walkers[k].who, TELLS))
			_talk = maxf(_talk, 8.0)
			if _rng.randf() < 0.6:
				story.heat.add(1, id)


# One does not have to speak to them first: someone one passes says a word, or the friend who walks along.
func _small_talk(delta: float) -> void:
	_talk -= delta
	if _talk > 0.0:
		return
	_talk = _rng.randf_range(TALK[0], TALK[1])
	var id: int = _any(story.peers.keys())
	var p: Vector3 = story.peer_pos(id)
	if p == Vector3.INF or story.is_out(id) or story.car_of(id) != null or story.land_of(p) != "ville":
		return
	var along: Array = story.friends.with(id).filter(func(who: String) -> bool: return Scenes.ALONG.has(who))
	var k: int = story.people.nearest(p, 6.5)
	if not along.is_empty() and (k < 0 or _rng.randf() < 0.5):
		if story.town.room_at(p) == "":
			var who: String = _any(along)
			story.tell("says", [who, _any(Scenes.ALONG[who])])
	elif k >= 0 and story.people.walkers[k].scared <= 0.0 and not story.people.walkers[k].pin:
		var odd: bool = story.friends.with(id).any(func(who: String) -> bool: return story.doings.is_odd(who))
		_says(story.people.walkers[k].who, Citizens.says(story.people.walkers[k].who, Citizens.ROBOTS if odd and _rng.randf() < 0.6 else Citizens.STREET, _rng.randi()))


# --- the lights go out ---

func _begin_courant(id: int) -> bool:
	var best := ""
	var least := 150.0
	for n in range(1, 7):
		var d := Places.at("distributeur%d" % n).distance_to(story.peer_pos(id))
		if d < least:
			least = d
			best = "distributeur%d" % n
	if best == "":
		return false
	now.title = "Coupure de courant"
	now.text = "Le compteur du quartier est derrière le distributeur de billets : remets le jus"
	now.marks = [[Places.at(best), "goal", ""]]
	now.uses = [[Places.at(best), 2.4, "courant", "E : ouvrir le compteur"]]
	story.tell("dark", [1.0])
	return true


func _use_courant(_what: String, id: int) -> void:
	_game("reparation", 2 + story.model.rank("ville") / 2, "Le fil rouge sur le bouton rouge, le reste où tu peux", id)


func _played_courant(score: float, _id: int) -> void:
	if score >= 0.5:
		end("La lumière revient. Tout le monde fait semblant de n'avoir pas eu peur.", 60, 18, true)


func _late_courant() -> void:
	end("La lumière est revenue toute seule. Elle boudait.")


# --- rain ---

func _begin_pluie(_id: int) -> bool:
	return true


func _tick_pluie(delta: float) -> void:
	var much := smoothstep(0.0, 12.0, _run.t) * smoothstep(0.0, 14.0, now.left)
	story.weather.rain = much
	story.weather.dark = much * 0.85
	_run.next = _run.get("next", 16.0) - delta
	if _run.next <= 0.0 and now.left > 20.0:
		_run.next = _rng.randf_range(18.0, 40.0)
		story.tell("sound", ["thunder"])


# --- a red night: the shadows of the arcade are out ---

func _begin_rouge(id: int) -> bool:
	_red_day = story.day()
	for k in 3 + mini(2, story.model.rank("rue") / 3):
		var at := _spot(story.peer_pos(id), 26.0, 44.0)
		if at != Vector3.INF:
			_run.units.append(story.units.add("hunter", at).id)
	if _run.units.size() < 2:
		return false
	now.title = "Nuit rouge"
	now.text = "Les ombres de l'arcade sont sorties. Éblouis-les avec ta lampe, et tiens bon"
	now.marks = _run.units.map(func(n: int) -> Array: return ["u%d" % n, "danger", ""])
	story.tell("sound", ["spotted"])
	story.tell("big", ["Nuit rouge", "Elles viennent de l'arcade. Elles n'aiment pas la lumière."])
	story.tell("red", [1.0])
	return true


func _tick_rouge(delta: float) -> void:
	for id: int in story.peers:
		if not story.peer_light(id) or story.peer_pos(id) == Vector3.INF:
			continue
		var from: Vector3 = story.peer_pos(id) + Vector3.UP * 1.4
		var yaw: float = story.peer_yaw(id)
		for n: int in _run.units:
			var o: Dictionary = story.units.by_id(n)
			if o.is_empty() or o.stun > 0.0:
				continue
			var to: Vector3 = o.at + Vector3.UP * 1.3 - from
			if to.length() < 15.0 and Vector3(to.x, 0, to.z).normalized().dot(Vector3(sin(yaw), 0, cos(yaw))) > 0.9 and story.free_line(from, from + to):
				o.lit = o.get("lit", 0.0) + delta
				if o.lit > 0.35:
					o.lit = 0.0
					o.still = "hands_up"
					o.stun = 5.5
					o.move = "hands_up"
					o.speed = 0.0
					story.tell("sound", ["flash", o.at])
	if not story.peers.keys().any(func(id: int) -> bool: return story.peer_pos(id) != Vector3.INF and not story.is_out(id)):
		end("La nuit a gagné. Elle reviendra : c'est son métier.")


func _late_rouge() -> void:
	end("Le jour se lève un peu plus tôt, rien que pour toi.", 90, 35)


# --- Christmas: the sleigh went by ---

func _begin_cadeau(id: int) -> bool:
	for k in 3:
		var at := _spot(story.peer_pos(id), 10.0, 34.0)
		if at != Vector3.INF:
			now.things.append(["cadeau" if k != 1 else "cadeau_b", at])
	if now.things.size() < 2:
		return false
	now.title = "Tombés du traîneau"
	now.text = "Ramasse les cadeaux, et pose-les au pied du sapin"
	_presents()
	story.tell("sound", ["sleigh"])
	return true


func _presents() -> void:
	now.marks = now.things.map(func(t: Array) -> Array: return [t[1], "thing", ""])
	now.uses = now.things.map(func(t: Array) -> Array: return [t[1], 2.3, "prendre", "E : ramasser le cadeau" if now.kind == "cadeau" else "E : attraper la peluche"])
	if now.things.is_empty():
		now.marks = [[Places.at("park_east"), "goal", ""]]


func _use_cadeau(_what: String, id: int) -> void:
	for t: Array in now.things.duplicate():
		if t[1].distance_to(story.peer_pos(id)) < 3.2:
			now.things.erase(t)
			_run.got = _run.get("got", 0) + 1
			now.left += 30.0
			story.tell("sound", ["pickup", t[1]])
			break
	_presents()
	_tell()


func _tick_cadeau(_delta: float) -> void:
	if now.things.is_empty() and story.quest.gap(Places.at("park_east")) < 6.0:
		story.tell("sound", ["sleigh"])
		end("« Ho, ho, merci. » La voix venait d'en haut. Il y a une pièce dans la neige.", 25 * int(_run.got), 20, true)


# --- she waits for you ---

# Those one knows, who are free, and in town at this hour.
func _dear(id: int) -> Array:
	var name: String = story.name_of(id)
	return Folk.GIRLS.filter(func(who: String) -> bool:
		return story.model.love(name, who).points >= 8 and not story.friends.following.has(who) and not story.friends.staged.has(who) and not story.friends.sent.has(who) and Folk.at_hour(who, story.hour())[0] != "")


func _begin_rdv(id: int) -> bool:
	var free := _dear(id)
	if free.is_empty():
		return false
	var who: String = _any(free)
	var best := ""
	for spot: String in ["park_bench", "pier", "statue", "kiosk", "beach", "faculty_bench", "pier_mime", "cafe_table"]:
		var d := Places.at(spot).distance_to(story.peer_pos(id))
		if d > 25.0 and d < 170.0 and (best == "" or _rng.randf() < 0.5):
			best = spot
	if best == "":
		return false
	_run.who = who
	_run.name = story.name_of(id)
	story.tell("sent", [who, best, "wave"])
	story.tell("sound", ["phone_message"], id)
	now.title = "Message de %s" % Folk.person(who).name
	now.text = _any(["« Je suis %s. Par hasard. Tu passes ? »", "« Il y a une place à côté de moi, %s. Elle s'ennuie. »", "« Rendez-vous %s. J'ai déjà dit oui pour toi. »"]) % {"park_bench": "au parc", "pier": "à la jetée", "statue": "près de la statue", "kiosk": "au kiosque", "beach": "à la plage", "faculty_bench": "devant la fac", "pier_mime": "sur la jetée", "cafe_table": "au café"}[best]
	now.marks = [[Places.at(best), "person", ""]]
	now.uses = [[Places.at(best), 3.0, "voir", "E : retrouver %s" % Folk.person(who).name]]
	return true


func _use_rdv(_what: String, id: int) -> void:
	var who: String = _run.who
	story.model.like(story.name_of(id), who, 4)
	story.tell("says", [who, _any(Folk.FOUND[who])])
	story.tell("sound", ["heart"])
	var name: String = Folk.person(who).name
	_run.erase("who")
	end("%s est contente de te voir." % name, 0, 10)
	story.get_tree().create_timer(25.0).timeout.connect(func() -> void:
		if is_instance_valid(story) and story.is_inside_tree() and not story.friends.following.has(who):
			story.tell("sent", [who, "", ""]))


# --- the Fusibles pay a visit to a shop ---

func _begin_casse(id: int) -> bool:
	var best := -1
	var least := 110.0
	for n in 15:
		var d := Places.at("boutique%d" % n).distance_to(story.peer_pos(id))
		if d < least and d > 18.0:
			least = d
			best = n
	if best < 0:
		return false
	var door := Places.at("boutique%d" % best)
	for k in 3 + mini(2, story.model.rank("ville") / 4):
		var at := _spot(door, 1.0, 9.0)
		if at != Vector3.INF:
			_run.units.append(story.units.add("fusible", at, _rng.randf() * TAU).id)
	if _run.units.size() < 2:
		return false
	_run.hit = {}
	now.title = "Les Fusibles se servent"
	now.text = "Ils vident une boutique : endors-les, ou passe ton chemin"
	now.marks = _run.units.map(func(n: int) -> Array: return ["u%d" % n, "danger", ""])
	now.need = _run.units.size()
	story.tell("sound", ["alarm", door])
	return true


func _tick_casse(_delta: float) -> void:
	for n: int in _run.units:
		var o: Dictionary = story.units.by_id(n)
		if (o.is_empty() or o.stun > 0.0) and not _run.hit.has(n):
			_run.hit[n] = true
			if not o.is_empty():
				o.stun = 999.0
			now.marks = _run.units.filter(func(m: int) -> bool: return not _run.hit.has(m)).map(func(m: int) -> Array: return ["u%d" % m, "danger", ""])
			_tell()
	if _run.hit.size() >= _run.units.size():
		end("La boutique t'offre sa reconnaissance, et une enveloppe.", 95, 28, true)


func _late_casse() -> void:
	end("Les Fusibles sont repartis, les bras chargés de choses inutiles.")


# --- a star goes by ---

func _begin_vedette(id: int) -> bool:
	var at := _spot(_around(id), 16.0, 30.0)
	var to := _spot(at, 40.0, 80.0) if at != Vector3.INF else at
	if to == Vector3.INF:
		return false
	var star := _somebody(at, People.IDLE, 0.0, STARS)
	var fan := _somebody(at + Vector3(1.6, 0, 1.2), People.IDLE, 0.0, FANS)
	if star < 0 or fan < 0:
		return false
	story.people.send(star, Roads.flat(to))
	story.people.send(fan, Roads.flat(to))
	_says(fan, _line(fan, FANS) % _name(star))
	_run.star = star
	now.title = "Une vedette dans la rue"
	now.text = "Prends %s en photo, le Petit Néon paie bien" % _name(star)
	now.marks = [[star, "person", ""]]
	return true


# A photo was taken of that inhabitant (quest.gd).
func snapped(k: int, id: int) -> bool:
	if now.get("kind", "") != "vedette" or k != _run.get("star", -1):
		return false
	_says(k, _line(k, STARS))
	story.count("photos", 1, id)
	end("Photo vendue au Petit Néon. Page 3, entre les horaires de la marée.", 55, 14)
	return true


# --- toys on the run ---

func _begin_poules(id: int) -> bool:
	for k in 4:
		var at := _spot(story.peer_pos(id), 9.0, 28.0)
		if at != Vector3.INF:
			now.things.append(["peluche", at])
	if now.things.size() < 3:
		return false
	now.title = "Évasion au magasin de jouets"
	now.text = "Rattrape les peluches mécaniques"
	now.need = now.things.size()
	_presents()
	return true


func _tick_poules(delta: float) -> void:  # they hop away
	_run.next = _run.get("next", 1.0) - delta
	if _run.next > 0.0:
		return
	_run.next = 0.9
	for t: Array in now.things:
		var close: Array = [INF, Vector3.ZERO]
		for id: int in story.peers:
			if story.peer_pos(id) != Vector3.INF and story.peer_pos(id).distance_to(t[1]) < close[0]:
				close = [story.peer_pos(id).distance_to(t[1]), story.peer_pos(id)]
		if close[0] < 7.5:
			var away: Vector3 = (t[1] - close[1])
			away = Vector3(away.x, 0, away.z).normalized().rotated(Vector3.UP, _rng.randf_range(-0.8, 0.8)) * 2.6
			if Roads.can_stand(Roads.flat(t[1] + away)) and Roads.clear(Roads.flat(t[1]), Roads.flat(t[1] + away)):
				t[1] += away
	_presents()
	now.marks = now.marks.filter(func(m: Array) -> bool: return m[1] == "thing")
	_tell()


func _use_poules(_what: String, id: int) -> void:
	for t: Array in now.things.duplicate():
		if t[1].distance_to(story.peer_pos(id)) < 3.4:
			now.things.erase(t)
			story.tell("sound", ["pickup", t[1]])
			break
	if now.things.is_empty():
		end("Toutes les peluches sont rentrées. L'une d'elles t'a mordu, par principe.", 45, 16, true)
	else:
		_presents()
		_tell()


# --- mini-games ---

func _game(name: String, level: int, words: String, id: int) -> void:
	_token = FROM + (_token + 1 - FROM) % 100000
	_run.token = _token
	now.left = maxf(now.left, 45.0)
	story.tell("game", [name, clampi(level, 0, 10), _token, words], id)


# --- a promise broken to the wrong people ---

func hunt(id: int) -> void:
	var p: Vector3 = story.peer_pos(id)
	if p == Vector3.INF:
		return
	story.tell("big", ["Les Fusibles n'oublient pas", "Ils sont en bas de chez toi. Cours."])
	if story.land_of(p) == "ville":
		for k in 3:
			var at := _spot(p, 18.0, 30.0)
			if at != Vector3.INF:
				_gang.append(story.units.add("fusible", at).id)
	_gang_left = 100.0
	story.heat.add(4, id, true)


# Once shaken off, or satisfied, they go home.
func _call_off(delta: float) -> void:
	if _gang.is_empty():
		return
	_gang_left -= delta
	if story.heat.stars == 0 or _gang_left <= 0.0:
		for n: int in _gang:
			var o: Dictionary = story.units.by_id(n)
			if not o.is_empty():
				story.units.remove(o)
		_gang.clear()


# --- E, everywhere ---

# Where a mark or a use is: a place, an inhabitant, or one of the units.
func _place_of(what: Variant) -> Vector3:
	if what is Vector3:
		return what
	if what is String:
		var o: Dictionary = story.units.by_id(int(what.substr(1)))
		return o.at if not o.is_empty() and o.stun <= 0.0 else Vector3.INF
	var at: Vector2 = story.people.at_of(int(what))
	return Vector3(at.x, 0.14, at.y) if at != Vector2.INF else Vector3.INF


# For the maps: [where, kind, label].
func marks() -> Array:
	var out := []
	for m: Array in now.get("marks", []):
		var at := _place_of(m[0])
		if at != Vector3.INF:
			out.append([at, m[1], m[2]])
	return out


func interaction(at: Vector3, _ahead: Vector3) -> Dictionary:
	if now.is_empty() or story.land != "ville":
		return {}
	var best := {}
	var least := INF
	for u: Array in now.uses:
		var to := _place_of(u[0])
		if to != Vector3.INF and absf(to.y - at.y) < 2.5 and Vector2(to.x - at.x, to.z - at.z).length() < minf(least, u[1]):
			least = Vector2(to.x - at.x, to.z - at.z).length()
			best = {"kind": "event", "what": u[2], "k": now.kind, "text": u[3]}
	return best


func asked(kind: String, args: Array, id: int) -> bool:
	if kind == "played" and int(args[1]) >= FROM:
		if not now.is_empty() and int(args[1]) == _run.get("token", 0) and has_method("_played_" + now.kind):
			_run.token = 0
			call("_played_" + now.kind, clampf(float(args[0]), 0.0, 1.0), id)
		return true
	if kind != "event":
		return false
	if not now.is_empty() and str(args[1]) == now.kind and has_method("_use_" + now.kind):
		call("_use_" + now.kind, String(args[0]), id)
	return true


func told(kind: String, args: Array) -> bool:
	match kind:
		"event":
			if not story.is_host():
				now = args[0]
			if args[0].get("kind", "") != _shown:  # its small game, if someone was still at it, has no more reason to be
				_shown = args[0].get("kind", "")
				story.ui.drop_game(FROM, FROM + 100000)
			_draw_all()
		"dark":
			story.sky.cut_to = args[0]
			Sound.play("arm_empty" if args[0] > 0.5 else "arm_pulse", -6.0)
		"red":
			story.sky.red_to = args[0]
		"big":
			story.ui.big(args[0], args[1])
		_:
			return false
	return true


func _draw_all() -> void:
	for n in _nodes + _beams:
		n.queue_free()
	_nodes.clear()
	_beams.clear()
	for t: Array in now.get("things", []):
		var node: Node3D = Car.thing(t[0])
		if node == null:
			continue
		story.add_child(node)
		node.global_position = t[1] + Vector3.UP * 0.05
		Car.light_thing(node, story.town, t[1] + Vector3.UP * 0.4)
		_nodes.append(node)
	for m: Array in now.get("marks", []):
		var beam: Node3D = story.quest.beam_of(m)
		story.add_child(beam)
		_beams.append(beam)


func show(delta: float) -> void:
	if now.is_empty():
		return
	if not story.is_host():
		now.left = maxf(0.0, now.left - delta)
	var t := Time.get_ticks_msec() / 1000.0
	var eye: Vector3 = story.ear()
	for k in _nodes.size():
		_nodes[k].rotation.y = sin(t * 2.0 + k) * 0.7
		_nodes[k].position.y = 0.19 + 0.12 * absf(sin(t * 4.0 + k * 1.3))
	for b in _beams:
		var at := _place_of(b.get_meta("at"))
		b.visible = at != Vector3.INF and story.land == "ville" and not story.scene_on()
		if b.visible:
			b.global_position = at
			b.get_child(0).visible = eye.distance_to(at) > 5.0
	if now.has("head"):  # drums
		_beat -= delta
		var at := _place_of(now.head)
		if _beat <= 0.0 and at != Vector3.INF:
			_beat = 0.42
			Sound.at("beat" if int(t / 0.42) % 2 == 0 else "cymbal", at, -4.0, 55.0)
