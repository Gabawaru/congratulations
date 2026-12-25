extends RefCounted
# What the rescued girls do in the Salon: one serves behind the bar, the others have a drink, play cards, dance,
# talk together, stroll. They stop for whoever comes close, and turn to the elevator when the players are back.
# Runs on the host only (no nodes here, tested in tests/test_nuit_salon.gd): nuit.gd shows it and sends it.

const WALK := 1.2  # m/s
const NEAR := 2.3  # metres: she stops for a player this close
const OVER_THE_BAR := 3.3  # the same for the one behind the counter
const FORGET := 5.0  # metres: greeted again once the player has been this far
const WELCOME := 4.5  # seconds they look at the players who come back...
const IN_VIEW := 16.0  # ...when they are not further from the elevator than this
const HEARD := 9.0  # metres: she only speaks with a player this near to hear it
const FLOOR := 1.01
const ROOM := 1.0  # metres between where a stroll ends and anybody else, or any place where there is something to do

# Where there is something to do. at: where to stand (x, z); to: what to look at; do: what goes on there (see DO);
# with: the place of the one she talks or dances with; behind: reached only when the Salon opens.
const PLACES := {
	"bar1": {"at": Vector2(-57.5, 34.3), "to": Vector2(-60, 34.3), "do": "bar"},
	"bar2": {"at": Vector2(-57.5, 36.3), "to": Vector2(-60, 36.3), "do": "bar"},
	"bar3": {"at": Vector2(-57.5, 38.3), "to": Vector2(-60, 38.3), "do": "bar"},
	"bar4": {"at": Vector2(-60.7, 30.3), "to": Vector2(-60.7, 33), "do": "bar"},
	"bar5": {"at": Vector2(-61.2, 41.9), "to": Vector2(-61.2, 39), "do": "bar"},
	"cards1": {"at": Vector2(-54.9, 22.4), "to": Vector2(-56.3, 22.7), "do": "cards"},
	"cards2": {"at": Vector2(-61.8, 19.2), "to": Vector2(-60.5, 20.3), "do": "cards"},
	"cards3": {"at": Vector2(-59.7, 24.8), "to": Vector2(-61.3, 24.5), "do": "cards"},
	"floor1": {"at": Vector2(-61.4, 28.6), "to": Vector2(-59.9, 29.0), "do": "dance", "with": "floor2"},
	"floor2": {"at": Vector2(-59.7, 29.1), "to": Vector2(-61.4, 28.6), "do": "dance", "with": "floor1"},
	"floor3": {"at": Vector2(-57.8, 28.9), "to": Vector2(-59.7, 29.1), "do": "dance"},
	"talk1": {"at": Vector2(-55.6, 26.6), "to": Vector2(-54.9, 25.3), "do": "talk", "with": "talk2"},
	"talk2": {"at": Vector2(-54.9, 25.2), "to": Vector2(-55.6, 26.6), "do": "talk", "with": "talk1"},
	"talk3": {"at": Vector2(-60.0, 42.9), "to": Vector2(-58.5, 43.1), "do": "talk", "with": "talk4"},
	"talk4": {"at": Vector2(-58.5, 43.1), "to": Vector2(-60.0, 42.9), "do": "talk", "with": "talk3"},
	"look1": {"at": Vector2(-62.4, 22.2), "to": Vector2(-64.6, 22.2), "do": "look"},
	"look2": {"at": Vector2(-51.4, 18.2), "to": Vector2(-49.7, 18.4), "do": "look"},
	"serve1": {"at": Vector2(-59.9, 34.2), "to": Vector2(-57, 34.2), "do": "serve", "behind": true},
	"serve2": {"at": Vector2(-59.9, 36.4), "to": Vector2(-57, 36.4), "do": "serve", "behind": true},
	"serve3": {"at": Vector2(-59.9, 38.4), "to": Vector2(-57, 38.4), "do": "serve", "behind": true},
	"serve4": {"at": Vector2(-62.4, 36.2), "to": Vector2(-65, 36.2), "do": "bottles", "behind": true},
	"serve5": {"at": Vector2(-61.0, 32.8), "to": Vector2(-61.0, 30), "do": "serve", "behind": true},
}

