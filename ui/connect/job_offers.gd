extends UiConnector


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var team: TeamWorld = app.game.session.team
	var offers := []
	for id: String in career.team_offers():
		var info := team.team_info(id)
		var order := Standings.ranked_ids(career.tables[info.series_id], "teams")
		offers.append({"id": id, "name": info.name, "color": info.color, "blurb": app.game.team_story(id).get("blurb", ""),
			"note": "%s, %s of %d" % [SeasonFormat.SERIES_NAMES[info.series_id], Look.ordinal(order.find(id) + 1), order.size()]})
	return {"team": team.team_info(career.player_team_id).name, "offers": offers}


func on_action(name: String, payload: Dictionary) -> bool:
	if name == "take_over":
		app.game.take_over(payload.id)
		app.go("home")
		return true
	return false
