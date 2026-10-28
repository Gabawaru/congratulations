extends RefCounted

const Model := preload("res://scripts/restaurant/restaurant_model.gd")
const Staff := preload("res://scripts/restaurant/staff.gd")

static func validate(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != 1 or not data.get("opened") is bool:
		return false
	if not _number(data.get("money"), 0, 1.0e12):
		return false
	for field: String in ["prices", "upgrades", "roles"]:
		if not data.get(field) is Dictionary:
			return false
	if data.prices.size() != Model.MENU.size() or data.roles.size() != Staff.IDS.size():
		return false
	for item: String in Model.MENU:
		var base: float = Model.MENU[item].base_price
		if not _number(data.prices.get(item), base * 0.5, base * 3):
			return false
	for id: String in data.upgrades:
		var maximum: int = Model.MAX_TABLES - Model.BASE_TABLES if id == "table" else 1
		if not id in Model.UPGRADES or not _number(data.upgrades[id], 0, maximum) or fmod(data.upgrades[id], 1.0) != 0:
			return false
	for id: String in Staff.IDS:
		if not data.roles.get(id) in Staff.ROLES:
			return false
	return true

static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		var interrupted := false
		for suffix: String in [".tmp", ".bak"]:
			if FileAccess.file_exists(path + suffix):
				interrupted = true
				var recovered := _read_existing(path + suffix)
				if recovered.ok:
					return recovered
		if interrupted:
			return {"ok": false, "error": "Sauvegarde interrompue : copies conservees mais illisibles."}
		return {"ok": true, "state": {}}
	return _read_existing(path)

static func _read_existing(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Impossible de lire la sauvegarde."}
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not validate(data):
		return {"ok": false, "error": "Sauvegarde invalide conservee. Renomme-la pour repartir sans la perdre."}
	return {"ok": true, "state": data}

static func write(path: String, data: Dictionary) -> String:
	if not validate(data):
		return "Etat de sauvegarde invalide."
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return "Impossible d'ecrire la sauvegarde."
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return "Ecriture incomplete : ancienne sauvegarde conservee."
	var absolute := ProjectSettings.globalize_path(path)
	var backup := absolute + ".bak"
	var existed := FileAccess.file_exists(path)
	if existed:
		if FileAccess.file_exists(backup) and DirAccess.remove_absolute(backup) != OK:
			return "Impossible de renouveler la copie de secours."
		if DirAccess.rename_absolute(absolute, backup) != OK:
			return "Impossible de conserver l'ancienne sauvegarde."
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), absolute) != OK:
		if existed:
			DirAccess.rename_absolute(backup, absolute)
		return "Installation de la sauvegarde impossible."
	return ""
