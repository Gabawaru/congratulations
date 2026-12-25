extends CharacterBody3D
# Sandbox player. Movement keys are physical positions (WASD on QWERTY = ZQSD on AZERTY) + arrows.
# Mouse look, Shift run, Space jump, V first/third person, F flashlight, N free camera (fly through
# walls: Space up, Ctrl down; can_fly). Falling below respawn_y puts the player back at spawn_point.
# With a step_height the body is a capsule above that height held over the floor by a separation
# ray, so it walks up steps and ledges lower than that (the walk grid of Nuit Blanche assumes so).

const ToolGunScript := preload("res://scripts/tool_gun.gd")
const InteractorScript := preload("res://scripts/restaurant/interactor.gd")
const Sound := preload("res://scripts/sound.gd")
const STEP_LENGTH := 0.5
const THIRD_PERSON_DISTANCE := 3.0
const COYOTE_TIME := 0.15  # a jump still works this long after walking off a ledge
const WEDGED_TIME := 0.2  # held in the air this long by the decor (not falling): jumping is allowed
const STICK_DEADZONE := 0.2  # game controller sticks: below this, they are at rest

@export var walk_speed := 4.0
@export var run_speed := 8.0
@export var fly_speed := 10.0
@export var jump_speed := 4.5
@export var mouse_sensitivity := 0.0025
@export var stick_speed := 2.6  # right stick pushed all the way: radians per second
@export var respawn_y := -50.0
## Sandbox tool (true) or restaurant interactor (false).
@export var use_tool := true
## false: neither (Nuit Blanche handles E itself).
@export var equipped := true
## Footstep sound role (see catalog/sounds.json).
@export var step_role := "step_concrete"
## Collision body and eyes. Nuit Blanche uses a slimmer, shorter body that fits the decors'
## doorways (a sign hangs at 1.6 m in the FAPNAF backroom one).
@export var body_radius := 0.35
@export var body_height := 1.75
@export var eye_height := 1.6
## Third person: how far to the right of the head the camera stands (0: right behind).
@export var shoulder := 0.0
## Third person: what comes between the head and the camera (physics layers).
@export var camera_mask := 1
## Ledges up to this height are walked onto (0: none).
@export var step_height := 0.0
## N toggles the free camera.
@export var can_fly := true

var spawn_point := Vector3(0, 1, 0)
var fly_enabled := false:
	set(value):
		fly_enabled = value
		if _collision:
			_collision.disabled = value
		if _feet:
			_feet.disabled = value
var third_person := false
## Speed of the look, whatever turns it (a setting of the player).
var look_scale := 1.0
## Seconds the movement keys have been held without the body moving (stuck against the decor).
var blocked_time := 0.0

var head: Node3D
var camera: Camera3D
signal lamp_pressed  # F, the controller's Y or the touch button, once the lamp has switched
var flashlight: SpotLight3D
var tool_gun: Node3D
var interactor: Node3D
var _collision: CollisionShape3D
var _feet: CollisionShape3D  # separation ray under the capsule (step_height > 0)
var _step_left := STEP_LENGTH
var _coyote := 0.0
var _wedged := 0.0
var _jump_queued := false  # touch screen jump button
var _mouse_owed := false  # see take_mouse()
var _no_jump_until := 0  # physics tick: back from a menu closed with A, that press is not a jump
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	_register_actions()
	_collision = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = body_radius
	capsule.height = maxf(body_height - step_height, body_radius * 2.0)
	_collision.shape = capsule
	_collision.position.y = body_height - capsule.height / 2.0
	add_child(_collision)
	if step_height > 0.0:
		var ray := SeparationRayShape3D.new()
		ray.length = step_height
		_feet = CollisionShape3D.new()
		_feet.shape = ray
		_feet.position.y = step_height
		_feet.rotation_degrees.x = 90.0  # the ray runs along its local +Z: now straight down to the feet
		add_child(_feet)
		floor_snap_length = step_height  # stays on stairs going down
	head = Node3D.new()
	head.position.y = eye_height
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
	take_mouse()


# Takes the mouse to look around. Not while the player is busy in another window, from which the game
# would pull it away (a loading that ends): then when they come back.
func take_mouse() -> void:
	_mouse_owed = not DisplayServer.window_is_focused()
	if not _mouse_owed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# Keyboard (physical keys: ZQSD on an AZERTY keyboard) and game controller: left stick to walk,
