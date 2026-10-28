extends RefCounted
# Kitchen stations, the interactor (E key) and the restaurant map's route.

const Model := preload("res://scripts/restaurant/restaurant_model.gd")
const Seating := preload("res://scripts/restaurant/seating.gd")
const CustomerScript := preload("res://scripts/restaurant/customer.gd")
const StationScript := preload("res://scripts/restaurant/station.gd")
const InteractorScript := preload("res://scripts/restaurant/interactor.gd")
const MapScript := preload("res://scripts/restaurant/restaurant_map.gd")


func _oven() -> StaticBody3D:
	var s: StaticBody3D = StationScript.new()
	s.items = ["pizza", "fries"]
	return s


func _seated_customer(model) -> Node3D:
	var route := {"door": Vector3(0, 0, 4), "turnstile_in": Vector3(0, 0, 3), "counter": Vector3(0, 0, 2),
		"tables": [Vector3(0, 0, 0)], "turnstile_out": Vector3(1, 0, 3), "exit": Vector3(1, 0, 4)}
	var c: Node3D = CustomerScript.new()
	c.setup(route, Seating.new(1), model)
	for i in 100:
		c.step(0.1)
	return c


func test_station_cooks_then_ready() -> String:
	var m := Model.new()
	var s := _oven()
	if not s.start("pizza", m):
		s.free(); return "oven should accept pizza"
	s.tick(m.cook_time("pizza") + 0.1)
	var ready: bool = s.is_ready()
	var dish: String = s.take()
	var after: bool = s.is_ready()
	s.free()
	return "" if ready and dish == "pizza" and not after else "pizza should be ready then taken (ready=%s dish=%s)" % [ready, dish]


func test_station_refuses_unknown_item() -> String:
	var s := _oven()
	var ok: bool = s.start("cola", Model.new())
	s.free()
	return "" if not ok else "the oven cannot make cola"


func test_take_before_ready_returns_empty() -> String:
	var s := _oven()
	s.start("pizza", Model.new())
	s.tick(1.0)
	var dish: String = s.take()
	s.free()
	return "" if dish == "" else "nothing should be taken before it is ready"


func test_serving_without_dish_refused() -> String:
	var m := Model.new()
	var c := _seated_customer(m)
	var i: Node3D = InteractorScript.new()
	var msg: String = i.interact(c)
	var state: int = c.state
	c.free(); i.free()
	if state != CustomerScript.State.SEATED_WAITING:
		return "customer should still be waiting (state=%d)" % state
	return "" if msg.contains("rien à servir") else "expected 'rien à servir', got '%s'" % msg


func test_serving_wrong_dish_refused_and_kept() -> String:
	var m := Model.new()
	var c := _seated_customer(m)
	var i: Node3D = InteractorScript.new()
	var wrong := "cola" if c.order != "cola" else "pizza"
	i.carried = wrong
	var msg: String = i.interact(c)
	var kept: String = i.carried
	var money := m.money
	c.free(); i.free()
	if kept != wrong or money != 50.0:
		return "wrong dish must stay carried and nothing paid"
	return "" if msg.contains("pas sa commande") else "expected 'pas sa commande', got '%s'" % msg


func test_map_route_points_inside_building() -> String:
	var map: Node3D = MapScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(map)
	var r: Dictionary = map.route()
	var stations := map.find_children("*", "StaticBody3D", true, false).filter(func(n): return n.has_method("take"))
	map.free()
	var inside: Array = [r["turnstile_in"], r["turnstile_out"], r["counter"]] + r["tables"]
	for p in inside:
		if absf(p.x) > MapScript.HALF_WIDTH or absf(p.z) > MapScript.HALF_DEPTH:
			return "route point %s is outside the building" % p
	if r["door"].z <= MapScript.HALF_DEPTH or r["exit"].z <= MapScript.HALF_DEPTH:
		return "door and exit should be outside the front wall"
	if r["tables"].size() < 4:
		return "expected at least 4 tables, got %d" % r["tables"].size()
	return "" if stations.size() == 2 else "expected 2 kitchen stations (oven, fountain), got %d" % stations.size()
