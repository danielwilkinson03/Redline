extends UiConnector


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var team: TeamWorld = app.game.session.team
	var series := career.player_series()
	var tier := SeasonFormat.tier(series)
	var out := {"title": app.game.series_name(), "teams": [], "drivers": [], "promoted": 0, "relegated": 0,
		"season": _season(career), "goal": _goal(career), "color": team.team(app.game.team_id()).colors.ribbon,
		"rounds": career.calendar[series].size()}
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


func _season(career: Career) -> Dictionary:
	var weeks: int = career.next_race().get("week", career.week) - career.week
	var places := places_by_round(career)
	var total := career.teams_in(career.player_series()).size()
	var headline := "The season starts in %s" % ("1 week" if weeks == 1 else "%d weeks" % weeks)
	if weeks == 0:
		headline = "The first race of the season"
	if not places.is_empty():
		var now: int = places[-1]
		var before: int = places[-2] if places.size() > 1 else now
		headline = "%s %s of %d teams" % ["Up to" if now < before else "Down to" if now > before else "Holding" if places.size() > 1 else "You are", Look.ordinal(now), total]
	return {"headline": headline, "places": places, "teams": total}


## The player's team's place in the standings after each round so far.
static func places_by_round(career: Career) -> Array:
	var series := career.player_series()
	var table := Standings.empty(career.teams_in(series))
	var places := []
	for race: Dictionary in career.calendar[series]:
		if not race.has("order"):
			break
		var entries := []
		for i: int in race.order.size():
			entries.append(race.order[i].merged({"position": i + 1}))
		Standings.add_race(table, entries)
		places.append(Standings.ranked_ids(table, "teams").find(career.player_team_id) + 1)
	return places


## How close the team is to what the series offers: promotion, or the title.
func _goal(career: Career) -> Dictionary:
	var series := career.player_series()
	var tier := SeasonFormat.tier(series)
	var top := tier == SeasonFormat.SERIES_ORDER.size()
	var needed := 1 if top else SeasonFormat.PROMOTION_PLACES
	var rows := career.standings(series, "teams")
	var mine: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == career.player_team_id)[0]
	var inside: bool = mine.position <= needed
	# Inside, what counts is the lead over the first team left out.
	var target: int = rows[needed if inside else needed - 1].points
	var gap := absi(mine.points - target)
	var points := "1 point" if gap == 1 else "%d points" % gap
	var now := "%s %s" % [points, "clear" if inside else "short"]
	if rows[0].points == 0:
		now = "No points yet"
	elif gap == 0:
		now = "Level on points"
	var note := "The best team wins the title." if top else "The top two teams move up to the %s." % SeasonFormat.SERIES_NAMES[SeasonFormat.SERIES_ORDER[tier]]
	if tier > 1:
		note += " The bottom two drop to the %s." % SeasonFormat.SERIES_NAMES[SeasonFormat.SERIES_ORDER[tier - 2]]
	return {
		"title": "Title" if top else "Promotion", "now": now, "note": note,
		"value": 0.0 if rows[0].points == 0 else 1.0 if inside else float(mine.points) / target,
	}
