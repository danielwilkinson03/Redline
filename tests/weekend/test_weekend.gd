extends TestCase
## Plays real race weekends through the app's own screens, by pressing their buttons.

var _frame: SubViewport
var _app: UiApp
var _game: WeekendGame


func before_each() -> void:
	UiScreen.pretend_insets = UiStage.INSETS
	Look.reduce_motion = true
	UiSettings.path = "user://settings_weekend.cfg"
	_frame = SubViewport.new()
	_frame.size = Vector2i(1280, 2856)
	tree.root.add_child(_frame)
	_game = WeekendGame.make()
	await _open_app()


func after_each() -> void:
	_frame.queue_free()
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
	DirAccess.remove_absolute(UiSettings.path)
	UiSettings.path = "user://settings.cfg"
	_game.save_now()  # Waits for any save still being written, so none outlives its test.
	WeekendGame.clean_up()
	await tree.process_frame


func test_a_whole_weekend_from_preparation_to_results() -> void:
	var career := _game.session.career
	check_equal(RaceWeekend.screen_for(_game.session), "prep")
	_app.go("prep")
	check_equal(_app.screen.data.track.name, career.race_setup(_game.session.team)["track"]["name"])
	var me: String = _app.screen.data.cars[0].car_id
	await _press("Go to qualifying")
	check_equal(RaceWeekend.screen_for(_game.session), "qualifying")
	await _qualify()
	check_equal(career.weekend["grid"].size(), 20)
	check_equal(_app.screen.data.results.size(), 20)
	for button: String in ["Set up for the race", "Top speed", "Straights", "Hard", "Make the plan"]:
		await _press(button)
	check_equal([career.weekend["cars"][me]["gears"], career.weekend["cars"][me]["aero"]], ["top_speed", "straights"])
	check_equal(career.weekend["cars"][me]["start_tire"], "steady")
	check(career.weekend["cars"][me].has("plan"), "no plan was kept")
	check_equal(RaceWeekend.screen_for(_game.session), "qualifying")
	await _press("Start the race")
	check_equal(_app.current, "race")
	check(_game.session.live is RaceSim, "no real race is running")
	for entry: Dictionary in RaceWeekend.mine(_game.session.live.setup):
		if entry["car_id"] == me:
			check_equal([entry["gears"], entry["aero"], entry["start_tire"]], ["top_speed", "straights", "steady"], "the race has other choices")
	var asked := _race_to_the_end()
	check(asked > 0, "the player was never asked anything")
	check(_labels().any(func(t: String) -> bool: return t.contains("finished") or t.contains("is out")), "no finish words")
	await _press("See the result")
	await _press("See what decided it")
	check_equal(_app.current, "debrief")
	check(_game.session.live == null, "the race is still open")
	check(career.phase != Career.RACE, "the race did not count")
	check_equal(RaceWeekend.screen_for(_game.session), "")
	check(not _app.screen.data.moments.is_empty(), "nothing decided the race")
	check_equal(_app.screen.data.lines[0].values[0], _app.screen.data.cars[0].grid)
	check(_app.screen.data.earned.size() > 1, "no money was earned")


func test_five_lights_come_before_the_race() -> void:
	_app.go("qualifying")
	await _qualify()
	await _press("Start now")
	var sim: RaceSim = _game.session.live
	var seen := []
	for i in 60:
		_app.connector.step(0.1)
		var lit := int(_app.screen.data.lights)
		if lit not in seen:
			seen.append(lit)
		check(sim.t == 0.0 or lit == -1, "the race began under the lights")
	check_equal(seen, [0, 1, 2, 3, 4, 5, -1])
	check(sim.t > 0.0, "the race never began")
	await _reopen()
	_app.go("race")
	_app.connector.step(0.1)
	check_equal(int(_app.screen.data.lights), -1, "the lights came on again partway through a race")


