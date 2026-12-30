## Sample data for the staff screen. Made up.


static func get_data() -> Dictionary:
	return {
		"money": 1_840_000,
		"staff": [
			{"id": "engineer", "role": "Race engineer", "name": "Petra Lund", "skill": 64, "pay": 18_000, "exit_cost": 90_000, "effect": "Tire forecasts are usually right to within 3 laps.",
				"candidates": [
					{"id": "e1", "name": "Hugo Banerjee", "skill": 73, "note": "Reads rain well.", "pay": 27_000},
					{"id": "e2", "name": "Silke Marrow", "skill": 58, "note": "Cheaper, still learning.", "pay": 11_000}]},
			{"id": "designer", "role": "Designer", "name": "Oskar Fenn", "skill": 51, "pay": 15_000, "exit_cost": 60_000, "effect": "New parts take the normal time to build.", "candidates": []},
			{"id": "crew_chief", "role": "Crew chief", "name": "Dalia Roux", "skill": 78, "pay": 16_000, "exit_cost": 80_000, "effect": "A careful stop takes about 3.1 seconds. Quick stops go wrong 1 time in 12.",
				"candidates": [{"id": "c1", "name": "Ivo Hartnell", "skill": 69, "note": "Steady hands.", "pay": 12_000}]},
		],
	}
