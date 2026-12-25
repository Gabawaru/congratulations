extends Node3D
# The story mode: the town of Baie-Néon, alone or up to four, opened by finishing the arcade mode. This node holds
# everything together: the network (as nuit.gd does it: the host decides, saves and tells), the places, the players, the
# cars one drives, the clock and the scenes. What there is to do is elsewhere: quest.gd (missions and contracts),
# doings.gd (what E does), heat.gd and units.gd (the Brigade and the rest), jobs.gd, games.gd, events.gd.

const Session := preload("res://scripts/nuit/session.gd")
const Cast := preload("res://scripts/nuit/cast.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const Torches := preload("res://scripts/nuit/torches.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const Music := preload("res://scripts/nuit/music.gd")
const Sound := preload("res://scripts/sound.gd")
const Model := preload("res://scripts/histoire/story_model.gd")
const Ui := preload("res://scripts/histoire/story_ui.gd")
const Touch := preload("res://scripts/histoire/story_touch.gd")
const Town := preload("res://scripts/histoire/town.gd")
const Heaven := preload("res://scripts/histoire/sky.gd")
const Roads := preload("res://scripts/histoire/roads.gd")
const Places := preload("res://scripts/histoire/places.gd")
const Car := preload("res://scripts/histoire/car.gd")
const SHOWN := [["cabriolet", "#f2b705", "#20e0ff"], ["berline", "#1f5fd0", ""], ["break", "#c8202c", ""], ["cabriolet", "#7a2fd0", "#ff40c0"]]  # at Auto Néon: kind, paint, neon
const Traffic := preload("res://scripts/histoire/traffic.gd")
const People := preload("res://scripts/histoire/people.gd")
const Friends := preload("res://scripts/histoire/friends.gd")
const Units := preload("res://scripts/histoire/units.gd")
const Heat := preload("res://scripts/histoire/heat.gd")
const Cutscene := preload("res://scripts/histoire/cutscene.gd")
const Scenes := preload("res://scripts/histoire/scenes.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Quest := preload("res://scripts/histoire/quest.gd")
const Doings := preload("res://scripts/histoire/doings.gd")
const Jobs := preload("res://scripts/histoire/jobs.gd")
const Arms := preload("res://scripts/histoire/arms.gd")
const Crime := preload("res://scripts/histoire/crime.gd")
const Events := preload("res://scripts/histoire/events.gd")
const Noel := preload("res://scripts/histoire/noel.gd")
const Fair := preload("res://scripts/histoire/fair.gd")
const Club := preload("res://scripts/histoire/club.gd")
const Wear := preload("res://scripts/histoire/wear.gd")
const Goods := preload("res://scripts/histoire/goods.gd")
const Voices := preload("res://scripts/histoire/voices.gd")

const SEND := 0.05
const WORLD := 0.14
const FEET := 1 | 8 | 16 | 32 | 64  # what stops a player
const SOLID := 1 | 8 | 32
const POSES := ["", "dance", "wave", "clap", "sit", "phone", "carry", "aim", "hands_up", "talk", "down", "sad", "drive"]
const FULL := 100.0
const CROUCHED := 0.9
const BORROWED := 400  # car ids from here on: taken in the street, or lent by a mission
const PARKED := 100
const OWNED := 200

signal _tick
signal _step
signal scene_over(id: String, faults: int)

@onready var player: CharacterBody3D = $Player

var model := Model.new()
var ui: CanvasLayer
var touch: CanvasLayer
var town: Node3D
var sky: Node3D
var salon: Node3D  # the Underground, once someone went down
var traffic: Node3D
var people: Node3D
var friends: Node3D
var units: Node3D
var heat := Heat.new()
var cutscene: Node3D
var quest := Quest.new()
var doings := Doings.new()
var jobs: Node3D
var crime: Node3D
var arms: Node3D
var events := Events.new()
var club := Club.new()
var noel: Node3D
var fair: Node3D
var env: WorldEnvironment

var peers := {}  # id -> see _peer()
var cars := {}  # id -> Car, besides the traffic's and the units'
var land := "ville"  # where this player is
var ready_to_play := false
var just_arrived := true
var act := {}  # what E does here and now
var energy := FULL
var battery := 100.0
var stamina := FULL
var crouched := false
var seat := -1  # in a car
var ride: Car
var pose := ""  # a move this player keeps doing
var downed := {}  # peer -> true
var weather := {"rain": 0.0, "snow": 0.0, "wet": 0.0, "dark": 0.0}
var public_address := ""
var show_winter := false

var _shown: Array[Car] = []  # the cars for sale
var _dj: Node
var _cam := Camera3D.new()  # behind the car
var _cam_yaw := 0.0
var _cam_pitch := 0.12
var _cam_free := 0.0  # seconds since the player last turned it
var _send_left := 0.0
var _world_left := 0.0
var _dirty := false
var _sync_left := 0.0
var _save_left := 5.0
var _next_car := BORROWED
var _leaving := false
var _id := 1  # this player, on the network
var _answered := false
var _connect_left := 15.0
var _retry_left := 4.0
var _act_left := 0.0
var _hats_left := 0.0
var _hud_left := 0.0
var _second := 0.0
var _hurt_left := 0.0
var _out_of_breath := false
var _me: Node3D
var _me_look := ""
var _scene_for := 0
var _opening := false  # a scene is about to begin: its place is being loaded
var _kept_line := -1  # told in the meantime
var _upnp: UPNP
var _upnp_thread: Thread
var _airborne := 0.0
var _flying_from := Vector3.ZERO
var _driven := 0.0
var _walked := 0.0
var _last_at := Vector3.ZERO
var _stuck_car := 0.0
var _radio := 0
var _music := ""
var _waiting: Array = []  # what the host told before everything was in place
var _shake := 0.0
var _insides := {}  # "bureau", "c1"...: the ways between its named places (AStar3D)
var _hums := 0.0
var autoplay := false  # the tests play by themselves: no waiting


func _ready() -> void:
	_dj = Music.dj()
	Session.from_args()
	Pad.setup_menus()
	Quality.read()
	get_tree().set_auto_accept_quit(true)
	player.collision_layer = 2
	player.collision_mask = FEET
	player.camera_mask = FEET & ~Town.LIDS
	player.run_speed = 6.4
	player.walk_speed = 3.6
	player.jump_speed = 4.6
	var lamp: SpotLight3D = player.flashlight
	lamp.position = Vector3(0.15, -0.15, 0.25)
	lamp.light_color = Color(1, 0.95, 0.85)
	lamp.light_energy = 3.5
	lamp.spot_range = 22.0
	lamp.spot_angle = 40.0
	lamp.spot_angle_attenuation = 2.0
	lamp.spot_attenuation = 0.8
	if Quality.on_phone():
		Torches.take(lamp)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Pad.touch = Touch.wanted()
	if Pad.touch:
		var window := get_tree().root
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		window.content_scale_size = Vector2i(1280, 720)
	ui = Ui.new()
	ui.story = self
	add_child(ui)
	if Pad.touch:
		touch = Touch.new()
		touch.game = self
		touch.player = player
		add_child(touch)
	ui.options_changed.connect(_apply_options)
	ui.options_opened.connect(func(): player.process_mode = Node.PROCESS_MODE_DISABLED)
	ui.closed.connect(func():
		free_player()
		ask("closed", []))
	ui.chat_sent.connect(func(text: String):
		free_player()
		if text.strip_edges() != "":
			ask("chat", [text]))
	ui.unstuck_requested.connect(func(): ui.close(); unstick())
	ui.menu_requested.connect(func(): quit_to_menu(""))
	ui.quit_requested.connect(func():
		save()
		get_tree().quit())
	env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.02, 0.04)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 0.95, 0.9)
	env.environment.ambient_light_energy = 0.4
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.tonemap_exposure = 1.15
	env.environment.tonemap_white = 2.5
	env.environment.fog_enabled = true
	env.environment.fog_density = 0.0
	add_child(env)
	_apply_options()
	_cam.far = 1500.0
	_cam.fov = 68.0
	add_child(_cam)
	for part: Object in [heat, quest, doings, events, club]:
		part.setup(self)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.server_disconnected.connect(func():
		if not Session.again:  # else it was the game everyone has just left, closing
			quit_to_menu("L'hôte a quitté la partie."))
	multiplayer.connected_to_server.connect(func():
		_id = multiplayer.get_unique_id()
		_hello.rpc_id(1, Session.player_name, Session.VERSION))
	multiplayer.connection_failed.connect(func():
		if not Session.again:
			quit_to_menu(_no_answer()))
	Session.say_mode(self, true, _other_mode)
	if Session.again and not is_host():  # everyone has just come up from the arcade: the host is on its way
		_connect_left = 40.0
		_retry_left = Session.KNOCK_AFTER
	elif not _start_network():
		return
	if is_host():
		Session.again = false
		var error := model.load_file(path_of_save())
		if error != "":
			ui.say(error, 10.0)
		peers[1] = _peer(Session.player_name)
		model.player(Session.player_name)
		_build()
	else:
		ui.say("Connexion à %s:%d..." % [Session.address, Session.port], _connect_left)


static func path_of_save() -> String:
	return Session.save_path.get_base_dir().path_join(Model.SHARED)


func is_host() -> bool:  # also once the network is gone, on the way back to the menu
	return Session.mode != "join"


func alone() -> bool:
	return multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func me() -> int:
	return _id


func my_name() -> String:
	return peers.get(me(), {}).get("name", Session.player_name)


func name_of(id: int) -> String:
	return peers.get(id, {}).get("name", "?")


# --- building the place ---

func _peer(peer_name: String) -> Dictionary:
	return {"name": peer_name, "pos": Vector3.INF, "yaw": 0.0, "pitch": 0.0, "light": false, "low": false, "aim": false, "arm": "", "pose": "", "speed": 0.0, "node": null, "label": null, "beam": null, "heard": 0.0, "look": "", "car": 0, "ready": false}


