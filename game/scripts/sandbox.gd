extends Node3D
# Sandbox map: 200 x 200 m ground, sun, default sky, and 4 crates to play with.

const GROUND_SIZE := 200.0

@onready var spawner: Node3D = $Spawner


func _ready() -> void:
	_build_environment()
	_build_ground()
	for i in 4:
		spawner.spawn("crate", Transform3D(Basis(), Vector3(-3.0 + i * 2.0, 0.5, -4.0)))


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
