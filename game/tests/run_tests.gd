extends SceneTree
# Headless test runner: runs every test_*() in res://tests/test_*.gd.
# A test returns "" on success, otherwise a failure message.
# Usage: godot --headless --path game --script res://tests/run_tests.gd -- [--only=<substring>]

const TESTS_DIR := "res://tests"

# A GDScript runtime error aborts the test but returns the type's default value ("" for String),
# which would read as a pass. Every error is captured here; script errors fail the test.
# Tests read the current test's log through Engine.get_meta("test_log") (Array of [type, text]).
class ErrorCatcher extends Logger:
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		Engine.get_meta("test_log").append([error_type, code if rationale == "" else rationale])

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	Engine.set_meta("test_log", [])
	OS.add_logger(ErrorCatcher.new())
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
		# A test file that does not compile would otherwise be skipped silently.
		if script == null or not script.can_instantiate():
			if only == "" or file.contains(only):
				failed += 1
				print("FAIL %s - test file does not load (parse error)" % file)
			continue
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var label := "%s::%s" % [file, name]
			if only != "" and not label.contains(only):
				continue
			Engine.get_meta("test_log").clear()
			var suite: Object = script.new()
			var result: Variant = await suite.call(name)
			for entry in Engine.get_meta("test_log"):
				if entry[0] == Logger.ERROR_TYPE_SCRIPT:
					result = "script error: %s" % entry[1]
					break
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
