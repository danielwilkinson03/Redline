extends TestCase


func test_every_script_and_scene_loads() -> void:
	var count := 0
	for path in _files("res://"):
		if path.get_extension() in ["gd", "tscn", "tres"]:
			count += 1
			var resource := load(path)
			check(resource != null, "%s does not load" % path)
			if resource is GDScript:
				check(resource.can_instantiate() or resource.is_abstract(), "%s has errors" % path)
	check(count > 5, "only %d files found" % count)


func test_opening_scene_starts() -> void:
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	var app := scene.instantiate()
	tree.root.add_child(app)
	await tree.process_frame
	check(app.is_inside_tree(), "the opening scene closed itself")
	app.queue_free()
	await tree.process_frame


func _files(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and not FileAccess.file_exists(folder.path_join(child).path_join(".gdignore")):
			found.append_array(_files(folder.path_join(child)))
	return found
