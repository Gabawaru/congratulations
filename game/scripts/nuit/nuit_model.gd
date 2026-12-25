extends RefCounted
# "Nuit Blanche" rules and progression, without nodes (tested in tests/test_nuit_model.gd).
# The girls are rescued from the basements at night; their trust unlocks their scenes, which play
# only in the private rooms (firm limits: adults only, she invites, never on a public floor).
# Save: {version, tokens, deepest, difficulty, girls: {key: {trust, outfit, colour}}, seen: [scene ids],
# clothes and colours: {key: [what was won for her]}, wheel: [prizes], told: [the scenes of the story already
# seen, see tale.gd], pages: [those of the notebook that were found]}.

const Wardrobe := preload("res://scripts/nuit/wardrobe.gd")
const Tale := preload("res://scripts/nuit/tale.gd")
const VERSION := 3
const FIRST_FLOORS := [0, 1, 7, 8]  # where the four basements of the first version (its saves) are now
const MAX_TRUST := 100
const RESCUE_TRUST := 10
const RESCUE_AGAIN_TRUST := 15
const NIGHT_TRUST := 4
const GIFT_COST := 5
const GIFT_TRUST := 8
const FIRST_SCENE_TRUST := 20
const TRIO_TRUST := 90
const BONUS_GIRLS := 5  # Fredina's scene: once this many girls are rescued
const UNDRESSED := ["Nue"]  # not an outfit: never seen in the basements
const SPIN_COST := 8  # jetons: one night in the first basement
# The wheel of the Salon, one wedge after the other, each as likely as the next. A number: jetons; "again":
# the spin is paid back; "gift": every girl trusts the players a little more.
const WHEEL := ["colour", 4, "clothes", "colour", "gift", "colour", 12, "clothes", "colour", "again", "colour", 60]
const ROUND_TRUST := 5

# Hub model (the FAPNAF one has outfits and dances), the original games she can be lost in (their
# basements: "" when she was not there), and lines.
const GIRLS := {
	"bonfie": {"name": "Bonfie", "hub": "bonfie", "ufn": "bonfie_ufn", "fapnaf": "bonfie",
		"lines": ["Tu veux un café ? C'est la maison qui offre... enfin, toi.", "J'ai gardé une part de pizza pour toi.", "Pas une égratignure, cette fois, promis ?"],
		"invite": "Dis... j'ai fini mon service. Tu m'accompagnes dans un coin tranquille ?"},
	"chiku": {"name": "Chiku", "hub": "chiku", "ufn": "chiku_ufn", "fapnaf": "chiku",
		"lines": ["Record battu ! Bon, c'était une partie en solo, mais quand même.", "Si un robot te court après, cours plus vite. Logique.", "J'ai faim. J'ai toujours faim."],
		"invite": "J'ai envie d'un autre genre de jeu ce soir. Tu viens avec moi ?"},
	"fexa": {"name": "Fexa", "hub": "fexa", "ufn": "fexa_ufn", "fapnaf": "fexa",
		"lines": ["Quoi ? Je ne t'attendais pas. Pas du tout.", "Tu m'as sortie de là-dessous, ça ne veut pas dire que je te dois quelque chose.", "...Bon, merci. Ne le répète à personne."],
		"invite": "Arrête de me regarder comme ça. ...Ou alors suis-moi, et fais-le de plus près."},
	"frenni": {"name": "Frenni", "hub": "frenni", "ufn": "frenni_ufn", "fapnaf": "frenni",
		"lines": ["Une star a besoin de son public. Tu es mon public.", "Les projecteurs me manquaient, en bas.", "Applaudis, au moins !"],
		"invite": "Ce soir, représentation privée. Un seul spectateur. Tu as ta place ?"},
	"marie": {"name": "Marie", "hub": "marie", "ufn": "marie_ufn", "fapnaf": "marie",
		"lines": ["Oh... c'est toi. Ça va mieux quand tu es là.", "Il faisait si froid, en bas.", "Tu restes encore un peu ?"],
		"invite": "Je ne veux pas être seule cette nuit... Tu viens avec moi ?"},
	"goldie": {"name": "Goldie", "hub": "goldie", "ufn": "", "fapnaf": "goldie",
		"lines": ["Mon ange gardien en personne.", "Le luxe, c'est d'avoir quelqu'un qui revient te chercher.", "Tu as de la poussière partout. Viens là."],
		"invite": "J'ai réservé la plus belle pièce. Pour nous deux. Tu me suis ?"},
	"type0": {"name": "Type 0", "hub": "type0", "ufn": "type0_ufn", "fapnaf": "",
		"lines": ["Analyse : présence de l'utilisateur. Satisfaction : élevée.", "Protocole de remerciement : exécuté.", "Je ne bugge pas. Je réfléchis."],
		"invite": "Nouveau protocole disponible : intimité. Consentement de ma part : oui. Et toi ?"},
}

