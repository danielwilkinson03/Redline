extends TestCase
## Playing through weeks, seasons, promotion and going broke.

var team: FakeTeam
var career: Career


func before_each() -> void:
	team = FakeTeam.make()
	career = Career.create(11, "team_1_5", CareerWorld.tracks(), team)


func test_a_season_runs_every_race_once() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	check_equal(career.week, SeasonFormat.WEEKS)
	check_equal(team.named("on_season_end").size(), 0, "an invitation may still be turned down")
	check_equal(team.named("advance_week").size(), SeasonFormat.WEEKS)
	check_equal(team.named("on_race_result").size(), 30)
	for series_id in SeasonFormat.SERIES_ORDER:
		check(career.calendar[series_id].all(func(r: Dictionary) -> bool: return r.has("order")), "a race was missed")
		check_equal(career.standings(series_id, "drivers").size(), 20)
	career.start_next_season(team)
	check_equal(team.named("on_season_end").size(), 1)


func test_race_setup_has_the_shared_shape() -> void:
	CareerWorld.play_to_phase(career, team, Career.RACE)
	var grid := {}
	for i in 20:
		grid[career.race_setup(team)["entries"][i]["car_id"]] = 20 - i
	career.set_grid(grid)
	career.set_car_choices("team_1_5_car_1", {"start_tire": "sprint", "setup": 0.5, "plan": [{"lap": 5, "tire": "steady"}]})
	var setup := career.race_setup(team)
	check_shape("race_setup", setup)
	check_equal(setup["entries"].size(), 20)
	check_equal(setup["entries"][0]["grid"], 20)
	var mine: Dictionary = setup["entries"].filter(func(e: Dictionary) -> bool: return e["car_id"] == "team_1_5_car_1")[0]
	check_equal(mine["start_tire"], "sprint")
	check_equal(career.race_setup(team)["seed"], setup["seed"], "same race every time")


func test_each_series_hears_its_own_race_count() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	for call: Dictionary in team.named("on_race_result"):
		check_equal(call["ctx"]["season_races"], SeasonFormat.RACES[call["with"]["series_id"]])


func test_champions_keep_their_names() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	var champion: Dictionary = career.history[0]["champions"]["world_title"]
	check_equal(champion["driver_name"], "Name of " + champion["driver_id"])
	check(champion["team_name"] != "", "no team name")


func test_a_race_cannot_count_twice() -> void:
	CareerWorld.play_to_phase(career, team, Career.RACE)
	var result := CareerWorld.quick_result(career, team)
	career.finish_race(result, team)
	var before := career.to_dict()
	check_equal(career.finish_race(result, team), [])
	check_equal(career.to_dict(), before)


func test_time_waits_for_the_race() -> void:
	CareerWorld.play_to_phase(career, team, Career.RACE)
	var week := career.week
	career.advance_week(team)
	check_equal(career.week, week)


func test_promotion_and_relegation() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	var order: Dictionary = career.last_summary["standings"]
	career.start_next_season(team)
	check_equal(career.season, 2)
	check_equal(career.week, 0)
	for series_id in SeasonFormat.SERIES_ORDER:
		check_equal(career.teams_in(series_id).size(), 10, series_id)
	check_equal(career.series_of[order["foundry_cup"][0]], "meridian_series")
	check_equal(career.series_of[order["foundry_cup"][2]], "foundry_cup")
	check_equal(career.series_of[order["meridian_series"][1]], "world_title")
	check_equal(career.series_of[order["meridian_series"][9]], "foundry_cup")
	check_equal(career.series_of[order["world_title"][8]], "meridian_series")
	check_equal(career.series_of[order["world_title"][0]], "world_title")


func test_rules_are_announced_early_and_applied_next_year() -> void:
	while career.week < SeasonFormat.RULES_ANNOUNCED_WEEK:
		check(career.next_rules.is_empty(), "announced too early")
		if career.phase == Career.RACE:
			career.finish_race(CareerWorld.quick_result(career, team), team)
		else:
			career.advance_week(team)
	var announced := career.next_rules.duplicate(true)
	check(not announced.is_empty(), "not announced")
	CareerWorld.play_season(career, team)
	check_equal(career.rules, announced)
	check_equal(team.named("on_season_end")[0]["with"]["next_rules"], announced)


func test_a_dominant_team_climbs_to_the_top() -> void:
	team.teams["team_1_5"]["rating"] = 100.0
	for year in 2:
		CareerWorld.play_season(career, team)
	check_equal(career.player_series(), "world_title")
	CareerWorld.play_season(career, team)
	check_equal(career.history[2]["champions"]["world_title"]["team_id"], "team_1_5")


func test_going_broke_leads_to_a_smaller_team() -> void:
	team = FakeTeam.make()
	career = Career.create(3, "team_2_5", CareerWorld.tracks(), team)
	CareerWorld.play_to_phase(career, team, Career.RACE)
	team.teams["team_2_5"]["money"] = -1
	career.finish_race(CareerWorld.quick_result(career, team), team)
	check_equal(career.phase, Career.TEAM_LOST)
	var week := career.week
	career.advance_week(team)
	check_equal(career.week, week, "time stops until a team is chosen")
	var offers := career.team_offers()
	check_equal(offers.size(), 3)
	check(offers.all(func(id: String) -> bool: return career.series_of[id] == "foundry_cup"), "not a smaller team")
	check_equal(career.take_over("team_3_1", team), [], "no such offer")
	career.take_over(offers[1], team)
	check_equal(career.player_team_id, offers[1])
	check(career.mail.any(func(m: Dictionary) -> bool: return m["type"] == "team_taken_over" and "can't borrow" in m["text"]),
		"nobody said what going broke cost")
	check_equal(career.stints.size(), 2)
	CareerWorld.play_season(career, team)
	check_equal(career.season, 2)


