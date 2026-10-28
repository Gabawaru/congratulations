extends RefCounted

func _restaurant() -> Node:
	var r: Node = load("res://scenes/restaurant.tscn").instantiate()
	r.save_path = ""
	(Engine.get_main_loop() as SceneTree).root.add_child(r)
	return r

func test_four_staff_are_present() -> String:
	var r := _restaurant()
	var count: int = r.staff.members.size()
	r.free()
	return "" if count == 4 else "expected four employees, got %d" % count

func test_team_serves_a_day_without_player_bot() -> String:
	var r := _restaurant()
	r.simulate_day(false)
	var served: int = r.model.stats["served"]
	r.free()
	return "" if served >= 5 else "team should serve at least 5 customers without the player (got %d)" % served

func test_closed_restaurant_keeps_roles_and_stops_arrivals() -> String:
	var r := _restaurant()
	r.staff.members.fexa_staff.dish = "pizza"
	r.set_restaurant_open(false)
	for i in 100:
		r.advance(0.1)
	var ok: bool = r.customers().is_empty() and r.staff.members.chiku_staff.role == "cuisine" and "pizza" in r.staff.ready_dishes
	var time: float = r.model.day_time
	r.free()
	return "" if ok and time == 0 else "closing must pause arrivals/clock, retain assignments and return carried dishes"

func test_no_kitchen_means_no_automatic_meals() -> String:
	var r := _restaurant()
	r.assign_staff("chiku_staff", "pause")
	r.simulate_day(false)
	var served: int = r.model.stats.served
	r.free()
	return "" if served == 0 else "without a cook, no automatic meals should be prepared"

func test_reassignment_returns_carried_dish_once() -> String:
	var r := _restaurant()
	r.staff.members.fexa_staff.dish = "cola"
	r.assign_staff("fexa_staff", "pause")
	r.assign_staff("fexa_staff", "accueil")
	var returned: Array = r.staff.held_dishes()
	var invalid: bool = r.assign_staff("unknown", "salle") or r.assign_staff("fexa_staff", "unknown")
	r.free()
	return "" if returned == ["cola"] and not invalid else "reassignment must preserve the carried dish exactly once and reject unknown roles"

func test_two_servers_cannot_charge_a_customer_twice() -> String:
	var r := _restaurant()
	r.assign_staff("frenni_staff", "salle")
	r.simulate_day(false)
	var served: int = r.model.stats.served
	var earned: float = r.model.stats.earned
	r.free()
	return "" if served >= 5 and earned > 0 and earned <= served * 14.4 else "payments must match dishes served once per customer"

func test_orphaned_dish_does_not_block_a_different_order() -> String:
	var r := _restaurant()
	r._spawn_customer()
	var client: Node = r.customers()[0]
	client.order = "cola"
	client.state = client.State.SEATED_WAITING
	client.position = Vector3(2.5, 0, -1.1)
	r.map.fountain.start("cola", r.model)
	r.map.fountain.tick(10)
	r.staff.members.fexa_staff.dish = "pizza"
	for i in 400:
		r.staff.step(0.1)
	var ok: bool = r.model.stats.served == 1 and "pizza" in r.staff.held_dishes()
	r.free()
	return "" if ok else "orphan pizza must be banked while the waiting cola customer gets served"

func test_loaded_prices_are_reflected_in_tablet() -> String:
	var r := _restaurant()
	r.model.prices.pizza = 18.0
	r.save_path = "user://test-patron-tablet.json"
	r.save_progress()
	r.model.prices.pizza = 12.0
	r._load_progress()
	var found := false
	for spin: SpinBox in r.tablet.find_children("*", "SpinBox", true, false):
		if spin.get_meta("price_of", "") == "pizza":
			found = spin.value == 18.0 and r.model.prices.pizza == 18.0
	r.save_path = ""
	r.free()
	return "" if found else "saved pizza price must match the price displayed on the tablet"
