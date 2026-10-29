extends Node3D
# Sandbox map: 200 x 200 m ground, sun, default sky, and 4 crates to play with. The "Maps" tab
# loads one decor of the original games far from the ground and moves the player into it.

const GROUND_SIZE := 200.0
const SPAWN_DISTANCE := 3.0
const MenuScene := preload("res://scenes/spawn_menu.tscn")
# Physical position of QWERTY's Q (GMod's spawn key): the "A" key on AZERTY, so it never
# collides with the movement keys, which are physical positions too.
const MENU_KEY := KEY_Q
const Sound := preload("res://scripts/sound.gd")
const MapLoader := preload("res://scripts/map_loader.gd")
const MAP_ORIGIN := Vector3(1000, 0, 0)  # away from the ground and what was spawned on it
const MAP_FALL_MARGIN := 30.0

@onready var spawner: Node3D = $Spawner
@onready var player: CharacterBody3D = $Player

var menu: Control
var status_label: Label
var current_map: Node3D


func _ready() -> void:
	spawner.adult_area = true  # the sandbox is an adult area: scenes are allowed here
	_build_environment()
	_build_ground()
	_build_hud()
	Sound.music("music_sandbox")
	for i in 4:
		spawner.spawn("crate", Transform3D(Basis(), Vector3(-3.0 + i * 2.0, 0.5, -4.0)))


func spawn_in_front(id: String) -> void:
	if get_node("/root/Catalog").get_entry(id).get("kind") == "map":
		load_map(id)
		return
	var forward := -player.global_basis.z
	var pos := player.global_position + forward * SPAWN_DISTANCE + Vector3.UP * 0.5
	spawner.spawn(id, Transform3D(player.global_basis, pos))


# Replaces the visited map; the "Terrain" entry (no glb) brings the player back to the ground.
func load_map(id: String) -> void:
	var entry: Dictionary = get_node("/root/Catalog").get_entry(id)
	if current_map != null:
		remove_child(current_map)  # out of the physics space now, not at the end of the frame
		current_map.queue_free()
		current_map = null
	var start := Vector3(0, 1, 0)
	var fall := -50.0
	if entry.get("glb"):
		current_map = MapLoader.build(entry["glb"])
		if current_map == null:
			return
		current_map.name = "Map"
		current_map.position = MAP_ORIGIN
		add_child(current_map)
		start = MapLoader.spawn_point(current_map)
		fall = MapLoader.bounds(current_map).position.y - MAP_FALL_MARGIN
	player.global_position = start
	player.velocity = Vector3.ZERO
	player.spawn_point = start
	player.respawn_y = fall


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == MENU_KEY:
		menu.toggle()


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	hud.add_child(crosshair)
	status_label = Label.new()
	# The headless display server (tests) cannot map physical keys to labels.
	var key := "Q" if DisplayServer.get_name() == "headless" \
		else OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(MENU_KEY))
	status_label.text = "%s : menu  |  clic : outil  |  molette : changer d'outil  |  E : poser  |  V : vue  |  F : lampe  |  N : vol" % key
	status_label.position = Vector2(16, 16)
	hud.add_child(status_label)
	menu = MenuScene.instantiate()
	hud.add_child(menu)
	menu.spawn_requested.connect(spawn_in_front)
	player.tool_gun.status_changed.connect(func(text): status_label.text = text)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var shape := BoxShape3D.new()
	shape.size = Vector3(GROUND_SIZE, 1.0, GROUND_SIZE)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = -0.5
	ground.add_child(col)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.45, 0.4)
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	ground.add_child(mi)
	add_child(ground)
