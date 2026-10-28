extends SceneTree
# Headless test runner: runs every test_*() in res://tests/test_*.gd.
# A test returns "" on success, otherwise a failure message.
# Usage: godot --headless --path game --script res://tests/run_tests.gd -- [--only=<substring>]

const TESTS_DIR := "res://tests"


func _initialize() -> void:
	# Autoloads join the tree on the first frame; run after it.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")

	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at(TESTS_DIR):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load(TESTS_DIR + "/" + file)
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var label := "%s::%s" % [file, name]
			if only != "" and not label.contains(only):
				continue
			var suite: Object = script.new()
			var result: Variant = await suite.call(name)
			if result is String and result == "":
				passed += 1
				print("PASS ", label)
			else:
				failed += 1
				print("FAIL ", label, " - ", result)
			if suite is Node and not suite.is_queued_for_deletion():
				suite.free()

	print("%d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)
