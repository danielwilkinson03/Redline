extends SceneTree
## Finds and runs every test. Use tools/test.sh.

var _log := ErrorLog.new()


func _initialize() -> void:
	OS.add_logger(_log)
	HelpLayer.muted = true
	_run()


func _run() -> void:
	# Until the first frame, nothing added to the tree is ready.
	await process_frame
	var filters := OS.get_cmdline_user_args()
	# PART=2/3 runs every third test, starting with the second. tools/test.sh sets it.
	var part := OS.get_environment("PART")
	var parts := maxi(1, part.get_slice("/", 1).to_int()) if part != "" else 1
	var turn := part.get_slice("/", 0).to_int() - 1 if part != "" else 0
	var seen := 0
	var passed := 0
	var failed := 0
	for path in _find_tests("res://tests"):
		if not _matches(path, filters):
			continue
		_log.take()
		var script: GDScript = load(path)
		var problems := _log.take()
		if script == null or not script.can_instantiate() or not problems.is_empty():
			failed += 1
			_report(path, "could not be loaded", problems)
			continue
		if not script.new() is TestCase:
			failed += 1
			_report(path, "does not extend TestCase", [])
			continue
		var names := _test_names(script)
		if names.is_empty():
			failed += 1
			_report(path, "has no functions named test_*", [])
		for test_name in names:
			seen += 1
			if (seen - 1) % parts != turn:
				continue
			var test: TestCase = script.new()
			test.tree = self
			await test.before_each()
			await test.call(test_name)
			await test.after_each()
			problems = test._failures + _log.take()
			if problems.is_empty() and test._checks == 0:
				problems.append("made no checks")
			if problems.is_empty():
				passed += 1
			else:
				failed += 1
				_report(path, test_name, problems)
	print("%d passed, %d failed" % [passed, failed])
	# A part can be left with nothing to do, so tools/test.sh checks that something ran.
	if passed + failed == 0:
		print("No tests here.")
	quit(0 if failed == 0 else 1)


func _report(path: String, what: String, problems: Array) -> void:
	print("FAIL %s: %s" % [path.trim_prefix("res://"), what])
	for problem in problems:
		print("     ", problem)


func _matches(path: String, filters: PackedStringArray) -> bool:
	for filter in filters:
		if filter in path:
			return true
	return filters.is_empty()


func _test_names(script: GDScript) -> Array[String]:
	var names: Array[String] = []
	for method in script.get_script_method_list():
		if method.name.begins_with("test_") and method.name not in names:
			names.append(method.name)
	return names


func _find_tests(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.begins_with("test_") and file.ends_with(".gd") and file != "test_case.gd":
			found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		found.append_array(_find_tests(folder.path_join(child)))
	found.sort()
	return found
