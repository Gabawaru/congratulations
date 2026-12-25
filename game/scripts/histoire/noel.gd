extends Node3D
# Christmas in the town, from the first of December to the tenth of January: the tree of the park and its presents, the
# garlands hung from one house to the other, small trees, snowmen, the sleigh. And what falls from the sky, all year
# round: the snow, or the rain (story.weather).

const Car := preload("res://scripts/histoire/car.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Sound := preload("res://scripts/sound.gd")

const HIGH := 5.3  # of the garlands, over the street
const WALL := 32

static var season := -1  # 0 or 1: decided by a test or a picture, else by the calendar
var on := false
var story: Node3D
var _hung := false
var _things: Array[Node3D] = []
var _snow: MeshInstance3D
var _rain: MeshInstance3D
var _patter: AudioStreamPlayer
var _bells := 6.0


static func is_season() -> bool:
	if season >= 0:
		return season == 1
	var now := Time.get_date_dict_from_system()
	return now.month == 12 or now.month == 1 and now.day <= 10


func setup(of: Node3D, winter: bool) -> void:
	story = of
	on = winter
	Missions.winter = winter
	var many := 420 if Quality.on_phone() else 900
	if winter:
		_snow = _falling(many, {"size": Vector2(0.055, 0.055), "speed": 1.35, "sway": 0.55, "wind": Vector2(0.5, 0.2), "color": Color.WHITE, "strength": 0.95})
	_rain = _falling(many, {"size": Vector2(0.012, 0.6), "speed": 13.0, "sway": 0.0, "wind": Vector2(1.6, 0.6), "color": Color(0.8, 0.88, 1.0), "strength": 0.42, "streak": true})
	_rain.visible = false


func _falling(many: int, look: Dictionary) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in many:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf())
		var two := Vector2(rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			uv.append(c)
			uv2.append(two)
		idx.append_array([k * 4, k * 4 + 1, k * 4 + 2, k * 4, k * 4 + 2, k * 4 + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/town_fall.gdshader")
	for key: String in look:
		material.set_shader_parameter(key, look[key])
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = material
	out.custom_aabb = AABB(Vector3.ONE * -900.0, Vector3.ONE * 1800.0)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.sorting_offset = 50.0
	add_child(out)
	return out


# --- the decorations ---

func _thing(model: String, at: Vector3, yaw := 0.0, size := Vector3.ONE, solid := 0.0) -> void:
	var node := Car.thing(model)
	add_child(node)
	node.global_position = at
	node.rotation.y = yaw
	node.scale = size
	_things.append(node)
	if solid > 0.0:
		var body := StaticBody3D.new()
		body.collision_layer = WALL
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var tube := CylinderShape3D.new()
		tube.radius = solid
		tube.height = 2.0
		shape.shape = tube
		shape.position.y = 1.0
		body.add_child(shape)
		add_child(body)
		body.global_position = at


func _hang() -> void:
	_hung = true
	var foot := Places.at("park_east")
	var tree := Vector3.INF
	for a in 16:  # beside the place where one stands, with room all round
		var q := Roads.flat(foot) + Vector2.from_angle(a * TAU / 16.0) * 3.4
		var free := true
		for b in 12:
			free = free and Roads.can_stand(q + Vector2.from_angle(b * TAU / 12.0) * 1.7)
		if free and Roads.can_stand(q):
			tree = Vector3(q.x, foot.y, q.y)
			break
	if tree != Vector3.INF:
		_thing("sapin", tree, 0.4, Vector3.ONE, 0.55)
		for k in 7:
			var way := Vector2.from_angle(k * 0.93 + 0.3) * (1.35 + 0.25 * (k % 3))
			_thing("cadeau" if k % 2 == 0 else "cadeau_b", tree + Vector3(way.x, 0, way.y), k * 1.3, Vector3.ONE * (0.8 + 0.15 * (k % 3)))
		for a in 16:
			var q := Roads.flat(tree) + Vector2.from_angle(a * TAU / 16.0 + 1.0) * 5.2
			if Roads.can_stand(q) and Roads.can_stand(q + Vector2(1.4, 0)) and Roads.can_stand(q - Vector2(1.4, 0)) and q.distance_to(Roads.flat(foot)) > 3.0:
				_thing("traineau", Vector3(q.x, foot.y, q.y), 0.9, Vector3.ONE, 1.0)
				break
	for spot: String in ["park_lawn", "faculty", "statue", "station", "mairie", "pier"]:
		var at := _beside(spot, 3.2, 0.7)
		if at != Vector3.INF:
			var to := Places.at(spot) - at
			_thing("bonhomme", at, atan2(to.x, to.z), Vector3.ONE, 0.45)
	for spot: String in ["pizzeria", "casino", "cafe", "journal", "clinique", "poste", "auto_porte", "brigade", "flat_gate", "boutique2", "boutique7", "boutique14"]:
		if not Places.has(spot):
			continue
		var facing := Places.facing(spot)
		var off := Vector3(2.5, 0, 0) if spot != "pizzeria" else Vector3(3.4, 0, -0.6)  # there, people talk in front of the door
		for side: float in [-1.0, 1.0]:
			var at := Places.at(spot) + (off * Vector3(side, 1, 1)).rotated(Vector3.UP, facing)
			if Roads.can_stand(Roads.flat(at)):
				_thing("sapin_petit" if spot != "pizzeria" else "sucre", at, facing, Vector3.ONE, 0.3)
	_garlands()


func _beside(spot: String, far: float, room: float) -> Vector3:
	var p := Places.at(spot)
	for a in 16:
		var q := Roads.flat(p) + Vector2.from_angle(a * TAU / 16.0 + 0.6) * far
		var free := Roads.can_stand(q)
		for b in 8:
			free = free and Roads.can_stand(q + Vector2.from_angle(b * TAU / 8.0) * room)
		if free:
			return Vector3(q.x, p.y, q.y)
	return Vector3.INF


# From one front to the one across the street: only where both hold it.
func _garlands() -> void:
	var space := get_world_3d().direct_space_state
	var hung: Array[Vector2] = []
	for road: Vector2i in Roads.streets():
		for step in 2:
			for across: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
				var middle := Roads.at(road) + across.orthogonal() * (step * 7.0 - 3.5)
				var ends: Array[Vector3] = []
				for s: float in [-1.0, 1.0]:
					var from := Vector3(middle.x, HIGH, middle.y)
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(across.x, 0, across.y) * 10.0 * s, WALL))
					if not hit.is_empty() and absf(hit.normal.dot(Vector3(across.x, 0, across.y))) > 0.9:
						ends.append(hit.position)
				if ends.size() < 2:
					continue
				var long := ends[0].distance_to(ends[1])
				var centre := Vector2(ends[0].x + ends[1].x, ends[0].z + ends[1].z) / 2.0
				if long < 9.0 or hung.any(func(h: Vector2) -> bool: return h.distance_to(centre) < 25.0):
					continue
				hung.append(centre)
				_thing("guirlande", Vector3(centre.x, HIGH, centre.y), 0.0 if across == Vector2.RIGHT else PI / 2.0, Vector3(long / 8.0, 1.25, 1.0))


# --- every frame ---

func draw(delta: float, eye: Vector3) -> void:
	var out: bool = story.land == "ville"
	if on and out and not _hung:
		_hang()
	for node in _things:
		node.visible = out and node.global_position.distance_squared_to(eye) < 120.0 * 120.0
	if Engine.get_process_frames() % 30 == 0 and out and not _things.is_empty():
		for k in 6:  # their light follows the hour, a few at a time
			var node := _things[(Engine.get_process_frames() / 30 * 6 + k) % _things.size()]
			Car.light_thing(node, story.town, node.global_position)
	var outside: bool = out and story.town.room_at(eye) == ""
	if _snow != null:
		_snow.visible = outside and story.weather.snow > 0.0
	_rain.visible = outside and story.weather.rain > 0.02
	if _rain.visible:
		_rain.material_override.set_shader_parameter("amount", story.weather.rain)
	_hear(out, delta)


func _hear(out: bool, delta: float) -> void:
	var much: float = story.weather.rain if out else 0.0
	if much > 0.02 and _patter == null:
		var sfx := get_node_or_null("/root/Sfx")
		if sfx == null:
			return
		_patter = AudioStreamPlayer.new()
		_patter.stream = sfx.looped("rain")
		add_child(_patter)
		_patter.play()
	if _patter != null:
		_patter.volume_db = linear_to_db(maxf(0.0001, much * (0.3 if story.town.room_at(story.ear()) == "" else 0.1)))
		if much <= 0.0:
			_patter.queue_free()
			_patter = null
	if on and out:
		_bells -= delta
		if _bells <= 0.0:
			_bells = randf_range(14.0, 30.0)
			Sound.at("sleigh", Places.at("park_east"), -12.0, 45.0)
