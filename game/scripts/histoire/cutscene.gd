extends Node3D
# Plays a scene on this machine: everyone in place, the camera, the words, the answers. The host says when it
# begins, when the next line comes and what was answered, so that all players see the same thing together. The
# questions one has to answer right (BLUFFS, the Brigade's) are scenes too, made on the spot.

const Folk := preload("res://scripts/histoire/folk.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Scenes := preload("res://scripts/histoire/scenes.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Voices := preload("res://scripts/histoire/voices.gd")
const Sound := preload("res://scripts/sound.gd")
const FilmCamera := preload("res://scripts/nuit/film_camera.gd")
const Car := preload("res://scripts/histoire/car.gd")
const Cast := preload("res://scripts/nuit/cast.gd")
const TOO_NEAR := 2.3  # metres from the lens
const AMONG := 1.9  # metres from someone of the scene
const LOW := 9.0  # degrees below the middle of the picture where the heads of those who look at a view stay

signal line_shown(k: int)

var story: Node
var id := ""  # of the scene under way, "" when there is none
var at := -1  # its line
var lines: Array = []  # {who, text, opts} or {ask: [[answer, who, reply, good], ...], retry}
var scene := {}
var camera := FilmCamera.new()
var faults := 0  # wrong answers so far
var answered := -1  # the answer given to the line `at`
var left := 0.0  # host: before the next line comes by itself
var pressed := {}  # host: who has read the line
var skips := {}  # host: who wants to skip the scene
var hold := false  # host: answers are awaited
var _partner := ""
var _part := {}  # everyone who is in the scene: nobody else stands among them
var _shown: Array = []  # whom the picture is of: "me" for the player of this machine
var _wide := false
var _aimed := Vector3.INF  # where the head was that the picture is of
var _fresh := 0  # frames since the scene began: those it puts on stage take their pose
var _things := {}  # thing -> its node, for as long as the scene lasts


func _init() -> void:
	camera.name = "CutsceneCamera"
	camera.walls |= Car.LAYER
	add_child(camera)


func playing() -> bool:
	return id != ""


# A scene of the story, or one that the contract under way brings with it.
func scene_of(what: String, partner := "") -> Dictionary:
	if what.begins_with("date:"):
		return outing(what.trim_prefix("date:"), partner, partner in story.model.state.human, story.day())
	if what == "mariage":
		return wedding(partner)
	return Scenes.ALL[what] if Scenes.ALL.has(what) else story.model.mission().get("scenes", {}).get(what, {})


# Two of them out somewhere (Folk.DATES): two things that happen, and what she says of it.
static func outing(where: String, who: String, human: bool, day: int) -> Dictionary:
	var d: Dictionary = Folk.DATES.get(where, {})
	if d.is_empty() or not Folk.GOODBYE.has(who):
		return {}
	var words: Array = d.robot if Folk.person(who).get("robot", false) and not human else d.human
	return {"at": d.spot, "me": d.spot, "cast": {who: [d.with, d.move]}, "lines": [["voix", words[0], {"who": who, "cam": "two"}], ["voix", words[1], {"who": who, "cam": "wide"}], [who, Folk.GOODBYE[who][day % 2], {"cam": "close"}]]}


# Everyone she and the player know is on the pier.
static func wedding(partner: String) -> Dictionary:
	var out: Dictionary = Scenes.ALL.mariage.duplicate()
	out.cast = {partner: ["wedding_she", "idle"], "maud": ["wedding_maud", "idle"]}
	var k := 1
	for who: String in ["nadia"] + Folk.GIRLS + ["ines", "lea"]:
		if who != partner:
			out.cast[who] = ["wedding_%d" % k, "idle"]
			k += 1
	return out


# The lines of a scene, ready to be shown: the words that depend on who it is about are filled in.
static func script_of(what: String, partner := "", s := {}) -> Array:
	var out := []
	if what.begins_with("bluff:"):
		for q: Array in Missions.BLUFFS[what.trim_prefix("bluff:")]:
			out.append({"who": q[0], "text": q[1], "opts": {}})
			out.append({"ask": _shuffled([[q[2][0], q[0], q[2][1], true], [q[3][0], q[0], q[3][1], false], [q[4][0], q[0], q[4][1], false]], q[1]), "retry": true})
		return out
	if what.begins_with("control:"):
		var seed_of := int(what.trim_prefix("control:"))
		var who := "agente" if seed_of % 2 == 0 else "agent"
		out.append({"who": who, "text": "Brigade Anti-Robots. Contrôle de routine. Trois questions, et tout le monde rentre chez soi.", "opts": {}})
		for k in 3:
			var q: Array = Folk.CONTROL[(seed_of * 5 + k * 3) % Folk.CONTROL.size()]
			out.append({"who": who, "text": q[0], "opts": {}})
			out.append({"ask": _shuffled([[q[1], who, ["Ah. D'accord.", "Ça se tient.", "Mouais. Je note."][k], true], [q[2], who, "Pardon ?", false], [q[3], who, "Hmm. Je note ça aussi.", false]], q[0])})
		return out
	for l: Array in (s if not s.is_empty() else Scenes.ALL.get(what, {}) as Dictionary).get("lines", []):
		if l[0] == "?":
			var asks := []
			for a: Array in l[1]:
				var who: String = partner if a[1] == "%" else a[1]
				asks.append([a[0], who, _own(a[2], who), true])
			out.append({"ask": asks})
		elif l[0] == "%":
			out.append({"who": partner, "text": _own(l[1], partner), "opts": l[2] if l.size() > 2 else {}})
		else:
			out.append({"who": l[0], "text": l[1], "opts": l[2] if l.size() > 2 else {}})
	return out


static func _own(text: String, who: String) -> String:
	return Scenes.RING.get(who, "Oui.") if text == "RING" else Scenes.VOW.get(who, "Oui.") if text == "VOW" else text


# The same order on every machine, not always the good one first.
static func _shuffled(answers: Array, about: String) -> Array:
	var first := about.hash() % answers.size()
	return answers.slice(first) + answers.slice(0, first)


# Everyone at their place, first line. what: a scene, "bluff:…" or "control:…".
func begin(what: String, partner := "") -> void:
	id = what
	_partner = partner
	scene = scene_of(what, partner)
	lines = script_of(what, partner, scene)
	at = -1
	faults = 0
	answered = -1
	pressed.clear()
	skips.clear()
	hold = false
	left = 0.0
	_fresh = 0
	_part.clear()
	for l: Dictionary in lines:
		for who: String in ([l.who] if l.has("who") else l.ask.map(func(a: Array) -> String: return a[1])):
			_part[who] = true
	for who: String in scene.get("cast", {}):
		var c: Array = scene.cast[who]
		_part[who] = true
		story.friends.stage(who, c[0], c[1])
	for t: Array in scene.get("things", []):  # [thing, spot]
		_put_thing(t[0], t[1])
	var bodies: Array = []  # what they are about to become, read from the disk meanwhile
	for l: Dictionary in lines:
		bodies.append_array(l.get("opts", {}).get("become", []).map(func(who: String) -> String: return who + "-humaine"))
	for path: String in Cast.missing(bodies):
		ResourceLoader.load_threaded_request(path)
	if what.begins_with("control:"):  # whoever of the Brigade stands there asks the questions
		_stage_brigade(lines[0].who)
	elif scene.get("at", "") == "" and partner != "":  # a ring: wherever they are, the two of them
		_stage_brigade(partner)
	for who: String in scene.get("wear", {}):
		story.friends.wear_for_now(who, scene.wear[who])
	camera.side = 1.0
	camera.fov = 48.0
	camera.far = 900.0
	camera.make_current()


# Someone in front of the player it is about: one of the Brigade for the questions, or the one who is given a ring.
func _stage_brigade(who: String) -> void:
	var yaw: float = story.peer_yaw(story.scene_for())
	var at: Vector3 = story.peer_pos(story.scene_for()) + Vector3(0, 0, 1.7).rotated(Vector3.UP, yaw)
	if not story.free_line(at + Vector3.UP, story.peer_pos(story.scene_for()) + Vector3.UP):
		at = story.peer_pos(story.scene_for()) + Vector3(0, 0, 0.9).rotated(Vector3.UP, yaw)
	Places.put("control", at, yaw + PI)
	story.friends.stage(who, "control", "talk")


# Line k, told by the host.
func show_line(k: int) -> void:
	if not playing() or k >= lines.size():
		return
	at = k
	answered = -1
	pressed.clear()
	var l: Dictionary = lines[k]
	hold = l.has("ask")
	for j in k + 1:  # those of the lines before too: this player may have come late
		for who: String in lines[j].get("opts", {}).get("become", []):
			if not story.friends.is_human(who):
				story.friends.become_human(who)
				if j == k:
					story.ui.flash()
	if hold:
		story.ui.show_choices(l.ask.map(func(a: Array) -> String: return a[0]), func(n: int): story.ask("choice", [at, n]))
		_frame({"cam": "me"}, "")
	else:
		story.ui.hide_choices()
		var later: bool = l.opts.has("hour") and story.is_host() and story.model.until(l.opts.hour) < 60.0 * l.opts.get("within", 24.0)
		if later:
			story.pass_time(story.model.until(l.opts.hour), "")
		_speak(l.who, l.text, l.opts)
		if later:
			left += 1.4  # the picture comes out of the black first
	line_shown.emit(k)


# What someone answered.
func show_answer(k: int, n: int, by: String) -> void:
	if not playing() or k != at or not lines[k].has("ask") or n < 0 or n >= lines[k].ask.size():
		return
	var a: Array = lines[k].ask[n]
	answered = n
	hold = false
	pressed.clear()
	if not a[3]:
		faults += 1
	story.ui.hide_choices()
	_speak(a[1], a[2], {"said": ("%s : « %s »" % [by, a[0]]) if by != "" else a[0]})


func _speak(who: String, text: String, opts: Dictionary) -> void:
	for one: String in opts.get("stage", {}):
		story.friends.stage(one, opts.stage[one][0], opts.stage[one][1])
	if not opts.get("still", false):
		_meet(who)
	var p := Folk.person(who)
	story.ui.show_line(p.name, p.color, text, opts.get("said", ""))
	var long := Voices.say(who, text)
	left = maxf(1.7 + text.length() * 0.058, long + 0.7)
	if opts.has("fx"):
		Sound.play("siren" if opts.fx == "siren_far" else opts.fx, -20.0 if opts.fx == "siren_far" else -6.0)
	if opts.has("all"):
		story.friends.all_play(opts.all)
		story.pose_players(opts.all)
	story.friends.speaks(who, opts.get("do", "talk"), maxf(text.length() * 0.05 + 0.6, long))
	_frame(opts, who)


# The scene is over, or was stopped.
func end() -> void:
	id = ""
	at = -1
	_part.clear()
	_shown = []
	for node: Node3D in _things.values():
		node.queue_free()
	_things.clear()
	Voices.hush()
	story.ui.hide_line()
	story.friends.unstage()
	for figure: Node3D in story.figures():
		figure.film(Vector3.INF)


# The one who speaks and the player look at each other: from one picture to the next, nobody sees them turn.
func _meet(who: String) -> void:
	var to: Vector3 = story.friends.at(who) if story.friends.is_here(who) else (_things[who] as Node3D).global_position if _things.has(who) else Vector3.INF
	var me: Vector3 = story.peer_pos(story.me())
	if to == Vector3.INF or me == Vector3.INF:
		return
	var gap := Vector2(to.x - me.x, to.z - me.z).length()
	if gap > 0.35 and gap < 11.0:
		story.look_to(to)
		story.friends.turn_to(who, me)


func _put_thing(what: String, spot: String) -> void:
	if not Places.has(spot) or Places.land(spot) != story.land:
		return
	var node := Car.thing(what)
	add_child(node)
	node.global_position = Places.at(spot)
	node.rotation.y = Places.facing(spot)
	Car.light_thing(node, story.place(), node.global_position)
	_things[what if not _things.has(what) else "%s@%s" % [what, spot]] = node


# Whether someone is left out of the picture: they have nothing to do here and stand among those who have, or
# they are right in front of the lens, or between it and one of those it looks at (`kept`).
func hides(node: Node3D, kept: Array) -> bool:
	if node in kept:
		return false
	var at := node.global_position * Vector3(1, 0, 1)
	var who: String = node.get_meta("friend", "")
	if not node.has_meta("player") and not _part.has(who) and not story.friends.following.has(who):
		for other: Vector3 in _places():
			if (other * Vector3(1, 0, 1)).distance_to(at) < AMONG and absf(other.y - node.global_position.y) < 2.0:
				return true
	var eye := camera.global_position * Vector3(1, 0, 1)
	if eye.distance_to(at) < (TOO_NEAR if _wide else 1.3):
		return true
	return kept.any(func(k: Node3D) -> bool: return Geometry3D.get_closest_point_to_segment(at, eye, k.global_position * Vector3(1, 0, 1)).distance_to(at) < 0.55)


# Where those of the scene stand.
func _places() -> Array:
	var out: Array = story.peers.keys().map(func(peer: int) -> Vector3: return story.peer_pos(peer))
	for who: String in _part:
		out.append(story.friends.at(who))
	return out.filter(func(p: Vector3) -> bool: return p != Vector3.INF)


# After everybody has been drawn where they are.
func clear_view() -> void:
	if not playing():
		return
	var kept := []
	for who: String in _shown:
		var node: Node3D = story.my_figure() if who == "me" else story.friends.ones[who].node if story.friends.ones.has(who) else null
		if node != null:
			kept.append(node)
	for node: Node3D in story.everybody():
		if node.visible and hides(node, kept):
			node.visible = false


func _process(delta: float) -> void:
	if not playing():
		return
	Voices.babble(delta)
	_fresh += 1
	_keep_framed(delta)
	if story.is_host() and at >= 0 and not hold:
		left -= delta
		if left <= 0.0:
			story.next_line()


# --- the camera ---

# It stays on a face whose pose changes.
func _keep_framed(delta: float) -> void:
	if _aimed == Vector3.INF or _shown.is_empty() or _wide:
		return
	var moved: Vector3 = _head(_shown[0])[0] - _aimed
	if moved.length() < 0.06 or moved.length() > 2.5:
		return
	var by := moved * (1.0 if _fresh < 12 else minf(1.0, delta * 3.5))
	_aimed += by
	camera.shift(by)

# Where the head of a speaker is; the players' own for "me" and the narrator.
func _head(who: String) -> Array:  # [head, the way they face]
	if _things.has(who):
		var z: Vector3 = (_things[who] as Node3D).global_basis.z
		return [(_things[who] as Node3D).global_position + Vector3.UP * 0.35, Vector3(z.x, 0, z.z).normalized()]
	if who != "" and who != "me" and story.friends.is_here(who):
		return [story.friends.head(who), story.friends.forward(who)]
	return [story.my_head(), story.my_forward()]


func _frame(opts: Dictionary, who: String) -> void:
	var about: String = opts.get("who", who)
	var spoken_by := Folk.person(about).get("name", "") as String
	var how: String = opts.get("cam", "")
	if how == "":
		how = "me" if spoken_by == "" and about != "" and not story.friends.is_here(about) else ["close", "two", "close"][maxi(at, 0) % 3]
	if how != "wide" and how != "me" and not story.friends.is_here(about) and not _things.has(about):
		how = "wide"
	camera.side = -camera.side
	camera.asking = hold
	var mine := _head("me")
	var one := _head(about)
	_wide = how == "wide"
	_aimed = Vector3.INF if _wide else mine[0] if how == "me" else one[0]
	_shown = {"close": [about], "me": ["me"], "two": [about, "me"]}.get(how, ["me", about])
	match how:
		"close":
			camera.shot(one[0], one[1], 1.75 * float(Folk.person(about).get("far", 1.0)), 0.42 * camera.side, 0.02, 38.0)  # some have a big head
		"me":
			camera.shot(mine[0], mine[1], 2.0, 0.5 * camera.side, 0.05, 40.0)
		"two":
			var from: Vector3 = mine[0]
			var to: Vector3 = one[0]
			if from.distance_to(to) < 0.6 or from.distance_to(to) > 7.0 or not camera.over(from, to):
				_shown = [about]
				camera.shot(to, one[1], 2.6, 0.5 * camera.side, 0.1, 44.0)
		_:
			if opts.has("from"):
				_shown = []
				var eye := Places.at(opts.from) + Vector3.UP * (0.0 if Places.at(opts.from).y > 2.0 else 1.8)
				camera.aim(eye, Places.at(opts.see) + Vector3.UP * 1.5, opts.get("angle", 52.0))
			elif opts.has("see") and Places.has(opts.see) and Places.land(opts.see) == story.land:
				var goal: Vector3 = Places.at(opts.see) + Vector3.UP * (12.0 if opts.see == "pier_wheel" else 1.4)
				var back: Vector3 = mine[0] - goal
				back.y = 0.0
				back = back.normalized() if back.length() > 1.0 else -(mine[1] as Vector3)
				var eye := camera.open_line(mine[0], mine[0] + back * 3.4 + Vector3.UP * 0.75 + back.cross(Vector3.UP) * 0.9 * camera.side)
				camera.aim(eye, _with_heads(eye, goal, mine[0]), 50.0)
			else:
				camera.wide(mine[0], one[0] if about != "" else mine[0])
	for figure: Node3D in story.figures():
		figure.film(camera.global_position)


# As high as one can look towards `goal` with this head still in the lower part of the picture, above the words.
static func _with_heads(eye: Vector3, goal: Vector3, head: Vector3) -> Vector3:
	var far := Vector2(goal.x - eye.x, goal.z - eye.z).length()
	var near := Vector2(head.x - eye.x, head.z - eye.z).length()
	var most := atan2(head.y - eye.y, maxf(near, 0.1)) + deg_to_rad(LOW)
	return Vector3(goal.x, eye.y + tan(minf(atan2(goal.y - eye.y, maxf(far, 0.1)), most)) * far, goal.z)
