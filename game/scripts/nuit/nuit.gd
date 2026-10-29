extends Node3D
# Nuit Blanche: the hub (Fnop Salon, where the rescued girls live) and the night basements (lost
# girl to bring back to the elevator, tokens, batteries, hunters that a flashlight stuns). Solo or
# co-op over ENet: the host is the server and runs the hunters, the girl and the save; every peer
# runs its own player and sends where it is. Scenes play only for the player who chose them, in a
# private room loaded far away (adult area); the hub and the basements never show one.

const Model := preload("res://scripts/nuit/nuit_model.gd")
const Session := preload("res://scripts/nuit/session.gd")
const WalkGrid := preload("res://scripts/nuit/walk_grid.gd")
const UiScript := preload("res://scripts/nuit/nuit_ui.gd")
const MapLoader := preload("res://scripts/map_loader.gd")
const SpawnerScript := preload("res://scripts/spawner.gd")
const Outfits := preload("res://scripts/outfits.gd")
const Sound := preload("res://scripts/sound.gd")

const HUB_MAP := "map_fnop_salon"
const ROOM_ORIGIN := Vector3(3000, 0, 0)
const CHAR_LAYER := 4  # girls, hunters, puppets: aimed at with E, never block the walk grid
const REACH := 2.2
const PICKUP := 1.3
const SIGHT := 16.0
const CATCH := 0.9
const PATROL_SPEED := 1.8
const GIRL_SPEED := 4.2
const LIGHT_RANGE := 14.0
const LIGHT_ANGLE := 0.25  # radians from the beam's axis
const STUN_TIME := 4.0
const LIGHT_TO_STUN := 0.9
const BATTERY_DRAIN := 1.6  # % per second
const BATTERY_PACK := 45.0
const STAMINA_DRAIN := 22.0
const STAMINA_REGEN := 14.0
const SEND_RATE := 1.0 / 20.0
const SAFE_DISTANCE := 15.0
const GRACE := 2.0

const HUNTER_ANIMS := {
	"endo": ["ROBOT WALKING edit", "ROBOT_QUIETO_edit", "ROBOT_DISTRAE1"],
	"dr_livesey": ["LIVwalkX", "LIVstandX", "LIVdistraccionX"],
	"padoru": ["PadoruWALK1", "PadoruSTAND1", "PadoruDANCE1x"],
}
const AVATAR := "avatar"
const AVATAR_ANIMS := ["PROTA WALK fachero2", "IDIOT IDLE1"]

@onready var player: CharacterBody3D = $Player

var model := Model.new()
var ui: CanvasLayer
var spawner: Node3D
var phase := "hub"
var floor_index := 0
var map: Node3D
var grid: RefCounted
var world_env: WorldEnvironment
var catalog: Node

# Peers: id -> {name, pos, yaw, pitch, light, node, label, beam, moved}
var peers := {}
var downed := {}  # peer id -> true
var _grace := {}  # peer id -> seconds of protection left after a revive

# Night (same on every peer, built from the host's layout)
var elevator := Vector3.ZERO
var tokens: Array = []  # {pos, node, taken}
var batteries: Array = []
var girl := {}  # {key, node, following (peer id), walk, idle}
var hunters: Array = []  # {model, node, pos, yaw, stun, lit, path, think, anim}
var found := 0
var _requested := {}  # pickups asked to the server (index keys), not asked twice

# Hub
var hub_girls := {}  # key -> node
var _dance_left := 0.0
var _hub_spawn := Vector3.ZERO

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
var _rng := RandomNumberGenerator.new()
var _run_speed := 8.0
var _night_ready := false
var _pending_progress := {}
var _leaving := false


func _ready() -> void:
	catalog = get_node("/root/Catalog")
	Session.from_args()
	model.set_catalog(catalog.entries())
	_rng.randomize()
	spawner = SpawnerScript.new()
	spawner.name = "Spawner"
	add_child(spawner)
	_run_speed = player.run_speed
	player.collision_layer = 2
	player.collision_mask = 1
	ui = UiScript.new()
	add_child(ui)
	ui.gift_requested.connect(func(key): ui.close(); _ask("gift", [key]))
	ui.outfit_requested.connect(_cycle_outfit)
	ui.moment_requested.connect(_start_moment)
	ui.floor_requested.connect(func(i): ui.close(); _ask("start", [i]))
	ui.closed.connect(func(): player.process_mode = Node.PROCESS_MODE_INHERIT)
	_build_environment()
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.server_disconnected.connect(func(): _quit_to_menu("L'hôte a quitté la partie."))
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, Session.player_name))
	multiplayer.connection_failed.connect(func(): _quit_to_menu("Connexion impossible à %s." % Session.address))
	if not _start_network():
		return
	if multiplayer.is_server():
		var error := model.load_file(Session.save_path)
		if error != "":
			ui.say(error, 10.0)
		peers[1] = _peer_entry(Session.player_name)
		_enter_hub()
	else:
		ui.say("Connexion à %s..." % Session.address, 10.0)


