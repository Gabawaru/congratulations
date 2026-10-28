extends RefCounted
# Restaurant state with no scene dependency: menu and prices, money, upgrades, payment rule
# and the service-day clock.

signal day_ended(stats: Dictionary)

const MENU := {
	"pizza": {"name": "Pizza Fusée", "base_price": 12.0, "cook_time": 6.0},
	"cola": {"name": "Cosmo-Cola", "base_price": 3.0, "cook_time": 1.5},
	"fries": {"name": "Frites Orbitales", "base_price": 5.0, "cook_time": 3.0},
}
const UPGRADES := {
	"oven": {"name": "Four turbo", "cost": 120.0},
	"table": {"name": "Table en plus", "cost": 80.0},
}
const BASE_TABLES := 4
const MAX_TABLES := 8
const OVEN_SPEEDUP := 1.5
const DAY_LENGTH := 360.0
const MAX_TIP := 0.2
const TIP_LOSS_PER_SECOND := 0.01
const OVERPRICED_RATIO := 1.5
const OVERPRICED_FACTOR := 0.6

var money := 50.0
var prices := {}
var stats := {"served": 0, "left_angry": 0, "earned": 0.0}
var day_time := 0.0
var _upgrades := {}
var _day_over := false


func _init() -> void:
	for item in MENU:
		prices[item] = MENU[item]["base_price"]


func set_price(item: String, price: float) -> bool:
	var base: float = MENU[item]["base_price"]
	if price < base * 0.5 or price > base * 3.0:
		return false
	prices[item] = price
	return true


func cook_time(item: String) -> float:
	var t: float = MENU[item]["cook_time"]
	return t / OVEN_SPEEDUP if has_upgrade("oven") else t


func buy(upgrade_id: String) -> bool:
	if (upgrade_id == "table" and table_count() >= MAX_TABLES) or (upgrade_id == "oven" and has_upgrade("oven")):
		return false
	var cost: float = UPGRADES[upgrade_id]["cost"]
	if money < cost:
		return false
	money -= cost
	_upgrades[upgrade_id] = _upgrades.get(upgrade_id, 0) + 1
	return true


func has_upgrade(upgrade_id: String) -> bool:
	return _upgrades.get(upgrade_id, 0) > 0


func table_count() -> int:
	return BASE_TABLES + _upgrades.get("table", 0)


# Price plus a tip that fades with waiting; overpriced items are paid grudgingly.
func payment(item: String, wait_seconds: float) -> float:
	var price: float = prices[item]
	var tip := price * clampf(MAX_TIP - TIP_LOSS_PER_SECOND * wait_seconds, 0.0, MAX_TIP)
	var total := price + tip
	if price > MENU[item]["base_price"] * OVERPRICED_RATIO:
		total *= OVERPRICED_FACTOR
	return total


func earn(amount: float) -> void:
	money += amount
	stats["earned"] += amount


func tick(delta: float) -> void:
	if _day_over:
		return
	day_time += delta
	if day_time >= DAY_LENGTH:
		_day_over = true
		day_ended.emit(stats)


func is_day_over() -> bool:
	return _day_over


# Next service day: clock and daily stats reset; money, prices and upgrades carry over.
func start_new_day() -> void:
	day_time = 0.0
	_day_over = false
	stats = {"served": 0, "left_angry": 0, "earned": 0.0}
