extends Node3D
# The jobs one does with one's own hands: the dining room of the Frenni Fazx, the bar of the Underground, and three offices
# far away. A step of a mission or of a contract begins them (quest.gd: job, office); the host runs them and tells everyone
# `now`, which is all there is to know; every machine draws it (draw).

const Pad := preload("res://scripts/nuit/pad.gd")
const Sound := preload("res://scripts/sound.gd")
const Car := preload("res://scripts/histoire/car.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const People := preload("res://scripts/histoire/people.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Units := preload("res://scripts/histoire/units.gd")

const DISHES := {"pizza": "une pizza", "burger": "un burger", "boisson": "une boisson", "plateau": "un menu"}
const BASES := ["Huile", "Eau", "Limonade"]
const EXTRAS := ["vis", "glaçon", "parasol"]
const HOT := 74.0
const TABLES := ["pizza_seat1", "pizza_seat1_b", "pizza_seat2", "pizza_seat2_b", "pizza_seat4", "pizza_seat4_b", "pizza_seat5", "pizza_seat5_b"]  # the four other chairs: people.gd, INSIDE
const STOOLS := ["u_seat1", "u_seat2", "u_seat3", "u_seat4", "u_seat5"]
const NIGHT := ["endo", "padoru", "dr_livesey", "fusible-2", "passante-5", "passant-6", "fusible-3", "passante-2"]
# Those who eat in the dining room have one of these voices, and in each table the line of their own (citizens.gd, own).
const DINERS := ["rue_m0", "rue_f1", "rue_f2", "rue_m3"]
const ORDERS := {
	"pizza": ["Une pizza, sans avis de la cuisinière. Enfin, si. Avec.", "Une pizza. Ronde, de préférence.", "Une quatre saisons. Je suis en retard d'une.", "La pizza de la maison. Quelle maison ? Celle-ci."],
	"burger": ["Un burger. Le même que sur la photo. Je sais. Mais quand même.", "Votre burger, il se mange avec les mains, ou avec des excuses ?", "Un burger, et surprenez-moi. Non, ne me surprenez pas.", "Un burger, comme en 1987."],
	"boisson": ["Une boisson. Ma femme choisira. Je suis célibataire.", "À boire. Quelque chose de liquide.", "Un verre d'eau gazeuse, mais qui a de la conversation.", "Un soda, avec les bulles d'origine."],
	"plateau": ["Un menu, avec le jouet. Le jouet est pour moi.", "Le menu complet. J'ai eu une journée incomplète.", "Le menu. Tout. Même le plateau.", "Un menu enfant, pour un adulte qui va bien."],
}
const HOTLY := ["Pile à point ! Et vous ne faites que servir ?", "C'est chaud. C'est rare. Tenez.", "Je pleure, mais c'est la vapeur.", "Soixante-dix degrés et un sourire. Je reviendrai."]
const TEPID := ["Il a fait le tour par la plage, ce plat ?", "C'est tiède. Comme mon mariage. Merci.", "Ça se mange.", "Bon. Voilà pour la bonne volonté."]
const COLD := ["Je l'ai commandé hier, c'est ça ?", "Il est froid. Il est même vexé.", "Je vais le donner à un ami. Je n'ai pas d'ami. Je vais le garder.", "Voilà vingt centimes. Gardez la monnaie. Tout est relatif."]
const WRONG := ["Je n'ai pas commandé ça. Personne n'a commandé ça.", "Ce n'est pas à moi. Mais on se regarde, lui et moi.", "C'est à quelqu'un d'autre. Je l'ai goûté quand même. Pas mal.", "Mauvaise table. Bonne tête, mais mauvaise table."]
const LEAVING := ["Je vais manger chez ma mère. Elle est au Portugal.", "J'ai fini mon repas. Dans ma tête.", "Je retourne travailler. J'ai mangé du pain. J'ai mangé tout le pain.", "Je m'en vais. Lentement, pour que vous ayez honte."]
# The bar's customers, by voice (units.gd): [they order, they like it, it is not what they asked for, they leave]
const STRANGE := {
	"endo": ["Quelque chose qui glisse. J'ai les genoux qui grincent.", "Ahhh. Ça descend jusqu'aux chevilles.", "Vous voulez me rouiller ?", "Je m'éteins. Ça ira plus vite."],
	"padoru": ["Padoru ?", "Padoru !", "... Padoru.", "Padoru..."],
	"livesey": ["Un remède ! HA HA ! Non : un verre !", "HA HA HA ! Excellent ! Je le prescris à tout le monde !", "Ce n'est pas ça ! HA HA ! Mais j'ai goûté pire à l'hôpital !", "J'ai une urgence ! HA HA ! C'est moi, j'ai soif !"],
	"fusible_f": ["La même chose que le monsieur du mur.", "Gardez la monnaie. Elle clignote.", "J'ai demandé un verre, pas une expérience.", "Je reviendrai. Ou quelqu'un qui me ressemble."],
	"fusible_m": ["Un verre. Sans questions.", "Je n'ai jamais rien bu d'aussi conducteur.", "C'est quoi, ça ? Non. Ne réponds pas. Sans questions.", "On ne m'a pas vu. Et pas servi non plus."],
	"inspectrice": ["Comme d'habitude. C'est ma première fois.", "Conforme. Je remets une étoile. Au crayon.", "Ce n'est pas ça. Je ne le note pas. Mais je le sais.", "J'inspecterai ailleurs. Il y a du rien partout."],
	"chapeau": ["Je suis humain, et je voudrais boire comme un humain.", "Parfait. Je sens ma jambe gauche.", "Ce n'est pas ça. Mais ça m'a rappelé quelqu'un.", "Je rentre dormir. Les humains dorment. Huit heures. D'affilée."],
	"manteaux": ["Quelque chose de chaud. Non, de froid. J'ai douze manteaux.", "Ça me réchauffe le troisième manteau.", "Ce n'est pas le mien. Mais posez, on ne sait jamais.", "Je m'en vais. Le temps de me rhabiller, il fera jour."],
}
# country: [title of the flight, what one reads there, the time one comes back after, [[place, what E says, mini-game, its words], ...], what is said on the way back]
const COUNTRIES := {
	"shanghai": ["Vol pour Shanghai. Onze heures, deux films, un genou dans le dos.", "Bureau de Shanghai", 300.0, [["bureau_dossiers", "prendre le dossier", "", ""], ["bureau_copieur", "copier le dossier", "reparation", "La photocopieuse résiste. Montre-lui qui travaille ici."], ["bureau_moi", "poser la copie sur ton bureau", "", ""]],
		"Tu es dehors. Il est 18 h 04. Quelqu'un, là-haut, ouvre une enquête."],
	"bangkok": ["Vol pour Bangkok. Quelqu'un applaudit à l'atterrissage. C'est le pilote.", "Bureau de Bangkok", 300.0, [["bureau_moi", "saisir les chiffres, sérieusement", "piratage", "Retiens les chiffres, et retape-les. Sérieusement."], ["bureau_dossiers", "classer les dossiers", "graffiti", "Classe les dossiers par couleur, dans l'ordre."], ["bureau_copieur", "réparer la photocopieuse", "reparation", "Elle fait du bruit. Elle a ses raisons."]],
		"Le travail est fini, et bien fini. Personne ne t'a demandé où tu allais."],
	"paris": ["Vol pour Paris. L'avion est à l'heure. Tout le monde est très inquiet.", "Bureau de Paris", 240.0, [["bureau_cafe", "prendre un café (c'est obligatoire)", "", ""], ["bureau_copieur", "imprimer « Zéro papier » en douze exemplaires", "", ""], ["bureau_dossiers", "ranger le rapport sur le rapport", "", ""], ["bureau_moi", "répondre « bien reçu » à 64 messages", "", ""]],
		"Tu es dehors, et tu n'as accepté qu'un nombre raisonnable de réunions."],
}
# At the office, by voice: the two colleagues, and the chief.
const SEEN_BY := {"rue_m1": ["Déjà ? Il n'est que 18 h 01.", "Ton manteau. Il est sur toi. Pourquoi ?", "Ah, tu descends chercher un dossier. Bien sûr."], "rue_f1": ["Le chef est encore là. Donc nous aussi.", "Tu es malade ? Non ? Alors assieds-toi."],
	"rue_m3": ["Ah, tu tombes bien. J'ai un tableau de quatre mille lignes.", "Tu pars ? Très drôle. Assieds-toi.", "Si tu pars, qui éteindra la lumière ? Elle ne s'éteint pas.", "La journée finit à 18 h. Regarde l'horloge. Elle est arrêtée."]}
const FIVE_MINUTES := {"rue_m1": ["T'as cinq minutes ?", "On se cale un quart d'heure ?"], "rue_f1": ["Un petit point rapide ?", "Juste pour s'aligner !"], "rue_m3": ["Je te vole trente secondes. Quarante minutes.", "On en parle autour d'un café ?"]}
const GOT_YOU := {"rue_m1": ["Alors, je partage mon écran... Vous voyez mon écran ? ... Et là ?"], "rue_f1": ["Alors, pour le contexte, je vais reprendre depuis le début. De l'entreprise."], "rue_m3": ["Je serai bref. J'ai soixante diapositives."]}
const TOKENS_FROM := 200000
const ALIBIS := ["bureau_moi", "bureau_dossiers", "bureau_copieur", "bureau_cafe"]  # whoever stands there is working: nobody wonders

var story: Node3D
var now := {}  # what is going on: see begin() and office()
var _nodes := {}  # key -> node, drawn by show()
var _next_guest := 0.0
var _send := 0.0
var _home := 0.0  # host: seconds before everyone is taken back from the office
var _token := TOKENS_FROM
var _rng := RandomNumberGenerator.new()


func setup(of: Node3D) -> void:
	story = of
	_rng.randomize()


func catch_up(id: int) -> void:
	if not now.is_empty():
		story.tell("job", [now], id)


func _tell() -> void:
	story.tell("job", [now])
	_send = 4.0


# --- the dining room and the bar (host) ---

func begin(job: String, need: int, clean: bool, rank: int) -> void:
	stop()
	now = {"job": job, "need": need, "done": 0, "faults": 0, "clean": clean, "rank": rank, "guests": {}, "pass": [], "hands": {}}
	_next_guest = 0.4
	_note()
	_tell()


func stop() -> void:
	if now.is_empty():
		return
	for seat: String in now.get("guests", {}):
		_dismiss(now.guests[seat])
	if now.job == "bureau":
		for role: String in ["colleague", "boss", "fan"]:
			story.units.clear(role)
		story.units.watch = true
		_home = 0.6
	now = {}
	_tell()


func _dismiss(g: Dictionary) -> void:
	if now.job == "salle":
		story.people.let_go(g.who)
	else:
		var o: Dictionary = story.units.by_id(g.who)
		if not o.is_empty():
			story.units.remove(o)


# Someone more sits down.
func _seat_one() -> void:
	var free: Array = (TABLES if now.job == "salle" else STOOLS).filter(func(s: String) -> bool: return not now.guests.has(s))
	if free.is_empty():
		return
	var seat: String = free[_rng.randi() % free.size()]
	var patience := 200.0 if story.autoplay else maxf(54.0, 82.0 - 2.5 * now.rank)  # less than that, and nobody can serve four of them
	var g := {"state": 0, "left": patience, "max": patience, "gone": 0.0}
	if now.job == "salle":
		var voices := DINERS.filter(func(v: String) -> bool: return not now.guests.values().any(func(x: Dictionary) -> bool: return Citizens.one(x.who).voice == v))
		for n in 20:
			g.who = Citizens.with_voice(_rng.randi() % Citizens.MANY, voices if not voices.is_empty() else DINERS)
			if story.people.slot(g.who) < 0 and not Citizens.one(g.who).body.begins_with("agent"):
				break
		if story.people.hire(g.who, Roads.flat(Places.at(seat)), People.SIT, Places.facing(seat)) < 0:
			return
		g.wants = DISHES.keys()[_rng.randi() % DISHES.size()]
	else:
		var there: Array = now.guests.values().map(func(x: Dictionary) -> String: return story.units.by_id(x.who).get("body", ""))
		var bodies := NIGHT.filter(func(b: String) -> bool: return not b in there)
		var o: Dictionary = story.units.add("client", Places.at(seat), Places.facing(seat), bodies[_rng.randi() % bodies.size()], [], "sit" if seat in ["u_seat1", "u_seat2", "u_seat3"] else "idle")
		g.who = o.id
		g.wants = str(_rng.randi() % 9)
	now.guests[seat] = g
	_tell()


# table: what is said of it in the dining room; n: at the bar (STRANGE).
func _speak(g: Dictionary, table: Array, n: int) -> void:
	if now.job == "salle":
		story.tell("bubble", [g.who, Citizens.says(g.who, table)])
		return
	var o: Dictionary = story.units.by_id(g.who)
	if not o.is_empty():
		story.tell("unit_says", [o.id, STRANGE[Units.VOICES.get(o.body, o.body)][n]])


func _serve(seat: String, id: int) -> void:
	var g: Dictionary = now.guests.get(seat, {})
	if g.is_empty() or g.state == 2:
		return
	if g.state == 0:
		g.state = 1
		g.left = g.max
		if now.job == "salle":
			_speak(g, ORDERS[g.wants], 0)
			now.pass.append([g.wants, 0.0, 0.15 if story.autoplay else _rng.randf_range(3.5, 6.5)])
		else:
			_speak(g, [], 0)
		return
	if not now.hands.has(id):
		return
	var dish: Array = now.hands[id]
	now.hands.erase(id)
	story.tell("sound", ["glass", Places.at(seat)])
	if dish[0] != g.wants:
		_speak(g, WRONG, 2)
		if now.job == "salle":  # it goes back to the kitchen's window
			now.pass.append([dish[0], dish[1], 0.0])
		_fault("Mauvaise commande.")
		return
	g.state = 2
	g.gone = 0.3 if story.autoplay else 5.0
	now.done += 1
	var tip := 6
	if now.job == "salle":
		tip = 7 if dish[1] >= 64.0 else 4 if dish[1] >= 52.0 else 1
		_speak(g, HOTLY if tip == 7 else TEPID if tip == 4 else COLD, 1)
		story.model.remember(g.who, "aide" if tip > 1 else "", 5 if tip > 1 else -3)
	else:
		tip = 5 + _rng.randi() % 5
		_speak(g, [], 1)
	story.model.earn(tip)
	story.tell("money", [tip])
	story.count("served", 1, id)
	story.count("tips", tip, id)
	story.mark()


func _fault(why: String) -> void:
	now.faults += 1
	story.tell("sound", ["arm_empty"])
	if now.clean or now.faults >= 5:
		story.quest.fail(why)


func _tick_service(delta: float) -> void:
	_next_guest -= delta
	var most := clampi(2 + int(now.rank) / 3, 2, 4) if now.job == "salle" else clampi(2 + int(now.rank) / 5, 2, 4)
	if _next_guest <= 0.0 and now.guests.size() < most and now.done + now.guests.values().filter(func(g: Dictionary) -> bool: return g.state < 2).size() < now.need + 1:
		_next_guest = 0.2 if story.autoplay else _rng.randf_range(4.0, 8.0)
		_seat_one()
	for d: Array in now.pass:
		if d[2] > 0.0:
			d[2] -= delta
			if d[2] <= 0.0:
				if d[1] == 0.0:
					d[1] = HOT
				story.tell("sound", ["bell", Places.at("pizza_pass"), -8.0])
				_changed()
		else:
			d[1] = maxf(38.0, d[1] - delta * 0.8)
	for id: int in now.hands.keys():
		if not story.peers.has(id):
			now.hands.erase(id)
		elif now.job == "salle":
			now.hands[id][1] = maxf(38.0, now.hands[id][1] - delta * 0.8)
	for seat: String in now.guests.keys():
		var g: Dictionary = now.guests[seat]
		if g.state == 2:
			g.gone -= delta
			if g.gone <= 0.0:
				_dismiss(g)
				now.guests.erase(seat)
				_changed()
				if now.done >= now.need:
					story.quest.done()
					return
			continue
		g.left -= delta
		if g.left <= 0.0:
			_speak(g, LEAVING, 3)
			g.state = 2
			g.gone = 2.5
			for k in now.pass.size():  # nobody will eat it
				if g.max > 0.0 and now.pass[k][0] == g.wants:
					now.pass.remove_at(k)
					break
			_fault("Un client est parti sans manger.")
			if now.is_empty():
				return
			_changed()


# --- the offices (host) ---

func office(country: String, level: int) -> void:
	var there: bool = story.peers.keys().any(func(id: int) -> bool: return story.peer_pos(id) != Vector3.INF and story.land_of(story.peer_pos(id)) == "bureau")
	_home = 0.0
	now = {"job": "bureau", "country": country, "level": level, "phase": "vol", "at": 0, "seen": 0}
	_note()
	_tell()
	if there:
		_open_office()


func in_office() -> bool:
	return now.get("job", "") == "bureau" and now.phase != "vol"


func _fly() -> void:
	var k := 0
	for id: int in story.peers:
		if story.peer_pos(id) != Vector3.INF:
			story.tell("warp", [id, Places.at("bureau_moi") + Vector3(-0.9 * k, 0, 0), 2.6, COUNTRIES[now.country][0], PI / 2.0])
			k += 1
	story.tell("sound", ["plane"])
	_open_office()


func _open_office() -> void:
	var units: Node = story.units
	for role: String in ["colleague", "boss", "fan"]:
		units.clear(role)
	units.watch = false
	now.phase = "travail"
	now.at = 0
	var places := range(1, 10)
	places.shuffle()
	var many: int = {"shanghai": 9, "bangkok": 5, "paris": 5}[now.country]
	for k in many:
		var spot := "bureau_place%d" % places[k]
		units.add("colleague", Places.at(spot), Places.facing(spot), "", [], "sit")
	if now.country != "paris":
		var o: Dictionary = units.add("boss", Places.at("bureau_ronde1"), 0.0, "", range(1, 7).map(func(k: int) -> Vector3: return Places.at("bureau_ronde%d" % k)))
		if now.country == "bangkok":
			o.patrol = []
			o.at = Places.at("bureau_chef")
	else:
		story.quest.run.left = maxf(110.0, 185.0 - 6.0 * now.level)
		var from := ["bureau_reunion", "bureau_chef", "bureau_ronde6", "bureau_ronde2", "bureau_cafe"]
		for k in mini(5, 3 + int(now.level) / 4):
			var o: Dictionary = units.add("fan", Places.at(from[k]), 0.0, ["collegue-1", "collegue-2", "patron", "collegue-2", "collegue-1"][k])
			o.fast = 2.35 + 0.05 * mini(now.level, 12)
			o.stun = 4.0 + 3.0 * k  # they leave the meeting one by one
			o.move = "talk"
	_note()
	_tell()


# What has to be done here has been: now one leaves.
func _task_done(id: int) -> void:
	now.at += 1
	story.tell("sound", ["paper", story.peer_pos(id)])
	story.gain(0, 4)
	if now.at >= COUNTRIES[now.country][3].size():
		now.phase = "sortie"
		story.tell("sound", ["bell"])
		if now.country == "shanghai":
			_watch_the_door()
		elif now.country == "bangkok":
			for o: Dictionary in story.units.ones:
				if o.role in ["colleague", "boss"]:
					o.still = "clap"
					o.move = "clap"
			story.tell("toast", ["« C'est fait ? C'est bien fait ? Alors file ! On t'a gardé des mangues. »", "star"])
	_note()
	_tell()


# Six o'clock. Some have turned their chair round, the chief makes his rounds. One less for each time one was caught.
func _watch_the_door() -> void:
	story.units.watch = true
	var seated: Array = story.units.ones.filter(func(o: Dictionary) -> bool: return o.role == "colleague")
	seated.shuffle()
	var awake := maxi(0, mini(7, 4 + int(now.level) / 3) - int(now.seen))
	for k in seated.size():
		seated[k].home = 0.0 if k < awake else PI
		seated[k].yaw = seated[k].home
		seated[k].alert = 0.0


func looks_busy(id: int) -> bool:
	return in_office() and ALIBIS.any(func(spot: String) -> bool: return Places.at(spot).distance_to(story.peer_pos(id)) < 1.5)


func seen_by(peer: int, by: Dictionary) -> void:
	if now.phase != "sortie" or now.country != "shanghai":
		return
	now.seen += 1
	var words: String = story.units.says(by, SEEN_BY, _rng.randi())
	story.tell("sound", ["whistle", by.at])
	if story.model.state.gig != "" and now.seen >= 3:
		story.quest.fail("Tu as fait trois faux départs. On t'a trouvé un tableau à remplir.")
		return
	story.tell("warp", [peer, Places.at("bureau_moi"), 1.8, words + " Une heure passe. Tu te relèves.", PI / 2.0])
	_watch_the_door()
	_note()
	_tell()


# Someone got their five minutes (Paris).
func reached(peer: int, by: Dictionary) -> void:
	story.units.stun(by, 16.0)
	by.move = "talk"
	now.seen += 1
	_token += 1
	now.token = _token
	story.tell("warp", [peer, Places.at("bureau_reunion"), 1.0, "« Juste cinq minutes. »", -PI / 2.0])
	story.tell("game", ["immobile", 12, _token, "Petit point rapide : garde les yeux ouverts"], peer)
	story.units.says(by, GOT_YOU, 0)


func _leave_office() -> void:
	var country: String = now.country
	story.count("offices", 1)
	story.pass_time(COUNTRIES[country][2], "")
	for id: int in story.peers:
		story.tell("warp", [id, Places.at("airport") + Vector3(1.2 * (id % 3), 0, 0), 2.6, COUNTRIES[country][4], PI])
	now = {}
	for role: String in ["colleague", "boss", "fan"]:
		story.units.clear(role)
	story.units.watch = true
	_tell()
	story.quest.done()


func _tick_office(delta: float) -> void:
	now.think = now.get("think", 0.0) - delta
	if now.phase == "vol":
		return
	if now.think <= 0.0:
		now.think = 3.4
		if now.country == "paris":
			var chasing: Array = story.units.ones.filter(func(o: Dictionary) -> bool: return o.role == "fan" and o.stun <= 0.0)
			if not chasing.is_empty():
				story.units.says(chasing[_rng.randi() % chasing.size()], FIVE_MINUTES, _rng.randi())
	if now.phase != "sortie":
		return
	var out := 0
	var all := 0
	var late: Array[String] = []  # nobody leaves without the others
	for id: int in story.peers:
		var p: Vector3 = story.peer_pos(id)
		if p == Vector3.INF or story.is_out(id) or story.land_of(p) != "bureau":
			continue
		all += 1
		if p.distance_to(Places.at("bureau_sortie")) < 2.2:
			out += 1
		else:
			late.append(story.name_of(id))
	if all > 0 and out == all:
		_leave_office()
	elif all > 1:
		var words := "On attend %s devant l'ascenseur" % " et ".join(late) if out > 0 else ""
		if words != now.get("late", ""):
			now.late = words
			_note()


# --- what one has to do now, for the screen of everybody ---

func _note() -> void:
	var run: Dictionary = story.quest.run
	if run.is_empty() or now.is_empty():
		return
	if now.job == "bureau":
		if now.phase == "vol":
			run.marks = [[Places.at("airport_desk"), "goal", ""]]
			run.note = ""
		elif now.phase == "travail":
			var t: Array = COUNTRIES[now.country][3][now.at]
			run.marks = [[Places.at(t[0]), "next", ""]]
			run.text = t[1].left(1).to_upper() + t[1].substr(1)
			run.note = "%s : tâche %d sur %d" % [COUNTRIES[now.country][1], now.at + 1, COUNTRIES[now.country][3].size()]
		else:
			run.marks = [[Places.at("bureau_sortie"), "next", ""]]
			if now.country == "shanghai":
				for spot: String in ALIBIS:
					run.marks.append([Places.at(spot), "calm", "L'air de travailler"])
			run.text = {"shanghai": "Il est 18 h. Rejoins l'ascenseur sans être vu", "bangkok": "C'est fini : tu fais ce que tu veux. L'ascenseur est là-bas", "paris": "Rejoins l'ascenseur avant qu'on te rattrape"}[now.country]
			run.note = now.get("late", "") if now.get("late", "") != "" else "Dans les cercles verts, tu as l'air de travailler. Accroupi (%s), on te voit moins." % ("bouton « Bas »" if Pad.touch and not Pad.active else Pad.press("back", "C")) if now.country == "shanghai" else ""
	else:
		var marks := []
		for seat: String in now.guests:
			var g: Dictionary = now.guests[seat]
			if g.state == 0 or g.state == 1 and now.hands.values().any(func(d: Array) -> bool: return d[0] == g.wants):
				marks.append([Places.at(seat), "next", ""])
		if now.job == "salle" and now.pass.any(func(d: Array) -> bool: return d[2] <= 0.0) or now.job == "bar" and now.hands.is_empty():
			marks.append([Places.at("pizza_pass" if now.job == "salle" else "u_mix"), "next", ""])
		run.marks = marks
		run.note = "Prends les commandes, puis les plats au passe-plat, tant qu'ils sont chauds" if now.job == "salle" else "Prends les commandes, prépare le verre derrière le comptoir, sers-le"
		if now.faults > 0:
			run.note = "Erreurs : %d" % now.faults
		run.count = now.done
	story.quest.tell_live()


func _changed() -> void:
	_note()
	_tell()


# --- E, and what is asked ---

func interaction(at: Vector3, ahead: Vector3) -> Dictionary:
	if now.is_empty():
		return {}
	if now.job == "bureau":
		if now.phase == "vol":
			if at.distance_to(Places.at("airport_desk")) < 3.0:
				return {"kind": "job", "what": "fly", "k": 0, "text": "E : embarquer (%s)" % COUNTRIES[now.country][1].trim_prefix("Bureau de ")}
			return {}
		if now.phase == "travail":
			var t: Array = COUNTRIES[now.country][3][now.at]
			if at.distance_to(Places.at(t[0])) < 1.7:
				return {"kind": "job", "what": "task", "k": now.at, "text": "E : " + t[1]}
		elif now.country == "bangkok" and at.distance_to(Places.at("bureau_cafe")) < 1.7 and not now.get("sung", false):
			return {"kind": "job", "what": "sing", "k": 0, "text": "E : karaoké du bureau"}
		return {}
	var mine: Array = now.hands.get(story.me(), [])
	var best := {}
	var least := 1.9
	for seat: String in now.guests:
		var g: Dictionary = now.guests[seat]
		var to := Places.at(seat) - at
		var d := Vector2(to.x, to.z).length() - (0.5 if to.normalized().dot(ahead) > 0.5 else 0.0)
		if g.state == 2 or d > least or absf(to.y) > 2.0 or g.state == 1 and mine.is_empty():
			continue
		least = d
		best = {"kind": "job", "what": "serve", "k": seat, "text": "E : prendre la commande" if g.state == 0 else "E : servir"}
	if now.job == "salle":
		for k: int in now.pass.size():
			var d := at.distance_to(_on_pass(k))
			if mine.is_empty() and now.pass[k][2] <= 0.0 and d < least + 0.5 and d < 2.3:
				least = d - 0.5
				best = {"kind": "job", "what": "take", "k": k, "text": "E : prendre %s (%d degrés)" % [DISHES[now.pass[k][0]], now.pass[k][1]]}
	elif at.distance_to(Places.at("u_mix")) < 1.6:
		best = {"kind": "job", "what": "mix", "k": 0, "text": "E : préparer un verre" if mine.is_empty() else "E : vider ce verre et recommencer"}
	return best


func asked(kind: String, args: Array, id: int) -> bool:
	if kind == "played" and int(args[1]) >= TOKENS_FROM and int(args[1]) < TOKENS_FROM + 100000:
		_played(float(args[0]), int(args[1]), id)
		return true
	if kind != "job":
		return false
	if now.is_empty():
		return true
	match args[0]:
		"fly":
			if now.job == "bureau" and now.phase == "vol":
				_fly()
		"task":
			if in_office() and now.phase == "travail" and int(args[1]) == now.at:
				var t: Array = COUNTRIES[now.country][3][now.at]
				if t[2] == "":
					_task_done(id)
				else:
					_token += 1
					now.token = _token
					story.tell("game", [t[2], mini(10, 1 + now.level), _token, t[3]], id)
		"sing":
			if in_office() and now.country == "bangkok" and not now.get("sung", false):
				_token += 1
				now.token = _token
				now.sung = true
				story.tell("game", ["rythme:danse", 1, _token, "Karaoké du bureau : le chef a choisi la chanson"], id)
		"serve":
			if now.has("guests"):
				_serve(String(args[1]), id)
				if not now.is_empty():
					_changed()
		"take":
			if now.job == "salle" and int(args[1]) < now.pass.size() and not now.hands.has(id) and now.pass[args[1]][2] <= 0.0:
				var d: Array = now.pass[args[1]]
				now.pass.remove_at(args[1])
				now.hands[id] = [d[0], d[1]]
				_changed()
		"mix":
			if now.job == "bar":
				now.hands.erase(id)
				_changed()
				story.tell("mixer", [], id)
		"mixed":
			if now.job == "bar" and int(args[1]) in range(9):
				now.hands[id] = [str(int(args[1])), 0.0]
				story.tell("sound", ["glass", Places.at("u_mix")])
				_changed()
	return true


func _played(score: float, token: int, id: int) -> void:
	if now.is_empty() or token != now.get("token", 0) or not in_office():
		return
	now.token = 0
	if now.country == "paris":
		story.tell("toast", ["Quarante minutes plus tard, une décision est prise : il faudra un autre point." if score >= 0.5 else "Tu t'es endormi. Personne n'a vu la différence. On t'a nommé chef de projet.", ""], id)
	elif now.get("sung", false) and now.phase == "sortie":
		story.gain(int(60.0 * score), 10)
		story.count("songs", 1, id)
	elif score >= 0.5:
		_task_done(id)
	else:
		story.tell("toast", ["Pas encore ça. Ici, on finit d'abord.", ""], id)


func tick(delta: float) -> void:
	if _home > 0.0:
		_home -= delta
		if _home <= 0.0:
			for id: int in story.peers:
				if story.peer_pos(id) != Vector3.INF and story.land_of(story.peer_pos(id)) == "bureau":
					story.tell("warp", [id, Places.at("airport"), 1.6, "L'agence d'intérim te rappelle. Elle rappelle surtout que c'est fini.", PI])
	if now.is_empty() or story.scene_on() or story.quest.paused():
		return
	_send -= delta
	if _send <= 0.0:
		_tell()
	if now.job == "bureau":
		_tick_office(delta)
	else:
		_tick_service(delta)


# --- everywhere ---

func told(kind: String, args: Array) -> bool:
	match kind:
		"job":
			if not story.is_host():
				now = args[0]
		"mixer":
			story.ui.panels.mixer()
		"unit_says":
			var node: Node3D = story.units._nodes.get(args[0])
			if node != null and node.visible:
				var body: String = node.get_meta("body")
				story.speak_up(node, Units.VOICES.get(body, body), args[1], 1.0, 0.7 + (int(args[0]) % 7) * 0.1, 2.1)
		_:
			return false
	return true


# The window of the kitchen: one dish beside the other.
func _on_pass(k: int) -> Vector3:
	return Places.at("pizza_pass") + Vector3((k - 1.5) * 0.75, 0.0, 0.0)


func _thing(key: String, model: String, at: Vector3, yaw := 0.0, size := 1.0) -> void:
	var node: Node3D = _nodes.get(key)
	if node == null or node.get_meta("model") != model:
		if node != null:
			node.queue_free()
		node = Car.thing(model)
		node.set_meta("model", model)
		add_child(node)
		_nodes[key] = node
		node.global_position = at
		Car.light_thing(node, story.place(), at)
	node.global_position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * size
	node.set_meta("used", true)


func _text(key: String, text: String, at: Vector3, color: Color) -> void:
	var l: Label3D = _nodes.get(key)
	if l == null:
		l = Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 52
		l.pixel_size = 0.0034
		l.outline_size = 16
		add_child(l)
		_nodes[key] = l
	l.text = text
	l.modulate = color
	l.global_position = at
	l.set_meta("used", true)


func draw(delta: float) -> void:
	for key: String in _nodes:
		_nodes[key].set_meta("used", false)
	if now.has("guests"):
		_service(delta)
	for key: String in _nodes.keys():
		if not _nodes[key].get_meta("used"):
			_nodes[key].queue_free()
			_nodes.erase(key)


func _service(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var there: bool = story.land == ("ville" if now.job == "salle" else "underground")
	if not there:
		return
	for seat: String in now.guests:
		var g: Dictionary = now.guests[seat]
		var at := Places.at(seat) + Vector3.UP * (1.75 if now.job == "salle" else 2.0)
		if not story.is_host():
			g.left -= delta
		var worry := clampf(g.left / maxf(1.0, g.max), 0.0, 1.0)
		var color := Color(1.0, 0.35, 0.25).lerp(Color(0.5, 1.0, 0.6), worry)
		if g.state == 0:
			_text("t" + seat, "?", at + Vector3.UP * (0.12 + 0.05 * sin(t * 4.0)), color)
		elif g.state == 1 and now.job == "salle":
			_thing("w" + seat, g.wants, at, t * 1.5, 0.75)
			_text("t" + seat, "●●●●●".left(maxi(1, ceili(worry * 5.0))), at + Vector3.UP * 0.42, color)
		elif g.state == 1:
			_text("t" + seat, "%s + %s" % [BASES[int(g.wants) / 3], EXTRAS[int(g.wants) % 3]], at + Vector3.UP * 0.1, color)
	for k: int in now.pass.size():
		var d: Array = now.pass[k]
		if d[2] <= 0.0:
			if not story.is_host():
				d[1] = maxf(38.0, d[1] - delta * 0.8)
			_thing("p%d" % k, d[0], _on_pass(k) + Vector3(0, 1.08, -0.62))
			_text("q%d" % k, "%d°" % d[1], _on_pass(k) + Vector3(0, 1.5, -0.62), Color(0.5, 0.8, 1.0).lerp(Color(1.0, 0.55, 0.2), clampf((d[1] - 44.0) / 26.0, 0.0, 1.0)))
	for id: int in now.hands:
		var body: Node3D = story._me if id == story.me() else story.peers.get(id, {}).get("node")
		var model: String = now.hands[id][0] if now.job == "salle" else "verre"
		if id == story.me() and (body == null or not body.visible):
			var cam: Camera3D = story.player.camera
			_thing("h%d" % id, model, cam.global_position - cam.global_basis.z * 0.62 - cam.global_basis.y * 0.34, cam.global_rotation.y)
		elif body != null and body.visible:
			_thing("h%d" % id, model, body.global_position + body.global_basis.z.normalized() * 0.42 + Vector3.UP * 1.05, body.global_rotation.y)
