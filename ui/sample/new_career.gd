## Sample data for choosing a team. Made up.


static func get_data() -> Dictionary:
	return {
		"problem": "", "intro": "Every career begins in the Foundry Cup, with a small team and a long way to go.",
		"teams": [
			_team("kestrel", "Kestrel Works", SampleWorld.COLOR, true, 3),
			_team("tern", "Tern Racing", "#b9f27c", true, 5),
			_team("halden", "Halden Motor", "#6fd3ff", false, 1),
			_team("foxglove", "Foxglove", "#d79bff", false, 6),
		],
		"own": {"names": ["Red Kite Racing", "Second Gear"], "longest": 26,
			"series": [
				{"id": "foundry_cup", "name": "Foundry Cup", "blurb": "Regional racing on a shoestring.", "open": true},
				{"id": "meridian_series", "name": "Meridian Series", "blurb": "Faster cars, bigger crowds.", "open": false},
				{"id": "world_title", "name": "Redline World Title", "blurb": "The ten best teams in the world.", "open": false},
			],
			"seller": {"name": "Foxglove", "money": 600_000, "drivers": ["Ada Kinvara", "Teo Lindqvist"]}},
		"replaces": "Kestrel Works, season 1, week 9",
	}


static func _team(id: String, name: String, color: String, starter: bool, place: int) -> Dictionary:
	return {"id": id, "name": name, "color": color, "starter": starter, "place": place, "home": "Port Arrel", "money": 600_000,
		"blurb": "Two cars, one lift, and a driver everyone else gave up on.", "drivers": ["Ines Okafor", "Tomas Vrel"],
		"ratings": {"power": 41.0, "grip": 37.0, "cooling": 48.0, "reliability": 52.0}}
