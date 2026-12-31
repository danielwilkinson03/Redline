## Sample data for the end of a season. Made up.


static func get_data() -> Dictionary:
	return {
		"title": "Season 1", "subtitle": "Foundry Cup", "series": "foundry_cup", "headline": "Invited up", "good": true, "bad": false,
		"text": "Kestrel Works finished 2nd in the Foundry Cup with 141 points. Next season you race in the Meridian Series.",
		"table": _table(),
		"champions": [
			{"series_id": "meridian_series", "series": "Meridian Series", "team": "Cobalt Row", "driver": "Rafe Quill", "color": "#7f8cff"},
			{"series_id": "foundry_cup", "series": "Foundry Cup", "team": "Halden Motor", "driver": "Mira Solheim", "color": "#6fd3ff"},
		],
		"rules": [{"title": "Flat floors", "text": "Cars lose the floor shapes that held them down in corners."}],
		"button": "Start season 2", "next": "Meridian Series",
		"invitation": {"series": "Meridian Series", "accepted": true},
	}


static func _table() -> Array:
	var rows := []
	for r: Array in [["Halden Motor", "#6fd3ff", 171, 0], ["Kestrel Works", SampleWorld.COLOR, 141, 2], ["Cobalt Row", "#7f8cff", 128, -1], ["Ember & Pike", "#ff8fb3", 90, -1], ["Tern Racing", "#b9f27c", 47, 0], ["Foxglove", "#d79bff", 22, 0]]:
		rows.append({"pos": rows.size() + 1, "name": r[0], "color": r[1], "points": r[2], "mine": r[1] == SampleWorld.COLOR, "moved": r[3]})
	return rows
