extends RefCounted
# The Brigade's interest in the players: stars, from 0 to 5. The host decides everything here; units.gd moves the vans and
# the agents. One loses it by staying out of sight, in another car, freshly repainted, or in a hiding place.

const Roads := preload("res://scripts/histoire/roads.gd")
# By voice (units.gd): what the first one out of a van shouts.
const SHOUTS := {"agent": ["Brigade ! Personne ne bouge ! Sauf nous !", "Halte ! ... S'il vous plaît !"], "agente": ["Brigade Anti-Robots ! Les mains où je les vois !", "On vous a vu ! On a même pris une photo !"],
	"fusible_m": ["C'est pour la dette. Rien de personnel."], "fusible_f": ["On vient pour l'argent. Gardez la monnaie. ... Non. Donnez la monnaie."]}
const LOSES := [0.0, 14.0, 20.0, 28.0, 36.0, 48.0]  # seconds out of sight for one star less

var story: Node
var stars := 0
var after := 0  # the player they are after
var sight := 0.0  # seconds since they last saw them
var seen := false
var gang := false  # it is not the Brigade: the Fusibles, in black vans
var lost := 0  # how many stars were shaken off since `begin`
var _send := 0.0
var _hold := 0.0  # seconds the player's car has been blocked
var _look := 0.0
var _control := 0
var _rest := 0.0


func setup(of: Node) -> void:
	story = of


# More stars, up to 5. who: the player they are after.
func add(n: int, who: int, by_gang := false) -> void:
	if n <= 0 or not by_gang and not story.model.has_brigade() and not story.quest.wants_brigade():
		return
	if stars == 0:
		sight = 0.0
		_send = 1.2
		_hold = 0.0
		gang = by_gang
		after = who
		story.tell("chase", [who, by_gang])
	stars = mini(5, stars + n)
	if who != 0:
		after = who


func clear() -> void:
	stars = 0
	seen = false
	story.units.call_all_off("bar")
	story.units.call_all_off("gang")
	story.units.clear("agent")


func hunting() -> bool:
	return stars > 0


func tick(delta: float) -> void:
	_rest = maxf(0.0, _rest - delta)
	if stars == 0 or story.scene_on():
		return
	var p: Vector3 = story.peer_pos(after)
	if p == Vector3.INF or story.is_out(after):
		var other := 0
		for id: int in story.peers:
			if id != after and story.peer_pos(id) != Vector3.INF and not story.is_out(id):
				other = id
		if other == 0:
			return
		after = other
		p = story.peer_pos(after)
	var units: Node = story.units
	var foot: bool = story.car_of(after) == null
	_look -= delta
	if _look <= 0.0:
		_look = 0.3
		seen = false
		for v: Dictionary in units.vans:
			if v.on and v.role != "rival" and v.car.global_position.distance_to(p) < 48.0 and story.free_line(v.car.global_position + Vector3.UP * 1.6, p + Vector3.UP * 1.2):
				seen = true
		for o: Dictionary in units.ones:
			if o.role == "agent" and o.stun <= 0.0 and o.at.distance_to(p) < 30.0 and story.free_line(o.at + Vector3.UP * 1.6, p + Vector3.UP * 1.2):
				seen = true
		if story.land_of(p) != "ville" or story.hidden(after):
			seen = false
	sight = 0.0 if seen else sight + delta * (1.6 if story.hidden(after) else 1.0)
	if sight > LOSES[stars]:
		sight = LOSES[stars] * 0.35
		stars -= 1
		lost += 1
		if stars == 0:
			clear()
			story.count("escaped", 1, after)
			story.tell("escaped", [after])
			return
	# the vans: one for a star or two, up to three
	_send -= delta
	var out: int = units.vans.filter(func(v: Dictionary) -> bool: return v.on and v.role != "rival").size()
	if _send <= 0.0 and out < clampi((stars + 1) / 2 + (1 if stars >= 4 else 0), 1, 3) and story.land_of(p) == "ville":
		_send = 5.0
		var from := _entrance(p)
		if from != Vector2.INF:
			units.send("gang" if gang else "bar", from, after, [], 13.5 + 1.5 * stars)
	var near := INF
	for k in units.vans.size():
		var v: Dictionary = units.vans[k]
		if not v.on or v.role == "rival":
			continue
		v.after = after
		var gap: float = v.car.global_position.distance_to(p)
		if gap > 170.0:
			units.call_off(k)
			continue
		near = minf(near, gap)
		if foot and gap < 13.0 and not v.out and v.speed < 6.0 and units.count("agent") < 1 + stars:
			v.out = true
			for side: float in [-1.6, 1.6]:
				var at: Vector3 = v.car.global_transform * Vector3(side, 0, 0.4)
				var o: Dictionary = units.add("agent", at, 0.0, "fusible-%d" % (1 + k) if gang else "")
				o.after = after
				if side > 0.0:
					story.doings.after(0.6, func() -> String: return units.says(o, SHOUTS, randi()))  # they are there on every machine by then
	for o: Dictionary in units.ones.duplicate():
		if o.role == "agent":
			o.after = after
			if not foot and o.at.distance_to(p) > 25.0 or o.at.distance_to(p) > 70.0:
				units.remove(o)
	if foot:
		_hold = 0.0
		for v: Dictionary in units.vans:
			v.out = v.out and units.count("agent") > 0
	else:
		_hold = _hold + delta if near < 9.0 and story.peer_speed(after) < 2.0 else maxf(0.0, _hold - delta * 2.0)
		if _hold > 2.4:
			_hold = 0.0
			caught(after)


# Somewhere on the road, out of sight, sixty metres away.
func _entrance(p: Vector3) -> Vector2:
	var here := Roads.flat(p)
	var best := Vector2.INF
	var least := INF
	for j: Vector2i in Roads.junctions():
		var at := Roads.at(j)
		var d := at.distance_to(here)
		if d < 42.0 or d > 140.0:
			continue
		var cost := absf(d - 62.0) + (60.0 if story.sees(Vector3(at.x, 1.0, at.y)) else 0.0) + randf() * 14.0
		if cost < least:
			least = cost
			best = at
	return best


# They have someone: three questions, or the gang takes what it came for.
func caught(who: int) -> void:
	if _rest > 0.0 or stars == 0:
		return
	_rest = 6.0
	if gang:
		var sum: int = mini(story.model.state.money, 60)
		story.model.state.money -= sum
		clear()
		story.fall(who, "Les Fusibles t'ont fait les poches, puis les lacets.")
		story.quest.trouble("caught")
		return
	_control += 1
	story.play_scene("control:%d" % (story.day() * 3 + _control), "", who)


# After the questions: one mistake is forgiven.
func answered(faults: int, who: int) -> void:
	var before := stars
	clear()
	if faults <= 1:
		story.model.deed("caught")
		story.tell("toast", ["La Brigade te laisse repartir. Elle prend des notes, mais elle te laisse repartir.", ""])
		lost += before
		return
	var fine: int = mini(story.model.state.money, story.model.FINE * maxi(1, before))
	story.model.state.money -= fine
	story.fined(who, fine)
	story.quest.trouble("caught")
