extends Node3D

const IDS := ["bonfie_waitress", "chiku_staff", "fexa_staff", "frenni_staff"]
const ROLES := ["accueil", "cuisine", "salle", "pause"]
const Sound := preload("res://scripts/sound.gd")
const Customer := preload("res://scripts/restaurant/customer.gd")
const SPEED := 2.0

var members := {}
var opened := true
var ready_dishes: Array[String] = []
var _restaurant: Node3D

func setup(restaurant: Node3D) -> void:
	_restaurant = restaurant
	for i in IDS.size():
		var id: String = IDS[i]
		var actor: Node3D = restaurant.spawner.spawn(id, Transform3D(Basis(Vector3.UP, PI), _home(ROLES[i], i)))
		if actor == null:
			push_error("Personnel indisponible : " + id)
			continue
		var label := Label3D.new()
		label.position.y = 2.2
		label.font_size = 32
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		actor.add_child(label)
		members[id] = {"node": actor, "role": ROLES[i], "label": label, "dish": "", "task": "", "path": [], "target": null, "item": ""}
		_status(members[id], ROLES[i].capitalize())

func assign(id: String, role: String) -> bool:
	if not members.has(id) or not role in ROLES:
		return false
	var member: Dictionary = members[id]
	_deposit(member)
	member.role = role
	member.task = ""
	member.path = []
	return true

func set_open(value: bool) -> void:
	opened = value
	for member: Dictionary in members.values():
		_deposit(member)
		member.task = ""
		member.path = []

func has_role(role: String) -> bool:
	return opened and members.values().any(func(m): return m.role == role)

func held_dishes() -> Array:
	var dishes: Array = ready_dishes.duplicate()
	for member: Dictionary in members.values():
		if member.dish != "":
			dishes.append(member.dish)
	return dishes

func step(delta: float) -> void:
	for i in IDS.size():
		if members.has(IDS[i]):
			_step_member(members[IDS[i]], i, delta)

func _step_member(m: Dictionary, index: int, delta: float) -> void:
	if not opened or m.role == "pause":
		if m.task != "pause":
			_deposit(m)
			_route(m, _home("pause", index), "pause")
		_walk(m, delta)
		_status(m, "Pause")
		return
	if m.task != "":
		var target: Node = m.target
		if m.task == "deliver" and (not is_instance_valid(target) or target.state != Customer.State.SEATED_WAITING):
			m.task = ""
			m.path = []
			return
		if not _walk(m, delta):
			return
		match m.task:
			"fetch":
				if is_instance_valid(target) and target.is_ready():
					m.dish = target.take()
			"cook":
				if is_instance_valid(target) and m.item in _restaurant.pending_orders():
					if target.start(m.item, _restaurant.model):
						Sound.play("cook_start")
			"deliver":
				if target.order == m.dish and target.serve(m.dish) > 0:
					m.dish = ""
					Sound.play("pay")
		m.task = ""
		m.path = []
		return
	if m.role == "cuisine":
		for station: Node3D in [_restaurant.map.oven, _restaurant.map.fountain]:
			if station.is_busy():
				continue
			for item: String in _restaurant.pending_orders():
				if item in station.items:
					m.target = station
					m.item = item
					_route(m, station.position + Vector3(0, 0, -0.9), "cook")
					_status(m, "Cuisine : " + _restaurant.model.MENU[item].name)
					return
	elif m.role == "salle":
		if m.dish != "":
			for client: Node3D in _restaurant.customers():
				if client.state == Customer.State.SEATED_WAITING and client.order == m.dish:
					m.target = client
					_route(m, client.position + Vector3(0, 0, 0.8), "deliver")
					_status(m, "Livraison : " + _restaurant.model.MENU[m.dish].name)
					return
			_deposit(m)
		for dish_index in ready_dishes.size():
			if _wanted(ready_dishes[dish_index]):
				m.dish = ready_dishes.pop_at(dish_index)
				return
		for station: Node3D in [_restaurant.map.oven, _restaurant.map.fountain]:
			if station.is_ready() and _wanted(station.cooking()):
				m.target = station
				_route(m, station.position + Vector3(0, 0, -0.9), "fetch")
				_status(m, "Recupere un plat")
				return
	var home := _home(m.role, index)
	if m.node.position.distance_to(home) > 0.1:
		_route(m, home, "home")
	_status(m, m.role.capitalize() + (" : plat en attente" if m.dish != "" else ""))

func _wanted(dish: String) -> bool:
	return _restaurant.customers().any(func(c): return c.state == Customer.State.SEATED_WAITING and c.order == dish)

func _deposit(m: Dictionary) -> void:
	if m.dish != "":
		ready_dishes.append(m.dish)
		m.dish = ""

func _home(role: String, index: int) -> Vector3:
	match role:
		"accueil": return Vector3(-1.5 + index * 0.9, 0, 2.5)
		"cuisine": return Vector3(-2.7 + index * 0.7, 0, 2.5)
		"salle": return Vector3(4.4, 0, 0.5 - index)
	return Vector3(-9 + index * 1.3, 0, -7)

func _route(m: Dictionary, destination: Vector3, task: String) -> void:
	var start: Vector3 = m.node.position
	m.path = []
	# Counter and kitchen are separated by a solid counter; use its clear right-hand aisle.
	if (start.z > 1.6) != (destination.z > 1.6):
		m.path.append(Vector3(4.4, 0, start.z))
		m.path.append(Vector3(4.4, 0, destination.z))
	m.path.append(destination)
	m.task = task

func _walk(m: Dictionary, delta: float) -> bool:
	var budget := SPEED * delta
	while not m.path.is_empty() and budget > 0:
		var target: Vector3 = m.path[0]
		var distance: float = m.node.position.distance_to(target)
		if distance <= budget + 0.03:
			m.node.position = m.path.pop_front()
			budget -= distance
		else:
			var direction: Vector3 = target - m.node.position
			m.node.position += direction.normalized() * budget
			m.node.rotation.y = atan2(direction.x, direction.z)
			budget = 0
	return m.path.is_empty()

func _status(m: Dictionary, text: String) -> void:
	m.label.text = _restaurant.get_node("/root/Catalog").get_entry(m.node.get_meta("catalog_id")).name + "\n" + text
