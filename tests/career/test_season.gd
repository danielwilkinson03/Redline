extends TestCase
## Calendars, points, tables and rule changes.


func test_calendar_has_the_right_races_in_order() -> void:
	var calendar := SeasonCalendar.build(1, CareerWorld.tracks(), "a")
	for series_id in SeasonFormat.SERIES_ORDER:
		var races: Array = calendar[series_id]
		check_equal(races.size(), SeasonFormat.RACES[series_id], series_id)
		check_equal(races[0]["week"], SeasonFormat.FIRST_RACE_WEEK)
		check_equal(races[-1]["week"], SeasonFormat.WEEKS)
		for i in range(1, races.size()):
			check(races[i]["week"] > races[i - 1]["week"], "two races in one week")
			check(races[i]["track_id"] != races[i - 1]["track_id"], "same track twice running")


func test_calendar_changes_each_season_but_not_on_reload() -> void:
	var tracks := CareerWorld.tracks()
	check_equal(SeasonCalendar.build(1, tracks, "a"), SeasonCalendar.build(1, tracks, "a"))
	check(SeasonCalendar.build(1, tracks, "a") != SeasonCalendar.build(1, tracks, "b"), "never changes")


func test_the_finale_comes_last_each_year() -> void:
	var tracks := CareerWorld.tracks(24)
	tracks[4]["id"] = SeasonFormat.FINALE["world_title"]
	tracks[4]["series_ids"] = ["world_title"]
	var finales := 0
	for season in range(1, 10):
		var calendar := SeasonCalendar.build(season, tracks, "f%d" % season)
		if calendar["world_title"].any(func(r: Dictionary) -> bool: return r["track_id"] == tracks[4]["id"]):
			finales += 1
			check_equal(calendar["world_title"][-1]["track_id"], tracks[4]["id"])
		check_equal(calendar["world_title"].size(), 12)
	check(finales > 0, "never visited")


func test_the_real_world_fits_a_season() -> void:
	var data := GameData.load_all()
	check_equal(data["series"].map(func(s: Dictionary) -> String: return s["id"]), SeasonFormat.SERIES_ORDER)
	for series: Dictionary in data["series"]:
		check_equal(series["name"], SeasonFormat.SERIES_NAMES[series["id"]])
		check_equal(data["teams"].filter(func(t: Dictionary) -> bool: return t["series_id"] == series["id"]).size(), 10)
	var calendar := SeasonCalendar.build(1, data["tracks"], "real")
	for series_id in SeasonFormat.SERIES_ORDER:
		var used := {}
		for race: Dictionary in calendar[series_id]:
			used[race["track_id"]] = true
		check_equal(used.size(), SeasonFormat.RACES[series_id], "every race on its own track")
	check_equal(calendar["world_title"][-1]["track_id"], "aurel_crown")


func test_quick_results_have_the_shared_shape_and_favor_the_strong() -> void:
	var team := FakeTeam.make()
	var ids := team.team_ids().slice(0, 10)
	var strong_wins := 0
	for i in 200:
		var result := QuickRace.run({"race_id": "r", "track_id": "t"}, team.race_entries(ids), 12, "q%d" % i)
		if i == 0:
			check_shape("race_result", result)
		if result["classification"][0]["team_id"] in ids.slice(5):
			strong_wins += 1
	check_between(strong_wins, 120, 199, "the stronger half should usually win, but not always")


func test_points() -> void:
	var rules := RuleChanges.STARTING_RULES.duplicate()
	check_equal(SeasonFormat.points_for(1, true, false, false, rules), 30)
	check_equal(SeasonFormat.points_for(12, true, false, false, rules), 1)
	check_equal(SeasonFormat.points_for(13, true, false, false, rules), 0)
	check_equal(SeasonFormat.points_for(1, false, true, true, rules), 0, "retired")
	rules.merge({"fastest_lap_points": 2, "final_round_multiplier": 2}, true)
	check_equal(SeasonFormat.points_for(2, true, true, true, rules), 52)


func test_ties_go_to_the_better_finishes() -> void:
	var table := Standings.empty(["a", "b"])
	Standings.add_race(table, [
		{"driver_id": "a1", "team_id": "a", "position": 1, "dnf": false, "points": 10},
		{"driver_id": "b1", "team_id": "b", "position": 2, "dnf": false, "points": 10}])
	check_equal(Standings.ranked_ids(table, "teams"), ["a", "b"])
	Standings.add_race(table, [
		{"driver_id": "b1", "team_id": "b", "position": 1, "dnf": false, "points": 5},
		{"driver_id": "a1", "team_id": "a", "position": 2, "dnf": false, "points": 5}])
	Standings.add_race(table, [
		{"driver_id": "b1", "team_id": "b", "position": 3, "dnf": false, "points": 0},
		{"driver_id": "a1", "team_id": "a", "position": 4, "dnf": true, "points": 0}])
	check_equal(Standings.ranked_ids(table, "drivers"), ["b1", "a1"], "a retirement is not a finish")


func test_rules_change_every_year_without_quick_repeats() -> void:
	var rules := RuleChanges.STARTING_RULES.duplicate(true)
	var last := []
	for season in range(2, 60):
		rules = RuleChanges.choose(rules, season, "seed|%d" % season)
		check_equal(rules["changes"].size(), 2 if season % 3 == 0 else 1)
		check(not rules["car_effects"].is_empty(), "no effect on cars")
		var id: String = rules["changes"][0]["id"]
		check(not id in last, "repeated too soon: " + id)
		last.append(id)
		if last.size() > RuleChanges.NO_REPEAT:
			last.pop_front()
		check(SeasonFormat.POINTS.has(rules["points_system"]), "unknown points system")
