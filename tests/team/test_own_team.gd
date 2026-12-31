extends TestCase
## Starting a career with a team of your own.

const SPEC := {"name": "Test Pilots", "series_id": "foundry_cup", "colors": {"primary": "#112233", "secondary": "#ffeedd", "ribbon": "#ff8800"},
	"badge": {"shape": "shield", "mark": "bolt"}}

var data: Dictionary
var w: TeamWorld


func before_each() -> void:
	data = GameData.load_all()
	w = TeamWorld.create(5, data.series.map(func(s: Dictionary) -> Dictionary:
		return s.merged({"team_count": 10, "races": SeasonFormat.RACES[s.id]})), data)


func test_it_takes_the_weakest_teams_place_and_races_a_season() -> void:
	var weakest := OwnTeam.seller(w, "foundry_cup").duplicate(true)
	var answer := w.found_team(SPEC)
	check(answer.ok, answer.get("reason", ""))
	check_equal(answer.replaced.id, weakest.id)
	check(not w.state.teams.has(weakest.id), "the old team is gone")
	check_equal(w.teams_in("foundry_cup").size(), 10)
	check_equal(w.validate(), [] as Array[String])
	var t := w.team(answer.team_id)
	check_equal([t.name, t.code, t.badge.mark, t.car], ["Test Pilots", "TES", "bolt", weakest.car])
	check_equal(w.staff_in(t.id, "race_engineer").is_empty(), false)
	var career := Career.create(5, answer.team_id, data.tracks, w)
	while career.phase == Career.MANAGE:
		career.advance_week(w)
	var setup := career.race_setup(w)
	check_shape("race_setup", setup)
	var mine: Array = setup.entries.filter(func(e: Dictionary) -> bool: return e.is_player)
	check_equal(mine.size(), 2)
	check_equal([mine[0].team_name, mine[0].car_id, mine[0].color], ["Test Pilots", "own_team_1", "#ff8800"])
	while career.season == 1:
		match career.phase:
			Career.RACE:
				setup = career.race_setup(w)
				career.finish_race(QuickRace.run(career.due_race(), setup.entries, setup.laps, "x%d" % career.week), w)
			Career.SEASON_OVER:
				career.start_next_season(w)
			Career.TEAM_LOST:
				check(false, "a new team should last a season")
				return
			_:
				TeamAI.run_week(w, t)
				career.advance_week(w)
	check_equal(w.validate(), [] as Array[String])
	check_equal(TeamWorld.from_dict(w.to_dict()).team("own_team").badge, SPEC.badge)


func test_what_will_not_do() -> void:
	var bad := {
		"no name": {"name": "  \n "}, "long name": {"name": "A".repeat(OwnTeam.LONGEST_NAME + 1)},
		"taken name": {"name": w.teams_in("world_title")[0].name.to_upper()}, "no series": {"series_id": "moon_cup"},
		"no color": {"colors": {"primary": "#112233", "secondary": "blue-ish", "ribbon": "#ff8800"}}, "no badge": {"badge": {}},
	}
	for what: String in bad:
		check(not w.found_team(SPEC.merged(bad[what], true)).ok, what)
	check_equal(w.state.teams.size(), 30, "a refusal changes nothing")
	check(w.found_team(SPEC).ok, "a good one still works")
	check(not w.found_team(SPEC.merged({"name": "Second Try"}, true)).ok, "one is enough")


func test_names_are_tidied_and_codes_are_unique() -> void:
	var taken: String = w.teams_in("foundry_cup")[0].code
	var answer := w.found_team(SPEC.merged({"name": "  Ünder   the 7 Hills ", "code": taken}, true))
	check(answer.ok, answer.get("reason", ""))
	var t := w.team(answer.team_id)
	check_equal(t.name, "Ünder the 7 Hills")
	check_equal(t.code.length(), 3)
	var codes := {}
	for team: Dictionary in w.state.teams.values():
		codes[team.code] = true
	check_equal(codes.size(), 30)
