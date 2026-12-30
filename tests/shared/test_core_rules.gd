extends TestCase
## Keeps core/ free of the screen, the clock and unrepeatable randomness.

const BANNED := {
	"screen": "\b(CanvasItem|SceneTree|Input|DisplayServer|RenderingServer|PackedScene|AudioServer|Sound)\b",
	"display folder": "res://(ui|view|perf|assets)/",
	"clock": "\\b(Time\\.|OS\\.get_|Engine\\.get_)",
	"global randomness": "(?<![.\\w])(randf|randi|randfn|randf_range|randi_range|randomize|seed|rand_from_seed)\\(|\\.(shuffle|pick_random|randomize)\\(",
}


func test_core_never_uses_what_it_must_not() -> void:
	var files := _scripts("res://core")
	check(not files.is_empty(), "no files found in core/")
	for path in files:
		var problems := find_banned(FileAccess.get_file_as_string(path))
		check(problems.is_empty(), "%s: %s" % [path, "; ".join(problems)])


func test_no_scenes_in_core() -> void:
	for path in _files("res://core"):
		check(path.get_extension() in ["gd", "uid", "md", "gitkeep"], "%s does not belong in core/" % path)


func test_the_check_itself_works() -> void:
	for line in ["extends Node", "extends Timer", "var c: Camera3D", "var rng := RandomNumberGenerator.new()", "var x := randf()", "list.shuffle()", "Time.get_ticks_msec()",
			"load(\"res://ui/app.tscn\")", "\tx = [randi_range(1, 2)]"]:
		check(not find_banned(line).is_empty(), "missed: " + line)
	for line in ["extends RefCounted", "rng.randf()", "rng.randi_range(1, 2)", "# a Node or randf()",
			"var node_count := 1", "var rng := RandomNumberGenerator.new()\nrng.seed = 5",
			"rng.seed = 5"]:
		check(find_banned(line).is_empty(), "wrongly flagged: " + line)


static func find_banned(code: String) -> Array[String]:
	var found: Array[String] = []
	var lines := code.split("\n")
	for i in lines.size():
		var line := lines[i]
		if line.strip_edges().begins_with("#"):
			continue
		for word in RegEx.create_from_string("\\b[A-Z]\\w+").search_all(line):
			if ClassDB.class_exists(word.get_string()) and ClassDB.is_parent_class(word.get_string(), "Node"):
				found.append("line %d uses the screen" % (i + 1))
		if "RandomNumberGenerator.new()" in line \
				and not RegEx.create_from_string("\\.(seed|state) = ").search("\n".join(lines.slice(i, i + 4))):
			found.append("line %d makes a random generator without setting its seed within 3 lines" % (i + 1))
		for reason: String in BANNED:
			if RegEx.create_from_string(BANNED[reason]).search(line):
				found.append("line %d uses the %s" % [i + 1, reason])
	return found


func _scripts(folder: String) -> Array[String]:
	return _files(folder).filter(func(path: String) -> bool: return path.ends_with(".gd"))


func _files(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(child)))
	return found
