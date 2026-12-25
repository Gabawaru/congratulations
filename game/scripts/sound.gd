extends RefCounted
# Shortcut to the Sfx autoload that also works from nodes not yet in the tree (tests).


static func play(role: String, volume_db := 0.0) -> void:
	var sfx := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")
	if sfx:
		sfx.play(role, volume_db)


static func at(role: String, where: Vector3, volume_db := 0.0, reach := 22.0) -> void:
	var sfx := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")
	if sfx:
		sfx.play_at(role, where, volume_db, reach)


static func music(role: String) -> void:
	var sfx := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")
	if sfx:
		sfx.play_music(role)
