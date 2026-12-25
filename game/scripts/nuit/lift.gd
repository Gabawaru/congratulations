extends CanvasLayer
# What is on screen from one place to the next: the doors of the elevator close on the last picture,
# a card shows where the player is going (its picture, how the night ended or what waits there, a
# tip, how far the loading is), and the doors open on the new place. The card stays a moment even
# when everything is ready, long enough to be read; any key, button or finger goes past it.

const Style := preload("res://scripts/nuit/style.gd")
const SafeArea := preload("res://scripts/nuit/safe_area.gd")
const PICTURES := "res://assets/baked/pictures/%s.webp"
const SHUT := 0.24  # seconds the doors take to close...
const OPEN := 0.5  # ...and to open
const WAIT := 2.5  # seconds of loading after which it says what it is doing
const TONES := {"down": Color(1, 0.78, 0.25), "up": Color(1, 0.78, 0.25), "won": Color(0.55, 1, 0.6), "lost": Color(1, 0.3, 0.32)}

var _steel: GradientTexture2D
var _root: Control
var _frozen: TextureRect  # the last picture of the place left behind
var _doors: Control
var _card: Control
var _picture: TextureRect
var _sign: Control
var _title: Label
var _text: Label
var _facts: Label
var _tip: Label
var _note: Label
var _bar: ColorRect
var _closed := 0.0  # 0: doors open, 1: shut
var _goal := 0.0
var _shown := 0.0  # seconds the card has been there
var _least := 0.0
var _share := 0.0
var _drawn := 0.0
var _tone := "up"
var _level := ""  # what the sign says
var _wanted := ""  # the picture asked last


func _init() -> void:
	layer = 20  # over the touch buttons too
	visible = false
	_root = _full(Control.new(), self)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = Style.theme()
	_frozen = _full(TextureRect.new(), _root)
	_frozen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frozen.stretch_mode = TextureRect.STRETCH_SCALE
	var light := Gradient.new()
	light.offsets = PackedFloat32Array([0.0, 0.22, 0.3, 0.55, 1.0])
	light.colors = PackedColorArray([Color(0.10, 0.10, 0.12), Color(0.19, 0.19, 0.22), Color(0.25, 0.25, 0.28), Color(0.15, 0.15, 0.18), Color(0.07, 0.07, 0.09)])
	_steel = GradientTexture2D.new()
	_steel.gradient = light
	_steel.fill_from = Vector2(0, 0)
	_steel.fill_to = Vector2(0.35, 1)
	_steel.width = 128
	_steel.height = 128
	_doors = _full(Control.new(), _root)
	_doors.draw.connect(_draw_doors)
	_card = _full(Control.new(), _root)
	_card.clip_contents = true
	_picture = _full(TextureRect.new(), _card)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	for fall: Array in [[Vector2(0, 1), Vector2(0, 0.15), 0.96], [Vector2(0, 0), Vector2(0.85, 0), 0.75]]:
		var dark := Gradient.new()
		dark.set_color(0, Color(0.012, 0.008, 0.02, fall[2]))
		dark.set_color(1, Color(0.012, 0.008, 0.02, 0.0))
		var ramp := GradientTexture2D.new()
		ramp.gradient = dark
		ramp.fill_from = fall[0]
		ramp.fill_to = fall[1]
		ramp.width = 64
		ramp.height = 64
		var shade: TextureRect = _full(TextureRect.new(), _card)
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.texture = ramp
	var safe := SafeArea.new()
	_card.add_child(safe)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 56)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(box)
	_sign = Control.new()
	_sign.custom_minimum_size = Vector2(132, 54)
	_sign.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_sign.draw.connect(_draw_sign)
	box.add_child(_sign)
	_title = Style.title("", 54, Color.WHITE)
	_line(box, _title, 0)
	_text = _line(box, Label.new(), 23)
	_facts = _line(box, Label.new(), 19)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	box.add_child(gap)
	_tip = _line(box, Label.new(), 19)
	_tip.modulate.a = 0.72
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 16)
	_note.modulate.a = 0.6
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 22)
	_note.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_note.grow_vertical = Control.GROW_DIRECTION_BEGIN
	safe.add_child(_note)
	_bar = ColorRect.new()
	_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_top = -5
	_card.add_child(_bar)