func test_a_qualifying_session_run_by_hand() -> void:
	_app.go("prep")
	await _press("Go to qualifying")
	var sim: QualifyingSim = _game.session.live
	var me: String = _app.screen.car
	await _send_out(me, ["Top speed", "Straights", "Hard", "1 lap"])
	check_equal(_app.screen._state_of(me).phase, "out_lap")
	var chosen: Dictionary = _game.session.career.weekend["cars"][me]
	check_equal([chosen["gears"], chosen["aero"]], ["top_speed", "straights"])
	await _press("Cancel lap for %s" % _app.screen.data.cars[me].name)
	check_equal(_app.screen._state_of(me).phase, "in_lap")
	await _press("Play at 10x")
	_until(func() -> bool: return _app.screen._state_of(me).can_send)
	check_equal(int(_app.screen._state_of(me).attempts_left), 3, "a run given up before its first lap counts")
	await _send_out(me, ["2 laps"])
	_until(func() -> bool: return _app.screen._state_of(me).laps_set == 2 and _app.screen._state_of(me).can_send)
	check(_app.screen._state_of(me).mark != "", "its last sector has no mark")
	await _press("Send out %s" % _app.screen.data.cars[me].name)
	check_equal(_app.screen.data.garage[me].previous.map(func(l: Dictionary) -> int: return l.lap), [2, 1])
	check_equal([_app.screen._setup_page._setup.gears, _app.screen._setup_page._setup.aero], ["top_speed", "straights"], "the setup was forgotten between runs")
	check(_labels().any(func(l: String) -> bool: return l.begins_with("Lap 2 was ")), "the laps are not compared")
	var at := sim.t
	_run(1.0)
	at = sim.t
	_run(5.0)
	check_between(sim.t - at, 0.1, 1.5, "seconds of qualifying in five while choosing")
	await _press("Let %s run this car" % _app.screen.data.garage[me].advice.who)
	check(_app.screen._state_of(me).auto, "the engineer did not take over")
	_until(func() -> bool: return sim.is_finished())
	check(sim.laps_of(me).size() > 2, "the engineer never sent the car out")
	var place: int = _app.screen._state_of(me).position
	await _press("See the grid")
	check_equal(_app.screen.data.phase, "results")
	check_equal(int(_game.session.career.weekend["grid"][me]), place)
	check(_game.session.live == null, "the session is still open")


func test_skipping_qualifying_never_freezes_the_screen() -> void:
	_app.go("prep")
	await _press("Go to qualifying")
	var sim: QualifyingSim = _game.session.live
	_app.screen.act("skip")
	check(not sim.is_finished(), "the whole session ran inside one press")
	check_equal(_app.screen.data.radio.text.right(3), "...")
	var longest := 0
	while not sim.is_finished():
		var began := Time.get_ticks_msec()
		_app.connector.step(0.016)
		longest = maxi(longest, Time.get_ticks_msec() - began)
	check(longest < 150, "one frame took %d ms" % longest)
	check_equal(_app.screen.data.state.phase, "finished")
	check(sim.state()["cars"].all(func(c: Dictionary) -> bool: return c["laps_set"] > 0), "a car has no lap")


func test_rain_shows_at_once_on_an_open_setup_page() -> void:
	_app.go("prep")
	await _press("Go to qualifying")
	await _press("Send out %s" % _app.screen.data.cars[_app.screen.car].name)
	check(not _labels().any(func(l: String) -> bool: return l.begins_with("Raining")), "it is raining already")
	var sim: QualifyingSim = _game.session.live
	sim.rain = 0.6
	_app.connector._hear({"type": "rain_start", "car_id": "", "data": {}})
	_app.connector._show()
	check(_app.screen._setup_page._sky_words.text.begins_with("Raining"), "the open Setup page still says %s" % _app.screen._setup_page._sky_words.text)


func test_a_quicker_lap_under_way_shows_the_gain() -> void:
	var marks := SectorMarks.new()
	for time: float in [28.5, 30.0, 29.0]:
		marks._count("a", [28.5, 30.0, 29.0].find(time), time)
	marks._count("a", 0, 28.2)
	check_equal(marks.split_of({"car_id": "a", "laps_set": 1, "sectors": [28.2]}), "-0.30 so far")
	marks._count("a", 1, 30.1)
	check_equal(marks.split_of({"car_id": "a", "laps_set": 1, "sectors": [28.2, 30.1]}), "-0.20 so far")


func test_the_whole_track_button_stays_while_zoomed_in() -> void:
	_app.go("prep")
	await _press("Go to qualifying")
	_app.connector._open_view()
	_app.connector._view._was_whole = false
	for i in LiveConnector.CAMERAS.size():
		_app.connector._live_action("camera", {})
		check_equal(_app.screen._whole.visible, _app.connector._camera == "overhead", _app.connector._camera)


