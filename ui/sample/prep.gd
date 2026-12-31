## Sample data for race preparation. Made up.


static func get_data() -> Dictionary:
	return {
		"grid_set": false,
		"track": {"name": "Cinder Quay", "points": SampleWorld.loop("cinder_quay"), "laps": 16},
		"problem": {"title": "One stop or two?", "text": "Both take almost the same time here. Choose the one that keeps your cars out of traffic, and be ready to switch if a rival commits first."},
		"demands": [
			{"title": "Tire wear", "word": "High", "value": 0.8},
			{"title": "Power", "word": "Medium", "value": 0.55},
			{"title": "Passing", "word": "Hard", "value": 0.25},
		],
		"goals": [{"sponsor": "Voltane Batteries", "text": "Finish a car 4th or higher", "pay": 48_000}, {"sponsor": "Harbor Rope Co", "text": "Finish ahead of Halden Motor", "pay": 26_000}],
		"forecast": {"low": [0, 0, 0.05, 0.1, 0.2, 0.25, 0.2, 0.1], "high": [0.05, 0.1, 0.2, 0.4, 0.65, 0.7, 0.6, 0.45],
			"marks": [{"x": 0, "text": "Start"}, {"x": 4, "text": "Lap 9"}, {"x": 7, "text": "Finish"}],
			"words": "Petra thinks rain is possible from lap 7, but is not sure. More practice laps here would narrow this."},
		"practice": {"done": false, "focus": "", "options": [
			{"id": "all", "title": "A bit of everything", "note": "Every forecast gets a little narrower"},
			{"id": "tires", "title": "Tires", "note": "Know much better how long each set lasts"},
			{"id": "rain", "title": "The sky", "note": "See rain coming more clearly"},
			{"id": "pit", "title": "Pit stops", "note": "Know better where a stop would leave you"},
		]},
		"cars": [
			{"car_id": "kestrel_1", "driver": "Okafor", "color": SampleWorld.COLOR, "note": "Hard on tires", "gears": "acceleration", "aero": "cornering", "advice": _advice("guess", "likely"), "start_tire": "sprint", "plan": "two"},
			{"car_id": "kestrel_2", "driver": "Vrel", "color": SampleWorld.COLOR, "note": "Easy on tires", "gears": "neutral", "aero": "cornering", "advice": _advice("likely", "certain"), "start_tire": "steady", "plan": "one"},
		],
		"tires": {"kestrel_1": _tires(), "kestrel_2": _tires()},
		"plans": {
			"kestrel_1": [
				{"id": "two", "title": "Two stops", "note": "Quick laps, but you must pass cars twice.", "stints": [{"tire": "sprint", "laps": 5}, {"tire": "sprint", "laps": 5}, {"tire": "sprint", "laps": 6}]},
				{"id": "one", "title": "One stop", "note": "Keeps your place on track. Tires will be thin at the end.", "stints": [{"tire": "sprint", "laps": 6}, {"tire": "steady", "laps": 10}]},
			],
			"kestrel_2": [
				{"id": "one", "title": "One stop", "note": "Suits a driver who saves tires.", "stints": [{"tire": "steady", "laps": 9}, {"tire": "steady", "laps": 7}]},
				{"id": "rain", "title": "Wait for rain", "note": "Stay out and switch once, straight to wet tires.", "stints": [{"tire": "steady", "laps": 10}, {"tire": "wet", "laps": 6}]},
			],
		},
	}


## Once qualifying is over.
static func get_grid_set() -> Dictionary:
	return get_data().merged({"grid_set": true}, true)


static func _advice(gears_sure: String, aero_sure: String) -> Dictionary:
	return {"who": "Petra", "gears": "acceleration", "aero": "cornering", "gears_sure": gears_sure, "aero_sure": aero_sure}


static func _tires() -> Array:
	return [
		{"id": "sprint", "title": "Soft", "tire": "sprint", "note": "Fast, 5 to 7 laps"},
		{"id": "steady", "title": "Hard", "tire": "steady", "note": "8 to 11 laps"},
		{"id": "wet", "title": "Wet", "tire": "wet", "note": "Rain only"},
	]
