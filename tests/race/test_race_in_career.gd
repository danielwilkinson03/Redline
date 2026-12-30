extends TestCase
## Real teams, tracks, qualifying and race together, saved to a file and resumed halfway.


func test_a_real_race_weekend_survives_leaving_halfway() -> void:
	var parts := {"team": TeamWorld, "race": RaceSim, "qualifying": QualifyingSim}
	var store := SaveStore.new("user://test_race_in_career")
	store.erase("one")
	var data := GameData.load_all()
	for series: Dictionary in data["series"]:
		series["team_count"] = 10
	var team := TeamWorld.create(9, data["series"], data)
	var career := Career.create(9, team.team_ids()[0], data["tracks"], team)
	var session: GameSession = GameSession.start(store, "one", parts, career, team)["session"]
	while career.phase != Career.RACE:
		career.advance_week(team)

	var qualifying: QualifyingSim = session.start_live("qualifying")
	qualifying.run_to_end()
	var pole: String = session.finish_live()["result"]["grid"][0]

	var race: RaceSim = session.start_live("race")
	check_equal(race.state()["cars"][0]["car_id"], pole, "pole starts first")
	race.advance(150.0)
	check_equal(session.save(1, "test"), OK)
	race.run_to_end()
	var expected := race.result()

	var resumed: Dictionary = GameSession.resume(store, "one", parts, data["tracks"])
	check_equal(resumed["error"], "")
	check_equal(resumed["notices"], [])
	session = resumed["session"]
	check_near(session.live.t, 150.0, 0.001, "resumes where it stopped")
	session.live.run_to_end()
	check(session.live.result() == expected, "the resumed race finished differently")
	var finished := session.finish_live()
	check_shape("race_result", finished["result"])
	check(session.career.phase != Career.RACE, "the race counted")
	store.erase("one")
