extends RefCounted
# What goes into the game that is given away (addons/nuit_export): everything Nuit Blanche may open, on
# a PC as on a phone, and not the hundreds of MB it never reads.

const Files := preload("res://addons/nuit_export/files.gd")
const Model := preload("res://scripts/nuit/nuit_model.gd")
const Cast := preload("res://scripts/nuit/cast.gd")


func _catalog() -> Node:
	return Engine.get_main_loop().root.get_node("Catalog")


func test_nothing_is_missing_from_an_export() -> String:
	for mobile: bool in [false, true]:
		var gone := Files.missing(mobile)
		if not gone.is_empty():
			return "%s: %d files are not there, such as %s" % ["phone" if mobile else "PC", gone.size(), gone[0]]
	return ""


func test_an_export_holds_what_the_game_opens() -> String:
	var model := Model.new()
	model.set_catalog(_catalog().entries())
	var asked := []
	for id: String in model.all_scenes() + Model.ROOMS.keys() + Model.GIRLS.values().map(func(g: Dictionary) -> String: return g.hub):
		asked.append(_catalog().get_entry(id).glb)
	for girl: String in Model.GIRLS:
		var outfit := Cast.dressed(girl, "")
		if outfit != "":
			asked.append(Cast.file(outfit))
	for look in 5:
		asked.append(Cast.file(Cast.avatar(look)))
	for floor: Dictionary in Model.FLOORS:
		asked.append(Cast.decor(floor.level))
	asked.append(Cast.decor("salon"))
	for mobile: bool in [false, true]:
		var got := Files.wanted(mobile)
		for path: String in asked:
			if mobile:
				path = path.replace("/baked/pc/", "/baked/mobile/")
			var there := path in got if not path.ends_with("/") else Array(got).any(func(p: String) -> bool: return p.begins_with(path))
			if not there:
				return "%s is not in the %s export" % [path, "phone" if mobile else "PC"]
	return ""


func test_an_export_leaves_the_rest_out() -> String:
	for mobile: bool in [false, true]:
		var size := 0
		for path in Files.wanted(mobile):
			size += FileAccess.get_size(path)
			if path.ends_with(".yaml") or "/draft/" in path or ("/baked/pc/" if mobile else "/baked/mobile/") in path or "/fnop/salon/" in path or "/textures/" in path:
				return "%s is in the export" % path
		if size > 1600 * 1024 * 1024:  # the town and its people: 80 MB of them; their voices in two languages: 80 more
			return "%d MB of files" % (size / 1048576)
	return ""


# The number is written in two places: the title screen's (players of another one are refused) and the packages'.
func test_the_version_is_the_same_everywhere() -> String:
	var presets := ConfigFile.new()
	if presets.load("res://export_presets.cfg") != OK:
		return "no export_presets.cfg"
	var here: String = preload("res://scripts/nuit/session.gd").VERSION.trim_prefix("nuit-")
	var problems: Array = []
	for i in 3:
		for key: String in ["version/code", "version/name", "application/short_version", "application/file_version"]:
			var there := String(str(presets.get_value("preset.%d.options" % i, key, here)))
			if there.get_slice(".", 0) != here:
				problems.append("%s says %s, the title screen %s" % [key, there, here])
	return "; ".join(problems)
