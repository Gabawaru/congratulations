extends RefCounted
# How the next Nuit Blanche game starts, set by the menu (or the command line: shortcuts and the
# network self-test): "solo", "host" or "join". message: shown by the menu when a game ends badly.
#   SaveThem.exe -- --nuit-join=88.12.34.56[:port]   (the exported game: menu skipped)
#   godot --path game res://scenes/nuit.tscn -- --nuit-host [--nuit-name=X] [--nuit-autotest]
#   godot --path game res://scenes/nuit.tscn -- --nuit-join=127.0.0.1[:port] [--nuit-autotest]
# --histoire, alone or with one of these: the story mode instead of the arcade.

const PORT := 7777
const VERSION := "nuit-8"  # the host refuses players running another version of the game
const ARCADE := "mode arcade"  # what the host answers at the door
const STORY := "mode histoire"
const KNOCK_AFTER := 1.3  # seconds a client leaves the host to change scene (0.6) before it looks for it again
const BUILD_FILE := "res://build.txt"  # when the game was built, written by the export plugin

static var mode := "solo"
static var story := false  # the story mode, else the arcade
static var address := "127.0.0.1"
static var port := PORT
static var upnp := true  # the host asks its box to open the port (not in the self-test)
static var player_name := "Patron"
static var autotest := false
static var save_path := "user://nuit-blanche.json"
static var message := ""
static var from_town := false  # the arcade was entered by the lift of the restaurant, in the story mode: its way out goes back there
static var by_lift := false  # the town is entered from the arcade: by that lift
static var again := false  # everyone changes scene together: a client waits for the host to be there again
static var brought := 0  # jetons earned in the arcade by those who came from the town: they take them back up
static var scenes := 0  # those of the arcade's story: 0, shown when there is a screen; 1, always; -1, never (tests, pictures)
static var _args_read := false


# Reads the command line, once: back on the menu, what the player picks wins. True when it asks
# to start a game straight away (--nuit-solo, --nuit-host or --nuit-join=...).
static func from_args() -> bool:
	if _args_read:
		return false
	_args_read = true
	var direct := false
	for arg in OS.get_cmdline_user_args():
		if arg == "--nuit-solo":
			mode = "solo"
			direct = true
		elif arg == "--histoire":
			story = true
			direct = true
		elif arg == "--nuit-host":
			mode = "host"
			direct = true
		elif arg.begins_with("--nuit-join="):
			mode = "join"
			direct = true
			var target := parse_address(arg.get_slice("=", 1))
			if not target.is_empty():
				address = target[0]
				port = target[1]
		elif arg.begins_with("--nuit-port="):
			port = clampi(int(arg.get_slice("=", 1)), 1, 65535)
		elif arg.begins_with("--nuit-name="):
			player_name = arg.get_slice("=", 1)
		elif arg == "--nuit-autotest":
			autotest = true
			upnp = false
			save_path = "user://nuit-autotest.json"
	return direct


static func scene() -> String:
	return "res://scenes/histoire.tscn" if story else "res://scenes/nuit.tscn"


# Alone, everything still goes through the network's calls: a game left before this one took its peer away, and without
# one nothing would answer any more.
static func offline(net: MultiplayerAPI) -> void:
	if not net.multiplayer_peer is OfflineMultiplayerPeer:
		net.multiplayer_peer = OfflineMultiplayerPeer.new()


# The host tells whoever connects which mode it plays: a friend who asked for the other one is taken to the right scene.
# Bytes, not a call: the two scenes have no node in common to receive it.
static func say_mode(game: Node, in_story: bool, go: Callable) -> void:
	var net: MultiplayerAPI = game.multiplayer
	var tell := func(id: int) -> void:
		if mode == "host" and id != 1:
			net.send_bytes((STORY if in_story else ARCADE).to_utf8_buffer(), id)
	var hear := func(from: int, packet: PackedByteArray) -> void:
		if from == 1 and packet.get_string_from_utf8() == (ARCADE if in_story else STORY):
			story = not in_story
			go.call()
	net.peer_connected.connect(tell)
	net.peer_packet.connect(hear)
	game.tree_exiting.connect(func() -> void:  # the network outlives the scene, which must not go on answering for it
		net.peer_connected.disconnect(tell)
		net.peer_packet.disconnect(hear))


# What the title screen shows, for the player to know which game is running.
static func build() -> String:
	var date := FileAccess.get_file_as_string(BUILD_FILE).strip_edges() if FileAccess.file_exists(BUILD_FILE) else "version de travail"
	return "Version %s  ·  %s" % [VERSION.get_slice("-", 1), date]


# "1.2.3.4", "1.2.3.4:7777", "nom.exemple.fr:7000", "[::1]:7777" or a bare IPv6 address ->
# [host, port]; [] when it cannot be an address.
static func parse_address(text: String) -> Array:
	var t := text.strip_edges()
	var host := t
	var at_port := PORT
	if t.begins_with("["):  # [IPv6]:port
		var close := t.find("]")
		if close < 0:
			return []
		host = t.substr(1, close - 1)
		var rest := t.substr(close + 1)
		if rest.begins_with(":"):
			if not rest.substr(1).is_valid_int():
				return []
			at_port = int(rest.substr(1))
	elif t.count(":") == 1:
		host = t.get_slice(":", 0)
		var given := t.get_slice(":", 1)
		if not given.is_valid_int():
			return []
		at_port = int(given)
	if host == "" or " " in host or at_port < 1 or at_port > 65535:
		return []
	return [host, at_port]
