extends RefCounted
# The contracts: everything there is to do between two missions, and for ever after the last one. Nothing is stored but
# an offer ({id, key, seed, side, rank}): make() writes the whole contract from it, the same on every machine. Its steps are
# those of the missions (missions.gd) and a few more, all played by quest.gd:
#   meet who at               go and speak to an inhabitant
#   fare who from to seconds  drive someone somewhere, in time
#   game game level times at  a mini-game (games.gd) at a place, this many times
#   count stat need           do something this many times, anywhere (story_model.gd, "count")
#   guard who to waves        walk with someone, and keep others away
#   tail who from to          follow someone without being seen
#   catch who at              someone who runs away
#   bring car from to         a car to take there, without breaking it
#   rob house need            empty a place of this much (crime.gd)
#   spray spots               walls to paint
#   fire spots                small fires to put out
#   shoot who at              a photo of someone
#   ask who good              question four people, then name one
#   rally points              a race against others
#   seek at                   something hidden, that beeps
# What it costs not to do it in time (cost): "fine", "rep", "upset", "car", "shut", "brigade", "death".

const Citizens := preload("res://scripts/histoire/citizens.gd")

const COSTS := {
	"fine": "une amende", "rep": "ta réputation", "upset": "quelqu'un qui ne te parlera plus", "car": "une voiture à la fourrière",
	"shut": "le Frenni Fazx fermé pour la journée", "brigade": "la Brigade à ta porte", "death": "la mort : ils te chercheront, et ils te trouveront",
}
# key: [side, from which rank, pay, hours to do it, what it costs not to]
const ALL := {
	"service": ["ville", 0, 90, 10, "shut"], "cuisine": ["ville", 0, 80, 10, "fine"], "bar": ["ville", 1, 110, 10, "shut"], "livraison": ["ville", 0, 85, 8, "rep"], "taxi": ["ville", 0, 95, 10, "rep"],
	"ambulance": ["ville", 1, 120, 6, "upset"], "pompiers": ["ville", 1, 130, 6, "rep"], "poste": ["ville", 0, 75, 12, "fine"], "depannage": ["ville", 1, 110, 12, "car"], "photo": ["ville", 0, 80, 9, "rep"],
	"musique": ["ville", 0, 70, 12, "fine"], "garde": ["ville", 2, 180, 8, "upset"], "peche": ["ville", 0, 70, 14, "fine"], "plage": ["ville", 0, 60, 14, "rep"], "guide": ["ville", 0, 85, 10, "upset"],
	"enquete": ["ville", 1, 150, 12, "rep"], "vedette": ["ville", 3, 220, 8, "upset"], "mecano": ["ville", 0, 85, 12, "fine"], "bureau": ["ville", 2, 200, 16, "fine"], "robot": ["ville", 0, 90, 8, "upset"],
	"fleurs": ["ville", 0, 65, 10, "upset"], "sport": ["ville", 0, 60, 14, "fine"], "tournee": ["ville", 0, 160, 14, "rep"],
	"pickpocket": ["rue", 0, 70, 10, "rep"], "voiture": ["rue", 0, 140, 10, "car"], "contrebande": ["rue", 0, 130, 8, "brigade"], "course": ["rue", 0, 150, 12, "rep"], "distributeur": ["rue", 1, 160, 10, "brigade"],
	"graffiti": ["rue", 0, 80, 12, "rep"], "filature": ["rue", 0, 100, 8, "rep"], "recouvrement": ["rue", 1, 130, 8, "upset"], "cambriolage": ["rue", 0, 120, 14, "brigade"], "banque": ["rue", 4, 900, 20, "death"],
	"evasion": ["rue", 1, 140, 10, "rep"], "danse": ["rue", 0, 90, 10, "fine"], "dette": ["rue", 0, 0, 14, "death"], "coup": ["rue", 0, 0, 12, "rep"], "saisie": ["rue", 0, 150, 14, "upset"],
}
const WINTER := ["tournee", "saisie"]  # around Christmas only
const IMPOSED := ["dette", "coup"]  # never offered: they fall on you, or one makes them (crime.gd)
const NIGHT := ["bar", "course", "cambriolage", "banque"]  # offered for the evening
const STARS := ["une chanteuse qui ne chante plus", "un acteur de publicité pour matelas", "une présentatrice météo en froid avec le soleil", "un champion de curling sur sable", "une voyante qui n'a rien vu venir", "un sosie de lui-même"]
const LOST := ["un aspirateur fugueur", "un petit robot tondeuse", "une enceinte qui connaît des secrets", "un pèse-personne vexé", "un ouvre-boîte apprivoisé", "un réveil qui déteste les lundis"]
const CRIMES := ["repeint la statue en turquoise", "volé le cône de la place", "mangé la part du maire", "débranché la grande roue", "signé « la Brigade » sur le mur de la Brigade", "remplacé le sucre du café par du sable"]
const CARGO := ["des fourchettes sans papiers", "un carton qui ronronne", "des bougies d'anniversaire non déclarées", "du wifi en poudre", "douze parapluies volés un jour de soleil", "des pièces de grille-pain", "un tableau qu'il ne faut pas regarder à l'envers"]
const DEBTS := ["une pizza de 1998", "un pari sur la météo", "un karaoké", "trois heures de parking", "un aquarium et ses habitants", "une promesse"]


