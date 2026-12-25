extends Control
# The map of the town on the phone: a touch or a click puts the goal of the GPS there. The names of the places are here,
# for the list beside it and for the words that say where someone is.

signal chosen(at: Vector2)

const Town := preload("res://scripts/histoire/town.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Quest := preload("res://scripts/histoire/quest.gd")
const Style := preload("res://scripts/nuit/style.gd")
const WORLD := Vector2(336, 238)
# spot: [name, colour]
const KNOWN := {
	"flat": ["Chez toi", Color(0.55, 0.9, 0.6)], "pizzeria": ["Frenni Fazx", Color(1.0, 0.5, 0.45)], "underground": ["L'Underground", Color(0.95, 0.45, 0.95)], "garage": ["Garage d'Inès", Color(1.0, 0.6, 0.25)],
	"auto": ["Auto Néon", Color(0.5, 0.9, 1.0)], "planque_porte": ["La planque", Color(0.7, 0.65, 0.85)], "casino": ["Casino", Color(1.0, 0.82, 0.3)], "arcade": ["Salle d'arcade", Color(0.6, 0.7, 1.0)],
	"cafe": ["Café Rideau", Color(0.75, 0.55, 0.4)], "journal": ["Le Petit Néon", Color(0.9, 0.9, 0.85)], "faculty": ["La fac", Color(0.65, 0.8, 1.0)], "brigade": ["La Brigade", Color(0.4, 0.55, 1.0)],
	"pound": ["La fourrière", Color(0.6, 0.6, 0.65)], "airport": ["Aérogare", Color(0.8, 0.9, 1.0)], "station": ["Station-service", Color(0.95, 0.75, 0.4)], "mairie": ["Mairie", Color(0.95, 0.9, 0.7)],
	"clinique": ["Clinique", Color(1.0, 0.45, 0.5)], "pompiers": ["Pompiers", Color(1.0, 0.4, 0.3)], "poste": ["Poste", Color(1.0, 0.85, 0.35)], "kiosk": ["Kiosque du parc", Color(0.55, 0.85, 0.5)],
	"beach": ["Plage", Color(1.0, 0.9, 0.6)], "pier": ["Jetée, grande roue", Color(0.95, 0.65, 0.8)], "stage_front": ["Scène de la plage", Color(0.95, 0.5, 0.7)], "gym": ["Gymnase", Color(0.8, 0.95, 0.5)],
	"boutique2": ["Boulevard, Friperie", Color(0.8, 0.75, 0.95)], "boutique11": ["La banque", Color(0.6, 0.9, 0.7)], "neotronique": ["Néotronique", Color(0.6, 1.0, 1.0)], "dock": ["Le quai du port", Color(0.55, 0.7, 0.8)],
}

var story: Node3D
var goal := Vector2.INF


func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_CROSS


# The place whose name says best where that is.
static func name_near(p: Vector3) -> String:
	var best := ""
	var least := 60.0
	for spot: String in KNOWN:
		var d := Places.at(spot).distance_to(p)
		if d < least:
			least = d
			best = KNOWN[spot][0]
	return best if best != "" else "En ville"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		goal = event.position / size * WORLD
		chosen.emit(goal)
		queue_redraw()
		accept_event()


func _at(p: Vector2) -> Vector2:
	return p / WORLD * size


func _dot(p: Vector2, color: Color, r: float) -> void:
	draw_circle(_at(p), r + 1.5, Color(0, 0, 0, 0.7), true, -1.0, true)
	draw_circle(_at(p), r, color, true, -1.0, true)


func _draw() -> void:
	var picture := Town.picture("map")
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.13, 0.2))
	if picture != null:
		draw_texture_rect(picture, Rect2(Vector2.ZERO, size), false)
	var me := Roads.flat(story.ear())
	if goal != Vector2.INF and story.land == "ville":
		var way := Roads.route(me, goal)
		if way.size() > 1:
			var points := PackedVector2Array([_at(me)])
			for p in way:
				points.append(_at(p))
			points.append(_at(goal))
			draw_polyline(points, Color(0.95, 0.35, 0.95, 0.9), 3.5, true)
	var font := ThemeDB.fallback_font
	for spot: String in KNOWN:
		var p := Roads.flat(Places.at(spot))
		_dot(p, KNOWN[spot][1], 4.0)
	for who: String in story.friends.ones:
		var at: Vector3 = story.friends.at(who)
		if at != Vector3.INF and Folk.WHO.has(who) and Folk.WHO[who].get("home", "") != "" and story.land_of(at) == "ville":
			_dot(Roads.flat(at), Folk.WHO[who].color, 3.0)
	if not story.model.busy():
		for m: Dictionary in story.model.open_missions():
			var at: Vector3 = story.friends.at(m.who)
			if at != Vector3.INF and story.land_of(at) == "ville":
				_dot(Roads.flat(at), Style.AMBER, 7.0)
				draw_string(font, _at(Roads.flat(at)) + Vector2(-3, 5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.BLACK)
	for m: Array in story.quest.live.get("marks", []) + story.events.marks():
		if story.land_of(m[0]) == "ville":
			_dot(Roads.flat(m[0]), Quest.COLORS.get(m[1], Quest.COLORS.goal), 6.0)
	if goal != Vector2.INF:
		_dot(goal, Color(0.95, 0.35, 0.95), 7.0)
	for id: int in story.peers:
		var p: Vector3 = story.peer_pos(id)
		if p != Vector3.INF and story.land_of(p) == "ville":
			_dot(Roads.flat(p), Color.WHITE if id == story.me() else Color(0.55, 1.0, 0.8), 6.0)