func _start_network() -> bool:
	if Session.mode == "solo":
		return true
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(Session.PORT, 4) if Session.mode == "host" else peer.create_client(Session.address, Session.PORT)
	if error != OK:
		_quit_to_menu("Réseau indisponible (port %d déjà pris ?)." % Session.PORT)
		return false
	multiplayer.multiplayer_peer = peer
	return true


func _quit_to_menu(text: String) -> void:
	if _leaving:
		return
	Session.message = text
	if Session.autotest:
		print("AUTOTEST FAIL: ", text)
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = null
	get_tree().change_scene_to_file.call_deferred("res://scenes/nuit_menu.tscn")


func _peer_entry(peer_name: String) -> Dictionary:
	return {"name": peer_name, "pos": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0, "light": false, "node": null, "label": null, "beam": null, "moved": 0.0}


# --- network: lobby ---

@rpc("any_peer", "reliable")
func _hello(peer_name: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	peers[id] = _peer_entry(peer_name.substr(0, 20).strip_edges() if peer_name.strip_edges() != "" else "Joueur %d" % id)
	_names.rpc(_peer_names())
	_roster.rpc_id(id, model.state)
	if phase == "night":
		_enter_night.rpc_id(id, floor_index, _layout())
		_catch_up.rpc_id(id, _night_progress())
	else:
		_enter_hub.rpc_id(id)
	ui.say("%s a rejoint la partie." % peers[id].name)


func _peer_names() -> Dictionary:
	var out := {}
	for id in peers:
		out[id] = peers[id].name
	return out


@rpc("authority", "call_local", "reliable")
func _names(names: Dictionary) -> void:
	for id in names:
		if not peers.has(id):
			peers[id] = _peer_entry(names[id])
		peers[id].name = names[id]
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
			girl.following = 0
		_check_wipe()


func _drop_peer(id: int) -> void:
	if not peers.has(id):
		return
	if peers[id].node:
		peers[id].node.queue_free()
	peers.erase(id)
	downed.erase(id)


@rpc("authority", "call_local", "reliable")
func _roster(state: Dictionary) -> void:
	model.state = Model.normalise(state) if Model.validate(state) else model.state
	for key in hub_girls:
		if model.is_rescued(key):
			var entry: Dictionary = catalog.get_entry(Model.GIRLS[key].hub)
			var label: String = model.state.girls[key].outfit
			if label != "" and hub_girls[key].get_meta("outfit", "") != label:
				Outfits.apply(hub_girls[key], entry, label)
	if phase == "hub":
		_spawn_hub_girls()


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
	p.moved = pos.distance_to(p.pos)
	p.pos = pos
	p.yaw = yaw
	p.pitch = pitch
	p.light = light
	_ensure_puppet(id)
	var node: Node3D = p.node
	if node:
		node.global_position = pos
		node.rotation = Vector3(-PI / 2 if downed.has(id) else 0.0, yaw + PI, 0.0)
		p.beam.visible = light
		p.beam.rotation.x = pitch
		_play(node, AVATAR_ANIMS[0] if p.moved > 0.02 else AVATAR_ANIMS[1])


func _ensure_puppet(id: int) -> void:
	if id == multiplayer.get_unique_id() or not peers.has(id) or peers[id].node != null:
		return
	var node: Node3D = spawner.spawn(AVATAR, Transform3D(Basis(), peers[id].pos))
	if node == null:
		node = Node3D.new()
		var mesh := MeshInstance3D.new()
		mesh.mesh = CapsuleMesh.new()
		mesh.position.y = 0.9
		node.add_child(mesh)
		spawner.add_child(node)
	_char_layer(node)
	var label := Label3D.new()
	label.text = peers[id].name
	label.position.y = 2.1
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	node.add_child(label)
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, 1.5, 0)
	beam.rotation.y = PI  # the avatar faces +Z; the beam looks along -Z
	beam.spot_range = LIGHT_RANGE + 6.0
	beam.spot_angle = 30.0
	beam.light_energy = 2.0
	beam.visible = false
	node.add_child(beam)
	node.set_meta("peer", id)
	peers[id].node = node
	peers[id].label = label
	peers[id].beam = beam


