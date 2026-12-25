extends RefCounted
# Player: respawn below the map, fly mode without gravity, stepping onto ledges (Nuit Blanche), the
# third person camera that stays on the player's side of a wall, the game controller.

const PlayerScene := preload("res://scenes/player.tscn")
const PadEvents := preload("res://tests/pad_events.gd")


func _player() -> CharacterBody3D:
	var p: CharacterBody3D = PlayerScene.instantiate()
	Engine.get_main_loop().root.add_child(p)
	return p


func test_player_respawns_below_limit() -> String:
	var p := _player()
	p.spawn_point = Vector3(0, 2, 0)
	p.global_position = Vector3(0, -60, 0)
	p._physics_process(1.0 / 60.0)
	var y := p.global_position.y
	p.free()
	return "" if absf(y - 2.0) < 0.1 else "player should respawn at y=2, is at %.2f" % y


func test_fly_mode_ignores_gravity() -> String:
	var p := _player()
	p.global_position = Vector3(0, 10, 0)
	p.fly_enabled = true
	for i in 30:
		p._physics_process(1.0 / 60.0)
	var y := p.global_position.y
	p.free()
	return "" if absf(y - 10.0) < 0.01 else "fly mode should hold altitude, y=%.3f" % y


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.position = at
	Engine.get_main_loop().root.add_child(body)
	return body


# Walks forward (-Z) for `frames` physics frames from z = 0 towards a 0.3 m high step at z < -2.
func _walk_to_step(step_height: float, frames := 90) -> Vector3:
	var ground := _box(Vector3(0, -0.5, 0), Vector3(20, 1, 20))
	var step := _box(Vector3(0, 0.15, -6), Vector3(4, 0.3, 8))
	var p: CharacterBody3D = PlayerScene.instantiate()
	p.equipped = false
	p.step_height = step_height
	p.body_radius = 0.3
	p.body_height = 1.55
	Engine.get_main_loop().root.add_child(p)
	p.global_position = Vector3(0, 0.05, 0)
	await Engine.get_main_loop().physics_frame
	Input.action_press("move_forward")
	for i in frames:
		await Engine.get_main_loop().physics_frame
	Input.action_release("move_forward")
	var at := p.global_position
	for node: Node in [p, ground, step]:
		node.free()
	return at


func test_step_height_walks_onto_a_step() -> String:
	var at: Vector3 = await _walk_to_step(0.45)
	return "" if at.z < -3.0 and at.y > 0.25 else "with step_height 0.45 the player should walk onto a 0.3 m step (at %s)" % at


func test_no_step_height_is_blocked_by_a_step() -> String:
	var at: Vector3 = await _walk_to_step(0.0, 60)
	return "" if at.z > -2.0 and at.y < 0.1 else "without step_height a 0.3 m step should block (at %s)" % at


func test_can_fly_false_ignores_n() -> String:
	var p := _player()
	p.can_fly = false
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_N
	ev.pressed = true
	p._unhandled_input(ev)
	var flying: bool = p.fly_enabled
	p.free()
	return "" if not flying else "N must not start the free camera when can_fly is false"


func test_third_person_camera_stays_in_front_of_a_wall() -> String:
	var ground := _box(Vector3(0, -0.5, 0), Vector3(20, 1, 20))
	var wall := _box(Vector3(0, 1, 1.5), Vector3(6, 4, 0.2))  # 1.4 m behind the player's back
	var p := _player()
	p.global_position = Vector3.ZERO
	await Engine.get_main_loop().physics_frame
	p.toggle_view()
	p._process(1.0 / 60.0)
	var blocked: float = p.camera.position.z
	wall.free()
	await Engine.get_main_loop().physics_frame
	p._process(1.0 / 60.0)
	var free_view: float = p.camera.position.z
	var full: float = p.THIRD_PERSON_DISTANCE
	p.free()
	ground.free()
	if blocked > 1.3:
		return "the camera should stay in front of the wall 1.4 m behind (z %.2f)" % blocked
	if absf(free_view - full) > 0.01:
		return "without the wall the camera should go back to %.1f m (z %.2f)" % [full, free_view]
	return ""


