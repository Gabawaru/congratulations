extends RefCounted
# Every catalog character: glb loads, has a skeleton, every listed animation exists and all
# of its tracks resolve to nodes/bones.

const GlbLoader := preload("res://scripts/glb_loader.gd")


func _characters() -> Array:
	return Engine.get_main_loop().root.get_node("Catalog").entries().filter(
		func(e): return e["kind"] == "character")


func test_catalog_has_a_character() -> String:
	return "" if _characters().size() >= 1 else "no character in the catalog (Bonfie expected)"


func test_catalog_characters_load_and_animate() -> String:
	for e in _characters():
		var model: Node3D = GlbLoader.load_glb(e["glb"])
		if model == null:
			return "%s: glb did not load (%s)" % [e["id"], e["glb"]]
		var problem := _check(model, e)
		model.free()
		if problem != "":
			return "%s: %s" % [e["id"], problem]
	return ""


func _check(model: Node3D, e: Dictionary) -> String:
	if model.find_children("*", "Skeleton3D", true, false).is_empty():
		return "no Skeleton3D"
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if e["animations"].is_empty():
		return ""
	if players.is_empty():
		return "no AnimationPlayer"
	var ap: AnimationPlayer = players[0]
	var base := ap.get_node(ap.root_node)
	for name in e["animations"]:
		if not ap.has_animation(name):
			return "missing animation '%s' (has %s)" % [name, ap.get_animation_list()]
		var anim := ap.get_animation(name)
		if anim.get_track_count() == 0:
			return "animation '%s' has no tracks" % name
		for i in anim.get_track_count():
			var node_path := str(anim.track_get_path(i)).split(":")[0]
			if base.get_node_or_null(NodePath(node_path)) == null:
				return "animation '%s' track %s does not resolve" % [name, anim.track_get_path(i)]
	return ""


func test_character_without_animations_rests() -> String:
	var chars := _characters()
	if chars.is_empty():
		return "no character to test"
	var entry: Dictionary = chars[0].duplicate()
	entry["animations"] = []
	var model: Node3D = GlbLoader.load_glb(entry["glb"])
	if model == null:
		return "glb did not load"
	var problem := _check(model, entry)
	model.free()
	return problem


# Phones: textures over the limit are brought down (shared ones once), smaller ones kept as is.
func test_mobile_texture_limit() -> String:
	var big := ImageTexture.create_from_image(Image.create(2048, 1024, false, Image.FORMAT_RGBA8))
	var small := ImageTexture.create_from_image(Image.create(512, 512, false, Image.FORMAT_RGBA8))
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = big
	skin.normal_texture = big
	skin.roughness_texture = small
	GlbLoader.shrink_textures([skin, null], 1024)
	var albedo := skin.albedo_texture
	if albedo.get_width() != 1024 or albedo.get_height() != 512:
		return "a 2048x1024 texture should become 1024x512, is %dx%d" % [albedo.get_width(), albedo.get_height()]
	if skin.normal_texture != albedo:
		return "a texture used twice should be reduced once"
	if skin.roughness_texture != small:
		return "a texture under the limit should be kept"
	return ""