func _peer_pos(id: int) -> Vector3:
	if id == multiplayer.get_unique_id():
		return player.global_position
	return peers[id].pos if peers.has(id) else Vector3(INF, INF, INF)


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
		"escort":
			if phase == "night" and not girl.is_empty() and not downed.has(id) and at.distance_to(girl.node.global_position) < REACH + 1.0:
				_event.rpc("escort", [id])
		"revive":
			var target: int = args[0]
			if phase == "night" and downed.has(target) and not downed.has(id) and at.distance_to(_peer_pos(target)) < REACH + 1.0:
				_event.rpc("revive", [target, id])
		"elevator":
			if phase == "night" and not downed.has(id) and at.distance_to(elevator) < REACH + 1.5:
				var home: bool = not girl.is_empty() and girl.following != 0 and girl.node.global_position.distance_to(elevator) < 4.0
				_finish_night(home, not home)
		"start":
			var i: int = args[0]
			if phase == "hub" and id == 1 and i >= 0 and i <= model.state.deepest:
				_begin_night(i)
		"gift":
			var msg := model.gift(args[0])
			if msg != "":
				_broadcast_state()
				_tell.rpc_id(id, msg)
		"outfit":
			model.set_outfit(args[0], args[1])
			_broadcast_state()
		"seen":
			if not args[0] in model.state.seen:
				model.mark_seen(args[0])
				_broadcast_state()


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


# --- hub ---

@rpc("authority", "call_local", "reliable")
func _enter_hub() -> void:
	_end_moment()
	_clear_night()
	phase = "hub"
	downed.clear()
	ui.veil.visible = false
	player.process_mode = Node.PROCESS_MODE_INHERIT
	battery = 100.0
	stamina = 100.0
	_load_map(HUB_MAP)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_hub_spawn = MapLoader.spawn_point(map)
	grid = WalkGrid.build(get_world_3d().direct_space_state, _hub_spawn)
	elevator = _hub_spawn
	_elevator_sign("ASCENSEUR\nE : descendre")
	_place_player(_hub_spawn)
	hub_girls.clear()
	_spawn_hub_girls()
	_set_dark(false)
	Sound.music("music_gw")


func _spawn_hub_girls() -> void:
	if grid == null or grid.size() == 0:
		return
	var keys := Model.GIRLS.keys()
	for i in keys.size():
		var key: String = keys[i]
		if not model.is_rescued(key) or hub_girls.has(key):
			continue
		var entry: Dictionary = catalog.get_entry(Model.GIRLS[key].hub)
		# Same cell on every peer: the flood fill visits cells in the same order everywhere.
		var cell: Vector3 = grid.points[(i * 97 + 31) % grid.size()]
		var node: Node3D = spawner.spawn(Model.GIRLS[key].hub, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), cell))
		if node == null:
			continue
		_char_layer(node)
		node.set_meta("girl", key)
		var label: String = model.state.girls[key].outfit
		if label != "":
			Outfits.apply(node, entry, label)
		hub_girls[key] = node
		var tag := Label3D.new()
		tag.text = Model.GIRLS[key].name
		tag.position.y = 2.15
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 36
		node.add_child(tag)
		_dance(key)


# Every few seconds each girl in the hub changes pose or dance (cosmetic, not synced).
func _dance(key: String) -> void:
	var entry: Dictionary = catalog.get_entry(Model.GIRLS[key].hub)
	var moves: Array = entry.get("animations", []).filter(func(a: String): return not ("WALK" in a.to_upper() or "SAD" in a.to_upper()))
	if not moves.is_empty():
		_play(hub_girls[key], moves.pick_random())


func _cycle_outfit(key: String) -> void:
	if not hub_girls.has(key):
		return
	var label := Outfits.cycle(hub_girls[key], catalog.get_entry(Model.GIRLS[key].hub))
	if label == "":
		ui.say("%s n'a qu'une tenue." % Model.GIRLS[key].name)
		return
	ui.say("Tenue : %s" % label, 2.0)
	_ask("outfit", [key, label])


# --- moments (local only, private room = adult area) ---