# poses: what she does there, more or less often; stay: seconds; lines: what she may say.
const DO := {
	"bar": {"poses": ["idle", "idle", "idle", "clap", "wave"], "stay": [16.0, 34.0],
		"lines": ["Un milk-shake, et que ça mousse !", "Je tiens mieux l'huile que toi.", "La même chose que d'habitude.", "Mets ça sur l'ardoise du patron."]},
	"serve": {"poses": ["idle", "idle", "wave", "clap"], "stay": [9.0, 18.0],
		"lines": ["Qu'est-ce que je te sers ?", "Huile de friture ou limonade ?", "Le pourboire, c'est en jetons.", "On ferme quand ma batterie est vide."]},
	"bottles": {"poses": ["idle"], "stay": [4.0, 7.0], "lines": ["Voyons... la bouteille du fond.", "Qui a encore bu le lave-glace ?"]},
	"cards": {"poses": ["idle", "idle", "idle", "clap"], "stay": [16.0, 32.0],
		"lines": ["Je suis.", "Mauvaise main. Je prends l'autre.", "Tapis ! Enfin, moquette.", "Je ne bluffe jamais. C'est pas dans mon code."]},
	"dance": {"poses": ["dance"], "stay": [20.0, 40.0],
		"lines": ["J'adore ce morceau !", "Trente ans de scène, ça se voit pas.", "Attention, genou qui grince !"]},
	"talk": {"poses": ["idle", "idle", "clap", "wave"], "stay": [18.0, 30.0], "lines": []},
	"look": {"poses": ["idle"], "stay": [8.0, 14.0], "lines": ["C'est moi, ou cette carte me fixe ?", "Ils ont refait la déco ?", "Ce rideau cache toujours quelqu'un."]},
	"stroll": {"poses": ["idle"], "stay": [2.0, 5.0], "lines": ["Je fais mes dix mille pas.", "Où est-ce que j'ai posé mon jeton ?"]},
}
const TALKS := [
	["T'as pris combien, en bas ?", "Trois tournevis et un coup de jus."],
	["Un client m'a demandé mon âge.", "T'as dit quoi ? « 1987 » ?"],
	["J'ai rêvé de moutons.", "Électriques, j'espère."],
	["Je me mets à jour ce soir.", "Redémarre pas en plein service."],
	["Tu prends quoi ?", "Un grand verre d'huile, sans glace."],
	["Il dit que j'ai un rire mécanique.", "C'est un compliment, non ?"],
	["J'ai perdu une vis.", "Rassure-moi, pas une importante ?"],
	["On me trouve trop humaine.", "Moi, on cherche encore mon bouton off."],
]
const BACK := {
	"won": {"pose": "clap", "lines": ["Bravo ! Tu l'as ramenée !", "J'en étais sûre !", "Tournée générale !"]},
	"lost": {"pose": "sad", "lines": ["Tu respires encore ? Ouf.", "Tu nous as fait peur.", "Assieds-toi, je t'apporte un verre."]},
	"fled": {"pose": "wave", "lines": ["La prochaine fois, tu l'auras.", "Reviens en un seul morceau, c'est tout ce qu'on demande."]},
	"": {"pose": "wave", "lines": ["Te voilà !", "On t'attendait !", "Ta place est au chaud."]},
}

var girls := {}  # key -> {pos, yaw, role, path, place, left, pose, heed, met, heads, ...}, see _add
var said: Array = []  # [key, line] since the last look: emptied by whoever shows them

var _map: Node3D
var _grid: RefCounted
var _rng: RandomNumberGenerator
var _open: PackedVector3Array  # floor with room all around, away from the doors and from the PLACES
var _turn := 0  # who serves tonight
var _hush := 3.0


# The Salon opens: everyone is somewhere, busy. how: the way the last night ended; back: who has just been brought
# back: she arrives with the players and walks in.
func open(map: Node3D, keys: Array, rng: RandomNumberGenerator, how := "", back := "") -> void:
	_map = map
	_grid = map.grid
	_rng = rng
	girls.clear()
	said.clear()
	_open = PackedVector3Array()
	for id in map.hall():
		var at: Vector3 = _grid.points[id]
		if _grid.openness(id) == 8 and range(map.doors.size()).all(func(i): return _flat(map.door_at(i), at) > 1.8) and _flat(map.start, at) > 2.0 \
				and PLACES.values().all(func(p): return p.at.distance_to(Vector2(at.x, at.z)) > ROOM):
			_open.append(at)
	var there: Array = keys.filter(func(k): return k != back)
	_turn += 1
	for i in there.size():
		add(there[i], there.size() > 1 and i == _turn % there.size())
	for key: String in girls:
		_welcome(girls[key], how)
	if back in keys:
		add(back)
		var g: Dictionary = girls[back]
		g.pos = _grid.nearest(map.start + Vector3(-1.3, 0, -2.4))
		g.yaw = atan2(map.start.x - g.pos.x, map.start.z - g.pos.z)
		g.path = []
		g.place = ""
		g.left = WELCOME
		g.poses = ["wave", "clap"]
		g.role = "wave"
		g.pose = 2.0
		said.append([back, "Merci de m'avoir sortie de là !"])
	elif not girls.is_empty():
		said.append([_nearest(map.start), BACK[how].lines[_rng.randi_range(0, BACK[how].lines.size() - 1)]])
	_hush = WELCOME + 4.0


