## Sample data for the debrief. Made up.


static func get_data() -> Dictionary:
	return {
		"headline": "Staying out for the rain won you two places",
		"cars": [
			{"driver": "Okafor", "color": SampleWorld.COLOR, "grid": 5, "position": 3, "status": "finished"},
			{"driver": "Vrel", "color": SampleWorld.COLOR, "grid": 9, "position": 10, "status": "finished"},
		],
		"field": 12,
		"lines": [
			{"name": "Okafor", "color": SampleWorld.COLOR, "values": [5, 5, 4, 5, 5, 5, 5, 4, 3, 2, 6, 5, 4, 4, 3, 3, 3]},
			{"name": "Vrel", "color": "#a8beb2", "main": false, "values": [9, 9, 8, 8, 9, 9, 9, 8, 7, 11, 11, 11, 10, 10, 11, 10, 10]},
		],
		"marks": [{"x": 0, "text": "Start"}, {"x": 10, "text": "Rain"}, {"x": 16, "text": "Finish"}],
		"moments": [
			{"lap": 10, "places": 2, "title": "Okafor waited for the rain", "text": "Five cars had to stop twice. Okafor stopped once, straight onto wet tires.", "what_if": "Stopping on lap 7 would probably have meant 5th or 6th."},
			{"lap": 9, "places": -3, "title": "Vrel pitted one lap too soon", "text": "Fresh dry tires were no use when the rain came a lap later.", "what_if": "Waiting would probably have kept 8th or 9th."},
			{"lap": 14, "places": 1, "title": "Okafor passed Quill", "text": "Racecraft and warmer wet tires did it at the last corner."},
		],
		"learned": "Halden Motor pitted early for the third race running. Expect it again at Glasswater.",
		"earned": [{"title": "Points", "value": "+9"}, {"title": "Prize money", "value": "$210k"}, {"title": "Voltane Batteries target", "value": "Met"}],
	}