# Basements, shallowest first. level: the decor (addons/nuit_bake); pool: who can be lost there (see
# GIRLS, "all": anyone); hunters/speed: count and chase speed; value: jetons per token; light:
# brightness of its lamps; fog: its colour and density; step: the sound of the floor; water: height
# under which feet are in it; mood: its music and its air (catalog/musics.json), its level's if not
# said; text: what the elevator's card says of it.
const FLOORS := [
	{"name": "-1  Pizzeria", "level": "pizzeria", "pool": "ufn", "hunters": 2, "speed": 4.6, "tokens": 8, "value": 1, "batteries": 2, "light": 1.0, "fog": Color(0.02, 0.02, 0.03, 0.03),
		"text": "Fermée depuis des années. Les fours sont froids, les robots non."},
	{"name": "-2  Backroom", "level": "backroom", "pool": "fapnaf", "hunters": 3, "speed": 5.0, "tokens": 10, "value": 2, "batteries": 3, "light": 1.2, "fog": Color(0.02, 0.02, 0.03, 0.025),
		"text": "Les réserves derrière la scène. Bornes éteintes, couloirs étroits."},
	{"name": "-3  Backrooms, niveau 0", "level": "niveau0", "step": "step_carpet", "pool": "all", "hunters": 3, "speed": 5.0, "tokens": 10, "value": 2, "batteries": 3, "light": 1.0, "fog": Color(0.16, 0.14, 0.06, 0.03),
		"text": "Moquette humide, papier peint jaune, néons qui bourdonnent. Rien n'a de fin."},
	{"name": "-4  Salle de jeux", "level": "jeux", "step": "step_carpet", "pool": "all", "hunters": 3, "speed": 5.2, "tokens": 10, "value": 2, "batteries": 3, "light": 1.0, "fog": Color(0.03, 0.03, 0.05, 0.03),
		"text": "Toboggans et piscine à balles. Quelqu'un joue encore."},
	{"name": "-5  Piscines", "level": "piscines", "water": -0.2, "pool": "all", "hunters": 4, "speed": 5.2, "tokens": 10, "value": 3, "batteries": 3, "light": 1.0, "fog": Color(0.08, 0.13, 0.14, 0.03),
		"text": "Des bassins à perte de vue. Dans l'eau, tes pas s'entendent."},
	{"name": "-6  École", "level": "ecole", "pool": "all", "hunters": 4, "speed": 5.4, "tokens": 11, "value": 3, "batteries": 3, "light": 1.0, "fog": Color(0.02, 0.025, 0.03, 0.03),
		"text": "La cloche ne sonne plus. Les portes des classes, elles, bougent encore."},
	{"name": "-7  Parking", "level": "parking", "pool": "all", "hunters": 5, "speed": 5.6, "tokens": 12, "value": 3, "batteries": 3, "light": 1.0, "fog": Color(0.03, 0.03, 0.025, 0.035),
		"text": "Des rangées de piliers, et toujours une ombre derrière le suivant."},
	{"name": "-8  Pizzeria cauchemar", "level": "pizzeria", "pool": "ufn", "hunters": 4, "speed": 5.4, "tokens": 10, "value": 4, "batteries": 2, "light": 0.35, "fog": Color(0.04, 0.0, 0.0, 0.06),
		"mood": "pizzeria2", "text": "La même pizzeria, plus bas. Beaucoup plus bas."},
	{"name": "-9  Backroom cauchemar", "level": "backroom", "pool": "fapnaf", "hunters": 6, "speed": 5.8, "tokens": 12, "value": 5, "batteries": 3, "light": 0.4, "fog": Color(0.04, 0.0, 0.0, 0.05),
		"mood": "backroom2", "text": "Personne n'est jamais remonté d'ici."},
]

