extends UiConnector


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var next: String = career.next_race().get("race_id", "")
	var rounds := []
	for race: Dictionary in career.calendar[career.player_series()]:
		var track: Dictionary = app.game.track(race.track_id)
		var line := {
			"name": track.get("name", ""), "points": track.get("points", []), "state": "later",
			"note": "Round %d, week %d. %s" % [race.round, race.week, track.get("strategy", {}).get("title", "")],
		}
		if race.has("order"):
			line.state = "done"
			line.result = _best(race.order, career.player_team_id)
		elif race.race_id == next:
			line.state = "next"
			line.result = "Next"
		rounds.append(line)
	return {"title": app.game.series_name(), "rounds": rounds, "rules": _rules(career)}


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
