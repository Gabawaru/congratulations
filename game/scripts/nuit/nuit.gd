extends Node3D
# Nuit Blanche: the hub (Fnop Salon, where the rescued girls live) and the night basements (lost
# girl to bring back to the elevator, tokens, batteries, hunters that a flashlight stuns and that
# cannot open a shut door). Solo or co-op over ENet: the host is the server and runs the hunters, the girl,
# the doors and the save; every peer runs its own player and sends where it is. The decors and most
# characters were prepared by addons/nuit_bake (see level.gd, cast.gd). Scenes play only for the
# player who chose them, in a private room loaded far away (adult area); the hub and the basements
# never show one.

signal _tick  # each frame: waited for instead of the tree's, so that nothing goes on once the game is left
signal _step  # each physics frame

const Model := preload("res://scripts/nuit/nuit_model.gd")
const Session := preload("res://scripts/nuit/session.gd")
const WalkGrid := preload("res://scripts/nuit/walk_grid.gd")
const UiScript := preload("res://scripts/nuit/nuit_ui.gd")
const TouchControls := preload("res://scripts/nuit/touch_controls.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Cast := preload("res://scripts/nuit/cast.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const Music := preload("res://scripts/nuit/music.gd")
const Pickups := preload("res://scripts/nuit/pickups.gd")
const Torches := preload("res://scripts/nuit/torches.gd")
const SalonLife := preload("res://scripts/nuit/salon_life.gd")
const Wheel := preload("res://scripts/nuit/wheel.gd")
const Wardrobe := preload("res://scripts/nuit/wardrobe.gd")
const Tale := preload("res://scripts/nuit/tale.gd")
const TalePlayer := preload("res://scripts/nuit/tale_player.gd")
const MapLoader := preload("res://scripts/map_loader.gd")
const SpawnerScript := preload("res://scripts/spawner.gd")
const Outfits := preload("res://scripts/outfits.gd")
const GlbLoader := preload("res://scripts/glb_loader.gd")
const Sound := preload("res://scripts/sound.gd")

const HUB := "salon"
const WHEEL_AT := Vector3(-54.325, 2.6, 31.8)  # on a wall of the Salon, facing the bar
const STAIRS := Vector3(-53.4, 1.01, 22.7)  # those of the Salon, behind their ropes: up to the town, once everyone is home
const ROOM_ORIGIN := Vector3(3000, 0, 0)
const CHAR_LAYER := 4  # girls, hunters, puppets: aimed at with E, never block the walk grid
const WALLS := 1 | 8  # the decor, and the invisible fences that close its ways out
const REACH := 2.2
const PICKUP := 1.3
const SIGHT := 16.0
const CATCH := 0.9
const PATROL_SPEED := 1.8
const GIRL_SPEED := 4.2
const LIGHT_RANGE := 14.0
const LIGHT_ANGLE := 0.25  # radians from the beam's axis
const LIGHT_TO_STUN := 0.9
const DARK_SIGHT := 0.6  # how far they see someone whose lamp is off, against lit
const BACK_SIGHT := 0.45  # and someone behind them
const MEMORY := 3.5  # seconds they run on to where they last saw someone
const RUN_NOISE := 5.0  # m/s: faster than this can be heard (see hear in DIFFICULTIES)
const KNOCK := 0.75  # seconds between two blows on a door
const DOOR_LISTEN := 1.6  # seconds spent at a shut door by one that only heard something behind it
const DOOR_AHEAD := 0.8  # metres before a shut door where a walker stops
const DOORS_LEFT_OPEN := 0.35  # share of the doors that stand open when a night begins
const HEARD_LEAVING := 14.0  # metres: a player this close is told that the door held
const TOO_CLOSE := 4.5  # metres: the girl opens no door with a hunter this near to it
const FLEE := 2.5  # seconds a dazzled hunter runs away before it hunts again
const LOOK_EVERY := 0.1  # seconds between two looks around of a hunter
const BATTERY_DRAIN := 1.6  # % per second
const BATTERY_PACK := 45.0
const LAMP_ENERGY := 3.5
const LAMP_ANGLE := 40.0  # half its cone, in degrees: bright in the middle, less and less to the edge
const LAMP_EDGE := 2.0  # (shaders/torch.gdshaderinc has the same beam, for phones)
const LAMP_COLOR := Color(1.0, 0.95, 0.85)
const FLASH_ANGLE := 0.7  # radians: a press of the lamp dazzles every hunter in view, about as wide as the screen
const FLASH_COST := 4.0  # % of battery, only when it dazzles someone
const FLASH_COOLDOWN := 0.8
const STAMINA_DRAIN := 22.0
const STAMINA_REGEN := 14.0
const SEND_RATE := 1.0 / 20.0
const SAFE_DISTANCE := 15.0
const CHASE := 18.0  # metres: a hunter on the hunt this close is a chase, and sounds like one
const GRACE := 2.0
const UNSTUCK_COOLDOWN := 8.0
const STUCK_HINT := 2.5  # seconds pushing against the decor before K is suggested
const PICKUP_RETRY := 1.5  # seconds before a pickup the host did not grant is asked again
const SMOOTH := 12.0  # how fast remote players, hunters and the girl glide to their last known spot
const CALL_DISTANCE := 25.0  # the lost girl calls for help when a player is this close
const NAME_DISTANCE := 8.0  # her name shows from here on
const PING_TIME := 6.0
const HOST_WAIT := 40.0  # seconds a client waits for the host when both have just changed scene
const CHAT_LENGTH := 120

const WALKS := 0  # what a hunter is doing, sent to the clients
const STANDS := 1
const DAZZLED := 2
const HUNTS := 3

@onready var player: CharacterBody3D = $Player

var model := Model.new()
var ui: CanvasLayer
var touch: CanvasLayer  # touch screen controls (phones, tablets), null with a keyboard
var spawner: Node3D
var phase := "hub"
var floor_index := 0
var difficulty := 1  # of the night, in Model.DIFFICULTIES: the host's choice
var map: Node3D  # a level.gd
var grid: RefCounted
var world_env: WorldEnvironment
var catalog: Node

# Peers: id -> {name, look, pos, yaw, pitch, light, speed, node, label, beam}
var peers := {}
var downed := {}  # peer id -> true
var _grace := {}  # peer id -> seconds of protection left after a revive

# Night (same on every peer, built from the host's layout)
var elevator := Vector3.ZERO
var tokens: Array = []  # {pos, node, taken}
var batteries: Array = []
var page := {}  # of the notebook, one a night: {number, pos, node, taken}, {} when they were all found here
var girl := {}  # {key, node, following (peer id), pos, yaw, path, think, moving, speed, opened, waits}
var hunters: Array = []  # see _add_hunter
var found := 0
var _requested := {}  # pickups asked to the server (index keys), not asked twice

# Hub
var hub_girls := {}  # key -> node
var _busy := {}  # key -> {node, pos, yaw, role, speed}: what each does there, as the host says
var _life := SalonLife.new()  # host only: who does what in the Salon
var _talks := {}  # host: peer id -> the girl it is talking to
var _life_left := 0.0
var tale: TalePlayer  # the scenes of the story
var _after := ""  # what there is to say once they are over
var _watching := {}  # host: the peers still looking at one
var _then := Callable()  # host: what waits for them

# Local player
var battery := 100.0
var stamina := 100.0
var _exhausted := false
var _send_left := 0.0
var _retreat_armed := 0.0
var moment: Node3D
var _moment_scene: Node3D
var _moment_anim := 0
var _moment_back := Transform3D()
var _autotest_left := 90.0
var _autotest_seen := false
var _autotest_door := -1
var _rng := RandomNumberGenerator.new()
var _run_speed := 8.0
var _night_ready := false
var _pending_progress := {}
var _pending_layout := {}  # the host's, received while the basement was still loading
var _waiting: Array = []  # [kind, args] of the events received before everything was in place
var _decor_ready := false
var _filled := false  # host: everything is placed in the basement and the others were told where
var _lost := ""  # who is lost in it
var _lost_file := []  # what was read of her original file, when her outfit was not prepared
var _caught_by := ""  # host: the last hunter that caught someone
var _dj: Node  # the music (music.gd)
var _fall: Tween  # of the player onto the floor, or back up
var _answered := false  # a client has heard from the host
var _arrived := false  # the decor is there, and everything in it
var _trip := 0  # counts the changes of place: one that is overtaken by the next stops there
var _jobs := []  # original files being read on other threads
var _dressing := {}  # girl -> the outfit that is on its way
var _finer := false  # the quality went up on the way: to be drawn once more behind the doors
var _away := {}  # host: the peers still loading the basement; nobody hunts them
var _calm := 0.0  # host: seconds before the hunters start hunting
var _me: Node3D  # the local player's body, seen in third person
var _flick_left := 0.0
var _flicks := 0
var _light_level := 1.0
var _danger := 0.0  # 0: nobody is after the player, 1: right behind
var _heart_left := 0.0
var _spotted_left := 0.0
var _hide_left := 0.0
var _check_left := 0.0
var _outside := 0.0  # seconds spent out of the level
var _leaving := false
var _unstuck_left := 0.0
var _flash_left := 0.0
var _burst := 1.0  # how much stronger the lamp is while it dazzles
var _near := 1.0  # and how much weaker with something right in front of it
var _salon := {}  # the Salon, kept in memory during the nights: {map, girls, wheel}
var _spun_by := []  # [name, prize] of the spin everyone is watching
var _paused := false  # solo pause menu: the basement waits
var _sign_text := ""  # what the elevator's sign says, with the E key (see _update_hud)
var act := {}  # what E does here and now (see _interaction)
var _call_left := 0.0
var _last_ping := {}  # peer id -> time of its last ping (host)
var _connect_left := 15.0  # a client gives up when the host has not answered by then
var _retry_left := 4.0
var _upnp: UPNP  # the port mapping asked to the box, removed on exit
var _upnp_thread: Thread
var public_address := ""


func _ready() -> void:
	catalog = get_node("/root/Catalog")
	_dj = Music.dj()
	Session.from_args()
	Pad.setup_menus()
	Quality.read()
	model.set_catalog(catalog.entries())
	_rng.randomize()
	spawner = SpawnerScript.new()
	spawner.name = "Spawner"
	add_child(spawner)
	_run_speed = player.run_speed
	player.collision_layer = 2
	player.collision_mask = WALLS
	player.lamp_pressed.connect(_lamp_pressed)
	var lamp: SpotLight3D = player.flashlight
	lamp.position = Vector3(0.15, -0.15, 0.25)  # behind the eye: a wall right in front is not burnt white
	lamp.light_color = LAMP_COLOR
	lamp.light_energy = LAMP_ENERGY
	lamp.spot_range = 22.0
	lamp.spot_angle = LAMP_ANGLE
	lamp.spot_angle_attenuation = LAMP_EDGE
	lamp.spot_attenuation = 0.8
	if Quality.on_phone():
		Torches.take(lamp)
	player.process_mode = Node.PROCESS_MODE_DISABLED  # nothing to stand on yet
	_fit_screen(get_tree().root)
	Pad.touch = TouchControls.wanted()
	ui = UiScript.new()
	add_child(ui)
	tale = TalePlayer.new()
	add_child(tale)
	tale.setup(self)
	tale.over.connect(_scenes_over)
	if Pad.touch:
		touch = TouchControls.new()
		touch.game = self
		touch.player = player
		add_child(touch)
	ui.gift_requested.connect(func(key): ui.close(); _ask("gift", [key]))
	ui.outfit_requested.connect(_cycle_outfit)
	ui.colour_requested.connect(_cycle_colour)
	ui.spin_requested.connect(func(): _ask("spin", []))
	ui.wear_requested.connect(_wear)
	ui.moment_requested.connect(_start_moment)
	ui.floor_requested.connect(func(i): ui.close(); _ask("start", [i]))
	ui.difficulty_requested.connect(func(i): _ask("difficulty", [i]))
	ui.options_changed.connect(_apply_options)
	ui.options_opened.connect(_hold_player)
	ui.closed.connect(func():
		_paused = false
		_free_player()
		if phase == "hub":
			if moment == null and not player.camera.current:
				player.camera.make_current()  # it was at the wheel
			_ask("talk", [""]))
	ui.dance_requested.connect(func(key):
		if hub_girls.has(key):
			_ask("dance", [key])
			_bubble(hub_girls[key], "Regarde-moi bien !", 2.5))
	ui.chat_sent.connect(func(text):
		_free_player()
		if text.strip_edges() != "":
			_ask("chat", [text]))
	ui.scene_requested.connect(func(id): ui.close(); _show_scenes([id]))
	ui.unstuck_requested.connect(func(): ui.close(); _unstick())
	ui.menu_requested.connect(func(): _quit_to_menu(""))
	ui.quit_requested.connect(func(): get_tree().quit())
	_build_environment()
	_apply_options()
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.server_disconnected.connect(func():
		if not Session.again:  # else it was the game everyone has just left, closing
			_quit_to_menu("L'hôte a quitté la partie."))
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, Session.player_name, Session.VERSION))
	multiplayer.connection_failed.connect(func():
		if not Session.again:
			_quit_to_menu(_no_answer()))
	Session.say_mode(self, false, _other_mode)
	if Session.again and Session.mode == "join":
		_connect_left = HOST_WAIT
		_retry_left = Session.KNOCK_AFTER
	elif not _start_network():
		return
	if Session.mode != "join":
		Session.again = false
		var error := model.load_file(Session.save_path)
		if error != "":
			ui.say(error, 10.0)
		model.fill_wheel(_rng)
		peers[1] = _peer_entry(Session.player_name)
		_enter_hub([], "", "", "", "", Tale.due(model.state))
	else:
		ui.say("Connexion à %s:%d..." % [Session.address, Session.port], _connect_left)


func _start_network() -> bool:
	if Session.mode == "solo":
		Session.offline(multiplayer)
		return true
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(Session.port, 4) if Session.mode == "host" else peer.create_client(Session.address, Session.port)
	if error != OK:
		_quit_to_menu("Réseau indisponible (port %d déjà pris par une autre partie ?)." % Session.port if Session.mode == "host"
			else "Adresse introuvable : %s." % Session.address)
		return false
	multiplayer.multiplayer_peer = peer
	if Session.mode == "host" and Session.upnp and not Session.autotest:
		_upnp_thread = Thread.new()
		_upnp_thread.start(_open_port)
	return true


# The friend plays the story mode: we knock there.
func _other_mode() -> void:
	if _leaving:
		return
	_leaving = true
	multiplayer.multiplayer_peer = null
	get_tree().change_scene_to_file.call_deferred(Session.scene())


func _no_answer() -> String:
	return ("Pas de réponse de %s:%d. Vérifie l'adresse, que l'hôte a bien lancé « Héberger » et que le port UDP %d "
		+ "est ouvert chez lui (ou jouez via un VPN de jeu : Radmin VPN, ZeroTier, Tailscale).") % [Session.address, Session.port, Session.port]


