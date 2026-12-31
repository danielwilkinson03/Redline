extends UiConnector
## The hub: a score for each part of the team, and the next step.


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var team: TeamWorld = app.game.session.team
	var mine := team.team(app.game.team_id())
	var special := SpecialEvents.find(career.event.get("id", ""))
	var race := career.next_race() if special.is_empty() else career.event
	var track: Dictionary = app.game.track(race.get("track_id", ""))
	var weeks: int = int(career.next_race().get("week", career.week)) - career.week
	var rounds: int = career.calendar[career.player_series()].size()
	var racing := career.phase == Career.RACE
	return {
		"team": mine.name, "badge": app.game.badge(mine.id), "color": mine.colors.ribbon, "series": app.game.series_name(), "money": mine.money,
		"top": [
			{"title": "Calendar", "value": "Season %d" % career.season, "screen": "calendar"},
			{"title": "Popularity", "value": "%d%%" % roundi(mine.popularity), "screen": "popularity"},
			{"title": "Standings", "value": _place(career), "screen": "standings"},
		],
		"areas": _areas(team, mine),
		"bottom": [
			{"title": "Mail", "count": Mailbox.waiting(app.game), "screen": "mail"},
			{"title": "History", "screen": "history"},
			{"title": "Sponsors", "screen": "sponsors"},
		],
		"next": "Special event: %s" % special.title if not special.is_empty() else "Round %d of %d, %s%s" % [race.get("round", 0), rounds, track.get("name", ""),
			"" if racing else " in 1 week" if weeks == 1 else " in %d weeks" % weeks],
		"next_step": {"title": "Go to %s" % track.get("name", "") if racing else "Next week"},
	}


## Before the first race the table is only in order of name.
func _place(career: Career) -> String:
	var series := career.player_series()
	if not career.calendar[series].any(func(r: Dictionary) -> bool: return r.has("order")):
		return "No races yet"
	return Look.ordinal(Standings.ranked_ids(career.tables[series], "teams").find(career.player_team_id) + 1)


## How good each part of the team is, out of 100. -1 where there is nothing to score yet.
func _areas(team: TeamWorld, mine: Dictionary) -> Dictionary:
	var scores := team.scores(mine.id)
	return {
		"drivers": roundi(scores.drivers), "academy": -1 if team.academy_drivers(mine.id).is_empty() else roundi(scores.young_drivers),
		"car": roundi(scores.car), "staff": roundi(scores.engineers), "base": roundi(scores.headquarters),
	}


func on_action(name: String, _payload: Dictionary) -> bool:
	if name != "next_step":
		return false
	if app.game.session.career.phase == Career.RACE:
		app.game.go_racing()
		return true
	app.game.next_week()
	app.go("home")  # Moves on by itself if the season is over or the team is lost.
	if app.current == "home":
		if Mailbox.has_news(app.game):
			app.go("mail")
		else:
			app.refresh.call_deferred()
	return true
