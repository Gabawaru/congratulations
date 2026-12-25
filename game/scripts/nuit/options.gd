extends RefCounted
# The options of Nuit Blanche (image, look, sound), on the title screen and in the Échap menu.
# Applied at once, kept for the next games (quality.gd).

const Quality := preload("res://scripts/nuit/quality.gd")
const Pad := preload("res://scripts/nuit/pad.gd")


# Adds them to a panel; `changed` is called after each change.
static func fill(box: Container, changed: Callable) -> void:
	_text(box, "Qualité de l'image")
	_picks(box, Quality.NAMES, Quality.choice, func(i: int) -> void:
		Quality.choose(i)
		changed.call())
	_text(box, "« Auto » baisse l'image quand le jeu ralentit et la remonte quand il est fluide.").modulate.a = 0.7
	_slider(box, "Vitesse du regard", 0.3, 2.5, Quality.look, func(v: float) -> void:
		Quality.look = v
		changed.call())
	_slider(box, "Volume", 0.0, 1.0, Quality.volume, func(v: float) -> void:
		Quality.set_volume(v)
		changed.call())
	_slider(box, "Musique", 0.0, 1.0, Quality.music, func(v: float) -> void:
		Quality.set_music(v)
		changed.call())
	_slider(box, "Voix", 0.0, 1.0, Quality.voice, func(v: float) -> void:
		Quality.set_voice(v)
		changed.call())
	_text(box, "Langue des voix (le texte reste en français)")
	_picks(box, Quality.TONGUES.values(), Quality.TONGUES.keys().find(Quality.tongue), func(i: int) -> void:
		Quality.set_tongue(Quality.TONGUES.keys()[i])
		changed.call())
	if (Pad.active or not Input.get_connected_joypads().is_empty()) and not OS.has_feature("android"):  # Godot cannot there
		_text(box, "Vibrations de la manette")
		_picks(box, ["Oui", "Non"], 0 if Pad.shakes else 1, func(i: int) -> void:
			Pad.shakes = i == 0
			Pad.shake(0.4, 0.4, 0.2)
			changed.call())


static func _text(box: Container, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l


# A row of buttons, one of them pressed.
static func _picks(box: Container, names: Array, now: int, pick: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var buttons: Array[Button] = []
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.set_pressed_no_signal(i == now)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			for k in buttons.size():
				buttons[k].set_pressed_no_signal(k == i)
			pick.call(i))
		row.add_child(b)
		buttons.append(b)


static func _slider(box: Container, title: String, low: float, high: float, value: float, change: Callable) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 190
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(200, 40)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(change)
	row.add_child(slider)
