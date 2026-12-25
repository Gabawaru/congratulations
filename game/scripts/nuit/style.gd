extends RefCounted
# The look of every screen of Nuit Blanche: dark glass, amber accents, buttons a thumb can hit on a
# phone. Give theme() to the topmost Control of a screen.

const TouchControls := preload("res://scripts/nuit/touch_controls.gd")
const AMBER := Color(1, 0.78, 0.25)
const RED := Color(1, 0.35, 0.38)
const INK := Color(0.04, 0.03, 0.055)

static var _theme: Theme
static var _bold: FontVariation


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var touch := TouchControls.wanted()
	var t := Theme.new()
	t.default_font_size = 21 if touch else 18
	var tall := 13.0 if touch else 8.0
	var normal := _box(Color(1, 1, 1, 0.075), tall)
	var over := _box(Color(AMBER, 0.22), tall)
	var down := _box(Color(AMBER, 0.38), tall)
	var off := _box(Color(1, 1, 1, 0.03), tall)
	var focus := _box(Color(AMBER, 0.12), tall)
	focus.border_color = AMBER
	focus.set_border_width_all(2)
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, normal)
		t.set_stylebox("hover", kind, over)
		t.set_stylebox("pressed", kind, down)
		t.set_stylebox("hover_pressed", kind, down)
		t.set_stylebox("disabled", kind, off)
		t.set_stylebox("focus", kind, focus)
		t.set_color("font_color", kind, Color(1, 1, 1, 0.92))
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, AMBER.lightened(0.45))
		t.set_color("font_hover_pressed_color", kind, AMBER.lightened(0.45))
		t.set_color("font_focus_color", kind, Color.WHITE)
		t.set_color("font_disabled_color", kind, Color(1, 1, 1, 0.34))
	var bare := _box(Color(1, 1, 1, 0.0), tall)
	bare.content_margin_left = 4
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "CheckBox", bare)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(state, "CheckBox", Color(1, 1, 1, 0.92))
	t.set_stylebox("focus", "CheckBox", focus)
	var panel := _box(Color(INK, 0.95), 0.0, 14)
	panel.set_content_margin_all(0)
	panel.border_color = Color(1, 1, 1, 0.09)
	panel.set_border_width_all(1)
	panel.shadow_color = Color(0, 0, 0, 0.5)
	panel.shadow_size = 18
	t.set_stylebox("panel", "PanelContainer", panel)
	var list := _box(INK.lightened(0.06), 6.0, 8)
	list.border_color = Color(1, 1, 1, 0.12)
	list.set_border_width_all(1)
	t.set_stylebox("panel", "PopupMenu", list)
	t.set_stylebox("hover", "PopupMenu", _box(Color(AMBER, 0.28), 2.0, 4))
	t.set_constant("v_separation", "PopupMenu", 16 if touch else 8)
	t.set_font_size("font_size", "PopupMenu", t.default_font_size)
	var edit := _box(Color(0, 0, 0, 0.45), tall)
	edit.border_color = Color(1, 1, 1, 0.16)
	edit.set_border_width_all(1)
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", focus)
	var rail := _box(Color(1, 1, 1, 0.14), 3.0, 4)
	var full := _box(Color(AMBER, 0.75), 3.0, 4)
	t.set_stylebox("slider", "HSlider", rail)
	t.set_stylebox("grabber_area", "HSlider", full)
	t.set_stylebox("grabber_area_highlight", "HSlider", full)
	var knob := _disc(30 if touch else 20)
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(state, "HSlider", knob)
	var bar := _box(Color(1, 1, 1, 0.0), 0.0, 4)
	bar.content_margin_left = 5 if touch else 4
	bar.content_margin_right = 5 if touch else 4
	t.set_stylebox("scroll", "VScrollBar", bar)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", _box(Color(1, 1, 1, 0.22), 0.0, 4))
	_theme = t
	return t


# Heavier letters, a little apart: titles.
static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.9
		_bold.spacing_glyph = 2
	return _bold


# A title, over whatever is behind.
static func title(text: String, size: int, color := AMBER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", bold())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 10)
	return l


static func _box(color: Color, up_down: float, radius := 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = up_down
	box.content_margin_bottom = up_down
	return box


static func _disc(size: int) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var middle := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - middle, y - middle).length()
			image.set_pixel(x, y, Color(AMBER.lightened(0.25), clampf(size / 2.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)
