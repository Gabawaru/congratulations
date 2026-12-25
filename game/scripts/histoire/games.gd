extends Control
# The small games of the story, drawn over the town. Eight ways to play for many uses (KINDS): stop a cursor in time, follow
# an order, remember one, keep the beat, keep still, fish, lift, shoot toasters. They all end with a score from 0 to 1.
# Keys, mouse, controller and fingers all come down to press() and release().

const Pad := preload("res://scripts/nuit/pad.gd")
const Style := preload("res://scripts/nuit/style.gd")
const LEFT := 0
const DOWN := 1
const UP := 2
const RIGHT := 3
const MAIN := 4
const AMBER := Style.AMBER
const GREEN := Color(0.4, 0.9, 0.55)
const RED := Style.RED
const LANES := [Color(1, 0.45, 0.6), Color(0.45, 0.75, 1), Color(0.5, 0.95, 0.6), Color(1, 0.8, 0.3)]
# name: [how it is played, title, what to do]
const KINDS := {
	"crochetage": ["bar", "Crochetage", "Appuie quand le curseur est dans la zone claire."],
	"coffre": ["bar", "Le coffre", "Appuie quand l'aiguille passe sur le cran."],
	"reparation": ["bar", "Réparation", "Serre chaque boulon au bon moment."],
	"vol": ["bar", "Doigts de fée", "Un seul essai : attends la bonne seconde."],
	"panier": ["bar", "Lancers francs", "Lâche le ballon quand la force est bonne. Cinq essais."],
	"cuisine": ["order", "En cuisine", "Fais chaque commande dans l'ordre."],
	"graffiti": ["order", "Mur d'expression", "Suis le modèle, d'un seul geste."],
	"piratage": ["memory", "Piratage", "Regarde les voyants, puis refais la même chose."],
	"immobile": ["still", "Ne bouge pas", "Garde l'aiguille au milieu : gauche, droite, doucement."],
	"peche": ["fish", "Pêche", "Attends que ça morde. Ensuite, tire sans casser le fil."],
	"muscu": ["lift", "Muscle Mou", "Gauche, droite, gauche, droite. Vite."],
	"grillepain": ["shoot", "Grille-pain contre l'espace", "Gauche et droite pour bouger. Le tir est offert par la maison."],
	"rythme": ["song", "En rythme", "Une flèche par note, quand elle arrive sur la ligne."],
}
# The songs: [beats a minute, title, notes: one letter for each half beat, "a" the lowest; "." : silence]
const SONGS := {
	"basse": [96, "Ligne de basse", "a.a.d.e. f.e.d.a. a.a.d.e. h.f.e.d. a.a.d.e. f.e.d.a. c.c.f.g. h.g.f.e. a.aad.e. f.e.d.a. c.ccf.g. h.h.a..."],
	"concours": [104, "Un peu à côté", "e.g.h.g. e.d.e... e.g.h.j. l.j.h... j.h.g.e. d.e.g... ee.gh.g. e.d.e... e.g.h.jj l.j.h.g. e.d.ede. h...e... l...h... e......."],
	"nuit_blanche": [118, "Nuit Blanche", "a.e.h.e. a.e.h.j. c.g.j.g. c.g.j.l. f.j.m.j. f.j.m.o. e.g.h.g. e.g.hjl. aaehhejh ccgjjglj ffjmmjom eeghlhge m.l.j.h. j.h.g.e. h.g.e.d. e.g.h.l. m.mol.lm j.jlh.hj h.hjg.gh a.e.h.m. o...m... l...h... m......."],
	"trottoir": [100, "Chapeau par terre", "e.e.g.h. h.g.e.c. e.e.g.h. g...e... h.h.j.l. l.j.h.g. e.g.h.g. e...c... e.egh.gh j.jlj.hg e.ghg.ec a......."],
	"danse": [124, "Dernier pas", "a.a.h.a. a.a.j.h. c.c.j.c. c.c.l.j. a.aah.ah a.aaj.hj c.ccj.cj l.ljh.ge a.h.a.h. c.j.c.j. e.l.e.l. h.o.m.l. aahhccjj eelhhomm h.h.h.h. o......."],
}
const SCALE := [0, 2, 3, 5, 7, 8, 10]  # minor
const AHEAD := 1.9  # seconds a note is seen before it is due
const FOODS := ["pâte", "sauce", "fromage", "basilic"]
const COLOURS := ["rose", "bleu", "vert", "or"]
const BOTHERS := ["Une mouette te regarde.", "Ton nez gratte. Un peu. Beaucoup.", "« Pardon, vous êtes une vraie statue ? »", "Quelqu'un te met un chapeau. Non. Il le reprend.", "Une goutte. Sur le front. Lentement.", "On prend une photo avec toi. Puis une autre.", "Un chien réfléchit, à côté de ta jambe."]

signal over(score: float)

