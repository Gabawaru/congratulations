extends Node3D
# The ground-floor restaurant, built from primitives in the Pizza Planet x retro-diner palette.
# Front wall at +z with the yellow glass door; a barrier at z = BARRIER_Z with the entry
# turnstile (left) and exit turnstile (right); the counter faces the dining room, the oven and
# drinks fountain stand behind it; tables in the dining room; a small stage at the back.

const StationScript := preload("res://scripts/restaurant/station.gd")

const HALF_WIDTH := 12.0
const HALF_DEPTH := 9.0
const WALL_HEIGHT := 4.5
const BARRIER_Z := 4.0
const TURNSTILE_X := 6.5
const SIGN_TEXT := "PIZZERIA ORBITALE"

const NIGHT_BLUE := Color(0.08, 0.1, 0.25)
const CHERRY := Color(0.75, 0.08, 0.15)
const CREAM := Color(0.95, 0.9, 0.78)
const NEON_YELLOW := Color(1.0, 0.85, 0.2)
const NEON_BLUE := Color(0.3, 0.7, 1.0)
const CHROME := Color(0.8, 0.82, 0.85)

const TABLE_SPOTS := [
	Vector3(-7, 0, -2), Vector3(-2.5, 0, -2), Vector3(2.5, 0, -2), Vector3(7, 0, -2),
	Vector3(-7, 0, -5.5), Vector3(-2.5, 0, -5.5), Vector3(2.5, 0, -5.5), Vector3(7, 0, -5.5),
]

var oven: StaticBody3D
var fountain: StaticBody3D
var staff_spot := Vector3(0, 0, 2.6)
var _tables := 0


func _ready() -> void:
	_build_shell()
	_build_entrance()
	_build_counter_and_kitchen()
	_build_stage()
	set_table_count(4)


# Customer route (see customer.gd); chairs stand 0.9 m in front of each table.
func route() -> Dictionary:
	var chairs := []
	for i in _tables:
		chairs.append(TABLE_SPOTS[i] + Vector3(0, 0, 0.9))
	return {
		"door": Vector3(-0.5, 0, HALF_DEPTH + 1.5),
		"turnstile_in": Vector3(-TURNSTILE_X, 0, BARRIER_Z),
		"counter": Vector3(-1.2, 0, 0.6),
		"tables": chairs,
		"turnstile_out": Vector3(TURNSTILE_X, 0, BARRIER_Z),
		"exit": Vector3(0.5, 0, HALF_DEPTH + 1.5),
	}


func set_table_count(n: int) -> void:
	while _tables < mini(n, TABLE_SPOTS.size()):
		var p: Vector3 = TABLE_SPOTS[_tables]
		_box("Table%d" % _tables, Vector3(1.2, 0.08, 1.2), p + Vector3(0, 0.75, 0), CREAM)
		_box("TableFoot%d" % _tables, Vector3(0.15, 0.75, 0.15), p + Vector3(0, 0.375, 0), CHROME)
		_box("Chair%d" % _tables, Vector3(0.5, 0.45, 0.5), p + Vector3(0, 0.225, 0.9), CHERRY)
		_tables += 1


func _build_shell() -> void:
	_box("Floor", Vector3(HALF_WIDTH * 2, 0.2, HALF_DEPTH * 2), Vector3(0, -0.1, 0), CREAM)
	_box("Ceiling", Vector3(HALF_WIDTH * 2, 0.2, HALF_DEPTH * 2), Vector3(0, WALL_HEIGHT + 0.1, 0), NIGHT_BLUE)
	_box("WallBack", Vector3(HALF_WIDTH * 2, WALL_HEIGHT, 0.3), Vector3(0, WALL_HEIGHT / 2, -HALF_DEPTH), NIGHT_BLUE)
	_box("WallLeft", Vector3(0.3, WALL_HEIGHT, HALF_DEPTH * 2), Vector3(-HALF_WIDTH, WALL_HEIGHT / 2, 0), NIGHT_BLUE)
	_box("WallRight", Vector3(0.3, WALL_HEIGHT, HALF_DEPTH * 2), Vector3(HALF_WIDTH, WALL_HEIGHT / 2, 0), NIGHT_BLUE)
	# Outside ground so customers and the player can stand at the door.
	_box("Sidewalk", Vector3(HALF_WIDTH * 2, 0.2, 8), Vector3(0, -0.1, HALF_DEPTH + 4), Color(0.5, 0.5, 0.52))
	for i in 3:
		var light := OmniLight3D.new()
		light.light_color = NEON_BLUE if i != 1 else NEON_YELLOW
		light.omni_range = 12.0
		light.light_energy = 1.4
		light.position = Vector3(-7 + i * 7, WALL_HEIGHT - 0.5, -3)
		add_child(light)


