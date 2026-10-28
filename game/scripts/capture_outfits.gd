extends Node3D
# Harness scene: renders one character in each of its outfits and saves a contact sheet to
# docs/captures/outfits-<id>.png. Usage: godot --path game res://scenes/capture_outfits.tscn -- --id=bonfie

const SpawnerScript := preload("res://scripts/spawner.gd")
const Outfits := preload("res://scripts/outfits.gd")
const CELL := Vector2i(320, 520)
const COLUMNS := 5

var _id := "bonfie"
var _out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/captures")


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--id="):
			_id = arg.trim_prefix("--id=")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_window().size = CELL
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.86, 0.84, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 25, 0)
	add_child(sun)
	var spawner: Node3D = SpawnerScript.new()
	spawner.adult_area = true  # harness view of any entry, scenes included
	add_child(spawner)
	var who: Node3D = spawner.spawn(_id, Transform3D())
	if who == null:
		push_error("capture_outfits: %s did not spawn" % _id)
		get_tree().quit(1)
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 0.95, 3.2)
	cam.look_at(Vector3(0, 0.9, 0))
	cam.current = true
	await _sheet(who)
	get_tree().quit()


func _sheet(who: Node3D) -> void:
	var entry: Dictionary = get_node("/root/Catalog").get_entry(_id)
	var labels := Outfits.labels(entry)
	if labels.is_empty():
		labels = [""]
	var rows := ceili(labels.size() / float(COLUMNS))
	var sheet := Image.create(CELL.x * mini(labels.size(), COLUMNS), CELL.y * rows, false, Image.FORMAT_RGB8)
	for i in labels.size():
		if labels[i] != "":
			Outfits.apply(who, entry, labels[i])
		for f in 4:
			await get_tree().process_frame
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(CELL.x, CELL.y)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % COLUMNS) * CELL.x, (i / COLUMNS) * CELL.y))
		print("outfit %d/%d: %s" % [i + 1, labels.size(), labels[i]])
	var path := _out_dir.path_join("outfits-%s.png" % _id)
	sheet.save_png(path)
	print("saved ", path)