# Host, in a thread (discovery takes a few seconds): ask the box to forward the game's UDP port.
func _open_port() -> void:
	var upnp := UPNP.new()
	var address := ""
	if upnp.discover(2000, 2) == UPNP.UPNP_RESULT_SUCCESS and upnp.get_gateway() != null and upnp.get_gateway().is_valid_gateway():
		if upnp.add_port_mapping(Session.port, Session.port, "Save them FNAF Edition", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS:
			_upnp = upnp
			address = upnp.query_external_address()
	_port_opened.call_deferred(address)


func _port_opened(address: String) -> void:
	_upnp_thread.wait_to_finish()
	_upnp_thread = null
	public_address = address
	if address != "":
		ui.say("Port %d ouvert sur ta box. Adresse à donner à tes amis : %s:%d (%s pour la copier)" % [Session.port, address, Session.port, Pad.press("menu", "Échap")], 10.0)
	elif _upnp != null:
		ui.say("Port %d ouvert sur ta box. %s : adresses à donner à tes amis." % [Session.port, Pad.press("menu", "Échap")], 8.0)
	else:
		ui.say("La box n'a pas ouvert le port %d (UPnP). Même réseau local, port à ouvrir à la main ou VPN de jeu." % Session.port, 10.0)


func _exit_tree() -> void:
	for job in _jobs:
		WorkerThreadPool.wait_for_task_completion(job)
	if _upnp_thread != null:
		_upnp_thread.wait_to_finish()
	if _upnp != null:
		_upnp.delete_port_mapping(Session.port, "UDP")
		_upnp = null
	if not _salon.is_empty():  # out of the scene during a night: nobody else frees it
		for node: Node in [_salon.map] + _salon.girls.values():
			if node.get_parent() == null:
				node.free()
		_salon = {}


func _quit_to_menu(text: String) -> void:
	if _leaving:
		return
	_leaving = true  # nothing runs any more until the menu replaces this scene
	Session.message = text
	if Session.autotest:
		print("AUTOTEST FAIL: ", text)
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = null
	get_tree().change_scene_to_file.call_deferred("res://scenes/nuit_menu.tscn")


func _peer_entry(peer_name: String, look := 0) -> Dictionary:
	return {"name": peer_name, "look": look, "pos": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0, "light": false, "speed": 0.0, "node": null, "label": null, "beam": null}


# The player stands still while a panel is open, on the floor, or while the place loads.
func _free_player() -> void:
	var held: bool = not _arrived or ui.is_open() or ui.chat_open() or tale.on() or downed.has(multiplayer.get_unique_id())
	player.process_mode = Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_INHERIT


func _hold_player() -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_paused = multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func _apply_options() -> void:
	player.look_scale = Quality.look
	Quality.apply(get_viewport(), player.flashlight)
	Quality.write()


# --- network: lobby ---

@rpc("any_peer", "reliable")
func _hello(peer_name: String, version: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if version != Session.VERSION:
		_refused.rpc_id(id, "L'hôte a une autre version du jeu (%s, toi %s) : mettez-vous à jour tous les deux." % [Session.VERSION, version])
		get_tree().create_timer(1.0).timeout.connect(func():
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
				multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	var wanted := peer_name.substr(0, 20).strip_edges() if peer_name.strip_edges() != "" else "Joueur %d" % id
	var taken: Array = peers.values().map(func(p): return p.name)
	var unique := wanted
	var n := 2
	while unique in taken:  # two "Patron": the second is "Patron 2"
		unique = "%s %d" % [wanted, n]
		n += 1
	var looks: Array = peers.values().map(func(p): return p.look)
	var look := 0
	while look in looks:  # nobody else's face, as long as there are some left
		look += 1
	peers[id] = _peer_entry(unique, look % Cast.LOOKS)
	_names.rpc(_peer_names())
	_roster.rpc_id(id, model.state)
	if phase == "night":
		_away[id] = true
		_descend.rpc_id(id, floor_index, difficulty, _lost)
		if _filled:  # else it gets the layout with everyone
			_enter_night.rpc_id(id, _layout())
			_catch_up.rpc_id(id, _night_progress())
	else:
		_enter_hub.rpc_id(id, map.open_doors() if _arrived else [])
	ui.say("%s a rejoint la partie." % peers[id].name)


func _peer_names() -> Dictionary:
	var out := {}
	for id in peers:
		out[id] = [peers[id].name, peers[id].look]
	return out


@rpc("authority", "call_local", "reliable")
func _names(names: Dictionary) -> void:
	for id in names:
		if not peers.has(id):
			peers[id] = _peer_entry(names[id][0], names[id][1])
		peers[id].name = names[id][0]
		if id == multiplayer.get_unique_id() and peers[id].look != names[id][1]:
			peers[id].look = names[id][1]
			_drop_me()
	for id in peers.keys():
		if not names.has(id):
			_drop_peer(id)
	for id in peers:
		_ensure_puppet(id)


func _on_peer_left(id: int) -> void:
	if Session.autotest and multiplayer.is_server():
		print("AUTOTEST OK: host done (%s left)" % peers.get(id, {}).get("name", id))
		get_tree().quit(0)
		return
	if peers.has(id):
		ui.say("%s a quitté la partie." % peers[id].name)
	_drop_peer(id)
	if multiplayer.is_server():
		_names.rpc(_peer_names())
		if girl.get("following", 0) == id:
			_event.rpc("escort", [0])
		_check_wipe()


func _drop_peer(id: int) -> void:
	if not peers.has(id):
		return
	if peers[id].node:
		peers[id].node.queue_free()
	peers.erase(id)
	downed.erase(id)
	_away.erase(id)
	_talks.erase(id)
	_watching.erase(id)


@rpc("authority", "call_local", "reliable")
func _roster(state: Dictionary) -> void:
	model.state = Model.normalise(state) if Model.validate(state) else model.state
	if phase != "hub" or not _arrived:
		return
	_check_outfits()
	_spawn_hub_girls()


# The girls of the Salon wear what was chosen for them, by anyone.
func _check_outfits() -> void:
	for key: String in hub_girls:
		if not model.is_rescued(key):
			continue
		var chosen: Dictionary = model.state.girls[key]
		if hub_girls[key].get_meta("colour", "") != chosen.colour:
			Wardrobe.dye(hub_girls[key], chosen.colour)
		if hub_girls[key].get_meta("outfit", "") != chosen.outfit and _dressing.get(key) != chosen.outfit:
			_dress(key, chosen.outfit)


func _broadcast_state() -> void:
	var error := model.save_file(Session.save_path)
	if error != "":
		ui.say(error)
	_roster.rpc(model.state)


# --- network: players ---

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _p(pos: Vector3, yaw: float, pitch: float, light: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id):
		return
	var p: Dictionary = peers[id]
	var now := Time.get_ticks_msec() / 1000.0
	var flat := Vector2(pos.x - p.pos.x, pos.z - p.pos.z).length()
	p.speed = lerpf(p.speed, minf(flat / clampf(now - p.get("heard", now), SEND_RATE * 0.5, 0.5), 12.0), 0.4)
	p.heard = now
	p.pos = pos
	p.yaw = yaw
	p.pitch = pitch
	p.light = light
	_ensure_puppet(id)
	var node: Node3D = p.node
	if node:
		if node.global_position.distance_to(pos) > 4.0:  # teleported (elevator, K): no gliding
			node.global_position = pos
		p.beam.visible = light
		p.beam.rotation.x = pitch


func _ensure_puppet(id: int) -> void:
	if id == multiplayer.get_unique_id() or not peers.has(id) or peers[id].node != null:
		return
	var node: Node3D = Cast.make(Cast.avatar(peers[id].look))
	if node == null:
		node = Cast.Actor.new()
	spawner.add_child(node)
	node.visible = false  # until it says where it is
	node.global_position = peers[id].pos
	var label := Label3D.new()
	label.text = peers[id].name
	label.position.y = 2.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.add_to_group("far")
	node.add_child(label)
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, 1.5, 0)
	beam.rotation.y = PI  # the avatar faces +Z; the beam looks along -Z
	beam.spot_range = LIGHT_RANGE + 6.0
	beam.spot_angle = LAMP_ANGLE
	beam.spot_angle_attenuation = LAMP_EDGE
	beam.spot_attenuation = 0.8
	beam.light_color = LAMP_COLOR
	beam.light_energy = LAMP_ENERGY
	beam.visible = false
	node.add_child(beam)
	if Quality.on_phone():
		Torches.take(beam)
	node.set_meta("peer", id)
	peers[id].node = node
	peers[id].label = label
	peers[id].beam = beam


# The local player's own body: only seen from behind, in third person, and in the scenes of the story.
func show_me(delta: float) -> void:
	var seen: bool = tale.on() or (player.third_person and _arrived and moment == null and player.camera.position.z > 0.9 and player.camera.current)
	if not seen:
		if _me != null:
			_me.visible = false
		return
	var id := multiplayer.get_unique_id()
	if _me == null:
		_me = Cast.make(Cast.avatar(peers.get(id, {}).get("look", 0)))
		if _me == null:
			return
		spawner.add_child(_me)
	_me.visible = not tale.hides(_me)
	_me.global_position = player.global_position
	_me.rotation.y = player.rotation.y + PI
	_me.light(map, _light_level, delta)
	if downed.has(id):
		_me.play("down")
	else:
		_me.go(Vector2(player.velocity.x, player.velocity.z).length() if player.process_mode != Node.PROCESS_MODE_DISABLED else 0.0)


func me_body() -> Node3D:
	return _me


func _drop_me() -> void:
	if _me != null:
		_me.queue_free()
		_me = null


func _peer_pos(id: int) -> Vector3:
	if id == multiplayer.get_unique_id():
		return player.global_position
	return peers[id].pos if peers.has(id) else Vector3(INF, INF, INF)


# How fast a player goes over the ground (m/s): running can be heard.
func _peer_speed(id: int) -> float:
	if id == multiplayer.get_unique_id():
		return Vector2(player.velocity.x, player.velocity.z).length() if player.process_mode != Node.PROCESS_MODE_DISABLED else 0.0
	return peers[id].speed if peers.has(id) else 0.0


func _peer_light(id: int) -> Array:  # [on, eye, forward]
	if id == multiplayer.get_unique_id():
		return [player.flashlight.visible, player.camera.global_position, -player.camera.global_basis.z]
	var p: Dictionary = peers[id]
	var forward := Basis.from_euler(Vector3(p.pitch, p.yaw, 0)) * Vector3.FORWARD
	return [p.light, p.pos + Vector3.UP * 1.6, forward]


# --- network: requests from players (validated by the host) ---

@rpc("any_peer", "call_local", "reliable")
func _req(kind: String, args: Array) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:  # called directly on the host (tests)
		id = multiplayer.get_unique_id()
	if not peers.has(id):
		return
	var at := _peer_pos(id)
	match kind:
		"take", "battery":
			var list: Array = tokens if kind == "take" else batteries
			var i: int = args[0]
			if phase == "night" and i >= 0 and i < list.size() and not list[i].taken and at.distance_to(list[i].pos) < PICKUP + 1.5:
				_event.rpc(kind, [i, id])
		"page":
			if phase == "night" and not page.is_empty() and not page.taken and at.distance_to(page.pos) < PICKUP + 1.5:
				if not page.number in model.state.pages:
					model.state.pages.append(page.number)
				_event.rpc("page", [page.number, id])
				_broadcast_state()  # kept even if the night is lost
		"watching":
			if args[0]:
				_watching[id] = true
			else:
				_watching.erase(id)
		"escort":
			if phase == "night" and not girl.is_empty() and not downed.has(id) and at.distance_to(girl.pos) < REACH + 1.0:
				_event.rpc("escort", [id])
		"revive":
			var target: int = args[0]
			if phase == "night" and downed.has(target) and not downed.has(id) and at.distance_to(_peer_pos(target)) < REACH + 1.0:
				_event.rpc("revive", [target, id])
		"flash":
			if phase == "night" and not downed.has(id) and args.size() == 2 and args[0] is Vector3 and args[1] is Vector3 \
					and at.distance_to(args[0]) < 6.0 and not Model.DIFFICULTIES[difficulty].aim:  # the camera may stand behind the player
				var dazzled := _in_flash(args[0], args[1])
				for h: Dictionary in dazzled:
					_dazzle(h)
				if not dazzled.is_empty():
					_event.rpc("flash", [id])
		"elevator":
			if phase == "night" and not downed.has(id) and at.distance_to(elevator) < REACH + 1.5:
				var home: bool = not girl.is_empty() and girl.following != 0 and girl.pos.distance_to(elevator) < 4.0
				_finish_night(home, not home)
		"start":
			var i: int = args[0]
			if phase == "hub" and _arrived and id == 1 and i >= 0 and i <= model.state.deepest and not _wait_for_them(func(): _ask("start", [i])):
				_descend.rpc(i, int(model.state.difficulty), model.lost_girl(Model.FLOORS[i].pool, _rng))
		"town":
			if phase == "hub" and _arrived and id == 1 and model.finished() and not _wait_for_them(func(): _ask("town", [])):
				_up_to_town.rpc()
		"difficulty":
			if phase == "hub" and id == 1:
				model.set_difficulty(args[0])
				_broadcast_state()
		"here":  # its basement is loaded: it can be hunted now
			_away.erase(id)
		"door":
			var i: int = args[0]
			if _arrived and not downed.has(id) and i >= 0 and i < map.doors.size() and map.doors[i].node != null \
					and _flat(at, map.door_at(i)) < REACH + 1.5:
				if args[1] or not _in_the_way(i):
					if not args[1]:
						_push_out(i, at)
					_event.rpc("door", [i, bool(args[1])])
				else:
					_tell.rpc_id(id, "Quelqu'un est dans le passage.")
		"talk":  # the girl whose panel is open: she stays with them ("": closed)
			_talks[id] = str(args[0])
		"dance":
			_life.dance(str(args[0]))
		"gift":
			var msg := model.gift(args[0])
			if msg != "":
				_broadcast_state()
				_tell.rpc_id(id, msg)
		"outfit":
			model.set_outfit(str(args[0]), str(args[1]))
			_broadcast_state()
		"colour":
			model.set_colour(str(args[0]), str(args[1]))
			_broadcast_state()
		"spin":
			if phase == "hub" and _arrived and not _salon.wheel.turning and _flat(at, WHEEL_AT) < REACH + 3.0:
				var before: Array = model.state.wheel.duplicate(true)
				var got := model.spin(_rng)
				if got.is_empty():
					_tell.rpc_id(id, "Il faut %d jetons pour tourner la roulette." % Model.SPIN_COST)
				else:
					_spun.rpc(peers[id].name, before, got.index, _rng.randf_range(-1.0, 1.0))
					_broadcast_state()
		"seen":
			if not args[0] in model.state.seen:
				model.mark_seen(args[0])
				_broadcast_state()
		"chat":
			var text := str(args[0]).replace("\n", " ").strip_edges().substr(0, CHAT_LENGTH)
			if text != "":
				_chat.rpc(peers[id].name, text)
		"ping":
			var now := Time.get_ticks_msec() / 1000.0
			if args[0] is Vector3 and now - _last_ping.get(id, -INF) > 1.0:
				_last_ping[id] = now
				_ping.rpc(peers[id].name, args[0])


# A request to the host, only while the game is connected (or solo).
func _ask(kind: String, args: Array) -> void:
	if _online():
		_req.rpc_id(1, kind, args)


func _online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and (peer is OfflineMultiplayerPeer or peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)


@rpc("authority", "call_local", "reliable")
func _tell(text: String) -> void:
	ui.say(text)


@rpc("authority", "reliable")
func _refused(text: String) -> void:
	_quit_to_menu(text)


@rpc("authority", "call_local", "reliable")
func _chat(who: String, text: String) -> void:
	ui.add_chat(who, text)


# A marker every player sees through walls for a few seconds (G: "par ici", "un traqueur", ...).
@rpc("authority", "call_local", "reliable")
func _ping(who: String, at: Vector3) -> void:
	var marker := Label3D.new()
	marker.text = "%s\n◊" % who  # a sign the game's own font has: a phone may not have the others
	marker.position = at + Vector3.UP * 0.3
	marker.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.add_to_group("far")
	marker.no_depth_test = true
	marker.font_size = 40
	marker.outline_size = 10
	marker.modulate = Color(0.4, 0.9, 1.0)
	add_child(marker)
	get_tree().create_timer(PING_TIME).timeout.connect(marker.queue_free)


# --- changes of place ---

# Goes to a decor, behind the doors of the elevator. Its file and those of the characters (`cast`) are read in
# the background, so that the picture never freezes; the Salon stays in memory once it is read.
# False when another change of place overtook this one.
func _go_to(level: String, card: Dictionary, cast: Array) -> bool:
	_trip += 1
	var trip := _trip
	_arrived = false
	_decor_ready = false
	_waiting.clear()
	_free_player()
	ui.show_loading(card)
	_dj.calm_down(0.3)
	_dj.play("", "", 0.7)
	_dj.air("", 0.7)
	for id in peers:
		cast.append(Cast.avatar(peers[id].look))
		peers[id].heard = 0.0
		if peers[id].node:
			peers[id].node.visible = false
	var known: bool = level == HUB and not _salon.is_empty()
	var decor := Cast.decor(level)
	var wanted := Cast.missing(cast)
	if not known and not Cast.holds(level):
		wanted.append(decor)
	for path in wanted:
		if not ResourceLoader.exists(path):
			_quit_to_menu("Il manque un fichier du jeu (%s). Relance construire-nuit-blanche.bat." % path)
			return false
	for path in wanted:
		ResourceLoader.load_threaded_request(path)
	wanted.append_array(Cast.owed)
	Cast.owed.clear()
	var scene: PackedScene = null
	for i in wanted.size():  # to the end even when overtaken: what was asked must be taken
		var share := []
		while ResourceLoader.load_threaded_get_status(wanted[i], share) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if trip == _trip:
				ui.set_loading((i + share[0]) / wanted.size() * 0.9)
			await _tick
		var got: PackedScene = ResourceLoader.load_threaded_get(wanted[i])
		if wanted[i] == decor and level != HUB:
			scene = got
		else:
			Cast.keep(wanted[i], got)
	if level == HUB:
		scene = Cast.kept(HUB)
	while trip == _trip and not ui.lift.is_shut():  # what follows holds the picture for a moment
		await _tick
	if trip != _trip:
		return false
	_finer = Quality.settle(get_viewport(), player.flashlight)
	if not known and scene == null:
		_quit_to_menu("Le décor « %s » est illisible." % card.title)
		return false
	map = _salon.map if known else scene.instantiate()
	map.name = "Map"
	map.setup()
	map.reset_doors()
	add_child(map)
	grid = map.grid
	if level == HUB and not known:
		_salon = {"map": map, "girls": {}, "wheel": Wheel.new()}
		map.add_child(_salon.wheel)
		_salon.wheel.global_position = WHEEL_AT
		_salon.wheel.rotation.y = -PI / 2.0
		_salon.wheel.stopped.connect(_wheel_stopped)
	await _step  # the collisions are there from the next physics frame on
	await _step
	if trip != _trip:
		return false
	map.add_buttons(level)
	return true


# Shows everything once behind the doors, lamp on then off: later, turning the head or
# lighting the lamp never stops the game while the graphics card gets ready (a few seconds, only the
# very first time). False when overtaken.
func _warm_up(actors: Array) -> bool:
	var trip := _trip
	ui.set_loading(0.92, "Préparation des images, plus longue la toute première fois...")
	await _tick  # on screen before it starts
	if trip != _trip:
		return false
	map.show_all()
	var lit: bool = player.flashlight.visible
	var yaw: float = player.rotation.y
	var homes: Array = actors.map(func(a: Node3D): return a.global_position)
	for k in 8:
		player.flashlight.visible = k < 4
		player.rotation.y = yaw + k * PI / 2.0
		for i in actors.size():
			if i % 4 == k % 4:
				actors[i].global_position = player.camera.global_position - player.camera.global_basis.z * 3.0 + Vector3.DOWN
		await _tick
		if trip != _trip:
			return false
	for i in actors.size():
		actors[i].global_position = homes[i]
	player.rotation.y = yaw
	player.flashlight.visible = lit
	ui.set_loading(1.0)
	return true


# Everything is in place: once the card was read, what happened in the meantime is caught up and the
# doors open. False when overtaken.
func _arrive() -> bool:
	var trip := _trip
	ui.set_loading(1.0)
	while ui.loading_left() > 0.0:
		await _tick
		if trip != _trip:
			return false
	_arrived = true
	for e: Array in _waiting:
		_event(e[0], e[1])
	_waiting.clear()
	_free_player()
	ui.hide_loading()
	if not multiplayer.is_server():
		_ask("here", [])
	return true


# Takes down the place the player is leaving. The Salon and its girls wait in memory.
func _leave_place() -> void:
	tale.stop(true)
	_after = ""
	_watching.clear()
	_then = Callable()
	_end_moment()
	ui.close()
	ui.veil.visible = false
	ui.set_danger(0.0)
	_danger = 0.0
	_dj.muffle(false)
	_lie_down(false, true)
	_arrived = false
	_night_ready = false
	_filled = false
	for t in tokens + batteries:
		t.node.queue_free()
	tokens.clear()
	batteries.clear()
	if not page.is_empty():
		page.node.queue_free()
	page = {}
	for h in hunters:
		h.node.queue_free()
	hunters.clear()
	if not girl.is_empty():
		girl.node.queue_free()
	girl = {}
	for key: String in hub_girls:
		spawner.remove_child(hub_girls[key])
		_salon.girls[key] = hub_girls[key]
	hub_girls.clear()
	_busy.clear()
	_talks.clear()
	downed.clear()
	_grace.clear()
	_away.clear()
	_requested.clear()
	found = 0
	battery = 100.0
	stamina = 100.0
	_exhausted = false
	player.flashlight.visible = false
	if map != null:
		remove_child(map)
		if map != _salon.get("map"):
			map.queue_free()
	map = null
	grid = null


# --- hub ---

# The Salon. open_doors: as they are at the host's, for someone who joins. how: the way the night ended
# ("won", "lost", "fled", "" when there was none), what there is to say about it, the hunter that
# caught the last one standing, and the girl brought back. scenes: those of the story to show there.
@rpc("authority", "call_local", "reliable")
func _enter_hub(open_doors: Array, how := "", text := "", by := "", back := "", scenes := []) -> void:
	_answered = true
	Session.again = false
	_leave_place()
	phase = "hub"
	var known := not _salon.is_empty()
	var home := {"title": {"won": "Nuit réussie", "lost": "À terre !", "fled": "Retour au Salon"}.get(how, "Le Salon"), "text": text,
		"facts": "%d jetons   ·   %d filles sauvées sur %d" % [model.state.tokens, model.state.girls.size(), Model.GIRLS.size()],
		"picture": by if by != "" else "salon", "sign": "0", "tone": {"won": "won", "lost": "lost"}.get(how, "up"),
		"least": {"won": 2.4, "lost": 0.9, "fled": 1.5}.get(how, 0.8)}
	if how != "":
		Sound.play({"won": "saved", "lost": "lost", "fled": "lift"}[how], -5.0)
		home.tip = Tale.comment(how, by, hash(text))
	if not TalePlayer.wanted():
		scenes = []
	var originals := {}
	for key: String in model.state.girls:
		if not _salon.get("girls", {}).has(key) and Cast.dressed(key, model.state.girls[key].outfit) == "":
			originals[key] = []
			_read_file(catalog.get_entry(Model.GIRLS[key].hub).glb, originals[key])
	var bodies: Array = model.state.girls.keys().map(func(key): return Cast.dressed(key, model.state.girls[key].outfit))
	if not await _go_to(HUB, home, bodies + tale.needs(scenes)):
		return
	var trip := _trip
	while not _jobs.is_empty():
		await _tick
		if trip != _trip:
			return
	for i: int in open_doors:
		map.set_door(i, true, true)
	elevator = map.start
	_elevator_sign("ASCENSEUR\nE : descendre")
	_place_player(elevator)
	_face_the_room()
	for key: String in _salon.girls:
		spawner.add_child(_salon.girls[key])
		hub_girls[key] = _salon.girls[key]
	_salon.girls = {}
	_salon.wheel.turning = false
	_salon.wheel.show_prizes(model.state.wheel)
	if multiplayer.is_server():
		_life.open(map, model.state.girls.keys(), _rng, how, back)
	_spawn_hub_girls(originals)
	for key: String in hub_girls:  # the welcome of the Salon is the first thing said
		hub_girls[key].set_meta("greeted", true)
	_set_light()
	if (not known or _finer) and not await _warm_up(hub_girls.values()):
		return
	if not await _arrive():
		return
	_check_outfits()
	_dj.play("salon", {"won": "gagne", "lost": "perdu"}.get(how, ""))
	_after = text
	_show_scenes(scenes)


# --- the story ---

# Shows these scenes, for this player only, then says what was left to say.
func _show_scenes(ids: Array) -> void:
	if not ids.is_empty() and phase == "hub" and _arrived and TalePlayer.wanted():
		tale.begin(ids, multiplayer.is_server() and model.finished())
	if tale.on():
		_free_player()
		_ask("watching", [true])
	elif _after != "":
		ui.say(_after, 5.0)
		_after = ""


func _scenes_over(then: String) -> void:
	if _leaving:
		return
	_free_player()
	_ask("watching", [false])
	if _after != "":
		ui.say(_after, 5.0)
		_after = ""
	if multiplayer.is_server():
		model.save_file(Session.save_path)
	if then == "town":
		_ask("town", [])


# Host: whether someone else is still looking at a scene. What was asked is then done as soon as it is over, or
# at once when it is asked again.
func _wait_for_them(then: Callable) -> bool:
	var others: Array = _watching.keys().filter(func(id): return id != 1 and peers.has(id))
	if others.is_empty() or _then.is_valid():
		_then = Callable()
		return false
	_then = then
	ui.say("%s regarde encore la scène : on part juste après. Redemande pour partir tout de suite." % peers[others[0]].name, 6.0)
	return true


# What the camera of a scene sees is drawn from there at once.
func seen_from(eye: Vector3) -> void:
	map.look_from(eye)
	_hide_left = 0.0
	_light_actors(0.0)


func _ask_town() -> void:
	ui.open_question("Monter en ville", "En haut de l'escalier, il y a Baie-Néon et le mode histoire. Le Salon reste ouvert : le vieux monte-charge du restaurant y redescend quand tu veux.",
		"Monter en ville", func(): _ask("town", []))


# Everyone goes up together, into the story mode: the host is there first, the others find it again.
@rpc("authority", "call_local", "reliable")
func _up_to_town() -> void:
	if _leaving:
		return
	_leaving = true
	tale.stop(true)
	Session.again = not multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	Session.from_town = false
	Session.by_lift = true
	ui.show_loading({"title": "Baie-Néon", "sign": "0", "text": "La porte est lourde. Il fallait tirer.", "tone": "up", "picture": "ville"})
	Sound.play("lift", -6.0)
	if multiplayer.is_server() and Session.again:  # the others must hear of it before it leaves
		await get_tree().create_timer(0.6).timeout
	multiplayer.multiplayer_peer = null
	Session.story = true
	get_tree().change_scene_to_file.call_deferred(Session.scene())


# originals: girl -> what was read of her original file, for those whose outfit was not prepared.
func _spawn_hub_girls(originals := {}) -> void:
	if map == null or phase != "hub":
		return
	for key: String in model.state.girls:
		if not hub_girls.has(key):
			var node: Node3D = Cast.make_girl(key, catalog.get_entry(Model.GIRLS[key].hub), model.state.girls[key].outfit, originals.get(key, []))
			if node == null:
				continue
			spawner.add_child(node)
			_settle_girl(key, node)
		if not _busy.has(key):
			if multiplayer.is_server() and not _life.girls.has(key):
				_life.add(key)
			_busy[key] = {"node": hub_girls[key], "pos": map.start, "yaw": 0.0, "role": "idle", "speed": 0.0}
			if multiplayer.is_server():
				_busy[key].merge(_seen_doing(key), true)
			hub_girls[key].global_position = _busy[key].pos
			hub_girls[key].rotation.y = _busy[key].yaw


func _seen_doing(key: String) -> Dictionary:
	var g: Dictionary = _life.girls[key]
	return {"pos": g.pos, "yaw": g.yaw, "role": g.role}


func _settle_girl(key: String, node: Node3D) -> void:
	hub_girls[key] = node
	Wardrobe.dye(node, model.state.girls[key].colour)
	if _busy.has(key):
		_busy[key].node = node
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = Model.GIRLS[key].name
	tag.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	tag.position.y = Cast.TOP[key]
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.pixel_size = 0.0032
	tag.outline_size = 14
	node.add_child(tag)


# Host: the life of the Salon goes on, and the others are told.
func _live(delta: float) -> void:
	var here: Array = peers.keys().filter(func(id): return not _away.has(id)).map(_peer_pos)
	var talks := {}
	for id in _talks:
		if _talks[id] != "" and peers.has(id):
			talks[_talks[id]] = _peer_pos(id)
	_life.step(delta, here, talks)
	for key: String in _busy:
		if _life.girls.has(key):
			_busy[key].merge(_seen_doing(key), true)
	for line: Array in _life.said:
		_say.rpc(line[0], line[1])
	_life.said.clear()
	_life_left -= delta
	if _life_left <= 0.0 and peers.size() > 1:
		_life_left = 0.1
		_h.rpc(_busy.keys().map(func(k): return [k, _busy[k].pos, _busy[k].yaw, _busy[k].role]))


@rpc("authority", "call_remote", "unreliable_ordered")
func _h(states: Array) -> void:
	if phase != "hub":
		return
	for s: Array in states:
		if _busy.has(s[0]):
			_busy[s[0]].merge({"pos": s[1], "yaw": s[2], "role": s[3]}, true)


# A girl of the Salon says something, for those who are near.
@rpc("authority", "call_local", "reliable")
func _say(key: String, line: String) -> void:
	if phase == "hub" and _arrived and hub_girls.has(key) and hub_girls[key].get_node_or_null("Bubble") == null:
		_bubble(hub_girls[key], line, 3.5)


func _cycle_outfit(key: String) -> void:
	if not hub_girls.has(key):
		return
	var all := model.wardrobe(key, Outfits.labels(catalog.get_entry(Model.GIRLS[key].hub)))
	if all.size() < 2:
		ui.say("%s n'a qu'une tenue, mais toutes les couleurs de la roulette lui vont." % Model.GIRLS[key].name)
		return
	var worn: String = hub_girls[key].get_meta("outfit", "")
	if worn == "":  # her usual one
		worn = Cast.DRESSED[key].keys()[0]
	var next: String = all[(all.find(worn) + 1) % all.size()]
	_dress(key, next)
	_ask("outfit", [key, next])


func _cycle_colour(key: String) -> void:
	var all := model.colours(key)
	if not hub_girls.has(key):
		return
	if all.size() < 2:
		ui.say("Aucune couleur gagnée pour %s : tente la roulette, en face du bar." % Model.GIRLS[key].name)
		return
	var next: String = all[(all.find(hub_girls[key].get_meta("colour", "")) + 1) % all.size()]
	Wardrobe.dye(hub_girls[key], next)
	ui.say("Couleur : %s" % (next if next != "" else "la sienne"), 2.0)
	_ask("colour", [key, next])


# What was just won, put on at once.
func _wear(prize: Dictionary) -> void:
	if prize.kind == "clothes":
		_ask("outfit", [prize.girl, prize.name])
	else:
		_ask("colour", [prize.girl, prize.name])
	ui.say("%s l'essaie tout de suite." % Model.GIRLS[prize.girl].name, 2.5)


# Someone turned the wheel of the Salon: prizes, as they were; index, the one it stops on.
@rpc("authority", "call_local", "reliable")
func _spun(who: String, prizes: Array, index: int, off: float) -> void:
	if phase != "hub" or not _arrived:
		return
	_spun_by = [who, prizes[index]]
	_salon.wheel.show_prizes(prizes)
	_salon.wheel.spin(index, off)
	ui.wheel_turns()


func _wheel_stopped() -> void:
	if _spun_by.is_empty() or phase != "hub":
		return
	var prize: Dictionary = _spun_by[1]
	var big: bool = prize.kind == "clothes" or (prize.kind == "tokens" and prize.n >= 50)
	Sound.at("wheel_jackpot" if big else ("wheel_again" if prize.kind == "again" else "wheel_win"), WHEEL_AT, -3.0, 18.0)
	if ui.at_wheel():
		ui.wheel_stops(_spun_by[0], prize, model)
	elif _flat(player.global_position, WHEEL_AT) < 12.0:
		ui.say("%s a gagné : %s" % [_spun_by[0], Model.prize_name(prize)], 4.0)


# Changes the outfit of a hub girl. Those that were not prepared are read from the original file,
# which takes a moment the first time.
func _dress(key: String, label: String) -> void:
	var entry: Dictionary = catalog.get_entry(Model.GIRLS[key].hub)
	var old: Node3D = hub_girls[key]
	var ready := Cast.dressed(key, label) != ""
	if not ready and old.has_meta("original"):
		Outfits.apply(old, entry, label)
		ui.say("Tenue : %s" % label, 2.0)
		return
	var got := []
	if not ready:
		ui.say("Tenue : %s (chargement...)" % label, 20.0)
		_dressing[key] = label
		await _read_file(entry.glb, got)
		if _dressing.get(key) != label:  # another one was chosen since
			return
	_dressing.erase(key)
	if hub_girls.get(key) != old:  # the Salon was left in the meantime: done when back (_check_outfits)
		return
	var node: Node3D = Cast.make_girl(key, entry, label, got)
	if node == null:
		return
	spawner.add_child(node)
	node.global_transform = old.global_transform
	old.queue_free()
	_settle_girl(key, node)
	ui.say("Tenue : %s" % label, 2.0)


# Reads an original file on another thread, without stopping the picture.
func _read_file(path: String, into: Array) -> void:
	var job := WorkerThreadPool.add_task(GlbLoader.read.bind(path, into))
	_jobs.append(job)
	while not WorkerThreadPool.is_task_completed(job):
		await _tick
	WorkerThreadPool.wait_for_task_completion(job)
	_jobs.erase(job)


# --- moments (local only, private room = adult area) ---

func _start_moment(scene_id: String, room: String) -> void:
	ui.close()
	if phase != "hub" or not model.is_unlocked(scene_id) or not Model.ROOMS.has(room):
		return
	_end_moment()
	var trip := _trip
	ui.show_loading({"title": Model.ROOMS[room], "text": model.scene_name(scene_id), "tip": "", "least": 0.8})
	_dj.play("", "", 0.5)
	while trip == _trip and not ui.lift.is_shut():  # reading the room holds the picture for a moment
		await _tick
	await _tick
	await _tick
	if trip != _trip:
		return
	var entry: Dictionary = catalog.get_entry(room)
	moment = MapLoader.build(entry["glb"])
	if moment == null:
		ui.hide_loading()
		_dj.play("salon")
		return
	moment.name = "Moment"
	moment.position = ROOM_ORIGIN
	add_child(moment)
	map.visible = false
	await _step
	await _step
	if moment == null:
		return
	var start := MapLoader.spawn_point(moment)
	var room_grid: RefCounted = WalkGrid.build(get_world_3d().direct_space_state, start)
	var spot := start + Vector3(0, 0, -2.0)
	var best := INF
	for p: Vector3 in room_grid.points:  # the cell closest to 2.2 m from the start
		var d := absf(p.distance_to(start) - 2.2)
		if d < best:
			best = d
			spot = p
	var adult := SpawnerScript.new()  # adult area: the private room only
	adult.adult_area = true
	moment.add_child(adult)
	var facing := Basis.looking_at((start - spot) * Vector3(1, 0, 1), Vector3.UP, true)
	_moment_scene = adult.spawn(scene_id, Transform3D(facing, spot))
	_moment_back = player.global_transform
	_place_player(start)
	_set_light()
	ui.hide_loading()
	player.look_at(Vector3(spot.x, player.global_position.y, spot.z))
	player.head.rotation.x = -0.25
	_moment_anim = 0
	model.mark_seen(scene_id)
	_ask("seen", [scene_id])
	_dj.play("intime")


func _end_moment() -> void:
	if moment == null:
		return
	moment.queue_free()
	moment = null
	_moment_scene = null
	map.visible = true
	_set_light()
	_place_player(_moment_back.origin)
	player.global_basis = _moment_back.basis
	_dj.play("salon")


func _next_moment_anim(step: int) -> void:
	if _moment_scene == null:
		return
	var anims: Array = catalog.get_entry(_moment_scene.get_meta("catalog_id")).get("animations", [])
	if anims.is_empty():
		return
	_moment_anim = posmod(_moment_anim + step, anims.size())
	_play(_moment_scene, anims[_moment_anim])


# --- night ---

# Everyone goes down together: each peer loads the basement, the host then places everything in it.
@rpc("authority", "call_local", "reliable")
func _descend(index: int, hardness: int, lost: String) -> void:
	_answered = true
	Session.again = false
	_leave_place()
	phase = "night"
	floor_index = index
	difficulty = hardness
	_lost = lost
	_pending_layout = {}
	_pending_progress = {}
	if multiplayer.is_server():
		for id in peers:
			if id != multiplayer.get_unique_id():
				_away[id] = true
	var floor: Dictionary = Model.FLOORS[index]
	var worn := _worn_below(lost)
	var original := []
	if lost != "" and Cast.dressed(lost, worn) == "":
		_read_file(catalog.get_entry(Model.GIRLS[lost].hub).glb, original)
	var cast: Array = [Cast.dressed(lost, worn)]
	for i in mini(Model.hunters_on(index, hardness), Model.HUNTERS.size()):
		cast.append(Model.HUNTERS[i])
	var number: PackedStringArray = floor.name.split("  ", false, 1)
	var why := Tale.going_down(lost, model.is_rescued(lost), model.trust(lost))
	var card := {"title": number[1], "sign": number[0], "text": floor.text + ("\n" + why if why != "" else ""), "tone": "down", "picture": floor.get("mood", floor.level), "least": 2.2,
		"facts": "%s   ·   %d traqueurs   ·   à sauver : %s" % [Model.DIFFICULTIES[hardness].name, Model.hunters_on(index, hardness), Model.GIRLS[lost].name if lost != "" else "?"]}
	Sound.play("lift", -6.0)
	if not await _go_to(floor.level, card, cast):
		return
	var trip := _trip
	while not _jobs.is_empty():
		await _tick
		if trip != _trip:
			return
	_lost_file = original
	_decor_ready = true
	if multiplayer.is_server():
		_filled = true
		_enter_night.rpc(_make_layout())
	elif not _pending_layout.is_empty():
		_enter_night(_pending_layout)


# The host places everything on the walkable cells of the basement.
func _make_layout() -> Dictionary:
	var floor: Dictionary = Model.FLOORS[floor_index]
	var start: Vector3 = map.start
	var layout := {"start": start, "tokens": [], "batteries": [], "hunters": [], "girl": _lost, "girl_pos": start, "girl_yaw": 0.0}
	layout.doors = _doors_left_open()
	_set_doors(layout.doors)
	layout.girl_pos = _roomy_cell(_lost, start)
	layout.girl_yaw = _outlook(layout.girl_pos)
	var taken: Array = [start, layout.girl_pos]
	for i in floor.tokens:
		var p: Vector3 = grid.random_cell(_rng, taken, 3.0)
		taken.append(p)
		layout.tokens.append(p)
	for i in floor.batteries:
		var p: Vector3 = grid.random_cell(_rng, taken, 3.0)
		taken.append(p)
		layout.batteries.append(p)
	var number := Tale.next_page(model.state, floor_index)
	layout.page = [number, grid.random_cell(_rng, taken, 3.0)] if number >= 0 else []
	var open: PackedInt32Array = map.cells_in(map.parts()[0])  # not behind a door that only a player can open
	for i in Model.hunters_on(floor_index, difficulty):
		layout.hunters.append([Model.HUNTERS[i % Model.HUNTERS.size()], _cell_away(open, [start], SAFE_DISTANCE)])
	return layout


# Which doors the night begins with open: by chance, but never all of them nor none, where there are several.
func _doors_left_open() -> Array:
	var swing := range(map.doors.size()).filter(func(i: int) -> bool: return map.doors[i].node != null and map.doors[i].kind == "swing")
	var open := range(map.doors.size()).filter(func(i: int) -> bool: return map.doors[i].kind == "slide" or _rng.randf() < DOORS_LEFT_OPEN)
	if swing.size() > 1:
		var some: int = swing[_rng.randi() % swing.size()]
		var left := swing.filter(func(i: int) -> bool: return i in open).size()
		if left == swing.size():
			open.erase(some)
		elif left == 0:
			open.append(some)
	return open


func _set_doors(open: Array) -> void:
	for i in map.doors.size():
		map.set_door(i, i in open, true)


# One of these cells at random, at least `gap` metres from every point of `from` if there is one.
func _cell_away(cells: PackedInt32Array, from: Array = [], gap := 0.0) -> Vector3:
	for attempt in 64:
		var p: Vector3 = grid.points[cells[_rng.randi_range(0, cells.size() - 1)]]
		if from.all(func(a): return (a as Vector3).distance_to(p) >= gap):
			return p
	return grid.points[cells[_rng.randi_range(0, cells.size() - 1)]]


# Where the lost girl waits: far from the elevator, with room around her for her ears, her arms and her tail.
func _roomy_cell(key: String, start: Vector3) -> Vector3:
	var far: float = grid.reach_from(start) * 0.6
	var cells := PackedInt32Array(range(grid.size()))
	var tall := Cast.tall(key) + 0.05
	for room: Array in [[0.75, tall], [0.6, tall], [0.75, 1.9], [0.5, 1.9]]:
		for attempt in 80:
			var p := _cell_away(cells, [start], far)
			if map.fits(p, room[0], room[1]):
				return p
	return _cell_away(cells, [start], far)


# The way to face from a spot: towards the open, but not with a wall right behind.
func _outlook(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var free := func(yaw: float) -> float:
		var from := p + Vector3.UP * 0.9
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(sin(yaw), 0, cos(yaw)) * 6.0, WALLS))
		return 6.0 if hit.is_empty() else from.distance_to(hit.position)
	var best := 0.0
	var most := -INF
	for k in 16:
		var yaw := TAU * k / 16.0
		var score: float = free.call(yaw) + 6.0 * minf(free.call(yaw + PI), 1.3)
		if score > most:
			most = score
			best = yaw
	return best


func _layout() -> Dictionary:
	return {"start": elevator, "tokens": tokens.map(func(t): return t.pos), "batteries": batteries.map(func(b): return b.pos),
		"hunters": hunters.map(func(h): return [h.model, h.pos]), "girl": girl.get("key", ""),
		"page": [page.number, page.pos] if not page.is_empty() and not page.taken else [],
		"girl_pos": girl.get("pos", elevator), "girl_yaw": girl.get("yaw", 0.0), "doors": map.open_doors()}


func _night_progress() -> Dictionary:
	return {"tokens": tokens.map(func(t): return t.taken), "batteries": batteries.map(func(b): return b.taken),
		"downed": downed.keys(), "following": girl.get("following", 0), "found": found, "doors": map.open_doors()}


@rpc("authority", "call_local", "reliable")
func _enter_night(layout: Dictionary) -> void:
	if not _decor_ready:  # still loading: used at the end of _descend
		_pending_layout = layout
		return
	_pending_layout = {}
	var floor: Dictionary = Model.FLOORS[floor_index]
	elevator = layout.start
	_set_doors(layout.doors)
	_elevator_sign("ASCENSEUR\nE : remonter")
	for p: Vector3 in layout.tokens:
		tokens.append({"pos": p, "node": _pickup(p, "token"), "taken": false})
	for p: Vector3 in layout.batteries:
		batteries.append({"pos": p, "node": _pickup(p, "battery"), "taken": false})
	if not layout.get("page", []).is_empty():
		page = {"number": layout.page[0], "pos": layout.page[1], "node": _pickup(layout.page[1], "page"), "taken": false}
	for h: Array in layout.hunters:
		_add_hunter(h[0], h[1])
	if layout.girl != "":
		_add_girl(layout.girl, layout.girl_pos, layout.girl_yaw)
	_calm = Model.DIFFICULTIES[difficulty].calm
	_place_player(grid.nearest(elevator + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))))
	_face_the_room()
	_set_light()
	var actors: Array = hunters.map(func(h): return h.node)
	if not girl.is_empty():
		actors.append(girl.node)
	if not await _warm_up(actors):
		return
	_night_ready = true
	if not _pending_progress.is_empty():
		_catch_up(_pending_progress)
		_pending_progress = {}
	if not await _arrive():
		return
	_dj.play("escorte" if girl.get("following", 0) != 0 else _mood())
	_dj.air(_mood())
	ui.say("%s — retrouve %s et ramène-la à l'ascenseur." % [floor.name, Model.GIRLS[layout.girl].name if layout.girl != "" else "la fille"], 6.0)


