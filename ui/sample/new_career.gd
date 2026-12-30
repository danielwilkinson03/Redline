## Sample data for choosing a team. Made up.


static func get_data() -> Dictionary:
	return {
		"intro": "Every career begins in the Foundry Cup, with a small team and a long way to go.",
		"teams": [
			_team("kestrel", "Kestrel Works", SampleWorld.COLOR, true, 3),
			_team("tern", "Tern Racing", "#b9f27c", true, 5),
			_team("halden", "Halden Motor", "#6fd3ff", false, 1),
			_team("foxglove", "Foxglove", "#d79bff", false, 6),
		],
		"replaces": "Kestrel Works, season 1, week 9",
	}


static func _team(id: String, name: String, color: String, starter: bool, place: int) -> Dictionary:
	return {"id": id, "name": name, "color": color, "starter": starter, "place": place, "home": "Port Arrel", "money": 600_000,
		"blurb": "Two cars, one lift, and a driver everyone else gave up on.", "drivers": ["Ines Okafor", "Tomas Vrel"],
		"ratings": {"power": 41.0, "grip": 37.0, "cooling": 48.0, "reliability": 52.0}}
