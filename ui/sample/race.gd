## Sample data for the pit wall. Made up. `state` is a race_state, as described
## in docs/ARCHITECTURE.md.

const ORDER := ["halden_1", "cobalt_1", "ember_1", "halden_2", "kestrel_1", "cobalt_2", "tern_1", "ember_2", "kestrel_2", "foxglove_1", "tern_2", "foxglove_2"]


static func get_data() -> Dictionary:
	var cars := {"kestrel_1": {"name": "Okafor", "color": SampleWorld.COLOR}, "kestrel_2": {"name": "Vrel", "color": SampleWorld.COLOR}}
	for id: String in SampleWorld.RIVALS:
		cars[id] = {"name": SampleWorld.RIVALS[id][0].get_slice(" ", 1), "color": SampleWorld.RIVALS[id][1]}
	var running := []
	var at := 2300.0
	for i in ORDER.size():
		var mine: bool = ORDER[i].begins_with("kestrel")
		var gap := 0.0 if i == 0 else 0.6 + fmod(i * 1.7, 2.4)
		at -= gap * 52.0
		running.append({"car_id": ORDER[i], "position": i + 1, "lap": 7, "lap_m": fposmod(at, 4000.0), "status": "racing",
			"tire": ["sprint", "steady", "steady"][i % 3] if not mine else ("sprint" if i == 4 else "steady"),
			"tire_wear": 0.7 if i == 4 else 0.35, "pace": "attack" if i == 4 else "steady", "gap_ahead_s": gap,
			"fuel_laps": 10.6 if i == 4 else 9.7, "tire_laps_low": 2.0 if i == 4 else 4.2, "tire_laps_high": 4.0 if i == 4 else 6.8})
	return {
		"state": {"t": 520.0, "lap": 7, "laps": 16, "phase": "racing", "rain": 0.0, "wetness": 0.0, "cars": running},
		"cars": cars,
		"mine": ["kestrel_1", "kestrel_2"],
		"track_points": SampleWorld.loop("cinder_quay"),
		"track_length_m": 4000.0,
		"weather": {"icon": "cloud", "words": "Dry. Rain likely in 3 to 6 laps"},
		"paused": false,
		"speed": 1,
		"orders": {},
		"call": null,
		"sample": true,
		"pit": {
			"kestrel_1": _pit("Back out 8th to 10th", "Stopping now puts Okafor back out 8th to 10th, just behind Vrel."),
			"kestrel_2": _pit("Back out 11th or 12th", "Stopping now puts Vrel back out 11th or 12th, with a clear track ahead."),
		},
	}


static func _pit(hint: String, rejoin: String) -> Dictionary:
	return {"hint": hint, "rejoin": rejoin, "booked": null, "suggested": "steady",
		"careful": "About 3.1 seconds", "quick": "About 2.4, may go wrong",
		"tires": [
			{"id": "sprint", "title": "Soft", "tire": "sprint", "note": "5 to 7 laps"},
			{"id": "steady", "title": "Hard", "tire": "steady", "note": "8 to 11 laps"},
			{"id": "wet", "title": "Wet", "tire": "wet", "note": "Rain only"},
		]}


static func get_call() -> Dictionary:
	var d := get_data()
	d.call = {"id": "tires_7", "car_id": "kestrel_1", "from": "Okafor on the radio", "text": "The rears are going. I can hold this for two laps, maybe three.",
		"trust": "Okafor has called tire wear right 4 times out of 5.",
		"options": [
			{"id": "pit", "title": "Pit this lap", "note": "Fresh tires, back out 8th to 10th"},
			{"id": "stay", "title": "Stay out and save", "note": "Hold 5th, hope the rain comes by lap 10"},
		]}
	return d