# The music and the air of the floor.
func _mood() -> String:
	var floor: Dictionary = Model.FLOORS[floor_index]
	return floor.get("mood", floor.level)


func _add_hunter(id: String, at: Vector3) -> void:
	var node: Node3D = Cast.make(id)
	if node == null:
		return
	spawner.add_child(node)
	node.global_position = at
	node.add_child(Cast.halo(id))
	hunters.append({"model": id, "node": node, "pos": at, "yaw": 0.0, "anim": STANDS, "speed": 0.0, "stride": 0.0, "shown": STANDS,
		# Host only. stun, flee, wait: seconds left; lit: seconds the beam has been on it; hunt: seconds before it gives
		# up; seen: where the one it hunts was last; door: the shut one in its way (-1: none), bang: seconds it still insists.
		"stun": 0.0, "flee": 0.0, "wait": _rng.randf_range(0.0, 2.0), "lit": 0.0, "is_lit": false, "look": _rng.randf() * LOOK_EVERY,
		"path": [], "think": 0.0, "target": 0, "hunt": 0.0, "alert": 0.0, "seen": at, "door": -1, "bang": 0.0, "knock": 0.0,
		# tired: seconds during which it lets be those a shut door keeps from it; shut_in: seconds spent away from everyone.
		"tired": 0.0, "shut_in": 0.0})


