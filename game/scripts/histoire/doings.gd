extends RefCounted
# What E does, here and now (interaction, use): speak to someone, take a car, use a place. And everything the panels ask for
# (panels.gd): the host checks, pays, changes what the story remembers and tells the others. The casino's wheel is here too:
# it turns with the jetons of the arcade mode, one purse for both.

const Session := preload("res://scripts/nuit/session.gd")
const Arcade := preload("res://scripts/nuit/nuit_model.gd")
const Wheel := preload("res://scripts/nuit/wheel.gd")
const Sound := preload("res://scripts/sound.gd")
const Model := preload("res://scripts/histoire/story_model.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Goods := preload("res://scripts/histoire/goods.gd")
const Gigs := preload("res://scripts/histoire/gigs.gd")
const Wear := preload("res://scripts/histoire/wear.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const People := preload("res://scripts/histoire/people.gd")
const Car := preload("res://scripts/histoire/car.gd")
const Quest := preload("res://scripts/histoire/quest.gd")
const Panels := preload("res://scripts/histoire/panels.gd")
const Table := preload("res://scripts/histoire/table.gd")

# spot: [how near, what E says, what it opens or asks, with what]
const USES := {
	"ascenseur": [2.4, "prendre l'ascenseur des sous-sols (mode arcade)", "ask", ["arcade", []]], "u_lift": [2.0, "prendre l'ascenseur des sous-sols (mode arcade)", "ask", ["arcade", []]],
	"underground": [2.2, "descendre à l'Underground", "down", 0], "u_door": [1.9, "remonter dans la ruelle", "up", 0],
	"airport_desk": [2.6, "voir les vols", "airport", 0], "pizza_till": [1.9, "parler travail, ou pizza", "till", 0], "pizza_counter": [1.7, "commander (9 €)", "ask", ["snack", ["pizza"]]],
	"flat_bed": [1.9, "dormir", "bed", "flat"], "flat_wardrobe": [1.6, "ouvrir la penderie", "wardrobe", 0], "flat_table": [1.5, "lire Le Petit Néon", "paper", 0], "flat_kitchen": [1.6, "se faire à manger", "ask", ["snack", ["maison"]]],
	"flat_sofa": [1.4, "s'asseoir", "sit", 0], "beach_sit": [1.5, "s'asseoir face à la mer", "sit", 0], "bureau_cafe": [1.4, "prendre un café", "ask", ["snack", ["cafe"]]],
	"journal": [2.4, "lire Le Petit Néon", "paper", 0], "kiosk": [2.2, "lire Le Petit Néon", "paper", 0], "ice": [2.2, "acheter une glace (4 €)", "ask", ["snack", ["glace"]]], "cafe_counter": [1.8, "commander un café (3 €)", "ask", ["snack", ["cafe"]]],
	"pier_wheel": [3.2, "monter sur la grande roue (5 €)", "ask", ["wheel", []]],
	"station": [3.0, "acheter un sandwich (5 €)", "ask", ["snack", ["sandwich"]]], "u_bar": [2.0, "boire un verre de quelque chose (6 €)", "ask", ["snack", ["huile"]]],
	"casino_shop": [2.0, "acheter des jetons", "tokens", 0], "casino_stand": [2.2, "jouer à la roulette", "wheel", 0], "casino_sous": [1.9, "jouer à la machine à sous", "table", "sous"],
	"casino_21": [1.9, "s'asseoir au vingt-et-un", "table", "21"], "casino_numeros": [1.9, "miser sur les numéros", "table", "numeros"],
	"garage_talk": [1.7, "voir le garage", "garage", 0], "garage_lift": [2.6, "s'occuper de tes voitures", "garage", 0], "auto_vendeur": [2.2, "voir les voitures à vendre", "dealer", 0], "auto_bureau": [2.2, "voir les voitures à vendre", "dealer", 0],
	"planque_comptoir": [1.8, "parler au receleur", "fence", 0], "planque_ordi": [1.6, "allumer l'ordinateur", "computer", 0], "planque_plan": [1.8, "regarder le tableau des coups", "plans", 0], "planque_stock": [2.0, "vider ton sac dans la réserve", "ask", ["empty_bag", []]], "planque_lit": [1.8, "dormir", "bed", "planque"],
	"gym_barre": [2.2, "soulever la barre", "ask", ["play", ["muscu"]]], "gym_banc": [2.0, "soulever, mais allongé", "ask", ["play", ["muscu"]]], "panier": [4.2, "lancer le ballon", "ask", ["play", ["panier"]]],
	"peche1": [1.9, "pêcher", "ask", ["play", ["peche"]]], "peche2": [1.9, "pêcher", "ask", ["play", ["peche"]]], "peche3": [1.9, "pêcher", "ask", ["play", ["peche"]]],
	"arcade_cabinet": [1.8, "jouer à Grille-pain contre l'espace (1 €)", "ask", ["play", ["grillepain"]]], "arcade_danse": [1.9, "monter sur la borne de danse (2 €)", "ask", ["play", ["borne"]]],
	"stage": [3.4, "prendre le micro", "ask", ["play", ["karaoke"]]], "faculty": [2.4, "suivre le cours du jour", "ask", ["play", ["cours"]]],
	"poste": [2.2, "demander une tournée de courrier", "ask", ["work", ["poste"]]], "pompiers": [2.4, "te porter volontaire", "ask", ["work", ["pompiers"]]], "clinique": [2.4, "entrer à la clinique", "clinic", 0], "mairie": [2.4, "entrer à la mairie", "hall", 0],
	"brigade": [2.4, "entrer à la Brigade", "brigade", 0], "pound_gate": [2.6, "reprendre une voiture à la fourrière", "cars", 0], "neotronique": [2.2, "sonner chez Néotronique", "ask", ["bell", []]],
}
# what: [price, energy, battery, words]
const SNACKS := {
	"pizza": [9, 70, 0, "Une pizza à 74 degrés. Le carton est livré avec de la littérature."], "maison": [0, 100, 0, "Des pâtes. Encore. Mais les tiennes."], "glace": [4, 25, 0, "Deux boules : vanille, et « l'autre ». L'autre est meilleure."],
	"cafe": [3, 30, 0, "Un café serré. Il a l'air de t'en vouloir."], "sandwich": [5, 45, 0, "Un sandwich triangle. Il a été carré, autrefois."], "huile": [6, 40, 0, "Ça brille, ça pique, ça sent le garage. Le corps comprend plus tard."],
	"ressort": [6, 60, 100, "Boisson « Ressort ». Même la lampe se sent mieux."], "trousse": [12, 100, 0, "Un pansement sur chaque problème. Certains tiennent."],
}
# Twenty jetons and twelve gnomes, somewhere in the town. "spot~k~metres": see places.gd. The gnomes stand beside the doors of houses.
const TOKENS := ["beach~5~17", "pier~3~4", "park_lawn~7~12", "faculty~4~9", "kiosk~2~7", "statue~5~7", "station~3~8", "alley~1~3", "warehouse~6~9", "pound~3~7", "airport~2~9", "casino~4~6", "mairie~5~7", "clinique~3~7", "gym~5~7", "poste~2~7", "pompiers~4~7", "bridge_view~3~6", "stage_front~8~9", "cafe~4~6"]
const GNOMES := [3, 9, 15, 21, 27, 33, 39, 45, 51, 57, 63, 69]
const WHEEL := ["outfit", 4, "colour", "outfit", "cash", "outfit", 12, "gift", "outfit", "again", "colour", 60]
const PAYS := [30, 15, 10, 5, 8, 20]  # three of a kind at the machine, sign by sign (table.gd, SIGNS)
const PRICES := {8: 45, 40: 200, 100: 450}

var story: Node
var tables := {}  # this machine: what is being played: "sous", "21", "numeros" -> what table.gd shows
var wheel: Node3D
var wheel_said := ""
var pet_with := 0  # the player the little robot rolls after
var _arcade: RefCounted  # host: the save of the arcade, for the jetons and the colours
var _rng := RandomNumberGenerator.new()
var _hands := {}  # host: player -> their hand of twenty-one
var _games := {}  # host: token -> [what, player, more]
var _token := 0
var _race := {}  # host: {id, k, goal, left}
var _later: Array = []  # [seconds, what to do then]
var _at := {}  # spot -> where, once and for all
var _watching := false
var _found := {}  # "t3" or "g3" -> node
var _hidden := []  # ["t3", where]
var _look_left := 0.0
var _robot: Node3D
var _beam: Node3D
var _mood := 0


func setup(of: Node) -> void:
	story = of
	_rng.randomize()
	story.scene_over.connect(_scene_over)


# --- what E would do ---

func interaction() -> Dictionary:
	var p: Vector3 = story.ear()
	if story.ride != null:
		return _in_car(p)
	if story.fair.cabin >= 0:
		return {"kind": "wheel_off", "text": "E : descendre"}
	var ahead: Vector3 = story.my_forward()
	for part: Object in [story.quest, story.jobs, story.crime, story.events]:
		var a: Dictionary = part.interaction(p, ahead)
		if not a.is_empty():
			return a
	var best := {}
	var least := INF
	var who: String = story.friends.near(p, ahead, 2.6)
	if who != "":
		least = _flat(story.friends.at(who) - p) - 0.7
		best = {"kind": "friend", "who": who, "text": "E : %s" % Folk.person(who).name}
	if story.land == "underground":
		var guest: Array = story.club.near(p, ahead)
		if not guest.is_empty() and guest[0] - 0.7 < least:
			least = guest[0] - 0.7
			best = guest[1]
	for spot: String in USES:
		var at: Vector3 = _where(spot)
		var d := _flat(at - p)
		if d < USES[spot][0] and absf(at.y - p.y) < 2.0 and d < least and _open(spot):
			least = d
			best = {"kind": "place", "spot": spot, "text": "E : %s" % USES[spot][1]}
	if story.land != "ville":
		return best
	for n in Panels.SHOPS.size():
		var d := _flat(_where("boutique%d" % n) - p)
		if d < 2.2 and d < least:
			least = d
			best = {"kind": "shop", "n": n, "text": "E : entrer (%s)" % Panels.SHOPS[n][0]}
	for n in range(1, 7):
		var d := _flat(_where("distributeur%d" % n) - p)
		if d < 1.7 and d < least:
			least = d
			best = {"kind": "machine", "text": "E : distributeur de billets"}
	if story.model.state.pet and _robot != null and _robot.visible and _flat(_robot.global_position - p) < minf(1.5, least):
		least = _flat(_robot.global_position - p)
		best = {"kind": "pet", "text": "E : Boulon"}
	elif not story.model.state.pet and _flat(_where("flat_pet") - p) < minf(1.4, least):
		best = {"kind": "pet", "text": "E : le coussin vide"}
	var car := _car_near(p, ahead)
	if car != null and _flat(car.global_position - p) - 1.6 < least:
		least = _flat(car.global_position - p) - 1.6
		best = {"kind": "car", "id": car.id, "text": "E : %s (%s)" % ["monter" if car.id >= 200 and car.id < 300 or car.riders.size() > 0 else "prendre cette voiture", Car.KINDS[car.kind].name]}
	var k: int = story.people.nearest(p, minf(2.3, least + 0.4), ahead)
	if k >= 0:
		best = {"kind": "citizen", "k": story.people.walkers[k].who, "text": "E : %s" % Citizens.one(story.people.walkers[k].who).name}
	return best


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _where(spot: String) -> Vector3:
	if not _at.has(spot):
		_at[spot] = Places.at(spot)
	return _at[spot] if _at[spot] != Vector3.INF else Vector3(9999, 0, 9999)


# Some places have their hours, or their conditions.
func _open(spot: String) -> bool:
	match spot:
		"arcade_danse", "stage":
			return not story.quest.live.get("do", "") in ["play", "still"]
		"u_bar":
			return story.friends.near(story.ear(), story.my_forward(), 2.0) == ""
	return true


func _in_car(p: Vector3) -> Dictionary:
	var c: Car = story.ride
	if absf(c.speed) < 4.0 and story.seat == 0:
		if _flat(_where("garage") - p) < 8.0 or _flat(_where("garage_lift") - p) < 6.0:
			return {"kind": "place", "spot": "garage_lift", "text": "E : entrer au garage"}
	return {"kind": "leave", "text": "E : descendre"} if absf(c.speed) < 9.0 else {}


# A car whose side is within reach.
func _car_near(p: Vector3, ahead: Vector3) -> Car:
	var best: Car = null
	var least := 1.35
	for c: Car in story.cars.values() + story.traffic.cars:
		if c.global_position.distance_squared_to(p) > 25.0 or absf(c.speed) > 5.0 or not c.visible or c.free_seat() < 0:
			continue
		var q := c.global_transform.affine_inverse() * p
		var d := Vector2(maxf(0.0, absf(q.x) - Car.KINDS[c.kind].wide), maxf(0.0, absf(q.z) - Car.KINDS[c.kind].long)).length()
		if d < least and (d < 0.8 or (c.global_position - p).normalized().dot(ahead) > 0.2):
			least = d
			best = c
	return best


# --- E ---

func use(a: Dictionary) -> void:
	var panels: RefCounted = story.ui.panels
	match a.kind:
		"quest":
			story.ask("step", [a.what, a.k])
		"camera":
			story.arms.photo(true)
		"job", "crime", "event":
			story.ask(a.kind, [a.what, a.k])
		"wheel_off":
			story.ask("wheel_off", [false])
		"friend":
			panels.friend(a.who)
		"guest":
			story.ask("guest", [a.n])
		"citizen":
			story.ask("stay", [a.k])
			panels.citizen(a.k)
		"shop":
			Sound.play("bell", -10.0)
			panels.boutique(a.n)
		"machine":
			panels.machine()
		"pet":
			panels.pet()
		"car":
			story.ask("board", [a.id, -1])
		"leave":
			story.ask("leave", [story.ride.way_out(story.seat), story.ride.rotation.y])
		"place":
			_use_place(a.spot)


func _use_place(spot: String) -> void:
	var u: Array = USES[spot]
	var panels: RefCounted = story.ui.panels
	var free: bool = not story.model.busy()
	match u[2]:
		"ask":
			story.ask(u[3][0], u[3][1])
		"down":
			story.go_under(true)
		"up":
			story.ui.fade(0.7, "")
			story.place_player(Places.at("alley"), Places.facing("alley") + PI)
		"sit":
			story.place_player(Places.at(spot), Places.facing(spot) + PI)
			story.pose = "sit"
		"paper":
			panels.phone("journal")
		"cars":
			panels.phone("voitures")
		"bed":
			panels.bed(u[3])
		"table":
			panels.table(u[3])
		"till":
			if story.model.state.shut == story.day():
				story.ui.toast("Fermé aujourd'hui. Maud a mis un mot sur la porte. Le mot n'est pas gentil.", "")
				return
			panels.choices("Frenni Fazx Burgers & Pizza", "Maud te regarde par-dessus la caisse. Elle a déjà compris.", [["Faire un service en salle", "work", ["service"], free], ["Aider Chiku en cuisine", "work", ["cuisine"], free], ["Livrer des pizzas", "work", ["livraison"], free], ["Commander une pizza (9 €)", "snack", ["pizza"]]])
		"airport":
			var ok: bool = free and story.model.rank("ville") >= Gigs.ALL.bureau[1]
			panels.choices("Aérogare de Baie-Néon", "Trois pays, trois façons de travailler. L'avion est petit, le retour est compris." if ok else "Les agences d'intérim ne prennent que des gens connus : rang %d en ville, et rien en cours." % Gigs.ALL.bureau[1],
				[["Une journée à Shanghai", "work", ["bureau", "shanghai"], ok], ["Une journée à Bangkok", "work", ["bureau", "bangkok"], ok], ["Une journée à Paris", "work", ["bureau", "paris"], ok]])
		"clinic":
			panels.choices("Clinique de la Baie", "« Asseyez-vous. Sauf si c'est ça qui fait mal. »", [["Se faire soigner (12 €)", "snack", ["trousse"]], ["Conduire l'ambulance", "work", ["ambulance"], free]])
		"hall":
			panels.choices("Mairie de Baie-Néon", "Le guichet est ouvert. Le guichetier, moins.", [["Guider les touristes", "work", ["guide"], free], ["Aider à une enquête", "work", ["enquete"], free], ["Se plaindre du bruit", "bell", []], ["Se plaindre du silence", "bell", []]])
		"brigade":
			var stars: int = story.heat.stars
			var ways := [["Se rendre, et payer %d €" % (Model.FINE * stars), "surrender", [], stars > 0], ["Demander s'ils embauchent", "bell", []]]
			if story.model.finished():  # free mode: with the Brigade, or without
				ways.push_front(["Renvoyer la Brigade à la maison" if story.model.state.brigade else "Remettre la Brigade en service, pour le sport", "patrols", [not story.model.state.brigade]])
			panels.choices("Brigade Anti-Robots", "Une affiche : « Clignez, on vous voit. »" if stars == 0 else "Ils te cherchent. Ils ne pensaient pas que tu viendrais.", ways)
		_:
			panels.call(u[2])


# --- host: what is asked ---

func asked(kind: String, args: Array, id: int) -> void:
	var m: RefCounted = story.model
	var s: Dictionary = m.state
	var name: String = story.name_of(id)
	match kind:
		"talk_to":
			var says: String = m.answer(name, args[0], int(args[1]))
			if says != "":
				story.tell("says", [args[0], says])
				story.count("talks", 1, id)
				story.gain(0, 5)
		"gift":
			var got: Array = m.give(name, args[0], args[1])
			if not got.is_empty():
				story.tell("says", [args[0], got[0]])
				story.tell("toast", [["Elle adore. (+%d)", "Elle est contente. (+%d)", "Ce n'était pas une bonne idée. (%d)"][0 if got[1] >= 10 else 1 if got[1] > 0 else 2] % got[1], "star" if got[1] > 0 else ""], id)
				story.count("gifts", 1, id)
		"date":
			_date(name, args[0], args[1], id)
		"walk_with":
			_walk_with(name, args[0], args[1], id)
		"outfit":
			if args[0] in Folk.GIRLS and (args[1] == "" or args[1] == "maud" or args[1] in s.clothes):
				if args[1] == "":
					s.wear.erase(args[0])
				else:
					s.wear[args[0]] = args[1]
				story.tell("sound", ["choice", story.peer_pos(id)])
		"dye":
			if args[0] in Folk.GIRLS and (args[1] == "" or args[1] in s.dyes_won.get(args[0], [])):
				s.dyes[args[0]] = args[1]
		"word":
			if m.say_word(name, args[0]):
				story.tell("says", [args[0], Folk.WORD[args[0]]])
				story.tell("sound", ["star"])
				story.gain(0, 60)
		"propose":
			if not story.scene_on() and m.propose(name, args[0]):
				story.play_scene("demande", args[0], id)
				story.gain(0, 90)
		"wed":
			if not story.scene_on() and m.marry(name, args[0]):
				story.play_scene("mariage", args[0], id)
				story.gain(0, 250)
		"part":
			m.break_up(name, args[0])
			story.tell("says", [args[0], Folk.PARTS[args[0]]])
			if story.friends.following.has(args[0]):
				story.tell("follow", [args[0], 0])
		"dance_with":
			if m.level(name, args[0]) >= 1:
				story.tell("dance", [args[0], id])
				if s.today.get("danced", 0) < 5:
					m.count("danced", 1)
					story.count("dances", 1, id)
					m.like(name, args[0], 1)
		"small_talk":
			var after: Array = Folk.SMALL_LATER.get(args[0], ["", []])
			var lines: Array = after[1] if after[0] in s.done else Folk.SMALL.get(args[0], [])
			if not lines.is_empty():
				_mood += 1
				story.tell("says", [args[0], lines[(_mood + s.day) % lines.size()]])
		"stay", "hail", "joke", "alms", "duel", "any_work", "steal":
			_with_citizen(kind, args, id)
		"visit":
			if m.found("shop%d" % int(args[0])):
				story.gain(0, 8)
		"snack":
			var n: Array = SNACKS.get(args[0], [0, 0, 0, ""])
			if m.pay(n[0]):
				story.tell("heal", [id, n[1], n[2]])
				story.tell("toast", [n[3], ""], id)
				story.tell("sound", ["glass", story.peer_pos(id)])
		"hat", "hair", "cloth", "look":
			_dress(kind, args[0], name)
		"clothes":
			if Wear.OUTFITS.has(args[0]) and not args[0] in s.clothes and Wear.OUTFITS[args[0]].price > 0 and m.pay(Wear.OUTFITS[args[0]].price):
				s.clothes.append(args[0])
				story.tell("toast", ["« %s » attend dans la penderie. Les filles aussi peuvent la mettre : va les voir." % Wear.OUTFITS[args[0]].name, "star"])
		"weekend":
			if _can_rest(id, 1440.0) and m.pay(45):
				story.tell("heal", [id, 100, 100])
				story.pass_time(1440.0, "Un jour plus tard. Le sable est resté dans les chaussures.")
		"sleep":
			_sleep(float(args[0]), id)
		"sell_fish":
			var n: int = s.bag.count("poisson") + s.stash.count("poisson")
			s.bag = s.bag.filter(func(t: String) -> bool: return t != "poisson")
			s.stash = s.stash.filter(func(t: String) -> bool: return t != "poisson")
			story.gain(n * Goods.LOOT.poisson[1])
		"pet":
			if not s.pet and not story.scene_on() and m.pay(Model.BOLT):
				s.pet = true
				story.play_scene("boulon", "", id)
		"pet_him":
			story.tell("pet_with", [0 if pet_with == id else id])
		"bank":
			if m.bank(int(args[0])):
				story.tell("sound", ["money", story.peer_pos(id)])
		"shop":
			if m.buy_shop(args[0]):
				story.tell("toast", ["%s : à toi, niveau %d. Premier versement demain matin." % [Goods.SHOPS[args[0]][0], s.shops[args[0]]], "money"])
				story.gain(0, 40)
		"share":
			if Goods.SHARES.has(args[0]) and m.buy_share(args[0], int(args[1])):
				story.tell("sound", ["money", story.peer_pos(id)])
		"tool":
			if m.buy_tool(args[0]):
				story.tell("toast", ["%s : le colis était déjà dans ton sac. On ne pose pas de questions." % Goods.TOOLS[args[0]][0], ""], id)
		"arm":
			if Goods.BULLETS.has(args[0]) and not args[0] in m.player(name).arms and m.pay(Goods.BULLETS[args[0]]):
				m.arm_with(name, args[0])
				story.tell("toast", ["Touches 1 à 3, ou la molette, pour la prendre en main. Clic droit pour viser.", ""], id)
		"empty_bag":
			var n: int = m.empty_bag()
			story.tell("toast", ["%d objet%s dans la réserve. Le receleur est au comptoir." % [n, "s" if n > 1 else ""] if n > 0 else "Ton sac est vide. Il en est fier.", ""], id)
		"sell_stash":
			var sum: int = m.sell_stash()
			if sum > 0:
				m.earn(-sum)
				story.gain(sum, 6 + sum / 40)
		"plan":
			if story.model.busy():
				story.tell("toast", ["Finis d'abord ce que tu as commencé.", ""], id)
			else:
				story.crime.plan(String(args[0]), bool(args[1]), id)
		"work":
			_work(String(args[0]), String(args[1]) if args.size() > 1 else "", id)
		"cab":
			_cab(String(args[0]), id)
		"my_car":
			if story.call_car(int(args[0]), story.peer_pos(id)):
				story.tell("toast", ["Ta voiture arrive. Elle est déjà là. Elle fait ça.", ""], id)
				story.tell("sound", ["horn", story.peer_pos(id)])
			else:
				story.tell("toast", ["Pas celle-là, pas maintenant.", ""], id)
		"free_car":
			if m.free_car(int(args[0])):
				story.tell("toast", ["La fourrière rend la voiture. Elle garde les tapis.", "money"], id)
		"car_buy":
			_buy_car(String(args[0]), id)
		"tune":
			_tune(int(args[0]), String(args[1]), args[2])
		"skin":
			if m.change_skin(args[0], args[1]):
				story.sync_now()
				story.tell("body", [args[0]])
				story.tell("says", [args[0], Folk.SKIN[args[0]][0 if args[1] else 1]])
		"surrender":
			var sum: int = mini(s.money, Model.FINE * story.heat.stars)
			if story.heat.stars > 0:
				s.money -= sum
				story.heat.clear()
				story.fined(id, sum)
		"patrols":
			if m.finished():
				s.brigade = bool(args[0])
				if not s.brigade:
					story.heat.clear()
				story.mark()
				story.tell("toast", ["La Brigade reprend du service. Elle a dit merci. Elle s'ennuyait." if s.brigade else "La Brigade rentre chez elle. Le capitaine a déjà mis ses pantoufles.", "red" if s.brigade else "star"])
		"bell":
			_mood += 1
			story.tell("toast", [["« Votre demande a été transmise à quelqu'un qui l'a transmise. »", "« Revenez avec le formulaire B-17. Il n'existe plus. »", "« On vous rappellera. » Personne n'a demandé ton numéro.", "Une voix dit : « Il n'y a personne. » C'est un interphone très honnête."][_mood % 4], ""], id)
		"jetons":
			if PRICES.has(int(args[0])) and m.pay(PRICES[int(args[0])]):
				_tokens(int(args[0]))
				story.tell("sound", ["money", story.peer_pos(id)])
		"spin":
			_spin()
		"slot":
			_slot(int(args[0]), id)
		"cards":
			_cards(String(args[0]), int(args[1]), id)
		"ball":
			_ball(int(args[0]), String(args[1]), id)
		"play":
			_play(String(args[0]), id)
		"played":
			_played(clampf(float(args[0]), 0.0, 1.0), int(args[1]))
		"got":
			_got(String(args[0]), id)
	story.mark()


# A player closed a panel: a hand left on the table is lost.
func closed(id: int) -> void:
	if _hands.has(id):
		_hands.erase(id)
		story.tell("table", ["21", {}], id)


# --- those one loves ---

func _date(name: String, who: String, where: String, id: int) -> void:
	if not Folk.DATES.has(where) or not (who in Folk.GIRLS or who in Folk.HUMANS) or story.model.busy() or story.scene_on():
		return
	if story.heat.stars > 0:
		story.tell("toast", ["Pas avec la Brigade aux trousses. Ça gâche les photos.", ""], id)
		return
	if story.model.no_date(name, who, where) != "":
		return
	story.model.went_out(name, who, where)
	story.count("dates", 1, id)
	story.play_scene("date:" + where, who, id)


func _scene_over(id: String, _faults: int) -> void:
	if not story.is_host():
		return
	if id.begins_with("date:"):
		story.pass_time(60.0, "Une heure plus tard...")
	elif id == "boulon":
		story.tell("pet_with", [story.scene_for()])


func _walk_with(name: String, who: String, on: bool, id: int) -> void:
	if not (who in Folk.GIRLS or who in Folk.HUMANS):
		return
	var s: Dictionary = story.model.step()
	if who in [s.get("with", ""), s.get("more", "")]:
		story.tell("says", [who, Folk.BUSY[who]])
	elif on and story.model.level(name, who) >= 1:
		story.tell("follow", [who, id])
		story.tell("says", [who, Folk.COMES[who]])
	elif not on and story.friends.following.has(who):
		story.tell("says", [who, Folk.STAYS[who]])
		story.tell("follow", [who, 0])


func _dress(kind: String, value: Variant, name: String) -> void:
	var m: RefCounted = story.model
	var p: Dictionary = m.player(name)
	match kind:
		"hat":
			if value != "" and not value in m.state.hats:
				if not Wear.FOR_PLAYERS.has(value) or not m.pay(Wear.FOR_PLAYERS[value][3]):
					return
				m.state.hats.append(value)
			p.hat = value
		"hair":
			if p.hair == value or value != "" and (not value in Goods.HAIRS or not m.pay(20)):
				return
			p.hair = value
		"cloth":
			if p.cloth == value or value != "" and (not value in Goods.CLOTHES or not m.pay(15)):
				return
			p.cloth = value
		"look":
			p.look = clampi(int(value), 0, Model.LOOKS - 1)
	story.sync_now()
	story.tell("wardrobe", [])


# --- the inhabitants ---

func _with_citizen(kind: String, args: Array, id: int) -> void:
	var k := int(args[0])
	if k < 0 or k >= Citizens.MANY:
		return
	var m: RefCounted = story.model
	var c := Citizens.one(k)
	var slot: int = story.people.slot(k)
	var p: Vector3 = story.peer_pos(id)
	var towards := Roads.flat(p)
	var f: Dictionary = m.folk(k)
	match kind:
		"stay":  # someone wants to speak to them: they stop and turn round
			story.people.does(slot, People.IDLE, 7.0, towards)
		"hail":
			var robots: bool = story.friends.with(id).any(func(w: String) -> bool: return is_odd(w))
			story.people.does(slot, People.TALK, 4.0, towards)
			_bubble(k, Citizens.line(k, f, f.turn, robots))
			m.spoke(k)
			story.count("talks", 1, id)
		"joke":
			var joke: String = Citizens.JOKES[_rng.randi() % Citizens.JOKES.size()]
			var fun := Citizens.laughs(k, f.turn)
			story.people.does(slot, People.IDLE, 2.6, towards)
			story.tell("peer_says", [id, joke])
			m.remember(k, "moque" if fun else "", 7 if fun else -3)
			m.state.folks[str(k)].turn += 1
			after(2.8, func():
				story.people.does(story.people.slot(k), People.CLAP if fun else People.IDLE, 3.0, towards)
				_bubble(k, Citizens.says(k, Citizens.LAUGHS if fun else Citizens.GROANS)))
			if fun:
				story.count("jokes", 1, id)
				story.gain(0, 4)
		"alms":
			if m.pay(10):
				m.remember(k, "don", 16)
				story.people.does(slot, People.WAVE, 3.0, towards)
				_bubble(k, Citizens.says(k, "alms"))
				story.gain(0, 6)
		"any_work":
			_any_work(k, slot, towards, id)
		"steal":
			if slot < 0:
				return
			var w: Dictionary = story.people.walkers[slot]
			var behind: bool = Vector2(sin(w.yaw), cos(w.yaw)).dot((towards - w.at).normalized()) < -0.1
			story.people.does(slot, People.IDLE, 14.0)
			_open_game("vol", 2 + m.rank("rue") / 2 + (4 if c.temper in ["nerveux", "curieux", "peureux"] else 0) - (3 if behind or story.peer_low(id) else 0), "steal", id, k, "%s regarde ailleurs. Pour l'instant." % c.first)
		"duel":
			if m.busy() or slot < 0:
				return
			if args[1] == "danse":
				story.people.does(slot, People.DANCE, 40.0, towards)
				_open_game("rythme:danse", 1 + m.rank("ville") / 2, "duel", id, k, "%s danse déjà. Fais mieux." % c.first)
			else:
				_start_race(k, id)


# People can see that she is a robot.
func is_odd(who: String) -> bool:
	return who in Folk.GIRLS and not who in story.model.state.human and not Wear.OUTFITS.get(story.model.state.wear.get(who, ""), {}).get("hides", false)


func _bubble(k: int, text: String) -> void:
	story.tell("bubble", [k, text])


# They know someone who needs someone. Once a day each.
func _any_work(k: int, slot: int, towards: Vector2, id: int) -> void:
	var m: RefCounted = story.model
	var side := "rue" if Citizens.one(k).secret.contains("Fusibles") or _rng.randf() < 0.25 else "ville"
	var keys := Gigs.ALL.keys().filter(func(key: String) -> bool: return Gigs.ALL[key][0] == side and Gigs.ALL[key][1] <= m.rank(side) and not key in Gigs.IMPOSED + Gigs.WINTER + Gigs.NIGHT + ["bureau"])
	story.people.does(slot, People.TALK, 4.0, towards)
	if m.folk(k).mood <= -20 or m.state.today.get("asked%d" % k, 0) > 0:
		_bubble(k, Citizens.says(k, "no_work"))
		return
	m.count("asked%d" % k, 1)
	m.state.stats.erase("asked%d" % k)
	_bubble(k, Citizens.says(k, "work"))
	var o := Gigs.offer(keys[_rng.randi() % keys.size()], int(m.now()) + k, m.rank(side))
	after(2.2, func(): story.quest.take(o, id))


# --- a race on foot against someone ---

func _start_race(k: int, id: int) -> void:
	if not _race.is_empty():
		return
	var from := Roads.flat(story.peer_pos(id))
	var best := Vector2.INF
	var least := INF
	for spot: String in ["cafe", "pizzeria", "casino", "arcade", "journal", "statue", "kiosk", "park_east", "faculty", "garage", "mairie", "poste", "pompiers", "station", "clinique", "gym", "stage_front", "pier", "ice", "neotronique"]:
		var at := Roads.flat(Places.at(spot))
		if absf(at.distance_to(from) - 75.0) < least:
			least = absf(at.distance_to(from) - 75.0)
			best = at
	if not story.people.hire(k, story.people.at_of(k)) >= 0:
		return
	_race = {"id": id, "k": k, "goal": best, "left": 60.0, "wait": 3.2}
	story.tell("race", [id, best])
	story.tell("countdown", [3], id)
	_bubble(k, Citizens.says(k, "race"))


func _run_race(delta: float) -> void:
	if _race.wait > 0.0:
		_race.wait -= delta
		if _race.wait <= 0.0:
			story.people.send(_race.k, _race.goal, true, People.CLAP)
		return
	_race.left -= delta
	var p: Vector3 = story.peer_pos(_race.id)
	var won := p != Vector3.INF and Roads.flat(p).distance_to(_race.goal) < 5.0
	var lost: bool = story.people.at_of(_race.k).distance_to(_race.goal) < 4.0 or _race.left < 0.0 or p == Vector3.INF or story.car_of(_race.id) != null
	if won or lost:
		_end_race(won)


func _end_race(won: bool) -> void:
	var r := _race
	_race = {}
	story.people.let_go(r.k)
	story.tell("race", [r.id, Vector2.INF])
	story.model.remember(r.k, "battu" if won else "perdu", 6)
	if won:
		story.count("wins", 1, r.id)
		story.gain(20, 15)
	_bubble(r.k, Citizens.says(r.k, "race_won" if won else "race_lost"))
	story.mark()


# --- time, work, ways ---

func _can_rest(id: int, minutes: float) -> bool:
	var why := ""
	if story.heat.stars > 0:
		why = "Pas avec une sirène dans l'oreille."
	elif story.scene_on() or story.quest.run.get("left", -1.0) > 0.0 or story.crime.inside() or story.jobs.in_office():
		why = "Pas maintenant."
	elif minutes >= 1000.0 and story.model.state.gigs.any(func(g: Dictionary) -> bool: return g.due < story.model.now() + minutes):
		why = "Tu as promis quelque chose avant demain. Regarde tes contrats."
	if why != "":
		story.tell("toast", [why, ""], id)
	return why == ""


func _sleep(hour: float, id: int) -> void:
	var minutes: float = story.model.until(hour)
	if minutes < 1.0:
		minutes = 1440.0
	if not _can_rest(id, minutes):
		return
	story.tell("heal", [id, 100, 100])
	story.pass_time(minutes, ["Tu rêves d'une pizza qui te commande.", "Tu dors. Quelqu'un remet la couverture. Il n'y a personne.", "Un rêve sans intérêt. Très reposant.", "Tu comptes les moutons. L'un d'eux clignote."][story.day() % 4])


func _work(key: String, more: String, id: int) -> void:
	var m: RefCounted = story.model
	if not Gigs.ALL.has(key) or story.quest.run.get("do", "") == "office":
		return
	var side: String = Gigs.ALL[key][0]
	if m.rank(side) < Gigs.ALL[key][1]:
		story.tell("toast", ["Pas avant le rang %d %s. Tu es au rang %d." % [Gigs.ALL[key][1], "en ville" if side == "ville" else "dans la rue", m.rank(side)], ""], id)
		return
	var seed_of := int(m.now() / 5.0) * 3 + absi(key.hash()) % 1000
	while more != "" and Gigs.make(Gigs.offer(key, seed_of, m.rank(side))).steps[-1].get("country", more) != more:
		seed_of += 1
	story.quest.take(Gigs.offer(key, seed_of, m.rank(side)), id)


func _cab(spot: String, id: int) -> void:
	var p: Vector3 = story.peer_pos(id)
	if not Places.has(spot) or p == Vector3.INF or story.land_of(p) != "ville" or story.car_of(id) != null or story.scene_on():
		return
	if story.heat.stars > 0:
		story.tell("toast", ["Le taxi voit les gyrophares, et se souvient d'un autre client.", ""], id)
		return
	if story.quest.run.get("left", -1.0) > 0.0 or story.quest.run.get("do", "") in ["sneak", "tail", "guard", "catch", "bring", "race", "fare", "rally"]:
		story.tell("toast", ["Pas de taxi pour ça. Ce serait trop simple, et le chauffeur parlerait.", ""], id)
		return
	if story.model.pay(Panels.cab_price(p.distance_to(Places.at(spot)))):
		story.count("cabs", 1, id)
		story.tell("warp", [id, Places.at(spot), 1.3, ["Le chauffeur raconte sa vie. Elle est longue, mais il roule vite.", "Le compteur tourne. Le taxi aussi.", "« Vous êtes du coin ? » Il pose la question à la radio."][_rng.randi() % 3], Places.facing(spot) + PI])


func _buy_car(kind: String, id: int) -> void:
	var m: RefCounted = story.model
	if not m.buy_car(kind):
		return
	var k: int = m.state.cars.size() - 1
	var c: Dictionary = m.state.cars[k]
	story.bring_car(c.kind, c.paint, Places.at("auto_livraison"), Places.facing("auto_livraison") + PI, {"rims": 0, "neon": "", "engine": 0, "owner": "nous"}, 200 + k)
	story.tell("sound", ["mission_done"])
	story.tell("toast", ["%s : elle t'attend devant Auto Néon. Les ballons sont collés dessus." % Car.KINDS[kind].name, "star"])
	story.gain(0, 60)


func _tune(index: int, what: String, value: Variant) -> void:
	if not story.model.tune(index, what, value):
		return
	var c: Dictionary = story.model.state.cars[index]
	if story.cars.has(200 + index):
		story.tell("painted", [200 + index, c.paint, c.rims, c.neon, c.engine])
	story.tell("sound", ["spray" if what == "paint" else "car_door", Places.at("garage_lift")])
	if what == "paint" and story.heat.stars > 0 and not story.heat.gang:
		story.heat.clear()
		story.tell("toast", ["Voiture repeinte. La Brigade cherche une autre couleur.", "star"])


# --- small games one plays for oneself ---

func _open_game(game: String, level: int, what: String, id: int, more: Variant, text: String) -> void:
	_token -= 1
	_games[_token] = [what, id, more]
	story.tell("game", [game, maxi(0, level), _token, text], id)


func _play(what: String, id: int) -> void:
	var m: RefCounted = story.model
	match what:
		"muscu":
			_open_game("muscu", mini(12, m.state.stats.get("muscu", 0) / 3), what, id, 0, "")
		"panier":
			_open_game("panier", mini(10, m.state.stats.get("hoops", 0) / 12), what, id, 0, "")
		"peche":
			_open_game("peche", mini(8, m.state.stats.get("fish", 0) / 6), what, id, 0, "")
		"grillepain":
			if m.pay(1):
				_open_game("grillepain", 2, what, id, 0, "")
		"borne":
			if m.pay(2):
				_open_game("rythme:" + ["danse", "trottoir", "concours"][_rng.randi() % 3], 2, what, id, 0, "Borne de danse")
		"karaoke":
			_open_game("rythme:nuit_blanche", 1, what, id, 0, "La plage écoute. La plage n'a pas le choix.")
		"cours":
			if m.state.today.get("cours", 0) > 0:
				story.tell("toast", ["Un cours par jour. Le professeur aussi a besoin de comprendre.", ""], id)
			else:
				_open_game("piratage", 1 + m.state.stats.get("cours", 0) / 2, what, id, 0, "Travaux pratiques : retiens la suite")


func _played(score: float, token: int) -> void:
	if not _games.has(token):
		return
	var what: String = _games[token][0]
	var id: int = _games[token][1]
	var more: Variant = _games[token][2]
	_games.erase(token)
	var m: RefCounted = story.model
	var good := score >= 0.5
	match what:
		"steal":
			_stolen(int(more), good, id)
		"duel":
			var k := int(more)
			m.remember(k, "danse", 8)
			story.count("dances", 1, id)
			if good:
				story.count("wins", 1, id)
				story.gain(20, 15)
				story.people.does(story.people.slot(k), People.CLAP, 4.0, Roads.flat(story.peer_pos(id)))
			else:
				story.people.does(story.people.slot(k), People.DANCE, 5.0)
			_bubble(k, Citizens.says(k, "dance_won" if good else "dance_lost"))
		"muscu":
			if good:
				story.count("muscu", 1, id)
				story.tell("toast", ["Plus de souffle. Et un short un peu serré.", "star"], id)
		"panier":
			var n := roundi(score * 5.0)
			if n > 0:
				story.count("hoops", n, id)
			if n == 5:
				story.gain(10, 8)
				story.tell("toast", ["Cinq sur cinq ! Le quartier fait semblant de n'avoir rien vu.", "star"], id)
		"peche":
			if not good:
				story.tell("toast", ["Il est parti. Il avait l'air pressé.", ""], id)
			else:
				story.count("fish", 1, id)
				story.tell("sound", ["splash", story.peer_pos(id)])
				if m.put_in_bag("poisson"):
					story.tell("toast", ["Un poisson ! La Poissonnerie du boulevard le rachète.", "star"], id)
				else:
					story.gain(Goods.LOOT.poisson[1])
		"grillepain", "borne":
			var n := (2 if score >= 0.85 else 1) if good else 0
			if what == "borne":
				story.count("dances", 1, id)
			if n > 0:
				_tokens(n)
				story.tell("toast", ["La borne rend %d jeton%s. Elle regrette déjà." % [n, "s" if n > 1 else ""], "star"], id)
		"karaoke":
			story.count("songs", 1, id)
			for w: Dictionary in story.people.walkers:
				if not w.gone and w.at.distance_to(Roads.flat(Places.at("stage"))) < 22.0:
					story.people.does(story.people.slot(w.who), People.CLAP if good else People.IDLE, 5.0, Roads.flat(Places.at("stage")))
			story.gain(int(score * 60.0), 12)
			story.tell("sound", ["applause" if good else "arm_empty", Places.at("stage")])
		"cours":
			m.count("cours", 1)
			story.gain(0, 70 if good else 20)
			story.tell("toast", ["Mention « peut mieux dormir ». +70 d'expérience." if good else "Tu as pris des notes. Elles sont fausses, mais bien écrites.", "star" if good else ""], id)
	story.mark()


func _stolen(k: int, good: bool, id: int) -> void:
	var m: RefCounted = story.model
	var slot: int = story.people.slot(k)
	if good:
		var sum := 8 + _rng.randi() % (16 + 6 * mini(8, m.rank("rue")))
		m.remember(k, "vole", -14)
		story.gain(sum, 6)
		story.count("stolen", 1, id)
		if story.model.state.stats.get("stolen", 0) % 4 == 0:
			m.state.rep.rue += 1
		if _rng.randf() < 0.18 and m.put_in_bag(["montre", "cartes", "bague"][_rng.randi() % 3]):
			story.tell("toast", ["Et il y avait autre chose, au fond de la poche. C'est dans ton sac.", "star"], id)
		return
	m.remember(k, "vole", -30)
	_bubble(k, Citizens.says(k, "theft"))
	story.tell("sound", ["whistle", story.peer_pos(id)])
	story.people.scare(story.peer_pos(id), 12.0)
	if slot >= 0 and story.people.walkers[slot].armed != "":
		story.arms.angry(k, id)
	story.heat.add(1, id)


# --- the casino ---

func _load_arcade() -> void:
	_arcade = Arcade.new()
	if _arcade.load_file(Session.save_path) != "":
		_arcade.set_meta("broken", true)  # never written over
	_mirror()
	_fill()


func _mirror() -> void:
	var s: Dictionary = story.model.state
	s.jetons = _arcade.state.tokens
	s.dyes_won = _arcade.state.colours.duplicate(true)
	story.mark()


func _tokens(n: int) -> void:
	if _arcade == null:
		_load_arcade()
	_arcade.state.tokens = maxi(0, _arcade.state.tokens + n)
	_keep()


func _keep() -> void:
	if not _arcade.has_meta("broken"):
		_arcade.save_file(Session.save_path)
	_mirror()


# A prize on every wedge; none that one already has.
func _fill() -> void:
	var s: Dictionary = story.model.state
	if s.prizes.size() != WHEEL.size():
		s.prizes = []
		s.prizes.resize(WHEEL.size())
		s.prizes.fill({})
	for i in WHEEL.size():
		var p: Dictionary = s.prizes[i]
		if p.is_empty() or p.kind == "outfit" and p.id in s.clothes or p.kind == "colour" and p.name in _arcade.state.colours.get(p.girl, []) or p.kind == "cash":
			s.prizes[i] = _prize(WHEEL[i])
	story.mark()


func _prize(wedge: Variant) -> Dictionary:
	var s: Dictionary = story.model.state
	if wedge is int:
		return {"kind": "tokens", "n": wedge}
	if wedge == "outfit":
		var left := Wear.OUTFITS.keys().filter(func(id: String) -> bool: return Wear.OUTFITS[id].price > 0 and not id in s.clothes and not s.prizes.any(func(p: Dictionary) -> bool: return p.get("id", "") == id))
		if not left.is_empty():
			var id: String = left[_rng.randi() % left.size()]
			return {"kind": "outfit", "id": id, "label": "Tenue « %s »" % Wear.OUTFITS[id].name}
		wedge = "cash"
	if wedge == "colour":
		var left := []
		for who: String in Folk.GIRLS:
			for name: String in Arcade.Wardrobe.COLOURS:
				if not name in _arcade.state.colours.get(who, []) and not s.prizes.any(func(p: Dictionary) -> bool: return p.get("girl", "") == who and p.get("name", "") == name):
					left.append({"kind": "colour", "girl": who, "name": name})
		if not left.is_empty():
			return left[_rng.randi() % left.size()]
		wedge = "cash"
	if wedge == "cash":
		var n: int = [40, 60, 90, 150][_rng.randi() % 4]
		return {"kind": "cash", "n": n, "label": "%d €" % n}
	return {"kind": wedge}


func _spin() -> void:
	if _arcade == null:
		_load_arcade()
	if _arcade.state.tokens < Arcade.SPIN_COST or not _later.filter(func(l: Array) -> bool: return l.size() > 2).is_empty():
		return
	_tokens(-Arcade.SPIN_COST)
	_fill()
	var index := _rng.randi() % WHEEL.size()
	var p: Dictionary = story.model.state.prizes[index]
	story.tell("spin", [index, _rng.randf_range(-1.0, 1.0), story.model.state.prizes.duplicate(true)])
	_later.append([Wheel.SECONDS + 0.1, _win.bind(p), "wheel"])


func _win(p: Dictionary) -> void:
	var s: Dictionary = story.model.state
	var words := ""
	match p.kind:
		"tokens":
			_tokens(p.n)
			words = "%d jetons ! Ils sont déjà dans ta poche." % p.n
			story.count("wins", 1)
		"again":
			_tokens(Arcade.SPIN_COST)
			words = "Rejoue : la maison rend la mise. La maison soupire."
		"gift":
			for name: String in s.people:
				for who: String in Folk.GIRLS:
					if story.model.level(name, who) >= 1:
						story.model.like(name, who, 2)
			for who: String in _arcade.state.girls:
				_arcade.add_trust(who, Arcade.ROUND_TRUST)
			_keep()
			words = "Tournée générale ! Toutes les filles t'aiment un peu plus."
		"cash":
			story.gain(p.n)
			words = "%d euros, en petites coupures." % p.n
			story.count("wins", 1)
		"outfit":
			s.clothes.append(p.id)
			words = "Tenue « %s » ! %s" % [Wear.OUTFITS[p.id].name, Wear.OUTFITS[p.id].text]
			story.count("wins", 1)
		"colour":
			_arcade.state.colours.get_or_add(p.girl, []).append(p.name)
			_keep()
			words = "Couleur « %s » pour %s, ici et au mode arcade." % [p.name, Folk.person(p.girl).name]
			story.count("wins", 1)
	_fill()
	story.mark()
	story.sync_now()
	story.tell("spun", [words, p.kind, s.prizes.duplicate(true)])


func _slot(bet: int, id: int) -> void:
	if not bet in [5, 20, 100] or not story.model.pay(bet):
		return
	var r := [_rng.randi() % 6, _rng.randi() % 6, _rng.randi() % 6]
	var win := 0
	var words := "Rien. La machine te remercie."
	if r[0] == r[1] and r[1] == r[2]:
		win = bet * PAYS[r[0]]
		words = "Trois %s ! %d €" % [Table.SIGNS[r[0]][0], win]
	elif r[0] == r[1] or r[1] == r[2] or r[0] == r[2]:
		win = bet
		words = "Deux pareils : la mise revient."
	story.tell("table", ["sous", {"reels": r, "on": true, "text": words}], id)
	after(Table.TURN + 0.2, func():
		if win > bet:
			story.count("wins", 1, id)
			story.tell("sound", ["wheel_jackpot" if win >= bet * 10 else "wheel_win"], id)
			if r[0] == 4:
				_tokens(4)
		story.gain(win)
		story.tell("table", ["sous", {"reels": r, "on": false, "text": words, "old": true}], id))


func _draw_card() -> int:
	return _rng.randi() % 52


func _cards(what: String, bet: int, id: int) -> void:
	var h: Dictionary = _hands.get(id, {})
	match what:
		"deal":
			if h.get("on", false) or not bet in [5, 20, 100] or not story.model.pay(bet):
				return
			h = {"mine": [_draw_card(), _draw_card()], "theirs": [_draw_card(), -1], "on": true, "bet": bet, "text": ""}
			_hands[id] = h
			story.tell("sound", ["card"], id)
			if Table.worth(h.mine) == 21:
				_settle(h, id)
				return
		"hit":
			if not h.get("on", false):
				return
			h.mine.append(_draw_card())
			story.tell("sound", ["card"], id)
			if Table.worth(h.mine) >= 21:
				_settle(h, id)
				return
		"stand":
			if not h.get("on", false):
				return
			_settle(h, id)
			return
	story.tell("table", ["21", h.duplicate(true)], id)


func _settle(h: Dictionary, id: int) -> void:
	var mine := Table.worth(h.mine)
	h.theirs = [h.theirs[0]]
	while Table.worth(h.theirs) < 17 and mine <= 21:
		h.theirs.append(_draw_card())
	var theirs := Table.worth(h.theirs)
	var win := 0
	if mine > 21:
		h.text = "%d : trop. Le croupier a l'air sincèrement désolé." % mine
	elif mine == 21 and h.mine.size() == 2 and not (theirs == 21 and h.theirs.size() == 2):
		win = int(h.bet * 2.5)
		h.text = "Vingt-et-un, du premier coup ! %d €" % win
	elif theirs > 21 or mine > theirs:
		win = h.bet * 2
		h.text = "%d contre %d : %d € pour toi." % [mine, theirs, win]
	elif mine == theirs:
		win = h.bet
		h.text = "Égalité. Chacun reprend sa mise et sa dignité."
	else:
		h.text = "%d contre %d. La maison gagne, et range les cartes." % [mine, theirs]
	h.on = false
	_hands.erase(id)
	story.tell("table", ["21", h.duplicate(true)], id)
	if win > h.bet:
		story.count("wins", 1, id)
		story.tell("sound", ["wheel_win"], id)
	story.gain(win)


func _ball(bet: int, what: String, id: int) -> void:
	if bet != 20 or not (what in ["rouge", "noir"] or what.is_valid_int()) or not story.model.pay(bet):
		return
	var n := _rng.randi() % 12 + 1
	var red: bool = n in Table.RED
	var win := bet * 2 if what == ("rouge" if red else "noir") else bet * 12 if what == str(n) else 0
	var words := "%d, %s. %s" % [n, "rouge" if red else "noir", "%d € pour toi !" % win if win > 0 else "Pas cette fois."]
	story.tell("table", ["numeros", {"number": n, "on": true, "text": words}], id)
	after(Table.TURN + 0.2, func():
		if win > 0:
			story.count("wins", 1, id)
			story.tell("sound", ["wheel_win"], id)
		story.gain(win)
		story.tell("table", ["numeros", {"number": n, "on": false, "text": words, "old": true}], id))


# --- hidden in the town ---

func _got(what: String, id: int) -> void:
	var k := int(what.substr(1))
	var s: Dictionary = story.model.state
	if what.begins_with("t"):
		if k in s.tokens or k < 0 or k >= TOKENS.size():
			return
		s.tokens.append(k)
		_tokens(1)
		story.count("tokens", 1, id)
		story.gain(0, 10)
		story.tell("toast", ["Un jeton caché ! %d sur %d. La roulette du casino en veut %d." % [s.tokens.size(), TOKENS.size(), Arcade.SPIN_COST], "star"])
	elif story.model.found("nain%d" % k):
		story.count("gnomes", 1, id)
		story.gain(15, 20)
		story.tell("toast", ["Un nain de jardin ! Il te regardait depuis le début.", "star"])
	story.tell("sound", ["wheel_again", story.peer_pos(id)])


func _hide_things() -> void:
	for k in TOKENS.size():
		_hidden.append(["t%d" % k, Places.at(TOKENS[k])])
	for k in GNOMES.size():
		var home := "home:%d" % GNOMES[k]
		_hidden.append(["g%d" % k, Places.at(home) + Vector3(1.9, 0, -0.4).rotated(Vector3.UP, Places.facing(home))])


func _is_found(what: String) -> bool:
	var k := int(what.substr(1))
	return k in story.model.state.tokens if what.begins_with("t") else "nain%d" % k in story.model.state.seen


# --- host, every frame ---

# Something a moment from now.
func after(seconds: float, what: Callable) -> void:
	_later.append([0.05 if story.autoplay else seconds, what])


func tick(delta: float) -> void:
	if _arcade == null:
		_load_arcade()
	if not _race.is_empty():
		_run_race(delta)


# --- everywhere: what the host tells ---

func told(kind: String, args: Array) -> void:
	match kind:
		"heal":
			if args[0] == story.me():
				story.energy = minf(story.FULL, story.energy + args[1])
				story.battery = minf(100.0, story.battery + args[2])
				story.stamina = story.FULL
		"table":
			var t: Dictionary = args[1]
			t.at = 0 if t.get("old", false) else Time.get_ticks_msec()
			tables[args[0]] = t
			if story.ui.page() == "table:" + args[0]:
				story.ui.panels.table_changed()
		"spin":
			if wheel != null:
				wheel.show_prizes(args[2])
				wheel.spin(args[0], args[1])
			wheel_said = ""
			if story.ui.page() == "wheel":
				story.ui.panels.table_changed()
		"spun":
			wheel_said = args[0]
			if wheel != null:
				wheel.show_prizes(args[2])
				Sound.at("wheel_again" if args[1] == "again" else "wheel_jackpot" if args[1] in ["outfit", "colour"] else "wheel_win", wheel.global_position, -3.0, 16.0)
			if story.ui.page() == "wheel":
				story.ui.panels.table_changed()
		"dance":
			story.friends.speaks(args[0], "dance", 14.0)
			if args[1] == story.me():
				story.pose = "dance"
		"peer_says":
			var node: Node3D = story._me if args[0] == story.me() else story.peers.get(args[0], {}).get("node")
			if node != null:
				story.bubble(node, args[1], 2.6 + String(args[1]).length() * 0.03, 2.2)
		"pet_with":
			pet_with = args[0]
			if pet_with != 0:
				Sound.play("choice", -8.0)
		"race":
			if args[0] == story.me():
				_mark_goal(args[1])


# The end of a race, for the one who runs.
func _mark_goal(at: Vector2) -> void:
	if _beam != null:
		_beam.queue_free()
		_beam = null
	story.ui.hud_view.waypoint = at
	if at == Vector2.INF:
		return
	_beam = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.2
	tube.bottom_radius = 1.2
	tube.height = 24.0
	tube.radial_segments = 16
	tube.cap_top = false
	tube.cap_bottom = false
	_beam.mesh = tube
	_beam.material_override = Quest._glow(Color(0.95, 0.35, 0.95, 0.25))
	story.add_child(_beam)
	_beam.global_position = Vector3(at.x, 12.0, at.y)


func show(delta: float, eye: Vector3) -> void:
	if story.is_host():
		for l: Array in _later.duplicate():
			l[0] -= delta
			if l[0] <= 0.0:
				_later.erase(l)
				l[1].call()
	if wheel == null:
		wheel = Wheel.new()
		story.town.add_child(wheel)
		wheel.global_position = Places.at("casino_wheel") + Vector3(0, 1.62, 0.05)
		wheel.rotation.y = Places.facing("casino_wheel")
		_hide_things()
	if wheel_said == "" and not wheel.turning and story.model.state.prizes.size() == WHEEL.size() and not wheel.has_meta("shown"):
		wheel.set_meta("shown", true)
		wheel.show_prizes(story.model.state.prizes)
	var watching: bool = story.ui.is_open() and story.ui.page() == "wheel"
	if watching != _watching:
		_watching = watching
		if watching:
			wheel.view.make_current()
		else:
			story._view()
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.3
		wheel.visible = eye.distance_to(wheel.global_position) < 45.0
		_show_hidden(eye)
	var t := Time.get_ticks_msec() / 1000.0
	for what: String in _found:
		if what.begins_with("t"):
			_found[what].rotation.y = t * 2.2
	_show_pet(delta, eye)


func _show_hidden(eye: Vector3) -> void:
	var p: Vector3 = story.ear()
	for h: Array in _hidden:
		var near: bool = story.land == "ville" and not story.scene_on() and (h[1] as Vector3).distance_squared_to(eye) < 1600.0 and not _is_found(h[0])
		if not near:
			if _found.has(h[0]):
				_found[h[0]].queue_free()
				_found.erase(h[0])
			continue
		if not _found.has(h[0]):
			var node := Car.thing("jeton" if h[0].begins_with("t") else "nain")
			story.add_child(node)
			node.global_position = h[1] + Vector3(0, 0.85 if h[0].begins_with("t") else 0.0, 0)
			node.scale = Vector3.ONE * (2.2 if h[0].begins_with("t") else 1.0)
			_found[h[0]] = node
		Car.light_thing(_found[h[0]], story.town, h[1])
		if _flat(h[1] - p) < 1.5 and absf(h[1].y - p.y) < 2.2 and story.ride == null and not story.busy():
			story.ask("got", [h[0]])


# The little robot: on his cushion, or rolling after someone.
func _show_pet(delta: float, eye: Vector3) -> void:
	if not story.model.state.pet:
		return
	if _robot == null:
		_robot = Car.thing("boulon")
		story.add_child(_robot)
		_robot.global_position = Places.at("flat_pet")
	var goal: Vector3 = Vector3.INF if pet_with == 0 else Places.at("pier_wheel") if story.fair.carries(pet_with) else story.peer_pos(pet_with)
	var home := Places.at("flat_pet")
	var out: bool = goal != Vector3.INF and story.land_of(goal) == "ville" and story.car_of(pet_with) == null
	_robot.visible = (out or pet_with == 0) and story.land == "ville" and _robot.global_position.distance_squared_to(eye) < 2500.0 or out
	var at := _robot.global_position
	if not out:
		goal = home
	if at.distance_to(goal) > 22.0:
		_robot.global_position = goal + Vector3(0.8, 0, 0.8) if out else home
		return
	var to := goal - at
	to.y = 0.0
	var stop := 1.3 if out else 0.1
	if to.length() > stop:
		var speed := clampf((to.length() - stop) * 1.6, 0.5, 6.0)
		at += to.normalized() * minf(speed * delta, to.length())
		_robot.rotation.y = lerp_angle(_robot.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 7.0))
		var y: float = story.ground(at)
		at.y = lerpf(at.y, y, minf(1.0, delta * 8.0)) if y > -INF else goal.y
	_robot.global_position = at
	if _look_left > 0.29:
		Car.light_thing(_robot, story.town, at)
