## Sample data for the staff screen. Made up.
## `changes` are [what, now, after, good or bad]. A `renewal` is the person who has the job.


static func get_data() -> Dictionary:
	var effect := {"now": 1_750_000, "expected": 1_980_000, "before": 2_150_000}
	return {
		"money": 1_840_000,
		"staff": [
			{"id": "race_engineer", "role": "Race engineer", "name": "Petra Lund", "empty": false, "skill": 64, "pay": 180_000, "contract": "ends this season", "effect": "Forecasts tire life and rain. The better they are, the narrower the range you see.", "out_of_reach": 2,
				"candidates": [
					{"id": "e0", "name": "Petra Lund", "skill": 64, "note": "Reads tires well.", "pay": 190_000, "cost": 0, "renewal": true, "changes": [], "effect": {"now": 1_840_000, "expected": 2_144_000, "before": 2_150_000}},
					{"id": "e1", "name": "Hugo Banerjee", "skill": 73, "note": "Reads rain well.", "pay": 270_000, "cost": 90_000, "renewal": false, "changes": [["Forecast skill in a race", "66", "75", 1]], "effect": effect},
					{"id": "e2", "name": "Silke Marrow", "skill": 58, "note": "Keeps drivers calm.", "pay": 110_000, "cost": 90_000, "renewal": false, "changes": [["Forecast skill in a race", "66", "60", -1]], "effect": effect}]},
			{"id": "designer", "role": "Designer", "name": "Nobody", "empty": true, "skill": 15, "pay": 0, "contract": "", "effect": "Designs new parts. A better designer finds more speed, sooner.", "out_of_reach": 0, "candidates": []},
			{"id": "crew_chief", "role": "Crew chief", "name": "Dalia Roux", "empty": false, "skill": 78, "pay": 160_000, "contract": "2 more seasons", "effect": "Runs your pit stops. A better chief means quicker stops and fewer mistakes.", "out_of_reach": 0,
				"candidates": [{"id": "c1", "name": "Ivo Hartnell", "skill": 69, "note": "Steady hands.", "pay": 120_000, "cost": 80_000, "renewal": false, "changes": [["Pit crew", "71", "67", -1]], "effect": effect}]},
		],
	}
