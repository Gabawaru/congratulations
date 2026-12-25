extends CanvasLayer
# Nuit Blanche screens, built in code: status line, messages, what E does here (prompt), the red
# "à terre" veil, the edges that redden when a hunter is after the player, the elevator between two
# places (lift.gd), and the panels (a girl, the gallery, the elevator, the Échap menu, the options). Panels
# free the mouse; the game listens to signals.

signal gift_requested(key: String)
signal outfit_requested(key: String)
signal colour_requested(key: String)
signal spin_requested
signal wear_requested(prize: Dictionary)
signal moment_requested(scene_id: String, room: String)
signal floor_requested(index: int)
signal difficulty_requested(index: int)
signal options_changed
signal unstuck_requested
signal dance_requested(key: String)
signal chat_sent(text: String)
signal menu_requested
signal quit_requested
signal closed
signal options_opened
signal scene_requested(id: String)  # one of the arcade's story, to see it again

const Tale := preload("res://scripts/nuit/tale.gd")

const Model := preload("res://scripts/nuit/nuit_model.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Options := preload("res://scripts/nuit/options.gd")
const Style := preload("res://scripts/nuit/style.gd")
const Lift := preload("res://scripts/nuit/lift.gd")
const TouchControls := preload("res://scripts/nuit/touch_controls.gd")
const SafeArea := preload("res://scripts/nuit/safe_area.gd")
const TIPS := [
	"Aucun traqueur ne sait ouvrir une porte fermée : il tape dessus, puis il s'en va.",
	"Un traqueur enfermé trop longtemps ressort ailleurs, par les conduits.",
	"Le bouton à côté d'un rideau de fer le ferme et l'ouvre. Rouge : fermé. Vert : ouvert.",
	"Une pression sur la lampe éblouit tous les traqueurs devant toi. En Hardcore, il faut la tenir braquée.",
	"Lampe éteinte, les traqueurs te voient de bien moins loin.",
	"Courir s'entend. Marcher, non.",
	"À bout de souffle, tu ne peux plus courir avant d'avoir récupéré un peu.",
	"La fille perdue appelle à l'aide quand tu approches.",
	"Les piles vertes rechargent ta lampe. Les jetons jaunes paient les cadeaux et la roulette du Salon.",
	"La roulette du Salon fait gagner des tenues et des couleurs : 12 cases, toutes aussi probables.",
	"Tu peux remonter sans la fille : tu gardes les jetons, mais elle reste en bas.",
	"À plusieurs, un joueur à terre se relève. Personne debout : la nuit est perdue.",
	"Un traqueur qui te perd de vue va voir là où tu étais.",
]
const HOLD_DELAY := 0.35  # a direction held this long on a controller goes on through the list...
const HOLD_STEP := 0.07  # ...one button this often

var status: Label
var help: Label
var message: Label
var prompt: Label
var veil: ColorRect
var danger: TextureRect
var panel: PanelContainer
var chat_log: Label
var bars: HBoxContainer  # stamina and battery, in the basements
var _cross: Label
var _safe: Control  # holds what is read or pressed, away from the notch of a phone
var _stamina: ProgressBar
var _battery: ProgressBar
var _chat_edit: LineEdit
var _chat_lines: Array = []  # [text, seconds left]
var _message_left := 0.0
var _room := "map_fnop_cuarto"
var _held := 0.0  # seconds a controller's direction has been held in a panel
var lift: CanvasLayer  # the screen shown from one place to the next
static var _tips: Array = []  # those not shown yet
var _first: Button  # where a controller starts in the open panel, when it is not its first button
var _wheel := {}  # the parts of the wheel's panel, while it is open: {said, spin, wear, prize}
var _card: PanelContainer  # the page of the notebook that was just found


func _ready() -> void:
	_safe = SafeArea.new()
	add_child(_safe)
	status = _label(Vector2(12, 10), 19)
	_pill(status, 0.42)
	help = _label(Vector2(16, 0), 16)
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_top = -34
	message = _label(Vector2.ZERO, 26)
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	message.offset_top = 112 if Pad.touch else 62  # under the touch buttons
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pill(message, 0.5)
	_cross = _label(Vector2.ZERO, 20)
	_cross.text = "+"
	_cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt = _label(Vector2.ZERO, 24)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_top = -122
	prompt.offset_bottom = -78
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	_pill(prompt, 0.62, Color(1, 0.8, 0.35, 0.55))
	chat_log = _label(Vector2.ZERO, 18)
	chat_log.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	chat_log.offset_top = -260
	chat_log.offset_bottom = -80
	chat_log.offset_left = 16
	chat_log.offset_right = 760
	chat_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	chat_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_edit = LineEdit.new()
	_chat_edit.theme = Style.theme()
	_chat_edit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_chat_edit.offset_top = -76
	_chat_edit.offset_bottom = -44
	_chat_edit.offset_left = 16
	_chat_edit.offset_right = 600
	_chat_edit.max_length = 120
	_chat_edit.placeholder_text = "Message aux autres joueurs (%s : annuler)" % (
		"touche ailleurs" if TouchControls.wanted() else "Entrée : envoyer, Échap")
	_chat_edit.visible = false
	_chat_edit.text_submitted.connect(func(text: String):
		close_chat()
		chat_sent.emit(text))
	_safe.add_child(_chat_edit)
	bars = HBoxContainer.new()
	bars.add_theme_constant_override("separation", 14)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.visible = false
	_safe.add_child(bars)
	_stamina = _bar("Endurance")
	_battery = _bar("Pile")
	bars.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bars.offset_left = -217
	bars.offset_right = 217
	bars.offset_top = -66
	bars.offset_bottom = -44
	veil = ColorRect.new()
	veil.color = Color(0.5, 0, 0, 0.45)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.visible = false
	add_child(veil)
	move_child(veil, 0)
	danger = TextureRect.new()
	var fade := Gradient.new()
	fade.set_color(0, Color(0.6, 0, 0, 0))
	fade.set_offset(0, 0.45)
	fade.set_color(1, Color(0.55, 0, 0.02, 0.85))
	var ring := GradientTexture2D.new()
	ring.gradient = fade
	ring.fill = GradientTexture2D.FILL_RADIAL
	ring.fill_from = Vector2(0.5, 0.5)
	ring.fill_to = Vector2(1.0, 1.0)
	ring.width = 128
	ring.height = 72
	danger.texture = ring
	danger.stretch_mode = TextureRect.STRETCH_SCALE
	danger.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	danger.visible = false
	add_child(danger)
	move_child(danger, 0)
	lift = Lift.new()
	add_child(lift)


# 0: nobody is after the player; 1: right behind.
func set_danger(share: float) -> void:
	danger.visible = share > 0.02
	danger.modulate.a = share


# From one place to the next: see lift.gd. card: what it says.
func show_loading(card: Dictionary) -> void:
	if not card.has("tip"):
		card.tip = "Astuce : " + _next_tip()
	lift.shut(card)


# note: said only to those for whom it takes long.
func set_loading(share: float, note := "") -> void:
	lift.progress(share, note)


# Seconds the card is still to be read.
func loading_left() -> float:
	return lift.left()


func hide_loading() -> void:
	if lift.visible:
		lift.open()


# All of them before any comes back.
func _next_tip() -> String:
	if _tips.is_empty():
		_tips = TIPS.duplicate()
		_tips.shuffle()
	return _tips.pop_back()


func _bar(title: String) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(210, 22)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in ["background", "fill"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0, 0, 0, 0.55)
		box.set_corner_radius_all(6)
		bar.add_theme_stylebox_override(part, box)
	var tag := Label.new()
	tag.text = title
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 5)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(tag)
	tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bars.add_child(bar)
	return bar


