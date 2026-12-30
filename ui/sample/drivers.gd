## Sample data for the drivers screen. Made up.


static func get_data() -> Dictionary:
	return {
		"color": SampleWorld.COLOR,
		"drivers": [
			{"id": "okafor", "name": "Ines Okafor", "car": 1, "age": 24, "summary": "Quick and still improving", "helmet": {"shell": "#f6edd8", "trim": "#e0483a", "pattern": 0},
				"speed": 71, "tire_care": 54, "racecraft": 66, "wet": 78, "nerve": 60, "change": {"speed": 2, "nerve": -1},
				"trust": 72, "trust_word": "Good", "trust_note": "Your early stop at Saltmarsh won a place, and Ines noticed.",
				"pay": 42_000, "contract": "Ends this season", "contract_hint": "Two other teams are interested"},
			{"id": "vrel", "name": "Tomas Vrel", "car": 2, "age": 35, "summary": "Gentle on tires, slowing with age", "helmet": {"shell": "#2f6f9f", "trim": "#ffc53d", "pattern": 3},
				"speed": 63, "tire_care": 82, "racecraft": 74, "wet": 49, "nerve": 77, "change": {"speed": -1},
				"trust": 21, "trust_word": "Low", "trust_note": "Told to let Ines by twice this season.",
				"pay": 38_000, "contract": "One more season", "contract_hint": ""},
		],
		"market": [
			{"id": "aubrey", "name": "Wren Aubrey", "age": 19, "summary": "Raw, very fast", "helmet": {"shell": "#8be3a8", "trim": "#0a1a15", "pattern": 1}, "speed": 74, "tire_care": 38, "racecraft": 45, "wet": 57, "nerve": 41, "pay": 24_000},
			{"id": "marenko", "name": "Elio Marenko", "age": 29, "summary": "Best in the rain", "helmet": {"shell": "#7f8cff", "trim": "#f6edd8", "pattern": 4}, "speed": 66, "tire_care": 61, "racecraft": 68, "wet": 88, "nerve": 70, "pay": 58_000},
			{"id": "hollis", "name": "Greer Hollis", "age": 31, "summary": "Hard to pass", "helmet": {"shell": "#ff8fb3", "trim": "#40304f", "pattern": 2}, "speed": 64, "tire_care": 66, "racecraft": 85, "wet": 52, "nerve": 73, "pay": 47_000},
		],
	}
