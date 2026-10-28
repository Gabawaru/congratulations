extends Node3D
# The sandbox tool, child of the player's camera. Left click applies the current mode to the
# aimed object, the wheel changes mode, E poses the aimed character, R held + mouse turns the
# held object. apply_to/grab/release/held/next_pose are callable without a mouse (tests).

signal status_changed(text: String)

enum Mode { GRAB, ROTATE, FREEZE, DELETE, POSE }
const MODE_NAMES := ["Attraper", "Tourner", "Figer", "Supprimer", "Poser"]
const HOLD_DISTANCE := 2.5
const REACH := 50.0
const HOLD_STIFFNESS := 12.0
const ROTATE_SPEED := 0.01
const Sound := preload("res://scripts/sound.gd")
const Outfits := preload("res://scripts/outfits.gd")

var mode: Mode = Mode.GRAB
var _held: Node3D = null
var _rotating := false


func held() -> Node3D:
	if _held != null and not is_instance_valid(_held):
		_held = null
	return _held


func grab(target: Node3D) -> void:
	_held = _root_of(target)


func release() -> void:
	if held() != null:
		Sound.play("tool_drop")
	_held = null


func apply_to(target: Node3D) -> String:
	var obj := _root_of(target)
	if obj == null:
		return _status("rien à viser")
	match mode:
		Mode.GRAB:
			if held() == obj:
				release()
				return _status("lâché")
			grab(obj)
			return _status("attrapé : %s" % obj.name)
		Mode.ROTATE:
			obj.rotate_y(PI / 4.0)
			return _status("tourné : %s" % obj.name)
		Mode.FREEZE:
			if obj is RigidBody3D:
				obj.freeze = not obj.freeze
				return _status("%s : %s" % [obj.name, "figé" if obj.freeze else "libre"])
			return _status("%s ne peut pas être figé" % obj.name)
		Mode.DELETE:
			if held() == obj:
				release()
			obj.queue_free()
			return _status("supprimé : %s" % obj.name)
		Mode.POSE:
			return next_pose(obj)
	return ""


# Cycles the character through its animations (RESET excluded).
func next_pose(target: Node3D) -> String:
	var obj := _root_of(target)
	var players := obj.find_children("*", "AnimationPlayer", true, false) if obj else []
	if players.is_empty():
		return _status("aucune animation")
	var ap: AnimationPlayer = players[0]
	var names := Array(ap.get_animation_list()).filter(func(n): return n != "RESET")
	if names.is_empty():
		return _status("aucune animation")
	var i := names.find(ap.current_animation)
	var next: String = names[(i + 1) % names.size()]
	ap.play(next)
	return _status("pose : %s" % next)


# Next outfit of the aimed character (T key).
func next_outfit(target: Node3D) -> String:
	var obj := _root_of(target)
	if obj == null:
		return _status("aucune tenue")
	var entry: Dictionary = (Engine.get_main_loop() as SceneTree).root.get_node("Catalog").get_entry(obj.get_meta("catalog_id", ""))
	var label := Outfits.cycle(obj, entry)
	if label == "":
		return _status("aucune tenue")
	Sound.play("tool_mode")
	return _status("tenue : %s" % label)


func cycle_mode(step: int) -> void:
	mode = wrapi(mode + step, 0, Mode.size()) as Mode
	Sound.play("tool_mode")
	_status("outil : %s" % MODE_NAMES[mode])


# Spawned objects carry meta "catalog_id" on their root; hits land on child colliders.
func _root_of(node: Node) -> Node3D:
	while node != null:
		if node.has_meta("catalog_id"):
			return node as Node3D
		node = node.get_parent()
	return null


func _status(text: String) -> String:
	status_changed.emit(text)
	return text


func _aimed() -> Node3D:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var from := cam.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * REACH)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") as Node3D


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if mode == Mode.GRAB and held() != null:
					release()
					_status("lâché")
				else:
					apply_to(_aimed())
			MOUSE_BUTTON_WHEEL_UP:
				cycle_mode(1)
			MOUSE_BUTTON_WHEEL_DOWN:
				cycle_mode(-1)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		var target := _aimed()
		if target:
			next_pose(target)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		var aimed := _aimed()
		if aimed:
			next_outfit(aimed)
	elif event is InputEventKey and event.physical_keycode == KEY_R:
		_rotating = event.pressed
	elif event is InputEventMouseMotion and _rotating and held() != null:
		held().rotate_y(event.relative.x * ROTATE_SPEED)
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var obj := held()
	if obj == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var target := cam.global_position - cam.global_basis.z * HOLD_DISTANCE
	if obj is RigidBody3D:
		# Pull with velocity so the held object still collides with the world.
		obj.linear_velocity = (target - obj.global_position) * HOLD_STIFFNESS
		obj.angular_velocity *= 0.8
	else:
		obj.global_position = obj.global_position.lerp(target - Vector3(0, 0.9, 0), minf(delta * HOLD_STIFFNESS, 1.0))