# Stamina turns red when the player is out of breath, the battery when it runs low.
func set_bars(shown: bool, stamina: float, out_of_breath: bool, battery: float) -> void:
	bars.visible = shown
	_stamina.value = stamina
	_battery.value = battery
	_paint(_stamina, Color(0.85, 0.25, 0.2, 0.9) if out_of_breath else Color(0.3, 0.75, 0.4, 0.9))
	_paint(_battery, Color(0.85, 0.25, 0.2, 0.9) if battery < 20.0 else Color(0.85, 0.7, 0.2, 0.9))


func _paint(bar: ProgressBar, color: Color) -> void:
	var box: StyleBoxFlat = bar.get_theme_stylebox("fill")
	if box.bg_color != color:
		box.bg_color = color


func _process(delta: float) -> void:
	_go_on_while_held(delta)
	for l: Label in [status, message, prompt]:
		l.visible = l.text != ""  # no empty box
	_cross.visible = panel == null
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			message.text = ""
	if not _chat_lines.is_empty():
		for line: Array in _chat_lines:
			line[1] -= delta
		var before := _chat_lines.size()
		_chat_lines = _chat_lines.filter(func(line): return line[1] > 0.0 or chat_open())
		if _chat_lines.size() != before:
			_show_chat()


func add_chat(who: String, text: String) -> void:
	_chat_lines.append(["%s : %s" % [who, text], 15.0])
	_chat_lines = _chat_lines.slice(-6)
	_show_chat()


