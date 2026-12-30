class_name GameData
extends RefCounted
## Reads the starting world in data/. Nothing here ever changes during a career.


## {series, teams, drivers, staff, sponsors, tracks}, each a list of dictionaries.
static func load_all(root := "res://data") -> Dictionary:
	var found := {}
	for name: String in ["series", "teams", "drivers", "staff", "sponsors"]:
		found[name] = _read(root.path_join(name + ".json"))[name]
	found["tracks"] = []
	for file in DirAccess.get_files_at(root.path_join("tracks")):
		if file.ends_with(".json"):
			found["tracks"].append(_read(root.path_join("tracks").path_join(file)))
	return found


static func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
