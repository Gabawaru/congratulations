extends RefCounted
# Management tablet: prices and upgrades bound to the model.

const Model := preload("res://scripts/restaurant/restaurant_model.gd")
const TabletScript := preload("res://scripts/restaurant/tablet.gd")


func _tablet(money: float) -> Array:
	var m := Model.new()
	m.money = money
	var t: Control = TabletScript.new()
	t.model = m
	(Engine.get_main_loop() as SceneTree).root.add_child(t)
	return [t, m]


func _find(t: Control, meta: String, value: String) -> Node:
	for n in t.find_children("*", "", true, false):
		if n.get_meta(meta, "") == value:
			return n
	return null


func test_price_spinbox_updates_model() -> String:
	var tm := _tablet(50.0)
	var spin: SpinBox = _find(tm[0], "price_of", "pizza")
	if spin == null:
		tm[0].free(); return "no price SpinBox for pizza"
	spin.value = 15.0
	var price: float = tm[1].prices["pizza"]
	var bounds_ok: bool = is_equal_approx(spin.min_value, 6.0) and is_equal_approx(spin.max_value, 36.0)
	tm[0].free()
	if not bounds_ok:
		return "pizza SpinBox bounds should be 6..36"
	return "" if price == 15.0 else "SpinBox should set the model price, got %.2f" % price


func test_upgrade_button_disabled_without_money() -> String:
	var tm := _tablet(10.0)
	var b: Button = _find(tm[0], "upgrade", "oven")
	var disabled: bool = b != null and b.disabled
	tm[0].free()
	return "" if disabled else "oven button should be disabled with 10 money"


func test_buying_upgrade_refreshes_money() -> String:
	var tm := _tablet(200.0)
	var b: Button = _find(tm[0], "upgrade", "oven")
	b.pressed.emit()
	var money: float = tm[1].money
	var label: Label = _find(tm[0], "money_label", "yes")
	var text: String = label.text if label else ""
	var oven_disabled: bool = b.disabled
	tm[0].free()
	if money != 80.0:
		return "buying the oven should cost 120 (money=%.2f)" % money
	if not text.contains("80"):
		return "money label should refresh to 80, got '%s'" % text
	return "" if oven_disabled else "oven bought (80 left < 120) -> button disabled"