# How hard a night is, chosen by the host at the elevator. hunters: more or fewer of them; speed,
# sight: theirs; hear: how far (m) they hear someone run; calm: seconds before they start hunting;
# prowl: share of their rounds that lead near a player; door: seconds they bang on a shut door, which none can
# open, before they give up, and tired: how long they then leave alone who is behind it; vents: seconds
# before one shut in somewhere comes back elsewhere; stun: seconds a flash keeps them; drain: battery and breath;
# jetons: what the tokens are worth. aim: the lamp must be held on a hunter, a press is not enough.
const DIFFICULTIES := [
	{"name": "Facile", "text": "Moins de traqueurs, plus lents. Ils voient mal, n'entendent rien et renoncent vite devant une porte fermée.",
		"hunters": -1, "speed": 0.82, "sight": 0.7, "hear": 0.0, "prowl": 0.1, "calm": 12.0, "door": 4.0, "tired": 12.0, "vents": 90.0, "stun": 6.0, "drain": 0.6, "jetons": 1.0, "aim": false},
	{"name": "Normal", "text": "Une pression sur la lampe éblouit tout de suite les traqueurs devant toi.",
		"hunters": 0, "speed": 1.0, "sight": 1.0, "hear": 5.0, "prowl": 0.25, "calm": 8.0, "door": 7.0, "tired": 9.0, "vents": 60.0, "stun": 4.0, "drain": 1.0, "jetons": 1.0, "aim": false},
	{"name": "Difficile", "text": "Un traqueur de plus, plus rapides. Ils t'entendent courir. Jetons x1,5.",
		"hunters": 1, "speed": 1.1, "sight": 1.2, "hear": 9.0, "prowl": 0.4, "calm": 5.0, "door": 11.0, "tired": 6.0, "vents": 45.0, "stun": 3.0, "drain": 1.3, "jetons": 1.5, "aim": false},
	{"name": "Hardcore", "text": "La lampe n'éblouit plus d'une pression : il faut la tenir braquée sur le traqueur. Jetons x2,5.",
		"hunters": 2, "speed": 1.18, "sight": 1.4, "hear": 13.0, "prowl": 0.55, "calm": 3.0, "door": 16.0, "tired": 4.0, "vents": 30.0, "stun": 2.5, "drain": 1.6, "jetons": 2.5, "aim": true},
]
const HUNTERS := ["endo", "dr_livesey", "padoru"]
const HUNTER_NAMES := {"endo": "L'endosquelette", "dr_livesey": "Le Dr Livesey", "padoru": "Padoru"}

# Private rooms where scenes play (adult areas). The hub and the basements never show one.
const ROOMS := {"map_fnop_cuarto": "Chambre", "map_fapnaf_vestiaire": "Vestiaire", "map_fapnaf_bureau": "Bureau",
	"map_fapnaf_boutique": "Boutique", "map_fapnaf_skins": "Salle des skins"}

# Softest first: a girl's scenes unlock in this order as her trust grows.
const RANKS := [["baiser", 0], ["seins", 1], ["main", 2], ["branlette", 2], ["frott", 2], ["pieds", 3], ["cuisses", 3],
	["chaise", 4], ["cupidon", 4], ["scène", 4], ["fellation", 5], ["solo", 5], ["missionnaire", 6], ["cowgirl", 7],
	["levrette", 7], ["69", 7], ["krampus", 9]]

