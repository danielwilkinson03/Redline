extends TestCase
## The real app on real data: starting, saving, reopening and playing a career by
## pressing its buttons.

const ROOT := "user://test_career_flow"
const Game := preload("res://ui/connect/game.gd")

var _frame: SubViewport
var app: UiApp


func before_each() -> void:
	UiScreen.pretend_insets = UiStage.INSETS
	UiSettings.path = "user://settings_flow_test.cfg"
	Look.reduce_motion = true
	Game.root = ROOT
	Game.fixed_seed = 7
	SaveStore.new(ROOT).erase(Game.SLOT)
	_frame = SubViewport.new()
	_frame.size = Vector2(1280, 2856)
	tree.root.add_child(_frame)
	_open_app()


func after_each() -> void:
	_frame.queue_free()
	SaveStore.new(ROOT).erase(Game.SLOT)
	Game.root = "user://saves"
	Game.fixed_seed = -1
	UiSettings.path = "user://settings.cfg"
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false


func test_a_career_starts_saves_and_reopens() -> void:
	await tree.process_frame
	check(not _has("Continue"), "nothing to continue yet")
	await _press("New career")
	check_equal(app.current, "new_career")
	await _press("Copper Finch")
	await _press("Take charge")
	check_equal(app.current, "home")
	check_equal(app.game.team_id(), "copper_finch")
	for i in 2:
		await _press("Next week")
	var career: Dictionary = app.game.session.career.to_dict()
	var team: Dictionary = app.game.session.team.to_dict()

	# As if Android had closed the game.
	_open_app()
	await tree.process_frame
	await _press("Continue")
	check_equal(app.current, "home")
	check(app.game.session.career.to_dict() == career, "the career changed by reopening")
	check(app.game.session.team.to_dict() == team, "the teams changed by reopening")


func test_a_new_career_asks_before_replacing_one() -> void:
	app.game.start_career("copper_finch")
	app.go("menu")
	app.go("new_career")
	await tree.process_frame
	await _press("Gorsebank Racing")
	await _press("Take charge")
	check_equal(app.game.team_id(), "copper_finch", "replaced without asking")
	await _press("Erase it and start")
	check_equal(app.game.team_id(), "gorsebank")
	check_equal(app.current, "home")


func test_erasing_from_settings_leaves_nothing_to_continue() -> void:
	app.game.start_career("copper_finch")
	app.go("home")
	app.go("settings")
	await tree.process_frame
	await _press("Erase career")
	await _press("Erase it")
	check_equal(app.current, "menu")
	check(not _has("Continue"), "the career is still offered")
	check_equal(app._history, [] as Array[String], "back would reopen the erased career")
	check_equal(app.game.session, null)


func test_a_damaged_career_is_explained_and_kept() -> void:
	app.game.start_career("copper_finch")
	var folder := ROOT.path_join(Game.SLOT)
	for file in DirAccess.get_files_at(folder):
		FileAccess.open(folder.path_join(file), FileAccess.WRITE).store_string("broken")
	_open_app()
	await tree.process_frame
	await _press("Continue")
	check_equal(app.current, "menu")
	check(app.screen.data.note.contains("damaged"), "no reason given")
	check(not DirAccess.get_files_at(folder).is_empty(), "the damaged career was erased")


func test_two_seasons_on_real_screens() -> void:
	app.game.start_career("copper_finch")
	app.go("home")
	var ends := 0
	for step in 150:
		await tree.process_frame
		var career: Career = app.game.session.career
		if step % 7 == 0:
			for id: String in ["calendar", "standings"]:
				app.go(id)
				await _check_fits()
			app.go("home")
		await _check_fits()
		match career.phase:
			Career.MANAGE:
				check_equal(app.current, "home")
				await _press("Next week")
			Career.RACE:
				check_equal(app.current, "home")
				app.game.go_racing()
			Career.SEASON_OVER:
				check_equal(app.current, "season_end")
				ends += 1
				if ends == 2:
					return
				await _press("Start season 2")
			Career.TEAM_LOST:
				check_equal(app.current, "job_offers")
				var offer: String = career.team_offers()[0]
				await _press(app.game.session.team.team_info(offer).name)
				await _press("Run ")
				check_equal(app.game.team_id(), offer)
	check(false, "two seasons never ended")


func test_going_broke_offers_other_teams() -> void:
	app.game.start_career("copper_finch")
	app.game.session.career.phase = Career.TEAM_LOST
	app.go("home")
	check_equal(app.current, "job_offers")
	await _check_fits()
	var offer: String = app.game.session.career.team_offers()[1]
	await _press(app.game.session.team.team_info(offer).name)
	await _press("Run ")
	check_equal(app.game.team_id(), offer)
	check_equal(app.current, "home")


func test_every_answer_on_the_home_screen_leads_somewhere() -> void:
	app.game.start_career("copper_finch")
	app.go("home")
	for i in 20:
		await tree.process_frame
		var inbox: Array = app.screen.data.inbox
		if inbox.is_empty():
			break
		var item: Dictionary = inbox[0]
		for option: Dictionary in item.options:
			check(option.id == "later" or UiApp.SCREENS.has(option.id), "%s goes nowhere" % option.id)
		await _press("OK" if item.options.is_empty() else "Not now")
	check(app.screen.data.inbox.is_empty(), "the inbox never empties")


func test_the_chart_agrees_with_the_standings() -> void:
	app.game.start_career("copper_finch")
	var career: Career = app.game.session.career
	while career.phase != Career.SEASON_OVER:
		if career.phase == Career.RACE:
			app.game.go_racing()
			var places: Array = preload("res://ui/connect/home.gd").places_by_round(career)
			var now := Standings.ranked_ids(career.tables[career.player_series()], "teams").find("copper_finch") + 1
			check_equal(places[-1], now)
		else:
			app.game.next_week()


func _open_app() -> void:
	if app != null:
		app.free()
	app = UiApp.new()
	_frame.add_child(app)


func _check_fits() -> void:
	await tree.process_frame
	check(app.screen._root.get_combined_minimum_size().y <= app.screen.size.y, "%s is too tall" % app.current)
	for c in _controls(app.screen):
		if c is Label or c is Button:
			check(c.get_global_rect().end.x <= 1281, "%s: %s runs off the side" % [app.current, c.text if c is Label else c.accessibility_name])


func _has(spoken: String) -> bool:
	return _controls(app.screen).any(func(c: Control) -> bool: return c is Button and c.accessibility_name.begins_with(spoken))


## Presses the last match, so a button in an open panel beats one behind it.
func _press(spoken: String) -> void:
	await tree.process_frame
	var found: Button
	for c in _controls(app.screen):
		if c is Button and c.accessibility_name.begins_with(spoken) and not c.disabled:
			found = c
	check(found != null, "no button called %s on %s" % [spoken, app.current])
	if found != null:
		found.pressed.emit()
		await tree.process_frame


func _controls(n: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c in n.get_children():
		if c is Control and c.is_visible_in_tree():
			out.append(c)
			out.append_array(_controls(c))
	return out
