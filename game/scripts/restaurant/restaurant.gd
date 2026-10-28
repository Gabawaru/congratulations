extends Node3D
# Restaurant game mode: wires the model, the map, customers, Bonfie behind the counter, the
# player's interactor, the HUD and the tablet. advance(delta) drives everything (customers,
# stations, clock) so a whole day can be simulated in tests with simulate_day().

signal day_summary(stats: Dictionary)

const Model := preload("res://scripts/restaurant/restaurant_model.gd")
const Seating := preload("res://scripts/restaurant/seating.gd")
const CustomerScript := preload("res://scripts/restaurant/customer.gd")
const TabletScript := preload("res://scripts/restaurant/tablet.gd")
const Sound := preload("res://scripts/sound.gd")
const StaffScript := preload("res://scripts/restaurant/staff.gd")
const Progress := preload("res://scripts/restaurant/progress.gd")

@export var save_path := "user://restaurant-patron.json"
var save_error := ""
var _save_blocked := false
var _save_left := 30.0

const SPAWN_INTERVAL := 20.0
const BUSY_SPAWN_INTERVAL := 10.0
const OPENING_HOUR := 11.0
const CLOSING_HOUR := 23.0
const STAFF_ID := "bonfie_waitress"
const GREETING := "SALUDO Bonfie edit"
const TABLET_KEY := KEY_TAB

@onready var map: Node3D = $Map
@onready var player: CharacterBody3D = $Player
@onready var spawner: Node3D = $Spawner

var model := Model.new()
var seating: RefCounted
var rng := RandomNumberGenerator.new()
var tablet: Control

var _customers_root: Node3D
var _spawn_left := 2.0
var _staff: Node3D
var staff: Node3D
var _hud_status: Label
var _hud_message: Label
var _summary: Label
var _was_ready := {}


func _ready() -> void:
	seating = Seating.new(model.table_count())
	_customers_root = Node3D.new()
	_customers_root.name = "Customers"
	add_child(_customers_root)
	_build_environment()
	staff = StaffScript.new()
	add_child(staff)
	staff.setup(self)
	_staff = staff.members.get(STAFF_ID, {}).get("node")
	player.interactor.model = model
	player.interactor.pending_orders = pending_orders
	model.day_ended.connect(_on_day_ended)
	_build_hud()
	_load_progress()
	Sound.music("music_restaurant")


func customers() -> Array:
	return _customers_root.get_children().filter(func(c): return c.state != CustomerScript.State.GONE)


# Orders still to be cooked: what customers want, minus what is cooking, ready or carried.
func pending_orders() -> Array:
	var wanted := []
	for c in customers():
		if c.order != "" and c.state in [CustomerScript.State.QUEUING, CustomerScript.State.ORDERED,
				CustomerScript.State.SEATED_WAITING]:
			wanted.append(c.order)
	for s in [map.oven, map.fountain]:
		if s.is_busy():
			wanted.erase(s.cooking())
	wanted.erase(player.interactor.carried)
	for dish: String in staff.held_dishes():
		wanted.erase(dish)
	return wanted


func advance(delta: float) -> void:
	if staff.opened:
		model.tick(delta)
	for s in [map.oven, map.fountain]:
		s.tick(delta)
		if s.is_ready() and not _was_ready.get(s, false):
			Sound.play("cook_done")
		_was_ready[s] = s.is_ready()
	if staff.opened and not model.is_day_over():
		_spawn_left -= delta
		if _spawn_left <= 0.0:
			_spawn_customer()
			_spawn_left = BUSY_SPAWN_INTERVAL if model.table_count() > Model.BASE_TABLES else SPAWN_INTERVAL
	for c in _customers_root.get_children():
		c.reception_available = staff.has_role("accueil")
		c.step(delta)
		if c.state == CustomerScript.State.GONE:
			c.queue_free()
	staff.step(delta)
	_save_left -= delta
	if _save_left <= 0:
		save_progress()
		_save_left = 30.0
	_update_hud()


func simulate_day(bot := true) -> void:
	var dt := 0.1
	var steps := int((Model.DAY_LENGTH + 90.0) / dt)
	for i in steps:
		if bot:
			_bot_step()
		advance(dt)


func _physics_process(delta: float) -> void:
	advance(delta)


# _input, not _unhandled_input: with a tablet field focused, the GUI uses Tab for focus
# navigation and would swallow the key, leaving the tablet impossible to close.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.physical_keycode == TABLET_KEY or (event.physical_keycode == KEY_ESCAPE and tablet.visible):
		tablet.toggle()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER] and model.is_day_over():
		_start_new_day()
		get_viewport().set_input_as_handled()


func _start_new_day() -> void:
	model.start_new_day()
	staff.set_open(true)
	_spawn_left = 2.0
	_summary.visible = false
	save_progress()