static func _full(c: Control, parent: Node) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


static func _line(box: Container, label: Label, size: int) -> Label:
	if size > 0:
		label.add_theme_font_size_override("font_size", size)
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		label.add_theme_constant_override("shadow_outline_size", 6)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	return label


# card: {title, text, facts, tip, picture (a file of PICTURES), sign, tone (see TONES), least: seconds}
func shut(card: Dictionary) -> void:
	_tone = card.get("tone", "up")
	_level = card.get("sign", "")
	_title.text = card.get("title", "")
	_text.text = card.get("text", "")
	_facts.text = card.get("facts", "")
	_tip.text = card.get("tip", "")
	for label: Label in [_text, _facts, _tip]:
		label.visible = label.text != ""
	_sign.visible = _level != ""
	_facts.add_theme_color_override("font_color", TONES[_tone].lerp(Color.WHITE, 0.25))
	_title.add_theme_color_override("font_color", Color.WHITE if _tone in ["down", "up"] else TONES[_tone].lerp(Color.WHITE, 0.35))
	_bar.color = TONES[_tone]
	_least = card.get("least", 0.0) if can_wait() else 0.0
	_note.text = ""
	_shown = 0.0
	_share = 0.0
	_drawn = 0.0
	_show_picture(card.get("picture", ""))
	if not visible:  # else the doors are still shut
		_closed = 0.0
		_card.modulate.a = 0.0
		_frozen.texture = _last_picture()
		_frozen.modulate = Color(1, 0.45, 0.45) if _tone == "lost" else Color.WHITE
		_frozen.visible = true
	_goal = 1.0
	visible = true
	if not can_wait():
		_closed = 1.0
	_place()


# Nobody reads in the tests.
static func can_wait() -> bool:
	return DisplayServer.get_name() != "headless"


# note: what is being done, for those who wait (see WAIT).
func progress(share: float, note := "") -> void:
	_share = maxf(_share, share)
	if note != "":
		_note.text = note


# The card is there, or on its way: what is touched now is not meant for what is behind it.
func covers() -> bool:
	return visible and _goal > 0.5


# The doors hide everything: what happens behind them is not seen.
func is_shut() -> bool:
	return visible and _closed >= 1.0


# Seconds before the doors may open.
func left() -> float:
	return maxf(0.0, _least - _shown)


func open() -> void:
	_share = 1.0
	_goal = 0.0
	_frozen.visible = false
	_frozen.texture = null
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not covers():
		return
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch) \
			and event.is_pressed() and not event.is_echo()
	if pressed and _shown > 0.3:
		_least = 0.0
	if not event is InputEventScreenTouch and not event is InputEventScreenDrag and pressed:
		get_viewport().set_input_as_handled()  # the touch buttons must see every finger that lifts


func _process(delta: float) -> void:
	if not visible:
		return
	delta = minf(delta, 0.05)  # a frame that took long does not skip the movement
	_closed = move_toward(_closed, _goal, delta / (SHUT if _goal > 0.5 else OPEN))
	if _goal > 0.5:
		_root.mouse_filter = Control.MOUSE_FILTER_STOP
		if _closed >= 1.0:
			_shown += delta
			_frozen.visible = false
			_card.modulate.a = move_toward(_card.modulate.a, 1.0, delta * 7.0)
	else:
		_card.modulate.a = move_toward(_card.modulate.a, 0.0, delta * 8.0)
		if _closed <= 0.0:
			visible = false
			_picture.texture = null
	_place()


