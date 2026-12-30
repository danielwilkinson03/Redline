## Sample data for the car screen. Made up.
## `careful` and `bold` are two ways to build the same part. `changes` are
## [what, now, after, good or bad], and `effect` is what money_effect() shows.


static func get_data() -> Dictionary:
	return {
		"color": SampleWorld.COLOR,
		"money": 1_840_000,
		"car": {
			"power": {"value": 58, "rivals": 62}, "grip": {"value": 66, "rivals": 60},
			"cooling": {"value": 47, "rivals": 55}, "reliability": {"value": 71, "rivals": 64},
		},
		"building": [{"title": "Wings and floor", "when": "2 weeks left", "progress": 0.6}],
		"free_slots": 1,
		"rules_note": "Your workshop can build two parts at once.",
		"projects": [
			_project("power", "Engine", 2.6, 3.5),
			_project("grip", "Wings and floor", 1.4, 1.9, "Being built now"),
			_project("cooling", "Radiators", 4.4, 5.9),
			_project("reliability", "Gearbox", 1.1, 1.5),
		],
		"lab": "Engine, rated 58",
		"cars": [
			{"driver": "Okafor", "ratings": _ratings(58, 66, 47, 66)},
			{"driver": "Vrel", "ratings": _ratings(54, 66, 47, 71)},
		],
		"parts": [
			_part("p1", "power", "Engine, rated 58", 0.4, [0], true),
			_part("p2", "power", "Engine, rated 54", 1.0, [1], false),
			_part("p3", "grip", "Wings and floor, rated 66", 1.0, [0, 1], false),
			_part("p4", "cooling", "Radiators, rated 47", 1.0, [0, 1], false),
			_part("p5", "reliability", "Gearbox, rated 74", 0.2, [], false),
			_part("p6", "reliability", "Gearbox, rated 71", 1.0, [0, 1], false),
		],
	}


static func _project(id: String, title: String, low: float, high: float, blocked := "") -> Dictionary:
	return {"id": id, "title": title, "blocked": blocked, "when": "Ready in 5 weeks, in time for Cinder Quay.",
		"careful": {"low": low, "high": high, "cost": 130_000, "effect": {"now": 1_710_000, "expected": 2_020_000, "before": 2_150_000}},
		"bold": {"low": low * 0.8, "high": high * 1.8, "cost": 163_000, "effect": {"now": 1_677_000, "expected": 1_987_000, "before": 2_150_000}}}


static func _ratings(power: int, grip: int, cooling: int, reliability: int) -> Dictionary:
	return {"power": {"value": power, "rivals": 62}, "grip": {"value": grip, "rivals": 60},
		"cooling": {"value": cooling, "rivals": 55}, "reliability": {"value": reliability, "rivals": 64}}


static func _part(id: String, area: String, title: String, proof: float, fitted_on: Array, testing: bool) -> Dictionary:
	var change := {"changes": [["Power", "54", "58", 1], ["Reliability", "71", "66", -1]]}
	return {"id": id, "area": area, "title": title, "proof": proof, "fitted_on": fitted_on, "testing": testing,
		"note": "No surprises left in this one." if proof >= 1.0 else "Unproven parts break more often. Each race proves 20% more, or a car can wait while the lab does it.",
		"if_fitted": [change, change],
		"test": {"time": "5 weeks", "weekly": 6_000, "effect": {"now": 1_840_000, "expected": 2_120_000, "before": 2_150_000}}}