var state := {}
var _scenes := {}  # girl key -> ordered scene ids
var _requirements := {}  # scene id -> {girls: [keys], trust: int, rescued: int}
var _names := {}  # scene id -> name


func _init() -> void:
	state = fresh()


static func fresh() -> Dictionary:
	var girls := {}
	return {"version": VERSION, "tokens": 0, "deepest": 0, "difficulty": 1, "girls": girls, "seen": [], "clothes": {}, "colours": {}, "wheel": [],
		"told": [], "pages": []}


# How many hunters a floor has at a difficulty.
static func hunters_on(floor_index: int, difficulty: int) -> int:
	return maxi(1, FLOORS[floor_index].hunters + DIFFICULTIES[difficulty].hunters)


func set_difficulty(index: int) -> void:
	state.difficulty = clampi(index, 0, DIFFICULTIES.size() - 1)


# Who a scene belongs to, from its catalog name ("Fexa - pieds", "Trio Frenni & Bonfie 1").
static func scene_girls(scene_name: String) -> Array:
	var lower := scene_name.to_lower()
	if lower.begins_with("trio"):
		return ["frenni", "bonfie"]
	if lower.contains("krampus"):
		return ["fexa"]
	var who := lower.get_slice(" - ", 0).replace(" ", "")
	return [who] if GIRLS.has(who) else []


static func scene_rank(scene_name: String) -> int:
	var lower := scene_name.to_lower()
	var best := 4
	var found := false
	for pair in RANKS:
		if lower.contains(pair[0]):
			best = pair[1] if not found else maxi(best, pair[1])
			found = true
	return best


# Builds each girl's ordered scene list from the catalog entries (adult scenes only, never child).
func set_catalog(entries: Array) -> void:
	_scenes.clear()
	_requirements.clear()
	_names.clear()
	var per_girl := {}
	for e: Dictionary in entries:
		if e.get("kind") != "scene" or e.get("child", false):
			continue
		_names[e["id"]] = e["name"]
		var who := scene_girls(e["name"])
		if who.size() == 2:
			_requirements[e["id"]] = {"girls": who, "trust": TRIO_TRUST, "rescued": 0}
		elif who.is_empty():
			_requirements[e["id"]] = {"girls": [], "trust": 0, "rescued": BONUS_GIRLS}
		else:
			per_girl.get_or_add(who[0], []).append(e)
	for key: String in per_girl:
		var list: Array = per_girl[key]
		list.sort_custom(func(a, b): return scene_rank(a["name"]) < scene_rank(b["name"]) \
			or (scene_rank(a["name"]) == scene_rank(b["name"]) and a["id"] < b["id"]))
		var ids: Array = list.map(func(e): return e["id"])
		_scenes[key] = ids
		for i in ids.size():
			var need := FIRST_SCENE_TRUST if ids.size() == 1 else \
				FIRST_SCENE_TRUST + roundi(float(MAX_TRUST - FIRST_SCENE_TRUST) * i / (ids.size() - 1))
			_requirements[ids[i]] = {"girls": [key], "trust": need, "rescued": 0}


func all_scenes() -> Array:
	var ids := _requirements.keys()
	ids.sort()
	return ids


func scene_name(id: String) -> String:
	return _names.get(id, id)


func scenes_of(key: String) -> Array:
	var own: Array = _scenes.get(key, []).duplicate()
	for id: String in _requirements:
		if _requirements[id].girls.size() > 1 and key in _requirements[id].girls:
			own.append(id)
	return own


func is_unlocked(id: String) -> bool:
	if not _requirements.has(id):
		return false
	var need: Dictionary = _requirements[id]
	if rescued_count() < need.rescued:
		return false
	return need.girls.all(func(k): return trust(k) >= need.trust and is_rescued(k))