func _show_chat() -> void:
	chat_log.text = "\n".join(_chat_lines.map(func(line): return line[0]))


func open_chat() -> void:
	_chat_edit.text = ""
	_chat_edit.visible = true
	_chat_edit.grab_focus()
	for line: Array in _chat_lines:
		line[1] = maxf(line[1], 5.0)


func chat_open() -> bool:
	return _chat_edit != null and _chat_edit.visible


# On a phone, a finger beside the chat's box closes it (an iPhone has no key for that).
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and chat_open() and not _chat_edit.get_global_rect().has_point(event.position):
		close_chat()
		chat_sent.emit("")
		get_viewport().set_input_as_handled()


func close_chat() -> void:
	_chat_edit.release_focus()
	_chat_edit.visible = false


func _label(at: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	_safe.add_child(l)
	return l


# A dark rounded box behind a text, for it to be read over any decor.
func _pill(l: Label, dark: float, edge := Color.TRANSPARENT) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.035, 0.07, dark)
	box.set_corner_radius_all(12)
	box.set_border_width_all(2 if edge.a > 0.0 else 0)
	box.border_color = edge
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 7
	l.add_theme_stylebox_override("normal", box)
	l.add_theme_constant_override("outline_size", 3)


func say(text: String, seconds := 4.0) -> void:
	message.text = text
	_message_left = seconds


# During a scene of the story, nothing of the game is on the screen.
func hide_hud(hidden: bool) -> void:
	_safe.visible = not hidden


# A page that was just found, on the side for a while: the game goes on. It is kept in the notebook.
func show_page(title: String, text: String, seconds := 12.0) -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = _paper(title, text, 360.0)
	_card.position = Vector2(18, 168 if Pad.touch else 118)  # under the message
	_card.rotation = -0.012
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_card)
	var fade := _card.create_tween()
	fade.tween_property(_card, "modulate:a", 1.0, 0.3).from(0.0)
	fade.tween_interval(seconds)
	fade.tween_property(_card, "modulate:a", 0.0, 0.8)
	fade.tween_callback(_card.queue_free)


