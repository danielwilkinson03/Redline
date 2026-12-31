extends TestCase
## Special events played through the app's own screens, by pressing their buttons.

var _frame: SubViewport
var _app: UiApp
var _game: WeekendGame


func before_each() -> void:
	UiScreen.pretend_insets = UiStage.INSETS
	Look.reduce_motion = true
	UiSettings.path = "user://settings_event.cfg"
	_frame = SubViewport.new()
	_frame.size = Vector2i(1280, 2856)
	tree.root.add_child(_frame)


func after_each() -> void:
	_frame.queue_free()
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
	DirAccess.remove_absolute(UiSettings.path)
	UiSettings.path = "user://settings.cfg"
	_game.save_now()
	WeekendGame.clean_up()
	await tree.process_frame


func test_an_event_from_invitation_to_prize() -> void:
	await _open("storm_run")
	var career := _game.session.career
	var before := career.tables.duplicate(true)
	_app.go("home")
	await _dismiss_until("See the event")
	await _press("See the event")
	check_equal(_app.current, "event")
	await _check_fits("event")
	var fee: int = _app.screen.data.fee
	var money: int = _mine().money
	await _press("Enter for %s" % Look.money(fee))
	check_equal(_app.current, "prep")
	check_equal(_mine().money, money - fee)
	check(_labels().has("Special event: Storm Run"), "the track page does not say which event this is")
	await _check_fits("prep")
	_app.back()
	check_equal(_app.current, "home")
	check(_labels().has("Special event: Storm Run"), "home does not say an event is under way")
	await _reopen()
	check_equal(RaceWeekend.screen_for(_game.session), "prep")
	_app.go("home")
	await _press("Go to %s" % _app.game.track(career.event.track_id).name)
	for button: String in ["Set up the cars", "Make the plan", "Go to qualifying"]:
		await _press(button)
	var cars: Array = _app.screen.data.cars
	_app.screen.act("start_qualifying", {"windows": {cars[0].car_id: "late", cars[1].car_id: "middle"}})
	await tree.process_frame
	await _press("Start the race")
	await _reopen()
	check_equal(RaceWeekend.screen_for(_game.session), "race", "the event was lost by closing the app")
	_app.go("race")
	_race_to_the_end()
	money = _mine().money
	await _press("See the result")
	await _press("See what decided it")
	career = _game.session.career
	check_equal(career.phase, Career.MANAGE)
	check(career.tables == before or JSON.stringify(career.tables) == JSON.stringify(before), "points were scored")
	check_equal(_mine().money - money, int(career.event_log[0].prize) + _repairs())
	check(_labels().has("Entry fee, already paid"), "the debrief hides the fee")
	check(not _labels().has("Points"), "the debrief talks of points")
	await _check_fits("debrief")
	await _leave_results()
	_app.go("calendar")
	await _check_fits("calendar")
	check(not _names().has("See the event"), "a finished event is still offered")


func test_an_event_without_qualifying_goes_straight_to_the_grid() -> void:
	for id: String in ["back_to_front", "all_or_nothing"]:
		await _open(id)
		_app.go("event")
		await _check_fits(id)
		await _press("Enter for %s" % Look.money(_app.screen.data.fee))
		for button: String in ["Set up the cars", "Make the plan", "See the grid"]:
			await _press(button)
		check_equal(_app.screen.data.phase, "results", id)
		check(_labels().has("The grid"), "the page is still called qualifying")
		var grid: Dictionary = _game.session.career.weekend.grid
		var places := grid.values()
		places.sort()
		check_equal(places, range(1, 21), id)
		await _check_fits("grid")
		await _press("Change tires and plan")
		await _press("Make the plan")
		await _press("Back to the grid")
		await _press("Start the race")
		for car: Dictionary in _game.session.live.setup.entries:
			check_equal(int(car.grid), grid[car.car_id], id)
		_app.queue_free()
		await tree.process_frame
		_game.save_now()


func test_every_event_can_be_raced_and_explained() -> void:
	for special: Dictionary in SpecialEvents.EVENTS:
		await _open(special.id)
		var session := _game.session
		check_equal(session.career.enter_event(session.team).ok, true, special.id)
		check_shape("race_setup", session.career.race_setup(session.team))
		var grid := {}
		for entry: Dictionary in session.career.race_setup(session.team).entries:
			grid[entry.car_id] = grid.size() + 1
		session.career.set_grid(grid)
		_app.go("race")
		_game.session.live.run_to_end()
		_app.connector.step(0.1)
		await _press("See the result")
		await _press("See what decided it")
		check_equal(_app.current, "debrief", special.id)
		check(not _app.screen.data.moments.is_empty(), "%s: nothing decided the race" % special.id)
		check_equal(session.team.validate(), [], special.id)
		_app.queue_free()
		await tree.process_frame
		_game.save_now()