# What is still missing, in words, for the gallery.
func requirement_text(id: String) -> String:
	var need: Dictionary = _requirements.get(id, {})
	if need.is_empty():
		return ""
	if need.girls.is_empty():
		return "Sauver %d filles (%d/%d)" % [need.rescued, rescued_count(), need.rescued]
	return " et ".join(need.girls.map(func(k): return GIRLS[k].name)) + " : confiance %d" % need.trust


func unlocked_count() -> int:
	return _requirements.keys().filter(is_unlocked).size()


func is_rescued(key: String) -> bool:
	return state.girls.has(key)


func rescued_count() -> int:
	return state.girls.size()


func trust(key: String) -> int:
	return state.girls.get(key, {}).get("trust", 0)


func add_trust(key: String, amount: int) -> void:
	if is_rescued(key):
		state.girls[key].trust = clampi(trust(key) + amount, 0, MAX_TRUST)


# Girls that can still be found in a basement of this pool ("ufn" / "fapnaf" / "all"); once everyone
# of the pool is home, an already rescued one is lost again (worth RESCUE_AGAIN_TRUST).
func lost_girl(pool: String, rng: RandomNumberGenerator) -> String:
	var candidates: Array = GIRLS.keys().filter(func(k): return GIRLS[k].get(pool, "all") != "")
	var missing := candidates.filter(func(k): return not is_rescued(k))
	var from: Array = missing if not missing.is_empty() else candidates
	return from[rng.randi_range(0, from.size() - 1)]


# A night ends. success: the girl reached the elevator. Returns the message for the players.
func end_night(floor_index: int, girl: String, tokens_found: int, success: bool, fled: bool) -> String:
	var floor: Dictionary = FLOORS[floor_index]
	if not success and not fled:
		return "Tout le monde est à terre. Les jetons de la nuit sont perdus."
	var earned := roundi(tokens_found * floor.value * DIFFICULTIES[state.difficulty].jetons)
	state.tokens += earned
	if not success:
		return "Retraite : +%d jetons, mais %s est restée en bas." % [earned, GIRLS[girl].name]
	for key: String in state.girls:
		add_trust(key, NIGHT_TRUST)
	var text := ""
	if is_rescued(girl):
		add_trust(girl, RESCUE_AGAIN_TRUST)
		text = "%s est de retour (+%d confiance)." % [GIRLS[girl].name, RESCUE_AGAIN_TRUST]
	else:
		state.girls[girl] = {"trust": RESCUE_TRUST, "outfit": "", "colour": ""}
		text = "%s est sauvée et s'installe au Salon !" % GIRLS[girl].name
	state.deepest = maxi(state.deepest, mini(floor_index + 1, FLOORS.size() - 1))
	return "Nuit réussie : +%d jetons. %s" % [earned, text]


func gift(key: String) -> String:
	if not is_rescued(key):
		return ""
	if state.tokens < GIFT_COST:
		return "Il faut %d jetons pour un cadeau." % GIFT_COST
	if trust(key) >= MAX_TRUST:
		return "%s t'adore déjà au maximum." % GIRLS[key].name
	state.tokens -= GIFT_COST
	add_trust(key, GIFT_TRUST)
	return "%s adore son cadeau ! Confiance %d/%d" % [GIRLS[key].name, trust(key), MAX_TRUST]


func set_outfit(key: String, label: String) -> void:
	if is_rescued(key) and (not label in Wardrobe.CLOTHES.get(key, []) or label in state.clothes.get(key, [])):
		state.girls[key].outfit = label


func set_colour(key: String, colour: String) -> void:
	if is_rescued(key) and colour in colours(key):
		state.girls[key].colour = colour


# --- the wheel ---

# What a girl can wear, out of the outfits of her model: those of the wheel must be won first.
func wardrobe(key: String, labels: Array) -> Array:
	return labels.filter(func(label): return not label in Wardrobe.CLOTHES.get(key, []) or label in state.clothes.get(key, []))


# Her colours: her own ("") and those won for her.
func colours(key: String) -> Array:
	return [""] + state.colours.get(key, [])


