extends TestCase
## The career and the real teams together, over many seasons.


func test_seasons_with_the_real_teams() -> void:
	var parts := {"team": TeamWorld, "race": FakeRace, "qualifying": FakeQualifying}
	var store := SaveStore.new("user://test_real_teams")
	store.erase("one")
	var data := GameData.load_all()
	for series: Dictionary in data["series"]:
		series["team_count"] = 10
	var team := TeamWorld.create(5, data["series"], data)
	var career := Career.create(5, team.team_ids()[0], data["tracks"], team)
	var session: GameSession = GameSession.start(store, "one", parts, career, team)["session"]
	for step in 100:
		career = session.career
		match career.phase:
			Career.MANAGE:
				career.advance_week(session.team)
			Career.RACE:
				var setup := career.race_setup(session.team)
				if step < 5:
					check_shape("race_setup", setup)
				career.finish_race(QuickRace.run(career.due_race(), setup["entries"], setup["laps"], str(step)), session.team)
			Career.SEASON_OVER:
				check_equal(session.team.validate(), [])
				career.start_next_season(session.team)
			Career.TEAM_LOST:
				career.take_over(career.team_offers()[0], session.team)
		if step % 20 == 0:
			check_equal(session.save(step, "test"), OK)
			var before := [career.to_dict(), session.team.to_dict()]
			var result := GameSession.resume(store, "one", parts, data["tracks"])
			check_equal(result["error"], "")
			check_equal(result["notices"], [])
			session = result["session"]
			check(before == [session.career.to_dict(), session.team.to_dict()], "changed by saving at step %d" % step)
	check(session.career.season >= 2, "only reached season %d" % session.career.season)
	store.erase("one")