func _wait(frames: int) -> void:
	for i in frames:
		await Engine.get_main_loop().physics_frame


func test_controller_walks_runs_looks_and_jumps() -> String:
	var ground := _box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	var p: CharacterBody3D = PlayerScene.instantiate()
	p.equipped = false
	Engine.get_main_loop().root.add_child(p)
	p.global_position = Vector3(0, 0.05, 0)
	await _wait(20)
	var problems: Array = []
	# Left stick: walks where it is pushed, slower when it is only half pushed (0.6 is half way
	# from the 0.2 dead zone to the edge), and a stick at rest that is slightly off does nothing.
	await PadEvents.axis(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(5)
	if absf(-p.velocity.z - p.walk_speed) > 0.05:
		problems.append("left stick up: %.2f m/s forward instead of %.2f" % [-p.velocity.z, p.walk_speed])
	await PadEvents.axis(JOY_AXIS_LEFT_Y, -0.6)
	await _wait(5)
	if absf(-p.velocity.z - p.walk_speed * 0.5) > 0.1:
		problems.append("left stick half way: %.2f m/s instead of %.2f" % [-p.velocity.z, p.walk_speed * 0.5])
	await PadEvents.axis(JOY_AXIS_LEFT_Y, -0.3)
	p.blocked_time = 0.0
	await _wait(20)
	if p.blocked_time > 0.0:
		problems.append("walking slowly is not being stuck (%.2f s)" % p.blocked_time)
	await PadEvents.axis(JOY_AXIS_LEFT_Y, -0.1)
	await _wait(5)
	if p.velocity.length() > 0.01:
		problems.append("a stick nearly at rest should not walk (%s)" % p.velocity)
	# LT, or a click of the left stick: runs.
	await PadEvents.axis(JOY_AXIS_LEFT_Y, -1.0)
	await PadEvents.axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _wait(5)
	if absf(-p.velocity.z - p.run_speed) > 0.05:
		problems.append("LT should run (%.2f m/s)" % -p.velocity.z)
	await PadEvents.axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await PadEvents.button(JOY_BUTTON_LEFT_STICK, true)
	await _wait(5)
	if absf(-p.velocity.z - p.run_speed) > 0.05:
		problems.append("clicking the left stick should run (%.2f m/s)" % -p.velocity.z)
	await PadEvents.button(JOY_BUTTON_LEFT_STICK, false)
	await PadEvents.axis(JOY_AXIS_LEFT_Y, 0.0)
	# Right stick: right turns right, up looks up.
	var yaw := p.rotation.y
	await PadEvents.axis(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(12)
	await PadEvents.axis(JOY_AXIS_RIGHT_X, 0.0)
	if angle_difference(yaw, p.rotation.y) > -0.1:
		problems.append("right stick to the right should turn right (%.2f)" % angle_difference(yaw, p.rotation.y))
	await PadEvents.axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _wait(12)
	await PadEvents.axis(JOY_AXIS_RIGHT_Y, 0.0)
	if p.head.rotation.x < 0.1:
		problems.append("right stick up should look up (%.2f)" % p.head.rotation.x)
	# Buttons: A jumps, Y lamp, R3 view.
	await _wait(5)
	await PadEvents.button(JOY_BUTTON_A, true)
	await _wait(5)
	await PadEvents.button(JOY_BUTTON_A, false)
	if p.global_position.y < 0.15:
		problems.append("A should jump (y %.2f)" % p.global_position.y)
	await PadEvents.tap(JOY_BUTTON_Y)
	if not p.flashlight.visible:
		problems.append("Y should light the lamp")
	await PadEvents.tap(JOY_BUTTON_RIGHT_STICK)
	if not p.third_person:
		problems.append("R3 should switch the view")
	await PadEvents.rest()
	p.free()
	ground.free()
	return "; ".join(problems)
