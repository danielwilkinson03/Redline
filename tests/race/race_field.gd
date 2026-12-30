extends RefCounted
## A made-up field of 20 cars for tests and balance runs.

const TRACKS := "res://data/tracks/"


static func track(id: String = "cinder_quay") -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(TRACKS + id + ".json"))


static func track_ids() -> Array[String]:
	var ids: Array[String] = []
	for file in DirAccess.get_files_at(TRACKS):
		if file.ends_with(".json"):
			ids.append(file.get_basename())
	return ids


## The same 20 cars every time. `spread` is how far ratings vary either side of 50.
static func setup(race_seed: int = 1, track_id: String = "cinder_quay", spread: float = 12.0) -> Dictionary:
	var road := track(track_id)
	var entries: Array[Dictionary] = []
	for i in 20:
		var team := i / 2
		var form := (9.5 - i) / 9.5 * spread
		entries.append({
			"car_id": "t%d_%d" % [team + 1, i % 2 + 1], "team_id": "t%d" % (team + 1), "team_name": "Test team %d" % (team + 1),
			"color": "#3366cc", "is_player": false,
			"driver": {
				"id": "d%d" % (i + 1), "name": "Driver %d" % (i + 1), "code": "D%02d" % (i + 1), "speed": 50 + form,
				"tire_care": 38 + (i * 7) % 25, "racecraft": 38 + (i * 11) % 25, "wet": 38 + (i * 5) % 25,
				"nerve": 38 + (i * 13) % 25, "trust": 50,
			},
			"car": {"power": 50 + form, "grip": 50 + form, "cooling": 50, "reliability": 50},
			"crew": {"engineer": 50, "pit_crew": 50},
			"habits": {"rain_gamble": (team * 3 % 10) / 9.0, "early_pit": (team * 7 % 10) / 9.0, "aggression": (team * 9 % 10) / 9.0},
			"grid": i + 1,
		})
	return {
		"race_id": "test", "series_id": "test", "seed": race_seed, "laps": int(road["race_laps"]), "rules": {},
		"player_team_id": "", "track": road, "entries": entries,
	}


static func set_weather(race_setup: Dictionary, rain_chance: float, safety_car_chance: float = 0.0) -> void:
	race_setup["track"]["weather"]["rain_chance"] = rain_chance
	race_setup["track"]["safety_car_chance"] = safety_car_chance


## Gives one car to the player.
static func give_player(race_setup: Dictionary, index: int, start_tire: String = "steady", plan: Array = []) -> void:
	var entry: Dictionary = race_setup["entries"][index]
	entry["is_player"] = true
	entry["start_tire"] = start_tire
	entry["plan"] = plan


## A result as text for comparing. Whole numbers that have been through JSON become decimals,
## so both sides take the same trip first.
static func fingerprint(result: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(result, "", true, true)), "", true, true)
