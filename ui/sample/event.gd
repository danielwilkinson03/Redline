## Sample data for a special event's invitation. Made up.


static func get_data() -> Dictionary:
	return {
		"money": 640_000, "title": "Storm Run", "twist": "Rain is certain",
		"text": "It will rain during the race. Nobody can say exactly when, or for how long.",
		"track": {"name": "Glasswater", "points": SampleWorld.loop("glasswater"), "problem": "One stop or two?"},
		"facts": [{"title": "Length", "value": "13 laps, about 7 minutes"}, {"title": "Rivals", "value": "The Foundry Cup"}],
		"keep": "Drivers who finish get better in the wet.",
		"risk": "Drivers make more mistakes on a wet track, and you pay for repairs.",
		"fee": 40_000, "prizes": [140_000, 100_000, 70_000, 45_000, 30_000, 15_000],
		"effect": {"now": 600_000, "expected": 380_000, "before": 420_000}, "can_enter": true,
	}
