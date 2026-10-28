extends Node3D
# Sandbox map: 200 x 200 m ground, sun, default sky, and 4 crates to play with.

const GROUND_SIZE := 200.0
const SPAWN_DISTANCE := 3.0
const MenuScene := preload("res://scenes/spawn_menu.tscn")
# Physical position of QWERTY's Q (GMod's spawn key): the "A" key on AZERTY, so it never
# collides with the movement keys, which are physical positions too.
const MENU_KEY := KEY_Q
const Sound := preload("res://scripts/sound.gd")

@onready var spawner: Node3D = $Spawner
@onready var player: CharacterBody3D = $Player

var menu: Control
var status_label: Label


func _ready() -> void:
	spawner.adult_area = true  # the sandbox is an adult area: scenes are allowed here
	_build_environment()
	_build_ground()
	_build_hud()
	Sound.music("music_sandbox")
	for i in 4:
		spawner.spawn("crate", Transform3D(Basis(), Vector3(-3.0 + i * 2.0, 0.5, -4.0)))


func spawn_in_front(id: String) -> void:
	var forward := -player.global_basis.z
	var pos := player.global_position + forward * SPAWN_DISTANCE + Vector3.UP * 0.5
	spawner.spawn(id, Transform3D(player.global_basis, pos))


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