func _build() -> void:
	ui.show_loading({"title": "Baie-Néon", "floor": "♥", "picture": "ville" if Session.by_lift else ["ville", "ville2", "ville3"].pick_random(), "text": quest.recap(), "tip": "Astuce : " + ui.tip()})
	var from := Cast.platform()
	var folder := "res://assets/baked/%s/" % from
	var wanted := [folder + "ville_images.res", folder + "ville.scn", folder + "ville_objets.scn"]
	wanted.append_array(Cast.missing(_first_bodies()))
	for path: String in wanted:
		if not ResourceLoader.exists(path):
			quit_to_menu("Il manque un fichier du jeu (%s). Relance construire-nuit-blanche.bat." % path)
			return
		ResourceLoader.load_threaded_request(path)
	var scene: PackedScene
	for i in wanted.size():
		var share := []
		while ResourceLoader.load_threaded_get_status(wanted[i], share) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ui.set_loading((i + share[0]) / wanted.size() * 0.75)
			await _tick
		var got: Resource = ResourceLoader.load_threaded_get(wanted[i])
		if wanted[i].ends_with("ville.scn"):
			scene = got
		elif i > 2:
			Cast.keep(wanted[i], got)
	while not ui.lift.is_shut() and not autoplay:
		await _tick
	Quality.settle(get_viewport(), player.flashlight)
	town = scene.instantiate()
	town.name = "Town"
	town.setup()
	add_child(town)
	Roads.setup(town.data)
	Places.setup(town.spots, town.data.homes)
	Car.things(from, town)
	sky = Heaven.new()
	add_child(sky)
	sky.shore(Town.picture("horizon"))
	await _step
	await _step
	traffic = Traffic.new()
	add_child(traffic)
	var phone := Quality.on_phone()
	traffic.setup(self, 12 if phone else 22)
	people = People.new()
	add_child(people)
	people.setup(self, 20 if phone else 40, town.data.homes)
	friends = Friends.new()
	add_child(friends)
	friends.setup(self)
	units = Units.new()
	add_child(units)
	units.setup(self)
	cutscene = Cutscene.new()
	cutscene.story = self
	add_child(cutscene)
	jobs = Jobs.new()
	add_child(jobs)
	jobs.setup(self)
	arms = Arms.new()
	add_child(arms)
	arms.setup(self)
	crime = Crime.new()
	add_child(crime)
	crime.setup(self)
	noel = Noel.new()
	add_child(noel)
	show_winter = Noel.is_season()
	noel.setup(self, show_winter)
	if show_winter:
		weather.snow = 1.0
	fair = Fair.new()
	add_child(fair)
	fair.setup(self)
	quest.build()
	var k := 0
	for p: Array in town.data.parked:
		_put_car(PARKED + k, p[2], Color(p[3]), p[0], deg_to_rad(p[1]))
		k += 1
	for n in SHOWN.size():  # on the stands of Auto Néon, to be looked at
		var car := Car.new()
		car.setup(SHOWN[n][0], Color(SHOWN[n][1]))
		add_child(car)
		car.global_position = Places.at("auto%d" % (n + 1))
		car.rotation.y = Places.facing("auto%d" % (n + 1))
		car.rims = n
		car.neon = Color(SHOWN[n][2]) if SHOWN[n][2] != "" else Color(0, 0, 0, 0)
		car.repaint()
		var price := Label3D.new()
		price.text = "%s\n%d €" % [Car.KINDS[SHOWN[n][0]].name, Model.CARS[SHOWN[n][0]]]
		price.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		price.position.y = 2.1
		price.font_size = 64
		price.pixel_size = 0.004
		price.outline_size = 14
		price.modulate = Color("#ffd27a")
		price.visibility_range_end = 26.0
		car.add_child(price)
		_shown.append(car)
	ui.set_loading(0.85, "Préparation des images, plus longue la toute première fois...")
	await _tick
	if model.state.done.is_empty() and model.state.mission in ["", "arrivee"]:
		place_player(Places.at("airport_desk"), PI)
	elif Session.by_lift:
		place_player(Places.at("ascenseur"), Places.facing("ascenseur"))  # its back to the doors
	else:
		place_player(Places.at("flat_middle"), PI if model.state.done.is_empty() else 0.0)
	Session.by_lift = false
	if is_host() and Session.brought > 0:  # already in the purse, which is that of the arcade (doings.gd)
		tell("toast", ["+%d jetons remontés du Salon" % Session.brought, "star"])
	Session.brought = 0
	if not player.third_person:
		player.toggle_view()
	sky.set_hour(model.hour())
	_light_town()
	await _warm_up()
	if is_host():
		people.settle(player.global_position)
	people.show_all(0.0, player.global_position, town)
	friends.show_all(0.0, player.global_position)
	await _tick
	ui.set_loading(1.0)
	while ui.loading_left() > 0.0 and not autoplay:
		await _tick
	ready_to_play = true
	peers[me()].ready = true
	ui.start()
	ui.hide_loading()
	free_player()
	_settle_music()
	if is_host():
		quest.refresh()
		get_tree().create_timer(4.0).timeout.connect(func(): just_arrived = false)
	else:
		ask("here", [])
		for e: Array in _waiting:
			_event(e[0], e[1])
		_waiting.clear()
		just_arrived = false


func _first_bodies() -> Array:
	var out := ["avatar-1", "agent-h", "agent-f", "fusible-1", "maud"]
	for k in 6:
		out.append("passant-%d" % (k + 1))
		out.append("passante-%d" % (k + 1))
	for who: String in Folk.GIRLS:
		out.append(body_of(who))
	return out


# Everything drawn once behind the doors, so that turning round never stops the game later.
func _warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var yaw: float = player.rotation.y
	for spot: String in ["airport_gate", "pizzeria", "flat_middle", "park"]:
		if not Places.has(spot):
			continue
		player.global_position = Places.at(spot) + Vector3.UP * 0.1
		for k in 4:
			player.flashlight.visible = k == 1
			player.rotation.y = yaw + k * PI / 2.0
			player.camera.make_current()
			await _tick
	player.flashlight.visible = false
	place_player(player.spawn_point, yaw)


func _put_car(id: int, kind: String, color: Color, at: Vector3, yaw: float, extra := {}) -> Car:
	if cars.has(id):
		cars[id].queue_free()
	var car := Car.new()
	car.id = id
	car.name = "Voiture%d" % id
	car.setup(kind, color)
	car.rims = extra.get("rims", 0)
	car.engine = extra.get("engine", 0)
	car.owner_name = extra.get("owner", "")
	if extra.get("neon", "") != "":
		car.neon = Color(extra.neon)
	add_child(car)
	car.global_position = Vector3(at.x, maxf(at.y, 0.0), at.z)
	car.rotation.y = yaw
	car.repaint()
	car.bumped.connect(_bumped.bind(car))
	car.drowned.connect(_drowned.bind(car))
	cars[id] = car
	return car


func quit_to_menu(text: String) -> void:
	if _leaving:
		return
	_leaving = true
	save()
	Voices.hush()
	Session.message = text
	multiplayer.multiplayer_peer = null
	get_tree().change_scene_to_file.call_deferred("res://scenes/nuit_menu.tscn")


# Into the arcade mode, by the lift of the restaurant; it knows the way back.
func _to_arcade() -> void:
	if _leaving:
		return
	_leaving = true
	save()
	Session.from_town = true
	Session.again = not alone()
	if is_host() and Session.again:  # the others must hear of it before it leaves
		await get_tree().create_timer(0.6).timeout
	multiplayer.multiplayer_peer = null
	Session.story = false
	get_tree().change_scene_to_file.call_deferred(Session.scene())


func _exit_tree() -> void:
	if _upnp_thread != null:
		_upnp_thread.wait_to_finish()
	if _upnp != null:
		_upnp.delete_port_mapping(Session.port, "UDP")
	Town.forget_pictures()
	Car.forget()
	RenderingServer.global_shader_parameter_set("town_night", Vector4.ZERO)


func save() -> void:
	if is_host() and town != null:
		var error := model.save_file(path_of_save())
		if error != "" and not _leaving:
			ui.say(error)


func _apply_options() -> void:
	player.look_scale = Quality.look
	Quality.apply(get_viewport(), player.flashlight)
	Quality.write()


# --- network: who is there ---

func _start_network() -> bool:
	if Session.mode == "solo":
		Session.offline(multiplayer)
		return true
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(Session.port, 4) if Session.mode == "host" else peer.create_client(Session.address, Session.port)
	if error != OK:
		quit_to_menu("Réseau indisponible (port %d déjà pris par une autre partie ?)." % Session.port if Session.mode == "host" else "Adresse introuvable : %s." % Session.address)
		return false
	multiplayer.multiplayer_peer = peer
	if Session.mode == "host" and Session.upnp and not Session.autotest:
		_upnp_thread = Thread.new()
		_upnp_thread.start(_open_port)
	return true


# The friend plays the arcade mode: we knock there.
func _other_mode() -> void:
	if _leaving:
		return
	_leaving = true
	multiplayer.multiplayer_peer = null
	get_tree().change_scene_to_file.call_deferred(Session.scene())


func _no_answer() -> String:
	return "Pas de réponse de %s:%d. Vérifie l'adresse, que l'hôte a bien lancé le mode histoire et que le port UDP %d est ouvert chez lui (ou jouez via un VPN de jeu : Radmin VPN, ZeroTier, Tailscale)." % [Session.address, Session.port, Session.port]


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
		ui.say("Port %d ouvert sur ta box. Adresse à donner : %s:%d" % [Session.port, address, Session.port], 10.0)
	else:
		ui.say("La box n'a pas ouvert le port %d (UPnP) : même réseau, port à ouvrir à la main ou VPN de jeu." % Session.port, 9.0)