# What the lost girl wears: what was chosen for her in the Salon, if she lives there already. The basements
# only show clothes.
func _worn_below(key: String) -> String:
	var chosen: String = model.state.girls.get(key, {}).get("outfit", "")
	return chosen if not chosen in Model.UNDRESSED else ""


func _add_girl(key: String, at: Vector3, yaw := 0.0) -> void:
	var node: Node3D = Cast.make_girl(key, catalog.get_entry(Model.GIRLS[key].hub), _worn_below(key), _lost_file)
	_lost_file = []
	if node == null:
		return
	Wardrobe.dye(node, model.state.girls.get(key, {}).get("colour", ""))
	spawner.add_child(node)
	node.global_position = at
	node.rotation.y = yaw
	girl = {"key": key, "node": node, "following": 0, "pos": at, "yaw": yaw, "path": [], "think": 0.0, "moving": false, "speed": 0.0,
		"opened": {}, "waits": false}  # opened: the doors she has to shut behind her -> the side she came from
	node.play("sad")
	var help := Label3D.new()
	help.name = "Help"
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	help.position.y = Cast.TOP[key]
	help.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	help.font_size = 36
	node.add_child(help)


@rpc("authority", "call_remote", "reliable")
func _catch_up(progress: Dictionary) -> void:
	_waiting.clear()  # all of it is in there
	if not _night_ready:  # the basement is still loading: applied at the end of _enter_night
		_pending_progress = progress
		return
	for i in progress.tokens.size():
		if progress.tokens[i]:
			_take(tokens, i)
	for i in progress.batteries.size():
		if progress.batteries[i]:
			_take(batteries, i)
	for i in map.doors.size():
		map.set_door(i, i in progress.doors, true)
	for id in progress.downed:
		downed[id] = true
	if not girl.is_empty():
		girl.following = progress.following
	found = progress.found


