extends UiConnector
## One championship race of the season: what its track asks for, or who finished where.


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var team: TeamWorld = app.game.session.team
	var rounds: Array = career.calendar[career.player_series()]
	var race: Dictionary = career.next_race() if not career.next_race().is_empty() else rounds[-1]
	for r: Dictionary in rounds:
		if r.race_id == screen._view:
			race = r
	var track: Dictionary = app.game.track(race.track_id)
	var data := {
		"title": track.get("name", ""), "subtitle": "%s, round %d of %d, week %d" % [app.game.series_name(), race.round, rounds.size(), race.week],
		"points": track.get("points", []), "blurb": track.get("blurb", ""), "problem": track.get("strategy", {}),
		"facts": [
			{"title": "Laps", "value": str(int(track.get("race_laps", 0)))},
			{"title": "One lap", "value": "%.1f km" % (float(track.get("length_m", 0.0)) / 1000.0)},
			{"title": "Rain", "value": TrackFacts.rain(track)},
		],
		"demands": TrackFacts.demands(track) if not track.is_empty() else [], "goals": [], "order": [], "podium": [], "notes": [],
	}
	if race.has("order"):
		_result(data, race, team)
	elif race.race_id == career.next_race().get("race_id", ""):
		data.goals = team.race_goals(career.player_team_id)
	return data


func _result(data: Dictionary, race: Dictionary, team: TeamWorld) -> void:
	for i: int in race.order.size():
		var row: Dictionary = race.order[i]
		data.order.append({"id": row.driver_id, "place": 0 if row.dnf else i + 1, "name": _name(team, row.driver_id),
			"color": team.team_info(row.team_id).color, "mine": row.team_id == app.game.team_id(), "points": int(row.points)})
	data.podium = data.order.slice(0, 3).filter(func(r: Dictionary) -> bool: return r.place > 0)
	for fact: Array in [["Fastest lap", "fastest_lap_driver_id"], ["Started first", "pole_driver_id"]]:
		if race.get(fact[1], "") != "":
			data.notes.append({"title": fact[0], "value": _name(team, race[fact[1]])})


func _name(team: TeamWorld, driver_id: String) -> String:
	return SeasonTables.short_name(team.driver(driver_id).get("name", "A former driver"))