func _start_moment(scene_id: String, room: String) -> void:
	ui.close()
	if phase != "hub" or not model.is_unlocked(scene_id) or not Model.ROOMS.has(room):
		return
	_end_moment()
	var entry: Dictionary = catalog.get_entry(room)
	moment = MapLoader.build(entry["glb"])
	if moment == null:
		return
	moment.name = "Moment"
	moment.position = ROOM_ORIGIN
	add_child(moment)
	await get_tree().physics_frame
	await get_tree().physics_frame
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
	player.look_at(Vector3(spot.x, player.global_position.y, spot.z))
	player.head.rotation.x = -0.25
	_moment_anim = 0
	model.mark_seen(scene_id)
	_ask("seen", [scene_id])
	Sound.music("music_shc")
	ui.say(model.scene_name(scene_id), 3.0)


func _end_moment() -> void:
	if moment == null:
		return
	moment.queue_free()
	moment = null
	_moment_scene = null
	if phase == "hub":
		player.global_transform = _moment_back
		player.spawn_point = _hub_spawn
		Sound.music("music_gw")


func _next_moment_anim(step: int) -> void:
	if _moment_scene == null:
		return
	var anims: Array = catalog.get_entry(_moment_scene.get_meta("catalog_id")).get("animations", [])
	if anims.is_empty():
		return
	_moment_anim = posmod(_moment_anim + step, anims.size())
	_play(_moment_scene, anims[_moment_anim])


# --- night ---

func _begin_night(index: int) -> void:
	floor_index = index
	phase = "night"
	var layout := await _make_layout(index)
	_enter_night.rpc(index, layout)


# The host loads the basement, finds the walkable cells and places everything on them.
func _make_layout(index: int) -> Dictionary:
	var floor: Dictionary = Model.FLOORS[index]
	_load_map(floor.map)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var start := MapLoader.spawn_point(map)
	grid = WalkGrid.build(get_world_3d().direct_space_state, start)
	var layout := {"start": start, "tokens": [], "batteries": [], "hunters": [], "girl": "", "girl_pos": start}
	if grid.size() == 0:
		return layout
	var key: String = model.lost_girl(floor.pool, _rng)
	layout.girl = key
	var far: Vector3 = start
	for i in 40:  # the girl waits far from the elevator
		var p: Vector3 = grid.random_cell(_rng)
		if p.distance_to(start) > far.distance_to(start):
			far = p
	layout.girl_pos = far
	var taken: Array = [start, far]
	for i in floor.tokens:
		var p: Vector3 = grid.random_cell(_rng, taken, 3.0)
		taken.append(p)
		layout.tokens.append(p)
	for i in floor.batteries:
		var p: Vector3 = grid.random_cell(_rng, taken, 3.0)
		taken.append(p)
		layout.batteries.append(p)
	for i in floor.hunters:
		layout.hunters.append([Model.HUNTERS[i % Model.HUNTERS.size()], grid.random_cell(_rng, [start], SAFE_DISTANCE)])
	return layout


func _layout() -> Dictionary:
	return {"start": elevator, "tokens": tokens.map(func(t): return t.pos), "batteries": batteries.map(func(b): return b.pos),
		"hunters": hunters.map(func(h): return [h.model, h.pos]), "girl": girl.get("key", ""),
		"girl_pos": girl.node.global_position if not girl.is_empty() else elevator}


func _night_progress() -> Dictionary:
	return {"tokens": tokens.map(func(t): return t.taken), "batteries": batteries.map(func(b): return b.taken),
		"downed": downed.keys(), "following": girl.get("following", 0), "found": found}


