extends UiConnector

## Where each kind of thing to do is dealt with: [screen, title, button].
const TO_DO := {
	"sponsor": ["sponsors", "Sponsor space free", "See offers"],
	"project": ["car", "The workshop is idle", "Build a part"],
	"staff_empty": ["staff", "A job is empty", "See staff"],
	"staff_contract": ["staff", "Contract ending", "See staff"],
	"stand_in": ["drivers", "You need a driver", "See drivers"],
	"driver_contract": ["drivers", "Contract ending", "See drivers"],
	"prospect": ["drivers", "Young driver found", "See drivers"],
}

## To-do items put off this week, kept while the game is open.
static var _later := {}


func get_data() -> Dictionary:
	var career: Career = app.game.session.career
	var team: TeamWorld = app.game.session.team
	var mine := team.team(app.game.team_id())
	var special := SpecialEvents.find(career.event.get("id", ""))
	var race := career.next_race() if special.is_empty() else career.event
	var track: Dictionary = app.game.track(race.get("track_id", ""))
	var weeks: int = int(career.next_race().get("week", career.week)) - career.week
	return {
		"team": mine.name,
		"color": mine.colors.ribbon,
		"money": mine.money,
		"next_race": {
			"name": track.get("name", ""), "points": track.get("points", []),
			"problem": special.get("text", track.get("strategy", {}).get("problem", "")),
			"event": special.get("title", ""),
			"series": app.game.series_name(), "round": race.get("round", 0),
			"rounds": career.calendar[career.player_series()].size(),
		},
		"inbox": _inbox(career, team),
		"season": _season(career, weeks),
		"goal": _goal(career),
		"next_step": {"title": "Go to %s" % track.get("name", ""), "note": special.get("title", "Race week")} if career.phase == Career.RACE
			else {"title": "Next week", "note": "%s is %s away" % [track.get("name", "The race"), "1 week" if weeks == 1 else "%d weeks" % weeks]},
	}


func on_action(name: String, payload: Dictionary) -> bool:
	match name:
		"next_step":
			if app.game.session.career.phase == Career.RACE:
				app.game.go_racing()
				return true
			app.game.next_week()
			app.go("home")  # Moves on by itself if the season is over or the team is lost.
			if app.current == "home":
				app.refresh.call_deferred()
			return true
		"answer":
			_answer(payload.id, payload.option)
			return true
	return false


func _answer(id: String, option: String) -> void:
	if id == "notice":
		app.game.notices.pop_front()
	elif id == "news":
		app.game.news_read()
		app.game.save()
	elif option == "later":
		_later[id] = _this_week()
	elif UiApp.SCREENS.has(option):
		app.go(option)
		return
	app.refresh.call_deferred()


func _inbox(career: Career, team: TeamWorld) -> Array:
	var items := []
	for notice: String in app.game.notices:
		items.append({"id": "notice", "title": "Saved game", "text": notice, "options": []})
	if not career.news.is_empty():
		var lines: Array = app.game.latest_news().map(func(n: Dictionary) -> String: return n.text)
		items.append({"id": "news", "title": "News", "text": "\n".join(lines), "options": []})
	var offer := career.open_event()
	if not offer.is_empty() and _later.get(offer.race_id) != _this_week():
		var event := SpecialEvents.find(offer.id)
		items.append({"id": offer.race_id, "title": "Special event: %s" % event.title,
			"text": "%s, at %s. This week only, and yours to take or leave." % [event.twist, app.game.track(offer.track_id).get("name", "")],
			"options": [{"id": "event", "title": "See the event"}, {"id": "later", "title": "Not now"}]})
	for job: Dictionary in team.to_do(career.player_team_id):
		var id := "%s %s" % [job.type, job.id]
		if _later.get(id) == _this_week():
			continue
		var how: Array = TO_DO.get(job.type, ["staff", "To do", "Have a look"])
		items.append({"id": id, "title": how[1], "text": job.text,
			"options": [{"id": how[0], "title": how[2]}, {"id": "later", "title": "Not now"}]})
	return items


func _this_week() -> String:
	var career: Career = app.game.session.career
	return "%d %d %d" % [career.career_seed, career.season, career.week]


func _season(career: Career, weeks: int) -> Dictionary:
	var places := places_by_round(career)
	var total := career.teams_in(career.player_series()).size()
	var headline := "The season starts in %s" % ("1 week" if weeks == 1 else "%d weeks" % weeks)
	if weeks == 0:
		headline = "The first race of the season"
	if not places.is_empty():
		var now: int = places[-1]
		var before: int = places[-2] if places.size() > 1 else now
		headline = "%s %s of %d teams" % ["Up to" if now < before else "Down to" if now > before else "Holding" if places.size() > 1 else "You are", Look.ordinal(now), total]
	return {"headline": headline, "places": places, "teams": total}


## The player's team's place in the standings after each round so far.
static func places_by_round(career: Career) -> Array:
	var series := career.player_series()
	var table := Standings.empty(career.teams_in(series))
	var places := []
	for race: Dictionary in career.calendar[series]:
		if not race.has("order"):
			break
		var entries := []
		for i: int in race.order.size():
			entries.append(race.order[i].merged({"position": i + 1}))
		Standings.add_race(table, entries)
		places.append(Standings.ranked_ids(table, "teams").find(career.player_team_id) + 1)
	return places


## How close the team is to what the series offers: promotion, or the title.
func _goal(career: Career) -> Dictionary:
	var series := career.player_series()
	var tier := SeasonFormat.tier(series)
	var top := tier == SeasonFormat.SERIES_ORDER.size()
	var needed := 1 if top else SeasonFormat.PROMOTION_PLACES
	var rows := career.standings(series, "teams")
	var mine: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == career.player_team_id)[0]
	var inside: bool = mine.position <= needed
	# Inside, what counts is the lead over the first team left out.
	var target: int = rows[needed if inside else needed - 1].points
	var gap := absi(mine.points - target)
	var points := "1 point" if gap == 1 else "%d points" % gap
	var now := "%s %s" % [points, "clear" if inside else "short"]
	if rows[0].points == 0:
		now = "No points yet"
	elif gap == 0:
		now = "Level on points"
	var note := "The best team wins the title." if top else "The top two teams move up to the %s." % SeasonFormat.SERIES_NAMES[SeasonFormat.SERIES_ORDER[tier]]
	if tier > 1:
		note += " The bottom two drop to the %s." % SeasonFormat.SERIES_NAMES[SeasonFormat.SERIES_ORDER[tier - 2]]
	return {
		"title": "Title" if top else "Promotion", "now": now, "note": note,
		"value": 0.0 if rows[0].points == 0 else 1.0 if inside else float(mine.points) / target,
	}