func test_an_older_setup_choice_still_counts() -> void:
	_app.go("prep")
	var id: String = _app.screen.data.cars[0].car_id
	var kept: Dictionary = _game.session.career.weekend["cars"][id]
	kept.erase("gears")
	kept.erase("aero")
	kept["setup"] = 0.6
	kept["setup_id"] = "straights"
	await _reopen()
	_app.go("prep")
	check_equal(_app.screen.data.cars[0].aero, "straights")


func test_commands_reach_the_real_race() -> void:
	await _start_race()
	var sim: RaceSim = _game.session.live
	_run(20.0)
	var car := RaceForecast.car_of(sim, _app.screen.car)
	await _open_strategy()
	await _press("Push")
	check_equal(car.pace, 2)
	await _press("Wet")
	await _press("Quick")
	await _press(_app.screen.data.pit[car.car_id].when)
	check_equal([car.pit_tire, car.pit_quick], [2, true])
	check_equal(_app.screen.data.pit[car.car_id].booked.tire, "wet")
	await _open_strategy()
	await _press("Cancel the stop")
	check_equal(car.pit_tire, -1)
	await _open_strategy()
	await _press("Hold position")
	check_equal(_app.screen.data.orders[car.car_id], "hold")
	await _press("Back to the race")
	var before := sim.t
	await _press("Play at 2x")
	_app.connector.step(0.1)
	_run(5.0)
	check(sim.t - before > 8.0, "double speed only ran %s seconds" % (sim.t - before))


func test_pausing_stops_the_race_and_choosing_slows_it() -> void:
	await _start_race()
	var sim: RaceSim = _game.session.live
	_run(20.0)
	_app.back()
	_run(1.0)
	var at := sim.t
	_run(5.0)
	check_equal(sim.t, at, "the race ran while paused")
	await _press("Back to the race")
	_run(2.0)
	check(sim.t > at, "the race did not carry on")
	await _open_strategy()
	_run(1.0)
	at = sim.t
	_run(5.0)
	check_between(sim.t - at, 0.1, 1.5, "race seconds in five while choosing")
	_app.connector._slows = false
	_run(1.0)
	at = sim.t
	_run(5.0)
	check_between(sim.t - at, 4.5, 5.5, "race seconds in five with slowing turned off")


func test_leaving_and_reopening_at_every_stage_loses_nothing() -> void:
	_app.go("prep")
	await _press("Pit stops")
	await _reopen()
	check_equal(RaceWeekend.screen_for(_game.session), "prep")
	_app.go("prep")
	check(_app.screen.data.practice.done, "practice was forgotten")
	await _press("Go to qualifying")
	var me: String = _app.screen.car
	await _send_out(me, ["Top speed", "Straights", "2 laps"])
	_run(40.0)
	var before: Dictionary = _game.session.live.state()
	check(before.cars.any(func(c: Dictionary) -> bool: return c.laps_set > 0), "nobody has set a lap")
	await _reopen()
	check_equal(RaceWeekend.screen_for(_game.session), "qualifying")
	_app.go("qualifying")
	check_equal(JSON.stringify(_game.session.live.state()), JSON.stringify(before), "the session changed while the app was closed")
	check_equal([_app.screen._state_of(me).gears, _app.screen._state_of(me).aero], ["top_speed", "straights"])
	await _qualify()
	var grid: Dictionary = _game.session.career.weekend["grid"].duplicate()
	var note: String = _app.screen.data.result_note
	await _reopen()
	check_equal(RaceWeekend.screen_for(_game.session), "qualifying")
	_app.go("qualifying")
	check(_app.screen.data.phase == "results" and _app.screen.data.result_note == note, "qualifying was forgotten")
	check(_game.session.career.weekend["grid"] == grid, "the grid changed")
	await _press("Start now")
	_run(90.0)
	var at: float = _game.session.live.t
	await _reopen()
	check_equal(RaceWeekend.screen_for(_game.session), "race")
	_app.go("race")
	check_equal(_game.session.live.t, at)
	_race_to_the_end()
	check(_game.session.live.is_finished(), "the resumed race never finished")
	# Closed after the flag but before the results.
	await _reopen()
	_app.go("race")
	await _press("See the result")
	await _press("See what decided it")
	check_equal(_app.current, "debrief")


