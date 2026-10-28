extends RefCounted
# Loads a .glb at runtime (no editor import step): catalog assets live under res://assets,
# which is .gdignore'd so Godot's importer never duplicates them.


static func load_glb(path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		push_error("glb_loader: cannot read %s" % path)
		return null
	return doc.generate_scene(state) as Node3D