@rpc("any_peer", "reliable")
func _hello(peer_name: String, version: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if version != Session.VERSION:
		_refused.rpc_id(id, "L'hôte a une autre version du jeu (%s, toi %s) : mettez-vous à jour tous les deux." % [Session.VERSION, version])
		get_tree().create_timer(1.0).timeout.connect(func():
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
				multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	var wanted := peer_name.substr(0, 20).strip_edges() if peer_name.strip_edges() != "" else "Joueur %d" % id
	var taken: Array = peers.values().map(func(p: Dictionary) -> String: return p.name)
	var unique := wanted
	var n := 2
	while unique in taken:
		unique = "%s %d" % [wanted, n]
		n += 1
	peers[id] = _peer(unique)
	model.player(unique)
	_names.rpc(_peer_names())
	_welcome.rpc_id(id, model.state, Session.VERSION)
	mark()
	ui.say("%s arrive en ville." % unique)


@rpc("authority", "reliable")
func _refused(why: String) -> void:
	quit_to_menu(why)


@rpc("authority", "reliable")
func _welcome(state: Dictionary, _version: String) -> void:
	_answered = true
	Session.again = false
	model.state = state
	_build()


func _peer_names() -> Dictionary:
	var out := {}
	for id: int in peers:
		out[id] = peers[id].name
	return out


@rpc("authority", "call_local", "reliable")
func _names(names: Dictionary) -> void:
	for id: int in names:
		if not peers.has(id):
			peers[id] = _peer(names[id])
		peers[id].name = names[id]
	for id: int in peers.keys():
		if not names.has(id):
			_drop_peer(id)


func _on_peer_left(id: int) -> void:
	if peers.has(id):
		ui.say("%s a quitté la ville." % name_of(id))
	if is_host():
		var car := car_of(id)
		if car != null:
			_event.rpc("leave", [id, car.global_position, car.rotation.y])
		for who: String in friends.with(id) if friends != null else []:
			_event.rpc("follow", [who, 0])
	_drop_peer(id)
	if is_host():
		_names.rpc(_peer_names())
		if cutscene != null and cutscene.playing():
			_scene_check()


func _drop_peer(id: int) -> void:
	if peers.has(id):
		if peers[id].node != null:
			peers[id].node.queue_free()
		peers.erase(id)
		downed.erase(id)
		if fair != null:
			fair.gone(id)


# Something of the state changed: everyone is told, soon.
func mark() -> void:
	_dirty = true


# Host, every frame, even while the game waits for a panel to be closed.
func _flush(delta: float) -> void:
	_sync_left -= delta
	if _dirty and _sync_left <= 0.0:
		sync_now()
		_save_left = minf(_save_left, 3.0)
	_save_left -= delta
	if _save_left <= 0.0:
		_save_left = 30.0
		save()


# At once: what is told next only makes sense with it.
func sync_now() -> void:
	_dirty = false
	_sync_left = 0.35
	ui.state_changed()
	if not alone():
		_sync.rpc(model.state)


@rpc("authority", "reliable")
func _sync(state: Dictionary) -> void:
	var minute: float = model.state.minute
	model.state = state
	model.state.minute = minute if absf(minute - state.minute) < 3.0 else float(state.minute)
	if ready_to_play:
		ui.state_changed()


# --- network: positions ---

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _p(pos: Vector3, yaw: float, pitch: float, bits: int, what: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id):
		return
	var p: Dictionary = peers[id]
	var now := Time.get_ticks_msec() / 1000.0
	if p.pos != Vector3.INF:
		p.speed = lerpf(p.speed, minf(Vector2(pos.x - p.pos.x, pos.z - p.pos.z).length() / clampf(now - p.heard, 0.025, 0.5), 45.0), 0.4)
	p.heard = now
	p.pos = pos
	p.yaw = yaw
	p.pitch = pitch
	p.light = bits & 1
	p.aim = bits & 2
	p.low = bits & 4
	p.arm = ["", "impulsion", "peinture", "confettis"][(bits >> 3) & 3]
	p.pose = POSES[clampi(what, 0, POSES.size() - 1)]


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _c(id: int, state: Array) -> void:
	var car := car(id)
	if car != null and not (car == ride and seat == 0) and car.riders.get(0) is int and car.riders[0] == multiplayer.get_remote_sender_id():
		car.mode = Car.FAR
		car.told(state)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _w(bytes: PackedByteArray) -> void:
	if not ready_to_play:
		return
	var from := StreamPeerBuffer.new()
	from.data_array = bytes
	var minute := from.get_float()
	model.state.day = from.get_u16()
	if not cutscene.playing() or absf(minute - model.state.minute) > 2.0:
		model.state.minute = minute
	var stars := from.get_u8()
	heat.stars = stars & 7
	heat.seen = stars & 8
	heat.gang = stars & 16
	weather.rain = from.get_u8() / 255.0
	weather.dark = from.get_u8() / 255.0
	traffic.unpack(from)
	people.unpack(from)
	units.unpack(from)


func _send_world() -> void:
	if alone():
		return
	var out := StreamPeerBuffer.new()
	out.put_float(model.state.minute)
	out.put_u16(model.state.day)
	out.put_u8(heat.stars | (8 if heat.seen else 0) | (16 if heat.gang else 0))
	out.put_u8(int(weather.rain * 255.0))
	out.put_u8(int(weather.dark * 255.0))
	traffic.pack(out)
	people.pack(out)
	units.pack(out)
	_w.rpc(out.data_array)


# --- what is asked to the host, and what it tells everyone ---

func ask(kind: String, args: Array) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	if is_host():
		_req(kind, args)
	else:
		_req.rpc_id(1, kind, args)


func tell(kind: String, args: Array, to := 0) -> void:
	if to == 0:
		_event.rpc(kind, args)
	elif to == me():
		_event(kind, args)
	elif peers.has(to):
		_event.rpc_id(to, kind, args)


# Counts for a player, with what it wins.
func count(stat: String, n: int, id := 0) -> void:
	for w: Array in model.count(stat, n):
		tell("won", [w[0], w[1]])
	quest.counted(stat, n, id)
	mark()


func gain(sum: int, xp := 0) -> void:
	model.earn(sum)
	if xp > 0 and model.gain_xp(xp):
		tell("level", [Model.level_at(model.state.xp)])
	if sum != 0:
		tell("money", [sum])
	mark()


func fined(who: int, sum: int) -> void:
	tell("toast", ["%s paie %d € d'amende." % [name_of(who), sum], "money"])
	mark()


@rpc("any_peer", "call_remote", "reliable")
func _req(kind: String, args: Array) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = me()
	if not peers.has(id) or not ready_to_play and kind != "here":
		return
	var name := name_of(id)
	match kind:
		"here":  # it has everything in place: what it could not see is told now
			peers[id].ready = true
			for who: String in friends.following:  # before the cars: they may be sitting in one
				tell("follow", [who, friends.following[who]], id)
			for k: int in cars:
				var c: Car = cars[k]
				if k >= OWNED:
					tell("car", [k, c.kind, "#" + c.paint.to_html(false), c.global_position, c.rotation.y, _extra(c)], id)
				elif k >= PARKED and c.global_position.distance_to(town.data.parked[k - PARKED][0]) > 1.0:
					tell("moved", [k, c.global_position, c.rotation.y], id)
				for s: int in c.riders:
					tell("board" if c.riders[s] is int else "ride", [k, s, c.riders[s]] if c.riders[s] is int else [c.riders[s], k, s], id)
			quest.catch_up(id)
			jobs.catch_up(id)
			crime.catch_up(id)
			events.catch_up(id)
			fair.catch_up(id)
			tell("warp", [id, peer_pos(1) + Vector3(0.9, 0, 0.6), 0.0], id)
		"chat":
			tell("chat", [name, String(args[0]).substr(0, 120)])
		"ping":
			tell("ping", [name, args[0]])
		"read":
			if cutscene.playing() and args[0] == cutscene.at:
				cutscene.pressed[id] = true
				_scene_check()
		"skip":
			if cutscene.playing():
				cutscene.skips[id] = true
				_scene_check()
		"choice":
			if cutscene.playing() and cutscene.hold and args[0] == cutscene.at:
				tell("answer", [args[0], args[1], name if peers.size() > 1 else ""])
		"board":
			_board(id, int(args[0]), int(args[1]))
		"leave":
			var car := car_of(id)
			if car != null:
				tell("leave", [id, args[0], args[1]])
		"bump":  # a traffic car was hit
			traffic.bump(int(args[0]), args[1])
		"crashed":
			if args[0] > 6.0:
				model.deed("crash")
				people.scare(peer_pos(id), 14.0)
			quest.bumped(id, float(args[0]))
		"splash":
			model.deed("splash")
			mark()
		"horn":
			tell("horn_at", [args[0]])
			people.scare(peer_pos(id), 7.0, 2.0)
			count("horns", 1, id)
		"stat":
			if args[0] in ["km", "jumps", "steps", "photos", "hoops", "songs", "dances", "gnomes"]:
				count(args[0], clampi(int(args[1]), 0, 100), id)
				if args[0] == "jumps":
					gain(20, 6)
		"fell":
			fall(id, String(args[0]))
		"shot", "hit", "sprayed":
			arms.asked(kind, args, id)
		"arcade":
			if quest.can_leave():
				tell("arcade", [])
			else:
				tell("toast", ["Finis d'abord ce que tu as commencé.", ""], id)
		"closed":
			doings.closed(id)
		_:
			if not quest.asked(kind, args, id) and not jobs.asked(kind, args, id) and not crime.asked(kind, args, id) and not events.asked(kind, args, id) and not fair.asked(kind, args, id) and not club.asked(kind, args, id):
				doings.asked(kind, args, id)


@rpc("authority", "call_local", "reliable")
func _event(kind: String, args: Array) -> void:
	if not ready_to_play:
		_waiting.append([kind, args])
		return
	match kind:
		"scene":
			_scene_begins(args[0], args[1], args[2])
		"line":
			if cutscene.playing():
				cutscene.show_line(args[0])
			else:
				_kept_line = args[0]
		"answer":
			cutscene.show_answer(args[0], args[1], args[2])
		"scene_end":
			_scene_ends()
		"car":
			_put_car(args[0], args[1], Color(args[2]), args[3], args[4], args[5])
			_next_car = maxi(_next_car, args[0] + 1)
		"car_gone":
			if cars.has(args[0]):
				if ride == cars[args[0]]:
					_get_out(ride.global_position, ride.rotation.y)
				cars[args[0]].queue_free()
				cars.erase(args[0])
		"moved":
			var c := car(args[0])
			if c != null:
				c.rest()
				c.global_position = args[1]
				c.rotation.y = args[2]
		"painted":
			var c := car(args[0])
			if c != null:
				c.paint = Color(args[1])
				c.rims = args[2]
				c.neon = Color(args[3]) if args[3] != "" else Color(0, 0, 0, 0)
				c.engine = args[4]
				c.repaint()
		"board":
			_boarded(args[0], args[1], args[2])
		"leave":
			_left(args[0], args[1], args[2])
		"ride":
			friends.riding[args[0]] = [args[1], args[2]]
			var c := car(args[1])
			if c != null:
				c.riders[args[2]] = args[0]
		"follow":
			friends.follow(args[0], args[1])
			for c: Car in cars.values():
				var s := c.seat_of(args[0])
				if s >= 0:
					c.riders.erase(s)
		"sent":
			if args[1] == "":
				friends.sent.erase(args[0])
			else:
				friends.sent[args[0]] = [args[1], args[2]]
		"horn":
			if traffic.cars[args[0]].global_position.distance_to(ear()) < 60.0:
				Sound.at("horn", traffic.cars[args[0]].global_position, -8.0, 45.0)
		"horn_at":
			var c := car(args[0])
			if c != null:
				Sound.at("horn_low" if c.kind == "camionnette" else "horn", c.global_position, -4.0, 60.0)
		"hurt":
			if args[0] == me():
				hurt(args[1], args[2])
		"fell":
			_fell(args[0], args[1], args[2])
		"wake":
			_wake(args[0], args[1])
		"warp":
			if args[0] in [0, me()]:
				if args[2] > 0.0:
					ui.fade(args[2], args[3] if args.size() > 3 else "")
				_leave_seat()
				place_player(args[1], args[4] if args.size() > 4 else player.rotation.y)
		"time":
			ui.fade(1.6, args[1])
			model.state.minute = args[0]
			model.state.day = args[2]
			sky.set_hour(model.hour())
		"chat":
			ui.add_chat(args[0], args[1])
		"ping":
			_ping(args[0], args[1])
		"toast":
			ui.toast(args[0], args[1])
		"money":
			ui.money_moves(args[0])
			Sound.play("money", -10.0)
		"won":
			ui.toast(args[0] + ("  +%d €" % args[1] if args[1] > 0 else ""), "star")
		"level":
			ui.big("Niveau %d" % args[0], "Tout paie un peu mieux, et tout devient un peu plus dur.")
		"chase":
			ui.chased(args[0], args[1])
		"escaped":
			ui.toast("Plus personne derrière. Marche normalement. Non, NORMALEMENT.", "star")
		"sound":
			if args.size() > 1:
				Sound.at(args[0], args[1], args[2] if args.size() > 2 else 0.0, 45.0)
			else:
				Sound.play(args[0], -6.0)
		"bubble":  # an inhabitant says something
			var node := figure(args[0])
			if node != null:
				var p := Citizens.one(args[0])
				speak_up(node, p.voice, args[1], p.tone, p.pitch)
		"says":
			var far: float = friends.at(args[0]).distance_to(ear()) if friends.is_here(args[0]) else INF
			var long: float = Voices.say(args[0], args[1], far) if far < 14.0 and not scene_on() else 0.0
			friends.say(args[0], args[1], maxf(1.8 + String(args[1]).length() * 0.055, long + 0.7))
			if far < 14.0:
				friends.speaks(args[0], "talk", maxf(1.0 + String(args[1]).length() * 0.05, long))
		"paper":
			ui.open_paper(args[0], args[1], args[2])
		"wardrobe":
			_me_look = ""
			for id: int in peers:
				peers[id].look = ""
		"body":
			friends.change_body(args[0])
		"under":
			go_under(args[0] in [0, me()])
		"emote":
			if args[0] == me():
				pose = args[1]
		"arcade":
			_to_arcade()
		_:
			if not quest.told(kind, args) and not jobs.told(kind, args) and not crime.told(kind, args) and not arms.told(kind, args) and not events.told(kind, args) and not fair.told(kind, args) and not club.told(kind, args):
				doings.told(kind, args)


# --- scenes, seen by everyone together ---

# The player a scene is about.
func scene_for() -> int:
	return _scene_for if peers.has(_scene_for) else 1


func scene_on() -> bool:
	return _opening or cutscene != null and cutscene.playing()


# Host. who: the player it is about (for the ones where nobody else is concerned: the questions of the Brigade).
func play_scene(what: String, partner := "", who := 0) -> void:
	if scene_on():
		return
	_scene_for = who
	tell("scene", [what, partner, who])
	tell("line", [0])


func _scene_begins(what: String, partner: String, who: int) -> void:
	ui.close()
	ui.hide_games()
	_scene_for = who
	_opening = true
	_kept_line = -1
	pose = ""
	crouched = false
	arms.put_away()
	var scene: Dictionary = cutscene.scene_of(what, partner)
	var stand: String = scene.get("me", "")
	if stand == "":
		stand = scene.get("at", "")
	if stand != "" and Places.has(stand):
		if Places.land(stand) == "underground" and salon == null:
			await go_under(true, false)
			if not _opening:  # it was over before this machine was ready
				return
	_leave_seat()
	if stand != "" and Places.has(stand):
		var k: int = peers.keys().find(me())
		var yaw := Places.facing(stand)
		place_player(Places.at(stand) + Vector3([0.0, 0.85, -0.85, 1.6][k % 4], 0, [0.0, 0.2, 0.2, 0.35][k % 4]).rotated(Vector3.UP, yaw), yaw + PI)
	ui.fade(0.7, "")
	cutscene.begin(what, partner)
	_opening = false
	ui.cinema(true)
	if _kept_line >= 0:
		cutscene.show_line(_kept_line)
	free_player()


# Host: the next line, or the end.
func next_line() -> void:
	if not cutscene.playing():
		return
	var l: Dictionary = cutscene.lines[cutscene.at] if cutscene.at >= 0 and cutscene.at < cutscene.lines.size() else {}
	if l.get("retry", false) and cutscene.answered >= 0 and not l.ask[cutscene.answered][3]:
		tell("line", [cutscene.at - 1])  # wrong: the question again
	elif cutscene.at + 1 < cutscene.lines.size():
		tell("line", [cutscene.at + 1])
	else:
		_finish_scene()


func _scene_check() -> void:
	var all: Array = peers.keys().filter(func(id: int) -> bool: return peers[id].ready)
	if all.all(func(id: int) -> bool: return cutscene.skips.has(id)) and not cutscene.id.begins_with("bluff:") and not cutscene.id.begins_with("control:"):
		_finish_scene()
	elif not cutscene.hold and all.all(func(id: int) -> bool: return cutscene.pressed.has(id)):
		next_line()


func _finish_scene() -> void:
	var id: String = cutscene.id
	var faults: int = cutscene.faults
	var who := _scene_for
	tell("scene_end", [])
	if id.begins_with("control:"):
		heat.answered(faults, who)
	quest.scene_over(id, faults)
	scene_over.emit(id, faults)


func _scene_ends() -> void:
	var scene: Dictionary = cutscene.scene.get("then", {}) if cutscene.playing() else {}
	_opening = false
	cutscene.end()
	ui.cinema(false)
	pose = ""
	if scene.get("to", "") != "" and Places.has(scene.to):
		var k: int = peers.keys().find(me())
		place_player(Places.at(scene.to) + Vector3(0.9 * k, 0, 0).rotated(Vector3.UP, Places.facing(scene.to)), Places.facing(scene.to) + PI)
	if scene.has("hour") and is_host():
		pass_time(model.until(float(scene.hour)), "")
	_view()
	free_player()


func pose_players(move: String) -> void:
	pose = move if move in POSES else ""


func my_head() -> Vector3:
	return player.global_position + Vector3.UP * 1.62


func my_forward() -> Vector3:
	var f: Vector3 = -player.global_basis.z
	return Vector3(f.x, 0, f.z).normalized()


# --- where everyone is ---

func peer_pos(id: int) -> Vector3:
	if id == me():
		return (ride.global_position if ride != null else player.global_position) if ready_to_play else Vector3.INF
	return peers[id].pos if peers.has(id) and peers[id].ready or peers.has(id) and peers[id].pos != Vector3.INF else Vector3.INF


func peer_yaw(id: int) -> float:  # the way their body faces (+z)
	return (player.rotation.y if id == me() else float(peers.get(id, {}).get("yaw", 0.0))) + PI


func peer_speed(id: int) -> float:
	var c := car_of(id)
	if c != null:
		return absf(c.speed)
	if id == me():
		return Vector2(player.velocity.x, player.velocity.z).length()
	return peers.get(id, {}).get("speed", 0.0)


func peer_low(id: int) -> bool:
	return crouched if id == me() else bool(peers.get(id, {}).get("low", false))


func peer_light(id: int) -> bool:
	return player.flashlight.visible if id == me() else bool(peers.get(id, {}).get("light", false))


func is_out(id: int) -> bool:
	return downed.has(id)


func eyes() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for id: int in peers:
		var p := peer_pos(id)
		if p != Vector3.INF:
			out.append(p)
	return out


# Could a player see that place now? (host)
func sees(p: Vector3) -> bool:
	for id: int in peers:
		var at := peer_pos(id)
		if at == Vector3.INF:
			continue
		var to := p - at
		to.y = 0.0
		var f := Vector3(-sin(peer_yaw(id) - PI), 0, -cos(peer_yaw(id) - PI))
		if id == me() and get_viewport().get_camera_3d() != null:
			f = -get_viewport().get_camera_3d().global_basis.z
			f.y = 0.0
			f = f.normalized()
		if to.length() < 130.0 and to.normalized().dot(f) > 0.45:
			return true
	return false


func land_of(p: Vector3) -> String:
	if p.y > 30.0:
		return "bureau" if p.x < 468.0 else "c1" if p.x < 487.0 else "c2" if p.x < 515.0 else "c3" if p.x < 535.0 else "c4"
	return "underground" if p.x < -20.0 else "ville"


# Out of everyone's sight: at home, in the garage, in the hideout.
func hidden(id: int) -> bool:
	var p := peer_pos(id)
	return p != Vector3.INF and (land_of(p) != "ville" or town.room_at(p) in ["flat", "garage", "planque"])


func place() -> Node3D:
	return salon if land == "underground" and salon != null else town


func hour() -> float:
	return model.hour()


func day() -> int:
	return model.state.day


func has_spot(name: String) -> bool:
	return Places.has(name)


func spot(name: String) -> Vector3:
	return Places.at(name)


func ear() -> Vector3:
	return ride.global_position if ride != null else player.global_position


func ground(p: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, p + Vector3.DOWN * 2.2, 1 | 16))
	return hit.position.y if not hit.is_empty() else -INF


# What one walks on there, whatever stands on it (a chair, someone's car): only the ground is on this layer. The town only.
func bare_ground(p: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, p + Vector3.DOWN * 2.2, 16))
	return hit.position.y if not hit.is_empty() else -INF


