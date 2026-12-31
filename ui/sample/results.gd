## Sample data for the results of a race. Made up.


static func get_data() -> Dictionary:
	var tables := UiApp.sample("standings")
	return {
		"title": "Cinder Quay", "series": "foundry_cup", "subtitle": "Foundry Cup, round 4 of 8", "table_subtitle": "Foundry Cup, season 1",
		"pages": ["race", "drivers", "teams", "earned"], "won": false, "scored": true, "done": "Continue",
		"podium": [{"id": "halden_1", "name": "M. Solheim", "color": "#6fd3ff"}, {"id": "cobalt_1", "name": "R. Quill", "color": "#7f8cff"}, {"id": "kestrel_1", "name": "I. Okafor", "color": SampleWorld.COLOR}],
		"order": _order(), "notes": [{"title": "Fastest lap", "value": "R. Quill, 1:02.318"}, {"title": "Started first", "value": "M. Solheim"}],
		"drivers": tables.drivers, "teams": tables.teams,
		"earned": {
			"goals": [
				{"sponsor": "Voltane Batteries", "text": "Finish a car 4th or higher", "pay": 48_000, "met": true},
				{"sponsor": "Harbor Rope Co", "text": "Finish ahead of Halden Motor", "pay": 26_000, "met": false},
			],
			"lines": [{"title": "Prize money", "amount": 64_000}, {"title": "Sponsors' goals", "amount": 48_000}, {"title": "Repairs", "amount": -21_000}],
			"total": 91_000, "money": 1_931_000, "popularity": [52, 54],
		},
	}


static func _order() -> Array:
	var names := [["halden_1", "M. Solheim", "#6fd3ff", 0, 30], ["cobalt_1", "R. Quill", "#7f8cff", 2, 24], ["kestrel_1", "I. Okafor", SampleWorld.COLOR, 2, 20], ["halden_2", "O. Brandvik", "#6fd3ff", -2, 17],
		["ember_1", "S. Whitlock", "#ff8fb3", 0, 14], ["cobalt_2", "N. Castellane", "#7f8cff", 0, 12], ["tern_1", "B. Ostrow", "#b9f27c", 1, 10], ["ember_2", "J. Pereval", "#ff8fb3", -1, 8],
		["foxglove_1", "A. Kinvara", "#d79bff", 3, 6], ["kestrel_2", "T. Vrel", SampleWorld.COLOR, -1, 4], ["tern_2", "L. Marchetti-Vane", "#b9f27c", 0, 2], ["foxglove_2", "T. Lindqvist", "#d79bff", 0, 0]]
	var out := []
	for i in names.size():
		var n: Array = names[i]
		var gone: bool = i == names.size() - 1
		out.append({"id": n[0], "place": 0 if gone else i + 1, "name": n[1], "color": n[2], "mine": n[2] == SampleWorld.COLOR, "moved": n[3], "points": n[4],
			"gap": "Broke down" if gone else "13:04.512" if i == 0 else "+%.3f" % (i * 3.217)})
	return out
