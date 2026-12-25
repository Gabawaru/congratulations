extends Control
# Nuit Blanche title screen: the arcade mode, the story mode (once the arcade is finished), each solo or online (host or
# join), how to play and the options, a page at a time, in front of the real Salon, or of pictures of the town for the
# story. That Salon is read in the background and kept: the game then starts on it without reading it again. When the
# program starts, the poster stays over all of this until the Salon is there, with a bar that says how far it is; any key,
# button or finger goes past it.

const Session := preload("res://scripts/nuit/session.gd")
const NuitGame := preload("res://scripts/nuit/nuit.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Cast := preload("res://scripts/nuit/cast.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const Music := preload("res://scripts/nuit/music.gd")
const Options := preload("res://scripts/nuit/options.gd")
const ArcadeModel := preload("res://scripts/nuit/nuit_model.gd")
const StoryModel := preload("res://scripts/histoire/story_model.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Style := preload("res://scripts/nuit/style.gd")
const TouchControls := preload("res://scripts/nuit/touch_controls.gd")
const SafeArea := preload("res://scripts/nuit/safe_area.gd")
const Lift := preload("res://scripts/nuit/lift.gd")
const Torches := preload("res://scripts/nuit/torches.gd")
const FirstDraw := preload("res://scripts/nuit/first_draw.gd")
const POSTER := preload("res://icon/affiche.png")  # the engine shows it too while it starts (project.godot)
const LOGO := preload("res://icon/logo.png")

const HALL := "salon"
const VIEWS := [  # where the camera stands in the Salon, which way it looks, which way it drifts, who is there
	[Vector3(-56.2, 2.45, 44.0), 24.0, Vector3(0.05, 0.0, -0.07), "bonfie-habillee"],
	[Vector3(-58.0, 2.5, 28.0), 208.0, Vector3(0.03, 0.0, 0.08), "frenni-habillee"],
	[Vector3(-63.6, 2.45, 31.1), 322.0, Vector3(0.04, 0.0, 0.08), "fexa-habillee"],
]
const STAY := 13.0  # seconds on each view
const LAUNCH := 1.2  # seconds the poster stays at least
const WARNING := Color(1, 0.5, 0.45)
const GUESTS := {  # prepared character -> [place, the way it faces, move]
	"bonfie-habillee": [Vector3(-55.9, 1.01, 38.7), 357.0, "wave"],
	"frenni-habillee": [Vector3(-56.7, 1.01, 33.2), 200.0, "clap"],
	"fexa-habillee": [Vector3(-59.4, 1.01, 27.9), 312.0, "idle"],
}
const TOWN := ["ville2", "ville", "ville3"]  # behind the pages of the story mode
const GUEST_LIGHT := [Vector3(0.5, 0.44, 0.5), Vector3(0.5, 0.44, 0.4)]  # all around, and from the front

var _notes := {}  # mode -> the label that says how far the saved game is
var _starts := {}  # mode -> its buttons that need the mode to be open: solo, and online
var _host: Button
var _online_title: Label
var _online_note: Label
var _name: LineEdit
var _address: LineEdit
var _upnp: CheckBox
var _warn: Label  # why the last game ended, on the title
var _bad_address: Label
var _pages := {}  # name -> its container
var _page := ""
var _scroll: ScrollContainer
var _veil: ColorRect
var _hall: Node3D  # a level.gd
var _no_hall := false
var _camera: Camera3D
var _guests := {}  # name -> an actor.gd, shown in its own view
var _asked := PackedStringArray()  # files being read in the background
var _town: TextureRect
var _town_next := 0
var _town_left := 0.0
var _view := -1
var _view_left := 0.0
var _poster: ColorRect  # over the title while the program starts, else null
var _poster_bar: ColorRect
var _poster_time := 0.0
var _poster_since := 0
var _poster_note: Label
var _share := 0.0  # of the Salon read
var _first: Node3D  # a first_draw.gd at work, else null
static var _launched := false


func _ready() -> void:
	if Session.from_args():  # a shortcut such as SaveThem.exe -- --nuit-join=...: no menu
		get_tree().change_scene_to_file.call_deferred(Session.scene())
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.emulate_mouse_from_touch = true
	NuitGame._fit_screen(get_tree().root)
	Quality.read()
	Quality.apply(get_viewport(), null)
	Pad.setup_menus()
	theme = Style.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_fill_main(_add_page("main"))
	_fill_mode(_add_page("arcade"), "arcade", "Mode arcade",
		"Neuf étages, sept filles à retrouver, et quelque chose qui rôde. Entre deux descentes : le Salon, la roulette et les cadeaux.")
	_fill_mode(_add_page("story"), "story", "Mode histoire",
		"Baie-Néon : une île, un petit boulot, et sept robots qui se font passer pour des humains. Des missions, des contrats honnêtes ou non, des voitures, un appartement, et plus de 300 habitants qui ont leur vie.")
	_fill_online(_add_page("online"))
	_fill_help(_add_page("help"))
	_fill_options(_add_page("options"))
	_build_world()
	if not _launched and Lift.can_wait():
		_show_poster()
		_first = FirstDraw.new()
		_first.position.x = _camera.h_offset  # right in front, or nothing would be drawn
		_camera.add_child(_first)
	_launched = true
	_open("main")
	var dj := Music.dj()
	dj.calm_down(0.5)
	dj.muffle(false)
	dj.air("")
	dj.play("titre")
	if _first == null:
		_ask_files()


func _exit_tree() -> void:
	Cast.owed.append_array(_asked)  # the game takes what this screen did not wait for


# --- the screen ---

func _build() -> void:
	_veil = ColorRect.new()  # hides the Salon while it is read, and between two views
	_veil.color = Color(0.02, 0.012, 0.03)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_town = TextureRect.new()
	_town.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_town.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_town.set_anchors_preset(Control.PRESET_FULL_RECT)
	_town.anchor_left = 0.24  # what it shows goes to the right of the text
	_town.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_town.modulate.a = 0.0
	add_child(_town)
	var shade := TextureRect.new()  # dark behind the text, clear on the other side
	var fade := Gradient.new()
	fade.set_color(0, Color(0.015, 0.008, 0.02, 0.97))
	fade.set_offset(0, 0.3)
	fade.set_color(1, Color(0.015, 0.008, 0.02, 0.0))
	fade.set_offset(1, 0.85)
	var across := GradientTexture2D.new()
	across.gradient = fade
	across.width = 128
	across.height = 4
	shade.texture = across
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var safe := SafeArea.new()
	add_child(safe)
	_scroll = ScrollContainer.new()  # low screens (phones): the page scrolls
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_scroll.offset_right = 640
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true  # a controller going down the page scrolls it
	safe.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.name = "Pages"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	_scroll.add_child(margin)
	var version := Label.new()
	version.text = Session.build()
	version.add_theme_font_size_override("font_size", 14)
	version.modulate.a = 0.55
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.offset_right = -18
	version.offset_bottom = -12
	safe.add_child(version)


func _add_page(page: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.visible = false
	_scroll.get_node("Pages").add_child(box)
	_pages[page] = box
	return box


func _open(page: String) -> void:
	var from := _page
	_page = page
	_tell_progress()
	for key: String in _pages:
		_pages[key].visible = key == page
	_scroll.scroll_vertical = 0
	if Pad.active or (from == "" and not Input.get_connected_joypads().is_empty()):
		_start_focus.call_deferred(from)
	elif get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_get_focus_owner().release_focus()


# Where a controller starts on a page: its first button or, back on the title, the one it left by.
func _start_focus(from := "") -> void:
	var buttons: Array = _pages[_page].find_children("*", "Button", true, false)
	for b: Button in buttons:
		if from != "" and b.get_meta("opens", "") == from:
			b.grab_focus()
			return
	buttons.filter(func(b: Button) -> bool: return not b.disabled)[0].grab_focus()


func _fill_main(box: VBoxContainer) -> void:
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 206)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(logo)
	_text(box, "La nuit, les filles se perdent dans les sous-sols, et quelque chose les y traque. Descends les chercher.").modulate.a = 0.85
	_warn = _text(box, Session.message)
	_warn.add_theme_color_override("font_color", WARNING)
	_warn.visible = Session.message != ""
	Session.message = ""
	_gap(box, 6)
	for mode: Array in [["Mode arcade", "arcade"], ["Mode histoire", "story"]]:
		var b := _button(box, mode[0], _open.bind(mode[1]))
		b.set_meta("opens", mode[1])
		b.add_theme_font_size_override("font_size", 24)
	_button(box, "Comment jouer", _open.bind("help")).set_meta("opens", "help")
	_button(box, "Options", _open.bind("options")).set_meta("opens", "options")
	if not OS.has_feature("ios"):  # an iPhone app never closes itself
		_button(box, "Quitter", func(): get_tree().quit())


func _fill_mode(box: VBoxContainer, mode: String, title: String, words: String) -> void:
	box.add_child(Style.title(title, 40))
	_text(box, words).modulate.a = 0.85
	_notes[mode] = _text(box, "")
	_notes[mode].add_theme_color_override("font_color", Style.AMBER)
	_gap(box, 6)
	var solo := _button(box, "Jouer en solo", func(): _go("solo"))
	solo.add_theme_font_size_override("font_size", 24)
	_starts[mode] = solo
	_button(box, "Jouer en ligne", _open.bind("online")).set_meta("opens", "online")
	_button(box, "Retour", _open.bind("main"))


# Read again each time a page opens: how far each mode is, and whether the story is open.
func _tell_progress() -> void:
	if _page in ["arcade", "story"]:
		Session.story = _page == "story"
	if not _page in ["arcade", "story", "online"]:
		return
	var arcade := ArcadeModel.new()
	arcade.load_file(Session.save_path)
	var open := arcade.finished()
	_notes.arcade.text = progress_of(arcade)
	_notes.story.text = "Finis d'abord le mode arcade : %d filles sauvées sur %d. Tu peux déjà rejoindre l'histoire d'un ami." % [arcade.rescued_count(), ArcadeModel.GIRLS.size()]
	if open:
		var story := StoryModel.new()
		story.load_file(Session.save_path.get_base_dir().path_join(StoryModel.SHARED))
		_notes.story.text = progress_of_story(story)
	_starts.story.disabled = not open
	_starts.story.text = "Jouer en solo" if open else "Jouer en solo (verrouillé)"
	_host.disabled = Session.story and not open
	_host.text = "Héberger une partie" if not _host.disabled else "Héberger une partie (verrouillé)"
	_online_title.text = "Histoire en ligne" if Session.story else "Arcade en ligne"
	_online_note.text = "PC et téléphones jouent ensemble, à %d au plus. Celui qui rejoint arrive dans le mode de son hôte, quel qu'il soit." % Cast.LOOKS


static func progress_of(arcade: RefCounted) -> String:
	var saved: int = arcade.rescued_count()
	if saved == 0:
		return "Personne n'est encore remonté."
	if arcade.finished():
		return "Les sept filles sont sauvées. Le mode histoire est ouvert."
	return "%d fille%s sauvée%s sur %d." % [saved, "s" if saved > 1 else "", "s" if saved > 1 else "", ArcadeModel.GIRLS.size()]


static func progress_of_story(story: RefCounted) -> String:
	var s: Dictionary = story.state
	if s.done.is_empty() and s.mission == "" and s.day == 1:
		return "Quelqu'un t'attend à l'aéroport."
	if story.finished():
		return "Jour %d. L'histoire est finie, la ville est à toi. %d €." % [s.day, s.money]
	return "Jour %d. %s. %d €." % [s.day, Missions.count(s.done), s.money]


func _fill_online(box: VBoxContainer) -> void:
	_online_title = Style.title("Jouer en ligne", 40)
	box.add_child(_online_title)
	_online_note = _text(box, "")
	_online_note.modulate.a = 0.85
	_name = _field(box, "Ton pseudo", Quality.pseudo if Quality.pseudo != "" else Session.player_name)
	_name.max_length = 20
	_gap(box, 4)
	_host = _button(box, "Héberger une partie", func(): _go("host"))
	_upnp = CheckBox.new()
	_upnp.text = "Ouvrir le port tout seul sur ma box (UPnP)"
	_upnp.button_pressed = Session.upnp
	box.add_child(_upnp)
	_gap(box, 4)
	var last := Session.address if Session.port == Session.PORT else "%s:%d" % [Session.address, Session.port]
	_address = _field(box, "Adresse de l'hôte", last if Session.mode == "join" else Quality.friend)
	_address.placeholder_text = "192.168.1.20 ou 88.12.34.56:7777"
	_address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL  # digits and dots, and no spaces added after them
	_address.text_submitted.connect(func(_t): _go("join"))
	_button(box, "Rejoindre", func(): _go("join"))
	_bad_address = _text(box, "Adresse invalide : écris l'IP de l'hôte, par exemple 192.168.1.20 ou 88.12.34.56:7777.")
	_bad_address.add_theme_color_override("font_color", WARNING)
	_bad_address.visible = false
	_text(box, ("L'hôte trouve l'adresse à donner dans le menu du jeu (%s). Si sa box refuse d'ouvrir le port UDP %d : "
		+ "l'ouvrir à la main, jouer sur le même réseau, ou passer par un VPN de jeu (Radmin VPN, ZeroTier, Tailscale).") % [
			Pad.press("menu", "Menu" if TouchControls.wanted() else "Échap"), Session.PORT]).modulate.a = 0.7
	_button(box, "Retour", _back)


func _fill_help(box: VBoxContainer) -> void:
	box.add_child(Style.title("Comment jouer", 40))
	for part: Array in [
		["Le but", "Prends l'ascenseur du Salon, retrouve la fille perdue, dis-lui « Suis-moi ! » et ramène-la à l'ascenseur. Chaque fille ramenée ouvre l'étage du dessous."],
		["La lampe", "L'allumer éblouit d'un coup tous les traqueurs devant toi : ils s'enfuient. Elle use la pile ; les piles vertes la rechargent. En Hardcore, il faut la tenir braquée sur eux."],
		["Les traqueurs", "Ils te voient de loin quand ta lampe est allumée et t'entendent courir. Ils ne savent pas ouvrir les portes : ferme-les derrière toi !"],
		["L'endurance", "Courir la vide. À bout de souffle, il faut la laisser remonter avant de repartir."],
		["Le Salon", "Les jetons jaunes paient des cadeaux, qui gagnent la confiance des filles, et des tours de roulette, qui font gagner des tenues et des couleurs."],
		["À plusieurs", "Un joueur à terre se relève. Si tout le monde est à terre, la nuit est perdue."],
		["Le mode histoire", "Il s'ouvre quand les sept filles sont sauvées. Le téléphone dit tout : missions, contrats, carte, contacts, affaires. Rien ne presse : la ville vit sans toi, mais elle s'en souvient."],
		["Les commandes", _controls()],
	]:
		var head := Label.new()
		head.text = part[0]
		head.add_theme_font_override("font", Style.bold())
		head.add_theme_color_override("font_color", Style.AMBER)
		box.add_child(head)
		var body := _text(box, part[1])
		body.modulate.a = 0.88
		if part[0] == "Les commandes":
			body.name = "Controls"
	_button(box, "Retour", _open.bind("main"))


static func _controls() -> String:
	return Pad.controls(TouchControls.wanted()) + ("" if Pad.active else "\nUne manette marche aussi : branche-la et appuie sur un bouton.")


func _fill_options(box: VBoxContainer) -> void:
	box.add_child(Style.title("Options", 40))
	Options.fill(box, func() -> void:
		Quality.apply(get_viewport(), null)
		Quality.write())
	_gap(box, 4)
	_button(box, "Retour", _open.bind("main"))


# --- the Salon behind, or the town ---

# The town comes and goes with the pages of the story; another picture of it now and then.
func _show_town(delta: float) -> void:
	var wanted := _page == "story" or _page == "online" and Session.story
	_town_left -= delta
	if wanted and _town_left <= 0.0:
		_town_left = STAY
		Lift.fetch(TOWN[_town_next], self)
		_town_next = (_town_next + 1) % TOWN.size()
	if not wanted or _town.texture == null:
		_town.modulate.a = move_toward(_town.modulate.a, 0.0, delta * 2.5)
	else:
		_town.modulate.a = move_toward(_town.modulate.a, 1.0 if _town_left > 0.5 else 0.0, delta * 2.0)
	_town.pivot_offset = _town.size / 2.0
	_town.scale = Vector2.ONE * (1.0 + 0.003 * (STAY - _town_left))


func _hang(_name: String, image: Image) -> void:
	_town.texture = ImageTexture.create_from_image(image)


func _process(delta: float) -> void:
	_show_town(delta)
	if _poster != null:
		_watch_poster(delta)
	if _first != null:
		_share = 0.6 * (1.0 - _first.left)
		if _first.step():
			_first.queue_free()
			_first = null
			_ask_files()
		return
	if _hall == null:
		if not _no_hall:
			_take_files()
		return
	if _guests.has(VIEWS[_view][3]):
		_guests[VIEWS[_view][3]].shine(GUEST_LIGHT[0], GUEST_LIGHT[1])
	_view_left -= delta
	_camera.position += (VIEWS[_view][2] as Vector3) * delta
	_camera.rotation_degrees.y += 0.35 * delta
	if _view_left <= 0.0:
		_view_left = INF
		var tween := create_tween()
		tween.tween_property(_veil, "modulate:a", 1.0, 0.9)
		tween.tween_callback(_next_view)


func _build_world() -> void:
	RenderingServer.global_shader_parameter_set("level_light", 1.0)
	RenderingServer.global_shader_parameter_set("level_flicker", Vector3(1, 0.9, 0.75))
	Torches.shine([])
	var place := WorldEnvironment.new()
	place.environment = NuitGame.make_environment()
	add_child(place)
	_camera = Camera3D.new()
	_camera.fov = 60.0
	_camera.h_offset = -1.1  # what it shows goes to the right of the text
	add_child(_camera)


func _ask_files() -> void:
	for path in Cast.missing([HALL] + GUESTS.keys()):
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
			_asked.append(path)


func _take_files() -> void:
	var read := 0.0
	var reading := false
	for path in _asked:
		var progress := []
		reading = ResourceLoader.load_threaded_get_status(path, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS or reading
		read += progress[0] / _asked.size() if not progress.is_empty() else 0.0
	_share = maxf(_share, 0.6 + read * 0.35)
	if reading:
		return
	for path in _asked:
		Cast.keep(path, ResourceLoader.load_threaded_get(path))
	_asked.clear()
	_share = 1.0
	if not Cast.holds(HALL):  # not prepared on this computer: the title does without it
		_hide_poster()
		_no_hall = true
		return
	_hall = Cast.kept(HALL).instantiate()
	add_child(_hall)
	for id: String in GUESTS:
		var guest: Node3D = Cast.make(id) if Cast.holds(id) else null
		if guest == null:
			continue
		add_child(guest)
		guest.position = GUESTS[id][0]
		guest.rotation_degrees.y = GUESTS[id][1]
		guest.play(GUESTS[id][2])
		_guests[id] = guest
	_next_view()


# Where the engine's own picture was, at the same place and of the same size: nothing moves.
func _show_poster() -> void:
	_poster = ColorRect.new()
	_poster.color = Color(8.0 / 255.0, 4.0 / 255.0, 12.0 / 255.0)
	_poster.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_poster)
	var picture := TextureRect.new()
	picture.texture = POSTER
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poster.add_child(picture)
	_poster_bar = ColorRect.new()
	_poster_bar.color = Style.AMBER
	_poster_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_poster_bar.offset_top = -5
	_poster_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poster.add_child(_poster_bar)
	_poster_note = Label.new()  # said only to those for whom it takes long
	_poster_note.text = "Premier lancement : préparation des images, une fois pour toutes..."
	_poster_note.add_theme_font_size_override("font_size", 17)
	_poster_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_poster_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_poster_note.offset_top = -40
	_poster_note.offset_bottom = -14
	_poster_note.visible = false
	_poster.add_child(_poster_note)
	_poster_since = Time.get_ticks_msec()


func _watch_poster(delta: float) -> void:
	_poster_time += minf(delta, 0.05)
	_poster_bar.anchor_right = lerpf(_poster_bar.anchor_right, _share, 1.0 - exp(-13.0 * delta))
	_poster_note.visible = _first != null and Time.get_ticks_msec() - _poster_since > 1500
	_poster_bar.offset_right = 0
	if _hall != null and _poster_time > LAUNCH and _poster_bar.anchor_right > 0.97:
		_hide_poster()


func _hide_poster() -> void:
	if _poster == null:
		return
	var gone := _poster
	_poster = null
	gone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween()  # into the dark, then onto the Salon
	for piece in gone.get_children():
		tween.parallel().tween_property(piece, "modulate:a", 0.0, 0.3)
	tween.tween_property(gone, "modulate:a", 0.0, 0.45)
	tween.tween_callback(gone.queue_free)


func _next_view() -> void:
	_view = (_view + 1) % VIEWS.size()
	_view_left = STAY
	_camera.position = VIEWS[_view][0]
	_camera.rotation_degrees = Vector3(-4.0, VIEWS[_view][1], 0.0)
	_hall.look_from(_camera.position)
	for id: String in _guests:
		_guests[id].visible = id == VIEWS[_view][3]
	create_tween().tween_property(_veil, "modulate:a", 0.0, 1.2)


# --- input ---

# A controller picked up on the title screen starts on the first button.
func _input(event: InputEvent) -> void:
	var before := Pad.active
	var pad := Pad.note(event)
	if _pages.is_empty():
		return
	if _poster != null:
		if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch) \
				and event.is_pressed() and not event.is_echo() and _poster_time > 0.3:
			_hide_poster()
		get_viewport().set_input_as_handled()
		return
	if Pad.active != before:  # the help names the buttons of what the player holds
		_pages.help.get_node("Controls").text = _controls()
	if pad and get_viewport().gui_get_focus_owner() == null:
		_start_focus()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _page != "main" and _page != "":
		_back()
		get_viewport().set_input_as_handled()


func _back() -> void:
	_open(("story" if Session.story else "arcade") if _page == "online" else "main")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android's back button
		if _page == "main":
			get_tree().quit()
		elif _page != "":
			_back()


# --- helpers ---

func _text(box: Container, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 18 if TouchControls.wanted() else 16)
	box.add_child(l)
	return l


func _gap(box: Container, height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	box.add_child(gap)


func _field(box: Container, label: String, value: String) -> LineEdit:
	var row := HBoxContainer.new()
	box.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 175
	row.add_child(l)
	var edit := LineEdit.new()
	edit.text = value
	edit.select_all_on_focus = true  # what is typed replaces it
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	return edit


func _button(box: Container, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(action)
	box.add_child(b)
	return b


func _go(mode: String) -> void:
	if mode == "join":
		var target := Session.parse_address(_address.text)
		_bad_address.visible = target.is_empty()
		if target.is_empty():
			return
		Session.address = target[0]
		Session.port = target[1]
		Quality.friend = _address.text.strip_edges()
	else:
		Session.port = Session.PORT
	Session.mode = mode
	Session.upnp = _upnp.button_pressed
	Session.player_name = _name.text.strip_edges() if _name.text.strip_edges() != "" else "Patron"
	Quality.pseudo = Session.player_name if Session.player_name != "Patron" else ""
	Quality.write()
	get_tree().change_scene_to_file(Session.scene())