func floor_under(p: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 8.0, 1 | 16))
	return hit.position.y if not hit.is_empty() else p.y - 3.0


func free_line(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, SOLID)).is_empty()


func clear(a: Vector3, b: Vector3) -> bool:
	if land_of(a) == "ville":
		return Roads.clear(Roads.flat(a), Roads.flat(b))
	return free_line(a + Vector3.UP * 0.5, b + Vector3.UP * 0.5) and free_line(a + Vector3.UP * 1.4, b + Vector3.UP * 1.4)


func way(a: Vector3, b: Vector3) -> Array:
	if land_of(a) == "underground":
		return salon.way(a, b) if salon != null else []
	if land_of(a) != "ville":
		return _way_inside(a, b)
	return Array(Roads.path(Roads.flat(a), Roads.flat(b))).map(func(p: Vector2) -> Vector3: return Vector3(p.x, a.y, p.y))


# In the offices and the places one burgles: from one of their named spots to the next (Places), as the walls allow.
func _way_inside(a: Vector3, b: Vector3) -> Array:
	var where := land_of(a)
	if not _insides.has(where):
		var points: Array[Vector3] = []
		for name: String in Places.inside(where):
			points.append(Places.at(name))
		var links := AStar3D.new()
		for k in points.size():
			links.add_point(k, points[k])
			for n in k:
				if clear(points[k], points[n]):
					links.connect_points(k, n)
		_insides[where] = links
	var map: AStar3D = _insides[where]
	var ends := [-1, -1]
	for e in 2:
		var p: Vector3 = [a, b][e]
		var least := INF
		for k in map.get_point_ids():
			var d := map.get_point_position(k).distance_to(p)
			if d < least and clear(p, map.get_point_position(k)):
				least = d
				ends[e] = k
	if ends[0] < 0 or ends[1] < 0:
		return [b]
	var out := Array(map.get_point_path(ends[0], ends[1]))
	out.append(b)
	return out


