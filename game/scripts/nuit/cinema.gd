extends Control
# A scene on screen: two black bands, who speaks, what they say, what one may answer. The story mode shows its scenes
# with it (histoire/story_ui.gd), and so does the tale of the arcade (tale_player.gd).

signal skipped  # by the button, for those who only have their fingers

const HIGH := 0.09  # the bands, as shares of the screen's height
const LOW := 0.225
const SIDE := 0.12  # of its width, on both sides of what is said

const Style := preload("res://scripts/nuit/style.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Sound := preload("res://scripts/sound.gd")

var _bands: Array[ColorRect] = []
var _film := 0.0  # 0: the game, 1: the black bands are in
var _on := false
var _who: Label
var _line: Label
var _said: Label
var _more: Label
var _skip: Button
var _choices: VBoxContainer
var _big: Label  # a title over the picture, or on the black
var _pick := Callable()
var _mouse := Input.MOUSE_MODE_VISIBLE  # as it was before there was something to click


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.theme()
	visible = false
	for low in 2:
		var band := ColorRect.new()
		band.color = Color(0, 0, 0, 1)
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if low == 1 else Control.PRESET_TOP_WIDE)
		add_child(band)
		_bands.append(band)
	var text := VBoxContainer.new()
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.anchor_top = 1.0 - LOW + 0.015
	text.anchor_left = SIDE
	text.anchor_right = 1.0 - SIDE
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_constant_override("separation", 3)
	add_child(text)
	_said = _small(text, 17, Color(1, 1, 1, 0.55))
	_who = Style.title("", 22)
	_who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(_who)
	_line = _small(text, 25, Color.WHITE)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_big = Style.title("", 58)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.anchor_top = 0.22
	_big.anchor_bottom = 0.6
	_big.anchor_left = 0.08
	_big.anchor_right = 0.92
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_big.add_theme_constant_override("outline_size", 14)
	_big.modulate.a = 0.0
	add_child(_big)
	_more = _small(self, 16, Color(1, 1, 1, 0.6))  # over the picture, right above the band
	_more.set_anchors_preset(Control.PRESET_FULL_RECT)
	_more.anchor_left = 0.5
	_more.anchor_top = 0.6
	_more.anchor_bottom = 1.0 - LOW
	_more.offset_right = -20
	_more.offset_bottom = -8
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_more.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_choices = VBoxContainer.new()
	_choices.set_anchors_preset(Control.PRESET_FULL_RECT)
	_choices.anchor_left = 0.52  # beside the face, see film_camera.gd
	_choices.anchor_right = 0.96
	_choices.anchor_top = 0.3
	_choices.anchor_bottom = 1.0 - LOW - 0.03
	_choices.alignment = BoxContainer.ALIGNMENT_END
	_choices.add_theme_constant_override("separation", 9)
	_choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_choices)
	_skip = Button.new()
	_skip.text = "Passer"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		_skip.set_offset(side, -20)
	_skip.offset_top = 14
	_skip.visible = Pad.touch
	_skip.pressed.connect(skipped.emit)
	add_child(_skip)
	resized.connect(_fit)