var kind := ""
var title := ""
var words := ""
var level := 0
var help := 1.0  # a tool makes it easier: wider
var auto := false  # the tests: it ends at once
var time := 0.0
var _left := 0.0  # before it ends by itself
var _done := -1.0  # the score, once it is over; it stays on screen a moment
var _done_left := 0.0
var _flash := 0.0
var _flash_color := GREEN
var _said := ""
var _held := {}  # what is held down
var _rng := RandomNumberGenerator.new()
# bar
var _at := 0.0
var _way := 1.0
var _speed := 1.0
var _zone := Vector2(0.4, 0.2)  # where, how wide
var _need := 0
var _got := 0
var _faults := 0
var _round := false
# order, memory
var _list: Array = []
var _k := 0
var _shown := 0.0
var _lit := -1
# song
var _notes: Array = []  # [when, lane, half tones, state 0 to come 1 hit 2 missed]
var _points := 0.0
var _beat := 0
var _beat_length := 0.5
var _combo := 0
# still
const CALM := 1.5  # seconds before the first bother: time to read, they count for nothing
var _speed_x := 0.0
var _push := 0.0
var _in := 0.0
var _whole := 1.0  # seconds that count, held or not: leaving early does not make them fewer
var _next := 0.0
# fish, lift, shoot
var _phase := 0
var _tension := 0.4
var _pull := 0.0
var _last := -1
var _things: Array = []
var _shots: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_rng.randomize()


func playing() -> bool:
	return kind != ""


# what: one of KINDS, "rythme:<song>"; how hard: 0 and more (for "immobile": seconds).
func begin(what: String, how_hard: int, text := "", easier := 1.0) -> void:
	var name := what.get_slice(":", 0)
	if not KINDS.has(name):
		over.emit(0.0)
		return
	kind = KINDS[name][0]
	title = KINDS[name][1]
	words = text if text != "" else KINDS[name][2]
	level = how_hard
	help = easier
	time = 0.0
	_done = -1.0
	_flash = 0.0
	_said = ""
	_held.clear()
	_got = 0
	_faults = 0
	_k = 0
	_at = 0.0
	_way = 1.0
	_left = 60.0
	var hard := mini(how_hard, 14)
	match kind:
		"bar":
			_round = name == "coffre"
			_need = {"crochetage": 3 + hard / 4, "coffre": 4 + hard / 4, "reparation": 4 + hard / 5, "vol": 1, "panier": 5}[name]
			_speed = 0.62 + 0.022 * hard
			_new_zone()
		"order":
			_need = 4 + hard / 4 if name == "cuisine" else 2
			_new_order(name)
		"memory":
			_need = 3
			_list = []
			_new_memory()
		"still":
			_left = float(how_hard)
			_at = 0.0
			_speed_x = 0.0
			_push = 0.0
			_in = 0.0
			_whole = maxf(1.0, _left - CALM)
			_next = CALM
		"fish":
			_phase = 0
			_next = _rng.randf_range(1.6, 4.5)
			_tension = 0.4
			_got = 0
			_left = 45.0
		"lift":
			_need = 5 + hard / 4
			_left = 3.0 + 2.6 * _need
			_last = -1
			_speed_x = 0.0
			_phase = 1
		"shoot":
			_need = 18 + hard * 2
			_left = 40.0
			_at = 0.5
			_things = []
			_shots = []
			_next = 0.6
		"song":
			_begin_song(what.get_slice(":", 1))
	visible = true
	if auto:
		_finish(1.0)
		_done_left = 0.0


func stop() -> void:
	kind = ""
	visible = false
	_held.clear()


func _finish(score: float) -> void:
	if _done >= 0.0:
		return
	_done = clampf(score, 0.0, 1.0)
	_done_left = 1.1
	_say("Réussi !" if _done >= 0.5 else "Raté.", GREEN if _done >= 0.5 else RED)
	if not auto:
		_sound("star" if _done >= 0.5 else "arm_empty", -8.0)


func _say(text: String, color: Color) -> void:
	_said = text
	_flash = 0.5
	_flash_color = color


func _sound(role: String, volume := -6.0, pitch := 1.0) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null:
		return
	var p: AudioStreamPlayer = sfx.play(role, volume)
	if p != null:
		p.pitch_scale = pitch


# --- what the player does ---

# True when the event was for the game.
func input(event: InputEvent) -> bool:
	if not playing():
		return false
	if event is InputEventKey:
		var way: int = {KEY_LEFT: LEFT, KEY_A: LEFT, KEY_DOWN: DOWN, KEY_S: DOWN, KEY_UP: UP, KEY_W: UP, KEY_RIGHT: RIGHT, KEY_D: RIGHT, KEY_SPACE: MAIN, KEY_E: MAIN, KEY_ENTER: MAIN}.get(event.physical_keycode, -1)
		if event.physical_keycode == KEY_ESCAPE:
			if event.pressed and not event.echo:
				give_up()
			return true
		if way < 0:
			return false
		if not event.echo:
			_press_or_release(way, event.pressed)
		return true
	if event is InputEventJoypadButton:
		var way: int = {JOY_BUTTON_DPAD_LEFT: LEFT, JOY_BUTTON_X: LEFT, JOY_BUTTON_DPAD_DOWN: DOWN, JOY_BUTTON_A: DOWN, JOY_BUTTON_DPAD_UP: UP, JOY_BUTTON_Y: UP, JOY_BUTTON_DPAD_RIGHT: RIGHT, JOY_BUTTON_B: RIGHT,
			JOY_BUTTON_LEFT_SHOULDER: LEFT, JOY_BUTTON_RIGHT_SHOULDER: RIGHT}.get(event.button_index, -1)
		if event.button_index == Pad.MENU:
			if event.pressed:
				give_up()
			return true
		if way < 0:
			return false
		_press_or_release(MAIN if kind in ["bar", "fish"] else way, event.pressed)
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not (Pad.touch and event.device == InputEvent.DEVICE_ID_EMULATION):
			_press_or_release(MAIN, event.pressed)
		return true
	if event is InputEventScreenTouch:
		var way := _finger(event.position)
		if event.pressed:
			_held["finger%d" % event.index] = way
			_press_or_release(way, true)
		elif _held.has("finger%d" % event.index):
			way = _held["finger%d" % event.index]
			_held.erase("finger%d" % event.index)
			_press_or_release(way, false)
		return true
	return event is InputEventMouseMotion


