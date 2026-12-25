extends RefCounted
# The Underground's customers, those who would look odd upstairs. From ten in the evening to two in the morning a few of
# them dance, talk and lean on the walls; each has a name and things to say, and every night one of them waves: that one
# knows something. The host moves them (units.gd, role "client"); every machine can talk to them.

const Places := preload("res://scripts/histoire/places.gd")
const Goods := preload("res://scripts/histoire/goods.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const Sound := preload("res://scripts/sound.gd")

const OPENS := 22.0
const CLOSES := 2.0
const REACH := 2.3
# name, body, where (x, z, degrees), what they do there, what they say
const GUESTS := [
	["Monsieur Vis", "endo", [-58.9, 30.1, -121], "dance", [
		"Je viens pour l'ambiance. Et pour la prise murale, derrière le rideau.",
		"On m'a dit « tenue correcte exigée ». J'ai mis de l'huile.",
		"Le videur m'a demandé mon âge. J'ai donné ma version : 4.2.",
		"Je ne transpire pas. C'est du liquide de refroidissement. C'est très différent, et ça tache.",
		"Le jour, je suis grille-pain dans un hôtel. La nuit, je suis moi."]],
	["La dame aux douze manteaux", "passante-2", [-59.6, 28.6, -90], "dance", [
		"Il m'en reste onze. J'en ai prêté un à la mime. Elle me l'a rendu sans un mot.",
		"On n'est jamais trop couverte. Dessous ? Un manteau.",
		"Le vestiaire m'a donné douze numéros. J'ai gagné à la tombola.",
		"Il fait trente degrés ici. Enfin, il paraît. Je n'ai pas été prévenue.",
		"Je les porte tous parce que je n'arrive pas à choisir. C'est ça, la vraie élégance."]],
	["L'homme au chapeau", "passant-6", [-54.9, 25.0, -125], "talk", [
		"Je ne suis pas un robot. Regarde : je cligne. Voilà. J'ai cligné.",
		"Je respire, aussi. Tout le temps. Deux fois par minute.",
		"Un humain normal, un soir normal, un verre d'huile normal. D'eau. D'EAU normale.",
		"Mon plat préféré ? La nourriture. Et toi, humain, quelle est ta nourriture ?",
		"J'ai des parents. Au moins un. Sûrement deux. Je vérifierai."]],
	["L'inspectrice de rien", "passante-5", [-55.9, 24.3, 55], "talk", [
		"J'inspecte. Quoi ? Rien. C'est un poste très stable.",
		"Rien à signaler. C'est exactement ce que je venais vérifier.",
		"Le monsieur au chapeau est parfaitement humain. Je l'ai noté. Au crayon.",
		"Vos papiers ? Non, c'était pour voir si je savais encore le dire.",
		"Mon rapport de l'an dernier fait zéro page. Il a reçu un prix."]],
	["Le docteur du fond", "dr_livesey", [-58.6, 22.6, -27], "dance", [
		"HA HA HA ! Je ne danse pas, je consulte ! Vous avez un pouls ? Dommage !",
		"Mon confrère de la clinique ? Modèle identique ! On nous fait en lot ! HA HA HA !",
		"Je prescris de la basse. Trois fois par nuit, pendant les couplets ! HA HA !",
		"Un patient m'a dit qu'il ne sentait plus ses jambes. Il était assis sur la notice ! HA HA HA !",
		"Le rire est le meilleur des remèdes. Surtout quand on n'a pas les autres !"]],
	["L'agent en civil", "agent-h", [-55.2, 40.3, -90], "idle", [
		"Je suis en civil.",
		"Je ne suis pas de la Brigade. Ma femme vous le confirmera. Ma femme est de la Brigade.",
		"L'uniforme ? C'est une soirée déguisée. Non ? Ah. Eh bien, pour moi, si.",
		"Je n'ai rien vu, rien entendu. Je l'ai même écrit d'avance, pour gagner du temps.",
		"Si on vous demande, vous m'avez vu nulle part. Avec deux L. Je crois."]],
	["Le Fusible en congé", "fusible-3", [-56.1, 29.7, -100], "dance", [
		"Le crime, c'est de dix à dix-huit. Là, je danse.",
		"Disjoncteur croit que je révise mes menaces. J'en ai une : « Attention ! » C'est la seule qui marche.",
		"Chez les Fusibles, on a une mutuelle, un treizième mois et un seul pantalon noir pour deux.",
		"Tu m'as assommé la semaine dernière. Sans rancune, j'avais besoin de sommeil.",
		"Si tu me revois demain, fais comme si on ne se connaissait pas. Et vise à côté."]],
	["Sa cousine de la compta", "fusible-2", [-62.7, 29.9, 135], "clap", [
		"Je tiens la compta du gang. Les vrais bandits, ce sont les notes de frais.",
		"Un braquage, c'est bien. Un braquage avec facture, c'est mieux.",
		"On a perdu de l'argent sur le dernier coup. On s'était garés sur un emplacement livraison.",
		"Mon cousin danse comme il vise. Écartez-vous.",
		"J'applaudis parce que c'est déductible."]],
]
const BYE := [["Bon. Je rentre me brancher.", "Déjà deux heures ? Je n'ai cligné qu'une fois."], ["On ferme ! Enfin, eux ferment. Moi je pars.", "À demain. Ou à hier, je confonds."]]  # the first two guests
# Where the hidden jetons are, as one would say it over the music (doings.gd, TOKENS: the name before the first ~).
const WHERE := {"beach": "sur la plage", "pier": "sur la jetée", "park_lawn": "sur la pelouse du parc", "faculty": "devant la fac", "kiosk": "près du kiosque du parc", "statue": "au pied de la statue", "station": "derrière la station-service",
	"alley": "dans la ruelle, juste au-dessus de nos têtes", "warehouse": "du côté des entrepôts du port", "pound": "près de la fourrière", "airport": "devant l'aérogare", "casino": "devant le casino", "mairie": "devant la mairie", "clinique": "à côté de la clinique",
	"gym": "près du gymnase", "poste": "devant la poste", "pompiers": "devant chez les pompiers", "bridge_view": "près du pont", "stage_front": "devant la scène de la plage", "cafe": "à deux pas du Café Rideau"}

var story: Node
var _in := {}  # host: number of a guest -> the id of their body
var _said := {}  # host: number -> how many times they have spoken tonight
var _told := false  # host: tonight's secret is out
var _night := -1
var _left := 0.0


func setup(of: Node) -> void:
	story = of


func _is_open() -> bool:
	return story.hour() >= OPENS or story.hour() < CLOSES


static func _at(n: int) -> Vector3:
	return Vector3(GUESTS[n][2][0], Places.UNDER, GUESTS[n][2][1])


func _many() -> int:
	return GUESTS.size() if not Quality.on_phone() else 6


# The one who waves tonight.
func _who_knows() -> int:
	return (_night * 5 + 2) % _many()


# --- host ---

func tick(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.3
	if not story.peers.keys().any(func(id: int) -> bool: return story.peer_pos(id) != Vector3.INF and story.land_of(story.peer_pos(id)) == "underground"):
		for n: int in _in:
			var o: Dictionary = story.units.by_id(_in[n])
			if not o.is_empty():
				story.units.remove(o)
		_in.clear()
		return
	var night: int = story.day() - (1 if story.hour() < 12.0 else 0)
	if night != _night:
		_night = night
		_said.clear()
		_told = false
	if _is_open():
		var first := _in.is_empty()  # whoever comes down finds them there; those who come later take the lift
		for n in _many():
			if not _in.has(n):
				_enter(n, first)
	for n: int in _in.keys():
		var o: Dictionary = story.units.by_id(_in[n])
		if o.is_empty():  # taken away by a mission
			_in.erase(n)
		elif not _is_open():
			_leave(n, o)
		elif o.path.is_empty():
			o.yaw = deg_to_rad(GUESTS[n][2][2])
			o.still = "wave" if n == _who_knows() and not _told else GUESTS[n][3]
			if o.stun <= 0.0:
				o.move = o.still


func _enter(n: int, there: bool) -> void:
	var g: Array = GUESTS[n]
	var way: Array = [] if there else story.way(Places.at("u_lift"), _at(n))
	var o: Dictionary = story.units.add("client", _at(n) if way.is_empty() else Places.at("u_lift"), deg_to_rad(g[2][2]), g[1], [], g[3])
	o.path = way
	o.leaves = false
	_in[n] = o.id


# Two o'clock: one after the other, to the lift.
func _leave(n: int, o: Dictionary) -> void:
	if not o.leaves:
		o.leaves = true
		o.still = "idle"
		o.path = story.way(o.at, Places.at("u_lift"))
		if n < BYE.size():
			story.tell("unit_says", [o.id, BYE[n][_night % 2]])
	elif o.path.is_empty():
		story.units.remove(o)
		_in.erase(n)


func asked(kind: String, args: Array, id: int) -> bool:
	if kind != "guest":
		return false
	var n := int(args[0])
	if not _in.has(n) or story.scene_on():
		return true
	if n == _who_knows() and not _told and _is_open():
		_told = true
		_whisper(n, id)
	else:
		var lines: Array = GUESTS[n][4]
		story.tell("unit_says", [_in[n], lines[(_said.get(n, 0) + _night) % lines.size()]])
		_said[n] = _said.get(n, 0) + 1
	if story.model.found("club%d" % n):
		story.count("talks", 1, id)
		story.gain(0, 8)
	return true


# What one of them knows (all of it begins with the same word: the one that is recorded): where a jeton is hidden, else a share that goes up tomorrow, else they simply pay their debts.
func _whisper(n: int, id: int) -> void:
	var s: Dictionary = story.model.state
	var hidden: Array = range(story.doings.TOKENS.size()).filter(func(k: int) -> bool: return not k in s.tokens)
	var best := ""
	var most := 0.08
	for share: String in Goods.SHARES:
		var rise := float(Goods.share(share, _night + 1)) / Goods.share(share, _night) - 1.0
		if rise > most:
			most = rise
			best = share
	if best != "" and (hidden.is_empty() or _night % 3 == 0):
		story.tell("unit_says", [_in[n], "Approche. Demain matin, %s prend %d %%. Je le tiens d'un distributeur de billets. Achète ce soir." % [Goods.SHARES[best][0], int(most * 100.0)]])
	elif not hidden.is_empty():
		var k: int = hidden[(_night * 7) % hidden.size()]
		var name := String(story.doings.TOKENS[k]).get_slice("~", 0)
		story.tell("unit_says", [_in[n], "Approche. Un jeton du casino traîne %s. Je ne me baisse plus, j'ai un genou en rappel produit." % WHERE.get(name, "quelque part en ville")])
		story.tell("hint", [Vector2(Places.at(name).x, Places.at(name).z)], id)
	else:
		story.gain(60)
		story.tell("unit_says", [_in[n], "Approche. Quelqu'un a laissé ça pour toi. Il avait un chapeau, douze manteaux et un uniforme. Je n'en dirai pas plus."])


# --- everywhere ---

func told(kind: String, args: Array) -> bool:
	if kind != "hint":
		return false
	story.ui.hud_view.waypoint = args[0]
	Sound.play("note", -8.0)
	story.ui.toast("C'est noté sur ta carte.", "phone")
	return true


# Who is in front of the player: [how far, what E does], or [].
func near(p: Vector3, ahead: Vector3) -> Array:
	var out := []
	var least := REACH
	for o: Dictionary in story.units.ones:
		if o.role != "client" or o.stun > 0.0:
			continue
		var to := Vector3(o.at.x - p.x, 0, o.at.z - p.z)
		if to.length() > least or to.length() > 0.8 and to.normalized().dot(ahead) < 0.2:
			continue
		for n in GUESTS.size():
			if _at(n).distance_to(o.at) < 0.4:
				least = to.length()
				out = [least, {"kind": "guest", "n": n, "text": "E : %s%s" % [GUESTS[n][0], " te fait signe" if o.move == "wave" else ""]}]
	return out
