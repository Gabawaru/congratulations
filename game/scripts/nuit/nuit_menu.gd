extends Control
# Nuit Blanche title screen: name, solo / host / join, and how to play together.

const Session := preload("res://scripts/nuit/session.gd")
const Sound := preload("res://scripts/sound.gd")

var _name: LineEdit
var _address: LineEdit


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.custom_minimum_size.x = 620
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.text = "NUIT BLANCHE"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var pitch := Label.new()
	pitch.text = "La nuit, les filles se perdent dans les sous-sols et quelque chose les y traque.\nDescends les chercher, ramène-les au Salon, gagne leur confiance."
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(pitch)
	_name = _field(box, "Pseudo", Session.player_name)
	_button(box, "Jouer en solo", func(): _go("solo"))
	_button(box, "Héberger une partie (port %d)" % Session.PORT, func(): _go("host"))
	_address = _field(box, "Adresse IP de l'hôte", Session.address)
	_button(box, "Rejoindre", func(): _go("join"))
	_button(box, "Quitter", func(): get_tree().quit())
	var how := Label.new()
	how.text = ("Comment jouer : retrouve la fille perdue, dis-lui « Suis-moi » (E) et ramène-la à l'ascenseur. "
		+ "Ramasse les jetons (jaunes) et les piles (vertes). Garde ta lampe (F) braquée sur un traqueur pour l'éblouir. "
		+ "À plusieurs : un joueur à terre se relève avec E. Au Salon, offre des cadeaux pour gagner la confiance des filles ; "
		+ "Tab ouvre la galerie.\nEn ligne : même réseau local, ou un VPN de jeu (Radmin VPN, ZeroTier...), "
		+ "ou l'hôte ouvre le port UDP %d de sa box. Les scènes ne s'affichent que chez le joueur qui les lance." % Session.PORT)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.add_theme_font_size_override("font_size", 14)
	box.add_child(how)
	if Session.message != "":
		var warn := Label.new()
		warn.text = Session.message
		warn.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
		box.add_child(warn)
		Session.message = ""
	Sound.music("music_shc")


func _field(box: Container, label: String, value: String) -> LineEdit:
	var row := HBoxContainer.new()
	box.add_child(row)
	var l := Label.new()
	l.text = label + " : "
	l.custom_minimum_size.x = 200
	row.add_child(l)
	var edit := LineEdit.new()
	edit.text = value
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	return edit


func _button(box: Container, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	box.add_child(b)


func _go(mode: String) -> void:
	Session.mode = mode
	Session.player_name = _name.text.strip_edges() if _name.text.strip_edges() != "" else "Patron"
	Session.address = _address.text.strip_edges()
	get_tree().change_scene_to_file("res://scenes/nuit.tscn")
