@tool
extends EditorExportPlugin
# res://assets is .gdignore'd: the game reads its .glb, images and sounds at runtime, without the
# importer, so Godot's exporter would leave the folder out. This adds the files the game opens on that
# platform (files.gd) as they are, a few hundred MB between each of the project's own files, so that
# the editor never holds the whole of it in memory.

const Files := preload("res://addons/nuit_export/files.gd")
const BUILD_FILE := "res://build.txt"  # shown on the title screen, see scripts/nuit/session.gd
const BATCH := 400 * 1024 * 1024

var _files := PackedStringArray()
var _next := 0
var _dated := false


func _get_name() -> String:
	return "NuitBlancheAssets"


func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_files = Files.wanted(features.has("mobile"))
	_next = 0
	_dated = false
	var size := 0
	for path in _files:
		size += FileAccess.get_size(path)
	print("Nuit Blanche export: %d asset files, %d MB" % [_files.size(), size / 1048576])


func _export_file(_path: String, _type: String, _features: PackedStringArray) -> void:
	if not _dated:
		_dated = true
		var now := Time.get_datetime_dict_from_system()
		add_file(BUILD_FILE, ("%02d/%02d/%d %02d:%02d" % [now.day, now.month, now.year, now.hour, now.minute]).to_utf8_buffer(), false)
	var added := 0
	while _next < _files.size() and added < BATCH:
		var data := FileAccess.get_file_as_bytes(_files[_next])
		add_file(_files[_next], data, false)
		added += data.size()
		_next += 1


func _export_end() -> void:
	if _next < _files.size():
		push_error("Nuit Blanche export: %d asset files left out" % (_files.size() - _next))
	_files = PackedStringArray()
