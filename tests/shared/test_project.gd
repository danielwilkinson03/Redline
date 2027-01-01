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


## Godot quietly uses its own picture when one of these is missing or damaged.
func test_phone_icon_is_ours() -> void:
	var presets := ConfigFile.new()
	check(presets.load("res://export_presets.cfg") == OK, "export_presets.cfg does not open")
	for part: String in ["main_192x192", "adaptive_foreground_432x432",
			"adaptive_background_432x432", "adaptive_monochrome_432x432"]:
		var path: String = presets.get_value("preset.0.options", "launcher_icons/" + part, "")
		check(FileAccess.file_exists(path), "no picture for the icon's %s" % part)
		var picture := Image.load_from_file(path)
		var size := int(part.get_slice("x", part.get_slice_count("x") - 1))
		check(picture != null and picture.get_size() == Vector2i(size, size),
				"%s is not %d px square" % [path, size])


func _files(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and not FileAccess.file_exists(folder.path_join(child).path_join(".gdignore")):
			found.append_array(_files(folder.path_join(child)))
	return found