@rpc("authority", "call_local", "reliable")
func _enter_night(index: int, layout: Dictionary) -> void:
	_end_moment()
	ui.close()
	floor_index = index
	phase = "night"
	_night_ready = false
	downed.clear()
	_grace.clear()
	found = 0
	_requested.clear()
	battery = 100.0
	stamina = 100.0
	var floor: Dictionary = Model.FLOORS[index]
	if not multiplayer.is_server():
		_clear_night()
		_load_map(floor.map)
		await get_tree().physics_frame
	else:
		_clear_night(false)
	elevator = layout.start
	_elevator_sign("ASCENSEUR\nE : remonter")
	for p: Vector3 in layout.tokens:
		tokens.append({"pos": p, "node": _pickup(p, Color(1.0, 0.85, 0.2)), "taken": false})
	for p: Vector3 in layout.batteries:
		batteries.append({"pos": p, "node": _pickup(p, Color(0.3, 1.0, 0.4)), "taken": false})
	for h: Array in layout.hunters:
		var node: Node3D = spawner.spawn(h[0], Transform3D(Basis(), h[1]))
		if node == null:
			continue
		_char_layer(node)
		var eyes := OmniLight3D.new()
		eyes.light_color = Color(1, 0.1, 0.05)
		eyes.omni_range = 3.0
		eyes.light_energy = 1.5
		eyes.position.y = 1.6
		node.add_child(eyes)
		hunters.append({"model": h[0], "node": node, "pos": h[1], "yaw": 0.0, "stun": 0.0, "lit": 0.0, "path": [], "think": 0.0, "anim": 1})
	if layout.girl != "":
		var pool: String = floor.pool
		var id: String = Model.GIRLS[layout.girl][pool]
		var node: Node3D = spawner.spawn(id, Transform3D(Basis(), layout.girl_pos))
		if node:
			_char_layer(node)
			node.set_meta("girl", layout.girl)
			var anims: Array = catalog.get_entry(id).get("animations", [])
			var idle: String = "SAD_Idle" if "SAD_Idle" in anims else catalog.get_entry(id).get("idle", "")
			girl = {"key": layout.girl, "node": node, "following": 0, "walk": "CHIKU_SAD_WALK" if "CHIKU_SAD_WALK" in anims else idle, "idle": idle, "path": [], "think": 0.0}
			_play(node, idle)
			var help := Label3D.new()
			help.text = "%s\nE : « Suis-moi ! »" % Model.GIRLS[layout.girl].name
			help.position.y = 2.2
			help.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			help.font_size = 36
			help.name = "Help"
			node.add_child(help)
	_place_player(elevator + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)))
	_set_dark(true, floor.dark)
	Sound.music("ambient_gw")
	Sound.play("turnstile")
	ui.say("%s — retrouve %s et ramène-la à l'ascenseur." % [floor.name, Model.GIRLS[layout.girl].name if layout.girl != "" else "la fille"], 6.0)
	_night_ready = true
	if not _pending_progress.is_empty():
		_catch_up(_pending_progress)
		_pending_progress = {}


@rpc("authority", "call_remote", "reliable")
func _catch_up(progress: Dictionary) -> void:
	if not _night_ready:  # the basement is still loading: applied at the end of _enter_night
		_pending_progress = progress
		return
	for i in progress.tokens.size():
		if progress.tokens[i]:
			_take(tokens, i)
	for i in progress.batteries.size():
		if progress.batteries[i]:
			_take(batteries, i)
	for id in progress.downed:
		downed[id] = true
	if not girl.is_empty():
		girl.following = progress.following
	found = progress.found


func _pickup(p: Vector3, color: Color) -> Node3D:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.18
	shape.bottom_radius = 0.18
	shape.height = 0.05
	mesh.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # visible in the dark
	mat.albedo_color = color
	mesh.material_override = mat
	mesh.rotation.x = PI / 2
	mesh.position = p + Vector3.UP * 0.8
	add_child(mesh)
	return mesh


func _take(list: Array, i: int) -> void:
	if i < list.size() and not list[i].taken:
		list[i].taken = true
		list[i].node.visible = false


@rpc("authority", "call_local", "reliable")
func _event(kind: String, args: Array) -> void:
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
		"escort":
			if not girl.is_empty():
				girl.following = args[0]
				var help: Label3D = girl.node.get_node_or_null("Help")
				if help:
					help.text = Model.GIRLS[girl.key].name
				ui.say("%s te suit. Direction l'ascenseur !" % Model.GIRLS[girl.key].name, 3.0)
		"downed":
			downed[args[0]] = true
			if not girl.is_empty() and girl.following == args[0]:
				girl.following = 0
			if args[0] == me:
				player.process_mode = Node.PROCESS_MODE_DISABLED
				player.flashlight.visible = false
				ui.veil.visible = true
				Sound.play("door_angry")
				ui.say("À terre ! Un pote peut te relever (E)." if peers.size() > 1 else "Attrapé !", 5.0)
		"revive":
			downed.erase(args[0])
			_grace[args[0]] = GRACE
			if args[0] == me:
				player.process_mode = Node.PROCESS_MODE_INHERIT
				ui.veil.visible = false
				ui.say("%s t'a relevé !" % peers.get(args[1], {}).get("name", "Un pote"), 3.0)


func _finish_night(success: bool, fled: bool) -> void:
	if phase != "night":
		return
	var text := model.end_night(floor_index, girl.get("key", "bonfie"), found, success, fled)
	phase = "hub"
	_broadcast_state()
	_tell.rpc(text)
	if Session.autotest:
		print("AUTOTEST night ended: ", text)
	_enter_hub.rpc()


func _check_wipe() -> void:
	if phase == "night" and not peers.is_empty() and peers.keys().all(func(id): return downed.has(id)):
		_finish_night(false, false)


