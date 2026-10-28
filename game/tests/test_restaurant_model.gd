extends RefCounted

func test_table_count_cannot_exceed_the_map_capacity() -> String:
	var model := preload("res://scripts/restaurant/restaurant_model.gd").new()
	model.money = 10000
	for i in 12:
		model.buy("table")
	return "" if model.table_count() == 8 else "table upgrades must stop at the map's eight table slots"
# RestaurantModel: menu, prices, money, upgrades, payment, day clock.

const Model := preload("res://scripts/restaurant/restaurant_model.gd")


func test_default_prices() -> String:
	var m := Model.new()
	return "" if m.prices["pizza"] == 12.0 and m.prices["cola"] == 3.0 and m.prices["fries"] == 5.0 \
		else "default prices should be the base prices, got %s" % m.prices


func test_price_bounds() -> String:
	var m := Model.new()
	if m.set_price("pizza", 5.0):
		return "pizza at 5 (< 0.5 x 12) must be refused"
	if m.set_price("pizza", 40.0):
		return "pizza at 40 (> 3 x 12) must be refused"
	if not m.set_price("pizza", 15.0) or m.prices["pizza"] != 15.0:
		return "pizza at 15 should be accepted"
	return ""


func test_oven_speeds_cooking() -> String:
	var m := Model.new()
	var before := m.cook_time("pizza")
	m.money = 1000.0
	m.buy("oven")
	return "" if is_equal_approx(m.cook_time("pizza"), before / 1.5) else "oven should divide cook time by 1.5"


func test_buy_requires_money() -> String:
	var m := Model.new()
	m.money = 10.0
	if m.buy("oven"):
		return "oven (120) must be refused with 10 money"
	return "" if m.money == 10.0 and not m.has_upgrade("oven") else "refused purchase must not change money"


func test_table_upgrade_adds_table() -> String:
	var m := Model.new()
	m.money = 1000.0
	m.buy("table")
	m.buy("table")
	return "" if m.table_count() == 6 and m.money == 1000.0 - 160.0 else "two tables bought -> 6 tables, got %d" % m.table_count()


func test_quick_service_tips() -> String:
	var m := Model.new()
	var quick := m.payment("pizza", 0.0)
	var slow := m.payment("pizza", 30.0)
	if not is_equal_approx(quick, 12.0 * 1.2):
		return "instant service should tip 20%%, got %.2f" % quick
	return "" if is_equal_approx(slow, 12.0) else "30 s wait should leave no tip, got %.2f" % slow


func test_overpriced_pays_less() -> String:
	var m := Model.new()
	m.set_price("cola", 6.0)  # 2 x base
	return "" if is_equal_approx(m.payment("cola", 30.0), 6.0 * 0.6) else "overpriced item should pay 60%%"


func test_day_ends_after_length() -> String:
	var m := Model.new()
	var ended := []
	m.day_ended.connect(func(s): ended.append(s))
	m.tick(Model.DAY_LENGTH - 1.0)
	if m.is_day_over():
		return "day should not be over yet"
	m.tick(2.0)
	m.tick(1.0)
	return "" if m.is_day_over() and ended.size() == 1 else "day should end once, emitted %d times" % ended.size()
