extends RefCounted
# ToolGun: freeze, delete while held, pose cycling.

const SpawnerScript := preload("res://scripts/spawner.gd")
const ToolGunScript := preload("res://scripts/tool_gun.gd")


func _setup() -> Array:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var s: Node = SpawnerScript.new()
	root.add_child(s)
	var tool: Node3D = ToolGunScript.new()
	root.add_child(tool)
	return [s, tool]


func test_freeze_toggles() -> String:
	var st := _setup()
	var crate: RigidBody3D = st[0].spawn("crate", Transform3D())
	st[1].mode = ToolGunScript.Mode.FREEZE
	st[1].apply_to(crate)
	var first := crate.freeze
	st[1].apply_to(crate)
	var second := crate.freeze
	st[0].free(); st[1].free()
	return "" if first and not second else "freeze should toggle on then off (%s, %s)" % [first, second]


func test_delete_held_object_releases() -> String:
	var st := _setup()
	var crate: Node3D = st[0].spawn("crate", Transform3D())
	st[1].grab(crate)
	st[1].mode = ToolGunScript.Mode.DELETE
	st[1].apply_to(crate)
	var held: Variant = st[1].held()
	st[0].free(); st[1].free()
	return "" if held == null else "deleting the held object must release it"


func test_pose_cycles_animations() -> String:
	var st := _setup()
	var bonfie: Node3D = st[0].spawn("bonfie_waitress", Transform3D())
	var a: String = st[1].next_pose(bonfie)
	var b: String = st[1].next_pose(bonfie)
	st[0].free(); st[1].free()
	if a == b:
		return "two poses in a row should differ (%s / %s)" % [a, b]
	return "" if not a.contains("aucune animation") else "bonfie has animations: %s" % a


func test_pose_without_animation_message() -> String:
	var st := _setup()
	var crate: Node3D = st[0].spawn("crate", Transform3D())
	var msg: String = st[1].next_pose(crate)
	st[0].free(); st[1].free()
	return "" if msg.contains("aucune animation") else "expected 'aucune animation', got '%s'" % msg
