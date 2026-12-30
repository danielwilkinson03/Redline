## Sample data for the sponsors screen. Made up.


static func get_data() -> Dictionary:
	return {
		"money": 1_840_000,
		"deals": [{"name": "Larkspur Tools", "pays": 60_000, "note": "Main sponsor. Steady deal, 7 races left."}],
		"spaces": [{"id": "main", "title": "Main"}, {"id": "side_a", "title": "Left side"}, {"id": "side_b", "title": "Right side"}],
		"offers_title": "Two spaces on the car are empty",
		"none_note": "Every space is sold. New offers come when the season ends.",
		"standing": "On paper, your team is 5th of 10 in this series.",
		"offers": [
			{"id": "brightwell", "slot": "side_a", "name": "Brightwell Tea", "kind": "safe", "pays": 45_000, "bonus": 0, "at_end": false, "target": "", "low": 315_000, "high": 315_000, "advice": ""},
			{"id": "voltane", "slot": "side_a", "name": "Voltane Batteries", "kind": "bold", "pays": 11_000, "bonus": 85_000, "at_end": false, "target": "finish a car in the top 6", "low": 77_000, "high": 672_000,
				"advice": "It beats the steady deal if you manage it in 3 of the 7 races left."},
			{"id": "tarn", "slot": "side_b", "name": "Tarn Rope", "kind": "safe", "pays": 44_000, "bonus": 0, "at_end": false, "target": "", "low": 308_000, "high": 308_000, "advice": ""},
		],
	}
