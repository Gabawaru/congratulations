extends RefCounted
# The playable restaurant: a whole simulated day with a serving bot, end of day, no sandbox tool.

const CustomerScript := preload("res://scripts/restaurant/customer.gd")


func _restaurant() -> Node:
	var r: Node = load("res://scenes/restaurant.tscn").instantiate()
	r.save_path = ""
	(Engine.get_main_loop() as SceneTree).root.add_child(r)
	return r


func test_bot_day_earns_money() -> String:
	var r := _restaurant()
	r.simulate_day(true)
	var served: int = r.model.stats["served"]
	var money: float = r.model.money
	r.free()
	if served < 5:
		return "a bot serving everyone should serve at least 5 customers, served %d" % served
	return "" if money > 50.0 else "the day should earn money, money=%.2f" % money


func test_day_end_sends_everyone_home() -> String:
	var r := _restaurant()
	var summaries := []
	r.day_summary.connect(func(stats): summaries.append(stats))
	for i in 400:  # 40 s: a few customers inside
		r.advance(0.1)
	r.model.day_time = r.model.DAY_LENGTH - 0.05
	r.advance(0.1)
	var active := 0
	for c in r.customers():
		if not c.state in [CustomerScript.State.LEAVING, CustomerScript.State.GONE]:
			active += 1
	var had_customers: bool = r.customers().size() > 0
	r.free()
	if not had_customers:
		return "test setup: expected customers inside after 40 s"
	if active > 0:
		return "%d customers still active after the day ended" % active
	return "" if summaries.size() == 1 else "day summary should be emitted once, got %d" % summaries.size()


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


# Reported bug: with a tablet control focused, Tab moved the GUI focus and the tablet never closed.
func test_tab_closes_tablet_even_with_focused_control() -> String:
	var r := _restaurant()
	r.tablet.toggle()
	var spin: SpinBox = r.tablet.find_children("*", "SpinBox", true, false)[0]
	spin.get_line_edit().grab_focus()
	r.get_viewport().push_input(_key(KEY_TAB))
	var tab_closed: bool = not r.tablet.visible
	r.tablet.toggle()
	r.get_viewport().push_input(_key(KEY_ESCAPE))
	var esc_closed: bool = not r.tablet.visible
	r.free()
	if not tab_closed:
		return "Tab should close the tablet even when one of its fields has focus"
	return "" if esc_closed else "Escape should also close the tablet"


func test_restaurant_has_no_tool_gun() -> String:
	var r := _restaurant()
	var player: Node = r.get_node("Player")
	var ok: bool = player.tool_gun == null and player.interactor != null
	r.free()
	return "" if ok else "restaurant player should have the interactor, not the sandbox tool"


func _centered(c: Control) -> String:
	var view := c.get_viewport_rect().get_center()
	var mine := c.get_global_rect().get_center()
	return "" if mine.distance_to(view) < 2.0 else "%s centre %s should be the screen centre %s" % [c.name, mine, view]


func test_tablet_is_centered() -> String:
	var r := _restaurant()
	r.tablet.toggle()
	var problem := _centered(r.tablet)
	r.free()
	return problem


func test_spawn_menu_is_centered() -> String:
	var world: Node = load("res://scenes/sandbox.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var problem := _centered(world.menu)
	world.free()
	return problem


func test_next_day_resets_clock_keeps_money_and_upgrades() -> String:
	var r := _restaurant()
	r.model.money = 300.0
	r.model.buy("oven")
	r.model.day_time = r.model.DAY_LENGTH - 0.05
	r.advance(0.1)
	r.get_viewport().push_input(_key(KEY_ENTER))
	var over: bool = r.model.is_day_over()
	var t: float = r.model.day_time
	var money: float = r.model.money
	var oven: bool = r.model.has_upgrade("oven")
	var served: int = r.model.stats["served"]
	r.advance(25.0)
	var spawning: bool = r.customers().size() > 0
	r.free()
	if over or t > 0.01:
		return "Enter after the summary should start a new day (over=%s t=%.2f)" % [over, t]
	if money != 180.0 or not oven:
		return "money and upgrades must carry over (money=%.2f oven=%s)" % [money, oven]
	if served != 0:
		return "the new day's stats should start at zero"
	return "" if spawning else "customers should arrive again on the new day"
