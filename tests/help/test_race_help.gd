extends HelpCase
## Help during a real race: it waits while something is being read, and never otherwise.


func test_the_cards_lead_through_the_first_race() -> void:
	Game.fixed_seed = 7  # A dry start, so nothing needs deciding straight away.
	await _to_the_race_week()
	_app.go("prep")
	check_equal(_tip(), "prep_track")
	await _press("Tires")
	check_equal(_tip(), "", "the card stayed after practice was chosen")
	await _press("Go to qualifying")
	await _settle()
	check_equal(_tip(), "send_out")
	var session: QualifyingSim = _app.game.session.live
	var from := session.t
	_run(3.0)
	check_equal(session.t, from, "qualifying ran while the card was open")
	await _press("Send out")
	await _press("Send out", _app.screen._pages)
	check_equal(_tip(), "", "the card stayed after a car was sent out")
	_run(3.0)
	check(session.t > from, "qualifying did not carry on")
	_app.screen.act("skip")
	_app.connector.run_ahead(60000)
	await _press("See the grid")
	check_equal(_tip(), "")
	await _press("Set up for the race")
	_look()
	check_equal(_tip(), "prep_tires")
	await _press("Soft")
	_look()
	check_equal(_tip(), "prep_tires", "it left before the second car was done")
	await _press("Make the plan")
	_look()
	check_equal(_tip(), "prep_plan")
	await _press("Start the race")
	_app.connector.skip_lights()
	_run(3.0)
	check_equal(_tip(), "", "it spoke before the start was seen")
	_run(6.0)
	check_equal(_tip(), "race_pace")
	var sim: RaceSim = _app.game.session.live
	_run(1.0)
	var at := sim.t
	_run(5.0)
	check_equal(sim.t, at, "the race ran while the card was open")
	await _press("Strategy for")
	check_equal(_tip(), "", "the card ignored the answer")
	await _press("Push")
	_app.back()
	await _settle()
	_look()
	check_equal(RaceForecast.car_of(sim, _app.screen.car).pace, 2)
	_run(3.0)
	check(sim.t > at, "the race did not carry on")
	var told := false
	for i in 4000:
		_run(1.0)
		var call_: Variant = _app.screen.data.call
		if call_ != null:
			if not told:
				check_equal(_tip(), "race_call")
				told = true
			else:
				check_equal(_tip(), "", "a second question brought the card back")
			_app.screen.act("call", {"id": call_.id, "option": call_.options[0].id, "car_id": call_.car_id})
			_look()
		if _app.screen.data.state.phase == "finished":
			break
	check(told, "no question was ever asked")
	check(sim.is_finished(), "the race never finished")
	_app.screen.act("race_done")
	_app.go("debrief")
	check_equal(_tip(), "debrief")
	await _press_card("Got it")
	check_equal(_tip(), "")


func test_looking_at_the_strategy_answers_the_first_card() -> void:
	await _start_race()
	_run(8.0)
	check_equal(_tip(), "race_pace")
	await _press("Strategy for")
	await _press("Back to the race")
	check_equal(_tip(), "", "the card ignored the answer")
	var at: float = _app.game.session.live.t
	_run(3.0)
	check(_app.game.session.live.t > at, "the race stayed paused")


func test_a_race_can_be_paused_left_and_explained_under_a_card() -> void:
	await _start_race()
	_run(8.0)
	check_equal(_tip(), "race_pace")
	var sim: RaceSim = _app.game.session.live
	# The pause panel over a card, closed again: the card still holds the race.
	_app.back()
	await _settle()
	check(_app.screen.is_deciding(), "back did not open the pause panel")
	_look()
	_app.back()
	await _settle()
	_run(1.0)
	var at := sim.t
	_run(3.0)
	check_equal(sim.t, at, "the race ran behind the card")
	await _press_card("Got it")
	# Explanations stop it too, and let it go again.
	_app.help.open_guide()
	_run(1.0)
	at = sim.t
	_run(3.0)
	check_equal(sim.t, at, "the race ran behind an explanation")
	_app.back()
	await _settle()
	_run(3.0)
	check(sim.t > at, "the race did not carry on")
	# Help opened from the pause panel must not start the race.
	_app.back()
	await _settle()
	_app.help.open_guide()
	_look()
	_app.back()
	await _settle()
	_run(1.0)
	at = sim.t
	_run(3.0)
	check_equal(sim.t, at, "closing help ended the player's own pause")
