extends CharacterBody3D
# Sandbox player. Movement keys are physical positions (WASD on QWERTY = ZQSD on AZERTY) + arrows.
# Mouse look, Shift run, Space jump, V first/third person, F flashlight, N free camera (fly through
# walls: Space up, Ctrl down). Falling below respawn_y puts the player back at spawn_point.

const ToolGunScript := preload("res://scripts/tool_gun.gd")
const InteractorScript := preload("res://scripts/restaurant/interactor.gd")
const Sound := preload("res://scripts/sound.gd")
const STEP_LENGTH := 0.5
const EYE_HEIGHT := 1.6
const THIRD_PERSON_DISTANCE := 3.0

@export var walk_speed := 4.0
@export var run_speed := 8.0
@export var fly_speed := 10.0
@export var jump_speed := 4.5
@export var mouse_sensitivity := 0.0025
@export var respawn_y := -50.0
## Sandbox tool (true) or restaurant interactor (false).
@export var use_tool := true
## false: neither (Nuit Blanche handles E itself).
@export var equipped := true
## Footstep sound role (see catalog/sounds.json).
@export var step_role := "step_concrete"

var spawn_point := Vector3(0, 1, 0)
var fly_enabled := false:
	set(value):
		fly_enabled = value
		if _collision:
			_collision.disabled = value
var third_person := false

var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D
var tool_gun: Node3D
var interactor: Node3D
var _collision: CollisionShape3D
var _step_left := STEP_LENGTH
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	_register_actions()
	_collision = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.75
	_collision.shape = capsule
	_collision.position.y = 0.875
	add_child(_collision)
	head = Node3D.new()
	head.position.y = EYE_HEIGHT
	add_child(head)
	camera = Camera3D.new()
	camera.current = true
	head.add_child(camera)
	flashlight = SpotLight3D.new()
	flashlight.spot_range = 25.0
	flashlight.spot_angle = 30.0
	flashlight.light_energy = 2.0
	flashlight.shadow_enabled = true
	flashlight.visible = false
	camera.add_child(flashlight)
	if not equipped:
		pass
	elif use_tool:
		tool_gun = ToolGunScript.new()
		camera.add_child(tool_gun)
	else:
		interactor = InteractorScript.new()
		camera.add_child(interactor)
	spawn_point = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _register_actions() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT], "fly_down": [KEY_CTRL],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if tool_gun and Input.is_physical_key_pressed(KEY_R) and tool_gun.held() != null:
			return  # R + mouse turns the held object instead of the view
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, -1.5, 1.5)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_V:
				third_person = not third_person
				camera.position = Vector3(0, 0.3, THIRD_PERSON_DISTANCE) if third_person else Vector3.ZERO
			KEY_F:
				flashlight.visible = not flashlight.visible
			KEY_N:
				fly_enabled = not fly_enabled
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if global_position.y < respawn_y:
		global_position = spawn_point
		velocity = Vector3.ZERO
		return

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (global_basis * Vector3(input.x, 0, input.y)).normalized()

	if fly_enabled:
		var look := (head.global_basis * Vector3(input.x, 0, input.y)).normalized()
		var vertical := Input.get_action_strength("jump") - Input.get_action_strength("fly_down")
		velocity = (look + Vector3.UP * vertical) * fly_speed
		global_position += velocity * delta  # free camera: no collision
		return

	var speed := run_speed if Input.is_action_pressed("run") else walk_speed
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_speed
	else:
		velocity.y -= _gravity * delta
	var before := global_position
	move_and_slide()
	if is_on_floor():
		footsteps(Vector2(global_position.x - before.x, global_position.z - before.z).length())


# One footstep sound every STEP_LENGTH metres walked.
func footsteps(distance: float) -> void:
	_step_left -= distance
	while _step_left <= 0.0:
		_step_left += STEP_LENGTH
		Sound.play(step_role, -10.0)
