extends Node
# Catalog of everything the sandbox can spawn, read from res://catalog/catalog.json.
# Entries: {id, name, kind: "prop"|"character"|"scene"|"map", glb: "res://..."|null, shape, size,
#           animations, idle, tags, child, source}. See docs/superpowers/plans/2026-10-28-sandbox-v1.md.

const DEFAULT_PATH := "res://catalog/catalog.json"
const KINDS := ["prop", "character", "scene", "map"]

var _entries: Array[Dictionary] = []
var _by_id := {}


func _ready() -> void:
	load_from(DEFAULT_PATH)


func load_from(path: String) -> void:
	_entries.clear()
	_by_id.clear()
	# JSON.parse (not parse_string) so a broken file reports one error, with its line.
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("Catalog: %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return
	var data: Variant = json.data
	if not data is Array:
		push_error("Catalog: %s is not a JSON array of entries" % path)
		return
	for raw in data:
		if not (raw is Dictionary and raw.get("id") is String and raw.get("name") is String
				and raw.get("kind") in KINDS):
			push_warning("Catalog: skipping invalid entry %s" % [raw])
			continue
		var entry: Dictionary = raw
		if entry["kind"] == "scene" and entry.get("child", false):  # firm limit: never a child in a scene
			push_warning("Catalog: rejecting scene %s marked child" % entry["id"])
			continue
		_entries.append(entry)
		_by_id[entry["id"]] = entry


func entries() -> Array[Dictionary]:
	return _entries


func get_entry(id: String) -> Dictionary:
	return _by_id.get(id, {})


# Firm limit (design 5 ter): child entries never appear in the sandbox.
func sandbox_entries() -> Array[Dictionary]:
	return _entries.filter(func(e): return not e.get("child", false))


func is_available(id: String) -> bool:
	var entry := get_entry(id)
	if entry.is_empty():
		return false
	var glb: Variant = entry.get("glb")
	# A folder (Fnop map export) is there when its placements are.
	return glb == null or FileAccess.file_exists(glb + "static.json" if (glb as String).ends_with("/") else glb)
