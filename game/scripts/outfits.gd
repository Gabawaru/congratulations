extends RefCounted
# One outfit at a time on an imported character. The catalog entry lists, per outfit, the exact
# mesh node names (tools/import_characters.py); meshes in no outfit (head, eyes...) always show.


static func labels(entry: Dictionary) -> Array:
	return entry.get("outfits", {}).keys()


# label "" = no outfit (a character without any): only the hidden meshes are hidden.
static func apply(root: Node3D, entry: Dictionary, label: String) -> void:
	var outfits: Dictionary = entry.get("outfits", {})
	if label != "" and not outfits.has(label):
		return
	var listed := {}
	for names in outfits.values():
		for n in names:
			listed[n] = true
	for n in entry.get("hidden", []):  # alternate bodies, accessories: only when the outfit lists them
		listed[n] = true
	var shown := {}
	for n in outfits.get(label, []):
		shown[n] = true
	var tongue_in: bool = entry.get("kind") == "character"  # a separate mesh: always out otherwise
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if listed.has(n) or (tongue_in and n.ends_with("Tongue_Tongue")):
			mi.visible = shown.has(n)
	root.set_meta("outfit", label)


# Switches to the following outfit; returns its label ("" when the entry has none).
static func cycle(root: Node3D, entry: Dictionary) -> String:
	var all := labels(entry)
	if all.is_empty():
		return ""
	var next: String = all[(all.find(root.get_meta("outfit", "")) + 1) % all.size()]
	apply(root, entry, next)
	return next
