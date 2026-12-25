extends Control
# The whole screen but for the sides a phone keeps for itself (notch, rounded corners, gesture bar):
# what must be read or pressed goes in there. As much on the left as on the right, for the phone may
# be turned over. While the keyboard of the phone is up, it rises to keep in sight what is typed.
# On a PC: -- --notch and -- --keyboard try them out.

const ABOVE := 12.0  # between the field and the keyboard

static var pretend := 0.5 if "--keyboard" in OS.get_cmdline_user_args() else 0.0  # share of the screen a keyboard would take

var _raised := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)


func _enter_tree() -> void:
	_fit()


func _process(_delta: float) -> void:
	var raise := 0.0
	var field := get_viewport().gui_get_focus_owner() as LineEdit
	if field != null and is_ancestor_of(field):
		var height := get_window().get_visible_rect().size.y
		var keyboard := maxf(pretend, float(DisplayServer.virtual_keyboard_get_height()) / get_window().size.y) * height
		if keyboard > 0.0:
			raise = maxf(0.0, field.get_global_rect().end.y + _raised + ABOVE - (height - keyboard))
	if absf(raise - _raised) > 0.5:
		_raised = raise
		_fit()


func _fit() -> void:
	var edge := _edges(get_window())
	offset_left = edge.x
	offset_right = -edge.x
	offset_top = -_raised
	offset_bottom = -edge.y - _raised


# At the sides and at the bottom, in the units of the interface.
static func _edges(window: Window) -> Vector2:
	var whole := Vector2(window.size)
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if "--notch" in OS.get_cmdline_user_args():
		safe = Rect2(whole.x * 0.07, 0.0, whole.x * 0.86, whole.y * 0.95)
	elif not OS.has_feature("mobile") or not safe.has_area():
		return Vector2.ZERO
	var shown := window.get_visible_rect().size
	var edge := Vector2(maxf(safe.position.x, whole.x - safe.end.x), whole.y - safe.end.y) * shown / whole
	return edge.clamp(Vector2.ZERO, shown * 0.12)
