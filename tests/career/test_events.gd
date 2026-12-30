extends TestCase
## Special events: when they come, what they change, and that they never touch the championship.

const CAREERS := 60

var team: FakeTeam
var career: Career


func before_each() -> void:
	team = FakeTeam.make()
	for id: String in team.teams:
		team.teams[id]["money"] = 10_000_000
	career = Career.create(11, "team_1_5", CareerWorld.tracks(), team)


func test_every_season_brings_events_in_quiet_weeks() -> void:
	var tracks := {}
	for track: Dictionary in GameData.load_all()["tracks"]:
		tracks[track["id"]] = track
	for career_seed in CAREERS:
		var seen := []
		for season in range(1, 6):
			var calendar := SeasonCalendar.build(season, tracks.values(), "%d|%d|calendar" % [career_seed, season])
			for series_id in SeasonFormat.SERIES_ORDER:
				var planned := SpecialEvents.schedule(career_seed, season, calendar[series_id], tracks)
				check_equal(planned.size(), SpecialEvents.PER_SEASON)
				for event: Dictionary in planned:
					check(SeasonCalendar.race_in_week(calendar, series_id, event["week"]).is_empty(), "an event clashes with a race")
					check(event["week"] >= SpecialEvents.FIRST_WEEK and event["week"] < SeasonFormat.WEEKS, "week %d" % event["week"])
					check(tracks.has(event["track_id"]), "no such track")
					check(not event["track_id"] in SpecialEvents.find(event["id"])["avoid"], "%s at %s" % [event["id"], event["track_id"]])
				check(planned[0]["week"] < planned[1]["week"], "out of order")
				check(planned[0]["track_id"] != planned[1]["track_id"], "the same track twice")
				if series_id == "foundry_cup":
					seen.append_array(planned.map(func(e: Dictionary) -> String: return e["id"]))
		for i in range(0, seen.size(), SpecialEvents.EVENTS.size()):
			var round_ := seen.slice(i, i + SpecialEvents.EVENTS.size())
			for id: String in round_:
				check_equal(round_.count(id), 1, "an event came back before the others had a turn")


func test_event_numbers_make_sense() -> void:
	for event: Dictionary in SpecialEvents.EVENTS:
		for tier in [1, 2, 3]:
			var terms := SpecialEvents.terms(event["id"], tier)
			check(terms["fee"] > 0 and terms["prizes"][0] > terms["fee"], "%s: winning loses money" % event["id"])
			for i in range(1, terms["prizes"].size()):
				check(terms["prizes"][i] < terms["prizes"][i - 1], "%s: a worse place pays more" % event["id"])
			for skill: String in terms["learn"]:
				check(skill in TeamBalance.SKILLS, "no skill called " + skill)


func test_skipping_events_changes_nothing() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	check_equal(career.week, SeasonFormat.WEEKS)
	check_equal(career.event_log, [])
	check_equal(team.named("on_event_result"), [])
	check_equal(team.teams["team_1_5"]["money"], 10_000_000)


func test_an_event_runs_and_leaves_the_championship_alone() -> void:
	var offer := _to_event()
	var other := Career.from_dict(career.to_dict(), CareerWorld.tracks())
	var tables := career.tables.duplicate(true)
	var calendar := career.calendar.duplicate(true)
	check_equal(career.enter_event(team)["ok"], true)
	check_equal(career.phase, Career.RACE)
	check_equal(career.due_race()["race_id"], offer["race_id"])
	check_equal(career.enter_event(team)["ok"], false, "entered twice")
	var week := career.week
	career.advance_week(team)
	check_equal(career.week, week, "time moved on without the event")
	var setup := career.race_setup(team)
	check_shape("race_setup", setup)
	check_equal(setup["event"], offer["id"])
	var result := CareerWorld.quick_result(career, team)
	career.finish_race(result, team)
	check_equal(career.phase, Career.MANAGE)
	check_equal(career.event, {})
	check_equal(career.event_log.size(), 1)
	check_equal(career.event_log[0]["places"].size(), 2)
	check_equal(career.finish_race(result, team), [], "an event counted twice")
	check_equal(team.named("on_event_result").size(), 1)
	check(career.tables == tables and career.calendar == calendar, "the championship changed")
	check_equal(career.open_event(), {}, "the event can be run again")
	# From here, the season is the one a player who stayed home would have.
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	CareerWorld.play_to_phase(other, team, Career.SEASON_OVER)
	check(career.tables == other.tables, "the rest of the season changed")