func won_count(key: String) -> int:
	return state.clothes.get(key, []).size() + state.colours.get(key, []).size()


# A prize in words.
static func prize_name(prize: Dictionary) -> String:
	if prize.has("label"):  # the casino of the story has prizes of its own (histoire/doings.gd)
		return prize.label
	match prize.kind:
		"clothes", "colour":
			return "%s : %s" % [GIRLS[prize.girl].name, prize.name]
		"tokens":
			return "+%d jetons" % prize.n
		"gift":
			return "Tournée générale"
	return "Rejoue"


# Host: a prize on every wedge. Those already won are never there; once a girl has everything, or all
# have, jetons take the place.
func fill_wheel(rng: RandomNumberGenerator) -> void:
	if state.wheel.size() != WHEEL.size():
		state.wheel = []
		for i in WHEEL.size():
			state.wheel.append({})
	for i in WHEEL.size():
		var prize: Dictionary = state.wheel[i]
		if prize.is_empty() or (prize.has("girl") and prize.name in state[_list_of(prize.kind)].get(prize.girl, [])):
			state.wheel[i] = _new_prize(WHEEL[i], rng)


static func _list_of(kind: String) -> String:
	return "clothes" if kind == "clothes" else "colours"


func _new_prize(wedge: Variant, rng: RandomNumberGenerator) -> Dictionary:
	if wedge is int:
		return {"kind": "tokens", "n": wedge}
	if not wedge in ["clothes", "colour"]:
		return {"kind": wedge}
	for kind: String in ["clothes", "colour"] if wedge == "clothes" else ["colour", "clothes"]:
		var left := []
		for key: String in GIRLS:
			for name: String in Wardrobe.CLOTHES.get(key, []) if kind == "clothes" else Wardrobe.COLOURS.keys():
				if name in state[_list_of(kind)].get(key, []) or state.wheel.any(func(p): return p.get("girl") == key and p.get("name") == name):
					continue
				var prize := {"kind": kind, "girl": key, "name": name}
				for i in 3 if is_rescued(key) else 1:  # rather for those who live here
					left.append(prize)
		if not left.is_empty():
			return left[rng.randi() % left.size()]
	return {"kind": "tokens", "n": SPIN_COST}


# Host: turns the wheel. {index, prize}, or {} when there are not enough jetons. The prize is given at once.
func spin(rng: RandomNumberGenerator) -> Dictionary:
	if state.tokens < SPIN_COST:
		return {}
	fill_wheel(rng)
	var index := rng.randi() % WHEEL.size()
	var prize: Dictionary = state.wheel[index]
	state.tokens -= SPIN_COST
	match prize.kind:
		"tokens":
			state.tokens += int(prize.n)
		"again":
			state.tokens += SPIN_COST
		"gift":
			for key: String in state.girls:
				add_trust(key, ROUND_TRUST)
		_:
			state[_list_of(prize.kind)].get_or_add(prize.girl, []).append(prize.name)
			fill_wheel(rng)
	return {"index": index, "prize": prize}


func mark_seen(id: String) -> void:
	if is_unlocked(id) and not id in state.seen:
		state.seen.append(id)


# --- save ---