func test_the_race_can_be_set_up_again_after_qualifying() -> void:
	_app.go("prep")
	_app.go("qualifying")
	await _qualify()
	await _reopen()
	_app.go("home")
	_app.go("qualifying")
	await _press("Set up for the race")
	check_equal(_app.current, "prep")
	await _press("Wet")
	check_equal(_game.session.career.weekend["cars"][_app.screen.data.cars[0].car_id]["start_tire"], "wet")
	await _press("Acceleration")
	check_equal(_game.session.career.weekend["cars"][_app.screen.data.cars[0].car_id]["gears"], "acceleration")
	await _press("Make the plan")
	_app.back()
	_app.back()
	check_equal([_app.current, _app.screen.data.phase], ["qualifying", "results"])
	_app.back()
	check_equal(_app.current, "home", "back went round in circles")


func test_a_new_setup_brings_new_plans() -> void:
	_app.go("prep")
	await _qualify()
	_app.go("prep")
	await _press("Straights")
	var id: String = _app.screen.data.cars[0].car_id
	var fresh := RaceSim.create(_game.session.career.race_setup(_game.session.team))
	check_near(RaceForecast.car_of(_app.connector._sim, id).wear_factor, RaceForecast.car_of(fresh, id).wear_factor, 0.0001)
	var kept: Dictionary = _game.session.career.weekend["cars"][id]
	var now: Array = _app.connector._plans(id, kept["start_tire"]).filter(func(p: Dictionary) -> bool: return p["id"] == kept["plan_id"])
	check_equal(kept["plan"], now[0]["stops"])


func test_an_answer_to_an_old_question_is_ignored() -> void:
	await _start_race()
	_run(20.0)
	var id: String = _app.screen.car
	var pit := {"id": "pit", "commands": [{"type": "pit", "car_id": id, "tire": "wet", "crew": "careful"}]}
	_app.connector._call = {"id": "new", "car_id": id, "kind": "surface", "lap": 9, "from": "Test", "text": "Test", "urgent": false,
		"options": [pit.merged({"title": "Pit", "note": "Test"}), {"id": "stay", "title": "Stay out", "note": "Test", "commands": []}]}
	_app.connector.on_action("call", {"id": "old", "option": "pit"})
	check_equal(RaceForecast.car_of(_game.session.live, id).pit_tire, -1)
	check_equal(_app.connector._call.get("id"), "new")
	_app.connector.on_action("call", {"id": "new", "option": "pit"})
	check_equal(RaceForecast.car_of(_game.session.live, id).pit_tire, 2)


func test_news_of_your_own_car_is_not_talked_over() -> void:
	await _start_race()
	_run(20.0)
	var wall: UiConnector = _app.connector
	wall._radio = null
	wall._radio_waiting.clear()
	wall._hear({"type": "retired", "car_id": _app.screen.car, "data": {"cause": "crash"}})
	wall._hear({"type": "safety_car_out", "car_id": ""})
	check(wall._radio.text.contains("out of the race"), wall._radio.text)
	_run(3.0)
	check(wall._radio.text.contains("Safety car"), wall._radio.text)


func test_a_place_won_is_announced_with_a_headline() -> void:
	await _start_race()
	_run(20.0)
	var wall: UiConnector = _app.connector
	var order: Array = wall._state["cars"].map(func(c: Dictionary) -> String: return c["car_id"])
	var me: String = _app.screen.car
	var rival: String = order.filter(func(id: String) -> bool: return not id in _app.screen.data.mine)[0]
	for case: Array in [[me, rival, "Overtake!"], [rival, me, "Place lost"]]:
		wall._radio = null
		wall._radio_waiting.clear()
		wall._hear({"type": "overtake", "car_id": case[0], "other_id": case[1]})
		wall._show()
		check(case[2] in _labels(), "no headline: " + case[2])


func test_sponsors_goals_are_shown_before_the_race() -> void:
	var team: TeamWorld = _game.session.team
	var offers: Array = team.team(_game.team_id()).sponsor_offers
	check(offers.any(func(o: Dictionary) -> bool: return team.sign_sponsor(_game.team_id(), o.id).ok), "no sponsor would sign")
	_app.go("prep")
	var goals: Array = team.race_goals(_game.team_id())
	check(not goals.is_empty(), "the new sponsor asks for nothing")
	for goal: Dictionary in goals:
		check(goal.text in _labels() and Look.money(goal.pay) in _labels(), goal.text)