# One more girl in the Salon, already busy somewhere. serves: behind the bar, until the Salon closes.
func add(key: String, serves := false) -> void:
	girls[key] = {"pos": _map.start, "yaw": 0.0, "role": "idle", "path": [], "place": "", "what": "stroll", "left": 0.0, "pose": 0.0,
		"poses": ["idle"], "heed": 0.0, "met": false, "serves": serves, "goal": Vector3.ZERO, "face": 0.0}
	_choose(key)
	_settle(girls[key])
	girls[key].left *= _rng.randf_range(0.3, 1.0)


func remove(key: String) -> void:
	girls.erase(key)


# `delta` seconds of their life. players: where each one stands; talks: key -> where the player whose panel is open on
# her stands.
func step(delta: float, players: Array, talks := {}) -> void:
	for key: String in girls:
		var g: Dictionary = girls[key]
		if _heeds(key, g, delta, players, talks):
			continue
		if not g.path.is_empty():
			_walk(g, delta)
			if g.path.is_empty():
				_settle(g)
			continue
		g.left -= delta
		g.pose -= delta
		if g.left <= 0.0:
			_choose(key)
		elif g.pose <= 0.0:
			g.pose = _rng.randf_range(4.0, 8.0)
			g.role = g.poses[_rng.randi_range(0, g.poses.size() - 1)]
	_hush -= delta
	if _hush <= 0.0:
		_hush = _rng.randf_range(6.0, 12.0)
		_speak(players)


# She dances where she stands, asked by a player.
func dance(key: String) -> void:
	if girls.has(key):
		girls[key].merge({"role": "dance", "asked": 9.0, "path": []}, true)


# True while a player keeps her from what she was doing.
func _heeds(key: String, g: Dictionary, delta: float, players: Array, talks: Dictionary) -> bool:
	var asked: float = g.get("asked", 0.0)
	var near := Vector3.INF
	for p: Vector3 in players:
		if _flat(p, g.pos) < _flat(near, g.pos) and absf(p.y - g.pos.y) < 2.0:
			near = p
	var reach := OVER_THE_BAR if g.serves else NEAR
	if talks.has(key):
		near = talks[key]
		reach = 6.0
	var d := _flat(near, g.pos) if near != Vector3.INF else INF
	if d > FORGET:
		g.met = false
	if asked > 0.0:
		g.asked = asked - delta
		if d < FORGET:
			g.yaw = atan2(near.x - g.pos.x, near.z - g.pos.z)
		if g.asked <= 0.0:
			g.role = "idle"
		return true
	if d < reach:
		g.heed = 1.0
		g.yaw = atan2(near.x - g.pos.x, near.z - g.pos.z)
		if not g.met:
			g.met = true
			g.role = "wave"
			g.hail = 2.2
		elif g.get("hail", 0.0) > 0.0:
			g.hail -= delta
		else:
			g.role = "idle"
		return true
	if g.heed > 0.0:  # they have gone: she goes back to what she was doing
		g.heed -= delta
		if not g.get("hailing", false):
			g.role = "idle"
		if g.heed <= 0.0:
			g.hailing = false
			if g.path.is_empty():
				_settle(g, false)
		return true
	return false