func _clear_night(free_map := true) -> void:
	for t in tokens + batteries:
		t.node.queue_free()
	tokens.clear()
	batteries.clear()
	for h in hunters:
		h.node.queue_free()
	hunters.clear()
	if not girl.is_empty():
		girl.node.queue_free()
	girl = {}
	for key in hub_girls:
		hub_girls[key].queue_free()
	hub_girls.clear()
	_night_ready = false
	if free_map and map != null:
		remove_child(map)
		map.queue_free()
		map = null
		grid = null


# --- every frame ---

func _physics_process(delta: float) -> void:
	_local_player(delta)
	if multiplayer.is_server() and phase == "night":
		_simulate(delta)
	_dance_left -= delta
	if _dance_left <= 0.0 and phase == "hub":
		_dance_left = 12.0
		for key in hub_girls:
			if _rng.randf() < 0.5:
				_dance(key)
	if Session.autotest:
		_autotest(delta)


func _local_player(delta: float) -> void:
	var me := multiplayer.get_unique_id()
	_retreat_armed = maxf(0.0, _retreat_armed - delta)
	if player.flashlight.visible:
		battery = maxf(0.0, battery - BATTERY_DRAIN * delta * (1.0 if phase == "night" else 0.0))
		if battery <= 0.0:
			player.flashlight.visible = false
			ui.say("Plus de pile !", 2.0)
	var moving := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1
	if phase == "night" and moving and Input.is_action_pressed("run") and not _exhausted:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		_exhausted = stamina <= 0.0
	else:
		stamina = minf(100.0, stamina + STAMINA_REGEN * delta)
		if stamina > 30.0:
			_exhausted = false
	player.run_speed = player.walk_speed if _exhausted else _run_speed
	if phase == "night" and not downed.has(me):
		for i in tokens.size():
			if not tokens[i].taken and not _requested.has("t%d" % i) and player.global_position.distance_to(tokens[i].pos) < PICKUP:
				_requested["t%d" % i] = true
				_ask("take", [i])
		for i in batteries.size():
			if not batteries[i].taken and not _requested.has("b%d" % i) and player.global_position.distance_to(batteries[i].pos) < PICKUP:
				_requested["b%d" % i] = true
				_ask("battery", [i])
	_send_left -= delta
	if _send_left <= 0.0 and _online() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_send_left = SEND_RATE
		_p.rpc(player.global_position, player.rotation.y, player.head.rotation.x, player.flashlight.visible)
	_update_hud()


func _update_hud() -> void:
	var who := ", ".join(peers.values().map(func(p): return p.name))
	if moment != null:
		ui.status.text = "Moment intime  |  clic / molette : animation suivante  |  E : revenir au Salon"
		ui.help.text = ""
	elif phase == "hub":
		ui.status.text = "Salon  |  Jetons : %d  |  Filles sauvées : %d/%d  |  Scènes : %d/%d  |  Joueurs : %s" % [
			model.state.tokens, model.rescued_count(), Model.GIRLS.size(), model.unlocked_count(), model.all_scenes().size(), who]
		ui.help.text = "E : parler / ascenseur   Tab : galerie   F : lampe   V : vue   Maj : courir"
	else:
		var floor: Dictionary = Model.FLOORS[floor_index]
		var g := "—"
		if not girl.is_empty():
			g = "%s %s" % [Model.GIRLS[girl.key].name, "te suit" if girl.following != 0 else "est perdue"]
		ui.status.text = "%s  |  Jetons : %d/%d  |  %s  |  Pile : %d %%  |  Endurance : %d" % [
			floor.name, found, tokens.size(), g, battery, stamina]
		ui.help.text = "F : lampe (éblouit les traqueurs)   E : fille / relever / ascenseur   Maj : courir"


# --- host simulation of the basement ---

var _world_left := 0.0


func _simulate(delta: float) -> void:
	if grid == null or grid.size() == 0:
		return
	var floor: Dictionary = Model.FLOORS[floor_index]
	for id in _grace.keys():
		_grace[id] -= delta
		if _grace[id] <= 0.0:
			_grace.erase(id)
	var space := get_world_3d().direct_space_state
	for h: Dictionary in hunters:
		_hunter(h, delta, floor.speed, space)
		if phase != "night":  # everyone was caught: the night is over and cleared
			return
	_girl_step(delta)
	_world_left -= delta
	if _world_left <= 0.0:
		_world_left = 1.0 / 15.0
		var states := []
		for h: Dictionary in hunters:
			states.append([h.pos, h.yaw, h.anim])
		var g := []
		if not girl.is_empty():
			g = [girl.node.global_position, girl.node.rotation.y, girl.following]
		_w.rpc(states, g)


