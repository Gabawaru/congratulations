extends Node3D
# Harness scene: the real sandbox map + Bonfie waving + 100 stacked crates, viewed by a fixed
# camera. Saves frames 30, 90 and 150 to docs/captures/ then quits.

const SANDBOX := preload("res://scenes/sandbox.tscn")
const CAPTURE_FRAMES := [30, 90, 150]
const STACK := Vector3i(5, 4, 5)  # 100 crates

var _frame := 0
var _out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/captures")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var world: Node3D = SANDBOX.instantiate()
	add_child(world)
	var spawner: Node3D = world.get_node("Spawner")
	spawner.spawn("bonfie_waitress", Transform3D(Basis(), Vector3(-2.5, 0, 0)))
	for x in STACK.x:
		for y in STACK.y:
			for z in STACK.z:
				spawner.spawn("crate", Transform3D(Basis(), Vector3(2.0 + x * 1.05, 0.55 + y * 1.05, -2.0 + z * 1.05)))
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0.5, 2.2, 7.5)
	cam.look_at(Vector3(0.5, 1.0, 0))
	cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(_delta: float) -> void:
	_frame += 1
	if _frame in CAPTURE_FRAMES:
		var path := _out_dir.path_join("capture-%03d.png" % _frame)
		get_viewport().get_texture().get_image().save_png(path)
		print("captured ", path)
	if _frame > CAPTURE_FRAMES.max():
		get_tree().quit()
