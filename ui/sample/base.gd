## Sample data for the home base. Made up.
## `changes` are [what, now, after, good or bad], and `effect` is what money_effect() shows.


static func get_data() -> Dictionary:
	var effect := {"now": 340_000, "expected": 610_000, "before": 2_150_000}
	return {
		"money": 1_840_000,
		"building": null,
		"buildings": [
			{"id": "wind_tunnel", "icon": "grip", "title": "Wind tunnel", "level": 2, "max_level": 5, "now": "Where aerodynamics looks for grip.", "cost": 1_500_000, "time": "7 weeks",
				"changes": [["Grip gained in a month", "0.58", "0.63", 1], ["Upkeep a season", "$145k", "$216k", 0]], "effect": effect},
			{"id": "design_studio", "icon": "power", "title": "Design studio", "level": 1, "max_level": 5, "now": "Where design looks for power.", "cost": 700_000, "time": "6 weeks",
				"changes": [["Power gained in a month", "0.81", "0.88", 1], ["Upkeep a season", "$145k", "$200k", 0]], "effect": effect},
			{"id": "factory", "icon": "wrench", "title": "Factory", "level": 0, "max_level": 5, "now": "Where manufacturing makes the car cooler and tougher.", "cost": 350_000, "time": "5 weeks",
				"changes": [["Cooling gained in a month", "1.10", "1.20", 1], ["Reliability gained in a month", "0.40", "0.44", 1], ["Upkeep a season", "$145k", "$175k", 0]], "effect": effect},
			{"id": "simulator", "icon": "monitor", "title": "Simulator", "level": 1, "max_level": 5, "now": "Drivers learn 9% faster.", "cost": 700_000, "time": "6 weeks",
				"changes": [["Drivers learn faster by", "9%", "18%", 1], ["Upkeep a season", "$145k", "$200k", 0]], "effect": effect},
			{"id": "academy", "icon": "academy", "title": "Driver academy", "level": 0, "max_level": 5, "now": "Not built yet.", "cost": 2_400_000, "time": "5 weeks",
				"changes": [["Places for young drivers", "0", "1", 1], ["Upkeep a season", "$145k", "$175k", 0]], "effect": effect},
		],
	}
