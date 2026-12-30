## Sample data for the sponsors screen. Made up.


static func get_data() -> Dictionary:
	return {
		"money": 1_840_000,
		"deals": [{"name": "Larkspur Tools", "pays": 60_000, "progress": 0.3, "note": "Steady deal, 7 races left."}],
		"offers_title": "Two companies want your rear wing",
		"offers": [
			{"id": "brightwell", "name": "Brightwell Tea", "kind": "safe", "pays": 45_000, "advice": "Brightwell covers both drivers' pay for half the season."},
			{"id": "voltane", "name": "Voltane Batteries", "kind": "bold", "pays": 130_000, "target": "finish in the top 6", "advice": "You have finished in the top 6 in 2 of 3 races this season."},
		],
	}