func test_wins_stay_with_the_player_after_changing_team() -> void:
	team = FakeTeam.make()
	career = Career.create(3, "team_2_5", CareerWorld.tracks(), team)
	for i in 2:
		CareerWorld.play_to_phase(career, team, Career.RACE)
		if i == 1:
			team.teams["team_2_5"]["money"] = -1
		career.finish_race(CareerWorld.quick_result(career, team), team)
	var counted := career.finishes(0, 99)
	check(counted > 0, "nobody finished")
	career.take_over(career.team_offers()[0], team)
	check_equal(career.finishes(0, 99), counted, "the new team's earlier races were counted")
	check_equal(_ran(career.to_dict()).values(), ["team_2_5", "team_2_5"])


func test_an_older_save_works_out_who_ran_each_race() -> void:
	for broke_racing: bool in [true, false]:
		team = FakeTeam.make()
		career = Career.create(3, "team_2_5", CareerWorld.tracks(), team)
		CareerWorld.play_to_phase(career, team, Career.RACE)
		career.finish_race(CareerWorld.quick_result(career, team), team)
		if broke_racing:
			CareerWorld.play_to_phase(career, team, Career.RACE)
			team.teams["team_2_5"]["money"] = -1
			career.finish_race(CareerWorld.quick_result(career, team), team)
		else:
			var next: int = career.next_race()["week"]
			while career.week < next - 1:
				career.advance_week(team)
			team.teams["team_2_5"]["money"] = -1
			career.advance_week(team)
		check_equal(career.phase, Career.TEAM_LOST)
		var moved := career.week
		career.take_over(career.team_offers()[0], team)
		CareerWorld.play_to_phase(career, team, Career.RACE)
		career.finish_race(CareerWorld.quick_result(career, team), team)
		var saved := career.to_dict()
		var truth := _ran(saved)
		for races: Array in saved["calendar"].values():
			for race: Dictionary in races:
				race.erase("player_team_id")
		saved["mail"] = [{"id": 1, "read": false}]
		saved = Career.migrate(saved, 4)
		check_equal(saved["mail"][0]["read"], true, "old letters would all arrive as new")
		# The week of the takeover is the one the save can't be sure of, so it claims nothing.
		for race_id: String in truth.keys():
			if _week_of(saved, race_id) == moved:
				truth.erase(race_id)
		check_equal(truth.size(), 2)
		check_equal(_ran(saved), truth)


## {race_id: the team the player ran in it}
func _ran(saved: Dictionary) -> Dictionary:
	var found := {}
	for races: Array in saved["calendar"].values():
		for race: Dictionary in races:
			if race.has("player_team_id"):
				found[race["race_id"]] = race["player_team_id"]
	return found


func _week_of(saved: Dictionary, race_id: String) -> int:
	for races: Array in saved["calendar"].values():
		for race: Dictionary in races:
			if race["race_id"] == race_id:
				return race["week"]
	return -1


func test_going_broke_in_any_week_never_skips_a_race() -> void:
	for week in range(1, SeasonFormat.WEEKS + 1):
		team = FakeTeam.make()
		career = Career.create(week, "team_2_5", CareerWorld.tracks(), team)
		while career.week < week - 1 or career.phase == Career.RACE:
			if career.phase == Career.RACE:
				career.finish_race(CareerWorld.quick_result(career, team), team)
			else:
				career.advance_week(team)
		team.teams["team_2_5"]["money"] = -1
		career.advance_week(team)
		check_equal(career.phase, Career.TEAM_LOST)
		career.take_over(career.team_offers()[0], team)
		CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
		check_equal(team.named("on_race_result").size(), 30, "week %d" % week)


func test_going_broke_in_the_bottom_series_still_brings_offers() -> void:
	for id: String in ["team_1_1", "team_1_5", "team_1_10"]:
		team = FakeTeam.make()
		career = Career.create(5, id, CareerWorld.tracks(), team)
		team.teams[id]["money"] = -1
		career.advance_week(team)
		check_equal(career.team_offers().size(), 3)
		check(not id in career.team_offers(), "offered the lost team")
		var ranked := Standings.ranked_ids(career.tables["foundry_cup"], "teams")
		ranked.erase(id)
		check_equal(career.team_offers(), ranked.slice(-3), "only the weakest teams should want them")


func test_fifty_seasons_stay_sound() -> void:
	for year in 50:
		CareerWorld.play_season(career, team)
		check_equal(career.validate(), [], "season %d" % year)
	check_equal(career.season, 51)
	check_equal(career.history.size(), 50)


func test_same_seed_same_career() -> void:
	var other_team := FakeTeam.make()
	var other := Career.create(11, "team_1_5", CareerWorld.tracks(), other_team)
	for year in 2:
		CareerWorld.play_season(career, team)
		CareerWorld.play_season(other, other_team)
	check_equal(career.to_dict(), other.to_dict())
