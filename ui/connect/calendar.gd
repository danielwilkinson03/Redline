extends UiConnector


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var next: String = career.next_race().get("race_id", "")
	var rounds := []
	for race: Dictionary in career.calendar[career.player_series()]:
		var track: Dictionary = app.game.track(race.track_id)
		var line := {
			"name": track.get("name", ""), "points": track.get("points", []), "state": "later",
			"note": "Round %d, week %d" % [race.round, race.week], "tip": track.get("strategy", {}).get("title", ""), "race_id": race.race_id,
		}
		if race.has("order"):
			line.state = "done"
			line.result = _best(race.order, career.player_team_id)
		elif race.race_id == next:
			line.state = "next"
			line.result = "Next"
		line.week = race.week
		rounds.append(line)
	for planned: Dictionary in career.planned_events():
		rounds.append(_event(career, planned))
	rounds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.week < b.week)
	return {"title": "Calendar", "subtitle": "%s, %s" % [app.game.series_name(), Look.date(career.season, career.week).to_lower()], "rounds": rounds, "rules": _rules(career)}


func _event(career: Career, planned: Dictionary) -> Dictionary:
	var event := SpecialEvents.find(planned.id)
	var track: Dictionary = app.game.track(planned.track_id)
	var line := {"name": event.title, "points": track.get("points", []), "state": "done" if planned.week < career.week else "later",
		"note": "Optional event, week %d, at %s" % [planned.week, track.get("name", "")], "tip": event.twist,
		"week": planned.week, "event": true, "open": career.open_event().get("race_id", "") == planned.race_id}
	for past: Dictionary in career.event_log:
		if past.race_id == planned.race_id:
			line.state = "done"
			line.result = Look.ordinal(int(past.places[0])) if int(past.places[0]) > 0 else "Out"
	if career.event.get("race_id", "") == planned.race_id:
		line.result = "Entered"
	return line


func _rules(career: Career) -> Array:
	var out := []
	for change: Dictionary in career.next_rules.get("changes", []):
		out.append({"title": "Next season: %s" % _low(change.title), "text": change.text})
	for change: Dictionary in career.rules.get("changes", []):
		out.append({"title": "This season: %s" % _low(change.title), "text": change.text})
	return out


func _low(words: String) -> String:
	return words.left(1).to_lower() + words.substr(1)


## Where the team's better car finished.
func _best(order: Array, team_id: String) -> String:
	for i in order.size():
		if order[i].team_id == team_id:
			return "Out" if order[i].dnf else Look.ordinal(i + 1)
	return ""