static func _rng(seed_of: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_of * 7919 + 13
	return r


# --- offers ---

# What is on the board now: three of the town, three of the street; new ones every eight hours. ranks: {ville, rue}; winter: around Christmas.
static func offers(slot: int, ranks: Dictionary, winter: bool) -> Array:
	var out := []
	for side: String in ["ville", "rue"]:
		var r := _rng(slot * 31 + (7 if side == "rue" else 0))
		var keys := ALL.keys().filter(func(k: String) -> bool:
			return ALL[k][0] == side and ALL[k][1] <= ranks[side] and not k in IMPOSED and (winter or not k in WINTER) and (slot % 3 == 2 or not k in NIGHT))
		var chosen := []
		if winter:
			chosen.append("tournee" if side == "ville" else "saisie")
		while chosen.size() < 3 and not keys.is_empty():
			var k: String = keys[r.randi() % keys.size()]
			if not k in chosen:
				chosen.append(k)
			keys.erase(k)
		for i in chosen.size():
			out.append({"id": "%d-%s-%d" % [slot, side, i], "key": chosen[i], "seed": slot * 101 + i * 13 + (50 if side == "rue" else 0), "side": side, "rank": ranks[side]})
	return out


# One made for the occasion: a debt, an event, a chapter of a dossier.
static func offer(key: String, seed_of: int, rank: int) -> Dictionary:
	return {"id": "%s-%d" % [key, seed_of], "key": key, "seed": seed_of, "side": ALL[key][0] if ALL.has(key) else "ville", "rank": rank}


# What people say in a contract. They have one of these voices, and in each table the line of their own (citizens.gd, own).
const CLIENTS := ["rue_f0", "rue_m1", "rue_m2", "rue_f3"]
const SAID := {
	"in": ["Suivez cette voiture ! ... Non, rien. J'ai toujours voulu le dire.", "Au plus court. Et par la mer. Débrouillez-vous.", "Vous conduisez ou vous réfléchissez ? Les deux ? Oh là là.", "Et doucement dans les virages. J'ai une soupe."],
	"out": ["Cinq étoiles ! J'en garde une, pour la route.", "On est arrivés ? Déjà ? Je n'avais pas fini de me plaindre.", "Merci ! Je rouvre les yeux, maintenant.", "Gardez tout. Non, pas tout. Gardez la monnaie."],
	"in_hurt": ["Où suis-je ? Et pourquoi ça roule si mal ?", "Je vois des étoiles. Elles sont bien rangées.", "Évitez les pavés. ... C'était des pavés.", "Je vais bien, je vais bien. ... Où sont mes jambes ? Ah."],
	"out_hurt": ["La clinique ! J'ai ma carte de fidélité.", "Je vais beaucoup mieux. C'est la peur. La vôtre.", "Vous conduisez bien. J'avais les yeux fermés, mais j'ai senti.", "Laissez-moi là. Je connais le brancard."],
	"garde": ["C'est vous, la sécurité ? Vous savez porter un sac ?", "Vous êtes ma garde ? Je vous imaginais plus large.", "On m'a promis une armoire à glace. Vous êtes un tabouret. J'aime bien.", "Restez près de moi. Pas si près. Voilà. Non, revenez."],
	"guide": ["On commence par le moins cher ?", "Je veux voir ce que les touristes ne voient pas. Et la boutique.", "J'ai trois jours, deux genoux et une photo. Allons-y.", "Marchez devant. Si ça monte, je rentre."],
	"robot": ["Mon petit ! Il a maigri. Vous lui avez donné du courant ?", "Te voilà, toi ! ... Il dit que c'est vous qui avez bipé.", "Il m'a manqué ! Il ne dira rien, mais moi aussi.", "Viens là, mon grand ! ... Pas vous. Lui."],
	"fleurs": ["Pour moi ? C'est de qui ? ... Ne me dites pas que c'est de ma part.", "Des fleurs. La dernière fois, c'était une amende.", "Elles sont belles. C'est une erreur. Je les garde quand même.", "Dites à cette personne que oui. À tout hasard."],
	"danse": ["Vous dansez « comme une notice ». Montrez-moi la page trois.", "Vous voilà ? Bon. Je m'échauffe. Voilà.", "J'ai dit ce que j'ai dit. Et je le redis en rythme.", "À mon âge, on ne danse plus. On humilie. Allons-y."],
	"tail": ["Dites, on va au même endroit, ou vous n'avez pas d'idées ?", "Vous me suivez ? ... Vous me suivez. Bonjour.", "C'est drôle. Je fais demi-tour, et vous aussi.", "Je vous vois depuis trois rues. Rentrez, vous allez prendre froid."],
	"catch": ["Bon ! Je paie ! Mais vous courez vite, pour des gens polis.", "D'accord, d'accord ! J'allais justement... m'arrêter. De courir.", "Pouce ! Point de côté ! ... C'est bon. Vous avez gagné.", "Courir après quelqu'un de mon âge ! ... J'ai bien failli gagner."],
	"bouquet": ["Un bouquet ? Après tout ça ? ... Il est exactement comme je l'aurais choisi.", "Des fleurs ? Pour moi ? ... Bon. On est quittes. Presque.", "C'est un bouquet d'excuses ? ... Il en faudrait un pour moi, à offrir.", "Il a retenu mes fleurs préférées. C'est louche. C'est gentil."],
	"alibi": ["Moi ? Je n'étais pas là. Où ça ? Là où ça s'est passé. Que je ne connais pas.", "Ce n'est pas moi. Je dormais. Debout. Dans le noir. Juste en face.", "À cette heure-là, j'étais ailleurs. J'ai même une photo d'ailleurs.", "Je n'ai rien fait, rien vu, et ce n'est pas mon gant. ... Quel gant ? Oubliez le gant."],
}
# What the three others say of the one who did it: %s is their trade, then how their name begins, then their temper.
const CLUES := ["J'ai vu quelqu'un filer. Le métier ? %s, j'en mettrais ma main au feu. Enfin, une main.", "Son nom, je l'ai entendu à moitié. Ça commençait par « %s ».", "Ça se voit à la façon de courir. Du genre %s, si vous voulez mon avis."]


static func pay(key: String, rank: int) -> int:
	return int(roundf(ALL[key][2] * (1.0 + 0.18 * rank) / 5.0)) * 5


# Four people who do not have the same voice. first: one of them, already known; keep_off: those who are elsewhere.
static func _four(r: RandomNumberGenerator, first := -1, keep_off := []) -> Array:
	var out := [first] if first >= 0 else []
	for voice: String in CLIENTS:
		if first >= 0 and Citizens.one(first).voice == voice:
			continue
		var k := Citizens.with_voice(r.randi() % Citizens.MANY, [voice])
		while k in keep_off:
			k = Citizens.with_voice((k + 1) % Citizens.MANY, [voice])
		out.append(k)
	return out


# {title, text, who (an inhabitant), steps, pay, xp, hours, cost, scenes}
static func make(o: Dictionary) -> Dictionary:
	if o.key == "dossier":
		return dossier(o)
	var r := _rng(o.seed)
	var rank: int = o.rank
	var hard := mini(rank, 12)  # what gets harder stops somewhere: one must be able to do it
	var who := Citizens.with_voice(r.randi() % Citizens.MANY, CLIENTS)
	var other := (who + 1 + r.randi() % (Citizens.MANY - 1)) % Citizens.MANY
	var name: String = Citizens.one(who).name
	var them: String = Citizens.one(other).name
	var far := func(n: int) -> Array:
		var spots := []
		while spots.size() < n:
			var h := "home:%d" % (r.randi() % 75)
			if not h in spots:
				spots.append(h)
		return spots
	var known := ["cafe", "journal", "garage", "faculty", "station", "mairie", "clinique", "poste", "kiosk", "statue", "pier", "arcade", "casino", "airport", "mur1", "boutique4", "boutique9"]
	var some := func(n: int) -> Array:
		var spots := []
		var left := known.duplicate()
		while spots.size() < n:
			spots.append(left.pop_at(r.randi() % left.size()))
		return spots
	var g := {"title": "", "text": "", "who": who, "steps": [], "scenes": {}}
	match o.key:
		"service":
			g.title = "Renfort en salle"
			g.text = "Maud manque de bras. Elle en a commandé, ils arrivent mardi."
			g.steps = [{"do": "go", "to": "pizza_door", "near": 4.0, "text": "Va au Frenni Fazx"}, {"do": "job", "job": "salle", "need": 3 + hard / 2, "clean": rank >= 5, "text": "Sers les clients%s" % (", sans une erreur" if rank >= 5 else "")}]
		"cuisine":
			g.title = "Coup de feu en cuisine"
			g.text = "Chiku a perdu son commis. Il est dans le four à pain. Pour dormir."
			g.steps = [{"do": "game", "game": "cuisine", "level": hard, "times": 2 + hard / 4, "at": "pizza_prep", "text": "Prépare les commandes avec Chiku"}]
		"bar":
			g.title = "Une main au bar"
			g.text = "En bas, il y a du monde. Du monde à boulons."
			g.steps = [{"do": "under", "text": "Descends dans l'Underground, par la ruelle"}, {"do": "job", "job": "bar", "need": 3 + hard / 2, "text": "Sers les clients particuliers"}]
		"livraison":
			var doors: Array = far.call(3 + mini(3, hard / 2))
			g.title = "Des pizzas qui n'attendent pas"
			g.text = "%d cartons, %d adresses. À 60 degrés, on rembourse. À 50, on s'excuse." % [doors.size(), doors.size()]
			g.steps = [{"do": "pick", "spots": ["pizza_pass"], "thing": "pizza", "text": "Prends les cartons au passe-plat du Frenni Fazx"}, {"do": "race", "points": doors, "seconds": 70 + doors.size() * (52 - hard), "text": "Livre avant que ça refroidisse"}]
		"taxi":
			g.title = "Taxi de remplacement"
			g.text = "Le chauffeur est parti en vacances. En taxi."
			var stops: Array = some.call(4 + 2 * mini(2, hard / 3))
			for k in stops.size() / 2:
				g.steps.append({"do": "fare", "who": Citizens.with_voice((who + k * 29) % Citizens.MANY, CLIENTS), "from": stops[k * 2], "to": stops[k * 2 + 1], "seconds": 135 - hard * 3, "text": "%d%s course" % [k + 1, "re" if k == 0 else "e"]})
		"ambulance":
			var place: String = some.call(1)[0]
			g.title = "Ambulance bénévole"
			g.text = "%s est par terre et trouve le ciel « bien rangé ». La clinique attend." % name
			g.steps = [{"do": "fare", "who": who, "from": place, "to": "clinique", "seconds": 150 - hard * 4, "down": true, "text": "Conduis %s à la clinique" % name}]
		"pompiers":
			var fires := []
			var around: String = ["park_lawn", "beach", "faculty", "stage_front", "station"][r.randi() % 5]
			for k in 4 + mini(5, hard / 2):
				fires.append("%s~%d~11" % [around, k + r.randi() % 3])
			g.title = "Au feu (un petit)"
			g.text = "Un barbecue a pris confiance en lui. Il faut lui parler avec un extincteur."
			g.steps = [{"do": "pick", "spots": ["pompiers"], "thing": "extincteur", "text": "Prends un extincteur à la caserne"}, {"do": "fire", "spots": fires, "seconds": 190 - hard * 5, "text": "Éteins les foyers"}]
		"poste":
			var doors: Array = far.call(5 + mini(4, hard / 2))
			g.title = "La tournée"
			g.text = "%s a la jambe dans le plâtre et la sacoche pleine." % name
			g.steps = [{"do": "pick", "spots": ["poste"], "thing": "lettre", "text": "Prends la sacoche à la poste"}, {"do": "race", "points": doors, "seconds": 120 + doors.size() * (55 - hard), "text": "Fais la tournée"}]
		"depannage":
			g.title = "Dépannage"
			g.text = "La voiture de %s boude. Il faut la conduire chez Inès, doucement, sans la vexer." % name
			g.steps = [{"do": "bring", "car": ["berline", "break", "camionnette"][r.randi() % 3], "from": some.call(1)[0], "to": "garage", "bumps": maxi(2, 6 - hard / 2), "slow": 12.0, "text": "Conduis la voiture malade au garage"}]
		"photo":
			g.title = "Une photo pour le Petit Néon"
			g.text = "Léa veut %s en photo. « Naturel. Et de face. Et pas prévenu. »" % name
			g.steps = [{"do": "shoot", "who": who, "at": some.call(1)[0], "text": "Prends %s en photo" % name}, {"do": "go", "to": "journal", "near": 4.0, "text": "Porte la photo au journal"}]
		"musique":
			g.title = "Concert de trottoir"
			g.text = "Un chapeau par terre, un peu de rythme. Le chapeau est fourni."
			g.steps = [{"do": "go", "to": ["pier", "stage_front", "kiosk", "arcade"][r.randi() % 4], "near": 4.0, "text": "Va te mettre là où il y a du monde"}, {"do": "play", "song": "trottoir", "need": minf(0.75, 0.42 + hard * 0.025), "text": "Joue"}]
		"garde":
			g.title = "Garde rapprochée"
			g.text = "%s, %s, reçoit des lettres anonymes. Signées. Ses admirateurs approchent." % [name, STARS[r.randi() % STARS.size()]]
			g.steps = [{"do": "meet", "who": who, "at": "airport", "text": "Retrouve ton client à l'aérogare", "say": Citizens.says(who, SAID.garde)}, {"do": "guard", "who": who, "to": ["park", "statue", "kiosk"][r.randi() % 3], "waves": 2 + mini(3, hard / 3), "text": "Accompagne %s à pied, et tiens les autres à distance" % name}]
		"peche":
			g.title = "Commande de poisson"
			g.text = "Le poissonnier veut du frais. Le sien date de l'autre maire."
			g.steps = [{"do": "game", "game": "peche", "level": hard, "times": 3 + hard / 4, "at": "peche%d" % (1 + r.randi() % 3), "text": "Pêche"}, {"do": "go", "to": "boutique13", "near": 4.0, "text": "Porte le poisson à la poissonnerie"}]
		"plage":
			var bits := []
			for k in 6 + mini(6, hard):
				bits.append("beach~%d~26" % (k + r.randi() % 2))
			g.title = "Plage propre"
			g.text = "Des touristes sont passés. Ils ont laissé des souvenirs."
			g.steps = [{"do": "pick", "spots": bits, "thing": "canne", "text": "Ramasse ce qui traîne sur la plage"}]
		"guide":
			g.title = "Visite guidée"
			g.text = "%s veut voir la ville « comme les gens d'ici ». Sauf le lundi." % name
			var see: Array = some.call(3 + mini(2, hard / 4))
			g.steps = [{"do": "meet", "who": who, "at": "airport", "text": "Accueille %s à l'aérogare" % name, "say": Citizens.says(who, SAID.guide)}]
			for k in see.size():
				g.steps.append({"do": "go", "to": see[k], "near": 7.0, "lead": who, "text": "Emmène %s : étape %d sur %d" % [name, k + 1, see.size()]})
		"enquete":
			var truth := r.randi() % 4
			var four := _four(r)
			g.title = "Qui a fait ça ?"
			g.text = "Quelqu'un a %s. La mairie veut un nom. N'importe lequel, mais le bon." % CRIMES[r.randi() % CRIMES.size()]
			g.steps = [{"do": "ask", "who": four, "good": truth, "spots": some.call(4), "text": "Interroge les quatre suspects, puis dénonce le bon"}]
		"vedette":
			g.title = "Chauffeur de vedette"
			g.text = "%s, %s, a un avion. L'avion aussi a un horaire." % [name, STARS[r.randi() % STARS.size()]]
			g.steps = [{"do": "fare", "who": who, "from": ["casino", "mairie", "pier"][r.randi() % 3], "to": "airport", "seconds": 170 - hard * 4, "gang": true, "text": "Conduis ta vedette à l'avion, sans te faire rattraper"}]
		"mecano":
			g.title = "Réparation express"
			g.text = "Inès a trois voitures et deux mains. Il en manque quatre."
			g.steps = [{"do": "game", "game": "reparation", "level": hard, "times": 2 + hard / 4, "at": "garage_lift", "text": "Aide Inès au garage"}]
		"bureau":
			var where: String = ["shanghai", "bangkok", "paris"][r.randi() % 3]
			g.title = "Intérim : %s" % {"shanghai": "Shanghai", "bangkok": "Bangkok", "paris": "Paris"}[where]
			g.text = {"shanghai": "La journée finit à 18 h. Personne ne l'a jamais vérifié.", "bangkok": "Le travail d'abord, sérieusement. Après, tout le monde s'en moque.", "paris": "« Un petit point rapide », disent-ils."}[where]
			g.steps = [{"do": "go", "to": "airport_desk", "near": 3.0, "text": "Prends l'avion, à l'aérogare"}, {"do": "office", "country": where, "level": hard, "text": "Fais ta journée"}]
		"robot":
			var lost: String = LOST[r.randi() % LOST.size()]
			g.title = "Avis de recherche"
			g.text = "%s a perdu %s. Il bipe quand on approche. Il bipe plus vite quand il a peur." % [name, lost]
			g.steps = [{"do": "seek", "at": "%s~%d~16" % [["park_lawn", "beach", "faculty", "warehouse", "station"][r.randi() % 5], r.randi() % 40], "text": "Retrouve %s : écoute les bips" % lost}, {"do": "meet", "who": who, "at": some.call(1)[0], "text": "Rends-le à %s" % name, "say": Citizens.says(who, SAID.robot)}]
		"fleurs":
			g.title = "Fleurs sans signature"
			g.text = "Quelqu'un veut offrir des fleurs à %s. Quelqu'un ne veut pas dire qui." % name
			g.steps = [{"do": "pick", "spots": ["boutique4"], "thing": "bouquet", "text": "Prends le bouquet chez le fleuriste"}, {"do": "meet", "who": who, "at": some.call(1)[0], "text": "Donne-le à %s" % name, "say": Citizens.says(who, SAID.fleurs)}]
		"sport":
			g.title = "Coach remplaçant"
			g.text = "Au Muscle Mou, le coach s'est fait mal en regardant quelqu'un forcer."
			g.steps = [{"do": "game", "game": "muscu", "level": hard, "times": 2 + hard / 5, "at": "gym", "text": "Montre l'exemple au gymnase de la plage"}]
		"tournee":
			var doors: Array = far.call(6 + mini(4, hard / 2))
			g.title = "La tournée du Père Noël"
			g.text = "Le vrai a une tendinite. Il a dit : « quelqu'un de gentil, avec le permis »."
			g.steps = [{"do": "pick", "spots": ["park_east"], "thing": "cadeau", "text": "Prends la hotte au pied du sapin, dans le parc"}, {"do": "race", "points": doors, "seconds": 130 + doors.size() * (55 - hard), "text": "Pose un cadeau devant chaque porte", "leave": "cadeau"}]
		"pickpocket":
			g.title = "Mains légères"
			g.text = "Il y a dans cette ville des poches bien trop lourdes. C'est mauvais pour le dos."
			g.steps = [{"do": "count", "stat": "stolen", "need": 3 + hard / 3, "text": "Fais les poches des passants"}]
		"voiture":
			g.title = "Commande spéciale"
			var kind: String = ["taxi", "break", "camionnette", "berline"][r.randi() % 4]
			g.text = "Un client veut %s. Pas une facture : %s." % [{"taxi": "un taxi", "break": "un break", "camionnette": "une camionnette", "berline": "une berline"}[kind], {"taxi": "un taxi", "break": "un break", "camionnette": "une camionnette", "berline": "une berline"}[kind]]
			g.steps = [{"do": "bring", "car": kind, "from": "home:%d" % (r.randi() % 75), "to": "planque_porte", "bumps": maxi(3, 8 - hard / 2), "heat": 1 + mini(2, hard / 4), "text": "Vole la voiture et mène-la à la planque du port"}]
		"contrebande":
			g.title = "Colis sans question"
			g.text = "Dans le coffre : %s. Personne ne pose de questions, et la réponse est non." % CARGO[r.randi() % CARGO.size()]
			g.steps = [{"do": "pick", "spots": ["dock"], "thing": "colis", "text": "Prends la marchandise sur le quai"}, {"do": "race", "points": some.call(2 + mini(2, hard / 4)), "seconds": 230 - hard * 5, "heat": 1 + mini(2, hard / 3), "text": "Livre avant que la Brigade ne comprenne"}]
		"course":
			var turns: Array = some.call(5 + mini(3, hard / 3))
			g.title = "Course de nuit"
			g.text = "Pas de règles, sauf une : on s'excuse après."
			g.steps = [{"do": "rally", "points": turns, "rivals": 2 + mini(1, hard / 4), "level": hard, "text": "Passe tous les points avant les autres"}]
		"distributeur":
			g.title = "Distributeur récalcitrant"
			g.text = "Il refuse les billets froissés. On va lui apprendre la vie."
			g.steps = [{"do": "game", "game": "piratage", "level": 2 + hard, "times": 1 + hard / 4, "at": "distributeur%d" % (1 + r.randi() % 6), "heat": 2, "text": "Pirate le distributeur"}, {"do": "lose", "stars": 2, "text": "Sème la Brigade"}]
		"graffiti":
			var walls := []
			for k in 2 + mini(4, hard / 2):
				walls.append("mur%d" % (1 + (o.seed + k * 3) % 7))
			var one_each := []
			for w: String in walls:
				if not w in one_each:
					one_each.append(w)
			g.title = "Mur d'expression"
			g.text = "Un artiste a des idées, le vertige et un casier. Il cherche une main."
			g.steps = [{"do": "spray", "spots": one_each, "heat": 1, "text": "Repeins ces murs sans traîner"}]
		"filature":
			var way: Array = some.call(2)
			g.title = "Filature"
			g.text = "%s rentre tard et sourit trop. On veut savoir où ça se passe." % name
			g.steps = [{"do": "tail", "who": who, "from": way[0], "to": way[1], "text": "Suis %s de loin, sans te faire voir" % name}, {"do": "go", "to": "kiosk", "near": 4.0, "text": "Fais ton rapport au kiosque du parc"}]
		"recouvrement":
			g.title = "Recouvrement aimable"
			g.text = "%s doit %s. On récupère avec le sourire, et en courant." % [name, DEBTS[r.randi() % DEBTS.size()]]
			g.steps = [{"do": "catch", "who": who, "at": some.call(1)[0], "text": "Rattrape %s" % name}]
		"cambriolage":
			var house: String = ["c1", "c1", "c2", "c2", "c3"][mini(4, r.randi() % (2 + mini(3, rank)))]
			g.title = {"c1": "Un appartement bien rangé", "c2": "Une villa trop grande", "c3": "Carat & Fils"}[house]
			g.text = {"c1": "Les occupants dorment. Leur télé aussi.", "c2": "Trois salons, deux occupants, zéro chien. Le chien, c'est le propriétaire.", "c3": "Tout brille, surtout la nuit. Il y a des caméras et un gardien fatigué."}[house]
			g.steps = [{"do": "rob", "house": house, "need": {"c1": 150, "c2": 260, "c3": 420}[house] + hard * 15, "text": "Sors avec assez de marchandise"}, {"do": "go", "to": "planque_porte", "near": 4.0, "text": "Mets ton butin à l'abri, à la planque du port"}]
		"coup":  # from the plan board: which house, and whether it is hard
			var house: String = o.get("house", "c1")
			var tough: bool = o.get("hard", false)
			g.title = {"c1": "Coup : un appartement", "c2": "Coup : la villa", "c3": "Coup : Carat & Fils", "c4": "Coup : la Banque du Découvert"}[house]
			g.text = "Un plan sur un mur, un sac vide, et toi. Le butin fait la paie."
			g.steps = [{"do": "rob", "house": house, "hard": tough, "need": int({"c1": 90, "c2": 150, "c3": 240, "c4": 600}[house] * (1.5 if tough else 1.0)), "text": "Va à la porte marquée, et entre sans sonner"}]
		"banque":
			g.title = "La Banque du Découvert"
			g.text = "Trois préparatifs, un coup. Les Fusibles ont avancé l'argent du matériel : ils veulent leur part, ou la tienne."
			g.steps = [{"do": "shoot", "who": Citizens.who_works(11, o.seed), "at": "boutique11", "text": "Préparatif 1 : photographie le banquier et ses horaires"}, {"do": "bring", "car": "camionnette", "from": some.call(1)[0], "to": "planque_porte", "bumps": 6, "heat": 1, "text": "Préparatif 2 : trouve une camionnette"},
				{"do": "pick", "spots": ["warehouse_in", "crate", "garage_lift"], "thing": "outils", "text": "Préparatif 3 : rassemble le matériel"}, {"do": "rob", "house": "c4", "need": 1200 + hard * 60, "text": "Le coup : vide la salle des coffres"}, {"do": "lose", "stars": 4, "text": "Sème toute la Brigade"}, {"do": "go", "to": "planque_porte", "near": 4.0, "text": "Partage à la planque"}]
		"evasion":
			g.title = "Liberté pour les grille-pain"
			g.text = "La Brigade en garde onze. L'un d'eux a un nom."
			g.steps = [{"do": "go", "to": "pound", "near": 12.0, "text": "Va à la fourrière"}, {"do": "sneak", "zone": "fourriere", "to": "pound_gate", "text": "Atteins la cage sans te faire voir"}, {"do": "lose", "stars": 1 + mini(3, hard / 3), "text": "File, avec le grille-pain sous le bras"}, {"do": "go", "to": "boutique8", "near": 4.0, "text": "Rends-le à sa famille, à l'Électro-ménage"}]
		"danse":
			g.title = "Duel de danse"
			g.text = "%s dit que tu danses « comme une notice ». Il y a une mise." % name
			g.steps = [{"do": "meet", "who": who, "at": ["stage_front", "arcade", "pier"][r.randi() % 3], "text": "Trouve %s" % name, "say": Citizens.says(who, SAID.danse)}, {"do": "play", "song": "danse", "need": minf(0.8, 0.45 + hard * 0.025), "text": "Danse"}]
		"dette":
			var sum := 120 + rank * 60
			g.title = "La dette"
			g.text = "Les Fusibles se souviennent d'un service rendu. Toi, non. Ils veulent %d €, ou un voyage. Avant l'heure, sinon ils viennent." % sum
			g.steps = [{"do": "meet", "person": "disjoncteur", "at": "dock", "text": "Va voir Disjoncteur sur le quai", "say": "On est quittes si tu déplaces quelque chose. Ne demande pas quoi."}, {"do": "bring", "car": "camionnette", "from": "warehouse_in", "to": some.call(1)[0], "bumps": 5, "heat": 1 + mini(2, hard / 4), "text": "Conduis leur camionnette, sans une bosse"}]
			g.ransom = sum
		"saisie":
			g.title = "Les cadeaux saisis"
			g.text = "La Brigade a confisqué les cadeaux : « ils clignotent ». Il faut les rendre avant le réveillon."
			g.steps = [{"do": "go", "to": "pound", "near": 12.0, "text": "Va à la fourrière"}, {"do": "sneak", "zone": "fourriere", "to": "pound_gate", "text": "Atteins la réserve sans te faire voir"}, {"do": "lose", "stars": 2, "text": "Sème la Brigade avec la hotte"}, {"do": "go", "to": "park_east", "near": 5.0, "text": "Remets les cadeaux au pied du sapin"}]
	g.pay = pay(o.key, rank)
	g.xp = 20 + g.steps.size() * 8 + hard * 4
	g.hours = ALL[o.key][3]
	g.cost = ALL[o.key][4]
	g.side = o.side
	return g


# --- the endless dossiers: four chapters each, three inhabitants, and what comes of it ---

const CHAPTERS := ["L'affaire", "Le retournement", "Le face-à-face", "L'épilogue"]
# {v}: the one who asks for help, {o}: the other one, {a}: the one who tags along. Written to fit a woman as well as a man.
const TALES := {
	"chantage": ["Chantage à la photo", ["Chaque matin, {v} reçoit une photo : on y voit {v}, en train de recevoir la photo de la veille.", "Qui envoie les photos ne se trouve pas derrière l'appareil. Mais devant.", "{o} ne nie rien. {o} demande seulement si c'était un bon profil.", "{v} a gardé une photo. La seule où il y a quelqu'un d'autre."]],
	"rivalite": ["Deux enseignes pour une rue", ["{v} et {o} vendent la même chose, en face l'un de l'autre, depuis vingt ans. Personne n'a jamais rien acheté.", "Quelqu'un achète, maintenant. Des deux côtés. Et revend au milieu.", "{o} propose une trêve. Avec un contrat de quarante pages.", "Il n'y a plus qu'une enseigne. Elle clignote des deux côtés."]],
	"disparition": ["Un avis de présence", ["{v} a disparu, dit {v}. Personne n'a lancé de recherches. C'est louche.", "Quelqu'un vit avec le nom de {v}, ses horaires et son sandwich.", "{o} voulait juste essayer une autre vie. La sienne était en réparation.", "La vie de {v} se partage, maintenant. Un jour sur deux. Le dimanche, personne."]],
	"tresor": ["Le trésor du phare sans phare", ["{v} a trouvé une carte. Il y a une croix. Il y a aussi un horaire d'ouverture.", "La carte est fausse, mais le trou est vrai.", "{o} creuse depuis onze ans au mauvais endroit. À un mètre près.", "Dans le coffre : une autre carte, et un mot. « Encore ? »"]],
	"rumeur": ["On dit que", ["On dit que {v} est un robot. {v} l'a entendu dire. {v} commence à se poser des questions.", "La rumeur vient d'un seul téléphone. Il est en panne depuis mars.", "{o} avait dit « robuste ». Le reste, c'est le vent.", "Test officiel : {v} n'est pas un robot. {v} a demandé à refaire le test. Deux fois."]],
	"concours": ["Le plus beau balcon", ["{v} veut gagner le concours du plus beau balcon. {v} n'a pas de balcon.", "Le jury a été acheté. Avec des géraniums.", "{o} a trois balcons et aucune visite. {o} propose un échange.", "Le premier prix est un balcon. Il est livré mardi."]],
	"heritage": ["L'héritage de deux pièces", ["Une grand-tante a laissé à {v} un distributeur de boissons. Il refuse de rendre la monnaie, et le testament.", "Le distributeur parle, la nuit. Avec la voix de la grand-tante. Il réclame des pièces de deux.", "{o} avait enregistré la voix. Pour une collection. La collection compte une voix.", "Le distributeur a rendu la monnaie. Vingt ans de monnaie. Et une photo de famille, un peu collante."]],
	"double": ["Deux fois le même sourire", ["Dans la rue, {v} a croisé {v}. L'autre marchait mieux.", "C'est un robot. Un modèle de salon, loué pour les repas de famille.", "{o} le sous-loue à la semaine. Toute la ville l'a eu. Il a reçu trois demandes en mariage.", "Le robot garde les dimanches chez la tante. Elle n'a rien dit. Elle le préfère."]],
	"plafond": ["Les pas du dessus", ["Au-dessus de chez {v}, on marche toute la nuit. Il n'y a pas d'étage au-dessus.", "Les pas viennent d'en dessous. C'est la maison qui est à l'envers, sur le plan.", "{o} a dessiné le plan. Ce jour-là, la feuille aussi était à l'envers.", "On a retourné le plan. Les pas ont cessé. {v} ne dort plus : c'est trop calme."]],
	"recette": ["La soupe volée", ["On a volé la recette de soupe de {v}. Elle tenait en une ligne : « de l'eau ».", "La soupe est à la carte de quatre restaurants. À douze euros. Avec une feuille dessus.", "{o} jure que la feuille, c'est son idée. Le reste, c'est de l'eau.", "{v} et {o} ouvrent un restaurant. Un plat, deux versions : avec la feuille, et sans."]],
	"lettre": ["Le courrier de 1987", ["{v} a reçu une lettre d'amour postée en 1987. Elle n'est pas signée. Elle sent la pizza.", "L'écriture est la même que sur l'enseigne du vieux Frenni Fazx.", "{o} avait écrit la lettre, et l'avait confiée à un robot. Le robot attendait le bon moment.", "{v} a répondu. Une phrase. Le robot est reparti la porter. Il marche lentement."]],
	"averse": ["Il ne pleut que là", ["Il pleut sur la fenêtre de {v}. Seulement là. Depuis mardi.", "Au-dessus de la fenêtre : un tuyau, un arrosoir, et un mode d'emploi annoté.", "{o} voulait qu'on remarque ses plantes. On n'a remarqué que la pluie.", "Les deux fenêtres ont des plantes, maintenant. Il pleut un jour sur deux, d'un commun accord."]],
	"statue": ["La statue a tourné la tête", ["Selon {v}, la statue a bougé. Hier elle regardait la mer. Ce matin, elle regarde la banque.", "Ce n'est pas la statue. C'est la place qui tourne. Un petit peu, chaque nuit.", "{o} pousse la place depuis quatorze ans. Pour avoir le soleil au petit déjeuner.", "La mairie a voté : la place continuera de tourner. On changera juste le plan."]],
	"chaussure": ["Une chaussure, une seule", ["Chaque jour, {v} trouve une chaussure devant sa porte. Toujours la gauche.", "À l'autre bout de la ville, quelqu'un trouve chaque jour la droite.", "{o} a acheté trois cents paires sans regarder la pointure, et les distribue, par politesse.", "{v} a retrouvé les chaussures droites, et la personne qui va avec. Les paires vont très bien ensemble."]],
	"greve": ["Le grille-pain qui avait des droits", ["Le grille-pain de {v} refuse de griller. Il a cité l'article 12.", "Il a un avocat. C'est un micro-ondes. Il rend sa plaidoirie en trente secondes.", "{o} leur donne des cours du soir. Droit, poésie, et comment faire semblant d'être en panne.", "Accord signé : trois tranches par jour, le dimanche libre, et on dit « s'il te plaît »."]],
	"heure": ["Treize heures du matin", ["La montre de {v} avance d'une heure. Celles de sa rue aussi. Le reste de la ville, non.", "Quelqu'un a volé une heure. Une vraie. On l'a revue à Shanghai, en pleine réunion.", "{o} avait un rendez-vous, et une heure de retard. {o} a pris la première qui passait.", "L'heure a été rendue, un peu usée. Toute la rue a fait la sieste avec."]],
}
# How each chapter is told: who says what around the tale. "?": the player answers.
const TURNS := [[
	[["{v}", "On m'a parlé de vous : « quelqu'un qui finit ce qu'il commence ». C'est rare. Moi, je n'ai jamais"], ["me", "..."], ["voix", "{tale}"], ["{a}", "Moi, je suis là pour aider. Enfin, pour voir. Enfin, je suis là."]],
	[["{a}", "Approchez. Pas trop. Voilà. On nous écoute, mais c'est moi."], ["voix", "{tale}"], ["?", [["Je m'en occupe.", "{v}", "Déjà ? Je n'avais pas fini de m'inquiéter."], ["Et si c'était vous ?", "{a}", "J'y ai pensé. J'ai un alibi. Il est en train de sécher."]]]],
	[["{v}", "Vous avez une tête à garder un secret. C'est un compliment. Ne la montrez à personne."], ["voix", "{tale}"], ["{v}", "J'ai prévenu la Brigade. On m'a demandé si un grille-pain était impliqué."], ["{a}", "J'ai dit « peut-être ». Je ne voulais pas les décevoir."]],
	[["voix", "{tale}"], ["{v}", "Voilà. Dit comme ça, ça a l'air bête. J'ai essayé de le dire autrement. C'est pire."], ["?", [["Commençons par le début.", "{a}", "C'était le début. Il n'y a pas grand-chose avant."], ["Combien ?", "{v}", "Combien de quoi ? ... Ah. Combien. Oui. Il y a une enveloppe. Elle est fine, mais sincère."]]]],
], [
	[["{a}", "J'ai trouvé quelque chose. Je ne sais pas quoi, mais ça change tout."], ["voix", "{tale}"], ["{v}", "Alors depuis le début... Non. Attendez. Depuis le début de quoi ?"]],
	[["{v}", "Je n'ai pas dormi. J'ai fait des fiches. J'ai égaré les fiches."], ["voix", "{tale}"], ["?", [["C'est certain ?", "{a}", "À soixante pour cent. Les quarante autres me font peur."], ["Je le savais.", "{v}", "Et vous n'avez rien dit ? ... Vous feriez un très bon suspect."]]]],
	[["{a}", "Ne regardez pas derrière vous. ... Bon. C'était une poubelle. Mais elle avait l'air de savoir."], ["voix", "{tale}"], ["{v}", "Je vais m'asseoir. Il n'y a pas de banc. Je m'assieds quand même."]],
	[["{v}", "Je croyais que ça irait mieux aujourd'hui. Aujourd'hui aussi croyait ça."], ["voix", "{tale}"], ["?", [["Qui savait ?", "{a}", "Tout l'immeuble. Et le facteur. Et la concierge du facteur."], ["Restez ici. J'y vais.", "{v}", "Je reste. Je reste très bien. C'est ce que je fais de mieux."]]]],
], [
	[["{o}", "Vous avez mis du temps. J'ai eu froid deux fois."], ["voix", "{tale}"], ["{a}", "On peut encore s'arranger. Ou courir. Je propose de courir."]],
	[["{o}", "Avant toute chose : j'ai fait un gâteau. Il ne prouve rien."], ["voix", "{tale}"], ["?", [["Pourquoi avoir fait ça ?", "{o}", "Il ne se passe jamais rien, le mardi. J'ai voulu aider le mardi."], ["(Prendre une part de gâteau.)", "{o}", "Vous voyez. On est déjà presque d'accord."]]]],
	[["{v}", "Vous ! J'ai soupçonné tout le monde. Même le banc. Sauf vous."], ["{o}", "Franchement, j'attendais mieux d'une enquête."], ["voix", "{tale}"]],
	[["{a}", "Je propose qu'on se calme. J'ai apporté des chaises. Deux. On est quatre."], ["voix", "{tale}"], ["?", [["On peut régler ça autrement.", "{o}", "Autrement ? J'ai justement des amis qui s'appellent comme ça."], ["Tout le monde vous cherche.", "{o}", "Tout le monde ? ... Il fallait commencer par là. Je me serais mieux coiffé la conscience."]]]],
], [
	[["voix", "{tale}"], ["{v}", "Je vous dois une fière chandelle. J'en ai une. Elle est fière."], ["{a}", "Et moi ? ... Non, rien. J'ai passé un bon moment."]],
	[["voix", "{tale}"], ["?", [["On recommence quand ?", "{a}", "J'ai déjà une piste. Elle est fausse, mais elle est jolie."], ["Restez loin des ennuis.", "{v}", "J'essaierai. Ils ont mon adresse."]]]],
	[["{v}", "Tout est rentré dans l'ordre. Un ordre un peu bizarre, mais c'est le nôtre."], ["voix", "{tale}"], ["{a}", "Si on vous demande, je n'étais pas là. Sauf si on vous demande qui a tout trouvé."]],
	[["{a}", "Je vais écrire un livre sur cette affaire. J'ai déjà le titre. Il manque l'intérieur."], ["voix", "{tale}"], ["{v}", "Vous passerez manger ? Il y aura de la soupe. Ou un silence. On verra."]],
]]


# Whose voices {v}, {o} and {a} have, by the seed of the dossier. As it also says which turn each chapter takes, a line of
# TURNS is always said by the same voice: that of the trio (turn - chapter) % 4.
const TRIOS := [["rue_f0", "rue_m1", "rue_m3"], ["rue_m2", "rue_f3", "rue_f1"], ["rue_f3", "rue_m2", "rue_m0"], ["rue_m1", "rue_f0", "rue_f2"]]


# o: {key "dossier", seed, rank, part 0 to 3, id}
static func dossier(o: Dictionary) -> Dictionary:
	var r := _rng(o.seed * 17 + 5)
	var kinds := TALES.keys()
	var kind: String = kinds[(o.seed * 7) % kinds.size()]  # all of them before one comes back
	var three: Array = TRIOS[o.seed % 4].map(func(v: String) -> int: return Citizens.with_voice(r.randi() % Citizens.MANY, [v]))
	var names := {"v": Citizens.one(three[0]).name, "o": Citizens.one(three[1]).name, "a": Citizens.one(three[2]).name}
	var part: int = o.get("part", 0)
	var hard := mini(o.rank, 12)
	var where: Array = ["park_lawn", "kiosk", "pier", "statue", "faculty", "stage_front", "bridge_view", "mairie"]
	var place: String = where[(o.seed + part * 3) % where.size()]
	var next: String = where[(o.seed + part * 3 + 2) % where.size()]
	var tale: String = (TALES[kind][1][part] as String).format(names)
	var who_says := func(who: String) -> String: return {"{v}": "c%d" % three[0], "{o}": "c%d" % three[1], "{a}": "c%d" % three[2]}.get(who, who)
	var lines := []
	for l: Array in TURNS[part][(o.seed + part) % TURNS[part].size()]:
		if l[0] == "?":
			lines.append(["?", l[1].map(func(a: Array) -> Array: return [a[0], who_says.call(a[1]), a[2]])])
		else:
			lines.append([who_says.call(l[0]), (l[1] as String).replace("{tale}", tale)])
	var cast := {"c%d" % three[0]: [place + "~1~2", "talk"], "c%d" % three[2]: [place + "~2~2", "idle"]}
	if part == 2:
		cast["c%d" % three[1]] = [place + "~4~3", "idle"]
	var g := {"title": "%s : %s" % [TALES[kind][0], CHAPTERS[part]], "text": tale, "who": three[0], "three": three, "side": "ville" if o.seed % 2 == 0 else "rue", "scenes": {"d": {"cast": cast, "lines": lines}},
		"steps": [{"do": "go", "to": place, "near": 5.0, "text": "Retrouve %s" % names.v, "people": {"c%d" % three[0]: place + "~1~2", "c%d" % three[2]: place + "~2~2"}}, {"do": "cine", "id": "d"}]}
	var pool := _chapter(part, three, names, next, where[(o.seed + 5) % where.size()], hard, r)
	var first: int = (o.seed * 7 + o.seed / kinds.size() + part) % pool.size()
	g.steps.append_array(pool[first])
	if o.rank >= 3 and part < 3:  # longer, once one knows the town
		g.steps.append_array(pool[(first + 1 + r.randi() % (pool.size() - 1)) % pool.size()])
	g.pay = int(roundf((110 + part * 45) * (1.0 + 0.18 * o.rank) * (1.35 if g.steps.size() > 3 and part < 3 else 1.0) / 5.0)) * 5
	g.xp = 50 + part * 20
	g.hours = 24
	g.cost = "upset"
	return g


# What there is to do in a chapter: [steps] each.
static func _chapter(part: int, three: Array, names: Dictionary, next: String, after: String, hard: int, r: RandomNumberGenerator) -> Array:
	var bits := range(4 + hard / 4).map(func(k: int) -> String: return "%s~%d~12" % [next, k * 2 + r.randi() % 2])
	match part:
		0:
			var four := _four(r, three[1], three)
			var good := r.randi() % 4
			four[0] = four[good]
			four[good] = three[1]
			return [[{"do": "tail", "who": three[1], "from": next, "to": after, "text": "Suis %s de loin" % names.o}], [{"do": "shoot", "who": three[1], "at": next, "text": "Prends %s en photo" % names.o}],
				[{"do": "seek", "at": "%s~%d~14" % [next, r.randi() % 30], "text": "Cherche un indice : écoute les bips"}], [{"do": "pick", "spots": bits, "thing": "lettre", "text": "Rassemble les papiers que le vent a pris"}],
				[{"do": "ask", "who": four, "good": good, "spots": ["cafe", "journal", "poste", "boutique9"], "text": "Quatre personnes étaient là. Trouve celle qui ment"}]]
		1:
			return [[{"do": "catch", "who": three[1], "at": next, "text": "Rattrape %s" % names.o}], [{"do": "bring", "car": "berline", "from": next, "to": "garage", "bumps": 6, "heat": 1, "text": "Prends la voiture de %s et fais-la ouvrir par Inès" % names.o}],
				[{"do": "game", "game": "piratage", "level": 1 + hard, "times": 1, "at": "distributeur%d" % (1 + r.randi() % 6), "text": "Lis la mémoire du distributeur"}],
				[{"do": "sneak", "zone": "port", "to": "crate", "text": "Le dossier est dans une caisse, au port. Va le lire sans te faire voir", "decor": [["caisse", "crate_box"]]}],
				[{"do": "game", "game": "crochetage", "level": 1 + hard, "times": 1, "at": "home:%d" % (r.randi() % 75), "heat": 1, "text": "Ouvre la boîte aux lettres de %s" % names.o}],
				[{"do": "fare", "who": three[0], "from": next, "to": "airport", "seconds": 180 - hard * 4, "gang": true, "text": "On suit %s : mets tout le monde à l'abri à l'aérogare" % names.v}]]
		2:
			return [[{"do": "stun", "count": 3 + hard / 3, "at": "dock", "text": "%s a loué des bras : endors-les" % names.o, "arm": "impulsion"}], [{"do": "rally", "points": ["cafe", "garage", "faculty", "station", "pier"], "rivals": 1, "level": hard, "text": "Règle ça au volant"}],
				[{"do": "play", "song": "danse", "need": 0.5, "text": "Règle ça en dansant"}], [{"do": "guard", "who": three[0], "to": ["park", "statue", "kiosk"][r.randi() % 3], "waves": 2 + hard / 5, "text": "Raccompagne %s, et tiens les autres à distance" % names.v}],
				[{"do": "lose", "stars": 2 + mini(2, hard / 4), "text": "Quelqu'un a prévenu la Brigade. Sème-la"}], [{"do": "game", "game": "panier", "level": 1 + hard, "times": 1, "at": "panier", "text": "Règle ça au panier de basket"}]]
	return [[{"do": "go", "to": "beach", "near": 8.0, "text": "Raconte tout ça à la mer", "lead": three[0]}], [{"do": "go", "to": "pier", "near": 7.0, "text": "Va regarder la grande roue avec %s" % names.v, "lead": three[0]}],
		[{"do": "fare", "who": three[1], "from": next, "to": "airport", "seconds": 240, "text": "%s part se faire oublier : direction l'aérogare" % names.o}], [{"do": "play", "song": "trottoir", "need": 0.4, "text": "Une fin pareille, ça se chante"}],
		[{"do": "pick", "spots": ["boutique4"], "thing": "bouquet", "text": "Achète un bouquet chez le fleuriste"}, {"do": "meet", "who": three[1], "at": after, "text": "Porte-le à %s, de la part de %s" % [names.o, names.v], "say": Citizens.says(three[1], SAID.bouquet)}]]


# --- the three challenges of the day ---

# [stat, how many, text]: "%d" is how many
const CHALLENGES := [
	["served", 6, "Sers %d clients"], ["fares", 4, "Conduis %d clients en taxi"], ["talks", 10, "Parle à %d habitants"], ["jokes", 5, "Fais rire %d personnes"], ["km", 6, "Roule %d kilomètres"], ["jumps", 3, "Réussis %d sauts de tremplin"],
	["fish", 5, "Attrape %d poissons"], ["photos", 4, "Prends %d photos"], ["stolen", 4, "Fais %d poches"], ["walls", 3, "Repeins %d murs"], ["hoops", 8, "Marque %d paniers"], ["tips", 60, "Gagne %d € de pourboires"], ["stunned", 6, "Endors %d Fusibles ou rivaux"],
	["escaped", 2, "Sème la Brigade %d fois"], ["steps", 2500, "Marche %d mètres"], ["gifts", 2, "Offre %d cadeaux"], ["wins", 3, "Gagne %d fois au casino"], ["parcels", 5, "Livre %d colis ou pizzas"], ["helped", 3, "Rends service à %d habitants"],
	["dances", 2, "Gagne %d duels de danse"], ["confetti", 12, "Couvre %d personnes de confettis"], ["horns", 15, "Klaxonne %d fois (avec raison)"],
]


static func challenges(day: int, level: int) -> Array:
	var r := _rng(day * 911)
	var out := []
	var left := CHALLENGES.duplicate()
	for k in 3:
		var c: Array = left.pop_at(r.randi() % left.size())
		var need := int(c[1] * (1.0 + 0.04 * mini(level, 25)))
		out.append({"stat": c[0], "need": need, "text": c[2] % need, "pay": 40 + 6 * mini(level, 40), "xp": 30})
	return out