func test_a_team_that_cannot_pay_stays_home() -> void:
	_to_event()
	team.teams["team_1_5"]["money"] = 5
	check_equal(career.enter_event(team)["ok"], false)
	check_equal([career.phase, career.event, team.teams["team_1_5"]["money"]], [Career.MANAGE, {}, 5])


func test_an_entered_event_survives_saving() -> void:
	_to_event()
	career.enter_event(team)
	var text := JSON.stringify(career.to_dict(), "", true, true)
	var again := Career.from_dict(JSON.parse_string(text), CareerWorld.tracks())
	check(again != null, "the save was refused")
	check_equal(again.validate(), [])
	# Whole numbers come back from JSON as decimals, so send both the same way before comparing.
	var trip := func(setup: Dictionary) -> String: return JSON.stringify(JSON.parse_string(JSON.stringify(setup, "", true, true)), "", true, true)
	for key: String in career.race_setup(team):
		check_equal(trip.call({"it": again.race_setup(team)[key]}), trip.call({"it": career.race_setup(team)[key]}), key)
	var fewer := CareerWorld.tracks().filter(func(t: Dictionary) -> bool: return t["id"] != career.event["track_id"])
	check(not Career.from_dict(career.to_dict(), fewer).race_setup(team).is_empty(), "a removed track ended the career")


func test_a_career_from_before_events_gets_them() -> void:
	var old := career.to_dict()
	old.erase("event")
	old.erase("event_log")
	career = Career.from_dict(Career.migrate(old, 2), CareerWorld.tracks())
	check(not _to_event().is_empty(), "no event")


func test_each_twist_does_what_it_says() -> void:
	var normal := SampleData.track()
	var before := normal.duplicate(true)
	var entries := team.race_entries(career.teams_in("foundry_cup"))
	check_equal(SpecialEvents.laps(SpecialEvents.find("long_haul"), normal), 18)
	check_equal(SpecialEvents.laps(SpecialEvents.find("all_or_nothing"), normal), 8)
	check_equal(SpecialEvents.track(SpecialEvents.find("storm_run"), normal)["weather"]["rain_chance"], 1.0)
	check(normal == before, "the real track changed")
	SpecialEvents.prepare_entries(SpecialEvents.find("back_to_front"), entries)
	for entry: Dictionary in entries:
		for other: Dictionary in entries:
			check(entry["rating"] >= other["rating"] or entry["grid"] < other["grid"], "a stronger car starts ahead")
	SpecialEvents.prepare_entries(SpecialEvents.find("all_or_nothing"), entries, "a")
	var drawn := entries.map(func(e: Dictionary) -> int: return e["grid"])
	SpecialEvents.prepare_entries(SpecialEvents.find("all_or_nothing"), entries, "b")
	check(entries.map(func(e: Dictionary) -> int: return e["grid"]) != drawn, "the draw is always the same")
	drawn.sort()
	check_equal(drawn, range(1, 21))
	SpecialEvents.prepare_entries(SpecialEvents.find("level_field"), entries)
	check(entries.all(func(e: Dictionary) -> bool: return e["car"] == entries[0]["car"]), "the cars differ")


func _to_event() -> Dictionary:
	for step in 60:
		if not career.open_event().is_empty():
			return career.open_event()
		if career.phase == Career.RACE:
			career.finish_race(CareerWorld.quick_result(career, team), team)
		else:
			career.advance_week(team)
	check(false, "no event ever came")
	return {}
