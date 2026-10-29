extends RefCounted
# How the next Nuit Blanche game starts, set by the menu (or the command line, for the network
# self-test): "solo", "host" or "join". message: shown by the menu when a game ends badly.
#   godot --path game res://scenes/nuit.tscn -- --nuit-host [--nuit-name=X] [--nuit-autotest]
#   godot --path game res://scenes/nuit.tscn -- --nuit-join=127.0.0.1 [--nuit-autotest]

const PORT := 7777

static var mode := "solo"
static var address := "127.0.0.1"
static var player_name := "Patron"
static var autotest := false
static var save_path := "user://nuit-blanche.json"
static var message := ""


static func from_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--nuit-host":
			mode = "host"
		elif arg.begins_with("--nuit-join="):
			mode = "join"
			address = arg.get_slice("=", 1)
		elif arg.begins_with("--nuit-name="):
			player_name = arg.get_slice("=", 1)
		elif arg == "--nuit-autotest":
			autotest = true
			save_path = "user://nuit-autotest.json"
