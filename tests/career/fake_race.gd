class_name FakeRace
extends RefCounted
## Stands in for the live race: random progress that only matches if every digit is restored.

const SAVE_VERSION := 1

var lap := 0
var progress := {}
var setup := {}
var rng := RandomNumberGenerator.new()


static func make(race_setup: Dictionary) -> FakeRace:
	var race := FakeRace.new()
	race.setup = race_setup
	race.rng.seed = race_setup["seed"]
	for entry: Dictionary in race_setup["entries"]:
		race.progress[entry["car_id"]] = 0.0
	return race


func run_lap() -> void:
	lap += 1
	for car: String in progress:
		progress[car] = progress[car] * 1.0000001 + rng.randf() + setup["entries"][0]["rating"] / 3.0


func run_to_end() -> Dictionary:
	while lap < setup["laps"]:
		run_lap()
	var entries: Array = setup["entries"].duplicate()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return progress[a["car_id"]] > progress[b["car_id"]])
	var rows := []
	for i in entries.size():
		rows.append({"position": i + 1, "car_id": entries[i]["car_id"], "team_id": entries[i]["team_id"],
			"driver_id": entries[i]["driver_id"], "status": "finished", "progress": progress[entries[i]["car_id"]]})
	return {"race_id": setup["race_id"], "track_id": setup["track"]["id"], "classification": rows,
		"pole_driver_id": rows[0]["driver_id"], "fastest_lap_driver_id": rows[0]["driver_id"]}


func to_dict() -> Dictionary:
	return {"phase": "race", "lap": lap, "progress": progress.duplicate(), "setup": setup.duplicate(true),
		"seed": rng.seed, "state": rng.state}


static func from_dict(data: Dictionary) -> FakeRace:
	if data.get("broken", false):
		return null
	var race := FakeRace.new()
	race.lap = data["lap"]
	race.progress = data["progress"].duplicate()
	race.setup = data["setup"].duplicate(true)
	race.rng.seed = data["seed"]
	race.rng.state = data["state"]
	return race


static func migrate(data: Dictionary, _from_version: int) -> Dictionary:
	return data