func _alive_peers() -> Array:
	return peers.keys().filter(func(id): return not downed.has(id))


func _sees(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return space.intersect_ray(q).is_empty()


func _hunter(h: Dictionary, delta: float, chase_speed: float, space: PhysicsDirectSpaceState3D) -> void:
	# The flashlight: a beam held on it for LIGHT_TO_STUN seconds stuns it, then it flees.
	var lit := false
	for id in _alive_peers():
		var light: Array = _peer_light(id)
		if not light[0]:
			continue
		var to: Vector3 = h.pos + Vector3.UP * 1.2 - light[1]
		if to.length() < LIGHT_RANGE and (light[2] as Vector3).angle_to(to) < LIGHT_ANGLE and _sees(space, light[1], h.pos + Vector3.UP * 1.2):
			lit = true
	if h.stun > 0.0:
		h.stun -= delta
		h.anim = 2
		if h.stun <= 0.0:
			h.path = grid.path(h.pos, grid.random_cell(_rng, [h.pos], 10.0))
		return
	h.lit = h.lit + delta if lit else maxf(0.0, h.lit - delta)
	if h.lit >= LIGHT_TO_STUN:
		h.stun = STUN_TIME
		h.lit = 0.0
		h.path = []
		return
	var target := 0
	var best := SIGHT
	for id in _alive_peers():
		var p := _peer_pos(id)
		var d: float = p.distance_to(h.pos)
		if d < best and _sees(space, h.pos + Vector3.UP * 1.5, p + Vector3.UP * 1.3):
			best = d
			target = id
	var speed := PATROL_SPEED
	h.think -= delta
	if target != 0:
		speed = chase_speed
		if h.think <= 0.0:
			h.think = 0.35
			h.path = grid.path(h.pos, _peer_pos(target))
			h.path.append(_peer_pos(target))
	elif h.path.is_empty():
		h.path = grid.path(h.pos, grid.random_cell(_rng))
	h.pos = _walk(h, speed * delta)
	h.anim = 0 if not h.path.is_empty() else 1
	for id in _alive_peers():
		var p := _peer_pos(id)
		if not _grace.has(id) and Vector2(p.x - h.pos.x, p.z - h.pos.z).length() < CATCH and absf(p.y - h.pos.y) < 1.5:
			_event.rpc("downed", [id])
			_check_wipe()
			if phase != "night":
				return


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


func _girl_step(delta: float) -> void:
	if girl.is_empty() or girl.following == 0:
		return
	var node: Node3D = girl.node
	var target := _peer_pos(girl.following)
	var w := {"pos": node.global_position, "yaw": node.rotation.y, "path": girl.path}
	girl.think -= delta
	if girl.think <= 0.0:
		girl.think = 0.4
		w.path = grid.path(node.global_position, target)
	if node.global_position.distance_to(target) > 1.6:
		node.global_position = _walk(w, GIRL_SPEED * delta)
		node.rotation.y = w.yaw
		_play(node, girl.walk)
	else:
		_play(node, girl.idle)
	girl.path = w.path


@rpc("authority", "call_remote", "unreliable_ordered")
func _w(states: Array, g: Array) -> void:
	for i in mini(states.size(), hunters.size()):
		var h: Dictionary = hunters[i]
		h.pos = states[i][0]
		h.yaw = states[i][1]
		h.anim = states[i][2]
	if not g.is_empty() and not girl.is_empty():
		var moved: float = girl.node.global_position.distance_to(g[0])
		girl.node.global_position = g[0]
		girl.node.rotation.y = g[1]
		girl.following = g[2]
		_play(girl.node, girl.walk if moved > 0.01 else girl.idle)
	_autotest_seen = true


func _process(_delta: float) -> void:
	for h: Dictionary in hunters:
		h.node.global_position = h.pos
		h.node.rotation.y = h.yaw
		_play(h.node, HUNTER_ANIMS[h.model][h.anim])
	for id in peers:
		if peers[id].node:
			peers[id].node.rotation.x = -PI / 2 if downed.has(id) else 0.0


# --- input ---

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		if moment != null and event is InputEventMouseButton and event.pressed:
			if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_DOWN]:
				_next_moment_anim(1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_next_moment_anim(-1)
		return
	var key: int = event.physical_keycode
	if key == KEY_ESCAPE and ui.is_open():
		ui.close()
		get_viewport().set_input_as_handled()
	elif key == KEY_TAB and phase == "hub" and moment == null:
		if ui.is_open():
			ui.close()
		else:
			ui.open_gallery(model)
			player.process_mode = Node.PROCESS_MODE_DISABLED
		get_viewport().set_input_as_handled()
	elif key == KEY_E and not ui.is_open():
		_use()
		get_viewport().set_input_as_handled()


func _use() -> void:
	var me := multiplayer.get_unique_id()
	if moment != null:
		_end_moment()
		return
	if downed.has(me):
		return
	var at := player.global_position
	if phase == "hub":
		var aimed := _aimed()
		if aimed != null and aimed.has_meta("girl"):
			var key: String = aimed.get_meta("girl")
			ui.open_girl(key, model, Model.GIRLS[key].lines.pick_random())
			player.process_mode = Node.PROCESS_MODE_DISABLED
		elif at.distance_to(elevator) < REACH + 1.0:
			ui.open_floors(model, multiplayer.is_server())
			player.process_mode = Node.PROCESS_MODE_DISABLED
		return
	for id in downed:
		if id != me and at.distance_to(_peer_pos(id)) < REACH:
			_ask("revive", [id])
			return
	if not girl.is_empty() and girl.following != me and at.distance_to(girl.node.global_position) < REACH:
		_ask("escort", [])
		return
	if at.distance_to(elevator) < REACH + 1.0:
		var home: bool = not girl.is_empty() and girl.following != 0 and girl.node.global_position.distance_to(elevator) < 4.0
		if home or _retreat_armed > 0.0:
			_ask("elevator", [])
		else:
			_retreat_armed = 3.0
			ui.say("Remonter sans elle ? Les jetons sont gardés. E encore pour confirmer.", 3.0)


# The character the camera looks at (layer CHAR_LAYER), within 4 m.
func _aimed() -> Node:
	var from: Vector3 = player.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - player.camera.global_basis.z * 4.0, CHAR_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	var node: Node = hit.collider
	while node != null and not node.has_meta("girl") and node != self:
		node = node.get_parent()
	return node if node != self else null


# --- helpers ---

func _load_map(id: String) -> void:
	if map != null:
		remove_child(map)
		map.queue_free()
	map = MapLoader.build(catalog.get_entry(id)["glb"])
	map.name = "Map"
	add_child(map)


func _place_player(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.spawn_point = at
	player.respawn_y = at.y - 30.0
	player.fly_enabled = false


func _elevator_sign(text: String) -> void:
	var old := get_node_or_null("ElevatorSign")
	if old:
		old.free()
	var sign := Label3D.new()
	sign.name = "ElevatorSign"
	sign.text = text
	sign.position = elevator + Vector3.UP * 2.4
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 48
	sign.outline_size = 12
	sign.pixel_size = 0.007
	sign.modulate = Color(1, 0.9, 0.5)
	add_child(sign)


func _char_layer(node: Node) -> void:
	for body: StaticBody3D in node.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = CHAR_LAYER
		body.collision_mask = 0


func _play(node: Node3D, anim: String) -> void:
	var players := node.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var ap: AnimationPlayer = players[0]
	if ap.has_animation(anim) and ap.current_animation != anim:
		ap.play(anim, 0.25)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _set_dark(dark: bool, ambient := 0.1) -> void:
	var env := world_env.environment
	env.background_color = Color(0.01, 0.01, 0.015) if dark else Color(0.12, 0.1, 0.14)
	env.ambient_light_color = Color(0.55, 0.5, 0.7) if dark else Color(1, 0.95, 0.9)
	env.ambient_light_energy = ambient * 3.0 if dark else 0.6
	env.fog_enabled = dark
	env.fog_light_color = Color(0.02, 0.02, 0.03)
	env.fog_density = 0.04


# --- network self-test (--nuit-autotest): the host starts a night as soon as someone joins;
# the client checks it got the night, the host's puppet and the hunters' stream, then both quit.

func _autotest(delta: float) -> void:
	_autotest_left -= delta
	if _autotest_left <= 0.0:
		print("AUTOTEST FAIL: timeout (phase %s, peers %d)" % [phase, peers.size()])
		get_tree().quit(1)
	if multiplayer.is_server():
		if phase == "hub" and grid != null and peers.size() > 1:
			_ask("start", [0])
	elif not _leaving and phase == "night" and _autotest_seen and peers.has(1) and peers[1].node != null and hunters.size() > 0 and tokens.size() > 0:
		print("AUTOTEST OK: client in %s, %d hunters, %d tokens, girl %s, sees %s" % [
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