func _pickup(p: Vector3, kind: String) -> Node3D:
	var node := Pickups.make(kind)
	node.position = p + Vector3.UP * 0.8
	add_child(node)
	return node


func _take(list: Array, i: int) -> void:
	if i < list.size() and not list[i].taken:
		list[i].taken = true
		list[i].node.visible = false


# What happens to everyone at once. While the place is loading, kept for the arrival.
@rpc("authority", "call_local", "reliable")
func _event(kind: String, args: Array) -> void:
	if not _arrived:
		_waiting.append([kind, args])
		return
	var me := multiplayer.get_unique_id()
	match kind:
		"take":
			if args[0] < tokens.size() and not tokens[args[0]].taken:
				_take(tokens, args[0])
				found += 1
				Sound.play("pay", -6.0)
		"battery":
			_take(batteries, args[0])
			if args[1] == me:
				battery = minf(100.0, battery + BATTERY_PACK)
				ui.say("Pile : %d %%" % battery, 2.0)
		"page":
			if not page.is_empty():
				page.taken = true
				page.node.visible = false
			Sound.play("paper", -3.0)
			ui.show_page(Tale.page_title(args[0]) + ("" if args[1] == me else ", trouvée par %s" % peers.get(args[1], {}).get("name", "un pote")), Tale.PAGES[args[0]])
		"door":
			var door: Dictionary = map.doors[args[0]]
			if door.open != args[1]:
				map.set_door(args[0], args[1])
				Sound.at("shutter" if door.kind == "slide" else ("door_open" if args[1] else "door_close"), map.door_at(args[0]), -4.0)
		"knock":
			map.shake_door(args[0])
			Sound.at("knock", map.door_at(args[0]), 2.0, 30.0)
		"leave":
			if not downed.has(me) and _flat(player.global_position, map.door_at(args[0])) < HEARD_LEAVING:
				ui.say("%s a tenu : il s'en va." % ("Le rideau" if map.doors[args[0]].kind == "slide" else "La porte"), 3.0)
		"waits":
			if args[0] == me and not girl.is_empty():
				ui.say("%s attend derrière la porte : un traqueur est trop près." % Model.GIRLS[girl.key].name, 4.0)
		"vents":
			ui.say("%s est ressorti par les conduits." % Model.HUNTER_NAMES[args[0]], 4.0)
		"escort":  # by nobody any more (0) when whoever led her left the game
			if not girl.is_empty() and args[0] == 0:
				girl.following = 0
				_dj.play(_mood())
				ui.say("%s est de nouveau seule." % Model.GIRLS[girl.key].name, 3.0)
			elif not girl.is_empty():
				if girl.following == 0:
					Sound.play("found", -6.0)
				girl.following = args[0]
				_dj.play("escorte")
				ui.say("%s te suit. Direction l'ascenseur !" % Model.GIRLS[girl.key].name if args[0] == me
					else "%s suit %s." % [Model.GIRLS[girl.key].name, peers.get(args[0], {}).get("name", "un pote")], 3.0)
		"flash":
			if args[0] == me:
				create_tween().tween_property(self, "_burst", 1.0, 0.45).from(5.0)
			elif peers.get(args[0], {}).get("beam") != null:
				create_tween().tween_property(peers[args[0]].beam, "light_energy", LAMP_ENERGY, 0.45).from(LAMP_ENERGY * 5.0)
			Sound.at("flash", _peer_pos(args[0]) + Vector3.UP * 1.4, 0.0)
		"downed":
			downed[args[0]] = true
			if not girl.is_empty() and girl.following == args[0]:
				girl.following = 0
				_dj.play(_mood())
			if args[0] == me:
				player.flashlight.visible = false
				ui.veil.visible = true
				_lie_down(true)
				_free_player()
				_dj.calm_down(0.4)
				_dj.muffle(true)
				Sound.play("caught", -2.0)
				Pad.shake(1.0, 1.0, 0.7)
				ui.say("À terre ! Un pote peut te relever." if peers.size() > 1 else "À terre !", 5.0)
			else:
				ui.say("%s est à terre !" % peers.get(args[0], {}).get("name", "Un pote"), 4.0)
		"revive":
			downed.erase(args[0])
			_grace[args[0]] = GRACE
			if args[0] == me:
				ui.veil.visible = false
				_dj.muffle(false)
				_lie_down(false)
				_free_player()
				ui.say("%s t'a relevé !" % peers.get(args[1], {}).get("name", "Un pote"), 3.0)


# Someone caught sees the basement from the floor, until a friend helps them up.
func _lie_down(down: bool, now := false) -> void:
	var height: float = 0.35 if down else player.eye_height
	var roll := 0.55 if down else 0.0
	if _fall != null:  # the fall of someone caught must not go on in the Salon
		_fall.kill()
	if now:
		player.head.position.y = height
		player.camera.rotation.z = roll
		return
	_fall = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_fall.tween_property(player.head, "position:y", height, 0.4)
	_fall.tween_property(player.camera, "rotation:z", roll, 0.4)


func _finish_night(success: bool, fled: bool) -> void:
	if phase != "night":
		return
	var purse: int = model.state.tokens
	var text := model.end_night(floor_index, girl.get("key", "bonfie"), found, success, fled)
	phase = "leaving"  # not the hub yet: _roster would put the girls of the Salon in the basement
	if not success and not fled and peers.size() == 1 and _caught_by != "":
		text = "%s a eu le dernier mot. Les jetons de la nuit sont perdus." % Model.HUNTER_NAMES[_caught_by]
	if Session.from_town:
		Session.brought += maxi(0, model.state.tokens - purse)
	var home := "won" if success else ("fled" if fled else "lost")
	var scenes := Tale.due(model.state, home, girl.get("key", "") if success else "", floor_index)
	_broadcast_state()
	if Session.autotest:
		print("AUTOTEST night ended: ", text)
	var lost := not success and not fled
	_enter_hub.rpc([], home, text, _caught_by if lost else "", girl.get("key", "") if success else "", scenes)
	_caught_by = ""


func _check_wipe() -> void:
	if phase == "night" and not peers.is_empty() and peers.keys().all(func(id): return downed.has(id)):
		_finish_night(false, false)


# --- every frame ---

func _physics_process(delta: float) -> void:
	_step.emit()
	if _leaving or not _connected():
		return
	if Session.autotest:
		_autotest(delta)
	if _paused or not _arrived:
		return
	_local_player(delta)
	_keep_inside(delta)
	if multiplayer.is_server() and phase == "night":
		_simulate(delta)
	if multiplayer.is_server() and phase == "hub":
		_live(delta)


func _local_player(delta: float) -> void:
	var me := multiplayer.get_unique_id()
	var drain: float = Model.DIFFICULTIES[difficulty].drain if phase == "night" else 0.0
	_retreat_armed = maxf(0.0, _retreat_armed - delta)
	_unstuck_left = maxf(0.0, _unstuck_left - delta)
	_flash_left = maxf(0.0, _flash_left - delta)
	if player.flashlight.visible:
		battery = maxf(0.0, battery - BATTERY_DRAIN * drain * delta)
		if battery <= 0.0:
			player.flashlight.visible = false
			ui.say("Plus de pile !", 2.0)
	var moving := player.process_mode != Node.PROCESS_MODE_DISABLED and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1
	if phase == "night" and moving and Input.is_action_pressed("run") and not _exhausted:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * drain * delta)
		if stamina <= 0.0:
			_exhausted = true
			Sound.play("breath", -4.0)
	else:
		stamina = minf(100.0, stamina + STAMINA_REGEN * delta)
		if stamina > 30.0:
			_exhausted = false
	player.run_speed = player.walk_speed if _exhausted else _run_speed
	player.step_role = _underfoot(player.global_position, "step_concrete")
	if phase == "night" and not downed.has(me):
		var now := Time.get_ticks_msec() / 1000.0
		for list: Array in [tokens, batteries]:
			var kind := "take" if list == tokens else "battery"
			for i in list.size():
				var asked := "%s%d" % [kind, i]
				if not list[i].taken and now - _requested.get(asked, -INF) > PICKUP_RETRY and player.global_position.distance_to(list[i].pos) < PICKUP:
					_requested[asked] = now  # asked again later if the host did not grant it (lag)
					_ask(kind, [i])
		if not page.is_empty() and not page.taken and now - _requested.get("page", -INF) > PICKUP_RETRY and player.global_position.distance_to(page.pos) < PICKUP:
			_requested["page"] = now
			_ask("page", [])
	_send_left -= delta
	if _send_left <= 0.0 and _online() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_send_left = SEND_RATE
		_p.rpc(player.global_position, player.rotation.y, player.head.rotation.x, player.flashlight.visible)
	_update_hud()


