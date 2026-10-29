extends Node3D
# Harness scene: loads each catalog map in the real sandbox, lets physics run 2 s, saves what the
# player sees to docs/captures/map-<id>.png and prints whether the player stayed on the floor.

const SANDBOX := preload("res://scenes/sandbox.tscn")
const SETTLE_FRAMES := 120
const MAX_DROP := 0.5  # metres the player may settle below the start point

var _world: Node3D
var _maps: Array = []
var _frame := 0
var _start := Vector3.ZERO
var _failed := false
var _out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/captures")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_world = SANDBOX.instantiate()
	add_child(_world)
	_maps = get_node("/root/Catalog").sandbox_entries().filter(func(e): return e["kind"] == "map" and e.get("glb"))
	_next()


func _next() -> void:
	if _maps.is_empty():
		get_tree().quit(1 if _failed else 0)
		return
	_world.load_map(_maps[0]["id"])
	_start = _world.get_node("Player").global_position
	_frame = 0


func _physics_process(_delta: float) -> void:
	if _maps.is_empty():
		return
	_frame += 1
	if _frame < SETTLE_FRAMES:
		return
	var id: String = _maps.pop_front()["id"]
	var drop: float = _start.y - _world.get_node("Player").global_position.y
	var ok: bool = drop < MAX_DROP
	_failed = _failed or not ok
	var path := _out_dir.path_join("map-%s.png" % id)
	get_viewport().get_texture().get_image().save_png(path)
	print("%s %s: départ %s, descendu de %.2f m -> %s" % ["OK" if ok else "CHUTE", id, _start, drop, path])
	_next()
