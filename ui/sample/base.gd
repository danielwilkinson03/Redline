## Sample data for the home base. Made up.
## `changes` are [what, now, after, good or bad], and `effect` is what money_effect() shows.


static func get_data() -> Dictionary:
	var effect := {"now": 340_000, "expected": 610_000, "before": 2_150_000}
	return {
		"money": 1_840_000,
		"building": null,
		"buildings": [
			{"id": "workshop", "icon": "wrench", "title": "Workshop", "level": 2, "max_level": 5, "now": "Builds one part at a time.", "cost": 1_500_000, "time": "7 weeks",
				"changes": [["Parts at once", "1", "2", 1], ["Weeks to build a part", "5", "4", 1], ["Upkeep a season", "$145k", "$216k", 0]], "effect": effect},
			{"id": "simulator", "icon": "monitor", "title": "Simulator", "level": 1, "max_level": 5, "now": "Drivers learn 9% faster.", "cost": 700_000, "time": "6 weeks",
				"changes": [["Drivers learn faster by", "9%", "18%", 1], ["Upkeep a season", "$145k", "$200k", 0]], "effect": effect},
			{"id": "test_lab", "icon": "lab", "title": "Test lab", "level": 1, "max_level": 5, "now": "Proves 13% of a new part each week.", "cost": 850_000, "time": "6 weeks",
				"changes": [["Proved each week", "13%", "18%", 1], ["Upkeep a season", "$145k", "$200k", 0]], "effect": effect},
			{"id": "academy", "icon": "academy", "title": "Driver academy", "level": 0, "max_level": 5, "now": "Not built yet.", "cost": 2_400_000, "time": "5 weeks",
				"changes": [["Places for young drivers", "0", "1", 1], ["Upkeep a season", "$145k", "$175k", 0]], "effect": effect},
		],
	}