# Nobody leaves the level: fallen under its floor (see player.respawn_y), or out of its walls for a
# second, the player is back where they last stood.
func _keep_inside(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0 or moment != null:
		return
	_check_left = 0.1
	var cell: Vector3 = grid.nearest(player.global_position)
	var off := cell.distance_to(player.global_position)
	if off < 1.2:
		player.spawn_point = cell + Vector3.UP * 0.05
		_outside = 0.0
	elif off > 4.0:
		_outside += 0.1
		if _outside > 1.0:
			_outside = 0.0
			player.global_position = player.spawn_point
			player.velocity = Vector3.ZERO
			ui.say("Rien à voir par là : retour à l'intérieur.", 2.5)


func _update_hud() -> void:
	ui.set_bars(phase == "night" and _night_ready and moment == null, stamina, _exhausted, battery)
	if moment != null:
		ui.status.text = Pad.help("moment") if Pad.active else "Moment intime" if Pad.touch else "Moment intime  |  clic / molette : animation suivante  |  E : revenir au Salon"
		ui.help.text = ""
	elif phase == "hub":
		var who := "" if peers.size() < 2 else "  |  Joueurs : " + ", ".join(peers.values().map(func(p): return p.name))
		ui.status.text = "Salon  |  Jetons : %d  |  Filles : %d/%d  |  Scènes : %d/%d%s" % [
			model.state.tokens, model.rescued_count(), Model.GIRLS.size(), model.unlocked_count(), model.all_scenes().size(), who]
		ui.help.text = Pad.help("hub") if Pad.active else "E : parler / porte / ascenseur   Tab : galerie   F : lampe   V : vue   Maj : courir   K : débloquer   G : signaler   Échap : menu"
	else:
		var floor: Dictionary = Model.FLOORS[floor_index]
		var g := "—"
		if not girl.is_empty():
			var her: String = Model.GIRLS[girl.key].name
			g = "%s %s" % [her, "est perdue" if girl.following == 0 else ("te suit" if girl.following == multiplayer.get_unique_id()
				else "suit %s" % peers.get(girl.following, {}).get("name", "un pote"))]
			var help: Label3D = girl.node.get_node("Help")
			var text: String = her if girl.following != 0 else "%s\n%s" % [her, Pad.prompt("E : « Suis-moi ! »")]
			if help.text != text:
				help.text = text
		ui.status.text = "%s (%s)  |  Jetons : %d/%d  |  %s" % [floor.name, Model.DIFFICULTIES[difficulty].name, found, tokens.size(), g]
		if not page.is_empty() and not page.taken:  # on a touch screen the buttons start there
			ui.status.text += ("\n" if Pad.touch else "  |  ") + "Une page du carnet traîne ici"
		var keys := "F : lampe (%s)   E : porte / fille / relever / ascenseur   Maj : courir   G : signaler   K : débloquer   Échap : menu"
		ui.help.text = (Pad.help("night") if Pad.active else keys) % (
			"à tenir braquée sur un traqueur" if Model.DIFFICULTIES[difficulty].aim else "éblouit les traqueurs")
	if touch != null and not Pad.active:
		ui.help.text = ""  # the buttons say it
	var sign: Label3D = get_node_or_null("ElevatorSign")
	if sign != null:
		sign.visible = not tale.on()
		if sign.text != Pad.prompt(_sign_text):
			sign.text = Pad.prompt(_sign_text)
	act = _interaction()
	if act.has("text"):
		ui.prompt.text = Pad.prompt(act.text)
	elif player.blocked_time > STUCK_HINT and moment == null and not ui.is_open():
		ui.prompt.text = "Coincé ? %s : te débloquer" % Pad.press("stuck", "K")
	else:
		ui.prompt.text = ""


# --- host simulation of the basement ---

var _world_left := 0.0


func _simulate(delta: float) -> void:
	if not _night_ready or grid.size() == 0:
		return
	_calm = maxf(0.0, _calm - delta)
	for id in _grace.keys():
		_grace[id] -= delta
		if _grace[id] <= 0.0:
			_grace.erase(id)
	var speed: float = Model.FLOORS[floor_index].speed * Model.DIFFICULTIES[difficulty].speed
	var space := get_world_3d().direct_space_state
	for h: Dictionary in hunters:
		_hunter(h, delta, speed, space)
		if phase != "night":  # everyone was caught: the night is over and cleared
			return
	_girl_step(delta)
	_world_left -= delta
	if _world_left <= 0.0:
		_world_left = 1.0 / 15.0
		var states := []
		for h: Dictionary in hunters:
			states.append([h.pos, h.yaw, h.anim])
		_w.rpc(states, [] if girl.is_empty() else [girl.pos, girl.yaw, girl.following])


# The players the hunters can go after: standing, and already in the basement.
func _alive_peers() -> Array:
	return peers.keys().filter(func(id): return not downed.has(id) and not _away.has(id))


func _sees(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return space.intersect_ray(q).is_empty()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# The hunters a press of the lamp dazzles: in front of the eye, in range, nothing in between. Those
# already dazzled are left alone.
func _in_flash(eye: Vector3, forward: Vector3) -> Array:
	var space := get_world_3d().direct_space_state
	return hunters.filter(func(h: Dictionary) -> bool:
		var at: Vector3 = h.pos + Vector3.UP * 1.2
		var to := at - eye
		return h.stun <= 0.0 and h.anim != DAZZLED and to.length() < LIGHT_RANGE and forward.angle_to(to) < FLASH_ANGLE \
			and _sees(space, eye, at))


# Each press of the lamp dazzles at once every hunter in view, without aiming at one and holding the
# beam on it (which still works, and is the only way in Hardcore). A press that dazzles someone never
# switches the lamp off.
func _lamp_pressed() -> void:
	Sound.play("lamp", -10.0)
	if phase != "night" or not _night_ready or battery <= 0.0 or _flash_left > 0.0 or downed.has(multiplayer.get_unique_id()) \
			or Model.DIFFICULTIES[difficulty].aim:
		return
	var eye: Vector3 = player.camera.global_position
	var forward: Vector3 = -player.camera.global_basis.z
	if _in_flash(eye, forward).is_empty():
		return
	_flash_left = FLASH_COOLDOWN
	battery = maxf(1.0, battery - FLASH_COST)
	player.flashlight.visible = true
	_ask("flash", [eye, forward])
	ui.say("Ébloui !", 1.0)


func _dazzle(h: Dictionary) -> void:
	h.stun = Model.DIFFICULTIES[difficulty].stun
	h.lit = 0.0
	h.path = []
	h.hunt = 0.0
	h.alert = 0.0
	h.door = -1


# One hunter, for `delta` seconds: dazzled, running away, stopped by a shut door, hunting someone it sees
# (or saw a moment ago), going to a noise, or on its round.
func _hunter(h: Dictionary, delta: float, chase_speed: float, space: PhysicsDirectSpaceState3D) -> void:
	if h.stun > 0.0:
		h.stun -= delta
		h.anim = DAZZLED
		if h.stun <= 0.0:
			h.flee = FLEE
			h.path = _track(h.pos, _far_cell(h.pos))
		return
	h.look -= delta
	if h.look <= 0.0:
		h.look = LOOK_EVERY
		h.is_lit = _is_lit(h, space)
		h.target = _spot(h, space) if _calm <= 0.0 and h.flee <= 0.0 else 0
		if h.target == 0 and h.hunt <= 0.0 and h.flee <= 0.0 and _calm <= 0.0:
			_listen(h)
		if _by_the_vents(h, space):
			return
	# The flashlight: a beam held on it for LIGHT_TO_STUN seconds dazzles it too.
	h.lit = h.lit + delta if h.is_lit else maxf(0.0, h.lit - delta)
	if h.lit >= LIGHT_TO_STUN:
		_dazzle(h)
		h.anim = DAZZLED
		return
	h.flee = maxf(0.0, h.flee - delta)
	h.alert = maxf(0.0, h.alert - delta)
	h.tired = maxf(0.0, h.tired - delta)
	if h.target != 0:
		h.hunt = MEMORY
		h.seen = _peer_pos(h.target)
	if _at_door(h, delta):
		return
	var speed := PATROL_SPEED
	h.think -= delta
	if h.hunt > 0.0:
		speed = chase_speed
		h.hunt -= delta
		if h.think <= 0.0:
			h.think = 0.35
			h.path = _track(h.pos, h.seen)
			if h.target != 0:
				h.path.append(h.seen)
		if h.target == 0 and h.path.is_empty():  # nobody left where it last saw someone
			h.hunt = 0.0
			h.wait = 1.6
	elif h.flee > 0.0:
		speed = chase_speed * 0.8
	elif h.wait > 0.0:
		h.wait -= delta
		h.anim = STANDS
		_catch(h, space)
		return
	elif h.path.is_empty():
		h.path = _track(h.pos, _next_round(h))
	elif h.alert > 0.0:
		speed = PATROL_SPEED * 1.7
	for other: Dictionary in hunters:  # they do not walk inside each other
		if is_same(other, h):
			break
		if other.stun <= 0.0 and _flat(other.pos, h.pos) < 1.0:
			speed *= 0.5
	var before := h.path.size() as int
	h.pos = _walk(h, speed * delta)
	h.anim = HUNTS if h.hunt > 0.0 else (WALKS if not h.path.is_empty() else STANDS)
	if h.path.is_empty() and before > 0 and h.hunt <= 0.0 and h.flee <= 0.0:
		h.wait = _rng.randf_range(0.8, 3.0)  # the end of its round: it looks around
	_catch(h, space)


func _is_lit(h: Dictionary, space: PhysicsDirectSpaceState3D) -> bool:
	var at: Vector3 = h.pos + Vector3.UP * 1.2
	for id in _alive_peers():
		var light: Array = _peer_light(id)
		if light[0]:
			var to: Vector3 = at - light[1]
			if to.length() < LIGHT_RANGE and (light[2] as Vector3).angle_to(to) < LIGHT_ANGLE and _sees(space, light[1], at):
				return true
	return false


# The nearest player it sees, or 0: less far when their lamp is off, and behind its back.
func _spot(h: Dictionary, space: PhysicsDirectSpaceState3D) -> int:
	var sight: float = SIGHT * Model.DIFFICULTIES[difficulty].sight
	var ahead := Vector3(sin(h.yaw), 0, cos(h.yaw))
	var target := 0
	var best := INF
	for id in _alive_peers():
		var p := _peer_pos(id)
		var to: Vector3 = p - h.pos
		var reach := sight * (1.0 if _peer_light(id)[0] else DARK_SIGHT)
		if h.hunt <= 0.0 and ahead.dot(to) < 0.0:
			reach *= BACK_SIGHT
		if to.length() < minf(best, reach) and _sees(space, h.pos + Vector3.UP * 1.5, p + Vector3.UP * 1.3) and not _lets_be(h, p):
			best = to.length()
			target = id
	return target


# After a door that held, those that a shut door still keeps from it do not interest it for a while.
func _lets_be(h: Dictionary, p: Vector3) -> bool:
	return h.tired > 0.0 and map.part_at(p) != map.part_at(h.pos)


# Someone running close by, even behind a wall: it goes and sees.
func _listen(h: Dictionary) -> void:
	var hear: float = Model.DIFFICULTIES[difficulty].hear
	for id in _alive_peers():
		var p := _peer_pos(id)
		if h.think <= 0.0 and _peer_speed(id) > RUN_NOISE and p.distance_to(h.pos) < hear and not _lets_be(h, p):
			h.think = 0.6
			h.alert = 4.0
			h.wait = 0.0
			h.path = _track(h.pos, p)


# Where its next round leads: anywhere no shut door keeps it from, or more or less often (the difficulty)
# near a player.
func _next_round(h: Dictionary) -> Vector3:
	var cells: PackedInt32Array = map.cells_in(map.part_at(h.pos))
	var alive := _alive_peers()
	if _calm <= 0.0 and not alive.is_empty() and _rng.randf() < Model.DIFFICULTIES[difficulty].prowl:
		var near := _peer_pos(alive.pick_random())
		for i in 30:
			var p := _cell_away(cells)
			if p.distance_to(near) < 18.0 and p.distance_to(near) > 6.0:
				return p
	return _cell_away(cells, [h.pos], 6.0)


# Of a few cells away from a spot that no shut door keeps from it, the one farthest from every player.
func _far_cell(from: Vector3) -> Vector3:
	var cells: PackedInt32Array = map.cells_in(map.part_at(from))
	var best := from
	var gap := -1.0
	for i in 10:
		var p := _cell_away(cells, [from], 10.0)
		var d := INF
		for id in _alive_peers():
			d = minf(d, p.distance_to(_peer_pos(id)))
		if d > gap:
			gap = d
			best = p
	return best


# True while a shut door stops it: none of them can open one. After someone, it bangs on it for a while, then
# gives up and goes away; on its round, it turns back.
func _at_door(h: Dictionary, delta: float) -> bool:
	if h.door < 0:
		h.door = _door_ahead(h)
		if h.door < 0:
			return false
		h.knock = 0.0
		if h.hunt > 0.0:
			h.bang = Model.DIFFICULTIES[difficulty].door
		elif h.alert > 0.0:
			h.bang = DOOR_LISTEN
		else:  # shut in front of it
			h.door = -1
			h.path = _track(h.pos, _far_cell(h.pos)) if h.flee > 0.0 else []
			return false
	var door: int = h.door
	if map.doors[door].open or (h.target != 0 and map.part_at(h.pos) == map.part_at(h.seen)):  # or there is another way
		h.door = -1
		h.think = 0.0
		return false
	h.anim = HUNTS if h.hunt > 0.0 else STANDS
	h.yaw = atan2(map.door_at(door).x - h.pos.x, map.door_at(door).z - h.pos.z)
	h.bang -= delta
	h.knock -= delta
	if h.knock <= 0.0 and h.bang > 0.3:
		h.knock = KNOCK
		_event.rpc("knock", [door])
	if h.bang <= 0.0:
		h.door = -1
		if h.hunt > 0.0 and not hunters.any(func(o): return o.door == door):
			_event.rpc("leave", [door])
		h.hunt = 0.0
		h.alert = 0.0
		h.target = 0
		h.tired = Model.DIFFICULTIES[difficulty].tired
		h.path = _track(h.pos, _far_cell(h.pos))
	return true


# One that shut doors keep away from everyone does not stay there for ever: after a while it gets out by the
# vents and comes back where nobody looks, far from the players, in the widest part of the level (theirs, if
# it is wide enough: never in a small room they shut themselves in). True when it just did.
func _by_the_vents(h: Dictionary, space: PhysicsDirectSpaceState3D) -> bool:
	var mine: int = map.part_at(h.pos)
	var alive := _alive_peers()
	var theirs := alive.map(func(id): return map.part_at(_peer_pos(id)))
	var parts: Array = map.parts()
	var goal: int = parts[0]
	for part: int in parts:
		if part in theirs and map.cells_in(part).size() * 4 > grid.size():
			goal = part
			break
	h.shut_in = 0.0 if mine == goal or mine in theirs else h.shut_in + LOOK_EVERY
	if h.shut_in < Model.DIFFICULTIES[difficulty].vents:
		return false
	var eyes := alive.map(func(id): return _peer_light(id)[1])
	if eyes.any(func(eye): return _sees(space, eye, h.pos + Vector3.UP * 1.2)):
		return false
	var cells: PackedInt32Array = map.cells_in(goal)
	for attempt in 24:
		var p := _cell_away(cells, eyes, SAFE_DISTANCE)
		if eyes.all(func(eye): return p.distance_to(eye) >= SAFE_DISTANCE and not _sees(space, eye, p + Vector3.UP * 1.2)):
			h.merge({"pos": p, "path": [], "door": -1, "shut_in": 0.0, "tired": 0.0, "hunt": 0.0, "alert": 0.0, "wait": 1.0}, true)
			_event.rpc("vents", [h.model])
			return true
	return false


# The closed door a walker {pos, path} is about to go through, or -1.
func _door_ahead(w: Dictionary) -> int:
	var from: Vector3 = w.pos
	var left := DOOR_AHEAD
	for next: Vector3 in w.path:
		var length := from.distance_to(next)
		var door: int = map.door_between(from, next if length <= left else from.lerp(next, left / length))
		if door >= 0:
			return door
		left -= length
		if left <= 0.0:
			break
		from = next
	return -1


# Whoever it touches is down.
func _catch(h: Dictionary, space: PhysicsDirectSpaceState3D) -> void:
	if h.flee > 0.0:
		return
	for id in _alive_peers():
		var p := _peer_pos(id)
		if not _grace.has(id) and _flat(p, h.pos) < CATCH and absf(p.y - h.pos.y) < 1.5 \
				and _sees(space, h.pos + Vector3.UP * 1.2, p + Vector3.UP * 0.9) and map.door_between(h.pos, p) < 0:
			_caught_by = h.model
			_event.rpc("downed", [id])
			_check_wipe()
			if phase != "night":
				return


# The way to a spot for the girl, who opens the doors.
func _route(from: Vector3, to: Vector3) -> Array:
	return _from_here(from, grid.path(from, to))


# The way of a hunter, who opens none: by the open doors or, if there is no such way, up to the shut one.
func _track(from: Vector3, to: Vector3) -> Array:
	var path: Array = map.way(from, to)
	return _from_here(from, map.way_to_door(from, to) if path.is_empty() else path)


# Without going back first to the middle of the cell the walker is on.
func _from_here(from: Vector3, path: Array) -> Array:
	if path.size() > 1 and from.distance_to(path[1]) < (path[0] as Vector3).distance_to(path[1]) + 0.05:
		path.remove_at(0)
	return path


# Moves a walker {pos, yaw, path} along its path; returns the new position.
func _walk(w: Dictionary, step: float) -> Vector3:
	var pos: Vector3 = w.pos
	while step > 0.0 and not w.path.is_empty():
		var next: Vector3 = w.path[0]
		var to := next - pos
		if to.length() <= step:
			pos = next
			step -= to.length()
			w.path.remove_at(0)
		else:
			pos += to.normalized() * step
			step = 0.0
		if Vector2(to.x, to.z).length() > 0.01:
			w.yaw = atan2(to.x, to.z)
	return pos


# The girl follows a few steps behind, at the pace of who leads her. She opens the doors in her way, unless a
# hunter is right there, and shuts them behind her.
func _girl_step(delta: float) -> void:
	if girl.is_empty():
		return
	_shut_behind_her()
	if girl.following == 0:
		return
	var target := _peer_pos(girl.following)
	var d: float = girl.pos.distance_to(target)
	girl.moving = d > (1.5 if girl.moving else 2.3)
	if not girl.moving:
		return
	girl.think -= delta
	if girl.think <= 0.0:
		girl.think = 0.4
		girl.path = _route(girl.pos, target)
	var door := _door_ahead(girl)
	if door >= 0:
		if hunters.any(func(h): return h.stun <= 0.0 and _flat(h.pos, map.door_at(door)) < TOO_CLOSE):
			if not girl.waits:
				girl.waits = true
				_event.rpc("waits", [girl.following])
			return
		girl.opened[door] = _side(door, girl.pos)
		_event.rpc("door", [door, true])
	girl.waits = false
	girl.pos = _walk(girl, clampf((d - 1.0) * 2.0, 1.2, GIRL_SPEED) * delta)


func _shut_behind_her() -> void:
	for door: int in girl.opened.keys():
		var gone := _flat(girl.pos, map.door_at(door))
		if not map.doors[door].open:
			girl.opened.erase(door)
		elif gone > 1.1 and (_side(door, girl.pos) != girl.opened[door] or gone > 3.0) and not _in_the_way(door):
			girl.opened.erase(door)
			_push_out(door, girl.pos)
			_event.rpc("door", [door, false])


# On which side of a door a spot is: 1 or -1.
func _side(door: int, p: Vector3) -> float:
	var box: AABB = map.doors[door].box
	var to := p - box.get_center()
	return 1.0 if (to.z if box.size.x > box.size.z else to.x) > 0.0 else -1.0


# A door that is shut pushes the hunters that stand in it back to the other side of whoever shuts it.
func _push_out(door: int, by: Vector3) -> void:
	for h: Dictionary in hunters:
		if not map.in_doorway(door, h.pos):
			continue
		var out: Vector3 = h.pos
		var near := 3.0
		for p: Vector3 in grid.points:
			var d := p.distance_to(h.pos)
			if d < near and _side(door, p) != _side(door, by) and not map.in_doorway(door, p):
				near = d
				out = p
		h.merge({"pos": out, "path": [], "think": 0.0, "door": -1}, true)


@rpc("authority", "call_remote", "unreliable_ordered")
func _w(states: Array, g: Array) -> void:
	if not _arrived:
		return
	for i in mini(states.size(), hunters.size()):
		var h: Dictionary = hunters[i]
		h.pos = states[i][0]
		h.yaw = states[i][1]
		h.anim = states[i][2]
	if not g.is_empty() and not girl.is_empty():
		girl.pos = g[0]
		girl.yaw = g[1]
		girl.following = g[2]
	_autotest_seen = true


# False while a client is still connecting, and once the host is gone.
func _connected() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


# --- what is on screen ---

func _process(delta: float) -> void:
	_tick.emit()
	if _leaving:
		return
	if Session.mode == "join" and not _answered:
		_connect_left -= delta
		if _connect_left <= 0.0:
			Session.again = false
			_quit_to_menu(_no_answer())
			return
		_retry_left -= delta
		if Session.again and _retry_left <= 0.0 and not _connected():
			_retry_left = 4.0
			_start_network()
	if not _connected() or not _arrived:
		return
	Quality.follow(delta, get_viewport(), player.flashlight)
	if moment != null:
		return
	if _then.is_valid() and not _watching.keys().any(func(id): return id != 1):
		_then.call()
	var eye: Vector3 = (tale.camera if tale.on() else player.camera).global_position
	map.look_from(eye)
	_flicker(delta)
	for h: Dictionary in hunters:
		_glide(h, delta)
		if h.anim == DAZZLED:
			h.node.play("stun")
		else:
			h.node.go(h.speed)
	for id in peers:
		var p: Dictionary = peers[id]
		if p.node:
			_glide(p, delta, PI)
			if downed.has(id):
				p.node.play("down")
			else:
				p.node.go(p.speed)
	if not girl.is_empty():
		_glide(girl, delta)
		girl.node.go(girl.speed, "idle" if girl.following != 0 else "sad")
		_call_for_help(delta)
		_place_words(girl.key, girl.node)
	for key: String in _busy:
		var does: Dictionary = tale.stage.get(key, _busy[key])  # in a scene, or as she likes
		_glide(does, delta)
		does.node.go(does.speed, does.role)
		_place_words(key, hub_girls[key])
	for words: Label3D in get_tree().get_nodes_in_group("far"):
		words.visible = not tale.on()
		words.scale = Vector3.ONE * _from_afar(eye.distance_to(words.global_position), 4.5)
	if phase == "hub":
		if not tale.on():
			_greet()
	elif not _paused:
		_feel_danger(delta)
	show_me(delta)
	_light_actors(delta)
	if player.flashlight.visible:
		_ease_lamp(delta)
	if Quality.on_phone():
		Torches.shine([player.flashlight] + peers.values().map(func(p): return p.beam), eye)


# The eye gets used to it: a wall or a door right in front of the lamp is not burnt white.
func _ease_lamp(delta: float) -> void:
	var eye: Vector3 = player.camera.global_position
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye - player.camera.global_basis.z * 3.0, WALLS))
	var far := 3.0 if hit.is_empty() else eye.distance_to(hit.position)
	_near = lerpf(_near, clampf(0.12 + far * 0.32, 0.25, 1.0), 1.0 - exp(-7.0 * delta))
	player.flashlight.light_energy = LAMP_ENERGY * _near * _burst