# Ink on a page of the pad.
func _paper(title: String, text: String, width: float) -> PanelContainer:
	var sheet := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.96, 0.91, 0.76, 0.97)
	look.border_color = Color(0.6, 0.17, 0.15)
	look.border_width_top = 7
	look.set_corner_radius_all(3)
	look.set_content_margin_all(16)
	look.shadow_color = Color(0, 0, 0, 0.45)
	look.shadow_size = 10
	sheet.add_theme_stylebox_override("panel", look)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	sheet.add_child(box)
	for part: Array in [[title, 16, Color(0.6, 0.17, 0.15)], [text, 20, Color(0.13, 0.12, 0.2)]]:
		var l := Label.new()
		l.text = part[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", part[1])
		l.add_theme_color_override("font_color", part[2])
		box.add_child(l)
	return sheet


func is_open() -> bool:
	return panel != null


func close() -> void:
	if panel != null:
		panel.queue_free()
		panel = null
		if DisplayServer.window_is_focused():  # else a click will take it, when the player comes back
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		closed.emit()


func _open(title: String) -> VBoxContainer:
	close()
	_first = null
	panel = PanelContainer.new()
	panel.theme = Style.theme()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(560, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	box.add_child(Style.title(title, 27))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Pad.active:
		focus_first.call_deferred()  # once the caller has added the panel's buttons
	return box


# A controller moves from button to button starting from the focused one: the panel's first. False
# when there is none.
func focus_first() -> bool:
	if panel == null:
		return false
	if _first != null and is_instance_valid(_first) and not _first.disabled:
		_first.grab_focus()
		return true
	for b: Button in panel.find_children("*", "Button", true, false):
		if not b.disabled and b.is_visible_in_tree():
			b.grab_focus()
			return true
	return false


# Godot moves by one button per press of the D-pad or the stick: held, they go on through the list
# (the gallery has 58 entries). An open drop-down list does it by itself.
func _go_on_while_held(delta: float) -> void:
	var way := Pad.held() if panel != null else 0
	var from := get_viewport().gui_get_focus_owner()
	if way == 0 or from == null or (from is OptionButton and from.get_popup().visible):
		_held = 0.0
		return
	_held += delta
	if _held >= HOLD_DELAY + HOLD_STEP:
		_held -= HOLD_STEP
		var next := from.find_valid_focus_neighbor(SIDE_BOTTOM if way > 0 else SIDE_TOP)
		if next != null:
			next.grab_focus()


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


func _scroll(box: Container, height: float, width := 520.0) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width, height)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true  # a controller going down the list scrolls it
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
	_button(box, "Couleur suivante", func(): colour_requested.emit(key))
	_text(box, "Gagné pour elle à la roulette : %d sur %d" % [model.won_count(key), Model.Wardrobe.count(key)]).modulate.a = 0.7
	_button(box, "Danse pour moi", func():
		close()
		dance_requested.emit(key))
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


# The wheel is on the left of the screen (its own camera shows it), what one does with it on the right.
func open_wheel(model: RefCounted, turning: bool) -> void:
	var box := _open("Roulette")
	panel.custom_minimum_size.x = 0
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -36
	_text(box, "12 cases, toutes aussi probables. Des tenues, des couleurs pour chaque fille, des jetons.").custom_minimum_size.x = 330
	var said := _text(box, "")
	said.custom_minimum_size = Vector2(330, 84)
	said.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	var turn := _button(box, "Tourner (%d jetons)" % Model.SPIN_COST, func(): spin_requested.emit())
	var wear := _button(box, "Lui mettre tout de suite", func():
		wear_requested.emit(_wheel.prize)
		_wheel.wear.visible = false
		focus_first())
	wear.visible = false
	_button(box, "S'éloigner", close)
	_wheel = {"said": said, "spin": turn, "wear": wear, "prize": {}, "tokens": model.state.tokens}
	if turning:
		wheel_turns()
	else:
		_wheel_ready(model, "")


func at_wheel() -> bool:
	return is_open() and not _wheel.is_empty() and is_instance_valid(_wheel.said)


func wheel_turns() -> void:
	if at_wheel():
		_wheel.said.text = "Ça tourne..."
		_wheel.spin.disabled = true
		_wheel.wear.visible = false


func wheel_stops(who: String, prize: Dictionary, model: RefCounted) -> void:
	_wheel.prize = prize
	_wheel.wear.visible = prize.has("girl") and model.is_rescued(prize.girl)
	var what: String = "%s a gagné : %s." % [who, Model.prize_name(prize)]
	if prize.has("girl") and not model.is_rescued(prize.girl):
		what += " Elle est encore perdue en bas : ça l'attend."
	_wheel_ready(model, what)


func _wheel_ready(model: RefCounted, what: String) -> void:
	_wheel.said.text = "%s\nTu as %d jetons." % [what, model.state.tokens] if what != "" else "Tu as %d jetons." % model.state.tokens
	if model.state.tokens < Model.SPIN_COST:
		_wheel.said.text += " Il en faut %d : il y en a dans les sous-sols." % Model.SPIN_COST
	_wheel.spin.disabled = model.state.tokens < Model.SPIN_COST
	if Pad.active:
		focus_first.call_deferred()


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


# What was found of the notebook, and the scenes already seen.
func open_notebook(model: RefCounted) -> void:
	var pages: Array = model.state.pages.duplicate()
	pages.sort()
	var box := _open("Carnet et souvenirs  —  %d pages sur %d" % [pages.size(), Tale.PAGES.size()])
	var list := _scroll(box, 430, 560.0)
	if pages.is_empty():
		_text(list, "Le carnet de J., qui gardait avant toi, est éparpillé dans les sous-sols : trois pages par étage, une à la fois.").modulate.a = 0.8
	for page: int in pages:
		_button(list, "%s   —   %s" % [Tale.page_title(page), Model.FLOORS[page / Tale.PAGES_EACH].name], _read_page.bind(model, page)).alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not model.state.told.is_empty():
		_text(list, "Revoir une scène").add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	for id: String in model.state.told:
		_button(list, Tale.title(id), func(): scene_requested.emit(id)).alignment = HORIZONTAL_ALIGNMENT_LEFT
	_button(box, "Fermer", close)
	options_opened.emit()  # the menu it was opened from has just closed


func _read_page(model: RefCounted, page: int) -> void:
	var pages: Array = model.state.pages.duplicate()
	pages.sort()
	var at := pages.find(page)
	var box := _open("Carnet de J.")
	box.add_child(_paper(Tale.page_title(page), Tale.PAGES[page], 500.0))
	if at + 1 < pages.size():
		_button(box, "Page suivante", _read_page.bind(model, pages[at + 1]))
	_button(box, "Tout le carnet", open_notebook.bind(model))
	_button(box, "Fermer", close)
	options_opened.emit()


# Something to say yes or no to.
func open_question(title: String, text: String, yes: String, action: Callable, no := "Rester ici") -> void:
	var box := _open(title)
	_text(box, text)
	_button(box, yes, func():
		close()
		action.call())
	_button(box, no, close)
	options_opened.emit()


# The elevator: how hard the night will be, then where to go.
func open_floors(model: RefCounted, is_host: bool) -> void:
	var box := _open("Ascenseur")
	if not is_host:
		_text(box, "C'est l'hôte de la partie qui choisit l'étage et la difficulté.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var about := _text(box, "")
	about.custom_minimum_size.y = 46
	about.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	var list := _scroll(box, 330, 610.0)
	var floors: Array[Button] = []
	for i in Model.FLOORS.size():
		floors.append(_button(list, "", func(): floor_requested.emit(i), is_host and i <= model.state.deepest))
		floors[i].alignment = HORIZONTAL_ALIGNMENT_LEFT
	_first = floors[0]
	var levels: Array[Button] = []
	var tell := func(chosen: int) -> void:
		var hard: Dictionary = Model.DIFFICULTIES[chosen]
		about.text = "%s : %s" % [hard.name, hard.text]
		for i in levels.size():
			levels[i].set_pressed_no_signal(i == chosen)
		for i in floors.size():
			var f: Dictionary = Model.FLOORS[i]
			floors[i].text = "%s   —   %d traqueur%s, jeton : %s" % [f.name, Model.hunters_on(i, chosen), "s" if Model.hunters_on(i, chosen) > 1 else "", _times(f.value * hard.jetons)] \
				if i <= model.state.deepest else "%s   —   %s" % [f.name, "ramène d'abord une fille du -%d" % i if i == model.state.deepest + 1 else "verrouillé"]
	for i in Model.DIFFICULTIES.size():
		var b := _button(row, Model.DIFFICULTIES[i].name, func() -> void:
			difficulty_requested.emit(i)
			tell.call(i), is_host)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		levels.append(b)
	tell.call(int(model.state.difficulty))
	_button(box, "Rester au Salon", close)


static func _times(value: float) -> String:
	return ("%d" % value if is_equal_approx(value, roundf(value)) else ("%.1f" % value).replace(".", ","))


func open_options() -> void:
	var box := _open("Options")
	Options.fill(box, options_changed.emit)
	_button(box, "Fermer", close)
	options_opened.emit()  # the menu they were opened from has just closed


# more: [text, action], what else can be done from here.
func open_pause(info: String, solo: bool, address := "", more := []) -> void:
	var box := _open("Pause" if solo else "Menu  (la partie continue)")
	_text(box, info)
	_button(box, "Reprendre", close)
	for m: Array in more:
		_button(box, m[0], m[1])
	if address != "":
		var copy := _button(box, "Copier l'adresse à donner (%s)" % address, func(): DisplayServer.clipboard_set(address))
		copy.pressed.connect(func(): copy.text = "Adresse copiée : %s" % address)
	_button(box, "Me débloquer (%s)" % Pad.press("stuck", "K"), func(): unstuck_requested.emit())
	_button(box, "Options (image, regard, son)", open_options)
	_button(box, "Retour au menu principal", func(): menu_requested.emit())
	if not OS.has_feature("ios"):  # an iPhone app never closes itself
		_button(box, "Quitter le jeu", func(): quit_requested.emit())
	_text(box, Pad.controls(Pad.touch)).modulate.a = 0.85