# What the traffic has to stop for: [where, half width, does it move?]
func in_the_way() -> Array:
	var out := []
	for id: int in peers:
		var p := peer_pos(id)
		if p != Vector3.INF and land_of(p) == "ville":
			out.append([Roads.flat(p), 1.1 if car_of(id) != null else 0.4, peer_speed(id) > 1.5])
	for c: Car in cars.values():
		if c.id >= OWNED and c.riders.is_empty() and Roads.on_road(Roads.flat(c.global_position)):
			out.append([Roads.flat(c.global_position), 1.0, false])
	return out


# The way out for someone on foot at p: away from a car that comes at them.
func danger_at(p: Vector2) -> Vector2:
	for c: Car in _moving_cars():
		var way := Vector2(-c.global_basis.z.x, -c.global_basis.z.z) * signf(c.speed)
		var to := p - Roads.flat(c.global_position)
		var ahead := to.dot(way)
		if ahead < -1.0 or ahead > 3.0 + absf(c.speed) * 1.0:
			continue
		var side := to - way * ahead
		if side.length() < 1.9:
			return (side.normalized() if side.length() > 0.1 else Vector2(-way.y, way.x)) * 2.6
	return Vector2.ZERO


func _moving_cars() -> Array:
	var out := []
	for id: int in peers:
		var c := car_of(id)
		if c != null and absf(c.speed) > 3.5 and not c in out:
			out.append(c)
	for v: Dictionary in units.vans:
		if v.on and v.speed > 3.5:
			out.append(v.car)
	return out


# The figure of an inhabitant on this machine, null when they are not drawn.
func figure(who: int) -> Node3D:
	for w: Dictionary in people.walkers:
		if w.who == who and not w.gone and w.node != null and w.node.visible:
			return w.node
	return null


func body_of(who: String) -> String:
	var human: bool = friends.is_human(who) if friends != null else who in model.state.human
	return who + "-humaine" if human else String(Folk.WHO[who].id)


# --- cars ---

func car(id: int) -> Car:
	if id < 0:
		return null
	if id < PARKED:
		return traffic.cars[id] if id < traffic.cars.size() else null
	if id >= Units.FIRST_VAN and id < BORROWED:
		return units.vans[id - Units.FIRST_VAN].car if id - Units.FIRST_VAN < Units.VANS else null
	return cars.get(id)


func car_of(id: int) -> Car:
	if id == me():
		return ride
	return car(peers[id].car) if peers.has(id) and peers[id].car > 0 else null


func _extra(c: Car) -> Dictionary:
	return {"rims": c.rims, "neon": "#" + c.neon.to_html(false) if c.neon.a > 0.0 else "", "engine": c.engine, "owner": c.owner_name}


# Host: a car more, somewhere. Its number.
func bring_car(kind: String, color: String, at: Vector3, yaw: float, extra := {}, id := 0) -> int:
	if id == 0:
		id = _next_car
		_next_car += 1
	tell("car", [id, kind, color, at, yaw, extra])
	return id


# Host: one of the players' own cars comes to them, on the nearest lane.
func call_car(index: int, to: Vector3) -> bool:
	if index < 0 or index >= model.state.cars.size() or model.state.cars[index].get("seized", false):
		return false
	var id := OWNED + index
	if cars.has(id) and not cars[id].riders.is_empty():
		return false
	var c: Dictionary = model.state.cars[index]
	var at := lane_near(Roads.flat(to))
	bring_car(c.kind, c.paint, Vector3(at[0].x, 0.0, at[0].y), at[1], {"rims": c.rims, "neon": c.neon, "engine": c.engine, "owner": "nous"}, id)
	return true


# A place to stand for a car, by the pavement: [where, yaw].
func lane_near(p: Vector2) -> Array:
	var best := [Vector2(p), 0.0]
	var least := INF
	for j: Vector2i in Roads.junctions():
		for d: Vector2i in Roads.ways(j):
			var lane := Roads.lane(j, d)
			var on := Geometry2D.get_closest_point_to_segment(p, lane[0], lane[1])
			if on.distance_to(p) < least:
				least = on.distance_to(p)
				best = [on, atan2(-d.x, -d.y)]
	return best


func _board(id: int, what: int, wanted: int) -> void:
	var c := car(what)
	if c == null or downed.has(id) or car_of(id) != null or scene_on() or c.global_position.distance_to(peer_pos(id)) > 7.0:
		return
	if what < PARKED:  # taken from the traffic
		if absf(c.speed) > 6.0:
			return
		var at := c.global_transform
		var new_id := bring_car(c.kind, "#" + c.paint.to_html(false), at.origin, at.basis.get_euler().y)
		traffic.give(what)
		c = car(new_id)
		what = new_id
		tell("toast", [["Le conducteur descend : « Prenez-la. Je déteste conduire. »", "« Hé ! ... Bon. Le plein est fait, au moins ? »", "La conductrice sort, ferme la portière et te souhaite bonne route."][id % 3], ""])
		people.scare(at.origin, 9.0)
		if randf() < 0.45:
			heat.add(1, id)
	elif what >= Units.FIRST_VAN and what < BORROWED:
		return
	elif what < OWNED and c.get_meta("known", false) == false:
		c.set_meta("known", true)
		if randf() < 0.3 and model.has_brigade():
			tell("sound", ["horn", c.global_position])
			heat.add(1, id)
	var s := wanted if wanted >= 0 and not c.riders.has(wanted) else c.free_seat()
	if s < 0:
		return
	tell("board", [what, s, id])
	if s == 0:
		for who: String in friends.with(id):
			var free := c.free_seat()
			if free > 0:
				tell("ride", [who, what, free])
	quest.boarded(id, c)


func _boarded(id: int, s: int, who: int) -> void:
	var c := car(id)
	if c == null:
		return
	c.riders[s] = who
	if peers.has(who):
		peers[who].car = id
	Sound.at("car_door", c.global_position, -4.0, 30.0)
	if who == me():
		ride = c
		seat = s
		crouched = false
		arms.put_away()
		player.collision_layer = 0
		player.collision_mask = 0
		_cam_yaw = c.rotation.y
		_cam_pitch = 0.14
		_cam_free = 9.0
		c.mode = Car.DRIVEN if s == 0 else c.mode if c.riders.has(0) else Car.PARKED
		_last_at = c.global_position
		_view()
		free_player()
		_radio_on()
	elif s == 0:
		c.far()


func _left(who: int, at: Vector3, yaw: float) -> void:
	var c := car_of(who) if who != me() else ride
	if c == null:
		return
	var s := c.seat_of(who)
	c.riders.erase(s)
	if peers.has(who):
		peers[who].car = 0
	if s == 0:
		c.rest()
		if who != me():
			c.global_position = at
			c.rotation.y = yaw
		for key: Variant in c.riders.keys():
			if c.riders[key] is String:
				friends.riding.erase(c.riders[key])
				friends.ones[c.riders[key]].at = Vector3.INF
				c.riders.erase(key)
	if who == me():
		_get_out(at, yaw)
	Sound.at("car_door", c.global_position, -4.0, 30.0)


func _get_out(_at: Vector3, yaw: float) -> void:
	var c := ride
	ride = null
	var out := c.way_out(maxi(seat, 0))
	seat = -1
	player.collision_layer = 2
	player.collision_mask = FEET
	place_player(out, yaw)
	_view()
	free_player()
	_settle_music()


# Taken somewhere else while sitting in a car.
func _leave_seat() -> void:
	if ride != null:
		ask("leave", [ride.global_position, ride.rotation.y])
		if ride != null and not is_host():  # the answer comes later: out at once
			_left(me(), ride.global_position, ride.rotation.y)


func _bumped(other: Object, force: float, c: Car) -> void:
	if c != ride or seat != 0:
		return
	_shake = maxf(_shake, clampf(force * 0.03, 0.0, 0.35))
	Pad.shake(force * 0.04, force * 0.07, 0.15 + clampf(force * 0.02, 0.0, 0.3))
	if other is Car and other.id < PARKED:
		var push: Vector2 = Roads.flat((other as Car).global_position) - Roads.flat(c.global_position)
		ask("bump", [other.id, push.normalized() * clampf(force * 0.12, 0.1, 1.5)])
	if force > 3.0:
		ask("crashed", [force])
	if force > 13.0:
		hurt(8.0, "La vitre a gagné.")


# In the sea: back to the road.
func _drowned(c: Car) -> void:
	if c != ride or seat != 0:
		return
	var at := lane_near(Roads.flat(c.global_position))
	c.global_position = Vector3(at[0].x, 0.4, at[0].y)
	c.rotation = Vector3(0, at[1], 0)
	c.speed = 0.0
	c.slip = 0.0
	ui.fade(1.0, "La voiture a voulu voir la mer. La mer l'a vue.")
	Sound.play("splash", -4.0)
	ask("splash", [])


# --- the player ---

func place_player(at: Vector3, yaw := 0.0) -> void:
	if fair != null:
		fair.put_elsewhere()
	player.global_position = at + Vector3.UP * 0.04
	player.rotation.y = yaw
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	player.spawn_point = at
	player.respawn_y = -INF
	_last_at = at
	_where()


# The player of this machine looks at this place.
func look_to(p: Vector3) -> void:
	player.rotation.y = atan2(player.global_position.x - p.x, player.global_position.z - p.z)


# Which of the places this player is in; the others are not drawn.
func _where() -> void:
	var now := land_of(player.global_position)
	if ride != null:
		now = "ville"
	if now == land and town.visible == (now != "underground"):
		return
	land = now
	town.visible = land != "underground"
	sky.visible = land != "underground"
	if salon != null:
		salon.visible = land == "underground"
	env.environment.background_color = Color(0.004, 0.004, 0.006)
	_settle_music()


# Which camera: the car's, or the player's own.
func _view() -> void:
	if scene_on():
		return
	if ride != null:
		_cam.make_current()
	elif not arms.photo_mode():
		player.camera.make_current()


func free_player() -> void:
	var held: bool = not ready_to_play or ui.is_open() or ui.chat_open() or ui.playing() or downed.has(me()) or scene_on() or ride != null
	player.process_mode = Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_INHERIT
	if held:
		player.velocity = Vector3.ZERO


