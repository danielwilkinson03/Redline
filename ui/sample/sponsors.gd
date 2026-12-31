## Sample data for the sponsors screen. Made up.


static func get_data() -> Dictionary:
	return {
		"money": 1_840_000,
		"deals": [{"name": "Larkspur Tools", "pays": 60_000, "note": "Main sponsor. Next race: finish a car 6th or higher for $25k more. Met 2 of 3 so far."}],
		"spaces": [{"id": "main", "title": "Main"}, {"id": "side_a", "title": "Left side"}, {"id": "side_b", "title": "Right side"}],
		"offers_title": "Two spaces on the car are empty",
		"none_note": "Every space is sold. New offers come when the season ends.",
		"standing": "On paper, your team is 5th of 10 in this series.",
		"offers": [
			{"id": "brightwell", "slot": "side_a", "name": "Brightwell Tea", "kind": "safe", "pays": 45_000, "bonus": 12_000, "low": 225_000, "expected": 270_000, "high": 300_000},
			{"id": "voltane", "slot": "side_a", "name": "Voltane Batteries", "kind": "bold", "pays": 15_000, "bonus": 45_000, "low": 75_000, "expected": 245_000, "high": 480_000},
			{"id": "tarn", "slot": "side_b", "name": "Tarn Rope", "kind": "safe", "pays": 44_000, "bonus": 11_000, "low": 220_000, "expected": 262_000, "high": 290_000},
		],
	}