# Where a finger falls: one of four columns, a side of the screen, or anywhere.
func _finger(at: Vector2) -> int:
	if kind in ["bar", "fish"]:
		return MAIN
	if kind in ["still", "lift", "shoot"]:
		return LEFT if at.x < size.x / 2.0 else RIGHT
	return clampi(int((at.x - _box().position.x) / _box().size.x * 4.0), 0, 3)


func _press_or_release(way: int, down: bool) -> void:
	if down:
		_held[way] = true
		press(way)
	else:
		_held.erase(way)


func give_up() -> void:
	_finish(_so_far() * 0.98 if kind in ["song", "still"] else minf(_so_far(), 0.45))


func press(way: int) -> void:
	if _done >= 0.0:
		return
	match kind:
		"bar":
			_press_bar()
		"order":
			if way != MAIN:
				_press_order(way)
		"memory":
			if way != MAIN:
				_press_memory(way)
		"song":
			if way != MAIN:
				_press_song(way)
		"fish":
			_press_fish()
		"lift":
			if way in [LEFT, RIGHT] and way != _last and _phase == 1:
				_last = way
				_speed_x += 0.34
				_sound("lock", -16.0, 0.8 + _at * 0.5)


func _so_far() -> float:
	match kind:
		"bar", "order", "memory", "lift", "shoot":
			return float(_got) / maxi(1, _need)
		"still":
			return _in / _whole
		"song":
			return _points / maxi(1, _notes.size())
	return 0.0


# --- every frame ---

func _process(delta: float) -> void:
	if not playing():
		return
	_flash = maxf(0.0, _flash - delta)
	if _done >= 0.0:
		_done_left -= delta
		if _done_left <= 0.0:
			var score := _done
			stop()
			over.emit(score)
		queue_redraw()
		return
	time += delta
	_left -= delta
	match kind:
		"bar":
			_at += _way * _speed * delta
			if _round:
				_at = fposmod(_at, 1.0)
			elif _at > 1.0 or _at < 0.0:
				_at = clampf(_at, 0.0, 1.0)
				_way = -_way
		"order":
			_shown -= delta
			if _shown <= 0.0:
				_faults += 1
				_say("Trop tard : la commande est repartie sans rien.", RED)
				_next_order()
		"memory":
			_show_memory(delta)
		"still":
			_keep_still(delta)
		"fish":
			_fish(delta)
		"lift":
			_lift(delta)
		"shoot":
			_shoot(delta)
		"song":
			_play_song()
	if _left <= 0.0 and _done < 0.0:
		_finish(_so_far() if kind in ["still", "song", "shoot"] else minf(_so_far(), 0.49))
	queue_redraw()


# --- a cursor to stop in time ---

func _new_zone() -> void:
	var wide := (0.19 - 0.005 * mini(level, 14)) * help * (1.2 if title == KINDS.panier[1] else 1.0)
	_zone = Vector2(_rng.randf_range(0.08, 0.92 - wide), wide)


func _press_bar() -> void:
	var good := _at >= _zone.x and _at <= _zone.x + _zone.y
	var hoops: bool = title == KINDS.panier[1]
	_k += 1
	if good:
		_got += 1
		_say(["Clic.", "Oui.", "Parfait.", "Voilà."][_got % 4] if not hoops else "Dedans !", GREEN)
		_sound("hoop" if hoops else "lock", -4.0, 1.0 + 0.06 * _got)
	else:
		_faults += 1
		_say("À côté." if not hoops else "Le panneau dit non.", RED)
		_sound("arm_empty", -10.0)
	if hoops:
		if _k >= _need:
			_finish(float(_got) / _need)
	elif _got >= _need:
		_finish(1.0 - 0.1 * _faults)
	elif _need == 1 or _faults >= 3:
		_finish(float(_got) / _need * 0.45)
	_speed *= 1.07
	_new_zone()


# --- arrows in the right order ---

