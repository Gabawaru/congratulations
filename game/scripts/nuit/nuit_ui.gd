extends CanvasLayer
# Nuit Blanche screens, built in code: status line, messages, the red "à terre" veil, and the
# panels (a girl, the gallery, the elevator). Panels free the mouse; the game listens to signals.

signal gift_requested(key: String)
signal outfit_requested(key: String)
signal moment_requested(scene_id: String, room: String)
signal floor_requested(index: int)
signal closed

const Model := preload("res://scripts/nuit/nuit_model.gd")

var status: Label
var help: Label
var message: Label
var veil: ColorRect
var panel: PanelContainer
var _message_left := 0.0
var _room := "map_fnop_cuarto"


func _ready() -> void:
	status = _label(Vector2(16, 12), 20)
	help = _label(Vector2(16, 0), 16)
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_top = -34
	message = _label(Vector2.ZERO, 26)
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	message.offset_top = 70
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var cross := _label(Vector2.ZERO, 20)
	cross.text = "+"
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	veil = ColorRect.new()
	veil.color = Color(0.5, 0, 0, 0.45)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.visible = false
	add_child(veil)
	move_child(veil, 0)


func _process(delta: float) -> void:
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			message.text = ""


func _label(at: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	return l


func say(text: String, seconds := 4.0) -> void:
	message.text = text
	_message_left = seconds


func is_open() -> bool:
	return panel != null


func close() -> void:
	if panel != null:
		panel.queue_free()
		panel = null
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		closed.emit()


func _open(title: String) -> VBoxContainer:
	close()
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(560, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 26)
	box.add_child(head)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return box


func _button(box: Container, text: String, action: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.pressed.connect(action)
	box.add_child(b)
	return b


func _text(box: Container, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 520
	box.add_child(l)
	return l


func _scroll(box: Container, height: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, height)
	box.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	return inner


func _room_picker(box: Container) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var l := Label.new()
	l.text = "Lieu : "
	row.add_child(l)
	var pick := OptionButton.new()
	var ids := Model.ROOMS.keys()
	for id in ids:
		pick.add_item(Model.ROOMS[id])
	pick.selected = maxi(ids.find(_room), 0)
	pick.item_selected.connect(func(i): _room = ids[i])
	row.add_child(pick)


func open_girl(key: String, model: RefCounted, line: String) -> void:
	var girl: Dictionary = Model.GIRLS[key]
	var box := _open("%s  —  confiance %d/%d" % [girl.name, model.trust(key), Model.MAX_TRUST])
	_text(box, "« %s »" % line)
	_button(box, "Offrir un cadeau (%d jetons, tu en as %d)" % [Model.GIFT_COST, model.state.tokens],
		func(): gift_requested.emit(key))
	_button(box, "Tenue suivante", func(): outfit_requested.emit(key))
	var open: Array = model.scenes_of(key).filter(model.is_unlocked)
	if open.is_empty():
		var next: Array = model.scenes_of(key)
		_text(box, "Elle ne te fait pas encore assez confiance pour plus (%s)." %
			(model.requirement_text(next[0]) if not next.is_empty() else "—"))
	else:
		_text(box, "« %s »" % girl.invite)
		_room_picker(box)
		var list := _scroll(box, 220)
		for id: String in open:
			var seen: bool = id in model.state.seen
			_button(list, ("Accepter : " if not seen else "Revoir : ") + model.scene_name(id),
				func(): moment_requested.emit(id, _room))
	_button(box, "Pas ce soir", close)


func open_gallery(model: RefCounted) -> void:
	var all: Array = model.all_scenes()
	var box := _open("Galerie  —  %d/%d débloquées" % [model.unlocked_count(), all.size()])
	_room_picker(box)
	var list := _scroll(box, 460)
	for id: String in all:
		if model.is_unlocked(id):
			_button(list, model.scene_name(id), func(): moment_requested.emit(id, _room))
		else:
			_button(list, "???  (%s)" % model.requirement_text(id), func(): pass, false)
	_button(box, "Fermer", close)


func open_floors(model: RefCounted, is_host: bool) -> void:
	var box := _open("Ascenseur")
	if not is_host:
		_text(box, "C'est l'hôte de la partie qui choisit l'étage.")
	for i in Model.FLOORS.size():
		var f: Dictionary = Model.FLOORS[i]
		var label := "%s   (%d traqueurs, jetons x%d)" % [f.name, f.hunters, f.value]
		_button(box, label if i <= model.state.deepest else "%s   — verrouillé" % f.name,
			func(): floor_requested.emit(i), is_host and i <= model.state.deepest)
	_button(box, "Rester au Salon", close)