func test_the_grid_shows_championship_places_once_there_are_points() -> void:
	_app.go("qualifying")
	await _qualify()
	check(_app.screen.data.results.all(func(r: Dictionary) -> bool: return r.standing == 0), "places before anyone has scored")
	var career := _game.session.career
	var pole: Dictionary = _app.screen.data.results[0]
	career.tables[career.player_series()]["drivers"][pole.person] = {"points": 25, "finishes": [1], "team_id": ""}
	_app.refresh()
	check_equal(int(_app.screen.data.results[0].standing), 1)
	check("1st in championship" in _labels(), "the grid does not say who leads")


func test_the_last_race_of_a_season_shows_what_it_earned() -> void:
	var career := _game.session.career
	for race: Dictionary in career.calendar[career.player_series()]:
		if race["week"] == career.week:
			race["week"] = SeasonFormat.WEEKS
		elif race["week"] == SeasonFormat.WEEKS:
			race["week"] = career.week
	career.week = SeasonFormat.WEEKS
	await _start_race()
	_game.session.live.run_to_end()
	_app.connector.step(0.1)
	await _press("See the result")
	await _press("See what decided it")
	check_equal(career.phase, Career.SEASON_OVER)
	check(_app.screen.data.earned.any(func(e: Dictionary) -> bool: return e.title == "Prize money"), "no prize money: %s" % [_app.screen.data.earned])


func test_a_quick_race_plays_through_and_ends_at_the_menu() -> void:
	var before: Dictionary = _game.session.career.to_dict()
	_app.go("menu")
	_game.start_quick_race()
	_app.go("prep")
	_app.go("qualifying")
	await _qualify()
	await _press("Start now")
	check(_app.screen.data.quick, "the race screen was not told")
	_race_to_the_end()
	await _press("See the result")
	await _press("See what decided it")
	check_equal(_app.current, "debrief")
	check(not _app.screen.data.earned.any(func(line: Dictionary) -> bool: return line.title == "Prize money"), "a quick race paid money")
	await _leave_results()
	check_equal(_app.current, "menu")
	check(_game.session.career.to_dict() == before, "the career changed")


## A habit counts as learned once, in the race that made it clear.
func test_the_debrief_tells_what_was_learned_about_a_rival() -> void:
	var known := _game._rival_habits()
	check_equal(_game._new_habits(known), "")
	var rival: String = known.keys()[0]
	_game.session.team.state.rival_book[rival] = {"races": 6, "stops": {"n": 6, "sum": 0.0}}
	check(_game._new_habits(known).contains(": Usually stops earlier than most."), _game._new_habits(known))
	check_equal(_game._new_habits(_game._rival_habits()), "")


## With large text the longest word must be made smaller, not split.
func test_long_words_in_a_choice_stay_whole() -> void:
	Look.text_scale = 1.3
	var choice := Choice.make([{"id": "a", "title": "Acceleration"}, {"id": "b", "title": "Neutral"}, {"id": "c", "title": "Top speed"}])
	choice.size = Vector2(1000, 200)
	_frame.add_child(choice)
	for i in 4:
		await tree.process_frame
	var title: Label = choice.find_children("*", "Label", true, false)[0]
	check_equal(title.get_line_count(), 1, "Acceleration was split")
	Look.text_scale = 1.0


func test_practice_is_one_choice_and_narrows_that_forecast() -> void:
	_app.go("prep")
	var id: String = _app.screen.data.cars[0].car_id
	var before := EngineerForecast.create(_app.connector._sim, id)
	await _press("Pit stops")
	check(_app.screen.data.practice.done, "practice was not run")
	check(not _names().has("The sky"), "practice can be run twice")
	var after := EngineerForecast.create(_app.connector._sim, id)
	check(_loss_range(after) < _loss_range(before), "practice did not narrow the forecast")
	check_equal(after.tire_life("steady"), before.tire_life("steady"), "only what was studied gets better")
	await _press("Go to qualifying")
	for entry: Dictionary in RaceWeekend.mine(_game.session.career.race_setup(_game.session.team)):
		check_equal(entry["practice"], {"pit": 3}, "the race remembers practice")


