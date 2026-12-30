## Sample data for the staff screen. Made up.
## `changes` are [what, now, after, good or bad]. A `renewal` is the person who has the job.


static func get_data() -> Dictionary:
	var effect := {"now": 1_750_000, "expected": 1_980_000, "before": 2_150_000}
	return {
		"money": 1_840_000,
		"staff": [
			{"id": "aero", "role": "Aerodynamics engineer", "name": "Bram Oduya", "empty": false, "skill": 47, "pay": 60_000, "contract": "1 more season", "effect": "Runs aerodynamics, which finds grip.", "out_of_reach": 0,
				"can_reject": true, "list_note": "New names come each month.", "scores": "Leadership 52, technical 42.",
				"candidates": [
					{"id": "a0", "name": "Bram Oduya", "skill": 47, "note": "Leadership 52, technical 42.", "pay": 64_000, "cost": 0, "renewal": true, "changes": [], "effect": {"now": 1_840_000, "expected": 2_146_000, "before": 2_150_000}},
					{"id": "a1", "name": "Tilde Varga", "skill": 58, "note": "Leadership 49, technical 67.", "pay": 95_000, "cost": 30_000, "renewal": false, "changes": [["Grip gained in a month", "0.58", "0.77", 1]], "effect": effect}]},
			{"id": "design", "role": "Design engineer", "name": "Nobody", "empty": true, "skill": 15, "pay": 0, "contract": "", "effect": "Runs design, which finds power.", "out_of_reach": 0,
				"can_reject": false, "list_note": "Nobody is left on this month's list. New names come next month.", "scores": "", "candidates": []},
			{"id": "manufacturing", "role": "Manufacturing engineer", "name": "Ida Fenwick", "empty": false, "skill": 51, "pay": 70_000, "contract": "ends this season", "effect": "Runs manufacturing, which improves cooling and reliability.", "out_of_reach": 0,
				"can_reject": false, "list_note": "Nobody is left on this month's list. New names come next month.", "scores": "Leadership 44, technical 58.", "candidates": []},
			{"id": "race_engineer", "role": "Race engineer", "name": "Petra Lund", "empty": false, "skill": 64, "pay": 180_000, "contract": "ends this season", "effect": "Forecasts tire life and rain. The better they are, the narrower the range you see.", "out_of_reach": 2, "can_reject": false, "list_note": "", "scores": "",
				"candidates": [
					{"id": "e0", "name": "Petra Lund", "skill": 64, "note": "Reads tires well.", "pay": 190_000, "cost": 0, "renewal": true, "changes": [], "effect": {"now": 1_840_000, "expected": 2_144_000, "before": 2_150_000}},
					{"id": "e1", "name": "Hugo Banerjee", "skill": 73, "note": "Reads rain well.", "pay": 270_000, "cost": 90_000, "renewal": false, "changes": [["Forecast skill in a race", "66", "75", 1]], "effect": effect},
					{"id": "e2", "name": "Silke Marrow", "skill": 58, "note": "Keeps drivers calm.", "pay": 110_000, "cost": 90_000, "renewal": false, "changes": [["Forecast skill in a race", "66", "60", -1]], "effect": effect}]},
			{"id": "crew_chief", "role": "Crew chief", "name": "Dalia Roux", "empty": false, "skill": 78, "pay": 160_000, "contract": "2 more seasons", "effect": "Runs your pit stops. A better chief means quicker stops and fewer mistakes.", "out_of_reach": 0, "can_reject": false, "list_note": "", "scores": "",
				"candidates": [{"id": "c1", "name": "Ivo Hartnell", "skill": 69, "note": "Steady hands.", "pay": 120_000, "cost": 80_000, "renewal": false, "changes": [["Pit crew", "71", "67", -1]], "effect": effect}]},
		],
	}
