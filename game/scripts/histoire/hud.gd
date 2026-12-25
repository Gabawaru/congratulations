extends Control
# What is drawn over the town all the time: the round map with the way to follow, energy and breath, the speed or what one
# holds. The map turns with the player: what is ahead is up.

const Roads := preload("res://scripts/histoire/roads.gd")
const Town := preload("res://scripts/histoire/town.gd")
const Quest := preload("res://scripts/histoire/quest.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Style := preload("res://scripts/nuit/style.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const WORLD := Vector2(336, 238)  # metres on the map's picture
const SEA := Color(0.07, 0.13, 0.2)
const ROOMS := {"underground": "Underground", "bureau": "Au bureau", "c1": "Chez quelqu'un", "c2": "La villa", "c3": "La bijouterie", "c4": "La banque"}
const WEAPONS := {"impulsion": "Pistolet à impulsions", "peinture": "Lance-peinture", "confettis": "Canon à confettis"}

var story: Node3D
var waypoint := Vector2.INF  # where the player asked to go, on the phone's map
var show_map := true
var _metres := 46.0  # from the middle to the edge
var _way := PackedVector2Array()
var _way_left := 0.0
var _goal := Vector2.INF
var _missions: Array = []  # [who, title] of those one could begin
var _r := 104.0
var _c := Vector2.ZERO
var _yaw := 0.0
var _me := Vector2.ZERO


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree() or story == null or not story.ready_to_play:
		return
	_way_left -= delta
	if _way_left <= 0.0:
		_way_left = 0.7
		_find_way()
	var far: float = 46.0 if story.ride == null else 74.0 + absf(story.ride.speed) * 1.3
	_metres = lerpf(_metres, far, minf(1.0, delta * 2.0))
	queue_redraw()


# What to follow: the step under way, or the place chosen on the map.
func goal() -> Vector2:
	for m: Array in story.quest.live.get("marks", []):
		if m[1] in ["goal", "car", "person", "thing", "zone"]:
			return Roads.flat(story.quest.seen_at(m[0]))
	if waypoint == Vector2.INF:
		for m: Array in story.events.marks():
			if m[1] in ["goal", "car", "person", "thing"]:
				return Roads.flat(m[0])
	return waypoint


func _find_way() -> void:
	_missions = [] if story.model.busy() else story.model.open_missions().map(func(m: Dictionary) -> Array: return [m.who, m.title])
	_way = PackedVector2Array()
	var me := Roads.flat(story.ear())
	if waypoint != Vector2.INF and me.distance_to(waypoint) < 9.0:
		waypoint = Vector2.INF
	_goal = goal()
	if story.land != "ville" or _goal == Vector2.INF or _goal.distance_to(me) < 22.0:
		return
	_way = Roads.route(me, _goal)
	if not _way.is_empty():
		# from where one stands, not from the middle of the first tile behind
		if _way.size() > 1 and me.distance_to(_way[1]) < _way[0].distance_to(_way[1]) + 4.0:
			_way.remove_at(0)
		_way.insert(0, me)
		_way.append(_goal)


func _to_map(p: Vector2) -> Vector2:
	return _c + ((p - _me) / _metres * _r).rotated(_yaw)


func _dot(p: Vector2, color: Color, r := 5.0, keep := false) -> void:
	var at := _to_map(p) - _c
	if at.length() > _r - r - 2.0:
		if not keep:
			return
		at = at.normalized() * (_r - r - 2.0)
	draw_circle(_c + at, r + 1.6, Color(0, 0, 0, 0.65), true, -1.0, true)
	draw_circle(_c + at, r, color, true, -1.0, true)


func write(at: Vector2, text: String, px: int, color := Color.WHITE, side := 0.0) -> void:
	var font := ThemeDB.fallback_font
	var from := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * side, 0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.75))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _bar(r: Rect2, share: float, color: Color) -> void:
	draw_rect(r.grow(1.0), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(share, 0.0, 1.0), r.size.y)), color)


func _draw() -> void:
	if story == null or not story.ready_to_play:
		return
	_r = 72.0 if Pad.touch else 104.0
	_c = Vector2(12 + _r, 12 + _r) if Pad.touch else Vector2(20 + _r, size.y - 44 - _r)
	_me = Roads.flat(story.ear())
	_yaw = story.player.rotation.y if story.ride == null else story._cam_yaw
	if show_map:
		_draw_map()
	var under := _c.y + _r + 9.0
	_bar(Rect2(_c.x - _r, under, _r * 2.0, 7), story.energy / story.FULL, Color(0.9, 0.3, 0.3) if story.energy < 35.0 else Color(0.4, 0.85, 0.5))
	if story.ride == null:
		_bar(Rect2(_c.x - _r, under + 11, _r * 2.0, 5), story.stamina / story.FULL, Color(0.45, 0.7, 1.0))
		if story.battery < 99.0:
			_bar(Rect2(_c.x - _r, under + 20, _r * 2.0, 4), story.battery / 100.0, Color(1.0, 0.85, 0.35))
	elif story.ride.engine >= 2:
		_bar(Rect2(_c.x - _r, under + 11, _r * 2.0, 5), story.ride.nitro(), Color(0.4, 0.9, 1.0))
	_draw_corner()


