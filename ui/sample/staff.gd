## Sample data for the staff screen. Made up.
## `changes` are [what, now, after, good or bad]. A `renewal` is the person who has the job.


static func get_data() -> Dictionary:
	var effect := {"now": 1_750_000, "expected": 1_980_000, "before": 2_150_000}
	return {
		"money": 1_840_000,
		"staff": [
			{"id": "aero", "icon": "grip", "department": true, "title": "Recruit an engineer", "person_id": "aero", "role": "Aerodynamics engineer", "name": "Bram Oduya", "empty": false, "skill": 47, "pay": 60_000, "contract": "1 more after this season", "effect": "Runs aerodynamics, which finds grip.", "out_of_reach": 0,
				"can_reject": true, "list_note": "New names come each month.", "leadership": 52, "technical": 42, "trait": "",
				"candidates": [
					{"id": "a0", "name": "Bram Oduya", "skill": 47, "leadership": 52, "technical": 42, "trait": "", "pay": 64_000, "cost": 0, "renewal": true, "changes": [], "effect": {"now": 1_840_000, "expected": 2_146_000, "before": 2_150_000}},
					{"id": "a1", "name": "Tilde Varga", "skill": 58, "leadership": 49, "technical": 67, "trait": "", "pay": 95_000, "cost": 30_000, "renewal": false, "changes": [["Grip gained in a month", "0.58", "0.77", 1]], "effect": effect}]},
			{"id": "design", "icon": "power", "department": true, "title": "Recruit an engineer", "person_id": "", "role": "Design engineer", "name": "Nobody", "empty": true, "skill": 15, "pay": 0, "contract": "", "effect": "Runs design, which finds power.", "out_of_reach": 0,
				"can_reject": false, "list_note": "Nobody is left on this month's list. New names come next month.", "leadership": -1, "technical": -1, "trait": "", "candidates": []},
			{"id": "manufacturing", "icon": "wrench", "department": true, "title": "Recruit an engineer", "person_id": "manufacturing", "role": "Manufacturing engineer", "name": "Ida Fenwick", "empty": false, "skill": 51, "pay": 70_000, "contract": "Ends this season", "effect": "Runs manufacturing, which improves cooling and reliability.", "out_of_reach": 0,
				"can_reject": false, "list_note": "Nobody is left on this month's list. New names come next month.", "leadership": 44, "technical": 58, "trait": "", "candidates": []},
			{"id": "race_engineer", "icon": "radio", "department": false, "title": "Recruit a race engineer", "person_id": "race_engineer", "role": "Race engineer", "name": "Petra Lund", "empty": false, "skill": 64, "pay": 180_000, "contract": "Ends this season", "effect": "Forecasts tire life and rain. The better they are, the narrower the range you see.", "out_of_reach": 2, "can_reject": false, "list_note": "", "leadership": -1, "technical": -1, "trait": "",
				"candidates": [
					{"id": "e0", "name": "Petra Lund", "skill": 64, "leadership": -1, "technical": -1, "trait": "Reads tires well.", "pay": 190_000, "cost": 0, "renewal": true, "changes": [], "effect": {"now": 1_840_000, "expected": 2_144_000, "before": 2_150_000}},
					{"id": "e1", "name": "Hugo Banerjee", "skill": 73, "leadership": -1, "technical": -1, "trait": "Reads rain well.", "pay": 270_000, "cost": 90_000, "renewal": false, "changes": [["Forecast skill in a race", "66", "75", 1]], "effect": effect},
					{"id": "e2", "name": "Silke Marrow", "skill": 58, "leadership": -1, "technical": -1, "trait": "Keeps drivers calm.", "pay": 110_000, "cost": 90_000, "renewal": false, "changes": [["Forecast skill in a race", "66", "60", -1]], "effect": effect}]},
			{"id": "crew_chief", "icon": "pit", "department": false, "title": "Recruit a crew chief", "person_id": "crew_chief", "role": "Crew chief", "name": "Dalia Roux", "empty": false, "skill": 78, "pay": 160_000, "contract": "2 more seasons", "effect": "Runs your pit stops. A better chief means quicker stops and fewer mistakes.", "out_of_reach": 0, "can_reject": false, "list_note": "", "leadership": -1, "technical": -1, "trait": "",
				"candidates": [{"id": "c1", "name": "Ivo Hartnell", "skill": 69, "leadership": -1, "technical": -1, "trait": "Steady hands.", "pay": 120_000, "cost": 80_000, "renewal": false, "changes": [["Pit crew", "71", "67", -1]], "effect": effect}]},
		],
	}
