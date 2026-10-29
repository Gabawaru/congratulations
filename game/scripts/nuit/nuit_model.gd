extends RefCounted
# "Nuit Blanche" rules and progression, without nodes (tested in tests/test_nuit_model.gd).
# The girls are rescued from the basements at night; their trust unlocks their scenes, which play
# only in the private rooms (firm limits: adults only, she invites, never on a public floor).
# Save: {version, tokens, deepest, girls: {key: {trust, outfit}}, seen: [scene ids]}.

const VERSION := 1
const MAX_TRUST := 100
const RESCUE_TRUST := 10
const RESCUE_AGAIN_TRUST := 15
const NIGHT_TRUST := 4
const GIFT_COST := 5
const GIFT_TRUST := 8
const FIRST_SCENE_TRUST := 20
const TRIO_TRUST := 90
const BONUS_GIRLS := 5  # Fredina's scene: once this many girls are rescued

# Hub model (the FAPNAF one has outfits and dances), lost-girl model per basement, and lines.
const GIRLS := {
	"bonfie": {"name": "Bonfie", "hub": "bonfie", "ufn": "bonfie_ufn", "fapnaf": "bonfie",
		"lines": ["Tu veux un café ? C'est la maison qui offre... enfin, toi.", "J'ai gardé une part de pizza pour toi.", "Tu reviens entier cette fois, promis ?"],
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

# Basements, shallowest first. hunters/speed: count and chase speed; value: jetons per token.
const FLOORS := [
	{"name": "-1  Pizzeria", "map": "map_ufn_pizzeria", "pool": "ufn", "hunters": 2, "speed": 4.6, "tokens": 8, "value": 1, "batteries": 2, "dark": 0.10},
	{"name": "-2  Backroom", "map": "map_fapnaf_backroom", "pool": "fapnaf", "hunters": 3, "speed": 5.0, "tokens": 10, "value": 2, "batteries": 3, "dark": 0.07},
	{"name": "-3  Pizzeria cauchemar", "map": "map_ufn_pizzeria", "pool": "ufn", "hunters": 4, "speed": 5.4, "tokens": 10, "value": 3, "batteries": 2, "dark": 0.04},
	{"name": "-4  Backroom cauchemar", "map": "map_fapnaf_backroom", "pool": "fapnaf", "hunters": 6, "speed": 5.8, "tokens": 12, "value": 4, "batteries": 3, "dark": 0.03},
]
const HUNTERS := ["endo", "dr_livesey", "padoru"]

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
	return {"version": VERSION, "tokens": 0, "deepest": 0, "girls": girls, "seen": []}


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


# Girls that can still be found in a basement of this pool ("ufn" / "fapnaf"); once everyone of
# the pool is home, an already rescued one is lost again (worth RESCUE_AGAIN_TRUST).
func lost_girl(pool: String, rng: RandomNumberGenerator) -> String:
	var candidates: Array = GIRLS.keys().filter(func(k): return GIRLS[k][pool] != "")
	var missing := candidates.filter(func(k): return not is_rescued(k))
	var from: Array = missing if not missing.is_empty() else candidates
	return from[rng.randi_range(0, from.size() - 1)]


# A night ends. success: the girl reached the elevator. Returns the message for the players.
func end_night(floor_index: int, girl: String, tokens_found: int, success: bool, fled: bool) -> String:
	var floor: Dictionary = FLOORS[floor_index]
	if not success and not fled:
		return "Tout le monde est à terre. Les jetons de la nuit sont perdus."
	var earned: int = tokens_found * floor.value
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
		state.girls[girl] = {"trust": RESCUE_TRUST, "outfit": ""}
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
	if is_rescued(key):
		state.girls[key].outfit = label


func mark_seen(id: String) -> void:
	if is_unlocked(id) and not id in state.seen:
		state.seen.append(id)


# --- save ---

static func validate(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != VERSION:
		return false
	if not _int_in(data.get("tokens"), 0, 1000000000) or not _int_in(data.get("deepest"), 0, FLOORS.size() - 1):
		return false
	if not data.get("girls") is Dictionary or not data.get("seen") is Array:
		return false
	for key in data.girls:
		var g: Variant = data.girls[key]
		if not GIRLS.has(key) or not g is Dictionary or not _int_in(g.get("trust"), 0, MAX_TRUST) \
				or not g.get("outfit") is String:
			return false
	return data.seen.all(func(s): return s is String)


static func _int_in(value: Variant, low: int, high: int) -> bool:
	return (value is int or (value is float and is_finite(value) and fmod(value, 1.0) == 0.0)) \
		and value >= low and value <= high


# JSON numbers come back as floats: normalised to ints.
static func normalise(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	out.tokens = int(out.tokens)
	out.deepest = int(out.deepest)
	for key in out.girls:
		out.girls[key].trust = int(out.girls[key].trust)
	return out


# Returns "" or an error; a missing file is a new game, a broken one is kept and not overwritten.
func load_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		state = fresh()
		return ""
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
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
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) != OK:
		return "Installation de la sauvegarde impossible."
	return ""