func test_skipping_practice_studies_everything_a_little() -> void:
	_app.go("prep")
	var id: String = _app.screen.data.cars[0].car_id
	await _press("Go to qualifying")
	check_equal(_game.session.career.weekend["cars"][id]["practice"], {"tires": 1, "rain": 1, "pit": 1})


func test_what_if_answers_arrive_after_the_debrief_opens() -> void:
	await _start_race()
	_race_to_the_end()
	await _press("See the result")
	await _press("See what decided it")
	var asking: RaceWhatIf = _app.connector._debrief.what_if
	check(not asking.questions.is_empty(), "nothing to ask about this race")
	check(_labels().has(RaceWhatIf.WAITING), "the wait is not explained")
	var started := Time.get_ticks_msec()
	while _labels().has(RaceWhatIf.WAITING) and Time.get_ticks_msec() - started < 90000:
		await tree.process_frame
	check(not _labels().has(RaceWhatIf.WAITING), "the answers never came")
	for question in asking.questions:
		check(_labels().has(asking.answer(question["car_id"], question["stop"])), "an answer is missing")
	await _leave_results()


func test_a_what_if_replay_changes_nothing_real() -> void:
	await _start_race()
	_race_to_the_end()
	await _press("See the result")
	await _press("See what decided it")
	_game.save_now()
	var before := _everything_real()
	var files := _saved_files()
	await _press("Replay with a different call")
	check_equal(_app.current, "what_if")
	await _wait_for("Take over from lap", 60.0)
	_app.screen._to(6)
	await tree.process_frame
	await _press("Take over from lap 6")
	check_equal(_app.current, "replay")
	_app.screen.pause()
	_app.connector.step(0.1)
	var sim: RaceSim = _app.connector._sim
	var at := sim.t
	_run(3.0)
	check_equal(sim.t, at, "the replay did not wait for the player")
	await _press("Take over")
	await _open_strategy()
	await _press("Wet")
	await _press(_app.screen.data.pit[_app.screen.car].when)
	check(RaceForecast.car_of(sim, _app.screen.car).pit_tire == 2, "the call did not reach the replay")
	_run(30.0)
	_app.back()
	await _press("Skip to the finish")
	_app.connector.step(0.1)
	_app.screen.pause()
	_run(2.0)
	check(_app.connector._radio_waiting.is_empty() and _app.screen.data.call == null, "pausing a skip let old news through")
	await _press("Back to the replay")
	for i in 10000:
		_app.connector.step(0.1)
		if _app.screen.data.state.phase == "finished":
			break
	await _press("See how it compares")
	check_equal(_app.current, "what_if")
	check_equal(_app.screen.data.phase, "result")
	check(_app.screen.data.cars.any(func(c: Dictionary) -> bool: return c.replay_stops.contains("wet")), "the new stop is not shown")
	await _check_fits("comparison")
	check(_game.session.live == null, "the replay is being kept as a real race")
	check(_everything_real() == before, "the career changed")
	check(_saved_files() == files, "the saved game was written during a replay")
	await _press("Try another moment")
	check_equal(_app.screen.data.phase, "choose")
	_app.screen._to(1)
	await tree.process_frame
	await _press("Take over from lap 1")
	check(_app.connector._lights >= 0.0, "a replay from lap 1 has no start lights")
	_app.screen.act("skip")
	check(_app.connector._lights < 0.0, "the lights are still to come after a skip")
	_app.screen.pause()
	await _press("Stop the replay")
	check_equal([_app.current, _app.screen.data.phase], ["what_if", "choose"])
	_app.back()
	check_equal(_app.current, "debrief")
	# Android can close the app at any moment: saving now must still hold only the real career.
	_game.save_now()
	await _leave_results()
	await _reopen()
	check(_everything_real() == before, "the reopened career is different")


func test_closing_mid_race_waits_for_the_save_being_written() -> void:
	await _start_race()
	_game.save()
	check(_game._store._task >= 0, "the race did not save in the background")
	_app.free()
	# Godot crashes on the way out if a background save was never waited for.
	check_equal(_game._store._task, -1, "the game closed without waiting for its save")
	await _open_app()


func test_dropping_out_is_never_called_better() -> void:
	var words: Script = load("res://ui/connect/what_if.gd")
	var tone := func(real: Array, other: Array) -> int:
		return words._verdict({"position": real[0], "out": real[1]}, {"position": other[0], "out": other[1]})["tone"]
	check_equal(tone.call([12, true], [12, false]), 1)
	check_equal(tone.call([19, false], [18, true]), -1)
	check_equal(tone.call([12, true], [11, true]), 0)
	check_equal(tone.call([5, false], [3, false]), 1)


