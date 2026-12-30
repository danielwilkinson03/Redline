extends UiConnector


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var team: TeamWorld = app.game.session.team
	var series := career.player_series()
	var tier := SeasonFormat.tier(series)
	var out := {"title": app.game.series_name(), "teams": [], "drivers": [], "promoted": 0, "relegated": 0}
	for row: Dictionary in career.standings(series, "teams"):
		var line := _row(row, team.team_info(row.id).name, row.id)
		if row.id != app.game.team_id():
			line.notebook = _notebook(team.rival_notes(row.id))
		out.teams.append(line)
	var listed := {}
	for row: Dictionary in career.standings(series, "drivers"):
		listed[row.id] = true
		out.drivers.append(_row(row, team.driver(row.id).get("name", "A former driver"), row.team_id))
	# Drivers who have not raced yet are still in the running.
	for id: String in career.teams_in(series):
		for d: Dictionary in team.team_drivers(id):
			if not listed.has(d.id):
				out.drivers.append(_row({"position": out.drivers.size() + 1, "points": 0}, d.name, id))
	if tier < SeasonFormat.SERIES_ORDER.size():
		out.promoted = SeasonFormat.PROMOTION_PLACES
		out.promoted_note = "Teams above this line move up to the %s" % SeasonFormat.SERIES_NAMES[SeasonFormat.SERIES_ORDER[tier]]
	if tier > 1:
		out.relegated = SeasonFormat.PROMOTION_PLACES
		out.relegated_note = "Teams below this line drop to the %s" % SeasonFormat.SERIES_NAMES[SeasonFormat.SERIES_ORDER[tier - 2]]
	return out


func _notebook(notes: Dictionary) -> Dictionary:
	var races: int = notes.races
	return {"notes": notes.notes, "reads_you": notes.reads_you,
		"seen": "From %d %s against them" % [races, "race" if races == 1 else "races"],
		"empty": "You haven't raced them yet." if races == 0 else "No clear habits so far. Keep watching when they stop."}


func _row(row: Dictionary, name: String, team_id: String) -> Dictionary:
	return {"pos": row.position, "name": name, "points": row.points, "mine": team_id == app.game.team_id(),
		"color": app.game.session.team.team_info(team_id).color}
