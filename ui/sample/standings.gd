## Sample data for the standings. Made up.


static func get_data() -> Dictionary:
	var teams := [["Halden Motor", "#6fd3ff", 61], ["Cobalt Row", "#7f8cff", 44], ["Ember & Pike", "#ff8fb3", 29], ["Kestrel Works", SampleWorld.COLOR, 18], ["Tern Racing", "#b9f27c", 12], ["Foxglove", "#d79bff", 5]]
	var drivers := [["Mira Solheim", "#6fd3ff", 36], ["Rafe Quill", "#7f8cff", 27], ["Otto Brandvik", "#6fd3ff", 25], ["Noor Castellane", "#7f8cff", 17], ["Sable Whitlock", "#ff8fb3", 16], ["Juno Pereval", "#ff8fb3", 13],
		["Ines Okafor", SampleWorld.COLOR, 12], ["Bram Ostrow", "#b9f27c", 9], ["Tomas Vrel", SampleWorld.COLOR, 6], ["Ada Kinvara", "#d79bff", 5], ["Lio Marchetti-Vane", "#b9f27c", 3], ["Teo Lindqvist", "#d79bff", 0]]
	return {"title": "Foundry Cup", "series": "foundry_cup", "subtitle": "Season 1, after 3 of 8 races", "teams": _table(teams), "drivers": _table(drivers), "promoted": 1,
		"relegated": 1, "relegated_note": "The team below this line drops a series",
		"promoted_note": "The team above this line moves up to the Meridian Series", "color": SampleWorld.COLOR, "rounds": 10,
		"season": {"headline": "Up to 4th of 6 teams", "places": [6, 5, 4], "teams": 6},
		"goal": {"title": "Promotion", "now": "11 points short", "value": 0.62, "note": "The top two teams move up to the Meridian Series."}}


static func _table(rows: Array) -> Array:
	var out := []
	for i in rows.size():
		var row := {"pos": i + 1, "name": rows[i][0], "color": rows[i][1], "points": rows[i][2], "mine": rows[i][1] == SampleWorld.COLOR, "id": "row_%d" % i, "moved": [0, 1, -1, 1, -1, 0][i % 6]}
		if not row.mine:
			row.notebook = {"seen": "From 4 races against them", "empty": "No clear habits so far. Keep watching when they stop.",
				"notes": ["Usually stops earlier than most.", "Among the first to fit wet tires."] if i % 2 == 0 else [],
				"reads_you": "They are starting to guess when you will stop." if i % 3 == 0 else ""}
		out.append(row)
	return out
