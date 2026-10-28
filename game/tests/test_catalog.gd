extends RefCounted
# Catalog: loading, lookup, sandbox filtering, availability, bad input.

const CatalogScript := preload("res://scripts/catalog.gd")
const TEST_PATH := "user://test_catalog.json"

const SAMPLE := [
	{"id": "crate", "name": "Caisse", "kind": "prop", "glb": null, "shape": "box", "size": [1, 1, 1],
		"animations": [], "idle": null, "tags": [], "child": false, "source": "builtin"},
	{"id": "kid_npc", "name": "Enfant", "kind": "character", "glb": null, "shape": "box", "size": [0.4, 1.2, 0.4],
		"animations": [], "idle": null, "tags": ["restaurant"], "child": true, "source": "test"},
	{"id": "statue", "name": "Statue", "kind": "prop", "glb": "res://nope.glb", "shape": null, "size": [1, 2, 1],
		"animations": [], "idle": null, "tags": [], "child": false, "source": "test"},
]


func _catalog_with(text: String) -> Node:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	var c: Node = CatalogScript.new()
	c.load_from(TEST_PATH)
	return c


func _sample() -> Node:
	return _catalog_with(JSON.stringify(SAMPLE))


func test_loads_entries() -> String:
	var c := _sample()
	var n: int = c.entries().size()
	c.free()
	return "" if n == 3 else "expected 3 entries, got %d" % n


func test_get_entry_unknown_is_empty() -> String:
	var c := _sample()
	var e: Dictionary = c.get_entry("does_not_exist")
	var crate: Dictionary = c.get_entry("crate")
	c.free()
	if not e.is_empty():
		return "unknown id should give an empty dictionary"
	return "" if crate.get("name") == "Caisse" else "crate lookup failed"


func test_sandbox_excludes_child() -> String:
	var c := _sample()
	var ids := []
	for e in c.sandbox_entries():
		ids.append(e["id"])
	c.free()
	if "kid_npc" in ids:
		return "child entry must never be listed in the sandbox"
	return "" if ids.size() == 2 else "expected 2 sandbox entries, got %s" % [ids]


func test_missing_glb_unavailable() -> String:
	var c := _sample()
	var statue: bool = c.is_available("statue")
	var crate: bool = c.is_available("crate")
	c.free()
	if statue:
		return "entry with a missing glb must be unavailable"
	return "" if crate else "primitive prop should be available"


func test_bad_json_gives_empty_catalog() -> String:
	var c := _catalog_with("{ this is not json")
	var n: int = c.entries().size()
	c.free()
	var errors := 0
	for entry in Engine.get_meta("test_log"):
		if entry[0] == Logger.ERROR_TYPE_ERROR:
			errors += 1
	if errors != 1:
		return "bad json should push exactly one error, got %d" % errors
	return "" if n == 0 else "bad json should give an empty catalog, got %d entries" % n


func test_default_catalog_has_three_props() -> String:
	var ids := []
	for e in Engine.get_main_loop().root.get_node("Catalog").entries():
		if e["kind"] == "prop":
			ids.append(e["id"])
	for want in ["crate", "ball", "barrel"]:
		if not want in ids:
			return "default catalog misses %s (has %s)" % [want, ids]
	return ""


func test_scene_entries_load_but_never_with_a_child() -> String:
	var c := _catalog_with(JSON.stringify([
		{"id": "duo", "name": "Duo", "kind": "scene", "glb": null, "child": false, "adult": true},
		{"id": "bad", "name": "Bad", "kind": "scene", "glb": null, "child": true, "adult": true},
	]))
	var duo: Dictionary = c.get_entry("duo")
	var bad: Dictionary = c.get_entry("bad")
	c.free()
	if duo.is_empty():
		return "a scene entry should load"
	return "" if bad.is_empty() else "a scene involving a child must be rejected (firm limit)"