func _new_order(name: String) -> void:
	var hard := mini(level, 14)
	var long := 3 + hard / 4 if name == "cuisine" else 6 + hard / 4
	_list = []
	for i in long:
		_list.append(_rng.randi() % 4)
	_at = 0.0
	_k = 0
	_shown = long * maxf(0.52, 1.1 - 0.035 * hard)


func _next_order() -> void:
	if _got + _faults >= _need:
		_finish(float(_got) / _need)
	else:
		_new_order("cuisine" if title == KINDS.cuisine[1] else "graffiti")


func _press_order(way: int) -> void:
	if way == _list[_k]:
		_k += 1
		_sound("spray" if title == KINDS.graffiti[1] else "choice", -10.0, 0.9 + 0.08 * _k)
		if _k >= _list.size():
			_got += 1
			_say(["Envoyé !", "Au suivant !", "Beau travail."][_got % 3], GREEN)
			_sound("bell", -8.0)
			_next_order()
	else:
		_k = 0
		_say("On recommence depuis le début.", RED)
		_sound("arm_empty", -12.0)


# --- lights to remember ---

func _new_memory() -> void:
	while _list.size() < 3 + mini(level, 14) / 4 + _got:
		_list.append(_rng.randi() % 4)
	_k = -1
	_shown = 0.7
	_lit = -1


func _show_memory(delta: float) -> void:
	_shown -= delta
	if _k >= 0:
		if _shown <= 0.0:
			_lit = -1
		return
	if _shown > 0.0:
		return
	var n := int(_at)
	if n % 2 == 0 and n / 2 < _list.size():
		_lit = _list[n / 2]
		_shown = 0.36
		_sound("note", -10.0, pow(2.0, [0, 3, 7, 10][_lit] / 12.0))
	elif n / 2 >= _list.size():
		_k = 0
		_at = 0.0
		_lit = -1
		return
	else:
		_lit = -1
		_shown = 0.13
	_at += 1.0


func _press_memory(way: int) -> void:
	if _k < 0:
		return
	_lit = way
	_shown = 0.2
	if way == _list[_k]:
		_sound("note", -10.0, pow(2.0, [0, 3, 7, 10][way] / 12.0))
		_k += 1
		if _k >= _list.size():
			_got += 1
			_at = 0.0
			if _got >= _need:
				_finish(1.0 - 0.15 * _faults)
			else:
				_say("Accès %d sur %d." % [_got, _need], GREEN)
				_new_memory()
				_shown = 1.0
	else:
		_faults += 1
		_sound("arm_empty", -8.0)
		_at = 0.0
		if _faults >= 3:
			_finish(float(_got) / _need * 0.45)
		else:
			_say("Non. Regarde encore.", RED)
			_k = -1
			_shown = 0.9


# --- songs ---

func _begin_song(name: String) -> void:
	var s: Array = SONGS.get(name, SONGS.trottoir)
	title = s[1]
	_beat_length = 60.0 / s[0]
	_notes = []
	_points = 0.0
	_combo = 0
	_beat = 0
	var when := 2.4
	var before := -1
	var lane := 1
	for c: String in s[2]:
		if c == " ":
			continue
		if c != ".":
			var n := c.unicode_at(0) - 97
			var tones: int = SCALE[n % 7] + 12 * (n / 7)
			if before >= 0 and n != before:
				lane = clampi(lane + signi(n - before) * (1 if absi(n - before) < 4 else 2), 0, 3) if not (lane == 0 and n < before or lane == 3 and n > before) else (3 if lane == 0 else 0)
			before = n
			_notes.append([when, lane, tones - 12, 0])
		when += _beat_length / 2.0
	_left = when + 0.8


func _play_song() -> void:
	while time >= _beat * _beat_length / 2.0:
		if time > 0.9:
			if _beat % 4 == 0:
				_sound("beat", -9.0)
			elif _beat % 2 == 0:
				_sound("beat", -15.0, 1.6)
			else:
				_sound("cymbal", -14.0)
		_beat += 1
	for n: Array in _notes:
		if n[3] == 0 and time > n[0] + 0.17:
			n[3] = 2
			_combo = 0


func _press_song(way: int) -> void:
	var best: Array = []
	for n: Array in _notes:
		if n[3] == 0 and n[1] == way and absf(time - n[0]) < 0.17 and (best.is_empty() or absf(time - n[0]) < absf(time - best[0])):
			best = n
	if best.is_empty():
		_points = maxf(0.0, _points - 0.2)
		_combo = 0
		_say("...", RED)
		return
	best[3] = 1
	var off := absf(time - best[0])
	_combo += 1
	_points += 1.0 if off < 0.09 else 0.75
	_say("Pile dessus !" if off < 0.05 else "Bien" if off < 0.09 else "À peu près", GREEN if off < 0.09 else AMBER)
	_sound("note", -4.0, pow(2.0, best[2] / 12.0))


# --- keep still ---

