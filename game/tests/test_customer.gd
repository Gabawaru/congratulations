extends RefCounted
# Customer: route through the turnstiles, ordering, seating, queueing, paying, patience.

const Model := preload("res://scripts/restaurant/restaurant_model.gd")
const Seating := preload("res://scripts/restaurant/seating.gd")
const CustomerScript := preload("res://scripts/restaurant/customer.gd")

const ROUTE := {
	"door": Vector3(0, 0, 10), "turnstile_in": Vector3(-2, 0, 4), "counter": Vector3(-2, 0, 2),
	"tables": [Vector3(-4, 0, -2), Vector3(4, 0, -2)], "turnstile_out": Vector3(2, 0, 4), "exit": Vector3(0, 0, 12),
}


func _customer(tables: int) -> Array:
	var model := Model.new()
	var seating := Seating.new(tables)
	var c: Node3D = CustomerScript.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	c.rng = rng
	c.setup(ROUTE, seating, model)
	return [c, seating, model]


func _run(c: Node3D, seconds: float) -> void:
	for i in int(seconds / 0.1):
		c.step(0.1)


func test_walks_through_turnstile_to_counter() -> String:
	var s := _customer(2)
	var c: Node3D = s[0]
	var passed_turnstile := false
	for i in 120:
		c.step(0.1)
		if c.position.distance_to(ROUTE["turnstile_in"]) < 0.3:
			passed_turnstile = true
		if c.state != CustomerScript.State.ENTERING:
			break
	var order: String = c.order
	c.free()
	var ok: bool = passed_turnstile and order in Model.MENU
	return "" if ok else "customer should pass the entry turnstile and order at the counter (order '%s')" % order


func test_orders_and_takes_table() -> String:
	var s := _customer(2)
	var c: Node3D = s[0]
	_run(c, 25.0)
	var state: int = c.state
	var free: int = s[1].free_count()
	c.free()
	if state != CustomerScript.State.SEATED_WAITING:
		return "customer should be seated and waiting, state=%d" % state
	return "" if free == 1 else "one table should be taken, %d free" % free


func test_waits_in_queue_when_tables_full() -> String:
	var s := _customer(0)
	var c: Node3D = s[0]
	_run(c, 20.0)
	var state: int = c.state
	var at_counter: bool = c.position.distance_to(ROUTE["counter"]) < 0.3
	c.free()
	return "" if state == CustomerScript.State.QUEUING and at_counter else "no free table: customer should queue at the counter (state=%d)" % state


func test_serve_right_item_pays_and_frees_table_on_exit() -> String:
	var s := _customer(1)
	var c: Node3D = s[0]
	var left := []
	c.left.connect(func(who): left.append(who))
	_run(c, 25.0)
	var paid: float = c.serve(c.order)
	_run(c, 40.0)
	var gone: bool = c.state == CustomerScript.State.GONE
	var free: int = s[1].free_count()
	var served: int = s[2].stats["served"]
	c.free()
	if paid <= 0.0:
		return "serving the right item should pay"
	if not gone or left.size() != 1:
		return "customer should leave through the exit (gone=%s, left signals=%d)" % [gone, left.size()]
	return "" if free == 1 and served == 1 else "table should be free again and served counted (free=%d served=%d)" % [free, served]


func test_wrong_item_pays_nothing() -> String:
	var s := _customer(1)
	var c: Node3D = s[0]
	_run(c, 25.0)
	var wrong := "cola" if c.order != "cola" else "pizza"
	var paid: float = c.serve(wrong)
	var state: int = c.state
	c.free()
	return "" if paid == 0.0 and state == CustomerScript.State.SEATED_WAITING else "wrong item must pay nothing and keep waiting"


func test_impatient_customer_leaves_angry() -> String:
	var s := _customer(1)
	var c: Node3D = s[0]
	_run(c, 25.0 + 61.0)
	var state: int = c.state
	var angry: int = s[2].stats["left_angry"]
	var money: float = s[2].money
	c.free()
	if not state in [CustomerScript.State.LEAVING, CustomerScript.State.GONE]:
		return "impatient customer should leave, state=%d" % state
	return "" if angry == 1 and money == 50.0 else "should count one angry customer and pay nothing"
