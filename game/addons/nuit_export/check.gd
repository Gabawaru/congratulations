extends SceneTree
# Are all the files of the game there? Run by construire-nuit-blanche.bat before an export:
#   godot --headless --path game --script res://addons/nuit_export/check.gd -- pc|mobile

func _initialize() -> void:
	var gone: PackedStringArray = preload("res://addons/nuit_export/files.gd").missing("mobile" in OS.get_cmdline_user_args())
	for path in gone:
		print("Manque : ", path)
	quit(1 if not gone.is_empty() else 0)
