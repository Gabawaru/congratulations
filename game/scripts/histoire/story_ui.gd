extends "res://scripts/nuit/nuit_ui.gd"
# The screens of the story: what is always there (day, money, stars, what to do; the map is hud.gd), the scenes (black
# bands, who speaks, what one can answer), the small games (games.gd), and the panels (panels.gd: phone, people, shops).

const Cinema := preload("res://scripts/nuit/cinema.gd")
const Hud := preload("res://scripts/histoire/hud.gd")
const Games := preload("res://scripts/histoire/games.gd")
const Panels := preload("res://scripts/histoire/panels.gd")
const StoryModel := preload("res://scripts/histoire/story_model.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Music := preload("res://scripts/nuit/music.gd")
const Sound := preload("res://scripts/sound.gd")
const HINTS := [
	"Le téléphone (Tab) a tout : missions, contrats, carte, affaires, voitures.",
	"De 2 h à 8 h du matin, les filles sont libres : la Brigade dort, elle aussi.",
	"En journée, une fille qui te suit attire la Brigade. La tenue « Discrète » règle le problème.",
	"Pour perdre une étoile : sors de leur vue. Un garage, chez toi ou la planque vont plus vite.",
	"Une promesse non tenue se paie : amende, voiture saisie, réputation... ou pire.",
	"Chaque habitant a un nom, un métier, des horaires. Et de la mémoire.",
	"Klaxonner fait fuir les passants. Ils reviennent, mais ils n'oublient pas.",
	"Les filles n'aiment pas toutes les mêmes cadeaux. L'une d'elles déteste les parfums « Prise murale ».",
	"Dormir chez toi fait passer le temps jusqu'à l'heure que tu veux.",
	"Le tableau de contrats change toutes les huit heures.",
	"Un commerce acheté rapporte chaque matin à huit heures. Même quand il pleut dedans.",
	"Il y a vingt jetons cachés dans la ville. Et douze nains. Personne ne sait pourquoi.",
	"Un tremplin se prend droit, vite, et sans regarder en bas.",
	"À la planque : ce qu'il y a dans le sac se vend au comptoir, le matériel se commande sur l'ordinateur.",
	"Baisse-toi (C) : les gardes voient moins loin et t'entendent à peine.",
	"Le vieux monte-charge du Frenni Fazx mène toujours aux sous-sols. Le mode arcade est là-dessous.",
]
const DARK := Color(0.05, 0.035, 0.07, 0.62)
const EDGES := {"money": Color(0.45, 0.95, 0.5), "star": Color(1, 0.78, 0.25), "phone": Color(0.5, 0.75, 1.0), "red": Color(1, 0.35, 0.38), "": Color(1, 1, 1, 0.35)}

var story: Node3D
var hud_view: Control
var games: Control
var panels: RefCounted
var _column: VBoxContainer
var _stars: Control
var _task: PanelContainer
var _task_title: Label
var _task_text: Label
var _task_more: Label
var _toasts: VBoxContainer
var _purse: Label
var _purse_sum := 0
var _purse_left := 0.0
var _big: VBoxContainer
var _big_title: Label
var _big_text: Label
var _bigs: Array = []  # those waiting: [title, text]
var _big_left := 0.0
var _count_left := 0.0
var _cinema: Control  # a cinema.gd
var _black: ColorRect
var _black_words: Label
var _black_time := 0.0
var _black_left := 0.0
var _black_hold := 0.0
var _end: ColorRect
var _end_why: Label
var _token := -1
var _make := Callable()  # draws the open panel
var _again := false  # it must be drawn again: what it shows has changed
var _keeping := false
var _sign := 0
var _page := ""
var _told_first := false


func _ready() -> void:
	super()
	panels = Panels.new()
	panels.ui = self
	panels.story = story
	hud_view = Hud.new()
	hud_view.story = story
	_safe.add_child(hud_view)
	_safe.move_child(hud_view, 0)
	_make_column()
	_make_big()
	_make_cinema()
	games = Games.new()
	add_child(games)
	games.over.connect(_game_over)
	_make_black()
	if not Pad.touch:  # the map is at the bottom left
		for box: Control in [chat_log, _chat_edit]:
			box.offset_left += 244
			box.offset_right += 244
	message.offset_top = 124 if Pad.touch else 70
	hud_view.visible = false
	_column.visible = false


func _make_column() -> void:
	_column = VBoxContainer.new()
	_column.position = Vector2(170, 12) if Pad.touch else Vector2(16, 14)
	_column.add_theme_constant_override("separation", 7)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_column)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	_column.add_child(row)
	status.get_parent().remove_child(status)
	row.add_child(status)
	_purse = Label.new()
	_purse.add_theme_font_size_override("font_size", 20)
	_purse.add_theme_color_override("font_outline_color", Color.BLACK)
	_purse.add_theme_constant_override("outline_size", 6)
	row.add_child(_purse)
	_stars = Control.new()
	_stars.custom_minimum_size = Vector2(150, 28)
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	_stars.visible = false
	_column.add_child(_stars)
	_task = PanelContainer.new()
	_task.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_task.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_task.add_theme_stylebox_override("panel", _glass(Style.AMBER))
	_column.add_child(_task)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_task.add_child(box)
	_task_title = _small(box, 16, Style.AMBER)
	_task_text = _small(box, 18, Color.WHITE)
	_task_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_task_text.custom_minimum_size.x = 340
	_task_more = _small(box, 17, Color(1, 1, 1, 0.8))
	_task.visible = false
	_toasts = VBoxContainer.new()
	_toasts.add_theme_constant_override("separation", 5)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_toasts)


