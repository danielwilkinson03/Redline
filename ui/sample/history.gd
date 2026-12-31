## Sample data for the history page. Made up.


static func get_data() -> Dictionary:
	return {
		"subtitle": "Kestrel Works",
		"totals": [{"title": "Seasons", "value": "3"}, {"title": "Titles", "value": "1"}, {"title": "Wins", "value": "7"}, {"title": "Podiums", "value": "15"}],
		"seasons": [
			{"season": 3, "series": "meridian_series", "series_name": "Meridian Series", "team": "Kestrel Works", "place": 6, "note": "88 points, 1 win so far", "champions": "", "move": ""},
			{"season": 2, "series": "foundry_cup", "series_name": "Foundry Cup", "team": "Kestrel Works", "place": 1, "note": "212 points, 5 wins", "champions": "Kestrel Works, Ines Okafor", "move": "Moved up"},
			{"season": 1, "series": "foundry_cup", "series_name": "Foundry Cup", "team": "Kestrel Works", "place": 4, "note": "121 points, 1 win", "champions": "Halden Motor, Mira Solheim", "move": ""},
		],
		"events": [{"title": "Storm Run", "note": "Season 1, Glasswater", "result": "2nd", "prize": 60_000}],
	}
