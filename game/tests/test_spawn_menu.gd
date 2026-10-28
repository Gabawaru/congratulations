extends RefCounted
# Spawn menu: one button per sandbox entry, children never listed, missing glb disabled.

const CatalogScript := preload("res://scripts/catalog.gd")
const MenuScene := preload("res://scenes/spawn_menu.tscn")
const TEST_PATH := "user://test_menu_catalog.json"

const SAMPLE := [
	{"id": "crate", "name": "Caisse", "kind": "prop", "glb": null, "shape": "box", "size": [1, 1, 1], "child": false},
	{"id": "ball", "name": "Ballon", "kind": "prop", "glb": null, "shape": "sphere", "size": [0.5, 0.5, 0.5], "child": false},
	{"id": "kid_npc", "name": "Enfant", "kind": "character", "glb": null, "child": true},
	{"id": "statue", "name": "Statue", "kind": "character", "glb": "res://nope.glb", "child": false},
]


func _menu() -> Array:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(SAMPLE))
	f.close()
	var catalog: Node = CatalogScript.new()
	catalog.load_from(TEST_PATH)
	var menu: Control = MenuScene.instantiate()
	menu.catalog = catalog
	(Engine.get_main_loop() as SceneTree).root.add_child(menu)
	menu.build()
	return [menu, catalog]


func _buttons(menu: Control) -> Dictionary:
	var out := {}
	for b in menu.find_children("*", "Button", true, false):
		if b.has_meta("catalog_id"):
			out[b.get_meta("catalog_id")] = b
	return out


func _free(m: Array) -> void:
	m[0].free()
	m[1].free()


func test_one_button_per_sandbox_entry() -> String:
	var m := _menu()
	var ids := _buttons(m[0]).keys()
	_free(m)
	ids.sort()
	return "" if ids == ["ball", "crate", "statue"] else "expected buttons for ball, crate, statue; got %s" % [ids]


func test_child_entry_not_listed() -> String:
	var m := _menu()
	var listed := _buttons(m[0]).has("kid_npc")
	_free(m)
	return "" if not listed else "a child entry must never get a button in the sandbox"


func test_missing_glb_button_disabled() -> String:
	var m := _menu()
	var b: Button = _buttons(m[0])["statue"]
	var disabled := b.disabled
	var tip := b.tooltip_text
	_free(m)
	if not disabled:
		return "button of an entry with a missing glb must be disabled"
	return "" if tip.contains("fichier introuvable") else "tooltip should say 'fichier introuvable', got '%s'" % tip


func test_press_emits_spawn_requested() -> String:
	var m := _menu()
	var got := []
	m[0].spawn_requested.connect(func(id): got.append(id))
	_buttons(m[0])["crate"].pressed.emit()
	_free(m)
	return "" if got == ["crate"] else "pressing Caisse should emit spawn_requested('crate'), got %s" % [got]


func test_scenes_have_their_own_tab() -> String:
	var menu: Control = MenuScene.instantiate()
	var catalog: Node = CatalogScript.new()
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify([{"id": "duo", "name": "Duo", "kind": "scene", "glb": null, "child": false, "adult": true}]))
	f.close()
	catalog.load_from(TEST_PATH)
	menu.catalog = catalog
	(Engine.get_main_loop() as SceneTree).root.add_child(menu)
	menu.build()
	var b: Button = _buttons(menu).get("duo")
	var tab := String(b.get_parent().get_parent().name) if b else ""
	menu.free(); catalog.free()
	return "" if tab == "Scènes" else "scene button should be in the 'Scènes' tab, got '%s'" % tab
