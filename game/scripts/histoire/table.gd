extends Control
# What one looks at while playing at the casino: the three reels of the machine, the cards of the twenty-one, the ball
# among the twelve numbers. The host has already decided (doings.gd): this only shows it.

const Style := preload("res://scripts/nuit/style.gd")
const Sound := preload("res://scripts/sound.gd")
const SIGNS := [["FRENNI", Color(0.85, 0.55, 0.3)], ["BOULON", Color(0.6, 0.72, 0.8)], ["PIZZA", Color(0.95, 0.4, 0.25)], ["GRILLE-PAIN", Color(0.8, 0.8, 0.86)], ["JETON", Color(1.0, 0.8, 0.25)], ["NÉON", Color(0.95, 0.4, 0.9)]]
const SUITS := [["pique", Color(0.1, 0.1, 0.13)], ["cœur", Color(0.85, 0.1, 0.2)], ["trèfle", Color(0.1, 0.1, 0.13)], ["carreau", Color(0.85, 0.1, 0.2)]]
const RED := [1, 3, 5, 7, 9, 11]
const TURN := 2.2  # seconds a spin lasts

var story: Node3D
var what := ""
var state := {}  # as doings.gd keeps it: reels / mine, theirs, on / number; "at": when it began (ms); "text"
var _heard := 0


func _process(_delta: float) -> void:
	queue_redraw()


func _since() -> float:
	return (Time.get_ticks_msec() - int(state.get("at", 0))) / 1000.0


func _draw() -> void:
	draw_style_box(_felt(Color(0.05, 0.22, 0.15) if what == "21" else Color(0.16, 0.05, 0.09)), Rect2(Vector2.ZERO, size))
	match what:
		"sous":
			_reels()
		"21":
			_cards()
		"numeros":
			_ball()
	var text: String = state.get("text", "")
	if text != "" and (what == "21" or _since() > TURN):
		_say(text, Vector2(size.x / 2.0, size.y - 14), 20, Style.AMBER)


static func _felt(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(12)
	return s


func _say(text: String, at: Vector2, px: int, color := Color.WHITE) -> void:
	var font := Style.bold()
	draw_string(font, at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _reels() -> void:
	var got: Array = state.get("reels", [0, 0, 0])
	var wide := 176.0
	for k in 3:
		var r := Rect2(size.x / 2.0 - wide * 1.5 + k * wide + 6, 24, wide - 12, 150)
		draw_style_box(_felt(Color(0.96, 0.94, 0.88)), r)
		var stop := TURN * (0.5 + 0.25 * k)
		var turning: bool = state.has("reels") and _since() < stop
		var show: int = (int(_since() * 14.0) + k * 2) % SIGNS.size() if turning else got[k]
		if turning and int(_since() * 14.0) != _heard:
			_heard = int(_since() * 14.0)
			Sound.play("wheel_tick", -16.0)
		var s: Array = SIGNS[show]
		var c := r.get_center() + Vector2(0, -12)
		draw_circle(c, 40, s[1], true, -1.0, true)
		draw_circle(c, 31, (s[1] as Color).lightened(0.25), true, -1.0, true)
		_say((s[0] as String).substr(0, 1), c + Vector2(0, 15), 42, Color(0.12, 0.08, 0.1))
		_say(s[0], Vector2(c.x, r.end.y - 14), 17, Color(0.15, 0.1, 0.12))


func _card(at: Vector2, card: int) -> void:
	var r := Rect2(at, Vector2(58, 80))
	draw_style_box(_felt(Color(0.97, 0.96, 0.92) if card >= 0 else Color(0.55, 0.12, 0.2)), r)
	if card < 0:
		_say("?", r.get_center() + Vector2(0, 10), 28, Color(1, 1, 1, 0.5))
		return
	var suit: Array = SUITS[card / 13]
	var n := card % 13 + 1
	_say({1: "A", 11: "V", 12: "D", 13: "R"}.get(n, str(n)), r.position + Vector2(29, 42), 30, suit[1])
	_say(suit[0], r.position + Vector2(29, 66), 13, suit[1])


# The best a hand is worth: an ace counts for eleven when it can.
static func worth(hand: Array) -> int:
	var sum := 0
	var aces := 0
	for card: int in hand:
		if card < 0:
			continue
		var n := card % 13 + 1
		sum += mini(n, 10)
		aces += 1 if n == 1 else 0
	return sum + 10 if aces > 0 and sum <= 11 else sum


func _cards() -> void:
	var rows := [["Le croupier", state.get("theirs", [])], ["Toi", state.get("mine", [])]]
	for k in 2:
		var hand: Array = rows[k][1]
		var y := 12.0 + k * 92.0
		_say("%s  %s" % [rows[k][0], str(worth(hand)) if not hand.is_empty() else ""], Vector2(88, y + 46), 19, Color(1, 1, 1, 0.85))
		for i in hand.size():
			_card(Vector2(180 + i * minf(64.0, 400.0 / maxi(1, hand.size())), y), hand[i])


func _ball() -> void:
	var on: bool = state.has("number")
	var stop: int = state.get("number", 0)
	var t := clampf(_since() / TURN, 0.0, 1.0)
	var steps := 36 + stop - 1
	var at := int(steps * (1.0 - pow(1.0 - t, 2.4))) % 12 + 1 if on else 0
	if on and t < 1.0 and at != _heard:
		_heard = at
		Sound.play("wheel_tick", -12.0)
	var wide := (size.x - 40.0) / 12.0
	for n in range(1, 13):
		var r := Rect2(20 + (n - 1) * wide + 3, 60, wide - 6, 84)
		var color := Color(0.75, 0.1, 0.16) if n in RED else Color(0.1, 0.1, 0.13)
		draw_style_box(_felt(color if n != at else color.lightened(0.35)), r)
		_say(str(n), r.get_center() + Vector2(0, 9), 26, Color.WHITE)
		if n == at:
			draw_circle(Vector2(r.get_center().x, 42), 11, Color(0.97, 0.97, 0.94), true, -1.0, true)
