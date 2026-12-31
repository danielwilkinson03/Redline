extends UiConnector


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var team: TeamWorld = app.game.session.team
	var mine := team.team(app.game.team_id())
	var rivals := team.teams_in(mine.series_id)
	var better := rivals.filter(func(t: Dictionary) -> bool: return t.popularity > mine.popularity).size()
	return {
		"subtitle": mine.name, "badge": app.game.badge(mine.id), "value": roundi(mine.popularity),
		"rank": "%s most popular of %d teams in the %s" % ["The" if better == 0 else Look.ordinal(better + 1), rivals.size(), app.game.series_name()],
		"posts": team.posts().map(func(p: Dictionary) -> Dictionary:
			return {"kind": p.from, "from": "@" + p.name if p.from == "fan" else p.name, "text": p.text, "good": p.good,
				"when": "This week" if p.season == career.season and p.week == career.week else "Season %d, week %d" % [p.season, p.week]}),
	}
