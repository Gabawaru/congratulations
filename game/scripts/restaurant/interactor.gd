extends Node3D
# Restaurant-mode replacement for the sandbox tool, child of the player's camera. E on the aimed
# thing: a station cooks the next pending order it can make (or hands over the ready dish), a
# customer shows their order or is served the carried dish. interact() is callable in tests.

signal message(text: String)

const REACH := 4.0
const Model := preload("res://scripts/restaurant/restaurant_model.gd")
const Sound := preload("res://scripts/sound.gd")

var carried := ""
var model: RefCounted
# Returns the items still to be cooked (set by the restaurant).
var pending_orders: Callable = func() -> Array: return []


func interact(target: Node) -> String:
	var node := target
	while node != null and not (node.has_method("serve") or node.has_method("take")):
		node = node.get_parent()
	if node == null:
		return _say("")
	if node.has_method("serve"):
		return _customer(node)
	return _station(node)


func _customer(c: Node) -> String:
	var dish_name: String = Model.MENU.get(c.order, {}).get("name", c.order)
	if c.state != c.State.SEATED_WAITING:
		return _say("Commande : %s" % dish_name if c.order != "" else "Le client arrive")
	if carried == "":
		return _say("Tu n'as rien à servir (commande : %s)" % dish_name)
	if carried != c.order:
		return _say("Ce n'est pas sa commande (il veut : %s)" % dish_name)
	var paid: float = c.serve(carried)
	carried = ""
	Sound.play("pay")
	return _say("Servi : %s, +%.2f €" % [dish_name, paid])


func _station(s: Node) -> String:
	if s.is_ready():
		if carried != "":
			return _say("Tes mains sont pleines")
		carried = s.take()
		Sound.play("pickup")
		return _say("Tu portes : %s" % Model.MENU[carried]["name"])
	if s.is_busy():
		return _say("%s : %d %%" % [Model.MENU[s.cooking()]["name"], int(s.progress() * 100)])
	for item in pending_orders.call():
		if s.start(item, model):
			Sound.play("cook_start")
			return _say("En cuisson : %s" % Model.MENU[item]["name"])
	return _say("Aucune commande à préparer ici")


func _say(text: String) -> String:
	if text != "":
		message.emit(text)
	return text


func _aimed() -> Node:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var query := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * REACH)
	query.collide_with_areas = true
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var target := _aimed()
		if target:
			interact(target)
