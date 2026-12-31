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
	var letters: int = Mailbox.items(app.game).size()
	return {
		"team": mine.name, "team_id": mine.id, "color": mine.colors.ribbon, "series": app.game.series_name(), "money": mine.money,
		"top": [
			{"title": "Calendar", "value": "Season %d" % career.season, "screen": "calendar"},
			{"title": "Standings", "value": Look.ordinal(_place(career)), "screen": "standings"},
		],
		"areas": _areas(team, mine),
		"bottom": [
			{"title": "Mail", "count": letters, "screen": "mail"},
			{"title": "Sponsors", "screen": "sponsors"},
		],
		"next": "Special event: %s" % special.title if not special.is_empty() else "Round %d of %d, %s%s" % [race.get("round", 0), rounds, track.get("name", ""),
			"" if racing else " in 1 week" if weeks == 1 else " in %d weeks" % weeks],
		"next_step": {"title": "Go to %s" % track.get("name", "") if racing else "Next week"},
	}


func _place(career: Career) -> int:
	return Standings.ranked_ids(career.tables[career.player_series()], "teams").find(career.player_team_id) + 1


## How good each part of the team is, out of 100. -1 where there is nothing to score yet.
func _areas(team: TeamWorld, mine: Dictionary) -> Dictionary:
	var staff := 0.0
	for role: String in TeamBalance.STAFF_ROLES:
		staff += team.staff_skill(mine.id, role)
	var levels := 0.0
	for building: String in TeamBalance.FACILITIES:
		levels += BaseRules.level(mine, building)
	return {
		"drivers": _drivers(team.team_drivers(mine.id)),
		"academy": _drivers(team.academy_drivers(mine.id)),
		"car": roundi((CarRules.overall(CarRules.car_ratings(mine, 0)) + CarRules.overall(CarRules.car_ratings(mine, 1))) / 2.0),
		"staff": roundi(staff / TeamBalance.STAFF_ROLES.size()),
		"base": roundi(100.0 * levels / (TeamBalance.FACILITIES.size() * TeamBalance.FACILITY_MAX)),
	}


func _drivers(people: Array) -> int:
	if people.is_empty():
		return -1
	var total := 0.0
	for d: Dictionary in people:
		total += DriverRules.overall(d.skills)
	return roundi(total / people.size())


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