func _keep_still(delta: float) -> void:
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(2.2, 4.4)
		_push = (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.8, 1.3) * (1.25 if time < CALM + 1.0 else 1.0)  # the first one always gets the needle out: no luck
		_say(BOTHERS[_rng.randi() % BOTHERS.size()], Color(1, 1, 1))
		_flash = 1.6
	_push = move_toward(_push, 0.0, delta * 0.55)
	var mine := (1.0 if _held.has(RIGHT) else 0.0) - (1.0 if _held.has(LEFT) else 0.0)
	if Pad.active:
		var stick := Input.get_joy_axis(Pad.device, JOY_AXIS_LEFT_X)
		if absf(stick) > 0.2:
			mine = stick
	_speed_x += (_push + mine * 2.0 + _at * 1.5 + sin(time * 1.7) * 0.3) * delta
	_speed_x *= exp(-1.3 * delta)
	_at = clampf(_at + _speed_x * delta, -1.0, 1.0)
	if absf(_at) >= 1.0:
		_speed_x = -_at * 0.2
	if absf(_at) < 0.42 and time > CALM:
		_in += delta


# --- fishing ---

func _press_fish() -> void:
	if _phase == 0:
		_say("Trop tôt : le poisson a tout vu.", RED)
		_next = _rng.randf_range(1.6, 4.0)
	elif _phase == 1:
		_phase = 2
		_tension = 0.4
		_at = 0.0
		_said = ""
		_sound("splash", -12.0)


func _fish(delta: float) -> void:
	_next -= delta
	var hard := mini(level, 14)
	match _phase:
		0:
			if _next <= 0.0:
				_phase = 1
				_next = 1.05 - 0.025 * hard
				_sound("splash", -14.0, 1.5)
				_say("ÇA MORD !", AMBER)
				_flash = 1.2
		1:
			if _next <= 0.0:
				_phase = 0
				_faults += 1
				_next = _rng.randf_range(1.6, 4.0)
				_say("Il est parti avec le ver.", RED)
				if _faults >= 3:
					_finish(0.0)
		2:
			var reels: bool = _held.has(MAIN)
			_pull = 0.5 + 0.5 * sin(time * (1.3 + 0.06 * hard)) + 0.35 * sin(time * 3.1)
			_tension += ((0.62 + 0.3 * _pull) if reels else -(0.75 - 0.25 * _pull)) * delta * (0.85 + 0.015 * hard)
			if reels:
				_at += delta * (0.26 - 0.006 * hard)
			else:
				_at = maxf(0.0, _at - delta * 0.03)
			if _tension >= 1.0:
				_say("Le fil a cassé. Le poisson aussi, de rire.", RED)
				_finish(0.0)
			elif _tension <= 0.0:
				_tension = 0.0
				_faults += 1
				if _faults > 90:
					_finish(0.0)
			elif _at >= 1.0:
				_finish(1.0)


# --- lifting ---

func _lift(delta: float) -> void:
	_speed_x -= (0.62 + 0.03 * mini(level, 14) + _at * 0.5) * delta
	_speed_x = clampf(_speed_x, -0.8, 1.3) if _phase == 1 else -0.95  # down again by itself
	_at = clampf(_at + _speed_x * delta, 0.0, 1.0)
	if _at <= 0.0:
		_speed_x = maxf(0.0, _speed_x)
		_phase = 1
	if _at >= 0.98 and _phase == 1:
		_phase = 0
		_got += 1
		_say("%d !" % _got, GREEN)
		_sound("arm_hit", -14.0, 1.4)
		_speed_x = -0.6
		if _got >= _need:
			_finish(1.0)
	if _phase == 0 and _at < 0.12:
		_phase = 1
		_speed_x = 0.0


# --- toasters from space ---

func _shoot(delta: float) -> void:
	var mine := (1.0 if _held.has(RIGHT) else 0.0) - (1.0 if _held.has(LEFT) else 0.0)
	if Pad.active:
		var stick := Input.get_joy_axis(Pad.device, JOY_AXIS_LEFT_X)
		if absf(stick) > 0.2:
			mine = stick
	_at = clampf(_at + mine * delta * 0.85, 0.03, 0.97)
	_shown -= delta
	if _shown <= 0.0:
		_shown = 0.24
		_shots.append(Vector2(_at, 0.9))
	_next -= delta
	if _next <= 0.0:
		_next = maxf(0.35, 1.0 - time * 0.014 - 0.02 * mini(level, 14))
		_things.append([Vector2(_rng.randf_range(0.06, 0.94), -0.05), _rng.randf_range(0.13, 0.24) + 0.004 * level, _rng.randf_range(0.0, TAU)])
	for k in range(_shots.size() - 1, -1, -1):
		_shots[k].y -= delta * 1.1
		if _shots[k].y < -0.05:
			_shots.remove_at(k)
	for k in range(_things.size() - 1, -1, -1):
		var th: Array = _things[k]
		th[0].y += th[1] * delta
		th[0].x = clampf(th[0].x + sin(time * 1.6 + th[2]) * delta * 0.1, 0.04, 0.96)
		var hit := -1
		for s in _shots.size():
			if absf(_shots[s].x - th[0].x) < 0.05 and absf(_shots[s].y - th[0].y) < 0.055:
				hit = s
		if hit >= 0:
			_shots.remove_at(hit)
			_things.remove_at(k)
			_got += 1
			_sound("arm_hit", -18.0, 1.5)
			if _got >= _need:
				_finish(1.0)
		elif th[0].y > 0.98:
			_things.remove_at(k)
			_faults += 1
			_say("Un grille-pain est passé. Il a l'air content.", RED)
			if _faults >= 5:
				_finish(float(_got) / _need * 0.9)


