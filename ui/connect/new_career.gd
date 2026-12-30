extends UiConnector


func needs_career() -> bool:
	return false


func get_data() -> Dictionary:
	var world: TeamWorld = app.game.draft()
	var teams := []
	for t: Dictionary in world.teams_in(SeasonFormat.SERIES_ORDER[0]):
		var story: Dictionary = app.game.team_story(t.id)
		var cars: Array = world.race_entries([t.id])
		var ratings := {}
		for area: String in ["power", "grip", "cooling", "reliability"]:
			ratings[area] = (cars[0].car[area] + cars[1].car[area]) / 2.0
		teams.append({
			"id": t.id, "name": t.name, "color": t.colors.ribbon, "home": story.get("home", ""),
			"blurb": story.get("blurb", ""), "starter": story.get("starter_pick", false),
			"money": t.money, "place": world.strength_rank(t.id), "ratings": ratings,
			"drivers": world.team_drivers(t.id).map(func(d: Dictionary) -> String: return d.name),
		})
	teams.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.starter if a.starter != b.starter else a.place < b.place)
	return {
		"problem": app.game.problem,
		"intro": "Every career begins in the %s, with a small team and a long way to go." % SeasonFormat.SERIES_NAMES[SeasonFormat.SERIES_ORDER[0]],
		"teams": teams,
		"replaces": app.game.about() if app.game.has_career() else "",
	}


func on_action(name: String, payload: Dictionary) -> bool:
	if name == "start_career":
		if app.game.start_career(payload.id):
			app.go("home")
		else:
			refused = true
			app.refresh.call_deferred()
		return true
	return false
