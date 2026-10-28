extends RefCounted

const Progress := preload("res://scripts/restaurant/progress.gd")
const Model := preload("res://scripts/restaurant/restaurant_model.gd")
const Staff := preload("res://scripts/restaurant/staff.gd")
const PATH := "user://test-patron-progress.json"

func _state() -> Dictionary:
	var model := Model.new()
	var roles := {}
	for i in Staff.IDS.size():
		roles[Staff.IDS[i]] = Staff.ROLES[i]
	return {"version": 1, "money": 123.0, "opened": false, "roles": roles, "prices": model.prices, "upgrades": {"oven": 1}}

func test_roundtrip_and_backup() -> String:
	var data := _state()
	var first := Progress.write(PATH, data)
	data.money = 234.0
	var second := Progress.write(PATH, data)
	var current := Progress.read(PATH)
	var previous := Progress.read(PATH + ".bak")
	return "" if first == "" and second == "" and current.state.money == 234.0 and previous.state.money == 123.0 else "progress and previous version must roundtrip"

func test_invalid_progress_does_not_overwrite() -> String:
	var data := _state()
	Progress.write(PATH, data)
	var before := FileAccess.get_file_as_string(PATH)
	data.roles.fexa_staff = "unknown"
	var error := Progress.write(PATH, data)
	return "" if error != "" and FileAccess.get_file_as_string(PATH) == before else "invalid progress must leave the valid file intact"

func test_corrupt_file_is_preserved() -> String:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	var result := Progress.read(PATH)
	return "" if not result.ok and FileAccess.get_file_as_string(PATH) == "{broken" else "corrupt file must be preserved and reported"

func test_schema_rejects_nonfinite_and_invalid_values() -> String:
	for key: String in ["money", "prices", "roles", "upgrades", "opened", "version"]:
		var data := _state()
		data[key] = null
		if Progress.validate(data):
			return "invalid field accepted: " + key
	var data := _state()
	data.money = INF
	return "" if not Progress.validate(data) else "infinite money accepted"

func test_unwritable_path_reports_error() -> String:
	return "" if Progress.write("user://missing-folder/progress.json", _state()) != "" else "missing parent directory must report an error"

func test_interrupted_save_recovers_valid_temp_or_backup() -> String:
	var data := _state()
	Progress.write(PATH, data)
	data.money = 345.0
	Progress.write(PATH + ".tmp", data)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(PATH + ".bak"))
	var recovered := Progress.read(PATH)
	if recovered.state.get("money") != 345.0:
		return "missing primary should recover the valid pending write"
	var file := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	recovered = Progress.read(PATH)
	return "" if recovered.state.get("money") == 123.0 else "invalid pending write should fall back to the valid backup"
