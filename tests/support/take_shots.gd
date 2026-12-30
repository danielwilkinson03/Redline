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
	var filters := OS.get_cmdline_user_args()
	var taken := 0
	var failed := 0
	for file in DirAccess.get_files_at(FOLDER):
		var shot := file.get_basename()
		if file.get_extension() != "tscn" or not _matches(shot, filters):
			continue
		_log.take()
		var problems: Array[String] = []
		var packed: PackedScene = load(FOLDER.path_join(file))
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


func _matches(shot: String, filters: PackedStringArray) -> bool:
	for filter in filters:
		if filter in shot:
			return true
	return filters.is_empty()
