class_name SeasonTables
## Championship tables as SeasonTable rows, for every screen that shows one.


## kind is "teams" or "drivers". Each row's `moved` says how the last race changed its place.
static func rows(game: UiGame, kind: String) -> Array:
	var career: Career = game.session.career
	var team: TeamWorld = game.session.team
	var series := career.player_series()
	var before := _before_last_race(career, series, kind)
	var out := []
	var listed := {}
	for row: Dictionary in career.standings(series, kind):
		listed[row.id] = true
		var name: String = team.team_info(row.id).name if kind == "teams" else team.driver(row.id).get("name", "A former driver")
		var line := _row(game, row.position, name, row.id if kind == "teams" else row.team_id, row.points)
		line.id = row.id
		if not before.is_empty():
			line.moved = before.find(row.id) - (int(row.position) - 1) if row.id in before else 0
		out.append(line)
	if kind == "drivers":
		# Drivers who have not raced yet are still in the running.
		for id: String in career.teams_in(series):
			for d: Dictionary in team.team_drivers(id):
				if not listed.has(d.id):
					out.append(_row(game, out.size() + 1, d.name, id, 0).merged({"id": d.id}))
	return out


static func _row(game: UiGame, place: int, name: String, team_id: String, points: int) -> Dictionary:
	return {"pos": place, "name": name, "points": points, "mine": team_id == game.session.career.player_team_id,
		"color": game.session.team.team_info(team_id).color}


## Ids in the order they stood before the latest race, or [] until two races have been run.
static func _before_last_race(career: Career, series: String, kind: String) -> Array:
	var run: Array = career.calendar[series].filter(func(r: Dictionary) -> bool: return r.has("order"))
	if run.size() < 2:
		return []
	var table := Standings.empty(career.teams_in(series))
	for race: Dictionary in run.slice(0, -1):
		add_round(table, race)
	return Standings.ranked_ids(table, kind)


static func add_round(table: Dictionary, race: Dictionary) -> void:
	var entries := []
	for i: int in race.order.size():
		entries.append(race.order[i].merged({"position": i + 1}))
	Standings.add_race(table, entries)


## "T. Okoro-Vale" from "Tamsin Okoro-Vale".
static func short_name(full: String) -> String:
	var gap := full.find(" ")
	return "%s. %s" % [full.left(1), full.substr(gap + 1)] if gap > 0 else full


## "1:18.045"
static func lap_time(seconds: float) -> String:
	var thousandths := roundi(seconds * 1000.0)
	return "%d:%02d.%03d" % [thousandths / 60000, thousandths / 1000 % 60, thousandths % 1000]
