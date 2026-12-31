class_name Shapes
extends RefCounted
## Checks the data that passes between parts of the game. docs/ARCHITECTURE.md explains
## each field. Change both together.

## Field types: text, number, whole, flag, dict, list, any, rating (0 to 100),
## fraction (0 to 1), signed (-1 to 1), color, "a|b|c" (one of these words), "[shape]" (a list of a shape),
## or a shape's name. A "?" after a field's name makes it optional, and after a type
## allows null.
const SHAPES := {
	"driver": {
		"id": "text", "name": "text", "code": "text", "speed": "rating", "tire_care": "rating",
		"racecraft": "rating", "wet": "rating", "nerve": "rating", "trust": "rating", "honesty?": "rating", "radio?": "dict",
	},
	"car": {"power": "rating", "grip": "rating", "cooling": "rating", "reliability": "rating"},
	"crew": {"engineer": "rating", "pit_crew": "rating"},
	"habits": {"rain_gamble": "fraction", "early_pit": "fraction", "aggression": "fraction"},
	"planned_stop": {"lap": "whole", "tire": "sprint|steady|wet"},
	"entry": {
		"car_id": "text", "team_id": "text", "team_name": "text", "color": "color",
		"paint?": "color", "trim?": "color", "is_player": "flag", "driver": "driver", "car": "car", "crew": "crew",
		"habits": "habits", "style?": "text", "reads?": "dict", "grid?": "whole", "start_tire?": "sprint|steady|wet",
		"setup?": "signed", "gears?": "acceleration|neutral|top_speed", "aero?": "cornering|neutral|straights",
		"plan?": "[planned_stop]", "practice?": "dict",
	},
	"pit_lane": {"entry_m": "number", "exit_m": "number", "points": "list"},
	"track": {
		"id": "text", "name": "text", "length_m": "number", "spacing_m": "number",
		"race_laps": "whole", "points": "list", "pit_lane": "pit_lane", "demands": "dict",
		"weather": "dict", "surface": "dict", "corners": "list", "overtaking_zones": "list",
	},
	"race_setup": {
		"race_id": "text", "series_id": "text", "seed": "whole", "laps": "whole",
		"rules": "dict", "player_team_id": "text", "track": "track", "entries": "[entry]", "event?": "text",
	},
	"command": {
		"type": "pace|pit|cancel_pit|order|answer|send|cancel_lap|auto", "car_id": "text", "value?": "text",
		"tire?": "sprint|steady|wet", "crew?": "careful|quick", "laps?": "whole",
		"gears?": "acceleration|neutral|top_speed", "aero?": "cornering|neutral|straights",
	},
	"car_state": {
		"car_id": "text", "driver_id": "text", "team_id": "text", "position": "whole",
		"lap": "whole", "lap_m": "number", "lateral": "signed", "speed": "number",
		"status": "racing|pit_lane|pit_box|finished|out", "tire": "sprint|steady|wet",
		"tire_wear": "fraction", "tire_age": "number", "fuel_laps": "number",
		"pace": "save|steady|attack", "stops": "whole", "gap_leader_s": "number",
		"gap_ahead_s": "number", "last_lap_s": "number", "best_lap_s": "number",
		"tire_laps_low": "number", "tire_laps_high": "number", "radio?": "dict?",
	},
	"race_state": {
		"t": "number", "lap": "whole", "laps": "whole", "phase": "grid|racing|finished",
		"rain": "fraction", "wetness": "fraction", "cars": "[car_state]",
	},
	"qualifying_car": {
		"car_id": "text", "driver_id": "text", "team_id": "text", "position": "whole",
		"phase": "garage|out_lap|flying|in_lap|done", "on_track": "flag", "lap_m": "number",
		"lateral": "signed", "speed": "number", "tire": "text", "pace": "save|steady|attack",
		"time_s": "number", "gap_best_s": "number", "lap_clock_s": "number", "last_lap_s": "number",
		"sectors": "list", "laps_set": "whole", "run_lap": "whole", "run_laps": "whole", "attempts_left": "whole",
		"ready_s": "number", "can_send": "flag", "cancel_is_final": "flag", "auto": "flag", "gears": "acceleration|neutral|top_speed",
		"aero": "cornering|neutral|straights",
	},
	"qualifying_state": {
		"t": "number", "duration": "number", "last_call_s": "number", "phase": "qualifying|finished",
		"rain": "fraction", "wetness": "fraction", "track_gain": "fraction", "cars_on_track": "whole",
		"cars": "[qualifying_car]",
	},
	"event": {
		"t": "number", "lap": "whole", "type": "text", "car_id": "text", "other_id?": "text",
		"reason?": "text", "data?": "dict",
	},
	"result_row": {
		"position": "whole", "car_id": "text", "team_id": "text", "driver_id": "text",
		"status": "text", "laps": "whole", "time": "number", "best_lap": "number",
		"grid": "whole", "dnf": "flag", "dnf_cause": "text", "orders_against": "any",
		"points?": "number", "radio_right?": "whole", "radio_wrong?": "whole", "trust_change?": "number",
	},
	"race_result": {
		"race_id": "text", "track_id": "text", "classification": "[result_row]",
		"pole_driver_id": "text", "fastest_lap_driver_id": "text", "events": "[event]",
		"lap_log": "any", "weather": "any", "wet?": "flag",
	},
	"save": {
		"format": "whole", "app_version": "text", "saved_at": "number", "about": "dict",
		"career": "saved_part", "team": "saved_part", "race": "saved_part?",
	},
	"saved_part": {"version": "whole", "data": "dict"},
}

