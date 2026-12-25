extends Node3D
# Shows the scenes of the arcade's story (tale.gd) in the Salon, on this machine: everyone in their place, the camera,
# the voices, the words, the answers. Each player reads at their own pace: the host only says which scenes are due.

signal over(then: String)  # "", or what the last answer asks for: "town"

const Tale := preload("res://scripts/nuit/tale.gd")
const Cinema := preload("res://scripts/nuit/cinema.gd")
const FilmCamera := preload("res://scripts/nuit/film_camera.gd")
const Cast := preload("res://scripts/nuit/cast.gd")
const Lift := preload("res://scripts/nuit/lift.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Session := preload("res://scripts/nuit/session.gd")
const Wardrobe := preload("res://scripts/nuit/wardrobe.gd")
const Sound := preload("res://scripts/sound.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Voices := preload("res://scripts/histoire/voices.gd")

const BESIDE := 0.85  # metres between two players who watch the same scene
const TOO_NEAR := 2.6  # metres: whoever stands nearer to the camera of a view of the room fills the picture
const GESTURE := {"wave": 2.4, "clap": 2.6, "hands_up": 2.6}  # seconds; the others last as long as the line

var game: Node3D  # nuit.gd
var camera := FilmCamera.new()
var stage := {}  # those of the scene -> {node, pos, yaw, role, speed}, in place of what they do in the Salon
var _cinema := Cinema.new()
var _cover := ColorRect.new()  # the picture goes dark or white, the words stay
var _lines: Array = []  # see Tale.script_of
var _at := -1
var _scene := ""
var _left := 0.0  # seconds before the next line comes by itself
var _then := ""
var _empty := false  # nobody is there any more
var _shade := Color(0, 0, 0, 0)
var _about: Node3D  # who is being filmed: whoever stands in between is not drawn...
var _over: Node3D  # ...but for the one whose shoulder is in the picture
var _moves := {}  # who -> seconds left of what they are doing
var _doubles := {}  # who -> the same girl dressed, when what she wears in the Salon is not for a scene


func _init() -> void:
	name = "Tale"
	camera.name = "TaleCamera"
	camera.walls = 1 | 8
	add_child(camera)


func setup(of: Node3D) -> void:
	game = of
	_cover.color = Color(0, 0, 0, 0)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.visible = false
	game.ui.add_child(_cover)
	game.ui.add_child(_cinema)
	_cinema.skipped.connect(skip)


func _exit_tree() -> void:
	Voices.hush()


# Whether scenes are shown at all here: not without a screen, unless a test asks for them.
static func wanted() -> bool:
	return Session.scenes > 0 or (Session.scenes == 0 and Lift.can_wait() and not Session.autotest)


func on() -> bool:
	return _at >= 0


# The scene under way, "" when there is none.
func scene() -> String:
	return _scene if on() else ""


func begin(ids: Array, can_leave := false) -> void:
	stop(true)
	var month: int = Time.get_date_dict_from_system().month
	_lines = Tale.script_of(ids, game.model.rescued_count() < Tale.EVERYONE, month == 12, can_leave)
	if _lines.is_empty():
		return
	_then = ""
	_scene = ""
	_cinema.film(true)
	_cover.visible = true
	camera.side = 1.0
	_at = 0
	game.show_me(0.0)
	_look(Tale.VIEWS.salle)
	camera.make_current()
	game.ui.hide_hud(true)
	_show(0)


# quiet: the place is being left, nothing follows.
func stop(quiet := false) -> void:
	if not on():
		return
	_at = -1
	_scene = ""
	_empty = false
	_about = null
	_over = null
	_shade = Color(_shade, 0.0)
	Voices.hush()
	_clear_stage()
	_cinema.film(false)
	game.ui.hide_hud(false)
	if game.player.camera.is_inside_tree():
		game.player.camera.make_current()
	if not quiet:
		over.emit(_then)


func next() -> void:
	if not on() or _cinema.choosing():
		return
	if _cinema.written():
		_show(_at + 1)
	else:
		_cinema.line_read()


# Goes to the end, but for what must be seen (keep).
func skip() -> void:
	if not on():
		return
	var k := _at + 1
	while k < _lines.size() and not _lines[k].opts.get("keep", false):
		k += 1
	_cinema.hide_choices()
	_show(k)


# True when it was for the scene. What reaches it was not for a button (the answers, "Passer").
func input(event: InputEvent) -> bool:
	if not on() or not event.is_pressed() or event.is_echo():
		return false
	var key: int = event.physical_keycode if event is InputEventKey else 0
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	if key == KEY_ESCAPE or button == Pad.MENU:
		skip()
	elif _cinema.choosing():
		return _cinema.number(event) or button >= 0 and _cinema.focus_first()
	elif key in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] or button in [Pad.USE, JOY_BUTTON_A] \
			or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:  # a finger is one too (touch_controls.gd)
		next()
	else:
		return false
	return true


# Whether someone is left out of the picture: in between, or gone.
func hides(node: Node3D) -> bool:
	if not on() or node == _about or node == _over:
		return false
	if _empty or _doubles.values().any(func(d: Node3D): return d.get_meta("for") == node):
		return true
	var eye := camera.global_position * Vector3(1, 0, 1)
	var at := node.global_position * Vector3(1, 0, 1)
	if _about == null:
		return eye.distance_to(at) < TOO_NEAR
	return Geometry3D.get_closest_point_to_segment(at, eye, _about.global_position * Vector3(1, 0, 1)).distance_to(at) < 0.55


# --- a line after the other ---

func _show(k: int) -> void:
	if k >= _lines.size():
		stop()
		return
	_at = k
	var l: Dictionary = _lines[k]
	var opts: Dictionary = l.opts
	if l.scene != _scene:
		_set_stage(l.scene)
	_empty = opts.get("alone", false)
	_shade = Color(1, 1, 1, opts.white) if opts.has("white") else Color(0, 0, 0, opts.get("dark", 0.0))
	_cinema.big(opts.get("big", ""))
	if l.has("ask"):
		_left = INF
		_cinema.show_choices(l.ask.map(func(a: Array) -> String: return a[0]), _answer)
		if not _empty:
			_frame({"cam": "me"}, "")
	else:
		_speak(l.who, l.text, opts)


func _answer(n: int) -> void:
	var a: Array = _lines[_at].ask[n]
	_then = a[3] if a.size() > 3 else ""
	if a[2] == "":
		_show(_at + 1)
	else:
		_speak(a[1], a[2], {"said": a[0]})


func _speak(who: String, text: String, opts: Dictionary) -> void:
	var p := Folk.person(who)
	_cinema.show_line(p.name, p.color, text, opts.get("said", ""))
	var long := Voices.say(who, text)
	_left = maxf(2.2 + text.length() * 0.06, long + 0.8)
	if opts.has("fx"):
		Sound.play(opts.fx, -6.0)
	if stage.has(who):
		var move: String = opts.get("do", "talk")
		stage[who].role = move
		_moves[who] = GESTURE.get(move, maxf(text.length() * 0.05 + 0.6, long))
	_frame(opts, who)


func _process(delta: float) -> void:
	if _cover.visible:
		if _shade.a > 0.0:
			_cover.color = Color(_shade, _cover.color.a)
		_cover.color.a = move_toward(_cover.color.a, _shade.a, delta * 1.1)
		_cover.visible = on() or _cover.color.a > 0.0
	if not on():
		return
	Voices.babble(delta)
	for who: String in _moves:
		_moves[who] -= delta
		if _moves[who] <= 0.0 and stage.has(who):
			stage[who].role = "idle"
	_left -= delta
	if _left <= 0.0 and not _cinema.choosing():
		_show(_at + 1)


# --- the people ---

func _set_stage(id: String) -> void:
	_clear_stage()
	_scene = id
	var cast := Tale.cast_of(id)
	for who: String in cast:
		var at := Vector3(cast[who][0].x, Tale.FLOOR, cast[who][0].y)
		var yaw := deg_to_rad(cast[who][1])
		if who == "me":
			_place_me(at, yaw)
		elif game.hub_girls.has(who):
			stage[who] = {"node": _dressed(who), "pos": at, "yaw": yaw, "role": "idle", "speed": 0.0}
			stage[who].node.global_position = at
			stage[who].node.rotation.y = yaw


# Side by side when several players watch.
func _place_me(at: Vector3, yaw: float) -> void:
	var all: Array = game.peers.keys()
	all.sort()
	var k: int = maxi(0, all.find(game.multiplayer.get_unique_id()))
	var beside := Vector3.RIGHT.rotated(Vector3.UP, yaw) * BESIDE * ceilf(k / 2.0) * (1.0 if k % 2 == 1 else -1.0)
	var player: CharacterBody3D = game.player
	player.global_position = game.grid.nearest(at + beside) + Vector3.UP * 0.02 if k > 0 else at + Vector3.UP * 0.02
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw + PI
	player.head.rotation.x = 0.0
	game.show_me(0.0)


# The files of those who are in these scenes, when they are not already there: see _dressed.
func needs(ids: Array) -> Array:
	var out := []
	for id: String in ids:
		for who: String in Tale.cast_of(id):
			if who != "me" and Cast.dressed(who, game.model.state.girls.get(who, {}).get("outfit", "")) == "":
				out.append(Cast.dressed(who))
	return out


# She, or the same one in her usual clothes: a scene only shows clothes.
func _dressed(who: String) -> Node3D:
	var node: Node3D = game.hub_girls[who]
	if Cast.dressed(who, node.get_meta("outfit", "")) != "" or Cast.dressed(who) == "":
		return node
	var double: Node3D = Cast.make(Cast.dressed(who))
	if double == null:
		return node
	double.set_meta("for", node)
	game.spawner.add_child(double)
	Wardrobe.dye(double, node.get_meta("colour", ""))
	_doubles[who] = double
	node.visible = false
	return double


func _clear_stage() -> void:
	for who: String in stage:
		stage[who].node.film(Vector3.INF)
	if game.me_body() != null:
		game.me_body().film(Vector3.INF)
	for who: String in _doubles:
		_doubles[who].queue_free()
	_doubles.clear()
	stage.clear()
	_moves.clear()


func doubles() -> Array:
	return _doubles.values()


# --- the camera ---

func _look(view: Array) -> void:
	camera.asking = false
	camera.aim(view[0], view[1], view[2])
	_seen(camera.global_position)


# What the camera has in front of it is ready for the very next picture.
func _seen(eye: Vector3) -> void:
	for who: String in stage:
		stage[who].node.film(eye)
	if game.me_body() != null:
		game.me_body().film(eye)
	game.seen_from(eye)


func _head(who: String) -> Array:  # [head, the way they face]
	var node: Node3D = stage[who].node if stage.has(who) else game.me_body()
	if node == null:
		return [game.player.global_position + Vector3.UP * 1.62, -game.player.global_basis.z]
	var z := node.global_basis.z
	return [node.head(), Vector3(z.x, 0, z.z).normalized()]


func _frame(opts: Dictionary, who: String) -> void:
	if opts.has("see"):
		_about = null
		_over = null
		_look(Tale.VIEWS[opts.see])
		return
	var about: String = opts.get("who", who)
	var how: String = opts.get("cam", "")
	if how == "":
		if not stage.has(about):
			return  # a voice: what is seen does not change
		how = "close" if _at % 2 == 0 else "two"
	if how != "me" and not stage.has(about):
		return
	camera.side = -camera.side
	camera.asking = _cinema.choosing()
	_over = null
	var mine := _head("me")
	if how == "me":
		_about = game.me_body()
		camera.shot(mine[0], mine[1], 2.0, 0.5 * camera.side, 0.05, 40.0)
	else:
		var one := _head(about)
		_about = stage[about].node
		if how == "two" and mine[0].distance_to(one[0]) > 0.6 and mine[0].distance_to(one[0]) < 7.0:
			_over = game.me_body()
			camera.over(mine[0], one[0])
		else:
			camera.shot(one[0], one[1], 1.75, 0.42 * camera.side, 0.02, 38.0)
	_seen(camera.global_position)