# right stick to look, A to jump, LT or a click of the left stick to run.
func _register_actions() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT], "fly_down": [KEY_CTRL],
		"look_left": [], "look_right": [], "look_up": [], "look_down": [],
	}
	var axes := {
		"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
		"run": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	var buttons := {"jump": JOY_BUTTON_A, "run": JOY_BUTTON_LEFT_STICK}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, STICK_DEADZONE)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		if axes.has(action):
			var motion := InputEventJoypadMotion.new()
			motion.device = -1  # any controller
			motion.axis = axes[action][0]
			motion.axis_value = axes[action][1]
			InputMap.action_add_event(action, motion)
		if buttons.has(action):
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = buttons[action]
			InputMap.action_add_event(action, button)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if tool_gun and Input.is_physical_key_pressed(KEY_R) and tool_gun.held() != null:
			return  # R + mouse turns the held object instead of the view
		look(event.relative, mouse_sensitivity)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_V:
				toggle_view()
			KEY_F:
				toggle_flashlight()
			KEY_N:
				if can_fly:
					fly_enabled = not fly_enabled
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_Y:
			toggle_flashlight()
		elif event.button_index == JOY_BUTTON_RIGHT_STICK:
			toggle_view()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED:  # a menu just closed; a press shows as "just pressed" on the next tick
		_no_jump_until = Engine.get_physics_frames() + 1
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and _mouse_owed:
		take_mouse()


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

	var push := minf(input.length(), 1.0)  # a stick pushed half way walks at half speed
	var speed := (run_speed if Input.is_action_pressed("run") else walk_speed) * push
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	_coyote = COYOTE_TIME if is_on_floor() else _coyote - delta
	var wants_jump := (Input.is_action_just_pressed("jump") and Engine.get_physics_frames() > _no_jump_until) or _jump_queued
	_jump_queued = false
	if wants_jump and (_coyote > 0.0 or _wedged > WEDGED_TIME):
		velocity.y = jump_speed
		_coyote = 0.0
		_wedged = 0.0
	elif not is_on_floor():
		velocity.y -= _gravity * delta
	var before := global_position
	move_and_slide()
	var moved := global_position - before
	# Neither on the floor nor falling: held up by the decor (a ledge, a gap between two props).
	_wedged = _wedged + delta if not is_on_floor() and absf(moved.y) < 0.002 else 0.0
	blocked_time = blocked_time + delta if push > 0.1 and Vector2(moved.x, moved.z).length() < speed * delta * 0.2 else 0.0
	if is_on_floor():
		footsteps(Vector2(moved.x, moved.z).length())


# Turns the body (x) and tilts the head (y): mouse moves, a finger on a touch screen, the right stick.
func look(relative: Vector2, sensitivity: float) -> void:
	rotate_y(-relative.x * sensitivity * look_scale)
	head.rotate_x(-relative.y * sensitivity * look_scale)
	head.rotation.x = clampf(head.rotation.x, -1.5, 1.5)


func toggle_view() -> void:
	third_person = not third_person
	camera.position = Vector3(shoulder, 0.3, THIRD_PERSON_DISTANCE) if third_person else Vector3.ZERO


func toggle_flashlight() -> void:
	flashlight.visible = not flashlight.visible
	lamp_pressed.emit()


func queue_jump() -> void:
	_jump_queued = true


# The right stick looks around, faster the further it is pushed. Third person: the camera comes
# in front of a wall between it and the head instead of seeing through it.
func _process(delta: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		look(stick * stick.length() * Vector2(1.0, 0.7) * stick_speed * delta, 1.0)
	if not third_person or camera == null or not is_inside_tree():
		return
	var pivot := head.global_position + head.global_basis.y * 0.3
	var wanted := head.global_transform * Vector3(shoulder, 0.3, THIRD_PERSON_DISTANCE)
	var q := PhysicsRayQueryParameters3D.create(pivot, wanted, camera_mask)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var share := 1.0
	if not hit.is_empty():
		share = clampf((pivot.distance_to(hit.position) - 0.25) / pivot.distance_to(wanted), 0.07, 1.0)
	camera.position = Vector3(shoulder * share, 0.3, THIRD_PERSON_DISTANCE * share)


# One footstep sound every STEP_LENGTH metres walked.
func footsteps(distance: float) -> void:
	_step_left -= distance
	while _step_left <= 0.0:
		_step_left += STEP_LENGTH
		Sound.play(step_role, -10.0)
