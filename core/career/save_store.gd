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


func _init(root := "user://saves") -> void:
	_root = root


func slots() -> Array[String]:
	var found: Array[String] = []
	if DirAccess.dir_exists_absolute(_root):
		for slot in DirAccess.get_directories_at(_root):
			if exists(slot):
				found.append(slot)
	return found


## True if the slot holds any save file, even a damaged one.
func exists(slot: String) -> bool:
	return _paths(slot).any(func(path: String) -> bool: return FileAccess.file_exists(path))


## Every readable copy, newest first: {path, sequence, content}.
func read_all(slot: String) -> Array:
	var copies := []
	for path: String in _paths(slot):
		var copy := _read(path)
		if not copy.is_empty():
			copies.append(copy)
	copies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["sequence"] > b["sequence"])
	return copies


## Returns OK only after reading the file back and finding it complete.
func write(slot: String, kind: String, content: Dictionary) -> Error:
	var folder := _root.path_join(slot)
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		return made
	var newest := 0
	for path: String in _paths(slot):
		newest = maxi(newest, _sequence(path))
	var target := ""
	var oldest := 0
	for path: String in _paths(slot, kind):
		var sequence := _sequence(path)
		if target.is_empty() or sequence < oldest:
			target = path
			oldest = sequence

	var body := var_to_bytes({"sequence": newest + 1, "content": content})
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(MARKER.to_ascii_buffer())
	file.store_32(body.size())
	file.store_buffer(_digest(body))
	file.store_buffer(body)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return OK if _sequence(target) == newest + 1 else ERR_FILE_CORRUPT


## Moves away a save this version of the game can't use, in case a later version can.
func set_aside(slot: String, path: String) -> void:
	if keep_copy(slot, path):
		DirAccess.remove_absolute(path)


## Copies a save out of reach of future writes. Returns true if a copy exists afterwards.
func keep_copy(slot: String, path: String) -> bool:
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
	var folder := _root.path_join(slot)
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _paths(slot: String, only_kind := "") -> Array[String]:
	var paths: Array[String] = []
	for kind: String in COPIES:
		if only_kind.is_empty() or kind == only_kind:
			for i: int in COPIES[kind]:
				paths.append(_root.path_join(slot).path_join("%s_%d.sav" % [kind, i]))
	return paths


## 0 for a missing or damaged file, so those are always replaced first.
func _sequence(path: String) -> int:
	return int(_read(path).get("sequence", 0))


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
