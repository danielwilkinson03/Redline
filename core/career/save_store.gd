class_name SaveStore
extends RefCounted
## Writes and reads saved games on disk. It knows nothing about what is inside them.
##
## A slot is a folder of numbered copies. A save only ever replaces a broken copy or the oldest
## one, so being closed halfway through a write can't touch the newest good save.
## "live" copies are written constantly. "week" copies are written once a week, between races, as
## something older to return to.
##
## File: 8-byte marker, 4-byte length, 32-byte SHA-256, then the data in Godot's binary form,
## which keeps every digit so a resumed race runs exactly as it would have.

const MARKER := "RLSAVE01"
const HEADER_SIZE := 44
const COPIES := {"live": 3, "week": 2}
const MAX_SET_ASIDE := 4

var _root: String
## {path: sequence} for each slot already looked at, so saving mid-race doesn't reread every copy.
var _known := {}
## The write still going on in the background, or -1. Everything public waits for it first.
var _task := -1
var _late_error := OK


func _init(root := "user://saves") -> void:
	_root = root


func slots() -> Array[String]:
	wait()
	var found: Array[String] = []
	if DirAccess.dir_exists_absolute(_root):
		for slot in DirAccess.get_directories_at(_root):
			if exists(slot):
				found.append(slot)
	return found


## True if the slot holds any save file, even a damaged one.
func exists(slot: String) -> bool:
	wait()
	return _paths(slot).any(func(path: String) -> bool: return FileAccess.file_exists(path))


## Every readable copy, newest first: {path, sequence, content}.
func read_all(slot: String) -> Array:
	wait()
	var copies := []
	for path: String in _paths(slot):
		var copy := _read(path)
		if not copy.is_empty():
			copies.append(copy)
	copies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["sequence"] > b["sequence"])
	return copies


func is_week_copy(path: String) -> bool:
	return path.get_file().begins_with("week_")


## True if a recent save exists but can't be read, so newer progress may have been lost.
func has_damaged(slot: String) -> bool:
	wait()
	return _paths(slot, "live").any(func(path: String) -> bool:
		return FileAccess.file_exists(path) and _read(path).is_empty())


## Returns OK only after reading the file back and finding it complete.
func write(slot: String, kind: String, content: Dictionary) -> Error:
	wait()
	return _write(slot, kind, content)


## Writes in the background, so a race on screen never stutters. The content must not change
## afterwards. Call wait() to learn how it went.
func write_later(slot: String, kind: String, content: Dictionary) -> void:
	wait()
	_task = WorkerThreadPool.add_task(func() -> void: _late_error = _write(slot, kind, content))


## Finishes any background write. Returns how it went, once: a failure is not told again.
func wait() -> Error:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	var error := _late_error
	_late_error = OK
	return error


func _write(slot: String, kind: String, content: Dictionary) -> Error:
	var folder := _root.path_join(slot)
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		return made
	var known := _sequences(slot)
	var newest: int = known.values().max()
	var target := ""
	for path in _paths(slot, kind):
		if target.is_empty() or known[path] < known[target]:
			target = path

	var body := var_to_bytes({"sequence": newest + 1, "content": content})
	var bytes := MARKER.to_ascii_buffer()
	bytes.resize(12)
	bytes.encode_u32(8, body.size())
	bytes.append_array(_digest(body))
	bytes.append_array(body)
	# Until proven good, the copy being replaced counts as damaged.
	known[target] = 0
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if FileAccess.get_file_as_bytes(target) != bytes:
		return ERR_FILE_CORRUPT
	known[target] = newest + 1
	return OK


## Moves away a save this version of the game can't use, in case a later version can.
func set_aside(slot: String, path: String) -> void:
	if keep_copy(slot, path):
		DirAccess.remove_absolute(path)
		_known.erase(slot)


## Copies a save out of reach of future writes. Returns true if a copy exists afterwards.
func keep_copy(slot: String, path: String) -> bool:
	wait()
	var bytes := FileAccess.get_file_as_bytes(path)
	for i in MAX_SET_ASIDE:
		var kept := _root.path_join(slot).path_join("unused_%d.sav" % i)
		if not FileAccess.file_exists(kept):
			return DirAccess.copy_absolute(path, kept) == OK
		if FileAccess.get_file_as_bytes(kept) == bytes:
			return true
	return false


## Erases a career for good. Only call this when the player has confirmed it.
func erase(slot: String) -> void:
	wait()
	_known.erase(slot)
	var folder := _root.path_join(slot)
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


## Gives a slot a new name. The new name must be unused.
func move(from: String, to: String) -> Error:
	wait()
	_known.erase(from)
	_known.erase(to)
	DirAccess.remove_absolute(_root.path_join(to))  # Only succeeds on an empty folder.
	return DirAccess.rename_absolute(_root.path_join(from), _root.path_join(to))


func _paths(slot: String, only_kind := "") -> Array[String]:
	var paths: Array[String] = []
	for kind: String in COPIES:
		if only_kind.is_empty() or kind == only_kind:
			for i: int in COPIES[kind]:
				paths.append(_root.path_join(slot).path_join("%s_%d.sav" % [kind, i]))
	return paths


## The sequence of each copy in a slot. 0 means missing or damaged, so those are replaced first.
func _sequences(slot: String) -> Dictionary:
	if not _known.has(slot):
		var found := {}
		for path in _paths(slot):
			found[path] = int(_read(path).get("sequence", 0))
		_known[slot] = found
	return _known[slot]


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() <= HEADER_SIZE or bytes.slice(0, 8) != MARKER.to_ascii_buffer():
		return {}
	var body := bytes.slice(HEADER_SIZE)
	if bytes.decode_u32(8) != body.size() or bytes.slice(12, HEADER_SIZE) != _digest(body):
		return {}
	var data: Variant = bytes_to_var(body)
	if not data is Dictionary or not data.get("content") is Dictionary:
		return {}
	return {"path": path, "sequence": int(data["sequence"]), "content": data["content"]}


static func _digest(body: PackedByteArray) -> PackedByteArray:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(body)
	return hasher.finish()