func busy() -> bool:
	return not ready_to_play or ui.is_open() or ui.chat_open() or ui.playing() or downed.has(me()) or scene_on()


func hurt(n: float, why: String) -> void:
	if downed.has(me()) or scene_on() or energy <= 0.0:
		return
	energy -= n
	_hurt_left = 5.0
	_shake = maxf(_shake, 0.12)
	Pad.shake(0.7, 0.4, 0.2)
	Sound.play("arm_hit", -8.0)
	if energy <= 0.0:
		energy = 0.0
		ask("fell", [why])


# Host: someone lies down, for a while. It is never the end; it is only expensive.
func fall(id: int, why: String) -> void:
	if downed.has(id) or not peers.has(id) or scene_on():
		return
	var bill := clampi(model.state.money / 10, 0, 500)
	model.state.money -= bill
	count("falls", 1, id)
	tell("fell", [id, why, bill])
	quest.trouble("fell")
	if heat.after == id and heat.hunting():
		heat.clear()
	mark()
	await get_tree().create_timer(0.3 if autoplay else 5.5).timeout
	if downed.has(id) and peers.has(id):
		tell("wake", [id, spot("clinique") if land_of(peer_pos(id)) == "ville" or randf() < 0.5 else spot("flat_middle")])


func _fell(id: int, why: String, bill: int) -> void:
	downed[id] = true
	if id == me():
		pose = ""
		ui.close()
		ui.hide_games()
		_leave_seat()
		ui.dead(why, bill)
		_dj.muffle(true)
		free_player()
	else:
		ui.toast("%s a eu un contretemps." % name_of(id), "")


func _wake(id: int, at: Vector3) -> void:
	downed.erase(id)
	if id == me():
		energy = FULL
		ui.alive()
		_dj.muffle(false)
		place_player(at, 0.0)
		_view()
		free_player()


# K: stuck. The nearest free ground, or the way out of a place without any.
func unstick() -> void:
	if busy():
		return
	if ride != null:
		var at := lane_near(Roads.flat(ride.global_position))
		ride.global_position = Vector3(at[0].x, 0.3, at[0].y)
		ride.rotation = Vector3(0, at[1], 0)
		ride.speed = 0.0
		ride.slip = 0.0
		return
	if land == "ville":
		var free := Roads.near_free(Roads.flat(player.global_position), 14)
		if free != Roads.NONE:
			var p := Vector3(free.x + 0.5, 3.0, free.y + 0.5)
			place_player(Vector3(p.x, maxf(floor_under(p), -0.5), p.z), player.rotation.y)
			return
	place_player(spot("u_floor") if land == "underground" else spot({"bureau": "bureau_moi", "c1": "c1_entree", "c2": "c2_entree", "c3": "c3_entree", "c4": "c4_entree"}.get(land, "flat_middle")), 0.0)


# The Underground: the decor of the Salon, loaded the first time someone goes down.
func go_under(with_me: bool, move := true) -> void:
	if salon == null:
		ui.show_loading({"title": "L'Underground", "floor": "−1", "picture": "salon", "text": "Dix-sept marches. La dernière est en musique.", "tip": "Astuce : " + ui.tip()})
		var path := Cast.decor("salon")
		ResourceLoader.load_threaded_request(path)
		var share := []
		while ResourceLoader.load_threaded_get_status(path, share) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ui.set_loading(share[0] * 0.9)
			await _tick
		if salon == null:
			var map: Node3D = (ResourceLoader.load_threaded_get(path) as PackedScene).instantiate()
			map.name = "Underground"
			map.setup()
			map.reset_doors()
			add_child(map)
			salon = map
			await _step
			await _step
		ui.set_loading(1.0)
		while ui.loading_left() > 0.0 and not autoplay:
			await _tick
		ui.hide_loading()
	if with_me and move and land != "underground":
		var k: int = peers.keys().find(me())
		ui.fade(0.8, "")
		place_player(spot("u_start") + Vector3(0.8 * k, 0, 0), Places.facing("u_start") + PI)
	_where()


# --- time ---

# Host: hours go by at once (sleep, a flight, a scene).
func pass_time(minutes: float, words: String) -> void:
	var before: float = model.state.minute
	var today: int = model.state.day
	var left := minutes
	while left > 0.0:  # every eight o'clock on the way counts
		var to := minf(left, model.until(8.0) if model.until(8.0) > 0.01 else 1440.0)
		model.advance(to)
		left -= to
		if absf(model.state.minute - 480.0) < 0.02:
			_morning()
	if before != model.state.minute or today != model.state.day:
		tell("time", [model.state.minute, words, model.state.day])
		_send_world()
	mark()


func _morning() -> void:
	var paper := model.print_paper()
	var got := model.morning()
	model.state.shut = 0 if model.state.shut < model.state.day else model.state.shut
	count("days", 1)
	tell("paper", [paper, got[0], got[1]])
	mark()


func _light_town() -> void:
	sky.snow = weather.snow
	sky.wet = weather.wet
	sky.dark = weather.dark
	sky.set_hour(model.hour())
	town.sun = sky.sun
	town.sky = sky.sky
	town.night = sky.night * (1.0 - 0.93 * sky.cut)


# --- music ---

func _settle_music() -> void:
	if not ready_to_play:
		return
	var what := ""
	var h := model.hour()
	var air := ""
	if ui.dead_now():
		return
	if heat.stars > 0 or crime.now.get("alarm", -1.0) >= 0.0 or events.now.get("kind", "") == "rouge":
		what = "ville_fuite"
	elif quest.tense():
		what = "ville_tension"
	elif land == "underground":
		what = "concert" if h >= 22.0 or h < 2.0 else "ville_nuit"
	elif land == "bureau":
		what = "bureau"
	elif land != "ville":
		what = "ville_tension"
	elif ride != null:
		what = ["radio_neon", "radio_minuit", "radio_large", ""][_radio]
	else:
		what = "ville_nuit" if h >= 22.0 or h < 6.0 else "ville_soir" if h >= 18.5 or h < 8.0 else "ville_jour"
		air = "ville_nuit" if h >= 21.0 or h < 6.0 else "ville_jour"
	if what != _music:
		_music = what
		_dj.play(what, "", 1.8)
	_dj.air(air)


func _radio_on() -> void:
	_settle_music()
	ui.toast("Radio : %s" % ["Néon FM", "Minuit moins dix", "Large FM", "Fréquence Mime (silence)"][_radio], "")


func next_radio() -> void:
	if ride != null:
		_radio = (_radio + 1) % 4
		_radio_on()


# --- every frame ---

func _physics_process(delta: float) -> void:
	_step.emit()
	if not ready_to_play or _leaving:
		return
	if ride != null:
		_steer(delta)
	if is_host() and not alone_and_paused():
		if not scene_on():
			traffic.drive(delta)
		people.live(delta)
		units.live(delta)
		_run_over()


func alone_and_paused() -> bool:
	return alone() and ui.paused()


func _process(delta: float) -> void:
	_tick.emit()
	if not ready_to_play or _leaving:
		if not is_host() and not _answered and not _leaving:
			_connect_left -= delta
			_retry_left -= delta
			if _connect_left < 0.0:
				Session.again = false
				quit_to_menu(_no_answer())
			elif Session.again and _retry_left < 0.0 and (multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED):
				_retry_left = 4.0
				_start_network()
		return
	if is_host():
		if not alone_and_paused():
			_rule(delta)
		_flush(delta)
	weather.wet = move_toward(weather.wet, weather.rain, delta * 0.05)
	var eye := get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() != null else player.global_position
	_send_me(delta)
	_show_players(delta)
	friends.show_all(delta, eye)
	if land != "underground":
		people.show_all(delta, eye, town)
		traffic.light(town, delta, eye)
		for c: Car in cars.values():
			if c.global_position.distance_squared_to(eye) < 130.0 * 130.0:
				c.light(town, delta)
		for c in _shown:
			if c.global_position.distance_squared_to(eye) < 60.0 * 60.0:
				c.light(town, delta)
	else:
		people.hide_all()
		if salon != null:
			salon.look_from(eye)
	units.show_all(delta, eye)
	cutscene.clear_view()
	_clear_lens()
	_follow_camera(delta)
	_breathe(delta)
	_act_left -= delta
	if _act_left <= 0.0:
		_act_left = 0.12
		act = {} if busy() else doings.interaction()
		_where()
	_hud_left -= delta
	if _hud_left <= 0.0:
		_hud_left = 0.1
		ui.hud()
	if not cutscene.playing():
		Voices.babble(delta)
	quest.show(delta)
	jobs.draw(delta)
	crime.draw(delta)
	events.show(delta)
	noel.draw(delta, eye)
	fair.draw(delta)
	doings.show(delta, eye)
	_second -= delta
	if _second <= 0.0:
		_second = 0.5
		_light_town()
		_settle_music()
	elif sky.red != sky.red_to:
		_light_town()
	var lamps: Array = [player.flashlight]
	for id: int in peers:
		if peers[id].beam != null and lamps.size() < 4:
			lamps.append(peers[id].beam)
	Torches.shine(lamps, eye)
	Quality.follow(delta, get_viewport(), player.flashlight)


# Host: the clock, the contracts, the Brigade, what happens by itself.
func _rule(delta: float) -> void:
	if not scene_on() and not ui.playing():
		var before: float = model.state.minute
		model.advance(delta)
		if before < 480.0 and model.state.minute >= 480.0:
			_morning()
	heat.tick(delta)
	quest.tick(delta)
	jobs.tick(delta)
	crime.tick(delta)
	events.tick(delta)
	club.tick(delta)
	doings.tick(delta)
	_world_left -= delta
	if _world_left <= 0.0:
		_world_left = WORLD
		_send_world()
	if Engine.get_process_frames() % 240 == 0:
		for id: int in cars.keys():  # those left somewhere are taken away
			var c: Car = cars[id]
			if id >= BORROWED and c.riders.is_empty() and not quest.needs_car(id) and _away(c.global_position) > 110.0:
				tell("car_gone", [id])


func _away(p: Vector3) -> float:
	var out := INF
	for e in eyes():
		out = minf(out, e.distance_to(p))
	return out


# People do not always jump aside in time. They fall, complain, and get up.
func _run_over() -> void:
	for c: Car in _moving_cars():
		var at := Roads.flat(c.global_position)
		var way := Vector2(-c.global_basis.z.x, -c.global_basis.z.z)
		for k in people.many:
			var w: Dictionary = people.walkers[k]
			if w.gone or w.hidden or w.do == People.DOWN:
				continue
			var to: Vector2 = w.at - at
			if absf(to.dot(way)) < 2.5 and absf(to.cross(way)) < 1.1:
				people.fall(k, 3.2)
				w.at += way * signf(c.speed) * 1.4
				var by: Variant = c.riders.get(0)
				tell("bubble", [w.who, Citizens.says(w.who, "hit")])
				tell("sound", ["arm_hit", c.global_position])
				model.remember(w.who, "renverse", -22)
				if by is int:
					quest.bumped(by, 4.0)
					if randf() < 0.5:
						heat.add(1, by)
				mark()


