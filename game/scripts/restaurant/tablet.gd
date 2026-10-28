extends Control
# Management tablet (Tab): menu prices and upgrades, bound to a RestaurantModel.

signal upgrade_bought(id: String)

const Model := preload("res://scripts/restaurant/restaurant_model.gd")
const ONE_TIME_UPGRADES := ["oven"]
const Sound := preload("res://scripts/sound.gd")

var model: RefCounted

var _money_label: Label
var _upgrade_buttons := {}


func _ready() -> void:
	# Centre anchors with explicit half-size offsets: the CENTER preset alone keeps the top-left
	# corner at the screen centre when the size is set afterwards.
	var half := Vector2(280, 210)
	anchor_left = 0.5; anchor_right = 0.5; anchor_top = 0.5; anchor_bottom = 0.5
	offset_left = -half.x; offset_right = half.x; offset_top = -half.y; offset_bottom = half.y
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Tablette de gestion"
	box.add_child(title)
	_money_label = Label.new()
	_money_label.set_meta("money_label", "yes")
	box.add_child(_money_label)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)

	var menu := GridContainer.new()
	menu.name = "Menu"
	menu.columns = 2
	tabs.add_child(menu)
	for item in Model.MENU:
		var base: float = Model.MENU[item]["base_price"]
		var label := Label.new()
		label.text = Model.MENU[item]["name"]
		menu.add_child(label)
		var spin := SpinBox.new()
		spin.set_meta("price_of", item)
		spin.min_value = base * 0.5
		spin.max_value = base * 3.0
		spin.step = 0.5
		spin.suffix = "€"
		spin.value = model.prices[item]
		spin.value_changed.connect(func(v): model.set_price(item, v))
		menu.add_child(spin)

	var upgrades := VBoxContainer.new()
	upgrades.name = "Améliorations"
	tabs.add_child(upgrades)
	for id in Model.UPGRADES:
		var b := Button.new()
		b.set_meta("upgrade", id)
		b.text = "%s — %d €" % [Model.UPGRADES[id]["name"], Model.UPGRADES[id]["cost"]]
		b.pressed.connect(_buy.bind(id))
		upgrades.add_child(b)
		_upgrade_buttons[id] = b
	refresh()


func refresh() -> void:
	if _money_label == null:
		return
	_money_label.text = "Caisse : %.2f €" % model.money
	for id in _upgrade_buttons:
		var owned_once: bool = id in ONE_TIME_UPGRADES and model.has_upgrade(id)
		_upgrade_buttons[id].disabled = owned_once or model.money < Model.UPGRADES[id]["cost"]


func toggle() -> void:
	visible = not visible
	Sound.play("tablet_open" if visible else "tablet_close")
	if visible:
		refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED


func _buy(id: String) -> void:
	if model.buy(id):
		upgrade_bought.emit(id)
	refresh()
