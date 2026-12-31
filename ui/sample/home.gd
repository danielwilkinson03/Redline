## Sample data for the team home. Made up.


static func get_data() -> Dictionary:
	return {
		"team": "Kestrel Works", "badge": {"shape": "hexagon", "mark": "gear"}, "color": SampleWorld.COLOR, "series": "Foundry Cup",
		"money": 1_840_000, "a_month": -212_000,
		"top": [
			{"title": "Calendar", "value": "Season 1", "screen": "calendar"},
			{"title": "Popularity", "value": "52%", "screen": "popularity"},
			{"title": "Standings", "value": "4th", "screen": "standings"},
		],
		"areas": {"drivers": 58, "academy": -1, "staff": 44, "base": 25, "car": 61},
		"bottom": [{"title": "Mail", "count": 2, "screen": "mail"}, {"title": "History", "screen": "history"}, {"title": "Sponsors", "screen": "sponsors"}],
		"next": "Round 4 of 10, Cinder Quay",
		"next_step": {"title": "Go to Cinder Quay"},
	}
