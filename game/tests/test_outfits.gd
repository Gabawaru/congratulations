extends RefCounted
# Outfits: a character shows one outfit at a time; meshes in no outfit always stay visible, but the
# tongue, which hung out of every mouth.

const SpawnerScript := preload("res://scripts/spawner.gd")
const ToolGunScript := preload("res://scripts/tool_gun.gd")


func _catalog() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Catalog")


func _check(model: Node3D, entry: Dictionary, label: String) -> String:
	var shown: Array = entry["outfits"][label]
	var listed := {}
	for names in entry["outfits"].values():
		for n in names:
			listed[n] = true
	for n in entry.get("hidden", []):  # hidden unless the outfit lists them
		listed[n] = true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).ends_with("Tongue_Tongue"):
			if mi.visible:
				return "%s hangs out" % mi.name
		elif not listed.has(String(mi.name)):
			if not mi.visible:
				return "%s is in no outfit and must stay visible" % mi.name
		elif mi.visible != (String(mi.name) in shown):
			return "%s visible=%s with outfit %s" % [mi.name, mi.visible, label]
	return ""


func test_character_shows_its_default_outfit_only() -> String:
	var e: Dictionary = _catalog().get_entry("bonfie")
	if e.is_empty():
		return "bonfie is not in the catalog"
	var s: Node3D = SpawnerScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(s)
	var b: Node3D = s.spawn("bonfie", Transform3D())
	var problem := _check(b, e, e["default_outfit"])
	var current: String = b.get_meta("outfit", "")
	s.free()
	if problem != "":
		return problem
	return "" if current == e["default_outfit"] else "meta outfit should be the default, got '%s'" % current


# Chiku held a pizza box and a slice whatever she did, dances included.
func test_empty_hands_by_default() -> String:
	var s: Node3D = SpawnerScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(s)
	var chiku: Node3D = s.spawn("chiku", Transform3D())
	var held := chiku.find_children("*Pizza*", "MeshInstance3D", true, false)
	var seen := held.filter(func(mi: MeshInstance3D): return mi.visible)
	var problem := "" if held.size() == 4 and seen.is_empty() else "%d pieces of pizza, %d seen" % [held.size(), seen.size()]
	s.free()
	return problem


func test_tool_cycles_outfits() -> String:
	var e: Dictionary = _catalog().get_entry("bonfie")
	var s: Node3D = SpawnerScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(s)
	var tool: Node3D = ToolGunScript.new()
	var b: Node3D = s.spawn("bonfie", Transform3D())
	var msg: String = tool.next_outfit(b)
	var now: String = b.get_meta("outfit", "")
	var problem := _check(b, e, now)
	s.free(); tool.free()
	if now == e["default_outfit"]:
		return "next_outfit should change the outfit"
	if not msg.contains(now):
		return "message should name the new outfit, got '%s'" % msg
	return problem


func test_outfit_on_object_without_outfits() -> String:
	var s: Node3D = SpawnerScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(s)
	var tool: Node3D = ToolGunScript.new()
	var crate: Node3D = s.spawn("crate", Transform3D())
	var msg: String = tool.next_outfit(crate)
	s.free(); tool.free()
	return "" if msg.contains("aucune tenue") else "expected 'aucune tenue', got '%s'" % msg


func test_hidden_mesh_in_no_outfit_stays_hidden() -> String:
	# A "SOMBRA" alternate body no outfit uses must never show (it would double the body).
	var root := Node3D.new()
	for n in ["M__Body", "M__Shadow", "M__Head"]:
		var mi := MeshInstance3D.new()
		mi.name = n
		root.add_child(mi)
	var entry := {"outfits": {"Habillée": ["M__Body"]}, "hidden": ["M__Shadow"]}
	preload("res://scripts/outfits.gd").apply(root, entry, "Habillée")
	var shadow: bool = root.get_node("M__Shadow").visible
	var head: bool = root.get_node("M__Head").visible
	root.free()
	if shadow:
		return "a hidden mesh listed by no outfit must stay hidden"
	return "" if head else "a mesh that is neither in an outfit nor hidden always shows"


func test_hidden_meshes_stay_hidden_on_a_character_without_outfits() -> String:
	var e: Dictionary = _catalog().get_entry("type0")
	if e.is_empty() or e.get("hidden", []).is_empty():
		return "type0 with hidden meshes is not in the catalog"
	var s: Node3D = SpawnerScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(s)
	var t: Node3D = s.spawn("type0", Transform3D())
	var shown := []
	for mi in t.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) in e["hidden"] and mi.visible:
			shown.append(mi.name)
	s.free()
	return "" if shown.is_empty() else "hidden meshes still visible: %s" % [shown]
