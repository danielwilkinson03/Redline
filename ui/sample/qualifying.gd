## Sample data for qualifying. Made up.


static func get_data() -> Dictionary:
	return {
		"phase": "choose",
		"headline": "The track gets faster, unless it rains",
		"grip": {"low": [0.1, 0.2, 0.32, 0.42, 0.46, 0.3, 0.15], "high": [0.2, 0.34, 0.5, 0.66, 0.8, 0.92, 0.98],
			"marks": [{"x": 0, "text": "Early"}, {"x": 3, "text": "Middle"}, {"x": 6, "text": "Late"}],
			"words": "The band is what Petra expects. It widens late because a shower may arrive."},
		"cars": [
			{"car_id": "kestrel_1", "driver": "Okafor", "color": SampleWorld.COLOR, "window": "late"},
			{"car_id": "kestrel_2", "driver": "Vrel", "color": SampleWorld.COLOR, "window": ""},
		],
		"windows": [
			{"id": "early", "title": "Early", "note": "Clear track, but slow"},
			{"id": "middle", "title": "Middle", "note": "In between: some grip, some traffic"},
			{"id": "late", "title": "Late", "note": "Usually the fastest track, but the busiest"},
		],
	}


static func get_results() -> Dictionary:
	var d := get_data()
	d.phase = "results"
	d.result_headline = "Okafor starts 5th"
	d.result_note = "Going late paid off: the rain held back, and the track was at its best. Vrel met traffic and starts 9th."
	d.results = []
	var order := ["halden_1", "cobalt_1", "halden_2", "ember_1", "me_1", "cobalt_2", "tern_1", "ember_2", "me_2", "foxglove_1", "tern_2", "foxglove_2"]
	for i in order.size():
		var who: Array = {"me_1": ["Ines Okafor", SampleWorld.COLOR], "me_2": ["Tomas Vrel", SampleWorld.COLOR]}.get(order[i], SampleWorld.RIVALS.get(order[i], []))
		d.results.append({"pos": i + 1, "name": who[0], "color": who[1], "mine": order[i].begins_with("me"), "gap": "1:21.4" if i == 0 else "+%.2f" % (i * 0.17 + 0.06)})
	return d