static func validate(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != VERSION:
		return false
	if not _int_in(data.get("tokens"), 0, 1000000000) or not _int_in(data.get("deepest"), 0, FLOORS.size() - 1) \
			or not _int_in(data.get("difficulty"), 0, DIFFICULTIES.size() - 1):
		return false
	if not data.get("girls") is Dictionary or not data.get("seen") is Array:
		return false
	for key in data.girls:
		var g: Variant = data.girls[key]
		if not GIRLS.has(key) or not g is Dictionary or not _int_in(g.get("trust"), 0, MAX_TRUST) \
				or not g.get("outfit") is String or not (g.get("colour") == "" or Wardrobe.COLOURS.has(g.get("colour"))):
			return false
	for list in ["clothes", "colours"]:
		if not data.get(list) is Dictionary:
			return false
		for key in data[list]:
			var known: Array = Wardrobe.COLOURS.keys() if list == "colours" else Wardrobe.CLOTHES.get(key, [])
			if not GIRLS.has(key) or not data[list][key] is Array or not data[list][key].all(func(name): return name in known):
				return false
	return data.get("wheel") is Array and data.seen.all(func(s): return s is String)


static func _int_in(value: Variant, low: int, high: int) -> bool:
	return (value is int or (value is float and is_finite(value) and fmod(value, 1.0) == 0.0)) \
		and value >= low and value <= high


# A save of an older version as one of today; others untouched. The first one had four basements and no
# difficulty; the second one no wheel: the outfits worn then are kept, as if they had been won.
static func upgrade(data: Variant) -> Variant:
	if not data is Dictionary or not data.get("version") in [1, 1.0, 2, 2.0] or not data.get("girls") is Dictionary:
		return data
	var out: Dictionary = data.duplicate(true)
	if data.version == 1:
		if not _int_in(data.get("deepest"), 0, FIRST_FLOORS.size() - 1):
			return data
		out.deepest = FIRST_FLOORS[int(data.deepest)]
		out.difficulty = 1
	out.version = VERSION
	out.clothes = {}
	out.colours = {}
	out.wheel = []
	for key in out.girls:
		if out.girls[key] is Dictionary:
			out.girls[key].colour = ""
			if out.girls[key].get("outfit") in Wardrobe.CLOTHES.get(key, []):
				out.clothes[key] = [out.girls[key].outfit]
	return out


static func _is_prize(p: Variant) -> bool:
	if not p is Dictionary:
		return false
	match p.get("kind"):
		"tokens":
			return _int_in(p.get("n"), 1, 1000)
		"clothes", "colour":
			return GIRLS.has(p.get("girl")) and p.get("name") in (Wardrobe.CLOTHES.get(p.girl, []) if p.kind == "clothes" else Wardrobe.COLOURS.keys())
	return p.get("kind") in ["gift", "again"]


# JSON numbers come back as floats: normalised to ints.
static func normalise(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	out.version = int(out.version)
	out.tokens = int(out.tokens)
	out.deepest = int(out.deepest)
	out.difficulty = int(out.difficulty)
	for key in out.girls:
		out.girls[key].trust = int(out.girls[key].trust)
	if out.wheel.size() != WHEEL.size() or not out.wheel.all(_is_prize):
		out.wheel = []  # drawn again
	for prize: Dictionary in out.wheel:
		if prize.has("n"):
			prize.n = int(prize.n)
	var pages := []
	for n: Variant in data.pages if data.get("pages") is Array else []:
		if _int_in(n, 0, Tale.PAGES.size() - 1) and not int(n) in pages:
			pages.append(int(n))
	out.pages = pages
	if data.get("told") is Array:
		out.told = data.told.filter(func(id: Variant) -> bool: return id is String and Tale.SCENES.has(id))
	else:  # a save from before there was a story
		out.told = Tale.behind(out.girls.keys())
	return out


# Whether the arcade is finished, which opens the story mode: everyone is home.
func finished() -> bool:
	return rescued_count() >= GIRLS.size()


# Returns "" or an error; a missing file is a new game, a broken one is kept and not overwritten.
func load_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		state = fresh()
		return ""
	var data: Variant = upgrade(JSON.parse_string(FileAccess.get_file_as_string(path)))
	if not validate(data):
		return "Sauvegarde illisible, gardée telle quelle : %s" % ProjectSettings.globalize_path(path)
	state = normalise(data)
	return ""


func save_file(path: String) -> String:
	if not validate(state):
		return "État invalide, sauvegarde annulée."
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return "Impossible d'écrire la sauvegarde."
	file.store_string(JSON.stringify(state))
	file.close()  # then it takes the place of the old one at once: a phone may stop the game at any moment
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) != OK:
		return "Installation de la sauvegarde impossible."
	return ""