# Brings the model of someone {node, pos, yaw} smoothly to where they are (the positions change 60
# times a second at most, 15 to 20 over the network) and measures how fast it really goes.
func _glide(who: Dictionary, delta: float, turn := 0.0) -> void:
	var node: Node3D = who.node
	var from := node.global_position
	var far: bool = from.distance_to(who.pos) > 4.0  # taken elsewhere (elevator, K): no gliding
	node.global_position = who.pos if far else from.lerp(who.pos, 1.0 - exp(-SMOOTH * (2.0 if multiplayer.is_server() else 1.0) * delta))
	node.rotation.y = lerp_angle(node.rotation.y, who.yaw + turn, 1.0 - exp(-SMOOTH * delta))
	if turn == 0.0:  # the players send often enough for their speed to be measured there (_p)
		var now := 0.0 if far or delta <= 0.0 else _flat(node.global_position, from) / delta
		who.speed = lerpf(who.speed, now, 1.0 - exp(-10.0 * delta))


# The characters take the light around them; those in rooms that cannot be seen are not drawn.
func _light_actors(delta: float) -> void:
	_hide_left -= delta
	var look := _hide_left <= 0.0
	if look:
		_hide_left = 0.12
	var here: Array = hub_girls.values() + hunters.map(func(h): return h.node) + tale.doubles()
	if not girl.is_empty():
		here.append(girl.node)
	var lens: Camera3D = player.camera if player.camera.current and not tale.on() else null
	for node: Node3D in here:
		if look:
			node.visible = map.shows(node.global_position) and not tale.hides(node)
		if node.visible:
			node.make_way(lens, player.third_person)
			node.light(map, _light_level, delta)
	for id in peers:
		var node: Node3D = peers[id].node
		if node:
			if look:
				node.visible = peers[id].get("heard", 0.0) > 0.0 and not tale.hides(node)
			node.make_way(lens, player.third_person)
			node.light(map, _light_level, delta)


# The tired lamps: they fail now and then, and more often when a hunter comes.
func _flicker(delta: float) -> void:
	_flick_left -= delta
	if _flick_left > 0.0:
		return
	if _flicks <= 0:
		_flicks = _rng.randi_range(1, 4) * 2
		_flick_left = _rng.randf_range(1.5, 6.0) * lerpf(1.0, 0.25, _danger)
	else:
		_flicks -= 1
		_flick_left = _rng.randf_range(0.03, 0.13)
	var share := _rng.randf_range(0.85, 1.0) if _flicks % 2 == 0 else _rng.randf_range(0.05, 0.35)
	RenderingServer.global_shader_parameter_set("level_flicker", Vector3(1, 0.9, 0.75) * share)


# The sound of a step at p. `usual`: the one of whoever walks; heavy feet stay heavy on a carpet.
func _underfoot(p: Vector3, usual: String, light := true) -> String:
	if phase != "night":
		return usual
	var floor: Dictionary = Model.FLOORS[floor_index]
	if p.y < floor.get("water", -INF):
		return "step_water"
	return floor.get("step", usual) if light else usual