func _small(box: Control, px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return l


# The black bands come in, or leave.
func film(on: bool) -> void:
	_on = on
	visible = true
	if not on:
		hide_choices()
		hide_line()
		big("")


# A title in the middle of the picture, "": it goes.
func big(text: String) -> void:
	if text == _big.text and _big.modulate.a > 0.0 or text == "" and _big.modulate.a == 0.0:
		return
	if text != "":
		_big.text = text
	if is_inside_tree():
		create_tween().tween_property(_big, "modulate:a", 1.0 if text != "" else 0.0, 0.7)


func show_line(name_of: String, color: Color, text: String, said := "") -> void:
	_who.text = name_of
	_who.visible = name_of != ""
	_who.add_theme_color_override("font_color", color.lightened(0.15))
	_said.text = said
	_said.visible = said != ""
	_line.text = text
	_line.visible_ratio = 0.0
	_fit()
	_more.text = "" if Pad.touch and not Pad.active else "%s : suite     %s : passer" % ["A" if Pad.active else "E", "Start" if Pad.active else "Échap"]


# Words as big as the screen, smaller for a line that would not fit in the band.
func _fit() -> void:
	var px := roundi(clampf(size.y * (0.037 if Pad.touch else 0.0285), 22.0, 64.0))  # a phone is read from farther, for its size
	_big.add_theme_font_size_override("font_size", roundi(size.y * 0.066))
	_who.add_theme_font_size_override("font_size", roundi(px * 0.88))
	_said.add_theme_font_size_override("font_size", roundi(px * 0.7))
	var room := size.y * (LOW - 0.015) - 8.0
	for l: Label in [_who, _said]:
		if l.visible:
			room -= l.get_theme_font("font").get_height(l.get_theme_font_size("font_size")) + 3.0
	var font := _line.get_theme_font("font")
	while px > 13 and _height(font, px) > room:
		px -= 1
	_line.add_theme_font_size_override("font_size", px)


func _height(font: Font, px: int) -> float:
	var all := font.get_multiline_string_size(_line.text, HORIZONTAL_ALIGNMENT_LEFT, size.x * (1.0 - 2.0 * SIDE), px).y
	return all + _line.get_theme_constant("line_spacing") * (all / font.get_height(px) - 1.0)


# All of it at once. note: what is waited for now.
func line_read(note := "") -> void:
	_line.visible_ratio = 1.0
	if note != "":
		_more.text = note


func written() -> bool:
	return _line.visible_ratio >= 1.0


func hide_line() -> void:
	_who.text = ""
	_line.text = ""
	_said.text = ""
	_more.text = ""


# action: what to do with the number of the answer.
func show_choices(texts: Array, action: Callable) -> void:
	hide_choices()
	_pick = action
	_more.text = ""
	for k in texts.size():
		var b := Button.new()
		b.text = "%d.  %s" % [k + 1, texts[k]]
		b.pressed.connect(choose.bind(k))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var dark := StyleBoxFlat.new()
		dark.bg_color = Color(0.05, 0.035, 0.07, 0.86)
		dark.set_corner_radius_all(9)
		dark.set_content_margin_all(12)
		dark.content_margin_left = 18
		b.add_theme_stylebox_override("normal", dark)
		_choices.add_child(b)
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Pad.active:
		_choices.get_child(0).grab_focus()


func choose(k: int) -> void:
	if not _pick.is_valid():
		return
	var act := _pick
	hide_choices()
	Sound.play("choice", -8.0)
	act.call(k)


func hide_choices() -> void:
	if not _pick.is_valid() and _choices.get_child_count() == 0:
		return
	_pick = Callable()
	for b in _choices.get_children():
		_choices.remove_child(b)
		b.queue_free()
	if DisplayServer.window_is_focused():
		Input.mouse_mode = _mouse


func choosing() -> bool:
	return _pick.is_valid()


# A controller picked up while there is a question starts on the first answer.
func focus_first() -> bool:
	if not choosing() or get_viewport().gui_get_focus_owner() != null:
		return false
	_choices.get_child(0).grab_focus()
	return true


# The answers by their numbers. True when it was one.
func number(event: InputEvent) -> bool:
	if not choosing() or not event is InputEventKey or not event.pressed or event.echo:
		return false
	var key: int = event.physical_keycode
	var k := key - (KEY_KP_1 if key >= KEY_KP_1 and key <= KEY_KP_9 else KEY_1)
	if k < 0 or k >= _choices.get_child_count():
		return false
	choose(k)
	return true


func _process(delta: float) -> void:
	_film = move_toward(_film, 1.0 if _on else 0.0, delta * 3.0)
	_bands[0].offset_bottom = size.y * HIGH * _film
	_bands[1].offset_top = -size.y * LOW * _film
	visible = _film > 0.0
	if _line.text != "":
		_line.visible_ratio = minf(1.0, _line.visible_ratio + delta * 52.0 / maxf(1.0, _line.text.length()))