# --- drawing ---

func _box() -> Rect2:
	var wide := minf(780.0, size.x - 48.0)
	var high := minf(480.0, size.y - 96.0)
	return Rect2((size - Vector2(wide, high)) / 2.0, Vector2(wide, high))


func _write(at: Vector2, text: String, px: int, color := Color.WHITE, middle := true) -> void:
	var font := ThemeDB.fallback_font
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while px > 12 and wide > _box().size.x - 40.0:
		px -= 1
		wide = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var from := at - Vector2(wide / 2.0 if middle else 0.0, 0.0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.7))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _arrow(at: Vector2, way: int, r: float, color: Color) -> void:
	var turn: float = [PI, PI / 2.0, -PI / 2.0, 0.0][way]
	var points := PackedVector2Array()
	for p: Vector2 in [Vector2(0.75, 0), Vector2(-0.05, 0.72), Vector2(-0.05, 0.3), Vector2(-0.75, 0.3), Vector2(-0.75, -0.3), Vector2(-0.05, -0.3), Vector2(-0.05, -0.72)]:
		points.append(at + p.rotated(turn) * r)
	draw_colored_polygon(points, color)


func _pill(r: Rect2, color: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(minf(r.size.x, r.size.y) / 2.0))
	draw_style_box(box, r)


func _draw() -> void:
	if not playing():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	var b := _box()
	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(Style.INK, 0.93)
	glass.set_corner_radius_all(16)
	glass.set_border_width_all(2)
	glass.border_color = Color(1, 1, 1, 0.1).lerp(_flash_color, _flash if _flash_color != Color.WHITE else 0.0)
	draw_style_box(glass, b)
	var middle := b.get_center()
	_write(Vector2(middle.x, b.position.y + 42), title, 27, AMBER)
	_write(Vector2(middle.x, b.position.y + 72), words, 17, Color(1, 1, 1, 0.75))
	if _left < 100.0 and kind in ["lift", "shoot", "still"]:
		_write(Vector2(b.end.x - 46, b.position.y + 40), "%d s" % ceili(maxf(_left, 0.0)), 20, Color(1, 1, 1, 0.8))
	match kind:
		"bar":
			_draw_bar(b)
		"order":
			_draw_order(b)
		"memory":
			_draw_memory(b)
		"song":
			_draw_song(b)
		"still":
			_draw_still(b)
		"fish":
			_draw_fish(b)
		"lift":
			_draw_lift(b)
		"shoot":
			_draw_shoot(b)
	if _said != "" and (_flash > 0.0 or _done >= 0.0):
		_write(Vector2(middle.x, b.end.y - 54), _said, 23, _flash_color)
	_write(Vector2(middle.x, b.end.y - 18), _keys(), 15, Color(1, 1, 1, 0.5))


# What to press, on the device in use.
func _keys() -> String:
	var leave := "  ·  %s : arrêter" % ("Start" if Pad.active else "Échap") if not Pad.touch or Pad.active else ""
	if Pad.active:
		return {"bar": "A : appuyer", "fish": "A : appuyer, tenir", "still": "Stick gauche", "lift": "LB, RB, en alternance", "shoot": "Stick gauche"}.get(kind, "Croix directionnelle, ou X A Y B") + leave
	if Pad.touch:
		return {"bar": "Touche l'écran", "fish": "Touche l'écran, tiens le doigt posé", "still": "Touche à gauche ou à droite", "lift": "Un doigt à gauche, un doigt à droite", "shoot": "Touche à gauche ou à droite"}.get(kind, "Touche la bonne colonne")
	return {"bar": "Espace, E ou clic", "fish": "Espace, E ou clic : appuyer, tenir", "still": "Flèches gauche et droite", "lift": "Flèches gauche et droite, en alternance", "shoot": "Flèches gauche et droite"}.get(kind, "Les quatre flèches, ou ZQSD") + leave


func _draw_bar(b: Rect2) -> void:
	var middle := b.get_center() + Vector2(0, 14)
	if _round:
		var r := 118.0
		draw_arc(middle, r, 0, TAU, 96, Color(1, 1, 1, 0.16), 26.0, true)
		draw_arc(middle, r, TAU * _zone.x - PI / 2, TAU * (_zone.x + _zone.y) - PI / 2, 32, Color(AMBER, 0.9), 26.0, true)
		var way := Vector2.from_angle(TAU * _at - PI / 2)
		draw_line(middle + way * 24.0, middle + way * (r + 20.0), Color.WHITE, 6.0, true)
		draw_circle(middle, 22.0, Color(0.7, 0.7, 0.78), true, -1.0, true)
	else:
		var wide := b.size.x - 120.0
		var bar := Rect2(middle.x - wide / 2.0, middle.y - 26, wide, 52)
		_pill(bar, Color(1, 1, 1, 0.12))
		_pill(Rect2(bar.position.x + wide * _zone.x, bar.position.y, wide * _zone.y, 52), Color(AMBER, 0.85))
		var x := bar.position.x + wide * _at
		_pill(Rect2(x - 5, bar.position.y - 12, 10, 76), Color.WHITE)
	for k in _need:
		var x := b.get_center().x + (k - (_need - 1) / 2.0) * 34.0
		draw_circle(Vector2(x, b.position.y + 112), 10.0, GREEN if k < _got else Color(1, 1, 1, 0.18), true, -1.0, true)


