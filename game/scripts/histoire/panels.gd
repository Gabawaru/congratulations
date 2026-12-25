extends RefCounted
# The panels of the story: the phone and its pages, what one says to someone, the shops, the garage, the casino. Each is
# a function that draws everything from the story's state; story_ui.gd calls it again when that state changes. Nothing is
# decided here: what the player wants is asked to the host (doings.gd).

const Style := preload("res://scripts/nuit/style.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Arcade := preload("res://scripts/nuit/nuit_model.gd")
const Model := preload("res://scripts/histoire/story_model.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Goods := preload("res://scripts/histoire/goods.gd")
const Gigs := preload("res://scripts/histoire/gigs.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Wear := preload("res://scripts/histoire/wear.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Voices := preload("res://scripts/histoire/voices.gd")
const Car := preload("res://scripts/histoire/car.gd")
const MapView := preload("res://scripts/histoire/map_view.gd")
const Table := preload("res://scripts/histoire/table.gd")
const Sound := preload("res://scripts/sound.gd")
const WIDE := 680.0
const TALL := 404.0
const DIM := Color(1, 1, 1, 0.66)
const APPS := [["missions", "Missions", Color(0.86, 0.58, 0.12)], ["contrats", "Contrats", Color(0.16, 0.5, 0.42)], ["carte", "Carte", Color(0.2, 0.42, 0.72)], ["contacts", "Contacts", Color(0.76, 0.3, 0.46)],
	["defis", "Défis", Color(0.62, 0.3, 0.72)], ["affaires", "Affaires", Color(0.2, 0.52, 0.26)], ["bourse", "Bourse", Color(0.14, 0.46, 0.56)], ["voitures", "Voitures", Color(0.7, 0.32, 0.2)],
	["sac", "Sac et outils", Color(0.36, 0.34, 0.5)], ["trophees", "Trophées", Color(0.66, 0.5, 0.16)], ["journal", "Journal", Color(0.42, 0.42, 0.46)], ["photo", "Appareil photo", Color(0.24, 0.24, 0.34)]]
const CAR_NAMES := {"berline": "Berline", "break": "Break", "taxi": "Taxi", "camionnette": "Camionnette", "cabriolet": "Cabriolet", "bar": "Fourgon de la Brigade (réformé)", "traineau": "Traîneau de Padoru"}
const NEONS := {"#ff4fa0": "Rose", "#4fd0ff": "Bleu", "#7dff5a": "Vert", "#ffd84a": "Or", "#b06aff": "Violet", "#ff5038": "Rouge"}
const PAINTS := ["#e8506a", "#e8e4dc", "#1c1c22", "#3f74c9", "#3f9a6a", "#e8b23a", "#8a5fc9", "#48c8c8", "#ff8a3a", "#c9ced6", "#7a1f2a", "#ff7ab8"]
# The shops of the boulevards: [name, what it says, the presents one finds there]
const SHOPS := [
	["Au bon grille-pain", "Le pain est chaud. Le grille-pain aussi. Ils ne se parlent plus.", ["pile", "epices"]],
	["La laverie", "Tournez le bouton. Priez. Récupérez une chaussette.", ["tampon"]],
	["Friperie Le Déguisement", "Deuxième main, troisième bras offert.", []],
	["Bijouterie Carat & Fils", "Le fils est au fond. Il est vrai aussi.", ["mediator", "de"]],
	["Fleuriste", "Les fleurs parlent. Celles-ci bégaient un peu.", ["fleurs", "graine"]],
	["Épicerie 24 h", "Ouverte 24 heures sur 24. Fermée entre midi et deux.", ["chocolats", "gomme", "epices"]],
	["Coiffeur Coupe-circuit", "On coupe, on rebranche, on ne garantit rien.", []],
	["Librairie", "Tous les livres sont ici. Les bons sont sortis.", ["code", "album", "carte", "calendrier"]],
	["Électro-ménage", "Nos machines ont été élevées en plein air.", ["thermometre", "horloge", "metronome"]],
	["Pharmacie", "Contre la fatigue, la toux, et les lundis.", []],
	["Agence Loin d'ici", "Partez loin. Revenez, sinon on facture.", ["carte"]],
	["Banque du Découvert", "Votre argent est en lieu sûr. Nous ne dirons pas lequel.", []],
	["Encadrement droit", "Nous encadrons tout, sauf les jeunes.", ["vinyle", "album"]],
	["Poissonnerie", "Frais du matin. De quel matin, c'est une autre histoire.", []],
	["Jouets", "De 7 à 77 ans. Au-delà, demandez une dérogation.", ["ballon", "de", "megaphone"]],
	["À louer", "Il n'y a rien. Mais c'est très bien rangé.", []],
]
const ALWAYS := ["fleurs", "chocolats", "ballon", "journal"]  # presents one finds anywhere

var ui: CanvasLayer
var story: Node3D
var _table: Control  # of the casino, while one plays


func model() -> RefCounted:
	return story.model


func me() -> Dictionary:
	return story.model.state.people.get(story.my_name(), {})


func ask(kind: String, args := []) -> void:
	story.ask(kind, args)


# --- pieces ---

func _small(box: Container, text: String, px := 16, color := DIM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px + (2 if Pad.touch else 0))
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(l)
	return l


func _heading(box: Container, text: String) -> void:
	var l := Style.title(text, 19)
	box.add_child(l)


static func _card(color := Color(1, 1, 1, 0.05), edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(9)
	s.content_margin_left = 14
	s.content_margin_right = 10
	s.content_margin_top = 7
	s.content_margin_bottom = 8
	if edge.a > 0.0:
		s.border_width_left = 4
		s.border_color = edge
	return s


# A line: what it is, a few words, and up to a few buttons [text, action, can it be pressed?].
func _row(box: Container, title: String, sub := "", buttons := [], edge := Color.TRANSPARENT) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card(Color(1, 1, 1, 0.05), edge))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	_small(words, title, 18, Color.WHITE)
	if sub != "":
		_small(words, sub, 15)
	for b: Array in buttons:
		var button: Button = ui._button(row, b[0], b[1], b[2] if b.size() > 2 else true)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.custom_minimum_size.x = 60 if String(b[0]).length() < 5 else 112


func _bar(box: Container, share: float, color := Style.AMBER) -> void:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = clampf(share, 0.0, 1.0)
	bar.custom_minimum_size.y = 9
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var full := StyleBoxFlat.new()
	full.bg_color = color
	full.set_corner_radius_all(4)
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color(1, 1, 1, 0.13)
	rail.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", full)
	bar.add_theme_stylebox_override("background", rail)
	box.add_child(bar)


# Colours to choose from.
func _colours(box: Container, list: Array, now: String, action: Callable) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	box.add_child(flow)
	var wide := 54 if Pad.touch else 42
	for c: String in list:
		var b := Button.new()
		b.custom_minimum_size = Vector2(wide, wide)
		for state in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color(c)
			s.set_corner_radius_all(8)
			s.set_border_width_all(4 if state == "focus" or c == now else 2 if state == "hover" else 0)
			s.border_color = Style.AMBER if state != "hover" else Color.WHITE
			b.add_theme_stylebox_override(state, s)
		b.pressed.connect(action.bind(c))
		flow.add_child(b)


func _quote(box: Container, text: String, color := Color.WHITE) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card(Color(0, 0, 0, 0.35), color))
	box.add_child(card)
	_small(card, text, 20, Color.WHITE)


func money(n: int) -> String:
	return ui.money(n)


static func _hours(minutes: float) -> String:
	return "%d h %02d" % [int(minutes) / 60, int(minutes) % 60] if minutes >= 60.0 else "%d min" % maxi(1, int(minutes))


# Follow the way to there, on the round map.
func _guide(p: Vector2, name: String) -> void:
	ui.hud_view.waypoint = p
	ui.close()
	ui.toast("GPS : %s." % name, "phone")


# --- the phone ---

func phone(page := "") -> void:
	if page == "photo":
		ui.close()
		story.arms.photo(true)
	elif ui.is_phone():
		ui.turn(_phone.bind(page), "phone:" + page)
	else:
		Sound.play("choice", -14.0)
		ui.show_panel("phone:" + page, _phone.bind(page))


func _phone(page: String) -> void:
	var s: Dictionary = model().state
	var title := "Téléphone"
	for a: Array in APPS:
		if a[0] == page:
			title = a[1]
	var box: VBoxContainer = ui.frame(title, 1000.0 if page == "carte" else WIDE)
	_small(box, "Jour %d   %s   %s   Niveau %d" % [s.day, Model.clock(s.minute), money(s.money), Model.level_at(s.xp)], 15)
	match page:
		"":
			_home(box)
		"missions":
			_missions(box)
		"contrats":
			_gigs(box)
		"carte":
			_map(box)
		"contacts":
			_contacts(box)
		"defis":
			_challenges(box)
		"affaires":
			_businesses(box)
		"bourse":
			_shares(box)
		"voitures":
			_cars(box)
		"sac":
			_bag(box)
		"trophees":
			_trophies(box)
		"journal":
			_paper(box)
	if page == "":
		ui._button(box, "Ranger le téléphone", ui.close)
	else:
		ui._button(box, "Retour", phone.bind(""))


func _home(box: Container) -> void:
	var s: Dictionary = model().state
	var level := Model.level_at(s.xp)
	var from := Model.xp_for(level)
	_bar(box, float(s.xp - from) / maxf(1.0, Model.xp_for(level + 1) - from))
	_small(box, "Réputation : en ville %d, dans la rue %d. Le téléphone a %s de batterie, comme toujours." % [model().rank("ville"), model().rank("rue"), "4 %"], 15)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	var level_now := Gigs.challenges(s.day, level)
	var badges := {"missions": model().open_missions().size(), "contrats": s.gigs.size(), "defis": level_now.size() - s.won.size()}
	for a: Array in APPS:
		var b := Button.new()
		b.text = a[1] + ("\n%d" % badges[a[0]] if badges.get(a[0], 0) > 0 else "")
		b.custom_minimum_size = Vector2((WIDE - 44.0 - 30.0) / 4.0, 92)
		for state in ["normal", "hover", "pressed", "focus"]:
			var c := _card((a[2] as Color).lightened(0.0 if state == "normal" else 0.14))
			c.set_corner_radius_all(14)
			c.set_border_width_all(3 if state == "focus" else 0)
			c.border_color = Style.AMBER
			b.add_theme_stylebox_override(state, c)
		b.pressed.connect(phone.bind(a[0]))
		grid.add_child(b)


func _missions(box: Container) -> void:
	var list: VBoxContainer = ui._scroll(box, TALL, WIDE - 44.0)
	var m: Dictionary = model().mission()
	if not m.is_empty():
		var can: bool = not m.get("auto", false) or model().state.gig != ""
		_row(list, m.title, story.quest.live.get("text", ""), [["Abandonner", func(): ui.close(); ask("quit_run"), can]], Style.AMBER)
		if model().state.mission != "":
			_small(list, "Les autres missions attendent la fin de celle-ci.")
	for o: Dictionary in model().open_missions():
		var p := Folk.person(o.who)
		var at: Vector3 = story.friends.at(o.who)
		var where := " (%s)" % MapView.name_near(at) if at != Vector3.INF and story.land_of(at) == "ville" else ""
		var buttons := [["Commencer", func(): ui.close(); ask("start", [o.id])]]
		if where != "":
			buttons.push_front(["GPS", func(): _guide(Roads.flat(at), p.name)])
		_row(list, o.title, "Avec %s%s.%s" % [p.name, where, " En plus de l'histoire." if o.get("side", false) else ""], buttons, p.color)
	_small(list, "%s." % Missions.count(model().state.done))
	if model().finished():
		_small(list, "Mode libre : l'histoire est finie, pas la ville. Les contrats, les dossiers et les défis ne s'arrêtent jamais. %s" % ("La Brigade tourne encore, pour le sport : ça se règle à sa caserne." if model().state.brigade else "La Brigade ne te court plus après. Si elle te manque, passe à sa caserne."))
	elif m.is_empty() and model().open_missions().is_empty():
		_small(list, "Rien pour l'instant. La suite viendra toute seule.")


func _gigs(box: Container) -> void:
	var s: Dictionary = model().state
	var list: VBoxContainer = ui._scroll(box, TALL, WIDE - 44.0)
	if not s.gigs.is_empty():
		_heading(list, "Promis")
	for g: Dictionary in s.gigs:
		var m := Gigs.make(g)
		var left: float = g.due - model().now()
		var on: bool = s.gig == g.id
		var buttons := [["En cours" if on else "Commencer", func(): ui.close(); ask("run", [g.id]), not on and not model().busy()]]
		if m.has("ransom"):
			buttons.push_front(["Payer %d €" % m.ransom, func(): ask("ransom", [g.id]), model().can_pay(m.ransom)])
		_row(list, m.title, "Il reste %s. Sinon : %s." % [_hours(left), Gigs.COSTS[m.cost]], buttons, Style.RED if left < 120.0 else Style.AMBER)
	var sides := {"ville": ["En règle", Color(0.45, 0.85, 0.6)], "rue": ["Dans la rue", Color(0.95, 0.45, 0.5)], "dossier": ["Dossiers sans fin", Color(0.6, 0.75, 1.0)]}
	var offers: Array = model().offers(story.show_winter)
	for side: String in sides:
		var some := offers.filter(func(o: Dictionary) -> bool: return ("dossier" if o.key == "dossier" else o.side) == side)
		if some.is_empty():
			continue
		_heading(list, sides[side][0])
		for o: Dictionary in some:
			var m := Gigs.make(o)
			_row(list, m.title, "%s\n%d €, à faire en %d h. Sinon : %s." % [m.text, m.pay, m.hours, Gigs.COSTS[m.cost]], [["Accepter", func(): ask("accept", [o.id]), s.gigs.size() < Model.MOST_GIGS]], sides[side][1])
	_small(list, "Le tableau change toutes les huit heures. Plus ta réputation monte, mieux ça paie, et plus c'est dur.")


func _map(box: Container) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var map := MapView.new()
	map.story = story
	map.goal = ui.hud_view.waypoint
	map.custom_minimum_size = Vector2(620, 620.0 * MapView.WORLD.y / MapView.WORLD.x)
	row.add_child(map)
	map.chosen.connect(func(at: Vector2): ui.hud_view.waypoint = at)
	var side: VBoxContainer = ui._scroll(row, 620.0 * MapView.WORLD.y / MapView.WORLD.x, 372.0)
	var me_at := Roads.flat(story.ear())
	for spot: String in MapView.KNOWN:
		var p := Roads.flat(Places.at(spot))
		var name: String = MapView.KNOWN[spot][0]
		var price := cab_price(me_at.distance_to(p))
		var line := HBoxContainer.new()
		side.add_child(line)
		var b: Button = ui._button(line, name, func():
			map.goal = p
			ui.hud_view.waypoint = p
			map.queue_redraw())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		var cab: Button = ui._button(line, "Taxi %d €" % price, func(): ui.close(); ask("cab", [spot]), model().can_pay(price) and story.land == "ville" and me_at.distance_to(p) > 12.0)
		cab.custom_minimum_size.x = 104
	if ui.hud_view.waypoint != Vector2.INF:
		ui._button(box, "Effacer le trajet", func():
			ui.hud_view.waypoint = Vector2.INF
			phone("carte"))


static func cab_price(far: float) -> int:
	return 4 + int(far / 16.0)


func _contacts(box: Container) -> void:
	var list: VBoxContainer = ui._scroll(box, TALL, WIDE - 44.0)
	for who: String in Folk.GIRLS + Folk.HUMANS:
		var p := Folk.person(who)
		var at: Vector3 = story.friends.at(who)
		var level: int = model().level(story.my_name(), who)
		var where := "on ne sait où" if at == Vector3.INF else "à l'Underground" if story.land_of(at) == "underground" else MapView.name_near(at)
		if at == Vector3.INF:
			var w: Array = story.friends.where(who)
			if w[0] != "" and Places.has(w[0]):
				where = "à l'Underground" if Places.land(w[0]) == "underground" else MapView.name_near(Places.at(w[0]))
			at = Places.at("underground") if where == "à l'Underground" else Places.at(w[0]) if w[0] != "" and Places.has(w[0]) else Vector3.INF
		var buttons := [["Appeler", func(): ui.close(); ask("walk_with", [who, true]), level >= 2 and not story.friends.following.has(who)]]
		if at != Vector3.INF:
			buttons.push_front(["GPS", func(): _guide(Roads.flat(at), p.name)])
		_row(list, "%s  —  %s" % [p.name, model().level_name(story.my_name(), who)], "%s. En ce moment : %s." % [p.job.capitalize() if p.job.length() < 14 else p.job[0].to_upper() + p.job.substr(1), where], buttons, p.color)
	_small(list, "Une amie qu'on appelle vient. Une inconnue raccroche.")


func _challenges(box: Container) -> void:
	var s: Dictionary = model().state
	var three := Gigs.challenges(s.day, Model.level_at(s.xp))
	for k in three.size():
		var c: Dictionary = three[k]
		var n: int = s.today.get(c.stat, 0)
		var won: bool = k in s.won
		_row(box, c.text, "Fait. +%d €" % c.pay if won else "%d / %d, pour %d €" % [n, c.need, c.pay], [], Color(0.45, 0.95, 0.5) if won else Style.AMBER)
		_bar(box, 1.0 if won else float(n) / c.need, Color(0.45, 0.95, 0.5) if won else Style.AMBER)
	_small(box, "Trois nouveaux défis chaque matin à huit heures.")


func _businesses(box: Container) -> void:
	var s: Dictionary = model().state
	var list: VBoxContainer = ui._scroll(box, TALL, WIDE - 44.0)
	var all := 0
	for id: String in s.shops:
		all += model().shop_gives(id)
	_small(list, "Chaque matin, tes affaires rapportent %s, plus ou moins la chance." % money(all) if all > 0 else "Un commerce rapporte chaque matin, même quand tu dors.")
	for id: String in Goods.SHOPS:
		var g: Array = Goods.SHOPS[id]
		var at: int = s.shops.get(id, 0)
		var price: int = model().shop_price(id)
		var words := "%s\nRapporterait %s par matin." % [g[4], money(model().shop_gives(id, 1))] if at == 0 else "%s\nNiveau %d : %s par matin. Au suivant : %s." % [g[4], at, money(model().shop_gives(id)), money(model().shop_gives(id, at + 1))]
		_row(list, g[0], words, [["%s %s" % ["Acheter" if at == 0 else "Agrandir", money(price)], func(): ask("shop", [id]), model().can_pay(price)]], Color(0.45, 0.95, 0.5) if at > 0 else Color.TRANSPARENT)


func _shares(box: Container) -> void:
	var s: Dictionary = model().state
	var worth := 0
	for id: String in Goods.SHARES:
		var now := Goods.share(id, s.day)
		var before := Goods.share(id, maxi(1, s.day - 1))
		var has: int = s.shares.get(id, 0)
		worth += now * has
		var move := int(roundf((now - before) * 100.0 / before))
		_row(box, "%s   %s" % [Goods.SHARES[id][0], money(now)], "%s%d %% depuis hier. Tu en as %d (%s)." % ["+" if move >= 0 else "", move, has, money(now * has)],
			[["+1", func(): ask("share", [id, 1]), model().can_pay(now)], ["+10", func(): ask("share", [id, 10]), model().can_pay(now * 10)], ["-1", func(): ask("share", [id, -1]), has >= 1], ["Tout", func(): ask("share", [id, -has]), has >= 1]],
			Color(0.45, 0.95, 0.5) if move >= 0 else Style.RED)
	_small(box, "En tout : %s. Les cours changent chaque jour. Goldie les connaît tous, elle se trompe une fois sur deux, on ne sait pas laquelle." % money(worth))


func _cars(box: Container) -> void:
	var s: Dictionary = model().state
	var list: VBoxContainer = ui._scroll(box, TALL, WIDE - 44.0)
	for k in s.cars.size():
		var c: Dictionary = s.cars[k]
		var seized: bool = c.get("seized", false)
		var words := "À la fourrière." if seized else "Moteur %d / %d%s." % [c.engine, Model.ENGINES.size(), ", néons" if c.neon != "" else ""]
		_row(list, CAR_NAMES[c.kind], words, [["Payer %d €" % Model.FINE, func(): ask("free_car", [k]), model().can_pay(Model.FINE)] if seized else ["Faire venir", func(): ui.close(); ask("my_car", [k]), story.land == "ville" and story.ride == null]], Color(c.paint))
	_small(list, "Le garage d'Inès les peint et les gonfle. Auto Néon en vend d'autres. Celles des autres se conduisent aussi, mais les autres n'aiment pas ça.")


func _bag(box: Container) -> void:
	var s: Dictionary = model().state
	var list: VBoxContainer = ui._scroll(box, TALL, WIDE - 44.0)
	_heading(list, "Dans le sac  (%d / %d)" % [s.bag.size(), model().bag_size()])
	for thing: String in s.bag:
		_row(list, Goods.LOOT[thing][0], "Vaut %d €, le receleur en donne %d." % [Goods.LOOT[thing][1], model().fence(thing)])
	if s.bag.is_empty():
		_small(list, "Rien. Un sac vide n'a rien à se reprocher.")
	if not s.stash.is_empty():
		var sum := 0
		for thing: String in s.stash:
			sum += model().fence(thing)
		_small(list, "À la planque : %d objets, environ %s chez le receleur." % [s.stash.size(), money(sum)])
	_heading(list, "Outils")
	for id: String in s.tools:
		_row(list, Goods.TOOLS[id][0], Goods.TOOLS[id][2])
	if s.tools.is_empty():
		_small(list, "Aucun. L'ordinateur de la planque en commande.")
	_heading(list, "Armes")
	var names := {"impulsion": ["Pistolet à impulsions", "Endort quatre secondes. On se relève reposé."], "peinture": ["Lance-peinture", "Recolore tout, murs, voitures et gens."], "confettis": ["Canon à confettis", "Fait danser. C'est une arme de fête."]}
	for arm: String in me().get("arms", []):
		_row(list, names[arm][0], names[arm][1])
	if me().get("arms", []).is_empty():
		_small(list, "Aucune pour l'instant.")


func _trophies(box: Container) -> void:
	var s: Dictionary = model().state
	var list: VBoxContainer = ui._scroll(box, TALL, WIDE - 44.0)
	_small(list, "%d trophées sur %d." % [s.trophies.size(), Goods.TROPHIES.size()])
	for t: Array in Goods.TROPHIES:
		var won: bool = t[0] in s.trophies
		_row(list, t[1], "Gagné." if won else "%d / %d" % [s.stats.get(t[2], 0), t[3]], [], Style.AMBER if won else Color(1, 1, 1, 0.12))


func _paper(box: Container) -> void:
	var p: Dictionary = model().state.paper
	if p.is_empty():
		_small(box, "Le premier numéro du Petit Néon sort demain matin à huit heures.")
		return
	var card := PanelContainer.new()
	var s := _card(Color(0.93, 0.91, 0.85))
	s.set_content_margin_all(20)
	s.set_corner_radius_all(3)
	card.add_theme_stylebox_override("panel", s)
	box.add_child(card)
	var page := VBoxContainer.new()
	card.add_child(page)
	var ink := Color(0.1, 0.09, 0.1)
	var head := Style.title("LE PETIT NÉON", 30, ink)
	head.add_theme_constant_override("outline_size", 0)
	page.add_child(head)
	_small(page, "Jour %d. Prix : ce que vous voulez, mais quelque chose." % p.get("day", 1), 14, ink.lightened(0.35))
	_small(page, p.get("title", ""), 24, ink)
	_small(page, p.get("text", ""), 17, ink)
	_small(page, "Horoscope, par Goldie : %s" % p.get("horoscope", ""), 16, ink.lightened(0.12))
	for ad: String in p.get("ads", []):
		_small(page, "Annonce : %s" % ad, 15, ink.lightened(0.25))


# --- someone one knows ---

func friend(who: String) -> void:
	ui.show_panel("friend:" + who, _friend.bind(who))


func _friend(who: String) -> void:
	var p := Folk.person(who)
	var name: String = story.my_name()
	var m: RefCounted = model()
	var close_to: bool = who in Folk.GIRLS or who in Folk.HUMANS
	var level: int = m.level(name, who) if close_to else 0
	var box: VBoxContainer = ui.frame(p.name)
	_small(box, "%s%s" % [p.get("job", ""), "   —   " + m.level_name(name, who) if close_to else ""], 16, (p.color as Color).lightened(0.3))
	if close_to:
		_bar(box, m.points(name, who) / 100.0, p.color)
	for o: Dictionary in m.open_missions():
		if o.who == who:
			var b: Button = ui._button(box, "Mission : « %s »" % o.title, func(): ui.close(); ask("start", [o.id]))
			b.add_theme_color_override("font_color", Style.AMBER)
	if not close_to:
		ui._button(box, "Discuter", func(): ui.close(); ask("small_talk", [who]))
		if who == "maud":
			ui._button(box, "Demander du travail en salle", func(): ui.close(); ask("work", ["service"]), not m.busy())
			ui._button(box, "Demander du travail en cuisine", func(): ui.close(); ask("work", ["cuisine"]), not m.busy())
		ui._button(box, "Au revoir", ui.close)
		return
	var talked: bool = m.topic(name, who).is_empty()
	ui._button(box, "Discuter" if not talked else "Discuter (déjà fait aujourd'hui)", func(): ui.turn(_talk.bind(who)), true)
	var given: bool = m.love(name, who).given == m.state.day
	ui._button(box, "Offrir quelque chose" if not given else "Offrir quelque chose (demain)", func(): ui.turn(_gifts.bind(who)), not given)
	ui._button(box, "Sortir ensemble", func(): ui.turn(_dates.bind(who)), level >= 1)
	if story.friends.following.has(who):
		ui._button(box, "Tu peux rester ici", func(): ui.close(); ask("walk_with", [who, false]))
	else:
		ui._button(box, "Viens avec moi", func(): ui.close(); ask("walk_with", [who, true]), level >= 1)
	if who in Folk.GIRLS and level >= 1:
		ui._button(box, "Tenue", func(): ui.turn(_outfits.bind(who)))
	if level >= 1:
		ui._button(box, "Danser", func(): ui.close(); ask("dance_with", [who]))
	if m.can_say_word(name, who):
		_amber(ui._button(box, "Lui dire ce que tu ressens", func(): ui.close(); ask("word", [who])))
	if m.can_propose(name, who):
		_amber(ui._button(box, "La demander en mariage (bague : %d €)" % Model.RING, func(): ui.close(); ask("propose", [who]), m.can_pay(Model.RING)))
	var e: Dictionary = m.love(name, who)
	if e.ring and not e.married:
		_amber(ui._button(box, "Se marier, sur la jetée", func(): ui.close(); ask("wed", [who])))
	if e.word:
		ui._button(box, "Se séparer...", func(): ui.turn(_part.bind(who)))
	ui._button(box, "Au revoir", ui.close)


func _amber(b: Button) -> void:
	b.add_theme_color_override("font_color", Style.AMBER)


var _said := ""

func _talk(who: String) -> void:
	var p := Folk.person(who)
	var box: VBoxContainer = ui.frame(p.name)
	var t: Array = model().topic(story.my_name(), who)
	if t.is_empty():
		var again: Array = Folk.AGAIN.get(who, ["..."])
		var words: String = again[model().state.day % again.size()]
		if _said != words:
			_said = words
			Voices.say(who, words)
		_quote(box, words, p.color)
		ui._button(box, "D'accord", ui.close)
		return
	if _said != t[1]:  # once, not each time the panel is drawn again
		_said = t[1]
		Voices.say(who, t[1])
	_quote(box, t[1], p.color)
	for k: int in t[2].size():
		var b: Button = ui._button(box, t[2][k][0], func(): ui.close(); ask("talk_to", [who, k]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT


# The presents one can find: in the shops one has been in, and the ones that are everywhere.
func _presents() -> Array:
	var out := ALWAYS.duplicate()
	for k in SHOPS.size():
		if "shop%d" % k in model().state.seen:
			for thing: String in SHOPS[k][2]:
				if not thing in out:
					out.append(thing)
	return out


func _gifts(who: String) -> void:
	var box: VBoxContainer = ui.frame("Un cadeau pour %s" % Folk.person(who).name)
	var list: VBoxContainer = ui._scroll(box, 330)
	var known := _presents()
	for thing: String in known:
		var g: Array = Folk.GIFTS[thing]
		_row(list, g[0], "", [["%d €" % g[1], func(): ui.close(); ask("gift", [who, thing]), model().can_pay(g[1])]])
	_small(box, "Entre dans les boutiques de la ville pour trouver d'autres idées (%d sur %d)." % [known.size(), Folk.GIFTS.size()] if known.size() < Folk.GIFTS.size() else "Tu connais toutes les vitrines de la ville.")
	ui._button(box, "Retour", func(): ui.turn(_friend.bind(who)))


func _dates(who: String) -> void:
	var box: VBoxContainer = ui.frame("Sortir avec %s" % Folk.person(who).name)
	for where: String in Folk.DATES:
		var d: Dictionary = Folk.DATES[where]
		var why: String = model().no_date(story.my_name(), who, where)
		_row(box, d.name, why if why != "" else "Gratuit." if d.price == 0 else "%d €." % d.price, [["On y va", func(): ui.close(); ask("date", [who, where]), why == "" and not model().busy()]])
	if model().busy():
		_small(box, "Finis d'abord la mission en cours : elle n'aime pas qu'on regarde l'heure.")
	ui._button(box, "Retour", func(): ui.turn(_friend.bind(who)))


func _outfits(who: String) -> void:
	var s: Dictionary = model().state
	var worn: String = s.wear.get(who, "")
	var box: VBoxContainer = ui.frame("Tenue de %s" % Folk.person(who).name)
	var list: VBoxContainer = ui._scroll(box, 330)
	_row(list, "La sienne", "", [["Portée" if worn == "" else "Mettre", func(): ask("outfit", [who, ""]), worn != ""]])
	for id: String in Wear.OUTFITS:
		var o: Dictionary = Wear.OUTFITS[id]
		if id in s.clothes or id == "maud":
			_row(list, o.name, o.text, [["Portée" if worn == id else "Mettre", func(): ask("outfit", [who, id]), worn != id]], Color(o.cloth))
	if s.clothes.is_empty():
		_small(list, "Les autres tenues se gagnent à la roulette du casino, ou s'achètent à la Friperie du boulevard.")
	var won: Array = s.dyes_won.get(who, [])
	if not won.is_empty():
		_heading(list, "Couleurs gagnées à la roulette")
		var dyed: String = s.dyes.get(who, "")
		_row(list, "Ses vraies couleurs", "", [["Portées" if dyed == "" else "Mettre", func(): ask("dye", [who, ""]), dyed != ""]])
		for name: String in won:
			_row(list, name, "", [["Portée" if dyed == name else "Mettre", func(): ask("dye", [who, name]), dyed != name]], Arcade.Wardrobe.COLOURS[name].dye)
	ui._button(box, "Retour", func(): ui.turn(_friend.bind(who)))


func _part(who: String) -> void:
	var box: VBoxContainer = ui.frame("Se séparer de %s ?" % Folk.person(who).name)
	ui._text(box, "Elle comprendra. Elle comprend toujours. C'est bien le problème.")
	ui._button(box, "Rester ensemble", func(): ui.turn(_friend.bind(who)))
	ui._button(box, "Se séparer", func(): ui.close(); ask("part", [who]))


# --- an inhabitant ---

func citizen(k: int) -> void:
	ui.show_panel("citizen:%d" % k, _citizen.bind(k))


func _citizen(k: int) -> void:
	var c := Citizens.one(k)
	var f: Dictionary = model().folk(k)
	var box: VBoxContainer = ui.frame(c.name)
	var mood: int = f.mood
	var feels := "ne te connaît pas" if f.turn == 0 and mood == 0 else "t'adore" if mood >= 50 else "t'aime bien" if mood >= 15 else "t'en veut" if mood <= -40 else "se méfie de toi" if mood <= -10 else "te connaît de vue"
	_small(box, "%s. De nature %s. %s %s." % [(c.job as String)[0].to_upper() + (c.job as String).substr(1), c.temper_name, "Elle" if c.woman else "Il", feels], 16, Color(c.cloth).lightened(0.5))
	var busy: bool = model().busy()
	ui._button(box, "Parler", func(): ui.close(); ask("hail", [k]))
	ui._button(box, "Raconter une blague", func(): ui.close(); ask("joke", [k]))
	ui._button(box, "Donner 10 €", func(): ui.close(); ask("alms", [k]), model().can_pay(10))
	ui._button(box, "Défier à la course", func(): ui.close(); ask("duel", [k, "course"]), not busy)
	ui._button(box, "Défier à la danse", func(): ui.close(); ask("duel", [k, "danse"]), not busy)
	ui._button(box, "Demander si quelqu'un a du travail", func(): ui.close(); ask("any_work", [k]), not busy)
	ui._button(box, "Faire les poches", func(): ui.close(); ask("steal", [k]))
	ui._button(box, "Au revoir", ui.close)


# --- moves ---

func emotes() -> void:
	ui.show_panel("emotes", _emotes)


func _emotes() -> void:
	var box: VBoxContainer = ui.frame("Gestes")
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for e: Array in [["Danser", "dance"], ["Saluer", "wave"], ["Applaudir", "clap"], ["S'asseoir", "sit"], ["Téléphoner", "phone"], ["Lever les mains", "hands_up"], ["Discuter", "talk"], ["S'allonger", "down"]]:
		var b: Button = ui._button(grid, e[0], func():
			ui.close()
			story.pose = e[1])
		b.custom_minimum_size.x = 250
	ui._button(box, "Appareil photo", phone.bind("photo"))
	ui._button(box, "Fermer", ui.close)


# --- who did it? ---

func accuse(clues: Array, four: Array) -> void:
	ui.show_panel("accuse", _accuse.bind(clues, four))


func _accuse(clues: Array, four: Array) -> void:
	var box: VBoxContainer = ui.frame("Qui a fait ça ?")
	for c: Variant in clues:
		_quote(box, str(c), Style.AMBER)
	for k in four.size():
		ui._button(box, Citizens.title(four[k]), func(): ui.close(); ask("step", ["name", k]))
	ui._button(box, "Encore un instant", ui.close)


# --- shops ---

func boutique(n: int) -> void:
	if not "shop%d" % n in model().state.seen:
		ask("visit", [n])
	ui.show_panel("boutique:%d" % n, _boutique.bind(n))


func _boutique(n: int) -> void:
	var s: Dictionary = model().state
	var box: VBoxContainer = ui.frame(SHOPS[n][0], WIDE if n in [2, 11] else 580.0)
	_small(box, SHOPS[n][1])
	match n:
		1:
			var at: int = s.shops.get("laverie", 0)
			_row(box, "La laverie elle-même", "Niveau %d" % at if at > 0 else "Elle est à vendre. Le savon aussi.", [[money(model().shop_price("laverie")), func(): ask("shop", ["laverie"]), model().can_pay(model().shop_price("laverie"))]])
		2:
			_friperie(box)
		3:
			_row(box, "Une couronne", "Pour toi. Personne ne demandera pourquoi.", [["%d €" % Wear.FOR_PLAYERS.couronne[3], func(): ask("hat", ["couronne"]), model().can_pay(Wear.FOR_PLAYERS.couronne[3]) and not "couronne" in s.hats]])
			_small(box, "La bague se choisit à deux : elle attend ici le jour où tu demanderas (%d €)." % Model.RING)
		5:
			_row(box, "Boisson « Ressort »", "Rend le souffle, la batterie, et un peu trop d'optimisme.", [["6 €", func(): ask("snack", ["ressort"]), model().can_pay(6)]])
		6:
			_small(box, "Une couleur : 20 €. Le silence est offert.", 16, Color.WHITE)
			_colours(box, Goods.HAIRS, me().get("hair", ""), func(c: String): ask("hair", [c]))
			ui._button(box, "Ma couleur d'avant", func(): ask("hair", [""]))
		9:
			_row(box, "Trousse complète", "Remet sur pied. L'ordonnance est illisible, comme il se doit.", [["12 €", func(): ask("snack", ["trousse"]), model().can_pay(12)]])
		10:
			_row(box, "Une semaine de travail à l'étranger", "Shanghai, Bangkok ou Paris : le contrat « Intérim » se prend au tableau, l'avion à l'aérogare.", [["GPS", func(): _guide(Roads.flat(Places.at("airport")), "l'aérogare")]])
			_row(box, "Un week-end à ne rien faire", "Une journée passe. On revient avec un coup de soleil et des opinions.", [["45 €", func(): ui.close(); ask("weekend"), model().can_pay(45) and not model().busy()]])
		11:
			_bank(box)
		13:
			var fish: int = s.bag.count("poisson") + s.stash.count("poisson")
			_row(box, "Vendre ta pêche", "Tu as %d poisson%s." % [fish, "s" if fish > 1 else ""], [["%d €" % (fish * Goods.LOOT.poisson[1]), func(): ask("sell_fish"), fish > 0]])
		14:
			if s.pet:
				_small(box, "Boulon est passé prendre des nouvelles de ses cousins en vitrine.")
			else:
				_row(box, "Boulon, petit robot de compagnie", "Il roule, il bipe, il a peur du noir. À payer ici, à prendre au garage : Inès lui revisse une roue.", [["%d €" % Model.BOLT, func(): ui.close(); ask("pet"), model().can_pay(Model.BOLT)]])
		15:
			_small(box, "Sur le comptoir, un mot : « Revenez quand ce sera loué. »", 16, Color.WHITE)
	if not (SHOPS[n][2] as Array).is_empty():
		_small(box, "En vitrine, des idées de cadeaux : %s." % ", ".join((SHOPS[n][2] as Array).map(func(g: String) -> String: return (Folk.GIFTS[g][0] as String).to_lower())), 16, Color.WHITE)
	ui._button(box, "Sortir", ui.close)


func _friperie(box: Container) -> void:
	var s: Dictionary = model().state
	var list: VBoxContainer = ui._scroll(box, 360, WIDE - 44.0)
	_heading(list, "Pour elles")
	for id: String in Wear.OUTFITS:
		var o: Dictionary = Wear.OUTFITS[id]
		if o.price > 0:
			var has: bool = id in s.clothes
			_row(list, o.name, o.text, [["Achetée" if has else "%d €" % o.price, func(): ask("clothes", [id]), not has and model().can_pay(o.price)]], Color(o.cloth))
	_heading(list, "Pour toi : la couleur de tes habits (15 €)")
	_colours(list, Goods.CLOTHES, me().get("cloth", ""), func(c: String): ask("cloth", [c]))
	_heading(list, "Pour toi : sur la tête")
	for id: String in Wear.FOR_PLAYERS:
		var h: Array = Wear.FOR_PLAYERS[id]
		if id == "" or id == "couronne" or id in ["noel", "bois"] and not story.show_winter:
			continue
		var has: bool = id in s.hats
		_row(list, h[2], "", [["Acheté" if has else "%d €" % h[3], func(): ask("hat", [id]), not has and model().can_pay(h[3])]])


func _bank(box: Container) -> void:
	var s: Dictionary = model().state
	_small(box, "Sur ton compte : %s. En poche : %s. Le compte prend 2 %% chaque matin, dans le bon sens, et ne se perd pas quand on tombe." % [money(s.bank), money(s.money)], 18, Color.WHITE)
	var sums := [50, 200, 1000]
	_row(box, "Déposer", "", sums.map(func(n: int) -> Array: return [str(n), func(): ask("bank", [n]), s.money >= n]) + [["Tout", func(): ask("bank", [s.money]), s.money > 0]])
	_row(box, "Retirer", "", sums.map(func(n: int) -> Array: return [str(n), func(): ask("bank", [-n]), s.bank >= n]) + [["Tout", func(): ask("bank", [-s.bank]), s.bank > 0]])


func machine() -> void:
	ui.show_panel("machine", func():
		var box: VBoxContainer = ui.frame("Distributeur", WIDE)
		_small(box, "Bonjour. Ce distributeur a aussi des sentiments, mais il ne les distribue pas.")
		_bank(box)
		ui._button(box, "Reprendre sa carte", ui.close))


# --- at home ---

func wardrobe() -> void:
	ui.show_panel("wardrobe", _wardrobe)


func _wardrobe() -> void:
	var s: Dictionary = model().state
	var p := me()
	var box: VBoxContainer = ui.frame("La penderie", WIDE)
	var list: VBoxContainer = ui._scroll(box, 400, WIDE - 44.0)
	var look: int = p.get("look", 0)
	_row(list, "Toi : allure %d sur %d" % [look + 1, Model.LOOKS], "Le miroir est honnête, mais poli.", [["<", func(): ask("look", [posmod(look - 1, Model.LOOKS)])], [">", func(): ask("look", [posmod(look + 1, Model.LOOKS)])]])
	var hat: String = p.get("hat", "")
	_row(list, "Rien sur la tête", "", [["Porté" if hat == "" else "Mettre", func(): ask("hat", [""]), hat != ""]])
	for id: String in s.hats:
		_row(list, Wear.FOR_PLAYERS[id][2], "", [["Porté" if hat == id else "Mettre", func(): ask("hat", [id]), hat != id]])
	_row(list, "Les couleurs de tes habits", "Celles d'origine.", [["Remettre", func(): ask("cloth", [""]), p.get("cloth", "") != ""]])
	_heading(list, "Les tenues des filles")
	for who: String in Folk.GIRLS:
		if model().level(story.my_name(), who) >= 1:
			_row(list, Folk.person(who).name, Wear.OUTFITS[s.wear[who]].name if s.wear.has(who) else "Sa tenue à elle", [["Changer", func(): ui.turn(_outfits.bind(who))]], Folk.person(who).color)
	ui._button(box, "Fermer la penderie", ui.close)


func bed(where := "flat") -> void:
	ui.show_panel("bed", func():
		var box: VBoxContainer = ui.frame("Dormir" if where == "flat" else "Un lit de camp")
		_small(box, "Il est %s." % Model.clock(model().state.minute))
		for h: Array in [[8, "Jusqu'au matin (8 h)"], [11, "Jusqu'au service de midi (11 h)"], [18, "Jusqu'au soir (18 h)"], [22, "Jusqu'à l'ouverture du club (22 h)"], [2, "Jusqu'à l'heure où elles sont libres (2 h)"]]:
			ui._button(box, h[1], func(): ui.close(); ask("sleep", [h[0]]))
		ui._button(box, "Finalement non", ui.close))


func pet() -> void:
	ui.show_panel("pet", func():
		var box: VBoxContainer = ui.frame("Boulon")
		if not model().state.pet:
			_small(box, "Un coussin vide, avec un mot de l'agence : « Convient à un petit robot. » Il y en a un en vitrine, au magasin de jouets.")
		else:
			_quote(box, ["Bip.", "Bip bip. (Il a rangé tes clés dans le frigo.)", "Biiiip ? (Il demande si c'est encore toi.)", "Bip. (Il a appris à dire ton nom. Le voilà.)"][model().state.day % 4], Color(0.7, 1.0, 0.9))
			ui._button(box, "Viens, Boulon !" if story.doings.pet_with != story.me() else "Rentre à la maison, Boulon", func(): ui.close(); ask("pet_him"))
		ui._button(box, "Se relever", ui.close))


# --- cars ---

var _car := 0

func garage() -> void:
	_car = 0
	ui.show_panel("garage", _garage)


func _garage() -> void:
	var s: Dictionary = model().state
	var box: VBoxContainer = ui.frame("Le garage d'Inès", WIDE)
	_car = clampi(_car, 0, s.cars.size() - 1)
	var c: Dictionary = s.cars[_car]
	_row(box, CAR_NAMES[c.kind], "Voiture %d sur %d" % [_car + 1, s.cars.size()], [["<", func(): _car = posmod(_car - 1, s.cars.size()); ui.turn(_garage)], [">", func(): _car = posmod(_car + 1, s.cars.size()); ui.turn(_garage)]], Color(c.paint))
	var list: VBoxContainer = ui._scroll(box, 340, WIDE - 44.0)
	_small(list, "Peinture (%d €). Une voiture repeinte n'est plus recherchée." % Model.PAINT, 16, Color.WHITE)
	_colours(list, PAINTS, c.paint, func(v: String): ask("tune", [_car, "paint", v]))
	_small(list, "Néons sous la caisse (%d €)" % Model.NEON, 16, Color.WHITE)
	_colours(list, NEONS.keys(), c.neon, func(v: String): ask("tune", [_car, "neon", v]))
	if c.neon != "":
		ui._button(list, "Enlever les néons", func(): ask("tune", [_car, "neon", ""]))
	_row(list, "Jantes", "Modèle %d sur 4" % (c.rims + 1), [["Suivantes, %d €" % Model.RIMS, func(): ask("tune", [_car, "rims", (c.rims + 1) % 4]), model().can_pay(Model.RIMS)]])
	if c.engine < Model.ENGINES.size():
		_row(list, "Moteur, étage %d" % (c.engine + 1), "Plus vite, plus fort, plus bruyant." if c.engine == 0 else "Avec la nitro : Maj au volant (LB à la manette).", [["%d €" % Model.ENGINES[c.engine], func(): ask("tune", [_car, "engine", 0]), model().can_pay(Model.ENGINES[c.engine])]])
	else:
		_row(list, "Moteur au maximum", "Inès dit qu'au-delà, ça s'appelle un avion.")
	if "epiderme" in s.done:
		_heading(list, "L'atelier du fond : la peau humaine")
		for who: String in Folk.GIRLS:
			var human: bool = who in s.human
			_row(list, Folk.person(who).name, "Version humaine" if human else "Version d'origine", [["Redevenir robot" if human else "Devenir humaine", func(): ask("skin", [who, not human])]], Folk.person(who).color)
	ui._button(box, "Sortir du garage", ui.close)


func dealer() -> void:
	ui.show_panel("dealer", _dealer)


func _dealer() -> void:
	var s: Dictionary = model().state
	var box: VBoxContainer = ui.frame("Auto Néon", WIDE)
	_small(box, "« Toutes nos voitures ont été neuves. » Livraison devant la porte, ballons compris.")
	for kind: String in Model.CARS:
		var how: Dictionary = Car.KINDS[kind]
		_row(box, CAR_NAMES[kind], "%d km/h, 4 places%s" % [int(how.top * 3.6), ", sans toit" if how.has("open") else ""], [[money(Model.CARS[kind]), func(): ui.close(); ask("car_buy", [kind]), model().can_pay(Model.CARS[kind]) and s.cars.size() < 8]])
	_small(box, "Tu as %d voiture%s. Huit au plus : la ville n'a que tant de trottoirs." % [s.cars.size(), "s" if s.cars.size() > 1 else ""])
	ui._button(box, "Merci, je regarde", ui.close)


# --- the hideout ---

func fence() -> void:
	ui.show_panel("fence", _fence)


func _fence() -> void:
	var s: Dictionary = model().state
	var box: VBoxContainer = ui.frame("Le receleur")
	_small(box, "« Je ne demande pas d'où ça vient. Je demande juste si ça y retourne. »")
	var sum := 0
	for thing: String in s.stash:
		sum += model().fence(thing)
	var bag := 0
	for thing: String in s.bag:
		bag += model().fence(thing)
	_row(box, "Dans ton sac : %d objets" % s.bag.size(), "Environ %s" % money(bag), [["Vider dans la réserve", func(): ask("empty_bag"), not s.bag.is_empty()]])
	_row(box, "Dans la réserve : %d objets" % s.stash.size(), "Sa part déjà prise. Elle baisse quand ta réputation monte dans la rue.", [["Vendre, %s" % money(sum), func(): ask("sell_stash"), sum > 0]])
	ui._button(box, "Repartir sans rien toucher", ui.close)


func computer() -> void:
	ui.show_panel("computer", _computer)


func _computer() -> void:
	var s: Dictionary = model().state
	var box: VBoxContainer = ui.frame("matos-discret.baie", WIDE)
	_small(box, "Livraison immédiate. Emballage neutre. Avis des clients : « ... »")
	var list: VBoxContainer = ui._scroll(box, 370, WIDE - 44.0)
	for id: String in Goods.TOOLS:
		var t: Array = Goods.TOOLS[id]
		var has: bool = id in s.tools
		_row(list, t[0], t[2], [["Commandé" if has else "%d €" % t[1], func(): ask("tool", [id]), not has and model().can_pay(t[1])]])
	var names := {"impulsion": ["Pistolet à impulsions", "Endort quatre secondes. Garanti sans douleur, sans trace, sans facture."], "peinture": ["Lance-peinture", "Murs, voitures, capitaines."], "confettis": ["Canon à confettis", "Interdit dans quatre mariages."]}
	for arm: String in Goods.BULLETS:
		var has: bool = arm in me().get("arms", [])
		_row(list, names[arm][0], names[arm][1], [["Commandé" if has else "%d €" % Goods.BULLETS[arm], func(): ask("arm", [arm]), not has and model().can_pay(Goods.BULLETS[arm])]])
	ui._button(box, "Effacer l'historique", ui.close)


func plans() -> void:
	ui.show_panel("plans", _plans)


func _plans() -> void:
	var box: VBoxContainer = ui.frame("Le tableau des coups", WIDE)
	_small(box, "Entrer par la porte, remplir le sac, ressortir. Si quelqu'un te voit : une minute avant la Brigade.")
	var rank: int = model().rank("rue")
	for h: Array in [["c1", "Un appartement", "Une ou deux personnes qui dorment. Du petit matériel.", 0], ["c2", "La villa", "Des rondes, deux caméras, un coffre derrière le tableau.", 1], ["c3", "Carat & Fils", "Vitrines, caméras, gardien. Tout brille, y compris les ennuis.", 2], ["c4", "La Banque du Découvert", "Le grand coup. Gardes, caméras, salle des coffres.", 4]]:
		var open: bool = rank >= h[3]
		_row(box, h[1], h[2] if open else "Pas avant le rang %d dans la rue (tu es au rang %d)." % [h[3], rank], [["Normal", func(): ui.close(); ask("plan", [h[0], false]), open and not model().busy()], ["Difficile", func(): ui.close(); ask("plan", [h[0], true]), open and not model().busy()]])
	if story.show_winter:
		_row(box, "Édition de Noël : la réserve de la Brigade", "Ils ont confisqué les cadeaux de la ville. On les reprend, on les rend.", [["On y va", func(): ui.close(); ask("work", ["saisie"]), not model().busy()]], Color(0.9, 0.25, 0.25))
	_small(box, "Difficile : plus de monde, moins de temps, et un butin moitié plus lourd.")
	ui._button(box, "Laisser le tableau tranquille", ui.close)


# --- work, food, places ---

# A choice of a few things to ask: title, words, [[text, kind, args, possible?], ...]
func choices(title: String, words: String, list: Array) -> void:
	ui.show_panel("choices", func():
		var box: VBoxContainer = ui.frame(title)
		if words != "":
			_small(box, words)
		for l: Array in list:
			ui._button(box, l[0], func(): ui.close(); ask(l[1], l[2]), l[3] if l.size() > 3 else true)
		ui._button(box, "Rien, merci", ui.close))


# Behind the bar of the Underground: something in it, something on it.
func mixer() -> void:
	const Jobs := preload("res://scripts/histoire/jobs.gd")
	var mix := [0, 0]
	ui.show_panel("mixer", _mix.bind(mix, Jobs.BASES, Jobs.EXTRAS))


func _mix(mix: Array, bases: Array, extras: Array) -> void:
	var box: VBoxContainer = ui.frame("Derrière le comptoir")
	for side in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var all: Array = [bases, extras][side]
		for k in all.size():
			var b: Button = ui._button(row, ("[ %s ]" if mix[side] == k else "%s") % all[k].capitalize(), func():
				mix[side] = k
				ui.turn(_mix.bind(mix, bases, extras)))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._button(box, "Secouer : %s + %s" % [bases[mix[0]].to_lower(), extras[mix[1]]], func(): ui.close(); ask("job", ["mixed", mix[0] * 3 + mix[1]]))


# --- the casino ---

func tokens() -> void:
	ui.show_panel("tokens", _tokens)


func _tokens() -> void:
	var s: Dictionary = model().state
	var box: VBoxContainer = ui.frame("Le comptoir du casino")
	_small(box, "Tu as %d jetons. La roulette en prend %d par tour. Il y en a dans les sous-sols, quelques-uns en ville, et d'autres ici." % [s.jetons, Arcade.SPIN_COST], 18, Color.WHITE)
	for n: Array in [[8, 45], [40, 200], [100, 450]]:
		_row(box, "%d jetons" % n[0], "", [["%d €" % n[1], func(): ask("jetons", [n[0]]), model().can_pay(n[1])]])
	_small(box, "La maison ne reprend pas les jetons. La maison ne reprend rien.")
	ui._button(box, "Retourner jouer", ui.close)


# The wheel is on the wall: its own camera shows it, the panel is beside.
func wheel() -> void:
	ui.show_panel("wheel", _wheel)


func _wheel() -> void:
	var box: VBoxContainer = ui.frame("Roulette", 0.0)
	ui.panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	ui.panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui.panel.offset_right = -36
	var s: Dictionary = model().state
	var turning: bool = story.doings.wheel != null and story.doings.wheel.turning
	var said := _small(box, "Ça tourne..." if turning else story.doings.wheel_said if story.doings.wheel_said != "" else "Des tenues, des couleurs, des jetons, de l'argent : douze cases, toutes aussi probables.", 18, Color(1, 0.92, 0.6))
	said.custom_minimum_size = Vector2(330, 96)
	_small(box, "Tu as %d jetons." % s.jetons)
	ui._button(box, "Tourner (%d jetons)" % Arcade.SPIN_COST, func(): ask("spin"), not turning and s.jetons >= Arcade.SPIN_COST)
	ui._button(box, "S'éloigner", ui.close)


# what: "sous" (the machine), "21" (cards) or "numeros" (the ball).
func table(what: String) -> void:
	ui.show_panel("table:" + what, _show_table.bind(what))


func _show_table(what: String) -> void:
	var box: VBoxContainer = ui.frame({"sous": "La machine à sous", "21": "Vingt-et-un", "numeros": "Les numéros"}[what], WIDE)
	_small(box, "En poche : %s." % money(model().state.money), 16, Color.WHITE)
	_table = Table.new()
	_table.story = story
	_table.what = what
	_table.custom_minimum_size = Vector2(WIDE - 44.0, 230)
	_table.state = story.doings.tables.get(what, {})
	box.add_child(_table)
	var on: bool = _table.state.get("on", false)
	var rich: int = model().state.money
	match what:
		"sous":
			_small(box, "Trois pareils : on gagne. Trois Frenni : on gagne beaucoup. Trois grille-pain : on gagne un grille-pain.")
			_bets(box, func(n: int): ask("slot", [n]), rich, not on)
		"21":
			_small(box, "Le plus près de 21 sans dépasser. Le croupier tire jusqu'à 17, et soupire à 18.")
			if on:
				var row := HBoxContainer.new()
				box.add_child(row)
				for b: Array in [["Une carte", "hit"], ["Je reste", "stand"]]:
					var button: Button = ui._button(row, b[0], func(): ask("cards", [b[1], 0]))
					button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				_bets(box, func(n: int): ask("cards", ["deal", n]), rich, true)
		"numeros":
			_small(box, "Une couleur double la mise. Un numéro la multiplie par douze.")
			var row := HBoxContainer.new()
			box.add_child(row)
			for c: Array in [["Rouge", "rouge"], ["Noir", "noir"], ["Mon numéro : %d" % _number, "n"]]:
				var button: Button = ui._button(row, c[0], func(): ask("ball", [20, c[1] if c[1] != "n" else str(_number)]), not on and rich >= 20)
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ui._button(row, "+", func(): _number = _number % 12 + 1; ui.turn(_show_table.bind(what)), not on)
			_small(box, "Mise : 20 €.")
	ui._button(box, "Quitter la table", ui.close, not on or what == "21")


var _number := 7

# The host told how it goes: the panel is drawn again.
func table_changed() -> void:
	if ui.page() == "wheel":
		ui.turn(_wheel)
	elif ui.page().begins_with("table:"):
		ui.turn(_show_table.bind(ui.page().trim_prefix("table:")))


func _bets(box: Container, action: Callable, rich: int, can: bool) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	for n: int in [5, 20, 100]:
		var b: Button = ui._button(row, "Miser %d €" % n, action.bind(n), can and rich >= n)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