func _draw_map() -> void:
	draw_circle(_c, _r + 3.0, Color(0, 0, 0, 0.6), true, -1.0, true)
	if story.land != "ville":
		draw_circle(_c, _r, Color(0.09, 0.08, 0.12, 0.92), true, -1.0, true)
		write(_c + Vector2(0, 6), ROOMS.get(story.land, ""), 16, Color(1, 1, 1, 0.8), 0.5)
		_draw_near()
		_draw_me()
		return
	draw_circle(_c, _r, SEA, true, -1.0, true)
	var picture := Town.picture("map")
	if picture != null:
		var points := PackedVector2Array()
		var where := PackedVector2Array()
		for k in 48:
			var way := Vector2.from_angle(TAU * k / 48.0)
			points.append(_c + way * _r)
			where.append((_me + (way * _metres).rotated(-_yaw)) / WORLD)
		draw_colored_polygon(points, Color(0.86, 0.86, 0.92), where, picture)
	var before := Vector2.INF
	for k in _way.size() - 1:
		var steps := maxi(1, int(_way[k].distance_to(_way[k + 1]) / 5.0))
		for s in steps + 1:
			var at := _to_map(_way[k].lerp(_way[k + 1], float(s) / steps))
			if at.distance_to(_c) > _r - 3.0:
				before = Vector2.INF
				continue
			if before != Vector2.INF:
				draw_line(before, at, Color(0.95, 0.35, 0.95, 0.95), 5.0, true)
			before = at
	_draw_near()
	var north := Vector2(0, -1).rotated(_yaw) * (_r + 1.0)
	draw_circle(_c + north, 9.0, Color(0.05, 0.04, 0.07, 0.95), true, -1.0, true)
	write(_c + north + Vector2(0, 5), "N", 13, Color.WHITE, 0.5)
	_draw_me()


# Everything that has its dot: cars, people, those who look for the player, what to reach.
func _draw_near() -> void:
	for id: int in story.cars:
		if id >= story.OWNED and id < story.BORROWED - 100 and story.cars[id] != story.ride:
			_dot(Roads.flat(story.cars[id].global_position), Color(0.75, 0.6, 1.0), 4.0)
	for who: String in story.friends.ones:
		var at: Vector3 = story.friends.at(who)
		if at != Vector3.INF and not who.begins_with("c") and Folk.WHO[who].get("home", "") != "":
			_dot(Roads.flat(at), Folk.WHO[who].color, 4.0)
	for m: Array in _missions:
		var at: Vector3 = story.friends.at(m[0])
		if at != Vector3.INF:
			_dot(Roads.flat(at), Style.AMBER, 7.0, true)
			var p := _to_map(Roads.flat(at)) - _c
			write(_c + p.limit_length(_r - 9.0) + Vector2(0, 5), "!", 14, Color.BLACK, 0.5)
	for o: Dictionary in story.units.ones:
		if o.get("gone", false) or story.land_of(o.at) != story.land:
			continue
		var color := Color(1.0, 0.3, 0.25) if o.role in ["agent", "fusible", "hunter", "guard", "owner", "boss", "colleague"] else Color(1, 0.8, 0.3)
		if o.role in ["guard", "owner", "boss", "colleague"] and o.stun <= 0.0:
			var from := _to_map(Roads.flat(o.at))
			var far := _r / _metres * 9.0
			if from.distance_to(_c) < _r - 14.0:
				var cone := PackedVector2Array([from])
				for k in 6:
					cone.append(from + (Vector2(sin(o.yaw), cos(o.yaw)) * far).rotated(_yaw + lerpf(-0.55, 0.55, k / 5.0)))
				draw_colored_polygon(cone, Color(color, 0.25))
		_dot(Roads.flat(o.at), Color(0.5, 0.5, 0.5) if o.stun > 0.0 else color, 4.5)
	for v: Dictionary in story.units.vans:
		if v.on:
			_dot(Roads.flat(v.car.global_position), Color(0.35, 0.55, 1.0) if v.role == "bar" and Time.get_ticks_msec() % 600 < 300 else Color(1.0, 0.25, 0.25), 6.0, v.role != "rival")
	for id: int in story.peers:
		if id != story.me() and story.peer_pos(id) != Vector3.INF and story.land_of(story.peer_pos(id)) == story.land:
			_dot(Roads.flat(story.peer_pos(id)), Color(0.55, 1.0, 0.8), 5.5, true)
	if waypoint != Vector2.INF and story.land == "ville":
		_dot(waypoint, Color(0.95, 0.35, 0.95), 6.0, true)
	for m: Array in story.quest.live.get("marks", []) + story.events.marks():
		var first: bool = m[1] != "next"
		_dot(Roads.flat(story.quest.seen_at(m[0])), Quest.COLORS.get(m[1], Quest.COLORS.goal), 7.0 if first else 4.0, first)


func _draw_me() -> void:
	var turn: float = 0.0 if story.ride == null else _yaw - story.ride.rotation.y
	var points := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -11), Vector2(8, 9), Vector2(0, 5), Vector2(-8, 9)]:
		points.append(_c + p.rotated(turn))
	draw_colored_polygon(points, Color.WHITE)
	points.append(points[0])
	draw_polyline(points, Color(0, 0, 0, 0.8), 1.5, true)


# Bottom right: how fast one drives, what one holds.
func _draw_corner() -> void:
	var at := Vector2(size.x / 2.0, size.y - 20) if Pad.touch else Vector2(size.x - 26, size.y - 30)
	var side := 0.5 if Pad.touch else 1.0
	if story.ride != null:
		write(at, "%d km/h" % int(absf(story.ride.speed) * 3.6), 30, Color.WHITE, side)
	elif story.arms.held != "":
		write(at, WEAPONS.get(story.arms.held, ""), 20, Color.WHITE, side)
		var wide := 170.0
		_bar(Rect2(at.x - wide * side, at.y + 9, wide, 6), story.arms.charge, Style.AMBER if story.arms.charge > 0.25 else Style.RED)
