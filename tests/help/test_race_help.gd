extends HelpCase
## Help during a real race: it waits while something is being read, and never otherwise.


func test_the_cards_lead_through_the_first_race() -> void:
	Game.fixed_seed = 7  # A dry start, so nothing needs deciding straight away.
	await _to_the_race_week()
	_app.go("prep")
	check_equal(_tip(), "prep_track")
	await _press("Tires")
	check_equal(_tip(), "", "the card stayed after practice was chosen")
	await _press("Set up the cars")
	_look()
	check_equal(_tip(), "prep_tires")
	await _press("Sprint")
	_look()
	check_equal(_tip(), "prep_tires", "it left before the second car was done")
	await _press("Make the plan")
	_look()
	check_equal(_tip(), "prep_plan")
	await _press("Go to qualifying")
	check_equal(_tip(), "windows")
	for car: Dictionary in _app.screen.data.cars:
		_app.screen.choose(car.car_id) if _app.screen.has_method("choose") else _app.screen.set("_car", car.car_id)
		_app.screen.refresh()
		await _settle()
		await _press("Late")
	await _press("Start qualifying")
	check_equal(_tip(), "")
	await _press("Start the race")
	_run(3.0)
	check_equal(_tip(), "", "it spoke before the start was seen")
	_run(6.0)
	check_equal(_tip(), "race_pace")
	var sim: RaceSim = _app.game.session.live
	_run(1.0)
	var at := sim.t
	_run(5.0)
	check_equal(sim.t, at, "the race ran while the card was open")
	await _press("Attack")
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


func test_keeping_the_pace_answers_the_first_card() -> void:
	await _start_race()
	_run(8.0)
	check_equal(_tip(), "race_pace")
	await _press("Steady")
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
