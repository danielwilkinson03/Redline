class_name QuickRace
extends RefCounted
## A fast result for races the player does not watch. Uses only each entry's `rating`, the 0-100
## strength of car and driver together that TeamWorld.race_entries() supplies.
## Returns the shared race_result shape. Times are 0 and the logs are empty: nothing was timed.

const RACE_SPREAD := 6.0
const GRID_SPREAD := 4.0
const RETIRE_CHANCE := 0.06


static func run(race: Dictionary, entries: Array, laps: int, seed_text: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var cars := []
	for entry: Dictionary in entries:
		var rating: float = entry["rating"]
		var retired := rng.randf() < RETIRE_CHANCE
		cars.append({
			"car_id": entry["car_id"],
			"team_id": entry["team_id"],
			"driver_id": entry["driver_id"],
			"status": "retired" if retired else "finished",
			"dnf": retired,
			"orders_against": 0,
			"laps": rng.randi_range(0, laps - 1) if retired else laps,
			"time": 0.0,
			"best_lap": 0.0,
			"dnf_cause": ("mechanical" if rng.randf() < 0.6 else "crash") if retired else "",
			"_grid": rating + rng.randfn(0.0, GRID_SPREAD),
			"_race": rating + rng.randfn(0.0, RACE_SPREAD),
			"_lap": rating + rng.randfn(0.0, RACE_SPREAD),
		})
	cars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["_grid"] > b["_grid"])
	for i in cars.size():
		cars[i]["grid"] = i + 1
	var pole: String = cars[0]["driver_id"] if not cars.is_empty() else ""
	cars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["status"] != b["status"]:
			return a["status"] == "finished"
		return a["_race"] > b["_race"])
	var fastest := ""
	var best := -INF
	for i in cars.size():
		cars[i]["position"] = i + 1
		if cars[i]["status"] == "finished" and cars[i]["_lap"] > best:
			best = cars[i]["_lap"]
			fastest = cars[i]["driver_id"]
		for key: String in ["_grid", "_race", "_lap"]:
			cars[i].erase(key)
	return {
		"race_id": race["race_id"],
		"track_id": race["track_id"],
		"classification": cars,
		"pole_driver_id": pole,
		"fastest_lap_driver_id": fastest,
		"events": [],
		"lap_log": [],
		"weather": {},
	}