# What she does next: something else than now, where nobody is. One in two joins a girl who is alone where
# there is room for two.
func _choose(key: String) -> void:
	var g: Dictionary = girls[key]
	var taken: Array = girls.values().map(func(o): return o.place)
	var free: Array = PLACES.keys().filter(func(p): return not p in taken and PLACES[p].get("behind", false) == g.serves and PLACES[p].do != g.what)
	if g.serves:
		free = PLACES.keys().filter(func(p): return not p in taken and PLACES[p].get("behind", false))
	var joined: Array = free.filter(func(p): return PLACES[p].has("with") and PLACES[p].with in taken)
	var place := ""
	if not joined.is_empty() and _rng.randf() < 0.6:
		place = joined[_rng.randi_range(0, joined.size() - 1)]
	elif g.serves or _rng.randf() < 0.85:
		var alone: Array = free.filter(func(p): return PLACES[p].do != "talk")  # nobody talks alone
		if not alone.is_empty():
			place = alone[_rng.randi_range(0, alone.size() - 1)]
	g.place = place
	if place == "":
		g.what = "stroll"
		g.goal = _somewhere(g)
		g.face = _rng.randf() * TAU
	else:
		var spot: Dictionary = PLACES[place]
		g.what = spot.do
		g.goal = Vector3(spot.at.x, FLOOR, spot.at.y)
		g.face = atan2(spot.to.x - spot.at.x, spot.to.y - spot.at.y)
		if spot.do == "talk" and spot.with in taken:  # the other one has just been joined: she stays as long
			for other: Dictionary in girls.values():
				if other.place == spot.with:
					other.left = maxf(other.left, 20.0)
	g.role = "idle"
	g.path = [g.goal] if g.serves else _grid.path(g.pos, g.goal) + [g.goal]
	if not g.serves and g.path.size() > 1 and g.pos.distance_to(g.path[1]) < g.path[0].distance_to(g.path[1]) + 0.05:
		g.path.remove_at(0)


# Where a stroll ends: on open floor, with nobody there or on her way there.
func _somewhere(g: Dictionary) -> Vector3:
	var others: Array = girls.values().filter(func(o): return not is_same(o, g))
	var at: Vector3 = _map.start
	for i in 20:
		if not _open.is_empty():
			at = _open[_rng.randi_range(0, _open.size() - 1)]
		if others.all(func(o): return _flat(o.goal, at) > ROOM and _flat(o.pos, at) > ROOM):
			break
	return at


# At her place.
func _settle(g: Dictionary, anew := true) -> void:
	g.pos = g.goal if anew else g.pos
	g.path = []
	g.yaw = g.face
	var what: Dictionary = DO[g.what]
	g.poses = what.poses
	g.role = what.poses[0]
	g.pose = _rng.randf_range(3.0, 6.0)
	if anew:
		g.left = _rng.randf_range(what.stay[0], what.stay[1])


func _welcome(g: Dictionary, how: String) -> void:
	if g.serves or _flat(g.pos, _map.start) < IN_VIEW:
		g.heed = WELCOME
		g.yaw = atan2(_map.start.x - g.pos.x, _map.start.z - g.pos.z)
		g.role = BACK[how].pose
		g.hailing = true


func _walk(g: Dictionary, delta: float) -> void:
	var pace := WALK
	for other: Dictionary in girls.values():
		if not is_same(other, g) and _flat(other.pos, g.pos) < 0.9:
			var to: Vector3 = other.pos - g.pos
			if to.dot(g.path[0] - g.pos) > 0.0 and not other.path.is_empty() and other.place < g.place:
				pace = 0.25  # after you
	var step := pace * delta
	while step > 0.0 and not g.path.is_empty():
		var to: Vector3 = g.path[0] - g.pos
		if Vector2(to.x, to.z).length() > 0.02:
			g.yaw = atan2(to.x, to.z)
		if to.length() <= step:
			g.pos = g.path[0]
			step -= to.length()
			g.path.remove_at(0)
		else:
			g.pos += to.normalized() * step
			step = 0.0


# Now and then someone says something, if there is a player to hear it.
func _speak(players: Array) -> void:
	var heard: Array = girls.keys().filter(func(k): return girls[k].path.is_empty() and girls[k].heed <= 0.0 \
		and players.any(func(p): return p.distance_to(girls[k].pos) < HEARD))
	if heard.is_empty():
		return
	var key: String = heard[_rng.randi_range(0, heard.size() - 1)]
	var g: Dictionary = girls[key]
	if g.what == "talk":
		for other: String in girls:
			if girls[other].place == PLACES[g.place].with and girls[other].path.is_empty():
				var talk: Array = TALKS[_rng.randi_range(0, TALKS.size() - 1)]
				said.append([key, talk[0]])
				said.append([other, talk[1]])
				return
		return
	var lines: Array = DO[g.what].lines
	said.append([key, lines[_rng.randi_range(0, lines.size() - 1)]])


func _nearest(p: Vector3) -> String:
	var best := ""
	for key: String in girls:
		if best == "" or _flat(girls[key].pos, p) < _flat(girls[best].pos, p):
			best = key
	return best


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
