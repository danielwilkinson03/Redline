## Sample data for the menu. Made up.


static func get_data() -> Dictionary:
	return {
		"points": SampleWorld.menu_loop(),
		"ribbons": [
			{"t": 0.10, "color": SampleWorld.COLOR, "mine": true}, {"t": 0.13, "color": "#6fd3ff"},
			{"t": 0.30, "color": "#ff8fb3"}, {"t": 0.47, "color": "#7f8cff", "pace": 1.03},
			{"t": 0.50, "color": SampleWorld.COLOR, "mine": true}, {"t": 0.68, "color": "#b9f27c"},
			{"t": 0.86, "color": "#d79bff", "pace": 0.97},
		],
		"continue": {"note": "Kestrel Works, round 4 of 10"},
		"smoothness_test": ResourceLoader.exists("res://perf/smoothness_test.tscn"),
		"note": "Preview: every screen shows sample data for now.",
	}
