## Sample data for the car screen. Made up.


static func get_data() -> Dictionary:
	return {
		"color": SampleWorld.COLOR,
		"money": 1_840_000,
		"car": {
			"power": {"value": 58, "rivals": 62}, "grip": {"value": 66, "rivals": 60},
			"cooling": {"value": 47, "rivals": 55}, "reliability": {"value": 71, "rivals": 64},
		},
		"building": null,
		"projects": [
			{"id": "intake", "area": "power", "title": "Freer intake", "gain": 7, "note": "Power, but runs hotter", "cost": 420_000, "time": "2 races"},
			{"id": "ducts", "area": "cooling", "title": "Wider side ducts", "gain": 10, "note": "Cooling, for the hot rounds ahead", "cost": 260_000, "time": "1 race"},
			{"id": "wing", "area": "grip", "title": "Split front wing", "gain": 12, "note": "The biggest step, and the riskiest", "cost": 2_100_000, "time": "3 races"},
		],
		"parts": [
			{"title": "Rear floor, second version", "proof": 0.4, "note": "Fast, but might fail. Another 60 laps would prove it."},
			{"title": "Lighter gearbox", "proof": 1.0, "note": "No failures in 110 laps."},
		],
	}
