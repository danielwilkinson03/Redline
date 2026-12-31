extends UiConnector


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var team: TeamWorld = app.game.session.team
	var end := career.last_summary
	var me: Dictionary = end.player
	var move := SeasonFormat.tier(me.next_series_id) - SeasonFormat.tier(me.series_id)
	var place: int = me.position
	var headline := "Champions" if place == 1 else "Invited up" if move > 0 else "Relegated" if move < 0 else "%s place" % Look.ordinal(place)
	var next_name: String = SeasonFormat.SERIES_NAMES[me.next_series_id]
	var text := "%s finished %s in the %s with %d points." % [me.team_name, Look.ordinal(place), SeasonFormat.SERIES_NAMES[me.series_id], int(me.points)]
	if move != 0:
		text += " Next season you race in the %s." % next_name
	var rows := []
	for id: String in end.standings[me.series_id]:
		rows.append({"pos": rows.size() + 1, "name": team.team_info(id).name, "color": team.team_info(id).color,
			"points": career.tables[me.series_id].teams[id].points, "mine": id == me.team_id})
	var champions := []
	for i in range(SeasonFormat.SERIES_ORDER.size() - 1, -1, -1):
		var series := SeasonFormat.SERIES_ORDER[i]
		var c: Dictionary = end.champions[series]
		champions.append({"series_id": series, "series": SeasonFormat.SERIES_NAMES[series], "team": c.team_name, "driver": c.driver_name,
			"color": team.team_info(c.team_id).color})
	return {"title": "Season %d" % end.season, "subtitle": SeasonFormat.SERIES_NAMES[me.series_id], "series": me.series_id, "headline": headline, "good": move > 0 or (place == 1 and move == 0), "bad": move < 0,
		"text": text, "table": rows, "champions": champions,
		"rules": career.next_rules.get("changes", []), "button": "Start season %d" % (int(end.season) + 1), "next": next_name,
		"invitation": _invitation(career, me)}


func on_action(name: String, payload: Dictionary) -> bool:
	if name == "next_season":
		app.game.next_season()
		app.go("home")
		return true
	if name == "answer_invitation":
		if app.game.session.career.answer_invitation(payload.accept).ok:
			app.game.save()
		app.refresh()
		return true
	return false


## The better series that wants the team, or null.
func _invitation(career: Career, me: Dictionary) -> Variant:
	if career.invitation() == "":
		return null
	return {"series": SeasonFormat.SERIES_NAMES[career.invitation()], "accepted": me.next_series_id == career.invitation()}