func test_a_quick_race_can_be_replayed_too() -> void:
	_app.go("menu")
	_game.start_quick_race()
	_app.go("prep")
	_app.go("qualifying")
	await _qualify()
	await _press("Start now")
	_race_to_the_end()
	await _press("See the result")
	await _press("See what decided it")
	await _press("Replay with a different call")
	await _wait_for("Take over from lap", 60.0)
	_app.screen.act("start_replay", {"lap": 1})
	check_equal(_app.current, "replay")
	_race_to_the_end()
	await _press("See how it compares")
	_app.back()
	await _leave_results()
	check_equal(_app.current, "menu")


func test_leaving_while_a_replay_is_being_made_ready_is_safe() -> void:
	await _start_race()
	_race_to_the_end()
	await _press("See the result")
	await _press("See what decided it")
	_app.go("what_if")
	await tree.process_frame
	_app.back()
	check_equal(_app.current, "debrief")
	await tree.process_frame
	await _press("Replay with a different call")
	await _wait_for("Take over from lap", 60.0)


func test_a_race_cannot_count_twice() -> void:
	await _start_race()
	_game.session.live.run_to_end()
	_app.connector.step(0.1)
	_app.screen.act("race_done")
	var races := _done_races()
	_app.screen.act("race_done")
	check_equal(_done_races(), races)


func test_screens_send_the_player_home_when_no_race_is_due() -> void:
	_game.session.career.phase = Career.MANAGE
	for id: String in ["race", "qualifying"]:
		_app.go(id)
		await tree.process_frame
		check_equal(_app.current, "home", id)


func test_every_screen_fits_with_real_data() -> void:
	for text_scale: float in [1.0, 1.12]:
		Look.text_scale = text_scale
		_app.go("prep")
		await _check_fits("prep track")
		_app.go("qualifying")
		await _check_fits("qualifying")
		_app.screen._open_setup()
		await _check_fits("setup")
		_app.go("menu")
	await _qualify()
	for text_scale: float in [1.0, 1.12]:
		Look.text_scale = text_scale
		_app.go("prep")
		for step: String in ["track", "cars", "plan"]:
			_app.screen._to(step)
			await _check_fits("prep " + step)
		_app.go("menu")
	_app.go("qualifying")
	await _check_fits("grid")
	_app.go("race")
	_app.connector.skip_lights()
	_run(30.0)
	await _check_fits("race")
	_race_to_the_end()
	await _press("See the result")
	await _press("See what decided it")
	await _check_fits("debrief")
	Look.text_scale = 1.0


func test_very_long_driver_names_fit() -> void:
	for id: String in _game.session.team.state.drivers:
		_game.session.team.state.drivers[id]["name"] = "Bartholomew Featherstonehaugh-Cholmondeley"
	_app.go("prep")
	await _check_fits("prep track")
	await _press("Go to qualifying")
	_app.screen._open_setup()
	await _check_fits("setup")
	await _qualify()
	await _check_fits("grid")
	_app.go("prep")
	for step: String in ["cars", "plan"]:
		_app.screen._to(step)
		await _check_fits("prep " + step)
	_app.go("race")
	_race_to_the_end()
	await _press("See the result")
	await _press("See what decided it")
	await _check_fits("debrief")


func test_a_weekend_saved_before_practice_existed_carries_on() -> void:
	_app.go("prep")
	await _start_race()
	_run(30.0)
	for car: Dictionary in _game.session.career.weekend["cars"].values():
		car.erase("practice")
		car.erase("practice_id")
	for entry: Dictionary in _game.session.live.setup["entries"]:
		entry.erase("practice")
	await _reopen()
	_app.go("race")
	_race_to_the_end()
	await _press("See the result")
	await _press("See what decided it")
	check(not _app.screen.data.moments.is_empty(), "the debrief is empty")


# --- Helpers ---

func _loss_range(engineer: EngineerForecast) -> float:
	var stop := engineer.pit_stop(false)
	return stop["loss_high"] - stop["loss_low"]