# Test bot: cooks whatever is pending and serves every ready dish to the customer who wants it.
func _bot_step() -> void:
	var hand: Node3D = player.interactor
	for s in [map.oven, map.fountain]:
		if hand.carried == "" and s.is_ready():
			hand.interact(s)
		elif not s.is_busy():
			hand.interact(s)
	if hand.carried != "":
		for c in customers():
			if c.state == CustomerScript.State.SEATED_WAITING and c.order == hand.carried:
				hand.interact(c)
				break


func _spawn_customer() -> void:
	var c: Node3D = CustomerScript.new()
	c.rng.seed = rng.randi()
	c.setup(map.route(), seating, model)
	c.ordered.connect(_on_ordered)
	c.turnstile.connect(func(_c): Sound.play("turnstile", -4.0))
	c.stormed_out.connect(func(_c): Sound.play("door_angry"))
	_dress(c)
	_customers_root.add_child(c)
	Sound.play("door_in", -6.0)


# Placeholder look until real customer models exist: an adult-sized capsule (1.75 m) in a random
# diner colour, aimable by the interactor, with the order shown above the head.
func _dress(c: Node3D) -> void:
	var body := StaticBody3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.75
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.875
	body.add_child(col)
	c.add_child(body)
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.3
	mesh.height = 1.75
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_hsv(rng.randf(), 0.5, 0.85)
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position.y = 0.875
	c.add_child(mi)
	var bubble := Label3D.new()
	bubble.name = "Bubble"
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.position.y = 2.1
	bubble.font_size = 36
	c.add_child(bubble)


func _on_ordered(c: Node3D) -> void:
	Sound.play("order")
	var bubble: Label3D = c.get_node_or_null("Bubble")
	if bubble:
		bubble.text = Model.MENU[c.order]["name"]
	if _staff:
		var players := _staff.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty() and players[0].has_animation(GREETING):
			players[0].stop()
			players[0].play(GREETING)


func _on_day_ended(stats: Dictionary) -> void:
	Sound.play("day_end")
	staff.set_open(false)
	for c in customers():
		c.leave()
	if _summary:
		_summary.text = "Fin du service\nServis : %d — Partis fâchés : %d — Gagné : %.2f €\n\nEntrée : journée suivante" % [
			stats["served"], stats["left_angry"], stats["earned"]]
		_summary.visible = true
	day_summary.emit(stats)
	save_progress()


func _on_upgrade(id: String) -> void:
	if id == "table":
		seating.resize(model.table_count())
		map.set_table_count(model.table_count())
	save_progress()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.48, 0.45)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 20, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	_hud_status = Label.new()
	_hud_status.position = Vector2(16, 16)
	hud.add_child(_hud_status)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	hud.add_child(crosshair)
	_hud_message = Label.new()
	_hud_message.text = "E : interagir (client, four, fontaine)  |  Tab : tablette  |  F : lampe  |  V : vue"
	_hud_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hud_message.position.y -= 48
	hud.add_child(_hud_message)
	player.interactor.message.connect(func(text): _hud_message.text = text)
	_summary = Label.new()
	_summary.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary.visible = false
	hud.add_child(_summary)
	tablet = TabletScript.new()
	tablet.model = model
	tablet.restaurant = self
	tablet.visible = false
	tablet.upgrade_bought.connect(_on_upgrade)
	hud.add_child(tablet)
	_update_hud()


func _update_hud() -> void:
	if _hud_status == null:
		return
	var hours := OPENING_HOUR + (CLOSING_HOUR - OPENING_HOUR) * minf(model.day_time / Model.DAY_LENGTH, 1.0)
	_hud_status.text = "%s — %02d:%02d  —  Caisse : %.2f €  —  Clients : %d" % [
		"OUVERT" if staff.opened else "FERMÉ", int(hours), int(fmod(hours, 1.0) * 60.0), model.money, customers().size()]

func set_restaurant_open(value: bool) -> void:
	if value and model.is_day_over():
		_start_new_day()
	staff.set_open(value)
	if not value:
		for client: Node in customers():
			client.leave()
	_update_hud()
	save_progress()

func assign_staff(id: String, role: String) -> bool:
	if not staff.assign(id, role):
		return false
	save_progress()
	return true

func save_progress() -> void:
	if save_path == "" or _save_blocked or staff == null:
		return
	var roles := {}
	for id: String in staff.members:
		roles[id] = staff.members[id].role
	save_error = Progress.write(save_path, {"version": 1, "opened": staff.opened, "roles": roles,
		"money": model.money, "prices": model.prices, "upgrades": model._upgrades})
	if tablet:
		tablet.refresh()

func _load_progress() -> void:
	if save_path == "":
		return
	var result := Progress.read(save_path)
	if not result.ok:
		_save_blocked = true
		save_error = result.error
	else:
		var state: Dictionary = result.state
		if not state.is_empty():
			model.money = state.money
			model.prices = state.prices.duplicate()
			model._upgrades = state.upgrades.duplicate()
			for id: String in state.roles:
				staff.assign(id, state.roles[id])
			staff.set_open(state.opened)
			_on_upgrade("table")
	tablet.refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_progress()
