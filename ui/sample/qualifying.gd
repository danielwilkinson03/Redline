## Sample data for qualifying. Made up. `state` is a qualifying_state, as described in
## docs/ARCHITECTURE.md, with two more facts for each car: `mark`, how its latest sector went, and
## `split`, how its lap compares so far.

const Race := preload("res://ui/sample/race.gd")
const PHASES := ["garage", "flying", "in_lap", "garage", "flying", "out_lap", "flying", "garage", "garage", "flying", "garage", "garage"]


static func get_data() -> Dictionary:
	var race := Race.get_data()
	var cars := []
	for i in Race.ORDER.size():
		var phase: String = PHASES[i]
		var out := phase in ["flying", "out_lap", "in_lap"]
		var no_time := i >= 9
		cars.append({"car_id": Race.ORDER[i], "position": i + 1, "phase": phase, "on_track": out, "lap_m": 300.0 + fmod(i * 930.0, 3600.0) if out else 0.0,
			"tire": "" if i == 11 else "sprint", "time_s": 0.0 if no_time else 81.43 + i * 0.17, "gap_best_s": 0.0 if no_time else i * 0.17,
			"lap_clock_s": 34.3 + i if phase == "flying" else 0.0, "last_lap_s": 0.0 if no_time else 81.9 + i * 0.2,
			"laps_set": 0 if no_time else 1 + i % 3, "run_lap": 1, "run_laps": 2, "attempts_left": 2 if i < 9 else 3, "ready_s": 0.0,
			"can_send": phase == "garage", "cancel_is_final": false, "auto": false, "gears": "neutral", "aero": "neutral",
			"mark": ["best", "better", "set", "set", "better"][i % 5] if i < 10 else "", "split": "-0.12 so far" if i == 4 else ""})
	var advice := {"who": "Petra", "gears": "acceleration", "aero": "cornering", "gears_sure": "guess", "aero_sure": "likely"}
	var tires := [
		{"id": "sprint", "title": "Soft", "tire": "sprint", "note": "The quickest"},
		{"id": "steady", "title": "Hard", "tire": "steady", "note": "Slower"},
		{"id": "wet", "title": "Wet", "tire": "wet", "note": "Rain only"},
	]
	var fresh := {"gears": "acceleration", "aero": "cornering", "advice": advice, "tires": tires, "tire": "sprint", "laps": 2, "previous": [], "compared": ""}
	return {
		"phase": "live", "title": "Cinder Quay qualifying", "speeds": [1, 4, 10], "sample": true,
		"state": {"t": 210.0, "duration": 720.0, "last_call_s": 650.0, "phase": "qualifying", "rain": 0.0, "wetness": 0.0, "cars": cars},
		"cars": race.cars, "mine": race.mine, "track_points": race.track_points, "track_length_m": race.track_length_m,
		"weather": {"icon": "cloud", "words": "Dry. Rain possible in 4 to 7 minutes"},
		"paused": false, "speed": 4,
		"radio": {"id": 1, "text": "Okafor is starting a flying lap.", "bad": false},
		"garage": {"kestrel_1": fresh, "kestrel_2": fresh.merged({"gears": "neutral", "previous": [
			{"lap": 3, "time": "1:22.79", "tire": "Soft", "gears": "Neutral", "aero": "Cornering", "best": true},
			{"lap": 2, "time": "1:23.31", "tire": "Soft", "gears": "Neutral", "aero": "Neutral", "best": false},
			{"lap": 1, "time": "1:23.12", "tire": "Soft", "gears": "Neutral", "aero": "Neutral", "best": false},
		], "compared": "Lap 3 was 0.33 seconds faster than lap 1. Only the setup was different, so that is what it was worth."}, true)},
	}


## The time is up.
static func get_over() -> Dictionary:
	var d := get_data()
	d.state.t = 742.0
	d.state.phase = "finished"
	d.finish = "Okafor starts 5th. Vrel starts 9th."
	return d


static func get_results() -> Dictionary:
	var d := {
		"phase": "results",
		"track": "Cinder Quay",
		"result_headline": "Okafor starts 5th",
		"result_note": "Okafor had a clean lap. Vrel starts 9th. Vrel lost about 0.4 seconds in traffic.",
		"results": [],
	}
	var teams := {"halden": "Halden Works", "cobalt": "Cobalt Line", "ember": "Ember Racing", "tern": "Tern Autosport", "foxglove": "Foxglove"}
	for i in Race.ORDER.size():
		var id: String = Race.ORDER[i]
		var who: Array = {"kestrel_1": ["Ines Okafor", SampleWorld.COLOR], "kestrel_2": ["Tomas Vrel", SampleWorld.COLOR]}.get(id, SampleWorld.RIVALS.get(id, []))
		d.results.append({"pos": i + 1, "name": who[0], "color": who[1], "mine": id.begins_with("kestrel"), "standing": (i * 7 + 3) % Race.ORDER.size() + 1, "gap": "1:21.43" if i == 0 else "+%.2f" % (i * 0.17),
			"person": {"kestrel_1": "okafor", "kestrel_2": "vrel"}.get(id, id), "team": teams.get(id.get_slice("_", 0), "Kestrel"), "tire": "sprint" if i % 3 != 1 else "steady"})
	return d