func _draw_order(b: Rect2) -> void:
	var cook: bool = title == KINDS.cuisine[1]
	var n := _list.size()
	var step := minf(84.0, (b.size.x - 80.0) / n)
	for k in n:
		var at := Vector2(b.get_center().x + (k - (n - 1) / 2.0) * step, b.get_center().y + 4)
		var on := k < _k
		draw_circle(at, step * 0.42, Color(GREEN, 0.35) if on else Color(1, 1, 1, 0.1 if k != _k else 0.24), true, -1.0, true)
		_arrow(at, _list[k], step * 0.3, GREEN if on else LANES[_list[k]])
		_write(at + Vector2(0, step * 0.42 + 22), (FOODS if cook else COLOURS)[_list[k]], 15, Color(1, 1, 1, 0.7))
	var long := n * maxf(0.62, 1.15 - 0.03 * mini(level, 14))
	var wide := b.size.x - 160.0
	_pill(Rect2(b.position.x + 80, b.position.y + 104, wide, 10), Color(1, 1, 1, 0.12))
	_pill(Rect2(b.position.x + 80, b.position.y + 104, maxf(10.0, wide * clampf(_shown / long, 0.0, 1.0)), 10), AMBER if _shown > long * 0.3 else RED)
	_write(Vector2(b.get_center().x, b.position.y + 146), "%s %d sur %d" % ["Commande" if cook else "Motif", mini(_got + _faults + 1, _need), _need], 17, Color(1, 1, 1, 0.8))


func _draw_memory(b: Rect2) -> void:
	var step := minf(150.0, (b.size.x - 60.0) / 4.0)
	for k in 4:
		var at := Vector2(b.get_center().x + (k - 1.5) * step, b.get_center().y + 14)
		var on := _lit == k
		draw_circle(at, step * 0.38, Color(LANES[k], 0.95 if on else 0.22), true, -1.0, true)
		draw_arc(at, step * 0.38, 0, TAU, 48, Color(LANES[k], 0.9), 3.0, true)
		_arrow(at, k, step * 0.18, Color.WHITE if on else Color(1, 1, 1, 0.5))
	_write(Vector2(b.get_center().x, b.position.y + 116), "Regarde..." if _k < 0 else "À toi : %d sur %d" % [_k, _list.size()], 20, AMBER if _k < 0 else GREEN)
	for k in 3:
		draw_circle(Vector2(b.position.x + 34 + k * 24, b.position.y + 34), 7.0, RED if k < _faults else Color(1, 1, 1, 0.15), true, -1.0, true)


func _draw_song(b: Rect2) -> void:
	var step := minf(112.0, (b.size.x - 60.0) / 4.0)
	var top := b.position.y + 92.0
	var line := b.end.y - 104.0
	for k in 4:
		var x := b.get_center().x + (k - 1.5) * step
		draw_rect(Rect2(x - step * 0.46, top, step * 0.92, line - top + 26.0), Color(LANES[k], 0.07 if not _held.has(k) else 0.2))
		draw_arc(Vector2(x, line), 28.0, 0, TAU, 40, Color(LANES[k], 0.9), 3.0, true)
		_arrow(Vector2(x, line), k, 16.0, Color(LANES[k], 0.35))
	for n: Array in _notes:
		var to: float = n[0] - time
		if n[3] == 1 or to > AHEAD or to < -0.3:
			continue
		var at := Vector2(b.get_center().x + (n[1] - 1.5) * step, lerpf(line, top, to / AHEAD))
		draw_circle(at, 25.0, Color(LANES[n[1]], 0.95 if n[3] == 0 else 0.25), true, -1.0, true)
		_arrow(at, n[1], 15.0, Color(0.05, 0.04, 0.07, 0.9))
	var wide := 150.0
	_pill(Rect2(b.position.x + 22, b.position.y + 26, wide, 12), Color(1, 1, 1, 0.12))
	_pill(Rect2(b.position.x + 22, b.position.y + 26, maxf(12.0, wide * _so_far()), 12), GREEN)
	if _combo > 4:
		_write(Vector2(b.end.x - 60, b.position.y + 42), "x %d" % _combo, 22, AMBER)