# What warns the local player of the hunters: their steps, a sting when one sees someone, the edges
# of the screen that redden and a heart that beats faster and faster.
func _feel_danger(delta: float) -> void:
	var ear: Vector3 = player.camera.global_position
	var danger := 0.0
	var chased := -1.0  # how close the nearest hunter on the hunt is, from 0 to 1
	_spotted_left -= delta
	for h: Dictionary in hunters:
		var d: float = h.node.global_position.distance_to(ear)
		if h.anim == HUNTS:
			danger = maxf(danger, 1.0 - d / 16.0)
			if d < CHASE:
				chased = maxf(chased, 1.0 - d / CHASE)
			if h.shown != HUNTS and d < 24.0 and _spotted_left <= 0.0:
				_spotted_left = 6.0
				Sound.at("spotted", h.node.global_position + Vector3.UP, 2.0, 40.0)
		elif h.anim != DAZZLED:
			danger = maxf(danger, (1.0 - d / 9.0) * 0.4)
		h.shown = h.anim
		h.stride += h.speed * delta
		if h.stride > 0.95:
			h.stride = 0.0
			if d < 20.0:
				Sound.at(_underfoot(h.node.global_position, "step_metal" if h.model == "endo" else "step_hunter", false), h.node.global_position, -2.0 if h.anim == HUNTS else -9.0)
	if downed.has(multiplayer.get_unique_id()):
		danger = 0.0
	elif chased >= 0.0:
		_dj.hunted(chased)
	_danger = lerpf(_danger, clampf(danger, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	ui.set_danger(_danger * 0.8)
	_heart_left -= delta
	if _danger > 0.12 and _heart_left <= 0.0:
		_heart_left = lerpf(1.25, 0.5, _danger)
		Sound.play("heart", lerpf(-16.0, -3.0, _danger))
		Pad.shake(0.0, 0.1 + 0.6 * _danger, 0.12)


# Hub girls turn to a player who comes close and say one of their lines (local, cosmetic).
func _greet() -> void:
	for key: String in hub_girls:
		var node: Node3D = hub_girls[key]
		var gap := _flat(player.global_position, node.global_position)
		if gap < SalonLife.NEAR and not node.has_meta("greeted"):
			node.set_meta("greeted", true)
			if not node.has_node("Bubble"):  # she is already saying something
				_bubble(node, Model.GIRLS[key].lines.pick_random(), 3.5)
		elif gap > SalonLife.FORGET and node.has_meta("greeted"):
			node.remove_meta("greeted")


# The lost girl calls out now and then when the local player is near (seen through walls).
func _call_for_help(delta: float) -> void:
	_call_left -= delta
	if phase != "night" or girl.following != 0 or _call_left > 0.0:
		return
	if player.global_position.distance_to(girl.pos) < CALL_DISTANCE:
		_call_left = 7.0
		_bubble(girl.node, ["Au secours !", "Il y a quelqu'un ?", "Par ici !", "J'ai peur..."].pick_random(), 2.5, true)


# What is written over a girl, her name or what she says instead: above her head but never out of the
# screen when she is near, and a little in front of her, for her hair not to cover it.
func _place_words(key: String, node: Node3D) -> void:
	var words: Label3D = node.get_node_or_null("Bubble")
	var name_tag: Label3D = node.get_node_or_null("Tag" if phase == "hub" else "Help")
	if words != null:
		words.visible = not tale.on()
	if tale.on():  # what is said is written at the bottom of the screen
		if name_tag != null:
			name_tag.visible = false
		return
	var eye: Vector3 = player.camera.global_position - node.global_position
	var away := eye * Vector3(1, 0, 1)
	var ahead := away.limit_length(0.3)
	var gap := (away - ahead).length()
	if name_tag != null:
		name_tag.visible = words == null and (phase == "hub" or gap < NAME_DISTANCE)
	var heard := words != null and phase == "night"  # the lost girl is heard through walls
	words = name_tag if words == null else words
	if words == null:
		return
	words.scale = Vector3.ONE * clampf(gap / 2.6, 0.45, 1.0)  # no bigger from up close
	if heard:
		words.scale *= _from_afar(gap, 2.6)
	words.no_depth_test = gap < 3.5 or heard  # over her ears
	var highest := eye.y + gap * 0.6 - 0.36 * words.scale.y
	words.global_position = node.global_position + ahead + Vector3(0, minf(Cast.tall(key) + 0.08, highest), 0)


# How much bigger the words that are seen through walls get beyond `near` metres. They still shrink, for the
# distance to show, but so slowly that they can be read at the other end of the floor.
func _from_afar(gap: float, near: float) -> float:
	return pow(maxf(gap / near, 1.0), 0.85)


func _bubble(node: Node3D, text: String, seconds: float, through_walls := false) -> void:
	var old := node.get_node_or_null("Bubble")
	if old:
		old.free()
	var bubble := Label3D.new()
	bubble.name = "Bubble"
	bubble.text = text
	bubble.position.y = 2.3
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.no_depth_test = through_walls
	bubble.font_size = 48
	bubble.pixel_size = 0.0026
	bubble.outline_size = 14
	bubble.width = 620.0
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bubble.modulate = Color(1, 0.85, 0.95)
	node.add_child(bubble)
	get_tree().create_timer(seconds).timeout.connect(bubble.queue_free)


# --- input ---

# Follows the device in use (the texts name its buttons). A controller picked up while a panel is
# open starts on the panel's first button: that press does nothing else, unless it closes the panel.
func _input(event: InputEvent) -> void:
	if not Pad.note(event) or ui == null or not ui.is_open() or get_viewport().gui_get_focus_owner() != null:
		return
	if event is InputEventJoypadButton and event.button_index in [Pad.BACK, Pad.MENU]:
		return
	if ui.focus_first():
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if tale.on():
		if tale.input(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton:
		if event.pressed and _pad_button(event.button_index):
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		if moment != null and event is InputEventMouseButton and event.pressed:
			if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_DOWN]:
				_next_moment_anim(1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_next_moment_anim(-1)
		return
	var key: int = event.physical_keycode
	if key == KEY_ESCAPE:
		_back()
		get_viewport().set_input_as_handled()
	elif key == KEY_K and not ui.is_open():
		_unstick()
		get_viewport().set_input_as_handled()
	elif key == KEY_G and not ui.is_open():
		_ping_ahead()
		get_viewport().set_input_as_handled()
	elif key in [KEY_ENTER, KEY_KP_ENTER] and not ui.is_open():
		_open_chat()
		get_viewport().set_input_as_handled()
	elif key == KEY_TAB and phase == "hub" and moment == null:
		_toggle_gallery()
		get_viewport().set_input_as_handled()
	elif key == KEY_E and not ui.is_open():
		_use()
		get_viewport().set_input_as_handled()


# A game controller button (the sticks, A, Y, R3 and LT belong to the player); true when used.
func _pad_button(button: int) -> bool:
	var open: bool = ui.is_open() or ui.chat_open()
	if button == Pad.MENU or (button == Pad.BACK and open):
		_back()
	elif button == Pad.USE and not open:
		_use()
	elif button == Pad.PING and not open:
		_ping_ahead()
	elif button == Pad.GALLERY and moment == null and phase == "hub" and not ui.chat_open():
		_toggle_gallery()
	elif button == Pad.STUCK and not open:
		_unstick()
	elif (button == Pad.NEXT or button == Pad.PREVIOUS) and moment != null and not open:
		_next_moment_anim(1 if button == Pad.NEXT else -1)
	else:
		return false
	return true


# What E does here and now ({kind, text, ...}, or {} when nothing): shown on screen, done by _use.
func _interaction() -> Dictionary:
	var me := multiplayer.get_unique_id()
	if moment != null:
		return {"kind": "leave_moment", "text": "E : revenir au Salon"}
	if downed.has(me) or ui.is_open() or not _arrived or tale.on():
		return {}
	var at := player.global_position
	if phase == "hub":
		var key := _girl_in_front()
		if key != "":
			return {"kind": "girl", "key": key, "text": "E : parler à %s" % Model.GIRLS[key].name}
		var in_front := _door_in_front()
		if not in_front.is_empty():
			return in_front
		if _flat(at, WHEEL_AT) < 3.0 and -player.global_basis.z.dot(at.direction_to(Vector3(WHEEL_AT.x, at.y, WHEEL_AT.z))) > 0.45:
			return {"kind": "wheel", "text": "E : roulette (%d jetons le tour)" % Model.SPIN_COST}
		if at.distance_to(elevator) < REACH + 1.0:
			return {"kind": "floors", "text": "E : ascenseur (descendre dans les sous-sols)"}
		if _flat(at, STAIRS) < REACH:
			return {"kind": "stairs", "text": "E : monter en ville (mode histoire)" if model.finished() else "E : l'escalier"}
		return {}
	for id in downed:
		if id != me and at.distance_to(_peer_pos(id)) < REACH:
			return {"kind": "revive", "id": id, "text": "E : relever %s" % peers.get(id, {}).get("name", "ton pote")}
	if not girl.is_empty() and girl.following != me and at.distance_to(girl.node.global_position) < REACH:
		return {"kind": "escort", "text": "E : « Suis-moi ! »  (%s)" % Model.GIRLS[girl.key].name}
	var door := _door_in_front()
	if not door.is_empty():
		return door
	if at.distance_to(elevator) < REACH + 1.0:
		var home: bool = not girl.is_empty() and girl.following != 0 and girl.pos.distance_to(elevator) < 4.0
		if home:
			return {"kind": "elevator", "home": true, "text": "E : remonter au Salon avec %s" % Model.GIRLS[girl.key].name}
		return {"kind": "elevator", "home": false, "text": "E : remonter sans elle (les jetons sont gardés)"}
	return {}


# The door the player faces, within reach: what E does to it.
func _door_in_front() -> Dictionary:
	var i: int = map.door_near(player.global_position, -player.global_basis.z)
	if i < 0:
		return {}
	var door: Dictionary = map.doors[i]
	if door.node == null:
		return {"kind": "shut", "door": i, "text": "Porte condamnée"}
	var what := "le rideau" if door.kind == "slide" else "la porte"
	return {"kind": "door", "door": i, "open": not door.open, "text": "E : %s %s" % ["fermer" if door.open else "ouvrir", what]}


# Whether a player or the girl stands where a door would shut (a hunter is pushed back).
func _in_the_way(door: int) -> bool:
	var spots: Array = peers.keys().filter(func(id): return not _away.has(id)).map(_peer_pos)
	if not girl.is_empty():
		spots.append(girl.pos)
	return spots.any(func(p): return map.in_doorway(door, p))


func _use() -> void:
	var act := _interaction()
	match act.get("kind", ""):
		"door":
			_ask("door", [act.door, act.open])
		"shut":
			map.shake_door(act.door)
			Sound.at("door_locked", map.door_at(act.door))
		"leave_moment":
			_end_moment()
		"girl":
			_ask("talk", [act.key])
			ui.open_girl(act.key, model, Model.GIRLS[act.key].lines.pick_random())
			player.process_mode = Node.PROCESS_MODE_DISABLED
		"wheel":
			ui.open_wheel(model, _salon.wheel.turning)
			_salon.wheel.view.make_current()
			player.process_mode = Node.PROCESS_MODE_DISABLED
		"floors":
			ui.open_floors(model, multiplayer.is_server())
			player.process_mode = Node.PROCESS_MODE_DISABLED
		"stairs":
			if not model.finished():
				ui.say("Des cordons, des marches, une porte tout en haut. Personne ne montera tant qu'il manque quelqu'un : %d sur %d." % [model.rescued_count(), Model.GIRLS.size()], 5.0)
			elif multiplayer.is_server():
				_ask_town()
			else:
				ui.say("C'est l'hôte qui ouvre la porte de la ville. Fais-lui signe (%s)." % Pad.press("ping", "G"), 4.0)
		"revive":
			_ask("revive", [act.id])
		"escort":
			_ask("escort", [])
		"elevator":
			if act.home or _retreat_armed > 0.0:
				_ask("elevator", [])
			else:
				_retreat_armed = 3.0
				ui.say("Remonter sans elle ? Les jetons sont gardés. Appuie encore pour confirmer.", 3.0)


# The hub girl the player talks to: the one aimed at, or else the nearest one in front within reach
# (third person puts the camera behind the player, so aiming alone is not enough).
func _girl_in_front() -> String:
	var aimed := _aimed()
	if aimed != null and aimed.has_meta("girl"):
		return aimed.get_meta("girl")
	var forward := -player.global_basis.z
	var best := ""
	var best_d := REACH + 0.5
	for key: String in hub_girls:
		var to: Vector3 = (hub_girls[key].global_position - player.global_position) * Vector3(1, 0, 1)
		if to.length() < best_d and (to.length() < 0.9 or forward.dot(to.normalized()) > 0.5):
			best_d = to.length()
			best = key
	return best


# The character the camera looks at (layer CHAR_LAYER), within reach of the player.
func _aimed() -> Node:
	var from: Vector3 = player.camera.global_position
	var length: float = 4.0 + (player.THIRD_PERSON_DISTANCE if player.third_person else 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from - player.camera.global_basis.z * length, CHAR_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit.position as Vector3).distance_to(player.global_position + Vector3.UP) > REACH + 1.5:
		return null
	var node: Node = hit.collider
	while node != null and not node.has_meta("girl") and node != self:
		node = node.get_parent()
	return node if node != self else null


# K (or the menu): back onto the nearest walkable spot when wedged in the decor; in a private
# room, back at its entrance.
func _unstick() -> void:
	if not _arrived or downed.has(multiplayer.get_unique_id()):
		return
	if _unstuck_left > 0.0:
		ui.say("Encore %d s avant de pouvoir te débloquer." % ceili(_unstuck_left), 2.0)
		return
	var to: Vector3 = player.spawn_point if moment != null else grid.nearest(player.global_position)
	player.global_position = to + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO
	player.blocked_time = 0.0
	_unstuck_left = UNSTUCK_COOLDOWN
	ui.say("Débloqué.", 1.5)


# Échap, or the back button of an Android phone: closes what is open, else opens the menu.
func _back() -> void:
	if tale.on():
		tale.skip()
	elif ui.chat_open():
		ui.close_chat()
		_free_player()
	elif ui.is_open():
		ui.close()
	else:
		_open_pause()


func _notification(what: int) -> void:
	if ui == null or _leaving:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and _arrived and not ui.is_open() and not tale.on():  # a call, another app
		_open_pause()


func _toggle_gallery() -> void:
	if phase != "hub" or moment != null or not _arrived:
		return
	if ui.is_open():
		ui.close()
	else:
		ui.open_gallery(model)
		player.process_mode = Node.PROCESS_MODE_DISABLED


# G: marks the spot the camera looks at for every player.
func _ping_ahead() -> void:
	if not _arrived or ui.is_open():
		return
	var from: Vector3 = player.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - player.camera.global_basis.z * 40.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_ask("ping", [hit.position])


func _open_chat() -> void:
	if ui.is_open() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	ui.open_chat()
	player.process_mode = Node.PROCESS_MODE_DISABLED


# Phones and tablets: the interface is laid out on 1280x720 units scaled to the screen, so that
# text and buttons stay big enough for fingers whatever the resolution. PC windows are unchanged.
static func _fit_screen(window: Window) -> void:
	if TouchControls.wanted():
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		window.content_scale_size = Vector2i(1280, 720)


func _open_pause() -> void:
	var solo := multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	var more := []
	if phase == "hub" and moment == null and _arrived:
		more.append(["Carnet et souvenirs (%d pages sur %d)" % [model.state.pages.size(), Tale.PAGES.size()], ui.open_notebook.bind(model)])
		if model.finished() and multiplayer.is_server():
			more.append(["Retourner en ville" if Session.from_town else "Monter en ville (mode histoire)", _ask_town])
	ui.open_pause(_network_info(), solo, _join_address(), more)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_paused = solo


# Who is connected and, for the host, the addresses friends can join.
func _network_info() -> String:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return "Partie solo."
	var names := ", ".join(peers.values().map(func(p): return p.name))
	if not multiplayer.is_server():
		var ping := ""
		var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if enet != null and enet.get_peer(1) != null:
			ping = "  (ping %d ms)" % enet.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
		return "Connecté à %s:%d%s.\nJoueurs : %s" % [Session.address, Session.port, ping, names]
	var lines := ["Tu héberges la partie (port UDP %d). Joueurs : %s" % [Session.port, names]]
	if public_address != "":
		lines.append("Par Internet, tes amis rejoignent : %s:%d" % [public_address, Session.port])
	var lan := _lan_addresses()
	if not lan.is_empty():
		lines.append("Sur le même réseau (ou VPN de jeu) : %s" % ", ".join(lan))
	return "\n".join(lines)


func _lan_addresses() -> Array:
	return Array(IP.get_local_addresses()).filter(func(a: String):
		return a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."))


# What the host copies with the menu's button: the address friends type in "Rejoindre".
func _join_address() -> String:
	if not multiplayer.is_server() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return ""
	var lan := _lan_addresses()
	var host: String = public_address if public_address != "" else (lan[0] if not lan.is_empty() else "")
	return "" if host == "" else "%s:%d" % [host, Session.port]


# --- helpers ---

func _place_player(at: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.02
	player.velocity = Vector3.ZERO
	player.spawn_point = at
	player.respawn_y = (at.y - 30.0) if moment != null else (map.bottom() - 2.5)
	player.fly_enabled = false


# Coming out of the elevator: turned towards the widest view, not nose to its back wall.
func _face_the_room() -> void:
	var space := get_world_3d().direct_space_state
	var eye := player.global_position + Vector3.UP * 1.5
	var free := []
	for k in 24:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 24.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + way * 30.0, WALLS))
		free.append(30.0 if hit.is_empty() else eye.distance_to(hit.position))
	var best := 0
	for k in 24:  # with its neighbours: a slit between two walls is no view
		if free[k] + free[k - 1] + free[(k + 1) % 24] > free[best] + free[best - 1] + free[(best + 1) % 24]:
			best = k
	player.rotation.y = TAU * best / 24.0
	player.head.rotation.x = 0.0


# The elevator: a lit platform on the floor, and its sign.
func _elevator_sign(text: String) -> void:
	for old_name in ["ElevatorSign", "Platform"]:
		var old := get_node_or_null(old_name)
		if old:
			old.free()
	var sign := Label3D.new()
	sign.name = "ElevatorSign"
	_sign_text = text
	sign.text = Pad.prompt(text)
	sign.position = elevator + Vector3.UP * 2.4
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 64
	sign.outline_size = 16
	sign.pixel_size = 0.004
	sign.modulate = Color(1, 0.9, 0.5)
	sign.visibility_range_begin = 2.2  # not over the whole screen when standing on it
	add_child(sign)
	var platform := Node3D.new()
	platform.name = "Platform"
	platform.position = elevator
	add_child(platform)
	var plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.05
	disc.height = 0.04
	disc.rings = 1
	plate.mesh = disc
	var metal := StandardMaterial3D.new()
	metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	metal.albedo_color = Color(0.09, 0.08, 0.075)
	plate.material_override = metal
	platform.add_child(plate)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 6
	ring.mesh = torus
	ring.position.y = 0.03
	ring.scale.y = 0.4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1, 0.78, 0.25)
	ring.material_override = glow
	platform.add_child(ring)


func _play(node: Node3D, anim: String) -> void:
	var players := node.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var ap: AnimationPlayer = players[0]
	if ap.has_animation(anim) and ap.current_animation != anim:
		ap.play(anim, 0.25)


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	world_env.environment = make_environment()
	add_child(world_env)


# What the prepared decors are made to be seen with (the title screen shows one too).
static func make_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.004, 0.006)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.tonemap_white = 2.5  # a wall right under a lamp, lit by the torch as well, keeps its colours
	env.fog_enabled = true  # everywhere, even with none of it: turning it on needs other programs
	env.fog_density = 0.0
	return env


# The light of the place: the decors carry the light of their own lamps, dimmed here in the deepest
# basements; the private rooms have an even one.
func _set_light() -> void:
	var env := world_env.environment
	var floor: Dictionary = Model.FLOORS[floor_index] if phase == "night" else {}
	var fog: Color = floor.get("fog", Color(0, 0, 0, 0))
	_light_level = floor.get("light", 1.0)
	RenderingServer.global_shader_parameter_set("level_light", _light_level)
	env.background_color = Color(0.12, 0.1, 0.14) if moment != null else Color(0.004, 0.004, 0.006)
	env.ambient_light_color = Color(1, 0.95, 0.9)
	env.ambient_light_energy = 0.6 if moment != null else 0.35
	env.fog_light_color = Color(fog, 1.0)
	env.fog_density = fog.a if moment == null else 0.0


# --- network self-test (--nuit-autotest): the host starts a night as soon as someone joins;
# the client checks it got the night, the host's puppet and the hunters' stream, then both quit.

func _autotest(delta: float) -> void:
	_autotest_left -= delta
	if _autotest_left <= 0.0:
		print("AUTOTEST FAIL: timeout (phase %s, arrived %s, peers %d)" % [phase, _arrived, peers.size()])
		get_tree().quit(1)
	if not _arrived:
		return
	if multiplayer.is_server():
		if phase == "hub" and peers.size() > 1:
			_ask("start", [0])
	elif not _leaving and phase == "night" and _autotest_seen and peers.has(1) and peers[1].node != null and hunters.size() > 0 and tokens.size() > 0:
		if _autotest_door < 0:  # then a door, opened for everyone by the host at the client's request
			for i in map.doors.size():
				if map.doors[i].node != null and not map.doors[i].open:
					_autotest_door = i
			player.global_position = grid.nearest(map.door_at(_autotest_door))
			return
		if not map.doors[_autotest_door].open:
			if Engine.get_physics_frames() % 20 == 0:
				_ask("door", [_autotest_door, true])
			return
		print("AUTOTEST OK: client in %s, %d hunters, %d tokens, girl %s, sees %s, opened a door" % [
			Model.FLOORS[floor_index].name, hunters.size(), tokens.size(), girl.get("key", "?"), peers[1].name])
		_leaving = true
		_bye.rpc_id(1)
		multiplayer.server_disconnected.connect(func(): get_tree().quit(0))
		await get_tree().create_timer(0.5).timeout
		get_tree().quit(0)


@rpc("any_peer", "reliable")
func _bye() -> void:
	if Session.autotest:
		print("AUTOTEST OK: host done")
		get_tree().quit(0)
