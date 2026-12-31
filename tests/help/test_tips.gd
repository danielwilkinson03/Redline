extends HelpCase
## The cards: they lead a new player through a real first week by the choices they make, or get
## out of the way.


func test_the_cards_lead_through_the_first_week() -> void:
	_app.game.start_career("copper_finch")
	_app.go("home")
	check_equal(_tip(), "first_week")
	await _press_card("Build a part")
	check_equal([_app.current, _tip()], ["car", "car_pick"])
	await _press("Engine")
	check_equal(_tip(), "car_way")
	await _press("Start building")
	check_equal(_tip(), "", "the card stayed after the choice")
	check_equal(_app.game.session.team.team(_app.game.team_id()).projects.size(), 1)
	_app.go("home")
	check_equal(_tip(), "first_week", "the other job was forgotten")
	await _press_card("Find a sponsor")
	check_equal([_app.current, _tip()], ["sponsors", "sponsor"])
	while _app.screen.data.offers.size() > 0:
		await _press(_app.screen.data.offers.filter(func(o: Dictionary) -> bool: return o.slot == _app.screen._slot)[0].name)
		await _press("Sign for this season")
	_app.go("drivers")
	check_equal(_tip(), "train")
	await _press("Change training")
	await _press("Tire care")
	check_equal(_tip(), "")
	_app.go("home")
	check_equal(_tip(), "next_week")
	await _press("Next week")
	await _settle()
	check_equal(_tip(), "")
	# Closed and opened again: nothing is said twice.
	_open_app()
	_app.game.open_career()
	for id: String in ["home", "car", "sponsors", "drivers"]:
		_app.go(id)
		check_equal(_tip(), "", id)


func test_one_press_ends_every_card_and_settings_bring_them_back() -> void:
	_app.game.start_career("copper_finch")
	_app.go("home")
	await _press_card("No more tips")
	for id: String in ["car", "sponsors", "drivers", "home"]:
		_app.go(id)
		check_equal(_tip(), "", id)
	_open_app()
	_app.game.open_career()
	_app.go("home")
	check_equal(_tip(), "", "they came back after a restart")
	_app.go("settings")
	await _press("Tips for new players")
	_app.back()
	check_equal(_app.current, "home")
	check_equal(_tip(), "first_week")


func test_an_older_career_is_not_taught_its_first_week() -> void:
	await _to_the_race_week()
	var career: Career = _app.game.session.career
	var setup := career.race_setup(_app.game.session.team)
	career.finish_race(QuickRace.run(career.due_race(), setup.entries, setup.laps, str(setup.seed)), _app.game.session.team)
	for id: String in ["home", "car", "sponsors", "drivers"]:
		_app.go(id)
		check_equal(_tip(), "", id)


func test_cards_fit_are_short_and_leave_the_screen_usable() -> void:
	for text_scale: float in [1.0, 1.12]:
		UiSettings.put("text_scale", text_scale)
		_app.help.set_tips(true)
		_app.game.start_career("copper_finch")
		for id: String in ["home", "car", "sponsors", "drivers"]:
			_app.go(id)
			await _check_card(id)
		_app.go("car")
		_app.screen._pick = "power"
		_app.screen.refresh()
		await _settle()
		_look()
		check_equal(_tip(), "car_way")
		await _check_card("choosing a part")
		while _app.game.session.career.phase == Career.MANAGE:
			_app.game.next_week()
		_app.go("prep")
		await _settle()
		_look()
		await _check_card("track")
		_app.go("qualifying")
		await _check_card("qualifying")
		WeekendGame.qualify(_app)
		_app.go("prep")
		for step: String in ["cars", "plan"]:
			_app.screen._to(step)
			await _settle()
			_look()
			await _check_card(step)


func test_marks_point_at_the_choice() -> void:
	_app.game.start_career("copper_finch")
	_app.go("car")
	await _settle()
	await _settle()
	check_equal(_app.help._targets.size(), 4)
	check(_app.help._marked.size.y > 200.0, "nothing is marked")


func _check_card(where: String) -> void:
	await _settle()
	var tip: Dictionary = _app.help._tip
	check(not tip.is_empty(), "%s has no card" % where)
	if tip.is_empty():
		return
	check(tip.text.length() <= Tips.MOST_WORDS, "%s: %d letters is too long" % [where, tip.text.length()])
	var card := _app.help._card.get_global_rect()
	check(card.position.x >= 0 and card.end.x <= PHONE.x and card.end.y <= PHONE.y, "%s: the card is off the screen" % where)
	check(card.size.y < 640.0, "%s: the card is %s tall" % [where, card.size.y])
	# The hub has no page to scroll. Its middle shrinks instead.
	check(_app.screen._root.get_combined_minimum_size().y <= _app.screen.size.y + 1.0, "%s: the bottom bar is pushed off the screen" % where)
	var page: float = _app.screen.view_rect().size.y if _app.help._on_pit_wall() else _app.screen._scroll.size.y if _app.screen._scroll != null else _app.screen.find_children("*", "HubWheel", true, false)[0].size.y
	check(page > 500.0, "%s: only %s is left for the page" % [where, page])
	for b: Button in _app.help._card.find_children("*", "Button", true, false):
		check(b.size.x >= 150 and b.size.y >= 150, "%s: button %s is only %s" % [where, b.accessibility_name, b.size])