func _send_me(delta: float) -> void:
	_send_left -= delta
	if _send_left > 0.0 or alone():
		return
	_send_left = SEND
	var at := ride.global_position if ride != null else player.global_position
	var bits := (1 if player.flashlight.visible else 0) | (2 if arms.aiming else 0) | (4 if crouched else 0) | (["", "impulsion", "peinture", "confettis"].find(arms.held) << 3)
	_p.rpc(at, player.rotation.y, player.head.rotation.x, bits, POSES.find(pose))
	if ride != null and seat == 0:
		_c.rpc(ride.id, ride.state())


func _steer(delta: float) -> void:
	player.global_position = ride.global_position + Vector3.UP * 0.3
	player.rotation.y = ride.rotation.y
	if seat != 0:
		return
	if busy():
		ride.command(0.0, 1.0 if ride.speed > 0.5 else 0.0, 0.0, false, false)
		return
	var gas := maxf(Input.get_action_strength("move_forward") if not Pad.active else 0.0, maxf(0.0, Input.get_joy_axis(Pad.device, JOY_AXIS_TRIGGER_RIGHT)) if Pad.active else 0.0)
	var brake := maxf(Input.get_action_strength("move_back") if not Pad.active else 0.0, maxf(0.0, Input.get_joy_axis(Pad.device, JOY_AXIS_TRIGGER_LEFT)) if Pad.active else 0.0)
	var wheel := Input.get_axis("move_left", "move_right")
	var hand := Input.is_action_pressed("jump")
	var nitro := Input.is_physical_key_pressed(KEY_SHIFT) or Pad.active and Input.is_joy_button_pressed(Pad.device, JOY_BUTTON_LEFT_SHOULDER)
	if touch != null and not Pad.active:
		gas = touch.gas
		brake = touch.brake
		wheel = touch.wheel()
		hand = touch.hand
	if quest.driver != null:  # the tests
		quest.driver.call(ride)
		return
	ride.command(gas, brake, wheel, hand, nitro)
	if ride.on_ground:
		if _airborne > 0.55:
			var far := _flying_from.distance_to(ride.global_position)
			if far > 7.0:
				ui.toast("Saut de %d m !" % int(far), "star")
				ask("stat", ["jumps", 1])
		_airborne = 0.0
		_flying_from = ride.global_position
	else:
		_airborne += delta
	_driven += ride.global_position.distance_to(_last_at)
	_last_at = ride.global_position
	if _driven > 1000.0:
		_driven -= 1000.0
		ask("stat", ["km", 1])


# Behind the car, turning with it; the player may look around, it comes back after a moment.
func _follow_camera(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 0.6)
	if ride == null or scene_on():
		if _shake > 0.0 and player.camera.current:
			player.camera.h_offset = randf_range(-1, 1) * _shake * 0.4
			player.camera.v_offset = randf_range(-1, 1) * _shake * 0.4
		elif player.camera.h_offset != 0.0:
			player.camera.h_offset = 0.0
			player.camera.v_offset = 0.0
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		turn_view(stick * stick.length() * Vector2(1.0, 0.7) * player.stick_speed * delta * Quality.look)
	_cam_free += delta
	if _cam_free > 1.1:
		var back := 0.0 if ride.speed > -1.5 else PI
		_cam_yaw = lerp_angle(_cam_yaw, ride.rotation.y + back, minf(1.0, delta * (2.2 + absf(ride.speed) * 0.12)))
		_cam_pitch = lerpf(_cam_pitch, 0.17, minf(1.0, delta * 2.0))
	var van: bool = ride.kind in ["camionnette", "bar"]
	var far := (7.4 if van else 5.6) + absf(ride.speed) * 0.05
	var pivot := ride.global_position + Vector3.UP * (2.3 if van else 1.5)
	var way := Basis(Vector3.UP, _cam_yaw) * Basis(Vector3.RIGHT, -_cam_pitch) * Vector3.BACK
	var q := PhysicsRayQueryParameters3D.create(pivot, pivot + way * far, 1 | 16 | 32)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		far = maxf(1.2, pivot.distance_to(hit.position) - 0.3)
	_cam.global_position = pivot + way * far + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.5
	_cam.look_at(pivot + Vector3.UP * 0.25)
	_cam.fov = lerpf(_cam.fov, 68.0 + absf(ride.speed) * 0.55 + (8.0 if ride.boost > 0.0 else 0.0), minf(1.0, delta * 4.0))


func turn_view(by: Vector2) -> void:
	_cam_yaw -= by.x
	_cam_pitch = clampf(_cam_pitch + by.y, -0.15, 1.1)
	_cam_free = 0.0


func _breathe(delta: float) -> void:
	_hurt_left -= delta
	if _hurt_left <= 0.0:
		energy = minf(FULL, energy + delta * 7.0)
	ui.set_danger(clampf((45.0 - energy) / 45.0, 0.0, 1.0) * 0.8)
	var runs: bool = ride == null and player.process_mode != Node.PROCESS_MODE_DISABLED and Input.is_action_pressed("run") and Vector2(player.velocity.x, player.velocity.z).length() > 4.0
	var strong := 1.0 + minf(1.5, model.state.stats.get("muscu", 0) * 0.04)
	stamina = clampf(stamina + (-11.0 / strong if runs else 15.0) * delta, 0.0, FULL)
	if stamina <= 0.0:
		_out_of_breath = true
	elif stamina > 25.0:
		_out_of_breath = false
	var fast := 6.4 * (1.06 if "chaussures" in model.state.tools else 1.0)
	player.run_speed = 2.0 if crouched else player.walk_speed if _out_of_breath else fast
	player.walk_speed = 1.7 if crouched else 3.6
	var eye := CROUCHED if crouched else 1.12 if fair.cabin >= 0 else 1.45
	player.head.position.y = move_toward(player.head.position.y, eye, delta * 3.0)
	if ride == null and player.process_mode != Node.PROCESS_MODE_DISABLED:
		_walked += minf(player.global_position.distance_to(_last_at), 2.0)
		_last_at = player.global_position
		if player.velocity.length() > 0.5:
			pose = ""
		if _walked > 50.0:
			_walked -= 50.0
			ask("stat", ["steps", 50])
	if player.flashlight.visible:
		battery = maxf(0.0, battery - delta * 0.5)
		if battery <= 0.0:
			player.flashlight.visible = false
	else:
		battery = minf(100.0, battery + delta * 1.5)
	if player.global_position.y < -7.0 and ride == null and not scene_on():
		unstick()
		if player.global_position.y < -7.0:
			place_player(spot("beach"), 0.0)
	elif ride == null and land == "ville" and player.global_position.y < Car.LOW - 0.35 and not scene_on() and town.room_at(player.global_position) == "" and Roads.flat(player.global_position).distance_to(Roads.flat(spot("underground"))) > 12.0:
		ui.fade(0.8, "L'eau est bonne. Le téléphone, moins.")
		unstick()


# --- the players' bodies ---

func dress_player(node: Node3D, who: String) -> void:
	var p: Dictionary = model.state.people.get(who, {})
	node.recolor(Color(p.cloth) if p.get("cloth", "") != "" else null, Color(p.hair) if p.get("hair", "") != "" else null)
	Wear.bare(node)
	var hat: String = p.get("hat", "")
	if hat != "" and Wear.FOR_PLAYERS.has(hat):
		Wear.add(node, Wear.FOR_PLAYERS[hat][0], Color(Wear.FOR_PLAYERS[hat][1]))
	elif noel != null and noel.on and hat == "" and not "avatar-%d" % (int(p.get("look", 0)) + 1) in Wear.COVERED:
		Wear.add(node, "noel", Color("#d8202c"))


func _look_of(who: String) -> String:
	var p: Dictionary = model.state.people.get(who, {})
	return "%s/%s/%s/%s" % [p.get("look", 0), p.get("cloth", ""), p.get("hair", ""), p.get("hat", "")]


func _figure_for(who: String) -> Node3D:
	var node: Node3D = Cast.make("avatar-%d" % (int(model.state.people.get(who, {}).get("look", 0)) + 1))
	node.set_meta("player", who)
	add_child(node)
	dress_player(node, who)
	return node


func _show_players(delta: float) -> void:
	for id: int in peers:
		if id == me():
			continue
		var p: Dictionary = peers[id]
		var look := _look_of(p.name)
		if p.look != look or p.node == null:
			if p.node != null:
				p.node.queue_free()
			p.node = _figure_for(p.name)
			p.look = look
			var label := Label3D.new()
			label.text = p.name
			label.position.y = 2.1
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.font_size = 40
			label.pixel_size = 0.0036
			label.outline_size = 12
			label.modulate = Color(0.7, 1.0, 0.85)
			p.node.add_child(label)
			p.label = label
			var beam := SpotLight3D.new()
			beam.position = Vector3(0, 1.5, 0)
			beam.rotation.y = PI
			beam.spot_range = 22.0
			beam.spot_angle = 40.0
			beam.light_energy = 3.5
			beam.visible = false
			p.node.add_child(beam)
			p.node.set_meta("peer", id)
			if Quality.on_phone():
				Torches.take(beam)
			p.beam = beam
			p.node.set_meta("hold", "")
		var node: Node3D = p.node
		if p.pos == Vector3.INF:
			node.visible = false
			continue
		var c := car_of(id)
		var there := land_of(p.pos) == land
		if c != null:
			node.visible = there and Car.KINDS[c.kind].has("open")
			p.label.visible = there
			node.play("drive" if c.seat_of(id) == 0 else "sit")
			node.global_transform = (c.seat_place(maxi(c.seat_of(id), 0), 0.55) as Transform3D).scaled_local(node.scale)
		else:
			node.visible = there
			var gap := node.global_position.distance_to(p.pos)
			node.global_position = node.global_position.lerp(p.pos, minf(1.0, delta * 12.0)) if gap < 4.0 else p.pos
			node.rotation = Vector3(0, lerp_angle(node.rotation.y, p.yaw + PI, minf(1.0, delta * 12.0)), 0)
			_move_figure(node, p.speed, p.pose, p.aim, p.low, downed.has(id))
		p.beam.visible = p.light and node.visible
		p.beam.rotation.x = p.pitch
		arms.hold(node, p.arm if c == null else "")
		node.light(place(), 1.0, delta)
	_show_me(delta)
	_hats_left -= delta
	if _hats_left <= 0.0:
		_hats_left = 0.35
		for p: Dictionary in peers.values() + [{"node": _me}]:
			if p.get("node") != null and is_instance_valid(p.node) and p.node.visible:
				Wear.shade_at(p.node, place())


