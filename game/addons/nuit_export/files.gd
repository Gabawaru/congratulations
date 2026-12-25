@tool
extends RefCounted
# The files of res://assets that Nuit Blanche opens, for a PC or for a phone. The rest stays out of the
# game that is given away: the animation sources, the original decors and characters that a prepared
# one replaces (addons/nuit_bake), the pictures and musics of the other modes. More than half of it.

const Model := preload("res://scripts/nuit/nuit_model.gd")
const CastList := preload("res://addons/nuit_bake/cast_list.gd")
const TownPicture := preload("res://addons/nuit_bake/town_picture.gd")
const ROOT := "res://assets"


static func wanted(mobile: bool) -> PackedStringArray:
	var out := {}
	for dir: String in ["baked/%s" % ("mobile" if mobile else "pc"), "baked/pictures", "baked/music", "sons", "voix"]:
		if DirAccess.dir_exists_absolute(ROOT.path_join(dir)):
			for path in list(ROOT.path_join(dir)):
				out[path] = true
	# From the original files: the scenes, the girls (for the outfits that were not prepared), the private rooms.
	var girls := Model.GIRLS.values().map(func(g: Dictionary) -> String: return g.hub)
	for entry: Dictionary in _read("catalog"):
		if not (entry.id.begins_with("scene_") or entry.id in girls or Model.ROOMS.has(entry.id)):
			continue
		var path: String = entry.glb
		for file in list(path.trim_suffix("/")) if path.ends_with("/") else PackedStringArray([path]):
			out[file] = true
	var sounds: Dictionary = _read("sounds")
	for role: String in sounds:
		if not (role.begins_with("music_") or role.begins_with("ambient_")):
			_paths(sounds[role], out)
	_paths(_read("musics"), out)
	return PackedStringArray(out.keys())


# What should be there and is not: the prepared files are made by "construire-nuit-blanche.bat decors".
static func missing(mobile: bool) -> PackedStringArray:
	var out := wanted(mobile)
	var baked := ROOT.path_join("baked/%s" % ("mobile" if mobile else "pc"))
	for file: String in ["salon.scn", "ville.scn", "ville_images.res", "ville_objets.scn"]:
		out.append(baked.path_join(file))
	for name: String in TownPicture.SHOTS:
		out.append(ROOT.path_join("baked/pictures/%s.webp" % name))
	for floor: Dictionary in Model.FLOORS:
		out.append(baked.path_join("%s.scn" % floor.level))
		out.append(ROOT.path_join("baked/pictures/%s.webp" % floor.get("mood", floor.level)))
	for id: String in CastList.all():
		out.append(baked.path_join("cast/%s.scn" % id))
	return PackedStringArray(Array(out).filter(func(path: String) -> bool: return not FileAccess.file_exists(path)))


static func list(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(list(dir.path_join(sub)))
	for file in DirAccess.get_files_at(dir):
		if file != ".gdignore" and not file.ends_with(".yaml"):
			out.append(dir.path_join(file))
	return out


static func _read(catalog: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://catalog/%s.json" % catalog))


static func _paths(value: Variant, out: Dictionary) -> void:
	if value is String and value.begins_with(ROOT):
		out[value] = true
	elif value is Array:
		for v in value:
			_paths(v, out)
	elif value is Dictionary:
		for v in value.values():
			_paths(v, out)