func test_saying_no_costs_nothing_and_time_moves_on() -> void:
	await _open("level_field")
	_app.go("home")
	await _dismiss_until("See the event")
	var money: int = _mine().money
	await _press("Not now")
	check(not _names().has("See the event"), "still asking")
	check_equal(_mine().money, money)
	_app.go("calendar")
	await _press("See the event")
	await _press("Back")
	check_equal(_app.current, "calendar")
	_app.go("home")
	var week := _game.session.career.week
	await _press("Next week")
	check_equal(_game.session.career.week, week + 1)


func test_a_team_short_of_money_is_told_why() -> void:
	await _open("long_haul")
	_mine().money = 1000
	_app.go("event")
	await tree.process_frame
	await _check_fits("event without money")
	check(not _names().any(func(n: String) -> bool: return n.begins_with("Enter for")), "it can still be entered")
	check(_labels().any(func(l: String) -> bool: return l.contains("more than the team has")), "no reason given")


# --- Helpers ---

## A real career in the week this event is offered.
func _open(id: String) -> void:
	for career_seed in range(1, 60):
		var tracks := {}
		for track: Dictionary in GameData.load_all().tracks:
			tracks[track.id] = track
		var calendar := SeasonCalendar.build(1, tracks.values(), "%d|1|calendar" % career_seed)
		var planned := SpecialEvents.schedule(career_seed, 1, calendar.foundry_cup, tracks)
		if planned[0].id != id:
			continue
		_game = WeekendGame.make(career_seed)
		var career := _game.session.career
		while career.week < planned[0].week:
			if career.phase == Career.RACE:
				var setup := career.race_setup(_game.session.team)
				career.finish_race(QuickRace.run(career.due_race(), setup.entries, setup.laps, str(setup.seed)), _game.session.team)
			else:
				career.advance_week(_game.session.team)
		check_equal(career.open_event().id, id)
		_mine().money = maxi(_mine().money, 500_000)
		career.news.clear()
		await _show_app()
		return
	check(false, "no career begins with " + id)


func _show_app() -> void:
	_app = UiApp.new()
	_frame.add_child(_app)
	await tree.process_frame
	_app.game = _game
	_game.app = _app
	_app.set_process(false)


func _reopen() -> void:
	_game.reopen()
	check_equal([_game.problem, _game.notices], ["", [] as Array[String]])
	_app.queue_free()
	await tree.process_frame
	await _show_app()


func _mine() -> Dictionary:
	return _game.session.team.team(_game.team_id())


func _repairs() -> int:
	return int(_app.game.last_race.earned.get("repairs", 0))


func _dismiss_until(button: String) -> void:
	_app.go("mail")
	await tree.process_frame
	for i in 12:
		if _names().has(button):
			return
		await _press("OK" if _names().has("OK") else "Not now")
	check(false, "never saw " + button)


func _race_to_the_end() -> void:
	_app.screen.act("speed", {"value": 4})
	for i in 20000:
		_app.connector.step(0.1)
		var call_: Variant = _app.screen.data.call
		if call_ != null:
			_app.screen.act("call", {"id": call_.id, "option": call_.options[0].id, "car_id": call_.car_id})
		if _app.screen.data.state.phase == "finished":
			return
	check(false, "the race never ended")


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
	return _app.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree()).map(func(b: Button) -> String: return b.accessibility_name)


func _labels() -> Array:
	return _app.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text)


func _check_fits(where: String) -> void:
	for text_scale: float in [1.12, 1.0]:
		Look.text_scale = text_scale
		_app.refresh()
		await tree.process_frame
		await tree.process_frame
		check(_app.screen._root.get_combined_minimum_size().y <= 2856, "%s is too tall" % where)
		for part: Control in _app.find_children("*", "Control", true, false):
			if (part is Label or part is Button) and part.is_visible_in_tree() and part.size.x > 0:
				var box := part.get_global_rect()
				check(box.position.x >= -1 and box.end.x <= 1281, "%s: %s runs off the side" % [where, part.text if part is Label else part.accessibility_name])


## From the debrief or the results, through every page after a race, to wherever that leads.
func _leave_results() -> void:
	if _app.current == "debrief":
		await _press("Back to the result")
	for i in 5:
		if _app.current != "results":
			return
		await _press(_app.screen.data.done if _app.screen._page == _app.screen.data.pages.size() - 1 else "Continue")
	check(false, "the results never end")