func _build_entrance() -> void:
	# Front wall with a doorway, framed by yellow-tinted glass panels (open, no collision).
	var door_half := 1.6
	var side := HALF_WIDTH - door_half
	_box("FrontLeft", Vector3(side, WALL_HEIGHT, 0.3), Vector3(-(door_half + side / 2), WALL_HEIGHT / 2, HALF_DEPTH), NIGHT_BLUE)
	_box("FrontRight", Vector3(side, WALL_HEIGHT, 0.3), Vector3(door_half + side / 2, WALL_HEIGHT / 2, HALF_DEPTH), NIGHT_BLUE)
	_box("FrontTop", Vector3(door_half * 2, 1.5, 0.3), Vector3(0, WALL_HEIGHT - 0.75, HALF_DEPTH), NIGHT_BLUE)
	for sx in [-1, 1]:
		var glass := _box("GlassDoor%s" % ("L" if sx < 0 else "R"), Vector3(0.06, 2.9, 1.4),
			Vector3(sx * (door_half - 0.05), 1.45, HALF_DEPTH + 0.75), Color(1.0, 0.85, 0.3, 0.35), false)
		glass.get_child(0).material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var sign := Label3D.new()
	sign.text = SIGN_TEXT
	sign.font_size = 160
	sign.modulate = NEON_YELLOW
	sign.outline_modulate = CHERRY
	sign.position = Vector3(0, WALL_HEIGHT + 0.6, HALF_DEPTH + 0.2)
	add_child(sign)
	var entry_light := OmniLight3D.new()
	entry_light.light_color = NEON_YELLOW
	entry_light.omni_range = 7.0
	entry_light.position = Vector3(0, 3.2, HALF_DEPTH - 1)
	add_child(entry_light)
	# Barrier with the two turnstiles: entry on the left, exit on the right.
	var gap := 0.7
	_box("RailLeft", Vector3(HALF_WIDTH - TURNSTILE_X - gap, 1.0, 0.15), Vector3(-(TURNSTILE_X + gap + (HALF_WIDTH - TURNSTILE_X - gap) / 2), 0.5, BARRIER_Z), CHROME)
	_box("RailRight", Vector3(HALF_WIDTH - TURNSTILE_X - gap, 1.0, 0.15), Vector3(TURNSTILE_X + gap + (HALF_WIDTH - TURNSTILE_X - gap) / 2, 0.5, BARRIER_Z), CHROME)
	_box("RailMiddle", Vector3((TURNSTILE_X - gap) * 2, 1.0, 0.15), Vector3(0, 0.5, BARRIER_Z), CHROME)
	for sx in [-1, 1]:
		var post := _box("Turnstile%s" % ("In" if sx < 0 else "Out"), Vector3(0.25, 1.0, 0.25),
			Vector3(sx * TURNSTILE_X + 0.55, 0.5, BARRIER_Z), CHERRY)
		var arm := MeshInstance3D.new()
		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(0.5, 0.05, 0.05)
		arm.mesh = arm_mesh
		arm.position = Vector3(-0.35, 0.35, 0)
		post.add_child(arm)
		var tag := Label3D.new()
		tag.text = "ENTRÉE" if sx < 0 else "SORTIE"
		tag.font_size = 48
		tag.position = Vector3(0, 0.75, 0)
		post.add_child(tag)


func _build_counter_and_kitchen() -> void:
	_box("Counter", Vector3(6, 1.1, 0.9), Vector3(0, 0.55, 1.6), CHERRY)
	_box("CounterTop", Vector3(6.2, 0.08, 1.1), Vector3(0, 1.14, 1.6), CHROME)
	oven = _station("Four", ["pizza", "fries"], Vector3(-2.2, 0, 3.4), Color(0.25, 0.25, 0.28))
	fountain = _station("Fontaine à Cosmo-Cola", ["cola"], Vector3(2.2, 0, 3.4), NEON_BLUE)


func _build_stage() -> void:
	_box("Stage", Vector3(6, 0.5, 2.5), Vector3(0, 0.25, -HALF_DEPTH + 1.4), CHERRY)
	var curtain := _box("Curtain", Vector3(6, 3.5, 0.1), Vector3(0, 2.25, -HALF_DEPTH + 0.2), Color(0.45, 0.1, 0.5), false)
	curtain.name = "Curtain"


func _station(title: String, items: Array, pos: Vector3, color: Color) -> StaticBody3D:
	var s: StaticBody3D = StationScript.new()
	s.name = title
	s.station_name = title
	s.items = items
	s.position = pos
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.2, 1.2, 0.9)
	mi.mesh = mesh
	mi.position.y = 0.6
	mi.material_override = _mat(color)
	s.add_child(mi)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	col.shape = shape
	col.position.y = 0.6
	s.add_child(col)
	var label := Label3D.new()
	label.text = title
	label.font_size = 40
	label.position = Vector3(0, 1.5, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.add_child(label)
	add_child(s)
	return s


func _box(title: String, size: Vector3, pos: Vector3, color: Color, solid := true) -> Node3D:
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	root.name = title
	root.position = pos
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = _mat(color)
	root.add_child(mi)
	if solid:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		root.add_child(col)
	add_child(root)
	return root


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	return m
