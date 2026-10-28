extends RefCounted
# Which tables are taken. Tables are indices into the map's table positions.

var _taken: Array[bool] = []


func _init(count: int) -> void:
	resize(count)


func resize(count: int) -> void:
	while _taken.size() < count:
		_taken.append(false)


func claim() -> int:
	var i := _taken.find(false)
	if i >= 0:
		_taken[i] = true
	return i


func release(i: int) -> void:
	if i >= 0 and i < _taken.size():
		_taken[i] = false


func free_count() -> int:
	return _taken.count(false)