func _place() -> void:
	_drawn = lerpf(_drawn, _share, 0.25)
	_note.visible = _shown > WAIT and _share < 1.0
	_bar.anchor_right = _drawn
	_bar.offset_right = 0
	_picture.pivot_offset = _picture.size / 2.0
	_picture.scale = Vector2.ONE * (1.02 + 0.012 * minf(_shown, 8.0))
	_doors.queue_redraw()
	_sign.queue_redraw()


func _last_picture() -> Texture2D:
	if not can_wait() or not is_inside_tree():
		return null
	var image := get_viewport().get_texture().get_image()
	return ImageTexture.create_from_image(image) if image != null and not image.is_empty() else null


func _show_picture(name: String) -> void:
	_picture.texture = null
	_wanted = name
	if name == "" or not FileAccess.file_exists(PICTURES % name):
		return
	fetch(name, self)


# Reads a picture in another thread, then calls to._hang(name, image). The game may be over by then: only a number is kept.
static func fetch(name: String, to: Node) -> void:
	WorkerThreadPool.add_task(_read.bind(to.get_instance_id(), name))


static func _read(id: int, name: String) -> void:
	var image := Image.new()
	if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(PICTURES % name)) == OK:
		_give.call_deferred(id, name, image)


static func _give(id: int, name: String, image: Image) -> void:
	var to: Node = instance_from_id(id)
	if to != null and not to.is_queued_for_deletion():
		to._hang(name, image)


func _hang(name: String, image: Image) -> void:
	if name != _wanted or not visible:
		return
	_picture.texture = ImageTexture.create_from_image(image)
	_picture.modulate.a = 0.0
	create_tween().tween_property(_picture, "modulate:a", 1.0, 0.2)


# Two panels of dark steel that meet in the middle, quicker at the start and softer at the end.
func _draw_doors() -> void:
	var size := _doors.size
	var half := size.x / 2.0
	var away := half * pow(1.0 - _closed, 1.7)
	var tone: Color = TONES[_tone]
	for side in 2:
		var x: float = -away if side == 0 else half + away
		_doors.draw_texture_rect(_steel, Rect2(x, 0, half, size.y), false, Color.WHITE if _tone != "lost" else Color(1, 0.72, 0.72))
		for edge: float in [0.08, 0.92]:
			_doors.draw_line(Vector2(x + half * edge, size.y * 0.06), Vector2(x + half * edge, size.y * 0.94), Color(0, 0, 0, 0.5), 3.0)
			_doors.draw_line(Vector2(x + half * edge + 3, size.y * 0.06), Vector2(x + half * edge + 3, size.y * 0.94), Color(1, 1, 1, 0.05), 1.5)
		for y: float in [0.06, 0.5, 0.94]:
			_doors.draw_line(Vector2(x + half * 0.08, size.y * y), Vector2(x + half * 0.92, size.y * y), Color(0, 0, 0, 0.5), 3.0)
		var seam: float = x + half if side == 0 else x
		_doors.draw_line(Vector2(seam, 0), Vector2(seam, size.y), Color(tone, 0.5 if _closed < 1.0 else 0.18), 4.0)


# The floor the elevator goes to, on its little lit sign: an arrow that runs, and a number.
func _draw_sign() -> void:
	var size := _sign.size
	var tone: Color = TONES[_tone]
	_sign.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.72))
	_sign.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.14), false, 1.5)
	var down := _tone == "down"
	var run := fmod(_shown * 1.6, 1.0)
	for k in 3:
		var glow := 0.25 + 0.75 * maxf(0.0, 1.0 - absf(run * 3.0 - k))
		var y := size.y * (0.27 + 0.2 * (k if down else 2 - k))
		var tip := 7.0 if down else -7.0
		_sign.draw_polyline(PackedVector2Array([Vector2(16, y), Vector2(28, y + tip), Vector2(40, y)]), Color(tone, glow), 3.5, true)
	var font := Style.bold()
	_sign.draw_string(font, Vector2(50, size.y * 0.5 + 12), _level, HORIZONTAL_ALIGNMENT_CENTER, size.x - 58, 32, tone)