func _open_app() -> void:
	_app = UiApp.new()
	_frame.add_child(_app)
	await tree.process_frame  # The app opens its own game first.
	_app.game = _game
	_game.app = _app
	_app.set_process(false)  # The tests move the race on themselves.


func _reopen() -> void:
	_game.reopen()
	check_equal([_game.problem, _game.notices], ["", [] as Array[String]])
	_app.queue_free()
	await tree.process_frame
	await _open_app()


func _start_race() -> void:
	_app.go("qualifying")
	await _qualify()
	await _press("Start now")
	_app.connector.skip_lights()


func _qualify() -> void:
	WeekendGame.qualify(_app)
	await tree.process_frame
	check_equal(_app.screen.data.phase, "results")


func _open_strategy() -> void:
	await _press("Strategy for %s" % _app.screen.data.cars[_app.screen.car].name)


## Presses "Send out" for a car, then each choice on its Setup page, then sends it.
func _send_out(id: String, choices: Array) -> void:
	await _press("Send out %s" % _app.screen.data.cars[id].name)
	for choice: String in choices + ["Send out"]:
		await _press(choice)


func _until(done: Callable) -> void:
	for i in 20000:
		if done.call():
			return
		_app.connector.step(0.1)
	check(false, "it never happened")


func _run(seconds: float) -> void:
	for i in roundi(seconds / 0.1):
		_app.connector.step(0.1)


## Answers every question with its first option. Returns how many there were.
func _race_to_the_end() -> int:
	var asked := 0
	_app.screen.act("speed", {"value": 4})
	for i in 20000:
		_app.connector.step(0.1)
		var call_: Variant = _app.screen.data.call
		if call_ != null:
			asked += 1
			_app.screen.act("call", {"id": call_.id, "option": call_.options[0].id, "car_id": call_.car_id})
		if _app.screen.data.state.phase == "finished":
			return asked
	check(false, "the race never ended")
	return asked


func _everything_real() -> PackedByteArray:
	return var_to_bytes([_game.session.career.to_dict(), _game.session.team.to_dict()])


## Every file in the save folder with its contents.
func _saved_files() -> Dictionary:
	var found := {}
	for slot in DirAccess.get_directories_at(WeekendGame.FOLDER):
		var folder := WeekendGame.FOLDER.path_join(slot)
		for file in DirAccess.get_files_at(folder):
			found[folder.path_join(file)] = FileAccess.get_md5(folder.path_join(file))
	check(not found.is_empty(), "no save files")
	return found


## Waits for a button whose name starts this way.
func _wait_for(start: String, seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		if _names().any(func(n: String) -> bool: return n.begins_with(start)):
			return
		await tree.process_frame
	check(false, "never saw %s among %s, state %s" % [start, _names(), _app.screen.data.get("state")])


func _done_races() -> int:
	var career := _game.session.career
	return career.calendar[career.player_series()].filter(func(r: Dictionary) -> bool: return r.has("order")).size()


func _press(name: String) -> void:
	for button: Button in _app.find_children("*", "Button", true, false):
		if button.accessibility_name.trim_suffix(", chosen") == name and button.is_visible_in_tree():
			check(not button.disabled, "%s is switched off" % name)
			button.pressed.emit()
			await tree.process_frame
			await tree.process_frame
			return
	check(false, "no button called %s among %s" % [name, _names()])


func _names() -> Array:
	return _app.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.accessibility_name)


func _labels() -> Array:
	return _app.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text)


func _check_fits(where: String) -> void:
	await tree.process_frame
	await tree.process_frame
	check(_app.screen._root.get_combined_minimum_size().y <= 2856, "%s is too tall" % where)
	for part: Control in _app.find_children("*", "Control", true, false):
		if (part is Label or part is Button) and part.is_visible_in_tree() and part.size.x > 0:
			var box := part.get_global_rect()
			var what: String = part.text if part is Label else part.accessibility_name
			check(box.position.x >= -1 and box.end.x <= 1281, "%s: %s runs off the side" % [where, what])
			check(not what.contains("%"), "%s shows a raw %s" % [where, what])


## From the debrief or the results, through every page after a race, to wherever that leads.
func _leave_results() -> void:
	if _app.current == "debrief":
		await _press("Back to the result")
	for i in 5:
		if _app.current != "results":
			return
		await _press(_app.screen.data.done if _app.screen._page == _app.screen.data.pages.size() - 1 else "Continue")
	check(false, "the results never end")
