extends UiConnector
## Every season of the career so far, and what the player has won.


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var seasons := []
	var titles := 0
	var wins := 0
	var podiums := 0
	var counted := true
	for past: Dictionary in career.history:
		var me: Dictionary = past.player
		var champions: Dictionary = past.champions[me.series_id]
		var place := int(me.position)
		titles += 1 if place == 1 else 0
		counted = counted and me.has("wins")
		wins += int(me.get("wins", 0))
		podiums += int(me.get("podiums", 0))
		var move := SeasonFormat.tier(me.next_series_id) - SeasonFormat.tier(me.series_id)
		var line := {"season": int(past.season), "series": me.series_id, "series_name": SeasonFormat.SERIES_NAMES[me.series_id], "team": me.team_name,
			"place": place, "note": _count(int(me.points), "point"), "champions": "%s, %s" % [champions.team_name, champions.driver_name],
			"move": "Moved up" if move > 0 else "Dropped a series" if move < 0 else ""}
		if me.has("wins"):
			line.note += ", " + _count(int(me.wins), "win")
		seasons.push_front(line)
	if career.phase != Career.SEASON_OVER:
		var series := career.player_series()
		var row: Dictionary = career.standings(series, "teams").filter(func(r: Dictionary) -> bool: return r.id == career.player_team_id)[0]
		var raced: bool = career.calendar[series].any(func(r: Dictionary) -> bool: return r.has("order"))
		var now := career.finishes(0, 0)
		wins += now
		podiums += career.finishes(0, 2)
		seasons.push_front({"season": career.season, "series": series, "series_name": SeasonFormat.SERIES_NAMES[series], "team": app.game.session.team.team(career.player_team_id).name,
			"place": int(row.position) if raced else 0, "note": "%s, %s so far" % [_count(int(row.points), "point"), _count(now, "win")] if raced else "No races yet", "champions": "", "move": ""})
	var totals := [_total(career.season, "Season"), _total(titles, "Title")]
	# Careers from before wins were kept can't be added up, so they aren't.
	if counted:
		totals.append_array([_total(wins, "Win"), _total(podiums, "Podium")])
	return {"subtitle": app.game.session.team.team(career.player_team_id).name, "totals": totals, "seasons": seasons, "events": _events(career)}


func _total(n: int, one: String) -> Dictionary:
	return {"title": one if n == 1 else one + "s", "value": str(n)}


func _events(career: Career) -> Array:
	var found := []
	for past: Dictionary in career.event_log:
		var best := int(past.places[0]) if not past.places.is_empty() else 0
		found.push_front({"title": SpecialEvents.find(past.id).get("title", ""), "note": "Season %d, %s" % [past.season, app.game.track(past.track_id).get("name", "")],
			"result": Look.ordinal(best) if best > 0 else "Out", "prize": past.prize})
	return found


func _count(n: int, what: String) -> String:
	return "%d %s%s" % [n, what, "" if n == 1 else "s"]
