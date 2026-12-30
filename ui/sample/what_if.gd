## Sample data for the what-if screen. Made up.
## phase: "choose" to pick a moment, or "result" to compare a replay with the real race.
## state: "waiting" while the race is rebuilt, "ready", or "broken" if it can't be.


static func get_data() -> Dictionary:
	var laps := []
	for lap in range(1, 17):
		laps.append({"lap": lap, "note": "Okafor was %s, Vrel was 9th" % ("5th" if lap < 8 else "3rd")})
	return {
		"phase": "choose", "state": "ready", "lap": 9, "laps": laps,
		"moments": [
			{"id": "0", "lap": 9, "title": "Okafor waited for the rain", "note": "Take over from lap 9"},
			{"id": "1", "lap": 8, "title": "Vrel pitted one lap too soon", "note": "Take over from lap 8"},
			{"id": "2", "lap": 13, "title": "Okafor passed Quill", "note": "Take over from lap 13"},
		],
	}


static func get_result() -> Dictionary:
	return {
		"phase": "result", "headline": "Vrel does better this way: 7th, not 10th", "from": 8, "field": 12,
		"cars": [
			{"car_id": "kestrel_1", "name": "Okafor", "color": SampleWorld.COLOR, "real": "3rd", "replay": "4th", "verdict": "1 place worse", "tone": -1,
				"real_stops": "Lap 10 for wet tires", "replay_stops": "Lap 10 for wet tires",
				"real_places": [5, 5, 4, 5, 5, 5, 5, 4, 3, 2, 6, 5, 4, 4, 3, 3, 3], "replay_places": [5, 5, 4, 5, 5, 5, 5, 4, 3, 2, 6, 6, 5, 5, 4, 4, 4]},
			{"car_id": "kestrel_2", "name": "Vrel", "color": SampleWorld.COLOR, "real": "10th", "replay": "7th", "verdict": "3 places better", "tone": 1,
				"real_stops": "Lap 9 for steady tires, lap 11 for wet tires", "replay_stops": "Lap 10 for wet tires",
				"real_places": [9, 9, 8, 8, 9, 9, 9, 8, 7, 11, 11, 11, 10, 10, 11, 10, 10], "replay_places": [9, 9, 8, 8, 9, 9, 9, 8, 7, 7, 9, 9, 8, 8, 7, 7, 7]},
		],
	}