# Everyone a scene may show: their light follows its camera.
func figures() -> Array:
	var out: Array = [_me]
	for p: Dictionary in peers.values():
		out.append(p.get("node"))
	for one: Dictionary in friends.ones.values():
		out.append(one.node)
	return out.filter(func(n: Variant) -> bool: return n != null and is_instance_valid(n))


# Every body there is, on this machine.
func everybody() -> Array:
	var out := figures()
	for w: Dictionary in people.walkers:
		if w.node != null:
			out.append(w.node)
	return out + units.bodies()


func my_figure() -> Node3D:
	return _me


# People pass right in front of the player's camera: they are not drawn there.
func _clear_lens() -> void:
	var camera := get_viewport().get_camera_3d() if not scene_on() else null
	for node: Node3D in everybody():
		if node != _me and node.visible:
			node.make_way(camera, camera != player.camera or player.third_person)


func _move_figure(node: Node3D, speed: float, what: String, aims: bool, low: bool, down: bool) -> void:
	if down:
		node.play("down")
	elif aims:
		node.play("aim")
	elif speed > 0.4:
		node.go(speed)
	else:
		node.play(what if what != "" else "idle")
	var body: Node3D = node.get_child(0)
	body.scale.y = lerpf(body.scale.y, 0.68 if low and not down else 1.0, 0.25)


func _show_me(delta: float) -> void:
	var seen: bool = (player.third_person and player.camera.current and player.camera.position.z > 0.8) or scene_on() or ride != null and Car.KINDS[ride.kind].has("open") or downed.has(me()) or arms.selfie
	if not seen or arms.photo_mode() and not arms.selfie:
		if _me != null:
			_me.visible = false
		return
	var look := _look_of(my_name())
	if _me == null or _me_look != look:
		if _me != null:
			_me.queue_free()
		_me = _figure_for(my_name())
		_me_look = look
	_me.visible = true
	if ride != null:
		_me.play("drive" if seat == 0 else "sit")
		_me.global_transform = (ride.seat_place(seat, 0.55) as Transform3D).scaled_local(_me.scale)
	else:
		_me.global_position = player.global_position
		_me.rotation = Vector3(0, player.rotation.y + PI, 0)
		_move_figure(_me, Vector2(player.velocity.x, player.velocity.z).length() if player.process_mode != Node.PROCESS_MODE_DISABLED else 0.0, pose, arms.aiming, crouched, downed.has(me()))
	arms.hold(_me, arms.held if ride == null else "")
	_me.light(place(), 1.0, delta)


# Someone of the street, or a unit, says something: aloud for whoever stands near enough, and written over their head.
# pitch: of their syllables, for what has no recorded voice.
func speak_up(node: Node3D, voice: String, text: String, tone: float, pitch: float, height := 2.15) -> void:
	var far := node.global_position.distance_to(ear())
	var long := Voices.near(node, voice, text, tone, pitch) if not scene_on() and far < (Voices.REACH if Voices.recorded(voice, text) != "" else 12.0) else 0.0
	bubble(node, text, maxf(2.0 + text.length() * 0.05, long + 0.7), height)


func bubble(node: Node3D, text: String, seconds: float, height := 2.15) -> void:
	var old := node.get_node_or_null("Bubble")
	if old != null:
		old.free()
	var b := Label3D.new()
	b.name = "Bubble"
	b.text = text
	b.position.y = height
	b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b.font_size = 44
	b.pixel_size = 0.0028
	b.outline_size = 14
	b.width = 640.0
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	b.modulate = Color(1, 0.95, 0.85)
	node.add_child(b)
	for other: Node3D in get_tree().get_nodes_in_group("bubble"):  # two lines on top of each other: nobody reads either
		if other.global_position.distance_to(b.global_position) < 2.6:
			other.queue_free()
	b.add_to_group("bubble")
	get_tree().create_timer(seconds).timeout.connect(b.queue_free)


func _ping(who: String, at: Vector3) -> void:
	var mark_node := Label3D.new()
	mark_node.text = "%s\n!" % who
	mark_node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark_node.no_depth_test = true
	mark_node.fixed_size = true
	mark_node.pixel_size = 0.0012
	mark_node.font_size = 40
	mark_node.outline_size = 12
	mark_node.modulate = Color(1, 0.8, 0.25)
	add_child(mark_node)
	mark_node.global_position = at + Vector3.UP * 0.6
	Sound.play("phone_message", -8.0)
	get_tree().create_timer(5.0).timeout.connect(mark_node.queue_free)


# --- input ---

func _input(event: InputEvent) -> void:
	if ui == null or not Pad.note(event) or not ui.is_open() or get_viewport().gui_get_focus_owner() != null:
		return
	if event is InputEventJoypadButton and event.button_index in [Pad.BACK, Pad.MENU]:
		return
	if ui.focus_first():
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play:
		return
	if ui.playing() and ui.game_input(event):
		get_viewport().set_input_as_handled()
		return
	if scene_on():
		_scene_input(event)
		return
	if ride != null and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn_view(event.relative * player.mouse_sensitivity * Quality.look)
		return
	if event is InputEventMouseButton and not busy() and ride == null:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			arms.aim(event.pressed)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed and (arms.held != "" or arms.photo_mode()):
			arms.shoot()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			arms.next(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if event is InputEventJoypadMotion and not busy() and ride == null:
		arms.trigger(event)
		return
	if event is InputEventJoypadButton:
		if event.pressed and _pad_button(event.button_index):
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	var done := true
	if key == KEY_ESCAPE:
		back()
	elif ui.is_open() or ui.chat_open():
		if key in [KEY_TAB, KEY_P] and ui.is_phone():
			ui.close()
		else:
			done = false
	elif key == KEY_E:
		use()
	elif key in [KEY_TAB, KEY_P]:
		ui.open_phone()
	elif key == KEY_M:
		ui.open_phone("carte")
	elif key == KEY_K:
		unstick()
	elif key == KEY_G:
		ping_ahead()
	elif key in [KEY_ENTER, KEY_KP_ENTER]:
		open_chat()
	elif key == KEY_C or key == KEY_CTRL:
		crouch()
	elif key == KEY_H and ride != null:
		ask("horn", [ride.id])
	elif key == KEY_R and ride != null:
		next_radio()
	elif key >= KEY_1 and key <= KEY_4 and ride == null:
		arms.take(key - KEY_1)
	elif key == KEY_X and ride == null:
		ui.open_emotes()
	else:
		done = false
	if done:
		get_viewport().set_input_as_handled()


func _pad_button(button: int) -> bool:
	var open: bool = ui.is_open() or ui.chat_open()
	if button == Pad.MENU or button == Pad.BACK and open:
		back()
	elif open:
		return false
	elif button == Pad.USE:
		use()
	elif button == Pad.GALLERY:
		ui.open_phone()
	elif button == Pad.PING:
		if ride != null:
			ask("horn", [ride.id])
		else:
			ping_ahead()
	elif button == Pad.STUCK:
		unstick()
	elif button == Pad.BACK:
		crouch()
	elif button == Pad.NEXT:
		if ride != null:
			next_radio()
		else:
			arms.next(1)
	elif button == Pad.PREVIOUS:
		arms.next(-1)
	elif button == JOY_BUTTON_DPAD_UP:
		ui.open_emotes()
	else:
		return false
	return true


# During a scene: go on, or hold on to skip it all.
func _scene_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventJoypadMotion or not event.is_pressed() or event.is_echo():
		return
	var skip: bool = event is InputEventKey and event.physical_keycode == KEY_ESCAPE or event is InputEventJoypadButton and event.button_index == Pad.MENU
	if skip:
		skip_scene()
	elif not cutscene.hold and (event is InputEventMouseButton or event is InputEventKey and event.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER] or event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_A, Pad.USE]):
		ask("read", [cutscene.at])
		ui.line_read()
	get_viewport().set_input_as_handled()


func skip_scene() -> void:
	ask("skip", [])
	if not cutscene.id.begins_with("bluff:") and not cutscene.id.begins_with("control:"):
		ui.toast("Scène passée." if peers.size() < 2 else "Tu veux passer la scène : il faut que tout le monde le veuille.", "")


func use() -> void:
	if busy():
		return
	act = doings.interaction()
	if act.has("kind"):
		doings.use(act)


func crouch() -> void:
	if ride == null and not busy():
		crouched = not crouched


func back() -> void:
	if ui.chat_open():
		ui.close_chat()
		free_player()
	elif ui.is_open():
		ui.close()
	elif arms.photo_mode():
		arms.photo(false)
	else:
		open_pause()


func open_pause() -> void:
	ui.open_pause(_network_info(), alone(), _join_address())
	player.process_mode = Node.PROCESS_MODE_DISABLED


func open_chat() -> void:
	if ui.is_open() or alone():
		return
	ui.open_chat()
	player.process_mode = Node.PROCESS_MODE_DISABLED


func ping_ahead() -> void:
	if busy():
		return
	var cam := get_viewport().get_camera_3d()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 90.0, 1 | 16 | 32))
	if not hit.is_empty():
		ask("ping", [hit.position])


func _network_info() -> String:
	if alone():
		return "Partie solo."
	var names := ", ".join(peers.values().map(func(p: Dictionary) -> String: return p.name))
	if not is_host():
		return "Connecté à %s:%d.\nJoueurs : %s" % [Session.address, Session.port, names]
	var lines := ["Tu héberges la partie (port UDP %d). Joueurs : %s" % [Session.port, names]]
	if public_address != "":
		lines.append("Par Internet, tes amis rejoignent : %s:%d" % [public_address, Session.port])
	var lan := _lan()
	if not lan.is_empty():
		lines.append("Sur le même réseau (ou VPN de jeu) : %s" % ", ".join(lan))
	return "\n".join(lines)


func _lan() -> Array:
	return Array(IP.get_local_addresses()).filter(func(a: String) -> bool:
		return a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."))


func _join_address() -> String:
	if not is_host() or alone():
		return ""
	var lan := _lan()
	var host: String = public_address if public_address != "" else (lan[0] if not lan.is_empty() else "")
	return "" if host == "" else "%s:%d" % [host, Session.port]


func _notification(what: int) -> void:
	if ui == null or _leaving or not ready_to_play:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		save()
		if not ui.is_open() and not scene_on():
			open_pause()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()