func _small(box: Control, px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return l


static func _glass(edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = DARK
	box.set_corner_radius_all(10)
	box.border_width_left = 4
	box.border_color = edge
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 6
	box.content_margin_bottom = 7
	return box


func _make_big() -> void:
	_big = VBoxContainer.new()
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.anchor_top = 0.24
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_big)
	_big_title = Style.title("", 46)
	_big_text = Style.title("", 22, Color(1, 1, 1, 0.92))
	for l: Label in [_big_title, _big_text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_big.add_child(l)
	_big.visible = false


func _make_cinema() -> void:
	_cinema = Cinema.new()
	_cinema.skipped.connect(func(): story.skip_scene())
	add_child(_cinema)


func _make_black() -> void:
	_end = ColorRect.new()
	_end.color = Color(0.07, 0.0, 0.02, 0.9)
	_end.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end.visible = false
	add_child(_end)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_end.add_child(box)
	var title := Style.title("HORS SERVICE", 64, Style.RED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_end_why = Style.title("", 22, Color(1, 1, 1, 0.9))
	_end_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_end_why)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.visible = false
	add_child(_black)
	_black_words = Style.title("", 26, Color(1, 1, 1, 0.92))
	_black_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black_words.offset_left = 80
	_black_words.offset_right = -80
	_black_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_black_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_black_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_black.add_child(_black_words)


# --- always there ---

static var _hints: Array = []

func tip() -> String:
	if _hints.is_empty():
		_hints = HINTS.duplicate()
		_hints.shuffle()
	return _hints.pop_back()


# Everything is in place: the game begins.
func start() -> void:
	hud()
	if DisplayServer.window_is_focused() and not is_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


static func money(sum: int) -> String:
	var text := str(absi(sum))
	var out := ""
	for k in text.length():
		if k > 0 and (text.length() - k) % 3 == 0:
			out += " "
		out += text[k]
	return ("-" if sum < 0 else "") + out + " €"


# Ten times a second.
func hud() -> void:
	if story == null or not story.ready_to_play:
		return
	var shown: bool = not story.scene_on() and not dead_now() and not playing()
	hud_view.visible = shown and not story.arms.photo_mode()
	_column.visible = shown and not story.arms.photo_mode()
	var s: Dictionary = story.model.state
	status.text = "Jour %d   %s   %s   Niv. %d" % [s.day, StoryModel.clock(s.minute), money(s.money), StoryModel.level_at(s.xp)]
	var stars: bool = story.heat.stars > 0
	if stars != _stars.visible:
		_stars.visible = stars
	if stars:
		_stars.queue_redraw()
	_tell_task()
	prompt.text = "" if story.busy() or not shown else Pad.prompt(story.act.get("text", ""))
	if story.arms.photo_mode():
		prompt.text = "Clic : photo   —   Échap : ranger" if not Pad.active and not Pad.touch else "%s : photo   —   %s : ranger" % ["RT" if Pad.active else "Photo", Pad.press("back", "Retour")]


func _tell_task() -> void:
	var live: Dictionary = story.quest.live
	if live.get("text", "") == "" and story.events.now.get("text", "") != "":
		live = story.events.now
	if live.is_empty() or live.get("text", "") == "":
		var open: Array = [] if story.model.busy() else story.model.open_missions()
		_task.visible = not open.is_empty() and story.land == "ville"
		if _task.visible:
			_words(_task_title, "À suivre")
			_words(_task_text, "« %s » : va voir %s." % [open[0].title, Folk.person(open[0].who).name])
			_words(_task_more, "%s : toutes les missions, et bien plus" % Pad.press("gallery", "Tab") if not Pad.touch or Pad.active else "")
			_task_more.visible = _task_more.text != ""
		return
	_task.visible = true
	_words(_task_title, live.title)
	_words(_task_text, live.text)
	var more := []
	if live.get("need", 0) > 1:
		more.append("%d / %d" % [live.get("count", 0), live.need])
	if live.get("left", -1.0) > 0.0:
		more.append("%d:%02d" % [int(live.left) / 60, int(live.left) % 60])
	if live.get("note", "") != "":
		more.append(live.note)
	_words(_task_more, "   ".join(more))
	_task_more.visible = _task_more.text != ""
	_task_more.modulate = Style.RED if live.get("left", -1.0) > 0.0 and live.left < 15.0 else Color.WHITE


func _words(l: Label, text: String) -> void:
	if l.text != text:
		l.text = text


func _draw_stars() -> void:
	for k in 5:
		var on: bool = k < story.heat.stars
		var blink: bool = on and not story.heat.seen and Time.get_ticks_msec() % 700 < 350
		var color := Color(1, 1, 1, 0.16) if not on else Color(1.0, 0.35, 0.25) if story.heat.gang else Style.AMBER
		if blink:
			color.a = 0.35
		var points := PackedVector2Array()
		for i in 10:
			points.append(Vector2(16 + k * 29, 15) + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (13.0 if i % 2 == 0 else 5.4))
		_stars.draw_colored_polygon(points, color)


# A short news in the corner. icon: "money", "star", "phone", "red" or "".
func toast(text: String, icon := "") -> void:
	if text == "":
		return
	for old: Control in _toasts.get_children():
		if old.get_meta("text", "") == text:
			old.set_meta("left", 5.0)
			return
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_theme_stylebox_override("panel", _glass(EDGES.get(icon, EDGES[""])))
	var l := _small(box, 17, Color.WHITE)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(400.0, 14.0 + ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
	box.set_meta("text", text)
	box.set_meta("left", 3.6 + text.length() * 0.045)
	_toasts.add_child(box)
	while _toasts.get_child_count() > 4:
		var first := _toasts.get_child(0)
		_toasts.remove_child(first)
		first.queue_free()


func money_moves(sum: int) -> void:
	if sum == 0:
		return
	_purse_sum = sum if _purse_left <= 0.0 else _purse_sum + sum
	_purse_left = 2.6
	_purse.text = "%s%s" % ["+" if _purse_sum > 0 else "", money(_purse_sum)]
	_purse.add_theme_color_override("font_color", EDGES.money if _purse_sum > 0 else EDGES.red)


# In the middle of the screen, for a moment.
func big(title: String, text := "") -> void:
	_bigs.append([title, text])


# A white blink: a picture was taken.
func flash() -> void:
	var white := ColorRect.new()
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(white)
	var t := white.create_tween()
	t.tween_property(white, "color:a", 0.0, 0.35)
	t.tween_callback(white.queue_free)


# Paint, or confetti, in one's face.
func splash(color: Color, bits := false) -> void:
	var stain := Control.new()
	stain.set_anchors_preset(Control.PRESET_FULL_RECT)
	stain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spots := []
	for k in 70 if bits else 16:
		spots.append([Vector2(randf(), randf()), randf_range(6, 14) if bits else randf_range(40, 170), Color.from_hsv(randf(), 0.7, 1.0) if bits else color.darkened(randf() * 0.15), randf() * TAU])
	stain.draw.connect(func():
		for s: Array in spots:
			if bits:
				stain.draw_set_transform(s[0] * stain.size, s[3])
				stain.draw_rect(Rect2(-s[1], -s[1] * 0.5, s[1] * 2.0, s[1]), s[2])
			else:
				stain.draw_circle(s[0] * stain.size, s[1], s[2])
				stain.draw_circle(s[0] * stain.size + Vector2.from_angle(s[3]) * s[1] * 1.25, s[1] * 0.3, s[2]))
	add_child(stain)
	move_child(stain, 0)
	var t := stain.create_tween()
	t.tween_interval(0.8)
	t.tween_property(stain, "modulate:a", 0.0, 2.2)
	t.tween_callback(stain.queue_free)


func countdown(n: int) -> void:
	_bigs.clear()
	_big_title.text = str(n) if n > 0 else "Partez !"
	_big_text.text = ""
	_big_left = 0.95
	_count_left = 0.95
	Sound.play("choice" if n > 0 else "star", -6.0)


func chased(who: int, by_gang: bool) -> void:
	var me: bool = who == story.me()
	toast("Les Fusibles %s cherchent. Leurs vans sont noirs, leurs intentions aussi." % ("te" if me else "vous") if by_gang else "La Brigade Anti-Robots %s cherche. Sors de leur vue !" % ("te" if me else "vous"), "red")
	Sound.play("siren", -14.0)


# --- black, for a while ---

func fade(seconds: float, words := "") -> void:
	_black_time = maxf(0.05, seconds)
	_black_left = _black_time
	_black_hold = 0.0 if words == "" else 0.7 + words.length() * 0.035
	_black_words.text = words
	_black.visible = true
	_black.modulate.a = 1.0


func dead(why: String, bill: int) -> void:
	_end_why.text = "%s\n\n%s" % [why, "Facture de la clinique : %s" % money(bill) if bill > 0 else "La clinique ne facture pas les gens sans argent. Elle les note."]
	_end.visible = true
	_end.modulate.a = 0.0


func alive() -> void:
	_end.visible = false
	fade(1.2, "")


func dead_now() -> bool:
	return _end != null and _end.visible


# --- scenes ---

func cinema(on: bool) -> void:
	_cinema.film(on)


func show_line(name: String, color: Color, text: String, said := "") -> void:
	_cinema.show_line(name, color, text, said)


# The player has read it; the others may not have.
func line_read() -> void:
	_cinema.line_read("On attend les autres..." if story.peers.size() > 1 else "")


func hide_line() -> void:
	_cinema.hide_line()


func show_choices(texts: Array, action: Callable) -> void:
	_cinema.show_choices(texts, action)


func hide_choices() -> void:
	_cinema.hide_choices()


func choosing() -> bool:
	return _cinema.choosing()


func _input(event: InputEvent) -> void:
	super(event)
	if _cinema.number(event):
		get_viewport().set_input_as_handled()


# --- small games ---

# token: what the host will recognise the result by; below 0: a game played for oneself (doings.gd).
func open_game(name: String, level: int, token: int, text := "") -> void:
	if playing():
		games.stop()
	close()
	_token = token
	games.auto = story.autoplay
	var tools: Array = story.model.state.tools
	games.begin(name, level, text, 1.35 if name == "crochetage" and "crochet" in tools or name == "coffre" and "stetho" in tools else 1.0)
	story.free_player()
	if name.begins_with("rythme") or name == "grillepain":
		Music.dj().muffle(true)


func _game_over(score: float) -> void:
	Music.dj().muffle(false)
	story.free_player()
	story.ask("played", [score, _token])


# What the game was for is over: those of these numbers stop.
func drop_game(from: int, to: int) -> void:
	if playing() and _token >= from and _token < to:
		hide_games()
		story.free_player()


func hide_games() -> void:
	if playing():
		games.stop()
		Music.dj().muffle(false)


func playing() -> bool:
	return games != null and games.playing()


func game_input(event: InputEvent) -> bool:
	return games.input(event)


# --- every frame ---

func _process(delta: float) -> void:
	super(delta)
	var free: bool = panel == null and story != null and story.ready_to_play and not story.scene_on() and story.ride == null and not playing()
	_cross.visible = free and (story.arms.aiming or story.arms.photo_mode() or not story.player.third_person or story.arms.held != "")
	_purse_left -= delta
	_purse.modulate.a = clampf(_purse_left, 0.0, 1.0)
	for t: Control in _toasts.get_children():
		var left: float = t.get_meta("left") - delta
		t.set_meta("left", left)
		t.modulate.a = clampf(left * 2.0, 0.0, 1.0)
		if left <= 0.0:
			_toasts.remove_child(t)
			t.queue_free()
	_show_big(delta)
	if _black.visible:
		if _black_hold > 0.0:
			_black_hold -= delta
		else:
			_black_left -= delta
			_black.modulate.a = clampf(_black_left / _black_time, 0.0, 1.0)
			_black.visible = _black_left > 0.0
	if _end.visible:
		_end.modulate.a = minf(1.0, _end.modulate.a + delta * 1.5)
	if _again and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_draw_again()


func _show_big(delta: float) -> void:
	_count_left = maxf(0.0, _count_left - delta)
	if _big_left > 0.0:
		_big_left -= delta
		_big.modulate.a = clampf(_big_left * 2.5, 0.0, 1.0)
	elif not _bigs.is_empty() and not story.scene_on() and not playing() and not is_open():
		var next: Array = _bigs.pop_front()
		_big_title.text = next[0]
		_big_text.text = next[1]
		_big_left = 2.4 + String(next[1]).length() * 0.02
	_big.visible = _big_left > 0.0 and not story.scene_on()


# --- panels ---

func paused() -> bool:
	return is_open()


# Shows a panel: make(box-less) calls frame() then fills it. It is drawn again when what it tells has changed.
func show_panel(page: String, make: Callable) -> void:
	_page = page
	_make = make
	_again = false
	_sign = _state_sign()
	make.call()


# The panel's frame, or the same one emptied when it is only drawn again.
func frame(title: String, width := 560.0) -> VBoxContainer:
	var box: VBoxContainer
	if _keeping and panel != null:
		for c in panel.get_children():
			panel.remove_child(c)
			c.queue_free()
		var margin := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 22)
		panel.add_child(margin)
		box = VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		margin.add_child(box)
		box.add_child(Style.title(title, 27))
	else:
		var make := _make
		var page := _page
		box = _open(title)
		_make = make
		_page = page
	panel.custom_minimum_size.x = width
	return box


# The player stands still while a panel is open: else the button that chooses also jumps, and the stick also walks.
func _open(title: String) -> VBoxContainer:
	var box := super(title)
	if story != null:
		story.free_player()
	return box


func close() -> void:
	_make = Callable()
	_page = ""
	super()


# What the panels show: when it changes, the open one is drawn again.
func _state_sign() -> int:
	var s: Dictionary = story.model.state
	return hash([s.day, s.money, s.done, s.mission, s.step, s.gig, s.gigs, s.taken, s.people, s.cars, s.wear, s.clothes, s.pet, s.shops, s.shares, s.bank, s.tools, s.bag, s.stash, s.human, s.trophies, s.won, s.jetons, s.brigade, s.dossier, story.friends.following if story.friends != null else {}])


func state_changed() -> void:
	if panel != null and _make.is_valid():
		var now := _state_sign()
		if now != _sign:
			_sign = now
			_again = true


func _draw_again() -> void:
	_again = false
	if panel == null or not _make.is_valid():
		return
	var buttons := panel.find_children("*", "Button", true, false)
	var focus := buttons.find(get_viewport().gui_get_focus_owner())
	var scrolls := panel.find_children("*", "ScrollContainer", true, false).map(func(c: ScrollContainer) -> int: return c.scroll_vertical)
	_keeping = true
	_make.call()
	_keeping = false
	buttons = panel.find_children("*", "Button", true, false)
	if focus >= 0 and not buttons.is_empty():
		var b: Button = buttons[mini(focus, buttons.size() - 1)]
		if b.disabled:
			focus_first()
		else:
			b.grab_focus()
	await get_tree().process_frame
	if panel != null:
		var now := panel.find_children("*", "ScrollContainer", true, false)
		for k in mini(now.size(), scrolls.size()):
			now[k].scroll_vertical = scrolls[k]


# Again, at once: the player turned a page of the panel.
func turn(make: Callable, page := "") -> void:
	if page != "":
		_page = page
	_make = make
	_keeping = true
	make.call()
	_keeping = false
	if Pad.active:
		focus_first.call_deferred()


func open_phone(page := "") -> void:
	if story.busy() and not is_open():
		return
	panels.phone(page)


func is_phone() -> bool:
	return is_open() and _page.begins_with("phone")


func page() -> String:
	return _page


func open_emotes() -> void:
	if story.busy() or story.ride != null:
		return
	panels.emotes()


func open_accuse(clues: Array, four: Array) -> void:
	panels.accuse(clues, four)


# The morning paper: opened by itself at home only; elsewhere the phone keeps it.
func open_paper(paper: Dictionary, sum: int, words: String) -> void:
	if sum > 0:
		toast("Tes affaires ont rapporté %s. %s" % [money(sum), words], "money")
	var home: bool = story.land == "ville" and story.town.room_at(story.player.global_position) == "flat"
	if home and not story.busy() and story.quest.live.get("left", -1.0) <= 0.0 and not story.autoplay:
		Sound.play("paper", -6.0)
		panels.phone("journal")
	else:
		toast("Le Petit Néon : « %s »" % paper.title, "phone")


func open_pause(info: String, solo: bool, address := "", more := []) -> void:
	var box := _open("Pause" if solo else "Menu  (la partie continue)")
	_text(box, info)
	_button(box, "Reprendre", close)
	for m: Array in more:
		_button(box, m[0], m[1])
	if address != "":
		var copy := _button(box, "Copier l'adresse à donner (%s)" % address, func(): DisplayServer.clipboard_set(address))
		copy.pressed.connect(func(): copy.text = "Adresse copiée : %s" % address)
	_button(box, "Téléphone", func(): panels.phone(""))
	if not story.quest.live.is_empty() and not story.quest.live.get("auto", false):
		_button(box, "Abandonner « %s »" % story.quest.live.get("title", ""), func():
			close()
			story.ask("quit_run", []))
	_button(box, "Me débloquer (%s)" % Pad.press("stuck", "K"), func(): unstuck_requested.emit())
	_button(box, "Options (image, regard, son)", open_options)
	_button(box, "Retour au menu principal", func(): menu_requested.emit())
	if not OS.has_feature("ios"):
		_button(box, "Quitter le jeu", func(): quit_requested.emit())
	_text(box, controls()).modulate.a = 0.85


static func controls() -> String:
	if Pad.active:
		var n := Pad.names()
		return "Stick gauche : marcher, conduire. Stick droit : regarder. %s : agir, monter en voiture. %s : téléphone. %s : se baisser. %s : lampe. RT et LT : accélérer et freiner, viser et tirer. %s : klaxon, montrer un endroit. Croix : arme, radio, gestes, se débloquer." % [n.use, n.gallery, n.back, n.light, n.ping]
	if Pad.touch:
		return "À gauche, glisse le pouce pour marcher ou tourner le volant ; à droite, pour regarder. Les gros boutons font le reste."
	return ("ZQSD ou flèches : marcher, conduire.  Souris : regarder.  Maj : courir, nitro.  Espace : sauter, frein à main.\n"
		+ "E : agir, parler, monter en voiture.  Tab : téléphone.  M : carte.  C : se baisser.  F : lampe.  V : vue.\n"
		+ "1 à 4 ou molette : arme.  Clic droit : viser.  Clic gauche : tirer.  X : gestes et photo.\n"
		+ "H : klaxon.  R : radio.  G : montrer un endroit.  Entrée : écrire.  K : se débloquer.")