func _draw_still(b: Rect2) -> void:
	var middle := b.get_center() + Vector2(0, 96)
	var r := 190.0
	draw_arc(middle, r, PI * 1.15, PI * 1.85, 48, Color(RED, 0.5), 18.0, true)
	draw_arc(middle, r, PI * (1.5 - 0.35 * 0.42), PI * (1.5 + 0.35 * 0.42), 32, Color(GREEN, 0.85), 18.0, true)
	var way := Vector2.from_angle(PI * (1.5 + 0.35 * _at))
	draw_line(middle, middle + way * (r + 14.0), Color.WHITE if absf(_at) < 0.42 else RED, 6.0, true)
	draw_circle(middle, 14.0, Color.WHITE, true, -1.0, true)
	_write(middle + Vector2(0, 44), "Tenu : %d %% (il en faut 50)" % int(_so_far() * 100.0), 19, Color(1, 1, 1, 0.8))


func _draw_fish(b: Rect2) -> void:
	var middle := b.get_center()
	var y := middle.y + 6
	var points := PackedVector2Array()
	for k in 40:
		points.append(Vector2(b.position.x + 30 + (b.size.x - 60) * k / 39.0, y + sin(time * 2.0 + k * 0.6) * 4.0))
	draw_polyline(points, Color(0.5, 0.8, 1, 0.7), 3.0, true)
	var bob := Vector2(middle.x + (0.0 if _phase < 2 else sin(time * 5.0) * 60.0 * _pull), y - 6 + (26.0 if _phase == 1 else sin(time * 2.4) * 3.0))
	draw_circle(bob, 13.0, RED, true, -1.0, true)
	draw_circle(bob + Vector2(0, -6), 9.0, Color.WHITE, true, -1.0, true)
	draw_line(bob + Vector2(0, -14), Vector2(b.end.x - 90, b.position.y + 96), Color(1, 1, 1, 0.5), 1.5, true)
	if _phase == 2:
		var wide := b.size.x - 220.0
		for bar: Array in [[y + 60, _tension, RED if _tension > 0.8 or _tension < 0.12 else GREEN, "Fil"], [y + 92, _at, AMBER, "Prise"]]:
			_write(Vector2(b.position.x + 60, bar[0] + 13), bar[3], 17)
			_pill(Rect2(b.position.x + 110, bar[0], wide, 16), Color(1, 1, 1, 0.12))
			_pill(Rect2(b.position.x + 110, bar[0], maxf(16.0, wide * clampf(bar[1], 0.0, 1.0)), 16), bar[2])


func _draw_lift(b: Rect2) -> void:
	var middle := b.get_center()
	var low := b.end.y - 110.0
	var y := lerpf(low, b.position.y + 130.0, _at)
	draw_line(Vector2(middle.x, low + 20), Vector2(middle.x, y), Color(1, 1, 1, 0.12), 60.0)
	_pill(Rect2(middle.x - 190, y - 5, 380, 10), Color(0.8, 0.82, 0.88))
	for side in [-1, 1]:
		for k in 3:
			_pill(Rect2(middle.x + side * (150 + k * 18) - 7, y - 46 + k * 8, 14, 92 - k * 16), [Color("#d8453a"), Color("#3a6ad8"), Color("#e8b84a")][k])
	_write(Vector2(middle.x, b.position.y + 112), "%d / %d" % [_got, _need], 26, AMBER)
	for k: Array in [[LEFT, -1], [RIGHT, 1]]:
		_arrow(Vector2(middle.x + k[1] * 290.0, middle.y + 20), k[0], 26.0, AMBER if _last != k[0] else Color(1, 1, 1, 0.2))


func _draw_shoot(b: Rect2) -> void:
	var f := Rect2(b.position + Vector2(24, 88), b.size - Vector2(48, 176))
	draw_rect(f, Color(0.01, 0.01, 0.05))
	for k in 40:
		var p := Vector2(fposmod(sin(k * 12.9) * 437.5, 1.0), fposmod(cos(k * 7.7) * 913.1 + time * (0.02 + 0.03 * (k % 3)), 1.0))
		draw_rect(Rect2(f.position + p * f.size, Vector2(2, 2)), Color(1, 1, 1, 0.3 + 0.2 * (k % 3)))
	for th: Array in _things:
		var at: Vector2 = f.position + th[0] * f.size
		if f.grow_individual(0, -22, 0, 0).has_point(at):
			draw_rect(Rect2(at - Vector2(20, 13), Vector2(40, 26)), Color(0.75, 0.78, 0.84))
			draw_rect(Rect2(at - Vector2(13, 21), Vector2(26, 9)), Color(0.85, 0.62, 0.3))
			draw_circle(at + Vector2(-8, 0), 3.0, RED)
			draw_circle(at + Vector2(8, 0), 3.0, RED)
	for s: Vector2 in _shots:
		draw_rect(Rect2(f.position + s * f.size - Vector2(2, 8), Vector2(4, 16)), AMBER)
	var me := f.position + Vector2(_at, 0.95) * f.size
	draw_colored_polygon(PackedVector2Array([me + Vector2(0, -20), me + Vector2(18, 10), me + Vector2(-18, 10)]), Color(0.5, 0.9, 1))
	_write(Vector2(f.position.x + 60, b.position.y + 40), "%d / %d" % [_got, _need], 20, AMBER)
	for k in 5:
		draw_circle(Vector2(f.position.x + 10 + k * 18, f.end.y + 14), 5.0, RED if k < _faults else Color(1, 1, 1, 0.2))
