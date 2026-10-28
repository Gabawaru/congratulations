extends StaticBody3D
# A kitchen station (oven, drinks fountain): cooks one item at a time for model.cook_time(item).

var items: Array = []  # item ids this station can cook
var station_name := "Poste"

var _cooking := ""
var _left := 0.0
var _total := 1.0


func start(item: String, model: RefCounted) -> bool:
	if not item in items or _cooking != "":
		return false
	_cooking = item
	_total = model.cook_time(item)
	_left = _total
	return true


func tick(delta: float) -> void:
	if _cooking != "":
		_left = maxf(_left - delta, 0.0)


func is_busy() -> bool:
	return _cooking != ""


func is_ready() -> bool:
	return _cooking != "" and _left <= 0.0


func progress() -> float:
	return 0.0 if _cooking == "" else 1.0 - _left / _total


func cooking() -> String:
	return _cooking


# The ready dish, or "" if nothing is ready.
func take() -> String:
	if not is_ready():
		return ""
	var dish := _cooking
	_cooking = ""
	return dish


func _physics_process(delta: float) -> void:
	tick(delta)