const MAX_SEED := 4294967295
## JSON holds numbers as floats, which lose whole numbers past this.
const MAX_WHOLE := 9007199254740992


## Returns what is wrong with a value, or an empty list if it is good.
static func check(shape: String, value: Variant) -> Array[String]:
	var problems: Array[String] = []
	if not SHAPES.has(shape):
		problems.append("there is no shape called %s" % shape)
		return problems
	_check_type(shape, value, "", problems)
	_check_plain(value, "", problems)
	if problems.is_empty():
		_check_sense(shape, value, problems)
	return problems


static func _check_type(type: String, value: Variant, path: String, problems: Array[String]) -> void:
	if type.ends_with("?"):
		if value == null:
			return
		type = type.trim_suffix("?")
	if SHAPES.has(type):
		if not value is Dictionary:
			problems.append("%s should be a %s" % [_name(path), type])
			return
		for key: String in SHAPES[type]:
			var field := key.trim_suffix("?")
			if value.has(field):
				_check_type(SHAPES[type][key], value[field], _join(path, field), problems)
			elif field == key:
				problems.append("%s is missing" % _join(path, field))
		return
	if type.begins_with("["):
		if not value is Array:
			problems.append("%s should be a list" % _name(path))
			return
		var inner := type.trim_prefix("[").trim_suffix("]")
		for i in value.size():
			_check_type(inner, value[i], "%s[%d]" % [path, i], problems)
		return
	if not _is_type(type, value):
		problems.append("%s should be %s, not %s" % [_name(path), type, str(value).left(40)])


static func _is_type(type: String, value: Variant) -> bool:
	match type:
		"any":
			return true
		"text":
			return value is String
		"number":
			return _is_number(value)
		"whole":
			return _is_number(value) and value == floorf(value)
		"flag":
			return value is bool
		"dict":
			return value is Dictionary
		"list":
			return value is Array
		"rating":
			return _is_number(value) and value >= 0 and value <= 100
		"fraction":
			return _is_number(value) and value >= 0 and value <= 1
		"signed":
			return _is_number(value) and value >= -1 and value <= 1
		"color":
			return value is String and RegEx.create_from_string("^#[0-9a-fA-F]{6}$").search(value) != null
	return "|" in type and value is String and value in type.split("|")


static func _is_number(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value))


## Everything must survive being saved as JSON.
static func _check_plain(value: Variant, path: String, problems: Array[String]) -> void:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_STRING:
			pass
		TYPE_INT:
			if value > MAX_WHOLE or value < -MAX_WHOLE:
				problems.append("%s is too big for JSON, so store it as text" % _name(path))
		TYPE_FLOAT:
			if not is_finite(value):
				problems.append("%s is not a finite number" % _name(path))
		TYPE_ARRAY:
			for i in value.size():
				_check_plain(value[i], "%s[%d]" % [path, i], problems)
		TYPE_DICTIONARY:
			for key: Variant in value:
				if not key is String:
					problems.append("%s has a key that is not text: %s" % [_name(path), key])
				_check_plain(value[key], _join(path, str(key)), problems)
		_:
			problems.append("%s is a %s, which can't be saved as JSON" % [_name(path), type_string(typeof(value))])


