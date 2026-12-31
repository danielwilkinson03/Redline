## Sample data for the end of a season. Made up.


static func get_data() -> Dictionary:
	return {
		"title": "Season 1", "subtitle": "Foundry Cup", "series": "foundry_cup", "headline": "Invited up", "good": true, "bad": false,
		"text": "Kestrel Works finished 2nd in the Foundry Cup with 141 points. Next season you race in the Meridian Series.",
		"table": UiApp.sample("standings").teams,
		"champions": [
			{"series_id": "meridian_series", "series": "Meridian Series", "team": "Cobalt Row", "driver": "Rafe Quill", "color": "#7f8cff"},
			{"series_id": "foundry_cup", "series": "Foundry Cup", "team": "Halden Motor", "driver": "Mira Solheim", "color": "#6fd3ff"},
		],
		"rules": [{"title": "Flat floors", "text": "Cars lose the floor shapes that held them down in corners."}],
		"button": "Start season 2", "next": "Meridian Series",
		"invitation": {"series": "Meridian Series", "accepted": true},
	}
