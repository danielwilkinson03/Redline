extends SceneTree
## Saves a picture of each scene in tests/screens. Use tools/shots.sh.

const FOLDER := "res://tests/screens"
const SIZE := Vector2i(1280, 2856)
## Long enough for layouts, shaders and short opening animations to settle.
const SETTLE_FRAMES := 40

var _log := ErrorLog.new()


func _initialize() -> void:
	OS.add_logger(_log)
	HelpLayer.muted = true
	_run()


func _run() -> void:
	var shots := _pick(OS.get_cmdline_user_args(), OS.get_environment("PART"))
	var taken := 0
	var failed := 0
	for shot in shots:
		_log.take()
		var problems: Array[String] = []
		var packed: PackedScene = load(FOLDER.path_join(shot + ".tscn"))
		if packed == null:
			problems.append("could not be loaded")
		else:
			var scene := packed.instantiate()
			root.add_child(scene)
			for frame in SETTLE_FRAMES:
				await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			if picture.get_size() != SIZE:
				problems.append("picture is %s, not %s" % [picture.get_size(), SIZE])
			if picture.save_png("res://shots/%s.png" % shot) != OK:
				problems.append("picture could not be saved")
			scene.queue_free()
			await process_frame
		problems.append_array(_log.take())
		if problems.is_empty():
			taken += 1
			print("shots/%s.png" % shot)
		else:
			failed += 1
			print("FAIL %s" % shot)
			for problem in problems:
				print("     ", problem)
	print("%d pictures taken, %d failed" % [taken, failed])
	quit(0 if failed == 0 and taken > 0 else 1)


## The scenes to photograph. `part` is empty for all of them, or such as "2/3". Every third
## scene goes in the same part, so slow ones, which have similar names, are shared out.
func _pick(filters: PackedStringArray, part: String) -> Array[String]:
	var which := 0
	var parts := 1
	if part != "":
		which = part.get_slice("/", 0).to_int() - 1
		parts = part.get_slice("/", 1).to_int()
		if part.get_slice_count("/") != 2 or which < 0 or which >= parts:
			print("PART should look like 2/3, not %s" % part)
			return []
	var found: Array[String] = []
	for file in DirAccess.get_files_at(FOLDER):
		if file.get_extension() == "tscn" and _matches(file.get_basename(), filters):
			found.append(file.get_basename())
	found.sort()
	var picked: Array[String] = []
	for index in range(which, found.size(), parts):
		picked.append(found[index])
	return picked


func _matches(shot: String, filters: PackedStringArray) -> bool:
	for filter in filters:
		if filter in shot:
			return true
	return filters.is_empty()