## Rules that involve more than one field.
static func _check_sense(shape: String, value: Dictionary, problems: Array[String]) -> void:
	match shape:
		"track":
			_check_track(value, "", problems)
		"race_setup":
			_check_track(value.track, "track", problems)
			if value.seed < 0 or value.seed > MAX_SEED:
				problems.append("seed should be 0 to %d" % MAX_SEED)
			if value.laps < 1:
				problems.append("laps should be at least 1")
			if value.entries.is_empty():
				problems.append("entries is empty")
			_check_unique(value.entries, "car_id", "entries", problems)
			_check_unique(value.entries.map(func(entry: Dictionary) -> Dictionary: return entry.driver),
					"id", "entries' drivers", problems)
			if value.player_team_id and not value.entries.any(func(entry: Dictionary) -> bool: return entry.is_player):
				problems.append("no entry belongs to the player, but player_team_id is set")
			var slots := []
			for entry: Dictionary in value.entries:
				if entry.has("grid"):
					if int(entry.grid) in slots or entry.grid < 1 or entry.grid > value.entries.size():
						problems.append("grid place %d is repeated or out of range" % int(entry.grid))
					slots.append(int(entry.grid))
				if entry.is_player != (entry.team_id == value.player_team_id):
					problems.append("%s is_player does not match player_team_id" % entry.car_id)
				for stop: Dictionary in entry.get("plan", []):
					if stop.lap < 1 or stop.lap > value.laps:
						problems.append("%s plans a stop on lap %d of %d" % [entry.car_id, int(stop.lap), int(value.laps)])
		"race_state":
			_check_order(value.cars, "cars", problems)
		"race_result":
			_check_order(value.classification, "classification", problems)
		"command":
			_check_command(value, problems)


static func _check_track(track: Dictionary, path: String, problems: Array[String]) -> void:
	var points: Array = track.points
	if points.size() < 3:
		problems.append("%s needs at least 3" % _join(path, "points"))
	for i in points.size():
		if not _is_point(points[i], 5):
			problems.append("%s[%d] should be [x, y, z, width_m, bank_deg]" % [_join(path, "points"), i])
			return
		if points[i][3] <= 0:
			problems.append("%s[%d] should have a width above 0" % [_join(path, "points"), i])
			return
	if track.race_laps < 1:
		problems.append("%s should be at least 1" % _join(path, "race_laps"))
	if track.pit_lane.points.size() < 2:
		problems.append("%s needs at least 2" % _join(path, "pit_lane.points"))
	for i in track.pit_lane.points.size():
		if not _is_point(track.pit_lane.points[i], 3):
			problems.append("%s[%d] should be [x, y, z]" % [_join(path, "pit_lane.points"), i])
			return
	if track.spacing_m <= 0 or absf(points.size() * track.spacing_m - track.length_m) > track.spacing_m:
		problems.append("%s does not match the number of points and spacing_m" % _join(path, "length_m"))
	for key: String in ["entry_m", "exit_m"]:
		if track.pit_lane[key] < 0 or track.pit_lane[key] >= track.length_m:
			problems.append("%s is not on the lap" % _join(path, "pit_lane." + key))


static func _is_point(point: Variant, size: int) -> bool:
	return point is Array and point.size() == size and point.all(_is_number)


static func _check_order(rows: Array, name: String, problems: Array[String]) -> void:
	_check_unique(rows, "car_id", name, problems)
	for i in rows.size():
		if int(rows[i].position) != i + 1:
			problems.append("%s[%d] should be in position %d" % [name, i, i + 1])


static func _check_unique(rows: Array, field: String, name: String, problems: Array[String]) -> void:
	var seen := {}
	for row: Dictionary in rows:
		if seen.has(row[field]):
			problems.append("%s has %s twice" % [name, row[field]])
		seen[row[field]] = true


static func _check_command(command: Dictionary, problems: Array[String]) -> void:
	match command.type:
		"pace":
			if command.get("value") not in ["save", "steady", "attack"]:
				problems.append("pace needs a value of save, steady or attack")
		"order":
			if command.get("value") not in ["none", "hold", "let_by"]:
				problems.append("order needs a value of none, hold or let_by")
		"answer":
			if command.get("value") not in ["agree", "refuse"]:
				problems.append("answer needs a value of agree or refuse")
		"pit":
			if not command.has("tire") or not command.has("crew"):
				problems.append("pit needs a tire and a crew")


static func _join(path: String, field: String) -> String:
	return "%s.%s" % [path, field] if path else field


static func _name(path: String) -> String:
	return path if path else "the value"
