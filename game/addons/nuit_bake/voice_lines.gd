extends SceneTree
# Lists every line that can have a voice, in the order one meets them, with the name of its file (scripts/histoire/voices.gd):
#   godot --headless --path game --script res://addons/nuit_bake/voice_lines.gd [-- --out=<file.json>]
# Without --out: only how many letters each character has to say. A line is told once even if it is said in several places.

const Voices := preload("res://scripts/histoire/voices.gd")
const Cutscene := preload("res://scripts/histoire/cutscene.gd")
const Scenes := preload("res://scripts/histoire/scenes.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Tale := preload("res://scripts/nuit/tale.gd")

static var lines := []  # {part, scene, who, name, text, key, made}
static var _known := {}


func _initialize() -> void:
	all()
	_say()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			var file := FileAccess.open(arg.trim_prefix("--out="), FileAccess.WRITE)
			if file == null:
				printerr("cannot write ", arg.trim_prefix("--out="))
				quit(1)
				return
			file.store_string(JSON.stringify(lines, " "))
	quit()


static func all() -> Array:
	lines = []
	_known = {}
	for id: String in Tale.SCENES:
		_script("arcade", id, Tale.script_of([id], true, true, true) + Tale.script_of([id], false, false, false))
	for m: Dictionary in Missions.LIST:
		for s: Dictionary in m.steps:
			if s.has("scene"):
				_scene(s.scene)
			if s.has("set"):
				_script("histoire", "bluff:" + s.set, Cutscene.script_of("bluff:" + s.set))
			for w: Variant in s.get("words", []):
				if w is Array and w.size() >= 2 and w[0] is String and w[1] is String:
					_add("histoire", m.id, w[0], w[1])
	for id: String in Scenes.ALL:
		_scene(id)
	for k in 60:
		_script("brigade", "controle", Cutscene.script_of("control:%d" % k))
	for who: String in Folk.TALKS:
		for t: Array in Folk.TALKS[who]:
			_add("amitie", who, who, t[1])
			for a: Array in t[2]:
				_add("amitie", who, who, a[2])
	for table: Dictionary in [Folk.WORD, Folk.COMES, Folk.STAYS, Folk.PARTS, Folk.WHEEL]:
		for who: String in table:
			_add("amitie", who, who, table[who])
	for table: Dictionary in [Folk.THANKS, Folk.GOODBYE, Folk.AGAIN, Folk.SMALL, Scenes.ALONG]:
		for who: String in table:
			for text: String in table[who]:
				_add("passage", who, who, text)
	for who: String in Folk.SMALL_LATER:
		for text: String in Folk.SMALL_LATER[who][1]:
			_add("passage", who, who, text)
	for where: String in Folk.DATES:
		for text: String in Folk.DATES[where].robot + Folk.DATES[where].human:
			_add("passage", where, "voix", text)
	return lines


static func _scene(id: String) -> void:
	if not Scenes.ALL.has(id):
		return
	if Scenes.ALL[id].lines.any(func(l: Array) -> bool: return l[0] == "%" or l[0] == "?" and l[1].any(func(a: Array) -> bool: return a[1] == "%")):
		for who: String in Scenes.RING:
			_script("histoire", id, Cutscene.script_of(id, who))
	else:
		_script("histoire", id, Cutscene.script_of(id))


static func _script(part: String, id: String, script: Array) -> void:
	for l: Dictionary in script:
		if l.has("ask"):
			for a: Array in l.ask:
				_add(part, id, a[1], a[2])
		else:
			_add(part, id, l.who, l.text)


static func _add(part: String, id: String, who: String, text: String) -> void:
	var words := Voices.spoken(text)
	var key := Voices.key(who, text)
	if words.strip_edges().trim_prefix("...").strip_edges() == "" or who == "" or _known.has(key):
		return
	_known[key] = true
	lines.append({"part": part, "scene": id, "who": who, "name": Folk.person(who).get("name", ""), "text": words, "key": key, "made": Voices.has(who, text)})


func _say() -> void:
	var parts := {}
	var people := {}
	for l: Dictionary in lines:
		var p: Array = parts.get_or_add(l.part, [0, 0, 0])
		var w: Array = people.get_or_add(l.who, [0, 0, 0])
		for t: Array in [p, w]:
			t[0] += 1
			t[1] += l.text.length()
			t[2] += int(l.made)
	for table: Dictionary in [parts, people]:
		var names := table.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return table[a][1] > table[b][1])
		for n: String in names:
			print("%-12s %4d lines  %6d letters  %4d made" % [n, table[n][0], table[n][1], table[n][2]])
		print("")
